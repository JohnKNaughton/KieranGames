extends Node3D
## AERIAL BOSS & TOY-BOX CHAOS PACK:
##   1. BARON VON HONK: Rival red-scarved goose ace flying a ridiculous crimson WW1
##      Triplane high over the northern sea! Dogfight him with Barnaby's machine guns
##      (and P2-P8 co-op wing-riders' water balloons/fireworks!).
##   2. HUMAN CANNONBALL NETWORK: 5 giant circus cannons blasting Wren (and co-op
##      friends!) across entire ocean squares between Gullhaven, Windmere, Mushroom
##      Atoll, Giant's Bathtub, and Cloudperch Sky Market!
##   3. MUSHROOM ATOLL BOUNCE TOWER: 7 giant glowing springy bounce mushrooms spiraling
##      52 m skyward to a floating Super-Mushroom Chest!
##   4. GIANT'S BATHTUB RIDABLE RUBBER DUCKY ("Admiral Squeaks"): Hop onto a 4.5 m
##      squeaking sailor rubber ducky and cruise the ocean trailing soap bubbles!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Glider = preload("res://scripts/glider.gd")
const Ocean = preload("res://scripts/ocean.gd")
const PropsScript = preload("res://scripts/props.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Story = preload("res://scripts/story.gd")

const CRIMSON := Color("df2f2b")
const GOLD := Color("ffd23f")
const BRASS := Color("e4b343")
const CREAM := Color("faf1dc")
const SKY_CYAN := Color("6ef0ff")
const DARKWOOD := Color("593618")
const MUSH_PURP := Color("a852e8")
const MUSH_CYAN := Color("4ce8e0")
const DUCK_YELLOW := Color("ffe126")
const DUCK_ORANGE := Color("ff7a1c")

var t := 0.0

# --- 1. Baron von Honk ---
var baron_center := Vector3.ZERO
var baron_node: Node3D
var baron_prop: Node3D
var baron_chute: Node3D
var baron_target: Node3D
var baron_hp := 12
const BARON_MAX_HP := 12
var baron_defeated := false
var baron_respawn_t := 0.0
var baron_fire_cd := 2.0
var baron_pies: Array = []          # [{node, pos, vel, life}]
var _baron_hud: CanvasLayer
var _baron_lbl: Label
var _baron_bar: ProgressBar

# --- 2. Human Cannonball Network ---
var active_mode := ""               # "" | "cannon" | "ducky"
var cannon_t := 0.0
var cannon_dur := 3.2
var cannon_p0 := Vector3.ZERO
var cannon_p1 := Vector3.ZERO
var cannon_dest_name := ""
var cannon_spark_cd := 0.0
var cam_heading := 0.0
var cam_speed := 0.0
var cam_len := 11.5
var cam_fov := 76.0
var cam_pitch := -0.22

# --- 3. Mushroom Atoll Bounce Tower ---
var mush_caps: Array = []           # [{pos, node, r, power, squish}]
var bounce_cd := 0.0

# --- 4. Giant's Bathtub Ridable Rubber Ducky ---
var ducky_node: Node3D
var ducky_home := Vector3.ZERO
var ducky_vel := Vector3.ZERO
var ducky_hop_y := 0.0
var ducky_hop_vy := 0.0
var ducky_squeak_cd := 0.0
var ducky_bub_cd := 0.0

# Audio
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}


func _ready() -> void:
	name = "SkyChaosPack"
	set_meta("no_cull", true)
	add_to_group("chart_marker")
	baron_center = Game.cell_center(1, 1) + Vector3(0.0, 132.0, 0.0)
	ducky_home = Game.cell_center(4, 1) + Vector3(38.0, 0.25, 42.0)

	_build_baron_von_honk()
	_build_human_cannons()
	_build_mushroom_tower()
	_build_giant_rubber_ducky()
	_build_audio()


func _exit_tree() -> void:
	if _baron_hud and is_instance_valid(_baron_hud):
		_baron_hud.queue_free()


func chart_markers() -> Array:
	var out: Array = []
	if is_instance_valid(baron_node) and not baron_defeated:
		out.append({"pos": baron_node.global_position, "kind": "star", "color": CRIMSON, "label": "Baron von Honk (Ace Boss)"})
	out.append({"pos": ducky_home, "kind": "star", "color": DUCK_YELLOW, "label": "Giant Rubber Ducky"})
	return out


# =================================================================== 1. Baron von Honk

