extends Node3D
## PRISM RUN CITY (Cell 3,5 / Chart D6) — First-Person Mirror's Edge Parkour Island!
## Blinding-white minimalist glass towers + Runner's Vision Crimson-Red wallrun panels,
## springboards, rooftop ducts, zip-bars, and a soaring 45m Glass Sky Spire!
## Features TRUE FIRST-PERSON CAMERA with dynamic +/-16-degree wallrun dutch-tilt,
## wall-to-wall wall-kicks, crouch-slides under vents, auto-ledge mantles, FOV speed
## surge, animated 1st-person red-gloved runner hands, 5 Runner Bags, Time Trial timer,
## and shimmering ethereal breakbeat synth music!

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const NPCScript = preload("res://scripts/npc.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")

const PURE_WHITE := Color("f7f9fc")
const CONCRETE_LT := Color("dde3ec")
const GLASS_BLUE := Color("4fb5ee")
const RUNNER_RED := Color("e61e2a")
const RUNNER_YELLOW := Color("ffd43b")
const DEEP_NAVY := Color("1d2a42")
const STEEL := Color("8895a8")

var _world
var echo_npc
var active := false
var hides_hud := false

# First-person runner physics state
var fp_pos := Vector3.ZERO
var fp_vel := Vector3.ZERO
var fp_yaw := PI
var fp_pitch := 0.0
var fp_tilt := 0.0             # dramatic +/- 16 deg wallrun camera dutch-tilt!
var fp_ground := true
var fp_wallrun := 0            # -1 = wall on left, +1 = wall on right, 0 = none
var fp_wall_n := Vector3.ZERO
var fp_wall_t := 0.0
var fp_wall_cd := 0.0
var fp_slide_t := 0.0
var fp_bob_t := 0.0
var fp_last_cp := Vector3(0, 3.0, 56.0)

# Course progress & collectibles
var run_clock := 0.0
var best_time := 999.0
var spire_pos := Vector3(0, 40.5, -48.0)
var spire_reached := false
var jump_pads: Array = []      # [{pos: Vector3 local, r: float, boost: Vector3}]
var checkpoints: Array = []    # [Vector3 local]
var bags: Array = []           # [{node, pos, got}]
var _cp_idx := 0
var t := 0.0

# HUD & Audio
var _hud: CanvasLayer
var _hud_ctrl: Control
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}
var _step_t := 0.0


func build_steps(w) -> Array:
	_world = w
	name = "PrismRunCity"
	return [_b_base_towers, _b_parkour_course, _b_collectibles_and_life]


func build(w) -> void:
	for c in build_steps(w):
		(c as Callable).call()


func _b_base_towers() -> void:
	Music.register_theme("mirrors", song(), "mirrors", 155.0, true)
	# Crisp modernist white concrete foundation terrace + harbor dock (+Z)
	Toon.land(self, 86.0, 84.0, -5.0, 2.0, CONCRETE_LT)
	var dock := Node3D.new()
	dock.position = Vector3(0, 1.2, 84.0)
	add_child(dock)
	Toon.solid_box(dock, Vector3(7.0, 0.5, 22.0), PURE_WHITE, Vector3(0, 0.0, 6.0))
	Toon.box(dock, Vector3(7.1, 0.14, 22.0), RUNNER_RED, Vector3(0, 0.24, 6.0), Vector3.ZERO, false)
	Toon.ramp(self, Vector3(0, 1.3, 82.0), Vector3(0, 2.2, 68.0), 6.8, PURE_WHITE)

	# Iconic RED RUNNER'S VISION START GATE at z = +60!
	var gate := Node3D.new()
	gate.position = Vector3(0, 2.2, 60.0)
	add_child(gate)
	for sx in [-4.4, 4.4]:
		Toon.solid_box(gate, Vector3(0.7, 6.4, 0.7), RUNNER_RED, Vector3(sx, 3.2, 0))
	Toon.box(gate, Vector3(9.6, 1.2, 0.6), PURE_WHITE, Vector3(0, 6.2, 0))
	Toon.sign_label(gate, "PRISM RUN CITY • FIRST-PERSON PARKOUR", Vector3(0, 6.2, 0.4), 38, RUNNER_RED)


