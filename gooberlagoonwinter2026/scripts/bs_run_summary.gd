extends Control
## BIOSLOP run-end "JARS EARNED" screen + the run-start MUTATOR PICKER (META).
## SHELL wiring (one instance can do both; all guarded):
##   var rs = load("res://scripts/bs_run_summary.gd").new(); rs.pads = pads; rs.flow = self; add_child(rs)
##   rs.finished.connect(_on_meta_done)          # finished(kind: String, result)
## JARS EARNED (when a run ends: game over, ending, quit from pause):
##   var res := Meta.end_run(main); rs.show_summary(res)         -> finished("summary", null)
## MUTATOR PICKER (after the lobby, before start_run; only when Meta.picker_needed()):
##   rs.show_picker(devices)   -> finished("picker", cfg Dictionary)  (✕ on START; also saved as the next default)
##                             -> finished("picker", null)            (○ back: return to the lobby)
##   then: Meta.begin_run(main, cfg); main.start_run(party, diff, idx)
## Tests: rs.pads.press(-1, key, 2); rs.mode, rs.phase, rs.cfg, rs.sel_col, rs.sel_row, rs.rows_of(c).

signal finished(kind: String, result: Variant)

const UI := preload("res://scripts/ui_kit.gd")
const Meta := preload("res://scripts/bs_meta.gd")
const Unlocks := preload("res://scripts/bs_unlocks.gd")
const Feats := preload("res://scripts/bs_feats.gd")
const Lab := preload("res://scripts/bs_lab.gd")
const Mutators := preload("res://scripts/bs_mutators.gd")
const PAUSE := preload("res://scripts/bs_pause.gd")
const DESIGN := Vector2(1600, 900)
const SLIME := Color("9bff3a")
const SLIME_DK := Color("16480e")
const GOLD := Color("ffd23f")
const LINE_DT := 0.26

var pads
var flow
var mode := ""              # "summary" | "picker"
var phase := ""             # summary: tally | moments | done
var t := 0.0
var res := {}
var devices: Array = []
var _moments: Array = []    # [{kind, title, sub, col}]
var _mi := 0
var _mt := 0.0
var _shown_lines := 0
var _parts: Array = []
var _bubbles: Array = []
var _own_pads := false
var _xf := Transform2D.IDENTITY
# picker
var cfg := {"mutators": [], "loadouts": [], "slop_plus": false}
var sel_col := 0
var sel_row := 0
var on_start := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for i in 30:
		_bubbles.append({"x": randf_range(0, 1600), "y": randf_range(0, 900), "r": randf_range(3, 10), "s": randf_range(30, 90), "w": randf() * TAU})


func _ensure_pads() -> void:
	if pads == null:
		pads = PAUSE.Pads.new()
		_own_pads = true


## Who may drive this screen: CORE's main.menu_devices() (the captured devices still
## plugged in, else every connected pad + the keyboard), so an unplugged party pad can
## never lock JARS EARNED or the mutator picker (QA5 L-2 / L-3).
func _devs() -> Array:
	var m = get_tree().get_first_node_in_group("bs_main") if is_inside_tree() else null
	if m != null and is_instance_valid(m) and m.has_method("menu_devices"):
		return m.menu_devices(devices)
	return devices


func _ok() -> bool:
	return pads.any_p("ok", _devs()) != -99


# ================================================================== JARS EARNED

func show_summary(p_res: Dictionary, p_devices: Array = []) -> void:
	_ensure_pads()
	res = p_res
	devices = p_devices
	mode = "summary"
	phase = "tally"
	t = 0.0
	_shown_lines = 0
	_mi = 0
	_mt = 0.0
	_moments.clear()
	for m in res.get("milestones", []):
		match str(m):
			"slop_plus":
				_moments.append({"title": "SLOP+ UNLOCKED!", "sub": "A remixed, harder run with ELITE foes and bonus jars. Toggle it at run start!", "col": SLIME})
			"true_finale":
				_moments.append({"title": "THE TRUE FINALE AWAITS...", "sub": "Beat Mission 6 again. This time, the story doesn't stop there.", "col": Color("ff4f7a")})
			"true_clear":
				_moments.append({"title": "THE TRUE SLOP IS STOPPED!", "sub": "You did it. You really, truly did it. Go hug a Slopling.", "col": GOLD})
	for g in res.get("gifts", []):
		var it := Unlocks.get_item(str(g))
		_moments.append({"title": "GIFT: " + str(it.get("name", g)).to_upper(), "sub": str(it.get("blurb", "")), "col": Unlocks.CAT_COL.get(str(it.get("cat", "")), GOLD),
			"say": ("hero_" + str(Unlocks.HERO_IDS[str(g)])) if Unlocks.HERO_IDS.has(str(g)) else ""})
	visible = true
	_sfx("ui_ok")


