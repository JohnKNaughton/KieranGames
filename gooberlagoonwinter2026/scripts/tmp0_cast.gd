extends RefCounted
## TRIVIA SURVIVAL ISLAND — Deluxe 16-Character Pastel Cast & 11-State Animation System!
## 8 upgraded beloved originals + 8 brand-new cozy Winter Holiday friends (including
## Tusk-Tusk the Narwhal and Buddy the Elf!). Every character features rich cel-shaded
## highlights, warm cocoa-plum ink, expressive eyes/limbs, and all 11 animations:
##   IDLE, HAPPY, SCARED, WALK, FIGHT, SLEEP, CLIMB, POISONED, CONFUSED, IN_LOVE, SAD!

const IDLE := 0
const HAPPY := 1
const SCARED := 2
const WALK := 3
const FIGHT := 4
const SLEEP := 5
const CLIMB := 6
const POISONED := 7
const CONFUSED := 8
const IN_LOVE := 9
const SAD := 10

const ANIM_PREVIEW := [
	{"id": IDLE, "label": "Idle"},
	{"id": WALK, "label": "Walk"},
	{"id": FIGHT, "label": "Fight"},
	{"id": SLEEP, "label": "Sleep"},
	{"id": CLIMB, "label": "Climb"},
	{"id": POISONED, "label": "Poisoned"},
	{"id": CONFUSED, "label": "Confused"},
	{"id": IN_LOVE, "label": "In Love"},
	{"id": HAPPY, "label": "Happy"},
	{"id": SAD, "label": "Sad"},
]

const INK := Color("3b2f47")
const FEET := 60.0

## 16 characters (exact 8x2 grid): 0..7 upgraded originals, 8..15 cozy Winter Holiday friends!
const CAST := [
	# ---- 8 Upgraded Originals ----
	{"name": "Boo-Hoo", "blurb": "A marshmallow ghost who packs a nightlight everywhere.", "col": "dfd8fc", "fly": true},
	{"name": "Wick", "blurb": "Warm beeswax candle keeping the cabin cozy and bright.", "col": "fce6a6", "fly": false},
	{"name": "Gourdon", "blurb": "Smiles with his whole pumpkin face. Loves spiced pie.", "col": "fbc59f", "fly": false},
	{"name": "Hootsworth", "blurb": "Scholarly snow-dusted owl who knows three wrong facts.", "col": "ebd1b4", "fly": false},
	{"name": "Morel", "blurb": "Plump little toadstool. Always a fun guy on the trail.", "col": "f7b7b2", "fly": false},
	{"name": "Patches", "blurb": "Sewn together from vintage quilt squares and warm hugs.", "col": "b9dcf7", "fly": false},
	{"name": "Drizzle", "blurb": "Fluffy cloud buddy who brings snacks and surprise rainbows.", "col": "d7e2f2", "fly": true},
	{"name": "Gloop", "blurb": "Glistening seafoam jelly who bounces before looking.", "col": "b8ecc0", "fly": false},
	# ---- 8 Cozy Winter Holiday Friends ----
	{"name": "Tusk-Tusk", "blurb": "Bye Buddy! A gentle pastel narwhal with a pearl spiral horn.", "col": "aee8ea", "fly": true},
	{"name": "Buddy", "blurb": "Spreads holiday cheer by singing loud and drinking maple syrup!", "col": "a8e4b8", "fly": false},
	{"name": "Flurry", "blurb": "Rosy-cheeked snowman in a cozy knit beanie. Hates saunas.", "col": "cfe8fc", "fly": false},
	{"name": "Gingy", "blurb": "Frosted gingerbread adventurer with mint gumdrop buttons.", "col": "f1c9a5", "fly": false},
	{"name": "Mallow", "blurb": "Steaming hot-cocoa mug topped with a smiling marshmallow.", "col": "fac3d7", "fly": false},
	{"name": "Waddles", "blurb": "Baby arctic penguin in oversized fuzzy peach earmuffs.", "col": "c6d2ec", "fly": false},
	{"name": "Spruce", "blurb": "Miniature twinkling evergreen sporting a golden star crown.", "col": "b8dfc0", "fly": false},
	{"name": "Bramble", "blurb": "Cozy fawn reindeer with holly antlers and a glowing cherry nose.", "col": "f2d4b8", "fly": false},
]


static func count() -> int:
	return CAST.size()


static func cast_name(id: int) -> String:
	return str(CAST[posmod(id, CAST.size())]["name"])


static func blurb(id: int) -> String:
	return str(CAST[posmod(id, CAST.size())]["blurb"])


static func col(id: int) -> Color:
	return Color(str(CAST[posmod(id, CAST.size())]["col"]))


static func anim_name(mood: int) -> String:
	for a_v in ANIM_PREVIEW:
		var a: Dictionary = a_v
		if int(a["id"]) == mood:
			return str(a["label"])
	return "Scared" if mood == SCARED else "Idle"


