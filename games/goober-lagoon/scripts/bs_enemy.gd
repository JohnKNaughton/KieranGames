extends Node3D
## BIOSLOP enemy base (FOES). Kinematic: moves with its own ray tests against
## layer 1 (world) and layer 2 (jump-through, only while falling). Data-driven
## by a KINDS row (see bs_enemies.gd); behaviours are small state machines.
## Hittable: groups "bs_hittable" + "bs_enemy", team 1, bs_box(), bs_hit(), alive.
## Sleeps until the camera nears it; animates only when on screen; quietly
## despawns when left far behind the camera.

signal died(e: Node3D)

const Models := preload("res://scripts/bs_foe_models.gd")
const FoeFx := preload("res://scripts/bs_foe_fx.gd")

const GRAV := 26.0
const WAKE_MARGIN := 3.0       # wakes when this close to the visible area
const SLEEP_MARGIN := 10.0     # AI pauses beyond this
const DESPAWN_BEHIND := 14.0   # freed when this far left of the screen

var kind := ""
var spec: Dictionary = {}
var opts: Dictionary = {}
var team := 1
var alive := true
var hp := 1.0
var max_hp := 1.0
var score := 100
var size := Vector2(1, 1)
var anchor := "feet"
var ai := "walk"
var speed := 2.0
var facing := -1
var vel := Vector3.ZERO
var on_floor := false
var hit_wall := false
var grav_on := true
var awake := false
var passive := false
var home := Vector3.ZERO
var state := "idle"
var st := 0.0           # time in state
var t := 0.0
var cd := 1.0           # shot cooldown
var shots_left := 0
var contact := true     # touching a hero hurts them
var touch_dmg := 1.0    # heroes read this too (bs_player._touch_damage); 0 = harmless to touch
var hidden_box := false # worms underground: not hittable

var main: Node = null
var model: Node3D
var body: Node3D
var pupils: Node3D
var gun: Node3D
var glow: Node3D
var legs: Array = []
var wings: Array = []
var spins: Array = []
var props: Array = []
var _meshes: Array = []
var _pupil_home := Vector3.ZERO
var _gun_home := Vector3.ZERO
var _flash := 0.0
var _wob := 0.0
var _recoil := 0.0
var _kb := 0.0
var _tgt: Node3D = null
var _tgt_t := 0.0
var _onscreen := true
var _yaw := 0.0
var _last_from: Node = null
var _assist_slots := {}     # slot -> timestamp t (for Co-Op Crossfire Team Combo!)
var _smoke_cd := 0.0        # Low-HP distress smoke telegraph on heavy foes
var _flash_on := false
var _flash_cd := 0.0   # QA: at most ~4 hit flashes a second, so nothing stays white under 4-player fire
static var _tint_mat: StandardMaterial3D
var _swoop_v := Vector3.ZERO

static var _flash_mat: StandardMaterial3D
# push-apart: walkers are bucketed by 2 m cells once per physics frame
static var _sep_frame := -1
static var _sep_cells := {}
var _sep := 0.0
var quiet_death := false
var squad: Node = null      # bs_foe_squad (formation flyers)
var squad_i := 0
var lift_part: Node3D = null   # balloon / umbrella / parachute hit part
var lift_node: Node3D = null   # its visual
var chute := false             # slow fall while true
var splat_on_land := false
# SLOP+ elites: tougher, faster, gold goo + a tiny crown, and one extra trick
# per family ("hop" walkers, "burst" gunners, "fan" flyers, "ring" blobs/rollers)
const ELITE_HP := 2.0
const ELITE_SPEED := 1.3
var elite := false
var elite_trick := ""
var _hop_cd := 1.5
var _base_overlay: Material = null
static var _gold_mat: ShaderMaterial


func setup(k: String, s: Dictionary, o: Dictionary = {}) -> void:
	kind = k
	spec = s
	opts = o
	max_hp = float(o.get("hp", float(s.get("hp", 3)) * float(o.get("hp_mul", 1.0))))
	hp = max_hp
	score = int(o.get("score", s.get("score", 100)))
	size = s.get("size", Vector2(1, 1))
	anchor = str(s.get("anchor", "feet"))
	ai = str(o.get("ai", s.get("ai", "walk")))
	speed = float(s.get("speed", 2.0)) * float(o.get("speed_mul", 1.0))
	grav_on = bool(s.get("grav", true))
	passive = bool(o.get("passive", false))
	awake = bool(o.get("awake", false))
	facing = int(o.get("facing", -1))
	cd = randf_range(0.6, 1.4) + float(s.get("rate", 2.0)) * 0.3
	# CORE mods (Power Snacks / mutators / SLOP+): enemy_hp, enemy_speed, elite_chance
	var tree := Engine.get_main_loop() as SceneTree
	var m: Node = tree.get_first_node_in_group("bs_main") if tree else null
	var ech := 0.0
	if m != null and m.has_method("mod"):
		if not o.has("hp"):
			max_hp *= float(m.mod("enemy_hp", 1.0))
		speed *= float(m.mod("enemy_speed", 1.0))
		ech = float(m.mod("elite_chance", 0.0))
	elite = bool(o.get("elite", ech > 0.0 and randf() < ech))
	if elite:
		if not o.has("hp"):
			max_hp = max_hp * _elite_hp_k() + 1.0
		speed *= _elite_speed_k()
		score = score * 2
		elite_trick = _trick_for(ai)
	hp = max_hp


func _elite_hp_k() -> float:
	return ELITE_HP


func _elite_speed_k() -> float:
	return ELITE_SPEED


static func _trick_for(a: String) -> String:
	match a:
		"walk", "chase", "leap":
			return "hop"
		"keep", "tank", "turret", "ceiling":
			return "burst"
		"hover", "zerog", "dive", "swoop", "balloon", "chute", "fall", "airship":
			return "fan"
	return "ring"


## Subclasses with their own model builder (DUNEFOES bs_dune_foe.gd) override this.
func _build_model() -> Node3D:
	return Models.build(kind)


