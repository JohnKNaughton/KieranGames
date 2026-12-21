extends Node3D
## SKY-ZIP EXPRESS: Giant twin-cable zipline connecting Windmere (hub island, y=2.2 m)
## and Cloudperch Sky Market (floating sky island, y=185 m)!
##   - 6 live ambient commuter NPCs gradually zip up (parachuting onto Cloudperch)
##     and down (bonking into Windmere's landing target) all day long.
##   - Player ride is HILARIOUSLY QUICK (~2.2 s for 185 m!):
##       * UP: Rocket-blasts up the golden cable and CATAPULTS Wren 48 m into the sky
##         above Cloudperch, popping her Hang Glider open so she can glide/parachute
##         down onto any rooftop, plaza, or spire she chooses!
##       * DOWN: Screams straight down the crimson cable and PLUMMETS face-first into
##         Windmere's painted bullseye right on top of a pile of 6 commuter NPCs,
##         sending them flying radially like cartoon bowling pins!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Glider = preload("res://scripts/glider.gd")
const PropsScript = preload("res://scripts/props.gd")

const SKY_Y := 185.0
const GOLD := Color("ffd23f")
const SKY_CYAN := Color("66e8ff")
const CRIMSON := Color("df3b32")
const CREAM := Color("faf1dc")
const WOOD := Color("a5703c")
const DARKWOOD := Color("5d391b")
const BRASS := Color("e4b343")

# World anchor coordinates (computed from cell_center(2, 2))
var wm_center := Vector3.ZERO
var bot_ground := Vector3.ZERO      # Windmere South Meadow station base
var bot_pulley := Vector3.ZERO      # Bottom tower pulley beam
var splat_center := Vector3.ZERO    # Giant red/white target bullseye + NPC pile!
var top_deck := Vector3.ZERO        # Cloudperch South Rim cliff launch deck
var top_pulley := Vector3.ZERO      # Top cliff tower pulley beam
var right_vec := Vector3.RIGHT      # Horizontal axis perpendicular to cable
var cable_up_a := Vector3.ZERO
var cable_up_b := Vector3.ZERO
var cable_dn_a := Vector3.ZERO
var cable_dn_b := Vector3.ZERO

# Animated station pieces
var t := 0.0
var wheels: Array = []              # [Node3D pulley wheel, spin_sign]
var pennants: Array = []            # [Node3D flag, phase]
var player_trolley: Node3D
var dizzy_stars: Node3D
var crater_ring: MeshInstance3D
var crater_t := 0.0

# 6 ambient commuter NPCs gradually zooming up & down all the time!
# Each dict: {node, arm_l, arm_r, leg_l, leg_r, chute, dir, u, spd}
var ambient_riders: Array = []

# 6 target-pile commuter NPCs standing on the Windmere bullseye ready to be bowled over!
# Each dict: {node, arm_l, arm_r, leg_l, leg_r, home, pos, vel, rot_vel, state, timer, bubble, phase}
var pile_npcs: Array = []

# Active player ride state
var riding_player: Node3D = null
var ride_phase := ""                # "" | "zip_up" | "launch_up" | "zip_down" | "plummet_down" | "splat"
var ride_t := 0.0
var launch_p0 := Vector3.ZERO
var launch_p1 := Vector3.ZERO
var shake_t := 0.0
var shake_amp := 0.0
var spark_cd := 0.0

# Procedural cartoon zipline audio (routed to SFX bus)
var _sfx_player: AudioStreamPlayer
var _sfx_wavs: Dictionary = {}

const PILE_SHOUTS := [
	"MY CABBAGES!!",
	"WHOA-OA-OA!!",
	"STRIKE!!",
	"NOT AGAIN!!",
	"10/10 LANDING!",
	"DO IT AGAIN!!",
]


func _ready() -> void:
	name = "SkyZiplineExpress"
	set_meta("no_cull", true)
	add_to_group("chart_marker")

	wm_center = Game.cell_center(2, 2)
	bot_ground = wm_center + Vector3(-24.0, 2.2, 88.0)
	bot_pulley = bot_ground + Vector3(0.0, 8.8, 0.0)
	top_deck = wm_center + Vector3(-14.0, SKY_Y + 1.4, 54.0)
	var flat_dir := Vector3(top_deck.x - bot_ground.x, 0.0, top_deck.z - bot_ground.z).normalized()
	right_vec = flat_dir.cross(Vector3.UP).normalized()
	top_pulley = top_deck + Vector3(0.0, 6.8, 0.0) - flat_dir * 3.4
	# Place the Crash Target Bullseye dead-ahead along the DOWN cable's exit line!
	splat_center = bot_ground - flat_dir * 10.5 + right_vec * 1.15
	# Twin sky cables spaced 1.9 m apart: -right_vec = UP (gold/cyan), +right_vec = DOWN (crimson)
	cable_up_a = bot_pulley - right_vec * 0.95
	cable_up_b = top_pulley - right_vec * 0.95
	cable_dn_a = top_pulley + right_vec * 0.95
	cable_dn_b = bot_pulley + right_vec * 0.95

	_build_bottom_station()
	_build_top_station()
	_build_twin_cables()
	_build_player_fx_nodes()
	_build_ambient_riders()
	_build_pile_npcs()
	_build_audio()


func chart_markers() -> Array:
	return [{"pos": bot_ground, "kind": "star", "color": SKY_CYAN, "label": "Sky-Zip Express (Cloudperch)"}]


# =================================================================== stations & cables

