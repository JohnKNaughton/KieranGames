extends RefCounted
## Embermaw optional room: THE CINDER VAULT. Over the landing's east wall (the
## little stair) and across a bridge, a 6 m channel of lava cuts the vault in
## two. A chest with a Gem Shard waits on the far island.
##
## No-tool route: ground-pound the stone stump at the near edge (jump, then
##   crouch in the air): two basalt stepping stones rise out of the lava for
##   9 seconds. Hop across. A second stump on the island brings them back up
##   for the trip home. (Experts: a running long jump clears it outright.)
## Easier routes: the Rime Rod freezes ice slabs on the lava; Spout cools it
##   into a brief crust.
## Falling in just burns you back to the landing (keep.burn), and the stumps
## reset, so nothing can soft-lock.

const Toon = preload("res://scripts/toon.gd")
const PC = preload("res://scripts/puzzle_common.gd")
const Fx = preload("res://scripts/fx.gd")
const IceRod = preload("res://scripts/icerod.gd")

const ROCK := Color("4a3634")
const FLOOR := Color("8a6a5a")
const LAVA := Color("ff6a1f")
const LAVA2 := Color("ffc23a")
const STONE_T := 9.0


static func build(keep: Node3D) -> Node3D:
	var root := Vault.new()
	root.name = "PuzzleVault"
	root.keep = keep
	keep.add_child(root)
	PC.entry(keep, ROCK, FLOOR, [
		"A scorched stair over the wall. A plaque, half melted:",
		"\"THE CINDER VAULT. The wind-smiths kept their best work across the lava. Naturally.\"",
		"\"Thump the stump (jump, then %s in mid-air) and the old stepping stones rise. They are LAZY stones. They sink again.\"" % Game.btn("crouch"),
	])
	root.build()
	return root


class Vault extends Node3D:
	var keep: Node3D
	var stones: Array = []
	var switches: Array = []
	var up := false

	func build() -> void:
		var x0 := PC.ANNEX_X - 6.0      # west edge (meets the bridge)
		var lava_x0 := x0 + 4.0
		var lava_x1 := lava_x0 + 6.0
		var x1 := lava_x1 + 6.0
		var d := 11.0
		# near floor, island, and the pit walls / bottom
		Toon.solid_box(self, Vector3(4.0, 2, d), FLOOR, Vector3(x0 + 2.0, -1, 0))
		Toon.solid_box(self, Vector3(6.0, 2, d), FLOOR, Vector3(lava_x1 + 3.0, -1, 0))
		Toon.solid_box(self, Vector3(6.0, 1.0, d), ROCK.darkened(0.3), Vector3(lava_x0 + 3.0, -2.9, 0))
		Toon.cyl(self, 7.0, 1.0, 10.0, ROCK.darkened(0.15), Vector3((x0 + x1) * 0.5, -7.5, 0), Vector3.ZERO, true, 9)
		for sz in [-1.0, 1.0]:
			Toon.solid_box(self, Vector3(x1 - x0, 1.0, 0.6), ROCK, Vector3((x0 + x1) * 0.5, 0.5, sz * (d * 0.5 - 0.3)))
		Toon.solid_box(self, Vector3(0.6, 1.0, d), ROCK, Vector3(x1 - 0.3, 0.5, 0))
		var seg := (d - 4.6) * 0.5
		for sz in [-1.0, 1.0]:
			Toon.solid_box(self, Vector3(0.6, 1.0, seg), ROCK, Vector3(x0 + 0.3, 0.5, sz * (2.3 + seg * 0.5)))
		var pool := Pit.new()
		pool.keep = keep
		pool.size = Vector2(6.0, d - 1.2)
		pool.position = Vector3(lava_x0 + 3.0, 0, 0)
		add_child(pool)
		# basalt stepping stones (sunk until a stump is thumped)
		for i in 2:
			var s := Toon.solid_box(self, Vector3(1.7, 2.0, 1.7), ROCK.lightened(0.15), Vector3(lava_x0 + 1.5 + i * 3.0, -3.2, 0.4))
			stones.append(s)
		switches.append(PC.pound_switch(self, Vector3(x0 + 2.2, 0, -3.0), _on_switch, ROCK.lightened(0.3), STONE_T))
		switches.append(PC.pound_switch(self, Vector3(lava_x1 + 1.6, 0, -3.0), _on_switch, ROCK.lightened(0.3), STONE_T))
		# the treasure
		Toon.sign_label(self, "Cinder Vault", Vector3(lava_x1 + 3.0, 5.0, 0), 64, Color("ffb38a"))
		for sz in [-1.0, 1.0]:
			Toon.solid_box(self, Vector3(0.9, 3.6, 0.9), ROCK.darkened(0.2), Vector3(lava_x1 + 4.0, 1.8, sz * 1.8))
			var fl := Toon.ball(self, 0.35, LAVA2, Vector3(lava_x1 + 4.0, 3.9, sz * 1.8), Vector3(1, 1.4, 1))
			fl.material_override = Toon.mat(LAVA2, false, 2.2)
		var c := PC.shard_chest(self, Vector3(lava_x1 + 3.6, 0, 0), "em_vault_chest", "em_vault", 270)
		c.name = "VaultChest"
		PC.fairy(self, Vector3(lava_x1 + 2.2, 0.2, 3.2))

	func _on_switch(on: bool) -> void:
		if on:
			# pressing either stump keeps both in sync
			for sw in switches:
				if not sw.down:
					sw.down = true
				sw.t = STONE_T
			if not up:
				up = true
				Game.hud.toast("Basalt stones grind up out of the lava! They won't stay up long...", 2.5)
				Game.rumble(0.4, 0.4, 0.3)
			for s in stones:
				var tw: Tween = (s as Node3D).create_tween()
				tw.tween_property(s, "position:y", -1.0, 0.45).set_trans(Tween.TRANS_BACK)
		elif up:
			up = false
			for sw in switches:
				sw.down = false
				sw.glyph.visible = true
			for s in stones:
				var tw: Tween = (s as Node3D).create_tween()
				tw.tween_property(s, "position:y", -3.2, 0.8)
			Sfx.play("splash", 0.1, -6.0)


