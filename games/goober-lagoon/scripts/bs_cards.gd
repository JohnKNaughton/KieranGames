extends Control
## BIOSLOP full-screen cards (SHELL), driven by bs_title.gd. One card at a time; each
## ends with finished(kind, result).
##   mission_start(idx, title, subtitle)  "MISSION N START!" (auto, ~2 s, upper third; result null)
##   mission_complete(idx, rows)          "MISSION COMPLETE!" + per-player tally (✕ or 12 s)
##        rows: [{slot, name, score, kills, rescues, acc (0..1 or -1)}]
##   continue_prompt(devices)             "CONTINUE?" 9..0 (result true = continue)
##   game_over()                          "GAME OVER" (✕ or 4 s)
##   ending()                             the final ending placeholder card (✕)
##   name_entry(slot, device, score)      3 letters, arcade style (result "ABC")
##   high_scores(rank)                    the top 10 table, `rank` row flashing (✕ / 15 s)
##   group_name(players, deaths)          the whole squad enters initials at once, each on their
##        own pad (players: [{slot, device, hero}]; result ["JKN", "ABC"] in slot order)
##   best_runs(rank)                      BEST RUNS OF ALL TIME by total deaths (✕ / 20 s)
## mission_complete also shows the squad's death count (data "deaths").
## Text the user writes lives in ENDING_* below (WRITING_NEEDED.md, "BIOSLOP").

signal finished(kind: String, result: Variant)

const UI := preload("res://scripts/ui_kit.gd")
const SAVE := preload("res://scripts/bs_save.gd")
# WRITING NEEDED (user): the ending card shown after The Slop Core.
const ENDING_TITLE := "THE SLOP IS STOPPED!"
const ENDING_TEXT := "The Slop Core is toast and every beach is sparkling again!"
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?-. "
const SLIME := Color("9bff3a")
const SLIME_DK := Color("1d5a12")

var pads
var flow
var kind := ""
var sign_up := false   # mission_start: the level's own title sign is on screen (short banner)
var t := 0.0
var data := {}
var devices: Array = []


var cheer: Control = null   # bs_cheer.gd: cheering hero models over complete / ending / group


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if ResourceLoader.exists("res://scripts/bs_cheer.gd"):
		cheer = load("res://scripts/bs_cheer.gd").new()
		add_child(cheer)


## [{slot, hero}] for the cheering lineup on this card ([] = none).
func lineup() -> Array:
	var src: Array = []
	match kind:
		"complete":
			src = data.get("rows", [])
		"ending":
			src = data.get("heroes", [])
		"group":
			src = data.get("players", [])
	var out: Array = []
	for e in src:
		out.append({"slot": int(e.get("slot", out.size())), "hero": str(e.get("hero", ""))})
	return out


## Where each cheering hero stands on the current card (screen px), in lineup() order.
func lineup_rects(vs: Vector2) -> Array:
	var out: Array = []
	var n := lineup().size()
	match kind:
		"complete":
			var w := minf(360.0, (vs.x - 80.0) / maxi(n, 1) - 20.0)
			var x0 := vs.x * 0.5 - (w + 20.0) * maxi(n, 1) * 0.5 + 10.0
			for i in n:
				var drop := clampf((t - 0.5 - i * 0.15) * 4.0, 0.0, 1.0)
				out.append(Rect2(x0 + i * (w + 20.0) + w * 0.5 - 110.0, 140.0 - (1.0 - drop) * 600.0, 220, 250))
		"ending":
			var gw := 240.0
			var x1 := vs.x * 0.5 - gw * n * 0.5
			for i in n:
				out.append(Rect2(x1 + i * gw + 10.0, 520, 220, 250))
		"group":
			var w2 := minf(370.0, (vs.x - 60.0) / maxi(n, 1) - 16.0)
			var x2 := vs.x * 0.5 - (w2 + 16.0) * maxi(n, 1) * 0.5 + 8.0
			for i in n:
				out.append(Rect2(x2 + i * (w2 + 16.0) + w2 * 0.5 - 80.0, 336, 160, 175))
	return out


func _sync_cheer() -> void:
	if cheer == null:
		return
	var heroes := lineup()
	if not visible or heroes.is_empty():
		if cheer.visible:
			cheer.hide_lineup()
		return
	var vs := size
	if vs.x < 10.0:
		vs = get_viewport_rect().size
	if not cheer.visible:
		cheer.show_lineup(heroes, lineup_rects(vs))
	else:
		cheer.place(lineup_rects(vs))


func _show(k: String, d: Dictionary) -> void:
	kind = k
	data = d
	t = 0.0
	devices = []   # anyone may press on; continue_prompt narrows it after
	if cheer != null:
		cheer.hide_lineup()   # _process shows this card's lineup (if any)
	visible = true
	queue_redraw()


func hide_card() -> void:
	kind = ""
	visible = false
	if cheer != null:
		cheer.hide_lineup()


