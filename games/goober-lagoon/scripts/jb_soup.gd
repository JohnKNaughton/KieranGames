extends "res://scripts/jb_page.gd"
## JohnBOX toy page: IS IT SOUP? Pick a food from the pantry, it flies into
## the bowl, and Judge Ladle (a ladle in a court wig) stamps a ruling.
## Appeal flips the verdict; Taste it is self-explanatory.

## WRITING NEEDED ------------------------------------------------------------
## Placeholder jokes (listed in WRITING_NEEDED.md under "Is It Soup?").
## FOODS: id, label, verdict (SOUP / NOT SOUP / ???) and the judge's ruling.
const FOODS := [
	{"id": "cereal", "label": "Cereal", "v": "SOUP", "line": "Milk broth with crunchy croutons. It's soup and you know it."},
	{"id": "icecream", "label": "Ice cream", "v": "SOUP", "line": "Give it ten minutes in the sun. SOUP."},
	{"id": "ocean", "label": "The ocean", "v": "SOUP", "line": "The biggest soup of all. Too salty. Five stars."},
	{"id": "sandwich", "label": "Sandwich", "v": "NOT SOUP", "line": "Bread on both sides? That's a soup with a lid on. NOT SOUP."},
	{"id": "hotdog", "label": "Hot dog", "v": "NOT SOUP", "line": "A hot dog is a sandwich in a sleeping bag. Wrong court."},
	{"id": "salad", "label": "Salad", "v": "NOT SOUP", "line": "Add enough dressing and we'll talk. Not soup. YET."},
	{"id": "tea", "label": "Tea", "v": "SOUP", "line": "Leaf soup in a tiny bowl with a handle. Pinkies out."},
	{"id": "jelly", "label": "Jelly", "v": "???", "line": "It wobbles like soup, it stands like a cake... the court needs a nap."},
]
const LINES := {
	"hello": "Order in the kitchen! Pick a food and I shall rule: is it SOUP?",
	"appeal": ["Appeal granted! I've changed my mind. Loudly.", "Fine. FINE. The ruling is flipped. Are you happy?", "The court has reconsidered... while eating it."],
	"appeal_empty": ["There's nothing to appeal. You can't appeal an empty bowl. Can you? No."],
	"appeal_jelly": ["Appeal... DENIED. Nobody knows what jelly is. Nobody."],
	"taste": ["Mmm. Tastes like a ruling.", "Needs more salt. And a lawyer.", "Hot! HOT! Still delicious."],
	"taste_empty": ["You tasted an empty bowl. Bold. Very bold."],
}
## ---------------------------------------------------------------------------

const BOWL := Vector2(800, 560)
const JUDGE := Vector2(1330, 450)

var bowl_food := ""      # what's in the bowl
var verdict := ""        # SOUP / NOT SOUP / ???
var _fly := ""           # the food in the air
var _fly_from := Vector2.ZERO
var _fly_t := -100.0
var _stamp_t := -100.0
var _stamp_due := false  # the stamp's thump plays when it lands
var _n := 0


func _init() -> void:
	super._init()
	title = "Is It Soup?"
	col = Color("ff7a59")
	for i in FOODS.size():
		items.append({"id": FOODS[i]["id"], "rect": Rect2(46.0 + (i % 2) * 230.0, 136.0 + floorf(i / 2.0) * 150.0, 216, 136)})
	items.append({"id": "taste", "rect": Rect2(640, 752, 320, 74)})
	items.append({"id": "appeal", "rect": Rect2(1180, 752, 320, 74)})
	items.append({"id": "back", "rect": BACK_RECT})


func _on_open() -> void:
	bowl_food = ""
	verdict = ""
	_fly = ""
	say(LINES["hello"])


func _food(id: String) -> Dictionary:
	for f: Dictionary in FOODS:
		if f["id"] == id:
			return f
	return {}


func _press(id: String) -> void:
	_n += 1
	match id:
		"taste":
			noise("slurp")
			say(pick(LINES["taste"] if bowl_food != "" else LINES["taste_empty"], _n))
		"appeal":
			if verdict == "" or verdict == "???":
				noise("buzz", -6.0)
				say(pick(LINES["appeal_empty"] if verdict == "" else LINES["appeal_jelly"], _n))
				return
			verdict = "NOT SOUP" if verdict == "SOUP" else "SOUP"
			_stamp_t = Game.now()
			noise("stamp")
			say(pick(LINES["appeal"], _n))
		_:
			_fly = id
			_fly_from = (items[index_of(id)]["rect"] as Rect2).get_center()
			_fly_t = Game.now()
			noise("whoosh", -6.0)


