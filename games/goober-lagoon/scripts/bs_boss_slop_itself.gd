extends "res://scripts/bs_boss.gd"
## Mission 6 boss: THE SLOP ITSELF. The giggling hive-mind goo that was really
## in charge all along. A mountain of Miracle Slop wearing the Baron's top hat
## (the Baron is stuck in it, waving for help). It cycles through every biome:
## each phase it changes colour and borrows that biome's tricks.
##   beach   -> goo-claw slams + slop gulls
##   city    -> ceiling drip rain + slopheads
##   trench  -> radial bursts + jelly mines
##   launch  -> mortar lobs + rolling barrels
##   space   -> laser sweep + moon-gravity lob rain
## Weak point: the glowing slop heart in its mouth (x1.8 while the mouth is open,
## x0.3 shut). Body x0.45; the two goo arms x0.6 and hurt to touch.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const SLOP := Color("9be33c")
const INK := Color(0.10, 0.07, 0.13)
const ARM_Z := -1.7   # QA4: the goo arms always draw behind the play plane (on-foot heroes vanished inside them); hits are 2D, so the slam still lands
const MOODS := ["beach", "city", "trench", "launch", "space"]
const TINT := {"beach": Color("9be33c"), "city": Color("5fd8c0"), "trench": Color("6a8cff"), "launch": Color("ff9a4a"), "space": Color("c08aff")}

var rig: Node3D
var blob: Node3D
var blob_mi: MeshInstance3D
var heart: Node3D
var jaw: Node3D
var arms: Array = []
var baron: Node3D
var p_body: Node3D
var p_heart: Node3D
var p_arms: Array = []
var ground := 0.0
var plan: Array = []
var volley := 0
var mouth := 0.0
var mood := "beach"
var arm_goal: Array = [Vector3.ZERO, Vector3.ZERO]
var slam_x := 0.0
var _tint_mat: StandardMaterial3D


func _init() -> void:
	harm_states = {"arm": ["slam_hit"]}   # telegraphed attacks only; other contact = a harmless bump
	boss_name = "THE SLOP ITSELF"
	name = "THE SLOP ITSELF"     # hits report a real name, not "@Node3D@..."
	base_hp = 600.0   # QA4: fought on foot now (the Mega Mech is spat out); 4 heroes easy took 30 s at 460
	phase_at = [0.8, 0.6, 0.4, 0.2]
	intro_time = 3.0


## QA4: on foot, arcade with 1-2 heroes was a wall (18 downs in 48 s): 15% less HP there.
func _start() -> void:
	super._start()
	if main != null and not easy() and main.has_method("living_players") and (main.living_players() as Array).size() <= 2:
		max_hp *= 0.85
		hp = max_hp


