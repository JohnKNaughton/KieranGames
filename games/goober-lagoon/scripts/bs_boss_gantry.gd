extends "res://scripts/bs_boss.gd"
## Mission 3 boss: CRANE-O-TRON 3000. The launchpad's rocket-gantry crane robot,
## reprogrammed by the Slop Baron (badly). A tall striped tower on the right
## with a googly-eyed operator cab on top and a long crane arm with a big claw.
## Weak points: the cab (x1.6) and two fuel pods on the tower (x2, breakable,
## each makes it sputter and stagger). Tower x0.5, claw x0.8.
## Attacks: claw SLAM (a shadow + "!" on the hero, then down it comes);
## barrel drops (rolling barrels); missile lobs from the tower; phase 2: a
## low sweeping claw swipe the heroes jump over.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const HAZ := Color("ffb02e")
const RED := Color("e0393f")
const STEEL := Color("9aa6b8")
const INK := Color(0.10, 0.07, 0.13)

var tower: Node3D
var cab: Node3D
var arm: Node3D
var claw: Node3D
var cable: Node3D
var pods: Array = []
var p_cab: Node3D
var p_tower: Node3D
var p_claw: Node3D
var p_pods: Array = []
var ground := 0.0
var top := 12.0
var claw_x := 0.0
var claw_y := 8.0
var claw_rest := 8.0
var plan: Array = []
var volley := 0
var slam_x := 0.0
var shadow: MeshInstance3D
var _land_t := 0.0     # st when the slam claw hit the floor
var _strike_alive := 0  # living heroes when the current strike began (spare-one cap)
var _focus_id := -1      # camera focus: the whole crane (cab face included) above the boss bar


func _init() -> void:
	harm_states = {"claw": ["slam_hit", "swipe_hit"]}   # only the strike itself hurts (after its tell); other contact = a harmless bump
	boss_name = "CRANE-O-TRON 3000"
	name = "CRANE-O-TRON 3000"     # its shots/booms report a real name, not "@Node3D@..."
	base_hp = 460.0
	phase_at = [0.66, 0.33]
	intro_time = 2.4