## Draws character `id` around (0, 0), roughly 130 x 145 units, feet at y = 60.
## Leaves canvas transform set to `base`.
static func draw(ci: CanvasItem, id: int, base: Transform2D, t: float, mood: int = IDLE, mood_t: float = 0.0, passives: Array = []) -> void:
	id = posmod(id, CAST.size())
	var ph := float(id) * 1.37
	var fly: bool = bool(CAST[id]["fly"])
	var off := Vector2(0.0, sin(t * 2.2 + ph) * (6.0 if fly else 1.8))
	if fly:
		off.y -= 10.0
	var sq := sin(t * 4.2 + ph) * 0.025
	var sc := Vector2(1.0 + sq, 1.0 - sq)
	var rot := sin(t * 1.7 + ph) * 0.03

	match mood:
		HAPPY:
			var k := maxf(0.0, 1.0 - mood_t / 1.6)
			off.y -= absf(sin((mood_t if mood_t > 0.0 else t) * 8.5)) * 22.0 * (0.45 + 0.55 * k)
			var s := sin((mood_t if mood_t > 0.0 else t) * 16.0) * 0.06
			sc = Vector2(1.0 - s, 1.0 + s)
			rot = sin((mood_t if mood_t > 0.0 else t) * 8.5) * 0.08
		SCARED:
			off.x += sin(t * 57.0) * 3.0
			var k2 := maxf(0.0, 1.0 - mood_t / 0.35)
			off.y -= k2 * 16.0
			sc = Vector2(0.95, 1.06)
			rot = 0.0
		WALK:
			var step := sin(t * 11.0 + ph)
			off.y -= absf(step) * 13.0
			off.x += cos(t * 11.0 + ph) * 4.0
			rot = step * 0.11
			sc = Vector2(1.0 + absf(step) * 0.04, 1.0 - absf(step) * 0.04)
		FIGHT:
			var jab := sin(t * 13.0 + ph)
			off.x += maxf(0.0, jab) * 14.0
			off.y -= absf(jab) * 7.0
			rot = 0.10 + maxf(0.0, jab) * 0.12
			sc = Vector2(1.06, 0.94)
		SLEEP:
			var br := sin(t * 1.7 + ph)
			off.y += 10.0 + br * 2.0
			rot = 0.16 + br * 0.02
			sc = Vector2(1.05 + br * 0.035, 0.92 - br * 0.03)
		CLIMB:
			var cl := sin(t * 8.5 + ph)
			off.y -= 10.0 + sin(t * 17.0 + ph) * 4.0
			off.x += cl * 5.0
			rot = cl * 0.12
			sc = Vector2(0.96, 1.06)
		POISONED:
			off.x += sin(t * 3.2 + ph) * 9.0
			off.y += sin(t * 6.4 + ph) * 3.5 + 3.0
			rot = sin(t * 2.8 + ph) * 0.15
			sc = Vector2(0.97 + sin(t * 4.0) * 0.04, 0.96 - sin(t * 4.0) * 0.04)
		CONFUSED:
			off.x += sin(t * 2.4 + ph) * 5.0
			rot = sin(t * 3.1 + ph) * 0.18
			sc = Vector2(1.0, 1.0)
		IN_LOVE:
			off.y -= 10.0 + sin(t * 3.8 + ph) * 8.0
			rot = sin(t * 2.8 + ph) * 0.09
			sc = Vector2(1.03 + sin(t * 5.0) * 0.03, 1.03 - sin(t * 5.0) * 0.03)
		SAD:
			off.y += 10.0 + sin(t * 2.0 + ph) * 1.5
			rot = -0.05 + sin(t * 1.5 + ph) * 0.02
			sc = Vector2(1.04, 0.91)

	# Ground shadow (stays grounded while body bounces/floats!)
	ci.draw_set_transform_matrix(base)
	var lift := clampf(-off.y / 65.0, 0.0, 0.65)
	var sh := _ell(Vector2(0, FEET + 4), 46.0 * (1.0 - lift * 0.55), 9.0 * (1.0 - lift * 0.55), 20)
	ci.draw_colored_polygon(sh, Color(0.23, 0.18, 0.28, 0.14))

	# Poisoned chartreuse haze behind body
	if mood == POISONED:
		var pr := 54.0 + sin(t * 5.0) * 5.0
		ci.draw_circle(Vector2(0, 6) + off, pr, Color("b4e86a", 0.24))
		ci.draw_circle(Vector2(0, 6) + off, pr * 0.72, Color("b88ef2", 0.20))
	elif mood == IN_LOVE:
		ci.draw_circle(Vector2(0, 4) + off, 56.0 + sin(t * 4.0) * 4.0, Color("f8b4cb", 0.24))

	# Walk dust puffs at heels (in base coords)
	if mood == WALK:
		for dk in 2:
			var du := fposmod(t * 2.4 + float(dk) * 0.5, 1.0)
			var dp := Vector2(-22.0 - du * 32.0, FEET - 4.0 - du * 12.0)
			ci.draw_circle(dp, (7.0 - du * 5.0), Color("fffaf4", (1.0 - du) * 0.72))

	# Subtle climbing rope/vine behind character during CLIMB!
	if mood == CLIMB:
		ci.draw_line(Vector2(0, -82), Vector2(0, FEET + 6), Color("96b888"), 7.0, true)
		ci.draw_line(Vector2(0, -82), Vector2(0, FEET + 6), INK, 2.0, true)
		for rk in 5:
			var ry := -64.0 + fposmod(float(rk) * 28.0 + t * 72.0, 126.0)
			ci.draw_circle(Vector2(6.0 if rk % 2 == 0 else -6.0, ry), 5.0, Color("86c894"))

	# Apply body transform around feet pivot
	var body_xf := base * Transform2D(rot, sc, 0.0, off + Vector2(0, FEET)) * Transform2D(0.0, Vector2.ONE, 0.0, Vector2(0, -FEET))
	ci.draw_set_transform_matrix(body_xf)

	# Animated stepping feet for WALK / CLIMB (under character body if non-fly)
	if not fly and (mood == WALK or mood == CLIMB):
		var st := sin(t * (11.0 if mood == WALK else 8.5) + ph)
		for s: float in [-1.0, 1.0]:
			var fx := s * 16.0 + st * s * 10.0
			var fy := FEET - 2.0 - maxf(0.0, st * s) * 12.0
			_oval(ci, Vector2(fx, fy), 11.0, 6.5, Color("7b6588"), 3.2)

	match id:
		0: _ghost(ci, t, mood, ph)
		1: _candle(ci, t, mood, ph)
		2: _pumpkin(ci, t, mood, ph)
		3: _owl(ci, t, mood, ph)
		4: _mushroom(ci, t, mood, ph)
		5: _doll(ci, t, mood, ph)
		6: _cloud(ci, t, mood, ph)
		7: _slime(ci, t, mood, ph)
		8: _narwhal(ci, t, mood, ph)
		9: _buddy_elf(ci, t, mood, ph)
		10: _snowman(ci, t, mood, ph)
		11: _gingerbread(ci, t, mood, ph)
		12: _cocoa_mug(ci, t, mood, ph)
		13: _penguin(ci, t, mood, ph)
		14: _pine_tree(ci, t, mood, ph)
		_: _reindeer(ci, t, mood, ph)

	# Draw any permanent worn passive clothing/accessories right on the character!
	if not passives.is_empty():
		preload("res://scripts/tsi_items.gd").draw_worn_passives(ci, passives, t)
	# Expressive animated action overlays (Fight gloves, Climb hands, Sleep Zzz, Poison bubbles, Confused ?, Love hearts, Sad raincloud!)
	_draw_action_overlay(ci, t, mood, ph)
	ci.draw_set_transform_matrix(base)


# ------------------------------------------------------------------ shared deluxe bits

static func _ell(c: Vector2, rx: float, ry: float, n: int = 24, a0: float = 0.0, a1: float = TAU) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var full := is_equal_approx(a1 - a0, TAU)
	var m := n if full else n + 1
	for k in m:
		var a := a0 + (a1 - a0) * k / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _fill(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float = 4.5) -> void:
	ci.draw_colored_polygon(pts, c)
	var ring := pts.duplicate()
	ring.append(pts[0])
	ci.draw_polyline(ring, INK, w, true)


static func _disc(ci: CanvasItem, c: Vector2, r: float, fill: Color, w: float = 4.5) -> void:
	ci.draw_circle(c, r, fill)
	ci.draw_arc(c, r, 0.0, TAU, 32, INK, w, true)


static func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, fill: Color, w: float = 4.5) -> void:
	_fill(ci, _ell(c, rx, ry), fill, w)


static func _gloss(ci: CanvasItem, c: Vector2, rx: float, ry: float, a: float = 0.52) -> void:
	ci.draw_colored_polygon(_ell(c, rx, ry, 14), Color(1.0, 0.99, 0.96, a))


static func _heart(ci: CanvasItem, c: Vector2, sz: float, fill: Color, outline_w: float = 2.0) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0, sz * 0.9),
		c + Vector2(-sz * 0.95, -sz * 0.1),
		c + Vector2(-sz * 0.55, -sz * 0.78),
		c + Vector2(0, -sz * 0.32),
		c + Vector2(sz * 0.55, -sz * 0.78),
		c + Vector2(sz * 0.95, -sz * 0.1),
	])
	ci.draw_colored_polygon(pts, fill)
	if outline_w > 0.0:
		var ring := pts.duplicate()
		ring.append(pts[0])
		ci.draw_polyline(ring, INK, outline_w, true)


