extends Node3D
## GOOBER KART / JET-SKI GRAND PRIX:
##   - Floating checkered-flag GP Marina just south of Windmere (open sea between
##     Windmere, Dolphin Disco Isle, Spike Sands, and Tollbooth Isle!).
##   - Sleek cartoon Turbo Jet-Skis for Free-Roam ocean stunting OR the full 2-Lap
##     12-Gate Grand Prix with floating stunt ramps (mid-air 360 tricks!), spinning
##     Mystery Item Crates (Turbo Chili Pepper, Rubber Duck Mine, Mega Bubble Shield),
##     3 goofy AI rival racers, co-op wing-skis for P2-P8, and original surf-rock music!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Story = preload("res://scripts/story.gd")

const GP_YELLOW := Color("ffd426")
const GP_CYAN := Color("3ce8ff")
const GP_RED := Color("eb3832")
const GP_PURP := Color("9b52e0")
const CREAM := Color("faf2df")
const DARK := Color("1e222e")
const WOOD := Color("9c693a")

var wm_center := Vector3.ZERO
var marina_pos := Vector3.ZERO
var ski_home := Vector3.ZERO

# 12-Gate ocean stunt circuit waypoints (world positions on open sea!)
var gate_pts: Array = []            # Array[Vector3]
var gate_nodes: Array = []          # Array[Node3D]
var ramp_defs: Array = []           # [{pos, dir, node}]
var item_boxes: Array = []          # [{pos, node, respawn}]
var duck_mines: Array = []          # [{pos, node, life}]
var rivals: Array = []              # [{name, node, progress, spd, spin_t, col}]
var next_beacon: Node3D

# Player Turbo Jet-Ski state (read by camera_rig.gd "vehicle" mode)
var ski_node: Node3D
var ski_flame: Node3D
var occupied := false
var cam_heading := 0.0
var cam_speed := 0.0
var cam_len := 10.5
var cam_fov := 76.0
var cam_pitch := -0.22
var ski_vel := Vector3.ZERO
var ski_y_off := 0.0
var ski_vy := 0.0
var flip_t := 0.0
var boost_t := 0.0
var shield_t := 0.0
var spinout_t := 0.0
var held_item := ""                 # "" | "chili" | "duck_mine" | "shield"
var spray_cd := 0.0
var t := 0.0

# Grand Prix Race state
var racing := false
var race_lap := 1
const TOTAL_LAPS := 2
var race_gate := 0
var race_time := 0.0
var player_progress := 0.0

# HUD & Audio
var _hud: CanvasLayer
var _hud_top: Label
var _hud_bot: Label
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}


func _ready() -> void:
	name = "GooberGrandPrix"
	set_meta("no_cull", true)
	add_to_group("chart_marker")
	wm_center = Game.cell_center(2, 2)
	marina_pos = wm_center + Vector3(8.0, 0.25, 158.0)
	ski_home = marina_pos + Vector3(0.0, 0.1, 8.0)

	_compute_circuit_points()
	_build_marina_and_gates()
	_build_player_jetski()
	_build_rivals()
	_build_hud()
	_build_audio_and_music()


func _exit_tree() -> void:
	if _hud and is_instance_valid(_hud):
		_hud.queue_free()


func chart_markers() -> Array:
	return [{"pos": marina_pos, "kind": "star", "color": GP_RED, "label": "Goober GP Jet-Ski Race"}]


func _compute_circuit_points() -> void:
	# Clean sweeping 12-gate open-water figure around the southern central sea
	# (weaving smoothly between Windmere (2,2), Dolphin Disco (2,3), Spike Sands (1,3) & Tollbooth (3,3)!)
	var c := wm_center + Vector3(8.0, 0.0, 233.0)
	var offs := [
		Vector3(0, 0, -75),     # 0: Start/Finish arch cleanly in open water south of Windmere
		Vector3(95, 0, -60),    # 1: SE speed stretch toward Tollbooth channel
		Vector3(165, 0, -10),   # 2: East sweeping turn
		Vector3(185, 0, 75),    # 3: Outer Tollbooth buoy hairpin
		Vector3(135, 0, 145),   # 4: South-East boost straight
		Vector3(55, 0, 170),    # 5: Past Dolphin Disco Isle south channel
		Vector3(-35, 0, 165),   # 6: Disco-to-Spike Sands stunt jump!
		Vector3(-125, 0, 140),  # 7: Spike Sands sunny corner
		Vector3(-180, 0, 75),   # 8: West sweeping curve
		Vector3(-165, 0, -15),  # 9: Northbound turbo straight
		Vector3(-115, 0, -68),  # 10: Final S-bend toward Windmere harbor
		Vector3(-55, 0, -78),   # 11: Home-stretch chicane!
	]
	gate_pts.clear()
	for o in offs:
		gate_pts.append(c + o)