func _ready() -> void:
	add_to_group("bs_hittable")
	add_to_group("bs_enemy")
	main = get_tree().get_first_node_in_group("bs_main")
	home = global_position
	if opts.has("home_y"):
		home.y = float(opts["home_y"])
	model = _build_model()
	add_child(model)
	body = model.get_node_or_null("Body")
	pupils = body.find_child("Pupils", true, false) as Node3D
	gun = body.find_child("Gun", true, false) as Node3D
	glow = body.find_child("Glow", true, false) as Node3D
	for n in ["LegA", "LegB"]:
		var l := body.find_child(n, true, false) as Node3D
		if l:
			legs.append(l)
	for n in ["WingL", "WingR"]:
		var w := body.find_child(n, true, false) as Node3D
		if w:
			wings.append(w)
	var sp := body.find_child("Spin", true, false) as Node3D
	if sp:
		spins.append(sp)
	var pr := body.find_child("Prop", true, false) as Node3D
	if pr:
		props.append(pr)
	if pupils:
		_pupil_home = pupils.position
	if gun:
		_gun_home = gun.position
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mi)
	if bool(spec.get("heavy", false)):
		model.scale = Vector3.ONE
	_yaw = _yaw_for(facing)
	model.rotation.y = _yaw
	_ai_init()
	if elite:
		_elite_dress()


# ------------------------------------------------------------------ hittable

func bs_box() -> Rect2:
	if hidden_box or not alive:
		return Rect2(global_position.x, global_position.y, 0, 0)
	var p := global_position
	match anchor:
		"center":
			return Rect2(p.x - size.x * 0.5, p.y - size.y * 0.5, size.x, size.y)
		"hang":
			return Rect2(p.x - size.x * 0.5, p.y - size.y, size.x, size.y)
		_:
			return Rect2(p.x - size.x * 0.5, p.y, size.x, size.y)


func center() -> Vector3:
	var r := bs_box()
	if r.size == Vector2.ZERO:
		return global_position
	return Vector3(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5, 0)


func bs_hit(dmg: float, at: Vector3, hit_kind: String, from: Node) -> void:
	if not alive or hidden_box:
		return
	awake = true
	_last_from = from
	if from != null and max_hp >= 4.0:
		_assist_slots[_slot_of(from)] = t
	hp -= dmg
	_hit_flash(0.09)
	_wob = 1.25
	var push := 1.0 if at.x < global_position.x else -1.0
	if not bool(spec.get("heavy", false)) and anchor != "hang" and ai != "turret":
		_kb = push * (2.5 if dmg < 3.0 else 5.0)
	if hp <= 0.0:
		die(from)


func die(from: Node = null, quiet: bool = false) -> void:
	if not alive:
		return
	alive = false
	quiet_death = quiet
	if lift_part and is_instance_valid(lift_part):
		lift_part.kill()
	remove_from_group("bs_hittable")
	remove_from_group("bs_enemy")
	var c := center()
	if not props.is_empty() and main:
		var ps = main.get("sfx")
		if ps != null and ps.has_method("stop_loop"):
			ps.stop_loop("prop_buzz")   # another flyer on screen picks it up next frame
	if not quiet:
		if main and main.has_method("add_score"):
			main.add_score(_slot_of(from), score, c + Vector3(0, size.y * 0.4, 0))
		_pop_fx(c)
		_sfx("goo_pop", c)
		if randf() < 0.35:
			var barks: Array = load("res://scripts/bs_enemies.gd").BARKS
			bark(str(barks[randi() % barks.size()]), c + Vector3(0, size.y * 0.6 + 0.9, 0))
		if spec.has("split"):
			_split(c)
		if elite:
			_elite_pop(c)
		# Co-Op Crossfire Assist Bonus when 2+ heroes teamed up on a tough foe!
		if main != null and not bool(main.get("brawl")) and max_hp >= 4.0 and (main.players as Array).size() > 1:
			var contributors: Array = []
			for sl_k in _assist_slots.keys():
				if t - float(_assist_slots[sl_k]) <= 2.4:
					contributors.append(int(sl_k))
			if contributors.size() >= 2:
				for sl_c in contributors:
					main.add_score(sl_c, 150, null)
				if main.fx != null:
					main.fx.text(c + Vector3(0, size.y * 0.65 + 0.6, 0), "TEAM COMBO! +150", Color("7dffea"), 1.05)
					main.fx.confetti(c, 14)
		# Explosive chain-reaction shockwave on fuel barrels & jellyfish mines!
		if main != null and main.has_method("explode") and (kind == "barrel_roller" or kind == "jelly_mine"):
			main.explode(c, 3.2, 6.0, 0, "m", from)
	died.emit(self)
	# a squish-pop then gone
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3(1.35, 0.7, 1.35), 0.06)
	tw.tween_property(model, "scale", Vector3(0.01, 0.01, 0.01), 0.08)
	tw.tween_callback(queue_free)


static var _bark_f := -100000      # physics frame of the last death bark
static var _bark_at := Vector3.INF


func bark(txt: String, at: Vector3) -> void:
	# at most one death bark per ~1.5 s in the same stretch of screen (no smears of text)
	var f := Engine.get_physics_frames()
	if f - _bark_f < 90 and _bark_at != Vector3.INF and absf(at.x - _bark_at.x) < 14.0:
		return
	_bark_f = f
	_bark_at = at
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("text"):
		fx.text(at, txt, Color("fff6c8"), 0.8)
	else:
		FoeFx.bark(get_parent(), at, txt)


func _split(c: Vector3) -> void:
	var E = load("res://scripts/bs_enemies.gd")
	var n := int(spec.get("splits", 2))
	for i in n:
		var off := (float(i) - float(n - 1) * 0.5) * 1.0
		var kid: Node3D = E.spawn(str(spec["split"]), c + Vector3(off, 0.2, 0), {"awake": true, "parent": get_parent(), "facing": -1 if off < 0.0 else 1})
		if kid and kid.has_method("launch"):
			kid.launch(Vector3(off * 4.0, 7.0, 0))


## Throw this enemy (splits, boss spawns).
func launch(v: Vector3) -> void:
	vel = v
	on_floor = false
	state = "air"
	st = 0.0


func _slot_of(from: Node) -> int:
	var n: Node = from
	for i in 3:
		if n == null:
			return 0
		var s = n.get("slot")
		if s != null:
			return int(s)
		var d = n.get("driver")
		if d is Node:
			n = d
			continue
		var sh = n.get("shooter")
		if sh is Node:
			n = sh
			continue
		return 0
	return 0


