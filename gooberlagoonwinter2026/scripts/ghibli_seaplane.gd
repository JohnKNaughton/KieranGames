extends Node3D
## MACKEREL EXPRESS — Studio Ghibli-inspired Crimson Flying Boat (Seaplane)!
## Anchored off Gullhaven's SW cove with Chef Toro (cute orange tabby steward)
## who fishes off the wing and feeds both you and herself fresh sushi!
## Features:
##   - Single-draw-call GfxMesh baked Savoia-style flying boat + animated prop/wings/Toro
##   - Graceful ocean takeoff & splashdown water landings riding Ocean.wave_y()
##   - Elastic BOING! collision bounces off cliffs, islands, and towers (never gets stuck!)
##   - Starboard 6-tube Hellfire Missile Pod firing curving barrages with massive
##     multi-stage colorful Studio Ghibli painterly explosions!

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Glider = preload("res://scripts/glider.gd")
const UI = preload("res://scripts/ui_kit.gd")

const CRIMSON := Color("de332c")
const CRIMSON_DK := Color("a8201b")
const IVORY := Color("faf2df")
const BRASS := Color("e6b84c")
const WOOD := Color("9a6234")
const DARKWOOD := Color("59351a")
const LEATHER := Color("6e3c1f")
const EMERALD := Color("2ca56f")
const GUNMETAL := Color("343c4d")
const ORANGE_CAT := Color("f08b32")
const ORANGE_DK := Color("c46016")
const CREAM_CAT := Color("fff1d8")
const SUSHI_SALMON := Color("ff785a")
const SUSHI_NORI := Color("1f3328")

# Ghibli painterly explosion palette (coral, tangerine, magenta, turquoise, butter, lilac)
const GHIBLI_COLS := [
	Color("ff4e42"), Color("ff942e"), Color("ffd94a"),
	Color("ff6bb5"), Color("46e6d4"), Color("fff7dc"), Color("d79eff"),
]

const WATER_MAX_SPD := 26.0
const TAKEOFF_SPD := 15.5
const AIR_CRUISE_SPD := 40.0
const AIR_BOOST_SPD := 66.0
const AIR_MIN_SPD := 16.0
const MAX_ALT := 330.0
const MISSILE_CD := 0.16
const MAX_MISSILES := 18
const MAX_BOOMS := 8

# Camera contract read by camera_rig.gd ("vehicle" mode)
var cam_heading := 0.0
var cam_speed := 0.0
var cam_len := 13.5
var cam_fov := 76.0
var cam_pitch := -0.18

var home_pos := Vector3.ZERO
var home_yaw := deg_to_rad(-128.0)

# Flight / water state
var plane_node: Node3D
var craft_root: Node3D
var prop_node: Node3D
var prop_disc: MeshInstance3D
var rudder_node: Node3D
var elev_node: Node3D
var pod_node: Node3D
var wake_root: Node3D
var seat_node: Node3D

# Chef Toro (cute orange cat steward!)
var toro_root: Node3D
var toro_head: Node3D
var toro_tail: Node3D
var toro_arm_r: Node3D
var toro_rod: Node3D
var toro_line: MeshInstance3D
var toro_bobber: MeshInstance3D
var toro_fish: Node3D
var toro_sushi: Node3D
var toro_scarf: Node3D

var occupied := false
var airborne := false
var autopilot_home := false
var vel := Vector3.ZERO
var speed := 0.0
var heading := 0.0
var pitch_ang := 0.0
var bank_ang := 0.0
var boost_amt := 0.0
var roll_t := 0.0
var roll_dir := 1.0
var bounce_squash := 0.0
var bounce_cd := 0.0
var prop_ang := 0.0
var t := 0.0

# Toro fishing & sushi loop
var toro_state := "idle"       # "idle" | "cast" | "reel" | "sushi" | "cockpit"
var toro_t := 0.0
var toro_sushi_cd := 0.0
var sushi_eaten := 0
var pod_recoil := 0.0
var fire_cd := 0.0
var salvo_idx := 0
var missiles_fired := 0

# Pooled/capped active projectiles & Ghibli explosion blooms
var missiles: Array = []       # [{node, pos, vel, life, target, swirl_phase, swirl_rad}]
var booms: Array = []          # [{root, parts, rings, t, dur}]
var fx_root: Node3D

# HUD & Audio
var _hud: CanvasLayer
var _hud_top: Label
var _hud_sub: Label
var _hud_hints: Label
var _hud_reticle: Control
var _eng_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _wavs: Dictionary = {}


class SeaplaneInteract extends Node3D:
	var prompt_text := "Fly Mackerel Express"
	var interact_radius := 7.4
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Fly")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()


## Build Toro's SW Seaplane Cove mini-pier + anchored Mackerel Express off Gullhaven!
static func build_gullhaven_cove(home: Node3D) -> Node3D:
	var mgr: Node3D = load("res://scripts/ghibli_seaplane.gd").new()
	mgr.name = "GhibliSeaplaneMgr"
	# Clear SW sandy cove off Gullhaven (sand radius ~64, pier runs from (-52, 40) to (-67, 50))
	var yaw := deg_to_rad(-128.0)
	var pier := Node3D.new()
	pier.name = "SeaplaneCovePier"
	pier.position = Vector3(-54.0, 1.05, 42.0)
	pier.rotation.y = yaw
	home.add_child(pier)

	# Baked rustic Ghibli timber pier + red mooring buoy + sushi lantern arch
	var b := GM.begin()
	GM.add(b, Toon.box_mesh(Vector3(4.2, 0.36, 17.5)), GM.xf(Vector3(0, 0.0, 7.5)), WOOD)
	for k in 5:
		var pz := 0.5 + float(k) * 3.8
		for sx in [-1.8, 1.8]:
			GM.add(b, Toon.cyl_mesh(0.20, 0.24, 4.6, 8), GM.xf(Vector3(sx, -1.6, pz)), DARKWOOD)
			if k == 0 or k == 4:
				GM.add(b, Toon.cyl_mesh(0.24, 0.26, 1.35, 8), GM.xf(Vector3(sx, 0.72, pz)), DARKWOOD)
				GM.add(b, Toon.sphere_mesh(0.22, -1.0, 8, 5), GM.xf(Vector3(sx, 1.46, pz)), BRASS)
	# Warm striped seaside awning booth at pier head
	GM.add(b, Toon.box_mesh(Vector3(3.6, 0.2, 2.4)), GM.xf(Vector3(-3.8, 2.9, 1.8), Vector3(0, 0, -10)), CRIMSON)
	GM.add(b, Toon.box_mesh(Vector3(3.7, 0.14, 0.9)), GM.xf(Vector3(-3.8, 3.02, 1.8), Vector3(0, 0, -10)), IVORY)
	for sx in [-5.3, -2.3]:
		for sz in [0.8, 2.8]:
			GM.add(b, Toon.cyl_mesh(0.11, 0.13, 3.2, 6), GM.xf(Vector3(sx, 1.4, sz)), DARKWOOD)
	# Little wooden sushi cooler box on pier
	GM.add(b, Toon.box_mesh(Vector3(1.4, 0.85, 0.9)), GM.xf(Vector3(-3.8, 0.45, 1.8)), Color("4ea8b8"))
	GM.add(b, Toon.box_mesh(Vector3(1.5, 0.16, 0.98)), GM.xf(Vector3(-3.8, 0.92, 1.8)), IVORY)
	var pmi := MeshInstance3D.new()
	pmi.mesh = GM.commit(b)
	pmi.material_override = GM.vmat(true)
	pier.add_child(pmi)

	# Solid walk deck collider so Wren walks straight out onto the pier & hops in!
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.4, 0.5, 18.0)
	cs.shape = sh
	cs.position = Vector3(0, -0.05, 7.5)
	sb.add_child(cs)
	pier.add_child(sb)

	# Glowing harbor lantern + sign label
	var lg := Toon.ball(pier, 0.24, Color("ffe58a"), Vector3(1.8, 1.75, 15.7), Vector3.ONE, false)
	lg.material_override = Toon.mat(Color("ffe58a"), false, 2.2)
	Toon.sign_label(pier, "TORO'S SEAPLANE COVE", Vector3(0.0, 3.8, 1.8), 38, Color("ffd23f"))
	PropsScript.signpost(pier, Vector3(2.4, 0.22, 1.2), "Seaplane Sign", [
		"MACKEREL EXPRESS — GHIBLI SEAPLANE & SUSHI AIRLINE!",
		"Run out on the pier and press {interact} to board! Skim across the ocean to take off smoothly into 3D flight, and glide back down onto the waves for a graceful water landing!",
		"Hold {attack} / {fire} to unleash curving HELLFIRE MISSILE barrages with massive colorful Ghibli explosions! Hull bounces safely off cliffs & islands!",
		"Press {item} (or wait on the water) so Chef Toro catches fish off the wing and serves fresh sushi to both of you (+2 Health Gems)!",
	], 180)

	# Compute world mooring spot right in front of the pier in open SW sea
	mgr.home_pos = home.to_global(pier.position + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, 21.5))
	mgr.home_yaw = yaw
	var host: Node = Game.main if Game.main != null else home
	host.add_child.call_deferred(mgr)
	return mgr


