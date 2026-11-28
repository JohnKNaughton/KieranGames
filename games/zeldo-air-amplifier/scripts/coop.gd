extends Node
## Couch co-op drop-in (coop agent). Up to 8 players: P1 (Wren, keyboard +
## her own pad, camera untouched) plus up to 7 helpers (coop_helper.gd).
##
## Joining: Pause menu > Co-op tab > "Add a player", then the new player
## presses any button on their controller to claim a slot, picks a character
## (stick / d-pad left-right, Cross to confirm, Circle to back out).
## Leaving: select the player's row in the Co-op tab and confirm.
##
## While anyone has joined (or a slot is being claimed), every joypad event in
## the InputMap is pinned to P1's pad, so helper pads never drive Wren or the
## menus. With nobody joined it is restored to "all devices" (single player
## is untouched). This node is created lazily (first time the Co-op tab is
## built, or by tests), so a solo game never even has it.

const Roster = preload("res://scripts/coop_roster.gd")
const HelperScript = preload("res://scripts/coop_helper.gd")
const UI = preload("res://scripts/ui_kit.gd")

const MAX_PLAYERS := 8
const NO_PAD := 99                 # device id nobody has: P1 on keyboard only
const COLORS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f"), Color("c77dff"), Color("ff9a3c"), Color("4fe0d0")]   # P2..P8

static var inst = null

var helpers: Array = []            # coop_helper nodes, any order
var claiming := false
var p1_device := -1                # P1's pad (-1 = unknown / keyboard)
var filtered := false              # InputMap joypad events pinned to P1's pad
var menu_idx := 0
var picking = null                 # helper currently shown in the roster card
var changes := 0
var _preview_vp: SubViewport = null
var _preview_root: Node3D = null
var _preview_char := -1


static func ensure():
	if inst != null and is_instance_valid(inst):
		return inst
	var n = load("res://scripts/coop.gd").new()
	n.name = "Coop"
	var host: Node = Game.main if Game.main else Game
	host.add_child(n)
	return n


static func active() -> bool:
	return inst != null and is_instance_valid(inst) and not inst.helpers.is_empty()


static func count() -> int:
	return inst.helpers.size() if inst != null and is_instance_valid(inst) else 0


## True if a playing helper is within `r` of `pos` (pickups use this).
static func near_helper(pos: Vector3, r: float) -> bool:
	if inst == null or not is_instance_valid(inst):
		return false
	for h in inst.helpers:
		if not is_instance_valid(h) or h.mode == "pick" or h.mode == "toss":
			continue
		var rr := 3.5 if h.mode == "boat" else r
		if h.global_position.distance_to(pos) < rr:
			return true
	return false


## Damage a helper took: comes out of the shared health pool.
static func shared_damage(halves: int) -> void:
	if halves <= 0 or Game.health <= 0:
		return
	Game.health = maxi(0, Game.health - halves)
	Game.stats_changed.emit()
	if Game.health <= 0:
		Game._faint()


func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy)


func _exit_tree() -> void:
	_set_filter(false)
	if inst == self:
		inst = null


# ------------------------------------------------------------------ devices

func _input(event: InputEvent) -> void:
	# helper pads never reach P1's code (Game's pad-glyph switch, menus...);
	# helpers read their pads by device id through Input polling instead
	if filtered and (event is InputEventJoypadButton or event is InputEventJoypadMotion) and event.device != p1_device and not claiming:
		get_viewport().set_input_as_handled()
		return
	var pad_press: bool = (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6)
	if not pad_press:
		return
	if not filtered and not _device_taken(event.device):
		p1_device = event.device
		return
	if claiming and event is InputEventJoypadButton and event.device != p1_device and not _device_taken(event.device):
		claim(event.device)
		get_viewport().set_input_as_handled()


func _device_taken(d: int) -> bool:
	for h in helpers:
		if is_instance_valid(h) and h.device == d:
			return true
	return false


func _on_joy(device: int, connected: bool) -> void:
	if connected:
		return
	for h in helpers.duplicate():
		if is_instance_valid(h) and h.device == device:
			if Game.hud:
				Game.hud.toast("P%d's controller disconnected. %s waves goodbye!" % [h.num, h.char_name()])
			remove(h)


## Pin (or un-pin) every joypad event in the InputMap to P1's pad.
func _set_filter(on: bool) -> void:
	if on == filtered:
		return
	filtered = on
	var dev := -1
	if on:
		dev = p1_device if p1_device >= 0 else NO_PAD
	for a in InputMap.get_actions():
		var evs: Array = InputMap.action_get_events(a)
		var touched := false
		for e in evs:
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				touched = true
		if not touched:
			continue
		InputMap.action_erase_events(a)
		for e in evs:
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				var c: InputEvent = e.duplicate()
				c.device = dev
				InputMap.action_add_event(a, c)
			else:
				InputMap.action_add_event(a, e)


func _refilter() -> void:
	_set_filter(claiming or not helpers.is_empty())


# ------------------------------------------------------------------ join / leave

func free_number() -> int:
	for n in range(2, MAX_PLAYERS + 1):
		var used := false
		for h in helpers:
			if is_instance_valid(h) and h.num == n:
				used = true
		if not used:
			return n
	return -1


