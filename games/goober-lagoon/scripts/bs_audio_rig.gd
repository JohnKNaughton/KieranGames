extends Node
## BIOSLOP audio rig: the one Node that owns BIOSLOP's AudioStreamPlayers and buses.
## bs_sfx / bs_announcer / bs_music are RefCounted and find (or make) the rig with
## `Rig.find_or_make()`. The rig lives under the current scene, so it goes away with
## bioslop.tscn; on the way out it un-mutes Goober's "Music" bus (see hush_goober()).
##
## Buses (made once, at runtime):
##   BS_SFX   -> SFX (or Master): compressor + hard limiter, so 4 machine guns stay sane
##   BS_SFX_L2 / L1 / R1 / R2 -> BS_SFX: panners for play_at
##   BS_Voice -> Voice (or Master): the announcer (reverb is baked into the voice)
##   BS_Music -> Master: follows Game.settings.music_vol, with a little room reverb

const SFX_VOICES := 32
const PAN_BUSES := {"BS_SFX_L2": -0.65, "BS_SFX_L1": -0.32, "BS_SFX_R1": 0.32, "BS_SFX_R2": 0.65}
const MUSIC_DB := -8.0
const DUCK_DB := -11.0

var sfx_players: Array[AudioStreamPlayer] = []
var sfx_id: Array[String] = []
var sfx_t: PackedFloat64Array = PackedFloat64Array()
var voice: AudioStreamPlayer
var mus: Array[AudioStreamPlayer] = []
var mus_fade := PackedFloat32Array([0.0, 0.0])
var mus_active := 0
var now_theme := ""
var mus_on := [false, false]
var duck_target := 0.0
var duck_why := {}                    # reason -> true (bs_music.duck)
var ann_until := 0.0                  # the announcer's duck lifts at this time (s)
var duck_now := 0.0
var music_ctl: RefCounted = null      # bs_music.gd instance; ticked from _process
var sfx_ctl: RefCounted = null        # bs_sfx.gd instance (self-wired hook sounds); ticked too
var loops := {}                       # key -> AudioStreamPlayer
var loop_owner := {}                  # key -> Node (the loop stops when it leaves the tree)
var loop_db := {}                     # key -> base dB (loop_at attenuates from it)
var chat: AudioStreamPlayer           # grotto friends' babble (one voice at a time)
var chat_last := -100.0
var chat_clock := 0.0                # game-time seconds (follows --fixed-fps in tests)
var chat_q: Array = []                # [time, stream, pitch, db]
var room_stack: Array = []            # bs_music.room(): [theme, position] to resume
var _born_scene: Node = null
var _goober_hushed := false
var _vol_poll := 0.0
var _restored := false


static func find_or_make() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var r := tree.get_first_node_in_group("bs_audio_rig")
	if r != null and is_instance_valid(r) and not r.is_queued_for_deletion():
		return r
	var rig: Node = load("res://scripts/bs_audio_rig.gd").new()
	rig.name = "BsAudioRig"
	rig.add_to_group("bs_audio_rig")
	var parent: Node = tree.current_scene if tree.current_scene != null else tree.root
	rig.set("_born_scene", tree.current_scene)
	if parent.is_node_ready():
		parent.add_child(rig)
	else:
		parent.add_child.call_deferred(rig)
	return rig


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "BS_SFX"
		add_child(p)
		sfx_players.append(p)
		sfx_id.append("")
		sfx_t.append(-100.0)
	voice = AudioStreamPlayer.new()
	voice.bus = "BS_Voice"
	add_child(voice)
	chat = AudioStreamPlayer.new()
	chat.bus = "BS_Voice"
	add_child(chat)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "BS_Music"
		m.volume_db = -80.0
		add_child(m)
		mus.append(m)


static func _bus(bname: String, send: String) -> int:
	var i := AudioServer.get_bus_index(bname)
	if i != -1:
		return -1
	AudioServer.add_bus()
	i = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bname)
	AudioServer.set_bus_send(i, send if AudioServer.get_bus_index(send) != -1 else "Master")
	return i


func _setup_buses() -> void:
	var s := _bus("BS_SFX", "SFX")
	if s != -1:
		var c := AudioEffectCompressor.new()
		c.threshold = -14.0
		c.ratio = 3.0
		c.attack_us = 3000.0
		c.release_ms = 140.0
		c.gain = 1.5
		AudioServer.add_bus_effect(s, c)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(s, lim)
		AudioServer.set_bus_volume_db(s, -2.0)
	for b in PAN_BUSES:
		var pi := _bus(b, "BS_SFX")
		if pi != -1:
			var pan := AudioEffectPanner.new()
			pan.pan = PAN_BUSES[b]
			AudioServer.add_bus_effect(pi, pan)
	var v := _bus("BS_Voice", "Voice")
	if v != -1:
		var c2 := AudioEffectCompressor.new()
		c2.threshold = -12.0
		c2.ratio = 3.0
		AudioServer.add_bus_effect(v, c2)
		AudioServer.set_bus_volume_db(v, 1.0)
	var m := _bus("BS_Music", "Master")
	if m != -1:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.5
		rv.damping = 0.55
		rv.spread = 0.9
		rv.dry = 1.0
		rv.wet = 0.1
		rv.hipass = 0.25
		AudioServer.add_bus_effect(m, rv)
		var lim2 := AudioEffectHardLimiter.new()
		lim2.ceiling_db = -0.5
		AudioServer.add_bus_effect(m, lim2)


