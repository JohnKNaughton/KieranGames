extends Node3D
## Spout's water effects, all pooled (no per-frame node creation, no lights):
##   * droplets: one MultiMesh (CPU-simulated, MAX_DROPS slots, dense array)
##   * jets / streams: camera-facing ribbons in one ImmediateMesh
##   * puddles: one MultiMesh of flat wet patches (MAX_PUDDLES, recycled)
## waterpack.gd fills `strips` every physics frame it fires and calls emit() /
## puddle(); this node only integrates and draws.  top_level: world space.

const MAX_DROPS := 180
const MAX_PUDDLES := 12
const DROP_G := 18.0
const PUDDLE_LIFE := 7.0

var strips: Array = []          # [PackedVector3Array points, w0, w1, Color core, Color outer]

var _mm: MultiMesh
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _life := PackedFloat32Array()
var _size := PackedFloat32Array()
var _kill := PackedFloat32Array()
var _n := 0
var _buf := PackedFloat32Array()

var _im: ImmediateMesh
var _im_drawn := false

var _pmm: MultiMesh
var _pud: Array = []            # [pos, normal basis, age, r_max]
var _pbuf := PackedFloat32Array()
var _pud_next := 0
var _pud_dirty := false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	# --- droplets
	var dm := SphereMesh.new()
	dm.radius = 0.07
	dm.height = 0.14
	dm.radial_segments = 6
	dm.rings = 3
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(0.8, 0.95, 1.0)
	dm.material = dmat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = dm
	_mm.instance_count = MAX_DROPS
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Drops"
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
	add_child(mmi)
	_pos.resize(MAX_DROPS)
	_vel.resize(MAX_DROPS)
	_life.resize(MAX_DROPS)
	_size.resize(MAX_DROPS)
	_kill.resize(MAX_DROPS)
	_buf.resize(MAX_DROPS * 12)
	# --- streams / jets
	_im = ImmediateMesh.new()
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var smi := MeshInstance3D.new()
	smi.name = "Streams"
	smi.mesh = _im
	smi.material_override = smat
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smi.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
	add_child(smi)
	# --- puddles
	var pm := CylinderMesh.new()
	pm.top_radius = 1.0
	pm.bottom_radius = 1.0
	pm.height = 0.01
	pm.radial_segments = 14
	pm.rings = 1
	pm.cap_bottom = false
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.vertex_color_use_as_albedo = true
	pmat.render_priority = -1
	pm.material = pmat
	_pmm = MultiMesh.new()
	_pmm.transform_format = MultiMesh.TRANSFORM_3D
	_pmm.use_colors = true
	_pmm.mesh = pm
	_pmm.instance_count = MAX_PUDDLES
	_pmm.visible_instance_count = 0
	var pmi := MultiMeshInstance3D.new()
	pmi.name = "Puddles"
	pmi.multimesh = _pmm
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pmi.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
	add_child(pmi)
	_pbuf.resize(MAX_PUDDLES * 16)


## A droplet: dies after `life` s or when it falls below kill_y.
func emit(at: Vector3, v: Vector3, life: float = 0.6, sz: float = 1.0, kill_y: float = -1e9) -> void:
	var i := _n
	if _n >= MAX_DROPS:
		i = randi() % MAX_DROPS      # full: recycle a random one (old drops vanish unnoticed)
	else:
		_n += 1
	_pos[i] = at
	_vel[i] = v
	_life[i] = life
	_size[i] = sz
	_kill[i] = kill_y


func drop_count() -> int:
	return _n


## A wet patch on the ground at `at` (normal n). Nearby patches just freshen up.
func puddle(at: Vector3, n: Vector3, r_max: float = 0.9) -> void:
	for pd in _pud:
		if (pd[0] as Vector3).distance_to(at) < 0.7:
			pd[2] = minf(float(pd[2]), 0.6)
			return
	var up := n.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var bs := Basis(x, up, x.cross(up).normalized())
	var e := [at + up * 0.04, bs, 0.0, r_max * randf_range(0.8, 1.15)]
	if _pud.size() < MAX_PUDDLES:
		_pud.append(e)
	else:
		_pud[_pud_next] = e
		_pud_next = (_pud_next + 1) % MAX_PUDDLES
	_pud_dirty = true


func puddle_count() -> int:
	return _pud.size()


func clear_all() -> void:
	_n = 0
	_mm.visible_instance_count = 0
	_pud.clear()
	_pmm.visible_instance_count = 0
	strips.clear()


var cost_us := 0               # perf: usec spent here (spout_test --spoutperf)


func _process(delta: float) -> void:
	var us := Time.get_ticks_usec()
	_tick(delta)
	cost_us += Time.get_ticks_usec() - us


