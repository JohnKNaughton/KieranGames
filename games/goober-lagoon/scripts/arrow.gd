extends Node3D
## A flying arrow. Raycasts each step; hits anything with on_hit().

const Toon = preload("res://scripts/toon.gd")

var vel := Vector3.ZERO
var life := 5.0
var stuck := false
var exclude: Array = []


func launch(p: Vector3, v: Vector3, excl: Array = []) -> void:
	global_position = p
	vel = v
	exclude = excl
	Toon.box(self, Vector3(0.05, 0.05, 0.9), Color("c49a63"), Vector3.ZERO, Vector3.ZERO, false)
	Toon.box(self, Vector3(0.1, 0.1, 0.16), Color("8a8f99"), Vector3(0, 0, -0.5), Vector3(0, 0, 45), false)
	Toon.box(self, Vector3(0.02, 0.16, 0.18), Color("f28a1e"), Vector3(0, 0, 0.4), Vector3.ZERO, false)
	_face()


func _face() -> void:
	if vel.length() > 0.1 and absf(vel.normalized().y) < 0.99:
		look_at(global_position + vel, Vector3.UP)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if stuck:
		return
	vel.y -= 7.0 * delta
	var np := global_position + vel * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, np, 1 | 4)
	q.collide_with_areas = true
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var c: Object = hit.collider
		global_position = hit.position
		if c and c.has_method("on_hit"):
			c.on_hit(2, global_position - vel.normalized(), "arrow")
			if c is Node and c.is_in_group("enemy"):
				preload("res://scripts/fx.gd").hitstop(0.035)
		stuck = true
		life = 2.5
		return
	if np.y < Game.WATER_Y - 0.1:
		queue_free()
		return
	global_position = np
	_face()
