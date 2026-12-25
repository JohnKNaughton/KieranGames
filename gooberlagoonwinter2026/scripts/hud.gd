extends CanvasLayer
## Everything on screen: health gems, stamina wheel, counters, item slot,
## context prompts, dialog, toasts, title cards, item fanfare, tips, boss bar,
## reticles, telescope, pause menu (tabs), sea chart, title screen, credits.
##
## Public API (safe for other scripts):
##   set_prompt(text)            context action pill ("" hides)
##   toast(text, dur)            short message under the objective
##   banner(text, sub="")        island / area title card
##   fanfare(title, sub)         item-get ribbon (run_dialog shows it for "★ ..." speakers)
##   tip(id, text, done=[])      one-time onboarding hint, remembered in settings.cfg
##   boss_bar(name, frac)        boss health bar; boss_bar("") hides it
##   saved()                     flash the "Saved" badge
##   set_timer(text), fade(to, dur), run_dialog(lines), run_choice(...)

signal advanced
signal chosen(idx: int)

const UI := preload("res://scripts/ui_kit.gd")
const W := preload("res://scripts/ui_widgets.gd")
const STORY := preload("res://scripts/story.gd")
const CITADEL_POS := Vector3(160, 0, 160)

const TABS := ["items", "chart", "journal", "settings", "controls", "coop", "photos", "system"]
const TAB_NAMES := ["Items", "Sea Chart", "Journal", "Settings", "Controls", "Co-op", "Photos", "System"]
const SETTING_ROWS := ["#Sound", "master_vol", "music_vol", "sfx_vol", "voice_vol", "ambience_vol",
	"#Camera", "mouse_sens", "pad_cam_speed", "invert_x", "invert_y",
	"#Game", "text_speed", "text_size", "glyphs", "rumble", "tips",
	"#Display", "gfx", "dyn_res", "ui_scale", "fullscreen", "vsync", "show_fps", "@reset_tips"]
const SPEAKER_COLORS := {
	"Old Rudder": Color("e0a060"), "Squall": Color("f4f4f4"), "Rook": Color("8fc4ff"),
	"Wren": Color("7ee0c0"), "Grandma Oona": Color("d0a8ff"),
}
const TEXT_SPEEDS := ["slow", "normal", "fast", "instant"]
const GLYPH_MODES := ["auto", "playstation", "xbox", "nintendo", "ps5", "keyboard"]

var font: Font
var root: Control
var gem_bar: Control
var hud_layer: Control
var menu_dim: ColorRect
var fps_label: Label
var bar_top: ColorRect
var bar_bot: ColorRect
var _cine_k := 0.0
var counters_box: Control
var sail_gauge: Control
var stamina_bar: Control
var spur_bar: Control
var item_slot: Control
var glass_label: Label
var arrow_label: Label
var bomb_label: Label
var glass_icon: Control
var arrow_box: Control
var bomb_box: Control
var slot_label: Label
var objective_label: Label
var prompt_label: Label
var prompt_pill: Control
var toast_label: Label
var toast_glyph: Control
var banner_label: Label
var banner_sub: Label
var banner_card: Control
var banner_block := false        # leviathan_edge.gd: no island title cards mid-toss
var _banner_tw: Tween            # the running title card fade (a new banner() replaces it)
var banner_deco: Control
var timer_label: Label
var hint_label: Label
var hint_row: Control
var crosshair: Control
var scope: Control
var dialog_panel: PanelContainer
var name_tag: PanelContainer
var name_label: Label
var text_label: Label
var choice_box: VBoxContainer
var adv_arrow: Control
var fade_rect: ColorRect
var menu: Control
var menu_list: VBoxContainer
var menu_desc: Control
var map_view: Control
var menu_chart: Control          # the pause menu's chart tab (MapView)
var title: Control
var boss_ui: Control
var save_badge: Control
var fanfare_panel: PanelContainer
var fanfare_title: Label
var fanfare_sub: Label
var fanfare_icon: Control
var tip_panel: PanelContainer
var tip_label: Control

var dialog_active := false
var dialog_opened := 0.0
var choosing := false
var choice_idx := 0
var choice_count := 0
var choice_rows: Array = []
var speaker := ""
var type_pos := 0.0
var line_done_t := 0.0
var toast_t := 0.0
var menu_open := false
var map_open := false
var title_open := true
var menu_idx := 0
var menu_entries: Array = []
var lock_marker: Control
var settings_open := false
var set_idx := 1
var save_label: Label
var save_flash := 0.0
var _last_autosave_t := 0.0
var obj_arrow: Control

# pause menu
var tab := 0
var tab_bar: HBoxContainer
var tab_cells: Array = []
var menu_content: Control
var menu_footer: Control
var setting_rows: Array = []
var setting_info: Label
var setting_scroll: ScrollContainer
var sys_idx := 0
var sys_confirm := false
var sys_quit_kind := "desktop"

# title
var title_art: Control
var title_menu: VBoxContainer
var title_footer: Control
var title_pad: Label
var title_prompt: Control
var skip_hint: Control
var title_panel: PanelContainer
var title_info_panel: PanelContainer
var title_info_name: Label
var title_info_meta: Label
var title_info_desc: Label
var title_info_updated: Label
var title_info_previews: Array = []
var title_load_wheel: Control
var _preview_tex_cache: Dictionary = {}
var _game_meta_cache: Dictionary = {}
var title_settings_list: VBoxContainer
var credits_clip: Control
var credits_label: Label
var title_state := "main"     # main | goober | runs | johnbox | settings | credits | confirm_new
var title_runs: Array = []    # Game.recent_runs() as listed on the Load Runs screen
var johnbox: Control          # johnbox.gd, built the first time it is opened
var title_idx := 0
var title_entries: Array = []
var _goober_menu_inited := false
var _title_live := false
var _title_t0 := 0.0
var _title_click_frame := -100
var _saved_tod := -1.0
var _starting := false
var _boot_tw: Tween

# counters / boss / tips
var glass_shown := -1.0
var _glass_tick := 0.0
var boss_name := ""
var boss_frac := 1.0
var _boss_auto := false
var _boss_scan := 0.0
var _tip_cur := {}
var _tip_t := 0.0
var _tip_queue: Array = []
var _tip_cd := 3.0
var _tip_scan := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	Game.hud = self
	font = UI.font()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 22
	root.theme = th
	add_child(root)
	_build()
	add_child(preload("res://scripts/photo_mode.gd").new())   # photo agent: Photo Mode (P / Photos tab)
	Game.stats_changed.connect(_refresh)
	Game.objective_changed.connect(func(t): objective_label.text = ("◆ " + t) if t != "" else "")
	_refresh()
	get_tree().paused = true
	get_tree().create_timer(0.3, true).timeout.connect(Game.apply_gfx)
	if Game.pending_continue:
		fade_rect.color.a = 1.0
		title.visible = false
		call_deferred("_resume_from_save")
	else:
		_open_title()


func _exit_tree() -> void:
	for pv in title_info_previews:
		if is_instance_valid(pv):
			pv.tex = null
	_preview_tex_cache.clear()


## Right click = back, but only inside menus (in play it aims the bow).
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_title_click_frame = Engine.get_process_frames()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if menu_open or map_open or (title_open and title_state != "logo"):
			Game._press_ms["cancel"] = Time.get_ticks_msec()
			Game._press_frame["cancel"] = Engine.get_physics_frames()


func _label(text: String, size: int, color: Color = Color.WHITE, outline: int = 8) -> Label:
	return UI.label(text, size, color, outline)


func _anchor(c: Control, ax: float, ay: float, ox: float, oy: float, w: float, h: float) -> void:
	UI.anchor(c, ax, ay, ox, oy, w, h)


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	return UI.panel(bg, border, 18, 4, 26)


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _build() -> void:
	# --- top left: health gems, horse spurs
	gem_bar = W.GemBar.new()
	gem_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(gem_bar, 0, 0, 22, 14, 440, 96)
	root.add_child(gem_bar)
	spur_bar = W.SpurBar.new()
	spur_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(spur_bar, 0, 0, 22, 62, 400, 36)
	root.add_child(spur_bar)
	stamina_bar = _full(W.StaminaWheel.new())
	root.add_child(stamina_bar)
	# --- top right: sword + item slot
	item_slot = W.ItemSlot.new()
	item_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(item_slot, 1, 0, -620, 12, 600, 200)
	root.add_child(item_slot)
	slot_label = _label("", 1)
	slot_label.visible = false
	root.add_child(slot_label)
	# --- bottom left: sea glass, arrows, bombs
	var counters := HBoxContainer.new()
	counters_box = counters
	counters.add_theme_constant_override("separation", 18)
	counters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(counters, 0, 1, 22, -74, 700, 56)
	root.add_child(counters)
	var g := _counter(counters, "glass", Color("ffb3bd"))   # rubies (currency)
	glass_icon = g[0]
	glass_label = g[1]
	var a := _counter(counters, "arrow", Color("ffe2b0"))
	arrow_box = a[2]
	arrow_label = a[1]
	var b := _counter(counters, "bomb", Color("ffc0b0"))
	bomb_box = b[2]
	bomb_label = b[1]
	sail_gauge = W.SailGauge.new()
	sail_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(sail_gauge, 0, 1, 22, -200, 300, 116)
	root.add_child(sail_gauge)
	# --- top centre: objective, timer, toast
	# TV pass: the goal line only shows when it changes or the player looks stuck
	objective_label = _label("", 28, Color("fff3a0"), 11)
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_anchor(objective_label, 0.5, 0, -420, 14, 840, 76)
	objective_label.modulate.a = 0.0
	root.add_child(objective_label)
	timer_label = _label("", 44, Color("ffd23f"), 12)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.clip_text = true
	_anchor(timer_label, 0.5, 0, -520, 90, 1040, 60)
	root.add_child(timer_label)
	toast_label = _label("", 26, Color.WHITE, 10)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_anchor(toast_label, 0.5, 0, -520, 156, 1040, 100)
	toast_label.visible = false   # text kept for scripts; toast_glyph draws it
	root.add_child(toast_label)
	toast_glyph = W.GlyphText.new()
	toast_glyph.max_w = 1040.0
	toast_glyph.fs = 32
	toast_glyph.center = true
	toast_glyph.outline = 12
	toast_glyph.backing = true   # TV pass: a solid pill behind every message
	toast_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(toast_glyph, 0.5, 0, -520, 156, 1040, 100)
	root.add_child(toast_glyph)
	obj_arrow = W.ObjArrow.new()
	_anchor(obj_arrow, 0.5, 0, -40, 92, 80, 80)
	obj_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(obj_arrow)
	# --- bottom right: control hints + save badge
	hint_label = _label("", 1)
	hint_label.visible = false
	root.add_child(hint_label)
	hint_row = W.GlyphRow.new()
	hint_row.align = 1.0
	hint_row.gh = 38.0
	hint_row.fs = 25
	hint_row.backing = true
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(hint_row, 1, 1, -1000, -72, 980, 52)
	root.add_child(hint_row)
	save_badge = W.SaveBadge.new()
	save_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(save_badge, 1, 1, -260, -112, 240, 40)
	root.add_child(save_badge)
	save_label = _label("", 1)
	save_label.visible = false
	root.add_child(save_label)
	# --- context prompt + boss bar (bottom centre)
	prompt_label = _label("", 1)
	prompt_label.visible = false
	root.add_child(prompt_label)
	prompt_pill = W.PromptPill.new()
	prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(prompt_pill, 0.5, 1, -450, -290, 900, 80)
	root.add_child(prompt_pill)
	boss_ui = W.BossBar.new()
	boss_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(boss_ui, 0.5, 1, -420, -150, 840, 70)
	root.add_child(boss_ui)
	# --- island title card
	banner_card = Control.new()
	banner_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(banner_card, 0.5, 0.3, -800, -80, 1600, 160)
	banner_card.pivot_offset = Vector2(800, 80)
	banner_card.modulate.a = 0.0
	root.add_child(banner_card)
	banner_deco = W.CardDeco.new()
	banner_deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_deco.position = Vector2(0, 0)
	banner_deco.size = Vector2(1600, 110)
	banner_card.add_child(banner_deco)
	banner_label = UI.label("", 66, Color("fff7e0"), 18, UI.font_title())
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.position = Vector2(0, 10)
	banner_label.size = Vector2(1600, 90)
	banner_card.add_child(banner_label)
	banner_sub = UI.label("", 28, UI.SKY, 9)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.position = Vector2(0, 104)
	banner_sub.size = Vector2(1600, 40)
	banner_card.add_child(banner_sub)
	# --- reticles
	crosshair = _full(W.Crosshair.new())
	root.add_child(crosshair)
	lock_marker = _full(W.LockMarker.new())
	root.add_child(lock_marker)
	scope = _full(W.Scope.new())
	root.add_child(scope)
	# --- onboarding tip card (left middle)
	tip_panel = PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.07, 0.18, 0.95), UI.SKY, 16, 4, 20))
	tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(tip_panel, 0, 0.5, 22, -120, 480, 10)
	root.add_child(tip_panel)
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 4)
	tip_panel.add_child(tvb)
	tvb.add_child(_label("TIP", 20, UI.SKY, 6))
	tip_label = W.GlyphText.new()
	tip_label.max_w = 440.0
	tip_label.fs = 26
	tip_label.outline = 7
	tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(tip_label)
	tip_panel.modulate.a = 0.0
	tip_panel.visible = false

	# gameplay HUD lives on its own layer so menus/title can hide it in one go
	hud_layer = _full(Control.new())
	root.add_child(hud_layer)
	root.move_child(hud_layer, 0)
	for n in [sail_gauge, gem_bar, spur_bar, stamina_bar, item_slot, counters, objective_label, timer_label, obj_arrow, hint_row, prompt_pill, boss_ui, crosshair, lock_marker, tip_panel]:
		n.reparent(hud_layer, false)
	# cutscene letterbox bars (under the dialog box)
	bar_top = ColorRect.new()
	bar_top.color = Color(0, 0, 0, 0.92)
	bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(bar_top, 0, 0, 0, 0, 10, 0)
	bar_top.anchor_right = 1.0
	bar_top.offset_right = 0
	root.add_child(bar_top)
	bar_bot = ColorRect.new()
	bar_bot.color = Color(0, 0, 0, 0.92)
	bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(bar_bot, 0, 1, 0, 0, 10, 0)
	bar_bot.anchor_right = 1.0
	bar_bot.offset_right = 0
	root.add_child(bar_bot)
	_build_dialog()
	_build_fanfare()

	# --- pause menu (with a dimmer behind it)
	menu_dim = ColorRect.new()
	menu_dim.color = Color(0.03, 0.02, 0.08, 0.5)
	menu_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_dim.visible = false
	root.add_child(menu_dim)
	menu = PanelContainer.new()
	menu.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.07, 0.18, 0.96), UI.GOLD, 22, 5, 26))
	_anchor(menu, 0.5, 0.5, -640, -380, 1280, 760)
	root.add_child(menu)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 12)
	menu.add_child(mvb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	mvb.add_child(top)
	var lg := W.GlyphRow.new()
	lg.custom_minimum_size = Vector2(56, 44)
	lg.set_items([["tab_prev", ""]])
	top.add_child(lg)
	tab_bar = HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 6)
	tab_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(tab_bar)
	for i in TABS.size():
		var cell := PanelContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var l := _label(TAB_NAMES[i], 22, Color.WHITE, 5)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l)
		cell.custom_minimum_size = Vector2(minf(150.0, 1080.0 / TABS.size() - 6.0), 44)   # photo agent: fits 8 tabs
		var idx := i
		cell.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				Game.pressed("confirm")
				_set_tab(idx))
		tab_bar.add_child(cell)
		tab_cells.append(cell)
	var rg := W.GlyphRow.new()
	rg.custom_minimum_size = Vector2(56, 44)
	rg.set_items([["tab_next", ""]])
	top.add_child(rg)
	var sep := ColorRect.new()
	sep.color = Color(UI.GOLD, 0.35)
	sep.custom_minimum_size = Vector2(0, 3)
	mvb.add_child(sep)
	menu_content = Control.new()
	menu_content.custom_minimum_size = Vector2(1220, 580)
	menu_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mvb.add_child(menu_content)
	menu_footer = W.GlyphRow.new()
	menu_footer.custom_minimum_size = Vector2(0, 40)
	mvb.add_child(menu_footer)
	menu.visible = false

	map_view = W.MapView.new()
	map_view.font = font
	_full(map_view)
	map_view.visible = false
	root.add_child(map_view)

	_build_title()
	fps_label = _label("", 16, Color(1, 1, 1, 0.8), 4)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_anchor(fps_label, 1, 0, -120, 2, 110, 22)
	root.add_child(fps_label)

	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)


