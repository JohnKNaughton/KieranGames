extends "res://scripts/jb_page.gd"
## JohnBOX toy page: THE POTATO KNOWS. A potato with a worrying number of
## eyes asks you things. Answer Yes, No, or plead the fries; it decides
## whether you lied. Poke it to open another eye; offer it butter to make it
## forget everything.

## WRITING NEEDED ------------------------------------------------------------
## Placeholder jokes (listed in WRITING_NEEDED.md under "The Potato Knows").
## QUESTIONS: the question, then [verdict, reaction] for Yes and for No.
## A verdict is LIAR! or TRUTH.
const QUESTIONS := [
	{"q": "Did you eat the last cookie?", "yes": ["TRUTH", "Honesty! The potato respects that. The potato is also hungry."], "no": ["LIAR!", "LIAR! There are crumbs on your soul."]},
	{"q": "Are you a potato?", "yes": ["LIAR!", "LIAR! There is only ONE potato in this room."], "no": ["TRUTH", "Correct. You are merely a person. How sad for you."]},
	{"q": "Have you ever pretended to laugh at a joke?", "yes": ["TRUTH", "We all have. Ha. Ha. Ha."], "no": ["LIAR!", "LIAR! You laughed at MY joke. It wasn't even funny."]},
	{"q": "Do you floss every single day?", "yes": ["LIAR!", "LIAR! The potato has seen your teeth. With ALL of its eyes."], "no": ["TRUTH", "Thank you for your honesty. Please floss."]},
	{"q": "Is this your first time talking to a potato?", "yes": ["LIAR!", "LIAR! We met at dinner. You put gravy on me."], "no": ["TRUTH", "Welcome back, old friend."]},
	{"q": "Do you think the potato is handsome?", "yes": ["TRUTH", "The potato knows. The potato blushes. In starch."], "no": ["LIAR!", "LIAR! Nobody can resist these eyes. All eleven of them."]},
]
const LINES := {
	"plead": ["The fries?! My cousins?! How DARE you.", "Pleading the fries is not allowed in Potato Court.", "The potato will allow it. This once. Crispy."],
	"poke": ["Hee hee! That tickles. Oh look, another eye.", "Stop it! ...Do it again.", "Boop. Now I can see EVEN MORE of you."],
	"poke_full": ["No more room for eyes. The potato is fully watching you."],
	"butter": ["Ooh. Butter. The potato forgets everything. What were we talking about?", "Bribery! ...It's working. Carry on."],
	"next": ["New question. The potato is watching.", "Next! The potato never blinks. Well. Rarely."],
}
## ---------------------------------------------------------------------------

const SPUD := Vector2(800, 520)
const EYE_SPOTS := [Vector2(-60, -60), Vector2(60, -60), Vector2(0, -150), Vector2(-120, 30), Vector2(120, 20), Vector2(-40, 120),
	Vector2(70, 130), Vector2(-110, -140), Vector2(110, -130), Vector2(-150, -40), Vector2(150, -50), Vector2(-150, 100), Vector2(-90, 190), Vector2(90, 200)]

var q := 0
var verdict := ""        # LIAR! / TRUTH / "" (shows as a stamp)
var eyes_open := 2
var _verdict_t := -100.0
var _butter_t := -100.0
var _n := 0


func _init() -> void:
	super._init()
	title = "The Potato Knows"
	col = Color("f2b632")
	items.append({"id": "spud", "rect": Rect2(600, 280, 400, 470)})
	items.append({"id": "yes", "rect": Rect2(1200, 300, 340, 100)})
	items.append({"id": "no", "rect": Rect2(1200, 430, 340, 100)})
	items.append({"id": "plead", "rect": Rect2(1200, 560, 340, 100)})
	items.append({"id": "butter", "rect": Rect2(60, 330, 340, 100)})
	items.append({"id": "next", "rect": Rect2(60, 460, 340, 100)})
	items.append({"id": "back", "rect": BACK_RECT})


func _on_open() -> void:
	verdict = ""
	sel = index_of("yes")
	say(str(QUESTIONS[q]["q"]))


func _press(id: String) -> void:
	_n += 1
	match id:
		"yes", "no":
			var r: Array = QUESTIONS[q][id]
			verdict = str(r[0])
			_verdict_t = Game.now()
			say(str(r[1]))
			noise("trombone" if verdict == "LIAR!" else "tada", -4.0)
			if verdict == "LIAR!":
				noise("gasp", -6.0)
		"plead":
			verdict = ""
			noise("gasp")
			say(pick(LINES["plead"], _n))
		"spud":
			noise("giggle")
			if eyes_open < EYE_SPOTS.size():
				eyes_open += 1
				say(pick(LINES["poke"], _n))
			else:
				say(pick(LINES["poke_full"], _n))
		"butter":
			_butter_t = Game.now()
			verdict = ""
			noise("slurp")
			say(pick(LINES["butter"], _n))
		"next":
			q = (q + 1) % QUESTIONS.size()
			verdict = ""
			noise("whoosh", -6.0)
			say(str(QUESTIONS[q]["q"]))