func _pop_fx(c: Vector3) -> void:
	var col: Color = Models.SLOP
	var big := size.x * size.y > 3.0
	if main and main.get("fx") != null:
		var fx = main.get("fx")
		if fx and fx.has_method("goo"):
			fx.goo(c, 18 if big else 11, col)
			if fx.has_method("ring") and (big or elite):
				fx.ring(c, 0.35, 2.5 if big else 1.85, 0.28, Color(1.45, 1.25, 0.42, 0.85) if elite else Color(0.65, 1.45, 0.45, 0.78))
			if fx.has_method("confetti"):
				fx.confetti(c, 22 if big else 12)
			if big and main.has_method("shake"):
				main.shake(0.25)
			return
	FoeFx.goo_pop(get_parent(), c, col, 1.6 if big else 1.0)
	if big and main and main.has_method("shake"):
		main.shake(0.25)


func _sfx(id: String, at: Vector3, db: float = 0.0) -> void:
	if main == null:
		return
	var s = main.get("sfx")
	if s == null:
		return
	if s.has_method("play_at"):
		s.play_at(id, at, db)
	elif s.has_method("play"):
		s.play(id, db)


# ------------------------------------------------------------------ main loop

func _physics_process(dt: float) -> void:
	if not alive:
		return
	if main and bool(main.get("paused")):
		return
	t += dt
	var sr := _screen()
	var p := global_position
	if sr.size.x > 0.0:
		if p.x < sr.position.x - DESPAWN_BEHIND and not bool(opts.get("no_despawn", false)):
			queue_free()
			return
		if not awake:
			awake = sr.grow(WAKE_MARGIN).has_point(Vector2(p.x, p.y)) or (p.x < sr.end.x + WAKE_MARGIN and p.x > sr.position.x)
			if not awake:
				return
		if not sr.grow(SLEEP_MARGIN).has_point(Vector2(p.x, p.y)):
			_onscreen = false
			return
		_onscreen = sr.grow(2.0).has_point(Vector2(p.x, p.y))
	else:
		awake = true
	_tgt_t -= dt
	if _tgt_t <= 0.0 or (_tgt != null and not is_instance_valid(_tgt)):
		_tgt = _nearest()
		_tgt_t = 0.25
	st += dt
	cd -= dt
	if has_method("_ai_" + ai):
		call("_ai_" + ai, dt)
	else:
		_ai_walk(dt)
	if elite:
		_elite_tick(dt)
	if grav_on and anchor == "feet":
		_spread(dt)
	if _kb != 0.0:
		vel.x += _kb
		_kb = 0.0
	if grav_on:
		vel.y -= GRAV * _grav_k() * dt
		vel.y = maxf(vel.y, -2.2 if chute else -30.0)
	_move(dt)
	if not grav_on and anchor != "hang" and ai != "airship" and sr.size.x > 0.0:
		_under_hud(sr, dt)
	if contact:
		_touch()
	if _onscreen:
		_animate(dt)
		if max_hp >= 10.0 and hp > 0.0 and hp <= max_hp * 0.35 and main != null and main.fx != null:
			_smoke_cd -= dt
			if _smoke_cd <= 0.0:
				_smoke_cd = 0.42
				main.fx.puff(center() + Vector3(randf_range(-0.4, 0.4), size.y * 0.35, 0.2), Color(0.28, 0.32, 0.25, 0.85), 3)
		if not props.is_empty() and ai != "airship":
			_prop_buzz()


## AUDIO: one shared propeller buzz loop, kept on whichever prop flyer is on screen.
func _prop_buzz() -> void:
	var s = main.get("sfx") if main else null
	if s != null and s.has_method("start_loop") and s.has_method("loop_at"):
		s.start_loop("prop_buzz", "prop_buzz", -6.0, self, global_position)
		s.loop_at("prop_buzz", global_position)


## Cheap neighbour spread so walkers don't stack: one bucket pass per frame
## (shared by all enemies), then each walker checks its own and adjacent cells.
func _spread(dt: float) -> void:
	var fr := Engine.get_physics_frames()
	if fr != _sep_frame:
		_sep_frame = fr
		_sep_cells.clear()
		for e in get_tree().get_nodes_in_group("bs_enemy"):
			if e.get("anchor") == "feet" and e.get("grav_on") == true and e.alive:
				var c := int(floor((e as Node3D).global_position.x * 0.5))
				if not _sep_cells.has(c):
					_sep_cells[c] = []
				(_sep_cells[c] as Array).append(e)
	var p := global_position
	var cx := int(floor(p.x * 0.5))
	var push := 0.0
	for c2 in [cx - 1, cx, cx + 1]:
		if not _sep_cells.has(c2):
			continue
		for o in _sep_cells[c2]:
			if o == self or not is_instance_valid(o):
				continue
			var op: Vector3 = (o as Node3D).global_position
			if absf(op.y - p.y) > 1.5:
				continue
			var d := p.x - op.x
			var want := minf(1.1, (size.x + float(o.size.x)) * 0.45)
			if absf(d) < want:
				var sgn := signf(d) if absf(d) > 0.01 else (1.0 if get_instance_id() > o.get_instance_id() else -1.0)
				push += sgn * (want - absf(d))
	if push != 0.0:
		_sep = clampf(push, -1.0, 1.0) * minf(1.0, 9.0 * dt)


## QA3: an active flyer (gull, jet goon, ufo) on screen keeps out of the top HUD band, where the
## panels would hide it: it eases down under the band. Fully above the screen (arriving) it's left alone.
func _under_hud(sr: Rect2, dt: float) -> void:
	var b := bs_box()
	if b.size.y <= 0.0 or b.position.y > sr.end.y or b.end.x < sr.position.x or b.position.x > sr.end.x:
		return
	var top := sr.end.y - sr.size.y * 0.19
	if b.end.y > top:
		global_position.y -= minf(b.end.y - top, 14.0 * dt)
		if vel.y > 0.0:
			vel.y = 0.0


func _screen() -> Rect2:
	if main and main.has_method("screen_rect"):
		return main.screen_rect()
	return Rect2()


func _nearest() -> Node3D:
	if main and main.has_method("nearest_player"):
		var n = main.nearest_player(global_position)
		if n is Node3D:
			return n
	return null


func _grav_k() -> float:
	var m = main.get("mission") if main else null
	if m and m.has_method("medium_at"):
		match str(m.medium_at(global_position)):
			"lowgrav":
				return 0.35
			"water":
				return 0.45
			"space":
				return 0.15
	return 1.0


