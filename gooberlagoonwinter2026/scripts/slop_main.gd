extends Node2D
## SUPER SLOP BROS — Deluxe 8-Player Competitive Melee Platform Fighter!
## ALL 240 knockoff fighters displayed statically on an 8-tier pre-baked concert stage (144 FPS!),
## cel-shaded bespoke cartoon character designs x 4 palettes, 8 AAA handcrafted stages, Melee tech,
## Free-For-All, Teams (w/ Share-Stock), Boss Raid, Training Lab & Broadcast Smash UI!

const ROSTER := preload("res://scripts/slop_roster.gd")
const ART := preload("res://scripts/slop_art.gd")
const STAGES := preload("res://scripts/slop_stages.gd")
const AUDIO_SCR := preload("res://scripts/slop_audio.gd")
const FIGHTER_SCR := preload("res://scripts/slop_fighter.gd")
const UI := preload("res://scripts/ui_kit.gd")

const MAX_PLAYERS := 8
const CROWD_COLS := 30
const CROWD_ROWS := 8
const PROFILE_PATH := "user://slop_profile.json"
const VOL_NAMES := ["OFF", "LOW", "MED", "FULL"]

# Game flow states: "css" | "stage" | "battle" | "results"
var screen_state: String = "css"
var paused: bool = false
var pause_sel: int = 0
var pause_slot: int = 0
var results_sel: int = 0
var results_lock_t: float = 0.0
var music_lvl: int = 3
var sfx_lvl: int = 3
var profile: Dictionary = {"matches": 0, "best_combo": 0, "fighters": {}, "prefs": {}}
var ko_toast_msg: String = ""
var ko_toast_t: float = 0.0
var _prev_ko_msg: String = ""
var new_combo_record: bool = false
var first_blood_done: bool = false
var overdrive_active: bool = false
var entrance_land_sfx_done: bool = false
var hype_banner_title: String = ""
var hype_banner_sub: String = ""
var hype_banner_col: Color = Color("ffe855")
var hype_banner_t: float = 0.0

# Match rules
var rule_mode: String = "stock" # "stock" | "time" | "stamina" | "boss"
var team_mode: bool = false
var items_enabled: bool = false
var item_freq: int = 0 # 0=OFF, 1=MED, 2=HIGH (CHAOS!)
var hazards_on: bool = true
var training_mode: bool = false
var show_hitboxes: bool = false
var dummy_mode: int = 0 # 0=STAND, 1=JUMP, 2=EVADE, 3=FIGHT
var stock_count: int = 3
var time_mins: int = 2
var stamina_hp: int = 150
var selected_stage: int = 0
var stage_cursor: int = 0
var stage_music_idx: int = 0 # 0 = STAGE DEFAULT, 1..N = AUDIO_SCR.BGM_CATALOG[idx - 1]

# CSS live 240-fighter stage state
var css_cat: int = 0
var css_search: String = ""
var search_focused: bool = false
var active_edit_slot: int = 0
var css_hover_fid: int = -1
var css_t: float = 0.0
var crowd_agents: Array = []
var _mouse_pos: Vector2 = Vector2(-999.0, -999.0)

# 8 Player Slot configs
var slots: Array = []
var _prev_btns: Dictionary = {}
var _latched_presses: Dictionary = {}
var _c_armed: Dictionary = {}
var _ui_cd: Dictionary = {}
var _auto_join_t: float = 0.0

# Live Battle state
var fighters: Array = []
var projs: Array = []
var items: Array = []
var assists: Array = []
var vfx: Array = []
var boss: Dictionary = {}
var battle_t: float = 0.0
var item_spawn_t: float = 4.0
var sudden_death: bool = false
var sd_bomb_t: float = 0.0
var last_launch_spd: float = 0.0
var last_launch_v: Vector2 = Vector2.ZERO
var last_launch_p: Vector2 = Vector2.ZERO
var last_launch_arc_t: float = 0.0
var last_combo_n: int = 0
var last_combo_dmg: float = 0.0
var crowd_cd: float = 0.0
var countdown_t: float = 0.0
var game_end_t: float = 0.0
var kill_flash: float = 0.0
var final_cutin: Dictionary = {}
var ko_zoom_t: float = 0.0
var ko_zoom_pos: Vector2 = Vector2.ZERO
var _haz_cds: Dictionary = {}
var _last_stad_mode: String = "neutral"
var _last_stage_phase: String = ""
var _last_strafe_cyc: int = -1
var _fired_stage_uids: Dictionary = {}
var last_ko_msg: String = ""
var winner_text: String = ""
var winner_slots: Array = []
var cam_pos: Vector2 = Vector2(0.0, 20.0)
var prev_cam_pos: Vector2 = Vector2(0.0, 20.0)
var cam_zoom: float = 1.0
var prev_cam_zoom: float = 1.0
var _render_alpha: float = 1.0
var shake_mag: float = 0.0

# Audio & Canvas layers
var audio: Node = null
var ui_layer: CanvasLayer = null
var ui_canvas: Control = null
var _hit_rects: Array = []

# GPU SubViewport caches (4x MSAA + supersampled!) for 144+ FPS razor-sharp rendering!
var _css_crowd_vp: SubViewport = null
var _css_crowd_baker: Control = null
var _css_cache_size: Vector2i = Vector2i.ZERO
var _css_cache_key: String = ""
var _css_bake_stage_r: Rect2 = Rect2()
var _css_bake_vp_size: Vector2 = Vector2(1600.0, 900.0)
var _css_dirty: bool = true
var _css_last_vp: Vector2 = Vector2.ZERO
var _match_set_cache: Dictionary = {}
var _match_set_key: String = "__init__"

# Static Stage Geometry Cache (1 GPU quad instead of 350+ draw calls/frame!)
var _stage_static_vp: SubViewport = null
var _stage_static_baker: Control = null
var _stage_cache_key: String = ""
var _stage_bake_bounds: Rect2 = Rect2(-800.0, -260.0, 1600.0, 700.0)
var _stage_bake_idx: int = -1
var _stage_bake_smode: String = "neutral"

# 8-Slot Portrait Texture Atlas Cache (1024x128 @ 4x MSAA -> 1 GPU batch instead of 900+ HUD draw calls/frame!)
var _portrait_vp: SubViewport = null
var _portrait_baker: Control = null
var _portrait_cache_key: String = ""
var _portrait_entries: Array = [] # [{fid, alt}] x 8 slots


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	audio = AUDIO_SCR.new()
	add_child(audio)
	_load_profile()
	audio.set_music_level(music_lvl)
	audio.set_sfx_level(sfx_lvl)
	audio.play_music("menu")

	var starter_ids := [0, 13, 10, 134, 16, 11, 204, 198]
	for i in MAX_PLAYERS:
		var kind := "human" if i == 0 else ("cpu" if i <= 3 else "off")
		var dev := -1 if i == 0 else -99
		var sfid: int = int(starter_ids[i]) % ROSTER.count()
		slots.append({
			"slot": i,
			"kind": kind,
			"device": dev,
			"cpu_lvl": 5,
			"team": i % 2,
			"alt": 0,
			"fighter_id": sfid,
			"random": false,
			"cursor": sfid,
		})

	_init_crowd_agents()

	var pads := Input.get_connected_joypads()
	for pi in mini(pads.size(), MAX_PLAYERS):
		var dev_id: int = int(pads[pi])
		slots[pi]["kind"] = "human"
		slots[pi]["device"] = dev_id

	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	ui_canvas = Control.new()
	ui_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ui_canvas.draw.connect(_draw_ui)
	ui_layer.add_child(ui_canvas)

	_init_gpu_caches()


func _init_gpu_caches() -> void:
	# 1. Static 240-Fighter CSS Roster Stage Cache (1.5x supersampled + 4x MSAA, baked ONCE per filter/resize!)
	_css_crowd_vp = SubViewport.new()
	_css_crowd_vp.transparent_bg = true
	_css_crowd_vp.disable_3d = true
	_css_crowd_vp.msaa_2d = Viewport.MSAA_4X
	_css_crowd_vp.size = Vector2i(1920, 930)
	_css_crowd_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_css_crowd_vp)
	_css_crowd_baker = Control.new()
	_css_crowd_baker.size = Vector2(1920.0, 930.0)
	_css_crowd_baker.draw.connect(_bake_css_crowd_static)
	_css_crowd_vp.add_child(_css_crowd_baker)
	_css_dirty = true

	# 2. Static Battle Stage Architecture Cache (4x MSAA, baked ONCE per stage/biome -> 1 GPU quad!)
	_stage_static_vp = SubViewport.new()
	_stage_static_vp.transparent_bg = true
	_stage_static_vp.disable_3d = true
	_stage_static_vp.msaa_2d = Viewport.MSAA_4X
	_stage_static_vp.size = Vector2i(1920, 960)
	_stage_static_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage_static_vp)
	_stage_static_baker = Control.new()
	_stage_static_baker.size = Vector2(1920.0, 960.0)
	_stage_static_baker.draw.connect(_bake_stage_static)
	_stage_static_vp.add_child(_stage_static_baker)

	# 3. 8-Slot High-Res Portrait Atlas Strip (1024x128 @ 4x MSAA -> 1 batched texture for HUD/CSS/Results!)
	_portrait_vp = SubViewport.new()
	_portrait_vp.transparent_bg = true
	_portrait_vp.disable_3d = true
	_portrait_vp.msaa_2d = Viewport.MSAA_4X
	_portrait_vp.size = Vector2i(1024, 128)
	_portrait_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_portrait_vp)
	_portrait_baker = Control.new()
	_portrait_baker.size = Vector2(1024.0, 128.0)
	_portrait_baker.draw.connect(_bake_portrait_atlas)
	_portrait_vp.add_child(_portrait_baker)


func _ensure_css_crowd_baked(stage_r: Rect2, vp: Vector2) -> void:
	if _css_crowd_vp == null or _css_crowd_baker == null:
		return
	var ss := 1.5
	var want_sz := Vector2i(maxi(64, int(round(stage_r.size.x * ss))), maxi(64, int(round(stage_r.size.y * ss))))
	var key := "%d|%s" % [css_cat, css_search.strip_edges().to_lower()]
	if want_sz == _css_cache_size and key == _css_cache_key:
		return
	_css_cache_size = want_sz
	_css_cache_key = key
	_css_bake_stage_r = stage_r
	_css_bake_vp_size = vp
	_css_crowd_vp.size = want_sz
	_css_crowd_vp.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(ss, ss))
	_css_crowd_baker.size = stage_r.size
	_css_crowd_baker.queue_redraw()
	_css_crowd_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_css_dirty = true


func _ensure_stage_static_baked(stage_idx: int, smode: String) -> void:
	if _stage_static_vp == null or _stage_static_baker == null:
		return
	var key := "%d|%s" % [stage_idx, smode]
	if key == _stage_cache_key:
		return
	_stage_cache_key = key
	_stage_bake_idx = stage_idx
	_stage_bake_smode = smode
	var st := STAGES.get_stage(stage_idx)
	_stage_bake_bounds = STAGES.static_world_bounds(st)
	var ss := 1.25
	var tw := clampi(int(ceil(_stage_bake_bounds.size.x * ss)), 256, 2560)
	var th := clampi(int(ceil(_stage_bake_bounds.size.y * ss)), 256, 1440)
	var sx := float(tw) / maxf(1.0, _stage_bake_bounds.size.x)
	var sy := float(th) / maxf(1.0, _stage_bake_bounds.size.y)
	_stage_static_vp.size = Vector2i(tw, th)
	_stage_static_vp.canvas_transform = Transform2D(Vector2(sx, 0.0), Vector2(0.0, sy), Vector2(-_stage_bake_bounds.position.x * sx, -_stage_bake_bounds.position.y * sy))
	_stage_static_baker.size = Vector2(float(tw), float(th))
	_stage_static_baker.queue_redraw()
	_stage_static_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _bake_stage_static() -> void:
	if _stage_bake_idx < 0:
		return
	var st := STAGES.get_stage(_stage_bake_idx)
	STAGES.draw_stage_static(_stage_static_baker, st, _stage_bake_smode)


func _ensure_portraits_baked(from_battle: bool) -> void:
	if _portrait_vp == null or _portrait_baker == null:
		return
	var entries: Array = []
	var key_parts := PackedStringArray()
	for i in MAX_PLAYERS:
		var fid := -1
		var alt := 0
		if from_battle:
			for f in fighters:
				if int(f.slot) == i:
					fid = int(f.data.get("id", 0))
					alt = int(f.alt_idx)
					break
		else:
			var sl: Dictionary = slots[i]
			if str(sl["kind"]) != "off":
				fid = int(sl["fighter_id"])
				alt = int(sl["alt"])
		entries.append({"fid": fid, "alt": alt})
		key_parts.append("%d:%d" % [fid, alt])
	var key := ",".join(key_parts)
	if key == _portrait_cache_key:
		return
	_portrait_cache_key = key
	_portrait_entries = entries
	_portrait_baker.queue_redraw()
	_portrait_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _bake_portrait_atlas() -> void:
	for i in mini(MAX_PLAYERS, _portrait_entries.size()):
		var e: Dictionary = _portrait_entries[i]
		var fid: int = int(e["fid"])
		if fid < 0:
			continue
		var fdata := ROSTER.by_id(fid)
		var center := Vector2(float(i) * 128.0 + 64.0, 64.0)
		ART.draw_portrait(_portrait_baker, fdata, center, 54.0, int(e["alt"]))


func _draw_cached_portrait(c: CanvasItem, slot_idx: int, center: Vector2, rad: float) -> void:
	if _portrait_vp == null or slot_idx < 0 or slot_idx >= MAX_PLAYERS:
		return
	var dst := Rect2(center.x - rad * 1.18, center.y - rad * 1.18, rad * 2.36, rad * 2.36)
	var src := Rect2(float(slot_idx) * 128.0, 0.0, 128.0, 128.0)
	c.draw_texture_rect_region(_portrait_vp.get_texture(), dst, src)


func _bake_css_crowd_static() -> void:
	var c := _css_crowd_baker
	var sr := _css_bake_stage_r
	var vp := _css_bake_vp_size
	if sr.size.x < 10.0 or sr.size.y < 10.0:
		return
	var local_sr := Rect2(Vector2.ZERO, sr.size)
	var match_set := _filtered_match_set()
	var is_filtering: bool = (css_cat != 0 or css_search.strip_edges() != "")

	# Arena back wall + subtle Smash cross emblem
	UI.draw_rr(c, local_sr, Color("0a0e20"), 12.0)
	var emb_c := Vector2(local_sr.size.x * 0.5, local_sr.size.y * 0.42)
	var emb_r := minf(local_sr.size.x, local_sr.size.y) * 0.36
	c.draw_circle(emb_c, emb_r, Color(0.28, 0.42, 0.92, 0.08))
	c.draw_arc(emb_c, emb_r, 0.0, TAU, 36, Color(0.55, 0.72, 1.0, 0.14), 4.0)
	c.draw_rect(Rect2(emb_c.x - emb_r * 0.42, emb_c.y - emb_r, emb_r * 0.24, emb_r * 2.0), Color(0.05, 0.07, 0.15, 0.55), true)
	c.draw_rect(Rect2(emb_c.x - emb_r, emb_c.y + emb_r * 0.18, emb_r * 2.0, emb_r * 0.18), Color(0.05, 0.07, 0.15, 0.55), true)

	# Static warm concert stage spotlights
	for li in 7:
		var lx := lerpf(70.0, local_sr.size.x - 70.0, float(li) / 6.0)
		var lcol := Color("64a4ff") if li % 2 == 0 else Color("ff78b4")
		if li == 3:
			lcol = Color("ffe066")
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(lx - 8.0, 4.0), Vector2(lx + 8.0, 4.0),
			Vector2(lx + 68.0, local_sr.size.y - 6.0), Vector2(lx - 68.0, local_sr.size.y - 6.0),
		]), Color(lcol.r, lcol.g, lcol.b, 0.05))
		c.draw_circle(Vector2(lx, 6.0), 4.5, lcol)

	# Draw all 8 concert risers + ALL 240 STATIC fighters ONCE!
	var rows_tot: int = maxi(1, int(ceil(float(ROSTER.count()) / float(CROWD_COLS))))
	for row_i in rows_tot:
		var m: Dictionary = _crowd_tier_metrics(sr, row_i, vp)
		var rx0: float = float(m["x0"]) - sr.position.x
		var rx1: float = float(m["x1"]) - sr.position.x
		var ry: float = float(m["y"]) - sr.position.y
		var sc: float = float(m["s"])
		var t_r: float = float(m["t"])

		var deck_top_h := lerpf(11.0, 15.0, t_r)
		var apron_h := lerpf(8.0, 11.0, t_r)
		var deck_col := Color("192344").lerp(Color("263564"), t_r)
		var apron_col := Color("0d1328").lerp(Color("151e3d"), t_r)
		var trim_col := Color("4f76c8").lerp(Color("ffd43b"), t_r * 0.55)
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(rx0 + 6.0, ry - deck_top_h), Vector2(rx1 - 6.0, ry - deck_top_h),
			Vector2(rx1, ry + 3.0), Vector2(rx0, ry + 3.0),
		]), deck_col)
		c.draw_rect(Rect2(rx0, ry + 3.0, rx1 - rx0, apron_h), apron_col, true)
		c.draw_line(Vector2(rx0, ry + 3.0), Vector2(rx1, ry + 3.0), Color(trim_col.r, trim_col.g, trim_col.b, 0.72), 2.2)
		for fi_l in 10:
			var flx := lerpf(rx0 + 28.0, rx1 - 28.0, float(fi_l) / 9.0)
			c.draw_circle(Vector2(flx, ry + 6.5), 2.0, Color(1.0, 0.9, 0.55, 0.42))

		var start_idx := row_i * CROWD_COLS
		var end_idx := mini(ROSTER.count(), start_idx + CROWD_COLS)
		for fid in range(start_idx, end_idx):
			var ag: Dictionary = crowd_agents[fid]
			var fp: Vector2 = _crowd_agent_foot_pos(sr, ag, vp) - sr.position
			var fdata := ROSTER.by_id(fid)
			var is_match: bool = match_set.has(fid)
			var alpha: float = 1.0 if (not is_filtering or is_match) else 0.24
			ART.draw_crowd_fighter(c, fdata, fp, sc, 0.0, float(ag["facing"]), "idle", 0, alpha, is_filtering and is_match)


func _mark_menu_dirty() -> void:
	_css_dirty = true


func _load_profile() -> void:
	if not FileAccess.file_exists(PROFILE_PATH):
		return
	var f := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	profile["matches"] = int(d.get("matches", 0))
	profile["best_combo"] = int(d.get("best_combo", 0))
	if typeof(d.get("fighters", null)) == TYPE_DICTIONARY:
		profile["fighters"] = (d["fighters"] as Dictionary).duplicate(true)
	if typeof(d.get("prefs", null)) == TYPE_DICTIONARY:
		var pr: Dictionary = d["prefs"]
		profile["prefs"] = pr.duplicate(true)
		var rm: String = str(pr.get("rule_mode", rule_mode))
		if rm in ["stock", "time", "stamina", "boss"]:
			rule_mode = rm
		stock_count = clampi(int(pr.get("stock_count", stock_count)), 1, 9)
		time_mins = clampi(int(pr.get("time_mins", time_mins)), 1, 5)
		stamina_hp = clampi(int(pr.get("stamina_hp", stamina_hp)), 100, 300)
		item_freq = clampi(int(pr.get("item_freq", item_freq)), 0, 2)
		items_enabled = item_freq > 0
		hazards_on = bool(pr.get("hazards_on", hazards_on))
		team_mode = bool(pr.get("team_mode", team_mode))
		music_lvl = clampi(int(pr.get("music_lvl", music_lvl)), 0, 3)
		sfx_lvl = clampi(int(pr.get("sfx_lvl", sfx_lvl)), 0, 3)


func _save_profile() -> void:
	profile["prefs"] = {
		"rule_mode": rule_mode,
		"stock_count": stock_count,
		"time_mins": time_mins,
		"stamina_hp": stamina_hp,
		"item_freq": item_freq,
		"hazards_on": hazards_on,
		"team_mode": team_mode,
		"music_lvl": music_lvl,
		"sfx_lvl": sfx_lvl,
	}
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(profile))
		f.close()


func _record_match_result() -> void:
	if training_mode or fighters.is_empty():
		return
	new_combo_record = false
	var prev_best: int = int(profile.get("best_combo", 0))
	profile["matches"] = int(profile.get("matches", 0)) + 1
	var frec: Dictionary = profile.get("fighters", {})
	for ft in fighters:
		var fnm: String = str(ft.data.get("name", ""))
		if fnm == "":
			continue
		var cur: Dictionary = frec.get(fnm, {"w": 0, "ko": 0, "p": 0})
		cur["p"] = int(cur.get("p", 0)) + 1
		cur["ko"] = int(cur.get("ko", 0)) + int(ft.kos)
		if winner_slots.has(int(ft.slot)):
			cur["w"] = int(cur.get("w", 0)) + 1
		frec[fnm] = cur
		if int(ft.max_combo) > int(profile.get("best_combo", 0)):
			profile["best_combo"] = int(ft.max_combo)
			if int(ft.max_combo) >= 2 and int(ft.max_combo) > prev_best:
				new_combo_record = true
	profile["fighters"] = frec
	_save_profile()


func fighter_record(fighter_name: String) -> Dictionary:
	var frec: Dictionary = profile.get("fighters", {})
	return frec.get(fighter_name, {"w": 0, "ko": 0, "p": 0})


func _cycle_music_lvl(delta: int = 1) -> void:
	music_lvl = posmod(music_lvl + delta, 4)
	if audio != null:
		audio.set_music_level(music_lvl)
	_save_profile()
	_css_dirty = true


func _cycle_sfx_lvl(delta: int = 1) -> void:
	sfx_lvl = posmod(sfx_lvl + delta, 4)
	if audio != null:
		audio.set_sfx_level(sfx_lvl)
		if sfx_lvl > 0:
			audio.play_sfx("ui_ok", -5.0, 1.0 + float(sfx_lvl) * 0.08)
	_save_profile()
	_css_dirty = true


func _exit_tree() -> void:
	STAGES.clear_cache()
	if audio != null and is_instance_valid(audio) and audio.has_method("stop_all"):
		audio.stop_all()
	Engine.time_scale = 1.0
	get_tree().paused = false


# ========================== PUBLIC / TEST API ==========================

func set_slot(idx: int, kind: String, fighter_id: int = -1, team_idx: int = -1, cpu_lvl: int = 5, alt_i: int = -1) -> void:
	if idx < 0 or idx >= MAX_PLAYERS:
		return
	slots[idx]["kind"] = kind
	if fighter_id >= 0:
		slots[idx]["fighter_id"] = posmod(fighter_id, ROSTER.count())
		slots[idx]["random"] = false
	if team_idx >= 0:
		slots[idx]["team"] = posmod(team_idx, 4)
	if alt_i >= 0:
		slots[idx]["alt"] = posmod(alt_i, 4)
	slots[idx]["cpu_lvl"] = clampi(cpu_lvl, 1, 9)
	_css_dirty = true


func go_to_css() -> void:
	screen_state = "css"
	paused = false
	overdrive_active = false
	Engine.time_scale = 1.0
	_css_dirty = true
	audio.set_music_overdrive(false, true)
	audio.play_music("menu")


func go_to_stage_select() -> void:
	if not _can_start_match():
		return
	screen_state = "stage"
	paused = false
	overdrive_active = false
	stage_cursor = posmod(selected_stage, STAGES.count())
	_css_dirty = true
	audio.set_music_overdrive(false, true)
	audio.play_sfx("ui_ok", -4.0)


func stage_music_label() -> String:
	if stage_music_idx <= 0 or stage_music_idx > AUDIO_SCR.BGM_CATALOG.size():
		var st_h := STAGES.get_stage(stage_cursor)
		var def_id := "boss_metal" if (rule_mode == "boss" and not training_mode) else str(st_h.get("music", "battle"))
		for ent in AUDIO_SCR.BGM_CATALOG:
			if str(ent[0]) == def_id:
				return "STAGE DEFAULT (%s)" % str(ent[1])
		return "STAGE DEFAULT"
	var entry: Array = AUDIO_SCR.BGM_CATALOG[stage_music_idx - 1]
	return "%s  (%d/%d)" % [str(entry[1]).to_upper(), stage_music_idx, AUDIO_SCR.BGM_CATALOG.size()]


func cycle_stage_music(delta: int = 1) -> void:
	var n_cat := AUDIO_SCR.BGM_CATALOG.size() + 1
	stage_music_idx = posmod(stage_music_idx + delta, n_cat)
	_css_dirty = true
	audio.play_sfx("ui_move", -5.0, 1.12 if delta > 0 else 0.92)
	if stage_music_idx > 0:
		var tid: String = str(AUDIO_SCR.BGM_CATALOG[stage_music_idx - 1][0])
		audio.play_music(tid)
	else:
		var st_h := STAGES.get_stage(stage_cursor)
		audio.play_music(str(st_h.get("music", "battle")))


func _resolve_battle_music(stage: Dictionary) -> String:
	if stage_music_idx > 0 and stage_music_idx <= AUDIO_SCR.BGM_CATALOG.size():
		return str(AUDIO_SCR.BGM_CATALOG[stage_music_idx - 1][0])
	if rule_mode == "boss" and not training_mode:
		return "boss_metal"
	return str(stage.get("music", "battle"))


func _trigger_hype(title: String, sub: String, col: Color) -> void:
	hype_banner_title = title
	hype_banner_sub = sub
	hype_banner_col = col
	hype_banner_t = 2.45
	audio.play_sfx("hype", -2.5, randf_range(0.96, 1.08))
	if crowd_cd <= 0.0:
		crowd_cd = 2.4
		audio.play_sfx("crowd_cheer", -5.0, 1.04)


func start_match(stage_idx: int) -> void:
	if not _can_start_match():
		return
	selected_stage = posmod(stage_idx, STAGES.count())
	STAGES.load_bg_texture(STAGES.get_stage(selected_stage))
	screen_state = "battle"
	paused = false
	Engine.time_scale = 1.0
	fighters.clear()
	projs.clear()
	items.clear()
	assists.clear()
	vfx.clear()
	battle_t = 0.0
	item_spawn_t = 3.5
	sudden_death = false
	sd_bomb_t = 1.6
	last_launch_spd = 0.0
	last_launch_v = Vector2.ZERO
	last_launch_p = Vector2.ZERO
	last_launch_arc_t = 0.0
	last_combo_n = 0
	last_combo_dmg = 0.0
	crowd_cd = 0.0
	countdown_t = 0.0 if training_mode else 2.4
	game_end_t = 0.0
	kill_flash = 0.0
	final_cutin = {}
	ko_zoom_t = 0.0
	ko_zoom_pos = Vector2.ZERO
	_haz_cds.clear()
	_last_stad_mode = "neutral"
	_last_stage_phase = ""
	_last_strafe_cyc = -1
	_fired_stage_uids.clear()
	last_ko_msg = ""
	_prev_ko_msg = ""
	ko_toast_msg = ""
	ko_toast_t = 0.0
	new_combo_record = false
	first_blood_done = false
	overdrive_active = false
	entrance_land_sfx_done = false
	hype_banner_title = ""
	hype_banner_sub = ""
	hype_banner_t = 0.0
	winner_text = ""
	winner_slots.clear()
	shake_mag = 0.0

	var stage := STAGES.get_stage(selected_stage)
	var spawns: Array = stage["spawns"]
	var used_sp := 0
	for i in MAX_PLAYERS:
		var sl: Dictionary = slots[i]
		if str(sl["kind"]) == "off":
			continue
		if training_mode and used_sp >= 2:
			break
		var fid: int = randi() % ROSTER.count() if bool(sl["random"]) else int(sl["fighter_id"])
		var fdata := ROSTER.by_id(fid)
		var f := FIGHTER_SCR.new()
		var sp: Vector2 = spawns[used_sp % spawns.size()]
		var stks := 99 if (training_mode or rule_mode == "time") else stock_count
		f.setup(i, fdata, sp, stks, str(sl["kind"]) == "cpu", int(sl["cpu_lvl"]), int(sl["team"]), int(sl["alt"]), float(stamina_hp))
		fighters.append(f)
		used_sp += 1

	if rule_mode == "boss" and not training_mode:
		_init_boss(fighters.size())
	else:
		boss = {}

	cam_pos = Vector2(0.0, 20.0)
	prev_cam_pos = cam_pos
	cam_zoom = 0.92 if fighters.size() <= 4 else 0.72
	prev_cam_zoom = cam_zoom
	_render_alpha = 1.0
	_latched_presses.clear()
	_ensure_stage_static_baked(selected_stage, "neutral")
	_ensure_portraits_baked(true)
	audio.set_music_overdrive(false, true)
	audio.play_music(_resolve_battle_music(stage))
	if not training_mode:
		audio.play_sfx("count", -4.0, 1.0)
		if not fighters.is_empty():
			var e0 := ART.entrance_style_for(fighters[0].data)
			audio.play_sfx("entrance_pipe" if e0 == "pipe" else "entrance_beam", -5.5, 1.0)


func back_to_bioslop() -> void:
	audio.stop_all()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/bioslop.tscn")


func back_to_goober() -> void:
	audio.stop_all()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _can_start_match() -> bool:
	var active: Array = []
	for sl in slots:
		if str(sl["kind"]) != "off":
			active.append(sl)
	if rule_mode == "boss" and not training_mode:
		return active.size() >= 1
	if active.size() < 2:
		return false
	if team_mode:
		var t0 := int(active[0]["team"])
		for sl in active:
			if int(sl["team"]) != t0:
				return true
		return false
	return true


# ========================== MULTI-DEVICE INPUT ==========================

func _latch_btn(dev: int, key_name: String) -> void:
	if not _latched_presses.has(dev):
		_latched_presses[dev] = {}
	(_latched_presses[dev] as Dictionary)[key_name] = true


static func _radial_stick(raw_x: float, raw_y: float, inner: float = 0.15, outer: float = 0.90) -> Vector2:
	var v := Vector2(raw_x, raw_y)
	var m := v.length()
	if m <= inner:
		return Vector2.ZERO
	var t := clampf((m - inner) / maxf(0.01, outer - inner), 0.0, 1.0)
	return (v / m) * t