func _build() -> void:
	ground = arena.position.y
	global_position = Vector3(arena.end.x - 6.5, ground, 0)
	rig = node(self)
	rig.rotation.y = -0.35
	blob = node(rig)
	var b := GM.begin()
	CM.ball(b, 4.2, Color(1, 1, 1), Vector3(0, 4.0, 0), Vector3(1.0, 0.95, 0.85))
	for i in 9:
		var a := -PI * 0.05 + PI * 1.1 * float(i) / 8.0
		CM.ball(b, 0.7, Color(0.9, 0.9, 0.9), Vector3(cos(a) * 3.9, 0.5 + absf(sin(a * 3.0)) * 0.4, sin(a) * 1.5 + 1.0), Vector3(1, 0.7, 1))   # gloopy feet
	bake(blob, b)
	blob_mi = blob.get_child(0) as MeshInstance3D
	_tint_mat = (blob_mi.material_override as StandardMaterial3D).duplicate()
	_tint_mat.vertex_color_use_as_albedo = true
	_tint_mat.albedo_color = SLOP
	blob_mi.material_override = _tint_mat
	var fb := GM.begin()
	for sx in [-1.0, 1.0]:
		CM.ball(fb, 1.0 + (0.25 if sx > 0 else 0.0), Color(1, 1, 1), Vector3(sx * 1.4, 5.6, 3.1), Vector3.ONE, Vector3.ZERO, 20)
		CM.ball(fb, 0.48, INK, Vector3(sx * 1.45 - 0.15, 5.4, 3.95), Vector3(1, 1, 0.4))
		CM.ball(fb, 0.15, Color(1, 1, 1), Vector3(sx * 1.45 + 0.05, 5.6, 4.15), Vector3(1, 1, 0.4))
	# the Baron's top hat, squashed on top
	CM.cyl(fb, 1.2, 1.2, 1.6, INK.lightened(0.1), Vector3(0.6, 8.6, 0), Vector3(0, 0, -12), 18)
	CM.cyl(fb, 1.8, 1.8, 0.15, INK.lightened(0.1), Vector3(0.45, 7.85, 0), Vector3(0, 0, -12), 18)
	CM.cyl(fb, 1.22, 1.22, 0.3, Color("e0393f"), Vector3(0.5, 8.1, 0), Vector3(0, 0, -12), 18)
	# a crown of junk from every biome
	CM.cyl(fb, 0.3, 0.4, 0.6, Color("e0393f"), Vector3(-2.4, 7.2, 0.6), Vector3(0, 0, 25), 12)       # beach: a fez
	CM.box(fb, Vector3(0.2, 1.4, 0.15), Color("e8b64a"), Vector3(-1.4, 8.0, 0.2), Vector3(0, 0, 15))   # city: a deco fin
	CM.ball(fb, 0.45, Color("ff8ad8"), Vector3(2.6, 7.0, 0.8), Vector3(1, 0.7, 1))                     # trench: a jelly
	CM.cyl(fb, 0.0, 0.35, 0.9, Color("e0393f"), Vector3(-3.3, 6.2, 0.8), Vector3(0, 0, 50), 10)        # launch: a rocket nose
	CM.ball(fb, 0.6, Color("c8c8d8"), Vector3(3.3, 6.0, 0.5), Vector3(1, 0.25, 1), Vector3(0, 0, -30)) # space: a dish
	bake(rig, fb)
	jaw = node(rig, Vector3(0, 3.0, 3.2))
	var jb := GM.begin()
	CM.ball(jb, 1.9, Color("3a1430"), Vector3.ZERO, Vector3(1.2, 0.65, 0.3))
	CM.ball(jb, 1.0, Color("ff6f8c"), Vector3(0, -0.6, 0.1), Vector3(1.2, 0.45, 0.3))
	bake(jaw, jb, "noline")
	heart = node(rig, Vector3(0, 3.1, 3.4))
	var hb := GM.begin()
	CM.ball(hb, 0.75, Color("fff27a"), Vector3.ZERO, Vector3(1, 1, 0.6))
	bake(heart, hb, "flat")
	# the Baron, stuck in the goo, waving
	baron = node(rig, Vector3(2.9, 2.2, 2.6))
	var bb := GM.begin()
	CM.ball(bb, 0.42, Color("f7b8a0"), Vector3(0, 0.6, 0))
	CM.ball(bb, 0.25, Color("f4f0e8"), Vector3(-0.15, 0.48, 0.35), Vector3(1.1, 0.35, 0.4), Vector3(0, 0, 18))
	CM.ball(bb, 0.25, Color("f4f0e8"), Vector3(0.15, 0.48, 0.35), Vector3(1.1, 0.35, 0.4), Vector3(0, 0, -18))
	CM.ball(bb, 0.1, INK, Vector3(-0.14, 0.72, 0.36))
	CM.ball(bb, 0.1, INK, Vector3(0.14, 0.72, 0.36))
	CM.cyl(bb, 0.09, 0.09, 0.8, Color("3d3550"), Vector3(0.45, 1.1, 0), Vector3(0, 0, -25), 8)   # waving arm
	CM.ball(bb, 0.14, Color(1, 1, 1), Vector3(0.62, 1.5, 0))
	bake(baron, bb)
	for i in 2:
		var an := node(self, Vector3(-5.0 - i * 2.0, 2.0, ARM_Z))
		var ab := GM.begin()
		CM.ball(ab, 1.1, Color(1, 1, 1), Vector3.ZERO, Vector3(1, 1.2, 1))
		CM.ball(ab, 0.5, Color(1.0, 1.0, 1.0), Vector3(0.2, 0.3, 0.7), Vector3(1, 0.6, 0.5))
		for k in 3:
			CM.ball(ab, 0.35, Color(0.85, 0.85, 0.85), Vector3(-0.6 + k * 0.6, -1.0, 0.3))
		bake(an, ab)
		arms.append(an)
		arm_goal[i] = an.position
	p_body = add_part("body", Rect2(-3.8, 0.0, 7.6, 7.6), Vector3.ZERO, 0.45, -1.0, true)
	p_heart = add_part("heart", Rect2(-5.2, 1.9, 2.8, 2.6), Vector3.ZERO, 0.3, -1.0, false)
	for i in 2:
		p_arms.append(add_part("arm%d" % i, Rect2(-1.1, -1.3, 2.2, 2.6), Vector3.ZERO, 0.6, -1.0, true))
	parts.erase(p_body)
	parts.insert(0, p_body)
	_set_mood("beach")


