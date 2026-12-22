extends RefCounted
## SUPER SLOP BROS — Pass 3 Ultimate Vector Art, Expressive Faces, Tails, Rage Embers,
## Final Smash Cinematics, Assist Summons, Training Hitboxes, & 4 Alt Costumes!

const PLAYER_COLORS := [
	Color("ff4448"), # P1 Red
	Color("3a8eff"), # P2 Blue
	Color("ffd428"), # P3 Gold
	Color("3cd458"), # P4 Green
	Color("ff8426"), # P5 Orange
	Color("44e4e8"), # P6 Cyan
	Color("e856d4"), # P7 Pink
	Color("b668ff"), # P8 Violet
]

const TEAM_COLORS := [
	Color("ff3e46"), # Team 0: Red
	Color("3a8eff"), # Team 1: Blue
	Color("36d45a"), # Team 2: Green
	Color("ffd232"), # Team 3: Gold
]

const TEAM_NAMES := ["RED", "BLUE", "GREEN", "GOLD"]


static func slot_color(slot_idx: int, team_mode: bool = false, team_idx: int = 0) -> Color:
	if team_mode:
		return TEAM_COLORS[posmod(team_idx, TEAM_COLORS.size())]
	return PLAYER_COLORS[posmod(slot_idx, PLAYER_COLORS.size())]


static func alt_palette(base1: Color, base2: Color, alt_idx: int) -> Array:
	match posmod(alt_idx, 4):
		1:
			return [base2.lightened(0.06), base1.lightened(0.08)]
		2:
			return [Color.from_hsv(fmod(base1.h + 0.36, 1.0), clampf(base1.s * 1.05, 0.45, 0.95), clampf(base1.v, 0.65, 1.0)), Color("ffd43b")]
		3:
			return [base1.darkened(0.52).lerp(Color("1c162e"), 0.45), Color("ff4468") if base2.h > 0.25 else Color("4cf2ff")]
		_:
			return [base1, base2]


static func draw_portrait(c: CanvasItem, fighter: Dictionary, center: Vector2, radius: float, alt_idx: int = 0) -> void:
	var pal := alt_palette(fighter.get("col1", Color("5588ff")), fighter.get("col2", Color("ffdd44")), alt_idx)
	var c1: Color = pal[0]
	var c2: Color = pal[1]
	var shape: String = str(fighter.get("shape", "std"))
	var hat: String = str(fighter.get("hat", "none"))
	var weapon: String = str(fighter.get("weapon", "none"))
	var arch: String = str(fighter.get("arch", "plumber"))
	var ink := Color("12151f")

	var s := radius / 26.0
	var head_p := center + Vector2(0.0, 2.0 * s)

	if arch == "swordie" or arch == "mage":
		c.draw_colored_polygon(PackedVector2Array([
			head_p + Vector2(-10.0 * s, 8.0 * s),
			head_p + Vector2(-20.0 * s, 20.0 * s),
			head_p + Vector2(-2.0 * s, 21.0 * s),
		]), c2.darkened(0.18))
	elif arch == "puff" or hat == "halo":
		c.draw_colored_polygon(_ellipse_pts(head_p + Vector2(-14.0 * s, 4.0 * s), 6.8 * s, 4.2 * s, 10), Color(1, 1, 1, 0.88))

	if weapon != "none":
		_draw_weapon(c, weapon, head_p + Vector2(14.5 * s, 2.0 * s), 1.0, -0.55, s * 0.75, c2)

	c.draw_circle(head_p + Vector2(0.0, 12.5 * s), 12.0 * s, ink)
	c.draw_circle(head_p + Vector2(0.0, 12.5 * s), 9.6 * s, c2)

	_draw_head_shape(c, shape, head_p, s, c1, c2, ink)

	if arch == "puff" or arch == "creature":
		c.draw_circle(head_p + Vector2(-4.5 * s, 3.8 * s), 2.8 * s, Color(1.0, 0.45, 0.58, 0.65))
		c.draw_circle(head_p + Vector2(9.2 * s, 3.8 * s), 2.8 * s, Color(1.0, 0.45, 0.58, 0.65))
	if arch == "plumber" and hat == "cap":
		c.draw_colored_polygon(_ellipse_pts(head_p + Vector2(4.0 * s, 5.2 * s), 7.8 * s, 2.8 * s, 10), Color("2c1a12"))
	elif hat != "beak" and hat != "vader":
		# Confident little smirk
		c.draw_arc(head_p + Vector2(3.5 * s, 4.2 * s), 3.6 * s, 0.2, 2.5, 8, ink, 1.6 * s)

	var ex := 4.4 * s
	var ey := -1.5 * s
	for ox in [-ex * 0.45 + 3.0 * s, ex + 3.0 * s]:
		var ep := head_p + Vector2(float(ox), ey)
		c.draw_circle(ep, 3.4 * s, Color.WHITE)
		c.draw_circle(ep + Vector2(1.0 * s, 0.0), 1.7 * s, ink)
		c.draw_circle(ep + Vector2(0.3 * s, -0.9 * s), 0.8 * s, Color.WHITE)

	_draw_hat(c, hat, head_p, 1.0, s, c1, c2, ink)


static func _draw_head_shape(c: CanvasItem, shape: String, p: Vector2, s: float, c1: Color, c2: Color, ink: Color) -> void:
	match shape:
		"blocky", "box":
			var r := Rect2(p - Vector2(12.5 * s, 12.5 * s), Vector2(25.0 * s, 25.0 * s))
			c.draw_rect(r.grow(2.2 * s), ink, true)
			c.draw_rect(r, c1, true)
			if shape == "box":
				c.draw_rect(Rect2(p - Vector2(9.0 * s, 9.0 * s), Vector2(18.0 * s, 6.0 * s)), c2.lightened(0.15), true)
		"round", "float":
			c.draw_circle(p, 15.2 * s, ink)
			c.draw_circle(p, 13.0 * s, c1)
			c.draw_circle(p + Vector2(-4.0 * s, -4.5 * s), 3.8 * s, c1.lightened(0.34))
		"wide":
			c.draw_colored_polygon(_ellipse_pts(p, 18.5 * s, 15.5 * s, 16), ink)
			c.draw_colored_polygon(_ellipse_pts(p, 16.5 * s, 13.5 * s, 16), c1)
			c.draw_circle(p + Vector2(-4.8 * s, -4.5 * s), 3.6 * s, c1.lightened(0.28))
		"tall":
			c.draw_colored_polygon(_ellipse_pts(p, 13.5 * s, 16.0 * s, 16), ink)
			c.draw_colored_polygon(_ellipse_pts(p, 11.4 * s, 13.8 * s, 16), c1)
		"quad":
			c.draw_colored_polygon(_ellipse_pts(p + Vector2(1.0 * s, 1.0 * s), 16.5 * s, 12.5 * s, 16), ink)
			c.draw_colored_polygon(_ellipse_pts(p + Vector2(1.0 * s, 1.0 * s), 14.3 * s, 10.4 * s, 16), c1)
		_:
			c.draw_circle(p, 14.2 * s, ink)
			c.draw_circle(p, 12.0 * s, c1)
			c.draw_circle(p + Vector2(-3.5 * s, -4.0 * s), 3.2 * s, c1.lightened(0.3))


