extends RefCounted
## BIOSLOP grotto friends: models + idle/react animation (GROTTO agent).
##   const NPCS = preload("res://scripts/bs_grotto_npcs.gd")
##   NPCS.build(id) -> Npc (Node3D)   feet at y 0, faces +Z, ~0.9-1.8 m tall
##       npc.height                      top of the head (for the talk cue / bubble)
##       npc.look_at_x(world_x, interest) turn a little toward a hero (interest 0..1)
##       npc.notice()                    a happy little hop (a hero came close)
##       npc.talking = true/false        mouth flaps + squash while a line shows
##       npc.cheer()                     gift dance (spin + hops)
##   NPCS.props(id, parent)              the friend's furniture (around x 0, z -2..0)
##   NPCS.silhouette(node)               paints a model flat ink (gallery: not found yet)
## Chunky primitives (Toon) with ink outlines, 2-4 colours, face first.

const Toon = preload("res://scripts/toon.gd")
const INK := Color(0.10, 0.07, 0.13)
const WHITE := Color(1, 1, 1)
const BLUSH := Color("ff8aa8")

const IDS := ["purl", "pinch", "upperton", "glimmer", "octavia", "chuckles", "pip", "wobbles",
	"parsnip", "sock", "lunelle", "regolith", "ping", "drizzle", "peekaboo",
	"rinse", "nebbie", "cloche", "nana", "dusty"]


class Npc extends Node3D:
	var id := ""
	var body: Node3D          # squash pivot at the feet
	var head: Node3D
	var arm: Node3D           # waving arm pivot (may be null)
	var arm_rest := 0.25
	var arm_wave := 2.3
	var extras: Array = []    # [node, mode, base, amp, speed, phase]
	var eyes: Array = []
	var mouth: Node3D
	var style := "sway"       # sway | bob | float | hop
	var lift := 0.0           # float height for floaty friends
	var height := 1.4
	var t := 0.0
	var interest := 0.0
	var look := 0.0
	var talking := false
	var hop_t := 0.0
	var happy_t := 0.0
	var blink_t := 2.0
	var shy := false          # peekaboo hides when someone comes close

	func look_at_x(wx: float, amount: float) -> void:
		interest = clampf(amount, 0.0, 1.0)
		look = clampf((wx - global_position.x) * 0.6, -1.0, 1.0) if is_inside_tree() else 0.0

	func notice() -> void:
		hop_t = 0.45

	func cheer() -> void:
		happy_t = 1.6

	func _process(delta: float) -> void:
		t += delta
		if body == null:
			return
		var y := lift
		var sq := 1.0
		match style:
			"float":
				y += sin(t * 1.7) * 0.14
			"bob":
				y += absf(sin(t * 2.2)) * 0.05
				sq = 1.0 + sin(t * 4.4) * 0.025
			"hop":
				var ph := fmod(t, 2.6)
				if ph < 0.4:
					y += sin(ph / 0.4 * PI) * 0.28
			_:
				body.rotation.z = sin(t * 1.3) * 0.05
		if hop_t > 0.0:
			hop_t = maxf(0.0, hop_t - delta)
			y += sin((0.45 - hop_t) / 0.45 * PI) * 0.35
		var yaw := look * 0.6 * interest
		if happy_t > 0.0:
			happy_t = maxf(0.0, happy_t - delta)
			var k := 1.0 - happy_t / 1.6
			yaw = k * TAU * 2.0
			y += absf(sin(k * PI * 3.0)) * 0.4
		if talking:
			sq *= 1.0 + sin(t * 13.0) * 0.035
		body.position.y = y
		body.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
		body.rotation.y = lerp_angle(body.rotation.y, yaw, minf(1.0, delta * 6.0)) if happy_t <= 0.0 else yaw
		if shy and head != null:
			# peeks over its cushion fort; ducks when a hero is near and not talking
			var down := interest > 0.5 and not talking and happy_t <= 0.0
			var ty := -0.55 if down else 0.0
			if not down:
				ty += sin(t * 1.1) * 0.06
			head.position.y = lerpf(head.position.y, float(head.get_meta("y0", 0.0)) + ty, minf(1.0, delta * 5.0))
		if arm != null:
			var tgt := arm_rest
			if (interest > 0.5 and not talking) or happy_t > 0.0:
				tgt = arm_wave + sin(t * 10.0) * 0.4
			elif talking:
				tgt = arm_rest + 0.6 + sin(t * 3.0) * 0.3
			arm.rotation.z = lerp_angle(arm.rotation.z, tgt, minf(1.0, delta * 10.0))
		for e in extras:
			var n: Node3D = e[0]
			if not is_instance_valid(n):
				continue
			var v: float = float(e[2]) + float(e[3]) * sin(t * float(e[4]) + float(e[5]))
			match String(e[1]):
				"rx": n.rotation.x = v
				"ry": n.rotation.y = v
				"rz": n.rotation.z = v
				"py": n.position.y = v
				"px": n.position.x = v
				"s": n.scale = Vector3.ONE * v
				"spin": n.rotation.z = float(e[2]) + t * float(e[4])
		if mouth != null:
			mouth.scale.y = (1.0 + 2.2 * absf(sin(t * 14.0))) if talking else 1.0
		blink_t -= delta
		var shut := blink_t < 0.12
		if blink_t <= 0.0:
			blink_t = randf_range(2.0, 4.5)
		for ey in eyes:
			if is_instance_valid(ey):
				(ey as Node3D).scale.y = 0.12 if shut else 1.0


# ================================================================ helpers