func _build() -> void:
	ground = arena.position.y
	top = minf(arena.size.y - 2.5, 13.0)
	claw_rest = top - 4.0
	global_position = Vector3(arena.end.x - 3.5, ground, 0)
	tower = node(self)
	var b := GM.begin()
	for i in 6:
		CM.box(b, Vector3(2.2, top / 6.0 - 0.05, 2.0), HAZ if i % 2 == 0 else INK.lightened(0.25), Vector3(0, top / 6.0 * (i + 0.5), 0))
	for sx in [-1.0, 1.0]:
		CM.box(b, Vector3(0.2, top, 0.2), STEEL, Vector3(sx * 1.15, top * 0.5, 1.05))
	CM.box(b, Vector3(3.4, 0.6, 2.6), STEEL.darkened(0.3), Vector3(0, 0.3, 0))
	bake(tower, b)
	for i in 2:
		var pd := node(tower, Vector3(-1.4, top * (0.3 + i * 0.25), 0.4))
		var pb := GM.begin()
		CM.cyl(pb, 0.5, 0.5, 1.6, Color("9be33c"), Vector3.ZERO, Vector3.ZERO, 14)
		CM.cyl(pb, 0.55, 0.55, 0.15, STEEL, Vector3(0, 0.8, 0), Vector3.ZERO, 14)
		CM.cyl(pb, 0.55, 0.55, 0.15, STEEL, Vector3(0, -0.8, 0), Vector3.ZERO, 14)
		CM.ball(pb, 0.18, Color("d6ff8a"), Vector3(-0.25, 0.3, 0.42), Vector3(1, 1.6, 0.5))
		bake(pd, pb)
		pods.append(pd)
	cab = node(self, Vector3(0, top + 1.2, 0))
	var cb := GM.begin()
	CM.box(cb, Vector3(2.6, 2.0, 2.2), Color("4fa3ff"), Vector3.ZERO)
	CM.box(cb, Vector3(2.0, 1.0, 0.1), Color("bfe9ff"), Vector3(0, 0.2, 1.12))
	for sx in [-1.0, 1.0]:
		CM.ball(cb, 0.38, Color(1, 1, 1), Vector3(sx * 0.5, 0.25, 1.2), Vector3(1, 1, 0.5), Vector3.ZERO, 16)
		CM.ball(cb, 0.18, INK, Vector3(sx * 0.55 - 0.1, 0.2, 1.38), Vector3(1, 1, 0.4))
	CM.box(cb, Vector3(1.2, 0.15, 0.05), INK, Vector3(0, -0.55, 1.13))
	CM.ball(cb, 0.25, RED, Vector3(0, 1.2, 0))           # warning beacon
	CM.cyl(cb, 0.2, 0.25, 0.3, RED, Vector3(0.7, 1.15, 0), Vector3.ZERO, 10)   # a tiny fez, of course
	bake(cab, cb)
	arm = node(self, Vector3(0, top + 0.4, 0))
	var ab := GM.begin()
	var reach := arena.size.x - 6.0
	var n := int(reach / 1.5)
	for i in n:
		CM.box(ab, Vector3(1.45, 0.5, 0.6), HAZ if i % 2 == 0 else INK.lightened(0.25), Vector3(-1.5 * (i + 0.5) - 1.0, 0, 0))
	bake(arm, ab)
	claw = node(self)
	claw.scale = Vector3.ONE * 1.6
	var kb := GM.begin()
	# dark gunmetal with a hazard stripe and an ink rim: it reads against the pale launch sky
	CM.box(kb, Vector3(1.75, 0.75, 1.3), INK, Vector3(0, 0.3, 0))
	CM.box(kb, Vector3(1.6, 0.6, 1.2), Color("3a3f4c"), Vector3(0, 0.3, 0.02))
	CM.box(kb, Vector3(1.62, 0.18, 1.22), HAZ, Vector3(0, 0.3, 0.03))
	for sx in [-1.0, 1.0]:
		CM.box(kb, Vector3(0.42, 1.52, 0.7), INK, Vector3(sx * 0.7, -0.5, 0), Vector3(0, 0, sx * -15))
		CM.box(kb, Vector3(0.3, 1.4, 0.6), Color("2c303a"), Vector3(sx * 0.7, -0.5, 0.06), Vector3(0, 0, sx * -15))
		CM.box(kb, Vector3(0.32, 0.25, 0.62), HAZ, Vector3(sx * 0.82, -1.05, 0.08), Vector3(0, 0, sx * -15))
	CM.ball(kb, 0.35, RED, Vector3(0, 0.7, 0.4))
	bake(claw, kb)
	cable = node(self)
	var lb := GM.begin()
	CM.cyl(lb, 0.06, 0.06, 1.0, INK, Vector3(0, -0.5, 0), Vector3.ZERO, 6)
	bake(cable, lb)
	shadow = MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 1.2
	sm.bottom_radius = 1.2
	sm.height = 0.02
	shadow.mesh = sm
	shadow.material_override = load("res://scripts/toon.gd").flat(Color(0.1, 0.05, 0.1, 0.45))
	add_child(shadow)
	shadow.visible = false
	claw_x = -8.0
	claw_y = claw_rest
	p_tower = add_part("tower", Rect2(-1.2, 0, 2.4, top), Vector3.ZERO, 0.5, -1.0, true)
	p_cab = add_part("cab", Rect2(-1.6, top + 0.2, 2.8, 2.0), Vector3.ZERO, 1.6, -1.0, false)
	p_claw = add_part("claw", Rect2(-1.4, -1.9, 2.8, 2.8), Vector3.ZERO, 0.8, -1.0, true)
	for i in 2:
		p_pods.append(add_part("pod%d" % i, Rect2(-0.6, -0.8, 1.2, 1.6), Vector3(-1.5, top * (0.3 + i * 0.25), 0), 2.0, base_hp * 0.07, false))
	parts.erase(p_tower)
	parts.insert(0, p_tower)


func _think(dt: float) -> void:
	match state:
		"intro":
			if st < 0.02:
				say("CRANE-O-TRON 3000 ONLINE. HELLO. PREPARE TO BE TIDIED UP.")
				_frame()
		"fight":
			_next()
		"track":
			var want := clampf(tpos().x - global_position.x, -(arena.size.x - 7.0), -3.0)
			claw_x = move_toward(claw_x, want, (7.0 if phase == 0 else 10.0) * dt)
			claw_y = lerpf(claw_y, claw_rest, 3.0 * dt)
			if st > 1.6:
				go("fight")
		"slam", "slam_hit", "slam_back":
			_slam(dt)
		"barrels":
			_barrels()
		"missiles":
			_missiles()
		"swipe", "swipe_hit":
			_swipe(dt)
		"stagger":
			claw_y = lerpf(claw_y, 1.0, 3.0 * dt)
			if st > 1.6:
				go("fight")
	_place_claw()
	if state in ["slam_hit", "swipe_hit"]:
		_spare_one()
	_animate(dt)


