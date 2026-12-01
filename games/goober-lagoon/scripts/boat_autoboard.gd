extends Node
## Jumping onto Old Rudder's hull boards him automatically, as if Wren had
## pressed interact. Spawned by boat.gd as a child of the boat.

# Hull footprint in boat-local space (boat_model.gd: ~8.4 m long, ~3.3 m wide).
const HALF_W := 1.65
const HALF_L := 4.3
const MIN_Y := -0.6
const MAX_Y := 2.6

var boat: Node3D
var _cd := 0.0


func _physics_process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0 or boat == null or not is_instance_valid(boat):
		return
	if not boat.unlocked or boat.occupied:
		return
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	if p.in_boat or p.riding != null or p.is_climbing or not Game.can_act():
		return
	# Only a jump/fall onto the hull counts (the boat has no deck collider, so she
	# would drop straight through it). Standing on a dock next to the boat, or
	# being set ashore by "Go ashore", never boards.
	if p.is_on_floor() or p.swimming or p.velocity.y > 0.5:
		return
	var lp: Vector3 = boat.to_local(p.global_position)
	if absf(lp.x) > HALF_W or absf(lp.z) > HALF_L or lp.y < MIN_Y or lp.y > MAX_Y:
		return
	_cd = 1.0
	boat.board()
