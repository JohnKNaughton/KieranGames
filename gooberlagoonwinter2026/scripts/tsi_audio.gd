extends Node
## TRIVIA SURVIVAL ISLAND — Dynamic Pastel Tropical Music & Ambient Weather Controller!
## Registers 3 custom procedural stereo songs with Goober Lagoon's `Music` synthesizer:
##   - "tsi_day"    : Sunny pastel island marimba, nylon guitar, pan flute & soft shakers
##   - "tsi_sunset" : Glorious golden-hour campfire harp, acoustic guitar & warm twilight pads
##   - "tsi_night"  : Mysterious moonlit musicbox, tribal timpani pulse & LOST/Survivor suspense
## Plus 3 gentle procedural looping ambient weather beds on the "Ambience" bus
## (ocean_breeze, tropical_rain, storm_wind) that smoothly crossfade with the active Weather Card.

const AMB_SR := 11025
const AMB_DUR := 4.0
const AMB_DB := -20.0

static var _registered_music := false
static var _amb_streams := {}

var _amb_players: Array[AudioStreamPlayer] = []
var _amb_active := 0
var _amb_bed := ""
var _amb_fade := [0.0, 0.0]
var _running := false
var _cur_track := ""


func _ready() -> void:
	for _i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience" if AudioServer.get_bus_index("Ambience") != -1 else "Master"
		p.volume_db = -80.0
		add_child(p)
		_amb_players.append(p)
	_ensure_ambience()


func start_audio(time_phase: String, weather_id: String) -> void:
	_register_songs_once()
	_running = true
	update_state(time_phase, weather_id)


func stop_audio() -> void:
	_running = false
	_cur_track = ""
	_amb_bed = ""
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.has_node("Music"):
		var m := tree.root.get_node("Music")
		if str(m.get("force_track")).begins_with("tsi_"):
			m.set("force_track", "")
	for p in _amb_players:
		if is_instance_valid(p):
			p.stop()
			p.volume_db = -80.0
	_amb_fade = [0.0, 0.0]


func _exit_tree() -> void:
	stop_audio()


func update_state(time_phase: String, weather_id: String) -> void:
	if not _running:
		return
	var want_track := "tsi_day"
	if time_phase == "sunset":
		want_track = "tsi_sunset"
	elif time_phase == "night":
		want_track = "tsi_night"
	if want_track != _cur_track:
		_cur_track = want_track
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null and tree.root.has_node("Music"):
			tree.root.get_node("Music").set("force_track", want_track)

	var want_bed := _weather_to_bed(weather_id, time_phase)
	if want_bed != _amb_bed:
		_amb_bed = want_bed
		var nxt := 1 - _amb_active
		var stream: AudioStreamWAV = _amb_streams.get(want_bed)
		if stream != null and nxt < _amb_players.size():
			_amb_players[nxt].stream = stream
			_amb_players[nxt].volume_db = -80.0
			_amb_players[nxt].play()
			_amb_active = nxt


func _process(delta: float) -> void:
	if not _running or _amb_players.size() < 2:
		return
	for i in 2:
		var tgt := 1.0 if i == _amb_active else 0.0
		_amb_fade[i] = move_toward(float(_amb_fade[i]), tgt, delta * 0.65)
		var f: float = float(_amb_fade[i])
		if f <= 0.005:
			if _amb_players[i].playing:
				_amb_players[i].stop()
			_amb_players[i].volume_db = -80.0
		else:
			_amb_players[i].volume_db = AMB_DB + linear_to_db(f)


static func _weather_to_bed(weather_id: String, time_phase: String) -> String:
	if weather_id in ["monsoon", "cyclone", "squall", "sunshower"]:
		return "tropical_rain"
	if weather_id in ["ashfall", "magnetic_fog", "heatwave"] or time_phase == "night":
		return "storm_wind"
	return "ocean_breeze"


# =================================================================== 3 Bespoke Pastel Tropical Soundtracks