func _next() -> void:
	if plan.is_empty():
		match phase:
			0:
				plan = ["track", "slam", "missiles", "track", "slam", "barrels"]
			1:
				plan = ["track", "slam", "barrels", "missiles", "track", "slam", "slam"]
			_:
				plan = ["swipe", "track", "slam", "missiles", "barrels", "swipe", "slam"]
	volley = 0
	shadow.visible = false
	p_claw.box = Rect2(-1.4, -1.9, 2.8, 2.8)
	go(plan.pop_front())


func _slam(dt: float) -> void:
	if st < 0.02:
		slam_x = claw_x
		shadow.visible = true
		warn(global_position + Vector3(slam_x, 3.0, 1.0), 0.8, 1.1)
	if st < 0.9:
		# the tell ("slam"): the claw winds up over its shadow; touching it is a bump
		shadow.position = Vector3(slam_x, 0.02, 0.5)
		claw_y = lerpf(claw_y, claw_rest + 1.0, 4.0 * dt)
		return
	if volley == 0:
		if state == "slam":
			_strike_alive = _living().size()
		state = "slam_hit"     # the drop: the only part that hurts
		claw_y -= 30.0 * dt
		if claw_y <= 1.6:
			claw_y = 1.6
			volley = 1
			_land_t = st
			_shake(0.6)
			_sfx("boom_m")
			var fx = main.get("fx") if main else null
			if fx != null and fx.has_method("puff"):
				fx.puff(global_position + Vector3(slam_x, 0.2, 0.6), Color(0.9, 0.85, 0.8), 8)
			if phase >= 1:
				for sx in [-1.0, 1.0]:
					shot(global_position + Vector3(slam_x + sx * 1.0, 0.5, 0), Vector3(sx * 6.5, 0, 0), "enemy", {"life": 2.0})
			shadow.visible = false
		return
	if state == "slam_hit" and st > _land_t + 0.15:
		state = "slam_back"    # lying on the floor / going home: a harmless bump
	if st > 2.0:     # sits on the ground a moment: a free shot at the claw
		claw_y = lerpf(claw_y, claw_rest, 3.0 * dt)
		if st > 2.6:
			go("fight")


func _barrels() -> void:
	if st < 0.5:
		return
	var n := 2 if phase < 2 else 3
	if volley < n and st > 0.5 + volley * 0.8 and live_minions() < 5:
		var b := minion("barrel_roller", global_position + Vector3(claw_x, claw_y - 1.0, 0), {"facing": -1})
		volley += 1
	if st > 0.5 + n * 0.8 + 0.3:
		go("fight")


func _missiles() -> void:
	if st < 0.6:
		if st < 0.02:
			warn(cab.global_position + Vector3(0, 2.0, 1.0), 0.55)
		return
	var n := 3 if phase == 0 else 5
	if volley < n and st > 0.6 + volley * 0.3:
		var tx := tpos().x + (float(volley) - float(n - 1) * 0.5) * 2.4
		lob_at(cab.global_position + Vector3(-1.0, 1.0, 0), Vector3(tx, ground + 0.3, 0))
		volley += 1
	if volley >= n and st > 0.6 + n * 0.3 + 0.5:
		go("fight")


