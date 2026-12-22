extends Node3D
## Bombs out in the world, no Bomb Bag needed. world_islands.gd adds this once
## the sea is built; it waits for physics, then plants:
##   - a bomb flower (props.gd BombFlower: {interact} picks a lit bulb, throw
##     it like a bomb) next to every overworld cracked rock and the Hollow
##     Crag's humming wall, so bomb secrets are open from the start;
##   - a bomb flower on every small island's beach;
##   - a patch of bomb flowers and a few Powder Kegs at Windmere's harbour.
## Powder Kegs (PowderKeg below): pick one up ({interact}) and throw it for a
## big blast, or hit it (sword, arrow, cannonball) to light its fuse.
## The Bomb Bag (Thornwood) still matters: it lets Wren CARRY and store bombs.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const BombScript = preload("res://scripts/bomb.gd")

var world
var flowers: Array = []
var kegs: Array = []


func setup(w) -> void:
	world = w


func _ready() -> void:
	for i in 3:
		if not is_inside_tree():   # the world reloaded while we waited
			return
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	_plant()


func _plant() -> void:
	if world == null:
		return
	# 1) beside every overworld cracked rock (Rook's stash, Lantern Rock, Frostbite)
	for r in _collect(Game.main, func(x): return x is PropsScript.CrackedRock and x.global_position.y < 60.0):
		var n := r as Node3D
		_flower_at(n.to_global(Vector3(3.6, 0, 3.4)), n.global_position.y)
	# 2) the Whispering Cave wall inside the Hollow Crag
	var wm = world.get("windmere")
	var side = wm.get("side") if wm else null
	if side and "landmarks" in side:
		var cw = side.landmarks.get("CaveWall")
		if cw and is_instance_valid(cw):
			_flower_at((cw as Node3D).global_position + Vector3(-4.0, 0, 2.2), (cw as Node3D).global_position.y)
	# 3) one on every small island's beach
	var isles: Array = world.get("isle_nodes") if world.get("isle_nodes") != null else []
	for e in isles:
		var node: Node3D = e[1]
		var rad: float = float(e[2])
		for k in 6:
			var a := 0.7 + k * 1.05
			var p := node.global_position + Vector3(cos(a), 0, sin(a)) * (rad - 7.5)
			if _flower_ray(p):
				break
	# 4) Windmere's harbour: a flower patch by the fish market + kegs at the naval yard
	if wm:
		for off in [Vector3(-70, 0, -30), Vector3(-72.5, 0, -31.5), Vector3(-68, 0, -32)]:
			_flower_ray((wm as Node3D).to_global(off))
		for off in [Vector3(-104.5, 0, 33.5), Vector3(-103.2, 0, 35.0)]:
			var hp = _ground((wm as Node3D).to_global(off))
			if hp != null:
				kegs.append(keg(Game.main, hp))


func _collect(root: Node, pred: Callable) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if pred.call(n):
			out.append(n)
		for c in n.get_children():
			stack.append(c)
	return out


func _flower_at(p: Vector3, y: float) -> void:
	var g = _ground(Vector3(p.x, y, p.z), y + 4.0)
	var f = PropsScript.bomb_flower(Game.main, Vector3.ZERO)
	f.global_position = g if g != null else Vector3(p.x, y, p.z)
	f.regrow = 5.0
	flowers.append(f)


func _flower_ray(p: Vector3) -> bool:
	var g = _ground(p)
	if g == null:
		return false
	var f = PropsScript.bomb_flower(Game.main, Vector3.ZERO)
	f.global_position = g
	f.regrow = 5.0
	flowers.append(f)
	return true