func _ready() -> void:
	set_meta("no_cull", true)
	add_to_group("chart_marker")
	add_to_group("ghibli_seaplane")
	fx_root = Node3D.new()
	fx_root.name = "SeaplaneFX"
	add_child(fx_root)
	_build_seaplane()
	_build_hud()
	_build_audio()
	heading = home_yaw
	cam_heading = heading
	plane_node.global_position = Vector3(home_pos.x, Ocean.height_at(home_pos.x, home_pos.z) + 0.15, home_pos.z)
	plane_node.rotation = Vector3(0, heading, 0)


func _exit_tree() -> void:
	if _hud and is_instance_valid(_hud):
		_hud.queue_free()


func chart_markers() -> Array:
	var p := plane_node.global_position if plane_node != null and is_instance_valid(plane_node) else home_pos
	return [{"pos": p, "label": "Mackerel Express Seaplane (Toro!)", "color": CRIMSON}]


# =================================================================== Optimized Ghibli Seaplane Model

func _build_seaplane() -> void:
	plane_node = Node3D.new()
	plane_node.name = "MackerelExpress"
	add_child(plane_node)

	craft_root = Node3D.new()
	plane_node.add_child(craft_root)

	# --- 1) STATIC AIRFRAME BAKED INTO ONE GFXMESH (1 DRAW CALL!) ---
	var b := GM.begin()
	# Sculpted Porco Rosso flying-boat hull (facing +Z)
	# Lower ivory hydro-boat keel + pointed bow + hydroplane step
	GM.add(b, Toon.box_mesh(Vector3(1.75, 0.72, 4.8)), GM.xf(Vector3(0, 0.36, 0.2)), IVORY)
	GM.add(b, Toon.cyl_mesh(0.28, 0.92, 2.35, 10), GM.xf(Vector3(0, 0.42, 3.45), Vector3(84, 0, 0), Vector3(1.0, 1.0, 0.68)), IVORY)
	GM.add(b, Toon.cyl_mesh(0.18, 0.78, 3.2, 10), GM.xf(Vector3(0, 0.62, -3.45), Vector3(-94, 0, 0), Vector3(0.95, 1.0, 0.72)), IVORY)
	# Crimson lacquered upper hull & bow deck
	GM.add(b, Toon.box_mesh(Vector3(1.82, 0.62, 4.9)), GM.xf(Vector3(0, 0.94, 0.15)), CRIMSON)
	GM.add(b, Toon.cyl_mesh(0.18, 0.88, 2.3, 10), GM.xf(Vector3(0, 0.88, 3.42), Vector3(92, 0, 0), Vector3(0.98, 1.0, 0.56)), CRIMSON)
	GM.add(b, Toon.cyl_mesh(0.12, 0.72, 3.3, 10), GM.xf(Vector3(0, 1.02, -3.55), Vector3(-86, 0, 0), Vector3(0.88, 1.0, 0.62)), CRIMSON)
	# Gleaming brass waterline pinstripe + nose bumper + side portholes
	GM.add(b, Toon.box_mesh(Vector3(1.88, 0.12, 5.1)), GM.xf(Vector3(0, 0.66, 0.2)), BRASS)
	GM.add(b, Toon.sphere_mesh(0.26, -1.0, 8, 6), GM.xf(Vector3(0, 0.72, 4.60)), BRASS)
	for sx in [-0.92, 0.92]:
		for pz in [1.4, 2.35]:
			GM.add(b, Toon.cyl_mesh(0.21, 0.21, 0.08, 10), GM.xf(Vector3(sx, 0.94, pz), Vector3(0, 0, 90)), BRASS)
			GM.add(b, Toon.cyl_mesh(0.14, 0.14, 0.10, 10), GM.xf(Vector3(sx, 0.94, pz), Vector3(0, 0, 90)), Color("7ad8f5"))
	# Open Ghibli cockpit coaming rim & leather seats
	GM.add(b, Toon.box_mesh(Vector3(1.36, 0.24, 1.85)), GM.xf(Vector3(0, 1.28, -0.05)), LEATHER)
	GM.add(b, Toon.box_mesh(Vector3(1.06, 0.22, 1.55)), GM.xf(Vector3(0, 1.32, -0.05)), Color("362216"))
	# Curved windshield brass frames
	GM.add(b, Toon.box_mesh(Vector3(1.26, 0.08, 0.08)), GM.xf(Vector3(0, 1.72, 0.72)), BRASS)
	for sx in [-0.60, 0.60]:
		GM.add(b, Toon.box_mesh(Vector3(0.08, 0.48, 0.08)), GM.xf(Vector3(sx, 1.52, 0.80), Vector3(-22, 0, 0)), BRASS)

	# High-mounted Savoia gull parasol wing (sweeping 10.6 m wingspan!)
	GM.add(b, Toon.box_mesh(Vector3(10.4, 0.22, 2.05)), GM.xf(Vector3(0, 2.48, 0.75)), CRIMSON)
	# Rounded crimson wingtips + ivory-emerald-crimson Ghibli roundels
	for sx in [-1.0, 1.0]:
		GM.add(b, Toon.cyl_mesh(0.98, 0.98, 0.22, 12), GM.xf(Vector3(sx * 5.2, 2.48, 0.75)), CRIMSON)
		GM.add(b, Toon.box_mesh(Vector3(1.35, 0.25, 2.08)), GM.xf(Vector3(sx * 3.6, 2.48, 0.75)), IVORY)
		GM.add(b, Toon.cyl_mesh(0.62, 0.62, 0.26, 12), GM.xf(Vector3(sx * 3.6, 2.49, 0.75)), EMERALD)
		GM.add(b, Toon.cyl_mesh(0.36, 0.36, 0.28, 12), GM.xf(Vector3(sx * 3.6, 2.49, 0.75)), IVORY)
		GM.add(b, Toon.cyl_mesh(0.18, 0.18, 0.30, 12), GM.xf(Vector3(sx * 3.6, 2.49, 0.75)), CRIMSON)
		# Brass cabane V-struts connecting hull to wing
		GM.add(b, Toon.cyl_mesh(0.06, 0.06, 1.45, 6), GM.xf(Vector3(sx * 0.78, 1.82, 1.25), Vector3(0, 0, sx * -14)), BRASS)
		GM.add(b, Toon.cyl_mesh(0.06, 0.06, 1.45, 6), GM.xf(Vector3(sx * 0.78, 1.82, 0.25), Vector3(0, 0, sx * -14)), BRASS)
		# Outer diagonal wing struts down to sleek wingtip water pontoons!
		GM.add(b, Toon.cyl_mesh(0.055, 0.055, 2.05, 6), GM.xf(Vector3(sx * 3.55, 1.48, 0.95), Vector3(0, 0, sx * 8)), DARKWOOD)
		GM.add(b, Toon.cyl_mesh(0.055, 0.055, 2.05, 6), GM.xf(Vector3(sx * 3.55, 1.48, 0.45), Vector3(0, 0, sx * 8)), DARKWOOD)
		# Streamlined ivory & crimson hydro-pontoons (floats)
		GM.add(b, Toon.box_mesh(Vector3(0.56, 0.42, 2.35)), GM.xf(Vector3(sx * 3.68, 0.34, 0.72)), IVORY)
		GM.add(b, Toon.box_mesh(Vector3(0.58, 0.18, 2.38)), GM.xf(Vector3(sx * 3.68, 0.56, 0.72)), CRIMSON)
		GM.add(b, Toon.cyl_mesh(0.06, 0.30, 0.85, 8), GM.xf(Vector3(sx * 3.68, 0.42, 2.25), Vector3(90, 0, 0)), CRIMSON)

	# Iconic dorsal engine nacelle mounted proudly ABOVE the parasol wing!
	GM.add(b, Toon.cyl_mesh(0.46, 0.52, 2.35, 12), GM.xf(Vector3(0, 3.26, 0.95), Vector3(90, 0, 0)), CRIMSON_DK)
	GM.add(b, Toon.cyl_mesh(0.50, 0.50, 0.28, 12), GM.xf(Vector3(0, 3.26, 2.15), Vector3(90, 0, 0)), BRASS)
	GM.add(b, Toon.box_mesh(Vector3(0.32, 0.76, 1.55)), GM.xf(Vector3(0, 2.86, 0.85)), CRIMSON_DK)
	for sx in [-0.52, 0.52]:
		GM.add(b, Toon.cyl_mesh(0.07, 0.07, 1.25, 6), GM.xf(Vector3(sx, 3.30, 0.72), Vector3(90, 0, 0)), GUNMETAL)

	# Swept tail fin + Ghibli tricolor horizontal stabilizer
	GM.add(b, Toon.box_mesh(Vector3(0.18, 2.15, 1.45)), GM.xf(Vector3(0, 2.02, -4.55), Vector3(-16, 0, 0)), CRIMSON)
	GM.add(b, Toon.box_mesh(Vector3(0.20, 0.55, 1.15)), GM.xf(Vector3(0, 2.68, -4.65), Vector3(-16, 0, 0)), EMERALD)
	GM.add(b, Toon.box_mesh(Vector3(0.20, 0.52, 1.25)), GM.xf(Vector3(0, 2.16, -4.55), Vector3(-16, 0, 0)), IVORY)
	GM.add(b, Toon.box_mesh(Vector3(3.75, 0.16, 1.05)), GM.xf(Vector3(0, 1.92, -4.45)), CRIMSON)

	var hull_mi := MeshInstance3D.new()
	hull_mi.name = "HullBaked"
	hull_mi.mesh = GM.commit(b)
	hull_mi.material_override = GM.vmat(true)
	craft_root.add_child(hull_mi)

	# Translucent sky-tinted windscreen glass
	var glass := Toon.box(craft_root, Vector3(1.16, 0.44, 0.05), Color("b8f0ff"), Vector3(0, 1.50, 0.80), Vector3(-22, 0, 0), false)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.70, 0.94, 1.0, 0.42)
	glass.material_override = gm

	# --- 2) ANIMATED PROPELLER & MOTION BLUR DISC ---
	prop_node = Node3D.new()
	prop_node.position = Vector3(0, 3.26, 2.34)
	craft_root.add_child(prop_node)
	Toon.cyl(prop_node, 0.06, 0.22, 0.42, BRASS, Vector3(0, 0, 0.12), Vector3(90, 0, 0), false, 8)
	Toon.box(prop_node, Vector3(2.35, 0.20, 0.05), WOOD, Vector3(0, 0, 0.04), Vector3(0, 0, 0), false)
	Toon.box(prop_node, Vector3(0.20, 2.35, 0.05), WOOD, Vector3(0, 0, 0.04), Vector3(0, 0, 0), false)
	prop_disc = Toon.cyl(prop_node, 1.18, 1.18, 0.03, IVORY, Vector3(0, 0, 0.04), Vector3(90, 0, 0), false, 16)
	var pdm := StandardMaterial3D.new()
	pdm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pdm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pdm.albedo_color = Color(1.0, 0.97, 0.88, 0.22)
	prop_disc.material_override = pdm
	prop_disc.visible = false

	# Animated rudder & elevator flaps
	rudder_node = Node3D.new()
	rudder_node.position = Vector3(0, 2.05, -5.25)
	craft_root.add_child(rudder_node)
	Toon.box(rudder_node, Vector3(0.14, 1.85, 0.55), CRIMSON, Vector3(0, 0, -0.28), Vector3.ZERO, false)

	elev_node = Node3D.new()
	elev_node.position = Vector3(0, 1.92, -4.98)
	craft_root.add_child(elev_node)
	Toon.box(elev_node, Vector3(3.4, 0.12, 0.36), IVORY, Vector3(0, 0, -0.18), Vector3.ZERO, false)

	# --- 3) STARBOARD 6-TUBE HELLFIRE MISSILE POD ---
	pod_node = Node3D.new()
	pod_node.position = Vector3(-2.35, 1.85, 1.05)   # starboard (right when facing +Z!)
	craft_root.add_child(pod_node)
	var pb := GM.begin()
	GM.add(pb, Toon.box_mesh(Vector3(0.22, 0.56, 0.52)), GM.xf(Vector3(0, 0.34, 0)), BRASS)
	GM.add(pb, Toon.cyl_mesh(0.42, 0.44, 1.85, 10), GM.xf(Vector3(0, 0, 0), Vector3(90, 0, 0)), GUNMETAL)
	GM.add(pb, Toon.cyl_mesh(0.46, 0.46, 0.22, 10), GM.xf(Vector3(0, 0, 0.82), Vector3(90, 0, 0)), BRASS)
	GM.add(pb, Toon.cyl_mesh(0.46, 0.46, 0.22, 10), GM.xf(Vector3(0, 0, -0.82), Vector3(90, 0, 0)), BRASS)
	# 6 gleaming crimson-and-gold Hellfire warhead tips peeking out!
	for k in 6:
		var a := float(k) * TAU / 6.0
		GM.add(pb, Toon.cyl_mesh(0.02, 0.10, 0.34, 6), GM.xf(Vector3(cos(a) * 0.22, sin(a) * 0.22, 1.02), Vector3(90, 0, 0)), CRIMSON)
	var pod_mi := MeshInstance3D.new()
	pod_mi.mesh = GM.commit(pb)
	pod_mi.material_override = GM.vmat(true)
	pod_node.add_child(pod_mi)

	# --- 4) WATER SKIM WAKE RIBBONS ---
	wake_root = Node3D.new()
	craft_root.add_child(wake_root)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.92, 0.98, 1.0, 0.65)
	for sx in [-1.0, 1.0]:
		var sp := Toon.cyl(wake_root, 0.04, 0.65, 4.2, Color.WHITE, Vector3(sx * 1.3, 0.15, -2.5), Vector3(-90, sx * 16, 0), false, 6)
		sp.material_override = wm
	wake_root.visible = false

	# --- 5) CUTE ORANGE CAT STEWARD ("CHEF TORO") ---
	_build_chef_toro()

	# Pilot seat inside cockpit
	seat_node = Node3D.new()
	seat_node.position = Vector3(0, 1.24, -0.18)
	craft_root.add_child(seat_node)

	# Board interact trigger
	var trig := SeaplaneInteract.new()
	trig.position = Vector3(0, 1.2, 0.6)
	trig.prompt_text = "Fly Mackerel Express"
	trig.interact_radius = 7.4
	trig.on_use = _on_interact
	plane_node.add_child(trig)