func _b_parkour_course() -> void:
	# Multi-tier blinding-white Mirror's Edge rooftops ascending from y=2.2 -> y=40.5!
	# Every red strip / wallrun panel clearly telegraphs the optimal Runner's Vision path!

	# --- STAGE 1: LAUNCH DECK & SLIDE DUCT (z = 56 -> 26, y = 2.2 -> 8.0) ---
	_tower(Vector3(0, 5.0, 36.0), Vector3(16.0, 5.8, 22.0), PURE_WHITE)
	Toon.ramp(self, Vector3(0, 2.2, 54.0), Vector3(0, 8.0, 47.0), 7.0, RUNNER_RED)
	# Overhead white HVAC vent duct to SLIDE under (clearance 1.65m — standing hits, sliding zooms right under!)
	Toon.solid_box(self, Vector3(12.0, 2.2, 3.6), PURE_WHITE, Vector3(0, 10.75, 36.0))
	Toon.box(self, Vector3(12.2, 0.3, 3.7), RUNNER_RED, Vector3(0, 9.7, 36.0), Vector3.ZERO, false)
	# Red Springboard Pad launching across first rooftop gap!
	_springboard(Vector3(0, 8.05, 26.8), Vector3(0, 14.5, -18.0))
	checkpoints.append(Vector3(0, 8.2, 44.0))

	# --- STAGE 2: TWIN GLASS WALLRUN CANYON (z = 22 -> -6, y = 10.5 -> 16.0) ---
	_tower(Vector3(0, 5.5, 4.0), Vector3(12.0, 11.0, 14.0), PURE_WHITE)
	# Long gleaming crimson-striped LEFT & RIGHT wallrun billboards bridging the gap!
	_wallrun_panel(Vector3(-6.2, 12.8, 17.0), Vector3(1.1, 6.8, 18.0))
	_wallrun_panel(Vector3(6.2, 15.0, -3.5), Vector3(1.1, 6.8, 18.0))
	_wallrun_panel(Vector3(-6.2, 17.5, -18.0), Vector3(1.1, 6.8, 18.0))
	checkpoints.append(Vector3(0, 11.2, 4.0))

	# --- STAGE 3: MID-CITY SKY BRIDGE & SIDE RUNNER LINE (x = -26..+26, z = -12..-34, y = 18.0 -> 28.0) ---
	_tower(Vector3(-24.0, 9.0, -24.0), Vector3(18.0, 18.0, 18.0), PURE_WHITE)
	_tower(Vector3(24.0, 12.5, -24.0), Vector3(18.0, 25.0, 18.0), PURE_WHITE)
	# Dramatic crimson wallrun billboard linking West Tower -> East Tower!
	_wallrun_panel(Vector3(0.0, 22.8, -32.8), Vector3(32.0, 6.5, 1.1))
	_springboard(Vector3(-16.5, 18.05, -26.0), Vector3(20.0, 15.0, -2.0))
	checkpoints.append(Vector3(-24.0, 18.2, -24.0))
	checkpoints.append(Vector3(24.0, 25.2, -24.0))

	# --- STAGE 4: ASCENDING GLASS CHIMNEY WALL-KICKS -> 45m SKY SPIRE! (z = -48, y = 25 -> 40.5) ---
	_tower(Vector3(24.0, 16.0, -46.0), Vector3(14.0, 32.0, 14.0), GLASS_BLUE)
	Toon.ramp(self, Vector3(24.0, 25.0, -33.0), Vector3(24.0, 32.0, -39.5), 6.5, RUNNER_RED)
	# Twin red glass wallrun panels leading straight to the final Sky Spire platform!
	_wallrun_panel(Vector3(12.0, 35.8, -53.2), Vector3(20.0, 6.8, 1.1))
	_springboard(Vector3(17.5, 32.05, -46.0), Vector3(-19.0, 16.0, -1.5))

	# THE SOARING GLASS SKY SPIRE (Goal Beacon at y = 40.5!)
	_tower(Vector3(0, 20.0, -48.0), Vector3(16.0, 40.0, 16.0), PURE_WHITE)
	Toon.box(self, Vector3(16.4, 0.35, 16.4), RUNNER_RED, Vector3(0, 40.1, -48.0), Vector3.ZERO, false)
	# Iconic towering glass needle spire + glowing crimson goal ring!
	Toon.cyl(self, 0.25, 2.2, 22.0, GLASS_BLUE, Vector3(0, 51.0, -48.0), Vector3.ZERO, false, 8)
	var gr := Toon.add_mesh(self, Toon.torus_mesh(3.2, 3.65), RUNNER_RED, Vector3(0, 41.2, -48.0), Vector3.ZERO, false)
	gr.material_override = Toon.mat(RUNNER_RED, false, 2.6)
	Toon.sign_label(self, "★ SKY SPIRE GOAL ★", Vector3(0, 45.2, -48.0), 46, RUNNER_RED)

	# Scenic background pure-white & sapphire glass skyline pillars framing the island!
	var bg_b := GM.begin()
	var skyline := [
		[Vector3(-48, 14, 16), Vector3(14, 28, 14), PURE_WHITE],
		[Vector3(48, 17, 14), Vector3(14, 34, 16), GLASS_BLUE],
		[Vector3(-48, 20, -42), Vector3(16, 40, 16), GLASS_BLUE],
		[Vector3(48, 18, -42), Vector3(14, 36, 14), PURE_WHITE],
		[Vector3(-44, 11, 44), Vector3(12, 22, 12), PURE_WHITE],
		[Vector3(44, 13, 44), Vector3(12, 26, 12), PURE_WHITE],
	]
	for sk in skyline:
		GM.add(bg_b, Toon.box_mesh(sk[1]), GM.xf(sk[0]), sk[2])
		GM.add(bg_b, Toon.box_mesh(Vector3((sk[1] as Vector3).x + 0.3, 0.5, (sk[1] as Vector3).z + 0.3)), GM.xf((sk[0] as Vector3) + Vector3(0, (sk[1] as Vector3).y * 0.5, 0)), RUNNER_RED)
	var smi := MeshInstance3D.new()
	smi.mesh = GM.commit(bg_b)
	smi.material_override = GM.vmat(true)
	add_child(smi)


