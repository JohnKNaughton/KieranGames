extends Node
## Audio smoke test: boots the game, waits for synthesis, then exercises every
## audio API and soundscape code path, checking for runtime errors and missing
## streams. Run: godot --headless --path <project> res://scenes/audio_test.tscn

var main
var fails := 0

const SOUNDS := ["swing", "swing2", "swing3", "hit", "hurt", "chest", "explosion", "thunder", "ui_move",
	"ui_confirm", "ui_back", "ui_open", "ui_close", "ui_page", "ui_error", "crab_snip", "crab_hurt",
	"gull_screech", "brute_grunt", "brute_hurt", "plant_hiss", "enemy_alert", "snort", "woof", "purr",
	"whale", "dolphin", "roar_chick", "roar_plant", "roar_crab", "roar_gloam", "mv_flip", "mv_long",
	"mv_wallkick", "mv_spin", "mv_pound", "mv_dive", "spout_spray", "spout_hover", "spout_turbo", "spout_charge",
	"spout_squeak", "spout_rocket", "spout_nozzle", "gust_0", "gust_2", "wind_call", "sail_snap", "ui_tick", "pok", "pok_bounce", "applause_0",
	"score_ding", "pool_loop", "tiki_loop", "spout_glug", "waterfall_loop", "brook_loop", "fire_loop",
	"lava_loop", "spring_loop"]
const SHOTS := ["step_grass", "step_sand", "step_wood", "step_stone", "step_water", "stroke", "grip",
	"scrape", "pant_in", "pant_out", "songbird", "gull", "owl", "chime", "drip", "stone_groan", "cheer",
	"creak", "luff", "slap", "heartbeat"]
const BEDS := ["ocean", "wind", "rain", "crickets", "town", "crowd", "drone", "rush", "jungle", "swell"]
const SfxContent = preload("res://scripts/sfx_content.gd")
const NEW_GROUPS := ["audio_walrus", "audio_aquarium", "audio_jelly", "audio_hammer"]
const SPEAKERS := ["Wren", "Rook", "Old Rudder", "Squall", "Grandma Oona", "Mama Kettle", "Pancake",
	"Coach Honk", "The Duck", "The Gloam", "Thunderhoof", "Lambert", "Keeper Wick", "★ New item!",
	"Carved in the wall", "Everyone", "Queen Cocoletta", "Felix the Bard"]


func check(step: String, cond: bool, detail: String = "") -> void:
	if not cond:
		fails += 1
	print("PASS  " if cond else "FAIL  ", step, ("   -- " + detail) if detail != "" and not cond else "")


func _rms_db(st: AudioStreamWAV) -> float:
	var d := st.data
	var n := d.size() / 2
	var ss := 0.0
	var k := 0
	var i := 0
	while i < n:
		var v := float(d.decode_s16(i * 2)) / 32768.0
		ss += v * v
		k += 1
		i += 3
	return linear_to_db(sqrt(ss / maxf(1.0, k)))


