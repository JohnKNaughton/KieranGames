extends "res://scripts/bs_play_base.gd"
## BIOSLOP PLAYGROUND zip line (PLAYGROUND). A cable from `a` to `b` (world XY); you ride
## it downhill (whichever end is higher is the top). Jump into the cable (hands near it)
## to grab a trolley; you speed up as you slide, and can SHOOT the whole way (12-way aim).
## ✕ lets go with a hop; at the bottom end you're let go with your speed + a small hop.
## Each hero rides on their own trolley; 4 at once is fine.
## Node position = (0, 0, 0) in mission space; a/b are absolute. Pose "zip".

const GRAB_R := 0.8
const ACC := 26.0              # along-the-cable gravity scale
const VMIN := 4.0
const VMAX := 17.0

var a := Vector2.ZERO          # top end
var b := Vector2(10, -4)       # bottom end
var pole_to := -1.0e9          # posts reach down to this y (default 5 m under each end)
var hold_pose := "zip"
var riders := {}               # hero -> {"s": float, "v": float, "trolley": Node3D}
var grabs := 0                 # (tests)
var finished := 0

var _dir := Vector2.RIGHT
var _len := 1.0
var _pool: Array = []          # trolley models
var _zip_at := Vector3.ZERO     # a rider's grip (the whirr loop follows it)


func _ready() -> void:
	process_physics_priority = 10
	add_to_group("bs_gizmo")
	if b.y > a.y:
		var t := a
		a = b
		b = t
	_len = maxf(0.5, a.distance_to(b))
	_dir = (b - a) / _len
	_build()


func point(s: float) -> Vector3:
	var q := a + _dir * s
	return Vector3(q.x, q.y, 0)


func player_dropped(p: Node) -> void:
	_drop(p)


func _drop(p: Node) -> void:
	if riders.has(p):
		var tr = riders[p].get("trolley")
		if tr is Node3D:
			(tr as Node3D).visible = false
			_pool.append(tr)
		riders.erase(p)


func _physics_process(delta: float) -> void:
	tick_cool(delta)
	for p in riders.keys():
		if not is_instance_valid(p) or p.get("held_by") != self:
			_drop(p)
	var i := 0
	for p in riders.keys():
		var r: Dictionary = riders[p]
		var p3 := p as Node3D
		var v := float(r["v"])
		v = clampf(v + ACC * (-_dir.y) * delta - v * 0.05 * delta, VMIN, VMAX)
		var s := float(r["s"]) + v * delta
		r["v"] = v
		r["s"] = s
		var vel := Vector3(_dir.x, _dir.y, 0) * v
		if pressed(p, "jump_p") or s >= _len - 0.2:
			var end := s >= _len - 0.2
			_drop(p)
			p.release(vel * (0.85 if end else 0.75) + Vector3(0, 5.0 if end else 9.0, 0))
			p.set("_jump_held", false)
			cool(p, 0.6)
			if end:
				finished += 1
			sfx("zip_clack" if end else "jump", p3.global_position)
			continue
		var grip := point(s)
		var off := grip_offset(p)
		var z := [0.0, -0.4, 0.4, -0.8][i % 4] as float
		p3.global_position = grip - off + Vector3(0, 0, z)
		p.set("velocity", vel)
		var tr := r["trolley"] as Node3D
		tr.global_position = grip + Vector3(0, 0, z)
		_zip_at = grip
		i += 1
	loop_sfx("zip_loop", not riders.is_empty(), _zip_at)
	# grabs
	for p in heroes():
		if riders.has(p) or busy(p) or cooling(p) or bool(p.get("on_ground")):
			continue
		var p3 := p as Node3D
		var hand := Vector2(p3.global_position.x, p3.global_position.y + 1.9)
		var s2 := clampf((hand - a).dot(_dir), 0.0, _len)
		if s2 > _len - 0.8:
			continue
		var q := a + _dir * s2
		if q.distance_to(hand) > GRAB_R:
			continue
		if not p.has_method("grab") or not p.grab(self):
			continue
		var pv = p.get("velocity")
		var v0 := VMIN
		if pv is Vector3:
			v0 = clampf(Vector2((pv as Vector3).x, (pv as Vector3).y).dot(_dir), VMIN, VMAX * 0.7)
		var tr2: Node3D = _pool.pop_back() if not _pool.is_empty() else _trolley()
		tr2.visible = true
		riders[p] = {"s": s2, "v": v0, "trolley": tr2}
		grabs += 1
		sfx("zip_clack", p3.global_position)


func _trolley() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var tb := mb()
	mcyl(tb, 0.16, 0.16, 0.12, Vector3(0, 0.08, 0), Color(0.75, 0.78, 0.84), Vector3(90, 0, 0))
	mbox(tb, Vector3(0.08, 0.5, 0.08), Vector3(0, -0.2, 0), Color(0.3, 0.3, 0.36))
	mbox(tb, Vector3(0.45, 0.1, 0.12), Vector3(0, -0.45, 0), col("accent", Color("ff7a5a")))
	commit(tb, n)
	return n


func _build() -> void:
	var b2 := mb()
	var cable := Color(0.2, 0.2, 0.24)
	mrod(b2, Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), 0.05, cable)
	var post := col("wall", Color(0.6, 0.55, 0.5))
	for e in [a, b]:
		var ev: Vector2 = e
		var gy := pole_to if pole_to > -1.0e8 else ev.y - 5.0
		mcyl(b2, 0.14, 0.2, ev.y - gy + 0.6, Vector3(ev.x, (ev.y + gy) * 0.5 + 0.3, -0.5), post)
		mbox(b2, Vector3(0.5, 0.3, 0.8), Vector3(ev.x, ev.y + 0.1, -0.2), col("accent", Color("ff7a5a")))
	commit(b2, self)
	# glints along the cable so it reads as "grab me"
	var n := int(_len / 4.0)
	for k in n:
		var q := a + _dir * (float(k) + 0.5) * _len / float(maxi(1, n))
		glow_ball(self, 0.07, Color(1.0, 1.0, 0.8), Vector3(q.x, q.y, 0.1), 2.0)
