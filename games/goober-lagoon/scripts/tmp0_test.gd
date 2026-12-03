extends RefCounted
## Trivia Murder Party 0 checks (JohnBOX's featured card + the lobby), run
## from ui_test.gd while the JohnBOX menu is open. Real input throughout:
## pad/keys through actions, typed letters as key events, the mouse as clicks.
## Leaves the JohnBOX menu open with the lobby closed.

const ABC := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"


static func run(t, h) -> void:
	var jb = h.johnbox
	# ---- the menu: the featured card sits above the four placeholders
	jb.sel = 0
	await t.press("nav_up")
	t.check("tmp0 menu: up from the first game reaches the featured card", jb.sel == jb.FEATURED, str(jb.sel))
	await t.press("nav_left")
	t.check("tmp0 menu: left on the featured card stays (not Back)", jb.sel == jb.FEATURED, str(jb.sel))
	await t.press("nav_down")
	t.check("tmp0 menu: down from the featured card reaches the games", jb.sel == 0, str(jb.sel))
	jb.sel = 1
	await _key(t, KEY_UP, 0)
	t.check("tmp0 menu: the Up arrow key reaches the featured card", jb.sel == jb.FEATURED, str(jb.sel))
	t.check("tmp0 menu: footer says Play on the featured card", _footer_has(h, "Play"), str(h.title_footer.items))
	# every card and Back are still reachable by pad
	var seen := {}
	jb.sel = jb.FEATURED
	for a: String in ["nav_down", "nav_right", "nav_down", "nav_left", "nav_down"]:
		await t.press(a)
		seen[jb.sel] = true
	t.check("tmp0 menu: pad reaches every card and Back", seen.has(0) and seen.has(1) and seen.has(2) and seen.has(3) and seen.has(jb.BACK), str(seen.keys()))
	# mouse: hovering a card selects it; clicking the featured card opens the lobby
	await _move(t, _menu_pt(jb, jb._rect(3).get_center()))
	t.check("tmp0 menu: mouse hover selects a placeholder", jb.sel == 3, str(jb.sel))
	await _click(t, _menu_pt(jb, jb.FEAT.get_center()))
	var lb = jb.lobby
	t.check("tmp0 lobby: clicking the featured card opens the lobby", lb != null and jb.in_lobby() and lb.mode == "lobby" and h.title_state == "johnbox", h.title_state)
	if lb == null:
		return
	t.check("tmp0 lobby: footer shows the lobby's hints", h.title_footer.items == lb.hints(), str(h.title_footer.items))
	t.check("tmp0 lobby: opens on the Add player tile, empty", lb.players.is_empty() and lb.sel == 0, str(lb.sel))
	# ---- Start needs at least one player
	lb.sel = lb.START
	await t.press("confirm")
	t.check("tmp0 lobby: Start does nothing with no players", lb.mode == "lobby" and lb.players.is_empty(), lb.mode)
	# ---- add a player with the letter wheel (pad)
	lb.sel = 0
	await t.press("confirm")
	t.check("tmp0 name: Add player opens the letter wheel", lb.mode == "name" and lb.slot == 0 and lb.nick() == "AAA", lb.mode + " " + lb.nick())
	await t.press("nav_up")
	await t.press("nav_up")
	await t.press("nav_right")
	await t.press("nav_down")
	t.check("tmp0 name: down wraps A to Z", lb.nick() == "CZA" and lb.slot == 1, lb.nick())
	await t.press("nav_up")
	await t.press("confirm")
	await t.press("nav_up")
	t.check("tmp0 name: up/down change the letter, confirm moves on", lb.nick() == "CAB" and lb.slot == 2, lb.nick() + " slot " + str(lb.slot))
	await t.press("nav_right")
	await t.press("nav_right")
	t.check("tmp0 name: right stops at OK", lb.slot == lb.OK_SLOT, str(lb.slot))
	await t.press("confirm")
	t.check("tmp0 pick: OK goes to the character pick", lb.mode == "pick", lb.mode)
	await t.press("nav_right")
	await t.press("confirm")
	t.check("tmp0 pick: picking adds the player", lb.mode == "lobby" and lb.players == [{"nick": "CAB", "cast_id": 1}], str(lb.players))
	t.check("tmp0 lobby: the selection moves to the next Add tile", lb.sel == 1, str(lb.sel))
	# ---- add a player by typing (W = nav_up, E = confirm, S = nav_down: typed, not obeyed)
	await t.press("confirm")
	t.check("tmp0 type: wheel opens for player 2", lb.mode == "name" and lb.edit == -1, lb.mode)
	for ch in "wes":
		await _type(t, ch)
	t.check("tmp0 type: keyboard letters fill the name", lb.nick() == "WES" and lb.slot == lb.OK_SLOT and lb.mode == "name", lb.nick() + " slot " + str(lb.slot) + " " + lb.mode)
	await _type(t, "z")
	t.check("tmp0 type: a 4th letter is ignored (exactly 3)", lb.nick() == "WES" and lb.mode == "name", lb.nick())
	await _key(t, KEY_ENTER, 0)
	t.check("tmp0 type: Enter on OK goes to the pick", lb.mode == "pick", lb.mode)
	t.check("tmp0 pick: starts on a free character", lb.taken_by(lb.pick) < 0, str(lb.pick))
	lb.pick = 1
	await t.press("confirm")
	t.check("tmp0 pick: a taken character can't be picked again", lb.mode == "pick" and lb.players.size() == 1 and lb._nope_by == "CAB", lb.mode + " " + str(lb.players.size()))
	await t.press("nav_right")
	await t.press("confirm")
	t.check("tmp0 pick: a free one can", lb.players.size() == 2 and lb.players[1] == {"nick": "WES", "cast_id": 2}, str(lb.players))
	# ---- backing out of the wheel adds nobody
	await t.press("confirm")
	await _type(t, "q")
	await t.press("cancel")
	t.check("tmp0 name: cancel steps back a letter", lb.mode == "name" and lb.slot == 0, str(lb.slot))
	await t.press("cancel")
	t.check("tmp0 name: cancel on the first letter leaves, adding nobody", lb.mode == "lobby" and lb.players.size() == 2, lb.mode)
	# ---- edit a name
	lb.sel = 0
	await t.press("confirm")
	t.check("tmp0 edit: a player opens their menu", lb.mode == "player" and lb.edit == 0, lb.mode)
	await t.press("confirm")
	t.check("tmp0 edit: Change name starts from their name", lb.mode == "name" and lb.nick() == "CAB", lb.nick())
	await _type(t, "d")
	await t.press("confirm")
	await t.press("confirm")
	await t.press("confirm")
	t.check("tmp0 edit: the new name is kept, character too", lb.mode == "lobby" and lb.players[0] == {"nick": "DAB", "cast_id": 1}, str(lb.players[0]))
	# ---- change character
	await t.press("confirm")
	await t.press("nav_down")
	await t.press("confirm")
	t.check("tmp0 edit: Change character opens on their own (not 'taken')", lb.mode == "pick" and lb.pick == 1, lb.mode + " " + str(lb.pick))
	lb.pick = 2
	await t.press("confirm")
	t.check("tmp0 edit: can't take another player's character", lb.mode == "pick" and int(lb.players[0]["cast_id"]) == 1, str(lb.players[0]))
	lb.pick = 5
	await t.press("confirm")
	t.check("tmp0 edit: changes to a free character", lb.mode == "lobby" and lb.players[0] == {"nick": "DAB", "cast_id": 5}, str(lb.players[0]))
	# ---- remove
	lb.sel = 1
	await t.press("confirm")
	await t.press("nav_down")
	await t.press("nav_down")
	await t.press("confirm")
	t.check("tmp0 remove: Remove takes the player out", lb.mode == "lobby" and lb.players == [{"nick": "DAB", "cast_id": 5}], str(lb.players))
	# ---- the mouse: click Add, click an arrow, click OK, click a character
	var r0: Rect2 = lb._tile(lb.players.size())
	await _click(t, _lobby_pt(lb, r0.get_center()))
	t.check("tmp0 mouse: clicking Add player opens the wheel", lb.mode == "name", lb.mode)
	await _click(t, _lobby_pt(lb, lb._arrow(0, true).get_center()))
	await _click(t, _lobby_pt(lb, lb._box(lb.OK_SLOT).get_center()))
	t.check("tmp0 mouse: arrow changes a letter, OK goes on", lb.mode == "pick" and lb.nick() == "BAA", lb.mode + " " + lb.nick())
	await _click(t, _lobby_pt(lb, lb._cell(5).get_center()))
	t.check("tmp0 mouse: clicking a taken character is refused", lb.mode == "pick" and lb.players.size() == 1, lb.mode)
	await _click(t, _lobby_pt(lb, lb._cell(9).get_center()))
	t.check("tmp0 mouse: clicking a free character adds the player", lb.mode == "lobby" and lb.players.size() == 2 and lb.players[1] == {"nick": "BAA", "cast_id": 9}, str(lb.players))
	# ---- fill to twelve (typing), then the Add tile is gone
	var names := ["ABE", "BOB", "CAT", "DOT", "EVA", "FIG", "GUS", "HAL", "IVY", "JOY"]
	for nm: String in names:
		lb.sel = lb.players.size()
		await t.press("confirm")
		for ch in nm:
			await _type(t, ch)
		await t.press("confirm")
		await t.press("confirm")
	t.check("tmp0 max: twelve players fit", lb.players.size() == 12, str(lb.players.size()))
	t.check("tmp0 max: the Add tile is gone at twelve", lb._slots() == 12 and lb.sel == lb.START, "slots " + str(lb._slots()) + " sel " + str(lb.sel))
	t.check("tmp0 max: the host makes the full joke", lb._say in lb.HOST.lines("full"), lb._say)
	var ids := {}
	var ok3 := true
	for p: Dictionary in lb.players:
		ids[int(p["cast_id"])] = true
		var s: String = str(p["nick"])
		ok3 = ok3 and s.length() == 3 and ABC.contains(s[0]) and ABC.contains(s[1]) and ABC.contains(s[2]) and p.keys() == ["nick", "cast_id"]
	t.check("tmp0 roster: every nick is exactly 3 letters, entries are {nick, cast_id}", ok3, str(lb.players))
	t.check("tmp0 roster: no character is used twice", ids.size() == 12, str(ids.keys()))
	lb.sel = 11
	await t.press("nav_down")
	await t.press("nav_up")
	t.check("tmp0 max: up from Start returns to the grid (not past the last player)", lb.sel <= 11, str(lb.sel))
	# ---- Start: the host greets everyone, then the gag, then back with everyone kept
	var keep: Array = lb.roster()
	lb.sel = lb.START
	await t.press("confirm")
	t.check("tmp0 start: Start opens the host's greeting", lb.mode == "greet" and lb.greet_i == 0, lb.mode)
	var g: Array = lb._greet
	var per_player := g.size() > keep.size()
	for i in (keep.size() if per_player else 0):
		var line: String = str(g[i + 1]["text"])
		per_player = per_player and line.contains(str(keep[i]["nick"])) and line.contains(lb.CAST.cast_name(int(keep[i]["cast_id"])))
	t.check("tmp0 start: a greeting line per player, by nickname and character", per_player and g.size() == keep.size() + 2 + lb.HOST.lines("greet_gag").size(), str(g.size()))
	var gag_seen := false
	for n in 80:
		if lb.mode != "greet":
			break
		if lb.greet_i < g.size() and int(g[lb.greet_i]["cast"]) == -2:
			gag_seen = true
		await t.press("confirm")
	t.check("tmp0 start: the 'not built yet' gag plays", gag_seen)
	t.check("tmp0 start: back to the lobby with the players kept", lb.mode == "lobby" and lb.players == keep and jb.in_lobby(), lb.mode + " " + str(lb.players.size()))
	await t.press("confirm")
	t.check("tmp0 start: Start again", lb.mode == "greet")
	await t.press("cancel")
	t.check("tmp0 start: cancel skips the greeting, players kept", lb.mode == "lobby" and lb.players == keep, lb.mode)
	# ---- Back asks first
	lb.sel = lb.BACK
	await t.press("confirm")
	t.check("tmp0 back: Back asks first, on Stay", lb.mode == "leave" and lb.row == 0 and jb.in_lobby(), lb.mode)
	await t.press("confirm")
	t.check("tmp0 back: Stay keeps everyone", lb.mode == "lobby" and lb.players == keep and jb.in_lobby(), lb.mode)
	await t.press("cancel")
	t.check("tmp0 back: cancel in the lobby asks too", lb.mode == "leave", lb.mode)
	await t.press("nav_right")
	await t.press("confirm")
	t.check("tmp0 back: Leave returns to the JohnBOX menu", not jb.in_lobby() and h.title_state == "johnbox" and jb.visible and jb.sel == jb.FEATURED, h.title_state)
	t.check("tmp0 back: leaving forgets the players", lb.players.is_empty())
	t.check("tmp0 back: footer is the menu's again", _footer_has(h, "Play"), str(h.title_footer.items))
	# ---- an empty lobby leaves without asking
	await t.press("confirm")
	t.check("tmp0 back: the lobby reopens", jb.in_lobby() and lb.mode == "lobby")
	await t.press("cancel")
	t.check("tmp0 back: an empty lobby leaves without asking", not jb.in_lobby() and h.title_state == "johnbox", lb.mode)
	await t.phys(3)


