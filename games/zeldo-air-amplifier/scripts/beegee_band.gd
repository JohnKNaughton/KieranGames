extends RefCounted
## The three brothers of BeeGee Island: friendly chibi caricatures in the
## cast's style (char_models.gd public kit: baked body + flat face + blinking
## eyes). Big feathered hair, beards, open-collar white disco suits, gold
## medallions, flares and platform shoes. Built here, animated by
## beegee_island.gd (sway, head bob, the disco point).
##
## brother(i) -> Node3D with children "Body" (sways), "Body/Head" (bobs),
## "Body/ArmR" (raised for the point) and a "Life" node (blink / emotes).

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const SUIT := Color("fbf8f2")
const SUIT_SHADE := Color("e6e0d6")
const GOLD := Color("ffcf3a")
const SKIN := Color("f2c6a0")

## [name, hair, beard?, mustache?, shirt under the jacket, prop, height]
const BROTHERS := [
	["Barry", Color("c8903e"), true, true, Color("fbf8f2"), "mic", 1.08],
	["Robin", Color("a8763e"), false, false, Color("e8e0ff"), "mic_ear", 1.0],
	["Maurice", Color("6e4a2a"), false, true, Color("2b2238"), "bass", 1.02],
]


static func brother(i: int) -> Node3D:
	var d: Array = BROTHERS[i]
	var hair: Color = d[1]
	var root := Node3D.new()
	root.name = str(d[0])
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	# --- legs: white flares + platform shoes
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.1, 0.17, 0.62, SUIT, Vector3(sx * 0.13, 0.42, 0))
		CM.box(b, Vector3(0.22, 0.14, 0.32), Color("8a5a2b"), Vector3(sx * 0.13, 0.07, 0.04))
		CM.box(b, Vector3(0.23, 0.05, 0.33), GOLD, Vector3(sx * 0.13, 0.15, 0.04))
	# --- torso: jacket, open collar, medallion
	CM.ball(b, 0.3, SUIT, Vector3(0, 1.0, 0), Vector3(1.0, 1.15, 0.78))
	CM.box(b, Vector3(0.5, 0.06, 0.4), SUIT_SHADE, Vector3(0, 0.78, 0))   # belt line
	CM.ball(b, 0.13, d[4] if d[4] != SUIT else SKIN, Vector3(0, 1.1, 0.19), Vector3(0.9, 1.5, 0.45))
	CM.ball(b, 0.09, SKIN, Vector3(0, 1.2, 0.2), Vector3(0.9, 1.2, 0.4))   # open neck
	for sx in [-1.0, 1.0]:
		# big pointy lapels and the wide shirt collar on top
		CM.box(b, Vector3(0.12, 0.34, 0.04), SUIT_SHADE, Vector3(sx * 0.13, 1.08, 0.23), Vector3(0, 0, sx * 16.0))
		CM.box(b, Vector3(0.16, 0.06, 0.12), d[4], Vector3(sx * 0.13, 1.3, 0.18), Vector3(18.0, 0, sx * -28.0))
		# shoulders
		CM.ball(b, 0.13, SUIT, Vector3(sx * 0.3, 1.2, 0))
	CM.cyl(b, 0.012, 0.012, 0.26, GOLD, Vector3(-0.06, 1.17, 0.22), Vector3(0, 0, 24))
	CM.cyl(b, 0.012, 0.012, 0.26, GOLD, Vector3(0.06, 1.17, 0.22), Vector3(0, 0, -24))
	CM.torus(b, 0.035, 0.07, GOLD, Vector3(0, 1.04, 0.25), Vector3(90, 0, 0))
	CM.ball(b, 0.04, Color("ff6fb0"), Vector3(0, 1.04, 0.255), Vector3(1, 1, 0.4))
	# left arm (static): down, hand near the hip or on the bass
	var bass: bool = d[5] == "bass"
	CM.cyl(b, 0.075, 0.09, 0.5, SUIT, Vector3(-0.38, 0.96, 0.04 if not bass else 0.14), Vector3(40.0 if bass else 0.0, 0, -14.0))
	CM.ball(b, 0.075, SKIN, Vector3(-0.44, 0.72, 0.04) if not bass else Vector3(-0.42, 0.78, 0.3))
	if bass:
		# a cream bass guitar slung across the hips
		CM.ball(b, 0.2, Color("e0453a"), Vector3(0.05, 0.78, 0.3), Vector3(1.2, 0.9, 0.25))
		CM.box(b, Vector3(0.7, 0.06, 0.04), Color("6b4423"), Vector3(-0.38, 0.95, 0.31), Vector3(0, 0, 28))
		CM.box(b, Vector3(0.1, 0.12, 0.04), Color("2b2238"), Vector3(-0.68, 1.12, 0.31), Vector3(0, 0, 28))
	# --- head
	var hc := Vector3(0, 1.66, 0.02)
	var hr := 0.4
	var hs := Vector3(1.0, 0.96, 0.95)
	CM.ball(b, hr, SKIN, hc, hs)
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.07, SKIN, hc + Vector3(sx * 0.39, -0.04, 0), Vector3(0.6, 1, 0.8))   # ears
	# feathered hair: a big soft mane around the top, sides and back
	var mane := 1.25 if i == 0 else (1.12 if i == 1 else 1.04)
	CM.ball(b, hr * 1.06 * mane, hair, hc + Vector3(0, 0.12 + (mane - 1.0) * 0.4, -0.07), Vector3(1.15, 1.0, 1.0))
	CM.ball(b, hr * 0.55 * mane, hair, hc + Vector3(0, 0.3, 0.2), Vector3(1.6, 0.5, 0.9))   # fringe sweep
	for sx in [-1.0, 1.0]:
		CM.ball(b, hr * 0.5 * mane, hair, hc + Vector3(sx * 0.38 * mane, -0.06, -0.04), Vector3(0.75, 1.3, 1.0))
		CM.ball(b, hr * 0.42 * mane, hair, hc + Vector3(sx * 0.3 * mane, -0.32, -0.12), Vector3(0.8, 1.1, 0.9))
		CM.ball(b, hr * 0.5 * mane, hair, hc + Vector3(sx * 0.24, 0.26, -0.2), Vector3(1, 0.8, 1))
	CM.ball(b, hr * 0.7 * mane, hair, hc + Vector3(0, -0.2, -0.26), Vector3(1.3, 1.1, 0.8))   # back flow
	if d[2]:
		# Barry's neat full beard along the jaw (keeps the smile clear)
		CM.ball(b, 0.2, hair.darkened(0.08), hc + Vector3(0, -0.33, 0.16), Vector3(1.35, 0.75, 0.9))
		for sx in [-1.0, 1.0]:
			CM.ball(b, 0.12, hair.darkened(0.08), hc + Vector3(sx * 0.27, -0.2, 0.14), Vector3(0.8, 1.3, 0.9))
	var tone: Color = hair.darkened(0.25)
	CM.face(fb, eb, Vector3.ZERO, hc, hr, hs, {"eu": 0.33, "ev": -0.02, "ew": 0.15, "eh": 0.2, "iris": Color("3a6a4a") if i == 1 else Color("4a3020"), "mood": "grin", "brow": tone, "blush": Color("f29a8a"), "mouth_v": -0.4})
	if d[3]:
		for sx in [-1.0, 1.0]:
			var ms := CM.surf(hc, hr, hs, sx * 0.07, -0.3)
			CM.dot(fb, ms[0], ms[1], 0.075, 0.03, tone, 0.004, 0, 0, sx * -12.0)
	CM.commit(body, b, "body", "Mesh")
	CM.commit(body, fb, "flat", "Face", CM.FACE_VIS)
	var en := CM.eyes_node(body, eb, Vector3.ZERO)
	# open "singing" mouth (driven by beegee_island.gd, not the dialog Life)
	var msf := CM.surf(hc, hr, hs, 0.0, -0.4)
	var mo := CM.mouth_node(body, msf[0], msf[1], 0.075, 0.065)
	mo.name = "SingMouth"
	root.set_meta("mouth", mo)
	# --- right arm on a pivot at the shoulder (the disco point / the mic)
	var arm := Node3D.new()
	arm.name = "ArmR"
	arm.position = Vector3(0.34, 1.2, 0.0)
	body.add_child(arm)
	var ab := GM.begin()
	CM.cyl(ab, 0.075, 0.09, 0.5, SUIT, Vector3(0.02, -0.24, 0.0))
	CM.ball(ab, 0.075, SKIN, Vector3(0.03, -0.5, 0.0))
	if d[5] == "mic" or d[5] == "mic_ear":
		CM.cyl(ab, 0.025, 0.02, 0.2, Color("2b2238"), Vector3(0.03, -0.55, 0.08), Vector3(70, 0, 0))
		CM.ball(ab, 0.05, Color("b9b9c9"), Vector3(0.03, -0.52, 0.18))
	CM.commit(arm, ab, "body")
	if d[5] == "mic_ear":
		# Robin's hand cupped to his ear (a left-hand ball by the head)
		var hb := GM.begin()
		CM.ball(hb, 0.08, SKIN, hc + Vector3(-0.47, -0.02, 0.05))
		CM.cyl(hb, 0.07, 0.08, 0.42, SUIT, hc + Vector3(-0.45, -0.3, 0.02), Vector3(0, 0, 8))
		CM.commit(body, hb, "body")
	CM.life(root, [en], null, [])
	CM.talker(root, [str(d[0])], body)
	root.scale = Vector3.ONE * float(d[6]) * 1.25
	return root