static func _draw_hat(c: CanvasItem, hat: String, head: Vector2, facing: float, s: float, c1: Color, c2: Color, ink: Color) -> void:
	var f := 1.0 if facing >= 0.0 else -1.0
	match hat:
		"cap":
			var top := head + Vector2(0.0, -9.5 * s)
			c.draw_colored_polygon(_ellipse_pts(top, 13.5 * s, 6.2 * s, 12), ink)
			c.draw_colored_polygon(_ellipse_pts(top, 11.5 * s, 4.6 * s, 12), c1.darkened(0.08))
			var brim := PackedVector2Array([
				top + Vector2(-2.0 * f * s, 0.5 * s), top + Vector2(17.5 * f * s, 1.5 * s),
				top + Vector2(15.0 * f * s, 4.8 * s), top + Vector2(-2.0 * f * s, 3.8 * s),
			])
			c.draw_colored_polygon(brim, ink)
			c.draw_line(top + Vector2(0.0, 2.2 * s), top + Vector2(15.0 * f * s, 2.7 * s), c2, 2.5 * s)
			c.draw_circle(top + Vector2(3.5 * f * s, -1.0 * s), 3.0 * s, Color.WHITE)
		"crown":
			var b := head + Vector2(0.0, -11.0 * s)
			var pts := PackedVector2Array([
				b + Vector2(-9.5 * s, 2.0 * s), b + Vector2(-11.0 * s, -9.5 * s), b + Vector2(-4.5 * s, -3.5 * s),
				b + Vector2(0.0, -12.0 * s), b + Vector2(4.5 * s, -3.5 * s), b + Vector2(11.0 * s, -9.5 * s), b + Vector2(9.5 * s, 2.0 * s),
			])
			c.draw_colored_polygon(pts, Color("ffd43b"))
			c.draw_polyline(pts, ink, 2.0 * s)
			c.draw_circle(b + Vector2(0.0, -3.0 * s), 2.3 * s, Color("e83858"))
		"spiky":
			var b := head + Vector2(0.0, -9.0 * s)
			for ang in [-2.35, -1.9, -1.45, -1.0]:
				var a: float = float(ang) if f > 0.0 else (-PI - float(ang))
				var dir := Vector2(cos(a), sin(a))
				var perp := Vector2(-dir.y, dir.x)
				c.draw_colored_polygon(PackedVector2Array([b + perp * 4.5 * s, b + dir * 16.8 * s, b - perp * 4.5 * s]), ink)
				c.draw_colored_polygon(PackedVector2Array([b + perp * 3.0 * s, b + dir * 14.0 * s, b - perp * 3.0 * s]), c2 if c1.v < 0.25 else c1)
		"visor":
			var v := head + Vector2(4.5 * f * s, -2.0 * s)
			var r := Rect2(v - Vector2(8.5 * s, 4.0 * s), Vector2(17.0 * s, 8.0 * s))
			c.draw_rect(r.grow(1.8 * s), ink, true)
			c.draw_rect(r, Color("4cf2ff"), true)
			c.draw_line(r.position + Vector2(2.0 * s, 2.2 * s), r.position + Vector2(11.0 * s, 2.2 * s), Color.WHITE, 1.8 * s)
		"ears_fox", "ears_cat":
			var tall_k := 1.25 if hat == "ears_fox" else 0.92
			for sx in [-1.0, 1.0]:
				var b := head + Vector2(float(sx) * 7.5 * s, -9.0 * s)
				var tip := b + Vector2(float(sx) * 5.0 * s, -12.5 * tall_k * s)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-4.8 * s, 3.0 * s), tip, b + Vector2(4.8 * s, 3.0 * s)]), ink)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-3.0 * s, 2.0 * s), tip + Vector2(0.0, 3.2 * s), b + Vector2(3.0 * s, 2.0 * s)]), c1)
				c.draw_circle(b + Vector2(float(sx) * 1.4 * s, -2.5 * s), 2.1 * s, c2)
		"ears_dog":
			for sx in [-1.0, 1.0]:
				var p := head + Vector2(float(sx) * 12.0 * s, 2.5 * s)
				c.draw_colored_polygon(_ellipse_pts(p, 5.2 * s, 9.5 * s, 10), ink)
				c.draw_colored_polygon(_ellipse_pts(p, 3.5 * s, 7.6 * s, 10), c2)
		"ears_long":
			for sx in [-1.0, 1.0]:
				var b := head + Vector2(float(sx) * 6.0 * s, -10.0 * s)
				var tip := b + Vector2(float(sx) * 8.5 * s, -17.0 * s)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-3.8 * s, 2.0 * s), tip, b + Vector2(3.8 * s, 2.0 * s)]), ink)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-2.2 * s, 1.0 * s), tip.lerp(b, 0.28), b + Vector2(2.2 * s, 1.0 * s)]), c1)
		"hood":
			var pts := PackedVector2Array([
				head + Vector2(-13.0 * f * s, -5.0 * s), head + Vector2(-21.0 * f * s, -11.0 * s),
				head + Vector2(-3.0 * f * s, -14.5 * s), head + Vector2(10.5 * f * s, -8.5 * s),
			])
			c.draw_colored_polygon(pts, c1.darkened(0.1))
			c.draw_polyline(pts, ink, 2.0 * s)
		"bandana":
			var r := Rect2(head + Vector2(-12.5 * s, -9.5 * s), Vector2(25.0 * s, 5.0 * s))
			c.draw_rect(r.grow(1.4 * s), ink, true)
			c.draw_rect(r, c2, true)
			c.draw_colored_polygon(PackedVector2Array([
				head + Vector2(-12.0 * f * s, -7.0 * s), head + Vector2(-22.5 * f * s, -3.5 * s), head + Vector2(-20.5 * f * s, -9.5 * s),
			]), c2)
		"horns":
			for sx in [-1.0, 1.0]:
				var b := head + Vector2(float(sx) * 8.5 * s, -8.5 * s)
				var tip := b + Vector2(float(sx) * 9.5 * s, -11.0 * s)
				var h := PackedVector2Array([b + Vector2(-3.5 * s, 3.0 * s), tip, b + Vector2(3.5 * s, 1.0 * s)])
				c.draw_colored_polygon(h, Color("f6ebd0"))
				c.draw_polyline(h, ink, 1.8 * s)
		"wizard":
			var b := head + Vector2(0.0, -10.0 * s)
			c.draw_colored_polygon(_ellipse_pts(b, 17.0 * s, 4.5 * s, 12), ink)
			c.draw_colored_polygon(_ellipse_pts(b, 15.0 * s, 3.2 * s, 12), c2)
			var cone := PackedVector2Array([b + Vector2(-10.0 * s, 0.0), b + Vector2(-3.0 * f * s, -20.0 * s), b + Vector2(10.0 * s, 0.0)])
			c.draw_colored_polygon(cone, c2)
			c.draw_polyline(cone, ink, 2.0 * s)
			c.draw_circle(b + Vector2(0.0, -7.0 * s), 2.4 * s, Color("ffe866"))
		"beak":
			var bk := PackedVector2Array([
				head + Vector2(8.0 * f * s, -2.0 * s), head + Vector2(20.5 * f * s, 1.5 * s), head + Vector2(8.0 * f * s, 5.2 * s),
			])
			c.draw_colored_polygon(bk, Color("ffb822"))
			c.draw_polyline(bk, ink, 1.8 * s)
		"tophat":
			var b := head + Vector2(0.0, -10.5 * s)
			c.draw_rect(Rect2(b + Vector2(-14.5 * s, -2.5 * s), Vector2(29.0 * s, 4.5 * s)), ink, true)
			c.draw_rect(Rect2(b + Vector2(-9.5 * s, -17.5 * s), Vector2(19.0 * s, 16.0 * s)), ink, true)
			c.draw_rect(Rect2(b + Vector2(-7.8 * s, -15.5 * s), Vector2(15.6 * s, 12.5 * s)), Color("262a38"), true)
			c.draw_rect(Rect2(b + Vector2(-7.8 * s, -5.8 * s), Vector2(15.6 * s, 3.0 * s)), c2, true)
		"halo":
			c.draw_polyline(_ellipse_pts(head + Vector2(0.0, -17.5 * s), 11.5 * s, 3.8 * s, 14, true), Color("ffe45c"), 3.2 * s)
		"antenna":
			var b := head + Vector2(0.0, -12.0 * s)
			c.draw_line(b, b + Vector2(0.0, -11.0 * s), ink, 2.5 * s)
			c.draw_circle(b + Vector2(0.0, -12.0 * s), 4.5 * s, ink)
			c.draw_circle(b + Vector2(0.0, -12.0 * s), 3.0 * s, c2)
		"leaf":
			var b := head + Vector2(0.0, -12.0 * s)
			c.draw_line(b, b + Vector2(2.0 * f * s, -8.5 * s), Color("3c8832"), 2.4 * s)
			c.draw_colored_polygon(_ellipse_pts(b + Vector2(6.5 * f * s, -10.5 * s), 6.5 * s, 3.5 * s, 10), Color("58d84c"))
		"vader":
			var b := head + Vector2(0.0, -2.0 * s)
			var pts := PackedVector2Array([
				b + Vector2(-16.0 * s, 7.0 * s), b + Vector2(-12.5 * s, -12.0 * s),
				b + Vector2(0.0, -15.5 * s), b + Vector2(12.5 * s, -12.0 * s), b + Vector2(16.0 * s, 7.0 * s),
			])
			c.draw_colored_polygon(pts, Color("171922"))
			c.draw_polyline(pts, Color("485068"), 2.0 * s)
			c.draw_line(b + Vector2(-5.5 * s, 3.5 * s), b + Vector2(5.5 * s, 3.5 * s), Color("68748a"), 2.4 * s)
		"helmet":
			var b := head + Vector2(0.0, -4.0 * s)
			var pts := _ellipse_pts(b + Vector2(0.0, -5.0 * s), 14.5 * s, 9.5 * s, 12)
			c.draw_colored_polygon(pts, c1.darkened(0.15))
			c.draw_polyline(pts, ink, 2.0 * s)
			c.draw_rect(Rect2(b + Vector2(-3.0 * s, -14.0 * s), Vector2(6.0 * s, 8.0 * s)), c2, true)
		"afro":
			var b := head + Vector2(0.0, -9.0 * s)
			for off in [Vector2(-10.0, -1.0), Vector2(10.0, -1.0), Vector2(-6.0, -8.0), Vector2(6.0, -8.0), Vector2(0.0, -10.5)]:
				c.draw_circle(b + (off as Vector2) * s, 8.8 * s, ink)
			for off2 in [Vector2(-10.0, -1.0), Vector2(10.0, -1.0), Vector2(-6.0, -8.0), Vector2(6.0, -8.0), Vector2(0.0, -10.5)]:
				c.draw_circle(b + (off2 as Vector2) * s, 7.0 * s, c2)


