extends Node3D
## ASTEROID B-613 ("The Little Prince" Spherical Wrap-Around Planet):
##   - A cozy curved miniature planet (radius = 22 m) floating in the Goober Solar System
##     with TRUE 360-degree central radial gravity — walk over the poles, upside down
##     underneath, and wrap seamlessly all the way around!
##   - Cute radially-placed landmarks: The Precious Red Rose under a glass dome,
##     3 tiny smoking volcanoes (sweepable!), The Golden Fox (tameable companion who
##     trots around the sphere behind you!), The Little Prince & his sunset chair,
##     The Lamplighter & blinking brass streetlamp, Sheep-in-a-Box, Baobab Sprout,
##     and a dreamy Music-Box & Harp Waltz!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Story = preload("res://scripts/story.gd")
const UI = preload("res://scripts/ui_kit.gd")

const PLANET_CENTER := Vector3(-260.0, 2645.0, -210.0)
const PLANET_R := 22.0

const OCHRE := Color("e6b86a")
const OCHRE2 := Color("c9954c")
const ROSE_RED := Color("e82c4a")
const GOLD := Color("ffd64f")
const FOX_ORANGE := Color("eb7d28")
const PRINCE_GREEN := Color("3ca660")
const CREAM := Color("faf2df")
const DARK := Color("2b2633")
const SKY_CYAN := Color("7beeff")

var xwing_mgr: Node = null
var planet_root: Node3D
var planet_cam: Camera3D
var parked_xwing: Node3D
var fox_node: Node3D
var fox_up := Vector3(0.5, 0.7, 0.5).normalized()
var fox_fwd := Vector3.FORWARD
var fox_tamed := false
var lamp_glow: MeshInstance3D
var lamp_on := true
var lamp_t := 0.0
var baobab_node: Node3D
var baobab_pulled := false
var mini_sun: Node3D
var smoke_cd := 0.0
var vol_dirs: Array = []            # 3 volcano surface unit normals
var vol_swept := 0
var t := 0.0

# Interactive spots on the sphere: [{id, dir, prompt, r, action}]
var spots: Array = []

# True 360-degree spherical walking state (driven via player.vehicle_ref)
var on_planet := false
var p_up := Vector3.UP
var p_fwd := Vector3.FORWARD
var cam_fwd := Vector3.FORWARD
var p_alt := 0.0
var p_vy := 0.0
var walk_phase := 0.0
var nearest_spot: Dictionary = {}

# Compact prompt pill while on spherical planet (since normal player.gd interact loop is paused)
var _hud: CanvasLayer
var _prompt_pnl: PanelContainer
var _prompt_lbl: Label
var _title_lbl: Label


func _ready() -> void:
	name = "AsteroidB613"
	set_meta("no_cull", true)
	position = PLANET_CENTER

	planet_root = Node3D.new()
	planet_root.name = "SphereWorld"
	add_child(planet_root)
	planet_cam = Camera3D.new()
	planet_cam.top_level = true
	planet_cam.fov = 66.0
	planet_cam.far = 1600.0
	add_child(planet_cam)

	_build_sphere_planet()
	_build_landmarks()
	_build_hud()
	_register_music()


func _exit_tree() -> void:
	if _hud and is_instance_valid(_hud):
		_hud.queue_free()


