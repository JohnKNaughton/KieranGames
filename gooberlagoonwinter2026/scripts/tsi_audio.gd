extends Node
## TRIVIA SURVIVAL ISLAND — 100% Unique, Self-Contained Pastel Tropical Soundtrack & Weather Ambience!
## Completely silences Goober Lagoon's Music autoload (`Music.set_external_mute(true)`) while any
## Trivia Survival Island screen (Menu, Cabin Lobby, Question Bank, or Fullscreen Island Match) is
## active, and plays 4 bespoke stereo looping tracks synthesized instantly (< 90 ms) with zero queue lag:
##   - "cabin"  : Warm bossa-nova electric Rhodes chords + sparkling marimba lounge groove (Lobby / Menu)
##   - "day"    : Joyful pastel steel-pan / kalimba melody + ukulele offbeats + warm island bass (Daytime)
##   - "sunset" : Dreamy golden-hour harp & Rhodes 3/4 waltz (Glorious Sunset Camp & Tribal Council)
##   - "night"  : Atmospheric Survivor / LOST twilight celesta + tribal log-drum heartbeat (Night)
## Plus 3 gentle seamless ambient weather beds (ocean_breeze, tropical_rain, storm_wind).

const SR := 22050
const AMB_SR := 11025
const MUSIC_DB := -7.5
const AMB_DB := -21.0
const FADE_SEC := 1.4

static var _host: Node = null
static var _music_streams := {}
static var _amb_streams := {}

var _m_players: Array[AudioStreamPlayer] = []
var _m_active := 0
var _m_fade := [0.0, 0.0]
var _cur_track := ""

var _a_players: Array[AudioStreamPlayer] = []
var _a_active := 0
var _a_fade := [0.0, 0.0]
var _cur_amb := ""
var _active := false


# =================================================================== Static Entry Points

static func _get_host() -> Node:
	if _host != null and is_instance_valid(_host):
		return _host
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var script_res := preload("res://scripts/tsi_audio.gd")
	var node: Node = script_res.new()
	node.name = "TsiAudioHost"
	tree.root.call_deferred("add_child", node)
	_host = node
	return _host


