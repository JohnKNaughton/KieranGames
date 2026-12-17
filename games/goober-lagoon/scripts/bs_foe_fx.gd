extends Node3D
## FOES' own little effects (used when bs_fx doesn't offer the same thing):
##   goo_pop(parent, pos, col, s)  a goo + confetti burst (2 MultiMesh draws, ~0.9 s)
##   bark(parent, pos, text)       a goofy death-bark word that floats up and fades
##   warn(parent, pos, s)          a "!" telegraph sticker (boss attacks), returns the node

const GOO_N := 12
const CONF_N := 18
const CONFETTI := [Color("ff5a8a"), Color("ffd23f"), Color("4fa3ff"), Color("5ed46a"), Color("ff8a2a"), Color("c070ff")]

static var _goo_mesh: SphereMesh
static var _conf_mesh: BoxMesh
static var _mm_mat: StandardMaterial3D
static var _mm_flat: StandardMaterial3D

var life := 0.0
var dur := 0.9
var goo: MultiMeshInstance3D
var conf: MultiMeshInstance3D
var gv: Array = []   # [pos, vel, size]
var cv: Array = []   # [pos, vel, spin axis, spin]


static func goo_pop(parent: Node, pos: Vector3, col: Color, s: float = 1.0) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var n: Node3D = load("res://scripts/bs_foe_fx.gd").new()
	n.name = "GooPop"
	parent.add_child(n)
	n.global_position = pos
	n._init_pop(col, s)
	return n


func _init_pop(col: Color, s: float) -> void:
	if _goo_mesh == null:
		_goo_mesh = SphereMesh.new()
		_goo_mesh.radius = 0.5
		_goo_mesh.height = 1.0
		_goo_mesh.radial_segments = 10
		_goo_mesh.rings = 5
		_conf_mesh = BoxMesh.new()
		_conf_mesh.size = Vector3(0.18, 0.1, 0.02)
		_mm_mat = StandardMaterial3D.new()
		_mm_mat.vertex_color_use_as_albedo = true
		_mm_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_mm_mat.rim_enabled = true
		_mm_mat.rim = 0.4
		_mm_flat = StandardMaterial3D.new()
		_mm_flat.vertex_color_use_as_albedo = true
		_mm_flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mm_flat.cull_mode = BaseMaterial3D.CULL_DISABLED
	goo = _mm(_goo_mesh, GOO_N, _mm_mat)
	conf = _mm(_conf_mesh, CONF_N, _mm_flat)
	for i in GOO_N:
		var a := randf() * TAU
		var v := Vector3(cos(a) * randf_range(2, 6), randf_range(3, 9), randf_range(-1, 2)) * s
		gv.append([Vector3.ZERO, v, randf_range(0.25, 0.5) * s])
		goo.multimesh.set_instance_color(i, col.lerp(Color.WHITE, randf() * 0.35) if i % 3 else col.darkened(0.25))
	for i in CONF_N:
		var a2 := randf() * TAU
		var v2 := Vector3(cos(a2) * randf_range(2, 7), randf_range(4, 11), randf_range(-1, 3)) * s
		cv.append([Vector3.ZERO, v2, Vector3(randf(), randf(), randf()).normalized(), randf_range(6, 16)])
		conf.multimesh.set_instance_color(i, CONFETTI[i % CONFETTI.size()])
	dur = 0.75 + 0.2 * s
	_step(0.0)


func _mm(mesh: Mesh, n: int, m: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _process(dt: float) -> void:
	if goo == null:
		return
	life += dt
	if life >= dur:
		queue_free()
		return
	_step(dt)


func _step(dt: float) -> void:
	var k := life / dur
	for i in gv.size():
		var g: Array = gv[i]
		var v: Vector3 = g[1]
		v.y -= 22.0 * dt
		g[1] = v
		g[0] = (g[0] as Vector3) + v * dt
		var sz: float = float(g[2]) * (1.0 - k * k)
		var stretch := 1.0 + minf(1.0, v.length() * 0.06)
		goo.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sz, sz * stretch, sz)), g[0]))
	for i in cv.size():
		var c: Array = cv[i]
		var v2: Vector3 = c[1]
		v2.y -= 12.0 * dt
		v2.x *= 1.0 - 1.5 * dt
		c[1] = v2
		c[0] = (c[0] as Vector3) + v2 * dt
		var bs := Basis(c[2] as Vector3, life * float(c[3])).scaled(Vector3.ONE * (1.0 - k * 0.5))
		conf.multimesh.set_instance_transform(i, Transform3D(bs, c[0]))


static func bark(parent: Node, pos: Vector3, text: String) -> Label3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 72
	l.pixel_size = 0.006
	l.outline_size = 18
	l.modulate = Color("fff6c8")
	l.outline_modulate = Color(0.1, 0.07, 0.13)
	l.no_depth_test = true
	l.fixed_size = false
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	l.scale = Vector3.ONE * 0.4
	tw.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y + 1.2, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)
	return l


## A big "!" warning sticker that blinks (telegraphs). Free it yourself, or
## pass a lifetime.
static func warn(parent: Node, pos: Vector3, s: float = 1.0, lifetime: float = 0.0) -> Label3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var l := Label3D.new()
	l.text = "!"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 160
	l.pixel_size = 0.008 * s
	l.outline_size = 30
	l.modulate = Color("ffd23f")
	l.outline_modulate = Color("d0203a")
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween().set_loops(0 if lifetime <= 0.0 else maxi(1, int(lifetime / 0.24)))
	tw.tween_property(l, "scale", Vector3.ONE * 1.25, 0.12)
	tw.tween_property(l, "scale", Vector3.ONE, 0.12)
	if lifetime > 0.0:
		l.get_tree().create_timer(lifetime, false).timeout.connect(l.queue_free)
	return l
