extends Node2D
## SUPER SLOP BROS — Pass 2 Complete 8-Player Melee Platform Fighter!
## 216 knockoff fighters x 4 costume palettes, 8 animated stages, Free-For-All & Teams (w/ Share-Stock),
## Optional Smash Items (Home-Run Bat, Starman, Tomato, Bob-Slop), Kill-Spark Lightning,
## Powershield Parry, Ground Tech, L-Cancel, Star-KOs, Live Jumbotron, & Match Awards Podium!

const ROSTER := preload("res://scripts/slop_roster.gd")
const ART := preload("res://scripts/slop_art.gd")
const STAGES := preload("res://scripts/slop_stages.gd")
const AUDIO_SCR := preload("res://scripts/slop_audio.gd")
const FIGHTER_SCR := preload("res://scripts/slop_fighter.gd")

const MAX_PLAYERS := 8
const PER_PAGE := 27 # 27 fighters + 1 RANDOM tile = 7x4 grid

# Game flow states: "css" | "stage" | "battle" | "results"
var screen_state: String = "css"
var paused: bool = false
var pause_sel: int = 0

# Match rules
var rule_mode: String = "stock" # "stock" | "time" | "stamina" | "boss"
var team_mode: bool = false
var items_enabled: bool = false
var hazards_on: bool = true
var training_mode: bool = false
var show_hitboxes: bool = false
var dummy_mode: int = 0 # 0=STAND, 1=JUMP, 2=EVADE, 3=FIGHT
var stock_count: int = 3
var time_mins: int = 2
var stamina_hp: int = 150
var selected_stage: int = 0
var stage_cursor: int = 0

# CSS browser state
var css_cat: int = 0
var css_page: int = 0
var css_search: String = ""
var search_focused: bool = false
var active_edit_slot: int = 0
var css_hover_tile: int = -1
var css_t: float = 0.0

# 8 Player Slot configs
var slots: Array = []
var _prev_btns: Dictionary = {}
var _ui_cd: Dictionary = {}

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
var last_ko_msg: String = ""
var winner_text: String = ""
var winner_slots: Array = []
var cam_pos: Vector2 = Vector2(0.0, 20.0)
var cam_zoom: float = 1.0
var shake_mag: float = 0.0

# Audio & Canvas layers
var audio: Node = null
var ui_layer: CanvasLayer = null
var ui_canvas: Control = null
var _hit_rects: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	audio = AUDIO_SCR.new()
	add_child(audio)
	audio.play_music("menu")

	var starter_ids := [0, 34, 10, 42, 13, 35, 162, 189]
	for i in MAX_PLAYERS:
		var kind := "human" if i == 0 else ("cpu" if i <= 3 else "off")
		var dev := -1 if i == 0 else -99
		slots.append({
			"slot": i,
			"kind": kind,
			"device": dev,
			"cpu_lvl": 5,
			"team": i % 2,
			"alt": 0,
			"fighter_id": int(starter_ids[i]) % ROSTER.count(),
			"random": false,
			"cursor": i % PER_PAGE,
		})

	var pads := Input.get_connected_joypads()
	for pi in mini(pads.size(), MAX_PLAYERS):
		var dev_id: int = int(pads[pi])
		slots[pi]["kind"] = "human"
		slots[pi]["device"] = dev_id

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	ui_canvas = Control.new()
	ui_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_canvas.draw.connect(_draw_ui)
	ui_layer.add_child(ui_canvas)


func _exit_tree() -> void:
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


func go_to_css() -> void:
	screen_state = "css"
	paused = false
	Engine.time_scale = 1.0
	audio.play_music("menu")


func go_to_stage_select() -> void:
	if not _can_start_match():
		return
	screen_state = "stage"
	paused = false
	stage_cursor = selected_stage
	audio.play_sfx("ui_ok", -4.0)


func start_match(stage_idx: int) -> void:
	if not _can_start_match():
		return
	selected_stage = posmod(stage_idx, STAGES.count())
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
	last_ko_msg = ""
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
	cam_zoom = 0.92 if fighters.size() <= 4 else 0.72
	audio.play_music("epic" if (rule_mode == "boss" and not training_mode) else str(stage.get("music", "battle")))
	if not training_mode:
		audio.play_sfx("count", -4.0, 1.0)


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

func _read_device(dev: int) -> Dictionary:
	var prev: Dictionary = _prev_btns.get(dev, {})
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
		var ax := Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
		var ay := Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
		if absf(ax) < 0.22:
			ax = 0.0
		if absf(ay) < 0.22:
			ay = 0.0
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
		var rx := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
		cur["cx"] = rx if absf(rx) > 0.55 else 0.0
		cur["cy"] = ry if absf(ry) > 0.55 else 0.0
		cur["jump"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_A)
		cur["atk"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_X)
		cur["spc"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_B)
		cur["grb"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_Y)
		cur["shd"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER) \
			or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER) \
			or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.45 \
			or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.45
		cur["start"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_START)
		cur["taunt"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_STICK) or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_STICK)
		cur["back"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_BACK)
		cur["lb"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER)
		cur["rb"] = Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER)

	var out := {
		"mx": float(cur["mx"]), "my": float(cur["my"]),
		"cx": 0.0, "cy": 0.0, "c_atk": false,
		"jump_h": bool(cur["jump"]), "jump_p": bool(cur["jump"]) and not bool(prev.get("jump", false)),
		"atk_h": bool(cur["atk"]), "atk_p": bool(cur["atk"]) and not bool(prev.get("atk", false)),
		"spc_p": bool(cur["spc"]) and not bool(prev.get("spc", false)),
		"grb_p": bool(cur["grb"]) and not bool(prev.get("grb", false)),
		"shd_h": bool(cur["shd"]), "shd_p": bool(cur["shd"]) and not bool(prev.get("shd", false)),
		"taunt_p": bool(cur["taunt"]) and not bool(prev.get("taunt", false)),
		"start_p": bool(cur["start"]) and not bool(prev.get("start", false)),
		"back_p": bool(cur["back"]) and not bool(prev.get("back", false)),
		"lb_p": bool(cur["lb"]) and not bool(prev.get("lb", false)),
		"rb_p": bool(cur["rb"]) and not bool(prev.get("rb", false)),
	}
	var c_now := Vector2(float(cur["cx"]), float(cur["cy"])).length() > 0.55
	var c_prev := Vector2(float(prev.get("cx", 0.0)), float(prev.get("cy", 0.0))).length() > 0.55
	if c_now and not c_prev:
		# True Melee C-Stick: preserves Left-Stick air drift while firing instant Smash/Aerial!
		out["cx"] = clampf(float(cur["cx"]) * 1.25, -1.0, 1.0)
		out["cy"] = clampf(float(cur["cy"]) * 1.25, -1.0, 1.0)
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
		var mp: Vector2 = (event as InputEventMouseMotion).position
		css_hover_tile = -1
		if screen_state == "css":
			for hr in _hit_rects:
				if str(hr["act"]) == "tile" and (hr["rect"] as Rect2).has_point(mp):
					css_hover_tile = int(hr["val"])
					break
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(mb.position)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if screen_state == "css":
				if search_focused:
					if ke.keycode == KEY_ESCAPE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
						search_focused = false
					elif ke.keycode == KEY_BACKSPACE:
						if css_search.length() > 0:
							css_search = css_search.substr(0, css_search.length() - 1)
							css_page = 0
					elif ke.unicode >= 32 and ke.unicode < 127 and css_search.length() < 18:
						css_search += char(ke.unicode)
						css_page = 0
					return
				if ke.keycode == KEY_SLASH:
					search_focused = true
					audio.play_sfx("ui_move", -5.0)
				elif ke.keycode == KEY_TAB:
					team_mode = not team_mode
					audio.play_sfx("ui_ok", -6.0, 1.15)
				elif ke.keycode == KEY_I:
					items_enabled = not items_enabled
					audio.play_sfx("ui_ok", -6.0, 1.22)
			elif screen_state == "battle" and training_mode and not paused:
				if ke.keycode == KEY_H:
					show_hitboxes = not show_hitboxes
					audio.play_sfx("ui_move", -5.0)
				elif ke.keycode == KEY_T:
					dummy_mode = (dummy_mode + 1) % 4
					audio.play_sfx("ui_move", -5.0, 1.1)
				elif ke.keycode == KEY_R:
					for f in fighters:
						f.percent = 0.0
					last_combo_n = 0
					last_combo_dmg = 0.0
					audio.play_sfx("heal", -5.0)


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
				css_page = 0
				audio.play_sfx("ui_back", -5.0)
			"training_toggle":
				training_mode = not training_mode
				audio.play_sfx("ui_ok", -5.0, 1.18)
			"cat":
				css_cat = val
				css_page = 0
				audio.play_sfx("ui_move", -5.0)
			"page_prev":
				var pages := _page_count()
				css_page = (css_page - 1 + pages) % pages
				audio.play_sfx("ui_move", -5.0)
			"page_next":
				var pages := _page_count()
				css_page = (css_page + 1) % pages
				audio.play_sfx("ui_move", -5.0)
			"tile":
				_assign_tile_to_slot(active_edit_slot, val)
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
			"slot_rnd":
				slots[val]["fighter_id"] = randi() % ROSTER.count()
				slots[val]["random"] = false
				audio.play_sfx("ui_ok", -6.0, 1.2)
			"all_rnd":
				for sl in slots:
					if str(sl["kind"]) != "off":
						sl["fighter_id"] = randi() % ROSTER.count()
						sl["alt"] = randi() % 4
						sl["random"] = false
				audio.play_sfx("ui_ok", -4.0, 1.3)
			"mode_toggle":
				team_mode = not team_mode
				audio.play_sfx("ui_ok", -5.0, 1.12)
			"rule_toggle":
				var r_order := ["stock", "time", "stamina", "boss"]
				var r_idx := (r_order.find(rule_mode) + 1) % r_order.size()
				rule_mode = str(r_order[r_idx])
				audio.play_sfx("ui_ok", -4.0, 1.15)
			"items_toggle":
				items_enabled = not items_enabled
				audio.play_sfx("ui_ok", -5.0, 1.22)
			"stock_dec":
				if rule_mode == "time":
					time_mins = maxi(1, time_mins - 1)
				elif rule_mode == "stamina":
					stamina_hp = maxi(100, stamina_hp - 50)
				else:
					stock_count = maxi(1, stock_count - 1)
				audio.play_sfx("ui_move", -5.0)
			"stock_inc":
				if rule_mode == "time":
					time_mins = mini(5, time_mins + 1)
				elif rule_mode == "stamina":
					stamina_hp = mini(300, stamina_hp + 50)
				else:
					stock_count = mini(9, stock_count + 1)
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
						slots[i]["fighter_id"] = randi() % ROSTER.count()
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
			"hazards_toggle":
				hazards_on = not hazards_on
				audio.play_sfx("ui_ok", -5.0, 1.15 if hazards_on else 0.92)
			"tourney_preset":
				rule_mode = "stock"
				stock_count = 4
				items_enabled = false
				hazards_on = false
				training_mode = false
				audio.play_sfx("go", -5.0, 1.08)
			"back_css":
				go_to_css()
			"pause_resume":
				paused = false
			"pause_restart":
				start_match(selected_stage)
			"results_rematch":
				start_match(selected_stage)
		return


