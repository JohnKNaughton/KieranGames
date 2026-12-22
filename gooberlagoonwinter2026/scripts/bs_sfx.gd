extends RefCounted
## BIOSLOP sound effects: every sound synthesized in code, built lazily (or warmed one per
## call), cached for the whole session (static), played through bs_audio_rig.gd's pool.
##
##   var sfx = load("res://scripts/bs_sfx.gd").new()
##   sfx.play("boom_m")                     centre
##   sfx.play_at("shot_heavy", pos, -2.0)   panned by screen x (bs_main.cam, else the viewport camera)
##   while sfx.warm(): await get_tree().process_frame   (or one per frame behind a card)
##   sfx.start_loop("engine_loop", "tank1", -6.0) / sfx.loop_pitch("tank1", 1.3) / sfx.stop_loop("tank1")
##
## Voice limiting: each id has a max polyphony, a minimum retrigger interval and a pitch
## jitter (LIM). Extra copies of a busy id are quieter, and the BS_SFX bus compresses
## and limits, so four players on the Heavy Slopper stay a groove, not a wall of noise.

const D = preload("res://scripts/bs_audio_dsp.gd")
const Voice = preload("res://scripts/bs_audio_voice.gd")
const Rig = preload("res://scripts/bs_audio_rig.gd")
const Sfx2 = preload("res://scripts/bs_audio_sfx2.gd")
const Sfx3 = preload("res://scripts/bs_audio_sfx3.gd")
const Sfx4 = preload("res://scripts/bs_audio_sfx4.gd")
const VoiceSynth = preload("res://scripts/audio_voice.gd")
const SR := 22050

const BASE_IDS := ["shot_pistol", "shot_heavy", "shot_flame", "shot_laser", "shot_rocket", "shot_spread", "enemy_shot",
	"boom_s", "boom_m", "boom_l", "goo_pop", "hit", "hurt", "death",
	"pickup", "crate_break", "captive_free", "thanks",
	"jump", "land", "splash", "veh_in", "veh_out", "engine_loop",
	"ui_move", "ui_ok", "ui_back", "coin", "oneup", "alarm", "boss_roar"]
static var IDS: Array = BASE_IDS + Sfx2.IDS + Sfx3.IDS + Sfx4.IDS

## id -> [max voices, min seconds between starts, pitch jitter, base dB]
const LIM := {
	"shot_pistol": [4, 0.04, 0.06, -3.0], "shot_heavy": [4, 0.035, 0.05, -4.0], "shot_flame": [2, 0.11, 0.05, -5.0],
	"shot_laser": [3, 0.06, 0.03, -6.0], "shot_rocket": [3, 0.08, 0.05, -4.0], "shot_spread": [3, 0.07, 0.04, -2.0],
	"enemy_shot": [4, 0.05, 0.08, -8.0], "boom_s": [4, 0.04, 0.1, -2.0], "boom_m": [3, 0.06, 0.08, 0.0],
	"boom_l": [2, 0.15, 0.05, 0.0], "goo_pop": [5, 0.03, 0.15, -3.0], "hit": [4, 0.03, 0.1, -8.0],
	"hurt": [2, 0.1, 0.05, -2.0], "death": [2, 0.2, 0.03, -1.0], "pickup": [2, 0.05, 0.0, -3.0],
	"crate_break": [3, 0.05, 0.08, -2.0], "captive_free": [1, 0.2, 0.0, -3.0], "thanks": [1, 0.3, 0.06, -1.0],
	"jump": [4, 0.05, 0.06, -9.0], "land": [4, 0.05, 0.08, -10.0], "splash": [3, 0.08, 0.1, -5.0],
	"veh_in": [2, 0.1, 0.02, -3.0], "veh_out": [2, 0.1, 0.02, -3.0], "engine_loop": [2, 0.2, 0.0, -8.0],
	"ui_move": [2, 0.03, 0.0, -8.0], "ui_ok": [2, 0.05, 0.0, -5.0], "ui_back": [2, 0.05, 0.0, -5.0],
	"coin": [3, 0.03, 0.0, -5.0], "oneup": [1, 0.3, 0.0, -2.0], "alarm": [1, 0.5, 0.0, -4.0], "boss_roar": [1, 0.4, 0.0, 0.0],
}