static func _register_songs_once() -> void:
	if _registered_music:
		return
	_registered_music = true
	if DisplayServer.get_name() == "headless":
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or not tree.root.has_node("Music"):
		return
	var m := tree.root.get_node("Music")
	if not m.has_method("register_theme"):
		return
	m.call("register_theme", "tsi_day", _song_tsi_day())
	m.call("register_theme", "tsi_sunset", _song_tsi_sunset())
	m.call("register_theme", "tsi_night", _song_tsi_night())


## 1. Daytime Island: Bright pastel tropical marimba, island guitar, breezy flute & soft shakers (C major, 4/4).
static func _song_tsi_day() -> Dictionary:
	var A := "E5:0.5 G5:0.5 A5:1 G5:0.5 E5:0.5 D5:1 | C5:0.5 D5:0.5 E5:1 G5:2 | A5:0.5 G5:0.5 F5:1 E5:0.5 D5:0.5 C5:1 | D5:1.5 E5:0.5 D5:2"
	var A2 := "E5:0.5 G5:0.5 A5:1 C6:1 A5:1 | G5:1.5 E5:0.5 C5:2 | F5:0.5 A5:0.5 G5:1 E5:0.5 G5:0.5 D5:1 | C5:3 -:1"
	var B := "F5:1 A5:1 C6:1.5 A5:0.5 | G5:1 E5:1 C5:2 | D5:0.5 F5:0.5 A5:1 G5:1 F5:1 | E5:1.5 D5:0.5 G5:2"
	return {
		"bpm": 114, "bpb": 4, "echo": 0.22,
		"chords": "C Am F G | C Am F G7 | F C Dm G | C Am F G",
		"parts": [
			{"inst": "xylo", "vol": 0.44, "pan": 0.25, "notes": A + " " + A2 + " " + B + " " + A2},
			{"inst": "flute", "vol": 0.42, "pan": -0.25, "notes": "-:16 " + A2 + " " + B + " -:16"},
			{"inst": "glock", "vol": 0.16, "pan": 0.5, "notes": A + " -:32 " + A2, "oct": 1},
			{"inst": "guitar", "vol": 0.28, "pan": -0.45, "seq": "c:1 -:0.5 c:0.5 -:0.5 c:0.5 c:1", "low": 52},
			{"inst": "harp", "vol": 0.20, "pan": 0.45, "seq": "0:0.5 1 2 3 2 1 2 0", "low": 55, "bars": [[4, 16]]},
			{"inst": "bass", "vol": 0.40, "seq": "0:1.5 -:0.5 2:1 0:1", "low": 36},
			{"kit": "k.h.w.h.", "step": 0.5, "vol": 0.22},
			{"kit": "..t...t.", "step": 0.5, "vol": 0.16, "bars": [[4, 16]]},
		],
	}


## 2. Glorious Sunset Camp: Warm golden-hour waltz with harp, nylon guitar & dreamy pads (F major, 3/4).
static func _song_tsi_sunset() -> Dictionary:
	var A := "A4:1 C5:1 F5:1 | E5:2 C5:1 | D5:1.5 C5:0.5 A4:1 | G4:3 | A4:1 Bb4:1 C5:1 | D5:2 F5:1 | E5:1.5 D5:0.5 C5:1 | F5:3"
	var B := "D5:1 F5:1 A5:1 | G5:2 E5:1 | C5:1 E5:1 G5:1 | F5:2 C5:1 | Bb4:1 D5:1 F5:1 | E5:1.5 D5:0.5 C5:1 | G4:1 Bb4:1 D5:1 | C5:3"
	return {
		"bpm": 90, "bpb": 3, "echo": 0.30,
		"chords": "F C Dm C | Bb F C F | Dm C Am F | Bb C Gm C7",
		"parts": [
			{"inst": "harp", "vol": 0.38, "pan": 0.35, "seq": "0:0.5 1 2 3 2 1", "low": 53},
			{"inst": "flute", "vol": 0.46, "pan": -0.2, "notes": A + " " + B},
			{"inst": "musicbox", "vol": 0.18, "pan": 0.45, "notes": "-:24 " + B, "oct": 1},
			{"inst": "guitar", "vol": 0.24, "pan": -0.45, "seq": "0:1 c:1 c:1", "low": 50},
			{"inst": "pad", "vol": 0.14, "seq": "c*", "low": 53},
			{"inst": "bass", "vol": 0.36, "seq": "0:2 2:1", "low": 36},
			{"kit": "k..h.h", "step": 0.5, "vol": 0.14},
		],
	}