## Universal 11-mood expressive eyes!
static func _eyes(ci: CanvasItem, c: Vector2, gap: float, r: float, mood: int, t: float, ph: float) -> void:
	var blink := fposmod(t * 0.9 + ph, 4.3) < 0.13 and mood in [IDLE, WALK]
	var look := Vector2(sin(t * 0.7 + ph) * r * 0.18, 0.0)
	if mood == FIGHT:
		look = Vector2(r * 0.22, 0.0)
	elif mood == CLIMB:
		look = Vector2(0.0, -r * 0.25)
	elif mood == SAD:
		look = Vector2(0.0, r * 0.22)

	for s: float in [-1.0, 1.0]:
		var e := c + Vector2(gap * s, 0.0)
		match mood:
			HAPPY:
				ci.draw_arc(e + Vector2(0, r * 0.35), r * 0.82, PI * 1.12, PI * 1.88, 10, INK, 4.5, true)
			SLEEP:
				ci.draw_arc(e + Vector2(0, -r * 0.15), r * 0.78, 0.18, PI - 0.18, 10, INK, 4.2, true)
			SCARED:
				_disc(ci, e, r * 1.25, Color("fffaf4"), 3.8)
				ci.draw_circle(e + Vector2(sin(t * 40.0) * 1.5, 0), r * 0.28, INK)
			IN_LOVE:
				_heart(ci, e, r * 1.15, Color("f06c96"), 2.2)
				ci.draw_circle(e + Vector2(-r * 0.28, -r * 0.22), r * 0.22, Color.WHITE)
			POISONED:
				_disc(ci, e, r * 1.08, Color("ecf8d4"), 3.5)
				# Swirling dizzy spiral!
				var spts := PackedVector2Array()
				for k in 14:
					var u := float(k) / 13.0
					var a := u * TAU * 1.7 + t * 5.0 * s
					spts.append(e + Vector2.from_angle(a) * (u * r * 0.82))
				ci.draw_polyline(spts, Color("6c3f8a"), 2.6, true)
			CONFUSED:
				var cr := r * (1.25 if s < 0.0 else 0.78)
				_disc(ci, e + Vector2(0, -2.0 * s), cr, Color("fffaf4"), 3.5)
				var spin := Vector2.from_angle(t * 4.5 * s + ph) * (cr * 0.28)
				ci.draw_circle(e + Vector2(0, -2.0 * s) + spin, cr * 0.42, INK)
			SAD:
				_disc(ci, e, r * 1.05, Color("fffaf4"), 3.5)
				ci.draw_circle(e + look, r * 0.56, INK)
				ci.draw_circle(e + look + Vector2(-r * 0.22, -r * 0.24), r * 0.24, Color.WHITE)
				# Glistening lower blue tear rim + dropping tear
				ci.draw_arc(e, r * 0.85, 0.35, PI - 0.35, 10, Color("8fd8ff"), 3.2, true)
				ci.draw_line(e + Vector2(-s * r * 0.4, -r * 1.35), e + Vector2(s * r * 0.9, -r * 0.85), INK, 3.6, true)
			_:
				if blink:
					ci.draw_line(e + Vector2(-r * 0.8, 0), e + Vector2(r * 0.8, 0), INK, 4.5, true)
				else:
					_disc(ci, e, r, Color("fffaf4"), 3.8)
					ci.draw_circle(e + look, r * 0.56, INK)
					ci.draw_circle(e + look + Vector2(-r * 0.22, -r * 0.24), r * 0.22, Color.WHITE)
					ci.draw_circle(e + look + Vector2(r * 0.22, r * 0.22), r * 0.12, Color(1, 1, 1, 0.75))
				if mood == FIGHT:
					ci.draw_line(e + Vector2(-s * r * 0.7, -r * 0.85), e + Vector2(s * r * 0.75, -r * 1.35), INK, 4.2, true)


## Universal 11-mood expressive mouth!
static func _mouth(ci: CanvasItem, c: Vector2, w: float, mood: int, t: float) -> void:
	match mood:
		HAPPY, IN_LOVE:
			var m := _ell(c, w, w * 0.9, 14, 0.0, PI)
			ci.draw_colored_polygon(m, Color("8a3e58"))
			ci.draw_colored_polygon(_ell(c + Vector2(0, w * 0.55), w * 0.5, w * 0.3, 10, PI, TAU), Color("f89eb8"))
			var ring := m.duplicate()
			ring.append(m[0])
			ci.draw_polyline(ring, INK, 3.5, true)
		SLEEP:
			var o_r := 4.0 + sin(t * 1.7) * 1.5
			_disc(ci, c + Vector2(0, 2.0), o_r, Color("8a3e58"), 2.8)
		FIGHT:
			var m := _ell(c + Vector2(0, 2.0), w * 1.05, w * 0.65, 14)
			ci.draw_colored_polygon(m, Color("7e344e"))
			ci.draw_line(c + Vector2(-w * 0.7, 0.5), c + Vector2(w * 0.7, 0.5), Color("fffaf4"), 3.0)
			var ring := m.duplicate()
			ring.append(m[0])
			ci.draw_polyline(ring, INK, 3.2, true)
		SCARED, POISONED:
			var pts := PackedVector2Array()
			for k in 7:
				pts.append(c + Vector2(-w + w * 2.0 * k / 6.0, (3.2 if k % 2 == 0 else -3.2) + sin(t * 24.0 + float(k)) * 1.2))
			ci.draw_polyline(pts, INK, 3.6, true)
		CONFUSED:
			ci.draw_arc(c + Vector2(2.0, 4.0), w * 0.55, PI * 1.1, PI * 1.9, 10, INK, 3.6, true)
		SAD:
			ci.draw_arc(c + Vector2(0, w * 0.72), w * 0.75, PI * 1.18, PI * 1.82, 10, INK, 3.8, true)
		_:
			ci.draw_arc(c + Vector2(0, -w * 0.4), w * 0.75, 0.35, PI - 0.35, 10, INK, 4.0, true)


static func _blush(ci: CanvasItem, c: Vector2, gap: float, r: float = 7.0, mood: int = IDLE) -> void:
	var col_b := Color(0.98, 0.48, 0.62, 0.68 if mood == IN_LOVE else 0.42)
	if mood == POISONED:
		col_b = Color(0.62, 0.84, 0.42, 0.52)
	for s: float in [-1.0, 1.0]:
		ci.draw_colored_polygon(_ell(c + Vector2(gap * s, 0), r * 1.35, r * 0.82, 12), col_b)


static func _sweat(ci: CanvasItem, p: Vector2, t: float) -> void:
	var y := fposmod(t * 0.85, 1.0) * 11.0
	var d := p + Vector2(0, y)
	var pts := PackedVector2Array([d + Vector2(0, -9), d + Vector2(5, 1), d + Vector2(0, 6), d + Vector2(-5, 1)])
	ci.draw_colored_polygon(pts, Color("a4dcff"))
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, 2.2, true)