func _lines() -> Array:
	return res.get("lines", [])


func shown_total() -> int:
	var tot := 0
	var ls := _lines()
	for i in mini(_shown_lines, ls.size()):
		tot += int(ls[i][1])
	return tot


func _tick_summary(delta: float) -> void:
	match phase:
		"tally":
			var want := int(t / LINE_DT)
			if want > _shown_lines and _shown_lines < _lines().size():
				_shown_lines += 1
				_sfx("feat_trumpet" if str(_lines()[_shown_lines - 1][0]).begins_with("FEAT:") else "coin")
			if _ok():
				_shown_lines = _lines().size()
			if _shown_lines >= _lines().size() and t > _lines().size() * LINE_DT + 0.5:
				phase = "moments" if not _moments.is_empty() else "done"
				_mt = 0.0
				_burst(Vector2(1240, 420), 50)
				_sfx("milestone" if not _moments.is_empty() else "oneup")
				if not _moments.is_empty():
					var say0 := str((_moments[0] as Dictionary).get("say", ""))
					_announce(say0 if say0 != "" else "oneup")
		"moments":
			_mt += delta
			if _mt > 0.6 and _ok():
				_mi += 1
				_mt = 0.0
				if _mi >= _moments.size():
					phase = "done"
				else:
					_burst(Vector2(800, 400), 60)
					_sfx("milestone")
					var say1 := str((_moments[_mi] as Dictionary).get("say", ""))
					if say1 != "":
						_announce(say1)
		"done":
			if _ok():
				visible = false
				mode = ""
				finished.emit("summary", null)


# ================================================================== MUTATOR PICKER

## Column 0: SLOP+ (if unlocked) + owned loadouts. Column 1: owned mutators.
func rows_of(c: int) -> Array:
	var out: Array = []
	if c == 0:
		if Meta.slop_plus_unlocked():
			out.append({"kind": "slop_plus", "id": "slop_plus", "name": "SLOP+", "blurb": "Elite foes, tougher slop, +50% jars.", "col": SLIME})
		for uid in Meta.loadouts_owned():
			var it := Unlocks.get_item(str(uid))
			out.append({"kind": "loadout", "id": str(uid), "name": str(it["name"]), "blurb": str(it["blurb"]), "col": Unlocks.CAT_COL["loadout"]})
	else:
		for it in Unlocks.in_cat("mutator"):
			if Meta.is_unlocked(str(it["id"])):
				var mid := str(it["data"]["mut"])
				out.append({"kind": "mutator", "id": mid, "name": str(it["name"]), "blurb": str(it["blurb"]), "col": Mutators.MUTATORS.get(mid, {}).get("col", Color("c77dff"))})
	return out


func show_picker(p_devices: Array = []) -> void:
	_ensure_pads()
	devices = p_devices
	mode = "picker"
	t = 0.0
	cfg = Meta.run_cfg()
	sel_col = 0 if not rows_of(0).is_empty() else 1
	sel_row = 0
	on_start = rows_of(0).is_empty() and rows_of(1).is_empty()
	visible = true
	_sfx("ui_ok")


func is_on(row: Dictionary) -> bool:
	match str(row["kind"]):
		"slop_plus":
			return bool(cfg.get("slop_plus", false))
		"loadout":
			return (cfg["loadouts"] as Array).has(str(row["id"]))
		"mutator":
			return (cfg["mutators"] as Array).has(str(row["id"]))
	return false