func _build_chef_toro() -> void:
	toro_root = Node3D.new()
	toro_root.position = Vector3(2.35, 2.62, 1.0)   # perched right on the port wing!
	craft_root.add_child(toro_root)

	# Plump ginger-orange tabby body + cream belly
	Toon.ball(toro_root, 0.36, ORANGE_CAT, Vector3(0, 0.34, 0), Vector3(0.95, 1.08, 1.02))
	Toon.ball(toro_root, 0.25, CREAM_CAT, Vector3(0, 0.30, 0.14), Vector3(0.88, 0.96, 0.72), false)
	# Orange tiger back stripes
	for sy in [0.26, 0.42]:
		Toon.box(toro_root, Vector3(0.46, 0.06, 0.14), ORANGE_DK, Vector3(0, sy, -0.24), Vector3.ZERO, false)
	# Cute little stubby paws
	for sx in [-0.17, 0.17]:
		Toon.ball(toro_root, 0.11, CREAM_CAT, Vector3(sx, 0.08, 0.16), Vector3(1.0, 0.7, 1.3), false)
	Toon.ball(toro_root, 0.11, ORANGE_CAT, Vector3(-0.30, 0.40, 0.12), Vector3.ONE, false)

	# Animated right arm holding bamboo fishing rod OR sushi platter!
	toro_arm_r = Node3D.new()
	toro_arm_r.position = Vector3(0.30, 0.44, 0.10)
	toro_root.add_child(toro_arm_r)
	Toon.ball(toro_arm_r, 0.11, ORANGE_CAT, Vector3(0.06, -0.02, 0.06), Vector3(1.1, 0.85, 1.2), false)

	# Bamboo fishing rod + line + bobber + caught silver-coral fish!
	toro_rod = Node3D.new()
	toro_rod.position = Vector3(0.08, 0.04, 0.12)
	toro_arm_r.add_child(toro_rod)
	Toon.cyl(toro_rod, 0.018, 0.032, 2.35, Color("c4a454"), Vector3(0, 0.82, 0.82), Vector3(45, 0, 0), false, 6)
	toro_line = Toon.cyl(toro_rod, 0.009, 0.009, 2.4, Color.WHITE, Vector3(0, 0.42, 1.65), Vector3.ZERO, false, 4)
	toro_bobber = Toon.ball(toro_rod, 0.10, CRIMSON, Vector3(0, -0.78, 1.65), Vector3.ONE, false)
	Toon.ball(toro_bobber, 0.09, IVORY, Vector3(0, -0.04, 0), Vector3(1.02, 0.55, 1.02), false)

	toro_fish = Node3D.new()
	toro_fish.position = Vector3(0, -0.95, 1.65)
	toro_fish.visible = false
	toro_rod.add_child(toro_fish)
	Toon.ball(toro_fish, 0.16, Color("8ae3ff"), Vector3.ZERO, Vector3(0.65, 0.88, 1.65), false)
	Toon.box(toro_fish, Vector3(0.06, 0.24, 0.22), Color("ff9270"), Vector3(0, 0, -0.28), Vector3.ZERO, false)

	# Adorable Cedar Sushi Board + Salmon Nigiri + Tuna Maki platter!
	toro_sushi = Node3D.new()
	toro_sushi.position = Vector3(0.0, 0.08, 0.34)
	toro_sushi.visible = false
	toro_arm_r.add_child(toro_sushi)
	Toon.box(toro_sushi, Vector3(0.56, 0.06, 0.34), Color("d9b078"), Vector3.ZERO, Vector3.ZERO, false)
	# Salmon Nigiri #1 & #2
	for sx in [-0.14, 0.04]:
		Toon.box(toro_sushi, Vector3(0.12, 0.07, 0.20), IVORY, Vector3(sx, 0.06, 0), Vector3.ZERO, false)
		Toon.box(toro_sushi, Vector3(0.13, 0.04, 0.22), SUSHI_SALMON, Vector3(sx, 0.105, 0), Vector3.ZERO, false)
		Toon.box(toro_sushi, Vector3(0.14, 0.09, 0.04), SUSHI_NORI, Vector3(sx, 0.08, 0), Vector3.ZERO, false)
	# Cute Tuna Maki roll
	Toon.cyl(toro_sushi, 0.075, 0.075, 0.10, SUSHI_NORI, Vector3(0.19, 0.08, 0.02), Vector3.ZERO, false, 8)
	Toon.cyl(toro_sushi, 0.055, 0.055, 0.11, IVORY, Vector3(0.19, 0.08, 0.02), Vector3.ZERO, false, 8)
	Toon.cyl(toro_sushi, 0.028, 0.028, 0.12, CRIMSON, Vector3(0.19, 0.08, 0.02), Vector3.ZERO, false, 8)

	# Expressive Orange Cat Head + White Chef Hachimaki + Brass Goggles + Whiskers!
	toro_head = Node3D.new()
	toro_head.position = Vector3(0, 0.78, 0.06)
	toro_root.add_child(toro_head)
	Toon.ball(toro_head, 0.31, ORANGE_CAT, Vector3.ZERO, Vector3(1.12, 0.96, 1.02))
	Toon.ball(toro_head, 0.14, CREAM_CAT, Vector3(0, -0.07, 0.24), Vector3(1.25, 0.82, 0.72), false)
	Toon.ball(toro_head, 0.045, Color("ff7a8a"), Vector3(0, -0.03, 0.33), Vector3.ONE, false)
	# Pointy cat ears with pink insides
	for sx in [-1.0, 1.0]:
		Toon.cyl(toro_head, 0.01, 0.12, 0.22, ORANGE_CAT, Vector3(sx * 0.20, 0.26, 0.0), Vector3(0, 0, sx * -20), false, 6)
		Toon.cyl(toro_head, 0.01, 0.07, 0.15, Color("ff9fb5"), Vector3(sx * 0.20, 0.25, 0.04), Vector3(0, 0, sx * -20), false, 6)
		# Big bright emerald-gold anime cat eyes!
		Toon.ball(toro_head, 0.062, Color("1a222b"), Vector3(sx * 0.12, 0.04, 0.26), Vector3.ONE, false)
		Toon.ball(toro_head, 0.024, Color.WHITE, Vector3(sx * 0.10, 0.06, 0.31), Vector3.ONE, false)
	# White sushi chef headband (hachimaki) + brass pilot goggles resting on forehead!
	Toon.cyl(toro_head, 0.32, 0.32, 0.09, IVORY, Vector3(0, 0.16, 0.0), Vector3.ZERO, false, 12)
	for sx in [-0.11, 0.11]:
		Toon.cyl(toro_head, 0.085, 0.085, 0.08, BRASS, Vector3(sx, 0.17, 0.28), Vector3(90, 0, 0), false, 8)
		Toon.cyl(toro_head, 0.062, 0.062, 0.09, Color("8be6ff"), Vector3(sx, 0.17, 0.29), Vector3(90, 0, 0), false, 8)

	# Fluttering red aviator scarf!
	toro_scarf = Node3D.new()
	toro_scarf.position = Vector3(0, 0.56, -0.02)
	toro_root.add_child(toro_scarf)
	Toon.cyl(toro_scarf, 0.24, 0.26, 0.11, CRIMSON, Vector3.ZERO, Vector3.ZERO, false, 10)
	Toon.box(toro_scarf, Vector3(0.14, 0.07, 0.52), CRIMSON, Vector3(0.10, -0.02, -0.32), Vector3(-8, 12, 0), false)

	# Swishing striped orange cat tail!
	toro_tail = Node3D.new()
	toro_tail.position = Vector3(0, 0.20, -0.34)
	toro_root.add_child(toro_tail)
	Toon.cyl(toro_tail, 0.055, 0.07, 0.58, ORANGE_CAT, Vector3(0, 0.18, -0.22), Vector3(-55, 0, 0), false, 6)
	Toon.ball(toro_tail, 0.07, CREAM_CAT, Vector3(0, 0.36, -0.44), Vector3.ONE, false)


