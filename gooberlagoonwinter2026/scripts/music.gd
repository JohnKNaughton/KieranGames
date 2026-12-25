extends Node
## Procedural soundtrack (autoload "Music"). No asset files: a small synthesizer +
## sequencer renders every song below into a looping 22 kHz stereo AudioStreamWAV,
## on WorkerThreadPool threads at startup. The game state is polled to pick a track,
## and tracks crossfade.
##
## Public API:
##   Music.stinger(name)   one-shot jingle, ducks the music. Names: "item_get" (big item),
##                         "small" (minor item / fanfare-lite), "heart" (Health Gem / container),
##                         "secret" (secret found / puzzle solved), "victory", "danger", "faint".
##                         Aliases: "fanfare"->item_get, "puzzle"/"solved"->secret, "gem"->heart.
## Music.register_theme(name, song, island_kind, radius, at_night)  add a theme at runtime.
## Music.playback_position()   seconds into the current track (sync karaoke / lights).
## Area themes: title, sailing, night (sea at night), night_island (land at night), gullhaven,
##   windmere, islands, monkey, volley, horse, keep, thornwood, galecrag, embermaw, citadel,
##   storm (at sea in a storm), battle (enemies close, outside Keeps), credits, boss, final_boss (picked automatically when force_track == "boss" in the final fight).
##   Music.track                                         name of the track now playing
##   Music.is_ready(name)                                true once a track has rendered
##   Music.force_track = "boss"                          override the automatic choice ("" = auto)
##   Music.set_boss_phase(n)   1, 2, 3: later boss phases play the boss theme faster/higher
##                             (Zelda-style "low health" urgency). Resets when the fight ends.
##   The title screen: "title" plays whenever Game.hud.title_open is true (no hook needed).
##
## Debug: run with `-- --export-music=<dir>` to write every track as a .wav and quit.
##
## ---------------------------------------------------------------------------------
## HOW TO EDIT THE SONGS (see the _song_* functions at the bottom of the file)
##   "bpm", "bpb" (beats per bar), "chords": "D:4 Bm G/B:2 A7:2 | ..." (":beats", default
##   one bar; "|" is only for reading). The loop length is the sum of the chord lengths.
##   Parts:
##     melody   {"inst":"flute", "notes":"A4:0.5 D5 F#5:1.5 -:1 C5+E5:2!"}
##              note:beats (the duration carries over), "-" rest, "+" stacks notes, "!" accent
##     follow   {"inst":"harp", "seq":"0:0.5 1 2 3", "low":50}  plays the chord tones of
##              whatever chord is sounding: digits index the chord tones upward from the
##              "low" MIDI note, "c" = the whole chord, "c*" = hold the chord to its end.
##              Bass-ish instruments (bass/tuba/timp) count from the chord's root/slash note.
##     drums    {"kit":"k.h.s.h.", "step":0.5}  k kick, s snare, h shaker, t tambourine,
##              w woodblock, c crash, z cymbal swell, x clap, b boing. Upper case = accent.
##   Any part: "vol", "pan" (-1..1), "oct", "bars":[[from, to], ...] (0-based bars),
##   "attack", "rel", "bright" (synth tweaks).
## Instruments: strings, fiddle, lowstr, pad, brass, flute, accordion, eerie, harp, guitar,
##   pizz, bass, tuba, bassoon, musicbox, glock, xylo, timp.
## ---------------------------------------------------------------------------------

const SR := 22050
const TS := 2048
const TM := 2047
const FADE := 2.2
const BASE_DB := -8.0
const DUCK_DIALOG := -6.0
const DUCK_STINGER := -10.0
const ORDER := ["title", "sailing", "gullhaven", "windmere", "islands", "night", "keep", "thornwood", "boss",
		"item_get", "victory", "danger", "monkey", "volley", "horse", "night_island", "galecrag", "embermaw",
		"citadel", "final_boss", "secret", "heart", "small", "storm", "credits", "faint", "sailing_b", "islands_b", "battle", "veggie"]
const STINGERS := ["item_get", "victory", "danger", "secret", "heart", "small", "faint"]
const STING_ALIAS := {"fanfare": "item_get", "puzzle": "secret", "solved": "secret", "gem": "heart",
		"heart_get": "heart", "small_item": "small", "secret_found": "secret"}
## Render order: title + stingers first (high priority), then the common areas.
const RENDER_FIRST := ["title", "item_get", "victory", "danger", "secret", "heart", "small", "faint"]
const RENDER_REST := ["gullhaven", "sailing", "islands", "windmere", "night_island", "night", "storm", "sailing_b", "islands_b", "battle", "monkey", "veggie",
		"volley", "horse", "keep", "thornwood", "galecrag", "embermaw", "boss", "citadel", "final_boss", "credits"]

var track := ""
var boss_phase := 1
var _extra_songs := {}          # name -> song Dictionary (register_theme)
var _kind_theme := {}           # island kind -> [theme, radius, at_night]
var _quitting := false
var force_track := ""
var external_mute := false      # set true while a self-scored subgame (e.g. Trivia Survival Island) owns Music!

var _t_sine := PackedFloat32Array()
var _t_saw := PackedFloat32Array()
var _t_reed := PackedFloat32Array()
var _t_flute := PackedFloat32Array()
var _t_pan := PackedFloat32Array()
var _t_bass := PackedFloat32Array()

var _streams := {}             # name -> AudioStreamWAV
var _results := {}             # name -> [AudioStreamWAV] (filled by the render threads)
var _tasks := {}               # name -> WorkerThreadPool task id
var _mutex := Mutex.new()
var _players: Array[AudioStreamPlayer] = []
var _fade := [0.0, 0.0]
var _active := 0
var _sting: AudioStreamPlayer
var _poll := 0.0
var _duck := 0.0
var _want_last := ""
var _sail_pick := "sailing_b"
var _battle_until := 0.0
var _bus := -1
var _lp_slot := -1
var _muffled := false
var _seen_gems := -1           # Game.max_gems last frame (detects Health Gem containers)
var _gems_up_ms := -100000


var _no_cache := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_tables()
	var src: String = (get_script() as GDScript).source_code
	_code_hash = hash(src) if src != "" else hash(Engine.get_version_info().get("string", "") + str(ProjectSettings.get_setting("application/config/version", "")))
	_no_cache = "--no-audio-cache" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var bi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, "Music")
		AudioServer.set_bus_send(bi, "Master")
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.55
		rv.damping = 0.6
		rv.spread = 0.8
		rv.dry = 1.0
		rv.wet = 0.14
		rv.hipass = 0.2
		AudioServer.add_bus_effect(bi, rv)
	# pause-menu muffle: a low-pass on the Music bus, enabled while the game is paused
	_bus = AudioServer.get_bus_index("Music")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 1400.0
	lp.resonance = 0.6
	AudioServer.add_bus_effect(_bus, lp)
	_lp_slot = AudioServer.get_bus_effect_count(_bus) - 1
	AudioServer.set_bus_effect_enabled(_bus, _lp_slot, false)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
	_sting = AudioStreamPlayer.new()
	_sting.bus = "Music"
	_sting.volume_db = BASE_DB + 1.0
	add_child(_sting)

	var export_dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--export-music="):
			export_dir = a.substr(15)
	if export_dir != "":
		_export_all(export_dir)
		return
	# Title first, then the cheap stingers, then the rest (low priority so gameplay stays smooth).
	for n in RENDER_FIRST + RENDER_REST:
		_tasks[n] = WorkerThreadPool.add_task(_render_job.bind(n), n in RENDER_FIRST, "music " + n)


## Register an area theme from another script (stable API for island agents):
##   Music.register_theme("disco", song_dict, "beegee", 140.0, true)
## `song` uses the same format as the _song_* functions below (pass {} to use an
## existing _song_<name>() method). When `island_kind` is given, the theme plays
## on land within `radius` m of that island's centre (Game.island_kinds value);
## `at_night` = keep playing after dark instead of the night lullaby. Rendering
## happens on a worker; until it's ready the usual island theme plays.
## Music.force_track = name also works once it has rendered.
func register_theme(name: String, song: Dictionary = {}, island_kind: String = "", radius: float = 120.0, at_night: bool = true) -> void:
	if not song.is_empty():
		_mutex.lock()
		_extra_songs[name] = song
		_mutex.unlock()
	elif not has_method("_song_" + name):
		push_warning("Music.register_theme: no song for '%s'" % name)
		return
	if island_kind != "":
		_kind_theme[island_kind] = [name, radius, at_night]
	if not _streams.has(name) and not _tasks.has(name):
		_tasks[name] = WorkerThreadPool.add_task(_render_job.bind(name), true, "music " + name)


## Seconds into the current track's loop (for lyric / light sync), -1 if nothing plays.
func playback_position() -> float:
	var p := _players[_active]
	if track == "" or not p.playing:
		return -1.0
	return p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


func set_boss_phase(n: int) -> void:
	boss_phase = clampi(n, 1, 3)


func set_external_mute(on: bool) -> void:
	external_mute = on
	if on:
		for i in 2:
			if i < _players.size():
				_players[i].stop()
				_players[i].volume_db = -80.0
				_fade[i] = 0.0
		if _sting != null and _sting.playing:
			_sting.stop()
		track = ""
		_want_last = ""
		_poll = 0.0


func is_ready(name: String) -> bool:
	return _streams.has(name)


func stinger(name: String) -> void:
	name = str(STING_ALIAS.get(name, name))
	# a big-item jingle for a Health Gem container plays the heart fanfare instead
	if name == "item_get" and ((_seen_gems >= 0 and int(Game.get("max_gems")) > _seen_gems) or Time.get_ticks_msec() - _gems_up_ms < 1500):
		name = "heart"
	_collect()
	if not _streams.has(name):
		return
	_sting.stream = _streams[name]
	_sting.play()


func _exit_tree() -> void:
	_quitting = true   # renders bail out early so quitting never waits on music
	var tq := Time.get_ticks_msec()
	for n in _tasks.keys():
		WorkerThreadPool.wait_for_task_completion(_tasks[n])
	if OS.get_cmdline_user_args().has("--audio-timing"):
		print("Music: exit wait %d ms (boot->exit %d ms)" % [Time.get_ticks_msec() - tq, tq])
	_tasks.clear()


# ------------------------------------------------------------------ runtime / choosing

func _process(delta: float) -> void:
	_collect()
	if external_mute:
		for i in 2:
			if i < _players.size() and _players[i].playing:
				_players[i].stop()
				_players[i].volume_db = -80.0
				_fade[i] = 0.0
		return
	var mg := int(Game.get("max_gems"))
	if mg > _seen_gems and _seen_gems >= 0:
		_gems_up_ms = Time.get_ticks_msec()
	_seen_gems = mg
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		var want := force_track if force_track != "" else _choose()
		if want == "boss" and Game.flag("final_boss_active"):
			want = "final_boss"
		if not _streams.has(want):
			want = _fallback(want)
		# hysteresis: an area change must hold for two polls (1 s) before we switch,
		# so walking along a boundary doesn't flip-flop themes (forced tracks are instant)
		var raw := want
		if raw != _want_last and force_track == "" and track != "title" and track != "":
			want = track
		_want_last = raw
		if want != "" and want != track and _streams.has(want):
			_switch(want)
	var muffle: bool = get_tree().paused and not (is_instance_valid(Game.hud) and Game.hud.get("title_open"))
	if muffle != _muffled and _lp_slot >= 0:
		_muffled = muffle
		AudioServer.set_bus_effect_enabled(_bus, _lp_slot, muffle)
	# boss phase urgency: ease the boss tracks up a semitone per phase
	if not Game.flag("boss_active"):
		boss_phase = 1
	var bossy := track == "boss" or track == "final_boss"
	var want_pitch := pow(2.0, (boss_phase - 1) / 12.0) if bossy else 1.0
	var ap := _players[_active]
	ap.pitch_scale = move_toward(ap.pitch_scale, want_pitch, delta * 0.05)
	_players[1 - _active].pitch_scale = move_toward(_players[1 - _active].pitch_scale, 1.0, delta * 0.05) if not bossy else _players[1 - _active].pitch_scale
	# crossfade + ducking
	var duck_target := 0.0
	if is_instance_valid(Game.hud) and Game.hud.get("dialog_active"):
		duck_target = DUCK_DIALOG
	if _sting.playing:
		duck_target = minf(duck_target, DUCK_STINGER)
	_duck = move_toward(_duck, duck_target, delta * 20.0)
	for i in 2:
		var target := 1.0 if i == _active and track != "" else 0.0
		_fade[i] = move_toward(_fade[i], target, delta / FADE)
		var p := _players[i]
		if _fade[i] <= 0.001:
			if p.playing:
				p.stop()
			p.volume_db = -80.0
		else:
			p.volume_db = BASE_DB + _duck + linear_to_db(sin(_fade[i] * PI * 0.5))   # equal-power


func _switch(name: String) -> void:
	track = name
	_active = 1 - _active
	var p := _players[_active]
	p.pitch_scale = 1.0
	p.stream = _streams[name]
	p.volume_db = -80.0
	_fade[_active] = 0.0
	p.play()


func _choose() -> String:
	var hud = Game.hud
	if not is_instance_valid(hud) or hud.get("title_open"):
		return "title"
	if Game.flag("boss_active"):
		return "final_boss" if Game.flag("final_boss_active") else "boss"
	var pl = Game.player
	if not is_instance_valid(pl) or not pl.is_inside_tree():
		return track if track != "" else "title"
	var pos: Vector3 = pl.global_position
	var night := _is_night()
	# the Gloam Citadel (centre of the map, once it has risen)
	if Game.flag("citadel_up"):
		var dcit := Vector2(pos.x - 160.0, pos.z - 160.0).length()
		if dcit < (60.0 if pl.get("in_boat") else 110.0):
			return "citadel"
	var cell: Vector2i = Game.cell_of(pos)
	var kind: String = str(Game.island_kinds.get(cell, ""))
	var c: Vector3 = Game.cell_center(cell.x, cell.y)
	var d := Vector2(pos.x - c.x, pos.z - c.z).length()
	if kind == "keep":
		if cell == Vector2i(0, 0):
			if d < 95.0:
				return "thornwood"
		elif d < 70.0:
			if cell == Vector2i(4, 0):
				return "galecrag"
			if cell == Vector2i(4, 4):
				return "embermaw"
			return "keep"
	# skirmish music while enemies are close and on Wren's level (Keeps keep their own themes)
	if not pl.get("in_boat") and _streams.has("battle"):
		var now := Time.get_ticks_msec() / 1000.0
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Node3D and is_instance_valid(e) and not e.is_queued_for_deletion():
				var ep: Vector3 = (e as Node3D).global_position
				if absf(ep.y - pos.y) < 3.5 and Vector2(ep.x - pos.x, ep.z - pos.z).length() < 7.5:
					_battle_until = now + 4.0
					break
		if now < _battle_until:
			return "battle"
	if pl.get("in_boat"):
		var m = Game.main
		if is_instance_valid(m) and "storm_amt" in m and float(m.get("storm_amt")) > 0.55:
			return "storm"
		if night:
			return "night"
		# alternate the two sailing themes each time Old Rudder sets out
		if not _want_last in ["sailing", "sailing_b", "storm", "night"] and not track in ["sailing", "sailing_b"]:
			_sail_pick = "sailing_b" if _sail_pick == "sailing" else "sailing"
		return _sail_pick
	var area := "islands" if (cell.x + cell.y) % 2 == 0 else "islands_b"
	if kind == "home" or cell == Vector2i(0, 4):
		area = "gullhaven"
	elif kind == "hub" or cell == Vector2i(2, 2):
		area = "windmere"
	elif kind == "monkey" and d < 110.0:
		area = "monkey"
	elif kind == "veggie" and d < 160.0:
		area = "veggie"
	elif kind == "volley" and d < 110.0:
		area = "volley"
	elif kind == "horse" and d < 130.0:
		area = "horse"
	if _kind_theme.has(kind):
		var kt: Array = _kind_theme[kind]
		if d < float(kt[1]) and _streams.has(str(kt[0])):
			if not night or bool(kt[2]):
				return str(kt[0])
	if night:
		return "night_island"
	return area


