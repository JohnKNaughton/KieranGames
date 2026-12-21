extends Node3D
## THE YELLOW SUBMARINE ("USS Goober") & THE SUNKEN LAGOON REEF:
##   - Chunky cel-shaded Yellow Submarine docked just north of Windmere's West Dock.
##   - Full 3D underwater driving: dive down to y = -54 m into a sunlit coral reef with
##     animated swaying kelp, sunken pirate galleons, friendly swimming Manta Rays &
##     boost rings, a Glass-Dome Atlantis Tiki Lounge (Professor Octavius), 8 absurd
##     sunken treasures scooped by the Salvage Claw, and goofy boss King Pinch-a-Kraken!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Story = preload("res://scripts/story.gd")

const SUB_YELLOW := Color("ffd02c")
const SUB_ORANGE := Color("f07c24")
const BRASS := Color("e2b240")
const TEAL := Color("24c6c4")
const AQUA := Color("6ef4ff")
const CORAL_PINK := Color("ff5c8a")
const CORAL_PURP := Color("9a58d8")
const SAND := Color("e8d294")
const WOOD := Color("8b5a2b")
const DARKWOOD := Color("4e3118")
const CREAM := Color("faf1dc")

const REEF_Y := -54.0

var wm_center := Vector3.ZERO
var dock_pos := Vector3.ZERO
var sub_home := Vector3.ZERO
var reef_center := Vector3.ZERO
var lounge_pos := Vector3.ZERO
var kraken_pos := Vector3.ZERO

# Submarine vehicle state (read by camera_rig.gd "vehicle" mode)
var sub_node: Node3D
var sub_prop: Node3D
var sub_claw: Node3D
var claw_ext := 0.0
var occupied := false
var cam_heading := 0.0
var cam_speed := 0.0
var cam_len := 12.0
var cam_fov := 74.0
var cam_pitch := -0.22
var sub_vel := Vector3.ZERO
var boost_t := 0.0
var fire_cd := 0.0
var sonar_cd := 0.0
var bubble_cd := 0.0
var t := 0.0

# Animated reef elements
var kelp_stalks: Array = []          # [Node3D, phase]
var manta_rays: Array = []           # [Node3D, wl, wr, rad, hy, spd, phase]
var boost_rings: Array = []          # [Vector3 pos, Node3D ring, cd]
var treasures: Array = []            # [{id, title, pos, node, collected}]
var torpedoes: Array = []            # [{node, pos, vel, life}]
var ink_puffs: Array = []            # [{node, pos, vel, life}]

# King Pinch-a-Kraken boss state
var kraken_root: Node3D
var kraken_arms: Array = []          # [Node3D, phase]
var kraken_spots: Array = []         # [{node, alive}]
var kraken_shades: Node3D
var kraken_hp := 5
var kraken_defeated := false
var kraken_atk_cd := 2.4

# HUD & Audio
var _hud_layer: CanvasLayer
var _tint_rect: ColorRect
var _hud_panel: PanelContainer
var _hud_stats: Label
var _hud_hints: Label
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}

const TREASURE_DEFS := [
	["sub_t0", "Grandma's Lost Teapot", Vector3(-34, 1.5, -20)],
	["sub_t1", "Soggy Crown of Atlantis", Vector3(28, 1.5, -28)],
	["sub_t2", "Pirate's Unopened Pizza Box", Vector3(-48, 3.0, 26)],
	["sub_t3", "Golden Rubber Ducky", Vector3(42, 1.5, 22)],
	["sub_t4", "Cartridge of Goober 64", Vector3(-16, 1.5, 44)],
	["sub_t5", "Sir Crab's Monocle", Vector3(54, 2.0, -4)],
	["sub_t6", "Bottled Sea Shanty", Vector3(-56, 2.0, -42)],
	["sub_t7", "Diamond Anchor", Vector3(14, 2.0, 48)],
]


func _ready() -> void:
	name = "SunkenLagoon"
	set_meta("no_cull", true)
	add_to_group("chart_marker")
	wm_center = Game.cell_center(2, 2)
	dock_pos = wm_center + Vector3(-118.0, 1.0, -24.0)
	sub_home = wm_center + Vector3(-129.0, 0.25, -24.0)
	reef_center = wm_center + Vector3(-168.0, REEF_Y, -24.0)
	lounge_pos = reef_center + Vector3(0.0, 0.5, 8.0)
	kraken_pos = reef_center + Vector3(-8.0, 2.0, -56.0)
	kraken_defeated = Game.flag("sq_sunken_lagoon_done")

	_build_surface_dock()
	_build_yellow_submarine()
	_build_sunken_reef()
	_build_atlantis_tiki_lounge()
	_build_kraken_boss()
	_build_hud()
	_build_audio_and_music()


func _exit_tree() -> void:
	if _hud_layer and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()


func chart_markers() -> Array:
	var p := sub_node.global_position if is_instance_valid(sub_node) else sub_home
	return [{"pos": p, "kind": "star", "color": SUB_YELLOW, "label": "Yellow Submarine & Reef"}]


# =================================================================== dock & Yellow Submarine

func _build_surface_dock() -> void:
	var dk := Node3D.new()
	dk.name = "SubmarinePier"
	dk.position = dock_pos
	add_child(dk)
	# Timber pier connecting Windmere's west shore out to the Yellow Submarine
	Toon.solid_box(dk, Vector3(13.0, 0.45, 5.4), WOOD, Vector3(-1.5, -0.1, 0))
	for sx in [-6.5, -1.5, 3.5]:
		for sz in [-2.2, 2.2]:
			Toon.cyl(dk, 0.20, 0.22, 4.6, DARKWOOD, Vector3(sx, -2.3, sz))
	# Glowing yellow submarine dive-buoy & welcoming sign!
	Toon.cyl(dk, 0.12, 0.14, 3.8, DARKWOOD, Vector3(-6.2, 1.8, -2.2))
	var lamp := Toon.ball(dk, 0.34, SUB_YELLOW, Vector3(-6.2, 3.9, -2.2), Vector3.ONE, false)
	lamp.material_override = Toon.mat(SUB_YELLOW, false, 2.0)
	Toon.sign_label(dk, "USS GOOBER SUBMARINE", Vector3(-3.0, 4.2, -2.4), 42, SUB_YELLOW)