# =================================================================== Boarding & Ejecting

func _on_interact() -> void:
	if occupied or not Game.can_act():
		return
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat or p.get("plane_ref") != null or p.get("vehicle_ref") != null:
		return
	board(p)


func board(p) -> void:
	occupied = true
	autopilot_home = false
	p.vehicle_ref = self
	p.velocity = Vector3.ZERO
	p.state = "normal"
	p.swimming = false
	if p.get("glider") != null and is_instance_valid(p.glider) and p.glider.has_method("stow"):
		p.glider.stow()
	p.shape.disabled = true
	p.global_position = seat_node.global_position
	vel = Vector3(sin(heading), 0, cos(heading)) * maxf(speed, 4.0)
	cam_heading = heading
	if Game.rig:
		Game.rig.yaw = heading + PI
		Game.rig.pitch = -0.18
	if _hud:
		_hud.visible = true
	if _eng_player and not _eng_player.playing:
		_eng_player.play()
	_play_sfx("meow")
	if Game.hud:
		Game.hud.set_prompt("")
		Game.hud.toast("Chef Toro: Mrow! All aboard Mackerel Express! Skim the sea to take off!", 4.2)


func eject(p) -> void:
	if not occupied:
		return
	occupied = false
	p.vehicle_ref = null
	p.shape.disabled = false
	if _hud:
		_hud.visible = false
	if _eng_player and _eng_player.playing:
		_eng_player.stop()

	var fwd := Vector3(sin(heading), 0, cos(heading))
	if airborne and plane_node.global_position.y > Ocean.height_at(plane_node.global_position.x, plane_node.global_position.z) + 5.5:
		# Graceful mid-air Hang Glider eject — Toro pilots Mackerel Express back down to the cove!
		p.global_position = plane_node.global_position + Vector3(0, 3.0, 0) - fwd * 1.5
		p.velocity = fwd * 15.0 + Vector3(0, 6.5, 0)
		p.model.rotation.y = heading
		if p.get("glider") == null or not is_instance_valid(p.glider):
			p.glider = Glider.attach(p)
		if p.glider != null and p.glider.has_method("open"):
			p.glider.open()
		p.state = "glide"
		autopilot_home = true
		_play_sfx("meow")
		if Game.hud:
			Game.hud.toast("Chef Toro: Safe glide, Captain! I'll splash back down at Gullhaven Cove!", 3.6)
	else:
		# Hop cleanly onto the pier / shallow surf beside the plane
		var side := Vector3(cos(heading), 0, -sin(heading))
		var drop_p := plane_node.global_position + side * 3.8 + Vector3(0, 1.4, 0)
		# If near Gullhaven Cove pier, pop Wren nicely right onto the pier end!
		if plane_node.global_position.distance_to(home_pos) < 34.0 and Game.main and Game.main.home:
			var pier: Node = Game.main.home.get_node_or_null("SeaplaneCovePier")
			if pier is Node3D:
				drop_p = (pier as Node3D).to_global(Vector3(0, 1.2, 13.5))
		p.global_position = drop_p
		p.velocity = Vector3.ZERO
		p.last_safe = drop_p
		speed = 0.0
		vel = Vector3.ZERO
		airborne = false
		_play_sfx("splash")
		if Game.hud:
			Game.hud.toast("Chef Toro: *casts fishing rod* I'll wait here and roll more sushi!", 3.0)


