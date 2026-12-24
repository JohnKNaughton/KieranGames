extends Node
## Shard of Eternity: pure-GDScript procedural GRIMDARK adaptive soundtrack — 5 distinct dark scores!
## Every realm (Chapters I-V) has its own original dark composition, bespoke combat score, and ambient bed:
##   Ch. I   — Vale of Solmere:      "Ashes of the Petrified Vale"   (D Phrygian — funeral bell, dark cello, grave-lute)
##   Ch. II  — Blighted Marshes:     "Mire of the Drowned King"      (C# Locrian/Phrygian — tritone bog drone, ghostly choir)
##   Ch. III — Ember Forges:         "Crucible of Iron & Ash"        (E Phrygian Industrial — anvil clangs, doom war-horns)
##   Ch. IV  — Frozen Spire:         "Elegy of the Dead Glacier"     (F# Bleak Minor — frozen organ, pale choir, cold chimes)
##   Ch. V   — High Castle Sanctuary:"Requiem of the Shattered Sun"  (C Harmonic Minor — gothic pipe organ & choir requiem)
## Zero binary assets (100% code-only). Hushes Goober Lagoon's "Music" bus on enter & restores on exit.

const SR := 18000  # Rich, naturally dark gothic synthesis rate; builds all 5 chapters quickly on background thread

var _music_explore: AudioStreamPlayer
var _music_explore_xfade: AudioStreamPlayer
var _music_mystery: AudioStreamPlayer
var _music_combat: AudioStreamPlayer
var _music_combat_xfade: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _bark_pool: Array[AudioStreamPlayer] = []
var _bark_idx := 0
var _voice_cache: Dictionary = {}
var _voice_duck := 1.0
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _sfx_idx := 0

var _goober_hushed := false
var _muted := false
var _started := false
var _music_ready := false
var _all_chapters_ready := false
var _combat_count := 0
var _boss_active := false
var _near_shrine := false
var _sun_sight_active := false
var _chapter_mood := 1
var _active_loaded_chapter := 0
var _victory_party := false
var _active_loaded_party := false

var _w_explore := 1.0
var _w_mystery := 0.16
var _w_combat := 0.0
var _xfade_in := 1.0
var _xfade_out := 0.0

var _thread: Thread = null
var _party_thread: Thread = null
var _cancel := false
var _built_chapters: Dictionary = {}  # int chapter -> {"explore", "combat", "mystery", "ambience", "title"}
var _built_party_chapters: Dictionary = {}  # int chapter -> festive major-key victory remix!
var _priority_chapter := 1
var _mutex := Mutex.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hush_goober()
	_setup_buses()

	_music_explore = _make_player("SOE_Music", -4.0)
	_music_explore_xfade = _make_player("SOE_Music", -80.0)
	_music_mystery = _make_player("SOE_Music", -24.0)
	_music_combat = _make_player("SOE_Music", -48.0)
	_music_combat_xfade = _make_player("SOE_Music", -80.0)
	_ambience_player = _make_player("SOE_Music", -18.0)
	_voice_player = _make_player("SOE_Voice", 0.0)

	for i in 12:
		_sfx_pool.append(_make_player("SOE_SFX", -2.0))
	for i in 4:
		_bark_pool.append(_make_player("SOE_Voice", -2.0))

	_build_sfx_sync()
	_thread = Thread.new()
	_thread.start(_bg_build_all_realms)


func _exit_tree() -> void:
	_cancel = true
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	_thread = null
	if _party_thread != null and _party_thread.is_started():
		_party_thread.wait_to_finish()
	_party_thread = null
	for p in [_music_explore, _music_explore_xfade, _music_mystery, _music_combat, _music_combat_xfade, _ambience_player, _voice_player]:
		if is_instance_valid(p):
			p.stop()
	for bp in _bark_pool:
		if is_instance_valid(bp):
			bp.stop()
	_voice_cache.clear()
	_restore_goober()


func _setup_buses() -> void:
	if AudioServer.get_bus_index("SOE_Music") == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "SOE_Music")
		AudioServer.set_bus_send(idx, "Master")
		# Deep cavernous gothic cathedral reverb for grimdark weight!
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.84
		rev.damping = 0.56
		rev.spread = 0.90
		rev.wet = 0.36
		rev.dry = 0.84
		AudioServer.add_bus_effect(idx, rev)
	if AudioServer.get_bus_index("SOE_SFX") == -1:
		AudioServer.add_bus()
		var idx2 := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx2, "SOE_SFX")
		AudioServer.set_bus_send(idx2, "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master")
	if AudioServer.get_bus_index("SOE_Voice") == -1:
		AudioServer.add_bus()
		var idx3 := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx3, "SOE_Voice")
		AudioServer.set_bus_send(idx3, "Master")
		# Tasteful medieval stone-hall ambiance on spoken voices without losing clarity!
		var vrev := AudioEffectReverb.new()
		vrev.room_size = 0.44
		vrev.damping = 0.50
		vrev.spread = 0.72
		vrev.wet = 0.14
		vrev.dry = 0.94
		AudioServer.add_bus_effect(idx3, vrev)


func _hush_goober() -> void:
	var mi := AudioServer.get_bus_index("Music")
	if mi != -1 and not _goober_hushed:
		_goober_hushed = true
		AudioServer.set_bus_mute(mi, true)


func _restore_goober() -> void:
	if _goober_hushed:
		_goober_hushed = false
		var mi := AudioServer.get_bus_index("Music")
		if mi != -1:
			AudioServer.set_bus_mute(mi, false)


