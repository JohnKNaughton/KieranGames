extends CharacterBody3D
## Sleek WW1 Biplane with Captain Barnaby (cute beagle copilot), 3D arcade flight,
## barrel rolls & loop-the-loops, twin nose machine guns, mid-air hang-glider eject
## with beagle autopilot return, Sky Whistle summoning, and Gullhaven Airstrip.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Glider = preload("res://scripts/glider.gd")
const UI = preload("res://scripts/ui_kit.gd")

const CRIMSON := Color("d9342c")
const CREAM := Color("f7ecd4")
const BRASS := Color("e4b343")
const WOOD := Color("9a6234")
const DARKWOOD := Color("5a361a")
const LEATHER := Color("6e3f22")
const GUNMETAL := Color("2e3545")
const BEAGLE_W := Color("f8f2e6")
const BEAGLE_TAN := Color("c97b38")
const BEAGLE_DK := Color("3d2415")

const CRUISE_SPD := 38.0
const BOOST_SPD := 62.0
const SUPER_BOOST_SPD := 76.0
const BRAKE_SPD := 15.0
const TAKEOFF_SPD := 14.5
const MAX_ALT := 340.0
const YAW_RATE := 1.85
const PITCH_RATE := 1.45
const MAX_PITCH := 0.88
const ROLL_DUR := 0.54
const LOOP_DUR := 1.05

var npc_name := "Barnaby's Biplane"
var interact_radius := 4.8

var occupied := false
var airborne := false
var speed := 0.0
var heading := 0.0
var pitch_ang := 0.0
var bank_ang := 0.0
var stunt := ""                  # "" | "roll" | "loop"
var stunt_t := 0.0
var stunt_dir := 1.0
var stunt_pitch0 := 0.0
var boost_amt := 0.0
var fire_cd := 0.0
var bark_cd := 0.0
var smoke_t := 0.0
var prop_ang := 0.0
var wind_t := 0.0
var last_eject_t := -10.0

# Beagle autopilot (when Wren ejects mid-air or blows the Sky Whistle)
var autopilot := ""              # "" | "return" | "summon"
var auto_target := Vector3.ZERO
var auto_yaw := 0.0
var auto_circle_t := 0.0
var auto_land_name := "Gullhaven Airstrip"

# Visual references
var craft_root: Node3D
var prop_node: Node3D
var prop_disc: MeshInstance3D
var rudder_node: Node3D
var elev_node: Node3D
var gun_extra: Node3D
var boost_flame: Node3D
var beagle_head: Node3D
var beagle_ear_l: Node3D
var beagle_ear_r: Node3D
var scarf_segs: Array = []
var wing_ribbons: Array = []
var passenger_slot: Node3D
var wing_seats: Array = []       # 7 co-op wing seats for P2..P8
var bullets_root: Node3D
var bullets: Array = []          # [{node, pos, vel, life, col}]

# Audio (lightweight procedural synth respecting SFX bus)
var _eng_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _sfx_wavs: Dictionary = {}

# Clean compact flight HUD shown only while flying
var _hud_layer: CanvasLayer
var _hud_panel: PanelContainer
var _hud_stats: Label
var _hud_hints: Label
var _hud_reticle: Control

# Registered airstrips: [{"name": String, "pos": Vector3, "yaw": float}]
static var airstrips: Array = []


static func active_plane() -> Node3D:
	if Game.main == null or not is_instance_valid(Game.main):
		return null
	var tree: SceneTree = Game.main.get_tree()
	if tree == null:
		return null
	for n in tree.get_nodes_in_group("sky_biplane"):
		if is_instance_valid(n):
			return n as Node3D
	return null


static func register_airstrip(strip_name: String, world_pos: Vector3, yaw_rad: float) -> void:
	for i in airstrips.size():
		if str(airstrips[i]["name"]) == strip_name:
			airstrips[i] = {"name": strip_name, "pos": world_pos, "yaw": yaw_rad}
			return
	airstrips.append({"name": strip_name, "pos": world_pos, "yaw": yaw_rad})


static func clear_airstrips() -> void:
	airstrips.clear()


## Build Gullhaven's WW1 Airstrip on the unused SE meadow & shore pier, plus Barnaby's Biplane!
static func build_gullhaven_airstrip(home: Node3D) -> Node3D:
	var strip := Node3D.new()
	strip.name = "GullhavenAirstrip"
	var g := 2.2
	# Unused SE quadrant of Gullhaven, aiming out over open SE sea (yaw = +52 deg)
	var local_c := Vector3(35.0, g, 38.0)
	var yaw := deg_to_rad(52.0)
	strip.position = local_c
	strip.rotation.y = yaw
	home.add_child(strip)

	# Graded packed-earth + timber runway extending onto sturdy pier out over the SE bay
	Toon.solid_box(strip, Vector3(11.5, 0.45, 36.0), Color("8d7a5e"), Vector3(0, -0.05, 6.0))
	Toon.box(strip, Vector3(10.6, 0.08, 35.2), Color("685b49"), Vector3(0, 0.18, 6.0), Vector3.ZERO, false)
	# Timber pier stilts under the seaward half of the runway
	for z in [12.0, 17.5, 22.5]:
		for sx in [-4.8, 0.0, 4.8]:
			Toon.cyl(strip, 0.24, 0.28, 5.2, DARKWOOD, Vector3(sx, -2.5, z))
	# Crisp white WW1 runway threshold bars & center dashes
	for sx in [-3.4, -1.7, 1.7, 3.4]:
		Toon.box(strip, Vector3(0.6, 0.05, 2.8), CREAM, Vector3(sx, 0.23, -8.5), Vector3.ZERO, false)
		Toon.box(strip, Vector3(0.6, 0.05, 2.8), CREAM, Vector3(sx, 0.23, 21.0), Vector3.ZERO, false)
	for k in 5:
		Toon.box(strip, Vector3(0.45, 0.05, 2.4), CREAM, Vector3(0, 0.23, -3.5 + k * 5.2), Vector3.ZERO, false)
	# Warm glowing brass runway edge lanterns
	for k in 6:
		var lz := -9.0 + k * 6.0
		for sx in [-5.4, 5.4]:
			Toon.cyl(strip, 0.08, 0.1, 0.9, DARKWOOD, Vector3(sx, 0.45, lz))
			var glow := Toon.ball(strip, 0.18, Color("ffe27a"), Vector3(sx, 0.98, lz), Vector3.ONE, false)
			glow.material_override = Toon.mat(Color("ffe27a"), false, 1.8)
	# Charming open-sided wooden WW1 hangar awning beside the tarmac (west side)
	var hx := -8.8
	# Grounded timber hangar floor slab + seaward stilts so hangar & drums never float over beach slope
	Toon.solid_box(strip, Vector3(5.8, 0.38, 10.8), Color("7c6549"), Vector3(hx, 0.0, -1.5))
	for pz in [-6.5, -1.5, 3.5]:
		Toon.cyl(strip, 0.14, 0.16, 4.8, DARKWOOD, Vector3(hx - 2.6, 1.4, pz))
		Toon.cyl(strip, 0.14, 0.16, 4.3, DARKWOOD, Vector3(hx + 2.6, 1.15, pz))
	Toon.solid_box(strip, Vector3(6.4, 0.35, 11.4), Color("b84436"), Vector3(hx, 3.7, -1.5), Vector3(0, 0, -6))
	Toon.box(strip, Vector3(6.6, 0.15, 11.6), CREAM, Vector3(hx, 3.92, -1.5), Vector3(0, 0, -6), false)
	# Spare wooden prop mounted to post & fuel drums resting solidly on hangar deck
	Toon.cyl(strip, 0.45, 0.45, 1.1, CRIMSON, Vector3(hx - 1.4, 0.74, -4.6))
	Toon.cyl(strip, 0.45, 0.45, 1.1, BRASS, Vector3(hx - 0.3, 0.74, -5.0))
	Toon.box(strip, Vector3(2.2, 0.22, 0.08), WOOD, Vector3(hx - 2.58, 1.65, -1.5), Vector3(0, 90, 22), false)
	Toon.sign_label(strip, "BARNABY'S AIRSTRIP", Vector3(hx + 0.5, 4.7, -1.5), 40, Color("ffd23f"))
	# Red & white windsock pole on east edge
	var sock := _build_windsock(strip, Vector3(6.6, 0.0, -5.0))
	sock.name = "Windsock"
	PropsScript.signpost(strip, Vector3(-6.2, 0.2, -9.8), "Airfield Sign", [
		"BARNABY'S WW1 BIPLANE & AIRFIELD",
		"Hop in ({interact}) to fly anywhere in 3D! Hold {sprint} to Boost, {roll} for a Barrel Roll, {jump} to Loop-the-Loop, {attack} for Machine Guns.",
		"Press {interact} in mid-air to EJECT with your Hang Glider — Captain Barnaby will bark and fly the plane safely back to the nearest airstrip!",
		"Tip: Look WAY UP above Windmere in the middle of the sea... rumor says a floating Sky Market Town sits above the clouds!",
	], 145)

	# Register airstrip world spot
	var world_park: Vector3 = home.to_global(local_c + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.35, -3.5))
	var world_yaw: float = home.global_rotation.y + yaw
	register_airstrip("Gullhaven Airstrip", world_park, world_yaw)

	# Spawn Barnaby's WW1 Biplane right on the runway!
	var PlaneScript = load("res://scripts/sky_biplane.gd")
	var plane: CharacterBody3D = PlaneScript.new()
	plane.name = "BarnabyBiplane"
	plane.position = world_park
	plane.heading = world_yaw
	plane.rotation.y = world_yaw
	Game.main.add_child(plane)
	return plane


