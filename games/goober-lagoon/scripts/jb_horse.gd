extends "res://scripts/jb_page.gd"
## JohnBOX toy page: DRAW A HORSE. Scribble on the canvas (choose it, then
## move the pen with the stick / arrows and hold confirm to draw; or just drag
## with the mouse), pick an ink, then Judge Hoofington (a badly drawn horse
## in spectacles) rates it ridiculously. A nine-second timer counts down and
## nobody minds when it runs out.

## WRITING NEEDED ------------------------------------------------------------
## Placeholder jokes (listed in WRITING_NEEDED.md under "Draw a Horse").
## RATINGS: [what the judge says, what the score card says].
const RATINGS := [
	["That's a table with feelings. Lovely table.", "6/10"],
	["Five legs. Bold choice. I respect it.", "8 out of 5"],
	["Neigh? Nay. ...Okay, maybe neigh.", "3 hooves"],
	["I see a horse. I also see a potato. Mostly potato.", "7/10 potato"],
	["Is that... me? I'm SO handsome. Frame it.", "11/10"],
]
const LINES := {
	"hello": "Draw a horse! From memory! You have nine seconds! (Take as long as you like.)",
	"empty": "An invisible horse. Majestic. Mysterious. Ten out of ten ghosts.",
	"empty_card": "10/10 ghosts",
	"start": "The pen is yours. Hold the button to draw!",
	"times_up": "TIME'S UP! (Keep going. Nobody's checking.)",
	"clear": ["A fresh start. Like a newborn foal.", "Gone! Like it never happened. Like my dignity."],
	"ink": ["Ooh, {ink}! A classic horse colour.", "{ink}? Daring. I like daring.", "{ink} ink! Very horse. Very you."],
}
## ---------------------------------------------------------------------------

const CANVAS := Rect2(330, 136, 760, 580)
const JUDGE := Vector2(1330, 560)
const INKS := [["brown", "Brown", "8a5a2b"], ["black", "Black", "1c1830"], ["pink", "Pink", "ff6fae"], ["blue", "Blue", "3a7be0"]]
const SECONDS := 9.0
const MAX_POINTS := 6000

var drawing := false     # pad/keys: the pen is on the canvas
var pen := Vector2.ZERO
var strokes: Array = []  # [{"pts": PackedVector2Array, "c": Color}]
var ink := Color("8a5a2b")
var card := ""           # the judge's score card
var _pen_down := false
var _need_release := false  # the press that picked up the pen doesn't draw
var _mouse_down := false
var _t0 := -1.0          # when the first line was drawn (the timer)
var _said_up := false
var _scrib_t := 0.0
var _card_t := -100.0
var _n := 0


func _init() -> void:
	super._init()
	title = "Draw a Horse"
	col = Color("5b8def")
	items.append({"id": "canvas", "rect": CANVAS})
	for k in INKS.size():
		items.append({"id": "ink_" + str(INKS[k][0]), "rect": Rect2(56, 150.0 + k * 106.0, 230, 90)})
	items.append({"id": "clear", "rect": Rect2(56, 600, 230, 90)})
	items.append({"id": "judge", "rect": Rect2(1180, 752, 340, 74)})
	items.append({"id": "back", "rect": BACK_RECT})


func _on_open() -> void:
	drawing = false
	card = ""
	_t0 = -1.0
	_said_up = false
	say(LINES["hello"])


func hints() -> Array:
	if drawing:
		return [["nav", "Move pen"], ["confirm", "Hold to draw"], ["cancel", "Stop drawing"]]
	return super.hints()


func point_count() -> int:
	var n := 0
	for s: Dictionary in strokes:
		n += (s["pts"] as PackedVector2Array).size()
	return n


func nav(a: String) -> void:
	if not drawing:
		super.nav(a)


func choose() -> void:
	if drawing:
		return   # the pen draws while confirm is held (_tick)
	super.choose()


func cancel() -> void:
	if drawing:
		drawing = false
		_pen_down = false
		UI.play_ui("back")
		hints_changed.emit()
		return
	super.cancel()