## Helper: place a Node3D on the planet sphere along unit normal `dir` at height `h_off`.
func _place_on_sphere(dir: Vector3, h_off: float = 0.0) -> Node3D:
	var n := Node3D.new()
	var u := dir.normalized()
	var ref := Vector3.FORWARD if absf(u.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var rt := ref.cross(u).normalized()
	var fw := u.cross(rt).normalized()
	n.transform = Transform3D(Basis(rt, u, fw), u * (PLANET_R + h_off))
	planet_root.add_child(n)
	return n


func _build_sphere_planet() -> void:
	# Warm storybook curved golden-ochre asteroid sphere + cute little crater dimples & grass tufts!
	var sphere := Toon.ball(planet_root, PLANET_R, OCHRE, Vector3.ZERO, Vector3.ONE, true)
	sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Gentle glowing golden atmosphere halo!
	var halo := Toon.ball(planet_root, PLANET_R + 1.6, GOLD, Vector3.ZERO, Vector3.ONE, false)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.cull_mode = BaseMaterial3D.CULL_FRONT
	hm.albedo_color = Color(1.0, 0.88, 0.52, 0.22)
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Cute textured ochre patches & tiny meadow grass pads scattered around all 360 degrees!
	var patch_dirs := [
		Vector3(0.4, 0.8, 0.4), Vector3(-0.6, 0.6, 0.5), Vector3(0.7, -0.3, 0.6),
		Vector3(-0.7, -0.5, -0.4), Vector3(0.2, -0.9, 0.3), Vector3(-0.3, 0.3, -0.9),
		Vector3(0.8, 0.4, -0.4), Vector3(-0.4, -0.8, 0.4),
	]
	for idx in patch_dirs.size():
		var h := _place_on_sphere(patch_dirs[idx], -0.15)
		var col := Color("76bd58") if idx % 2 == 0 else OCHRE2
		Toon.cyl(h, 3.2 + float(idx % 3) * 0.9, 3.6 + float(idx % 3) * 0.9, 0.45, col, Vector3.ZERO, Vector3.ZERO, false, 12)
	# Tiny personal sunset-sun orbiting Asteroid B-613 so you can watch endless sunsets!
	mini_sun = Node3D.new()
	var sball := Toon.ball(mini_sun, 3.8, Color("ffbe44"), Vector3.ZERO, Vector3.ONE, false)
	sball.material_override = Toon.mat(Color("ffd055"), false, 2.8)
	add_child(mini_sun)

	# Glowing orbital landing ring hovering outside the planet so space pilots spot it!
	var ring := Toon.add_mesh(self, Toon.torus_mesh(28.5, 29.8), GOLD, Vector3.ZERO, Vector3(22, 0, 12), false)
	ring.material_override = Toon.mat(GOLD, false, 1.5)
	Toon.sign_label(self, "ASTEROID B-613 (LITTLE PRINCE)", Vector3(0, PLANET_R + 12.0, 0), 68, GOLD)


func _build_landmarks() -> void:
	spots.clear()

	# 1. NORTH POLE: Parked Tiny X-Wing Landing Spot (to blast back to Orbit anytime!)
	var pad_dir := Vector3(0.0, 1.0, 0.0)
	var pad := _place_on_sphere(pad_dir, -0.05)
	Toon.cyl(pad, 4.2, 4.5, 0.35, Color("7b8ca0"), Vector3.ZERO, Vector3.ZERO, false, 16)
	var pring := Toon.add_mesh(pad, Toon.torus_mesh(3.6, 4.0), SKY_CYAN, Vector3(0, 0.22, 0), Vector3.ZERO, false)
	pring.material_override = Toon.mat(SKY_CYAN, false, 1.8)
	parked_xwing = _make_mini_xwing_prop()
	parked_xwing.position = Vector3(0, 0.35, 0)
	parked_xwing.visible = false
	pad.add_child(parked_xwing)
	spots.append({"id": "xwing", "dir": pad_dir, "prompt": "Launch back to Orbit!", "r": 5.5, "action": _depart_planet})

	# 2. THE PRECIOUS RED ROSE UNDER HER GLOWING GLASS BELL JAR!
	var rose_dir := Vector3(0.38, 0.86, 0.33).normalized()
	var rose := _place_on_sphere(rose_dir, 0.0)
	Toon.cyl(rose, 1.5, 1.7, 0.35, CREAM, Vector3(0, 0.15, 0), Vector3.ZERO, false, 12)
	Toon.cyl(rose, 0.08, 0.10, 1.4, PRINCE_GREEN, Vector3(0, 0.95, 0), Vector3.ZERO, false, 6)
	Toon.box(rose, Vector3(0.55, 0.12, 0.25), PRINCE_GREEN, Vector3(0.28, 0.95, 0), Vector3(0, 0, 24), false)
	Toon.ball(rose, 0.42, ROSE_RED, Vector3(0, 1.82, 0), Vector3(1.0, 1.15, 1.0))
	Toon.ball(rose, 0.24, Color("ff6b82"), Vector3(0, 2.02, 0), Vector3.ONE, false)
	# Translucent glass bell dome!
	var dome := Toon.cyl(rose, 1.05, 1.15, 2.6, SKY_CYAN, Vector3(0, 1.55, 0), Vector3.ZERO, false, 14)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.75, 0.96, 1.0, 0.28)
	dome.material_override = gm
	Toon.ball(rose, 0.18, GOLD, Vector3(0, 2.95, 0), Vector3.ONE, false)
	var rlbl := Toon.sign_label(rose, "The Rose", Vector3(0, 3.6, 0), 32, ROSE_RED)
	rlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spots.append({"id": "rose", "dir": rose_dir, "prompt": "Compliment The Rose", "r": 4.2, "action": _talk_rose})

	# 3. THE LITTLE PRINCE ("Le Petit Goober") + HIS COZY SUNSET CHAIR!
	var lp_dir := Vector3(-0.34, 0.88, 0.32).normalized()
	var lp := _place_on_sphere(lp_dir, 0.0)
	Toon.cyl(lp, 0.26, 0.34, 0.95, PRINCE_GREEN, Vector3(0, 0.65, 0), Vector3.ZERO, true, 10)
	Toon.ball(lp, 0.28, Color("f6d4b2"), Vector3(0, 1.35, 0))
	# Spiky golden storybook hair + flowing golden scarf!
	for k in 5:
		var a := float(k) * TAU / 5.0
		Toon.cyl(lp, 0.0, 0.14, 0.34, GOLD, Vector3(cos(a) * 0.16, 1.62, sin(a) * 0.16), Vector3(sin(a) * 24.0, 0, -cos(a) * 24.0), false, 6)
	Toon.add_mesh(lp, Toon.torus_mesh(0.18, 0.26), GOLD, Vector3(0, 1.12, 0), Vector3.ZERO, false)
	Toon.box(lp, Vector3(0.18, 0.06, 1.2), GOLD, Vector3(0.22, 1.08, -0.58), Vector3(12, 0, 0), false)
	# Tiny wooden sunset chair right beside him
	Toon.box(lp, Vector3(0.95, 0.14, 0.95), Color("9c693a"), Vector3(1.5, 0.55, 0))
	Toon.box(lp, Vector3(0.95, 1.0, 0.14), Color("9c693a"), Vector3(1.5, 1.05, -0.42))
	var llbl := Toon.sign_label(lp, "The Little Prince", Vector3(0, 2.35, 0), 34, GOLD)
	llbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spots.append({"id": "prince", "dir": lp_dir, "prompt": "Talk to Little Prince", "r": 4.4, "action": _talk_prince})

	# 4. THREE TINY VOLCANOES (2 active smoking + 1 extinct stool — sweepable!)
	vol_dirs = [
		Vector3(0.88, 0.22, -0.42).normalized(),
		Vector3(0.76, -0.18, -0.62).normalized(),
		Vector3(0.62, 0.15, -0.77).normalized(),
	]
	for idx in vol_dirs.size():
		var vd: Vector3 = vol_dirs[idx]
		var v := _place_on_sphere(vd, -0.2)
		var vh := 2.4 if idx < 2 else 1.5
		Toon.cyl(v, 0.65, 1.65, vh, Color("7d5d4b"), Vector3(0, vh * 0.5, 0), Vector3.ZERO, true, 10)
		var rim := Toon.ball(v, 0.58, Color("ff7b36") if idx < 2 else Color("5c483d"), Vector3(0, vh, 0), Vector3(1.0, 0.35, 1.0), false)
		if idx < 2:
			rim.material_override = Toon.mat(Color("ff7b36"), false, 1.8)
		spots.append({"id": "vol_%d" % idx, "dir": vd, "prompt": "Sweep Tiny Volcano!", "r": 4.0, "action": func() -> void: _sweep_volcano(idx)})

	# 5. THE GOLDEN FOX (tameable companion who trots around the entire sphere with you!)
	fox_node = Node3D.new()
	planet_root.add_child(fox_node)
	Toon.box(fox_node, Vector3(0.52, 0.45, 0.95), FOX_ORANGE, Vector3(0, 0.52, 0))
	Toon.ball(fox_node, 0.32, FOX_ORANGE, Vector3(0, 0.85, 0.55), Vector3(1.0, 0.92, 1.15))
	Toon.ball(fox_node, 0.14, CREAM, Vector3(0, 0.78, 0.88), Vector3(1.0, 0.8, 1.2), false)
	Toon.ball(fox_node, 0.06, DARK, Vector3(0, 0.82, 1.02), Vector3.ONE, false)
	for sx in [-0.18, 0.18]:
		Toon.cyl(fox_node, 0.0, 0.14, 0.44, FOX_ORANGE, Vector3(sx, 1.22, 0.48), Vector3(0, 0, -sx * 24.0), false, 6)
	Toon.ball(fox_node, 0.24, FOX_ORANGE, Vector3(0, 0.62, -0.78), Vector3(0.8, 0.8, 1.8))
	Toon.ball(fox_node, 0.18, CREAM, Vector3(0, 0.68, -1.12), Vector3.ONE, false)
	var flbl := Toon.sign_label(fox_node, "The Golden Fox", Vector3(0, 1.75, 0), 30, FOX_ORANGE)
	flbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sync_fox_transform()
	spots.append({"id": "fox", "dir": fox_up, "prompt": "Tame The Golden Fox", "r": 4.4, "action": _talk_fox})

	# 6. THE LAMPLIGHTER & BLINKING BRASS STREETLAMP (opposite side of the sphere!)
	var lamp_dir := Vector3(-0.82, -0.36, -0.44).normalized()
	var lm := _place_on_sphere(lamp_dir, 0.0)
	Toon.cyl(lm, 0.12, 0.18, 4.6, DARK, Vector3(0, 2.3, 0), Vector3.ZERO, true, 8)
	lamp_glow = Toon.ball(lm, 0.48, GOLD, Vector3(0, 4.85, 0), Vector3.ONE, false)
	lamp_glow.material_override = Toon.mat(GOLD, false, 2.4)
	# Cute Lamplighter NPC standing beside the pole!
	Toon.cyl(lm, 0.24, 0.32, 0.85, Color("3c5a98"), Vector3(1.2, 0.6, 0), Vector3.ZERO, true, 8)
	Toon.ball(lm, 0.26, Color("f0c4a0"), Vector3(1.2, 1.25, 0))
	Toon.cyl(lm, 0.28, 0.28, 0.32, DARK, Vector3(1.2, 1.56, 0), Vector3.ZERO, false, 8)
	var lmlbl := Toon.sign_label(lm, "The Lamplighter", Vector3(1.2, 2.2, 0), 30, CREAM)
	lmlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spots.append({"id": "lamp", "dir": lamp_dir, "prompt": "Talk to Lamplighter", "r": 4.5, "action": _talk_lamplighter})

	# 7. SHEEP-IN-A-BOX & CUTE BAOBAB SPROUT (South Pole — upside down!!)
	var box_dir := Vector3(0.12, -0.96, 0.25).normalized()
	var bx := _place_on_sphere(box_dir, 0.0)
	Toon.box(bx, Vector3(1.6, 1.2, 1.2), Color("c89b62"), Vector3(0, 0.6, 0))
	for k in 3:
		Toon.ball(bx, 0.10, DARK, Vector3(-0.35 + float(k) * 0.35, 0.72, 0.62), Vector3.ONE, false)
	var blbl := Toon.sign_label(bx, "A Box (Sheep Inside!)", Vector3(0, 1.9, 0), 30, CREAM)
	blbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spots.append({"id": "sheep", "dir": box_dir, "prompt": "Peek in Sheep Box", "r": 4.2, "action": _talk_sheep_box})

	var bao_dir := Vector3(-0.32, -0.82, 0.48).normalized()
	baobab_node = _place_on_sphere(bao_dir, 0.0)
	Toon.cyl(baobab_node, 0.45, 0.85, 2.4, Color("8a5a32"), Vector3(0, 1.2, 0), Vector3.ZERO, true, 8)
	Toon.ball(baobab_node, 1.25, Color("48a846"), Vector3(0, 2.6, 0), Vector3(1.2, 0.8, 1.2))
	spots.append({"id": "baobab", "dir": bao_dir, "prompt": "Pull Baobab Sprout!", "r": 4.2, "action": _pull_baobab})


