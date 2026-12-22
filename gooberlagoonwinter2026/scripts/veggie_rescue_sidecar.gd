extends Node3D
## Old Rudder's veggie sidecar (veggie rescue agent): a little round-bellied
## dinghy lashed to his side by two poles and a rope. It is a CHILD of the
## boat, so it rides every wave, hop, front flip and teleport with him, and
## the veggies sitting in it are children of its seats: they can't fall out.
## No collision at all (the boat's land probes, docking, the harpoon, co-op
## deck riders and the hop tests never see it). Visible only while at least
## one rescued veggie is sitting in it (veggie_rescue.gd shows / hides it).
## The veggies bounce happily on the swell, pop up on every hop and squash
## on landing (boat_jump.gd airborne / lands, boat.gd slam_cd).

const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")

const SIDE := Vector3(2.95, -0.02, -0.3)    # boat-local: beside his beam, a touch aft
const MAX_SEATS := 30

var boat                       # boat.gd
var seats: Node3D              # the veggies' parent
var t := 0.0
var _was_air := false
var _lands := 0
var _slam := 0.0
var _hop_cd := 2.0
var seated_peak := 0.0         # tests: farthest any seated veggie got from the sidecar
static var _mesh: ArrayMesh


func _ready() -> void:
	name = "VeggieSidecar"
	position = SIDE
	if _mesh == null:
		_mesh = _build_mesh()
	var mi := GM.place(self, _mesh, Vector3.ZERO, 0.0, true, 400.0)
	mi.name = "Hull"
	seats = Node3D.new()
	seats.name = "Seats"
	add_child(seats)
	visible = false
	if boat != null and boat.get("hop") != null:
		_lands = int(boat.hop.lands)


## Seat i (local to `seats`): rows of three on the floor, then a happy pile.
static func seat(i: int) -> Vector3:
	i = clampi(i, 0, MAX_SEATS - 1)
	if i < 15:
		return Vector3(-0.44 + 0.44 * (i % 3), 0.18, 1.0 - 0.5 * float(i / 3))
	if i < 25:
		var j := i - 15
		return Vector3(-0.22 + 0.44 * (j % 2), 0.62, 0.85 - 0.42 * float(j / 2))
	var k := i - 25
	if k < 4:
		return Vector3(0.0, 1.05, 0.6 - 0.4 * k)
	return Vector3(0.0, 1.45, 0.0)


func count() -> int:
	return seats.get_child_count()


func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	# its own little bob on top of Old Rudder's
	position = SIDE + Vector3(0, sin(t * 1.6) * 0.04, 0)
	rotation.z = sin(t * 1.25) * 0.035
	rotation.x = sin(t * 0.9 + 1.0) * 0.025
	var kids := seats.get_children()
	if kids.is_empty() or boat == null:
		return
	var hop = boat.get("hop")
	if hop != null:
		var air: bool = hop.airborne
		if air and not _was_air:
			for b in kids:
				b.kick(randf_range(3.5, 5.0))     # wheee
				if b.has_method("cheer"):
					b.cheer()
		_was_air = air
		if int(hop.lands) != _lands:
			_lands = int(hop.lands)
			for b in kids:
				b.kick(randf_range(2.5, 4.0) + 1.5 * float(hop.last_chain))   # boing!
	var sc: float = float(boat.get("slam_cd")) if boat.get("slam_cd") != null else 0.0
	if sc > _slam + 0.3:
		for b in kids:
			b.kick(randf_range(1.6, 2.6))      # hit a wave
	_slam = sc
	_hop_cd -= delta
	if _hop_cd <= 0.0:
		_hop_cd = randf_range(0.6, 1.6)
		var lucky = kids.pick_random()
		lucky.kick(randf_range(2.0, 3.2))
	for b in kids:
		seated_peak = maxf(seated_peak, (b as Node3D).global_position.distance_to(global_position))


static func _build_mesh() -> ArrayMesh:
	var b := GM.begin()
	var hull := Color("3fa7c9")
	var trim := Color("fbf6ea")
	var wood := Color("a8743f")
	var dark := Color("6b4423")
	# round-bellied hull: a squashed ball cut by the gunwale, with a rim
	GM.add(b, Toon.sphere_mesh(1.0, -1.0, 16, 8), GM.xf(Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.78, 0.5, 1.55)), hull)
	GM.add(b, Toon.torus_mesh(0.68, 0.84), GM.xf(Vector3(0, 0.38, 0), Vector3.ZERO, Vector3(0.95, 1.0, 1.85)), trim)
	GM.add(b, Toon.box_mesh(Vector3(1.2, 0.08, 2.4)), GM.xf(Vector3(0, 0.12, 0)), wood)       # floorboards
	# a little carrot figurehead on the bow, and a stern flag
	GM.add(b, Toon.cyl_mesh(0.0, 0.13, 0.55, 8), GM.xf(Vector3(0, 0.55, 1.55), Vector3(70, 0, 0)), Color("f28a1e"))
	GM.add(b, Toon.sphere_mesh(0.1, 0.25, 6, 3), GM.xf(Vector3(0, 0.66, 1.3)), Color("4fa83d"))
	GM.add(b, Toon.cyl_mesh(0.025, 0.025, 1.2, 5), GM.xf(Vector3(0.0, 0.95, -1.45)), dark)
	GM.add(b, Toon.box_mesh(Vector3(0.03, 0.34, 0.5)), GM.xf(Vector3(0.0, 1.38, -1.72)), Color("6cc04a"))
	# two lashing poles over to Old Rudder's gunwale, plus a bow rope
	for z in [0.75, -0.85]:
		GM.add(b, Toon.cyl_mesh(0.07, 0.07, 1.9, 6), GM.xf(Vector3(-1.25, 0.62, z), Vector3(0, 0, 90)), wood)
		GM.add(b, Toon.torus_mesh(0.05, 0.11), GM.xf(Vector3(-0.7, 0.62, z), Vector3(0, 0, 90)), Color("e8d6a0"))
		GM.add(b, Toon.torus_mesh(0.05, 0.11), GM.xf(Vector3(-1.85, 0.62, z), Vector3(0, 0, 90)), Color("e8d6a0"))
	GM.add(b, Toon.cyl_mesh(0.03, 0.03, 2.1, 5), GM.xf(Vector3(-0.95, 0.5, 1.55), Vector3(0, 30, 90)), Color("e8d6a0"))
	return GM.commit(b)
