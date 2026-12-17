extends "res://scripts/bs_play_base.gd"
## BIOSLOP PLAYGROUND wind gust / updraft (PLAYGROUND). Inside `rect` (world XY) heroes on
## foot (not held by a gizmo) are pushed: force.x drifts them sideways (m/s, collides with
## walls), force.y lifts (m/s^2; anything over ~36 beats gravity: an updraft you can ride,
## capped at `max_up` m/s). `gust` > 0 pulses it on/off every `gust` seconds (with a
## 0.6 s warning flutter). Visible streaks show where and which way it blows.
## Node position = (0, 0, 0); rect is absolute.

var rect := Rect2(0, 0, 4, 8)
var force := Vector2(0, 50)
var max_up := 9.0
var gust := 0.0
var on := true
var pushed := 0                # (tests) hero-frames pushed

var _clock := 0.0
var _streaks: Array = []       # [MeshInstance3D, t]
var _fan: Node3D
var _in := {}                  # hero id -> true while inside (AUDIO: updraft whoosh on entry)


func _ready() -> void:
	process_physics_priority = 10
	add_to_group("bs_gizmo")
	_build()


func _physics_process(delta: float) -> void:
	_clock += delta
	var amp := 1.0
	if gust > 0.0:
		var ph := fposmod(_clock, gust * 2.0)
		on = ph < gust
		amp = 1.0 if on else (0.15 if ph > gust * 2.0 - 0.6 else 0.0)
	_animate(delta, amp)
	if not on:
		_in.clear()
		loop_sfx("wind_loop", false)
		return
	var any := false
	for p in heroes():
		if busy(p):
			_in.erase(p.get_instance_id())
			continue
		var p3 := p as Node3D
		var c := Vector2(p3.global_position.x, p3.global_position.y + 0.9)
		if not rect.has_point(c):
			_in.erase(p.get_instance_id())
			continue
		any = true
		if not _in.has(p.get_instance_id()):
			_in[p.get_instance_id()] = true
			sfx("updraft", p3.global_position)
		pushed += 1
		if force.y != 0.0:
			var v: Vector3 = p.get("velocity")
			v.y = minf(v.y + force.y * delta, max_up) if force.y > 0.0 else maxf(v.y + force.y * delta, -20.0)
			if force.y > 0.0 and bool(p.get("on_ground")) and v.y < 3.0:
				v.y = 3.0   # lift off the floor
				p.set("plat", null)
			p.set("velocity", v)
		if force.x != 0.0 and p is CharacterBody3D:
			(p as CharacterBody3D).move_and_collide(Vector3(force.x * delta, 0, 0))
	loop_sfx("wind_loop", any, Vector3(rect.get_center().x, rect.get_center().y, 0), -4.0)


func _animate(delta: float, amp: float) -> void:
	if _fan != null:
		_fan.rotation.z += delta * 14.0 * amp
	var d := force.normalized()
	var span := absf(rect.size.y) if absf(d.y) > absf(d.x) else absf(rect.size.x)
	for s in _streaks:
		var mi := s[0] as MeshInstance3D
		s[1] = float(s[1]) + delta * (6.0 + force.length() * 0.08)
		var t := fposmod(float(s[1]), span + 2.0) - 1.0
		var base: Vector2 = s[2]
		var p := base + d * t
		mi.position = Vector3(p.x, p.y, mi.position.z)
		mi.visible = amp > 0.0 and rect.grow(0.5).has_point(p)
		mi.scale = Vector3.ONE * (0.4 + 0.6 * amp)


func _build() -> void:
	var d := force.normalized()
	if d.length() < 0.01:
		d = Vector2.UP
	var n := int(clampf(rect.size.x * rect.size.y / 5.0, 5.0, 16.0))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.75)
	var mesh := BoxMesh.new()
	var along := Vector3(d.x, d.y, 0)
	mesh.size = Vector3(0.09, 1.6, 0.09)
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.z = atan2(-along.x, along.y)
		mi.position.z = randf_range(-1.2, 0.9)
		add_child(mi)
		# start points spread across the side the wind comes from
		var base := Vector2.ZERO
		if absf(d.y) > absf(d.x):
			base = Vector2(rect.position.x + randf() * rect.size.x, rect.position.y if d.y > 0 else rect.end.y)
		else:
			base = Vector2(rect.position.x if d.x > 0 else rect.end.x, rect.position.y + randf() * rect.size.y)
		_streaks.append([mi, randf() * 20.0, base])
	# a fan at the source
	_fan = Node3D.new()
	var src := Vector2(rect.get_center().x, rect.position.y) if absf(d.y) > absf(d.x) and d.y > 0 else (Vector2(rect.position.x, rect.get_center().y) if d.x > 0 else Vector2(rect.end.x, rect.get_center().y))
	_fan.position = Vector3(src.x, src.y + (0.2 if d.y > 0 and absf(d.y) > absf(d.x) else 0.0), -1.4)
	add_child(_fan)
	var fb := mb()
	for k in 4:
		mbox(fb, Vector3(0.35, 1.3, 0.08), Vector3(0, 0.6, 0).rotated(Vector3.BACK, k * PI * 0.5), Color(0.8, 0.82, 0.88), Vector3(0, 0, k * 90.0))
	mball(fb, 0.25, Vector3.ZERO, col("accent", Color("ff7a5a")))
	commit(fb, _fan)
	if absf(d.y) > absf(d.x) and d.y > 0:
		_fan.rotation.x = -PI * 0.5   # floor fan blowing up
		var gb := mb()
		mbox(gb, Vector3(minf(rect.size.x, 3.2), 0.3, 1.6), Vector3(src.x, src.y + 0.12, -0.3), Color(0.35, 0.36, 0.42))
		commit(gb, self)
	else:
		_fan.rotation.y = PI * 0.5 * signf(d.x)