static func _draw_weapon(c: CanvasItem, weapon: String, hand: Vector2, facing: float, angle: float, s: float, accent: Color) -> void:
	var f := 1.0 if facing >= 0.0 else -1.0
	var dir := Vector2(cos(angle) * f, sin(angle))
	var perp := Vector2(-dir.y, dir.x)
	var ink := Color("12151f")
	match weapon:
		"sword":
			var tip := hand + dir * 34.0 * s
			c.draw_line(hand - perp * 7.0 * s, hand + perp * 7.0 * s, Color("ffd23f"), 4.4 * s)
			c.draw_line(hand, tip, ink, 8.0 * s)
			c.draw_line(hand + dir * 2.0 * s, tip - dir * 1.5 * s, Color("e8f2ff"), 4.6 * s)
		"saber":
			var tip := hand + dir * 38.0 * s
			c.draw_line(hand - dir * 6.0 * s, hand + dir * 4.0 * s, Color("444b5a"), 5.4 * s)
			c.draw_line(hand + dir * 3.0 * s, tip, accent.lightened(0.15) * Color(1, 1, 1, 0.58), 12.0 * s)
			c.draw_line(hand + dir * 3.0 * s, tip, Color.WHITE, 4.4 * s)
		"hammer":
			var tip := hand + dir * 25.0 * s
			c.draw_line(hand, tip, Color("8a552c"), 4.4 * s)
			var h0 := tip - perp * 10.5 * s
			var h1 := tip + perp * 10.5 * s
			c.draw_line(h0, h1, ink, 14.0 * s)
			c.draw_line(h0, h1, accent, 9.8 * s)
		"wand":
			var tip := hand + dir * 27.0 * s
			c.draw_line(hand, tip, Color("8a52c8"), 3.8 * s)
			c.draw_circle(tip, 6.5 * s, Color("ffe866"))
			c.draw_circle(tip, 3.4 * s, Color.WHITE)
		"blaster":
			var tip := hand + dir * 19.0 * s
			c.draw_line(hand, tip, ink, 9.8 * s)
			c.draw_line(hand + dir * 1.5 * s, tip - dir * 1.0 * s, Color("66748c"), 6.2 * s)
			c.draw_circle(tip, 3.8 * s, accent)
		"wrench":
			var tip := hand + dir * 25.0 * s
			c.draw_line(hand, tip, ink, 6.6 * s)
			c.draw_line(hand, tip, Color("cfd8e6"), 3.8 * s)
			c.draw_circle(tip, 6.6 * s, Color("cfd8e6"))
			c.draw_circle(tip + dir * 3.0 * s, 3.2 * s, ink)
		"shield":
			var sc := hand + dir * 8.0 * s
			c.draw_circle(sc, 13.5 * s, ink)
			c.draw_circle(sc, 10.8 * s, accent)
			c.draw_circle(sc, 5.4 * s, Color("ffe055"))
		"pan":
			var tip := hand + dir * 18.0 * s
			c.draw_line(hand, tip, Color("2e323c"), 4.0 * s)
			c.draw_circle(tip + dir * 5.0 * s, 9.8 * s, ink)
			c.draw_circle(tip + dir * 5.0 * s, 7.4 * s, Color("484f60"))
		"guitar":
			var tip := hand + dir * 29.0 * s
			c.draw_line(hand, tip, Color("6a4424"), 4.2 * s)
			c.draw_circle(hand + dir * 8.0 * s, 10.8 * s, ink)
			c.draw_circle(hand + dir * 8.0 * s, 8.6 * s, accent)
			c.draw_circle(hand + dir * 8.0 * s, 3.2 * s, Color("241a12"))
		"club":
			var tip := hand + dir * 27.0 * s
			c.draw_line(hand, tip, ink, 9.4 * s)
			c.draw_line(hand, tip, Color("b47c3c"), 6.2 * s)
		"homerun":
			var tip := hand + dir * 38.0 * s
			c.draw_line(hand, tip, ink, 11.0 * s)
			c.draw_line(hand, tip, Color("ffe066"), 7.2 * s)
			c.draw_circle(tip, 5.8 * s, Color.WHITE)
		"beam_sword":
			var tip := hand + dir * (44.0 * s)
			c.draw_line(hand, hand + dir * (10.0 * s), Color("3c4660"), 6.5 * s)
			c.draw_line(hand + dir * (9.0 * s), tip, Color(0.35, 0.94, 1.0, 0.42), 14.0 * s)
			c.draw_line(hand + dir * (9.0 * s), tip, Color("7ceeff"), 7.5 * s)
			c.draw_line(hand + dir * (9.0 * s), tip, Color.WHITE, 3.2 * s)
		"gold_hammer":
			var tip := hand + dir * (34.0 * s)
			c.draw_line(hand, tip, ink, 7.0 * s)
			c.draw_line(hand, tip, Color("d89a38"), 4.2 * s)
			var h_perp := Vector2(-dir.y, dir.x)
			c.draw_line(tip - h_perp * (13.0 * s), tip + h_perp * (13.0 * s), ink, 17.5 * s)
			c.draw_line(tip - h_perp * (11.0 * s), tip + h_perp * (11.0 * s), Color("ffd43b"), 13.0 * s)
			c.draw_line(tip - h_perp * (4.0 * s), tip + h_perp * (4.0 * s), Color("ff4448"), 13.0 * s)


