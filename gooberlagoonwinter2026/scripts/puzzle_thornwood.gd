extends RefCounted
## Thornwood optional room: THE THIRSTY TERRACE. Over the landing's east wall
## (the little stair) and across a bridge, a sunken garden. A chest with a Gem
## Shard sits on a tall stone shelf (5.6 m) at the far end.
##
## No-tool route: three stone stumps in the floor. Ground-pound each one
##   (jump, then crouch in the air) and a stone pillar rises: a staircase of
##   three pillars up to the shelf. Bombs press them too.
## Easier route: Spout. Soak the droopy Thirsty Sprout and it shoots up into
##   a beanstalk with three leaf steps in one go.
## Pillars and the beanstalk stay up (flags), so nothing can soft-lock.

const Toon = preload("res://scripts/toon.gd")
const PC = preload("res://scripts/puzzle_common.gd")
const Fx = preload("res://scripts/fx.gd")

const STONE := Color("5a6a4a")
const FLOOR := Color("93a06c")
const LEAF := Color("5cb83c")
const SHELF_Y := 5.6
const STEP_YS := [1.4, 2.8, 4.2]


static func build(keep: Node3D) -> Node3D:
	var root := Terrace.new()
	root.name = "PuzzleTerrace"
	keep.add_child(root)
	PC.entry(keep, STONE, FLOOR, [
		"A mossy stair over the wall. A garden sign, slightly chewed:",
		"\"THE THIRSTY TERRACE. Water the sprout, or THUMP the stumps. Do NOT thump the sprout.\"",
		"\"(The stumps want a thump from ABOVE. Jump, then %s in mid-air.)\"" % Game.btn("crouch"),
	])
	PC.annex_floor(keep, 12, 12, STONE, FLOOR)
	root.build()
	return root


class Terrace extends Node3D:
	var pillars: Array = []
	var leaves: Array = []
	var sprout: Node3D

	func build() -> void:
		var cx := PC.ANNEX_X
		# the shelf along the east side
		Toon.solid_box(self, Vector3(3.0, SHELF_Y, 11.0), STONE, Vector3(cx + 4.2, SHELF_Y * 0.5, 0))
		Toon.bramble(self, Vector3(cx + 5.2, SHELF_Y + 0.4, -4.6), Vector3(1.2, 0.8, 1.4))
		Toon.sign_label(self, "Thirsty Terrace", Vector3(cx + 3.6, SHELF_Y + 3.0, 0), 64, Color("b8e0a0"))
		var c := PC.shard_chest(self, Vector3(cx + 4.4, SHELF_Y, 0), "tw_terrace_chest", "tw_sprouts", 270)
		c.name = "TerraceChest"
		PC.fairy(self, Vector3(cx + 4.4, SHELF_Y + 0.2, -2.8))
		# three pillars (north row) and their stumps (middle row)
		for i in 3:
			var px: float = cx - 3.0 + i * 2.2
			var up: bool = Game.flag("tw_pz_p%d" % i)
			var p := Toon.solid_box(self, Vector3(1.6, STEP_YS[i], 1.6), STONE.lightened(0.1), Vector3(px, STEP_YS[i] * 0.5 - (0.0 if up else STEP_YS[i] - 0.05), -3.5))
			pillars.append(p)
			var idx := i
			var sw := PC.pound_switch(self, Vector3(px - 0.4, 0, 0.2), func(on: bool) -> void: _raise(idx, on), STONE.lightened(0.25))
			if up:
				sw.down = true
			for k in i + 1:
				Toon.ball(self, 0.12, Color("ffe04a"), Vector3(px - 0.4 - 0.25 * i + 0.5 * k, 0.05, 1.5), Vector3(1, 0.3, 1), false)
		# the Thirsty Sprout (south row)
		sprout = Sprout.new()
		sprout.terrace = self
		sprout.position = Vector3(cx - 3.4, 0, 3.6)
		add_child(sprout)
		var lps := [Vector3(cx - 1.6, STEP_YS[0], 3.8), Vector3(cx + 0.4, STEP_YS[1], 4.2), Vector3(cx + 2.0, STEP_YS[2], 3.2)]
		for lp in lps:
			var l := Toon.solid_box(self, Vector3(1.9, 0.3, 1.9), LEAF, lp - Vector3(0, 0.15, 0))
			leaves.append(l)
			l.visible = Game.flag("tw_pz_sprout")
			(l as CollisionObject3D).collision_layer = 1 if l.visible else 0
		if Game.flag("tw_pz_sprout"):
			sprout.grown_look()

	func _raise(i: int, on: bool) -> void:
		if not on or Game.flag("tw_pz_p%d" % i):
			return
		Game.set_flag("tw_pz_p%d" % i)
		var p: Node3D = pillars[i]
		var tw: Tween = p.create_tween()
		tw.tween_property(p, "position:y", float(STEP_YS[i]) * 0.5, 0.6).set_trans(Tween.TRANS_BACK)
		Fx.dust(p.global_position + Vector3(0, 0.3, 0), 8, Color("cdbb8a"), 0.5)
		Game.rumble(0.4, 0.4, 0.3)
		var n := 0
		for k in 3:
			if Game.flag("tw_pz_p%d" % k):
				n += 1
		Game.hud.toast("A stone pillar grinds up out of the floor! (%d/3)" % n if n < 3 else "All three pillars are up. Hop, hop, hop!", 2.5)

	func grow() -> void:
		if Game.flag("tw_pz_sprout"):
			return
		Game.set_flag("tw_pz_sprout")
		sprout.grown_look()
		Sfx.play("chest", 0.0, 3.0)
		for l in leaves:
			l.visible = true
			(l as CollisionObject3D).collision_layer = 1
			l.scale = Vector3(0.05, 1, 0.05)
			var tw: Tween = l.create_tween()
			tw.tween_property(l, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK)
		Game.hud.toast("GLUG GLUG... FWOOMP! The sprout shoots up into a leafy beanstalk!", 3.0)


class Sprout extends StaticBody3D:
	var terrace
	var drink := 0
	var head: Node3D
	var stalk: MeshInstance3D

	func _ready() -> void:
		collision_layer = 1
		Toon.cyl(self, 0.7, 0.8, 0.5, Color("6b4423"), Vector3(0, 0.25, 0))
		stalk = Toon.cyl(self, 0.12, 0.16, 1.0, Color("3d6b2c"), Vector3(0, 0.9, 0))
		head = Node3D.new()
		head.position = Vector3(0, 1.4, 0.2)
		head.rotation.x = 1.0   # droopy
		add_child(head)
		for sx in [-1.0, 1.0]:
			Toon.ball(head, 0.32, LEAF, Vector3(0.28 * sx, 0, 0), Vector3(1.2, 0.3, 0.7))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.8
		sh.height = 1.6
		cs.shape = sh
		cs.position.y = 0.8
		add_child(cs)

	func grown_look() -> void:
		head.rotation.x = 0.0
		stalk.scale = Vector3(2.0, SHELF_Y * 0.8, 2.0)
		stalk.position.y = SHELF_Y * 0.4
		head.position = Vector3(0, SHELF_Y * 0.8, 0)

	func on_water(_p) -> void:
		if Game.flag("tw_pz_sprout"):
			return
		drink += 1
		head.rotation.x = maxf(0.0, 1.0 - drink * 0.3)
		Fx.splash(global_position + Vector3(0, 1.2, 0))
		if drink >= 4:
			terrace.grow()

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if how == "sword" and not Game.flag("tw_pz_sprout"):
			Game.hud.toast("The sprout droops harder. It looks thirsty, not angry.", 2.5)