# =================================================================== marina, circuit gates, ramps & items

func _build_marina_and_gates() -> void:
	var mar := Node3D.new()
	mar.name = "GooberGPMarina"
	mar.position = marina_pos
	add_child(mar)

	# Floating timber & neon-checkered GP Pontoon Dock cleanly beside the left arch pole!
	Toon.solid_box(mar, Vector3(13.0, 0.55, 7.5), WOOD, Vector3(-20.0, 0.1, 0))
	for sx in [-25.5, -14.5]:
		for sz in [-3.2, 3.2]:
			Toon.cyl(mar, 0.45, 0.45, 1.2, GP_RED, Vector3(sx, -0.2, sz), Vector3.ZERO, false, 8)
	# Giant Checkered Start/Finish Arch spanning the water lane!
	for sx in [-12.0, 12.0]:
		Toon.cyl(mar, 0.55, 0.72, 13.0, GP_RED, Vector3(sx, 6.2, 0), Vector3.ZERO, true, 10)
	for k in 10:
		var cx := -10.8 + float(k) * 2.4
		Toon.box(mar, Vector3(2.4, 2.2, 0.7), CREAM if k % 2 == 0 else DARK, Vector3(cx, 12.2, 0), Vector3.ZERO, false)
	Toon.sign_label(mar, "GOOBER GRAND PRIX!", Vector3(0, 15.2, 0), 56, GP_YELLOW)

	# Race Host Captain Jet-Skid standing on the pontoon!
	var host := Node3D.new()
	host.position = Vector3(-18.5, 0.4, 0)
	mar.add_child(host)
	Toon.cyl(host, 0.28, 0.36, 0.9, GP_RED, Vector3(0, 0.65, 0), Vector3.ZERO, true, 10)
	Toon.ball(host, 0.30, Color("f2c6a2"), Vector3(0, 1.32, 0))
	Toon.box(host, Vector3(0.54, 0.18, 0.14), GP_CYAN, Vector3(0, 1.38, 0.24), Vector3.ZERO, false)
	Toon.cyl(host, 0.30, 0.34, 0.24, GP_YELLOW, Vector3(0, 1.60, 0), Vector3.ZERO, false, 10)
	var hlbl := Toon.sign_label(host, "Captain Jet-Skid (GP Race)", Vector3(0, 2.35, 0), 34, GP_YELLOW)
	hlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var rtrig := GPInteract.new()
	rtrig.position = Vector3(-18.5, 1.4, 0)
	rtrig.prompt_text = "Start Goober Grand Prix!"
	rtrig.interact_radius = 6.5
	rtrig.on_use = start_grand_prix
	mar.add_child(rtrig)

	# Build all 12 Floating Booster Gates + 4 Water Stunt Ramps + 8 Spinning Mystery Item Crates!
	gate_nodes.clear()
	ramp_defs.clear()
	item_boxes.clear()
	for i in gate_pts.size():
		var p0: Vector3 = gate_pts[i]
		var p1: Vector3 = gate_pts[(i + 1) % gate_pts.size()]
		var dir := (p1 - p0).normalized()
		var yaw := atan2(dir.x, dir.z)
		var g := Node3D.new()
		g.position = p0
		g.rotation.y = yaw
		add_child(g)
		if i > 0:
			for sx in [-11.5, 11.5]:
				Toon.cyl(g, 0.45, 0.65, 9.5, GP_CYAN if i % 2 == 0 else GP_YELLOW, Vector3(sx, 4.5, 0), Vector3.ZERO, false, 8)
				var orb := Toon.ball(g, 0.95, GP_YELLOW if i % 2 == 0 else GP_CYAN, Vector3(sx, 9.8, 0), Vector3.ONE, false)
				orb.material_override = Toon.mat(GP_YELLOW if i % 2 == 0 else GP_CYAN, false, 2.0)
			var arch := Toon.box(g, Vector3(23.5, 0.55, 0.55), GP_CYAN, Vector3(0, 9.5, 0), Vector3.ZERO, false)
			arch.material_override = Toon.mat(GP_CYAN, false, 1.3)
		gate_nodes.append(g)

		# Place Floating Water Stunt Ramps on 4 exciting straightaways!
		var mid := p0.lerp(p1, 0.52)
		if i in [1, 4, 6, 9]:
			var rn := Node3D.new()
			rn.position = mid
			rn.rotation.y = yaw
			add_child(rn)
			Toon.box(rn, Vector3(11.0, 0.5, 12.0), GP_YELLOW, Vector3(0, 1.4, 0), Vector3(-16, 0, 0), false)
			Toon.box(rn, Vector3(3.2, 0.54, 11.8), GP_RED, Vector3(0, 1.46, 0), Vector3(-16, 0, 0), false)
			ramp_defs.append({"pos": mid, "dir": dir, "node": rn})
		elif i in [0, 2, 3, 5, 7, 8, 10, 11]:
			# Spinning Glowing Mystery Item Crate!
			var bx := Node3D.new()
			bx.position = mid + Vector3(0, 2.2, 0)
			add_child(bx)
			var cube := Toon.box(bx, Vector3(2.4, 2.4, 2.4), GP_PURP, Vector3.ZERO, Vector3(25, 35, 25), false)
			cube.material_override = Toon.mat(GP_PURP, false, 1.6)
			Toon.sign_label(bx, "?", Vector3(0, 2.2, 0), 54, GP_YELLOW)
			item_boxes.append({"pos": mid + Vector3(0, 2.0, 0), "node": bx, "respawn": 0.0})

	# Bright towering Next-Gate Beacon Pillar shown while racing so you never miss a turn!
	next_beacon = Node3D.new()
	var bmat := Toon.mat(GP_YELLOW, false, 2.2).duplicate() as StandardMaterial3D
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.85, 0.25, 0.45)
	var col := Toon.cyl(next_beacon, 1.6, 2.2, 65.0, GP_YELLOW, Vector3(0, 32.5, 0), Vector3.ZERO, false, 10)
	col.material_override = bmat
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	next_beacon.visible = false
	add_child(next_beacon)


