extends Node3D
## The Stingray Touch Pool at Puddlewick Zoo (zoo_island.gd). Origin = pool
## centre at lawn height. A shallow oval pool you can wade into, five smiley
## rays gliding about, a gated pen at the north end.
##   PET: walk up to a ray and press interact: happy flutter, hearts, squeak.
##   RAY WRANGLE (Keeper Marnie): rays scatter and get skittish (they swim
##   away from Wren). Herd all five into the pen before the timer runs out.
##   Penned rays stay put. Zoomies (the speedy one) is the tricky one.
## Rays live in 2D (x/z, pool-local) and are animated only near the camera.

const ZM = preload("res://scripts/zoo_models.gd")
const CM = preload("res://scripts/char_models.gd")
const Toon = preload("res://scripts/toon.gd")
const Spot = preload("res://scripts/zoo_spot.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame start / score / results cards

const RX := 10.0
const RZ := 7.0
const WATER_Y := 0.3
const PEN := Vector2(0.0, -4.4)
const PEN_R := 2.2
const PEN_IN := 1.25     # penned rays' centres stay inside this (body ~0.6 m wide, tail ~1.7 m)
const GAME_TIME := 75.0
const FLEE_R := 3.6
const NAMES := ["Zoomies", "Pancake", "Flapjack", "Sir Glides-a-Lot", "Doris"]
const COLS := [Color("ff9ec4"), Color("8fb8e8"), Color("c9a8e8"), Color("7fd0c0"), Color("f2c58a")]

var island
var rays: Array = []          # Dictionaries: node, pos, vel, goal, penned, flutter, spot, name
var game_on := false
var game_left := 0.0
var wins := 0
var pets := 0
var t := 0.0
var _release_in := 0.0


func build(isl) -> void:
	island = isl
	name = "RayPool"
	var deco: Node3D = isl.deco
	var base := position
	# rim: a ring of low tiled blocks (step over them: 0.4 m)
	var n := 28
	for k in n:
		var a := k * TAU / n
		var p := Vector3(cos(a) * (RX + 0.5), 0.2, sin(a) * (RZ + 0.5))
		var tangent := Vector3(-sin(a) * RX, 0, cos(a) * RZ).normalized()
		var seg_len := TAU * (RX + RZ) * 0.5 / n + 0.35
		var blk := Toon.box(deco, Vector3(seg_len, 0.4, 0.7), Color("fbf6ea"), base + p)
		blk.rotation.y = atan2(-tangent.z, tangent.x)
	var floor_mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.04
	disc.radial_segments = 32
	floor_mi.mesh = disc
	floor_mi.scale = Vector3(RX + 0.3, 1, RZ + 0.3)
	floor_mi.position = Vector3(0, 0.03, 0)
	floor_mi.material_override = Toon.mat(Color("9fdde8"), false)
	add_child(floor_mi)
	var water := MeshInstance3D.new()
	water.mesh = disc
	water.scale = Vector3(RX + 0.3, 1, RZ + 0.3)
	water.position = Vector3(0, WATER_Y, 0)
	var wm := Toon.mat(Color("5ac8e6"), false, 0.25)
	wm = wm.duplicate()
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color.a = 0.45
	water.material_override = wm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.add_to_group("audio_pool")
	add_child(water)
	# pebbles + a few sea-grass tufts on the pool floor
	for k in 16:
		var a := k * 2.4
		var rr := 0.3 + fmod(k * 0.37, 1.0) * 0.6
		Toon.ball(deco, 0.15 + fmod(k * 0.21, 1.0) * 0.12, [Color("e8d8b8"), Color("c8b8a8"), Color("f2a3a3")][k % 3], base + Vector3(cos(a) * RX * rr, 0.06, sin(a) * RZ * rr), Vector3(1, 0.4, 1), false)
	# the pen: a little picket fence with a swing gate facing the pool
	var pc := Vector3(PEN.x, 0, PEN.y)
	for k in 14:
		var a := PI * 0.5 + 0.55 + k * (TAU - 1.1) / 13.0
		Toon.box(deco, Vector3(0.12, 0.9, 0.12), Color("ffd23f"), base + pc + Vector3(cos(a) * (PEN_R + 0.2), 0.45, sin(a) * (PEN_R + 0.2)))
	Toon.add_mesh(deco, Toon.torus_mesh(PEN_R + 0.14, PEN_R + 0.26), Color("e0453a"), base + pc + Vector3(0, 0.75, 0))
	for sx in [-1.0, 1.0]:
		Toon.box(deco, Vector3(0.22, 1.3, 0.22), Color("e0453a"), base + pc + Vector3(sx * 0.95, 0.65, PEN_R + 0.1))
	var pl := Toon.sign_label(self, "RAY PEN", pc + Vector3(0, 1.6, 0), 40, Color("ffe14a"))
	pl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var lbl := Toon.sign_label(self, "STINGRAY TOUCH POOL", Vector3(0, 3.4, -RZ - 1.2), 70, Color("ff9ec4"))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# the rays
	for i in NAMES.size():
		var r := ZM.stingray(COLS[i], 1.35 if i != 0 else 1.15, Color("fbf6ea") if i % 2 == 0 else Color(0, 0, 0, 0))
		add_child(r)
		var a := i * TAU / NAMES.size() + 0.4
		var p := Vector2(cos(a) * RX * 0.55, sin(a) * RZ * 0.4 + 1.0)
		var sp = Spot.new()
		sp.prompt_text = "Pet: " + str(NAMES[i])
		sp.interact_radius = 2.3
		sp.exhibit = "rays"
		sp.on_use = pet.bind(i)
		add_child(sp)
		rays.append({"node": r, "pos": p, "vel": Vector2.ZERO, "goal": p, "penned": false, "flutter": 0.0, "spot": sp, "name": NAMES[i], "ph": randf() * TAU, "yaw": 0.0})
	_place_all()


func _place_all() -> void:
	for r in rays:
		var p: Vector2 = r["pos"]
		(r["node"] as Node3D).position = Vector3(p.x, WATER_Y - 0.12, p.y)
		(r["spot"] as Node3D).position = Vector3(p.x, 0.6, p.y)


func inside(p: Vector2, margin: float = 0.0) -> bool:
	return (p.x * p.x) / ((RX - margin) * (RX - margin)) + (p.y * p.y) / ((RZ - margin) * (RZ - margin)) < 1.0


func in_pen(p: Vector2) -> bool:
	return p.distance_to(PEN) < PEN_R


func penned_count() -> int:
	var n := 0
	for r in rays:
		if r["penned"]:
			n += 1
	return n


func _rand_goal() -> Vector2:
	for k in 12:
		var g := Vector2(randf_range(-RX, RX), randf_range(-RZ, RZ)) * 0.8
		if inside(g, 1.0) and g.distance_to(PEN) > PEN_R + 1.2:
			return g
	return Vector2(0, 2)


# ------------------------------------------------------------------ actions

func pet(i: int) -> void:
	var r: Dictionary = rays[i]
	r["flutter"] = 1.8
	pets += 1
	var n: Node3D = r["node"]
	CM.emote(n, "laugh")
	Sfx.play_at(["ray_squeak", "ray_squeak_b"].pick_random(), n.global_position, 0.12, -2.0)
	Sfx.play_at("ray_flutter", n.global_position, 0.1, -4.0)
	island.hearts(n.global_position + Vector3(0, 0.6, 0), 5)
	var lines := {
		"Zoomies": "Zoomies wiggles so hard it does a little loop. Squee!",
		"Pancake": "Pancake goes completely flat with joy. Flatter than usual, even.",
		"Flapjack": "Flapjack flaps both wings at once and splashes your boots. On purpose.",
		"Sir Glides-a-Lot": "Sir Glides-a-Lot accepts the pat with great dignity. Then squeaks.",
		"Doris": "Doris nuzzles your hand. Doris has decided you are her best friend now.",
	}
	Game.hud.toast(str(lines.get(r["name"], "The ray flutters happily!")), 2.6)
	island.stamp("rays")


func start_wrangle() -> void:
	game_on = true
	game_left = GAME_TIME
	_release_in = 0.0
	for i in rays.size():
		var r: Dictionary = rays[i]
		r["penned"] = false
		var a := i * TAU / rays.size() + 1.0
		r["pos"] = Vector2(cos(a) * RX * 0.6, sin(a) * RZ * 0.35 + 1.6)
		r["vel"] = Vector2.ZERO
		r["goal"] = _rand_goal()
		(r["spot"] as Node).set("enabled", false)
	MG.start("Ray Wrangle", "Wade in and shoo all five rays into the pen. They swim away from you!", [["move", "Wade"]])
	Sfx.play("score_ding")


func _end_wrangle(won: bool) -> void:
	game_on = false
	MG.score("")
	_release_in = 3.0
	if won:
		wins += 1
		Sfx.play("score_ding")
		island.on_wrangle_won(wins == 1 and not Game.flag("zoo_wrangled"))
	else:
		island.on_wrangle_lost(penned_count())


# ------------------------------------------------------------------ runtime

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if game_on:
		var pl = Game.player
		tick(delta, to_local(pl.global_position) if pl else Vector3(99, 0, 99))
		return
	if cam == null or cam.global_position.distance_to(global_position) > 120.0:
		return
	var p = Game.player
	tick(delta, to_local(p.global_position) if p else Vector3(99, 0, 99))


## One step. `wren` = Wren's position in pool-local space (tests pass a fake).
func tick(delta: float, wren: Vector3) -> void:
	t += delta
	var w2 := Vector2(wren.x, wren.z)
	var wading := inside(w2, -0.6) and absf(wren.y) < 1.5
	if _release_in > 0.0:
		_release_in -= delta
		if _release_in <= 0.0:
			for r in rays:
				r["penned"] = false
				r["goal"] = _rand_goal()
				(r["spot"] as Node).set("enabled", true)
	if game_on:
		game_left -= delta
		MG.score("Ray Wrangle   penned %d/%d   %d s" % [penned_count(), rays.size(), int(ceil(game_left))])
	for i in rays.size():
		var r: Dictionary = rays[i]
		var p: Vector2 = r["pos"]
		var v: Vector2 = r["vel"]
		var zoom := i == 0
		var speed := 1.0 if not zoom else 1.7
		var acc := Vector2.ZERO
		if r["penned"]:
			# circle lazily inside the pen
			var a := t * 0.9 + i * 1.3
			var g := PEN + Vector2(cos(a), sin(a)) * PEN_R * 0.45
			acc += (g - p) * 3.0
			speed = 0.6
		else:
			var goal: Vector2 = r["goal"]
			if p.distance_to(goal) < 0.8 or randf() < delta * 0.15:
				r["goal"] = _rand_goal()
				goal = r["goal"]
			acc += (goal - p).normalized() * 1.2
			var dw := p - w2
			var dl := dw.length()
			if game_on and dl < FLEE_R and wading:
				# skittish: swim away from Wren, faster the closer she is
				acc += dw.normalized() * (FLEE_R - dl) * 4.5
				speed = (2.6 if not zoom else 3.4)
			elif not game_on and wading and dl < 4.0 and dl > 1.3:
				acc -= dw.normalized() * 0.6   # curious: come say hello
			if zoom and game_on:
				acc += Vector2(sin(t * 3.1), cos(t * 2.3)) * 1.5
			# keep clear of the pen unless herded into it
			if not game_on:
				var dp := p - PEN
				if dp.length() < PEN_R + 0.8:
					acc += dp.normalized() * 3.0
		# separation
		for j in rays.size():
			if j == i:
				continue
			var d: Vector2 = p - (rays[j]["pos"] as Vector2)
			var l := d.length()
			if l < 1.5 and l > 0.001:
				acc += d / l * (1.5 - l) * 4.0
		v += acc * delta * 2.5
		if v.length() > speed:
			v = v.normalized() * speed
		v *= 1.0 - minf(1.0, delta * 0.4)
		p += v * delta
		# the pool wall
		if not inside(p, 0.7):
			var e := Vector2(p.x / RX, p.y / RZ)
			e = e.normalized() * 0.999
			p = Vector2(e.x * (RX - 0.7), e.y * (RZ - 0.7)) * 0.999
			v *= 0.3
		# penned rays stay well inside the fence (wings + tail included)
		if r["penned"]:
			var dq := p - PEN
			var dql := dq.length()
			if dql > PEN_IN and dql > 0.001:
				p = PEN + dq / dql * move_toward(dql, PEN_IN, delta * 4.0)
				v = v.slide(dq / dql) if v.dot(dq) > 0.0 else v
		if game_on and not r["penned"] and in_pen(p):
			r["penned"] = true
			Sfx.play_at("ray_squeak_b", (r["node"] as Node3D).global_position, 0.1, -2.0)
			Sfx.play_at("ray_flutter", (r["node"] as Node3D).global_position, 0.1, -6.0)
			island.hearts((r["node"] as Node3D).global_position + Vector3(0, 0.5, 0), 2)
		r["pos"] = p
		r["vel"] = v
		r["flutter"] = maxf(0.0, float(r["flutter"]) - delta)
		_pose(r, delta)
	if game_on:
		if penned_count() == rays.size():
			_end_wrangle(true)
		elif game_left <= 0.0:
			_end_wrangle(false)


func _pose(r: Dictionary, delta: float) -> void:
	var n: Node3D = r["node"]
	var p: Vector2 = r["pos"]
	var v: Vector2 = r["vel"]
	var fl: float = r["flutter"]
	var ph: float = r["ph"]
	if v.length() > 0.08:
		r["yaw"] = lerp_angle(float(r["yaw"]), atan2(v.x, v.y), 1.0 - exp(-5.0 * delta))
	var hop := sin(fl * 9.0) * 0.12 if fl > 0.0 else 0.0
	n.position = Vector3(p.x, WATER_Y - 0.14 + sin(t * 1.7 + ph) * 0.03 + absf(hop), p.y)
	n.rotation = Vector3(sin(t * 1.1 + ph) * 0.05 - (0.25 if fl > 0.0 else 0.0), float(r["yaw"]), sin(t * 0.9 + ph) * 0.06)
	var rate := 2.4 + v.length() * 1.6 + (14.0 if fl > 0.0 else 0.0)
	var amp := 0.22 + (0.35 if fl > 0.0 else 0.0)
	var f := sin(t * rate + ph) * amp
	var _gn1 := n.get_node("Body/WingL") as Node3D
	_gn1.rotation.z = -f
	var _gn2 := n.get_node("Body/WingR") as Node3D
	_gn2.rotation.z = f
	(r["spot"] as Node3D).position = Vector3(p.x, 0.6, p.y)


## Tests: steer a fake Wren behind each ray so it flees into the pen.
func autopilot_pos() -> Vector3:
	var best := -1
	var bd := 1e9
	for i in rays.size():
		if rays[i]["penned"]:
			continue
		var d: float = (rays[i]["pos"] as Vector2).distance_to(PEN)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return Vector3(0, 0, RZ - 1.0)
	var rp: Vector2 = rays[best]["pos"]
	var away := (rp - PEN).normalized()
	var wp := rp + away * 1.6
	return Vector3(wp.x, 0, wp.y)
