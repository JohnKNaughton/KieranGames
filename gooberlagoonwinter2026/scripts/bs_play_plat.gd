extends "res://scripts/bs_play_base.gd"
## BIOSLOP PLAYGROUND jump-through platform gizmo (PLAYGROUND). Made by bs_play.gd:
##   kind "mover"    follows `path` (offsets from its start) ping-pong or looping, easing
##                   at every stop; heroes ride along (move_delta()).
##   kind "tipper"   a seesaw on a centre pivot: tilts toward whoever stands on it, heroes
##                   slide downhill, past ~34 deg it dumps everyone, then rights itself.
##   kind "crumbler" stand on it: shakes + cracks for `crumble` s, falls apart, pops back
##                   after `respawn` s.
##   kind "conveyor" a belt: anyone standing on it drifts at `speed` m/s (move_delta()).
## The node sits at the platform's top-left corner (x, top_y). Group "bs_platform",
## plat_top() -> Vector3(x0, x1, top_y); while gone/dumping it returns an empty span.
## Foes stand on it through a layer-2 body (switched off while gone).

var kind := "mover"
var w := 4.0
var thick := 0.5
# mover
var path: Array = []           # Array of Vector2 offsets (the first is usually 0,0)
var period := 4.0              # seconds for a full trip (there and back, or the whole loop)
var loop := false
var phase := 0.0
# crumbler
var crumble := 1.0
var respawn := 3.5
# conveyor
var speed := 3.0
# tipper
var max_tip := 0.6             # radians (~34 deg): past it, riders are dumped

var state := "solid"           # solid | shake | fall | gone | back | dump
var tip := 0.0                 # tipper angle (+ = right side up)
var _tip_v := 0.0
var _t := 0.0
var _clock := 0.0
var _origin := Vector3.ZERO
var _d := Vector3.ZERO
var _vis: Node3D               # the visible slab (shaken / tilted / scaled)
var _body: StaticBody3D
var _cracks: Node3D
var _chunks: Array = []        # [MeshInstance3D, vel, spin]
var _belt: Array = []          # conveyor chevrons
var _last_y := {}              # tipper: hero id -> last feet y (own landing check)
var _post: Node
var _creak_t := 0.0             # tipper creak cooldown (AUDIO)


func _ready() -> void:
	add_to_group("bs_platform")
	process_physics_priority = -20
	_origin = position
	_clock = phase * period
	_build()
	if kind == "tipper" or kind == "conveyor":
		_post = Post.new()
		_post.owner_plat = self
		add_child(_post)


class Post extends Node:
	var owner_plat: Node
	func _ready() -> void:
		process_physics_priority = 10
	func _physics_process(delta: float) -> void:
		owner_plat._post_step(delta)


func plat_top() -> Vector3:
	if state in ["fall", "gone", "back", "dump"]:
		return Vector3(1.0e9, -1.0e9, -1.0e9)
	var g := global_position
	return Vector3(g.x, g.x + w, g.y)


## this physics frame's movement (CORE's riding hook)
func move_delta() -> Vector3:
	if kind == "conveyor":
		return Vector3(speed * get_physics_process_delta_time(), 0, 0)
	return _d


func riders() -> Array:
	var out: Array = []
	for p in heroes():
		if p.get("plat") == self:
			out.append(p)
	return out


func surface_y(x: float) -> float:
	var cx := global_position.x + w * 0.5
	return global_position.y + (x - cx) * tan(tip)


# ---------------------------------------------------------------- build