func _build_baron_von_honk() -> void:
	baron_node = Node3D.new()
	baron_node.name = "BaronVonHonk"
	baron_node.position = baron_center
	add_child(baron_node)

	# Ridiculous 3-winged crimson & gold WW1 Fokker Triplane (1.5x hero boss scale!)
	var sc := 1.55
	var mesh_root := Node3D.new()
	mesh_root.scale = Vector3.ONE * sc
	baron_node.add_child(mesh_root)
	Toon.box(mesh_root, Vector3(1.3, 1.1, 3.2), CRIMSON, Vector3(0, 1.2, 0))
	Toon.cyl(mesh_root, 0.22, 0.62, 2.8, CRIMSON, Vector3(0, 1.2, -2.6), Vector3(-90, 0, 0), true, 10)
	Toon.cyl(mesh_root, 0.56, 0.64, 1.2, BRASS, Vector3(0, 1.2, 2.1), Vector3(90, 0, 0), true, 12)
	# THREE stacked crimson wings (classic triplane silhouette!)
	Toon.box(mesh_root, Vector3(7.0, 0.16, 1.3), CRIMSON, Vector3(0, 0.72, 0.6))
	Toon.box(mesh_root, Vector3(8.0, 0.16, 1.35), CRIMSON, Vector3(0, 1.72, 0.85))
	Toon.box(mesh_root, Vector3(9.2, 0.18, 1.45), CRIMSON, Vector3(0, 2.74, 1.10))
	for sx in [-3.1, 3.1]:
		Toon.cyl(mesh_root, 0.06, 0.06, 2.1, DARKWOOD, Vector3(sx, 1.72, 0.85), Vector3(8, 0, 0), false, 6)
	# Giant brass Honk-Megaphone mounted on nose!
	Toon.cyl(mesh_root, 0.42, 0.12, 1.2, GOLD, Vector3(0, 1.85, 2.55), Vector3(90, 0, 0), false, 10)
	# Tailplane + vertical cross fin
	Toon.box(mesh_root, Vector3(3.4, 0.12, 0.9), CRIMSON, Vector3(0, 1.35, -3.7))
	Toon.box(mesh_root, Vector3(0.14, 1.4, 1.0), CREAM, Vector3(0, 2.0, -3.7))
	# Spinning golden propeller!
	baron_prop = Node3D.new()
	baron_prop.position = Vector3(0, 1.2, 2.85)
	mesh_root.add_child(baron_prop)
	Toon.box(baron_prop, Vector3(2.4, 0.20, 0.08), GOLD, Vector3.ZERO, Vector3.ZERO, false)
	# Snooty Goose Ace Baron von Honk inside cockpit with spiked Prussian helmet & red scarf!
	Toon.ball(mesh_root, 0.42, CREAM, Vector3(0, 2.1, -0.15))
	Toon.cyl(mesh_root, 0.0, 0.18, 0.45, DUCK_ORANGE, Vector3(0, 2.08, 0.40), Vector3(90, 0, 0), false, 6)
	Toon.cyl(mesh_root, 0.36, 0.44, 0.32, Color("202430"), Vector3(0, 2.48, -0.15), Vector3.ZERO, false, 10)
	Toon.cyl(mesh_root, 0.0, 0.10, 0.42, GOLD, Vector3(0, 2.85, -0.15), Vector3.ZERO, false, 6)
	Toon.box(mesh_root, Vector3(0.22, 0.08, 1.4), CRIMSON, Vector3(0.28, 1.92, -0.95), Vector3(8, 0, 0), false)
	# Cute Polka-Dot Parachute + White Surrender Flag (shown when defeated!)
	baron_chute = Node3D.new()
	baron_chute.position = Vector3(0, 4.2, 0)
	Toon.cyl(baron_chute, 0.5, 3.6, 1.5, CREAM, Vector3(0, 2.8, 0), Vector3.ZERO, false, 12)
	Toon.ball(baron_chute, 0.6, CRIMSON, Vector3(1.4, 3.2, 0.8), Vector3.ONE, false)
	Toon.ball(baron_chute, 0.6, CRIMSON, Vector3(-1.4, 3.2, -0.8), Vector3.ONE, false)
	Toon.box(baron_chute, Vector3(0.1, 1.2, 1.8), Color("ffffff"), Vector3(0, 0.6, -2.5), Vector3.ZERO, false)
	baron_chute.visible = false
	mesh_root.add_child(baron_chute)

	var lbl := Toon.sign_label(baron_node, "BARON VON HONK", Vector3(0, 6.2, 0), 52, CRIMSON)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	# Sky-Target hitbox proxy (hit by Barnaby's machine guns AND co-op wing water balloons!)
	baron_target = BaronTarget.new()
	baron_target.name = "BaronHitbox"
	baron_target.position = Vector3(0, 2.0, 0)
	baron_target.owner_chaos = self
	baron_node.add_child(baron_target)

	# Boss HP bar shown when player flies near Baron von Honk!
	_baron_hud = CanvasLayer.new()
	_baron_hud.layer = 6
	_baron_hud.visible = false
	add_child(_baron_hud)
	var pnl := PanelContainer.new()
	pnl.anchor_left = 0.5
	pnl.anchor_right = 0.5
	pnl.offset_left = -220
	pnl.offset_right = 220
	pnl.offset_top = 18
	pnl.offset_bottom = 78
	pnl.add_theme_stylebox_override("panel", UI.panel(Color("2b1216"), CRIMSON, 12))
	_baron_hud.add_child(pnl)
	var vb := VBoxContainer.new()
	pnl.add_child(vb)
	_baron_lbl = Label.new()
	_baron_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_baron_lbl.add_theme_font_size_override("font_size", 15)
	_baron_lbl.add_theme_color_override("font_color", GOLD)
	_baron_lbl.text = "BARON VON HONK  —  TRIPLANE ACE"
	vb.add_child(_baron_lbl)
	_baron_bar = ProgressBar.new()
	_baron_bar.max_value = BARON_MAX_HP
	_baron_bar.value = BARON_MAX_HP
	_baron_bar.show_percentage = false
	_baron_bar.custom_minimum_size = Vector2(380, 16)
	vb.add_child(_baron_bar)