static func _footer_has(h, word: String) -> bool:
	for it in h.title_footer.items:
		if str(it[1]) == word:
			return true
	return false


static func _menu_pt(jb, design: Vector2) -> Vector2:
	return jb.get_global_transform() * (jb._fit() * design)


static func _lobby_pt(lb, design: Vector2) -> Vector2:
	return lb.get_global_transform() * (lb._fit() * design)


## A real key press + release (through Input, like a keyboard).
static func _key(t, code: Key, uni: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = uni if down else 0
		e.pressed = down
		Input.parse_input_event(e)
		await t.get_tree().process_frame
		await t.get_tree().process_frame
	await t.phys(3)


static func _type(t, ch: String) -> void:
	var up := ch.to_upper()
	await _key(t, (KEY_A + ABC.find(up)) as Key, ch.unicode_at(0))


static func _move(t, pos: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	t.get_viewport().push_input(mm, true)
	await t.get_tree().process_frame
	await t.phys(2)


static func _click(t, pos: Vector2) -> void:
	await _move(t, pos)
	var vp: Viewport = t.get_viewport()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		vp.push_input(e, true)
		await t.get_tree().process_frame
	await t.phys(4)
	# hud ignores a confirm within 2 process frames of a click (the click's own
	# press); on a busy machine phys(4) can pass in fewer, so wait those out
	for i in 3:
		await t.get_tree().process_frame