func _make_player(bus_name: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name if AudioServer.get_bus_index(bus_name) != -1 else "Master"
	p.volume_db = vol_db
	add_child(p)
	return p


func start_music() -> void:
	_started = true
	_sync_chapter_streams()


func _sync_chapter_streams() -> void:
	if not _started:
		return
	var pack: Dictionary = {}
	var is_party_pack := false
	_mutex.lock()
	if _victory_party and _built_party_chapters.has(_chapter_mood):
		pack = _built_party_chapters[_chapter_mood]
		is_party_pack = true
	elif _built_chapters.has(_chapter_mood):
		pack = _built_chapters[_chapter_mood]
	elif _built_chapters.has(1) and _active_loaded_chapter == 0:
		pack = _built_chapters[1]
	_mutex.unlock()

	if pack.is_empty():
		return

	var pack_ch: int = int(pack.get("chapter", _chapter_mood))
	if pack_ch == _active_loaded_chapter and is_party_pack == _active_loaded_party and _music_explore.playing:
		return

	# Smoothly hand off outgoing realm track to crossfade tail players so transitions never pop!
	if _active_loaded_chapter != 0 and _music_explore.stream != null and _music_explore.playing:
		var old_pos: float = _music_explore.get_playback_position()
		_music_explore_xfade.stream = _music_explore.stream
		_music_explore_xfade.play(old_pos)
		if _music_combat.stream != null and _music_combat.playing:
			var old_cpos: float = _music_combat.get_playback_position()
			_music_combat_xfade.stream = _music_combat.stream
			_music_combat_xfade.play(old_cpos)
		_xfade_out = 1.0
		_xfade_in = 0.0
	else:
		_xfade_out = 0.0
		_xfade_in = 1.0

	_active_loaded_chapter = pack_ch
	_active_loaded_party = is_party_pack
	_music_explore.stream = pack["explore"]
	_music_combat.stream = pack["combat"]
	_music_mystery.stream = pack["mystery"]
	_ambience_player.stream = pack["ambience"]

	_music_explore.play()
	_music_combat.play()
	_music_mystery.play()
	_ambience_player.play()
	_music_ready = true


func _process(delta: float) -> void:
	if _thread != null:
		var built_cnt := 0
		var has_wanted := false
		var has_any := false
		_mutex.lock()
		built_cnt = _built_chapters.size()
		has_wanted = _built_chapters.has(_chapter_mood)
		has_any = built_cnt > 0
		_mutex.unlock()

		if has_wanted and (_active_loaded_chapter != _chapter_mood or (_victory_party and not _active_loaded_party)):
			_sync_chapter_streams()
		elif has_any and not _music_ready:
			_sync_chapter_streams()

		if built_cnt >= 5:
			_thread.wait_to_finish()
			_thread = null
			_all_chapters_ready = true
			if _active_loaded_chapter != _chapter_mood:
				_sync_chapter_streams()

	if _party_thread != null:
		var p_cnt := 0
		var has_pw := false
		_mutex.lock()
		p_cnt = _built_party_chapters.size()
		has_pw = _built_party_chapters.has(_chapter_mood)
		_mutex.unlock()
		if _victory_party and has_pw and (_active_loaded_chapter != _chapter_mood or not _active_loaded_party):
			_sync_chapter_streams()
		if p_cnt >= 5:
			_party_thread.wait_to_finish()
			_party_thread = null
			if _victory_party and (_active_loaded_chapter != _chapter_mood or not _active_loaded_party):
				_sync_chapter_streams()

	if not _started or not _music_ready:
		return

	if _active_loaded_chapter != _chapter_mood or (_victory_party != _active_loaded_party and (not _victory_party or is_party_chapter_ready(_chapter_mood))):
		_sync_chapter_streams()

	if _xfade_in < 1.0:
		_xfade_in = minf(1.0, _xfade_in + delta * 0.72)
	if _xfade_out > 0.0:
		_xfade_out = maxf(0.0, _xfade_out - delta * 0.72)
		if _xfade_out <= 0.002:
			_music_explore_xfade.stop()
			_music_combat_xfade.stop()

	# Smoothly duck music while an NPC speaks out loud!
	var speaking := _voice_player != null and is_instance_valid(_voice_player) and _voice_player.playing
	var target_duck := 0.36 if speaking else 1.0
	_voice_duck = lerpf(_voice_duck, target_duck, clampf(delta * (6.5 if speaking else 2.0), 0.0, 1.0))

	var master_scale := _get_goober_music_vol() * _voice_duck
	var target_combat := 0.0 if _victory_party else (1.18 if _boss_active else (1.02 if _combat_count > 0 else 0.0))
	var target_mystery := 0.14 if _victory_party else (0.94 if (_sun_sight_active or _near_shrine or _boss_active) else 0.24)
	var target_explore := 1.04 if _victory_party else (0.28 if target_combat > 0.55 else (0.72 if _sun_sight_active else 0.98))

	_w_explore = lerpf(_w_explore, target_explore, clampf(delta * 2.0, 0.0, 1.0))
	_w_mystery = lerpf(_w_mystery, target_mystery, clampf(delta * 2.2, 0.0, 1.0))
	_w_combat = lerpf(_w_combat, target_combat, clampf(delta * 3.0, 0.0, 1.0))

	_set_vol(_music_explore, _w_explore * _xfade_in * 0.90 * master_scale)
	_set_vol(_music_explore_xfade, _w_explore * _xfade_out * 0.90 * master_scale)
	_set_vol(_music_mystery, _w_mystery * _xfade_in * 0.68 * master_scale)
	_set_vol(_music_combat, _w_combat * _xfade_in * 0.88 * master_scale)
	_set_vol(_music_combat_xfade, _w_combat * _xfade_out * 0.88 * master_scale)
	_set_vol(_ambience_player, 0.30 * _xfade_in * master_scale)


func _get_goober_music_vol() -> float:
	var g := get_node_or_null("/root/Game")
	if g != null and g.get("settings") is Dictionary:
		return clampf(float((g.get("settings") as Dictionary).get("music_vol", 0.9)), 0.0, 1.2)
	return 0.9


func _set_vol(p: AudioStreamPlayer, lin: float) -> void:
	if _muted or lin <= 0.002:
		p.volume_db = -80.0
	else:
		p.volume_db = linear_to_db(lin)


func play_sfx(nm: String, vol: float = 0.88, jitter: float = 0.04) -> void:
	if _muted:
		return
	var st: AudioStream = _sfx_streams.get(nm, null)
	if st == null:
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = st
	p.pitch_scale = randf_range(1.0 - jitter, 1.0 + jitter) if jitter > 0.0 else 1.0
	p.volume_db = linear_to_db(clampf(vol, 0.01, 1.5))
	p.play()


func register_combatant(active: bool) -> void:
	_combat_count = max(0, _combat_count + (1 if active else -1))


func set_boss_active(active: bool) -> void:
	_boss_active = active


func set_chapter_mood(chapter: int) -> void:
	var ch := clampi(chapter, 1, 5)
	if ch != _chapter_mood:
		stop_voice()
	_chapter_mood = ch
	_mutex.lock()
	_priority_chapter = ch
	_mutex.unlock()
	if _started:
		_sync_chapter_streams()


## Enable/disable Post-Victory FESTIVAL MODE! Lazily builds 5 bright, joyful festive major-key songs!
func set_victory_party(active: bool) -> void:
	_victory_party = active
	if active:
		_combat_count = 0
		_boss_active = false
		_mutex.lock()
		var need_party := _built_party_chapters.size() < 5
		_mutex.unlock()
		if need_party and _party_thread == null:
			_party_thread = Thread.new()
			_party_thread.start(_bg_build_party_realms)
	if _started:
		_sync_chapter_streams()


func is_party_chapter_ready(chapter: int) -> bool:
	_mutex.lock()
	var ok: bool = _built_party_chapters.has(chapter)
	_mutex.unlock()
	return ok


func is_party_music_playing() -> bool:
	return _active_loaded_party and _music_explore != null and _music_explore.playing


func are_all_party_chapters_ready() -> bool:
	_mutex.lock()
	var cnt := _built_party_chapters.size()
	_mutex.unlock()
	return cnt >= 5


## Play a spoken era-accented NPC voice clip from res://assets/soe_voices/<clip_id>.mp3 (or user:// fallback)!
## Plays cleanly on SOE_Voice bus (ducks music automatically, respects mute & --audio-driver Dummy!).
func play_voice(clip_id: String, vol: float = 1.08, pitch: float = 1.0) -> bool:
	if clip_id == "" or _voice_player == null or not is_instance_valid(_voice_player):
		return false
	var stream: AudioStream = _load_voice_stream(clip_id)
	if stream == null:
		return false
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.pitch_scale = clampf(pitch, 0.74, 1.35)
	_voice_player.volume_db = -80.0 if _muted else linear_to_db(clampf(vol, 0.05, 1.6))
	_voice_player.play()
	return true


func stop_voice() -> void:
	if _voice_player != null and is_instance_valid(_voice_player):
		_voice_player.stop()


func is_voice_playing() -> bool:
	return _voice_player != null and is_instance_valid(_voice_player) and _voice_player.playing


## Non-interrupting vocal bark pool for combat grunts, enemy threats, boss roars & short greetings!
func play_bark(clip_id: String, vol: float = 0.88, pitch: float = 1.0, jitter: float = 0.05) -> bool:
	if clip_id == "" or _bark_pool.is_empty():
		return false
	var stream: AudioStream = _load_voice_stream(clip_id)
	if stream == null:
		return false
	var p := _bark_pool[_bark_idx % _bark_pool.size()]
	_bark_idx += 1
	if not is_instance_valid(p):
		return false
	p.stop()
	p.stream = stream
	p.pitch_scale = clampf(pitch + randf_range(-jitter, jitter), 0.72, 1.38)
	p.volume_db = -80.0 if _muted else linear_to_db(clampf(vol, 0.05, 1.5))
	p.play()
	return true


func play_bark_random(clip_ids: Array, vol: float = 0.88, pitch: float = 1.0, jitter: float = 0.06) -> bool:
	if clip_ids.is_empty():
		return false
	var pick := String(clip_ids[randi() % clip_ids.size()])
	return play_bark(pick, vol, pitch, jitter)


func is_any_bark_playing() -> bool:
	for p in _bark_pool:
		if is_instance_valid(p) and p.playing:
			return true
	return false


func _resolve_voice_path(clip_id: String) -> String:
	var bundled := "res://assets/soe_voices/%s.mp3" % clip_id
	if FileAccess.file_exists(bundled) or ResourceLoader.exists(bundled):
		return bundled
	var user_p := "user://soe_voices/%s.mp3" % clip_id
	if FileAccess.file_exists(user_p):
		return user_p
	return ""


func has_voice_clip(clip_id: String) -> bool:
	if _voice_cache.has(clip_id):
		return true
	return _resolve_voice_path(clip_id) != ""


func _load_voice_stream(clip_id: String) -> AudioStream:
	if _voice_cache.has(clip_id):
		return _voice_cache[clip_id]
	var path := _resolve_voice_path(clip_id)
	if path == "":
		return null
	if FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size() >= 64:
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			_voice_cache[clip_id] = mp3
			return mp3
	if ResourceLoader.exists(path):
		var res := load(path) as AudioStream
		if res != null:
			_voice_cache[clip_id] = res
			return res
	return null


func get_chapter_track_title(chapter: int) -> String:
	match chapter:
		1: return "Ashes of the Petrified Vale"
		2: return "Mire of the Drowned King"
		3: return "Crucible of Iron & Ash"
		4: return "Elegy of the Dead Glacier"
		5: return "Requiem of the Shattered Sun"
		_: return "Ashes of the Petrified Vale"


func is_chapter_music_ready(chapter: int) -> bool:
	_mutex.lock()
	var ok: bool = _built_chapters.has(chapter)
	_mutex.unlock()
	return ok


func are_all_chapters_ready() -> bool:
	return _all_chapters_ready


func set_near_shrine(near: bool) -> void:
	_near_shrine = near


func set_sun_sight_active(active: bool) -> void:
	_sun_sight_active = active


func reset_layers() -> void:
	_combat_count = 0
	_boss_active = false
	_near_shrine = false
	_sun_sight_active = false
	stop_voice()


func toggle_mute() -> bool:
	_muted = not _muted
	for b in ["SOE_Music", "SOE_SFX", "SOE_Voice"]:
		var bi := AudioServer.get_bus_index(b)
		if bi != -1:
			AudioServer.set_bus_mute(bi, _muted)
	return _muted


func is_muted() -> bool:
	return _muted


# ============================================================================
# GRIMDARK PROCEDURAL INSTRUMENT PALETTE
# ============================================================================
static func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, float(midi - 69) / 12.0)