func _read_device(dev: int) -> Dictionary:
	var prev: Dictionary = _prev_btns.get(dev, {})
	var latch: Dictionary = _latched_presses.get(dev, {})
	if not latch.is_empty():
		_latched_presses[dev] = {}
	var cur := {
		"mx": 0.0, "my": 0.0, "cx": 0.0, "cy": 0.0,
		"jump": false, "atk": false, "spc": false, "grb": false, "shd": false,
		"taunt": false, "start": false, "back": false, "lb": false, "rb": false,
	}
	if dev == -1:
		var lx := (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0)
		var ly := (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0)
		if not _has_kb2_human():
			lx = clampf(lx + (1.0 if Input.is_physical_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_LEFT) else 0.0), -1.0, 1.0)
			ly = clampf(ly + (1.0 if Input.is_physical_key_pressed(KEY_DOWN) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_UP) else 0.0), -1.0, 1.0)
		cur["mx"] = lx
		cur["my"] = ly
		cur["jump"] = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_W)
		cur["atk"] = Input.is_physical_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_J) or Input.is_physical_key_pressed(KEY_Z)
		cur["spc"] = Input.is_physical_key_pressed(KEY_G) or Input.is_physical_key_pressed(KEY_K) or Input.is_physical_key_pressed(KEY_X)
		cur["grb"] = Input.is_physical_key_pressed(KEY_H) or Input.is_physical_key_pressed(KEY_L) or Input.is_physical_key_pressed(KEY_C)
		cur["shd"] = Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_E)
		cur["taunt"] = Input.is_physical_key_pressed(KEY_1) or (not training_mode and Input.is_physical_key_pressed(KEY_T))
		cur["start"] = Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER)
		cur["back"] = Input.is_physical_key_pressed(KEY_ESCAPE) or Input.is_physical_key_pressed(KEY_BACKSPACE)
		cur["lb"] = Input.is_physical_key_pressed(KEY_Q)
		cur["rb"] = Input.is_physical_key_pressed(KEY_E)
	elif dev == -2:
		cur["mx"] = (1.0 if Input.is_physical_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_LEFT) else 0.0)
		cur["my"] = (1.0 if Input.is_physical_key_pressed(KEY_DOWN) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_UP) else 0.0)
		cur["jump"] = Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_M)
		cur["atk"] = Input.is_physical_key_pressed(KEY_PERIOD) or Input.is_physical_key_pressed(KEY_KP_1)
		cur["spc"] = Input.is_physical_key_pressed(KEY_SLASH) or Input.is_physical_key_pressed(KEY_KP_2)
		cur["grb"] = Input.is_physical_key_pressed(KEY_COMMA) or Input.is_physical_key_pressed(KEY_KP_3)
		cur["shd"] = Input.is_physical_key_pressed(KEY_SEMICOLON) or Input.is_physical_key_pressed(KEY_KP_0)
		cur["start"] = Input.is_physical_key_pressed(KEY_KP_ENTER)
		cur["back"] = Input.is_physical_key_pressed(KEY_BACKSPACE)
	elif dev >= 0:
		# True Radial Scaled Deadzone (0.15 -> 0.90 smooth 0..1 curve for crisp Melee Tilts, DI & Wavedashes!)
		var lvec := _radial_stick(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y), 0.15, 0.90)
		var ax := lvec.x
		var ay := lvec.y
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT):
			ax = -1.0
		elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT):
			ax = 1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
			ay = -1.0
		elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
			ay = 1.0
		cur["mx"] = clampf(ax, -1.0, 1.0)
		cur["my"] = clampf(ay, -1.0, 1.0)
		var rvec := Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
		cur["cx"] = rvec.x
		cur["cy"] = rvec.y
		cur["jump"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_A)
		cur["atk"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_X)
		cur["spc"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_B)
		cur["grb"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_Y)
		# Crisp hair-trigger L2/R2 response (> 0.18 instead of 0.45!) for zero-lag PlayStation Shield/Parry/Tech!
		cur["shd"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER) \
			or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER) \
			or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.18 \
			or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.18
		cur["start"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_START)
		cur["taunt"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_STICK) or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_STICK)
		cur["back"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_BACK)
		cur["lb"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER)
		cur["rb"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER)

	# Combine live polled presses with sub-frame event latches so fast taps NEVER drop!
	var out := {
		"mx": float(cur["mx"]), "my": float(cur["my"]),
		"cx": 0.0, "cy": 0.0, "c_atk": false,
		"jump_h": bool(cur["jump"]) or bool(latch.get("jump", false)),
		"jump_p": (bool(cur["jump"]) and not bool(prev.get("jump", false))) or bool(latch.get("jump", false)),
		"atk_h": bool(cur["atk"]) or bool(latch.get("atk", false)),
		"atk_p": (bool(cur["atk"]) and not bool(prev.get("atk", false))) or bool(latch.get("atk", false)),
		"spc_p": (bool(cur["spc"]) and not bool(prev.get("spc", false))) or bool(latch.get("spc", false)),
		"grb_p": (bool(cur["grb"]) and not bool(prev.get("grb", false))) or bool(latch.get("grb", false)),
		"shd_h": bool(cur["shd"]) or bool(latch.get("shd", false)),
		"shd_p": (bool(cur["shd"]) and not bool(prev.get("shd", false))) or bool(latch.get("shd", false)),
		"taunt_p": (bool(cur["taunt"]) and not bool(prev.get("taunt", false))) or bool(latch.get("taunt", false)),
		"start_p": (bool(cur["start"]) and not bool(prev.get("start", false))) or bool(latch.get("start", false)),
		"back_p": (bool(cur["back"]) and not bool(prev.get("back", false))) or bool(latch.get("back", false)),
		"lb_p": (bool(cur["lb"]) and not bool(prev.get("lb", false))) or bool(latch.get("lb", false)),
		"rb_p": (bool(cur["rb"]) and not bool(prev.get("rb", false))) or bool(latch.get("rb", false)),
	}
	# Snappy Melee C-Stick with crisp 0.46 trigger / 0.26 release hysteresis!
	var c_len := Vector2(float(cur["cx"]), float(cur["cy"])).length()
	var armed: bool = bool(_c_armed.get(dev, true))
	if c_len < 0.26:
		_c_armed[dev] = true
	elif armed and c_len >= 0.46:
		_c_armed[dev] = false
		out["cx"] = clampf(float(cur["cx"]) * 1.35, -1.0, 1.0)
		out["cy"] = clampf(float(cur["cy"]) * 1.35, -1.0, 1.0)
		out["c_atk"] = true
	_prev_btns[dev] = cur
	return out


func _has_kb2_human() -> bool:
	for sl in slots:
		if str(sl["kind"]) == "human" and int(sl["device"]) == -2:
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_pos = (event as InputEventMouseMotion).position
		if screen_state == "css":
			_update_crowd_hover(get_viewport_rect().size)
			_css_dirty = true
		elif screen_state == "stage":
			_css_dirty = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_pos = mb.position
			if screen_state == "css":
				_update_crowd_hover(get_viewport_rect().size)
			_handle_click(mb.position)
			_css_dirty = true
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and screen_state == "css":
			slots[active_edit_slot]["alt"] = (int(slots[active_edit_slot]["alt"]) + 1) % 4
			audio.play_sfx("ui_move", -5.5, 1.24)
			_css_dirty = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			var jd: int = int(jb.device)
			match jb.button_index:
				JOY_BUTTON_A: _latch_btn(jd, "jump")
				JOY_BUTTON_X: _latch_btn(jd, "atk")
				JOY_BUTTON_B: _latch_btn(jd, "spc")
				JOY_BUTTON_Y: _latch_btn(jd, "grb")
				JOY_BUTTON_LEFT_SHOULDER:
					_latch_btn(jd, "shd")
					_latch_btn(jd, "lb")
				JOY_BUTTON_RIGHT_SHOULDER:
					_latch_btn(jd, "shd")
					_latch_btn(jd, "rb")
				JOY_BUTTON_START: _latch_btn(jd, "start")
				JOY_BUTTON_BACK: _latch_btn(jd, "back")
				JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK: _latch_btn(jd, "taunt")
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			# Zero-latency sub-frame tap latch for keyboard P1 & P2!
			if not search_focused:
				match ke.physical_keycode:
					KEY_SPACE, KEY_W: _latch_btn(-1, "jump")
					KEY_F, KEY_J, KEY_Z: _latch_btn(-1, "atk")
					KEY_G, KEY_K, KEY_X: _latch_btn(-1, "spc")
					KEY_H, KEY_L, KEY_C: _latch_btn(-1, "grb")
					KEY_SHIFT: _latch_btn(-1, "shd")
					KEY_E:
						_latch_btn(-1, "shd")
						_latch_btn(-1, "rb")
					KEY_Q: _latch_btn(-1, "lb")
					KEY_1: _latch_btn(-1, "taunt")
					KEY_T:
						if not training_mode:
							_latch_btn(-1, "taunt")
					KEY_ENTER, KEY_KP_ENTER:
						_latch_btn(-1, "start")
						if ke.physical_keycode == KEY_KP_ENTER:
							_latch_btn(-2, "start")
					KEY_ESCAPE, KEY_BACKSPACE:
						_latch_btn(-1, "back")
						if ke.physical_keycode == KEY_BACKSPACE:
							_latch_btn(-2, "back")
					KEY_UP, KEY_M: _latch_btn(-2, "jump")
					KEY_PERIOD, KEY_KP_1: _latch_btn(-2, "atk")
					KEY_SLASH, KEY_KP_2: _latch_btn(-2, "spc")
					KEY_COMMA, KEY_KP_3: _latch_btn(-2, "grb")
					KEY_SEMICOLON, KEY_KP_0: _latch_btn(-2, "shd")
			if screen_state == "css":
				if search_focused:
					if ke.keycode == KEY_ESCAPE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
						search_focused = false
					elif ke.keycode == KEY_BACKSPACE:
						if css_search.length() > 0:
							css_search = css_search.substr(0, css_search.length() - 1)
					elif ke.unicode >= 32 and ke.unicode < 127 and css_search.length() < 18:
						css_search += char(ke.unicode)
					_css_dirty = true
					return
				if ke.keycode == KEY_SLASH:
					search_focused = true
					_css_dirty = true
					audio.play_sfx("ui_move", -5.0)
				elif ke.keycode == KEY_TAB:
					team_mode = not team_mode
					_save_profile()
					_css_dirty = true
					audio.play_sfx("ui_ok", -6.0, 1.15)
				elif ke.keycode == KEY_I:
					item_freq = (item_freq + 1) % 3
					items_enabled = item_freq > 0
					_save_profile()
					_css_dirty = true
					audio.play_sfx("ui_ok", -6.0, 1.05 + float(item_freq) * 0.14)
			elif screen_state == "stage":
				if ke.keycode == KEY_H:
					hazards_on = not hazards_on
					_save_profile()
					_css_dirty = true
					audio.play_sfx("ui_ok", -5.0, 1.15 if hazards_on else 0.92)
				elif ke.keycode == KEY_R:
					start_match(randi() % STAGES.count())
				elif ke.keycode == KEY_T:
					rule_mode = "stock"; stock_count = 4; items_enabled = false; item_freq = 0; hazards_on = false; training_mode = false
					_save_profile()
					_css_dirty = true
					audio.play_sfx("go", -5.0, 1.08)
				elif ke.keycode == KEY_M or ke.keycode == KEY_TAB:
					cycle_stage_music(-1 if ke.shift_pressed else 1)
			elif screen_state == "battle" and training_mode and not paused:
				if ke.keycode == KEY_V or ke.keycode == KEY_F1:
					show_hitboxes = not show_hitboxes
					audio.play_sfx("ui_move", -5.0)
				elif ke.keycode == KEY_T or ke.keycode == KEY_F2:
					dummy_mode = (dummy_mode + 1) % 4
					audio.play_sfx("ui_move", -5.0, 1.1)
				elif ke.keycode == KEY_R or ke.keycode == KEY_F3:
					training_reset_damage()
				elif ke.keycode == KEY_F4:
					training_grant_final()
				elif ke.keycode == KEY_F5:
					training_spawn_crate()


func _handle_click(mp: Vector2) -> void:
	search_focused = false
	for hr in _hit_rects:
		var r: Rect2 = hr["rect"]
		if not r.has_point(mp):
			continue
		var act: String = str(hr["act"])
		var val: int = int(hr.get("val", 0))
		match act:
			"search_box":
				search_focused = true
				audio.play_sfx("ui_move", -5.0)
			"search_clear":
				css_search = ""
				audio.play_sfx("ui_back", -5.0)
			"training_toggle":
				training_mode = not training_mode
				audio.play_sfx("ui_ok", -5.0, 1.18)
			"cat":
				css_cat = val
				audio.play_sfx("ui_move", -5.0)
			"pick_random":
				if Input.is_key_pressed(KEY_SHIFT):
					for si_r in MAX_PLAYERS:
						if str(slots[si_r]["kind"]) != "off":
							_assign_random_to_slot(si_r)
				else:
					_assign_random_to_slot(active_edit_slot)
			"slot_select":
				active_edit_slot = val
				audio.play_sfx("ui_move", -6.0)
			"slot_kind":
				active_edit_slot = val
				var k := str(slots[val]["kind"])
				if k == "human":
					slots[val]["kind"] = "cpu"
					slots[val]["device"] = -99
				elif k == "cpu":
					slots[val]["kind"] = "off"
					slots[val]["device"] = -99
				else:
					slots[val]["kind"] = "human"
					slots[val]["device"] = -2 if (val > 0 and not _has_kb2_human()) else -1
				audio.play_sfx("ui_ok", -6.0)
			"slot_team":
				slots[val]["team"] = (int(slots[val]["team"]) + 1) % 4
				audio.play_sfx("ui_move", -6.0, 1.1)
			"slot_lvl":
				slots[val]["cpu_lvl"] = (int(slots[val]["cpu_lvl"]) % 9) + 1
				audio.play_sfx("ui_move", -6.0, 1.1)
			"slot_alt":
				slots[val]["alt"] = (int(slots[val]["alt"]) + 1) % 4
				audio.play_sfx("ui_move", -6.0, 1.25)
			"slot_alt_set":
				slots[active_edit_slot]["alt"] = posmod(val, 4)
				audio.play_sfx("ui_move", -6.0, 1.28)
			"slot_rnd":
				_assign_random_to_slot(val)
			"all_rnd":
				for sl in slots:
					if str(sl["kind"]) != "off":
						var rfid: int = randi() % ROSTER.count()
						sl["fighter_id"] = rfid
						sl["cursor"] = rfid
						sl["alt"] = randi() % 4
						sl["random"] = false
						_trigger_crowd_cheer(rfid)
				audio.play_sfx("ui_ok", -4.0, 1.3)
			"mode_toggle":
				team_mode = not team_mode
				_save_profile()
				audio.play_sfx("ui_ok", -5.0, 1.12)
			"rule_toggle":
				var r_order := ["stock", "time", "stamina", "boss"]
				var r_idx := (r_order.find(rule_mode) + 1) % r_order.size()
				rule_mode = str(r_order[r_idx])
				_save_profile()
				audio.play_sfx("ui_ok", -4.0, 1.15)
			"items_toggle":
				item_freq = (item_freq + 1) % 3
				items_enabled = item_freq > 0
				_save_profile()
				audio.play_sfx("ui_ok", -5.0, 1.05 + float(item_freq) * 0.14)
			"stock_dec":
				if rule_mode == "time":
					time_mins = maxi(1, time_mins - 1)
				elif rule_mode == "stamina":
					stamina_hp = maxi(100, stamina_hp - 50)
				else:
					stock_count = maxi(1, stock_count - 1)
				_save_profile()
				audio.play_sfx("ui_move", -5.0)
			"stock_inc":
				if rule_mode == "time":
					time_mins = mini(5, time_mins + 1)
				elif rule_mode == "stamina":
					stamina_hp = mini(300, stamina_hp + 50)
				else:
					stock_count = mini(9, stock_count + 1)
				_save_profile()
				audio.play_sfx("ui_move", -5.0)
			"preset_4p":
				for i in MAX_PLAYERS:
					slots[i]["kind"] = "human" if i == 0 else ("cpu" if i <= 3 else "off")
					if i == 0:
						slots[i]["device"] = -1
				audio.play_sfx("ui_ok", -5.0)
			"preset_8p":
				for i in MAX_PLAYERS:
					if str(slots[i]["kind"]) == "off":
						slots[i]["kind"] = "cpu"
						var rfid2: int = randi() % ROSTER.count()
						slots[i]["fighter_id"] = rfid2
						slots[i]["cursor"] = rfid2
						slots[i]["team"] = i % 2
				audio.play_sfx("ui_ok", -4.0, 1.15)
			"go_stage":
				go_to_stage_select()
			"back_bioslop":
				back_to_bioslop()
			"back_goober":
				back_to_goober()
			"stage_pick":
				start_match(val)
			"stage_random":
				start_match(randi() % STAGES.count())
			"stage_music_prev":
				cycle_stage_music(-1)
			"stage_music_next":
				cycle_stage_music(1)
			"hazards_toggle":
				hazards_on = not hazards_on
				_save_profile()
				audio.play_sfx("ui_ok", -5.0, 1.15 if hazards_on else 0.92)
			"tourney_preset":
				rule_mode = "stock"
				stock_count = 4
				items_enabled = false
				item_freq = 0
				hazards_on = false
				training_mode = false
				_save_profile()
				audio.play_sfx("go", -5.0, 1.08)
			"music_cycle":
				_cycle_music_lvl(1)
			"sfx_cycle":
				_cycle_sfx_lvl(1)
			"pause_ml_prev":
				_cycle_pause_move_list(-1)
			"pause_ml_next":
				_cycle_pause_move_list(1)
			"lab_hitbox":
				show_hitboxes = not show_hitboxes
				audio.play_sfx("ui_move", -5.0)
			"lab_cpu":
				dummy_mode = (dummy_mode + 1) % 4
				audio.play_sfx("ui_move", -5.0, 1.1)
			"lab_reset":
				training_reset_damage()
			"lab_final":
				training_grant_final()
			"lab_crate":
				training_spawn_crate()
			"back_css":
				go_to_css()
			"pause_resume":
				paused = false
			"pause_restart":
				start_match(selected_stage)
			"results_rematch":
				start_match(selected_stage)
		return

	# Direct click on ANY of the 240 live fighters milling on stage!
	if screen_state == "css" and css_hover_fid >= 0:
		_assign_fid_to_slot(active_edit_slot, css_hover_fid)


func _init_crowd_agents() -> void:
	crowd_agents.clear()
	var tot: int = ROSTER.count()
	for i in tot:
		var r_i: int = i / CROWD_COLS
		var c_i: int = i % CROWD_COLS
		# 100% static parade formation (faces cleanly toward center stage; zero per-frame milling!)
		crowd_agents.append({
			"fid": i,
			"row": r_i,
			"col": c_i,
			"off_x": 0.0,
			"vel_x": 0.0,
			"facing": 1.0 if c_i < (CROWD_COLS / 2) else -1.0,
			"hop_y": 0.0,
			"hop_vy": 0.0,
			"act": "idle",
			"timer": 0.0,
			"phase": 0.0,
			"y_jit": 0.0,
			"emote": "",
			"emote_t": 0.0,
			"cheer_t": 0.0,
		})


func _trigger_crowd_cheer(fid: int) -> void:
	# Roster stands statically for crisp 144 FPS performance; selected fighter greets you with their voice!
	if audio != null and fid >= 0 and fid < ROSTER.count():
		audio.play_voice(ROSTER.by_id(fid), "select", -1, -2.2)


func _crowd_stage_rect(vp: Vector2) -> Rect2:
	return Rect2(14.0, 98.0, vp.x - 332.0, vp.y - 284.0)


func _crowd_tier_metrics(stage_r: Rect2, row: int, vp: Vector2) -> Dictionary:
	var rows_tot: int = maxi(1, int(ceil(float(ROSTER.count()) / float(CROWD_COLS))))
	var t_row: float = float(row) / float(maxi(1, rows_tot - 1))
	var inset: float = lerpf(32.0, 6.0, t_row)
	var rx0: float = stage_r.position.x + inset
	var rx1: float = stage_r.end.x - inset
	var ry: float = lerpf(stage_r.position.y + 78.0, stage_r.end.y - 12.0, t_row)
	var sc_base: float = clampf(minf(vp.x / 1600.0, vp.y / 900.0), 0.72, 1.32)
	var sc: float = lerpf(0.60, 0.78, t_row) * sc_base
	return {"x0": rx0, "x1": rx1, "w": rx1 - rx0, "y": ry, "s": sc, "t": t_row}


func _crowd_agent_foot_pos(stage_r: Rect2, ag: Dictionary, vp: Vector2) -> Vector2:
	var m: Dictionary = _crowd_tier_metrics(stage_r, int(ag["row"]), vp)
	var col_w: float = float(m["w"]) / float(CROWD_COLS)
	var x: float = float(m["x0"]) + (float(int(ag["col"])) + 0.5) * col_w + float(ag["off_x"])
	var y: float = float(m["y"]) + float(ag.get("y_jit", 0.0)) + float(ag["hop_y"])
	return Vector2(x, y)


func _update_crowd_hover(vp: Vector2) -> void:
	css_hover_fid = -1
	var stage_r := _crowd_stage_rect(vp)
	if not stage_r.has_point(_mouse_pos):
		return
	var best_fid: int = -1
	var best_d2: float = 28.0 * 28.0
	for idx in range(crowd_agents.size() - 1, -1, -1):
		var ag: Dictionary = crowd_agents[idx]
		var fp := _crowd_agent_foot_pos(stage_r, ag, vp)
		var m: Dictionary = _crowd_tier_metrics(stage_r, int(ag["row"]), vp)
		var sc: float = float(m["s"])
		var body_c := fp + Vector2(0.0, -20.0 * sc)
		var d2: float = _mouse_pos.distance_squared_to(body_c)
		if d2 < best_d2:
			best_d2 = d2
			best_fid = int(ag["fid"])
	css_hover_fid = best_fid


func _filtered_match_set() -> Dictionary:
	var q := css_search.strip_edges().to_lower()
	var key := "%d|%s" % [css_cat, q]
	if key == _match_set_key:
		return _match_set_cache
	_match_set_key = key
	var out: Dictionary = {}
	var base_list := ROSTER.indices_for_category(css_cat)
	for idx in base_list:
		var fid: int = int(idx)
		if q == "":
			out[fid] = true
		else:
			var f := ROSTER.by_id(fid)
			var mvs_s: String = " ".join(PackedStringArray(f.get("moves", [])))
			var hay := (str(f["name"]) + " " + str(f["tagline"]) + " " + str(f["arch_label"]) + " " + str(f["arch"]) + " " + str(f.get("quirk_label", "")) + " " + str(f.get("quirk_desc", "")) + " " + str(f.get("final_name", "")) + " " + mvs_s).to_lower()
			if hay.contains(q):
				out[fid] = true
	_match_set_cache = out
	return out


func _assign_fid_to_slot(sl_idx: int, fid: int) -> void:
	var sl: Dictionary = slots[sl_idx]
	if str(sl["kind"]) == "off":
		sl["kind"] = "cpu"
	var clamped: int = posmod(fid, ROSTER.count())
	sl["random"] = false
	sl["fighter_id"] = clamped
	sl["cursor"] = clamped
	_trigger_crowd_cheer(clamped)
	_css_dirty = true
	audio.play_sfx("ui_ok", -5.0, 1.05)


func _assign_random_to_slot(sl_idx: int) -> void:
	var sl: Dictionary = slots[sl_idx]
	if str(sl["kind"]) == "off":
		sl["kind"] = "cpu"
	var rfid: int = randi() % ROSTER.count()
	sl["random"] = false
	sl["fighter_id"] = rfid
	sl["cursor"] = rfid
	_trigger_crowd_cheer(rfid)
	_css_dirty = true
	audio.play_sfx("ui_ok", -5.0, 1.25)


func training_reset_damage() -> void:
	for f in fighters:
		f.percent = 0.0
	last_combo_n = 0
	last_combo_dmg = 0.0
	audio.play_sfx("heal", -5.0)


func _pad_glyphs(dev: int = -1) -> Dictionary:
	var brand := "playstation"
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("effective_pad_brand"):
		brand = str(g.call("effective_pad_brand", dev))
	elif dev >= 0:
		var nm := Input.get_joy_name(dev).to_lower()
		if nm.contains("nintendo") or nm.contains("switch") or nm.contains("pro controller"):
			brand = "nintendo"
		elif not (nm.contains("playstation") or nm.contains("dualsense") or nm.contains("dualshock") or nm.contains("sony") or nm.contains("ps5") or nm.contains("ps4")):
			brand = "xbox"
	if brand == "xbox":
		return {"jump": "A", "atk": "X", "spc": "B", "grb": "Y", "lb": "LB", "rb": "RB", "shd": "LB/RB/LT/RT", "ok": "A", "cancel": "B", "tag": "XBOX"}
	if brand == "nintendo":
		return {"jump": "B", "atk": "Y", "spc": "A", "grb": "X", "lb": "L", "rb": "R", "shd": "L/R/ZL/ZR", "ok": "B", "cancel": "A", "tag": "NSW"}
	return {"jump": "✕", "atk": "□", "spc": "○", "grb": "△", "lb": "L1", "rb": "R1", "shd": "L1/R1/L2/R2", "ok": "✕", "cancel": "○", "tag": "PS"}


func training_grant_final() -> void:
	if fighters.is_empty():
		return
	var p1 = fighters[0]
	p1.final_ready = true
	audio.play_sfx("final_smash", -3.0, 1.08)
	vfx.append({"kind": "ring", "pos": p1.pos, "t": 0.0, "dur": 0.42, "col": Color("ffe855"), "rad": 72.0})
	var pg := _pad_glyphs(int(slots[int(p1.slot)]["device"]))
	_push_text_vfx((p1.pos as Vector2) + Vector2(-78.0, -48.0), 1.0, Color("ffe855"), "★ FINAL SMASH READY! [G / %s]" % str(pg["spc"]))


func training_spawn_crate() -> void:
	if fighters.is_empty():
		return
	var p1 = fighters[0]
	var drop_p: Vector2 = (p1.pos as Vector2) + Vector2(float(p1.facing) * 115.0, -140.0)
	_spawn_item("crate", drop_p, Vector2(0.0, 60.0), 0.55)
	audio.play_sfx("item_get", -4.0, 1.05)


func _cycle_pause_move_list(delta: int) -> void:
	if fighters.is_empty():
		return
	var cur_i := 0
	for fi_p in fighters.size():
		if int(fighters[fi_p].slot) == pause_slot:
			cur_i = fi_p
			break
	var nxt_i := posmod(cur_i + delta, fighters.size())
	pause_slot = int(fighters[nxt_i].slot)
	audio.play_sfx("ui_move", -5.0, 1.12 if delta > 0 else 0.94)


# ========================== MAIN 60 HZ SIM + HIGH-FPS RENDER LOOP ==========================

func _process(_delta: float) -> void:
	if screen_state == "battle":
		if paused or countdown_t > 0.0 or not final_cutin.is_empty():
			_render_alpha = 1.0
		else:
			_render_alpha = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		queue_redraw()
		if ui_canvas != null:
			ui_canvas.queue_redraw()
	elif screen_state == "results":
		_render_alpha = 1.0
		queue_redraw()
		if ui_canvas != null:
			ui_canvas.queue_redraw()


func _physics_process(dt: float) -> void:
	css_t += dt
	var vp := get_viewport_rect().size
	if vp != _css_last_vp:
		_css_last_vp = vp
		_css_dirty = true
	match screen_state:
		"css":
			_step_css(dt)
		"stage":
			_step_stage_select(dt)
		"battle":
			_step_battle(dt)
		"results":
			_step_results(dt)
	# Static CSS & Stage Select redraw ONLY when dirty (zero wasted GPU work!); Battle/Results redraw in _process() at native refresh rate!
	if screen_state != "battle" and screen_state != "results":
		if search_focused and int(floorf(css_t * 3.0)) != int(floorf((css_t - dt) * 3.0)):
			_css_dirty = true
		if _css_dirty:
			_css_dirty = false
			queue_redraw()
			if ui_canvas != null:
				ui_canvas.queue_redraw()


func _auto_join_controllers() -> void:
	for dev in Input.get_connected_joypads():
		var dev_id: int = int(dev)
		var already := false
		for sl in slots:
			if str(sl["kind"]) == "human" and int(sl["device"]) == dev_id:
				already = true
				break
		if already:
			continue
		if Input.is_joy_button_pressed(dev_id, JOY_BUTTON_A) or Input.is_joy_button_pressed(dev_id, JOY_BUTTON_START):
			for sl in slots:
				if str(sl["kind"]) != "human":
					sl["kind"] = "human"
					sl["device"] = dev_id
					_css_dirty = true
					audio.play_sfx("ui_ok", -4.0, 1.2)
					break


func _step_css(dt: float) -> void:
	_auto_join_t -= dt
	if _auto_join_t <= 0.0:
		_auto_join_t = 0.20
		_auto_join_controllers()
	# Static 240-fighter roster: no per-frame crowd simulation!
	if search_focused:
		return
	var kb_in := _read_device(-1)
	if bool(kb_in["back_p"]):
		back_to_bioslop()
		return
	if bool(kb_in["start_p"]):
		go_to_stage_select()
		return
	if bool(kb_in["lb_p"]):
		css_cat = (css_cat - 1 + ROSTER.CATEGORIES.size()) % ROSTER.CATEGORIES.size()
		_css_dirty = true
		audio.play_sfx("ui_move", -5.0)
	elif bool(kb_in["rb_p"]):
		css_cat = (css_cat + 1) % ROSTER.CATEGORIES.size()
		_css_dirty = true
		audio.play_sfx("ui_move", -5.0)

	var tot: int = ROSTER.count()
	var devs_to_poll: Array = [[-1, active_edit_slot]]
	for sl in slots:
		if str(sl["kind"]) == "human" and int(sl["device"]) >= 0:
			devs_to_poll.append([int(sl["device"]), int(sl["slot"])])
	for pair in devs_to_poll:
		var dev: int = int(pair[0])
		var sidx: int = int(pair[1])
		var inp: Dictionary = kb_in if dev == -1 else _read_device(dev)
		if dev >= 0:
			if bool(inp["start_p"]):
				go_to_stage_select()
				return
			if bool(inp["lb_p"]):
				css_cat = (css_cat - 1 + ROSTER.CATEGORIES.size()) % ROSTER.CATEGORIES.size()
				_css_dirty = true
				audio.play_sfx("ui_move", -5.0)
			elif bool(inp["rb_p"]):
				css_cat = (css_cat + 1) % ROSTER.CATEGORIES.size()
				_css_dirty = true
				audio.play_sfx("ui_move", -5.0)
			elif bool(inp["grb_p"]):
				slots[sidx]["alt"] = (int(slots[sidx]["alt"]) + 1) % 4
				_css_dirty = true
				audio.play_sfx("ui_move", -5.0, 1.22)
			elif bool(inp["spc_p"]):
				_assign_random_to_slot(sidx)
		var cd := float(_ui_cd.get(dev, 0.0)) - dt
		var mx: float = float(inp["mx"])
		var my: float = float(inp["my"])
		if cd <= 0.0 and (absf(mx) > 0.55 or absf(my) > 0.55):
			var cur: int = int(slots[sidx]["cursor"])
			if mx > 0.55:
				cur = (cur + 1) % tot
			elif mx < -0.55:
				cur = (cur - 1 + tot) % tot
			elif my > 0.55:
				cur = (cur + CROWD_COLS) % tot
			elif my < -0.55:
				cur = (cur - CROWD_COLS + tot) % tot
			slots[sidx]["cursor"] = cur
			_assign_fid_to_slot(sidx, cur)
			cd = 0.12
		_ui_cd[dev] = maxf(0.0, cd)
		if dev >= 0 and bool(inp["jump_p"]):
			_assign_fid_to_slot(sidx, int(slots[sidx]["cursor"]))


func _step_stage_select(dt: float) -> void:
	if search_focused:
		return
	var kb_in := _read_device(-1)
	if bool(kb_in["back_p"]):
		go_to_css()
		audio.play_sfx("ui_back", -5.0)
		return
	var cd := float(_ui_cd.get(-99, 0.0)) - dt
	var mx: float = float(kb_in["mx"])
	var my: float = float(kb_in["my"])
	var ok := bool(kb_in["start_p"]) or bool(kb_in["jump_p"]) or bool(kb_in["atk_p"])
	for sl in slots:
		if str(sl["kind"]) == "human" and int(sl["device"]) >= 0:
			var gi := _read_device(int(sl["device"]))
			if absf(float(gi["mx"])) > 0.5:
				mx = float(gi["mx"])
			if absf(float(gi["my"])) > 0.5:
				my = float(gi["my"])
			if bool(gi["jump_p"]) or bool(gi["start_p"]):
				ok = true
			if bool(gi["grb_p"]):
				hazards_on = not hazards_on
				_save_profile()
				_css_dirty = true
				audio.play_sfx("ui_ok", -5.0, 1.15 if hazards_on else 0.92)
			if bool(gi["atk_p"]):
				start_match(randi() % STAGES.count())
				return
			if bool(gi["lb_p"]):
				rule_mode = "stock"; stock_count = 4; items_enabled = false; item_freq = 0; hazards_on = false; training_mode = false
				_save_profile()
				_css_dirty = true
				audio.play_sfx("go", -5.0, 1.08)
			if bool(gi["rb_p"]):
				cycle_stage_music(1)
			if bool(gi["back_p"]) or bool(gi["spc_p"]):
				go_to_css()
				audio.play_sfx("ui_back", -5.0)
				return
	if cd <= 0.0 and (absf(mx) > 0.55 or absf(my) > 0.55):
		var tot := STAGES.count()
		if mx > 0.55:
			stage_cursor = (stage_cursor + 1) % tot
		elif mx < -0.55:
			stage_cursor = (stage_cursor - 1 + tot) % tot
		elif my > 0.55:
			stage_cursor = (stage_cursor + 4) % tot
		elif my < -0.55:
			stage_cursor = (stage_cursor - 4 + tot) % tot
		_css_dirty = true
		audio.play_sfx("ui_move", -5.0)
		cd = 0.16
	_ui_cd[-99] = maxf(0.0, cd)
	if ok:
		start_match(stage_cursor)