func _tower(c: Vector3, sz: Vector3, col: Color) -> void:
	Toon.solid_box(self, sz, col, c)
	Toon.box(self, Vector3(sz.x + 0.25, 0.32, sz.z + 0.25), GLASS_BLUE if col == PURE_WHITE else PURE_WHITE, c + Vector3(0, sz.y * 0.5 - 0.1, 0), Vector3.ZERO, false)


func _wallrun_panel(c: Vector3, sz: Vector3) -> void:
	Toon.solid_box(self, sz, PURE_WHITE, c)
	# Unmistakable Mirror's Edge horizontal Runner's Vision crimson racing stripe!
	Toon.box(self, Vector3(sz.x + 0.16, 1.15, sz.z + 0.16), RUNNER_RED, c + Vector3(0, 0.4, 0), Vector3.ZERO, false)


func _springboard(pos: Vector3, boost: Vector3) -> void:
	Toon.box(self, Vector3(4.2, 0.35, 4.2), RUNNER_RED, pos, Vector3.ZERO, false)
	var r := Toon.add_mesh(self, Toon.torus_mesh(1.5, 1.8), RUNNER_YELLOW, pos + Vector3(0, 0.3, 0), Vector3.ZERO, false)
	r.material_override = Toon.mat(RUNNER_YELLOW, false, 2.2)
	jump_pads.append({"pos": pos, "r": 2.9, "boost": boost})


func _b_collectibles_and_life() -> void:
	# 5 Glowing Yellow Runner Messenger Bags tucked along thrilling parkour lines!
	var bag_pts := [
		Vector3(0, 9.2, 32.0),         # right past slide duct
		Vector3(-4.2, 13.8, 17.0),     # mid-wallrun #1!
		Vector3(-24.0, 19.2, -24.0),   # West Tower roof
		Vector3(0.0, 23.6, -30.5),     # mid-wallrun across sky canyon!
		Vector3(24.0, 33.2, -46.0),    # Glass Chimney summit
	]
	for bp in bag_pts:
		var bn := Node3D.new()
		bn.position = bp
		add_child(bn)
		var m := Toon.box(bn, Vector3(0.85, 0.65, 0.32), RUNNER_YELLOW, Vector3.ZERO, Vector3.ZERO, false)
		m.material_override = Toon.mat(RUNNER_YELLOW, false, 1.8)
		Toon.box(bn, Vector3(0.88, 0.14, 0.36), RUNNER_RED, Vector3(0, 0.12, 0), Vector3.ZERO, false)
		bags.append({"node": bn, "pos": bp, "got": false})

	echo_npc = NPCScript.new()
	echo_npc.npc_name = "Faithful Echo"
	echo_npc.position = Vector3(-7.5, 2.2, 65.0)
	echo_npc.look = {"species": "human", "hair": Color("1a1d28"), "shirt": PURE_WHITE, "pants": Color("2a3242")}
	echo_npc.on_talk = func() -> void:
		var bt := ("Best run: %.1fs" % best_time) if best_time < 900.0 else "No run completed yet."
		await Game.say([
			["Faithful Echo", "Follow the red. Step through the Runner Gate to enter First-Person Parkour!"],
			["Faithful Echo", "Jump beside any crimson-striped wall to WALLRUN with full tilt, press {jump} mid-wallrun to WALL-KICK across sky gaps, and press {crouch} to SLIDE under ducts!"],
			["Faithful Echo", "Reach the 45m Sky Spire, collect all 5 yellow Runner Bags, or beat 45 seconds for Gold! " + bt],
		])
	add_child(echo_npc)

	_build_hud()
	_build_audio()


