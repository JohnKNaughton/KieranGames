extends Node
## SUPER SLOP BROS — Procedural Melee SFX & Battle Music Synthesizer!
## 100% pure PCM WAV buffers (zero external files, zero crashes under --audio-driver Dummy).

const RATE := 22050
var _sfx_bank: Dictionary = {}
var _sfx_players: Array = []
var _sfx_idx := 0
var _bgm_player: AudioStreamPlayer = null
var _bgm_tracks: Dictionary = {}
var _bgm_cur := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_sfx_bank()
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = _safe_bus("SFX")
		add_child(p)
		_sfx_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = _safe_bus("Music")
	_bgm_player.volume_db = -9.0
	add_child(_bgm_player)
	_bgm_tracks["menu"] = _build_bgm_menu()
	_bgm_tracks["battle"] = _build_bgm_battle()


func _safe_bus(prefer: String) -> String:
	return prefer if AudioServer.get_bus_index(prefer) >= 0 else "Master"


func play_sfx(id: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if not _sfx_bank.has(id) or _sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_idx % _sfx_players.size()]
	_sfx_idx += 1
	p.stream = _sfx_bank[id]
	p.volume_db = vol_db
	p.pitch_scale = clampf(pitch, 0.65, 1.55)
	p.play()


func play_music(track: String) -> void:
	if _bgm_player == null:
		return
	if track == "" or not _bgm_tracks.has(track):
		_bgm_player.stop()
		_bgm_cur = ""
		return
	if _bgm_cur == track and _bgm_player.playing:
		return
	_bgm_cur = track
	_bgm_player.stream = _bgm_tracks[track]
	_bgm_player.play()


func stop_all() -> void:
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_cur = ""
	for p in _sfx_players:
		if p != null and is_instance_valid(p):
			(p as AudioStreamPlayer).stop()


func _build_sfx_bank() -> void:
	_sfx_bank["hit_light"] = _synth_hit(0.09, 260.0, 90.0, 0.55)
	_sfx_bank["hit_med"] = _synth_hit(0.14, 210.0, 62.0, 0.78)
	_sfx_bank["hit_heavy"] = _synth_hit(0.24, 175.0, 42.0, 0.96)
	_sfx_bank["hit_spike"] = _synth_spike()
	_sfx_bank["shine"] = _synth_tone(0.11, 1320.0, 1760.0, 0.55, "tri")
	_sfx_bank["laser"] = _synth_tone(0.10, 1180.0, 310.0, 0.45, "saw")
	_sfx_bank["jump"] = _synth_tone(0.11, 240.0, 560.0, 0.36, "tri")
	_sfx_bank["djump"] = _synth_tone(0.13, 360.0, 780.0, 0.40, "tri")
	_sfx_bank["dodge"] = _synth_whoosh(0.12)
	_sfx_bank["shield_hit"] = _synth_tone(0.08, 620.0, 420.0, 0.45, "sq")
	_sfx_bank["shield_break"] = _synth_shatter()
	_sfx_bank["grab"] = _synth_tone(0.07, 320.0, 480.0, 0.42, "sq")
	_sfx_bank["ko"] = _synth_ko()
	_sfx_bank["ui_move"] = _synth_tone(0.045, 580.0, 720.0, 0.28, "tri")
	_sfx_bank["ui_ok"] = _synth_chord([523.25, 659.25, 783.99], 0.16, 0.42)
	_sfx_bank["ui_back"] = _synth_tone(0.09, 440.0, 260.0, 0.34, "tri")
	_sfx_bank["count"] = _synth_chord([440.0, 659.25], 0.14, 0.45)
	_sfx_bank["go"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.34, 0.58)
	_sfx_bank["game"] = _synth_chord([293.66, 440.0, 587.33, 880.0], 0.55, 0.65)


static func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


static func _synth_hit(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 17.0)
	for i in n:
		var k := float(i) / float(n)
		var env := pow(1.0 - k, 2.2)
		var freq := lerpf(f0, f1, k)
		ph += TAU * freq / float(RATE)
		var punch := sin(ph) * 0.65 + (1.0 if sin(ph * 1.5) > 0.0 else -1.0) * 0.2
		var crack := rng.randf_range(-1.0, 1.0) * (1.0 - minf(1.0, k * 4.5)) * 0.65
		buf[i] = (punch + crack) * env * amp
	return _pack_wav(buf)


