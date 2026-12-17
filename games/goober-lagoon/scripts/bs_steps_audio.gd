extends RefCounted
## BIOSLOP AUDIO steps (run by bs_test.gd): every sound, announcer line and theme builds,
## with sane levels (no NaNs, no clipping, not silent), plus the music / ducking / Goober
## hush wiring and voice limiting. Muted runs still execute all the synthesis code.

const D = preload("res://scripts/bs_audio_dsp.gd")
const Sfx = preload("res://scripts/bs_sfx.gd")
const Ann = preload("res://scripts/bs_announcer.gd")
const Music = preload("res://scripts/bs_music.gd")
const Song = preload("res://scripts/bs_audio_song.gd")
const Songs = preload("res://scripts/bs_audio_songs.gd")
const Rig = preload("res://scripts/bs_audio_rig.gd")


static func _sane(t, label: String, w: AudioStreamWAV, min_len: float, max_peak: float = 0.95) -> void:
	if w == null:
		t.ok(false, label + " builds")
		return
	var st := D.stats(w)
	var good: bool = w.data.size() > 0 and float(st.len) >= min_len and float(st.peak) > 0.05 and float(st.peak) <= max_peak \
		and float(st.rms) > 0.01 and float(st.clip) < 0.001 and int(w.get_meta("nan", 0)) == 0
	t.ok(good, "%s builds (%.2f s, peak %.2f, rms %.3f)" % [label, st.len, st.peak, st.rms])


