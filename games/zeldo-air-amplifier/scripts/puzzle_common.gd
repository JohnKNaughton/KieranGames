extends RefCounted
## Shared bits for the optional Keep puzzle annexes (puzzle_galecrag.gd,
## puzzle_thornwood.gd, puzzle_embermaw.gd): the stair over the landing's east
## wall, the bridge out to the annex, ground-pound switches and a chest that
## holds a Gem Shard.
##
## Every annex hangs off the EAST wall of its Keep's landing room (R0, the
## 16x16 room at local z = 0, inner wall face at x = 7). It never touches the
## critical path: it's all extra treasure.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")
const Story = preload("res://scripts/story.gd")

const ANNEX_X := 22.0       # annex room centre (keep-local x); z = 0


## A two-step stair inside the landing against the east wall, a matching step
## outside, and a bridge (top y = 0) out to the annex at x = ANNEX_X - 6.
## The rail is 2.2-2.4 m tall: from the 1.2 m step a plain jump clears it.
static func entry(keep: Node3D, rock: Color, floor_col: Color, plaque: Array) -> void:
	var z := 0.5
	Toon.solid_box(keep, Vector3(1.0, 0.6, 2.4), floor_col.darkened(0.15), Vector3(5.5, 0.3, z))
	Toon.solid_box(keep, Vector3(1.0, 1.2, 2.4), floor_col.darkened(0.25), Vector3(6.5, 0.6, z))
	Toon.solid_box(keep, Vector3(1.0, 1.2, 2.4), floor_col.darkened(0.25), Vector3(8.5, 0.6, z))
	Toon.solid_box(keep, Vector3(1.0, 0.6, 2.4), floor_col.darkened(0.15), Vector3(9.5, 0.3, z))
	# bridge from the wall out to the annex (x 8 .. ANNEX_X - 6)
	var x1 := ANNEX_X - 6.0
	var len := x1 - 8.0
	Toon.solid_box(keep, Vector3(len + 0.6, 1.2, 4.0), floor_col, Vector3(8.0 + len * 0.5, -0.6, z))
	for sz in [-1.0, 1.0]:
		Toon.solid_box(keep, Vector3(len + 0.6, 1.0, 0.4), rock, Vector3(8.0 + len * 0.5, 0.5, z + sz * 2.2))
	PropsScript.signpost(keep, Vector3(5.4, 0, -1.6), "Side Passage", plaque, 270)


## A floor slab for the annex (top y = 0), low rails with a gap on the west.
static func annex_floor(keep: Node3D, w: float, d: float, rock: Color, floor_col: Color) -> void:
	var cx := ANNEX_X
	Toon.solid_box(keep, Vector3(w, 2, d), floor_col, Vector3(cx, -1, 0))
	Toon.cyl(keep, minf(w, d) * 0.5, 1.0, 10.0, rock.darkened(0.15), Vector3(cx, -7.0, 0), Vector3.ZERO, true, 9)
	var hw := w * 0.5
	var hd := d * 0.5
	for sz in [-1.0, 1.0]:
		Toon.solid_box(keep, Vector3(w, 1.0, 0.6), rock, Vector3(cx, 0.5, sz * (hd - 0.3)))
	Toon.solid_box(keep, Vector3(0.6, 1.0, d), rock, Vector3(cx + hw - 0.3, 0.5, 0))
	var seg := (d - 4.6) * 0.5
	for sz in [-1.0, 1.0]:
		Toon.solid_box(keep, Vector3(0.6, 1.0, seg), rock, Vector3(cx - hw + 0.3, 0.5, sz * (2.3 + seg * 0.5)))


## A chest whose treasure is a Gem Shard (Story.give_shard).
static func shard_chest(parent: Node, pos: Vector3, chest_id: String, shard: String, rot_y: float = 0.0) -> ShardChest:
	var c := ShardChest.new()
	c.id = chest_id
	c.shard = shard
	c.reward = {}
	c.position = pos
	c.rotation_degrees.y = rot_y
	parent.add_child(c)
	return c


class ShardChest extends PropsScript.Chest:
	var shard := ""

	func interact() -> void:
		await super.interact()
		await Story.give_shard(shard)


## A stone stump with a carved fist. Ground-pound it (a bomb works too) to
## press it. `timed` > 0: it pops back up after that many seconds (so it can
## be pressed again: no soft-locks). `callback(on: bool)`.
static func pound_switch(parent: Node, pos: Vector3, callback: Callable, col: Color, timed: float = 0.0) -> PoundSwitch:
	var s := PoundSwitch.new()
	s.callback = callback
	s.col = col
	s.timed = timed
	s.position = pos
	parent.add_child(s)
	return s


class PoundSwitch extends StaticBody3D:
	var callback: Callable
	var col := Color("8a8a8a")
	var timed := 0.0
	var down := false
	var t := 0.0
	var cap: Node3D
	var glyph: MeshInstance3D
	var hint_t := -10.0

	func _ready() -> void:
		add_to_group("pound_switch")
		collision_layer = 1
		Toon.cyl(self, 0.95, 1.05, 0.3, col.darkened(0.35), Vector3(0, 0.15, 0))
		cap = Node3D.new()
		add_child(cap)
		Toon.cyl(cap, 0.75, 0.8, 0.35, col, Vector3(0, 0.45, 0))
		glyph = Toon.box(cap, Vector3(0.5, 0.06, 0.18), Color("ffe04a"), Vector3(0, 0.64, 0), Vector3.ZERO, false)
		glyph.material_override = Toon.mat(Color("ffe04a"), false, 1.4)
		var g2 := Toon.box(cap, Vector3(0.18, 0.06, 0.5), Color("ffe04a"), Vector3(0, 0.64, 0), Vector3.ZERO, false)
		g2.material_override = glyph.material_override
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.9
		sh.height = 0.6
		cs.shape = sh
		cs.position.y = 0.3
		add_child(cs)

	func _process(delta: float) -> void:
		cap.position.y = lerpf(cap.position.y, -0.28 if down else 0.0, 1.0 - exp(-14.0 * delta))
		if down and timed > 0.0:
			t -= delta
			if t < 2.0:
				glyph.visible = int(t * 8.0) % 2 == 0
			if t <= 0.0:
				down = false
				glyph.visible = true
				Sfx.play("blip", 0.0, -4.0)
				if callback.is_valid():
					callback.call(false)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if how == "pound" or how == "bomb":
			press()
		elif not down and Game.now() - hint_t > 3.0:
			hint_t = Game.now()
			Sfx.play("blip")
			Game.hud.toast("The stump doesn't budge. It needs a BIG thump from above. (Jump, then %s in the air!)" % Game.btn("crouch"), 3.0)

	func press() -> void:
		if down:
			if timed > 0.0:
				t = timed
				glyph.visible = true
				if callback.is_valid():
					callback.call(true)
			return
		down = true
		t = timed
		Sfx.play("chest", 0.0, -3.0)
		Fx.dust(global_position + Vector3(0, 0.4, 0), 6, Color("efe3c8"), 0.4)
		if callback.is_valid():
			callback.call(true)


## A fairy at a local position (combat_fx.Fairy remembers its spawn spot in
## _ready, so the position is set before it joins the tree).
static func fairy(parent: Node3D, local_pos: Vector3) -> Node3D:
	var f = preload("res://scripts/combat_fx.gd").Fairy.new()
	f.position = local_pos
	parent.add_child(f)
	return f
