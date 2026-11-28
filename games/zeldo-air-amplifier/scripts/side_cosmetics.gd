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
		"keeper_cap":
			Toon.cyl(h, 0.3, 0.34, 0.2, Color("2b4a8a"), Vector3(0, 0.0, 0))
			Toon.box(h, Vector3(0.42, 0.04, 0.24), Color("1d2f5a"), Vector3(0, -0.08, 0.3), Vector3(-10, 0, 0))
			var lamp := Toon.ball(h, 0.07, Color("fff2a8"), Vector3(0, 0.05, 0.33), Vector3.ONE, false)
			lamp.material_override = Toon.mat(Color("fff2a8"), false, 1.8)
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