func _build() -> void:
	_vis = Node3D.new()
	_vis.name = "Vis"
	add_child(_vis)
	var plat_c := col("plat", Color("9a6a42"))
	var top_c := col("plat_top", Color("c89060"))
	var acc := col("accent", Color("ff7a5a"))
	var b := mb()
	match kind:
		"crumbler":
			# chunky biscuit blocks with gaps (reads as "will break")
			var n := maxi(2, int(round(w / 1.0)))
			var cw := w / float(n)
			var rock := col("rock", Color("a07850")).lerp(top_c, 0.35)
			for i in n:
				var piece := MeshInstance3D.new()
				var pb := mb()
				mbox(pb, Vector3(cw - 0.08, thick, 2.1), Vector3(0, -thick * 0.5, 0), rock.lightened(0.06 * float(i % 2)))
				mbox(pb, Vector3(cw - 0.02, 0.12, 2.2), Vector3(0, -0.06, 0), rock.lightened(0.25))
				mball(pb, 0.11, Vector3(-cw * 0.25, -thick * 0.55, 1.08), rock.darkened(0.3))
				var mi := commit(pb, _vis)
				mi.position = Vector3(cw * (float(i) + 0.5), 0, 0)
				_chunks.append([mi, Vector3.ZERO, 0.0])
			_cracks = Node3D.new()
			_cracks.visible = false
			_vis.add_child(_cracks)
			var cb := mb()
			for i in n:
				var cx := cw * (float(i) + 0.5)
				mbox(cb, Vector3(0.07, thick * 0.9, 0.05), Vector3(cx - 0.1, -thick * 0.5, 1.12), INK, Vector3(0, 0, 25))
				mbox(cb, Vector3(0.06, thick * 0.6, 0.05), Vector3(cx + 0.14, -thick * 0.45, 1.12), INK, Vector3(0, 0, -35))
			commit(cb, _cracks, false)
		"tipper":
			# slab on a pivot post (the post doesn't tilt)
			var post := mb()
			mcyl(post, 0.18, 0.35, 1.6, Vector3(w * 0.5, -0.95, -0.3), plat_c.darkened(0.35))
			mball(post, 0.28, Vector3(w * 0.5, -0.18, 0.0), acc)
			commit(post, self)
			_vis.position = Vector3(w * 0.5, 0, 0)
			mbox(b, Vector3(w, thick, 2.2), Vector3(0, -thick * 0.5 - 0.06, 0), plat_c)
			mbox(b, Vector3(w + 0.1, 0.14, 2.3), Vector3(0, -0.07, 0), top_c)
			for sx in [-w * 0.5 + 0.35, w * 0.5 - 0.35]:
				mbox(b, Vector3(0.3, 0.16, 2.32), Vector3(sx, -0.05, 0), acc)   # warning stripes at the ends
			commit(b, _vis)
		"conveyor":
			var dark := Color(0.22, 0.22, 0.26)
			mbox(b, Vector3(w, thick, 2.2), Vector3(w * 0.5, -thick * 0.5 - 0.06, 0), dark)
			mbox(b, Vector3(w + 0.1, 0.1, 2.25), Vector3(w * 0.5, -0.05, 0), Color(0.32, 0.32, 0.36))
			for ex in [0.0, w]:
				mcyl(b, thick * 0.6, thick * 0.6, 2.3, Vector3(ex, -thick * 0.5, 0), plat_c, Vector3(90, 0, 0))
			commit(b, _vis)
			var n2 := maxi(2, int(w / 0.9))
			for i in n2:
				var cbx := mb()
				var s := 1.0 if speed >= 0.0 else -1.0
				mbox(cbx, Vector3(0.1, 0.05, 0.9), Vector3(0, 0.0, 0.45), acc, Vector3(0, -40.0 * s, 0))
				mbox(cbx, Vector3(0.1, 0.05, 0.9), Vector3(0, 0.0, -0.45), acc, Vector3(0, 40.0 * s, 0))
				var ch := commit(cbx, _vis, false)
				ch.position = Vector3(float(i) * w / float(n2), 0.02, 0)
				_belt.append(ch)
		_:
			mbox(b, Vector3(w, thick, 2.2), Vector3(w * 0.5, -thick * 0.5 - 0.06, 0), plat_c)
			mbox(b, Vector3(w + 0.1, 0.14, 2.3), Vector3(w * 0.5, -0.07, 0), top_c)
			# little rivets + an arrow showing the travel axis (movers read as "this moves")
			var tr := Vector2.ZERO
			for o in path:
				if o is Vector2 and (o as Vector2).length() > tr.length():
					tr = o
			for rx in [0.35, w - 0.35]:
				mball(b, 0.1, Vector3(rx, -thick * 0.5, 1.12), top_c.lightened(0.3))
			if tr.length() > 0.1:
				var ang := rad_to_deg(tr.angle())
				mbox(b, Vector3(0.9, 0.14, 0.04), Vector3(w * 0.5, -thick * 0.55, 1.12), acc, Vector3(0, 0, ang))
				mbox(b, Vector3(0.36, 0.14, 0.04), Vector3(w * 0.5, -thick * 0.55, 1.12) + Vector3(cos(tr.angle()), sin(tr.angle()), 0) * 0.38 + Vector3(-sin(tr.angle()), cos(tr.angle()), 0) * 0.1, acc, Vector3(0, 0, ang - 40))
				mbox(b, Vector3(0.36, 0.14, 0.04), Vector3(w * 0.5, -thick * 0.55, 1.12) + Vector3(cos(tr.angle()), sin(tr.angle()), 0) * 0.38 - Vector3(-sin(tr.angle()), cos(tr.angle()), 0) * 0.1, acc, Vector3(0, 0, ang + 40))
			commit(b, _vis)
	_body = StaticBody3D.new()
	_body.collision_layer = 2
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(w, 0.2, 3.0)
	cs.shape = bx
	cs.position = Vector3(w * 0.5, -0.1, 0)
	_body.add_child(cs)
	add_child(_body)


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	_clock += delta
	match kind:
		"mover":
			_move_step()
		"crumbler":
			_crumble_step(delta)
		"tipper":
			_tip_step(delta)
		"conveyor":
			for ch in _belt:
				var c3 := ch as Node3D
				c3.position.x = fposmod(c3.position.x + speed * delta, w)
	if kind == "mover" or kind == "conveyor":
		# AUDIO: hum / rumble while someone rides it
		loop_sfx("mover_hum" if kind == "mover" else "conveyor_loop", not riders().is_empty(), global_position + Vector3(w * 0.5, 0, 0))