func _set_mood(m: String) -> void:
	mood = m
	var c: Color = TINT[m]
	_tint_mat.albedo_color = c
	for a in arms:
		for mi in (a as Node3D).find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _tint_mat


func _think(dt: float) -> void:
	match state:
		"intro":
			mouth = 0.5 + sin(st * 12.0) * 0.4
			if st < 0.02:
				say("hee hee hee. HEE HEE HEE. HELLO, LITTLE HEROES.", "THE SLOP")
			if st > 1.6 and st < 1.62:
				say("Help! It's been in charge the whole time! Also I'm stuck!", "SLOP BARON")
		"fight":
			_next()
		"slam", "slam_hit", "slam_back":
			_slam(dt)
		"drips":
			_drips()
		"burst":
			_burst()
		"mortar":
			_mortar()
		"sweep":
			_sweep()
		"minions":
			_minions()
		"giggle":
			mouth = 0.7 + sin(st * 14.0) * 0.3
			if st > 1.4:
				go("fight")
	_animate(dt)


func _next() -> void:
	if plan.is_empty():
		match mood:
			"beach":
				plan = ["slam", "giggle", "slam", "minions", "burst"]
			"city":
				plan = ["drips", "slam", "minions", "drips", "giggle"]
			"trench":
				plan = ["burst", "minions", "slam", "burst", "giggle"]
			"launch":
				plan = ["mortar", "minions", "slam", "mortar", "giggle"]
			_:
				plan = ["sweep", "mortar", "slam", "sweep", "burst", "giggle"]
	volley = 0
	var nx: String = plan.pop_front()
	if nx == "minions" and live_minions() >= 4:
		nx = "giggle"
	go(nx)


func _mouth_pos() -> Vector3:
	return heart.global_position


func _slam(dt: float) -> void:
	# a goo arm rises over the hero (tell), then slams down with a splash ring
	var i := volley % 2
	var a: Node3D = arms[i]
	if st < 0.02:
		slam_x = clampf(tpos().x, arena.position.x + 2.0, global_position.x - 4.5) - global_position.x
		warn(global_position + Vector3(slam_x, 2.0, 1.0), 0.8, 1.1)
	# one timer (st) runs through all three sub-states: state is set directly, not via go()
	if st < 0.85:
		a.position = a.position.lerp(Vector3(slam_x, 8.0, ARM_Z), 5.0 * dt)
		return
	# only the downstroke + splash (after the 0.8 s warning) is "slam_hit" and hurts; the
	# rising tell ("slam") and the arm lying in the goo / going home ("slam_back") just bump
	state = "slam_hit" if st < 1.15 else "slam_back"
	if st < 1.05:
		a.position = a.position.lerp(Vector3(slam_x, 1.1, ARM_Z), 20.0 * dt)
		return
	if st < 1.1:
		_shake(0.5)
		_sfx("boom_m")
		for sx in [-1.0, 1.0]:
			shot(global_position + Vector3(slam_x + sx * 1.2, 0.5, 0), Vector3(sx * 6.0, 0, 0), "enemy", {"life": 2.0})
	if st > 1.7:
		a.position = a.position.lerp(Vector3(-5.0 - i * 2.0, 2.0, ARM_Z), 4.0 * dt)
		if st > 2.2:
			volley += 1
			go("fight")


func _drips() -> void:
	# rain of slop from the ceiling, each with a "!" a beat before
	mouth = 0.6
	var n := 8
	if volley < n and st > 0.2 + volley * 0.35:
		var x := randf_range(arena.position.x + 2.0, global_position.x - 5.0)
		if volley % 3 == 0:
			x = clampf(tpos().x, arena.position.x + 1.0, global_position.x - 5.0)
		var top := arena.end.y - 0.5
		warn(Vector3(x, top - 1.0, 1.0), 0.5, 0.7)
		shot(Vector3(x, top, 0), Vector3(0, -3.0, 0), "enemy_bomb", {"life": 5.0})
		volley += 1
	if volley >= n and st > 0.2 + n * 0.35 + 0.8:
		go("fight")