func _touch() -> void:
	if main == null or not main.has_method("living_players"):
		return
	var r := bs_box()
	if r.size == Vector2.ZERO:
		return
	r = r.grow(-0.12)
	if touch_dmg <= 0.0:
		return
	for pl in main.living_players():
		if pl is Node and pl.has_method("bs_box") and pl.has_method("bs_hit"):
			if r.intersects(pl.bs_box()):
				pl.bs_hit(1.0, center(), "touch", self)
				_on_touch(pl)


func _on_touch(_pl: Node) -> void:
	if ai == "roll" or ai == "mine":
		_blow_up()


# ------------------------------------------------------------------ movement

func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var w := get_world_3d()
	if w == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.hit_from_inside = false
	return w.direct_space_state.intersect_ray(q)


func _move(dt: float) -> void:
	var p := global_position
	hit_wall = false
	# horizontal
	var dx := vel.x * dt + _sep
	_sep = 0.0
	if absf(dx) > 0.0001 and grav_on:
		var sgn := signf(dx)
		var y0 := p.y + (size.y * 0.5 if anchor == "feet" else 0.0)
		var hit := _ray(Vector3(p.x, y0, 0), Vector3(p.x + sgn * (size.x * 0.5 + absf(dx)), y0, 0), 1)
		if not hit.is_empty():
			var hx: float = (hit["position"] as Vector3).x
			p.x = hx - sgn * (size.x * 0.5 + 0.01)
			vel.x = 0.0
			hit_wall = true
		else:
			p.x += dx
	else:
		p.x += dx
	# vertical
	var dy := vel.y * dt
	if grav_on and anchor == "feet":
		if vel.y <= 0.0:
			var fh := _ray(Vector3(p.x, p.y + 0.4, 0), Vector3(p.x, p.y + dy - 0.06, 0), 1 | 2)
			if not fh.is_empty() and (fh["position"] as Vector3).y <= p.y + 0.3:
				p.y = (fh["position"] as Vector3).y
				vel.y = 0.0
				on_floor = true
			else:
				p.y += dy
				on_floor = false
		else:
			var ch := _ray(Vector3(p.x, p.y + size.y - 0.1, 0), Vector3(p.x, p.y + size.y + dy, 0), 1)
			if not ch.is_empty():
				vel.y = 0.0
			else:
				p.y += dy
			on_floor = false
	else:
		p.y += dy
	# friction for knockback on the ground
	global_position = Vector3(p.x, p.y, 0.0)


func _ledge_ahead() -> bool:
	if not grav_on or not on_floor:
		return false
	var p := global_position
	var fx := p.x + float(facing) * (size.x * 0.5 + 0.25)
	return _ray(Vector3(fx, p.y + 0.3, 0), Vector3(fx, p.y - 1.2, 0), 1 | 2).is_empty()


# ------------------------------------------------------------------ AI helpers

func _tpos() -> Vector3:
	if _tgt and is_instance_valid(_tgt):
		return _tgt.global_position + Vector3(0, 0.9, 0)
	return global_position + Vector3(float(facing) * 10.0, 0, 0)


func _dx() -> float:
	return _tpos().x - global_position.x


func _face_target() -> void:
	if _tgt:
		var d := _dx()
		if absf(d) > 0.3:
			facing = 1 if d > 0.0 else -1


func _yaw_for(f: int) -> float:
	if bool(spec.get("noface", false)):
		return float(f) * 0.3
	return float(f) * PI * 0.5 * 0.55     # 3/4 turn toward the camera


func muzzle() -> Vector3:
	if gun and is_instance_valid(gun):
		var tip := gun.global_transform * Vector3(0, 0, 0.6)
		return Vector3(tip.x, tip.y, 0)
	return center()


## FOES shot ids -> CORE bullet kinds (bs_bullets.KINDS) + speed.
const SHOTS := {
	"e_ball": ["enemy", 9.0],         # big glowing orange ball
	"e_fast": ["enemy", 13.0],        # same, quicker (bursts)
	"e_rocket": ["enemy_big", 7.0],   # big slow pink ball
	"e_laser": ["enemy_laser", 24.0], # pink streak
	"e_lob": ["enemy_bomb", 10.0],    # arcing bomb (gravity), pops on landing
	"e_drip": ["enemy_bomb", 1.0],    # dropped goo blob
}


## Fire one enemy bullet along dir (bright, readable; CORE draws it).
## shot: a FOES shot id (SHOTS) or a raw bs_bullets kind. spd > 0 overrides speed.
func shoot(dir: Vector3, shot: String = "e_ball", spd: float = 0.0, from: Vector3 = Vector3.INF) -> void:
	if passive or main == null:
		return
	var d := Vector3(dir.x, dir.y, 0)
	if d.length() < 0.01:
		d = Vector3(float(facing), 0, 0)
	d = d.normalized()
	var row: Array = SHOTS.get(shot, [shot, 9.0])
	var sp := spd if spd > 0.0 else float(row[1])
	if _easy():
		sp *= 0.85
	if elite:
		sp *= 1.15
	var at := muzzle() if from == Vector3.INF else from
	fire_vel(at, d * sp, str(row[0]))
	if elite_trick == "fan":
		for a in [-0.28, 0.28]:
			fire_vel(at, d.rotated(Vector3.BACK, a) * sp, str(row[0]))
	_recoil = 1.0


## Low level: a bullet with an exact velocity (bosses use this a lot).
func fire_vel(at: Vector3, v: Vector3, bkind: String, opts2: Dictionary = {}) -> void:
	if main == null:
		return
	var bl = main.get("bullets")
	if bl != null and bl.has_method("spawn"):
		bl.spawn(Vector3(at.x, at.y, 0), v, bkind, 1, self, -1.0, opts2)
	elif main.has_method("fire"):
		main.fire(at, v.normalized(), bkind, 1, self)
	var fx = main.get("fx")
	if fx != null and fx.has_method("muzzle"):
		fx.muzzle(at, v.normalized(), Color(1.0, 0.6, 0.25))
	_sfx("enemy_shot", at, -4.0)


func aim_dir(spread: float = 0.06) -> Vector3:
	var d := _tpos() - muzzle()
	d.z = 0
	return d.normalized().rotated(Vector3.BACK, randf_range(-spread, spread))


