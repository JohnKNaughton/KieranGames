extends Node3D
## ROLL-A-MARI ATOLL (Cell 4,5 / Chart E6) — Katamari Damacy Surprise Knockoff!
## Step past the Royal Rainbow Crown Gate and the theatrical King of All Goobers
## hands you a sticky magic Katamari sphere! Start tiny (60 cm) rolling up sushi,
## rubber ducks, traffic cones, crabs, and beach balls -> grow to roll up bicycles,
## sheep, benches, beach umbrellas -> grow MASSIVE to swallow palm trees, pastel vans,
## cottages, windmills, and lighthouses! Every rolled object visibly sticks right
## onto your spinning Katamari ball to upbeat Shibuya-Kei jazzy funk!

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const NPCScript = preload("res://scripts/npc.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")

const GRASS := Color("62d26f")
const SAND := Color("ffe59c")
const ROAD := Color("f7ede2")
const PINK := Color("ff6cb8")
const CYAN := Color("4ae8e0")
const LIME := Color("a8f53d")
const GOLD := Color("ffd43b")
const CORAL := Color("ff5c5c")
const PURPLE := Color("8854ff")

const MAX_STUCK_VISUALS := 42

var _world
var king_npc
var active := false
var hides_hud := false

# Katamari ball physics & growth state
var km_root: Node3D
var km_sphere: Node3D
var km_core_mesh: MeshInstance3D
var km_pos := Vector3.ZERO
var km_vel := Vector3.ZERO
var km_yaw := PI
var km_radius := 0.60         # grows from 0.60m -> 5.5m+ (diameter 1.2m -> 11m+!)
var km_ground := true
var km_dash_t := 0.0
var km_bonk_t := 0.0

var props: Array = []         # [{node, pos, size, label, col, picked, orig_parent}]
var stuck_visuals: Array = [] # capped to MAX_STUCK_VISUALS for buttery 60 FPS!
var picked_count := 0
var last_pick_name := ""
var last_pick_t := 0.0
var t := 0.0

# HUD & Audio
var _hud: CanvasLayer
var _hud_ctrl: Control
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}


func build_steps(w) -> Array:
	_world = w
	name = "RollAMariAtoll"
	return [_b_island, _b_rollable_world, _b_king_and_hud]


func build(w) -> void:
	for c in build_steps(w):
		(c as Callable).call()


func _b_island() -> void:
	Music.register_theme("katamari", song(), "katamari", 155.0, true)
	# Vibrant toy-box Japanese coastal island with sunny plaza & pastel beach ring!
	Toon.land(self, 92.0, 90.0, -5.0, 1.0, SAND)
	Toon.land(self, 78.0, 76.0, 1.0, 2.2, GRASS)
	# Toy-town pastel promenade cross-roads
	Toon.box(self, Vector3(14.0, 0.14, 130.0), ROAD, Vector3(0, 2.26, -2.0), Vector3.ZERO, false)
	Toon.box(self, Vector3(130.0, 0.14, 14.0), ROAD, Vector3(0, 2.26, 0.0), Vector3.ZERO, false)
	Toon.cyl(self, 16.0, 16.0, 0.16, GOLD, Vector3(0, 2.27, 0.0), Vector3.ZERO, false, 20)
	Toon.cyl(self, 13.0, 13.0, 0.18, ROAD, Vector3(0, 2.28, 0.0), Vector3.ZERO, false, 20)

	# Arrival dock (+Z) + Royal Rainbow Crown Gate
	var dock := Node3D.new()
	dock.position = Vector3(0, 1.1, 86.0)
	add_child(dock)
	Toon.solid_box(dock, Vector3(7.2, 0.5, 22.0), Color("b87a48"), Vector3(0, 0.0, 6.0))
	Toon.ramp(self, Vector3(0, 1.2, 84.0), Vector3(0, 2.2, 71.0), 7.0, ROAD)

	var gate := Node3D.new()
	gate.position = Vector3(0, 2.2, 65.0)
	add_child(gate)
	for sx in [-4.8, 4.8]:
		Toon.cyl(gate, 0.45, 0.45, 7.6, PINK, Vector3(sx, 3.8, 0))
		Toon.ball(gate, 0.85, GOLD, Vector3(sx, 7.8, 0))
	Toon.add_mesh(gate, Toon.torus_mesh(4.6, 5.1), CYAN, Vector3(0, 6.8, 0), Vector3(90, 0, 0), false)
	Toon.sign_label(gate, "ROLL-A-MARI ATOLL • ROLL IT ALL!", Vector3(0, 8.8, 0), 42, GOLD)