func _press(id: String) -> void:
	_n += 1
	match id:
		"canvas":
			drawing = true
			pen = CANVAS.get_center()
			_pen_down = false
			_need_release = true
			noise("pop", -6.0)
			say(LINES["start"])
			hints_changed.emit()
		"clear":
			strokes.clear()
			card = ""
			_t0 = -1.0
			_said_up = false
			noise("whoosh")
			say(pick(LINES["clear"], _n))
		"judge":
			_card_t = Game.now()
			noise("whinny")
			if point_count() < 3:
				card = LINES["empty_card"]
				say(LINES["empty"])
			else:
				var r: Array = RATINGS[(_n + point_count()) % RATINGS.size()]
				card = str(r[1])
				say(str(r[0]))
		_:
			for k in INKS:
				if id == "ink_" + str(k[0]):
					ink = Color(str(k[2]))
					noise("ding", -8.0)
					say(pick(LINES["ink"], _n).replace("{ink}", str(k[1])))


func _add_point(p: Vector2, fresh: bool) -> void:
	if point_count() >= MAX_POINTS:
		return
	p = Vector2(clampf(p.x, CANVAS.position.x + 6, CANVAS.end.x - 6), clampf(p.y, CANVAS.position.y + 6, CANVAS.end.y - 6))
	if fresh or strokes.is_empty():
		strokes.append({"pts": PackedVector2Array([p]), "c": ink})
	else:
		var pts: PackedVector2Array = strokes[-1]["pts"]
		if pts[pts.size() - 1].distance_to(p) < 3.0:
			return
		pts.append(p)
		strokes[-1]["pts"] = pts
	if _t0 < 0.0:
		_t0 = Game.now()
	if Game.now() - _scrib_t > 0.11:
		_scrib_t = Game.now()
		noise("scribble", -12.0)


func _tick(d: float) -> void:
	if drawing:
		var v := Input.get_vector("nav_left", "nav_right", "nav_up", "nav_down")
		pen += v * 560.0 * minf(d, 1.0 / 20.0)
		pen = Vector2(clampf(pen.x, CANVAS.position.x + 6, CANVAS.end.x - 6), clampf(pen.y, CANVAS.position.y + 6, CANVAS.end.y - 6))
		var down := Input.is_action_pressed("confirm") or Input.is_action_pressed("jump")
		if not down:
			_need_release = false
		down = down and not _need_release
		if down:
			_add_point(pen, not _pen_down)
		_pen_down = down
	if _t0 >= 0.0 and not _said_up and Game.now() - _t0 > SECONDS:
		_said_up = true
		noise("ding", -6.0)
		say(LINES["times_up"])


func _mouse(e: InputEvent, q: Vector2) -> bool:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and CANVAS.has_point(q):
			if Game.hud != null:
				Game.hud._title_ok()   # the click is a pen stroke, not a confirm
			sel = index_of("canvas")
			_mouse_down = true
			_add_point(q, true)
			return true
		if not e.pressed and _mouse_down:
			_mouse_down = false
			return true
	elif e is InputEventMouseMotion and _mouse_down:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_add_point(q, false)
		else:
			_mouse_down = false
		return true
	return false