func _make_jetski_mesh(parent: Node3D, col_a: Color, col_b: Color) -> Node3D:
	# Sleek cartoon Wave-Race hydro-kart hull (facing +Z!)
	Toon.box(parent, Vector3(1.55, 0.58, 3.6), col_a, Vector3(0, 0.45, 0))
	Toon.cyl(parent, 0.18, 0.78, 1.6, col_a, Vector3(0, 0.45, 2.45), Vector3(90, 0, 0), true, 8)
	Toon.box(parent, Vector3(1.68, 0.16, 3.2), col_b, Vector3(0, 0.52, -0.1), Vector3.ZERO, false)
	# Sport windshield + handlebars + cushioned saddle seat
	Toon.box(parent, Vector3(0.82, 0.52, 0.65), col_b, Vector3(0, 0.96, 0.85), Vector3(-22, 0, 0))
	Toon.cyl(parent, 0.06, 0.06, 1.25, DARK, Vector3(0, 1.22, 0.58), Vector3(0, 0, 90), false, 6)
	Toon.box(parent, Vector3(0.76, 0.28, 1.55), DARK, Vector3(0, 0.82, -0.55))
	# Twin chrome hydro-jet exhaust nozzles
	for sx in [-0.36, 0.36]:
		Toon.cyl(parent, 0.16, 0.20, 0.55, Color("cfd6e6"), Vector3(sx, 0.55, -1.95), Vector3(90, 0, 0), false, 8)
	var fl := Node3D.new()
	fl.position = Vector3(0, 0.55, -2.35)
	for sx in [-0.36, 0.36]:
		var cone := Toon.cyl(fl, 0.0, 0.26, 1.8, GP_RED, Vector3(sx, 0, -0.9), Vector3(-90, 0, 0), false, 8)
		cone.material_override = Toon.mat(Color("ff922b"), false, 2.5)
	fl.visible = false
	parent.add_child(fl)
	return fl


func _build_player_jetski() -> void:
	ski_node = Node3D.new()
	ski_node.name = "PlayerTurboJetSki"
	ski_node.position = ski_home
	cam_heading = PI * 0.5
	ski_node.rotation.y = cam_heading
	add_child(ski_node)
	ski_flame = _make_jetski_mesh(ski_node, GP_YELLOW, GP_CYAN)
	var trig := GPInteract.new()
	trig.position = Vector3(0, 1.2, 0)
	trig.prompt_text = "Ride Turbo Jet-Ski!"
	trig.interact_radius = 5.4
	trig.on_use = enter_jetski_freeroam
	ski_node.add_child(trig)


