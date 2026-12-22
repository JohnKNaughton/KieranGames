extends RefCounted
## Trivia Murder Party 0: the cast. Sixteen original, slightly spooky
## cartoon characters drawn with draw_* calls (no assets). Each has an idle
## wiggle plus a HAPPY and a SCARED reaction.
##   const CAST := preload("res://scripts/tmp0_cast.gd")
##   CAST.draw(canvas_item, id, transform, Game.now(), CAST.HAPPY, seconds_since_reaction)
## A character is drawn around (0, 0), roughly 130 x 140 units, feet at y = 60.

const IDLE := 0
const HAPPY := 1
const SCARED := 2

const INK := Color("3b2f47")
const FEET := 60.0

## id is the index. "col" tints the pastel lobby tile; "fly" = floats (no feet on the ground).
const CAST := [
	{"name": "Boo-Hoo", "blurb": "A ghost who is scared of everyone. Including you.", "col": "dfd8fc", "fly": true},
	{"name": "Wick", "blurb": "Burns the midnight oil. And, slowly, himself.", "col": "fce6a6", "fly": false},
	{"name": "Gourdon", "blurb": "Smiles with his whole face. He is all face.", "col": "fbc59f", "fly": false},
	{"name": "Flapjack", "blurb": "Hangs around upside down. Mostly at breakfast.", "col": "d5c4f4", "fly": true},
	{"name": "Rattles", "blurb": "Nine lives. Zero fur. Still purrs.", "col": "cdd2e8", "fly": false},
	{"name": "Wrappy", "blurb": "All wrapped up in his own little world.", "col": "f1e3c4", "fly": false},
	{"name": "Gloop", "blurb": "Leaves a trail everywhere. Apologises for it.", "col": "b8ecc0", "fly": false},
	{"name": "Purl", "blurb": "Eight legs. Knits eight scarves. Wears one.", "col": "fac3d7", "fly": false},
	{"name": "Hootsworth", "blurb": "Keeps asking who. Never finds out.", "col": "ebd1b4", "fly": false},
	{"name": "Count Nibbles", "blurb": "Only drinks tomato juice. Mostly.", "col": "f5b8c5", "fly": false},
	{"name": "Bubbles", "blurb": "Always brewing something. Usually soup.", "col": "aee8d3", "fly": false},
	{"name": "Morel", "blurb": "A fun guy to be with.", "col": "f7b7b2", "fly": false},
	{"name": "Patches", "blurb": "Sewn together from leftover hugs.", "col": "b9dcf7", "fly": false},
	{"name": "Caw-lin", "blurb": "Collects shiny things and terrible puns.", "col": "c3cce8", "fly": false},
	{"name": "Peepers", "blurb": "Sees everything. Says nothing. Blinks a lot.", "col": "aee8ea", "fly": true},
	{"name": "Drizzle", "blurb": "Brings the gloom. Also brings snacks.", "col": "d7e2f2", "fly": true},
]


static func count() -> int:
	return CAST.size()


static func cast_name(id: int) -> String:
	return str(CAST[id]["name"])


static func blurb(id: int) -> String:
	return str(CAST[id]["blurb"])


static func col(id: int) -> Color:
	return Color(str(CAST[id]["col"]))


## Draws character `id` with `base` as its placement (position, scale).
## `mood_t` = seconds since the mood started (the hop / jump settles).
## Leaves the canvas transform set to `base`.
static func draw(ci: CanvasItem, id: int, base: Transform2D, t: float, mood: int = IDLE, mood_t: float = 0.0) -> void:
	var ph := id * 1.37
	var fly: bool = CAST[id]["fly"]
	var off := Vector2(0, sin(t * 2.2 + ph) * (6.0 if fly else 1.5))
	if fly:
		off.y -= 10.0
	var sq := sin(t * 4.4 + ph) * 0.025
	var sc := Vector2(1.0 + sq, 1.0 - sq)
	var rot := sin(t * 1.7 + ph) * 0.035
	if mood == HAPPY:
		var k := maxf(0.0, 1.0 - mood_t / 1.6)
		off.y -= absf(sin(mood_t * 9.0)) * 22.0 * (0.35 + 0.65 * k)
		var s := sin(mood_t * 18.0) * 0.06 * k
		sc = Vector2(1.0 - s, 1.0 + s)
		rot = sin(mood_t * 9.0) * 0.08
	elif mood == SCARED:
		off.x += sin(t * 57.0) * 3.0
		var k2 := maxf(0.0, 1.0 - mood_t / 0.35)
		off.y -= k2 * 16.0   # a startled jump, then trembling
		sc = Vector2(0.95, 1.06)
		rot = 0.0
	# ground shadow (stays put while the body hops)
	ci.draw_set_transform_matrix(base)
	var lift := clampf(-off.y / 60.0, 0.0, 0.6)
	var sh := _ell(Vector2(0, FEET + 4), 46.0 * (1.0 - lift * 0.6), 9.0 * (1.0 - lift * 0.6), 20)
	ci.draw_colored_polygon(sh, Color(0.23, 0.18, 0.28, 0.14))
	ci.draw_set_transform_matrix(base * Transform2D(rot, sc, 0.0, off + Vector2(0, FEET)) * Transform2D(0.0, Vector2.ONE, 0.0, Vector2(0, -FEET)))
	match id:
		0: _ghost(ci, t, mood, ph)
		1: _candle(ci, t, mood, ph)
		2: _pumpkin(ci, t, mood, ph)
		3: _bat(ci, t, mood, ph)
		4: _cat(ci, t, mood, ph)
		5: _mummy(ci, t, mood, ph)
		6: _slime(ci, t, mood, ph)
		7: _spider(ci, t, mood, ph)
		8: _owl(ci, t, mood, ph)
		9: _vamp(ci, t, mood, ph)
		10: _cauldron(ci, t, mood, ph)
		11: _mushroom(ci, t, mood, ph)
		12: _doll(ci, t, mood, ph)
		13: _crow(ci, t, mood, ph)
		14: _eyeball(ci, t, mood, ph)
		_: _cloud(ci, t, mood, ph)
	ci.draw_set_transform_matrix(base)