func _draw_page(t: float, _fit_xf: Transform2D) -> void:
	# canvas
	draw_style_box(UI.panel(Color("fffdf6"), UI.INK, 16, 6, 0), CANVAS)
	if is_sel("canvas") and not drawing:
		cursor(CANVAS, t)
	if strokes.is_empty():
		text_c(UI.font_title(), "Draw a horse here!", CANVAS.get_center() + Vector2(0, 14), 44, Color(UI.INK, 0.18), 0)
	for s: Dictionary in strokes:
		var pts: PackedVector2Array = s["pts"]
		if pts.size() == 1:
			draw_circle(pts[0], 5.0, s["c"])
		else:
			draw_polyline(pts, s["c"], 10.0, true)
	# the timer
	if _t0 >= 0.0:
		var left := maxf(0.0, SECONDS - (Game.now() - _t0))
		var c := UI.RED if left < 3.0 else UI.INK
		draw_circle(CANVAS.end - Vector2(46, CANVAS.size.y - 46), 34, Color.WHITE)
		draw_arc(CANVAS.end - Vector2(46, CANVAS.size.y - 46), 34, 0, TAU, 24, c, 5.0)
		text_c(UI.font_title(), str(ceili(left)) if left > 0.0 else "0!", CANVAS.end - Vector2(46, CANVAS.size.y - 60), 34, c, 0)
	# the pen
	if drawing:
		var p := pen
		draw_circle(p, 13, UI.INK)
		draw_circle(p, 9, ink)
		draw_line(p + Vector2(10, -10), p + Vector2(46, -64), UI.INK, 14.0)
		draw_line(p + Vector2(10, -10), p + Vector2(46, -64), UI.GOLD, 8.0)
		text_c(UI.font(), "Drawing! Hold to draw, Back to stop", Vector2(CANVAS.get_center().x, CANVAS.end.y + 34), 24, Color.WHITE, 6)
	# inks + clear
	for k in INKS.size():
		var id := "ink_" + str(INKS[k][0])
		var r: Rect2 = items[index_of(id)]["rect"]
		var c2 := Color(str(INKS[k][2]))
		var on := is_sel(id)
		draw_style_box(UI.panel(Color("fff3d6"), UI.GOLD if on else UI.INK, 20, 7 if on else 4, 0), r)
		var wob := sin(t * 10.0) * 4.0 if on else 0.0
		disc(r.position + Vector2(48, 45 + wob), 26, c2)
		if ink == c2:
			draw_arc(r.position + Vector2(48, 45 + wob), 33, 0, TAU, 24, UI.GOLD, 5.0)
		UI.draw_text(self, UI.font_title(), r.position + Vector2(90, 58), str(INKS[k][1]), 32, UI.INK, 0)
	button("clear", items[index_of("clear")]["rect"], "Clear", Color("c0503a"))
	_judge(t)
	bubble(Rect2(1110, 128, 470, 230), JUDGE + Vector2(-30, -150), 27)
	button("judge", items[index_of("judge")]["rect"], "Judge it!", Color("3a5bb0"))


## Judge Hoofington: drawn exactly as well as the game deserves, plus specs.
func _judge(t: float) -> void:
	var k := clampf(1.0 - (Game.now() - _card_t) / 0.8, 0.0, 1.0)
	var c := JUDGE + Vector2(0, -absf(sin((Game.now() - _card_t) * 12.0)) * 30.0 * k)
	for lx: float in [-60.0, -34.0, 28.0, 52.0, 72.0]:
		draw_line(c + Vector2(lx, 24), c + Vector2(lx - 6, 110), UI.INK, 10.0)
	draw_rect(Rect2(c + Vector2(-82, -34), Vector2(162, 64)), UI.INK)
	draw_rect(Rect2(c + Vector2(-74, -26), Vector2(146, 48)), Color("c98a4b"))
	var neck_top := c + Vector2(88, -112)
	draw_line(c + Vector2(60, -24), neck_top, UI.INK, 34.0)
	draw_line(c + Vector2(60, -24), neck_top, Color("c98a4b"), 20.0)
	draw_line(c + Vector2(-80, -20), c + Vector2(-116, 26 + sin(t * 4.0) * 8.0), UI.INK, 9.0)
	eyes(neck_top + Vector2(0, -6), 20, 15, Vector2(-0.8, 0.2), k > 0.5)
	for s: float in [-1.0, 1.0]:   # spectacles
		draw_arc(neck_top + Vector2(s * 20, -6), 21, 0, TAU, 20, UI.GOLD, 4.0)
	draw_line(neck_top + Vector2(-2, -6), neck_top + Vector2(2, -6), UI.GOLD, 4.0)
	# the score card
	if card != "":
		var up := clampf((Game.now() - _card_t) / 0.25, 0.0, 1.0)
		var cc := c + Vector2(-200, -50 - 30.0 * up)
		draw_line(c + Vector2(-70, -10), cc + Vector2(40, 40), UI.INK, 8.0)
		var w := maxf(150.0, UI.font_title().get_string_size(card, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 40.0)
		draw_set_transform_matrix(_fit() * Transform2D(sin(t * 3.0) * 0.06, Vector2.ONE * up, 0.0, cc))
		draw_style_box(UI.panel(Color.WHITE, UI.INK, 12, 5, 0), Rect2(-w * 0.5, -44, w, 88))
		text_c(UI.font_title(), card, Vector2(0, 14), 40, UI.RED, 0)
		draw_set_transform_matrix(_fit())
