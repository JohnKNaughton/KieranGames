extends Node3D
## ROAMING GIANT FLYING SKY WHALE ("Moby Cloud"):
## A colossal, sunlit Wind Waker flying whale drifting gracefully across the archipelago
## at y = 148 m! Players can land Barnaby's WW1 biplane right onto its broad saddle deck
## or hang-glide down onto it from Cloudperch Sky Market, meet Hermit Barnacle Bob at
## his tiny crooked sky-lighthouse, open his Sky Whale Chest, and ride the Blowhole
## Geyser 95 m straight into the stratosphere!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Glider = preload("res://scripts/glider.gd")
const PropsScript = preload("res://scripts/props.gd")
const Story = preload("res://scripts/story.gd")

const WHALE_BLUE := Color("3d7ec4")
const WHALE_DARK := Color("27538a")
const WHALE_BELLY := Color("f6eedb")
const SKY_CYAN := Color("6ef0ff")
const GOLD := Color("ffd23f")
const WOOD := Color("9c693a")
const DARKWOOD := Color("593618")
const CRIMSON := Color("df4036")
const CREAM := Color("faf2df")
const GRASS := Color("5fc257")

var orbit_center := Vector3.ZERO
var whale_body: AnimatableBody3D
var fin_l: Node3D
var fin_r: Node3D
var tail_root: Node3D
var tail_fluke: Node3D
var lighthouse_beam: Node3D
var geyser_plume: Node3D
var blowhole_local := Vector3(0.0, 9.6, 17.5)
var deck_center_local := Vector3(0.0, 9.4, -2.0)

var t := 0.0
var prev_pos := Vector3.ZERO
var prev_yaw := 0.0
var geyser_t := 0.0
var wake_cd := 0.0
var song_cd := 4.0

var _sfx: AudioStreamPlayer
var _wav_song: AudioStreamWAV
var _wav_spout: AudioStreamWAV


func _ready() -> void:
	name = "SkyWhale"
	add_to_group("sky_whale")
	add_to_group("chart_marker")
	set_meta("no_cull", true)
	set_meta("sky_landmark", true)
	orbit_center = Game.cell_center(2, 2) + Vector3(0.0, 148.0, 0.0)

	whale_body = AnimatableBody3D.new()
	whale_body.name = "MobyCloudBody"
	whale_body.sync_to_physics = false
	whale_body.collision_layer = 1
	whale_body.collision_mask = 0
	add_child(whale_body)

	_build_whale_mesh()
	_build_saddle_deck_and_lighthouse()
	_build_audio()

	# Place at initial orbit point (south-east of Windmere, visible from Gullhaven & Cloudperch!)
	t = 0.75
	var p0 := _orbit_pos(t)
	var p1 := _orbit_pos(t + 0.05)
	var yaw0 := atan2(p1.x - p0.x, p1.z - p0.z)
	whale_body.position = p0
	whale_body.rotation.y = yaw0
	prev_pos = p0
	prev_yaw = yaw0


func chart_markers() -> Array:
	var wp := whale_body.global_position if is_instance_valid(whale_body) else orbit_center
	return [{"pos": wp, "kind": "star", "color": SKY_CYAN, "label": "Flying Sky Whale"}]


func _orbit_pos(tt: float) -> Vector3:
	# Grand gentle scenic loop (~225 m radius, slight figure-8 undulation, ~9 m/s — easy to land on!)
	var a := tt * 0.038
	var x := cos(a) * 235.0
	var z := sin(a) * 215.0 + sin(a * 2.0) * 38.0
	var y := sin(a * 1.5) * 7.5
	return orbit_center + Vector3(x, y, z)


# =================================================================== whale geometry