func begin_claim() -> bool:
	if free_number() < 0:
		return false
	claiming = true
	_refilter()
	_menu_changed()
	return true


func cancel_claim() -> void:
	claiming = false
	_refilter()
	_menu_changed()


## A pad (device id) claims the next slot. The helper then picks a character.
func claim(device: int):
	var n := free_number()
	if n < 0:
		return null
	claiming = false
	var h = HelperScript.new()
	h.num = n
	h.device = device
	h.col = COLORS[n - 2]
	# start on a character nobody has yet
	var taken := {}
	for o in helpers:
		taken[o.char_i] = true
	for i in Roster.count():
		if not taken.has((n - 2 + i) % Roster.count()):
			h.char_i = (n - 2 + i) % Roster.count()
			break
	h.mode = "pick"
	h.name = "CoopP%d" % n
	var host: Node = Game.main if Game.main else self
	host.add_child(h)
	h.poll_input()        # the button that claimed the slot isn't also a "pick"
	helpers.append(h)
	picking = h
	changes += 1
	_refilter()
	UI.play_ui("confirm")
	_menu_changed()
	return h


func pick_step(h, step: int) -> void:
	if h == null or not is_instance_valid(h) or h.mode != "pick":
		return
	h.set_character(h.char_i + step)
	UI.play_ui("move")
	_menu_changed()


func pick_confirm(h) -> void:
	if h == null or not is_instance_valid(h) or h.mode != "pick":
		return
	h.mode = "play"
	h.visible = true
	h.shape.disabled = false
	h.place_near_p1()
	h.velocity = Vector3(0, 4.0, 0)
	preload("res://scripts/fx.gd").sparks(h.global_position + Vector3(0, 1.0, 0), h.col, 8)
	UI.play_ui("confirm")
	if Game.hud:
		Game.hud.toast("P%d joined as %s!" % [h.num, h.char_name()])
	if picking == h:
		picking = _next_picker()
	changes += 1
	_menu_changed()


func remove(h) -> void:
	if h == null:
		return
	helpers.erase(h)
	if is_instance_valid(h):
		if h.mode != "pick":
			preload("res://scripts/fx.gd").dust(h.global_position, 8, Color("efe3c8"), 0.5)
		if h.held_bomb != null and is_instance_valid(h.held_bomb):
			h.held_bomb.queue_free()
		h.queue_free()
	if picking == h:
		picking = _next_picker()
	changes += 1
	_refilter()
	_menu_changed()


func remove_all() -> void:
	for h in helpers.duplicate():
		remove(h)
	claiming = false
	_refilter()


## Anyone still choosing when the menu closes keeps their current pick.
func _confirm_pickers() -> void:
	claiming = false
	for h in helpers.duplicate():
		if is_instance_valid(h) and h.mode == "pick":
			pick_confirm(h)
	_refilter()


func _next_picker():
	for h in helpers:
		if is_instance_valid(h) and h.mode == "pick":
			return h
	return null


## Helpers that haven't picked yet browse the roster with their own pad
## (the game is paused, so this runs here rather than in the helper).
func _process(delta: float) -> void:
	var hud = Game.hud
	var in_menu: bool = hud != null and hud.menu_open
	if not in_menu and (claiming or picking != null):
		_confirm_pickers()
	for h in helpers.duplicate():
		if not is_instance_valid(h):
			helpers.erase(h)
			continue
		if h.mode != "pick":
			continue
		h.poll_input()
		var f: int = h.flick()
		if f != 0:
			picking = h
			pick_step(h, f)
		elif h.just("jump"):
			pick_confirm(h)
		elif h.just("roll"):
			remove(h)
	if _preview_root and is_instance_valid(_preview_root):
		_preview_root.rotation.y += delta * 1.2


# ------------------------------------------------------------------ pause menu (hud.gd hooks)

func _menu_changed() -> void:
	var hud = Game.hud
	if hud and hud.menu_open and hud.TABS[hud.tab] == "coop":
		hud._build_tab()


func _rows() -> Array:
	var out: Array = []
	var list := helpers.duplicate()
	list.sort_custom(func(a, b): return a.num < b.num)
	for h in list:
		out.append(h)
	if free_number() >= 0:
		out.append("add")
	return out