## true when CORE's run is no longer waiting on CONTINUE? (state left "continue", or the
## main / mission is gone). false when there's no main to ask (cards used standalone).
func _left_continue() -> bool:
	if flow == null or not is_instance_valid(flow):
		return false
	var m = flow.get("main")
	if m == null:
		return false
	if not is_instance_valid(m):
		return true
	var st = m.get("state")
	return st != null and str(st) != "continue"


func _end(result: Variant = null) -> void:
	var k := kind
	hide_card()
	finished.emit(k, result)


func mission_start(idx: int, title: String, subtitle: String) -> void:
	sign_up = false
	_show("mission_start", {"idx": idx, "title": title, "subtitle": subtitle})


func mission_complete(idx: int, rows: Array, deaths: int = -1, friends: String = "") -> void:
	_show("complete", {"idx": idx, "rows": rows})
	if deaths >= 0:
		data["deaths"] = deaths
	if friends != "":
		data["friends"] = friends   # GROTTO's Grotto.summary(idx), e.g. "FRIENDS FOUND 4/15  (here 1/3)"


## The dramatic beat before the TRUE FINALE (Mission 7): "...WAIT." then "SOMETHING'S COOKING."
## Auto-advances after 4.2 s (✕ hurries it after 2 s).
func cooking() -> void:
	_show("cooking", {})


func continue_prompt(devs: Array) -> void:
	_show("continue", {})
	devices = devs.duplicate()


func game_over() -> void:
	_show("gameover", {})
	_announce("game_over")


## heroes: [{slot, hero}] to cheer under the ending text ([] = none).
func ending(heroes: Array = []) -> void:
	_show("ending", {"heroes": heroes})


func name_entry(slot: int, device: int, score: int) -> void:
	_show("name", {"slot": slot, "device": device, "score": score, "letters": [0, 0, 0], "pos": 0})


func group_name(players: Array, deaths: int) -> void:
	var ps: Array = []
	for p in players:
		ps.append({"slot": int(p.get("slot", 0)), "device": int(p.get("device", -1)), "hero": str(p.get("hero", "")),
			"letters": [0, 0, 0], "pos": 0, "done": false})
	ps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	_show("group", {"players": ps, "deaths": deaths})


func best_runs(rank: int = -1) -> void:
	_show("runs", {"rank": rank, "rows": SAVE.runs()})


func high_scores(rank: int = -1) -> void:
	_show("scores", {"rank": rank, "rows": SAVE.scores()})


## Seconds left on the CONTINUE? count (9 -> 0).
func continue_left() -> int:
	return clampi(9 - int(t / 1.0), 0, 9)


func _ok_any() -> bool:
	return pads != null and pads.any_p("ok", devices) != -99


## The level already shows its name as a big in-world sign (Kit.label with the mission
## title) on screen: the banner then shortens to "MISSION n" + "GO!" so the name isn't said twice.
func _title_sign_on_screen() -> bool:
	if flow == null or not is_instance_valid(flow):
		return false
	var m = flow.get("main")
	var ms = m.get("mission") if m != null and is_instance_valid(m) else null
	var cam := get_viewport().get_camera_3d()
	var title := str(data.get("title", "")).strip_edges().to_upper()
	if ms == null or not is_instance_valid(ms) or cam == null or title == "":
		return false
	for n in (ms as Node).find_children("*", "Label3D", true, false):
		var l := n as Label3D
		var txt := l.text.strip_edges().to_upper()
		if (txt == title or (title.length() >= 4 and txt.contains(title))) and l.is_visible_in_tree() and cam.is_position_in_frustum(l.global_position):
			return true
	return false

## a snack draft, dare vote or pause menu is up (the dare / pause freeze the world)
func _overlay_up() -> bool:
	if flow == null or not is_instance_valid(flow):
		return false
	if str(flow.get("state")) == "draft":
		return true
	var m = flow.get("main")
	return m != null and is_instance_valid(m) and bool(m.get("paused"))


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta / maxf(Engine.time_scale, 0.01)   # menus ignore hitstop / slow-mo
	_sync_cheer()
	match kind:
		"mission_start":
			# a snack draft / dare vote opening on top ends the banner (never two overlays at once)
			if t > START_T or _overlay_up():
				_end()
			elif not sign_up and Engine.get_process_frames() % 6 == 0:
				sign_up = _title_sign_on_screen()
		"complete":
			if (t > 2.4 and _ok_any()) or t > 12.0:
				_end()
		"continue":
			# the game moved on (continue_run, a continue_player drop-in, a mission change or
			# restart): never count a live run down to GAME OVER
			if _left_continue():
				_end("cancel")
				return
			if pads != null:
				var cdevs := devices
				if pads.has_method("connected") and not devices.any(func(dv) -> bool: return pads.connected(int(dv))):
					cdevs = []   # every party pad is unplugged: anyone (the keyboard) may continue
				if pads.any_p("ok", cdevs) != -99:
					_sfx("coin")
					_end(true)
					return
				if pads.any_p("back", cdevs) != -99:
					t = floorf(t) + 1.0   # ○ hurries the count
					_sfx("ui_move")
			if t >= 10.0:
				_end(false)
		"gameover":
			if _left_continue():
				_end("cancel")   # someone dropped back in during GAME OVER: the run lives on
				return
			if (t > 1.5 and _ok_any()) or t > 4.0:
				_end()
		"cooking":
			if (t > 2.0 and _ok_any()) or t > 4.2:
				_end()
		"ending":
			if t > 2.0 and _ok_any():
				_end()
		"scores":
			if (t > 1.0 and _ok_any()) or t > 15.0:
				_end()
		"name":
			_name_input()
		"group":
			_group_input()
		"runs":
			if (t > 1.0 and _ok_any()) or t > 20.0:
				_end()
	queue_redraw()


