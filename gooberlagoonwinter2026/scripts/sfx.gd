extends Node
## Procedural sound effects (autoload "Sfx"). Every sound is synthesized at startup
## into 16-bit mono AudioStreamWAV buffers - no asset files. Usage: Sfx.play("hit")

const SR := 22050
const AMB_SR := 11025
const POOL := 12

var _streams := {}               # name -> AudioStreamWAV
var _last := {}                  # name -> time last started (anti-spam)
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
const AmbienceScript = preload("res://scripts/ambience_world.gd")
var ambience: Node3D            # ambience_world.gd: beds, one-shots, footsteps
var _rng := RandomNumberGenerator.new()
var _b := PackedFloat32Array()   # working buffer for the synth helpers


const VoiceSynth = preload("res://scripts/audio_voice.gd")
const SfxContent = preload("res://scripts/sfx_content.gd")
const VOICE_POOL := 4
## Bus layout (all created at runtime, all send to Master):
##   Master | Music | SFX | Ambience | Voice
## Volumes: Game.settings master_vol / music_vol / sfx_vol (applied by Game) and
## ambience_vol / voice_vol (applied here; each defaults to sfx_vol when absent).
const BUSES := ["SFX", "Ambience", "Voice"]

var _vpool: Array[AudioStreamPlayer] = []
var _vnext := 0
var _banks := {}                 # profile id -> {"syl": [...], "greet": wav, "p": profile}
var _speaker_ids := {}           # speaker name -> profile id (cache of VoiceSynth.profile_for)
var _vmutex := Mutex.new()
var _vtask := -1
var _vlast := 0.0                # time of last babble syllable
var _vlast_syl := -1
var _vstep := 0
var _vprev_upper := false
var _glast := {}                 # speaker -> last greet time
var _vol_poll := 0.0
var _vol_seen := ""
var _swing_n := 0
var _last_var := {}
var _echo_slots := {}
var _echo_on := false
var _effort_t := -10.0
var _efforts := {}               # Wren's effort voices: hup / hyah / oof / huff
var _swing_t := -10.0
var _stask := -1                 # worker task synthesizing the sound set
var _in_worker := false          # _store() goes to _pending once the worker owns synthesis
var _pending := {}
var _smutex := Mutex.new()
var _synth_done := false
var _quitting := false
var _timing := OS.get_cmdline_user_args().has("--audio-timing")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 20261126
	_setup_buses()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for i in VOICE_POOL:
		var vp := AudioStreamPlayer.new()
		vp.bus = "Voice"
		add_child(vp)
		_vpool.append(vp)
	# UI sounds are tiny: build them right away so the title menu clicks at once.
	_build_ui()
	# world soundscape + automatic movement sounds
	ambience = AmbienceScript.new()
	ambience.sfx = self
	add_child(ambience)
	# Everything else is synthesized on one worker task (it owns _b/_rng from here
	# on), so boot never stalls; sounds become playable as they finish.
	_in_worker = true
	_stask = WorkerThreadPool.add_task(_synth_job, true, "sfx synth")   # high priority: gameplay sounds first
	# pre-render the hand-tuned cast voices off the main thread
	_vtask = WorkerThreadPool.add_task(_prebuild_voices, false, "voice banks")