# =================================================================== Enter / Exit First-Person Mode

func _process(delta: float) -> void:
	t += delta
	for i in bags.size():
		if not bool(bags[i]["got"]) and is_instance_valid(bags[i]["node"]):
			var n: Node3D = bags[i]["node"]
			n.rotation.y = t * 2.5 + float(i)
			n.position.y = (bags[i]["pos"] as Vector3).y + sin(t * 3.2 + float(i)) * 0.25

	if not active:
		var p = Game.player
		if p == null or not is_instance_valid(p) or p.pik != null or p.in_boat or p.get("vehicle_ref") != null or p.get("plane_ref") != null:
			return
		if Game.hud and (Game.hud.title_open or Game.hud.dialog_active or Game.hud.menu_open or Game.hud.map_open):
			return
		var lp := to_local(p.global_position)
		if Vector2(lp.x, lp.z).length() < 76.0 and lp.z < 58.0 and lp.y > 0.5:
			_enter_fp(p)


func _enter_fp(p) -> void:
	active = true
	hides_hud = true
	p.pik = self
	if Game.rig:
		Game.rig.pik = self
	p.shape.disabled = true
	p.model.visible = false     # TRUE FIRST-PERSON!
	fp_pos = to_local(p.global_position)
	fp_pos.y = maxf(fp_pos.y, 2.3)
	fp_vel = Vector3.ZERO
	fp_yaw = 0.0                # facing North (-Z toward the course!)
	fp_pitch = 0.0
	fp_tilt = 0.0
	fp_ground = true
	fp_wallrun = 0
	fp_slide_t = 0.0
	fp_last_cp = Vector3(0, 2.4, 56.0)
	run_clock = 0.0
	spire_reached = false
	if Game.rig:
		Game.rig.yaw = 0.0
		Game.rig.pitch = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _hud:
		_hud.visible = true
	if Game.hud:
		Game.hud.set_prompt("")
		Game.hud.toast("RUNNER'S VISION ONLINE! Follow the RED — Jump next to walls to WALLRUN!", 3.6)


func leave() -> void:
	if not active:
		return
	active = false
	hides_hud = false
	var p = Game.player
	if p and is_instance_valid(p):
		if p.pik == self:
			p.pik = null
		p.shape.disabled = false
		p.model.visible = true
		p.global_position = to_global(Vector3(0, 2.35, 68.0))
		p.velocity = Vector3.ZERO
	if Game.rig and Game.rig.pik == self:
		Game.rig.pik = null
		Game.rig.cam.rotation.z = 0.0
	if _hud:
		_hud.visible = false


func mouse_reach(dy: float) -> void:
	var inv := -1.0 if Game.settings.get("invert_y", false) else 1.0
	var sens := 0.0024 * float(Game.settings.get("mouse_sens", 1.0))
	fp_pitch = clampf(fp_pitch - dy * sens * inv, -1.28, 1.28)


func hint_items() -> Array:
	return []


# =================================================================== First-Person Wallrunning & Parkour Physics

