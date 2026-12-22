extends Node
## Muted Forward Plus desktop screenshot tour verifying ALL 10 v2 upgrades across the 5 Realms!
## Run: godot --audio-driver Dummy --path gooberlagoonwinter2026 res://scenes/soe_shots.tscn -- --out=<dir>

var _driver := false
var _out_dir := ""


func _ready() -> void:
	if _driver:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_run.call_deferred()
		return
	var d = (get_script() as GDScript).new()
	d._driver = true
	d.name = "SoeShotsDriver"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			d._out_dir = arg.substr(6)
	get_tree().root.add_child.call_deferred(d)


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(fname: String) -> void:
	await _wait_frames(12)
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(fname)
	img.save_png(path)
	print("SHOT:", path)


func _run() -> void:
	if _out_dir == "":
		_out_dir = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)

	# Back up player save if present, start clean so Title Screen shows [Locked] Chapters II-V!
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

	get_tree().change_scene_to_file("res://scenes/shard_of_eternity.tscn")
	await _wait_frames(22)

	var main_n := get_tree().get_first_node_in_group("soe_main")
	var st: Node = main_n.get("state")
	var hud: CanvasLayer = main_n.get("_hud")
	var player: CharacterBody3D = main_n.get("_player")

	# 1. Title Screen showing [Locked] Chapters II-V!
	await _snap("01_title_locked_realms.png")

	# Start gameplay, equip progression items & 5 satchel items for numbered [1]-[5] display!
	hud.call("_on_start_pressed")
	await _wait_frames(10)
	st.has_shard = true
	st.weapon_tier = 3
	st.blade_sharpened = true
	st.grant_sun_amulet()
	st.grant_sun_shield()
	st.add_item("hearth_bread")
	st.add_item("bronze_gnomon")
	st.add_item("mooncap")
	st.add_item("sun_herb")
	st.add_item("hearth_tonic")
	st.state_changed.emit()

	# Ignite the Forge Yard Fire Beacon in Ch. I so it blazes warmly right next to Rowan!
	for node in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(node) and String(node.get("display_name")) == "Forge Yard Fire Beacon":
			node.call("interact", player, "")
			break
	await _wait_frames(8)

	# 2. CLOSE-UP PORTRAIT OF ROWAN'S NEW SCULPTED & PAINTED FACE! (Balanced twilight & warm firelight!)
	hud.set("_narrator_timer", 0.01)
	if hud.get("_narrator_panel") != null:
		hud.get("_narrator_panel").visible = false
	player.global_position = Vector3(-5.6, 0.25, 25.2)
	var mroot: Node3D = player.get("_model_root")
	if mroot != null:
		mroot.rotation.y = 0.55
	player.set("_cam_yaw", PI + 0.55)
	player.set("_cam_pitch", 0.02)
	player.set("_cam_dist", 1.32)
	await _snap("02_rowan_face_closeup.png")

	# 18. COMBAT VERIFICATION: ROWAN SHIELD-BLOCKING FORWARD (-Z) WITH ACTIVE 3D SUN-PARRY RING!
	player.global_position = Vector3(-1.5, 0.25, 20.5)
	if mroot != null:
		mroot.rotation.y = 0.0
	player.set("_cam_yaw", 2.15)
	player.set("_cam_pitch", -0.14)
	player.set("_cam_dist", 3.2)
	player.set("_rmb_blocking", true)
	await _wait_frames(12)
	player.set("_block_held_time", 0.06)
	await _wait_frames(2)
	var img_sh := get_viewport().get_texture().get_image()
	var path_sh := _out_dir.path_join("18_rowan_shield_block_forward.png")
	img_sh.save_png(path_sh)
	print("SHOT:", path_sh)
	player.set("_rmb_blocking", false)

	# 19. COMBAT VERIFICATION: ROWAN SWORD-SWINGING FORWARD (-Z) MID-COMBO FROM SIDE-3/4 ANGLE!
	player.set("_cam_yaw", 1.55)
	player.set("_cam_dist", 3.4)
	player.set("_attack_cooldown", 0.0)
	player.set("_combo_step", 0)
	player.call("_try_attack")
	await _wait_frames(3)
	var img_sw := get_viewport().get_texture().get_image()
	var path_sw := _out_dir.path_join("19_rowan_sword_swing_forward.png")
	img_sw.save_png(path_sw)
	print("SHOT:", path_sw)
	await _wait_frames(14)

	# 20. SCENIC SOLMERE VILLAGE: BLENDER COTTAGES, KERBSTONES, SUN-DIAL, LANTERNS, HEALING SPRING & GARRICK!
	player.global_position = Vector3(0.0, 0.25, 24.5)
	player.set("_cam_yaw", 0.06)
	player.set("_cam_pitch", -0.20)
	player.set("_cam_dist", 9.2)
	await _snap("20_solmere_village_blender_world.png")

	# 21. CH. I WIZARD ALDRIC'S TOWER, ALCHEMY CAULDRON & ILLUMINATED GRIMOIRE LECTERN!
	hud.set("_narrator_timer", 0.01)
	if hud.get("_narrator_panel") != null:
		hud.get("_narrator_panel").visible = false
	player.global_position = Vector3(-18.8, 0.25, 7.5)
	player.set("_cam_yaw", 1.25)
	player.set("_cam_pitch", -0.16)
	player.set("_cam_dist", 7.6)
	await _snap("21_ch1_aldric_tower_cauldron.png")

	# 22. CH. I SUN-DIAL, BAKER BRAM & SCULPTED STONE BREAD OVEN!
	player.global_position = Vector3(2.8, 0.25, 11.2)
	player.set("_cam_yaw", -1.95)
	player.set("_cam_pitch", -0.16)
	player.set("_cam_dist", 6.8)
	await _snap("22_ch1_bakery_oven_sundial.png")

	# 23. CH. I STONE ARCH BRIDGE & SPINNING OAK WATERMILL WHEEL!
	player.global_position = Vector3(19.0, 0.25, 10.6)
	player.set("_cam_yaw", -1.18)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 5.8)
	await _snap("23_ch1_watermill_bridge_wheel.png")

	# 3. LIT GPU FIRE BEACON UP CLOSE + SIDE-DOCKED DIALOGUE BOX + NUMBERED SATCHEL [1]-[5]!
	if mroot != null:
		mroot.rotation.y = 0.0
	player.global_position = Vector3(-7.8, 0.25, 26.8)
	player.set("_cam_yaw", 0.36)
	player.set("_cam_pitch", -0.16)
	player.set("_cam_dist", 5.8)
	st.narrate("The ancient Forge Yard Fire Beacon roars to life, spilling sparks across the cobblestones and pushing back Solmere's twilight mist.", "Narrator", 9.0, Vector3(-9.2, 1.8, 22.8))
	await _snap("03_fire_beacon_side_hud_inventory.png")

	# 4. CHAPTER I MYSTICAL BEAST: AURELION, THE STAG-WRAITH + GOLDEN PARRY GUARD RING!
	hud.set("_narrator_timer", 0.01)
	if hud.get("_narrator_panel") != null:
		hud.get("_narrator_panel").visible = false
	player.global_position = Vector3(-56.0, 0.25, 31.8)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 7.2)
	st.update_boss(true, "Aurelion, the Stag-Wraith", 140.0, 140.0)
	await _snap("04_ch1_aurelion_stag_parry.png")
	st.update_boss(false, "", 0.0, 1.0)

	# 5. CHAPTER II EXPANDED 4x MARSHES: HYDRA-MAW, THE BOG LEVIATHAN!
	st.request_chapter_travel(2, true)
	await _wait_frames(18)
	player = main_n.get("_player")
	player.global_position = Vector3(-28.0, 0.25, 49.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 7.6)
	st.update_boss(true, "Hydra-Maw, the Bog Leviathan", 165.0, 165.0)
	await _snap("05_ch2_hydra_bog_beast.png")
	st.update_boss(false, "", 0.0, 1.0)

	# 24. CH. II MOON-MIRROR POOL (SCULPTED CRESCENT MIRRORS, PRISM PEDESTAL & SWAMP LOTUS)!
	player.global_position = Vector3(-36.0, 0.25, 16.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.24)
	player.set("_cam_dist", 8.6)
	await _snap("24_ch2_moon_mirrors_pool.png")

	# 6. CHAPTER III EXPANDED 4x EMBER FORGES: 3D PRESSURE-BAR SLUICE GAUGES!
	st.request_chapter_travel(3, true)
	await _wait_frames(18)
	player = main_n.get("_player")
	player.global_position = Vector3(0.0, 0.25, 51.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.20)
	player.set("_cam_dist", 8.2)
	await _snap("06_ch3_sluice_gauges.png")

	# 7. CHAPTER III MYSTICAL BEAST: PYROCLAST, THE MAGMA WYRM (WINGED DRAGON)!
	player.global_position = Vector3(-40.0, 0.25, 16.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 7.8)
	st.update_boss(true, "Pyroclast, the Magma Wyrm", 195.0, 195.0)
	await _snap("07_ch3_pyroclast_wyrm.png")
	st.update_boss(false, "", 0.0, 1.0)

	# 25. CH. III GREAT SUN-ANVIL & TOWERING DWARVEN FOUNDRY ARCHES!
	player.global_position = Vector3(0.0, 0.25, 13.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 8.0)
	await _snap("25_ch3_sun_anvil_dwarven_arches.png")

	# 8. CHAPTER IV EXPANDED 4x FROZEN SPIRE: ASTRONOMER LYRA + FIRE BEACON + SPOKEN DIALOGUE OPTIONS!
	st.request_chapter_travel(4, true)
	await _wait_frames(18)
	player = main_n.get("_player")
	player.global_position = Vector3(1.8, 0.25, 65.2)
	player.set("_cam_yaw", -0.34)
	player.set("_cam_pitch", -0.16)
	player.set("_cam_dist", 6.2)
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")) == "Astronomer Lyra":
			inter.call("interact", player, "")
			break
	await _snap("08_ch4_lyra_spoken_dialogue_options.png")
	st.close_npc_dialogue()

	# 26. CH. IV STAR-CLOCK OBSERVATORY (ARMILLARY ORRERIES, TRIPLANAR MARBLE & FROSTED PINES)!
	player.global_position = Vector3(0.0, 0.25, 35.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.20)
	player.set("_cam_dist", 8.4)
	await _snap("26_ch4_star_clock_orrery.png")

	# 9. CHAPTER V EXPANDED 4x SANCTUARY: SERAPH-UMBRA, ECLIPSE GRIFFIN!
	st.request_chapter_travel(5, true)
	await _wait_frames(18)
	player = main_n.get("_player")
	player.global_position = Vector3(-26.0, 0.25, 52.0)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 7.8)
	st.update_boss(true, "Seraph-Umbra, Eclipse Griffin", 240.0, 240.0)
	await _snap("09_ch5_seraph_eclipse_griffin.png")
	st.update_boss(false, "", 0.0, 1.0)

	# 27. CH. V ALTAR OF ETERNITY (SCULPTED GOLDEN MASK OF ETERNITY & GOTHIC STAINED GLASS)!
	player.global_position = Vector3(0.0, 0.25, -54.0)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.14)
	player.set("_cam_dist", 7.8)
	await _snap("27_ch5_altar_mask_stained_glass.png")

	# 10. 4x MAP & CHRONICLE WITH OPT-IN "STUCK? ASK LUMINA FOR A HINT" BUTTON + DUNGEON/UPGRADE PINS!
	hud.call("_open_journal_tab", 0)
	await _snap("10_map_4x_and_opt_in_hint.png")

	# 16. NEW QOL: GEAR, RELICS & LIVE COMBAT STATS SHEET [G]!
	st.grant_frostfire_lantern()
	st.grant_golem_ring()
	st.add_coins(120)
	st.call("purchase_upgrade", "upg_ch1_dmg", 18, "Tempered Solmere Edge", "+8 Blade Dmg")
	hud.call("_set_journal_tab", 1)
	await _snap("16_gear_relics_stats_sheet.png")
	hud.call("_toggle_journal")

	# 17. NEW QOL: SATCHEL ITEM CLARITY BAR + LIVE SUN-PARRY READY BADGE!
	st.select_item("hearth_tonic")
	player.set("_rmb_blocking", true)
	player.set("_block_held_time", 0.12)
	await _snap("17_satchel_clarity_and_parry_badge.png")
	player.set("_rmb_blocking", false)
	st.select_item("")

	# 13. CH. I MAP UPGRADE SHRINE & LIVE GOLD UPGRADE MENU!
	st.request_chapter_travel(1, false)
	await _wait_frames(18)
	player = main_n.get("_player")
	st.add_coins(120)
	player.global_position = Vector3(-5.2, 0.25, 31.8)
	player.set("_cam_yaw", 0.72)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 6.2)
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")).contains("Torin's Sun-Forge"):
			inter.call("interact", player, "")
			break
	await _snap("13_ch1_upgrade_shrine_menu.png")
	st.close_npc_dialogue()

	# 14. CH. I SIDE-QUEST DUNGEON INTERIOR: SUNKEN BARROW OF OLD SOLMERE (TORCHLIT PUZZLE HALL)!
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")).contains("Sunken Barrow of Old Solmere"):
			inter.call("interact", player, "")
			break
	await _wait_frames(14)
	player.global_position = Vector3(160.0, 0.25, -4.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.16)
	player.set("_cam_dist", 5.8)
	await _snap("14_ch1_sunken_barrow_dungeon.png")

	# 15. CH. IV SIDE-QUEST DUNGEON INTERIOR: GLACIAL CRYPT OF THE STAR-WATCHERS (GUARDIAN VAULT)!
	st.request_chapter_travel(4, false)
	await _wait_frames(18)
	player = main_n.get("_player")
	for inter in get_tree().get_nodes_in_group("soe_interactables"):
		if is_instance_valid(inter) and String(inter.get("display_name")).contains("Glacial Crypt"):
			inter.call("interact", player, "")
			break
	await _wait_frames(14)
	# Unlock Ch. IV Star-Crypt puzzle (Center=1 -> West=2 -> East=3) and showcase Guardian Vault!
	for tb in ["Star-Chime Pillar (Center)", "Star-Chime Pillar (West)", "Star-Chime Pillar (East)"]:
		for inter in get_tree().get_nodes_in_group("soe_interactables"):
			if is_instance_valid(inter) and String(inter.get("display_name")) == tb:
				inter.call("interact", player, "")
				break
	await _wait_frames(20)
	player.global_position = Vector3(160.0, 0.25, -24.0)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 5.8)
	await _snap("15_ch4_glacial_crypt_vault.png")

	# 11. POST-VICTORY FESTIVAL MODE: SOLMERE VILLAGE ALIVE + BANQUET + BUNTING + HAPPY ANIMALS!
	st.activate_victory_party()
	st.request_chapter_travel(1, false)
	await _wait_frames(24)
	player = main_n.get("_player")
	hud.set("_narrator_timer", 0.01)
	if hud.get("_narrator_panel") != null:
		hud.get("_narrator_panel").visible = false
	player.global_position = Vector3(0.0, 0.25, 25.0)
	player.set("_cam_yaw", 0.04)
	player.set("_cam_pitch", -0.20)
	player.set("_cam_dist", 9.0)
	await _snap("11_party_solmere_village_alive.png")

	# 12. POST-VICTORY FESTIVAL MODE: CH. V HIGH CASTLE CORONATION PARTY!
	st.request_chapter_travel(5, false)
	await _wait_frames(24)
	player = main_n.get("_player")
	hud.set("_narrator_timer", 0.01)
	if hud.get("_narrator_panel") != null:
		hud.get("_narrator_panel").visible = false
	player.global_position = Vector3(0.0, 0.25, 64.5)
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.18)
	player.set("_cam_dist", 8.5)
	await _snap("12_party_ch5_coronation.png")

	# Restore original player save or clean up test save
	if had_backup:
		var wf := FileAccess.open("user://soe_save.json", FileAccess.WRITE)
		if wf != null:
			wf.store_string(backup_text)
			wf.close()
		if FileAccess.file_exists("user://soe_save.json.testbak"):
			DirAccess.remove_absolute(bak_path)
	elif FileAccess.file_exists("user://soe_save.json"):
		DirAccess.remove_absolute(save_path)

	print("==== SOE SHOTS DONE ====")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit(0)