## Lava in the channel: touching it burns you back to the landing; the Rime
## Rod freezes slabs on it and Spout crusts it (group "frostable_lava").
class Pit extends StaticBody3D:
	var keep: Node3D
	var size := Vector2(6, 10)
	var surface: MeshInstance3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("frostable_lava")
		collision_layer = 32
		collision_mask = 0
		surface = Toon.box(self, Vector3(size.x, 0.2, size.y), LAVA, Vector3(0, -1.3, 0), Vector3.ZERO, false)
		surface.material_override = Toon.mat(LAVA, false, 2.0)
		for i in 4:
			var b := Toon.ball(self, randf_range(0.3, 0.6), LAVA2, Vector3(randf_range(-size.x, size.x) * 0.4, -1.2, randf_range(-size.y, size.y) * 0.4), Vector3(1, 0.4, 1), false)
			b.material_override = Toon.mat(LAVA2, false, 2.4)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(size.x, 0.4, size.y)
		cs.shape = sh
		cs.position.y = -1.2
		add_child(cs)
		var kill := Area3D.new()
		kill.collision_layer = 0
		kill.collision_mask = 2
		var kcs := CollisionShape3D.new()
		var ksh := BoxShape3D.new()
		ksh.size = Vector3(size.x, 1.2, size.y)
		kcs.shape = ksh
		kcs.position.y = -1.8
		kill.add_child(kcs)
		add_child(kill)
		kill.body_entered.connect(func(b): keep.burn(b))

	func _process(delta: float) -> void:
		t += delta
		surface.position.y = -1.3 + sin(t * 1.5) * 0.04

	func on_frost(point: Vector3, _dir: Vector3) -> void:
		var lp := to_local(point)
		var hx := size.x * 0.5 - 1.2
		var hz := size.y * 0.5 - 0.2
		lp = Vector3(clampf(lp.x, -hx, hx), 0.0, clampf(lp.z, -hz, hz))
		var s := IceRod.IceSlab.new()
		s.position = lp
		add_child(s)
		Sfx.play("splash", 0.1, -2.0)
		Fx.dust(to_global(lp), 4, Color("e8e0dc"), 0.6)
