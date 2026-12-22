extends "res://scripts/jb_page.gd"
## JohnBOX toy page: GRANDMA'S GROUP CHAT. A fake phone. Tap a reply and
## autocorrect mangles it a moment after it's sent; then Grandma types...
## and types... and answers. Send a thumbs up and get forty-seven back.
## Call her and she picks up the wrong thing.

## WRITING NEEDED ------------------------------------------------------------
## Placeholder jokes (listed in WRITING_NEEDED.md under "Grandma's Group Chat").
## REPLIES: the button, what autocorrect turns it into, and Grandma's answer.
const REPLIES := [
	{"id": "love", "text": "Love you!", "oops": "Love yogurt!", "gma": "Love yogurt too sweetie!! Which flavour"},
	{"id": "eat", "text": "Did you eat?", "oops": "Did you eat a canoe?", "gma": "Not today. I had soup. I checked, it was soup."},
	{"id": "way", "text": "On my way!", "oops": "On my waffle!", "gma": "Bring the waffle!! Drive safe!! Love, Grandma (this is Grandma)"},
	{"id": "later", "text": "Call me later", "oops": "Cool me lettuce", "gma": "OK sweetie I put the lettuce in the fridge"},
]
const LINES := {
	"start": ["HELLO FAMILY this is Grandma", "how do I make the letters small"],
	"thumbs_after": ["oops", "how do I stop the thumbs", "THE THUMBS WON'T STOP"],
	"call": ["HELLO?? IS THIS THE TELEVISION??", "I can't hear you, I'm on the phone!", "Hold on, I'll call you back on the fridge."],
}
## ---------------------------------------------------------------------------

const PHONE := Rect2(590, 124, 420, 708)
const SCREEN := Rect2(608, 178, 384, 600)
const GMA := Vector2(420, 690)

var messages: Array = []   # [{"me": bool, "text", "oops", "t", "thumbs": int}]
var typing := false
var _queue: Array = []     # [{"at": time, "do": what, ...}]
var _call_t := -100.0
var _rain_t := -100.0
var _n := 0


func _init() -> void:
	super._init()
	title = "Grandma's Group Chat"
	col = Color("3fb98a")
	for k in REPLIES.size():
		items.append({"id": REPLIES[k]["id"], "rect": Rect2(1080, 160.0 + k * 118.0, 460, 100)})
	items.append({"id": "thumbs", "rect": Rect2(60, 160, 460, 100)})
	items.append({"id": "call", "rect": Rect2(60, 278, 460, 100)})
	items.append({"id": "back", "rect": BACK_RECT})


func _on_open() -> void:
	messages.clear()
	_queue.clear()
	typing = false
	_call_t = -100.0
	var now: float = Game.now()
	_post(false, str(LINES["start"][0]), now - 3.0)
	_post(false, str(LINES["start"][1]), now - 2.0)
	messages.append({"me": false, "text": "", "oops": "", "t": now - 1.0, "thumbs": 3})
	_say = ""


func _post(me: bool, text: String, t: float, oops: String = "") -> void:
	messages.append({"me": me, "text": text, "oops": oops, "t": t, "thumbs": 0})
	if messages.size() > 30:
		messages.pop_front()


func _later(delay: float, what: String, data: Variant = null) -> void:
	_queue.append({"at": Game.now() + delay, "do": what, "data": data})


func _press(id: String) -> void:
	_n += 1
	var now: float = Game.now()
	match id:
		"thumbs":
			messages.append({"me": true, "text": "", "oops": "", "t": now, "thumbs": 1})
			noise("pop", -4.0)
			_later(0.6, "typing")
			_later(1.8, "thumbs", 47)
			_later(3.2, "gma", pick(LINES["thumbs_after"], _n))
		"call":
			_call_t = now
			noise("ring", -6.0)
			_later(1.4, "say", pick(LINES["call"], _n))
		_:
			for r: Dictionary in REPLIES:
				if r["id"] == id:
					_post(true, str(r["text"]), now, str(r["oops"]))
					noise("pop", -4.0)
					_later(0.8, "oops")
					_later(1.6, "typing")
					_later(3.4, "gma", str(r["gma"]))


func _tick(_d: float) -> void:
	var now: float = Game.now()
	if _say != "" and now - _say_t > 6.0:
		_say = ""   # Grandma's call line fades away
	var i := 0
	while i < _queue.size():
		var q: Dictionary = _queue[i]
		if now < float(q["at"]):
			i += 1
			continue
		_queue.remove_at(i)
		match str(q["do"]):
			"oops":
				noise("boing", -8.0)
			"typing":
				typing = true
			"thumbs":
				typing = false
				messages.append({"me": false, "text": "", "oops": "", "t": now, "thumbs": int(q["data"])})
				_rain_t = now
				noise("giggle", -4.0)
			"gma":
				typing = false
				_post(false, str(q["data"]), now)
				noise("ding", -6.0)
			"say":
				say(str(q["data"]))
				noise("blip", -2.0)