## Lob an arcing bomb that lands near `to` (default: the target's feet).
func lob(shot: String = "e_lob", to: Vector3 = Vector3.INF, from: Vector3 = Vector3.INF) -> void:
	if passive:
		return
	var a := muzzle() if from == Vector3.INF else from
	var dst := (_tpos() - Vector3(0, 0.8, 0)) if to == Vector3.INF else to
	dst.x += randf_range(-0.8, 0.8)
	fire_vel(a, lob_vel(a, dst, 18.0), "enemy_bomb")
	_recoil = 1.0


static func lob_vel(a: Vector3, dst: Vector3, g: float) -> Vector3:
	var dx := dst.x - a.x
	var dy := dst.y - a.y
	var tt := clampf(absf(dx) / 7.0, 0.7, 1.5)
	return Vector3(dx / tt, (dy + 0.5 * g * tt * tt) / tt, 0)


func _easy() -> bool:
	return main != null and str(main.get("difficulty")) == "easy"


func _rate() -> float:
	return float(spec.get("rate", 2.0)) * (1.3 if _easy() else 1.0) * (0.75 if elite else 1.0)


func _in_range() -> bool:
	return _tgt != null and _tpos().distance_to(center()) < float(spec.get("range", 16.0))


## Wind-up + burst firing. Call every frame while the foe wants to shoot.
func _gunner(dt: float) -> void:
	if not spec.has("fire") or passive:
		return
	if shots_left > 0:
		if cd <= 0.0:
			if bool(spec.get("lobber", false)) or str(spec["fire"]) == "e_lob":
				lob(str(spec["fire"]))
			else:
				shoot(aim_dir(), str(spec["fire"]))
			shots_left -= 1
			cd = 0.18 if shots_left > 0 else _rate()
		return
	if cd <= 0.0 and _in_range():
		shots_left = int(spec.get("burst", 1)) + (1 if elite_trick == "burst" else 0)
		cd = float(spec.get("windup", 0.35))   # wind-up: a readable squash before the shot
		_wob = 0.6


func _blow_up() -> void:
	if not alive:
		return
	var c := center()
	if main and main.has_method("explode"):
		main.explode(c, 2.4, 1.0, 1, "m")
	else:
		FoeFx.goo_pop(get_parent(), c, Color("ffb02e"), 1.4)
	die(null, true)
	FoeFx.goo_pop(get_parent(), c, Models.SLOP, 1.0)


# ------------------------------------------------------------------ behaviours

func _ai_init() -> void:
	squad = opts.get("squad", null)
	squad_i = int(opts.get("squad_i", 0))
	lift_node = body.find_child("Lift", true, false) as Node3D
	if lift_node and spec.has("lift_box"):
		var Part = load("res://scripts/bs_foe_part.gd")
		lift_part = Part.make(self, self, "lift", spec["lift_box"], Vector3.ZERO, 1.0, float(spec.get("lift_hp", 1.0)), false)
	match ai:
		"ceiling":
			if not opts.has("ceil_y"):
				var p := global_position
				var h := _ray(p, p + Vector3(0, 12, 0), 1)
				if not h.is_empty():
					global_position.y = (h["position"] as Vector3).y
			else:
				global_position.y = float(opts["ceil_y"])
		"worm":
			state = "under"
			hidden_box = true
			body.position.y = -3.0
			contact = false
		"eel":
			awake = awake
		"chute":
			state = "freefall" if float(spec.get("freefall", 0.0)) > 0.0 else "glide"
			chute = state == "glide"
			if lift_node:
				lift_node.visible = chute
			if lift_part:
				lift_part.enabled = chute
		"swoop":
			awake = true
			contact = true


func _ai_walk(dt: float) -> void:
	# patrol; turn at walls and ledges; face and shoot when the hero is near
	if on_floor:
		if hit_wall or _ledge_ahead():
			facing = -facing
		vel.x = lerpf(vel.x, float(facing) * speed, 8.0 * dt)
	if _tgt and absf(_dx()) < 6.0 and st > 1.5 and on_floor:
		_face_target()
		st = 0.0
	_gunner(dt)


func _ai_chase(dt: float) -> void:
	_face_target()
	if on_floor:
		var want := float(facing) * speed
		if _ledge_ahead():
			want = 0.0
		vel.x = lerpf(vel.x, want, 6.0 * dt)
		if hit_wall and st > 0.5:
			vel.y = 7.0
			st = 0.0


func _ai_keep(dt: float) -> void:
	_face_target()
	var d := _dx()
	var keep := float(spec.get("keep", 7.0))
	var want := 0.0
	if absf(d) > keep + 1.5:
		want = signf(d) * speed
	elif absf(d) < keep - 2.5:
		want = -signf(d) * speed * 0.7
	if want != 0.0 and on_floor:
		var f := facing
		facing = int(signf(want))
		if _ledge_ahead() or hit_wall:
			want = 0.0
		facing = f
	if shots_left > 0:
		want = 0.0
	if on_floor:
		vel.x = lerpf(vel.x, want, 6.0 * dt)
	_gunner(dt)


func _ai_tank(dt: float) -> void:
	_ai_keep(dt)
	# a big mortar lob every few seconds, with a telegraph wobble
	if spec.has("lob") and _tgt and not passive:
		if state != "mortar" and st > 4.0:
			state = "mortar"
			st = 0.0
			_wob = 1.0
		elif state == "mortar" and st > 0.6:
			for i in 2:
				lob("e_lob", _tpos() + Vector3(float(i) * 2.0 - 1.0, -0.8, 0), muzzle() + Vector3(0, 0.4, 0))
			state = "idle"
			st = 0.0


func _ai_leap(dt: float) -> void:
	if on_floor:
		vel.x = lerpf(vel.x, 0.0, 10.0 * dt)
		if state == "air":
			state = "crouch"
			st = 0.0
			_wob = 0.8
		if state != "crouch":
			state = "crouch"
			st = 0.0
		if st > randf_range(0.55, 0.9) and _tgt:
			_face_target()
			var d := clampf(absf(_dx()), 1.0, 7.0)
			var j := float(spec.get("jump", 8.0))
			vel = Vector3(float(facing) * minf(speed, d * 1.2), j * randf_range(0.8, 1.05), 0)
			on_floor = false
			state = "air"
			st = 0.0
	_gunner(dt)