static func _mat_glass(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.6
	return m


static func glow(parent: Node, r: float, c: Color, pos: Vector3, e: float = 2.0) -> MeshInstance3D:
	var m := Toon.ball(parent, r, c, pos, Vector3.ONE, false)
	m.material_override = Toon.mat(c, false, e)
	return m


static func _node(parent: Node, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## An eye on the front of a head (centre c, radius R): white, big pupil, shine.
static func _eye(parent: Node3D, c: Vector3, R: float, ex: float, ey: float, r: float, iris: Color = INK) -> Node3D:
	var z := sqrt(maxf(0.0, R * R - ex * ex - ey * ey)) * 0.93
	var e := _node(parent, c + Vector3(ex, ey, z))
	Toon.ball(e, r, WHITE, Vector3.ZERO, Vector3(1, 1.15, 0.6), true)
	Toon.ball(e, r * 0.62, iris, Vector3(0, -r * 0.08, r * 0.3), Vector3(1, 1.1, 0.6), false)
	Toon.ball(e, r * 0.2, WHITE, Vector3(r * 0.2, r * 0.18, r * 0.62), Vector3.ONE, false)
	return e


## Two eyes + blush + a little smile on a ball head. Returns the mouth pivot.
static func face(n: Npc, parent: Node3D, c: Vector3, R: float, er: float = 0.0, spread: float = 0.0, ey: float = 0.05, blush: bool = true, iris: Color = INK) -> Node3D:
	var r := er if er > 0.0 else R * 0.24
	var sp := spread if spread > 0.0 else R * 0.38
	for sx in [-1.0, 1.0]:
		n.eyes.append(_eye(parent, c, R, sx * sp, R * ey, r, iris))
		if blush:
			var bz := sqrt(maxf(0.0, R * R - pow(sx * sp * 1.45, 2) - pow(R * 0.22, 2))) * 0.95
			Toon.ball(parent, r * 0.55, BLUSH, c + Vector3(sx * sp * 1.45, -R * 0.22, bz), Vector3(1, 0.55, 0.3), false)
	var mz := sqrt(maxf(0.0, R * R - pow(R * 0.34, 2))) * 0.97
	var m := _node(parent, c + Vector3(0, -R * 0.34, mz))
	Toon.ball(m, R * 0.13, Color("5a1a2a"), Vector3.ZERO, Vector3(1.4, 0.45, 0.4), false)
	n.mouth = m
	return m


static func _arm(n: Npc, parent: Node3D, shoulder: Vector3, length: float, r: float, c: Color, hand: Color) -> Node3D:
	var a := _node(parent, shoulder)
	Toon.cyl(a, r, r, length, c, Vector3(0, -length * 0.5, 0))
	Toon.ball(a, r * 1.35, hand, Vector3(0, -length, 0))
	n.arm = a
	a.rotation.z = n.arm_rest
	return a


static func _new(id: String) -> Npc:
	var n := Npc.new()
	n.id = id
	n.name = "Friend_" + id
	n.body = _node(n)
	n.blink_t = randf_range(0.5, 3.0)
	return n


# ================================================================ cast

static func build(id: String) -> Npc:
	var n := _new(id)
	match id:
		"purl": _purl(n)
		"pinch": _pinch(n)
		"upperton": _upperton(n)
		"glimmer": _glimmer(n)
		"octavia": _octavia(n)
		"chuckles": _chuckles(n)
		"pip": _pip(n)
		"wobbles": _wobbles(n)
		"parsnip": _parsnip(n)
		"sock": _sock(n)
		"lunelle": _lunelle(n)
		"regolith": _regolith(n)
		"ping": _ping(n)
		"drizzle": _drizzle(n)
		"peekaboo": _peekaboo(n)
		"rinse": _rinse(n)
		"nebbie": _nebbie(n)
		"cloche": _cloche(n)
		"nana": _nana(n)
		"dusty": _dusty(n)
		_: _wobbles(n)
	return n


# Auntie Purl: a retired slop-blob librarian, knitting a scarf for a lighthouse.
static func _purl(n: Npc) -> void:
	var b := n.body
	var c := Color("6fd6b0")
	Toon.ball(b, 0.62, c, Vector3(0, 0.62, 0), Vector3(1.1, 1.0, 0.95))
	n.head = _node(b, Vector3.ZERO)
	var hc := Vector3(0, 0.82, 0.05)
	face(n, b, hc, 0.6, 0.12, 0.2, 0.12)
	# cat-eye reading glasses
	for sx in [-1.0, 1.0]:
		var g := Toon.add_mesh(b, Toon.torus_mesh(0.1, 0.15), Color("c23a6a"), hc + Vector3(sx * 0.2, 0.08, 0.5), Vector3(90, 0, 0), false)
		g.scale = Vector3(1.1, 1, 0.9)
	Toon.box(b, Vector3(0.12, 0.03, 0.03), Color("c23a6a"), hc + Vector3(0, 0.1, 0.55), Vector3.ZERO, false)
	# silver bun + pencil
	Toon.ball(b, 0.24, Color("d8dce8"), Vector3(0, 1.32, -0.08))
	Toon.cyl(b, 0.025, 0.025, 0.55, Color("ffd23f"), Vector3(0.05, 1.38, -0.08), Vector3(0, 0, 65))
	# knitting: two needles that clack + the scarf spilling down
	var kn := _node(b, Vector3(0, 0.5, 0.62))
	var n1 := _node(kn, Vector3(-0.08, 0, 0))
	Toon.cyl(n1, 0.025, 0.025, 0.6, Color("e8e0d0"), Vector3(0, 0.15, 0), Vector3(0, 0, -30))
	var n2 := _node(kn, Vector3(0.08, 0, 0))
	Toon.cyl(n2, 0.025, 0.025, 0.6, Color("e8e0d0"), Vector3(0, 0.15, 0), Vector3(0, 0, 30))
	Toon.box(kn, Vector3(0.36, 0.3, 0.1), Color("ff6a8a"), Vector3(0, -0.1, 0))
	for i in 3:
		Toon.box(kn, Vector3(0.36, 0.05, 0.11), Color("ffd8e0"), Vector3(0, -0.2 + i * 0.1, 0), Vector3.ZERO, false)
	Toon.box(b, Vector3(0.34, 0.5, 0.08), Color("ff6a8a"), Vector3(0.05, 0.08, 0.68), Vector3(0, 0, 6))
	n.extras.append([n1, "rz", 0.0, 0.35, 7.0, 0.0])
	n.extras.append([n2, "rz", 0.0, 0.35, 7.0, PI])
	for sx in [-1.0, 1.0]:
		Toon.ball(b, 0.13, c.darkened(0.1), Vector3(sx * 0.2, 0.55, 0.62))
	n.style = "bob"
	n.height = 1.6


# Curator Pinch: a tiny hermit crab who runs a one-shell museum.
static func _pinch(n: Npc) -> void:
	var b := n.body
	var red := Color("ff6a4a")
	# the shell house on its back
	var sh := Color("f4e2c4")
	Toon.ball(b, 0.55, sh, Vector3(-0.05, 0.75, -0.3), Vector3(1.0, 1.05, 0.9))
	Toon.cyl(b, 0.0, 0.36, 0.55, sh.darkened(0.08), Vector3(-0.05, 1.42, -0.3), Vector3(0, 0, -12))
	for i in 3:
		Toon.add_mesh(b, Toon.torus_mesh(0.42 - i * 0.1, 0.5 - i * 0.1), Color("e0a070"), Vector3(-0.05, 0.8 + i * 0.25, -0.3), Vector3(0, 0, -8), false)
	# body + legs
	Toon.ball(b, 0.38, red, Vector3(0, 0.38, 0.12), Vector3(1.2, 0.8, 1.0))
	for sx in [-1.0, 1.0]:
		for j in 2:
			Toon.cyl(b, 0.05, 0.05, 0.4, red.darkened(0.15), Vector3(sx * (0.32 + j * 0.12), 0.15, 0.05 - j * 0.15), Vector3(0, 0, sx * 50))
	# eye stalks
	n.head = _node(b, Vector3(0, 0.5, 0.2))
	for sx in [-1.0, 1.0]:
		var st := _node(n.head, Vector3(sx * 0.14, 0.0, 0.1))
		Toon.cyl(st, 0.045, 0.045, 0.42, red, Vector3(0, 0.21, 0))
		var e := _node(st, Vector3(0, 0.48, 0))
		Toon.ball(e, 0.14, WHITE, Vector3.ZERO)
		Toon.ball(e, 0.085, INK, Vector3(0, 0, 0.09), Vector3(1, 1, 0.6), false)
		Toon.ball(e, 0.03, WHITE, Vector3(0.03, 0.04, 0.15), Vector3.ONE, false)
		n.eyes.append(e)
		n.extras.append([st, "rz", sx * 0.12, 0.12, 2.0, sx])
	var m := _node(b, Vector3(0, 0.36, 0.55))
	Toon.ball(m, 0.06, Color("5a1a2a"), Vector3.ZERO, Vector3(1.5, 0.5, 0.4), false)
	n.mouth = m
	# claws: the right one waves a tiny magnifying glass
	Toon.ball(b, 0.17, red, Vector3(-0.5, 0.45, 0.35), Vector3(1.2, 0.8, 0.8))
	var a := _node(b, Vector3(0.42, 0.42, 0.3))
	Toon.cyl(a, 0.06, 0.06, 0.3, red, Vector3(0, -0.12, 0))
	Toon.ball(a, 0.17, red, Vector3(0, -0.3, 0), Vector3(1.2, 0.8, 0.8))
	Toon.add_mesh(a, Toon.torus_mesh(0.07, 0.11), Color("ffd23f"), Vector3(0.05, -0.55, 0.05), Vector3(90, 0, 0), false)
	var lens := Toon.cyl(a, 0.075, 0.075, 0.02, Color("bfe8ff"), Vector3(0.05, -0.55, 0.05), Vector3(90, 0, 0), false)
	lens.material_override = Toon.mat(Color("bfe8ff"), false, 0.6)
	n.arm = a
	n.arm_rest = 0.6
	n.arm_wave = 2.6
	a.rotation.z = n.arm_rest
	n.style = "bob"
	n.height = 1.75


# Mr. Upperton: a tin lift operator still waiting for passengers since 1957.
static func _upperton(n: Npc) -> void:
	var b := n.body
	var suit := Color("a8243a")
	var gold := Color("ffcf5a")
	var tin := Color("b8c4cc")
	Toon.cyl(b, 0.18, 0.2, 0.55, Color("3a2a40"), Vector3(0, 0.27, 0))
	Toon.cyl(b, 0.38, 0.32, 0.7, suit, Vector3(0, 0.9, 0))
	for i in 3:
		glow(b, 0.05, gold, Vector3(0, 0.72 + i * 0.17, 0.36), 0.6)
	Toon.box(b, Vector3(0.82, 0.08, 0.2), gold, Vector3(0, 1.22, 0.0), Vector3.ZERO, false)
	n.head = _node(b)
	var hc := Vector3(0, 1.58, 0)
	Toon.ball(b, 0.38, tin, hc)
	face(n, b, hc, 0.38, 0.1, 0.14, 0.12, true)
	Toon.ball(b, 0.11, Color("5a4030"), hc + Vector3(-0.09, -0.08, 0.35), Vector3(1.3, 0.5, 0.6), false)
	Toon.ball(b, 0.11, Color("5a4030"), hc + Vector3(0.09, -0.08, 0.35), Vector3(1.3, 0.5, 0.6), false)
	# pillbox cap
	Toon.cyl(b, 0.24, 0.26, 0.22, suit, hc + Vector3(0.04, 0.4, 0), Vector3(0, 0, -8))
	Toon.cyl(b, 0.27, 0.27, 0.06, gold, hc + Vector3(0.04, 0.32, 0), Vector3(0, 0, -8), false)
	# ear bolts
	for sx in [-1.0, 1.0]:
		Toon.cyl(b, 0.07, 0.07, 0.1, gold, hc + Vector3(sx * 0.39, 0, 0), Vector3(0, 0, 90), false)
	Toon.cyl(b, 0.09, 0.09, 0.55, suit, Vector3(-0.42, 0.95, 0), Vector3(0, 0, -8))
	Toon.ball(b, 0.12, WHITE, Vector3(-0.46, 0.66, 0))
	_arm(n, b, Vector3(0.42, 1.18, 0), 0.5, 0.09, suit, WHITE)
	n.style = "sway"
	n.height = 2.15


# Glimmer: a lost lantern fish who is scared of the dark. Its lamp keeps flickering.
static func _glimmer(n: Npc) -> void:
	var b := n.body
	var c := Color("3a5ac8")
	Toon.ball(b, 0.55, c, Vector3(0, 0.0, 0), Vector3(1.25, 1.0, 0.85))
	Toon.ball(b, 0.42, Color("9ab8ff"), Vector3(0, -0.15, 0.15), Vector3(1.1, 0.7, 0.8))
	n.head = _node(b)
	face(n, b, Vector3(0.12, 0.08, 0.0), 0.5, 0.17, 0.2, 0.1, true)
	# tail + fins
	Toon.add_mesh(b, Toon.prism_mesh(Vector3(0.6, 0.55, 0.1)), Color("6a8aff"), Vector3(-0.8, 0.0, 0), Vector3(0, 0, 90))
	var fin := _node(b, Vector3(0.3, -0.2, 0.35))
	Toon.ball(fin, 0.16, Color("6a8aff"), Vector3.ZERO, Vector3(1.3, 0.5, 0.4))
	n.extras.append([fin, "rz", 0.2, 0.4, 6.0, 0.0])
	# the lure: a curly stalk and a warm little lamp that flickers
	Toon.cyl(b, 0.035, 0.035, 0.5, c.darkened(0.2), Vector3(0.12, 0.72, 0.05), Vector3(0, 0, -25))
	var lamp := _node(b, Vector3(0.32, 0.98, 0.1))
	glow(lamp, 0.15, Color("ffe07a"), Vector3.ZERO, 3.0)
	n.extras.append([lamp, "s", 1.0, 0.18, 9.0, 0.0])
	n.style = "float"
	n.lift = 1.0
	n.height = 2.2


# Postie Octavia: an octopus who delivers letters nobody sent (they're all nice).
static func _octavia(n: Npc) -> void:
	var b := n.body
	var c := Color("b064d8")
	var hc := Vector3(0, 1.0, 0)
	Toon.ball(b, 0.55, c, hc, Vector3(1.0, 1.1, 0.95))
	n.head = _node(b)
	face(n, b, hc + Vector3(0, -0.08, 0), 0.52, 0.14, 0.2, 0.0)
	# postal cap
	Toon.cyl(b, 0.42, 0.45, 0.16, Color("2a4aa8"), hc + Vector3(0, 0.55, 0), Vector3(-6, 0, 0))
	Toon.box(b, Vector3(0.5, 0.05, 0.3), Color("1a2a68"), hc + Vector3(0, 0.5, 0.4), Vector3(-10, 0, 0))
	glow(b, 0.07, Color("ffd23f"), hc + Vector3(0, 0.6, 0.42), 0.8)
	# tentacles (they wiggle)
	for i in 6:
		var ang := -PI * 0.85 + i * (PI * 1.7 / 5.0)
		var tn := _node(b, Vector3(cos(ang) * 0.32, 0.55, sin(ang) * 0.1 + 0.15))
		for j in 4:
			Toon.ball(tn, 0.13 - j * 0.022, c.darkened(0.06 * j), Vector3(cos(ang) * j * 0.08, -j * 0.14, 0))
		n.extras.append([tn, "rz", 0.0, 0.25, 3.0, i * 1.1])
	# satchel full of letters
	Toon.box(b, Vector3(0.42, 0.32, 0.16), Color("8a5a2a"), Vector3(0.46, 0.62, 0.3), Vector3(0, 0, -8))
	for i in 3:
		Toon.box(b, Vector3(0.3, 0.2, 0.03), Color("fff4dc"), Vector3(0.42 + i * 0.03, 0.8 + i * 0.03, 0.26 - i * 0.04), Vector3(0, 0, -8 + i * 10), false)
	_arm(n, b, Vector3(-0.42, 0.75, 0.1), 0.45, 0.09, c, c.lightened(0.1))
	n.arm_rest = -0.4
	n.arm_wave = -2.3
	n.style = "float"
	n.lift = 0.5
	n.height = 2.3


# Chuckles-9: a robot who knows exactly one joke and is very proud of it.
static func _chuckles(n: Npc) -> void:
	var b := n.body
	var org := Color("ff9a3a")
	var grey := Color("d8dde4")
	for sx in [-1.0, 1.0]:
		Toon.box(b, Vector3(0.28, 0.28, 0.6), Color("4a4f5a"), Vector3(sx * 0.24, 0.14, 0))
	Toon.box(b, Vector3(0.75, 0.62, 0.5), org, Vector3(0, 0.62, 0))
	var dial := glow(b, 0.08, Color("ff4f6a"), Vector3(-0.16, 0.66, 0.26), 1.5)
	n.extras.append([dial, "s", 1.0, 0.3, 4.0, 0.0])
	glow(b, 0.08, Color("7dff4f"), Vector3(0.12, 0.66, 0.26), 1.5)
	n.head = _node(b, Vector3(0, 1.25, 0))
	Toon.box(n.head, Vector3(0.82, 0.62, 0.6), grey, Vector3.ZERO)
	Toon.box(n.head, Vector3(0.66, 0.44, 0.04), Color("102030"), Vector3(0, 0, 0.3), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		var e := _node(n.head, Vector3(sx * 0.16, 0.06, 0.33))
		var em := Toon.box(e, Vector3(0.13, 0.15, 0.02), Color("5af0ff"), Vector3.ZERO, Vector3.ZERO, false)
		em.material_override = Toon.mat(Color("5af0ff"), false, 2.0)
		n.eyes.append(e)
	var m := _node(n.head, Vector3(0, -0.12, 0.33))
	var mm := Toon.box(m, Vector3(0.24, 0.04, 0.02), Color("5af0ff"), Vector3.ZERO, Vector3.ZERO, false)
	mm.material_override = Toon.mat(Color("5af0ff"), false, 2.0)
	n.mouth = m
	var ant := _node(n.head, Vector3(0, 0.31, 0))
	Toon.cyl(ant, 0.03, 0.03, 0.35, Color("4a4f5a"), Vector3(0, 0.17, 0))
	glow(ant, 0.08, Color("ff4f6a"), Vector3(0, 0.38, 0), 2.0)
	n.extras.append([ant, "rz", 0.0, 0.25, 5.0, 0.0])
	Toon.cyl(b, 0.08, 0.08, 0.5, Color("4a4f5a"), Vector3(-0.47, 0.62, 0), Vector3(0, 0, -12))
	Toon.ball(b, 0.12, grey, Vector3(-0.52, 0.38, 0))
	_arm(n, b, Vector3(0.45, 0.86, 0), 0.48, 0.08, Color("4a4f5a"), grey)
	n.style = "bob"
	n.height = 2.0


# Pip Countdown: a mouse astronaut who has been counting down since Tuesday.
static func _pip(n: Npc) -> void:
	var b := n.body
	var suit := Color("f4f4f0")
	var fur := Color("a8a0b0")
	Toon.ball(b, 0.32, suit, Vector3(0, 0.38, 0), Vector3(1, 1.15, 1))
	Toon.box(b, Vector3(0.22, 0.16, 0.06), Color("ff7a3a"), Vector3(0, 0.45, 0.31), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		Toon.ball(b, 0.11, Color("ff7a3a"), Vector3(sx * 0.15, 0.07, 0.05), Vector3(1, 0.7, 1.3))
	n.head = _node(b)
	var hc := Vector3(0, 0.92, 0)
	Toon.ball(b, 0.3, fur, hc)
	face(n, b, hc, 0.3, 0.085, 0.12, 0.12)
	Toon.ball(b, 0.06, Color("ff6a9a"), hc + Vector3(0, -0.03, 0.3), Vector3.ONE, false)
	for sx in [-1.0, 1.0]:
		var ear := _node(b, hc + Vector3(sx * 0.27, 0.24, -0.02))
		Toon.ball(ear, 0.17, fur, Vector3.ZERO, Vector3(1, 1, 0.35))
		Toon.ball(ear, 0.11, Color("ffb0c8"), Vector3(0, 0, 0.05), Vector3(1, 1, 0.3), false)
		n.extras.append([ear, "rz", sx * -0.15, 0.12, 2.6, sx])
	var helm := Toon.ball(b, 0.5, Color(0.8, 0.95, 1.0, 0.22), hc + Vector3(0, 0.04, 0), Vector3.ONE, false)
	helm.material_override = _mat_glass(Color(0.8, 0.95, 1.0, 0.2))
	Toon.add_mesh(b, Toon.torus_mesh(0.3, 0.4), Color("c8ccd8"), hc + Vector3(0, -0.36, 0))
	# tail
	var tl := _node(b, Vector3(-0.25, 0.25, -0.2))
	Toon.cyl(tl, 0.03, 0.03, 0.55, Color("ffb0c8"), Vector3(-0.2, 0.15, 0), Vector3(0, 0, 50))
	n.extras.append([tl, "rz", 0.0, 0.25, 4.0, 0.0])
	_arm(n, b, Vector3(0.28, 0.52, 0), 0.3, 0.07, suit, fur)
	n.style = "hop"
	n.height = 1.55


# Wobbles: a little slop blob who REALLY wants to be a rocket (cardboard fins).
static func _wobbles(n: Npc) -> void:
	var b := n.body
	var c := Color("8ee04a")
	Toon.ball(b, 0.55, c, Vector3(0, 0.55, 0), Vector3(1.0, 1.05, 0.95))
	n.head = _node(b)
	face(n, b, Vector3(0, 0.62, 0), 0.55, 0.16, 0.2, 0.05)
	var card := Color("d8a868")
	Toon.cyl(b, 0.0, 0.34, 0.55, Color("ff5a5a"), Vector3(0, 1.32, 0), Vector3(0, 0, 0))
	Toon.cyl(b, 0.35, 0.35, 0.06, card, Vector3(0, 1.06, 0), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		Toon.box(b, Vector3(0.32, 0.38, 0.06), card, Vector3(sx * 0.6, 0.26, 0), Vector3(0, 0, sx * -20))
	Toon.box(b, Vector3(0.3, 0.06, 0.04), Color("e8e0c8"), Vector3(0.15, 0.95, 0.42), Vector3(0, 0, 20), false)
	# a wobbly little "exhaust" puff
	var puff := _node(b, Vector3(0, 0.02, -0.1))
	glow(puff, 0.12, Color("ffb03a"), Vector3.ZERO, 1.6)
	n.extras.append([puff, "s", 0.8, 0.3, 11.0, 0.0])
	n.style = "hop"
	n.height = 1.7


# Professor Parsnip: a floating botanist who reads bedtime stories to the tomatoes.
static func _parsnip(n: Npc) -> void:
	var b := n.body
	var cream := Color("f2e2b0")
	Toon.cyl(b, 0.38, 0.06, 1.1, cream, Vector3(0, 0.6, 0))
	Toon.ball(b, 0.38, cream, Vector3(0, 1.15, 0))
	for i in 3:
		Toon.box(b, Vector3(0.6 - i * 0.12, 0.025, 0.02), cream.darkened(0.2), Vector3(0, 0.75 - i * 0.2, 0.32 - i * 0.07), Vector3.ZERO, false)
	n.head = _node(b)
	var hc := Vector3(0, 1.1, 0)
	face(n, b, hc, 0.38, 0.1, 0.15, 0.1)
	for sx in [-1.0, 1.0]:
		Toon.add_mesh(b, Toon.torus_mesh(0.1, 0.14), Color("3a2a40"), hc + Vector3(sx * 0.15, 0.05, 0.33), Vector3(90, 0, 0), false)
	# leafy hair
	var lv := _node(b, Vector3(0, 1.48, 0))
	for i in 3:
		Toon.ball(lv, 0.14, Color("5ec84a"), Vector3((i - 1) * 0.14, 0.18 + (0.08 if i == 1 else 0.0), 0), Vector3(0.6, 1.6, 0.6))
	n.extras.append([lv, "rz", 0.0, 0.15, 2.4, 0.0])
	# little watering can
	var a := _arm(n, b, Vector3(0.34, 0.95, 0), 0.4, 0.06, cream.darkened(0.1), cream)
	Toon.cyl(a, 0.12, 0.12, 0.2, Color("5aa0d8"), Vector3(0.05, -0.52, 0.05))
	Toon.cyl(a, 0.025, 0.025, 0.25, Color("5aa0d8"), Vector3(0.2, -0.48, 0.05), Vector3(0, 0, -60))
	n.style = "float"
	n.lift = 0.4
	n.height = 2.2


# The Lonesome Sock: floated away from the laundry 30 years ago, still looking for its pair.
static func _sock(n: Npc) -> void:
	var b := n.body
	var c := Color("ff7ab0")
	var s2 := Color("fff0f6")
	for i in 5:
		Toon.cyl(b, 0.3, 0.3, 0.2, c if i % 2 == 0 else s2, Vector3(0, 0.5 + i * 0.2, 0))
	Toon.cyl(b, 0.33, 0.33, 0.12, s2, Vector3(0, 1.5, 0))
	Toon.ball(b, 0.32, c, Vector3(0.12, 0.36, 0.1), Vector3(1.4, 0.9, 1.0))
	Toon.ball(b, 0.2, Color("ffd23f"), Vector3(0.48, 0.32, 0.12), Vector3(1, 0.9, 1))
	n.head = _node(b)
	for sx in [-1.0, 1.0]:
		var e := _node(b, Vector3(sx * 0.13, 1.18, 0.29))
		Toon.cyl(e, 0.1, 0.1, 0.04, Color("3a2a40"), Vector3.ZERO, Vector3(90, 0, 0))
		Toon.ball(e, 0.025, WHITE, Vector3(0.03, 0.03, 0.03), Vector3.ONE, false)
		n.eyes.append(e)
	var m := _node(b, Vector3(0, 0.98, 0.3))
	Toon.ball(m, 0.06, Color("5a1a2a"), Vector3.ZERO, Vector3(1.5, 0.5, 0.4), false)
	n.mouth = m
	Toon.ball(b, 0.06, BLUSH, Vector3(-0.22, 1.02, 0.26), Vector3(1, 0.6, 0.3), false)
	Toon.ball(b, 0.06, BLUSH, Vector3(0.22, 1.02, 0.26), Vector3(1, 0.6, 0.3), false)
	n.style = "float"
	n.lift = 0.5
	n.extras.append([b, "rz", 0.0, 0.12, 1.1, 0.0])
	n.height = 2.1


# Lunelle: a moon-moth poet. Rhymes are optional; feelings are not.
static func _lunelle(n: Npc) -> void:
	var b := n.body
	var fuzz := Color("f4f0ff")
	var wing := Color("9ad8ff")
	for sx in [-1.0, 1.0]:
		var w := _node(b, Vector3(sx * 0.2, 0.95, -0.2))
		Toon.ball(w, 0.48, wing, Vector3(sx * 0.42, 0.18, 0), Vector3(1.0, 1.25, 0.12))
		Toon.ball(w, 0.3, Color("c8b0ff"), Vector3(sx * 0.32, -0.38, 0), Vector3(1.0, 1.0, 0.12))
		var spot := glow(w, 0.12, Color("ffe07a"), Vector3(sx * 0.5, 0.25, 0.06), 1.4)
		spot.scale = Vector3(1, 1, 0.3)
		n.extras.append([w, "ry", 0.0, sx * 0.45, 4.0, 0.0])
	Toon.ball(b, 0.34, fuzz, Vector3(0, 0.55, 0), Vector3(0.9, 1.2, 0.9))
	n.head = _node(b)
	var hc := Vector3(0, 1.12, 0.02)
	Toon.ball(b, 0.32, fuzz, hc)
	face(n, b, hc, 0.32, 0.11, 0.13, 0.05, true, Color("3a2a6a"))
	# feathery antennae + a tiny beret
	for sx in [-1.0, 1.0]:
		var an := _node(b, hc + Vector3(sx * 0.1, 0.25, 0))
		Toon.ball(an, 0.08, Color("c8b0ff"), Vector3(sx * 0.12, 0.25, 0), Vector3(0.6, 2.2, 0.4))
		n.extras.append([an, "rz", sx * -0.3, 0.1, 3.0, sx])
	Toon.cyl(b, 0.2, 0.24, 0.08, Color("6a3aa8"), hc + Vector3(-0.08, 0.3, 0), Vector3(0, 0, 18))
	var a := _arm(n, b, Vector3(0.24, 0.78, 0.05), 0.3, 0.05, fuzz, fuzz)
	Toon.cyl(a, 0.02, 0.005, 0.4, Color("ffe07a"), Vector3(0.0, -0.45, 0.05), Vector3(0, 0, -30), false)
	n.style = "float"
	n.lift = 0.35
	n.height = 1.95


# Granny Regolith: a moon-rock tortoise who bakes dust cookies (they're crunchy).
static func _regolith(n: Npc) -> void:
	var b := n.body
	var skin := Color("9ad890")
	var rock := Color("a8a49c")
	Toon.ball(b, 0.62, rock, Vector3(-0.1, 0.55, -0.1), Vector3(1.15, 0.85, 0.9))
	for i in 5:
		var a := i * 1.3
		Toon.ball(b, 0.12, rock.darkened(0.2), Vector3(-0.1 + cos(a) * 0.45, 0.72 + sin(a) * 0.15, 0.32 + sin(a * 2.0) * 0.1), Vector3(1, 0.4, 1), false)
	for sx in [-1.0, 1.0]:
		Toon.ball(b, 0.15, skin, Vector3(sx * 0.42 - 0.1, 0.12, 0.2), Vector3(1, 0.8, 1))
	# apron
	Toon.box(b, Vector3(0.5, 0.42, 0.06), Color("ff8ab0"), Vector3(0.12, 0.42, 0.5), Vector3(0, 0, 0))
	n.head = _node(b, Vector3(0.45, 0.82, 0.25))
	Toon.cyl(n.head, 0.12, 0.14, 0.3, skin, Vector3(-0.05, -0.12, 0), Vector3(0, 0, 30))
	var hc := Vector3(0.04, 0.12, 0)
	Toon.ball(n.head, 0.3, skin, hc)
	face(n, n.head, hc, 0.3, 0.085, 0.12, 0.1)
	for sx in [-1.0, 1.0]:
		Toon.add_mesh(n.head, Toon.torus_mesh(0.07, 0.1), Color("d8b040"), hc + Vector3(sx * 0.12, 0.04, 0.27), Vector3(90, 0, 0), false)
	Toon.ball(n.head, 0.13, Color("e8e8f0"), hc + Vector3(-0.08, 0.27, -0.05))
	n.extras.append([n.head, "py", 0.82, 0.04, 2.0, 0.0])
	var a := _arm(n, b, Vector3(0.52, 0.48, 0.3), 0.3, 0.09, skin, Color("ff8ab0"))
	Toon.ball(a, 0.15, Color("ff8ab0"), Vector3(0, -0.32, 0), Vector3(1.2, 1, 0.8))
	n.style = "sway"
	n.height = 1.6


# Ping: a satellite pup who fetches signals and brings them back slobbery.
static func _ping(n: Npc) -> void:
	var b := n.body
	var metal := Color("e4e8f0")
	var blue := Color("4f8aff")
	Toon.box(b, Vector3(0.75, 0.42, 0.42), metal, Vector3(0, 0.5, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Toon.cyl(b, 0.06, 0.06, 0.32, Color("6a6e7a"), Vector3(sx * 0.26, 0.16, sz * 0.13))
	for sx in [-1.0, 1.0]:
		var pnl := Toon.box(b, Vector3(0.28, 0.02, 0.36), blue, Vector3(sx * 0.12, 0.73, 0), Vector3(0, 0, sx * 14), false)
		pnl.material_override = Toon.mat(blue, false, 0.5)
	n.head = _node(b, Vector3(0.42, 0.9, 0.0))
	var hc := Vector3.ZERO
	Toon.ball(n.head, 0.3, metal, hc, Vector3(1.0, 0.92, 0.95))
	face(n, n.head, hc, 0.3, 0.09, 0.12, 0.05)
	Toon.ball(n.head, 0.06, INK, hc + Vector3(0, -0.04, 0.3), Vector3.ONE, false)
	# dish ear on top
	var dish := _node(n.head, Vector3(-0.05, 0.3, -0.05))
	Toon.cyl(dish, 0.26, 0.04, 0.12, Color("c8ccd8"), Vector3(0, 0.1, 0), Vector3(-25, 0, 0))
	glow(dish, 0.05, Color("ff4f6a"), Vector3(0, 0.22, 0.05), 2.0)
	n.extras.append([dish, "ry", 0.0, 0.6, 2.0, 0.0])
	var tail := _node(b, Vector3(-0.38, 0.62, 0))
	Toon.cyl(tail, 0.03, 0.03, 0.4, Color("6a6e7a"), Vector3(0, 0.2, 0))
	glow(tail, 0.07, Color("7dff4f"), Vector3(0, 0.42, 0), 2.0)
	n.extras.append([tail, "rz", 0.4, 0.5, 12.0, 0.0])
	n.style = "hop"
	n.height = 1.5


# Mrs. Drizzle: a slop blob who refuses to be mean. She runs a tiny tea stand.
static func _drizzle(n: Npc) -> void:
	var b := n.body
	var c := Color("ff8ac8")
	Toon.ball(b, 0.6, c, Vector3(0, 0.6, 0), Vector3(1.1, 1.0, 0.95))
	for i in 3:
		Toon.ball(b, 0.12, c, Vector3(-0.4 + i * 0.4, 0.06, 0.35), Vector3(1, 0.6, 1))
	n.head = _node(b)
	face(n, b, Vector3(0, 0.7, 0), 0.58, 0.15, 0.2, 0.05)
	# a big floral hat
	Toon.cyl(b, 0.55, 0.6, 0.06, Color("fff0a0"), Vector3(0, 1.18, 0), Vector3(-8, 0, 0))
	Toon.cyl(b, 0.3, 0.34, 0.28, Color("fff0a0"), Vector3(0, 1.32, -0.03), Vector3(-8, 0, 0))
	for i in 4:
		Toon.ball(b, 0.08, [Color("ff5a5a"), Color("5ab0ff"), Color("ffd23f"), Color("7dff4f")][i], Vector3(-0.3 + i * 0.2, 1.24, 0.3 - absf(i - 1.5) * 0.08), Vector3.ONE, false)
	var a := _arm(n, b, Vector3(0.5, 0.65, 0.2), 0.28, 0.1, c, c)
	Toon.cyl(a, 0.1, 0.08, 0.12, WHITE, Vector3(0.05, -0.38, 0.06))
	Toon.cyl(a, 0.08, 0.08, 0.02, Color("b07040"), Vector3(0.05, -0.32, 0.06), Vector3.ZERO, false)
	n.arm_rest = 0.9
	n.style = "bob"
	n.height = 1.6


# Peekaboo: a very shy little goo-eye who has built a cushion fort.
static func _peekaboo(n: Npc) -> void:
	var b := n.body
	var c := Color("c86aff")
	n.head = _node(b, Vector3(0, 0.0, 0))
	n.head.set_meta("y0", 0.0)
	var h := n.head
	Toon.ball(h, 0.5, c, Vector3(0, 0.85, 0), Vector3(1, 1.05, 0.95))
	var e := _node(h, Vector3(0, 0.92, 0.36))
	Toon.ball(e, 0.3, WHITE, Vector3.ZERO, Vector3(1, 1.1, 0.6))
	Toon.ball(e, 0.18, Color("3a8a3a"), Vector3(0, -0.02, 0.12), Vector3(1, 1.1, 0.5), false)
	Toon.ball(e, 0.1, INK, Vector3(0, -0.02, 0.18), Vector3(1, 1.1, 0.5), false)
	Toon.ball(e, 0.05, WHITE, Vector3(0.07, 0.07, 0.22), Vector3.ONE, false)
	n.eyes.append(e)
	for sx in [-1.0, 1.0]:
		Toon.ball(h, 0.08, BLUSH, Vector3(sx * 0.33, 0.72, 0.36), Vector3(1, 0.6, 0.3), false)
	var m := _node(h, Vector3(0, 0.58, 0.44))
	Toon.ball(m, 0.05, Color("5a1a2a"), Vector3.ZERO, Vector3(1.4, 0.5, 0.4), false)
	n.mouth = m
	for i in 3:
		Toon.ball(h, 0.07, c.darkened(0.1), Vector3(-0.2 + i * 0.2, 1.38, 0), Vector3(0.7, 1.6, 0.7))
	# the cushion fort in front
	Toon.box(b, Vector3(1.3, 0.62, 0.42), Color("ffd23f"), Vector3(0, 0.31, 0.5), Vector3(0, 0, 3))
	Toon.box(b, Vector3(0.7, 0.42, 0.36), Color("5ab0ff"), Vector3(-0.42, 0.78, 0.52), Vector3(0, 0, -10))
	Toon.ball(b, 0.08, Color("ff5a5a"), Vector3(0.3, 0.32, 0.72), Vector3.ONE, false)
	Toon.ball(b, 0.08, Color("ff5a5a"), Vector3(-0.3, 0.32, 0.72), Vector3.ONE, false)
	n.shy = true
	n.style = "bob"
	n.height = 1.65


# Rinse-O: a dishwasher robot who has never, ever seen a clean plate.
static func _rinse(n: Npc) -> void:
	var b := n.body
	var wht := Color("eef2f6")
	Toon.box(b, Vector3(0.95, 1.05, 0.7), wht, Vector3(0, 0.62, 0))
	Toon.box(b, Vector3(1.0, 0.12, 0.74), Color("9fabbd"), Vector3(0, 0.08, 0))
	Toon.add_mesh(b, Toon.torus_mesh(0.24, 0.32), Color("9fabbd"), Vector3(0, 0.55, 0.36), Vector3(90, 0, 0))
	var win := Toon.cyl(b, 0.25, 0.25, 0.04, Color("5ac8ff"), Vector3(0, 0.55, 0.36), Vector3(90, 0, 0), false)
	win.material_override = Toon.mat(Color("7ad8ff"), false, 0.9)
	var suds := _node(b, Vector3(0, 0.55, 0.4))
	for i in 4:
		Toon.ball(suds, 0.07, WHITE, Vector3(cos(i * 1.6) * 0.12, sin(i * 1.6) * 0.12, 0), Vector3.ONE, false)
	n.extras.append([suds, "spin", 0.0, 0.0, 3.0, 0.0])
	n.head = _node(b, Vector3(0, 1.22, 0))
	Toon.box(n.head, Vector3(0.8, 0.32, 0.5), wht.darkened(0.05), Vector3.ZERO)
	Toon.box(n.head, Vector3(0.62, 0.22, 0.04), Color("102030"), Vector3(0, 0, 0.26), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		var e := _node(n.head, Vector3(sx * 0.15, 0.02, 0.29))
		var em := Toon.ball(e, 0.06, Color("7dff9a"), Vector3.ZERO, Vector3(1, 1.2, 0.3), false)
		em.material_override = Toon.mat(Color("7dff9a"), false, 2.0)
		n.eyes.append(e)
	var m := _node(n.head, Vector3(0, -0.07, 0.29))
	var mm := Toon.box(m, Vector3(0.16, 0.03, 0.02), Color("7dff9a"), Vector3.ZERO, Vector3.ZERO, false)
	mm.material_override = Toon.mat(Color("7dff9a"), false, 2.0)
	n.mouth = m
	# floating soap bubbles
	for i in 3:
		var bb := _node(b, Vector3(-0.3 + i * 0.3, 1.55 + i * 0.12, 0.1))
		var bub := Toon.ball(bb, 0.08 + i * 0.02, Color(0.8, 0.95, 1.0, 0.5), Vector3.ZERO, Vector3.ONE, false)
		bub.material_override = _mat_glass(Color(0.85, 0.95, 1.0, 0.45))
		n.extras.append([bb, "py", 1.55 + i * 0.12, 0.12, 1.5 + i * 0.4, i * 1.3])
	var a := _arm(n, b, Vector3(0.5, 0.85, 0), 0.45, 0.06, Color("9fabbd"), Color("ffd23a"))
	Toon.cyl(a, 0.1, 0.1, 0.12, Color("ffd23a"), Vector3(0, -0.52, 0))
	n.style = "bob"
	n.height = 1.75


# Nebbie: a teeny galaxy who fell into the soup and is having a lovely bath, actually.
static func _nebbie(n: Npc) -> void:
	var b := n.body
	var disk := _node(b, Vector3(0, 0.9, 0))
	var d := Toon.ball(disk, 0.62, Color("6a4ad8"), Vector3.ZERO, Vector3(1.0, 1.0, 0.18), false)
	d.material_override = Toon.mat(Color("6a4ad8"), false, 0.6)
	var d2 := Toon.ball(disk, 0.4, Color("c86aff"), Vector3(0, 0, 0.03), Vector3(1.0, 1.0, 0.2), false)
	d2.material_override = Toon.mat(Color("c86aff"), false, 0.9)
	var cols := [Color("fff7c8"), Color("9ad8ff"), Color("ff9ad8")]
	for arm in 2:
		for i in 7:
			var a := float(i) * 0.55 + arm * PI
			var r := 0.18 + i * 0.07
			glow(disk, 0.035 + 0.01 * float(i % 2), cols[(i + arm) % 3], Vector3(cos(a) * r, sin(a) * r, 0.1), 3.0)
	n.extras.append([disk, "spin", 0.0, 0.0, 0.6, 0.0])
	n.head = _node(b)
	var core := Vector3(0, 0.9, 0.05)
	glow(b, 0.26, Color("fff2b0"), core, 1.2)
	face(n, b, core + Vector3(0, 0, 0.02), 0.26, 0.085, 0.1, 0.1, true, Color("3a2a6a"))
	n.style = "float"
	n.lift = 0.15
	n.height = 1.6


# Monsieur Cloche: a retired space waiter. He is a serving dome. He is very elegant.
static func _cloche(n: Npc) -> void:
	var b := n.body
	var silver := Color("d8e0ea")
	Toon.cyl(b, 0.55, 0.58, 0.08, silver.darkened(0.15), Vector3(0, 0.04, 0))
	Toon.ball(b, 0.55, silver, Vector3(0, 0.08, 0), Vector3(1.0, 1.35, 0.95))
	Toon.ball(b, 0.1, silver.darkened(0.1), Vector3(0, 0.85, 0))
	Toon.cyl(b, 0.04, 0.04, 0.1, silver.darkened(0.2), Vector3(0, 0.78, 0))
	n.head = _node(b)
	var hc := Vector3(0, 0.42, 0.02)
	face(n, b, hc, 0.5, 0.11, 0.17, 0.12, true)
	# a magnificent moustache + bow tie
	for sx in [-1.0, 1.0]:
		Toon.ball(b, 0.12, Color("3a2a40"), hc + Vector3(sx * 0.12, -0.12, 0.47), Vector3(1.5, 0.5, 0.5), false)
		Toon.ball(b, 0.06, Color("3a2a40"), hc + Vector3(sx * 0.26, -0.07, 0.43), Vector3(1, 1, 0.5), false)
		Toon.add_mesh(b, Toon.prism_mesh(Vector3(0.2, 0.16, 0.06)), Color("d0203a"), Vector3(sx * 0.1, 0.12, 0.53), Vector3(0, 0, sx * 90), false)
	Toon.ball(b, 0.05, Color("d0203a"), Vector3(0, 0.12, 0.55), Vector3.ONE, false)
	# white-gloved arms; a towel over one of them
	Toon.cyl(b, 0.06, 0.06, 0.4, silver, Vector3(-0.58, 0.3, 0.05), Vector3(0, 0, -30))
	Toon.ball(b, 0.11, WHITE, Vector3(-0.7, 0.13, 0.1))
	Toon.box(b, Vector3(0.18, 0.42, 0.05), WHITE, Vector3(-0.7, 0.0, 0.16))
	var a := _arm(n, b, Vector3(0.52, 0.45, 0.05), 0.35, 0.06, silver, WHITE)
	Toon.cyl(a, 0.22, 0.22, 0.03, silver, Vector3(0.0, -0.42, 0.1), Vector3(90, 0, 0))
	n.arm_rest = 1.4
	n.style = "sway"
	n.height = 1.35


# Nana Nosh: Madame Munch's mum. Retired. Hiding in the secret pantry with the good biscuits.
static func _nana(n: Npc) -> void:
	var b := n.body
	var skin := Color("7a84e8")
	var shawl := Color("8fe3c4")
	Toon.ball(b, 0.5, shawl, Vector3(0, 0.55, 0), Vector3(1.05, 1.1, 0.9))
	Toon.box(b, Vector3(0.6, 0.55, 0.06), Color("fbf6ec"), Vector3(0, 0.45, 0.44), Vector3(8, 0, 0))
	Toon.ball(b, 0.13, Color("ff6fa8"), Vector3(0, 0.55, 0.48), Vector3(1, 1, 0.3), false)
	n.head = _node(b)
	var hc := Vector3(0, 1.22, 0.02)
	Toon.ball(b, 0.36, skin, hc)
	face(n, b, hc, 0.36, 0.09, 0.13, 0.08, true)
	for sx in [-1.0, 1.0]:
		Toon.add_mesh(b, Toon.torus_mesh(0.08, 0.12), Color("ffd23a"), hc + Vector3(sx * 0.13, 0.03, 0.33), Vector3(90, 0, 0), false)
	# silver hair in a big bun under a pink hairnet (just like her daughter's)
	Toon.ball(b, 0.34, Color("e8e8f4"), hc + Vector3(0, 0.12, -0.08), Vector3(1.05, 0.85, 1))
	Toon.ball(b, 0.24, Color("e8e8f4"), hc + Vector3(0, 0.44, -0.12))
	var net := Toon.ball(b, 0.26, Color("ff8ac8"), hc + Vector3(0, 0.44, -0.12), Vector3.ONE, false)
	net.material_override = _mat_glass(Color(1.0, 0.55, 0.8, 0.45))
	# tiny gold star, the family badge
	glow(b, 0.07, Color("fff7c8"), Vector3(-0.22, 0.78, 0.42), 1.5)
	# arms: one with a teacup
	Toon.ball(b, 0.11, skin, Vector3(-0.45, 0.45, 0.3))
	var a := _arm(n, b, Vector3(0.42, 0.75, 0.15), 0.3, 0.08, shawl, skin)
	Toon.cyl(a, 0.08, 0.06, 0.1, WHITE, Vector3(0.04, -0.36, 0.06))
	n.arm_rest = 0.9
	n.style = "sway"
	n.height = 1.75


# Dusty Dewdrop: a Dune Buddy in a very serious stillsuit, with big blue-on-blue eyes and a
# nose-tube mask. Holds Gerald, the one drop of water he's saved for forty years.
static func _dusty(n: Npc) -> void:
	var b := n.body
	var suit := Color("ffbe5c")
	var dark := Color("8a4a2a")
	var hood := Color("ff8a4a")
	# boots + a stocky suited body with ribbed seams and a utility belt
	for sx in [-1.0, 1.0]:
		Toon.box(b, Vector3(0.22, 0.18, 0.32), dark, Vector3(sx * 0.15, 0.09, 0.04))
	Toon.ball(b, 0.42, suit, Vector3(0, 0.58, 0), Vector3(1.0, 1.15, 0.85))
	for i in 3:
		Toon.box(b, Vector3(0.62, 0.035, 0.05), dark, Vector3(0, 0.42 + i * 0.16, 0.34 - absf(i - 1.0) * 0.03), Vector3.ZERO, false)
	Toon.box(b, Vector3(0.78, 0.1, 0.72), Color("7a5a3a"), Vector3(0, 0.3, 0))
	Toon.box(b, Vector3(0.14, 0.12, 0.08), Color("ffd23a"), Vector3(0, 0.3, 0.37), Vector3.ZERO, false)
	# head under a big sandy hood
	n.head = _node(b)
	var hc := Vector3(0, 1.18, 0.04)
	Toon.ball(b, 0.4, hood, hc + Vector3(0, 0.04, -0.06), Vector3(1.08, 1.05, 1.0))
	Toon.ball(b, 0.3, Color("ffd8a8"), hc + Vector3(0, 0.0, 0.12))
	face(n, b, hc + Vector3(0, 0.06, 0.13), 0.3, 0.1, 0.12, 0.06, false, Color("1a5aff"))
	# blue-in-blue eyes: a soft blue glow where the whites would be
	for e in n.eyes:
		for ch in (e as Node).get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).scale.x > 0.9:
				(ch as MeshInstance3D).material_override = Toon.mat(Color("7ab8ff"), false, 0.8)
				break
	# the mask over mouth + nose, with a tube to each side
	Toon.box(b, Vector3(0.34, 0.16, 0.1), dark, hc + Vector3(0, -0.07, 0.38), Vector3.ZERO, true)
	for sx in [-1.0, 1.0]:
		var tb := Toon.cyl(b, 0.025, 0.025, 0.36, Color("8a7a6a"), hc + Vector3(sx * 0.2, -0.24, 0.3), Vector3(0, 0, sx * 55), false)
		tb.name = "Tube"
	# arms: one rests, one holds up Gerald's jar
	Toon.ball(b, 0.11, suit, Vector3(-0.42, 0.5, 0.2))
	var a := _arm(n, b, Vector3(0.4, 0.78, 0.1), 0.32, 0.08, suit, dark)
	var jar := Toon.cyl(a, 0.08, 0.08, 0.16, Color(0.8, 0.95, 1.0, 0.3), Vector3(0.02, -0.46, 0.08), Vector3.ZERO, false)
	jar.material_override = _mat_glass(Color(0.8, 0.95, 1.0, 0.3))
	glow(a, 0.035, Color("5ac8ff"), Vector3(0.02, -0.48, 0.08), 2.5)   # Gerald
	n.arm_rest = 1.1
	n.style = "bob"
	n.height = 1.65


# ================================================================ furniture

static func _lamp(p: Node3D, x: float, z: float, c: Color = Color("ffcf7a"), h: float = 1.5) -> void:
	Toon.cyl(p, 0.2, 0.25, 0.06, Color("3a2a40"), Vector3(x, 0.03, z))
	Toon.cyl(p, 0.03, 0.03, h, Color("3a2a40"), Vector3(x, h * 0.5, z))
	var sh := Toon.cyl(p, 0.18, 0.3, 0.32, c, Vector3(x, h, z), Vector3.ZERO, true)
	sh.material_override = Toon.mat(c, true, 1.6)


static func _rug(p: Node3D, x: float, w: float, c: Color) -> void:
	var r1 := Toon.cyl(p, w * 0.5, w * 0.5, 0.03, c, Vector3(x, 0.02, -0.5), Vector3.ZERO, false, 24)
	r1.scale = Vector3(1, 1, 0.45)
	var r2 := Toon.add_mesh(p, Toon.torus_mesh(w * 0.42, w * 0.47), c.lightened(0.35), Vector3(x, 0.035, -0.5), Vector3.ZERO, false)
	r2.scale = Vector3(1, 0.2, 0.45)


static func _shelf(p: Node3D, x: float, w: float, h: float, wood: Color) -> void:
	Toon.box(p, Vector3(w, h, 0.4), wood, Vector3(x, h * 0.5, -1.7))
	var cols := [Color("ff5a5a"), Color("5ab0ff"), Color("ffd23f"), Color("7dff4f"), Color("c86aff"), Color("ff9a3a")]
	var rows := int(h / 0.55)
	for r in rows:
		Toon.box(p, Vector3(w - 0.1, 0.05, 0.42), wood.darkened(0.25), Vector3(x, 0.1 + r * 0.55, -1.68), Vector3.ZERO, false)
		var bx := x - w * 0.5 + 0.12
		var i := r * 2
		while bx < x + w * 0.5 - 0.15:
			var bw := 0.09 + float((i * 7) % 5) * 0.012
			var bh := 0.3 + float((i * 3) % 4) * 0.04
			Toon.box(p, Vector3(bw, bh, 0.28), cols[i % cols.size()], Vector3(bx + bw * 0.5, 0.13 + r * 0.55 + bh * 0.5, -1.6), Vector3(0, 0, -8.0 if i % 7 == 3 else 0.0), false)
			bx += bw + 0.02
			i += 1


static func _frame(p: Node3D, x: float, y: float, c: Color, inner: Color) -> void:
	Toon.box(p, Vector3(0.8, 0.62, 0.06), c, Vector3(x, y, -1.95))
	Toon.box(p, Vector3(0.62, 0.44, 0.02), inner, Vector3(x, y, -1.9), Vector3.ZERO, false)


static func _armchair(p: Node3D, x: float, c: Color) -> void:
	Toon.box(p, Vector3(1.5, 0.45, 0.9), c, Vector3(x, 0.23, -0.55))
	Toon.box(p, Vector3(1.5, 1.0, 0.3), c, Vector3(x, 0.7, -1.05))
	for sx in [-1.0, 1.0]:
		Toon.box(p, Vector3(0.25, 0.65, 0.9), c.darkened(0.1), Vector3(x + sx * 0.75, 0.42, -0.55))


static func _plant(p: Node3D, x: float, z: float, s: float = 1.0) -> void:
	Toon.cyl(p, 0.22 * s, 0.17 * s, 0.35 * s, Color("d0703a"), Vector3(x, 0.17 * s, z))
	for i in 4:
		var a := i * 1.6
		Toon.ball(p, 0.16 * s, Color("4fbf5a"), Vector3(x + cos(a) * 0.14 * s, (0.5 + i * 0.1) * s, z + sin(a) * 0.08), Vector3(0.7, 1.4, 0.7))


static func _sign(p: Node3D, text: String, x: float, y: float, c: Color = Color("ffe9b0")) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 46
	l.pixel_size = 0.009
	l.outline_size = 12
	l.modulate = c
	l.outline_modulate = INK
	l.position = Vector3(x, y, -1.9)
	p.add_child(l)


static func props(id: String, p: Node3D) -> void:
	if id in ["rinse", "nebbie", "cloche", "nana", "dusty"]:
		props2(id, p)
		return
	match id:
		"purl":
			_shelf(p, -2.1, 1.6, 2.4, Color("8a5a3a"))
			_shelf(p, 2.4, 1.4, 1.9, Color("8a5a3a"))
			_armchair(p, 0.0, Color("c85a6a"))
			_lamp(p, 1.2, -1.0)
			Toon.ball(p, 0.2, Color("ff6a8a"), Vector3(-0.9, 0.2, -0.2))
			_rug(p, 0.0, 3.0, Color("6a8ad8"))
			_sign(p, "QUIET PLEASE\n(knitting)", 0.3, 2.6)
		"pinch":
			# the one-shell museum: velvet ropes, a plinth, a glass dome, a proud sign
			Toon.cyl(p, 0.45, 0.5, 1.0, Color("e8e0d0"), Vector3(-1.7, 0.5, -0.6))
			var dome := Toon.ball(p, 0.45, Color(0.8, 0.95, 1, 0.25), Vector3(-1.7, 1.2, -0.6), Vector3.ONE, false)
			dome.material_override = _mat_glass(Color(0.8, 0.95, 1.0, 0.22))
			Toon.ball(p, 0.18, Color("ffb0c8"), Vector3(-1.7, 1.12, -0.6), Vector3(1, 0.8, 1))
			glow(p, 0.06, Color("fff4c0"), Vector3(-1.6, 1.24, -0.5), 2.0)
			for x in [-2.5, -0.9]:
				Toon.cyl(p, 0.05, 0.05, 0.8, Color("ffcf5a"), Vector3(x, 0.4, 0.1))
				Toon.ball(p, 0.08, Color("ffcf5a"), Vector3(x, 0.82, 0.1))
			Toon.cyl(p, 0.04, 0.04, 1.6, Color("c8243a"), Vector3(-1.7, 0.7, 0.1), Vector3(0, 0, 90))
			_sign(p, "THE GRAND MUSEUM\nOF ONE (1) SHELL", -1.2, 2.5)
			_lamp(p, 2.4, -1.2)
			_rug(p, 0.6, 2.4, Color("c8243a"))
		"upperton":
			# a lift door that goes nowhere + a floor dial
			Toon.box(p, Vector3(2.0, 2.8, 0.2), Color("c8a050"), Vector3(-1.6, 1.4, -1.8))
			Toon.box(p, Vector3(0.85, 2.4, 0.05), Color("8a7a5a"), Vector3(-2.04, 1.25, -1.66))
			Toon.box(p, Vector3(0.85, 2.4, 0.05), Color("8a7a5a"), Vector3(-1.16, 1.25, -1.66))
			Toon.cyl(p, 0.45, 0.45, 0.06, Color("3a2a40"), Vector3(-1.6, 2.95, -1.65), Vector3(90, 0, 0))
			var nd := Toon.box(p, Vector3(0.05, 0.38, 0.02), Color("ff5a3a"), Vector3(-1.75, 3.0, -1.6), Vector3(0, 0, 40), false)
			nd.material_override = Toon.mat(Color("ff5a3a"), false, 1.5)
			glow(p, 0.08, Color("ffcf5a"), Vector3(-0.4, 1.3, -1.6), 2.0)
			_sign(p, "GOING UP?", 1.6, 2.5)
			Toon.box(p, Vector3(0.5, 0.6, 0.4), Color("6a4a2a"), Vector3(1.8, 0.3, -1.2))
			_plant(p, 2.6, -1.2, 1.0)
			_rug(p, 0.3, 2.4, Color("a8243a"))
		"glimmer":
			for i in 6:
				var x := -2.6 + i * 1.0
				Toon.cyl(p, 0.16, 0.16, 0.36, Color(0.8, 0.95, 1, 0.3), Vector3(x, 0.18 + (i % 2) * 1.6, -1.6))
				glow(p, 0.1, [Color("ffe07a"), Color("7dffd0"), Color("ff9ad8")][i % 3], Vector3(x, 0.2 + (i % 2) * 1.6, -1.6), 2.4)
			Toon.box(p, Vector3(5.4, 0.08, 0.3), Color("6a5a8a"), Vector3(0, 1.55, -1.6))
			_sign(p, "NIGHT-LIGHTS: 6\n(need more)", 1.4, 2.7, Color("bfe8ff"))
			_rug(p, 0.0, 2.6, Color("2a6a8a"))
		"octavia":
			Toon.box(p, Vector3(2.2, 1.9, 0.4), Color("2a4aa8"), Vector3(-1.7, 0.95, -1.7))
			for r in 3:
				for c in 4:
					Toon.box(p, Vector3(0.4, 0.42, 0.05), Color("1a2a68"), Vector3(-2.5 + c * 0.53, 0.42 + r * 0.55, -1.48), Vector3.ZERO, false)
					if (r + c) % 2 == 0:
						Toon.box(p, Vector3(0.3, 0.2, 0.03), Color("fff4dc"), Vector3(-2.5 + c * 0.53, 0.38 + r * 0.55, -1.44), Vector3.ZERO, false)
			_sign(p, "SEA MAIL\nno stamps needed", 1.6, 2.6)
			Toon.cyl(p, 0.3, 0.3, 1.1, Color("ff5a5a"), Vector3(2.2, 0.55, -1.0))
			Toon.ball(p, 0.3, Color("ff5a5a"), Vector3(2.2, 1.1, -1.0), Vector3(1, 0.6, 1))
			_rug(p, 0.3, 2.4, Color("d8b040"))
		"chuckles":
			# a tiny drum kit for the punchline
			Toon.cyl(p, 0.4, 0.4, 0.5, Color("ff4f6a"), Vector3(-1.8, 0.25, -0.8), Vector3(0, 0, 0))
			Toon.cyl(p, 0.42, 0.42, 0.04, WHITE, Vector3(-1.8, 0.52, -0.8), Vector3.ZERO, false)
			Toon.cyl(p, 0.25, 0.25, 0.25, Color("ff4f6a"), Vector3(-1.1, 0.75, -0.9))
			Toon.cyl(p, 0.02, 0.02, 1.2, Color("8a8a8a"), Vector3(-2.5, 0.6, -0.9))
			Toon.cyl(p, 0.4, 0.4, 0.03, Color("ffcf3a"), Vector3(-2.5, 1.2, -0.9), Vector3(0, 0, 10))
			_sign(p, "OPEN MIC\n(1 joke)", 1.4, 2.6, Color("ffcf3a"))
			for i in 5:
				glow(p, 0.1, Color("ffe07a"), Vector3(-1.5 + i * 0.75, 2.8, -1.9), 2.0)
			_rug(p, 0.0, 2.6, Color("5a3a8a"))
		"pip":
			# a cardboard rocket (for practice)
			Toon.cyl(p, 0.45, 0.5, 1.8, Color("d8a868"), Vector3(-2.0, 0.9, -1.2))
			Toon.cyl(p, 0.0, 0.45, 0.8, Color("ff5a5a"), Vector3(-2.0, 2.2, -1.2))
			Toon.cyl(p, 0.2, 0.2, 0.04, Color("7ad8ff"), Vector3(-2.0, 1.3, -0.72), Vector3(90, 0, 0), false)
			_sign(p, "T-MINUS\n10,000,000", 1.3, 2.6, Color("ff9a3a"))
			Toon.box(p, Vector3(0.5, 0.5, 0.5), Color("d8a868"), Vector3(1.9, 0.25, -1.2))
			Toon.ball(p, 0.16, Color("ffd23f"), Vector3(1.9, 0.62, -1.2))
			_rug(p, 0.3, 2.2, Color("4f8aff"))
		"wobbles":
			# crayon drawings of rockets taped to the wall
			for i in 4:
				_frame(p, -2.4 + i * 1.6, 1.9 + (i % 2) * 0.35, Color("fff4dc"), [Color("ff9a9a"), Color("9ad8ff"), Color("ffe07a"), Color("b0ff9a")][i])
			_sign(p, "TO SPACE!!!", 0.0, 2.9, Color("ff7a5a"))
			Toon.box(p, Vector3(0.6, 0.6, 0.6), Color("d8a868"), Vector3(2.2, 0.3, -1.0))
			Toon.box(p, Vector3(0.5, 0.5, 0.5), Color("d8a868"), Vector3(2.3, 0.85, -1.0), Vector3(0, 0, 8))
			_rug(p, 0.0, 2.4, Color("ff9a3a"))
		"parsnip":
			for i in 4:
				var x := -2.6 + i * 0.6
				_plant(p, x, -1.5, 1.0 + (i % 2) * 0.3)
			for i in 3:
				glow(p, 0.12, Color("ff70ff"), Vector3(-2.4 + i * 0.75, 2.6, -1.5), 2.2)
			_sign(p, "SHHH. TOMATOES\nARE SLEEPING", 1.6, 2.6, Color("b0ff9a"))
			Toon.ball(p, 0.3, Color("ff4f4f"), Vector3(2.0, 0.35, -1.0))
			Toon.ball(p, 0.08, Color("4fbf5a"), Vector3(2.0, 0.66, -1.0), Vector3(1.4, 0.6, 1.4))
			_rug(p, 0.2, 2.2, Color("4fbf5a"))
		"sock":
			# a washing line with one empty peg
			Toon.cyl(p, 0.02, 0.02, 5.6, WHITE, Vector3(0, 2.7, -1.6), Vector3(0, 0, 90))
			for i in 4:
				Toon.box(p, Vector3(0.08, 0.2, 0.06), Color("d8a868"), Vector3(-2.2 + i * 1.4, 2.6, -1.55))
			for i in 3:
				Toon.box(p, Vector3(0.6, 0.7, 0.04), [Color("9ad8ff"), Color("ffe07a"), Color("b0ff9a")][i], Vector3(-2.2 + i * 1.4 + (1.4 if i > 0 else 0.0), 2.2, -1.6), Vector3.ZERO, false)
			_sign(p, "LOST: 1 SOCK\nANSWERS TO 'SOCK'", 1.2, 1.4, Color("ffb0d8"))
			Toon.cyl(p, 0.5, 0.45, 0.7, Color("8ab0c8"), Vector3(2.4, 0.35, -1.2))
			_rug(p, 0.0, 2.4, Color("ff7ab0"))
		"lunelle":
			_lamp(p, -1.8, -1.0, Color("fff0a0"), 1.9)
			for i in 6:
				Toon.box(p, Vector3(0.4, 0.02, 0.3), Color("fff4dc"), Vector3(1.6 + float(i % 3) * 0.15, 0.02 + i * 0.04, -0.6), Vector3(0, i * 15, 0), false)
			_sign(p, "the lamp is nice\nthe lamp is warm\nI love the lamp", 1.2, 2.5, Color("c8b0ff"))
			_rug(p, 0.0, 2.4, Color("6a3aa8"))
		"regolith":
			Toon.box(p, Vector3(1.1, 1.0, 0.8), Color("e8e0d0"), Vector3(-2.0, 0.5, -1.2))
			var ov := Toon.box(p, Vector3(0.7, 0.45, 0.04), Color("ff9a3a"), Vector3(-2.0, 0.45, -0.78), Vector3.ZERO, false)
			ov.material_override = Toon.mat(Color("ff9a3a"), false, 1.8)
			Toon.box(p, Vector3(1.2, 0.05, 0.6), Color("8a8a8a"), Vector3(1.8, 0.9, -1.0))
			Toon.box(p, Vector3(1.1, 0.9, 0.55), Color("8a5a3a"), Vector3(1.8, 0.45, -1.0))
			for i in 4:
				Toon.cyl(p, 0.13, 0.13, 0.05, Color("c8a878"), Vector3(1.45 + i * 0.24, 0.95, -1.0))
			_sign(p, "GRAN'S DUST COOKIES\n(crunchy)", 0.0, 2.6)
			_rug(p, 0.0, 2.4, Color("ff8ab0"))
		"ping":
			Toon.box(p, Vector3(1.4, 1.1, 1.0), Color("4f8aff"), Vector3(-2.0, 0.55, -1.1))
			Toon.add_mesh(p, Toon.prism_mesh(Vector3(1.6, 0.6, 1.1)), Color("ff5a5a"), Vector3(-2.0, 1.4, -1.1))
			Toon.box(p, Vector3(0.6, 0.7, 0.05), Color("1a2a48"), Vector3(-2.0, 0.4, -0.58), Vector3.ZERO, false)
			_sign(p, "PING", -2.0, 1.1, WHITE)
			Toon.add_mesh(p, Toon.torus_mesh(0.12, 0.2), Color("ff9a3a"), Vector3(1.6, 0.06, -0.6), Vector3.ZERO)
			glow(p, 0.15, Color("7dff4f"), Vector3(2.3, 0.15, -0.8), 1.6)
			_sign(p, "GOOD BOY ZONE", 1.4, 2.6, Color("7dff4f"))
			_rug(p, 0.0, 2.2, Color("ffd23f"))
		"drizzle":
			Toon.cyl(p, 0.6, 0.6, 0.06, Color("fff0f6"), Vector3(-1.8, 0.85, -0.8))
			Toon.cyl(p, 0.08, 0.12, 0.85, Color("8a5a3a"), Vector3(-1.8, 0.42, -0.8))
			Toon.ball(p, 0.26, Color("5ab0ff"), Vector3(-1.9, 1.1, -0.8), Vector3(1.1, 0.9, 1))
			Toon.cyl(p, 0.03, 0.05, 0.28, Color("5ab0ff"), Vector3(-1.6, 1.15, -0.8), Vector3(0, 0, -55))
			for i in 2:
				Toon.cyl(p, 0.09, 0.07, 0.1, WHITE, Vector3(-1.5 - i * 0.6, 0.94, -0.55))
			_sign(p, "TEA: FREE\nMEANNESS: NOT ALLOWED", 1.2, 2.6, Color("ffd0ec"))
			_lamp(p, 2.4, -1.2)
			_rug(p, 0.0, 2.6, Color("ff8ac8"))
		"peekaboo":
			for i in 5:
				Toon.box(p, Vector3(0.6, 0.35, 0.5), [Color("ff5a5a"), Color("5ab0ff"), Color("7dff4f"), Color("ffd23f"), Color("ff9ad8")][i], Vector3(-2.6 + (i % 3) * 0.55, 0.18 + (i / 3) * 0.36, -1.2), Vector3(0, 0, (i - 2) * 6), false)
			_sign(p, "NO PEEKING\n(ok maybe a little)", 1.4, 2.6, Color("e0b0ff"))
			for i in 6:
				glow(p, 0.08, [Color("ffe07a"), Color("ff9ad8"), Color("7dffd0")][i % 3], Vector3(-2.5 + i * 1.0, 2.9 - (i % 2) * 0.12, -1.8), 2.0)
			_rug(p, 0.0, 2.4, Color("c86aff"))


static func props2(id: String, p: Node3D) -> void:
	match id:
		"rinse":
			for i in 5:
				for j in 3:
					Toon.cyl(p, 0.32, 0.32, 0.05, Color("f2e8d0"), Vector3(-2.6 + j * 0.15, 0.05 + i * 0.07 + j * 0.4, -1.3), Vector3(0, 0, 0))
					Toon.cyl(p, 0.2, 0.2, 0.052, Color("e8a050"), Vector3(-2.6 + j * 0.15, 0.06 + i * 0.07 + j * 0.4, -1.3), Vector3.ZERO, false)
			Toon.box(p, Vector3(1.4, 0.9, 0.7), Color("9fabbd"), Vector3(2.1, 0.45, -1.2))
			var sw := Toon.box(p, Vector3(1.2, 0.06, 0.6), Color("5ac8ff"), Vector3(2.1, 0.92, -1.2), Vector3.ZERO, false)
			sw.material_override = Toon.mat(Color("7ad8ff"), false, 0.7)
			_sign(p, "PLATES WASHED: 9,999,999\nPLATES SEEN CLEAN: 0", -1.0, 2.9, Color("bfe8ff"))
			_rug(p, 0.0, 2.4, Color("5ac8ff"))
		"nebbie":
			# the soup bowl it fell in (it's a hot tub now)
			Toon.cyl(p, 1.0, 0.7, 0.6, Color("fbf6ec"), Vector3(0.1, 0.3, -0.25))
			var soup := Toon.cyl(p, 0.92, 0.92, 0.06, Color("ffae3a"), Vector3(0.1, 0.56, -0.25), Vector3.ZERO, false)
			soup.material_override = Toon.mat(Color("ffae3a"), false, 0.5)
			Toon.cyl(p, 0.05, 0.05, 1.6, Color("9fabbd"), Vector3(1.2, 1.0, -0.5), Vector3(0, 0, 25))
			Toon.ball(p, 0.22, Color("9fabbd"), Vector3(1.55, 0.3, -0.5), Vector3(1, 0.5, 1))
			_sign(p, "SOUP OF THE DAY:\nme", -1.9, 2.8, Color("ffe07a"))
			for i in 4:
				glow(p, 0.06, Color("fff7c8"), Vector3(-2.6 + i * 1.7, 2.9 - (i % 2) * 0.4, -1.9), 2.6)
			_rug(p, 0.0, 2.8, Color("6a4ad8"))
		"cloche":
			Toon.cyl(p, 0.7, 0.7, 0.06, WHITE, Vector3(-1.9, 0.85, -0.9))
			Toon.cyl(p, 0.72, 0.72, 0.4, Color("fff4f4"), Vector3(-1.9, 0.68, -0.9))
			Toon.cyl(p, 0.08, 0.12, 0.8, Color("6a4a2a"), Vector3(-1.9, 0.4, -0.9))
			Toon.cyl(p, 0.05, 0.05, 0.3, Color("fff4dc"), Vector3(-1.7, 1.03, -0.9))
			glow(p, 0.06, Color("ffcf7a"), Vector3(-1.7, 1.24, -0.9), 3.0)
			_frame(p, 1.9, 2.0, Color("ffcf5a"), Color("2a1a4a"))
			_sign(p, "EMPLOYEE OF THE EON", 1.9, 2.55, Color("ffcf5a"))
			_rug(p, 0.0, 2.6, Color("d0203a"))
		"dusty":
			# the hideout: sand rugs, a thumper leaning in the corner, a shelf of empty water jars
			# (all saved for Gerald's friends, one day) and a cheeky sign
			_rug(p, 0.0, 2.8, Color("c86a3a"))
			Toon.cyl(p, 0.09, 0.09, 1.5, Color("7a7a86"), Vector3(-2.5, 0.75, -1.2), Vector3(0, 0, 10))
			Toon.cyl(p, 0.16, 0.16, 0.3, Color("ffd23a"), Vector3(-2.38, 1.4, -1.2), Vector3(0, 0, 10))
			_shelf(p, 2.3, 1.4, 1.8, Color("8a6a4a"))
			for i in 4:
				var jr := Toon.cyl(p, 0.1, 0.1, 0.22, Color(0.8, 0.95, 1, 0.25), Vector3(1.85 + i * 0.3, 1.3, -1.6), Vector3.ZERO, false)
				jr.material_override = _mat_glass(Color(0.8, 0.95, 1.0, 0.25))
			_lamp(p, 1.2, -1.2, Color("ffb05a"), 1.2)
			_sign(p, "WALK WITHOUT RHYTHM\n(indoors optional)", -0.8, 2.75, Color("ffe0a0"))
		"nana":
			# the rocking chair, the good biscuits and a photo of little Munchie
			Toon.box(p, Vector3(1.2, 0.12, 0.8), Color("8a5a3a"), Vector3(0.0, 0.5, -0.6))
			Toon.box(p, Vector3(1.2, 1.2, 0.12), Color("8a5a3a"), Vector3(0.0, 1.1, -1.0))
			var rk := Toon.add_mesh(p, Toon.torus_mesh(0.9, 1.0), Color("6a4a2a"), Vector3(0.0, 0.9, -0.6), Vector3(0, 90, 0), false)
			rk.scale = Vector3(1, 1, 1)
			_frame(p, -2.2, 2.0, Color("ffcf5a"), Color("8fe3c4"))
			_sign(p, "little Munchie,\nage 6", -2.2, 1.45, Color("ffe9b0"))
			Toon.box(p, Vector3(0.8, 1.6, 0.5), Color("c88a5a"), Vector3(2.4, 0.8, -1.5))
			for i in 3:
				Toon.cyl(p, 0.2, 0.2, 0.3, [Color("ff8ac8"), Color("ffd23a"), Color("8fe3c4")][i], Vector3(2.4, 0.4 + i * 0.5, -1.2))
			_sign(p, "SECRET PANTRY\n(the good biscuits)", 1.4, 2.9, Color("ff8ac8"))
			_rug(p, 0.0, 2.8, Color("9a5ae8"))


## Paint everything under `n` one flat ink colour (the gallery's "not found yet" look).
static func silhouette(n: Node, c: Color = Color(0.16, 0.12, 0.22)) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	_paint(n, m)


static func _paint(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
	for ch in n.get_children():
		_paint(ch, m)
