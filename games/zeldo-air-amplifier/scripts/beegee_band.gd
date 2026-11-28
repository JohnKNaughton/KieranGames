extends RefCounted
## THE DISCO DOLPHINS, house band of Dolphin Disco Isle: three original cute
## dolphin-folk disco musicians in the cast's style (char_models.gd public
## kit: baked body + flat face + blinking eyes). Round melon heads with a
## smiley snout, dorsal fin and tail flukes, shiny sequinned flared
## jumpsuits with rhinestone belts, platform boots, and flipper hands.
##   Splash  - lead singer: sky-blue, gold jumpsuit, pink shades pushed up, mic
##   Finn    - keytar: teal, purple jumpsuit, neon sweatband, pink keytar
##   Bubbles - bass: pink, aqua jumpsuit, star shades, red bass
## Built here, animated by beegee_island.gd (sway, head bob, the disco point).
##
## brother(i) -> Node3D with children "Body" (sways), "Body/ArmR" (raised for
## the point), meta "mouth" (singing mouth) and a "Life" node (blink / emotes).
## (The func keeps its old name so the island and tests stay compatible.)

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const GOLD := Color("ffcf3a")
const RHINE := Color("e8f8ff")

## [name, skin, belly, suit, sequin, prop, height, headwear, headwear colour]
const MEMBERS := [
	["Splash", Color("5fa8e0"), Color("eaf6ff"), Color("ffc23a"), Color("fff2a0"), "mic", 1.08, "shades_up", Color("ff4fa0")],
	["Finn", Color("6fbcc4"), Color("e6fbf6"), Color("9a5cf0"), Color("e2c8ff"), "keytar", 1.0, "headband", Color("3ff0ff")],
	["Bubbles", Color("f09ac4"), Color("fff0f6"), Color("22c8b0"), Color("b8fff0"), "bass", 1.02, "star_shades", Color("ffe14a")],
]