func _counter(parent: Control, kind: String, col: Color) -> Array:
	var box := PanelContainer.new()
	var sb := UI.panel(Color(0.05, 0.06, 0.16, 0.72), Color(UI.INK, 0.9), 26, 3, 10)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.content_margin_right = 18
	sb.shadow_size = 0
	box.add_theme_stylebox_override("panel", sb)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	box.add_child(hb)
	var ic := W.CounterIcon.new()
	ic.kind = kind
	ic.custom_minimum_size = Vector2(40, 44)
	hb.add_child(ic)
	var l := _label("", 30, col, 8)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(l)
	return [ic, l, box]


func _build_dialog() -> void:
	dialog_panel = PanelContainer.new()
	dialog_panel.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.07, 0.19, 0.94), UI.CREAM, 22, 5, 34))
	_anchor(dialog_panel, 0.5, 1, -620, -236, 1240, 200)
	dialog_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(dialog_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	dialog_panel.add_child(vb)
	text_label = _label("", 32, Color.WHITE, 7)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(1160, 132)
	text_label.label_settings.line_spacing = 4
	vb.add_child(text_label)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 4)
	vb.add_child(choice_box)
	dialog_panel.visible = false
	name_tag = PanelContainer.new()
	var ns := UI.panel(Color("ffd23f"), UI.INK, 14, 4, 18)
	ns.content_margin_top = 4
	ns.content_margin_bottom = 4
	name_tag.add_theme_stylebox_override("panel", ns)
	name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(name_tag)
	name_label = _label("", 28, UI.INK, 0)
	name_tag.add_child(name_label)
	name_tag.visible = false
	adv_arrow = W.AdvanceArrow.new()
	adv_arrow.size = Vector2(32, 32)
	adv_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	adv_arrow.visible = false
	root.add_child(adv_arrow)
	skip_hint = W.GlyphRow.new()
	skip_hint.items = [["skip", "Hold to skip"]]
	skip_hint.align = 1.0
	skip_hint.gh = 28.0
	skip_hint.fs = 20
	skip_hint.size = Vector2(280, 34)
	skip_hint.modulate.a = 0.85
	skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_hint.visible = false
	root.add_child(skip_hint)