static func draw_fighter(c: CanvasItem, f: RefCounted, team_mode: bool, show_boxes: bool = false) -> void:
	if f.state == "ko":
		return
	var data: Dictionary = f.data
	var pal := alt_palette(data.get("col1", Color("5588ff")), data.get("col2", Color("ffdd44")), int(f.alt_idx))
	var c1: Color = pal[0]
	var c2: Color = pal[1]
	var shape: String = str(data.get("shape", "std"))
	var hat: String = str(data.get("hat", "none"))
	var weapon: String = str(data.get("weapon", "none"))
	var arch: String = str(data.get("arch", "plumber"))
	if str(f.held_item) == "bat":
		weapon = "homerun"
	elif str(f.held_item) == "beam_sword":
		weapon = "beam_sword"
	if float(f.hammer_t) > 0.0:
		weapon = "gold_hammer"
	var ink := Color("10131c")
	var pcol := slot_color(f.slot, team_mode, f.team)
	var anim_t: float = float(f.anim_t)
	var s: float = float(f.scale_vis)

	# Hitstop SDI Shudder!
	var shudder := Vector2(sin(anim_t * 140.0) * 4.5, cos(anim_t * 120.0) * 3.0) if float(f.hitstop_t) > 0.0 else Vector2.ZERO
	var pos: Vector2 = (f.pos as Vector2) + shudder
	var facing: float = float(f.facing)

	# Rainbow Final Smash Aura!!
	if bool(f.final_ready):
		var rc := Color.from_hsv(fmod(anim_t * 1.8, 1.0), 0.9, 1.0)
		c.draw_circle(pos, 38.0 * s, Color(rc.r, rc.g, rc.b, 0.24))
		c.draw_arc(pos, 34.0 * s + sin(anim_t * 14.0) * 3.0, 0.0, TAU, 20, rc, 3.6)

	# Rage Embers above 100% damage!!
	if float(f.percent) >= 100.0:
		for ri in 3:
			var ph := fmod(anim_t * 2.2 + float(ri) * 0.33, 1.0)
			var ep := pos + Vector2(sin(anim_t * 5.0 + float(ri) * 2.1) * 16.0 * s, 10.0 * s - ph * 46.0 * s)
			c.draw_circle(ep, (4.2 - ph * 3.0) * s, Color(1.0, 0.35, 0.14, (1.0 - ph) * 0.72))

	# Starman rainbow glow!
	if float(f.star_t) > 0.0:
		c1 = Color.from_hsv(fmod(anim_t * 3.8, 1.0), 0.85, 1.0)
		c2 = Color.from_hsv(fmod(anim_t * 3.8 + 0.45, 1.0), 0.9, 1.0)
		c.draw_circle(pos, 34.0 * s, Color(c1.r, c1.g, c1.b, 0.28))

	# Golden Super-Armor aura
	if bool(f.armored):
		c.draw_circle(pos, 32.0 * s, Color(1.0, 0.85, 0.25, 0.28))
		c.draw_arc(pos, 31.0 * s, 0.0, TAU, 16, Color("ffe866"), 3.2)

	# Crisp Melee Ledge-Invulnerability Halo (instantly shows active vs decayed ledge invuln!)
	if f.state == "ledge" and float(f.invuln) > 0.0:
		c.draw_circle(pos, 29.0 * s, Color(1.0, 0.96, 0.72, 0.22))
		c.draw_arc(pos, 28.0 * s, 0.0, TAU, 18, Color("fff088"), 3.0)

	if float(f.invuln) > 0.0 and int(floorf(float(f.invuln) * 24.0)) % 2 == 0:
		c1 = c1.lightened(0.45)
		c2 = c2.lightened(0.45)
	if float(f.hit_flash) > 0.0:
		c1 = Color.WHITE
		c2 = Color("fff2a0")
	if float(f.charge_t) > 0.0 and int(floorf(anim_t * 24.0)) % 2 == 0:
		c1 = c1.lerp(Color("ffe866"), 0.58)
		c.draw_arc(pos, 30.0 * s, 0.0, TAU, 16, Color("ffe866"), 2.5)

	# Speedster / Side-B / Up-B / High-Velocity Knockback Motion Trails!
	var spd_now: float = (f.vel as Vector2).length()
	if (f.state == "attack" and (str(f.move_name) == "side_b" or str(f.move_name) == "up_b")) \
			or (arch == "speedster" and f.state == "run" and absf((f.vel as Vector2).x) > 420.0) \
			or (f.state == "hitstun" and spd_now > 420.0) \
			or f.state == "dodge":
		var tr_col := Color("ff6e24") if (str(f.move_name) == "up_b" and arch == "spacie") else (Color("ffe088") if f.state == "hitstun" else c1)
		for gi in [1, 2, 3]:
			var gp := pos - (f.vel as Vector2) * (0.018 * float(gi))
			c.draw_circle(gp, (16.0 - float(gi) * 2.5) * s, Color(tr_col.r, tr_col.g, tr_col.b, 0.28 / float(gi)))

	var sx := 1.0
	var sy := 1.0
	var tilt := 0.0
	if f.state == "crouch":
		sx = 1.20
		sy = 0.70
	elif f.state == "run":
		tilt = 0.16 * facing
		sy = 1.0 + sin(anim_t * 24.0) * 0.07
	elif f.state == "hitstun":
		tilt = anim_t * 15.0 * (-facing)
	elif f.state == "dodge":
		sx = 0.84
		sy = 0.84
	elif f.state == "attack" and str(f.move_name) != "":
		tilt = 0.20 * facing
		sx = 1.10
		sy = 0.92
	elif not bool(f.on_ground):
		var vy: float = (f.vel as Vector2).y
		if vy < -80.0:
			sx = 0.90
			sy = 1.14
		elif vy > 180.0:
			sx = 0.92
			sy = 1.10

	if float(f.respawn_t) > 0.0:
		# Glowing Golden Angel Halo Respawn Platform!
		var rp := pos + Vector2(0.0, 26.0 * s)
		c.draw_colored_polygon(PackedVector2Array([
			rp + Vector2(-24.0, 10.0), rp + Vector2(24.0, 10.0), rp + Vector2(10.0, 52.0), rp + Vector2(-10.0, 52.0),
		]), Color(1.0, 0.92, 0.55, 0.16))
		c.draw_colored_polygon(PackedVector2Array([
			rp + Vector2(-34.0, 0.0), rp + Vector2(34.0, 0.0), rp + Vector2(22.0, 11.0), rp + Vector2(-22.0, 11.0),
		]), Color("f4f6ff"))
		c.draw_line(rp + Vector2(-34.0, 0.0), rp + Vector2(34.0, 0.0), Color("ffe466"), 4.0)
		c.draw_line(rp + Vector2(-30.0, 4.0), rp + Vector2(30.0, 4.0), pcol, 2.4)

	# Joyful Taunt Sparkle & Tagline Comic Speech Bubble!
	if float(f.taunt_t) > 0.0:
		for ti in 4:
			var ta := anim_t * 7.0 + float(ti) * PI * 0.5
			var tp_s := pos + Vector2(cos(ta) * 34.0 * s, sin(ta) * 24.0 * s - 8.0 * s)
			c.draw_circle(tp_s, 4.2, Color("ffe866"))
		var t_font := ThemeDB.fallback_font
		var tline: String = str(data.get("tagline", ""))
		if t_font != null and tline != "":
			var tw_b := clampf(t_font.get_string_size(tline, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20.0, 100.0, 260.0)
			var br_t := Rect2(pos.x - tw_b * 0.5, pos.y - 92.0 * s, tw_b, 24.0)
			c.draw_rect(br_t.grow(2.0), ink, true)
			c.draw_rect(br_t, Color("fffcf0"), true)
			c.draw_rect(br_t, pcol, false, 2.0)
			c.draw_string(t_font, Vector2(br_t.position.x + 6.0, br_t.position.y + 16.0), tline, HORIZONTAL_ALIGNMENT_CENTER, br_t.size.x - 12.0, 12, Color("141828"))

	if bool(f.on_ground):
		c.draw_colored_polygon(_ellipse_pts(pos + Vector2(0.0, 22.0 * s), 20.0 * s, 5.4 * s, 12), Color(0, 0, 0, 0.3))

	var body_off := Vector2(0.0, 4.0 * s * (1.0 - sy))
	var center := pos + body_off
	if f.state == "dodge":
		c1.a = 0.42
		c2.a = 0.42
		ink.a = 0.42

	# Animated tails, capes, wings, & shells behind body!
	if hat in ["ears_fox", "ears_cat", "ears_dog"] or shape == "quad" or arch == "creature":
		var wag := sin(anim_t * 12.0) * 6.0 * s
		var t_base := center + Vector2(-12.0 * facing * s, 10.0 * s)
		var t_tip := t_base + Vector2(-14.0 * facing * s, -6.0 * s + wag)
		c.draw_line(t_base, t_tip, ink, 7.5 * s)
		c.draw_line(t_base, t_tip, c1, 4.5 * s)
		c.draw_circle(t_tip, 4.0 * s, c2)
	if arch == "swordie" or arch == "mage":
		var flutter := sin(anim_t * 11.0) * 5.0 * s
		var cape := PackedVector2Array([
			center + Vector2(-4.0 * facing * s, -6.0 * s),
			center + Vector2(-24.0 * facing * s, 14.0 * s + flutter),
			center + Vector2(-8.0 * facing * s, 18.0 * s - flutter * 0.4),
		])
		c.draw_colored_polygon(cape, c2.darkened(0.15))
		c.draw_polyline(cape, ink, 1.8 * s)
	elif arch == "puff" or hat == "halo":
		var flap := sin(anim_t * 16.0) * 6.0 * s
		c.draw_colored_polygon(_ellipse_pts(center + Vector2(-14.0 * facing * s, -2.0 * s + flap), 8.2 * s, 4.6 * s, 10), Color(1, 1, 1, 0.88))
	elif arch == "heavy":
		c.draw_colored_polygon(_ellipse_pts(center + Vector2(-8.0 * facing * s, 2.0 * s), 11.0 * s, 14.0 * s, 10), c2.darkened(0.2))

	# Legs
	var stride := sin(anim_t * 22.0) * 9.5 * s if f.state == "run" else 0.0
	var foot_y := 19.0 * s * sy
	var l_foot := center + Vector2((-7.5 * s + stride), foot_y)
	var r_foot := center + Vector2((7.5 * s - stride), foot_y)
	if shape != "float":
		c.draw_circle(l_foot, 6.4 * s, ink)
		c.draw_circle(l_foot, 4.5 * s, c2)
		c.draw_circle(r_foot, 6.4 * s, ink)
		c.draw_circle(r_foot, 4.5 * s, c2)

	# Torso
	var torso_w := (14.0 if shape != "wide" else 18.0) * s * sx
	var torso_h := (12.5 if shape != "tall" else 16.0) * s * sy
	var torso_p := center + Vector2(0.0, 5.5 * s * sy)
	if shape == "round" or shape == "float":
		c.draw_colored_polygon(_ellipse_pts(center + Vector2(0.0, 2.0 * s), 17.5 * s * sx, 16.5 * s * sy, 16), ink)
		c.draw_colored_polygon(_ellipse_pts(center + Vector2(0.0, 2.0 * s), 15.2 * s * sx, 14.2 * s * sy, 16), c1)
	elif shape == "blocky" or shape == "box":
		var tr := Rect2(center - Vector2(15.0 * s * sx, 13.0 * s * sy), Vector2(30.0 * s * sx, 28.0 * s * sy))
		c.draw_rect(tr.grow(2.2 * s), ink, true)
		c.draw_rect(tr, c1, true)
		c.draw_rect(Rect2(tr.position + Vector2(3.0 * s, tr.size.y * 0.52), Vector2(tr.size.x - 6.0 * s, tr.size.y * 0.4)), c2, true)
	else:
		c.draw_colored_polygon(_ellipse_pts(torso_p, torso_w + 2.2 * s, torso_h + 2.2 * s, 14), ink)
		c.draw_colored_polygon(_ellipse_pts(torso_p, torso_w, torso_h, 14), c2)

	var head_p := center + Vector2(sin(tilt) * 14.0 * s, (-11.0 if shape != "tall" else -15.5) * s * sy)
	if shape != "round" and shape != "float" and shape != "blocky" and shape != "box":
		_draw_head_shape(c, shape, head_p, s * 0.92, c1, c2, ink)
	else:
		head_p = center + Vector2(0.0, -3.5 * s * sy)

	if arch == "puff" or arch == "creature":
		c.draw_circle(head_p + Vector2((4.2 * facing - 4.0) * s, 3.2 * s), 2.6 * s, Color(1.0, 0.45, 0.58, 0.6))
		c.draw_circle(head_p + Vector2((4.2 * facing + 6.0) * s, 3.2 * s), 2.6 * s, Color(1.0, 0.45, 0.58, 0.6))
	elif arch == "plumber" and hat == "cap":
		c.draw_colored_polygon(_ellipse_pts(head_p + Vector2(5.0 * facing * s, 4.6 * s), 7.2 * s, 2.5 * s, 10), Color("2c1a12"))

	# Expressive Eyes + Mouths!
	var eye_base := head_p + Vector2(4.2 * facing * s, -1.5 * s)
	var is_sleeping: bool = (str(f.state) == "attack" and str(f.move_name) == "down_b_rest" and float(f.move_t) > 0.14)
	if is_sleeping:
		for ex in [-3.5 * s, 4.2 * s]:
			var ep := eye_base + Vector2(float(ex), 0.5 * s)
			c.draw_line(ep + Vector2(-2.6, 0.0) * s, ep + Vector2(2.6, 0.0) * s, ink, 2.2 * s)
		var font_z := ThemeDB.fallback_font
		if font_z != null:
			c.draw_string(font_z, head_p + Vector2(12.0 * facing * s, -18.0 * s - fmod(anim_t * 16.0, 12.0)), "Zzz", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 13, Color("ff9ae8"))
	elif f.state == "hitstun" or f.state == "dizzy":
		for ex in [-4.5 * s, 4.5 * s]:
			var ep := eye_base + Vector2(float(ex), 0.0)
			c.draw_line(ep + Vector2(-2.8, -2.8) * s, ep + Vector2(2.8, 2.8) * s, ink, 2.3 * s)
			c.draw_line(ep + Vector2(-2.8, 2.8) * s, ep + Vector2(2.8, -2.8) * s, ink, 2.3 * s)
		if hat != "beak" and hat != "vader":
			c.draw_circle(head_p + Vector2(4.2 * facing * s, 5.2 * s), 3.0 * s, ink)
	else:
		for ex in [-3.2 * s, 4.4 * s]:
			var ep := eye_base + Vector2(float(ex), 0.0)
			c.draw_circle(ep, 3.3 * s, Color.WHITE)
			c.draw_circle(ep + Vector2(1.0 * facing * s, 0.0), 1.65 * s, ink)
			c.draw_circle(ep + Vector2(0.3 * facing * s, -0.8 * s), 0.75 * s, Color.WHITE)
		if f.state == "attack" or float(f.charge_t) > 0.0:
			c.draw_line(eye_base + Vector2(-6.2 * s, -4.6 * s), eye_base + Vector2(7.2 * s, -2.4 * s), ink, 2.3 * s)
			if hat != "beak" and hat != "vader" and not (arch == "plumber" and hat == "cap"):
				c.draw_colored_polygon(_ellipse_pts(head_p + Vector2(4.5 * facing * s, 4.8 * s), 3.6 * s, 2.4 * s, 8), Color("8a1e2e"))

	_draw_hat(c, hat, head_p, facing, s * 0.92, c1, c2, ink)

	# Attacking fist / weapon arm + Stored Zoner Charge Glow!
	var arm_ang := -0.35
	var hand_off := Vector2(14.0 * facing * s, 4.0 * s)
	if f.state == "attack":
		var prog := clampf(float(f.move_t) / maxf(0.08, float(f.move_dur)), 0.0, 1.0)
		var swing := sin(prog * PI)
		match str(f.move_dir):
			"up":
				hand_off = Vector2(5.0 * facing * s, (-20.0 - 15.0 * swing) * s)
				arm_ang = -1.45
			"down":
				hand_off = Vector2(8.0 * facing * s, (16.0 + 15.0 * swing) * s)
				arm_ang = 1.25
			"back":
				hand_off = Vector2((-14.0 - 19.0 * swing) * facing * s, 2.0 * s)
				arm_ang = PI - 0.15
			_:
				hand_off = Vector2((14.0 + 21.0 * swing) * facing * s, 2.0 * s)
				arm_ang = -0.15 + (prog - 0.5) * 1.55
	elif f.state == "grab":
		hand_off = Vector2(24.0 * facing * s, 2.0 * s)
	if float(f.hammer_t) > 0.0:
		var hsw := sin(anim_t * 28.0)
		arm_ang = -1.35 + hsw * 1.45
		hand_off = Vector2((14.0 + cos(anim_t * 28.0) * 10.0) * facing * s, (-6.0 + hsw * 14.0) * s)

	var hand_p := center + hand_off
	if weapon != "none":
		_draw_weapon(c, weapon, hand_p, facing, arm_ang, s, c2)
	c.draw_circle(hand_p, 5.5 * s, ink)
	c.draw_circle(hand_p, 3.8 * s, Color("ffe5c4") if c1.v < 0.4 else c1.lightened(0.22))
	if float(f.stored_charge) > 0.15:
		var cr := lerpf(5.0, 14.0, clampf(float(f.stored_charge), 0.0, 1.0)) * s
		c.draw_circle(hand_p, cr * 1.35, Color(0.35, 0.92, 1.0, 0.35))
		c.draw_circle(hand_p, cr, Color("6cf2ff"))
		c.draw_circle(hand_p, cr * 0.5, Color.WHITE)

	if bool(f.hitbox_active):
		_draw_slash_crescent(c, pos, f.hitbox_off as Vector2, float(f.hitbox_rad), str(f.move_dir), facing, bool(f.hitbox_meteor), bool(f.hitbox_sweet), Color("64e8ff") if bool(f.hitbox_elec) else pcol, bool(f.hitbox_elec))
	if float(f.judge_t) > 0.0 and int(f.judge_num) > 0:
		# Giant glowing Wildcard Judge #1..#9 badge floating cleanly above the P-tag!
		var j_font := ThemeDB.fallback_font
		if j_font != null:
			var jn: int = int(f.judge_num)
			var jr := Rect2(pos.x - 19.0, pos.y - 98.0 * s, 38.0, 34.0)
			var jcol := Color("ff3248") if jn == 9 else (Color("64e8ff") if jn in [6, 8] else Color("ffe855"))
			c.draw_rect(jr.grow(2.5), ink, true)
			c.draw_rect(jr, Color("141828"), true)
			c.draw_rect(jr, jcol, false, 2.5)
			c.draw_string(j_font, Vector2(jr.position.x, jr.position.y + 26.0), str(jn), HORIZONTAL_ALIGNMENT_CENTER, jr.size.x, 24, jcol)

	# Training Mode Hurtbox / Hitbox visualizer!
	if show_boxes:
		c.draw_arc(f.pos, 20.0 * s, 0.0, TAU, 18, Color("38ff68"), 2.0)
		if bool(f.hitbox_active):
			c.draw_arc((f.pos as Vector2) + (f.hitbox_off as Vector2), float(f.hitbox_rad), 0.0, TAU, 18, Color("ff3238"), 2.4)

	if float(f.reflect_t) > 0.0:
		var hex := _ellipse_pts(pos, 30.0 * s, 30.0 * s, 6)
		c.draw_colored_polygon(hex, Color(0.28, 0.86, 1.0, 0.34))
		c.draw_polyline(_ellipse_pts(pos, 30.0 * s, 30.0 * s, 6, true), Color("72f2ff"), 3.4)

	if f.state == "shield" and float(f.shield_hp) > 0.0:
		var sr := lerpf(13.0, 34.0, clampf(float(f.shield_hp) / 100.0, 0.0, 1.0)) * s
		var is_ps := float(f.shield_age) < 0.095
		var is_low := float(f.shield_hp) < 28.0
		var s_base := Color("ff3b38") if (is_low and int(anim_t * 14.0) % 2 == 0) else pcol
		var sc := Color(1.0, 1.0, 1.0, 0.52) if is_ps else Color(s_base.r, s_base.g, s_base.b, 0.34)
		c.draw_circle(pos, sr, sc)
		c.draw_arc(pos, sr, 0.0, TAU, 24, Color.WHITE if is_ps else Color(s_base.r, s_base.g, s_base.b, 0.94), 3.6 if is_ps else 3.0)
		c.draw_arc(pos + Vector2(-sr * 0.25, -sr * 0.25), sr * 0.35, -2.5, -0.7, 10, Color(1, 1, 1, 0.72), 2.4)

	if f.state == "dizzy":
		for i in 3:
			var a: float = anim_t * 5.2 + float(i) * TAU / 3.0
			var sp := head_p + Vector2(cos(a) * 16.0 * s, -15.0 * s + sin(a) * 4.5 * s)
			c.draw_circle(sp, 4.0 * s, Color("ffe844"))

	var tag_p := pos + Vector2(0.0, -42.0 * s)
	var tri := PackedVector2Array([
		tag_p + Vector2(-8.0, -7.0), tag_p + Vector2(8.0, -7.0), tag_p + Vector2(0.0, 2.0),
	])
	c.draw_colored_polygon(tri, pcol)
	c.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("10131c"), 1.6)
	var font := ThemeDB.fallback_font
	if font != null:
		var lbl := ("P%d" % (int(f.slot) + 1)) if not bool(f.is_cpu) else ("C%d" % (int(f.slot) + 1))
		c.draw_string(font, tag_p + Vector2(-11.0, -10.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 11, Color("10131c"))
		c.draw_string(font, tag_p + Vector2(-12.0, -11.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 11, pcol.lightened(0.35))


static func _draw_slash_crescent(c: CanvasItem, pos: Vector2, off: Vector2, rad: float, mdir: String, facing: float, meteor: bool, sweet: bool, pcol: Color, elec: bool = false) -> void:
	var hb_p := pos + off
	var col := pcol.lightened(0.24)
	if elec:
		col = Color("64e8ff")
	elif meteor:
		col = Color("ff581a")
	elif sweet:
		col = Color("ffe855")
	c.draw_circle(hb_p, rad * 0.86, Color(col.r, col.g, col.b, 0.22))
	var a0 := -1.15
	var a1 := 1.15
	match mdir:
		"up":
			a0 = -PI + 0.35
			a1 = -0.35
		"down":
			a0 = 0.35
			a1 = PI - 0.35
		"back":
			if facing > 0.0:
				a0 = PI - 1.25
				a1 = PI + 1.25
			else:
				a0 = -1.25
				a1 = 1.25
		_:
			if facing < 0.0:
				a0 = PI - 1.25
				a1 = PI + 1.25
	var segs := 14
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in segs + 1:
		var k := float(i) / float(segs)
		var ang := lerpf(a0, a1, k)
		var thick := sin(k * PI)
		var r_out := rad * (0.92 + 0.24 * thick)
		var r_in := rad * (0.88 - 0.46 * thick)
		var dv := Vector2(cos(ang), sin(ang))
		outer.append(hb_p + dv * r_out)
		inner.append(hb_p + dv * r_in)
	var poly := PackedVector2Array()
	for pt in outer:
		poly.append(pt)
	for i in range(inner.size() - 1, -1, -1):
		poly.append(inner[i])
	c.draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.78))
	c.draw_polyline(outer, Color(1.0, 1.0, 1.0, 0.92), 2.8)
	if elec:
		for ei in 4:
			var ea := lerpf(a0, a1, float(ei) / 3.0)
			var ed := Vector2(cos(ea), sin(ea))
			var ep := Vector2(-ed.y, ed.x)
			var p_mid := hb_p + ed * (rad * 0.75) + ep * (8.0 if ei % 2 == 0 else -8.0)
			c.draw_line(hb_p, p_mid, Color("64e8ff"), 3.6)
			c.draw_line(p_mid, hb_p + ed * (rad * 1.25), Color.WHITE, 2.2)