func _build_bottom_station() -> void:
	var st := Node3D.new()
	st.name = "WindmereZipStation"
	st.position = bot_ground
	var yaw := atan2(top_pulley.x - bot_pulley.x, top_pulley.z - bot_pulley.z)
	st.rotation.y = yaw
	add_child(st)

	# Sturdy raised wooden boarding platform + entry steps
	Toon.solid_box(st, Vector3(7.6, 0.85, 6.4), WOOD, Vector3(0, 0.42, 0.4))
	Toon.solid_box(st, Vector3(4.0, 0.42, 2.2), DARKWOOD, Vector3(0, 0.21, -3.4))
	# Tall crimson-and-timber A-frame Sky-Zip Tower (9.2 m tall)
	for sx in [-2.6, 2.6]:
		Toon.solid_box(st, Vector3(0.55, 9.6, 0.55), DARKWOOD, Vector3(sx, 4.8, 0.8), Vector3(0, 0, -sx * 2.2))
		Toon.solid_box(st, Vector3(0.45, 9.6, 0.45), DARKWOOD, Vector3(sx, 4.8, -1.6), Vector3(-11, 0, -sx * 2.2))
	# Top crossbeam + striped carnival roof awning
	Toon.solid_box(st, Vector3(6.8, 0.65, 2.8), WOOD, Vector3(0, 9.2, 0.0))
	for k in 5:
		Toon.box(st, Vector3(1.4, 0.26, 3.6), CRIMSON if k % 2 == 0 else CREAM, Vector3(-2.8 + k * 1.4, 9.8, 0.0), Vector3(-10, 0, 0), false)
	# Twin giant spinning brass flywheel pulleys (+X aligns with -right_vec = GOLD UP cable!)
	for sx in [-0.95, 0.95]:
		var wh := _make_pulley_wheel(1.05, GOLD if sx > 0 else CRIMSON)
		wh.position = Vector3(sx, 8.8, 0.0)
		st.add_child(wh)
		wheels.append([wh, 1.0 if sx > 0 else -1.0])
	# Glowing cyan-gold turbo beacon poles flanking the front boarding steps!
	for sx in [-3.4, 3.4]:
		Toon.cyl(st, 0.14, 0.18, 4.4, DARKWOOD, Vector3(sx, 2.2, -2.5))
		var orb := Toon.ball(st, 0.36, SKY_CYAN if sx > 0 else GOLD, Vector3(sx, 4.65, -2.5), Vector3.ONE, false)
		orb.material_override = Toon.mat(SKY_CYAN if sx > 0 else GOLD, false, 2.2)
	# Hanging golden brass grab-handle directly under the GOLD UP pulley (+0.95)!
	Toon.cyl(st, 0.05, 0.05, 5.2, BRASS, Vector3(0.95, 6.2, 0.0), Vector3.ZERO, false, 6)
	var bar := Toon.cyl(st, 0.10, 0.10, 1.35, GOLD, Vector3(0.95, 3.5, 0.0), Vector3(0, 0, 90), false, 8)
	bar.material_override = Toon.mat(GOLD, false, 1.2)
	Toon.sign_label(st, "SKY-ZIP EXPRESS -> CLOUDPERCH!", Vector3(0, 11.4, 0.0), 48, GOLD)

	# Interactable launch trigger right on the boarding deck!
	var trig := ZipInteract.new()
	trig.name = "ZipUpStation"
	trig.position = Vector3(0.95, 1.4, 0.0)
	trig.prompt_text = "ZIP UP to Cloudperch!"
	trig.interact_radius = 5.2
	trig.on_use = func() -> void: start_player_zip("up")
	st.add_child(trig)

	# --- GIANT PAINTED CRASH TARGET BULLSEYE + HAY BUMPERS + WARNING SIGN! ---
	var tgt := Node3D.new()
	tgt.name = "SplatTargetPad"
	tgt.position = splat_center
	add_child(tgt)
	# Concentric red & white bullseye rings flat on the meadow grass
	var rings := [[5.4, CRIMSON], [4.0, CREAM], [2.7, CRIMSON], [1.4, GOLD]]
	for idx in rings.size():
		var rr: float = rings[idx][0]
		var rc: Color = rings[idx][1]
		var disc := Toon.cyl(tgt, rr, rr, 0.06, rc, Vector3(0, 0.04 + idx * 0.012, 0), Vector3.ZERO, false, 24)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Comical hay-bale bumper ring around the back rim
	for k in 5:
		var a := deg_to_rad(-30.0 + k * 35.0)
		Toon.solid_box(tgt, Vector3(1.8, 0.95, 1.1), Color("e6c153"), Vector3(cos(a) * 6.0, 0.48, sin(a) * 6.0), Vector3(0, -rad_to_deg(a) + 90.0, 0))
	Toon.sign_label(tgt, "CRASH TARGET (HEADS UP!!)", Vector3(0, 3.8, 0), 36, CRIMSON)
	PropsScript.signpost(self, bot_ground + Vector3(-5.8, 0.0, 4.5), "Sky-Zip Express", [
		"WINDMERE <-> CLOUDPERCH SKY-ZIP EXPRESS!",
		"Safety Rating: ZERO STARS (100% FUN!).",
		"Going UP rockets you into the sky over Cloudperch so you can parachute/glide anywhere you want.",
		"Going DOWN plunges straight into the painted bullseye right on top of the commuter crowd. Try for a 6-NPC strike!",
	], 20)


func _build_top_station() -> void:
	var st := Node3D.new()
	st.name = "CloudperchZipStation"
	st.position = top_deck
	# Face straight toward Windmere's bottom station
	var yaw := atan2(bot_pulley.x - top_pulley.x, bot_pulley.z - top_pulley.z)
	st.rotation.y = yaw
	add_child(st)

	# Cantilevered timber sky-pier ending cleanly at z=+2.7 so twin cables drop over pure open sky!
	Toon.solid_box(st, Vector3(7.4, 0.75, 7.0), WOOD, Vector3(0, 0.35, -0.8))
	for sx in [-2.8, 2.8]:
		Toon.cyl(st, 0.22, 0.26, 6.2, DARKWOOD, Vector3(sx, -2.3, 2.4), Vector3(-32, 0, 0), false)
		Toon.solid_box(st, Vector3(0.48, 7.6, 0.48), DARKWOOD, Vector3(sx, 3.8, 2.5))
	# Cantilevered top pulley outrigger beam extending out to z=+3.4 over the abyss!
	for sx in [-2.6, 2.6]:
		Toon.solid_box(st, Vector3(0.38, 0.44, 2.4), DARKWOOD, Vector3(sx, 7.1, 2.9))
	Toon.solid_box(st, Vector3(6.8, 0.58, 2.2), WOOD, Vector3(0, 7.2, 3.4))
	for k in 5:
		Toon.box(st, Vector3(1.4, 0.24, 3.2), SKY_CYAN if k % 2 == 0 else GOLD, Vector3(-2.8 + k * 1.4, 7.75, 3.2), Vector3(12, 0, 0), false)
	# Twin giant spinning brass flywheels (+X aligns with +right_vec = CRIMSON DOWN cable!)
	for sx in [-0.95, 0.95]:
		var wh := _make_pulley_wheel(1.05, CRIMSON if sx > 0 else GOLD)
		wh.position = Vector3(sx, 6.8, 3.4)
		st.add_child(wh)
		wheels.append([wh, 1.0 if sx > 0 else -1.0])
	# Glowing crimson plunge grab-handle directly under the CRIMSON DOWN pulley (+0.95)!
	Toon.cyl(st, 0.05, 0.05, 3.8, BRASS, Vector3(0.95, 4.8, 3.4), Vector3.ZERO, false, 6)
	var bar := Toon.cyl(st, 0.10, 0.10, 1.35, CRIMSON, Vector3(0.95, 2.8, 3.4), Vector3(0, 0, 90), false, 8)
	bar.material_override = Toon.mat(CRIMSON, false, 1.3)
	Toon.sign_label(st, "SKY-ZIP PLUNGE -> WINDMERE!", Vector3(0, 9.2, 3.2), 46, CRIMSON)

	# Interactable plunge trigger right on the launch pier!
	var trig := ZipInteract.new()
	trig.name = "ZipDownStation"
	trig.position = Vector3(0.0, 1.3, 1.8)
	trig.prompt_text = "ZIP DOWN to Windmere!"
	trig.interact_radius = 5.4
	trig.on_use = func() -> void: start_player_zip("down")
	st.add_child(trig)