func _swipe(dt: float) -> void:
	# the claw drops to knee height at the far side and sweeps right: jump it!
	if st < 0.02:
		say("SWEEPING. SWEEPING. YOU ARE DUST.")
		warn(global_position + Vector3(-(arena.size.x - 7.0) + 2.0, 3.0, 1.0), 0.9)
	if st < 1.0:
		# the tell ("swipe"): the claw drops to the far side with its shadow under it; a bump
		claw_x = lerpf(claw_x, -(arena.size.x - 7.0), 4.0 * dt)
		claw_y = lerpf(claw_y, 1.6, 4.0 * dt)
		p_claw.box = Rect2(-1.4, -1.3, 2.8, 1.2)   # low and jumpable (hero apex ~2.6 m)
		shadow.visible = true
		shadow.position = Vector3(claw_x, 0.02, 0.5)
		return
	if state == "swipe":
		_strike_alive = _living().size()
	state = "swipe_hit"        # the sweep itself: the only part that hurts
	shadow.position = Vector3(claw_x, 0.02, 0.5)
	claw_x = move_toward(claw_x, -3.0, (11.0 if not easy() else 9.0) * dt)
	if claw_x >= -3.01 or st > 4.0:
		p_claw.box = Rect2(-1.4, -1.9, 2.8, 2.8)
		shadow.visible = false
		go("fight")


func _living() -> Array:
	if main == null or not main.has_method("living_players"):
		return []
	return main.living_players()


## One strike never downs the whole squad: if every hero still standing is about to be
## caught by the claw, the one nearest its edge is shoved clear (with a short blink).
func _spare_one() -> void:
	if _strike_alive < 2:
		return
	var alive := _living()
	if alive.is_empty():
		return
	var box: Rect2 = p_claw.bs_box().grow(0.6)
	var inside: Array = []
	for pl in alive:
		if not (pl is Node3D) or not pl.has_method("bs_box"):
			continue
		var iv = pl.get("invuln")
		if iv != null and float(iv) > 0.0:
			return     # someone is already safe this beat
		if (pl.bs_box() as Rect2).intersects(box):
			inside.append(pl)
	if inside.size() < alive.size():
		return
	var best: Node3D = null
	var bd := 1e9
	for pl in inside:
		var x: float = (pl as Node3D).global_position.x
		var dd := minf(absf(x - box.position.x), absf(box.end.x - x))
		if dd < bd:
			bd = dd
			best = pl
	if best != null:
		bump(best, box)
		best.set("invuln", 0.6)


func _place_claw() -> void:
	claw.position = Vector3(claw_x, claw_y, 0)
	var top_y := top + 0.2
	cable.position = Vector3(claw_x, top_y, 0)
	cable.scale = Vector3(1, maxf(0.1, top_y - claw_y - 0.6), 1)
	p_claw.position = claw.position


func _on_phase(i: int) -> void:
	plan.clear()
	say("ERROR. ERROR. I AM VERY CALM." if i == 1 else "MAXIMUM TIDYING MODE.")
	go("stagger")


func _on_part_broken(p: Node3D) -> void:
	var i := p_pods.find(p)
	if i >= 0:
		(pods[i] as Node3D).visible = false
		hp = maxf(1.0, hp - max_hp * 0.06)
		_bar()
		say("FUEL LEAK. THIS IS FINE.")
		plan.clear()
		go("stagger")


func _death_start() -> void:
	say("SHUTTING DOWN. IT WAS NICE TO TIDY YOU.")
	shadow.visible = false
	_unframe()


## Frame the arena floor to the cab's beacon in a 16:9 box with ~3.5 m of deck below the
## floor, so the googly-eyed cab stays on screen and the fight sits above the boss HP bar.
func _frame() -> void:
	if _focus_id >= 0 or main == null:
		return
	var cam = main.get("cam")
	if cam == null or not cam.has_method("add_focus"):
		return
	var y0 := ground - 3.5
	var y1 := ground + top + 5.0   # QA: headroom so the cab face clears the HUD panels
	var h := y1 - y0
	var w := maxf(arena.size.x + 3.0, h * 16.0 / 9.0)
	var cxm := arena.position.x + arena.size.x * 0.5
	_focus_id = cam.add_focus(Rect2(cxm - w * 0.5, y0, w, h), 1.0)


func _unframe() -> void:
	if _focus_id < 0 or main == null or not is_instance_valid(main):
		_focus_id = -1
		return
	var cam = main.get("cam")
	if cam != null and is_instance_valid(cam) and cam.has_method("remove_focus"):
		cam.remove_focus(_focus_id)
	_focus_id = -1


func _exit_tree() -> void:
	_unframe()


func _animate(_dt: float) -> void:
	cab.rotation.z = sin(t * 2.0) * 0.03
	arm.rotation.z = (claw_y - claw_rest) * -0.004
	for i in pods.size():
		(pods[i] as Node3D).rotation.z = sin(t * 3.0 + i) * 0.05