static func _build_windsock(parent: Node3D, at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	Toon.cyl(root, 0.09, 0.12, 5.2, DARKWOOD, Vector3(0, 2.6, 0))
	var pivot := Node3D.new()
	pivot.name = "SockPivot"
	pivot.position = Vector3(0, 5.1, 0)
	root.add_child(pivot)
	var cols := [CRIMSON, CREAM, CRIMSON, CREAM]
	for k in 4:
		var r0 := lerpf(0.36, 0.14, float(k) / 4.0)
		var r1 := lerpf(0.36, 0.14, float(k + 1) / 4.0)
		Toon.cyl(pivot, r1, r0, 0.55, cols[k], Vector3(0, -0.05 * k, 0.35 + k * 0.52), Vector3(90, 0, 0), false)
	return root


## Sky Whistle item hook (called from Game.use_item("sky_whistle")).
static func whistle_summon() -> void:
	var plane = active_plane()
	if plane == null or not is_instance_valid(plane):
		Game.hud.toast("Captain Barnaby isn't airborne nearby!")
		return
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	if p.get("plane_ref") == plane:
		plane._play_sfx("bark", 0.08, -2.0)
		Game.hud.toast("Barnaby barks happily from the front seat! ARF!")
		return
	if p.in_boat or Game.in_dungeon(p.global_position):
		Game.hud.toast("Step onto open land or sky to call Barnaby's Biplane!")
		return
	plane.summon_to_player(p)


# =================================================================== lifecycle

func _ready() -> void:
	add_to_group("sky_biplane")
	add_to_group("interactable")
	add_to_group("chart_marker")
	set_meta("no_cull", true)
	set_meta("cue", "Fly")
	collision_layer = 1 << 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 1.7, 5.2)
	cs.shape = box
	cs.position = Vector3(0, 1.15, 0)
	add_child(cs)

	_build_biplane_mesh()
	_build_audio()
	_build_hud()
	bullets_root = Node3D.new()
	bullets_root.name = "BiplaneBullets"
	bullets_root.top_level = true
	add_child(bullets_root)
	heading = rotation.y


func _exit_tree() -> void:
	if _eng_player and _eng_player.playing:
		_eng_player.stop()
	if _hud_layer and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()


## Sea Chart icon hook (ui_widgets.gd MapView reads group "chart_marker").
func chart_markers() -> Array:
	return [{"pos": global_position, "kind": "star", "color": Color("ff5c54"), "label": "Barnaby's Biplane"}]


# =================================================================== 3D craft