func _make_pulley_wheel(rad: float, accent: Color) -> Node3D:
	var n := Node3D.new()
	var rim := Toon.add_mesh(n, Toon.torus_mesh(rad * 0.78, rad), BRASS, Vector3.ZERO, Vector3(0, 90, 0), false)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Toon.cyl(n, 0.22, 0.22, 0.42, accent, Vector3.ZERO, Vector3(0, 0, 90), false, 10)
	for k in 4:
		Toon.box(n, Vector3(0.10, rad * 1.75, 0.12), DARKWOOD, Vector3.ZERO, Vector3(k * 45.0, 0, 0), false)
	return n


func _build_twin_cables() -> void:
	# Build both gleaming 185 m braided sky cables + festive fluttering bunting pennants!
	var pairs := [
		[cable_up_a, cable_up_b, GOLD, SKY_CYAN],
		[cable_dn_a, cable_dn_b, CRIMSON, GOLD],
	]
	for pair in pairs:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		var col1: Color = pair[2]
		var col2: Color = pair[3]
		var d := b - a
		var ln := d.length()
		var mid := (a + b) * 0.5
		var wire := MeshInstance3D.new()
		wire.mesh = Toon.cyl_mesh(0.13, 0.13, ln, 8)
		wire.material_override = Toon.mat(col1, false, 0.55)
		wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wire.transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), mid)
		add_child(wire)
		# Crisp dark outline core cable right alongside for unmistakable sky silhouette!
		var core := MeshInstance3D.new()
		core.mesh = Toon.cyl_mesh(0.06, 0.06, ln, 6)
		core.material_override = Toon.mat(Color("242630"), false, 0.0)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), mid + Vector3(0, -0.15, 0))
		add_child(core)
		# Festive pennant flags strung along the wire so players feel the crazy speed!
		for k in range(1, 10):
			var u := float(k) / 10.0
			var fl := Node3D.new()
			fl.position = a.lerp(b, u) + Vector3(0, -0.15, 0)
			add_child(fl)
			var fcol: Color = col2 if k % 2 == 0 else col1
			var fm := Toon.box(fl, Vector3(0.06, 0.65, 1.35), fcol, Vector3(0, -0.32, 0.68), Vector3.ZERO, false)
			fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pennants.append([fl, float(k) * 0.8 + (0.0 if col1 == GOLD else 2.2)])


func _build_player_fx_nodes() -> void:
	# Gleaming rocket-pulley trolley that attaches over Wren's raised hands during player rides
	player_trolley = Node3D.new()
	player_trolley.name = "PlayerZipTrolley"
	Toon.box(player_trolley, Vector3(0.55, 0.42, 0.95), BRASS, Vector3(0, 0.2, 0), Vector3.ZERO, false)
	var glow := Toon.ball(player_trolley, 0.34, SKY_CYAN, Vector3(0, 0.25, -0.45), Vector3(0.9, 0.9, 1.4), false)
	glow.material_override = Toon.mat(SKY_CYAN, false, 2.4)
	Toon.cyl(player_trolley, 0.06, 0.06, 0.9, DARKWOOD, Vector3(0, -0.35, 0), Vector3.ZERO, false, 6)
	Toon.cyl(player_trolley, 0.08, 0.08, 1.1, GOLD, Vector3(0, -0.82, 0), Vector3(0, 0, 90), false, 8)
	player_trolley.visible = false
	add_child(player_trolley)

	# 5 orbiting cartoon golden dizzy-stars for Wren's Windmere splat!
	dizzy_stars = Node3D.new()
	dizzy_stars.name = "SplatDizzyStars"
	for k in 5:
		var a := k * TAU / 5.0
		var st := Toon.ball(dizzy_stars, 0.16, GOLD, Vector3(cos(a) * 0.72, 0.0, sin(a) * 0.72), Vector3(1.2, 0.6, 1.2), false)
		st.material_override = Toon.mat(GOLD, false, 1.9)
	dizzy_stars.visible = false
	add_child(dizzy_stars)

	# Comical cartoon impact crater ring that flashes on the Windmere bullseye when you slam!
	crater_ring = Toon.add_mesh(self, Toon.torus_mesh(1.8, 2.55), Color("5b442b"), splat_center + Vector3(0, 0.16, 0), Vector3.ZERO, false)
	crater_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crater_ring.visible = false


# =================================================================== live commuter NPCs