func _build_whale_mesh() -> void:
	# Main colossal whale torso (facing +Z, ~66 m total length!)
	Toon.ball(whale_body, 11.2, WHALE_BLUE, Vector3(0, 1.5, 4.0), Vector3(1.12, 0.78, 2.35))
	# Rounded brow & gentle smiling lower jaw
	Toon.ball(whale_body, 9.6, WHALE_BLUE, Vector3(0, 1.8, 21.0), Vector3(0.95, 0.72, 1.15))
	Toon.ball(whale_body, 9.8, WHALE_BELLY, Vector3(0, -1.9, 6.5), Vector3(1.06, 0.56, 2.25), false)
	Toon.ball(whale_body, 8.2, WHALE_BELLY, Vector3(0, -1.4, 21.5), Vector3(0.88, 0.44, 1.05), false)
	# Ribbed belly grooves & glowing sky-cyan bioluminescent flank markings!
	for sx in [-1.0, 1.0]:
		for k in 5:
			var gz := -10.0 + float(k) * 7.2
			var gx: float = float(sx) * (10.5 - absf(gz - 4.0) * 0.16)
			var stripe := Toon.ball(whale_body, 1.15, SKY_CYAN, Vector3(gx, 1.2 + sin(k) * 0.6, gz), Vector3(0.35, 0.55, 2.4), false)
			stripe.material_override = Toon.mat(SKY_CYAN, false, 1.6)
		# Big gentle Wind Waker cartoon whale eyes!
		Toon.ball(whale_body, 1.45, CREAM, Vector3(sx * 7.8, 1.4, 22.8), Vector3(0.45, 1.0, 1.05), false)
		Toon.ball(whale_body, 0.85, Color("181c2b"), Vector3(sx * 8.25, 1.45, 23.2), Vector3(0.45, 1.0, 1.0), false)
		Toon.ball(whale_body, 0.30, Color("ffffff"), Vector3(sx * 8.48, 1.85, 23.55), Vector3.ONE, false)
	# Sweeping dorsal ridge behind the saddle deck
	Toon.cyl(whale_body, 0.4, 3.8, 7.5, WHALE_DARK, Vector3(0, 10.5, -16.5), Vector3(-28, 0, 0), true, 10)

	# Massive gracefully flapping pectoral fins!
	fin_l = Node3D.new()
	fin_l.position = Vector3(-11.2, -0.5, 9.5)
	whale_body.add_child(fin_l)
	Toon.ball(fin_l, 4.8, WHALE_DARK, Vector3(-7.5, 0.0, -2.5), Vector3(2.2, 0.24, 0.95))
	Toon.ball(fin_l, 3.6, WHALE_BELLY, Vector3(-7.0, -0.55, -2.5), Vector3(2.0, 0.16, 0.80), false)

	fin_r = Node3D.new()
	fin_r.position = Vector3(11.2, -0.5, 9.5)
	whale_body.add_child(fin_r)
	Toon.ball(fin_r, 4.8, WHALE_DARK, Vector3(7.5, 0.0, -2.5), Vector3(2.2, 0.24, 0.95))
	Toon.ball(fin_r, 3.6, WHALE_BELLY, Vector3(7.0, -0.55, -2.5), Vector3(2.0, 0.16, 0.80), false)

	# Articulated undulating tail peduncle + massive horizontal fluke!
	tail_root = Node3D.new()
	tail_root.position = Vector3(0, 0.6, -21.0)
	whale_body.add_child(tail_root)
	Toon.cyl(tail_root, 2.2, 6.2, 16.0, WHALE_BLUE, Vector3(0, 0, -7.5), Vector3(90, 0, 0), true, 12)
	tail_fluke = Node3D.new()
	tail_fluke.position = Vector3(0, 0, -15.5)
	tail_root.add_child(tail_fluke)
	for sx in [-1.0, 1.0]:
		Toon.ball(tail_fluke, 4.6, WHALE_DARK, Vector3(sx * 7.2, 0.0, -3.0), Vector3(1.95, 0.20, 1.15))
		var tip := Toon.ball(tail_fluke, 1.4, SKY_CYAN, Vector3(sx * 13.8, 0.1, -4.6), Vector3(1.2, 0.25, 0.9), false)
		tip.material_override = Toon.mat(SKY_CYAN, false, 1.4)