static func draw_item(c: CanvasItem, it: Dictionary, t: float) -> void:
	var pos: Vector2 = it["pos"]
	var kind: String = str(it["kind"])
	var ink := Color("12151f")
	var bob := sin(t * 5.0 + float(it.get("seed", 0.0))) * 3.5
	var p := pos + Vector2(0.0, bob)
	c.draw_circle(p, 22.0, Color(1.0, 0.92, 0.55, 0.18))
	match kind:
		"tomato":
			c.draw_circle(p, 14.0, ink)
			c.draw_circle(p, 11.6, Color("ff3b48"))
			c.draw_colored_polygon(_ellipse_pts(p + Vector2(0.0, -11.0), 8.0, 3.5, 8), Color("46d84c"))
			c.draw_circle(p + Vector2(-3.5, -3.0), 3.0, Color(1, 1, 1, 0.65))
		"bomb":
			c.draw_circle(p, 13.5, ink)
			c.draw_circle(p, 11.2, Color("262c3e"))
			c.draw_circle(p + Vector2(0.0, -13.0), 4.5, Color("ff922e"))
			c.draw_circle(p + Vector2(0.0, -13.0), 2.4, Color("fff4a0"))
			c.draw_circle(p + Vector2(-4.0, -2.0), 2.4, Color.WHITE)
			c.draw_circle(p + Vector2(4.0, -2.0), 2.4, Color.WHITE)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := float(i) * TAU / 10.0 - PI * 0.5 + t * 2.4
				var rr := 15.5 if i % 2 == 0 else 7.2
				pts.append(p + Vector2(cos(a) * rr, sin(a) * rr))
			c.draw_colored_polygon(pts, Color("ffe838"))
			c.draw_polyline(pts, ink, 2.0)
		"bat":
			c.draw_line(p + Vector2(-15.0, 12.0), p + Vector2(15.0, -12.0), ink, 11.0)
			c.draw_line(p + Vector2(-15.0, 12.0), p + Vector2(15.0, -12.0), Color("ffe066"), 7.0)
			c.draw_circle(p + Vector2(15.0, -12.0), 5.0, Color.WHITE)
		"slopball":
			# Floating Glowing Rainbow SLOP BALL (Final Smash Orb!!)!
			var rc := Color.from_hsv(fmod(t * 0.8, 1.0), 0.9, 1.0)
			c.draw_circle(p, 28.0 + sin(t * 8.0) * 3.0, Color(rc.r, rc.g, rc.b, 0.28))
			c.draw_circle(p, 19.0, ink)
			c.draw_circle(p, 16.5, rc)
			c.draw_line(p + Vector2(-16.0, 4.0), p + Vector2(16.0, 4.0), ink, 4.0)
			c.draw_line(p + Vector2(-5.0, -16.0), p + Vector2(-5.0, 16.0), ink, 6.0)
			c.draw_arc(p, 19.0, 0.0, TAU, 20, Color.WHITE, 2.2)
		"capsule":
			# Poké-Slop Assist Summon Capsule!
			c.draw_circle(p, 15.0, ink)
			c.draw_circle(p, 12.6, Color.WHITE)
			c.draw_arc(p, 9.0, PI, TAU, 12, Color("ff3b48"), 7.5)
			c.draw_line(p + Vector2(-12.5, 0.0), p + Vector2(12.5, 0.0), ink, 3.0)
			c.draw_circle(p, 4.2, ink)
			c.draw_circle(p, 2.4, Color("7ceeff"))
		"hammer":
			# Golden Slop Hammer!!
			c.draw_line(p + Vector2(-10.0, 14.0), p + Vector2(10.0, -10.0), ink, 8.0)
			c.draw_line(p + Vector2(-10.0, 14.0), p + Vector2(10.0, -10.0), Color("d89a38"), 4.5)
			c.draw_line(p + Vector2(0.0, -18.0), p + Vector2(18.0, -2.0), ink, 17.0)
			c.draw_line(p + Vector2(2.0, -16.0), p + Vector2(16.0, -4.0), Color("ffd43b"), 12.5)
			c.draw_line(p + Vector2(6.0, -13.0), p + Vector2(12.0, -7.0), Color("ff4448"), 12.5)
		"beam_sword":
			# Glowing Cyan Plasma Beam Sword!
			c.draw_line(p + Vector2(-15.0, 13.0), p + Vector2(-6.0, 5.0), Color("3c4660"), 6.5)
			c.draw_line(p + Vector2(-6.0, 5.0), p + Vector2(18.0, -16.0), Color(0.35, 0.94, 1.0, 0.45), 14.0)
			c.draw_line(p + Vector2(-6.0, 5.0), p + Vector2(18.0, -16.0), Color("7ceeff"), 7.5)
			c.draw_line(p + Vector2(-6.0, 5.0), p + Vector2(18.0, -16.0), Color.WHITE, 3.0)