func _build_yellow_submarine() -> void:
	sub_node = Node3D.new()
	sub_node.name = "YellowSubmarine"
	sub_node.position = sub_home
	cam_heading = -PI * 0.5
	sub_node.rotation.y = cam_heading
	add_child(sub_node)

	# Chunky joyful cartoon yellow teardrop hull (facing +Z!)
	Toon.ball(sub_node, 2.15, SUB_YELLOW, Vector3(0, 1.2, 0.2), Vector3(0.95, 0.92, 2.05))
	# Bright orange diving band + brass rivet collar
	Toon.cyl(sub_node, 2.04, 2.04, 0.55, SUB_ORANGE, Vector3(0, 1.2, 1.4), Vector3(90, 0, 0), false, 16)
	Toon.cyl(sub_node, 1.96, 1.96, 0.25, BRASS, Vector3(0, 1.2, -1.4), Vector3(90, 0, 0), false, 16)
	# Giant domed glass viewing bubble nose (Wren's cockpit visible right inside!)
	var nose := Toon.ball(sub_node, 1.55, AQUA, Vector3(0, 1.28, 3.35), Vector3(0.95, 0.92, 0.95), false)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.55, 0.94, 1.0, 0.44)
	nose.material_override = gm
	# Side portholes with glowing warm cabin light
	for sx in [-1.95, 1.95]:
		for sz in [-0.7, 0.9]:
			Toon.cyl(sub_node, 0.44, 0.44, 0.16, BRASS, Vector3(sx, 1.32, sz), Vector3(0, 0, 90), false, 12)
			var glass := Toon.cyl(sub_node, 0.32, 0.32, 0.20, Color("c4f8ff"), Vector3(sx, 1.32, sz), Vector3(0, 0, 90), false, 12)
			glass.material_override = Toon.mat(Color("c4f8ff"), false, 1.6)
	# Twin glowing underwater headlamps!
	for sx in [-0.95, 0.95]:
		Toon.cyl(sub_node, 0.26, 0.20, 0.42, BRASS, Vector3(sx, 0.45, 3.4), Vector3(90, 0, 0), false, 10)
		var hl := Toon.ball(sub_node, 0.22, Color("fff8c4"), Vector3(sx, 0.45, 3.65), Vector3.ONE, false)
		hl.material_override = Toon.mat(Color("fff8c4"), false, 2.8)
	# Conning tower + jaunty spinning brass periscope!
	Toon.cyl(sub_node, 0.85, 1.05, 1.65, SUB_YELLOW, Vector3(0, 3.35, 0.1), Vector3.ZERO, true, 12)
	Toon.cyl(sub_node, 0.92, 0.92, 0.24, SUB_ORANGE, Vector3(0, 3.95, 0.1), Vector3.ZERO, false, 12)
	Toon.cyl(sub_node, 0.14, 0.14, 1.45, BRASS, Vector3(0, 4.75, 0.15), Vector3.ZERO, false, 8)
	Toon.cyl(sub_node, 0.14, 0.16, 0.55, BRASS, Vector3(0, 5.45, 0.40), Vector3(90, 0, 0), false, 8)
	# Diving planes & tail stabilizers
	Toon.box(sub_node, Vector3(5.6, 0.18, 1.15), SUB_ORANGE, Vector3(0, 1.15, -0.4))
	Toon.box(sub_node, Vector3(0.18, 2.6, 1.4), SUB_ORANGE, Vector3(0, 1.2, -4.1))
	Toon.box(sub_node, Vector3(3.2, 0.18, 1.2), SUB_YELLOW, Vector3(0, 1.2, -4.1))
	# Spinning rear brass propeller!
	sub_prop = Node3D.new()
	sub_prop.position = Vector3(0, 1.2, -4.85)
	sub_node.add_child(sub_prop)
	Toon.ball(sub_prop, 0.30, BRASS, Vector3.ZERO)
	for k in 3:
		Toon.box(sub_prop, Vector3(0.32, 1.85, 0.08), BRASS, Vector3.ZERO, Vector3(0, 0, k * 60.0), false)
	# Spring-loaded Brass Salvage Claw tucked under the nose!
	sub_claw = Node3D.new()
	sub_claw.position = Vector3(0, -0.15, 2.6)
	sub_node.add_child(sub_claw)
	Toon.cyl(sub_claw, 0.10, 0.10, 1.8, BRASS, Vector3(0, 0, 0.9), Vector3(90, 0, 0), false, 8)
	for sx in [-0.36, 0.36]:
		Toon.box(sub_claw, Vector3(0.16, 0.16, 0.85), SUB_ORANGE, Vector3(sx, 0, 2.0), Vector3(0, -sx * 38.0, 0), false)

	# Interactable hatch trigger!
	var trig := SubInteract.new()
	trig.name = "SubHatch"
	trig.position = Vector3(0, 1.8, 0)
	trig.prompt_text = "Board Yellow Submarine!"
	trig.interact_radius = 6.2
	trig.on_use = enter_submarine
	sub_node.add_child(trig)


# =================================================================== Sunken Lagoon Reef

