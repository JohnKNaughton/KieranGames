extends RefCounted
## Wren's hats (cosmetics). The worn hat id is Game.flags["cosmetic_worn"]
## ("" = none); owned hats are flags cos_<id>. apply() rebuilds a "SideHat"
## node on the player's body_pivot (head centre is at y 0.64).

const Toon = preload("res://scripts/toon.gd")


static func apply() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or not ("body_pivot" in p) or p.body_pivot == null:
		return
	var bp: Node3D = p.body_pivot
	var old := bp.get_node_or_null("SideHat")
	if old:
		bp.remove_child(old)
		old.queue_free()
	var id := str(Game.flags.get("cosmetic_worn", ""))
	if id == "" or not Game.flag("cos_" + id):
		return
	var h := Node3D.new()
	h.name = "SideHat"
	h.position = Vector3(0, 0.98, -0.04)
	bp.add_child(h)
	build(h, id)


## Build hat `id` under `h` (also used by the hat stand to show hats).
static func build(h: Node3D, id: String) -> void:
	match id:
		"spout_cap":   # a little blue whale beanie: tail flukes at the back, a spout on top
			Toon.ball(h, 0.34, Color("4a6a9a"), Vector3(0, 0.0, 0), Vector3(1.0, 0.62, 1.05))
			Toon.ball(h, 0.3, Color("dfe5ee"), Vector3(0, -0.07, 0.07), Vector3(1.04, 0.4, 1.0), false)
			Toon.ball(h, 0.045, Color("1d2540"), Vector3(0.2, 0.06, 0.26), Vector3.ONE, false)
			Toon.ball(h, 0.045, Color("1d2540"), Vector3(-0.2, 0.06, 0.26), Vector3.ONE, false)
			for sx in [-1.0, 1.0]:
				Toon.ball(h, 0.12, Color("4a6a9a"), Vector3(0.1 * sx, 0.12, -0.42), Vector3(1.3, 0.35, 0.8))
			for k in 3:
				var sp := Toon.ball(h, 0.06, Color("bfe6ff"), Vector3(-0.07 + k * 0.07, 0.32 + (k % 2) * 0.06, 0.02), Vector3.ONE, false)
				sp.name = "Spout%d" % k
		"keeper_cap":
			Toon.cyl(h, 0.3, 0.34, 0.2, Color("2b4a8a"), Vector3(0, 0.0, 0))
			Toon.box(h, Vector3(0.42, 0.04, 0.24), Color("1d2f5a"), Vector3(0, -0.08, 0.3), Vector3(-10, 0, 0))
			var lamp := Toon.ball(h, 0.07, Color("fff2a8"), Vector3(0, 0.05, 0.33), Vector3.ONE, false)
			lamp.material_override = Toon.mat(Color("fff2a8"), false, 1.8)
		"mirror_cap":   # a glittering mirror-ball beanie with neon facets and a star on top
			Toon.ball(h, 0.34, Color("dfe6f2"), Vector3(0, 0.0, 0), Vector3(1.0, 0.66, 1.05))
			var fc := [Color("ff4fb8"), Color("3ff0ff"), Color("ffe14a"), Color("b45cff")]
			for k in 12:
				var a := k * TAU / 12.0
				var y := 0.04 + (k % 2) * 0.1
				Toon.box(h, Vector3(0.09, 0.09, 0.02), fc[k % 4], Vector3(cos(a) * 0.32, y, sin(a) * 0.33), Vector3(0, -rad_to_deg(a) + 90, 0), false)
			Toon.add_mesh(h, Toon.torus_mesh(0.3, 0.36), Color("b45cff"), Vector3(0, -0.12, 0))
			var st := Toon.ball(h, 0.07, Color("ffe14a"), Vector3(0, 0.26, 0), Vector3.ONE, false)
			st.material_override = Toon.mat(Color("ffe14a"), false, 1.6)
		"monkey_hat":
			Toon.cyl(h, 0.19, 0.25, 0.32, Color("ffd23f"), Vector3(0, 0.06, 0))
			Toon.cyl(h, 0.2, 0.2, 0.06, Color("e0453a"), Vector3(0, 0.0, 0), Vector3.ZERO, false)
			Toon.cyl(h, 0.04, 0.05, 0.3, Color("ffe14d"), Vector3(0.05, 0.3, 0), Vector3(0, 0, 35))
			Toon.ball(h, 0.03, Color("6b4423"), Vector3(0.14, 0.41, 0), Vector3.ONE, false)
		"visor":
			Toon.add_mesh(h, Toon.torus_mesh(0.3, 0.37), Color("4fb848"), Vector3(0, -0.12, 0))
			Toon.box(h, Vector3(0.5, 0.04, 0.3), Color("4fb848"), Vector3(0, -0.12, 0.42), Vector3(-12, 0, 0))
			Toon.box(h, Vector3(0.1, 0.08, 0.02), Color("ffd23f"), Vector3(0, -0.06, 0.37), Vector3.ZERO, false)
		"cat_ears":
			Toon.add_mesh(h, Toon.torus_mesh(0.3, 0.36), Color("3b3b4a"), Vector3(0, -0.1, 0), Vector3(90, 0, 0))
			for sx in [-1.0, 1.0]:
				Toon.cyl(h, 0.0, 0.13, 0.22, Color("8a5a2b"), Vector3(0.2 * sx, 0.12, 0), Vector3(0, 0, -15 * sx))
				Toon.cyl(h, 0.0, 0.07, 0.12, Color("ff9ec4"), Vector3(0.2 * sx, 0.1, 0.04), Vector3(0, 0, -15 * sx), false)
		"feather_cap":
			Toon.cyl(h, 0.27, 0.32, 0.16, Color("8a7a5a"), Vector3(0, 0.0, 0))
			for k in 3:
				var f := Toon.box(h, Vector3(0.06, 0.4, 0.02), Color("f7f3ea"), Vector3(-0.1 + k * 0.1, 0.25, -0.12), Vector3(-20, 0, -20 + k * 20), false)
				f.name = "Feather%d" % k
		"pennant":
			Toon.cyl(h, 0.28, 0.33, 0.18, Color("e0453a"), Vector3(0, 0.0, 0))
			Toon.box(h, Vector3(0.36, 0.04, 0.22), Color("e0453a"), Vector3(0, -0.08, 0.3), Vector3(-8, 0, 0))
			Toon.cyl(h, 0.015, 0.015, 0.6, Color("6b4423"), Vector3(0, 0.38, -0.05), Vector3.ZERO, false)
			Toon.add_mesh(h, Toon.prism_mesh(Vector3(0.3, 0.2, 0.02)), Color("ffd23f"), Vector3(0, 0.58, -0.2), Vector3(90, 0, 90), false)
		"skimmer":   # a blue bandana with a knot and tails at the back
			Toon.cyl(h, 0.3, 0.33, 0.14, Color("3f6fd9"), Vector3(0, -0.06, 0))
			Toon.ball(h, 0.3, Color("3f6fd9"), Vector3(0, 0.0, 0), Vector3(1.0, 0.55, 1.05))
			for k in 3:
				Toon.ball(h, 0.03, Color("f7f3ea"), Vector3(-0.15 + k * 0.15, 0.08, 0.27), Vector3.ONE, false)
			Toon.ball(h, 0.07, Color("2b4a8a"), Vector3(0, -0.04, -0.33))
			for sx in [-1.0, 1.0]:
				Toon.box(h, Vector3(0.07, 0.22, 0.03), Color("3f6fd9"), Vector3(0.05 * sx, -0.16, -0.35), Vector3(-15, 0, 20 * sx), false)
		"bucket_hat":   # an upside-down sand bucket with its handle
			Toon.cyl(h, 0.22, 0.3, 0.32, Color("e0453a"), Vector3(0, 0.08, 0))
			Toon.cyl(h, 0.31, 0.31, 0.04, Color("ffd23f"), Vector3(0, -0.07, 0), Vector3.ZERO, false)
			Toon.add_mesh(h, Toon.torus_mesh(0.27, 0.3), Color("ffd23f"), Vector3(0, -0.04, 0), Vector3(90, 0, 0), false)
		"beret":
			Toon.ball(h, 0.34, Color("d94848"), Vector3(0.04, 0.02, -0.02), Vector3(1.05, 0.32, 1.0))
			Toon.cyl(h, 0.02, 0.03, 0.1, Color("8a2a2a"), Vector3(0.04, 0.14, -0.02), Vector3.ZERO, false)
		"duck_hat":
			Toon.ball(h, 0.2, Color("ffe14d"), Vector3(0, 0.06, -0.03), Vector3(1.0, 0.8, 1.25))
			Toon.ball(h, 0.13, Color("ffe14d"), Vector3(0, 0.28, 0.1))
			Toon.ball(h, 0.06, Color("f28a1e"), Vector3(0, 0.26, 0.23), Vector3(1.2, 0.5, 1.2), false)
			for sx in [-1.0, 1.0]:
				Toon.ball(h, 0.025, Color("161018"), Vector3(0.06 * sx, 0.32, 0.2), Vector3.ONE, false)
		"aviator_goggles":
			Toon.ball(h, 0.35, Color("6e3f22"), Vector3(0, -0.02, 0), Vector3(1.04, 0.72, 1.06))
			for sx in [-0.13, 0.13]:
				Toon.cyl(h, 0.095, 0.095, 0.06, Color("e4b343"), Vector3(sx, 0.08, 0.28), Vector3(78, 0, 0), false, 12)
				Toon.cyl(h, 0.070, 0.070, 0.07, Color("9be8ff"), Vector3(sx, 0.08, 0.285), Vector3(78, 0, 0), false, 12)
			for sx in [-0.30, 0.30]:
				Toon.box(h, Vector3(0.06, 0.24, 0.16), Color("5a3219"), Vector3(sx, -0.14, 0.0), Vector3(0, 0, sx * 12.0), false)
		"sky_crown":
			Toon.add_mesh(h, Toon.torus_mesh(0.26, 0.34), Color("ffd23f"), Vector3(0, -0.04, 0))
			for k in 5:
				var a := k * TAU / 5.0
				Toon.cyl(h, 0.0, 0.09, 0.22, Color("ffd23f"), Vector3(cos(a) * 0.27, 0.12, sin(a) * 0.27), Vector3.ZERO, false, 6)
			for sx in [-1.0, 1.0]:
				Toon.box(h, Vector3(0.30, 0.14, 0.04), Color("fff7e0"), Vector3(sx * 0.36, 0.12, -0.04), Vector3(0, -sx * 18.0, sx * 22.0), false)
		"whale_cap":
			Toon.cyl(h, 0.22, 0.38, 0.24, Color("ffd23f"), Vector3(0, 0.08, 0), Vector3.ZERO, false, 12)
			Toon.cyl(h, 0.48, 0.48, 0.05, Color("ffd23f"), Vector3(0, -0.02, -0.04), Vector3(8, 0, 0), false, 14)
			Toon.cyl(h, 0.31, 0.31, 0.06, Color("27538a"), Vector3(0, 0.03, 0), Vector3.ZERO, false, 12)