## Grotto friends' babble voices (Goober's audio_voice.gd syllable banks).
## friend_blip(id, ch) once per revealed character, or friend_babble(id, n) for a burst.
const FRIEND_VOICES := {
	"purl": {"f0": 210.0, "wave": "tri", "form": 1.05, "len": 0.1, "vib": 0.03, "contour": "hop", "breath": 0.12, "vowels": "oeau"},
	"pinch": {"f0": 300.0, "wave": "saw", "form": 1.25, "len": 0.06, "squawk": 0.3, "nasal": 0.3, "contour": "down", "cons": 0.7, "vowels": "eai"},
	"upperton": {"f0": 112.0, "wave": "saw", "form": 0.9, "len": 0.11, "creak": 0.25, "vib": 0.02, "contour": "down", "vowels": "oau"},
	"glimmer": {"f0": 390.0, "wave": "tri", "form": 1.3, "len": 0.07, "breath": 0.2, "vib": 0.04, "contour": "up", "vowels": "ioe", "vol": -2.0},
	"octavia": {"f0": 240.0, "wave": "tri", "form": 1.1, "len": 0.09, "vib": 0.05, "vrate": 7.0, "contour": "sing", "vowels": "oau"},
	"chuckles": {"f0": 160.0, "wave": "square", "form": 1.0, "len": 0.07, "robot": 0.8, "contour": "flat", "vowels": "eao"},
	"pip": {"f0": 520.0, "wave": "tri", "form": 1.4, "len": 0.055, "jit": 4.0, "contour": "up", "vowels": "iea"},
	"wobbles": {"f0": 440.0, "wave": "saw", "form": 1.35, "len": 0.06, "vib": 0.06, "vrate": 9.0, "contour": "hop", "vowels": "ooa"},
	"parsnip": {"f0": 170.0, "wave": "saw", "form": 0.95, "len": 0.1, "nasal": 0.4, "contour": "down", "vowels": "eao"},
	"sock": {"f0": 260.0, "wave": "tri", "form": 1.1, "len": 0.12, "breath": 0.25, "vib": 0.03, "contour": "down", "vowels": "ou"},
	"lunelle": {"f0": 330.0, "wave": "tri", "form": 1.15, "len": 0.12, "vib": 0.04, "breath": 0.15, "contour": "sing", "vowels": "aoe"},
	"regolith": {"f0": 180.0, "wave": "saw", "form": 1.0, "len": 0.13, "creak": 0.35, "vib": 0.04, "vrate": 5.0, "contour": "hop", "vowels": "oae"},
	"ping": {"f0": 400.0, "wave": "square", "form": 1.2, "len": 0.05, "robot": 0.4, "jit": 5.0, "contour": "up", "vowels": "aei"},
	"drizzle": {"f0": 250.0, "wave": "tri", "form": 1.1, "len": 0.09, "breath": 0.08, "contour": "hop", "vowels": "eao"},
	"peekaboo": {"f0": 470.0, "wave": "tri", "form": 1.35, "len": 0.05, "breath": 0.3, "contour": "up", "vowels": "ie", "vol": -3.0},
}

## GROTTO's voice styles (Grotto.VOICES {style, pitch}) for friend_talk().
const TALK_STYLES := {
	"warble": {"f0": 230.0, "wave": "tri", "form": 1.05, "len": 0.1, "vib": 0.06, "vrate": 7.5, "contour": "hop", "vowels": "oeau"},
	"squeak": {"f0": 420.0, "wave": "saw", "form": 1.35, "len": 0.055, "squawk": 0.2, "jit": 4.0, "contour": "up", "vowels": "iea"},
	"beep": {"f0": 300.0, "wave": "square", "form": 1.1, "len": 0.06, "robot": 0.8, "contour": "flat", "vowels": "eao"},
	"deep": {"f0": 105.0, "wave": "saw", "form": 0.85, "len": 0.13, "creak": 0.3, "contour": "down", "vowels": "oau"},
	"bubbly": {"f0": 340.0, "wave": "tri", "form": 1.25, "len": 0.065, "vib": 0.05, "vrate": 10.0, "breath": 0.1, "contour": "hop", "vowels": "ooe"},
	"whisper": {"f0": 260.0, "wave": "tri", "form": 1.15, "len": 0.08, "breath": 0.45, "contour": "down", "vowels": "ie", "vol": -3.0},
	"posh": {"f0": 150.0, "wave": "saw", "form": 0.95, "len": 0.12, "vib": 0.02, "nasal": 0.25, "contour": "down", "vowels": "oa"},
	"sing": {"f0": 300.0, "wave": "tri", "form": 1.15, "len": 0.12, "vib": 0.05, "breath": 0.12, "contour": "sing", "vowels": "aoe"},
}

static var _cache := {}        # id -> AudioStreamWAV (one-shot)
static var _banks := {}        # friend id -> VoiceSynth bank
static var _loop_cache := {}   # id -> looping AudioStreamWAV
static var _pending := {}      # built on the worker, not merged yet
static var _mx := Mutex.new()
static var _task := -1
static var _stop_bg := false
var _last := {}                # id -> time of last start
var _rig: Node = null


func _init() -> void:
	warm()   # starts the background build right away


## Builds the sounds on a worker thread (started by the first call); call it once a
## frame until it returns false (everything built). Sounds asked for before then are
## built on the spot.
func warm() -> bool:
	if _cache.size() >= IDS.size():
		return false
	if _task == -1:
		var missing: Array = []
		for id in IDS:
			if not _cache.has(id):
				missing.append(id)
		_task = WorkerThreadPool.add_task(Callable(load("res://scripts/bs_sfx.gd"), "_bg").bind(missing), false, "bs sfx")
		return true
	if WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_merge()
	return _cache.size() < IDS.size()