func _build_sunken_reef() -> void:
	var rf := Node3D.new()
	rf.name = "SunkenReefSeabed"
	rf.position = reef_center
	add_child(rf)

	# Giant sandy sunlit ocean-floor basin (radius 115 m) with terraced coral cliffs around the rim
	Toon.land(rf, 118.0, 112.0, -6.0, 0.0, SAND)
	# Rim boulders & vibrant coral arches framing the underwater lagoon!
	var coral_cols := [CORAL_PINK, CORAL_PURP, TEAL, SUB_ORANGE, SUB_YELLOW]
	for k in 16:
		var a := k * TAU / 16.0
		var rr := 86.0 + (k % 3) * 8.0
		var pos := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		Toon.cyl(rf, 5.5 + (k % 3) * 2.0, 9.5 + (k % 2) * 3.0, 14.0 + (k % 4) * 5.0, Color("3c6e8c"), pos + Vector3(0, 5.0, 0), Vector3.ZERO, true, 8)
		var cc: Color = coral_cols[k % coral_cols.size()]
		Toon.ball(rf, 4.2, cc, pos + Vector3(0, 13.0 + (k % 3) * 3.0, 0), Vector3(1.2, 0.7, 1.2), false)
	# Scattered interior coral clusters, giant glowing clams & swaying kelp forests!
	for k in 14:
		var a := k * TAU / 14.0 + 0.25
		var rr := 30.0 + (k % 3) * 18.0
		var pos := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		if pos.distance_to(Vector3(0, 0, 8)) < 24.0 or pos.distance_to(Vector3(-8, 0, -56)) < 24.0:
			continue
		var cc: Color = coral_cols[k % coral_cols.size()]
		for b in 3:
			var bx := (b - 1) * 1.8
			var bh := 4.0 + (b % 2) * 3.2
			Toon.cyl(rf, 0.45, 0.85, bh, cc, pos + Vector3(bx, bh * 0.5, sin(b) * 1.2), Vector3(0, 0, (b - 1) * 14.0), false, 7)
			var tip := Toon.ball(rf, 0.75, cc.lightened(0.25), pos + Vector3(bx * 1.15, bh + 0.3, sin(b) * 1.2), Vector3.ONE, false)
			tip.material_override = Toon.mat(cc.lightened(0.2), false, 0.8)
		# Tall animated kelp ribbons!
		var kl := Node3D.new()
		kl.position = pos + Vector3(2.8, 0, -1.5)
		rf.add_child(kl)
		for s in 3:
			Toon.box(kl, Vector3(0.55, 5.5, 0.14), Color("2aa86b"), Vector3(sin(s) * 0.4, 2.8 + s * 5.0, 0), Vector3(0, s * 25.0, 0), false)
		kelp_stalks.append([kl, float(k) * 0.9])

	# Two Tilted Sunken Pirate Galleons resting dramatically on the seabed!
	_build_sunken_ship(rf, Vector3(-44.0, 0.0, 22.0), deg_to_rad(32.0))
	_build_sunken_ship(rf, Vector3(48.0, 0.0, -24.0), deg_to_rad(-125.0))

	# Friendly Glowing Manta-Ray Boost Highway (6 glowing cyan underwater speed rings + 3 gentle Manta Rays!)
	for k in 6:
		var a := k * TAU / 6.0
		var rp := reef_center + Vector3(cos(a) * 52.0, 14.0 + sin(k * 1.4) * 5.0, sin(a) * 52.0)
		var tang := Vector3(-sin(a), 0, cos(a))
		var ring := Toon.add_mesh(self, Toon.torus_mesh(5.2, 6.0), AQUA, rp, Vector3(90.0, rad_to_deg(atan2(tang.x, tang.z)), 0.0), false)
		ring.material_override = Toon.mat(AQUA, false, 1.8)
		boost_rings.append([rp, ring, 0.0])
	for m in 3:
		var mn := Node3D.new()
		add_child(mn)
		Toon.ball(mn, 2.2, Color("2e6ec8"), Vector3.ZERO, Vector3(1.0, 0.28, 1.5), false)
		Toon.cyl(mn, 0.04, 0.24, 5.5, Color("2e6ec8"), Vector3(0, 0, -4.5), Vector3(90, 0, 0), false, 6)
		var wl := Node3D.new()
		wl.position = Vector3(-1.8, 0, 0)
		mn.add_child(wl)
		Toon.ball(wl, 2.4, AQUA, Vector3(-2.4, 0, -0.3), Vector3(1.4, 0.12, 0.85), false)
		var wr := Node3D.new()
		wr.position = Vector3(1.8, 0, 0)
		mn.add_child(wr)
		Toon.ball(wr, 2.4, AQUA, Vector3(2.4, 0, -0.3), Vector3(1.4, 0.12, 0.85), false)
		manta_rays.append([mn, wl, wr, 46.0 + float(m) * 14.0, 18.0 + float(m) * 6.0, 0.22 + float(m) * 0.04, float(m) * 2.1])

	# 8 Absurd Sunken Salvage Treasures scattered across the reef & shipwrecks!
	for td in TREASURE_DEFS:
		var tid: String = td[0]
		var title: String = td[1]
		var wpos: Vector3 = reef_center + td[2]
		var already := Game.flag(tid)
		var tn := Node3D.new()
		tn.position = wpos
		add_child(tn)
		Toon.box(tn, Vector3(2.0, 1.4, 1.5), WOOD, Vector3(0, 0.7, 0))
		Toon.box(tn, Vector3(2.15, 0.32, 1.62), BRASS, Vector3(0, 1.15, 0), Vector3.ZERO, false)
		var beacon := Toon.cyl(tn, 0.22, 0.55, 16.0, SUB_YELLOW, Vector3(0, 9.0, 0), Vector3.ZERO, false, 8)
		var bm := Toon.mat(SUB_YELLOW, false, 1.8).duplicate() as StandardMaterial3D
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(1.0, 0.86, 0.30, 0.35)
		beacon.material_override = bm
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tn.visible = not already
		treasures.append({"id": tid, "title": title, "pos": wpos, "node": tn, "collected": already})


