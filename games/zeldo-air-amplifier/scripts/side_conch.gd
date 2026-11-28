extends RefCounted
## The Gale Conch (item "conch"): Grandpa Alder's shell, tuned by Old Moonbeam.
## {item} turns the wind to blow where the camera faces (Game.call_wind).
## Obtained from Old Moonbeam at night after two Wind Sigils: he sends Wren
## to fetch the shell from the Echo Grotto (side quest "conch").

const Toon = preload("res://scripts/toon.gd")

static var _cd_until := 0.0


## Unit XZ direction the camera looks along.
static func camera_dir() -> Vector2:
	var cam: Camera3D = Game.rig.cam if Game.rig and "cam" in Game.rig and Game.rig.cam else null
	var f := Vector3.FORWARD
	if cam:
		f = -cam.global_transform.basis.z
	elif Game.rig and "yaw" in Game.rig:
		f = Vector3(-sin(Game.rig.yaw), 0, -cos(Game.rig.yaw))
	var d := Vector2(f.x, f.z)
	return d.normalized() if d.length() > 0.01 else Vector2(0, -1)


static func use() -> void:
	if Game.now() < _cd_until:
		return
	_cd_until = Game.now() + 1.5
	var d := camera_dir()
	if Game.has_method("call_wind"):
		Game.call_wind(d)
	elif "wind_dir" in Game:
		Game.wind_dir = d
	Sfx.play("blip", 0.0, -4.0)
	Sfx.play("roll", 0.05, -2.0)
	var p = Game.player
	if p and is_instance_valid(p):
		_gust_fx(p.global_position + Vector3(0, 1.2, 0), Vector3(d.x, 0, d.y))
	if Game.hud:
		var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
		var a := fposmod(atan2(d.y, d.x), TAU)
		Game.hud.toast("You blow the Gale Conch. The wind turns %s!" % names[int(round(a / (TAU / 8.0))) % 8], 2.5)


## A ring of white streaks that whooshes off in the new wind direction.
static func _gust_fx(at: Vector3, dir: Vector3) -> void:
	var root: Node = Game.main if Game.main else null
	if root == null:
		return
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = at
	for i in 8:
		var a := i * TAU / 8.0
		var s := Toon.box(n, Vector3(0.08, 0.08, 1.4), Color(1, 1, 1), Vector3(cos(a) * 1.2, sin(a) * 0.6, sin(a) * 1.2), Vector3.ZERO, false)
		s.material_override = Toon.mat(Color(1, 1, 1), false, 1.0)
		s.transparency = 0.3
	n.look_at(at + dir, Vector3.UP)
	var tw := n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(n, "global_position", at + dir * 9.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector3(2.2, 2.2, 2.2), 0.7)
	tw.chain().tween_callback(n.queue_free)
