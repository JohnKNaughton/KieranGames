extends RefCounted
## Cute marine critters for Puddlewick Zoo (zoo_island.gd) and its aquarium
## (aquarium_hall.gd). Everything is baked with the char_models.gd PUBLIC KIT
## (few big shapes, 2-4 colours, face first). Models face +Z, origin at the
## bottom. Animated parts are separate named nodes:
##   stingray:  Body, WingL, WingR, Tail          (flap wings on Z)
##   octopus:   Body, Arm0..Arm7 (each holds a prop at its tip)
##   seahorse:  Body
##   anemone:   Body, Tent (scale it down to "close")
##   hermit:    Body (shell is separate: hermit_shell())
##   puffer:    Body (scale up to puff)
##   walrus_lying(awake): Body
##   whale_shark: Body, Tail
## Mesh-only builders (for MultiMesh): fish_mesh(), jelly_mesh(), heart_mesh().

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")

const INK := Color(0.10, 0.07, 0.13)
const BLUSH := Color("ff8f9a")

static var _cache := {}


## Place the three baked parts of a critter under `body`, plus blinking eyes.
static func _finish(root: Node3D, body: Node3D, b: Dictionary, fb: Dictionary, eb: Dictionary, eo: Vector3, outline: bool = true) -> void:
	CM.commit(body, b, "body" if outline else "noline")
	CM.commit(body, fb, "flat", "Face", CM.FACE_VIS)
	var en := CM.eyes_node(body, eb, eo)
	CM.life(root, [en], body, [], 0.03)