## Silences Goober Lagoon's Music autoload (mutes its bus) until this rig leaves the tree.
func hush_goober() -> void:
	var mi := AudioServer.get_bus_index("Music")
	if mi != -1 and not _goober_hushed:
		_goober_hushed = true
		AudioServer.set_bus_mute(mi, true)


func restore_goober() -> void:
	if _goober_hushed:
		_goober_hushed = false
		var mi := AudioServer.get_bus_index("Music")
		if mi != -1:
			AudioServer.set_bus_mute(mi, false)


func _exit_tree() -> void:
	restore_goober()
	for p in mus:
		p.stop()
	if music_ctl != null and music_ctl.has_method("_rig_gone"):
		music_ctl.call("_rig_gone")
	music_ctl = null
	sfx_ctl = null
	# no worker job may outlive BIOSLOP (quitting mid-render must not wait on a freed scene)
	load("res://scripts/bs_sfx.gd").finish_bg()
	load("res://scripts/bs_announcer.gd").finish_bg()
	load("res://scripts/bs_audio_song.gd").finish_all()
	remove_from_group("bs_audio_rig")
	queue_free()


## A free SFX player (or the oldest one, stolen).
func grab(id: String) -> AudioStreamPlayer:
	var best := 0
	var bt := 1e12
	for i in SFX_VOICES:
		if not sfx_players[i].playing:
			best = i
			bt = -1.0
			break
		if sfx_t[i] < bt:
			bt = sfx_t[i]
			best = i
	sfx_t[best] = Time.get_ticks_msec() / 1000.0
	sfx_id[best] = id
	return sfx_players[best]


## Live voices of one id: [player indexes oldest first].
func voices_of(id: String) -> Array:
	var out: Array = []
	for i in SFX_VOICES:
		if sfx_id[i] == id and sfx_players[i].playing:
			out.append(i)
	out.sort_custom(func(a, b): return sfx_t[a] < sfx_t[b])
	return out


func loop_player(key: String) -> AudioStreamPlayer:
	if loops.has(key) and is_instance_valid(loops[key]):
		return loops[key]
	var p := AudioStreamPlayer.new()
	p.bus = "BS_SFX"
	add_child(p)
	loops[key] = p
	return p


func _process(delta: float) -> void:
	if _restored:
		return
	# safety: if the scene changed under us (we were parented to root), bow out
	var tree := get_tree()
	if _born_scene == null:
		_born_scene = tree.current_scene   # made mid scene-change: adopt the scene that settled
	if _born_scene != null and (not is_instance_valid(_born_scene) or tree.current_scene != _born_scene):
		_restored = true
		restore_goober()
		for p in mus:
			p.stop()
		queue_free()
		return
	_vol_poll -= delta
	if _vol_poll <= 0.0:
		_vol_poll = 0.5
		var g := get_node_or_null("/root/Game")
		var mv := 0.8
		if g != null and g.get("settings") is Dictionary:
			mv = float((g.get("settings") as Dictionary).get("music_vol", 0.8))
		var mi := AudioServer.get_bus_index("BS_Music")
		if mi != -1:
			AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(mv, 0.0001)))
	if music_ctl != null:
		music_ctl.call("_tick", delta)
	if sfx_ctl != null:
		sfx_ctl.call("_tick", delta)
	chat_clock += delta
	var now := chat_clock
	while not chat_q.is_empty() and now >= float(chat_q[0][0]):
		var c: Array = chat_q.pop_front()
		chat.stream = c[1]
		chat.pitch_scale = float(c[2])
		chat.volume_db = float(c[3])
		chat.play()
		chat_last = now
	if not loop_owner.is_empty():
		for k in loop_owner.keys():
			var o = loop_owner[k]
			if not is_instance_valid(o) or not (o as Node).is_inside_tree() or (o as Node).is_queued_for_deletion():
				loop_owner.erase(k)
				if loops.has(k) and is_instance_valid(loops[k]):
					loops[k].stop()
	if duck_why.has("announcer") and Time.get_ticks_msec() / 1000.0 > ann_until:
		duck_why.erase("announcer")
		duck_target = DUCK_DB if not duck_why.is_empty() else 0.0
	duck_now = move_toward(duck_now, duck_target, delta * (40.0 if duck_target < duck_now else 14.0))
	for i in 2:
		var tgt := 1.0 if mus_on[i] else 0.0
		var rate := 1.0 / 0.35 if mus_on[i] else 1.0 / 0.9
		mus_fade[i] = move_toward(mus_fade[i], tgt, delta * rate)
		var p := mus[i]
		if mus_fade[i] <= 0.001:
			if p.playing:
				p.stop()
			p.volume_db = -80.0
		else:
			p.volume_db = MUSIC_DB + duck_now + linear_to_db(sin(mus_fade[i] * PI * 0.5))