static func draw_assist(c: CanvasItem, a: Dictionary, t: float) -> void:
	var kind: String = str(a["kind"])
	var pos: Vector2 = a["pos"]
	var dir: float = float(a.get("dir", 1.0))
	var col: Color = a.get("col", Color("ffd43b"))
	var ink := Color("12151f")
	match kind:
		"biplane":
			# Captain Barnaby's WW1 Red Biplane strafing run!
			c.draw_rect(Rect2(pos + Vector2(-34.0, -10.0), Vector2(68.0, 20.0)), ink, true)
			c.draw_rect(Rect2(pos + Vector2(-31.0, -7.5), Vector2(62.0, 15.0)), Color("df3630"), true)
			c.draw_rect(Rect2(pos + Vector2(-8.0, -24.0), Vector2(22.0, 48.0)), Color("f6e4c4"), true)
			c.draw_circle(pos + Vector2(4.0 * dir, -10.0), 8.0, Color("b8783a")) # Cute beagle pilot!
			c.draw_line(pos + Vector2(34.0 * dir, -16.0), pos + Vector2(34.0 * dir, 16.0), Color("ffe066"), 4.0)
		"whale":
			# Moby Cloud the Giant Sky Whale belly-bouncing across the arena!
			c.draw_colored_polygon(_ellipse_pts(pos, 72.0, 44.0, 18), ink)
			c.draw_colored_polygon(_ellipse_pts(pos, 68.0, 40.0, 18), Color("4ea8e8"))
			c.draw_colored_polygon(_ellipse_pts(pos + Vector2(0.0, 14.0), 54.0, 18.0, 14), Color("e6f4ff"))
			c.draw_circle(pos + Vector2(32.0 * dir, -8.0), 7.0, Color.WHITE)
			c.draw_circle(pos + Vector2(34.0 * dir, -8.0), 3.6, ink)
			c.draw_arc(pos, 74.0, 0.0, TAU, 24, col, 3.0)
		"kraken":
			# King Pinch-a-Kraken purple tentacle slam!
			var sway := sin(t * 9.0) * 18.0
			for oi in [-42.0, 0.0, 42.0]:
				var base_p := pos + Vector2(float(oi), 120.0)
				var top_p := pos + Vector2(float(oi) + sway, -95.0)
				c.draw_line(base_p, top_p, ink, 26.0)
				c.draw_line(base_p, top_p, Color("8a34b8"), 20.0)
				c.draw_circle(top_p, 13.0, Color("ff66a8"))
		"xwing":
			# Goober X-Wing Starfighter Squadron flyby!
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(44.0 * dir, 0.0),
				pos + Vector2(-34.0 * dir, -14.0),
				pos + Vector2(-34.0 * dir, 14.0),
			]), Color("dce6f5"))
			c.draw_line(pos + Vector2(-24.0 * dir, -32.0), pos + Vector2(8.0 * dir, -8.0), Color("e6423c"), 7.0)
			c.draw_line(pos + Vector2(-24.0 * dir, 32.0), pos + Vector2(8.0 * dir, 8.0), Color("e6423c"), 7.0)
			c.draw_circle(pos + Vector2(-36.0 * dir, -8.0), 7.0, Color("ff8038"))
			c.draw_circle(pos + Vector2(-36.0 * dir, 8.0), 7.0, Color("ff8038"))
			c.draw_circle(pos + Vector2(4.0 * dir, -2.0), 7.5, Color("3c6ea8"))
		"aurelion":
			# Aurelion Sun-Stag leaping across the arena with radiant golden antlers!
			c.draw_circle(pos, 56.0, Color(1.0, 0.88, 0.35, 0.24))
			c.draw_colored_polygon(_ellipse_pts(pos, 42.0, 22.0, 14), Color("ffe066"))
			var hp_a := pos + Vector2(32.0 * dir, -26.0)
			c.draw_circle(hp_a, 15.0, Color("fff4b0"))
			c.draw_line(hp_a + Vector2(0.0, -10.0), hp_a + Vector2(12.0 * dir, -40.0), Color("ffd43b"), 5.5)
			c.draw_line(hp_a + Vector2(0.0, -10.0), hp_a + Vector2(-10.0 * dir, -38.0), Color("ffd43b"), 5.5)
			c.draw_arc(pos, 58.0, 0.0, TAU, 24, Color("ffe866"), 3.2)