static func _draw_action_overlay(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var f_ui: Font = preload("res://scripts/tsi_pastel_theme.gd").font_ui()
	match mood:
		HAPPY:
			for k in 3:
				var a := t * 1.6 + float(k) * TAU / 3.0
				var p := Vector2(cos(a) * 66.0, sin(a) * 26.0 - 44.0)
				var r := 6.5 + sin(t * 8.0 + float(k)) * 2.0
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.6), p + Vector2(r * 0.4, 0), p + Vector2(0, r * 1.6), p + Vector2(-r * 0.4, 0)]), Color("fce49e"))
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.6, 0), p + Vector2(0, r * 0.4), p + Vector2(r * 1.6, 0), p + Vector2(0, -r * 0.4)]), Color("fce49e"))
		FIGHT:
			# Twin cute pastel brawler gloves jabbing dynamically + comic spark!
			var jab := sin(t * 13.0 + ph)
			var lg := Vector2(-46.0 + maxf(0.0, -jab) * 18.0, 12.0 - absf(jab) * 6.0)
			var rg := Vector2(48.0 + maxf(0.0, jab) * 24.0, 4.0 - maxf(0.0, jab) * 10.0)
			_disc(ci, lg, 12.5, Color("f69cb0"), 3.5)
			_disc(ci, rg, 13.5, Color("f69cb0"), 3.5)
			_gloss(ci, rg + Vector2(-3, -4), 4.0, 3.0, 0.7)
			if jab > 0.55:
				var sp := rg + Vector2(18.0, -4.0)
				for k in 6:
					var a := TAU * float(k) / 6.0 + t * 4.0
					ci.draw_line(sp + Vector2.from_angle(a) * 4.0, sp + Vector2.from_angle(a) * 13.0, Color("fce49e"), 3.0, true)
		SLEEP:
			# Floating pastel "Z z z" bubbles rising from the sleeping character!
			for k in 3:
				var u := fposmod(t * 0.45 + float(k) * 0.33, 1.0)
				var zp := Vector2(26.0 + u * 26.0 + sin(u * TAU) * 6.0, -34.0 - u * 48.0)
				var fs := int(16.0 + u * 10.0)
				var al := sin(u * PI)
				ci.draw_string(f_ui, zp, "z" if k == 0 else "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.45, 0.38, 0.68, al))
		CLIMB:
			# Alternating reaching hands gripping the vine!
			var cl := sin(t * 8.5 + ph)
			_disc(ci, Vector2(-18.0, -18.0 - cl * 18.0), 9.0, Color("fff3e2"), 3.0)
			_disc(ci, Vector2(18.0, -18.0 + cl * 18.0), 9.0, Color("fff3e2"), 3.0)
			_sweat(ci, Vector2(44.0, -38.0), t)
		POISONED:
			# Rising translucent purple-green poison bubbles!
			for k in 5:
				var u := fposmod(t * 0.65 + float(k) * 0.21 + ph, 1.0)
				var bx := -32.0 + float(k) * 16.0 + sin(t * 4.0 + float(k)) * 8.0
				var by := 20.0 - u * 86.0
				var br := 5.0 + (1.0 - u) * 5.0
				var bcol := Color("a8e66e", (1.0 - u) * 0.85) if k % 2 == 0 else Color("c496f6", (1.0 - u) * 0.85)
				ci.draw_circle(Vector2(bx, by), br, bcol)
				ci.draw_arc(Vector2(bx, by), br, 0.0, TAU, 14, Color(INK.r, INK.g, INK.b, (1.0 - u) * 0.6), 2.0, true)
		CONFUSED:
			# Orbiting pastel "?" and dizzy stars circling above head!
			for k in 3:
				var a := t * 2.6 + float(k) * TAU / 3.0
				var p := Vector2(cos(a) * 44.0, -64.0 + sin(a) * 13.0)
				if k == 0:
					ci.draw_string(f_ui, p + Vector2(-7, 8), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("d47a52"))
				else:
					var r := 6.5
					ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.35, 0), p + Vector2(0, r), p + Vector2(-r * 0.35, 0)]), Color("fce49e"))
					ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-r, 0), p + Vector2(0, r * 0.35), p + Vector2(r, 0), p + Vector2(0, -r * 0.35)]), Color("fce49e"))
		IN_LOVE:
			# Floating pastel rose hearts rising upward!
			for k in 4:
				var u := fposmod(t * 0.55 + float(k) * 0.25 + ph, 1.0)
				var hp := Vector2(-34.0 + float(k) * 23.0 + sin(u * TAU + float(k)) * 8.0, -20.0 - u * 66.0)
				var al := sin(u * PI)
				_heart(ci, hp, 7.0 + sin(u * PI) * 4.0, Color(0.96, 0.52, 0.68, al), 1.5 * al)
		SAD:
			# Tiny pastel mini raincloud hovering gently overhead with falling blue teardrops!
			var cc := Vector2(0.0, -76.0 + sin(t * 2.0) * 2.0)
			for k in 3:
				var u := fposmod(t * 1.1 + float(k) * 0.34, 1.0)
				var dp := cc + Vector2(-12.0 + float(k) * 12.0, 12.0 + u * 26.0)
				ci.draw_line(dp, dp + Vector2(0, 6.0), Color(0.55, 0.78, 0.98, 1.0 - u), 2.8, true)
			for cb: Vector3 in [Vector3(-12, 2, 10), Vector3(0, -3, 12), Vector3(12, 2, 10)]:
				ci.draw_circle(cc + Vector2(cb.x, cb.y), cb.z + 2.5, INK)
			for cb: Vector3 in [Vector3(-12, 2, 10), Vector3(0, -3, 12), Vector3(12, 2, 10)]:
				ci.draw_circle(cc + Vector2(cb.x, cb.y), cb.z, Color("b9dcf7"))


# ==============================================================================
# 8 DELUXE UPGRADED ORIGINALS (0..7)
# ==============================================================================

