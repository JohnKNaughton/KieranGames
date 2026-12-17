extends RefCounted
## BIOSLOP music: original arcade rock / synth themes rendered on worker threads
## (bs_audio_song.gd + bs_audio_songs.gd), crossfaded on bs_audio_rig.gd's two players.
##
##   var music = load("res://scripts/bs_music.gd").new()   (silences Goober's Music autoload)
##   music.play("m1")    themes: title lobby m1..m6 boss finale clear gameover
##   music.stop()        fade out
##   music.duck(true)    ~-11 dB while the announcer talks (bs_announcer does this itself)
##   music.room("friends") / music.room_end()   a room theme (grotto) over the level theme;
##                       room_end() resumes the level theme where it left off
## Round 2 themes: true_boss (Madame Munch), m7 (Cosmic Cafeteria), lab (Slop Lab menu),
##   draft (PICK A SNACK! loop), friends (grottos / gallery)
##
## A theme that hasn't rendered yet starts as soon as it's ready (usually 1-3 s; renders are
## cached for the session and the next likely themes are pre-rendered). "clear" and
## "gameover" are one-shot jingles; everything else loops.
## Goober's Music autoload: its bus is muted while the rig exists and un-muted when the
## BIOSLOP scene leaves the tree, so Goober's music comes back by itself on main.tscn.

const Song = preload("res://scripts/bs_audio_song.gd")
const Songs = preload("res://scripts/bs_audio_songs.gd")
const Rig = preload("res://scripts/bs_audio_rig.gd")

const THEMES := Songs.THEMES
const JINGLES := ["clear", "gameover"]
## what to pre-render while a theme plays
const NEXT := {"title": ["lobby", "m1"], "lobby": ["m1", "title"], "m1": ["boss", "clear", "gameover", "dune"],
	"m2": ["boss", "clear", "citadel"], "m3": ["boss", "clear", "m4"], "m4": ["boss", "clear", "m5"],
	"m5": ["boss", "clear", "m6"], "m6": ["boss", "finale", "clear"], "boss": ["clear", "gameover"],
	"finale": ["clear"], "clear": [], "gameover": ["title"],
	"m7": ["true_boss", "clear", "friends"], "true_boss": ["clear", "gameover"], "lab": ["title"], "draft": [],
	"friends": [], "brawl": ["title"], "dune": ["boss", "clear", "gameover", "m2"], "citadel": ["boss", "clear", "gameover", "m3"]}

var theme := ""       # what was asked for (by this instance)
var _resume := {}     # theme -> playback position to resume from (room_end)
var _rig: Node = null


func _init() -> void:
	_rig = Rig.find_or_make()
	if _rig != null:
		_rig.music_ctl = self
		_rig.hush_goober()
	Song.request("title", true)
	Song.request("lobby")


func play(t: String) -> void:
	if not t in THEMES:
		push_warning("bs_music: unknown theme '%s'" % t)
		return
	_ensure_rig()
	if _rig != null:
		_rig.music_ctl = self   # whoever asked last drives the music (title / main may both own one)
		if t in JINGLES:
			_rig.now_theme = ""   # jingles always restart
	theme = t
	Song.request(t, true)
	for n in NEXT.get(t, []):
		Song.request(n)
	_tick(0.0)


## Plays a room theme (e.g. "friends" in a grotto) and remembers the level theme and
## where it was, so room_end() picks it back up mid-song.
func room(t: String) -> void:
	_ensure_rig()
	if _rig == null:
		return
	var cur := str(_rig.now_theme)
	if cur == t:
		return
	var pos := 0.0
	var p: AudioStreamPlayer = _rig.mus[_rig.mus_active]
	if p.playing:
		pos = p.get_playback_position()
	var back := theme if theme != "" else cur
	if not p.playing and p.stream is AudioStreamWAV and (p.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED:
		back = ""   # a finished jingle (e.g. "clear"): come back to silence, not a replay
	_rig.room_stack.append([back, pos])
	play(t)


func room_end() -> void:
	# never makes a rig (a grotto leaving the tree during teardown calls this)
	if _rig == null or not is_instance_valid(_rig) or _rig.is_queued_for_deletion():
		var tree := Engine.get_main_loop() as SceneTree
		_rig = tree.get_first_node_in_group("bs_audio_rig") if tree != null else null
	if _rig == null or not is_instance_valid(_rig) or _rig.is_queued_for_deletion() or not _rig.is_inside_tree():
		return
	if _rig.room_stack.is_empty():
		return
	var top: Array = _rig.room_stack.pop_back()
	var t := str(top[0])
	if t == "":
		stop()
		return
	_resume[t] = float(top[1])
	play(t)


func stop() -> void:
	theme = ""
	if _rig != null and is_instance_valid(_rig):
		_rig.music_ctl = self
		_rig.now_theme = ""
		_rig.mus_on = [false, false]


## The theme sounding now ("" when silent or still rendering).
func current() -> String:
	if _rig != null and is_instance_valid(_rig):
		return str(_rig.now_theme)
	return ""


## Ducks while any reason is on: bs_main's pause uses the default "main", the announcer
## uses "announcer", so one can't un-duck the other.
func duck(on: bool, why: String = "main") -> void:
	_ensure_rig()
	if _rig == null:
		return
	var d: Dictionary = _rig.duck_why
	if on:
		d[why] = true
	else:
		d.erase(why)
	_rig.duck_target = Rig.DUCK_DB if not d.is_empty() else 0.0


func is_ready(t: String) -> bool:
	return Song.poll(t) != null


func prefetch(list: Array) -> void:
	for t in list:
		Song.request(str(t))


func _ensure_rig() -> void:
	if _rig == null or not is_instance_valid(_rig) or _rig.is_queued_for_deletion():
		_rig = Rig.find_or_make()
		if _rig != null:
			_rig.music_ctl = self
			_rig.hush_goober()


## Called every frame by the rig.
func _tick(_delta: float) -> void:
	if theme == "" or _rig == null or not is_instance_valid(_rig) or not _rig.is_inside_tree() or theme == _rig.now_theme:
		return
	var w := Song.poll(theme)
	if w == null:
		return
	_rig.now_theme = theme
	var a: int = _rig.mus_active
	_rig.mus_on[a] = false
	a = 1 - a
	_rig.mus_active = a
	var p: AudioStreamPlayer = _rig.mus[a]
	p.stop()
	p.stream = w
	p.pitch_scale = 1.0
	_rig.mus_on[a] = true
	_rig.mus_fade[a] = 1.0 if theme in JINGLES else 0.05
	if theme in JINGLES:
		_rig.mus_fade[1 - a] = 0.0   # a jingle cuts the loop at once
	var from := float(_resume.get(theme, 0.0))
	_resume.erase(theme)
	p.play(clampf(from, 0.0, maxf(0.0, w.get_length() - 0.5)))


## The rig is leaving the tree (the BIOSLOP scene closed): stop pending renders.
func _rig_gone() -> void:
	Song.finish_all()
	_rig = null