func _filtered_roster_indices() -> Array:
	var base_list := ROSTER.indices_for_category(css_cat)
	var q := css_search.strip_edges().to_lower()
	if q == "":
		return base_list
	var out: Array = []
	for idx in base_list:
		var f := ROSTER.by_id(int(idx))
		var hay := (str(f["name"]) + " " + str(f["tagline"]) + " " + str(f["arch_label"]) + " " + str(f["arch"])).to_lower()
		if hay.contains(q):
			out.append(int(idx))
	return out


func _assign_tile_to_slot(sl_idx: int, tile_idx: int) -> void:
	var sl: Dictionary = slots[sl_idx]
	if str(sl["kind"]) == "off":
		sl["kind"] = "cpu"
	var list := _filtered_roster_indices()
	var base := css_page * PER_PAGE
	if tile_idx == PER_PAGE:
		sl["random"] = true
		sl["fighter_id"] = randi() % ROSTER.count()
		audio.play_sfx("ui_ok", -5.0, 1.25)
	elif base + tile_idx < list.size():
		sl["random"] = false
		sl["fighter_id"] = int(list[base + tile_idx])
		audio.play_sfx("ui_ok", -5.0, 1.04)


func _page_count() -> int:
	var n := _filtered_roster_indices().size()
	return maxi(1, int(ceil(float(n) / float(PER_PAGE))))


# ========================== MAIN 60 HZ LOOP ==========================

func _physics_process(dt: float) -> void:
	css_t += dt
	match screen_state:
		"css":
			_step_css(dt)
		"stage":
			_step_stage_select(dt)
		"battle":
			_step_battle(dt)
		"results":
			_step_results(dt)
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
					audio.play_sfx("ui_ok", -4.0, 1.2)
					break


func _step_css(dt: float) -> void:
	_auto_join_controllers()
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
		css_page = 0
		audio.play_sfx("ui_move", -5.0)
	elif bool(kb_in["rb_p"]):
		css_cat = (css_cat + 1) % ROSTER.CATEGORIES.size()
		css_page = 0
		audio.play_sfx("ui_move", -5.0)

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
				css_page = 0
				audio.play_sfx("ui_move", -5.0)
			elif bool(inp["rb_p"]):
				css_cat = (css_cat + 1) % ROSTER.CATEGORIES.size()
				css_page = 0
				audio.play_sfx("ui_move", -5.0)
			elif bool(inp["grb_p"]):
				# Triangle/Y cycles costume alt palette (or team if holding shift/teams)
				slots[sidx]["alt"] = (int(slots[sidx]["alt"]) + 1) % 4
				audio.play_sfx("ui_move", -5.0, 1.22)
			elif bool(inp["spc_p"]):
				var pages := _page_count()
				css_page = (css_page + 1) % pages
				audio.play_sfx("ui_move", -5.0)
		var cd := float(_ui_cd.get(dev, 0.0)) - dt
		var mx: float = float(inp["mx"])
		var my: float = float(inp["my"])
		if cd <= 0.0 and (absf(mx) > 0.55 or absf(my) > 0.55):
			var cur: int = int(slots[sidx]["cursor"])
			if mx > 0.55:
				cur = (cur + 1) % (PER_PAGE + 1)
			elif mx < -0.55:
				cur = (cur - 1 + PER_PAGE + 1) % (PER_PAGE + 1)
			elif my > 0.55:
				cur = (cur + 7) % (PER_PAGE + 1)
			elif my < -0.55:
				cur = (cur - 7 + PER_PAGE + 1) % (PER_PAGE + 1)
			slots[sidx]["cursor"] = cur
			_assign_tile_to_slot(sidx, cur)
			cd = 0.14
		_ui_cd[dev] = maxf(0.0, cd)
		if dev >= 0 and bool(inp["jump_p"]):
			_assign_tile_to_slot(sidx, int(slots[sidx]["cursor"]))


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

	if pause_trig and game_end_t <= 0.0:
		paused = not paused
		pause_sel = 0
		audio.play_sfx("ui_ok" if paused else "ui_back", -5.0)
		return

	if paused:
		var p_my: float = float(kb_in["my"])
		var p_ok: bool = bool(kb_in["jump_p"]) or bool(kb_in["start_p"]) or bool(kb_in["atk_p"])
		for d in pad_ins.keys():
			if int(d) >= 0:
				var gi: Dictionary = pad_ins[d]
				if absf(float(gi["my"])) > 0.55:
					p_my = float(gi["my"])
				if bool(gi["jump_p"]) or bool(gi["atk_p"]):
					p_ok = true
		var pcd := float(_ui_cd.get(-88, 0.0)) - dt
		if pcd <= 0.0 and absf(p_my) > 0.55:
			pause_sel = (pause_sel + (1 if p_my > 0.0 else 5)) % 6
			audio.play_sfx("ui_move", -5.0)
			pcd = 0.16
		_ui_cd[-88] = maxf(0.0, pcd)
		if p_ok:
			match pause_sel:
				0:
					paused = false
				1:
					start_match(selected_stage)
				2:
					go_to_stage_select()
				3:
					go_to_css()
				4:
					back_to_bioslop()
				5:
					back_to_goober()
		return

	if countdown_t > 0.0:
		var prev_s := int(ceil(countdown_t))
		countdown_t -= dt
		var cur_s := int(ceil(countdown_t))
		if countdown_t <= 0.0:
			audio.play_sfx("go", -2.0)
		elif cur_s < prev_s:
			audio.play_sfx("count", -4.0, 1.0 + float(3 - cur_s) * 0.08)
		_update_camera(dt)
		return

	if game_end_t > 0.0:
		game_end_t -= dt
		if game_end_t <= 0.0:
			Engine.time_scale = 1.0
			screen_state = "results"
			audio.play_music("menu")
		return

	battle_t += dt
	shake_mag = maxf(0.0, shake_mag - dt * 42.0)
	kill_flash = maxf(0.0, kill_flash - dt)
	crowd_cd = maxf(0.0, crowd_cd - dt)
	last_launch_arc_t = maxf(0.0, last_launch_arc_t - dt)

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
		"crowd_cd": crowd_cd,
		"last_ko_msg": last_ko_msg,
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
	crowd_cd = float(ctx["crowd_cd"])
	last_ko_msg = str(ctx["last_ko_msg"])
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
		_check_victory()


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
	var cph := STAGES.great_slop_cannon_phase(stage, battle_t, hazards_on)
	if str(cph["state"]) == "fire":
		var main_r: Rect2 = stage["solids"][0]
		var beam_y := main_r.position.y + 29.0
		var beam_x := main_r.position.x - 54.0
		if float(cph["prog"]) < 0.08:
			audio.play_sfx("laser", -1.5, 0.65)
			shake_mag = maxf(shake_mag, 12.0)
		for f in fighters:
			if f.state in ["ko", "dodge", "held"] or f.invuln > 0.0:
				continue
			if f.pos.x <= beam_x and f.pos.x >= beam_x - 620.0 and absf(f.pos.y - beam_y) <= 34.0:
				f.apply_hit(null, 18.0, 260.0, 1.28, 36.0, -1.0, false, true, ctx, false, 1.0, true)
				f.invuln = maxf(f.invuln, 0.45)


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
	var kinds := ["biplane", "whale", "kraken", "xwing", "aurelion"]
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
	assists.append({
		"kind": k, "owner": owner_f.slot, "team": owner_f.team,
		"pos": start_p, "dir": owner_f.facing, "life": 4.2,
		"col": pcol, "fire_cd": 0.2, "hit_cds": {},
	})
	var label := "CAPT. BARNABY!"
	match k:
		"whale":
			label = "MOBY CLOUD!"
		"kraken":
			label = "PINCH-A-KRAKEN!"
		"xwing":
			label = "GOOBER X-WING!"
		"aurelion":
			label = "AURELION SUN-STAG!"
	vfx.append({"kind": "text", "pos": owner_f.pos + Vector2(-70.0, -48.0), "t": 0.0, "dur": 1.1, "col": pcol, "rad": 22.0, "txt": label})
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