static func _node(nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	return n


# ================================================================ stingray

## A smiley, flappy stingray, ~1.2 m wide at s = 1.
static func stingray(col: Color, s: float = 1.0, spots: Color = Color(0, 0, 0, 0)) -> Node3D:
	var root := _node("Stingray")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var c := Vector3(0, 0.14 * s, 0.05 * s)
	var r := 0.42 * s
	var hs := Vector3(1.0, 0.36, 1.15)
	CM.ball(b, r, col, c, hs)
	CM.ball(b, r * 0.9, col.lerp(Color("fff6ee"), 0.55), c + Vector3(0, -0.04 * s, 0), Vector3(0.95, 0.25, 1.05))
	# tail + little tip
	CM.cyl(b, 0.025 * s, 0.06 * s, 0.9 * s, col.darkened(0.12), c + Vector3(0, 0, -0.85 * s), Vector3(-90, 0, 0))
	CM.ball(b, 0.06 * s, col.darkened(0.2), c + Vector3(0, 0.01, -1.3 * s))
	if spots.a > 0.0:
		for k in 5:
			var a := k * 1.3 + 0.4
			var sp := CM.surf(c, r, hs, cos(a) * 0.45, 0.8)
			CM.dot(fb, sp[0] + Vector3(0, 0, -0.1 * s), Vector3.UP, 0.05 * s, 0.05 * s, spots, 0.004)
	# face on the top-front: eyes up top, a big smile on the leading edge
	var eo := c + Vector3(0, r * hs.y, r * 0.6)
	for sx in [-1.0, 1.0]:
		var e := CM.surf(c, r, hs, sx * 0.3, 0.55)
		CM.eye(eb, (e[0] as Vector3) - eo, (e[1] as Vector3).lerp(Vector3.BACK, 0.25).normalized(), 0.07 * s, 0.085 * s, Color("2a4a7a"), sx, true)
		var bl := CM.surf(c, r, hs, sx * 0.5, 0.3)
		CM.dot(fb, bl[0], bl[1], 0.06 * s, 0.035 * s, BLUSH, 0.003)
	CM.stroke(fb, c, r, hs, [Vector2(-0.22, 0.2), Vector2(-0.1, 0.08), Vector2(0.1, 0.08), Vector2(0.22, 0.2)], r * 0.05, Color("5a1e2a"))
	_finish(root, body, b, fb, eb, eo)
	# wings: flat lobes on pivots at the body edge
	for sx in [-1.0, 1.0]:
		var w := _node("WingR" if sx > 0 else "WingL")
		w.position = c + Vector3(sx * r * 0.7, 0, 0)
		body.add_child(w)
		var wb := GM.begin()
		CM.ball(wb, 0.36 * s, col, Vector3(sx * 0.3 * s, 0, -0.04 * s), Vector3(1.25, 0.13, 0.95), Vector3(0, sx * 18.0, 0))
		CM.ball(wb, 0.12 * s, col.lightened(0.15), Vector3(sx * 0.52 * s, 0.01, -0.12 * s), Vector3(1.2, 0.12, 1.0))
		CM.commit(w, wb, "body")
	return root


# ================================================================ octopus

const OCTO_PROPS := ["teacup", "book", "brush", "umbrella", "duck", "maraca", "spyglass", "yarn"]


## A big friendly octopus whose eight arms each hold a little prop.
static func octopus(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Octopus")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var c := Vector3(0, 1.7 * s, 0)
	var r := 0.75 * s
	var hs := Vector3(1.0, 1.15, 0.95)
	CM.ball(b, r, col, c, hs)
	CM.ball(b, r * 0.8, col, c + Vector3(0, -0.55 * s, 0), Vector3(1.15, 0.6, 1.1))
	for k in 6:
		var a := k * TAU / 6.0
		var sp := CM.surf(c, r, hs, cos(a) * 0.5, 0.45 + sin(a) * 0.2)
		CM.dot(fb, Vector3(-(sp[0] as Vector3).x, sp[0].y, -(sp[0] as Vector3).z), Vector3(-(sp[1] as Vector3).x, sp[1].y, -(sp[1] as Vector3).z), 0.08 * s, 0.08 * s, col.lightened(0.3), 0.003)
	var eo := c + Vector3(0, 0, r * hs.z)
	CM.face(fb, eb, eo, c, r, hs, {"eu": 0.33, "ev": -0.12, "ew": 0.2, "eh": 0.26, "iris": Color("3a6a3a"), "blush": BLUSH, "mood": "grin", "mouth_v": -0.45})
	_finish(root, body, b, fb, eb, eo)
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		var arm := _node("Arm%d" % i)
		arm.position = Vector3(sin(a) * 0.55 * s, 1.1 * s, cos(a) * 0.55 * s)
		arm.rotation.y = a
		body.add_child(arm)
		var ab := GM.begin()
		# the arm curls out and up: a chain of shrinking balls
		var p := Vector3.ZERO
		for k in 7:
			var t := float(k) / 6.0
			p = Vector3(0, -0.35 * s * sin(t * 2.2) + t * t * 1.1 * s, t * 1.25 * s)
			CM.ball(ab, (0.2 - t * 0.12) * s, col, p, Vector3.ONE, Vector3.ZERO, 10)
			if k > 0 and k % 2 == 0:
				CM.ball(ab, 0.05 * s, col.lightened(0.45), p + Vector3(0, -0.12 * s * (1.0 - t * 0.5), 0), Vector3(1, 0.5, 1), Vector3.ZERO, 8)
		_octo_prop(ab, str(OCTO_PROPS[i]), p + Vector3(0, 0.1 * s, 0.05 * s), s)
		CM.commit(arm, ab, "body")
	return root


static func _octo_prop(b: Dictionary, kind: String, p: Vector3, s: float) -> void:
	match kind:
		"teacup":
			CM.cyl(b, 0.13 * s, 0.09 * s, 0.14 * s, Color("fbf6ea"), p + Vector3(0, 0.07 * s, 0))
			CM.cyl(b, 0.11 * s, 0.11 * s, 0.01 * s, Color("8a5a2a"), p + Vector3(0, 0.14 * s, 0))
			CM.torus(b, 0.03 * s, 0.06 * s, Color("fbf6ea"), p + Vector3(0.14 * s, 0.08 * s, 0), Vector3(90, 0, 0))
		"book":
			CM.box(b, Vector3(0.32, 0.06, 0.24) * s, Color("e0453a"), p + Vector3(0, 0.05 * s, 0), Vector3(0, 0, 12))
			CM.box(b, Vector3(0.3, 0.04, 0.22) * s, Color("fbf6ea"), p + Vector3(0, 0.09 * s, 0), Vector3(0, 0, 12))
		"brush":
			CM.cyl(b, 0.02 * s, 0.02 * s, 0.4 * s, Color("a8743f"), p + Vector3(0, 0.2 * s, 0))
			CM.ball(b, 0.05 * s, Color("3f6fd9"), p + Vector3(0, 0.42 * s, 0), Vector3(1, 1.6, 1))
		"umbrella":
			CM.cyl(b, 0.015 * s, 0.015 * s, 0.6 * s, Color("6b4423"), p + Vector3(0, 0.3 * s, 0))
			CM.cyl(b, 0.0, 0.38 * s, 0.18 * s, Color("ff9ec4"), p + Vector3(0, 0.62 * s, 0), Vector3.ZERO, 8)
		"duck":
			CM.ball(b, 0.11 * s, Color("ffd23f"), p + Vector3(0, 0.1 * s, 0), Vector3(1, 0.85, 1.2))
			CM.ball(b, 0.07 * s, Color("ffd23f"), p + Vector3(0, 0.22 * s, 0.07 * s))
			CM.ball(b, 0.03 * s, Color("f2a93b"), p + Vector3(0, 0.21 * s, 0.14 * s), Vector3(1.3, 0.6, 1))
		"maraca":
			CM.cyl(b, 0.02 * s, 0.025 * s, 0.22 * s, Color("a8743f"), p + Vector3(0, 0.11 * s, 0))
			CM.ball(b, 0.1 * s, Color("4fb848"), p + Vector3(0, 0.3 * s, 0), Vector3(1, 1.2, 1))
		"spyglass":
			CM.cyl(b, 0.04 * s, 0.06 * s, 0.4 * s, Color("c9a24a"), p + Vector3(0, 0.06 * s, 0.1 * s), Vector3(70, 0, 0))
		"yarn":
			CM.ball(b, 0.12 * s, Color("b45cff"), p + Vector3(0, 0.12 * s, 0))
			CM.cyl(b, 0.01 * s, 0.01 * s, 0.4 * s, Color("cfcfd8"), p + Vector3(0.05 * s, 0.25 * s, 0), Vector3(0, 0, 30))


# ================================================================ seahorse

static func seahorse(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Seahorse")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var light := col.lerp(Color("fff6e6"), 0.5)
	# belly, chest, neck
	CM.ball(b, 0.32 * s, col, Vector3(0, 0.95 * s, 0.02 * s), Vector3(0.9, 1.2, 0.95))
	CM.ball(b, 0.22 * s, light, Vector3(0, 0.9 * s, 0.17 * s), Vector3(0.8, 1.2, 0.6))
	# curly tail
	var tp := [Vector3(0, 0.62, -0.02), Vector3(0, 0.42, -0.06), Vector3(0, 0.27, -0.14), Vector3(0, 0.19, -0.27), Vector3(0, 0.22, -0.38), Vector3(0, 0.32, -0.42)]
	for k in tp.size():
		CM.ball(b, (0.17 - k * 0.022) * s, col, (tp[k] as Vector3) * s, Vector3.ONE, Vector3.ZERO, 10)
	# head + snout + crown
	var c := Vector3(0, 1.42 * s, 0.06 * s)
	var r := 0.27 * s
	var hs := Vector3(0.95, 1.0, 1.0)
	CM.ball(b, r, col, c, hs)
	CM.cyl(b, 0.07 * s, 0.1 * s, 0.26 * s, col, c + Vector3(0, -0.08 * s, 0.3 * s), Vector3(80, 0, 0))
	CM.ball(b, 0.075 * s, col.darkened(0.1), c + Vector3(0, -0.06 * s, 0.43 * s))
	for k in 3:
		CM.cyl(b, 0.0, 0.06 * s, 0.14 * s, col.lightened(0.2), c + Vector3(0, r * 0.95, -0.05 * s - k * 0.08 * s), Vector3(-15 - k * 15, 0, 0), 8)
	# dorsal fin + back ridges
	CM.ball(b, 0.16 * s, light, Vector3(0, 0.95 * s, -0.3 * s), Vector3(0.15, 1.1, 0.7))
	for k in 4:
		CM.ball(b, 0.05 * s, col.lightened(0.25), Vector3(0, (0.7 + k * 0.17) * s, -0.27 * s + k * 0.01))
	var eo := c + Vector3(0, 0, r)
	CM.face(fb, eb, eo, c, r, hs, {"eu": 0.45, "ev": 0.05, "ew": 0.22, "eh": 0.28, "iris": Color("3a2a5a"), "blush": BLUSH, "skip_mouth": true})
	_finish(root, body, b, fb, eb, eo)
	return root


# ================================================================ tidepool critters

static func starfish(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Starfish")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	CM.ball(b, 0.16 * s, col, Vector3(0, 0.06 * s, 0), Vector3(1, 0.4, 1))
	for k in 5:
		var a := k * TAU / 5.0
		var d := Vector3(sin(a), 0, cos(a))
		CM.ball(b, 0.2 * s, col, d * 0.2 * s + Vector3(0, 0.05 * s, 0), Vector3(0.45, 0.28, 1.2), Vector3(0, rad_to_deg(a), 0))
		CM.dot(fb, d * 0.28 * s + Vector3(0, 0.1 * s, 0), Vector3.UP, 0.025 * s, 0.025 * s, col.lightened(0.4), 0.002)
	var eo := Vector3(0, 0.12 * s, 0)
	for sx in [-1.0, 1.0]:
		CM.bead_eye(eb, Vector3(sx * 0.06 * s, 0.0, 0.03 * s), Vector3.UP, 0.035 * s)
	CM.dot(fb, Vector3(0, 0.12 * s, -0.04 * s), Vector3.UP, 0.04 * s, 0.018 * s, Color("5a1e2a"), 0.003)
	_finish(root, body, b, fb, eb, eo)
	return root


## Anemone on a stalk; "Tent" is the tentacle crown (scale it to close).
static func anemone(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Anemone")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var stalk := col.lerp(Color("fff0e6"), 0.45)
	var c := Vector3(0, 0.22 * s, 0)
	var r := 0.2 * s
	var hs := Vector3(1, 1.2, 1)
	CM.ball(b, r, stalk, c, hs)
	CM.cyl(b, 0.2 * s, 0.24 * s, 0.08 * s, stalk.darkened(0.1), Vector3(0, 0.04 * s, 0))
	var eo := c + Vector3(0, 0, r)
	CM.face(fb, eb, eo, c, r, hs, {"eu": 0.33, "ev": 0.05, "ew": 0.16, "eh": 0.2, "iris": Color("5a2a4a"), "blush": BLUSH, "bead": true})
	_finish(root, body, b, fb, eb, eo)
	var tent := _node("Tent")
	tent.position = Vector3(0, 0.44 * s, 0)
	body.add_child(tent)
	var tb := GM.begin()
	for k in 14:
		var a := k * TAU / 14.0
		var ring := 0.15 if k % 2 == 0 else 0.08
		var d := Vector3(sin(a), 0, cos(a))
		CM.cyl(tb, 0.02 * s, 0.035 * s, 0.26 * s, col, d * ring * s + Vector3(0, 0.1 * s, 0), Vector3(cos(a) * 35.0, 0, -sin(a) * 35.0), 6)
		CM.ball(tb, 0.035 * s, col.lightened(0.35), d * (ring + 0.07) * s + Vector3(0, 0.22 * s, 0), Vector3.ONE, Vector3.ZERO, 8)
	CM.commit(tent, tb, "body")
	return root


static func urchin(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Urchin")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var c := Vector3(0, 0.16 * s, 0)
	var r := 0.18 * s
	CM.ball(b, r, col, c, Vector3(1, 0.85, 1))
	for k in 26:
		var y := 1.0 - (k + 0.5) / 26.0 * 1.4
		var rr := sqrt(maxf(0.0, 1.0 - y * y))
		var a := k * 2.4
		var d := Vector3(cos(a) * rr, y, sin(a) * rr).normalized()
		if d.z > 0.55 and absf(d.y) < 0.5:
			continue   # keep the face clear
		var mid := c + d * r * 1.35
		var rot := Quaternion(Vector3.UP, d).get_euler() * (180.0 / PI)
		CM.cyl(b, 0.0, 0.025 * s, r * 1.1, col.lightened(0.2), mid, rot, 5)
	var hs := Vector3(1, 0.85, 1)
	var eo := c + Vector3(0, 0, r)
	CM.face(fb, eb, eo, c, r, hs, {"eu": 0.3, "ev": 0.1, "ew": 0.2, "eh": 0.24, "iris": Color("2a1d24"), "bead": true, "blush": BLUSH})
	_finish(root, body, b, fb, eb, eo)
	return root


## A little hermit crab (no shell: see hermit_shell()).
static func hermit(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Hermit")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var c := Vector3(0, 0.13 * s, 0.08 * s)
	CM.ball(b, 0.1 * s, col, c, Vector3(1.2, 0.8, 1))
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.06 * s, col, c + Vector3(sx * 0.12 * s, 0.0, 0.07 * s), Vector3(1, 0.8, 1.2))
		for k in 2:
			CM.cyl(b, 0.012 * s, 0.012 * s, 0.12 * s, col.darkened(0.15), c + Vector3(sx * 0.1 * s, -0.07 * s, -0.02 * s - k * 0.05 * s), Vector3(0, 0, 50 * sx), 5)
		CM.cyl(b, 0.01 * s, 0.01 * s, 0.1 * s, col.darkened(0.1), c + Vector3(sx * 0.04 * s, 0.1 * s, 0.02 * s), Vector3(0, 0, -12 * sx), 5)
	var eo := c + Vector3(0, 0.15 * s, 0.03 * s)
	for sx in [-1.0, 1.0]:
		CM.ball(eb, 0.035 * s, Color.WHITE, Vector3(sx * 0.045 * s, 0, 0))
		CM.ball(eb, 0.02 * s, INK, Vector3(sx * 0.045 * s, 0.003, 0.022 * s))
	CM.dot(fb, c + Vector3(0, 0.0, 0.1 * s), Vector3.BACK, 0.03 * s, 0.012 * s, Color("5a1e2a"), 0.002)
	_finish(root, body, b, fb, eb, eo)
	return root


## A spiral shell for a hermit crab (separate so crabs can swap).
static func hermit_shell(col: Color, s: float = 1.0, fancy: bool = false) -> Node3D:
	var key := "shell|%s|%.2f|%s" % [col.to_html(), s, fancy]
	var m: ArrayMesh
	if _cache.has(key):
		m = _cache[key]
	else:
		var b := GM.begin()
		for k in 5:
			var t := float(k) / 4.0
			CM.ball(b, (0.17 - t * 0.12) * s, col.lerp(Color.WHITE, t * 0.3), Vector3(0, (0.12 + t * 0.2) * s, (-0.06 - t * 0.04) * s), Vector3(1, 0.9, 1), Vector3.ZERO, 12)
		CM.torus(b, 0.04 * s, 0.13 * s, col.darkened(0.15), Vector3(0, 0.14 * s, 0.05 * s), Vector3(90, 0, 0))
		if fancy:
			for k in 5:
				var a := k * TAU / 5.0
				CM.ball(b, 0.03 * s, Color("ffd23f"), Vector3(sin(a) * 0.15 * s, 0.18 * s, -0.06 * s + cos(a) * 0.15 * s))
		m = GM.commit(b)
		_cache[key] = m
	var n := _node("Shell")
	CM.place(n, m, "body")
	return n


## Round pufferfish. Scale its Body up to puff (spikes stand out).
static func puffer(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Puffer")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var c := Vector3.ZERO
	var r := 0.22 * s
	var hs := Vector3(1, 0.95, 1)
	CM.ball(b, r, col, c, hs)
	CM.ball(b, r * 0.8, col.lerp(Color.WHITE, 0.6), c + Vector3(0, -0.06 * s, 0.03 * s), Vector3(0.9, 0.6, 0.9))
	for k in 18:
		var y := 1.0 - (k + 0.5) / 18.0 * 2.0
		var rr := sqrt(maxf(0.0, 1.0 - y * y))
		var a := k * 2.4
		var d := Vector3(cos(a) * rr, y, sin(a) * rr)
		if d.z > 0.6:
			continue
		CM.ball(b, 0.035 * s, col.darkened(0.2), c + d * r, Vector3(0.6, 0.6, 0.6) + d.abs() * 0.8, Vector3.ZERO, 6)
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.07 * s, col.lightened(0.2), c + Vector3(sx * r, 0, -0.02), Vector3(0.3, 1, 0.8))
	CM.ball(b, 0.09 * s, col.lightened(0.15), c + Vector3(0, 0, -r * 1.05), Vector3(0.3, 1, 0.8))
	var eo := c + Vector3(0, 0, r)
	CM.face(fb, eb, eo, c, r, hs, {"eu": 0.36, "ev": 0.12, "ew": 0.2, "eh": 0.26, "iris": Color("2a3a5a"), "blush": BLUSH, "mood": "o", "mouth_v": -0.25})
	_finish(root, body, b, fb, eb, eo)
	return root


## A walrus flopped on its belly. awake = one eyebrow up, judging you.
static func walrus_lying(col: Color, awake: bool, s: float = 1.0) -> Node3D:
	var root := _node("Walrus")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	CM.ball(b, 0.9 * s, col, Vector3(0, 0.62 * s, -0.4 * s), Vector3(1.0, 0.7, 1.45))
	CM.ball(b, 0.5 * s, col.darkened(0.08), Vector3(0, 0.3 * s, -1.65 * s), Vector3(1.1, 0.5, 0.7))
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.3 * s, col.darkened(0.1), Vector3(sx * 0.8 * s, 0.12 * s, 0.35 * s), Vector3(0.9, 0.3, 1.4), Vector3(0, -25 * sx, 0))
		CM.ball(b, 0.28 * s, col.darkened(0.1), Vector3(sx * 0.4 * s, 0.12 * s, -2.05 * s), Vector3(1.2, 0.3, 0.9), Vector3(0, 30 * sx, 0))
	var c := Vector3(0, 0.85 * s, 0.75 * s)
	var r := 0.55 * s
	var hs := Vector3(1.05, 0.9, 0.9)
	CM.ball(b, r, col, c, hs)
	var mz := CM.surf(c, r, hs, 0, -0.35)
	var light := col.lerp(Color("fff6e6"), 0.55)
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.2 * s, light, (mz[0] as Vector3) + Vector3(sx * 0.15 * s, 0, -0.06 * s), Vector3(1, 0.85, 0.8))
		CM.cyl(b, 0.02 * s, 0.05 * s, 0.45 * s, Color("fbf6ea"), (mz[0] as Vector3) + Vector3(sx * 0.12 * s, -0.3 * s, -0.02 * s), Vector3(-15, 0, 0), 8)
	CM.ball(b, 0.09 * s, Color("5a3a3a"), (mz[0] as Vector3) + Vector3(0, 0.12 * s, 0.05 * s), Vector3(1.4, 0.8, 0.8))
	var eo := c + Vector3(0, 0, r * hs.z)
	if awake:
		CM.face(fb, eb, eo, c, r, hs, {"eu": 0.34, "ev": 0.18, "ew": 0.15, "eh": 0.14, "iris": Color("4a3020"), "skip_mouth": true, "lash": false, "look": Vector2(0.0, 0.0)})
		# the judging eyebrow: one flat, one way up
		CM.stroke(fb, c, r, hs, [Vector2(-0.48, 0.42), Vector2(-0.34, 0.43), Vector2(-0.22, 0.41)], r * 0.05, INK)
		CM.stroke(fb, c, r, hs, [Vector2(0.2, 0.5), Vector2(0.34, 0.6), Vector2(0.48, 0.55)], r * 0.05, INK)
	else:
		CM.face(fb, eb, eo, c, r, hs, {"eu": 0.34, "ev": 0.18, "ew": 0.15, "eh": 0.2, "mood": "sleepy", "skip_mouth": true, "blush": BLUSH})
	_finish(root, body, b, fb, eb, eo)
	return root


## The Very Small Exhibit: a 4 cm shrimp. (Wave at it.)
static func shrimp(col: Color, s: float = 1.0) -> Node3D:
	var root := _node("Shrimp")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	for k in 6:
		var a := k * 0.5
		CM.ball(b, (0.1 - k * 0.012) * s, col.lightened(k * 0.04), Vector3(0, 0.1 * s + sin(a) * 0.12 * s, cos(a) * 0.16 * s - 0.08 * s), Vector3(1, 0.9, 1), Vector3.ZERO, 10)
	CM.ball(b, 0.06 * s, col.lightened(0.2), Vector3(0, 0.25 * s, -0.25 * s), Vector3(1.5, 0.4, 1))
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.005 * s, 0.008 * s, 0.3 * s, col.darkened(0.2), Vector3(sx * 0.04 * s, 0.22 * s, 0.22 * s), Vector3(60, sx * 20, 0), 4)
	var eo := Vector3(0, 0.16 * s, 0.13 * s)
	for sx in [-1.0, 1.0]:
		CM.ball(eb, 0.025 * s, Color.WHITE, Vector3(sx * 0.04 * s, 0, 0))
		CM.ball(eb, 0.016 * s, INK, Vector3(sx * 0.04 * s, 0, 0.012 * s))
	_finish(root, body, b, fb, eb, eo)
	return root


# ================================================================ big friendly fish

## A gentle whale shark ("Big Gulliver"), ~6 m long at s = 1.
static func whale_shark(s: float = 1.0) -> Node3D:
	var root := _node("WhaleShark")
	var body := _node("Body")
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var col := Color("4f6c95")
	var belly := Color("eef2f6")
	var c := Vector3(0, 0, 0.6 * s)
	var r := 1.1 * s
	var hs := Vector3(1.2, 0.8, 2.0)
	CM.ball(b, r, col, c, hs)
	CM.ball(b, r * 0.95, belly, c + Vector3(0, -0.25 * s, 0.1 * s), Vector3(1.1, 0.55, 1.95))
	CM.ball(b, 0.7 * s, col, Vector3(0, 0, -1.7 * s), Vector3(1.0, 0.85, 1.6))
	# fins
	CM.ball(b, 0.5 * s, col.darkened(0.05), Vector3(0, 0.9 * s, -0.5 * s), Vector3(0.18, 1.0, 0.9), Vector3(-25, 0, 0))
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.55 * s, col.darkened(0.05), Vector3(sx * 1.35 * s, -0.4 * s, 0.6 * s), Vector3(1.2, 0.14, 0.6), Vector3(0, sx * 25, -sx * 18))
	# spots and stripes
	for k in 22:
		var u := fmod(k * 0.37, 1.0) * 1.6 - 0.8
		var v := fmod(k * 0.61, 1.0) * 0.6 + 0.1
		var sp := CM.surf(c, r, hs, u * 0.9, v)
		var sp2: Vector3 = (sp[0] as Vector3) + Vector3(0, 0, -absf(u) * 1.4 * s)
		var nn: Vector3 = sp[1]
		CM.dot(fb, sp2, nn, 0.07 * s, 0.07 * s, Color("dfe8f4"), 0.01)
	var eo := c + Vector3(0, 0, r * hs.z)
	# wide happy mouth on the blunt front, tiny eyes at the corners
	for sx in [-1.0, 1.0]:
		var e := CM.surf(c, r, hs, sx * 0.72, 0.12)
		CM.bead_eye(eb, (e[0] as Vector3) - eo, e[1], 0.1 * s)
		var bl := CM.surf(c, r, hs, sx * 0.62, -0.12)
		CM.dot(fb, bl[0], bl[1], 0.12 * s, 0.07 * s, BLUSH, 0.004)
	CM.stroke(fb, c, r, hs, [Vector2(-0.55, -0.12), Vector2(-0.3, -0.3), Vector2(0.0, -0.34), Vector2(0.3, -0.3), Vector2(0.55, -0.12)], r * 0.06, Color("2a3348"))
	_finish(root, body, b, fb, eb, eo)
	var tail := _node("Tail")
	tail.position = Vector3(0, 0, -2.6 * s)
	body.add_child(tail)
	var tb := GM.begin()
	CM.ball(tb, 0.45 * s, col, Vector3(0, 0, -0.5 * s), Vector3(0.45, 0.45, 1.3))
	CM.ball(tb, 0.7 * s, col.darkened(0.06), Vector3(0, 0.55 * s, -1.2 * s), Vector3(0.12, 1.2, 0.5), Vector3(-30, 0, 0))
	CM.ball(tb, 0.45 * s, col.darkened(0.06), Vector3(0, -0.35 * s, -1.05 * s), Vector3(0.12, 1.1, 0.5), Vector3(35, 0, 0))
	CM.commit(tail, tb, "body")
	return root


# ================================================================ mesh-only (MultiMesh)

## A tiny white-ish fish (tinted per instance by MultiMesh colours), faces +Z.
static func fish_mesh(round_body: bool = false) -> ArrayMesh:
	var key := "fish|%s" % round_body
	if _cache.has(key):
		return _cache[key]
	var b := GM.begin()
	var w := Color(1, 1, 1)
	var sc := Vector3(0.45, 0.9, 1.3) if not round_body else Vector3(0.5, 1.0, 1.0)
	CM.ball(b, 0.16, w, Vector3.ZERO, sc, Vector3.ZERO, 10)
	CM.ball(b, 0.1, w.darkened(0.25), Vector3(0, 0, -0.27), Vector3(0.2, 1.0, 0.8), Vector3(0, 0, 0), 8)
	CM.ball(b, 0.06, w.darkened(0.15), Vector3(0, 0.13, -0.03), Vector3(0.2, 0.9, 1.0), Vector3(0, 0, 0), 6)
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.032, Color(1, 1, 1), Vector3(sx * 0.065, 0.03, 0.12), Vector3.ONE, Vector3.ZERO, 6)
		CM.ball(b, 0.02, INK, Vector3(sx * 0.078, 0.032, 0.13), Vector3.ONE, Vector3.ZERO, 6)
	var m := GM.commit(b)
	_cache[key] = m
	return m


## A jellyfish bell + ribbon tentacles (white; tinted per instance).
static func jelly_mesh() -> ArrayMesh:
	if _cache.has("jelly"):
		return _cache["jelly"]
	var b := GM.begin()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.35
	sm.is_hemisphere = true
	sm.radial_segments = 14
	sm.rings = 5
	GM.add(b, sm, GM.xf(Vector3.ZERO), Color(1, 1, 1))
	CM.ball(b, 0.2, Color(1, 1, 1).darkened(0.2), Vector3(0, 0.05, 0), Vector3(1, 0.6, 1), Vector3.ZERO, 8)
	for k in 6:
		var a := k * TAU / 6.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.2
		CM.cyl(b, 0.015, 0.006, 0.7 + (k % 3) * 0.2, Color(1, 1, 1).darkened(0.1), d + Vector3(0, -0.38 - (k % 3) * 0.1, 0), Vector3(0, 0, 0), 4)
	# two dot eyes and a smile on the bell (jellies here are friendly)
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.035, Color(0.15, 0.1, 0.25), Vector3(sx * 0.1, 0.13, 0.27), Vector3(1, 1.2, 0.5), Vector3.ZERO, 6)
	var m := GM.commit(b)
	_cache["jelly"] = m
	return m