func _build_fanfare() -> void:
	fanfare_panel = PanelContainer.new()
	var sb := UI.panel(Color(0.12, 0.07, 0.24, 0.94), UI.GOLD, 26, 5, 34)
	sb.border_width_top = 6
	sb.border_width_bottom = 6
	fanfare_panel.add_theme_stylebox_override("panel", sb)
	fanfare_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(fanfare_panel, 0.5, 0, -400, 120, 800, 10)
	fanfare_panel.pivot_offset = Vector2(400, 60)
	root.add_child(fanfare_panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	fanfare_panel.add_child(hb)
	fanfare_icon = W.FanfareIcon.new()
	fanfare_icon.custom_minimum_size = Vector2(96, 96)
	fanfare_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(fanfare_icon)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(vb)
	fanfare_title = UI.label("", 30, UI.GOLD, 10, UI.font_title())
	fanfare_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(fanfare_title)
	fanfare_sub = UI.label("", 44, Color("fff7e0"), 12, UI.font_title())
	fanfare_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fanfare_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fanfare_sub.custom_minimum_size = Vector2(590, 0)
	vb.add_child(fanfare_sub)
	fanfare_panel.visible = false


func _controls_text(short: bool = false) -> String:
	if short:
		return "Keyboard/Mouse: WASD move · Mouse camera · Space jump · Shift sprint · Ctrl roll · Left click sword · Right click aim bow · R / Middle click lock-on · E interact · Q item · Tab menu · M map\nController: L-stick move · R-stick camera · ✕ jump · R1 sprint · ○ roll · □ sword · L2 aim / R2 shoot · L1 lock-on · △ interact · D-pad ↑ / R3 item · Options menu · Touchpad map"
	return "See Menu > Controls."


# ------------------------------------------------------------------ public api

func set_prompt(text: String) -> void:
	prompt_label.text = (Game.btn("interact") + " " + text) if text != "" else ""
	prompt_pill.text = text
	if text != "" and text.to_lower().begins_with("climb"):
		tip("climb", "{jump} Leap up   Climbing uses stamina", ["jump"])


## Short message under the objective. TV pass: messages go through ONE queue and
## show one at a time: important ones (story / side quests / controllers) jump the
## line, repeats are ignored, and "+N rubies" pickups merge into one running total.
## `prio`: -1 auto, 0 trivial, 1 normal, 2 important. toast("") clears.
## `keep` (optional): a nudge that can go stale; it shows only while keep.call()
## is true, so a line that waited in the queue (behind a title card or a
## dialog) never shows after the player has already done what it asks.
func toast(text: String, dur: float = 3.5, prio: int = -1, keep: Callable = Callable()) -> void:
	text = Game.fmt(text)   # currency tokens ({cur}) and button names
	if text == "":
		_msg_clear()
		return
	if prio < 0:
		prio = _msg_prio(text)
	# the same line already up / waiting: just keep it up
	if not _msg_cur.is_empty() and str(_msg_cur["text"]) == text:
		toast_t = maxf(toast_t, minf(dur, 2.5))
		return
	for q in _msg_queue:
		if str(q["text"]) == text:
			return
	# currency pickups merge into one running total instead of a flood
	var n := _msg_amount(text)
	if n > 0:
		var cn := _msg_amount(str(_msg_cur.get("text", "")))
		if cn > 0 and toast_t > 0.5:
			_msg_show({"text": "+" + Game.cur(cn + n), "dur": maxf(dur, 2.5), "prio": 0, "t": Game.now()}, true)
			return
		for q in _msg_queue:
			var qn := _msg_amount(str(q["text"]))
			if qn > 0:
				q["text"] = "+" + Game.cur(qn + n)
				return
	var e := {"text": text, "dur": maxf(dur, 1.5), "prio": prio, "t": Game.now()}
	if not keep.is_null():
		e["keep"] = keep
	var at := _msg_queue.size()
	for i in _msg_queue.size():
		if int(_msg_queue[i]["prio"]) < prio:
			at = i
			break
	_msg_queue.insert(at, e)
	# never a backlog: drop the least important (then oldest) extras
	while _msg_queue.size() > MSG_MAX_QUEUE:
		var worst := 0
		for i in _msg_queue.size():
			if int(_msg_queue[i]["prio"]) < int(_msg_queue[worst]["prio"]):
				worst = i
		_msg_queue.remove_at(worst)


const MSG_MAX_QUEUE := 4
const MSG_MIN_SHOW := 2.2       # a message waiting cuts the current one short after this
const MSG_IMPORTANT := ["New side quest", "Side quest complete", "Controller", "The whole sea", "You fainted"]
var _msg_queue: Array = []      # [{text, dur, prio, t}] waiting, most important first
var _msg_cur := {}              # the one on screen now
var _msg_age := 0.0             # seconds the current one has been readable
var _msg_gap := 0.0             # short breather between two messages
var _msg_re: RegEx


func _msg_prio(text: String) -> int:
	if _msg_amount(text) > 0:
		return 0
	for k in MSG_IMPORTANT:
		if text.begins_with(str(k)):
			return 2
	return 1


## "+40 rubies" -> 40 (0 = not a plain currency pickup line).
func _msg_amount(text: String) -> int:
	if _msg_re == null:
		_msg_re = RegEx.new()
		_msg_re.compile("^[+]([0-9]+) (" +str(Game.CURRENCY_NAME) + "|" + str(Game.CURRENCY_ONE) + ")!?$")
	var m := _msg_re.search(text)
	return int(m.get_string(1)) if m != null else 0


func _msg_clear() -> void:
	_msg_cur = {}
	toast_t = 0.0
	toast_label.text = ""
	toast_glyph.set_text("")
	# drop the small stuff that piled up behind it; important lines stay
	var keep: Array = []
	for q in _msg_queue:
		if int(q["prio"]) >= 2:
			keep.append(q)
	_msg_queue = keep


func _msg_show(e: Dictionary, refresh: bool = false) -> void:
	var text := str(e["text"])
	_msg_cur = e
	toast_label.text = text
	toast_t = float(e["dur"])
	if not refresh:
		_msg_age = 0.0
		# "Old Rudder: OI!" style lines get a little babble voice
		var colon := text.find(": ")
		if colon > 0 and colon < 24 and Sfx.has_method("babble"):
			var who := text.substr(0, colon)
			if not who.contains("[") and who.split(" ").size() <= 3:
				Sfx.call("babble", who, clampi(text.length() / 14, 2, 6))
	# turn "[Space]"-style button names back into glyph tokens
	var t := text
	for a in W.GlyphText.ACTIONS:
		var b: String = Game.btn(a)
		if b != "[" + a + "]":
			t = t.replace(b, "{" + a + "}")
	toast_glyph.fs = 36 if _big_text() else 32
	toast_glyph.set_text(t)


## Something else owns the player's attention: messages wait (and pause).
func _msg_hold() -> bool:
	if dialog_active or menu_open or map_open or title_open:
		return true
	return banner_card.modulate.a > 0.05 or (not _tip_cur.is_empty() and tip_panel.visible)


func _msg_tick(delta: float) -> void:
	var hold := _msg_hold()
	if not _msg_cur.is_empty():
		if not _msg_keep(_msg_cur):
			toast_t = 0.0   # gone stale while up (e.g. done during a dialog): drop it
		elif not hold:
			toast_t -= delta
			_msg_age += delta
			# someone is waiting: wrap this one up once it's been readable a bit
			if not _msg_queue.is_empty() and _msg_age >= MSG_MIN_SHOW and toast_t > 0.4:
				toast_t = 0.4
		var a := clampf(toast_t / 0.4, 0.0, 1.0)
		toast_label.modulate.a = a
		var shown_a: float = 0.0 if hold else a
		toast_glyph.modulate.a = move_toward(toast_glyph.modulate.a, shown_a, delta * 6.0) if hold else shown_a
		if toast_t <= 0.0:
			_msg_cur = {}
			toast_label.text = ""
			toast_glyph.set_text("")
			_msg_gap = 0.25
		return
	_msg_gap -= delta
	if hold or _msg_gap > 0.0 or _msg_queue.is_empty():
		return
	var e: Dictionary = _msg_queue.pop_front()
	# stale small talk (waited ages behind a cutscene) isn't worth showing late
	if int(e["prio"]) < 2 and Game.now() - float(e["t"]) > 15.0:
		return
	if not _msg_keep(e):
		return   # a nudge for something already done
	_msg_show(e)


## A message's optional `keep` condition (toast()): false once it's stale.
func _msg_keep(e: Dictionary) -> bool:
	if not e.has("keep"):
		return true
	var k: Callable = e["keep"]
	return k.is_valid() and bool(k.call())


## Island / area title card; `sub` is an optional small line under the name.
func banner(text: String, sub: String = "") -> void:
	if banner_block or title_open:
		return
	# no automatic "Chart C4" subtitle: just the name, Wind Waker style
	banner_label.text = text
	banner_sub.text = sub
	banner_deco.text_w = UI.font_title().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 66).x
	banner_deco.queue_redraw()
	# a new card replaces the last one: its tween would still fade this one out early
	if _banner_tw != null and _banner_tw.is_valid():
		_banner_tw.kill()
	var tw := create_tween()
	_banner_tw = tw
	banner_card.scale = Vector2(0.92, 0.92)
	tw.set_parallel(true)
	tw.tween_property(banner_card, "modulate:a", 1.0, 0.7)
	tw.tween_property(banner_card, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(2.4)
	tw.chain().tween_property(banner_card, "modulate:a", 0.0, 1.0)


## Item-get ribbon at the top of the screen.
func fanfare(head: String, sub: String) -> void:
	# pick an icon: a known item name, a Gem Shard (n/4) or a Gem Container
	fanfare_icon.kind = ""
	var hl := head.to_lower()
	if hl.contains("shard"):
		fanfare_icon.kind = "shard"
		var m := head.find("(")
		fanfare_icon.pieces = int(head.substr(m + 1, 1)) if m >= 0 else 1
		if fanfare_icon.pieces == 0:
			fanfare_icon.kind = "gem"
	elif hl.contains("gem container") or hl.contains("heart"):
		fanfare_icon.kind = "gem"
	else:
		for id in Game.ITEMS:
			if sub.contains(str(Game.ITEMS[id][0])):
				fanfare_icon.kind = "item"
				fanfare_icon.id = id
				break
	fanfare_icon.visible = fanfare_icon.kind != ""
	fanfare_title.text = "★  " + head.to_upper() + "  ★"
	fanfare_sub.text = sub
	fanfare_panel.visible = true
	fanfare_panel.reset_size()
	fanfare_panel.modulate.a = 0.0
	fanfare_panel.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fanfare_panel, "modulate:a", 1.0, 0.25)
	tw.tween_property(fanfare_panel, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fanfare_hide() -> void:
	if not fanfare_panel.visible:
		return
	var tw := create_tween()
	tw.tween_property(fanfare_panel, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: fanfare_panel.visible = false)


func set_timer(text: String) -> void:
	timer_label.text = text
	# UX agent: one minigame score/timer widget: long scorelines shrink to fit, and the
	# objective arrow (same spot) steps aside while a minigame shows its score
	timer_label.add_theme_font_size_override("font_size", 44 if text.length() <= 20 else (36 if text.length() <= 32 else 30))
	obj_arrow.modulate.a = 0.0 if text != "" else 1.0


func fade(to: float, dur: float = 0.5) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", to, dur)
	await tw.finished


func saved() -> void:
	save_flash = 1.8


## Controller unplugged mid-game: pause so nothing happens unattended.
func on_pad_lost() -> void:
	if title_open or menu_open or _quitting_title or not Game.started or not Game.using_pad:
		return
	if dialog_active:
		# the same pause the menu button gives over a dialog (System tab only);
		# the dialog waits untouched underneath and carries on after Resume
		_open_menu(true)
		return
	_open_menu()
	_set_tab(TABS.find("system"))


## Boss health bar. frac 0..1. Pass "" to hide.
func boss_bar(n: String, frac: float = 1.0) -> void:
	boss_name = n
	boss_frac = clampf(frac, 0.0, 1.0)
	_boss_auto = false


## One-time onboarding hint; `done` = actions that dismiss it early.
func tip(id: String, text: String, done: Array = []) -> void:
	if not bool(Game.settings.get("tips", true)) or _tip_seen(id):
		return
	if not _tip_cur.is_empty() and _tip_cur["id"] == id:
		return
	for q in _tip_queue:
		if q["id"] == id:
			return
	_tip_queue.append({"id": id, "text": text, "done": done, "t": Game.now()})


func _tip_seen(id: String) -> bool:
	return id in str(Game.settings.get("tips_seen", "")).split(",")


func _tip_mark(id: String) -> void:
	if _tip_seen(id):
		return
	var s := str(Game.settings.get("tips_seen", ""))
	Game.settings["tips_seen"] = (s + "," + id) if s != "" else id
	Game.save_settings()


# ------------------------------------------------------------------ dialog

func _big_text() -> bool:
	return str(Game.settings.get("text_size", "normal")) == "large"


func _cps() -> float:
	match str(Game.settings.get("text_speed", "normal")):
		"slow":
			return 28.0
		"fast":
			return 95.0
		"instant":
			return 100000.0
	return 52.0


func _show_line(spk: String, text: String) -> void:
	speaker = spk
	var narr := spk == "★" or spk == ""
	name_label.text = spk
	name_tag.visible = not narr
	var tag_col: Color = SPEAKER_COLORS.get(spk, UI.GOLD)
	if spk.begins_with("★"):
		tag_col = Color("ffe680")
	(name_tag.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = tag_col
	text_label.text = text
	text_label.label_settings.font_size = 36 if _big_text() else 32
	text_label.label_settings.font_color = Color("e9e3ff") if narr else Color.WHITE
	text_label.visible_characters = 0
	type_pos = 0.0
	line_done_t = 0.0
	if not dialog_panel.visible:
		dialog_panel.pivot_offset = Vector2(620, 100)
		dialog_panel.scale = Vector2(0.97, 0.97)
		dialog_panel.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(dialog_panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(dialog_panel, "modulate:a", 1.0, 0.1)
	dialog_panel.visible = true
	dialog_panel.reset_size()
	if spk.begins_with("★ ") and spk.length() > 2:
		var first := text.split("\n")[0]
		if first.begins_with("You got "):
			first = first.substr(8).trim_suffix("!")
		fanfare(spk.substr(2).trim_suffix("!"), first)


func run_dialog(lines: Array) -> void:
	Game.pressed("confirm")
	Game.pressed("interact")
	dialog_active = true
	for c in choice_box.get_children():
		c.queue_free()
	choice_rows.clear()
	text_label.custom_minimum_size.y = 132
	for l in lines:
		_show_line(str(l[0]), Game.fmt(str(l[1])))
		dialog_opened = Game.now()
		await advanced
	dialog_panel.visible = false
	name_tag.visible = false
	adv_arrow.visible = false
	skip_hint.visible = false
	dialog_active = false
	_fanfare_hide()


func run_choice(spk: String, question: String, options: Array) -> int:
	Game.pressed("confirm")
	Game.pressed("interact")
	dialog_active = true
	choosing = true
	text_label.custom_minimum_size.y = 40
	for c in choice_box.get_children():
		c.queue_free()
	choice_rows.clear()
	for i in options.size():
		var row := W.ListRow.new()
		row.text = Game.fmt(str(options[i]))   # {cur} currency tokens
		row.fs = 28
		row.custom_minimum_size = Vector2(1160, 46)
		var idx := i
		row.hovered.connect(func() -> void:
			if choosing and choice_idx != idx:
				choice_idx = idx
				_update_choices()
				UI.play_ui("move"))
		choice_box.add_child(row)
		choice_rows.append(row)
	# shops: the rubies counter shows while you choose
	_shop_dialog = false
	for o in options:
		var os := Game.fmt(str(o)).to_lower()
		if os.contains(str(Game.CURRENCY_NAME)) or os.contains(str(Game.CURRENCY_ONE)):
			_shop_dialog = true
	_show_line(spk, question)
	choice_count = options.size()
	choice_idx = 0
	_update_choices()
	dialog_opened = Game.now()
	var r: int = await chosen
	for c in choice_box.get_children():
		c.queue_free()
	choice_rows.clear()
	choosing = false
	_shop_dialog = false
	dialog_panel.visible = false
	name_tag.visible = false
	adv_arrow.visible = false
	skip_hint.visible = false
	dialog_active = false
	return r


func _update_choices() -> void:
	for i in choice_rows.size():
		var row = choice_rows[i]
		if is_instance_valid(row):
			row.selected = i == choice_idx
			row.text = str(row.text)
			row.queue_redraw()


func _dialog_tick(delta: float) -> void:
	var total := text_label.get_total_character_count()
	var typing := text_label.visible_characters >= 0 and text_label.visible_characters < total
	var ff := Input.is_action_pressed("cancel") and not choosing
	if typing:
		var before := text_label.visible_characters
		type_pos += delta * _cps() * (5.0 if ff else 1.0)
		var now_c := mini(int(type_pos), total)
		if now_c > before:
			text_label.visible_characters = now_c
			_blip(before, now_c)
		if now_c >= total:
			text_label.visible_characters = -1
	else:
		line_done_t += delta
	# keep the name tag + arrow glued to the box
	name_tag.position = dialog_panel.position + Vector2(36, -name_tag.size.y + 10)
	adv_arrow.position = dialog_panel.position + dialog_panel.size - Vector2(56, 46)
	adv_arrow.visible = not typing and not choosing
	skip_hint.visible = not choosing and not preload("res://scripts/cine.gd").active()   # cine agent: the cutscene ring replaces it
	skip_hint.position = dialog_panel.position + Vector2(dialog_panel.size.x - 290, dialog_panel.size.y + 2)
	if Game.now() - dialog_opened <= 0.18:
		return
	if choosing:
		var moved := false
		if _navp("nav_up"):
			choice_idx = (choice_idx - 1 + choice_count) % choice_count
			moved = true
		elif _navp("nav_down"):
			choice_idx = (choice_idx + 1) % choice_count
			moved = true
		if moved:
			text_label.visible_characters = -1
			_update_choices()
			UI.play_ui("move")
		elif Game.pressed("confirm"):
			if typing:
				text_label.visible_characters = -1
			else:
				UI.play_ui("confirm")
				chosen.emit(choice_idx)
	elif Game.pressed("confirm") or Game.pressed("interact"):
		if typing:
			text_label.visible_characters = -1
		else:
			UI.play_ui("page")
			advanced.emit()
	elif ff and not typing and line_done_t > 0.22:
		advanced.emit()


func _blip(from: int, to: int) -> void:
	if Sfx.has_method("voice_blip"):
		var txt: String = text_label.text
		for i in range(from, to):
			if i < txt.length():
				Sfx.call("voice_blip", speaker, txt.substr(i, 1))
	elif from / 3 != to / 3:
		Sfx.play("blip", 0.12, -4.0)


# ------------------------------------------------------------------ loop

func _refresh() -> void:
	gem_bar.queue_redraw()
	if glass_shown < 0.0:
		glass_shown = Game.glass
	glass_label.text = "%d" % int(round(glass_shown))
	arrow_label.text = ("%d/%d" % [Game.arrows, Game.max_arrows]) if Game.has("bow") else ""
	bomb_label.text = ("%d/%d" % [Game.bombs, Game.max_bombs]) if Game.has("bombs") else ""
	arrow_box.visible = Game.has("bow")
	bomb_box.visible = Game.has("bombs")
	if Game.slot_item != "":
		slot_label.text = Game.btn("item") + " " + str(Game.ITEMS[Game.slot_item][0])
	else:
		slot_label.text = ""


func _process(delta: float) -> void:
	var pik_m = Game.player.get("pik") if Game.player != null and is_instance_valid(Game.player) else null
	var taken: bool = pik_m != null and pik_m.get("hides_hud") == true     # Monkeysphere Island draws its own
	hud_layer.visible = not (title_open or menu_open or map_open or taken)
	banner_card.visible = not title_open
	fps_label.text = ("%d FPS" % Engine.get_frames_per_second()) if bool(Game.settings.get("show_fps", false)) else ""
	_letterbox(delta)
	menu_dim.visible = menu_open
	_msg_tick(delta)
	# an island title card sits just below the toast: while one shows, keep
	# the (held) toast under it so the two never overprint. Tracked even with
	# no message up, so a toast cleared mid-slide never leaves the line parked
	# half-way (over the card) for the next one.
	var ph: float = (toast_glyph.get_parent() as Control).size.y
	var under: float = maxf(0.0, ph * 0.3 + 90.0 - 156.0) if banner_card.modulate.a > 0.05 else 0.0
	var ot: float = lerpf(toast_glyph.offset_top, 156.0 + under, 1.0 - exp(-10.0 * delta))
	toast_glyph.offset_top = ot
	toast_glyph.offset_bottom = ot + 100.0
	var p = Game.player
	var pv: bool = p != null and is_instance_valid(p)
	crosshair.visible = pv and p.aiming
	if crosshair.visible:
		crosshair.queue_redraw()
	scope.visible = pv and p.telescope
	_hints(p, pv)
	_declutter_tick(delta, p, pv)
	_counters_tick(delta)
	_refresh()
	_save_tick(delta)
	_boss_tick(delta)
	var rows := (Game.max_gems + 9) / 10
	spur_bar.offset_top = 14 + rows * 43 + 6
	spur_bar.offset_bottom = spur_bar.offset_top + 36
	if _title_live and not title_open:
		_title_live_end()   # tests / tours skip the title by flipping title_open
	if not title_open and _boot_tw != null and _boot_tw.is_valid():
		_boot_tw.kill()     # title skipped during the boot fade: show the world now
		fade_rect.color.a = 0.0
	if title_open:
		_title_tick(delta)
		return
	_tips_tick(delta, p, pv)

	if _quitting_title:
		return   # fading out to the title / an island reset: no menus, no dialog input
	# the pause menu can open over a dialog (System only: Resume / Save / Reset
	# island / Quit), so Reset island can always get you out of a stuck one.
	# The dialog waits underneath, untouched, and carries on after Resume.
	if dialog_active and not _menu_over_dialog:
		if not menu_open and Game.pressed("menu"):
			_open_menu(true)
			return
		_dialog_tick(delta)
		return

	if menu_open:
		_menu_input()
		return
	if map_open:
		if Game.pressed("map") or Game.pressed("menu") or Game.pressed("cancel") or Game.pressed("confirm"):
			UI.play_ui("close")
			_close_overlays()
		else:
			map_view.drive(self)   # the chart's pointer, pan and zoom (ui_widgets MapView)
		return
	_cycle_input()
	if Game.pressed("menu"):
		_open_menu()
	elif Game.pressed("map"):
		map_open = true
		map_view.visible = true
		get_tree().paused = true
		UI.play_ui("open")


## Letterbox bars + faded HUD while a cutscene camera is running.
func _letterbox(delta: float) -> void:
	var cine := false
	if not title_open and Game.rig != null and is_instance_valid(Game.rig) and Game.rig.cine_cam != null:
		cine = Game.rig.cine_cam.current
	var p = Game.player
	if not title_open and p != null and is_instance_valid(p) and str(p.get("state")) == "cutscene":
		cine = true
	_cine_k = move_toward(_cine_k, 1.0 if cine else 0.0, delta * 3.0)
	var h := 64.0 * ease(_cine_k, -2.0)
	bar_top.offset_bottom = h
	bar_bot.offset_top = -h
	bar_top.visible = h > 0.5
	bar_bot.visible = h > 0.5
	hud_layer.modulate.a = 1.0 - _cine_k


func _hints(p, pv: bool) -> void:
	var items: Array = []
	if pv and not dialog_active and not menu_open and not map_open and not title_open:
		if p.in_boat:
			items = [["jump", "Hop"], ["roll", "Sail " + ("down" if Game.boat.sail_up else "up")], ["move", "Steer"], ["aim", "Aim"]]
			# ship weapons (Naval Yard upgrades, ship_upgrades.gd)
			if Game.flag("ship_cannon"):
				items.append(["attack", "Cannon"])
			if Game.flag("ship_broadside"):
				items.append(["sprint", "Broadside"])
			if Game.flag("ship_harpoon"):
				items.append(["nozzle", "Harpoon"])
			items.append(["map", "Chart"])
		elif p.get("pik") != null:
			items = p.pik.hint_items()
		elif p.get("riding") != null:
			items = [["sprint", "Gallop"], ["jump", "Jump"], ["attack", "Sword"], ["interact", str(p.riding.ride_prompt())]]
		elif p.get("is_climbing") != null and bool(p.get("is_climbing")):
			items = [["move", "Climb"], ["jump", "Leap"], ["roll", "Let go"]]
	hint_row.items = items
	hint_label.text = "" if items.is_empty() else "hint"


func _counters_tick(delta: float) -> void:
	var tgt := float(Game.glass)
	if glass_shown < 0.0:
		glass_shown = tgt
	if absf(glass_shown - tgt) > 0.01:
		var before := int(round(glass_shown))
		var rate := maxf(25.0, absf(tgt - glass_shown) * 3.0)
		glass_shown = move_toward(glass_shown, tgt, rate * delta)
		if int(round(glass_shown)) != before:
			_glass_tick -= delta
			glass_icon.bump = 1.0
			if _glass_tick <= 0.0:
				_glass_tick = 0.06
				Sfx.play("blip", 0.05, -12.0)


func _save_tick(delta: float) -> void:
	# autosave flash: Game zeroes _autosave_t whenever it writes the save
	var ast: float = Game._autosave_t
	if ast < _last_autosave_t - 0.001:
		save_flash = 1.8
	_last_autosave_t = ast
	if save_flash > 0.0:
		save_flash -= delta


func _boss_tick(delta: float) -> void:
	_boss_scan -= delta
	if _boss_scan > 0.0:
		return
	_boss_scan = 0.2
	# opt-in provider: nodes in group "boss" with boss_health() -> 0..1 and boss_title
	var found := false
	for n in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(n) and n.has_method("boss_health"):
			var f: float = float(n.call("boss_health"))
			if f <= 0.0 and n.get("boss_hide_at_zero") != false:
				continue
			var t = n.get("boss_title")
			boss_name = str(t) if t != null else "???"
			boss_frac = clampf(f, 0.0, 1.0)
			_boss_auto = true
			found = true
			break
	if not found:
		var d := _boss_detect()
		if not d.is_empty():
			boss_name = str(d[0])
			boss_frac = clampf(float(d[1]), 0.0, 1.0)
			_boss_auto = true
			found = true
	if not found and _boss_auto:
		boss_name = ""
		_boss_auto = false


## Read-only duck-typing of the four bosses (keeps / citadel), so they get a
## health bar without touching their scripts. Returns [name, frac] or [].
func _boss_detect() -> Array:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return []
	var nodes: Array = get_tree().get_nodes_in_group("enemy")
	nodes.append_array(get_tree().get_nodes_in_group("bomb_eater"))
	for n in nodes:
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if (n as Node3D).global_position.distance_to(p.global_position) > 90.0:
			continue
		var st := str(n.get("state")) if "state" in n else ""
		if "round_hits" in n and "rounds" in n:
			if st in ["nest", "gone"]:
				continue
			var left := (int(n.rounds) - 1) * 3 + (3 - int(n.round_hits))
			return ["Thundertum", left / 9.0]
		if "frost" in n and "rounds" in n and "hits" in n:
			if st in ["sleep", "gone"]:
				continue
			var left2 := (int(n.rounds) - 1) * 3 + (3 - int(n.hits))
			return ["Lord Sizzleshell", left2 / 6.0]
		if "face_hits" in n and "phase" in n:
			if st in ["dormant", "gone"]:
				continue
			var ph := clampi(int(n.phase), 1, 2)
			return ["Petunia", ((2 - ph) + (1.0 - clampf(int(n.face_hits) / 4.0, 0.0, 1.0))) / 2.0]
		if "tools" in n and "phase" in n and "hits" in n:
			var gp := int(n.phase)
			if gp < 1 or gp > 3:
				continue
			var f := 0.0
			match gp:
				1:
					f = (2.0 + 1.0 - clampf(int(n.hits) / 3.0, 0.0, 1.0)) / 3.0
				2:
					f = (1.0 + 1.0 - clampf(int(n.hits) / 2.0, 0.0, 1.0)) / 3.0
				3:
					var seals: float = clampf((n.tools as Dictionary).size() / 4.0, 0.0, 1.0)
					f = (1.0 - seals * 0.5 - clampf(int(n.hits) / 3.0, 0.0, 1.0) * 0.5) / 3.0
			return ["The Gloam", f]
	return []


# ------------------------------------------------------------------ tips

func _tips_tick(delta: float, p, pv: bool) -> void:
	_tip_scan -= delta
	if pv and Game.started and Game.lock_count == 0:
		_tip_play_t += delta   # time actually in control (tips pace off this)
	if _tip_scan <= 0.0 and pv and Game.started and p.get("pik") == null:
		_tip_scan = 0.5
		_tip_triggers(p)
	if not _tip_cur.is_empty():
		_tip_t += delta
		var busy := dialog_active or menu_open or map_open
		tip_panel.visible = not busy
		var done := _tip_t > 11.0
		if _tip_t > 4.0 and not _msg_queue.is_empty():
			done = true   # one message at a time: a waiting message cuts the tip short
		if _tip_t > 1.2:
			for a in _tip_cur["done"]:
				if Game.peek(str(a), 0.3) or (str(a).begins_with("move") and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.5):
					done = true
		if done:
			_tip_cur = {}
			var tw := create_tween()
			tw.tween_property(tip_panel, "modulate:a", 0.0, 0.4)
			_tip_cd = 2.5
		return
	_tip_cd -= delta
	if _tip_cd > 0.0 or _tip_queue.is_empty() or dialog_active or menu_open or map_open or Game.lock_count > 0:
		return
	if not _msg_cur.is_empty() or not _msg_queue.is_empty() or banner_card.modulate.a > 0.05:
		return   # one message at a time
	_tip_cur = _tip_queue.pop_front()
	# stale (queued long ago, e.g. "board" while already sailing): drop it; it
	# isn't marked seen, so it can come back when it's relevant again
	if _tip_seen(_tip_cur["id"]) or Game.now() - float(_tip_cur.get("t", Game.now())) > 20.0:
		_tip_cur = {}
		return
	_tip_mark(_tip_cur["id"])
	_tip_t = 0.0
	tip_label.set_text(str(_tip_cur["text"]))
	tip_panel.visible = true
	tip_panel.reset_size()
	var tw2 := create_tween()
	tip_panel.modulate.a = 0.0
	tw2.tween_property(tip_panel, "modulate:a", 1.0, 0.35)
	UI.play_ui("open")


func _tip_triggers(p) -> void:
	if Game.lock_count > 0:
		return
	if _tip_play_t > 2.0:
		tip("move", "{move} Move   {camera} Look", ["move"])
	if _tip_play_t > 25.0:
		tip("jumproll", "{jump} Jump   {roll} Roll   {sprint} Sprint", ["jump", "roll"])
	if Game.glass > 0 and "CURRENCY_NAME" in Game:
		tip("currency", str(Game.get("CURRENCY_NAME")).capitalize() + "!  Spend them at shops", [])
	if not p.in_boat and Game.boat != null and is_instance_valid(Game.boat) and bool(Game.boat.get("unlocked")) 			and p.global_position.distance_to(Game.boat.global_position) < 9.0:
		tip("board", "{interact} or jump aboard to board Old Rudder", ["interact", "jump"])
	if not p.in_boat and _whistle_ready():
		tip("whistle", "Old Rudder far away?  {interact} at the shore to whistle", ["interact"])
	if Game.has("sword"):
		tip("sword", "{attack} Sword   3 quick hits = finisher", ["attack"])
	if p.lock_candidate != null:
		tip("lock", "{lock_on} Lock on   {roll} Dodge", ["lock_on"])
	if Game.stamina < Game.max_stamina - 1.0:
		tip("stamina", "{sprint} Sprint   Uses stamina", [])
	if p.get("is_climbing") != null and bool(p.get("is_climbing")):
		tip("climb", "{jump} Leap up   Climbing uses stamina", ["jump"])
	if p.in_boat:
		tip("boat", "{roll} Sail up/down   {jump} Hop   {move} Steer", ["roll"])
		tip("chart", "{map} Sea Chart   ★ = goal", ["map"])
		if Game.flag("ship_cannon"):
			tip("cannon", "Sailing: {attack} Fire the bow cannon", ["attack"])
		if Game.flag("ship_broadside"):
			tip("broadside", "Sailing: {sprint} Broadside (both sides)", ["sprint"])
		if Game.flag("ship_harpoon"):
			tip("harpoon", "Sailing: {nozzle} Harpoon the nearest loot", ["nozzle"])
	if p.get("riding") != null:
		tip("horse", "{sprint} Gallop   {jump} Jump   {interact} Dismount", ["sprint"])
	if Game.has("bow"):
		tip("bow", "Hold {aim} to aim, {fire} to shoot", ["aim"])
	if p.get("swimming") != null and bool(p.get("swimming")):
		tip("swim", "{move} Swim   {sprint} Front crawl", [])
	if Game.slot_item == "grapple":
		tip("grapple", "Hold {aim} then {item} to grapple", ["item"])
	elif Game.slot_item == "icerod":
		tip("icerod", "Hold {aim} then {item} to freeze", ["item"])
	if bool(p.get("crouching")):
		tip("crouch", "{crouch} + {jump} Backflip   Run + {crouch} + {jump} Long jump", ["jump"])
	if not p.is_on_floor() and not p.in_boat and p.get("riding") == null and not bool(p.get("swimming")) and Game.has("sword"):
		tip("air", "In the air: {crouch} Ground pound   {attack} Dive", ["crouch", "attack"])
	if p.get("wall_kick_t") != null and float(p.get("wall_kick_t")) > 0.0:
		tip("wallkick", "{jump} Wall kick", ["jump"])
	if p.get("jump_chain") != null and int(p.get("jump_chain")) >= 2:
		tip("sideflip", "Turn back + {jump} Side flip", [])
	if Game.slot_item == "spout":
		tip("spout", "Hold {spout} Spray   {nozzle} Switch nozzle   Swim to refill", ["nozzle"])
	if Game.cycle_items().size() >= 2:
		tip("cycle", "{item_prev} {item_next} Switch item", ["item_prev", "item_next"])
	if Game.slot_item != "":
		tip("item", "{item} Use item   {menu} Change item", ["item", "menu"])


# ------------------------------------------------------------------ declutter + guidance (TV pass)
# The overworld HUD shows only what matters: health gems always; rubies / arrows
# / bombs pop in when they change (or in a shop, or while aiming) then tuck away;
# the item slot shows when it's used, changed or a fight is near; control hints
# show for a few seconds after you start sailing / riding / climbing. The goal
# line flashes when it changes; the goal line + compass arrow come back only
# after GUIDE_AFTER seconds idle or without getting any closer, and leave again
# once you're clearly on your way.
const GUIDE_AFTER := 20.0
const SHOW_COUNTERS := 4.0
const SHOW_SLOT := 6.0
const SHOW_HINTS := 8.0
const OBJ_FLASH := 6.0
var guide_k := 0.0              # 0..1: the idle/stuck guidance (ObjArrow reads it)
var _guide_on := false
var _guide_idle := 0.0
var _guide_best := INF
var _guide_from := INF
var _guide_anchor := Vector3.INF
var _guide_tgt := Vector3.INF
var _guide_obj := "-"
var _obj_flash := 0.0
var _counters_t := SHOW_COUNTERS
var _counters_k := 0.0
var _counts_seen: Array = []
var _slot_t := SHOW_SLOT
var _slot_seen := "-"
var _hints_t := 0.0
var _hints_key := ""
var _shop_dialog := false


func _guide_reset() -> void:
	_guide_on = false
	_guide_idle = 0.0
	_guide_best = INF
	_guide_from = INF
	_guide_anchor = Vector3.INF


func _fade(c: Control, want: bool, delta: float, in_rate: float = 6.0, out_rate: float = 1.5) -> void:
	c.modulate.a = move_toward(c.modulate.a, 1.0 if want else 0.0, delta * (in_rate if want else out_rate))


func _declutter_tick(delta: float, p, pv: bool) -> void:
	var playing: bool = pv and not title_open and not menu_open and not map_open
	# --- counters: rubies / arrows / bombs
	var counts: Array = [Game.glass, Game.arrows, Game.bombs, Game.has("bow"), Game.has("bombs")]
	if counts != _counts_seen:
		if not _counts_seen.is_empty():
			_counters_t = SHOW_COUNTERS
		_counts_seen = counts
	if playing and not dialog_active:
		_counters_t -= delta
	var want_c: bool = _counters_t > 0.0 or absf(glass_shown - float(Game.glass)) > 0.5
	if pv and bool(p.get("aiming")) and Game.has("bow"):
		want_c = true
	if dialog_active:
		want_c = _shop_dialog
	_counters_k = move_toward(_counters_k, 1.0 if want_c else 0.0, delta * (6.0 if want_c else 1.5))
	counters_box.modulate.a = _counters_k
	counters_box.visible = _counters_k > 0.01
	# --- item slot (sword + equipped item)
	var slot_now := Game.slot_item + ("|s" if Game.has("sword") else "")
	if slot_now != _slot_seen:
		_slot_seen = slot_now
		_slot_t = SHOW_SLOT
	if pv:
		var fight: bool = (p.lock_target != null and is_instance_valid(p.lock_target)) or (p.lock_candidate != null and is_instance_valid(p.lock_candidate))
		if bool(p.get("aiming")) or Input.is_action_pressed("item") or float(item_slot.get("open_k")) > 0.0 or fight or boss_name != "":
			_slot_t = maxf(_slot_t, 3.0)
	if playing and not dialog_active:
		_slot_t -= delta
	_fade(item_slot, (_slot_t > 0.0 or _guide_on) and not (pv and p.get("pik") != null), delta)
	# --- control hints (bottom right): a few seconds after the mode changes
	var key := ""
	for it in hint_row.items:
		key += str(it[0]) + ","
	if key != _hints_key:
		_hints_key = key
		_hints_t = SHOW_HINTS if key != "" else 0.0
	if playing and not dialog_active:
		_hints_t -= delta
	_fade(hint_row, _hints_t > 0.0 or (_guide_on and key != ""), delta)
	# --- guidance: goal line + compass arrow
	var obj: String = str(Game.objective)
	if obj != _guide_obj:
		_guide_obj = obj
		_guide_reset()
		_obj_flash = OBJ_FLASH if obj != "" else 0.0
	if not playing:
		guide_k = 0.0
		objective_label.modulate.a = 0.0
		return
	var busy: bool = dialog_active or Game.lock_count > 0 or timer_label.text != "" or _cine_k > 0.01
	if not busy:
		_obj_flash = maxf(0.0, _obj_flash - delta)
	var pp: Vector3 = p.global_position
	var tgt: Vector3 = objective_target()
	var step: float = 12.0 if bool(p.in_boat) else 4.0
	if tgt != Vector3.INF:
		if _guide_tgt == Vector3.INF or tgt.distance_to(_guide_tgt) > 1.0:
			_guide_tgt = tgt      # a new destination: progress counts from here
			_guide_best = INF
		var d := Vector2(tgt.x - pp.x, tgt.z - pp.z).length()
		if d < _guide_best - step:
			_guide_best = d
			if not _guide_on:
				_guide_idle = 0.0
		if _guide_on and d < _guide_from - step * 3.0:
			_guide_reset()       # clearly on the way: the hint steps back
		if not _guide_on:
			_guide_from = d
	else:
		_guide_tgt = Vector3.INF
		if _guide_anchor == Vector3.INF:
			_guide_anchor = pp
		elif pp.distance_to(_guide_anchor) > 8.0:
			_guide_reset()
			_guide_anchor = pp
	if busy:
		_guide_idle = 0.0
	else:
		_guide_idle += delta
	if not _guide_on and _guide_idle >= GUIDE_AFTER and obj != "":
		_guide_on = true
		_guide_anchor = pp
	guide_k = move_toward(guide_k, 1.0 if _guide_on and not busy else 0.0, delta * 1.5)
	var oa: float = maxf(guide_k, clampf(_obj_flash / 0.6, 0.0, 1.0))
	objective_label.modulate.a = 0.0 if dialog_active else oa


var _tip_play_t := 0.0
var obj_on_foot := false   # objective_target() is a walking goal (arrow shows on foot too)
var _whistle: Node = null


## True while boat_whistle.gd is offering its "Whistle" prompt.
func _whistle_ready() -> bool:
	if _whistle == null or not is_instance_valid(_whistle):
		_whistle = null
		if Game.boat == null or not is_instance_valid(Game.boat):
			return false
		for n in Game.boat.get_children():
			if n.get_script() != null and str(n.get_script().resource_path).ends_with("boat_whistle.gd"):
				_whistle = n
				break
		if _whistle == null:
			return false
	return bool(_whistle.get("_ok"))


# ------------------------------------------------------------------ overlays

## D-pad left/right (1 / 3, mouse wheel) cycles the item slot in play.
func _cycle_input() -> void:
	if Game.player != null and is_instance_valid(Game.player) and Game.player.get("pik") != null:
		return   # Pikpik Island: the d-pad picks the troop (pikpik_mode.gd)
	var step := 0
	if Game.pressed("item_prev"):
		step = -1
	elif Game.pressed("item_next"):
		step = 1
	if step == 0:
		return
	# the same d-pad press also lands in nav_left/right: swallow it here
	Game.pressed("nav_left")
	Game.pressed("nav_right")
	if Game.cycle_items().is_empty():
		return
	var why := Game.cycle_blocked()
	if why != "":
		UI.play_ui("error")
		item_slot.show_wheel(0)
		return
	if Game.cycle_slot(step):
		UI.play_ui("tick")
		item_slot.show_wheel(step)
	else:
		item_slot.show_wheel(0)


var _hold := {}


## Menu navigation press with auto-repeat while held (0.38 s delay, then fast).
func _navp(a: String) -> bool:
	if Game.pressed(a):
		_hold[a] = -0.38
		return true
	if not Input.is_action_pressed(a):
		_hold.erase(a)
		return false
	if not _hold.has(a):
		return false
	_hold[a] = float(_hold[a]) + get_process_delta_time()
	if float(_hold[a]) >= 0.0:
		_hold[a] = -0.085
		return true
	return false


func _close_overlays() -> void:
	settings_open = false
	menu_open = false
	map_open = false
	menu.visible = false
	map_view.visible = false
	get_tree().paused = _paused_under_menu if _menu_over_dialog else false
	_menu_over_dialog = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.unlock_time = Game.now() + 0.2


## World position the current objective points at (Vector3.INF = none).
func objective_target() -> Vector3:
	obj_on_foot = false
	if Game.flag("citadel_risen"):
		return CITADEL_POS
	if not Game.flag("keeps_open"):
		# Gullhaven chapter: the home island knows the next step
		var home = Game.main.get("home") if Game.main != null and is_instance_valid(Game.main) else null
		if home != null and is_instance_valid(home) and home.has_method("objective_point"):
			var hp: Vector3 = home.objective_point()
			obj_on_foot = hp != Vector3.INF and not Game.objective.begins_with("Sail to")
			return hp
		return Vector3.INF
	var p = Game.player
	var from := Vector3.ZERO
	if p != null and is_instance_valid(p):
		from = p.global_position
	var best := Vector3.INF
	var bd := INF
	for k in STORY.remaining():
		var c: Vector2i = STORY.CELLS[k]
		var w: Vector3 = Game.cell_center(c.x, c.y)
		var d := Vector2(w.x - from.x, w.z - from.z).length()
		if d < bd:
			bd = d
			best = w
	return best


func _journal_text() -> String:
	var t := ""
	t += "CURRENT GOAL\n   " + (Game.objective if Game.objective != "" else "Explore!") + "\n\n"
	t += "WIND SIGILS   %d / 3\n" % STORY.sigils()
	for k in STORY.KEEPS:
		var st := "sealed"
		if Game.flag("sigil_" + k):
			st = "cleared  ✓"
		elif Game.flag("keeps_open"):
			st = "open"
		t += "   %s  -  %s\n" % [str(STORY.SHORT[k]), st]
	if Game.flag("citadel_risen"):
		t += "   Gloam Citadel: risen\n"
	return t


## Side quests as text: active first, then finished.
func _quests_text() -> String:
	var qs: Array = STORY.side_quests()
	if qs.is_empty():
		return "SIDE QUESTS\n   None yet."
	var t := "SIDE QUESTS\n"
	for want in ["active", "done"]:
		for q in qs:
			if str(q["state"]) != want:
				continue
			t += ("   ★ " if want == "active" else "   ✓ ") + str(q["title"]) + "  (" + str(q["where"]) + ")\n"
			if want == "active":
				t += "      " + str(q["text"]) + "\n"
	return t


# ------------------------------------------------------------------ pause menu

## over_dialog: opened on top of a dialog (see _process): System tab only, and
## Resume hands straight back to the dialog.
var _menu_over_dialog := false
var _paused_under_menu := false


func _open_menu(over_dialog: bool = false) -> void:
	_paused_under_menu = get_tree().paused
	_menu_over_dialog = over_dialog
	menu_open = true
	UI.play_ui("open")
	menu.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.pressed("tab_prev")
	Game.pressed("tab_next")
	# a press left over from play (✕ / Space is jump AND confirm, ○ is roll AND
	# cancel) must not pick a menu row or shut the menu the moment it opens
	Game.pressed("confirm")
	Game.pressed("cancel")
	menu_entries.clear()
	for id in Game.items:
		menu_entries.append(id)
	menu_entries.append_array(load("res://scripts/ship_upgrades.gd").menu_entries())   # SHIP section (naval yard)
	menu_idx = maxi(0, menu_entries.find(Game.slot_item))
	settings_open = false
	sys_confirm = false
	sys_idx = 0
	tab = TABS.find("system") if over_dialog else 0
	_build_tab()
	for i in tab_cells.size():
		tab_cells[i].modulate.a = 0.3 if over_dialog and i != tab else 1.0
	menu.pivot_offset = menu.size * 0.5
	menu.scale = Vector2(0.94, 0.94)
	menu.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(menu, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(menu, "modulate:a", 1.0, 0.12)


func _set_tab(i: int) -> void:
	var n := (i + TABS.size()) % TABS.size()
	if n == tab or _menu_over_dialog:
		return
	tab = n
	settings_open = TABS[tab] == "settings"
	sys_confirm = false
	UI.play_ui("page")
	_build_tab()


func _build_tab() -> void:
	for i in tab_cells.size():
		var on: bool = i == tab
		var sb := UI.panel(UI.GOLD if on else Color(1, 1, 1, 0.06), UI.INK if on else Color(1, 1, 1, 0.15), 14, 3, 10)
		sb.shadow_size = 0
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		tab_cells[i].add_theme_stylebox_override("panel", sb)
		var l: Label = tab_cells[i].get_child(0)
		l.label_settings.font_color = UI.INK if on else Color.WHITE
		l.label_settings.outline_size = 0 if on else 5
	for c in menu_content.get_children():
		c.queue_free()
	menu_list = null
	menu_desc = null
	setting_rows.clear()
	setting_info = null
	var foot: Array = []
	match TABS[tab]:
		"items":
			_build_items()
			foot = [["nav", "Choose"], ["confirm", "Equip"], ["item_prev", ""], ["item_next", "Switch in play"], ["cancel", "Close"]]
		"chart":
			var mv := W.MapView.new()
			mv.embedded = true
			mv.font = font
			mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mv.set_anchors_preset(Control.PRESET_FULL_RECT)
			menu_content.add_child(mv)
			menu_chart = mv
			foot = [["tab_prev", ""], ["tab_next", "Tabs"], ["cancel", "Close"]]
		"journal":
			_build_journal()
			foot = [["tab_prev", ""], ["tab_next", "Tabs"], ["cancel", "Close"]]
		"settings":
			_build_settings(menu_content, Vector2(20, 0), Vector2(720, 580))
			foot = [["nav", "Choose / change"], ["confirm", "Toggle"], ["cancel", "Close"]]
		"controls":
			_build_controls()
			foot = [["tab_prev", ""], ["tab_next", "Tabs"], ["cancel", "Close"]]
		"coop":   # couch co-op (coop.gd)
			preload("res://scripts/coop.gd").ensure().build_menu(self, menu_content)
			foot = [["nav", "Choose"], ["confirm", "Add / remove"], ["cancel", "Close"]]
		"photos":   # photo mode + gallery (photo_mode.gd)
			foot = preload("res://scripts/photo_mode.gd").build_tab(self)
		"system":
			_build_system()
			foot = [["nav", "Choose"], ["confirm", "Select"], ["cancel", "Close"]]
	menu_footer.set_items(foot)
	menu_content.modulate.a = 0.0
	create_tween().tween_property(menu_content, "modulate:a", 1.0, 0.12)


func _build_items() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 30)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_content.add_child(hb)
	var sc := ScrollContainer.new()
	sc.name = "ItemScroll"
	sc.custom_minimum_size = Vector2(484, 580)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hb.add_child(sc)
	menu_list = VBoxContainer.new()
	menu_list.custom_minimum_size = Vector2(470, 0)
	menu_list.add_theme_constant_override("separation", 2)
	sc.add_child(menu_list)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", UI.panel(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.12), 16, 2, 26))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(right)
	menu_desc = W.GlyphText.new()
	menu_desc.max_w = 640.0
	menu_desc.fs = 21
	menu_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_desc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right.add_child(menu_desc)
	_draw_menu()


func _draw_menu() -> void:
	if menu_list == null or not is_instance_valid(menu_list):
		return
	menu_idx = clampi(menu_idx, 0, maxi(menu_entries.size() - 1, 0))
	for c in menu_list.get_children():
		c.queue_free()
	for i in menu_entries.size():
		var e: String = str(menu_entries[i])
		var row := W.ListRow.new()
		row.text = str(Game.ITEMS[e][0]) if Game.ITEMS.has(e) else e
		row.icon_id = e
		row.tag = "IN SLOT" if Game.slot_item == e else ""
		row.selected = i == menu_idx
		row.dim = not (e in Game.SLOTTABLE)
		row.custom_minimum_size = Vector2(470, 42)
		var idx := i
		row.hovered.connect(func() -> void:
			if menu_idx != idx:
				menu_idx = idx
				UI.play_ui("move")
				_draw_menu())
		menu_list.add_child(row)
	var isc := menu_content.find_child("ItemScroll", true, false) as ScrollContainer
	if isc != null and not menu_entries.is_empty() and menu_idx < menu_entries.size():
		isc.call_deferred("ensure_control_visible", menu_list.get_child(menu_list.get_child_count() - menu_entries.size() + menu_idx))
	if menu_entries.is_empty():
		menu_desc.set_text("No items.")
		return
	var sel: String = str(menu_entries[menu_idx])
	var d := str(Game.ITEMS[sel][1]) if Game.ITEMS.has(sel) else ""
	var nm := str(Game.ITEMS[sel][0]) if Game.ITEMS.has(sel) else sel
	if sel in Game.SLOTTABLE:
		if Game.slot_item == sel:
			d += "\n\nEquipped.  {item} Use"
		else:
			d += "\n\n{confirm} Equip"
	else:
		d += "\n\nAlways equipped."
	menu_desc.set_text(nm.to_upper() + "\n\n" + d)


func _build_journal() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 30)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_content.add_child(hb)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(760, 570)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.name = "JournalScroll"
	hb.add_child(sc)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 14)
	sc.add_child(lv)
	var l := _label(_journal_text(), 21, Color.WHITE, 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(730, 0)
	lv.add_child(l)
	var q := _label(_quests_text(), 19, Color.WHITE, 4)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.custom_minimum_size = Vector2(730, 0)
	lv.add_child(q)
	var acts := _label(load("res://scripts/activities.gd").journal_text(), 19, Color.WHITE, 4)   # UX agent: per-island activities with ticks
	acts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	acts.custom_minimum_size = Vector2(730, 0)
	lv.add_child(acts)
	# right: completion, gem shards, extras
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(right)
	if true:
		var c: Dictionary = STORY.completion()
		var pc := UI.label("%d%%" % int(c["percent"]), 48, UI.GOLD, 10, UI.font_title())
		right.add_child(_label("COMPLETION", 17, UI.SKY, 5))
		right.add_child(pc)
		for part in c["parts"]:
			var have := int(part["have"])
			var tot := int(part["total"])
			var row := _label("%s   %d / %d" % [str(part["label"]), have, tot], 17, UI.GOLD_SOFT if have >= tot else Color.WHITE, 4)
			right.add_child(row)
	if true:
		right.add_child(_label(" ", 6))
		var sh := HBoxContainer.new()
		sh.add_theme_constant_override("separation", 10)
		right.add_child(sh)
		var gem := W.ShardGem.new()
		gem.pieces = int(STORY.shard_pieces())
		gem.custom_minimum_size = Vector2(48, 48)
		sh.add_child(gem)
		var sl := _label("Gem Shards  %d / 4" % int(STORY.shard_pieces()), 18, Color.WHITE, 4)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sh.add_child(sl)
		var hats: Array = []
		for h in STORY.cosmetics_owned():
			hats.append(str(STORY.COSMETICS[h][0]) + (" (worn)" if STORY.worn_hat() == h else ""))
		if not hats.is_empty():
			var hl := _label("Hats: " + ", ".join(hats), 17, Color.WHITE, 4)
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.custom_minimum_size = Vector2(380, 0)
			right.add_child(hl)


func _journal_scroll(d: int) -> void:
	var sc := menu_content.find_child("JournalScroll", true, false) as ScrollContainer
	if sc != null:
		sc.scroll_vertical += d * 80


func _build_controls() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 1)
	grid.position = Vector2(10, 0)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_content.add_child(grid)
	var br: String = Game.effective_pad_brand()
	var xb := br == "xbox"
	var ns := br == "nintendo"
	var rows := [
		["", "KEYBOARD & MOUSE", "CONTROLLER (" + ("XBOX" if xb else ("SWITCH" if ns else "PS")) + ")"],
		["Move", "WASD", "Left stick"],
		["Camera", "Mouse / Arrows", "Right stick"],
		["Jump", "Space", "A" if xb else ("B" if ns else "✕")],
		["Roll / dodge", "Ctrl", "B" if xb else ("A" if ns else "○")],
		["Crouch", "C / Mouse back", "RT" if xb else ("ZR" if ns else "R2")],
		["Sprint", "Shift", ("RB" if xb else ("R" if ns else "R1")) + " or L3"],
		["Sword", "Left click", "X" if xb else ("Y" if ns else "□")],
		["Aim / shoot", "Right click / Left click", "LT / RT" if xb else ("ZL / ZR" if ns else "L2 / R2")],
		["Lock-on", "R / Middle click", "LB" if xb else ("L" if ns else "L1")],
		["Talk / interact", "E", "Y" if xb else ("X" if ns else "△")],
		["Use item", "Q / F", "D-pad up / " + ("RS" if (xb or ns) else "R3")],
		["Switch item", "1 / 3 / Wheel", "D-pad left / right"],
		["Spout: fire (hold) / nozzle", "Q / X", ("RB" if xb else ("R" if ns else "R1")) + " / D-pad down"],
		["Pause menu", "Tab / Esc", "Menu" if xb else ("+" if ns else "Options")],
		["Sea chart", "M", "View" if xb else ("-" if ns else "Touchpad")],
		["Menu tabs", "Q / E", "LB / RB" if xb else ("L / R" if ns else "L1 / R1")],
		["Skip dialog (hold)", "Backspace", "B" if xb else ("A" if ns else "○")],
	]
	for i in rows.size():
		for j in 3:
			var col := Color.WHITE
			if i == 0:
				col = UI.SKY
			elif j == 0:
				col = UI.GOLD_SOFT
			grid.add_child(_label(str(rows[i][j]), 16 if i == 0 else 19, col, 4))
	# moves + sailing, right column
	var right := VBoxContainer.new()
	right.position = Vector2(790, 0)
	right.add_theme_constant_override("separation", 4)
	menu_content.add_child(right)
	right.add_child(_label("MOVES", 16, UI.SKY, 4))
	for m in [["Backflip", "Crouch + Jump"], ["Long jump", "Run, Crouch + Jump"], ["Side flip", "Turn back + Jump"],
			["Triple jump", "Jump x3 while running"], ["Wall kick", "Jump at a wall, Jump"], ["Ground pound", "Crouch in the air"],
			["Dive", "Attack in the air"], ["Hang glider", "Steer, fwd dive, back climb"], ["Finisher", "Sword x3"], ["Spin attack", "Hold Attack, release"], ["Switch target", "Locked on: flick camera"]]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		var n := _label(str(m[0]), 19, UI.GOLD_SOFT, 4)
		n.custom_minimum_size = Vector2(150, 0)
		hb.add_child(n)
		hb.add_child(_label(str(m[1]), 19, Color.WHITE, 4))
		right.add_child(hb)
	right.add_child(_label(" ", 8))
	right.add_child(_label("SAILING", 16, UI.SKY, 4))
	right.add_child(_label("Roll: sail up / down   Jump: hop", 19, Color.WHITE, 4))
	right.add_child(_label("Straight course: tailwind", 19, Color.WHITE, 4))
	right.add_child(_label("Sail with the wind: faster", 19, Color.WHITE, 4))
	right.add_child(_label("Attack: cannon*   Sprint: broadside*", 19, Color.WHITE, 4))
	right.add_child(_label("D-pad down: harpoon*   (*Naval Yard)", 19, Color.WHITE, 4))
	var pad := _label("Controller: " + (Game.pad_name if Game.pad_name != "" else "none detected") + (" (generic mapping)" if Game.pad_name != "" and not Game.pad_known else ""), 16, UI.DIM, 4)
	pad.position = Vector2(790, 545)
	menu_content.add_child(pad)


const SYS_ROWS := ["Resume", "Save game", "Reset island", "Quit to title", "Quit to desktop"]


func _build_system() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.position = Vector2(360, 120)
	vb.custom_minimum_size = Vector2(500, 0)
	menu_content.add_child(vb)
	menu_list = null
	var reset: bool = sys_quit_kind == "reset"
	var entries: Array = SYS_ROWS if not sys_confirm else ["Yes, reset" if reset else "Yes, quit", "No, keep playing"]
	if sys_confirm:
		var ask := "Reset island? You'll be back in your boat, just offshore." if reset else ("Return to title?" if sys_quit_kind == "title" else "Quit to desktop?")
		var q := _label(ask + " Progress is saved.", 24, UI.GOLD_SOFT, 6)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(q)
	for i in entries.size():
		var row := W.ListRow.new()
		row.text = str(entries[i])
		row.centered = true
		row.fs = 28
		row.selected = i == sys_idx
		row.custom_minimum_size = Vector2(500, 54)
		var idx := i
		row.hovered.connect(func() -> void:
			if sys_idx != idx:
				sys_idx = idx
				UI.play_ui("move")
				_build_tab())
		vb.add_child(row)
	var info := _label("Autosaves often.", 18, UI.DIM, 4)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_label(" ", 18))
	vb.add_child(info)