func _make_mini_xwing_prop() -> Node3D:
	var n := Node3D.new()
	Toon.box(n, Vector3(0.95, 0.72, 3.6), CREAM, Vector3(0, 0.8, 0))
	Toon.cyl(n, 0.12, 0.48, 1.8, CREAM, Vector3(0, 0.78, 2.6), Vector3(90, 0, 0), true, 8)
	Toon.box(n, Vector3(0.65, 0.45, 1.1), SKY_CYAN, Vector3(0, 1.28, 0.25), Vector3(-12, 0, 0), false)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var ang: float = float(sy) * float(sx) * 16.0
			Toon.box(n, Vector3(2.5, 0.12, 0.95), CREAM, Vector3(sx * 1.6, 0.85 + sy * 0.28, -0.55), Vector3(0, 0, ang))
			Toon.cyl(n, 0.06, 0.06, 1.5, ROSE_RED, Vector3(sx * 2.85, 0.85 + sy * 0.52, 0.15), Vector3(90, 0, 0), false, 6)
	return n


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 6
	_hud.visible = false
	add_child(_hud)
	_title_lbl = Label.new()
	_title_lbl.anchor_left = 0.5
	_title_lbl.anchor_right = 0.5
	_title_lbl.offset_left = -260
	_title_lbl.offset_right = 260
	_title_lbl.offset_top = 14
	_title_lbl.offset_bottom = 48
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", GOLD)
	_title_lbl.text = "ASTEROID B-613  —  Walk 360° Around the Planet!  (Return to X-Wing to Launch)"
	_hud.add_child(_title_lbl)

	_prompt_pnl = PanelContainer.new()
	_prompt_pnl.anchor_left = 0.5
	_prompt_pnl.anchor_right = 0.5
	_prompt_pnl.anchor_top = 1.0
	_prompt_pnl.anchor_bottom = 1.0
	_prompt_pnl.offset_left = -190
	_prompt_pnl.offset_right = 190
	_prompt_pnl.offset_top = -72
	_prompt_pnl.offset_bottom = -22
	_prompt_pnl.add_theme_stylebox_override("panel", UI.panel(Color("1a182b"), GOLD, 12))
	_prompt_pnl.visible = false
	_hud.add_child(_prompt_pnl)
	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 16)
	_prompt_lbl.add_theme_color_override("font_color", CREAM)
	_prompt_pnl.add_child(_prompt_lbl)