func _ai_hover(dt: float) -> void:
	_face_target()
	var side := 1.0 if (get_instance_id() % 2) == 0 else -1.0
	var tx := _tpos().x + side * 5.0
	var ty := home.y + sin(t * 1.7) * 0.6
	var to := Vector3(tx, ty, 0) - global_position
	vel.x = lerpf(vel.x, clampf(to.x, -speed, speed), 2.0 * dt)
	vel.y = lerpf(vel.y, clampf(to.y * 1.5, -speed, speed), 2.5 * dt)
	if bool(spec.get("sputter", false)):
		# the jetpack coughs now and then: a sag + puffs (readable, a bit silly)
		var ph := fmod(t + float(get_instance_id() % 7), 4.0)
		if ph > 3.2:
			vel.y = -2.5
			_wob = 0.5
			if fmod(t, 0.2) < dt:
				_puff(center() + Vector3(0, -0.6, 0), Color(0.5, 0.48, 0.5))
	_gunner(dt)


func _puff(at: Vector3, col: Color) -> void:
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("puff"):
		fx.puff(at, col, 2)


# ---- formation flyers (bs_foe_squad drives the path)
func _ai_swoop(dt: float) -> void:
	if squad == null or not is_instance_valid(squad):
		_ai_dive(dt)
		return
	var r: Array = squad.slot_pos(squad_i)
	var want: Vector3 = r[0]
	var nv := (want - global_position) / maxf(dt, 0.001)
	vel = Vector3.ZERO
	global_position = want
	_swoop_v = _swoop_v.lerp(nv, 0.3)
	if absf(_swoop_v.x) > 0.5:
		facing = 1 if _swoop_v.x > 0.0 else -1
	if bool(r[1]):
		quiet_death = true
		alive = false
		queue_free()
		return
	if bool(r[2]) and cd <= 0.0 and not passive and spec.has("fire"):
		shoot(aim_dir(0.1), str(spec["fire"]))
		cd = 1.2


# ---- goons aloft: balloon floaters (pop it -> they drop)
func _ai_balloon(dt: float) -> void:
	if state == "idle" or state == "float":
		state = "float"
		_ai_hover(dt)
		return
	_ai_fall(dt)


# ---- umbrella floaters and parachute troopers: drift down, then fight on foot
func _ai_chute(dt: float) -> void:
	match state:
		"freefall":
			grav_on = true
			if st > float(spec.get("freefall", 0.6)):
				state = "glide"
				st = 0.0
				chute = true
				_wob = 1.0
				_sfx("chute_fwump", center() + Vector3(0, 1.0, 0))
				if lift_node:
					lift_node.visible = true
				if lift_part:
					lift_part.enabled = true
		"glide":
			grav_on = true
			_face_target()
			vel.x = lerpf(vel.x, clampf(_dx(), -1.0, 1.0) * speed * 0.5 + sin(t * 1.3) * 0.6, 1.5 * dt)
			_gunner(dt)
			if on_floor:
				_land_and_fight()
		_:
			_ai_fall(dt)


func _ai_fall(dt: float) -> void:
	# after the balloon / umbrella / chute is popped
	grav_on = true
	vel.x = lerpf(vel.x, 0.0, 1.0 * dt)
	if body:
		body.rotation.z = sin(t * 18.0) * 0.5     # flailing
	if on_floor:
		if body:
			body.rotation.z = 0.0
		if splat_on_land:
			die(_last_from)
		else:
			_land_and_fight()


func _land_and_fight() -> void:
	chute = false
	if lift_node:
		lift_node.visible = false
	if lift_part and is_instance_valid(lift_part):
		lift_part.kill()
	ai = "keep"
	state = "idle"
	st = 0.0
	anchor = "feet"
	if not spec.has("fire"):
		spec = spec.duplicate()
		spec["fire"] = "e_ball"


## bs_foe_part callbacks (the lift part: balloon / umbrella / chute)
func part_hit(_p: Node3D, _dmg: float, _at: Vector3, _k: String, from: Node) -> void:
	_hit_flash(0.06)
	_last_from = from
	awake = true


func part_broken(p: Node3D) -> void:
	if not alive:
		return
	var at := p.global_position + Vector3(p.box.get_center().x, p.box.get_center().y, 0.3)
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("confetti"):
		fx.confetti(at, 14)
		fx.goo(at, 6, Color("ff5a8a"))
	_sfx("balloon_pop", at)
	_sfx("goon_yell", center())
	if lift_node:
		lift_node.visible = false
	chute = false
	state = "fall"
	st = 0.0
	ai = ai if ai == "chute" or ai == "balloon" else "balloon"
	splat_on_land = randf() < 0.5 or kind == "para_trooper"
	if not splat_on_land:
		chute = true      # a little emergency fez-chute: lands and fights
	vel = Vector3(0, 2.0, 0)
	bark("Uh oh." if splat_on_land else "Whee!", center() + Vector3(0, 1.6, 0))
	if main and main.has_method("add_score"):
		main.add_score(_slot_of(_last_from), 50, at)


func _ai_dive(dt: float) -> void:
	match state:
		"idle", "air":
			state = "hover"
			st = 0.0
		"hover":
			_face_target()
			var tx := _tpos().x - float(facing) * 6.0
			var ty := home.y + sin(t * 2.0) * 0.5
			var to := Vector3(tx, ty, 0) - global_position
			vel.x = lerpf(vel.x, clampf(to.x, -5.0, 5.0), 2.0 * dt)
			vel.y = lerpf(vel.y, clampf(to.y * 2.0, -4.0, 4.0), 3.0 * dt)
			_gunner(dt)
			if st > 2.6 and _tgt and absf(_dx()) < 10.0:
				state = "tell"
				st = 0.0
		"tell":
			vel = vel.lerp(Vector3(0, 1.5, 0), 6.0 * dt)   # rears up: readable
			_wob = 0.8
			if st > 0.5:
				state = "dive"
				st = 0.0
				vel = (_tpos() - center()).normalized() * speed
		"dive":
			if st > 1.1 or global_position.y < _tpos().y - 1.5:
				state = "rise"
				st = 0.0
		"rise":
			vel = vel.lerp(Vector3(float(facing) * 3.0, 6.0, 0), 3.0 * dt)
			if global_position.y > home.y - 0.3 or st > 2.0:
				state = "hover"
				st = 0.0