func _step_items(dt: float, ctx: Dictionary) -> void:
	var stage: Dictionary = ctx["stage"]
	var main_r: Rect2 = stage["solids"][0]
	if items_enabled:
		item_spawn_t -= dt
		if item_spawn_t <= 0.0 and items.size() < 3:
			item_spawn_t = randf_range(5.0, 8.5)
			var kinds := ["tomato", "bat", "star", "bomb", "capsule", "slopball", "hammer", "beam_sword"]
			var k: String = str(kinds[randi() % kinds.size()])
			items.append({
				"kind": k,
				"pos": Vector2(randf_range(main_r.position.x + 50.0, main_r.end.x - 50.0), -260.0 if k != "slopball" else -60.0),
				"vel": Vector2(0.0, 60.0),
				"life": 18.0,
				"seed": randf() * TAU,
			})
	if items.is_empty():
		return

	var keep: Array = []
	for it in items:
		it["life"] = float(it["life"]) - dt
		if float(it["life"]) <= 0.0:
			continue
		var vel: Vector2 = it["vel"]
		var pos: Vector2 = it["pos"]
		if str(it["kind"]) == "slopball":
			# Floating Slop Ball weaves gracefully across the stage!
			pos.x = sin(battle_t * 0.9 + float(it["seed"])) * (main_r.size.x * 0.42)
			pos.y = -45.0 + cos(battle_t * 1.45 + float(it["seed"])) * 95.0
		else:
			vel.y = minf(vel.y + 720.0 * dt, 340.0)
			var ny := pos.y + vel.y * dt
			if pos.x > main_r.position.x and pos.x < main_r.end.x and pos.y + 14.0 <= main_r.position.y + 12.0 and ny + 14.0 >= main_r.position.y:
				ny = main_r.position.y - 14.0
				vel.y = 0.0
			pos.y = ny
		it["pos"] = pos
		it["vel"] = vel

		var picked := false
		for f in fighters:
			if f.state in ["ko", "ledge", "held"]:
				continue
			if f.pos.distance_to(pos) < 40.0:
				var kind: String = str(it["kind"])
				match kind:
					"slopball":
						f.final_ready = true
						audio.play_sfx("final_smash", -3.0, 1.15)
						vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.42, "col": Color("ffe855"), "rad": 72.0, "seed": randf() * TAU})
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-72.0, -44.0), "t": 0.0, "dur": 1.1, "col": Color("ffe855"), "rad": 22.0, "txt": "FINAL SMASH READY! [B]"})
					"capsule":
						_spawn_assist(f)
					"tomato":
						f.percent = maxf(0.0, f.percent - 35.0)
						audio.play_sfx("heal", -3.0)
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-48.0, -34.0), "t": 0.0, "dur": 0.85, "col": Color("7eff68"), "rad": 20.0, "txt": "-35% HEAL!"})
					"star":
						f.star_t = 7.0
						audio.play_sfx("item_get", -2.5, 1.15)
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-52.0, -34.0), "t": 0.0, "dur": 0.9, "col": Color("ffe838"), "rad": 22.0, "txt": "STARMAN!!"})
					"bat":
						f.held_item = "bat"
						audio.play_sfx("item_get", -3.0, 0.95)
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-60.0, -34.0), "t": 0.0, "dur": 0.9, "col": Color("ffe066"), "rad": 22.0, "txt": "HOME-RUN BAT!"})
					"hammer":
						f.hammer_t = 5.5
						audio.play_sfx("hammer", -2.0, 1.0)
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-60.0, -34.0), "t": 0.0, "dur": 1.0, "col": Color("ffd43b"), "rad": 22.0, "txt": "GOLDEN HAMMER!!"})
					"beam_sword":
						f.held_item = "beam_sword"
						audio.play_sfx("laser", -3.0, 1.35)
						vfx.append({"kind": "text", "pos": f.pos + Vector2(-60.0, -34.0), "t": 0.0, "dur": 0.9, "col": Color("7ceeff"), "rad": 22.0, "txt": "BEAM SWORD!"})
					"bomb":
						# BOB-SLOP EXPLOSION!!
						audio.play_sfx("ko", -3.5, 1.25)
						shake_mag = maxf(shake_mag, 16.0)
						vfx.append({"kind": "hit", "pos": pos, "t": 0.0, "dur": 0.45, "col": Color("ff7a28"), "rad": 95.0, "seed": randf() * TAU})
						for other in fighters:
							if other.state != "ko" and other.pos.distance_to(pos) < 115.0:
								var dx := signf(other.pos.x - pos.x) if absf(other.pos.x - pos.x) > 4.0 else 1.0
								other.apply_hit(f, 22.0, 275.0, 1.38, 62.0, dx, false, true, ctx)
				picked = true
				break
		if not picked:
			keep.append(it)
	items = keep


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
		if kind == "arc" or kind == "bomb":
			vel.y += 980.0 * dt
			p["vel"] = vel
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
					is_hit = f.pos.distance_to(pos) <= rad + 20.0 * f.scale_vis
				if is_hit:
					# Reflector OR Powershield auto-reflects projectiles at 1.45x speed!
					var ps_ref: bool = (f.state == "shield" and float(f.shield_age) <= 0.095)
					if (f.reflect_t > 0.0 or ps_ref) and kind != "thunder" and kind != "final_beam":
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
					f.apply_hit(owner_f, float(p["dmg"]), float(p["bkb"]), float(p["kbg"]), float(p["ang"]), dx, false, kind == "thunder" or kind == "final_beam", ctx, kind == "final_beam")
					if kind == "arc_fire":
						p["kind"] = "flame_pillar"
						p["vel"] = Vector2.ZERO
						p["life"] = 0.65
						p["rad"] = 24.0
						p["tick_cd"] = 0.14
						break
					if kind != "final_beam":
						hit_any = true
						break
		if not hit_any or kind == "thunder" or kind == "final_beam":
			keep.append(p)
	projs = keep


func _step_vfx(dt: float) -> void:
	var keep: Array = []
	for v in vfx:
		v["t"] = float(v["t"]) + dt
		if float(v["t"]) < float(v["dur"]):
			keep.append(v)
	vfx = keep


func _update_camera(dt: float) -> void:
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
	var target_z := 0.92
	if alive_n > 0:
		target_c = (min_p + max_p) * 0.5 + Vector2(0.0, 14.0)
		target_c.x = clampf(target_c.x, -420.0, 420.0)
		target_c.y = clampf(target_c.y, -240.0, 140.0)
		var span_x := maxf(520.0, (max_p.x - min_p.x) + 340.0)
		var span_y := maxf(340.0, (max_p.y - min_p.y) + 280.0)
		var vp := get_viewport_rect().size
		var zx := vp.x / span_x
		var zy := (vp.y * 0.82) / span_y
		target_z = clampf(minf(zx, zy), 0.58, 1.24)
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
				audio.play_sfx("final_smash", -2.0, 1.1)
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
					audio.play_sfx("final_smash", -2.0, 1.1)
					vfx.append({"kind": "text", "pos": Vector2(-95.0, -60.0), "t": 0.0, "dur": 1.6, "col": Color("ff4448"), "rad": 24.0, "txt": "SUDDEN DEATH! 300%!"})
					return
				winner_text = "DRAW GAME!"
			_trigger_game_end()


func _trigger_game_end() -> void:
	game_end_t = 1.65
	Engine.time_scale = 0.35
	audio.play_sfx("game", -1.5)


func _step_results(_dt: float) -> void:
	if search_focused:
		return
	var kb_in := _read_device(-1)
	var rematch := bool(kb_in["start_p"]) or bool(kb_in["jump_p"])
	var to_css := bool(kb_in["back_p"])
	for sl in slots:
		if str(sl["kind"]) == "human" and int(sl["device"]) >= 0:
			var gi := _read_device(int(sl["device"]))
			if bool(gi["start_p"]) or bool(gi["jump_p"]):
				rematch = true
			if bool(gi["back_p"]) or bool(gi["spc_p"]):
				to_css = true
	if rematch:
		start_match(selected_stage)
	elif to_css:
		go_to_css()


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

func _draw() -> void:
	var vp := get_viewport_rect().size
	if screen_state == "battle":
		var stage := STAGES.get_stage(selected_stage)
		STAGES.draw_backdrop(self, stage, vp, battle_t, _jumbo_feed())
		var shk := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_mag if shake_mag > 0.2 else Vector2.ZERO
		draw_set_transform(vp * 0.5 + Vector2(0.0, -34.0) + shk - cam_pos * cam_zoom, 0.0, Vector2(cam_zoom, cam_zoom))
		STAGES.draw_stage_world(self, stage, battle_t, hazards_on)
		for it in items:
			ART.draw_item(self, it, battle_t)
		for a in assists:
			ART.draw_assist(self, a, battle_t)
		if bool(boss.get("alive", false)):
			ART.draw_master_hand(self, boss, battle_t)
		for f in fighters:
			ART.draw_fighter(self, f, team_mode, training_mode and show_hitboxes)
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
		for v in vfx:
			ART.draw_vfx(self, v)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		for i in 16:
			var k := float(i) / 15.0
			draw_rect(Rect2(0.0, float(i) * (vp.y / 16.0), vp.x, vp.y / 16.0 + 1.5), Color("0d1224").lerp(Color("1c2648"), k), true)
		for i in 14:
			var x0 := fmod(float(i * 150) + css_t * 32.0, vp.x + 260.0) - 130.0
			draw_line(Vector2(x0, 0.0), Vector2(x0 - 180.0, vp.y), Color(1, 1, 1, 0.03), 18.0)


# ========================== SCREEN-SPACE UI RENDERING ==========================

func _draw_ui() -> void:
	_hit_rects.clear()
	var c := ui_canvas
	var vp := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	match screen_state:
		"css":
			_draw_css_ui(c, vp, font)
		"stage":
			_draw_stage_ui(c, vp, font)
		"battle":
			_draw_battle_hud(c, vp, font)
		"results":
			_draw_results_ui(c, vp, font)