func _move_step() -> void:
	var pts: Array = [Vector2.ZERO] if path.is_empty() else path
	var seq: Array = pts.duplicate()
	if not loop and pts.size() > 1:
		for i in range(pts.size() - 2, 0, -1):
			seq.append(pts[i])
	var legs := seq.size()
	if legs < 2 and pts.size() < 2:
		_d = Vector3.ZERO
		return
	var u := fposmod(_clock / maxf(0.2, period), 1.0) * float(legs)
	var li := int(u) % legs
	var f := u - floorf(u)
	f = f * f * (3.0 - 2.0 * f)
	var a: Vector2 = seq[li]
	var c: Vector2 = seq[(li + 1) % legs]
	var o := a.lerp(c, f)
	var want := _origin + Vector3(o.x, o.y, 0)
	_d = want - position
	position = want


func _crumble_step(delta: float) -> void:
	_t += delta
	match state:
		"solid":
			if not riders().is_empty():
				state = "shake"
				_t = 0.0
				sfx("land", global_position)
				sfx("crumble_crack", global_position + Vector3(w * 0.5, 0, 0))
		"shake":
			var k := clampf(_t / crumble, 0.0, 1.0)
			var amp := 0.03 + 0.09 * k
			_vis.position = Vector3(sin(_t * 61.0) * amp, cos(_t * 47.0) * amp * 0.6, 0)
			_cracks.visible = k > 0.3
			if _t >= crumble:
				_break()
		"fall":
			for c in _chunks:
				var mi := c[0] as MeshInstance3D
				c[1] = (c[1] as Vector3) + Vector3(0, -30.0 * delta, 0)
				mi.position += (c[1] as Vector3) * delta
				mi.rotation.z += float(c[2]) * delta
			if _t > 1.2:
				state = "gone"
				_vis.visible = false
		"gone":
			if _t >= respawn:
				state = "back"
				_t = 0.0
				_reset_chunks()
				_vis.visible = true
				_vis.scale = Vector3(0.05, 0.05, 0.05)
				if fx() != null:
					fx().puff(global_position + Vector3(w * 0.5, -0.2, 0.4), col("plat_top", Color.WHITE), 6)
		"back":
			var s := clampf(_t / 0.35, 0.0, 1.0)
			var e := 1.0 + sin(s * PI) * 0.25 if s < 1.0 else 1.0
			_vis.scale = Vector3.ONE * maxf(0.05, s) * e
			if s >= 1.0:
				_vis.scale = Vector3.ONE
				state = "solid"
				_body.collision_layer = 2


