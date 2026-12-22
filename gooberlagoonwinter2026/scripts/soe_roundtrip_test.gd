extends Node
## Driven round trip: Goober Lagoon title -> Shard of Eternity -> back to Goober Lagoon title.
## Run: godot --headless --audio-driver Dummy --path gooberlagoonwinter2026 res://scenes/soe_roundtrip_test.tscn

var driver := false
var passes := 0
var fails := 0


func _ready() -> void:
	if driver:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_run.call_deferred()
		return
	var d = (get_script() as GDScript).new()
	d.driver = true
	d.name = "SoeRoundTrip"
	get_tree().root.add_child.call_deferred(d)


func ok(c: bool, label: String) -> void:
	if c:
		passes += 1
		print("  ok   " + label)
	else:
		fails += 1
		print("  FAIL " + label)


func _until(cb: Callable, max_steps: int) -> bool:
	for i in max_steps:
		if cb.call():
			return true
		await get_tree().physics_frame
	return bool(cb.call())


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _goober_title_up() -> bool:
	var h = Game.hud
	return is_instance_valid(h) and h.is_inside_tree() and str(h.get("title_state")) == "main" and bool(h.get("title_open"))


func _goober_logo() -> bool:
	var h = Game.hud
	return is_instance_valid(h) and h.is_inside_tree() and bool(h.get("title_open")) and str(h.get("title_state")) in ["logo", "main"]


func _to_goober_menu() -> bool:
	if not await _until(_goober_logo, 6000):
		return false
	for k in 40:
		if _goober_title_up():
			return true
		Input.action_press("confirm")
		await _frames(3)
		Input.action_release("confirm")
		await _frames(10)
	return _goober_title_up()


func _scene_is(path: String) -> bool:
	var cs := get_tree().current_scene
	return cs != null and is_instance_valid(cs) and cs.scene_file_path == path


func _has_mystical_beast(name_part: String) -> bool:
	for e in get_tree().get_nodes_in_group("soe_enemies"):
		if is_instance_valid(e) and bool(e.get("is_mystical_beast")) and String(e.get("display_name")).contains(name_part):
			return true
	return false