## Ground under `p` (flat-ish, above the sea), or null.
func _ground(p: Vector3, from_y: float = 40.0):
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, from_y, p.z), Vector3(p.x, -4.0, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.75 or hit.position.y < 0.6:
		return null
	return hit.position


static func keg(parent: Node, pos: Vector3) -> PowderKeg:
	var k := PowderKeg.new()
	parent.add_child(k)
	k.global_position = pos
	k.home = pos
	return k


## A cheerful red powder keg. Pick it up to throw it (a big bomb), or whack it
## to light it where it stands. It comes back a while after it goes off.
class PowderKeg extends StaticBody3D:
	var interact_radius := 2.2
	var home := Vector3.ZERO
	var lit := -1.0
	var gone := 0.0
	var model: Node3D
	var spark: MeshInstance3D
	var cs: CollisionShape3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("interactable")
		model = Node3D.new()
		add_child(model)
		var red := Color("c8324a")
		Toon.cyl(model, 0.42, 0.42, 0.9, red, Vector3(0, 0.45, 0), Vector3.ZERO, true, 14)
		Toon.cyl(model, 0.46, 0.46, 0.08, Color("6b4423"), Vector3(0, 0.2, 0), Vector3.ZERO, false, 14)
		Toon.cyl(model, 0.46, 0.46, 0.08, Color("6b4423"), Vector3(0, 0.72, 0), Vector3.ZERO, false, 14)
		Toon.cyl(model, 0.36, 0.36, 0.04, Color("e8d9b0"), Vector3(0, 0.91, 0), Vector3.ZERO, false, 14)
		# a white star on the side and a little fuse on top
		Toon.ball(model, 0.13, Color("fff7e0"), Vector3(0, 0.48, 0.4), Vector3(1, 1, 0.3), false)
		Toon.cyl(model, 0.025, 0.025, 0.25, Color("c49a63"), Vector3(0.08, 1.04, 0), Vector3(0, 0, -20), false)
		spark = Toon.ball(model, 0.08, Color("ffd23f"), Vector3(0.12, 1.17, 0), Vector3.ONE, false)
		spark.material_override = Toon.mat(Color("ffd23f"), false, 3.0)
		spark.visible = false
		cs = CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.45
		sh.height = 0.95
		cs.shape = sh
		cs.position.y = 0.47
		add_child(cs)

	func get_prompt() -> String:
		return "Pick up the powder keg"

	func can_interact() -> bool:
		return gone <= 0.0 and lit < 0.0 and BombScript.held() == null

	func interact() -> void:
		if not can_interact():
			return
		var b = BombScript.spawn(global_position + Vector3(0, 1.0, 0), Vector3.ZERO, 4.0, true)
		b.hold()
		Sfx.play("keg_lift", 0.06, -2.0)
		Sfx.play("fuse_light", 0.08, -3.0)
		_vanish()
		if not Game.flag("keg_hint"):
			Game.set_flag("keg_hint")
			Game.hud.toast(Game.fmt("A powder keg! {interact} or {item} to throw it. Big BOOM, so throw it FAR."), 4.0)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if gone > 0.0:
			return
		if how == "bomb":
			lit = 0.15
		elif lit < 0.0:
			lit = 1.8
			spark.visible = true
			Sfx.play("fuse_light", 0.08, -4.0)
			Sfx.play("bomb_fuse", 0.05)

	func _vanish() -> void:
		gone = 45.0
		model.visible = false
		cs.disabled = true

	func _process(delta: float) -> void:
		t += delta
		if gone > 0.0:
			gone -= delta
			if gone <= 0.0:
				model.visible = true
				cs.disabled = false
				model.scale = Vector3.ONE * 0.2
			return
		model.scale = model.scale.lerp(Vector3.ONE, 1.0 - exp(-6.0 * delta))
		if lit >= 0.0:
			lit -= delta
			spark.visible = int(t * 16.0) % 2 == 0
			model.scale = Vector3.ONE * (1.0 + sin(t * 30.0) * 0.06)
			if lit <= 0.0:
				lit = -1.0
				spark.visible = false
				_vanish()
				BombScript.blast(global_position + Vector3(0, 0.5, 0), 5.0, 8, true)