func _draw_page(t: float, _fit_xf: Transform2D) -> void:
	var now: float = Game.now()
	var ring := now - _call_t < 1.4
	# the phone
	draw_style_box(UI.panel(Color("2b2f4a"), UI.INK, 44, 7, 0), PHONE)
	draw_style_box(UI.panel(Color("eef6f2"), UI.INK, 16, 3, 0), SCREEN)
	draw_rect(Rect2(SCREEN.position, Vector2(SCREEN.size.x, 62)), Color("3fb98a"))
	UI.draw_text(self, UI.font_title(), SCREEN.position + Vector2(18, 36), "Family Chat", 30, Color.WHITE, 6)
	UI.draw_text(self, UI.font(), SCREEN.position + Vector2(20, 56), "Grandma, you and 14 others", 17, Color(1, 1, 1, 0.9), 0)
	_messages(t)
	# typing dots and the input bar
	var bar := Rect2(SCREEN.position.x + 12, SCREEN.end.y - 54, SCREEN.size.x - 24, 42)
	draw_style_box(UI.panel(Color.WHITE, Color(UI.INK, 0.4), 20, 2, 0), bar)
	if typing:
		UI.draw_text(self, UI.font(), bar.position + Vector2(14, -12), "Grandma is typing", 18, Color(UI.INK, 0.6), 0)
		for k in 3:
			draw_circle(bar.position + Vector2(176 + k * 14, -18 - absf(sin(t * 6.0 + k)) * 6.0), 4.5, Color(UI.INK, 0.6))
	UI.draw_text(self, UI.font(), bar.position + Vector2(16, 28), "Message", 20, Color(UI.INK, 0.35), 0)
	# a call in progress
	if now - _call_t < 5.0:
		draw_rect(SCREEN, Color(0.1, 0.1, 0.2, 0.92))
		_grandma(SCREEN.get_center() + Vector2(0, -60), 1.2, t, true)
		var wob := sin(t * 50.0) * 4.0 if ring else 0.0
		text_c(UI.font_title(), "Calling Grandma..." if ring else "Grandma", SCREEN.get_center() + Vector2(wob, 110), 34, Color.WHITE, 6)
		if not ring:
			text_c(UI.font(), "0:%02d" % int(now - _call_t - 1.4), SCREEN.get_center() + Vector2(0, 150), 24, Color(1, 1, 1, 0.7), 0)
	draw_set_transform_matrix(_fit())
	# thumbs raining across the screen
	var rain := now - _rain_t
	if rain < 2.2:
		for k in 24:
			var x := fposmod(k * 173.0, 1600.0)
			var y := -80.0 + rain * (420.0 + (k % 5) * 90.0) - (k % 7) * 60.0
			_thumb(Vector2(x, y), 1.4 + (k % 3) * 0.4, sin(k + rain * 4.0) * 0.4)
	# buttons
	for r: Dictionary in REPLIES:
		button(str(r["id"]), items[index_of(str(r["id"]))]["rect"], str(r["text"]), Color("2f8f6a"), 36)
	button("thumbs", items[index_of("thumbs")]["rect"], "Send a thumbs up", Color("5b8def"), 32)
	_thumb(items[index_of("thumbs")]["rect"].position + Vector2(44, 50), 1.0, -0.2)
	button("call", items[index_of("call")]["rect"], "Call Grandma", Color("6a4bc0"), 32)
	text_c(UI.font(), "Tap a reply!", Vector2(1310, 140), 26, Color.WHITE, 6)
	_grandma(GMA, 1.0, t, now - _call_t < 5.0 and not ring)
	bubble(Rect2(40, 410, 520, 150), GMA + Vector2(0, -80), 28)