func _build_rivals() -> void:
	var defs := [
		["Jet-Rudder", GP_RED, GP_YELLOW, 0.94],
		["Capt. Crowbeard", Color("363a4c"), GP_RED, 0.98],
		["Beep-Beep Strider", Color("2eb5b0"), GP_YELLOW, 1.03],
	]
	rivals.clear()
	for idx in defs.size():
		var d: Array = defs[idx]
		var rn := Node3D.new()
		rn.position = marina_pos + Vector3(-5.0 + float(idx) * 5.0, 0.2, -5.0)
		add_child(rn)
		_make_jetski_mesh(rn, d[1], d[2])
		# Cartoon driver silhouette on rival jet-ski!
		Toon.cyl(rn, 0.24, 0.32, 0.72, d[2], Vector3(0, 1.25, -0.45), Vector3.ZERO, false, 8)
		Toon.ball(rn, 0.28, CREAM, Vector3(0, 1.78, -0.45))
		var rl := Toon.sign_label(rn, str(d[0]), Vector3(0, 2.75, -0.45), 32, d[2])
		rl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		rivals.append({"name": str(d[0]), "node": rn, "progress": 0.0, "spd": float(d[3]), "spin_t": 0.0})


# =================================================================== HUD & surf-rock music

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 6
	_hud.visible = false
	add_child(_hud)
	var top_p := PanelContainer.new()
	top_p.anchor_left = 0.5
	top_p.anchor_right = 0.5
	top_p.offset_left = -270
	top_p.offset_right = 270
	top_p.offset_top = 14
	top_p.offset_bottom = 66
	top_p.add_theme_stylebox_override("panel", UI.panel(Color("111b2e"), GP_YELLOW, 12))
	_hud.add_child(top_p)
	_hud_top = Label.new()
	_hud_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_top.add_theme_font_size_override("font_size", 18)
	_hud_top.add_theme_color_override("font_color", GP_YELLOW)
	top_p.add_child(_hud_top)

	var bot_p := PanelContainer.new()
	bot_p.anchor_left = 0.5
	bot_p.anchor_right = 0.5
	bot_p.anchor_top = 1.0
	bot_p.anchor_bottom = 1.0
	bot_p.offset_left = -260
	bot_p.offset_right = 260
	bot_p.offset_top = -54
	bot_p.offset_bottom = -14
	bot_p.add_theme_stylebox_override("panel", UI.panel(Color("111b2e"), GP_CYAN, 10))
	_hud.add_child(bot_p)
	_hud_bot = Label.new()
	_hud_bot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_bot.add_theme_font_size_override("font_size", 13)
	_hud_bot.add_theme_color_override("font_color", CREAM)
	_hud_bot.text = "Steer: Move  |  Turbo: Sprint  |  Hop: Jump  |  Use Item: Attack  |  Exit: Interact"
	bot_p.add_child(_hud_bot)


func _build_audio_and_music() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_wavs["boost"] = _synth_boost()
	_wavs["gate"] = _synth_gate()
	_wavs["item"] = _synth_item()
	if Music and Music.has_method("register_theme"):
		Music.register_theme("goober_gp", {
			"bpm": 144,
			"bpb": 4,
			"echo": 0.18,
			"chords": "E E A B7 | E E A B7 | C#m A B7 E | A B7 E E",
			"parts": [
				{"inst": "guitar", "vol": 0.52, "pan": -0.35, "notes": "E5:0.5 E5:0.5 G#5:0.5 B5:0.5 E6:1.0 B5:0.5 G#5:0.5 | E5:0.5 G#5:0.5 B5:0.5 E6:0.5 D#6:1.0 B5:1.0 | A5:0.5 C#6:0.5 E6:1.0 C#6:0.5 A5:0.5 E5:1.0 | B5:0.5 D#6:0.5 F#6:1.0 D#6:1.0 B5:1.0 | E5:0.5 E5:0.5 G#5:0.5 B5:0.5 E6:1.0 B5:0.5 G#5:0.5 | E5:0.5 G#5:0.5 B5:0.5 E6:0.5 F#6:1.0 E6:1.0 | A5:0.5 C#6:0.5 E6:1.0 D#6:0.5 C#6:0.5 B5:1.0 | B5:0.5 A5:0.5 G#5:0.5 F#5:0.5 E5:2.0 | C#6:1.0 G#5:0.5 C#6:0.5 E6:1.0 C#6:1.0 | A5:1.0 E5:0.5 A5:0.5 C#6:1.0 A5:1.0 | B5:1.0 F#5:0.5 B5:0.5 D#6:1.0 B5:1.0 | E6:1.5 D#6:0.5 B5:1.0 G#5:1.0 | A5:0.5 C#6:0.5 E6:1.0 C#6:1.0 A5:1.0 | B5:0.5 D#6:0.5 F#6:1.0 D#6:1.0 B5:1.0 | E6:1.0 B5:0.5 G#5:0.5 E5:2.0 | E5:2.0 -:2.0"},
				{"inst": "brass", "vol": 0.34, "pan": 0.35, "seq": "c:0.5 -:0.5 c:0.5 -:0.5 c:1.0 -:1.0", "low": 52, "bars": [[4, 16]]},
				{"inst": "bass", "vol": 0.50, "seq": "0:0.5 0 2 3 4 3 2 1", "low": 40},
				{"kit": "k..k..k.k..k..k.", "step": 0.25, "vol": 0.42},
				{"kit": "....s.......s...", "step": 0.25, "vol": 0.46},
				{"kit": "h.h.h.h.h.h.h.h.", "step": 0.25, "vol": 0.20, "pan": 0.4},
			],
		})