func _register_music() -> void:
	# Dreamy storybook Music-Box & Harp 3/4 Waltz for Asteroid B-613!
	if Music and Music.has_method("register_theme"):
		Music.register_theme("little_prince", {
			"bpm": 98,
			"bpb": 3,
			"echo": 0.34,
			"chords": "F C Dm Am | Bb F Gm C7 | F C Dm Bb | F C F F",
			"parts": [
				{"inst": "musicbox", "vol": 0.46, "pan": -0.2, "notes": "A5:1 C6:1 A5:1 | G5:2 E5:1 | F5:1 A5:1 G5:1 | E5:3 | D5:1 F5:1 Bb5:1 | A5:2 F5:1 | G5:1 Bb5:1 A5:1 | G5:3 | A5:1 C6:1 F6:1 | E6:2 C6:1 | D6:1 C6:1 A5:1 | Bb5:2 D6:1 | C6:1 A5:1 F5:1 | G5:2 E5:1 | F5:3 | F5:2 -:1"},
				{"inst": "harp", "vol": 0.36, "pan": 0.38, "seq": "0:0.5 1 2 3 2 1", "low": 53},
				{"inst": "flute", "vol": 0.28, "pan": 0.25, "notes": "-:24 A5:2 C6:1 | G5:2 E5:1 | F5:2 A5:1 | D5:2 F5:1 | C5:2 F5:1 | G5:2 C5:1 | A5:3 | F5:2 -:1"},
				{"inst": "bass", "vol": 0.32, "seq": "0:3", "low": 41},
			],
		})


