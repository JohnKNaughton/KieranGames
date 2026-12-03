extends RefCounted
## The ocean swell, shared by the water shader and gameplay.
## Four long Gerstner (trochoidal) waves travel roughly with Game.wind_dir.
## Their height grows with the wind, rain and storms, and fades out near land
## (a baked "shore" map), so beaches and docks never get swamped.
##
## The SAME sum runs in ocean.gdshaderinc (water.gdshader, gfx_bob.gdshader)
## and here (height_at / normal_at), fed from one clock: tick() integrates each
## wave's phase in double precision and pushes it to the shaders, so what the
## boat rides is what you see.
##
## Usage: main.gd calls Ocean.tick(delta) once per frame. Anything can call
## Ocean.height_at(x, z) / Ocean.normal_at(x, z) (world metres, current time).
## Register extra ShaderMaterials that #include the wave code with
## Ocean.register(mat).

const N := 4
# wavelength (m), share of the total height, heading offset from the wind (rad)
const LENGTHS := [72.0, 46.0, 31.0, 19.0]
const SHARES := [0.42, 0.28, 0.19, 0.11]
const ANGLES := [0.0, 0.45, -0.6, 1.1]
const PINCH := 2.0        # Gerstner horizontal pull (x amplitude): rounder troughs, peakier crests
const SPEED := 0.85       # slows the deep-water dispersion speed a touch: lazier, more toon
const G := 9.8
# shore map: SHORE_W x SHORE_RES texels of SHORE_CELL m; x -SHORE_HALF..SHORE_HALF, z from -SHORE_HALF south
const SHORE_W := 222           # columns (northfront agent: 160 + 2*31, same 10.25 m texel lattice as before)
const SHORE_RES := 350         # rows: z to 2449.75, past the southern grid's edge (2400)
const SHORE_HALF := 1137.75     # northfront agent: 820 + 31 texels, covers the secret northern row (z to -1120)
const SHORE_CELL := SHORE_HALF * 2.0 / SHORE_W
const SHORE_ROWS_PER_FRAME := 16
const SHORE_NEAR := 8.0   # m from land: flat
const SHORE_FAR := 60.0   # m from land: full swell

static var amp := 0.0              # total swell amplitude (m), smoothed
static var crest_amt := 0.0        # 0..1 how much whitecap foam the crests carry
static var ready_k := 0.0          # ramps 0 -> 1 once the shore map is baked
static var dir_angle := 0.0        # smoothed main wave heading (atan2(z, x))
static var _have_dir := false
static var _c: Array = [0.0, 0.0, 0.0, 0.0]     # per-wave phase offsets (rad)
static var _dir: Array = []        # per-wave unit Vector2 heading
static var _k: Array = []          # per-wave wavenumber
static var _w: Array = []          # per-wave angular speed
static var _a: Array = [0.0, 0.0, 0.0, 0.0]     # per-wave amplitude actually in use
static var _mats: Array = []
static var _shore := PackedFloat32Array()
static var _shore_tex: ImageTexture
static var _shore_row := -1        # -1: not started, SHORE_RES: done
static var _land := PackedByteArray()
static var _wait := 12             # frames to wait for the island colliders
static var _frame := -1


static func _setup() -> void:
	if _k.size() == N and _w.size() == N and _dir.size() == N and _c.size() == N and _a.size() == N:
		return
	# (re)build every per-wave array together: a partial set (e.g. statics
	# re-initialised on a script reload) spammed "Out of bounds get index" in tick()
	_k.clear()
	_w.clear()
	_dir.clear()
	_c = [0.0, 0.0, 0.0, 0.0]
	_a = [0.0, 0.0, 0.0, 0.0]
	for i in N:
		var k: float = TAU / float(LENGTHS[i])
		_k.append(k)
		_w.append(sqrt(G * k) * SPEED)
		_dir.append(Vector2(1, 0))


static func register(mat: ShaderMaterial) -> void:
	if mat != null and not _mats.has(mat):
		_mats.append(mat)
		if _shore_tex:
			mat.set_shader_parameter("shore_tex", _shore_tex)


## Target swell height from the weather: calm days roll gently, storms heave.
static func target_amp() -> float:
	var ws := clampf(Game.wind_strength, 0.0, 1.0)
	var m = Game.main
	var wet: float = float(m.weather_amt) if m and "weather_amt" in m else 0.0
	var storm: float = float(m.storm_amt) if m and "storm_amt" in m else 0.0
	return lerpf(0.15, 0.6, smoothstep(0.2, 1.0, ws)) + 0.2 * wet + 0.6 * storm