func _play_sfx(key: String, db: float = -3.0) -> void:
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


func _synth_boost() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.55)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		ph += TAU * lerpf(240.0, 960.0, u) / sr
		out[i] = sin(ph) * exp(-u * 2.2) * 0.72
	return _pcm_wav(out, sr)


func _synth_gate() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.36)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var tt := float(i) / sr
		var f := 660.0 if tt < 0.12 else 990.0
		out[i] = sin(TAU * f * tt) * exp(-tt * 7.5) * 0.7
	return _pcm_wav(out, sr)


func _synth_item() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.42)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var tt := float(i) / sr
		var f: float = 523.0 + floorf(tt * 14.0) * 140.0
		out[i] = sin(TAU * f * tt) * exp(-tt * 5.0) * 0.65
	return _pcm_wav(out, sr)


# =================================================================== enter / race / drive Jet-Ski

func enter_jetski_freeroam() -> void:
	_mount_ski(false)


func start_grand_prix() -> void:
	_mount_ski(true)


func _mount_ski(start_race: bool) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or occupied:
		return
	if p.get("plane_ref") != null or p.get("zip_ref") != null or p.get("vehicle_ref") != null or p.in_boat:
		return
	occupied = true
	p.vehicle_ref = self
	p.state = "normal"
	p.velocity = Vector3.ZERO
	_hud.visible = true
	ski_vel = Vector3.ZERO
	ski_y_off = 0.0
	ski_vy = 0.0
	boost_t = 0.0
	shield_t = 0.0
	spinout_t = 0.0
	held_item = ""
	if start_race:
		racing = true
		race_lap = 1
		race_gate = 1
		race_time = 0.0
		player_progress = 0.0
		Story.start_quest("goober_gp")
		# Line up right under the checkered start arch facing Gate 1!
		var p0: Vector3 = gate_pts[0]
		var p1: Vector3 = gate_pts[1]
		ski_node.position = Vector3(p0.x, Ocean.height_at(p0.x, p0.z) + 0.15, p0.z)
		cam_heading = atan2(p1.x - p0.x, p1.z - p0.z)
		for idx in rivals.size():
			rivals[idx]["progress"] = 0.02 + float(idx) * 0.015
			rivals[idx]["spin_t"] = 0.0
		next_beacon.visible = true
		next_beacon.position = gate_pts[1]
		if Music and Music.is_ready("goober_gp"):
			Music.force_track = "goober_gp"
		_play_sfx("boost", -1.5)
		Game.hud.toast("GOOBER GRAND PRIX!! 2 Laps — Hit Stunt Ramps & Smash Mystery Crates!", 3.6)
	else:
		racing = false
		next_beacon.visible = false
		_play_sfx("boost", -3.0)
		Game.hud.toast("Free-Roam Turbo Jet-Ski! Hit ramps for 360 tricks or talk to Jet-Skid to race!", 3.2)


