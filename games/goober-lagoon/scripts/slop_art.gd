extends RefCounted
## SUPER SLOP BROS — Procedural Vector Character, Hitbox, Shield, Projectile & VFX Renderer.
## Designed for instant silhouette readability at 2..8 players on screen at locked 60 FPS!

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


static func draw_portrait(c: CanvasItem, fighter: Dictionary, center: Vector2, radius: float) -> void:
	var c1: Color = fighter.get("col1", Color("5588ff"))
	var c2: Color = fighter.get("col2", Color("ffdd44"))
	var shape: String = str(fighter.get("shape", "std"))
	var hat: String = str(fighter.get("hat", "none"))
	var weapon: String = str(fighter.get("weapon", "none"))
	var ink := Color("12151f")

	# Soft radial-ish silhouette backing
	var s := radius / 26.0
	var head_p := center + Vector2(0.0, 2.0 * s)

	# Miniature weapon peek behind portrait
	if weapon != "none":
		_draw_weapon(c, weapon, head_p + Vector2(14.0 * s, 2.0 * s), 1.0, -0.55, s * 0.72, c2)

	# Body / shoulders hint
	c.draw_circle(head_p + Vector2(0.0, 12.0 * s), 12.0 * s, ink)
	c.draw_circle(head_p + Vector2(0.0, 12.0 * s), 9.6 * s, c2)

	# Head shape
	_draw_head_shape(c, shape, head_p, s, c1, c2, ink)

	# Eyes
	var ex := 4.4 * s
	var ey := -1.5 * s
	c.draw_circle(head_p + Vector2(-ex * 0.45 + 3.0 * s, ey), 3.3 * s, Color.WHITE)
	c.draw_circle(head_p + Vector2(ex + 3.0 * s, ey), 3.3 * s, Color.WHITE)
	c.draw_circle(head_p + Vector2(-ex * 0.45 + 4.0 * s, ey), 1.7 * s, ink)
	c.draw_circle(head_p + Vector2(ex + 4.0 * s, ey), 1.7 * s, ink)

	# Headgear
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
			c.draw_circle(p + Vector2(-4.0 * s, -4.5 * s), 3.6 * s, c1.lightened(0.32))
		"wide":
			var pts := _ellipse_pts(p, 16.5 * s, 13.5 * s, 16)
			c.draw_colored_polygon(_ellipse_pts(p, 18.5 * s, 15.5 * s, 16), ink)
			c.draw_colored_polygon(pts, c1)
		"tall":
			c.draw_colored_polygon(_ellipse_pts(p, 13.5 * s, 16.0 * s, 16), ink)
			c.draw_colored_polygon(_ellipse_pts(p, 11.4 * s, 13.8 * s, 16), c1)
		"quad":
			c.draw_colored_polygon(_ellipse_pts(p + Vector2(1.0 * s, 1.0 * s), 16.5 * s, 12.5 * s, 16), ink)
			c.draw_colored_polygon(_ellipse_pts(p + Vector2(1.0 * s, 1.0 * s), 14.3 * s, 10.4 * s, 16), c1)
		_:
			c.draw_circle(p, 14.2 * s, ink)
			c.draw_circle(p, 12.0 * s, c1)
			c.draw_circle(p + Vector2(-3.5 * s, -4.0 * s), 3.0 * s, c1.lightened(0.28))