static func draw_projectile(c: CanvasItem, p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	var r: float = float(p["rad"])
	var col: Color = p["col"]
	var kind: String = str(p["kind"])
	match kind:
		"laser":
			var vel: Vector2 = p["vel"]
			var dir := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
			c.draw_line(pos - dir * 22.0, pos + dir * 10.0, Color(col.r, col.g, col.b, 0.48), 9.5)
			c.draw_line(pos - dir * 18.0, pos + dir * 8.0, col, 4.6)
			c.draw_line(pos - dir * 12.0, pos + dir * 6.0, Color.WHITE, 2.2)
		"wave":
			c.draw_arc(pos, r * 1.15, -1.15, 1.15, 12, col, 6.5)
			c.draw_arc(pos, r * 0.85, -1.0, 1.0, 10, Color.WHITE, 2.8)
		"bomb":
			c.draw_circle(pos, r + 2.5, Color("141720"))
			c.draw_circle(pos, r, Color("2a3040"))
			c.draw_circle(pos + Vector2(0.0, -r * 0.82), 4.4, Color("ff9a2e"))
			c.draw_circle(pos + Vector2(0.0, -r * 0.82), 2.4, Color("fff2a0"))
		"thunder":
			c.draw_line(pos + Vector2(0.0, -300.0), pos, Color("64e8ff"), 18.0)
			c.draw_line(pos + Vector2(0.0, -300.0), pos, Color.WHITE, 7.5)
			c.draw_circle(pos, r * 1.3, Color(0.45, 0.92, 1.0, 0.65))
		"missile":
			var vel_m: Vector2 = p["vel"]
			var mdir := vel_m.normalized() if vel_m.length() > 1.0 else Vector2.RIGHT
			var mperp := Vector2(-mdir.y, mdir.x)
			c.draw_circle(pos - mdir * 16.0, 7.5, Color(1.0, 0.72, 0.25, 0.7))
			c.draw_colored_polygon(PackedVector2Array([
				pos + mdir * 16.0, pos - mdir * 10.0 + mperp * 7.0, pos - mdir * 10.0 - mperp * 7.0,
			]), Color("dce4f2"))
			c.draw_circle(pos + mdir * 8.0, 4.5, Color("ff4448"))
		"arc_fire":
			c.draw_circle(pos, r + 4.0, Color(1.0, 0.45, 0.14, 0.48))
			c.draw_circle(pos, r, Color("ff6224"))
			c.draw_circle(pos, r * 0.5, Color("fff088"))
		"flame_pillar":
			var ph_f := float(p.get("life", 0.5))
			var fh := 82.0 * clampf(ph_f * 2.2, 0.35, 1.0)
			var w_f := r * 0.95
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-w_f, 0.0), pos + Vector2(-w_f * 0.8, -fh * 0.7), pos + Vector2(-w_f * 0.35, -fh * 0.45),
				pos + Vector2(0.0, -fh * 1.12), pos + Vector2(w_f * 0.38, -fh * 0.48), pos + Vector2(w_f * 0.82, -fh * 0.75), pos + Vector2(w_f, 0.0),
			]), Color(1.0, 0.34, 0.1, 0.78))
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-w_f * 0.55, 0.0), pos + Vector2(-w_f * 0.3, -fh * 0.52), pos + Vector2(0.0, -fh * 0.85),
				pos + Vector2(w_f * 0.3, -fh * 0.52), pos + Vector2(w_f * 0.55, 0.0),
			]), Color("ffe866"))
		"final_beam":
			var dir: Vector2 = p.get("vel", Vector2.RIGHT).normalized()
			var p1 := pos + dir * 1200.0
			c.draw_line(pos, p1, Color(col.r, col.g, col.b, 0.42), r * 2.6)
			c.draw_line(pos, p1, col.lightened(0.25), r * 1.4)
			c.draw_line(pos, p1, Color.WHITE, r * 0.65)
		"thrown_bat":
			var spin_b := float(p.get("life", 0.0)) * 22.0
			var db := Vector2(cos(spin_b), sin(spin_b))
			c.draw_line(pos - db * 20.0, pos + db * 22.0, Color("121520"), 11.0)
			c.draw_line(pos - db * 19.0, pos + db * 21.0, Color("ffe066"), 7.0)
			c.draw_circle(pos + db * 21.0, 5.5, Color.WHITE)
		"thrown_sword":
			var spin_s := float(p.get("life", 0.0)) * 24.0
			var ds := Vector2(cos(spin_s), sin(spin_s))
			c.draw_line(pos - ds * 24.0, pos + ds * 24.0, Color(0.35, 0.94, 1.0, 0.45), 14.0)
			c.draw_line(pos - ds * 22.0, pos + ds * 22.0, Color("7ceeff"), 7.0)
			c.draw_line(pos - ds * 22.0, pos + ds * 22.0, Color.WHITE, 3.0)
		_:
			c.draw_circle(pos, r + 3.5, Color(col.r, col.g, col.b, 0.38))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos, r * 0.52, Color.WHITE)