static func brother(i: int) -> Node3D:
	var d: Array = MEMBERS[i]
	var skin: Color = d[1]
	var belly: Color = d[2]
	var suit: Color = d[3]
	var seq: Color = d[4]
	var prop: String = d[5]
	var hw: String = d[7]
	var hwc: Color = d[8]
	var shade: Color = suit.darkened(0.18)
	var root := Node3D.new()
	root.name = str(d[0])
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	# --- legs: sequinned flares + chunky platform boots
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.1, 0.18, 0.62, suit, Vector3(sx * 0.13, 0.42, 0))
		CM.box(b, Vector3(0.22, 0.14, 0.32), RHINE, Vector3(sx * 0.13, 0.07, 0.04))
		CM.box(b, Vector3(0.23, 0.05, 0.33), seq, Vector3(sx * 0.13, 0.15, 0.04))
	# tail flukes peeking out behind the hips
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.14, skin, Vector3(sx * 0.16, 0.62, -0.34), Vector3(1.5, 0.35, 0.9), Vector3(0, sx * 25.0, sx * -12.0))
	CM.cyl(b, 0.06, 0.11, 0.24, skin, Vector3(0, 0.7, -0.26), Vector3(-60, 0, 0))
	# --- torso: one-piece jumpsuit, rhinestone belt, star on the chest
	CM.ball(b, 0.3, suit, Vector3(0, 1.0, 0), Vector3(1.0, 1.15, 0.78))
	CM.box(b, Vector3(0.52, 0.07, 0.42), GOLD, Vector3(0, 0.8, 0))
	CM.ball(b, 0.05, RHINE, Vector3(0, 0.8, 0.22), Vector3(1.3, 1, 0.5))   # buckle
	CM.ball(b, 0.15, belly, Vector3(0, 1.2, 0.14), Vector3(1.1, 0.8, 0.6))   # pale chest under the zip
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.13, suit, Vector3(sx * 0.3, 1.2, 0))   # shoulders
		CM.ball(b, 0.07, seq, Vector3(sx * 0.3, 1.3, 0.02), Vector3(1.3, 0.5, 1.2))   # sparkly epaulettes
	# dorsal fin on the upper back
	CM.cyl(b, 0.01, 0.15, 0.42, skin, Vector3(0, 1.38, -0.3), Vector3(-38, 0, 0), 10, Vector3(0.3, 1, 1))
	# sequins: a grid of shiny stickers over the jumpsuit front (flat layer, culled far)
	var tc := Vector3(0, 1.0, 0)
	var ths := Vector3(1.0, 1.15, 0.78)
	for row in 5:
		for col in 5:
			var u := -0.6 + col * 0.3 + (0.15 if row % 2 == 1 else 0.0)
			var v := -0.55 + row * 0.25
			if absf(u) > 0.75 or (absf(u) < 0.2 and v > 0.25):
				continue
			var ss := CM.surf(tc, 0.3, ths, u, v)
			CM.dot(fb, ss[0], ss[1], 0.026, 0.026, seq if (row + col) % 2 == 0 else RHINE, 0.004)
	var star := CM.surf(tc, 0.3, ths, 0.32, 0.3)
	for k in 5:
		CM.dot(fb, star[0], star[1], 0.022, 0.07, GOLD, 0.006, 0, 0, k * 72.0)
	# left arm (static): down by the hip, or reaching across for the instrument
	var strum: bool = prop == "bass" or prop == "keytar"
	CM.cyl(b, 0.075, 0.09, 0.5, suit, Vector3(-0.38, 0.96, 0.04 if not strum else 0.14), Vector3(40.0 if strum else 0.0, 0, -14.0))
	CM.ball(b, 0.08, skin, Vector3(-0.44, 0.7, 0.04) if not strum else Vector3(-0.42, 0.78, 0.3), Vector3(0.7, 1.3, 0.5))   # flipper hand
	if prop == "bass":
		CM.ball(b, 0.2, Color("e0453a"), Vector3(0.05, 0.78, 0.3), Vector3(1.2, 0.9, 0.25))
		CM.ball(b, 0.06, Color("fbf8f2"), Vector3(0.05, 0.8, 0.36), Vector3(1.4, 0.6, 0.3))   # pickguard
		CM.box(b, Vector3(0.7, 0.06, 0.04), Color("6b4423"), Vector3(-0.38, 0.95, 0.31), Vector3(0, 0, 28))
		CM.box(b, Vector3(0.1, 0.12, 0.04), Color("2b2238"), Vector3(-0.68, 1.12, 0.31), Vector3(0, 0, 28))
	elif prop == "keytar":
		# a hot-pink keytar slung across the tummy: body, white keys, neck
		CM.box(b, Vector3(0.62, 0.2, 0.07), Color("ff4fa0"), Vector3(0.06, 0.84, 0.32), Vector3(0, 0, 18))
		CM.box(b, Vector3(0.46, 0.08, 0.03), Color("fbf8f2"), Vector3(0.08, 0.81, 0.36), Vector3(0, 0, 18))
		for k in 5:
			CM.box(b, Vector3(0.03, 0.05, 0.02), Color("2b2238"), Vector3(-0.1 + k * 0.085, 0.79 + k * 0.028, 0.375), Vector3(0, 0, 18))
		CM.box(b, Vector3(0.36, 0.06, 0.05), Color("2b2238"), Vector3(-0.42, 0.74, 0.31), Vector3(0, 0, 18))
		CM.ball(b, 0.035, Color("3ff0ff"), Vector3(0.3, 0.94, 0.36))
	# --- head: a round dolphin melon with a smiley snout and pale chin
	var hc := Vector3(0, 1.66, 0.0)
	var hr := 0.4
	var hs := Vector3(0.95, 0.95, 1.0)
	CM.ball(b, hr, skin, hc, hs)
	CM.ball(b, hr * 0.72, belly, hc + Vector3(0, -0.16, 0.12), Vector3(1.05, 0.7, 0.85))   # pale cheeks/chin
	var snc := hc + Vector3(0, -0.13, 0.4)
	var snr := 0.16
	var snh := Vector3(1.1, 0.72, 1.3)
	CM.ball(b, snr, skin, snc, snh)
	CM.ball(b, snr * 0.9, belly, snc + Vector3(0, -0.05, -0.01), Vector3(1.05, 0.5, 1.25))   # lower jaw
	CM.ball(b, 0.035, skin.darkened(0.3), hc + Vector3(0, 0.37, -0.06), Vector3(1.4, 0.4, 0.8))   # blowhole
	var tone: Color = skin.darkened(0.35)
	CM.face(fb, eb, Vector3.ZERO, hc, hr, hs, {"eu": 0.4, "ev": 0.08, "ew": 0.15, "eh": 0.2, "iris": Color("2a4a7a") if i != 2 else Color("6a2a5a"), "mood": "smile", "brow": tone, "blush": Color("ff9ab0"), "skip_mouth": true})
	# the dolphin smile along the snout
	CM.stroke(fb, snc, snr, snh, [Vector2(-0.62, -0.05), Vector2(-0.35, -0.3), Vector2(0, -0.38), Vector2(0.35, -0.3), Vector2(0.62, -0.05)], snr * 0.08, Color("3a2030"))
	# headwear
	match hw:
		"shades_up":
			# heart-pink sunglasses pushed up on the melon
			for sx in [-1.0, 1.0]:
				var gs := CM.surf(hc, hr, hs, sx * 0.24, 0.6)
				CM.dot(fb, gs[0], gs[1], 0.11, 0.085, CM.INK, 0.01)
				CM.dot(fb, gs[0], gs[1], 0.09, 0.068, hwc, 0.014)
				CM.dot(fb, gs[0], gs[1], 0.03, 0.02, Color.WHITE, 0.018, sx * 0.03, 0.03)
			CM.stroke(fb, hc, hr, hs, [Vector2(-0.1, 0.62), Vector2(0.1, 0.62)], hr * 0.03, CM.INK, 0.012)
		"headband":
			CM.torus(b, hr * 0.9, hr * 1.02, hwc, hc + Vector3(0, 0.17, -0.02), Vector3(-8, 0, 0), Vector3(0.95, 1.6, 1.0))
		"star_shades":
			# gold star-shaped shades over the eyes (very cool bassist)
			for sx in [-1.0, 1.0]:
				var ss2 := CM.surf(hc, hr, hs, sx * 0.4, 0.08)
				for k in 5:
					CM.dot(fb, ss2[0], ss2[1], 0.04, 0.12, CM.INK, 0.03, 0, 0, k * 72.0)
					CM.dot(fb, ss2[0], ss2[1], 0.03, 0.1, hwc, 0.034, 0, 0, k * 72.0)
				CM.dot(fb, ss2[0], ss2[1], 0.05, 0.05, Color("ff4fa0"), 0.038)
			CM.stroke(fb, hc, hr, hs, [Vector2(-0.26, 0.12), Vector2(0, 0.14), Vector2(0.26, 0.12)], hr * 0.025, CM.INK, 0.03)
	CM.commit(body, b, "body", "Mesh")
	CM.commit(body, fb, "flat", "Face", CM.FACE_VIS)
	var en := CM.eyes_node(body, eb, Vector3.ZERO)
	# open "singing" mouth on the snout (driven by beegee_island.gd, not the dialog Life)
	var msf := CM.surf(snc, snr, snh, 0.0, -0.32)
	var mo := CM.mouth_node(body, msf[0], msf[1], 0.07, 0.06)
	mo.name = "SingMouth"
	root.set_meta("mouth", mo)
	# --- right arm on a pivot at the shoulder (the disco point / the mic)
	var arm := Node3D.new()
	arm.name = "ArmR"
	arm.position = Vector3(0.34, 1.2, 0.0)
	body.add_child(arm)
	var ab := GM.begin()
	CM.cyl(ab, 0.075, 0.09, 0.5, suit, Vector3(0.02, -0.24, 0.0))
	CM.torus(ab, 0.06, 0.1, seq, Vector3(0.02, -0.44, 0.0))   # sparkly cuff
	CM.ball(ab, 0.08, skin, Vector3(0.03, -0.52, 0.0), Vector3(0.7, 1.3, 0.5))   # flipper hand
	if prop == "mic":
		CM.cyl(ab, 0.025, 0.02, 0.2, Color("2b2238"), Vector3(0.03, -0.55, 0.08), Vector3(70, 0, 0))
		CM.ball(ab, 0.05, Color("b9b9c9"), Vector3(0.03, -0.52, 0.18))
	CM.commit(arm, ab, "body")
	CM.life(root, [en], null, [])
	CM.talker(root, [str(d[0])], body)
	root.scale = Vector3.ONE * float(d[6]) * 1.25
	return root
