extends RefCounted
## Trivia Murder Party 0: the host, SIR GRAVESBY, a very dramatic talking
## tombstone with a top hat, monocle, curly moustache and floating white
## gloves. Original design. Drawn with draw_* calls around (0, 0): about
## 300 units tall, base at y = 130.
##   const HOST := preload("res://scripts/tmp0_host.gd")
##   HOST.draw_host(canvas_item, transform, Game.now(), talking, HOST.PROUD)

const INK := Color(0.08, 0.05, 0.12)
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
	"hello": ["Welcome, mortals! Step right up and sign the guest book.", "Ah, fresh contestants! Add your names, if you dare."],
	"empty": ["The lobby is empty. Even for me, that's spooky."],
	"join": ["{nick} joins as {who}! Splendid. Muahaha.", "Welcome aboard, {nick}! Mind the cobwebs.", "{nick} has joined! {who} looks nervous already."],
	"rename": ["{nick}! A new name, a new doom.", "Very well. From now on you are {nick}."],
	"recast": ["{nick} is now {who}! A dramatic costume change!"],
	"remove": ["{nick} has left. Probably fine. Probably.", "Farewell, {nick}! Nobody will notice the screaming."],
	"full": ["Twelve players! The lobby is full. The thirteenth chair is taken by... something.", "No more room! Even the ghosts are standing."],
	"need_one": ["I need at least ONE victim. Er, player. Add a player first!"],
	"leave_ask": ["Leaving so soon? Everyone in the lobby will be forgotten!"],
	"back": ["Back again! Your names are still in the guest book."],
	# the Start beat: a greeting for every player, then the gag
	"greet_intro": ["LADIES! GENTLEMEN! GHOULS! Welcome to TRIVIA MURDER PARTY ZERO!"],
	"greet_player": ["Give it up for {nick}, starring as {who}!", "And here comes {nick}, the one and only {who}!", "Behold! {nick} as {who}! Terrifying. Adorable. Mostly adorable."],
	"greet_gag": ["And now, the first deadly question is...", "...", "Hm. It seems the game hasn't been built yet.", "The builders are still digging. Come back soon-ish!"],
	"greet_outro": ["Back to the lobby with you! Don't wander off."],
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
	# eerie glow + a floating shadow
	for k in 4:
		ci.draw_circle(Vector2(0, -10), 150.0 - k * 22.0, Color(0.55, 1.0, 0.7, 0.035 + k * 0.012))
	ci.draw_colored_polygon(_ell(Vector2(0, 150), 90.0 - bob, 14, 20), Color(0, 0, 0, 0.3))
	var body := base * Transform2D(lean, Vector2.ONE, 0.0, Vector2(0, bob))
	ci.draw_set_transform_matrix(body)
	var stone := Color("9aa0b4")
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
	# the tombstone: rounded top, slight flare at the base
	var pts := _ell(Vector2(0, -70), 92, 82, 20, PI, TAU)
	pts.append(Vector2(98, 120))
	pts.append(Vector2(-98, 120))
	_fill(ci, pts, stone, 7.0)
	# a lighter inner panel, a crack and some moss
	var inner := _ell(Vector2(0, -66), 74, 64, 18, PI, TAU)
	inner.append(Vector2(78, 104))
	inner.append(Vector2(-78, 104))
	ci.draw_colored_polygon(inner, stone.lightened(0.18))
	ci.draw_polyline(PackedVector2Array([Vector2(62, -120), Vector2(50, -96), Vector2(60, -80), Vector2(46, -58)]), INK, 4.0, true)
	for k in 6:
		ci.draw_circle(Vector2(-92 + k * 9, 118 - (k % 3) * 6), 10, Color("6fae5c"))
	ci.draw_rect(Rect2(-112, 116, 224, 18), Color("5b6074"))
	ci.draw_rect(Rect2(-112, 116, 224, 18), INK, false, 5.0)
	# top hat, tilted
	ci.draw_set_transform_matrix(body * Transform2D(-0.18 + (sin(t * 20.0) * 0.05 if mood == SHOCKED else 0.0), Vector2.ONE, 0.0, Vector2(-14, -150 - (24.0 if mood == SHOCKED else 0.0))))
	_fill(ci, PackedVector2Array([Vector2(-80, 0), Vector2(80, 0), Vector2(80, 14), Vector2(-80, 14)]), Color("2a1f3d"), 6.0)
	_fill(ci, PackedVector2Array([Vector2(-50, 2), Vector2(-46, -92), Vector2(46, -92), Vector2(50, 2)]), Color("2a1f3d"), 6.0)
	ci.draw_rect(Rect2(-48, -26, 96, 16), Color("8f2bd0"))
	ci.draw_set_transform_matrix(body)
	# eyebrows: very expressive
	var lift := 14.0 if mood == SHOCKED else (sin(t * 3.0) * 6.0 if talk else 0.0)
	for s: float in [-1.0, 1.0]:
		var droop := 8.0 if mood == SHEEPISH else 0.0
		ci.draw_line(Vector2(s * 16, -112 - lift - droop), Vector2(s * 58, -124 - lift + droop * 2.0), INK, 10.0, true)
	# eyes
	for s: float in [-1.0, 1.0]:
		var e := Vector2(s * 36, -84)
		var r := 20.0 if mood == SHOCKED else 15.0
		_disc(ci, e, r, Color.WHITE, 5.0)
		var look := Vector2(sin(t * 0.8) * 4.0, (5.0 if mood == SHEEPISH else 0.0))
		ci.draw_circle(e + look, 4.0 if mood == SHOCKED else 8.0, INK)
		ci.draw_circle(e + look + Vector2(-3, -3), 3.0, Color.WHITE)
	# monocle (right eye) on a little gold chain
	ci.draw_arc(Vector2(36, -84), 24, 0.0, TAU, 28, Color("ffd23f"), 5.0, true)
	ci.draw_polyline(PackedVector2Array([Vector2(56, -72), Vector2(66, -40), Vector2(62, -10)]), Color("ffd23f"), 3.0, true)
	# mouth under the moustache
	var open := 0.0
	if talk:
		open = 6.0 + absf(sin(t * 15.0)) * 16.0
	if mood == SHOCKED:
		open = 26.0
	if open > 1.0:
		_fill(ci, _ell(Vector2(0, -26), 22, open, 16), Color("4a1030"), 5.0)
		ci.draw_colored_polygon(_ell(Vector2(0, -26 + open * 0.5), 12, open * 0.35, 10), Color("ff7f9e"))
	else:
		ci.draw_arc(Vector2(0, -40), 22, 0.4, PI - 0.4, 12, INK, 5.0, true)
	# grand curly moustache
	for s: float in [-1.0, 1.0]:
		var m := PackedVector2Array()
		for k in 14:
			var u := k / 13.0
			var x := s * (4.0 + u * 52.0)
			var y := -50.0 + sin(u * PI) * 10.0 - u * u * 10.0 + (sin(t * 5.0) * 3.0 * u if talk else 0.0)
			m.append(Vector2(x, y))
		ci.draw_polyline(m, INK, 18.0, true)
		ci.draw_polyline(m, Color("3a2c22"), 10.0, true)
		ci.draw_arc(m[m.size() - 1] + Vector2(-s * 6, -6), 7, 0.0, TAU, 12, INK, 6.0)
	# bow tie
	for s: float in [-1.0, 1.0]:
		_fill(ci, PackedVector2Array([Vector2(0, 30), Vector2(s * 36, 12), Vector2(s * 36, 48)]), Color("ff3b5c"), 5.0)
	_disc(ci, Vector2(0, 30), 9, Color("ff3b5c"), 5.0)
	# the engraving (a pun)
	_plate_text(ci, Vector2(0, 92), "R.S.V.P.", 26)
	# white cartoon gloves: palm, three chubby fingers, a thumb, a cuff
	for h: Vector2 in [lh, rh]:
		var th := 1.0 if h == lh else -1.0   # thumbs point inwards
		var bits: Array = [Vector3(0, 0, 22), Vector3(-13, -20, 9), Vector3(0, -24, 9), Vector3(13, -20, 9), Vector3(th * 24, -2, 9)]
		ci.draw_rect(Rect2(h + Vector2(-17, 14), Vector2(34, 14)), INK)
		for b: Vector3 in bits:
			ci.draw_circle(h + Vector2(b.x, b.y), b.z + 5.0, INK)
		ci.draw_rect(Rect2(h + Vector2(-13, 17), Vector2(26, 8)), Color("e8e4f0"))
		for b: Vector3 in bits:
			ci.draw_circle(h + Vector2(b.x, b.y), b.z, Color.WHITE)
		for k in 2:
			ci.draw_line(h + Vector2(-6 + k * 12, -12), h + Vector2(-6 + k * 12, -2), Color(INK, 0.35), 2.5, true)
	if mood == SHEEPISH:   # one sweat drop
		var y := fposmod(t, 1.0) * 14.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(84, -110 + y), Vector2(92, -96 + y), Vector2(84, -88 + y), Vector2(76, -96 + y)]), Color("8fd8ff"))
	ci.draw_set_transform_matrix(base)


static func _plate_text(ci: CanvasItem, c: Vector2, s: String, fs: int) -> void:
	var f: Font = preload("res://scripts/ui_kit.gd").font_title()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(f, c - Vector2(w * 0.5, -fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, 0.6))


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