static func draw_vfx(c: CanvasItem, v: Dictionary) -> void:
	var kind: String = str(v["kind"])
	var pos: Vector2 = v["pos"]
	var t: float = float(v["t"])
	var dur: float = maxf(0.01, float(v["dur"]))
	var prog := clampf(t / dur, 0.0, 1.0)
	var col: Color = v.get("col", Color.WHITE)
	var inv := 1.0 - prog
	match kind:
		"hit":
			var r: float = float(v.get("rad", 28.0)) * (0.45 + prog * 1.15)
			c.draw_arc(pos, r, 0.0, TAU, 16, Color(col.r, col.g, col.b, inv), 4.2 * inv + 1.0)
			for i in 7:
				var a := float(i) * TAU / 7.0 + float(v.get("seed", 0.0))
				c.draw_line(pos + Vector2(cos(a), sin(a)) * (r * 0.32), pos + Vector2(cos(a), sin(a)) * (r * 1.42), Color(1.0, 0.95, 0.72, inv), 3.4 * inv + 0.8)
		"killspark":
			var kr: float = 95.0 * (0.4 + prog * 1.45)
			c.draw_circle(pos, kr * 0.45, Color(1.0, 0.14, 0.16, inv * 0.55))
			for i in 8:
				var a := float(i) * TAU / 8.0 + float(v.get("seed", 0.0))
				var dv := Vector2(cos(a), sin(a))
				var pv := Vector2(-dv.y, dv.x)
				var p1 := pos + dv * (kr * 0.45) + pv * (18.0 if i % 2 == 0 else -18.0)
				var p2 := pos + dv * (kr * 1.65)
				c.draw_line(pos, p1, Color(1.0, 0.18, 0.22, inv), 7.0 * inv + 1.5)
				c.draw_line(p1, p2, Color(1.0, 0.18, 0.22, inv), 4.5 * inv + 1.0)
				c.draw_line(pos, p1, Color(1.0, 1.0, 1.0, inv), 2.5 * inv)
		"star_ko":
			if prog < 0.78:
				var k := prog / 0.78
				var sp := pos.lerp(pos + Vector2(0.0, 150.0), k)
				var sr := lerpf(24.0, 3.0, k)
				c.draw_circle(sp, sr, col)
				c.draw_circle(sp, sr * 0.5, Color.WHITE)
			else:
				var k2 := (prog - 0.78) / 0.22
				var sp := pos + Vector2(0.0, 150.0)
				var rr := 44.0 * sin(k2 * PI)
				c.draw_line(sp - Vector2(rr, 0.0), sp + Vector2(rr, 0.0), Color.WHITE, 4.0)
				c.draw_line(sp - Vector2(0.0, rr), sp + Vector2(0.0, rr), Color.WHITE, 4.0)
				c.draw_circle(sp, rr * 0.35, Color(1.0, 0.94, 0.55, 1.0 - k2))
		"smoke":
			var sr: float = float(v.get("rad", 10.0)) * (0.6 + prog * 0.95)
			c.draw_circle(pos, sr, Color(col.r, col.g, col.b, inv * 0.55))
		"ko":
			var dir: Vector2 = v.get("dir", Vector2.UP)
			var perp := Vector2(-dir.y, dir.x)
			var len_b := 510.0 * (0.35 + prog * 0.9)
			var w := 120.0 * inv
			c.draw_colored_polygon(PackedVector2Array([
				pos - perp * w * 0.4, pos + perp * w * 0.4,
				pos + dir * len_b + perp * w * 1.45, pos + dir * len_b - perp * w * 1.45,
			]), Color(col.r, col.g, col.b, inv * 0.58))
			c.draw_colored_polygon(PackedVector2Array([
				pos - perp * w * 0.2, pos + perp * w * 0.2,
				pos + dir * len_b * 0.85 + perp * w * 0.65, pos + dir * len_b * 0.85 - perp * w * 0.65,
			]), Color(1.0, 1.0, 1.0, inv * 0.88))
			c.draw_circle(pos, 90.0 * (0.3 + prog), Color(col.r, col.g, col.b, inv * 0.72))
		"ring":
			var rr: float = float(v.get("rad", 24.0)) * (0.5 + prog * 1.35)
			c.draw_arc(pos, rr, 0.0, TAU, 18, Color(col.r, col.g, col.b, inv * 0.88), 3.2 * inv + 1.0)
		"text":
			var font := ThemeDB.fallback_font
			if font != null:
				var txt: String = str(v.get("txt", ""))
				var pop := 1.0 + maxf(0.0, 0.18 - prog) * 1.4
				var fs := int(round(17.0 * pop))
				var tw := clampf(font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0, 48.0, 260.0)
				var center_x := pos.x + 44.0
				var base_y := pos.y - 38.0 * prog
				var bg_r := Rect2(center_x - tw * 0.5, base_y - float(fs) - 2.0, tw, float(fs) + 8.0)
				c.draw_rect(bg_r, Color(0.05, 0.07, 0.14, inv * 0.72), true)
				c.draw_rect(bg_r, Color(col.r, col.g, col.b, inv * 0.78), false, 1.6)
				c.draw_string(font, Vector2(bg_r.position.x + 2.0, base_y + 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, Color(0, 0, 0, inv))
				c.draw_string(font, Vector2(bg_r.position.x, base_y), txt, HORIZONTAL_ALIGNMENT_CENTER, tw, fs, Color(col.r, col.g, col.b, inv))


static func draw_master_hand(c: CanvasItem, b: Dictionary, t: float) -> void:
	if not bool(b.get("alive", false)):
		return
	var pos: Vector2 = b["pos"]
	var st: String = str(b.get("state", "hover"))
	var phase: int = int(b.get("phase", 1))
	var flash: float = float(b.get("hit_flash", 0.0))
	var fdir: float = float(b.get("facing", -1.0))
	var ink := Color("121520")
	var glove := Color("ff6e68") if flash > 0.0 else (Color("fff0f5") if phase == 2 else Color("f4f6fc"))
	var shade := Color("e64c4c") if flash > 0.0 else (Color("d4b8dc") if phase == 2 else Color("c8d0e4"))
	var cuff := Color("841c3c") if phase == 2 else Color("3c2478")

	# Phase 2 Enraged Crimson-Violet Aura + Crackling Energy!
	if phase == 2:
		var pulse := 1.0 + sin(t * 9.0) * 0.1
		c.draw_circle(pos, 96.0 * pulse, Color(0.95, 0.14, 0.28, 0.18))
		c.draw_arc(pos, 88.0 * pulse, 0.0, TAU, 26, Color(1.0, 0.28, 0.42, 0.65), 4.0)
		for li in 6:
			var la := t * 2.8 + float(li) * TAU / 6.0
			var lp1 := pos + Vector2(cos(la), sin(la)) * 72.0
			var lp2 := pos + Vector2(cos(la + 0.18), sin(la + 0.18)) * 102.0
			c.draw_line(lp1, lp2, Color("ff5470"), 3.0)
	else:
		c.draw_circle(pos, 84.0, Color(0.55, 0.42, 1.0, 0.12))

	# Royal Floating Wrist Cuff behind palm
	var cuff_c := pos + Vector2(-fdir * 52.0, -28.0)
	c.draw_colored_polygon(_ellipse_pts(cuff_c, 26.0, 36.0, 14), ink)
	c.draw_colored_polygon(_ellipse_pts(cuff_c, 22.0, 32.0, 14), cuff)
	c.draw_arc(cuff_c, 22.0, 0.0, TAU, 14, Color("ffd43b"), 3.2)
	c.draw_circle(cuff_c + Vector2(fdir * 4.0, 0.0), 8.0, Color("ff4468") if phase == 2 else Color("68e8ff"))

	if st == "slam":
		# Clenched Giant Fist slamming straight down!
		c.draw_colored_polygon(_ellipse_pts(pos, 66.0, 62.0, 18), ink)
		c.draw_colored_polygon(_ellipse_pts(pos, 61.0, 57.0, 18), glove)
		for ki in 4:
			var kx := pos.x - 36.0 + float(ki) * 24.0
			c.draw_circle(Vector2(kx, pos.y + 42.0), 17.0, ink)
			c.draw_circle(Vector2(kx, pos.y + 42.0), 13.5, glove)
			c.draw_circle(Vector2(kx, pos.y + 48.0), 6.0, Color("ff9238"))
		# Curled thumb across knuckles
		c.draw_line(pos + Vector2(-38.0 * fdir, 14.0), pos + Vector2(18.0 * fdir, 26.0), ink, 26.0)
		c.draw_line(pos + Vector2(-38.0 * fdir, 14.0), pos + Vector2(18.0 * fdir, 26.0), shade, 19.0)
	elif st == "laser":
		# Finger-Gun Pointing Pose with charging plasma orb!
		c.draw_colored_polygon(_ellipse_pts(pos, 52.0, 46.0, 16), ink)
		c.draw_colored_polygon(_ellipse_pts(pos, 47.0, 41.0, 16), glove)
		# Pointing index & middle fingers
		var tip1 := pos + Vector2(fdir * 102.0, -10.0)
		var tip2 := pos + Vector2(fdir * 96.0, 10.0)
		c.draw_line(pos + Vector2(fdir * 20.0, -12.0), tip1, ink, 24.0)
		c.draw_line(pos + Vector2(fdir * 20.0, -12.0), tip1, glove, 17.0)
		c.draw_line(pos + Vector2(fdir * 18.0, 10.0), tip2, ink, 22.0)
		c.draw_line(pos + Vector2(fdir * 18.0, 10.0), tip2, shade, 15.0)
		# Raised thumb
		var th_tip := pos + Vector2(fdir * 12.0, -64.0)
		c.draw_line(pos + Vector2(0.0, -24.0), th_tip, ink, 22.0)
		c.draw_line(pos + Vector2(0.0, -24.0), th_tip, glove, 15.0)
		# Plasma charge orb at fingertips
		var orb_p := (tip1 + tip2) * 0.5 + Vector2(fdir * 14.0, 0.0)
		var orad := 16.0 + sin(t * 26.0) * 5.0
		c.draw_circle(orb_p, orad * 1.45, Color(1.0, 0.25, 0.45, 0.48))
		c.draw_circle(orb_p, orad, Color("ff5c8a") if phase == 2 else Color("64e8ff"))
		c.draw_circle(orb_p, orad * 0.48, Color.WHITE)
	else:
		# Open Menacing Hover / Sweeping Slap Hand!
		var spread := 1.25 if st == "slap" else 1.0
		c.draw_colored_polygon(_ellipse_pts(pos, 56.0, 48.0, 16), ink)
		c.draw_colored_polygon(_ellipse_pts(pos, 51.0, 43.0, 16), glove)
		# Four articulated fingers dangling & flexing
		for fi in 4:
			var sway := sin(t * 4.2 + float(fi) * 0.9) * 8.0
			var bx := pos.x + (-30.0 + float(fi) * 20.0) * spread
			var base_p := Vector2(bx, pos.y + 24.0)
			var mid_p := base_p + Vector2(fdir * 10.0 + sway * 0.5, 34.0)
			var tip_p := mid_p + Vector2(fdir * 16.0 + sway, 30.0 if fi in [1, 2] else 22.0)
			c.draw_line(base_p, mid_p, ink, 21.0)
			c.draw_line(mid_p, tip_p, ink, 19.0)
			c.draw_line(base_p, mid_p, glove, 14.5)
			c.draw_line(mid_p, tip_p, glove, 12.5)
			c.draw_circle(tip_p, 7.0, glove)
		# Expressive Thumb
		var t_base := pos + Vector2(fdir * 38.0, 4.0)
		var t_tip := t_base + Vector2(fdir * 34.0, 26.0 + sin(t * 3.8) * 6.0)
		c.draw_line(t_base, t_tip, ink, 22.0)
		c.draw_line(t_base, t_tip, glove, 15.0)
		c.draw_circle(t_tip, 7.5, glove)
		if st == "slap":
			for si in 3:
				var sy := pos.y - 24.0 + float(si) * 24.0
				c.draw_line(pos + Vector2(-fdir * 75.0, sy - pos.y), pos + Vector2(-fdir * 145.0, sy - pos.y), Color(1.0, 0.9, 0.5, 0.65), 4.0)

	# Three signature classic cartoon glove back-creases!
	for gi in 3:
		var gx := pos.x - 16.0 + float(gi) * 16.0
		c.draw_line(Vector2(gx, pos.y - 22.0), Vector2(gx + (float(gi) - 1.0) * 5.0, pos.y + 8.0), shade.darkened(0.28), 3.2)


static func _ellipse_pts(center: Vector2, rx: float, ry: float, segs: int, close: bool = false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := segs + (1 if close else 0)
	for i in n:
		var a := float(i % segs) * TAU / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