# ------------------------------------------------------------------ shared bits

static func _ell(c: Vector2, rx: float, ry: float, n: int = 28, a0: float = 0.0, a1: float = TAU) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var full := is_equal_approx(a1 - a0, TAU)
	var m := n if full else n + 1
	for k in m:
		var a := a0 + (a1 - a0) * k / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Filled shape with an ink outline.
static func _fill(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float = 5.0) -> void:
	ci.draw_colored_polygon(pts, c)
	var ring := pts.duplicate()
	ring.append(pts[0])
	ci.draw_polyline(ring, INK, w, true)


static func _disc(ci: CanvasItem, c: Vector2, r: float, fill: Color, w: float = 5.0) -> void:
	ci.draw_circle(c, r, fill)
	ci.draw_arc(c, r, 0.0, TAU, 32, INK, w, true)


static func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, fill: Color, w: float = 5.0) -> void:
	_fill(ci, _ell(c, rx, ry), fill, w)


## Eyes: idle (with blinks and a little look-around), happy ^ ^, scared O O.
static func _eyes(ci: CanvasItem, c: Vector2, gap: float, r: float, mood: int, t: float, ph: float) -> void:
	var blink := fposmod(t * 0.9 + ph, 4.3) < 0.13
	var look := Vector2(sin(t * 0.7 + ph) * r * 0.18, 0)
	for s: float in [-1.0, 1.0]:
		var e := c + Vector2(gap * s, 0)
		if mood == HAPPY:
			ci.draw_arc(e + Vector2(0, r * 0.35), r * 0.8, PI * 1.12, PI * 1.88, 10, INK, 5.0, true)
		elif mood == SCARED:
			_disc(ci, e, r * 1.25, Color.WHITE, 4.0)
			ci.draw_circle(e + Vector2(sin(t * 40.0) * 1.5, 0), r * 0.28, INK)
		elif blink:
			ci.draw_line(e + Vector2(-r * 0.8, 0), e + Vector2(r * 0.8, 0), INK, 5.0, true)
		else:
			_disc(ci, e, r, Color.WHITE, 4.0)
			ci.draw_circle(e + look, r * 0.56, INK)
			ci.draw_circle(e + look + Vector2(-r * 0.2, -r * 0.24), r * 0.2, Color.WHITE)


## Mouth: idle smile, happy open grin, scared wobble.
static func _mouth(ci: CanvasItem, c: Vector2, w: float, mood: int, t: float) -> void:
	if mood == HAPPY:
		var m := _ell(c, w, w * 0.9, 14, 0.0, PI)
		ci.draw_colored_polygon(m, Color("7a1f3d"))
		ci.draw_colored_polygon(_ell(c + Vector2(0, w * 0.55), w * 0.5, w * 0.3, 10, PI, TAU), Color("ff7f9e"))
		var ring := m.duplicate()
		ring.append(m[0])
		ci.draw_polyline(ring, INK, 4.0, true)
	elif mood == SCARED:
		var pts := PackedVector2Array()
		for k in 7:
			pts.append(c + Vector2(-w + w * 2.0 * k / 6.0, (3.0 if k % 2 == 0 else -3.0) + sin(t * 30.0 + k) * 1.0))
		ci.draw_polyline(pts, INK, 4.0, true)
	else:
		ci.draw_arc(c + Vector2(0, -w * 0.4), w * 0.75, 0.35, PI - 0.35, 10, INK, 4.5, true)