## 3. Moonlit Night & Encounters: Mysterious Survivor/LOST twilight pulse with musicbox, pizzicato & timpani (D minor, 4/4).
static func _song_tsi_night() -> Dictionary:
	var A := "D5:1 F5:0.5 E5:0.5 D5:1 A4:1 | Bb4:1.5 A4:0.5 G4:2 | A4:1 C5:0.5 Bb4:0.5 A4:1 F4:1 | E4:2 A4:2"
	var B := "F5:1 A5:1 G5:1 E5:1 | D5:1.5 C5:0.5 Bb4:2 | G4:1 Bb4:1 A4:1 G4:1 | A4:3 -:1"
	return {
		"bpm": 86, "bpb": 4, "echo": 0.34,
		"chords": "Dm Bb Gm A | Dm Bb C A7 | Dm Gm Bb A | Gm Dm A7 Dm",
		"parts": [
			{"inst": "musicbox", "vol": 0.34, "pan": 0.3, "notes": A + " " + B + " " + A + " " + B},
			{"inst": "flute", "vol": 0.28, "pan": -0.35, "notes": "-:16 " + B + " -:16 " + B, "oct": 0},
			{"inst": "pizz", "vol": 0.30, "pan": -0.4, "seq": "0:0.5 -:0.5 1:0.5 2:0.5 0:0.5 -:0.5 2:0.5 1:0.5", "low": 50},
			{"inst": "eerie", "vol": 0.14, "seq": "c*", "low": 50},
			{"inst": "bass", "vol": 0.38, "seq": "0:2 0:1 2:1", "low": 38},
			{"inst": "timp", "vol": 0.36, "seq": "0:1.5 -:1 0:0.5 -:1", "low": 38},
			{"kit": "k...w.h.", "step": 0.5, "vol": 0.18},
		],
	}


# =================================================================== Gentle Procedural Ambient Weather Beds

static func _ensure_ambience() -> void:
	if not _amb_streams.is_empty():
		return
	_amb_streams["ocean_breeze"] = _build_bed("ocean_breeze")
	_amb_streams["tropical_rain"] = _build_bed("tropical_rain")
	_amb_streams["storm_wind"] = _build_bed("storm_wind")


static func _build_bed(kind: String) -> AudioStreamWAV:
	var n := int(AMB_DUR * AMB_SR)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("tsi_amb_" + kind)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(AMB_SR)
		var w := rng.randf_range(-1.0, 1.0)
		if kind == "ocean_breeze":
			# Gentle rhythmic surf swell + warm palm rustle
			lp1 += 0.045 * (w - lp1)
			lp2 += 0.015 * (lp1 - lp2)
			var swell := 0.45 + 0.55 * (0.5 + 0.5 * sin(TAU * t / AMB_DUR))
			raw[i] = lp2 * 2.2 * swell
		elif kind == "tropical_rain":
			# Soft warm island rain patter with subtle high droplets
			lp1 += 0.24 * (w - lp1)
			var drop := 0.0
			if rng.randf() < 0.008:
				drop = rng.randf_range(-0.35, 0.35)
			raw[i] = lp1 * 0.55 + drop
		else:
			# Eerie twilight island wind + subtle cicada/volcano murmur
			lp1 += 0.032 * (w - lp1)
			var gust := 0.55 + 0.45 * sin(TAU * t / AMB_DUR * 2.0)
			var hum := sin(TAU * 74.0 * t) * 0.045
			raw[i] = lp1 * 2.1 * gust + hum

	# Seamless loop crossfade across first/last 0.35s so zero click on repeat!
	var cf := int(0.35 * AMB_SR)
	var looped := PackedFloat32Array()
	looped.resize(n)
	for i in n:
		looped[i] = raw[i]
	for i in cf:
		var u := float(i) / float(cf)
		looped[i] = lerpf(raw[n - cf + i], raw[i], u)

	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in n:
		var s := clampi(int(looped[i] * 26000.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = AMB_SR
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav
