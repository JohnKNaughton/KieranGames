extends Node3D
## BIOSLOP PLAYGROUND gizmo base (PLAYGROUND). Every bs_play_* gizmo extends this.
## Shared bits: finding bs_main, the hero list, guarded sfx / fx, style colours and a
## tiny merged-mesh builder (GM.begin/add/commit, one draw call + ink per part).
## Gizmos are scripted nodes, so Kit.finish() leaves them (and their meshes) alone.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const INK := Color(0.10, 0.07, 0.13)
const HANG := 2.0          # feet -> grip height while hanging (swing / zip / chain)
const REGRAB := 0.4        # seconds before the same hero can grab the same gizmo again

var st: Dictionary = {}
var _bs: Node = null
var _cool := {}            # hero instance id -> seconds left before it may grab again
var _loop_on := false      # loop_sfx() is running


func bs() -> Node:
	if (_bs == null or not is_instance_valid(_bs)) and is_inside_tree():
		_bs = get_tree().get_first_node_in_group("bs_main")
	return _bs


## Living heroes on foot (not riding a vehicle).
func heroes() -> Array:
	var out: Array = []
	var m := bs()
	var src: Array = m.players if m != null else (get_tree().get_nodes_in_group("bs_player") if is_inside_tree() else [])
	for p in src:
		if not is_instance_valid(p) or not (p as Node).is_inside_tree():
			continue
		if not bool(p.get("alive")) or p.get("in_vehicle") != null:
			continue
		out.append(p)
	return out


func sfx(id: String, pos = null) -> void:
	var m := bs()
	if m != null and m.has_method("play_sfx"):
		m.play_sfx(id, pos)


## AUDIO loop for this gizmo (hum / whirr / wind): on = keep it running at `at`, off = stop.
## Guarded: does nothing without bs_main's sfx. The loop also stops by itself if the gizmo is freed.
func loop_sfx(id: String, on: bool, at = null, db: float = 0.0) -> void:
	var m := bs()
	var s = m.get("sfx") if m != null else null
	if s == null:
		return
	var key := "play%d" % get_instance_id()
	var pos: Vector3 = at if at is Vector3 else global_position
	if on:
		if not _loop_on and s.has_method("start_loop"):
			s.start_loop(id, key, db, self, pos)
			_loop_on = true
		elif _loop_on and s.has_method("loop_at"):
			s.loop_at(key, pos)
	elif _loop_on:
		_loop_on = false
		if s.has_method("stop_loop"):
			s.stop_loop(key)


func fx() -> Node:
	var m := bs()
	if m == null:
		return null
	var f = m.get("fx")
	return f if f is Node else null


func col(key: String, dflt: Color) -> Color:
	var c = st.get(key, dflt)
	return c if c is Color else dflt


func tick_cool(delta: float) -> void:
	for k in _cool.keys():
		_cool[k] = float(_cool[k]) - delta
		if float(_cool[k]) <= 0.0:
			_cool.erase(k)


func cooling(p: Node) -> bool:
	return _cool.has(p.get_instance_id())


func cool(p: Node, sec: float = REGRAB) -> void:
	_cool[p.get_instance_id()] = sec


## true while the hero is held by any gizmo (CORE's grab hook) or slung.
static func busy(p: Node) -> bool:
	return p.get("held_by") != null or float(p.get("_sling_t") if p.get("_sling_t") != null else 0.0) > 0.0


## jump pressed / buffered / held this frame (springs reward pressing on contact)
static func wants_jump(p: Node) -> bool:
	var i = p.get("inp")
	if i is Dictionary and (bool((i as Dictionary).get("jump_p", false)) or bool((i as Dictionary).get("jump", false))):
		return true
	var b = p.get("_buf")
	return b != null and float(b) > 0.0


static func stick(p: Node) -> Vector2:
	var i = p.get("inp")
	if i is Dictionary:
		var v = (i as Dictionary).get("move", Vector2.ZERO)
		if v is Vector2:
			return v
	return Vector2.ZERO


static func pressed(p: Node, key: String) -> bool:
	var i = p.get("inp")
	return i is Dictionary and bool((i as Dictionary).get(key, false))


## Feet -> grip point of a held hero, from HEROES' model.hand_top() (call it after the
## hero posed this frame, before you tilt the model). Falls back to (0, HANG).
static func grip_offset(p: Node) -> Vector3:
	var mdl = p.get("model")
	if mdl is Node3D and (mdl as Node3D).has_method("hand_top") and (mdl as Node3D).is_inside_tree():
		var h = mdl.hand_top()
		if h is Vector3:
			var off: Vector3 = (h as Vector3) - (p as Node3D).global_position
			off.z = 0.0
			if off.y > 1.0 and off.y < 2.8 and absf(off.x) < 0.9:
				return off
	return Vector3(0, HANG, 0)


## Tilt a held hero's model around the world Z axis (swing / tumble look). CORE resets
## the model rotation every frame, so call this after the hero's own physics step.
static func tilt_model(p: Node, ang: float) -> void:
	var mdl = p.get("model")
	if not (mdl is Node3D):
		return
	var yaw = p.get("_yaw")
	var y := float(yaw) if yaw != null else (mdl as Node3D).rotation.y
	(mdl as Node3D).transform.basis = Basis(Vector3(0, 0, 1), ang) * Basis(Vector3.UP, y)


# ---------------------------------------------------------------- mesh builder

static func mb() -> Dictionary:
	return GM.begin()


static func mbox(b: Dictionary, size: Vector3, pos: Vector3, c: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	GM.add(b, Toon.box_mesh(size), GM.xf(pos, rot_deg), c)


static func mball(b: Dictionary, r: float, pos: Vector3, c: Color, sc: Vector3 = Vector3.ONE) -> void:
	GM.add(b, Toon.sphere_mesh(r, -1.0, 12, 6), GM.xf(pos, Vector3.ZERO, sc), c)


static func mcyl(b: Dictionary, top: float, bot: float, h: float, pos: Vector3, c: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	GM.add(b, Toon.cyl_mesh(top, bot, h, 12), GM.xf(pos, rot_deg), c)


## A cylinder from a to b (local coords).
static func mrod(b: Dictionary, a: Vector3, c2: Vector3, r: float, c: Color) -> void:
	var d := c2 - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := y.cross(Vector3.BACK)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	var bas := Basis(x * r / 0.5, y * l, z * r / 0.5)
	GM.add(b, Toon.cyl_mesh(0.5, 0.5, 1.0, 10), Transform3D(bas, (a + c2) * 0.5), c)


static func commit(b: Dictionary, parent: Node3D, outline: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(b)
	mi.material_override = GM.vmat(outline)
	parent.add_child(mi)
	return mi


## A small glowing ball (glints, lamps): its own material, so it never bakes.
static func glow_ball(parent: Node3D, r: float, c: Color, pos: Vector3, energy: float = 2.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Toon.sphere_mesh(r, -1.0, 10, 5)
	m.material_override = Toon.mat(c, false, energy)
	m.position = pos
	parent.add_child(m)
	return m
