extends RefCounted
## The veggie rescue keepsake for Wren's house (house_decor.gd DECOR row
## "vr_totem", unlocked by the flag "vr_keepsake" after the homecoming party):
## the Homecoming Totem, a little wooden stack of carved veggie faces the
## rescued sprouts made for her. Builds into `n` (origin on the floor, ~1 m cell).

const Toon = preload("res://scripts/toon.gd")


static func model(n: Node3D, id: String) -> void:
	if id != "vr_totem":
		return
	var wood := Color("c08a52")
	var dark := Color("3a2a1a")
	Toon.box(n, Vector3(0.52, 0.14, 0.52), Color("8a5a35"), Vector3(0, 0.07, 0))
	# three carved faces, stacked: a fat tomato, a potato, a pea on top
	var tiers := [[0.25, 0.36, Color("e8402e")], [0.6, 0.27, Color("c9a26a")], [0.88, 0.17, Color("6cc04a")]]
	for tr in tiers:
		var y: float = tr[0]
		var r: float = tr[1]
		var c: Color = tr[2]
		Toon.ball(n, r, c.lerp(wood, 0.35), Vector3(0, y + r * 0.6, 0), Vector3(1.0, 0.85, 1.0))
		for sx in [-1.0, 1.0]:
			Toon.ball(n, r * 0.18, Color("fbf6ea"), Vector3(sx * r * 0.36, y + r * 0.72, r * 0.82), Vector3(1, 1.2, 0.5), false)
			Toon.ball(n, r * 0.09, dark, Vector3(sx * r * 0.36, y + r * 0.7, r * 0.9), Vector3.ONE, false)
		Toon.box(n, Vector3(r * 0.6, r * 0.08, 0.02), dark, Vector3(0, y + r * 0.38, r * 0.86), Vector3.ZERO, false)
	# a leafy sprout on top and a tiny flag
	for k in 3:
		var a := k * TAU / 3.0
		Toon.ball(n, 0.06, Color("4fa83d"), Vector3(cos(a) * 0.05, 1.2, sin(a) * 0.05), Vector3(1.6, 0.4, 0.8), false)
	Toon.cyl(n, 0.012, 0.012, 0.32, dark, Vector3(0.12, 1.25, 0), Vector3.ZERO, false)
	Toon.box(n, Vector3(0.16, 0.1, 0.01), Color("ff6a2a"), Vector3(0.2, 1.36, 0), Vector3.ZERO, false)
	var l := Label3D.new()
	l.text = "HOME!"
	l.font_size = 18
	l.pixel_size = 0.0025
	l.modulate = Color("fbf0d0")
	l.outline_size = 0
	l.position = Vector3(0, 0.07, 0.265)
	n.add_child(l)