func on_baron_hit(hit_pos: Vector3) -> void:
	if baron_defeated:
		return
	Story.start_quest("baron_honk")
	baron_hp = maxi(0, baron_hp - 1)
	_baron_bar.value = baron_hp
	_play_sfx("honk", -2.0)
	Fx.sparks(hit_pos, GOLD, 12)
	Fx.dust(hit_pos, 5, CREAM, 0.9)
	if baron_hp <= 0:
		baron_defeated = true
		baron_target.set("destroyed", true)
		baron_respawn_t = 35.0
		baron_chute.visible = true
		Story.finish_quest("baron_honk")
		Game.glass += 100
		Game.stats_changed.emit()
		Music.stinger("victory")
		Fx.sparks(baron_node.global_position, GOLD, 28)
		Fx.sparks(baron_node.global_position, CRIMSON, 20)
		Game.hud.toast("BARON VON HONK DEFEATED!! 'HONK!! FOILED BY A BEAGLE!!' (+100 {cur})", 4.8)
		Game.request_save()
	else:
		Game.hud.toast("HONK!! Direct hit on Baron von Honk! (%d/%d HP)" % [baron_hp, BARON_MAX_HP], 1.6)


# =================================================================== 2. Human Cannonball Network

func _build_human_cannons() -> void:
	# 5 Giant Circus Human Cannons connecting major islands across the sea & sky!
	var defs := [
		["Gullhaven", Game.cell_center(0, 4) + Vector3(-24.0, 2.2, -16.0), Game.cell_center(2, 2) + Vector3(-24.0, 28.0, 72.0), "Windmere", "Fire Cannon -> Windmere!"],
		["Windmere", Game.cell_center(2, 2) + Vector3(96.0, 2.2, 16.0), Game.cell_center(4, 3) + Vector3(0.0, 32.0, 0.0), "Mushroom Atoll", "Fire Cannon -> Mushrooms!"],
		["Mushroom Atoll", Game.cell_center(4, 3) + Vector3(0.0, 2.4, -14.0), Game.cell_center(4, 1) + Vector3(0.0, 32.0, 0.0), "Giant's Bathtub", "Fire Cannon -> Bathtub!"],
		["Giant's Bathtub", Game.cell_center(4, 1) + Vector3(-14.0, 2.4, 0.0), Game.cell_center(2, 2) + Vector3(12.0, 224.0, 0.0), "Cloudperch Sky Market", "Fire Cannon -> Sky Town!"],
		["Cloudperch", Game.cell_center(2, 2) + Vector3(44.0, 186.4, -12.0), Game.cell_center(0, 4) + Vector3(0.0, 38.0, 0.0), "Gullhaven", "Fire Cannon -> Gullhaven!"],
	]
	for d in defs:
		var pos: Vector3 = d[1]
		var dest: Vector3 = d[2]
		var dest_name: String = str(d[3])
		var prompt: String = str(d[4])
		var cn := Node3D.new()
		cn.position = pos
		var yaw := atan2(dest.x - pos.x, dest.z - pos.z)
		cn.rotation.y = yaw
		add_child(cn)
		# Heavy wooden circus carriage + big spoked wheels
		Toon.solid_box(cn, Vector3(2.8, 0.8, 3.6), DARKWOOD, Vector3(0, 0.7, 0))
		for sx in [-1.55, 1.55]:
			Toon.cyl(cn, 0.78, 0.78, 0.24, GOLD, Vector3(sx, 0.78, 0.4), Vector3(0, 0, 90), true, 12)
			Toon.cyl(cn, 0.45, 0.45, 0.28, CRIMSON, Vector3(sx, 0.78, 0.4), Vector3(0, 0, 90), false, 10)
		# Gleaming crimson & brass angled circus cannon barrel!
		Toon.cyl(cn, 0.78, 1.05, 4.4, CRIMSON, Vector3(0, 2.35, 0.55), Vector3(48, 0, 0), true, 14)
		Toon.cyl(cn, 0.90, 0.90, 0.35, GOLD, Vector3(0, 3.85, 2.15), Vector3(48, 0, 0), false, 14)
		Toon.cyl(cn, 0.88, 0.96, 0.28, BRASS, Vector3(0, 1.65, -0.25), Vector3(48, 0, 0), false, 14)
		Toon.sign_label(cn, "HUMAN CANNON -> %s" % dest_name.to_upper(), Vector3(0, 5.2, 0), 34, GOLD)
		var trig := ChaosInteract.new()
		trig.position = Vector3(0, 1.5, 0)
		trig.prompt_text = prompt
		trig.interact_radius = 4.6
		trig.on_use = func() -> void: launch_human_cannon(pos + Vector3(0, 3.5, 0), dest, dest_name)
		cn.add_child(trig)