func _menu_input() -> void:
	# tabs first: E is also confirm/interact, so swallow those with it
	if Game.pressed("tab_next"):
		Game.pressed("confirm")
		Game.pressed("interact")
		_set_tab(tab + 1)
		return
	if Game.pressed("tab_prev"):
		_set_tab(tab - 1)
		return
	var t: String = TABS[tab]
	if t == "coop":   # couch co-op (coop.gd)
		if not preload("res://scripts/coop.gd").ensure().menu_input(self):
			UI.play_ui("close")
			_close_overlays()
		return
	if t == "settings":
		if not _settings_input():
			_close_overlays()
			UI.play_ui("close")
		return
	if Game.pressed("menu") or Game.pressed("cancel"):
		if t == "system" and sys_confirm:
			sys_confirm = false
			sys_idx = 0
			UI.play_ui("back")
			_build_tab()
			return
		UI.play_ui("close")
		_close_overlays()
		return
	var lr := 0
	if t == "chart":
		pass   # left / right move the chart's pointer there; L1 / R1 change tabs
	elif Game.pressed("nav_left"):
		lr = -1
	elif Game.pressed("nav_right"):
		lr = 1
	if lr != 0:
		_set_tab(tab + lr)
		return
	match t:
		"photos":   # photo mode + gallery (photo_mode.gd)
			preload("res://scripts/photo_mode.gd").tab_input(self)
		"chart":
			menu_chart.drive(self)
		"items":
			if menu_entries.is_empty():
				return
			if _navp("nav_up"):
				menu_idx = (menu_idx - 1 + menu_entries.size()) % menu_entries.size()
				_draw_menu()
				UI.play_ui("move")
			elif _navp("nav_down"):
				menu_idx = (menu_idx + 1) % menu_entries.size()
				_draw_menu()
				UI.play_ui("move")
			elif Game.pressed("confirm"):
				var sel: String = str(menu_entries[clampi(menu_idx, 0, menu_entries.size() - 1)])
				if sel in Game.SLOTTABLE:
					Game.slot_item = sel
					UI.play_ui("confirm")
					_refresh()
				else:
					UI.play_ui("error")
				_draw_menu()
		"system":
			var n := 2 if sys_confirm else SYS_ROWS.size()
			if _navp("nav_up"):
				sys_idx = (sys_idx - 1 + n) % n
				UI.play_ui("move")
				_build_tab()
			elif _navp("nav_down"):
				sys_idx = (sys_idx + 1) % n
				UI.play_ui("move")
				_build_tab()
			elif Game.pressed("confirm"):
				UI.play_ui("confirm")
				if sys_confirm:
					if sys_idx == 0:
						if sys_quit_kind == "reset":
							_reset_island()
							return
						Game.save_game()
						if sys_quit_kind == "title":
							quit_to_title()
						else:
							get_tree().quit()
					else:
						sys_confirm = false
						sys_idx = 0
						_build_tab()
					return
				match sys_idx:
					0:
						_close_overlays()
					1:
						Game.save_game()
						if Game.started and Game.save_enabled:
							saved()
							toast("Game saved.")
						else:
							toast("Nothing to save yet.")
					2, 3, 4:
						if sys_idx != 2:
							Game.save_game()
						sys_quit_kind = ["reset", "title", "desktop"][sys_idx - 2]
						sys_confirm = true
						sys_idx = 1
						_build_tab()
		"journal":
			if _navp("nav_up"):
				_journal_scroll(-1)
			elif _navp("nav_down"):
				_journal_scroll(1)
			Game.pressed("confirm")
		_:
			Game.pressed("confirm")
			Game.pressed("nav_up")
			Game.pressed("nav_down")