static func _ghost(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var body := Color("f7f3ff")
	var pts := _ell(Vector2(0, -14), 46, 46, 18, PI, TAU)
	for k in 13:
		var x := 46.0 - 92.0 * k / 12.0
		pts.append(Vector2(x, 50.0 + sin(k * PI / 2.0 + t * 5.0) * 5.5))
	_fill(ci, pts, body)
	# Soft lilac inner rim shadow + marshmallow crown highlight
	ci.draw_arc(Vector2(0, -14), 38.0, PI * 1.1, PI * 1.65, 14, Color.WHITE, 4.5, true)
	var fl := sin(t * (14.0 if mood == SCARED else 5.0)) * 6.0
	for s: float in [-1.0, 1.0]:
		_fill(ci, _ell(Vector2(s * 50, 6 + fl * s), 12, 8, 12), body, 3.8)
	_eyes(ci, Vector2(0, -16), 16, 10, mood, t, ph)
	_mouth(ci, Vector2(0, 8), 9, mood, t)
	_blush(ci, Vector2(0, 4), 30, 6.5, mood)


static func _candle(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	_oval(ci, Vector2(0, 56), 50, 10, Color("e0bc7e"), 3.8)
	_fill(ci, PackedVector2Array([Vector2(-32, -20), Vector2(32, -20), Vector2(32, 54), Vector2(-32, 54)]), Color("fff0c8"))
	ci.draw_rect(Rect2(-28, -16, 10, 64), Color(1, 1, 1, 0.45), true)
	_fill(ci, PackedVector2Array([Vector2(-35, -24), Vector2(35, -24), Vector2(35, -6), Vector2(26, -6), Vector2(25, 14), Vector2(20, 19),
		Vector2(15, 14), Vector2(14, -6), Vector2(-6, -6), Vector2(-7, 5), Vector2(-11, 9), Vector2(-15, 5), Vector2(-16, -6), Vector2(-35, -6)]), Color("fffaf4"), 3.8)
	ci.draw_line(Vector2(0, -24), Vector2(0, -36), INK, 3.8)
	var big := 1.4 if mood in [HAPPY, IN_LOVE, FIGHT] else (0.55 if mood in [SCARED, SLEEP, SAD] else 1.0)
	var lean := sin(t * 3.0 + ph) * 3.0 + (8.0 if mood == SCARED else 0.0)
	var top := Vector2(lean, -36.0 - 30.0 * big + sin(t * 13.0) * 2.5)
	ci.draw_circle(Vector2(lean * 0.5, -48.0 * big), 24.0 * big, Color("fce49e", 0.35))
	var fl := PackedVector2Array()
	for k in 13:
		var a := PI * k / 12.0
		fl.append(Vector2(-cos(a) * 12.0 * big, -36.0 + sin(a) * 8.0 * big - 8.0 * big))
	var flame := PackedVector2Array([top])
	flame.append_array(fl)
	_fill(ci, flame, Color("f8a862"), 3.5)
	var inner := PackedVector2Array()
	for p in flame:
		inner.append(Vector2(0, -40.0 * big) + (p - Vector2(0, -40.0 * big)) * 0.5 + Vector2(0, 2))
	ci.draw_colored_polygon(inner, Color("fff09e"))
	_eyes(ci, Vector2(0, 14), 13, 8, mood, t, ph)
	_mouth(ci, Vector2(0, 32), 7, mood, t)
	_blush(ci, Vector2(0, 28), 22, 5.5, mood)


static func _pumpkin(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var o := Color("f8a96c")
	ci.draw_line(Vector2(0, -34), Vector2(4, -56), INK, 12.0, true)
	ci.draw_line(Vector2(0, -34), Vector2(4, -56), Color("8cc47e"), 6.5, true)
	for x: float in [-26.0, 26.0]:
		_oval(ci, Vector2(x, 14), 32, 44, o.darkened(0.08))
	_oval(ci, Vector2(0, 14), 34, 46, o)
	_gloss(ci, Vector2(-12, -14), 9.0, 14.0, 0.38)
	ci.draw_arc(Vector2(16, -48), 8, PI * 0.8, PI * 2.4, 12, Color("8cc47e"), 3.8, true)
	_eyes(ci, Vector2(0, 4), 18, 10, mood, t, ph)
	_mouth(ci, Vector2(0, 28), 11, mood, t)
	_blush(ci, Vector2(0, 24), 36, 6.5, mood)


static func _owl(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var b := Color("d4a87e")
	var flap := 0.45 if mood in [HAPPY, WALK] else 0.0
	for s: float in [-1.0, 1.0]:
		_fill(ci, _ell(Vector2(s * 40, 14 - flap * 18.0 * absf(sin(t * 11.0))), 14, 30, 16), b.darkened(0.14), 3.8)
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(s * 14, -44), Vector2(s * 34, -64), Vector2(s * 36, -34)]), b, 3.8)
	_oval(ci, Vector2(0, 6), 40, 52, b)
	_oval(ci, Vector2(0, 24), 26, 30, Color("fbf0dc"), 0.0)
	for k in 3:
		ci.draw_arc(Vector2(-10 + k * 10, 22 + (k % 2) * 8), 5, 0.2, PI - 0.2, 6, b, 2.4)
	for s: float in [-1.0, 1.0]:
		_disc(ci, Vector2(s * 17, -16), 17, Color("fce49e"), 3.6)
	_eyes(ci, Vector2(0, -16), 17, 11, mood, t, ph)
	_fill(ci, PackedVector2Array([Vector2(-6, -4), Vector2(6, -4), Vector2(0, 8)]), Color("f4a662"), 2.8)
	if mood in [HAPPY, IN_LOVE, FIGHT]:
		_mouth(ci, Vector2(0, 14), 6, mood, t)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			ci.draw_line(Vector2(s * 12, 56), Vector2(s * 12 + (k - 1) * 6, 62), Color("f4a662"), 3.8)


static func _mushroom(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var stem := Color("fbf2e2")
	_fill(ci, PackedVector2Array([Vector2(-24, -6), Vector2(24, -6), Vector2(28, 56), Vector2(-28, 56)]), stem)
	var lift := 7.0 if mood == SCARED else (absf(sin(t * 8.0)) * 4.0 if mood == HAPPY else 0.0)
	var cap := _ell(Vector2(0, -4 - lift), 60, 50, 22, PI, TAU)
	cap.append(Vector2(42, 4 - lift))
	cap.append(Vector2(-42, 4 - lift))
	_fill(ci, cap, Color("ef8884"))
	_gloss(ci, Vector2(-24, -26 - lift), 12.0, 7.0, 0.34)
	for d: Vector3 in [Vector3(-30, -24, 9), Vector3(8, -40, 11), Vector3(34, -18, 7), Vector3(-6, -14, 6)]:
		ci.draw_circle(Vector2(d.x, d.y - lift), d.z, Color("fffaf4"))
	_eyes(ci, Vector2(0, 20), 12, 8, mood, t, ph)
	_mouth(ci, Vector2(0, 38), 7, mood, t)
	_blush(ci, Vector2(0, 34), 20, 5.5, mood)


static func _doll(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var skin := Color("ffe2c8")
	var dress := Color("9ac6f0")
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * 12, 44), Vector2(s * 14, 58), INK, 8.0)
	_fill(ci, PackedVector2Array([Vector2(-18, 6), Vector2(18, 6), Vector2(36, 48), Vector2(-36, 48)]), dress)
	_fill(ci, PackedVector2Array([Vector2(4, 22), Vector2(22, 22), Vector2(24, 40), Vector2(6, 40)]), Color("fce49e"), 2.8)
	for k in 3:
		ci.draw_line(Vector2(8 + k * 6, 19), Vector2(8 + k * 6, 25), INK, 2.0)
	var wave := sin(t * 3.0 + ph) * 8.0 if mood != SCARED else 0.0
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * 18, 14), Vector2(s * 36, 24 - (wave if s > 0 else 0.0) - (16.0 if mood == SCARED else 0.0)), INK, 8.5)
		ci.draw_line(Vector2(s * 18, 14), Vector2(s * 36, 24 - (wave if s > 0 else 0.0) - (16.0 if mood == SCARED else 0.0)), skin, 4.0)
	for k in 9:
		var a := PI + PI * k / 8.0
		_disc(ci, Vector2(0, -22) + Vector2(cos(a) * 36.0, sin(a) * 34.0), 10, Color("f29a78"), 2.8)
	_disc(ci, Vector2(0, -20), 32, skin)
	for s: float in [-1.0, 1.0]:
		_disc(ci, Vector2(s * 40, -6 + sin(t * 2.0 + s) * 2.0), 9, Color("f29a78"), 2.8)
	_eyes(ci, Vector2(0, -24), 12, 8, mood, t, ph)
	_mouth(ci, Vector2(0, -8), 7, mood, t)
	_blush(ci, Vector2(0, -12), 22, 5.5, mood)