static func _pack_wav(buf: PackedFloat32Array, loop: bool, peak: float = 0.86) -> AudioStreamWAV:
	var n := buf.size()
	var mx := 0.0001
	for i in n:
		var a := absf(buf[i])
		if a > mx:
			mx = a
	var sc := peak / maxf(mx, peak)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var s := clampi(int(round(buf[i] * sc * 32767.0)), -32767, 32767)
		bytes[i * 2] = s & 0xFF
		bytes[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n - 1
	return wav


static func _mix_wrap(dst: PackedFloat32Array, start_s: float, clip: PackedFloat32Array) -> void:
	var n := dst.size()
	if n <= 0 or clip.is_empty():
		return
	var st := posmod(int(round(start_s * SR)), n)
	for i in clip.size():
		var idx := (st + i) % n
		dst[idx] += clip[i]


## 1. Deep Cavernous Contrabass / Sub-Organ Drone (dark brooding foundation!)
static func _sub_drone(freq: float, dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var att := maxf(1.0, 0.55 * SR)
	var rel := maxf(1.0, 0.65 * SR)
	var w0 := TAU * freq / float(SR)
	for i in n:
		var fi := float(i)
		var breath := 0.84 + 0.16 * sin(fi * TAU * 0.22 / float(SR))
		var v := 0.55 * sin(w0 * 0.5 * fi) + 0.72 * sin(w0 * fi)
		v += 0.42 * sin(w0 * 1.0042 * fi) + 0.24 * sin(w0 * 2.0 * fi) + 0.11 * sin(w0 * 3.0 * fi)
		var env := 1.0
		if i < int(att):
			env = float(i) / att
		elif i > n - int(rel):
			env = float(n - i) / rel
		out[i] = v * 0.38 * breath * env * amp
	return out


## 2. Dark Bowed Cello / Viola da Gamba (raspy mournful bow, slow tragic vibrato!)
static func _dark_cello(freq: float, dur: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var att := maxf(1.0, minf(0.24, dur * 0.25) * SR)
	var rel := maxf(1.0, minf(0.36, dur * 0.35) * SR)
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(SR)
		var vib := 1.0 + 0.009 * clampf((t - 0.18) / 0.35, 0.0, 1.0) * sin(TAU * 4.6 * t)
		ph += TAU * freq * vib / float(SR)
		ph2 += TAU * freq * 1.0038 * vib / float(SR)
		var w := sin(ph) + 0.56 * sin(2.0 * ph) + 0.32 * sin(3.0 * ph) + 0.16 * sin(4.0 * ph) + 0.08 * sin(5.0 * ph)
		w += 0.40 * sin(ph2) + 0.18 * sin(2.0 * ph2)
		var rosin := rng.randf_range(-1.0, 1.0) * (exp(-t / 0.08) * 0.14 + 0.018)
		lp = lp * 0.45 + (w * 0.42 + rosin) * 0.55
		var env := 1.0
		if i < int(att):
			env = float(i) / att
		elif i > n - int(rel):
			env = float(n - i) / rel
		out[i] = lp * env * amp
	return out


## 3. Gothic Cathedral Pipe Organ (16' sub + 8' principal + 4' octave + dark nasal reed!)
static func _pipe_organ(freq: float, dur: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var att := maxf(1.0, minf(0.14, dur * 0.15) * SR)
	var rel := maxf(1.0, minf(0.38, dur * 0.28) * SR)
	var w0 := TAU * freq / float(SR)
	for i in n:
		var fi := float(i)
		var t := fi / float(SR)
		var v := 0.45 * sin(w0 * 0.5 * fi) + 0.78 * sin(w0 * fi) + 0.36 * sin(w0 * 1.0028 * fi)
		v += 0.44 * sin(w0 * 2.0 * fi) + 0.26 * sin(w0 * 3.0 * fi) + 0.14 * sin(w0 * 4.0 * fi) + 0.08 * sin(w0 * 6.0 * fi)
		var chiff := rng.randf_range(-1.0, 1.0) * exp(-t / 0.035) * 0.12
		var env := 1.0
		if i < int(att):
			env = float(i) / att
		elif i > n - int(rel):
			env = float(n - i) / rel
		out[i] = (v * 0.34 + chiff) * env * amp
	return out


## 4. Haunting Liturgical Dark Choir Pad (eerie detuned vocal "ooo / ahh" harmonics!)
static func _dark_choir(freq: float, dur: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var att := maxf(1.0, minf(0.65, dur * 0.32) * SR)
	var rel := maxf(1.0, minf(0.75, dur * 0.34) * SR)
	var w0 := TAU * freq / float(SR)
	var breath_lp := 0.0
	for i in n:
		var fi := float(i)
		var slow_v := 1.0 + 0.0055 * sin(fi * TAU * 4.2 / float(SR))
		var p1 := w0 * 0.9955 * slow_v * fi
		var p2 := w0 * 1.0000 * fi
		var p3 := w0 * 1.0058 * slow_v * fi
		# Dark cathedral "oo/oh" vowel emphasis (strong fundamental & 2nd, warm hollow 3rd)
		var v := 0.55 * (sin(p1) + sin(p2) + sin(p3))
		v += 0.28 * (sin(2.0 * p1) + sin(2.0 * p2) + sin(2.0 * p3))
		v += 0.11 * (sin(3.0 * p2) + 0.5 * sin(5.0 * p2))
		breath_lp = breath_lp * 0.86 + rng.randf_range(-1.0, 1.0) * 0.14
		var env := 1.0
		if i < int(att):
			env = float(i) / att
		elif i > n - int(rel):
			env = float(n - i) / rel
		out[i] = (v * 0.24 + breath_lp * 0.06) * env * amp
	return out


## 5. Funeral Cathedral Bronze Doom Bell (haunting real minor-3rd partial 1.189x!)
static func _iron_bell(freq: float, dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SR)
		var a := minf(1.0, t / 0.012)
		var v := 0.50 * sin(TAU * freq * 0.5 * t) * exp(-t / (dur * 0.65))       # Deep hum tone
		v += 0.72 * sin(TAU * freq * t) * exp(-t / (dur * 0.48))                 # Prime strike
		v += 0.44 * sin(TAU * freq * 1.189 * t) * exp(-t / (dur * 0.44))         # Signature haunted minor 3rd!
		v += 0.28 * sin(TAU * freq * 1.502 * t) * exp(-t / (dur * 0.30))         # Dark fifth
		v += 0.22 * sin(TAU * freq * 2.004 * t) * exp(-t / (dur * 0.24))         # Octave nominal
		v += 0.14 * sin(TAU * freq * 2.756 * t) * exp(-t / (dur * 0.12))         # Metallic strike clang
		out[i] = v * 0.48 * a * amp
	return out


## 6. Heavily Damped Grave-Lute / Theorbo (dark, dry, ancient minor-key pluck!)
static func _dark_lute(freq: float, dur: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var period := maxi(2, int(round(float(SR) / freq)))
	var ring := PackedFloat32Array()
	ring.resize(period)
	var prev := 0.0
	for i in period:
		# Heavily low-passed initial pluck for warm dark ancient gut-string character
		prev = prev * 0.64 + rng.randf_range(-1.0, 1.0) * 0.36
		ring[i] = prev
	var out := PackedFloat32Array()
	out.resize(n)
	var idx := 0
	for i in n:
		out[i] = ring[idx]
		var nxt := (idx + 1) % period
		ring[idx] = 0.489 * (ring[idx] + ring[nxt])
		idx = nxt
	var rel := mini(int(0.14 * SR), n)
	for i in rel:
		out[n - 1 - i] *= float(i) / float(rel)
	for i in n:
		out[i] *= amp
	return out


## 7. Ominous Low Bronze War-Horn / Doom Brass (swelling dread with brassy harmonics!)
static func _war_horn(freq: float, dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var att := maxf(1.0, minf(0.28, dur * 0.28) * SR)
	var rel := maxf(1.0, minf(0.42, dur * 0.32) * SR)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(SR)
		var scoop := 1.0 - 0.026 * exp(-t / 0.11)
		ph += TAU * freq * scoop / float(SR)
		var bright := clampf(t / 0.35, 0.25, 1.0)
		var v := sin(ph) + 0.68 * sin(2.0 * ph) + (0.48 * sin(3.0 * ph) + 0.32 * sin(4.0 * ph) + 0.18 * sin(5.0 * ph)) * bright
		var env := 1.0
		if i < int(att):
			env = float(i) / att
		elif i > n - int(rel):
			env = float(n - i) / rel
		out[i] = v * 0.34 * env * amp
	return out


## 8. Forged Iron Anvil / Heavy Chain Clang (metallic foundry percussion!)
static func _anvil_clang(freq: float, dur: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SR)
		var v := 0.65 * sin(TAU * freq * t) * exp(-t / 0.32)
		v += 0.48 * sin(TAU * freq * 1.47 * t) * exp(-t / 0.24)
		v += 0.36 * sin(TAU * freq * 2.09 * t) * exp(-t / 0.16)
		v += 0.24 * sin(TAU * freq * 2.83 * t) * exp(-t / 0.09)
		var impact := rng.randf_range(-1.0, 1.0) * exp(-t / 0.015) * 0.55
		out[i] = (v * 0.46 + impact) * amp
	return out


## 9. Cavernous Doom War-Drum / Funeral Taiko (deep sub-thump + gritty impact!)
static func _doom_drum(dur: float, pitch: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(SR)
		var f := pitch * (1.0 + 0.82 * exp(-t / 0.030))
		ph += TAU * f / float(SR)
		var body := sin(ph) * exp(-t / 0.20) + 0.45 * sin(ph * 0.5) * exp(-t / 0.26)
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t / 0.022) * 0.42
		out[i] = (body * 0.72 + crack) * amp
	return out


## 10. Bespoke Grimdark Environmental Ambience per Realm (seamless 8s atmospheric bed!)
static func _build_realm_ambience(chapter: int, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 8.0
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(SR)
		var raw := rng.randf_range(-1.0, 1.0)
		if chapter == 1:
			# Ch. I: Hollow graveyard twilight wind moaning softly through petrified ruins
			lp = lp * 0.965 + raw * 0.035
			var moan := sin(TAU * (112.0 + 18.0 * sin(TAU * t / dur)) * t) * 0.06
			var swell := 0.48 + 0.52 * sin(TAU * t / dur)
			buf[i] = (lp * 1.4 + moan) * swell
		elif chapter == 2:
			# Ch. II: Oppressive sub-bass swamp fog rumble + eerie hollow mist resonance
			lp = lp * 0.982 + raw * 0.018
			var bog := sin(TAU * 48.0 * t) * 0.14 * (0.6 + 0.4 * sin(TAU * 2.0 * t / dur))
			buf[i] = lp * 1.8 + bog
		elif chapter == 3:
			# Ch. III: Deep roaring volcanic furnace rumble + crackling distant cinders
			lp = lp * 0.985 + raw * 0.015
			lp2 = lp2 * 0.60 + raw * 0.40
			var cinder := (lp2 * 0.28) if rng.randf() < 0.004 else 0.0
			var rumble := sin(TAU * 42.0 * t) * 0.22 + sin(TAU * 63.0 * t) * 0.10
			buf[i] = lp * 2.2 + rumble + cinder
		elif chapter == 4:
			# Ch. IV: Shrieking alpine blizzard wind howling across ice cliffs
			lp = lp * 0.92 + raw * 0.08
			var howl_f := 270.0 + 110.0 * sin(TAU * t / dur) + 35.0 * sin(TAU * 2.0 * t / dur)
			var howl := sin(TAU * howl_f * t) * (0.08 + 0.06 * sin(TAU * t / dur))
			buf[i] = lp * (0.75 + 0.35 * sin(TAU * t / dur)) + howl
		else:
			# Ch. V: Vast echoing gothic cathedral draft & distant eclipse thunder tremor
			lp = lp * 0.975 + raw * 0.025
			var tremor := sin(TAU * 36.0 * t) * 0.20 * pow(maxf(0.0, sin(TAU * t / dur)), 3.0)
			var vault := sin(TAU * 130.8 * t) * 0.04
			buf[i] = lp * 1.6 + tremor + vault
	# Add subtle atmospheric drips in Ch. II Marshes
	if chapter == 2:
		for dt in [1.1, 2.8, 4.7, 6.4]:
			_mix_wrap(buf, float(dt), _iron_bell(rng.randf_range(580.0, 840.0), 0.35, 0.08))
	return _pack_wav(buf, true, 0.52)


## Shared dark supernatural mystery overlay tuned to each chapter's grimdark key!
static func _build_chapter_mystery(chapter: int, total_s: float, root_midi: int, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(total_s * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var sec := total_s * 0.25
	# Eerie flat-2nd & tritone ghostly choir + tolling minor-3rd bells!
	var intervals := [0, 1, 6, 7] if chapter in [1, 2, 3] else [0, 3, 6, 11]
	for k in 4:
		var t0 := float(k) * sec
		var base_m: int = root_midi + int(intervals[k])
		_mix_wrap(buf, t0, _dark_choir(_hz(base_m + 12), sec + 0.6, 0.32, rng))
		_mix_wrap(buf, t0 + 0.15, _iron_bell(_hz(base_m + 24), minf(4.6, sec), 0.26))
		_mix_wrap(buf, t0 + sec * 0.5, _iron_bell(_hz(base_m + 19), minf(3.2, sec * 0.8), 0.18))
	return _pack_wav(buf, true, 0.78)


# ============================================================================
# BACKGROUND THREAD BUILDER — CHAPTER 1 FIRST (~0.6s), THEN PRIORITY ORDER!
# ============================================================================
func _bg_build_all_realms() -> void:
	while not _cancel:
		var next_ch := 0
		_mutex.lock()
		if not _built_chapters.has(_priority_chapter):
			next_ch = _priority_chapter
		else:
			for c in [1, 2, 3, 4, 5]:
				if not _built_chapters.has(c):
					next_ch = c
					break
		_mutex.unlock()
		if next_ch == 0:
			return
		var pack := _synthesize_chapter(next_ch)
		if _cancel or pack.is_empty():
			return
		_mutex.lock()
		_built_chapters[next_ch] = pack
		_mutex.unlock()


func _synthesize_chapter(chapter: int) -> Dictionary:
	match chapter:
		1: return _compose_ch1_vale()
		2: return _compose_ch2_marshes()
		3: return _compose_ch3_forges()
		4: return _compose_ch4_frost()
		5: return _compose_ch5_sanctuary()
		_: return _compose_ch1_vale()


# ============================================================================
# CH. I — THE VALE OF SOLMERE: "Ashes of the Petrified Vale" (D Phrygian, 66 BPM)
# Funeral bronze bell, contrabass drone, weeping dark cello lament & damped grave-lute!
# ============================================================================
func _compose_ch1_vale() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 10101
	var beat := 60.0 / 66.0  # ~0.909s (slow, mournful dread!)
	var bar := beat * 3.0    # 3/4 dark funeral waltz / dirge!
	var total_bars := 8
	var total_s := bar * float(total_bars)  # ~21.82s
	var n := int(total_s * SR)

	# D Phrygian / Harmonic Minor progression: Dm -> Eb(bII) -> Cm -> A7 -> Bb -> Gm -> Eb -> A7
	var chords := [
		[38, [50, 57, 62, 65, 62, 57]],  # Dm
		[39, [51, 58, 63, 67, 63, 58]],  # Eb (haunting Phrygian bII!)
		[36, [48, 55, 60, 63, 60, 55]],  # Cm
		[33, [45, 52, 57, 61, 57, 52]],  # A (dark harmonic V!)
		[34, [46, 53, 58, 62, 58, 53]],  # Bb
		[31, [43, 50, 55, 58, 55, 50]],  # Gm
		[39, [51, 55, 58, 63, 58, 55]],  # Eb
		[33, [45, 52, 55, 61, 57, 52]],  # A7 -> resolves grimly to Dm
	]

	var exp_buf := PackedFloat32Array()
	exp_buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var root: int = int(chords[b][0])
		_mix_wrap(exp_buf, t0, _sub_drone(_hz(root), bar + 0.45, 0.34))
		var arp: Array = chords[b][1]
		for s in arp.size():
			_mix_wrap(exp_buf, t0 + float(s) * (beat * 0.5), _dark_lute(_hz(int(arp[s])), 1.9, 0.30 if s == 0 else 0.20, rng))
		if b % 2 == 0:
			_mix_wrap(exp_buf, t0, _iron_bell(_hz(root + 24), 4.2, 0.24))
		if b == 1 or b == 6:
			_mix_wrap(exp_buf, t0 + beat, _dark_choir(_hz(root + 24), bar * 1.15, 0.24, rng))

	# Weeping solo dark cello Phrygian melody (flat-2nd Eb -> D sigh!)
	var melody := [
		[0.0, 2.0, 62], [2.0, 1.0, 65],
		[3.0, 2.2, 63], [5.2, 0.8, 62],
		[6.0, 2.0, 60], [8.0, 1.0, 58],
		[9.0, 2.6, 57],
		[12.0, 1.5, 62], [13.5, 1.5, 65],
		[15.0, 2.0, 67], [17.0, 1.0, 65],
		[18.0, 2.2, 63], [20.2, 0.8, 62],
		[21.0, 2.8, 61],
	]
	for mn in melody:
		if _cancel: return {}
		_mix_wrap(exp_buf, float(mn[0]) * beat, _dark_cello(_hz(int(mn[2])), float(mn[1]) * beat + 0.15, 0.38, rng))

	# Ch. I COMBAT: Heavy funeral war-drums, snarling Phrygian bass ostinato & ominous war-horns!
	var cmb_buf := PackedFloat32Array()
	cmb_buf.resize(n)
	var drum_lo := _doom_drum(0.36, 58.0, 0.72, rng)
	var drum_hi := _doom_drum(0.22, 96.0, 0.44, rng)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var root: int = int(chords[b][0])
		for hit in [[0.0, true], [0.75, false], [1.5, true], [2.0, false], [2.5, false]]:
			_mix_wrap(cmb_buf, t0 + float(hit[0]) * beat, drum_lo if bool(hit[1]) else drum_hi)
		var ost := [root + 12, root + 13, root + 12, root + 19, root + 12, root + 15]
		for s in ost.size():
			_mix_wrap(cmb_buf, t0 + float(s) * (beat * 0.5), _dark_lute(_hz(ost[s]), 0.45, 0.38, rng))
		if b % 2 == 0:
			_mix_wrap(cmb_buf, t0, _war_horn(_hz(root + 12), bar * 1.4, 0.34))
		else:
			_mix_wrap(cmb_buf, t0, _dark_cello(_hz(root + 12), bar * 1.1, 0.30, rng))

	return {
		"chapter": 1,
		"title": get_chapter_track_title(1),
		"explore": _pack_wav(exp_buf, true, 0.86),
		"combat": _pack_wav(cmb_buf, true, 0.88),
		"mystery": _build_chapter_mystery(1, total_s, 38, rng),
		"ambience": _build_realm_ambience(1, rng),
	}


# ============================================================================
# CH. II — THE BLIGHTED MARSHES: "Mire of the Drowned King" (C# Locrian/Phrygian, 60 BPM)
# Oppressive bog tritone sub-drone, ghostly dissonant choir swells & sunken funeral chimes!
# ============================================================================
func _compose_ch2_marshes() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20202
	var beat := 1.0          # 60 BPM — slow, suffocating swamp dread!
	var bar := 3.0
	var total_bars := 8
	var total_s := bar * float(total_bars)  # 24.0s
	var n := int(total_s * SR)

	# C# Locrian / Phrygian: C#m -> D(bII) -> Gdim(TRITONE!) -> C#m -> Am -> F#m -> D -> G#7
	var chords := [
		[37, 44, [49, 50, 55, 56]],  # C# + tritone tension
		[38, 45, [50, 53, 57, 62]],  # D (bII dread)
		[43, 49, [55, 58, 61, 55]],  # Gdim (tritone abyss!)
		[37, 44, [49, 52, 56, 55]],  # C#m
		[33, 40, [45, 48, 52, 55]],  # Am
		[42, 49, [54, 57, 61, 57]],  # F#m
		[38, 45, [50, 55, 57, 62]],  # D sus/b5
		[32, 39, [44, 48, 50, 56]],  # G#7b5 -> back to C#
	]

	var exp_buf := PackedFloat32Array()
	exp_buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r1: int = int(chords[b][0])
		var r2: int = int(chords[b][1])
		_mix_wrap(exp_buf, t0, _sub_drone(_hz(r1), bar + 0.6, 0.36))
		_mix_wrap(exp_buf, t0 + 0.1, _dark_choir(_hz(r1 + 12), bar + 0.4, 0.30, rng))
		_mix_wrap(exp_buf, t0 + 0.25, _dark_choir(_hz(r2 + 12), bar + 0.3, 0.22, rng))
		var plucks: Array = chords[b][2]
		for s in plucks.size():
			_mix_wrap(exp_buf, t0 + float(s) * 0.75, _dark_lute(_hz(int(plucks[s])), 1.75, 0.24, rng))
		if b in [0, 2, 5, 7]:
			_mix_wrap(exp_buf, t0 + 0.5, _iron_bell(_hz(r1 + 24), 4.4, 0.26))

	# Creeping eerie cello lament with sickening half-step & tritone drops
	var melody := [
		[0.5, 2.2, 61], [2.7, 1.3, 62],
		[4.0, 2.0, 61], [6.0, 2.5, 55],  # C# -> G tritone plunge!
		[9.0, 2.2, 56], [11.2, 0.8, 55],
		[12.0, 2.4, 57], [15.0, 2.2, 61],
		[18.0, 2.0, 62], [20.0, 1.0, 61],
		[21.0, 2.8, 56],
	]
	for mn in melody:
		if _cancel: return {}
		_mix_wrap(exp_buf, float(mn[0]) * beat, _dark_cello(_hz(int(mn[2])), float(mn[1]) * beat + 0.2, 0.34, rng))

	# Ch. II COMBAT: Stalking syncopated bog war-drums, guttural low war-horns & jagged tritone strikes!
	var cmb_buf := PackedFloat32Array()
	cmb_buf.resize(n)
	var drum_deep := _doom_drum(0.42, 50.0, 0.76, rng)
	var drum_slap := _doom_drum(0.18, 112.0, 0.48, rng)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r1: int = int(chords[b][0])
		for hit in [[0.0, true], [0.5, false], [1.25, true], [1.75, false], [2.25, true], [2.65, false]]:
			_mix_wrap(cmb_buf, t0 + float(hit[0]) * beat, drum_deep if bool(hit[1]) else drum_slap)
		var ost := [r1 + 12, r1 + 13, r1 + 18, r1 + 13, r1 + 12, r1 + 18]
		for s in ost.size():
			_mix_wrap(cmb_buf, t0 + float(s) * 0.5, _dark_lute(_hz(ost[s]), 0.42, 0.36, rng))
		if b % 2 == 0:
			_mix_wrap(cmb_buf, t0, _war_horn(_hz(r1 + 12), bar * 1.45, 0.38))
			_mix_wrap(cmb_buf, t0 + 1.5, _war_horn(_hz(r1 + 18), 1.4, 0.26))  # Tritone horn!

	return {
		"chapter": 2,
		"title": get_chapter_track_title(2),
		"explore": _pack_wav(exp_buf, true, 0.86),
		"combat": _pack_wav(cmb_buf, true, 0.88),
		"mystery": _build_chapter_mystery(2, total_s, 37, rng),
		"ambience": _build_realm_ambience(2, rng),
	}


# ============================================================================
# CH. III — EMBER FORGES OF KHAZ-DURN: "Crucible of Iron & Ash" (E Phrygian, 76 BPM)
# Oppressive industrial magma foundry: rhythmic iron anvil clangs, doom war-horns & heavy bass!
# ============================================================================
func _compose_ch3_forges() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 30303
	var beat := 60.0 / 76.0  # ~0.789s heavy mechanical march!
	var bar := beat * 4.0
	var total_bars := 6      # ~18.95s relentless industrial foundry loop!
	var total_s := bar * float(total_bars)
	var n := int(total_s * SR)

	# E Phrygian / Heavy Industrial progression: Em -> F(bII) -> Em -> Bb(tritone) -> C -> B7
	var chords := [
		[40, 47],  # E5
		[41, 48],  # F5 (heavy bII crush!)
		[40, 47],  # E5
		[34, 41],  # Bb5 (brutal tritone!)
		[36, 43],  # C5
		[35, 42],  # B5 -> slams back into E5!
	]

	var anvil_big := _anvil_clang(310.0, 0.58, 0.38, rng)
	var anvil_sm := _anvil_clang(465.0, 0.35, 0.22, rng)
	var forge_thud := _doom_drum(0.45, 48.0, 0.62, rng)

	var exp_buf := PackedFloat32Array()
	exp_buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r1: int = int(chords[b][0])
		var r2: int = int(chords[b][1])
		_mix_wrap(exp_buf, t0, _sub_drone(_hz(r1), bar + 0.35, 0.42))
		_mix_wrap(exp_buf, t0, _dark_cello(_hz(r2), bar + 0.2, 0.28, rng))
		# Heavy rhythmic foundry march: deep furnace thud on 1 & 3, iron anvil clang on 2 & 4!
		_mix_wrap(exp_buf, t0, forge_thud)
		_mix_wrap(exp_buf, t0 + beat * 1.0, anvil_big)
		_mix_wrap(exp_buf, t0 + beat * 2.0, forge_thud)
		_mix_wrap(exp_buf, t0 + beat * 3.0, anvil_big)
		_mix_wrap(exp_buf, t0 + beat * 3.5, anvil_sm)
		# Menacing bronze war-horn calling across the magma chasm!
		if b in [0, 1, 3, 5]:
			_mix_wrap(exp_buf, t0 + 0.1, _war_horn(_hz(r1 + 12), beat * 2.6, 0.36))
		else:
			_mix_wrap(exp_buf, t0 + beat * 0.5, _dark_cello(_hz(r1 + 24), beat * 2.8, 0.30, rng))

	# Ch. III COMBAT: Relentless double-time foundry taikos, furious anvil strikes & blazing volcanic brass!
	var cmb_buf := PackedFloat32Array()
	cmb_buf.resize(n)
	var drum_war := _doom_drum(0.32, 54.0, 0.78, rng)
	var drum_mid := _doom_drum(0.20, 88.0, 0.52, rng)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r1: int = int(chords[b][0])
		for s in 8:
			var ts := t0 + float(s) * (beat * 0.5)
			_mix_wrap(cmb_buf, ts, drum_war if (s % 2 == 0) else drum_mid)
			if s == 2 or s == 6:
				_mix_wrap(cmb_buf, ts, anvil_big)
			elif s == 7:
				_mix_wrap(cmb_buf, ts, anvil_sm)
		var riff := [r1 + 12, r1 + 12, r1 + 13, r1 + 12, r1 + 18, r1 + 19, r1 + 13, r1 + 12]
		for s in riff.size():
			_mix_wrap(cmb_buf, t0 + float(s) * (beat * 0.5), _dark_lute(_hz(riff[s]), 0.38, 0.40, rng))
		_mix_wrap(cmb_buf, t0, _war_horn(_hz(r1 + 12), beat * 2.2, 0.40))
		_mix_wrap(cmb_buf, t0 + beat * 2.0, _war_horn(_hz(r1 + 19), beat * 1.8, 0.32))

	return {
		"chapter": 3,
		"title": get_chapter_track_title(3),
		"explore": _pack_wav(exp_buf, true, 0.88),
		"combat": _pack_wav(cmb_buf, true, 0.90),
		"mystery": _build_chapter_mystery(3, total_s, 40, rng),
		"ambience": _build_realm_ambience(3, rng),
	}


# ============================================================================
# CH. IV — FROZEN SPIRE OF BOREAS: "Elegy of the Dead Glacier" (F# Bleak Minor, 58 BPM)
# Vast, freezing, desolate: hollow frozen cathedral organ, pale choir, cold bells & lone cello!
# ============================================================================
func _compose_ch4_frost() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40404
	var beat := 60.0 / 58.0  # ~1.034s vast glacial stillness
	var bar := beat * 3.0
	var total_bars := 8      # ~24.83s desolate frozen elegy!
	var total_s := bar * float(total_bars)
	var n := int(total_s * SR)

	# Bleak F# Minor / Phrygian inflections: F#m -> Dmaj7 -> Bm -> C#m -> Em -> F#m -> G(bII!) -> C#7
	var chords := [
		[42, 49, 57],  # F#m hollow open voicing
		[38, 45, 54],  # D
		[35, 42, 50],  # Bm
		[37, 44, 52],  # C#m
		[40, 47, 55],  # Em (chilling minor bVII)
		[42, 49, 57],  # F#m
		[43, 50, 55],  # G (freezing bII)
		[37, 44, 53],  # C#7
	]

	var exp_buf := PackedFloat32Array()
	exp_buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r0: int = int(chords[b][0])
		var r1: int = int(chords[b][1])
		var r2: int = int(chords[b][2])
		_mix_wrap(exp_buf, t0, _pipe_organ(_hz(r0), bar + 0.45, 0.30, rng))
		_mix_wrap(exp_buf, t0 + 0.12, _dark_choir(_hz(r1 + 12), bar + 0.45, 0.28, rng))
		_mix_wrap(exp_buf, t0 + 0.20, _dark_choir(_hz(r2 + 12), bar + 0.35, 0.22, rng))
		# Sparse freezing crystalline iron chimes ringing across the whiteout
		_mix_wrap(exp_buf, t0 + beat * 0.5, _iron_bell(_hz(r2 + 24), 4.6, 0.20))
		if b % 2 == 1:
			_mix_wrap(exp_buf, t0 + beat * 2.0, _iron_bell(_hz(r1 + 24), 3.6, 0.16))

	# Lonely weeping solo cello melody descending into the blizzard
	var melody := [
		[0.5, 2.5, 69],
		[3.0, 2.0, 66], [5.0, 1.0, 64],
		[6.0, 2.5, 62],
		[9.0, 2.5, 61],
		[12.0, 1.8, 64], [13.8, 1.2, 67],
		[15.0, 2.4, 66],
		[18.0, 2.2, 67], [20.2, 0.8, 66],
		[21.0, 2.8, 61],
	]
	for mn in melody:
		if _cancel: return {}
		_mix_wrap(exp_buf, float(mn[0]) * beat, _dark_cello(_hz(int(mn[2])), float(mn[1]) * beat + 0.2, 0.36, rng))

	# Ch. IV COMBAT: Thundering avalanche war-drums, furious frozen cello arpeggios & piercing frost brass!
	var cmb_buf := PackedFloat32Array()
	cmb_buf.resize(n)
	var drum_av := _doom_drum(0.42, 52.0, 0.78, rng)
	var drum_ice := _doom_drum(0.20, 108.0, 0.46, rng)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r0: int = int(chords[b][0])
		for hit in [[0.0, true], [0.5, false], [1.0, false], [1.5, true], [2.25, true], [2.75, false]]:
			_mix_wrap(cmb_buf, t0 + float(hit[0]) * beat, drum_av if bool(hit[1]) else drum_ice)
		var ost := [r0 + 12, r0 + 15, r0 + 19, r0 + 24, r0 + 19, r0 + 15]
		for s in ost.size():
			_mix_wrap(cmb_buf, t0 + float(s) * (beat * 0.5), _dark_lute(_hz(ost[s]), 0.44, 0.36, rng))
		_mix_wrap(cmb_buf, t0, _pipe_organ(_hz(r0), bar * 1.1, 0.30, rng))
		if b % 2 == 0:
			_mix_wrap(cmb_buf, t0, _war_horn(_hz(r0 + 12), bar * 1.2, 0.36))

	return {
		"chapter": 4,
		"title": get_chapter_track_title(4),
		"explore": _pack_wav(exp_buf, true, 0.86),
		"combat": _pack_wav(cmb_buf, true, 0.88),
		"mystery": _build_chapter_mystery(4, total_s, 42, rng),
		"ambience": _build_realm_ambience(4, rng),
	}


# ============================================================================
# CH. V — HIGH CASTLE SANCTUARY: "Requiem of the Shattered Sun" (C Harmonic Minor, 72 BPM)
# Apocalyptic gothic cathedral finale: pipe organ pedals, full dark choir, doom bells & brass!
# ============================================================================
func _compose_ch5_sanctuary() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 50505
	var beat := 60.0 / 72.0  # ~0.833s grand solemn gothic requiem!
	var bar := beat * 3.0    # 2.5s per bar
	var total_bars := 8      # 20.0s epic gothic cathedral requiem!
	var total_s := bar * float(total_bars)
	var n := int(total_s * SR)

	# C Harmonic Minor Requiem: Cm -> Ab -> Fm -> G7(B natural!) -> Cm -> Eb/G -> Db(Neapolitan bII!) -> G7
	var chords := [
		[36, 48, 51, 55],  # Cm
		[32, 44, 48, 51],  # Ab
		[41, 48, 53, 56],  # Fm
		[43, 47, 50, 55],  # G7 (dramatic B natural leading tone!)
		[36, 48, 51, 55],  # Cm
		[43, 46, 51, 55],  # Eb/G
		[37, 44, 49, 53],  # Db (tragic Neapolitan bII!)
		[43, 47, 53, 55],  # G7 -> apocalyptic return to Cm!
	]

	var exp_buf := PackedFloat32Array()
	exp_buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r0: int = int(chords[b][0])
		var r1: int = int(chords[b][1])
		var r2: int = int(chords[b][2])
		var r3: int = int(chords[b][3])
		# Towering Gothic Cathedral Pipe Organ + full Liturgical Dark Choir!
		_mix_wrap(exp_buf, t0, _pipe_organ(_hz(r0), bar + 0.35, 0.38, rng))
		_mix_wrap(exp_buf, t0, _pipe_organ(_hz(r2), bar + 0.25, 0.22, rng))
		_mix_wrap(exp_buf, t0 + 0.08, _dark_choir(_hz(r1 + 12), bar + 0.4, 0.32, rng))
		_mix_wrap(exp_buf, t0 + 0.14, _dark_choir(_hz(r3 + 12), bar + 0.35, 0.26, rng))
		# Deafening cathedral doom bell tolling every 2 bars!
		if b % 2 == 0:
			_mix_wrap(exp_buf, t0, _iron_bell(_hz(r0 + 24), 4.8, 0.32))

	# Tragic Baroque Harmonic-Minor Solo Cello & Organ Counter-Melody!
	var melody := [
		[0.0, 2.0, 60], [2.0, 1.0, 63],
		[3.0, 2.0, 68], [5.0, 1.0, 67],
		[6.0, 2.0, 65], [8.0, 1.0, 63],
		[9.0, 2.0, 62], [11.0, 1.0, 59],  # Dramatic B natural!
		[12.0, 2.0, 60], [14.0, 1.0, 67],
		[15.0, 2.0, 70], [17.0, 1.0, 68],
		[18.0, 2.0, 65], [20.0, 1.0, 61], # Neapolitan Db!
		[21.0, 2.6, 59],
	]
	for mn in melody:
		if _cancel: return {}
		_mix_wrap(exp_buf, float(mn[0]) * beat, _dark_cello(_hz(int(mn[2])), float(mn[1]) * beat + 0.15, 0.36, rng))

	# Ch. V COMBAT ("DIES IRAE OF MALAKOR"): Apocalyptic Boss Requiem — thunderous drums, blazing war-horns, organ & choir!
	var cmb_buf := PackedFloat32Array()
	cmb_buf.resize(n)
	var drum_boss := _doom_drum(0.38, 48.0, 0.82, rng)
	var drum_snare := _doom_drum(0.16, 118.0, 0.54, rng)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r0: int = int(chords[b][0])
		var r2: int = int(chords[b][2])
		var r3: int = int(chords[b][3])
		for s in 6:
			var ts := t0 + float(s) * (beat * 0.5)
			_mix_wrap(cmb_buf, ts, drum_boss if (s == 0 or s == 3 or s == 4) else drum_snare)
		# Furious Gothic Pipe Organ & Dark Choir boss chord slams!
		_mix_wrap(cmb_buf, t0, _pipe_organ(_hz(r0), bar + 0.2, 0.42, rng))
		_mix_wrap(cmb_buf, t0, _dark_choir(_hz(r2 + 12), bar + 0.25, 0.34, rng))
		_mix_wrap(cmb_buf, t0, _dark_choir(_hz(r3 + 12), bar + 0.25, 0.30, rng))
		# Blazing apocalyptic brass war-horn fanfare!
		_mix_wrap(cmb_buf, t0, _war_horn(_hz(r0 + 12), beat * 1.6, 0.42))
		_mix_wrap(cmb_buf, t0 + beat * 1.5, _war_horn(_hz(r3 + 12), beat * 1.4, 0.36))
		if b % 2 == 0:
			_mix_wrap(cmb_buf, t0, _iron_bell(_hz(r0 + 24), 3.6, 0.30))

	return {
		"chapter": 5,
		"title": get_chapter_track_title(5),
		"explore": _pack_wav(exp_buf, true, 0.88),
		"combat": _pack_wav(cmb_buf, true, 0.90),
		"mystery": _build_chapter_mystery(5, total_s, 36, rng),
		"ambience": _build_realm_ambience(5, rng),
	}


# ============================================================================
# PROCEDURAL SFX BANK (Dark, Crisp Tactile Feedback)
# ============================================================================
func _build_sfx_sync() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201
	_sfx_streams["footstep_stone"] = _pack_wav(_doom_drum(0.11, 165.0, 0.55, rng), false, 0.55)
	_sfx_streams["footstep_grass"] = _pack_wav(_doom_drum(0.10, 110.0, 0.35, rng), false, 0.42)
	_sfx_streams["sword_swing"] = _pack_wav(_make_whoosh(0.24, rng), false, 0.72)
	_sfx_streams["sword_hit"] = _pack_wav(_doom_drum(0.24, 115.0, 0.85, rng), false, 0.85)
	_sfx_streams["shield_block"] = _pack_wav(_anvil_clang(520.0, 0.32, 0.85, rng), false, 0.82)
	_sfx_streams["player_hurt"] = _pack_wav(_doom_drum(0.26, 90.0, 0.85, rng), false, 0.82)
	_sfx_streams["coin"] = _pack_wav(_make_chord([93, 97], 0.36, 0.045, true), false, 0.75)
	_sfx_streams["pickup"] = _pack_wav(_make_chord([62, 65, 69, 74], 0.65, 0.06, false), false, 0.82)
	_sfx_streams["sun_sight"] = _pack_wav(_make_chord([62, 69, 74, 81, 86], 1.25, 0.065, true), false, 0.86)
	_sfx_streams["fountain"] = _pack_wav(_make_chord([62, 69, 74, 78, 81], 1.10, 0.075, true), false, 0.84)
	_sfx_streams["cauldron"] = _pack_wav(_make_chord([64, 67, 71, 76], 1.00, 0.08, true), false, 0.84)
	_sfx_streams["unpetrify"] = _pack_wav(_make_chord([50, 57, 62, 66, 69, 74], 1.75, 0.06, true), false, 0.88)
	_sfx_streams["rune_slot"] = _pack_wav(_make_chord([50, 57, 62, 69], 1.35, 0.055, true), false, 0.86)
	_sfx_streams["portal_open"] = _pack_wav(_make_chord([38, 45, 50, 54, 62, 69, 74, 81], 2.1, 0.08, true), false, 0.90)
	_sfx_streams["bell_toll"] = _pack_wav(_iron_bell(_hz(45), 2.8, 0.94), false, 0.92)
	_sfx_streams["whetstone"] = _pack_wav(_make_chord([76, 83, 88], 0.55, 0.04, true), false, 0.80)
	_sfx_streams["wish_chime"] = _pack_wav(_make_chord([62, 66, 69, 74, 78, 81], 1.45, 0.065, false), false, 0.86)
	_sfx_streams["crate_break"] = _pack_wav(_doom_drum(0.32, 108.0, 0.90, rng), false, 0.86)
	_sfx_streams["wisp_chime"] = _pack_wav(_make_chord([81, 86, 90, 93], 0.85, 0.055, true), false, 0.78)
	_sfx_streams["parry_clang"] = _pack_wav(_anvil_clang(680.0, 0.75, 0.95, rng), false, 0.94)
	_sfx_streams["dodge_whoosh"] = _pack_wav(_make_whoosh(0.22, rng), false, 0.76)
	_sfx_streams["boss_slam"] = _pack_wav(_doom_drum(0.58, 52.0, 0.96, rng), false, 0.95)
	_sfx_streams["brazier_ignite"] = _pack_wav(_make_whoosh(0.62, rng), false, 0.88)
	_sfx_streams["stone_chime_1"] = _pack_wav(_make_chord([62, 69, 74], 1.35, 0.03, true), false, 0.86)
	_sfx_streams["stone_chime_2"] = _pack_wav(_make_chord([65, 72, 77], 1.35, 0.03, true), false, 0.86)
	_sfx_streams["stone_chime_3"] = _pack_wav(_make_chord([69, 76, 81], 1.65, 0.03, true), false, 0.88)
	_sfx_streams["discovery_swell"] = _pack_wav(_make_chord([50, 57, 62, 69, 74], 1.55, 0.08, false), false, 0.78)
	_sfx_streams["mirror_turn"] = _pack_wav(_make_chord([74, 79, 86], 0.75, 0.04, true), false, 0.84)
	_sfx_streams["valve_turn"] = _pack_wav(_doom_drum(0.36, 92.0, 0.78, rng), false, 0.82)
	_sfx_streams["anvil_strike"] = _pack_wav(_anvil_clang(440.0, 0.95, 0.95, rng), false, 0.94)
	_sfx_streams["steam_hiss"] = _pack_wav(_make_whoosh(0.55, rng), false, 0.84)
	_sfx_streams["bridge_lower"] = _pack_wav(_doom_drum(0.95, 48.0, 0.96, rng), false, 0.95)
	_sfx_streams["ice_chime_1"] = _pack_wav(_make_chord([72, 79], 1.40, 0.02, true), false, 0.88)
	_sfx_streams["ice_chime_2"] = _pack_wav(_make_chord([76, 83], 1.40, 0.02, true), false, 0.88)
	_sfx_streams["ice_chime_3"] = _pack_wav(_make_chord([79, 86], 1.40, 0.02, true), false, 0.88)
	_sfx_streams["ice_chime_4"] = _pack_wav(_make_chord([84, 91], 1.65, 0.02, true), false, 0.90)
	_sfx_streams["mask_reforge"] = _pack_wav(_make_chord([50, 57, 62, 66, 69, 74, 78, 81, 86], 2.8, 0.075, true), false, 0.94)
	_sfx_streams["spriggan_alert"] = _pack_wav(_make_growl(0.32, rng), false, 0.72)
	_sfx_streams["spriggan_defeat"] = _pack_wav(_doom_drum(0.45, 76.0, 0.82, rng), false, 0.80)
	_sfx_streams["party_pet"] = _pack_wav(_make_festive_chirp(rng), false, 0.84)
	_sfx_streams["firework_pop"] = _pack_wav(_make_chord([74, 78, 81, 86, 90], 0.90, 0.03, true), false, 0.72)
	_sfx_streams["animal_cat_meow"] = _pack_wav(_make_cat_meow(rng), false, 0.86)
	_sfx_streams["animal_puppy_bark"] = _pack_wav(_make_puppy_bark(rng), false, 0.86)
	_sfx_streams["animal_bunny_squeak"] = _pack_wav(_make_bunny_squeak(rng), false, 0.80)
	_sfx_streams["animal_fox_yip"] = _pack_wav(_make_fox_yip(rng), false, 0.82)
	_sfx_streams["animal_deer_call"] = _pack_wav(_make_deer_call(rng), false, 0.84)
	_sfx_streams["animal_bear_chuff"] = _pack_wav(_make_bear_chuff(rng), false, 0.86)
	_sfx_streams["animal_bird_squawk"] = _pack_wav(_make_bird_squawk(rng), false, 0.84)
	_sfx_streams["animal_beast_growl"] = _pack_wav(_make_beast_growl(rng), false, 0.88)
	_sfx_streams["ui_click"] = _pack_wav(_iron_bell(720.0, 0.07, 0.55), false, 0.55)


static func _make_cat_meow(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Expressive rising-falling "Mrrrow!" with warm purr flutter!
	var dur := 0.56
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := 490.0 + sin(u * PI) * 290.0 - u * 110.0
		ph += TAU * f / float(SR)
		var purr := 0.82 + 0.18 * sin(TAU * 27.0 * float(i) / float(SR))
		var env := pow(sin(u * PI), 0.7) * purr
		var s := sin(ph) * 0.58 + sin(ph * 2.0) * 0.28 + sin(ph * 3.0) * 0.12 + rng.randf_range(-0.04, 0.04)
		buf[i] = s * env * 0.72
	return buf


static func _make_puppy_bark(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Playful double "Arf! Woof!" with bouncy upward pitch swoop!
	var dur := 0.44
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var bursts := [[0.0, 0.14, 300.0, 520.0], [0.20, 0.38, 260.0, 460.0]]
	var ph := 0.0
	for i in n:
		var t := float(i) / float(SR)
		var v := 0.0
		for b in bursts:
			var t0 := float(b[0])
			var t1 := float(b[1])
			if t >= t0 and t <= t1:
				var u := (t - t0) / (t1 - t0)
				var f := lerpf(float(b[2]), float(b[3]), sin(u * PI))
				ph += TAU * f / float(SR)
				var env := sin(u * PI) * exp(-u * 1.4)
				v += (sin(ph) * 0.55 + sin(ph * 2.0) * 0.30 + rng.randf_range(-0.18, 0.18)) * env
		buf[i] = v * 0.78
	return buf


static func _make_bunny_squeak(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Adorable rapid high-pitched "Squeak-chirp-squeak!"
	var dur := 0.38
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var chirps := [[0.02, 0.10, 1450.0, 2150.0], [0.14, 0.22, 1650.0, 2350.0], [0.25, 0.34, 1500.0, 2050.0]]
	for i in n:
		var t := float(i) / float(SR)
		var v := 0.0
		for c in chirps:
			var t0 := float(c[0])
			var t1 := float(c[1])
			if t >= t0 and t <= t1:
				var u := (t - t0) / (t1 - t0)
				var f := lerpf(float(c[2]), float(c[3]), u)
				ph += TAU * f / float(SR)
				v += (sin(ph) * 0.72 + sin(ph * 2.0) * 0.20) * sin(u * PI)
		buf[i] = v * 0.58
	return buf


static func _make_fox_yip(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Bright playful "Yip-yap!" golden fox call!
	var dur := 0.42
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var yips := [[0.01, 0.15, 680.0, 1280.0], [0.20, 0.37, 740.0, 1180.0]]
	for i in n:
		var t := float(i) / float(SR)
		var v := 0.0
		for y in yips:
			var t0 := float(y[0])
			var t1 := float(y[1])
			if t >= t0 and t <= t1:
				var u := (t - t0) / (t1 - t0)
				var f := lerpf(float(y[2]), float(y[3]), pow(sin(u * PI), 0.75))
				ph += TAU * f / float(SR)
				v += (sin(ph) * 0.60 + sin(ph * 2.0) * 0.25 + rng.randf_range(-0.08, 0.08)) * sin(u * PI)
		buf[i] = v * 0.68
	return buf


static func _make_deer_call(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Radiant melodic forest sun-deer call with soft shimmer!
	var dur := 0.62
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := 420.0 + sin(u * PI * 1.15) * 210.0 + sin(u * TAU * 7.0) * 14.0
		ph += TAU * f / float(SR)
		var env := sin(u * PI) * (1.0 - 0.35 * u)
		buf[i] = (sin(ph) * 0.55 + sin(ph * 1.5) * 0.25 + sin(ph * 2.0) * 0.18) * env * 0.70
	return buf


static func _make_bear_chuff(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Jolly warm friendly honey-bear "Huff-grr-mrr!"
	var dur := 0.54
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := 112.0 + sin(u * PI * 2.0) * 32.0 - u * 18.0
		ph += TAU * f / float(SR)
		var rumble := 0.75 + 0.25 * sin(TAU * 22.0 * float(i) / float(SR))
		var env := sin(u * PI) * rumble
		var s := sin(ph) * 0.52 + sin(ph * 2.0) * 0.28 + rng.randf_range(-0.14, 0.14)
		buf[i] = s * env * 0.78
	return buf


static func _make_bird_squawk(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Sharp crow/raven/griffin "KAW-SKREE!" squawk!
	var dur := 0.40
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := lerpf(1260.0, 680.0, u) + sin(u * TAU * 18.0) * 85.0
		ph += TAU * f / float(SR)
		var env := pow(sin(u * PI), 0.55)
		var s := tanh((sin(ph) * 0.75 + sin(ph * 2.3) * 0.45 + rng.randf_range(-0.22, 0.22)) * 2.0)
		buf[i] = s * env * 0.62
	return buf


static func _make_beast_growl(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Deep guttural dragon/wyrm/hydra snarl-roar!
	var dur := 0.68
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := 84.0 + sin(u * PI) * 48.0 - u * 22.0
		ph += TAU * f / float(SR)
		var rasp := 0.65 + 0.35 * sin(TAU * 31.0 * float(i) / float(SR))
		var env := pow(sin(u * PI), 0.6) * rasp
		var s := tanh((sin(ph) * 0.60 + sin(ph * 1.5) * 0.35 + rng.randf_range(-0.28, 0.28)) * 2.2)
		buf[i] = s * env * 0.80
	return buf


static func _make_festive_chirp(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(0.48 * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var notes := [74, 78, 81, 86]
	for idx in notes.size():
		var seg := _festive_chime(_hz(notes[idx]), 0.28, 0.42)
		var st := int(float(idx) * 0.055 * SR)
		for i in seg.size():
			if st + i < n:
				buf[st + i] += seg[i]
	return buf


# ============================================================================
# POST-VICTORY FESTIVAL INSTRUMENT PALETTE & 5 JOYFUL MAJOR-KEY PARTY SONGS!
# ============================================================================
static func _festive_harp(freq: float, dur: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var period := maxi(2, int(round(float(SR) / freq)))
	var ring := PackedFloat32Array()
	ring.resize(period)
	var prev := 0.0
	for i in period:
		prev = prev * 0.36 + rng.randf_range(-1.0, 1.0) * 0.64
		ring[i] = prev
	var out := PackedFloat32Array()
	out.resize(n)
	var idx := 0
	for i in n:
		out[i] = ring[idx]
		var nxt := (idx + 1) % period
		ring[idx] = 0.496 * (ring[idx] + ring[nxt])
		idx = nxt
	var rel := mini(int(0.10 * SR), n)
	for i in rel:
		out[n - 1 - i] *= float(i) / float(rel)
	for i in n:
		out[i] *= amp
	return out


static func _festive_flute(freq: float, dur: float, amp: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var att := maxf(1.0, 0.045 * SR)
	var rel := maxf(1.0, 0.12 * SR)
	for i in n:
		var t := float(i) / float(SR)
		var vib := 1.0 + 0.010 * clampf((t - 0.08) / 0.18, 0.0, 1.0) * sin(TAU * 6.0 * t)
		ph += TAU * freq * vib / float(SR)
		var tone := sin(ph) + 0.32 * sin(2.0 * ph) + 0.10 * sin(3.0 * ph)
		var air := rng.randf_range(-1.0, 1.0) * (exp(-t / 0.04) * 0.12 + 0.018)
		var env := 1.0
		if i < int(att):
			env = float(i) / att
		elif i > n - int(rel):
			env = float(n - i) / rel
		out[i] = (tone + air) * 0.56 * env * amp
	return out


static func _festive_chime(freq: float, dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SR)
		var a := minf(1.0, t / 0.008)
		# Pure bright consonant major harmonics (sparkling sleigh-bell / glockenspiel!)
		var v := 0.72 * sin(TAU * freq * t) * exp(-t / (dur * 0.42))
		v += 0.38 * sin(TAU * freq * 2.0 * t) * exp(-t / (dur * 0.30))
		v += 0.18 * sin(TAU * freq * 3.0 * t) * exp(-t / (dur * 0.20))
		out[i] = v * 0.58 * a * amp
	return out


static func _festive_drum(dur: float, pitch: float, amp: float, tambourine: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / float(SR)
		var f := pitch * (1.0 + 0.45 * exp(-t / 0.02))
		ph += TAU * f / float(SR)
		var skin := sin(ph) * exp(-t / 0.11)
		var jingle := 0.0
		if tambourine:
			jingle = (rng.randf_range(-1.0, 1.0) * 0.4 + 0.3 * sin(TAU * 4200.0 * t) + 0.25 * sin(TAU * 5800.0 * t)) * exp(-t / 0.065) * 0.45
		out[i] = (skin * 0.75 + jingle) * amp
	return out


static func _festive_brass(freq: float, dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var att := maxf(1.0, minf(0.08, dur * 0.18) * SR)
	var rel := maxf(1.0, minf(0.18, dur * 0.25) * SR)
	var w0 := TAU * freq / float(SR)
	for i in n:
		var fi := float(i)
		var v := sin(w0 * fi) + 0.60 * sin(w0 * 2.0 * fi) + 0.38 * sin(w0 * 3.0 * fi) + 0.20 * sin(w0 * 4.0 * fi)
		var env := 1.0
		if i < int(att):
			env = float(i) / att
		elif i > n - int(rel):
			env = float(n - i) / rel
		out[i] = v * 0.34 * env * amp
	return out


static func _build_party_ambience(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 8.0
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(SR)
		lp = lp * 0.94 + rng.randf_range(-1.0, 1.0) * 0.06
		buf[i] = lp * (0.45 + 0.30 * sin(TAU * t / dur)) * 0.55
	# Cheerful sunlit songbird chirps & distant festival sparkles!
	for bt in [0.8, 1.15, 3.1, 5.4, 5.7, 7.1]:
		var f0 := rng.randf_range(1350.0, 1950.0)
		var cn := int(0.16 * SR)
		var clip := PackedFloat32Array()
		clip.resize(cn)
		for i in cn:
			var ct := float(i) / float(SR)
			var f := f0 + 420.0 * sin(PI * ct / 0.16)
			clip[i] = sin(TAU * f * ct) * sin(PI * ct / 0.16) * 0.26
		_mix_wrap(buf, float(bt), clip)
	return _pack_wav(buf, true, 0.42)


func _bg_build_party_realms() -> void:
	while not _cancel:
		var next_ch := 0
		_mutex.lock()
		if not _built_party_chapters.has(_priority_chapter):
			next_ch = _priority_chapter
		else:
			for c in [1, 2, 3, 4, 5]:
				if not _built_party_chapters.has(c):
					next_ch = c
					break
		_mutex.unlock()
		if next_ch == 0:
			return
		var pack := _synthesize_party_chapter(next_ch)
		if _cancel or pack.is_empty():
			return
		_mutex.lock()
		_built_party_chapters[next_ch] = pack
		_mutex.unlock()


func _synthesize_party_chapter(chapter: int) -> Dictionary:
	match chapter:
		1: return _compose_party_ch1_solmere()
		2: return _compose_party_ch2_bayou()
		3: return _compose_party_ch3_feast()
		4: return _compose_party_ch4_aurora()
		5: return _compose_party_ch5_coronation()
		_: return _compose_party_ch1_solmere()


## PARTY CH. I: "Solmere Midsummer Jig" (D Major, upbeat 118 BPM Celtic Festival Reel!)
func _compose_party_ch1_solmere() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9101
	var beat := 60.0 / 118.0
	var bar := beat * 4.0
	var total_s := bar * 8.0
	var n := int(total_s * SR)
	var chords := [
		[50, [62, 66, 69, 74, 69, 66, 74, 69]],  # D
		[43, [55, 59, 62, 67, 62, 59, 67, 62]],  # G
		[45, [57, 61, 64, 69, 64, 61, 69, 64]],  # A
		[50, [62, 66, 69, 74, 73, 69, 66, 62]],  # D
		[47, [59, 62, 66, 71, 66, 62, 71, 66]],  # Bm
		[43, [55, 59, 62, 67, 62, 59, 67, 62]],  # G
		[45, [57, 61, 64, 69, 67, 64, 61, 57]],  # A7
		[50, [62, 66, 69, 74, 69, 66, 62, 69]],  # D!
	]
	var drum_b := _festive_drum(0.20, 96.0, 0.42, false, rng)
	var tamb := _festive_drum(0.18, 160.0, 0.34, true, rng)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r: int = int(chords[b][0])
		_mix_wrap(buf, t0, _dark_cello(_hz(r - 12), bar + 0.2, 0.24, rng))
		_mix_wrap(buf, t0, drum_b)
		_mix_wrap(buf, t0 + beat, tamb)
		_mix_wrap(buf, t0 + beat * 2.0, drum_b)
		_mix_wrap(buf, t0 + beat * 2.5, drum_b)
		_mix_wrap(buf, t0 + beat * 3.0, tamb)
		var arp: Array = chords[b][1]
		for s in arp.size():
			_mix_wrap(buf, t0 + float(s) * (beat * 0.5), _festive_harp(_hz(int(arp[s])), 0.85, 0.30 if (s % 2 == 0) else 0.22, rng))
	var jig := [
		[0.0, 0.5, 74], [0.5, 0.5, 76], [1.0, 1.0, 78], [2.0, 0.5, 81], [2.5, 0.5, 78], [3.0, 1.0, 74],
		[4.0, 0.5, 79], [4.5, 0.5, 78], [5.0, 1.0, 76], [6.0, 1.0, 74], [7.0, 1.0, 71],
		[8.0, 0.5, 73], [8.5, 0.5, 76], [9.0, 1.0, 81], [10.0, 0.5, 79], [10.5, 0.5, 76], [11.0, 1.0, 73],
		[12.0, 1.5, 74], [13.5, 0.5, 76], [14.0, 1.0, 78], [15.0, 1.0, 81],
		[16.0, 1.0, 83], [17.0, 0.5, 81], [17.5, 0.5, 78], [18.0, 1.0, 74], [19.0, 1.0, 78],
		[20.0, 1.0, 79], [21.0, 0.5, 78], [21.5, 0.5, 76], [22.0, 1.0, 74], [23.0, 1.0, 71],
		[24.0, 0.5, 73], [24.5, 0.5, 74], [25.0, 1.0, 76], [26.0, 1.0, 81], [27.0, 1.0, 79],
		[28.0, 1.0, 78], [29.0, 1.0, 76], [30.0, 2.0, 74],
	]
	for jn in jig:
		if _cancel: return {}
		_mix_wrap(buf, float(jn[0]) * beat, _festive_flute(_hz(int(jn[2])), float(jn[1]) * beat, 0.36, rng))
	var w := _pack_wav(buf, true, 0.88)
	var amb := _build_party_ambience(rng)
	return {"chapter": 1, "title": "Solmere Midsummer Jig", "explore": w, "combat": w, "mystery": amb, "ambience": amb}


## PARTY CH. II: "Lanterns on the Silver Bayou" (G Major / Mixolydian, joyful 108 BPM lantern dance!)
func _compose_party_ch2_bayou() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9202
	var beat := 60.0 / 108.0
	var bar := beat * 4.0
	var total_s := bar * 8.0
	var n := int(total_s * SR)
	var chords := [
		[43, [55, 59, 62, 67, 71, 67, 62, 59]],  # G
		[41, [53, 57, 60, 65, 69, 65, 60, 57]],  # F (jolly Mixolydian bounce!)
		[48, [60, 64, 67, 72, 67, 64, 60, 67]],  # C
		[43, [55, 59, 62, 67, 62, 59, 67, 62]],  # G
		[48, [60, 64, 67, 72, 76, 72, 67, 64]],  # C
		[50, [62, 66, 69, 74, 69, 66, 62, 69]],  # D
		[43, [55, 59, 62, 67, 71, 67, 62, 59]],  # G
		[50, [62, 66, 69, 74, 72, 69, 66, 62]],  # D7 -> G!
	]
	var drum_b := _festive_drum(0.22, 86.0, 0.42, false, rng)
	var tamb := _festive_drum(0.18, 170.0, 0.34, true, rng)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r: int = int(chords[b][0])
		_mix_wrap(buf, t0, _dark_cello(_hz(r), bar + 0.2, 0.24, rng))
		_mix_wrap(buf, t0, drum_b)
		_mix_wrap(buf, t0 + beat * 1.0, tamb)
		_mix_wrap(buf, t0 + beat * 1.5, drum_b)
		_mix_wrap(buf, t0 + beat * 3.0, tamb)
		var arp: Array = chords[b][1]
		for s in arp.size():
			_mix_wrap(buf, t0 + float(s) * (beat * 0.5), _festive_harp(_hz(int(arp[s])), 0.9, 0.28, rng))
		_mix_wrap(buf, t0 + beat * 2.0, _festive_chime(_hz(int(arp[4]) + 12), 1.4, 0.22))
	var mel := [
		[0.0, 1.0, 79], [1.0, 0.5, 76], [1.5, 0.5, 74], [2.0, 1.0, 71], [3.0, 1.0, 74],
		[4.0, 1.0, 77], [5.0, 0.5, 76], [5.5, 0.5, 74], [6.0, 2.0, 72],
		[8.0, 1.0, 76], [9.0, 1.0, 79], [10.0, 1.0, 81], [11.0, 1.0, 79],
		[12.0, 2.5, 74], [14.5, 1.5, 71],
		[16.0, 1.0, 76], [17.0, 1.0, 79], [18.0, 1.0, 84], [19.0, 1.0, 83],
		[20.0, 1.0, 81], [21.0, 1.0, 78], [22.0, 2.0, 74],
		[24.0, 1.0, 79], [25.0, 0.5, 81], [25.5, 0.5, 83], [26.0, 1.0, 86], [27.0, 1.0, 83],
		[28.0, 1.5, 81], [29.5, 0.5, 78], [30.0, 2.0, 79],
	]
	for mn in mel:
		if _cancel: return {}
		_mix_wrap(buf, float(mn[0]) * beat, _festive_flute(_hz(int(mn[2])), float(mn[1]) * beat, 0.34, rng))
	var w := _pack_wav(buf, true, 0.88)
	var amb := _build_party_ambience(rng)
	return {"chapter": 2, "title": "Lanterns on the Silver Bayou", "explore": w, "combat": w, "mystery": amb, "ambience": amb}


## PARTY CH. III: "Dwarven Anvil Polka & Feast" (E Major, hearty 124 BPM tavern brass celebration!)
func _compose_party_ch3_feast() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9303
	var beat := 60.0 / 124.0
	var bar := beat * 4.0
	var total_s := bar * 8.0
	var n := int(total_s * SR)
	var chords := [
		[40, 47, 56],  # E
		[45, 52, 61],  # A
		[47, 54, 63],  # B
		[40, 47, 56],  # E
		[45, 52, 61],  # A
		[40, 47, 56],  # E
		[47, 54, 63],  # B7
		[40, 47, 56],  # E!
	]
	var stomp := _festive_drum(0.24, 72.0, 0.52, false, rng)
	var clink := _festive_chime(987.7, 0.42, 0.28)
	var tamb := _festive_drum(0.16, 155.0, 0.38, true, rng)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r0: int = int(chords[b][0])
		var r1: int = int(chords[b][1])
		var r2: int = int(chords[b][2])
		# Hearty oom-pah tavern polka bass + cheering tankard clinks!
		_mix_wrap(buf, t0, stomp)
		_mix_wrap(buf, t0, _festive_brass(_hz(r0), beat * 0.9, 0.36))
		_mix_wrap(buf, t0 + beat, tamb)
		_mix_wrap(buf, t0 + beat, _festive_harp(_hz(r2), 0.55, 0.34, rng))
		_mix_wrap(buf, t0 + beat * 2.0, stomp)
		_mix_wrap(buf, t0 + beat * 2.0, _festive_brass(_hz(r1), beat * 0.9, 0.34))
		_mix_wrap(buf, t0 + beat * 3.0, tamb)
		_mix_wrap(buf, t0 + beat * 3.0, clink)
	var fanfare := [
		[0.0, 1.0, 64], [1.0, 0.5, 68], [1.5, 0.5, 71], [2.0, 1.0, 76], [3.0, 1.0, 71],
		[4.0, 1.0, 73], [5.0, 1.0, 76], [6.0, 2.0, 73],
		[8.0, 1.0, 71], [9.0, 0.5, 73], [9.5, 0.5, 75], [10.0, 1.0, 78], [11.0, 1.0, 75],
		[12.0, 2.0, 76], [14.0, 1.0, 71], [15.0, 1.0, 68],
		[16.0, 1.0, 73], [17.0, 1.0, 76], [18.0, 1.0, 81], [19.0, 1.0, 76],
		[20.0, 1.0, 76], [21.0, 1.0, 71], [22.0, 2.0, 68],
		[24.0, 1.0, 71], [25.0, 1.0, 75], [26.0, 1.0, 78], [27.0, 1.0, 75],
		[28.0, 1.0, 76], [29.0, 1.0, 71], [30.0, 2.0, 76],
	]
	for fn in fanfare:
		if _cancel: return {}
		_mix_wrap(buf, float(fn[0]) * beat, _festive_brass(_hz(int(fn[2])), float(fn[1]) * beat, 0.34))
		_mix_wrap(buf, float(fn[0]) * beat, _festive_flute(_hz(int(fn[2]) + 12), float(fn[1]) * beat, 0.22, rng))
	var w := _pack_wav(buf, true, 0.88)
	var amb := _build_party_ambience(rng)
	return {"chapter": 3, "title": "Dwarven Anvil Polka & Feast", "explore": w, "combat": w, "mystery": amb, "ambience": amb}


## PARTY CH. IV: "Aurora Sleigh-Bell Waltz" (F# Major, sparkling 112 BPM 3/4 winter starlight carnival!)
func _compose_party_ch4_aurora() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9404
	var beat := 60.0 / 112.0
	var bar := beat * 3.0  # Graceful 3/4 sparkling winter carnival waltz!
	var total_s := bar * 8.0
	var n := int(total_s * SR)
	var chords := [
		[42, 54, 58, 61],  # F#
		[47, 59, 63, 66],  # B
		[49, 61, 65, 68],  # C#
		[42, 54, 58, 61],  # F#
		[44, 56, 59, 63],  # G#m
		[47, 59, 63, 66],  # B
		[49, 61, 65, 68],  # C#7
		[42, 54, 58, 61],  # F#!
	]
	var sleigh := _festive_drum(0.16, 200.0, 0.30, true, rng)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r0: int = int(chords[b][0])
		var r1: int = int(chords[b][1])
		var r2: int = int(chords[b][2])
		var r3: int = int(chords[b][3])
		_mix_wrap(buf, t0, _dark_cello(_hz(r0), bar + 0.2, 0.24, rng))
		_mix_wrap(buf, t0, _festive_harp(_hz(r1), 1.2, 0.28, rng))
		_mix_wrap(buf, t0 + beat, sleigh)
		_mix_wrap(buf, t0 + beat, _festive_chime(_hz(r2 + 12), 0.9, 0.24))
		_mix_wrap(buf, t0 + beat * 2.0, sleigh)
		_mix_wrap(buf, t0 + beat * 2.0, _festive_chime(_hz(r3 + 12), 0.9, 0.24))
	var waltz := [
		[0.0, 2.0, 78], [2.0, 1.0, 82],
		[3.0, 2.0, 83], [5.0, 1.0, 82],
		[6.0, 2.0, 80], [8.0, 1.0, 77],
		[9.0, 3.0, 78],
		[12.0, 2.0, 80], [14.0, 1.0, 83],
		[15.0, 2.0, 85], [17.0, 1.0, 83],
		[18.0, 2.0, 82], [20.0, 1.0, 80],
		[21.0, 3.0, 78],
	]
	for wn in waltz:
		if _cancel: return {}
		_mix_wrap(buf, float(wn[0]) * beat, _festive_flute(_hz(int(wn[2])), float(wn[1]) * beat, 0.34, rng))
		_mix_wrap(buf, float(wn[0]) * beat, _festive_chime(_hz(int(wn[2]) + 12), 1.3, 0.16))
	var w := _pack_wav(buf, true, 0.86)
	var amb := _build_party_ambience(rng)
	return {"chapter": 4, "title": "Aurora Sleigh-Bell Waltz", "explore": w, "combat": w, "mystery": amb, "ambience": amb}


## PARTY CH. V: "Coronation of the Eternal Sun" (C Major, triumphant 108 BPM golden cathedral fanfare!)
func _compose_party_ch5_coronation() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9505
	var beat := 60.0 / 108.0
	var bar := beat * 4.0
	var total_s := bar * 8.0
	var n := int(total_s * SR)
	var chords := [
		[36, 48, 52, 55],  # C
		[43, 55, 59, 62],  # G
		[45, 57, 60, 64],  # Am
		[41, 53, 57, 60],  # F
		[36, 48, 52, 55],  # C
		[41, 53, 57, 60],  # F
		[43, 55, 59, 62],  # G
		[36, 48, 52, 55],  # C!
	]
	var timp := _festive_drum(0.32, 65.0, 0.56, false, rng)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for b in chords.size():
		if _cancel: return {}
		var t0 := float(b) * bar
		var r0: int = int(chords[b][0])
		var r1: int = int(chords[b][1])
		var r2: int = int(chords[b][2])
		var r3: int = int(chords[b][3])
		_mix_wrap(buf, t0, _pipe_organ(_hz(r0), bar + 0.25, 0.30, rng))
		_mix_wrap(buf, t0, _dark_choir(_hz(r2 + 12), bar + 0.3, 0.24, rng))
		_mix_wrap(buf, t0, _dark_choir(_hz(r3 + 12), bar + 0.3, 0.22, rng))
		_mix_wrap(buf, t0, timp)
		_mix_wrap(buf, t0 + beat * 2.0, timp)
		_mix_wrap(buf, t0, _festive_chime(_hz(r1 + 24), 2.2, 0.26))
		_mix_wrap(buf, t0 + beat * 2.0, _festive_chime(_hz(r3 + 24), 1.8, 0.22))
	var crown := [
		[0.0, 1.5, 72], [1.5, 0.5, 74], [2.0, 1.0, 76], [3.0, 1.0, 79],
		[4.0, 2.0, 79], [6.0, 1.0, 74], [7.0, 1.0, 76],
		[8.0, 1.5, 72], [9.5, 0.5, 74], [10.0, 2.0, 76],
		[12.0, 2.0, 77], [14.0, 1.0, 76], [15.0, 1.0, 74],
		[16.0, 1.5, 76], [17.5, 0.5, 79], [18.0, 2.0, 84],
		[20.0, 1.5, 81], [21.5, 0.5, 79], [22.0, 2.0, 77],
		[24.0, 1.0, 79], [25.0, 1.0, 83], [26.0, 2.0, 86],
		[28.0, 4.0, 84],
	]
	for cn in crown:
		if _cancel: return {}
		_mix_wrap(buf, float(cn[0]) * beat, _festive_brass(_hz(int(cn[2])), float(cn[1]) * beat, 0.32))
		_mix_wrap(buf, float(cn[0]) * beat, _festive_flute(_hz(int(cn[2])), float(cn[1]) * beat, 0.24, rng))
	var w := _pack_wav(buf, true, 0.88)
	var amb := _build_party_ambience(rng)
	return {"chapter": 5, "title": "Coronation of the Eternal Sun", "explore": w, "combat": w, "mystery": amb, "ambience": amb}


static func _make_whoosh(dur: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(n)
		prev = prev * 0.65 + rng.randf_range(-1.0, 1.0) * 0.35
		out[i] = prev * sin(PI * t)
	return out


static func _make_growl(dur: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(SR)
		var f := 240.0 + 110.0 * sin(TAU * 14.0 * t)
		out[i] = (sin(TAU * f * t) + rng.randf_range(-0.3, 0.3)) * exp(-t / 0.16)
	return out


static func _make_chord(midis: Array, dur: float, stagger: float, use_bell: bool) -> PackedFloat32Array:
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for idx in midis.size():
		var seg := _iron_bell(_hz(int(midis[idx])), maxf(0.25, dur - idx * stagger), 0.32) if use_bell else _dark_lute(_hz(int(midis[idx])), maxf(0.25, dur - idx * stagger), 0.38, rng)
		var st := int(idx * stagger * SR)
		for i in seg.size():
			if st + i < n:
				buf[st + i] += seg[i]
	return buf