func _step_battle(dt: float) -> void:
	if search_focused:
		return
	var kb_in := _read_device(-1)
	var pause_trig := bool(kb_in["back_p"]) or (bool(kb_in["start_p"]) and not paused)
	var pauser_slot := 0
	var pad_ins: Dictionary = {-1: kb_in}
	if _has_kb2_human():
		pad_ins[-2] = _read_device(-2)
	for sl in slots:
		if str(sl["kind"]) == "human" and int(sl["device"]) >= 0:
			var d: int = int(sl["device"])
			var gi := _read_device(d)
			pad_ins[d] = gi
			if bool(gi["start_p"]):
				# In Team Battle, eliminated player pressing Start steals 1 stock from teammate!
				var f_match: RefCounted = null
				for ft in fighters:
					if ft.slot == int(sl["slot"]):
						f_match = ft
						break
				if team_mode and f_match != null and f_match.stocks == 0 and not paused:
					if _try_share_stock(f_match):
						continue
				pause_trig = true
				pauser_slot = int(sl["slot"])

	if pause_trig and game_end_t <= 0.0:
		paused = not paused
		if paused:
			pause_sel = 0
			pause_slot = pauser_slot
		audio.play_sfx("ui_ok" if paused else "ui_back", -5.0)
		return

	if paused:
		var p_my: float = float(kb_in["my"])
		var p_mx: float = float(kb_in["mx"])
		var p_ok: bool = bool(kb_in["jump_p"]) or bool(kb_in["start_p"]) or bool(kb_in["atk_p"])
		var p_cancel: bool = false
		var p_ml_delta: int = (-1 if bool(kb_in["lb_p"]) else (1 if bool(kb_in["rb_p"]) else 0))
		for d in pad_ins.keys():
			if int(d) >= 0:
				var gi: Dictionary = pad_ins[d]
				if absf(float(gi["my"])) > 0.55:
					p_my = float(gi["my"])
				if absf(float(gi["mx"])) > 0.55:
					p_mx = float(gi["mx"])
				if bool(gi["jump_p"]) or bool(gi["atk_p"]):
					p_ok = true
				if bool(gi["spc_p"]) or bool(gi["back_p"]):
					p_cancel = true
				if bool(gi["lb_p"]):
					p_ml_delta = -1
				elif bool(gi["rb_p"]):
					p_ml_delta = 1
		if p_ml_delta != 0:
			_cycle_pause_move_list(p_ml_delta)
		if p_cancel:
			paused = false
			audio.play_sfx("ui_back", -5.0)
			return
		var pcd := float(_ui_cd.get(-88, 0.0)) - dt
		if pcd <= 0.0 and absf(p_my) > 0.55:
			pause_sel = (pause_sel + (1 if p_my > 0.0 else 7)) % 8
			audio.play_sfx("ui_move", -5.0)
			pcd = 0.16
		elif pcd <= 0.0 and absf(p_mx) > 0.55 and (pause_sel == 4 or pause_sel == 5):
			var d_v := 1 if p_mx > 0.0 else -1
			if pause_sel == 4:
				_cycle_music_lvl(d_v)
			else:
				_cycle_sfx_lvl(d_v)
			pcd = 0.18
		_ui_cd[-88] = maxf(0.0, pcd)
		if p_ok:
			match pause_sel:
				0: paused = false
				1: start_match(selected_stage)
				2: go_to_stage_select()
				3: go_to_css()
				4: _cycle_music_lvl(1)
				5: _cycle_sfx_lvl(1)
				6: back_to_bioslop()
				7: back_to_goober()
		return

	if countdown_t > 0.0:
		var prev_s := int(ceil(countdown_t))
		countdown_t -= dt
		var cur_s := int(ceil(countdown_t))
		if not entrance_land_sfx_done and countdown_t <= 1.05:
			entrance_land_sfx_done = true
			audio.play_sfx("land_heavy", -4.5, 1.0)
			for ef in fighters:
				vfx.append({"kind": "ring", "pos": (ef.pos as Vector2) + Vector2(0.0, 18.0), "t": 0.0, "dur": 0.34, "col": Color("ffe866"), "rad": 42.0})
			if not fighters.is_empty():
				audio.play_voice(fighters[0].data, "select", int(fighters[0].slot), -2.5)
		if countdown_t <= 0.0:
			audio.play_sfx("go", -2.0)
		elif cur_s < prev_s:
			audio.play_sfx("count", -4.0, 1.0 + float(3 - cur_s) * 0.08)
		_step_vfx(dt)
		_update_camera(dt)
		return

	if game_end_t > 0.0:
		game_end_t -= dt
		if game_end_t <= 0.0:
			Engine.time_scale = 1.0
			overdrive_active = false
			audio.set_music_overdrive(false, true)
			screen_state = "results"
			results_sel = 0
			results_lock_t = 0.65
			audio.play_music("menu")
			audio.play_sfx("victory", -2.0, 1.0)
			if not winner_slots.is_empty():
				var w0: int = int(winner_slots[0])
				for wf in fighters:
					if wf.slot == w0:
						audio.play_voice(wf.data, "victory", w0, -1.2)
						break
		return

	# Dramatic Nintendo Final Smash Cut-In Splash Freeze!
	if not final_cutin.is_empty():
		final_cutin["t"] = float(final_cutin["t"]) - dt
		if float(final_cutin["t"]) <= 0.0:
			final_cutin = {}
		return

	battle_t += dt
	shake_mag = maxf(0.0, shake_mag - dt * 42.0)
	kill_flash = maxf(0.0, kill_flash - dt)
	ko_zoom_t = maxf(0.0, ko_zoom_t - dt)
	crowd_cd = maxf(0.0, crowd_cd - dt)
	last_launch_arc_t = maxf(0.0, last_launch_arc_t - dt)
	ko_toast_t = maxf(0.0, ko_toast_t - dt)
	hype_banner_t = maxf(0.0, hype_banner_t - dt)
	for hk in _haz_cds.keys():
		var hnv: float = float(_haz_cds[hk]) - dt
		if hnv <= 0.0:
			_haz_cds.erase(hk)
		else:
			_haz_cds[hk] = hnv

	var stage := STAGES.get_stage(selected_stage)
	var prev_lv := last_launch_v
	var ctx := {
		"stage": stage,
		"time": battle_t,
		"fighters": fighters,
		"projs": projs,
		"items": items,
		"vfx": vfx,
		"rule_mode": "stock" if training_mode else rule_mode,
		"boss": boss,
		"team_mode": team_mode,
		"hazards": hazards_on,
		"audio": audio,
		"shake": shake_mag,
		"kill_flash": kill_flash,
		"final_cutin": final_cutin,
		"ko_zoom_t": ko_zoom_t,
		"ko_zoom_pos": ko_zoom_pos,
		"crowd_cd": crowd_cd,
		"last_ko_msg": last_ko_msg,
		"first_blood_done": first_blood_done,
		"hype_event": {},
		"last_launch": last_launch_spd,
		"last_launch_v": last_launch_v,
		"last_launch_p": last_launch_p,
		"last_combo": last_combo_n,
		"last_combo_dmg": last_combo_dmg,
	}

	for f in fighters:
		var inp: Dictionary
		if f.is_cpu:
			if training_mode:
				inp = _training_dummy_input(f, dt, ctx)
			else:
				inp = f.compute_ai_input(dt, ctx)
		else:
			var dev: int = int(slots[f.slot]["device"])
			inp = pad_ins.get(dev, kb_in)
		f.step(dt, inp, ctx)

	if rule_mode == "boss" and not training_mode and not boss.is_empty():
		_step_boss(dt, ctx)

	shake_mag = float(ctx["shake"])
	kill_flash = float(ctx["kill_flash"])
	final_cutin = ctx["final_cutin"] as Dictionary
	ko_zoom_t = float(ctx["ko_zoom_t"])
	ko_zoom_pos = ctx["ko_zoom_pos"] as Vector2
	crowd_cd = float(ctx["crowd_cd"])
	last_ko_msg = str(ctx["last_ko_msg"])
	first_blood_done = bool(ctx["first_blood_done"])
	var hv: Dictionary = ctx.get("hype_event", {}) as Dictionary
	if not hv.is_empty():
		_trigger_hype(str(hv["title"]), str(hv["sub"]), hv["col"] as Color)
	if last_ko_msg != "" and last_ko_msg != _prev_ko_msg:
		_prev_ko_msg = last_ko_msg
		ko_toast_msg = last_ko_msg
		ko_toast_t = 2.6
	last_launch_spd = float(ctx["last_launch"])
	last_launch_v = ctx["last_launch_v"] as Vector2
	last_launch_p = ctx["last_launch_p"] as Vector2
	if last_launch_v != prev_lv and last_launch_v.length() > 100.0:
		last_launch_arc_t = 2.2
	last_combo_n = int(ctx["last_combo"])
	last_combo_dmg = float(ctx["last_combo_dmg"])
	_step_projectiles(dt, ctx)
	_step_stage_hazards(stage, ctx)
	_step_items(dt, ctx)
	_step_assists(dt, ctx)
	if sudden_death:
		_step_sudden_death(dt, stage)
	_step_vfx(dt)
	_update_camera(dt)
	if not training_mode:
		_check_music_overdrive()
		_check_victory()


func _check_music_overdrive() -> void:
	if overdrive_active or game_end_t > 0.0:
		return
	if rule_mode == "boss":
		if int(boss.get("phase", 1)) >= 2:
			overdrive_active = true
			audio.set_music_overdrive(true)
			_trigger_hype("⚡ FINAL PHASE OVERDRIVE! ⚡", "MASTER SLOP HAND ENRAGED — MUSIC HYPER-SPEED!", Color("ff4868"))
		return
	if rule_mode == "time" and not sudden_death:
		var rem_t := float(time_mins * 60) - battle_t
		if rem_t <= 30.0 and rem_t > 0.0:
			overdrive_active = true
			audio.set_music_overdrive(true)
			_trigger_hype("⚡ FINAL 30 SECONDS! ⚡", "CLUTCH TIME — MUSIC OVERDRIVE!", Color("ffe84a"))
		return
	# Stock / Stamina: trigger when down to final 2 competitors with 1 stock each!
	if team_mode:
		var team_stks: Dictionary = {}
		for f in fighters:
			if f.stocks > 0:
				team_stks[f.team] = int(team_stks.get(f.team, 0)) + int(f.stocks)
		if team_stks.size() == 2:
			var vals: Array = team_stks.values()
			if int(vals[0]) == 1 and int(vals[1]) == 1:
				overdrive_active = true
				audio.set_music_overdrive(true)
				_trigger_hype("⚡ FINAL STOCK OVERDRIVE! ⚡", "LAST STOCK DECIDES THE TEAM MATCH!", Color("ff5c72"))
	else:
		var alive_f: Array = []
		for f in fighters:
			if f.stocks > 0:
				alive_f.append(f)
		if alive_f.size() == 2 and int(alive_f[0].stocks) == 1 and int(alive_f[1].stocks) == 1:
			overdrive_active = true
			audio.set_music_overdrive(true)
			_trigger_hype("⚡ FINAL STOCK OVERDRIVE! ⚡", "%s VS %s — SUDDEN CLUTCH!" % [str(alive_f[0].data["name"]).to_upper(), str(alive_f[1].data["name"]).to_upper()], Color("ff5c72"))


func _init_boss(player_n: int) -> void:
	var max_hp := 240.0 + float(maxi(1, player_n)) * 130.0
	boss = {
		"alive": true,
		"hp": max_hp,
		"max_hp": max_hp,
		"phase": 1,
		"state": "hover",
		"state_t": 0.0,
		"atk_cd": 1.6,
		"pos": Vector2(210.0, -75.0),
		"home": Vector2(210.0, -75.0),
		"target_pos": Vector2(0.0, 80.0),
		"facing": -1.0,
		"hit_flash": 0.0,
		"hit_cds": {},
		"did_burst": false,
		"next_idx": 0,
	}


func _step_boss(dt: float, ctx: Dictionary) -> void:
	if not bool(boss.get("alive", false)):
		return
	var hp: float = float(boss["hp"])
	var max_hp: float = float(boss["max_hp"])
	if hp <= 0.0:
		boss["alive"] = false
		audio.play_sfx("boss_defeat", -1.5, 1.0)
		ctx["shake"] = maxf(float(ctx["shake"]), 26.0)
		ctx["kill_flash"] = 0.28
		var bp: Vector2 = boss["pos"]
		for bi in 4:
			var off := Vector2(cos(float(bi) * PI * 0.5), sin(float(bi) * PI * 0.5)) * 45.0
			vfx.append({"kind": "killspark", "pos": bp + off, "t": 0.0, "dur": 0.55, "col": Color("ffe855"), "rad": 95.0, "seed": randf() * TAU})
		vfx.append({"kind": "text", "pos": bp + Vector2(-90.0, -50.0), "t": 0.0, "dur": 1.4, "col": Color("ffd43b"), "rad": 24.0, "txt": "MASTER SLOP HAND DEFEATED!!"})
		return

	if int(boss["phase"]) == 1 and hp <= max_hp * 0.5:
		boss["phase"] = 2
		audio.play_sfx("boss_roar", -1.5, 0.95)
		ctx["shake"] = maxf(float(ctx["shake"]), 18.0)
		ctx["kill_flash"] = 0.22
		vfx.append({"kind": "ring", "pos": boss["pos"], "t": 0.0, "dur": 0.48, "col": Color("ff3248"), "rad": 115.0})
		vfx.append({"kind": "text", "pos": (boss["pos"] as Vector2) + Vector2(-95.0, -70.0), "t": 0.0, "dur": 1.4, "col": Color("ff4468"), "rad": 22.0, "txt": "MASTER SLOP HAND ENRAGED!!"})

	boss["hit_flash"] = maxf(0.0, float(boss["hit_flash"]) - dt)
	boss["state_t"] = float(boss["state_t"]) + dt
	var hit_cds: Dictionary = boss["hit_cds"]
	for hk in hit_cds.keys():
		var nv: float = float(hit_cds[hk]) - dt
		if nv <= 0.0:
			hit_cds.erase(hk)
		else:
			hit_cds[hk] = nv

	var stage: Dictionary = ctx["stage"]
	var main_r: Rect2 = stage["solids"][0]
	var floor_y: float = main_r.position.y
	var pos: Vector2 = boss["pos"]
	var st: String = str(boss["state"])
	var st_t: float = float(boss["state_t"])
	var phase: int = int(boss["phase"])
	var spd_k := 1.28 if phase == 2 else 1.0

	# Pick a living target fighter for aiming
	var aim_p := Vector2(0.0, floor_y - 24.0)
	for f in fighters:
		if f.state != "ko" and f.stocks > 0:
			aim_p = f.pos
			break

	match st:
		"hover":
			var target_h := Vector2(sin(battle_t * 0.85 * spd_k) * 240.0, -88.0 + cos(battle_t * 1.45) * 32.0)
			pos = pos.lerp(target_h, clampf(dt * 3.8, 0.0, 1.0))
			boss["facing"] = -1.0 if aim_p.x < pos.x else 1.0
			boss["atk_cd"] = float(boss["atk_cd"]) - dt * spd_k
			if float(boss["atk_cd"]) <= 0.0:
				var cycle := ["slap", "slam", "laser"]
				var nxt_i: int = int(boss["next_idx"]) % cycle.size()
				boss["next_idx"] = nxt_i + 1
				boss["state"] = str(cycle[nxt_i])
				boss["state_t"] = 0.0
				boss["did_burst"] = false
				boss["target_pos"] = aim_p
				if str(boss["state"]) == "slap":
					boss["facing"] = 1.0 if pos.x < 0.0 else -1.0
				audio.play_sfx("boss_roar", -6.0, 1.15 if phase == 2 else 1.0)
		"slap":
			var dir: float = float(boss["facing"])
			if st_t < 0.45:
				var wind := Vector2(-dir * 340.0, floor_y - 44.0)
				pos = pos.lerp(wind, clampf(dt * 7.5, 0.0, 1.0))
			elif st_t < 1.25:
				pos.x += dir * 680.0 * spd_k * dt
				pos.y = lerpf(pos.y, floor_y - 42.0, clampf(dt * 8.0, 0.0, 1.0))
				for f in fighters:
					if f.state in ["ko", "dodge", "held"] or f.invuln > 0.0 or hit_cds.has(f.slot):
						continue
					if f.pos.distance_to(pos) <= 84.0:
						hit_cds[f.slot] = 0.65
						f.apply_hit(null, 15.0 if phase == 1 else 19.0, 240.0, 1.18, 38.0, dir, false, true, ctx)
			else:
				boss["state"] = "hover"
				boss["state_t"] = 0.0
				boss["atk_cd"] = 1.5
		"slam":
			var tx: float = clampf((boss["target_pos"] as Vector2).x, main_r.position.x + 65.0, main_r.end.x - 65.0)
			if st_t < 0.55:
				pos = pos.lerp(Vector2(tx, -175.0), clampf(dt * 7.0, 0.0, 1.0))
			elif st_t < 0.85:
				pos = pos.lerp(Vector2(tx, floor_y - 46.0), clampf(dt * 18.0, 0.0, 1.0))
				if not bool(boss["did_burst"]) and pos.y >= floor_y - 62.0:
					boss["did_burst"] = true
					audio.play_sfx("hit_heavy", -1.5, 0.68)
					ctx["shake"] = maxf(float(ctx["shake"]), 16.0)
					vfx.append({"kind": "ring", "pos": Vector2(pos.x, floor_y), "t": 0.0, "dur": 0.36, "col": Color("ff9238"), "rad": 86.0})
					for sdir in [-1.0, 1.0]:
						projs.append({
							"owner": -99, "team": -99, "kind": "wave",
							"pos": Vector2(pos.x + sdir * 38.0, floor_y - 18.0),
							"vel": Vector2(sdir * (380.0 if phase == 1 else 490.0), 0.0),
							"dmg": 12.0 if phase == 1 else 15.0, "bkb": 215.0, "kbg": 1.08,
							"ang": 56.0, "rad": 22.0, "life": 1.35, "col": Color("ff7838"),
						})
					for f in fighters:
						if f.state in ["ko", "dodge", "held"] or f.invuln > 0.0 or hit_cds.has(f.slot):
							continue
						if f.pos.distance_to(pos) <= 95.0:
							hit_cds[f.slot] = 0.7
							var dx := signf(f.pos.x - pos.x) if absf(f.pos.x - pos.x) > 4.0 else 1.0
							f.apply_hit(null, 18.0 if phase == 1 else 22.0, 265.0, 1.24, 68.0, dx, false, true, ctx)
			elif st_t >= 1.35:
				boss["state"] = "hover"
				boss["state_t"] = 0.0
				boss["atk_cd"] = 1.45
		"laser":
			var side := 1.0 if (boss["target_pos"] as Vector2).x < 0.0 else -1.0
			var perch := Vector2(side * 285.0, -55.0)
			pos = pos.lerp(perch, clampf(dt * 5.8, 0.0, 1.0))
			boss["facing"] = -side
			if st_t >= 0.55 and not bool(boss["did_burst"]):
				boss["did_burst"] = true
				audio.play_sfx("laser", -2.5, 0.82)
				var shots := 5 if phase == 2 else 3
				var base_dir := (aim_p - pos).normalized()
				for si in shots:
					var spread_a := (float(si) - float(shots - 1) * 0.5) * 0.24
					var vdir := base_dir.rotated(spread_a)
					projs.append({
						"owner": -99, "team": -99, "kind": "laser",
						"pos": pos + Vector2(float(boss["facing"]) * 88.0, 0.0),
						"vel": vdir * (520.0 if phase == 1 else 640.0),
						"dmg": 11.0 if phase == 1 else 14.0, "bkb": 200.0, "kbg": 1.04,
						"ang": 44.0, "rad": 14.0, "life": 1.8, "col": Color("ff4478") if phase == 2 else Color("64e8ff"),
					})
			elif st_t >= 1.25:
				boss["state"] = "hover"
				boss["state_t"] = 0.0
				boss["atk_cd"] = 1.55
	boss["pos"] = pos


func _step_stage_hazards(stage: Dictionary, ctx: Dictionary) -> void:
	if not hazards_on:
		return
	var sid: String = str(stage.get("id", ""))
	# Live Phase Transformation Announcements across ALL 8 Stages!
	var ph_info := STAGES.stage_phase(stage, battle_t, true)
	var ph_id: String = str(ph_info["id"])
	if _last_stage_phase == "":
		_last_stage_phase = ph_id
	elif ph_id != _last_stage_phase:
		_last_stage_phase = ph_id
		audio.play_sfx("stage_shift", -2.5, 1.0)
		shake_mag = maxf(shake_mag, 10.0)
		_push_text_vfx(Vector2(-120.0, -98.0), 1.45, ph_info["col"], "STAGE SHIFT: %s" % str(ph_info["name"]))
	if sid == "stadium":
		var sm := STAGES.stadium_mode(stage, battle_t, true)
		_last_stad_mode = sm

	# Spawn Wacky Thematic Stage Projectiles & Roaming Objects (Tornadoes, Go-Karts, Podracers, Boulders, Koi, Beach Balls, Snowballs!)
	for ev_v in STAGES.stage_wave_events(stage, battle_t, true):
		var ev: Dictionary = ev_v
		var uid: int = int(ev["uid"])
		if _fired_stage_uids.has(uid):
			continue
		_fired_stage_uids[uid] = true
		var ekind: String = str(ev["kind"])
		projs.append({
			"owner": -88, "team": -88, "kind": ekind,
			"pos": ev["pos"], "vel": ev["vel"],
			"dmg": float(ev["dmg"]), "bkb": float(ev["bkb"]), "kbg": float(ev["kbg"]),
			"ang": float(ev["ang"]), "rad": float(ev["rad"]), "life": float(ev["life"]),
			"col": ev["col"], "hit_cds": {},
		})
		if ekind in ["racer", "tornado"]:
			audio.play_sfx("dodge", -2.5, 0.72 if ekind == "racer" else 0.85)
		elif ekind in ["trebuchet", "cannonball", "detonator"]:
			audio.play_sfx("fire_stream", -2.5, 0.90)
		elif ekind in ["beachball", "daruma", "koi"]:
			audio.play_sfx("bumper", -3.0, 1.05)
		else:
			audio.play_sfx("hit_heavy", -4.0, 0.92)
		var callout: String = str(ev.get("callout", ""))
		if callout != "":
			_push_text_vfx(Vector2(-95.0, -138.0), 1.15, ev["col"], callout)

	for hz_v in STAGES.stage_hazards(stage, battle_t, true):
		var hz: Dictionary = hz_v
		if str(hz["phase"]) != "active":
			continue
		var hkind: String = str(hz["kind"])
		var hpos: Vector2 = hz["pos"]
		var hrad: float = float(hz["rad"])
		var hdir: float = float(hz["dir"])
		var prog: float = float(hz["prog"])
		if hkind == "strafe":
			var scyc := int(floorf(battle_t / 7.0))
			if scyc != _last_strafe_cyc:
				_last_strafe_cyc = scyc
				audio.play_sfx("laser", -1.5, 0.72)
				shake_mag = maxf(shake_mag, 8.0)
				for si_s in 3:
					projs.append({
						"owner": -88, "team": -88, "kind": "laser",
						"pos": hpos + Vector2(-hdir * float(si_s) * 95.0, float(si_s - 1) * 16.0),
						"vel": Vector2(hdir * 780.0, 0.0),
						"dmg": 11.0, "bkb": 205.0, "kbg": 1.05,
						"ang": 42.0, "rad": 14.0, "life": 2.2, "col": Color("ff4448"),
					})
			continue
		if hkind == "geyser":
			continue
		if hkind == "black_hole_well":
			# Gentle cosmic gravity well bends airborne fighters toward center!
			for f_w in fighters:
				if f_w.state in ["ko", "dodge", "held"] or f_w.invuln > 0.0:
					continue
				var pv_w: Vector2 = hpos - f_w.pos
				var dl_w := pv_w.length()
				if dl_w < hrad and dl_w > 22.0:
					f_w.vel += pv_w.normalized() * (460.0 * (1.0 / 60.0))
			continue
		if prog < 0.08:
			if hkind == "spire_bolt":
				audio.play_sfx("lightning", -2.0, 0.92)
				shake_mag = maxf(shake_mag, 11.0)
			elif hkind == "comet" or hkind == "kraken_slap":
				audio.play_sfx("hit_heavy", -2.0, 0.85)
				shake_mag = maxf(shake_mag, 12.0)
			elif hkind == "orbital_beam":
				audio.play_sfx("laser", -1.0, 0.62)
				shake_mag = maxf(shake_mag, 11.0)
			elif hkind == "lava_vent" or hkind == "beacon_flare":
				audio.play_sfx("fire_stream", -2.5, 0.85)
		var hdmg: float = float(hz.get("dmg", 12.0))
		var hbkb: float = float(hz.get("bkb", 220.0))
		var hkbg: float = float(hz.get("kbg", 1.1))
		var hang: float = float(hz.get("ang", 68.0))
		for f in fighters:
			if f.state in ["ko", "dodge", "held"] or f.invuln > 0.0:
				continue
			var hkey := "%s_%d" % [hkind, int(f.slot)]
			if _haz_cds.has(hkey):
				continue
			var hit_ok := false
			if hkind == "spire_bolt":
				hit_ok = absf(f.pos.x - hpos.x) <= hrad and f.pos.y <= hpos.y + 135.0
			elif hkind == "orbital_beam":
				hit_ok = absf(f.pos.y - hpos.y) <= hrad + 14.0
			else:
				hit_ok = f.pos.distance_to(hpos) <= hrad + 20.0 * f.eff_scale()
			if hit_ok:
				_haz_cds[hkey] = 0.72
				var dx := hdir if absf(hdir) > 0.1 else signf(f.pos.x - hpos.x)
				if absf(dx) < 0.1:
					dx = 1.0
				f.apply_hit(null, hdmg, hbkb, hkbg, hang, dx, false, true, ctx, false, 1.0, hkind == "spire_bolt")


func _training_dummy_input(f: RefCounted, dt: float, ctx: Dictionary) -> Dictionary:
	if dummy_mode == 3:
		return f.compute_ai_input(dt, ctx)
	var out := {"mx": 0.0, "my": 0.0, "jump_p": false, "jump_h": false, "atk_p": false, "atk_h": false, "spc_p": false, "shd_p": false, "shd_h": false, "grb_p": false}
	if not f.on_ground and f.pos.y > 160.0:
		return f.compute_ai_input(dt, ctx) # Auto-recover back onto stage in Training!
	if dummy_mode == 1 and f.on_ground and int(floorf(battle_t * 1.4)) % 2 == 0:
		out["jump_p"] = true
		out["jump_h"] = true
	elif dummy_mode == 2 and f.on_ground:
		out["shd_h"] = (int(floorf(battle_t * 2.0)) % 2 == 0)
	return out


func _step_sudden_death(dt: float, stage: Dictionary) -> void:
	sd_bomb_t -= dt
	if sd_bomb_t <= 0.0:
		sd_bomb_t = 0.85
		var main_r: Rect2 = stage["solids"][0]
		items.append({
			"kind": "bomb",
			"pos": Vector2(randf_range(main_r.position.x + 25.0, main_r.end.x - 25.0), -280.0),
			"vel": Vector2(0.0, 140.0),
			"life": 8.0,
			"seed": randf() * TAU,
		})


func _spawn_assist(owner_f: RefCounted) -> void:
	var kinds := ["biplane", "whale", "kraken", "xwing", "aurelion", "gravesby", "tusk", "wren"]
	var k: String = str(kinds[randi() % kinds.size()])
	var pcol := ART.slot_color(owner_f.slot, team_mode, owner_f.team)
	var start_p := Vector2(-620.0 * owner_f.facing, -40.0)
	if k == "whale":
		start_p = Vector2(-520.0 * owner_f.facing, -120.0)
	elif k == "kraken":
		start_p = Vector2(owner_f.pos.x + owner_f.facing * 120.0, 110.0)
	elif k == "xwing":
		start_p = Vector2(-660.0 * owner_f.facing, -135.0)
	elif k == "aurelion":
		start_p = Vector2(-520.0 * owner_f.facing, 60.0)
	elif k == "gravesby":
		start_p = Vector2(0.0, -175.0)
	elif k == "tusk":
		start_p = Vector2(-540.0 * owner_f.facing, 112.0)
	elif k == "wren":
		start_p = Vector2(-460.0 * owner_f.facing, -75.0)
	assists.append({
		"kind": k, "owner": owner_f.slot, "team": owner_f.team,
		"pos": start_p, "dir": owner_f.facing, "life": 4.4,
		"col": pcol, "fire_cd": 0.25, "hit_cds": {},
	})
	var label := "CAPT. BARNABY!"
	match k:
		"whale": label = "MOBY CLOUD!"
		"kraken": label = "PINCH-A-KRAKEN!"
		"xwing": label = "GOOBER X-WING!"
		"aurelion": label = "AURELION SUN-STAG!"
		"gravesby": label = "SIR GRAVESBY QUIZ!"
		"tusk": label = "TUSK-TUSK FROST!"
		"wren": label = "WREN BOOMERANG!"
	vfx.append({"kind": "text", "pos": owner_f.pos + Vector2(-74.0, -48.0), "t": 0.0, "dur": 1.15, "col": pcol, "rad": 22.0, "txt": label})
	audio.play_sfx("item_get", -2.0, 0.85)


func _step_assists(dt: float, ctx: Dictionary) -> void:
	var keep: Array = []
	for a in assists:
		a["life"] = float(a["life"]) - dt
		if float(a["life"]) <= 0.0:
			continue
		var kind: String = str(a["kind"])
		var pos: Vector2 = a["pos"]
		var dir: float = float(a["dir"])
		var owner_slot: int = int(a["owner"])
		var a_team: int = int(a["team"])
		var hit_cds: Dictionary = a["hit_cds"]
		for k_cd in hit_cds.keys():
			var nv: float = float(hit_cds[k_cd]) - dt
			if nv <= 0.0:
				hit_cds.erase(k_cd)
			else:
				hit_cds[k_cd] = nv
		match kind:
			"biplane":
				pos.x += dir * 360.0 * dt
				pos.y = -55.0 + sin(battle_t * 5.0) * 35.0
				a["fire_cd"] = float(a["fire_cd"]) - dt
				if float(a["fire_cd"]) <= 0.0:
					a["fire_cd"] = 0.24
					projs.append({"owner": owner_slot, "team": a_team, "kind": "laser", "pos": pos + Vector2(dir * 34.0, 12.0), "vel": Vector2(dir * 420.0, 380.0), "dmg": 10.0, "bkb": 200.0, "kbg": 1.0, "ang": 48.0, "rad": 12.0, "life": 1.2, "col": Color("ffe066")})
					audio.play_sfx("laser", -7.0, 0.9)
			"whale":
				pos.x += dir * 240.0 * dt
				pos.y = 65.0 - absf(sin(battle_t * 3.8)) * 165.0
			"kraken":
				pos.y = 85.0 + sin(battle_t * 6.0) * 28.0
			"xwing":
				pos.x += dir * 480.0 * dt
				pos.y = -130.0 + sin(battle_t * 4.0) * 24.0
				a["fire_cd"] = float(a["fire_cd"]) - dt
				if float(a["fire_cd"]) <= 0.0:
					a["fire_cd"] = 0.20
					projs.append({"owner": owner_slot, "team": a_team, "kind": "laser", "pos": pos + Vector2(dir * 38.0, 16.0), "vel": Vector2(dir * 260.0, 560.0), "dmg": 12.0, "bkb": 220.0, "kbg": 1.12, "ang": 54.0, "rad": 14.0, "life": 1.2, "col": Color("ff4448")})
					audio.play_sfx("laser", -6.0, 1.2)
			"aurelion":
				pos.x += dir * 320.0 * dt
				pos.y = 95.0 - absf(sin(battle_t * 4.5)) * 185.0
				a["fire_cd"] = float(a["fire_cd"]) - dt
				if float(a["fire_cd"]) <= 0.0:
					a["fire_cd"] = 0.42
					projs.append({"owner": owner_slot, "team": a_team, "kind": "thunder", "pos": Vector2(pos.x, 120.0), "vel": Vector2.ZERO, "dmg": 14.0, "bkb": 240.0, "kbg": 1.22, "ang": 76.0, "rad": 28.0, "life": 0.28, "col": Color("ffe066")})
					audio.play_sfx("tipper", -5.0, 0.95)
			"gravesby":
				# Sir Gravesby hovers & rains glowing trivia-bolt lightning columns!
				pos.x = sin(battle_t * 1.9) * 210.0
				pos.y = -175.0 + cos(battle_t * 3.1) * 18.0
				a["fire_cd"] = float(a["fire_cd"]) - dt
				if float(a["fire_cd"]) <= 0.0:
					a["fire_cd"] = 0.58
					var tx_g := randf_range(-270.0, 270.0)
					projs.append({"owner": owner_slot, "team": a_team, "kind": "thunder", "pos": Vector2(tx_g, 130.0), "vel": Vector2.ZERO, "dmg": 14.0, "bkb": 235.0, "kbg": 1.20, "ang": 78.0, "rad": 30.0, "life": 0.26, "col": Color("d4a4ff")})
					audio.play_sfx("lightning", -4.5, 1.15)
			"tusk":
				# Tusk-Tusk Holiday Narwhal charges across deck unleashing sparkling frost waves!
				pos.x += dir * 370.0 * dt
				pos.y = 112.0 + sin(battle_t * 9.0) * 14.0
				a["fire_cd"] = float(a["fire_cd"]) - dt
				if float(a["fire_cd"]) <= 0.0:
					a["fire_cd"] = 0.34
					projs.append({"owner": owner_slot, "team": a_team, "kind": "wave", "pos": pos + Vector2(dir * 52.0, -4.0), "vel": Vector2(dir * 520.0, -40.0), "dmg": 12.0, "bkb": 225.0, "kbg": 1.12, "ang": 62.0, "rad": 24.0, "life": 0.9, "col": Color("7ceeff")})
					audio.play_sfx("shine", -5.5, 1.28)
			"wren":
				# Wren soars in figure-8 & flings looping golden boomerangs!
				pos.x = sin(battle_t * 1.6) * 320.0
				pos.y = -90.0 + sin(battle_t * 3.2) * 42.0
				a["fire_cd"] = float(a["fire_cd"]) - dt
				if float(a["fire_cd"]) <= 0.0:
					a["fire_cd"] = 0.52
					projs.append({"owner": owner_slot, "team": a_team, "kind": "boomerang", "pos": pos + Vector2(dir * 26.0, 0.0), "vel": Vector2(dir * 540.0, 95.0), "dmg": 11.0, "bkb": 205.0, "kbg": 1.04, "ang": 52.0, "rad": 22.0, "life": 1.45, "b_accel": -dir * 740.0, "col": Color("ffe45c")})
					audio.play_sfx("dodge", -5.0, 1.25)
		a["pos"] = pos
		var hit_r := 76.0 if kind == "whale" else (68.0 if kind == "kraken" else (58.0 if kind == "aurelion" else 42.0))
		var owner_f: RefCounted = null
		for cand in fighters:
			if cand.slot == owner_slot:
				owner_f = cand
				break
		if bool(boss.get("alive", false)) and not hit_cds.has(-99):
			var bpos: Vector2 = boss["pos"]
			if bpos.distance_to(pos) <= hit_r + 74.0:
				hit_cds[-99] = 0.45
				boss["hp"] = maxf(0.0, float(boss["hp"]) - 20.0)
				boss["hit_flash"] = 0.14
				if owner_f != null:
					owner_f.dmg_dealt += 20.0
					if float(boss["hp"]) <= 0.0:
						owner_f.kos += 1
				audio.play_sfx("hit_heavy", -3.0, 1.0)
				vfx.append({"kind": "hit", "pos": bpos, "t": 0.0, "dur": 0.28, "col": Color("ffe855"), "rad": 42.0, "seed": randf() * TAU})
		if rule_mode != "boss" or training_mode:
			for f in fighters:
				if f.slot == owner_slot or f.state in ["ko", "dodge", "held"] or f.invuln > 0.0:
					continue
				if team_mode and f.team == a_team:
					continue
				if hit_cds.has(f.slot):
					continue
				if f.pos.distance_to(pos) <= hit_r:
					hit_cds[f.slot] = 0.55
					f.apply_hit(owner_f, 16.0, 265.0, 1.32, 58.0, dir, false, true, ctx)
		keep.append(a)
	assists = keep