func launch_human_cannon(from_pos: Vector3, to_pos: Vector3, dest_name: String) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or active_mode != "":
		return
	if p.get("plane_ref") != null or p.get("zip_ref") != null or p.get("vehicle_ref") != null or p.in_boat:
		return
	active_mode = "cannon"
	p.vehicle_ref = self
	p.state = "cutscene"
	p.velocity = Vector3.ZERO
	cannon_p0 = from_pos
	cannon_p1 = to_pos
	cannon_dest_name = dest_name
	cannon_t = 0.0
	cannon_dur = clampf(from_pos.distance_to(to_pos) / 145.0, 2.4, 4.2)
	cam_heading = atan2(to_pos.x - from_pos.x, to_pos.z - from_pos.z)
	cam_speed = 45.0
	cam_len = 10.5
	cam_fov = 88.0
	cam_pitch = -0.18
	_play_sfx("boom", -0.5)
	Fx.dust(from_pos, 16, CREAM, 1.1)
	Fx.sparks(from_pos, GOLD, 20)
	Game.hud.toast("KABOOM!! Human Cannonball express to %s!!" % dest_name, 3.2)


# =================================================================== 3. Mushroom Atoll Bounce Tower

func _build_mushroom_tower() -> void:
	# Spiraling 7-giant springy glowing Bounce Mushrooms soaring 52 m above Mushroom Atoll (cell 4,3)!
	var base := Game.cell_center(4, 3) + Vector3(0.0, 2.2, 0.0)
	mush_caps.clear()
	for k in 7:
		var a := float(k) * 1.05
		var rad := lerpf(15.0, 3.5, float(k) / 6.0)
		var h := 8.2 + float(k) * 7.8
		var pos := base + Vector3(cos(a) * rad, h, sin(a) * rad)
		var mn := Node3D.new()
		mn.position = pos
		add_child(mn)
		# Curved glowing stem down toward base/island
		var stem_h := h + 2.0
		Toon.cyl(mn, 0.9, 1.35, stem_h, CREAM, Vector3(0, -stem_h * 0.5, 0), Vector3.ZERO, true, 10)
		# Big springy spotted glowing mushroom cap!
		var cap_col := MUSH_PURP if k % 2 == 0 else MUSH_CYAN
		var cap := Toon.ball(mn, 4.4, cap_col, Vector3(0, 0.2, 0), Vector3(1.12, 0.42, 1.12))
		cap.material_override = Toon.mat(cap_col, true, 0.55)
		for s in 5:
			var sa := float(s) * TAU / 5.0
			Toon.ball(mn, 0.65, GOLD, Vector3(cos(sa) * 2.4, 1.35, sin(sa) * 2.4), Vector3(1.0, 0.4, 1.0), false)
		# Solid collision disc on top of the cap
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 4.6
		cyl.height = 1.4
		cs.shape = cyl
		sb.add_child(cs)
		mn.add_child(sb)
		mush_caps.append({"pos": pos + Vector3(0, 1.1, 0), "node": mn, "r": 4.9, "power": 25.5 if k < 6 else 32.0, "squish": 0.0})
	# Floating Super-Mushroom Treasure Chest & Victory Ring at the 54 m summit!
	var top_p: Vector3 = mush_caps[6]["pos"] + Vector3(0, 0.5, 0)
	PropsScript.chest(self, top_p + Vector3(1.8, -0.3, 0), "mush_tower_chest", {"glass": 60}, 180)
	var ring := Toon.add_mesh(self, Toon.torus_mesh(5.8, 6.4), GOLD, top_p + Vector3(0, 6.5, 0), Vector3(90, 0, 0), false)
	ring.material_override = Toon.mat(GOLD, false, 1.7)
	Toon.sign_label(self, "SUPER BOUNCE TOWER!", top_p + Vector3(0, 11.5, 0), 46, GOLD)