func drive(p, delta: float) -> void:
	if not active:
		return
	p.model.visible = false     # stay 100% hidden in true first-person!
	if Game.hud and (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active):
		return

	if Game.pressed("cancel") or (fp_pos.z > 61.5 and fp_pos.y < 5.0 and absf(fp_pos.x) < 12.0):
		leave()
		return

	if not spire_reached:
		run_clock += delta
	fp_wall_cd = maxf(0.0, fp_wall_cd - delta)
	fp_slide_t = maxf(0.0, fp_slide_t - delta)

	# Sync yaw from CameraRig (mouse & right-stick!) + right-stick pitch
	if Game.rig:
		fp_yaw = Game.rig.yaw
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	if absf(stick.y) > 0.12:
		var inv := -1.0 if Game.settings.get("invert_y", false) else 1.0
		fp_pitch = clampf(fp_pitch - stick.y * 2.1 * delta * inv, -1.28, 1.28)

	# Quick 180-degree Mirror's Edge Turn!
	if Game.pressed("roll"):
		fp_yaw = wrapf(fp_yaw + PI, -PI, PI)
		if Game.rig:
			Game.rig.yaw = fp_yaw
		_play_sfx("whoosh")

	# Movement vectors (camera looks along -Z when yaw == 0!)
	var fwd := Vector3(-sin(fp_yaw), 0.0, -cos(fp_yaw)).normalized()
	var right := Vector3(cos(fp_yaw), 0.0, -sin(fp_yaw)).normalized()
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := (right * mv.x + fwd * (-mv.y))
	if wish.length() > 1.0:
		wish = wish.normalized()

	# Parkour Slide!
	if fp_ground and fp_slide_t <= 0.0 and Input.is_action_pressed("crouch") and Vector2(fp_vel.x, fp_vel.z).length() > 7.5:
		fp_slide_t = 0.65
		var sdir := Vector3(fp_vel.x, 0, fp_vel.z).normalized()
		fp_vel.x = sdir.x * 20.5
		fp_vel.z = sdir.z * 20.5
		_play_sfx("whoosh")

	# Horizontal acceleration with Mirror's Edge momentum flow!
	var cur_h := Vector3(fp_vel.x, 0.0, fp_vel.z)
	if fp_wallrun != 0:
		# Locked onto wallrun — crisp forward drive along the wall tangent!
		fp_wall_t += delta
		var tang := fp_wall_n.cross(Vector3.UP).normalized()
		if tang.dot(fwd) < 0.0:
			tang = -tang
		var wspd := maxf(16.5, cur_h.length())
		fp_vel.x = tang.x * wspd
		fp_vel.z = tang.z * wspd
		# Gentle upward arc then light gravity!
		fp_vel.y = lerpf(fp_vel.y, 1.8 if fp_wall_t < 0.45 else -2.2, 1.0 - exp(-5.0 * delta))
		# Wall-Kick off the wall!
		if Game.pressed("jump"):
			fp_vel = (fp_wall_n * 11.5) + (tang * 14.5) + Vector3(0, 12.6, 0)
			fp_wallrun = 0
			fp_wall_cd = 0.22
			_play_sfx("jump")
		elif fp_wall_t > 1.85 or not _probe_wall_side(fp_wallrun)[0]:
			fp_wallrun = 0
			fp_wall_cd = 0.18
	else:
		var top_spd := 18.8 if Input.is_action_pressed("sprint") or wish.length() > 0.7 else 12.0
		if fp_ground:
			if fp_slide_t <= 0.0:
				var accel := 9.0 if wish.length() > 0.1 else 11.0
				cur_h = cur_h.lerp(wish * top_spd, 1.0 - exp(-accel * delta))
				fp_vel.x = cur_h.x
				fp_vel.z = cur_h.z
			if Game.pressed("jump"):
				fp_vel.y = 11.8
				fp_ground = false
				fp_slide_t = 0.0
				_play_sfx("jump")
		else:
			# Air steering + gravity + automatic WALLRUN detection!
			cur_h = cur_h.lerp(cur_h + wish * 6.0 * delta, 0.45)
			if cur_h.length() > 21.0:
				cur_h = cur_h.normalized() * 21.0
			fp_vel.x = cur_h.x
			fp_vel.z = cur_h.z
			fp_vel.y -= 25.5 * delta
			if fp_wall_cd <= 0.0 and cur_h.length() > 6.5 and fp_vel.y > -12.0:
				for side in [-1, 1]:
					var res := _probe_wall_side(side)
					if bool(res[0]):
						fp_wallrun = side
						fp_wall_n = res[1]
						fp_wall_t = 0.0
						fp_vel.y = maxf(fp_vel.y, 4.2)
						_play_sfx("wall")
						break

	# Move + solid wall / ceiling / floor collision + automatic ledge mantle!
	_integrate_fp(delta)

	# Red Springboards!
	for jp in jump_pads:
		if fp_pos.distance_to(jp["pos"]) < float(jp["r"]) and fp_vel.y < 10.0:
			fp_vel = jp["boost"]
			fp_ground = false
			fp_wallrun = 0
			_play_sfx("spring")
			Fx.sparks(to_global(jp["pos"]), RUNNER_RED, 12)

	# Checkpoints, Runner Bags, Fall Respawn & Sky Spire Finish!
	for i in checkpoints.size():
		if fp_pos.distance_to(checkpoints[i]) < 7.0:
			fp_last_cp = (checkpoints[i] as Vector3) + Vector3(0, 0.5, 0)
			_cp_idx = maxi(_cp_idx, i + 1)
	if fp_pos.y < -1.2:
		fp_pos = fp_last_cp
		fp_vel = Vector3.ZERO
		fp_wallrun = 0
		fp_ground = true
		_play_sfx("whoosh")
		if Game.hud:
			Game.hud.toast("Respawned at last rooftop checkpoint!", 1.8)

	var got_bags := 0
	for b in bags:
		if bool(b["got"]):
			got_bags += 1
			continue
		if fp_pos.distance_to(b["pos"]) < 2.6:
			b["got"] = true
			got_bags += 1
			if is_instance_valid(b["node"]):
				b["node"].visible = false
			_play_sfx("bag")
			Fx.sparks(to_global(b["pos"]), RUNNER_YELLOW, 12)
			if got_bags >= 5 and not Game.flag("me_bags"):
				Game.set_flag("me_bags")
				Game.add_glass(60)
				if Game.hud:
					Game.hud.toast("ALL 5 RUNNER BAGS FOUND! (+60 rubies!)", 3.8)

	if not spire_reached and fp_pos.distance_to(spire_pos) < 6.0:
		spire_reached = true
		best_time = minf(best_time, run_clock)
		_play_sfx("win")
		Fx.sparks(to_global(spire_pos), RUNNER_RED, 22)
		if not Game.flag("me_spire"):
			Game.set_flag("me_spire")
			Game.add_glass(60)
		if run_clock <= 45.0 and not Game.flag("me_gold"):
			Game.set_flag("me_gold")
			Game.add_glass(80)
			if Game.hud:
				Game.hud.toast("GOLD TIME TRIAL! %.1fs! (+80 rubies!)" % run_clock, 4.2)
		elif Game.hud:
			Game.hud.toast("SKY SPIRE REACHED in %.1fs! Press {cancel} to exit or keep freerunning!" % run_clock, 4.0)

	# Footstep rhythm
	var hspd := Vector2(fp_vel.x, fp_vel.z).length()
	if (fp_ground and fp_slide_t <= 0.0 and hspd > 3.0) or fp_wallrun != 0:
		fp_bob_t += delta * (12.5 if fp_wallrun != 0 else clampf(hspd * 0.72, 6.0, 12.0))
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.22 if fp_wallrun != 0 else 0.30
			_play_sfx("step")

	p.global_position = to_global(fp_pos)
	p.velocity = fp_vel
	if _hud_ctrl:
		_hud_ctrl.queue_redraw()