func _try_share_stock(eliminated: RefCounted) -> bool:
	for mate in fighters:
		if mate != eliminated and mate.team == eliminated.team and mate.stocks >= 2:
			mate.stocks -= 1
			eliminated.stocks = 1
			var stage := STAGES.get_stage(selected_stage)
			var spawns: Array = stage["spawns"]
			eliminated.respawn(spawns[eliminated.slot % spawns.size()])
			audio.play_sfx("item_get", -3.0, 1.1)
			vfx.append({"kind": "text", "pos": eliminated.pos + Vector2(-60.0, -34.0), "t": 0.0, "dur": 1.0, "col": Color("9bff6a"), "rad": 20.0, "txt": "STOCK SHARED!"})
			return true
	return false


func _spawn_item(kind: String, pos: Vector2, vel: Vector2 = Vector2(0.0, 60.0), beam: float = 0.65) -> Dictionary:
	var hp_val := 22.0 if kind == "slopball" else (12.0 if kind == "crate" else 1.0)
	var it := {
		"kind": kind,
		"pos": pos,
		"vel": vel,
		"life": 22.0 if kind in ["slopball", "crate"] else 18.0,
		"seed": randf() * TAU,
		"hp": hp_val,
		"max_hp": hp_val,
		"hit_flash": 0.0,
		"spawn_beam": beam,
		"age": 0.0,
		"on_ground": false,
		"walking": false,
		"walk_dir": 1.0 if randf() < 0.5 else -1.0,
		"deployed": false,
		"deploy_t": 0.0,
		"last_attacker": -1,
		"owner": -1,
		"hit_cds": {},
	}
	items.append(it)
	return it


func _step_items(dt: float, ctx: Dictionary) -> void:
	var stage: Dictionary = ctx["stage"]
	var main_r: Rect2 = stage["solids"][0]
	var max_it := 5 if item_freq >= 2 else 3
	if items_enabled:
		item_spawn_t -= dt
		if item_spawn_t <= 0.0 and items.size() < max_it:
			item_spawn_t = randf_range(2.6, 4.6) if item_freq >= 2 else randf_range(4.8, 7.8)
			var kinds := [
				"crate", "crate", "tomato", "heart", "bat", "beam_sword", "ray_gun", "fire_flower",
				"star", "hammer", "bomb", "bumper", "capsule", "slopball",
				"mushroom_big", "mushroom_mini", "warp_star", "lightning",
			]
			var k: String = str(kinds[randi() % kinds.size()])
			# Only 1 Smash Ball at a time!
			if k == "slopball":
				for ex_it in items:
					if str(ex_it.get("kind", "")) == "slopball":
						k = "crate"
						break
			var sx := randf_range(main_r.position.x + 55.0, main_r.end.x - 55.0)
			_spawn_item(k, Vector2(sx, -270.0 if k != "slopball" else -65.0), Vector2(0.0, 50.0), 0.65)
	if items.is_empty():
		return

	var solids_i := STAGES.all_solids(stage, battle_t, hazards_on)
	var plats_i := STAGES.all_platforms(stage, battle_t, hazards_on)
	var keep: Array = []
	var newly_spawned: Array = []
	for it in items:
		it["life"] = float(it["life"]) - dt
		it["age"] = float(it.get("age", 0.0)) + dt
		it["hit_flash"] = maxf(0.0, float(it.get("hit_flash", 0.0)) - dt)
		it["spawn_beam"] = maxf(0.0, float(it.get("spawn_beam", 0.0)) - dt)
		it["deploy_t"] = maxf(0.0, float(it.get("deploy_t", 0.0)) - dt)
		if float(it["life"]) <= 0.0:
			continue
		var kind: String = str(it["kind"])
		var vel: Vector2 = it["vel"]
		var pos: Vector2 = it["pos"]
		var rad_i := 22.0 if kind == "crate" else 14.0

		# Handle shattered Wooden Crate bursting into 2-3 surprise items!
		if kind == "crate" and float(it.get("hp", 12.0)) <= 0.0:
			audio.play_sfx("crate_break", -1.5, 0.92)
			shake_mag = maxf(shake_mag, 9.0)
			vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.34, "col": Color("d89a48"), "rad": 52.0, "seed": randf() * TAU})
			_push_text_vfx(pos + Vector2(-56.0, -36.0), 0.72, Color("ffe488"), "CRATE SMASH!!")
			var loot_pool := ["tomato", "heart", "bat", "beam_sword", "ray_gun", "fire_flower", "star", "bomb", "bumper", "capsule", "mushroom_big", "mushroom_mini", "warp_star", "lightning", "hammer"]
			var drop_n := 2 + (randi() % 2)
			for di_l in drop_n:
				var lk: String = str(loot_pool[randi() % loot_pool.size()])
				var lvx := (float(di_l) - float(drop_n - 1) * 0.5) * 145.0 + randf_range(-35.0, 35.0)
				newly_spawned.append({"kind": lk, "pos": pos + Vector2(0.0, -14.0), "vel": Vector2(lvx, -260.0), "beam": 0.0})
			continue

		# Handle shattered Smash Ball granting Archetype Final Smash to the breaker!
		if kind == "slopball" and float(it.get("hp", 22.0)) <= 0.0:
			var att_slot: int = int(it.get("last_attacker", -1))
			var winner_f: RefCounted = null
			for cand in fighters:
				if cand.slot == att_slot and cand.state != "ko":
					winner_f = cand
					break
			if winner_f == null and not fighters.is_empty():
				winner_f = fighters[0]
			if winner_f != null:
				winner_f.final_ready = true
				var fn_s: String = str(winner_f.data.get("final_name", "FINAL SMASH!"))
				audio.play_sfx("final_smash", -2.0, 1.15)
				shake_mag = maxf(shake_mag, 16.0)
				vfx.append({"kind": "killspark", "pos": pos, "t": 0.0, "dur": 0.45, "col": Color("ffe855"), "rad": 86.0, "seed": randf() * TAU})
				_push_text_vfx(winner_f.pos + Vector2(-78.0, -48.0), 1.25, Color("ffe855"), "FINAL SMASH READY! [B]")
				vfx.append({"kind": "ring", "pos": pos, "t": 0.0, "dur": 0.40, "col": Color("ff78d8"), "rad": 78.0})
			continue

		# Physics per item type
		if kind == "slopball":
			# Floating Smash Ball weaves evasively across the stage!
			var tx := sin(battle_t * 0.92 + float(it["seed"])) * (main_r.size.x * 0.44)
			var ty := -55.0 + cos(battle_t * 1.48 + float(it["seed"])) * 98.0
			pos = pos.lerp(Vector2(tx, ty), clampf(dt * 4.5, 0.0, 1.0)) + vel * dt
			vel *= pow(0.08, dt)
		elif kind == "bumper" and bool(it.get("deployed", false)):
			# Deployed spinning Smash Bumper slows to a floating hover mid-air!
			pos += vel * dt
			vel *= pow(0.04, dt)
		elif kind == "spring_pad":
			# Wildcard Stage Trampoline gently settles onto floor/platform
			vel.y = minf(vel.y + 780.0 * dt, 340.0)
			var ny_s := pos.y + vel.y * dt
			for sr_v in solids_i:
				var sr: Rect2 = sr_v
				if pos.x >= sr.position.x and pos.x <= sr.end.x and pos.y + 10.0 <= sr.position.y + 16.0 and ny_s + 10.0 >= sr.position.y:
					ny_s = sr.position.y - 10.0
					vel.y = 0.0
					break
			pos.y = ny_s
		else:
			# Real bouncing physics on ALL solids AND dynamic soft platforms!
			vel.y = minf(vel.y + 780.0 * dt, 420.0)
			var prev_y := pos.y
			pos += vel * dt
			var landed := false
			for sr_v in solids_i:
				var sr: Rect2 = sr_v
				if pos.x > sr.position.x and pos.x < sr.end.x and vel.y >= 0.0 and prev_y + rad_i <= sr.position.y + 16.0 and pos.y + rad_i >= sr.position.y:
					pos.y = sr.position.y - rad_i
					if absf(vel.y) > 130.0:
						vel.y = -vel.y * 0.36
						vel.x *= 0.72
					else:
						vel.y = 0.0
						vel.x = move_toward(vel.x, 0.0, 540.0 * dt)
					landed = true
					break
			if not landed and vel.y >= 0.0:
				for pd_v in plats_i:
					var pd: Dictionary = pd_v
					var pr: Rect2 = pd["rect"]
					if pos.x > pr.position.x and pos.x < pr.end.x and prev_y + rad_i <= pr.position.y + 16.0 and pos.y + rad_i >= pr.position.y:
						pos.y = pr.position.y - rad_i
						pos += (pd["vel"] as Vector2) * dt
						if absf(vel.y) > 130.0:
							vel.y = -vel.y * 0.32
							vel.x *= 0.72
						else:
							vel.y = 0.0
							vel.x = move_toward(vel.x, 0.0, 540.0 * dt)
						landed = true
						break
			it["on_ground"] = landed

			# Walking Bob-Slop AI: after 2.2s on ground, sprouts legs and marches toward nearest fighter!
			if kind == "bomb":
				if landed and float(it["age"]) >= 2.2:
					it["walking"] = true
				if bool(it.get("walking", false)):
					var near_dx := float(it.get("walk_dir", 1.0))
					var best_bd := 420.0
					for f_b in fighters:
						if f_b.state != "ko":
							var dd: float = pos.distance_to(f_b.pos as Vector2)
							if dd < best_bd:
								best_bd = dd
								near_dx = signf(f_b.pos.x - pos.x) if absf(f_b.pos.x - pos.x) > 8.0 else near_dx
					it["walk_dir"] = near_dx
					vel.x = near_dx * 115.0
					if float(it["age"]) >= 6.4:
						_explode_bobomb(pos, null, ctx)
						continue

		it["pos"] = pos
		it["vel"] = vel

		# Deployed Bumper & Spring Pad interactions (stay active, don't get consumed!)
		if kind == "bumper" and bool(it.get("deployed", false)):
			var hcds: Dictionary = it.get("hit_cds", {})
			for hk in hcds.keys():
				var nv: float = float(hcds[hk]) - dt
				if nv <= 0.0:
					hcds.erase(hk)
				else:
					hcds[hk] = nv
			it["hit_cds"] = hcds
			if float(it.get("deploy_t", 0.0)) <= 0.0:
				for f in fighters:
					if f.state in ["ko", "dodge", "held"] or f.invuln > 0.0 or hcds.has(f.slot):
						continue
					if f.pos.distance_to(pos) <= 38.0 + 18.0 * f.eff_scale():
						hcds[f.slot] = 0.42
						var bdir: Vector2 = ((f.pos as Vector2) - pos).normalized()
						if bdir.length() < 0.1:
							bdir = Vector2(1.0, -0.5).normalized()
						audio.play_sfx("bumper", -1.5, randf_range(0.92, 1.12))
						vfx.append({"kind": "ring", "pos": pos, "t": 0.0, "dur": 0.30, "col": Color("ff58a8"), "rad": 52.0})
						vfx.append({"kind": "text", "pos": pos + Vector2(-36.0, -34.0), "t": 0.0, "dur": 0.55, "col": Color("ffe855"), "rad": 16.0, "txt": "BOING!!"})
						f.apply_hit(null, 9.0, 290.0, 1.28, 42.0, signf(bdir.x) if absf(bdir.x) > 0.1 else 1.0, false, true, ctx)
			keep.append(it)
			continue

		if kind == "spring_pad":
			var sp_cds: Dictionary = it.get("hit_cds", {})
			for hk in sp_cds.keys():
				var nv: float = float(sp_cds[hk]) - dt
				if nv <= 0.0:
					sp_cds.erase(hk)
				else:
					sp_cds[hk] = nv
			it["hit_cds"] = sp_cds
			for f in fighters:
				if f.state in ["ko", "ledge", "held"] or sp_cds.has(f.slot):
					continue
				if f.vel.y >= -60.0 and f.pos.distance_to(pos) <= 40.0:
					sp_cds[f.slot] = 0.40
					f.vel.y = -f.jump_v * 1.48
					f.on_ground = false
					f.state = "air"
					f.jumps_left = f.max_jumps
					audio.play_sfx("spring", -2.5, randf_range(0.98, 1.14))
					vfx.append({"kind": "ring", "pos": pos, "t": 0.0, "dur": 0.28, "col": Color("ff4858"), "rad": 42.0})
					vfx.append({"kind": "text", "pos": pos + Vector2(-34.0, -32.0), "t": 0.0, "dur": 0.45, "col": Color("ffe866"), "rad": 14.0, "txt": "SPRING!"})
			keep.append(it)
			continue

		# Standard Fighter Touch / Pickup Interactions (Crates & Smash Ball must be broken by attacking/grabbing!)
		var picked := false
		for f in fighters:
			if f.state in ["ko", "ledge", "held"]:
				continue
			if kind == "crate":
				continue
			if kind == "slopball":
				# Fast aerials/dashes colliding directly into Smash Ball also chip 5 HP so even wild clashes crack it!
				if f.pos.distance_to(pos) < 34.0 * f.eff_scale() and f.vel.length() > 380.0 and float(it.get("hit_flash", 0.0)) <= 0.0:
					it["hp"] = float(it.get("hp", 22.0)) - 6.0
					it["hit_flash"] = 0.22
					it["last_attacker"] = f.slot
					it["vel"] = f.vel.normalized() * 240.0
					audio.play_sfx("parry", -4.0, 1.25)
					vfx.append({"kind": "ring", "pos": pos, "t": 0.0, "dur": 0.22, "col": Color("ffe855"), "rad": 36.0})
				continue
			if f.pos.distance_to(pos) < 40.0 * maxf(1.0, f.eff_scale()):
				match kind:
					"capsule":
						_spawn_assist(f)
					"tomato":
						f.percent = maxf(0.0, f.percent - 30.0)
						f.hp = minf(f.max_hp, f.hp + 30.0)
						audio.play_sfx("heal", -3.0)
						_push_text_vfx(f.pos + Vector2(-48.0, -34.0), 0.85, Color("7eff68"), "-30% TOMATO!")
					"heart":
						f.percent = maxf(0.0, f.percent - 60.0)
						f.hp = minf(f.max_hp, f.hp + 60.0)
						audio.play_sfx("heal", -2.0, 1.15)
						vfx.append({"kind": "ring", "pos": f.pos, "t": 0.0, "dur": 0.40, "col": Color("ff5888"), "rad": 52.0})
						_push_text_vfx(f.pos + Vector2(-58.0, -38.0), 0.95, Color("ff7aa8"), "-60% HEART!!")
					"star":
						f.star_t = 7.0
						audio.play_sfx("item_get", -2.5, 1.15)
						_push_text_vfx(f.pos + Vector2(-52.0, -34.0), 0.9, Color("ffe838"), "STARMAN!!")
					"bat":
						f.held_item = "bat"
						audio.play_sfx("item_get", -3.0, 0.95)
						_push_text_vfx(f.pos + Vector2(-60.0, -34.0), 0.9, Color("ffe066"), "HOME-RUN BAT!")
					"hammer":
						f.hammer_t = 5.5
						audio.play_sfx("hammer", -2.0, 1.0)
						_push_text_vfx(f.pos + Vector2(-60.0, -34.0), 1.0, Color("ffd43b"), "GOLDEN HAMMER!!")
					"beam_sword":
						f.held_item = "beam_sword"
						audio.play_sfx("laser", -3.0, 1.35)
						_push_text_vfx(f.pos + Vector2(-60.0, -34.0), 0.9, Color("7ceeff"), "BEAM SWORD!")
					"ray_gun":
						f.held_item = "ray_gun"
						f.ray_ammo = 8
						audio.play_sfx("item_get", -2.5, 1.25)
						_push_text_vfx(f.pos + Vector2(-58.0, -34.0), 0.9, Color("64ff88"), "RAY GUN (8 SHOTS)!")
					"fire_flower":
						f.held_item = "fire_flower"
						f.fire_fuel = 2.8
						audio.play_sfx("fire_stream", -3.0, 1.15)
						_push_text_vfx(f.pos + Vector2(-58.0, -34.0), 0.9, Color("ff7a28"), "FIRE FLOWER!!")
					"bumper":
						f.held_item = "bumper"
						audio.play_sfx("bumper", -3.5, 1.2)
						_push_text_vfx(f.pos + Vector2(-58.0, -34.0), 0.9, Color("ff58a8"), "BUMPER! [ATK] DROP")
					"mushroom_big":
						f.size_mul = 1.55
						f.size_t = 8.5
						audio.play_sfx("grow", -2.0, 1.0)
						vfx.append({"kind": "ring", "pos": f.pos, "t": 0.0, "dur": 0.42, "col": Color("ff4848"), "rad": 64.0})
						_push_text_vfx(f.pos + Vector2(-62.0, -48.0), 1.0, Color("ff6254"), "GIANT MODE!!")
					"mushroom_mini":
						f.size_mul = 0.62
						f.size_t = 7.5
						audio.play_sfx("shrink", -2.0, 1.05)
						vfx.append({"kind": "ring", "pos": f.pos, "t": 0.0, "dur": 0.36, "col": Color("b24aff"), "rad": 42.0})
						_push_text_vfx(f.pos + Vector2(-52.0, -34.0), 0.95, Color("c87aff"), "TINY MUSHROOM!")
					"warp_star":
						f.warp_star_t = 2.05
						f.warp_star_phase = "rise"
						f.warp_star_x = f.pos.x
						audio.play_sfx("warp_up", -1.5, 1.0)
						vfx.append({"kind": "ring", "pos": f.pos, "t": 0.0, "dur": 0.42, "col": Color("ffe855"), "rad": 58.0})
						_push_text_vfx(f.pos + Vector2(-58.0, -42.0), 0.95, Color("ffe855"), "WARP STAR!!")
					"lightning":
						audio.play_sfx("lightning", -1.5, 1.0)
						shake_mag = maxf(shake_mag, 12.0)
						_push_text_vfx(f.pos + Vector2(-68.0, -42.0), 1.0, Color("ffe838"), "LIGHTNING SHRINK!!")
						for rival in fighters:
							if rival == f or rival.state == "ko":
								continue
							if team_mode and rival.team == f.team:
								continue
							rival.size_mul = 0.64
							rival.size_t = 6.5
							vfx.append({"kind": "ring", "pos": rival.pos, "t": 0.0, "dur": 0.34, "col": Color("ffe838"), "rad": 42.0})
					"bomb":
						_explode_bobomb(pos, f, ctx)
				picked = true
				break
		if not picked:
			keep.append(it)
	items = keep
	for ns in newly_spawned:
		_spawn_item(str(ns["kind"]), ns["pos"] as Vector2, ns["vel"] as Vector2, float(ns["beam"]))


func _explode_bobomb(pos: Vector2, trigger_f: RefCounted, ctx: Dictionary) -> void:
	audio.play_sfx("ko", -2.5, 1.22)
	shake_mag = maxf(shake_mag, 18.0)
	vfx.append({"kind": "killspark", "pos": pos, "t": 0.0, "dur": 0.44, "col": Color("ff7a28"), "rad": 115.0, "seed": randf() * TAU})
	vfx.append({"kind": "ring", "pos": pos, "t": 0.0, "dur": 0.40, "col": Color("ffe866"), "rad": 120.0})
	for other in fighters:
		if other.state != "ko" and other.pos.distance_to(pos) < 128.0:
			var dx := signf(other.pos.x - pos.x) if absf(other.pos.x - pos.x) > 4.0 else 1.0
			other.apply_hit(trigger_f, 24.0, 290.0, 1.44, 62.0, dx, false, true, ctx)