## Little pink heart (two lobes + a point), faces +Z.
static func heart_mesh() -> ArrayMesh:
	if _cache.has("heart"):
		return _cache["heart"]
	var b := GM.begin()
	var c := Color("ff5d8f")
	CM.ball(b, 0.12, c, Vector3(-0.08, 0.06, 0), Vector3(1, 1, 0.6))
	CM.ball(b, 0.12, c, Vector3(0.08, 0.06, 0), Vector3(1, 1, 0.6))
	CM.box(b, Vector3(0.17, 0.17, 0.12), c, Vector3(0, -0.04, 0), Vector3(0, 0, 45))
	var m := GM.commit(b)
	_cache["heart"] = m
	return m


## Kelp blade strip (vertex colour), ~h tall, for the kelp sway shader.
static func kelp_mesh(h: float) -> ArrayMesh:
	var key := "kelp|%.1f" % h
	if _cache.has(key):
		return _cache[key]
	var b := GM.begin()
	var n := 10
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var w0 := 0.12 + sin(t0 * PI) * 0.12
		var w1 := 0.12 + sin(t1 * PI) * 0.12
		var c0 := Color("4f8a2a").lerp(Color("b8c94a"), t0)
		var c1 := Color("4f8a2a").lerp(Color("b8c94a"), t1)
		var x0 := sin(t0 * 5.0) * 0.12
		var x1 := sin(t1 * 5.0) * 0.12
		for side in [1.0, -1.0]:
			var p0 := Vector3(x0 - w0, t0 * h, 0)
			var p1 := Vector3(x0 + w0, t0 * h, 0)
			var p2 := Vector3(x1 + w1, t1 * h, 0)
			var p3 := Vector3(x1 - w1, t1 * h, 0)
			if side > 0.0:
				GM.tri(b, p0, p2, p1, c0.lerp(c1, 0.5), Vector3.BACK * -1.0)
				GM.tri(b, p0, p3, p2, c0.lerp(c1, 0.5), Vector3.BACK * -1.0)
			else:
				GM.tri(b, p0, p1, p2, c0.lerp(c1, 0.5), Vector3.BACK)
				GM.tri(b, p0, p2, p3, c0.lerp(c1, 0.5), Vector3.BACK)
		if k % 3 == 1:
			CM.ball(b, 0.07, Color("c9a24a"), Vector3(x0 + w0 + 0.04, t0 * h, 0), Vector3.ONE, Vector3.ZERO, 6)
	var m := GM.commit(b)
	_cache[key] = m
	return m
