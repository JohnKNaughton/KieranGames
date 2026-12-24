extends Node
## SUPER SLOP BROS — Pass 2 Procedural Melee SFX & Multi-Stage Music Engine!
## 3 distinct stage battle tracks (Battlefield Heroic Rock, Final Sloppination Cosmic Synth,
## Goober Tropical Brass) + Menu groove + Powershield/Kill-Spark/Star-KO/Home-Run Bat/Item SFX!

const RATE := 22050
static var _shared_sfx_bank: Dictionary = {}
static var _shared_bgm_tracks: Dictionary = {}
var _sfx_bank: Dictionary = {}
var _sfx_players: Array = []
var _sfx_idx := 0
var _sfx_last_ms: Dictionary = {}
var _bgm_player: AudioStreamPlayer = null
var _bgm_tracks: Dictionary = {}
var _bgm_cur := ""
var music_level: int = 3 # 0=MUTE, 1=LOW, 2=MED, 3=FULL
var sfx_level: int = 3   # 0=MUTE, 1=LOW, 2=MED, 3=FULL
const VOL_LEVEL_DB := [-80.0, -14.0, -6.0, 0.0]


func set_music_level(lvl: int) -> void:
	music_level = clampi(lvl, 0, 3)
	if _bgm_player != null:
		_bgm_player.volume_db = -9.0 + float(VOL_LEVEL_DB[music_level])
		if music_level == 0 and _bgm_player.playing:
			_bgm_player.stop()
		elif music_level > 0 and _bgm_cur != "" and not _bgm_player.playing and _bgm_tracks.has(_bgm_cur):
			_bgm_player.stream = _bgm_tracks[_bgm_cur]
			_bgm_player.play()


func set_sfx_level(lvl: int) -> void:
	sfx_level = clampi(lvl, 0, 3)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _shared_sfx_bank.is_empty():
		_build_sfx_bank()
		_shared_sfx_bank = _sfx_bank
	else:
		_sfx_bank = _shared_sfx_bank
	for i in 20:
		var p := AudioStreamPlayer.new()
		p.bus = _safe_bus("SFX")
		add_child(p)
		_sfx_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = _safe_bus("Music")
	_bgm_player.volume_db = -9.0
	add_child(_bgm_player)
	_bgm_tracks = _shared_bgm_tracks
	# Synthesize ONLY menu BGM on entry (instant startup!); stage tracks build lazily & cache globally!
	_ensure_bgm("menu")


func _ensure_bgm(track: String) -> void:
	if _shared_bgm_tracks.has(track):
		return
	match track:
		"menu": _shared_bgm_tracks["menu"] = _build_bgm_menu()
		"battle": _shared_bgm_tracks["battle"] = _build_bgm_battle()
		"space": _shared_bgm_tracks["space"] = _build_bgm_space()
		"tropical": _shared_bgm_tracks["tropical"] = _build_bgm_tropical()
		"fountain": _shared_bgm_tracks["fountain"] = _build_bgm_fountain()
		"epic": _shared_bgm_tracks["epic"] = _build_bgm_epic()
		"rainbow": _shared_bgm_tracks["rainbow"] = _build_bgm_rainbow()
	_bgm_tracks = _shared_bgm_tracks


func _safe_bus(prefer: String) -> String:
	return prefer if AudioServer.get_bus_index(prefer) >= 0 else "Master"