func _build_biplane_mesh() -> void:
	craft_root = Node3D.new()
	craft_root.name = "CraftRoot"
	add_child(craft_root)

	# --- Tapered sleek WW1 fuselage (facing +Z!) ---
	# Main cockpit hull
	Toon.box(craft_root, Vector3(1.18, 1.05, 2.7), CRIMSON, Vector3(0, 1.25, 0.15))
	# Cream racing stripe down both flanks
	for sx in [-1.0, 1.0]:
		Toon.box(craft_root, Vector3(0.06, 0.24, 3.8), CREAM, Vector3(sx * 0.60, 1.24, 0.05), Vector3.ZERO, false)
	# Tapered tail cone (-Z)
	Toon.cyl(craft_root, 0.18, 0.56, 2.65, CRIMSON, Vector3(0, 1.26, -2.35), Vector3(-90, 0, 0), true, 12)
	# Rounded brass-and-crimson engine cowling (+Z)
	Toon.cyl(craft_root, 0.50, 0.60, 1.25, CRIMSON, Vector3(0, 1.26, 2.0), Vector3(90, 0, 0), true, 14)
	Toon.cyl(craft_root, 0.44, 0.52, 0.36, BRASS, Vector3(0, 1.26, 2.66), Vector3(90, 0, 0), true, 14)
	# Brass exhaust manifold pipes on sides of nose
	for sx in [-1.0, 1.0]:
		Toon.cyl(craft_root, 0.07, 0.08, 1.55, Color("4b3b34"), Vector3(sx * 0.62, 1.42, 1.35), Vector3(90, 0, 0), false, 8)
		# Vintage brass nose machine gun barrel!
		Toon.cyl(craft_root, 0.06, 0.075, 1.45, GUNMETAL, Vector3(sx * 0.24, 1.84, 1.85), Vector3(90, 0, 0), true, 8)
		Toon.cyl(craft_root, 0.09, 0.09, 0.18, BRASS, Vector3(sx * 0.24, 1.84, 2.55), Vector3(90, 0, 0), false, 8)
	# Upgradable 3rd center brass blaster (shown when biplane_blasters flag owned)
	gun_extra = Node3D.new()
	gun_extra.name = "CenterBlaster"
	Toon.cyl(gun_extra, 0.07, 0.085, 1.55, BRASS, Vector3(0, 1.92, 1.95), Vector3(90, 0, 0), true, 8)
	gun_extra.visible = Game.flag("biplane_blasters")
	craft_root.add_child(gun_extra)

	# --- Open tandem cockpit coaming + twin windscreens ---
	Toon.box(craft_root, Vector3(0.92, 0.24, 2.05), Color("2b1c14"), Vector3(0, 1.68, -0.05), Vector3.ZERO, false)
	for rz in [0.98, -0.18, -1.08]:
		Toon.box(craft_root, Vector3(1.14, 0.16, 0.18), LEATHER, Vector3(0, 1.82, rz), Vector3.ZERO, false)
	for sx in [-0.52, 0.52]:
		Toon.box(craft_root, Vector3(0.16, 0.16, 2.2), LEATHER, Vector3(sx, 1.82, -0.05), Vector3.ZERO, false)
	# Twin angled brass windscreens
	for wz in [1.06, -0.10]:
		var glass := Toon.box(craft_root, Vector3(0.68, 0.36, 0.05), Color("c4f0ff"), Vector3(0, 2.02, wz), Vector3(-28, 0, 0), false)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(0.76, 0.95, 1.0, 0.52)
		glass.material_override = gm
		Toon.box(craft_root, Vector3(0.74, 0.05, 0.07), BRASS, Vector3(0, 2.18, wz - 0.07), Vector3(-28, 0, 0), false)

	# --- Classic Twin Biplane Wings (Upper & Lower) ---
	# Lower wing (spans 7.4 m)
	Toon.box(craft_root, Vector3(7.4, 0.16, 1.48), CRIMSON, Vector3(0, 0.92, 0.85))
	Toon.box(craft_root, Vector3(7.2, 0.06, 1.42), CREAM, Vector3(0, 0.83, 0.85), Vector3.ZERO, false)
	# Upper parasol wing (spans 8.4 m, elevated on cabane + interplane struts with WW1 center cockpit cutout!)
	for sx in [-2.42, 2.42]:
		Toon.box(craft_root, Vector3(3.56, 0.17, 1.62), CRIMSON, Vector3(sx, 2.76, 1.24))
		Toon.box(craft_root, Vector3(3.46, 0.06, 1.54), CREAM, Vector3(sx, 2.67, 1.24), Vector3.ZERO, false)
	# Center leading bridge ahead of Captain Barnaby's cockpit (trailing edge at z=+1.19 so open sky sits over him!)
	Toon.box(craft_root, Vector3(1.36, 0.17, 0.86), CRIMSON, Vector3(0, 2.76, 1.62))
	Toon.box(craft_root, Vector3(1.32, 0.06, 0.80), CREAM, Vector3(0, 2.67, 1.62), Vector3.ZERO, false)
	# Vintage wingtip roundels on upper wing!
	for sx in [-3.15, 3.15]:
		Toon.cyl(craft_root, 0.56, 0.56, 0.03, Color("2955b8"), Vector3(sx, 2.855, 1.24), Vector3.ZERO, false, 16)
		Toon.cyl(craft_root, 0.36, 0.36, 0.035, CREAM, Vector3(sx, 2.86, 1.24), Vector3.ZERO, false, 16)
		Toon.cyl(craft_root, 0.18, 0.18, 0.04, BRASS, Vector3(sx, 2.865, 1.24), Vector3.ZERO, false, 14)
	# Interplane struts + cabane struts + taut rigging X-wires
	for sx in [-3.0, -1.65, 1.65, 3.0]:
		for sz in [0.62, 1.48]:
			Toon.cyl(craft_root, 0.045, 0.045, 1.84, WOOD, Vector3(sx, 1.84, sz), Vector3(11, 0, 0), false, 6)
	for sx in [-0.52, 0.52]:
		Toon.cyl(craft_root, 0.04, 0.04, 1.06, DARKWOOD, Vector3(sx, 2.25, 1.42), Vector3(18, 0, -sx * 14.0), false, 6)
	# Diagonal rigging wires between struts
	for sx in [-2.32, 2.32]:
		Toon.cyl(craft_root, 0.014, 0.014, 2.18, Color("1f222c"), Vector3(sx, 1.84, 1.05), Vector3(0, 0, 38), false, 4)
		Toon.cyl(craft_root, 0.014, 0.014, 2.18, Color("1f222c"), Vector3(sx, 1.84, 1.05), Vector3(0, 0, -38), false, 4)

	# --- Tailplane, Elevators & Vertical Fin + Rudder ---
	Toon.box(craft_root, Vector3(3.1, 0.12, 0.95), CRIMSON, Vector3(0, 1.36, -3.35))
	elev_node = Node3D.new()
	elev_node.position = Vector3(0, 1.36, -3.82)
	craft_root.add_child(elev_node)
	Toon.box(elev_node, Vector3(2.9, 0.10, 0.44), CREAM, Vector3(0, 0, -0.22))
	# Vertical stabilizer + movable rudder
	Toon.box(craft_root, Vector3(0.14, 1.15, 0.95), CRIMSON, Vector3(0, 1.88, -3.30))
	rudder_node = Node3D.new()
	rudder_node.position = Vector3(0, 1.88, -3.76)
	craft_root.add_child(rudder_node)
	Toon.box(rudder_node, Vector3(0.12, 1.25, 0.65), CREAM, Vector3(0, 0.02, -0.32))
	Toon.box(rudder_node, Vector3(0.13, 0.35, 0.64), Color("2955b8"), Vector3(0, 0.38, -0.32), Vector3.ZERO, false)
	Toon.box(rudder_node, Vector3(0.13, 0.35, 0.64), CRIMSON, Vector3(0, -0.34, -0.32), Vector3.ZERO, false)

	# --- Vintage Undercarriage Wheels & Tail Skid ---
	Toon.cyl(craft_root, 0.05, 0.05, 2.0, DARKWOOD, Vector3(0, 0.34, 1.35), Vector3(0, 0, 90), false, 6)
	for sx in [-0.95, 0.95]:
		Toon.cyl(craft_root, 0.045, 0.045, 0.90, DARKWOOD, Vector3(sx * 0.72, 0.65, 1.18), Vector3(12, 0, sx * 24.0), false, 6)
		Toon.cyl(craft_root, 0.045, 0.045, 0.90, DARKWOOD, Vector3(sx * 0.72, 0.65, 1.56), Vector3(-12, 0, sx * 24.0), false, 6)
		Toon.cyl(craft_root, 0.36, 0.36, 0.16, Color("23252c"), Vector3(sx, 0.36, 1.35), Vector3(0, 0, 90), true, 14)
		Toon.cyl(craft_root, 0.21, 0.21, 0.18, CREAM, Vector3(sx, 0.36, 1.35), Vector3(0, 0, 90), false, 12)
		Toon.cyl(craft_root, 0.08, 0.08, 0.20, BRASS, Vector3(sx, 0.36, 1.35), Vector3(0, 0, 90), false, 8)
	# Rear wooden tail skid
	Toon.cyl(craft_root, 0.04, 0.04, 0.65, DARKWOOD, Vector3(0, 0.92, -3.35), Vector3(36, 0, 0), false, 6)

	# --- Spinning Propeller + Speed Blur Disc ---
	prop_node = Node3D.new()
	prop_node.name = "Propeller"
	prop_node.position = Vector3(0, 1.26, 2.94)
	craft_root.add_child(prop_node)
	var prop_col := BRASS if Game.flag("biplane_gold_prop") else WOOD
	Toon.ball(prop_node, 0.18, BRASS, Vector3.ZERO, Vector3(1.0, 1.0, 1.35))
	Toon.box(prop_node, Vector3(2.25, 0.19, 0.07), prop_col, Vector3(0, 0, 0.02))
	Toon.box(prop_node, Vector3(0.32, 0.21, 0.08), BRASS, Vector3(0.92, 0, 0.025), Vector3.ZERO, false)
	Toon.box(prop_node, Vector3(0.32, 0.21, 0.08), BRASS, Vector3(-0.92, 0, 0.025), Vector3.ZERO, false)
	prop_disc = MeshInstance3D.new()
	prop_disc.mesh = Toon.cyl_mesh(1.14, 1.14, 0.02, 20)
	prop_disc.rotation_degrees = Vector3(90, 0, 0)
	prop_disc.position = Vector3(0, 0, 0.02)
	var pdm := StandardMaterial3D.new()
	pdm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pdm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pdm.albedo_color = Color(1.0, 0.95, 0.80, 0.0)
	prop_disc.material_override = pdm
	prop_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop_node.add_child(prop_disc)

	# --- Turbo Boost Exhaust Flame ---
	boost_flame = Node3D.new()
	boost_flame.position = Vector3(0, 1.38, 0.55)
	for sx in [-0.62, 0.62]:
		var f1 := Toon.cyl(boost_flame, 0.0, 0.14, 1.15, Color("ff9f2e"), Vector3(sx, 0, -0.58), Vector3(-90, 0, 0), false, 8)
		f1.material_override = Toon.mat(Color("ffaa33"), false, 2.2)
		var f2 := Toon.cyl(boost_flame, 0.0, 0.08, 0.72, Color("fff7b8"), Vector3(sx, 0, -0.40), Vector3(-90, 0, 0), false, 8)
		f2.material_override = Toon.mat(Color("fff8c4"), false, 2.6)
	boost_flame.visible = false
	craft_root.add_child(boost_flame)

	# --- Wingtip Ribbon Streamers ---
	wing_ribbons.clear()
	for sx in [-4.15, 4.15]:
		var anchor := Node3D.new()
		anchor.position = Vector3(sx, 2.76, 0.43)
		craft_root.add_child(anchor)
		var prev: Node3D = anchor
		for k in 5:
			var seg := Node3D.new()
			seg.position = Vector3(0, 0, -0.55 if k > 0 else 0.0)
			prev.add_child(seg)
			var rcol := Color("ffffff") if k % 2 == 0 else Color("ffe07a")
			var rm := Toon.box(seg, Vector3(0.14, 0.025, 0.58), rcol, Vector3(0, 0, -0.28), Vector3.ZERO, false)
			rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wing_ribbons.append([seg, rm, k])
			prev = seg

	# --- CAPTAIN BARNABY (Cute WW1 Beagle Copilot in front seat!) ---
	_build_beagle_copilot()

	# --- Rear Air-Taxi Passenger Slot (behind Wren's cockpit) ---
	passenger_slot = Node3D.new()
	passenger_slot.name = "PassengerSlot"
	passenger_slot.position = Vector3(0, 1.85, -1.35)
	craft_root.add_child(passenger_slot)

	# --- Co-op Wing Seats for P2..P8 ---
	wing_seats = [
		Vector3(-2.3, 2.86, 1.24),
		Vector3(2.3, 2.86, 1.24),
		Vector3(-3.4, 2.86, 1.24),
		Vector3(3.4, 2.86, 1.24),
		Vector3(-2.2, 1.02, 0.85),
		Vector3(2.2, 1.02, 0.85),
		Vector3(0.0, 2.86, 1.62),
	]


