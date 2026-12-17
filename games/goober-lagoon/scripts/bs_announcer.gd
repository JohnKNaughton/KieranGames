extends RefCounted
## BIOSLOP's big booming arcade announcer: a deep, theatrical formant voice with a baked
## hall reverb (bs_audio_voice.gd). One line at a time: say() cuts off the previous line.
## While he talks, BIOSLOP's music ducks (through the shared audio rig, lifted when the line ends).
##
##   var ann = load("res://scripts/bs_announcer.gd").new()
##   ann.say("heavy")          "HEAVY SLOPPER!"
##   ann.say("hero_granny")    unknown hero ids are read from the id itself
##   while ann.warm(): ...     builds one line per call (each ~0.1 s of CPU)

const Voice = preload("res://scripts/bs_audio_voice.gd")
const D = preload("res://scripts/bs_audio_dsp.gd")
const Rig = preload("res://scripts/bs_audio_rig.gd")

## Phonetic spellings (see bs_audio_voice.gd). UPPER = stressed, "|" = dramatic pause.
const LINES := {
	"heavy": "HEH vee | SLOP per!",
	"flame": "FLAYM | SKWIR ter!",
	"laser": "LAY zer | NOO dul!",
	"rocket": "ROK it | PALZ!",
	"spread": "SKAT ter | BLAS ter!",
	"goo": "GOO | gre NAYD!",
	"mission_start": "MI shun | START!",
	"mission_complete": "MI shun | kom PLEET!",
	"continue": "kon TIN yoo?",
	"game_over": "GAYM | OH ver",
	"ready": "REH dee",
	"go": "GOH!",
	"oneup": "WUN | UP!",
	"boss": "WOR ning | BIG | BOSS!",
	"hero_brassie": "BRASS ee!",
	"hero_granny": "GRAN nee!",
	"hero_zip": "ZIP!",
	"hero_nines": "NAYNZ!",
	"hero_blorb": "BLORB!",
	"hero_moonpie": "MOON pie!",
	"hero_sprout": "SPROWT!",
	"hero_broc": "BROK!",
	"hero_wren": "REN!",
	"hero_momo": "MOH moh!",
	"hero_pip": "PIP!",
	"hero_rudder": "OLD | RUD der!",
	"hero_golden_intern": "GOHL den | IN tern!",
	"hero_slop_baron": "SLOP | BA ron!",
	"hero_slopling": "SLOP ling!",
	# MADAME MUNCH (the true boss): a warm, booming lunch-lady voice (MUNCH_OPTS)
	"munch_intro": "LUNCH | iz | SER ved!",
	"munch_order": "OR der | UP!",
	"munch_specials": "TOO dayz | SPESH ulz!",
	"munch_sniff": "SNIF snif | MMM?",
	"munch_seconds": "HOO wants | SEK ondz?",
	"munch_lastcall": "LAST | KAWL!",
	"munch_laugh": "ho ho | HOH!",
	"munch_hurt": "OOF!",
	"munch_defeat": "GOHLD | STARZ | for EV ree | WUN!",
}
const MUNCH_OPTS := {"f0": 175.0, "form": 1.1, "sub": 0.15, "rev": 0.25, "size": 0.9, "tail": 1.0, "drive": 1.2,
	"speed": 0.9, "vib": 0.03, "breath": 0.05, "bend": 1.4}
const OPTS := {"f0": 80.0, "form": 0.9, "sub": 0.35, "rev": 0.32, "size": 1.25, "tail": 1.5, "drive": 1.4,
	"speed": 0.95, "vib": 0.012, "breath": 0.03}

static var _cache := {}
static var _pending := {}
static var _mx := Mutex.new()
static var _task := -1
static var _stop_bg := false
var _music = null


func ids() -> Array:
	return LINES.keys()


## Kept for compatibility: ducking goes through the shared rig, so this isn't needed.
func set_music(m) -> void:
	_music = m


func _init() -> void:
	warm()


## Builds every line on a worker thread (started by the first call / construction);
## returns false once all are built. A line asked for before then is built on the spot.
func warm() -> bool:
	if _all_built():
		return false
	if _task == -1:
		var missing: Array = []
		for id in LINES:
			if not _cache.has(id):
				missing.append(id)
		_task = WorkerThreadPool.add_task(Callable(load("res://scripts/bs_announcer.gd"), "_bg").bind(missing), false, "bs announcer")
		return true
	if WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_merge()
	return not _all_built()


static func _all_built() -> bool:
	for id in LINES:
		if not _cache.has(id):
			return false
	return true


static func _bg(list: Array) -> void:
	for id in list:
		if _stop_bg:
			return
		var w := build(str(id))
		_mx.lock()
		_pending[id] = w
		_mx.unlock()


static func _merge() -> void:
	_mx.lock()
	for k in _pending:
		if not _cache.has(k):
			_cache[k] = _pending[k]
	_pending.clear()
	_mx.unlock()


static func finish_bg() -> void:
	if _task != -1:
		_stop_bg = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_stop_bg = false
		_merge()


static func stream(id: String) -> AudioStreamWAV:
	if not _cache.has(id):
		_merge()
		if not _cache.has(id):
			_cache[id] = build(id)
	return _cache[id]


static func text_for(id: String) -> String:
	if LINES.has(id):
		return LINES[id]
	var word := id.trim_prefix("hero_").to_lower()
	# generic reading: split the id into rough syllables (a consonant run + a vowel run)
	var out: Array = []
	var cur := ""
	var vow := "aeiouy"
	for i in word.length():
		var ch := word[i]
		if not (ch in "abcdefghijklmnopqrstuvwxyz"):
			continue
		var prev_vowel := cur != "" and cur[cur.length() - 1] in vow
		if prev_vowel and not (ch in vow) and i + 1 < word.length() and word[i + 1] in vow:
			out.append(cur)
			cur = ""
		cur += ch
	if cur != "":
		out.append(cur)
	if out.is_empty():
		out = ["slop"]
	out[0] = str(out[0]).to_upper()
	return " ".join(out) + "!"


static func build(id: String) -> AudioStreamWAV:
	var b := Voice.speak(text_for(id), MUNCH_OPTS if id.begins_with("munch_") else OPTS)
	return D.to_wav(b, 0.9)


func say(id: String) -> void:
	var r := Rig.find_or_make()
	if r == null or not r.is_inside_tree():
		return
	var s := stream(id)
	var p: AudioStreamPlayer = r.voice
	p.stop()
	p.stream = s
	p.volume_db = 0.0
	p.play()
	# duck the music; the rig lifts the "announcer" duck by itself when the line ends
	# (so a freed announcer can never leave the music ducked)
	r.ann_until = Time.get_ticks_msec() / 1000.0 + maxf(0.3, s.get_length() - 0.9)
	r.duck_why["announcer"] = true
	r.duck_target = Rig.DUCK_DB