static func run(t) -> void:
	# --- every sfx id
	var sfx = Sfx.new()
	for id in Sfx.IDS:
		_sane(t, "sfx " + id, Sfx.stream(id), 0.04)
	t.ok(sfx.has("boom_l") and not sfx.has("nope"), "sfx.has knows the ids")
	t.ok(not sfx.warm(), "sfx.warm() reports everything built")
	var loop := Sfx._make_loop(Sfx.stream("engine_loop"))
	t.ok(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_end > 1000, "engine_loop has a looping copy")
	var party_ok := true
	for id in ["pillow_poof", "bonk_point", "horn_start", "horn_end", "sudden_death", "drumroll", "trophy_ding",
			"crowd_ooh", "crowd_aww", "dare_offer", "dare_accept", "dare_fail", "dare_win", "ghost_boo",
			"ghost_bonk", "ghost_drift", "ghost_poke", "hat_pop", "skin_swap"]:
		party_ok = party_ok and sfx.has(id)
	t.ok(party_ok, "party-round sound ids are all known (brawl / awards / dares / ghost / hats)")
	var gloop := Sfx._make_loop(Sfx.stream("ghost_drift"))
	t.ok(gloop.loop_mode == AudioStreamWAV.LOOP_FORWARD and gloop.loop_end > 20000, "ghost_drift has a looping copy")
	t.ok(Songs.has_song("brawl") and Music.NEXT.has("brawl"), "the Pillow Brawl theme 'brawl' exists")
	var desert_ok := true
	for id in ["worm_rumble", "worm_chomp", "worm_surface", "thumper_thump", "thumper", "shield_ping", "shield_break", "flapcopter_loop", "spice_blow"]:
		desert_ok = desert_ok and sfx.has(id)
	t.ok(desert_ok, "desert-chapter sound ids are all known (worm / thumper / shield / flapcopter / spice)")
	for lid in ["worm_rumble", "flapcopter_loop"]:
		var lw := Sfx._make_loop(Sfx.stream(lid))
		t.ok(lw.loop_mode == AudioStreamWAV.LOOP_FORWARD and lw.loop_end > 10000, "%s has a looping copy" % lid)
	t.ok(Songs.has_song("dune") and Songs.has_song("citadel") and Music.NEXT.has("dune") and Music.NEXT.has("citadel"), "the desert themes 'dune' and 'citadel' exist")

	# --- every announcer line (and an unknown hero id read generically)
	var ann = Ann.new()
	for id in Ann.LINES:
		_sane(t, "announcer " + id, Ann.stream(id), 0.3)
	_sane(t, "announcer hero_unknownzork (generic)", Ann.stream("hero_unknownzork"), 0.3)
	t.ok(Ann.text_for("hero_flubbadoo").length() > 3, "generic hero reading has syllables")

	# --- the worker path: m1 + clear render on WorkerThreadPool while the main thread
	# renders every theme directly (deterministic: no step budget is spent waiting on CPU)
	Song.request("m1")
	Song.request("clear")
	for th in Songs.THEMES:
		var w := Song.render(Songs.get_song(th))
		_sane(t, "theme " + th, w, 3.0, 0.95)
		if th != "m1" and th != "clear":
			Song.put(th, w)   # the worker path is tested with m1 + clear
		if w != null:
			var jingle: bool = th in Music.JINGLES
			t.ok((w.loop_mode == AudioStreamWAV.LOOP_FORWARD) != jingle and w.stereo, "theme %s loops=%s stereo" % [th, str(not jingle)])
		await t.wait_phys(1)
	var fin: bool = await t.wait_until(func(): return Song.poll("m1") != null and Song.poll("clear") != null, 60 * 60 * 2)
	t.ok(fin, "m1 and clear rendered on worker threads")

	# --- music wiring: Goober's Music bus is hushed, play() switches, duck() ducks
	var music = Music.new()
	await t.wait_phys(2)
	var mi := AudioServer.get_bus_index("Music")
	if mi != -1:
		t.ok(AudioServer.is_bus_mute(mi), "Goober's Music bus is muted while BIOSLOP audio is alive")
	music.play("m1")
	var playing_m1: bool = await t.wait_until(func(): return music.current() == "m1", 600)
	t.ok(playing_m1, "music.play('m1') starts m1")
	var rig = Rig.find_or_make()
	t.ok(rig != null and rig.is_inside_tree(), "audio rig is in the tree")
	if rig != null:
		var p: AudioStreamPlayer = rig.mus[rig.mus_active]
		t.ok(p.stream != null and p.stream == Song.poll("m1"), "the active music player holds m1")
		rig.duck_why.clear()   # earlier suites may have left a pause duck on the shared rig
		music.duck(true)
		await t.wait_phys(30)
		t.ok(rig.duck_now < -5.0, "duck(true) lowers the music (%.1f dB)" % rig.duck_now)
		music.duck(false)
		await t.wait_phys(60)
		t.ok(rig.duck_now > -1.0, "duck(false) restores it")
		music.play("clear")
		var cl: bool = await t.wait_until(func(): return music.current() == "clear", 600)
		t.ok(cl, "the clear jingle plays")
		# the announcer ducks while talking and never stacks
		ann.set_music(music)
		ann.say("heavy")
		await t.wait_phys(2)
		t.ok(rig.duck_target < -5.0, "announcer ducks the music")
		ann.say("hero_granny")
		t.ok(rig.voice.stream == Ann.stream("hero_granny"), "a new line interrupts the old one (one voice player)")
		rig.ann_until = 0.0   # pretend the line has finished (the real lift is timed in seconds)
		var undone: bool = await t.wait_until(func(): return rig.duck_target > -1.0, 60)
		t.ok(undone, "the announcer's duck lifts by itself after the line")
		# voice limiting: hammer the heavy MG for a while
		for i in 40:
			sfx.play_at("shot_heavy", Vector3(randf_range(-10.0, 10.0), 0.0, 0.0))
			sfx.play("enemy_shot")
			await t.wait_phys(1)
		t.ok(rig.voices_of("shot_heavy").size() <= int(Sfx.LIM["shot_heavy"][0]), "heavy MG polyphony capped (%d)" % rig.voices_of("shot_heavy").size())
		t.ok(rig.voices_of("enemy_shot").size() <= int(Sfx.LIM["enemy_shot"][0]), "enemy shots polyphony capped")
		sfx.start_loop("engine_loop", "test_car")
		sfx.loop_pitch("test_car", 1.4)
		t.ok(rig.loops.has("test_car") and rig.loops["test_car"].playing, "engine loop starts")
		sfx.stop_loop("test_car")
		t.ok(not rig.loops["test_car"].playing, "engine loop stops")
		# round 2: a loop owned by a node stops by itself when the node goes away
		var toy := Node3D.new()
		rig.add_child(toy)
		sfx.start_loop("zip_loop", "test_zip", 0.0, toy, Vector3(3.0, 1.0, 0.0))
		sfx.loop_at("test_zip", Vector3(-40.0, 0.0, 0.0))
		t.ok(rig.loops["test_zip"].playing, "owned zip loop starts")
		toy.queue_free()
		await t.wait_phys(3)
		t.ok(not rig.loops["test_zip"].playing, "owned loop stops when its owner is freed")
		# grotto friends babble
		var all_banks := true
		for f in Sfx.FRIEND_VOICES:
			var bk: Dictionary = Sfx.bank(f)
			all_banks = all_banks and (bk.get("syl", []) as Array).size() > 0
		t.ok(all_banks, "every grotto friend has a babble voice (%d)" % Sfx.FRIEND_VOICES.size())
		sfx.friend_babble("chuckles", 5)
		t.ok(rig.chat_q.size() == 5, "friend_babble queues syllables")
		var drained: bool = await t.wait_until(func(): return rig.chat_q.is_empty(), 60 * 30)
		t.ok(drained and rig.chat.stream != null, "babble syllables play")
		rig.chat_last = -100.0
		sfx.friend_blip("purl", "a")
		t.ok(rig.chat.stream in (Sfx.bank("purl")["syl"] as Array), "friend_blip plays the friend's own voice")
		var styles_ok := true
		for st in Sfx.TALK_STYLES:
			styles_ok = styles_ok and (Sfx.bank("style:" + str(st)).get("syl", []) as Array).size() > 0
		t.ok(styles_ok, "every GROTTO voice style has a babble bank (%d)" % Sfx.TALK_STYLES.size())
		sfx.friend_talk({"style": "posh", "pitch": 0.5})
		var talk_q: int = rig.chat_q.size()
		var talk_pitch := float(rig.chat_q[0][2]) if talk_q > 0 else 0.0
		t.ok(talk_q == 7 and talk_pitch < 1.0, "friend_talk({style, pitch}) queues a pitched gibberish burst")
		var talked: bool = await t.wait_until(func(): return rig.chat_q.is_empty(), 60 * 30)
		t.ok(talked and rig.chat.stream in (Sfx.bank("style:posh")["syl"] as Array), "friend_talk plays the style's voice")
		# room theme: friends over the level theme, then resume
		music.play("m1")
		await t.wait_until(func(): return music.current() == "m1", 60 * 60)
		music.room("friends")
		var in_room: bool = await t.wait_until(func(): return music.current() == "friends", 600)
		t.ok(in_room, "music.room('friends') swaps in the room theme")
		music.room_end()
		var back: bool = await t.wait_until(func(): return music.current() == "m1", 600)
		t.ok(back and rig.room_stack.is_empty(), "music.room_end() returns to the level theme")
		# self-wired hooks: bs_main's "wall_jump" / "sling" play their sounds
		if t.main != null and t.main.has_method("emit_hook"):
			if rig.sfx_ctl == null:
				rig.sfx_ctl = sfx
			await t.wait_phys(2)
			t.main.emit_hook("wall_jump", {"pos": Vector3(0, 1, 0)})
			t.main.emit_hook("sling", {})
			await t.wait_phys(1)
			t.ok(rig.voices_of("walljump_kick").size() > 0, "hook wall_jump -> walljump_kick")
			t.ok(rig.voices_of("sling_twang").size() > 0 and rig.voices_of("sling_wheee").size() > 0, "hook sling -> twang + wheee")
		music.stop()
		await t.wait_phys(90)
		t.ok(music.current() == "", "music.stop() silences")
		# leaving BIOSLOP un-hushes Goober (simulated: free the rig)
		rig.queue_free()
		await t.wait_phys(2)
		if mi != -1:
			t.ok(not AudioServer.is_bus_mute(mi), "Goober's Music bus un-mutes when the BIOSLOP audio rig leaves")
	# give main's own music a rig again (find_or_make re-creates it on demand)
	if t.main != null and t.main.get("music") != null and t.main.music.has_method("stop"):
		t.main.music.stop()