static func _blush(ci: CanvasItem, c: Vector2, gap: float, r: float = 7.0) -> void:
	for s: float in [-1.0, 1.0]:
		ci.draw_colored_polygon(_ell(c + Vector2(gap * s, 0), r * 1.3, r * 0.8, 12), Color(1.0, 0.45, 0.55, 0.45))


## A scalloped wing, mirrored by `s` (-1 left, 1 right); f = flap (0..1).
static func _wing(ci: CanvasItem, root: Vector2, s: float, f: float, sz: float, c: Color) -> void:
	var up := -0.2 - 0.6 * f
	var pts := PackedVector2Array([root, root + Vector2(s * 0.55, up * 0.9) * sz, root + Vector2(s * 1.0, up * 0.45) * sz,
		root + Vector2(s * 0.88, 0.25) * sz, root + Vector2(s * 0.62, 0.12) * sz, root + Vector2(s * 0.42, 0.34) * sz,
		root + Vector2(s * 0.2, 0.22) * sz])
	_fill(ci, pts, c, 4.0)


static func _sweat(ci: CanvasItem, p: Vector2, t: float) -> void:
	var y := fposmod(t * 0.8, 1.0) * 10.0
	var d := p + Vector2(0, y)
	var pts := PackedVector2Array([d + Vector2(0, -9), d + Vector2(5, 1), d + Vector2(0, 6), d + Vector2(-5, 1)])
	ci.draw_colored_polygon(pts, Color("8fd8ff"))
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, 2.5, true)


static func _sparkles(ci: CanvasItem, c: Vector2, t: float, mood: int) -> void:
	if mood != HAPPY:
		return
	for k in 3:
		var a := t * 1.5 + k * TAU / 3.0
		var p := c + Vector2(cos(a) * 70.0, sin(a) * 30.0 - 40.0)
		var r := 7.0 + sin(t * 8.0 + k) * 2.0
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.6), p + Vector2(r * 0.4, 0), p + Vector2(0, r * 1.6), p + Vector2(-r * 0.4, 0)]), Color("fff3a0"))
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.6, 0), p + Vector2(0, r * 0.4), p + Vector2(r * 1.6, 0), p + Vector2(0, -r * 0.4)]), Color("fff3a0"))


# ------------------------------------------------------------------ the cast