func _is_night() -> bool:
	var m = Game.main
	if is_instance_valid(m) and "time_of_day" in m:
		var tod: float = float(m.get("time_of_day"))
		return tod >= 20.0 or tod < 5.0
	return false


## While a newer theme is still rendering, keep to a related one that is ready.
func _fallback(want: String) -> String:
	var alt := {"final_boss": "boss", "citadel": "keep", "galecrag": "keep", "embermaw": "keep",
		"night_island": "night", "storm": "sailing", "sailing_b": "sailing", "islands_b": "islands", "credits": "title", "monkey": "islands", "veggie": "islands", "volley": "islands", "horse": "islands"}
	var a := str(alt.get(want, ""))
	if a != "" and _streams.has(a):
		return a
	return want


func _collect() -> void:
	if _tasks.is_empty():
		return
	var done: Array = []
	for n in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[n]):
			WorkerThreadPool.wait_for_task_completion(_tasks[n])
			done.append(n)
	for n in done:
		_tasks.erase(n)
		_make_stream(n)
	if not done.is_empty() and _tasks.is_empty() and "--audio-timing" in OS.get_cmdline_user_args():
		print("Music: all %d tracks ready at %d ms after boot (%d from disk cache)" % [_streams.size(), Time.get_ticks_msec(), _cache_hits])


func _make_stream(n: String) -> void:
	_mutex.lock()
	var r: Array = _results.get(n, [])
	_results.erase(n)
	_mutex.unlock()
	if not r.is_empty() and r[0] != null:
		_streams[n] = r[0]


func _export_all(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var t0 := Time.get_ticks_msec()
	for n in ORDER:
		_tasks[n] = WorkerThreadPool.add_task(_render_job.bind(n), true, "music " + n)
	for n in ORDER:
		WorkerThreadPool.wait_for_task_completion(_tasks[n])
	_tasks.clear()
	print("Music: rendered %d tracks in %d ms" % [ORDER.size(), Time.get_ticks_msec() - t0])
	for n in ORDER:
		_make_stream(n)
		var s: AudioStreamWAV = _streams.get(n)
		if s:
			var path := dir.path_join("%02d_%s.wav" % [ORDER.find(n) + 1, n])
			s.save_to_wav(path)
			print("Music: wrote %s (%.1f s)" % [path, s.get_length()])
	get_tree().quit()


# ------------------------------------------------------------------ rendering

func _render_job(name: String) -> void:
	var t0 := Time.get_ticks_msec()
	_mutex.lock()
	var extra: Dictionary = _extra_songs.get(name, {})
	_mutex.unlock()
	var song: Dictionary = extra if not extra.is_empty() else call("_song_" + name)
	# Disk cache (user://cache/music): keyed by the song data + this script's code,
	# so editing a song or the synth re-renders it; everything else loads in ms.
	var key := "%d_%d_%d" % [hash(song), _code_hash, SR]
	var r: Array = _cache_load(name, key)
	if r.is_empty():
		r = _render(song, name)
		if not r.is_empty() and r[0] != null:
			_cache_store(name, key, r[0])
	else:
		_cache_hits += 1
	_mutex.lock()
	_results[name] = r
	_mutex.unlock()
	if "--export-music" in " ".join(OS.get_cmdline_user_args()):
		print("Music: %s %d ms" % [name, Time.get_ticks_msec() - t0])


const CACHE_DIR := "user://cache/music"
var _code_hash := 0       # set on the main thread in _ready (read by the render threads)
var _cache_hits := 0


func _cache_path(name: String) -> String:
	return CACHE_DIR.path_join(name.validate_filename() + ".pcm")


## [AudioStreamWAV] from the cache when its key matches, else [].
func _cache_load(name: String, key: String) -> Array:
	if _no_cache:
		return []
	var f := FileAccess.open(_cache_path(name), FileAccess.READ)
	if f == null:
		return []
	var meta = f.get_var()
	if not (meta is Dictionary) or str(meta.get("key", "")) != key:
		return []
	var data := f.get_buffer(int(meta.get("bytes", 0)))
	if data.size() != int(meta.get("bytes", -1)) or data.is_empty():
		return []
	var s := AudioStreamWAV.new()
	s.format = int(meta["format"]) as AudioStreamWAV.Format
	s.stereo = bool(meta["stereo"])
	s.mix_rate = int(meta["mix_rate"])
	s.data = data
	s.loop_mode = int(meta["loop_mode"]) as AudioStreamWAV.LoopMode
	s.loop_begin = int(meta["loop_begin"])
	s.loop_end = int(meta["loop_end"])
	return [s]


func _cache_store(name: String, key: String, s: AudioStreamWAV) -> void:
	if _no_cache or _quitting:
		return
	var path := _cache_path(name)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	var data := s.data
	f.store_var({"key": key, "bytes": data.size(), "format": s.format, "stereo": s.stereo, "mix_rate": s.mix_rate,
		"loop_mode": s.loop_mode, "loop_begin": s.loop_begin, "loop_end": s.loop_end})
	f.store_buffer(data)
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))


func _render(song: Dictionary, name: String) -> Array:
	var bpm: float = song["bpm"]
	var bpb: int = song.get("bpb", 4)
	var loop: bool = song.get("loop", true)
	var spb := 60.0 / bpm
	var chords := _parse_chords(str(song["chords"]), bpb)
	var total_beats := 0.0
	for c in chords:
		total_beats += float(c[1])
	var n_loop := int(round(total_beats * spb * SR))
	var n := n_loop if loop else n_loop + int(2.5 * SR)
	var bl := PackedFloat32Array(); bl.resize(n)
	var bc := PackedFloat32Array(); bc.resize(n)
	var br := PackedFloat32Array(); br.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var cache := {}
	var parts: Array = song["parts"]
	var verbose := "--export-music" in " ".join(OS.get_cmdline_user_args())
	for pi in parts.size():
		if _quitting:
			return [null]
		var part: Dictionary = parts[pi]
		var pan: float = part.get("pan", 0.0)
		var bus := bc
		if pan < -0.25:
			bus = bl
		elif pan > 0.25:
			bus = br
		var vol: float = part.get("vol", 0.5)
		if part.has("kit"):
			var step: float = part.get("step", 0.5)
			var pat := str(part["kit"]).replace(" ", "").replace("|", "")
			var t := 0.0
			var k := 0
			while t < total_beats - 0.0001 and pat.length() > 0:
				var ch := pat[k % pat.length()]
				if ch != "." and _in_bars(part, t, bpb):
					var lc := ch.to_lower()
					var key := "drum" + lc
					if not cache.has(key):
						cache[key] = _drum(lc, rng)
					var v := vol * (1.35 if ch != lc else 1.0) * rng.randf_range(0.85, 1.0)
					_mix(bus, cache[key], int(t * spb * SR), v, n, loop)
				t += step
				k += 1
			continue
		var inst: String = part["inst"]
		var evs: Array
		if part.has("notes"):
			evs = _parse_melody(str(part["notes"]))
			if verbose:
				if absf(_melody_len(str(part["notes"])) - total_beats) > 0.01:
					print("Music: %s part %d (%s) is %.2f beats, loop is %.2f" % [name, pi, inst, _melody_len(str(part["notes"])), total_beats])
		else:
			evs = _follow(part, chords, inst in ["bass", "tuba", "timp"])
		var shift := 12 * int(part.get("oct", 0))
		for e in evs:
			if _quitting:
				return [null]
			var b: float = e[0]
			if b >= total_beats or not _in_bars(part, b, bpb):
				continue
			var m: int = int(e[2]) + shift
			var d: float = float(e[1]) * spb
			var key := "%s|%s|%s|%s|%d|%d" % [inst, part.get("attack", -1), part.get("rel", -1), part.get("bright", -1), m, int(d * 1000.0)]
			if not cache.has(key):
				cache[key] = _note(inst, m, d, part, rng)
			var v: float = vol * float(e[3]) * rng.randf_range(0.88, 1.0)
			_mix(bus, cache[key], int(b * spb * SR), v, n, loop)
	if _quitting:
		return [null]
	return _master(bl, bc, br, n, loop, song, spb)


func _in_bars(part: Dictionary, beat: float, bpb: int) -> bool:
	if not part.has("bars"):
		return true
	var bar := int(floor(beat / bpb + 0.0001))
	for rr in part["bars"]:
		if bar >= int(rr[0]) and bar < int(rr[1]):
			return true
	return false


func _mix(bus: PackedFloat32Array, smp: PackedFloat32Array, start: int, g: float, n: int, wrap: bool) -> void:
	var ln := smp.size()
	if start >= n:
		return
	var first := mini(ln, n - start)
	for i in first:
		bus[start + i] += smp[i] * g
	if wrap and ln > first:
		var rest := mini(ln - first, n)
		for i in rest:
			bus[i] += smp[first + i] * g


func _master(bl: PackedFloat32Array, bc: PackedFloat32Array, br: PackedFloat32Array, n: int, loop: bool, song: Dictionary, spb: float) -> Array:
	var fb: float = song.get("echo", 0.25)
	# Cheap peak estimate from a subsample of the dry mix, used to normalise.
	var est := 0.0
	var k := 0
	while k < n:
		var c0 := bc[k]
		est = maxf(est, maxf(absf(c0 + bl[k] + 0.25 * br[k]), absf(c0 + br[k] + 0.25 * bl[k])))
		k += 3
	var g: float = 0.9 / maxf(est * (1.0 + fb * 0.5), 0.0001) * float(song.get("gain", 1.0))
	var lr := PackedFloat32Array()
	lr.resize(n * 2)
	var dl := int(spb * 0.75 * SR) * 2
	var dr := int(spb * 1.0 * SR) * 2 + 1
	var n2 := n * 2
	var lpl := 0.0
	var lpr := 0.0
	# Warm-up pass over the loop's tail so the start of the loop hears the end's echoes.
	var starts := [0]
	if loop:
		starts = [maxi(0, n - int(2.0 * SR)), 0]
	for from in starts:
		for i in range(int(from), n):
			var c := bc[i]
			var j := i * 2
			var jr := j - dr
			var jl := j + 1 - dl
			if jr < 0:
				jr = jr + n2 if loop else -1
			if jl < 0:
				jl = jl + n2 if loop else -1
			lpl += 0.35 * ((lr[jr] if jr >= 0 else 0.0) - lpl)
			lpr += 0.35 * ((lr[jl] if jl >= 0 else 0.0) - lpr)
			lr[j] = _soft((c + bl[i] + 0.25 * br[i]) * g + fb * lpl)
			lr[j + 1] = _soft((c + br[i] + 0.25 * bl[i]) * g + fb * lpr)
	if not loop:  # fade the tail out
		var fs := n - int(0.4 * SR)
		for i in range(fs, n):
			var f := float(n - i) / float(n - fs)
			lr[i * 2] *= f
			lr[i * 2 + 1] *= f
	# 32-bit float WAV in memory -> Godot converts it to a 16-bit AudioStreamWAV natively.
	var pcm := lr.to_byte_array()
	var h := PackedByteArray()
	h.resize(44)
	h.encode_u32(0, 0x46464952)
	h.encode_u32(4, 36 + pcm.size())
	h.encode_u32(8, 0x45564157)
	h.encode_u32(12, 0x20746d66)
	h.encode_u32(16, 16)
	h.encode_u16(20, 3)
	h.encode_u16(22, 2)
	h.encode_u32(24, SR)
	h.encode_u32(28, SR * 8)
	h.encode_u16(32, 8)
	h.encode_u16(34, 32)
	h.encode_u32(36, 0x61746164)
	h.encode_u32(40, pcm.size())
	h.append_array(pcm)
	var s := AudioStreamWAV.load_from_buffer(h)
	if s and loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = n
	return [s]


## Soft-knee limiter: linear up to 0.8, then a tanh shoulder that never exceeds 1.0
## (the echo feedback can push a dense mix past the normalised peak).
static func _soft(x: float) -> float:
	var ax := absf(x)
	if ax <= 0.8:
		return x
	return signf(x) * (0.8 + 0.2 * tanh((ax - 0.8) / 0.2))


# ------------------------------------------------------------------ parsing

const PC := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const QUAL := {
	"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11],
	"sus4": [0, 5, 7], "sus2": [0, 2, 7], "dim": [0, 3, 6], "dim7": [0, 3, 6, 9], "aug": [0, 4, 8],
	"add9": [0, 4, 7, 14], "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "9": [0, 4, 7, 10, 14],
	"m9": [0, 3, 7, 10, 14], "7sus4": [0, 5, 7, 10],
}


func _pc_of(s: String) -> Array:  # "F#..." -> [pitch class, chars used]
	var pc: int = PC[s[0]]
	var used := 1
	if s.length() > 1 and (s[1] == "#" or s[1] == "b"):
		pc += 1 if s[1] == "#" else -1
		used = 2
	return [(pc + 12) % 12, used]


func _midi(s: String) -> int:
	var a := _pc_of(s)
	return 12 * (int(s.substr(a[1])) + 1) + int(a[0])