func _peak(st: AudioStreamWAV) -> float:
	var d := st.data
	var m := 0
	for i in d.size() / 2:
		m = maxi(m, absi(d.decode_s16(i * 2)))
	return m / 32768.0


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.SAVE_PATH = "user://audio_test_save.json"
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await frames(3)
	var hud = Game.hud
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	preload("res://scripts/minigame_ui.gd").allow_retry = false   # UX agent: no "Play again?" choice for the auto-answerer
	main.on_game_start()
	# --- buses
	for b in ["Master", "Music", "SFX", "Ambience", "Voice"]:
		check("bus " + b, AudioServer.get_bus_index(b) != -1)
	# --- wait for the synth worker + ambience
	var t0 := Time.get_ticks_msec()
	while not (Sfx._synth_done and Sfx.ambience._built) and Time.get_ticks_msec() - t0 < 40000:
		await frames(5)
	check("sfx synth finished", Sfx._synth_done, "%d ms" % (Time.get_ticks_msec() - t0))
	check("ambience built", Sfx.ambience._built)
	for s in SOUNDS:
		check("sound " + s, Sfx._streams.has(s))
	for s in SHOTS:
		check("ambience shot " + s, Sfx.ambience._shots.has(s))
	for b in BEDS:
		check("ambience bed " + b, Sfx.ambience._beds.has(b))
	# --- mix report: effective RMS of each bed at full gain
	for b in BEDS:
		var st: AudioStreamWAV = Sfx.ambience._beds[b].stream
		print("MIX bed %-9s %6.1f dB" % [b, _rms_db(st) + float(Sfx.ambience.BED_DB[b])])
	for n in ["step_grass", "step_stone", "grip", "pant_out", "songbird", "chime", "cheer", "creak"]:
		print("MIX shot %-10s %6.1f dB (before per-call trim)" % [n, _rms_db(Sfx.ambience._shots[n][0])])
	print("MIX voice Wren syl %6.1f dB" % (_rms_db(Sfx._bank_for("Wren")["syl"][0]) - 3.0))
	for n in ["hit", "swing", "glass", "explosion"]:
		print("MIX sfx %-9s %6.1f dB" % [n, _rms_db(Sfx._streams[n])])
	# --- late content: zoo, Fort Turtlebury, Brain Sprouts, naval, waves, bombs, whistle
	for n in SfxContent.NAMES:
		var ok: bool = Sfx._streams.has(n)
		check("content sound " + n, ok)
		if ok:
			var st2: AudioStreamWAV = Sfx._streams[n]
			var pk := _peak(st2)
			check("content sound %s does not clip" % n, pk < 0.99, "peak %.3f" % pk)
			print("MIX new %-18s %6.1f dB rms, peak %5.1f dBFS" % [n, _rms_db(st2), linear_to_db(pk)])
	for g in NEW_GROUPS:
		var spec: Array = Sfx.ambience.EMIT_GROUPS.get(g, [])
		check("emitter group " + g, spec.size() == 3 and Sfx._streams.has(str(spec[0])))
		if spec.size() == 3 and Sfx._streams.has(str(spec[0])):
			print("MIX emit %-15s %6.1f dB" % [g, _rms_db(Sfx._streams[str(spec[0])]) + float(spec[1])])
	# polish round: Lullaby ambience loops + battle horns (polish_sfx.gd)
	var PolishSfx = load("res://scripts/polish_sfx.gd")
	for n in PolishSfx.NAMES:
		var ok2: bool = Sfx._streams.has(n)
		check("polish sound " + n, ok2)
		if ok2:
			var pk2 := _peak(Sfx._streams[n])
			check("polish sound %s does not clip" % n, pk2 < 0.99, "peak %.3f" % pk2)
			print("MIX polish %-14s %6.1f dB rms" % [n, _rms_db(Sfx._streams[n])])
	for g in PolishSfx.GROUPS:
		var spec2: Array = Sfx.ambience.EMIT_GROUPS.get(g, [])
		check("emitter group " + g, spec2.size() == 3 and Sfx._streams.has(str(spec2[0])))
	check("Sfx.has_sound", Sfx.has_method("has_sound") and Sfx.has_sound("foghorn") and not Sfx.has_sound("zz_nope"))
	check("Sfx.play_far", Sfx.has_method("play_far"))
	Sfx.play_far("cannon_far", Game.player.global_position + Vector3(80, 0, 0), -3.0, 320.0)
	Sfx.play_far("goose_chant", Game.player.global_position + Vector3(500, 0, 0), -3.0, 190.0)   # out of reach: silent
	for n in ["cannon_boom", "broadside", "foghorn", "quiz_jingle", "gong", "hull_slap", "whistle"]:
		Sfx.play(n)
	# --- APIs
	for s in SOUNDS:
		Sfx.play(s)
	Sfx.play_at("crab_snip", Game.player.global_position + Vector3(3, 0, 0))
	for u in ["move", "confirm", "back", "open", "close", "page", "error"]:
		Sfx.ui(u)
	for sp in SPEAKERS:
		Sfx.voice_blip(sp, "a")
		Sfx.npc_greet(sp)
		await frames(2)
	check("voice: Wren bank", not Sfx._bank_for("Wren").is_empty())
	check("voice: narration has no bank", Sfx._bank_for("★ New item!").is_empty())
	check("voice: hashed speaker bank", not Sfx._bank_for("Keeper Wick").is_empty())
	for m in ["backflip", "sideflip", "long_jump", "wall_kick", "pound_spin", "ground_pound", "dive", "spout_rocket"]:
		check("move hook " + m, Sfx.has_method(m))
		Sfx.call(m)
	check("voice: Spout bank", not Sfx._bank_for("Spout").is_empty())
	check("voice: Pell bank", not Sfx._bank_for("Pell").is_empty())
	Sfx.register_voice("Spud Test", "potato")
	check("voice: registered veggie bank", not Sfx._bank_for("Spud Test").is_empty())
	Sfx.voice_blip("Spud Test", "o")
	Game.call_wind(Vector2(1, 0))
	Sfx.pickleball_pok(Game.player.global_position)
	Sfx.applause(Game.player.global_position)
	Sfx.score_call("Coach Honk", Game.player.global_position)
	var tiki := Node3D.new()
	tiki.add_to_group("audio_tiki")
	main.add_child(tiki)
	await get_tree().create_timer(2.5).timeout
	check("tiki emitter attached", tiki.has_meta("audio_emitter"))
	for e in ["hup", "hyah", "oof", "huff"]:
		Sfx.wren_effort(e)
	check("wren efforts built", Sfx._efforts.size() == 4)
	# --- soundscape code paths: night, storm, each island kind
	main.time_of_day = 23.0
	main.forced_weather = "storm"
	var cells := {"home": Vector2i(0, 4), "hub": Vector2i(2, 2), "monkey": Vector2i(0, 3), "volley": Vector2i(1, 3),
		"horse": Vector2i(3, 4), "keep": Vector2i(4, 0)}
	for k in cells:
		var c: Vector2i = cells[k]
		Game.player.global_position = Game.cell_center(c.x, c.y) + Vector3(0, 30, 0)
		await frames(20)
		check("context " + k, str(Sfx.ambience._ctx.get("kind", "?")) == str(Game.island_kinds.get(c, "")), str(Sfx.ambience._ctx.get("kind")))
	main.time_of_day = 12.0
	main.forced_weather = ""
	# --- music: every track renders and can be selected
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 180000:
		Music._collect()
		var all := true
		for n in Music.ORDER:
			if not Music.is_ready(n):
				all = false
		if all:
			break
		await frames(10)
	print("MIX music: all tracks ready after %d ms more" % (Time.get_ticks_msec() - t0))
	for n in Music.ORDER:
		check("music rendered " + n, Music.is_ready(n))
	for n in ["monkey", "citadel", "night_island", "storm", "sailing_b", "islands_b", "credits", "battle"]:
		Music.force_track = n
		await get_tree().create_timer(1.2).timeout
		check("music switch " + n, Music.track == n, Music.track)
	for n in ["zoo", "siege"]:
		var tz := Time.get_ticks_msec()
		while not Music.is_ready(n) and Time.get_ticks_msec() - tz < 60000:
			Music._collect()
			await frames(10)
		check("content theme rendered " + n, Music.is_ready(n))
		Music.force_track = n
		await get_tree().create_timer(1.2).timeout
		check("content theme plays " + n, Music.track == n, Music.track)
	Music.force_track = ""
	for n in ["zoo", "siege", "monkey", "volley", "battle", "sailing", "storm", "veggie"]:
		if Music.is_ready(n):
			print("MIX music %-8s %6.1f dB rms" % [n, _rms_db(Music._streams[n])])
	check("zoo theme bound to the zoo island", Music._kind_theme.has("zoo") and str(Music._kind_theme["zoo"][0]) == "zoo")
	var bi = main.world.get("battle_isle") if main.world else null
	if bi != null and bi.has_method("_siege_music"):
		var pl = Game.player
		var keep_pos: Vector3 = pl.global_position
		pl.global_position = bi.to_global(bi.SIEGE_C) + Vector3(0, 1, 0)
		pl.in_boat = true
		bi._siege_music()
		check("siege march forced at sea near Fort Turtlebury", Music.force_track == "siege" and bi.siege_forcing, Music.force_track)
		pl.in_boat = false
		bi._siege_music()
		check("siege march released ashore / away", Music.force_track == "" and not bi.siege_forcing, Music.force_track)
		pl.global_position = keep_pos
		await frames(3)
	Music.register_theme("zz_test", {"bpm": 120, "bpb": 4, "chords": "C G", "parts": [{"inst": "glock", "vol": 0.4, "notes": "C5:1 E5 G5 C6 B5 G5 D5 G5"}]}, "zz_kind", 50.0)
	var tr0 := Time.get_ticks_msec()
	while not Music.is_ready("zz_test") and Time.get_ticks_msec() - tr0 < 30000:
		Music._collect()
		await frames(10)
	check("register_theme renders", Music.is_ready("zz_test"))
	Music.force_track = "zz_test"
	await get_tree().create_timer(1.2).timeout
	check("registered theme plays", Music.track == "zz_test", Music.track)
	Music.force_track = ""
	for st in ["secret", "heart", "small", "puzzle", "fanfare", "faint"]:
		Music.stinger(st)
		await frames(2)
	print("==== AUDIO TEST DONE: %d failed ====" % fails)
	get_tree().quit()