## Once per frame (main.gd). Advances the clock, eases height and heading
## towards the weather, bakes the shore map and feeds every shader.
static func tick(delta: float, anchor: Vector3 = Vector3.ZERO) -> void:
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	_setup()
	_bake_step()
	# screenshot / test runs pin the weather: settle at once
	var quick := Game.has_meta("wind_lock")
	var want := atan2(Game.wind_dir.y, Game.wind_dir.x)
	if not _have_dir:
		_have_dir = true
		dir_angle = want
	dir_angle += angle_difference(dir_angle, want) * (1.0 - exp(-(6.0 if quick else 0.12) * delta))
	amp = lerpf(amp, target_amp(), 1.0 - exp(-(8.0 if quick else 0.35) * delta))
	ready_k = move_toward(ready_k, 1.0 if _shore_row >= SHORE_RES else 0.0, delta * (4.0 if quick else 0.5))
	crest_amt = clampf((amp - 0.3) / 0.5, 0.0, 1.0)
	var ax := Vector2(anchor.x, anchor.z)
	var cs := PackedVector4Array()
	var ws := PackedVector4Array()
	for i in N:
		var nd := Vector2.from_angle(dir_angle + float(ANGLES[i]))
		# turning a wave pivots it about the camera, not the world origin, so a
		# wind shift doesn't sweep far-away crests sideways
		_c[i] = fposmod(float(_c[i]) + float(_k[i]) * (nd - (_dir[i] as Vector2)).dot(ax) + float(_w[i]) * delta, TAU)
		_dir[i] = nd
		_a[i] = amp * float(SHARES[i]) * ready_k
		ws.append(Vector4(nd.x, nd.y, float(_k[i]), float(_a[i])))
	var c4 := Vector4(_c[0], _c[1], _c[2], _c[3])
	_mats = _mats.filter(func(mm): return is_instance_valid(mm))
	for mm in _mats:
		var sm: ShaderMaterial = mm
		sm.set_shader_parameter("ocean_w", ws)
		sm.set_shader_parameter("ocean_c", c4)
		sm.set_shader_parameter("ocean_q", PINCH)
		sm.set_shader_parameter("ocean_amp", maxf(amp * ready_k, 0.05))
		sm.set_shader_parameter("crest_amt", crest_amt * ready_k)


# ------------------------------------------------------------------ CPU mirror

## Displacement (dx, dy, dz) of the surface point that rests at (x, z).
static func _disp(x: float, z: float, s: float) -> Vector3:
	var d := Vector3.ZERO
	for i in N:
		var a: float = _a[i] * s
		if a <= 0.0:
			continue
		var dv: Vector2 = _dir[i]
		var th: float = float(_k[i]) * (dv.x * x + dv.y * z) - float(_c[i])
		var cth := cos(th)
		d.x += PINCH * a * dv.x * cth
		d.z += PINCH * a * dv.y * cth
		d.y += a * sin(th)
	return d


## Rest point whose displaced position lands on (x, z) (two fixed-point steps).
static func _rest(x: float, z: float) -> Vector2:
	var r := Vector2(x, z)
	for it in 2:
		var d := _disp(r.x, r.y, shore_at(r.x, r.y))
		r = Vector2(x - d.x, z - d.z)
	return r


## Water surface height (world Y) at world (x, z) right now.
static func height_at(x: float, z: float) -> float:
	if amp * ready_k <= 0.0001 or _k.size() < N or _dir.size() < N:
		return Game.WATER_Y
	var r := _rest(x, z)
	return Game.WATER_Y + _disp(r.x, r.y, shore_at(r.x, r.y)).y


## Surface normal at world (x, z) right now.
static func normal_at(x: float, z: float) -> Vector3:
	if amp * ready_k <= 0.0001 or _k.size() < N or _dir.size() < N:
		return Vector3.UP
	var r := _rest(x, z)
	var s := shore_at(r.x, r.y)
	var n := Vector3(0, 1, 0)
	for i in N:
		var a: float = _a[i] * s
		if a <= 0.0:
			continue
		var dv: Vector2 = _dir[i]
		var k: float = _k[i]
		var th: float = k * (dv.x * r.x + dv.y * r.y) - float(_c[i])
		var c := cos(th)
		n.x -= dv.x * k * a * c
		n.z -= dv.y * k * a * c
		n.y -= PINCH * k * a * sin(th)
	return n.normalized()


## 0 on land / right at the shore .. 1 in open water (bilinear, like the GPU).
static func shore_at(x: float, z: float) -> float:
	if _shore_row < SHORE_RES:
		return 1.0
	var u := (x + SHORE_HALF) / SHORE_CELL - 0.5
	var v := (z + SHORE_HALF) / SHORE_CELL - 0.5
	u = clampf(u, 0.0, SHORE_W - 1.001)
	v = clampf(v, 0.0, SHORE_RES - 1.001)
	var iu := int(u)
	var iv := int(v)
	var fu := u - iu
	var fv := v - iv
	var i0 := iv * SHORE_W + iu
	var a := lerpf(_shore[i0], _shore[i0 + 1], fu)
	var b := lerpf(_shore[i0 + SHORE_W], _shore[i0 + SHORE_W + 1], fu)
	return lerpf(a, b, fv)


# ------------------------------------------------------------------ shore map

