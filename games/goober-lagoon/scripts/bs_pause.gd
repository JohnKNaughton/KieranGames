extends Control
## BIOSLOP pause menu (SHELL). Two ways in:
##  - CORE's bs_main.open_pause(slot): `new()`, add_child, `setup(main, slot)`. Standalone:
##    the menu wraps itself in a CanvasLayer, reads its own input, and on a choice sets
##    main.paused = false and calls main's restart / quit_to_bioslop_title / quit_to_goober,
##    then frees itself.
##  - bs_title.gd's flow (open/close; only when bs_main has no open_pause). Emits chosen(id):
##    "resume", "restart", "title", "goober".
## This file also hosts `Pads`, the shell's raw menu-input reader (shared by the title,
## lobby, cards and pause), so the shell never touches Goober's InputMap or BsInput's
## per-frame edges.

signal chosen(id: String)

const UI := preload("res://scripts/ui_kit.gd")
const SAVE := preload("res://scripts/bs_save.gd")
const ENTRIES := [["resume", "Resume"], ["restart", "Restart mission"], ["title", "Quit to BIOSLOP title"], ["goober", "Back to Goober Lagoon"]]

var pads                 # Pads (set by the flow)
var devices: Array = []  # who may steer the menu (the party's devices)
var sel := 0
var who := -1            # the device that paused (shown as "P1 PAUSED")
var who_slot := 0
var _t := 0.0
var main: Node = null        # standalone mode (opened by bs_main.open_pause)
var _layer: CanvasLayer = null
## The run's Power Snacks, listed beside the menu (UPGRADES' Snacks.describe_owned(main)).
## The flow sets it before open(); standalone mode reads it from main.
var snack_lines: Array = []


## Raw menu input for every pad plus the keyboard (device -1), with edge detection
## and held-direction repeat. Call poll(delta) once per frame. Tests inject presses
## with press(device, key, frames). Keys: up down left right ok back pause.
class Pads:
	const KEYS := ["up", "down", "left", "right", "ok", "back", "pause", "help"]   # help: △ / H or I (CORE: the lobby's how-to-play card)
	var cur := {}
	var prev := {}
	var hold := {}
	var rep := {}
	var fake := {}      # device -> {key: frames left}
	var _consumed := {}
	var _primed := false
	var sim_connected = null   # tests: Array of pad ids that count as plugged in (null = the real list)

	## Pads plugged in right now (tests may override with sim_connected).
	func pads_in() -> Array:
		return (sim_connected as Array) if sim_connected is Array else Array(Input.get_connected_joypads())

	## Can device d still press anything? Keyboard (-1) and virtual devices (>= 100) always can;
	## a pad only while it is plugged in. Menus that wait on one player use this so an
	## unplugged pad can't hold them forever.
	func connected(d: int) -> bool:
		return d < 0 or d >= 100 or pads_in().has(d) or fake.has(d)

	func poll(delta: float) -> void:
		_consumed.clear()
		var devs: Array = [-1]
		for d in pads_in():
			devs.append(int(d))
		for d in fake.keys():
			if not devs.has(d):
				devs.append(d)
		var nxt := {}
		for d in devs:
			var s := _raw(int(d))
			if fake.has(d):
				var fk: Dictionary = fake[d]
				for k in fk.keys():
					var n := int(fk[k])
					if n < 0:      # a release frame first (the key was still held)
						s[k] = false
						fk[k] = -n
					elif n > 0:
						s[k] = true
						fk[k] = n - 1
					else:
						fk.erase(k)
			nxt[d] = s
		prev = cur if _primed else nxt   # first poll: whatever is already held is not a press
		_primed = true
		cur = nxt
		rep.clear()
		for d in cur.keys():
			for k in ["up", "down", "left", "right"]:
				var key := "%d:%s" % [d, k]
				if bool(cur[d].get(k, false)):
					var h: float = float(hold.get(key, 0.0)) + delta
					hold[key] = h
					# repeat after 0.38 s, then every 0.11 s
					if h > 0.38 and fmod(h - 0.38, 0.11) < delta:
						rep[key] = true
				else:
					hold.erase(key)

	func _raw(d: int) -> Dictionary:
		var s := {}
		if d < 0:
			s["up"] = Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)
			s["down"] = Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S)
			s["left"] = Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
			s["right"] = Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
			s["ok"] = Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_KP_ENTER) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_K)
			s["back"] = Input.is_physical_key_pressed(KEY_ESCAPE) or Input.is_physical_key_pressed(KEY_BACKSPACE)
			s["pause"] = Input.is_physical_key_pressed(KEY_ESCAPE) or Input.is_physical_key_pressed(KEY_P)
			s["help"] = Input.is_physical_key_pressed(KEY_H) or Input.is_physical_key_pressed(KEY_I)
			return s
		var ax := Input.get_joy_axis(d, JOY_AXIS_LEFT_X)
		var ay := Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		s["up"] = Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP) or ay < -0.55
		s["down"] = Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN) or ay > 0.55
		s["left"] = Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT) or ax < -0.55
		s["right"] = Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT) or ax > 0.55
		s["ok"] = Input.is_joy_button_pressed(d, JOY_BUTTON_A)
		s["back"] = Input.is_joy_button_pressed(d, JOY_BUTTON_B)
		s["pause"] = Input.is_joy_button_pressed(d, JOY_BUTTON_START)
		s["help"] = Input.is_joy_button_pressed(d, JOY_BUTTON_Y)
		return s

	## Just pressed this frame (directions also fire on held-repeat).
	func p(d: int, k: String) -> bool:
		if _consumed.has("%d:%s" % [d, k]):
			return false
		var now := bool(cur.get(d, {}).get(k, false))
		var was := bool(prev.get(d, {}).get(k, false))
		return (now and not was) or rep.has("%d:%s" % [d, k])

	func held(d: int, k: String) -> bool:
		return bool(cur.get(d, {}).get(k, false))

	## The first device (of `among`, or any) that just pressed k; -99 if none. Consumes it.
	func any_p(k: String, among: Array = []) -> int:
		for d in cur.keys():
			if (among.is_empty() or among.has(d)) and p(int(d), k):
				_consumed["%d:%s" % [d, k]] = true
				return int(d)
		return -99

	## Consume a press so a later reader this frame doesn't see it again.
	func eat(d: int, k: String) -> void:
		_consumed["%d:%s" % [d, k]] = true

	func press(d: int, k: String, frames: int = 2) -> void:
		if not fake.has(d):
			fake[d] = {}
		# still held from a moment ago? release for a frame first, so it's a new press
		fake[d][k] = -frames if held(d, k) else frames

	func all_devices() -> Array:
		return cur.keys()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


