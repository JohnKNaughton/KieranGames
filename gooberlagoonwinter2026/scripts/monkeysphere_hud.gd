extends Control
## Monkeysphere Island: what is drawn over the views. Each view gets its
## player's banana count and boost ring in their colour; Wren's also gets the
## boarding prompt and, at first or when idle, the four buttons.

const UI = preload("res://scripts/ui_kit.gd")

var mode


func _draw() -> void:
	if mode == null or not mode.active:
		return
	var n: int = mode.views.size()
	if n > 1:
		draw_rect(Rect2(Vector2.ZERO, size), UI.INK, false, 4.0)
	for i in n:
		_view(mode.views[i], n)


func _view(w, n: int) -> void:
	var r: Rect2 = w.rect
	var k: float = 1.0 if n == 1 else clampf(minf(r.size.x / 900.0, r.size.y / 480.0), 0.68, 1.0)
	if n == 2:
		k = 0.95
	var m := 18.0 * k + (8.0 if n == 1 else 0.0)
	if n > 1:
		# dividers, each edge in its player's colour
		draw_rect(r, UI.INK, false, 6.0)
		draw_rect(r.grow(-2.0), w.col, false, 3.0)
	# --- bananas
	var pop: float = w.r.pulse
	var txt := str(w.r.bananas)
	var fs := int(46 * k)
	var tw := UI.font().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var hgt := 64.0 * k
	var pill := Rect2(r.position + Vector2(m, m), Vector2(hgt * 1.05 + tw + 22.0 * k, hgt))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.17, 0.82)
	sb.border_color = w.col
	sb.set_border_width_all(maxi(2, int(4 * k)))
	sb.set_corner_radius_all(int(hgt * 0.5))
	draw_style_box(sb, pill)
	_banana(pill.position + Vector2(hgt * 0.55, hgt * 0.5), hgt * 0.36 * (1.0 + pop * 0.3))
	var fs2 := int(fs * (1.0 + pop * 0.15))
	UI.draw_text(self, UI.font(), pill.position + Vector2(hgt * 1.02, hgt * 0.5 + fs * 0.35), txt, fs2, w.col.lerp(Color.WHITE, 0.35), 6)
	# --- boost ring
	var cd: float = w.r.ball.boost_cd / w.r.ball.BOOST_CD
	var c := pill.position + Vector2(pill.size.x + hgt * 0.5, hgt * 0.5)
	var rad := hgt * 0.27
	draw_circle(c, rad + 5.0 * k, Color(0.05, 0.06, 0.17, 0.82))
	draw_arc(c, rad, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - cd), 28, w.col if cd <= 0.0 else Color(1, 1, 1, 0.55), 7.0 * k, true)
	if cd <= 0.0:
		var a := rad * 0.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(-a, -a), c + Vector2(a, 0), c + Vector2(-a, a), c + Vector2(-a * 0.3, 0)]), w.col)
	# --- whose view
	if n > 1:
		var who := "P%d  %s" % [w.num, w.name]
		var ws := UI.font().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * k)).x
		UI.draw_text(self, UI.font(), Vector2(r.end.x - m - ws, r.position.y + m + 28 * k), who, int(26 * k), w.col.lerp(Color.WHITE, 0.3), 6)
	elif int(Game.flags.get("ms_best", 0)) > 0:
		UI.draw_text(self, UI.font(), pill.position + Vector2(hgt * 0.3, hgt + 30.0), "Best %d" % maxi(int(Game.flags.get("ms_best", 0)), w.r.bananas), 24, Color(1, 1, 1, 0.9), 6)
	if w.r.kind == "player":
		_wren(r, k)


func _wren(r: Rect2, k: float) -> void:
	var items: Array = []
	if mode.board_ok:
		items = [["interact", "Board Old Rudder"]]
	elif mode.idle_t > 5.0 or (not Game.flag("ms_rolled") and mode.views[0].r.bananas < 12):
		items = mode.hint_items()
	if items.is_empty() or Game.hud.dialog_active:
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


func _banana(c: Vector2, r: float) -> void:
	var outer := PackedVector2Array()
	var cnt := 12
	for i in cnt + 1:
		var a := lerpf(0.15, 2.55, float(i) / cnt)
		outer.append(c + Vector2(cos(a), sin(a)) * r * 1.05 + Vector2(0, -r * 0.3))
	for i in cnt + 1:
		var a := lerpf(2.45, 0.28, float(i) / cnt)
		outer.append(c + Vector2(cos(a) * r * 0.95, sin(a) * r * 0.5) + Vector2(0, -r * 0.32))
	draw_colored_polygon(outer, Color("ffd92e"))
	outer.append(outer[0])
	draw_polyline(outer, UI.INK, maxf(2.0, r * 0.12), true)
	draw_circle(outer[0], r * 0.14, Color("6b4423"))
	draw_circle(outer[cnt], r * 0.14, Color("6b4423"))