func _group_input() -> void:
	if pads == null:
		return
	var n := LETTERS.length()
	var all_done := true
	for e in data["players"]:
		var d := int(e["device"])
		var L: Array = e["letters"]
		var pos := int(e["pos"])
		if e["done"]:
			if pads.p(d, "back"):
				pads.eat(d, "back")
				e["done"] = false
				_sfx("ui_back")
			continue
		if pads.has_method("connected") and not pads.connected(d):
			e["done"] = true   # pad unplugged: keep the letters so far, don't hold the others
			continue
		all_done = false
		if pads.p(d, "up"):
			L[pos] = (int(L[pos]) + 1) % n
			_sfx("ui_move")
		elif pads.p(d, "down"):
			L[pos] = (int(L[pos]) - 1 + n) % n
			_sfx("ui_move")
		elif pads.p(d, "left") or pads.p(d, "back"):
			pads.eat(d, "back")
			if pos > 0:
				e["pos"] = pos - 1
				_sfx("ui_back")
		elif pads.p(d, "right") or pads.p(d, "ok"):
			pads.eat(d, "ok")
			_sfx("ui_ok")
			if pos >= 2:
				e["done"] = true
			else:
				e["pos"] = pos + 1
	if all_done and not (data["players"] as Array).is_empty():
		var names: Array = []
		for e in data["players"]:
			var s := ""
			for i in e["letters"]:
				s += LETTERS[int(i)]
			names.append(SAVE.clean_name(s))   # "   " -> "???"
		_end(names)


func _name_input() -> void:
	if pads == null:
		return
	var d := int(data["device"])
	if pads.has_method("connected") and not pads.connected(d):
		d = -1   # their pad was unplugged: the keyboard can finish the name
	var L: Array = data["letters"]
	var pos := int(data["pos"])
	var n := LETTERS.length()
	if pads.p(d, "up"):
		L[pos] = (int(L[pos]) + 1) % n
		_sfx("ui_move")
	elif pads.p(d, "down"):
		L[pos] = (int(L[pos]) - 1 + n) % n
		_sfx("ui_move")
	elif pads.p(d, "left") or pads.p(d, "back"):
		pads.eat(d, "back")
		if pos > 0:
			data["pos"] = pos - 1
			_sfx("ui_back")
	elif pads.p(d, "right") or pads.p(d, "ok"):
		pads.eat(d, "ok")
		_sfx("ui_ok")
		if pos >= 2:
			_end(entered_name())
		else:
			data["pos"] = pos + 1


func entered_name() -> String:
	var s := ""
	for i in data.get("letters", []):
		s += LETTERS[int(i)]
	return SAVE.clean_name(s)   # "   " -> "???"


func _sfx(id: String) -> void:
	if flow != null and flow.has_method("sfx"):
		flow.sfx(id)


func _announce(id: String) -> void:
	if flow != null and flow.has_method("announce"):
		flow.announce(id)


# ------------------------------------------------------------------ drawing

## Big slimy headline: dark goo outline, lime body, a little top shine, letters bob.
func slime_text(pos: Vector2, text: String, fs: int, width: float, body: Color = SLIME, wob: float = 1.0) -> void:
	var f := UI.font_title()
	var total := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := pos.x + (width - total) * 0.5
	for i in text.length():
		var ch := text[i]
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(x, pos.y + sin(t * 5.0 + i * 0.7) * fs * 0.05 * wob)
		draw_string_outline(f, p + Vector2(0, fs * 0.06), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.22), Color(0, 0, 0, 0.45))
		draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.2), SLIME_DK if body == SLIME else body.darkened(0.7))
		draw_string(f, p + Vector2(-2, -3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, body.lightened(0.55))
		draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, body)
		x += w


func _pop(k: float) -> float:
	# 0 -> overshoot -> 1 slam
	if k >= 1.0:
		return 1.0
	return 1.0 + sin(k * PI) * 0.35 * (1.0 - k)