func _b_rollable_world() -> void:
	var g := 2.2
	var rng := RandomNumberGenerator.new()
	rng.seed = 202699

	# --- TIER 1: TINY TRINKETS (size 0.35..0.75m, 52 items — instant dopamine rolling!) ---
	var t1_defs := [
		["Sushi Roll", 0.36, CORAL, "box", Vector3(0.45, 0.32, 0.65)],
		["Rubber Duck", 0.44, GOLD, "ball", Vector3(0.42, 0.38, 0.50)],
		["Traffic Cone", 0.52, Color("ff7a29"), "cone", Vector3(0.32, 0.72, 0.32)],
		["Beach Ball", 0.58, CYAN, "ball", Vector3(0.55, 0.55, 0.55)],
		["Lucky Crab", 0.48, CORAL, "box", Vector3(0.62, 0.28, 0.48)],
		["Potted Tulip", 0.56, PINK, "cyl", Vector3(0.32, 0.68, 0.32)],
		["Toy Crate", 0.64, Color("d49a5a"), "box", Vector3(0.68, 0.68, 0.68)],
		["Melon", 0.46, LIME, "ball", Vector3(0.44, 0.44, 0.44)],
	]
	for i in 52:
		var a := float(i) * 0.41 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(8.0, 56.0)
		var p := Vector3(cos(a) * r, g, sin(a) * r)
		if p.z > 54.0 and absf(p.x) < 12.0:
			p.z -= 26.0
		var td: Array = t1_defs[i % t1_defs.size()]
		_spawn_prop(str(td[0]), p, float(td[1]), td[2], str(td[3]), td[4])

	# --- TIER 2: MEDIUM TOWN PROPS (size 0.95..1.9m, 38 items!) ---
	var t2_defs := [
		["Park Bench", 1.15, Color("a86838"), "box", Vector3(1.9, 0.75, 0.85)],
		["Beach Umbrella", 1.35, PINK, "cone", Vector3(1.4, 2.1, 1.4)],
		["Woolly Sheep", 1.20, Color("fcfaf5"), "ball", Vector3(0.95, 0.85, 1.35)],
		["Vending Machine", 1.55, CORAL, "box", Vector3(1.15, 2.05, 0.95)],
		["Pastel Scooter", 1.30, CYAN, "box", Vector3(0.75, 1.1, 1.75)],
		["Fire Hydrant", 1.00, Color("e63232"), "cyl", Vector3(0.42, 1.25, 0.42)],
		["Market Stall", 1.80, GOLD, "box", Vector3(2.4, 2.1, 1.6)],
	]
	for i in 38:
		var a := float(i) * 0.53
		var r := rng.randf_range(16.0, 66.0)
		var p := Vector3(cos(a) * r, g, sin(a) * r)
		if p.z > 50.0 and absf(p.x) < 14.0:
			p.z -= 30.0
		var td: Array = t2_defs[i % t2_defs.size()]
		_spawn_prop(str(td[0]), p, float(td[1]), td[2], str(td[3]), td[4])

	# --- TIER 3: VEHICLES, PALMS & COTTAGES (size 2.2..4.4m, 26 items!) ---
	var t3_defs := [
		["Pastel Kei-Van", 2.35, CYAN, "box", Vector3(2.1, 2.0, 3.8)],
		["Tropical Palm", 2.60, Color("48a842"), "palm", Vector3(1.0, 4.8, 1.0)],
		["Toy Sailboat", 2.95, Color("fff5e0"), "box", Vector3(2.4, 2.2, 4.4)],
		["Gazebo", 3.40, PINK, "cyl", Vector3(2.6, 3.8, 2.6)],
		["Sunny Cottage", 3.90, Color("ffe2a8"), "house", Vector3(4.5, 4.2, 4.2)],
	]
	for i in 26:
		var a := float(i) * TAU / 26.0 + 0.15
		var r := rng.randf_range(34.0, 70.0)
		var p := Vector3(cos(a) * r, g, sin(a) * r)
		if p.z > 46.0 and absf(p.x) < 18.0:
			continue
		var td: Array = t3_defs[i % t3_defs.size()]
		_spawn_prop(str(td[0]), p, float(td[1]), td[2], str(td[3]), td[4])

	# --- TIER 4: COLOSSAL ISLAND LANDMARKS (size 4.8..7.8m — SWALLOW THE WHOLE TOWN!) ---
	_spawn_prop("Pastel Windmill", Vector3(-44, g, -38), 5.2, Color("fff2da"), "tower", Vector3(3.4, 9.5, 3.4))
	_spawn_prop("Mini Lighthouse", Vector3(44, g, -38), 5.6, CORAL, "tower", Vector3(3.2, 10.8, 3.2))
	_spawn_prop("Giant Golden Whale", Vector3(0, g, -50), 6.2, GOLD, "ball", Vector3(4.2, 3.6, 8.2))
	_spawn_prop("Rainbow Ferris Wheel", Vector3(-50, g, 16), 6.8, PINK, "wheel", Vector3(5.2, 11.5, 2.4))
	_spawn_prop("Cosmic Torii Arch", Vector3(50, g, 16), 5.8, CORAL, "box", Vector3(7.5, 8.2, 1.8))


