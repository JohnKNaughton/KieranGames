extends Node
## Automated Multi-Controller, Button-Prompt & Exported-PCK Asset Certification Test!
## Runs cleanly both from project source AND directly inside the exported Windows .exe!

const STAGES := preload("res://scripts/slop_stages.gd")
const BANK_CLS := preload("res://scripts/tsi_question_bank.gd")
const SOE_ASSETS := preload("res://scripts/soe_assets.gd")
const SOE_AUDIO := preload("res://scripts/soe_audio.gd")
const SOE_STATE := preload("res://scripts/soe_state.gd")
const SOE_HUD := preload("res://scripts/soe_hud.gd")
const BS_INPUT := preload("res://scripts/bs_input.gd")
const BS_LOBBY := preload("res://scripts/bs_lobby.gd")
const SLOP_SCN := preload("res://scenes/slop_bros.tscn")
const SLOP_AUDIO := preload("res://scripts/slop_audio.gd")

var _pass := 0
var _fail := 0


func _ok(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  ok   " + msg)
	else:
		_fail += 1
		print("  FAIL " + msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	# 1. Controller Brand Detection across PlayStation, Xbox, & Nintendo Switch Pro!
	_ok(Game.detect_pad_brand("DualSense Wireless Controller") == "playstation", "pad: detects DualSense as playstation")
	_ok(Game.detect_pad_brand("PS4 Controller") == "playstation", "pad: detects PS4 Controller as playstation")
	_ok(Game.detect_pad_brand("Xbox Wireless Controller") == "xbox", "pad: detects Xbox Wireless Controller as xbox")
	_ok(Game.detect_pad_brand("XInput Gamepad") == "xbox", "pad: detects generic XInput as xbox")
	_ok(Game.detect_pad_brand("Nintendo Switch Pro Controller") == "nintendo", "pad: detects Switch Pro as nintendo")

	# 2. Goober Lagoon Adaptive Glyphs (Keyboard+Mouse, PlayStation, Xbox, Nintendo)!
	var prev_gl := str(Game.settings.get("glyphs", "auto"))
	var prev_up := bool(Game.using_pad)
	var prev_pn := str(Game.pad_name)

	Game.settings["glyphs"] = "auto"
	Game.using_pad = false
	_ok(Game.btn("jump") == "[Space]" and Game.btn("interact") == "[E]" and Game.btn("cancel").contains("Esc"), "goober: KB/M glyphs accurate (jump=%s cancel=%s)" % [Game.btn("jump"), Game.btn("cancel")])

	Game.using_pad = true
	Game.pad_name = "DualSense Wireless Controller"
	_ok(Game.btn("jump") == "[✕]" and Game.btn("attack") == "[□]" and Game.btn("roll") == "[○]" and Game.btn("interact") == "[△]" and Game.btn("aim") == "[L2]", "goober: PlayStation glyphs accurate")

	Game.pad_name = "Xbox Series X Controller"
	_ok(Game.btn("jump") == "[A]" and Game.btn("attack") == "[X]" and Game.btn("roll") == "[B]" and Game.btn("interact") == "[Y]" and Game.btn("aim") == "[LT]", "goober: Xbox glyphs accurate")

	Game.pad_name = "Nintendo Switch Pro Controller"
	_ok(Game.btn("jump") == "[B]" and Game.btn("attack") == "[Y]" and Game.btn("roll") == "[A]" and Game.btn("interact") == "[X]" and Game.btn("aim") == "[ZL]", "goober: Nintendo glyphs accurate")

	# 3. Super Slop Bros Multi-Controller Glyphs & Final Smash Prompt Accuracy!
	var ssb := SLOP_SCN.instantiate()
	add_child(ssb)
	await get_tree().process_frame
	Game.pad_name = "DualSense Wireless Controller"
	var pg_ps: Dictionary = ssb._pad_glyphs(-1)
	Game.pad_name = "Xbox Wireless Controller"
	var pg_xb: Dictionary = ssb._pad_glyphs(-1)
	Game.pad_name = "Nintendo Switch Pro Controller"
	var pg_ns: Dictionary = ssb._pad_glyphs(-1)
	_ok(pg_ps["jump"] == "✕" and pg_ps["spc"] == "○" and pg_ps["lb"] == "L1", "slop: PlayStation pad glyphs accurate")
	_ok(pg_xb["jump"] == "A" and pg_xb["spc"] == "B" and pg_xb["lb"] == "LB", "slop: Xbox pad glyphs accurate")
	_ok(pg_ns["jump"] == "B" and pg_ns["spc"] == "A" and pg_ns["lb"] == "L", "slop: Nintendo pad glyphs accurate")
	ssb.queue_free()
	await get_tree().process_frame

	# 4. Bioslop Input & Lobby Adaptive Prompts (Keyboard + Multi-Controller)!
	BS_INPUT.clear_fake()
	BS_INPUT.press(100, "fire", 2)
	BS_INPUT.press(100, "jump", 2)
	var b_inp: Dictionary = BS_INPUT.read(100)
	_ok(bool(b_inp["fire"]) and bool(b_inp["jump"]), "bioslop: virtual pad input read registers fire & jump cleanly")
	BS_INPUT.clear_fake()
	var lob := BS_LOBBY.new()
	add_child(lob)
	Game.pad_name = "Xbox Wireless Controller"
	var lg_xb: Dictionary = lob._pad_g()
	var h_xb: String = lob._adapt_help("□  (or R1 / R2)", lg_xb)
	_ok(lg_xb["ok"] == "A" and lg_xb["back"] == "B" and h_xb == "X  (or RB / RT)", "bioslop: lobby & How-To-Play prompts adapt cleanly to Xbox (%s)" % h_xb)
	lob.queue_free()

	# 5. Shard of Eternity Adaptive Prompts, Consumable Gamepad Cue & Pause Nav!
	var st := SOE_STATE.new()
	add_child(st)
	var sh := SOE_HUD.new()
	sh.state = st
	add_child(sh)
	await get_tree().process_frame
	Game.pad_name = "Xbox Wireless Controller"
	st.controller_name = "Xbox Wireless Controller"
	st.input_mode = "gamepad"
	st.inventory.append("hearth_bread")
	st.selected_item_id = "hearth_bread"
	sh._refresh_hud()
	_ok(st.pad_btn("interact") == "A" and st.pad_btn("attack") == "X" and st.pad_btn("sun_sight") == "Y", "soe: Xbox button labels accurate")
	_ok(sh._selected_banner.text.contains("D-Pad ↑"), "soe: consumable satchel banner shows [D-Pad ↑] on gamepad (never wrong X key!)")
	st.input_mode = "kbm"
	sh._refresh_hud()
	_ok(sh._selected_banner.text.contains("Press X"), "soe: consumable satchel banner shows [Press X] on keyboard/mouse")
	st.in_title_screen = false
	sh._toggle_pause()
	var pf0: int = sh._pause_focus_idx
	sh._move_pause_focus(1)
	_ok(sh._pause_panel.visible and sh._pause_focus_idx == pf0 + 1, "soe: pause menu supports keyboard/controller focus navigation")
	sh._toggle_pause()
	sh.queue_free()
	st.queue_free()
	await get_tree().process_frame

	# Restore Game settings state
	Game.settings["glyphs"] = prev_gl
	Game.using_pad = prev_up
	Game.pad_name = prev_pn

	# 6. CRITICAL EXPORTED-PCK ASSET INTEGRITY CHECKS (ALL 5 ASSET FAMILIES)!
	var clips_ok := 0
	for cp in [
		"res://assets/launcher_previews/goober_1.webp", "res://assets/launcher_previews/goober_2.webp",
		"res://assets/launcher_previews/johnbox_1.webp", "res://assets/launcher_previews/johnbox_2.webp",
		"res://assets/launcher_previews/bioslop_1.webp", "res://assets/launcher_previews/bioslop_2.webp",
		"res://assets/launcher_previews/shard_1.webp", "res://assets/launcher_previews/shard_2.webp",
	]:
		var tex: Texture2D = null
		if FileAccess.file_exists(cp):
			var b := FileAccess.get_file_as_bytes(cp)
			var im := Image.new()
			if im.load_webp_from_buffer(b) == OK:
				tex = ImageTexture.create_from_image(im)
		if tex == null and ResourceLoader.exists(cp):
			tex = load(cp) as Texture2D
		if tex != null and tex.get_width() > 32:
			clips_ok += 1
	_ok(clips_ok == 8, "pck: all 8 launcher preview .webp strips load cleanly (%d/8)" % clips_ok)

	var st_ok := 0
	for si in STAGES.count():
		var t_st := STAGES.load_bg_texture(STAGES.get_stage(si))
		if t_st != null and t_st.get_width() > 256:
			st_ok += 1
	_ok(st_ok == 8, "pck: all 8 Super Slop Bros AAA stage artworks load cleanly (%d/8)" % st_ok)

	var bank := BANK_CLS.new()
	var atlas: Dictionary = BANK_CLS.ul_atlas()
	_ok(BANK_CLS.all_questions().size() >= 3000 and atlas.get("nodes", []).size() >= 3000, "pck: Trivia Survival Island 3,010-question JSON bank & 2D/3D UL atlas load cleanly (%d qs)" % BANK_CLS.all_questions().size())
	var m_atlas: Dictionary = BANK_CLS.ul_atlas("mcat")
	_ok(BANK_CLS.all_questions("mcat").size() >= 1400 and m_atlas.get("nodes", []).size() >= 1400, "pck: MCAT Mode California-rigor JSON bank & 2D/3D UL atlas load cleanly (%d qs)" % BANK_CLS.all_questions("mcat").size())
	var _b_ref = bank

	var glb_ok := 0
	for gn in ["rowan_torso", "sword_starlight", "shield_sun", "alchemy_cauldron"]:
		var inst := SOE_ASSETS.instantiate(gn)
		if inst != null:
			glb_ok += 1
			inst.free()
	_ok(glb_ok == 4 and FileAccess.file_exists("res://assets/soe/game_meta.json"), "pck: Shard of Eternity Blender .glb meshes & game_meta.json load cleanly (%d/4)" % glb_ok)

	var sa := SOE_AUDIO.new()
	add_child(sa)
	var v_ok := 0
	for vc in ["aldric_ch1_greet", "corvus_greet", "borin_greet", "lyra_greet"]:
		if sa.has_voice_clip(vc) and sa._load_voice_stream(vc) != null:
			v_ok += 1
	_ok(v_ok == 4, "pck: Shard of Eternity spoken .mp3 voice clips load cleanly (%d/4)" % v_ok)
	sa.queue_free()

	# 8. Goober Lagoon v1.6: Ghibli Seaplane, 4 new knockoff islands + music, and pre-explored full-archipelago Sea Chart
	var sea_sc = load("res://scripts/ghibli_seaplane.gd")
	_ok(sea_sc != null and sea_sc.has_method("build_gullhaven_cove"), "goober v1.6: Ghibli Seaplane (Mackerel Express + Chef Toro) loads cleanly")
	var k_ok := 0
	for ks in ["res://scripts/skater_island.gd", "res://scripts/mirrors_island.gd", "res://scripts/katamari_island.gd", "res://scripts/crazycab_island.gd"]:
		var sc = load(ks)
		if sc != null and sc.has_method("song") and not (sc.call("song") as Dictionary).is_empty():
			k_ok += 1
	_ok(k_ok == 4, "goober v1.6: all 4 knockoff islands (THPS2, Mirror's Edge, Katamari, Crazy Taxi) + music load cleanly (%d/4)" % k_ok)
	var mv_cls = load("res://scripts/ui_widgets.gd").MapView
	_ok(bool(mv_cls.CHART_ALL_EXPLORED) and "skater" in mv_cls.CUSTOM_KINDS and "mirrors" in mv_cls.CUSTOM_KINDS and "katamari" in mv_cls.CUSTOM_KINDS and "crazycab" in mv_cls.CUSTOM_KINDS, "goober v1.6: Sea Chart starts all-explored & zoomed out to full archipelago")

	await get_tree().process_frame
	STAGES.clear_cache()
	SLOP_AUDIO.clear_shared_cache()
	print("\n==== ITCH CERT TEST SUMMARY: %d PASS, %d FAIL ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