# =================================================================== Flight, Water & Bounce Physics

func drive_player(p, delta: float) -> void:
	if not occupied:
		p.vehicle_ref = null
		return
	if Game.hud and (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open):
		return

	# Eject / Disembark
	if Game.pressed("interact"):
		eject(p)
		return

	# Chef Toro on-demand Sushi Snack!
	if Game.pressed("item") and toro_sushi_cd <= 0.0:
		_trigger_toro_sushi(true)

	# Hellfire Missile Barrage (tap or hold attack / fire!)
	fire_cd = maxf(0.0, fire_cd - delta)
	var firing := Input.is_action_pressed("attack") or Input.is_action_pressed("fire") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if firing and fire_cd <= 0.0:
		_fire_hellfire()
		fire_cd = MISSILE_CD

	# Controls
	var steer := Input.get_axis("move_right", "move_left")   # +1 left, -1 right
	var stick_y := Input.get_axis("move_forward", "move_back") # -1 W/Up, +1 S/Down
	var boosting := Input.is_action_pressed("sprint")
	var jumping := Input.is_action_pressed("jump")
	var braking := Input.is_action_pressed("crouch") or Input.is_action_pressed("aim")

	boost_amt = move_toward(boost_amt, 1.0 if boosting else 0.0, delta * 3.5)
	if airborne and roll_t <= 0.0 and Game.pressed("roll"):
		roll_t = 0.56
		roll_dir = -1.0 if steer < -0.1 else 1.0
		_play_sfx("whoosh")
	if roll_t > 0.0:
		roll_t = maxf(0.0, roll_t - delta)

	var pos := plane_node.global_position
	var wy := Ocean.height_at(pos.x, pos.z)

	if not airborne:
		# --- GRACEFUL OCEAN TAXIING & HYDROPLANE TAKEOFF ---
		var thrust_in := -stick_y   # W = +1 forward, S = -1 reverse/slow
		if boosting:
			thrust_in = maxf(thrust_in, 1.0)
		var target_spd := 0.0
		if thrust_in > 0.08:
			target_spd = (WATER_MAX_SPD if boosting else 21.0) * thrust_in
		elif thrust_in < -0.08:
			target_spd = -7.5 * (-thrust_in)
		speed = move_toward(speed, target_spd, delta * (18.0 if thrust_in > 0.0 else 12.0))
		var turn_rate := 1.45 if absf(speed) > 1.5 else 1.05
		heading = wrapf(heading + steer * turn_rate * delta, -PI, PI)
		bank_ang = lerpf(bank_ang, -steer * 0.22 * clampf(speed / 16.0, 0.0, 1.0), 1.0 - exp(-6.0 * delta))
		# Nose gracefully rises onto the hydroplane step as speed builds!
		var step_pitch := clampf((speed - 6.0) / 14.0, 0.0, 1.0) * 0.14
		pitch_ang = lerpf(pitch_ang, step_pitch, 1.0 - exp(-6.0 * delta))

		var fwd := Vector3(sin(heading), 0.0, cos(heading))
		vel = fwd * speed
		var next_p := pos + vel * delta
		next_p = _resolve_bouncy_move(pos, next_p, delta)
		var nwy := Ocean.height_at(next_p.x, next_p.z)
		next_p.y = lerpf(pos.y, nwy + 0.18 + step_pitch * 1.4, 1.0 - exp(-9.0 * delta))
		plane_node.global_position = next_p

		# Liftoff! Smoothly rise off the ocean once above takeoff speed (or jump while skimming!)
		if speed >= TAKEOFF_SPD and (jumping or speed >= 19.5 or boosting):
			airborne = true
			pitch_ang = 0.24
			speed = maxf(speed, 26.0)
			vel = Vector3(sin(heading) * cos(pitch_ang), sin(pitch_ang), cos(heading) * cos(pitch_ang)) * speed
			_play_sfx("takeoff")
			if Game.hud:
				Game.hud.toast("Airborne! Smooth skies ahead!", 2.0)
	else:
		# --- SILKY 3D FLIGHT & GRACEFUL WATER LANDING ---
		var want_spd := AIR_BOOST_SPD if boosting else (AIR_MIN_SPD if braking else AIR_CRUISE_SPD)
		speed = lerpf(speed, want_spd, 1.0 - exp(-2.8 * delta))
		heading = wrapf(heading + steer * 1.75 * delta, -PI, PI)

		# Intuitive pitch: S/Down climbs (classic flight) OR Space/Jump climbs smoothly, W/Up dives gently
		var want_pitch := 0.0
		if jumping:
			want_pitch = 0.42
		elif absf(stick_y) > 0.08:
			want_pitch = clampf(stick_y * 0.68, -0.68, 0.68)
		else:
			# Gentle auto-level toward horizon so cruising is effortless
			want_pitch = lerpf(pitch_ang, 0.0, 1.0 - exp(-1.8 * delta))
		if pos.y > MAX_ALT:
			want_pitch = minf(want_pitch, -0.15)
		pitch_ang = lerpf(pitch_ang, clampf(want_pitch, -0.78, 0.72), 1.0 - exp(-5.0 * delta))
		bank_ang = lerpf(bank_ang, -steer * 0.62, 1.0 - exp(-6.5 * delta))

		var dir := Vector3(sin(heading) * cos(pitch_ang), sin(pitch_ang), cos(heading) * cos(pitch_ang)).normalized()
		# Blend bounced velocity smoothly back into controlled flight
		vel = vel.lerp(dir * speed, 1.0 - exp(-5.5 * delta))
		var next_p := pos + vel * delta
		next_p = _resolve_bouncy_move(pos, next_p, delta)
		var nwy := Ocean.height_at(next_p.x, next_p.z)

		# Graceful Water Landing! Touching the waves smoothly transitions back to ocean skimming!
		if next_p.y <= nwy + 1.05 and vel.y <= 3.5:
			airborne = false
			next_p.y = nwy + 0.25
			pitch_ang = 0.06
			speed = clampf(speed * 0.55, 10.0, 20.0)
			vel = Vector3(sin(heading), 0.0, cos(heading)) * speed
			_spawn_water_splash(next_p, 1.5)
			_play_sfx("splash")
			if Game.hud:
				Game.hud.toast("Splashdown! Chef Toro is getting her fishing rod!", 2.6)
		plane_node.global_position = next_p

	# Apply orientation + barrel roll + bouncy squash-stretch!
	var roll_extra := (1.0 - roll_t / 0.56) * TAU * roll_dir if roll_t > 0.0 else 0.0
	plane_node.rotation = Vector3(-pitch_ang, heading, bank_ang + roll_extra)
	bounce_squash = move_toward(bounce_squash, 0.0, delta * 3.8)
	var sq := 1.0 + sin(bounce_squash * PI * 3.0) * bounce_squash * 0.22
	craft_root.scale = Vector3(sq, 1.0 / sq, sq)

	# Keep Wren seated neatly in the cockpit & feed CameraRig
	p.global_position = seat_node.global_position
	p.model.rotation.y = heading
	p.velocity = vel
	cam_heading = heading
	cam_speed = speed
	cam_len = (14.5 + boost_amt * 3.0) if airborne else 13.0
	cam_fov = (78.0 + boost_amt * 14.0) if airborne else (72.0 + clampf(speed / 22.0, 0.0, 1.0) * 6.0)
	cam_pitch = clampf(-0.18 + pitch_ang * 0.42, -0.52, 0.26) if airborne else -0.20

	# Control surfaces + wake spray + engine pitch
	rudder_node.rotation.y = clampf(-steer * 0.52, -0.55, 0.55)
	elev_node.rotation.x = clampf(pitch_ang * 0.65, -0.5, 0.5)
	wake_root.visible = (not airborne) and absf(speed) > 3.5
	if wake_root.visible:
		var ws := clampf(absf(speed) / 16.0, 0.35, 1.45)
		wake_root.scale = Vector3(ws, ws, ws)
	if _eng_player and _eng_player.playing:
		_eng_player.pitch_scale = clampf(0.75 + absf(speed) / 48.0 + boost_amt * 0.28, 0.72, 1.85)

	_update_hud()


