extends "res://scripts/bs_play_base.gd"
## BIOSLOP PLAYGROUND swing bar (PLAYGROUND). A trapeze bar hanging from an anchor on a
## rope (`rope_len` m), or a fixed bar (rope_len 0) the hero swings around.
## Jump into the bar (hands near it) to grab on: your speed becomes swing momentum.
## Hold left or right to pump (it always pushes with the swing). ✕ lets go with a fling (tangent speed x 1.2 + a hop);
## stick down + ✕ just drops. You can shoot while hanging. Up to 4 heroes share the bar
## (one shared pendulum: everyone's momentum adds up; a bit of chaos is the fun).
## Node position = the anchor (top of the rope, or the bar itself when rope_len = 0).
## Uses CORE's p.grab(self) / p.release(vel); pose "swing" (hold_pose).

const GEFF := 26.0             # swing gravity (a bit floatier than the hero's 36)
const MAX_ANG := 1.4           # rad, ~80 deg either side
const GRAB_R := 1.0          # half-width of the grab box
const PUMP := 7.0

var rope_len := 3.5
var ground_y := -1.0e9         # fixed bars: posts reach down to here (default 4 m)
var hold_pose := "swing"
var theta := 0.0
var omega := 0.0
var riders: Array = []
var grabs := 0                 # (tests)
var flings := 0

var _arm: Node3D
var _glint: MeshInstance3D
var _clock := 0.0
var _om_prev := 0.0             # last omega (creak at the top of the arc)


func _ready() -> void:
	process_physics_priority = 10   # after heroes (they posed; we place them)
	add_to_group("bs_gizmo")
	_build()


func bar_pos() -> Vector3:
	return global_position + Vector3(sin(theta), -cos(theta), 0) * rope_len


func _le() -> float:
	return rope_len + 1.3


func _radius() -> float:
	return rope_len + 1.2


func player_dropped(p: Node) -> void:
	riders.erase(p)


func _physics_process(delta: float) -> void:
	_clock += delta
	tick_cool(delta)
	# drop riders CORE took away
	for p in riders.duplicate():
		if not is_instance_valid(p) or p.get("held_by") != self:
			riders.erase(p)
	# pendulum
	var acc := -(GEFF / _le()) * sin(theta)
	if riders.is_empty():
		acc -= omega * 0.9
	else:
		acc -= omega * 0.05
		for p in riders:
			# any held left/right pumps WITH the swing (kid-proof: no timing needed)
			var sd := signf(omega) if absf(omega) > 0.05 else signf(stick(p).x)
			acc += absf(stick(p).x) * sd * PUMP / _le()
	omega += acc * delta
	omega = clampf(omega, -6.0, 6.0)
	theta += omega * delta
	if not riders.is_empty() and absf(theta) > 0.35 and signf(omega) != signf(_om_prev) and _om_prev != 0.0:
		sfx("swing_creak", bar_pos())   # top of the arc
	_om_prev = omega
	if absf(theta) > MAX_ANG:
		theta = signf(theta) * MAX_ANG
		omega *= -0.25
	_arm.rotation.z = theta
	var gs := 1.0 + 0.6 * maxf(0.0, sin(_clock * 4.0) - 0.8) * 5.0
	_glint.scale = Vector3.ONE * gs
	# riders
	var bp := bar_pos()
	var tang := Vector3(cos(theta), sin(theta), 0) * omega * _radius()
	var i := 0
	for p in riders.duplicate():
		var p3 := p as Node3D
		if pressed(p, "jump_p"):
			var mv := stick(p)
			var vel := tang * 1.2 + Vector3(mv.x * 2.5, 8.0, 0)
			if mv.y < -0.6:
				vel = tang * 0.8
			riders.erase(p)
			p.release(vel)
			p.set("_jump_held", false)   # a tap gives the full fling (no jump-cut)
			cool(p, 0.45)
			flings += 1
			sfx("swing_fling", p3.global_position)
			continue
		var off := grip_offset(p)
		var r := Vector3(off.x * cos(theta) - off.y * sin(theta), off.x * sin(theta) + off.y * cos(theta), 0)
		var zoff := [0.0, -0.45, 0.45, -0.9][i % 4] as float
		p3.global_position = bp - r + Vector3(0, 0, zoff)
		p.set("velocity", tang)
		tilt_model(p, theta)
		i += 1
	# grabs
	for p in heroes():
		if riders.has(p) or busy(p) or cooling(p) or bool(p.get("on_ground")):
			continue
		var p3 := p as Node3D
		var hand := p3.global_position + Vector3(0, 1.9, 0)
		var dy := bp.y - hand.y   # forgiving box: reach up to 1.4 m above your hands
		if absf(hand.x - bp.x) > GRAB_R or dy > 1.4 or dy < -0.8:
			continue
		if not p.has_method("grab") or not p.grab(self):
			continue
		var v = p.get("velocity")
		var pv: Vector3 = v if v is Vector3 else Vector3.ZERO
		var w := pv.dot(Vector3(cos(theta), sin(theta), 0)) / _radius()
		if riders.is_empty():
			omega = clampf(w, -3.2, 3.2)
		else:
			omega = clampf((omega * riders.size() + w) / float(riders.size() + 1), -4.0, 4.0)
		riders.append(p)
		grabs += 1
		sfx("land", p3.global_position)


func _build() -> void:
	var rope_c := Color(0.55, 0.42, 0.28)
	var bar_c := col("accent", Color("ff7a5a"))
	var b := mb()
	if rope_len > 0.05:
		mbox(b, Vector3(0.9, 0.35, 1.6), Vector3(0, 0.12, 0), col("rock", Color(0.5, 0.45, 0.4)))
		mball(b, 0.16, Vector3(0, 0, 0.82), Color(0.8, 0.8, 0.85))
	else:
		var gy := ground_y if ground_y > -1.0e8 else global_position.y - 4.0
		var h := global_position.y - gy
		# one post behind the bar (nothing in front of the hero)
		mcyl(b, 0.1, 0.13, h + 0.2, Vector3(0, -h * 0.5 + 0.1, -0.95), Color(0.45, 0.45, 0.5))
	commit(b, self)
	_arm = Node3D.new()
	add_child(_arm)
	var ab := mb()
	if rope_len > 0.05:
		for z in [-0.7, 0.7]:
			mrod(ab, Vector3(0, 0, z * 0.6), Vector3(0, -rope_len, z), 0.04, rope_c)
	mrod(ab, Vector3(0, -rope_len, -0.85), Vector3(0, -rope_len, 0.85), 0.09, bar_c)
	for z in [-0.85, 0.85]:
		mball(ab, 0.13, Vector3(0, -rope_len, z), bar_c.darkened(0.3))
	commit(ab, _arm)
	_glint = glow_ball(_arm, 0.08, Color(1.0, 1.0, 0.85), Vector3(0.0, -rope_len + 0.07, 0.6), 3.0)
