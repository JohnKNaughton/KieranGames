extends "res://scripts/bs_boss.gd"
## Chapter D2 boss (id "beefo"): BEEFO (placeholder name, see WRITING_NEEDED), the Slop Baron's
## big beefy nephew, driving a GIANT SPICE HARVESTER in Hangar 9. LEVELS-C.
## The harvester parks on the right of the arena; everything you see of it sits BEHIND the play
## plane (heroes always draw in front of it).
## Attacks (every one telegraphed):
##   SCOOP SWEEP  the scoop revs, "!" marks run along the floor, then it shoots out low along the
##                ground (1.4 m tall: JUMP it) and drags back. It stops 5 m short of the left wall,
##                and a "SAFE!" sign marks that pocket. Afterwards Beefo's cab hatch pops open and he's
##                dizzy: a big bobbing "HIT HIM NOW!" sign, the face is x1.6 and the hull x1.0
##                (x0.5 the rest of the time).
##   SPICE BLOW   the smokestack lobs spice bombs; each landing spot is marked for its whole flight,
##                one volley in the air at a time.
##   CAB CANNON   the cab barrel glows, then a fan of slow shots.
##   DRONEYS      (phase 1+) he whistles up a harvester drone (two in phase 2; never more than 2 alive).
## Hull x0.5 and a harmless bump; only the scoop's sweep hurts to touch. The bump always shoves
## heroes LEFT, and anyone who ends up behind the harvester (e.g. off a Flapcopter) is shoved back out.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const RUST := Color("c8642e")
const RUST_D := Color("8a3e1e")
const BRASS := Color("e8b84a")
const DARK := Color(0.12, 0.09, 0.1)
const SPICE := Color("ff8a2a")
const SKIN := Color("f0a888")
const STEEL := Color("8a8f9a")
const INK := Color(0.10, 0.07, 0.13)
const DRONE := "harvester_drone"
const DRONE_ALT := "laser_drone"
const SCOOP_REST := -6.6       # local x of the scoop when parked
const HULL_Z := -2.4           # hull centre depth: its front face is at z -0.4

var rig: Node3D
var cab: Node3D
var hatch: Node3D
var face: Node3D
var stack: Node3D
var scoop: Node3D
var arm: Node3D
var treads: Array = []
var p_hull: Node3D
var p_cab: Node3D
var p_scoop: Node3D
var plan: Array = []
var volley := 0
var ground := 0.0
var sweep_to := 0.0
var open := 0.0
var _boom_t := 0.0
var _next_t := 0.0
var hit_sign: Label3D     # "HIT HIM NOW!" over the open hatch while he's dizzy
var safe_sign: Label3D    # "SAFE!" over the pocket the sweep never reaches
var _unstick_t := 0.0


func _init() -> void:
	harm_states = {"scoop": ["sweep_hit"]}   # only the telegraphed sweep hurts; all other contact is a bump
	boss_name = "BEEFO"
	name = "BEEFO"
	base_hp = 320.0   # 4 easy bots: 75-78 s at 480 (hull x0.35), 60-66 s at 400 (hull x0.5)
	phase_at = [0.66, 0.33]
	intro_time = 3.0


## Arcade with 1-2 heroes: 15% less HP (the same rule as Munch and the Slop Itself).
func _start() -> void:
	super._start()
	if main != null and not easy() and main.has_method("living_players") and (main.living_players() as Array).size() <= 2:
		max_hp *= 0.85
		hp = max_hp