static func _ghost(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var body := Color("f4f1ff")
	var pts := _ell(Vector2(0, -14), 46, 46, 16, PI, TAU)
	# wavy hem, right to left
	for k in 13:
		var x := 46.0 - 92.0 * k / 12.0
		pts.append(Vector2(x, 50.0 + sin(k * PI / 2.0 + t * 5.0) * 6.0))
	_fill(ci, pts, body)
	# little arms, flapping nervously
	var fl := sin(t * (14.0 if mood == SCARED else 5.0)) * 6.0
	for s: float in [-1.0, 1.0]:
		_fill(ci, _ell(Vector2(s * 50, 6 + fl * s), 12, 8, 12), body, 4.0)
	_eyes(ci, Vector2(0, -16), 16, 10, mood, t, ph)
	if mood != HAPPY:   # worried brows
		for s: float in [-1.0, 1.0]:
			ci.draw_line(Vector2(s * 8, -36), Vector2(s * 24, -32 + (4.0 if mood == SCARED else 0.0)), INK, 4.0, true)
	_mouth(ci, Vector2(0, 8), 9, mood, t)
	_blush(ci, Vector2(0, 4), 30, 6)
	if mood != HAPPY:
		_sweat(ci, Vector2(38, -42), t)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _candle(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	_oval(ci, Vector2(0, 56), 50, 10, Color("b98a52"), 4.0)   # saucer
	_fill(ci, PackedVector2Array([Vector2(-32, -20), Vector2(32, -20), Vector2(32, 54), Vector2(-32, 54)]), Color("fff0c8"))
	# wax drips over the rim
	_fill(ci, PackedVector2Array([Vector2(-35, -24), Vector2(35, -24), Vector2(35, -6), Vector2(26, -6), Vector2(25, 14), Vector2(20, 19),
		Vector2(15, 14), Vector2(14, -6), Vector2(-6, -6), Vector2(-7, 5), Vector2(-11, 9), Vector2(-15, 5), Vector2(-16, -6), Vector2(-35, -6)]), Color("fffaf0"), 4.0)
	ci.draw_line(Vector2(0, -24), Vector2(0, -36), INK, 4.0)
	# flame: grows when happy, shrinks and leans when scared
	var big := 1.5 if mood == HAPPY else (0.6 if mood == SCARED else 1.0)
	var lean := sin(t * 3.0 + ph) * 3.0 + (9.0 if mood == SCARED else 0.0)
	var top := Vector2(lean, -36.0 - 30.0 * big + sin(t * 13.0) * 3.0)
	var fl := PackedVector2Array()
	for k in 13:
		var a := PI * k / 12.0
		fl.append(Vector2(-cos(a) * 12.0 * big, -36.0 + sin(a) * 8.0 * big - 8.0 * big))
	var flame := PackedVector2Array([top])
	flame.append_array(fl)
	_fill(ci, flame, Color("ff9a2e"), 4.0)
	var inner := PackedVector2Array()
	for p in flame:
		inner.append(Vector2(0, -40.0 * big) + (p - Vector2(0, -40.0 * big)) * 0.5 + Vector2(0, 2))
	ci.draw_colored_polygon(inner, Color("ffe066"))
	_eyes(ci, Vector2(0, 14), 13, 8, mood, t, ph)
	_mouth(ci, Vector2(0, 32), 7, mood, t)
	_blush(ci, Vector2(0, 28), 22, 5)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _pumpkin(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var o := Color("ff8a2b")
	ci.draw_line(Vector2(0, -36), Vector2(4, -58), INK, 13.0)
	ci.draw_line(Vector2(0, -36), Vector2(4, -58), Color("6b8a2e"), 7.0)
	for x: float in [-26.0, 26.0]:
		_oval(ci, Vector2(x, 14), 32, 44, o.darkened(0.12))
	_oval(ci, Vector2(0, 14), 34, 46, o)
	# curly vine
	ci.draw_arc(Vector2(16, -50), 8, PI * 0.8, PI * 2.4, 12, Color("6b8a2e"), 4.0, true)
	_eyes(ci, Vector2(0, 4), 18, 10, mood, t, ph)
	_mouth(ci, Vector2(0, 28), 11, mood, t)
	_blush(ci, Vector2(0, 24), 36, 6)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _bat(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var c := Color("7b5cc4")
	var f := 0.5 + 0.5 * sin(t * (16.0 if mood != IDLE else 8.0) + ph)
	for s: float in [-1.0, 1.0]:
		_wing(ci, Vector2(s * 22, 0), s, f, 70.0, c.darkened(0.25))
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(s * 12, -26), Vector2(s * 28, -58), Vector2(s * 32, -20)]), c, 4.0)
	_disc(ci, Vector2(0, -2), 36, c)
	_oval(ci, Vector2(0, 14), 20, 14, Color("b79ef0"), 0.0)
	_eyes(ci, Vector2(0, -10), 14, 9, mood, t, ph)
	_mouth(ci, Vector2(0, 8), 8, mood, t)
	if mood != HAPPY:
		for s: float in [-1.0, 1.0]:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(s * 3, 10), Vector2(s * 9, 10), Vector2(s * 6, 18)]), Color.WHITE)
	_blush(ci, Vector2(0, 4), 24, 5)
	for s: float in [-1.0, 1.0]:   # tiny feet
		ci.draw_line(Vector2(s * 8, 34), Vector2(s * 10, 44), INK, 4.0)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _cat(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var fur := Color("34344a")
	var bone := Color("f4f1e8")
	# tail (wags; straight up when scared)
	var tail := PackedVector2Array()
	for k in 9:
		var u := k / 8.0
		var wag := sin(t * 3.0 + ph + u * 2.0) * 14.0 * u
		tail.append(Vector2(30 + u * 22.0 + wag, 42.0 - u * (70.0 if mood == SCARED else 50.0)))
	ci.draw_polyline(tail, INK, 14.0, true)
	ci.draw_polyline(tail, fur, 7.0, true)
	for k in 4:   # tail bones
		ci.draw_circle(tail[2 + k * 2], 2.5, bone)
	_oval(ci, Vector2(0, 30), 32, 28, fur)
	ci.draw_line(Vector2(0, 12), Vector2(0, 48), bone, 4.0)   # spine and ribs
	for k in 3:
		var w := 15.0 - k * 3.0
		ci.draw_line(Vector2(-w, 20 + k * 9), Vector2(w, 20 + k * 9), bone, 3.5, true)
	for s: float in [-1.0, 1.0]:   # paws
		_oval(ci, Vector2(s * 16, 56), 11, 6, bone, 3.0)
	# head + ears
	var ear := 8.0 if mood == SCARED else 0.0
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(s * 12, -40), Vector2(s * (36 + ear), -66 - ear), Vector2(s * 36, -26)]), fur, 4.0)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(s * 20, -40), Vector2(s * (33 + ear), -58 - ear), Vector2(s * 32, -32)]), Color("ff9fb8"))
	_disc(ci, Vector2(0, -18), 36, fur)
	# skull mask
	_oval(ci, Vector2(0, -16), 28, 24, bone, 3.0)
	_eyes(ci, Vector2(0, -20), 12, 8, mood, t, ph)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-4, -6), Vector2(4, -6), Vector2(0, -1)]), INK)
	_mouth(ci, Vector2(0, 4), 7, mood, t)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			ci.draw_line(Vector2(s * 26, -4 + k * 7), Vector2(s * 44, -8 + k * 10), bone, 2.5, true)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _mummy(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var wrap := Color("e8dcc0")
	var line := Color("b8a47e")
	# loose bandage end, fluttering
	var tail := PackedVector2Array()
	for k in 7:
		var u := k / 6.0
		tail.append(Vector2(36 + u * 30.0, 10.0 + u * 14.0 + sin(t * 6.0 + u * 4.0) * 6.0 * u))
	ci.draw_polyline(tail, INK, 13.0, true)
	ci.draw_polyline(tail, wrap, 7.0, true)
	var reach := 8.0 if mood == SCARED else 0.0
	for s: float in [-1.0, 1.0]:   # stubby arms forward
		_oval(ci, Vector2(s * (44 + reach), 14 - reach), 13, 10, wrap, 4.0)
	_oval(ci, Vector2(0, 6), 42, 54, wrap)
	for k in 7:
		var y := -38.0 + k * 13.0
		if absf(y + 14.0) < 8.0:
			continue   # leave the eye gap
		var dy := (y - 6.0) / 54.0
		var ext := 42.0 * sqrt(maxf(0.0, 1.0 - dy * dy)) - 3.0
		ci.draw_line(Vector2(-ext, y + 3), Vector2(ext, y - 3), line, 3.0, true)
	ci.draw_rect(Rect2(-33, -24, 66, 20), Color("3a2c22"))
	_eyes(ci, Vector2(0, -14), 13, 8, mood, t, ph)
	_mouth(ci, Vector2(0, 14), 8, mood, t)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _slime(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var g := Color("6fdc6a")
	var pts := PackedVector2Array()
	var wob := 3.0 if mood == IDLE else 6.0
	for k in 32:
		var a := PI + PI * k / 31.0
		var r := 52.0 + sin(a * 3.0 + t * 4.0 + ph) * wob
		pts.append(Vector2(cos(a) * r, 34.0 + sin(a) * r * 1.05))
	# flat-ish bottom with two drips
	pts.append(Vector2(56, 56))
	pts.append(Vector2(30, 58))
	pts.append(Vector2(24, 66 + sin(t * 2.0) * 3.0))
	pts.append(Vector2(18, 58))
	pts.append(Vector2(-20, 58))
	pts.append(Vector2(-26, 64 + sin(t * 2.0 + 1.0) * 3.0))
	pts.append(Vector2(-32, 58))
	pts.append(Vector2(-56, 56))
	_fill(ci, pts, g)
	ci.draw_colored_polygon(_ell(Vector2(-22, -2), 10, 6, 12), Color(1, 1, 1, 0.7))
	_eyes(ci, Vector2(0, 10), 15, 10, mood, t, ph)
	_mouth(ci, Vector2(0, 32), 9, mood, t)
	_blush(ci, Vector2(0, 26), 32, 6)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _spider(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var c := Color("3d3554")
	var fast := 14.0 if mood == SCARED else 4.0
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var a := 0.5 - k * 0.42
			var knee := Vector2(s * (40 + k * 2), -8.0 + k * 10.0 - 22.0 * cos(a) + sin(t * fast + k + ph) * 3.0)
			var foot := Vector2(s * (58 - k * 4), 30.0 + k * 9.0)
			ci.draw_polyline(PackedVector2Array([Vector2(s * 18, 6 + k * 6), knee, foot]), INK, 7.0, true)
			ci.draw_polyline(PackedVector2Array([Vector2(s * 18, 6 + k * 6), knee, foot]), c.lightened(0.25), 3.0, true)
	_disc(ci, Vector2(0, 8), 38, c)
	# knitted scarf: a band low on the body, one end hanging down
	var scarf := Color("ff7fb0")
	_fill(ci, PackedVector2Array([Vector2(-30, 30), Vector2(30, 30), Vector2(24, 42), Vector2(-24, 42)]), scarf, 4.0)
	for k in 5:
		ci.draw_line(Vector2(-18 + k * 9, 33), Vector2(-15 + k * 9, 39), scarf.darkened(0.25), 2.5, true)
	_fill(ci, PackedVector2Array([Vector2(14, 36), Vector2(26, 36), Vector2(30 + sin(t * 3.0) * 3.0, 62), Vector2(18, 62)]), scarf, 4.0)
	ci.draw_line(Vector2(18, 58), Vector2(30, 58), scarf.darkened(0.25), 3.0)
	for s: float in [-1.0, 1.0]:   # four little extra eyes
		for k in 2:
			_disc(ci, Vector2(s * (8 + k * 12), -22 - k * 3), 4, Color.WHITE, 2.5)
	_eyes(ci, Vector2(0, -4), 13, 9, mood, t, ph)
	_mouth(ci, Vector2(0, 12), 6, mood, t)
	_blush(ci, Vector2(0, 8), 26, 5)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _owl(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var b := Color("a7774a")
	var flap := 0.4 if mood == HAPPY else 0.0
	for s: float in [-1.0, 1.0]:
		_fill(ci, _ell(Vector2(s * 40, 14 - flap * 20.0 * absf(sin(t * 12.0))), 14, 30, 16), b.darkened(0.2), 4.0)
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(s * 14, -44), Vector2(s * 34, -66), Vector2(s * 36, -36)]), b, 4.0)
	_oval(ci, Vector2(0, 6), 40, 52, b)
	_oval(ci, Vector2(0, 24), 26, 30, Color("f1d9b0"), 0.0)
	for k in 3:   # chest feathers
		ci.draw_arc(Vector2(-10 + k * 10, 22 + (k % 2) * 8), 5, 0.2, PI - 0.2, 6, b, 2.5)
	for s: float in [-1.0, 1.0]:
		_disc(ci, Vector2(s * 17, -16), 17, Color("ffd23f"), 4.0)
	_eyes(ci, Vector2(0, -16), 17, 11, mood, t, ph)
	_fill(ci, PackedVector2Array([Vector2(-6, -4), Vector2(6, -4), Vector2(0, 8)]), Color("ff9a2e"), 3.0)
	if mood == HAPPY:
		_mouth(ci, Vector2(0, 14), 6, mood, t)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			ci.draw_line(Vector2(s * 12, 56), Vector2(s * 12 + (k - 1) * 6, 62), Color("ff9a2e"), 4.0)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _vamp(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var skin := Color("e9e0f7")
	# cape (spreads when scared)
	var sp := 14.0 if mood == SCARED else sin(t * 2.0 + ph) * 3.0
	_fill(ci, PackedVector2Array([Vector2(-26, -6), Vector2(26, -6), Vector2(48 + sp, 58), Vector2(0, 50), Vector2(-48 - sp, 58)]), Color("2a1f3d"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-18, 0), Vector2(18, 0), Vector2(36 + sp, 52), Vector2(0, 46), Vector2(-36 - sp, 52)]), Color("b3203b"))
	_fill(ci, PackedVector2Array([Vector2(-16, 0), Vector2(16, 0), Vector2(14, 50), Vector2(-14, 50)]), Color("2a1f3d"), 4.0)
	# collar points
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(s * 10, -4), Vector2(s * 42, -30), Vector2(s * 34, 6)]), Color("2a1f3d"), 4.0)
	_disc(ci, Vector2(0, -24), 34, skin)
	# widow's peak hair
	_fill(ci, PackedVector2Array([Vector2(-34, -28), Vector2(-30, -48), Vector2(-14, -58), Vector2(14, -58), Vector2(30, -48), Vector2(34, -28), Vector2(18, -44), Vector2(0, -34), Vector2(-18, -44)]), Color("1d1a2b"), 4.0)
	_eyes(ci, Vector2(0, -22), 13, 8, mood, t, ph)
	_mouth(ci, Vector2(0, -6), 8, mood, t)
	if mood != SCARED:
		for s: float in [-1.0, 1.0]:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(s * 3, -6 if mood == IDLE else -5), Vector2(s * 9, -6 if mood == IDLE else -5), Vector2(s * 6, 2)]), Color.WHITE)
	_blush(ci, Vector2(0, -10), 22, 5)
	# bow tie
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(0, 10), Vector2(s * 12, 4), Vector2(s * 12, 16)]), Color("ff3b5c"), 3.0)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _cauldron(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var pot := Color("2d2b36")
	for s: float in [-1.0, 0.0, 1.0]:
		ci.draw_line(Vector2(s * 26, 44), Vector2(s * 32, 60), INK, 8.0)
	var body := _ell(Vector2(0, 20), 50, 40, 24, -0.3, PI + 0.3)
	_fill(ci, body, pot)
	_oval(ci, Vector2(0, -12), 54, 12, pot.lightened(0.15))
	var brew := Color("8df57a") if mood != SCARED else Color("ff7fb0")
	_oval(ci, Vector2(0, -12), 44, 7, brew, 0.0)
	# bubbles rise and pop (boil over when happy)
	var n := 5 if mood == HAPPY else 3
	for k in n:
		var u := fposmod(t * 0.7 + k * 0.37 + ph, 1.0)
		var bx := sin(k * 2.3) * 26.0
		_disc(ci, Vector2(bx, -14.0 - u * 56.0), 4.0 + 5.0 * u, Color(brew, 1.0 - u * 0.6), 2.5)
	# eyes need white so they read on the dark pot
	_eyes(ci, Vector2(0, 14), 15, 10, mood, t, ph)
	_mouth(ci, Vector2(0, 36), 8, mood, t)
	_blush(ci, Vector2(0, 30), 30, 6)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _mushroom(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var stem := Color("f6ecd8")
	_fill(ci, PackedVector2Array([Vector2(-24, -6), Vector2(24, -6), Vector2(28, 56), Vector2(-28, 56)]), stem)
	var lift := 8.0 if mood == SCARED else (absf(sin(t * 8.0)) * 4.0 if mood == HAPPY else 0.0)
	var cap := _ell(Vector2(0, -4 - lift), 60, 50, 20, PI, TAU)
	cap.append(Vector2(40, 4 - lift))
	cap.append(Vector2(-40, 4 - lift))
	_fill(ci, cap, Color("e2483c"))
	for d: Vector3 in [Vector3(-30, -24, 9), Vector3(8, -40, 11), Vector3(34, -18, 7), Vector3(-6, -14, 6)]:
		ci.draw_circle(Vector2(d.x, d.y - lift), d.z, Color.WHITE)
	_eyes(ci, Vector2(0, 20), 12, 8, mood, t, ph)
	_mouth(ci, Vector2(0, 38), 7, mood, t)
	_blush(ci, Vector2(0, 34), 20, 5)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _doll(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var skin := Color("ffd8b8")
	var dress := Color("6aa0e8")
	for s: float in [-1.0, 1.0]:   # legs
		ci.draw_line(Vector2(s * 12, 44), Vector2(s * 14, 58), INK, 9.0)
	_fill(ci, PackedVector2Array([Vector2(-18, 6), Vector2(18, 6), Vector2(36, 48), Vector2(-36, 48)]), dress)
	_fill(ci, PackedVector2Array([Vector2(4, 22), Vector2(22, 22), Vector2(24, 40), Vector2(6, 40)]), Color("ffd23f"), 3.0)
	for k in 3:   # stitches on the patch
		ci.draw_line(Vector2(8 + k * 6, 19), Vector2(8 + k * 6, 25), INK, 2.0)
	var wave := sin(t * 3.0 + ph) * 8.0 if mood != SCARED else 0.0
	for s: float in [-1.0, 1.0]:   # arms
		ci.draw_line(Vector2(s * 18, 14), Vector2(s * 36, 24 - (wave if s > 0 else 0.0) - (18.0 if mood == SCARED else 0.0)), INK, 9.0)
		ci.draw_line(Vector2(s * 18, 14), Vector2(s * 36, 24 - (wave if s > 0 else 0.0) - (18.0 if mood == SCARED else 0.0)), skin, 4.0)
	# yarn hair
	for k in 9:
		var a := PI + PI * k / 8.0
		_disc(ci, Vector2(0, -22) + Vector2(cos(a) * 36.0, sin(a) * 34.0), 10, Color("ff6f3c"), 3.0)
	_disc(ci, Vector2(0, -20), 32, skin)
	for s: float in [-1.0, 1.0]:   # pigtails
		_disc(ci, Vector2(s * 40, -6 + sin(t * 2.0 + s) * 2.0), 9, Color("ff6f3c"), 3.0)
	if mood == IDLE:   # button eyes
		for s: float in [-1.0, 1.0]:
			var e := Vector2(s * 12, -24)
			_disc(ci, e, 8, Color("3a2c5c"), 3.0)
			for q: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
				ci.draw_circle(e + q, 1.3, Color.WHITE)
	else:
		_eyes(ci, Vector2(0, -24), 12, 8, mood, t, ph)
	if mood == IDLE:   # stitched smile
		ci.draw_arc(Vector2(0, -12), 10, 0.4, PI - 0.4, 10, INK, 3.0)
		for k in 4:
			var a2 := 0.6 + k * 0.62
			var p := Vector2(0, -12) + Vector2(cos(a2), sin(a2)) * 10.0
			ci.draw_line(p + Vector2(0, -3), p + Vector2(0, 3), INK, 2.0)
	else:
		_mouth(ci, Vector2(0, -8), 7, mood, t)
	_blush(ci, Vector2(0, -12), 22, 5)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _crow(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var c := Color("2b2d42")
	# tail feathers
	for k in 3:
		_fill(ci, PackedVector2Array([Vector2(-20, 34), Vector2(-52 - k * 4, 30 + k * 10), Vector2(-48 - k * 4, 40 + k * 10), Vector2(-16, 44)]), c.lightened(0.1), 3.0)
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * 10, 46), Vector2(s * 12, 60), Color("ff9a2e"), 5.0)
	_oval(ci, Vector2(0, 18), 36, 36, c)
	var flap := absf(sin(t * 14.0)) * 18.0 if mood == HAPPY else (24.0 if mood == SCARED else 0.0)
	_fill(ci, PackedVector2Array([Vector2(-4, 4), Vector2(30, 8 - flap), Vector2(26, 34), Vector2(0, 36)]), c.lightened(0.18), 4.0)
	_disc(ci, Vector2(0, -26), 30, c)
	# head tuft
	for k in 3:
		ci.draw_line(Vector2(-4 + k * 5, -54), Vector2(-8 + k * 8, -70), INK, 4.0)
	# beak (opens when not idle)
	var open := 5.0 if mood != IDLE else 0.0
	_fill(ci, PackedVector2Array([Vector2(14, -24), Vector2(46, -18 - open * 0.3), Vector2(14, -14)]), Color("ff9a2e"), 3.0)
	if open > 0.0:
		_fill(ci, PackedVector2Array([Vector2(14, -12), Vector2(38, -8 + open), Vector2(14, -6)]), Color("ff9a2e"), 3.0)
	_eyes(ci, Vector2(-4, -32), 11, 8, mood, t, ph)
	# a shiny coin, held in the feet
	_disc(ci, Vector2(22, 56), 7, Color("ffd23f"), 3.0)
	ci.draw_circle(Vector2(20, 54), 2.0, Color.WHITE)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _eyeball(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var f := 0.5 + 0.5 * sin(t * (16.0 if mood != IDLE else 9.0) + ph)
	for s: float in [-1.0, 1.0]:
		_wing(ci, Vector2(s * 36, -2), s, f, 46.0, Color("3a2c5c"))
	_disc(ci, Vector2(0, 0), 44, Color("fbf7f2"))
	for k in 4:   # veins
		var a := 0.4 + k * 1.5
		var p0 := Vector2(cos(a), sin(a)) * 42.0
		ci.draw_polyline(PackedVector2Array([p0, p0 * 0.78 + Vector2(4, 2), p0 * 0.62]), Color(0.9, 0.3, 0.35, 0.7), 2.0, true)
	var look := Vector2(sin(t * 0.9 + ph) * 12.0, cos(t * 0.6 + ph) * 5.0)
	var iris := 20.0
	var pupil := 10.0
	if mood == SCARED:
		look = Vector2(sin(t * 40.0) * 2.0, 0)
		iris = 15.0
		pupil = 4.0
	elif mood == HAPPY:
		look = Vector2(0, -4)
	_disc(ci, look, iris, Color("3fc4c4"), 3.0)
	ci.draw_circle(look, pupil, INK)
	ci.draw_circle(look + Vector2(-6, -7), 5, Color.WHITE)
	var lid := Color("c9a2d8")
	var blink := fposmod(t * 0.9 + ph, 3.7) < 0.14 and mood == IDLE
	if blink:
		_fill(ci, _ell(Vector2.ZERO, 44, 44, 20, PI, TAU), lid, 4.0)
		ci.draw_rect(Rect2(-44, -2, 88, 4), lid)
	elif mood == HAPPY:   # a smiling lower lid
		var lower := _ell(Vector2(0, 0), 44, 44, 16, 0.0, PI)
		lower.append(Vector2(-30, 20))
		lower.append(Vector2(0, 14))
		lower.append(Vector2(30, 20))
		_fill(ci, lower, lid, 4.0)
	ci.draw_arc(Vector2.ZERO, 44, 0.0, TAU, 32, INK, 5.0, true)
	_sparkles(ci, Vector2.ZERO, t, mood)


static func _cloud(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var c := Color("a9b4c8") if mood != SCARED else Color("8d97ab")
	# rain (heavier when scared); a rainbow when happy
	var drops := 7 if mood == SCARED else 4
	for k in drops:
		var u := fposmod(t * (1.6 if mood == SCARED else 0.9) + k * 0.29, 1.0)
		var x := -36.0 + 72.0 * k / maxf(1.0, drops - 1.0)
		var d := Vector2(x, 26.0 + u * 34.0)
		ci.draw_line(d, d + Vector2(-2, 8), Color(0.45, 0.7, 1.0, 1.0 - u), 4.0, true)
	if mood == HAPPY:
		var rc: Array = [Color("ff5c6c"), Color("ffd23f"), Color("6fdc6a"), Color("5b8def")]
		for k in 4:
			ci.draw_arc(Vector2(0, 40), 70.0 - k * 7.0, PI * 1.05, PI * 1.95, 24, rc[k], 7.0, true)
	var bumps: Array = [Vector3(-34, 8, 24), Vector3(-12, -14, 30), Vector3(18, -10, 28), Vector3(38, 10, 22), Vector3(0, 14, 28)]
	for b: Vector3 in bumps:
		ci.draw_circle(Vector2(b.x, b.y), b.z + 5.0, INK)
	for b: Vector3 in bumps:
		ci.draw_circle(Vector2(b.x, b.y), b.z, c)
	ci.draw_colored_polygon(_ell(Vector2(-18, -22), 9, 5, 10), Color(1, 1, 1, 0.6))
	if mood == SCARED:   # a tiny lightning bolt
		ci.draw_polyline(PackedVector2Array([Vector2(30, 30), Vector2(22, 44), Vector2(32, 44), Vector2(24, 60)]), Color("ffd23f"), 5.0, true)
	_eyes(ci, Vector2(0, 0), 14, 9, mood, t, ph)
	_mouth(ci, Vector2(0, 18), 7, mood, t)
	_blush(ci, Vector2(0, 14), 26, 5)
	_sparkles(ci, Vector2.ZERO, t, mood)