static func _bg(list: Array) -> void:
	for id in list:
		if _stop_bg:
			return
		var w := build(str(id))
		if w == null:
			continue
		_mx.lock()
		_pending[id] = w
		_mx.unlock()
	for f in FRIEND_VOICES.keys() + TALK_STYLES.keys().map(func(k): return "style:" + str(k)):
		if _stop_bg:
			return
		_mx.lock()
		var have := _banks.has(f)
		_mx.unlock()
		if not have:
			var bank := _make_bank(str(f))
			_mx.lock()
			if not _banks.has(f):
				_banks[f] = bank
			_mx.unlock()


static func _merge() -> void:
	_mx.lock()
	for k in _pending:
		if not _cache.has(k):
			_cache[k] = _pending[k]
	_pending.clear()
	_mx.unlock()


## Waits for the background build (the rig calls this when BIOSLOP closes).
static func finish_bg() -> void:
	if _task != -1:
		_stop_bg = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_stop_bg = false
		_merge()


static func _lim(id: String) -> Array:
	if LIM.has(id):
		return LIM[id]
	if Sfx3.LIM.has(id):
		return Sfx3.LIM[id]
	if Sfx4.LIM.has(id):
		return Sfx4.LIM[id]
	return Sfx2.LIM.get(id, [3, 0.05, 0.05, -4.0])


func has(id: String) -> bool:
	return id in IDS


static func stream(id: String) -> AudioStreamWAV:
	if not _cache.has(id):
		_merge()
		if not _cache.has(id):
			_cache[id] = build(id)
	return _cache[id]


func play(id: String, db: float = 0.0) -> void:
	_play(id, db, "BS_SFX")


func play_at(id: String, pos: Vector3, db: float = 0.0) -> void:
	var bus := "BS_SFX"
	var x := _screen_x(pos)   # -1 .. 1, or NAN when unknown
	if not is_nan(x):
		bus = _pan_bus(x)
		if absf(x) > 1.1:
			db -= minf(9.0, (absf(x) - 1.1) * 12.0)   # off screen: quieter
	_play(id, db, bus)


## owner: the loop stops by itself when that node leaves the tree (so a freed toy or
## airship can't leave a hum running). pos: pan/attenuate like play_at (update it with
## loop_at(key, pos) as the thing moves).
func start_loop(id: String, key: String, db: float = 0.0, owner: Node = null, pos = null) -> void:
	var r := _get_rig()
	if r == null or not r.is_inside_tree():
		return
	if owner != null:
		r.loop_owner[key] = owner
	r.loop_db[key] = float(_lim(id)[3]) + db
	if not _loop_cache.has(id):
		_loop_cache[id] = _make_loop(stream(id))
	var p: AudioStreamPlayer = r.loop_player(key)
	if p.playing and p.stream == _loop_cache[id]:
		return
	p.stream = _loop_cache[id]
	p.volume_db = float(_lim(id)[3]) + db
	p.pitch_scale = 1.0
	if pos is Vector3:
		loop_at(key, pos)
	p.play()


## Pans / attenuates a running loop by a world position (call as its source moves).
func loop_at(key: String, pos: Vector3) -> void:
	var r := _find_rig()
	if r == null or not r.loops.has(key) or not is_instance_valid(r.loops[key]):
		return
	var p: AudioStreamPlayer = r.loops[key]
	var x := _screen_x(pos)
	var bus := "BS_SFX"
	var att := 0.0
	if not is_nan(x):
		bus = _pan_bus(x)
		if absf(x) > 1.05:
			att = minf(24.0, (absf(x) - 1.05) * 20.0)
	if p.bus != bus:
		p.bus = bus
	p.volume_db = float(r.loop_db.get(key, -8.0)) - att


static func _pan_bus(x: float) -> String:
	if x < -0.55:
		return "BS_SFX_L2"
	if x < -0.18:
		return "BS_SFX_L1"
	if x > 0.55:
		return "BS_SFX_R2"
	if x > 0.18:
		return "BS_SFX_R1"
	return "BS_SFX"


## One babble syllable in a grotto friend's voice. Call it per revealed character
## (spaces / punctuation are skipped; "?" lifts, "!" punches) or just now and then.
func friend_blip(friend: String, ch: String = "") -> void:
	if ch != "" and ch != "?" and ch != "!" and not (ch.to_lower() in "abcdefghijklmnopqrstuvwxyz0123456789"):
		return
	var r := _get_rig()
	if r == null or not r.is_inside_tree():
		return
	var b := bank(friend)
	var p: Dictionary = b["p"]
	var now := float(r.chat_clock)
	if now - float(r.chat_last) < float(p["len"]) * 0.92:
		return
	r.chat_last = now
	var syl: Array = b["syl"]
	var semis := randf_range(-1.0, 1.0) * float(p["jit"]) * 0.5
	if str(p["contour"]) == "sing":
		semis = float([0, 2, 4, 7, 9, 12, -3][randi() % 7]) * 0.5
	if ch == "?":
		semis = 5.0
	elif ch == "!":
		semis += 2.5
	r.chat.stream = syl[randi() % syl.size()]
	r.chat.pitch_scale = pow(2.0, semis / 12.0)
	r.chat.volume_db = float(p["vol"]) - 4.0
	r.chat.play()