func _build() -> void:
	ground = arena.position.y
	global_position = Vector3(arena.end.x - 7.5, ground, 0)
	rig = node(self, Vector3(0, 0, HULL_Z))
	var b := GM.begin()
	# crawler treads
	for sz in [-1.4, 1.4]:
		CM.box(b, Vector3(11.4, 1.7, 1.1), DARK, Vector3(0, 0.85, sz))
		for i in 6:
			CM.cyl(b, 0.6, 0.6, 1.2, Color("5a5050"), Vector3(-4.6 + i * 1.84, 0.85, sz), Vector3(90, 0, 0), 12)
	# hull, trim, intake grille, spice tank
	CM.box(b, Vector3(11.0, 3.6, 3.6), RUST, Vector3(0, 3.5, 0))
	CM.box(b, Vector3(11.2, 0.3, 3.8), BRASS, Vector3(0, 5.35, 0))
	CM.box(b, Vector3(11.2, 0.3, 3.8), BRASS, Vector3(0, 1.75, 0))
	for i in 5:
		CM.box(b, Vector3(0.25, 2.2, 0.1), RUST_D, Vector3(-4.6 + i * 0.6, 3.4, 1.82))
	CM.cyl(b, 1.3, 1.3, 4.0, Color("ffb050"), Vector3(2.4, 3.6, 0.6), Vector3(0, 0, 90), 16)   # see-through spice tank (looks)
	for i in 3:
		CM.ball(b, 0.22, Color(1, 1, 1), Vector3(-1.0 + i * 1.2, 2.2, 1.85), Vector3(1, 1, 0.4))     # rivets
	bake(rig, b)
	# the smokestack
	stack = node(rig, Vector3(3.6, 5.5, 0.0))
	var sb := GM.begin()
	CM.cyl(sb, 0.7, 0.9, 3.4, RUST_D, Vector3(0, 1.7, 0), Vector3.ZERO, 14)
	CM.cyl(sb, 0.95, 0.95, 0.4, BRASS, Vector3(0, 3.5, 0), Vector3.ZERO, 14)
	bake(stack, sb)
	# the cab: a brass frame with Beefo's big face in it, plus a hatch lid
	cab = node(rig, Vector3(-1.6, 6.6, 1.2))
	var cb := GM.begin()
	CM.box(cb, Vector3(3.2, 2.6, 2.0), RUST_D, Vector3(0, 0, -1.0))
	CM.torus(cb, 1.15, 1.4, BRASS, Vector3(0, 0, 0.05), Vector3(90, 0, 0))
	CM.cyl(cb, 0.22, 0.28, 1.4, DARK, Vector3(-1.6, -0.6, 0.2), Vector3(0, 0, 90), 10)   # cab cannon
	bake(cab, cb)
	face = node(cab, Vector3(0, -0.05, -0.2))
	var fb := GM.begin()
	CM.ball(fb, 0.95, SKIN, Vector3.ZERO, Vector3(1.15, 1.0, 0.9))
	CM.box(fb, Vector3(1.6, 0.45, 1.2), Color("3a2418"), Vector3(0, 0.85, 0))                       # flat-top hair
	CM.box(fb, Vector3(1.2, 0.14, 0.1), Color("3a2418"), Vector3(0, 0.34, 0.86))                     # unibrow
	for sx in [-0.36, 0.36]:
		CM.ball(fb, 0.2, Color(1, 1, 1), Vector3(sx, 0.12, 0.8), Vector3(1, 1, 0.5))
		CM.ball(fb, 0.09, INK, Vector3(sx, 0.1, 0.92), Vector3(1, 1, 0.5))
	CM.ball(fb, 0.62, SKIN.darkened(0.08), Vector3(0, -0.6, 0.35), Vector3(1.2, 0.6, 0.8))          # big chin
	CM.box(fb, Vector3(0.7, 0.12, 0.1), Color("7a2a2a"), Vector3(0, -0.38, 0.92))                   # grin
	bake(face, fb)
	hatch = node(cab, Vector3(0, 1.3, 0.05))
	var hb := GM.begin()
	CM.cyl(hb, 1.35, 1.35, 0.25, RUST, Vector3(0, -1.3, 0), Vector3(90, 0, 0), 20)
	CM.ball(hb, 0.2, BRASS, Vector3(0, -1.3, 0.2))
	bake(hatch, hb)
	# the scoop on its arm (parked at the front, low)
	scoop = node(self, Vector3(SCOOP_REST, 0, -1.2))
	var kb := GM.begin()
	CM.box(kb, Vector3(2.6, 1.4, 1.6), BRASS, Vector3(-0.9, 0.7, 0))
	for i in 4:
		CM.cyl(kb, 0.0, 0.22, 0.6, Color(0.95, 0.95, 0.95), Vector3(-2.25, 0.25 + i * 0.32, -0.5 + i * 0.33), Vector3(0, 0, 90), 8)   # teeth
	bake(scoop, kb)
	arm = node(self, Vector3(SCOOP_REST + 0.4, 0.75, -1.2))
	var ab := GM.begin()
	CM.box(ab, Vector3(1.0, 0.5, 0.7), STEEL, Vector3(0.5, 0, 0))
	bake(arm, ab)
	_place_arm()
	var lbl := Label3D.new()
	lbl.text = "BEEFO"
	lbl.font_size = 96
	lbl.pixel_size = 0.012
	lbl.outline_size = 18
	lbl.modulate = BRASS
	lbl.outline_modulate = INK
	lbl.position = Vector3(1.6, 3.0, 1.85)
	rig.add_child(lbl)
	# parts (2D boxes, local to the boss)
	hit_sign = _sign("HIT HIM NOW!\n▼", Color("fff04a"), 130)
	safe_sign = _sign("SAFE!", Color("7dff8a"), 110)
	p_hull = add_part("hull", Rect2(-5.5, 0.0, 11.0, 5.5), Vector3.ZERO, 0.5, -1.0, true)
	p_cab = add_part("cab", Rect2(-1.4, -1.2, 2.8, 2.4), Vector3(-1.6, 6.6, 0), 0.5, -1.0, false)
	p_scoop = add_part("scoop", Rect2(-2.2, 0.0, 2.6, 1.4), Vector3.ZERO, 0.3, -1.0, true, scoop)
	parts.erase(p_cab)
	parts.insert(0, p_cab)