func _resolve_bouncy_move(from_p: Vector3, to_p: Vector3, delta: float) -> Vector3:
	bounce_cd = maxf(0.0, bounce_cd - delta)
	var world3d := get_world_3d()
	if world3d == null:
		return to_p
	var step := to_p - from_p
	var dist := step.length()
	if dist < 0.001:
		return to_p
	var dir := step / dist
	var q := PhysicsRayQueryParameters3D.create(from_p + Vector3(0, 1.1, 0), to_p + Vector3(0, 1.1, 0) + dir * 3.2, 1)
	var hit := world3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return to_p

	# BOING!! Elastic rubbery reflection off cliffs, islands, rocks, and buildings!
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	if n.y > 0.68 and airborne:
		# Skimmed a flat rooftop/hill — bounce cleanly skyward!
		n = (n + Vector3.UP).normalized()
	var refl := vel.bounce(n) * 0.78
	if refl.length() < 16.0:
		refl = n * 18.0
	if airborne:
		refl.y = maxf(refl.y, 8.5)
	else:
		refl.y = 0.0
	vel = refl
	speed = maxf(refl.length(), 12.0)
	heading = atan2(refl.x, refl.z)
	pitch_ang = clampf(asin(clampf(refl.normalized().y, -0.5, 0.5)), -0.35, 0.42) if airborne else 0.0
	if bounce_cd <= 0.0:
		bounce_cd = 0.38
		bounce_squash = 1.0
		_play_sfx("boing")
		Fx.sparks(hit["position"], Color("ffd94a"), 12)
		if Game.hud and randf() < 0.65:
			Game.hud.toast("BOING! Chef Toro: Mrow! Good thing this hull is extra bouncy!", 2.2)
	return (hit["position"] as Vector3) + n * 3.6 - Vector3(0, 1.1, 0)


# =================================================================== Ambient Tick, Chef Toro & Missiles

func _process(delta: float) -> void:
	t += delta
	toro_sushi_cd = maxf(0.0, toro_sushi_cd - delta)
	pod_recoil = move_toward(pod_recoil, 0.0, delta * 5.0)
	if pod_node:
		pod_node.position.z = 1.05 - pod_recoil * 0.28

	# Propeller spin
	var spin_spd := (36.0 + boost_amt * 22.0) if occupied else (28.0 if autopilot_home else 2.2)
	prop_ang = wrapf(prop_ang + spin_spd * delta, 0.0, TAU)
	if prop_node:
		prop_node.rotation.z = prop_ang
	if prop_disc:
		prop_disc.visible = occupied or autopilot_home

	# Idle mooring ocean bobbing OR Toro autopilot return to Gullhaven Cove
	if not occupied:
		if autopilot_home:
			var tgt := Vector3(home_pos.x, Ocean.height_at(home_pos.x, home_pos.z) + 0.18, home_pos.z)
			var to_h := tgt - plane_node.global_position
			var d := to_h.length()
			if d < 5.0:
				autopilot_home = false
				airborne = false
				speed = 0.0
				plane_node.global_position = tgt
				heading = home_yaw
				_spawn_water_splash(tgt, 1.1)
			else:
				var desired_h := atan2(to_h.x, to_h.z)
				heading = lerp_angle(heading, desired_h, 1.0 - exp(-2.5 * delta))
				var want_y := tgt.y + clampf((d - 22.0) * 0.35, 0.0, 26.0)
				plane_node.global_position.x += sin(heading) * 32.0 * delta
				plane_node.global_position.z += cos(heading) * 32.0 * delta
				plane_node.global_position.y = lerpf(plane_node.global_position.y, want_y, 1.0 - exp(-2.0 * delta))
				plane_node.rotation = Vector3(0.0, heading, 0.0)
		else:
			var p := plane_node.global_position
			var wy := Ocean.height_at(p.x, p.z)
			plane_node.global_position.y = lerpf(p.y, wy + 0.16, 1.0 - exp(-5.0 * delta))
			plane_node.rotation = Vector3(sin(t * 1.4) * 0.04, heading, cos(t * 1.15) * 0.05)
			wake_root.visible = false

	_tick_chef_toro(delta)
	_tick_missiles(delta)
	_tick_booms(delta)


func _tick_chef_toro(delta: float) -> void:
	if toro_root == null:
		return
	toro_t += delta
	# Swishing orange cat tail & fluttering red aviator scarf!
	toro_tail.rotation.y = sin(t * (6.5 if airborne else 3.2)) * 0.45
	toro_scarf.rotation.y = sin(t * (14.0 if occupied else 4.0)) * (0.28 if occupied else 0.10)
	toro_head.rotation.z = sin(t * 2.1) * 0.08

	if airborne:
		# In flight: Toro hops right onto the wing-shoulder rail peering forward like a proud navigator!
		toro_root.position = toro_root.position.lerp(Vector3(1.18, 1.62, 0.55), 1.0 - exp(-7.0 * delta))
		toro_root.rotation.y = lerpf(toro_root.rotation.y, 0.0, 1.0 - exp(-7.0 * delta))
		toro_rod.visible = false
		if toro_state != "sushi":
			toro_sushi.visible = false
			toro_arm_r.rotation.x = sin(t * 5.0) * 0.12
		elif toro_t > 2.8:
			toro_state = "cockpit"
			toro_sushi.visible = false
		# Even mid-flight, Toro serves bento sushi automatically every 24s if Wren is hurt!
		if occupied and Game.health < Game.max_gems * 2 and toro_sushi_cd <= 0.0:
			_trigger_toro_sushi(false)
		return

	# On the water: Toro hops out onto the port wing to fish right into the turquoise waves!
	toro_root.position = toro_root.position.lerp(Vector3(2.42, 2.58, 0.92), 1.0 - exp(-5.0 * delta))
	toro_root.rotation.y = lerpf(toro_root.rotation.y, PI * 0.35, 1.0 - exp(-5.0 * delta))

	match toro_state:
		"idle", "cockpit":
			toro_rod.visible = true
			toro_fish.visible = false
			toro_sushi.visible = false
			toro_bobber.position.y = -0.78 + sin(t * 4.2) * 0.10
			toro_arm_r.rotation.x = sin(t * 2.0) * 0.08
			if toro_t > (4.5 if occupied else 7.0):
				toro_state = "cast"
				toro_t = 0.0
		"cast":
			# Bobber dips violently — FISH ON!!
			toro_rod.visible = true
			toro_fish.visible = false
			toro_bobber.position.y = -0.95 + sin(t * 28.0) * 0.16
			toro_arm_r.rotation.x = -0.22 + sin(t * 24.0) * 0.12
			if toro_t > 1.35:
				toro_state = "reel"
				toro_t = 0.0
				_play_sfx("splash")
				Fx.splash(toro_bobber.global_position, false)
		"reel":
			# Yank glistening fish straight up onto the wing!
			toro_rod.visible = true
			toro_fish.visible = true
			var k := clampf(toro_t / 1.1, 0.0, 1.0)
			toro_arm_r.rotation.x = lerpf(-0.2, -1.05, k)
			toro_fish.position.y = lerpf(-0.95, 0.25, k)
			toro_fish.rotation.z = sin(t * 22.0) * 0.4
			if toro_t > 1.25:
				_trigger_toro_sushi(false)
		"sushi":
			# Toro proudly holds up her fresh Salmon Nigiri & Tuna Maki platter, eats one, and shares with Wren!
			toro_rod.visible = false
			toro_fish.visible = false
			toro_sushi.visible = true
			toro_arm_r.rotation.x = -0.25 + sin(t * 8.0) * 0.10
			toro_head.rotation.x = sin(t * 14.0) * 0.16   # happy chomping!
			if toro_t > 3.2:
				toro_state = "idle"
				toro_t = 0.0
				toro_head.rotation.x = 0.0


func _trigger_toro_sushi(manual: bool) -> void:
	toro_state = "sushi"
	toro_t = 0.0
	toro_sushi_cd = 6.0
	toro_rod.visible = false
	toro_sushi.visible = true
	sushi_eaten += 1
	_play_sfx("sushi")
	Fx.sparks(toro_root.global_position + Vector3(0, 0.8, 0), Color("ff94b8"), 10)
	if occupied:
		Game.heal(4)   # +2 full Health Gems!
		Game.stamina = Game.max_stamina
		Game.stats_changed.emit()
		if Game.hud:
			var lines := [
				"Chef Toro catches a fresh sea bream! *rolls nigiri* One for me, one for you! (+2 Gems)",
				"Chef Toro: Mrrrow! Fresh Salmon Nigiri & Tuna Maki! *nom nom* (+2 Gems)",
				"Chef Toro: Best sushi in Goober Lagoon! Eat up, Captain! (+2 Gems)",
			]
			Game.hud.toast(lines[sushi_eaten % lines.size()], 3.2)
	elif manual and Game.hud:
		Game.hud.toast("Chef Toro waves a tiny salmon nigiri from the wing!", 2.2)