static func _mute_goober_music(mute: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or not tree.root.has_node("Music"):
		return
	var m := tree.root.get_node("Music")
	if m.has_method("set_external_mute"):
		m.call("set_external_mute", mute)
	elif mute:
		m.set("force_track", "")


static func enter_mode(track_name: String, weather_id: String = "") -> void:
	_mute_goober_music(true)
	var h := _get_host()
	if h == null:
		return
	h.call("set_state", track_name, weather_id)


static func leave_tsi() -> void:
	if _host != null and is_instance_valid(_host):
		_host.call("stop_all")
	_mute_goober_music(false)


# =================================================================== Host Lifecycle & Crossfader

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var mbus := "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	var abus := "Ambience" if AudioServer.get_bus_index("Ambience") != -1 else "Master"
	for _i in 2:
		var mp := AudioStreamPlayer.new()
		mp.bus = mbus
		mp.volume_db = -80.0
		add_child(mp)
		_m_players.append(mp)
		var ap := AudioStreamPlayer.new()
		ap.bus = abus
		ap.volume_db = -80.0
		add_child(ap)
		_a_players.append(ap)
	_ensure_ambience()
	if _active and _cur_track != "":
		var want_t := _cur_track
		var want_a := _cur_amb
		_cur_track = ""
		_cur_amb = ""
		set_state(want_t, want_a)


func set_state(track_name: String, weather_id: String = "") -> void:
	_active = true
	if _m_players.is_empty():
		_cur_track = track_name
		_cur_amb = weather_id
		return

	if track_name != _cur_track and track_name != "":
		_cur_track = track_name
		var stream := _get_track(track_name)
		if stream != null:
			var nxt := 1 - _m_active
			_m_players[nxt].stream = stream
			_m_players[nxt].volume_db = -80.0
			_m_players[nxt].play()
			_m_active = nxt

	var bed := "" if track_name == "cabin" else _weather_to_bed(weather_id, track_name)
	if bed != _cur_amb:
		_cur_amb = bed
		if bed == "":
			_a_active = -1
		else:
			_ensure_ambience()
			var astream: AudioStreamWAV = _amb_streams.get(bed)
			if astream != null:
				var anxt := 1 - maxi(0, _a_active)
				_a_players[anxt].stream = astream
				_a_players[anxt].volume_db = -80.0
				_a_players[anxt].play()
				_a_active = anxt


func stop_all() -> void:
	_active = false
	_cur_track = ""
	_cur_amb = ""
	_a_active = -1
	for p in _m_players:
		if is_instance_valid(p):
			p.stop()
			p.volume_db = -80.0
	for p in _a_players:
		if is_instance_valid(p):
			p.stop()
			p.volume_db = -80.0
	_m_fade = [0.0, 0.0]
	_a_fade = [0.0, 0.0]


func _process(delta: float) -> void:
	if not _active:
		return
	var step := delta / FADE_SEC
	for i in _m_players.size():
		var tgt := 1.0 if i == _m_active and _cur_track != "" else 0.0
		_m_fade[i] = move_toward(float(_m_fade[i]), tgt, step)
		var f := float(_m_fade[i])
		if f <= 0.004:
			if _m_players[i].playing:
				_m_players[i].stop()
			_m_players[i].volume_db = -80.0
		else:
			_m_players[i].volume_db = MUSIC_DB + linear_to_db(sin(f * PI * 0.5))
	for i in _a_players.size():
		var atgt := 1.0 if i == _a_active and _cur_amb != "" else 0.0
		_a_fade[i] = move_toward(float(_a_fade[i]), atgt, step * 0.8)
		var af := float(_a_fade[i])
		if af <= 0.004:
			if _a_players[i].playing:
				_a_players[i].stop()
			_a_players[i].volume_db = -80.0
		else:
			_a_players[i].volume_db = AMB_DB + linear_to_db(af)


static func _weather_to_bed(weather_id: String, track_name: String) -> String:
	if weather_id in ["monsoon", "cyclone", "squall", "sunshower"]:
		return "tropical_rain"
	if weather_id in ["ashfall", "magnetic_fog", "heatwave"] or track_name == "night":
		return "storm_wind"
	return "ocean_breeze"


# =================================================================== Fast Stereo Pastel Music Synthesizer (< 80 ms/track!)

static func _get_track(id: String) -> AudioStreamWAV:
	if not _music_streams.has(id):
		match id:
			"cabin":
				_music_streams[id] = _synth_cabin_bossa()
			"sunset":
				_music_streams[id] = _synth_sunset_waltz()
			"night":
				_music_streams[id] = _synth_night_mystery()
			"victory":
				_music_streams[id] = _synth_victory_fanfare()
			_:
				_music_streams[id] = _synth_island_day()
	return _music_streams[id]


static func _midi_hz(m: int) -> float:
	return 440.0 * pow(2.0, (float(m) - 69.0) / 12.0)


## Add a synthesized note into stereo float buffers [L, R] with wrap-around for seamless loops!
static func _add_note(buf_l: PackedFloat32Array, buf_r: PackedFloat32Array, start_s: float, dur_s: float,
		midi: int, vol: float, pan: float, timbre: String) -> void:
	var n_tot := buf_l.size()
	var s0 := int(start_s * SR)
	var ns := maxi(16, int(dur_s * SR))
	var hz := _midi_hz(midi)
	var gl := vol * sqrt(0.5 * (1.0 - pan))
	var gr := vol * sqrt(0.5 * (1.0 + pan))
	var att := maxf(0.004, 0.08 if timbre == "pad" else (0.014 if timbre == "rhodes" else 0.004))
	var dec := 1.6 if timbre == "pad" else (2.4 if timbre == "rhodes" else (4.5 if timbre == "kalimba" else (5.5 if timbre == "celesta" else 3.2)))
	var inv_sr := 1.0 / float(SR)
	var w0 := TAU * hz
	for i in ns:
		var t := float(i) * inv_sr
		var env := minf(1.0, t / att) * exp(-t * dec)
		if i > ns - 220:
			env *= float(ns - i) / 220.0
		var x := 0.0
		if timbre == "kalimba":
			# Warm wooden marimba / steel-pan hybrid: bright fundamental + soft 2nd & 3.98th bell overtone
			x = sin(w0 * t) + 0.30 * sin(w0 * 2.0 * t) * exp(-t * 5.0) + 0.14 * sin(w0 * 3.98 * t) * exp(-t * 14.0)
		elif timbre == "rhodes":
			# Classic electric piano tine + warm sine body + gentle tremolo
			var trem := 0.88 + 0.12 * sin(TAU * 4.2 * t)
			x = (sin(w0 * t) + 0.22 * sin(w0 * 2.0 * t) * exp(-t * 4.5) + 0.10 * sin(w0 * 7.0 * t) * exp(-t * 22.0)) * trem
		elif timbre == "celesta":
			# Shimmering moonlit pastel musicbox / celesta
			x = sin(w0 * t) + 0.35 * sin(w0 * 3.0 * t) * exp(-t * 8.0) + 0.15 * sin(w0 * 5.02 * t) * exp(-t * 15.0)
		elif timbre == "bass":
			# Round upright acoustic island bass
			x = sin(w0 * t) + 0.28 * sin(w0 * 2.0 * t) * exp(-t * 4.0)
		else:
			# Lush pastel pad (soft detuned pair)
			x = 0.6 * sin(w0 * t) + 0.4 * sin(w0 * 1.003 * t) + 0.18 * sin(w0 * 2.0 * t)
		var idx := (s0 + i) % n_tot
		buf_l[idx] += x * env * gl
		buf_r[idx] += x * env * gr


static func _add_perc(buf_l: PackedFloat32Array, buf_r: PackedFloat32Array, start_s: float, kind: String, vol: float, pan: float, rng: RandomNumberGenerator) -> void:
	var n_tot := buf_l.size()
	var s0 := int(start_s * SR)
	var gl := vol * sqrt(0.5 * (1.0 - pan))
	var gr := vol * sqrt(0.5 * (1.0 + pan))
	var dur := 0.22 if kind == "drum" else 0.07
	var ns := int(dur * SR)
	var ph := 0.0
	var lp := 0.0
	for i in ns:
		var t := float(i) / float(SR)
		var x := 0.0
		if kind == "drum":
			var fq := 64.0 + 58.0 * exp(-t * 24.0)
			ph += TAU * fq / float(SR)
			x = sin(ph) * exp(-t * 10.5)
		elif kind == "wood":
			x = (sin(TAU * 820.0 * t) + 0.35 * sin(TAU * 1640.0 * t)) * exp(-t * 34.0)
		else:
			var w := rng.randf_range(-1.0, 1.0)
			lp += 0.35 * (w - lp)
			x = (w - lp) * exp(-t * 45.0) * 0.6
		var idx := (s0 + i) % n_tot
		buf_l[idx] += x * gl
		buf_r[idx] += x * gr


static func _finish_stereo(buf_l: PackedFloat32Array, buf_r: PackedFloat32Array, echo_s: float, echo_amt: float) -> AudioStreamWAV:
	var n := buf_l.size()
	var dl := maxi(1, int(echo_s * SR))
	var dr := maxi(1, int(echo_s * 1.333 * SR))
	# One warm ping-pong pastel delay pass + soft saturation limiter
	var peak := 0.001
	var out_l := PackedFloat32Array()
	var out_r := PackedFloat32Array()
	out_l.resize(n)
	out_r.resize(n)
	for i in n:
		var il := (i - dl + n) % n
		var ir := (i - dr + n) % n
		var l := buf_l[i] + buf_r[il] * echo_amt
		var r := buf_r[i] + buf_l[ir] * echo_amt
		out_l[i] = l
		out_r[i] = r
		peak = maxf(peak, maxf(absf(l), absf(r)))
	var norm := 0.82 / peak
	var pcm := PackedByteArray()
	pcm.resize(n * 4)
	for i in n:
		var sl := clampi(int(tanh(out_l[i] * norm * 1.15) * 30000.0), -32768, 32767)
		var sr := clampi(int(tanh(out_r[i] * norm * 1.15) * 30000.0), -32768, 32767)
		var k := i * 4
		pcm[k] = sl & 0xFF
		pcm[k + 1] = (sl >> 8) & 0xFF
		pcm[k + 2] = sr & 0xFF
		pcm[k + 3] = (sr >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = true
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav


## 1. CABIN LOUNGE (Lobby & Menu): Cozy bossa-nova electric Rhodes + sparkling marimba (Fmaj7 - Dm9 - Gm9 - C13, 108 bpm)
static func _synth_cabin_bossa() -> AudioStreamWAV:
	var spb := 60.0 / 108.0
	var bars := 8
	var n := int(float(bars * 4) * spb * SR)
	var bl := PackedFloat32Array(); bl.resize(n)
	var br := PackedFloat32Array(); br.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 202601
	var chords := [
		[53, 57, 60, 64], [50, 53, 57, 62], [55, 58, 62, 65], [48, 52, 58, 62],
		[53, 57, 60, 64], [52, 55, 59, 64], [55, 58, 62, 65], [48, 55, 58, 64],
	]
	var bass_roots := [41, 38, 43, 36, 41, 40, 43, 36]
	var mel := [
		[0.0, 69, 1.0], [1.5, 72, 0.75], [2.5, 74, 0.75], [3.5, 72, 0.75],
		[4.5, 69, 1.0], [6.0, 67, 0.75], [7.0, 65, 1.0],
		[8.0, 67, 1.0], [9.5, 70, 0.75], [10.5, 72, 0.75], [11.5, 69, 0.75],
		[12.5, 67, 1.2], [14.5, 64, 1.2],
		[16.0, 69, 0.75], [17.0, 72, 0.75], [18.0, 76, 1.25], [19.5, 74, 0.75],
		[20.5, 72, 1.0], [22.0, 69, 1.0], [23.0, 67, 1.0],
		[24.0, 70, 1.0], [25.5, 69, 0.75], [26.5, 67, 0.75], [27.5, 65, 0.75],
		[28.5, 67, 1.5], [30.5, 69, 1.2],
	]
	for b in bars:
		var t0 := float(b * 4) * spb
		for m in chords[b]:
			_add_note(bl, br, t0, spb * 1.4, int(m), 0.14, -0.35, "rhodes")
			_add_note(bl, br, t0 + spb * 1.5, spb * 1.1, int(m), 0.11, -0.25, "rhodes")
			_add_note(bl, br, t0 + spb * 3.0, spb * 0.9, int(m), 0.11, -0.30, "rhodes")
		_add_note(bl, br, t0, spb * 1.5, bass_roots[b], 0.30, 0.0, "bass")
		_add_note(bl, br, t0 + spb * 1.5, spb * 0.5, bass_roots[b] + 7, 0.22, 0.0, "bass")
		_add_note(bl, br, t0 + spb * 2.0, spb * 1.5, bass_roots[b], 0.28, 0.0, "bass")
		for s in 8:
			_add_perc(bl, br, t0 + float(s) * spb * 0.5, "shaker", 0.07 if s % 2 == 0 else 0.04, 0.45, rng)
		_add_perc(bl, br, t0 + spb * 0.0, "drum", 0.22, 0.0, rng)
		_add_perc(bl, br, t0 + spb * 2.5, "drum", 0.16, 0.0, rng)
		_add_perc(bl, br, t0 + spb * 1.5, "wood", 0.08, -0.4, rng)
	for mn in mel:
		_add_note(bl, br, float(mn[0]) * spb, float(mn[2]) * spb, int(mn[1]), 0.26, 0.28, "kalimba")
	return _finish_stereo(bl, br, spb * 0.75, 0.20)


## 5. RESCUE VICTORY FANFARE: Triumphant calypso steel-pan & sparkling celesta celebration (C major, 126 bpm)
static func _synth_victory_fanfare() -> AudioStreamWAV:
	var spb := 60.0 / 126.0
	var bars := 8
	var n := int(float(bars * 4) * spb * SR)
	var bl := PackedFloat32Array(); bl.resize(n)
	var br := PackedFloat32Array(); br.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 202699
	var chords := [
		[60, 64, 67, 71], [57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 67],
		[60, 64, 67, 72], [53, 57, 60, 65], [55, 59, 62, 67], [60, 64, 67, 72],
	]
	var bass_roots := [48, 45, 41, 43, 48, 41, 43, 48]
	var mel := [
		[0.0, 72, 0.5], [0.5, 76, 0.5], [1.0, 79, 1.0], [2.0, 84, 1.0], [3.0, 83, 0.75],
		[4.0, 81, 1.0], [5.0, 79, 0.75], [6.0, 76, 1.5],
		[8.0, 77, 0.75], [9.0, 81, 0.75], [10.0, 84, 1.0], [11.0, 81, 0.75],
		[12.0, 79, 1.25], [13.5, 74, 0.5], [14.0, 79, 1.5],
		[16.0, 84, 0.75], [17.0, 83, 0.75], [18.0, 81, 0.75], [19.0, 79, 0.75],
		[20.0, 81, 1.0], [21.0, 84, 0.75], [22.0, 86, 1.5],
		[24.0, 83, 0.75], [25.0, 86, 0.75], [26.0, 88, 1.25], [27.5, 86, 0.5],
		[28.0, 84, 2.5], [31.0, 79, 0.75],
	]
	for b in bars:
		var t0 := float(b * 4) * spb
		for m in chords[b]:
			_add_note(bl, br, t0, spb * 1.2, int(m), 0.13, -0.32, "rhodes")
			_add_note(bl, br, t0 + spb * 1.5, spb * 0.9, int(m), 0.11, 0.32, "rhodes")
			_add_note(bl, br, t0 + spb * 2.5, spb * 1.0, int(m), 0.12, -0.20, "rhodes")
		_add_note(bl, br, t0, spb * 1.2, bass_roots[b], 0.28, 0.0, "bass")
		_add_note(bl, br, t0 + spb * 1.5, spb * 0.7, bass_roots[b] + 7, 0.22, 0.0, "bass")
		_add_note(bl, br, t0 + spb * 2.5, spb * 1.0, bass_roots[b], 0.26, 0.0, "bass")
		for s in 8:
			_add_perc(bl, br, t0 + float(s) * spb * 0.5, "shaker", 0.07 if s % 2 == 0 else 0.04, 0.42, rng)
		_add_perc(bl, br, t0, "drum", 0.22, 0.0, rng)
		_add_perc(bl, br, t0 + spb * 2.0, "drum", 0.18, 0.0, rng)
		_add_perc(bl, br, t0 + spb * 1.0, "wood", 0.10, -0.38, rng)
		_add_perc(bl, br, t0 + spb * 3.0, "wood", 0.10, 0.38, rng)
	for mn in mel:
		_add_note(bl, br, float(mn[0]) * spb, float(mn[2]) * spb, int(mn[1]), 0.28, 0.20, "kalimba")
		_add_note(bl, br, float(mn[0]) * spb, float(mn[2]) * spb * 0.9, int(mn[1]) + 12, 0.10, -0.25, "celesta")
	return _finish_stereo(bl, br, spb * 0.5, 0.22)


## 2. SUNNY ISLAND DAY: Joyful pastel steel-pan / kalimba + breezy ukulele strums (G major, 118 bpm)
static func _synth_island_day() -> AudioStreamWAV:
	var spb := 60.0 / 118.0
	var bars := 8
	var n := int(float(bars * 4) * spb * SR)
	var bl := PackedFloat32Array(); bl.resize(n)
	var br := PackedFloat32Array(); br.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 202602
	var chords := [
		[55, 59, 62, 66], [52, 55, 59, 62], [48, 52, 55, 59], [50, 54, 57, 62],
		[55, 59, 62, 66], [57, 60, 64, 67], [48, 52, 55, 60], [50, 54, 57, 60],
	]
	var bass_roots := [43, 40, 36, 38, 43, 45, 36, 38]
	var mel := [
		[0.0, 71, 0.5], [0.5, 74, 0.5], [1.0, 76, 1.0], [2.0, 74, 0.5], [2.5, 71, 0.5], [3.0, 67, 1.0],
		[4.0, 71, 0.5], [4.5, 74, 0.5], [5.0, 79, 1.2], [6.5, 76, 0.5], [7.0, 74, 1.0],
		[8.0, 76, 0.75], [8.75, 74, 0.25], [9.0, 72, 1.0], [10.0, 71, 0.5], [10.5, 69, 0.5], [11.0, 67, 1.0],
		[12.0, 69, 1.0], [13.0, 71, 0.5], [13.5, 74, 0.5], [14.0, 74, 1.8],
		[16.0, 74, 0.5], [16.5, 76, 0.5], [17.0, 79, 1.0], [18.0, 78, 0.5], [18.5, 76, 0.5], [19.0, 74, 1.0],
		[20.0, 76, 0.5], [20.5, 79, 0.5], [21.0, 81, 1.2], [22.5, 79, 0.5], [23.0, 76, 1.0],
		[24.0, 79, 0.75], [24.75, 76, 0.25], [25.0, 74, 0.5], [25.5, 72, 0.5], [26.0, 71, 1.0], [27.0, 72, 1.0],
		[28.0, 74, 1.0], [29.0, 71, 1.0], [30.0, 67, 1.8],
	]
	for b in bars:
		var t0 := float(b * 4) * spb
		# Breezy island ukulele off-beat strums!
		for off in [0.5, 1.5, 2.5, 3.0, 3.5]:
			var delay := 0.0
			for m in chords[b]:
				_add_note(bl, br, t0 + off * spb + delay, spb * 0.42, int(m) + 12, 0.085, -0.45, "kalimba")
				delay += 0.014
		_add_note(bl, br, t0, spb * 1.4, bass_roots[b], 0.30, 0.0, "bass")
		_add_note(bl, br, t0 + spb * 2.0, spb * 0.9, bass_roots[b] + 7, 0.24, 0.0, "bass")
		_add_note(bl, br, t0 + spb * 3.0, spb * 0.9, bass_roots[b] + 5, 0.22, 0.0, "bass")
		for s in 8:
			_add_perc(bl, br, t0 + float(s) * spb * 0.5, "shaker", 0.08 if s % 2 == 1 else 0.04, 0.4, rng)
		_add_perc(bl, br, t0, "drum", 0.24, 0.0, rng)
		_add_perc(bl, br, t0 + spb * 2.0, "wood", 0.11, -0.35, rng)
		_add_perc(bl, br, t0 + spb * 2.5, "drum", 0.17, 0.0, rng)
	for mn in mel:
		_add_note(bl, br, float(mn[0]) * spb, float(mn[2]) * spb, int(mn[1]), 0.30, 0.22, "kalimba")
		_add_note(bl, br, float(mn[0]) * spb, float(mn[2]) * spb * 1.1, int(mn[1]) - 12, 0.11, -0.20, "rhodes")
	return _finish_stereo(bl, br, spb * 0.75, 0.22)


## 3. GLORIOUS SUNSET CAMP: Dreamy golden-hour harp & Rhodes 3/4 waltz (Eb major, 88 bpm)
static func _synth_sunset_waltz() -> AudioStreamWAV:
	var spb := 60.0 / 88.0
	var bars := 8
	var n := int(float(bars * 3) * spb * SR)
	var bl := PackedFloat32Array(); bl.resize(n)
	var br := PackedFloat32Array(); br.resize(n)
	var chords := [
		[51, 55, 58, 62], [48, 55, 58, 63], [56, 60, 63, 67], [58, 62, 65, 68],
		[51, 55, 58, 62], [53, 56, 60, 63], [56, 60, 63, 67], [58, 62, 65, 67],
	]
	var bass_roots := [39, 36, 44, 46, 39, 41, 44, 46]
	var mel := [
		[0.0, 70, 1.0], [1.0, 74, 1.0], [2.0, 75, 1.0],
		[3.0, 79, 2.0], [5.0, 75, 1.0],
		[6.0, 77, 1.5], [7.5, 75, 0.5], [8.0, 72, 1.0],
		[9.0, 74, 2.6],
		[12.0, 70, 1.0], [13.0, 75, 1.0], [14.0, 79, 1.0],
		[15.0, 77, 1.5], [16.5, 75, 0.5], [17.0, 72, 1.0],
		[18.0, 75, 1.0], [19.0, 74, 1.0], [20.0, 72, 1.0],
		[21.0, 70, 2.6],
	]
	for b in bars:
		var t0 := float(b * 3) * spb
		# Warm golden sunset pad + gentle 6-step harp arpeggio
		for m in chords[b]:
			_add_note(bl, br, t0, spb * 2.95, int(m), 0.08, -0.25, "pad")
		var arp := [0, 1, 2, 3, 2, 1]
		for ai in 6:
			_add_note(bl, br, t0 + float(ai) * spb * 0.5, spb * 0.9, int(chords[b][arp[ai]]) + 12, 0.14, 0.38, "celesta")
		_add_note(bl, br, t0, spb * 2.5, bass_roots[b], 0.28, 0.0, "bass")
	for mn in mel:
		_add_note(bl, br, float(mn[0]) * spb, float(mn[2]) * spb * 1.15, int(mn[1]), 0.28, -0.18, "rhodes")
	return _finish_stereo(bl, br, spb * 0.75, 0.28)


## 4. STARLIT NIGHT & ENCOUNTERS: Survivor/LOST twilight celesta + resonant tribal drum pulse (D minor, 84 bpm)
static func _synth_night_mystery() -> AudioStreamWAV:
	var spb := 60.0 / 84.0
	var bars := 8
	var n := int(float(bars * 4) * spb * SR)
	var bl := PackedFloat32Array(); bl.resize(n)
	var br := PackedFloat32Array(); br.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 202604
	var chords := [
		[50, 53, 57, 62], [46, 50, 53, 58], [43, 46, 50, 55], [45, 49, 52, 57],
		[50, 53, 57, 60], [46, 50, 53, 57], [48, 52, 55, 60], [45, 49, 55, 57],
	]
	var bass_roots := [38, 34, 31, 33, 38, 34, 36, 33]
	var mel := [
		[0.0, 74, 1.0], [1.0, 77, 0.5], [1.5, 76, 0.5], [2.0, 74, 1.0], [3.0, 69, 1.0],
		[4.0, 70, 1.5], [5.5, 69, 0.5], [6.0, 67, 1.8],
		[8.0, 69, 1.0], [9.0, 72, 0.5], [9.5, 70, 0.5], [10.0, 69, 1.0], [11.0, 65, 1.0],
		[12.0, 64, 1.8], [14.0, 69, 1.8],
		[16.0, 77, 1.0], [17.0, 81, 1.0], [18.0, 79, 1.0], [19.0, 76, 1.0],
		[20.0, 74, 1.5], [21.5, 72, 0.5], [22.0, 70, 1.8],
		[24.0, 72, 1.0], [25.0, 74, 1.0], [26.0, 76, 1.0], [27.0, 72, 1.0],
		[28.0, 73, 2.0], [30.0, 69, 1.8],
	]
	for b in bars:
		var t0 := float(b * 4) * spb
		for m in chords[b]:
			_add_note(bl, br, t0, spb * 3.9, int(m), 0.085, -0.20, "pad")
		_add_note(bl, br, t0, spb * 2.5, bass_roots[b], 0.28, 0.0, "bass")
		# Survivor-style hypnotic tribal heartbeat!
		_add_perc(bl, br, t0 + spb * 0.0, "drum", 0.32, 0.0, rng)
		_add_perc(bl, br, t0 + spb * 1.5, "drum", 0.20, 0.0, rng)
		_add_perc(bl, br, t0 + spb * 2.5, "wood", 0.12, -0.45, rng)
		_add_perc(bl, br, t0 + spb * 3.0, "shaker", 0.07, 0.45, rng)
	for mn in mel:
		_add_note(bl, br, float(mn[0]) * spb, float(mn[2]) * spb * 1.2, int(mn[1]), 0.28, 0.26, "celesta")
	return _finish_stereo(bl, br, spb * 0.75, 0.32)


# =================================================================== Gentle Procedural Ambient Weather Beds

static func _ensure_ambience() -> void:
	if not _amb_streams.is_empty():
		return
	_amb_streams["ocean_breeze"] = _build_bed("ocean_breeze")
	_amb_streams["tropical_rain"] = _build_bed("tropical_rain")
	_amb_streams["storm_wind"] = _build_bed("storm_wind")


static func _build_bed(kind: String) -> AudioStreamWAV:
	var n := int(4.0 * AMB_SR)
	var raw := PackedFloat32Array(); raw.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("tsi_amb_" + kind)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(AMB_SR)
		var w := rng.randf_range(-1.0, 1.0)
		if kind == "ocean_breeze":
			lp1 += 0.045 * (w - lp1)
			lp2 += 0.015 * (lp1 - lp2)
			var swell := 0.45 + 0.55 * (0.5 + 0.5 * sin(TAU * t / 4.0))
			raw[i] = lp2 * 2.1 * swell
		elif kind == "tropical_rain":
			lp1 += 0.22 * (w - lp1)
			var drop := rng.randf_range(-0.30, 0.30) if rng.randf() < 0.007 else 0.0
			raw[i] = lp1 * 0.52 + drop
		else:
			lp1 += 0.032 * (w - lp1)
			var gust := 0.55 + 0.45 * sin(TAU * t / 2.0)
			raw[i] = lp1 * 2.0 * gust + sin(TAU * 74.0 * t) * 0.04
	var cf := int(0.35 * AMB_SR)
	var looped := PackedFloat32Array(); looped.resize(n)
	for i in n:
		looped[i] = raw[i]
	for i in cf:
		var u := float(i) / float(cf)
		looped[i] = lerpf(raw[n - cf + i], raw[i], u)
	var pcm := PackedByteArray(); pcm.resize(n * 2)
	for i in n:
		var s := clampi(int(looped[i] * 25000.0), -32768, 32767)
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