func _make_commuter_actor(is_bird: bool, outfit_col: Color, hat_col: Color, skin_col: Color) -> Dictionary:
	# Lightweight cel-shaded Wind Waker villager or Cloudperch bird tourist (not in group "npc")
	var root := Node3D.new()
	add_child(root)
	# Body & tunic
	Toon.cyl(root, 0.24, 0.34, 0.78, outfit_col, Vector3(0, 0.78, 0), Vector3.ZERO, true, 10)
	# Head
	var head_col := outfit_col.lightened(0.25) if is_bird else skin_col
	Toon.ball(root, 0.26, head_col, Vector3(0, 1.38, 0))
	for sx in [-0.09, 0.09]:
		Toon.ball(root, 0.042, Color("171316"), Vector3(sx, 1.42, 0.22), Vector3.ONE, false)
	if is_bird:
		Toon.cyl(root, 0.0, 0.11, 0.28, GOLD, Vector3(0, 1.36, 0.30), Vector3(90, 0, 0), false, 6)
		# Cute pilot goggles on bird tourists!
		for sx in [-0.09, 0.09]:
			Toon.cyl(root, 0.06, 0.06, 0.05, SKY_CYAN, Vector3(sx, 1.50, 0.20), Vector3(80, 0, 0), false, 8)
	else:
		# Cute villager hat
		Toon.cyl(root, 0.22, 0.32, 0.22, hat_col, Vector3(0, 1.62, 0), Vector3.ZERO, false, 10)
		Toon.cyl(root, 0.38, 0.38, 0.05, hat_col, Vector3(0, 1.53, 0), Vector3.ZERO, false, 12)
	# Articulated arms & legs (so they grab handles, wave wildly in terror, and kick!)
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.32, 1.08, 0)
	root.add_child(arm_l)
	Toon.cyl(arm_l, 0.07, 0.08, 0.48, outfit_col, Vector3(0, -0.22, 0), Vector3.ZERO, false, 6)
	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.32, 1.08, 0)
	root.add_child(arm_r)
	Toon.cyl(arm_r, 0.07, 0.08, 0.48, outfit_col, Vector3(0, -0.22, 0), Vector3.ZERO, false, 6)
	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.13, 0.40, 0)
	root.add_child(leg_l)
	Toon.cyl(leg_l, 0.08, 0.09, 0.42, DARKWOOD, Vector3(0, -0.20, 0), Vector3.ZERO, false, 6)
	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.13, 0.40, 0)
	root.add_child(leg_r)
	Toon.cyl(leg_r, 0.08, 0.09, 0.42, DARKWOOD, Vector3(0, -0.20, 0), Vector3.ZERO, false, 6)
	# Mini striped parachute umbrella (shown when ambient UP riders float onto Cloudperch!)
	var chute := Node3D.new()
	chute.position = Vector3(0, 1.95, 0)
	Toon.cyl(chute, 0.03, 0.03, 0.9, DARKWOOD, Vector3(0, 0.45, 0), Vector3.ZERO, false, 6)
	Toon.cyl(chute, 0.25, 1.25, 0.55, hat_col, Vector3(0, 0.95, 0), Vector3.ZERO, false, 10)
	Toon.cyl(chute, 0.12, 0.72, 0.57, CREAM, Vector3(0, 0.98, 0), Vector3.ZERO, false, 8)
	chute.visible = false
	root.add_child(chute)
	# Mini trolley handle for wire riders
	var handle := Node3D.new()
	handle.position = Vector3(0, 1.85, 0)
	Toon.cyl(handle, 0.05, 0.05, 0.85, GOLD, Vector3(0, 0, 0), Vector3(0, 0, 90), false, 6)
	Toon.box(handle, Vector3(0.28, 0.24, 0.46), BRASS, Vector3(0, 0.32, 0), Vector3.ZERO, false)
	handle.visible = false
	root.add_child(handle)
	return {"node": root, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r, "chute": chute, "handle": handle}


func _build_ambient_riders() -> void:
	# 6 cheerful commuters continuously zipping UP and DOWN the twin sky cables!
	var defs := [
		[false, Color("3c82dc"), CRIMSON, Color("f3c8a4"), "up", 0.05, 0.072],
		[true,  Color("f0b429"), SKY_CYAN, Color("f0b429"), "up", 0.38, 0.068],
		[false, Color("48a856"), GOLD, Color("d89b72"), "up", 0.71, 0.075],
		[true,  Color("38a6b8"), CRIMSON, Color("38a6b8"), "down", 0.14, 0.078],
		[false, Color("9a58c8"), CREAM, Color("f5cfa8"), "down", 0.48, 0.082],
		[true,  Color("e05648"), GOLD, Color("e05648"), "down", 0.81, 0.074],
	]
	for d in defs:
		var a := _make_commuter_actor(bool(d[0]), d[1], d[2], d[3])
		a["dir"] = str(d[4])
		a["u"] = float(d[5])
		a["spd"] = float(d[6])
		a["bonked"] = false
		ambient_riders.append(a)


func _build_pile_npcs() -> void:
	# 6 hilarious Windmere & Avian commuters loitering right on the Crash Target bullseye!
	var defs := [
		[false, Color("3f7ad8"), Color("e8b93a"), Color("f3c8a4"), Vector3(-1.8, 0, -1.4)],
		[false, Color("d94f48"), Color("faf1dc"), Color("c88b62"), Vector3(1.6, 0, -1.6)],
		[true,  Color("2eb5b0"), Color("ffd23f"), Color("2eb5b0"), Vector3(-2.3, 0, 1.3)],
		[false, Color("50ad4c"), Color("8e5bb5"), Color("f6d2b0"), Vector3(2.2, 0, 1.1)],
		[true,  Color("f09a2b"), Color("66e8ff"), Color("f09a2b"), Vector3(0.0, 0, -2.4)],
		[false, Color("8e5bb5"), Color("df3b32"), Color("e6b08a"), Vector3(0.3, 0, 2.2)],
	]
	for idx in defs.size():
		var d: Array = defs[idx]
		var a := _make_commuter_actor(bool(d[0]), d[1], d[2], d[3])
		var home: Vector3 = splat_center + d[4]
		var n: Node3D = a["node"]
		n.position = home
		n.rotation.y = atan2(-d[4].x, -d[4].z)
		var bub := Toon.sign_label(n, PILE_SHOUTS[idx % PILE_SHOUTS.size()], Vector3(0, 2.45, 0), 34, GOLD)
		bub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bub.visible = false
		a["home"] = home
		a["pos"] = home
		a["vel"] = Vector3.ZERO
		a["rot_vel"] = Vector3.ZERO
		a["state"] = "idle"       # idle | flying | dizzy | return
		a["timer"] = 0.0
		a["bubble"] = bub
		a["phase"] = float(idx) * 1.15
		pile_npcs.append(a)


# =================================================================== procedural SFX

func _build_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX"
	add_child(_sfx_player)
	_sfx_wavs["zip_up"] = _synth_zip(true)
	_sfx_wavs["zip_down"] = _synth_zip(false)
	_sfx_wavs["catapult"] = _synth_catapult()
	_sfx_wavs["splat"] = _synth_splat()


func _play_sfx(key: String, vol_db: float = -3.0) -> void:
	if _sfx_player == null or not _sfx_wavs.has(key):
		return
	_sfx_player.stream = _sfx_wavs[key]
	_sfx_player.volume_db = vol_db
	_sfx_player.pitch_scale = randf_range(0.97, 1.03)
	_sfx_player.play()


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


func _synth_zip(going_up: bool) -> AudioStreamWAV:
	# Hilarious rising/falling pulley whir + cartoon wind rush + metallic wire zing!
	var sr := 22050
	var dur := 2.25 if going_up else 2.05
	var n := int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201 if going_up else 4202
	var lp := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := lerpf(260.0, 1420.0, pow(u, 1.3)) if going_up else lerpf(1350.0, 220.0, pow(u, 1.25))
		ph += TAU * f / sr
		ph2 += TAU * (f * 2.03) / sr
		lp += 0.16 * (rng.randf_range(-1.0, 1.0) - lp)
		var env := minf(1.0, u * 18.0) * minf(1.0, (1.0 - u) * 12.0)
		var whir := sin(ph) * 0.28 + sin(ph2) * 0.12
		var wind := lp * (0.22 + 0.35 * u)
		out[i] = clampf((whir + wind) * env * 0.85, -0.95, 0.95)
	return _pcm_wav(out, sr)


func _synth_catapult() -> AudioStreamWAV:
	# Big springy cartoon BOING-WHOOSH launching Wren above Cloudperch!
	var sr := 22050
	var n := int(sr * 0.72)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4203
	var lp := 0.0
	for i in n:
		var tt := float(i) / sr
		var f := 180.0 + 620.0 * minf(1.0, tt * 3.8) + 45.0 * sin(tt * 55.0)
		ph += TAU * f / sr
		lp += 0.24 * (rng.randf_range(-1.0, 1.0) - lp)
		var boing := sin(ph) * exp(-tt * 4.5) * 0.65
		var whoosh := lp * exp(-tt * 3.2) * 0.45
		out[i] = clampf(boing + whoosh, -0.95, 0.95)
	return _pcm_wav(out, sr)


func _synth_splat() -> AudioStreamWAV:
	# Massive slapstick ground THUD + cartoon bowling-pin clatter + comical spring boing!
	var sr := 22050
	var n := int(sr * 0.95)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var ph_b := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4204
	var lp := 0.0
	for i in n:
		var tt := float(i) / sr
		# Heavy bass pancake thud
		var f0 := 115.0 * exp(-tt * 14.0) + 36.0
		ph += TAU * f0 / sr
		var thud := sin(ph) * exp(-tt * 7.5) * 0.80
		# Bowling-pin wooden knock clatter (staggered little pops at 0.05..0.42s)
		var pins := 0.0
		for k in 6:
			var pt := tt - (0.04 + float(k) * 0.055)
			if pt > 0.0 and pt < 0.08:
				var pf := 640.0 + float(k) * 145.0
				pins += sin(TAU * pf * pt) * exp(-pt * 48.0) * 0.26
		# Comical wobbling spring boing tail
		var bt := maxf(0.0, tt - 0.14)
		var fb := 170.0 + 190.0 * minf(1.0, bt * 4.0) + 32.0 * sin(bt * 44.0)
		ph_b += TAU * fb / sr
		var boing := (sin(ph_b) * exp(-bt * 4.2) * 0.34) if tt > 0.14 else 0.0
		lp += 0.35 * (rng.randf_range(-1.0, 1.0) - lp)
		var crunch := lp * exp(-tt * 16.0) * 0.55
		out[i] = clampf(thud + crunch + pins + boing, -0.95, 0.95)
	return _pcm_wav(out, sr)


# =================================================================== start & drive player ride

func start_player_zip(dir: String) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	if riding_player != null or p.get("plane_ref") != null or p.in_boat or p.riding != null:
		return
	# Stow glider cleanly if active
	if p.glider != null and is_instance_valid(p.glider) and p.glider.worn:
		p.glider.stow("zip")
	riding_player = p
	p.zip_ref = self
	p.velocity = Vector3.ZERO
	p.state = "cutscene"
	ride_t = 0.0
	spark_cd = 0.0
	player_trolley.visible = true
	if dir == "up":
		ride_phase = "zip_up"
		_play_sfx("zip_up", -2.0)
		Game.hud.toast("WHOOOOOOSH!! Hold on tight!!", 2.0)
	else:
		ride_phase = "zip_down"
		_play_sfx("zip_down", -2.0)
		Game.hud.toast("INCOMING BELOW!! BRACE FOR IMPACT!!", 2.0)
	Fx.sparks(p.global_position + Vector3(0, 1.5, 0), GOLD if dir == "up" else CRIMSON, 10)


## Called every physics frame from player.gd when p.zip_ref == self.
func drive_player(p: CharacterBody3D, delta: float) -> void:
	ride_t += delta
	match ride_phase:
		"zip_up":
			var dur := 2.25
			var k := clampf(ride_t / dur, 0.0, 1.0)
			# Rocket-fast cubic-ish acceleration straight up to the clouds!
			var u := pow(k, 1.38)
			var wire_p := cable_up_a.lerp(cable_up_b, u)
			var fwd := (cable_up_b - cable_up_a).normalized()
			var yaw := atan2(fwd.x, fwd.z)
			player_trolley.global_position = wire_p
			player_trolley.rotation.y = yaw
			p.global_position = wire_p + Vector3(0, -2.35, 0)
			p.model.rotation.y = yaw
			p.body_pivot.rotation = Vector3(-0.22 * (0.4 + k), 0, sin(t * 24.0) * 0.08)
			p.arm_l.rotation = Vector3(-2.95, 0, 0.14)
			p.arm_r.rotation = Vector3(-2.95, 0, -0.14)
			p.leg_l.rotation = Vector3(0.45 + sin(t * 32.0) * 0.45, 0, 0)
			p.leg_r.rotation = Vector3(0.45 - sin(t * 32.0) * 0.45, 0, 0)
			if Game.rig:
				Game.rig.yaw = lerp_angle(Game.rig.yaw, yaw + PI, clampf(delta * 5.0, 0.0, 1.0))
				Game.rig.pitch = lerpf(Game.rig.pitch, 0.28, clampf(delta * 4.5, 0.0, 1.0))
				Game.rig.cam.fov = lerpf(Game.rig.cam.fov, 70.0 + 18.0 * k, clampf(delta * 6.0, 0.0, 1.0))
			spark_cd -= delta
			if spark_cd <= 0.0:
				spark_cd = 0.045
				Fx.sparks(wire_p, SKY_CYAN if int(ride_t * 20.0) % 2 == 0 else GOLD, 3)
			if k >= 1.0:
				# CATAPULT STRAIGHT UP INTO THE SKY ABOVE CLOUDPERCH!
				ride_phase = "launch_up"
				ride_t = 0.0
				player_trolley.visible = false
				launch_p0 = p.global_position
				# Aim high over Feather Plaza so player has panoramic choice of where to land!
				launch_p1 = wm_center + Vector3(-2.0, SKY_Y + 50.0, 22.0)
				_play_sfx("catapult", -1.5)
				Fx.sparks(wire_p, GOLD, 16)
				Fx.dust(wire_p, 8, Color("ffffff"), 0.7)

		"launch_up":
			var dur := 0.58
			var k := clampf(ride_t / dur, 0.0, 1.0)
			var pos := launch_p0.lerp(launch_p1, k) + Vector3(0, sin(k * PI) * 14.0, 0)
			p.global_position = pos
			var inward := Vector3(launch_p1.x - launch_p0.x, 0.0, launch_p1.z - launch_p0.z).normalized()
			var yaw := atan2(inward.x, inward.z)
			p.model.rotation.y = yaw
			# Celebratory mid-air flip on the way up!
			p.body_pivot.rotation = Vector3(k * TAU, 0, 0)
			p.arm_l.rotation = Vector3(-2.2, 0, -0.5)
			p.arm_r.rotation = Vector3(-2.2, 0, 0.5)
			if Game.rig:
				Game.rig.yaw = lerp_angle(Game.rig.yaw, yaw + PI, clampf(delta * 5.0, 0.0, 1.0))
				Game.rig.pitch = lerpf(Game.rig.pitch, -0.26, clampf(delta * 5.0, 0.0, 1.0))
				Game.rig.cam.fov = lerpf(Game.rig.cam.fov, 76.0, clampf(delta * 6.0, 0.0, 1.0))
			if k >= 1.0:
				_finish_up_into_glider(p, inward)

		"zip_down":
			var dur := 2.00
			var k := clampf(ride_t / dur, 0.0, 1.0)
			var u := pow(k, 1.48)
			var wire_p := cable_dn_a.lerp(cable_dn_b, u)
			var fwd := (cable_dn_b - cable_dn_a).normalized()
			var yaw := atan2(fwd.x, fwd.z)
			player_trolley.global_position = wire_p
			player_trolley.rotation.y = yaw
			p.global_position = wire_p + Vector3(0, -2.35, 0)
			p.model.rotation.y = yaw
			p.body_pivot.rotation = Vector3(0.32 * (0.4 + k), 0, sin(t * 28.0) * 0.14)
			p.arm_l.rotation = Vector3(-2.95, 0, 0.14)
			p.arm_r.rotation = Vector3(-2.95, 0, -0.14)
			p.leg_l.rotation = Vector3(-0.55 + sin(t * 36.0) * 0.55, 0, 0)
			p.leg_r.rotation = Vector3(-0.55 - sin(t * 36.0) * 0.55, 0, 0)
			if Game.rig:
				Game.rig.yaw = lerp_angle(Game.rig.yaw, yaw + PI, clampf(delta * 5.5, 0.0, 1.0))
				Game.rig.pitch = lerpf(Game.rig.pitch, -0.62, clampf(delta * 4.5, 0.0, 1.0))
				Game.rig.cam.fov = lerpf(Game.rig.cam.fov, 70.0 + 20.0 * k, clampf(delta * 6.0, 0.0, 1.0))
			spark_cd -= delta
			if spark_cd <= 0.0:
				spark_cd = 0.04
				Fx.sparks(wire_p, CRIMSON if int(ride_t * 24.0) % 2 == 0 else GOLD, 4)
			if k >= 1.0:
				ride_phase = "plummet_down"
				ride_t = 0.0
				player_trolley.visible = false
				launch_p0 = p.global_position
				launch_p1 = splat_center + Vector3(0, 0.12, 0)
				Fx.sparks(wire_p, CRIMSON, 12)

		"plummet_down":
			var dur := 0.26
			var k := clampf(ride_t / dur, 0.0, 1.0)
			var pos := launch_p0.lerp(launch_p1, k) + Vector3(0, sin(k * PI) * 2.4, 0)
			p.global_position = pos
			# Head-first tumbling plummet straight into the NPC pile!
			p.body_pivot.rotation = Vector3(lerpf(0.5, 1.48, k), 0, sin(k * PI * 2.0) * 0.35)
			p.arm_l.rotation = Vector3(-2.4, 0, -0.8)
			p.arm_r.rotation = Vector3(-2.4, 0, 0.8)
			if k >= 1.0:
				_trigger_splat_impact(p)

		"splat":
			var dur := 1.15
			var k := clampf(ride_t / dur, 0.0, 1.0)
			p.global_position = splat_center + Vector3(0, 0.08, 0)
			# Hilarious cartoon pancake-squash elastic rebound on the grass!
			var sq := exp(-ride_t * 4.5) * cos(ride_t * 18.0)
			p.model.scale = Vector3(1.0 + 0.42 * sq, maxf(0.32, 1.0 - 0.62 * sq), 1.0 + 0.42 * sq)
			p.body_pivot.rotation = Vector3(1.48 * (1.0 - smoothstep(0.75, 1.0, k)), 0, 0)
			p.arm_l.rotation = Vector3(-0.3, 0, -1.25)
			p.arm_r.rotation = Vector3(-0.3, 0, 1.25)
			p.leg_l.rotation = Vector3(0.25, 0, -0.22)
			p.leg_r.rotation = Vector3(0.25, 0, 0.22)
			dizzy_stars.visible = k < 0.85
			dizzy_stars.global_position = splat_center + Vector3(0, 1.15, 0)
			dizzy_stars.rotation.y += delta * 6.5
			if Game.rig:
				Game.rig.cam.fov = lerpf(Game.rig.cam.fov, 70.0, clampf(delta * 5.0, 0.0, 1.0))
			if k >= 1.0:
				_finish_down_splat(p)


func _finish_up_into_glider(p: CharacterBody3D, inward: Vector3) -> void:
	_reset_player_pose(p)
	p.zip_ref = null
	riding_player = null
	ride_phase = ""
	if Game.rig:
		Game.rig.cam.fov = 70.0
	Game.set_flag(Glider.FLAG)
	var g = Glider.attach(p)
	if g != null:
		g.launch(inward, 17.5)
	# Co-op friends pop matching hang gliders right beside Wren!
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h.has_method("eject_from_plane"):
			var off := Vector3(randf_range(-3.0, 3.0), randf_range(-1.0, 1.5), randf_range(-3.0, 3.0))
			(h as Node3D).global_position = p.global_position + off
			h.call("eject_from_plane", inward, 16.0)
	Game.hud.toast("WHEEEE!! Parachute/glide down anywhere on Cloudperch Sky Market!", 3.6)