## Raycasts the island colliders a few rows per frame, then turns the land
## mask into a distance-to-shore falloff texture.
static func _bake_step() -> void:
	if _shore_row >= SHORE_RES:
		return
	var m = Game.main
	if m == null or not is_instance_valid(m) or not m.is_inside_tree():
		return
	if _wait > 0:
		_wait -= 1
		return
	if _shore_row < 0:
		_land.resize(SHORE_W * SHORE_RES)
		_land.fill(0)
		_shore_row = 0
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	var cell := SHORE_CELL
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var end_row := mini(SHORE_RES, _shore_row + SHORE_ROWS_PER_FRAME)
	for j in range(_shore_row, end_row):
		var z := -SHORE_HALF + (j + 0.5) * cell
		for i in SHORE_W:
			var x := -SHORE_HALF + (i + 0.5) * cell
			q.from = Vector3(x, 90.0, z)
			q.to = Vector3(x, -6.0, z)
			var hit := space.intersect_ray(q)
			if hit and float(hit.position.y) > Game.WATER_Y - 2.5:
				_land[j * SHORE_W + i] = 1
	_shore_row = end_row
	if _shore_row >= SHORE_RES:
		_finish_shore(cell)


static func _finish_shore(cell: float) -> void:
	var n := SHORE_W
	# rows further than SHORE_FAR past the last land row are plain open sea: skip their distances
	@warning_ignore("integer_division")
	var rows := mini(SHORE_RES, _land.rfind(1) / n + 2 + ceili(SHORE_FAR / cell) + 1) if _land.rfind(1) >= 0 else 0
	var big := 1e6
	var d := PackedFloat32Array()
	d.resize(n * rows)
	for i in n * rows:
		d[i] = 0.0 if _land[i] == 1 else big
	# two-pass chamfer distance (in texels)
	var o := 1.0
	var dg := 1.4142
	for y in rows:
		for x in n:
			var i := y * n + x
			var v := d[i]
			if x > 0:
				v = minf(v, d[i - 1] + o)
			if y > 0:
				v = minf(v, d[i - n] + o)
				if x > 0:
					v = minf(v, d[i - n - 1] + dg)
				if x < n - 1:
					v = minf(v, d[i - n + 1] + dg)
			d[i] = v
	for y in range(rows - 1, -1, -1):
		for x in range(n - 1, -1, -1):
			var i := y * n + x
			var v := d[i]
			if x < n - 1:
				v = minf(v, d[i + 1] + o)
			if y < rows - 1:
				v = minf(v, d[i + n] + o)
				if x < n - 1:
					v = minf(v, d[i + n + 1] + dg)
				if x > 0:
					v = minf(v, d[i + n - 1] + dg)
			d[i] = v
	_shore.resize(n * SHORE_RES)
	_shore.fill(1.0)
	var bytes := PackedByteArray()
	bytes.resize(n * SHORE_RES)
	bytes.fill(255)
	for i in n * rows:
		# land texels sit at distance 0 but the coast runs through them: offset half a texel
		var m := maxf(d[i] - 0.5, 0.0) * cell
		var f := smoothstep(SHORE_NEAR, SHORE_FAR, m)
		var b := int(round(f * 255.0))
		bytes[i] = b
		_shore[i] = b / 255.0   # exactly what the GPU texel holds
	var img := Image.create_from_data(n, SHORE_RES, false, Image.FORMAT_L8, bytes)
	_shore_tex = ImageTexture.create_from_image(img)
	for mm in _mats:
		if is_instance_valid(mm):
			(mm as ShaderMaterial).set_shader_parameter("shore_tex", _shore_tex)


## Fresh world (tests reload main): bake again.
static func reset() -> void:
	_shore_row = -1
	_wait = 12
	ready_k = 0.0



# ------------------------------------------------------------------ water mesh

## Camera-following water grid: 1.25 m quads out to 60 m (where the boat and
## camera live, so swells stay smooth), then cells that grow ~8% per ring out
## to 1 km. ~40k vertices, the same as the old uniform 201x201 plane. Snap the
## node to multiples of 10 m: the fine core then lands on the same world
## lattice every time, so the swell never "swims" under the camera.
static func grid_mesh(fine: float = 1.25, core: float = 60.0, grow: float = 1.08, half: float = 1000.0) -> ArrayMesh:
	var xs: Array = [0.0]
	var x := 0.0
	var step := fine
	while x < half:
		if x >= core:
			step *= grow
		x = minf(x + step, half)
		xs.append(x)
	var axis := PackedFloat32Array()
	for i in range(xs.size() - 1, 0, -1):
		axis.append(-float(xs[i]))
	for v in xs:
		axis.append(float(v))
	var n := axis.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	norms.resize(n * n)
	uvs.resize(n * n)
	for j in n:
		for i in n:
			var k := j * n + i
			verts[k] = Vector3(axis[i], 0.0, axis[j])
			norms[k] = Vector3.UP
			uvs[k] = Vector2(float(i) / (n - 1), float(j) / (n - 1))
	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6)
	var w := 0
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			# clockwise seen from above = Godot front face (up)
			idx[w] = a; idx[w + 1] = b; idx[w + 2] = c
			idx[w + 3] = b; idx[w + 4] = d; idx[w + 5] = c
			w += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-half, -4.0, -half), Vector3(half * 2.0, 8.0, half * 2.0))
	return m