func _probe_wall_side(side: int) -> Array:
	var w3 := get_world_3d()
	if w3 == null:
		return [false, Vector3.ZERO]
	var right := Vector3(cos(fp_yaw), 0.0, -sin(fp_yaw)).normalized()
	var wp := to_global(fp_pos) + Vector3(0, 1.15, 0)
	var q := PhysicsRayQueryParameters3D.create(wp, wp + right * float(side) * 1.45, 1)
	var h := w3.direct_space_state.intersect_ray(q)
	if h.is_empty():
		return [false, Vector3.ZERO]
	var n: Vector3 = h["normal"]
	if absf(n.y) > 0.35:
		return [false, Vector3.ZERO]
	return [true, n.normalized()]


func _integrate_fp(delta: float) -> void:
	var w3 := get_world_3d()
	if w3 == null:
		fp_pos += fp_vel * delta
		return
	var h_step := Vector3(fp_vel.x, 0.0, fp_vel.z) * delta
	var eye_h := 0.72 if fp_slide_t > 0.0 else 1.45
	# Horizontal sweep + auto-ledge mantle!
	if h_step.length() > 0.001:
		var wp := to_global(fp_pos) + Vector3(0, eye_h * 0.65, 0)
		var q := PhysicsRayQueryParameters3D.create(wp, wp + h_step + h_step.normalized() * 0.55, 1)
		var h := w3.direct_space_state.intersect_ray(q)
		if h.is_empty():
			fp_pos += h_step
		else:
			# Check automatic Mirror's Edge Ledge Vault / Mantle (if clear 1.6m above)!
			var top_o := to_global(fp_pos) + Vector3(0, 2.35, 0)
			var q2 := PhysicsRayQueryParameters3D.create(top_o, top_o + h_step.normalized() * 1.35, 1)
			if w3.direct_space_state.intersect_ray(q2).is_empty() and fp_vel.y > -8.0:
				fp_pos.y += 1.45
				fp_pos += h_step.normalized() * 0.75
				fp_vel.y = maxf(fp_vel.y, 4.0)
				_play_sfx("jump")
			else:
				var n: Vector3 = h["normal"]
				var slide_v := Vector3(fp_vel.x, 0, fp_vel.z).slide(Vector3(n.x, 0, n.z).normalized())
				fp_vel.x = slide_v.x
				fp_vel.z = slide_v.z
				fp_pos += slide_v * delta
	# Vertical sweep
	var next_y := fp_pos.y + fp_vel.y * delta
	var wcur := to_global(Vector3(fp_pos.x, fp_pos.y, fp_pos.z))
	var fq := PhysicsRayQueryParameters3D.create(wcur + Vector3(0, 1.35, 0), wcur + Vector3(0, -maxf(1.8, absf(fp_vel.y * delta) + 0.8), 0), 1)
	var fh := w3.direct_space_state.intersect_ray(fq)
	if not fh.is_empty():
		var fy := to_local(fh["position"]).y
		if next_y <= fy + 0.14 and fp_vel.y <= 0.0:
			fp_pos.y = fy
			fp_vel.y = 0.0
			fp_ground = true
			fp_wallrun = 0
			return
	fp_pos.y = next_y
	fp_ground = false