# =================================================================== Hellfire Missile Barrages & Ghibli Explosions!

func _fire_hellfire() -> void:
	if missiles.size() >= MAX_MISSILES:
		var old: Dictionary = missiles.pop_front()
		if is_instance_valid(old["node"]):
			old["node"].queue_free()
	salvo_idx = (salvo_idx + 1) % 6
	missiles_fired += 1
	pod_recoil = 1.0
	_play_sfx("missile")

	var tube_a := float(salvo_idx) * TAU / 6.0
	var local_off := Vector3(cos(tube_a) * 0.22, sin(tube_a) * 0.22, 1.25)
	var spawn_p: Vector3 = pod_node.to_global(local_off)
	var fwd := plane_node.global_transform.basis.z.normalized()
	var right := plane_node.global_transform.basis.x.normalized()
	var up := plane_node.global_transform.basis.y.normalized()

	# Crisp low-poly crimson-and-ivory Hellfire rocket with glowing amber booster core!
	var mn := Node3D.new()
	mn.position = spawn_p
	fx_root.add_child(mn)
	Toon.cyl(mn, 0.08, 0.10, 1.05, IVORY, Vector3.ZERO, Vector3(90, 0, 0), false, 6)
	Toon.cyl(mn, 0.01, 0.10, 0.32, CRIMSON, Vector3(0, 0, 0.68), Vector3(90, 0, 0), false, 6)
	var plume := Toon.ball(mn, 0.22, Color("ffcf48"), Vector3(0, 0, -0.62), Vector3(0.8, 0.8, 2.2), false)
	plume.material_override = Toon.mat(Color("ffcf48"), false, 2.8)

	# Gentle homing acquisition onto nearby sea mines, enemy boats, Sky Flotilla ships, or barrels!
	var tgt := _find_missile_target(spawn_p, fwd)
	var spread := (right * cos(tube_a) + up * sin(tube_a)) * 8.5
	var mvel := fwd * (maxf(speed, 22.0) + 52.0) + spread
	mn.look_at(spawn_p + mvel, Vector3.UP)
	missiles.append({
		"node": mn, "pos": spawn_p, "vel": mvel, "life": 3.4,
		"target": tgt, "phase": tube_a, "smoke_t": 0.0,
	})


func _find_missile_target(origin: Vector3, fwd: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := 210.0
	var tree := get_tree()
	if tree == null:
		return null
	for grp in ["enemy", "naval_enemy", "sky_flotilla_target", "sea_mine", "destructible"]:
		for n in tree.get_nodes_in_group(grp):
			if not (n is Node3D) or not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree():
				continue
			var dvec: Vector3 = (n as Node3D).global_position - origin
			var d := dvec.length()
			if d < 10.0 or d > 200.0:
				continue
			if dvec.normalized().dot(fwd) < 0.42:
				continue
			if d < best_score:
				best_score = d
				best = n as Node3D
	return best


func _tick_missiles(delta: float) -> void:
	if missiles.is_empty():
		return
	var world3d := get_world_3d()
	var i := missiles.size() - 1
	while i >= 0:
		var m: Dictionary = missiles[i]
		m["life"] = float(m["life"]) - delta
		var mn: Node3D = m["node"]
		var pos: Vector3 = m["pos"]
		var mvel: Vector3 = m["vel"]

		# Curving Macross/Ghibli spiral wobble + gentle homing!
		var tgt = m["target"]
		if tgt != null and is_instance_valid(tgt) and tgt is Node3D:
			var want: Vector3 = ((tgt as Node3D).global_position - pos).normalized() * 82.0
			mvel = mvel.lerp(want, 1.0 - exp(-5.0 * delta))
		else:
			var ph := float(m["phase"]) + t * 9.0
			mvel += Vector3(cos(ph) * 8.0, sin(ph) * 6.0 - 5.0, sin(ph) * 8.0) * delta

		var next_p := pos + mvel * delta
		var hit_pos := Vector3.INF
		var hit_water := false
		var wy := Ocean.height_at(next_p.x, next_p.z)

		# Raycast hit against terrain, ships, islands, mines
		if world3d != null:
			var rq := PhysicsRayQueryParameters3D.create(pos, next_p, 1 | 2 | 4 | 8)
			var rh := world3d.direct_space_state.intersect_ray(rq)
			if not rh.is_empty():
				hit_pos = rh["position"]
		if hit_pos == Vector3.INF and next_p.y <= wy:
			hit_pos = Vector3(next_p.x, wy + 0.3, next_p.z)
			hit_water = true
		if hit_pos == Vector3.INF and tgt != null and is_instance_valid(tgt) and next_p.distance_to((tgt as Node3D).global_position) < 4.5:
			hit_pos = (tgt as Node3D).global_position

		if hit_pos != Vector3.INF or float(m["life"]) <= 0.0:
			var boom_at := hit_pos if hit_pos != Vector3.INF else next_p
			_spawn_ghibli_explosion(boom_at, hit_water)
			_apply_missile_blast(boom_at)
			if is_instance_valid(mn):
				mn.queue_free()
			missiles.remove_at(i)
		else:
			m["pos"] = next_p
			m["vel"] = mvel
			if is_instance_valid(mn):
				mn.position = next_p
				if mvel.length_squared() > 0.2:
					mn.look_at(next_p + mvel, Vector3.UP)
			# Crisp smoke ribbon puff every 0.055s
			m["smoke_t"] = float(m["smoke_t"]) + delta
			if float(m["smoke_t"]) >= 0.055:
				m["smoke_t"] = 0.0
				Fx.dust(pos, 1, Color("fff3de"), 0.45)
		i -= 1


func _apply_missile_blast(at: Vector3) -> void:
	var tree := get_tree()
	if tree == null:
		return
	for grp in ["enemy", "naval_enemy", "sky_flotilla_target", "sea_mine", "destructible", "interactable"]:
		for n in tree.get_nodes_in_group(grp):
			if not (n is Node3D) or not is_instance_valid(n):
				continue
			if (n as Node3D).global_position.distance_to(at) > 13.5:
				continue
			if n.has_method("bomb_hit"):
				n.call("bomb_hit", at)
			elif n.has_method("hit"):
				n.call("hit", 3, at)
			elif n.has_method("take_damage"):
				n.call("take_damage", 3)


## MASSIVE COLORFUL STUDIO GHIBLI PAINTERLY EXPLOSION!
func _spawn_ghibli_explosion(at: Vector3, on_water: bool) -> void:
	if booms.size() >= MAX_BOOMS:
		var old: Dictionary = booms.pop_front()
		if is_instance_valid(old["root"]):
			old["root"].queue_free()
	_play_sfx("boom")

	var root := Node3D.new()
	root.position = at
	fx_root.add_child(root)

	var parts: Array = []   # [{node, dir, spd, max_r, delay, rise}]
	var rings: Array = []

	# 1) Blinding sunlit cream-gold core bloom!
	var core := Toon.ball(root, 1.0, Color("fff8dc"), Vector3.ZERO, Vector3.ONE, false)
	core.material_override = Toon.mat(Color("fff8dc"), false, 3.2)
	parts.append({"node": core, "dir": Vector3.UP * 0.2, "spd": 2.0, "max_r": 5.4, "delay": 0.0, "rise": 1.2})

	# 2) 11 vibrant billowing cel-shaded Ghibli clouds (coral, tangerine, magenta, turquoise, gold, lilac!)
	for k in 11:
		var a := float(k) * TAU / 11.0 + randf_range(-0.2, 0.2)
		var elev := randf_range(0.15, 0.92)
		var d := Vector3(cos(a) * (1.0 - elev * 0.45), elev, sin(a) * (1.0 - elev * 0.45)).normalized()
		var col: Color = GHIBLI_COLS[k % GHIBLI_COLS.size()]
		if on_water and k % 3 == 0:
			col = Color("6cf2ff")
		var sp := Toon.ball(root, 1.0, col, d * 0.4, Vector3.ONE, true)   # inked cel-shaded rim!
		if k % 2 == 0:
			sp.material_override = Toon.mat(col, true, 1.25)
		parts.append({
			"node": sp, "dir": d, "spd": randf_range(7.5, 16.5),
			"max_r": randf_range(2.6, 4.9), "delay": randf_range(0.0, 0.09), "rise": randf_range(3.0, 6.5),
		})

	# 3) Dual expanding golden + sakura shockwave rings!
	for ri in 2:
		var rcol := Color("ffe052") if ri == 0 else (Color("6cf2ff") if on_water else Color("ff78c4"))
		var rg := Toon.add_mesh(root, Toon.torus_mesh(0.8, 1.05), rcol, Vector3(0, 0.4, 0), Vector3(0 if ri == 0 else 40, ri * 60, 0), false)
		rg.material_override = Toon.mat(rcol, false, 2.4)
		rings.append(rg)

	# 4) Colorful sparkle motes!
	Fx.sparks(at + Vector3(0, 1.2, 0), GHIBLI_COLS[randi() % GHIBLI_COLS.size()], 14)
	if on_water:
		Fx.splash(at, true)
	booms.append({"root": root, "parts": parts, "rings": rings, "t": 0.0, "dur": 1.45})


func _spawn_water_splash(at: Vector3, _scale_k: float) -> void:
	Fx.splash(at, true)


func _tick_booms(delta: float) -> void:
	if booms.is_empty():
		return
	var i := booms.size() - 1
	while i >= 0:
		var bm: Dictionary = booms[i]
		bm["t"] = float(bm["t"]) + delta
		var bt: float = bm["t"]
		var dur: float = bm["dur"]
		if bt >= dur:
			if is_instance_valid(bm["root"]):
				bm["root"].queue_free()
			booms.remove_at(i)
			i -= 1
			continue
		var frac := bt / dur
		for pt in (bm["parts"] as Array):
			var n: Node3D = pt["node"]
			if not is_instance_valid(n):
				continue
			var lt := maxf(0.0, bt - float(pt["delay"]))
			var lf := clampf(lt / maxf(0.2, dur - float(pt["delay"])), 0.0, 1.0)
			var grow := sin(minf(1.0, lf * 2.4) * PI * 0.5)
			var shrink := clampf(1.0 - maxf(0.0, (lf - 0.52) / 0.48), 0.001, 1.0)
			var rad := float(pt["max_r"]) * grow * shrink
			n.scale = Vector3.ONE * maxf(0.01, rad)
			var travel := (1.0 - pow(1.0 - lf, 2.3)) * float(pt["spd"])
			n.position = (pt["dir"] as Vector3) * travel + Vector3(0, lf * float(pt["rise"]), 0)
		var rgs: Array = bm["rings"]
		for ri in rgs.size():
			var rg: Node3D = rgs[ri]
			if not is_instance_valid(rg):
				continue
			var rf := clampf(frac * (1.8 if ri == 0 else 1.45), 0.0, 1.0)
			var rsc := lerpf(1.2, 13.5 if ri == 0 else 10.5, rf)
			rg.scale = Vector3(rsc, maxf(0.05, 1.0 - rf), rsc)
			rg.visible = rf < 0.96
		i -= 1


# =================================================================== Flight HUD & Synth Audio

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 18
	_hud.visible = false
	add_child(_hud)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -356
	panel.offset_right = -18
	panel.offset_top = 18
	panel.offset_bottom = 112
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.12, 0.24, 0.84)
	sb.border_color = CRIMSON
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	_hud.add_child(panel)

	var vb := VBoxContainer.new()
	panel.add_child(vb)
	_hud_top = Label.new()
	_hud_top.add_theme_font_size_override("font_size", 18)
	_hud_top.add_theme_color_override("font_color", Color("ffd966"))
	vb.add_child(_hud_top)
	_hud_sub = Label.new()
	_hud_sub.add_theme_font_size_override("font_size", 14)
	_hud_sub.add_theme_color_override("font_color", Color("d8f4ff"))
	vb.add_child(_hud_sub)

	_hud_hints = Label.new()
	_hud_hints.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hud_hints.offset_top = -44
	_hud_hints.offset_bottom = -12
	_hud_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_hints.add_theme_font_size_override("font_size", 17)
	_hud_hints.add_theme_color_override("font_color", IVORY)
	_hud_hints.add_theme_color_override("font_outline_color", Color("121524"))
	_hud_hints.add_theme_constant_override("outline_size", 6)
	_hud.add_child(_hud_hints)

	_hud_reticle = Control.new()
	_hud_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_reticle.draw.connect(func() -> void:
		if not airborne:
			return
		var c := _hud_reticle.size * 0.5 + Vector2(0, -24)
		_hud_reticle.draw_arc(c, 22.0, 0, TAU, 24, Color(1.0, 0.85, 0.35, 0.55), 2.5)
		_hud_reticle.draw_circle(c, 3.0, CRIMSON)
	)
	_hud.add_child(_hud_reticle)