# =================================================================== enter / exit / 360 spherical walk

func land_player(p: CharacterBody3D) -> void:
	on_planet = true
	parked_xwing.visible = true
	p.vehicle_ref = self
	p.state = "normal"
	p.velocity = Vector3.ZERO
	p_up = Vector3(0.0, 0.96, 0.28).normalized()
	p_fwd = Vector3(0.0, -0.28, 0.96).normalized()
	cam_fwd = p_fwd
	p_alt = 0.0
	p_vy = 0.0
	_hud.visible = true
	Story.start_quest("little_prince")
	if Music and Music.is_ready("little_prince"):
		Music.force_track = "little_prince"
	Game.hud.toast("Welcome to Asteroid B-613! Walk all 360° around the tiny planet!", 3.6)


func _depart_planet() -> void:
	var p = Game.player
	on_planet = false
	parked_xwing.visible = false
	_hud.visible = false
	if Game.rig and Game.rig.cam:
		Game.rig.cam.current = true
	if p != null and is_instance_valid(p):
		p.global_transform.basis = Basis.IDENTITY
		p.model.rotation = Vector3.ZERO
		p.arm_l.rotation = Vector3.ZERO
		p.arm_r.rotation = Vector3.ZERO
		p.leg_l.rotation = Vector3.ZERO
		p.leg_r.rotation = Vector3.ZERO
		p.vehicle_ref = null
	if Music and Music.force_track == "little_prince":
		Music.force_track = ""
	if xwing_mgr and xwing_mgr.has_method("launch_from_planet"):
		xwing_mgr.call("launch_from_planet", PLANET_CENTER + Vector3(0, PLANET_R + 12.0, 0))