## A burst of n syllables (e.g. when a speech bubble pops up all at once).
func friend_babble(friend: String, n: int = 6) -> void:
	var r := _get_rig()
	if r == null or not r.is_inside_tree():
		return
	var b := bank(friend)
	var p: Dictionary = b["p"]
	var syl: Array = b["syl"]
	var gap := float(p["len"]) * 1.15
	var now := float(r.chat_clock)
	r.chat_q.clear()
	for i in n:
		var semis := randf_range(-1.0, 1.0) * float(p["jit"]) * 0.5 + sin(i * 0.9) * float(p["jit"]) * 0.35 - i * 0.1
		if str(p["contour"]) == "sing":
			semis = float([0, 2, 4, 7, 9, 12, -3][randi() % 7]) * 0.5
		r.chat_q.append([now + i * gap, syl[randi() % syl.size()], pow(2.0, semis / 12.0), float(p["vol"]) - 4.0])


## GROTTO calls this once per speech line with Grotto.VOICES[id] = {style, pitch}:
## a short gibberish burst in that style (pitch 0.5 low .. 2.0 high).
func friend_talk(voice: Dictionary, n: int = 7) -> void:
	var st := str(voice.get("style", "warble"))
	if not TALK_STYLES.has(st):
		st = "warble"
	var pitch := clampf(float(voice.get("pitch", 1.0)), 0.5, 2.0)
	friend_babble("style:" + st, n)
	var r := _find_rig()
	if r != null:
		for c in r.chat_q:
			c[2] = float(c[2]) * pitch


static func bank(friend: String) -> Dictionary:
	_mx.lock()
	var b: Dictionary = _banks.get(friend, {})
	_mx.unlock()
	if b.is_empty():
		b = _make_bank(friend)
		_mx.lock()
		_banks[friend] = b
		_mx.unlock()
	return b


static func _make_bank(friend: String) -> Dictionary:
	var prof: Dictionary = FRIEND_VOICES.get(friend, TALK_STYLES.get(friend.trim_prefix("style:"), {}) if friend.begins_with("style:") else {})
	if prof.is_empty():
		var h := absi(hash(friend))
		prof = {"f0": 180.0 + float(h % 260), "wave": ["tri", "saw", "square"][h % 3], "form": 1.0 + float(h % 30) / 100.0,
			"len": 0.06 + float(h % 5) * 0.012, "contour": ["hop", "up", "down", "sing"][h % 4], "vowels": "aeo"}
	return VoiceSynth.build_bank(prof, hash(friend) & 0xffff)


func loop_pitch(key: String, pitch: float, db: float = INF) -> void:
	var r := _get_rig()
	if r == null or not r.loops.has(key):
		return
	var p: AudioStreamPlayer = r.loops[key]
	if is_instance_valid(p):
		p.pitch_scale = clampf(pitch, 0.3, 3.0)
		if db != INF:
			p.volume_db = db


func stop_loop(key: String) -> void:
	var r := _find_rig()
	if r == null or not r.loops.has(key):
		return
	var p: AudioStreamPlayer = r.loops[key]
	if is_instance_valid(p):
		p.stop()
	r.loop_owner.erase(key)


func stop_all_loops() -> void:
	var r := _find_rig()
	if r == null:
		return
	for k in r.loops:
		if is_instance_valid(r.loops[k]):
			r.loops[k].stop()


## The live rig, or null: stopping a sound never creates one (a rig made
## during scene teardown would add_child to a busy parent).
func _find_rig() -> Node:
	if _rig != null and is_instance_valid(_rig) and not _rig.is_queued_for_deletion():
		return _rig
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var r := tree.get_first_node_in_group("bs_audio_rig")
	if r != null and is_instance_valid(r) and not r.is_queued_for_deletion():
		return r
	return null


func _get_rig() -> Node:
	if _rig == null or not is_instance_valid(_rig) or _rig.is_queued_for_deletion():
		_rig = Rig.find_or_make()
		if _rig != null and _rig.get("sfx_ctl") == null:
			_rig.sfx_ctl = self
	return _rig


# ------------------------------------------------------------------ self-wired hooks
## AUDIO listens to bs_main's hook signal for sounds no owner has to call:
##   "sling"     -> sling_twang + sling_wheee (the straggler slingshot)
##   "wall_jump" -> walljump_kick
## and polls each hero's `wall_sliding` for the wall_slide scrape.
var _hooked: Node = null


## Called every frame by the rig.
func _tick(_delta: float) -> void:
	var r := _find_rig()
	if r == null:
		return
	var m := r.get_tree().get_first_node_in_group("bs_main")
	if m == null:
		return
	if _hooked != m and m.has_signal("hook"):
		_hooked = m
		m.connect("hook", _on_hook)
	var pl = m.get("players")
	if pl is Array:
		for p in pl:
			if is_instance_valid(p) and bool(p.get("wall_sliding")):
				play_at("wall_slide", (p as Node3D).global_position)