func _tick(delta: float) -> void:
	# --- droplets (dense array: dead ones swap with the last)
	if _n > 0:
		var i := 0
		while i < _n:
			var l: float = _life[i] - delta
			var v: Vector3 = _vel[i]
			v.y -= DROP_G * delta
			var p: Vector3 = _pos[i] + v * delta
			if l <= 0.0 or p.y < _kill[i]:
				_n -= 1
				if i < _n:
					_pos[i] = _pos[_n]
					_vel[i] = _vel[_n]
					_life[i] = _life[_n]
					_size[i] = _size[_n]
					_kill[i] = _kill[_n]
				continue
			_life[i] = l
			_vel[i] = v
			_pos[i] = p
			var s: float = _size[i] * minf(1.0, l * 5.0 + 0.3)
			var o := i * 12
			_buf[o] = s
			_buf[o + 1] = 0.0
			_buf[o + 2] = 0.0
			_buf[o + 3] = p.x
			_buf[o + 4] = 0.0
			_buf[o + 5] = s
			_buf[o + 6] = 0.0
			_buf[o + 7] = p.y
			_buf[o + 8] = 0.0
			_buf[o + 9] = 0.0
			_buf[o + 10] = s
			_buf[o + 11] = p.z
			i += 1
		_mm.buffer = _buf
		_mm.visible_instance_count = _n
	elif _mm.visible_instance_count != 0:
		_mm.visible_instance_count = 0
	# --- ribbons
	if not strips.is_empty():
		_draw_strips()
		_im_drawn = true
	elif _im_drawn:
		_im.clear_surfaces()
		_im_drawn = false
	# --- puddles: grow in, linger, fade out
	if not _pud.is_empty() or _pud_dirty:
		_pud_dirty = false
		var k := 0
		var keep: Array = []
		for pd in _pud:
			pd[2] = float(pd[2]) + delta
			if float(pd[2]) < PUDDLE_LIFE:
				keep.append(pd)
		if keep.size() != _pud.size():
			_pud = keep
			_pud_next = 0
		for pd in _pud:
			var age: float = pd[2]
			var r: float = float(pd[3]) * clampf(0.35 + age * 1.6, 0.35, 1.0)
			var a := 0.42 * clampf((PUDDLE_LIFE - age) / 2.0, 0.0, 1.0)
			var bs: Basis = (pd[1] as Basis) * Basis.from_scale(Vector3(r, 1.0, r))
			var p: Vector3 = pd[0]
			var o := k * 16
			_pbuf[o] = bs.x.x
			_pbuf[o + 1] = bs.y.x
			_pbuf[o + 2] = bs.z.x
			_pbuf[o + 3] = p.x
			_pbuf[o + 4] = bs.x.y
			_pbuf[o + 5] = bs.y.y
			_pbuf[o + 6] = bs.z.y
			_pbuf[o + 7] = p.y
			_pbuf[o + 8] = bs.x.z
			_pbuf[o + 9] = bs.y.z
			_pbuf[o + 10] = bs.z.z
			_pbuf[o + 11] = p.z
			_pbuf[o + 12] = 0.32
			_pbuf[o + 13] = 0.62
			_pbuf[o + 14] = 0.85
			_pbuf[o + 15] = a
			k += 1
		_pmm.buffer = _pbuf
		_pmm.visible_instance_count = k


func _draw_strips() -> void:
	_im.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam else Vector3(0, 1000, 0)
	var t := Game.now()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in strips:
		var pts: PackedVector3Array = s[0]
		var n := pts.size()
		if n < 2:
			continue
		# two passes: a wide soft outer sheath, then a bright core
		for pass_i in 2:
			var col: Color = s[4] if pass_i == 0 else s[3]
			var wk := 1.0 if pass_i == 0 else 0.45
			var prev_l := Vector3.ZERO
			var prev_r := Vector3.ZERO
			for j in n:
				var p: Vector3 = pts[j]
				var d: Vector3 = (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)])
				var side := d.cross(eye - p)
				if side.length_squared() < 1e-8:
					side = Vector3.RIGHT
				side = side.normalized()
				var f := float(j) / float(n - 1)
				var w: float = lerpf(float(s[1]), float(s[2]), f) * wk * (1.0 + 0.18 * sin(t * 37.0 + j * 1.7) * f)
				var l := p - side * w
				var r := p + side * w
				if j > 0:
					var c0 := col
					var c1 := col
					c1.a *= 1.0 - 0.35 * f
					_im.surface_set_color(c0)
					_im.surface_add_vertex(prev_l)
					_im.surface_add_vertex(prev_r)
					_im.surface_set_color(c1)
					_im.surface_add_vertex(r)
					_im.surface_set_color(c0)
					_im.surface_add_vertex(prev_l)
					_im.surface_set_color(c1)
					_im.surface_add_vertex(r)
					_im.surface_add_vertex(l)
				prev_l = l
				prev_r = r
	_im.surface_end()