func drive_player(p: CharacterBody3D, delta: float) -> void:
	var can: bool = Game.can_act() and (Game.hud == null or not (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active))
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can else Vector2.ZERO
	var sprint: bool = can and Input.is_action_pressed("sprint")
	var cam_turn := Input.get_axis("cam_right", "cam_left") if can else 0.0

	# Rotate camera smoothly around local radial up
	if absf(cam_turn) > 0.1:
		cam_fwd = cam_fwd.rotated(p_up, cam_turn * 2.2 * delta)
	cam_fwd = (cam_fwd - p_up * cam_fwd.dot(p_up)).normalized()
	var cam_right := cam_fwd.cross(p_up).normalized()

	# True 360-degree surface movement along the curved sphere!
	var move_dir := (cam_fwd * -mv.y + cam_right * mv.x)
	var spd := 12.5 if sprint else 8.2
	if move_dir.length() > 0.12:
		var md := move_dir.normalized()
		var step := md * spd * delta
		var old_up := p_up
		p_up = (p_up + step / (PLANET_R + p_alt)).normalized()
		# Parallel-transport cam_fwd cleanly over the curved sphere (zero gimbal lock at poles!)
		var axis := old_up.cross(p_up)
		if axis.length_squared() > 0.000001:
			var ang := asin(clampf(axis.length(), -1.0, 1.0))
			cam_fwd = cam_fwd.rotated(axis.normalized(), ang).normalized()
		p_fwd = p_fwd.lerp(md, clampf(delta * 10.0, 0.0, 1.0))
		p_fwd = (p_fwd - p_up * p_fwd.dot(p_up)).normalized()
		walk_phase += delta * (13.0 if sprint else 9.0)
	else:
		p_fwd = (p_fwd - p_up * p_fwd.dot(p_up)).normalized()

	# Cozy low-gravity radial jump!
	if can and Input.is_action_just_pressed("jump") and p_alt <= 0.05:
		p_vy = 13.5
		Sfx.play("jump", 0.08, -4.0)
	p_vy -= 19.0 * delta
	p_alt += p_vy * delta
	if p_alt <= 0.0:
		p_alt = 0.0
		p_vy = 0.0

	# Apply exact spherical upright transform to Wren!
	var right := p_fwd.cross(p_up).normalized()
	p_fwd = p_up.cross(right).normalized()
	var world_pos := PLANET_CENTER + p_up * (PLANET_R + p_alt)
	p.global_transform = Transform3D(Basis(right, p_up, p_fwd), world_pos)
	p.model.rotation = Vector3.ZERO
	var swing := sin(walk_phase) * 0.65 if move_dir.length() > 0.12 and p_alt <= 0.05 else 0.0
	p.leg_l.rotation = Vector3(swing, 0, 0)
	p.leg_r.rotation = Vector3(-swing, 0, 0)
	p.arm_l.rotation = Vector3(-swing * 0.8, 0, 0)
	p.arm_r.rotation = Vector3(swing * 0.8, 0, 0)

	# Co-op helpers trot along the curved sphere right behind Wren!
	var helpers := get_tree().get_nodes_in_group("coop_helper")
	for idx in helpers.size():
		var h = helpers[idx]
		if is_instance_valid(h) and h is Node3D:
			var hu := (p_up - p_fwd * 0.14 + right * (0.12 if idx % 2 == 0 else -0.12)).normalized()
			(h as Node3D).global_position = PLANET_CENTER + hu * PLANET_R

	# Smooth spherical chase camera oriented with local planet `p_up` (no letterbox bars!)
	if planet_cam != null:
		var cpos := world_pos - cam_fwd * 9.8 + p_up * 4.6
		planet_cam.global_position = planet_cam.global_position.lerp(cpos, clampf(delta * 8.0, 0.0, 1.0)) if planet_cam.current else cpos
		planet_cam.look_at(world_pos + p_up * 1.8 + cam_fwd * 2.0, p_up)
		planet_cam.current = true

	# Find nearest interactive Little Prince landmark!
	nearest_spot = {}
	var best_d := INF
	for sp in spots:
		var sp_world: Vector3 = PLANET_CENTER + (sp["dir"] as Vector3) * PLANET_R
		var dd := world_pos.distance_to(sp_world)
		if dd < float(sp["r"]) and dd < best_d:
			best_d = dd
			nearest_spot = sp
	if not nearest_spot.is_empty() and can:
		_prompt_pnl.visible = true
		_prompt_lbl.text = "%s  %s" % [Game.btn("interact"), str(nearest_spot["prompt"])]
		if Game.pressed("interact"):
			var act: Callable = nearest_spot["action"]
			if act.is_valid():
				act.call()
	else:
		_prompt_pnl.visible = false