func _trigger_splat_impact(p: CharacterBody3D) -> void:
	ride_phase = "splat"
	ride_t = 0.0
	_play_sfx("splat", -1.0)
	shake_t = 0.42
	shake_amp = 0.55
	crater_ring.visible = true
	crater_ring.scale = Vector3.ONE
	crater_t = 4.2
	Fx.dust(splat_center, 18, Color("efe0c2"), 0.85)
	Fx.sparks(splat_center + Vector3(0, 0.65, 0), GOLD, 16)
	Fx.sparks(splat_center + Vector3(0, 0.55, 0), CRIMSON, 10)
	# BOWL OVER ALL 6 COMMUTER NPCs IN THE TARGET PILE!!
	var bowled := _scatter_pile_npcs(splat_center, 1.0)
	var splats := int(Game.flags.get("sky_zip_splats", 0)) + 1
	Game.flags["sky_zip_splats"] = splats
	Game.hud.toast("SPLAT!! Direct hit — bowled over %d/6 Windmere commuters! (Splats: %d)" % [bowled, splats], 3.8)
	# Teleport co-op helpers cleanly nearby on the grass!
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h is Node3D:
			var a := randf() * TAU
			(h as Node3D).global_position = splat_center + Vector3(cos(a) * 5.2, 0.5, sin(a) * 5.2)


func _finish_down_splat(p: CharacterBody3D) -> void:
	_reset_player_pose(p)
	dizzy_stars.visible = false
	p.zip_ref = null
	p.state = "normal"
	p.velocity = Vector3(0, 5.2, 0)
	p.last_safe = splat_center + Vector3(0, 0.5, 0)
	riding_player = null
	ride_phase = ""
	if Game.rig:
		Game.rig.cam.fov = 70.0


func _reset_player_pose(p: CharacterBody3D) -> void:
	p.model.scale = Vector3.ONE
	p.body_pivot.rotation = Vector3.ZERO
	p.arm_l.rotation = Vector3.ZERO
	p.arm_r.rotation = Vector3.ZERO
	p.leg_l.rotation = Vector3.ZERO
	p.leg_r.rotation = Vector3.ZERO


func _scatter_pile_npcs(epicenter: Vector3, power: float) -> int:
	var count := 0
	for idx in pile_npcs.size():
		var npc: Dictionary = pile_npcs[idx]
		var n: Node3D = npc["node"]
		var off: Vector3 = n.position - epicenter
		off.y = 0.0
		if off.length() < 0.2:
			var a := float(idx) * TAU / 6.0
			off = Vector3(cos(a), 0, sin(a))
		else:
			off = off.normalized()
		npc["vel"] = off * randf_range(9.5, 14.5) * power + Vector3(0, randf_range(8.5, 13.0) * power, 0)
		npc["rot_vel"] = Vector3(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0), randf_range(-10.0, 10.0))
		npc["state"] = "flying"
		npc["timer"] = 0.0
		var bub: Node3D = npc["bubble"]
		bub.visible = true
		count += 1
	return count


# =================================================================== process (ambient NPCs, pulleys & pile recovery)

func _process(delta: float) -> void:
	t += delta
	# Spin station pulley flywheels (extra fast during player rides!)
	var w_spd := 18.0 if ride_phase in ["zip_up", "zip_down"] else 3.2
	for w in wheels:
		(w[0] as Node3D).rotation.x += delta * w_spd * float(w[1])
	# Flutter cable pennants in the high sky wind
	for pn in pennants:
		(pn[0] as Node3D).rotation.y = sin(t * 4.5 + float(pn[1])) * 0.35
	# Fade splat crater ring over time
	if crater_t > 0.0:
		crater_t -= delta
		if crater_t <= 0.0:
			crater_ring.visible = false
		else:
			var sc := lerpf(1.25, 1.0, clampf(crater_t / 4.2, 0.0, 1.0))
			crater_ring.scale = Vector3(sc, clampf(crater_t, 0.0, 1.0), sc)
	# Damped camera impact shake after Windmere splat!
	if shake_t > 0.0 and Game.rig and Game.rig.cam:
		shake_t -= delta
		if shake_t <= 0.0:
			Game.rig.cam.h_offset = 0.0
			Game.rig.cam.v_offset = 0.0
		else:
			var a := shake_amp * (shake_t / 0.42)
			Game.rig.cam.h_offset = sin(t * 75.0) * a
			Game.rig.cam.v_offset = cos(t * 92.0) * a * 0.8

	_tick_ambient_riders(delta)
	_tick_pile_npcs(delta)