# ------------------------------------------------------------------ settings (shared)

func _build_settings(parent: Control, pos: Vector2, sz: Vector2) -> void:
	var hb := HBoxContainer.new()
	hb.position = pos
	hb.add_theme_constant_override("separation", 30)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(hb)
	setting_scroll = ScrollContainer.new()
	setting_scroll.custom_minimum_size = Vector2(sz.x + 14.0, sz.y)
	setting_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hb.add_child(setting_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	list.custom_minimum_size = Vector2(sz.x, 0)
	setting_scroll.add_child(list)
	setting_rows.clear()
	for i in SETTING_ROWS.size():
		var key: String = SETTING_ROWS[i]
		var row := W.SettingRow.new()
		row.header = key.begins_with("#")
		row.custom_minimum_size = Vector2(sz.x, 27 if row.header else 30)
		var idx := i
		row.hovered.connect(func() -> void:
			if set_idx != idx:
				set_idx = idx
				UI.play_ui("move")
				_draw_settings())
		row.clicked.connect(func(fx: float) -> void: _setting_click(idx, fx))
		list.add_child(row)
		setting_rows.append(row)
	if sz.x < 1000.0 and parent == menu_content:
		setting_info = _label("", 19, Color.WHITE, 4)
		setting_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		setting_info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		setting_info.custom_minimum_size = Vector2(1180 - sz.x - 60, 0)
		hb.add_child(setting_info)
	if SETTING_ROWS[set_idx].begins_with("#"):
		set_idx += 1
	_draw_settings()


func _setting_value(key: String) -> Array:
	var v = Game.settings.get(key)
	match key:
		"mouse_sens":
			return ["Mouse sensitivity", "%.1fx" % float(v), (float(v) - 0.2) / 2.8]
		"pad_cam_speed":
			return ["Controller camera speed", "%.1fx" % float(v), (float(v) - 0.2) / 2.8]
		"invert_x":
			return ["Invert camera X", "On" if v else "Off", -1.0]
		"invert_y":
			return ["Invert camera Y", "On" if v else "Off", -1.0]
		"master_vol":
			return ["Master volume", "%d%%" % int(round(float(v) * 100.0)), float(v)]
		"music_vol":
			return ["Music", "%d%%" % int(round(float(v) * 100.0)), float(v)]
		"sfx_vol":
			return ["Sound effects", "%d%%" % int(round(float(v) * 100.0)), float(v)]
		"voice_vol":
			return ["Voices", "%d%%" % int(round(float(v) * 100.0)), float(v)]
		"ambience_vol":
			return ["Ambience", "%d%%" % int(round(float(v) * 100.0)), float(v)]
		"fullscreen":
			return ["Fullscreen", "On" if v else "Off", -1.0]
		"rumble":
			return ["Controller rumble", "On" if v else "Off", -1.0]
		"tips":
			return ["Control tips", "On" if v else "Off", -1.0]
		"text_speed":
			return ["Text speed", str(v).capitalize(), -1.0]
		"gfx":
			return ["Graphics quality", str(v).capitalize(), -1.0]
		"ui_scale":
			return ["HUD & menu size", "%d%%" % int(round(float(v) * 100.0)), -1.0]
		"dyn_res":
			return ["Dynamic resolution", "On" if v else "Off", -1.0]
		"vsync":
			return ["VSync", "On" if v else "Off", -1.0]
		"show_fps":
			return ["FPS counter", "On" if v else "Off", -1.0]
		"text_size":
			return ["Text size", "Large" if str(v) == "large" else "Normal", -1.0]
		"glyphs":
			var names := {"auto": "Auto (Detect Pad)", "playstation": "Auto (PlayStation)", "xbox": "Auto (Xbox)", "nintendo": "Auto (Nintendo)", "ps5": "Always PlayStation", "keyboard": "Always keyboard"}
			return ["Button prompts", str(names.get(str(v), str(v))), -1.0]
		"@reset_tips":
			return ["Show all control tips again", "", -1.0]
	return [key.substr(1), "", -1.0]


const SETTING_INFO := {
	"master_vol": "Overall volume.",
	"music_vol": "Music volume.",
	"sfx_vol": "Sound effects volume.",
	"voice_vol": "Character voices.",
	"ambience_vol": "Waves, wind, birds.",
	"mouse_sens": "Mouse camera speed.",
	"pad_cam_speed": "Right stick camera speed.",
	"invert_x": "Flip horizontal camera.",
	"invert_y": "Flip vertical camera.",
	"fullscreen": "Fullscreen or windowed.",
	"rumble": "Controller vibration.",
	"tips": "First-time control hints.",
	"text_size": "Bigger dialog and message text.",
	"gfx": "Low: faster, softer image. High: sharpest shadows.",
	"vsync": "Sync to the monitor. Off can tear but lowers input lag.",
	"show_fps": "Frames per second, top right.",
	"dyn_res": "Lowers render resolution when the game slows down.",
	"ui_scale": "Bigger HUD and menus for TVs, smaller for desks.",
	"text_speed": "Dialog speed. Hold {skip} to fast-forward.",
	"glyphs": "Button icons. Auto follows your last input.",
	"@reset_tips": "Show every hint again.",
}


func _draw_settings() -> void:
	for i in setting_rows.size():
		var key: String = SETTING_ROWS[i]
		var row = setting_rows[i]
		if not is_instance_valid(row):
			continue
		if key.begins_with("#"):
			row.text = key.substr(1)
		else:
			var sv := _setting_value(key)
			row.text = str(sv[0])
			row.value = str(sv[1])
			row.frac = float(sv[2])
		row.selected = i == set_idx
		row.queue_redraw()
	if setting_scroll != null and is_instance_valid(setting_scroll) and set_idx < setting_rows.size():
		var sel_row: Control = setting_rows[set_idx]
		# keep the header above the first row visible too
		setting_scroll.call_deferred("ensure_control_visible", setting_rows[maxi(set_idx - 1, 0)] if set_idx <= 1 else sel_row)
	if setting_info != null and is_instance_valid(setting_info):
		var key2: String = SETTING_ROWS[set_idx]
		setting_info.text = str(_setting_value(key2)[0]).to_upper() + "\n\n" + Game.fmt(str(SETTING_INFO.get(key2, ""))) + "\n\n\nSaved automatically."


## Returns false when the player backs out.
func _settings_input() -> bool:
	if Game.pressed("cancel") or Game.pressed("menu"):
		return false
	var n := SETTING_ROWS.size()
	if _navp("nav_up"):
		set_idx = (set_idx - 1 + n) % n
		if SETTING_ROWS[set_idx].begins_with("#"):
			set_idx = (set_idx - 1 + n) % n
		UI.play_ui("move")
		_draw_settings()
		return true
	if _navp("nav_down"):
		set_idx = (set_idx + 1) % n
		if SETTING_ROWS[set_idx].begins_with("#"):
			set_idx = (set_idx + 1) % n
		UI.play_ui("move")
		_draw_settings()
		return true
	var dirn := 0
	if _navp("nav_left"):
		dirn = -1
	elif _navp("nav_right"):
		dirn = 1
	elif Game.pressed("confirm"):
		dirn = 1
	if dirn != 0:
		_change_setting(SETTING_ROWS[set_idx], dirn)
	return true


func _setting_click(idx: int, fx: float) -> void:
	set_idx = idx
	var key: String = SETTING_ROWS[idx]
	Game.pressed("confirm")   # the click is handled here, not as a confirm
	var v = Game.settings.get(key)
	if key.ends_with("_vol") and fx >= 0.0 and fx <= 1.0:
		Game.settings[key] = snappedf(fx, 0.05)
		_apply_setting()
	elif (key == "mouse_sens" or key == "pad_cam_speed") and fx >= 0.0 and fx <= 1.0:
		Game.settings[key] = snappedf(0.2 + fx * 2.8, 0.1)
		_apply_setting()
	else:
		_change_setting(key, -1 if fx < 0.0 else 1)
	var _u = v


func _change_setting(key: String, dirn: int) -> void:
	if key.begins_with("#"):
		return
	var v = Game.settings.get(key)
	match key:
		"mouse_sens", "pad_cam_speed":
			Game.settings[key] = clampf(snappedf(float(v) + 0.1 * dirn, 0.1), 0.2, 3.0)
		"master_vol", "music_vol", "sfx_vol", "voice_vol", "ambience_vol":
			Game.settings[key] = clampf(snappedf(float(v) + 0.1 * dirn, 0.05), 0.0, 1.0)
		"ui_scale":
			var us := [0.9, 1.0, 1.1]
			var ui := 1
			for i in us.size():
				if absf(float(us[i]) - float(v)) < 0.01:
					ui = i
			Game.settings[key] = us[clampi(ui + dirn, 0, us.size() - 1)]
		"gfx":
			var gq := ["low", "medium", "high"]
			Game.settings[key] = gq[(maxi(gq.find(str(v)), 0) + dirn + 3) % 3]
		"invert_x", "invert_y", "fullscreen", "rumble", "tips", "vsync", "show_fps", "dyn_res":
			Game.settings[key] = not bool(v)
		"text_size":
			Game.settings[key] = "normal" if str(v) == "large" else "large"
		"text_speed":
			var i := TEXT_SPEEDS.find(str(v))
			Game.settings[key] = TEXT_SPEEDS[(maxi(i, 0) + dirn + TEXT_SPEEDS.size()) % TEXT_SPEEDS.size()]
		"glyphs":
			var j := GLYPH_MODES.find(str(v))
			Game.settings[key] = GLYPH_MODES[(maxi(j, 0) + dirn + GLYPH_MODES.size()) % GLYPH_MODES.size()]
		"@reset_tips":
			Game.settings["tips_seen"] = ""
			Game.settings["tips"] = true
			toast("Tips reset.")
	_apply_setting()
	if key == "rumble" and bool(Game.settings["rumble"]):
		Game.rumble(0.4, 0.2, 0.2)


func _apply_setting() -> void:
	Game.apply_settings()
	Game.save_settings()
	UI.play_ui("confirm")
	_draw_settings()


# ------------------------------------------------------------------ title

func _build_title() -> void:
	title = Control.new()
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title)
	title_art = _full(W.TitleArt.new())
	title.add_child(title_art)
	title_prompt = W.GlyphText.new()
	title_prompt.max_w = 1000.0
	title_prompt.fs = 30
	title_prompt.center = true
	title_prompt.outline = 10
	title_prompt.color = UI.GOLD
	title_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(title_prompt, 0.5, 1, -500, -250, 1000, 50)
	title.add_child(title_prompt)
	title_menu = VBoxContainer.new()
	title_menu.add_theme_constant_override("separation", 6)
	_anchor(title_menu, 0.5, 1, -600, -420, 576, 340)
	title.add_child(title_menu)
	# Right-side game info card shown while hovering/selecting games on the top launcher
	title_info_panel = PanelContainer.new()
	title_info_panel.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.08, 0.20, 0.93), UI.GOLD, 20, 4, 18))
	title_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(title_info_panel, 0.5, 1, -8, -500, 648, 424)
	title_info_panel.visible = false
	title.add_child(title_info_panel)
	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 6)
	info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_info_panel.add_child(info_vb)
	title_info_name = UI.label("", 28, UI.GOLD, 7, UI.font_title())
	title_info_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(title_info_name)
	title_info_meta = _label("", 19, Color("8fe6ff"), 4)
	title_info_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(title_info_meta)
	var info_div := ColorRect.new()
	info_div.custom_minimum_size = Vector2(0, 2)
	info_div.color = Color(UI.GOLD, 0.38)
	info_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vb.add_child(info_div)
	title_info_desc = _label("", 21, Color("fff6e0"), 5)
	title_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(title_info_desc)
	var info_sp := Control.new()
	info_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vb.add_child(info_sp)
	var clips_row := HBoxContainer.new()
	clips_row.add_theme_constant_override("separation", 14)
	clips_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vb.add_child(clips_row)
	title_info_previews.clear()
	for ci in 2:
		var pv := W.AnimPreview.new()
		pv.custom_minimum_size = Vector2(284, 160)
		pv.frames = 10
		pv.fps = 7.5
		pv.phase = float(ci) * 0.45
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clips_row.add_child(pv)
		title_info_previews.append(pv)
	title_info_updated = _label("", 13, Color("9eb4d6"), 3)
	title_info_updated.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_vb.add_child(title_info_updated)
	title_footer = W.GlyphRow.new()
	# clicking the footer ("Back") backs out of sub-menus with a mouse
	title_footer.mouse_filter = Control.MOUSE_FILTER_STOP
	title_footer.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and title_state in ["goober", "settings", "credits", "confirm_new", "runs", "johnbox"]:
			Game.pressed("confirm")
			Game._press_ms["cancel"] = Time.get_ticks_msec()
			Game._press_frame["cancel"] = Engine.get_physics_frames())
	_anchor(title_footer, 0.5, 1, -500, -60, 1000, 40)
	title.add_child(title_footer)
	title_pad = _label("", 16, Color(UI.SKY, 0.85), 4)
	title_pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_anchor(title_pad, 1, 1, -720, -34, 700, 26)
	title.add_child(title_pad)
	var ver := _label("v1.0", 16, Color(1, 1, 1, 0.5), 4)
	_anchor(ver, 0, 1, 20, -34, 200, 26)
	title.add_child(ver)
	# Corner 0..100% archipelago loading wheel (shown only on the Goober Lagoon page)
	title_load_wheel = W.LoadWheel.new()
	title_load_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(title_load_wheel, 1, 0, -238, 24, 214, 60)
	title_load_wheel.visible = false
	title.add_child(title_load_wheel)
	# settings / credits panel
	title_panel = PanelContainer.new()
	title_panel.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.07, 0.18, 0.96), UI.GOLD, 22, 5, 28))
	_anchor(title_panel, 0.5, 0.5, -480, -390, 960, 730)
	title_panel.visible = false
	title.add_child(title_panel)
	credits_clip = Control.new()
	credits_clip.clip_contents = true
	_anchor(credits_clip, 0.5, 0.5, -480, -380, 960, 700)
	credits_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credits_clip.visible = false
	title.add_child(credits_clip)
	credits_label = _label(_credits_text(), 28, Color("fff3d6"), 8)
	credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_label.size = Vector2(960, 10)
	credits_clip.add_child(credits_label)