func _build_sunken_ship(parent: Node3D, at: Vector3, yaw_r: float) -> void:
	var sh := Node3D.new()
	sh.position = at
	sh.rotation = Vector3(0.08, yaw_r, 0.22)
	parent.add_child(sh)
	Toon.solid_box(sh, Vector3(7.5, 4.2, 20.0), DARKWOOD, Vector3(0, 2.0, 0))
	Toon.box(sh, Vector3(6.8, 3.0, 7.0), WOOD, Vector3(0, 4.8, -6.0))
	Toon.cyl(sh, 0.35, 0.45, 16.0, DARKWOOD, Vector3(0, 10.5, 1.5))
	Toon.box(sh, Vector3(9.0, 0.3, 0.3), WOOD, Vector3(0, 13.0, 1.5), Vector3(0, 0, 14), false)
	var lan := Toon.ball(sh, 0.65, AQUA, Vector3(0, 7.2, -9.2), Vector3.ONE, false)
	lan.material_override = Toon.mat(AQUA, false, 2.2)


func _build_atlantis_tiki_lounge() -> void:
	# Giant glowing translucent glass dome right in the heart of the Sunken Reef!
	var lg := Node3D.new()
	lg.name = "AtlantisTikiLounge"
	lg.position = lounge_pos
	add_child(lg)
	Toon.cyl(lg, 17.5, 18.5, 1.4, Color("d8ccb2"), Vector3(0, 0.2, 0), Vector3.ZERO, true, 20)
	Toon.cyl(lg, 17.8, 18.0, 0.9, BRASS, Vector3(0, 1.1, 0), Vector3.ZERO, false, 20)
	# Shimmering glass dome shell!
	var dome := Toon.ball(lg, 17.2, AQUA, Vector3(0, 1.2, 0), Vector3(1.0, 0.85, 1.0), false)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.albedo_color = Color(0.45, 0.92, 1.0, 0.24)
	dome.material_override = dm
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Neon-coral Tiki Bar + Palm Tree under glass + glowing tiki torches!
	Toon.box(lg, Vector3(9.0, 2.2, 3.0), WOOD, Vector3(0, 1.8, -3.0))
	Toon.box(lg, Vector3(10.0, 0.4, 4.2), Color("e8b93a"), Vector3(0, 5.2, -3.0), Vector3(-10, 0, 0), false)
	for sx in [-4.0, 4.0]:
		Toon.cyl(lg, 0.18, 0.2, 3.8, DARKWOOD, Vector3(sx, 3.2, -3.0), Vector3.ZERO, false, 8)
		var flame := Toon.ball(lg, 0.55, CORAL_PINK, Vector3(sx * 1.8, 4.0, 4.0), Vector3(0.8, 1.3, 0.8), false)
		flame.material_override = Toon.mat(CORAL_PINK, false, 2.2)
	Toon.palm(lg, Vector3(-8.5, 0.9, 3.5), 7.5, 12.0)
	# Professor Octavius (jolly purple octopus bartender with a golden monocle!)
	var oct := Node3D.new()
	oct.position = Vector3(0, 1.5, -1.2)
	lg.add_child(oct)
	Toon.ball(oct, 1.15, CORAL_PURP, Vector3(0, 1.8, 0), Vector3(1.0, 1.2, 1.0))
	for k in 6:
		var a := k * TAU / 6.0
		Toon.cyl(oct, 0.16, 0.30, 2.0, CORAL_PURP, Vector3(cos(a) * 1.1, 0.6, sin(a) * 1.1), Vector3(sin(a) * 35.0, 0, -cos(a) * 35.0), false, 6)
	Toon.ball(oct, 0.22, CREAM, Vector3(-0.38, 1.85, 0.95), Vector3.ONE, false)
	Toon.ball(oct, 0.22, CREAM, Vector3(0.38, 1.85, 0.95), Vector3.ONE, false)
	Toon.add_mesh(oct, Toon.torus_mesh(0.24, 0.32), BRASS, Vector3(0.38, 1.85, 1.08), Vector3(90, 0, 0), false)
	Toon.sign_label(lg, "ATLANTIS TIKI LOUNGE", Vector3(0, 15.8, 0), 50, AQUA)
	# Submarine Hail Beacon right outside the glass dome so sub pilots can chat with Octavius!
	var hail := Toon.add_mesh(lg, Toon.torus_mesh(3.2, 3.8), SUB_YELLOW, Vector3(0, 4.5, 21.0), Vector3(90, 0, 0), false)
	hail.material_override = Toon.mat(SUB_YELLOW, false, 1.6)
	Toon.sign_label(lg, "PROFESSOR OCTAVIUS (HAIL)", Vector3(0, 9.2, 21.0), 36, SUB_YELLOW)