func _update_hud() -> void:
	if _hud_top == null:
		return
	var alt := int(maxf(0.0, plane_node.global_position.y))
	var kts := int(round(absf(speed) * 2.2))
	var st := "AIRBORNE" if airborne else "ON OCEAN"
	_hud_top.text = "MACKEREL EXPRESS  •  %s" % st
	var sushi_s := "Chef Toro: Sushi Ready!" if toro_sushi_cd <= 0.0 else "Chef Toro: Rolling..."
	_hud_sub.text = "SPD %d kts   ALT %d m   •   %s" % [kts, alt, sushi_s]
	_hud_hints.text = Game.fmt("{attack}: Hellfire Missiles   •   {sprint}: Boost   •   {jump}: Climb/Takeoff   •   {roll}: Roll   •   {item}: Toro's Sushi   •   {interact}: Eject")
	_hud_reticle.queue_redraw()


func _build_audio() -> void:
	_eng_player = AudioStreamPlayer.new()
	_eng_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_eng_player.volume_db = -14.0
	add_child(_eng_player)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)
	_eng_player.stream = _make_engine_loop()
	_wavs["missile"] = _make_tone_sweep(0.24, 620.0, 210.0, 0.35, true)
	_wavs["boom"] = _make_boom_wav()
	_wavs["boing"] = _make_tone_sweep(0.32, 180.0, 520.0, 0.5, false)
	_wavs["meow"] = _make_tone_sweep(0.26, 680.0, 960.0, 0.35, false)
	_wavs["sushi"] = _make_tone_sweep(0.28, 520.0, 1040.0, 0.38, false)
	_wavs["splash"] = _make_tone_sweep(0.28, 340.0, 120.0, 0.42, true)
	_wavs["takeoff"] = _make_tone_sweep(0.36, 260.0, 720.0, 0.32, false)
	_wavs["whoosh"] = _make_tone_sweep(0.26, 480.0, 160.0, 0.35, true)


func _play_sfx(nm: String) -> void:
	if _sfx_player and _wavs.has(nm):
		_sfx_player.stream = _wavs[nm]
		_sfx_player.pitch_scale = randf_range(0.94, 1.07)
		_sfx_player.play()


static func _make_engine_loop() -> AudioStreamWAV:
	var sr := 16000
	var n := sr
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var tt := float(i) / float(sr)
		var v := sin(tt * TAU * 62.0) * 0.45 + sin(tt * TAU * 124.0) * 0.25 + sin(tt * TAU * 186.0) * 0.12
		var iv := clampi(int(v * 9000.0), -32767, 32767)
		data[i * 2] = iv & 0xFF
		data[i * 2 + 1] = (iv >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	w.data = data
	return w


static func _make_tone_sweep(dur: float, f0: float, f1: float, amp: float, noisy: bool) -> AudioStreamWAV:
	var sr := 16000
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 + f1 * 13.0)
	for i in n:
		var k := float(i) / float(maxi(1, n))
		var freq := lerpf(f0, f1, k)
		ph += TAU * freq / float(sr)
		var env := sin(k * PI) * (1.0 - k * 0.45)
		var sig := sin(ph) * (0.45 if noisy else 0.85) + (rng.randf_range(-0.65, 0.65) if noisy else sin(ph * 2.0) * 0.2)
		var iv := clampi(int(sig * env * amp * 26000.0), -32767, 32767)
		data[i * 2] = iv & 0xFF
		data[i * 2 + 1] = (iv >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


static func _make_boom_wav() -> AudioStreamWAV:
	var sr := 16000
	var n := int(sr * 0.65)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44201
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		ph += TAU * lerpf(130.0, 34.0, k) / float(sr)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.16)
		var env := pow(1.0 - k, 1.8)
		var sig := (sin(ph) * 0.7 + lp * 0.65) * env
		var iv := clampi(int(sig * 28000.0), -32767, 32767)
		data[i * 2] = iv & 0xFF
		data[i * 2 + 1] = (iv >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w