func _draw() -> void:
	var vs := size
	match kind:
		"mission_start":
			_draw_mission_start(vs)
		"complete":
			_draw_complete(vs)
		"continue":
			_draw_continue(vs)
		"gameover":
			draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.0, 0.05, minf(t * 2.0, 0.9)))
			draw_rect(Rect2(0, vs.y * 0.5 - 170, vs.x, 330), Color(0.07, 0.01, 0.06, minf(t * 2.0, 1.0)))   # solid backing (QA)
			_slam("GAME OVER", vs.y * 0.5, 150, Color("ff5a5a"))
			UI.draw_text(self, UI.font(), Vector2(0, vs.y * 0.5 + 110), "The slop wins... this time.", 34, Color(1, 1, 1, 0.9), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		"ending":
			draw_rect(Rect2(Vector2.ZERO, vs), Color(0.04, 0.03, 0.1, 1.0))
			_confetti(vs)
			slime_text(Vector2(0, vs.y * 0.32), ENDING_TITLE, 96, vs.x)
			UI.draw_text(self, UI.font(), Vector2(0, vs.y * 0.52), ENDING_TEXT, 36, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			if t > 2.0:
				UI.draw_text(self, UI.font(), Vector2(0, vs.y - 60), "✕  continue", 30, Color(1, 1, 1, 0.6 + 0.4 * sin(t * 4.0)), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		"cooking":
			_draw_cooking(vs)
		"name":
			_draw_name(vs)
		"scores":
			_draw_scores(vs)
		"group":
			_draw_group(vs)
		"runs":
			draw_runs_table(self, vs, data.get("rows", []), int(data.get("rank", -1)), t)
			if t > 1.0:
				UI.draw_text(self, UI.font(), Vector2(0, vs.y - 18), "✕  done", 26, Color(1, 1, 1, 0.6 + 0.4 * sin(t * 4.0)), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _draw_cooking(vs: Vector2) -> void:
	# lights cut out, a beat of silence, then the goo starts bubbling
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.0, 0.0, minf(t * 2.5, 0.95)))
	if t > 0.5:
		var k := clampf((t - 0.5) * 2.0, 0.0, 1.0)
		UI.draw_text(self, UI.font_title(), Vector2(0, vs.y * 0.40), "...WAIT.", 92, Color(1, 1, 1, k), 12, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if t > 1.6:
		var save_t := t
		t = t - 1.6   # _slam animates from its own zero
		_slam("SOMETHING'S COOKING.", vs.y * 0.62, 104, Color("ff4f7a"))
		t = save_t
		for i in 9:   # bubbles rising off the words
			var bx := vs.x * (0.18 + i * 0.08) + sin(t * 2.0 + i) * 12.0
			var by := vs.y * 0.62 - fmod((t - 1.6) * (90.0 + i * 13.0) + i * 40.0, 300.0)
			draw_arc(Vector2(bx, by), 8.0 + (i % 3) * 5.0, 0, TAU, 18, Color(Color("ff4f7a"), 0.5), 3.0)
	if t > 2.0:
		UI.draw_text(self, UI.font(), Vector2(0, vs.y - 50), "✕  hurry up", 26, Color(1, 1, 1, 0.4), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _slam(text: String, y: float, fs: int, col: Color = SLIME) -> void:
	var k := clampf(t / 0.35, 0.0, 1.0)
	var sc := lerpf(3.0, 1.0, k) * _pop(clampf((t - 0.35) / 0.3, 0.0, 1.0)) if k < 1.0 else _pop(clampf((t - 0.35) / 0.3, 0.0, 1.0))
	var vs := size
	draw_set_transform(Vector2(vs.x * 0.5, y) * (1.0 - sc), 0.0, Vector2(sc, sc))
	slime_text(Vector2(0, y), text, fs, vs.x, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The start banner: short, and in the upper third so the heroes dropping in stay visible (QA).
const START_T := 2.0
func _draw_mission_start(vs: Vector2) -> void:
	var a := clampf(minf(t * 4.0, (START_T - t) * 3.0), 0.0, 1.0)
	var cy := vs.y * 0.27
	var band := Rect2(0, cy - 120, vs.x, 250)
	draw_rect(band, Color(0.06, 0.03, 0.12, 0.85 * a))
	draw_rect(Rect2(0, band.position.y, vs.x, 8), Color(SLIME, a))
	draw_rect(Rect2(0, band.end.y - 8, vs.x, 8), Color(SLIME, a))
	if a <= 0.01 or t > START_T - 0.15:
		return
	var idx := int(data.get("idx", 0))
	if sign_up:
		# the level's sign already names the place: just the number and a GO!
		_slam("MISSION %d" % SAVE.pos_of(idx) if idx >= 1 else "TEST ZONE", cy - 20, 96)   # chapter POSITION, not id
		_slam("GO!", cy + 80, 72, Color("ffd23f"))
		return
	_slam("MISSION %d START!" % SAVE.pos_of(idx) if idx >= 1 else "TEST ZONE START!", cy - 20, 96)
	var slide := clampf((t - 0.3) * 3.5, 0.0, 1.0)
	UI.draw_text(self, UI.font_title(), Vector2(lerpf(-vs.x, 0, slide), cy + 58), str(data.get("title", "")).to_upper(), 48, Color("ffd23f"), 12, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.draw_text(self, UI.font(), Vector2(lerpf(vs.x, 0, slide), cy + 100), str(data.get("subtitle", "")), 28, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _draw_complete(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.03, 0.12, minf(t * 3.0, 0.88)))
	_confetti(vs)
	_slam("MISSION COMPLETE!", 108, 92)
	var rows: Array = data.get("rows", [])
	var n := maxi(rows.size(), 1)
	var w := minf(360.0, (vs.x - 80.0) / n - 20.0)
	var x0 := vs.x * 0.5 - (w + 20.0) * n * 0.5 + 10.0
	var count := clampf((t - 0.7) / 1.4, 0.0, 1.0)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var slot := int(r.get("slot", i))
		var col: Color = SAVE.SLOT_COLORS[slot % 4]
		var box := Rect2(x0 + i * (w + 20.0), 372, w, 400)   # the hero cheers on top of it
		var drop := clampf((t - 0.5 - i * 0.15) * 4.0, 0.0, 1.0)
		box.position.y -= (1.0 - drop) * 600.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.95)
		sb.border_color = col
		sb.set_border_width_all(6)
		sb.set_corner_radius_all(22)
		draw_style_box(sb, box)
		var f := UI.font_title()
		UI.draw_text(self, f, Vector2(box.position.x, box.position.y + 50), "P%d" % (slot + 1), 42, col, 10, HORIZONTAL_ALIGNMENT_CENTER, w)
		UI.draw_text(self, UI.font(), Vector2(box.position.x, box.position.y + 86), str(r.get("name", "")).to_upper(), 26, Color.WHITE, 6, HORIZONTAL_ALIGNMENT_CENTER, w)
		var lines: Array = []
		if r.has("kills"):
			lines.append(["SLOP POPPED", str(int(int(r["kills"]) * count))])
		if r.has("rescues"):
			lines.append(["RESCUES", str(int(int(r["rescues"]) * count))])
		if r.has("deaths"):
			lines.append(["DEATHS", str(int(r["deaths"]))])
		if float(r.get("acc", -1.0)) >= 0.0:
			lines.append(["ACCURACY", "%d%%" % int(float(r["acc"]) * 100.0 * count)])
		for j in lines.size():
			var y := box.position.y + 136 + j * 44
			UI.draw_text(self, UI.font(), Vector2(box.position.x + 22, y), str(lines[j][0]), 24, Color(1, 1, 1, 0.8), 5)
			UI.draw_text(self, f, Vector2(box.position.x, y), str(lines[j][1]), 36, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_RIGHT, w - 22)
		UI.draw_text(self, UI.font(), Vector2(box.position.x, box.end.y - 84), "SCORE", 24, Color(1, 1, 1, 0.8), 5, HORIZONTAL_ALIGNMENT_CENTER, w)
		UI.draw_text(self, f, Vector2(box.position.x, box.end.y - 26), str(int(int(r.get("score", 0)) * count)), 54, Color("ffd23f"), 12, HORIZONTAL_ALIGNMENT_CENTER, w)
	if data.has("deaths"):
		var dc := Vector2(vs.x * 0.5 - (430.0 if data.has("friends") else 110.0), vs.y - 92)
		draw_skull(self, dc, 20.0)
		UI.draw_text(self, UI.font_title(), dc + Vector2(30, 14), "SQUAD DEATHS: %d" % int(int(data["deaths"]) * count), 34, Color.WHITE, 8)
	if data.has("friends"):   # beside the squad deaths (or centred when there's no death line)
		var fk := clampf((t - 1.2) * 3.0, 0.0, 1.0)
		var ftxt := "♥ " + str(data["friends"])
		if data.has("deaths"):
			UI.draw_text(self, UI.font_title(), Vector2(vs.x * 0.5 + 10, vs.y - 78), ftxt, 30, Color(Color("ffb3e0"), fk), 8)
		else:
			UI.draw_text(self, UI.font_title(), Vector2(0, vs.y - 78), ftxt, 30, Color(Color("ffb3e0"), fk), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if t > 2.4:
		UI.draw_text(self, UI.font(), Vector2(0, vs.y - 22), "✕  onward!", 30, Color(1, 1, 1, 0.6 + 0.4 * sin(t * 4.0)), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _draw_continue(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.0, 0.08, minf(t * 3.0, 0.9)))
	# a solid backing so world labels / barks never print through the letters (QA)
	draw_rect(Rect2(0, vs.y * 0.18, vs.x, vs.y * 0.82), Color(0.06, 0.02, 0.1, minf(t * 3.0, 1.0)))
	slime_text(Vector2(0, vs.y * 0.36), "CONTINUE?", 120, vs.x, Color("ffd23f"))
	var n := continue_left()
	var frac := 1.0 - fmod(t, 1.0)
	var fs := int(230 + 60 * frac * frac)
	slime_text(Vector2(0, vs.y * 0.5 + fs * 0.42), str(n), fs, vs.x, Color("ff5a5a") if n <= 3 else SLIME, 0.3)
	UI.draw_text(self, UI.font(), Vector2(0, vs.y - 90), "✕  KEEP BLASTING!   (your score goes back to 0)", 34, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _draw_name(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.03, 0.12, 1.0))   # solid: no world text bleeds through
	var slot := int(data.get("slot", 0))
	var col: Color = SAVE.SLOT_COLORS[slot % 4]
	slime_text(Vector2(0, 200), "NEW HIGH SCORE!", 100, vs.x, Color("ffd23f"))
	UI.draw_text(self, UI.font_title(), Vector2(0, 290), "P%d   %d" % [slot + 1, int(data.get("score", 0))], 54, col, 12, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	var L: Array = data.get("letters", [0, 0, 0])
	var pos := int(data.get("pos", 0))
	for i in 3:
		var c := Vector2(vs.x * 0.5 + (i - 1) * 170.0, 520)
		var on := i == pos
		var r := Rect2(c.x - 70, c.y - 110, 140, 170)
		UI.draw_rr(self, r, Color(col, 0.35) if on else Color(1, 1, 1, 0.08), 20)
		if on:
			var bob := sin(t * 7.0) * 5.0
			UI.draw_text(self, UI.font_title(), Vector2(r.position.x, r.position.y - 6 - bob), "▲", 34, col, 6, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			UI.draw_text(self, UI.font_title(), Vector2(r.position.x, r.end.y + 42 + bob), "▼", 34, col, 6, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var ch := LETTERS[int(L[i])]
		UI.draw_text(self, UI.font_title(), Vector2(r.position.x, c.y + 30), "_" if ch == " " else ch, 120, Color.WHITE if on else Color(1, 1, 1, 0.7), 14, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	UI.draw_text(self, UI.font(), Vector2(0, vs.y - 60), "▲▼ letter    ✕ next    ○ back", 30, Color(1, 1, 1, 0.85), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _draw_scores(vs: Vector2) -> void:
	draw_scores_table(self, vs, data.get("rows", []), int(data.get("rank", -1)), t)
	if t > 1.0:
		UI.draw_text(self, UI.font(), Vector2(0, vs.y - 40), "✕  done", 30, Color(1, 1, 1, 0.6 + 0.4 * sin(t * 4.0)), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


## The top-10 table (also used by the title's High Scores page).
static func draw_scores_table(ci: CanvasItem, vs: Vector2, rows: Array, rank: int, tt: float) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.06, 0.03, 0.12, 1.0))   # solid: no world text bleeds through
	var f := UI.font_title()
	UI.draw_text(ci, f, Vector2(0, 120), "HIGH SCORES", 92, SLIME, 18, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	var cols := [vs.x * 0.5 - 420, vs.x * 0.5 - 300, vs.x * 0.5 - 60, vs.x * 0.5 + 200, vs.x * 0.5 + 330]
	if rows.is_empty():
		UI.draw_text(ci, UI.font(), Vector2(0, vs.y * 0.5), "No scores yet. Go blast some slop!", 40, Color(1, 1, 1, 0.85), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		return
	for i in mini(rows.size(), 10):
		var r: Dictionary = rows[i]
		var y := 210.0 + i * 60.0
		var col := Color.WHITE
		if i == 0:
			col = Color("ffd23f")
		if i == rank:
			col = Color("ffd23f") if fmod(tt, 0.5) < 0.3 else Color("ff5a5a")
			UI.draw_rr(ci, Rect2(cols[0] - 20, y - 46, 900, 58), Color(1, 1, 1, 0.12), 20)
		UI.draw_text(ci, f, Vector2(cols[0], y), "%d." % (i + 1), 40, col, 8)
		UI.draw_text(ci, f, Vector2(cols[1], y), str(r.get("name", "???")), 44, col, 8)
		UI.draw_text(ci, f, Vector2(cols[2], y), str(int(r.get("score", 0))), 44, col, 8, HORIZONTAL_ALIGNMENT_RIGHT, 220)
		UI.draw_text(ci, UI.font(), Vector2(cols[3], y), "M%d" % SAVE.pos_of(int(r.get("mission", 1))), 30, Color(1, 1, 1, 0.75), 6)
		var arc := str(r.get("diff", "easy")) == "arcade"
		UI.draw_text(ci, UI.font(), Vector2(cols[4], y), "ARCADE" if arc else "EASY", 26, Color("ff5a5a") if arc else Color("5ed46a"), 6)


func _confetti(vs: Vector2) -> void:
	var cols := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f"), SLIME, Color("ff4fb0")]
	for k in 60:
		var x := fmod(k * 263.0 + sin(t * 1.3 + k) * 40.0, vs.x)
		var y := fmod(k * 131.0 + t * (90.0 + (k % 7) * 25.0), vs.y + 40.0) - 20.0
		var r := 5.0 + (k % 4) * 2.0
		draw_set_transform(Vector2(x, y), t * (1.0 + (k % 5)) + k, Vector2.ONE)
		draw_rect(Rect2(-r, -r * 0.5, r * 2.0, r), cols[k % cols.size()])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_group(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.03, 0.12, 0.96))
	_confetti(vs)
	slime_text(Vector2(0, 150), "A BEST RUN OF ALL TIME!", 84, vs.x, Color("ffd23f"))
	var dc := Vector2(vs.x * 0.5 - 150, 222)
	draw_skull(self, dc, 22.0)
	UI.draw_text(self, UI.font_title(), dc + Vector2(34, 16), "ONLY %d SQUAD DEATHS" % int(data.get("deaths", 0)), 40, Color.WHITE, 10)
	UI.draw_text(self, UI.font(), Vector2(0, 290), "Everybody: sign the squad in!", 30, Color(1, 1, 1, 0.85), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	var ps: Array = data.get("players", [])
	var n := maxi(ps.size(), 1)
	var w := minf(370.0, (vs.x - 60.0) / n - 16.0)
	var x0 := vs.x * 0.5 - (w + 16.0) * n * 0.5 + 8.0
	for i in ps.size():
		var e: Dictionary = ps[i]
		var col: Color = SAVE.SLOT_COLORS[int(e["slot"]) % 4]
		var box := Rect2(x0 + i * (w + 16.0), 330, w, 420)   # the hero cheers in its top part
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.95)
		sb.border_color = col
		sb.set_border_width_all(6)
		sb.set_corner_radius_all(22)
		draw_style_box(sb, box)
		if cheer == null:
			var ico := hero_icon(str(e["hero"]), col, 96)
			if ico != null:
				draw_texture_rect(ico, Rect2(box.position + Vector2(w * 0.5 - 40, 40), Vector2(80, 80)), false)
		UI.draw_text(self, UI.font_title(), Vector2(box.position.x + 20, box.position.y + 46), "P%d" % (int(e["slot"]) + 1), 36, col, 8)
		var L: Array = e["letters"]
		var cw := minf(96.0, (w - 40.0) / 3.0)
		for j in 3:
			var r := Rect2(box.position.x + w * 0.5 + (j - 1.5) * (cw + 6.0) + 3.0, box.position.y + 205, cw, 120)
			var on: bool = j == int(e["pos"]) and not e["done"]
			UI.draw_rr(self, r, Color(col, 0.4) if on else Color(1, 1, 1, 0.08), 14)
			if on:
				var bob := sin(t * 7.0) * 4.0
				UI.draw_text(self, UI.font_title(), Vector2(r.position.x, r.position.y - 4 - bob), "▲", 24, col, 5, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
				UI.draw_text(self, UI.font_title(), Vector2(r.position.x, r.end.y + 30 + bob), "▼", 24, col, 5, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			var ch := LETTERS[int(L[j])]
			UI.draw_text(self, UI.font_title(), Vector2(r.position.x, r.position.y + 88), "_" if ch == " " else ch, 80, Color.WHITE, 10, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if e["done"]:
			UI.draw_rr(self, Rect2(box.position.x + 24, box.end.y - 56, w - 48, 44), col, 18)
			UI.draw_text(self, UI.font_title(), Vector2(box.position.x, box.end.y - 22), "SIGNED!", 30, UI.INK, 0, HORIZONTAL_ALIGNMENT_CENTER, w)
	UI.draw_text(self, UI.font(), Vector2(0, vs.y - 50), "on your own pad:  ▲▼ letter    ✕ next    ○ back", 28, Color(1, 1, 1, 0.85), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


## A little goo skull (the death counter icon).
static func draw_skull(ci: CanvasItem, c: Vector2, r: float, col: Color = Color("e8ffd0")) -> void:
	ci.draw_circle(c, r + 3.0, UI.INK)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.55 - 3.0, r * 0.3), Vector2(r * 1.1 + 6.0, r * 0.8 + 3.0)), UI.INK)
	ci.draw_circle(c, r, col)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.55, r * 0.3), Vector2(r * 1.1, r * 0.8)), col)
	ci.draw_circle(c + Vector2(-r * 0.38, -r * 0.05), r * 0.27, UI.INK)
	ci.draw_circle(c + Vector2(r * 0.38, -r * 0.05), r * 0.27, UI.INK)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.25), c + Vector2(-r * 0.12, r * 0.45), c + Vector2(r * 0.12, r * 0.45)]), UI.INK)
	for k in 3:
		ci.draw_line(c + Vector2((k - 1) * r * 0.3, r * 0.75), c + Vector2((k - 1) * r * 0.3, r * 1.08), UI.INK, 2.0)
	# a goo drip off the brow
	ci.draw_circle(c + Vector2(r * 0.7, -r * 0.6), r * 0.22, Color("9bff3a"))


static func hero_icon(hid: String, col: Color, sz: int) -> Texture2D:
	if hid == "" or not ResourceLoader.exists("res://scripts/bs_heroes.gd"):
		return null
	var h = load("res://scripts/bs_heroes.gd")
	if h == null or not h.has_method("icon"):
		return null
	return h.icon(hid, col, sz)


static func time_text(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]


## BEST RUNS OF ALL TIME (fewest squad deaths first). Also used by the title's High Scores.
static func draw_runs_table(ci: CanvasItem, vs: Vector2, rows: Array, rank: int, tt: float) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.06, 0.03, 0.12, 1.0))   # solid: no world text bleeds through
	var f := UI.font_title()
	UI.draw_text(ci, f, Vector2(0, 74), "BEST RUNS OF ALL TIME", 64, SLIME, 14, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.draw_text(ci, UI.font(), Vector2(0, 112), "by total squad deaths - fewest first (whole game, Mission 1 to 6)", 24, Color(1, 1, 1, 0.75), 5, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if rows.is_empty():
		UI.draw_text(ci, UI.font(), Vector2(0, vs.y * 0.5), "Nobody has finished all six missions yet. Will you be first?", 36, Color(1, 1, 1, 0.85), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		return
	var x0 := vs.x * 0.5 - 740.0
	var hdr := 146.0
	var cols := {"rank": x0, "skull": x0 + 70, "names": x0 + 190, "icons": x0 + 560, "score": x0 + 760, "time": x0 + 990, "mode": x0 + 1110, "date": x0 + 1250}
	for k in [["DEATHS", "skull"], ["SQUAD", "names"], ["SCORE", "score"], ["TIME", "time"], ["MODE", "mode"], ["DATE", "date"]]:
		UI.draw_text(ci, UI.font(), Vector2(cols[k[1]], hdr), k[0], 18, Color(1, 1, 1, 0.55), 4)
	var mons: Array = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	for i in mini(rows.size(), 20):
		var r: Dictionary = rows[i]
		var y := 182.0 + i * 34.0
		var col := Color.WHITE if i > 0 else Color("ffd23f")
		if i == rank:
			col = Color("ffd23f") if fmod(tt, 0.5) < 0.3 else Color("ff5a5a")
			UI.draw_rr(ci, Rect2(x0 - 12, y - 27, 1500, 34), Color(1, 1, 1, 0.13), 14)
		UI.draw_text(ci, f, Vector2(cols["rank"], y), "%d." % (i + 1), 26, col, 6)
		draw_skull(ci, Vector2(cols["skull"] + 12, y - 10), 10.0)
		UI.draw_text(ci, f, Vector2(cols["skull"] + 30, y), str(int(r.get("deaths", 0))), 28, col, 6)
		UI.draw_text(ci, f, Vector2(cols["names"], y), "·".join(PackedStringArray(r.get("names", []))), 28, col, 6)
		var heroes: Array = r.get("heroes", [])
		var slots: Array = r.get("slots", [])
		for j in heroes.size():
			var sc: Color = SAVE.SLOT_COLORS[(int(slots[j]) if j < slots.size() else j) % 4]
			var ico := hero_icon(str(heroes[j]), sc, 64)
			if ico != null:
				ci.draw_texture_rect(ico, Rect2(Vector2(cols["icons"] + j * 34, y - 28), Vector2(32, 32)), false)
		UI.draw_text(ci, f, Vector2(cols["score"], y), str(int(r.get("score", 0))), 28, col, 6, HORIZONTAL_ALIGNMENT_RIGHT, 180)
		UI.draw_text(ci, UI.font(), Vector2(cols["time"], y), time_text(float(r.get("time", 0.0))), 24, Color(1, 1, 1, 0.8), 5)
		var arc := str(r.get("diff", "easy")) == "arcade"
		UI.draw_text(ci, UI.font(), Vector2(cols["mode"], y), "ARCADE" if arc else "EASY", 22, Color("ff5a5a") if arc else Color("5ed46a"), 5)
		var dt := Time.get_datetime_dict_from_unix_time(int(r.get("date", 0)))
		UI.draw_text(ci, UI.font(), Vector2(cols["date"], y), "%s %d, %d" % [mons[int(dt["month"]) - 1], dt["day"], dt["year"]], 22, Color(1, 1, 1, 0.7), 5)