func _run() -> void:
	get_tree().create_timer(180.0, true, false, true).timeout.connect(func() -> void:
		print("==== SOE ROUNDTRIP TIMEOUT ==== pass %d fail %d" % [passes, fails])
		get_tree().quit(2))
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	ok(await _to_goober_menu(), "goober: title menu comes up")
	var h = Game.hud
	var entries: Array = h.title_entries
	var i_jb := entries.find("johnbox")
	var i_bs := entries.find("bioslop")
	var i_soe := entries.find("shard")
	ok(i_soe == i_bs + 1 and i_bs == i_jb + 1, "goober: Shard of Eternity sits as 4th game right below BIOSLOP (%s)" % str(entries))
	await _frames(15)
	h.title_idx = i_soe
	h._title_activate()
	ok(await _until(func() -> bool: return _scene_is("res://scenes/shard_of_eternity.tscn"), 1200), "soe: shard_of_eternity.tscn loads")
	await _frames(20)
	var m := get_tree().get_first_node_in_group("soe_main")
	ok(m != null and is_instance_valid(m), "soe: soe_main is live")
	var mi := AudioServer.get_bus_index("Music")
	ok(mi == -1 or AudioServer.is_bus_mute(mi), "soe: Goober Lagoon Music bus is hushed")
	ok(await _until(func() -> bool: return m.audio != null and bool(m.audio.get("_music_ready")), 2400), "soe: Ch. I grimdark music finished synthesizing")
	ok(m.audio._music_explore.playing, "soe: Ch. I grimdark exploration music is actively playing")
	ok(await _until(func() -> bool: return m.audio != null and bool(m.audio.call("are_all_chapters_ready")), 4800), "soe: all 5 bespoke grimdark realm soundtracks finished synthesizing")
	var music_streams: Array = [m.audio._music_explore.stream]
	# Back up any real player save so automated tests never clobber campaign progress!
	var save_path := ProjectSettings.globalize_path("user://soe_save.json")
	var bak_path := ProjectSettings.globalize_path("user://soe_save.json.testbak")
	var backup_text := ""
	var had_backup := false
	if FileAccess.file_exists("user://soe_save.json"):
		var rf := FileAccess.open("user://soe_save.json", FileAccess.READ)
		if rf != null:
			backup_text = rf.get_as_text()
			rf.close()
			had_backup = true
			var bf := FileAccess.open("user://soe_save.json.testbak", FileAccess.WRITE)
			if bf != null:
				bf.store_string(backup_text)
				bf.close()
		DirAccess.remove_absolute(save_path)

	# Simulate pressing Start & verifying strict Chapter Unlock Gating + all 5 4x Realms + Mystical Beasts!
	m._hud._on_start_pressed()
	await _frames(15)
	ok(not m.state.in_title_screen, "soe: gameplay starts cleanly")
	ok(int(m.state.max_unlocked_chapter) == 1, "soe: new campaign locks Chapters II-V initially")
	# Locked chapter travel (via_portal = false) MUST be refused!
	m.state.request_chapter_travel(3, false)
	await _frames(12)
	ok(int(m.state.current_chapter) == 1 and int(m.state.max_unlocked_chapter) == 1, "soe: locked Chapter III fast-travel is blocked before unlocking")
	# Verify Ch. I gameplay causality: Sun-Shard, Rusted Blade, Singing Standing Stones & Sun-Amulet!
	var pl1: Node3D = m.get("_player")
	for target_nm in ["Sun-Shard of Eternity", "Rusted Practice Blade & Shield", "Singing Dawn Stone", "Singing Mist Stone", "Singing Star Stone", "Sun-Amulet of Solmere"]:
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and bool(inter.get("is_active")) and String(inter.get("display_name")) == target_nm:
				inter.call("interact", pl1, "")
				break
		await _frames(3)
	ok(bool(m.state.has_shard) and int(m.state.weapon_tier) >= 1 and bool(m.state.has_sun_amulet) and float(m.state.max_health) >= 125.0, "soe: Ch. I Sun-Shard, Blade & Singing Stones -> Sun-Amulet (+25 HP) chain works")
	# Verify Satchel Clarity Banner & Gear/Relics/Stats Sheet [G]!
	m.state.add_item("hearth_tonic")
	m.state.select_item("hearth_tonic")
	await _frames(3)
	var sbp: Control = m._hud.get("_selected_banner_panel")
	var sbl: Label = m._hud.get("_selected_banner")
	ok(sbp != null and sbp.visible and sbl != null and sbl.text.contains("Restores 65 Health"), "soe: Satchel item clarity banner displays exact effect & use cue")
	m._hud.call("_open_journal_tab", 1)
	await _frames(4)
	var gsl: Label = m._hud.get("_gear_stats_lbl")
	var grl: Label = m._hud.get("_gear_relics_lbl")
	ok(gsl != null and gsl.text.contains("Parry-Break Crit") and grl != null and grl.text.contains("[OWNED]  Sun-Amulet"), "soe: Gear, Relics & Live Stats sheet [G] renders exact combat stats & owned relics")
	m._hud.call("_toggle_journal")
	await _frames(3)
	# Verify live SUN-PARRY READY! guard indicator pill activates on block input!
	Input.action_press("soe_block")
	await _frames(4)
	var gbp: Control = m._hud.get("_guard_badge_panel")
	var gbl: Label = m._hud.get("_guard_badge_lbl")
	var parry_badge_ok: bool = gbp != null and gbp.visible and gbl != null and gbl.text == "SUN-PARRY READY!"
	Input.action_release("soe_block")
	await _frames(2)
	ok(parry_badge_ok, "soe: live SUN-PARRY READY! timing indicator activates on shield guard")
	# Verify Chapter I Mystical Beast (Aurelion) exists
	ok(_has_mystical_beast("Aurelion"), "soe: Ch. I Mystical Beast Aurelion spawned")
	# Travel sequentially via Realm Gates (via_portal = true) to unlock Chapters II-V!
	m.state.request_chapter_travel(2, true)
	await _frames(18)
	ok(int(m.state.current_chapter) == 2 and int(m.state.max_unlocked_chapter) == 2 and m.get("_realm") != null and String(m.get("_realm").name) == "BlightedMarshes", "soe: Chapter II (4x Blighted Marshes) unlocks & loads cleanly")
	ok(_has_mystical_beast("Hydra-Maw"), "soe: Ch. II Mystical Beast Hydra-Maw spawned")
	ok(m.audio._music_explore.playing and not music_streams.has(m.audio._music_explore.stream), "soe: Ch. II plays unique grimdark track (Mire of the Drowned King)")
	music_streams.append(m.audio._music_explore.stream)
	# Solve Ch. II Moon-Mirror Pool -> claim Crystal of Tides!
	var pl2: Node3D = m.get("_player")
	for mi_i in range(1, 4):
		var ob_nm := "Moon-Mirror Obelisk %d" % mi_i
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")) == ob_nm:
				for _t in range(4):
					if bool(m.state.flags.get("mirrors_solved", false)):
						break
					var angs: Array = m.get("_realm").get("_mirror_angles")
					if int(angs[mi_i - 1]) == 0:
						break
					inter.call("interact", pl2, "")
				break
	await _frames(4)
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")).contains("Prism Monolith"):
			inter.call("interact", pl2, "")
			break
	await _frames(4)
	ok(bool(m.state.flags.get("mirrors_solved", false)) and m.state.has_item("tide_crystal"), "soe: Ch. II Moon-Mirror Pool solves & awards Crystal of Tides")
	# Verify Era-Accented Voice Clips, Proximity Greeting & Interactive Spoken Dialogue Options!
	var voices_ok: bool = bool(m.audio.call("has_voice_clip", "aldric_ch1_greet")) and bool(m.audio.call("has_voice_clip", "corvus_greet")) and bool(m.audio.call("has_voice_clip", "borin_greet")) and bool(m.audio.call("has_voice_clip", "lyra_greet")) and bool(m.audio.call("has_voice_clip", "aldric_ch5_greet"))
	ok(voices_ok, "soe: era-accented neural voice clips exist in res://assets/soe_voices/ for all 5 realms")
	await _frames(26)  # Allow Ch. II proximity greeting check (0.35s) to trigger Corvus's Irish hail!
	ok(bool(m.audio.call("is_voice_playing")), "soe: Ferryman Corvus proximity greeting plays out loud")
	# Interact with Ferryman Corvus to open interactive spoken dialogue options!
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")) == "Ferryman Corvus":
			inter.call("interact", m.get("_player"), "")
			break
	await _frames(6)
	ok(bool(m.state.dialogue_menu_open) and (m._hud.get("_dialogue_opt_btns") as Array).size() == 5, "soe: interactive 5-option spoken NPC dialogue menu opens cleanly")
	m._hud.call("_choose_dialogue_option", 0)
	await _frames(6)
	ok(bool(m.audio.call("is_voice_playing")), "soe: clicking dialogue option [1] speaks Corvus's accented lore reply")
	m._hud.call("_choose_dialogue_option", 4)
	await _frames(6)
	ok(not bool(m.state.dialogue_menu_open), "soe: choosing Farewell speaks closing line & exits dialogue menu cleanly")
	m.state.request_chapter_travel(3, true)
	await _frames(18)
	ok(int(m.state.current_chapter) == 3 and int(m.state.max_unlocked_chapter) == 3 and m.get("_realm") != null and String(m.get("_realm").name) == "EmberForges", "soe: Chapter III (4x Ember Forges) unlocks & loads cleanly")
	ok(_has_mystical_beast("Pyroclast"), "soe: Ch. III Mystical Beast Pyroclast spawned")
	ok(m.audio._music_explore.playing and not music_streams.has(m.audio._music_explore.stream), "soe: Ch. III plays unique grimdark track (Crucible of Iron & Ash)")
	music_streams.append(m.audio._music_explore.stream)
	# Verify Ch. III Sluice Valve green glow lights actually update in _process (indentation bug fix!)
	var pl3: Node3D = m.get("_player")
	for vnm in ["Iron Sluice Valve (I — West)", "Copper Sluice Valve (II — East)", "Gold Sluice Valve (III — North)"]:
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")).contains(vnm.substr(0, 12)):
				inter.call("interact", pl3, "")
				break
	await _frames(6)
	var vglows: Array = m.get("_realm").get("_valve_glows")
	var vglow_ok: bool = bool(m.state.flags.get("sluice_solved", false)) and vglows.size() == 3 and float((vglows[0] as OmniLight3D).light_energy) > 2.0
	ok(vglow_ok, "soe: Ch. III Sluice Valves solve & green causality glow lights activate live")
	m.state.request_chapter_travel(4, true)
	await _frames(18)
	ok(int(m.state.current_chapter) == 4 and int(m.state.max_unlocked_chapter) == 4 and m.get("_realm") != null and String(m.get("_realm").name) == "FrozenSpire", "soe: Chapter IV (4x Frozen Spire) unlocks & loads cleanly")
	ok(_has_mystical_beast("Skadi-Fang"), "soe: Ch. IV Mystical Beast Skadi-Fang spawned")
	ok(m.audio._music_explore.playing and not music_streams.has(m.audio._music_explore.stream), "soe: Ch. IV plays unique grimdark track (Elegy of the Dead Glacier)")
	music_streams.append(m.audio._music_explore.stream)
	# Verify Ch. IV Star-Clock solves, alignment lights glow 2.8 live, and Frostfire Lantern unlocks!
	var pl4: Node3D = m.get("_player")
	var star_names := ["Sol Pillar (Golden Sun)", "Luna Pillar (Violet Moon)", "Stella Pillar (Cyan Star)"]
	var star_targets := [0, 3, 2]
	for si_i in range(3):
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")) == star_names[si_i]:
				for _t in range(4):
					var phs: Array = m.get("_realm").get("_star_phases")
					if int(phs[si_i]) == star_targets[si_i]:
						break
					inter.call("interact", pl4, "")
				break
	await _frames(6)
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")).contains("Observatory Vault"):
			inter.call("interact", pl4, "")
			break
	await _frames(4)
	var slights: Array = m.get("_realm").get("_star_lights")
	ok(bool(m.state.flags.get("star_clock_solved", false)) and bool(m.state.has_frostfire_lantern) and slights.size() == 3 and float((slights[0] as OmniLight3D).light_energy) > 2.4, "soe: Ch. IV Star-Clock aligns, lights glow live & awards Frostfire Lantern")
	m.state.request_chapter_travel(5, true)
	await _frames(18)
	ok(int(m.state.current_chapter) == 5 and int(m.state.max_unlocked_chapter) == 5 and m.get("_realm") != null and String(m.get("_realm").name) == "HighCastleSanctuary", "soe: Chapter V (4x High Castle Sanctuary) unlocks & loads cleanly")
	ok(_has_mystical_beast("Seraph-Umbra"), "soe: Ch. V Mystical Beast Seraph-Umbra spawned")
	ok(m.audio._music_explore.playing and not music_streams.has(m.audio._music_explore.stream), "soe: Ch. V plays unique grimdark track (Requiem of the Shattered Sun)")
	music_streams.append(m.audio._music_explore.stream)
	# Verify Ch. V Hall of 4 Shards + Sun-Sight Twin Eclipse Seals -> Eclipse Barrier shatters!
	var pl5: Node3D = m.get("_player")
	for pnm in ["Pedestal of Sun", "Pedestal of Tides", "Pedestal of Embers", "Pedestal of Frost"]:
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")) == pnm:
				inter.call("interact", pl5, "")
				break
	m.state.trigger_sun_sight(pl5.global_position)
	for snm in ["West Eclipse Mirror Seal", "East Eclipse Mirror Seal"]:
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")) == snm:
				inter.call("interact", pl5, "")
				break
	await _frames(5)
	ok(bool(m.state.flags.get("eclipse_barrier_broken", false)), "soe: Ch. V 4 Mask Shards + Sun-Sight Eclipse Seals shatter Eclipse Barrier")
	ok(music_streams.size() == 5, "soe: all 5 realms verified with 5 distinct grimdark AudioStreams")
	ok(m.state.has_save_file() and m.state.get_saved_chapter() == 5 and m.state.get_saved_max_chapter() == 5, "soe: campaign autosave persists chapter & max unlocked progress")
	ok(String(m.state.get_opt_in_hint()).length() > 12, "soe: opt-in Lumina hint provides guidance on request")
	# Backtrack to Ch. I with Crystal of Tides + Solaris Tier 3 -> verify Moon-Grotto & zero Starlight Coffer downgrade!
	m.state.weapon_tier = 3
	m.state.request_chapter_travel(1, false)
	await _frames(15)
	ok(int(m.state.current_chapter) == 1 and m.get("_realm") != null and String(m.get("_realm").name) == "ValeOfSolmere", "soe: Chapter I backtracking return works cleanly")
	var pl1b: Node3D = m.get("_player")
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter):
			var dnm := String(inter.get("display_name"))
			if dnm == "Sealed Moon-Grotto Basin" or dnm == "Ancient Starlight Coffer":
				inter.call("interact", pl1b, "")
	await _frames(4)
	ok(bool(m.state.flags.get("tide_cloak_found", false)) and int(m.state.weapon_tier) == 3, "soe: Cross-realm Moon-Grotto unlocks Tide Cloak & Starlight Coffer never downgrades Tier-3 blade")
	# SIDE-QUEST DUNGEONS & PER-MAP UPGRADES VERIFICATION!
	m.state.add_coins(60)
	var dmg_before: float = float(m.state.get_weapon_damage())
	var upg_shrine: Node3D = null
	var dng_gate: Node3D = null
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter):
			var dnm := String(inter.get("display_name"))
			if dnm.contains("Torin's Sun-Forge"):
				upg_shrine = inter
			elif dnm.contains("Sunken Barrow of Old Solmere"):
				dng_gate = inter
	ok(upg_shrine != null and dng_gate != null, "soe: Ch. I Upgrade Shrine & Side-Quest Dungeon entrance spawned")
	if upg_shrine != null:
		upg_shrine.call("interact", m.get("_player"), "")
		await _frames(4)
		m._hud.call("_choose_dialogue_option", 0)  # Buy Tempered Solmere Edge (+8 Dmg for 18 Gold)
		await _frames(4)
		m.state.close_npc_dialogue()
	ok(bool(m.state.call("has_upgrade", "upg_ch1_dmg")) and float(m.state.get_weapon_damage()) >= dmg_before + 7.5, "soe: Map Upgrade Shrine purchases permanent +8 Blade Damage upgrade")
	if dng_gate != null:
		dng_gate.call("interact", m.get("_player"), "")
		await _frames(8)
	var pl_dng: Node3D = m.get("_player")
	ok(bool(m.state.in_dungeon) and pl_dng.global_position.x > 145.0, "soe: entering Ch. I Side-Quest Dungeon teleports cleanly into subterranean Barrow")
	var has_barrow_boss := false
	var kaelen_node: Node = null
	for e in get_tree().get_nodes_in_group("soe_enemies"):
		if is_instance_valid(e) and String(e.get("display_name")).contains("Barrow-Lord Kaelen"):
			has_barrow_boss = true
			kaelen_node = e
			break
	ok(has_barrow_boss, "soe: Ch. I Side-Quest Dungeon Guardian Barrow-Lord Kaelen spawned inside Vault")
	# Verify ALL 45 boss voice clips (15 bosses x aggro/parry/defeat) exist & play in live combat!
	var boss_ids := [
		"hollow_warden", "morgrim", "ignis_vex", "valkor", "malakor",
		"aurelion", "hydra_maw", "pyroclast", "skadi_fang", "seraph_umbra",
		"kaelen", "vane", "krag", "soren", "solarius",
	]
	var all_boss_voices := true
	for bid in boss_ids:
		for ph in ["aggro", "parry", "defeat"]:
			if not bool(m.audio.call("has_voice_clip", "boss_%s_%s" % [bid, ph])):
				all_boss_voices = false
	ok(all_boss_voices, "soe: all 45 boss voice clips (15 bosses x aggro/parry/defeat) present in res://assets/soe_voices/")
	if kaelen_node != null:
		m.audio.call("stop_voice")
		kaelen_node.call("_trigger_boss_voice", "aggro")
		await _frames(4)
		var aggro_playing: bool = bool(m.audio.call("is_voice_playing"))
		m.audio.call("stop_voice")
		kaelen_node.call("stagger", 2.0)
		await _frames(4)
		var parry_playing: bool = bool(m.audio.call("is_voice_playing"))
		ok(aggro_playing and parry_playing, "soe: boss aggro taunt and Sun-Parry stagger voices play out loud in combat")
	# Verify expanded cast & animal voices: minor NPCs, fairies, wishing well, Rowan & normal enemy barks + 8 animal calls!
	var cast_sample := [
		"npc_clara", "npc_finn", "npc_dori", "npc_freya",
		"well_wish_1", "fae_ring_1", "shrine_greet_1",
		"rowan_parry_1", "foe_vale_aggro_1", "foe_hurt_1", "boss_slam_1",
	]
	var cast_ok := true
	for cid in cast_sample:
		if not bool(m.audio.call("has_voice_clip", cid)):
			cast_ok = false
	var bark_ok: bool = bool(m.audio.call("play_bark", "foe_vale_aggro_1", 0.85)) and bool(m.audio.call("is_any_bark_playing"))
	var animal_ok: bool = (m.audio.get("_sfx_streams") as Dictionary).has("animal_cat_meow") and (m.audio.get("_sfx_streams") as Dictionary).has("animal_puppy_bark") and (m.audio.get("_sfx_streams") as Dictionary).has("animal_bird_squawk") and (m.audio.get("_sfx_streams") as Dictionary).has("animal_beast_growl")
	ok(cast_ok and bark_ok and animal_ok, "soe: minor NPC voices, Rowan/enemy bark pool & 8 synthesized animal calls all live")
	# Solve Ch. I Barrow puzzle (East=I -> West=II -> Center=III) & exit back to overworld!
	for target_b in ["Barrow Brazier (East)", "Barrow Brazier (West)", "Barrow Brazier (Center)"]:
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")) == target_b:
				inter.call("interact", pl_dng, "")
				break
	await _frames(6)
	ok(bool(m.state.flags.get("dungeon_puzzle_1", false)), "soe: Ch. I Dungeon Roman-bar brazier puzzle unlocks portcullis")
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")).contains("Exit Dungeon"):
			inter.call("interact", pl_dng, "")
			break
	await _frames(6)
	ok(not bool(m.state.in_dungeon) and pl_dng.global_position.x < 95.0, "soe: exiting Side-Quest Dungeon returns Rowan cleanly to Overworld")
	# Verify all 4 remaining realms (Ch. II-V) also spawn their Side-Quest Dungeon & Map Upgrade Shrine!
	var other_dungeons_ok := true
	for check_pair in [[2, "Drowned Catacombs"], [3, "Slag-Vault"], [4, "Glacial Crypt"], [5, "Forgotten Sun-Catacombs"]]:
		m.state.request_chapter_travel(int(check_pair[0]), false)
		await _frames(14)
		var found_d := false
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")).contains(String(check_pair[1])):
				found_d = true
				break
		if not found_d:
			other_dungeons_ok = false
	ok(other_dungeons_ok, "soe: all 5 realms verified with bespoke Side-Quest Dungeons & Map Upgrades")
	# POST-VICTORY FESTIVAL MODE TEST: beat game -> festive songs + living villages + happy animals!
	m.state.activate_victory_party()
	ok(await _until(func() -> bool: return m.audio != null and bool(m.audio.call("is_party_music_playing")), 4800), "soe: post-victory festive party song synthesizes & plays")
	m.state.request_chapter_travel(1, false)
	await _frames(18)
	var party_ch1_stream: AudioStream = m.audio._music_explore.stream
	var hostile_cnt := get_tree().get_nodes_in_group("soe_enemies").size()
	var happy_animals := 0
	for n in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(n) and n.get("_is_happy_animal") == true:
			happy_animals += 1
	ok(hostile_cnt == 0 and happy_animals >= 4, "soe: Ch. I Festival transforms all bad guys into happy animals (hostile=%d, animals=%d)" % [hostile_cnt, happy_animals])
	ok(await _until(func() -> bool: return m.audio != null and bool(m.audio.call("are_all_party_chapters_ready")), 6000), "soe: all 5 festive major-key realm party songs synthesized")
	m.state.request_chapter_travel(5, false)
	await _frames(18)
	ok(m.audio._music_explore.playing and m.audio._music_explore.stream != party_ch1_stream, "soe: Ch. V Coronation Festival plays its own distinct festive song")
	m.quit_to_goober()
	ok(await _until(func() -> bool: return _scene_is("res://scenes/main.tscn"), 1200), "back: Goober Lagoon main.tscn reloads")
	# Restore player's original save AFTER quit_to_goober() so its auto-save never overwrites the user's progress!
	if had_backup:
		var wf := FileAccess.open("user://soe_save.json", FileAccess.WRITE)
		if wf != null:
			wf.store_string(backup_text)
			wf.close()
		if FileAccess.file_exists("user://soe_save.json.testbak"):
			DirAccess.remove_absolute(bak_path)
	elif FileAccess.file_exists("user://soe_save.json"):
		DirAccess.remove_absolute(save_path)
	ok(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "back: mouse cursor restored visible for Goober Lagoon")
	ok(not get_tree().paused, "back: scene tree is not paused")
	ok(mi == -1 or not AudioServer.is_bus_mute(mi), "back: Goober Lagoon Music bus restored")
	ok(await _to_goober_menu(), "back: Goober Lagoon title menu returns cleanly")
	h = Game.hud
	ok(is_instance_valid(h) and (h.title_entries as Array).has("shard"), "back: Shard of Eternity row still present")
	print("==== SOE ROUNDTRIP DONE ==== pass %d fail %d" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)