func _on_hook(hname: String, data: Dictionary) -> void:
	match hname:
		"sling":
			var who = data.get("player", data.get("p", null))
			var at = (who as Node3D).global_position if who is Node3D else null
			if at is Vector3:
				play_at("sling_twang", at)
				play_at("sling_wheee", at)
			else:
				play("sling_twang")
				play("sling_wheee")
		"wall_jump":
			var pos = data.get("pos", null)
			if pos is Vector3:
				play_at("walljump_kick", pos)
			else:
				play("walljump_kick")


func _play(id: String, db: float, bus: String) -> void:
	if not id in IDS:
		return
	var r := _get_rig()
	if r == null or not r.is_inside_tree():
		return
	var lim: Array = _lim(id)
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(id, -10.0)) < float(lim[1]):
		return
	_last[id] = now
	var live: Array = r.voices_of(id)
	if live.size() >= int(lim[0]):
		r.sfx_players[live[0]].stop()   # steal this id's oldest voice
		live.remove_at(0)
	var p: AudioStreamPlayer = r.grab(id)
	p.stream = stream(id)
	p.bus = bus
	p.pitch_scale = 1.0 + randf_range(-float(lim[2]), float(lim[2]))
	p.volume_db = float(lim[3]) + db - 1.5 * live.size()
	p.play()


func _screen_x(pos: Vector3) -> float:
	var r := _get_rig()
	if r == null or not r.is_inside_tree():
		return NAN
	var cam: Camera3D = null
	var m := r.get_tree().get_first_node_in_group("bs_main")
	if m != null:
		var c = m.get("cam")
		if c is Camera3D:
			cam = c
		elif c is Node and (c as Node).get("camera") is Camera3D:
			cam = (c as Node).get("camera")
	if cam == null:
		cam = r.get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return NAN
	if cam.is_position_behind(pos):
		return 0.0
	var vs := cam.get_viewport().get_visible_rect().size
	if vs.x <= 0.0:
		return NAN
	return cam.unproject_position(pos).x / vs.x * 2.0 - 1.0


## Makes a seamless looping copy of a one-shot (engine_loop is built periodic already).
static func _make_loop(w: AudioStreamWAV) -> AudioStreamWAV:
	var l := w.duplicate() as AudioStreamWAV
	l.loop_mode = AudioStreamWAV.LOOP_FORWARD
	l.loop_begin = 0
	l.loop_end = l.data.size() / 2
	return l


# ------------------------------------------------------------------ synthesis