static func _cloud(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var c := Color("d6e6f8") if mood != SCARED else Color("bac8dc")
	if mood in [HAPPY, IN_LOVE]:
		var rc: Array = [Color("f6a6b8"), Color("fce49e"), Color("a3e4cf"), Color("b9dcf7")]
		for k in 4:
			ci.draw_arc(Vector2(0, 40), 70.0 - k * 7.0, PI * 1.05, PI * 1.95, 24, rc[k], 6.5, true)
	var bumps: Array = [Vector3(-34, 8, 24), Vector3(-12, -14, 30), Vector3(18, -10, 28), Vector3(38, 10, 22), Vector3(0, 14, 28)]
	for b: Vector3 in bumps:
		ci.draw_circle(Vector2(b.x, b.y), b.z + 4.5, INK)
	for b: Vector3 in bumps:
		ci.draw_circle(Vector2(b.x, b.y), b.z, c)
	_gloss(ci, Vector2(-14, -22), 11.0, 6.0, 0.72)
	_eyes(ci, Vector2(0, 0), 14, 9, mood, t, ph)
	_mouth(ci, Vector2(0, 18), 7, mood, t)
	_blush(ci, Vector2(0, 14), 26, 5.5, mood)


static func _slime(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var g := Color("9be6b2")
	var pts := PackedVector2Array()
	var wob := 3.0 if mood == IDLE else 5.5
	for k in 32:
		var a := PI + PI * k / 31.0
		var r := 50.0 + sin(a * 3.0 + t * 4.0 + ph) * wob
		pts.append(Vector2(cos(a) * r, 34.0 + sin(a) * r * 1.04))
	pts.append(Vector2(54, 56))
	pts.append(Vector2(28, 58))
	pts.append(Vector2(22, 64 + sin(t * 2.0) * 2.5))
	pts.append(Vector2(16, 58))
	pts.append(Vector2(-18, 58))
	pts.append(Vector2(-24, 63 + sin(t * 2.0 + 1.0) * 2.5))
	pts.append(Vector2(-30, 58))
	pts.append(Vector2(-54, 56))
	_fill(ci, pts, g)
	_gloss(ci, Vector2(-20, -2), 11.0, 6.5, 0.76)
	ci.draw_circle(Vector2(-28, 10), 4.0, Color(1, 1, 1, 0.55))
	_eyes(ci, Vector2(0, 10), 15, 10, mood, t, ph)
	_mouth(ci, Vector2(0, 32), 9, mood, t)
	_blush(ci, Vector2(0, 26), 32, 6.0, mood)


# ==============================================================================
# 8 BRAND-NEW COZY WINTER HOLIDAY FRIENDS (8..15)
# ==============================================================================

## 8. TUSK-TUSK — Cozy Pastel Arctic Narwhal with Pearl Spiral Horn & Knit Scarf!
static func _narwhal(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var body := Color("9adce6")
	var belly := Color("ecf9fb")
	# Cute swishing tail fluke behind body on the right
	var tail_w := sin(t * 5.0 + ph) * 8.0
	_fill(ci, PackedVector2Array([
		Vector2(36, 16), Vector2(58, -4 + tail_w), Vector2(64, 14 + tail_w * 0.5),
		Vector2(52, 20 + tail_w * 0.3), Vector2(62, 34 + tail_w), Vector2(36, 30),
	]), body.darkened(0.08), 4.0)
	# Plump adorable rounded narwhal body
	_oval(ci, Vector2(-4, 10), 48, 38, body)
	# Soft cream belly crescent
	ci.draw_colored_polygon(_ell(Vector2(-8, 28), 34, 16, 18), belly)
	# Subtle pastel arctic spots along upper back
	for sp: Vector3 in [Vector3(14, -14, 6), Vector3(26, -6, 4.5), Vector3(22, 6, 3.8)]:
		ci.draw_circle(Vector2(sp.x, sp.y), sp.z, Color("76c2d2", 0.58))
	_gloss(ci, Vector2(-24, -12), 11.0, 5.5, 0.6)
	# Iconic glistening PEARL-GOLD SPIRAL NARWHAL HORN!
	var horn := PackedVector2Array([
		Vector2(-32, -22), Vector2(-12, -28), Vector2(-48, -68),
	])
	_fill(ci, horn, Color("fff2c6"), 3.8)
	# Spiral grooves along the horn
	ci.draw_line(Vector2(-26, -32), Vector2(-34, -36), Color("d6ad68"), 2.4, true)
	ci.draw_line(Vector2(-33, -44), Vector2(-40, -47), Color("d6ad68"), 2.2, true)
	ci.draw_line(Vector2(-39, -54), Vector2(-45, -56), Color("d6ad68"), 2.0, true)
	# Cozy coral-and-cream winter scarf wrapped cleanly around the flippers!
	_fill(ci, PackedVector2Array([Vector2(-32, 30), Vector2(24, 30), Vector2(20, 42), Vector2(-28, 42)]), Color("f2909c"), 3.2)
	ci.draw_line(Vector2(-14, 32), Vector2(-12, 40), Color("fffaf4"), 3.2)
	ci.draw_line(Vector2(4, 32), Vector2(6, 40), Color("fffaf4"), 3.2)
	# Cute waving flipper on front
	var fl := sin(t * 6.0 + ph) * 6.0
	_oval(ci, Vector2(18, 28 + fl * 0.4), 14, 8, body.darkened(0.06), 3.4)
	_eyes(ci, Vector2(-14, 2), 14, 8.5, mood, t, ph)
	_mouth(ci, Vector2(-14, 20), 7.5, mood, t)
	_blush(ci, Vector2(-14, 15), 25, 5.5, mood)


## 9. BUDDY — Cheerful Holiday Elf (Emerald Fur-Trimmed Tunic, Gold Belt & Feathered Cap!)
static func _buddy_elf(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var green := Color("58b878")
	var skin := Color("ffe3ca")
	var cream := Color("fffaf2")
	# Bright yellow tights & curled pointy elf shoes!
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * 12, 42), Vector2(s * 14, 56), Color("fce084"), 8.0, true)
		_oval(ci, Vector2(s * 18, 56), 12, 6.5, green.darkened(0.12), 3.0)
	# Iconic emerald velvet tunic + fluffy white snow-fur hem & collar!
	_fill(ci, PackedVector2Array([Vector2(-24, 4), Vector2(24, 4), Vector2(34, 46), Vector2(-34, 46)]), green)
	# Fluffy snow-fur bottom trim & collar
	for fx in range(-30, 32, 12):
		ci.draw_circle(Vector2(float(fx), 46), 7.5, cream)
	ci.draw_line(Vector2(-32, 48), Vector2(32, 48), INK, 2.5, true)
	for fx in range(-18, 20, 9):
		ci.draw_circle(Vector2(float(fx), 6), 6.5, cream)
	# Shiny dark belt with oversized golden buckle!
	ci.draw_rect(Rect2(-27, 24, 54, 10), Color("3b2f47"), true)
	_fill(ci, PackedVector2Array([Vector2(-10, 22), Vector2(10, 22), Vector2(10, 36), Vector2(-10, 36)]), Color("fce49e"), 2.8)
	ci.draw_rect(Rect2(-4, 26, 8, 6), Color("3b2f47"), true)
	# Cheerful waving arms in emerald sleeves with fur cuffs!
	var wv := sin(t * 5.0 + ph) * 10.0
	for s: float in [-1.0, 1.0]:
		var hand := Vector2(s * 42, 16 - (wv if s > 0 else -wv * 0.4))
		ci.draw_line(Vector2(s * 22, 14), hand, INK, 12.0, true)
		ci.draw_line(Vector2(s * 22, 14), hand, green, 7.0, true)
		_disc(ci, hand, 7.0, skin, 2.8)
	# Rosy head + cute elf ears + fluffy warm chestnut curls!
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(s * 28, -24), Vector2(s * 42, -30), Vector2(s * 30, -14)]), skin, 3.0)
	_disc(ci, Vector2(0, -22), 30, skin)
	# Warm curly hair tufts peeking beneath the elf hat
	for hx: float in [-26.0, -16.0, -4.0, 8.0, 20.0, 27.0]:
		_disc(ci, Vector2(hx, -40 + absf(hx) * 0.12), 7.5, Color("9a6e54"), 2.4)
	# Pointy Emerald Elf Hat with yellow cuff & jaunty crimson-peach feather!
	var hat_tip := Vector2(18.0 + sin(t * 3.0 + ph) * 3.0, -82.0)
	_fill(ci, PackedVector2Array([Vector2(-32, -44), Vector2(32, -44), hat_tip]), green, 4.0)
	_fill(ci, PackedVector2Array([Vector2(-34, -46), Vector2(34, -46), Vector2(32, -36), Vector2(-32, -36)]), Color("fce084"), 3.2)
	# Jaunty festive feather tucked in the hatband!
	_fill(ci, PackedVector2Array([Vector2(20, -44), Vector2(40, -68), Vector2(34, -48)]), Color("f28894"), 2.6)
	_eyes(ci, Vector2(0, -22), 12, 8.2, mood, t, ph)
	_mouth(ci, Vector2(0, -4), 8.5, mood, t)
	_blush(ci, Vector2(0, -10), 22, 5.5, mood)