func _build_saddle_deck_and_lighthouse() -> void:
	# Generous 30 m x 14 m flat landable Saddle Runway Deck + grassy hermit terrace on the whale's back!
	var deck_col := CollisionShape3D.new()
	var deck_box := BoxShape3D.new()
	deck_box.size = Vector3(15.0, 1.2, 32.0)
	deck_col.shape = deck_box
	deck_col.position = deck_center_local + Vector3(0, -0.6, 0)
	whale_body.add_child(deck_col)

	# Visual timber runway & grassy saddle garden
	Toon.box(whale_body, Vector3(14.8, 0.8, 31.6), WOOD, deck_center_local + Vector3(0, -0.4, 0))
	Toon.box(whale_body, Vector3(13.6, 0.12, 24.0), Color("685b49"), deck_center_local + Vector3(0, 0.05, 3.0), Vector3.ZERO, false)
	Toon.box(whale_body, Vector3(14.0, 0.22, 8.2), GRASS, deck_center_local + Vector3(0, 0.08, -11.5), Vector3.ZERO, false)
	# Crisp white runway dashes + glowing gold landing edge lights so biplane pilots spot it!
	for k in 4:
		Toon.box(whale_body, Vector3(0.5, 0.06, 2.8), CREAM, deck_center_local + Vector3(0, 0.12, -5.0 + float(k) * 5.6), Vector3.ZERO, false)
	for k in 6:
		var lz := -8.0 + float(k) * 4.4
		for sx in [-6.8, 6.8]:
			var l := Toon.ball(whale_body, 0.26, GOLD, deck_center_local + Vector3(sx, 0.45, lz), Vector3.ONE, false)
			l.material_override = Toon.mat(GOLD, false, 2.2)
	# Leather saddle straps hugging snugly around the whale's oval flanks below the deck!
	for sz in [-8.0, 4.0]:
		var strap := Toon.add_mesh(whale_body, Toon.torus_mesh(11.4, 11.9), DARKWOOD, Vector3(0, 1.3, sz), Vector3(90, 0, 0), false)
		strap.scale = Vector3(1.06, 1.0, 0.66)

	# Cozy Crooked Sky-Lighthouse perched at the stern end of the saddle deck!
	var lh := deck_center_local + Vector3(3.8, 0.18, -12.4)
	Toon.cyl(whale_body, 1.5, 2.1, 7.2, CREAM, lh + Vector3(0, 3.6, 0), Vector3(0, 0, -4), true, 12)
	Toon.cyl(whale_body, 1.78, 1.95, 1.5, CRIMSON, lh + Vector3(0.12, 2.2, 0), Vector3(0, 0, -4), false, 12)
	Toon.cyl(whale_body, 1.62, 1.72, 1.5, CRIMSON, lh + Vector3(0.28, 5.0, 0), Vector3(0, 0, -4), false, 12)
	Toon.cyl(whale_body, 1.9, 1.9, 0.35, DARKWOOD, lh + Vector3(0.45, 7.3, 0), Vector3.ZERO, false, 12)
	Toon.cyl(whale_body, 1.35, 1.35, 1.5, Color("9ef0ff"), lh + Vector3(0.45, 8.2, 0), Vector3.ZERO, false, 12)
	Toon.cyl(whale_body, 0.0, 2.1, 2.1, CRIMSON, lh + Vector3(0.45, 9.9, 0), Vector3.ZERO, true, 12)
	lighthouse_beam = Node3D.new()
	lighthouse_beam.position = lh + Vector3(0.45, 8.2, 0)
	whale_body.add_child(lighthouse_beam)
	var bmat := Toon.mat(GOLD, false, 2.4).duplicate() as StandardMaterial3D
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.92, 0.55, 0.45)
	for sx in [-1.0, 1.0]:
		var cone := Toon.cyl(lighthouse_beam, 0.4, 2.8, 14.0, GOLD, Vector3(sx * 7.5, 0, 0), Vector3(0, 0, sx * 90.0), false, 10)
		cone.material_override = bmat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Toon.sign_label(whale_body, "MOBY CLOUD SKY-LIGHTHOUSE", lh + Vector3(-2.5, 12.2, 0), 40, GOLD)

	# Hermit Barnacle Bob standing warmly beside his crooked lighthouse (custom interactable, not in group "npc")
	var hermit := Node3D.new()
	hermit.position = deck_center_local + Vector3(-2.6, 0.2, -11.5)
	hermit.rotation.y = 0.2
	whale_body.add_child(hermit)
	Toon.cyl(hermit, 0.28, 0.38, 0.9, Color("e6a235"), Vector3(0, 0.65, 0), Vector3.ZERO, true, 10)
	Toon.ball(hermit, 0.30, Color("f0c4a0"), Vector3(0, 1.32, 0))
	# Big bushy white sea-hermit beard + yellow sou'wester hat!
	Toon.ball(hermit, 0.26, CREAM, Vector3(0, 1.12, 0.16), Vector3(1.1, 1.25, 0.85), false)
	Toon.cyl(hermit, 0.22, 0.44, 0.28, GOLD, Vector3(0, 1.62, 0), Vector3.ZERO, false, 10)
	Toon.cyl(hermit, 0.52, 0.52, 0.06, GOLD, Vector3(0, 1.50, 0), Vector3.ZERO, false, 12)
	for sx in [-0.10, 0.10]:
		Toon.ball(hermit, 0.045, Color("171316"), Vector3(sx, 1.38, 0.25), Vector3.ONE, false)
	var hlbl := Toon.sign_label(hermit, "Hermit Barnacle Bob", Vector3(0, 2.3, 0), 34, GOLD)
	hlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var htrig := WhaleInteract.new()
	htrig.prompt_text = "Talk to Barnacle Bob"
	htrig.interact_radius = 4.6
	htrig.on_use = _talk_hermit
	hermit.add_child(htrig)

	# Sky Whale Treasure Chest right beside the lighthouse!
	PropsScript.chest(whale_body, deck_center_local + Vector3(-5.0, 0.18, -12.6), "sky_whale_chest", {"glass": 65}, 25)

	# Interactive Blowhole Stratosphere Geyser near the whale's brow!
	var bh := Toon.add_mesh(whale_body, Toon.torus_mesh(1.15, 1.75), SKY_CYAN, blowhole_local, Vector3.ZERO, false)
	bh.material_override = Toon.mat(SKY_CYAN, false, 1.8)
	geyser_plume = Node3D.new()
	geyser_plume.position = blowhole_local
	whale_body.add_child(geyser_plume)
	var pmat := Toon.mat(SKY_CYAN, false, 1.5).duplicate() as StandardMaterial3D
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.55, 0.96, 1.0, 0.58)
	var col := Toon.cyl(geyser_plume, 0.9, 2.4, 28.0, SKY_CYAN, Vector3(0, 14.0, 0), Vector3.ZERO, false, 12)
	col.material_override = pmat
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geyser_plume.scale = Vector3(1, 0.05, 1)
	geyser_plume.visible = false
	var gtrig := WhaleInteract.new()
	gtrig.position = blowhole_local + Vector3(0, 0.8, 0)
	gtrig.prompt_text = "Ride Blowhole Geyser!"
	gtrig.interact_radius = 4.8
	gtrig.on_use = _launch_blowhole
	whale_body.add_child(gtrig)