func exit_jetski(p: CharacterBody3D) -> void:
	occupied = false
	racing = false
	next_beacon.visible = false
	p.vehicle_ref = null
	p.state = "normal"
	p.velocity = Vector3.ZERO
	_hud.visible = false
	if Music and Music.force_track == "goober_gp":
		Music.force_track = ""
	ski_node.position = ski_home
	ski_flame.visible = false
	# Step Wren cleanly back onto the Goober GP Marina pontoon!
	p.global_position = marina_pos + Vector3(-20.0, 1.2, 0.0)
	p.last_safe = p.global_position
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h is Node3D:
			(h as Node3D).global_position = marina_pos + Vector3(-20.0 + randf_range(-2.5, 2.5), 1.2, randf_range(-2.0, 2.0))
	Game.hud.toast("Parked back at Goober GP Marina!", 2.2)


func drive_player(p: CharacterBody3D, delta: float) -> void:
	var can: bool = Game.can_act() and (Game.hud == null or not (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active))
	if can and Game.pressed("interact"):
		exit_jetski(p)
		return

	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can else Vector2.ZERO
	var turbo_btn: bool = can and Input.is_action_pressed("sprint")
	var hop_btn: bool = can and Input.is_action_just_pressed("jump")
	var item_btn: bool = can and (Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("fire"))

	boost_t = maxf(0.0, boost_t - delta)
	shield_t = maxf(0.0, shield_t - delta)
	spinout_t = maxf(0.0, spinout_t - delta)
	flip_t = maxf(0.0, flip_t - delta)

	if item_btn and held_item != "":
		_use_mystery_item()

	# Crisp Mario-Kart / Wave-Race steering & carving!
	if spinout_t > 0.0:
		ski_vel = ski_vel.lerp(Vector3.ZERO, delta * 3.5)
	else:
		cam_heading -= mv.x * 2.45 * delta
		var max_spd := 56.0 if boost_t > 0.0 else (40.0 if turbo_btn else 30.0)
		var fwd := Vector3(sin(cam_heading), 0, cos(cam_heading))
		var throttle := clampf(-mv.y + (0.65 if boost_t > 0.0 else 0.0), -0.4, 1.0)
		ski_vel = ski_vel.lerp(fwd * (throttle * max_spd), clampf(delta * 4.8, 0.0, 1.0))

	ski_node.position.x += ski_vel.x * delta
	ski_node.position.z += ski_vel.z * delta
	# Keep within archipelago ocean bounds
	var lim := Game.CELL * 2.85
	ski_node.position.x = clampf(ski_node.position.x, -lim, lim)
	ski_node.position.z = clampf(ski_node.position.z, -lim, lim)

	# Wave hop + Stunt Ramp launch + Mid-Air 360 Hydro-Flip!
	if hop_btn and ski_y_off <= 0.15:
		ski_vy = 11.5
		Fx.splash(ski_node.position, false)
	for rm in ramp_defs:
		if ski_y_off < 2.2 and ski_node.position.distance_to(rm["pos"]) < 8.5 and ski_vel.length() > 14.0:
			ski_vy = 18.5
			flip_t = 0.72
			boost_t = maxf(boost_t, 1.8)
			_play_sfx("boost", -1.5)
			Fx.sparks(ski_node.position + Vector3(0, 1.5, 0), GP_YELLOW, 14)
			Game.hud.toast("360 HYDRO-FLIP!! TURBO BOOST!!", 1.8)
			break
	ski_vy -= 28.0 * delta
	ski_y_off += ski_vy * delta
	if ski_y_off < 0.0:
		if ski_vy < -10.0:
			Fx.splash(ski_node.position, true)
		ski_y_off = 0.0
		ski_vy = 0.0

	var wy := Ocean.height_at(ski_node.position.x, ski_node.position.z)
	ski_node.position.y = wy + 0.18 + ski_y_off
	var spin_z := (1.0 - flip_t / 0.72) * TAU if flip_t > 0.0 else clampf(mv.x * 0.38, -0.45, 0.45)
	var spin_y := cam_heading + (spinout_t * 14.0 if spinout_t > 0.0 else 0.0)
	ski_node.rotation = Vector3(clampf(-ski_vy * 0.025, -0.4, 0.4), spin_y, spin_z)
	ski_flame.visible = boost_t > 0.0 or turbo_btn
	cam_speed = ski_vel.length()
	cam_fov = lerpf(cam_fov, 88.0 if boost_t > 0.0 else (80.0 if turbo_btn else 74.0), clampf(delta * 5.0, 0.0, 1.0))

	# Seat Wren leaning heroically on the Turbo Jet-Ski!
	p.global_position = ski_node.to_global(Vector3(0, 0.95, -0.45))
	p.model.rotation.y = spin_y
	# Co-op wing-skis cruise right beside P1!
	var helpers := get_tree().get_nodes_in_group("coop_helper")
	for idx in helpers.size():
		var h = helpers[idx]
		if is_instance_valid(h) and h is Node3D:
			var side := -1.0 if idx % 2 == 0 else 1.0
			(h as Node3D).global_position = ski_node.to_global(Vector3(side * (3.0 + float(idx / 2) * 1.8), 0.7, -1.8))

	# Rooster-tail wake spray!
	spray_cd -= delta
	if spray_cd <= 0.0 and ski_y_off < 0.3 and ski_vel.length() > 6.0:
		spray_cd = 0.09
		Fx.dust(ski_node.to_global(Vector3(0, 0.35, -2.3)), 2, GP_CYAN if boost_t > 0.0 else CREAM, 0.42)

	# Smash Mystery Item Crates!
	for bx in item_boxes:
		if float(bx["respawn"]) <= 0.0 and ski_node.position.distance_to(bx["pos"]) < 4.5:
			bx["respawn"] = 8.0
			(bx["node"] as Node3D).visible = false
			var roll := randi() % 3
			held_item = ["chili", "duck_mine", "shield"][roll]
			_play_sfx("item", -2.0)
			Fx.sparks(bx["pos"], GP_PURP, 12)
			var labels := {"chili": "TURBO CHILI PEPPER!", "duck_mine": "RUBBER DUCK MINE!", "shield": "MEGA BUBBLE SHIELD!"}
			Game.hud.toast("ITEM: %s (Press Attack!)" % labels[held_item], 2.2)

	# Check Grand Prix Gate Progression!
	if racing:
		race_time += delta
		var gp: Vector3 = gate_pts[race_gate]
		if Vector2(ski_node.position.x - gp.x, ski_node.position.z - gp.z).length() < 16.5:
			_play_sfx("gate", -2.0)
			boost_t = maxf(boost_t, 0.9)
			Fx.sparks(gp + Vector3(0, 4.0, 0), GP_YELLOW, 12)
			race_gate += 1
			if race_gate >= gate_pts.size():
				race_gate = 0
			if race_gate == 1:
				if race_lap >= TOTAL_LAPS:
					_finish_grand_prix()
					return
				race_lap += 1
				Game.hud.toast("FINAL LAP!! (%d/%d)" % [race_lap, TOTAL_LAPS], 2.5)
			next_beacon.position = gate_pts[race_gate]
		var prev_g := (race_gate - 1 + gate_pts.size()) % gate_pts.size()
		var seg_d := maxf(1.0, gate_pts[prev_g].distance_to(gate_pts[race_gate]))
		var frac := 1.0 - clampf(ski_node.position.distance_to(gate_pts[race_gate]) / seg_d, 0.0, 1.0)
		var g_idx := (race_gate - 1 + gate_pts.size()) % gate_pts.size()
		player_progress = float(race_lap - 1) + (float(g_idx) + frac) / float(gate_pts.size())
		var place := 1
		for rv in rivals:
			if float(rv["progress"]) > player_progress:
				place += 1
		var ord: String = str(["1st", "2nd", "3rd", "4th"][clampi(place - 1, 0, 3)])
		var itxt := "NONE" if held_item == "" else held_item.to_upper()
		_hud_top.text = "GOOBER GP  |  %s / 4  |  LAP %d/%d  |  %.1fs  |  ITEM: %s" % [ord, race_lap, TOTAL_LAPS, race_time, itxt]
	else:
		var itxt2 := "NONE" if held_item == "" else held_item.to_upper()
		_hud_top.text = "TURBO JET-SKI FREE-ROAM  |  %.0f kts  |  ITEM: %s" % [ski_vel.length() * 1.9, itxt2]