func _step_projectiles(dt: float, ctx: Dictionary) -> void:
	var stage: Dictionary = ctx["stage"]
	var br: Rect2 = stage["blast"]
	var keep: Array = []
	for p in projs:
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) <= 0.0:
			continue
		var kind: String = str(p["kind"])
		var vel: Vector2 = p["vel"]
		var owner_slot: int = int(p["owner"])
		var p_team: int = int(p["team"])
		if kind == "arc" or kind == "bomb" or kind == "fireball" or kind == "tjolt" or kind == "thrown_bomb" or kind == "thrown_crate" or kind == "banana_trap" or kind in ["boulder", "snowball", "trebuchet", "beachball", "daruma", "cannonball", "detonator", "koi"]:
			if kind == "banana_trap" and bool(p.get("armed", false)):
				vel = Vector2.ZERO
				p["vel"] = vel
			else:
				var g_proj := 980.0
				if kind == "fireball":
					g_proj = 860.0
				elif kind == "beachball":
					g_proj = 540.0
				elif kind == "detonator":
					g_proj = 520.0
				elif kind == "koi":
					g_proj = 920.0
				vel.y += g_proj * dt
				p["vel"] = vel
		elif kind == "moon_drop":
			# Colossal falling Moon/Piano/Anvil accelerates steadily straight down!
			vel.y = minf(vel.y + 420.0 * dt, 780.0)
			p["vel"] = vel
		elif kind == "sonic_wave":
			# Expanding 360° Sonic Honk ring reflects enemy projectiles inside its wave!
			p["rad"] = float(p["rad"]) + 280.0 * dt
			var sw_p: Vector2 = p["pos"]
			var sw_r: float = float(p["rad"])
			for other_p in projs:
				if other_p == p or int(other_p.get("owner", -1)) == owner_slot:
					continue
				if str(other_p.get("kind", "")) in ["final_beam", "thunder", "black_hole", "mini_hole", "moon_drop", "sonic_wave", "tornado"]:
					continue
				if (other_p["pos"] as Vector2).distance_to(sw_p) <= sw_r + float(other_p.get("rad", 12.0)):
					other_p["owner"] = owner_slot
					other_p["team"] = p_team
					other_p["vel"] = -(other_p["vel"] as Vector2) * 1.4
		elif kind == "turret_drone":
			# Orbiting/hovering autonomous Pulse Drone fires lasers at nearest rival!
			vel.x *= pow(0.35, dt)
			vel.y = sin(battle_t * 5.2 + float(owner_slot) * 1.7) * 48.0
			p["vel"] = vel
			var pcd: float = float(p.get("pulse_cd", 0.5)) - dt
			if pcd <= 0.0:
				pcd = 0.95
				var dp_pos: Vector2 = p["pos"]
				var aim_v := Vector2.ZERO
				var best_td := 430.0
				for cf_t in fighters:
					if cf_t.slot == owner_slot or cf_t.state == "ko":
						continue
					if (rule_mode == "boss" and not training_mode and owner_slot >= 0) or (team_mode and cf_t.team == p_team and owner_slot >= 0):
						continue
					var td := dp_pos.distance_to(cf_t.pos)
					if td < best_td:
						best_td = td
						aim_v = (cf_t.pos - dp_pos).normalized()
				if aim_v != Vector2.ZERO:
					keep.append({
						"owner": owner_slot, "team": p_team, "kind": "laser",
						"pos": dp_pos + aim_v * 18.0, "vel": aim_v * 680.0,
						"dmg": 5.5, "bkb": 110.0, "kbg": 0.55, "ang": 46.0, "rad": 9.0, "life": 0.72, "col": p["col"],
					})
					audio.play_sfx("laser", -7.0, 1.48)
			p["pulse_cd"] = pcd
		elif kind == "wisp":
			vel.y = sin(battle_t * 5.2 + float(p.get("rad", 20.0))) * 145.0
			p["vel"] = vel
		elif kind == "tornado":
			# Swirling Hyrule Tornado sucks nearby fighters upward into its funnel!
			var tp_w: Vector2 = p["pos"]
			for f_tw in fighters:
				if f_tw.state in ["ko", "dodge", "held"] or f_tw.invuln > 0.0:
					continue
				if absf(f_tw.pos.x - tp_w.x) < 76.0 and f_tw.pos.y <= tp_w.y + 42.0 and f_tw.pos.y >= tp_w.y - 125.0:
					f_tw.vel.y = minf(f_tw.vel.y, -420.0)
					f_tw.vel.x += signf(tp_w.x - f_tw.pos.x) * 320.0 * dt
		elif kind == "boomerang":
			vel.x += float(p.get("b_accel", 0.0)) * dt
			p["vel"] = vel
		elif kind == "helix_wave":
			vel.y = sin(float(p["life"]) * 12.0) * 320.0
			p["vel"] = vel
		elif kind == "black_hole" or kind == "mini_hole":
			# Astral Singularity / Mini Gravity Well pulls rival fighters inward, then pops!
			var is_mini := (kind == "mini_hole")
			var bh_p: Vector2 = p["pos"]
			var owner_bh: RefCounted = null
			for cand in fighters:
				if cand.slot == owner_slot:
					owner_bh = cand
					break
			var pull_r := 240.0 if is_mini else 440.0
			var pull_f := 880.0 if is_mini else 1350.0
			for f_bh in fighters:
				if f_bh.slot == owner_slot or f_bh.state in ["ko", "dodge"] or f_bh.invuln > 0.0:
					continue
				if (rule_mode == "boss" and not training_mode and owner_slot >= 0) or (team_mode and f_bh.team == p_team and owner_slot >= 0):
					continue
				var pull_v: Vector2 = bh_p - f_bh.pos
				var pd_bh := pull_v.length()
				if pd_bh < pull_r and pd_bh > 12.0:
					f_bh.vel += pull_v.normalized() * (pull_f * dt)
			if float(p["life"]) <= 0.14 and not bool(p.get("detonated", false)):
				p["detonated"] = true
				audio.play_sfx("warp_boom", -3.0 if is_mini else -1.0, 1.25 if is_mini else 0.95)
				shake_mag = maxf(shake_mag, 10.0 if is_mini else 22.0)
				vfx.append({"kind": "killspark", "pos": bh_p, "t": 0.0, "dur": 0.36 if is_mini else 0.50, "col": Color("d482ff"), "rad": 78.0 if is_mini else 135.0, "seed": randf() * TAU})
				vfx.append({"kind": "ring", "pos": bh_p, "t": 0.0, "dur": 0.34 if is_mini else 0.45, "col": Color("7ceeff"), "rad": 90.0 if is_mini else 150.0})
				var pop_r := 130.0 if is_mini else 215.0
				for f_bh2 in fighters:
					if f_bh2.slot == owner_slot or f_bh2.state in ["ko", "dodge"] or f_bh2.invuln > 0.0:
						continue
					if (rule_mode == "boss" and not training_mode and owner_slot >= 0) or (team_mode and f_bh2.team == p_team and owner_slot >= 0):
						continue
					if f_bh2.pos.distance_to(bh_p) <= pop_r:
						var dx_b := signf(f_bh2.pos.x - bh_p.x) if absf(f_bh2.pos.x - bh_p.x) > 4.0 else 1.0
						f_bh2.apply_hit(owner_bh, float(p["dmg"]), float(p["bkb"]), float(p["kbg"]), 76.0 if is_mini else 62.0, dx_b, false, true, ctx, not is_mini)
			keep.append(p)
			continue
		elif kind == "missile":
			# Gentle Homing Missile curves toward nearest opposing target!
			var m_pos: Vector2 = p["pos"]
			var best_t_pos := Vector2.INF
			var best_d := 560.0
			if owner_slot >= 0 and bool(boss.get("alive", false)):
				best_t_pos = boss["pos"]
				best_d = m_pos.distance_to(best_t_pos)
			for cand_f in fighters:
				if cand_f.slot == owner_slot or cand_f.state == "ko":
					continue
				if (rule_mode == "boss" and not training_mode and owner_slot >= 0) or (team_mode and cand_f.team == p_team and owner_slot >= 0):
					continue
				var dd := m_pos.distance_to(cand_f.pos)
				if dd < best_d:
					best_d = dd
					best_t_pos = cand_f.pos
			if best_t_pos != Vector2.INF and vel.length() > 1.0:
				var want_v := (best_t_pos - m_pos).normalized() * vel.length()
				vel = vel.lerp(want_v, clampf(dt * 3.4, 0.0, 1.0)).normalized() * vel.length()
				p["vel"] = vel
		var pos: Vector2 = (p["pos"] as Vector2) + vel * dt
		p["pos"] = pos
		# Wacky Stage Objects bounce, roll, grow & detonate across ALL solid decks!
		if kind in ["boulder", "snowball", "trebuchet", "beachball", "daruma", "cannonball", "detonator"]:
			var bounced_solid := false
			for sr_o in STAGES.all_solids(stage, battle_t, hazards_on):
				var sro: Rect2 = sr_o
				if pos.x >= sro.position.x and pos.x <= sro.end.x and pos.y >= sro.position.y - float(p["rad"]) * 0.85 and pos.y <= sro.position.y + 38.0 and vel.y > 0.0:
					pos.y = sro.position.y - float(p["rad"]) * 0.85
					bounced_solid = true
					if kind == "trebuchet":
						audio.play_sfx("hit_heavy", -1.5, 0.78)
						shake_mag = maxf(shake_mag, 12.0)
						vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.38, "col": Color("ff6224"), "rad": 74.0, "seed": randf() * TAU})
						for f_tr in fighters:
							if f_tr.state in ["ko", "dodge", "held"] or f_tr.invuln > 0.0:
								continue
							if f_tr.pos.distance_to(pos) <= 90.0:
								f_tr.apply_hit(null, float(p["dmg"]), float(p["bkb"]), float(p["kbg"]), 62.0, signf(f_tr.pos.x - pos.x), false, true, ctx)
						p["life"] = 0.0
					elif kind == "beachball":
						vel.y = -maxf(380.0, absf(vel.y) * 0.92)
						audio.play_sfx("bumper", -6.0, 1.25)
					elif kind == "snowball":
						vel.y = -minf(180.0, absf(vel.y) * 0.35)
						p["rad"] = minf(44.0, float(p["rad"]) + 24.0 * dt)
					elif kind == "boulder" or kind == "daruma" or kind == "cannonball":
						vel.y = -maxf(165.0, absf(vel.y) * 0.62)
						vfx.append({"kind": "smoke", "pos": pos + Vector2(0.0, float(p["rad"]) * 0.7), "t": 0.0, "dur": 0.16, "col": Color("ffe496"), "rad": 12.0})
					elif kind == "detonator":
						vel.y = -maxf(140.0, absf(vel.y) * 0.56)
						vel.x *= 0.88
					p["pos"] = pos
					p["vel"] = vel
					break
			if float(p["life"]) <= 0.0:
				continue
			if kind == "detonator" and float(p["life"]) <= 0.15:
				audio.play_sfx("warp_boom", -2.0, 1.05)
				shake_mag = maxf(shake_mag, 13.0)
				vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.36, "col": Color("ff5838"), "rad": 86.0, "seed": randf() * TAU})
				for f_dt in fighters:
					if f_dt.state in ["ko", "dodge", "held"] or f_dt.invuln > 0.0:
						continue
					if f_dt.pos.distance_to(pos) <= 98.0:
						f_dt.apply_hit(null, float(p["dmg"]), float(p["bkb"]), float(p["kbg"]), 64.0, signf(f_dt.pos.x - pos.x), false, true, ctx)
				continue
			var _bs_unused := bounced_solid
		# Per-fighter cooldown tick for piercing stage objects (tornadoes, racers, boulders, beachballs!)
		if p.has("hit_cds"):
			var hcds: Dictionary = p["hit_cds"]
			for hk in hcds.keys():
				hcds[hk] = float(hcds[hk]) - dt
				if float(hcds[hk]) <= 0.0:
					hcds.erase(hk)
		# Banana Trap lands & arms on solid decks or soft platforms!
		if kind == "banana_trap" and not bool(p.get("armed", false)) and vel.y > 0.0:
			for sr_bt in STAGES.all_solids(stage, battle_t, hazards_on):
				var srbt: Rect2 = sr_bt
				if pos.x >= srbt.position.x and pos.x <= srbt.end.x and pos.y >= srbt.position.y - 12.0 and pos.y <= srbt.position.y + 24.0:
					pos.y = srbt.position.y - 10.0
					vel = Vector2.ZERO
					p["pos"] = pos
					p["vel"] = vel
					p["armed"] = true
					break
		# Colossal Sky-Drop (Moon / Piano / Anvil Final Smash) detonates on impact with stage deck!
		if kind == "moon_drop":
			var main_r_md: Rect2 = stage["solids"][0]
			if pos.y >= main_r_md.position.y - float(p["rad"]) * 0.65:
				audio.play_sfx("warp_boom", 0.0, 0.72)
				shake_mag = maxf(shake_mag, 28.0)
				kill_flash = 0.25
				vfx.append({"kind": "killspark", "pos": pos, "t": 0.0, "dur": 0.56, "col": Color("ffe855"), "rad": 175.0, "seed": randf() * TAU})
				vfx.append({"kind": "ring", "pos": pos, "t": 0.0, "dur": 0.52, "col": Color("ff7a28"), "rad": 210.0})
				vfx.append({"kind": "text", "pos": pos + Vector2(-95.0, -70.0), "t": 0.0, "dur": 1.1, "col": Color("ffe855"), "rad": 22.0, "txt": "COLOSSAL IMPACT!!"})
				var owner_md: RefCounted = null
				for cand in fighters:
					if cand.slot == owner_slot:
						owner_md = cand
						break
				for f_md in fighters:
					if f_md.slot == owner_slot or f_md.state in ["ko", "dodge", "held"] or f_md.invuln > 0.0:
						continue
					if (rule_mode == "boss" and not training_mode and owner_slot >= 0) or (team_mode and f_md.team == p_team and owner_slot >= 0):
						continue
					if f_md.pos.distance_to(pos) <= 245.0:
						var dx_md := signf(f_md.pos.x - pos.x) if absf(f_md.pos.x - pos.x) > 4.0 else 1.0
						f_md.apply_hit(owner_md, float(p["dmg"]), float(p["bkb"]), float(p["kbg"]), 62.0, dx_md, false, true, ctx, true)
				continue
		# Bouncy Plumber Fireball & Ground-Crawling Thunder Jolt bounce/hug stage solids!
		if kind == "fireball" or kind == "tjolt" or kind == "chaos_meteor":
			var main_r_b: Rect2 = stage["solids"][0]
			if pos.x >= main_r_b.position.x and pos.x <= main_r_b.end.x and pos.y >= main_r_b.position.y - float(p["rad"]) * 0.6 and vel.y > 0.0:
				if kind == "fireball":
					pos.y = main_r_b.position.y - float(p["rad"]) * 0.6
					vel.y = -290.0
					p["pos"] = pos
					p["vel"] = vel
					vfx.append({"kind": "smoke", "pos": pos, "t": 0.0, "dur": 0.16, "col": Color("ff8a24"), "rad": 10.0})
				elif kind == "tjolt":
					pos.y = main_r_b.position.y - 8.0
					vel.y = 0.0
					p["pos"] = pos
					p["vel"] = vel
				elif kind == "chaos_meteor":
					# Chaos Meteor Storm crashes & explodes on the stage deck!
					audio.play_sfx("hit_heavy", -2.5, randf_range(0.78, 1.0))
					shake_mag = maxf(shake_mag, 12.0)
					vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.36, "col": Color("ffe855"), "rad": 78.0, "seed": randf() * TAU})
					var owner_cm: RefCounted = null
					for cand in fighters:
						if cand.slot == owner_slot:
							owner_cm = cand
							break
					for f_cm in fighters:
						if f_cm.slot == owner_slot or f_cm.state in ["ko", "dodge", "held"] or f_cm.invuln > 0.0:
							continue
						if (rule_mode == "boss" and not training_mode and owner_slot >= 0) or (team_mode and f_cm.team == p_team and owner_slot >= 0):
							continue
						if f_cm.pos.distance_to(pos) <= 95.0:
							var dx_cm := signf(f_cm.pos.x - pos.x) if absf(f_cm.pos.x - pos.x) > 4.0 else 1.0
							f_cm.apply_hit(owner_cm, float(p["dmg"]), float(p["bkb"]), float(p["kbg"]), 66.0, dx_cm, false, true, ctx)
					continue
		# Projectiles also crack Wooden Crates & the Smash Ball!!
		if owner_slot >= 0 and not items.is_empty():
			for it_p in items:
				var ik_p: String = str(it_p.get("kind", ""))
				if ik_p != "crate" and ik_p != "slopball":
					continue
				if float(it_p.get("life", 0.0)) <= 0.0:
					continue
				var ip_p: Vector2 = it_p["pos"]
				if ip_p.distance_to(pos) <= float(p["rad"]) + 24.0:
					it_p["hp"] = float(it_p.get("hp", 12.0)) - maxf(3.5, float(p["dmg"]))
					it_p["hit_flash"] = 0.14
					it_p["last_attacker"] = owner_slot
					it_p["vel"] = vel.normalized() * 190.0 if vel.length() > 1.0 else Vector2(0.0, -140.0)
					audio.play_sfx("crate_break" if ik_p == "crate" else "parry", -4.0, 1.1)
					vfx.append({"kind": "hit", "pos": ip_p, "t": 0.0, "dur": 0.22, "col": Color("ffe866"), "rad": 26.0, "seed": randf() * TAU})
					if kind != "final_beam" and kind != "helix_wave":
						p["life"] = 0.0
					break
			if float(p["life"]) <= 0.0:
				continue
		# Mage Arc-Fire erupts into a lingering Flame Pillar on touching the stage floor!
		if kind == "arc_fire":
			var main_r_f: Rect2 = stage["solids"][0]
			if pos.x >= main_r_f.position.x and pos.x <= main_r_f.end.x and pos.y >= main_r_f.position.y - 6.0:
				p["kind"] = "flame_pillar"
				p["pos"] = Vector2(pos.x, main_r_f.position.y)
				p["vel"] = Vector2.ZERO
				p["life"] = 0.72
				p["rad"] = 24.0
				p["tick_cd"] = 0.0
				audio.play_sfx("hit_med", -4.5, 0.85)
				vfx.append({"kind": "hit", "pos": Vector2(pos.x, main_r_f.position.y - 18.0), "t": 0.0, "dur": 0.28, "col": Color("ff6224"), "rad": 36.0, "seed": randf() * TAU})
				keep.append(p)
				continue
		if kind == "flame_pillar":
			var tcd: float = float(p.get("tick_cd", 0.0)) - dt
			p["tick_cd"] = tcd
			if tcd <= 0.0:
				p["tick_cd"] = 0.16
				var owner_fp: RefCounted = null
				for cand in fighters:
					if cand.slot == owner_slot:
						owner_fp = cand
						break
				if owner_slot >= 0 and bool(boss.get("alive", false)):
					var bpos_f: Vector2 = boss["pos"]
					if absf(bpos_f.x - pos.x) <= 84.0 and bpos_f.y <= pos.y + 40.0 and bpos_f.y >= pos.y - 125.0:
						boss["hp"] = maxf(0.0, float(boss["hp"]) - 4.5)
						boss["hit_flash"] = 0.12
						if owner_fp != null:
							owner_fp.dmg_dealt += 4.5
				for f in fighters:
					if f.slot == owner_slot or f.state in ["ko", "dodge", "held"] or f.invuln > 0.0:
						continue
					if (rule_mode == "boss" and not training_mode and owner_slot >= 0) or (team_mode and f.team == p_team and owner_slot >= 0):
						continue
					if absf(f.pos.x - pos.x) <= 32.0 and f.pos.y <= pos.y + 12.0 and f.pos.y >= pos.y - 84.0:
						f.apply_hit(owner_fp, 3.8, 75.0, 0.25, 82.0, signf(f.pos.x - pos.x), false, false, ctx)
			keep.append(p)
			continue
		if not br.has_point(pos):
			continue
		var hit_any := false
		var rad: float = float(p["rad"])
		# Player projectiles hit Master Slop Hand in Boss Raid!
		if owner_slot >= 0 and bool(boss.get("alive", false)):
			var bpos: Vector2 = boss["pos"]
			var bhit := false
			if kind == "final_beam":
				var bdir: Vector2 = vel.normalized() if vel.length() > 0.1 else Vector2.RIGHT
				var rel: Vector2 = bpos - pos
				var proj_l: float = rel.dot(bdir)
				var perp_d: float = absf(rel.x * (-bdir.y) + rel.y * bdir.x)
				var hit_list: Array = p.get("hit_ids", [])
				if proj_l > -40.0 and proj_l < 1200.0 and perp_d <= rad + 76.0 and not hit_list.has(-99):
					hit_list.append(-99)
					p["hit_ids"] = hit_list
					bhit = true
			else:
				bhit = bpos.distance_to(pos) <= rad + 76.0
			if bhit:
				var bdmg: float = float(p["dmg"])
				boss["hp"] = maxf(0.0, float(boss["hp"]) - bdmg)
				boss["hit_flash"] = 0.14
				for cand in fighters:
					if cand.slot == owner_slot:
						cand.dmg_dealt += bdmg
						if float(boss["hp"]) <= 0.0:
							cand.kos += 1
						break
				audio.play_sfx("hit_med", -4.0, 1.02)
				vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.25, "col": Color("ffe855"), "rad": 32.0, "seed": randf() * TAU})
				if kind != "final_beam" and kind != "thunder":
					hit_any = true
		if not hit_any:
			for f in fighters:
				if f.slot == owner_slot or f.state in ["ko", "dodge", "held"] or f.invuln > 0.0:
					continue
				if rule_mode == "boss" and not training_mode and owner_slot >= 0:
					continue
				if team_mode and f.team == p_team and owner_slot >= 0:
					continue
				var is_hit := false
				if kind == "final_beam":
					var bdir: Vector2 = vel.normalized() if vel.length() > 0.1 else Vector2.RIGHT
					var rel: Vector2 = f.pos - pos
					var proj_l: float = rel.dot(bdir)
					var perp_d: float = absf(rel.x * (-bdir.y) + rel.y * bdir.x)
					var hit_list: Array = p.get("hit_ids", [])
					if proj_l > -20.0 and proj_l < 1180.0 and perp_d <= rad + 22.0 and not hit_list.has(f.slot):
						hit_list.append(f.slot)
						p["hit_ids"] = hit_list
						is_hit = true
				else:
					is_hit = f.pos.distance_to(pos) <= rad + 20.0 * f.eff_scale()
				if is_hit:
					# Respect brief per-fighter hit cooldown on multi-hit stage objects (tornado/racer/boulder/beachball!)
					if p.has("hit_cds") and (p["hit_cds"] as Dictionary).has(f.slot):
						continue
					# Reflector OR Powershield auto-reflects projectiles at 1.45x speed!
					var ps_ref: bool = (f.state == "shield" and float(f.shield_age) <= 0.095)
					if (f.reflect_t > 0.0 or ps_ref) and not (kind in ["thunder", "final_beam", "tornado", "moon_drop", "sonic_wave", "turret_drone"]):
						p["owner"] = f.slot
						p["team"] = f.team
						p["vel"] = -(p["vel"] as Vector2) * 1.45
						p["dmg"] = float(p["dmg"]) * 1.45
						if ps_ref:
							f.parries_landed += 1
							vfx.append({"kind": "text", "pos": pos + Vector2(-42.0, -30.0), "t": 0.0, "dur": 0.55, "col": Color("ffe866"), "rad": 18.0, "txt": "PARRY!"})
						audio.play_sfx("parry" if ps_ref else "shine", -3.0, 1.25)
						vfx.append({"kind": "ring", "pos": pos, "t": 0.0, "dur": 0.22, "col": Color("72f2ff"), "rad": 30.0})
						break
					var owner_f: RefCounted = null
					for cand in fighters:
						if cand.slot == owner_slot:
							owner_f = cand
							break
					var dx := signf(vel.x) if absf(vel.x) > 1.0 else signf(f.pos.x - pos.x)
					if kind == "thrown_bomb":
						_explode_bobomb(pos, owner_f, ctx)
						hit_any = true
						break
					elif kind == "thrown_mini":
						f.size_mul = 0.62
						f.size_t = 7.5
						audio.play_sfx("shrink", -2.0, 1.08)
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-46.0, -34.0), "t": 0.0, "dur": 0.85, "col": Color("c87aff"), "rad": 18.0, "txt": "SHRUNK!!"})
					elif kind == "thrown_crate":
						audio.play_sfx("crate_break", -1.5, 0.92)
						vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.34, "col": Color("d89a48"), "rad": 50.0, "seed": randf() * TAU})
					elif kind == "frost_beam":
						f.freeze_t = maxf(f.freeze_t, 0.58)
						vfx.append({"kind": "ring", "pos": f.pos, "t": 0.0, "dur": 0.30, "col": Color("7ceeff"), "rad": 38.0})
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-42.0, -34.0), "t": 0.0, "dur": 0.60, "col": Color("7ceeff"), "rad": 16.0, "txt": "CHILLED!"})
					elif kind == "banana_trap":
						audio.play_sfx("bumper", -3.0, 1.38)
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-46.0, -34.0), "t": 0.0, "dur": 0.65, "col": Color("ffe126"), "rad": 16.0, "txt": "SLIPPED!!"})
					f.apply_hit(owner_f, float(p["dmg"]), float(p["bkb"]), float(p["kbg"]), float(p["ang"]), dx, false, kind in ["thunder", "final_beam", "helix_wave", "chaos_meteor", "thrown_crate", "boulder", "racer", "trebuchet", "cannonball", "detonator", "moon_drop"], ctx, kind in ["final_beam", "helix_wave", "moon_drop"])
					if p.has("hit_cds"):
						(p["hit_cds"] as Dictionary)[f.slot] = 0.55
					if kind == "arc_fire":
						p["kind"] = "flame_pillar"
						p["vel"] = Vector2.ZERO
						p["life"] = 0.65
						p["rad"] = 24.0
						p["tick_cd"] = 0.14
						break
					if not (kind in ["final_beam", "helix_wave", "boomerang", "tornado", "racer", "boulder", "snowball", "beachball", "daruma", "koi", "sonic_wave", "turret_drone", "moon_drop"]):
						hit_any = true
						break
		if not hit_any or kind in ["thunder", "final_beam", "helix_wave", "boomerang", "tornado", "racer", "boulder", "snowball", "beachball", "daruma", "koi", "sonic_wave", "turret_drone", "moon_drop"]:
			keep.append(p)
	projs = keep


func _step_vfx(dt: float) -> void:
	var keep: Array = []
	for v in vfx:
		v["t"] = float(v["t"]) + dt
		if float(v["t"]) < float(v["dur"]):
			keep.append(v)
	if keep.size() > 72:
		keep = keep.slice(keep.size() - 72)
	vfx = keep


func _update_camera(dt: float) -> void:
	prev_cam_pos = cam_pos
	prev_cam_zoom = cam_zoom
	var min_p := Vector2(99999.0, 99999.0)
	var max_p := Vector2(-99999.0, -99999.0)
	var alive_n := 0
	for f in fighters:
		if f.state == "ko":
			continue
		min_p.x = minf(min_p.x, f.pos.x)
		min_p.y = minf(min_p.y, f.pos.y)
		max_p.x = maxf(max_p.x, f.pos.x)
		max_p.y = maxf(max_p.y, f.pos.y)
		alive_n += 1
	if bool(boss.get("alive", false)):
		var bp: Vector2 = boss["pos"]
		min_p.x = minf(min_p.x, bp.x - 75.0)
		min_p.y = minf(min_p.y, bp.y - 75.0)
		max_p.x = maxf(max_p.x, bp.x + 75.0)
		max_p.y = maxf(max_p.y, bp.y + 75.0)
		alive_n += 1
	var target_c := Vector2(0.0, 20.0)
	var target_z := 0.78
	var stage_c := STAGES.get_stage(selected_stage)
	var br_c: Rect2 = stage_c["blast"]
	var max_cx := maxf(460.0, br_c.size.x * 0.30)
	if alive_n > 0:
		target_c = (min_p + max_p) * 0.5 + Vector2(0.0, 14.0)
		target_c.x = clampf(target_c.x, -max_cx, max_cx)
		target_c.y = clampf(target_c.y, -280.0, 218.0)
		var span_x := maxf(680.0, (max_p.x - min_p.x) + 420.0)
		var span_y := maxf(410.0, (max_p.y - min_p.y) + 330.0)
		var vp := get_viewport_rect().size
		var zx := vp.x / span_x
		var zy := (vp.y * 0.82) / span_y
		target_z = clampf(minf(zx, zy), 0.44, 1.18)
	if ko_zoom_t > 0.0:
		# Dramatic Last-Stock Nintendo KO Zoom-In!!
		target_c = ko_zoom_pos
		target_z = 1.48
		cam_pos = cam_pos.lerp(target_c, clampf(dt * 14.0, 0.0, 1.0))
		cam_zoom = lerpf(cam_zoom, target_z, clampf(dt * 12.0, 0.0, 1.0))
		return
	cam_pos = cam_pos.lerp(target_c, clampf(dt * 6.5, 0.0, 1.0))
	cam_zoom = lerpf(cam_zoom, target_z, clampf(dt * 5.0, 0.0, 1.0))


func _check_victory() -> void:
	if rule_mode == "boss":
		if not boss.is_empty() and not bool(boss.get("alive", false)):
			winner_text = "RAID VICTORY! MASTER SLOP HAND DEFEATED!"
			winner_slots.clear()
			for f in fighters:
				winner_slots.append(f.slot)
			_trigger_game_end()
			return
		var any_alive := false
		for f in fighters:
			if f.stocks > 0:
				any_alive = true
				break
		if not any_alive:
			winner_text = "MASTER SLOP HAND PREVAILS!"
			winner_slots.clear()
			_trigger_game_end()
		return

	if rule_mode == "time" and not sudden_death:
		if battle_t >= float(time_mins * 60):
			var best_sc := -999999
			var tied: Array = []
			for f in fighters:
				var sc: int = int(f.kos) - int(f.falls)
				if sc > best_sc:
					best_sc = sc
					tied = [f]
				elif sc == best_sc:
					tied.append(f)
			if tied.size() == 1:
				var w = tied[0]
				var tag := "P%d" % (w.slot + 1) if not w.is_cpu else "CPU %d" % (w.slot + 1)
				winner_text = "TIME! %s (%s) WINS (%+d)!" % [tag, str(w.data["name"]).to_upper(), best_sc]
				winner_slots = [w.slot]
				_trigger_game_end()
			else:
				sudden_death = true
				sd_bomb_t = 1.6
				var stage := STAGES.get_stage(selected_stage)
				var spawns: Array = stage["spawns"]
				for i in fighters.size():
					var f = fighters[i]
					if tied.has(f):
						f.stocks = 1
						f.respawn(spawns[i % spawns.size()])
						f.percent = 300.0
						f.respawn_t = 0.0
					else:
						f.stocks = 0
						f.state = "ko"
				audio.play_sfx("sudden_death", -1.5, 1.0)
				vfx.append({"kind": "text", "pos": Vector2(-95.0, -60.0), "t": 0.0, "dur": 1.6, "col": Color("ff4448"), "rad": 24.0, "txt": "SUDDEN DEATH! 300%!"})
		return

	var alive_f: Array = []
	for f in fighters:
		if f.stocks > 0:
			alive_f.append(f)
	if team_mode:
		var teams_alive: Array = []
		for f in alive_f:
			if not teams_alive.has(f.team):
				teams_alive.append(f.team)
		if teams_alive.size() <= 1:
			var wt: int = int(teams_alive[0]) if not teams_alive.is_empty() else 0
			winner_text = "%s TEAM WINS!" % ART.TEAM_NAMES[wt]
			for f in fighters:
				if f.team == wt:
					winner_slots.append(f.slot)
			_trigger_game_end()
	else:
		if alive_f.size() <= 1:
			if alive_f.size() == 1:
				var w = alive_f[0]
				var tag := "P%d" % (w.slot + 1) if not w.is_cpu else "CPU %d" % (w.slot + 1)
				winner_text = "%s (%s) WINS!" % [tag, str(w.data["name"]).to_upper()]
				winner_slots = [w.slot]
			else:
				if not sudden_death:
					# Simultaneous final KO -> SUDDEN DEATH (300% + Bob-Slop Rain)!!
					sudden_death = true
					sd_bomb_t = 1.6
					var stage := STAGES.get_stage(selected_stage)
					var spawns: Array = stage["spawns"]
					for i in fighters.size():
						var f = fighters[i]
						f.stocks = 1
						f.respawn(spawns[i % spawns.size()])
						f.percent = 300.0
						f.respawn_t = 0.0
					audio.play_sfx("sudden_death", -1.5, 1.0)
					vfx.append({"kind": "text", "pos": Vector2(-95.0, -60.0), "t": 0.0, "dur": 1.6, "col": Color("ff4448"), "rad": 24.0, "txt": "SUDDEN DEATH! 300%!"})
					return
				winner_text = "DRAW GAME!"
			_trigger_game_end()


func _trigger_game_end() -> void:
	# 0.65s scaled at 0.35x = punchy ~1.85s real-time Nintendo "GAME!" slow-mo finish!
	game_end_t = 0.65
	Engine.time_scale = 0.35
	_record_match_result()
	audio.play_sfx("game", -1.5)


func _step_results(dt: float) -> void:
	if search_focused:
		return
	if results_lock_t > 0.0:
		results_lock_t = maxf(0.0, results_lock_t - dt)
		# Still consume presses cleanly so held/mashed finish-frame taps don't leak!
		_read_device(-1)
		for sl_l in slots:
			if str(sl_l["kind"]) == "human" and int(sl_l["device"]) >= 0:
				_read_device(int(sl_l["device"]))
		return
	var kb_in := _read_device(-1)
	var r_mx: float = float(kb_in["mx"])
	var r_ok := bool(kb_in["start_p"]) or bool(kb_in["jump_p"]) or bool(kb_in["atk_p"])
	var to_css := bool(kb_in["back_p"])
	for sl in slots:
		if str(sl["kind"]) == "human" and int(sl["device"]) >= 0:
			var gi := _read_device(int(sl["device"]))
			if absf(float(gi["mx"])) > 0.55:
				r_mx = float(gi["mx"])
			if bool(gi["start_p"]) or bool(gi["jump_p"]) or bool(gi["atk_p"]):
				r_ok = true
			if bool(gi["back_p"]) or bool(gi["spc_p"]):
				to_css = true
	var rcd := float(_ui_cd.get(-77, 0.0)) - dt
	if rcd <= 0.0 and absf(r_mx) > 0.55:
		results_sel = (results_sel + (1 if r_mx > 0.0 else 3)) % 4
		audio.play_sfx("ui_move", -5.0)
		rcd = 0.16
	_ui_cd[-77] = maxf(0.0, rcd)
	if to_css:
		go_to_css()
	elif r_ok:
		match results_sel:
			0: start_match(selected_stage)
			1: go_to_stage_select()
			2: go_to_css()
			3: back_to_bioslop()


func _jumbo_feed() -> String:
	var stage := STAGES.get_stage(selected_stage)
	var smode := STAGES.stadium_mode(stage, battle_t, hazards_on)
	if smode != "neutral":
		return "STAGE SHIFT: %s ARENA!" % smode.to_upper()
	if last_ko_msg != "":
		return last_ko_msg
	if fighters.is_empty():
		return "SUPER SLOP BROS CHAMPIONSHIP"
	var leader = fighters[0]
	for f in fighters:
		if f.kos > leader.kos or (f.kos == leader.kos and f.stocks > leader.stocks):
			leader = f
	return "LEADER: %s  (%d KOs)" % [str(leader.data["name"]).to_upper(), leader.kos]


# ========================== WORLD RENDERING ==========================

func _push_text_vfx(p: Vector2, dur: float, col: Color, txt: String) -> void:
	# Smart vertical stagger so rapid item & arena callouts never overlap!
	var pos := p
	for _step in 6:
		var clash := false
		for ex in vfx:
			if str(ex.get("kind", "")) == "text":
				var ep: Vector2 = ex["pos"]
				if absf(ep.x - pos.x) < 125.0 and absf(ep.y - pos.y) < 30.0:
					pos.y -= 30.0
					clash = true
					break
		if not clash:
			break
	vfx.append({"kind": "text", "pos": pos, "t": 0.0, "dur": dur, "col": col, "rad": 20.0, "txt": txt})


func _shadow_y_for(f: RefCounted, stage: Dictionary) -> float:
	if float(f.warp_star_t) > 0.0 and str(f.warp_star_phase) == "aim":
		return (stage["solids"][0] as Rect2).position.y
	var fx: float = (f.pos as Vector2).x
	var fy: float = (f.pos as Vector2).y + 18.0 * f.eff_scale()
	var best_y := INF
	for sr_v in STAGES.all_solids(stage, battle_t, hazards_on):
		var sr: Rect2 = sr_v
		if fx >= sr.position.x and fx <= sr.end.x and sr.position.y >= fy - 12.0:
			best_y = minf(best_y, sr.position.y)
	for pd_v in STAGES.all_platforms(stage, battle_t, hazards_on):
		var pd: Dictionary = pd_v
		var pr: Rect2 = pd["rect"]
		if fx >= pr.position.x and fx <= pr.end.x and pr.position.y >= fy - 12.0:
			best_y = minf(best_y, pr.position.y)
	return best_y


func _draw() -> void:
	var vp := get_viewport_rect().size
	if screen_state == "battle":
		var stage := STAGES.get_stage(selected_stage)
		var smode := STAGES.stadium_mode(stage, battle_t, hazards_on)
		_ensure_stage_static_baked(selected_stage, smode)
		var alpha := _render_alpha
		var r_cam := prev_cam_pos.lerp(cam_pos, alpha)
		var r_zoom := lerpf(prev_cam_zoom, cam_zoom, alpha)
		STAGES.draw_backdrop_art(self, stage, vp, r_cam, r_zoom)
		STAGES.draw_backdrop_live(self, stage, vp, battle_t, _jumbo_feed(), hazards_on)
		var shk := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_mag if shake_mag > 0.2 else Vector2.ZERO
		var cam_off := vp * 0.5 + Vector2(0.0, -34.0) + shk - r_cam * r_zoom
		var cam_xf := Transform2D(0.0, Vector2(r_zoom, r_zoom), 0.0, cam_off)
		draw_set_transform_matrix(cam_xf)
		STAGES.draw_stage_under_boats(self, stage, battle_t, hazards_on)
		if _stage_static_vp != null:
			draw_texture_rect(_stage_static_vp.get_texture(), _stage_bake_bounds, false)
		else:
			STAGES.draw_stage_static(self, stage, smode)
		STAGES.draw_stage_dynamic(self, stage, battle_t, hazards_on)
		for it in items:
			ART.draw_item(self, it, battle_t)
		for a in assists:
			ART.draw_assist(self, a, battle_t)
		if bool(boss.get("alive", false)):
			ART.draw_master_hand(self, boss, battle_t)
		# Pass 1: All fighters 100% vector geometry (with dramatic character-themed entrances during countdown!)
		var in_ent: bool = (countdown_t > 0.0 and not training_mode)
		var ent_p: float = clampf((2.4 - countdown_t) / 1.55, 0.0, 1.0) if in_ent else 1.0
		var f_rpos: Array = []
		f_rpos.resize(fighters.size())
		for fi_d in fighters.size():
			var f = fighters[fi_d]
			var rp: Vector2 = (f.prev_pos as Vector2).lerp(f.pos as Vector2, alpha)
			if in_ent:
				var est := ART.entrance_style_for(f.data)
				ART.draw_entrance_prop(self, f, rp, ent_p, team_mode, false)
				var dp := rp + ART.entrance_draw_offset(est, ent_p)
				f_rpos[fi_d] = dp
				if not (est == "crate" and ent_p < 0.65):
					ART.draw_fighter(self, f, team_mode, false, _shadow_y_for(f, stage), dp, false, cam_xf)
				ART.draw_entrance_prop(self, f, rp, ent_p, team_mode, true)
			else:
				f_rpos[fi_d] = rp
				ART.draw_fighter(self, f, team_mode, training_mode and show_hitboxes, _shadow_y_for(f, stage), rp, false, cam_xf)
		for p in projs:
			ART.draw_projectile(self, p)
		# Training Lab Knockback Trajectory & DI Cone Visualizer!
		if training_mode and last_launch_arc_t > 0.0 and last_launch_v.length() > 100.0:
			var aa := clampf(last_launch_arc_t / 0.8, 0.0, 1.0)
			for di_rot in [-0.30, 0.0, 0.30]:
				var v_sim := last_launch_v.rotated(float(di_rot))
				var p_sim := last_launch_p
				var is_mid := absf(float(di_rot)) < 0.01
				var dcol := Color(1.0, 0.86, 0.28, aa * 0.92) if is_mid else Color(0.45, 0.92, 1.0, aa * 0.45)
				for si in 14:
					var nxt := p_sim + v_sim * 0.045
					v_sim.y = minf(v_sim.y + 1065.0 * 0.045, 900.0)
					draw_line(p_sim, nxt, dcol, 3.0 if is_mid else 1.8)
					if is_mid and si % 2 == 1:
						draw_circle(nxt, 3.6, Color(1.0, 1.0, 1.0, aa * 0.88))
					p_sim = nxt
		# Pass 2: Non-text VFX (rings, hit sparks, smoke, KO beams) before text VFX!
		var text_vfx: Array = []
		for v in vfx:
			if str(v["kind"]) == "text":
				text_vfx.append(v)
			else:
				ART.draw_vfx(self, v)
		# Pass 3: Batched fighter P1..C8 tags + comic text VFX (single font-atlas batch!)
		for fi_t in fighters.size():
			ART.draw_fighter_tag(self, fighters[fi_t], team_mode, f_rpos[fi_t] as Vector2)
		for tv in text_vfx:
			ART.draw_vfx(self, tv)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# Dramatic Smash Arena Twilight Gradient + Sweeping Stage Spotlights!
		for i in 18:
			var k := float(i) / 17.0
			draw_rect(Rect2(0.0, float(i) * (vp.y / 18.0), vp.x, vp.y / 18.0 + 1.5), Color("090c1c").lerp(Color("161d3a"), k), true)
		for bi in 5:
			var bx := vp.x * (0.12 + float(bi) * 0.19)
			var sway := sin(css_t * (0.65 + float(bi) * 0.13) + float(bi) * 1.4) * 170.0
			var bcol := Color("4a7cff") if bi % 2 == 0 else Color("ff5c8a")
			if bi == 2:
				bcol = Color("ffd43b")
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - 16.0, 0.0), Vector2(bx + 16.0, 0.0),
				Vector2(bx + sway + 135.0, vp.y), Vector2(bx + sway - 135.0, vp.y),
			]), Color(bcol.r, bcol.g, bcol.b, 0.045))
		for si in 14:
			var x0 := fmod(float(si * 165) + css_t * 28.0, vp.x + 260.0) - 130.0
			draw_line(Vector2(x0, 0.0), Vector2(x0 - 160.0, vp.y), Color(1, 1, 1, 0.024), 14.0)


# ========================== SMASH BROADCAST UI PRIMITIVES ==========================

func _skew_poly(r: Rect2, skew: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(r.position.x + skew, r.position.y),
		Vector2(r.end.x + skew, r.position.y),
		Vector2(r.end.x - skew, r.end.y),
		Vector2(r.position.x - skew, r.end.y),
	])


static var _QUAD_IDX_3: PackedInt32Array = PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7, 8, 9, 10, 8, 10, 11])
static var _QUAD_IDX_2: PackedInt32Array = PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])


func _draw_skew_box(c: CanvasItem, r: Rect2, bg: Color, border: Color, skew: float = 6.0, bw: float = 2.4, gloss: bool = true) -> void:
	var sh_col := Color(0.0, 0.0, 0.0, 0.36)
	var p0 := Vector2(r.position.x + skew, r.position.y)
	var p1 := Vector2(r.end.x + skew, r.position.y)
	var p2 := Vector2(r.end.x - skew, r.end.y)
	var p3 := Vector2(r.position.x - skew, r.end.y)
	var s_off := Vector2(2.0, 3.0)
	if gloss:
		var gh := minf(r.size.y * 0.42, 16.0)
		var g_skew := skew * (gh / maxf(1.0, r.size.y))
		var g_col := Color(1.0, 1.0, 1.0, 0.11)
		var pts := PackedVector2Array([
			p0 + s_off, p1 + s_off, p2 + s_off, p3 + s_off,
			p0, p1, p2, p3,
			p0, p1, Vector2(r.end.x + skew - g_skew * 2.0, r.position.y + gh), Vector2(r.position.x + skew - g_skew * 2.0, r.position.y + gh),
		])
		var cols := PackedColorArray([
			sh_col, sh_col, sh_col, sh_col,
			bg, bg, bg, bg,
			g_col, g_col, g_col, g_col,
		])
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _QUAD_IDX_3, pts, cols)
	else:
		var pts := PackedVector2Array([
			p0 + s_off, p1 + s_off, p2 + s_off, p3 + s_off,
			p0, p1, p2, p3,
		])
		var cols := PackedColorArray([
			sh_col, sh_col, sh_col, sh_col,
			bg, bg, bg, bg,
		])
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _QUAD_IDX_2, pts, cols)
	c.draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), border, bw)