func _build_beagle_copilot() -> void:
	var dog := Node3D.new()
	dog.name = "CaptainBarnaby"
	dog.position = Vector3(0, 1.72, 0.44)
	dog.scale = Vector3.ONE * 1.10
	craft_root.add_child(dog)

	# Plump white/tan chest & paws gripping the front cockpit rim
	Toon.ball(dog, 0.28, BEAGLE_W, Vector3(0, 0.08, 0.0), Vector3(1.0, 1.05, 0.92))
	Toon.ball(dog, 0.20, BEAGLE_TAN, Vector3(0, 0.10, -0.10), Vector3(1.05, 0.95, 0.72), false)
	for sx in [-0.22, 0.22]:
		Toon.ball(dog, 0.09, BEAGLE_W, Vector3(sx, 0.14, 0.42), Vector3(0.9, 0.75, 1.2))
	# Red aviator scarf around neck + 3 articulated fluttering scarf tails!
	Toon.add_mesh(dog, Toon.torus_mesh(0.18, 0.26), CRIMSON, Vector3(0, 0.26, 0.02))
	scarf_segs.clear()
	var prev_s: Node3D = dog
	for k in 3:
		var seg := Node3D.new()
		seg.position = Vector3(0.14, 0.25, -0.18) if k == 0 else Vector3(0.0, 0.0, -0.26)
		prev_s.add_child(seg)
		var sm := Toon.box(seg, Vector3(0.16, 0.035, 0.28), CRIMSON if k % 2 == 0 else Color("ff5c54"), Vector3(0, 0, -0.13), Vector3.ZERO, false)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scarf_segs.append(seg)
		prev_s = seg

	# Expressive beagle head (tilts into turns & nods on barks!)
	beagle_head = Node3D.new()
	beagle_head.name = "BeagleHead"
	beagle_head.position = Vector3(0, 0.44, 0.05)
	dog.add_child(beagle_head)
	# Cranium (tan) + white blaze & soft muzzle
	Toon.ball(beagle_head, 0.25, BEAGLE_TAN, Vector3(0, 0.04, 0.0), Vector3(1.02, 0.96, 1.08))
	Toon.ball(beagle_head, 0.15, BEAGLE_W, Vector3(0, -0.02, 0.22), Vector3(1.05, 0.82, 1.15))
	Toon.box(beagle_head, Vector3(0.07, 0.20, 0.08), BEAGLE_W, Vector3(0, 0.10, 0.22), Vector3.ZERO, false)
	# Shiny button nose + cute smile
	Toon.ball(beagle_head, 0.065, Color("1a1514"), Vector3(0, 0.02, 0.36), Vector3(1.15, 0.85, 0.9), false)
	Toon.ball(beagle_head, 0.018, Color("ffffff"), Vector3(0.02, 0.045, 0.41), Vector3.ONE, false)
	# Happy dark eyes with white sparkle highlights
	for sx in [-0.11, 0.11]:
		Toon.ball(beagle_head, 0.046, Color("171316"), Vector3(sx, 0.07, 0.23), Vector3.ONE, false)
		Toon.ball(beagle_head, 0.016, Color("ffffff"), Vector3(sx + 0.015, 0.088, 0.268), Vector3.ONE, false)
	# Snug WW1 brown leather aviator cap + gleaming brass goggles!
	Toon.ball(beagle_head, 0.265, LEATHER, Vector3(0, 0.10, -0.02), Vector3(1.03, 0.72, 1.06))
	for sx in [-0.11, 0.11]:
		Toon.cyl(beagle_head, 0.082, 0.082, 0.06, BRASS, Vector3(sx, 0.18, 0.22), Vector3(76, 0, 0), false, 12)
		Toon.cyl(beagle_head, 0.060, 0.060, 0.068, Color("9be8ff"), Vector3(sx, 0.18, 0.225), Vector3(76, 0, 0), false, 12)
	Toon.box(beagle_head, Vector3(0.08, 0.03, 0.04), LEATHER, Vector3(0, 0.18, 0.25), Vector3.ZERO, false)
	# Big floppy beagle ears that flap joyfully in the wind!
	beagle_ear_l = Node3D.new()
	beagle_ear_l.position = Vector3(-0.24, 0.05, 0.0)
	beagle_head.add_child(beagle_ear_l)
	Toon.ball(beagle_ear_l, 0.12, BEAGLE_DK, Vector3(-0.04, -0.14, -0.02), Vector3(0.45, 1.45, 0.95))
	beagle_ear_r = Node3D.new()
	beagle_ear_r.position = Vector3(0.24, 0.05, 0.0)
	beagle_head.add_child(beagle_ear_r)
	Toon.ball(beagle_ear_r, 0.12, BEAGLE_DK, Vector3(0.04, -0.14, -0.02), Vector3(0.45, 1.45, 0.95))


func refresh_upgrades() -> void:
	if gun_extra and is_instance_valid(gun_extra):
		gun_extra.visible = Game.flag("biplane_blasters")
	# Update wingtip ribbon colors if Rainbow Smoke Trails unlocked
	var rainbow := Game.flag("biplane_rainbow")
	var rcols := [Color("ff5a5a"), Color("ffae3b"), Color("ffe84a"), Color("5ed46a"), Color("4fc3f7")]
	for entry in wing_ribbons:
		var rm: MeshInstance3D = entry[1]
		var k: int = entry[2]
		if is_instance_valid(rm):
			var c: Color = rcols[k % rcols.size()] if rainbow else (Color("ffffff") if k % 2 == 0 else Color("ffe07a"))
			rm.material_override = Toon.mat(c, false, 0.35 if rainbow else 0.0)


# =================================================================== audio

func _build_audio() -> void:
	_eng_player = AudioStreamPlayer.new()
	_eng_player.bus = "SFX"
	_eng_player.volume_db = -18.0
	add_child(_eng_player)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX"
	add_child(_sfx_player)
	# Synthesize tiny cheerful WW1 biplane loop + beagle bark + pop-gun + whoosh + whistle
	_sfx_wavs["engine"] = _synth_engine_loop()
	_sfx_wavs["bark"] = _synth_bark()
	_sfx_wavs["gun"] = _synth_gun()
	_sfx_wavs["whoosh"] = _synth_whoosh()
	_sfx_wavs["whistle"] = _synth_whistle()
	_eng_player.stream = _sfx_wavs["engine"]


