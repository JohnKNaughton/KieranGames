extends RefCounted
## Goober variety (gentle agent): cute looks and behaviour flavours for the
## overworld baddies, all at the SAME difficulty (same HP, same one-half-gem
## snip, same 0.4 s claws-wide tell). Built with the char_models PUBLIC KIT.
##   Snapjack  (classic) the red pirate crab, bandana and all (char_models.enemy_crab)
##   Boingjack (hopper)  a springy green crab with a leaf sprout; boings at you
##   Rolljack  (roller)  a round striped crab in a little helmet; curls up and
##                       rolls over, then uncurls to snip (rolling never hurts)
##   Peekjack  (shy)     a small crab under a floppy sunhat; scuttles off while
##                       you look at it, sneaks up when your back is turned
## Gloomgulls get a hat, a tint and a size. Dungeons keep the classic look.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const FLAVOURS := ["classic", "classic", "hopper", "roller", "shy"]
const SHELLS := {
	"classic": [Color("e0533a")],
	"hopper": [Color("4fae5a"), Color("3f9fa0")],
	"roller": [Color("f0a030"), Color("e8c23a")],
	"shy": [Color("c08ad8"), Color("f08fb0")],
}
const GULL_HATS := ["bandana", "tricorn", "beanie", "flower"]


## A stable pseudo-random int for a spot (the same spot always gets the same goober).
static func spot_hash(pos: Vector3) -> int:
	var x := int(floor(pos.x * 3.0))
	var z := int(floor(pos.z * 3.0))
	var y := int(floor(pos.y * 3.0))
	return absi((x * 73856093) ^ (z * 19349663) ^ (y * 83492791))


## Pick a crab look for `pos`: {flavour, shell, size}.
static func pick_crab(pos: Vector3) -> Dictionary:
	var h := spot_hash(pos)
	var fl: String = FLAVOURS[h % FLAVOURS.size()]
	var cols: Array = SHELLS[fl]
	var shell: Color = cols[(h / 7) % cols.size()]
	var size := 1.0
	match fl:
		"shy":
			size = 0.86
		"roller":
			size = 1.08
		_:
			size = [0.94, 1.0, 1.1][(h / 11) % 3]
	return {"flavour": fl, "shell": shell, "size": size}