func _build_kraken_boss() -> void:
	kraken_root = Node3D.new()
	kraken_root.name = "KingPinchAKraken"
	kraken_root.position = kraken_pos
	add_child(kraken_root)

	# Colossal cartoon purple Kraken dome + giant grumpy/goofy eyes + tiny golden pirate tricorn!
	Toon.ball(kraken_root, 7.2, Color("6b2ca8"), Vector3(0, 7.5, 0), Vector3(0.95, 1.25, 0.95))
	for sx in [-2.6, 2.6]:
		Toon.ball(kraken_root, 1.65, CREAM, Vector3(sx, 7.8, 5.8), Vector3.ONE, false)
		Toon.ball(kraken_root, 0.85, Color("16121f"), Vector3(sx, 7.8, 7.1), Vector3.ONE, false)
	# Tiny golden pirate tricorn perched comically on top of its giant head!
	Toon.cyl(kraken_root, 2.6, 4.2, 2.4, Color("20222e"), Vector3(0, 16.5, 0), Vector3.ZERO, true, 3)
	Toon.cyl(kraken_root, 2.8, 4.3, 0.4, BRASS, Vector3(0, 15.6, 0), Vector3.ZERO, false, 3)
	# Cool Victory Sunglasses (revealed once defeated & turned friendly!)
	kraken_shades = Node3D.new()
	kraken_shades.position = Vector3(0, 7.9, 7.2)
	for sx in [-2.6, 2.6]:
		Toon.box(kraken_shades, Vector3(3.2, 1.6, 0.3), Color("11131a"), Vector3(sx, 0, 0), Vector3.ZERO, false)
	Toon.box(kraken_shades, Vector3(2.4, 0.35, 0.3), BRASS, Vector3(0, 0.2, 0), Vector3.ZERO, false)
	kraken_shades.visible = kraken_defeated
	kraken_root.add_child(kraken_shades)

	# 6 waving tentacles + 5 glowing pink suction-cup weak points!
	kraken_arms.clear()
	kraken_spots.clear()
	for k in 6:
		var a := k * TAU / 6.0
		var arm := Node3D.new()
		arm.position = Vector3(cos(a) * 5.2, 3.0, sin(a) * 5.2)
		arm.rotation.y = -a
		kraken_root.add_child(arm)
		Toon.cyl(arm, 0.9, 1.8, 12.5, Color("863ec8"), Vector3(5.5, 3.8, 0), Vector3(0, 0, -52), true, 8)
		kraken_arms.append([arm, float(k) * 1.1])
		if k < 5:
			var spot := Toon.ball(arm, 1.85, CORAL_PINK, Vector3(9.5, 7.4, 0), Vector3.ONE, false)
			spot.material_override = Toon.mat(CORAL_PINK, false, 2.4)
			spot.visible = not kraken_defeated
			kraken_spots.append({"node": spot, "alive": not kraken_defeated})
	Toon.sign_label(kraken_root, "KING PINCH-A-KRAKEN", Vector3(0, 20.5, 0), 48, CORAL_PINK)


# =================================================================== HUD & audio/music

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 5
	_hud_layer.visible = false
	add_child(_hud_layer)
	# Subtle translucent aquamarine deep-sea atmosphere tint when submerged!
	_tint_rect = ColorRect.new()
	_tint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_rect.color = Color(0.04, 0.38, 0.52, 0.0)
	_hud_layer.add_child(_tint_rect)
	# Centered bottom submarine console pill (clear of compass & rubies!)
	_hud_panel = PanelContainer.new()
	_hud_panel.anchor_left = 0.5
	_hud_panel.anchor_right = 0.5
	_hud_panel.anchor_top = 1.0
	_hud_panel.anchor_bottom = 1.0
	_hud_panel.offset_left = -280
	_hud_panel.offset_right = 280
	_hud_panel.offset_top = -82
	_hud_panel.offset_bottom = -14
	_hud_panel.add_theme_stylebox_override("panel", UI.panel(Color("0b2838"), Color("6ef4ff"), 14))
	_hud_layer.add_child(_hud_panel)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_hud_panel.add_child(vb)
	_hud_stats = Label.new()
	_hud_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_stats.add_theme_font_size_override("font_size", 16)
	_hud_stats.add_theme_color_override("font_color", SUB_YELLOW)
	vb.add_child(_hud_stats)
	_hud_hints = Label.new()
	_hud_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_hints.add_theme_font_size_override("font_size", 12)
	_hud_hints.add_theme_color_override("font_color", Color("d2f4ff"))
	_hud_hints.text = "Steer: Move  |  Dive: Crouch  |  Rise: Jump  |  Boost: Sprint  |  Claw/Torpedo: Attack  |  Surface/Exit: Interact"
	vb.add_child(_hud_hints)


func _build_audio_and_music() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_wavs["sonar"] = _synth_sonar()
	_wavs["torpedo"] = _synth_bubble_pop()
	_wavs["ring"] = _synth_ring_chime()
	# Register chill steel-drum/marimba Atlantis Tiki Lounge underwater music!
	if Music and Music.has_method("register_theme"):
		Music.register_theme("sunken_lagoon", {
			"bpm": 106,
			"bpb": 4,
			"echo": 0.32,
			"chords": "Fmaj7 Em7 Dm7 Cmaj7 | Fmaj7 G6 Em7 Am7 | Dm7 G7 Cmaj7 Am7 | Dm7 G7 Cmaj7 Cmaj7",
			"parts": [
				{"inst": "xylo", "vol": 0.44, "pan": -0.25, "notes": "A5:0.5 C6:0.5 E6:1.0 D6:0.5 C6:0.5 B5:1.0 | G5:0.5 B5:0.5 D6:1.0 C6:0.5 B5:0.5 A5:1.0 | F5:0.5 A5:0.5 C6:1.0 B5:0.5 A5:0.5 G5:1.0 | E5:1.0 G5:1.0 C6:2.0 | A5:0.5 C6:0.5 E6:1.0 F6:0.5 E6:0.5 D6:1.0 | B5:0.5 D6:0.5 G6:1.0 E6:0.5 D6:0.5 C6:1.0 | G5:0.5 B5:0.5 D6:1.0 C6:0.5 B5:0.5 A5:1.0 | A5:2.0 E5:2.0 | F5:0.5 A5:0.5 D6:1.0 C6:0.5 A5:0.5 F5:1.0 | G5:0.5 B5:0.5 D6:1.0 F6:0.5 E6:0.5 D6:1.0 | E6:1.5 D6:0.5 C6:1.0 G5:1.0 | A5:1.5 G5:0.5 E5:2.0 | F5:0.5 A5:0.5 C6:1.0 B5:0.5 A5:0.5 G5:1.0 | G5:0.5 B5:0.5 D6:1.0 B5:0.5 G5:0.5 D5:1.0 | E5:1.0 G5:1.0 C6:2.0 | C6:2.0 -:2.0"},
				{"inst": "harp", "vol": 0.34, "pan": 0.40, "seq": "0:0.5 1 2 3 2 1 2 3", "low": 53},
				{"inst": "flute", "vol": 0.28, "pan": 0.25, "seq": "2:2 3:2", "low": 64, "bars": [[4, 16]]},
				{"inst": "bass", "vol": 0.44, "seq": "0:1.5 2:1.5 0:1", "low": 36},
				{"kit": "h.h.h.h.h.h.h.h.", "step": 0.5, "vol": 0.16, "pan": 0.4},
				{"kit": "k...w...k..w....", "step": 0.25, "vol": 0.26},
			],
		})