func _tick_ambient_riders(delta: float) -> void:
	# Only animate finely when player is reasonably close to cell (2,2) (Windmere or Cloudperch)
	var p = Game.player
	if p != null and is_instance_valid(p):
		var dx := Vector2((p as Node3D).global_position.x - wm_center.x, (p as Node3D).global_position.z - wm_center.z).length()
		if dx > 420.0:
			return
	for a in ambient_riders:
		var u: float = float(a["u"]) + delta * float(a["spd"])
		if u >= 1.0:
			u -= 1.0
			a["bonked"] = false
		a["u"] = u
		var n: Node3D = a["node"]
		var al: Node3D = a["arm_l"]
		var ar: Node3D = a["arm_r"]
		var ll: Node3D = a["leg_l"]
		var lr: Node3D = a["leg_r"]
		var chute: Node3D = a["chute"]
		var handle: Node3D = a["handle"]
		if str(a["dir"]) == "up":
			if u < 0.78:
				var k := u / 0.78
				var wp := cable_up_a.lerp(cable_up_b, k)
				var fwd := (cable_up_b - cable_up_a).normalized()
				n.position = wp + Vector3(0, -1.95, 0)
				n.rotation = Vector3(-0.18, atan2(fwd.x, fwd.z), 0)
				al.rotation = Vector3(-2.9, 0, 0.12)
				ar.rotation = Vector3(-2.9, 0, -0.12)
				ll.rotation = Vector3(sin(t * 14.0 + u * 20.0) * 0.4, 0, 0)
				lr.rotation = Vector3(-sin(t * 14.0 + u * 20.0) * 0.4, 0, 0)
				chute.visible = false
				handle.visible = true
			else:
				# Pop up & float down onto Cloudperch under a cute striped mini-parachute!
				var k := (u - 0.78) / 0.22
				var p0 := cable_up_b + Vector3(0, 10.0, 0)
				var p1 := top_deck + Vector3(sin(u * 30.0) * 6.0, 0.0, -10.0)
				n.position = p0.lerp(p1, k) + Vector3(0, sin(k * PI) * 8.0, 0)
				n.rotation = Vector3(0, t * 1.4, sin(t * 4.0) * 0.14)
				al.rotation = Vector3(-2.6, 0, 0)
				ar.rotation = Vector3(-2.6, 0, 0)
				ll.rotation = Vector3(0.15, 0, 0)
				lr.rotation = Vector3(-0.15, 0, 0)
				chute.visible = true
				handle.visible = false
		else:
			if u < 0.78:
				var k := u / 0.78
				var wp := cable_dn_a.lerp(cable_dn_b, k)
				var fwd := (cable_dn_b - cable_dn_a).normalized()
				n.position = wp + Vector3(0, -1.95, 0)
				n.rotation = Vector3(0.24, atan2(fwd.x, fwd.z), sin(t * 12.0 + u * 15.0) * 0.12)
				al.rotation = Vector3(-2.9, 0, 0.15)
				ar.rotation = Vector3(-2.9, 0, -0.15)
				ll.rotation = Vector3(-0.4 + sin(t * 18.0) * 0.45, 0, 0)
				lr.rotation = Vector3(-0.4 - sin(t * 18.0) * 0.45, 0, 0)
				chute.visible = false
				handle.visible = true
			elif u < 0.88:
				# Ballistic dive right into the Windmere bullseye!
				var k := (u - 0.78) / 0.10
				var p0 := cable_dn_b + Vector3(0, -1.95, 0)
				n.position = p0.lerp(splat_center + Vector3(0, 0.15, 0), k) + Vector3(0, sin(k * PI) * 2.2, 0)
				n.rotation = Vector3(lerpf(0.3, 1.5, k), 0, 0)
				al.rotation = Vector3(-2.2, 0, -0.7)
				ar.rotation = Vector3(-2.2, 0, 0.7)
				chute.visible = false
				handle.visible = false
			else:
				# Comical faceplant puff then bounce upright!
				if not bool(a["bonked"]):
					a["bonked"] = true
					if p != null and is_instance_valid(p) and (p as Node3D).global_position.distance_to(splat_center) < 65.0:
						Fx.dust(splat_center, 4, Color("efe0c2"), 0.4)
				var k := (u - 0.88) / 0.12
				n.position = splat_center + Vector3(0, 0.08, 0)
				n.rotation = Vector3(1.5 * (1.0 - smoothstep(0.45, 1.0, k)), 0, 0)
				chute.visible = false
				handle.visible = false


func _tick_pile_npcs(delta: float) -> void:
	for npc in pile_npcs:
		var n: Node3D = npc["node"]
		var al: Node3D = npc["arm_l"]
		var ar: Node3D = npc["arm_r"]
		var ll: Node3D = npc["leg_l"]
		var lr: Node3D = npc["leg_r"]
		var bub: Node3D = npc["bubble"]
		var ph: float = float(npc["phase"])
		match str(npc["state"]):
			"idle":
				var home: Vector3 = npc["home"]
				n.position = home + Vector3(0, absf(sin(t * 2.6 + ph)) * 0.10, 0)
				n.rotation = Vector3(0, atan2(splat_center.x - home.x, splat_center.z - home.z) + sin(t * 1.1 + ph) * 0.25, 0)
				al.rotation = Vector3(sin(t * 2.2 + ph) * 0.25, 0, -0.15)
				ar.rotation = Vector3(-sin(t * 2.2 + ph) * 0.25, 0, 0.15)
				ll.rotation = Vector3.ZERO
				lr.rotation = Vector3.ZERO
				bub.visible = false
			"flying":
				var v: Vector3 = npc["vel"]
				v.y -= 26.0 * delta
				var pos: Vector3 = npc["pos"] + v * delta
				var rv: Vector3 = npc["rot_vel"]
				n.rotation += rv * delta
				# Flail limbs wildly while airborne!
				al.rotation = Vector3(-2.4 + sin(t * 26.0 + ph) * 0.8, 0, -0.8)
				ar.rotation = Vector3(-2.4 - sin(t * 26.0 + ph) * 0.8, 0, 0.8)
				ll.rotation = Vector3(sin(t * 24.0 + ph) * 0.9, 0, 0)
				lr.rotation = Vector3(-sin(t * 24.0 + ph) * 0.9, 0, 0)
				if pos.y <= bot_ground.y:
					pos.y = bot_ground.y
					if absf(v.y) > 4.5:
						v.y = -v.y * 0.36
						v.x *= 0.65
						v.z *= 0.65
						Fx.dust(pos, 3, Color("efe0c2"), 0.35)
					else:
						v = Vector3.ZERO
						npc["state"] = "dizzy"
						npc["timer"] = 1.85
						n.rotation = Vector3(1.45, n.rotation.y, 0)
				npc["vel"] = v
				npc["pos"] = pos
				n.position = pos
			"dizzy":
				var tm: float = float(npc["timer"]) - delta
				npc["timer"] = tm
				# Wiggle legs flat on the meadow grass
				ll.rotation = Vector3(sin(t * 14.0 + ph) * 0.35, 0, 0)
				lr.rotation = Vector3(-sin(t * 14.0 + ph) * 0.35, 0, 0)
				if tm <= 0.0:
					npc["state"] = "return"
					bub.visible = false
			"return":
				var home: Vector3 = npc["home"]
				var pos: Vector3 = npc["pos"]
				var to_h := home - pos
				to_h.y = 0.0
				if to_h.length() < 0.35:
					npc["pos"] = home
					n.position = home
					npc["state"] = "idle"
				else:
					var d := to_h.normalized()
					pos += d * 4.8 * delta
					pos.y = bot_ground.y
					npc["pos"] = pos
					n.position = pos + Vector3(0, absf(sin(t * 11.0 + ph)) * 0.14, 0)
					n.rotation = Vector3(0, atan2(d.x, d.z), 0)
					ll.rotation = Vector3(sin(t * 11.0 + ph) * 0.55, 0, 0)
					lr.rotation = Vector3(-sin(t * 11.0 + ph) * 0.55, 0, 0)
					al.rotation = Vector3(-sin(t * 11.0 + ph) * 0.45, 0, 0)
					ar.rotation = Vector3(sin(t * 11.0 + ph) * 0.45, 0, 0)


# =================================================================== interactable station proxy

class ZipInteract extends Node3D:
	var prompt_text := "Ride Sky-Zip!"
	var interact_radius := 5.0
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Zip")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()