## A crab body in the given look, under `model` (origin at feet, +Z forward).
## Returns {"claw_l", "claw_r", "spin"} (spin: a pivot at the shell's centre
## that the roller turns while rolling; null for the others).
static func crab_model(model: Node3D, look: Dictionary) -> Dictionary:
	var fl: String = str(look.get("flavour", "classic"))
	if fl == "classic":
		var rig: Dictionary = CM.enemy_crab(model)
		rig["spin"] = null
		return rig
	var shell: Color = look.get("shell", Color("e0533a"))
	var belly := Color("f7e4c0")
	var bc := Vector3(0, 0.55, 0)
	var bs := Vector3(1.25, 0.7, 1.0)
	if fl == "hopper":
		bs = Vector3(1.05, 0.9, 0.95)     # taller, springier
	elif fl == "roller":
		bs = Vector3(1.0, 0.95, 1.0)      # nearly a ball
	elif fl == "shy":
		bs = Vector3(1.15, 0.68, 0.95)
	# the roller's whole body sits on a pivot at the shell centre so it can tumble
	var root: Node3D = model
	var spin: Node3D = null
	if fl == "roller":
		spin = Node3D.new()
		spin.position = bc
		model.add_child(spin)
		root = spin
	var off: Vector3 = -bc if spin != null else Vector3.ZERO
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	CM.ball(b, 0.62, shell, bc + off, bs)
	CM.ball(b, 0.45, belly, bc + off + Vector3(0, -0.1, 0.3), Vector3(1.35, 0.55, 0.7))
	for sx in [-1.0, 1.0]:
		for i in 2:
			CM.cyl(b, 0.07, 0.05, 0.5, shell.darkened(0.2), off + Vector3(0.68 * sx, 0.25, -0.22 + i * 0.36), Vector3(0, 0, 50 * sx), 8)
		CM.cyl(b, 0.05, 0.06, 0.42, shell, off + Vector3(0.2 * sx, 0.98, 0.32), Vector3(10, 0, 8 * sx), 8)
		CM.ball(b, 0.17, Color.WHITE, off + Vector3(0.22 * sx, 1.24, 0.36))
	var top: Vector3 = bc + off + Vector3(0, 0.62 * bs.y, 0)
	match fl:
		"hopper":
			# a leaf sprout on top, and springy little knees
			CM.cyl(b, 0.03, 0.04, 0.3, Color("3d6b2c"), top + Vector3(0, 0.12, -0.1), Vector3(-10, 0, 0), 6)
			CM.ball(b, 0.16, Color("7cd060"), top + Vector3(0.12, 0.3, -0.12), Vector3(1.4, 0.35, 0.8), Vector3(0, 0, -25))
			CM.ball(b, 0.16, Color("7cd060"), top + Vector3(-0.12, 0.28, -0.12), Vector3(1.4, 0.35, 0.8), Vector3(0, 0, 25))
		"roller":
			# racing stripe round the shell + a tiny round helmet
			CM.torus(b, 0.57, 0.67, shell.darkened(0.35), bc + off + Vector3(0, 0.08, 0))
			CM.ball(b, 0.34, Color("3a6fd0"), top + Vector3(0, 0.02, -0.3), Vector3(1.0, 0.62, 1.0))
			CM.ball(b, 0.09, Color("f4efe2"), top + Vector3(0, 0.22, -0.3))
		"shy":
			# a big floppy sunhat pulled low
			CM.cyl(b, 0.62, 0.62, 0.05, Color("f2deb0"), top + Vector3(0, 0.02, -0.05), Vector3(8, 0, 0), 18)
			CM.ball(b, 0.3, Color("f2deb0"), top + Vector3(0, 0.12, -0.08), Vector3(1.0, 0.7, 1.0))
			CM.cyl(b, 0.31, 0.31, 0.06, Color("e07a9a"), top + Vector3(0, 0.08, -0.08), Vector3(8, 0, 0), 14)
	CM.commit(root, b)
	var eo := off + Vector3(0, 1.24, 0.52)
	for sx in [-1.0, 1.0]:
		var ec := off + Vector3(0.22 * sx, 1.24, 0.36)
		var es := CM.surf(ec, 0.17, Vector3.ONE, -0.12 * sx, -0.05)
		CM.bead_eye(eb, es[0] - eo, es[1], 0.085)
		if fl == "shy":
			# worried lids (tilted up in the middle)
			CM.dot(eb, es[0] - eo, es[1], 0.13, 0.05, shell, 0.03, 0, 0.09, -20.0 * sx)
		else:
			CM.dot(eb, es[0] - eo, es[1], 0.13, 0.06, shell, 0.03, 0, 0.085, 24.0 * sx)
			CM.dot(eb, es[0] - eo, es[1], 0.13, 0.015, CM.INK, 0.032, 0, 0.03, 24.0 * sx)
	var mouth: Array = [Vector2(-0.22, -0.1), Vector2(-0.1, -0.04), Vector2(0, -0.08), Vector2(0.1, -0.04), Vector2(0.22, -0.1)]
	if fl == "hopper":
		mouth = [Vector2(-0.16, -0.12), Vector2(0, -0.04), Vector2(0.16, -0.12)]   # a toothy grin-frown
	elif fl == "shy":
		mouth = [Vector2(-0.06, -0.08), Vector2(0, -0.1), Vector2(0.06, -0.08)]    # a tiny wobbly "o"
	CM.stroke(fb, bc + off, 0.62, bs, mouth, 0.022, CM.INK)
	for sx in [-1.0, 1.0]:
		var ch := CM.surf(bc + off, 0.62, bs, 0.42 * sx, -0.08)
		CM.dot(fb, ch[0], ch[1], 0.08 if fl == "shy" else 0.07, 0.04, Color("ff8f8f"), 0.002)
	CM.commit(root, fb, "flat")
	var en := CM.eyes_node(root, eb, eo, CM.FACE_VIS)
	var claws := []
	for sx in [-1.0, 1.0]:
		var c := Node3D.new()
		c.position = off + Vector3(0.6 * sx, 0.6, 0.55)
		root.add_child(c)
		var cb := GM.begin()
		var cs: float = 0.85 if fl == "shy" else 1.0
		CM.ball(cb, 0.3 * cs, shell.lightened(0.08), Vector3(0, 0, 0.18), Vector3(1.0, 0.8, 1.2))
		CM.ball(cb, 0.17 * cs, shell.lightened(0.15), Vector3(0, 0.07, 0.48 * cs), Vector3(0.8, 0.6, 1.5), Vector3(-12, 0, 0))
		CM.ball(cb, 0.13 * cs, shell, Vector3(0, -0.1, 0.42 * cs), Vector3(0.8, 0.55, 1.4), Vector3(14, 0, 0))
		CM.commit(c, cb)
		claws.append(c)
	CM.life(model, [en], null, [], 0.0)
	return {"claw_l": claws[0], "claw_r": claws[1], "spin": spin}


## Dress a Gloomgull built by char_models.enemy_gull: a hat and a size for `pos`.
static func dress_gull(model: Node3D, pos: Vector3) -> void:
	var h := spot_hash(pos + Vector3(0.37, 0, 0.71))
	var kind: String = GULL_HATS[h % GULL_HATS.size()]
	model.scale = Vector3.ONE * [0.9, 1.0, 1.15][(h / 5) % 3]
	if kind == "bandana":
		return   # the classic look
	var hc := Vector3(0, 0.3, 0.5)
	var top := hc + Vector3(0, 0.3, 0)
	var b := GM.begin()
	match kind:
		"tricorn":
			CM.cyl(b, 0.34, 0.36, 0.06, Color("2a2a3a"), top + Vector3(0, -0.02, 0), Vector3.ZERO, 3)
			CM.ball(b, 0.2, Color("2a2a3a"), top + Vector3(0, 0.06, 0), Vector3(1.0, 0.7, 1.0))
			CM.ball(b, 0.05, Color("f2c230"), top + Vector3(0, 0.08, 0.2))
		"beanie":
			CM.ball(b, 0.3, Color("e0533a"), top + Vector3(0, -0.06, -0.02), Vector3(1.05, 0.7, 1.05))
			CM.ball(b, 0.09, Color("f4efe2"), top + Vector3(0, 0.16, -0.02))
		"flower":
			for i in 5:
				var a := i * TAU / 5.0
				CM.ball(b, 0.08, Color("ff9ec4"), top + Vector3(0.14 + cos(a) * 0.08, -0.04, sin(a) * 0.08))
			CM.ball(b, 0.06, Color("ffe04a"), top + Vector3(0.14, -0.02, 0))
	CM.commit(model, b)