func _break() -> void:
	state = "fall"
	_t = 0.0
	_vis.position = Vector3.ZERO
	_cracks.visible = false
	_body.collision_layer = 0
	var i := 0
	for c in _chunks:
		c[1] = Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 3.0), 0)
		c[2] = randf_range(-4.0, 4.0)
		i += 1
	sfx("crumble_fall", global_position + Vector3(w * 0.5, 0, 0))
	if fx() != null:
		fx().puff(global_position + Vector3(w * 0.5, -0.3, 0.6), col("rock", Color(0.7, 0.6, 0.5)), 8)


func _reset_chunks() -> void:
	var n := _chunks.size()
	var cw := w / float(n)
	for i in n:
		var mi := _chunks[i][0] as MeshInstance3D
		mi.position = Vector3(cw * (float(i) + 0.5), 0, 0)
		mi.rotation = Vector3.ZERO


func _tip_step(delta: float) -> void:
	var rs := riders()
	var cx := global_position.x + w * 0.5
	if state == "dump":
		_t += delta
		tip = move_toward(tip, 0.0, delta * 0.7)
		if _t > 0.7 and absf(tip) < 0.2:
			state = "solid"
	else:
		var wt := 0.0
		for p in rs:
			wt += clampf(((p as Node3D).global_position.x - cx) / (w * 0.5), -1.0, 1.0)
		if absf(wt) > 0.08:
			_tip_v = move_toward(_tip_v, -signf(wt) * (0.45 + 0.35 * minf(absf(wt), 2.0)), delta * 1.6)
		else:
			_tip_v = move_toward(_tip_v, -tip * 1.5, delta * 2.5)
		tip += _tip_v * delta
		_creak_t -= delta
		if absf(_tip_v) > 0.35 and _creak_t <= 0.0:
			_creak_t = 0.9
			sfx("tipper_creak", global_position + Vector3(w * 0.5, 0, 0))
		if absf(tip) > max_tip:
			tip = signf(tip) * max_tip
			state = "dump"
			_t = 0.0
			_tip_v = 0.0
			sfx("land", global_position + Vector3(w * 0.5, 0, 0))
			for p in rs:
				p.set("plat", null)
				p.set("velocity", Vector3(-signf(tip) * 4.0, 2.0, 0))   # whoops, off you slide
	_vis.rotation.z = tip


## after heroes moved: tipper riders stand on the tilted surface and slide downhill;
## heroes falling onto its raised side land on it.
func _post_step(delta: float) -> void:
	if kind == "conveyor":
		return
	var x0 := global_position.x
	for p in heroes():
		var p3 := p as Node3D
		var id: int = p.get_instance_id()
		var x := p3.global_position.x
		var sy := surface_y(x)
		if p.get("plat") == self:
			p3.global_position.x += -signf(tip) * 5.0 * delta * minf(1.0, absf(tip) * 2.5)   # slide downhill
			p3.global_position.y = surface_y(p3.global_position.x)
		elif state == "solid" and not busy(p) and x >= x0 - 0.3 and x <= x0 + w + 0.3:
			var vy = p.get("velocity")
			var ly := float(_last_y.get(id, p3.global_position.y))
			if vy is Vector3 and (vy as Vector3).y <= 0.0 and ly >= sy - 0.08 and p3.global_position.y <= sy + 0.02:
				p.set("plat", self)
				p3.global_position.y = sy
				p.set("velocity", Vector3((vy as Vector3).x, 0, 0))
		_last_y[id] = p3.global_position.y