# =================================================================== 4. Giant's Bathtub Ridable Rubber Ducky

func _build_giant_rubber_ducky() -> void:
	ducky_node = Node3D.new()
	ducky_node.name = "AdmiralSqueaksDucky"
	ducky_node.position = ducky_home
	add_child(ducky_node)
	# Gleaming 4.5 m cheerful yellow bathtub rubber ducky wearing a cute sailor cap!
	Toon.ball(ducky_node, 2.25, DUCK_YELLOW, Vector3(0, 1.3, 0), Vector3(1.05, 0.85, 1.28))
	Toon.ball(ducky_node, 1.42, DUCK_YELLOW, Vector3(0, 3.1, 1.45), Vector3(0.98, 0.95, 1.02))
	# Cute wing bumps & perky rubber tail
	for sx in [-2.15, 2.15]:
		Toon.ball(ducky_node, 0.95, DUCK_YELLOW, Vector3(sx, 1.5, -0.1), Vector3(0.45, 0.85, 1.35))
	Toon.cyl(ducky_node, 0.1, 0.95, 1.4, DUCK_YELLOW, Vector3(0, 2.1, -2.5), Vector3(-48, 0, 0), true, 8)
	# Big smiling orange rubber bill + shiny dark eyes!
	Toon.ball(ducky_node, 0.72, DUCK_ORANGE, Vector3(0, 2.95, 2.75), Vector3(1.15, 0.45, 1.15))
	for sx in [-0.55, 0.55]:
		Toon.ball(ducky_node, 0.24, Color("171316"), Vector3(sx, 3.35, 2.55), Vector3.ONE, false)
		Toon.ball(ducky_node, 0.08, Color("ffffff"), Vector3(sx + 0.06, 3.45, 2.74), Vector3.ONE, false)
	# Jaunty white & blue sailor cap!
	Toon.cyl(ducky_node, 0.82, 0.65, 0.55, CREAM, Vector3(0, 4.45, 1.35), Vector3(-10, 0, 0), false, 12)
	Toon.cyl(ducky_node, 0.72, 0.72, 0.16, Color("2e62c8"), Vector3(0, 4.25, 1.35), Vector3(-10, 0, 0), false, 12)
	Toon.sign_label(ducky_node, "ADMIRAL SQUEAKS", Vector3(0, 5.5, 1.0), 38, DUCK_YELLOW)

	var trig := ChaosInteract.new()
	trig.position = Vector3(0, 2.0, 0)
	trig.prompt_text = "Ride Giant Rubber Ducky!"
	trig.interact_radius = 5.6
	trig.on_use = mount_rubber_ducky
	ducky_node.add_child(trig)


