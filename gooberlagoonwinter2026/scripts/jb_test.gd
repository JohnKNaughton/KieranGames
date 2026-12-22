extends RefCounted
## JohnBOX toy-page checks (Is It Soup?, Draw a Horse, The Potato Knows,
## Grandma's Group Chat), run from ui_test.gd with the JohnBOX menu open.
## Real input: actions for pad/keys, pushed mouse events for the mouse.
## Leaves the menu open with no page and nothing pending.

const NAMES := ["soup", "horse", "potato", "chat"]


static func run(t, h) -> void:
	var jb = h.johnbox
	# moving away during the wobble cancels the page
	jb.sel = 0
	await t.press("confirm")
	t.check("jb: poking a card schedules its page", jb.pending == 0 and not jb.in_page(), str(jb.pending))
	await t.press("nav_right")
	await _wait_react(t, jb)
	t.check("jb: moving away mid-wobble cancels the page", jb.pending == -1 and not jb.in_page() and jb.sel == 1, str(jb.pending))
	for i in 4:
		await _page(t, h, jb, i)
	t.check("jb: back on the menu, nothing pending", not jb.in_page() and jb.pending == -1 and jb.visible and h.title_state == "johnbox")


static func _page(t, h, jb, i: int) -> void:
	var nm: String = NAMES[i]
	var before: int = int(jb.pokes[i])
	jb.sel = i
	await t.press("confirm")
	t.check("jb %s: choosing still pokes (wobble + noise)" % nm, int(jb.pokes[i]) == before + 1, str(jb.pokes))
	await _until(t, func() -> bool: return jb.in_page(), 600)
	var pg = jb.page
	t.check("jb %s: its page opens after the wobble" % nm, jb.in_page() and pg == jb._pages[i] and jb.pending == -1, str(jb.pending))
	if not jb.in_page():
		return
	t.check("jb %s: footer shows the page's hints" % nm, h.title_footer.items == pg.hints(), str(h.title_footer.items))
	# every pressable thing reacts
	var all_ok := true
	var bad := []
	for k in pg.items.size():
		var id: String = str(pg.items[k]["id"])
		if id == "back":
			continue
		pg.sel = k
		await t.press("confirm")
		var ok: bool = int(pg.taps.get(id, 0)) >= 1 and pg.last == id
		if id == "canvas":
			ok = ok and pg.drawing
			await t.press("cancel")
			ok = ok and not pg.drawing and jb.in_page()
		if not ok:
			all_ok = false
			bad.append(id)
	t.check("jb %s: every button reacts (%d)" % [nm, pg.items.size() - 1], all_ok, str(bad))
	match nm:
		"soup":
			pg.sel = pg.index_of("cereal")
			await t.press("confirm")
			await _until(t, func() -> bool: return pg.bowl_food == "cereal", 600)
			t.check("jb soup: the food lands in the bowl and gets a ruling", pg.bowl_food == "cereal" and pg.verdict == "SOUP" and pg._say.contains("soup"), pg.verdict)
			pg.sel = pg.index_of("appeal")
			await t.press("confirm")
			t.check("jb soup: Appeal flips the verdict", pg.verdict == "NOT SOUP", pg.verdict)
		"horse":
			pg.sel = pg.index_of("canvas")
			await t.press("confirm")
			var n0: int = pg.point_count()
			Input.action_press("confirm")
			Input.action_press("nav_right")
			await _until(t, func() -> bool: return pg.point_count() > n0 + 8, 600)
			Input.action_release("nav_right")
			Input.action_release("confirm")
			await t.phys(3)
			t.check("jb horse: stick + held button draws", pg.point_count() > n0 + 8, str(pg.point_count()))
			await t.press("cancel")
			t.check("jb horse: Back stops drawing, page stays", not pg.drawing and jb.in_page())
			var s0: int = pg.strokes.size()
			await _drag(t, pg, [Vector2(500, 300), Vector2(600, 360), Vector2(700, 300), Vector2(800, 420)])
			t.check("jb horse: the mouse draws a new line", pg.strokes.size() == s0 + 1 and jb.in_page(), str(pg.strokes.size()))
			pg.sel = pg.index_of("judge")
			await t.press("confirm")
			t.check("jb horse: the judge holds up a score", pg.card != "" and pg.card != "10/10 ghosts", pg.card)
			pg.sel = pg.index_of("clear")
			await t.press("confirm")
			t.check("jb horse: Clear wipes the canvas", pg.strokes.is_empty())
		"potato":
			pg.q = 0
			pg.sel = pg.index_of("no")
			await t.press("confirm")
			t.check("jb potato: the potato catches a lie", pg.verdict == "LIAR!", pg.verdict)
			var e0: int = pg.eyes_open
			pg.sel = pg.index_of("spud")
			await t.press("confirm")
			t.check("jb potato: poking it opens another eye", pg.eyes_open == e0 + 1, str(pg.eyes_open))
		"chat":
			var m0: int = pg.messages.size()
			pg.sel = pg.index_of("love")
			await t.press("confirm")
			await _until(t, func() -> bool: return pg.messages.size() >= m0 + 2 and not pg.typing and pg._queue.is_empty(), 1200)
			var mine: Dictionary = pg.messages[m0] if pg.messages.size() > m0 else {}
			t.check("jb chat: the reply is sent, autocorrected, and Grandma answers", pg.messages.size() >= m0 + 2 and str(mine.get("oops", "")) == "Love yogurt!" and not bool(pg.messages[-1]["me"]), str(pg.messages.size()))
	# Back: by cancel, the Back button, the mouse, and cancel again
	match i:
		1:
			pg.sel = pg.index_of("back")
			await t.press("confirm")
		2:
			await _click(t, _pt(pg, pg.BACK_RECT.get_center()))
		_:
			await t.press("cancel")
	t.check("jb %s: Back returns to the JohnBOX menu" % nm, not jb.in_page() and jb.visible and h.title_state == "johnbox" and jb.sel == i, h.title_state + " sel " + str(jb.sel))
	t.check("jb %s: footer is the menu's again" % nm, h.title_footer.items == jb.hints(), str(h.title_footer.items))