func _play_sfx(key: String, db: float = -4.0) -> void:
	if _sfx and _wavs.has(key):
		_sfx.stream = _wavs[key]
		_sfx.volume_db = db
		_sfx.pitch_scale = randf_range(0.96, 1.05)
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


func _synth_sonar() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.75)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var tt := float(i) / sr
		out[i] = sin(TAU * 1180.0 * tt) * exp(-tt * 5.2) * 0.65
	return _pcm_wav(out, sr)


func _synth_bubble_pop() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.26)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var tt := float(i) / sr
		var f := 220.0 + 720.0 * (tt / 0.26)
		ph += TAU * f / sr
		out[i] = sin(ph) * exp(-tt * 10.0) * 0.78
	return _pcm_wav(out, sr)


func _synth_ring_chime() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var tt := float(i) / sr
		out[i] = (sin(TAU * 784.0 * tt) * 0.45 + sin(TAU * 1174.0 * tt) * 0.35) * exp(-tt * 6.0)
	return _pcm_wav(out, sr)


# =================================================================== enter / drive / exit submarine

func enter_submarine() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or occupied:
		return
	if p.get("plane_ref") != null or p.get("zip_ref") != null or p.get("vehicle_ref") != null or p.in_boat:
		return
	occupied = true
	p.vehicle_ref = self
	p.velocity = Vector3.ZERO
	p.state = "normal"
	_hud_layer.visible = true
	_play_sfx("sonar", -2.0)
	Story.start_quest("sunken_lagoon")
	Game.hud.toast("All aboard the USS Goober! Hold Crouch to dive into the Sunken Reef!", 3.6)


func exit_submarine(p: CharacterBody3D) -> void:
	occupied = false
	p.vehicle_ref = null
	p.state = "normal"
	p.velocity = Vector3.ZERO
	_hud_layer.visible = false
	_tint_rect.color.a = 0.0
	if Music and Music.force_track == "sunken_lagoon":
		Music.force_track = ""
	# Return USS Goober gently to Windmere's Submarine Pier and step Wren safely onto the pier!
	sub_node.position = sub_home
	cam_heading = -PI * 0.5
	sub_node.rotation = Vector3(0, cam_heading, 0)
	p.global_position = dock_pos + Vector3(0.0, 0.9, 0.0)
	p.last_safe = p.global_position
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h is Node3D:
			(h as Node3D).global_position = dock_pos + Vector3(randf_range(-2.0, 2.0), 0.9, randf_range(-1.5, 1.5))
	Game.hud.toast("Surfaced safely back at Windmere's Submarine Pier!", 2.5)