func _ai_ceiling(dt: float) -> void:
	vel = Vector3.ZERO
	match state:
		"idle":
			if _tgt and absf(_dx()) < 2.8 and cd <= 0.0:
				state = "tell"
				st = 0.0
		"tell":
			_wob = 1.0
			if st > 0.45:
				if spec.has("fire") and not passive:
					fire_vel(global_position + Vector3(0, -size.y, 0), Vector3(0, -1.0, 0), "enemy_bomb")
				cd = _rate()
				state = "idle"
				st = 0.0


func _ai_turret(dt: float) -> void:
	vel.x = 0.0
	_face_target()
	_gunner(dt)


func _ai_roll(dt: float) -> void:
	if state == "idle":
		_face_target()
		state = "roll"
	if on_floor:
		vel.x = lerpf(vel.x, float(facing) * speed, 4.0 * dt)
		if hit_wall:
			facing = -facing
			vel.y = 4.0
	if body:
		body.rotation.z -= vel.x * dt / 0.55


func _ai_mine(dt: float) -> void:
	var b := sin(t * 1.6) * 0.5
	vel.y = (home.y + b - global_position.y) * 2.0
	vel.x = (home.x - global_position.x) * 1.0
	match state:
		"idle":
			if _tgt and _tpos().distance_to(center()) < 2.6:
				state = "arm"
				st = 0.0
		"arm":
			_wob = 1.0
			_flash = 0.05 if fmod(st, 0.16) < 0.08 else 0.0
			if st > 0.7:
				_blow_up()


func _ai_eel(dt: float) -> void:
	var sr := _screen()
	if sr.size.x > 0.0 and global_position.x > sr.end.x + 30.0 and state == "swim":
		queue_free()
		return
	if state == "idle":
		_face_target()
		state = "swim"
		st = 0.0
		_wob = 1.0
	if state == "swim" and st < 0.6:
		vel.x = lerpf(vel.x, 0.0, 6.0 * dt)   # a little wiggle-wind-up first
	else:
		vel.x = float(facing) * speed
	vel.y = cos(t * 3.0) * 0.8


func _ai_zerog(dt: float) -> void:
	var to := _tpos() + Vector3(0, 0.5, 0) - center()
	if to.length() > 3.0:
		vel = vel.lerp(to.normalized() * speed, 0.8 * dt)
	else:
		vel = vel.lerp(Vector3.ZERO, 1.0 * dt)
	vel.y += sin(t * 1.3) * 0.3 * dt
	_face_target()
	_gunner(dt)


func _ai_worm(dt: float) -> void:
	vel = Vector3.ZERO
	match state:
		"under":
			body.position.y = -3.0
			if _tgt:
				var d := _dx()
				global_position.x += clampf(d, -speed * dt, speed * dt)
				if absf(d) < 1.0 and st > 1.2:
					state = "warn"
					st = 0.0
					_worm_ring(true)
					_sfx("land", global_position, -4.0)
		"warn":
			# ~0.8 s telegraph: dirt rumble + a shaking ring on the ground; the worm stops
			# tracking, so heroes can step out of the burst box
			_worm_warn(dt)
			if st > 0.8:
				_worm_ring(false)
				state = "rise"
				st = 0.0
				_sfx("goo_pop", global_position, -6.0)
		"rise":
			body.position.y = lerpf(-3.0, 0.0, minf(1.0, st / 0.35))
			if st > 0.15 and hidden_box:
				hidden_box = false
				contact = false   # its body is a harmless bump; only the burst itself hurts
				_worm_burst()
			if st > 0.55:
				state = "up"
				st = 0.0
				if not passive:
					for i in int(spec.get("burst", 3)):
						var a := deg_to_rad(70.0 + (float(i) - 1.0) * 18.0)
						fire_vel(center() + Vector3(0, 1.0, 0), Vector3(cos(a), sin(a), 0) * 11.0, "enemy_bomb")
		"up":
			_face_target()
			if st > 1.6:
				state = "sink"
				st = 0.0
		"sink":
			body.position.y = lerpf(0.0, -3.0, minf(1.0, st / 0.4))
			if st > 0.25:
				hidden_box = true
				contact = false
			if st > 0.45:
				state = "under"
				st = 0.0


var _wring: MeshInstance3D
var _wpuff := 0.0

func _worm_ring(on: bool) -> void:
	if on and _wring == null:
		_wring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.75
		tm.outer_radius = 1.0
		tm.rings = 16
		tm.ring_segments = 6
		_wring.mesh = tm
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = Color(1.0, 0.55, 0.2)
		_wring.material_override = mt
		_wring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_wring)
		_wring.position = Vector3(0, 0.06, 0)
	if _wring != null:
		_wring.visible = on


func _worm_warn(dt: float) -> void:
	if _wring != null:
		var k := 0.8 + st * 0.5 + sin(t * 40.0) * 0.08
		_wring.scale = Vector3(k, 1.0, k)
		_wring.position.x = sin(t * 55.0) * 0.08
	_wpuff -= dt
	if _wpuff <= 0.0:
		_wpuff = 0.12
		var fx = main.get("fx") if main else null
		if fx != null and fx.has_method("puff"):
			fx.puff(global_position + Vector3(randf_range(-0.6, 0.6), 0.05, 0.3), Color(0.78, 0.74, 0.66), 2)


## The burst hits only heroes standing in its box, and never every living hero at once.
func _worm_burst() -> void:
	if main == null or not main.has_method("living_players"):
		return
	var r := bs_box().grow(-0.12)
	var alive: Array = main.living_players()
	var cap := maxi(1, alive.size() - 1)
	var n := 0
	for pl in alive:
		if n >= cap:
			break
		if pl is Node and pl.has_method("bs_box") and pl.has_method("bs_hit") and r.intersects(pl.bs_box()):
			pl.bs_hit(1.0, center(), "touch", self)
			n += 1


# ------------------------------------------------------------------ looks