func _tick(_d: float) -> void:
	if _fly != "" and Game.now() - _fly_t > 0.55:
		var f := _food(_fly)
		bowl_food = _fly
		_fly = ""
		verdict = str(f["v"])
		_stamp_t = Game.now() + 0.25
		_stamp_due = true
		noise("splash")
		say(str(f["line"]))
	if _stamp_due and Game.now() >= _stamp_t:
		_stamp_due = false
		noise("stamp" if verdict != "???" else "boing")


func _draw_page(t: float, _fit_xf: Transform2D) -> void:
	# the pantry
	for i in FOODS.size():
		var r: Rect2 = items[i]["rect"]
		var id := str(FOODS[i]["id"])
		var on := is_sel(id)
		draw_style_box(UI.panel(Color("fff3d6") if not on else Color("fffaf0"), UI.GOLD if on else UI.INK, 22, 7 if on else 4, 0), r)
		var hop := -absf(sin(t * 8.0)) * 8.0 if on else 0.0
		if id != _fly and id != bowl_food:
			_icon(id, r.get_center() + Vector2(0, -16 + hop), 0.75, t)
		else:
			text_c(UI.font(), "(in the bowl)" if id == bowl_food else "", r.get_center() + Vector2(0, -6), 20, Color(UI.INK, 0.5), 0)
		text_c(UI.font_title(), str(FOODS[i]["label"]), Vector2(r.get_center().x, r.end.y - 14), 28, UI.INK, 0)
	# the bowl, with whatever's in it
	var broth := Color("e0542f")
	if bowl_food in ["ocean"]:
		broth = Color("3f8fe0")
	elif bowl_food in ["cereal", "icecream"]:
		broth = Color("fff6e6")
	elif bowl_food == "tea":
		broth = Color("b5793a")
	elif bowl_food == "salad":
		broth = Color("7cc66b")
	var land := clampf((Game.now() - _fly_t - 0.55) / 0.5, 0.0, 1.0)
	if bowl_food != "":
		_icon(bowl_food, BOWL + Vector2(0, -92 + 10.0 * land + sin(t * 2.0) * 3.0), 1.2, t)
	var bowl := PackedVector2Array()
	for k in 25:
		bowl.append(BOWL + Vector2(cos(PI * k / 24.0) * 190.0, -40.0 + sin(PI * k / 24.0) * 170.0))
	blob(bowl, Color("fff3d6"), 7.0)
	draw_rect(Rect2(BOWL + Vector2(-180, -58), Vector2(360, 26)), broth)
	draw_rect(Rect2(BOWL + Vector2(-180, -58), Vector2(360, 26)), UI.INK, false, 5.0)
	var shocked := Game.now() - _stamp_t < 0.6 and Game.now() > _stamp_t
	eyes(BOWL + Vector2(0, 30), 46, 22, Vector2(sin(t * 0.8), 0), shocked)
	draw_arc(BOWL + Vector2(0, 72), 26, 0.3, PI - 0.3, 12, UI.INK, 6.0, true)
	for k in 3:   # steam
		var pts := PackedVector2Array()
		for j in 10:
			pts.append(BOWL + Vector2(-60.0 + k * 60.0 + sin(t * 4.0 + j * 0.9 + k) * 8.0, -80.0 - j * 9.0))
		draw_polyline(pts, Color(1, 1, 1, 0.5), 6.0, true)
	# a food in the air
	if _fly != "":
		var u := clampf((Game.now() - _fly_t) / 0.55, 0.0, 1.0)
		var p := _fly_from.lerp(BOWL + Vector2(0, -90), u) + Vector2(0, -260.0 * sin(PI * u))
		_icon(_fly, p, 0.75 + 0.45 * u, t, u * TAU)
	# the stamp
	if verdict != "" and Game.now() >= _stamp_t:
		var k := clampf((Game.now() - _stamp_t) / 0.18, 0.0, 1.0)
		var sc := lerpf(2.4, 1.0, k)
		var c := Color("3fb98a") if verdict == "SOUP" else (UI.RED if verdict == "NOT SOUP" else Color("8f6bff"))
		draw_set_transform_matrix(_fit() * Transform2D(-0.12, Vector2(sc, sc), 0.0, Vector2(800, 236)))
		var label := verdict + ("!" if verdict == "SOUP" else "")
		var w := UI.font_title().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 76).x
		draw_style_box(UI.panel(Color(1, 1, 1, 0.92), c, 18, 10, 0), Rect2(-w * 0.5 - 30, -56, w + 60, 106))
		text_c(UI.font_title(), label, Vector2(0, 26), 76, c, 0)
		draw_set_transform_matrix(_fit())
	_judge(t)
	bubble(Rect2(1010, 130, 570, 190), JUDGE + Vector2(-30, -110), 28)
	button("taste", items[index_of("taste")]["rect"], "Taste it", Color("c0503a"))
	button("appeal", items[index_of("appeal")]["rect"], "Appeal!", Color("6a2340"))


