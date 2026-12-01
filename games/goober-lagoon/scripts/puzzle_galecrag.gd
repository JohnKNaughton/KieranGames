extends RefCounted
## Galecrag optional room: THE GALE CHIMNEY. Over the landing's east wall
## (the little stair), across a bridge, a tall stone chimney stands on its own
## floating crag. A chest with a Gem Shard waits on the crow's nest at its top.
##
## No-tool route: wall-kick up between the two chimney walls (jump into a
##   wall, then jump again as you touch it). A rest ledge halfway up.
## Easier routes: the Claw Glove zips you straight up to the golden ring;
##   Spout's hover / rocket helps you up the shaft.
## A fairy flutters on the crow's nest. Falling just drops you back to the
## landing (the keep's updraft catch-all), so nothing can soft-lock.

const Toon = preload("res://scripts/toon.gd")
const Grapple = preload("res://scripts/grapple.gd")
const PC = preload("res://scripts/puzzle_common.gd")

const ROCK := Color("5a5f73")
const FLOOR := Color("9aa0b5")
const NEST_Y := 10.0


static func build(keep: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "PuzzleChimney"
	keep.add_child(root)
	PC.entry(keep, ROCK, FLOOR, [
		"A worn stair over the wall, and a sign scrawled by a very tired crow:",
		"\"THE GALE CHIMNEY. Treasure at the top. No ladder. Ladders are for QUITTERS.\"",
		"\"Tip: jump at a wall, and jump again the instant you touch it. Bounce, bounce, bounce!\"",
	])
	PC.annex_floor(keep, 12, 12, ROCK, FLOOR)
	var cx := PC.ANNEX_X
	# the chimney: two tall walls facing each other across a 3.4 m shaft
	for sz in [-1.0, 1.0]:
		Toon.solid_box(root, Vector3(6.0, 11.0, 1.0), ROCK.darkened(0.1), Vector3(cx, 5.5, sz * 2.2))
		for i in 4:
			Toon.box(root, Vector3(6.1, 0.12, 0.2), ROCK.lightened(0.2), Vector3(cx, 1.8 + i * 2.6, sz * 1.62), Vector3.ZERO, false)
	# a rest ledge halfway up (west end, south wall)
	Toon.solid_box(root, Vector3(2.0, 0.4, 0.9), FLOOR.darkened(0.1), Vector3(cx - 2.0, 5.2, 1.25))
	# crow's nest: a platform east of the shaft top
	Toon.solid_box(root, Vector3(4.4, 0.8, 5.4), FLOOR, Vector3(cx + 5.2, NEST_Y - 0.4, 0))
	Toon.solid_box(root, Vector3(0.4, 0.9, 5.4), ROCK, Vector3(cx + 7.2, NEST_Y + 0.45, 0))
	Toon.cyl(root, 0.35, 0.5, NEST_Y - 0.8, ROCK.darkened(0.2), Vector3(cx + 5.2, (NEST_Y - 0.8) * 0.5, 0))
	Toon.sign_label(root, "Gale Chimney", Vector3(cx, 12.2, 0), 64, Color("c9c0ff"))
	var c := PC.shard_chest(root, Vector3(cx + 5.6, NEST_Y, 0), "gk_chimney_chest", "gk_chimney", 270)
	c.name = "ChimneyChest"
	# the golden ring for the Claw Glove: high over the nest, in line with the shaft
	var r := Grapple.HookRing.new()
	r.position = Vector3(cx + 4.0, NEST_Y + 3.0, 0)
	r.land = Vector3(0, -2.6, 0)
	root.add_child(r)
	PC.fairy(root, Vector3(cx + 4.6, NEST_Y - 0.6, 1.6))
	return root