func _spawn_prop(label: String, pos: Vector3, sz: float, col: Color, shape: String, dims: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = randf() * TAU
	add_child(n)
	match shape:
		"box":
			Toon.box(n, dims, col, Vector3(0, dims.y * 0.5, 0), Vector3.ZERO, false)
		"ball":
			Toon.ball(n, 0.5, col, Vector3(0, dims.y * 0.5, 0), dims, false)
		"cyl":
			Toon.cyl(n, dims.x * 0.5, dims.x * 0.5, dims.y, col, Vector3(0, dims.y * 0.5, 0), Vector3.ZERO, false, 8)
		"cone":
			Toon.cyl(n, 0.06, dims.x * 0.55, dims.y, col, Vector3(0, dims.y * 0.5, 0), Vector3.ZERO, false, 8)
		"palm":
			Toon.cyl(n, 0.24, 0.36, dims.y, Color("9a6536"), Vector3(0, dims.y * 0.5, 0), Vector3.ZERO, false, 6)
			Toon.ball(n, 1.5, col, Vector3(0, dims.y, 0), Vector3(1.4, 0.55, 1.4), false)
		"house":
			Toon.box(n, dims, col, Vector3(0, dims.y * 0.5, 0), Vector3.ZERO, false)
			Toon.cyl(n, 0.2, dims.x * 0.72, 2.2, CORAL, Vector3(0, dims.y + 1.0, 0), Vector3.ZERO, false, 4)
		"tower":
			Toon.cyl(n, dims.x * 0.42, dims.x * 0.62, dims.y, col, Vector3(0, dims.y * 0.5, 0), Vector3.ZERO, false, 10)
			Toon.ball(n, dims.x * 0.55, GOLD, Vector3(0, dims.y + 0.6, 0), Vector3.ONE, false)
		"wheel":
			Toon.add_mesh(n, Toon.torus_mesh(dims.x * 0.85, dims.x), col, Vector3(0, dims.y * 0.55, 0), Vector3(90, 0, 0), false)
			Toon.cyl(n, 0.45, 0.65, dims.y * 0.6, GOLD, Vector3(0, dims.y * 0.3, 0), Vector3.ZERO, false, 6)
	props.append({"node": n, "pos": pos, "size": sz, "label": label, "col": col, "picked": false})


func _b_king_and_hud() -> void:
	# THE KING OF ALL GOOBERS — towering velvet monarch with giant royal cylinder crown!
	king_npc = NPCScript.new()
	king_npc.npc_name = "King of All Goobers"
	king_npc.position = Vector3(-9.5, 2.2, 58.0)
	king_npc.look = {"species": "human", "hat": "crown", "shirt": PURPLE, "pants": PINK}
	king_npc.on_talk = func() -> void:
		var dm := km_radius * 2.0
		await Game.say([
			["King of All Goobers", "Aha! A tiny adorable creature approaches Our Fabulous Self! We accidentally knocked all the stars out of the sky while doing jazz-hands."],
			["King of All Goobers", "Step past the Royal Rainbow Gate to roll your sticky KATAMARI! Start with sushi & ducks, then roll up cottages, lighthouses, EVERYTHING!"],
			["King of All Goobers", "Current Katamari size: %.2f m (%d things rolled)! Hit 6.00 m for Royal Approval and 10.00 m for COSMIC SUPERSTAR!" % [dm, picked_count]],
		])
	add_child(king_npc)
	# Giant iconic striped Katamari-King cylinder headpiece towering atop the King!
	Toon.cyl(king_npc, 0.42, 0.42, 2.8, PINK, Vector3(0, 2.7, 0), Vector3(0, 0, 90), false, 10)
	Toon.cyl(king_npc, 0.45, 0.45, 0.6, GOLD, Vector3(0, 2.7, 0), Vector3(0, 0, 90), false, 10)

	# Build reusable Katamari ball root
	km_root = Node3D.new()
	km_root.name = "KatamariRoot"
	km_root.visible = false
	add_child(km_root)
	km_sphere = Node3D.new()
	km_root.add_child(km_sphere)
	km_core_mesh = Toon.ball(km_sphere, 1.0, LIME, Vector3.ZERO, Vector3.ONE, true)
	# Iconic Katamari colorful polka-dot suction dimples around the core sphere!
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		Toon.ball(km_sphere, 0.34, PINK if d.x != 0 else (CYAN if d.y != 0 else GOLD), d * 0.85, Vector3.ONE, false)

	_build_hud()
	_build_audio()


# =================================================================== Enter / Exit & Sticky Rolling Physics

func _process(delta: float) -> void:
	t += delta
	last_pick_t = maxf(0.0, last_pick_t - delta)
	if not active:
		var p = Game.player
		if p == null or not is_instance_valid(p) or p.pik != null or p.in_boat or p.get("vehicle_ref") != null or p.get("plane_ref") != null:
			return
		if Game.hud and (Game.hud.title_open or Game.hud.dialog_active or Game.hud.menu_open or Game.hud.map_open):
			return
		var lp := to_local(p.global_position)
		if Vector2(lp.x, lp.z).length() < 74.0 and lp.z < 62.0 and lp.y > 0.5:
			_enter_katamari(p)


func _enter_katamari(p) -> void:
	active = true
	hides_hud = true
	p.pik = self
	if Game.rig:
		Game.rig.pik = self
	p.shape.disabled = true
	km_pos = to_local(p.global_position)
	km_pos.y = 2.2 + km_radius
	km_vel = Vector3.ZERO
	km_yaw = p.model.rotation.y
	km_root.visible = true
	km_root.position = km_pos
	km_sphere.scale = Vector3.ONE * km_radius
	if _hud:
		_hud.visible = true
	if Game.hud:
		Game.hud.set_prompt("")
		Game.hud.toast("ROLL-A-MARI! Roll up tiny items first to grow BIGGER! Hold {sprint} to Dash!", 3.6)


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
		p.global_position = to_global(Vector3(0, 2.35, 70.0))
		p.velocity = Vector3.ZERO
	if Game.rig and Game.rig.pik == self:
		Game.rig.pik = null
	if _hud:
		_hud.visible = false


func mouse_reach(_dy: float) -> void:
	pass


func hint_items() -> Array:
	return []


func drive(p, delta: float) -> void:
	if not active:
		return
	if Game.hud and (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active):
		return

	if Game.pressed("cancel") or (km_pos.z > 65.5 and absf(km_pos.x) < 10.0):
		leave()
		return

	km_bonk_t = maxf(0.0, km_bonk_t - delta)
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_yaw: float = Game.rig.yaw if Game.rig else 0.0
	var fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var wish := right * mv.x + fwd * (-mv.y)
	if wish.length() > 1.0:
		wish = wish.normalized()

	var dashing := Input.is_action_pressed("sprint")
	var top_spd := (14.5 + km_radius * 2.2) * (1.45 if dashing else 1.0)
	var hvel := Vector3(km_vel.x, 0.0, km_vel.z)
	hvel = hvel.lerp(wish * top_spd, 1.0 - exp(-5.5 * delta))
	km_vel.x = hvel.x
	km_vel.z = hvel.z

	if km_ground and Game.pressed("jump"):
		km_vel.y = 10.5 + km_radius * 0.9
		km_ground = false
		_play_sfx("hop")
	if not km_ground:
		km_vel.y -= 26.0 * delta

	var next_p := km_pos + km_vel * delta
	# Keep on island smoothly
	var h2 := Vector2(next_p.x, next_p.z)
	if h2.length() > 76.0:
		h2 = h2.normalized() * 76.0
		next_p.x = h2.x
		next_p.z = h2.y
		km_vel.x *= -0.45
		km_vel.z *= -0.45

	var floor_y := 2.2 + km_radius
	if next_p.y <= floor_y:
		next_p.y = floor_y
		km_vel.y = 0.0
		km_ground = true
	km_pos = next_p

	# Authentic physical ball rolling rotation matching travel distance!
	var step_h := Vector3(km_vel.x, 0.0, km_vel.z) * delta
	var dist := step_h.length()
	if dist > 0.002:
		km_yaw = lerp_angle(km_yaw, atan2(step_h.x, step_h.z), 1.0 - exp(-9.0 * delta))
		var roll_axis := Vector3.UP.cross(step_h / dist).normalized()
		if roll_axis.length_squared() > 0.1:
			km_sphere.global_rotate(roll_axis, dist / maxf(0.4, km_radius))

	km_root.position = km_pos
	km_sphere.scale = km_sphere.scale.lerp(Vector3.ONE * km_radius, 1.0 - exp(-8.0 * delta))

	# Position adorable pushing Wren right behind the Katamari!
	var back_dir := Vector3(sin(km_yaw), 0.0, cos(km_yaw))
	var push_p := km_pos - back_dir * (km_radius + 0.72)
	push_p.y = maxf(2.2, km_pos.y - km_radius)
	p.global_position = to_global(push_p)
	p.model.rotation = Vector3(0.25 if dist > 0.05 else 0.0, km_yaw, 0.0)

	# Check sticky prop pickup OR bouncy too-big bonk!
	_check_stick_props()
	if _hud_ctrl:
		_hud_ctrl.queue_redraw()


func _check_stick_props() -> void:
	var diam := km_radius * 2.0
	for pr in props:
		if bool(pr["picked"]):
			continue
		var ppos: Vector3 = pr["pos"]
		var psz: float = pr["size"]
		var touch_r := km_radius + psz * 0.55
		var d := Vector2(km_pos.x - ppos.x, km_pos.z - ppos.z).length()
		if d > touch_r:
			continue
		if psz <= diam * 0.74:
			# STICK IT TO THE KATAMARI!!
			pr["picked"] = true
			picked_count += 1
			# Volume-preserving growth so every pickup visibly expands the ball!
			var old_v := km_radius * km_radius * km_radius
			var add_v := pow(psz * 0.44, 3.0) + 0.045 * km_radius
			km_radius = clampf(pow(old_v + add_v, 1.0 / 3.0), 0.60, 6.2)
			last_pick_name = str(pr["label"])
			last_pick_t = 2.0
			_play_sfx("stick")
			Fx.sparks(to_global(ppos + Vector3(0, psz * 0.4, 0)), pr["col"], 6)

			var pn: Node3D = pr["node"]
			if is_instance_valid(pn):
				if stuck_visuals.size() >= MAX_STUCK_VISUALS:
					var old_n = stuck_visuals.pop_front()
					if is_instance_valid(old_n):
						old_n.queue_free()
				# Reparent directly onto the spinning Katamari surface!
				var world_off := (ppos - km_pos).normalized()
				if world_off.length_squared() < 0.01:
					world_off = Vector3(1, 0, 0)
				pn.get_parent().remove_child(pn)
				km_sphere.add_child(pn)
				# Place in km_sphere's unscaled local space (unit radius = 1.0!)
				var inv_b := km_sphere.global_transform.basis.orthonormalized().inverse()
				pn.position = (inv_b * world_off).normalized() * 0.92
				pn.scale = Vector3.ONE / maxf(0.6, km_radius)
				stuck_visuals.append(pn)

			var new_diam := km_radius * 2.0
			if new_diam >= 6.0 and not Game.flag("km_6m"):
				Game.set_flag("km_6m")
				Game.add_glass(60)
				if Game.hud:
					Game.hud.toast("King of All Goobers: 6 METERS! What a luscious Katamari! (+60 rubies!)", 4.0)
			elif new_diam >= 10.0 and not Game.flag("km_10m"):
				Game.set_flag("km_10m")
				Game.add_glass(100)
				if Game.hud:
					Game.hud.toast("COSMIC 10M SUPERSTAR! THE KING IS WEEPING TEARS OF JOY! (+100 rubies!)", 4.5)
		elif km_bonk_t <= 0.0:
			# Too big right now — playful bounce!
			km_bonk_t = 0.4
			var away := Vector3(km_pos.x - ppos.x, 0, km_pos.z - ppos.z).normalized()
			km_vel = away * 10.0
			_play_sfx("bonk")
			last_pick_name = "Too big! Need %.1fm for %s" % [psz / 0.74, str(pr["label"])]
			last_pick_t = 1.6


func cam_overlay(rig, delta: float) -> void:
	if not active:
		return
	var wp := to_global(km_pos)
	var dist := 6.8 + km_radius * 3.4
	var h := 2.6 + km_radius * 1.45
	var behind := Vector3(sin(rig.yaw), 0, cos(rig.yaw))
	var want := wp + behind * dist + Vector3(0, h, 0)
	rig.cam.global_position = rig.cam.global_position.lerp(want, 1.0 - exp(-9.0 * delta))
	rig.cam.look_at(wp + Vector3(0, km_radius * 0.35, 0), Vector3.UP)
	rig.cam.fov = lerpf(rig.cam.fov, 76.0, 1.0 - exp(-6.0 * delta))


# =================================================================== Katamari Toy-Box HUD & Shibuya-Kei Music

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
	var diam := km_radius * 2.0
	var meters := int(floor(diam))
	var cms := int(round((diam - float(meters)) * 100.0))

	# Iconic round colorful Katamari Size Dial (top-left!)
	var ctr := Vector2(102, 96)
	c.draw_circle(ctr, 76.0, Color("1d2540"))
	c.draw_circle(ctr, 70.0, GOLD)
	c.draw_circle(ctr, 58.0, Color("fff8e8"))
	var frac := clampf(diam / 10.0, 0.0, 1.0)
	c.draw_arc(ctr, 64.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, PINK if diam >= 6.0 else LIME, 10.0, true)
	UI.draw_text(c, f, ctr + Vector2(-56, 8), "%dm%02dcm" % [meters, cms], 26, Color("1d2540"), 0, HORIZONTAL_ALIGNMENT_CENTER, 112)
	UI.draw_text(c, fb, ctr + Vector2(-56, 30), "%d rolled" % picked_count, 15, PURPLE, 0, HORIZONTAL_ALIGNMENT_CENTER, 112)

	# Bottom-left classic "JUST ROLLED UP" badge!
	if last_pick_t > 0.0 and last_pick_name != "":
		UI.draw_rr(c, Rect2(24, sz.y - 110, 380, 56), Color(0.10, 0.14, 0.24, 0.88), 16.0)
		UI.draw_text(c, fb, Vector2(40, sz.y - 74), "★ " + last_pick_name, 22, GOLD, 3)

	var hint := Game.fmt("Move: Roll Katamari  •  {sprint}: Prince Dash  •  {jump}: Hop  •  Goal: 6m / 10m!  •  {cancel}: Exit")
	UI.draw_text(c, fb, Vector2(0, sz.y - 24), hint, 16, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER, sz.x)


func _build_audio() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_sfx.volume_db = -6.0
	add_child(_sfx)
	var mk := preload("res://scripts/ghibli_seaplane.gd")
	_wavs["stick"] = mk._make_tone_sweep(0.14, 520.0, 1120.0, 0.36, false)
	_wavs["hop"] = mk._make_tone_sweep(0.16, 300.0, 680.0, 0.34, false)
	_wavs["bonk"] = mk._make_tone_sweep(0.18, 220.0, 110.0, 0.42, true)


func _play_sfx(nm: String) -> void:
	if _sfx and _wavs.has(nm):
		_sfx.stream = _wavs[nm]
		_sfx.pitch_scale = clampf(0.82 + km_radius * 0.08 + randf_range(-0.05, 0.05), 0.75, 1.45)
		_sfx.play()


## Joyful Shibuya-Kei Jazzy Funk ("Lonely Rolling Star" Katamari vibe!)
static func song() -> Dictionary:
	var A := "E5:0.5 G5:0.5 A5:1 C6:0.5 B5:0.5 A5:0.5 G5:0.5 | A5:1 E5:1 D5:0.5 E5:0.5 G5:1 | A5:0.5 B5:0.5 C6:1 D6:0.5 C6:0.5 B5:0.5 A5:0.5 | G5:1.5 E5:0.5 D5:2 | C6:0.5 B5:0.5 A5:0.5 G5:0.5 E5:1 G5:1 | A5:0.5 C6:0.5 D6:1 C6:1 A5:1 | B5:0.5 A5:0.5 G5:0.5 E5:0.5 G5:1 B5:1 | C6:2 -:2"
	return {
		"bpm": 130, "bpb": 4, "echo": 0.16,
		"chords": "C Am Dm G7 | C Am F G7 | F G Em Am | Dm G7 C G7",
		"parts": [
			{"inst": "brass", "vol": 0.46, "pan": 0.3, "notes": A + " " + A},
			{"inst": "xylo", "vol": 0.38, "pan": -0.35, "notes": A + " " + A, "oct": 1},
			{"inst": "accordion", "vol": 0.24, "seq": "-:0.5 c:0.5 -:0.5 c:0.5", "low": 55},
			{"inst": "bass", "vol": 0.48, "seq": "0:1 2:0.5 3:0.5 0:1 1:1", "low": 36},
			{"kit": "k..xk.x.", "step": 0.5, "vol": 0.36},
			{"kit": "..t...t.", "step": 0.5, "vol": 0.22},
		],
	}