## Title-screen credits. Placeholders in [BRACKETS] / ___ are for the
## makers to fill in (see WRITING_NEEDED.md).
const TITLE_CREDITS := """GOOBER LAGOON



Made by
Kieran and family!



Starring

Wren
Rook
Old Rudder
Squall



Built with Godot Engine"""


func _credits_text() -> String:
	return TITLE_CREDITS


func _open_title() -> void:
	title_open = true
	title.visible = true
	if _banner_tw != null and _banner_tw.is_valid():
		_banner_tw.kill()
	banner_card.modulate.a = 0.0
	banner_card.visible = false
	_title_t0 = Game.now()
	title_art.t0 = Game.now()
	title_panel.visible = false
	credits_clip.visible = false
	title_prompt.set_text("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	call_deferred("_title_live_begin")
	title_idx = 0
	_title_main()
	# boot: quick smooth fade up from black straight onto the Game Selector
	fade_rect.color.a = 1.0
	_boot_tw = create_tween()
	_boot_tw.tween_property(fade_rect, "color:a", 0.0, 0.85)


## Live flyover: unpause the world (Wren frozen) and drift the cutscene
## camera around Old Rudder at the Gullhaven dock at sunset.
func _title_live_begin() -> void:
	if not title_open or _title_live:
		return
	var p = Game.player
	if p == null or not is_instance_valid(p) or Game.rig == null or Game.boat == null:
		return
	_title_live = true
	p.process_mode = Node.PROCESS_MODE_DISABLED
	if Game.main != null and "time_of_day" in Game.main:
		_saved_tod = float(Game.main.time_of_day)
		Game.main.time_of_day = 17.9
	get_tree().paused = false
	_title_cam(0.0)


func _title_live_end() -> void:
	_title_live = false
	var p = Game.player
	if p != null and is_instance_valid(p):
		p.process_mode = Node.PROCESS_MODE_INHERIT
	if Game.rig != null and is_instance_valid(Game.rig):
		Game.rig.end_cine()
	if Game.main != null and _saved_tod >= 0.0 and "time_of_day" in Game.main:
		Game.main.time_of_day = _saved_tod
	_saved_tod = -1.0


func _title_cam(t: float) -> void:
	if Game.boat == null or not is_instance_valid(Game.boat) or Game.rig == null:
		return
	var c: Vector3 = Game.boat.global_position
	var a := 2.3 + t * 0.045
	var r := 21.0 + sin(t * 0.13) * 3.0
	var pos := c + Vector3(cos(a) * r, 7.5 + sin(t * 0.21) * 1.5, sin(a) * r)
	# frame Old Rudder in the lower right third, clear of the logo and menu
	var fwd := Vector3(c.x - pos.x, 0.0, c.z - pos.z).normalized()
	var right := fwd.cross(Vector3.UP)
	var look := c + Vector3(0, 4.5, 0) - right * 8.0
	Game.rig.cine(pos, look)


func _title_tick(_delta: float) -> void:
	if _title_live:
		_title_cam(Game.now() - _title_t0)
		var p = Game.player
		if p != null and is_instance_valid(p) and "invuln" in p:
			p.invuln = 1.0
	if _starting:
		return
	if title_load_wheel != null:
		var show_wheel := title_state in ["goober", "runs", "confirm_new"]
		title_load_wheel.visible = show_wheel
		if show_wheel and Game.main != null and is_instance_valid(Game.main) and Game.main.has_method("boot_progress"):
			title_load_wheel.target_pct = float(Game.main.boot_progress())
	if Game.pad_name != "":
		title_pad.text = "Controller: " + Game.pad_name + ("" if Game.pad_known else "  (generic mapping)")
	else:
		title_pad.text = "Keyboard & mouse"
	match title_state:
		"logo":
			_title_main()
		"main", "goober":
			_title_menu_input()
		"settings":
			if not _settings_input():
				UI.play_ui("back")
				_title_goober(title_entries.find("settings"))
		"credits":
			credits_label.position.y -= _delta * 60.0 * (4.0 if Input.is_action_pressed("confirm") else 1.0)
			if credits_label.position.y < -credits_label.get_minimum_size().y:
				credits_label.position.y = credits_clip.size.y
			if Game.pressed("cancel") or Game.pressed("menu"):
				UI.play_ui("back")
				_title_goober(title_entries.find("credits"))
		"confirm_new", "runs":
			_title_menu_input()
		"johnbox":
			_johnbox_input()


func _title_footer() -> void:
	match title_state:
		"logo":
			title_footer.set_items([])
		"main", "goober", "confirm_new", "runs":
			title_footer.set_items([["nav", "Choose"], ["confirm", "Select"]] + ([["cancel", "Back"]] if title_state != "main" else []))
		"johnbox":
			title_footer.set_items(johnbox.hints() if johnbox != null else [])
		"settings":
			title_footer.set_items([["nav", "Choose / change"], ["confirm", "Toggle"], ["cancel", "Back"]])
		"credits":
			title_footer.set_items([["confirm", "Hold to speed up"], ["cancel", "Back"]])


const TITLE_GAME_INFO := {
	"goober": {
		"title": "GOOBER LAGOON",
		"meta": "Made by Kieran's friends & family   •   1–2 Players (Local Co-op)",
		"desc": "An explorable archipelago of vibe coded islands conjured by Kieran's friends and family — now with pre-explored full-archipelago Sea Chart, Mackerel Express Ghibli Seaplane (orange cat sushi steward + Hellfire missiles!), Hawk's Bay Skatepark (THPS2), Prism Run City (1st-person Mirror's Edge), Roll-a-Mari Atoll (Katamari), Crazy Cabby Isle, WW1 biplane, X-Wing solar system & 120-cat Cat Island! Text Kieran a paragraph describing your dream island in detail and I will add it!",
		"version": "v1.6",
		"updated": "Dec 24, 2026",
		"clips": ["res://assets/launcher_previews/goober_1.webp", "res://assets/launcher_previews/goober_2.webp"],
	},
	"johnbox": {
		"title": "JOHNBOX & TRIVIA SURVIVAL ISLAND",
		"meta": "1–12 Players (Party & Survival Trivia)",
		"desc": "NOW FULL PLAYABLE GAME! Pastel 12-node tropical survival board game (15+ days, wearable passives, 60 foods + tactical items, 16 weathers, 68 conditional encounters, & 6 Day-5 House-on-the-Hill rescue scenarios!) powered by Classic Trivia (3,010 Qs) AND MCAT Mode (1,430 CA-rigor Qs) + 2D & 3D Unsupervised NLP Atlases!",
		"version": "v1.0",
		"updated": "Dec 24, 2026",
		"clips": ["res://assets/launcher_previews/johnbox_1.webp", "res://assets/launcher_previews/johnbox_2.webp"],
	},
	"bioslop": {
		"title": "BIOSLOP & SUPER SLOP BROS",
		"meta": "1–8 Players (Co-op & Melee)",
		"desc": "Includes BIOSLOP (4-player Metal Slug type coop side scrolling adventure, 10 Pillow Brawl arenas & 6 party modes) AND AAA Deluxe Super Slop Bros (8-player Melee fighter with 240 unique movesets, 26 bespoke signature projectiles, 16 cute character voice families, 7 match entrances, 3 directional taunts, hype callouts, 10-track Jukebox & music overdrive, clapping podiums, & 8 morphing mega-stages!).",
		"version": "v3.4",
		"updated": "Dec 24, 2026",
		"clips": ["res://assets/launcher_previews/bioslop_1.webp", "res://assets/launcher_previews/bioslop_2.webp"],
	},
	"shard": {
		"title": "SHARD OF ETERNITY",
		"meta": "Made by Lee Tessler   •   1 Player",
		"desc": "A 5-realm dark-fantasy 3D action-adventure inspired by King's Quest: Mask of Eternity. Explore mystical lands, solve ancient puzzles, parry towering bosses, and reforge the shattered Mask.",
		"version": "v1.0",
		"updated": "Dec 21, 2026",
		"meta_file": "res://assets/soe/game_meta.json",
		"clips": ["res://assets/launcher_previews/shard_1.webp", "res://assets/launcher_previews/shard_2.webp"],
	},
}


func _load_game_meta(res_path: String) -> Dictionary:
	if res_path == "":
		return {}
	if _game_meta_cache.has(res_path):
		return _game_meta_cache[res_path]
	var out: Dictionary = {}
	if FileAccess.file_exists(res_path):
		var txt := FileAccess.get_file_as_string(res_path)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			out = parsed
	_game_meta_cache[res_path] = out
	return out


func _load_preview_strip(res_path: String) -> Texture2D:
	if _preview_tex_cache.has(res_path):
		return _preview_tex_cache[res_path]
	var tex: Texture2D = null
	if FileAccess.file_exists(res_path):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not bytes.is_empty():
			var img := Image.new()
			if img.load_webp_from_buffer(bytes) == OK:
				tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(res_path):
		tex = load(res_path) as Texture2D
	_preview_tex_cache[res_path] = tex
	return tex


func _update_title_info() -> void:
	if title_info_panel == null:
		return
	if title_state != "main" or title_idx < 0 or title_idx >= title_entries.size():
		title_info_panel.visible = false
		return
	var sel: String = str(title_entries[title_idx])
	if not TITLE_GAME_INFO.has(sel):
		title_info_panel.visible = false
		return
	var info: Dictionary = TITLE_GAME_INFO[sel]
	var ov: Dictionary = _load_game_meta(str(info.get("meta_file", "")))
	title_info_name.text = str(ov.get("title", info["title"]))
	title_info_meta.text = str(ov.get("meta", info["meta"]))
	title_info_desc.text = str(ov.get("desc", info["desc"]))
	var ver_s := str(ov.get("version", info.get("version", ""))).strip_edges()
	var upd_s := str(ov.get("updated", info.get("updated", ""))).strip_edges()
	if title_info_updated != null:
		if upd_s != "" and ver_s != "":
			title_info_updated.text = "Last updated: %s   •   %s" % [upd_s, ver_s]
		elif upd_s != "":
			title_info_updated.text = "Last updated: %s" % upd_s
		else:
			title_info_updated.text = ""
	var clips: Array = info.get("clips", [])
	for i in title_info_previews.size():
		var pv = title_info_previews[i]
		if i < clips.size():
			pv.tex = _load_preview_strip(str(clips[i]))
			pv.visible = pv.tex != null
		else:
			pv.tex = null
			pv.visible = false
	title_info_panel.visible = true


func _title_main() -> void:
	title_state = "main"
	if _banner_tw != null and _banner_tw.is_valid():
		_banner_tw.kill()
	banner_card.modulate.a = 0.0
	banner_card.visible = false
	title_prompt.set_text("")
	title_panel.visible = false
	credits_clip.visible = false
	title_art.visible = true
	title_art.show_and_more = true
	if title_load_wheel != null:
		title_load_wheel.visible = false
	if Game.main != null and is_instance_valid(Game.main) and Game.main.has_method("pause_goober_load"):
		Game.main.pause_goober_load()
	if johnbox != null:
		johnbox.visible = false
	_anchor(title_menu, 0.5, 1, -640, -432, 604, 344)
	title_entries = ["goober", "johnbox", "bioslop", "shard", "quit"]
	title_idx = clampi(title_idx, 0, title_entries.size() - 1)
	_draw_title()
	_update_title_info()
	_title_footer()
	title_menu.modulate.a = 0.0
	create_tween().tween_property(title_menu, "modulate:a", 1.0, 0.22)


func _title_goober(keep_idx: int = -1) -> void:
	title_state = "goober"
	title_prompt.set_text("")
	title_panel.visible = false
	credits_clip.visible = false
	title_art.visible = true
	title_art.show_and_more = false
	title_info_panel.visible = false
	if Game.main != null and is_instance_valid(Game.main) and Game.main.has_method("begin_goober_load"):
		Game.main.begin_goober_load()
	if title_load_wheel != null:
		title_load_wheel.visible = true
		if Game.main != null and is_instance_valid(Game.main) and Game.main.has_method("boot_progress"):
			var bp := float(Game.main.boot_progress())
			if keep_idx < 0 and bp < 0.05:
				title_load_wheel.reset(bp)
			else:
				title_load_wheel.target_pct = bp
	if johnbox != null:
		johnbox.visible = false
	_anchor(title_menu, 0.5, 1, -340, -420, 680, 344)
	title_runs = Game.recent_runs()
	title_entries = ["new"]
	if not title_runs.is_empty():
		title_entries.append("runs")
	title_entries.append_array(["settings", "credits", "back_main"])
	if keep_idx >= 0:
		title_idx = clampi(keep_idx, 0, title_entries.size() - 1)
	elif not _goober_menu_inited and not title_runs.is_empty():
		title_idx = 1   # a returning player lands on Load Runs
	else:
		title_idx = 0
	_goober_menu_inited = true
	_draw_title()
	_title_footer()
	title_menu.modulate.a = 0.0
	create_tween().tween_property(title_menu, "modulate:a", 1.0, 0.22)


func _draw_title() -> void:
	title_menu.visible = true
	for c in title_menu.get_children():
		c.queue_free()
	var names := {
		"goober": "Goober Lagoon",
		"johnbox": "JohnBox and Trivia Survival Island",
		"bioslop": "Bioslop and Super Slop Bros",
		"shard": "Shard of Eternity by Lee Tessler",
		"new": "Start new Goober Lagoon adventure",
		"runs": "Load Runs",
		"back": "Back",
		"back_main": "Back",
		"settings": "Settings",
		"credits": "Credits",
		"quit": "Quit",
		"yes_new": "Start a new adventure",
		"no_new": "Go back",
	}
	var is_launcher := title_state == "main"
	var row_w := 604 if is_launcher else 680
	var row_h := 52 if is_launcher else 48
	var row_fs := 23 if is_launcher else 28
	if title_state == "confirm_new" or title_state == "runs":
		var q := _label("Pick a run" if title_state == "runs" else "Your oldest listed run will drop off Load Runs.", 22, UI.GOLD_SOFT, 6)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.custom_minimum_size = Vector2(680, 40)
		title_menu.add_child(q)
	for i in title_entries.size():
		var row := W.ListRow.new()
		row.text = str(names.get(title_entries[i], title_entries[i]))
		row.centered = true
		row.fs = row_fs
		row.selected = i == title_idx
		row.custom_minimum_size = Vector2(row_w, row_h)
		if str(title_entries[i]).begins_with("run:"):
			var run: Dictionary = title_runs[int(str(title_entries[i]).substr(4))]
			row.text = _run_when(int(run["time"]))
			row.tag = _save_summary(run["data"])
		var idx := i
		row.hovered.connect(func() -> void:
			if title_idx != idx:
				title_idx = idx
				UI.play_ui("move")
				_draw_title())
		row.clicked.connect(func() -> void:
			if _starting or not (title_state in ["main", "goober", "confirm_new", "runs"]) or idx >= title_entries.size():
				return
			_title_ok()   # swallow the click's own confirm press
			title_idx = idx
			_title_activate())
		title_menu.add_child(row)
	_update_title_info()


## When a run was last saved, local time, e.g. "Dec 2, 4:05 PM".
func _run_when(unix: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	var mons: Array = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var h := int(d["hour"])
	return "%s %d, %d:%02d %s" % [mons[int(d["month"]) - 1], d["day"], (h + 11) % 12 + 1, d["minute"], "AM" if h < 12 else "PM"]


## Short tag for a Load Runs row, e.g. "1/3 Sigils".
func _save_summary(d: Dictionary) -> String:
	var fl: Dictionary = Game._sv_dict(d, "flags")
	var n := 0
	for k in STORY.KEEPS:
		if fl.get("sigil_" + k, false):
			n += 1
	if fl.get("rook_rescued", false):
		return "COMPLETE"
	return "%d/3 SIGILS" % n


func _title_menu_input() -> void:
	var n := title_entries.size()
	if _navp("nav_up"):
		title_idx = (title_idx - 1 + n) % n
		UI.play_ui("move")
		_draw_title()
	elif _navp("nav_down"):
		title_idx = (title_idx + 1) % n
		UI.play_ui("move")
		_draw_title()
	elif Game.pressed("cancel") or Game.pressed("menu"):
		if title_state == "confirm_new" or title_state == "runs":
			UI.play_ui("back")
			_title_goober(1 if title_state == "runs" else 0)
		elif title_state == "goober":
			UI.play_ui("back")
			title_idx = 0
			_title_main()
	elif _title_ok():
		_title_activate()


## Trivia Survival Island / JohnBOX Games: the party-game menu. It draws itself; input comes from here.
func _open_johnbox() -> void:
	title_state = "johnbox"
	title_menu.visible = false
	title_info_panel.visible = false
	title_art.visible = false
	if johnbox == null:
		johnbox = _full(load("res://scripts/johnbox.gd").new())
		johnbox.mouse_filter = Control.MOUSE_FILTER_STOP
		title.add_child(johnbox)
		title.move_child(johnbox, title_footer.get_index())
		johnbox.back.connect(_close_johnbox)
		johnbox.hints_changed.connect(_title_footer)
	johnbox.open()
	_title_footer()


func _close_johnbox() -> void:
	UI.play_ui("back")
	title_idx = title_entries.find("johnbox")
	_title_main()


func _johnbox_input() -> void:
	for a: String in ["nav_left", "nav_right", "nav_up", "nav_down"]:
		if _navp(a):
			johnbox.nav(a)
			return
	if Game.pressed("cancel") or Game.pressed("menu"):
		johnbox.cancel()   # steps back inside a game's lobby; on the menu, emits back
	elif _title_ok():
		johnbox.choose()


## Title confirm. Space / A are both confirm AND jump (E is confirm AND
## interact): consume all of them at once, or the leftover press would also
## pick the first row of the next screen (that made New Game look broken).
## A left click that missed every row is ignored (rows handle their own clicks).
func _title_ok() -> bool:
	var a := Game.pressed("confirm")
	var b := Game.pressed("jump")
	var c := Game.pressed("interact")
	if a and not b and not c and Engine.get_process_frames() - _title_click_frame <= 2:
		return false
	return a or b or c


func _title_activate() -> void:
	var sel: String = str(title_entries[title_idx])
	UI.play_ui("confirm")
	if sel.begins_with("run:"):
		Game.SAVE_PATH = str(title_runs[int(sel.substr(4))]["path"])
		_title_continue()
		return
	match sel:
		"goober":
			_title_goober()
		"back_main":
			title_idx = 0
			_title_main()
		"runs":
			title_state = "runs"
			title_entries = []
			for i in title_runs.size():
				title_entries.append("run:%d" % i)
			title_entries.append("back")
			title_idx = 0
			_draw_title()
			_title_footer()
		"back":
			_title_goober(1)
		"johnbox":
			_open_johnbox()
		"bioslop":   # BIOSLOP, the co-op run-and-gun (its own scene; it changes back to main.tscn when done)
			if ResourceLoader.exists("res://scenes/bioslop.tscn"):
				get_tree().change_scene_to_file("res://scenes/bioslop.tscn")
		"shard":     # Shard of Eternity by Lee Tessler (returns to main.tscn when done)
			if ResourceLoader.exists("res://scenes/shard_of_eternity.tscn"):
				get_tree().change_scene_to_file("res://scenes/shard_of_eternity.tscn")
		"new":
			if title_runs.size() >= 3:
				title_state = "confirm_new"
				title_entries = ["yes_new", "no_new"]   # confirming twice starts the game
				title_idx = 0
				_draw_title()
				_title_footer()
			else:
				_start_new_game()
		"yes_new":
			_start_new_game()
		"no_new":
			_title_goober(0)
		"settings":
			title_state = "settings"
			title_menu.visible = false
			title_info_panel.visible = false
			title_art.visible = false
			for c in title_panel.get_children():
				c.queue_free()
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(900, 670)
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_panel.add_child(holder)
			var hdr := UI.label("SETTINGS", 34, UI.GOLD, 8, UI.font_title())
			holder.add_child(hdr)
			_build_settings(holder, Vector2(0, 56), Vector2(900, 600))
			title_panel.visible = true
			_title_footer()
		"credits":
			title_state = "credits"
			title_menu.visible = false
			title_info_panel.visible = false
			title_art.visible = false
			for c in title_panel.get_children():
				c.queue_free()
			title_panel.visible = true
			credits_clip.visible = true
			credits_label.size = Vector2(960, 10)
			credits_label.position.y = 400.0
			_title_footer()
		"quit":
			get_tree().quit()


## Back to the title in-process: fade out, reset Game state, rebuild the
## scene (hud._ready opens the title again). Also used after the credits.
var _quitting_title := false


func quit_to_title() -> void:
	if _quitting_title:
		return
	_quitting_title = true
	menu_open = false
	settings_open = false
	map_open = false
	menu.visible = false
	map_view.visible = false
	get_tree().paused = false
	Game.lock()
	await fade(1.0, 0.5)
	Music.force_track = ""
	Game.reset_for_title()


## Pause menu "Reset island": out to the boat by way of a world reload.
func _reset_island() -> void:
	if _quitting_title:
		return
	_quitting_title = true
	_close_overlays()
	get_tree().paused = false
	Game.lock()
	await fade(1.0, 0.4)
	Music.force_track = ""
	if not Game.reset_island():
		Game.unlock()
		_quitting_title = false
		await fade(0.0, 0.3)
		toast("Nothing to reset yet.")


func _title_continue() -> void:
	_starting = true
	title_menu.visible = false
	await fade(1.0, 0.5)
	_starting = false
	if not Game.continue_game():
		await fade(0.0, 0.3)
		_title_main()


func _start_new_game() -> void:
	_starting = true
	title_menu.visible = false
	if title_load_wheel != null:
		title_load_wheel.visible = false
	title_footer.set_items([])
	await fade(1.0, 0.6)
	_starting = false
	title_open = false
	_title_live_end()
	title.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.unlock_time = Game.now() + 0.3
	Game.main.on_game_start()
	Game.new_game()
	fade(0.0, 0.9)


func _resume_from_save() -> void:
	title_open = false
	title.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.finish_continue()
	fade(0.0, 0.8)