func _burst() -> void:
	if st < 0.7:
		mouth = st / 0.7
		if st < 0.02:
			warn(_mouth_pos() + Vector3(0, 2.5, 1.0), 0.65)
		return
	var reps := 2 if phase < 3 else 3
	if volley < reps and st > 0.7 + volley * 0.6:
		var n := 12
		for i in n:
			var a := PI * 0.5 + PI * float(i) / float(n - 1) + 0.12 * float(volley % 2)
			shot(_mouth_pos(), Vector3(cos(a), sin(a), 0) * 7.0, "enemy")
		volley += 1
	if st > 0.7 + reps * 0.6 + 0.4:
		go("fight")


func _mortar() -> void:
	mouth = 0.5
	if st < 0.5:
		return
	var n := 4 if phase < 4 else 6
	if volley < n and st > 0.5 + volley * 0.3:
		lob_at(_mouth_pos() + Vector3(0, 1.0, 0), Vector3(tpos().x + randf_range(-3.0, 3.0), ground + 0.3, 0))
		volley += 1
	if volley >= n and st > 0.5 + n * 0.3 + 0.5:
		go("fight")


func _sweep() -> void:
	if st < 0.8:
		mouth = st / 0.8
		if st < 0.02:
			warn(_mouth_pos() + Vector3(0, 2.5, 1.0), 0.7)
		return
	var stp := 0.12 if not easy() else 0.16
	var a := deg_to_rad(120.0 + float(volley) * 6.0)
	if a < deg_to_rad(225.0):
		if st > 0.8 + volley * stp:
			shot(_mouth_pos(), Vector3(cos(a), sin(a), 0) * 15.0, "enemy_laser")
			volley += 1
	elif st > 1.2:
		go("fight")


func _minions() -> void:
	if volley == 0 and st > 0.4:
		volley = 1
		var at := _mouth_pos() + Vector3(-2.0, 1.0, 0)
		match mood:
			"beach":
				minion("slop_gull", at + Vector3(0, 3, 0), {"home_y": at.y + 3.0})
				minion("slop_crab", at)
			"city":
				minion("slophead", at)
				minion("slop_blob", at + Vector3(-1, 0, 0))
			"trench":
				minion("jelly_mine", at + Vector3(-2, 2, 0), {"home_y": at.y + 2.0})
				minion("jelly_mine", at + Vector3(-4, -1, 0), {"home_y": at.y - 1.0})
			"launch":
				minion("barrel_roller", Vector3(at.x, ground + 0.6, 0), {"facing": -1})
				minion("fuel_blob", at)
			_:
				minion("moon_hopper", at)
				minion("goo_eye", at + Vector3(-2, 3, 0), {"home_y": at.y + 3.0})
		for e in get_tree().get_nodes_in_group("bs_enemy"):
			if e.get("kind") != null and e.has_method("launch") and e.get("state") == "idle" and e.global_position.distance_to(at) < 5.0:
				e.launch(Vector3(randf_range(-7.0, -3.0), 6.0, 0))
	if st > 1.2:
		go("fight")


func _on_phase(i: int) -> void:
	plan.clear()
	var m: String = MOODS[mini(i, MOODS.size() - 1)]
	_set_mood(m)
	var lines := ["", "Ooh, how about a little city drizzle?", "Let's go deep. Hee hee.", "Five, four, three... SPLAT!", "To the moon! Wheee!"]
	say(str(lines[mini(i, lines.size() - 1)]), "THE SLOP")
	_boom(_mouth_pos(), 2.5, "m")
	go("giggle")


func _death_start() -> void:
	say("hee... hee... hee... pop.", "THE SLOP")
	var tw := create_tween()
	tw.tween_property(rig, "scale", Vector3(1.2, 0.6, 1.2), 2.2)


func _animate(dt: float) -> void:
	if state != "intro" and state != "giggle" and state != "drips" and state != "mortar":
		if not (state in ["burst", "sweep"]):
			mouth = lerpf(mouth, 0.0, 3.0 * dt)
	jaw.scale = Vector3(1, 0.3 + mouth * 0.9, 1)
	heart.visible = mouth > 0.25
	p_heart.mul = 1.8 if mouth > 0.4 else 0.3
	var w := sin(t * 2.2) * 0.04
	blob.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)
	baron.rotation.z = sin(t * 6.0) * 0.25
	for i in arms.size():
		var a: Node3D = arms[i]
		if not (state in ["slam", "slam_hit", "slam_back"]):
			a.position = a.position.lerp(Vector3(-5.0 - i * 2.0, 2.0 + sin(t * 2.0 + i) * 0.4, ARM_Z), 3.0 * dt)
		(p_arms[i] as Node3D).position = a.position