func toggle(row: Dictionary) -> void:
	var id := str(row["id"])
	match str(row["kind"]):
		"slop_plus":
			cfg["slop_plus"] = not bool(cfg.get("slop_plus", false))
		"loadout":
			var lo: Array = cfg["loadouts"]
			if lo.has(id):
				lo.erase(id)
			else:
				# weapon loadouts are exclusive (you can only hold one gun), rides too
				var d := Unlocks.data(id)
				for other in lo.duplicate():
					var od := Unlocks.data(str(other))
					if (d.has("weapon") and od.has("weapon")) or (d.has("ride") and od.has("ride")):
						lo.erase(other)
				lo.append(id)
		"mutator":
			var mu: Array = cfg["mutators"]
			if mu.has(id):
				mu.erase(id)
			else:
				mu.append(id)
	_sfx("ui_ok" if is_on(row) else "ui_back")


func jar_mul() -> float:
	var m := 1.0
	if bool(cfg.get("slop_plus", false)):
		m += 0.5
	var mb := 0.0
	for id in cfg["mutators"]:
		mb += Mutators.jar_bonus(str(id))
	return m + minf(mb, 0.4)


func _tick_picker(_delta: float) -> void:
	if pads.any_p("back", _devs()) != -99:
		_sfx("ui_back")
		visible = false
		mode = ""
		finished.emit("picker", null)
		return
	var rows := rows_of(sel_col)
	if pads.any_p("up", _devs()) != -99:
		if on_start:
			on_start = false
			sel_row = maxi(0, rows_of(sel_col).size() - 1)
			if rows_of(sel_col).is_empty():
				sel_col = 1 - sel_col
				sel_row = maxi(0, rows_of(sel_col).size() - 1)
		else:
			sel_row = maxi(0, sel_row - 1)
		_sfx("ui_move")
	elif pads.any_p("down", _devs()) != -99:
		if not on_start:
			if sel_row >= rows.size() - 1:
				on_start = true
			else:
				sel_row += 1
		_sfx("ui_move")
	elif (pads.any_p("left", _devs()) != -99 or pads.any_p("right", _devs()) != -99) and not on_start:
		var oc := 1 - sel_col
		if not rows_of(oc).is_empty():
			sel_col = oc
			sel_row = mini(sel_row, rows_of(oc).size() - 1)
			_sfx("ui_move")
	elif _ok():
		if on_start:
			Meta.set_run_cfg(cfg)
			_sfx("ui_ok")
			_announce("go")
			visible = false
			mode = ""
			finished.emit("picker", cfg.duplicate(true))
		elif sel_row < rows.size():
			toggle(rows[sel_row])
			if is_on(rows[sel_row]):
				_burst(_row_rect(sel_col, sel_row).get_center(), 18)


# ================================================================== shared

func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	if _own_pads:
		pads.poll(minf(delta, 0.1))   # a hitch frame mustn't count as a held-key repeat
	for b in _bubbles:
		b["y"] = float(b["y"]) - float(b["s"]) * delta
		if float(b["y"]) < -20:
			b["y"] = 920.0
	for p in _parts:
		p["v"] = (p["v"] as Vector2) * (1.0 - delta * 1.2) + Vector2(0, 900.0 * delta)
		p["p"] = (p["p"] as Vector2) + (p["v"] as Vector2) * delta
		p["life"] = float(p["life"]) - delta
	_parts = _parts.filter(func(p: Dictionary) -> bool: return float(p["life"]) > 0.0)
	if mode == "summary":
		_tick_summary(delta)
	elif mode == "picker":
		_tick_picker(delta)
	queue_redraw()


func _burst(at: Vector2, n: int) -> void:
	var cols := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), GOLD, SLIME, Color("ff4fb0"), Color("c77dff")]
	for i in n:
		var a := randf() * TAU
		_parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * randf_range(160.0, 560.0) + Vector2(0, -200), "c": cols[i % cols.size()], "life": randf_range(0.8, 1.5), "r": randf_range(4.0, 8.0)})


func _sfx(id: String) -> void:
	if flow != null and is_instance_valid(flow) and flow.has_method("sfx"):
		flow.sfx(id)