func _btn(c: CanvasItem, font: Font, r: Rect2, label: String, bg: Color, border: Color, act: String, val: int = 0, fs: int = 16, txt_col: Color = Color.WHITE) -> void:
	c.draw_rect(r, bg, true)
	c.draw_rect(r, border, false, 2.2)
	c.draw_string(font, Vector2(r.position.x + 4.0, r.get_center().y + float(fs) * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, fs, txt_col)
	_hit_rects.append({"rect": r, "act": act, "val": val})


func _draw_css_ui(c: CanvasItem, vp: Vector2, font: Font) -> void:
	c.draw_rect(Rect2(0.0, 0.0, vp.x, 62.0), Color("10162c"), true)
	c.draw_line(Vector2(0.0, 62.0), Vector2(vp.x, 62.0), Color("ffd43b"), 3.0)
	c.draw_string(font, Vector2(18.0, 39.0), "SUPER SLOP BROS", HORIZONTAL_ALIGNMENT_LEFT, 310.0, 28, Color("ffd43b"))
	c.draw_string(font, Vector2(276.0, 37.0), "%d FIGHTERS • 8P" % ROSTER.count(), HORIZONTAL_ALIGNMENT_LEFT, 180.0, 13, Color("9ec5ff"))

	# Top rule controls (crisp right-aligned toolbar!)
	var rx := vp.x - 14.0
	var ready := _can_start_match()
	_btn(c, font, Rect2(rx - 114.0, 10.0, 114.0, 42.0), "LAB ->" if training_mode else "FIGHT! ->", Color("26b848") if ready else Color("3a4052"), Color("9bff6a") if ready else Color("606878"), "go_stage", 0, 17)
	rx -= 120.0
	_btn(c, font, Rect2(rx - 78.0, 12.0, 78.0, 38.0), "BIOSLOP", Color("2c3450"), Color("6c7ea8"), "back_bioslop", 0, 12)
	rx -= 84.0
	_btn(c, font, Rect2(rx - 82.0, 12.0, 82.0, 38.0), "TRAIN: ON" if training_mode else "TRAINING", Color("229498") if training_mode else Color("232c46"), Color("7ceeff") if training_mode else Color("586a96"), "training_toggle", 0, 11)
	rx -= 88.0
	_btn(c, font, Rect2(rx - 72.0, 12.0, 72.0, 38.0), "ALL RND", Color("6e4418"), Color("ffd43b"), "all_rnd", 0, 11, Color("ffd43b"))
	rx -= 78.0
	_btn(c, font, Rect2(rx - 82.0, 12.0, 82.0, 38.0), "8P CHAOS", Color("8a34b8"), Color("e29eff"), "preset_8p", 0, 12)
	rx -= 88.0
	_btn(c, font, Rect2(rx - 58.0, 12.0, 58.0, 38.0), "4P", Color("2b4a78"), Color("72b4ff"), "preset_4p", 0, 12)
	rx -= 64.0
	_btn(c, font, Rect2(rx - 86.0, 12.0, 86.0, 38.0), "ITEMS: ON" if items_enabled else "ITEMS: OFF", Color("c87620") if items_enabled else Color("232c46"), Color("ffe866") if items_enabled else Color("586a96"), "items_toggle", 0, 11)
	rx -= 92.0
	_btn(c, font, Rect2(rx - 24.0, 14.0, 24.0, 34.0), "+", Color("283454"), Color("7890c0"), "stock_inc", 0, 16)
	var val_lbl := "%d:00" % time_mins if rule_mode == "time" else ("%d HP" % stamina_hp if rule_mode == "stamina" else "%d STK" % stock_count)
	c.draw_rect(Rect2(rx - 90.0, 14.0, 64.0, 34.0), Color("1a223c"), true)
	c.draw_string(font, Vector2(rx - 88.0, 36.0), val_lbl, HORIZONTAL_ALIGNMENT_CENTER, 60.0, 12, Color("ffd43b"))
	_btn(c, font, Rect2(rx - 116.0, 14.0, 24.0, 34.0), "-", Color("283454"), Color("7890c0"), "stock_dec", 0, 16)
	rx -= 122.0
	var r_lbl := "STOCK"
	var r_col := Color("24548a")
	match rule_mode:
		"time":
			r_lbl = "TIME"
			r_col = Color("1f7a6c")
		"stamina":
			r_lbl = "STAMINA"
			r_col = Color("96581c")
		"boss":
			r_lbl = "BOSS RAID"
			r_col = Color("961e3c")
	_btn(c, font, Rect2(rx - 96.0, 12.0, 96.0, 38.0), r_lbl, r_col, Color("ffd43b"), "rule_toggle", 0, 12)
	rx -= 102.0
	_btn(c, font, Rect2(rx - 98.0, 12.0, 98.0, 38.0), "TEAMS" if team_mode else "FFA", Color("d84c38") if team_mode else Color("2a64b8"), Color("ffd43b"), "mode_toggle", 0, 12)

	# Category Tabs
	var tab_y := 70.0
	var grid_w := vp.x - 360.0
	var tab_w := (grid_w - 28.0) / float(ROSTER.CATEGORIES.size())
	for ci in ROSTER.CATEGORIES.size():
		var tr := Rect2(16.0 + float(ci) * tab_w, tab_y, tab_w - 4.0, 30.0)
		var sel := ci == css_cat
		_btn(c, font, tr, str(ROSTER.CATEGORIES[ci]), Color("3262c8") if sel else Color("19213c"), Color("ffd43b") if sel else Color("44527a"), "cat", ci, 12, Color.WHITE if sel else Color("b4c2e0"))

	# 28-Tile Visual Portrait Grid (with Live Search Filter!)
	var list := _filtered_roster_indices()
	var pages := _page_count()
	css_page = clampi(css_page, 0, pages - 1)
	var base := css_page * PER_PAGE

	var gx0 := 16.0
	var gy0 := 108.0
	var gh := vp.y - 310.0
	var cols := 7
	var rows := 4
	var cell_w := (grid_w - 24.0) / float(cols)
	var cell_h := (gh - 36.0) / float(rows)

	for ti in PER_PAGE + 1:
		var col_i := ti % cols
		var row_i := ti / cols
		var r := Rect2(gx0 + float(col_i) * cell_w, gy0 + float(row_i) * cell_h, cell_w - 6.0, cell_h - 6.0)
		var is_rnd := ti == PER_PAGE
		var valid := is_rnd or (base + ti < list.size())
		if not valid:
			c.draw_rect(r, Color(0.08, 0.1, 0.18, 0.5), true)
			continue
		var hovered := css_hover_tile == ti
		if is_rnd:
			c.draw_rect(r, Color("4c3416") if hovered else Color("342414"), true)
			c.draw_rect(r, Color("ffd43b"), false, 2.6)
			c.draw_string(font, Vector2(r.position.x, r.get_center().y + 4.0), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 38, Color("ffd43b"))
			c.draw_string(font, Vector2(r.position.x, r.end.y - 7.0), "RANDOM", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color.WHITE)
		else:
			var fid: int = int(list[base + ti])
			var fdata := ROSTER.by_id(fid)
			var bg: Color = (fdata["col1"] as Color).darkened(0.68)
			if hovered:
				bg = bg.lightened(0.18)
			c.draw_rect(r, bg, true)
			c.draw_rect(r, Color("ffd43b") if hovered else Color("405078"), false, 2.4 if hovered else 1.4)
			var p_rad := minf(r.size.x * 0.25, r.size.y * 0.30)
			ART.draw_portrait(c, fdata, Vector2(r.get_center().x, r.position.y + r.size.y * 0.42), p_rad)
			c.draw_rect(Rect2(r.position.x, r.end.y - 21.0, r.size.x, 21.0), Color(0.06, 0.08, 0.15, 0.82), true)
			c.draw_string(font, Vector2(r.position.x + 2.0, r.end.y - 6.0), str(fdata["name"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0, 12, Color.WHITE)

			var badge_x := r.position.x + 4.0
			for si in MAX_PLAYERS:
				var sl: Dictionary = slots[si]
				if str(sl["kind"]) != "off" and not bool(sl["random"]) and int(sl["fighter_id"]) == fid:
					var scol := ART.slot_color(si, team_mode, int(sl["team"]))
					c.draw_rect(Rect2(badge_x, r.position.y + 3.0, 24.0, 15.0), scol, true)
					c.draw_string(font, Vector2(badge_x, r.position.y + 14.0), "P%d" % (si + 1), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 10, Color("10131c"))
					badge_x += 26.0
		_hit_rects.append({"rect": r, "act": "tile", "val": ti})

	var py := gy0 + float(rows) * cell_h + 2.0
	_btn(c, font, Rect2(gx0, py, 102.0, 28.0), "< PREV", Color("222c4a"), Color("6c82b8"), "page_prev", 0, 13)
	# Live Search Box right in the bottom toolbar!
	var sbox := Rect2(gx0 + 110.0, py, 240.0, 28.0)
	c.draw_rect(sbox, Color("101830") if search_focused else Color("18223d"), true)
	c.draw_rect(sbox, Color("ffd43b") if search_focused else Color("566a9a"), false, 2.0)
	var stxt := (css_search + ("|" if int(css_t * 3.0) % 2 == 0 else "")) if (search_focused or css_search != "") else "[/] Search %d fighters..." % ROSTER.count()
	c.draw_string(font, Vector2(sbox.position.x + 8.0, py + 19.0), stxt, HORIZONTAL_ALIGNMENT_LEFT, sbox.size.x - 32.0, 13, Color.WHITE if (search_focused or css_search != "") else Color("7c8eb8"))
	_hit_rects.append({"rect": sbox, "act": "search_box", "val": 0})
	if css_search != "":
		_btn(c, font, Rect2(sbox.end.x - 24.0, py + 2.0, 22.0, 24.0), "X", Color("5a2632"), Color("ff8088"), "search_clear", 0, 12)
	c.draw_string(font, Vector2(gx0 + 362.0, py + 20.0), "PAGE %d/%d (%d shown) — Click fighter for P%d" % [css_page + 1, pages, list.size(), active_edit_slot + 1], HORIZONTAL_ALIGNMENT_LEFT, grid_w - 498.0, 13, Color("c4d4f2"))
	_btn(c, font, Rect2(gx0 + grid_w - 126.0, py, 102.0, 28.0), "NEXT >", Color("222c4a"), Color("6c82b8"), "page_next", 0, 13)

	# Right-Side Fighter Spotlight & Controls Panel
	var sp_x := vp.x - 344.0
	var sp_r := Rect2(sp_x, 70.0, 328.0, vp.y - 270.0)
	c.draw_rect(sp_r, Color("141c34"), true)
	c.draw_rect(sp_r, Color("4e6498"), false, 2.0)

	var preview_fid := int(slots[active_edit_slot]["fighter_id"])
	var preview_alt := int(slots[active_edit_slot]["alt"])
	if css_hover_tile >= 0 and css_hover_tile < PER_PAGE and base + css_hover_tile < list.size():
		preview_fid = int(list[base + css_hover_tile])
		preview_alt = 0
	var pf := ROSTER.by_id(preview_fid)
	var pcol := ART.slot_color(active_edit_slot, team_mode, int(slots[active_edit_slot]["team"]))

	c.draw_rect(Rect2(sp_r.position.x, sp_r.position.y, sp_r.size.x, 30.0), pcol, true)
	c.draw_string(font, Vector2(sp_r.position.x + 8.0, sp_r.position.y + 21.0), "EDITING SLOT P%d  •  #%03d  •  ALT %d" % [active_edit_slot + 1, preview_fid + 1, preview_alt + 1], HORIZONTAL_ALIGNMENT_LEFT, sp_r.size.x - 16.0, 13, Color("10131c"))

	ART.draw_portrait(c, pf, Vector2(sp_r.position.x + 68.0, sp_r.position.y + 92.0), 42.0, preview_alt)
	c.draw_string(font, Vector2(sp_r.position.x + 120.0, sp_r.position.y + 68.0), str(pf["name"]), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 20, Color("ffd43b"))
	c.draw_string(font, Vector2(sp_r.position.x + 120.0, sp_r.position.y + 90.0), str(pf["arch_label"]), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 13, Color("7ceeff"))
	c.draw_string(font, Vector2(sp_r.position.x + 120.0, sp_r.position.y + 112.0), str(pf["tagline"]), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 12, Color("d8e2f8"))

	var stat_y := sp_r.position.y + 144.0
	var stats := [
		["WEIGHT", clampf((float(pf["weight"]) - 60.0) / 85.0, 0.1, 1.0), Color("ff9242")],
		["SPEED", clampf((float(pf["run"]) - 280.0) / 290.0, 0.1, 1.0), Color("4ce8ff")],
		["AIR / JUMPS", clampf((float(pf["air"]) - 210.0) / 195.0 + float(int(pf["jumps"]) - 2) * 0.15, 0.1, 1.0), Color("7aff68")],
		["POWER", clampf((float(pf["dmg"]) * float(pf["kb"]) - 0.82) / 0.65, 0.1, 1.0), Color("ff4e6a")],
	]
	for st in stats:
		c.draw_string(font, Vector2(sp_r.position.x + 12.0, stat_y + 11.0), str(st[0]), HORIZONTAL_ALIGNMENT_LEFT, 86.0, 11, Color("b4c2e0"))
		var bar_r := Rect2(sp_r.position.x + 100.0, stat_y + 1.0, 212.0, 12.0)
		c.draw_rect(bar_r, Color("0b0f1c"), true)
		c.draw_rect(Rect2(bar_r.position, Vector2(bar_r.size.x * float(st[1]), bar_r.size.y)), st[2], true)
		stat_y += 20.0

	var mv_y := stat_y + 14.0
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, mv_y), "SPECIAL MOVESET", HORIZONTAL_ALIGNMENT_LEFT, 200.0, 13, Color("ffd43b"))
	mv_y += 18.0
	var mvs: Array = pf["moves"]
	var m_lbls := ["Neutral-B:", "Side-B:", "Up-B (Rec):", "Down-B:"]
	for mi in mini(4, mvs.size()):
		c.draw_string(font, Vector2(sp_r.position.x + 12.0, mv_y), m_lbls[mi], HORIZONTAL_ALIGNMENT_LEFT, 88.0, 12, Color("8da2cc"))
		c.draw_string(font, Vector2(sp_r.position.x + 96.0, mv_y), str(mvs[mi]), HORIZONTAL_ALIGNMENT_LEFT, 222.0, 12, Color.WHITE)
		mv_y += 18.0

	var ctl_y := maxf(mv_y + 10.0, sp_r.end.y - 134.0)
	c.draw_line(Vector2(sp_r.position.x + 10.0, ctl_y - 8.0), Vector2(sp_r.end.x - 10.0, ctl_y - 8.0), Color("324268"), 1.5)
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, ctl_y + 6.0), "PLAYSTATION / XBOX (UP TO 8!)", HORIZONTAL_ALIGNMENT_LEFT, 306.0, 12, Color("7ceeff"))
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, ctl_y + 23.0), "X(A): Jump • Sq(X): Attack • O(B): Special", HORIZONTAL_ALIGNMENT_LEFT, 306.0, 11, Color("dbe6ff"))
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, ctl_y + 39.0), "Tri(Y): Grab • L/R: Parry/Tech/L-Cancel/Wavedash", HORIZONTAL_ALIGNMENT_LEFT, 306.0, 11, Color("dbe6ff"))
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, ctl_y + 55.0), "R-Stick: Instant Smash/Aerial • Start: Share Stock", HORIZONTAL_ALIGNMENT_LEFT, 306.0, 11, Color("dbe6ff"))
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, ctl_y + 76.0), "KEYBOARD 1 (WASD)", HORIZONTAL_ALIGNMENT_LEFT, 300.0, 12, Color("ffd43b"))
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, ctl_y + 93.0), "Space/W: Jump • F/J: Attack • G/K: Special", HORIZONTAL_ALIGNMENT_LEFT, 306.0, 11, Color("dbe6ff"))
	c.draw_string(font, Vector2(sp_r.position.x + 12.0, ctl_y + 109.0), "H/L: Grab • Shift: Shield/Parry/Tech • T/1: Taunt", HORIZONTAL_ALIGNMENT_LEFT, 306.0, 11, Color("dbe6ff"))

	# Bottom 8 Player Slot Strip
	var sy := vp.y - 188.0
	var sh := 174.0
	var sw := (vp.x - 32.0) / float(MAX_PLAYERS)
	for i in MAX_PLAYERS:
		var sl: Dictionary = slots[i]
		var r := Rect2(16.0 + float(i) * sw, sy, sw - 8.0, sh)
		var kind := str(sl["kind"])
		var scol := ART.slot_color(i, team_mode, int(sl["team"]))
		var editing := i == active_edit_slot
		c.draw_rect(r, Color("171f38") if kind != "off" else Color("0d1120"), true)
		c.draw_rect(r, Color("ffd43b") if editing else (scol if kind != "off" else Color("2b344d")), false, 3.2 if editing else 2.0)
		_hit_rects.append({"rect": r, "act": "slot_select", "val": i})

		var hdr_r := Rect2(r.position.x, r.position.y, r.size.x, 26.0)
		var klbl := "P%d HUMAN" % (i + 1) if kind == "human" else ("P%d CPU" % (i + 1) if kind == "cpu" else "P%d + JOIN" % (i + 1))
		if kind == "human" and int(sl["device"]) >= 0:
			klbl = "P%d PAD %d" % [i + 1, int(sl["device"]) + 1]
		_btn(c, font, hdr_r, klbl, scol if kind != "off" else Color("252e45"), scol if kind != "off" else Color("4a587a"), "slot_kind", i, 12, Color("10131c") if kind != "off" else Color("98a8cc"))

		if kind == "off":
			c.draw_string(font, Vector2(r.position.x + 4.0, r.get_center().y + 2.0), "Click or press", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 12, Color("667498"))
			c.draw_string(font, Vector2(r.position.x + 4.0, r.get_center().y + 18.0), "Pad X to join", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 12, Color("667498"))
		else:
			var fdata := ROSTER.by_id(int(sl["fighter_id"]))
			if bool(sl["random"]):
				c.draw_string(font, Vector2(r.position.x, r.position.y + 78.0), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 42, Color("ffd43b"))
				c.draw_string(font, Vector2(r.position.x + 4.0, r.position.y + 114.0), "RANDOM", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 14, Color.WHITE)
			else:
				ART.draw_portrait(c, fdata, Vector2(r.get_center().x, r.position.y + 66.0), 28.0, int(sl["alt"]))
				c.draw_string(font, Vector2(r.position.x + 4.0, r.position.y + 114.0), str(fdata["name"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, 13, Color.WHITE)
			var by := r.end.y - 30.0
			var bx := r.position.x + 4.0
			if team_mode:
				var tc: Color = ART.TEAM_COLORS[int(sl["team"])]
				_btn(c, font, Rect2(bx, by, 44.0, 23.0), str(ART.TEAM_NAMES[int(sl["team"])]), tc, Color.WHITE, "slot_team", i, 10, Color("10131c"))
				bx += 47.0
			if kind == "cpu":
				_btn(c, font, Rect2(bx, by, 40.0, 23.0), "Lv%d" % int(sl["cpu_lvl"]), Color("2a3658"), Color("7ceeff"), "slot_lvl", i, 10)
				bx += 43.0
			_btn(c, font, Rect2(r.end.x - 80.0, by, 37.0, 23.0), "C%d" % (int(sl["alt"]) + 1), Color("283452"), Color("9ec5ff"), "slot_alt", i, 10, Color("dbe8ff"))
			_btn(c, font, Rect2(r.end.x - 40.0, by, 36.0, 23.0), "RND", Color("3a2d18"), Color("ffd43b"), "slot_rnd", i, 10, Color("ffd43b"))


func _draw_stage_ui(c: CanvasItem, vp: Vector2, font: Font) -> void:
	c.draw_rect(Rect2(0.0, 0.0, vp.x, 66.0), Color("10162c"), true)
	c.draw_line(Vector2(0.0, 66.0), Vector2(vp.x, 66.0), Color("ffd43b"), 3.0)
	c.draw_string(font, Vector2(24.0, 42.0), "SELECT BATTLE STAGE", HORIZONTAL_ALIGNMENT_LEFT, 460.0, 30, Color("ffd43b"))
	var is_tourney := (rule_mode == "stock" and stock_count == 4 and not items_enabled and not hazards_on)
	_btn(c, font, Rect2(vp.x - 674.0, 13.0, 164.0, 40.0), "MELEE TOURNEY!" if is_tourney else "MELEE 4-STK RULES", Color("b88618") if is_tourney else Color("283456"), Color("ffe866") if is_tourney else Color("7894c8"), "tourney_preset", 0, 13, Color("10131c") if is_tourney else Color("e8f0ff"))
	_btn(c, font, Rect2(vp.x - 498.0, 13.0, 156.0, 40.0), "HAZARDS: ON" if hazards_on else "HAZARDS: OFF", Color("26824a") if hazards_on else Color("58323e"), Color("9bff6a") if hazards_on else Color("ff9292"), "hazards_toggle", 0, 14)
	_btn(c, font, Rect2(vp.x - 330.0, 13.0, 154.0, 40.0), "? RANDOM STAGE", Color("7a34b8"), Color("ffd43b"), "stage_random", 0, 15)
	_btn(c, font, Rect2(vp.x - 162.0, 13.0, 140.0, 40.0), "< FIGHTERS", Color("2c3654"), Color("7c92c4"), "back_css", 0, 15)

	var legal_ids := ["battlefield", "fd", "fountain", "stadium", "goober"]
	var cols := 4
	var rows := 4
	var pad := 18.0
	var cw := (vp.x - pad * 2.0) / float(cols)
	var ch := (vp.y - 96.0) / float(rows)
	for i in STAGES.count():
		var st := STAGES.get_stage(i)
		var is_legal: bool = legal_ids.has(str(st["id"]))
		var r := Rect2(pad + float(i % cols) * cw + 6.0, 76.0 + float(i / cols) * ch + 5.0, cw - 12.0, ch - 10.0)
		var sel := i == stage_cursor
		c.draw_rect(r, Color("151e38"), true)
		var thumb := Rect2(r.position.x + 7.0, r.position.y + 7.0, r.size.x - 14.0, r.size.y - 54.0)
		STAGES.draw_thumbnail(c, st, thumb)
		c.draw_rect(thumb, Color("101420"), false, 2.0)
		c.draw_rect(r, Color("ffd43b") if sel else (Color("e8b838") if (is_legal and is_tourney) else Color("4a5c88")), false, 4.0 if sel else (2.6 if (is_legal and is_tourney) else 2.0))
		var tag_r := Rect2(thumb.position.x + 5.0, thumb.position.y + 5.0, 102.0, 18.0)
		c.draw_rect(tag_r, Color(0.06, 0.09, 0.16, 0.85), true)
		c.draw_string(font, Vector2(tag_r.position.x + 4.0, tag_r.position.y + 13.0), str(st["tag"]), HORIZONTAL_ALIGNMENT_CENTER, tag_r.size.x - 8.0, 10, st["accent"])
		if is_legal:
			var leg_r := Rect2(thumb.end.x - 66.0, thumb.position.y + 5.0, 61.0, 18.0)
			c.draw_rect(leg_r, Color("ffd43b") if is_tourney else Color(0.18, 0.14, 0.04, 0.88), true)
			c.draw_rect(leg_r, Color("ffd43b"), false, 1.4)
			c.draw_string(font, Vector2(leg_r.position.x + 2.0, leg_r.position.y + 13.0), "LEGAL", HORIZONTAL_ALIGNMENT_CENTER, leg_r.size.x - 4.0, 10, Color("10131c") if is_tourney else Color("ffd43b"))
		c.draw_string(font, Vector2(r.position.x + 9.0, r.end.y - 26.0), str(st["name"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 15, Color("ffd43b") if sel else Color.WHITE)
		c.draw_string(font, Vector2(r.position.x + 9.0, r.end.y - 9.0), str(st["subtitle"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, 11, Color("b4c8ec"))
		_hit_rects.append({"rect": r, "act": "stage_pick", "val": i})


func _draw_battle_hud(c: CanvasItem, vp: Vector2, font: Font) -> void:
	# Crimson Kill-Spark Edge Flash!!
	if kill_flash > 0.0:
		var ka := clampf(kill_flash / 0.24, 0.0, 1.0)
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.95, 0.08, 0.14, ka * 0.28), true)
		c.draw_rect(Rect2(6.0, 6.0, vp.x - 12.0, vp.y - 12.0), Color(1.0, 0.25, 0.25, ka * 0.85), false, 12.0)

	# Blast-Zone Danger Edge Pulse when any launched fighter nears KO territory!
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

	# Offscreen Magnifying Glass Indicators (with direction pointer & live %)
	for f in fighters:
		if f.state == "ko":
			continue
		var scr: Vector2 = vp * 0.5 + Vector2(0.0, -34.0) + (f.pos - cam_pos) * cam_zoom
		if scr.x < 16.0 or scr.x > vp.x - 16.0 or scr.y < 16.0 or scr.y > vp.y - 125.0:
			var edge := Vector2(clampf(scr.x, 42.0, vp.x - 42.0), clampf(scr.y, 44.0, vp.y - 148.0))
			var pcol := ART.slot_color(f.slot, team_mode, f.team)
			var odir := (scr - edge).normalized() if scr.distance_to(edge) > 1.0 else Vector2.UP
			var operp := Vector2(-odir.y, odir.x)
			c.draw_colored_polygon(PackedVector2Array([
				edge + odir * 40.0, edge + odir * 25.0 + operp * 11.0, edge + odir * 25.0 - operp * 11.0
			]), pcol)
			c.draw_circle(edge, 28.0, Color(0.08, 0.1, 0.18, 0.88))
			c.draw_arc(edge, 28.0, 0.0, TAU, 20, pcol, 3.5)
			ART.draw_portrait(c, f.data, edge, 19.0, int(f.alt_idx))
			c.draw_rect(Rect2(edge.x - 24.0, edge.y + 22.0, 48.0, 16.0), Color(0.06, 0.08, 0.14, 0.9), true)
			c.draw_string(font, Vector2(edge.x - 24.0, edge.y + 34.0), "%d%%" % int(f.percent), HORIZONTAL_ALIGNMENT_CENTER, 48.0, 11, Color("ffd43b") if f.percent < 100.0 else Color("ff4448"))

	# Top-Left Training Lab Frame-Data, Stale Queue & Combo Telemetry Overlay!
	if training_mode:
		var d_lbls := ["STAND", "JUMP", "EVADE", "FIGHT"]
		var tr := Rect2(14.0, 10.0, 355.0, 158.0)
		c.draw_rect(tr, Color(0.06, 0.09, 0.18, 0.86), true)
		c.draw_rect(tr, Color("68e8ff"), false, 2.0)
		c.draw_string(font, Vector2(24.0, 29.0), "MELEE TRAINING LAB  •  FRAME DATA & DI", HORIZONTAL_ALIGNMENT_LEFT, 335.0, 12, Color("68e8ff"))
		c.draw_string(font, Vector2(24.0, 50.0), "COMBO: %d HIT  |  DMG: %.1f%%  |  %d px/s" % [last_combo_n, last_combo_dmg, int(last_launch_spd)], HORIZONTAL_ALIGNMENT_LEFT, 335.0, 13, Color("ffd43b"))
		var p1_f = fighters[0] if not fighters.is_empty() else null
		if p1_f != null:
			var lmi: Dictionary = p1_f.last_move_info
			if not lmi.is_empty():
				var st_m: float = float(lmi.get("stale", 1.0))
				var f_lbl := "FRESH %.2fx" % st_m if st_m >= 1.0 else "STALE %.2fx" % st_m
				c.draw_string(font, Vector2(24.0, 72.0), "MOVE: %s  |  ST %df  ACT %df  LAG %df" % [str(lmi["name"]), int(lmi["startup"]), int(lmi["active"]), int(lmi["endlag"])], HORIZONTAL_ALIGNMENT_LEFT, 335.0, 12, Color.WHITE)
				c.draw_string(font, Vector2(24.0, 92.0), "POWER: %.1f%%  (%s)" % [float(lmi["dmg"]), f_lbl], HORIZONTAL_ALIGNMENT_LEFT, 335.0, 12, Color("9bff6a") if st_m >= 1.0 else Color("ff9c54"))
			else:
				c.draw_string(font, Vector2(24.0, 72.0), "MOVE: —  (Perform any move for Frame Data)", HORIZONTAL_ALIGNMENT_LEFT, 335.0, 12, Color("9ab0d8"))
				c.draw_string(font, Vector2(24.0, 92.0), "DI ARC: Gold = No DI  •  Cyan = Max DI Cone", HORIZONTAL_ALIGNMENT_LEFT, 335.0, 11, Color("7ceeff"))
			c.draw_string(font, Vector2(24.0, 114.0), "TECH: WD %d  •  L-CAN %d  •  TECH %d  •  PARRY %d" % [int(p1_f.wavedashes_landed), int(p1_f.lcancels_landed), int(p1_f.techs_landed), int(p1_f.parries_landed)], HORIZONTAL_ALIGNMENT_LEFT, 335.0, 11, Color("d8c4ff"))
		c.draw_string(font, Vector2(24.0, 136.0), "[H] Hitboxes: %s   [T] CPU: %s" % ["ON" if show_hitboxes else "OFF", d_lbls[dummy_mode]], HORIZONTAL_ALIGNMENT_LEFT, 335.0, 12, Color("a6e8b0"))
		c.draw_string(font, Vector2(24.0, 155.0), "[R] Reset Damage to 0%  •  Shield+Diag = Wavedash", HORIZONTAL_ALIGNMENT_LEFT, 335.0, 11, Color("b8c8e8"))

	# Top-Center Master Slop Hand Boss Raid Health Bar!
	if rule_mode == "boss" and not training_mode and not boss.is_empty():
		var bw := 480.0
		var bx := (vp.x - bw) * 0.5
		var bhp := maxf(0.0, float(boss.get("hp", 0.0)))
		var bmax := maxf(1.0, float(boss.get("max_hp", 1.0)))
		var bfrac := clampf(bhp / bmax, 0.0, 1.0)
		var bph := int(boss.get("phase", 1))
		c.draw_rect(Rect2(bx - 12.0, 8.0, bw + 24.0, 50.0), Color(0.08, 0.06, 0.14, 0.88), true)
		c.draw_rect(Rect2(bx - 12.0, 8.0, bw + 24.0, 50.0), Color("ff3254") if bph == 2 else Color("ffd43b"), false, 2.5)
		var btitle := "MASTER SLOP HAND — PHASE 2 ENRAGED!!" if bph == 2 else "MASTER SLOP HAND — CO-OP BOSS RAID"
		c.draw_string(font, Vector2(bx, 25.0), btitle, HORIZONTAL_ALIGNMENT_LEFT, bw - 100.0, 13, Color("ff6478") if bph == 2 else Color("ffd43b"))
		c.draw_string(font, Vector2(bx, 25.0), "%d / %d HP" % [int(ceil(bhp)), int(bmax)], HORIZONTAL_ALIGNMENT_RIGHT, bw, 13, Color.WHITE)
		c.draw_rect(Rect2(bx, 32.0, bw, 16.0), Color("1a1428"), true)
		var bfill_col := Color("ff2e55") if bph == 2 else Color("b844ff").lerp(Color("ff6e40"), 1.0 - bfrac)
		c.draw_rect(Rect2(bx, 32.0, bw * bfrac, 16.0), bfill_col, true)
		c.draw_line(Vector2(bx + bw * 0.5, 30.0), Vector2(bx + bw * 0.5, 50.0), Color("ffd43b"), 2.2)

	# Top-Right Match Info Pill
	var stage := STAGES.get_stage(selected_stage)
	var clock_s := ""
	var clock_col := Color("dce8ff")
	if rule_mode == "time" and not training_mode and not sudden_death:
		var rem := maxf(0.0, float(time_mins * 60) - battle_t)
		clock_s = "%02d:%02d LEFT" % [int(rem) / 60, int(rem) % 60]
		if rem <= 15.0:
			clock_col = Color("ff5858") if int(battle_t * 6.0) % 2 == 0 else Color("ffe866")
	else:
		clock_s = "%02d:%02d" % [int(battle_t) / 60, int(battle_t) % 60]
	var mode_tag := "BOSS RAID • " if (rule_mode == "boss" and not training_mode) else ("STAMINA • " if (rule_mode == "stamina" and not training_mode) else ("TIME • " if (rule_mode == "time" and not training_mode) else ""))
	var info_s := "%s  •  %s%s  •  %s[ESC] Pause" % [str(stage["name"]), mode_tag, clock_s, "ITEMS • " if items_enabled else ""]
	c.draw_rect(Rect2(vp.x - 492.0, 10.0, 480.0, 28.0), Color(0.06, 0.08, 0.16, 0.76), true)
	c.draw_string(font, Vector2(vp.x - 484.0, 29.0), info_s, HORIZONTAL_ALIGNMENT_RIGHT, 464.0, 12, clock_col)

	# Bottom 2..8 Player Smash Stock & % Damage HUD
	var n: int = maxi(1, fighters.size())
	var card_w := minf(245.0, (vp.x - 28.0) / float(n) - 8.0)
	var total_w := float(n) * (card_w + 8.0) - 8.0
	var x0 := (vp.x - total_w) * 0.5
	var y0 := vp.y - 104.0
	var card_h := 92.0

	for idx in fighters.size():
		var f = fighters[idx]
		var r := Rect2(x0 + float(idx) * (card_w + 8.0), y0, card_w, card_h)
		var pcol := ART.slot_color(f.slot, team_mode, f.team)
		var jolt := Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)) if f.hit_flash > 0.0 else Vector2.ZERO
		var dr := Rect2(r.position + jolt, r.size)
		var danger_pulse: bool = (int(f.stocks) > 0 and float(f.percent) >= 120.0 and rule_mode != "stamina")
		c.draw_rect(Rect2(dr.position + Vector2(3.0, 4.0), dr.size), Color(0, 0, 0, 0.42), true)
		c.draw_rect(dr, Color(0.08, 0.11, 0.2, 0.90) if f.stocks > 0 else Color(0.06, 0.07, 0.12, 0.62), true)
		c.draw_rect(Rect2(dr.position.x, dr.position.y + 6.0, dr.size.x, 18.0), Color(1, 1, 1, 0.05), true)
		var b_col := Color("ff3238") if (danger_pulse and int(battle_t * 10.0) % 2 == 0) else (pcol if f.stocks > 0 else Color("3a4258"))
		c.draw_rect(dr, b_col, false, 3.2 if danger_pulse else 2.8)
		c.draw_rect(Rect2(dr.position.x, dr.position.y, dr.size.x, 6.0), pcol, true)

		var pr := minf(24.0, card_w * 0.16)
		ART.draw_portrait(c, f.data, Vector2(dr.position.x + pr + 10.0, dr.position.y + 42.0), pr, int(f.alt_idx))
		# Live True-Combo Badge floating cleanly above the attacker's card!
		if int(f.active_combo_n) >= 2 and float(f.active_combo_t) > 0.0:
			var ca := clampf(float(f.active_combo_t) * 2.5, 0.0, 1.0)
			var cbr := Rect2(dr.position.x + 8.0, dr.position.y - 26.0, dr.size.x - 16.0, 22.0)
			c.draw_rect(cbr, Color(0.08, 0.1, 0.18, 0.88 * ca), true)
			c.draw_rect(cbr, Color(1.0, 0.84, 0.24, ca), false, 2.0)
			c.draw_string(font, Vector2(cbr.position.x + 4.0, cbr.position.y + 16.0), "%d HIT COMBO!  •  %d%%" % [int(f.active_combo_n), int(round(float(f.active_combo_dmg)))], HORIZONTAL_ALIGNMENT_CENTER, cbr.size.x - 8.0, 12, Color(1.0, 0.9, 0.35, ca))

		var tag := ("P%d" % (f.slot + 1)) if not f.is_cpu else ("C%d" % (f.slot + 1))
		c.draw_string(font, Vector2(dr.position.x + 8.0, dr.end.y - 10.0), "%s  %s" % [tag, str(f.data["name"])], HORIZONTAL_ALIGNMENT_LEFT, dr.size.x - 14.0, 12 if n <= 6 else 10, Color("e6eeff"))

		var pct_col := Color.WHITE
		if f.percent >= 135.0:
			pct_col = Color("ff3238")
		elif f.percent >= 90.0:
			pct_col = Color("ff8a26")
		elif f.percent >= 45.0:
			pct_col = Color("ffe055")
		var pct_fs := 34 if n <= 5 else (28 if n <= 6 else 24)
		if f.stocks > 0:
			if rule_mode == "stamina" and not training_mode:
				var hp_f := clampf(float(f.hp) / maxf(1.0, float(f.max_hp)), 0.0, 1.0)
				var hp_col := Color("6eff72") if hp_f > 0.5 else (Color("ffe055") if hp_f > 0.25 else Color("ff3842"))
				c.draw_string(font, Vector2(dr.position.x + pr * 2.0 + 10.0, dr.position.y + 40.0), "%d HP" % int(ceil(float(f.hp))), HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 20.0, 26 if n <= 6 else 20, hp_col)
				var hbx := dr.position.x + pr * 2.0 + 16.0
				var hbw := dr.size.x - pr * 2.0 - 26.0
				c.draw_rect(Rect2(hbx, dr.position.y + 47.0, hbw, 8.0), Color("161c2e"), true)
				c.draw_rect(Rect2(hbx, dr.position.y + 47.0, hbw * hp_f, 8.0), hp_col, true)
			else:
				var pct_str := "%d%%" % int(f.percent)
				c.draw_string(font, Vector2(dr.position.x + pr * 2.0 + 12.0, dr.position.y + 50.0), pct_str, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 20.0, pct_fs, Color(0, 0, 0, 0.78))
				c.draw_string(font, Vector2(dr.position.x + pr * 2.0 + 10.0, dr.position.y + 48.0), pct_str, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 20.0, pct_fs, pct_col)
		else:
			var out_lbl := "START: SHARE" if (team_mode and not f.is_cpu) else "OUT"
			c.draw_string(font, Vector2(dr.position.x + pr * 2.0 + 10.0, dr.position.y + 46.0), out_lbl, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 20.0, 14 if team_mode else 22, Color("9ec5ff") if team_mode else Color("7c869e"))

		var dot_x := dr.position.x + pr * 2.0 + 20.0
		var dot_y := dr.position.y + 66.0
		if rule_mode == "time" and not training_mode and not sudden_death:
			var sc_val: int = int(f.kos) - int(f.falls)
			c.draw_string(font, Vector2(dr.position.x + pr * 2.0 + 12.0, dot_y + 4.0), "SCORE: %+d" % sc_val, HORIZONTAL_ALIGNMENT_RIGHT, dr.size.x - pr * 2.0 - 22.0, 13, Color("ffd43b") if sc_val >= 0 else Color("ff7a7a"))
		else:
			# Authentic Melee Mini Fighter-Head Stock Icons!!
			var max_icons := 5 if n <= 4 else 4
			if f.stocks <= max_icons:
				var spacing := 18.0 if n <= 4 else 15.0
				var icon_r := 7.6 if n <= 4 else 6.4
				for si in f.stocks:
					ART.draw_portrait(c, f.data, Vector2(dot_x + float(si) * spacing, dot_y - 1.0), icon_r, int(f.alt_idx))
			else:
				ART.draw_portrait(c, f.data, Vector2(dot_x + 2.0, dot_y - 1.0), 7.6, int(f.alt_idx))
				c.draw_string(font, Vector2(dot_x + 15.0, dot_y + 4.0), "x%d" % f.stocks, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 13, Color("ffd43b"))

	if countdown_t > 0.0:
		var cd_s := str(int(ceil(countdown_t))) if countdown_t > 0.35 else "GO!!"
		c.draw_string(font, Vector2(4.0, vp.y * 0.45 + 4.0), cd_s, HORIZONTAL_ALIGNMENT_CENTER, vp.x, 92, Color("10131c"))
		c.draw_string(font, Vector2(0.0, vp.y * 0.45), cd_s, HORIZONTAL_ALIGNMENT_CENTER, vp.x, 92, Color("ffd43b"))
	elif game_end_t > 0.0:
		c.draw_string(font, Vector2(4.0, vp.y * 0.46 + 4.0), "GAME!", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 108, Color("10131c"))
		c.draw_string(font, Vector2(0.0, vp.y * 0.46), "GAME!", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 108, Color("ff5c5c"))

	if paused:
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.04, 0.06, 0.12, 0.78), true)
		var pw := 440.0
		var ph := 410.0
		var pr := Rect2((vp.x - pw) * 0.5, (vp.y - ph) * 0.5, pw, ph)
		c.draw_rect(pr, Color("141c34"), true)
		c.draw_rect(pr, Color("ffd43b"), false, 3.0)
		c.draw_string(font, Vector2(pr.position.x, pr.position.y + 42.0), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, pw, 32, Color("ffd43b"))
		var p_btns := [
			["RESUME MATCH", "pause_resume", Color("269e46")],
			["RESTART MATCH", "pause_restart", Color("2a569e")],
			["CHANGE STAGE", "go_stage", Color("2c4474")],
			["CHARACTER SELECT (%d FIGHTERS)" % ROSTER.count(), "back_css", Color("3a326e")],
			["BACK TO BIOSLOP", "back_bioslop", Color("4a323e")],
			["BACK TO GOOBER LAGOON", "back_goober", Color("3a2c2e")],
		]
		var by := pr.position.y + 68.0
		for pi in p_btns.size():
			var pb: Array = p_btns[pi]
			var sel := pi == pause_sel
			_btn(c, font, Rect2(pr.position.x + 36.0, by, pw - 72.0, 44.0), ("> " + str(pb[0]) + " <") if sel else str(pb[0]), (pb[2] as Color).lightened(0.15) if sel else pb[2], Color.WHITE if sel else Color("ffd43b"), str(pb[1]), 0, 16)
			by += 52.0