func _talk_hermit() -> void:
	Story.start_quest("sky_whale")
	if not Game.flag("sq_sky_whale_done"):
		Story.finish_quest("sky_whale")
		Game.glass += 75
		Game.stats_changed.emit()
		Music.stinger("item_get")
		await Game.say([
			["Hermit Barnacle Bob", "BLIMEY!! A visitor on Moby Cloud's back! Best parking spot in the whole sky, eh?"],
			["Hermit Barnacle Bob", "I built this crooked sky-lighthouse twenty years ago after Moby sneezed my fishing dinghy into the clouds!"],
			["Hermit Barnacle Bob", "Take 75 {cur} and my prized Sky Captain's Cap! Step onto Moby's glowing Blowhole up front whenever you want a free rocket ride to the stratosphere!"],
		])
		await Story.give_cosmetic("whale_cap")
		Game.request_save()
	else:
		await Game.say([
			["Hermit Barnacle Bob", "Ahoy, Sky Captain! Moby Cloud loves having Barnaby's biplane parked on his back — feels like a nice scratch!"],
			["Hermit Barnacle Bob", "Try the Blowhole Geyser up front if you want to glide straight over Cloudperch or the whole archipelago!"],
		])


func _launch_blowhole() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	_play_sfx(_wav_spout, -1.0)
	geyser_t = 2.4
	var wp := whale_body.to_global(blowhole_local)
	Fx.sparks(wp + Vector3(0, 1.5, 0), SKY_CYAN, 18)
	Fx.dust(wp + Vector3(0, 1.5, 0), 12, Color("ffffff"), 0.9)
	Game.set_flag(Glider.FLAG)
	p.global_position = wp + Vector3(0, 16.0, 0)
	var fwd := whale_body.global_transform.basis.z
	var g = Glider.attach(p)
	if g != null:
		g.launch(fwd, 22.0)
	p.velocity = fwd * 18.0 + Vector3(0, 42.0, 0)
	# Also pop co-op friends into matching gliders!
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h.has_method("eject_from_plane"):
			(h as Node3D).global_position = p.global_position + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
			h.call("eject_from_plane", fwd, 18.0)
	Game.hud.toast("WHOOOOSH!! Moby Cloud blasted you into the stratosphere!", 3.4)


# =================================================================== audio

func _build_audio() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_wav_song = _synth_whale_song()
	_wav_spout = _synth_spout()


func _play_sfx(w: AudioStreamWAV, db: float) -> void:
	if _sfx and w:
		_sfx.stream = w
		_sfx.volume_db = db
		_sfx.pitch_scale = randf_range(0.95, 1.05)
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


func _synth_whale_song() -> AudioStreamWAV:
	# Deep warm resonant harmonic whale call drifting across the clouds
	var sr := 22050
	var n := int(sr * 2.4)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := lerpf(118.0, 178.0, sin(u * PI)) - 22.0 * pow(u, 2.0)
		ph += TAU * f / sr
		ph2 += TAU * (f * 2.005) / sr
		var env := sin(u * PI) * minf(1.0, u * 6.0)
		out[i] = clampf((sin(ph) * 0.65 + sin(ph2) * 0.25) * env * 0.72, -0.9, 0.9)
	return _pcm_wav(out, sr)