func _announce(id: String) -> void:
	if flow != null and is_instance_valid(flow) and flow.has_method("announce"):
		flow.announce(id)


func _rx() -> void:
	draw_set_transform_matrix(_xf)


func _draw() -> void:
	var vs := size
	var s := minf(vs.x / DESIGN.x, vs.y / DESIGN.y)
	var off := (vs - DESIGN * s) * 0.5
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.05, 0.08))
	_xf = Transform2D(0.0, Vector2(s, s), 0.0, off)
	_rx()
	Lab.draw_lab_bg(self, t, _bubbles)
	_rx()
	if mode == "summary":
		_draw_summary()
	elif mode == "picker":
		_draw_picker()
	for p in _parts:
		var r := float(p["r"])
		draw_rect(Rect2(p["p"] - Vector2(r, r * 0.5), Vector2(r * 2.0, r)), Color(p["c"], clampf(float(p["life"]) * 2.0, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_summary() -> void:
	Lab.slime_text(self, Vector2(0, 104), "JARS EARNED!", 84, DESIGN.x, t)
	# tally panel
	var pr := Rect2(60, 150, 860, 660)
	UI.draw_rr(self, pr.grow(4), Color(0, 0, 0, 0.65), 24)
	UI.draw_rr(self, pr, Color(0.07, 0.09, 0.16, 0.95), 22)
	var ls := _lines()
	var y := pr.position.y + 48
	var fs := 26 if ls.size() <= 14 else 21
	var lh := 40.0 if ls.size() <= 14 else 31.0
	for i in mini(_shown_lines, ls.size()):
		var lbl := str(ls[i][0])
		var feat := lbl.begins_with("FEAT:") or lbl.ends_with("!") or lbl.begins_with("GAME") or lbl.begins_with("TRUE")
		var k := clampf((t - i * LINE_DT) / 0.18, 0.0, 1.0) if phase == "tally" else 1.0
		var xo := (1.0 - k) * 60.0
		UI.draw_text(self, UI.font(), Vector2(pr.position.x + 34 + xo, y), lbl, fs, Color(GOLD if feat else Color.WHITE, k), 5)
		UI.draw_text(self, UI.font_title(), Vector2(pr.end.x - 240 + xo, y), "+%d" % int(ls[i][1]), fs + 2, Color(SLIME, k), 6, HORIZONTAL_ALIGNMENT_RIGHT, 200)
		y += lh
	if phase != "tally":
		draw_line(Vector2(pr.position.x + 30, pr.end.y - 74), Vector2(pr.end.x - 30, pr.end.y - 74), Color(1, 1, 1, 0.3), 3)
		UI.draw_text(self, UI.font_title(), Vector2(pr.position.x + 34, pr.end.y - 24), "TOTAL", 40, Color.WHITE, 8)
		UI.draw_text(self, UI.font_title(), Vector2(pr.end.x - 240, pr.end.y - 24), "+%d" % int(res.get("total", 0)), 48, GOLD, 10, HORIZONTAL_ALIGNMENT_RIGHT, 200)
	# the big jar filling up
	var before := int(res.get("jars_before", 0))
	var after := int(res.get("jars_after", before))
	var cur := before + shown_total() if phase == "tally" else after
	var jc := Vector2(1240, 420)
	var fill := clampf(0.15 + 0.85 * float(shown_total()) / maxf(1.0, float(res.get("total", 1))), 0.15, 1.0) if phase == "tally" else 1.0
	Lab.draw_jar(self, jc + Vector2(0, sin(t * 2.0) * 6.0), 300, SLIME, fill, sin(t * 1.3) * 0.04, _xf)
	_rx()
	UI.draw_text(self, UI.font_title(), Vector2(1000, 650), str(cur), 72, GOLD, 12, HORIZONTAL_ALIGNMENT_CENTER, 480)
	UI.draw_text(self, UI.font(), Vector2(1000, 688), "GOO JARS", 24, Color(1, 1, 1, 0.75), 5, HORIZONTAL_ALIGNMENT_CENTER, 480)
	if phase != "tally":
		var aff: Array = res.get("affordable", [])
		var yy := 740.0
		if not aff.is_empty():
			var names: Array = []
			for id in aff.slice(0, 3):
				names.append(str(Unlocks.get_item(str(id)).get("name", id)))
			var more := "" if aff.size() <= 3 else "  +%d more" % (aff.size() - 3)
			UI.draw_text(self, UI.font_title(), Vector2(960, yy), "NOW AFFORDABLE!", 26, Color("ff4fb0").lerp(Color.WHITE, 0.3 + sin(t * 6.0) * 0.3), 6, HORIZONTAL_ALIGNMENT_CENTER, 560)
			UI.draw_text(self, UI.font(), Vector2(960, yy + 30), ", ".join(names) + more, 20, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER, 560)
			UI.draw_text(self, UI.font(), Vector2(960, yy + 58), "Spend them in THE SLOP LAB (title menu)", 18, Color(1, 1, 1, 0.65), 4, HORIZONTAL_ALIGNMENT_CENTER, 560)
		else:
			UI.draw_text(self, UI.font(), Vector2(960, yy + 30), "Spend jars in THE SLOP LAB (title menu)", 20, Color(1, 1, 1, 0.7), 4, HORIZONTAL_ALIGNMENT_CENTER, 560)
	var hint := "✕ skip" if phase == "tally" else "✕ continue"
	UI.draw_text(self, UI.font(), Vector2(0, 880), hint, 22, Color(1, 1, 1, 0.65), 5, HORIZONTAL_ALIGNMENT_CENTER, DESIGN.x)
	if phase == "moments" and _mi < _moments.size():
		_draw_moment(_moments[_mi])


func _draw_moment(m: Dictionary) -> void:
	draw_rect(Rect2(Vector2(-200, -200), DESIGN + Vector2(400, 400)), Color(0.02, 0.02, 0.05, clampf(_mt * 3.0, 0.0, 0.88)))
	var col: Color = m.get("col", GOLD)
	var k := clampf(_mt / 0.3, 0.0, 1.0)
	var sc := 3.0 - 2.0 * k + (sin(k * PI) * 0.25 if k < 1.0 else sin(t * 3.0) * 0.02)
	# sunburst
	draw_set_transform_matrix(_xf * Transform2D(t * 0.3, Vector2(800, 420)))
	for i in 16:
		var a := i * TAU / 16.0
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cos(a - 0.09), sin(a - 0.09)) * 1100.0, Vector2(cos(a + 0.09), sin(a + 0.09)) * 1100.0]), Color(col, 0.10 * k))
	draw_set_transform_matrix(_xf * Transform2D(-0.04, Vector2(sc, sc), 0.0, Vector2(800, 420)))
	var title := str(m["title"])
	var fs := 92 if title.length() <= 16 else 64
	Lab.slime_text(self, Vector2(-800, 20), title, fs, 1600, t, col)
	draw_set_transform_matrix(_xf)
	if k >= 1.0:
		var y := 540.0
		for ln in Lab.wrap_lines(str(m.get("sub", "")), 30, 1100):
			UI.draw_text(self, UI.font(), Vector2(0, y), ln, 30, Color.WHITE, 6, HORIZONTAL_ALIGNMENT_CENTER, DESIGN.x)
			y += 40
		UI.draw_text(self, UI.font(), Vector2(0, 760), "✕", 30, Color(1, 1, 1, 0.5 + sin(t * 5.0) * 0.3), 5, HORIZONTAL_ALIGNMENT_CENTER, DESIGN.x)