func _draw_page(t: float, _fit_xf: Transform2D) -> void:
	var liar := verdict == "LIAR!" and Game.now() - _verdict_t < 3.0
	var buttered := Game.now() - _butter_t < 2.5
	var shake := sin(t * 40.0) * 6.0 * maxf(0.0, 1.0 - (Game.now() - _verdict_t) / 0.6) if verdict == "LIAR!" else 0.0
	var poke := maxf(0.0, 1.0 - since("spud") / 0.5)
	var c := SPUD + Vector2(shake, sin(t * 1.4) * 5.0)
	var sq := 1.0 + 0.08 * poke * sin(since("spud") * 30.0)
	if is_sel("spud"):
		cursor(Rect2(c - Vector2(200, 240), Vector2(400, 480)), t)
	# the potato
	var pts := PackedVector2Array()
	for k in 36:
		var a := TAU * k / 36.0
		pts.append(c + Vector2(cos(a) * (180.0 + sin(a * 3.0) * 12.0) * sq, sin(a) * (225.0 + cos(a * 2.0) * 14.0) / sq))
	blob(pts, Color("b98a52") if not buttered else Color("d9a85e"), 7.0)
	for d: Vector2 in [Vector2(-130, 90), Vector2(140, -20), Vector2(30, -200), Vector2(-20, 200), Vector2(160, 150)]:
		draw_circle(c + d, 7, Color("7a5630"))
	if buttered:   # a melting pat of butter on its head
		var b := c + Vector2(0, -214)
		blob(PackedVector2Array([b + Vector2(-44, -10), b + Vector2(44, -10), b + Vector2(40, 14), b + Vector2(-40, 14)]), Color("ffe680"), 4.0)
		draw_line(b + Vector2(30, 14), b + Vector2(36, 40 + sin(t * 3.0) * 6.0), Color("ffe680"), 8.0)
	# the eyes: all of them look at whatever you're choosing
	var target: Vector2 = (items[sel]["rect"] as Rect2).get_center()
	for i in eyes_open:
		var e: Vector2 = c + EYE_SPOTS[i] * Vector2(sq, 1.0 / sq)
		var r := 26.0 if i < 2 else 18.0 + (i % 3) * 3.0
		var pop := clampf((since("spud") if i == eyes_open - 1 and i >= 2 else 1.0) / 0.25, 0.0, 1.0)
		r *= pop
		if r < 2.0:
			continue
		var blink := fposmod(t * 0.7 + i * 0.37, 3.1) < 0.12
		if buttered:
			draw_arc(e + Vector2(0, r * 0.3), r * 0.8, PI * 1.12, PI * 1.88, 10, UI.INK, 5.0, true)
			continue
		if liar:   # narrowed, suspicious eyes
			draw_circle(e, r + 3, UI.INK)
			draw_circle(e, r, Color.WHITE)
			var lid := PackedVector2Array()
			for k in 13:
				lid.append(e + Vector2.from_angle(PI + PI * k / 12.0) * (r + 3.5))
			lid.append(e + Vector2(r + 3.5, r * 0.1))
			lid.append(e + Vector2(-r - 3.5, r * 0.1))
			draw_colored_polygon(lid, Color("b98a52"))
			draw_line(e + Vector2(-r - 3, r * 0.1), e + Vector2(r + 3, r * 0.1), UI.INK, 5.0)
			draw_circle(e + Vector2(0, r * 0.35), r * 0.4, UI.INK)
			continue
		if blink:
			draw_line(e - Vector2(r, 0), e + Vector2(r, 0), UI.INK, 5.0)
			continue
		draw_circle(e, r + 3, UI.INK)
		draw_circle(e, r, Color.WHITE)
		var look := (target - e).normalized() * r * 0.4
		draw_circle(e + look, r * 0.5, UI.INK)
		draw_circle(e + look + Vector2(-r * 0.15, -r * 0.2), r * 0.15, Color.WHITE)
	# mouth
	var m := c + Vector2(0, 50)
	if liar:
		draw_arc(m + Vector2(0, 22), 34, PI * 1.15, PI * 1.85, 12, UI.INK, 7.0, true)
	elif poke > 0.0 or buttered:
		blob(ellipse(m, 30, 22, 16), Color("7a1f3d"), 5.0)
	else:
		draw_line(m + Vector2(-30, 0), m + Vector2(30, 0), UI.INK, 7.0)
	# the verdict stamp
	if verdict != "":
		var k := clampf((Game.now() - _verdict_t) / 0.18, 0.0, 1.0)
		var sc := lerpf(2.6, 1.0, k)
		var vc := UI.RED if verdict == "LIAR!" else Color("3fb98a")
		draw_set_transform_matrix(_fit() * Transform2D(-0.16, Vector2(sc, sc), 0.0, c + Vector2(0, 40)))
		var w := UI.font_title().get_string_size(verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, 90).x
		draw_style_box(UI.panel(Color(1, 1, 1, 0.9), vc, 18, 10, 0), Rect2(-w * 0.5 - 30, -64, w + 60, 116))
		text_c(UI.font_title(), verdict, Vector2(0, 30), 90, vc, 0)
		draw_set_transform_matrix(_fit())
	bubble(Rect2(330, 128, 940, 130), c + Vector2(0, -236), 34)
	button("yes", items[index_of("yes")]["rect"], "YES", Color("3fb98a"), 44)
	button("no", items[index_of("no")]["rect"], "NO", Color("c0503a"), 44)
	button("plead", items[index_of("plead")]["rect"], "I plead the fries", Color("6a4bc0"), 30)
	button("butter", items[index_of("butter")]["rect"], "Offer butter", Color("c9952a"), 32)
	button("next", items[index_of("next")]["rect"], "Next question", Color("7a5630"), 32)
	text_c(UI.font(), "Question %d of %d" % [q + 1, QUESTIONS.size()], Vector2(1370, 280), 24, Color.WHITE, 6)
	text_c(UI.font(), "Eyes: %d" % eyes_open, Vector2(230, 300), 24, Color.WHITE, 6)
	text_c(UI.font(), "(You can poke the potato.)", Vector2(800, 800), 24, Color(1, 1, 1, 0.8), 6)