func _draw_results_ui(c: CanvasItem, vp: Vector2, font: Font) -> void:
	c.draw_string(font, Vector2(4.0, 74.0), winner_text, HORIZONTAL_ALIGNMENT_CENTER, vp.x, 46, Color("10131c"))
	c.draw_string(font, Vector2(0.0, 70.0), winner_text, HORIZONTAL_ALIGNMENT_CENTER, vp.x, 46, Color("ffd43b"))

	# Animated bouncing victorious portraits on golden podium pedestals!
	var wn: int = maxi(1, winner_slots.size())
	for wi in winner_slots.size():
		var wslot: int = int(winner_slots[wi])
		for f in fighters:
			if f.slot == wslot:
				var cx := vp.x * 0.5 + (float(wi) - float(wn - 1) * 0.5) * 145.0
				var hop := absf(sin(css_t * 4.5 + float(wi) * 0.8)) * 10.0
				c.draw_rect(Rect2(cx - 46.0, 206.0, 92.0, 22.0), Color("b88824"), true)
				c.draw_rect(Rect2(cx - 46.0, 206.0, 92.0, 6.0), Color("ffe466"), true)
				c.draw_circle(Vector2(cx, 162.0 - hop), 54.0, Color(1.0, 0.85, 0.3, 0.22))
				ART.draw_portrait(c, f.data, Vector2(cx, 162.0 - hop), 44.0, int(f.alt_idx))

	# Fun Match Awards Strip!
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
			["MELEE TECH MASTER", tech_str, Color("b884ff")],
		]
		var aw := minf(980.0, vp.x - 80.0)
		var ax0 := (vp.x - aw) * 0.5
		var card_aw := (aw - 24.0) / 4.0
		for ai in 4:
			var ar := Rect2(ax0 + float(ai) * (card_aw + 8.0), 238.0, card_aw, 46.0)
			c.draw_rect(ar, Color("141c34"), true)
			c.draw_rect(ar, awards[ai][2], false, 2.0)
			c.draw_string(font, Vector2(ar.position.x + 6.0, ar.position.y + 17.0), str(awards[ai][0]), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x - 12.0, 11, awards[ai][2])
			c.draw_string(font, Vector2(ar.position.x + 6.0, ar.position.y + 37.0), str(awards[ai][1]), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x - 12.0, 13, Color.WHITE)

	# Full Match Stats Table
	var tw := minf(980.0, vp.x - 80.0)
	var tx := (vp.x - tw) * 0.5
	var ty := 296.0
	c.draw_rect(Rect2(tx, ty, tw, 32.0), Color("1e2c52"), true)
	c.draw_string(font, Vector2(tx + 18.0, ty + 22.0), "PLAYER", HORIZONTAL_ALIGNMENT_LEFT, 100.0, 14, Color("ffd43b"))
	c.draw_string(font, Vector2(tx + 122.0, ty + 22.0), "FIGHTER", HORIZONTAL_ALIGNMENT_LEFT, 230.0, 14, Color("ffd43b"))
	c.draw_string(font, Vector2(tx + 365.0, ty + 22.0), "STOCKS", HORIZONTAL_ALIGNMENT_CENTER, 85.0, 14, Color("ffd43b"))
	c.draw_string(font, Vector2(tx + 460.0, ty + 22.0), "KOs", HORIZONTAL_ALIGNMENT_CENTER, 65.0, 14, Color("ffd43b"))
	c.draw_string(font, Vector2(tx + 535.0, ty + 22.0), "FALLS", HORIZONTAL_ALIGNMENT_CENTER, 65.0, 14, Color("ffd43b"))
	c.draw_string(font, Vector2(tx + 610.0, ty + 22.0), "COMBO", HORIZONTAL_ALIGNMENT_CENTER, 85.0, 14, Color("ffd43b"))
	c.draw_string(font, Vector2(tx + 705.0, ty + 22.0), "TECH / PARRY", HORIZONTAL_ALIGNMENT_CENTER, 125.0, 14, Color("ffd43b"))
	c.draw_string(font, Vector2(tx + 840.0, ty + 22.0), "DAMAGE", HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 14, Color("ffd43b"))

	var sorted_f: Array = fighters.duplicate()
	sorted_f.sort_custom(func(a, b) -> bool:
		if a.stocks != b.stocks:
			return a.stocks > b.stocks
		if a.kos != b.kos:
			return a.kos > b.kos
		return a.dmg_dealt > b.dmg_dealt
	)
	var ry := ty + 36.0
	var row_h := minf(44.0, (vp.y - 432.0) / float(maxi(1, sorted_f.size())))
	for idx in sorted_f.size():
		var f = sorted_f[idx]
		var pcol := ART.slot_color(f.slot, team_mode, f.team)
		c.draw_rect(Rect2(tx, ry, tw, row_h - 4.0), Color("141c34") if idx % 2 == 0 else Color("192340"), true)
		c.draw_rect(Rect2(tx, ry, 8.0, row_h - 4.0), pcol, true)
		var tag := ("P%d" % (f.slot + 1)) if not f.is_cpu else ("CPU %d" % (f.slot + 1))
		var tech_tot: int = int(f.parries_landed) + int(f.techs_landed) + int(f.lcancels_landed) + int(f.wavedashes_landed) + int(f.spikes_landed)
		c.draw_string(font, Vector2(tx + 18.0, ry + row_h * 0.62), tag, HORIZONTAL_ALIGNMENT_LEFT, 96.0, 15, pcol)
		c.draw_string(font, Vector2(tx + 122.0, ry + row_h * 0.62), str(f.data["name"]), HORIZONTAL_ALIGNMENT_LEFT, 235.0, 15, Color.WHITE)
		c.draw_string(font, Vector2(tx + 365.0, ry + row_h * 0.62), str(f.stocks), HORIZONTAL_ALIGNMENT_CENTER, 85.0, 15, Color("9bff6a") if f.stocks > 0 else Color("8a94ac"))
		c.draw_string(font, Vector2(tx + 460.0, ry + row_h * 0.62), str(f.kos), HORIZONTAL_ALIGNMENT_CENTER, 65.0, 15, Color("ffd43b"))
		c.draw_string(font, Vector2(tx + 535.0, ry + row_h * 0.62), str(f.falls), HORIZONTAL_ALIGNMENT_CENTER, 65.0, 15, Color("ff8080"))
		c.draw_string(font, Vector2(tx + 610.0, ry + row_h * 0.62), "%d HIT" % f.max_combo, HORIZONTAL_ALIGNMENT_CENTER, 85.0, 15, Color("c8a4ff"))
		c.draw_string(font, Vector2(tx + 705.0, ry + row_h * 0.62), "%d (%dP)" % [tech_tot, int(f.parries_landed)], HORIZONTAL_ALIGNMENT_CENTER, 125.0, 14, Color("9bffea"))
		c.draw_string(font, Vector2(tx + 840.0, ry + row_h * 0.62), "%d%%" % int(f.dmg_dealt), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 15, Color("7ceeff"))
		ry += row_h

	var by := vp.y - 74.0
	var bw := 210.0
	var bx0 := (vp.x - (bw * 4.0 + 48.0)) * 0.5
	_btn(c, font, Rect2(bx0, by, bw, 46.0), "REMATCH!", Color("26a846"), Color("9bff6a"), "results_rematch", 0, 18)
	_btn(c, font, Rect2(bx0 + bw + 16.0, by, bw, 46.0), "CHANGE STAGE", Color("2856a2"), Color("7ceeff"), "go_stage", 0, 16)
	_btn(c, font, Rect2(bx0 + (bw + 16.0) * 2.0, by, bw, 46.0), "FIGHTERS (%d)" % ROSTER.count(), Color("5634a2"), Color("d8a4ff"), "back_css", 0, 16)
	_btn(c, font, Rect2(bx0 + (bw + 16.0) * 3.0, by, bw, 46.0), "BACK TO BIOSLOP", Color("4a2e38"), Color("ff9292"), "back_bioslop", 0, 16)