func _synth_job() -> void:
	var t0 := Time.get_ticks_usec()
	_build_all()
	if _timing:
		print("Sfx: synthesized %d sounds on a worker in %.1f ms" % [_pending.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	if _quitting:
		return
	ambience._build_job()
	if _timing:
		print("Sfx: + ambience beds/one-shots, total %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))


func _merge_pending() -> void:
	_smutex.lock()
	if not _pending.is_empty():
		for k in _pending:
			_streams[k] = _pending[k]
		_pending.clear()
	_smutex.unlock()


func _exit_tree() -> void:
	_quitting = true
	if _stask != -1:
		WorkerThreadPool.wait_for_task_completion(_stask)
		_stask = -1
	if _vtask != -1:
		WorkerThreadPool.wait_for_task_completion(_vtask)
		_vtask = -1


# ------------------------------------------------------------------ buses / volume

func _setup_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	# a touch of room on voices so babble sits in the world, not on top of it
	var vi := AudioServer.get_bus_index("Voice")
	if AudioServer.get_bus_effect_count(vi) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.25
		rv.damping = 0.7
		rv.dry = 1.0
		rv.wet = 0.06
		AudioServer.add_bus_effect(vi, rv)
	# dungeon echo on gameplay sounds + voices, switched on inside the Keeps
	for b in ["SFX", "Voice"]:
		var bi := AudioServer.get_bus_index(b)
		var er := AudioEffectReverb.new()
		er.room_size = 0.72
		er.damping = 0.45
		er.spread = 0.9
		er.dry = 1.0
		er.wet = 0.22
		er.predelay_msec = 40.0
		AudioServer.add_bus_effect(bi, er)
		var slot := AudioServer.get_bus_effect_count(bi) - 1
		AudioServer.set_bus_effect_enabled(bi, slot, false)
		_echo_slots[b] = slot
	_apply_volumes()


## Turn the Keep echo on/off (called by ambience_world.gd when entering a dungeon).
func set_dungeon_echo(on: bool) -> void:
	if on == _echo_on:
		return
	_echo_on = on
	for b in _echo_slots:
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(b), int(_echo_slots[b]), on)


## Applies ambience_vol / voice_vol from Game.settings (falls back to sfx_vol).
## Polled twice a second, so a settings menu only has to write Game.settings.
func _apply_volumes() -> void:
	var st: Dictionary = Game.settings
	var sv := float(st.get("sfx_vol", 1.0))
	var av := float(st.get("ambience_vol", sv))
	var vv := float(st.get("voice_vol", sv))
	var key := "%.3f|%.3f" % [av, vv]
	if key == _vol_seen:
		return
	_vol_seen = key
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), linear_to_db(maxf(av, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voice"), linear_to_db(maxf(vv, 0.0001)))


# ------------------------------------------------------------------ voices

func _prebuild_voices() -> void:
	var eff := VoiceSynth.build_efforts(VoiceSynth.CAST["Wren"], 77)
	_vmutex.lock()
	_efforts = eff
	_vmutex.unlock()
	for id in VoiceSynth.CAST.keys():
		_vmutex.lock()
		var have := _banks.has(id)
		_vmutex.unlock()
		if have:
			continue
		var bank := VoiceSynth.build_bank(VoiceSynth.CAST[id], hash(id) & 0xffff)
		_vmutex.lock()
		if not _banks.has(id):
			_banks[id] = bank
		_vmutex.unlock()


func _bank_for(speaker: String) -> Dictionary:
	var id: String
	var prof: Dictionary = {}
	if _speaker_ids.has(speaker):
		id = _speaker_ids[speaker]
	else:
		var r := VoiceSynth.profile_for(speaker)
		id = r[0]
		_speaker_ids[speaker] = id
	if id == "":
		return {}
	_vmutex.lock()
	var b: Dictionary = _banks.get(id, {})
	_vmutex.unlock()
	if b.is_empty():
		if id.begins_with("veg:"):
			prof = VoiceSynth.veg_profile(id.get_slice(":", 1), speaker)
		elif VoiceSynth.CAST.has(id):
			prof = VoiceSynth.CAST[id]
		else:
			prof = VoiceSynth.profile_for(speaker)[1]
		b = VoiceSynth.build_bank(prof, hash(id) & 0xffff)
		_vmutex.lock()
		_banks[id] = b
		_vmutex.unlock()
	return b


## Give a speaker a specific voice: a cast/species profile name ("monkey", "Pell",
## "walrus"...) or a vegetable kind ("tomato", "potato"... see audio_voice.gd VEG).
func register_voice(speaker: String, voice: String) -> void:
	if VoiceSynth.CAST.has(voice):
		_speaker_ids[speaker] = voice
	elif VoiceSynth.VEG.has(voice):
		_speaker_ids[speaker] = "veg:%s:%s" % [voice, speaker]


func _vplayer() -> AudioStreamPlayer:
	for i in VOICE_POOL:
		var q: AudioStreamPlayer = _vpool[(_vnext + i) % VOICE_POOL]
		if not q.playing:
			_vnext = (_vnext + i + 1) % VOICE_POOL
			return q
	var p: AudioStreamPlayer = _vpool[_vnext]
	_vnext = (_vnext + 1) % VOICE_POOL
	return p


## One babble syllable in the speaker's voice. Call it as often as you like while
## text types out (every char or every few chars): it self-throttles to a natural
## syllable rate. Optional `ch` = the character just revealed; spaces/punctuation
## are skipped and "?" lifts / "!" punches the next syllable.
## Speakers with no voice (signs, items, "★ ..." banners) get a soft text tick.
func voice_blip(speaker: String, ch: String = "") -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var punct := ch == "?" or ch == "!"
	if ch != "" and not _is_wordy(ch) and not punct:
		return
	var upper := ch.length() == 1 and ch.unicode_at(0) >= 65 and ch.unicode_at(0) <= 90
	var shout := upper and _vprev_upper          # ALL-CAPS words come out louder
	if not punct:
		_vprev_upper = upper
	var b := _bank_for(speaker)
	if b.is_empty():
		if t - _vlast >= 0.075:
			_vlast = t
			play("blip", 0.12, -6.0)
		return
	var p: Dictionary = b["p"]
	var gap := float(p["len"]) * (0.55 if punct else 0.92)
	if t - _vlast < gap:
		return
	if t - _vlast > 0.6:
		_vstep = 0             # new phrase: restart the intonation arc
	_vlast = t
	_vstep += 1
	var syl: Array = b["syl"]
	var idx := randi() % syl.size()
	if idx == _vlast_syl:
		idx = (idx + 1 + randi() % (syl.size() - 1)) % syl.size()
	_vlast_syl = idx
	var jit := float(p["jit"])
	var semis := randf_range(-jit, jit) * 0.5
	if str(p["contour"]) == "sing":
		semis = float([0, 2, 4, 7, 9, 12, -3][randi() % 7]) * 0.5    # pentatonic sing-song
	semis += sin(_vstep * 0.9) * jit * 0.35 - minf(_vstep, 12) * 0.08   # gentle arc + declination
	var boost := 0.0
	if ch == "?":
		semis = 5.0 + randf_range(0.0, 1.5)         # question: lift at the end
	elif ch == "!":
		semis += 2.5
		boost = 1.5
	elif shout:
		semis += 1.5
		boost = 1.5
	var vp := _vplayer()
	vp.stream = syl[idx]
	vp.pitch_scale = pow(2.0, semis / 12.0)
	vp.volume_db = float(p["vol"]) - 3.0 + boost + randf_range(-1.5, 0.5)
	vp.play()


## A short burst of babble (e.g. for a toast line "Old Rudder: ..."): n syllables.
func babble(speaker: String, n: int = 4) -> void:
	var b := _bank_for(speaker)
	if b.is_empty():
		return
	var gap := float(b["p"]["len"]) * 1.05
	for i in n:
		get_tree().create_timer(i * gap, true).timeout.connect(func() -> void: voice_blip(speaker, "a"))


func _is_wordy(ch: String) -> bool:
	if ch.length() == 0:
		return false
	var c := ch.unicode_at(0)
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c > 191


## Short, subtle emote when a conversation starts ("hm?", "hey!", grunt, giggle,
## "ook!", squawk, honk, engine sputter). Rate-limited per speaker.
func npc_greet(speaker: String) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if t - float(_glast.get(speaker, -100.0)) < 4.0:
		return
	_glast[speaker] = t
	var b := _bank_for(speaker)
	if b.is_empty():
		return
	var p: Dictionary = b["p"]
	match str(p["greet"]):
		"neigh":
			play("nicker", 0.1, -6.0)
			return
		"baa":
			play("baa", 0.08, -6.0)
			return
	if b.get("greet") == null:
		return
	var vp := _vplayer()
	vp.stream = b["greet"]
	vp.pitch_scale = randf_range(0.97, 1.03)
	vp.volume_db = float(p["vol"]) - 7.0
	vp.play()


## Wren's wordless effort voice: "hup", "hyah", "oof", "huff" (Voice bus, rate-limited).
func wren_effort(kind: String) -> void:
	_vmutex.lock()
	var s = _efforts.get(kind)
	_vmutex.unlock()
	if s == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if t - _effort_t < 0.35:
		return
	_effort_t = t
	var vp := _vplayer()
	vp.stream = s
	vp.pitch_scale = randf_range(0.95, 1.06)
	vp.volume_db = -8.0
	vp.play()


## UI sounds: "move", "confirm", "back", "open", "close", "page", "error".
func ui(name: String) -> void:
	play("ui_" + name, 0.0 if name != "move" else 0.03, -3.0)


func play(sound: String, pitch_jitter := 0.08, volume_db := 0.0) -> void:
	if sound == "swing":
		# combo swishes: quick follow-up swings get the heavier variants
		var now := Time.get_ticks_msec() / 1000.0
		_swing_n = _swing_n + 1 if now - _swing_t < 0.75 else 0
		_swing_t = now
		sound = ["swing", "swing2", "swing3"][mini(_swing_n, 2)]
		if not _streams.has(sound):
			sound = "swing"
		if sound == "swing3" or randf() < 0.18:
			wren_effort("hyah")
	elif sound == "hurt":
		wren_effort("oof")
	var key := sound
	if VARIANTS.has(sound):
		var vs: Array = VARIANTS[sound]
		var k := randi() % vs.size()
		if k == int(_last_var.get(sound, -1)):
			k = (k + 1) % vs.size()
		_last_var[sound] = k
		if _streams.has(vs[k]):
			sound = vs[k]
	var s: AudioStreamWAV = _streams.get(sound)
	if s == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if t - float(_last.get(key, -1.0)) < 0.03:
		return
	_last[key] = t
	var p: AudioStreamPlayer = _pool[_next]
	for i in POOL:
		var q: AudioStreamPlayer = _pool[(_next + i) % POOL]
		if not q.playing:
			p = q
			break
	_next = (_pool.find(p) + 1) % POOL
	p.bus = "SFX"
	p.stream = s
	p.pitch_scale = maxf(0.1, 1.0 + randf_range(-pitch_jitter, pitch_jitter))
	p.volume_db = volume_db
	p.play()


## Play a given stream (e.g. an ambience variant) on a bus through the SFX pool.
func play_ex(s: AudioStream, bus: String = "SFX", pitch_jitter := 0.08, volume_db := 0.0) -> void:
	if s == null:
		return
	var p: AudioStreamPlayer = _pool[_next]
	for i in POOL:
		var q: AudioStreamPlayer = _pool[(_next + i) % POOL]
		if not q.playing:
			p = q
			break
	_next = (_pool.find(p) + 1) % POOL
	p.bus = bus
	p.stream = s
	p.pitch_scale = maxf(0.1, 1.0 + randf_range(-pitch_jitter, pitch_jitter))
	p.volume_db = volume_db
	p.play()


## Play a named sound at a world position (3D attenuated, on the SFX bus).
func play_at(sound: String, pos: Vector3, pitch_jitter := 0.08, volume_db := 0.0) -> void:
	var s: AudioStreamWAV = _streams.get(sound)
	if s == null:
		return
	if ambience == null:
		play(sound, pitch_jitter, volume_db)
		return
	ambience.play3d(s, pos, volume_db, pitch_jitter)


## True once a named sound has been synthesized.
func has_sound(sound: String) -> bool:
	return _streams.has(sound)


## A loud far-off event (cannon fire across a bay): plain 2D playback with a
## gentle distance roll-off out to `reach` m, past the 70 m of play_at's 3D pool.
func play_far(sound: String, pos: Vector3, volume_db := 0.0, reach := 260.0, pitch_jitter := 0.08) -> void:
	var lp := Vector3.ZERO
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		lp = cam.global_position
	elif is_instance_valid(Game.player):
		lp = Game.player.global_position
	var d := lp.distance_to(pos)
	if d > reach:
		return
	var k := 1.0 - d / reach
	play(sound, pitch_jitter, volume_db + linear_to_db(maxf(k * k, 0.0005)))


func _process(delta: float) -> void:
	if not _synth_done:
		_merge_pending()
		if _stask != -1 and WorkerThreadPool.is_task_completed(_stask):
			WorkerThreadPool.wait_for_task_completion(_stask)
			_stask = -1
			_merge_pending()
			_synth_done = true
	_vol_poll -= delta
	if _vol_poll <= 0.0:
		_vol_poll = 0.5
		_apply_volumes()


# ------------------------------------------------------------------ sound recipes

func _build_all() -> void:
	# swing: band-passed noise sweeping upward
	_start(0.24)
	_noise(0.0, 0.24, 1.0, 600.0, 3400.0, 0.09, 0.06, 450.0)
	_tone(0.0, 0.2, 300.0, 700.0, 0.12, 0.08, 0.05, 0)
	_store("swing", 0.5)

	# hit: woody thunk
	_start(0.2)
	_tone(0.0, 0.18, 170.0, 65.0, 1.0, 0.002, 0.05, 0)
	_tone(0.0, 0.08, 430.0, 300.0, 0.35, 0.001, 0.025, 1)
	_noise(0.0, 0.05, 0.6, 2500.0, 800.0, 0.001, 0.015)
	_store("hit", 0.8)

	# break: crate crunch - thump + scattered splinter bursts
	_start(0.45)
	_tone(0.0, 0.16, 130.0, 55.0, 0.9, 0.002, 0.05, 0)
	for j in 6:
		_noise(j * 0.045 + _rng.randf() * 0.02, 0.12, _rng.randf_range(0.4, 1.0), 3000.0, 900.0, 0.001, 0.03, 200.0)
	for j in 4:
		var f := _rng.randf_range(300.0, 600.0)
		_tone(0.03 + j * 0.06 + _rng.randf() * 0.02, 0.06, f, f * 0.8, 0.3, 0.001, 0.02, 1)
	_store("break", 0.75)

	# jump: cheerful upward boing
	_start(0.16)
	_tone(0.0, 0.16, 320.0, 640.0, 1.0, 0.005, 0.08, 1)
	_tone(0.0, 0.16, 640.0, 1280.0, 0.25, 0.005, 0.06, 0)
	_store("jump", 0.35)

	# roll: soft tumble whoosh
	_start(0.32)
	_noise(0.0, 0.32, 1.0, 300.0, 900.0, 0.1, 0.12)
	_tone(0.0, 0.25, 95.0, 70.0, 0.3, 0.02, 0.08, 0)
	_store("roll", 0.45)

	# land: little thud
	_start(0.12)
	_tone(0.0, 0.12, 110.0, 60.0, 1.0, 0.002, 0.03, 0)
	_noise(0.0, 0.08, 0.5, 800.0, 300.0, 0.002, 0.02)
	_store("land", 0.4)

	# glass: bright 2-note pickup chime (E6 -> B6)
	_start(0.55)
	_tone(0.0, 0.3, 1318.5, 1318.5, 1.0, 0.003, 0.12, 3)
	_tone(0.09, 0.45, 1975.5, 1975.5, 1.0, 0.003, 0.18, 3)
	_store("glass", 0.42)

	# heart: warm 2-note chime (G5 -> C6)
	_start(0.75)
	_tone(0.0, 0.5, 784.0, 784.0, 1.0, 0.01, 0.25, 4)
	_tone(0.11, 0.62, 1046.5, 1046.5, 1.0, 0.01, 0.3, 4)
	_tone(0.11, 0.62, 1568.0, 1568.0, 0.2, 0.01, 0.2, 3)
	_store("heart", 0.5)

	# item_get: da-da-da-DAAA (G4 C5 E5 G5)
	_start(1.25)
	var notes := [392.0, 523.25, 659.25, 784.0]
	for j in 4:
		var f: float = notes[j]
		var st := j * 0.11
		var long := j == 3
		var dur := 0.85 if long else 0.14
		var dec := 0.45 if long else 0.08
		_tone(st, dur, f, f, 1.0, 0.006, dec, 1)
		_tone(st, dur, f * 2.0, f * 2.0, 0.3, 0.006, dec * 0.7, 3)
		if long:
			_tone(st, dur, 659.25, 659.25, 0.45, 0.01, dec, 1)
			_tone(st, dur, 523.25, 523.25, 0.4, 0.01, dec, 4)
	_store("item_get", 0.6)

	# arrow: plucked bowstring twang + air
	_start(0.36)
	_pluck(0.0, 196.0, 0.34, 1.0)
	_noise(0.0, 0.18, 0.3, 1500.0, 4000.0, 0.02, 0.05, 800.0)
	_lowpass(3500.0)
	_store("arrow", 0.55)

	# target: bell ding
	_start(0.9)
	_tone(0.0, 0.9, 1760.0, 1760.0, 1.0, 0.002, 0.3, 3)
	_tone(0.0, 0.6, 2637.0, 2637.0, 0.35, 0.002, 0.2, 0)
	_store("target", 0.45)

	# hurt: soft descending buzz
	_start(0.3)
	_tone(0.0, 0.28, 300.0, 170.0, 1.0, 0.005, 0.12, 2)
	_tone(0.0, 0.28, 306.0, 173.0, 0.6, 0.005, 0.12, 2)
	_lowpass(1600.0)
	_store("hurt", 0.5)

	# enemy_die: pop + puff + two sparkles
	_start(0.42)
	_tone(0.0, 0.09, 1000.0, 250.0, 1.0, 0.001, 0.04, 0)
	_noise(0.0, 0.25, 0.5, 1500.0, 400.0, 0.005, 0.07)
	_tone(0.08, 0.25, 1568.0, 1568.0, 0.35, 0.002, 0.08, 3)
	_tone(0.14, 0.28, 2093.0, 2093.0, 0.35, 0.002, 0.1, 3)
	_store("enemy_die", 0.55)

	# blip: tiny soft dialog tick
	_start(0.04)
	_tone(0.0, 0.04, 740.0, 740.0, 1.0, 0.002, 0.015, 1)
	_store("blip", 0.22)

	# menu: UI tick
	_start(0.05)
	_tone(0.0, 0.05, 1250.0, 1100.0, 1.0, 0.001, 0.015, 0)
	_noise(0.0, 0.01, 0.3, 4000.0, 4000.0, 0.0005, 0.003)
	_store("menu", 0.28)

	# sail: cloth unfurling - fluttering noise sweep
	_start(0.65)
	_noise(0.0, 0.6, 1.0, 350.0, 2200.0, 0.12, 0.25, 150.0, 16.0)
	_tone(0.0, 0.3, 80.0, 60.0, 0.25, 0.02, 0.1, 0)
	_store("sail", 0.55)

	# splash: noise burst falling in brightness + bubbles
	_start(0.6)
	_noise(0.0, 0.55, 1.0, 4000.0, 600.0, 0.003, 0.15, 150.0)
	for j in 6:
		var f := _rng.randf_range(500.0, 1100.0)
		_tone(_rng.randf_range(0.05, 0.4), 0.05, f, f * 1.6, 0.25, 0.003, 0.02, 0)
	_store("splash", 0.55)

	# chest: wooden creak, a clunk, then a rising sparkle
	_start(1.25)
	_creak(0.0, 0.48, 1.0)
	_tone(0.46, 0.14, 140.0, 70.0, 0.6, 0.002, 0.05, 0)
	var sp := [1568.0, 1976.0, 2349.0, 3136.0]
	for j in 4:
		var f: float = sp[j]
		_tone(0.5 + j * 0.08, 0.6, f, f, 0.5, 0.002, 0.22, 3)
	_store("chest", 0.6)

	# --- Thornwood / bombs -------------------------------------------------
	# bomb_fuse: hissy sizzle with little sputters (1.2 s, re-trigger to extend)
	_start(1.2)
	_noise(0.0, 1.2, 0.7, 6000.0, 5000.0, 0.03, 4.0, 2500.0, 23.0)
	for j in 26:
		_noise(_rng.randf_range(0.0, 1.12), 0.025, _rng.randf_range(0.4, 1.0), 7000.0, 3000.0, 0.001, 0.006, 1500.0)
	_fade_out(0.12)
	_store("bomb_fuse", 0.32)

	# explosion: punchy cartoon boom - low thump, rounded body, debris crackle
	_start(1.3)
	_tone(0.0, 0.5, 95.0, 34.0, 1.0, 0.003, 0.16, 0)
	_tone(0.0, 0.25, 190.0, 60.0, 0.4, 0.002, 0.06, 4)
	_noise(0.0, 1.1, 1.0, 2600.0, 160.0, 0.004, 0.28, 30.0)
	_noise(0.0, 0.12, 0.5, 4500.0, 1200.0, 0.001, 0.03)
	_lowpass(3200.0)
	for j in 18:
		var st := 0.08 + pow(_rng.randf(), 1.6) * 0.95
		_noise(st, 0.04, _rng.randf_range(0.08, 0.22) * (1.0 - st * 0.6), 3800.0, 1500.0, 0.001, 0.012, 600.0)
	_store("explosion", 0.9)

	# plant_chomp: wet comedic chomp - gulpy jaw clap + squelch + little smack
	_start(0.42)
	_tone(0.0, 0.16, 240.0, 85.0, 1.0, 0.002, 0.05, 2)
	_noise(0.0, 0.06, 0.8, 2200.0, 700.0, 0.001, 0.015)
	_noise(0.03, 0.22, 0.5, 900.0, 350.0, 0.01, 0.07, 120.0, 28.0)
	_tone(0.19, 0.1, 520.0, 300.0, 0.35, 0.002, 0.03, 0)
	_tone(0.24, 0.12, 180.0, 330.0, 0.3, 0.005, 0.04, 1)
	_lowpass(3000.0)
	_store("plant_chomp", 0.6)

	# thunder: crack, then a long rolling rumble
	_start(3.2)
	_noise(0.0, 0.25, 0.6, 3500.0, 800.0, 0.002, 0.06, 200.0)
	_noise(0.02, 3.1, 1.0, 420.0, 90.0, 0.08, 1.1, 18.0, 2.3)
	_noise(0.4, 2.4, 0.6, 260.0, 70.0, 0.2, 0.8, 18.0, 1.4)
	_lowpass(1400.0)
	_store("thunder", 0.8)

	# bomb_throw: soft whoosh
	_start(0.32)
	_noise(0.0, 0.32, 1.0, 400.0, 1600.0, 0.08, 0.09, 250.0)
	_tone(0.0, 0.2, 140.0, 220.0, 0.12, 0.05, 0.06, 0)
	_store("bomb_throw", 0.42)

	# pop: small cork pop for bomb flowers
	_start(0.18)
	_tone(0.0, 0.08, 520.0, 1250.0, 1.0, 0.001, 0.025, 0)
	_noise(0.0, 0.03, 0.5, 3000.0, 1200.0, 0.0005, 0.008)
	_tone(0.03, 0.12, 1400.0, 1400.0, 0.15, 0.002, 0.04, 3)
	_store("pop", 0.5)
	_build_ambient()   # AMBIENT: grass + critter sounds
	_build_creatures()
	_build_variants()
	_build_moves()
	_build_resort()


## Wren's acrobatics (player.gd calls Sfx.<move>() via _move_sfx), Spout the
## water pack, wind gusts / wind call / sail snap.
func _build_moves() -> void:
	_start(0.42)  # flip: tumbling whoosh with a rotating flutter
	_noise(0.0, 0.4, 1.0, 600.0, 3000.0, 0.04, 0.12, 300.0, 9.0)
	_tone(0.0, 0.3, 260.0, 620.0, 0.12, 0.04, 0.1, 0)
	_store("mv_flip", 0.5)
	_start(0.55)  # long jump: long airy streak
	_noise(0.0, 0.52, 1.0, 1400.0, 2600.0, 0.03, 0.22, 500.0)
	_tone(0.0, 0.2, 300.0, 520.0, 0.12, 0.01, 0.08, 1)
	_store("mv_long", 0.5)
	_start(0.3)   # wall kick: foot slaps the wall, then a spring off
	_tone(0.0, 0.1, 170.0, 90.0, 1.0, 0.001, 0.03, 0)
	_noise(0.0, 0.05, 0.8, 2600.0, 900.0, 0.001, 0.012, 300.0)
	_tone(0.06, 0.18, 380.0, 760.0, 0.45, 0.004, 0.07, 1)
	_store("mv_wallkick", 0.55)
	_start(0.34)  # pound spin: rising twirl
	_noise(0.0, 0.32, 1.0, 900.0, 4200.0, 0.02, 0.12, 400.0, 22.0)
	_tone(0.0, 0.3, 500.0, 1300.0, 0.15, 0.01, 0.1, 0)
	_store("mv_spin", 0.45)
	_start(0.9)   # ground pound: heavy BOOM + debris rattle
	_tone(0.0, 0.5, 110.0, 38.0, 1.0, 0.002, 0.16, 0)
	_tone(0.0, 0.2, 220.0, 70.0, 0.4, 0.002, 0.05, 4)
	_noise(0.0, 0.7, 0.9, 1800.0, 200.0, 0.002, 0.2, 40.0)
	for j in 10:
		_noise(0.06 + _rng.randf() * 0.5, 0.03, _rng.randf_range(0.1, 0.25), 4000.0, 2000.0, 0.001, 0.008, 800.0)
	_lowpass(3000.0)
	_store("mv_pound", 0.85)
	_start(0.45)  # dive: forward swoop
	_noise(0.0, 0.42, 1.0, 2200.0, 700.0, 0.02, 0.14, 250.0)
	_tone(0.0, 0.3, 600.0, 260.0, 0.12, 0.01, 0.1, 0)
	_store("mv_dive", 0.5)
	# --- Spout: loops (spray / hover / turbo), rocket charge + launch, nozzle click
	_start(1.0)   # spray: pressurised hiss with water chatter
	_noise(0.0, 1.0, 1.0, 6000.0, 6000.0, 0.0, 99.0, 1500.0, 31.0)
	_noise(0.0, 1.0, 0.5, 1800.0, 1800.0, 0.0, 99.0, 400.0)
	_store_loop("spout_spray", 0.4)
	_start(1.0)   # hover: pulsing thrust (whole cycles over 1 s so it loops)
	for k in _b.size():
		var t := float(k) / SR
		_b[k] = (_rng.randf_range(-1.0, 1.0)) * (0.55 + 0.45 * sin(TAU * 12.0 * t))
	_lowpass(1600.0)
	_lowpass(2200.0)
	_store_loop("spout_hover", 0.42)
	_start(1.0)   # turbo: roaring jet
	_noise(0.0, 1.0, 1.0, 3200.0, 3200.0, 0.0, 99.0, 200.0, 0.0)
	for k in _b.size():
		_b[k] += 0.25 * sin(TAU * 140.0 * float(k) / SR) + 0.15 * sin(TAU * 280.0 * float(k) / SR)
	_store_loop("spout_turbo", 0.45)
	_start(0.9)   # rocket charge: rising pressure whine
	_tone(0.0, 0.88, 300.0, 1500.0, 0.6, 0.3, 0.6, 2)
	_noise(0.0, 0.88, 0.6, 1500.0, 6000.0, 0.3, 0.6, 600.0)
	_lowpass(5000.0)
	_store("spout_charge", 0.4)
	_start(0.2)   # "he squeaks": charge is full
	_tone(0.0, 0.16, 1800.0, 2600.0, 1.0, 0.004, 0.06, 2)
	_lowpass(5000.0)
	_store("spout_squeak", 0.35)
	_start(1.1)   # rocket launch: WHOOSH-boom of water
	_tone(0.0, 0.4, 140.0, 50.0, 1.0, 0.002, 0.14, 0)
	_noise(0.0, 1.0, 1.0, 5000.0, 900.0, 0.002, 0.35, 150.0)
	_noise(0.05, 0.8, 0.5, 1200.0, 3500.0, 0.05, 0.3, 300.0)
	_store("spout_rocket", 0.8)
	_start(0.3)   # glug: Spout drinking the sea
	_tone(0.0, 0.12, 220.0, 420.0, 1.0, 0.005, 0.04, 0)
	_tone(0.13, 0.12, 260.0, 500.0, 0.8, 0.005, 0.04, 0)
	_noise(0.0, 0.25, 0.3, 1200.0, 600.0, 0.01, 0.08)
	_store("spout_glug", 0.35)
	_start(0.12)  # nozzle switch: little brass clack + valve
	_tone(0.0, 0.05, 2200.0, 1900.0, 0.8, 0.0005, 0.012, 3)
	_tone(0.04, 0.07, 1300.0, 1500.0, 0.6, 0.001, 0.02, 3)
	_store("spout_nozzle", 0.32)
	# --- wind
	for v in 3:
		_start(1.6)   # gust: a swell of air with a whistle
		var c0 := 500.0 + v * 150.0
		_noise(0.0, 1.5, 1.0, c0, c0 * 2.4, 0.5, 0.5, 150.0, 2.0 + v)
		_tone(0.2, 1.1, 700.0 + v * 120.0, 950.0 + v * 140.0, 0.05, 0.4, 0.5, 0)
		_store("gust_%d" % v, 0.45)
	_start(2.2)   # wind call: the wind turns - a rising swirl + bright chord shimmer
	_noise(0.0, 2.0, 1.0, 400.0, 3800.0, 0.6, 0.8, 200.0, 3.0)
	var wc := [587.3, 740.0, 880.0, 1174.7]
	for j in 4:
		_tone(0.4 + j * 0.18, 1.6, float(wc[j]), float(wc[j]) * 1.01, 0.28, 0.06, 0.6, 3)
	_store("wind_call", 0.6)
	_start(0.35)  # sail snaps full: a taut canvas WHUMP
	_tone(0.0, 0.18, 120.0, 70.0, 1.0, 0.002, 0.05, 0)
	_noise(0.0, 0.25, 1.0, 1600.0, 500.0, 0.002, 0.07, 100.0)
	_creak(0.08, 0.2, 0.3)
	_store("sail_snap", 0.6)
	_start(0.05)  # item wheel: soft wooden ratchet tick
	_tone(0.0, 0.035, 1900.0, 1700.0, 1.0, 0.0005, 0.008, 3)
	_noise(0.0, 0.01, 0.4, 5000.0, 4000.0, 0.0005, 0.003, 1500.0)
	_store("ui_tick", 0.26)


## Spike Sands resort + pickleball.
func _build_resort() -> void:
	_start(0.09)  # pickleball "pok": hollow plastic paddle pop (brighter/shorter than the volleyball bump)
	_tone(0.0, 0.07, 1250.0, 1050.0, 1.0, 0.0005, 0.012, 3)
	_tone(0.0, 0.05, 2600.0, 2300.0, 0.35, 0.0005, 0.006, 0)
	_noise(0.0, 0.012, 0.6, 7000.0, 5000.0, 0.0002, 0.003, 2000.0)
	_store("pok", 0.5)
	_start(0.11)  # ball bounce on the court
	_tone(0.0, 0.08, 900.0, 700.0, 1.0, 0.0005, 0.015, 3)
	_store("pok_bounce", 0.32)
	for v in 2:   # polite applause: a few dozen claps that thin out
		_start(2.2)
		for j in 55:
			var st := pow(_rng.randf(), 1.4) * 1.9
			_noise(st, 0.03, _rng.randf_range(0.4, 1.0) * (1.0 - st / 2.2), _rng.randf_range(2500.0, 4500.0), 1500.0, 0.0005, 0.008, 700.0)
		_store("applause_%d" % v, 0.42)
	_start(0.5)   # score call chime (umpire's little bell)
	_tone(0.0, 0.45, 1568.0, 1568.0, 1.0, 0.002, 0.18, 3)
	_tone(0.08, 0.4, 2093.0, 2093.0, 0.6, 0.002, 0.16, 3)
	_store("score_ding", 0.35)
	# resort pool: gentle lapping with the odd splash and plip (8 s loop)
	_start(8.0)
	_noise(0.0, 8.0, 0.35, 900.0, 900.0, 0.0, 99.0, 200.0, 0.4)
	for j in 9:
		var at := _rng.randf_range(0.2, 7.2)
		_noise(at, 0.5, _rng.randf_range(0.3, 0.8), 3500.0, 700.0, 0.004, 0.12, 200.0)
		var f := _rng.randf_range(500.0, 1100.0)
		_tone(at + 0.08, 0.05, f, f * 1.6, 0.15, 0.003, 0.02, 0)
	_store_loop("pool_loop", 0.35)
	# tiki bar: ukulele strums + steel drum calypso, 4 bars at 120 bpm (8 s loop)
	_start(8.0)
	var beat := 0.5
	var chords := [[261.6, 329.6, 392.0], [349.2, 440.0, 523.3], [392.0, 493.9, 587.3], [261.6, 329.6, 392.0]]
	for bar in 4:
		var ch: Array = chords[bar]
		for k in [0.0, 1.0, 1.5, 2.5, 3.0, 3.5]:   # calypso strum pattern
			var t0: float = bar * 4 * beat + float(k) * beat
			for n in 3:
				_pluck(t0 + n * 0.012, float(ch[n]), 0.45, 0.35 if k != 0.0 else 0.5)
	var mel := [[0.0, 784.0], [0.5, 659.3], [1.0, 784.0], [1.5, 880.0], [2.5, 784.0], [3.0, 659.3],
		[4.0, 698.5], [4.5, 880.0], [5.0, 1046.5], [6.0, 880.0], [6.5, 698.5],
		[8.0, 587.3], [8.5, 784.0], [9.0, 987.8], [10.0, 880.0], [10.5, 784.0], [11.0, 587.3],
		[12.0, 659.3], [12.5, 784.0], [13.0, 1046.5], [14.0, 784.0]]
	for m in mel:   # steel drum: bright bell partials with a soft attack
		var tt: float = float(m[0]) * beat
		var fm: float = m[1]
		_tone(tt, 0.6, fm, fm, 0.5, 0.004, 0.22, 0)
		_tone(tt, 0.4, fm * 2.0, fm * 2.0, 0.22, 0.004, 0.12, 0)
		_tone(tt, 0.25, fm * 3.0, fm * 3.0, 0.08, 0.004, 0.06, 0)
	for bar in 4:   # soft bass on 1 and 3
		var root: float = float(chords[bar][0]) * 0.25
		_tone(bar * 2.0, 0.45, root, root, 0.5, 0.01, 0.2, 4)
		_tone(bar * 2.0 + 1.0, 0.45, root * 1.5, root * 1.5, 0.4, 0.01, 0.2, 4)
	_lowpass(6000.0)
	_store_loop("tiki_loop", 0.42)
	_build_world_loops()


## Looping world emitters (see ambience_world.gd EMIT_GROUPS).
func _build_world_loops() -> void:
	_start(6.0)   # waterfall: broadband roar with a slow surge
	_noise(0.0, 6.0, 1.0, 3000.0, 3000.0, 0.0, 99.0, 120.0, 0.5)
	_noise(0.0, 6.0, 0.6, 700.0, 700.0, 0.0, 99.0, 60.0, 0.33)
	_store_loop("waterfall_loop", 0.42)
	_start(6.0)   # brook: burbling water with little plips
	_noise(0.0, 6.0, 0.5, 1600.0, 1600.0, 0.0, 99.0, 400.0, 3.0)
	for j in 40:
		var f := _rng.randf_range(600.0, 1600.0)
		_tone(_rng.randf_range(0.0, 5.8), 0.06, f, f * _rng.randf_range(1.2, 1.8), _rng.randf_range(0.1, 0.3), 0.003, 0.02, 0)
	_store_loop("brook_loop", 0.36)
	_start(6.0)   # campfire: soft roar + crackles and pops
	_noise(0.0, 6.0, 0.35, 500.0, 500.0, 0.0, 99.0, 60.0, 0.7)
	for j in 70:
		_noise(_rng.randf_range(0.0, 5.9), 0.015, _rng.randf_range(0.3, 1.0), 5000.0, 2500.0, 0.0005, 0.004, 1200.0)
	for j in 6:
		_tone(_rng.randf_range(0.0, 5.8), 0.04, 900.0, 300.0, 0.4, 0.001, 0.01, 0)
	_store_loop("fire_loop", 0.4)
	_start(6.0)   # lava: deep slow bloops and a low rumble
	_noise(0.0, 6.0, 0.6, 160.0, 160.0, 0.0, 99.0, 0.0, 0.5)
	for j in 14:
		var f2 := _rng.randf_range(70.0, 140.0)
		_tone(_rng.randf_range(0.0, 5.6), 0.3, f2, f2 * 2.2, 0.7, 0.02, 0.1, 0)
	_lowpass(1200.0)
	_store_loop("lava_loop", 0.45)
	_start(6.0)   # hot spring: fizzy bubbles
	_noise(0.0, 6.0, 0.25, 2500.0, 2500.0, 0.0, 99.0, 800.0)
	for j in 90:
		var f3 := _rng.randf_range(900.0, 2400.0)
		_tone(_rng.randf_range(0.0, 5.9), 0.03, f3, f3 * 1.5, _rng.randf_range(0.1, 0.25), 0.002, 0.01, 0)
	_store_loop("spring_loop", 0.32)
	SfxContent.build(self)   # zoo, Fort Turtlebury, Brain Sprouts, naval, waves, bombs, whistle
	preload("res://scripts/glider_sfx.gd").build(self)   # hang glider: wind rush, flap, whoosh, veggie wheee
	preload("res://scripts/polish_sfx.gd").build(self)   # Lullaby ambience loops, battle horns
	preload("res://scripts/living_sfx.gd").build(self)   # living world: bees, aurora shimmer


## Pickleball: paddle pok at a position (bounce=true for the court bounce).
func pickleball_pok(pos: Vector3, bounce: bool = false) -> void:
	play_at("pok_bounce" if bounce else "pok", pos, 0.06, -2.0 if not bounce else -6.0)


## Polite applause at a position (e.g. the pickleball stands).
func applause(pos: Vector3, db: float = -4.0) -> void:
	play_at("applause_%d" % (randi() % 2), pos, 0.04, db)


## Umpire score call: a little bell + a burst of the caller's babble.
func score_call(speaker: String = "Coach Honk", pos = null) -> void:
	if pos is Vector3:
		play_at("score_ding", pos, 0.0, -2.0)
	else:
		play("score_ding", 0.0, -6.0)
	babble(speaker, 3)


func _store_loop(sound: String, peak: float) -> void:
	# crossfade the tail into the head so the loop is seamless
	var n := _b.size()
	var f := int(0.08 * SR)
	for i in f:
		var w := float(i) / f
		_b[i] = _b[i] * w + _b[n - f + i] * (1.0 - w)
	_b.resize(n - f)
	_normalize(peak)
	var w2 := _wav(true, SR)
	if _in_worker:
		_smutex.lock()
		_pending[sound] = w2
		_smutex.unlock()
	else:
		_streams[sound] = w2


# --- move hooks: player.gd's _move_sfx() calls these by name
func backflip() -> void:
	play("mv_flip", 0.05, -2.0)
	wren_effort("hup")


func sideflip() -> void:
	play("mv_flip", 0.05, -2.0)
	wren_effort("hup")


func long_jump() -> void:
	play("mv_long", 0.05, -2.0)
	wren_effort("hyah")


func wall_kick() -> void:
	play("mv_wallkick", 0.06, -1.0)
	wren_effort("hup")


func pound_spin() -> void:
	play("mv_spin", 0.05, -3.0)


func ground_pound() -> void:
	play("mv_pound", 0.04, 0.0)
	wren_effort("huff")


func dive() -> void:
	play("mv_dive", 0.05, -2.0)
	wren_effort("hyah")


func spout_rocket() -> void:
	play("spout_rocket", 0.04, 0.0)
	babble("Spout", 2)


## Alternate takes of the most repeated sounds; play() picks one at random
## (never the same twice running) so hits/splashes/landings don't fatigue.
const VARIANTS := {"hit": ["hit", "hit_b", "hit_c"], "land": ["land", "land_b"], "splash": ["splash", "splash_b"],
	"break": ["break", "break_b"], "enemy_die": ["enemy_die", "enemy_die_b"], "glass": ["glass", "glass_b"]}

func _build_variants() -> void:
	_start(0.2)   # hit_b: duller, lower thunk
	_tone(0.0, 0.18, 150.0, 58.0, 1.0, 0.002, 0.05, 0)
	_tone(0.0, 0.07, 380.0, 260.0, 0.3, 0.001, 0.02, 1)
	_noise(0.0, 0.05, 0.7, 2000.0, 700.0, 0.001, 0.012)
	_store("hit_b", 0.8)
	_start(0.2)   # hit_c: brighter smack
	_tone(0.0, 0.16, 195.0, 75.0, 1.0, 0.002, 0.045, 0)
	_tone(0.0, 0.08, 500.0, 340.0, 0.4, 0.001, 0.02, 1)
	_noise(0.0, 0.05, 0.6, 3200.0, 1000.0, 0.001, 0.012)
	_store("hit_c", 0.8)
	_start(0.12)  # land_b
	_tone(0.0, 0.12, 125.0, 65.0, 1.0, 0.002, 0.03, 0)
	_noise(0.0, 0.08, 0.6, 1100.0, 350.0, 0.002, 0.02, 0.0, 30.0)
	_store("land_b", 0.4)
	_start(0.6)   # splash_b (new random bubbles)
	_noise(0.0, 0.55, 1.0, 3400.0, 500.0, 0.004, 0.14, 150.0)
	for j in 7:
		var f := _rng.randf_range(450.0, 1200.0)
		_tone(_rng.randf_range(0.05, 0.42), 0.05, f, f * 1.7, 0.25, 0.003, 0.02, 0)
	_store("splash_b", 0.55)
	_start(0.45)  # break_b
	_tone(0.0, 0.16, 115.0, 50.0, 0.9, 0.002, 0.05, 0)
	for j in 7:
		_noise(j * 0.04 + _rng.randf() * 0.02, 0.12, _rng.randf_range(0.4, 1.0), 2800.0, 800.0, 0.001, 0.03, 200.0)
	_store("break_b", 0.75)
	_start(0.42)  # enemy_die_b: pop + puff + rising sparkle pair
	_tone(0.0, 0.09, 900.0, 220.0, 1.0, 0.001, 0.04, 0)
	_noise(0.0, 0.25, 0.5, 1300.0, 380.0, 0.005, 0.07)
	_tone(0.08, 0.25, 1760.0, 1760.0, 0.35, 0.002, 0.08, 3)
	_tone(0.14, 0.28, 2349.0, 2349.0, 0.35, 0.002, 0.1, 3)
	_store("enemy_die_b", 0.55)
	_start(0.55)  # glass_b: same chime, a fifth up the second note (G6 -> D7)
	_tone(0.0, 0.3, 1318.5, 1318.5, 1.0, 0.003, 0.12, 3)
	_tone(0.09, 0.45, 2349.0, 2349.0, 0.9, 0.003, 0.18, 3)
	_store("glass_b", 0.42)


## Enemy / boss / combat voice sounds. Use Sfx.play_at(name, pos) for 3D placement.
##   crab_snip (lunge tell), crab_hurt, gull_screech, brute_grunt, brute_hurt,
##   plant_hiss, enemy_alert, swing2, swing3 (combo swishes), snort,
##   roar_chick, roar_plant, roar_crab, roar_gloam (boss intros)
func _build_creatures() -> void:
	# crab_snip: two fast clicky claw clacks (the lunge wind-up tell)
	_start(0.22)
	for j in 3:
		_tone(j * 0.06, 0.03, 2400.0 - j * 200.0, 1800.0, 1.0, 0.0005, 0.006, 3)
		_noise(j * 0.06, 0.02, 0.6, 6000.0, 4000.0, 0.0005, 0.004, 1500.0)
	_store("crab_snip", 0.5)
	# crab_hurt: squeaky little "eek"
	_start(0.18)
	_tone(0.0, 0.16, 1100.0, 1500.0, 1.0, 0.004, 0.06, 2)
	_lowpass(3500.0)
	_store("crab_hurt", 0.4)
	# gull_screech: harsh diving "KYAAA"
	_start(0.6)
	_tone(0.0, 0.55, 1700.0, 900.0, 1.0, 0.02, 0.25, 2)
	_tone(0.0, 0.55, 1760.0, 940.0, 0.6, 0.02, 0.25, 2)
	_noise(0.0, 0.5, 0.5, 4000.0, 2000.0, 0.02, 0.2, 1000.0, 30.0)
	_lowpass(4200.0)
	_store("gull_screech", 0.42)
	# brute_grunt: low throaty "HRAH"
	_start(0.4)
	_tone(0.0, 0.35, 120.0, 85.0, 1.0, 0.02, 0.14, 2)
	_tone(0.0, 0.35, 240.0, 170.0, 0.4, 0.02, 0.12, 2)
	_noise(0.0, 0.3, 0.5, 900.0, 500.0, 0.02, 0.1, 100.0, 24.0)
	_lowpass(1400.0)
	_store("brute_grunt", 0.55)
	# brute_hurt: short "oof"
	_start(0.22)
	_tone(0.0, 0.2, 200.0, 120.0, 1.0, 0.005, 0.07, 2)
	_noise(0.0, 0.1, 0.4, 1200.0, 500.0, 0.003, 0.03)
	_lowpass(1600.0)
	_store("brute_hurt", 0.5)
	# plant_hiss: leafy hiss as a Snapbulb rises
	_start(0.45)
	_noise(0.0, 0.42, 1.0, 5500.0, 3500.0, 0.05, 0.15, 2000.0, 18.0)
	_tone(0.0, 0.3, 300.0, 420.0, 0.15, 0.05, 0.1, 2)
	_store("plant_hiss", 0.35)
	# enemy_alert: a quick "!" ping (rising two-tone)
	_start(0.2)
	_tone(0.0, 0.08, 880.0, 1100.0, 1.0, 0.002, 0.03, 2)
	_tone(0.07, 0.12, 1320.0, 1500.0, 1.0, 0.002, 0.05, 2)
	_lowpass(4000.0)
	_store("enemy_alert", 0.35)
	# sword swish variants for combo hits 2 and 3
	_start(0.24)
	_noise(0.0, 0.22, 1.0, 900.0, 4200.0, 0.06, 0.05, 600.0)
	_tone(0.0, 0.18, 360.0, 820.0, 0.1, 0.06, 0.05, 0)
	_store("swing2", 0.5)
	_start(0.32)
	_noise(0.0, 0.3, 1.0, 500.0, 3000.0, 0.09, 0.07, 300.0)
	_tone(0.0, 0.25, 220.0, 520.0, 0.14, 0.08, 0.06, 0)
	_store("swing3", 0.6)
	# snort: horse nose blow
	_start(0.4)
	_noise(0.0, 0.36, 1.0, 1400.0, 700.0, 0.01, 0.12, 200.0, 32.0)
	_lowpass(2200.0)
	_store("snort", 0.4)
	# --- critters ---
	_start(0.42)  # woof: two happy barks
	for j in 2:
		var st := j * 0.19
		_tone(st, 0.13, 520.0 - j * 40.0, 300.0, 1.0, 0.004, 0.05, 2)
		_noise(st, 0.1, 0.6, 2000.0, 900.0, 0.003, 0.03, 250.0)
	_lowpass(2400.0)
	_store("woof", 0.45)
	_start(1.2)   # purr: low fluttering rumble
	_noise(0.0, 1.15, 1.0, 380.0, 300.0, 0.15, 0.6, 40.0, 26.0)
	_tone(0.0, 1.1, 60.0, 58.0, 0.3, 0.15, 0.6, 0)
	_lowpass(700.0)
	_store("purr", 0.3)
	_start(2.6)   # whale: long, low, sliding moan
	_tone(0.0, 2.4, 190.0, 130.0, 1.0, 0.5, 1.0, 4)
	_tone(0.3, 2.0, 285.0, 240.0, 0.35, 0.4, 0.8, 0)
	_lowpass(900.0)
	_store("whale", 0.5)
	_start(0.6)   # dolphin: quick clicks + a rising whistle
	for j in 6:
		_noise(j * 0.03, 0.006, 0.8, 7000.0, 6000.0, 0.0005, 0.002, 2500.0)
	_tone(0.2, 0.35, 3000.0, 5200.0, 0.6, 0.02, 0.15, 0)
	_store("dolphin", 0.35)
	# boss roars
	_start(1.2)   # chick: giant squeaky "BWEEEK!"
	_tone(0.0, 1.0, 900.0, 1400.0, 1.0, 0.03, 0.45, 2)
	_tone(0.0, 1.0, 450.0, 700.0, 0.6, 0.03, 0.45, 2)
	_noise(0.0, 0.9, 0.3, 3000.0, 2000.0, 0.05, 0.35, 600.0, 14.0)
	_lowpass(3800.0)
	_store("roar_chick", 0.6)
	_start(1.5)   # plant: wet gurgling bellow
	_tone(0.0, 1.3, 140.0, 90.0, 1.0, 0.1, 0.5, 2)
	_noise(0.0, 1.4, 0.8, 1100.0, 400.0, 0.1, 0.5, 80.0, 9.0)
	_tone(0.2, 1.0, 420.0, 300.0, 0.25, 0.05, 0.4, 2)
	_lowpass(1800.0)
	_store("roar_plant", 0.65)
	_start(1.4)   # crab chef: hissing sizzle + clacks
	_noise(0.0, 1.3, 1.0, 6500.0, 4000.0, 0.03, 0.6, 2500.0, 26.0)
	_tone(0.0, 1.0, 180.0, 120.0, 0.5, 0.05, 0.4, 2)
	for j in 5:
		_tone(0.2 + j * 0.12, 0.03, 2200.0, 1600.0, 0.6, 0.0005, 0.006, 3)
	_store("roar_crab", 0.6)
	_start(2.2)   # the Gloam: deep, layered, eerie
	_tone(0.0, 2.0, 70.0, 48.0, 1.0, 0.25, 0.9, 2)
	_tone(0.0, 2.0, 105.0, 74.0, 0.6, 0.25, 0.9, 2)
	_tone(0.1, 1.8, 523.0, 466.0, 0.12, 0.3, 0.8, 0)
	_noise(0.0, 2.1, 0.7, 900.0, 200.0, 0.2, 0.8, 40.0, 5.0)
	_lowpass(1500.0)
	_store("roar_gloam", 0.7)


## Menu / UI sounds (Sfx.ui(name)). Soft woody-glassy palette in C major.
func _build_ui() -> void:
	# move: tiny wooden tick
	_start(0.05)
	_tone(0.0, 0.045, 1480.0, 1320.0, 1.0, 0.001, 0.012, 3)
	_noise(0.0, 0.008, 0.25, 5000.0, 4000.0, 0.0005, 0.002)
	_store("ui_move", 0.26)
	# confirm: bright two-note up (E6 -> A6)
	_start(0.24)
	_tone(0.0, 0.1, 1318.5, 1318.5, 1.0, 0.002, 0.04, 3)
	_tone(0.055, 0.18, 1760.0, 1760.0, 1.0, 0.002, 0.07, 3)
	_tone(0.055, 0.18, 880.0, 880.0, 0.3, 0.002, 0.06, 1)
	_store("ui_confirm", 0.36)
	# back: soft two-note down
	_start(0.2)
	_tone(0.0, 0.08, 1174.7, 1174.7, 1.0, 0.002, 0.03, 1)
	_tone(0.05, 0.14, 784.0, 784.0, 1.0, 0.002, 0.05, 1)
	_store("ui_back", 0.32)
	# open: airy rising swish + chime
	_start(0.34)
	_noise(0.0, 0.22, 0.6, 900.0, 4200.0, 0.06, 0.07, 600.0)
	_tone(0.12, 0.2, 1046.5, 1046.5, 0.6, 0.003, 0.07, 3)
	_tone(0.16, 0.18, 1568.0, 1568.0, 0.5, 0.003, 0.07, 3)
	_store("ui_open", 0.36)
	# close: falling swish + low tick
	_start(0.28)
	_noise(0.0, 0.2, 0.6, 3800.0, 800.0, 0.02, 0.06, 500.0)
	_tone(0.12, 0.12, 659.25, 523.25, 0.6, 0.002, 0.04, 1)
	_store("ui_close", 0.32)
	# page: paper flick
	_start(0.16)
	_noise(0.0, 0.14, 1.0, 5000.0, 2200.0, 0.01, 0.03, 1500.0, 30.0)
	_tone(0.0, 0.05, 900.0, 1300.0, 0.15, 0.002, 0.015, 0)
	_store("ui_page", 0.3)
	# error: low double buzz
	_start(0.3)
	_tone(0.0, 0.11, 196.0, 185.0, 1.0, 0.003, 0.06, 2)
	_tone(0.14, 0.14, 185.0, 165.0, 1.0, 0.003, 0.07, 2)
	_lowpass(1800.0)
	_store("ui_error", 0.34)


## Grass and critter sounds (AMBIENT agent).
func _build_ambient() -> void:
	# swish: airy grass cut - bright noise flick sweeping down
	_start(0.22)
	_noise(0.0, 0.2, 1.0, 7000.0, 2200.0, 0.004, 0.05, 1800.0)
	_noise(0.02, 0.14, 0.5, 3500.0, 1500.0, 0.003, 0.04, 900.0, 40.0)
	_store("swish", 0.42)

	# cluck: two quick throaty bwoks
	_start(0.34)
	for j in 2:
		var st := j * 0.15
		_tone(st, 0.1, 520.0 - j * 60.0, 330.0, 0.8, 0.003, 0.03, 2)
		_noise(st, 0.06, 0.3, 1800.0, 900.0, 0.002, 0.02, 300.0)
	_lowpass(2600.0)
	_store("cluck", 0.4)

	# baa: nasal bleat with a wobbly vibrato
	_start(0.62)
	for k in int(0.6 * SR):
		var t := float(k) / SR
		var f := 260.0 + 30.0 * sin(TAU * 9.0 * t) - 40.0 * t
		var e := _env(t, 0.6, 0.04, 0.28)
		var x := 0.0
		for hn in 6:
			x += sin(TAU * f * (hn + 1) * t) / (1.0 + hn * 0.7)
		_b[k] += x * e * 0.4
	_lowpass(2200.0)
	_store("baa", 0.4)

	# chirp: two little bird tweets
	_start(0.26)
	_tone(0.0, 0.07, 2600.0, 4200.0, 0.8, 0.003, 0.03, 0)
	_tone(0.11, 0.09, 3000.0, 4600.0, 0.7, 0.003, 0.035, 0)
	_store("chirp", 0.3)

	# splash_small: a little plip
	_start(0.3)
	_tone(0.0, 0.08, 700.0, 1500.0, 0.5, 0.002, 0.03, 0)
	_noise(0.0, 0.26, 0.8, 3000.0, 900.0, 0.004, 0.07, 400.0)
	_store("splash_small", 0.35)

	# ribbit: a low froggy croak (fast pulse train)
	_start(0.3)
	for k in int(0.28 * SR):
		var t := float(k) / SR
		var e := _env(t, 0.28, 0.01, 0.12) * (0.55 + 0.45 * sin(TAU * 38.0 * t))
		_b[k] += sin(TAU * (190.0 - 60.0 * t) * t) * e + 0.3 * sin(TAU * 520.0 * t) * e
	_lowpass(1800.0)
	_store("ribbit", 0.35)


	# --- horses (HORSE agent) ---------------------------------------------
	# hoof: hollow coconut clop
	_start(0.12)
	_tone(0.0, 0.08, 820.0, 560.0, 1.0, 0.001, 0.016, 3)
	_tone(0.0, 0.1, 260.0, 160.0, 0.5, 0.001, 0.025, 0)
	_noise(0.0, 0.02, 0.5, 4000.0, 2000.0, 0.0005, 0.005)
	_lowpass(4200.0)
	_store("hoof", 0.45)
	# gallop: ba-da-DUM, three quick clops and a thump
	_start(0.34)
	for j in 3:
		var st := j * 0.075
		_tone(st, 0.07, 760.0 - j * 90.0, 520.0 - j * 60.0, 0.8 + j * 0.1, 0.001, 0.015, 3)
		_noise(st, 0.02, 0.4, 3800.0, 1800.0, 0.0005, 0.005)
	_tone(0.15, 0.16, 140.0, 70.0, 0.9, 0.002, 0.05, 0)
	_lowpass(4000.0)
	_store("gallop", 0.55)
	# neigh: a whinny - bright rise, then a trembling fall, plus breath
	_start(1.0)
	_whinny(0.0, 0.95, 1.0, 620.0, 1250.0, 430.0, 17.0)
	_noise(0.0, 0.9, 0.25, 2600.0, 1200.0, 0.04, 0.35, 500.0, 17.0)
	_noise(0.82, 0.16, 0.35, 1400.0, 700.0, 0.01, 0.05, 200.0)
	_lowpass(3600.0)
	_store("neigh", 0.5)
	# nicker: soft, low, fluttery "huh-huh-huh"
	_start(0.5)
	_whinny(0.0, 0.48, 1.0, 190.0, 240.0, 150.0, 11.0)
	_noise(0.0, 0.45, 0.4, 900.0, 500.0, 0.02, 0.18, 120.0, 11.0)
	_lowpass(1600.0)
	_store("nicker", 0.42)


## Filtered noise of exactly n samples that loops seamlessly (crossfaded tail).
func _loop_noise(n: int, lp_cut: float, hp_cut: float) -> PackedFloat32Array:
	var fade := int(0.5 * AMB_SR)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var a := 1.0 - exp(-TAU * lp_cut / AMB_SR)
	var ah := 1.0 - exp(-TAU * maxf(hp_cut, 1.0) / AMB_SR)
	var l1 := 0.0
	var l2 := 0.0
	var h := 0.0
	var peak := 0.0001
	for i in n + fade:
		l1 += a * (_rng.randf_range(-1.0, 1.0) - l1)
		l2 += a * (l1 - l2)
		var x := l2
		if hp_cut > 0.0:
			h += ah * (x - h)
			x -= h
		raw[i] = x
		peak = maxf(peak, absf(x))
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var x := raw[i]
		if i < fade:
			var w := float(i) / fade
			x = raw[i] * w + raw[n + i] * (1.0 - w)
		out[i] = x / peak
	return out


# ------------------------------------------------------------------ synth helpers

func _start(dur: float) -> void:
	_b = PackedFloat32Array()
	_b.resize(int(dur * SR))


func _store(sound: String, peak: float) -> void:
	_normalize(peak)
	var w := _wav(false, SR)
	if _in_worker:
		_smutex.lock()
		_pending[sound] = w
		_smutex.unlock()
	else:
		_streams[sound] = w


func _env(t: float, dur: float, att: float, dec: float) -> float:
	if t < 0.0 or t >= dur:
		return 0.0
	var e := t / att if t < att else exp(-(t - att) / dec)
	var rel := minf(0.012, dur * 0.25)
	if t > dur - rel:
		e *= (dur - t) / rel
	return e


## wave: 0 sine, 1 triangle, 2 soft square, 3 bell, 4 warm (few harmonics)
func _tone(start: float, dur: float, f0: float, f1: float, amp: float, att: float, dec: float, wave: int) -> void:
	var i0 := int(start * SR)
	var n := int(dur * SR)
	var ph := 0.0
	var ratio := f1 / f0
	for k in n:
		var i := i0 + k
		if i >= _b.size():
			break
		var t := float(k) / SR
		ph += f0 * pow(ratio, t / dur) / SR
		var x := 0.0
		match wave:
			0:
				x = sin(TAU * ph)
			1:
				x = 4.0 * absf(fposmod(ph, 1.0) - 0.5) - 1.0
			2:
				x = tanh(2.5 * sin(TAU * ph)) * 0.8
			3:
				x = sin(TAU * ph) + 0.35 * sin(TAU * ph * 2.76) * exp(-t * 8.0) + 0.18 * sin(TAU * ph * 5.4) * exp(-t * 14.0)
			_:
				x = sin(TAU * ph) + 0.25 * sin(TAU * ph * 2.0) + 0.1 * sin(TAU * ph * 3.0)
		_b[i] += x * amp * _env(t, dur, att, dec)


## Two-pole low-passed noise with an exponential cutoff sweep, optional high-pass and flutter.
func _noise(start: float, dur: float, amp: float, c0: float, c1: float, att: float, dec: float, hp := 0.0, flutter := 0.0) -> void:
	var i0 := int(start * SR)
	var n := int(dur * SR)
	var l1 := 0.0
	var l2 := 0.0
	var h := 0.0
	var ah := 1.0 - exp(-TAU * maxf(hp, 1.0) / SR)
	var ratio := c1 / c0
	for k in n:
		var i := i0 + k
		if i >= _b.size():
			break
		var t := float(k) / SR
		var a := 1.0 - exp(-TAU * c0 * pow(ratio, t / dur) / SR)
		l1 += a * (_rng.randf_range(-1.0, 1.0) - l1)
		l2 += a * (l1 - l2)
		var x := l2
		if hp > 0.0:
			h += ah * (x - h)
			x -= h
		var e := _env(t, dur, att, dec)
		if flutter > 0.0:
			e *= 0.6 + 0.4 * sin(TAU * flutter * t * (1.0 - 0.4 * t / dur))
		_b[i] += x * amp * e


## Karplus-Strong plucked string.
func _pluck(start: float, freq: float, dur: float, amp: float) -> void:
	var size := maxi(2, int(SR / freq))
	var ring := PackedFloat32Array()
	ring.resize(size)
	for j in size:
		ring[j] = _rng.randf_range(-1.0, 1.0)
	var i0 := int(start * SR)
	var n := int(dur * SR)
	var idx := 0
	for k in n:
		var i := i0 + k
		if i >= _b.size():
			break
		var v := ring[idx]
		var nx := ring[(idx + 1) % size]
		ring[idx] = 0.497 * (v + nx)
		var t := float(k) / SR
		_b[i] += v * amp * _env(t, dur, 0.001, dur * 0.5)
		idx = (idx + 1) % size


## Creaky door/hinge: a stream of tiny damped clicks with a wobbling rate.
func _creak(start: float, dur: float, amp: float) -> void:
	var i0 := int(start * SR)
	var n := int(dur * SR)
	var ph := 0.0
	var jit := 0.0
	for k in n:
		var i := i0 + k
		if i >= _b.size():
			break
		var t := float(k) / SR
		jit += (_rng.randf_range(-1.0, 1.0) - jit) * 0.01
		var f := 70.0 + 70.0 * (t / dur) + 25.0 * sin(TAU * 3.0 * t) + jit * 40.0
		ph += f / SR
		var fr := fposmod(ph, 1.0)
		var x := exp(-fr * 7.0) * sin(TAU * fr * 6.0)
		var e := sin(PI * t / dur)
		_b[i] += x * amp * e
	# soften the hinge a touch
	var a := 1.0 - exp(-TAU * 2200.0 / SR)
	var l := 0.0
	for k in n:
		var i := i0 + k
		if i >= _b.size():
			break
		l += a * (_b[i] - l)
		_b[i] = l


func _fade_out(secs: float) -> void:
	var n := int(secs * SR)
	var m := _b.size()
	for k in mini(n, m):
		_b[m - 1 - k] *= float(k) / n


func _lowpass(cut: float) -> void:
	var a := 1.0 - exp(-TAU * cut / SR)
	var l := 0.0
	for i in _b.size():
		l += a * (_b[i] - l)
		_b[i] = l


func _normalize(peak: float) -> void:
	var m := 0.0001
	for i in _b.size():
		m = maxf(m, absf(_b[i]))
	var g := peak / m
	for i in _b.size():
		_b[i] *= g


func _wav(loop: bool, rate: int) -> AudioStreamWAV:
	var n := _b.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(_b[i], -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = n
	return s


## Horse whinny: pitch rises f0 -> f_hi then falls to f_lo with a strong vibrato.
func _whinny(start: float, dur: float, amp: float, f0: float, f_hi: float, f_lo: float, vib: float) -> void:
	var i0 := int(start * SR)
	var n := int(dur * SR)
	var ph := 0.0
	for k in n:
		var i := i0 + k
		if i >= _b.size():
			break
		var t := float(k) / SR
		var u := t / dur
		var f := lerpf(f0, f_hi, u / 0.2) if u < 0.2 else lerpf(f_hi, f_lo, pow((u - 0.2) / 0.8, 0.8))
		var depth := 0.04 + 0.1 * u
		f *= 1.0 + depth * sin(TAU * vib * t)
		ph += f / SR
		var x := tanh(2.0 * sin(TAU * ph)) * 0.7 + 0.3 * sin(TAU * ph * 2.0)
		var e := _env(t, dur, 0.03, dur * 0.6) * (0.75 + 0.25 * sin(TAU * vib * t + 1.0))
		_b[i] += x * amp * e