func cam_overlay(rig, delta: float) -> void:
	if not active:
		return
	if Game.player and is_instance_valid(Game.player):
		Game.player.model.visible = false
	var want_tilt := (deg_to_rad(16.0) * float(fp_wallrun)) if fp_wallrun != 0 else 0.0
	fp_tilt = lerpf(fp_tilt, want_tilt, 1.0 - exp(-10.0 * delta))
	var eye_y := 0.85 if fp_slide_t > 0.0 else 1.72
	var bob := sin(fp_bob_t) * 0.075 if (fp_ground and Vector2(fp_vel.x, fp_vel.z).length() > 3.5) or fp_wallrun != 0 else 0.0
	var eye_p := to_global(fp_pos) + Vector3(0, eye_y + bob, 0)
	rig.cam.global_position = eye_p
	var b := Basis(Vector3.UP, fp_yaw) * Basis(Vector3.RIGHT, fp_pitch) * Basis(Vector3.BACK, fp_tilt)
	rig.cam.global_basis = b
	var hspd := Vector2(fp_vel.x, fp_vel.z).length()
	var want_fov := 80.0 + clampf((hspd - 8.0) * 1.4, 0.0, 16.0) + (5.0 if fp_wallrun != 0 else 0.0)
	rig.cam.fov = lerpf(rig.cam.fov, want_fov, 1.0 - exp(-8.0 * delta))


# =================================================================== Minimalist Glass HUD & Ethereal Synth Music

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 19
	_hud.visible = false
	add_child(_hud)
	_hud_ctrl = Control.new()
	_hud_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_ctrl.draw.connect(_draw_hud)
	_hud.add_child(_hud_ctrl)