## Builds the Co-op tab into `parent` (hud.menu_content).
func build_menu(hud, parent: Control) -> void:
	var rows := _rows()
	menu_idx = clampi(menu_idx, 0, maxi(0, rows.size() - 1))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.position = Vector2(30, 10)
	vb.custom_minimum_size = Vector2(560, 0)
	parent.add_child(vb)
	var head := UI.label("Couch Co-op  (up to %d players)" % MAX_PLAYERS, 28, UI.GOLD_SOFT, 6)
	vb.add_child(head)
	var p1 := UI.label("P1   Wren   (keyboard + controller)", 22, UI.DIM, 4)
	vb.add_child(p1)
	var W = preload("res://scripts/ui_widgets.gd")
	for i in rows.size():
		var r = rows[i]
		var row = W.ListRow.new()
		if r is String:
			row.text = "+  Add a player" if not claiming else "...waiting for a controller"
		else:
			var st := "  (choosing...)" if r.mode == "pick" else ""
			row.text = "P%d   %s%s" % [r.num, r.char_name(), st]
			row.tag = "Remove"
		row.fs = 24
		row.selected = i == menu_idx
		row.custom_minimum_size = Vector2(560, 46)
		vb.add_child(row)
		if not (r is String):
			var chip := ColorRect.new()
			chip.color = r.col
			chip.size = Vector2(8, 34)
			chip.position = Vector2(2, 6)
			row.add_child(chip)
	# right column: claim prompt / roster card / helper controls
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.panel(Color(0.06, 0.08, 0.2, 0.7), Color(1, 1, 1, 0.25), 16, 3, 18))
	card.position = Vector2(630, 10)
	card.custom_minimum_size = Vector2(560, 560)
	parent.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	card.add_child(cv)
	var who = picking if picking != null and is_instance_valid(picking) else null
	if claiming:
		var n := free_number()
		var t := UI.label("PLAYER %d" % n, 40, COLORS[n - 2], 8)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(t)
		var l := UI.label("Press any button on your controller to join!", 26, Color.WHITE, 6)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(520, 0)
		cv.add_child(l)
		var l2 := UI.label("(P1: " + UI.glyph_text("cancel") + " to stop waiting)", 20, UI.DIM, 4)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(l2)
	elif who != null:
		var e := Roster.entry(who.char_i)
		var t := UI.label("P%d  -  %s" % [who.num, str(e["name"])], 36, who.col, 8)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(t)
		cv.add_child(_preview(who))
		var b := UI.label(str(e["blurb"]), 21, Color.WHITE, 5)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(520, 0)
		cv.add_child(b)
		var hint := UI.label("<  >  choose      Cross: ready!      Circle: leave", 20, UI.GOLD_SOFT, 4)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(hint)
		var dots := UI.label(_roster_dots(who.char_i), 20, UI.DIM, 4)
		dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(dots)
	else:
		_free_preview()
		var t := UI.label("Helper controls", 30, UI.GOLD_SOFT, 6)
		cv.add_child(t)
		var txt := "Left stick: run (faster when heading to P1)\nCross: jump (x3 = triple jump)\nSquare: sword (hold for a spin)\nCircle: roll  /  in the air: ground pound\nL2 or L1 + Cross: backflip / long jump\nR1: sprint\nR2: shoot P1's bow\nTriangle: use P1's equipped item\n\nAmmo is unlimited for helpers. Rubies and hearts go in the shared pool, but ouches come out of the shared health! Wander off screen and you get tossed back to P1."
		var l := UI.label(txt, 20, Color.WHITE, 4)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(520, 0)
		cv.add_child(l)


func _roster_dots(i: int) -> String:
	var s := ""
	for k in Roster.count():
		s += ("O " if k == i else ". ")
	return s.strip_edges()


func _free_preview() -> void:
	_preview_root = null
	_preview_vp = null
	_preview_char = -1


## A small rotating 3D preview of the character (own world, own light).
func _preview(h) -> Control:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(520, 300)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(520, 300)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 3.2)
	cam.fov = 40.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.1, 3.2), Vector3(0, 0.75, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.95)
	e.ambient_light_energy = 0.8
	e.background_mode = Environment.BG_CLEAR_COLOR
	env.environment = e
	vp.add_child(env)
	var root := Node3D.new()
	vp.add_child(root)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.72
	ring.mesh = tm
	ring.scale = Vector3(1, 0.08, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = h.col
	ring.material_override = m
	root.add_child(ring)
	root.add_child(Roster.build(h.char_i, h.col))
	root.rotation.y = _preview_root.rotation.y if _preview_root and is_instance_valid(_preview_root) else 0.4
	_preview_root = root
	_preview_vp = vp
	_preview_char = h.char_i
	return box


## Co-op tab input. Returns false to close the menu.
func menu_input(hud) -> bool:
	var rows := _rows()
	if Game.pressed("menu") or Game.pressed("cancel"):
		if claiming:
			cancel_claim()
			UI.play_ui("back")
			return true
		_confirm_pickers()
		return false
	if Game.pressed("nav_left"):
		hud._set_tab(hud.tab - 1)
		return true
	if Game.pressed("nav_right"):
		hud._set_tab(hud.tab + 1)
		return true
	if rows.is_empty():
		return true
	if hud._navp("nav_up"):
		menu_idx = (menu_idx - 1 + rows.size()) % rows.size()
		UI.play_ui("move")
		hud._build_tab()
	elif hud._navp("nav_down"):
		menu_idx = (menu_idx + 1) % rows.size()
		UI.play_ui("move")
		hud._build_tab()
	elif Game.pressed("confirm"):
		var r = rows[clampi(menu_idx, 0, rows.size() - 1)]
		if r is String:
			if claiming:
				cancel_claim()
			else:
				begin_claim()
		else:
			if Game.hud:
				Game.hud.toast("P%d (%s) left. Bye!" % [r.num, r.char_name()])
			remove(r)
			UI.play_ui("back")
	return true
