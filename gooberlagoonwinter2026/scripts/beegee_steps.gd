extends RefCounted
## Checks for Dolphin Disco Isle (beegee_island.gd) and Bottle Beach's move to
## (2,4). Driven by side_steps.gd through
##   await preload("res://scripts/beegee_steps.gd").run(T)

const Story = preload("res://scripts/story.gd")
const PropsScript = preload("res://scripts/props.gd")


static func run(T) -> void:
	var w = T.world
	var bi = w.beegee_isle if "beegee_isle" in w else null
	T.check("beegee: island built at (2,3)", bi != null and Game.cell_of(bi.global_position) == Vector2i(2, 3) and Game.island_names.get(Vector2i(2, 3), "") == "Dolphin Disco Isle" and Game.island_kinds.get(Vector2i(2, 3), "") == "beegee", str(Game.island_names.get(Vector2i(2, 3), "")))
	# Bottle Beach: now shares Twin Teeth's cell, sparkle id kept
	var nm24: String = str(Game.island_names.get(Vector2i(2, 4), ""))
	var sp: Array = T.collect(w, func(x): return x is PropsScript.Sparkle and x.id == "isle_2_3")
	var sp_ok: bool = Game.flag("isle_2_3") or (sp.size() == 1 and Game.cell_of(sp[0].global_position) == Vector2i(2, 4))
	T.check("beegee: Bottle Beach moved to (2,4) and keeps its sparkle", nm24.contains("Bottle Beach") and nm24.contains("Twin Teeth") and sp_ok, nm24)
	if bi == null:
		return
	T.check("beegee: the band spawns (3 Disco Dolphins)", bi.band.size() == 3 and bi.band.all(func(m): return is_instance_valid(m) and m.has_node("Body/ArmR")))
	T.check("beegee: dancing fans + floor tiles", bi.fans.size() >= 10 and bi.floor_mm.instance_count == bi.FLOOR_N * bi.FLOOR_N, "%d fans" % bi.fans.size())
	T.check("beegee: disco theme registered", Music.get("_kind_theme") != null and Music._kind_theme.has("beegee") and str(Music._kind_theme["beegee"][0]) == "disco")
	var ready: bool = await T._wait_for(func(): return Music.is_ready("disco"), 60.0)
	T.check("beegee: disco theme rendered", ready)
	# musical stepping stones: walking onto one plays a note and lights it
	var s0: Vector3 = bi.global_position + (bi.stones[2][2] as Vector3)
	T.tp(s0 + Vector3(0, 0.4, 0))
	await T.frames(4)
	T.check("beegee: stepping stone sings", bi._stone_on == 2 and float(bi.stone_flash[2]) > 0.0, "on=%d" % bi._stone_on)
	# the disco plays on the island (crossfade handled by Music)
	T.tp(bi.tile_pos(10) + Vector3(0, 0.3, 0))
	var playing: bool = await T._wait_for(func(): return Music.track == "disco", 6.0)
	T.check("beegee: disco plays on the dance floor", playing, Music.track)
	# the set never stops: forced on near the island; falsetto vocals in sync
	T.check("beegee: set forced on near the island", Music.force_track == "disco" and bi.forcing, Music.force_track)
	var vox_ok: bool = await T._wait_for(func(): return bi.vox_stream != null, 90.0)
	var dl: float = Music._streams["disco"].get_length() if Music._streams.has("disco") else -1.0
	T.check("beegee: falsetto vocals rendered, loop matches the song", vox_ok and bi.vox_notes.size() > 50 and absf(bi.vox_stream.get_length() - dl) < 0.15, "vox %.2f s vs disco %.2f s" % [bi.vox_stream.get_length() if bi.vox_stream else -1.0, dl])
	var singing: bool = await T._wait_for(func(): return bi.vox_player.playing and bi.sung.any(func(n): return n is Array and not n.is_empty()) and bi.band.any(func(m): return (m.get_meta("mouth") as Node3D).visible), 8.0)
	T.check("beegee: dolphins sing (vocals playing, mouths open)", singing, "playing=%s" % bi.vox_player.playing)
	# the karaoke line only shows while a syllable is being sung: wait for one
	var sung_ok: bool = await T._wait_for(func(): return bi.karaoke_on and _sung_syllable(str(bi.karaoke.text)), 8.0)
	var kt: String = bi.karaoke.text
	T.check("beegee: karaoke shows the sung syllables", sung_ok, kt)
	# Wren jumps on the floor: the crowd reacts
	var j0: int = bi.floor_jumps
	T.player.move_performed.emit("jump1")
	await T.frames(2)
	T.check("beegee: fans react to a jump on the floor", bi.floor_jumps == j0 + 1 and bi.cheer > 0.0)
	# NPC chat + the band
	T.near(bi.npcs[1], Vector3(0, 0.3, 1.8))
	await T.frames(2)
	T.check("beegee: Roxie chats", await T.talk(bi.npcs[1]))
	# Glow Tiles -> Gem Shard
	var sh0: int = Story.shards()
	T.near(bi.gus, Vector3(0, 0.3, 1.8))
	await T.frames(2)
	T.check("beegee: Gus starts Glow Tiles", await T.talk(bi.gus, [0]) and bi.gt_on and Story.quest_state("disco") == "active")
	var guard := 0
	while bi.gt_on and guard < 40:
		guard += 1
		T.tp(bi.tile_pos(bi.gt_lit) + Vector3(0, 0.3, 0))
		await T.frames(3)
	await T.idle(20.0)
	T.check("beegee: Glow Tiles won -> Gem Shard", Game.flag("shard_disco") and Story.quest_state("disco") == "done" and Story.shards() == sh0 + 1 and bi.gt_hits >= bi.GT_NEED, "hits %d" % bi.gt_hits)
	T.check("beegee: the band played on through dialog + minigame", Music.track == "disco" and Music.force_track == "disco", Music.track)
	# the playground and its seven Disco Pearls
	await preload("res://scripts/disco_pearl_steps.gd").run(T, bi)
	# sail off: the set lets go of the music again
	T.tp(Game.cell_center(2, 3) + Vector3(0, 0.5, 200))
	var released: bool = await T._wait_for(func(): return Music.force_track != "disco" and not bi.forcing, 3.0)
	T.check("beegee: leaving the island releases the music", released, Music.force_track)


static func _sung_syllable(kt: String) -> bool:
	var k := kt.to_lower()
	return k.contains("ooh") or k.contains("aah") or k.contains("hoo")
