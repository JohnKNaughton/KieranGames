extends Control
## Fall Dudes: what is drawn over the views. Each view gets its player's
## summit count in their colour, the stage name as they reach it, whatever
## their dude just said ("TOP DUDE!") and the weapon in their mitts; Wren's
## also gets the boarding prompt and, at first or when idle, the buttons.

const UI = preload("res://scripts/ui_kit.gd")
const Map = preload("res://scripts/falldudes_map.gd")
const WNAME := {"mallet": "Foam Mallet", "noodle": "Pool Noodle", "plunger": "Plunger Popper", "glove": "Boxing Spring"}

var mode


func _draw() -> void:
	if mode == null or not mode.active:
		return
	var n: int = mode.views.size()
	if n > 1:
		draw_rect(Rect2(Vector2.ZERO, size), UI.INK, false, 4.0)
	for i in n:
		_view(mode.views[i], n)


func _view(v, n: int) -> void:
	var w = v.target
	if w == null:
		return
	var r: Rect2 = v.rect
	var k: float = 1.0 if n == 1 else clampf(minf(r.size.x / 900.0, r.size.y / 480.0), 0.6, 1.0)
	var m := 18.0 * k + (8.0 if n == 1 else 0.0)
	if n > 1:
		draw_rect(r, UI.INK, false, 6.0)
		draw_rect(r.grow(-2.0), v.col, false, 3.0)
	# --- summits (a little bell and a count)
	var txt := str(w.summits)
	var fs := int(40 * k)
	var tw := UI.font().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var hgt := 58.0 * k
	var pill := Rect2(r.position + Vector2(m, m), Vector2(hgt * 1.05 + tw + 22.0 * k, hgt))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.17, 0.8)
	sb.border_color = v.col
	sb.set_border_width_all(maxi(2, int(4 * k)))
	sb.set_corner_radius_all(int(hgt * 0.5))
	draw_style_box(sb, pill)
	_bell(pill.position + Vector2(hgt * 0.55, hgt * 0.52), hgt * 0.3, w.cheer > 0.0)
	UI.draw_text(self, UI.font(), pill.position + Vector2(hgt * 1.02, hgt * 0.5 + fs * 0.35), txt, fs, v.col.lerp(Color.WHITE, 0.35), 6)
	var y_next := pill.end.y + 8.0 * k
	# --- the weapon in hand
	if w.d.weapon != null:
		var nm: String = WNAME.get(str(w.d.weapon.kind), "Something silly")
		UI.draw_text(self, UI.font(), Vector2(pill.position.x + 6.0 * k, y_next + 26.0 * k), nm, int(24 * k), Color("fff6e0"), 5)
	# --- whose view
	if n > 1:
		var who := "P%d  %s" % [v.num, v.name]
		var ws := UI.font().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * k)).x
		UI.draw_text(self, UI.font(), Vector2(r.end.x - m - ws, r.position.y + m + 28 * k), who, int(26 * k), v.col.lerp(Color.WHITE, 0.3), 6)
	elif int(Game.flags.get("fd_summits", 0)) > 0:
		UI.draw_text(self, UI.font(), Vector2(r.end.x - m - 260.0, r.position.y + m + 30), "Summits (all dudes): %d" % int(Game.flags.get("fd_summits", 0)), 22, Color(1, 1, 1, 0.85), 5)
	# --- the stage banner
	if v.banner_t > 0.0:
		var a := clampf(v.banner_t / 0.4, 0.0, 1.0) * clampf((2.6 - v.banner_t) / 0.2, 0.0, 1.0)
		var bfs := int(48 * k)
		var col: Color = Color.WHITE
		if v.stage >= 0 and v.stage < 10:
			col = Map.STAGES[v.stage]["col"]
		var bw := UI.font().get_string_size(v.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
		UI.draw_text(self, UI.font(), Vector2(r.position.x + (r.size.x - bw) * 0.5, r.position.y + r.size.y * 0.33), v.banner, bfs, Color(col.lightened(0.3), a), 8)
	# --- what they just said
	if w.msg_t > 0.0 and w.msg != "":
		var mfs := int(40 * k)
		var mw := UI.font().get_string_size(w.msg, HORIZONTAL_ALIGNMENT_LEFT, -1, mfs).x
		var a2 := clampf(w.msg_t / 0.3, 0.0, 1.0)
		UI.draw_text(self, UI.font(), Vector2(r.position.x + (r.size.x - mw) * 0.5, r.position.y + r.size.y * 0.44), w.msg, mfs, Color(1.0, 0.95, 0.6, a2), 8)
	if w.kind == "player":
		_wren(r, k)


func _wren(r: Rect2, k: float) -> void:
	var items: Array = []
	if mode.board_ok:
		items = [["interact", "Board Old Rudder"]]
	elif mode.idle_t > 6.0 or mode.shown_t < 12.0:
		items = mode.hint_items()
	if items.is_empty() or Game.hud == null or Game.hud.dialog_active:
		return
	var gh := 34.0 * k
	var fs := int(26 * k)
	var tot := 0.0
	for it in items:
		tot += UI.glyph_width(it[0], gh) + 8.0 * k + UI.font().get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0 * k
	tot -= 24.0 * k
	if tot + 40.0 * k > r.size.x:
		var f := (r.size.x - 16.0) / (tot + 40.0 * k)
		gh *= f
		fs = int(fs * f)
		tot *= f
		k *= f
	var y := r.end.y - 46.0 * k
	var x := r.position.x + (r.size.x - tot) * 0.5
	UI.draw_backing(self, Rect2(x - 20.0 * k, y - 28.0 * k, tot + 40.0 * k, 56.0 * k))
	for it in items:
		x += UI.draw_glyph(self, it[0], Vector2(x, y), gh) + 8.0 * k
		UI.draw_text(self, UI.font(), Vector2(x, y + fs * 0.35), it[1], fs, Color.WHITE, 5)
		x += UI.font().get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0 * k


func _bell(c: Vector2, s: float, ringing: bool) -> void:
	var sw := sin(Time.get_ticks_msec() * 0.02) * 0.35 if ringing else 0.0
	var pts := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		var a := lerpf(PI * 1.05, PI * -0.05, t)
		pts.append(Vector2(cos(a) * s * 0.75, -s * 0.2 + sin(a) * -s * 0.8))
	pts.append(Vector2(s * 1.05, s * 0.75))
	pts.append(Vector2(-s * 1.05, s * 0.75))
	var xf := Transform2D(sw, c)
	var out := PackedVector2Array()
	for q in pts:
		out.append(xf * q)
	draw_colored_polygon(out, Color("ffd23f"))
	out.append(out[0])
	draw_polyline(out, UI.INK, maxf(2.0, s * 0.14), true)
	draw_circle(xf * Vector2(0, s * 0.85), s * 0.22, Color("c97b3c"))