## Standalone entry (CORE's open_pause): pause the run and show the menu.
func setup(m: Node, slot: int) -> void:
	main = m
	if pads == null:
		pads = Pads.new()
	var devs: Array = []
	var dev := -1
	for e in (m.get("party") if m.get("party") is Array else []):
		devs.append(int(e.get("device", -1)))
		if int(e.get("slot", -1)) == slot:
			dev = int(e.get("device", -1))
	if not devs.has(-1):
		devs.append(-1)   # the keyboard can always steer the pause menu
	snack_lines = owned_snacks(m)
	open(dev, slot, devs)
	_wrap_in_layer.call_deferred()
	var fl := m.get_tree().get_first_node_in_group("bs_flow")
	if fl != null and fl.has_method("sfx"):
		fl.sfx("ui_ok")


func _wrap_in_layer() -> void:
	if not is_inside_tree() or _layer != null:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 40
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var par := get_parent()
	par.add_child(_layer)
	reparent(_layer, false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_offsets_preset(Control.PRESET_FULL_RECT)


func _standalone_choice(id: String) -> void:
	var m := main
	main = null
	if m != null and is_instance_valid(m):
		m.paused = false
		match id:
			"restart":
				if m.has_method("restart_mission"):
					m.restart_mission()
				elif m.has_method("start_run"):
					m.start_run(m.get("party"), str(m.get("difficulty")), int(m.get("mission_idx")))
			"title":
				if m.has_method("quit_to_bioslop_title"):
					m.quit_to_bioslop_title()
			"goober":
				if m.has_method("quit_to_goober"):
					m.quit_to_goober()
	visible = false
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	else:
		queue_free()


## "Name xN: what it does." lines for the run's snacks ([] when UPGRADES isn't there).
static func owned_snacks(m: Node) -> Array:
	var path := "res://scripts/bs_snacks.gd"
	if m == null or not is_instance_valid(m) or not ResourceLoader.exists(path):
		return []
	var r = load(path).describe_owned(m)
	return Array(r) if r is Array else []


func open(device: int, slot: int, party_devices: Array) -> void:
	who = device
	who_slot = slot
	devices = party_devices.duplicate()
	sel = 0
	_t = 0.0
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible or pads == null:
		return
	if main != null:
		pads.poll(delta)
	_t += delta
	var n := ENTRIES.size()
	if pads.any_p("up", devices) != -99:
		sel = (sel - 1 + n) % n
		_ui("ui_move")
	elif pads.any_p("down", devices) != -99:
		sel = (sel + 1) % n
		_ui("ui_move")
	elif pads.any_p("pause", devices) != -99 or pads.any_p("back", devices) != -99:
		_ui("ui_back")
		_choose("resume")
	elif pads.any_p("ok", devices) != -99:
		_ui("ui_ok")
		_choose(str(ENTRIES[sel][0]))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var vs := size
	var c := Vector2(vs.x * 0.5, vs.y * 0.5)
	var box := Rect2(c.x - 380.0, c.y - 250.0, 760.0, 500.0)
	if event is InputEventMouseMotion:
		var mp: Vector2 = (event as InputEventMouseMotion).position
		for i in ENTRIES.size():
			var y := box.position.y + 210.0 + i * 66.0
			if Rect2(box.position.x + 70.0, y - 44.0, box.size.x - 140.0, 58.0).has_point(mp):
				if sel != i:
					sel = i
					_ui("ui_move")
				break
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mp: Vector2 = (event as InputEventMouseButton).position
		for i in ENTRIES.size():
			var y := box.position.y + 210.0 + i * 66.0
			if Rect2(box.position.x + 70.0, y - 44.0, box.size.x - 140.0, 58.0).has_point(mp):
				sel = i
				_ui("ui_ok")
				_choose(str(ENTRIES[i][0]))
				get_viewport().set_input_as_handled()
				break


func _choose(id: String) -> void:
	chosen.emit(id)
	if main != null:
		_standalone_choice(id)


func _ui(id: String) -> void:
	if not is_inside_tree():
		return
	var fl = get_tree().get_first_node_in_group("bs_flow")
	if fl != null and fl.has_method("sfx"):
		fl.sfx(id)


func _draw() -> void:
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.02, 0.08, 0.62))
	var f := UI.font_title()
	var c := Vector2(vs.x * 0.5, vs.y * 0.5)
	var box := Rect2(c.x - 380, c.y - 250, 760, 500)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.05, 0.16, 0.96)
	sb.border_color = Color("9bff3a")
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(28)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	draw_style_box(sb, box)
	var wob := sin(_t * 3.0) * 4.0
	UI.draw_text(self, f, Vector2(box.position.x, box.position.y + 92 + wob), "PAUSED", 76, Color("9bff3a"), 14, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	var col: Color = Color.WHITE
	if who_slot >= 0 and who_slot < 4:
		col = SAVE.SLOT_COLORS[who_slot]
	UI.draw_text(self, UI.font(), Vector2(box.position.x, box.position.y + 134), "P%d hit pause" % (who_slot + 1), 24, col, 6, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	for i in ENTRIES.size():
		var y := box.position.y + 210 + i * 66
		var on := i == sel
		if on:
			UI.draw_rr(self, Rect2(box.position.x + 70, y - 44, box.size.x - 140, 58), Color(0.6, 1.0, 0.25, 0.22), 26)
			UI.draw_text(self, f, Vector2(box.position.x + 92 + sin(_t * 8.0) * 4.0, y), ">", 40, Color("ffd23f"), 8)
		UI.draw_text(self, f, Vector2(box.position.x, y), str(ENTRIES[i][1]), 40 if on else 34, Color("ffd23f") if on else Color(1, 1, 1, 0.85), 8, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	if not snack_lines.is_empty():
		_draw_snacks(Rect2(box.end.x + 30, box.position.y - 60, maxf(vs.x - box.end.x - 60, 300.0), box.size.y + 120))


## The squad's Power Snacks beside the menu: name (big) + what it does (small, wrapped to 2 lines).
## The panel grows with the list up to r's height.
func _draw_snacks(r: Rect2) -> void:
	var f := UI.font_title()
	var fb := UI.font()
	var fs_small := 18
	var inner := r.size.x - 40.0
	var items: Array = []   # [name, [desc lines]]
	for line in snack_lines:
		var txt := str(line)
		var k := txt.find(": ")
		var nm := txt if k < 0 else txt.substr(0, k)
		var desc := "" if k < 0 else txt.substr(k + 2)
		var lines: Array = []
		var cur := ""
		for w in desc.split(" ", false):
			var tryl: String = w if cur == "" else cur + " " + w
			if fb.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_small).x > inner and cur != "":
				lines.append(cur)
				cur = w
			else:
				cur = tryl
		if cur != "":
			lines.append(cur)
		if lines.size() > 2:
			lines = [lines[0], str(lines[1]) + "…"]
		items.append([nm, lines])
	var need := 92.0 + 12.0
	for it in items:
		need += 30.0 + 21.0 * (it[1] as Array).size() + 10.0
	var box := Rect2(r.position, Vector2(r.size.x, minf(need, r.size.y)))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.05, 0.16, 0.92)
	sb.border_color = Color("ffd23f")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(22)
	draw_style_box(sb, box)
	UI.draw_text(self, f, Vector2(box.position.x, box.position.y + 48), "SNACKS EATEN", 34, Color("ffd23f"), 8, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	var y := box.position.y + 92
	var shown := 0
	for it in items:
		var h := 30.0 + 21.0 * (it[1] as Array).size() + 10.0
		if y + h > box.end.y - 30 and shown < items.size() - 1:
			break
		UI.draw_text(self, f, Vector2(box.position.x + 20, y), str(it[0]), 24, Color.WHITE, 6)
		var ly := y + 24
		for dl in it[1]:
			UI.draw_text(self, fb, Vector2(box.position.x + 20, ly), str(dl), fs_small, Color(1, 1, 1, 0.75), 4)
			ly += 21
		y += h
		shown += 1
	if shown < items.size():
		UI.draw_text(self, fb, Vector2(box.position.x, box.end.y - 16), "+%d more" % (items.size() - shown), 20, Color(1, 1, 1, 0.7), 4, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