static func _synth_spike() -> AudioStreamWAV:
	var n := int(0.32 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in n:
		var k := float(i) / float(n)
		var env := pow(1.0 - k, 1.8)
		var freq := lerpf(920.0, 58.0, pow(k, 0.55))
		ph += TAU * freq / float(RATE)
		var sig := sin(ph) * 0.72 + rng.randf_range(-1.0, 1.0) * 0.35 * (1.0 - k)
		buf[i] = clampf(sig * 1.4, -1.0, 1.0) * env * 0.92
	return _pack_wav(buf)


static func _synth_tone(dur: float, f0: float, f1: float, amp: float, wave: String) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := minf(1.0, k * 14.0) * pow(1.0 - k, 1.5)
		var freq := lerpf(f0, f1, k)
		ph += freq / float(RATE)
		var frac := ph - floorf(ph)
		var w := 0.0
		match wave:
			"sq":
				w = 1.0 if frac < 0.5 else -1.0
			"saw":
				w = frac * 2.0 - 1.0
			"tri":
				w = 1.0 - absf(frac * 4.0 - 2.0)
			_:
				w = sin(ph * TAU)
		buf[i] = w * env * amp
	return _pack_wav(buf)


static func _synth_whoosh(dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var lp := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := sin(k * PI) * 0.42
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.25)
		buf[i] = lp * env
	return _pack_wav(buf)


static func _synth_shatter() -> AudioStreamWAV:
	var n := int(0.38 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in n:
		var k := float(i) / float(n)
		var env := pow(1.0 - k, 1.4)
		var t := float(i) / float(RATE)
		var glass := sin(t * TAU * 2240.0) * 0.28 + sin(t * TAU * 3190.0) * 0.22 + rng.randf_range(-1.0, 1.0) * 0.55
		buf[i] = glass * env * 0.72
	return _pack_wav(buf)


static func _synth_ko() -> AudioStreamWAV:
	var n := int(0.62 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1999
	var lp := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := pow(1.0 - k, 1.55)
		var freq := lerpf(165.0, 36.0, k)
		ph += TAU * freq / float(RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var boom := sin(ph) * 0.65 + lp * 0.75
		buf[i] = clampf(boom * 1.35, -1.0, 1.0) * env * 0.85
	return _pack_wav(buf)


static func _synth_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var k := float(i) / float(n)
		var env := minf(1.0, k * 24.0) * pow(1.0 - k, 1.6)
		var t := float(i) / float(RATE)
		var acc := 0.0
		for f in freqs:
			acc += sin(t * TAU * float(f)) * 0.65 + sin(t * TAU * float(f) * 2.0) * 0.22
		buf[i] = (acc / float(max(1, freqs.size()))) * env * amp
	return _pack_wav(buf)


static func _midi_hz(m: int) -> float:
	return 440.0 * pow(2.0, float(m - 69) / 12.0)


static func _build_bgm_menu() -> AudioStreamWAV:
	# Punchy Melee-menu-inspired heroic brass/synth 8-bar loop at 128 BPM
	var step_s := 60.0 / 128.0 / 2.0 # 8th note
	var steps := 32
	var total := int(float(steps) * step_s * float(RATE))
	var buf := PackedFloat32Array()
	buf.resize(total)
	var lead := [64, 67, 71, 74, 76, 0, 74, 71, 72, 71, 69, 67, 69, 0, 67, 64,
		64, 67, 71, 74, 79, 0, 76, 74, 72, 74, 76, 74, 71, 0, 67, 69]
	var bass := [40, 40, 47, 40, 43, 43, 50, 43, 45, 45, 52, 45, 47, 47, 45, 43,
		40, 40, 47, 40, 43, 43, 50, 43, 48, 48, 50, 50, 47, 47, 43, 45]
	var s_len := int(step_s * float(RATE))
	for s in steps:
		var lf := _midi_hz(int(lead[s])) if int(lead[s]) > 0 else 0.0
		var bf := _midi_hz(int(bass[s]))
		for j in s_len:
			var idx := s * s_len + j
			if idx >= total:
				break
			var k := float(j) / float(s_len)
			var t := float(idx) / float(RATE)
			var b_env := pow(1.0 - k, 1.2)
			var b_val := (sin(t * TAU * bf) * 0.6 + sin(t * TAU * bf * 2.0) * 0.25) * b_env * 0.28
			var l_val := 0.0
			if lf > 0.0:
				var l_env := minf(1.0, k * 14.0) * pow(1.0 - k, 0.8)
				var ph := fmod(t * lf, 1.0)
				l_val = ((1.0 if ph < 0.35 else -1.0) * 0.45 + sin(t * TAU * lf) * 0.55) * l_env * 0.22
			# Light snare/hat pulse
			var kick := sin(TAU * lerpf(110.0, 42.0, minf(1.0, k * 3.0)) * k * step_s) * pow(1.0 - minf(1.0, k * 3.2), 2.0) * 0.22 if (s % 4 == 0) else 0.0
			buf[idx] = clampf(b_val + l_val + kick, -0.95, 0.95)
	return _pack_wav(buf, true)


static func _build_bgm_battle() -> AudioStreamWAV:
	# High-octane 152 BPM Melee Battlefield rock-orchestral synth loop!
	var step_s := 60.0 / 152.0 / 2.0
	var steps := 64
	var total := int(float(steps) * step_s * float(RATE))
	var buf := PackedFloat32Array()
	buf.resize(total)
	var lead := [
		69, 0, 72, 76, 79, 0, 76, 74, 72, 74, 76, 0, 71, 0, 69, 67,
		69, 0, 72, 76, 81, 0, 79, 76, 74, 76, 79, 76, 74, 72, 71, 0,
		76, 76, 79, 81, 83, 0, 81, 79, 76, 0, 74, 72, 74, 76, 71, 0,
		72, 74, 76, 79, 81, 79, 76, 74, 76, 0, 72, 71, 69, 0, 69, 0,
	]
	var bass := [
		45, 45, 52, 45, 45, 45, 52, 45, 41, 41, 48, 41, 43, 43, 50, 43,
		45, 45, 52, 45, 45, 45, 52, 45, 43, 43, 50, 43, 40, 40, 47, 40,
		48, 48, 55, 48, 50, 50, 57, 50, 45, 45, 52, 45, 43, 43, 50, 43,
		41, 41, 48, 41, 43, 43, 50, 43, 45, 45, 43, 43, 45, 45, 52, 45,
	]
	var s_len := int(step_s * float(RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for s in steps:
		var lf := _midi_hz(int(lead[s])) if int(lead[s]) > 0 else 0.0
		var bf := _midi_hz(int(bass[s]))
		for j in s_len:
			var idx := s * s_len + j
			if idx >= total:
				break
			var k := float(j) / float(s_len)
			var t := float(idx) / float(RATE)
			var b_env := pow(1.0 - k, 1.1)
			var b_ph := fmod(t * bf, 1.0)
			var b_val := ((b_ph * 2.0 - 1.0) * 0.4 + sin(t * TAU * bf) * 0.6) * b_env * 0.26
			var l_val := 0.0
			if lf > 0.0:
				var l_env := minf(1.0, k * 16.0) * pow(1.0 - k, 0.75)
				var ph := fmod(t * lf, 1.0)
				l_val = ((1.0 if ph < 0.25 else -1.0) * 0.5 + sin(t * TAU * lf * 1.003) * 0.5) * l_env * 0.22
			var drum := 0.0
			if s % 4 == 0:
				drum += sin(TAU * lerpf(130.0, 40.0, minf(1.0, k * 3.5)) * k * step_s) * pow(1.0 - minf(1.0, k * 3.5), 2.0) * 0.28
			elif s % 4 == 2:
				drum += rng.randf_range(-1.0, 1.0) * pow(1.0 - minf(1.0, k * 4.0), 2.0) * 0.22
			buf[idx] = clampf(b_val + l_val + drum, -0.95, 0.95)
	return _pack_wav(buf, true)
