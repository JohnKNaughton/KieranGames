extends RefCounted
## Trivia Murder Party 0: the host, SIR GRAVESBY, a very dramatic talking
## tombstone with a top hat, monocle, curly moustache and floating white
## gloves. Original design. Drawn with draw_* calls around (0, 0): about
## 300 units tall, base at y = 130.
##   const HOST := preload("res://scripts/tmp0_host.gd")
##   HOST.draw_host(canvas_item, transform, Game.now(), talking, HOST.PROUD)

const INK := Color("3b2f47")
const PROUD := 0
const SHOCKED := 1
const SHEEPISH := 2

const NAME := "Sir Gravesby"   # WRITING NEEDED: placeholder host name

## WRITING NEEDED ------------------------------------------------------------
## Every host line below is a PLACEHOLDER for the user to rewrite (listed in
## WRITING_NEEDED.md under "Trivia Murder Party 0"). Keep the {tags}:
## {nick} = the player's 3-letter nickname, {who} = their character's name,
## {n} = number of players. A list = one picked at random each time.
const LINES := {
	"hello": ["Welcome aboard Flight TSI-26 to Trivia Survival Island! Pick an open seat.", "Now boarding for Trivia Survival Island! Claim a window seat and buckle up."],
	"empty": ["The cabin is empty! Even the flight attendants went for pretzels."],
	"join": ["{nick} is buckled in as {who}! Tray tables up and smiles on.", "Welcome aboard, {nick}! {who} gets extra ginger ale.", "{nick} has boarded as {who}! Smooth skies ahead."],
	"rename": ["{nick}! Boarding pass reprinted.", "Very well! Seat manifest updated to {nick}."],
	"recast": ["{nick} switched into {who}! A splendid cabin upgrade."],
	"remove": ["{nick} deplaned at the gate. Safe travels!", "Farewell, {nick}! We'll save your window seat."],
	"full": ["Twelve passengers! Every seat on Flight TSI-26 is booked. The thirteenth seat is on the wing!", "Full cabin! Prepare for takeoff to Trivia Survival Island!"],
	"need_one": ["I need at least ONE passenger buckled in before takeoff. Board a seat first!"],
	"leave_ask": ["Deplaning so soon? Everyone on this flight manifest will be forgotten!"],
	"back": ["Welcome back to the cabin! Your boarding passes are still warm."],
	# the Start beat: a greeting for every player, then the gag
	"greet_intro": ["LADIES! GENTLEMEN! PASSENGERS! Welcome aboard FLIGHT TSI-26 to TRIVIA SURVIVAL ISLAND!"],
	"greet_player": ["Seated and buckled: {nick}, flying as {who}!", "Give a cabin cheer for {nick}, the one and only {who}!", "Behold! {nick} as {who}! Charming. Brilliant. Mostly charming."],
	"greet_gag": ["Captain Gravesby speaking! Prepare for our island drop in 3... 2...", "...", "Hm. The live island adventure is still under construction, though the Question Bank & UL Topic Map are open below!", "Our mechanics are polishing the parachutes. Browse the Question Bank in the meantime!"],
	"greet_outro": ["Back to your seats in the cabin! Keep those seatbelts fastened."],
}
## ---------------------------------------------------------------------------


static func line(key: String, nick: String = "", who: String = "", n: int = 0) -> String:
	var opts: Array = LINES.get(key, [key])
	var s: String = str(opts[randi() % opts.size()])
	return s.replace("{nick}", nick).replace("{who}", who).replace("{n}", str(n))


static func lines(key: String) -> Array:
	return LINES.get(key, [])