func _draw_card_box(c: CanvasItem, r: Rect2, bg: Color, border: Color, rad: float = 10.0, bw: float = 2.4) -> void:
	UI.draw_rr(c, Rect2(r.position + Vector2(2.0, 3.0), r.size), Color(0.0, 0.0, 0.0, 0.38), rad)
	UI.draw_rr(c, r.grow(bw * 0.55), border, rad + 1.5)
	UI.draw_rr(c, r, bg, rad)


func _btn(c: CanvasItem, r: Rect2, label: String, bg: Color, border: Color, act: String, val: int = 0, fs: int = 15, txt_col: Color = Color.WHITE, use_title: bool = false, skew: float = 5.0) -> void:
	var hov: bool = r.has_point(_mouse_pos)
	var dr := Rect2(r.position + (Vector2(0.0, -1.5) if hov else Vector2.ZERO), r.size)
	var use_bg := bg.lightened(0.14) if hov else bg
	var use_bd := Color("fff299") if hov else border
	if skew > 0.5:
		_draw_skew_box(c, dr, use_bg, use_bd, skew, 2.6 if hov else 2.0, true)
	else:
		_draw_card_box(c, dr, use_bg, use_bd, 7.0, 2.4 if hov else 1.8)
	var fnt: Font = UI.font_title() if use_title else UI.font()
	var outline_w: int = 5 if txt_col.v > 0.45 else 0
	UI.draw_text(c, fnt, Vector2(dr.position.x + 2.0, dr.get_center().y + float(fs) * 0.36), label, fs, txt_col, outline_w, HORIZONTAL_ALIGNMENT_CENTER, dr.size.x - 4.0)
	_hit_rects.append({"rect": r, "act": act, "val": val})


# ========================== SCREEN-SPACE UI RENDERING ==========================

func _draw_ui() -> void:
	_hit_rects.clear()
	var c := ui_canvas
	var vp := get_viewport_rect().size
	match screen_state:
		"css":
			_draw_css_ui(c, vp)
		"stage":
			_draw_stage_ui(c, vp)
		"battle":
			_draw_battle_hud(c, vp)
		"results":
			_draw_results_ui(c, vp)


func _draw_css_ui(c: CanvasItem, vp: Vector2) -> void:
	var f_title := UI.font_title()
	var f_ui := UI.font()

	# ---- 1. BROADCAST SMASH HEADER BAR ----
	c.draw_rect(Rect2(0.0, 0.0, vp.x, 58.0), Color("0d1226"), true)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(365.0, 0.0), Vector2(335.0, 58.0), Vector2(0.0, 58.0),
	]), Color("a81c2e"))
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(352.0, 0.0), Vector2(325.0, 58.0), Vector2(0.0, 58.0),
	]), Color("cf2438"))
	c.draw_line(Vector2(0.0, 58.0), Vector2(vp.x, 58.0), Color("ffd43b"), 3.2)
	UI.draw_text(c, f_title, Vector2(18.0, 36.0), "SUPER SLOP BROS", 27, Color("ffe24a"), 8)
	UI.draw_text(c, f_ui, Vector2(20.0, 52.0), "ALL %d FIGHTERS ON STAGE  •  8-PLAYER MELEE" % ROSTER.count(), 11, Color("fff0c2"), 4)

	# Sleek Right-Aligned Smash Rule Toolbar
	var rx := vp.x - 14.0
	var ready := _can_start_match()
	_btn(c, Rect2(rx - 112.0, 9.0, 112.0, 40.0), "LAB ▶" if training_mode else "FIGHT! ▶", Color("22b846") if ready else Color("343c52"), Color("a8ff74") if ready else Color("606a82"), "go_stage", 0, 17, Color.WHITE, true, 7.0)
	rx -= 120.0
	_btn(c, Rect2(rx - 74.0, 11.0, 74.0, 36.0), "BIOSLOP", Color("27304d"), Color("7890c4"), "back_bioslop", 0, 11, Color("e6eeff"), true, 5.0)
	rx -= 80.0
	_btn(c, Rect2(rx - 58.0, 11.0, 58.0, 36.0), "LAB:ON" if training_mode else "LAB", Color("1c969c") if training_mode else Color("1f2842"), Color("7ceeff") if training_mode else Color("586c9a"), "training_toggle", 0, 11, Color.WHITE, true, 5.0)
	rx -= 64.0
	_btn(c, Rect2(rx - 72.0, 11.0, 72.0, 36.0), "ALL RND", Color("6b4214"), Color("ffd43b"), "all_rnd", 0, 11, Color("ffe466"), true, 5.0)
	rx -= 78.0
	_btn(c, Rect2(rx - 44.0, 11.0, 44.0, 36.0), "8P", Color("862cb8"), Color("e8a4ff"), "preset_8p", 0, 12, Color.WHITE, true, 5.0)
	rx -= 50.0
	_btn(c, Rect2(rx - 44.0, 11.0, 44.0, 36.0), "4P", Color("264c82"), Color("78b8ff"), "preset_4p", 0, 12, Color.WHITE, true, 5.0)
	rx -= 50.0
	var it_lbl := "ITEMS: HIGH" if item_freq >= 2 else ("ITEMS: MED" if items_enabled else "ITEMS: OFF")
	var it_bg := Color("d44028") if item_freq >= 2 else (Color("c97218") if items_enabled else Color("1f2842"))
	_btn(c, Rect2(rx - 90.0, 11.0, 90.0, 36.0), it_lbl, it_bg, Color("ffe866") if items_enabled else Color("586c9a"), "items_toggle", 0, 11, Color.WHITE, true, 5.0)
	rx -= 96.0
	_btn(c, Rect2(rx - 26.0, 12.0, 26.0, 34.0), "+", Color("263458"), Color("82a0d8"), "stock_inc", 0, 16, Color.WHITE, true, 4.0)
	var val_lbl := "%d:00" % time_mins if rule_mode == "time" else ("%d HP" % stamina_hp if rule_mode == "stamina" else "%d STK" % stock_count)
	_draw_skew_box(c, Rect2(rx - 88.0, 12.0, 60.0, 34.0), Color("151d36"), Color("4a5d8a"), 4.0, 1.8, false)
	UI.draw_text(c, f_title, Vector2(rx - 88.0, 34.0), val_lbl, 13, Color("ffe055"), 4, HORIZONTAL_ALIGNMENT_CENTER, 60.0)
	_btn(c, Rect2(rx - 116.0, 12.0, 26.0, 34.0), "-", Color("263458"), Color("82a0d8"), "stock_dec", 0, 16, Color.WHITE, true, 4.0)
	rx -= 122.0
	var r_lbl := "STOCK"
	var r_col := Color("20528e")
	match rule_mode:
		"time":
			r_lbl = "TIME"
			r_col = Color("1b786a")
		"stamina":
			r_lbl = "STAMINA"
			r_col = Color("965618")
		"boss":
			r_lbl = "BOSS RAID"
			r_col = Color("9c1c3a")
	_btn(c, Rect2(rx - 88.0, 11.0, 88.0, 36.0), r_lbl, r_col, Color("ffd43b"), "rule_toggle", 0, 12, Color.WHITE, true, 5.0)
	rx -= 94.0
	_btn(c, Rect2(rx - 74.0, 11.0, 74.0, 36.0), "TEAMS" if team_mode else "FFA", Color("d44032") if team_mode else Color("2862ba"), Color("ffd43b"), "mode_toggle", 0, 12, Color.WHITE, true, 5.0)

	# ---- 2. CATEGORY SPOTLIGHT FILTER + SEARCH + RANDOM RIBBON ----
	var stage_r := _crowd_stage_rect(vp)
	var match_set := _filtered_match_set()
	var is_filtering: bool = (css_cat != 0 or css_search.strip_edges() != "")
	var cat_short := ["ALL", "CLASSIC", "ADVENT.", "ARCADE", "INDIE", "ANIME", "MOVIES", "GOOBER", "ABSURD"]
	var rib_y := 64.0
	var right_tools_w := 396.0
	var cats_w := stage_r.size.x - right_tools_w
	var tab_w := cats_w / float(cat_short.size())
	for ci in cat_short.size():
		var tr := Rect2(stage_r.position.x + float(ci) * tab_w, rib_y, tab_w - 5.0, 28.0)
		var sel := ci == css_cat
		_btn(c, tr, str(cat_short[ci]), Color("2c64d8") if sel else Color("171f3a"), Color("ffd43b") if sel else Color("42527e"), "cat", ci, 11, Color.WHITE if sel else Color("a8b8dc"), sel, 4.0)

	# Live Search Box + Match Count + ? RANDOM Pedestal Button
	var sx0 := stage_r.position.x + cats_w + 6.0
	var sbox := Rect2(sx0, rib_y, 210.0, 28.0)
	_draw_card_box(c, sbox, Color("0e152c") if search_focused else Color("161f3a"), Color("ffd43b") if search_focused else Color("52689c"), 7.0, 2.0)
	var stxt := (css_search + ("|" if int(css_t * 3.0) % 2 == 0 else "")) if (search_focused or css_search != "") else "[/] Spotlight search..."
	UI.draw_text(c, f_ui, Vector2(sbox.position.x + 9.0, rib_y + 19.0), stxt, 12, Color.WHITE if (search_focused or css_search != "") else Color("7c90be"), 3, HORIZONTAL_ALIGNMENT_LEFT, sbox.size.x - 32.0)
	_hit_rects.append({"rect": sbox, "act": "search_box", "val": 0})
	if css_search != "":
		_btn(c, Rect2(sbox.end.x - 24.0, rib_y + 2.0, 22.0, 24.0), "X", Color("662230"), Color("ff8088"), "search_clear", 0, 11, Color.WHITE, true, 0.0)

	var cnt_r := Rect2(sbox.end.x + 6.0, rib_y, 76.0, 28.0)
	_draw_card_box(c, cnt_r, Color("131b34"), Color("ffd43b") if is_filtering else Color("3c4e7a"), 7.0, 1.6)
	var cnt_s := "%d LIT" % match_set.size() if is_filtering else "%d ROSTER" % ROSTER.count()
	UI.draw_text(c, f_title, Vector2(cnt_r.position.x, rib_y + 19.0), cnt_s, 12, Color("ffe055") if is_filtering else Color("7ceeff"), 4, HORIZONTAL_ALIGNMENT_CENTER, cnt_r.size.x)

	var rnd_r := Rect2(cnt_r.end.x + 6.0, rib_y, stage_r.end.x - (cnt_r.end.x + 6.0), 28.0)
	_btn(c, rnd_r, "? RANDOM", Color("7a4414"), Color("ffd43b"), "pick_random", 0, 12, Color("ffe866"), true, 5.0)

	# ---- 3. PRE-BAKED STATIC 8-TIER CONCERT STAGE (ALL 240 FIGHTERS IN 1 GPU QUAD -> 144 FPS!) ----
	_draw_card_box(c, stage_r, Color("0a0e20"), Color("3c5086"), 12.0, 2.6)
	_ensure_css_crowd_baked(stage_r, vp)
	if _css_crowd_vp != null:
		c.draw_texture_rect(_css_crowd_vp.get_texture(), stage_r, false)

	# Build fast lookup of which players picked which fighter IDs
	var picks_by_fid: Dictionary = {}
	for si in MAX_PLAYERS:
		var sl: Dictionary = slots[si]
		if str(sl["kind"]) != "off":
			var pfid: int = int(sl["fighter_id"])
			if not picks_by_fid.has(pfid):
				picks_by_fid[pfid] = []
			(picks_by_fid[pfid] as Array).append(si)

	# Lightweight dynamic overlay: ONLY picked P1..P8 medallions + the 1 hovered fighter spotlight!
	for pfid_v in picks_by_fid.keys():
		var pfid: int = int(pfid_v)
		if pfid < 0 or pfid >= crowd_agents.size():
			continue
		var ag_p: Dictionary = crowd_agents[pfid]
		var fp_p := _crowd_agent_foot_pos(stage_r, ag_p, vp)
		var m_p: Dictionary = _crowd_tier_metrics(stage_r, int(ag_p["row"]), vp)
		var sc_p: float = float(m_p["s"]) * 1.08
		var plist: Array = picks_by_fid[pfid]
		var p0: int = int(plist[0])
		var p0_col := ART.slot_color(p0, team_mode, int(slots[p0]["team"]))
		c.draw_arc(fp_p + Vector2(0.0, 1.0), 17.5 * sc_p, 0.0, TAU, 16, p0_col, 2.8)
		for pi_k in plist.size():
			var p_slot: int = int(plist[pi_k])
			var pcol_t := ART.slot_color(p_slot, team_mode, int(slots[p_slot]["team"]))
			var tok_y: float = maxf(stage_r.position.y + 15.0, fp_p.y - 44.0 * sc_p - 6.0)
			var tok_c := Vector2(fp_p.x + (float(pi_k) - float(plist.size() - 1) * 0.5) * 20.0, tok_y)
			c.draw_circle(tok_c, 11.5, UI.INK)
			c.draw_circle(tok_c, 9.5, pcol_t)
			c.draw_arc(tok_c, 9.5, 0.0, TAU, 14, Color.WHITE, 1.6)
			UI.draw_text(c, f_title, tok_c + Vector2(-11.0, 4.0), "P%d" % (p_slot + 1), 10, Color("101320"), 0, HORIZONTAL_ALIGNMENT_CENTER, 22.0)

	# Ready-to-Fight broadcast banner across open stage ceiling sky!
	if ready:
		var rdy_txt := "★ READY TO FIGHT! — PRESS START / ENTER  •  RIGHT-CLICK TO CYCLE COSTUME" if not training_mode else "★ TRAINING LAB READY — PRESS START / ENTER TO TEST ANY FIGHTER"
		var rw := clampf(f_title.get_string_size(rdy_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 34.0, 320.0, stage_r.size.x - 40.0)
		var rr := Rect2(stage_r.get_center().x - rw * 0.5, stage_r.position.y + 6.0, rw, 22.0)
		_draw_skew_box(c, rr, Color(0.08, 0.22, 0.14, 0.90) if not training_mode else Color(0.07, 0.19, 0.28, 0.90), Color("88ff74") if not training_mode else Color("68e8ff"), 5.0, 1.8, false)
		UI.draw_text(c, f_title, Vector2(rr.position.x, rr.position.y + 15.5), rdy_txt, 11, Color("e6ffcf") if not training_mode else Color("c4f6ff"), 3, HORIZONTAL_ALIGNMENT_CENTER, rw)

	# Spotlight + pop-out highlight ONLY for the 1 hovered fighter (or active controller cursor when not mouse-hovering)!
	if css_hover_fid >= 0 and css_hover_fid < ROSTER.count():
		var ag_h: Dictionary = crowd_agents[css_hover_fid]
		var fp_h := _crowd_agent_foot_pos(stage_r, ag_h, vp)
		var m_h: Dictionary = _crowd_tier_metrics(stage_r, int(ag_h["row"]), vp)
		var sc_h: float = float(m_h["s"]) * 1.28
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(fp_h.x - 10.0, stage_r.position.y + 4.0),
			Vector2(fp_h.x + 10.0, stage_r.position.y + 4.0),
			Vector2(fp_h.x + 34.0, fp_h.y + 5.0),
			Vector2(fp_h.x - 34.0, fp_h.y + 5.0),
		]), Color(1.0, 0.88, 0.36, 0.24))
		var hf := ROSTER.by_id(css_hover_fid)
		ART.draw_crowd_fighter(c, hf, fp_h, sc_h, 0.0, float(ag_h["facing"]), "idle", int(slots[active_edit_slot]["alt"]), 1.0, true)
		var h_txt := "#%03d  %s  •  Click for P%d" % [css_hover_fid + 1, str(hf["name"]).to_upper(), active_edit_slot + 1]
		var nw := clampf(f_title.get_string_size(h_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 26.0, 180.0, 360.0)
		var nx := clampf(fp_h.x - nw * 0.5, stage_r.position.x + 8.0, stage_r.end.x - nw - 8.0)
		var h_row: int = css_hover_fid / CROWD_COLS
		var ny := (fp_h.y + 12.0) if h_row == 0 else maxf(stage_r.position.y + 32.0, fp_h.y - 54.0 * sc_h - 32.0)
		var nr := Rect2(nx, ny, nw, 26.0)
		_draw_skew_box(c, nr, Color("10162c", 0.96), Color("ffd43b"), 5.0, 2.4, true)
		UI.draw_text(c, f_title, Vector2(nr.position.x, nr.position.y + 18.0), h_txt, 13, Color("ffe866"), 4, HORIZONTAL_ALIGNMENT_CENTER, nr.size.x)
	else:
		# Crisp Controller/Keyboard Cursor Spotlight Ring on the 8-tier stage!
		var cur_fid: int = posmod(int(slots[active_edit_slot].get("cursor", int(slots[active_edit_slot]["fighter_id"]))), ROSTER.count())
		if cur_fid >= 0 and cur_fid < crowd_agents.size():
			var ag_c: Dictionary = crowd_agents[cur_fid]
			var fp_c := _crowd_agent_foot_pos(stage_r, ag_c, vp)
			var m_c: Dictionary = _crowd_tier_metrics(stage_r, int(ag_c["row"]), vp)
			var sc_c: float = float(m_c["s"]) * 1.15
			var c_col := ART.slot_color(active_edit_slot, team_mode, int(slots[active_edit_slot]["team"]))
			c.draw_arc(fp_c + Vector2(0.0, -14.0 * sc_c), 24.0 * sc_c, 0.0, TAU, 20, Color("ffe855"), 2.8)
			c.draw_arc(fp_c + Vector2(0.0, -14.0 * sc_c), 27.5 * sc_c, 0.0, TAU, 20, c_col, 2.0)

	# ---- 4. RIGHT-SIDE LIVE ANIMATED FIGHTER SHOWCASE PEDESTAL ----
	var sp_x := vp.x - 306.0
	var sp_r := Rect2(sp_x, 64.0, 292.0, vp.y - 250.0)
	_draw_card_box(c, sp_r, Color("111830"), Color("4d649c"), 12.0, 2.4)

	var preview_fid: int = int(slots[active_edit_slot]["fighter_id"])
	var preview_alt: int = int(slots[active_edit_slot]["alt"])
	if css_hover_fid >= 0 and css_hover_fid < ROSTER.count():
		preview_fid = css_hover_fid
		preview_alt = int(slots[active_edit_slot]["alt"])
	var pf := ROSTER.by_id(preview_fid)
	var pcol := ART.slot_color(active_edit_slot, team_mode, int(slots[active_edit_slot]["team"]))
	var fc1: Color = pf["col1"]

	# Top Slot Ribbon + Fighter Career Record Chip (when played!)
	UI.draw_rr(c, Rect2(sp_r.position.x, sp_r.position.y, sp_r.size.x, 30.0), pcol, 10.0)
	c.draw_rect(Rect2(sp_r.position.x, sp_r.position.y + 16.0, sp_r.size.x, 14.0), pcol, true)
	var frec_s := fighter_record(str(pf["name"]))
	var rec_s := " • %dW/%dK" % [int(frec_s.get("w", 0)), int(frec_s.get("ko", 0))] if int(frec_s.get("p", 0)) > 0 else " • ALT %d" % (preview_alt + 1)
	UI.draw_text(c, f_title, Vector2(sp_r.position.x + 10.0, sp_r.position.y + 21.0), "P%d SHOWCASE • #%03d%s" % [active_edit_slot + 1, preview_fid + 1, rec_s], 12, Color("101320"), 0, HORIZONTAL_ALIGNMENT_LEFT, sp_r.size.x - 20.0)

	# Animated Large Fighter Studio Stage (scales gracefully from 720p to 1440p!)
	var studio_h := clampf(sp_r.size.y * (0.24 if vp.y < 780.0 else 0.285), 108.0, 238.0)
	var studio_r := Rect2(sp_r.position.x + 10.0, sp_r.position.y + 36.0, sp_r.size.x - 20.0, studio_h)
	UI.draw_rr(c, studio_r, Color("080c1a"), 10.0)
	var ped_c := Vector2(studio_r.get_center().x, studio_r.end.y - 24.0)
	c.draw_circle(ped_c + Vector2(0.0, -studio_h * 0.32), studio_h * 0.42, Color(fc1.r, fc1.g, fc1.b, 0.16))
	c.draw_circle(ped_c + Vector2(0.0, -studio_h * 0.32), studio_h * 0.26, Color(fc1.r, fc1.g, fc1.b, 0.24))
	# Glowing spinning pedestal ring under fighter's feet!
	c.draw_colored_polygon(ART._ellipse_pts(ped_c, 70.0, 15.0, 20), Color("1a2444"))
	c.draw_polyline(ART._ellipse_pts(ped_c, 70.0, 15.0, 20, true), pcol, 2.8)
	c.draw_polyline(ART._ellipse_pts(ped_c, 50.0, 10.5, 18, true), Color("ffd43b", 0.72), 1.8)
	# LARGE LIVE ANIMATED FIGHTER!!
	var show_s: float = clampf(studio_h / 76.0, 1.72, 2.65)
	ART.draw_showcase_fighter(c, pf, ped_c, show_s, css_t, preview_alt, "cheer" if css_hover_fid >= 0 else "idle")

	# Fighter Name, Archetype Pill, Unique Passive Quirk Badge & Tagline!
	var info_y := studio_r.end.y + 23.0
	UI.draw_text(c, f_title, Vector2(sp_r.position.x + 10.0, info_y), str(pf["name"]).to_upper(), 21, Color("ffe24a"), 6, HORIZONTAL_ALIGNMENT_CENTER, sp_r.size.x - 20.0)
	var arch_r := Rect2(sp_r.position.x + 36.0, info_y + 7.0, sp_r.size.x - 72.0, 20.0)
	UI.draw_rr(c, arch_r, Color("1d2b52"), 10.0)
	UI.draw_text(c, f_title, Vector2(arch_r.position.x, arch_r.position.y + 14.0), str(pf["arch_label"]).to_upper(), 10, Color("7ceeff"), 3, HORIZONTAL_ALIGNMENT_CENTER, arch_r.size.x)
	var qk_r := Rect2(sp_r.position.x + 12.0, arch_r.end.y + 5.0, sp_r.size.x - 24.0, 24.0)
	_draw_card_box(c, qk_r, Color("26183c"), Color("d482ff"), 7.0, 1.5)
	var qk_txt := "⚡ %s — %s" % [str(pf.get("quirk_label", "PASSIVE")), str(pf.get("quirk_desc", ""))]
	UI.draw_text(c, f_ui, Vector2(qk_r.position.x + 6.0, qk_r.position.y + 16.0), qk_txt, 10, Color("ffe87a"), 2, HORIZONTAL_ALIGNMENT_CENTER, qk_r.size.x - 12.0)
	UI.draw_text(c, f_ui, Vector2(sp_r.position.x + 12.0, qk_r.end.y + 16.0), "\"%s\"" % str(pf["tagline"]), 11, Color("dce6ff"), 3, HORIZONTAL_ALIGNMENT_CENTER, sp_r.size.x - 24.0)

	# Slanted Glossy Stat Bars
	var stat_y := qk_r.end.y + 25.0
	var stats := [
		["WEIGHT", clampf((float(pf["weight"]) - 58.0) / 100.0, 0.12, 1.0), Color("ff923c")],
		["SPEED", clampf((float(pf["run"]) - 270.0) / 335.0, 0.12, 1.0), Color("4ce8ff")],
		["AIR", clampf((float(pf["air"]) - 200.0) / 225.0 + float(int(pf["jumps"]) - 2) * 0.12, 0.12, 1.0), Color("6eff72")],
		["POWER", clampf((float(pf["dmg"]) * float(pf["kb"]) - 0.78) / 1.15, 0.12, 1.0), Color("ff4c6a")],
	]
	for st in stats:
		UI.draw_text(c, f_title, Vector2(sp_r.position.x + 14.0, stat_y + 11.0), str(st[0]), 10, Color("b4c6e8"), 3, HORIZONTAL_ALIGNMENT_LEFT, 64.0)
		var bar_r := Rect2(sp_r.position.x + 80.0, stat_y + 1.0, sp_r.size.x - 96.0, 12.5)
		_draw_skew_box(c, bar_r, Color("090d1c"), Color("2c3c64"), 4.0, 1.4, false)
		var fill_w := maxf(8.0, bar_r.size.x * float(st[1]))
		c.draw_colored_polygon(_skew_poly(Rect2(bar_r.position, Vector2(fill_w, bar_r.size.y)), 4.0), st[2])
		stat_y += 18.5

	# 2x2 Special Moveset Badges
	var mv_y := stat_y + 11.0
	UI.draw_text(c, f_title, Vector2(sp_r.position.x + 14.0, mv_y), "UNIQUE SPECIAL MOVESET", 11, Color("ffd43b"), 4, HORIZONTAL_ALIGNMENT_LEFT, 240.0)
	mv_y += 7.0
	var mvs: Array = pf["moves"]
	var m_tags := [["N-B", Color("5098ff")], ["S-B", Color("ff6b4a")], ["U-B", Color("48d878")], ["D-B", Color("c868ff")]]
	var mw := (sp_r.size.x - 30.0) * 0.5
	for mi in mini(4, mvs.size()):
		var mc := mi % 2
		var mr := mi / 2
		var box := Rect2(sp_r.position.x + 12.0 + float(mc) * (mw + 6.0), mv_y + float(mr) * 34.0, mw, 29.0)
		UI.draw_rr(c, box, Color("172240"), 7.0)
		var tag_w := 27.0
		UI.draw_rr(c, Rect2(box.position.x + 3.0, box.position.y + 4.0, tag_w, 21.0), m_tags[mi][1], 5.0)
		UI.draw_text(c, f_title, Vector2(box.position.x + 3.0, box.position.y + 18.5), str(m_tags[mi][0]), 9, Color("101320"), 0, HORIZONTAL_ALIGNMENT_CENTER, tag_w)
		var mv_str: String = str(mvs[mi])
		var mv_fs: int = 9 if mv_str.length() > 13 else 10
		UI.draw_text(c, f_ui, Vector2(box.position.x + tag_w + 5.0, box.position.y + 18.5), mv_str, mv_fs, Color.WHITE, 2, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - tag_w - 7.0)

	# Gleaming ★ FINAL SMASH Banner right below the 2x2 Special Moves!
	var fs_y := mv_y + 70.0
	var ctl_h := 66.0
	var ctl_r := Rect2(sp_r.position.x + 10.0, sp_r.end.y - ctl_h - 8.0, sp_r.size.x - 20.0, ctl_h)
	if fs_y + 26.0 < ctl_r.position.y:
		var fs_r := Rect2(sp_r.position.x + 12.0, fs_y, sp_r.size.x - 24.0, 24.0)
		_draw_skew_box(c, fs_r, Color("2e1d08"), Color("ffd43b"), 5.0, 1.8, false)
		var fn_str: String = str(pf.get("final_name", "SUPER SLOP SMASH!"))
		UI.draw_text(c, f_title, Vector2(fs_r.position.x + 6.0, fs_r.position.y + 16.5), "★ FINAL: " + fn_str, 11, Color("ffe866"), 4, HORIZONTAL_ALIGNMENT_CENTER, fs_r.size.x - 12.0)

	# Costume Palette Swatch Strip (if extra vertical room!)
	var sw_y := fs_y + 30.0
	if sw_y + 38.0 < ctl_r.position.y:
		UI.draw_text(c, f_title, Vector2(sp_r.position.x + 14.0, sw_y + 5.0), "COSTUME PALETTES (CLICK TO CYCLE)", 10, Color("b4c6e8"), 3, HORIZONTAL_ALIGNMENT_LEFT, sp_r.size.x - 28.0)
		var sw_w := (sp_r.size.x - 42.0) * 0.25
		for ai_p in 4:
			var ap := ART.alt_palette(pf["col1"], pf["col2"], ai_p)
			var sr_p := Rect2(sp_r.position.x + 12.0 + float(ai_p) * (sw_w + 6.0), sw_y + 11.0, sw_w, 23.0)
			var is_cur_alt := (ai_p == preview_alt)
			_draw_card_box(c, sr_p, ap[0], Color("ffe45c") if is_cur_alt else Color("3a4d7c"), 6.0, 2.4 if is_cur_alt else 1.4)
			UI.draw_rr(c, Rect2(sr_p.end.x - 16.0, sr_p.position.y + 3.0, 13.0, sr_p.size.y - 6.0), ap[1], 4.0)
			UI.draw_text(c, f_title, Vector2(sr_p.position.x + 6.0, sr_p.position.y + 16.0), "C%d" % (ai_p + 1), 11, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_LEFT, 28.0)
			_hit_rects.append({"rect": sr_p, "act": "slot_alt_set", "val": ai_p})

	# Styled Controls Box pinned neatly to the bottom of the right card (adapts to PS / Xbox / Switch!)
	var pg_css := _pad_glyphs(-1)
	if ctl_r.position.y > mv_y + 68.0:
		UI.draw_rr(c, ctl_r, Color("0b1022"), 9.0)
		UI.draw_text(c, f_title, Vector2(ctl_r.position.x + 10.0, ctl_r.position.y + 17.0), "PAD (%s): %s Jump • %s Atk • %s Spc • %s Grab" % [str(pg_css["tag"]), str(pg_css["jump"]), str(pg_css["atk"]), str(pg_css["spc"]), str(pg_css["grb"])], 10, Color("7ceeff"), 3, HORIZONTAL_ALIGNMENT_LEFT, ctl_r.size.x - 20.0)
		UI.draw_text(c, f_ui, Vector2(ctl_r.position.x + 10.0, ctl_r.position.y + 35.0), "%s/%s: Shield/Parry/Wavedash • Shift+?RND: All" % [str(pg_css["lb"]), str(pg_css["rb"])], 10, Color("c8d8f8"), 2, HORIZONTAL_ALIGNMENT_LEFT, ctl_r.size.x - 20.0)
		UI.draw_text(c, f_ui, Vector2(ctl_r.position.x + 10.0, ctl_r.position.y + 53.0), "KB: WASD • Space • F Atk • G Spc • H Grab • Shift", 10, Color("ffe28a"), 2, HORIZONTAL_ALIGNMENT_LEFT, ctl_r.size.x - 20.0)

	# ---- 5. BOTTOM 8-PLAYER SMASH ROSTER STRIP ----
	_ensure_portraits_baked(false)
	var sy := vp.y - 176.0
	var sh := 164.0
	var sw := (vp.x - 28.0) / float(MAX_PLAYERS)
	for i in MAX_PLAYERS:
		var sl: Dictionary = slots[i]
		var r := Rect2(14.0 + float(i) * sw, sy, sw - 8.0, sh)
		var kind := str(sl["kind"])
		var scol := ART.slot_color(i, team_mode, int(sl["team"]))
		var editing := i == active_edit_slot
		var card_bg := Color("141d38") if kind != "off" else Color("0c1020")
		var card_bd := Color("ffe45c") if editing else (scol if kind != "off" else Color("2b3654"))
		_draw_card_box(c, r, card_bg, card_bd, 10.0, 3.4 if editing else 2.0)
		if editing:
			c.draw_rect(Rect2(r.position.x + 3.0, r.position.y + 3.0, r.size.x - 6.0, 4.0), Color("ffe45c"), true)
		_hit_rects.append({"rect": r, "act": "slot_select", "val": i})

		# Colored Top Player Ribbon
		var hdr_r := Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, 26.0)
		var klbl := "P%d HUMAN" % (i + 1) if kind == "human" else ("P%d CPU" % (i + 1) if kind == "cpu" else "P%d + JOIN" % (i + 1))
		if kind == "human" and int(sl["device"]) >= 0:
			klbl = "P%d PAD %d" % [i + 1, int(sl["device"]) + 1]
		_btn(c, hdr_r, klbl, scol if kind != "off" else Color("222b44"), scol.lightened(0.2) if kind != "off" else Color("4a5c84"), "slot_kind", i, 12, Color("101320") if kind != "off" else Color("a2b2d8"), true, 0.0)

		if kind == "off":
			UI.draw_text(c, f_ui, Vector2(r.position.x + 4.0, r.get_center().y + 4.0), "Click or press", 12, Color("68789e"), 2, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
			UI.draw_text(c, f_title, Vector2(r.position.x + 4.0, r.get_center().y + 22.0), "PAD %s TO JOIN" % str(pg_css["ok"]), 12, Color("8698c4"), 3, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
		else:
			var fdata := ROSTER.by_id(int(sl["fighter_id"]))
			var p_center := Vector2(r.get_center().x, r.position.y + 68.0)
			var f_c1: Color = fdata["col1"]
			c.draw_circle(p_center, 31.0, Color(f_c1.r, f_c1.g, f_c1.b, 0.20))
			c.draw_arc(p_center, 31.0, 0.0, TAU, 18, Color(scol.r, scol.g, scol.b, 0.55), 2.0)
			_draw_cached_portrait(c, i, p_center, 27.0)
			UI.draw_text(c, f_title, Vector2(r.position.x + 4.0, r.position.y + 118.0), str(fdata["name"]), 13, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)

			# Responsive bottom micro-buttons (zero overlap even at 1280x720 with Teams + CPU!)
			var by := r.end.y - 29.0
			var row_btns: Array = []
			if team_mode:
				var tc: Color = ART.TEAM_COLORS[int(sl["team"])]
				row_btns.append([str(ART.TEAM_NAMES[int(sl["team"])]), tc, Color.WHITE, "slot_team", Color("101320")])
			if kind == "cpu":
				row_btns.append(["Lv%d" % int(sl["cpu_lvl"]), Color("243256"), Color("7ceeff"), "slot_lvl", Color("7ceeff")])
			row_btns.append(["C%d" % (int(sl["alt"]) + 1), Color("243254"), Color("9ec5ff"), "slot_alt", Color("e6f0ff")])
			row_btns.append(["RND", Color("5c3a14"), Color("ffd43b"), "slot_rnd", Color("ffe866")])
			var gap_b := 3.0
			var usable_w := r.size.x - 10.0
			var bw_u := (usable_w - gap_b * float(row_btns.size() - 1)) / float(row_btns.size())
			var fs_b := 9 if bw_u < 37.0 else 10
			for bi_c in row_btns.size():
				var rb: Array = row_btns[bi_c]
				var bx_c := r.position.x + 5.0 + float(bi_c) * (bw_u + gap_b)
				_btn(c, Rect2(bx_c, by, bw_u, 23.0), str(rb[0]), rb[1], rb[2], str(rb[3]), i, fs_b, rb[4], true, 0.0)


func _draw_stage_ui(c: CanvasItem, vp: Vector2) -> void:
	var f_title := UI.font_title()
	var f_ui := UI.font()

	c.draw_rect(Rect2(0.0, 0.0, vp.x, 66.0), Color("0d1226"), true)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(440.0, 0.0), Vector2(406.0, 66.0), Vector2(0.0, 66.0),
	]), Color("c42236"))
	c.draw_line(Vector2(0.0, 66.0), Vector2(vp.x, 66.0), Color("ffd43b"), 3.2)
	UI.draw_text(c, f_title, Vector2(22.0, 44.0), "SELECT BATTLE STAGE", 29, Color("ffe24a"), 8)

	var is_tourney := (rule_mode == "stock" and stock_count == 4 and not items_enabled and not hazards_on)
	var st_rx := vp.x - 16.0
	_btn(c, Rect2(st_rx - 140.0, 13.0, 140.0, 40.0), "◀ FIGHTERS", Color("283454"), Color("829ed4"), "back_css", 0, 13, Color.WHITE, true, 6.0)
	st_rx -= 150.0
	_btn(c, Rect2(st_rx - 154.0, 13.0, 154.0, 40.0), "? RANDOM STAGE", Color("7a2cb8"), Color("ffd43b"), "stage_random", 0, 13, Color.WHITE, true, 6.0)
	st_rx -= 164.0
	_btn(c, Rect2(st_rx - 148.0, 13.0, 148.0, 40.0), "HAZARDS: ON" if hazards_on else "HAZARDS: OFF", Color("228448") if hazards_on else Color("5c2c38"), Color("9bff6a") if hazards_on else Color("ff9292"), "hazards_toggle", 0, 12, Color.WHITE, true, 6.0)
	st_rx -= 158.0
	_btn(c, Rect2(st_rx - 168.0, 13.0, 168.0, 40.0), "MELEE TOURNEY!" if is_tourney else "MELEE 4-STK RULES", Color("c99214") if is_tourney else Color("243052"), Color("ffe866") if is_tourney else Color("7894c8"), "tourney_preset", 0, 12, Color("101320") if is_tourney else Color("e8f0ff"), true, 6.0)

	var legal_ids := ["battlefield", "fd", "fountain", "stadium", "goober"]
	var cols := 4
	var rows := 2
	var pad := 22.0
	var cw := (vp.x - pad * 2.0) / float(cols)
	var ch := (vp.y - 168.0) / float(rows)
	for i in STAGES.count():
		var st := STAGES.get_stage(i)
		var is_legal: bool = legal_ids.has(str(st["id"]))
		var r := Rect2(pad + float(i % cols) * cw + 8.0, 80.0 + float(i / cols) * ch + 8.0, cw - 16.0, ch - 16.0)
		var hov: bool = r.has_point(_mouse_pos)
		var sel := (i == stage_cursor) or hov
		var dr := Rect2(r.position + (Vector2(0.0, -3.0) if hov else Vector2.ZERO), r.size)
		var bd := Color("ffe45c") if sel else (Color("e8b838") if (is_legal and is_tourney) else Color("4a6296"))
		_draw_card_box(c, dr, Color("111932"), bd, 12.0, 3.8 if sel else 2.4)

		var thumb := Rect2(dr.position.x + 10.0, dr.position.y + 10.0, dr.size.x - 20.0, dr.size.y - 64.0)
		STAGES.draw_thumbnail(c, st, thumb)
		c.draw_rect(thumb, Color("0c1020"), false, 2.4)

		var tag_r := Rect2(thumb.position.x + 8.0, thumb.position.y + 8.0, 114.0, 22.0)
		UI.draw_rr(c, tag_r, Color(0.06, 0.09, 0.18, 0.88), 6.0)
		UI.draw_text(c, f_title, Vector2(tag_r.position.x + 2.0, tag_r.position.y + 15.5), str(st["tag"]), 11, st["accent"], 3, HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x - 4.0)

		if is_legal:
			var leg_r := Rect2(thumb.end.x - 70.0, thumb.position.y + 8.0, 62.0, 22.0)
			UI.draw_rr(c, leg_r, Color("ffd43b") if is_tourney else Color(0.16, 0.13, 0.04, 0.92), 6.0)
			UI.draw_text(c, f_title, Vector2(leg_r.position.x, leg_r.position.y + 15.5), "LEGAL", 11, Color("101320") if is_tourney else Color("ffd43b"), 0 if is_tourney else 3, HORIZONTAL_ALIGNMENT_CENTER, leg_r.size.x)

		# Dynamic Event / Hazard status ribbon along bottom-right of thumbnail!
		var ev_lbl := "⚡ EVENTS ON" if hazards_on else "✦ PURE STAGE"
		var ev_w := 98.0
		var ev_r := Rect2(thumb.end.x - ev_w - 8.0, thumb.end.y - 26.0, ev_w, 20.0)
		UI.draw_rr(c, ev_r, Color(0.12, 0.08, 0.03, 0.88) if hazards_on else Color(0.05, 0.14, 0.11, 0.88), 5.0)
		UI.draw_text(c, f_title, Vector2(ev_r.position.x, ev_r.position.y + 14.0), ev_lbl, 10, Color("ffe066") if hazards_on else Color("7effb2"), 3, HORIZONTAL_ALIGNMENT_CENTER, ev_w)

		UI.draw_text(c, f_title, Vector2(dr.position.x + 12.0, dr.end.y - 29.0), str(st["name"]).to_upper(), 17 if dr.size.x >= 320.0 else 14, Color("ffe24a") if sel else Color.WHITE, 6, HORIZONTAL_ALIGNMENT_LEFT, dr.size.x - 24.0)
		UI.draw_text(c, f_ui, Vector2(dr.position.x + 12.0, dr.end.y - 10.0), str(st["subtitle"]), 11, Color("c4d6f4"), 3, HORIZONTAL_ALIGNMENT_LEFT, dr.size.x - 24.0)
		_hit_rects.append({"rect": r, "act": "stage_pick", "val": i})

	# Interactive Stage Music Jukebox Picker Bar (Live Preview across all 10 battle tracks!)
	var jw := minf(680.0, vp.x - 64.0)
	var jx := (vp.x - jw) * 0.5
	var jy := vp.y - 76.0
	_draw_skew_box(c, Rect2(jx, jy, jw, 32.0), Color("111b38"), Color("7ceeff") if stage_music_idx > 0 else Color("ffd43b"), 7.0, 2.2, true)
	_btn(c, Rect2(jx + 6.0, jy + 3.0, 38.0, 26.0), "◀", Color("223462"), Color("82c4ff"), "stage_music_prev", 0, 14, Color.WHITE, true, 0.0)
	_btn(c, Rect2(jx + jw - 44.0, jy + 3.0, 38.0, 26.0), "▶", Color("223462"), Color("82c4ff"), "stage_music_next", 0, 14, Color.WHITE, true, 0.0)
	var j_lbl := "♪ JUKEBOX:  " + stage_music_label()
	UI.draw_text(c, f_title, Vector2(jx + 48.0, jy + 22.0), j_lbl, 13, Color("7ceeff") if stage_music_idx > 0 else Color("ffe866"), 4, HORIZONTAL_ALIGNMENT_CENTER, jw - 96.0)
	_hit_rects.append({"rect": Rect2(jx + 46.0, jy, jw - 92.0, 32.0), "act": "stage_music_next", "val": 0})

	# Sleek Bottom Controller Hint Strip!
	var hint_r := Rect2(24.0, vp.y - 38.0, vp.x - 48.0, 28.0)
	UI.draw_rr(c, hint_r, Color(0.07, 0.10, 0.21, 0.90), 8.0)
	UI.draw_text(c, f_ui, Vector2(hint_r.position.x, hint_r.position.y + 19.0), "PAD / KB:  [X / Enter] Start Battle   •   [R1 / M / Tab] Jukebox Music   •   [△ / H] Hazards   •   [□ / R] Random   •   [L1 / T] Tourney   •   [○ / Esc] Fighters", 11, Color("cfe0ff"), 3, HORIZONTAL_ALIGNMENT_CENTER, hint_r.size.x)