static func build(id: String) -> AudioStreamWAV:
	if id in Sfx2.IDS:
		return Sfx2.build(id)
	if id in Sfx3.IDS:
		return Sfx3.build(id)
	if id in Sfx4.IDS:
		return Sfx4.build(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bs_" + id)
	var b := PackedFloat32Array()
	var pk := 0.85
	match id:
		"shot_pistol":
			b = D.buf(0.17)
			D.osc(b, 0.0, 0.12, 1500.0, 360.0, 0.32, "sq", 0.001, 1.5)
			D.osc(b, 0.0, 0.12, 1500.0, 360.0, 0.35, "tri", 0.001, 1.3)
			D.osc(b, 0.0, 0.09, 230.0, 70.0, 0.8, "sin", 0.001, 2.0)
			D.noise(b, 0.0, 0.03, 0.5, 7000.0, 2500.0, rng, 0.0, 2.0)
			D.lp(b, 4200.0)
			D.drive(b, 1.6)
		"shot_heavy":
			b = D.buf(0.14)
			D.noise(b, 0.0, 0.012, 0.7, 10000.0, 6000.0, rng, 2000.0, 1.0)
			D.noise(b, 0.0, 0.08, 1.0, 4200.0, 800.0, rng, 0.0, 2.0)
			D.osc(b, 0.0, 0.12, 135.0, 46.0, 1.1, "sin", 0.001, 1.6)
			D.osc(b, 0.0, 0.05, 260.0, 120.0, 0.35, "saw", 0.001, 2.0)
			D.drive(b, 2.6)
			D.lp(b, 7000.0)
			pk = 0.8
		"shot_flame":
			b = D.buf(0.6)
			D.noise(b, 0.0, 0.58, 1.0, 500.0, 2400.0, rng, 180.0, 1.4, 0.035)
			D.noise(b, 0.02, 0.5, 0.6, 3500.0, 1200.0, rng, 900.0, 1.8, 0.02)
			D.osc(b, 0.0, 0.55, 72.0, 52.0, 0.35, "saw", 0.03, 1.0, 0.06, 23.0)
			D.crackle(b, 0.05, 0.45, 16, 0.3, rng)
			D.lp(b, 3600.0)
			D.drive(b, 1.8)
			pk = 0.78
		"shot_laser":
			b = D.buf(0.34)
			D.osc(b, 0.0, 0.26, 2500.0, 700.0, 0.4, "saw", 0.001, 1.2, 0.05, 42.0)
			D.osc(b, 0.0, 0.32, 1250.0, 610.0, 0.45, "sin", 0.002, 1.0, 0.02, 31.0)
			D.osc(b, 0.0, 0.32, 222.0, 196.0, 0.18, "sq", 0.01, 0.8)
			D.lp(b, 5200.0)
			pk = 0.75
		"shot_rocket":
			b = D.buf(0.8)
			D.osc(b, 0.0, 0.13, 150.0, 55.0, 0.9, "sin", 0.001, 2.0)
			D.noise(b, 0.0, 0.05, 0.6, 6000.0, 2000.0, rng, 0.0, 2.0)
			D.noise(b, 0.02, 0.75, 0.8, 700.0, 4800.0, rng, 300.0, 1.3, 0.06)
			D.osc(b, 0.05, 0.65, 480.0, 1500.0, 0.13, "sin", 0.1, 1.0)
			D.crackle(b, 0.1, 0.6, 10, 0.25, rng)
			D.drive(b, 1.5)
			pk = 0.8
		"shot_spread":
			b = D.buf(0.5)
			D.noise(b, 0.0, 0.05, 1.0, 10000.0, 3000.0, rng, 0.0, 1.5)
			D.noise(b, 0.0, 0.42, 0.9, 3200.0, 250.0, rng, 0.0, 2.2)
			D.osc(b, 0.0, 0.32, 96.0, 36.0, 1.2, "sin", 0.001, 1.8)
			D.osc(b, 0.0, 0.1, 190.0, 70.0, 0.4, "saw", 0.001, 2.0)
			D.drive(b, 3.0)
			D.lp(b, 7500.0)
			pk = 0.85
		"enemy_shot":
			b = D.buf(0.19)
			D.osc(b, 0.0, 0.16, 720.0, 260.0, 0.7, "sin", 0.002, 1.2, 0.09, 26.0)
			D.osc(b, 0.0, 0.08, 1440.0, 520.0, 0.22, "tri", 0.002, 1.5)
			pk = 0.7
		"boom_s":
			b = _boom(0.65, 0.6, rng)
		"boom_m":
			b = _boom(1.25, 1.0, rng)
		"boom_l":
			b = _boom(2.3, 1.7, rng)
			pk = 0.88
		"goo_pop":
			b = D.buf(0.38)
			D.osc(b, 0.0, 0.07, 170.0, 900.0, 0.8, "sin", 0.002, 0.5)
			D.osc(b, 0.06, 0.13, 880.0, 290.0, 0.5, "sin", 0.002, 1.0)
			D.noise(b, 0.02, 0.22, 0.7, 1800.0, 280.0, rng, 0.0, 2.0)
			D.osc(b, 0.15, 0.05, 420.0, 1300.0, 0.32, "sin", 0.002, 1.0)
			D.osc(b, 0.22, 0.05, 520.0, 1600.0, 0.22, "sin", 0.002, 1.0)
			D.lp(b, 5000.0)
			pk = 0.8
		"hit":
			b = D.buf(0.1)
			D.noise(b, 0.0, 0.045, 0.8, 6000.0, 1500.0, rng, 0.0, 2.0)
			D.osc(b, 0.0, 0.05, 900.0, 420.0, 0.3, "sq", 0.001, 2.0)
			D.osc(b, 0.0, 0.07, 210.0, 90.0, 0.6, "sin", 0.001, 2.0)
		"hurt":
			b = D.buf(0.42)
			D.osc(b, 0.0, 0.28, 720.0, 240.0, 0.4, "sq", 0.002, 1.0, 0.06, 18.0)
			D.osc(b, 0.0, 0.22, 310.0, 120.0, 0.5, "sin", 0.002, 1.0)
			D.noise(b, 0.0, 0.05, 0.5, 5000.0, 1500.0, rng, 0.0, 2.0)
			D.lp(b, 5000.0)
		"death":
			b = D.buf(1.15)
			D.osc(b, 0.0, 0.8, 1400.0, 170.0, 0.5, "sin", 0.01, 0.4, 0.035, 7.0)
			D.osc(b, 0.0, 0.8, 2800.0, 340.0, 0.08, "tri", 0.01, 0.6, 0.035, 7.0)
			D.osc(b, 0.82, 0.14, 520.0, 190.0, 0.7, "sin", 0.001, 1.5)
			D.noise(b, 0.82, 0.06, 0.5, 4000.0, 1000.0, rng, 0.0, 2.0)
			D.osc(b, 0.9, 0.22, 2093.0, 2093.0, 0.12, "tri", 0.002, 2.0)
			D.osc(b, 0.96, 0.18, 2637.0, 2637.0, 0.1, "tri", 0.002, 2.0)
		"pickup":
			b = D.buf(0.5)
			D.osc(b, 0.0, 0.09, 1319.0, 1319.0, 0.35, "sq", 0.002, 1.0)
			D.osc(b, 0.0, 0.09, 1319.0, 1319.0, 0.3, "sin", 0.002, 1.0)
			D.osc(b, 0.07, 0.4, 1976.0, 1976.0, 0.35, "sq", 0.002, 1.6)
			D.osc(b, 0.07, 0.4, 3952.0, 3952.0, 0.12, "sin", 0.002, 2.0)
			D.osc(b, 0.07, 0.4, 1976.0, 1976.0, 0.3, "sin", 0.002, 1.4)
			D.lp(b, 7000.0)
			pk = 0.7
		"crate_break":
			b = D.buf(0.55)
			for j in 5:
				var t := rng.randf_range(0.0, 0.16)
				D.noise(b, t, 0.12, rng.randf_range(0.5, 0.9), 3200.0, 450.0, rng, 0.0, 2.0)
			for f in [330.0, 415.0, 262.0, 520.0]:
				D.osc(b, rng.randf_range(0.0, 0.12), 0.09, f, f * 0.8, 0.45, "tri", 0.001, 3.0)
			D.osc(b, 0.0, 0.1, 140.0, 60.0, 0.7, "sin", 0.001, 2.0)
			D.crackle(b, 0.08, 0.4, 10, 0.3, rng)
			D.drive(b, 1.6)
		"captive_free":
			b = D.buf(1.0)
			var notes := [1047.0, 1319.0, 1568.0, 1760.0, 2093.0]
			for j in notes.size():
				var dur := 0.09 if j < notes.size() - 1 else 0.55
				D.osc(b, j * 0.075, dur, notes[j], notes[j], 0.3, "sq", 0.002, 1.2 if j < notes.size() - 1 else 0.8, 0.0 if j < notes.size() - 1 else 0.012, 6.0)
				D.osc(b, j * 0.075, dur, notes[j] * 0.5, notes[j] * 0.5, 0.25, "tri", 0.002, 1.0)
			D.osc(b, 0.35, 0.5, 4186.0, 4186.0, 0.06, "sin", 0.002, 2.0)
			D.lp(b, 7000.0)
			pk = 0.7
		"thanks":
			b = Voice.speak("TANK yoo!", {"f0": 360.0, "form": 1.4, "speed": 1.5, "rev": 0.08, "size": 0.4, "tail": 0.3,
				"bend": 1.7, "vib": 0.03, "breath": 0.04})
			pk = 0.8
		"jump":
			b = D.buf(0.18)
			D.osc(b, 0.0, 0.14, 250.0, 640.0, 0.35, "sq", 0.002, 1.0)
			D.osc(b, 0.0, 0.14, 250.0, 640.0, 0.4, "sin", 0.002, 1.0)
			D.lp(b, 4000.0)
			pk = 0.6
		"land":
			b = D.buf(0.16)
			D.osc(b, 0.0, 0.12, 140.0, 55.0, 0.9, "sin", 0.001, 2.0)
			D.noise(b, 0.0, 0.07, 0.45, 1300.0, 300.0, rng, 0.0, 2.0)
			pk = 0.65
		"splash":
			b = D.buf(0.65)
			D.noise(b, 0.0, 0.55, 0.9, 4200.0, 700.0, rng, 300.0, 1.4, 0.008)
			for j in 7:
				var f := rng.randf_range(400.0, 1100.0)
				D.osc(b, rng.randf_range(0.05, 0.5), 0.05, f, f * 2.2, 0.22, "sin", 0.002, 1.0)
			pk = 0.75
		"veh_in":
			b = D.buf(0.55)
			D.osc(b, 0.0, 0.08, 170.0, 90.0, 0.8, "sin", 0.001, 2.0)
			D.noise(b, 0.0, 0.04, 0.5, 2600.0, 900.0, rng, 0.0, 2.0)
			D.osc(b, 0.08, 0.42, 55.0, 150.0, 0.4, "saw", 0.02, 0.6, 0.05, 19.0)
			D.lp(b, 1800.0)
			D.drive(b, 1.5)
		"veh_out":
			b = D.buf(0.45)
			D.osc(b, 0.0, 0.07, 210.0, 110.0, 0.7, "sin", 0.001, 2.0)
			D.noise(b, 0.02, 0.38, 0.5, 8000.0, 3000.0, rng, 2000.0, 1.2, 0.01)
			D.osc(b, 0.05, 0.3, 140.0, 50.0, 0.3, "saw", 0.01, 1.0)
			D.lp(b, 6000.0)
		"engine_loop":
			b = _engine(rng)
			pk = 0.7
		"ui_move":
			b = D.buf(0.05)
			D.osc(b, 0.0, 0.04, 1800.0, 1800.0, 0.3, "sq", 0.001, 2.0)
			D.lp(b, 5000.0)
			pk = 0.5
		"ui_ok":
			b = D.buf(0.2)
			D.osc(b, 0.0, 0.06, 880.0, 880.0, 0.3, "sq", 0.001, 1.0)
			D.osc(b, 0.06, 0.12, 1320.0, 1320.0, 0.3, "sq", 0.001, 1.5)
			D.lp(b, 5000.0)
			pk = 0.55
		"ui_back":
			b = D.buf(0.18)
			D.osc(b, 0.0, 0.06, 1100.0, 1100.0, 0.3, "sq", 0.001, 1.0)
			D.osc(b, 0.06, 0.11, 660.0, 660.0, 0.3, "sq", 0.001, 1.5)
			D.lp(b, 5000.0)
			pk = 0.55
		"coin":
			b = D.buf(0.5)
			D.osc(b, 0.0, 0.06, 1568.0, 1568.0, 0.3, "sq", 0.001, 0.5)
			D.osc(b, 0.055, 0.42, 2349.0, 2349.0, 0.3, "sq", 0.001, 2.0)
			D.lp(b, 7000.0)
			pk = 0.6
		"oneup":
			b = D.buf(0.9)
			var up := [784.0, 1047.0, 1319.0, 1047.0, 1319.0, 1568.0, 2093.0]
			for j in up.size():
				var last := j == up.size() - 1
				D.osc(b, j * 0.07, 0.35 if last else 0.08, up[j], up[j], 0.3, "sq", 0.002, 1.5 if last else 0.6, 0.015 if last else 0.0, 7.0)
				D.osc(b, j * 0.07, 0.35 if last else 0.08, up[j] * 2.0, up[j] * 2.0, 0.08, "sin", 0.002, 1.5)
			D.lp(b, 7000.0)
			pk = 0.7
		"alarm":
			b = D.buf(1.3)
			for j in 2:
				D.osc(b, j * 0.62, 0.56, 380.0, 780.0, 0.45, "saw", 0.02, 0.3)
				D.osc(b, j * 0.62, 0.56, 384.0, 786.0, 0.3, "sq", 0.02, 0.3)
			D.drive(b, 2.0)
			D.lp(b, 3000.0)
			pk = 0.65
		"boss_roar":
			b = D.buf(2.0)
			D.osc(b, 0.0, 1.8, 94.0, 52.0, 0.7, "saw", 0.15, 0.8, 0.09, 31.0)
			D.osc(b, 0.0, 1.8, 141.0, 79.0, 0.45, "saw", 0.12, 0.8, 0.11, 27.0)
			D.osc(b, 0.0, 1.8, 47.0, 28.0, 0.6, "sin", 0.1, 0.9)
			D.noise(b, 0.0, 1.8, 0.55, 2600.0, 380.0, rng, 0.0, 1.0, 0.1)
			D.drive(b, 3.0)
			D.lp(b, 2300.0)
			b = D.reverb(b, 0.25, 0.9, 0.6)
			pk = 0.85
		_:
			b = D.buf(0.1)
			D.osc(b, 0.0, 0.08, 600.0, 400.0, 0.4, "sq")
	if id != "engine_loop":
		D.edges(b, 0.001, 0.015)
	return D.to_wav(b, pk, false)


## A meaty, layered explosion: crack, body, rumble, sub drop, debris, and a short room.
static func _boom(dur: float, size: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := D.buf(dur)
	D.noise(b, 0.0, 0.035, 1.0, 11000.0, 4000.0, rng, 0.0, 1.5)
	D.noise(b, 0.0, dur * 0.6, 1.0, 3600.0, 220.0, rng, 0.0, 1.6, 0.003)
	D.noise(b, 0.0, dur, 0.75, 600.0, 70.0, rng, 0.0, 1.2, 0.012)
	D.osc(b, 0.0, dur * 0.75, 75.0 - 10.0 * size, 24.0, 1.3, "sin", 0.002, 1.5)
	D.crackle(b, 0.06, dur * 0.8, int(8 * size), 0.3, rng)
	if size > 1.2:
		D.noise(b, 0.18, dur * 0.5, 0.7, 2200.0, 150.0, rng, 0.0, 1.5, 0.01)
		D.osc(b, 0.18, dur * 0.5, 55.0, 26.0, 0.8, "sin", 0.004, 1.5)
	D.drive(b, 2.2)
	b = D.reverb(b, 0.18, 0.7, 0.35 * size)
	return b


## A one-second, seamlessly looping motor putter (46 Hz, 23 Hz chug, crossfaded noise).
## Everything is periodic over 1 s; two periods are filtered and the second is kept, so
## the filter state matches across the loop point.
static func _engine(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := SR
	var nz := D.buf(1.1)
	D.noise(nz, 0.0, 1.1, 0.35, 900.0, 900.0, rng, 80.0, 0.0, 0.001)
	var xf := int(0.1 * SR)
	var loopn := PackedFloat32Array()
	loopn.resize(n)
	for k in n:
		loopn[k] = nz[k] if k >= xf else lerpf(nz[n + k], nz[k], float(k) / xf)
	var two := PackedFloat32Array()
	two.resize(2 * n)
	for k in 2 * n:
		var t := float(k % n) / SR
		var x := (2.0 * fmod(46.0 * t, 1.0) - 1.0) * 0.6 + (2.0 * fmod(92.0 * t, 1.0) - 1.0) * 0.25 + sin(TAU * 23.0 * t) * 0.35
		var chug := 0.65 + 0.35 * sin(TAU * 23.0 * t)
		two[k] = (x + loopn[k % n]) * chug
	D.lp(two, 1400.0)
	var b := two.slice(n, 2 * n)
	D.drive(b, 1.6)
	return b