static func _draw_hat(c: CanvasItem, hat: String, head: Vector2, facing: float, s: float, c1: Color, c2: Color, ink: Color) -> void:
	var f := 1.0 if facing >= 0.0 else -1.0
	match hat:
		"cap":
			var top := head + Vector2(0.0, -9.5 * s)
			c.draw_colored_polygon(_ellipse_pts(top, 13.5 * s, 6.2 * s, 12), ink)
			c.draw_colored_polygon(_ellipse_pts(top, 11.5 * s, 4.6 * s, 12), c1.darkened(0.08))
			var brim := PackedVector2Array([
				top + Vector2(-2.0 * f * s, 0.5 * s),
				top + Vector2(17.5 * f * s, 1.5 * s),
				top + Vector2(15.0 * f * s, 4.8 * s),
				top + Vector2(-2.0 * f * s, 3.8 * s),
			])
			c.draw_colored_polygon(brim, ink)
			c.draw_line(top + Vector2(0.0, 2.2 * s), top + Vector2(15.0 * f * s, 2.7 * s), c2, 2.5 * s)
		"crown":
			var b := head + Vector2(0.0, -11.0 * s)
			var pts := PackedVector2Array([
				b + Vector2(-9.5 * s, 2.0 * s),
				b + Vector2(-11.0 * s, -9.5 * s),
				b + Vector2(-4.5 * s, -3.5 * s),
				b + Vector2(0.0, -12.0 * s),
				b + Vector2(4.5 * s, -3.5 * s),
				b + Vector2(11.0 * s, -9.5 * s),
				b + Vector2(9.5 * s, 2.0 * s),
			])
			c.draw_colored_polygon(pts, Color("ffd43b"))
			c.draw_polyline(pts, ink, 2.0 * s)
			c.draw_circle(b + Vector2(0.0, -3.0 * s), 2.2 * s, Color("e83858"))
		"spiky":
			var b := head + Vector2(0.0, -9.0 * s)
			for ang in [-2.35, -1.9, -1.45, -1.0]:
				var a: float = float(ang) if f > 0.0 else (-PI - float(ang))
				var dir := Vector2(cos(a), sin(a))
				var perp := Vector2(-dir.y, dir.x)
				var tri := PackedVector2Array([
					b + perp * 4.5 * s,
					b + dir * 16.5 * s,
					b - perp * 4.5 * s,
				])
				c.draw_colored_polygon(tri, ink)
				c.draw_colored_polygon(PackedVector2Array([
					b + perp * 3.0 * s,
					b + dir * 13.8 * s,
					b - perp * 3.0 * s,
				]), c2 if c1.v < 0.25 else c1)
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
				var ear := PackedVector2Array([b + Vector2(-4.8 * s, 3.0 * s), tip, b + Vector2(4.8 * s, 3.0 * s)])
				c.draw_colored_polygon(ear, ink)
				var inner := PackedVector2Array([b + Vector2(-3.0 * s, 2.0 * s), tip + Vector2(0.0, 3.2 * s), b + Vector2(3.0 * s, 2.0 * s)])
				c.draw_colored_polygon(inner, c1)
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
				var ear := PackedVector2Array([b + Vector2(-3.8 * s, 2.0 * s), tip, b + Vector2(3.8 * s, 2.0 * s)])
				c.draw_colored_polygon(ear, ink)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-2.2 * s, 1.0 * s), tip.lerp(b, 0.28), b + Vector2(2.2 * s, 1.0 * s)]), c1)
		"hood":
			var pts := PackedVector2Array([
				head + Vector2(-13.0 * f * s, -5.0 * s),
				head + Vector2(-21.0 * f * s, -11.0 * s),
				head + Vector2(-3.0 * f * s, -14.5 * s),
				head + Vector2(10.5 * f * s, -8.5 * s),
			])
			c.draw_colored_polygon(pts, c1.darkened(0.1))
			c.draw_polyline(pts, ink, 2.0 * s)
		"bandana":
			var r := Rect2(head + Vector2(-12.5 * s, -9.5 * s), Vector2(25.0 * s, 5.0 * s))
			c.draw_rect(r.grow(1.4 * s), ink, true)
			c.draw_rect(r, c2, true)
			var tail := PackedVector2Array([
				head + Vector2(-12.0 * f * s, -7.0 * s),
				head + Vector2(-22.0 * f * s, -3.5 * s),
				head + Vector2(-20.0 * f * s, -9.5 * s),
			])
			c.draw_colored_polygon(tail, c2)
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
			var cone := PackedVector2Array([
				b + Vector2(-10.0 * s, 0.0),
				b + Vector2(-3.0 * f * s, -20.0 * s),
				b + Vector2(10.0 * s, 0.0),
			])
			c.draw_colored_polygon(cone, c2)
			c.draw_polyline(cone, ink, 2.0 * s)
		"beak":
			var bk := PackedVector2Array([
				head + Vector2(8.0 * f * s, -2.0 * s),
				head + Vector2(20.5 * f * s, 1.5 * s),
				head + Vector2(8.0 * f * s, 5.2 * s),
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
			var hp := head + Vector2(0.0, -17.5 * s)
			c.draw_polyline(_ellipse_pts(hp, 11.5 * s, 3.8 * s, 14, true), Color("ffe45c"), 3.2 * s)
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
				b + Vector2(-16.0 * s, 7.0 * s),
				b + Vector2(-12.5 * s, -12.0 * s),
				b + Vector2(0.0, -15.5 * s),
				b + Vector2(12.5 * s, -12.0 * s),
				b + Vector2(16.0 * s, 7.0 * s),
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
				var o: Vector2 = off * s
				c.draw_circle(b + o, 8.8 * s, ink)
			for off2 in [Vector2(-10.0, -1.0), Vector2(10.0, -1.0), Vector2(-6.0, -8.0), Vector2(6.0, -8.0), Vector2(0.0, -10.5)]:
				var o2: Vector2 = off2 * s
				c.draw_circle(b + o2, 7.0 * s, c2)


static func _draw_weapon(c: CanvasItem, weapon: String, hand: Vector2, facing: float, angle: float, s: float, accent: Color) -> void:
	var f := 1.0 if facing >= 0.0 else -1.0
	var dir := Vector2(cos(angle) * f, sin(angle))
	var perp := Vector2(-dir.y, dir.x)
	var ink := Color("12151f")
	match weapon:
		"sword":
			var tip := hand + dir * 32.0 * s
			c.draw_line(hand - perp * 6.5 * s, hand + perp * 6.5 * s, Color("ffd23f"), 4.2 * s)
			c.draw_line(hand, tip, ink, 7.5 * s)
			c.draw_line(hand + dir * 2.0 * s, tip - dir * 1.5 * s, Color("e8f2ff"), 4.4 * s)
		"saber":
			var tip := hand + dir * 36.0 * s
			c.draw_line(hand - dir * 6.0 * s, hand + dir * 4.0 * s, Color("444b5a"), 5.2 * s)
			c.draw_line(hand + dir * 3.0 * s, tip, accent.lightened(0.15) * Color(1, 1, 1, 0.55), 11.0 * s)
			c.draw_line(hand + dir * 3.0 * s, tip, Color.WHITE, 4.2 * s)
		"hammer":
			var tip := hand + dir * 24.0 * s
			c.draw_line(hand, tip, Color("8a552c"), 4.2 * s)
			var h0 := tip - perp * 10.0 * s
			var h1 := tip + perp * 10.0 * s
			c.draw_line(h0, h1, ink, 13.5 * s)
			c.draw_line(h0, h1, accent, 9.5 * s)
		"wand":
			var tip := hand + dir * 26.0 * s
			c.draw_line(hand, tip, Color("8a52c8"), 3.6 * s)
			c.draw_circle(tip, 6.2 * s, Color("ffe866"))
			c.draw_circle(tip, 3.2 * s, Color.WHITE)
		"blaster":
			var tip := hand + dir * 18.0 * s
			c.draw_line(hand, tip, ink, 9.5 * s)
			c.draw_line(hand + dir * 1.5 * s, tip - dir * 1.0 * s, Color("66748c"), 6.0 * s)
			c.draw_circle(tip, 3.6 * s, accent)
		"wrench":
			var tip := hand + dir * 24.0 * s
			c.draw_line(hand, tip, ink, 6.5 * s)
			c.draw_line(hand, tip, Color("cfd8e6"), 3.8 * s)
			c.draw_circle(tip, 6.5 * s, Color("cfd8e6"))
			c.draw_circle(tip + dir * 3.0 * s, 3.2 * s, ink)
		"shield":
			var sc := hand + dir * 8.0 * s
			c.draw_circle(sc, 13.0 * s, ink)
			c.draw_circle(sc, 10.5 * s, accent)
			c.draw_circle(sc, 5.2 * s, Color("ffe055"))
		"pan":
			var tip := hand + dir * 18.0 * s
			c.draw_line(hand, tip, Color("2e323c"), 4.0 * s)
			c.draw_circle(tip + dir * 5.0 * s, 9.5 * s, ink)
			c.draw_circle(tip + dir * 5.0 * s, 7.2 * s, Color("484f60"))
		"guitar":
			var tip := hand + dir * 28.0 * s
			c.draw_line(hand, tip, Color("6a4424"), 4.2 * s)
			c.draw_circle(hand + dir * 8.0 * s, 10.5 * s, ink)
			c.draw_circle(hand + dir * 8.0 * s, 8.4 * s, accent)
			c.draw_circle(hand + dir * 8.0 * s, 3.0 * s, Color("241a12"))
		"club":
			var tip := hand + dir * 26.0 * s
			c.draw_line(hand, tip, ink, 9.0 * s)
			c.draw_line(hand, tip, Color("b47c3c"), 6.0 * s)


static func draw_fighter(c: CanvasItem, f: RefCounted, team_mode: bool) -> void:
	if f.state == "ko":
		return
	var data: Dictionary = f.data
	var c1: Color = data.get("col1", Color("5588ff"))
	var c2: Color = data.get("col2", Color("ffdd44"))
	var shape: String = str(data.get("shape", "std"))
	var hat: String = str(data.get("hat", "none"))
	var weapon: String = str(data.get("weapon", "none"))
	var ink := Color("10131c")
	var pcol := slot_color(f.slot, team_mode, f.team)

	# Invincibility blink
	if f.invuln > 0.0 and int(floorf(f.invuln * 24.0)) % 2 == 0:
		c1 = c1.lightened(0.45)
		c2 = c2.lightened(0.45)
	if f.hit_flash > 0.0:
		c1 = Color.WHITE
		c2 = Color("fff2a0")
	if f.charge_t > 0.0 and int(floorf(f.anim_t * 22.0)) % 2 == 0:
		c1 = c1.lerp(Color("ffe866"), 0.55)

	var pos: Vector2 = f.pos
	var facing: float = f.facing
	var s: float = f.scale_vis

	# Squash & stretch by state
	var sx := 1.0
	var sy := 1.0
	var tilt := 0.0
	if f.state == "crouch":
		sx = 1.18
		sy = 0.72
	elif f.state == "run":
		tilt = 0.14 * facing
		sy = 1.0 + sin(f.anim_t * 22.0) * 0.06
	elif f.state == "hitstun":
		tilt = f.anim_t * 14.0 * (-facing)
	elif f.state == "dodge":
		sx = 0.86
		sy = 0.86
	elif f.state == "attack" and f.move_name != "":
		tilt = 0.18 * facing
		sx = 1.08
		sy = 0.94
	elif not f.on_ground:
		if f.vel.y < -80.0:
			sx = 0.92
			sy = 1.12
		elif f.vel.y > 180.0:
			sx = 0.94
			sy = 1.08

	# Respawn platform halo under fighter
	if f.respawn_t > 0.0:
		var rp := pos + Vector2(0.0, 26.0 * s)
		c.draw_colored_polygon(PackedVector2Array([
			rp + Vector2(-28.0, 0.0), rp + Vector2(28.0, 0.0),
			rp + Vector2(18.0, 9.0), rp + Vector2(-18.0, 9.0),
		]), Color("dce8ff"))
		c.draw_line(rp + Vector2(-28.0, 0.0), rp + Vector2(28.0, 0.0), pcol, 3.0)

	# Ground shadow when on ground
	if f.on_ground:
		c.draw_colored_polygon(_ellipse_pts(pos + Vector2(0.0, 22.0 * s), 19.0 * s, 5.2 * s, 12), Color(0, 0, 0, 0.28))

	# Player ring glow subtle under feet
	var body_off := Vector2(0.0, 4.0 * s * (1.0 - sy))
	var center := pos + body_off
	if f.state == "dodge":
		c1.a = 0.45
		c2.a = 0.45
		ink.a = 0.45

	# Legs
	var stride := sin(f.anim_t * 20.0) * 9.0 * s if f.state == "run" else 0.0
	var foot_y := 19.0 * s * sy
	var l_foot := center + Vector2((-7.5 * s + stride), foot_y)
	var r_foot := center + Vector2((7.5 * s - stride), foot_y)
	if shape != "float":
		c.draw_circle(l_foot, 6.2 * s, ink)
		c.draw_circle(l_foot, 4.4 * s, c2)
		c.draw_circle(r_foot, 6.2 * s, ink)
		c.draw_circle(r_foot, 4.4 * s, c2)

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

	# Head position (with tilt)
	var head_p := center + Vector2(sin(tilt) * 14.0 * s, (-11.0 if shape != "tall" else -15.5) * s * sy)
	if shape != "round" and shape != "float" and shape != "blocky" and shape != "box":
		_draw_head_shape(c, shape, head_p, s * 0.92, c1, c2, ink)
	else:
		head_p = center + Vector2(0.0, -3.5 * s * sy)

	# Expressive eyes
	var eye_base := head_p + Vector2(4.2 * facing * s, -1.5 * s)
	if f.state == "hitstun" or f.state == "dizzy":
		# X X knocked-out eyes!
		for ex in [-4.5 * s, 4.5 * s]:
			var ep := eye_base + Vector2(float(ex), 0.0)
			c.draw_line(ep + Vector2(-2.6, -2.6) * s, ep + Vector2(2.6, 2.6) * s, ink, 2.2 * s)
			c.draw_line(ep + Vector2(-2.6, 2.6) * s, ep + Vector2(2.6, -2.6) * s, ink, 2.2 * s)
	else:
		for ex in [-3.2 * s, 4.4 * s]:
			var ep := eye_base + Vector2(float(ex), 0.0)
			c.draw_circle(ep, 3.2 * s, Color.WHITE)
			c.draw_circle(ep + Vector2(1.0 * facing * s, 0.0), 1.6 * s, ink)
		# Fierce eyebrows when attacking!
		if f.state == "attack" or f.charge_t > 0.0:
			c.draw_line(eye_base + Vector2(-6.0 * s, -4.5 * s), eye_base + Vector2(7.0 * s, -2.5 * s), ink, 2.2 * s)

	# Headgear
	_draw_hat(c, hat, head_p, facing, s * 0.92, c1, c2, ink)

	# Attacking fist / weapon arm
	var arm_ang := -0.35
	var hand_off := Vector2(14.0 * facing * s, 4.0 * s)
	if f.state == "attack":
		var prog := clampf(f.move_t / maxf(0.08, f.move_dur), 0.0, 1.0)
		var swing := sin(prog * PI)
		match f.move_dir:
			"up":
				hand_off = Vector2(5.0 * facing * s, (-20.0 - 14.0 * swing) * s)
				arm_ang = -1.45
			"down":
				hand_off = Vector2(8.0 * facing * s, (16.0 + 14.0 * swing) * s)
				arm_ang = 1.25
			"back":
				hand_off = Vector2((-14.0 - 18.0 * swing) * facing * s, 2.0 * s)
				arm_ang = PI - 0.15
			_:
				hand_off = Vector2((14.0 + 20.0 * swing) * facing * s, 2.0 * s)
				arm_ang = -0.15 + (prog - 0.5) * 1.4
	elif f.state == "grab":
		hand_off = Vector2(24.0 * facing * s, 2.0 * s)

	var hand_p := center + hand_off
	if weapon != "none":
		_draw_weapon(c, weapon, hand_p, facing, arm_ang, s, c2)
	c.draw_circle(hand_p, 5.5 * s, ink)
	c.draw_circle(hand_p, 3.8 * s, Color("ffe5c4") if c1.v < 0.4 else c1.lightened(0.22))

	# Active hitbox slash / punch arc! (Super communicable Melee feel!)
	if f.hitbox_active:
		var hb_p: Vector2 = pos + f.hitbox_off
		var hb_r: float = f.hitbox_rad
		var col := pcol.lightened(0.22)
		if f.hitbox_meteor:
			col = Color("ff6622")
		elif f.hitbox_sweet:
			col = Color("ffe855")
		col.a = 0.42
		c.draw_circle(hb_p, hb_r, col)
		c.draw_arc(hb_p, hb_r, 0.0, TAU, 18, Color(col.r, col.g, col.b, 0.92), 3.2)
		c.draw_arc(hb_p, hb_r * 0.62, 0.0, TAU, 14, Color(1.0, 1.0, 1.0, 0.72), 2.0)

	# Shine / Counter / Reflector hexagon glow
	if f.reflect_t > 0.0:
		var hex := _ellipse_pts(pos, 29.0 * s, 29.0 * s, 6)
		c.draw_colored_polygon(hex, Color(0.28, 0.82, 1.0, 0.32))
		c.draw_polyline(_ellipse_pts(pos, 29.0 * s, 29.0 * s, 6, true), Color("72f2ff"), 3.2)

	# Bubble Shield (shrinks as shield_hp depletes!)
	if f.state == "shield" and f.shield_hp > 0.0:
		var sr := lerpf(13.0, 34.0, clampf(f.shield_hp / 100.0, 0.0, 1.0)) * s
		var sc := Color(pcol.r, pcol.g, pcol.b, 0.32)
		c.draw_circle(pos, sr, sc)
		c.draw_arc(pos, sr, 0.0, TAU, 24, Color(pcol.r, pcol.g, pcol.b, 0.92), 3.0)
		c.draw_arc(pos + Vector2(-sr * 0.25, -sr * 0.25), sr * 0.35, -2.5, -0.7, 10, Color(1, 1, 1, 0.65), 2.4)

	# Dizzy stars after Shield Break!
	if f.state == "dizzy":
		for i in 3:
			var a: float = float(f.anim_t) * 5.2 + float(i) * TAU / 3.0
			var sp := head_p + Vector2(cos(a) * 16.0 * s, -15.0 * s + sin(a) * 4.5 * s)
			c.draw_circle(sp, 3.8 * s, Color("ffe844"))

	# Crisp Player Tag Chevron above head (e.g. P1 / CPU)
	var tag_p := pos + Vector2(0.0, -40.0 * s)
	var tri := PackedVector2Array([
		tag_p + Vector2(-8.0, -7.0),
		tag_p + Vector2(8.0, -7.0),
		tag_p + Vector2(0.0, 2.0),
	])
	c.draw_colored_polygon(tri, pcol)
	c.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("10131c"), 1.6)
	var font := ThemeDB.fallback_font
	if font != null:
		var lbl := ("P%d" % (f.slot + 1)) if not f.is_cpu else ("C%d" % (f.slot + 1))
		c.draw_string(font, tag_p + Vector2(-11.0, -10.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 11, Color("10131c"))
		c.draw_string(font, tag_p + Vector2(-12.0, -11.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 11, pcol.lightened(0.35))


static func draw_projectile(c: CanvasItem, p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	var r: float = float(p["rad"])
	var col: Color = p["col"]
	var kind: String = str(p["kind"])
	match kind:
		"laser":
			var vel: Vector2 = p["vel"]
			var dir := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
			c.draw_line(pos - dir * 20.0, pos + dir * 10.0, Color(col.r, col.g, col.b, 0.45), 9.0)
			c.draw_line(pos - dir * 18.0, pos + dir * 8.0, col, 4.5)
			c.draw_line(pos - dir * 12.0, pos + dir * 6.0, Color.WHITE, 2.0)
		"wave":
			c.draw_arc(pos, r * 1.1, -1.1, 1.1, 12, col, 6.0)
			c.draw_arc(pos, r * 0.85, -1.0, 1.0, 10, Color.WHITE, 2.8)
		"bomb":
			c.draw_circle(pos, r + 2.0, Color("141720"))
			c.draw_circle(pos, r, Color("2a3040"))
			c.draw_circle(pos + Vector2(0.0, -r * 0.8), 4.0, Color("ff9a2e"))
			c.draw_circle(pos + Vector2(0.0, -r * 0.8), 2.2, Color("fff2a0"))
		"thunder":
			c.draw_line(pos + Vector2(0.0, -280.0), pos, Color("64e8ff"), 16.0)
			c.draw_line(pos + Vector2(0.0, -280.0), pos, Color.WHITE, 7.0)
			c.draw_circle(pos, r * 1.25, Color(0.45, 0.92, 1.0, 0.6))
		_:
			c.draw_circle(pos, r + 3.0, Color(col.r, col.g, col.b, 0.35))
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
			var r: float = float(v.get("rad", 28.0)) * (0.45 + prog * 1.1)
			c.draw_arc(pos, r, 0.0, TAU, 16, Color(col.r, col.g, col.b, inv), 4.0 * inv + 1.0)
			for i in 6:
				var a := float(i) * TAU / 6.0 + float(v.get("seed", 0.0))
				var p0 := pos + Vector2(cos(a), sin(a)) * (r * 0.35)
				var p1 := pos + Vector2(cos(a), sin(a)) * (r * 1.35)
				c.draw_line(p0, p1, Color(1.0, 0.95, 0.72, inv), 3.2 * inv + 0.8)
		"smoke":
			var sr: float = float(v.get("rad", 10.0)) * (0.6 + prog * 0.9)
			c.draw_circle(pos, sr, Color(col.r, col.g, col.b, inv * 0.55))
		"ko":
			# Dramatic Melee blast-zone beam explosion!
			var dir: Vector2 = v.get("dir", Vector2.UP)
			var perp := Vector2(-dir.y, dir.x)
			var len_b := 480.0 * (0.35 + prog * 0.85)
			var w := 110.0 * inv
			var poly := PackedVector2Array([
				pos - perp * w * 0.4,
				pos + perp * w * 0.4,
				pos + dir * len_b + perp * w * 1.4,
				pos + dir * len_b - perp * w * 1.4,
			])
			c.draw_colored_polygon(poly, Color(col.r, col.g, col.b, inv * 0.55))
			var poly_in := PackedVector2Array([
				pos - perp * w * 0.2,
				pos + perp * w * 0.2,
				pos + dir * len_b * 0.85 + perp * w * 0.65,
				pos + dir * len_b * 0.85 - perp * w * 0.65,
			])
			c.draw_colored_polygon(poly_in, Color(1.0, 1.0, 1.0, inv * 0.85))
			c.draw_circle(pos, 85.0 * (0.3 + prog), Color(col.r, col.g, col.b, inv * 0.7))
		"ring":
			var rr: float = float(v.get("rad", 24.0)) * (0.5 + prog * 1.3)
			c.draw_arc(pos, rr, 0.0, TAU, 18, Color(col.r, col.g, col.b, inv * 0.85), 3.0 * inv + 1.0)
		"text":
			var font := ThemeDB.fallback_font
			if font != null:
				var txt: String = str(v.get("txt", ""))
				var tp := pos + Vector2(0.0, -34.0 * prog)
				c.draw_string(font, tp + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, Color(0, 0, 0, inv))
				c.draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, Color(col.r, col.g, col.b, inv))


static func _ellipse_pts(center: Vector2, rx: float, ry: float, segs: int, close: bool = false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := segs + (1 if close else 0)
	for i in n:
		var a := float(i % segs) * TAU / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