func _use_mystery_item() -> void:
	match held_item:
		"chili":
			boost_t = 2.6
			_play_sfx("boost", -1.0)
			Fx.sparks(ski_node.position + Vector3(0, 1.0, 0), GP_RED, 16)
			Game.hud.toast("TURBO CHILI PEPPER!! BLAZING SPEED!!", 2.0)
		"duck_mine":
			var mp := ski_node.to_global(Vector3(0, 0.6, -4.5))
			var dm := Toon.ball(self, 1.4, GP_YELLOW, mp, Vector3(1.1, 0.9, 1.2), false)
			duck_mines.append({"pos": mp, "node": dm, "life": 18.0})
			_play_sfx("item", -2.0)
			Game.hud.toast("Dropped a Giant Squeaky Rubber Duck Mine!", 1.8)
		"shield":
			shield_t = 6.0
			boost_t = maxf(boost_t, 1.0)
			_play_sfx("gate", -1.5)
			Fx.sparks(ski_node.position + Vector3(0, 1.0, 0), GP_CYAN, 16)
			Game.hud.toast("MEGA BUBBLE SHIELD ACTIVE!", 2.0)
	held_item = ""


func _finish_grand_prix() -> void:
	racing = false
	next_beacon.visible = false
	var place := 1
	for rv in rivals:
		if float(rv["progress"]) > float(TOTAL_LAPS):
			place += 1
	var reward := 85 if place == 1 else 50
	Story.start_quest("goober_gp")
	Story.finish_quest("goober_gp")
	Game.glass += reward
	Game.stats_changed.emit()
	var prev_best := float(Game.flags.get("gp_best_time", 9999.0))
	if race_time < prev_best:
		Game.flags["gp_best_time"] = race_time
	Music.stinger("victory")
	Fx.sparks(marina_pos + Vector3(0, 9.0, 0), GP_YELLOW, 26)
	Fx.sparks(marina_pos + Vector3(0, 11.0, 0), GP_CYAN, 20)
	var ord: String = str(["1st", "2nd", "3rd", "4th"][clampi(place - 1, 0, 3)])
	Game.hud.toast("FINISH!! %s PLACE in %.1fs!! (+%d {cur}) Press Interact to dock or keep cruising!" % [ord, race_time, reward], 5.0)
	Game.request_save()