func _messages(t: float) -> void:
	var now: float = Game.now()
	var f: Font = UI.font()
	var y := SCREEN.end.y - 82.0
	var top := SCREEN.position.y + 70.0
	for i in range(messages.size() - 1, -1, -1):
		var m: Dictionary = messages[i]
		var me: bool = m["me"]
		var age: float = now - float(m["t"])
		var txt := str(m["text"])
		var fixed := str(m["oops"]) != "" and age > 0.8
		if fixed:
			txt = str(m["oops"])
		var h := 0.0
		var lines := PackedStringArray()
		var nth := int(m["thumbs"])
		if nth > 0:
			h = 50.0 if nth <= 6 else 86.0
		else:
			lines = wrap_text(txt, f, 22, 250)
			h = lines.size() * 27.0 + 18.0
		if fixed and age < 4.0:
			h += 18.0
		y -= h
		if y < top:
			break
		var w := 278.0
		if nth > 0:
			w = minf(278.0, 26.0 + mini(nth, 6) * 40.0)
		else:
			w = 0.0
			for ln in lines:
				w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
			w += 28.0
		var pop := clampf(age / 0.2, 0.0, 1.0)
		var x := SCREEN.end.x - 16.0 - w if me else SCREEN.position.x + 16.0
		var r := Rect2(x, y, w * pop, h - 8.0)
		draw_style_box(UI.panel(Color("bfe9ff") if me else Color.WHITE, Color(UI.INK, 0.5), 16, 2, 0), r)
		if pop >= 1.0:
			if nth > 0:
				var shown := mini(nth, 12) if nth <= 12 else 11
				for k in shown:
					_thumb(r.position + Vector2(28 + (k % 6) * 40, 22 + floorf(k / 6.0) * 36), 0.8, 0.0)
				if nth > 12:
					UI.draw_text(self, UI.font_title(), r.position + Vector2(5 * 40 + 8, 22 + 36 + 8), "x%d" % nth, 22, UI.RED, 4)
			else:
				var ly := y + 26.0
				for ln in lines:
					draw_string(f, Vector2(x + 14, ly), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.INK)
					ly += 27.0
				if fixed and age < 4.0:
					draw_string(f, Vector2(x + 14, ly - 4), "(autocorrected)", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UI.RED, 0.8))
					if age < 1.1:
						var sp := r.end - Vector2(10, h - 12)
						for k in 4:
							draw_line(sp, sp + Vector2.from_angle(k * PI * 0.5 + t * 4.0) * 16.0, UI.GOLD, 4.0)
		y -= 6.0


## A thumbs-up: a fist with curled fingers and a big thumb pointing up.
func _thumb(c: Vector2, s: float, rot: float) -> void:
	draw_set_transform_matrix(_fit() * Transform2D(rot, Vector2(s, s), 0.0, c))
	var y := Color("ffcc4d")
	draw_rect(Rect2(-19, -4, 8, 22), Color("5b8def"))          # sleeve cuff
	draw_rect(Rect2(-19, -4, 8, 22), UI.INK, false, 2.0)
	draw_style_box(UI.panel(y, UI.INK, 7, 2, 0), Rect2(-12, -4, 26, 22))   # fist
	for k in 3:   # curled fingers, stacked on the right
		draw_style_box(UI.panel(y.darkened(0.06), UI.INK, 5, 2, 0), Rect2(6, -3 + k * 7, 12, 7))
	draw_set_transform_matrix(_fit() * Transform2D(rot, Vector2(s, s), 0.0, c) * Transform2D(-0.35, Vector2.ONE, 0.0, Vector2(-6, -2)))
	draw_style_box(UI.panel(y, UI.INK, 5, 2, 0), Rect2(-5, -16, 10, 18))   # the thumb, tilted up and out
	draw_set_transform_matrix(_fit())


## Grandma: grey bun, big round glasses, a cardigan, squinting at her phone.
func _grandma(c: Vector2, s: float, t: float, talking: bool) -> void:
	draw_set_transform_matrix(_fit() * Transform2D(sin(t * 1.3) * 0.04, Vector2(s, s), 0.0, c))
	blob(PackedVector2Array([Vector2(-70, 60), Vector2(70, 60), Vector2(60, 20), Vector2(-60, 20)]), Color("c86b98"), 5.0)
	disc(Vector2(0, -78), 26, Color("d8d8e4"))
	disc(Vector2(0, -20), 56, Color("ffd8b8"))
	blob(PackedVector2Array([Vector2(-58, -24), Vector2(-50, -62), Vector2(-20, -76), Vector2(20, -76), Vector2(50, -62), Vector2(58, -24), Vector2(36, -50), Vector2(-36, -50)]), Color("d8d8e4"), 4.0)
	for sx: float in [-1.0, 1.0]:
		draw_arc(Vector2(sx * 22, -20), 17, 0, TAU, 20, UI.INK, 4.0)
		draw_circle(Vector2(sx * 22, -20), 5, UI.INK)
	draw_line(Vector2(-5, -20), Vector2(5, -20), UI.INK, 4.0)
	for sx: float in [-1.0, 1.0]:
		draw_circle(Vector2(sx * 36, 4), 8, Color(1.0, 0.5, 0.55, 0.45))
	if talking:
		blob(ellipse(Vector2(0, 14), 12, 6.0 + absf(sin(t * 14.0)) * 8.0, 12), Color("7a1f3d"), 3.0)
	else:
		draw_arc(Vector2(0, 6), 14, 0.3, PI - 0.3, 10, UI.INK, 4.0, true)
	draw_set_transform_matrix(_fit())