func mount_rubber_ducky() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or active_mode != "":
		return
	if p.get("plane_ref") != null or p.get("zip_ref") != null or p.get("vehicle_ref") != null or p.in_boat:
		return
	active_mode = "ducky"
	p.vehicle_ref = self
	p.state = "normal"
	p.velocity = Vector3.ZERO
	cam_heading = ducky_node.rotation.y
	cam_len = 13.0
	cam_fov = 76.0
	cam_pitch = -0.24
	_play_sfx("squeak", -1.5)
	Game.hud.toast("SQUEEEAK!! Riding Admiral Squeaks! Attack/Jump for Bubble Wave, Interact to hop off!", 3.6)


# =================================================================== drive_player (Cannon & Rubber Ducky)

func drive_player(p: CharacterBody3D, delta: float) -> void:
	if active_mode == "cannon":
		cannon_t += delta
		var k := clampf(cannon_t / cannon_dur, 0.0, 1.0)
		var arc_h := maxf(55.0, cannon_p0.distance_to(cannon_p1) * 0.28)
		var pos := cannon_p0.lerp(cannon_p1, k) + Vector3(0, sin(k * PI) * arc_h, 0)
		p.global_position = pos
		p.model.rotation.y = cam_heading
		p.body_pivot.rotation = Vector3(k * TAU * 3.0, 0, 0)
		cannon_spark_cd -= delta
		if cannon_spark_cd <= 0.0:
			cannon_spark_cd = 0.05
			Fx.sparks(pos, GOLD if int(cannon_t * 20.0) % 2 == 0 else CRIMSON, 3)
			Fx.dust(pos, 2, CREAM, 0.55)
		if k >= 1.0:
			p.body_pivot.rotation = Vector3.ZERO
			p.vehicle_ref = null
			active_mode = ""
			Game.set_flag(Glider.FLAG)
			var g = Glider.attach(p)
			var dir := Vector3(sin(cam_heading), 0, cos(cam_heading))
			if g != null:
				g.launch(dir, 18.0)
			for h in get_tree().get_nodes_in_group("coop_helper"):
				if is_instance_valid(h) and h.has_method("eject_from_plane"):
					(h as Node3D).global_position = pos + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
					h.call("eject_from_plane", dir, 16.0)
			Game.hud.toast("Arriving above %s! Glide on down!" % cannon_dest_name, 3.0)
		return

	if active_mode == "ducky":
		var can: bool = Game.can_act() and (Game.hud == null or not (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active))
		if can and Game.pressed("interact"):
			active_mode = ""
			p.vehicle_ref = null
			p.state = "normal"
			p.global_position = ducky_node.global_position + Vector3(0, 4.2, 0)
			p.velocity = Vector3(0, 9.5, 0)
			Game.hud.toast("Hopped off Admiral Squeaks!", 2.0)
			return
		var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can else Vector2.ZERO
		var boost: bool = can and Input.is_action_pressed("sprint")
		cam_heading -= mv.x * 2.2 * delta
		var fwd := Vector3(sin(cam_heading), 0, cos(cam_heading))
		var spd := (30.0 if boost else 20.0) * -mv.y
		ducky_vel = ducky_vel.lerp(fwd * spd, clampf(delta * 4.5, 0.0, 1.0))
		ducky_node.position.x += ducky_vel.x * delta
		ducky_node.position.z += ducky_vel.z * delta
		# Hop & Mega Squeak Bubble Wave!
		ducky_squeak_cd = maxf(0.0, ducky_squeak_cd - delta)
		if can and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack")) and ducky_squeak_cd <= 0.0:
			ducky_squeak_cd = 0.55
			if ducky_hop_y <= 0.1:
				ducky_hop_vy = 11.5
			_play_sfx("squeak", -1.0)
			Fx.dust(ducky_node.global_position + Vector3(0, 1.8, 0), 12, SKY_CYAN, 0.75)
			Fx.sparks(ducky_node.global_position + Vector3(0, 2.5, 0), DUCK_YELLOW, 10)
		ducky_hop_vy -= 26.0 * delta
		ducky_hop_y = maxf(0.0, ducky_hop_y + ducky_hop_vy * delta)
		if ducky_hop_y <= 0.0:
			ducky_hop_vy = 0.0
		var wy := Ocean.height_at(ducky_node.position.x, ducky_node.position.z)
		ducky_node.position.y = wy + 0.25 + ducky_hop_y
		ducky_node.rotation = Vector3(clampf(-ducky_vel.length() * 0.008, -0.15, 0.15), cam_heading, clampf(mv.x * 0.28, -0.35, 0.35))
		cam_speed = ducky_vel.length()
		cam_fov = lerpf(cam_fov, 82.0 if boost else 75.0, clampf(delta * 5.0, 0.0, 1.0))
		# Seat Wren right on Admiral Squeaks' saddle back!
		p.global_position = ducky_node.to_global(Vector3(0, 2.45, -0.45))
		p.model.rotation.y = cam_heading
		ducky_bub_cd -= delta
		if ducky_bub_cd <= 0.0 and ducky_vel.length() > 3.0:
			ducky_bub_cd = 0.12
			Fx.dust(ducky_node.to_global(Vector3(0, 0.8, -2.6)), 2, SKY_CYAN, 0.45)