## 10. FLURRY — Cozy Pastel Snowman in Knit Pom-Pom Beanie & Scarf!
static func _snowman(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var snow := Color("fbfdff")
	var ice_sh := Color("dceefa")
	# Expressive little twig arms!
	var tw := sin(t * 4.5 + ph) * 8.0
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * 32, 16), Vector2(s * 56, 2 + tw * s), Color("8e6c5c"), 5.5, true)
		ci.draw_line(Vector2(s * 48, 7 + tw * s * 0.7), Vector2(s * 54, -4 + tw * s), Color("8e6c5c"), 3.5, true)
	# Bottom snowball + top snowball with soft ice-blue lower shading
	_disc(ci, Vector2(0, 26), 38, snow)
	ci.draw_arc(Vector2(0, 26), 31.0, 0.4, PI - 0.4, 16, ice_sh, 7.0, true)
	_disc(ci, Vector2(0, -20), 29, snow)
	# Cozy coral-rose winter scarf
	_fill(ci, PackedVector2Array([Vector2(-26, -2), Vector2(26, -2), Vector2(24, 10), Vector2(-24, 10)]), Color("f49aa8"), 3.2)
	_fill(ci, PackedVector2Array([Vector2(10, 6), Vector2(22, 6), Vector2(26 + sin(t * 3.0) * 3.0, 32), Vector2(14, 32)]), Color("f49aa8"), 3.0)
	# Two tiny coal buttons on tummy
	ci.draw_circle(Vector2(0, 24), 4.2, INK)
	ci.draw_circle(Vector2(0, 38), 4.2, INK)
	# Cozy striped knit beanie with fluffy pom-pom!
	var hat := _ell(Vector2(0, -40), 29, 24, 16, PI, TAU)
	_fill(ci, hat, Color("86c6e8"), 3.8)
	_fill(ci, PackedVector2Array([Vector2(-31, -42), Vector2(31, -42), Vector2(31, -34), Vector2(-31, -34)]), Color("f49aa8"), 3.0)
	_disc(ci, Vector2(0, -66), 9.5, Color("fffaf4"), 3.2)
	_eyes(ci, Vector2(0, -22), 11, 7.5, mood, t, ph)
	# Cute pastel carrot nose!
	_fill(ci, PackedVector2Array([Vector2(0, -16), Vector2(20, -12), Vector2(0, -8)]), Color("f8a662"), 2.8)
	_mouth(ci, Vector2(0, -4), 7.5, mood, t)
	_blush(ci, Vector2(0, -11), 20, 5.2, mood)


## 11. GINGY — Frosted Gingerbread Cookie with Vanilla Icing & Gumdrops!
static func _gingerbread(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var dough := Color("d69d6e")
	var icing := Color("fffaf4")
	# Cute rounded gingerbread arms & stubby legs
	for s: float in [-1.0, 1.0]:
		_oval(ci, Vector2(s * 38, 12 + sin(t * 4.0 + s) * 3.0), 16, 10, dough, 4.0)
		_oval(ci, Vector2(s * 16, 46), 12, 16, dough, 4.0)
		# Vanilla icing wrist & ankle squiggles!
		ci.draw_line(Vector2(s * 42, 6), Vector2(s * 42, 18), icing, 4.0, true)
		ci.draw_line(Vector2(s * 9, 50), Vector2(s * 23, 50), icing, 4.0, true)
	# Plump cookie torso + round head
	_oval(ci, Vector2(0, 18), 32, 32, dough)
	_disc(ci, Vector2(0, -22), 30, dough)
	# Cute frosting hair swirl on top!
	ci.draw_arc(Vector2(0, -40), 16.0, PI * 1.15, PI * 1.85, 12, icing, 5.5, true)
	# Pastel mint & rose gumdrop buttons!
	_disc(ci, Vector2(0, 14), 6.5, Color("a3e4cf"), 2.6)
	_disc(ci, Vector2(0, 32), 6.5, Color("f6a6c0"), 2.6)
	# Tiny peppermint bow tie!
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(0, 2), Vector2(s * 14, -4), Vector2(s * 14, 8)]), Color("f4909c"), 2.4)
	_disc(ci, Vector2(0, 2), 4.0, icing, 2.0)
	_eyes(ci, Vector2(0, -24), 12, 8.0, mood, t, ph)
	_mouth(ci, Vector2(0, -8), 8.0, mood, t)
	_blush(ci, Vector2(0, -14), 21, 5.5, mood)