func _animate(dt: float) -> void:
	var target_yaw := _yaw_for(facing)
	_yaw = lerp_angle(_yaw, target_yaw, minf(1.0, 10.0 * dt))
	model.rotation.y = _yaw
	var moving := clampf(absf(vel.x) / maxf(0.5, speed), 0.0, 1.0)
	_wob = maxf(0.0, _wob - dt * 3.0)
	_recoil = maxf(0.0, _recoil - dt * 6.0)
	if body:
		var sq := sin(t * 11.0) * 0.05 * moving + sin(t * 2.6) * 0.025
		var wb := sin(t * 38.0) * 0.22 * _wob
		if state == "crouch" and on_floor:
			sq -= minf(0.25, st * 0.5)
		if ai != "worm":
			body.scale = Vector3(1.0 - sq * 0.6 + wb, 1.0 + sq - wb, 1.0 - sq * 0.6 + wb)
		if not on_floor and grav_on and anchor == "feet":
			body.scale = Vector3(0.9, 1.12, 0.9)
		if ai == "eel" or ai == "zerog" or ai == "hover" or ai == "dive":
			body.rotation.z = clampf(-vel.y * 0.05, -0.4, 0.4) * float(facing)
	var ph := t * 11.0
	for i in legs.size():
		(legs[i] as Node3D).rotation.x = sin(ph + PI * i) * 0.7 * moving
	for i in wings.size():
		(wings[i] as Node3D).rotation.z = sin(t * 15.0) * 0.8 * (1.0 if i == 0 else -1.0)
	for s in spins:
		(s as Node3D).rotation.y += dt * 14.0
	for p in props:
		(p as Node3D).rotation.z += dt * 18.0
	if pupils:
		pupils.position = _pupil_home + Vector3(sin(t * 7.3) * 0.025 + clampf(vel.x, -4, 4) * 0.006, cos(t * 9.1) * 0.02 - clampf(vel.y, -6, 6) * 0.006, 0)
	if gun:
		gun.position = _gun_home + Vector3(0, 0, -0.18 * _recoil)
	if glow:
		var g := 1.0 + sin(t * 6.0) * 0.18 + _wob * 0.4
		glow.scale = Vector3(g, g, g)
	_flash -= dt
	_flash_cd -= dt
	var want_flash := _flash > 0.0
	if want_flash != _flash_on:
		_flash_on = want_flash
		var fm := (_tint_material() if _is_big() else _flash_material()) if want_flash else _base_overlay
		for mi in _meshes:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).material_overlay = fm


## A hit flash, capped at ~4 a second per foe.
func _hit_flash(d: float) -> void:
	if _flash_cd <= 0.0:
		_flash = d
		_flash_cd = 0.25


## Big foes (mega blobs, tanks, airships, elites, lots of HP) get the boss-style tint, not white.
func _is_big() -> bool:
	return elite or max_hp >= 12.0 or bool(spec.get("heavy", false))


static func _tint_material() -> StandardMaterial3D:
	if _tint_mat == null:
		_tint_mat = StandardMaterial3D.new()
		_tint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tint_mat.albedo_color = Color(1.0, 0.95, 0.8, 0.3)
		_tint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _tint_mat


static func _flash_material() -> StandardMaterial3D:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.albedo_color = Color(1, 1, 1, 0.75)
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _flash_mat


# ------------------------------------------------------------------ elites (SLOP+)

## Gold goo shimmer on every mesh + a tiny crown on top.
func _elite_dress() -> void:
	_base_overlay = _gold_material()
	for mi in _meshes:
		if is_instance_valid(mi):
			(mi as MeshInstance3D).material_overlay = _base_overlay
	if anchor == "hang":
		return
	var top := size.y + 0.15 if anchor == "feet" else size.y * 0.5 + 0.1
	var cr := Node3D.new()
	cr.name = "Crown"
	cr.position = Vector3(0, top, 0)
	model.add_child(cr)
	var k := clampf(size.x * 0.45, 0.35, 1.2)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffcf3a")
	gold.metallic = 0.6
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color("ff9a1a")
	gold.emission_energy_multiplier = 0.35
	var band := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.42 * k
	cy.bottom_radius = 0.36 * k
	cy.height = 0.22 * k
	cy.radial_segments = 12
	cy.rings = 1
	band.mesh = cy
	band.material_override = gold
	cr.add_child(band)
	for i in 5:
		var a := TAU * float(i) / 5.0
		var sp := MeshInstance3D.new()
		var cn := CylinderMesh.new()
		cn.top_radius = 0.0
		cn.bottom_radius = 0.11 * k
		cn.height = 0.3 * k
		cn.radial_segments = 6
		cn.rings = 1
		sp.mesh = cn
		sp.material_override = gold
		sp.position = Vector3(cos(a) * 0.38 * k, 0.24 * k, sin(a) * 0.38 * k)
		cr.add_child(sp)
	var gem := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08 * k
	sm.height = 0.16 * k
	sm.radial_segments = 8
	sm.rings = 4
	gem.mesh = sm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("ff4f8a")
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gem.material_override = gm
	gem.position = Vector3(0, 0.05 * k, 0.4 * k)
	cr.add_child(gem)


static func _gold_material() -> ShaderMaterial:
	if _gold_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_back;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float band = smoothstep(0.92, 1.0, sin(wp.x * 1.7 + wp.y * 1.1 - TIME * 3.5));
	ALBEDO = mix(vec3(1.0, 0.66, 0.04), vec3(1.0, 0.95, 0.6), clamp(rim * 0.7 + band, 0.0, 1.0));
	ALPHA = clamp(0.3 + rim * 0.55 + band * 0.45, 0.0, 0.95);
}
"""
		_gold_mat = ShaderMaterial.new()
		_gold_mat.shader = sh
	return _gold_mat


## Per-frame elite trick (called after the AI).
func _elite_tick(dt: float) -> void:
	if elite_trick == "hop":
		_hop_cd -= dt
		if _hop_cd <= 0.0 and on_floor and _tgt != null and absf(_tpos().x - global_position.x) < 8.0:
			_hop_cd = randf_range(1.6, 2.6) * (1.4 if _easy() else 1.0)
			vel.y = 9.5
			on_floor = false
			_wob = 0.8


## Elite "ring" trick: a slow ring of goo balls when popped.
func _elite_ring(c: Vector3) -> void:
	var n := 6 if not _easy() else 4
	for i in n:
		var a := TAU * float(i) / float(n) + 0.3
		fire_vel(c, Vector3(cos(a), sin(a), 0) * 4.5, "enemy", {"life": 1.6})


func _elite_pop(c: Vector3) -> void:
	if elite_trick == "ring":
		_elite_ring(c)
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("goo"):
		fx.goo(c, 10, Color("ffcf3a"))
	if fx != null and fx.has_method("text"):
		fx.text(c + Vector3(0, size.y * 0.5 + 1.4, 0), "GOLDEN!", Color("ffd84a"), 0.9)
	if main and main.has_method("spawn_pickup") and randf() < 0.3:
		main.spawn_pickup("gem", c)