# =================================================================== process (Baron dogfight, bounce mushrooms, audio)

func _process(delta: float) -> void:
	t += delta
	_tick_baron(delta)
	_tick_mushroom_bounce(delta)
	if active_mode != "ducky" and is_instance_valid(ducky_node):
		ducky_node.position.y = Ocean.height_at(ducky_node.position.x, ducky_node.position.z) + 0.25 + sin(t * 2.2) * 0.18
		ducky_node.rotation.z = sin(t * 1.6) * 0.06


func _tick_baron(delta: float) -> void:
	if not is_instance_valid(baron_node):
		return
	baron_prop.rotation.z += delta * (44.0 if not baron_defeated else 8.0)
	if baron_defeated:
		# Drift down slowly under polka-dot parachute then respawn fresh after 35 s!
		baron_node.position.y = maxf(25.0, baron_node.position.y - delta * 4.0)
		baron_node.rotation.z = sin(t * 2.2) * 0.18
		_baron_hud.visible = false
		baron_respawn_t -= delta
		if baron_respawn_t <= 0.0:
			baron_defeated = false
			baron_target.set("destroyed", false)
			baron_hp = BARON_MAX_HP
			_baron_bar.value = BARON_MAX_HP
			baron_chute.visible = false
			baron_node.position = baron_center
		return
	# Swooping aerial figure-eight flight path high over the northern archipelago!
	var a := t * 0.34
	var np := baron_center + Vector3(cos(a) * 105.0, sin(a * 2.0) * 22.0, sin(a * 2.0) * 65.0)
	var ahead := baron_center + Vector3(cos(a + 0.08) * 105.0, sin((a + 0.08) * 2.0) * 22.0, sin((a + 0.08) * 2.0) * 65.0)
	baron_node.position = np
	var d := (ahead - np).normalized()
	baron_node.rotation.y = atan2(d.x, d.z)
	baron_node.rotation.x = clampf(-asin(clampf(d.y, -0.7, 0.7)), -0.5, 0.5)
	baron_node.rotation.z = clampf(cos(a * 2.0) * 0.55, -0.65, 0.65)
	var p = Game.player
	var near := p != null and is_instance_valid(p) and (p as Node3D).global_position.distance_to(np) < 230.0 and (p as Node3D).global_position.y > 45.0
	_baron_hud.visible = near
	if near:
		baron_fire_cd -= delta
		if baron_fire_cd <= 0.0:
			baron_fire_cd = 2.4
			var aim := ((p as Node3D).global_position - np).normalized()
			var pie := Toon.ball(self, 1.25, CREAM, np + Vector3(0, 1.5, 0), Vector3(1.2, 0.55, 1.2), false)
			pie.material_override = Toon.mat(CREAM, false, 0.4)
			baron_pies.append({"node": pie, "pos": pie.position, "vel": aim * 44.0, "life": 4.2})
	# Tick Baron's dodgeable Cream-Pie Bombs!
	for i in range(baron_pies.size() - 1, -1, -1):
		var pr: Dictionary = baron_pies[i]
		pr["life"] = float(pr["life"]) - delta
		var pnp: Vector3 = pr["pos"] + pr["vel"] * delta
		pr["pos"] = pnp
		var pn: Node3D = pr["node"]
		pn.position = pnp
		pn.rotation.y += delta * 6.0
		var hit := false
		if p != null and is_instance_valid(p) and pnp.distance_to((p as Node3D).global_position) < 4.5:
			hit = true
			Fx.dust(pnp, 10, CREAM, 0.9)
			_play_sfx("honk", -3.0)
			Game.hud.toast("SPLAT! Baron von Honk tossed a Cream Pie across your windshield!", 2.0)
		if hit or float(pr["life"]) <= 0.0:
			pn.queue_free()
			baron_pies.remove_at(i)