func _synth_spout() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7781
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var tt := float(i) / sr
		var f := 130.0 + 380.0 * minf(1.0, tt * 2.5)
		ph += TAU * f / sr
		lp += 0.22 * (rng.randf_range(-1.0, 1.0) - lp)
		var env := minf(1.0, tt * 15.0) * exp(-tt * 2.4)
		out[i] = clampf((lp * 0.75 + sin(ph) * 0.35) * env, -0.95, 0.95)
	return _pcm_wav(out, sr)


# =================================================================== flight motion & deck carriage

## Returns true if world_pos sits on or just above Moby Cloud's saddle deck (for biplane landing!).
func is_on_deck(world_pos: Vector3) -> bool:
	var lp := whale_body.to_local(world_pos)
	var rel := lp - deck_center_local
	return absf(rel.x) < 8.5 and absf(rel.z) < 16.5 and rel.y > -2.5 and rel.y < 4.5


func _physics_process(delta: float) -> void:
	t += delta
	var np := _orbit_pos(t)
	var ahead := _orbit_pos(t + 0.08)
	var nyaw := atan2(ahead.x - np.x, ahead.z - np.z)
	var dpos := np - prev_pos
	var dyaw := angle_difference(prev_yaw, nyaw)

	whale_body.position = np
	whale_body.rotation.y = nyaw
	whale_body.rotation.x = clampf(-(ahead.y - np.y) * 0.12, -0.15, 0.15)
	prev_pos = np
	prev_yaw = nyaw

	# Carry player, co-op friends, AND parked Barnaby's biplane smoothly across the sky!
	var p = Game.player
	if p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null and str(p.get("state")) != "glide":
		if is_on_deck(p.global_position):
			var rel: Vector3 = p.global_position - (np - dpos)
			p.global_position = np + rel.rotated(Vector3.UP, dyaw)
			p.model.rotation.y += dyaw
			p.last_safe = p.global_position + Vector3(0, 0.4, 0)
	for b in get_tree().get_nodes_in_group("sky_biplane"):
		if is_instance_valid(b) and not bool(b.get("airborne")) and is_on_deck((b as Node3D).global_position):
			var bn := b as Node3D
			var rel_b: Vector3 = bn.global_position - (np - dpos)
			bn.global_position = np + rel_b.rotated(Vector3.UP, dyaw)
			bn.set("heading", float(bn.get("heading")) + dyaw)
			bn.rotation.y = float(bn.get("heading"))

	# Graceful fin rowing, tail undulation & spinning lighthouse beam!
	fin_l.rotation.z = sin(t * 1.15) * 0.28
	fin_r.rotation.z = -sin(t * 1.15) * 0.28
	tail_root.rotation.x = sin(t * 1.15 - 0.8) * 0.16
	tail_fluke.rotation.x = sin(t * 1.15 - 1.6) * 0.24
	lighthouse_beam.rotation.y += delta * 1.35

	# Periodic rhythmic blowhole mist plume + stardust cloud wake
	var auto_spout := fmod(t, 7.5)
	if geyser_t > 0.0:
		geyser_t -= delta
		geyser_plume.visible = true
		var s := clampf(geyser_t / 2.4, 0.1, 1.0)
		geyser_plume.scale = Vector3(1.2, 0.35 + s * 1.25, 1.2)
	elif auto_spout < 1.3:
		geyser_plume.visible = true
		var s2 := sin(auto_spout / 1.3 * PI)
		geyser_plume.scale = Vector3(0.85, 0.15 + s2 * 0.85, 0.85)
	else:
		geyser_plume.visible = false

	# Ambient whale song & stardust wake when player is within 240 m
	if p != null and is_instance_valid(p):
		var dist := (p as Node3D).global_position.distance_to(np)
		if dist < 240.0:
			wake_cd -= delta
			if wake_cd <= 0.0:
				wake_cd = 0.28
				Fx.dust(whale_body.to_global(Vector3(0, 0, -34.0)), 2, SKY_CYAN, 1.1)
			song_cd -= delta
			if song_cd <= 0.0:
				song_cd = randf_range(11.0, 16.0)
				_play_sfx(_wav_song, lerpf(-6.0, -16.0, dist / 240.0))


class WhaleInteract extends Node3D:
	var prompt_text := "Talk"
	var interact_radius := 4.6
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Sky")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()