func _parse_chords(s: String, bpb: int) -> Array:  # -> [[start, beats, root_pc, bass_pc, intervals]]
	var out: Array = []
	var t := 0.0
	for tok in s.replace("|", " ").split(" ", false):
		var dur := float(bpb)
		var name: String = tok
		if ":" in tok:
			name = tok.get_slice(":", 0)
			dur = float(tok.get_slice(":", 1))
		var bass_pc := -1
		if "/" in name:
			bass_pc = int(_pc_of(name.get_slice("/", 1))[0])
			name = name.get_slice("/", 0)
		var a := _pc_of(name)
		var q := name.substr(a[1])
		var ivs: Array = QUAL.get(q, [0, 4, 7])
		out.append([t, dur, int(a[0]), bass_pc if bass_pc >= 0 else int(a[0]), ivs])
		t += dur
	return out


func _melody_len(s: String) -> float:
	var t := 0.0
	var dur := 1.0
	for tok in s.replace("|", " ").split(" ", false):
		if ":" in tok:
			dur = float(tok.get_slice(":", 1).replace("!", ""))
		t += dur
	return t


func _parse_melody(s: String) -> Array:  # -> [[beat, beats, midi, vel]]
	var out: Array = []
	var t := 0.0
	var dur := 1.0
	for tok0 in s.replace("|", " ").split(" ", false):
		var tok: String = tok0
		var vel := 1.0
		if tok.ends_with("!"):
			vel = 1.3
			tok = tok.left(-1)
		var name := tok
		if ":" in tok:
			name = tok.get_slice(":", 0)
			dur = float(tok.get_slice(":", 1))
		if name != "-" and name != "r":
			for nn in name.split("+", false):
				out.append([t, dur, _midi(nn), vel])
		t += dur
	return out


func _voicing(ivs: Array, root: int, low: int, bass_first: int) -> Array:
	var tones: Array = []
	var lo := low
	if bass_first >= 0:
		lo = low + posmod(bass_first - low, 12)
		tones.append(lo)
	for iv in ivs:
		var pc := (root + int(iv)) % 12
		var m := lo + posmod(pc - lo, 12)
		if int(iv) >= 12:
			m += 12
		if not tones.has(m):
			tones.append(m)
	tones.sort()
	return tones


func _follow(part: Dictionary, chords: Array, rooted: bool) -> Array:
	var out: Array = []
	var low: int = part.get("low", 55)
	var toks := str(part["seq"]).replace("|", " ").split(" ", false)
	for c in chords:
		var start: float = c[0]
		var end: float = start + float(c[1])
		var tones := _voicing(c[4], c[2], low, int(c[3]) if rooted else -1)
		var nt := tones.size()
		var ext: Array = []
		for o in 4:
			for m in tones:
				ext.append(int(m) + 12 * o)
		var t := start
		var dur := 1.0
		var k := 0
		var guard := 0
		while t < end - 0.0001 and guard < 512:
			guard += 1
			var tok: String = toks[k % toks.size()]
			k += 1
			var vel := 1.0
			if tok.ends_with("!"):
				vel = 1.3
				tok = tok.left(-1)
			var sel := tok
			if ":" in tok:
				sel = tok.get_slice(":", 0)
				dur = float(tok.get_slice(":", 1))
			var d := minf(dur, end - t)
			if sel == "c*":
				d = end - t
			if sel == "c" or sel == "c*":
				for m in tones:
					out.append([t, d, int(m), vel])
			elif sel != "-":
				out.append([t, d, int(ext[mini(int(sel), ext.size() - 1)]), vel])
			t += d
	return out


# ------------------------------------------------------------------ instruments

func _build_tables() -> void:
	_t_sine = _table([1.0])
	_t_saw = _table([1.0, 0.5, 0.333, 0.25, 0.2, 0.166, 0.142, 0.125, 0.09, 0.07])
	_t_reed = _table([1.0, 0.12, 0.55, 0.1, 0.35, 0.06, 0.22, 0.04, 0.14])
	_t_flute = _table([1.0, 0.2, 0.07, 0.02])
	_t_pan = _table([1.0, 0.07, 0.32, 0.04, 0.13, 0.02, 0.05])
	_t_bass = _table([1.0, 0.45, 0.2, 0.1, 0.05])


func _table(h: Array) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(TS)
	var peak := 0.0
	for i in TS:
		var x := TAU * i / TS
		var v := 0.0
		for k in h.size():
			v += float(h[k]) * sin(x * (k + 1))
		t[i] = v
		peak = maxf(peak, absf(v))
	for i in TS:
		t[i] /= peak
	return t