# =================================================================== cute Little Prince interactions

func _talk_prince() -> void:
	if not Game.flag("sq_little_prince_done"):
		Story.finish_quest("little_prince")
		Game.glass += 85
		Game.stats_changed.emit()
		Music.stinger("item_get")
		await Game.say([
			["The Little Prince", "Oh! A traveler from the Water Planet! And you arrived in such a shiny little X-shaped starship!"],
			["The Little Prince", "My asteroid is very small — walk straight ahead for twenty seconds and you'll come right back to my chair!"],
			["The Little Prince", "Please say hello to my Rose, sweep my tiny volcanoes, and tame my Golden Fox! Here are 85 {cur} from the stars."],
		])
		Game.request_save()
	else:
		await Game.say([
			["The Little Prince", "Look up! On Asteroid B-613, you can watch forty-four sunsets a day just by pulling your chair a few feet!"],
			["The Little Prince", "Come visit my Rose and the Fox whenever your heart misses the stars."],
		])


func _talk_rose() -> void:
	Fx.sparks(PLANET_CENTER + Vector3(0.38, 0.86, 0.33).normalized() * (PLANET_R + 2.0), ROSE_RED, 10)
	await Game.say([
		["The Rose", "*Ahem!* You're terribly late. And is that a draft from your starfighter? Put my glass dome back properly!"],
		["The Rose", "...Though I suppose you ARE rather charming for an explorer. You may tell me I'm the finest rose in the entire galaxy."],
	])