## Judge Ladle: a soup ladle in a curly court wig, with a gavel.
func _judge(t: float) -> void:
	var bang := clampf(1.0 - (Game.now() - _stamp_t) / 0.4, 0.0, 1.0) if Game.now() >= _stamp_t else 0.0
	var c := JUDGE + Vector2(0, sin(t * 1.5) * 4.0)
	draw_line(c + Vector2(0, 60), c + Vector2(10, 290), UI.INK, 34.0)
	draw_line(c + Vector2(0, 60), c + Vector2(10, 290), Color("c9cfdc"), 22.0)
	# gavel arm
	var a := -0.9 + bang * 1.4 * absf(sin(bang * PI))
	var hand := c + Vector2(70, 150)
	draw_line(c + Vector2(10, 140), hand, UI.INK, 12.0)
	var head := hand + Vector2.from_angle(a - PI * 0.5) * 70.0
	draw_line(hand, head, UI.INK, 12.0)
	draw_line(hand, head, Color("8a5a2b"), 6.0)
	draw_set_transform_matrix(_fit() * Transform2D(a, Vector2.ONE, 0.0, head))
	draw_style_box(UI.panel(Color("8a5a2b"), UI.INK, 8, 5, 0), Rect2(-36, -18, 72, 36))
	draw_set_transform_matrix(_fit())
	# wig curls
	for k in 9:
		var ang := PI * 0.95 + PI * 1.1 * k / 8.0
		disc(c + Vector2(cos(ang) * 92.0, sin(ang) * 84.0 + 6.0), 24, Color("f4f1e8"), 4.0)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			disc(c + Vector2(s * 96, 30 + k * 34), 20, Color("f4f1e8"), 4.0)
	disc(c, 82, Color("c9cfdc"), 6.0)
	draw_arc(c + Vector2(-28, -26), 40, PI * 1.1, PI * 1.6, 10, Color(1, 1, 1, 0.8), 8.0)
	var stern := bang > 0.0
	eyes(c + Vector2(0, -6), 30, 15, Vector2(-0.6, 0), false)
	for s: float in [-1.0, 1.0]:
		draw_line(c + Vector2(s * 14, -30 - (0.0 if stern else 6.0)), c + Vector2(s * 48, -38 + (10.0 if stern else 0.0)), UI.INK, 7.0, true)
	if stern:
		draw_line(c + Vector2(-20, 40), c + Vector2(20, 40), UI.INK, 6.0)
	else:
		draw_arc(c + Vector2(0, 26), 20, 0.3, PI - 0.3, 10, UI.INK, 6.0, true)