func _make_wav(samples: PackedFloat32Array, sr: int = 16000, loop: bool = false) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(int(round(samples[i] * 32767.0)), -32767, 32767)
		pcm.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _synth_engine_loop() -> AudioStreamWAV:
	var sr := 16000
	var n := sr / 2   # 0.5 s seamless loop
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var tt := float(i) / float(sr)
		# Warm vintage radial prop putter (fundamental 64 Hz + gentle 2nd/3rd harmonics)
		var chug := 0.55 + 0.45 * sin(TAU * 16.0 * tt)
		var s := sin(TAU * 64.0 * tt) * 0.45 + sin(TAU * 128.0 * tt) * 0.25 + sin(TAU * 192.0 * tt) * 0.12
		buf[i] = clampf(s * chug * 0.35, -0.9, 0.9)
	return _make_wav(buf, sr, true)


func _synth_bark() -> AudioStreamWAV:
	var sr := 16000
	var n := int(sr * 0.34)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var tt := float(i) / float(sr)
		var b1 := 1.0 if tt < 0.13 else 0.0
		var b2 := 1.0 if (tt > 0.17 and tt < 0.31) else 0.0
		var local_t := tt if b1 > 0.0 else (tt - 0.17)
		var env := 0.0
		if b1 > 0.0 or b2 > 0.0:
			env = sin(clampf(local_t / 0.13, 0.0, 1.0) * PI)
		var freq := lerpf(420.0, 660.0, clampf(local_t / 0.06, 0.0, 1.0)) * (1.0 - clampf((local_t - 0.06) / 0.08, 0.0, 1.0) * 0.35)
		ph += TAU * freq / float(sr)
		buf[i] = clampf((sin(ph) * 0.65 + sin(ph * 2.0) * 0.25) * env * 0.55, -0.9, 0.9)
	return _make_wav(buf, sr, false)


func _synth_gun() -> AudioStreamWAV:
	var sr := 16000
	var n := int(sr * 0.08)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in n:
		var tt := float(i) / float(sr)
		var env := exp(-tt * 42.0)
		var pop := sin(TAU * lerpf(520.0, 140.0, tt / 0.08) * tt) * 0.65 + rng.randf_range(-0.35, 0.35)
		buf[i] = clampf(pop * env * 0.55, -0.9, 0.9)
	return _make_wav(buf, sr, false)


func _synth_whoosh() -> AudioStreamWAV:
	var sr := 16000
	var n := int(sr * 0.38)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := sin(k * PI)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.08 + 0.14 * env)
		buf[i] = clampf(lp * env * 0.65, -0.9, 0.9)
	return _make_wav(buf, sr, false)


func _synth_whistle() -> AudioStreamWAV:
	var sr := 16000
	var n := int(sr * 0.42)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := sin(k * PI)
		var freq := 1150.0 + sin(k * PI * 3.0) * 260.0 + k * 340.0
		ph += TAU * freq / float(sr)
		buf[i] = clampf(sin(ph) * env * 0.42, -0.9, 0.9)
	return _make_wav(buf, sr, false)


func _play_sfx(id: String, jitter: float = 0.08, vol_db: float = -4.0) -> void:
	if not _sfx_wavs.has(id) or _sfx_player == null:
		return
	_sfx_player.stream = _sfx_wavs[id]
	_sfx_player.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	_sfx_player.volume_db = vol_db
	_sfx_player.play()


# =================================================================== flight HUD

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 9
	_hud_layer.visible = false
	add_child(_hud_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	_hud_panel = PanelContainer.new()
	_hud_panel.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.08, 0.20, 0.84), UI.GOLD, 16, 3, 12))
	_hud_panel.anchor_left = 0.5
	_hud_panel.anchor_right = 0.5
	_hud_panel.anchor_top = 1.0
	_hud_panel.anchor_bottom = 1.0
	_hud_panel.offset_left = -345
	_hud_panel.offset_top = -98
	_hud_panel.offset_right = 345
	_hud_panel.offset_bottom = -20
	_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hud_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_panel.add_child(vb)

	_hud_stats = UI.label("BARNABY'S BIPLANE   •   ALT 0 m   •   SPD 0", 19, UI.GOLD, 5, UI.font_title())
	vb.add_child(_hud_stats)
	_hud_hints = UI.label("", 15, Color("d8ecff"), 4, UI.font())
	vb.add_child(_hud_hints)


# =================================================================== boarding / ejecting

func can_interact() -> bool:
	return not occupied and autopilot == ""


func get_prompt() -> String:
	return "Fly Barnaby's Biplane" if can_interact() else ""


func interact(p = null) -> void:
	if p == null:
		p = Game.player
	if occupied or autopilot != "" or p == null or not is_instance_valid(p):
		return
	if p.in_boat or p.riding != null:
		return
	board(p)


func board(p) -> void:
	occupied = true
	autopilot = ""
	airborne = false
	speed = 0.0
	pitch_ang = 0.0
	bank_ang = 0.0
	stunt = ""
	p.plane_ref = self
	p.state = "normal"
	p.swimming = false
	p.aiming = false
	p.telescope = false
	p.shape.disabled = true
	p.velocity = Vector3.ZERO
	# Ensure Wren always owns the Sky Whistle after her first flight!
	if not Game.has("sky_whistle"):
		Game.give_item("sky_whistle", false)
		Game.hud.toast(Game.fmt("Captain Barnaby barks! ARF! Hold W/{sprint} to take off · {roll} Roll · {jump} Loop · {attack} Guns · {interact} Eject+Glider"), 5.5)
	else:
		Game.hud.toast("Barnaby: ARF! Ready for takeoff!", 2.5)
	_play_sfx("bark", 0.08, -2.0)
	if not _eng_player.playing:
		_eng_player.play()
	refresh_upgrades()
	_hud_layer.visible = true
	_hud_hints.text = Game.fmt("{sprint} Boost   •   {roll} Barrel Roll   •   {jump} Loop   •   {attack} Guns   •   {crouch} Brake   •   {interact} Eject + Glider")
	if Game.rig:
		Game.rig.yaw = heading + PI
		Game.rig.pitch = -0.18


func eject_or_exit(p) -> void:
	if not occupied or p == null or not is_instance_valid(p):
		return
	var alt := _height_above_ground()
	occupied = false
	p.plane_ref = null
	p.shape.disabled = false
	_hud_layer.visible = false
	last_eject_t = Game.now()

	var fwd := _forward_flat()
	var right := Vector3.UP.cross(fwd).normalized()
	if airborne and alt > 4.5:
		# MID-AIR SKY EJECT! Pop Hang Glider instantly overhead + Barnaby takes the stick!
		p.global_position = global_position + Vector3(0, 2.6, 0) - fwd * 1.4
		p.velocity = fwd * clampf(speed * 0.55, 14.0, 26.0) + Vector3(0, 4.5, 0)
		var g = Glider.attach(p)
		if g != null:
			Game.set_flag(Glider.FLAG)
			g.launch(fwd, clampf(speed * 0.55, 16.0, 24.0))
		# Launch any wing-riding co-op helpers into matching gliders alongside Wren!
		for h in get_tree().get_nodes_in_group("coop_helper"):
			if is_instance_valid(h) and str(h.get("mode")) == "plane":
				h.call("eject_from_plane", fwd, clampf(speed * 0.55, 16.0, 24.0))
		_play_sfx("bark", 0.05, -1.0)
		_play_sfx("whoosh", 0.06, -3.0)
		Game.rumble(0.4, 0.3, 0.16)
		_start_beagle_return()
		Game.hud.toast("EJECTED! Hang Glider open — Captain Barnaby is flying back to %s!" % auto_land_name, 4.2)
	else:
		# Clean ground / airstrip dismount beside the wing!
		speed = 0.0
		airborne = false
		pitch_ang = 0.0
		bank_ang = 0.0
		stunt = ""
		p.global_position = global_position + right * 2.9 + Vector3(0, 0.4, 0)
		p.velocity = Vector3.ZERO
		if _eng_player.playing:
			_eng_player.stop()
		for h in get_tree().get_nodes_in_group("coop_helper"):
			if is_instance_valid(h) and str(h.get("mode")) == "plane":
				h.call("exit_plane_ground", global_position - right * 2.9 + Vector3(0, 0.4, 0))
		Game.hud.toast("Parked! Press %s anytime to fly again." % Game.btn("interact"), 2.5)