func _talk_fox() -> void:
	if not fox_tamed:
		fox_tamed = true
		Fx.sparks(fox_node.global_position, GOLD, 14)
		await Game.say([
			["The Golden Fox", "If you tame me, then we shall need each other — I'll follow you all around this little planet!"],
			["The Golden Fox", "Here is my secret: what is essential is invisible to the eye... except your tiny X-Wing. That thing is VERY visible."],
		])
	else:
		await Game.say([["The Golden Fox", "*Happy yip!* Look how fast we can run upside-down around the south pole!"]])


func _sweep_volcano(idx: int) -> void:
	vol_swept += 1
	var wp: Vector3 = PLANET_CENTER + (vol_dirs[idx] as Vector3) * (PLANET_R + 2.4)
	Fx.dust(wp, 10, CREAM, 0.7)
	Fx.sparks(wp, GOLD, 8)
	Game.hud.toast("Swept Tiny Volcano #%d clean! No eruptions today! (Swept: %d)" % [idx + 1, vol_swept], 2.5)


func _talk_lamplighter() -> void:
	await Game.say([
		["The Lamplighter", "Good morning! *click* Good evening! *click* Good morning! *click*"],
		["The Lamplighter", "My planet turns faster every year — I barely have time to blink before it's sunrise again! Orders are orders!"],
	])


func _talk_sheep_box() -> void:
	await Game.say([
		["Sheep-in-a-Box", "*Soft muffled baa from inside the wooden crate.*"],
		["Sheep-in-a-Box", "(It's asleep. Whatever kind of sheep you imagined is definitely the exact one inside!)"],
	])


func _pull_baobab() -> void:
	if not baobab_pulled:
		baobab_pulled = true
		baobab_node.visible = false
		Game.glass += 20
		Game.stats_changed.emit()
		Fx.sparks(baobab_node.global_position, Color("66e055"), 12)
		Game.hud.toast("Pulled out the cheeky Baobab Sprout before it took over the planet! (+20 {cur})", 3.2)
	else:
		Game.hud.toast("All clear — no sneaky Baobabs left!", 2.0)


# =================================================================== process

func _sync_fox_transform() -> void:
	var u := fox_up.normalized()
	var fw := (fox_fwd - u * fox_fwd.dot(u)).normalized()
	if fw.length() < 0.1:
		fw = (Vector3.FORWARD - u * u.z).normalized()
	var rt := fw.cross(u).normalized()
	fox_node.transform = Transform3D(Basis(rt, u, fw), u * PLANET_R)


func _process(delta: float) -> void:
	t += delta
	# Orbit mini personal sunset-sun gracefully around Asteroid B-613!
	mini_sun.position = Vector3(cos(t * 0.28) * 44.0, sin(t * 0.28) * 32.0, sin(t * 0.14) * 28.0)
	# Blink the Lamplighter's streetlamp every 3.5 seconds!
	lamp_t += delta
	if lamp_t >= 3.5:
		lamp_t = 0.0
		lamp_on = not lamp_on
		lamp_glow.material_override = Toon.mat(GOLD if lamp_on else Color("4a4752"), false, 2.5 if lamp_on else 0.0)
	if not on_planet:
		return
	# Cute volcano smoke puffs!
	smoke_cd -= delta
	if smoke_cd <= 0.0:
		smoke_cd = 0.75
		for idx in 2:
			var wp: Vector3 = PLANET_CENTER + (vol_dirs[idx] as Vector3) * (PLANET_R + 2.5)
			Fx.dust(wp, 1, CREAM, 0.45)
	# Tamed Golden Fox happily trots around the curved sphere behind Wren!
	if fox_tamed:
		var ang := fox_up.angle_to(p_up)
		if ang > 0.15:
			var step_dir := (p_up - fox_up * fox_up.dot(p_up)).normalized()
			fox_up = (fox_up + step_dir * minf(ang - 0.14, delta * 0.45)).normalized()
			fox_fwd = step_dir
			_sync_fox_transform()
			for sp in spots:
				if str(sp["id"]) == "fox":
					sp["dir"] = fox_up
					break