## A big billboard sign that always draws on top (readable on a TV across the room).
func _sign(txt: String, col: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 24
	l.modulate = col
	l.outline_modulate = INK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.visible = false
	add_child(l)
	return l


## The hangar wall is right behind him: the bump always shoves heroes back toward the arena (QA6 L-2).
func bump(pl: Node, r: Rect2) -> void:
	super.bump(pl, Rect2(r.end.x + 50.0, r.position.y, 1.0, r.size.y))


## Anyone on foot behind the harvester gets shoved left every 0.25 s; after 3 s they pop out front.
func _unstick(dt: float) -> void:
	_unstick_t -= dt
	if _unstick_t > 0.0 or main == null or not main.has_method("living_players"):
		return
	_unstick_t = 0.25
	var gx := global_position.x
	for pl in main.living_players():
		if not (pl is Node3D) or pl.get("in_vehicle") != null:
			continue
		var pp: Vector3 = (pl as Node3D).global_position
		if pp.x > gx + 4.6 and pp.y < ground + 9.0:
			bump(pl, Rect2(gx - 5.5, ground, 11.0, 5.5))
			var bt := float(pl.get_meta("beefo_behind", 0.0)) + 0.25
			pl.set_meta("beefo_behind", bt)
			if bt >= 3.0:
				pl.set_meta("beefo_behind", 0.0)
				(pl as Node3D).global_position = Vector3(gx - 8.0, ground + 1.0, pp.z)
				_puff(Vector3(gx - 8.0, ground + 1.0, 0.5))
		elif pl.has_meta("beefo_behind"):
			pl.set_meta("beefo_behind", 0.0)


func _place_arm() -> void:
	var l := maxf(0.1, -5.5 - (scoop.position.x + 0.4))
	arm.position = Vector3(scoop.position.x + 0.4, 0.75, -1.2)
	arm.scale = Vector3(l, 1, 1)


# ------------------------------------------------------------------ brain

func _think(dt: float) -> void:
	# rumble, hatch and face
	rig.position.y = sin(t * 18.0) * 0.03
	var want_open := 1.0 if state == "dizzy" else 0.0
	open = move_toward(open, want_open, dt * 3.0)
	hatch.rotation.x = -open * 1.9
	p_cab.mul = 1.6 if open > 0.5 else 0.5
	p_hull.mul = 1.0 if open > 0.5 else 0.5    # dizzy: any hit on the harvester counts double
	hit_sign.visible = state == "dizzy" and open > 0.5 and not dying
	if hit_sign.visible:
		hit_sign.position = Vector3(-1.6, 9.5 + sin(t * 8.0) * 0.3, 1.0)   # the arrow points at the open hatch
		hit_sign.scale = Vector3.ONE * (1.0 + 0.08 * sin(t * 16.0))
	safe_sign.visible = (state == "sweep" or state == "sweep_hit") and not dying
	if safe_sign.visible:
		safe_sign.position = Vector3(arena.position.x + 2.6 - global_position.x, 3.2 + sin(t * 8.0) * 0.2, 1.0)
	_unstick(dt)
	face.rotation.z = sin(t * 9.0) * 0.25 * open
	match state:
		"fight":
			_next()
		"cut":
			if st > 1.6:
				go("fight")
		"sweep", "sweep_hit", "sweep_back":
			_sweep(dt)
		"dizzy":
			if st < 0.02:
				say(["Ow. My scoop.", "Who put the floor THERE?", "Uncle! They're being MEAN!"][volley % 3], "BEEFO")
			if st > (2.8 if easy() else 2.2):
				go("fight")
		"spice":
			_spice()
		"spray":
			_spray()
		"drones":
			_drones()
	_place_arm()


func _next() -> void:
	if plan.is_empty():
		match phase:
			0:
				plan = ["spray", "sweep", "spice", "sweep"]
			1:
				plan = ["sweep", "spice", "drones", "spray", "sweep"]
			_:
				plan = ["sweep", "spice", "spray", "sweep", "drones", "spice"]
	volley = 0
	_next_t = 0.0
	go(plan.pop_front())


func _sweep(dt: float) -> void:
	var tell := 1.2 if easy() else 1.0
	if state == "sweep":
		if st < 0.02:
			# stops 5 m short of the left wall: a safe pocket (QA6 F-4: full-floor sweeps wiped squads)
			sweep_to = arena.position.x + 7.5 - global_position.x
			var gx := global_position.x
			for k in 4:
				var wx := lerpf(gx + SCOOP_REST - 1.5, gx + sweep_to - 1.0, float(k) / 3.0)
				warn(Vector3(wx, ground + 0.6, 1.0), tell, 0.9)
			_sfx("boom_m", -6.0)
		scoop.position.y = absf(sin(st * 30.0)) * 0.15   # revving
		if st > tell:
			state = "sweep_hit"
			st = 0.0
			_shake(0.4)
	elif state == "sweep_hit":
		var dur := 0.9 if easy() else 0.7
		scoop.position.x = lerpf(SCOOP_REST, sweep_to, clampf(st / dur, 0.0, 1.0))
		scoop.position.y = 0.0
		if st > dur + 0.2:
			state = "sweep_back"
			st = 0.0
			_puff(Vector3(global_position.x + sweep_to - 1.0, ground + 0.4, 0.5))
	else:
		scoop.position.x = move_toward(scoop.position.x, SCOOP_REST, dt * 22.0)
		if is_equal_approx(scoop.position.x, SCOOP_REST):
			volley += 1
			go("dizzy")


func _spice() -> void:
	var n := 3 if phase == 0 else (4 if phase == 1 else 5)
	var gap := 0.6 if easy() else 0.45
	if st < 0.02:
		_next_t = 0.6
		_puff(stack.global_position + Vector3(0, 3.6, 2.0))
	if volley < n and st >= _next_t and (volley > 0 or t >= _boom_t):
		var from := stack.global_position + Vector3(0, 3.8, 2.4)
		from.z = 0.0
		var tx := clampf(tpos().x + randf_range(-2.5, 2.5), arena.position.x + 1.0, global_position.x - 6.0)
		_bomb(from, Enemy.lob_vel(from, Vector3(tx, ground + 0.3, 0), 18.0))
		_sfx("spice_blow", -4.0)
		volley += 1
		_next_t = st + gap
	if volley >= n and st > _next_t + 0.8:
		go("fight")


func _spray() -> void:
	var at := cab.global_position + Vector3(-1.9, -0.6, 0)
	at.z = 0.0
	if st < 0.02:
		warn(at + Vector3(0, 0, 1.0), 0.7, 0.8)
	var n := 2 if phase < 2 else 3
	if volley < n and st > 0.7 + volley * 0.8:
		fan(at, 7.0, 5 if phase < 2 else 6, 60.0, "enemy")
		volley += 1
	if volley >= n and st > 0.7 + n * 0.8 + 0.4:
		go("fight")


func _drones() -> void:
	if st < 0.02:
		say("GET 'EM, DRONEYS!", "BEEFO")
		var kinds = load("res://scripts/bs_enemies.gd").all_kinds()
		var k := DRONE if (kinds as Dictionary).has(DRONE) else DRONE_ALT
		# small parties get one drone at a time (arcade 1-2p bot runs: drones were the top downer)
		var few: bool = main != null and main.has_method("living_players") and (main.living_players() as Array).size() <= 2
		var cap := 1 if few else 2
		for i in (1 if phase < 2 or few else 2):
			if live_minions() >= cap:
				break
			minion(k, Vector3(global_position.x - 6.0 - i * 5.0, ground + 9.0 + i, 0))
	if st > 1.2:
		go("fight")


## A spice bomb with its landing spot marked for the whole flight (>= 0.8 s, easy-speed aware).
func _bomb(at: Vector3, v: Vector3) -> void:
	shot(at, v, "enemy_bomb")
	var vv := v * (0.85 if easy() else 1.0)
	var g := 18.0
	var dy := at.y - (ground + 0.3)
	var ft := (vv.y + sqrt(maxf(0.0, vv.y * vv.y + 2.0 * g * dy))) / g
	var lx := clampf(at.x + vv.x * ft, arena.position.x + 0.5, arena.end.x - 0.5)
	warn(Vector3(lx, ground + 0.4, 1.0), maxf(0.8, ft), 0.8)
	_boom_t = maxf(_boom_t, t + ft + 0.1)


func _puff(at: Vector3) -> void:
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("puff"):
		fx.puff(at, SPICE.lightened(0.3), 8)


func _on_phase(i: int) -> void:
	plan.clear()
	go("cut")
	_shake(0.5)
	if i == 1:
		say("Uncle says I'm not allowed to lose. So I'm NOT LOSING. Okay?!", "BEEFO")
	else:
		say("BEEFO... IS... ANGRY! ...Is that how you say it? BEEFO ANGRY!", "BEEFO")


func _death_start() -> void:
	hit_sign.visible = false
	safe_sign.visible = false
	say("UNCLE BARON! WAIT FOR MEEEE!", "BEEFO")
	open = 1.0
	hatch.rotation.x = -1.9


func _center() -> Vector3:
	return global_position + Vector3(0, 3.0, 0.5)