# =================================================================== process (AI rivals, item boxes & mines)

func _process(delta: float) -> void:
	t += delta
	if not occupied and is_instance_valid(ski_node):
		ski_node.position.y = Ocean.height_at(ski_node.position.x, ski_node.position.z) + 0.18 + sin(t * 2.4) * 0.12
	# Spin & respawn Mystery Item Crates
	for bx in item_boxes:
		var bn: Node3D = bx["node"]
		if float(bx["respawn"]) > 0.0:
			bx["respawn"] = float(bx["respawn"]) - delta
			if float(bx["respawn"]) <= 0.0:
				bn.visible = true
		else:
			bn.rotation.y += delta * 2.2
			bn.position.y = 2.2 + sin(t * 2.8 + bx["pos"].x * 0.05) * 0.45
	# Tick Rival Jet-Ski AI racers along the circuit!
	var n_g := gate_pts.size()
	for rv in rivals:
		var rn: Node3D = rv["node"]
		var st: float = float(rv["spin_t"])
		if st > 0.0:
			rv["spin_t"] = st - delta
			rn.rotation.y += delta * 14.0
			continue
		var rate := (0.024 if racing else 0.011) * float(rv["spd"])
		var pr: float = float(rv["progress"]) + delta * rate
		if not racing and pr >= 1.0:
			pr -= 1.0
		rv["progress"] = pr
		var lap_u := fposmod(pr, 1.0) * float(n_g)
		var i0 := int(floor(lap_u)) % n_g
		var i1 := (i0 + 1) % n_g
		var f: float = lap_u - floorf(lap_u)
		var g0: Vector3 = gate_pts[i0]
		var g1: Vector3 = gate_pts[i1]
		var pos: Vector3 = g0.lerp(g1, f)
		pos.y = Ocean.height_at(pos.x, pos.z) + 0.2
		var dir: Vector3 = (g1 - g0).normalized()
		rn.position = pos
		rn.rotation.y = atan2(dir.x, dir.z)
	# Tick Rubber Duck Mines -> spin out rivals!
	for i in range(duck_mines.size() - 1, -1, -1):
		var dm: Dictionary = duck_mines[i]
		dm["life"] = float(dm["life"]) - delta
		var hit := false
		for rv in rivals:
			if (rv["node"] as Node3D).position.distance_to(dm["pos"]) < 5.5:
				rv["spin_t"] = 2.4
				hit = true
				Fx.sparks(dm["pos"], GP_YELLOW, 12)
				Game.hud.toast("SQUEAK-SPIN!! %s hit your Rubber Duck Mine!" % str(rv["name"]), 2.0)
				break
		if hit or float(dm["life"]) <= 0.0:
			(dm["node"] as Node3D).queue_free()
			duck_mines.remove_at(i)


class GPInteract extends Node3D:
	var prompt_text := "Ride Jet-Ski!"
	var interact_radius := 5.6
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Race")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()