func _draw_battle_hud(c: CanvasItem, vp: Vector2) -> void:
	var f_title := UI.font_title()
	var f_ui := UI.font()

	# Crimson Kill-Spark Edge Flash!!
	if kill_flash > 0.0:
		var ka := clampf(kill_flash / 0.24, 0.0, 1.0)
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.95, 0.08, 0.14, ka * 0.28), true)
		c.draw_rect(Rect2(6.0, 6.0, vp.x - 12.0, vp.y - 12.0), Color(1.0, 0.25, 0.25, ka * 0.85), false, 12.0)

	# DRAMATIC NINTENDO FINAL SMASH CUT-IN SPLASH BANNER!!
	if not final_cutin.is_empty():
		var ft: float = float(final_cutin["t"])
		var fdur: float = maxf(0.01, float(final_cutin["dur"]))
		var fprog := 1.0 - clampf(ft / fdur, 0.0, 1.0)
		var fcol: Color = final_cutin["col"]
		var fdata: Dictionary = final_cutin["fighter"]
		var falt: int = int(final_cutin["alt"])
		var ftitle: String = str(final_cutin["title"])
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.09, 0.72), true)
		# Diagonal dramatic Smash Ultimate energy ribbon!
		var cy_c := vp.y * 0.45
		var bh_c := 156.0
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, cy_c - bh_c * 0.5 - 26.0), Vector2(vp.x, cy_c - bh_c * 0.5 + 26.0),
			Vector2(vp.x, cy_c + bh_c * 0.5 + 26.0), Vector2(0.0, cy_c + bh_c * 0.5 - 26.0),
		]), Color(fcol.r * 0.35, fcol.g * 0.35, fcol.b * 0.35, 0.94))
		c.draw_line(Vector2(0.0, cy_c - bh_c * 0.5 - 26.0), Vector2(vp.x, cy_c - bh_c * 0.5 + 26.0), Color("ffe855"), 6.0)
		c.draw_line(Vector2(0.0, cy_c + bh_c * 0.5 - 26.0), Vector2(vp.x, cy_c + bh_c * 0.5 + 26.0), Color("ffe855"), 6.0)
		for sli in 10:
			var sy_l := cy_c - 64.0 + float(sli) * 14.0
			c.draw_line(Vector2(0.0, sy_l - 22.0), Vector2(vp.x, sy_l + 22.0), Color(1.0, 1.0, 1.0, 0.14), 2.4)
		# Large Hero Fighter Cut-In Art + Radial Smash Starburst + Emblem Watermark!
		var slide_x := lerpf(vp.x * 0.16, vp.x * 0.26, clampf(fprog * 2.5, 0.0, 1.0))
		var burst_c := Vector2(slide_x, cy_c)
		c.draw_circle(burst_c, 128.0, Color(1.0, 0.92, 0.45, 0.24))
		for ri_c in 12:
			var ra_c := float(ri_c) * TAU / 12.0 + fprog * 1.6
			c.draw_line(burst_c + Vector2(cos(ra_c), sin(ra_c)) * 32.0, burst_c + Vector2(cos(ra_c), sin(ra_c)) * 165.0, Color(1.0, 0.95, 0.65, 0.34), 4.0)
		# Watermark Smash Cross Emblem on right side of banner!
		var em_c := Vector2(vp.x * 0.84, cy_c + 12.0)
		c.draw_circle(em_c, 84.0, Color(1.0, 0.90, 0.45, 0.14))
		c.draw_arc(em_c, 84.0, 0.0, TAU, 28, Color(1.0, 0.90, 0.45, 0.32), 5.0)
		c.draw_rect(Rect2(em_c.x - 32.0, em_c.y - 84.0, 20.0, 168.0), Color(0.06, 0.04, 0.09, 0.55), true)
		c.draw_rect(Rect2(em_c.x - 84.0, em_c.y + 14.0, 168.0, 16.0), Color(0.06, 0.04, 0.09, 0.55), true)
		ART.draw_showcase_fighter(c, fdata, Vector2(slide_x, cy_c + 72.0), 3.35, battle_t + fprog * 2.0, falt, "cheer")
		UI.draw_text(c, f_title, Vector2(vp.x * 0.36, cy_c - 12.0), str(fdata["name"]).to_upper(), 28, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_LEFT, vp.x * 0.60)
		UI.draw_text(c, f_title, Vector2(vp.x * 0.36, cy_c + 44.0), ftitle, 48, Color("ffe855"), 12, HORIZONTAL_ALIGNMENT_LEFT, vp.x * 0.60)

	# Blast-Zone Danger Edge Pulse!
	var br_hud: Rect2 = STAGES.get_stage(selected_stage)["blast"]
	for f_bz in fighters:
		if f_bz.state == "hitstun" and float(f_bz.vel.length()) > 360.0:
			var pcol_bz := ART.slot_color(f_bz.slot, team_mode, f_bz.team)
			var pulse_a := 0.24 + 0.18 * sin(battle_t * 28.0)
			if f_bz.pos.x < br_hud.position.x + 185.0:
				c.draw_rect(Rect2(0.0, 0.0, 18.0, vp.y), Color(pcol_bz.r, pcol_bz.g, pcol_bz.b, pulse_a), true)
			elif f_bz.pos.x > br_hud.end.x - 185.0:
				c.draw_rect(Rect2(vp.x - 18.0, 0.0, 18.0, vp.y), Color(pcol_bz.r, pcol_bz.g, pcol_bz.b, pulse_a), true)
			if f_bz.pos.y < br_hud.position.y + 165.0:
				c.draw_rect(Rect2(0.0, 0.0, vp.x, 16.0), Color(pcol_bz.r, pcol_bz.g, pcol_bz.b, pulse_a), true)

	# Offscreen Magnifying Glass Indicators (uses pre-baked portrait atlas!)
	_ensure_portraits_baked(true)
	var r_cam_hud := prev_cam_pos.lerp(cam_pos, _render_alpha)
	var r_zoom_hud := lerpf(prev_cam_zoom, cam_zoom, _render_alpha)
	for f in fighters:
		if f.state == "ko":
			continue
		var fpos_h: Vector2 = (f.prev_pos as Vector2).lerp(f.pos as Vector2, _render_alpha)
		var scr: Vector2 = vp * 0.5 + Vector2(0.0, -34.0) + (fpos_h - r_cam_hud) * r_zoom_hud
		if scr.x < 16.0 or scr.x > vp.x - 16.0 or scr.y < 16.0 or scr.y > vp.y - 125.0:
			var edge := Vector2(clampf(scr.x, 42.0, vp.x - 42.0), clampf(scr.y, 44.0, vp.y - 148.0))
			var pcol := ART.slot_color(f.slot, team_mode, f.team)
			var odir := (scr - edge).normalized() if scr.distance_to(edge) > 1.0 else Vector2.UP
			var operp := Vector2(-odir.y, odir.x)
			c.draw_colored_polygon(PackedVector2Array([
				edge + odir * 42.0, edge + odir * 26.0 + operp * 11.0, edge + odir * 26.0 - operp * 11.0
			]), pcol)
			c.draw_circle(edge, 30.0, Color(0.07, 0.09, 0.18, 0.92))
			c.draw_arc(edge, 30.0, 0.0, TAU, 22, pcol, 3.6)
			_draw_cached_portrait(c, int(f.slot), edge, 20.0)
			UI.draw_rr(c, Rect2(edge.x - 26.0, edge.y + 22.0, 52.0, 18.0), Color(0.05, 0.07, 0.14, 0.94), 6.0)
			UI.draw_text(c, f_title, Vector2(edge.x - 26.0, edge.y + 35.0), "%d%%" % int(f.percent), 12, Color("ffd43b") if f.percent < 100.0 else Color("ff4448"), 4, HORIZONTAL_ALIGNMENT_CENTER, 52.0)

	# Top-Left Training Lab Frame-Data, Stale Queue & Clickable Quick-Action Toolbar!
	if training_mode:
		var d_lbls := ["STAND", "JUMP", "EVADE", "FIGHT"]
		var tr := Rect2(14.0, 10.0, 384.0, 198.0)
		_draw_card_box(c, tr, Color(0.06, 0.09, 0.18, 0.92), Color("68e8ff"), 10.0, 2.2)
		UI.draw_text(c, f_title, Vector2(26.0, 31.0), "MELEE TRAINING LAB  •  FRAME DATA & DI", 13, Color("68e8ff"), 4, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
		UI.draw_text(c, f_title, Vector2(26.0, 52.0), "COMBO: %d HIT  |  DMG: %.1f%%  |  %d px/s" % [last_combo_n, last_combo_dmg, int(last_launch_spd)], 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
		var p1_f = fighters[0] if not fighters.is_empty() else null
		if p1_f != null:
			var lmi: Dictionary = p1_f.last_move_info
			if not lmi.is_empty():
				var st_m: float = float(lmi.get("stale", 1.0))
				var f_lbl := "FRESH %.2fx" % st_m if st_m >= 1.0 else "STALE %.2fx" % st_m
				UI.draw_text(c, f_ui, Vector2(26.0, 74.0), "MOVE: %s  |  ST %df  ACT %df  LAG %df" % [str(lmi["name"]), int(lmi["startup"]), int(lmi["active"]), int(lmi["endlag"])], 12, Color.WHITE, 3, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
				UI.draw_text(c, f_ui, Vector2(26.0, 94.0), "POWER: %.1f%%  (%s)" % [float(lmi["dmg"]), f_lbl], 12, Color("9bff6a") if st_m >= 1.0 else Color("ff9c54"), 3, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
			else:
				UI.draw_text(c, f_ui, Vector2(26.0, 74.0), "MOVE: —  (Perform any move for Frame Data)", 12, Color("9ab0d8"), 3, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
				UI.draw_text(c, f_ui, Vector2(26.0, 94.0), "DI ARC: Gold = No DI  •  Cyan = Max DI Cone", 11, Color("7ceeff"), 3, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
			UI.draw_text(c, f_ui, Vector2(26.0, 116.0), "TECH: WD %d  •  L-CAN %d  •  TECH %d  •  PARRY %d" % [int(p1_f.wavedashes_landed), int(p1_f.lcancels_landed), int(p1_f.techs_landed), int(p1_f.parries_landed)], 11, Color("d8c4ff"), 3, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
		UI.draw_text(c, f_ui, Vector2(26.0, 138.0), "[V/F1] Boxes  [T/F2] CPU  [R/F3] 0%  [F4] Final  [F5] Crate", 10, Color("b8c8e8"), 3, HORIZONTAL_ALIGNMENT_LEFT, 360.0)
		var lb_y := 148.0
		var lb_defs := [
			["BOX:" + ("ON" if show_hitboxes else "OFF"), Color("1e6c44") if show_hitboxes else Color("202a46"), Color("7eff84") if show_hitboxes else Color("6078a8"), "lab_hitbox"],
			["CPU:" + d_lbls[dummy_mode], Color("243c6a"), Color("7ceeff"), "lab_cpu"],
			["0%", Color("264858"), Color("9bffea"), "lab_reset"],
			["★ FINAL!", Color("7e4410"), Color("ffe855"), "lab_final"],
			["CRATE", Color("5e3818"), Color("ffba68"), "lab_crate"],
		]
		var lb_ws := [68.0, 82.0, 42.0, 86.0, 62.0]
		var lb_x := 22.0
		for lbi in lb_defs.size():
			var ld: Array = lb_defs[lbi]
			_btn(c, Rect2(lb_x, lb_y, float(lb_ws[lbi]), 26.0), str(ld[0]), ld[1], ld[2], str(ld[3]), 0, 10, Color.WHITE, true, 0.0)
			lb_x += float(lb_ws[lbi]) + 6.0
		UI.draw_text(c, f_ui, Vector2(26.0, 192.0), "Click any button above or press hotkeys • [H] Grab • Shield+Diag = Wavedash", 9, Color("98b0dc"), 2, HORIZONTAL_ALIGNMENT_LEFT, 360.0)

	# Top-Center Master Slop Hand Boss Raid Health Bar!
	if rule_mode == "boss" and not training_mode and not boss.is_empty():
		var bw := 500.0
		var bx := (vp.x - bw) * 0.5
		var bhp := maxf(0.0, float(boss.get("hp", 0.0)))
		var bmax := maxf(1.0, float(boss.get("max_hp", 1.0)))
		var bfrac := clampf(bhp / bmax, 0.0, 1.0)
		var bph := int(boss.get("phase", 1))
		_draw_skew_box(c, Rect2(bx - 16.0, 8.0, bw + 32.0, 54.0), Color(0.08, 0.06, 0.16, 0.92), Color("ff3254") if bph == 2 else Color("ffd43b"), 8.0, 2.8, true)
		var btitle := "MASTER SLOP HAND — PHASE 2 ENRAGED!!" if bph == 2 else "MASTER SLOP HAND — CO-OP BOSS RAID"
		UI.draw_text(c, f_title, Vector2(bx, 27.0), btitle, 14, Color("ff6478") if bph == 2 else Color("ffe24a"), 5, HORIZONTAL_ALIGNMENT_LEFT, bw - 100.0)
		UI.draw_text(c, f_title, Vector2(bx, 27.0), "%d / %d HP" % [int(ceil(bhp)), int(bmax)], 14, Color.WHITE, 5, HORIZONTAL_ALIGNMENT_RIGHT, bw)
		UI.draw_rr(c, Rect2(bx, 34.0, bw, 18.0), Color("161024"), 6.0)
		var bfill_col := Color("ff2e55") if bph == 2 else Color("b844ff").lerp(Color("ff6e40"), 1.0 - bfrac)
		if bfrac > 0.01:
			UI.draw_rr(c, Rect2(bx, 34.0, bw * bfrac, 18.0), bfill_col, 6.0)
		c.draw_line(Vector2(bx + bw * 0.5, 32.0), Vector2(bx + bw * 0.5, 54.0), Color("ffd43b"), 2.4)

	# Top-Center Live Stage Phase Broadcast Pill (for all constantly-changing non-stadium stages!)
	var stage := STAGES.get_stage(selected_stage)
	if hazards_on and str(stage.get("id", "")) != "stadium" and (rule_mode != "boss" or training_mode):
		var ph_h := STAGES.stage_phase(stage, battle_t, true)
		var ph_rem: float = float(ph_h["rem"])
		var ph_col: Color = ph_h["col"]
		var ph_txt: String
		if ph_rem <= 3.0:
			ph_txt = "⚠ SHIFTING → %s IN %d..." % [str(ph_h["next"]), maxi(1, int(ceil(ph_rem)))]
			ph_col = Color("ffe866") if int(battle_t * 10.0) % 2 == 0 else Color("ff5858")
		else:
			ph_txt = "✦ PHASE: %s" % str(ph_h["name"])
		var ph_w := clampf(f_title.get_string_size(ph_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 42.0, 240.0, 440.0)
		var ph_r := Rect2((vp.x - ph_w) * 0.5, 10.0, ph_w, 30.0)
		_draw_skew_box(c, ph_r, Color(0.06, 0.08, 0.18, 0.88), ph_col, 6.0, 2.2, true)
		UI.draw_text(c, f_title, Vector2(ph_r.position.x, ph_r.position.y + 20.0), ph_txt, 12, ph_col, 4, HORIZONTAL_ALIGNMENT_CENTER, ph_w)

	# Pulsing SUDDEN DEATH Top Badge!
	if sudden_death:
		var sd_col := Color("ff3238") if int(battle_t * 8.0) % 2 == 0 else Color("ffe855")
		var sd_r := Rect2((vp.x - 260.0) * 0.5, 44.0, 260.0, 28.0)
		_draw_skew_box(c, sd_r, Color(0.20, 0.03, 0.05, 0.94), sd_col, 6.0, 2.4, true)
		UI.draw_text(c, f_title, Vector2(sd_r.position.x, sd_r.position.y + 19.0), "⚡ SUDDEN DEATH • 300%!", 13, sd_col, 5, HORIZONTAL_ALIGNMENT_CENTER, 260.0)

	# Sleek Broadcast KO Ticker Toast!
	if ko_toast_t > 0.0 and ko_toast_msg != "" and not training_mode:
		var ka_t := clampf(ko_toast_t / 0.45, 0.0, 1.0)
		var kt_w := clampf(f_title.get_string_size("★ " + ko_toast_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 36.0, 220.0, 460.0)
		var kt_r := Rect2(16.0, 10.0, kt_w, 30.0)
		_draw_skew_box(c, kt_r, Color(0.16, 0.05, 0.09, 0.90 * ka_t), Color(1.0, 0.84, 0.28, ka_t), 6.0, 2.2, true)
		UI.draw_text(c, f_title, Vector2(kt_r.position.x, kt_r.position.y + 20.0), "★ " + ko_toast_msg, 12, Color(1.0, 0.92, 0.45, ka_t), 4, HORIZONTAL_ALIGNMENT_CENTER, kt_w)

	# Dynamic Arcade Hype Callout Banner (FIRST BLOOD / 0-TO-DEATH / REVENGE KO / DOUBLE KO / OVERDRIVE!)
	if hype_banner_t > 0.0 and hype_banner_title != "" and not training_mode:
		var ha := clampf(hype_banner_t / 0.45, 0.0, 1.0)
		var pop_h := clampf((2.45 - hype_banner_t) / 0.16, 0.0, 1.0)
		var hw := clampf(maxf(f_title.get_string_size(hype_banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, f_ui.get_string_size(hype_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 64.0, 320.0, 560.0)
		var hy := lerpf(50.0, 68.0, pop_h)
		var hr := Rect2((vp.x - hw) * 0.5, hy, hw, 48.0)
		var hcol := Color(hype_banner_col.r, hype_banner_col.g, hype_banner_col.b, ha)
		_draw_skew_box(c, hr, Color(0.08, 0.06, 0.18, 0.92 * ha), hcol, 10.0, 3.0, true)
		UI.draw_text(c, f_title, Vector2(hr.position.x, hr.position.y + 24.0), hype_banner_title, 21, hcol, 7, HORIZONTAL_ALIGNMENT_CENTER, hw)
		UI.draw_text(c, f_ui, Vector2(hr.position.x, hr.position.y + 42.0), hype_banner_sub, 11, Color(1.0, 1.0, 1.0, ha), 3, HORIZONTAL_ALIGNMENT_CENTER, hw)

	# Top-Right Sleek Match Info Pill
	var clock_s := ""
	var clock_col := Color("e6f0ff")
	if rule_mode == "time" and not training_mode and not sudden_death:
		var rem := maxf(0.0, float(time_mins * 60) - battle_t)
		clock_s = "%02d:%02d LEFT" % [int(rem) / 60, int(rem) % 60]
		if rem <= 15.0:
			clock_col = Color("ff5858") if int(battle_t * 6.0) % 2 == 0 else Color("ffe866")
	else:
		clock_s = "%02d:%02d" % [int(battle_t) / 60, int(battle_t) % 60]
	var mode_tag := "BOSS RAID • " if (rule_mode == "boss" and not training_mode) else ("STAMINA • " if (rule_mode == "stamina" and not training_mode) else ("TIME • " if (rule_mode == "time" and not training_mode) else ""))
	var ov_tag := "⚡ OVERDRIVE • " if overdrive_active else ""
	var info_s := "%s  •  %s%s%s  •  %s[ESC] Pause" % [str(stage["name"]).to_upper(), ov_tag, mode_tag, clock_s, "ITEMS • " if items_enabled else ""]
	var iw := clampf(f_ui.get_string_size(info_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 34.0, 280.0, 520.0)
	_draw_skew_box(c, Rect2(vp.x - iw - 14.0, 10.0, iw, 30.0), Color(0.06, 0.09, 0.19, 0.86), Color("4f669e"), 6.0, 2.0, true)
	UI.draw_text(c, f_title, Vector2(vp.x - iw - 6.0, 30.0), info_s, 12, clock_col, 4, HORIZONTAL_ALIGNMENT_RIGHT, iw - 18.0)

	# ---- BOTTOM 2..8 PLAYER SKEWED SMASH DAMAGE PLATES (3-PASS PIPELINE-BATCHED -> ~10 DRAW CALLS TOTAL!) ----
	var n: int = maxi(1, fighters.size())
	var card_w := minf(268.0, (vp.x - 42.0) / float(n) - 10.0)
	var total_w := float(n) * (card_w + 10.0) - 10.0
	var x0 := (vp.x - total_w) * 0.5
	var y0 := vp.y - 108.0
	var card_h := 94.0
	var pr := minf(26.0, card_w * 0.17)
	var plate_meta: Array = []

	# HUD Pass 1: ALL Solid Geometry (card frames, slash bars, portrait halos, combo badge boxes, stamina bars)
	for idx in fighters.size():
		var f = fighters[idx]
		var r := Rect2(x0 + float(idx) * (card_w + 10.0), y0, card_w, card_h)
		var pcol := ART.slot_color(f.slot, team_mode, f.team)
		var jolt := Vector2(randf_range(-4.5, 4.5), randf_range(-4.5, 4.5)) if f.hit_flash > 0.0 else Vector2.ZERO
		var dr := Rect2(r.position + jolt, r.size)
		var danger_pulse: bool = (int(f.stocks) > 0 and float(f.percent) >= 120.0 and rule_mode != "stamina")
		var ko_fl: bool = float(f.ko_flash_t) > 0.0
		var plate_bg := Color(0.28, 0.07, 0.12, 0.96) if (ko_fl and int(battle_t * 18.0) % 2 == 0) else (Color(0.09, 0.12, 0.24, 0.94) if f.stocks > 0 else Color(0.05, 0.06, 0.12, 0.65))
		var b_col := Color("ff3238") if (ko_fl or (danger_pulse and int(battle_t * 10.0) % 2 == 0)) else (pcol if f.stocks > 0 else Color("3a445e"))
		_draw_skew_box(c, dr, plate_bg, b_col, 9.0, 4.0 if (ko_fl or danger_pulse) else 2.8, true)
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(dr.position.x + 9.0, dr.position.y),
			Vector2(dr.position.x + 19.0, dr.position.y),
			Vector2(dr.position.x + 1.0, dr.end.y),
			Vector2(dr.position.x - 9.0, dr.end.y),
		]), pcol)
		var p_ctr := Vector2(dr.position.x + pr + 18.0, dr.position.y + 42.0)
		var f_c1: Color = f.data["col1"]
		c.draw_circle(p_ctr, pr + 3.0, Color(f_c1.r, f_c1.g, f_c1.b, 0.24))

		var badge_txt := ""
		var badge_col := Color("ffe855")
		if int(f.active_combo_n) >= 2 and float(f.active_combo_t) > 0.0:
			badge_txt = "%d HIT COMBO!  •  %d%%" % [int(f.active_combo_n), int(round(float(f.active_combo_dmg)))]
			badge_col = Color("ffe855")
		elif bool(f.final_ready):
			var f_dev: int = int(slots[int(f.slot)]["device"])
			var spc_key := str(_pad_glyphs(f_dev)["spc"]) if f_dev >= 0 else ("/" if f_dev == -2 else "G")
			badge_txt = "★ FINAL SMASH READY! [%s]" % spc_key
			badge_col = Color.from_hsv(fmod(battle_t * 1.4, 1.0), 0.48, 1.0)
		elif float(f.giga_t) > 0.0:
			badge_txt = "GIGA-SLOP! %.1fs" % float(f.giga_t)
			badge_col = Color("ff8a28")
		elif float(f.freeze_t) > 0.0:
			badge_txt = "❄ FROZEN! %.1fs" % float(f.freeze_t)
			badge_col = Color("7ceeff")
		elif float(f.turbo_aura_t) > 0.0:
			badge_txt = "⚡ OVERDRIVE! %.1fs" % float(f.turbo_aura_t)
			badge_col = Color("ffe855")
		elif float(f.size_t) > 0.0:
			badge_txt = ("GIANT! %.1fs" if float(f.size_mul) > 1.1 else "MINI! %.1fs") % float(f.size_t)
			badge_col = Color("ff6254") if float(f.size_mul) > 1.1 else Color("c87aff")
		elif str(f.held_item) != "":
			var hi_s: String = str(f.held_item)
			match hi_s:
				"ray_gun": badge_txt = "RAY GUN (%d SHOTS)" % int(f.ray_ammo); badge_col = Color("64ff88")
				"fire_flower": badge_txt = "FIRE FLOWER"; badge_col = Color("ff7a28")
				"bat": badge_txt = "HOME-RUN BAT"; badge_col = Color("ffe066")
				"beam_sword": badge_txt = "BEAM SWORD"; badge_col = Color("7ceeff")
				"bumper": badge_txt = "BUMPER [ATK]"; badge_col = Color("ff58a8")
				"crate": badge_txt = "CRATE [THROW]"; badge_col = Color("d8a45c")
				"bomb": badge_txt = "BOB-SLOP [THROW]"; badge_col = Color("ff5838")
				"mushroom_mini": badge_txt = "POISON SHROOM"; badge_col = Color("c87aff")
		if badge_txt != "":
			var cbr := Rect2(dr.position.x + 10.0, dr.position.y - 29.0, dr.size.x - 12.0, 25.0)
			_draw_skew_box(c, cbr, Color(0.08, 0.11, 0.22, 0.94), badge_col, 5.0, 2.4, true)
		if f.stocks > 0 and rule_mode == "stamina" and not training_mode:
			var hp_f := clampf(float(f.hp) / maxf(1.0, float(f.max_hp)), 0.0, 1.0)
			var hp_col := Color("6eff72") if hp_f > 0.5 else (Color("ffe055") if hp_f > 0.25 else Color("ff3842"))
			var hbx := dr.position.x + pr * 2.0 + 22.0
			var hbw := dr.size.x - pr * 2.0 - 34.0
			UI.draw_rr(c, Rect2(hbx, dr.position.y + 50.0, hbw, 9.0), Color("161c2e"), 4.0)
			UI.draw_rr(c, Rect2(hbx, dr.position.y + 50.0, hbw * hp_f, 9.0), hp_col, 4.0)
		plate_meta.append({"f": f, "dr": dr, "p_ctr": p_ctr, "badge_txt": badge_txt, "badge_col": badge_col})

	# HUD Pass 2: ALL Main Portraits + ALL Stock Icons from ONE Single GPU Atlas Texture (1 batched draw call!!)
	var max_icons := 5 if n <= 4 else 4
	var spacing := 19.0 if n <= 4 else 15.0
	var icon_r := 8.2 if n <= 4 else 6.6
	for pm_v in plate_meta:
		var pm: Dictionary = pm_v
		var f = pm["f"]
		var dr: Rect2 = pm["dr"]
		var sl_i: int = int(f.slot)
		_draw_cached_portrait(c, sl_i, pm["p_ctr"] as Vector2, pr)
		if not (rule_mode == "time" and not training_mode and not sudden_death):
			var dot_x := dr.position.x + pr * 2.0 + 28.0
			var dot_y := dr.position.y + 62.0
			if f.stocks <= max_icons:
				for si in f.stocks:
					_draw_cached_portrait(c, sl_i, Vector2(dot_x + float(si) * spacing, dot_y - 1.0), icon_r)
			else:
				_draw_cached_portrait(c, sl_i, Vector2(dot_x + 2.0, dot_y - 1.0), 8.0)

	# HUD Pass 3: ALL HUD Text Labels, Percentages & Badges (1 single font-atlas batch!!)
	var pct_fs := 40 if n <= 4 else (34 if n <= 6 else 26)
	for pm_v in plate_meta:
		var pm: Dictionary = pm_v
		var f = pm["f"]
		var dr: Rect2 = pm["dr"]
		var badge_txt: String = str(pm["badge_txt"])
		if badge_txt != "":
			var cbr := Rect2(dr.position.x + 10.0, dr.position.y - 29.0, dr.size.x - 12.0, 25.0)
			UI.draw_text(c, f_title, Vector2(cbr.position.x, cbr.position.y + 17.5), badge_txt, 12, pm["badge_col"], 5, HORIZONTAL_ALIGNMENT_CENTER, cbr.size.x)
		var tag := ("P%d" % (f.slot + 1)) if not f.is_cpu else ("C%d" % (f.slot + 1))
		UI.draw_text(c, f_title, Vector2(dr.position.x + 12.0, dr.end.y - 9.0), "%s  %s" % [tag, str(f.data["name"]).to_upper()], 12 if n <= 6 else 10, Color("eef4ff"), 4, HORIZONTAL_ALIGNMENT_LEFT, dr.size.x - 20.0)
		var pct_col := Color.WHITE
		if f.percent >= 135.0:
			pct_col = Color("ff3238")
		elif f.percent >= 90.0:
			pct_col = Color("ff8a24")
		elif f.percent >= 45.0:
			pct_col = Color("ffe048")
		if f.stocks > 0:
			if rule_mode == "stamina" and not training_mode:
				var hp_f := clampf(float(f.hp) / maxf(1.0, float(f.max_hp)), 0.0, 1.0)
				var hp_col := Color("6eff72") if hp_f > 0.5 else (Color("ffe055") if hp_f > 0.25 else Color("ff3842"))
				UI.draw_text(c, f_title, Vector2(dr.position.x + pr * 2.0 + 16.0, dr.position.y + 42.0), "%d HP" % int(ceil(float(f.hp))), 28 if n <= 6 else 21, hp_col, 6, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 28.0)
			else:
				var hit_pop := 6 if float(f.hit_flash) > 0.0 else 0
				UI.draw_text(c, f_title, Vector2(dr.position.x + pr * 2.0 + 14.0, dr.position.y + 50.0), "%d%%" % int(f.percent), pct_fs + hit_pop, Color.WHITE if hit_pop > 0 else pct_col, 8, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 24.0)
		else:
			var out_lbl := "START: SHARE" if (team_mode and not f.is_cpu) else "OUT"
			UI.draw_text(c, f_title, Vector2(dr.position.x + pr * 2.0 + 14.0, dr.position.y + 48.0), out_lbl, 15 if team_mode else 24, Color("9ec5ff") if team_mode else Color("7c869e"), 5, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 26.0)
		var dot_x := dr.position.x + pr * 2.0 + 28.0
		var dot_y := dr.position.y + 62.0
		if rule_mode == "time" and not training_mode and not sudden_death:
			var sc_val: int = int(f.kos) - int(f.falls)
			UI.draw_text(c, f_title, Vector2(dr.position.x + pr * 2.0 + 14.0, dot_y + 4.0), "SCORE: %+d" % sc_val, 14, Color("ffd43b") if sc_val >= 0 else Color("ff7a7a"), 4, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 26.0)
		elif f.stocks > max_icons:
			UI.draw_text(c, f_title, Vector2(dot_x + 15.0, dot_y + 4.0), "x%d" % f.stocks, 14, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_LEFT, 54.0)

	# Dramatic Animated Nintendo Countdown & Match Intro Broadcast Banner!
	if countdown_t > 0.0:
		var is_go := countdown_t <= 0.35
		if not is_go:
			var rm_s := "BOSS RAID" if rule_mode == "boss" else ("%d-MIN TIME" % time_mins if rule_mode == "time" else ("%d HP STAMINA" % stamina_hp if rule_mode == "stamina" else "%d-STOCK %s" % [stock_count, "TEAMS" if team_mode else "FFA"]))
			var intro_s := "%s  •  %d FIGHTERS  •  %s" % [str(stage["name"]).to_upper(), fighters.size(), rm_s]
			var in_w := clampf(f_title.get_string_size(intro_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 48.0, 340.0, vp.x - 100.0)
			var in_r := Rect2((vp.x - in_w) * 0.5, vp.y * 0.25, in_w, 34.0)
			_draw_skew_box(c, in_r, Color(0.07, 0.10, 0.22, 0.92), Color("ffd43b"), 8.0, 2.6, true)
			UI.draw_text(c, f_title, Vector2(in_r.position.x, in_r.position.y + 23.0), intro_s, 15, Color("ffe866"), 5, HORIZONTAL_ALIGNMENT_CENTER, in_w)
		var cd_s := "GO!!" if is_go else str(int(ceil(countdown_t)))
		var frac := 1.0 - fmod(countdown_t, 1.0) if not is_go else (1.0 - clampf(countdown_t / 0.35, 0.0, 1.0))
		var pop_fs := int(round(lerpf(132.0, 96.0, clampf(frac * 2.4, 0.0, 1.0))))
		var cd_col := Color("7eff68") if is_go else Color("ffe24a")
		c.draw_arc(Vector2(vp.x * 0.5, vp.y * 0.42), lerpf(42.0, 195.0, frac), 0.0, TAU, 32, Color(cd_col.r, cd_col.g, cd_col.b, (1.0 - frac) * 0.72), 6.0)
		UI.draw_text(c, f_title, Vector2(0.0, vp.y * 0.46), cd_s, pop_fs, cd_col, 14, HORIZONTAL_ALIGNMENT_CENTER, vp.x)
	elif game_end_t > 0.0:
		var gp_e := 1.0 - clampf(game_end_t / 0.65, 0.0, 1.0)
		var g_fs := int(round(lerpf(148.0, 114.0, clampf(gp_e * 3.0, 0.0, 1.0))))
		c.draw_arc(Vector2(vp.x * 0.5, vp.y * 0.43), lerpf(55.0, 260.0, gp_e), 0.0, TAU, 36, Color(1.0, 0.28, 0.32, (1.0 - gp_e) * 0.8), 8.0)
		UI.draw_text(c, f_title, Vector2(0.0, vp.y * 0.48), "GAME!", g_fs, Color("ff4852"), 16, HORIZONTAL_ALIGNMENT_CENTER, vp.x)

	# Commercial Nintendo Pause Modal + Live Fighter Move List & Audio Controls!
	if paused:
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.04, 0.06, 0.14, 0.82), true)
		var left_w := 396.0
		var right_w := 364.0
		var gap_m := 18.0
		var tot_w := left_w + right_w + gap_m
		var ph := 496.0
		var mx0 := (vp.x - tot_w) * 0.5
		var my0 := (vp.y - ph) * 0.5

		# Left Card: Pause Actions & Live Music/SFX Volume Controls
		var pr_m := Rect2(mx0, my0, left_w, ph)
		_draw_card_box(c, pr_m, Color("111830"), Color("ffd43b"), 14.0, 3.0)
		UI.draw_text(c, f_title, Vector2(pr_m.position.x, pr_m.position.y + 40.0), "PAUSED", 30, Color("ffe24a"), 7, HORIZONTAL_ALIGNMENT_CENTER, left_w)
		var p_btns := [
			["RESUME MATCH", "pause_resume", Color("22a446")],
			["RESTART MATCH", "pause_restart", Color("2658a8")],
			["CHANGE STAGE", "go_stage", Color("2c4678")],
			["ALL %d FIGHTERS" % ROSTER.count(), "back_css", Color("483286")],
			["MUSIC VOL:  %s" % str(VOL_NAMES[music_lvl]), "music_cycle", Color("204e68")],
			["SFX VOL:  %s" % str(VOL_NAMES[sfx_lvl]), "sfx_cycle", Color("204e68")],
			["BACK TO BIOSLOP", "back_bioslop", Color("5c2c3c")],
			["BACK TO GOOBER LAGOON", "back_goober", Color("442c30")],
		]
		var by := pr_m.position.y + 62.0
		for pi in p_btns.size():
			var pb: Array = p_btns[pi]
			var sel := pi == pause_sel
			_btn(c, Rect2(pr_m.position.x + 26.0, by, left_w - 52.0, 42.0), ("▶  " + str(pb[0]) + "  ◀") if sel else str(pb[0]), (pb[2] as Color).lightened(0.16) if sel else pb[2], Color.WHITE if sel else Color("ffd43b"), str(pb[1]), 0, 14, Color.WHITE, true, 5.0)
			by += 50.0
		var pg_p := _pad_glyphs(-1)
		UI.draw_text(c, f_ui, Vector2(pr_m.position.x, pr_m.end.y - 14.0), "[%s / ESC] Resume  •  [◄/►] Vol  •  [%s/%s] Switch Move List" % [str(pg_p["cancel"]), str(pg_p["lb"]), str(pg_p["rb"])], 10, Color("9eb4df"), 2, HORIZONTAL_ALIGNMENT_CENTER, left_w)

		# Right Card: Live Fighter Move List & Quirk Reference (with P1..P8 Player Switcher!)
		var ml_r := Rect2(mx0 + left_w + gap_m, my0, right_w, ph)
		_draw_card_box(c, ml_r, Color("111830"), Color("68e8ff"), 14.0, 2.8)
		var pf_obj: RefCounted = null
		for ft_p in fighters:
			if int(ft_p.slot) == pause_slot:
				pf_obj = ft_p
				break
		if pf_obj == null and not fighters.is_empty():
			pf_obj = fighters[0]
		if pf_obj != null:
			var fdp: Dictionary = pf_obj.data
			var pcol_p := ART.slot_color(int(pf_obj.slot), team_mode, int(pf_obj.team))
			UI.draw_rr(c, Rect2(ml_r.position.x, ml_r.position.y, ml_r.size.x, 34.0), pcol_p, 12.0)
			c.draw_rect(Rect2(ml_r.position.x, ml_r.position.y + 18.0, ml_r.size.x, 16.0), pcol_p, true)
			if fighters.size() > 1:
				_btn(c, Rect2(ml_r.position.x + 6.0, ml_r.position.y + 5.0, 30.0, 24.0), "◄", Color("141c34"), Color("ffd43b"), "pause_ml_prev", 0, 12, Color.WHITE, true, 0.0)
				_btn(c, Rect2(ml_r.end.x - 36.0, ml_r.position.y + 5.0, 30.0, 24.0), "►", Color("141c34"), Color("ffd43b"), "pause_ml_next", 0, 12, Color.WHITE, true, 0.0)
			var ptag_m := ("P%d" % (int(pf_obj.slot) + 1)) if not bool(pf_obj.is_cpu) else ("C%d" % (int(pf_obj.slot) + 1))
			UI.draw_text(c, f_title, Vector2(ml_r.position.x + 40.0, ml_r.position.y + 23.0), "%s MOVE LIST  •  %s" % [ptag_m, str(fdp["arch_label"]).to_upper()], 12, Color("101320"), 0, HORIZONTAL_ALIGNMENT_CENTER, ml_r.size.x - 80.0)
			var p_ctr_m := Vector2(ml_r.position.x + 58.0, ml_r.position.y + 84.0)
			c.draw_circle(p_ctr_m, 34.0, Color(pcol_p.r, pcol_p.g, pcol_p.b, 0.24))
			c.draw_arc(p_ctr_m, 34.0, 0.0, TAU, 20, pcol_p, 2.6)
			_draw_cached_portrait(c, int(pf_obj.slot), p_ctr_m, 30.0)
			UI.draw_text(c, f_title, Vector2(ml_r.position.x + 104.0, ml_r.position.y + 74.0), str(fdp["name"]).to_upper(), 20, Color("ffe24a"), 6, HORIZONTAL_ALIGNMENT_LEFT, ml_r.size.x - 116.0)
			UI.draw_text(c, f_ui, Vector2(ml_r.position.x + 104.0, ml_r.position.y + 98.0), "\"%s\"" % str(fdp["tagline"]), 11, Color("d4e2ff"), 3, HORIZONTAL_ALIGNMENT_LEFT, ml_r.size.x - 116.0)

			var pq_r := Rect2(ml_r.position.x + 16.0, ml_r.position.y + 130.0, ml_r.size.x - 32.0, 42.0)
			_draw_card_box(c, pq_r, Color("26183c"), Color("d482ff"), 8.0, 1.8)
			UI.draw_text(c, f_title, Vector2(pq_r.position.x + 10.0, pq_r.position.y + 17.0), "⚡ PASSIVE QUIRK: " + str(fdp.get("quirk_label", "")), 11, Color("ffe87a"), 3, HORIZONTAL_ALIGNMENT_LEFT, pq_r.size.x - 20.0)
			UI.draw_text(c, f_ui, Vector2(pq_r.position.x + 10.0, pq_r.position.y + 34.0), str(fdp.get("quirk_desc", "")), 11, Color.WHITE, 2, HORIZONTAL_ALIGNMENT_LEFT, pq_r.size.x - 20.0)

			var my_l := pq_r.end.y + 20.0
			UI.draw_text(c, f_title, Vector2(ml_r.position.x + 18.0, my_l), "SPECIAL MOVES (%s / G)" % str(pg_p["spc"]), 12, Color("ffd43b"), 4, HORIZONTAL_ALIGNMENT_LEFT, ml_r.size.x - 36.0)
			my_l += 10.0
			var mvs_p: Array = fdp["moves"]
			var m_meta := [["NEUTRAL + B", Color("5098ff")], ["SIDE + B", Color("ff6b4a")], ["UP + B", Color("48d878")], ["DOWN + B", Color("c868ff")]]
			for mi_p in mini(4, mvs_p.size()):
				var br_p := Rect2(ml_r.position.x + 16.0, my_l + float(mi_p) * 38.0, ml_r.size.x - 32.0, 32.0)
				UI.draw_rr(c, br_p, Color("172240"), 7.0)
				UI.draw_rr(c, Rect2(br_p.position.x + 4.0, br_p.position.y + 5.0, 88.0, 22.0), m_meta[mi_p][1], 5.0)
				UI.draw_text(c, f_title, Vector2(br_p.position.x + 4.0, br_p.position.y + 20.0), str(m_meta[mi_p][0]), 10, Color("101320"), 0, HORIZONTAL_ALIGNMENT_CENTER, 88.0)
				UI.draw_text(c, f_title, Vector2(br_p.position.x + 100.0, br_p.position.y + 21.0), str(mvs_p[mi_p]), 13, Color.WHITE, 3, HORIZONTAL_ALIGNMENT_LEFT, br_p.size.x - 108.0)

			var pfs_r := Rect2(ml_r.position.x + 16.0, my_l + 158.0, ml_r.size.x - 32.0, 34.0)
			_draw_skew_box(c, pfs_r, Color("2e1d08"), Color("ffd43b"), 5.0, 2.0, false)
			UI.draw_text(c, f_title, Vector2(pfs_r.position.x + 8.0, pfs_r.position.y + 22.0), "★ FINAL: " + str(fdp.get("final_name", "SUPER SLOP SMASH!")), 12, Color("ffe866"), 4, HORIZONTAL_ALIGNMENT_CENTER, pfs_r.size.x - 16.0)

			var tech_r := Rect2(ml_r.position.x + 16.0, ml_r.end.y - 84.0, ml_r.size.x - 32.0, 70.0)
			UI.draw_rr(c, tech_r, Color("0b1022"), 9.0)
			UI.draw_text(c, f_title, Vector2(tech_r.position.x + 10.0, tech_r.position.y + 18.0), "MELEE PRO TECH REFERENCE", 11, Color("7ceeff"), 3, HORIZONTAL_ALIGNMENT_LEFT, tech_r.size.x - 20.0)
			UI.draw_text(c, f_ui, Vector2(tech_r.position.x + 10.0, tech_r.position.y + 37.0), "• Wavedash: Jump + Diag-Down Shield  • Parry: Tap Shield", 10, Color("d4e2ff"), 2, HORIZONTAL_ALIGNMENT_LEFT, tech_r.size.x - 20.0)
			UI.draw_text(c, f_ui, Vector2(tech_r.position.x + 10.0, tech_r.position.y + 56.0), "• L-Cancel: Shield right before landing  • Right Stick: C-Smash", 10, Color("ffe28a"), 2, HORIZONTAL_ALIGNMENT_LEFT, tech_r.size.x - 20.0)


func _draw_results_ui(c: CanvasItem, vp: Vector2) -> void:
	var f_title := UI.font_title()
	var f_ui := UI.font()

	# Falling Golden Celebration Confetti!
	for ci in 32:
		var cx := fmod(float(ci * 97) + sin(css_t * 1.8 + float(ci)) * 28.0, vp.x)
		var cy := fmod(float(ci * 61) + css_t * (65.0 + float(ci % 5) * 18.0), vp.y)
		var ccol: Color = ART.PLAYER_COLORS[ci % ART.PLAYER_COLORS.size()]
		c.draw_rect(Rect2(cx, cy, 8.0, 5.0), Color(ccol.r, ccol.g, ccol.b, 0.55), true)

	# Bold Winner Banner
	UI.draw_text(c, f_title, Vector2(0.0, 52.0), winner_text, 40, Color("ffe24a"), 10, HORIZONTAL_ALIGNMENT_CENTER, vp.x)

	# Sort standings once for BOTH Victory Podium (Champions + Clapping Runners-Up!) & Scorecard!
	var sorted_f: Array = fighters.duplicate()
	sorted_f.sort_custom(func(a, b) -> bool:
		if a.stocks != b.stocks:
			return a.stocks > b.stocks
		if a.kos != b.kos:
			return a.kos > b.kos
		return a.dmg_dealt > b.dmg_dealt
	)

	# Full-Body Celebrating Champions on Gleaming Golden Podiums (scales cleanly for 1..8 winners!)
	var wn: int = maxi(1, winner_slots.size())
	var pod_sp := minf(185.0, (vp.x - 200.0) / maxf(1.0, float(wn - 1))) if wn > 1 else 0.0
	var pod_w := clampf(pod_sp * 0.78, 86.0, 132.0) if wn > 1 else 132.0
	var fig_s := 1.92 if wn <= 4 else (1.65 if wn <= 6 else 1.42)
	for wi in winner_slots.size():
		var wslot: int = int(winner_slots[wi])
		for f in fighters:
			if f.slot == wslot:
				var cx := vp.x * 0.5 + (float(wi) - float(wn - 1) * 0.5) * pod_sp
				var pcol := ART.slot_color(f.slot, team_mode, f.team)
				# Vertical victory spotlight!
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(cx - 24.0, 0.0), Vector2(cx + 24.0, 0.0),
					Vector2(cx + pod_w * 0.72, 260.0), Vector2(cx - pod_w * 0.72, 260.0),
				]), Color(1.0, 0.88, 0.36, 0.16))
				# 3D-Shaded Gold Podium Pedestal
				_draw_skew_box(c, Rect2(cx - pod_w * 0.5, 224.0, pod_w, 32.0), Color("b8841c"), Color("ffe866"), 7.0, 2.6, true)
				c.draw_line(Vector2(cx - pod_w * 0.45, 226.0), Vector2(cx + pod_w * 0.52, 226.0), pcol, 4.0)
				ART.draw_showcase_fighter(c, f.data, Vector2(cx, 220.0), fig_s, css_t + float(wi) * 0.7, int(f.alt_idx), "cheer")
				var cr_bob := sin(css_t * 5.0 + float(wi)) * 3.0
				ART.draw_crown_at(c, Vector2(cx, 220.0 - 68.0 * fig_s + cr_bob), clampf(fig_s * 0.48, 0.75, 1.05))

	# Classic Smash Bros Clapping Runners-Up flanking the Champion(s) on Silver & Bronze Steps!
	var runners: Array = []
	for sf in sorted_f:
		if not winner_slots.has(int(sf.slot)):
			runners.append(sf)
			if runners.size() >= 4:
				break
	if not runners.is_empty() and wn <= 2:
		var base_off := 196.0 if wn == 1 else 258.0
		var r_offsets := [-base_off, base_off, -base_off - 132.0, base_off + 132.0]
		for ri in runners.size():
			var rf = runners[ri]
			var rx := vp.x * 0.5 + float(r_offsets[ri])
			if rx < 76.0 or rx > vp.x - 76.0:
				continue
			var rcol := ART.slot_color(rf.slot, team_mode, rf.team)
			var is_silver := (ri == 0)
			var ped_y := 230.0 if is_silver else 238.0
			var ped_h := 26.0 if is_silver else 20.0
			var ped_bg := Color("4c5870") if is_silver else Color("68422c")
			var ped_bd := Color("dce8ff") if is_silver else Color("e09a64")
			_draw_skew_box(c, Rect2(rx - 52.0, ped_y, 104.0, ped_h), ped_bg, ped_bd, 6.0, 2.0, true)
			c.draw_line(Vector2(rx - 46.0, ped_y + 2.0), Vector2(rx + 48.0, ped_y + 2.0), rcol, 3.0)
			UI.draw_text(c, f_title, Vector2(rx - 50.0, ped_y + ped_h - 5.0), "#%d" % (ri + 2), 13, ped_bd, 4, HORIZONTAL_ALIGNMENT_CENTER, 100.0)
			ART.draw_showcase_fighter(c, rf.data, Vector2(rx, ped_y - 2.0), 1.44 if is_silver else 1.34, css_t + float(ri) * 0.55, int(rf.alt_idx), "clap")

	# Glossy 4-Card Match Awards Strip!
	if not fighters.is_empty():
		var top_ko = fighters[0]
		var top_dmg = fighters[0]
		var top_cmb = fighters[0]
		var top_tech = fighters[0]
		var best_tech_sc := -1
		for f in fighters:
			if f.kos > top_ko.kos:
				top_ko = f
			if f.dmg_dealt > top_dmg.dmg_dealt:
				top_dmg = f
			if f.max_combo > top_cmb.max_combo:
				top_cmb = f
			var tsc: int = int(f.parries_landed) * 2 + int(f.techs_landed) * 2 + int(f.lcancels_landed) + int(f.wavedashes_landed) + int(f.spikes_landed) * 2
			if tsc > best_tech_sc:
				best_tech_sc = tsc
				top_tech = f
		var tech_str := "%s (%d TECH)" % [str(top_tech.data["name"]), best_tech_sc] if best_tech_sc > 0 else "Warming Up!"
		var awards := [
			["KO CHAMPION", "%s (%d KOs)" % [str(top_ko.data["name"]), top_ko.kos], Color("ffd43b")],
			["HEAVIEST HITTER", "%s (%d%%)" % [str(top_dmg.data["name"]), int(top_dmg.dmg_dealt)], Color("ff6e54")],
			["COMBO MASTER", "%s (%d HIT)" % [str(top_cmb.data["name"]), top_cmb.max_combo], Color("68e8ff")],
			["MELEE TECH MASTER", tech_str, Color("c48cff")],
		]
		var aw := minf(1020.0, vp.x - 80.0)
		var ax0 := (vp.x - aw) * 0.5
		var card_aw := (aw - 30.0) / 4.0
		for ai in 4:
			var ar := Rect2(ax0 + float(ai) * (card_aw + 10.0), 270.0, card_aw, 52.0)
			_draw_skew_box(c, ar, Color("131b36"), awards[ai][2], 6.0, 2.2, true)
			UI.draw_text(c, f_title, Vector2(ar.position.x + 6.0, ar.position.y + 19.0), str(awards[ai][0]), 11, awards[ai][2], 3, HORIZONTAL_ALIGNMENT_CENTER, ar.size.x - 12.0)
			UI.draw_text(c, f_title, Vector2(ar.position.x + 6.0, ar.position.y + 40.0), str(awards[ai][1]), 14, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER, ar.size.x - 12.0)
			if ai == 2 and new_combo_record:
				var nr_b := Rect2(ar.end.x - 104.0, ar.position.y - 12.0, 102.0, 18.0)
				UI.draw_rr(c, nr_b, Color("d49214"), 6.0)
				UI.draw_text(c, f_title, Vector2(nr_b.position.x, nr_b.position.y + 13.0), "★ NEW RECORD!", 9, Color("101320"), 0, HORIZONTAL_ALIGNMENT_CENTER, nr_b.size.x)

	# Sleek Rounded Match Scorecard Table
	var tw := minf(1020.0, vp.x - 80.0)
	var tx := (vp.x - tw) * 0.5
	var ty := 336.0
	_draw_skew_box(c, Rect2(tx, ty, tw, 34.0), Color("1e2c56"), Color("ffd43b"), 5.0, 2.0, true)
	UI.draw_text(c, f_title, Vector2(tx + 20.0, ty + 23.0), "PLAYER", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_LEFT, 100.0)
	UI.draw_text(c, f_title, Vector2(tx + 126.0, ty + 23.0), "FIGHTER", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_LEFT, 240.0)
	UI.draw_text(c, f_title, Vector2(tx + 380.0, ty + 23.0), "STOCKS", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_CENTER, 85.0)
	UI.draw_text(c, f_title, Vector2(tx + 475.0, ty + 23.0), "KOs", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_CENTER, 65.0)
	UI.draw_text(c, f_title, Vector2(tx + 550.0, ty + 23.0), "FALLS", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_CENTER, 65.0)
	UI.draw_text(c, f_title, Vector2(tx + 625.0, ty + 23.0), "COMBO", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_CENTER, 90.0)
	UI.draw_text(c, f_title, Vector2(tx + 725.0, ty + 23.0), "TECH / PARRY", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_CENTER, 130.0)
	UI.draw_text(c, f_title, Vector2(tx + 870.0, ty + 23.0), "DAMAGE", 13, Color("ffe24a"), 4, HORIZONTAL_ALIGNMENT_RIGHT, 125.0)

	var ry := ty + 40.0
	var row_h := minf(46.0, (vp.y - 442.0) / float(maxi(1, sorted_f.size())))
	for idx in sorted_f.size():
		var f = sorted_f[idx]
		var pcol := ART.slot_color(f.slot, team_mode, f.team)
		_draw_card_box(c, Rect2(tx, ry, tw, row_h - 4.0), Color("131b36") if idx % 2 == 0 else Color("182242"), Color("2f3f6c"), 7.0, 1.4)
		UI.draw_rr(c, Rect2(tx, ry, 9.0, row_h - 4.0), pcol, 4.0)
		var tag := ("P%d" % (f.slot + 1)) if not f.is_cpu else ("CPU %d" % (f.slot + 1))
		var tech_tot: int = int(f.parries_landed) + int(f.techs_landed) + int(f.lcancels_landed) + int(f.wavedashes_landed) + int(f.spikes_landed)
		UI.draw_text(c, f_title, Vector2(tx + 20.0, ry + row_h * 0.62), tag, 15, pcol, 4, HORIZONTAL_ALIGNMENT_LEFT, 82.0)
		_ensure_portraits_baked(true)
		_draw_cached_portrait(c, int(f.slot), Vector2(tx + 106.0, ry + (row_h - 4.0) * 0.5), minf(15.0, row_h * 0.36))
		UI.draw_text(c, f_title, Vector2(tx + 130.0, ry + row_h * 0.62), str(f.data["name"]), 15, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_LEFT, 240.0)
		UI.draw_text(c, f_title, Vector2(tx + 380.0, ry + row_h * 0.62), str(f.stocks), 15, Color("9bff6a") if f.stocks > 0 else Color("8a94ac"), 4, HORIZONTAL_ALIGNMENT_CENTER, 85.0)
		UI.draw_text(c, f_title, Vector2(tx + 475.0, ry + row_h * 0.62), str(f.kos), 15, Color("ffd43b"), 4, HORIZONTAL_ALIGNMENT_CENTER, 65.0)
		UI.draw_text(c, f_title, Vector2(tx + 550.0, ry + row_h * 0.62), str(f.falls), 15, Color("ff8080"), 4, HORIZONTAL_ALIGNMENT_CENTER, 65.0)
		UI.draw_text(c, f_title, Vector2(tx + 625.0, ry + row_h * 0.62), "%d HIT" % f.max_combo, 15, Color("c8a4ff"), 4, HORIZONTAL_ALIGNMENT_CENTER, 90.0)
		UI.draw_text(c, f_ui, Vector2(tx + 725.0, ry + row_h * 0.62), "%d (%dP)" % [tech_tot, int(f.parries_landed)], 14, Color("9bffea"), 3, HORIZONTAL_ALIGNMENT_CENTER, 130.0)
		UI.draw_text(c, f_title, Vector2(tx + 870.0, ry + row_h * 0.62), "%d%%" % int(f.dmg_dealt), 15, Color("7ceeff"), 4, HORIZONTAL_ALIGNMENT_RIGHT, 125.0)
		ry += row_h

	var by := vp.y - 80.0
	var bw := minf(224.0, (vp.x - 110.0) * 0.25)
	var bx0 := (vp.x - (bw * 4.0 + 48.0)) * 0.5
	var r_btns := [
		["REMATCH!", Color("22a844"), Color("9bff6a"), "results_rematch"],
		["CHANGE STAGE", Color("2658a8"), Color("7ceeff"), "go_stage"],
		["ALL %d FIGHTERS" % ROSTER.count(), Color("5832a8"), Color("d8a4ff"), "back_css"],
		["BACK TO BIOSLOP", Color("542c38"), Color("ff9292"), "back_bioslop"],
	]
	for rbi in 4:
		var rb_d: Array = r_btns[rbi]
		var is_rsel := (rbi == results_sel)
		var lbl_r := ("▶ " + str(rb_d[0]) + " ◀") if is_rsel else str(rb_d[0])
		_btn(c, Rect2(bx0 + float(rbi) * (bw + 16.0), by, bw, 46.0), lbl_r, (rb_d[1] as Color).lightened(0.14) if is_rsel else rb_d[1], Color("ffe855") if is_rsel else rb_d[2], str(rb_d[3]), 0, 15 if bw < 210.0 else 17, Color.WHITE, true, 7.0)
	var pg_r := _pad_glyphs(-1)
	UI.draw_text(c, f_ui, Vector2(0.0, vp.y - 10.0), "◄/► Select   •   [%s / Enter] Confirm   •   [%s / Esc] Fighters   •   Career Matches: %d   •   Best Combo: %d HIT" % [str(pg_r["ok"]), str(pg_r["cancel"]), int(profile.get("matches", 0)), int(profile.get("best_combo", 0))], 11, Color("b4c8ee"), 3, HORIZONTAL_ALIGNMENT_CENTER, vp.x)