func drive_player(p: CharacterBody3D, delta: float) -> void:
	var can: bool = Game.can_act() and (Game.hud == null or not (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active))
	if can and Game.pressed("interact"):
		# Check if hailing Professor Octavius right outside the Atlantis Tiki Lounge!
		if sub_node.global_position.distance_to(lounge_pos + Vector3(0, 4.5, 21.0)) < 18.0:
			_talk_octavius()
			return
		exit_submarine(p)
		return

	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can else Vector2.ZERO
	var rising: bool = can and Input.is_action_pressed("jump")
	var diving: bool = can and (Input.is_action_pressed("crouch") or Input.is_action_pressed("aim"))
	var boosting: bool = can and Input.is_action_pressed("sprint")
	var firing: bool = can and (Input.is_action_pressed("attack") or Input.is_action_pressed("fire"))

	# Smooth submarine 3D steering
	cam_heading -= mv.x * 1.95 * delta
	boost_t = maxf(0.0, boost_t - delta)
	var max_spd := 36.0 if (boosting or boost_t > 0.0) else 22.0
	var want_fwd := -mv.y * max_spd
	var want_y := (16.0 if rising else (-16.0 if diving else 0.0))
	var fwd := Vector3(sin(cam_heading), 0.0, cos(cam_heading))
	var want_v := fwd * want_fwd + Vector3(0, want_y, 0)
	sub_vel = sub_vel.lerp(want_v, clampf(delta * 4.5, 0.0, 1.0))
	sub_node.position += sub_vel * delta
	# Keep cleanly inside the Sunken Reef & Western Harbor bounds (y between seabed +2.5 m and ocean surface +0.3 m)
	var wy := Ocean.height_at(sub_node.position.x, sub_node.position.z)
	sub_node.position.y = clampf(sub_node.position.y, REEF_Y + 2.4, wy + 0.35)
	var off_xz := Vector2(sub_node.position.x - reef_center.x, sub_node.position.z - reef_center.z)
	if sub_node.position.y < -4.0 and off_xz.length() > 106.0:
		off_xz = off_xz.normalized() * 106.0
		sub_node.position.x = reef_center.x + off_xz.x
		sub_node.position.z = reef_center.z + off_xz.y
	# Gentle cartoon pitch & bank!
	sub_node.rotation.y = cam_heading
	sub_node.rotation.x = lerpf(sub_node.rotation.x, clampf(-sub_vel.y * 0.022, -0.35, 0.35), clampf(delta * 5.0, 0.0, 1.0))
	sub_node.rotation.z = lerpf(sub_node.rotation.z, clampf(mv.x * 0.25, -0.3, 0.3), clampf(delta * 5.0, 0.0, 1.0))
	sub_prop.rotation.z += delta * (12.0 + sub_vel.length() * 1.4)

	cam_speed = sub_vel.length()
	cam_fov = lerpf(cam_fov, 82.0 if (boosting or boost_t > 0.0) else 74.0, clampf(delta * 5.0, 0.0, 1.0))
	# Seat Wren inside the glowing glass nose dome!
	p.global_position = sub_node.to_global(Vector3(0, 0.45, 2.55))
	p.model.rotation.y = cam_heading
	# Seat co-op friends on the yellow hull & cupola!
	var helpers := get_tree().get_nodes_in_group("coop_helper")
	for idx in helpers.size():
		var h = helpers[idx]
		if is_instance_valid(h) and h is Node3D:
			var side := -1.0 if idx % 2 == 0 else 1.0
			(h as Node3D).global_position = sub_node.to_global(Vector3(side * 1.35, 2.0, -0.6 - float(idx / 2) * 1.1))

	# Salvage Claw & Bubble Torpedo fire!
	fire_cd = maxf(0.0, fire_cd - delta)
	claw_ext = move_toward(claw_ext, 0.0, delta * 3.8)
	if firing and fire_cd <= 0.0:
		_fire_claw_and_torpedo()
	sub_claw.position.z = 2.6 + claw_ext * 3.2

	# Check Manta Boost Rings!
	for br in boost_rings:
		br[2] = maxf(0.0, float(br[2]) - delta)
		if float(br[2]) <= 0.0 and sub_node.global_position.distance_to(br[0]) < 6.8:
			br[2] = 2.5
			boost_t = 2.2
			sub_vel += fwd * 26.0
			_play_sfx("ring", -2.0)
			Fx.sparks(br[0], AQUA, 14)

	# Check Salvage Treasures (auto-grab with claw or swim close!)
	var got_n := 0
	for tr in treasures:
		if bool(tr["collected"]):
			got_n += 1
			continue
		var grab_r := 11.5 if claw_ext > 0.25 else 5.2
		if sub_node.global_position.distance_to(tr["pos"]) < grab_r:
			tr["collected"] = true
			(tr["node"] as Node3D).visible = false
			Game.set_flag(str(tr["id"]))
			Game.glass += 15
			Game.stats_changed.emit()
			got_n += 1
			_play_sfx("ring", -1.5)
			Fx.sparks(tr["pos"], SUB_YELLOW, 14)
			Game.hud.toast("SALVAGED: %s! (+15 {cur}, %d/8)" % [str(tr["title"]), got_n], 3.0)

	# Deep-sea turquoise tint + chill Atlantis Lounge music when submerged!
	var depth := maxf(0.0, -sub_node.position.y)
	_tint_rect.color = Color(0.03, 0.42, 0.56, clampf((depth - 2.0) / 14.0, 0.0, 0.22))
	if Music:
		if depth > 4.0 and Music.force_track == "" and Music.is_ready("sunken_lagoon"):
			Music.force_track = "sunken_lagoon"
		elif depth <= 3.0 and Music.force_track == "sunken_lagoon":
			Music.force_track = ""
	# Rising bubble trail & occasional sonar ping
	bubble_cd -= delta
	if bubble_cd <= 0.0 and depth > 1.5:
		bubble_cd = 0.14
		Fx.dust(sub_node.to_global(Vector3(0, 1.4, -4.6)), 2, AQUA, 0.35)
	sonar_cd -= delta
	if sonar_cd <= 0.0 and depth > 8.0:
		sonar_cd = 6.5
		_play_sfx("sonar", -12.0)

	var k_txt := "Kraken: FRIENDLY!" if kraken_defeated else ("Kraken Spots: %d/5" % kraken_hp)
	var hail_hint := "  [Press Interact to hail Octavius!]" if sub_node.global_position.distance_to(lounge_pos + Vector3(0, 4.5, 21.0)) < 18.0 else ""
	_hud_stats.text = "USS GOOBER  |  DEPTH: %d m  |  SALVAGE: %d/8  |  %s%s" % [int(depth), got_n, k_txt, hail_hint]


func _fire_claw_and_torpedo() -> void:
	fire_cd = 0.28
	claw_ext = 1.0
	_play_sfx("torpedo", -3.0)
	var b := Toon.ball(self, 0.58, AQUA, sub_node.to_global(Vector3(0, 0.4, 4.4)), Vector3.ONE, false)
	b.material_override = Toon.mat(AQUA, false, 2.2)
	var fwd := sub_node.global_transform.basis.z
	torpedoes.append({"node": b, "pos": b.position, "vel": fwd * 58.0, "life": 2.2})


func _talk_octavius() -> void:
	var got := 0
	for tr in treasures:
		if bool(tr["collected"]):
			got += 1
	if kraken_defeated:
		await Game.say([
			["Professor Octavius", "Splendid diving, Captain! King Pinch-a-Kraken hasn't thrown a single ink-pie since you popped his bubbles — he's juggling pineapples now!"],
			["Professor Octavius", "You've salvaged %d/8 absurd sunken treasures so far. Pull up to the Atlantis Tiki Lounge anytime!" % got],
		])
	else:
		await Game.say([
			["Professor Octavius", "Welcome to the Atlantis Tiki Lounge! Mind the kelp — King Pinch-a-Kraken is throwing a tantrum just north of our glass dome!"],
			["Professor Octavius", "Blast his 5 glowing pink suction-cup weak points with your Submarine's Bubble Torpedoes ({attack}), and scoop up all 8 sunken treasures with your Salvage Claw!"],
		])