func _tick_mushroom_bounce(delta: float) -> void:
	bounce_cd = maxf(0.0, bounce_cd - delta)
	var p = Game.player
	for mc in mush_caps:
		var sq: float = float(mc["squish"])
		if sq > 0.0:
			sq = maxf(0.0, sq - delta * 3.8)
			mc["squish"] = sq
			var s := sin(sq * PI * 2.0) * 0.25 * sq
			(mc["node"] as Node3D).scale = Vector3(1.0 + s, maxf(0.65, 1.0 - s * 1.4), 1.0 + s)
		if p != null and is_instance_valid(p) and bounce_cd <= 0.0 and p.get("plane_ref") == null and p.get("vehicle_ref") == null and p.get("zip_ref") == null:
			var cp: Vector3 = mc["pos"]
			var pp: Vector3 = (p as Node3D).global_position
			if Vector2(pp.x - cp.x, pp.z - cp.z).length() < float(mc["r"]) and absf(pp.y - cp.y) < 1.8 and p.velocity.y <= 3.0:
				bounce_cd = 0.28
				mc["squish"] = 1.0
				p.velocity.y = float(mc["power"])
				_play_sfx("boing", -2.0)
				Fx.sparks(cp, GOLD, 10)


# =================================================================== procedural SFX

func _build_audio() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_wavs["honk"] = _synth_honk()
	_wavs["boom"] = _synth_boom()
	_wavs["boing"] = _synth_boing()
	_wavs["squeak"] = _synth_squeak()


func _play_sfx(key: String, db: float = -3.0) -> void:
	if _sfx and _wavs.has(key):
		_sfx.stream = _wavs[key]
		_sfx.volume_db = db
		_sfx.pitch_scale = randf_range(0.95, 1.06)
		_sfx.play()


func _pcm_wav(samples: PackedFloat32Array, sr: int = 22050) -> AudioStreamWAV:
	var raw := PackedByteArray()
	raw.resize(samples.size() * 2)
	for i in samples.size():
		raw.encode_s16(i * 2, clampi(int(samples[i] * 32767.0), -32767, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.stereo = false
	w.data = raw
	return w


func _synth_honk() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.34)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := lerpf(320.0, 440.0, sin(u * PI))
		ph += TAU * f / sr
		var saw := sin(ph) * 0.55 + sin(ph * 2.0) * 0.32 + sin(ph * 3.0) * 0.22
		var env := minf(1.0, u * 18.0) * minf(1.0, (1.0 - u) * 10.0)
		out[i] = clampf(saw * env * 0.72, -0.95, 0.95)
	return _pcm_wav(out, sr)


func _synth_boom() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.85)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5509
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var tt := float(i) / sr
		ph += TAU * (130.0 * exp(-tt * 10.0) + 34.0) / sr
		lp += 0.22 * (rng.randf_range(-1.0, 1.0) - lp)
		out[i] = clampf((sin(ph) * exp(-tt * 4.5) * 0.8 + lp * exp(-tt * 7.0) * 0.65), -0.95, 0.95)
	return _pcm_wav(out, sr)


func _synth_boing() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var tt := float(i) / sr
		var f := 180.0 + 360.0 * minf(1.0, tt * 5.0) + 38.0 * sin(tt * 52.0)
		ph += TAU * f / sr
		out[i] = sin(ph) * exp(-tt * 5.2) * 0.78
	return _pcm_wav(out, sr)


func _synth_squeak() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.36)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := lerpf(980.0, 1620.0, sin(u * PI))
		ph += TAU * f / sr
		var env := sin(u * PI)
		out[i] = (sin(ph) * 0.7 + sin(ph * 2.0) * 0.25) * env * 0.72
	return _pcm_wav(out, sr)


class BaronTarget extends Node3D:
	var hit_radius := 8.5
	var destroyed := false
	var owner_chaos: Node = null

	func _ready() -> void:
		add_to_group("sky_target")

	func on_biplane_hit(pos: Vector3, _dmg: int = 1) -> void:
		if owner_chaos and is_instance_valid(owner_chaos):
			owner_chaos.call("on_baron_hit", pos)


class ChaosInteract extends Node3D:
	var prompt_text := "Use"
	var interact_radius := 4.8
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Fun")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()