## talk = mouth flapping; mood PROUD / SHOCKED / SHEEPISH.
static func draw_host(ci: CanvasItem, base: Transform2D, t: float, talk: bool, mood: int = PROUD) -> void:
	var bob := sin(t * 1.6) * 8.0
	var lean := sin(t * 0.9) * 0.04 + (0.06 if mood == SHEEPISH else 0.0)
	if mood == SHOCKED:
		bob -= 10.0
		lean = sin(t * 40.0) * 0.015
	ci.draw_set_transform_matrix(base)
	# soft sunlit pastel aura + floating warm shadow
	for k in 4:
		ci.draw_circle(Vector2(0, -10), 150.0 - k * 22.0, Color(0.99, 0.89, 0.62, 0.08 + k * 0.025))
	ci.draw_colored_polygon(_ell(Vector2(0, 150), 90.0 - bob, 14, 20), Color(0.23, 0.18, 0.28, 0.16))
	var body := base * Transform2D(lean, Vector2.ONE, 0.0, Vector2(0, bob))
	ci.draw_set_transform_matrix(body)
	var stone := Color("dcd2ea")
	# gloves (behind the stone when resting, waving when talking)
	var wave := sin(t * 6.0) * (18.0 if talk else 4.0)
	var lh := Vector2(-122, 30 + wave)
	var rh := Vector2(122, 10 - wave)
	if mood == SHOCKED:
		lh = Vector2(-110, -80 + sin(t * 30.0) * 4.0)
		rh = Vector2(110, -80 - sin(t * 30.0) * 4.0)
	elif mood == SHEEPISH:
		lh = Vector2(-70, 70)
		rh = Vector2(-30, 76)
	# the pastel marble arch monument: rounded top, gentle flare at the base
	var pts := _ell(Vector2(0, -70), 92, 82, 20, PI, TAU)
	pts.append(Vector2(98, 120))
	pts.append(Vector2(-98, 120))
	_fill(ci, pts, stone, 5.5)
	# warm cream inner panel, subtle marble vein, and botanical pastel sage moss
	var inner := _ell(Vector2(0, -66), 74, 64, 18, PI, TAU)
	inner.append(Vector2(78, 104))
	inner.append(Vector2(-78, 104))
	ci.draw_colored_polygon(inner, Color("f6effc"))
	ci.draw_polyline(PackedVector2Array([Vector2(62, -120), Vector2(50, -96), Vector2(60, -80), Vector2(46, -58)]), Color(INK, 0.35), 3.0, true)
	for k in 6:
		ci.draw_circle(Vector2(-92 + k * 9, 118 - (k % 3) * 6), 10, Color("a3e4cf"))
	ci.draw_rect(Rect2(-112, 116, 224, 18), Color("b7a7ce"))
	ci.draw_rect(Rect2(-112, 116, 224, 18), INK, false, 4.5)
	# dusty-plum pastel top hat with coral-peach ribbon
	ci.draw_set_transform_matrix(body * Transform2D(-0.18 + (sin(t * 20.0) * 0.05 if mood == SHOCKED else 0.0), Vector2.ONE, 0.0, Vector2(-14, -150 - (24.0 if mood == SHOCKED else 0.0))))
	_fill(ci, PackedVector2Array([Vector2(-80, 0), Vector2(80, 0), Vector2(80, 14), Vector2(-80, 14)]), Color("685582"), 5.0)
	_fill(ci, PackedVector2Array([Vector2(-50, 2), Vector2(-46, -92), Vector2(46, -92), Vector2(50, 2)]), Color("685582"), 5.0)
	ci.draw_rect(Rect2(-48, -26, 96, 16), Color("fbc1b1"))
	ci.draw_set_transform_matrix(body)
	# eyebrows: very expressive
	var lift := 14.0 if mood == SHOCKED else (sin(t * 3.0) * 6.0 if talk else 0.0)
	for s: float in [-1.0, 1.0]:
		var droop := 8.0 if mood == SHEEPISH else 0.0
		ci.draw_line(Vector2(s * 16, -112 - lift - droop), Vector2(s * 58, -124 - lift + droop * 2.0), INK, 9.0, true)
	# eyes
	for s: float in [-1.0, 1.0]:
		var e := Vector2(s * 36, -84)
		var r := 20.0 if mood == SHOCKED else 15.0
		_disc(ci, e, r, Color("fffaf4"), 4.5)
		var look := Vector2(sin(t * 0.8) * 4.0, (5.0 if mood == SHEEPISH else 0.0))
		ci.draw_circle(e + look, 4.0 if mood == SHOCKED else 8.0, INK)
		ci.draw_circle(e + look + Vector2(-3, -3), 3.0, Color.WHITE)
	# rose-gold monocle (right eye) on a delicate chain
	ci.draw_arc(Vector2(36, -84), 24, 0.0, TAU, 28, Color("e5b071"), 4.5, true)
	ci.draw_polyline(PackedVector2Array([Vector2(56, -72), Vector2(66, -40), Vector2(62, -10)]), Color("e5b071"), 3.0, true)
	# mouth under the moustache
	var open := 0.0
	if talk:
		open = 6.0 + absf(sin(t * 15.0)) * 16.0
	if mood == SHOCKED:
		open = 26.0
	if open > 1.0:
		_fill(ci, _ell(Vector2(0, -26), 22, open, 16), Color("864a66"), 4.5)
		ci.draw_colored_polygon(_ell(Vector2(0, -26 + open * 0.5), 12, open * 0.35, 10), Color("f6b2c4"))
	else:
		ci.draw_arc(Vector2(0, -40), 22, 0.4, PI - 0.4, 12, INK, 4.5, true)
	# grand curly moustache (warm chestnut-cocoa)
	for s: float in [-1.0, 1.0]:
		var m := PackedVector2Array()
		for k in 14:
			var u := k / 13.0
			var x := s * (4.0 + u * 52.0)
			var y := -50.0 + sin(u * PI) * 10.0 - u * u * 10.0 + (sin(t * 5.0) * 3.0 * u if talk else 0.0)
			m.append(Vector2(x, y))
		ci.draw_polyline(m, INK, 16.0, true)
		ci.draw_polyline(m, Color("7b5e67"), 9.0, true)
		ci.draw_arc(m[m.size() - 1] + Vector2(-s * 6, -6), 7, 0.0, TAU, 12, INK, 5.0)
	# pastel coral-rose bow tie
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(0, 30), Vector2(s * 36, 12), Vector2(s * 36, 48)]), Color("f2989e"), 4.5)
	_disc(ci, Vector2(0, 30), 9, Color("f2989e"), 4.5)
	# the engraving (pastel editorial serif!)
	_plate_text(ci, Vector2(0, 92), "R.S.V.P.", 24)
	# soft cotton gloves
	for h: Vector2 in [lh, rh]:
		var th := 1.0 if h == lh else -1.0   # thumbs point inwards
		var bits: Array = [Vector3(0, 0, 22), Vector3(-13, -20, 9), Vector3(0, -24, 9), Vector3(13, -20, 9), Vector3(th * 24, -2, 9)]
		ci.draw_rect(Rect2(h + Vector2(-17, 14), Vector2(34, 14)), INK)
		for b: Vector3 in bits:
			ci.draw_circle(h + Vector2(b.x, b.y), b.z + 4.0, INK)
		ci.draw_rect(Rect2(h + Vector2(-13, 17), Vector2(26, 8)), Color("efe8fc"))
		for b: Vector3 in bits:
			ci.draw_circle(h + Vector2(b.x, b.y), b.z, Color("fffaf4"))
		for k in 2:
			ci.draw_line(h + Vector2(-6 + k * 12, -12), h + Vector2(-6 + k * 12, -2), Color(INK, 0.32), 2.5, true)
	if mood == SHEEPISH:   # one pastel sky drop
		var y := fposmod(t, 1.0) * 14.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(84, -110 + y), Vector2(92, -96 + y), Vector2(84, -88 + y), Vector2(76, -96 + y)]), Color("b9dcf7"))
	ci.draw_set_transform_matrix(base)


static func _plate_text(ci: CanvasItem, c: Vector2, s: String, fs: int) -> void:
	var f: Font = preload("res://scripts/tsi_pastel_theme.gd").font_display()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(f, c - Vector2(w * 0.5, -fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, 0.62))


static func _ell(c: Vector2, rx: float, ry: float, n: int = 28, a0: float = 0.0, a1: float = TAU) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var full := is_equal_approx(a1 - a0, TAU)
	var m := n if full else n + 1
	for k in m:
		var a := a0 + (a1 - a0) * k / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _fill(ci: CanvasItem, pts: PackedVector2Array, c: Color, w: float = 5.0) -> void:
	ci.draw_colored_polygon(pts, c)
	var ring := pts.duplicate()
	ring.append(pts[0])
	ci.draw_polyline(ring, INK, w, true)


static func _disc(ci: CanvasItem, c: Vector2, r: float, fill: Color, w: float = 5.0) -> void:
	ci.draw_circle(c, r, fill)
	ci.draw_arc(c, r, 0.0, TAU, 32, INK, w, true)