# =================================================================== process (reef life, torpedoes & Kraken)

func _process(delta: float) -> void:
	t += delta
	# Gentle idle bob of USS Goober at dock
	if not occupied and is_instance_valid(sub_node):
		sub_node.position.y = Ocean.height_at(sub_node.position.x, sub_node.position.z) + 0.25 + sin(t * 2.1) * 0.14
		sub_node.rotation.z = sin(t * 1.4) * 0.04
	# Animate reef life only while diving or near reef
	var p = Game.player
	var near_reef := occupied or (p != null and is_instance_valid(p) and (p as Node3D).global_position.y < -4.0)
	if near_reef:
		for kl in kelp_stalks:
			(kl[0] as Node3D).rotation.z = sin(t * 1.6 + float(kl[1])) * 0.16
		for mr in manta_rays:
			var mn: Node3D = mr[0]
			var wl: Node3D = mr[1]
			var wr: Node3D = mr[2]
			var a := t * float(mr[5]) + float(mr[6])
			mn.position = reef_center + Vector3(cos(a) * float(mr[3]), float(mr[4]) + sin(t * 1.1 + float(mr[6])) * 3.0, sin(a) * float(mr[3]))
			mn.rotation.y = atan2(-sin(a), cos(a))
			wl.rotation.z = sin(t * 2.8 + float(mr[6])) * 0.35
			wr.rotation.z = -sin(t * 2.8 + float(mr[6])) * 0.35
		for ka in kraken_arms:
			var ph: float = float(ka[1])
			var spd := 4.5 if kraken_defeated else 2.2
			(ka[0] as Node3D).rotation.z = sin(t * spd + ph) * 0.26
		if kraken_defeated:
			kraken_root.rotation.y += delta * 1.2
		else:
			# Comical slow ink-puff toss when player sub is close!
			if occupied and sub_node.global_position.distance_to(kraken_pos) < 58.0:
				kraken_atk_cd -= delta
				if kraken_atk_cd <= 0.0:
					kraken_atk_cd = 2.6
					var dir := (sub_node.global_position - (kraken_pos + Vector3(0, 8.0, 0))).normalized()
					var ink := Toon.ball(self, 1.5, Color("201530"), kraken_pos + Vector3(0, 8.0, 0), Vector3.ONE, false)
					ink_puffs.append({"node": ink, "pos": ink.position, "vel": dir * 22.0, "life": 3.5})

	# Tick Bubble Torpedoes -> hit King Pinch-a-Kraken's 5 glowing suction-cup spots!
	for i in range(torpedoes.size() - 1, -1, -1):
		var b: Dictionary = torpedoes[i]
		b["life"] = float(b["life"]) - delta
		var np: Vector3 = b["pos"] + b["vel"] * delta
		b["pos"] = np
		var bn: Node3D = b["node"]
		bn.position = np
		var hit := false
		if not kraken_defeated:
			for sp in kraken_spots:
				if bool(sp["alive"]):
					var sn: Node3D = sp["node"]
					if np.distance_to(sn.global_position) < 4.6:
						sp["alive"] = false
						sn.visible = false
						kraken_hp -= 1
						hit = true
						Fx.sparks(sn.global_position, CORAL_PINK, 16)
						_play_sfx("ring", -1.0)
						if kraken_hp <= 0:
							_defeat_kraken()
						else:
							Game.hud.toast("POP!! King Pinch-a-Kraken suction cup down! (%d left!)" % kraken_hp, 2.2)
						break
		if hit or float(b["life"]) <= 0.0:
			bn.queue_free()
			torpedoes.remove_at(i)

	# Tick slow goofy Kraken ink puffs (gentle cartoon knockback, zero damage!)
	for i in range(ink_puffs.size() - 1, -1, -1):
		var ip: Dictionary = ink_puffs[i]
		ip["life"] = float(ip["life"]) - delta
		var np: Vector3 = ip["pos"] + ip["vel"] * delta
		ip["pos"] = np
		var inod: Node3D = ip["node"]
		inod.position = np
		var hit := false
		if occupied and np.distance_to(sub_node.global_position) < 3.4:
			hit = true
			sub_vel += (ip["vel"] as Vector3).normalized() * 14.0
			Fx.dust(np, 8, Color("3b2454"), 0.8)
			Game.hud.toast("SPLORCH! Ink puff nudged the USS Goober!", 1.8)
		if hit or float(ip["life"]) <= 0.0:
			inod.queue_free()
			ink_puffs.remove_at(i)


func _defeat_kraken() -> void:
	kraken_defeated = true
	kraken_shades.visible = true
	Story.start_quest("sunken_lagoon")
	Story.finish_quest("sunken_lagoon")
	Game.glass += 90
	Game.stats_changed.emit()
	Music.stinger("victory")
	Fx.sparks(kraken_pos + Vector3(0, 9.0, 0), SUB_YELLOW, 24)
	Fx.sparks(kraken_pos + Vector3(0, 11.0, 0), AQUA, 20)
	Game.hud.toast("VICTORY!! King Pinch-a-Kraken puts on shades & turns friendly! (+90 {cur})", 4.5)
	Game.request_save()


class SubInteract extends Node3D:
	var prompt_text := "Board Yellow Submarine!"
	var interact_radius := 6.0
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Dive")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()