## 12. MALLOW — Steaming Pastel Hot-Cocoa Mug with Smiling Marshmallow & Candy Cane!
static func _cocoa_mug(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var mug := Color("f8bfd0")
	# Cute curved mug handle on the right
	ci.draw_arc(Vector2(36, 16), 18.0, -PI * 0.45, PI * 0.45, 16, INK, 14.0, true)
	ci.draw_arc(Vector2(36, 16), 18.0, -PI * 0.45, PI * 0.45, 16, mug, 7.0, true)
	# Striped candy-cane stir stick poking cheerfully out the right!
	ci.draw_line(Vector2(18, -16), Vector2(36, -56), INK, 11.0, true)
	ci.draw_line(Vector2(18, -16), Vector2(36, -56), Color("fffaf4"), 6.5, true)
	ci.draw_arc(Vector2(44, -52), 9.0, PI, TAU * 0.9, 12, INK, 11.0, true)
	ci.draw_arc(Vector2(44, -52), 9.0, PI, TAU * 0.9, 12, Color("f28894"), 6.0, true)
	# Rounded pastel ceramic mug body
	var body := PackedVector2Array([
		Vector2(-38, -16), Vector2(38, -16), Vector2(34, 48),
		Vector2(22, 56), Vector2(-22, 56), Vector2(-34, 48),
	])
	_fill(ci, body, mug)
	_gloss(ci, Vector2(-24, 16), 6.0, 22.0, 0.48)
	# Rich warm cocoa top ellipse
	_oval(ci, Vector2(0, -16), 38, 11, Color("865d52"), 3.8)
	# Fluffy bobbing marshmallow & whipped cream puff on top!
	var mbob := sin(t * 3.4 + ph) * 2.5
	_fill(ci, PackedVector2Array([Vector2(-24, -36 + mbob), Vector2(4, -36 + mbob), Vector2(4, -14 + mbob), Vector2(-24, -14 + mbob)]), Color("fffaf6"), 3.2)
	_oval(ci, Vector2(-10, -36 + mbob), 14, 5.5, Color("fffdf9"), 2.8)
	# Delicate curling pastel steam wisps
	for k in 2:
		var sx := -14.0 + float(k) * 26.0
		var spts := PackedVector2Array()
		for j in 7:
			spts.append(Vector2(sx + sin(t * 3.5 + float(j) * 0.8 + float(k)) * 5.0, -44.0 - float(j) * 6.0))
		ci.draw_polyline(spts, Color(1.0, 0.99, 0.96, 0.72), 3.5, true)
	_eyes(ci, Vector2(0, 12), 14, 9.0, mood, t, ph)
	_mouth(ci, Vector2(0, 32), 8.0, mood, t)
	_blush(ci, Vector2(0, 26), 24, 6.0, mood)


## 13. WADDLES — Chubby Baby Penguin in Oversized Peach Earmuffs & Scarf!
static func _penguin(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var coat := Color("6e7ea4")
	var belly := Color("fffaf4")
	# Cute tangerine waddling webbed feet
	var wf := sin(t * 7.0 + ph) * 3.0 if mood == WALK else 0.0
	_oval(ci, Vector2(-18, 54 + wf), 14, 7, Color("f8ae68"), 3.2)
	_oval(ci, Vector2(18, 54 - wf), 14, 7, Color("f8ae68"), 3.2)
	# Flapping stubby penguin wings
	var fl := sin(t * (12.0 if mood in [HAPPY, WALK] else 4.0) + ph) * 10.0
	for s: float in [-1.0, 1.0]:
		_fill(ci, _ell(Vector2(s * 42, 12 - fl * 0.4), 12, 24, 14), coat, 3.8)
	# Plump pear-shaped baby penguin body & cream tummy
	_oval(ci, Vector2(0, 12), 40, 44, coat)
	_oval(ci, Vector2(0, 20), 28, 32, belly, 0.0)
	_disc(ci, Vector2(0, -18), 32, coat)
	_oval(ci, Vector2(0, -14), 24, 22, belly, 0.0)
	# Oversized cozy fuzzy peach earmuffs!
	ci.draw_arc(Vector2(0, -22), 35.0, PI * 1.05, PI * 1.95, 20, INK, 7.5, true)
	ci.draw_arc(Vector2(0, -22), 35.0, PI * 1.05, PI * 1.95, 20, Color("fbc1b1"), 4.0, true)
	for s: float in [-1.0, 1.0]:
		_disc(ci, Vector2(s * 34, -18), 12.5, Color("fbc1b1"), 3.4)
		_gloss(ci, Vector2(s * 34 - 3, -22), 4.0, 3.0, 0.6)
	# Cozy buttercream scarf
	_fill(ci, PackedVector2Array([Vector2(-24, 4), Vector2(24, 4), Vector2(22, 15), Vector2(-22, 15)]), Color("fce49e"), 3.0)
	_eyes(ci, Vector2(0, -18), 12, 8.0, mood, t, ph)
	_fill(ci, PackedVector2Array([Vector2(-7, -8), Vector2(7, -8), Vector2(0, 2)]), Color("f8ae68"), 2.8)
	_blush(ci, Vector2(0, -9), 20, 5.2, mood)


## 14. SPRUCE — Twinkling Miniature Pastel Pine-Tree with Baubles & Gold Star!
static func _pine_tree(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	# Cute terracotta planter pot base
	_fill(ci, PackedVector2Array([Vector2(-22, 34), Vector2(22, 34), Vector2(16, 58), Vector2(-16, 58)]), Color("e49f8b"), 3.8)
	_fill(ci, PackedVector2Array([Vector2(-26, 28), Vector2(26, 28), Vector2(24, 38), Vector2(-24, 38)]), Color("edb29e"), 3.4)
	# 3 lush scalloped evergreen tiers
	var pine := Color("84cfa2")
	_fill(ci, PackedVector2Array([Vector2(0, -14), Vector2(52, 34), Vector2(-52, 34)]), pine.darkened(0.08), 4.2)
	_fill(ci, PackedVector2Array([Vector2(0, -40), Vector2(42, 8), Vector2(-42, 8)]), pine, 4.2)
	_fill(ci, PackedVector2Array([Vector2(0, -64), Vector2(30, -18), Vector2(-30, -18)]), pine.lightened(0.08), 4.2)
	# Twinkling pastel fairy baubles!
	var b_cols := [Color("f6a6c0"), Color("fce49e"), Color("b9dcf7"), Color("d5c4f4")]
	var b_pts := [Vector2(-24, 22), Vector2(24, 20), Vector2(-18, -4), Vector2(20, -2), Vector2(0, -34)]
	for bi in b_pts.size():
		var bp: Vector2 = b_pts[bi]
		var tw := 1.0 + 0.16 * sin(t * 4.5 + float(bi) * 1.4 + ph)
		_disc(ci, bp, 5.5 * tw, b_cols[bi % b_cols.size()], 2.0)
	# Glowing golden star topper!
	var sc := Vector2(0, -70)
	var star := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + TAU * float(k) / 10.0
		var rr := 14.0 if k % 2 == 0 else 6.5
		star.append(sc + Vector2.from_angle(a) * rr)
	_fill(ci, star, Color("fce49e"), 2.8)
	_eyes(ci, Vector2(0, -6), 13, 8.0, mood, t, ph)
	_mouth(ci, Vector2(0, 12), 7.5, mood, t)
	_blush(ci, Vector2(0, 6), 22, 5.0, mood)


## 15. BRAMBLE — Gentle Winter Fawn Reindeer with Holly Antlers & Glowing Cherry Nose!
static func _reindeer(ci: CanvasItem, t: float, mood: int, ph: float) -> void:
	var fur := Color("d6a882")
	var cream := Color("fbf0dc")
	# Cute fawn hooves
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * 14, 38), Vector2(s * 14, 56), INK, 8.5, true)
		ci.draw_line(Vector2(s * 14, 38), Vector2(s * 14, 52), fur, 4.5, true)
	# Plump warm deer body + cream belly
	_oval(ci, Vector2(0, 22), 34, 28, fur)
	_oval(ci, Vector2(0, 26), 20, 18, cream, 0.0)
	# Festive sage collar + shiny golden jingle bell!
	_fill(ci, PackedVector2Array([Vector2(-24, 0), Vector2(24, 0), Vector2(22, 11), Vector2(-22, 11)]), Color("8cd4a8"), 3.0)
	_disc(ci, Vector2(0, 12), 7.5, Color("fce49e"), 2.6)
	# Branching chestnut antlers with cute holly leaf accent!
	for s: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(s * 14, -44), Vector2(s * 28, -74), Color("8c6654"), 6.5, true)
		ci.draw_line(Vector2(s * 22, -60), Vector2(s * 38, -64), Color("8c6654"), 4.5, true)
		ci.draw_line(Vector2(s * 20, -56), Vector2(s * 12, -68), Color("8c6654"), 4.2, true)
		# Cute floppy fawn ears
		_oval(ci, Vector2(s * 34, -32), 14, 8, fur, 3.4)
	# Tiny holly leaves & red berry on left antler
	ci.draw_circle(Vector2(-20, -50), 5.0, Color("84cfa2"))
	ci.draw_circle(Vector2(-14, -48), 4.0, Color("f07688"))
	# Sweet round fawn face + cream muzzle
	_disc(ci, Vector2(0, -22), 32, fur)
	_oval(ci, Vector2(0, -6), 19, 13, cream, 0.0)
	_eyes(ci, Vector2(0, -24), 13, 8.5, mood, t, ph)
	# Gently glowing cherry-red reindeer nose!!
	var glow := 1.0 + 0.22 * sin(t * 4.5 + ph)
	ci.draw_circle(Vector2(0, -10), 14.0 * glow, Color("f6788c", 0.28))
	_disc(ci, Vector2(0, -10), 8.2, Color("ee6c82"), 2.8)
	_gloss(ci, Vector2(-2.5, -12.5), 3.0, 2.2, 0.78)
	_mouth(ci, Vector2(0, 2), 6.5, mood, t)
	_blush(ci, Vector2(0, -12), 23, 5.2, mood)