func _note(inst: String, m: int, dur: float, p: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var f := 440.0 * pow(2.0, (m - 69) / 12.0)
	var atk: float = p.get("attack", -1.0)
	var rel: float = p.get("rel", -1.0)
	var br: float = p.get("bright", -1.0)
	match inst:
		"strings":
			return _wt(_t_saw, f, dur, [0.996, 1.0, 1.004], 0.004, 5.2, 0.3, _o(atk, 0.22), _o(rel, 0.5), _o(br, 0.3), 1.0, 0.0, rng)
		"fiddle":
			return _wt(_t_saw, f, dur, [0.997, 1.0, 1.003], 0.006, 5.8, 0.12, _o(atk, 0.03), _o(rel, 0.2), _o(br, 0.4), 1.0, 0.0, rng)
		"lowstr":
			return _wt(_t_saw, f, dur, [0.995, 1.0, 1.005], 0.0, 1.0, 0.0, _o(atk, 0.02), _o(rel, 0.18), _o(br, 0.18), 1.0, 0.0, rng)
		"pad":
			return _wt(_t_saw, f, dur, [0.992, 1.0, 1.008], 0.0, 1.0, 0.0, _o(atk, 0.7), _o(rel, 1.2), _o(br, 0.1), 1.0, 0.0, rng)
		"brass":
			return _brass(f, dur, _o(atk, 0.07), _o(rel, 0.2), _o(br, 0.45), rng)
		"flute":
			var s := _wt(_t_flute, f, dur, [1.0], 0.006, 5.4, 0.18, _o(atk, 0.05), _o(rel, 0.14), _o(br, 0.6), 1.0, 0.0, rng)
			_breath(s, dur, 0.07, rng)
			return s
		"panflute":
			# Hollow Andean bamboo zampona / panpipe: warm woody odd harmonics + rich breathy chiff + singing vibrato
			var pf := _wt(_t_pan, f, dur, [1.0], 0.008, 5.5, 0.10, _o(atk, 0.022), _o(rel, 0.16), _o(br, 0.56), 1.0, 0.0, rng)
			_breath(pf, dur, 0.22, rng)
			return pf
		"accordion":
			return _wt(_t_reed, f, dur, [0.993, 1.0, 1.007], 0.0, 1.0, 0.0, _o(atk, 0.025), _o(rel, 0.08), _o(br, 0.45), 1.0, 0.0, rng)
		"eerie":
			return _wt(_t_sine, f, dur, [1.0, 1.003, 2.0], 0.012, 4.2, 0.0, _o(atk, 0.25), _o(rel, 0.6), 1.0, 1.0, 0.0, rng)
		"bassoon":
			return _wt(_t_reed, f, dur, [1.0], 0.0, 1.0, 0.0, _o(atk, 0.015), _o(rel, 0.06), _o(br, 0.3), 1.0, 0.0, rng)
		"tuba":
			return _wt(_t_bass, f, dur, [1.0], 0.0, 1.0, 0.0, _o(atk, 0.02), _o(rel, 0.08), _o(br, 0.25), 0.75, 0.25, rng)
		"bass":
			return _wt(_t_bass, f, dur, [1.0], 0.0, 1.0, 0.0, _o(atk, 0.006), _o(rel, 0.08), _o(br, 0.3), 0.55, 0.3, rng)
		"harp":
			return _ks(f, minf(dur + 1.6, 3.0), 2.6 * clampf(220.0 / f, 0.4, 1.5), _o(br, 0.55), rng)
		"guitar":
			return _ks(f, minf(dur + 0.2, 1.8), 1.4, _o(br, 0.75), rng)
		"nylon":
			# Crisp sunlit Spanish/Andean nylon-string acoustic guitar
			return _ks(f, minf(dur + 0.30, 1.35), 0.92, _o(br, 0.72), rng)
		"charango":
			# Bright high-strung Andean charango / mandolin shimmer
			return _ks(f, minf(dur + 0.22, 1.0), 0.78, _o(br, 0.80), rng)
		"pizz":
			return _ks(f, 0.45, 0.35, _o(br, 0.4), rng)
		"musicbox":
			return _bell(f, 1.8, [1.0, 1.0, 1.5, 2.0, 0.25, 0.6, 3.0, 0.1, 0.3, 4.2, 0.08, 0.12])
		"glock":
			return _bell(f, 1.6, [1.0, 1.0, 1.4, 2.76, 0.35, 0.45, 5.4, 0.12, 0.18])
		"xylo":
			return _bell(f, 0.5, [1.0, 1.0, 0.3, 3.93, 0.3, 0.07, 10.0, 0.06, 0.02])
		"timp":
			var s2 := _bell(f, 1.8, [1.0, 1.0, 0.9, 1.5, 0.35, 0.5, 1.98, 0.22, 0.35, 2.44, 0.1, 0.2])
			_thump(s2, 0.5, rng)
			return s2
	return _wt(_t_sine, f, dur, [1.0], 0.0, 1.0, 0.0, 0.01, 0.1, 1.0, 1.0, 0.0, rng)


func _o(v: float, def: float) -> float:
	return def if v < 0.0 else v


## Wavetable voice(s) (1 or 3 detuned) + vibrato + envelope (attack, optional decay to
## sustain, release) + one-pole low-pass, all in one fused loop for speed.
func _wt(tab: PackedFloat32Array, f: float, dur: float, detune: Array, vib: float, vrate: float,
		vdelay: float, atk: float, rel: float, lpk: float, sus: float, dec: float,
		rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int((dur + rel) * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var three := detune.size() >= 3
	var base := f * TS / SR
	var i1: float = base * float(detune[0])
	var i2: float = base * float(detune[1]) if three else 0.0
	var i3: float = base * float(detune[2]) if three else 0.0
	var p1 := rng.randf() * TS
	var p2 := rng.randf() * TS
	var p3 := rng.randf() * TS
	var lph := rng.randf() * TS
	var linc := vrate * TS / SR
	var idn := 1.0 / maxf(1.0, vdelay * SR)
	var an := maxi(1, int(atk * SR))
	var ian := 1.0 / an
	var rs := int(dur * SR)
	var irn := 1.0 / maxi(1, int(rel * SR))
	var g := 0.3333 if three else 1.0
	var dmul := 1.0 if dec <= 0.0 else exp(-1.0 / (dec * SR))
	var dv := 1.0
	var y := 0.0
	var has_vib := vib > 0.0
	var vm := 1.0
	for i in n:
		if has_vib:
			vm = 1.0 + vib * minf(1.0, i * idn) * _t_sine[int(lph) & TM]
			lph += linc
		var x := tab[int(p1) & TM]
		p1 += i1 * vm
		if three:
			x += tab[int(p2) & TM] + tab[int(p3) & TM]
			p2 += i2 * vm
			p3 += i3 * vm
		var e: float
		if i < an:
			e = i * ian
		else:
			e = sus + (1.0 - sus) * dv
			dv *= dmul
		if i >= rs:
			e *= maxf(0.0, 1.0 - (i - rs) * irn)
		y += lpk * (x - y)
		out[i] = y * e * g
	return out


func _brass(f: float, dur: float, atk: float, rel: float, bright: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int((dur + rel) * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var base := f * TS / SR
	var i1 := base * 0.997
	var i2 := base
	var i3 := base * 1.003
	var p1 := rng.randf() * TS
	var p2 := rng.randf() * TS
	var p3 := rng.randf() * TS
	var an := maxi(1, int(atk * SR))
	var ian := 1.0 / an
	var rs := int(dur * SR)
	var irn := 1.0 / maxi(1, int(rel * SR))
	var y := 0.0
	var y2 := 0.0
	for i in n:
		var x := _t_saw[int(p1) & TM] + _t_saw[int(p2) & TM] + _t_saw[int(p3) & TM]
		p1 += i1
		p2 += i2
		p3 += i3
		var e := 1.0
		if i < an:
			e = i * ian
			e = e * e
		if i >= rs:
			e *= maxf(0.0, 1.0 - (i - rs) * irn)
		var kk := 0.04 + bright * e
		y += kk * (x - y)
		y2 += kk * (y - y2)
		out[i] = y2 * e * 0.33
	return out


func _breath(s: PackedFloat32Array, dur: float, amt: float, rng: RandomNumberGenerator) -> void:
	var n := s.size()
	var y := 0.0
	var an := 0.08 * SR
	for i in n:
		y += 0.3 * (rng.randf_range(-1.0, 1.0) - y)
		var env := absf(s[i]) * 0.6 + maxf(0.0, 1.0 - i / an) * 0.6
		s[i] += y * amt * env


## Karplus-Strong plucked string with fractional delay.
func _ks(f: float, length: float, decay: float, bright: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(length * SR)
	var y := PackedFloat32Array()
	y.resize(n)
	var D := SR / f - 0.5
	var P := maxi(2, int(D))
	var fr := D - P
	var gp := pow(0.001, D / (decay * SR))
	var lp := 0.0
	var mean := 0.0
	for i in mini(P + 2, n):
		lp += bright * (rng.randf_range(-1.0, 1.0) - lp)
		y[i] = lp
		mean += lp
	mean /= P + 2
	for i in mini(P + 2, n):
		y[i] -= mean
	var a := 0.5 * (1.0 - fr) * gp
	var b := 0.5 * gp
	var c := 0.5 * fr * gp
	for i in range(P + 2, n):
		y[i] = a * y[i - P] + b * y[i - P - 1] + c * y[i - P - 2]
	var fade := mini(n, int(0.12 * SR))
	for i in fade:
		y[n - 1 - i] *= float(i) / fade
	# soften the attack a touch
	for i in mini(n, 40):
		y[i] *= i / 40.0
	return y


## Sum of decaying sine partials: spec = [ratio, amp, decay_seconds, ...].
func _bell(f: float, length: float, spec: Array) -> PackedFloat32Array:
	var n := int(length * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var k := 0
	while k + 2 < spec.size():
		var fr: float = f * float(spec[k])
		if fr < SR * 0.45:
			var amp: float = spec[k + 1]
			var mul := exp(-1.0 / (float(spec[k + 2]) * SR))
			var inc := fr * TS / SR
			var ph := 0.0
			var e := amp
			for i in n:
				out[i] += _t_sine[int(ph) & TM] * e
				ph += inc
				e *= mul
		k += 3
	for i in mini(n, 30):
		out[i] *= i / 30.0
	var fade := mini(n, int(0.08 * SR))
	for i in fade:
		out[n - 1 - i] *= float(i) / fade
	return out


func _thump(s: PackedFloat32Array, amt: float, rng: RandomNumberGenerator) -> void:
	var y := 0.0
	var m := mini(s.size(), int(0.06 * SR))
	for i in m:
		y += 0.2 * (rng.randf_range(-1.0, 1.0) - y)
		s[i] += y * amt * (1.0 - float(i) / m)


func _noise_hit(length: float, decay: float, hp: float, lpk: float, rng: RandomNumberGenerator, atk: float = 0.001) -> PackedFloat32Array:
	var n := int(length * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var mul := exp(-1.0 / (decay * SR))
	var e := 1.0
	var y := 0.0
	var prev := 0.0
	var an := maxf(1.0, atk * SR)
	for i in n:
		var x := rng.randf_range(-1.0, 1.0)
		var h := x - hp * prev
		prev = x
		y += lpk * (h - y)
		out[i] = y * e * minf(1.0, i / an)
		e *= mul
	return out


func _drum(ch: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match ch:
		"k":  # soft kick
			var n := int(0.35 * SR)
			var out := PackedFloat32Array()
			out.resize(n)
			var ph := 0.0
			for i in n:
				var t := float(i) / SR
				var fq := 45.0 + 70.0 * exp(-t * 28.0)
				ph += fq * TS / SR
				out[i] = _t_sine[int(ph) & TM] * exp(-t * 9.0)
			return out
		"s":
			var s := _noise_hit(0.25, 0.07, 0.6, 0.55, rng)
			var ph2 := 0.0
			for i in int(0.1 * SR):
				ph2 += 185.0 * TS / SR
				s[i] += _t_sine[int(ph2) & TM] * 0.5 * exp(-float(i) / (0.03 * SR))
			return s
		"h":
			var hs := _noise_hit(0.12, 0.035, 0.95, 0.7, rng, 0.012)
			for i in hs.size():
				hs[i] *= 0.45
			return hs
		"t":
			var ts := _noise_hit(0.3, 0.09, 0.98, 0.9, rng, 0.003)
			for i in ts.size():  # jingle shimmer
				ts[i] *= 0.55 * (0.7 + 0.3 * _t_sine[int(i * 2400.0 * TS / SR) & TM])
			return ts
		"w":
			return _bell(980.0, 0.18, [1.0, 1.0, 0.04, 2.6, 0.4, 0.02])
		"a":  # crisp Spanish/Andean wooden castanet double-clack
			var c1 := _bell(1480.0, 0.10, [1.0, 1.15, 0.020, 1.56, 0.85, 0.015, 2.35, 0.45, 0.011])
			var c2 := _bell(1680.0, 0.08, [1.0, 0.90, 0.016, 1.62, 0.60, 0.012])
			var off := int(0.024 * SR)
			for i in mini(c2.size(), c1.size() - off):
				c1[off + i] += c2[i] * 0.80
			return c1
		"p":  # crisp flamenco palmas group handclap (punchy layered mid-high snap!)
			var ps := _noise_hit(0.14, 0.038, 0.55, 0.82, rng, 0.001)
			var p2 := _noise_hit(0.11, 0.032, 0.62, 0.85, rng, 0.001)
			var o1 := int(0.012 * SR)
			var o2 := int(0.023 * SR)
			for i in ps.size():
				var v := ps[i] * 1.45
				if i >= o1 and i - o1 < p2.size():
					v += p2[i - o1] * 1.05
				if i >= o2 and i - o2 < p2.size():
					v += p2[i - o2] * 0.85
				ps[i] = clampf(v, -1.0, 1.0)
			return ps
		"c":
			var cs := _noise_hit(2.2, 0.7, 0.97, 0.6, rng)
			for i in cs.size():
				cs[i] *= 0.5
			return cs
		"z":  # cymbal swell (lands on the beat it is written + 2 beats-ish)
			var n2 := int(1.4 * SR)
			var zs := _noise_hit(1.4, 100.0, 0.97, 0.5, rng)
			for i in n2:
				var t2 := float(i) / n2
				zs[i] *= 0.4 * t2 * t2 * t2
			return zs
		"x":
			var xs := _noise_hit(0.2, 0.05, 0.8, 0.6, rng)
			for i in xs.size():
				var q := i % int(0.011 * SR)
				if i < int(0.033 * SR):
					xs[i] *= 1.0 - float(q) / (0.011 * SR)
			return xs
		"b":  # comedic boing
			var n3 := int(0.55 * SR)
			var bs := PackedFloat32Array()
			bs.resize(n3)
			var ph3 := 0.0
			for i in n3:
				var t3 := float(i) / SR
				var fq3 := 220.0 + 260.0 * minf(1.0, t3 * 6.0) + 25.0 * sin(t3 * 70.0)
				ph3 += fq3 * TS / SR
				bs[i] = _t_flute[int(ph3) & TM] * exp(-t3 * 5.0) * minf(1.0, i / 60.0) * 0.7
			return bs
	return PackedFloat32Array([0.0])


# ================================================================== THE SONGS
# All melodies are original. Feel free to tweak notes, chords and volumes.

## 1. Title: sweeping and hopeful; introduces the main motif (D major).
func _song_title() -> Dictionary:
	var A := "A4:0.5 D5:0.5 F#5:1.5 E5:0.5 D5:0.5 B4:0.5 | D5:1 B4:0.5 A4:0.5 F#4:2 | G4:0.5 B4:0.5 D5:1.5 C#5:0.5 B4:0.5 G4:0.5 | A4:3 E5:1 | F#5:0.5 G5:0.5 A5:1.5 F#5:0.5 D5:0.5 E5:0.5 | F#5:1 D5:0.5 B4:0.5 D5:2 | B4:0.5 E5:0.5 G5:1 A5:0.5 G5:0.5 E5:0.5 C#5:0.5 | D5:4"
	var B := "D5:1.5 G5:0.5 B5:2 | A5:1 G5:0.5 F#5:0.5 E5:2 | C#5:1.5 F#5:0.5 A5:2 | B5:1 A5:0.5 F#5:0.5 D5:2 | D5:0.5 E5:0.5 G5:1 B5:1 D6:1 | C#6:1.5 B5:0.5 A5:2 | F#5:1 D6:1 B5:1 G5:1 | A5:3 G5:0.5 E5:0.5"
	return {
		"bpm": 84, "bpb": 4, "echo": 0.28,
		"chords": "D Gmaj7 | D Bm G A D Bm Em7:2 A7:2 D | G A F#m Bm G A Bm:2 G:2 Asus4:2 A:2 | Gmaj7 A7sus4:2 A7:2",
		"parts": [
			{"inst": "flute", "vol": 0.55, "notes": "-:8 " + A + " -:32 F#5:4 E5:2 -:2"},
			{"inst": "strings", "vol": 0.42, "pan": -0.4, "attack": 0.12, "notes": "-:40 " + B + " F#5:4 E5:4"},
			{"inst": "strings", "vol": 0.3, "pan": 0.4, "oct": -1, "attack": 0.12, "notes": "-:40 " + B + " -:8"},
			{"inst": "pad", "vol": 0.13, "seq": "c*", "low": 54},
			{"inst": "harp", "vol": 0.32, "pan": 0.5, "seq": "0:0.5 1 2 3 4 3 2 1", "low": 50},
			{"inst": "bass", "vol": 0.45, "seq": "0:2 2:1 3:1", "low": 38, "bars": [[2, 20]]},
			{"inst": "brass", "vol": 0.24, "pan": -0.3, "seq": "c:3 c:1", "low": 50, "bars": [[10, 18]]},
			{"inst": "timp", "vol": 0.5, "seq": "0:1 -:2.5 0:0.5", "low": 38, "bars": [[10, 18]]},
			{"inst": "glock", "vol": 0.18, "pan": 0.5, "notes": "-:40 " + B + " -:8", "oct": 1, "bars": [[14, 18]]},
			{"kit": "c...............", "step": 0.25, "vol": 0.3, "bars": [[10, 11], [14, 15]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.5, "bars": [[9, 10], [17, 18]]},
			{"kit": "k.......k.......", "step": 0.25, "vol": 0.35, "bars": [[10, 18]]},
		],
	}


## 2. Gullhaven: cozy folk waltz with harp and flute (G major, 3/4).
func _song_gullhaven() -> Dictionary:
	var A := "D5:1 B4:0.5 C5:0.5 D5:1 | G5:2 D5:1 | E5:1 C5:0.5 D5:0.5 E5:1 | D5:2 B4:1 | B4:1 G4:0.5 A4:0.5 B4:1 | C5:1.5 B4:0.5 A4:1 | F#4:1 A4:1 D5:1 | C5:2 A4:1"
	var A2 := "D5:1 B4:0.5 C5:0.5 D5:1 | G5:1.5 A5:0.5 B5:1 | C6:2 G5:1 | G5:1 Eb5:1 C5:1 | D5:2 B4:1 | G#4:1 B4:1 D5:1 | C5:1.5 B4:0.5 A4:1 | F#4:1 A4:0.5 B4:0.5 C5:1"
	var B := "B4:1 E5:1 G5:1 | F#5:2 D5:1 | E5:1 G5:1 C6:1 | B5:2 G5:1 | A5:1 G5:0.5 E5:0.5 C5:1 | D5:2 B4:1 | A4:1 C5:1 E5:1 | D5:1.5 C5:0.5 A4:1"
	var A3 := "D5:1 B4:0.5 C5:0.5 D5:1 | G5:2 D5:1 | E5:1 C5:0.5 D5:0.5 E5:1 | D5:2 B4:1 | B4:1 G4:0.5 A4:0.5 B4:1 | C5:1.5 B4:0.5 A4:1 | A4:1 C5:1 F#5:1 | G5:3"
	return {
		"bpm": 104, "bpb": 3, "echo": 0.22,
		"chords": "G G C G Em Am D D7 | G G C Cm G E7 Am D7 | Em Bm C G C G/B Am D7 | G G C G Em Am D G",
		"parts": [
			{"inst": "flute", "vol": 0.55, "notes": A + " " + A2 + " -:24 " + A3},
			{"inst": "accordion", "vol": 0.3, "pan": -0.4, "notes": "-:48 " + B + " -:24"},
			{"inst": "musicbox", "vol": 0.2, "pan": 0.4, "notes": "-:72 " + A3, "oct": 1},
			{"inst": "harp", "vol": 0.34, "pan": 0.45, "seq": "0:0.5 1 2 3 2 1", "low": 55},
			{"inst": "guitar", "vol": 0.22, "pan": -0.45, "seq": "-:1 c c", "low": 52},
			{"inst": "bass", "vol": 0.42, "seq": "0:1 -:1 2:1", "low": 36},
			{"inst": "pad", "vol": 0.09, "seq": "c*", "low": 55, "bars": [[16, 32]]},
			{"kit": "k.h.h.", "step": 0.5, "vol": 0.22, "bars": [[8, 32]]},
		],
	}


## 3. Sailing the Great Sea: the flagship. Jaunty 6/8 shanty meets orchestra (D major).
func _song_sailing() -> Dictionary:
	var A := "A4:1 D5:1 F#5:3 E5:1 | D5:2 B4:1 A4:3 | B4:1 D5:1 G5:3 F#5:1 | E5:2 C#5:1 A4:3 | F#5:2 F#5:1 A5:2 F#5:1 | G5:2 E5:1 B4:2 D5:1 | E5:2 G5:1 C#5:2 E5:1 | D5:5 -:1"
	var B := "D5:3 G5:2 A5:1 | F#5:3 D5:3 | E5:2 F#5:1 E5:2 C#5:1 | D5:3 B4:3 | B4:1 D5:1 G5:1 B5:3 | A5:2 F#5:1 D5:3 | G5:2 F#5:1 E5:2 D5:1 | C#5:3 E5:2 A4:1"
	var C := "F#4:1 B4:1 B4:1 B4:2 C#5:1 | D5:1 C#5:1 B4:1 A4:3 | B4:1 G4:1 B4:1 D5:2 E5:1 | F#5:3 D5:3 | F#4:1 B4:1 B4:1 B4:2 C#5:1 | D5:1 E5:1 F#5:1 C#5:3 | B4:2 D5:1 G5:2 F#5:1 | E5:1 F#5:1 G5:1 A5:3"
	var A2 := "A4:1 D5:1 F#5:3 E5:1 | D5:1 G5:1 B5:3 A5:1 | A5:2 G5:1 E5:2 C#5:1 | D5:3 F#5:3 | B5:3 C#6:3 | D6:5 -:1"
	return {
		"bpm": 200, "bpb": 6, "echo": 0.2,
		"chords": "D D | D D G A Bm G Em:3 A:3 D | G D A Bm G D Em A7 | Bm F#m G D Bm F#m G A | D G A Bm G:3 A:3 D",
		"parts": [
			{"inst": "flute", "vol": 0.55, "notes": "-:12 " + A + " -:96 " + A2},
			{"inst": "fiddle", "vol": 0.3, "pan": 0.4, "notes": "-:12 " + A + " -:48 " + C + " -:36"},
			{"inst": "brass", "vol": 0.42, "pan": -0.3, "notes": "-:60 " + B + " -:48 " + A2},
			{"inst": "strings", "vol": 0.36, "pan": 0.4, "attack": 0.08, "notes": "-:60 " + B + " -:48 " + A2, "oct": -1},
			{"inst": "accordion", "vol": 0.4, "pan": -0.4, "notes": "-:108 " + C + " -:36"},
			{"inst": "accordion", "vol": 0.16, "pan": -0.4, "seq": "-:1 c:1 c:1 -:1 c:1 c:1", "low": 57, "bars": [[2, 10], [18, 26]]},
			{"inst": "guitar", "vol": 0.24, "pan": 0.5, "seq": "c:1 -:1 c:1 c:1 -:1 c:1", "low": 52},
			{"inst": "strings", "vol": 0.11, "seq": "c*", "low": 55, "bars": [[10, 18], [26, 32]]},
			{"inst": "bass", "vol": 0.5, "seq": "0:2 0:1 2:2 3:1", "low": 38},
			{"inst": "timp", "vol": 0.55, "notes": "D3:1 D3:1 D3:1 A2:3 | D3:1 D3:1 D3:1 A2:1 A2:1 A2:1"},
			{"inst": "timp", "vol": 0.5, "seq": "0:3 -:2 0:1", "low": 38, "bars": [[10, 18], [26, 32]]},
			{"inst": "glock", "vol": 0.16, "pan": 0.5, "notes": "-:60 " + B + " -:84", "oct": 1, "bars": [[14, 18]]},
			{"kit": "k..k..", "step": 1.0, "vol": 0.4, "bars": [[2, 32]]},
			{"kit": "..t..t", "step": 1.0, "vol": 0.3, "bars": [[2, 32]]},
			{"kit": "hhhhhh", "step": 1.0, "vol": 0.18},
			{"kit": "c.....", "step": 1.0, "vol": 0.35, "bars": [[10, 11], [26, 27]]},
			{"kit": ".z....", "step": 1.0, "vol": 0.45, "bars": [[9, 10], [25, 26]]},
		],
	}


## 4. Windmere: bustling hub-town polka with accordion and bouncy bass (F major).
func _song_windmere() -> Dictionary:
	var A1 := "C5:0.5 A4:0.5 C5:0.5 F5:0.5 E5:0.5 F5:0.5 A5:1 | G5:0.5 E5:0.5 C5:0.5 E5:0.5 G5:1 Bb5:1 | A5:0.5 G5:0.5 F5:0.5 C5:0.5 A4:1 C5:1 | D5:0.5 F5:0.5 Bb5:1 A5:0.5 G5:0.5 F5:1"
	var A := A1 + " | C5:0.5 A4:0.5 C5:0.5 F5:0.5 A5:1 C6:1 | D6:0.5 C6:0.5 A5:0.5 F5:0.5 D5:2 | B4:0.5 D5:0.5 G5:0.5 F5:0.5 D5:1 B4:1 | C5:1 E5:1 G5:1 -:1"
	var A2 := A1 + " | Bb4:0.5 D5:0.5 G5:0.5 Bb5:0.5 A5:1 G5:1 | E5:0.5 G5:0.5 C6:0.5 Bb5:0.5 G5:1 E5:1 | F5:0.5 F5:0.5 -:0.5 C5:0.5 F5:1 -:1 | -:2 C5:0.5 D5:0.5 E5:0.5 -:0.5"
	var B := "F5:1.5 D5:0.5 Bb4:1 D5:1 | C5:1.5 A4:0.5 F4:1 A4:1 | G4:0.5 A4:0.5 Bb4:0.5 C5:0.5 E5:1 G5:1 | A5:3 -:1 | Bb5:1.5 A5:0.5 G5:1 F5:1 | E5:1 C#5:1 A4:1 G5:1 | F5:1 D5:1 B4:1 D5:1 | C5:0.5 D5:0.5 E5:0.5 G5:0.5 Bb5:1 -:1"
	return {
		"bpm": 138, "bpb": 4, "echo": 0.16,
		"chords": "F C7 F Bb F Dm G7 C7 | F C7 F Bb Gm C7 F F | Bb F C7 F Bb A7 Dm:2 G7:2 C7 | F C7 F Bb Gm C7 F F",
		"parts": [
			{"inst": "accordion", "vol": 0.48, "pan": -0.3, "notes": A + " " + A2 + " -:32 " + A2},
			{"inst": "flute", "vol": 0.5, "notes": "-:64 " + B + " -:32"},
			{"inst": "xylo", "vol": 0.32, "pan": 0.5, "notes": "-:96 " + A2, "oct": 1},
			{"inst": "pizz", "vol": 0.4, "pan": 0.5, "seq": "-:1 c:1 -:1 c:1", "low": 53},
			{"inst": "accordion", "vol": 0.14, "pan": -0.5, "seq": "-:0.5 c:0.5", "low": 57, "bars": [[16, 24]]},
			{"inst": "tuba", "vol": 0.55, "seq": "0:0.9 -:0.1 -:1 2:0.9 -:0.1 -:1", "low": 31},
			{"inst": "strings", "vol": 0.09, "seq": "c*", "low": 55, "bars": [[16, 24]]},
			{"kit": "k...k...", "step": 0.5, "vol": 0.35},
			{"kit": "..t...t.", "step": 0.5, "vol": 0.3},
			{"kit": "hhhhhhhh", "step": 0.5, "vol": 0.16},
			{"kit": "w..w..w.....w.w.", "step": 0.25, "vol": 0.22, "bars": [[8, 16], [24, 32]]},
		],
	}


## 5. Little islands: light and curious, pizzicato and glockenspiel (C lydian).
func _song_islands() -> Dictionary:
	var A1 := "E5:0.5 G5:0.5 -:0.5 C6:0.5 B5:1 G5:1 | F#5:0.5 A5:0.5 -:0.5 D6:0.5 C6:1 A5:1 | G5:0.5 E5:0.5 C5:0.5 E5:0.5 G5:1 -:1 | A5:0.5 F#5:0.5 D5:0.5 F#5:0.5 A5:1 -:1"
	var A := A1 + " | C6:1 B5:0.5 A5:0.5 E5:2 | D6:1 C6:0.5 B5:0.5 F#5:2 | G5:0.5 F#5:0.5 E5:0.5 B4:0.5 E5:1 G5:1 | F#5:2 -:2"
	var B := "E5:1.5 A5:0.5 C6:2 | B5:1.5 G5:0.5 E5:2 | F5:1 A5:1 C6:1 A5:1 | G5:3 -:1 | F5:1 D5:0.5 F5:0.5 A5:2 | G5:1 E5:0.5 G5:0.5 B5:2 | C6:1 B5:0.5 A5:0.5 F5:1 A5:1 | G5:2 D5:1 -:1"
	var A2 := A1 + " | A5:1 G5:0.5 F5:0.5 C5:2 | B5:1 A5:0.5 G5:0.5 D5:2 | E5:0.5 G5:0.5 C6:1 -:2 | -:4"
	return {
		"bpm": 112, "bpb": 4, "echo": 0.3,
		"chords": "C D/C C D/C Am Bm Em D | Am Em F C Dm Em F G | C D/C C D/C F G C G",
		"parts": [
			{"inst": "glock", "vol": 0.4, "pan": 0.3, "notes": A + " -:32 " + A2},
			{"inst": "flute", "vol": 0.5, "notes": "-:32 " + B + " -:32"},
			{"inst": "pizz", "vol": 0.36, "pan": -0.4, "notes": A + " -:32 " + A2, "oct": -1, "bars": [[16, 24]]},
			{"inst": "pizz", "vol": 0.42, "pan": -0.45, "seq": "0:0.5 2 1 2", "low": 48},
			{"inst": "harp", "vol": 0.2, "pan": 0.45, "seq": "-:1 3:0.5 4:0.5 -:2", "low": 55, "bars": [[8, 24]]},
			{"inst": "bass", "vol": 0.42, "seq": "0:1 -:1 3:0.5 0:0.5 -:1", "low": 36},
			{"inst": "strings", "vol": 0.1, "seq": "c*", "low": 55, "attack": 0.5, "bars": [[8, 16]]},
			{"kit": "h.h.h.h.", "step": 0.5, "vol": 0.16, "bars": [[8, 24]]},
			{"kit": "...w.......w.w..", "step": 0.25, "vol": 0.2},
			{"kit": "k.......k.......", "step": 0.25, "vol": 0.22, "bars": [[8, 24]]},
		],
	}


## 6. Night sea: calm and dreamy; music box over slow pads (Eb major).
func _song_night() -> Dictionary:
	var M := "G5:1 Bb5:1 D6:2 | Eb6:1.5 D6:0.5 Bb5:2 | C6:1 Eb6:1 G5:2 | F5:3 -:1 | G5:1 Bb5:1 D6:1 F6:1 | F6:1.5 D6:0.5 Bb5:2 | C6:1 Bb5:1 G5:1 Eb5:1 | Eb5:2 D5:2 | Eb6:2 C6:2 | D6:2 Bb5:2 | Ab5:1 C6:1 Eb6:2 | D6:3 -:1 | Eb6:1 D6:1 C6:1 G5:1 | G5:2 Eb5:2 | Ab5:1 G5:1 F5:1 D5:1 | Eb5:4"
	return {
		"bpm": 66, "bpb": 4, "echo": 0.38, "gain": 0.85,
		"chords": "Ebmaj7 Cm7 Abmaj7 Bb Ebmaj7 Gm7 Abmaj7 Bbsus4:2 Bb:2 | Abmaj7 Gm7 Fm7 Bb Cm7 Abmaj7 Fm7:2 Bb:2 Eb",
		"parts": [
			{"inst": "musicbox", "vol": 0.5, "pan": 0.2, "notes": M},
			{"inst": "flute", "vol": 0.25, "pan": -0.4, "attack": 0.3, "notes": "-:32 " + M, "oct": -1, "bars": [[8, 16]]},
			{"inst": "pad", "vol": 0.16, "seq": "c*", "low": 51},
			{"inst": "harp", "vol": 0.2, "pan": -0.45, "seq": "0:1 1 2 3", "low": 46},
			{"inst": "bass", "vol": 0.32, "seq": "0:4", "low": 34, "rel": 0.6},
			{"inst": "eerie", "vol": 0.08, "pan": 0.5, "seq": "3:4", "low": 63, "bars": [[8, 16]]},
		],
	}


## 7. Gloam Keep: mysterious and tense; pulsing low strings and an eerie lead (D minor).
func _song_keep() -> Dictionary:
	var M := "D5:2 F5:1 E5:1 | Eb5:2 G5:1 Bb4:1 | A4:3 -:1 | Bb4:1 G4:1 Eb5:2 | D5:1.5 Bb4:0.5 G4:2 | C#5:2 E5:1 G5:1 | F5:2 D5:1 A4:1 | C#5:3 -:1 | -:2 Bb5:1 A5:1 | F5:3 -:1 | D6:1 C6:1 Bb5:1 G5:1 | A5:2 C#5:2 | D5:1 F5:1 Bb5:2 | G5:2 Bb4:2 | D5:2 C#5:2 | -:4"
	return {
		"bpm": 76, "bpb": 4, "echo": 0.34, "gain": 0.9,
		"chords": "Dm Eb Dm Eb Gm A Bbmaj7 A | Gm Dm Gm A Bb Edim Asus4:2 A:2 A",
		"parts": [
			{"inst": "eerie", "vol": 0.45, "pan": 0.2, "notes": M},
			{"inst": "lowstr", "vol": 0.4, "pan": -0.3, "seq": "0:0.5 0 0 1 0 0 2 1", "low": 38},
			{"inst": "strings", "vol": 0.12, "seq": "c*", "low": 50, "attack": 1.0},
			{"inst": "musicbox", "vol": 0.18, "pan": 0.55, "seq": "-:1 3:0.5 -:1.5 4:0.5 -:0.5", "low": 74},
			{"inst": "timp", "vol": 0.35, "seq": "0:0.5 0:0.5 -:3", "low": 33},
			{"inst": "bass", "vol": 0.28, "seq": "0:4", "low": 26, "attack": 0.4, "rel": 0.4},
			{"inst": "fiddle", "vol": 0.18, "pan": -0.5, "notes": "-:32 " + M.substr(M.find("-:2 Bb5")), "oct": -1, "bars": [[8, 16]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.4, "bars": [[7, 8], [15, 16]]},
		],
	}


## 7b. Thornwood Keep: an overgrown, ancient wood. E Dorian (the bright C# keeps it
## curious rather than gloomy): plucked harp lead, low bassoon and flute, glassy
## chimes and a soft heartbeat drum.
func _song_thornwood() -> Dictionary:
	var A := "E5:1.5 F#5:0.5 G5:1 B5:1 | C#6:2 B5:1 A5:1 | G5:1 F#5:0.5 E5:0.5 D5:1 E5:1 | F#5:3 -:1 | G5:1 A5:1 B5:1.5 D6:0.5 | C#6:1 B5:1 A5:1 E5:1 | G5:1.5 F#5:0.5 E5:1 D5:1 | E5:3 -:1"
	var B := "E5:1 G5:1 C6:2 | A5:1 F#5:1 D5:2 | F#5:1 B5:1 D6:1.5 C#6:0.5 | B5:3 -:1 | C6:1 B5:1 G5:1 E5:1 | C#6:1.5 B5:0.5 A5:2 | B5:2 D#5:2 | E5:3 -:1"
	return {
		"bpm": 84, "bpb": 4, "echo": 0.36, "gain": 0.9,
		"chords": "Em A Em D G A Em Em | C D Bm Em C A Bsus4:2 B:2 Em",
		"parts": [
			{"inst": "harp", "vol": 0.5, "pan": 0.15, "notes": A + " | " + B},
			{"inst": "flute", "vol": 0.2, "pan": -0.35, "attack": 0.18, "oct": -1, "notes": "-:32 " + B},
			{"inst": "pizz", "vol": 0.2, "pan": -0.45, "seq": "0:0.5 2 4 2 1 3 2 4", "low": 52},
			{"inst": "bassoon", "vol": 0.3, "pan": 0.3, "seq": "0:1.5 2:0.5 1:1 2:1", "low": 40},
			{"inst": "pad", "vol": 0.12, "seq": "c*", "low": 55, "attack": 0.9},
			{"inst": "bass", "vol": 0.26, "seq": "0:4", "low": 28, "attack": 0.2, "rel": 0.5},
			{"inst": "glock", "vol": 0.11, "pan": 0.55, "seq": "-:2.5 4:0.5 -:0.5 5:0.5", "low": 76, "bars": [[2, 8], [10, 16]]},
			{"inst": "eerie", "vol": 0.07, "pan": -0.6, "seq": "-:2 3:2", "low": 64, "bars": [[8, 16]]},
			{"kit": "K..k............", "step": 0.25, "vol": 0.38},
			{"kit": "..h...h...h...h.", "step": 0.25, "vol": 0.08, "bars": [[8, 16]]},
			{"kit": "....w.......w...", "step": 0.25, "vol": 0.08, "bars": [[4, 8], [12, 16]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.35, "bars": [[7, 8], [15, 16]]},
		],
	}


## 8. Boss: the giant fluffy storm chick. Bombastic but goofy, with timpani, brass, tuba and xylophone (G minor).
func _song_boss() -> Dictionary:
	var A1 := "G4:0.5 G4:0.5 Bb4:0.5 D5:1 G5:1.5 | F#5:0.5 G5:0.5 A5:0.5 Bb5:1.5 A5:0.5 G5:0.5 | G5:1 Eb5:0.5 Bb4:0.5 Eb5:1 G5:1 | F#5:1.5 D5:0.5 A4:1 D5:1 | G4:0.5 G4:0.5 Bb4:0.5 D5:1 G5:1.5 | Bb5:0.5 A5:0.5 G5:0.5 F#5:0.5 G5:1 D5:1 | Eb5:1 C5:1 D5:1 F#5:1"
	var A := A1 + " | G5:2 -:2"
	var A2 := A1 + " | D5:1 F#5:1 A5:1 D6:1"
	var B := "Bb4:2 Eb5:1 G5:1 | A5:2 F5:1 C5:1 | D5:1 F5:1 Bb5:2 | A5:1 G5:1 D5:2 | Eb5:1 G5:1 C6:2 | Bb5:1 A5:1 F#5:2 | G5:1 Bb5:1 Eb6:2 | D6:2 C6:1 A5:1"
	var C := "G5:0.25 A5:0.25 Bb5:0.5 -:0.5 D5:0.5 G5:0.5 -:1.5 | F#5:0.25 G5:0.25 A5:0.5 -:0.5 D5:0.5 F#5:0.5 -:1.5 | Bb5:0.5 A5:0.5 G5:0.5 D5:0.5 Bb4:0.5 D5:0.5 G5:1 | A5:0.5 G5:0.5 F#5:0.5 D5:0.5 A4:0.5 C5:0.5 D5:1 | Eb5:0.5 G5:0.5 C6:0.5 -:0.5 G5:0.5 Eb5:0.5 -:1 | D5:0.5 G5:0.5 Bb5:0.5 -:0.5 G5:0.5 D5:0.5 -:1 | C6:0.5 Ab5:0.5 Eb5:0.5 C5:0.5 Eb5:0.5 Ab5:0.5 C6:1 | D6:0.25 C6:0.25 A5:0.25 F#5:0.25 D5:0.25 C5:0.25 A4:0.25 F#4:0.25 D4:2"
	return {
		"bpm": 160, "bpb": 4, "echo": 0.14,
		"chords": "Gm Gm Eb D Gm Gm Cm:2 D:2 Gm | Eb F Bb Gm Cm D Eb D7 | Gm D Gm D Cm Gm Ab D | Gm Gm Eb D Gm Gm Cm:2 D:2 D",
		"parts": [
			{"inst": "brass", "vol": 0.5, "pan": -0.25, "notes": A + " -:32 -:32 " + A2},
			{"inst": "strings", "vol": 0.4, "pan": 0.35, "attack": 0.06, "notes": "-:32 " + B + " -:64"},
			{"inst": "brass", "vol": 0.3, "pan": -0.35, "notes": "-:32 " + B + " -:64", "oct": -1},
			{"inst": "xylo", "vol": 0.5, "pan": 0.45, "notes": "-:64 " + C + " " + A2, "oct": 0},
			{"inst": "bassoon", "vol": 0.3, "pan": -0.4, "seq": "0:0.5 -:0.5 2:0.5 -:0.5 1:0.5 -:0.5 2:0.5 -:0.5", "low": 43, "bars": [[16, 24]]},
			{"inst": "tuba", "vol": 0.55, "seq": "0:0.8 -:0.2 2:0.8 -:0.2", "low": 31},
			{"inst": "lowstr", "vol": 0.22, "pan": 0.4, "seq": "c:0.5", "low": 50, "bars": [[0, 16], [24, 32]]},
			{"inst": "brass", "vol": 0.22, "pan": 0.3, "seq": "-:0.5 c:0.5 -:1 -:0.5 c:0.5 -:1", "low": 55, "bars": [[0, 8], [24, 32]]},
			{"inst": "timp", "vol": 0.6, "seq": "0:1 -:1 0:0.5 0:0.5 -:1", "low": 38, "bars": [[0, 16], [24, 32]]},
			{"kit": "K...k...K...k...", "step": 0.25, "vol": 0.4, "bars": [[0, 16], [24, 32]]},
			{"kit": "....s.......s.ss", "step": 0.25, "vol": 0.3, "bars": [[0, 16], [24, 32]]},
			{"kit": "hhhhhhhhhhhhhhhh", "step": 0.25, "vol": 0.12},
			{"kit": "w.w.w.w.", "step": 0.5, "vol": 0.18, "bars": [[16, 24]]},
			{"kit": "........b.......", "step": 0.25, "vol": 0.3, "bars": [[17, 18], [19, 20], [23, 24]]},
			{"kit": "c...............", "step": 0.25, "vol": 0.35, "bars": [[0, 1], [8, 9], [24, 25]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.45, "bars": [[7, 8], [23, 24]]},
		],
	}


## Stinger: item get. A bright rising flourish into a held chord.
func _song_item_get() -> Dictionary:
	var M := "G4:0.25 C5 E5 G5 | A5:0.5 B5:0.5 C6:3"
	return {
		"bpm": 120, "bpb": 5, "loop": false, "echo": 0.25,
		"chords": "C:1 G/B:1 C:3",
		"parts": [
			{"inst": "brass", "vol": 0.45, "notes": M},
			{"inst": "glock", "vol": 0.4, "pan": 0.4, "notes": M},
			{"inst": "brass", "vol": 0.3, "pan": -0.3, "notes": "-:2 C4+E4+G4:3"},
			{"inst": "strings", "vol": 0.25, "pan": 0.3, "notes": "-:2 E4+G4+C5:3", "attack": 0.05},
			{"inst": "harp", "vol": 0.3, "pan": -0.4, "notes": "C4:0.125 E4 G4 C5 E5 G5 C6 E6 -:4"},
			{"inst": "timp", "vol": 0.5, "notes": "-:2 C3:3"},
			{"kit": "....c", "step": 0.5, "vol": 0.3},
		],
	}


## Stinger: victory. A short triumphant march phrase.
func _song_victory() -> Dictionary:
	var M := "D5:0.5 D5:0.5 D5:0.5 F#5:1 E5:0.5 G5:0.5 B5:0.5 | A5:1 F#5:0.5 G5:0.5 E5:1 C#5:1 | D5:4"
	return {
		"bpm": 132, "bpb": 4, "loop": false, "echo": 0.25,
		"chords": "D:2 G:2 D:2 A7:2 D:4",
		"parts": [
			{"inst": "brass", "vol": 0.5, "notes": M},
			{"inst": "strings", "vol": 0.35, "pan": 0.4, "notes": M, "oct": -1, "attack": 0.04},
			{"inst": "glock", "vol": 0.25, "pan": 0.4, "notes": M},
			{"inst": "brass", "vol": 0.2, "pan": -0.4, "seq": "c:1 c:1", "low": 50},
			{"inst": "timp", "vol": 0.55, "seq": "0:1 0:0.5 0:0.5", "low": 38},
			{"inst": "harp", "vol": 0.3, "pan": -0.4, "notes": "-:8 D4:0.125 F#4 A4 D5 F#5 A5 D6 -:3"},
			{"kit": "c.......c.......c...", "step": 0.5, "vol": 0.3},
			{"kit": "s.ss....s.ss....", "step": 0.25, "vol": 0.25},
		],
	}


## Stinger: danger / enemy alert. A dissonant brass stab over a low rumble.
func _song_danger() -> Dictionary:
	return {
		"bpm": 120, "bpb": 4, "loop": false, "echo": 0.2,
		"chords": "Cm:4",
		"parts": [
			{"inst": "brass", "vol": 0.5, "notes": "C4+F#4+B4:0.5! -:0.25 C4+F#4+B4:1.25! -:2", "attack": 0.02},
			{"inst": "lowstr", "vol": 0.45, "notes": "C3+Db3:0.125 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 C3+Db3 -:2"},
			{"inst": "eerie", "vol": 0.3, "notes": "-:0.5 F#5:1.5 F5:2"},
			{"inst": "timp", "vol": 0.6, "notes": "C3:0.75 C3:0.25 C3:3"},
			{"kit": "x...............", "step": 0.25, "vol": 0.3},
		],
	}


# ================================================================== MORE SONGS (audio pass)

## 9. Monkeyshine Isle: bouncy tropical marimba romp with boings (A major).
func _song_monkey() -> Dictionary:
	var A := "E5:0.5 C#5:0.5 E5:0.5 A5:1 F#5:0.5 E5:1 | F#5:0.5 A5:0.5 F#5:0.5 D5:1 E5:0.5 F#5:1 | G#5:0.5 E5:0.5 B4:0.5 E5:0.5 G#5:1 B5:1 | A5:1.5 -:0.5 E5:0.5 C#5:0.5 A4:1 | C#5:0.5 F#5:0.5 A5:0.5 C#6:1 B5:0.5 A5:1 | F#5:0.5 D5:0.5 F#5:0.5 A5:1 G#5:0.5 F#5:1 | E5:0.5 G#5:0.5 B5:0.5 D6:1 C#6:0.5 B5:1 | A5:2 -:2"
	var B := "F#5:1.5 E5:0.5 D5:2 | E5:1.5 F#5:0.5 G#5:2 | G#5:1 F#5:1 E5:1 C#5:1 | F#5:3 -:1 | D5:1 F#5:1 B5:1.5 A5:0.5 | G#5:1 E5:1 B4:1 D5:1 | C#5:1 E5:1 B4:1 G#4:1 | A4:2 E5:1 -:1"
	return {
		"bpm": 120, "bpb": 4, "echo": 0.18,
		"chords": "A D E A | F#m D E7 A | D E C#m F#m | Bm E7 A:2 E7:2 A",
		"parts": [
			{"inst": "xylo", "vol": 0.5, "pan": 0.3, "notes": A + " " + A},
			{"inst": "accordion", "vol": 0.3, "pan": -0.4, "notes": "-:32 " + B},
			{"inst": "flute", "vol": 0.3, "notes": "-:32 " + B, "oct": 1, "bars": [[12, 16]]},
			{"inst": "xylo", "vol": 0.22, "pan": -0.5, "seq": "-:0.5 2:0.5 1:0.5 2:0.5", "low": 57},
			{"inst": "pizz", "vol": 0.3, "pan": 0.5, "seq": "0:0.5 2 1 2", "low": 52},
			{"inst": "bass", "vol": 0.45, "seq": "0:1 -:0.5 0:0.5 2:1 -:1", "low": 33},
			{"kit": "k..wk.w.", "step": 0.5, "vol": 0.3},
			{"kit": "..t...t.", "step": 0.5, "vol": 0.22},
			{"kit": "hhhhhhhh", "step": 0.5, "vol": 0.12},
			{"kit": "............b...", "step": 0.25, "vol": 0.25, "bars": [[3, 4], [7, 8], [11, 12], [15, 16]]},
		],
	}


## 10. Spike Sands: sunny beach-party volleyball strut (D major).
func _song_volley() -> Dictionary:
	var A := "F#5:1 A5:0.5 F#5:0.5 E5:1 D5:1 | C#5:1 E5:0.5 C#5:0.5 A4:2 | B4:0.5 D5:0.5 F#5:1 B5:1 A5:1 | G5:1.5 F#5:0.5 E5:1 D5:1 | F#5:1 A5:0.5 F#5:0.5 D6:1 A5:1 | C#6:1 B5:0.5 A5:0.5 E5:2 | D5:0.5 E5:0.5 G5:1 B5:1 G5:1 | A5:3 -:1"
	var B := "G5:1.5 F#5:0.5 E5:1 B4:1 | D5:1.5 E5:0.5 G5:2 | F#5:1 A5:1 D6:1 A5:1 | C#6:2 A5:2 | B5:1 G5:1 E5:1 B4:1 | D5:1 G5:1 B5:2 | A5:1 E5:1 C#5:1 G5:1 | F#5:2 D5:1 -:1"
	return {
		"bpm": 132, "bpb": 4, "echo": 0.16,
		"chords": "D A Bm G | D A G A | Em G D A | Em G A:2 A7:2 D",
		"parts": [
			{"inst": "glock", "vol": 0.3, "pan": 0.4, "notes": A + " -:32"},
			{"inst": "flute", "vol": 0.45, "notes": A + " " + B},
			{"inst": "brass", "vol": 0.3, "pan": -0.3, "notes": "-:32 " + B},
			{"inst": "guitar", "vol": 0.3, "pan": -0.45, "seq": "c:0.5 -:0.5 c:0.5 c:0.5 -:0.5 c:0.5 c:1", "low": 52},
			{"inst": "bass", "vol": 0.5, "seq": "0:1.5 2:0.5 0:1 3:1", "low": 38},
			{"inst": "strings", "vol": 0.08, "seq": "c*", "low": 57, "bars": [[8, 16]]},
			{"kit": "k..k..k.k...k...", "step": 0.25, "vol": 0.36},
			{"kit": "....x.......x...", "step": 0.25, "vol": 0.3},
			{"kit": "t.t.t.t.", "step": 0.5, "vol": 0.18},
			{"kit": "c...............", "step": 0.25, "vol": 0.3, "bars": [[0, 1], [8, 9]]},
		],
	}


## 11. Hoofbeat Isle: a jaunty clip-clop trot with fiddle and guitar (G major).
func _song_horse() -> Dictionary:
	var A := "D5:0.5 B4:0.5 D5:0.5 G5:0.5 B5:1 G5:1 | E5:0.5 G5:0.5 C6:1 B5:0.5 A5:0.5 G5:1 | B4:0.5 D5:0.5 G5:1 F#5:0.5 G5:0.5 B5:1 | A5:1.5 G5:0.5 F#5:1 D5:1 | D5:0.5 B4:0.5 D5:0.5 G5:0.5 B5:1 D6:1 | C6:0.5 B5:0.5 A5:0.5 G5:0.5 E5:1 G5:1 | F#5:1 A5:0.5 G5:0.5 F#5:1 E5:0.5 F#5:0.5 | G5:2 -:2"
	var B := "B4:1.5 E5:0.5 G5:2 | E5:1.5 G5:0.5 C6:2 | B5:1 A5:0.5 G5:0.5 D5:2 | F#5:1 A5:1 D6:2 | E5:1 G5:1 C6:1 E6:1 | D6:1.5 C6:0.5 A5:2 | B5:1 G5:1 A5:1 F#5:1 | G5:3 -:1"
	return {
		"bpm": 112, "bpb": 4, "echo": 0.18,
		"chords": "G C G D | G C D G | Em C G D | C D G:2 D7:2 G",
		"parts": [
			{"inst": "fiddle", "vol": 0.45, "pan": 0.2, "notes": A + " -:32"},
			{"inst": "accordion", "vol": 0.32, "pan": -0.3, "notes": "-:32 " + B},
			{"inst": "flute", "vol": 0.22, "pan": 0.4, "notes": "-:32 " + B, "oct": 1, "bars": [[12, 16]]},
			{"inst": "guitar", "vol": 0.3, "pan": -0.45, "seq": "0:1 c:1 1:1 c:1", "low": 47},
			{"inst": "bass", "vol": 0.48, "seq": "0:1 -:1 2:1 -:1", "low": 31},
			{"inst": "pizz", "vol": 0.2, "pan": 0.5, "seq": "-:0.5 2:0.5", "low": 59, "bars": [[8, 16]]},
			{"kit": "W.w.W.w.", "step": 0.5, "vol": 0.26},
			{"kit": "k...k...", "step": 0.5, "vol": 0.26},
			{"kit": "....s.......s...", "step": 0.25, "vol": 0.14, "bars": [[8, 16]]},
		],
	}


## 12. Night on the islands: the Gullhaven waltz reharmonised as a soft lullaby
## (music box, harp, hushed flute). Played on land after dark.
func _song_night_island() -> Dictionary:
	var A := "D5:1 B4:0.5 C5:0.5 D5:1 | G5:2 D5:1 | E5:1 C5:0.5 D5:0.5 E5:1 | D5:2 B4:1 | B4:1 G4:0.5 A4:0.5 B4:1 | C5:1.5 B4:0.5 A4:1 | F#4:1 A4:1 D5:1 | C5:2 A4:1"
	var A3 := "D5:1 B4:0.5 C5:0.5 D5:1 | G5:2 D5:1 | E5:1 C5:0.5 D5:0.5 E5:1 | D5:2 B4:1 | B4:1 G4:0.5 A4:0.5 B4:1 | C5:1.5 B4:0.5 A4:1 | A4:1 C5:1 F#5:1 | G5:3"
	return {
		"bpm": 76, "bpb": 3, "echo": 0.36, "gain": 0.82,
		"chords": "Gmaj7 Em7 Cmaj7 G Em7 Am7 D7sus4 D7 | Gmaj7 Bm7 Cmaj7 Cm6 G/B E7 Am7 D7 G",
		"parts": [
			{"inst": "musicbox", "vol": 0.45, "pan": 0.2, "notes": A + " " + A3 + " -:3", "oct": 1},
			{"inst": "flute", "vol": 0.2, "pan": -0.35, "attack": 0.25, "notes": "-:24 " + A3 + " -:3", "bars": [[8, 17]]},
			{"inst": "harp", "vol": 0.26, "pan": -0.4, "seq": "0:1 1 2", "low": 50},
			{"inst": "pad", "vol": 0.14, "seq": "c*", "low": 52},
			{"inst": "bass", "vol": 0.26, "seq": "0:3", "low": 31, "rel": 0.5},
			{"inst": "glock", "vol": 0.06, "pan": 0.55, "seq": "-:2 4:1", "low": 74, "bars": [[4, 8], [12, 16]]},
		],
	}


## 13. Galecrag Keep: airy, gusting 6/8 with swirling harp and a lonely flute (D dorian).
func _song_galecrag() -> Dictionary:
	var A := "D5:2 E5:1 F5:2 A5:1 | G5:2 F5:1 E5:3 | F5:2 E5:1 D5:2 A4:1 | C5:3 E5:3 | D5:2 E5:1 F5:2 G5:1 | A5:2 C6:1 Bb5:3 | A5:2 G5:1 F5:2 E5:1 | D5:6"
	var B := "A5:3 G5:2 F5:1 | E5:3 G5:3 | F5:2 G5:1 A5:2 D6:1 | C6:3 A5:3 | Bb5:2 A5:1 G5:3 | A5:2 C#6:1 E6:3 | D6:2 C6:1 A5:2 G5:1 | F5:3 D5:3"
	return {
		"bpm": 150, "bpb": 6, "echo": 0.34, "gain": 0.9,
		"chords": "Dm C Dm Am | Bb C Dm Dm | F C Bb Am | Gm A Dm:3 C:3 Dm",
		"parts": [
			{"inst": "flute", "vol": 0.48, "pan": 0.15, "notes": A + " -:48"},
			{"inst": "strings", "vol": 0.34, "pan": -0.3, "attack": 0.15, "notes": "-:48 " + B},
			{"inst": "harp", "vol": 0.34, "pan": 0.45, "seq": "0:0.5 1 2 3 2 1", "low": 50},
			{"inst": "lowstr", "vol": 0.28, "pan": -0.4, "seq": "0:1 0 0 2 1 0", "low": 38},
			{"inst": "eerie", "vol": 0.1, "pan": 0.5, "seq": "3:6", "low": 62},
			{"inst": "pad", "vol": 0.1, "seq": "c*", "low": 55},
			{"inst": "timp", "vol": 0.4, "seq": "0:3 -:3", "low": 38, "bars": [[8, 16]]},
			{"kit": "h.hh.h", "step": 1.0, "vol": 0.1},
			{"kit": "....z.", "step": 1.0, "vol": 0.35, "bars": [[3, 4], [7, 8], [11, 12], [15, 16]]},
		],
	}


## 14. Embermaw Keep: smouldering, heavy and hot; low brass and a stalking ostinato (C phrygian).
func _song_embermaw() -> Dictionary:
	var A := "C5:1.5 Db5:0.5 C5:1 G4:1 | Ab4:1.5 Bb4:0.5 Db5:2 | C5:1 Eb5:1 G5:1 F5:0.5 Eb5:0.5 | Db5:3 -:1 | Eb5:1.5 C5:0.5 Ab4:2 | F5:1.5 D5:0.5 Bb4:2 | G5:1 F5:0.5 Eb5:0.5 D5:1 C5:1 | C5:3 -:1"
	var B := "F5:2 Ab5:1 G5:1 | F5:1 Db5:1 Ab4:2 | Eb5:1 Ab5:1 C6:2 | B5:3 -:1 | Ab5:1 G5:1 F5:1 C5:1 | Db5:2 F5:1 Ab5:1 | G5:1 D5:1 F5:1 B4:1 | C5:4"
	return {
		"bpm": 96, "bpb": 4, "echo": 0.28, "gain": 0.92,
		"chords": "Cm Db Cm Db | Ab Bb Cm Cm | Fm Db Ab G | Fm Db G:2 G7:2 Cm",
		"parts": [
			{"inst": "brass", "vol": 0.42, "pan": -0.2, "notes": A + " -:32", "oct": -1},
			{"inst": "bassoon", "vol": 0.32, "pan": 0.3, "notes": "-:32 " + B, "oct": -1},
			{"inst": "strings", "vol": 0.32, "pan": 0.35, "attack": 0.1, "notes": "-:32 " + B},
			{"inst": "lowstr", "vol": 0.36, "pan": -0.35, "seq": "0:0.5 0 1 0 0 2 0 1", "low": 36},
			{"inst": "tuba", "vol": 0.4, "seq": "0:2 0:2", "low": 24},
			{"inst": "timp", "vol": 0.5, "seq": "0:1 -:0.5 0:0.5 -:2", "low": 36},
			{"inst": "eerie", "vol": 0.08, "pan": 0.5, "seq": "2:4", "low": 67},
			{"kit": "K.......k.k.....", "step": 0.25, "vol": 0.34},
			{"kit": "............s...", "step": 0.25, "vol": 0.18, "bars": [[8, 16]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.35, "bars": [[7, 8], [15, 16]]},
		],
	}


## 15. The Gloam Citadel: grand, dark and sorrowful; slow strings over a choir-like pad (Bb minor).
func _song_citadel() -> Dictionary:
	var A := "F5:2 Db5:1 Bb4:1 | Gb5:2 F5:1 Db5:1 | Eb5:1 Gb5:1 Bb5:2 | A5:3 -:1 | Bb5:2 F5:1 Db5:1 | Gb5:1.5 F5:0.5 Eb5:1 Db5:1 | F5:2 Ab5:1 Db6:1 | C6:3 -:1"
	var B := "Db6:2 Bb5:1 Gb5:1 | Ab5:2 F5:1 Db5:1 | Eb5:1 Gb5:1 Bb5:1 Eb6:1 | Db6:3 -:1 | Bb5:2 Gb5:1 Eb5:1 | C6:2 A5:2 | Bb5:2 A5:2 | Bb5:4"
	return {
		"bpm": 72, "bpb": 4, "echo": 0.38, "gain": 0.92,
		"chords": "Bbm Gb Ebm F | Bbm Gb Db F | Gb Db Ebm Bbm | Gb F:2 F7:2 Bbm:2 F:2 Bbm",
		"parts": [
			{"inst": "strings", "vol": 0.44, "pan": 0.2, "attack": 0.2, "notes": A + " " + B},
			{"inst": "brass", "vol": 0.3, "pan": -0.3, "notes": "-:32 " + B, "oct": -1},
			{"inst": "pad", "vol": 0.2, "seq": "c*", "low": 53},
			{"inst": "lowstr", "vol": 0.3, "pan": -0.4, "seq": "0:1 0 2 1", "low": 34},
			{"inst": "bass", "vol": 0.3, "seq": "0:4", "low": 22, "attack": 0.2, "rel": 0.5},
			{"inst": "timp", "vol": 0.45, "seq": "0:2 -:2", "low": 34},
			{"inst": "musicbox", "vol": 0.1, "pan": 0.55, "seq": "-:1.5 4:0.5 -:2", "low": 77, "bars": [[0, 8]]},
			{"inst": "eerie", "vol": 0.1, "pan": 0.5, "notes": A + " -:32", "oct": 1, "bars": [[4, 8]]},
			{"kit": "c...............", "step": 0.25, "vol": 0.25, "bars": [[8, 9]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.35, "bars": [[3, 4], [7, 8], [15, 16]]},
		],
	}


## 16. Final boss: the Gloam. Driving, desperate and heroic (C minor).
func _song_final_boss() -> Dictionary:
	var A := "C5:0.5 C5:0.5 G5:1 Eb5:0.5 D5:0.5 C5:1 | Bb4:0.5 C5:0.5 D5:0.5 Eb5:0.5 G5:2 | Ab5:1 G5:0.5 F5:0.5 Eb5:1 C5:1 | D5:1 F5:1 Bb5:2 | C6:0.5 Bb5:0.5 G5:1 Eb5:0.5 F5:0.5 G5:1 | C5:0.5 Eb5:0.5 G5:0.5 C6:0.5 Bb5:2 | Ab5:1 F5:1 C5:1 F5:1 | G5:2 B4:1 D5:1"
	var B := "Eb6:1.5 C6:0.5 Ab5:2 | D6:1.5 Bb5:0.5 F5:2 | G5:1 C6:1 Eb6:1 G6:1 | F6:1 Eb6:1 C6:2 | C6:1 Ab5:1 F5:2 | D6:1 B5:1 G5:2 | Eb5:1 G5:1 D5:1 B4:1 | C5:2 -:2"
	return {
		"bpm": 168, "bpb": 4, "echo": 0.14, "gain": 0.86,
		"chords": "Cm Cm Ab Bb | Cm Cm Fm G | Ab Bb Cm Ab | Fm G Cm:2 G:2 Cm",
		"parts": [
			{"inst": "brass", "vol": 0.5, "pan": -0.2, "notes": A + " -:32"},
			{"inst": "strings", "vol": 0.42, "pan": 0.3, "attack": 0.05, "notes": "-:32 " + B},
			{"inst": "brass", "vol": 0.26, "pan": -0.35, "notes": "-:32 " + B, "oct": -1},
			{"inst": "lowstr", "vol": 0.3, "pan": 0.4, "seq": "c:0.5", "low": 48},
			{"inst": "bass", "vol": 0.48, "seq": "0:0.5 0 2 0 1 0 2 0", "low": 36},
			{"inst": "brass", "vol": 0.2, "pan": 0.3, "seq": "-:0.5 c:0.5 -:1 -:0.5 c:0.5 -:1", "low": 55, "bars": [[0, 8]]},
			{"inst": "timp", "vol": 0.6, "seq": "0:1 0:0.5 0:0.5 -:2", "low": 36},
			{"inst": "eerie", "vol": 0.1, "pan": 0.5, "seq": "3:4", "low": 63, "bars": [[8, 16]]},
			{"kit": "K.k.K.k.", "step": 0.5, "vol": 0.4},
			{"kit": "....s.......s.s.", "step": 0.25, "vol": 0.3},
			{"kit": "hhhhhhhhhhhhhhhh", "step": 0.25, "vol": 0.1},
			{"kit": "c...............", "step": 0.25, "vol": 0.35, "bars": [[0, 1], [8, 9]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.4, "bars": [[7, 8], [15, 16]]},
		],
	}


## Stinger: secret found / puzzle solved. A sparkling climb into a bright major chord.
func _song_secret() -> Dictionary:
	var M := "E5:0.25 G5 B5 D6 | F5:0.25 A5 C6 E6 | G5:0.5 B5:0.5 D6:0.5 G6:2.5"
	return {
		"bpm": 132, "bpb": 6, "loop": false, "echo": 0.3,
		"chords": "Em:1 F:1 G:4",
		"parts": [
			{"inst": "glock", "vol": 0.45, "pan": 0.3, "notes": M},
			{"inst": "harp", "vol": 0.4, "pan": -0.35, "notes": M, "oct": -1},
			{"inst": "strings", "vol": 0.3, "notes": "-:2 G4+B4+D5:4", "attack": 0.08},
			{"inst": "brass", "vol": 0.22, "pan": -0.3, "notes": "-:2 G3+D4:4"},
			{"kit": "....z.c.....", "step": 0.5, "vol": 0.25},
		],
	}


## Stinger: Health Gem / container get. Warm and proud.
func _song_heart() -> Dictionary:
	var M := "G4:0.5 C5:0.5 E5:0.5 G5:0.5 | F5:0.5 A5:0.5 C6:1 | E6:3"
	return {
		"bpm": 120, "bpb": 7, "loop": false, "echo": 0.28,
		"chords": "C:2 F:2 C:3",
		"parts": [
			{"inst": "flute", "vol": 0.45, "notes": M},
			{"inst": "glock", "vol": 0.3, "pan": 0.4, "notes": M},
			{"inst": "strings", "vol": 0.3, "pan": -0.3, "notes": "C4+E4+G4:2 C4+F4+A4:2 C4+E4+G4+C5:3", "attack": 0.06},
			{"inst": "harp", "vol": 0.3, "pan": -0.4, "notes": "-:4 C5:0.125 E5 G5 C6 E6 G6 -:2.25"},
			{"inst": "timp", "vol": 0.45, "notes": "C3:2 F2:2 C3:3"},
		],
	}


## Stinger: small fanfare (minor item, a door opening, a mini-goal).
func _song_small() -> Dictionary:
	return {
		"bpm": 140, "bpb": 3, "loop": false, "echo": 0.25,
		"chords": "C:3",
		"parts": [
			{"inst": "glock", "vol": 0.4, "pan": 0.3, "notes": "C5:0.25 E5 G5 C6:2.25"},
			{"inst": "brass", "vol": 0.25, "pan": -0.3, "notes": "-:0.75 E4+G4+C5:2.25"},
			{"inst": "harp", "vol": 0.25, "notes": "C4:0.25 G4 C5 E5:2.25"},
		],
	}


## 17. Stormy seas: the sailing shanty turned minor and urgent; plays at sea in a storm (D minor).
func _song_storm() -> Dictionary:
	var A := "A4:1 D5:1 F5:3 E5:1 | D5:2 Bb4:1 A4:3 | Bb4:1 D5:1 G5:3 F5:1 | E5:2 C#5:1 A4:3 | F5:2 F5:1 A5:2 F5:1 | G5:2 E5:1 Bb4:2 D5:1 | E5:2 G5:1 C#5:2 E5:1 | D5:5 -:1"
	return {
		"bpm": 176, "bpb": 6, "echo": 0.22, "gain": 0.88,
		"chords": "Dm Bb Gm A Dm Gm A:3 A7:3 Dm | Dm Bb Gm A Dm Gm A:3 A7:3 Dm",
		"parts": [
			{"inst": "strings", "vol": 0.45, "pan": 0.3, "attack": 0.04, "notes": A + " " + A},
			{"inst": "brass", "vol": 0.38, "pan": -0.3, "notes": "-:48 " + A},
			{"inst": "flute", "vol": 0.25, "notes": "-:48 " + A, "oct": 1, "bars": [[12, 16]]},
			{"inst": "lowstr", "vol": 0.36, "pan": -0.4, "seq": "0:0.5 0 1 0 2 1", "low": 38},
			{"inst": "bass", "vol": 0.45, "seq": "0:2 0:1 2:2 1:1", "low": 26},
			{"inst": "timp", "vol": 0.55, "seq": "0:1 0:1 0:1 -:3", "low": 38},
			{"inst": "eerie", "vol": 0.1, "pan": 0.5, "seq": "3:6", "low": 62},
			{"kit": "k..k..", "step": 1.0, "vol": 0.38},
			{"kit": "...s..", "step": 1.0, "vol": 0.2, "bars": [[8, 16]]},
			{"kit": "hhhhhh", "step": 1.0, "vol": 0.12},
			{"kit": "c.....", "step": 1.0, "vol": 0.3, "bars": [[0, 1], [8, 9]]},
			{"kit": "...z..", "step": 1.0, "vol": 0.4, "bars": [[7, 8], [15, 16]]},
		],
	}


## 18. Credits: the title theme as a warm farewell; flute, then strings, then everyone (D major).
func _song_credits() -> Dictionary:
	var A := "A4:0.5 D5:0.5 F#5:1.5 E5:0.5 D5:0.5 B4:0.5 | D5:1 B4:0.5 A4:0.5 F#4:2 | G4:0.5 B4:0.5 D5:1.5 C#5:0.5 B4:0.5 G4:0.5 | A4:3 E5:1 | F#5:0.5 G5:0.5 A5:1.5 F#5:0.5 D5:0.5 E5:0.5 | F#5:1 D5:0.5 B4:0.5 D5:2 | B4:0.5 E5:0.5 G5:1 A5:0.5 G5:0.5 E5:0.5 C#5:0.5 | D5:4"
	var B := "D5:1.5 G5:0.5 B5:2 | A5:1 G5:0.5 F#5:0.5 E5:2 | C#5:1.5 F#5:0.5 A5:2 | B5:1 A5:0.5 F#5:0.5 D5:2 | D5:0.5 E5:0.5 G5:1 B5:1 D6:1 | C#6:1.5 B5:0.5 A5:2 | F#5:1 D6:1 B5:1 G5:1 | A5:3 G5:0.5 E5:0.5"
	return {
		"bpm": 76, "bpb": 4, "echo": 0.3,
		"chords": "D Bm G A D Bm Em7:2 A7:2 D | G A F#m Bm G A Bm:2 G:2 Asus4:2 A:2 | D Bm G A D Bm Em7:2 A7:2 D | Gmaj7 A7sus4:2 A7:2 D D",
		"parts": [
			{"inst": "flute", "vol": 0.5, "notes": A + " -:32 -:32 -:16"},
			{"inst": "strings", "vol": 0.42, "pan": 0.3, "attack": 0.12, "notes": "-:32 " + B + " " + A + " -:16"},
			{"inst": "brass", "vol": 0.28, "pan": -0.3, "notes": "-:64 " + A + " -:16", "oct": -1},
			{"inst": "glock", "vol": 0.16, "pan": 0.5, "notes": "-:64 " + A + " -:16", "oct": 1},
			{"inst": "harp", "vol": 0.3, "pan": -0.45, "seq": "0:0.5 1 2 3 4 3 2 1", "low": 50},
			{"inst": "pad", "vol": 0.12, "seq": "c*", "low": 54},
			{"inst": "bass", "vol": 0.4, "seq": "0:2 2:1 3:1", "low": 38, "bars": [[8, 28]]},
			{"inst": "timp", "vol": 0.4, "seq": "0:1 -:2.5 0:0.5", "low": 38, "bars": [[16, 24]]},
			{"kit": "........z.......", "step": 0.25, "vol": 0.4, "bars": [[7, 8], [15, 16], [23, 24]]},
			{"kit": "c...............", "step": 0.25, "vol": 0.3, "bars": [[16, 17]]},
		],
	}


## Stinger: Wren faints. A soft, falling sigh (never mocking, it's a kids' game).
func _song_faint() -> Dictionary:
	return {
		"bpm": 100, "bpb": 4, "loop": false, "echo": 0.32, "gain": 0.75,
		"chords": "Gm:2 Eb:2",
		"parts": [
			{"inst": "flute", "vol": 0.45, "notes": "G5:0.5 D5:0.5 Bb4:0.5 A4:0.5 G4:2"},
			{"inst": "harp", "vol": 0.3, "pan": -0.4, "notes": "G4:0.25 Bb4 D5 G5 -:3"},
			{"inst": "strings", "vol": 0.28, "pan": 0.3, "attack": 0.1, "notes": "G3+Bb3+D4:2 G3+Bb3+Eb4:2"},
			{"inst": "eerie", "vol": 0.12, "notes": "-:1 D6:3"},
		],
	}


## 19. Sailing (B): a breezy G-major hornpipe so long voyages alternate themes.
func _song_sailing_b() -> Dictionary:
	var A := "D5:1 G5:0.5 A5:0.5 B5:1 G5:1 | A5:1.5 F#5:0.5 D5:2 | E5:1 G5:0.5 B5:0.5 E6:1 D6:1 | C6:1 B5:0.5 A5:0.5 G5:1 E5:1 | D5:1 G5:0.5 A5:0.5 B5:1 D6:1 | C6:1 A5:0.5 F#5:0.5 D5:2 | E5:0.5 G5:0.5 C6:1 B5:0.5 A5:0.5 G5:1 | A5:3 -:1"
	var B := "B5:1.5 A5:0.5 G5:1 E5:1 | G5:1.5 E5:0.5 C5:2 | D5:1 G5:1 B5:1 D6:1 | F#5:1 A5:1 D6:2 | E6:1 C6:1 G5:1 E5:1 | F#5:1 A5:1 D6:1 C6:1 | B5:1 G5:1 A5:1 F#5:1 | G5:3 -:1"
	return {
		"bpm": 144, "bpb": 4, "echo": 0.2, "gain": 0.85,
		"chords": "G D Em C | G D C D | Em C G D | C D G:2 D7:2 G",
		"parts": [
			{"inst": "flute", "vol": 0.5, "notes": A + " -:32"},
			{"inst": "fiddle", "vol": 0.4, "pan": 0.35, "notes": "-:32 " + B},
			{"inst": "glock", "vol": 0.16, "pan": 0.5, "notes": "-:32 " + B, "oct": 1, "bars": [[12, 16]]},
			{"inst": "accordion", "vol": 0.18, "pan": -0.4, "seq": "-:0.5 c:0.5", "low": 55},
			{"inst": "guitar", "vol": 0.24, "pan": -0.45, "seq": "c:1 -:0.5 c:0.5 c:1 c:1", "low": 52},
			{"inst": "bass", "vol": 0.48, "seq": "0:1 2:1 0:1 3:1", "low": 31},
			{"inst": "strings", "vol": 0.1, "seq": "c*", "low": 55, "bars": [[8, 16]]},
			{"kit": "k...k...", "step": 0.5, "vol": 0.32},
			{"kit": "..t...t.", "step": 0.5, "vol": 0.22},
			{"kit": "hhhhhhhh", "step": 0.5, "vol": 0.14},
			{"kit": "c...............", "step": 0.25, "vol": 0.28, "bars": [[8, 9]]},
		],
	}


## 20. Little islands (B): a sunny F-major stroll with harp and flute, for variety.
func _song_islands_b() -> Dictionary:
	var A := "A5:1 C6:0.5 A5:0.5 F5:2 | G5:1 E5:0.5 C5:0.5 G5:2 | F5:1 A5:0.5 D6:0.5 C6:1 A5:1 | Bb5:1.5 A5:0.5 F5:2 | A5:1 C6:0.5 F6:0.5 E6:1 C6:1 | D6:1 C6:0.5 G5:0.5 E5:2 | D5:0.5 F5:0.5 Bb5:1 A5:0.5 G5:0.5 F5:1 | G5:3 -:1"
	var B := "F5:1 A5:1 D6:2 | D6:1 Bb5:1 F5:2 | C6:1 A5:1 F5:1 A5:1 | G5:1.5 A5:0.5 C6:2 | D6:1 C6:1 Bb5:1 F5:1 | E5:1 G5:1 C6:2 | A5:1 F5:1 G5:1 E5:1 | F5:3 -:1"
	return {
		"bpm": 104, "bpb": 4, "echo": 0.3,
		"chords": "F C Dm Bb | F C Bb C | Dm Bb F C | Bb C F:2 C7:2 F",
		"parts": [
			{"inst": "flute", "vol": 0.48, "notes": A + " -:32"},
			{"inst": "glock", "vol": 0.34, "pan": 0.35, "notes": "-:32 " + B},
			{"inst": "pizz", "vol": 0.3, "pan": -0.4, "notes": "-:32 " + B, "oct": -1},
			{"inst": "harp", "vol": 0.3, "pan": 0.45, "seq": "0:0.5 1 2 1", "low": 53},
			{"inst": "bass", "vol": 0.4, "seq": "0:1 -:1 2:1 -:1", "low": 29},
			{"inst": "strings", "vol": 0.09, "seq": "c*", "low": 57, "attack": 0.5},
			{"kit": "...w.......w.w..", "step": 0.25, "vol": 0.18},
			{"kit": "h.h.h.h.", "step": 0.5, "vol": 0.12, "bars": [[8, 16]]},
		],
	}


## 21. Battle: a short, driving skirmish loop for fights out in the world (A minor).
func _song_battle() -> Dictionary:
	var M := "A5:0.5 E5:0.5 A5:0.5 C6:0.5 B5:1 G5:1 | A5:0.5 E5:0.5 C5:0.5 E5:0.5 F5:2 | E5:0.5 G#5:0.5 B5:0.5 E6:0.5 D6:1 B5:1 | C6:1 B5:0.5 A5:0.5 G#5:2 | A5:0.5 E5:0.5 A5:0.5 C6:0.5 D6:1 E6:1 | F6:1 E6:0.5 D6:0.5 C6:1 A5:1 | B5:0.5 C6:0.5 D6:0.5 B5:0.5 G#5:1 E5:1 | A5:2 -:2"
	return {
		"bpm": 152, "bpb": 4, "echo": 0.12, "gain": 0.88,
		"chords": "Am F E Am | Am Dm E:2 E7:2 Am",
		"parts": [
			{"inst": "brass", "vol": 0.42, "pan": -0.2, "notes": M},
			{"inst": "strings", "vol": 0.3, "pan": 0.3, "attack": 0.03, "notes": M, "oct": -1},
			{"inst": "lowstr", "vol": 0.36, "pan": 0.4, "seq": "0:0.5 0 1 0 2 0 1 0", "low": 45},
			{"inst": "bass", "vol": 0.45, "seq": "0:0.5 0 0 0", "low": 33},
			{"inst": "timp", "vol": 0.5, "seq": "0:1 0:0.5 0:0.5 -:2", "low": 33},
			{"inst": "xylo", "vol": 0.18, "pan": 0.5, "notes": M, "oct": 0, "bars": [[4, 8]]},
			{"kit": "K.k.K.k.", "step": 0.5, "vol": 0.36},
			{"kit": "....s.......s.ss", "step": 0.25, "vol": 0.28},
			{"kit": "hhhhhhhhhhhhhhhh", "step": 0.25, "vol": 0.1},
			{"kit": "c...............", "step": 0.25, "vol": 0.3, "bars": [[0, 1]]},
		],
	}


## 22. Veggie Survival Island: bouncy tribal marimba and log drums (E minor).
func _song_veggie() -> Dictionary:
	var A := "E5:0.5 G5:0.5 A5:0.5 B5:0.5 A5:1 G5:1 | F#5:0.5 A5:0.5 D6:1 A5:1 F#5:1 | E5:0.5 G5:0.5 C6:1 B5:0.5 A5:0.5 G5:1 | A5:1.5 F#5:0.5 D5:2 | E5:0.5 G5:0.5 A5:0.5 B5:0.5 D6:1 B5:1 | A5:0.5 F#5:0.5 D5:1 E5:1 F#5:1 | G5:0.5 E5:0.5 C5:1 E5:1 G5:1 | F#5:2 D#5:2"
	var B := "G5:1.5 E5:0.5 C5:2 | D5:1 F#5:1 A5:2 | B5:1.5 A5:0.5 G5:1 E5:1 | G5:2 B5:2 | C6:1 B5:1 G5:1 E5:1 | D6:1 A5:1 F#5:2 | G5:1 E5:1 F#5:1 D#5:1 | E5:3 -:1"
	return {
		"bpm": 112, "bpb": 4, "echo": 0.2,
		"chords": "Em D C D | Em D C B7 | C D Em Em | C D Em:2 B7:2 Em",
		"parts": [
			{"inst": "xylo", "vol": 0.48, "pan": 0.3, "notes": A + " -:32"},
			{"inst": "flute", "vol": 0.42, "notes": "-:32 " + B},
			{"inst": "xylo", "vol": 0.22, "pan": -0.45, "seq": "0:0.5 2 1 2", "low": 52},
			{"inst": "pizz", "vol": 0.22, "pan": 0.5, "seq": "-:0.5 3:0.5", "low": 59, "bars": [[8, 16]]},
			{"inst": "bass", "vol": 0.45, "seq": "0:1 -:0.5 0:0.5 2:1 1:1", "low": 28},
			{"inst": "timp", "vol": 0.45, "seq": "0:0.5 0:0.5 -:1 0:0.5 -:1.5", "low": 40},
			{"inst": "pad", "vol": 0.08, "seq": "c*", "low": 55, "bars": [[8, 16]]},
			{"kit": "k..wk.w.", "step": 0.5, "vol": 0.3},
			{"kit": "t.tt.t.t", "step": 0.5, "vol": 0.16},
			{"kit": "...............b", "step": 0.25, "vol": 0.2, "bars": [[7, 8], [15, 16]]},
		],
	}
