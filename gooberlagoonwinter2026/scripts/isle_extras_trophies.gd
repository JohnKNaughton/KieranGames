extends RefCounted
## Models for the island-extras trophies in Wren's house (house_decor.gd DECOR
## rows "xt_trophy_*"). Each builds into `n` (origin on the floor, ~1 m cell).

const Toon = preload("res://scripts/toon.gd")
const GOLD := Color("ffd23f")


static func _plinth(n: Node3D, h: float, c: Color) -> void:
	Toon.box(n, Vector3(0.52, h, 0.52), c, Vector3(0, h * 0.5, 0))
	Toon.box(n, Vector3(0.6, 0.06, 0.6), c.darkened(0.2), Vector3(0, h, 0), Vector3.ZERO, false)


static func _plaque(n: Node3D, text: String, y: float = 0.3) -> void:
	Toon.box(n, Vector3(0.4, 0.1, 0.02), GOLD, Vector3(0, y, 0.27), Vector3.ZERO, false)
	var l := Label3D.new()
	l.text = text
	l.font_size = 16
	l.pixel_size = 0.0025
	l.modulate = Color("3a2a1a")
	l.outline_size = 0
	l.position = Vector3(0, y, 0.285)
	n.add_child(l)


static func model(n: Node3D, id: String) -> void:
	match id:
		"xt_trophy_stunt":
			# a big gold rosette on a little stand
			Toon.box(n, Vector3(0.4, 0.06, 0.3), Color("8a5a35"), Vector3(0, 0.03, 0))
			Toon.cyl(n, 0.02, 0.02, 0.5, Color("8a5a35"), Vector3(0, 0.3, -0.05), Vector3(-10, 0, 0), false)
			for k in 10:
				var a := TAU * k / 10.0
				Toon.box(n, Vector3(0.1, 0.14, 0.02), GOLD.darkened(0.1 * (k % 2)), Vector3(cos(a) * 0.17, 0.62 + sin(a) * 0.17, 0.0), Vector3(0, 0, rad_to_deg(a) - 90.0), false)
			Toon.cyl(n, 0.13, 0.13, 0.04, Color("e0453a"), Vector3(0, 0.62, 0.02), Vector3(90, 0, 0), false)
			for sx in [-1.0, 1.0]:
				Toon.box(n, Vector3(0.08, 0.3, 0.02), Color("e0453a"), Vector3(0.06 * sx, 0.36, 0.0), Vector3(0, 0, 12 * sx), false)
		"xt_trophy_dance":
			for sx in [-1.0, 1.0]:
				Toon.box(n, Vector3(0.16, 0.1, 0.36), Color("ff4fb8"), Vector3(0.12 * sx, 0.08, 0), Vector3(0, 8 * sx, 0))
				Toon.box(n, Vector3(0.14, 0.04, 0.12), GOLD, Vector3(0.12 * sx, 0.02, -0.12), Vector3.ZERO, false)
				Toon.ball(n, 0.04, Color("3ff0ff"), Vector3(0.12 * sx, 0.15, 0.08), Vector3.ONE, false)
		"xt_trophy_dig":
			Toon.box(n, Vector3(0.6, 0.36, 0.44), Color("8a5a35"), Vector3(0, 0.18, 0))
			Toon.box(n, Vector3(0.62, 0.16, 0.46), Color("a8743f"), Vector3(0, 0.44, -0.04), Vector3(-18, 0, 0))
			Toon.box(n, Vector3(0.64, 0.05, 0.05), GOLD, Vector3(0, 0.3, 0.23), Vector3.ZERO, false)
			for k in 4:
				Toon.ball(n, 0.05, [GOLD, Color("e0453a"), Color("3ff0ff"), GOLD][k], Vector3(-0.18 + k * 0.12, 0.4, 0.12), Vector3.ONE, false)
		"xt_trophy_zoo":
			Toon.box(n, Vector3(0.6, 0.7, 0.04), Color("8a5a35"), Vector3(0, 0.5, 0), Vector3(-10, 0, 0))
			Toon.box(n, Vector3(0.52, 0.62, 0.02), Color("f7efdc"), Vector3(0, 0.5, 0.03), Vector3(-10, 0, 0), false)
			var l := Label3D.new()
			l.text = "WANTED\n(gently)"
			l.font_size = 22
			l.pixel_size = 0.0025
			l.modulate = Color("3a2a1a")
			l.outline_size = 0
			l.position = Vector3(0, 0.66, 0.06)
			l.rotation_degrees = Vector3(-10, 0, 0)
			n.add_child(l)
			for k in 5:
				Toon.ball(n, 0.04, [Color("2b2f45"), Color("ff9ec4"), Color("f2e1c4"), Color("5aa05a"), Color("b08a5a")][k], Vector3(-0.2 + k * 0.1, 0.38, 0.07), Vector3.ONE, false)
		"xt_trophy_sheep":
			for p in [Vector3(0, 0.22, 0), Vector3(0.13, 0.24, 0.05), Vector3(-0.13, 0.24, 0.05), Vector3(0, 0.3, -0.1)]:
				Toon.ball(n, 0.16, Color("fbf8f0"), p)
			Toon.ball(n, 0.11, Color("5a4a52"), Vector3(0, 0.3, 0.2))
			Toon.ball(n, 0.025, Color("161018"), Vector3(-0.04, 0.33, 0.3), Vector3.ONE, false)
			Toon.ball(n, 0.025, Color("161018"), Vector3(0.04, 0.33, 0.3), Vector3.ONE, false)
		"xt_trophy_talent":
			_plinth(n, 0.45, Color("c0303a"))
			Toon.cyl(n, 0.06, 0.09, 0.42, GOLD, Vector3(0, 0.72, 0), Vector3(0, 0, 30))
			Toon.ball(n, 0.06, Color("8a5a35"), Vector3(-0.11, 0.9, 0), Vector3.ONE, false)
			_plaque(n, "GOLDEN BANANA")
		"xt_trophy_cannon":
			_plinth(n, 0.45, Color("2aa198"))
			var b := Toon.ball(n, 0.2, GOLD, Vector3(0, 0.68, 0))
			b.material_override = Toon.mat(GOLD, true, 0.6)
			_plaque(n, "TOP GUNNER")
		"xt_trophy_cook":
			_plinth(n, 0.45, Color("4fa83d"))
			Toon.cyl(n, 0.025, 0.025, 0.5, GOLD, Vector3(0, 0.75, 0), Vector3(0, 0, 18), false)
			Toon.ball(n, 0.1, GOLD, Vector3(0.08, 0.5, 0), Vector3(1.0, 0.5, 1.0))
			_plaque(n, "GOLDEN LADLE")
		"xt_trophy_race":
			_plinth(n, 0.45, Color("3f6fd9"))
			Toon.cyl(n, 0.2, 0.09, 0.28, GOLD, Vector3(0, 0.62, 0))
			Toon.cyl(n, 0.05, 0.07, 0.36, Color("ffe14a"), Vector3(0, 0.86, 0), Vector3(0, 0, 70), false)
			_plaque(n, "BANANA BOAT CUP")