## Little food pictures. `rot` spins it (in flight).
func _icon(id: String, c: Vector2, s: float, t: float, rot: float = 0.0) -> void:
	draw_set_transform_matrix(_fit() * Transform2D(rot, Vector2(s, s), 0.0, c))
	match id:
		"cereal":
			var b := PackedVector2Array()
			for k in 13:
				b.append(Vector2(cos(PI * k / 12.0) * 56.0, -6.0 + sin(PI * k / 12.0) * 40.0))
			blob(b, Color("5b8def"))
			draw_rect(Rect2(-54, -14, 108, 10), Color("fff6e6"))
			for k in 5:
				draw_arc(Vector2(-36 + k * 18, -18 - (k % 2) * 6), 8, 0.0, TAU, 12, [Color("ff5c6c"), Color("ffd23f"), Color("6fdc6a")][k % 3], 5.0)
		"icecream":
			blob(PackedVector2Array([Vector2(-26, -4), Vector2(26, -4), Vector2(0, 54)]), Color("e8a85a"))
			disc(Vector2(0, -22), 26, Color("ffb3cf"))
			disc(Vector2(0, -46), 20, Color("fff3d6"))
			draw_line(Vector2(20, -10), Vector2(22, 8 + sin(t * 3.0) * 4.0), Color("ffb3cf"), 7.0)
		"ocean":
			var w := PackedVector2Array([Vector2(-56, 40), Vector2(56, 40)])
			for k in 15:
				var x := 56.0 - 112.0 * k / 14.0
				w.append(Vector2(x, -6.0 + sin(x * 0.12 + t * 3.0) * 10.0))
			blob(w, Color("3f8fe0"))
			blob(PackedVector2Array([Vector2(-6, 14), Vector2(14, 6), Vector2(14, 22)]), Color("ffd23f"), 3.0)
		"sandwich":
			draw_style_box(UI.panel(Color("e8c27a"), UI.INK, 14, 5, 0), Rect2(-54, 10, 108, 26))
			draw_rect(Rect2(-52, 0, 104, 10), Color("6fdc6a"))
			draw_rect(Rect2(-50, -8, 100, 8), Color("ff5c6c"))
			draw_style_box(UI.panel(Color("e8c27a"), UI.INK, 14, 5, 0), Rect2(-54, -36, 108, 28))
		"hotdog":
			blob(ellipse(Vector2(0, -6), 66, 12), Color("c8553d"))   # the sausage, poking out both ends
			var m := PackedVector2Array()
			for k in 9:
				m.append(Vector2(-40 + k * 10, -10 + (4 if k % 2 == 0 else -4)))
			draw_polyline(m, Color("ffd23f"), 4.0, true)
			var bun := PackedVector2Array()
			for k in 13:
				bun.append(Vector2(cos(PI * k / 12.0) * 54.0, -2.0 + sin(PI * k / 12.0) * 26.0))
			blob(bun, Color("e8c27a"))   # the bun, cradling it
		"salad":
			for k in 6:
				disc(Vector2(-34 + k * 14, -10 - (k % 2) * 10), 14, Color("6fdc6a").darkened(0.1 * (k % 3)), 3.0)
			var b2 := PackedVector2Array()
			for k in 13:
				b2.append(Vector2(cos(PI * k / 12.0) * 56.0, -4.0 + sin(PI * k / 12.0) * 38.0))
			blob(b2, Color("fff3d6"))
		"tea":
			draw_arc(Vector2(44, 6), 16, -PI * 0.5, PI * 0.5, 12, UI.INK, 8.0)
			draw_style_box(UI.panel(Color("ffffff"), UI.INK, 12, 5, 0), Rect2(-40, -20, 84, 58))
			draw_rect(Rect2(-34, -14, 72, 8), Color("b5793a"))
			for k in 2:
				var pts := PackedVector2Array()
				for j in 6:
					pts.append(Vector2(-12 + k * 20 + sin(t * 5.0 + j + k) * 4.0, -30.0 - j * 7.0))
				draw_polyline(pts, Color(1, 1, 1, 0.8), 4.0, true)
		"jelly":
			var j2 := sin(t * 9.0) * 0.08
			draw_set_transform_matrix(_fit() * Transform2D(rot, Vector2(s * (1.0 + j2), s * (1.0 - j2)), 0.0, c + Vector2(0, 30 * s)) * Transform2D(0.0, Vector2.ONE, 0.0, Vector2(0, -30)))
			var d := PackedVector2Array()
			for k in 17:
				d.append(Vector2(cos(PI + PI * k / 16.0) * 50.0, 30.0 + sin(PI + PI * k / 16.0) * 66.0))
			blob(d, Color("ff4f7a"))
			draw_colored_polygon(ellipse(Vector2(-18, -6), 8, 14, 12), Color(1, 1, 1, 0.6))
	draw_set_transform_matrix(_fit())