func _start_beagle_return() -> void:
	# Choose nearest registered airstrip (Gullhaven or Cloudperch)
	var best_pos := global_position
	var best_yaw := heading
	var best_name := "Gullhaven Airstrip"
	var best_d := INF
	for s in airstrips:
		var sp: Vector3 = s["pos"]
		var dd := global_position.distance_to(sp)
		if dd < best_d:
			best_d = dd
			best_pos = sp
			best_yaw = float(s["yaw"])
			best_name = str(s["name"])
	autopilot = "return"
	auto_target = best_pos
	auto_yaw = best_yaw
	auto_land_name = best_name
	auto_circle_t = 2.6


func summon_to_player(p) -> void:
	_play_sfx("whistle", 0.04, -2.0)
	# Find a safe landing spot: nearest airstrip if within 110 m, else an open spot right near Wren
	var p_pos: Vector3 = p.global_position
	var p_yaw: float = float(p.model.rotation.y)
	var target_pos: Vector3 = p_pos + Vector3(sin(p_yaw), 0.0, cos(p_yaw)) * 8.0
	var target_yaw: float = p_yaw
	var near_strip := ""
	for s in airstrips:
		var sp: Vector3 = s["pos"]
		if sp.distance_to(p.global_position) < 95.0:
			target_pos = sp
			target_yaw = float(s["yaw"])
			near_strip = str(s["name"])
			break
	if near_strip == "":
		# Raycast down to find solid ground (never drop plane underwater)
		var q := PhysicsRayQueryParameters3D.create(target_pos + Vector3(0, 20.0, 0), target_pos - Vector3(0, 25.0, 0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.position.y > 0.6:
			target_pos = hit.position + Vector3(0, 0.25, 0)
		else:
			target_pos = p.global_position + Vector3(0, 0.3, 0)
	# Swoop Barnaby in dramatically from above & behind!
	var approach := Vector3(-sin(target_yaw), 0.0, -cos(target_yaw))
	global_position = target_pos + approach * 55.0 + Vector3(0, 32.0, 0)
	heading = target_yaw
	rotation = Vector3(0, heading, 0)
	airborne = true
	speed = 36.0
	autopilot = "summon"
	auto_target = target_pos
	auto_yaw = target_yaw
	auto_circle_t = 0.0
	if not _eng_player.playing:
		_eng_player.play()
	Game.hud.toast("Whistled for Captain Barnaby! Here he comes!", 3.2)


# =================================================================== flight sim

func _physics_process(delta: float) -> void:
	wind_t += delta
	_tick_bullets(delta)
	_tick_windsock()
	if occupied:
		_fly_player(delta)
	elif autopilot != "":
		_fly_autopilot(delta)
	else:
		# Idle parked on airstrip: gentle propeller rest, cute beagle head idle
		boost_amt = move_toward(boost_amt, 0.0, delta * 3.0)
		if _eng_player.playing:
			_eng_player.stop()
	_animate_craft(delta)


func _fly_player(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.plane_ref != self:
		occupied = false
		_hud_layer.visible = false
		return

	var can: bool = Game.can_act() and (Game.hud == null or not (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active))
	var mv := Vector2.ZERO
	if can:
		mv = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var boosting: bool = can and Input.is_action_pressed("sprint")
	var braking: bool = can and (Input.is_action_pressed("crouch") or Input.is_action_pressed("aim"))
	var firing: bool = can and (Input.is_action_pressed("attack") or Input.is_action_pressed("fire"))

	# Eject / dismount check
	if can and Game.pressed("interact"):
		eject_or_exit(p)
		return

	# Trigger joyful stunts while airborne!
	if can and airborne and stunt == "":
		if Game.pressed("roll"):
			stunt = "roll"
			stunt_t = 0.0
			stunt_dir = -1.0 if mv.x < -0.15 else 1.0
			_play_sfx("whoosh", 0.08, -3.0)
			_play_sfx("bark", 0.1, -4.0)
			Game.rumble(0.3, 0.35, 0.14)
		elif Game.pressed("jump"):
			stunt = "loop"
			stunt_t = 0.0
			stunt_pitch0 = pitch_ang
			_play_sfx("whoosh", 0.05, -2.0)
			_play_sfx("bark", 0.08, -3.0)
			Game.rumble(0.35, 0.4, 0.18)

	# Speed / throttle model
	var max_boost := SUPER_BOOST_SPD if Game.flag("biplane_turbo") else BOOST_SPD
	if not airborne:
		# Runway taxi & smooth takeoff!
		var accel := 0.0
		if mv.y < -0.15 or boosting:
			accel = 28.0 if boosting else 20.0
		elif mv.y > 0.15 or braking:
			accel = -24.0
		else:
			speed = move_toward(speed, 0.0, 12.0 * delta)
		speed = clampf(speed + accel * delta, -6.0, max_boost * 0.7)
		heading -= mv.x * 1.45 * delta * (1.0 if speed >= -0.5 else -1.0)
		pitch_ang = lerpf(pitch_ang, clampf(speed / TAKEOFF_SPD * 0.14, 0.0, 0.14), 1.0 - exp(-6.0 * delta))
		bank_ang = lerpf(bank_ang, 0.0, 1.0 - exp(-8.0 * delta))
		var fwd_g := Vector3(sin(heading), 0.0, cos(heading))
		velocity = fwd_g * speed + Vector3(0, -8.0, 0)
		move_and_slide()
		# Automatic smooth liftoff once rolling swiftly down the airstrip!
		if speed >= TAKEOFF_SPD and (mv.y < -0.1 or boosting or Input.is_action_pressed("jump")):
			airborne = true
			pitch_ang = 0.24
			speed = maxf(speed, CRUISE_SPD * 0.78)
			velocity.y = 9.0
			_play_sfx("bark", 0.06, -2.0)
			_play_sfx("whoosh", 0.06, -5.0)
			Fx.dust(global_position, 10, CREAM, 0.45)
	else:
		# Full joyful 3D arcade flight!
		var want_spd := max_boost if boosting else (BRAKE_SPD if braking else CRUISE_SPD)
		# Slight natural speed bonus in dives, slight drag in steep climbs
		want_spd -= sin(pitch_ang) * 9.0
		speed = lerpf(speed, clampf(want_spd, BRAKE_SPD, max_boost + 10.0), 1.0 - exp(-2.8 * delta))
		boost_amt = lerpf(boost_amt, 1.0 if boosting else 0.0, 1.0 - exp(-6.0 * delta))

		# Turning & graceful roll banking
		var yaw_in := -mv.x
		heading += yaw_in * YAW_RATE * delta
		var want_bank := clampf(mv.x * 0.88, -0.92, 0.92)
		bank_ang = lerpf(bank_ang, want_bank, 1.0 - exp(-6.5 * delta))

		# Pitch control: pull back (S / Stick Down) to climb, push forward (W / Stick Up) to dive
		# (Honors invert_y setting; auto-levels gently when stick Y is neutral!)
		var py := mv.y
		if bool(Game.settings.get("invert_y", false)):
			py = -py
		if absf(py) > 0.12:
			pitch_ang = clampf(pitch_ang + py * PITCH_RATE * delta, -MAX_PITCH, MAX_PITCH)
		else:
			pitch_ang = lerpf(pitch_ang, 0.0, 1.0 - exp(-1.6 * delta))

		# Soft ceiling cushion
		if global_position.y > MAX_ALT:
			pitch_ang = minf(pitch_ang, -0.18)

		# Stunt motion overlay!
		var vel_dir := Vector3(sin(heading) * cos(pitch_ang), sin(pitch_ang), cos(heading) * cos(pitch_ang)).normalized()
		if stunt == "roll":
			stunt_t += delta
			if stunt_t >= ROLL_DUR:
				stunt = ""
		elif stunt == "loop":
			stunt_t += delta
			var lk := clampf(stunt_t / LOOP_DUR, 0.0, 1.0)
			var loop_ang := lk * TAU
			var fwd_f := Vector3(sin(heading), 0.0, cos(heading))
			vel_dir = (fwd_f * cos(loop_ang) + Vector3.UP * sin(loop_ang)).normalized()
			if stunt_t >= LOOP_DUR:
				stunt = ""

		velocity = vel_dir * speed
		move_and_slide()

		# Forgiving airstrip / island landing!
		if is_on_floor():
			if braking or speed < 26.0 or pitch_ang < 0.25:
				airborne = false
				pitch_ang = 0.0
				bank_ang = 0.0
				stunt = ""
				speed = minf(speed, 16.0)
				Fx.dust(global_position, 8, CREAM, 0.35)
				Sfx.play("land", 0.08, -4.0)
			else:
				# Gentle bounce-off if grazing a roof fast
				global_position.y += 1.2
				pitch_ang = maxf(pitch_ang, 0.22)
		elif get_slide_collision_count() > 0:
			# Gentle cartoon bounce off cliff faces / spires (never crashes/softlocks!)
			var col := get_slide_collision(0)
			var n := col.get_normal()
			if n.y < 0.5:
				global_position += n * 1.4
				var bounce_d := Vector2(n.x, n.z)
				if bounce_d.length() > 0.1:
					heading = lerp_angle(heading, atan2(bounce_d.x, bounce_d.y), 0.45)
				Sfx.play("hit", 0.1, -6.0)
				Game.rumble(0.3, 0.3, 0.1)

		# Ocean skim: splashy mist & automatic upward skim cushion!
		var wy := Ocean.height_at(global_position.x, global_position.z)
		if global_position.y < wy + 1.15:
			global_position.y = wy + 1.15
			pitch_ang = maxf(pitch_ang, 0.16)
			if smoke_t <= 0.0:
				Fx.splash(Vector3(global_position.x, wy + 0.3, global_position.z), false)
				Sfx.play("splash", 0.12, -10.0)

		# Gentle chart-edge turnback so you never fly into infinity
		var min_x := -Game.CELL * 3.0
		var max_x := Game.CELL * 3.0
		var min_z := -Game.CELL * 4.2
		var max_z := Game.CELL * 3.0 + Game.SOUTH
		if global_position.x < min_x or global_position.x > max_x or global_position.z < min_z or global_position.z > max_z:
			var to_c := (Game.cell_center(2, 2) - global_position)
			heading = lerp_angle(heading, atan2(to_c.x, to_c.z), clampf(delta * 2.5, 0.0, 1.0))

	# Twin (or Triple!) nose-mounted machine guns!
	fire_cd = maxf(0.0, fire_cd - delta)
	if firing and fire_cd <= 0.0:
		_fire_guns()

	# Seat Wren cleanly inside the rear pilot cockpit!
	rotation = Vector3(0, heading, 0)
	var seat_local := Vector3(0.0, 1.38, -0.58)
	p.global_position = craft_root.to_global(seat_local)
	p.model.rotation.y = heading
	p.velocity = velocity

	# Engine pitch tracks speed + boost
	if not _eng_player.playing:
		_eng_player.play()
	_eng_player.pitch_scale = clampf(0.72 + (speed / BOOST_SPD) * 0.95 + boost_amt * 0.25, 0.65, 2.0)
	_eng_player.volume_db = -17.0 + clampf(speed / BOOST_SPD, 0.0, 1.0) * 6.0

	# Update compact flight HUD
	var alt_m := maxi(0, int(round(global_position.y)))
	var spd_k := int(round(absf(speed) * 2.2))
	var stunt_lbl := "   ★ BARREL ROLL!" if stunt == "roll" else ("   ★ LOOP-THE-LOOP!" if stunt == "loop" else ("   ⚡ TURBO!" if boost_amt > 0.5 else ""))
	_hud_stats.text = "BARNABY'S BIPLANE   •   ALT %d m   •   SPD %d kt%s" % [alt_m, spd_k, stunt_lbl]


func _fly_autopilot(delta: float) -> void:
	# Captain Barnaby proudly flies & lands safely at auto_target!
	if auto_circle_t > 0.0:
		auto_circle_t -= delta
		heading += 0.95 * delta
		bank_ang = lerpf(bank_ang, -0.55, 1.0 - exp(-5.0 * delta))
		pitch_ang = lerpf(pitch_ang, 0.06, 1.0 - exp(-4.0 * delta))
		speed = lerpf(speed, 32.0, 1.0 - exp(-3.0 * delta))
		var fwd := Vector3(sin(heading), sin(pitch_ang), cos(heading)).normalized()
		global_position += fwd * speed * delta
		rotation = Vector3(0, heading, 0)
		return

	var to := auto_target - global_position
	var dist := to.length()
	if dist < 4.5:
		# Smooth touchdown!
		global_position = auto_target
		heading = auto_yaw
		rotation = Vector3(0, heading, 0)
		pitch_ang = 0.0
		bank_ang = 0.0
		airborne = false
		speed = 0.0
		var was_summon := autopilot == "summon"
		autopilot = ""
		if _eng_player.playing:
			_eng_player.stop()
		Fx.dust(global_position, 8, CREAM, 0.35)
		_play_sfx("bark", 0.06, -2.0)
		if was_summon:
			Game.hud.toast(Game.fmt("Captain Barnaby touched down! Hop in ({interact})!"), 3.0)
		return

	var fly_spd := clampf(dist * 1.4, 18.0, 68.0)
	var dir := to / dist
	var want_yaw := atan2(dir.x, dir.z)
	heading = lerp_angle(heading, want_yaw, 1.0 - exp(-4.5 * delta))
	pitch_ang = lerpf(pitch_ang, clampf(asin(clampf(dir.y, -0.8, 0.8)), -0.65, 0.65), 1.0 - exp(-4.5 * delta))
	bank_ang = lerpf(bank_ang, clampf(angle_difference(heading, want_yaw) * 1.2, -0.65, 0.65), 1.0 - exp(-5.0 * delta))
	speed = fly_spd
	global_position += dir * fly_spd * delta
	rotation = Vector3(0, heading, 0)
	if _eng_player.playing:
		_eng_player.pitch_scale = clampf(0.85 + (fly_spd / 60.0) * 0.7, 0.7, 1.8)


func _animate_craft(delta: float) -> void:
	# Apply pitch, bank, and stunt rotations to craft_root!
	var roll_vis := -bank_ang
	var pitch_vis := -pitch_ang
	if stunt == "roll":
		roll_vis += (stunt_t / ROLL_DUR) * TAU * stunt_dir
	elif stunt == "loop":
		pitch_vis = -(stunt_t / LOOP_DUR) * TAU
	craft_root.rotation = Vector3(pitch_vis, 0.0, roll_vis)

	# Propeller spin + translucent speed blur disc
	var spin_rate := 42.0 if (occupied or autopilot != "") else 0.0
	if occupied or autopilot != "":
		spin_rate += absf(speed) * 1.4 + boost_amt * 28.0
	prop_ang = fmod(prop_ang + spin_rate * delta, TAU)
	prop_node.rotation.z = prop_ang
	if prop_disc and prop_disc.material_override is StandardMaterial3D:
		var pdm := prop_disc.material_override as StandardMaterial3D
		pdm.albedo_color.a = clampf((spin_rate - 18.0) / 55.0, 0.0, 0.42)

	# Control surfaces respond to steering
	if rudder_node:
		rudder_node.rotation.y = lerpf(rudder_node.rotation.y, clampf(bank_ang * 0.5, -0.45, 0.45), 1.0 - exp(-10.0 * delta))
	if elev_node:
		elev_node.rotation.x = lerpf(elev_node.rotation.x, clampf(pitch_ang * 0.55, -0.45, 0.45), 1.0 - exp(-10.0 * delta))
	if boost_flame:
		boost_flame.visible = boost_amt > 0.25 and airborne
		if boost_flame.visible:
			var sc := 0.8 + boost_amt * 0.5 + sin(wind_t * 48.0) * 0.16
			boost_flame.scale = Vector3(1.0, 1.0, sc)

	# Cute Captain Barnaby animation: head leans into turns, floppy ears stream & bounce!
	if beagle_head:
		var head_yaw := clampf(-bank_ang * 0.55, -0.45, 0.45) + (sin(wind_t * 2.2) * 0.14 if not occupied else 0.0)
		var head_pitch := sin(wind_t * 9.0) * 0.06 if occupied else sin(wind_t * 1.8) * 0.05
		beagle_head.rotation = Vector3(head_pitch, head_yaw, bank_ang * 0.28)
		var ear_back := clampf(absf(speed) / 45.0, 0.0, 1.0) * 0.95
		var ear_flap := sin(wind_t * (16.0 if occupied else 3.2)) * (0.28 if occupied else 0.06)
		beagle_ear_l.rotation = Vector3(ear_back + ear_flap, 0.0, 0.25 + ear_back * 0.35)
		beagle_ear_r.rotation = Vector3(ear_back - ear_flap, 0.0, -0.25 - ear_back * 0.35)
	for k in scarf_segs.size():
		var seg: Node3D = scarf_segs[k]
		var spd_k := clampf(absf(speed) / 35.0, 0.2, 1.4)
		seg.rotation.y = sin(wind_t * (14.0 * spd_k) - k * 1.1) * 0.28 * spd_k
		seg.rotation.x = sin(wind_t * (11.0 * spd_k) - k * 0.8) * 0.16 * spd_k

	# Wingtip wind ribbons flutter when flying fast
	var show_rib := airborne and speed > 22.0
	for entry in wing_ribbons:
		var seg: Node3D = entry[0]
		var k: int = entry[2]
		seg.visible = show_rib
		if show_rib:
			seg.rotation.x = sin(wind_t * 18.0 - k * 1.2) * 0.18
			seg.rotation.y = sin(wind_t * 12.0 - k * 0.9) * 0.14

	# Cartoon exhaust puffs while running
	smoke_t -= delta
	if (occupied or autopilot != "") and smoke_t <= 0.0:
		smoke_t = 0.09 if boost_amt > 0.4 else 0.22
		var ex_pos := craft_root.to_global(Vector3(0.65 if randf() < 0.5 else -0.65, 1.42, 0.6))
		Fx.dust(ex_pos, 1, Color("fff3d4") if boost_amt > 0.4 else Color("e8edf5"), 0.24)


func _tick_windsock() -> void:
	if Game.main == null or Game.main.home == null:
		return
	var sock := Game.main.home.get_node_or_null("GullhavenAirstrip/Windsock/SockPivot") as Node3D
	if sock:
		var strip_n := sock.get_parent().get_parent() as Node3D
		var wy: float = atan2(Game.wind_dir.x, Game.wind_dir.y) - (strip_n.global_rotation.y if strip_n else 0.0)
		sock.rotation.y = wy + sin(wind_t * 5.2) * 0.12
		sock.rotation.x = -0.15 + sin(wind_t * 7.4) * 0.06


# =================================================================== machine guns

func _fire_guns() -> void:
	var triple := Game.flag("biplane_blasters")
	fire_cd = 0.085 if triple else 0.115
	_play_sfx("gun", 0.12, -8.0)
	Game.rumble(0.15, 0.12, 0.05)

	var aim_dir := craft_root.global_basis.z.normalized()
	# Generous arcade soft aim-assist toward sky_target nodes ahead of the nose!
	var best_t: Node3D = null
	var best_score := 0.915   # ~24 deg cone
	for t in get_tree().get_nodes_in_group("sky_target"):
		if not is_instance_valid(t) or not (t is Node3D) or not (t as Node3D).visible:
			continue
		if t.get("destroyed") == true:
			continue
		var tp: Vector3 = (t as Node3D).global_position
		var to := tp - global_position
		var d := to.length()
		if d < 4.0 or d > 260.0:
			continue
		var dot := (to / d).dot(aim_dir)
		if dot > best_score:
			best_score = dot
			best_t = t as Node3D
	if best_t != null:
		aim_dir = (best_t.global_position - craft_root.to_global(Vector3(0, 1.85, 2.5))).normalized()

	var muzzles: Array = [Vector3(-0.24, 1.84, 2.65), Vector3(0.24, 1.84, 2.65)]
	if triple:
		muzzles.append(Vector3(0.0, 1.92, 2.75))
	for m in muzzles:
		var sp := craft_root.to_global(m)
		var b := MeshInstance3D.new()
		b.mesh = Toon.box_mesh(Vector3(0.18, 0.18, 1.45))
		var bcol := Color("ffe85c") if not triple else Color("6ef5ff")
		b.material_override = Toon.mat(bcol, false, 2.8)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bullets_root.add_child(b)
		b.global_position = sp
		b.look_at(sp + aim_dir * 10.0, Vector3.UP)
		bullets.append({"node": b, "pos": sp, "vel": aim_dir * (185.0 + speed), "life": 1.65})


## Co-op wing-gunner attack: P2-P8 lob glowing water balloons & fireworks off the wings!
func fire_coop_balloon(from_pos: Vector3, col: Color) -> void:
	_play_sfx("gun", 0.16, -9.0)
	var aim_dir := craft_root.global_basis.z.normalized()
	var best_t: Node3D = null
	var best_score := 0.85
	for t in get_tree().get_nodes_in_group("sky_target"):
		if not is_instance_valid(t) or not (t is Node3D) or not (t as Node3D).visible:
			continue
		if t.get("destroyed") == true:
			continue
		var tp: Vector3 = (t as Node3D).global_position
		var to := tp - from_pos
		var d := to.length()
		if d < 4.0 or d > 260.0:
			continue
		var dot := (to / d).dot(aim_dir)
		if dot > best_score:
			best_score = dot
			best_t = t as Node3D
	if best_t != null:
		aim_dir = (best_t.global_position - from_pos).normalized()
	var b := MeshInstance3D.new()
	b.mesh = Toon.sphere_mesh(0.45, -1.0, 8, 6)
	b.material_override = Toon.mat(col.lightened(0.25), false, 2.4)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bullets_root.add_child(b)
	b.global_position = from_pos
	bullets.append({"node": b, "pos": from_pos, "vel": aim_dir * (145.0 + speed), "life": 1.9})


func _tick_bullets(delta: float) -> void:
	if bullets.is_empty():
		return
	var targets := get_tree().get_nodes_in_group("sky_target")
	var keep: Array = []
	for b in bullets:
		var node: MeshInstance3D = b["node"]
		if not is_instance_valid(node):
			continue
		var pos: Vector3 = b["pos"]
		var vel: Vector3 = b["vel"]
		var next := pos + vel * delta
		var life: float = float(b["life"]) - delta
		var hit_any := false
		# Check aerial carrier / blimp / balloon targets first (generous 4.2 m arcade radius)
		for t in targets:
			if not is_instance_valid(t) or not (t is Node3D) or not (t as Node3D).visible:
				continue
			if t.get("destroyed") == true:
				continue
			var hr: float = float(t.get("hit_radius")) if t.get("hit_radius") != null else 4.2
			if _seg_dist(pos, next, (t as Node3D).global_position) <= hr:
				if t.has_method("on_biplane_hit"):
					t.call("on_biplane_hit", next, 1)
				Fx.sparks(next, Color("ffdd57"), 6)
				hit_any = true
				break
		if not hit_any:
			# World / enemy raycast
			var q := PhysicsRayQueryParameters3D.create(pos, next, 1 | (1 << 3))
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit:
				var c = hit.collider
				if c != null and c.has_method("on_hit"):
					c.call("on_hit", 1, hit.position, "arrow")
				Fx.sparks(hit.position, Color("ffe27a"), 4)
				hit_any = true
		if hit_any or life <= 0.0:
			node.queue_free()
		else:
			b["pos"] = next
			b["life"] = life
			node.global_position = next
			keep.append(b)
	bullets = keep


static func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return a.distance_to(p)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_to(p)


func _forward_flat() -> Vector3:
	return Vector3(sin(heading), 0.0, cos(heading)).normalized()


func _height_above_ground() -> float:
	var wy := Ocean.height_at(global_position.x, global_position.z)
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position - Vector3(0, 60.0, 0), 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var floor_y := wy
	if hit and hit.position.y > floor_y:
		floor_y = hit.position.y
	return global_position.y - floor_y