func play_sfx(id: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if sfx_level <= 0 or not _sfx_bank.has(id) or _sfx_players.is_empty():
		return
	var now_ms := Time.get_ticks_msec()
	var prev_ms: int = int(_sfx_last_ms.get(id, -999))
	if now_ms - prev_ms < 24:
		return
	_sfx_last_ms[id] = now_ms
	var p: AudioStreamPlayer = _sfx_players[_sfx_idx % _sfx_players.size()]
	_sfx_idx += 1
	p.stream = _sfx_bank[id]
	p.volume_db = vol_db + float(VOL_LEVEL_DB[sfx_level])
	p.pitch_scale = clampf(pitch, 0.6, 1.65)
	p.play()


func play_music(track: String) -> void:
	if _bgm_player == null:
		return
	if track == "":
		_bgm_player.stop()
		_bgm_cur = ""
		return
	_ensure_bgm(track)
	if not _bgm_tracks.has(track):
		_bgm_player.stop()
		_bgm_cur = ""
		return
	_bgm_player.volume_db = -9.0 + float(VOL_LEVEL_DB[music_level])
	if music_level <= 0:
		_bgm_cur = track
		_bgm_player.stop()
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


static func clear_shared_cache() -> void:
	_shared_sfx_bank.clear()
	_shared_bgm_tracks.clear()


func _build_sfx_bank() -> void:
	_sfx_bank["hit_light"] = _synth_hit(0.09, 260.0, 90.0, 0.55)
	_sfx_bank["hit_med"] = _synth_hit(0.14, 210.0, 62.0, 0.78)
	_sfx_bank["hit_heavy"] = _synth_hit(0.24, 175.0, 42.0, 0.96)
	_sfx_bank["hit_spike"] = _synth_spike()
	_sfx_bank["killspark"] = _synth_killspark()
	_sfx_bank["homerun"] = _synth_homerun()
	_sfx_bank["parry"] = _synth_chord([1174.66, 1760.0, 2349.32], 0.16, 0.62)
	_sfx_bank["tech"] = _synth_tone(0.12, 680.0, 1440.0, 0.48, "tri")
	_sfx_bank["wavedash"] = _synth_wavedash()
	_sfx_bank["lcancel"] = _synth_tone(0.075, 1680.0, 2240.0, 0.36, "tri")
	_sfx_bank["crowd_cheer"] = _synth_crowd(0.95, true)
	_sfx_bank["crowd_gasp"] = _synth_crowd(0.46, false)
	_sfx_bank["star_ko"] = _synth_star_ko()
	_sfx_bank["item_get"] = _synth_chord([659.25, 880.0, 1318.5], 0.18, 0.52)
	_sfx_bank["heal"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.25, 0.5)
	_sfx_bank["final_smash"] = _synth_chord([261.63, 392.0, 523.25, 659.25, 1046.5], 0.65, 0.78)
	_sfx_bank["tipper"] = _synth_chord([1046.5, 1568.0, 2093.0], 0.14, 0.55)
	_sfx_bank["charge"] = _synth_tone(0.18, 440.0, 980.0, 0.42, "tri")
	_sfx_bank["taunt"] = _synth_chord([587.33, 880.0, 1174.66], 0.22, 0.46)
	_sfx_bank["hammer"] = _synth_hit(0.22, 195.0, 52.0, 0.92)
	_sfx_bank["boss_roar"] = _synth_hit(0.48, 120.0, 32.0, 0.96)
	_sfx_bank["boss_defeat"] = _synth_chord([261.63, 329.63, 392.0, 523.25, 659.25, 1046.5], 0.78, 0.85)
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
	# AAA Deluxe Nintendo Item, Stage & Move SFX!
	_sfx_bank["crate_break"] = _synth_crate_break()
	_sfx_bank["bumper"] = _synth_boing(0.24, 210.0, 690.0)
	_sfx_bank["spring"] = _synth_boing(0.28, 280.0, 920.0)
	_sfx_bank["grow"] = _synth_arpeggio([330.0, 392.0, 523.25, 659.25, 783.99, 1046.5], 0.44, 0.55)
	_sfx_bank["shrink"] = _synth_arpeggio([1046.5, 880.0, 698.46, 587.33, 440.0, 330.0], 0.40, 0.52)
	_sfx_bank["coin"] = _synth_arpeggio([987.77, 1318.51], 0.19, 0.50)
	_sfx_bank["warp_up"] = _synth_tone(0.46, 360.0, 1860.0, 0.56, "tri")
	_sfx_bank["warp_boom"] = _synth_killspark()
	_sfx_bank["fire_stream"] = _synth_fire_burst()
	_sfx_bank["stage_shift"] = _synth_chord([220.0, 329.63, 440.0, 659.25], 0.48, 0.60)
	_sfx_bank["final_cutin"] = _synth_final_cutin()
	_sfx_bank["warp_pad"] = _synth_arpeggio([587.33, 880.0, 1174.66, 1760.0], 0.28, 0.52)
	_sfx_bank["lightning"] = _synth_spike()
	# Gold-Master Commercial Polish SFX!
	_sfx_bank["victory"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 987.77, 1046.5], 0.72, 0.62)
	_sfx_bank["freeze"] = _synth_chord([1318.51, 1760.0, 2637.02], 0.34, 0.52)
	_sfx_bank["honk"] = _synth_honk()
	_sfx_bank["crit"] = _synth_arpeggio([1174.66, 1567.98, 2349.32], 0.20, 0.62)
	_sfx_bank["sudden_death"] = _synth_chord([196.0, 277.18, 392.0, 554.37], 0.62, 0.72)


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