func _draw_hud() -> void:
	var c := _hud_ctrl
	var sz := c.size
	var f := UI.font_title()
	var fb := UI.font()
	var hspd := Vector2(fp_vel.x, fp_vel.z).length()

	# Subtle minimalist center Mirror's Edge runner dot reticle!
	c.draw_circle(sz * 0.5, 4.0, Color(1, 1, 1, 0.9))
	c.draw_circle(sz * 0.5, 2.2, RUNNER_RED)

	# Pumping First-Person Red-Gloved Runner Forearms at bottom edges when sprinting/wallrunning!
	if hspd > 4.0:
		var pump := sin(fp_bob_t) * 28.0
		var l_arm := Vector2(sz.x * 0.16, sz.y - 44.0 + pump)
		var r_arm := Vector2(sz.x * 0.84, sz.y - 44.0 - pump)
		c.draw_line(l_arm + Vector2(-50, 90), l_arm, Color("f2d5be"), 34.0, true)
		c.draw_circle(l_arm, 22.0, Color("1f2430"))
		c.draw_line(r_arm + Vector2(50, 90), r_arm, Color("f2d5be"), 34.0, true)
		c.draw_circle(r_arm, 24.0, RUNNER_RED)   # Iconic single red runner's glove!

	# Radial momentum speed-lines when flying fast or wallrunning!
	if hspd > 15.0 or fp_wallrun != 0:
		var a := clampf((hspd - 13.0) / 10.0, 0.18, 0.55)
		var ctr := sz * 0.5
		for k in 16:
			var ang := float(k) * TAU / 16.0 + sin(t * 2.0 + float(k)) * 0.04
			var d := Vector2(cos(ang), sin(ang))
			c.draw_line(ctr + d * (sz.y * 0.36), ctr + d * (sz.x * 0.62), Color(1, 1, 1, a * 0.55), 2.0)

	# Clean glass Mirror's Edge top-left readout
	UI.draw_rr(c, Rect2(22, 18, 300, 92), Color(0.96, 0.98, 1.0, 0.86), 10.0)
	c.draw_rect(Rect2(22, 18, 8, 92), RUNNER_RED)
	UI.draw_text(c, f, Vector2(44, 54), "%.2f s" % run_clock, 30, DEEP_NAVY, 0)
	var st := "WALLRUN!" if fp_wallrun != 0 else ("SLIDING" if fp_slide_t > 0.0 else ("SPIRE CLEAR!" if spire_reached else "FLOW %.0f km/h" % (hspd * 2.8)))
	var bags_n := 0
	for b in bags:
		if bool(b["got"]):
			bags_n += 1
	UI.draw_text(c, fb, Vector2(44, 88), "%s  •  Bags %d/5" % [st, bags_n], 17, RUNNER_RED if fp_wallrun != 0 else DEEP_NAVY, 0)

	var hint := Game.fmt("FIRST-PERSON: Jump by RED walls to Wallrun  •  {jump} Wall-Kick  •  {crouch} Slide  •  {roll} 180° Turn  •  {cancel} Exit")
	UI.draw_text(c, fb, Vector2(0, sz.y - 24), hint, 16, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER, sz.x)


func _build_audio() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_sfx.volume_db = -6.0
	add_child(_sfx)
	var mk := preload("res://scripts/ghibli_seaplane.gd")
	_wavs["step"] = mk._make_tone_sweep(0.06, 180.0, 90.0, 0.25, true)
	_wavs["jump"] = mk._make_tone_sweep(0.15, 280.0, 620.0, 0.34, false)
	_wavs["wall"] = mk._make_tone_sweep(0.18, 360.0, 520.0, 0.36, true)
	_wavs["whoosh"] = mk._make_tone_sweep(0.22, 520.0, 180.0, 0.32, true)
	_wavs["spring"] = mk._make_tone_sweep(0.26, 320.0, 980.0, 0.42, false)
	_wavs["bag"] = mk._make_tone_sweep(0.24, 700.0, 1400.0, 0.40, false)
	_wavs["win"] = mk._make_tone_sweep(0.45, 520.0, 1240.0, 0.48, false)


func _play_sfx(nm: String) -> void:
	if _sfx and _wavs.has(nm):
		_sfx.stream = _wavs[nm]
		_sfx.pitch_scale = randf_range(0.95, 1.07)
		_sfx.play()


## Shimmering Ethereal Breakbeat Electronic ("Still Alive" Mirror's Edge vibe!)
static func song() -> Dictionary:
	var M := "A5:0.5 E5:0.5 B5:0.5 E5:0.5 C6:1 B5:0.5 A5:0.5 | G5:0.5 D5:0.5 A5:0.5 D5:0.5 B5:1 A5:0.5 G5:0.5 | F5:0.5 C5:0.5 G5:0.5 C5:0.5 A5:1 G5:0.5 F5:0.5 | E5:1.5 G5:0.5 B5:2"
	return {
		"bpm": 136, "bpb": 4, "echo": 0.32,
		"chords": "Am G F Em | Am G F E",
		"parts": [
			{"inst": "glock", "vol": 0.44, "pan": 0.35, "notes": M + " " + M},
			{"inst": "strings", "vol": 0.28, "seq": "c*", "low": 57},
			{"inst": "flute", "vol": 0.30, "pan": -0.35, "notes": "-:16 " + M},
			{"inst": "bass", "vol": 0.46, "seq": "0:1.5 0:0.5 -:0.5 0:0.5 2:1", "low": 33},
			{"kit": "k..k..x...k.x...", "step": 0.25, "vol": 0.38},
			{"kit": "h.h.hhh.h.h.hhh.", "step": 0.25, "vol": 0.14},
		],
	}