## Waits as long as johnbox's own wobble timer would need (capped frames).
static func _wait_react(t, jb) -> void:
	var acc := 0.0
	var n := 0
	while acc < jb.REACT + 0.4 and n < 2000:
		await t.get_tree().process_frame
		acc += minf(t.get_process_delta_time(), 1.0 / 30.0)
		n += 1


static func _until(t, cond: Callable, max_phys: int) -> void:
	for n in max_phys:
		if cond.call():
			return
		await t.phys(1)


static func _pt(c, design: Vector2) -> Vector2:
	return c.get_global_transform() * (c._fit() * design)


static func _click(t, pos: Vector2) -> void:
	var vp: Viewport = t.get_viewport()
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	vp.push_input(mm, true)
	await t.get_tree().process_frame
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		vp.push_input(e, true)
		await t.get_tree().process_frame
	await t.phys(4)
	for k in 3:   # hud ignores a confirm within 2 process frames of a click
		await t.get_tree().process_frame


## A mouse drag through design-space points (press, moves, release).
static func _drag(t, pg, pts: Array) -> void:
	var vp: Viewport = t.get_viewport()
	var p0: Vector2 = _pt(pg, pts[0])
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = p0
	e.global_position = p0
	vp.push_input(e, true)
	await t.get_tree().process_frame
	for k in range(1, pts.size()):
		var mm := InputEventMouseMotion.new()
		var p: Vector2 = _pt(pg, pts[k])
		mm.position = p
		mm.global_position = p
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(mm, true)
		await t.get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	var pe: Vector2 = _pt(pg, pts[-1])
	up.position = pe
	up.global_position = pe
	vp.push_input(up, true)
	await t.get_tree().process_frame
	await t.phys(4)
	for k in 3:
		await t.get_tree().process_frame