static func _synth_killspark() -> AudioStreamWAV:
	# Massive dramatic Kill-Screen thunder crack + deep bass drop!
	var n := int(0.45 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 2001
	for i in n:
		var k := float(i) / float(n)
		var env := pow(1.0 - k, 1.5)
		var freq := lerpf(240.0, 34.0, pow(k, 0.5))
		ph += TAU * freq / float(RATE)
		var t := float(i) / float(RATE)
		var zing := sin(t * TAU * 1980.0) * (1.0 - minf(1.0, k * 5.0)) * 0.45
		var thunder := sin(ph) * 0.8 + rng.randf_range(-1.0, 1.0) * 0.55 * (1.0 - k)
		buf[i] = clampf((thunder + zing) * 1.3, -1.0, 1.0) * env * 0.94
	return _pack_wav(buf)


static func _synth_homerun() -> AudioStreamWAV:
	# Iconic metallic Smash Home-Run Bat PING!!
	var n := int(0.55 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		var k := float(i) / float(n)
		var t := float(i) / float(RATE)
		var env := pow(1.0 - k, 1.35)
		var ping := sin(t * TAU * 1568.0) * 0.5 + sin(t * TAU * 2349.0) * 0.35 + sin(t * TAU * 3136.0) * 0.25
		var crack := sin(t * TAU * lerpf(320.0, 65.0, minf(1.0, k * 6.0))) * (1.0 - minf(1.0, k * 6.0)) * 0.6
		buf[i] = clampf((ping + crack) * env * 0.85, -1.0, 1.0)
	return _pack_wav(buf)


static func _synth_star_ko() -> AudioStreamWAV:
	# Whistling fall + bright twinkling star DING at the end!
	var n := int(0.95 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		var t := float(i) / float(RATE)
		if k < 0.78:
			var w := k / 0.78
			var freq := lerpf(980.0, 260.0, w)
			ph += TAU * freq / float(RATE)
			buf[i] = sin(ph) * (1.0 - w * 0.65) * 0.35
		else:
			var d := (k - 0.78) / 0.22
			var env := pow(1.0 - d, 1.5)
			buf[i] = (sin(t * TAU * 2093.0) * 0.55 + sin(t * TAU * 3136.0) * 0.35) * env * 0.62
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


static func _synth_wavedash() -> AudioStreamWAV:
	# Iconic crisp Melee wavedash friction skid + airy snap!
	var n := int(0.14 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 200111
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var k := float(i) / float(n)
		var t := float(i) / float(RATE)
		var env := minf(1.0, k * 28.0) * pow(1.0 - k, 1.7)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.38)
		hp = raw - lp
		var snap := sin(t * TAU * lerpf(1350.0, 480.0, k)) * (1.0 - minf(1.0, k * 5.0)) * 0.28
		buf[i] = clampf((hp * 0.52 + lp * 0.18 + snap) * env * 0.56, -1.0, 1.0)
	return _pack_wav(buf)


static func _synth_crowd(dur: float, cheer: bool) -> AudioStreamWAV:
	# Exciting Melee arena crowd roar ("YEEEAH!") or dramatic gasp ("OHHH!")
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8081 if cheer else 8082
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var k := float(i) / float(n)
		var t := float(i) / float(RATE)
		var atk := minf(1.0, k * (4.5 if cheer else 9.0))
		var rel := pow(1.0 - k, 1.15 if cheer else 1.65)
		var env := atk * rel
		var raw := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, raw, 0.14 if cheer else 0.09)
		lp2 = lerpf(lp2, lp1, 0.22)
		var band := lp1 - lp2 * 0.55
		var form_f := lerpf(320.0, 560.0, k) if cheer else lerpf(420.0, 260.0, k)
		var voices := (sin(t * TAU * form_f) * 0.16 + sin(t * TAU * form_f * 1.498) * 0.12 + sin(t * TAU * form_f * 1.26) * 0.08) * (0.65 + 0.35 * sin(t * 26.0))
		buf[i] = clampf((band * 1.45 + voices) * env * (0.48 if cheer else 0.42), -1.0, 1.0)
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
		buf[i] = (acc / float(maxi(1, freqs.size()))) * env * amp
	return _pack_wav(buf)


static func _synth_arpeggio(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var cnt := maxi(1, freqs.size())
	var seg := maxi(1, n / cnt)
	for i in n:
		var si := mini(cnt - 1, i / seg)
		var loc := float(i - si * seg) / float(seg)
		var f: float = float(freqs[si])
		var t := float(i) / float(RATE)
		var env := minf(1.0, loc * 18.0) * pow(1.0 - loc * 0.65, 1.2) * (1.0 - float(i) / float(n) * 0.25)
		var sq := 1.0 if fmod(t * f, 1.0) < 0.35 else -1.0
		buf[i] = (sin(t * TAU * f) * 0.65 + sq * 0.35) * env * amp
	return _pack_wav(buf)


static func _synth_boing(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := minf(1.0, k * 22.0) * pow(1.0 - k, 1.35)
		var wob := sin(k * TAU * 4.5) * (1.0 - k) * 95.0
		var freq := lerpf(f0, f1, pow(k, 0.55)) + wob
		ph += TAU * maxf(60.0, freq) / float(RATE)
		buf[i] = (sin(ph) * 0.72 + sin(ph * 2.0) * 0.28) * env * 0.65
	return _pack_wav(buf)


static func _synth_crate_break() -> AudioStreamWAV:
	var n := int(0.28 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp := 0.0
	for i in n:
		var k := float(i) / float(n)
		var t := float(i) / float(RATE)
		var env := pow(1.0 - k, 1.75)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.32)
		var crack := sin(t * TAU * lerpf(420.0, 110.0, k)) * 0.45 + sin(t * TAU * 780.0) * (1.0 - minf(1.0, k * 6.0)) * 0.35
		buf[i] = clampf((raw * 0.55 + lp * 0.35 + crack) * env * 0.85, -1.0, 1.0)
	return _pack_wav(buf)


static func _synth_fire_burst() -> AudioStreamWAV:
	var n := int(0.18 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9191
	var lp := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := sin(k * PI) * 0.55
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		buf[i] = clampf((lp * 1.4 + rng.randf_range(-0.35, 0.35)) * env, -1.0, 1.0)
	return _pack_wav(buf)


static func _synth_final_cutin() -> AudioStreamWAV:
	var n := int(0.55 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		var t := float(i) / float(RATE)
		var env := minf(1.0, k * 32.0) * pow(1.0 - k, 1.15)
		var sub_f := lerpf(150.0, 46.0, pow(k, 0.4))
		ph += TAU * sub_f / float(RATE)
		var shimmer := (sin(t * TAU * 880.0) + sin(t * TAU * 1318.5) + sin(t * TAU * 1760.0)) * 0.22
		buf[i] = clampf((sin(ph) * 0.72 + shimmer) * env * 0.88, -1.0, 1.0)
	return _pack_wav(buf)


static func _synth_honk() -> AudioStreamWAV:
	# Expressive cartoon goose/horn HONK!!
	var n := int(0.24 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / float(n)
		var env := minf(1.0, k * 24.0) * pow(1.0 - k, 1.2)
		var freq := lerpf(395.0, 325.0, k) + sin(k * TAU * 3.0) * 18.0
		ph += freq / float(RATE)
		var frac := ph - floorf(ph)
		var saw := frac * 2.0 - 1.0
		var nasal := sin(ph * TAU * 2.0) * 0.45 + sin(ph * TAU * 3.0) * 0.35 + saw * 0.35
		buf[i] = clampf(nasal * env * 0.62, -1.0, 1.0)
	return _pack_wav(buf)


static func _midi_hz(m: int) -> float:
	return 440.0 * pow(2.0, float(m - 69) / 12.0)


static func _build_seq(bpm: float, lead: Array, bass: Array, duty: float, seed_val: int) -> AudioStreamWAV:
	var step_s := 60.0 / bpm / 2.0
	var steps := lead.size()
	var total := int(float(steps) * step_s * float(RATE))
	var buf := PackedFloat32Array()
	buf.resize(total)
	var s_len := int(step_s * float(RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for s in steps:
		var lf := _midi_hz(int(lead[s])) if int(lead[s]) > 0 else 0.0
		var bf := _midi_hz(int(bass[s % bass.size()]))
		for j in s_len:
			var idx := s * s_len + j
			if idx >= total:
				break
			var k := float(j) / float(s_len)
			var t := float(idx) / float(RATE)
			var b_env := pow(1.0 - k, 1.05)
			var b_ph := fmod(t * bf, 1.0)
			var b_val := ((b_ph * 2.0 - 1.0) * 0.32 + sin(t * TAU * bf) * 0.50 + sin(t * TAU * bf * 0.5) * 0.22) * b_env * 0.27
			var l_val := 0.0
			if lf > 0.0:
				var l_env := minf(1.0, k * 16.0) * pow(1.0 - k, 0.72)
				var ph := fmod(t * lf, 1.0)
				l_val = ((1.0 if ph < duty else -1.0) * 0.44 + sin(t * TAU * lf * 1.003) * 0.44 + sin(t * TAU * lf * 2.0) * 0.12) * l_env * 0.22
			var drum := 0.0
			if s % 4 == 0:
				drum += sin(TAU * lerpf(135.0, 40.0, minf(1.0, k * 3.5)) * k * step_s) * pow(1.0 - minf(1.0, k * 3.5), 2.0) * 0.26
			elif s % 4 == 2:
				drum += rng.randf_range(-1.0, 1.0) * pow(1.0 - minf(1.0, k * 4.0), 2.0) * 0.19
			if s % 2 == 1 and k < 0.18:
				drum += rng.randf_range(-1.0, 1.0) * pow(1.0 - k / 0.18, 2.2) * 0.06
			buf[idx] = clampf(b_val + l_val + drum, -0.95, 0.95)
	# Seamless 64-sample loop crossfade to eliminate any loop-boundary click!
	var xf := mini(64, total / 8)
	for xi in xf:
		var a := float(xi) / float(xf)
		buf[xi] *= a
		buf[total - 1 - xi] *= a
	return _pack_wav(buf, true)


static func _build_bgm_menu() -> AudioStreamWAV:
	return _build_seq(128.0, [
		64, 67, 71, 74, 76, 0, 74, 71, 72, 71, 69, 67, 69, 0, 67, 64,
		64, 67, 71, 74, 79, 0, 76, 74, 72, 74, 76, 74, 71, 0, 67, 69,
	], [
		40, 40, 47, 40, 43, 43, 50, 43, 45, 45, 52, 45, 47, 47, 45, 43,
		40, 40, 47, 40, 43, 43, 50, 43, 48, 48, 50, 50, 47, 47, 43, 45,
	], 0.35, 1001)


static func _build_bgm_battle() -> AudioStreamWAV:
	return _build_seq(154.0, [
		69, 0, 72, 76, 79, 0, 76, 74, 72, 74, 76, 0, 71, 0, 69, 67,
		69, 0, 72, 76, 81, 0, 79, 76, 74, 76, 79, 76, 74, 72, 71, 0,
		76, 76, 79, 81, 83, 0, 81, 79, 76, 0, 74, 72, 74, 76, 71, 0,
		72, 74, 76, 79, 81, 79, 76, 74, 76, 0, 72, 71, 69, 0, 69, 0,
	], [
		45, 45, 52, 45, 45, 45, 52, 45, 41, 41, 48, 41, 43, 43, 50, 43,
		45, 45, 52, 45, 45, 45, 52, 45, 43, 43, 50, 43, 40, 40, 47, 40,
		48, 48, 55, 48, 50, 50, 57, 50, 45, 45, 52, 45, 43, 43, 50, 43,
		41, 41, 48, 41, 43, 43, 50, 43, 45, 45, 43, 43, 45, 45, 52, 45,
	], 0.25, 2026)


static func _build_bgm_space() -> AudioStreamWAV:
	# Final Sloppination / Cantina / Asteroid epic dark-cosmic 164 BPM anthem!
	return _build_seq(164.0, [
		64, 67, 71, 76, 75, 0, 71, 67, 64, 67, 71, 79, 76, 0, 75, 71,
		72, 76, 79, 84, 83, 0, 79, 76, 74, 77, 81, 79, 76, 74, 71, 0,
		76, 0, 75, 76, 79, 0, 76, 71, 72, 0, 71, 72, 76, 0, 71, 67,
		69, 71, 72, 76, 75, 76, 79, 83, 84, 0, 79, 76, 75, 0, 76, 0,
	], [
		40, 40, 47, 40, 40, 40, 47, 40, 40, 40, 47, 40, 43, 43, 47, 47,
		48, 48, 55, 48, 47, 47, 54, 47, 45, 45, 52, 45, 47, 47, 43, 43,
		40, 40, 47, 40, 43, 43, 50, 43, 48, 48, 55, 48, 47, 47, 43, 43,
		45, 45, 48, 48, 47, 47, 51, 51, 48, 48, 47, 47, 47, 47, 40, 40,
	], 0.18, 3030)


static func _build_bgm_tropical() -> AudioStreamWAV:
	# Goober Dreamland / Cloudperch buoyant upbeat 146 BPM island-sky theme!
	return _build_seq(146.0, [
		72, 76, 79, 84, 0, 81, 79, 76, 74, 77, 81, 79, 0, 76, 74, 72,
		72, 76, 79, 84, 86, 84, 81, 79, 76, 79, 81, 84, 83, 0, 79, 0,
		81, 0, 84, 81, 79, 0, 76, 72, 74, 77, 81, 79, 76, 74, 72, 0,
		76, 79, 84, 86, 88, 86, 84, 81, 79, 76, 74, 72, 72, 0, 0, 0,
	], [
		48, 48, 55, 48, 53, 53, 60, 53, 50, 50, 57, 50, 55, 55, 50, 55,
		48, 48, 55, 48, 53, 53, 60, 53, 52, 52, 55, 55, 55, 55, 50, 55,
		53, 53, 60, 53, 48, 48, 55, 48, 50, 50, 57, 50, 55, 55, 48, 48,
		48, 48, 53, 53, 55, 55, 57, 57, 55, 55, 50, 50, 48, 48, 55, 48,
	], 0.42, 4040)


static func _build_bgm_fountain() -> AudioStreamWAV:
	# Fountain of Slop / Hy-Slop / Shard Spire sweeping magical orchestral waltz!
	return _build_seq(138.0, [
		74, 77, 81, 86, 0, 84, 81, 79, 77, 79, 81, 77, 76, 0, 74, 0,
		74, 77, 81, 86, 88, 86, 84, 81, 79, 81, 84, 81, 79, 77, 76, 0,
		81, 0, 84, 86, 88, 0, 86, 84, 81, 0, 79, 77, 79, 81, 76, 0,
		77, 79, 81, 84, 86, 84, 81, 77, 76, 77, 79, 76, 74, 0, 0, 0,
	], [
		50, 57, 62, 50, 57, 62, 48, 55, 60, 48, 55, 60, 46, 53, 58, 45,
		50, 57, 62, 50, 57, 62, 48, 55, 60, 45, 52, 57, 45, 52, 57, 45,
		46, 53, 58, 48, 55, 60, 50, 57, 62, 48, 55, 60, 46, 53, 58, 45,
		46, 53, 58, 48, 55, 60, 45, 52, 57, 45, 52, 57, 50, 57, 62, 50,
	], 0.48, 5050)


static func _build_bgm_epic() -> AudioStreamWAV:
	# Shard of Eternity Spire & Boss Showdown 160 BPM dark heroic orchestral rock!
	return _build_seq(160.0, [
		62, 0, 65, 69, 74, 0, 73, 74, 77, 0, 76, 74, 73, 0, 69, 0,
		62, 0, 65, 69, 77, 0, 76, 74, 70, 72, 74, 76, 77, 76, 74, 73,
		74, 74, 77, 81, 82, 0, 81, 79, 77, 0, 74, 72, 70, 72, 73, 0,
		74, 76, 77, 81, 86, 84, 81, 79, 77, 76, 74, 73, 74, 0, 69, 0,
	], [
		38, 38, 45, 38, 38, 38, 45, 38, 34, 34, 41, 34, 33, 33, 40, 33,
		38, 38, 45, 38, 38, 38, 45, 38, 34, 34, 41, 34, 33, 33, 37, 40,
		34, 34, 41, 34, 36, 36, 43, 36, 38, 38, 45, 38, 34, 34, 33, 33,
		34, 34, 36, 36, 38, 38, 41, 41, 34, 34, 33, 33, 38, 38, 45, 38,
	], 0.22, 6060)


static func _build_bgm_rainbow() -> AudioStreamWAV:
	# Rainbow Road-Slop 158 BPM bright neon arcade synthwave!
	return _build_seq(158.0, [
		72, 76, 79, 84, 83, 79, 76, 79, 74, 77, 81, 86, 84, 81, 79, 76,
		72, 76, 79, 88, 86, 84, 81, 79, 77, 81, 84, 86, 84, 83, 79, 0,
		84, 0, 83, 84, 86, 0, 84, 81, 79, 0, 76, 79, 81, 79, 76, 74,
		72, 74, 76, 79, 81, 84, 86, 88, 91, 0, 88, 86, 84, 0, 79, 0,
	], [
		48, 55, 48, 55, 52, 59, 52, 59, 50, 57, 50, 57, 55, 62, 55, 62,
		48, 55, 48, 55, 53, 60, 53, 60, 50, 57, 55, 62, 48, 55, 48, 55,
		53, 60, 53, 60, 50, 57, 50, 57, 48, 55, 48, 55, 55, 62, 55, 62,
		53, 60, 55, 62, 57, 64, 55, 62, 53, 60, 55, 62, 48, 55, 48, 55,
	], 0.32, 7070)