func _row_h() -> float:
	return 50.0 if maxi(rows_of(0).size(), rows_of(1).size()) <= 8 else 39.0


func _row_rect(c: int, r: int) -> Rect2:
	var h := _row_h()
	return Rect2(70 + c * 750, 230 + r * h, 710, h - 6)


func _draw_picker() -> void:
	Lab.slime_text(self, Vector2(0, 100), "MIX IT UP!", 80, DESIGN.x, t)
	UI.draw_text(self, UI.font(), Vector2(0, 148), "Party mutators and starting kits for this run. Mix as many as you like!", 24, Color(1, 1, 1, 0.8), 5, HORIZONTAL_ALIGNMENT_CENTER, DESIGN.x)
	for c in 2:
		var rows := rows_of(c)
		UI.draw_text(self, UI.font_title(), Vector2(70 + c * 750, 210), "KIT + SLOP+" if c == 0 else "MUTATORS", 28, GOLD, 6)
		if rows.is_empty():
			UI.draw_text(self, UI.font(), Vector2(70 + c * 750, 262), "(buy some in THE SLOP LAB)", 22, Color(1, 1, 1, 0.45), 4)
		for r in rows.size():
			var row: Dictionary = rows[r]
			var rr := _row_rect(c, r)
			var sel := c == sel_col and r == sel_row and not on_start
			var on := is_on(row)
			var rc: Color = row["col"]
			UI.draw_rr(self, rr, Color(rc.darkened(0.55), 0.95) if on else Color(0.07, 0.07, 0.12, 0.9), 12)
			if sel:
				draw_rect(rr.grow(3), Color(GOLD, 0.7 + sin(t * 8.0) * 0.3), false, 3)
			var bc := rr.position + Vector2(24, rr.size.y * 0.5)
			UI.draw_rr(self, Rect2(bc - Vector2(13, 13), Vector2(26, 26)), Color(0, 0, 0, 0.7), 6)
			if on:
				UI.draw_rr(self, Rect2(bc - Vector2(10, 10), Vector2(20, 20)), rc.lightened(0.2), 5)
				UI.draw_text(self, UI.font_title(), bc + Vector2(-9, 8), "✔", 20, Color(0.05, 0.05, 0.05), 0)
			UI.draw_text(self, UI.font_title(), Vector2(rr.position.x + 50, rr.position.y + rr.size.y * 0.5 + 8), str(row["name"]), 22, Color.WHITE if on else Color(1, 1, 1, 0.75), 5)
			var jb := Mutators.jar_bonus(str(row["id"])) if str(row["kind"]) == "mutator" else (0.5 if str(row["kind"]) == "slop_plus" else 0.0)
			if jb > 0.0:
				UI.draw_text(self, UI.font_title(), Vector2(rr.end.x - 140, rr.position.y + rr.size.y * 0.5 + 8), "+%d%% jars" % int(round(jb * 100.0)), 18, SLIME, 4, HORIZONTAL_ALIGNMENT_RIGHT, 125)
	# START
	var n := maxi(rows_of(0).size(), rows_of(1).size())
	var sy := 230 + n * _row_h() + 20
	# what the highlighted row does
	var cur_rows := rows_of(sel_col)
	if not on_start and sel_row < cur_rows.size():
		UI.draw_text(self, UI.font(), Vector2(0, sy + 30), str(cur_rows[sel_row]["blurb"]), 24, Color("ffcf8a"), 5, HORIZONTAL_ALIGNMENT_CENTER, DESIGN.x)
	sy += 52
	var sr := Rect2(800 - 220, sy, 440, 76)
	var pulse := sin(t * 6.0) * 4.0 if on_start else 0.0
	UI.draw_rr(self, sr.grow(4 + pulse), Color(0, 0, 0, 0.6), 38)
	UI.draw_rr(self, sr, Color(SLIME_DK.lerp(SLIME, 0.35), 1.0) if on_start else Color(SLIME_DK, 0.8), 36)
	UI.draw_text(self, UI.font_title(), Vector2(sr.position.x, sr.position.y + 54), "START RUN!", 44, GOLD if on_start else Color.WHITE, 10, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	var jm := jar_mul()
	UI.draw_text(self, UI.font_title(), Vector2(sr.end.x + 30, sr.position.y + 50), "JAR BONUS x%.2f" % jm, 26, SLIME if jm > 1.001 else Color(1, 1, 1, 0.5), 6)
	UI.draw_text(self, UI.font(), Vector2(0, 880), "▲ ▼ ◀ ▶ choose     ✕ toggle / start     ○ back to the lobby", 22, Color(1, 1, 1, 0.65), 5, HORIZONTAL_ALIGNMENT_CENTER, DESIGN.x)
