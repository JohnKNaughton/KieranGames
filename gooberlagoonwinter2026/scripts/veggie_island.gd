extends Node3D
## Veggie Survival Island (cell 0,2): a big volcanic island. Smoking volcano
## with a lava crater (climbable; wooden switchback stairs up the south face
## and a lookout on the rim), jungle terraces, a river with a waterfall and a
## gorge with a rope bridge, hot springs, a lava tube, a beach cove with
## canoes, and three rival vegetable tribes (veggie_folk.gd):
##   Root Tribe  (west lowlands)    carrots, potatoes, radishes, onions
##   Leafy Tribe (jungle terraces)  broccoli, cucumbers, corn
##   Pod Tribe   (north-east)       peas, peppers, tomatoes, eggplants
## plus the mushroom scouts on the volcano. Off the south-west sits the
## asparagus islet (asparagus_isle.gd), added as its own world root.
## Quest "The Ember Feast": Chief Tuberius's feast fire went out; fetch the
## Ember Pot from Lookout Morel on the crater rim. Reward: a Stamina Vessel.
## Flags: vg_quest, vg_ember, vg_done, vg_tube (lava tube chest).
## Terrain is ONE analytic height field (height()) so villagers hop on it
## without raycasts.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const PropsScript = preload("res://scripts/props.gd")
const Story = preload("res://scripts/story.gd")
const Folk = preload("res://scripts/veggie_folk.gd")
const AsparagusScript = preload("res://scripts/asparagus_isle.gd")
const TriviaScript = preload("res://scripts/trivia_show.gd")
const ContentScript = preload("res://scripts/content_quests.gd")
const PyramidScript = preload("res://scripts/veggie_pyramids.gd")   # step pyramids + Sky Port (glider agent)

const OFFSET := Vector3(15, 0, -10)      # from the cell centre (keeps Monkeyshine clear)
const ISLET := Vector3(-110, 0, 130)     # asparagus islet, relative to this island
const R0 := 90.0
const VC := Vector2(-6.0, -24.0)         # volcano centre
const V_R := 78.0
const V_H := 66.0
const RIM_R := 12.0
const LAVA_Y := 42.6
const COVE_A := 1.36
const STEP := 5.5                        # terrace height
const RIVER := [Vector2(16, -4), Vector2(24, 10), Vector2(27, 24), Vector2(25, 38), Vector2(20, 50), Vector2(14, 62), Vector2(12, 76)]
## [centre, radius] flattened village pads
const ROOT_V := Vector2(-58, 20)
const LEAFY_V := Vector2(-20, 18)
const POD_V := Vector2(54, -40)
const PADS := [[Vector2(-58, 20), 19.0], [Vector2(-20, 18), 11.0], [Vector2(54, -40), 15.0], [Vector2(-32, 58), 11.0]]   # last: Brain Sprouts stage (trivia_show.gd)
const POOLS := [[Vector2(50, -4), 4.2], [Vector2(58, 5), 3.4], [Vector2(46, 7), 3.0]]
const TUBE_A := Vector2(-66, -28)
const TUBE_B := Vector2(-44, -46)

const SAND_C := Color("efd394")
const GRASS_C := Color("4f9e3a")
const ROCK_C := Color("7a6a66")
const BASALT_C := Color("4e4448")
const WOOD := Color("a8743f")
const TRIBES := {
	"root": {"name": "Root Tribe", "a": Color("f2862a"), "b": Color("7a4a26")},
	"leafy": {"name": "Leafy Tribe", "a": Color("6cc04a"), "b": Color("ffd23f")},
	"pod": {"name": "Pod Tribe", "a": Color("c0304a"), "b": Color("7a3aa8")},
}

static var _riv: PackedVector2Array
static var _bed: PackedFloat32Array
static var _dep: PackedFloat32Array
static var _pad_h: PackedFloat32Array
static var _pool_h: PackedFloat32Array
static var _tube_h := Vector2.ZERO
static var _ready_cache := false

var world
var asparagus
var trivia      # Brain Sprouts! quiz show (trivia_show.gd)
var content     # Heirloom Seeds + Hot Sauce Diplomacy (content_quests.gd)
var pyramids    # step pyramids + hang-gliding port (veggie_pyramids.gd)
var folk: Array = []
var chief
var morel
var feast_fire: Node3D
var fires: Array = []
var smoke: CPUParticles3D
var lava: MeshInstance3D
var t := 0.0
var props_body: StaticBody3D
var banner_seen := -100.0
var falls_pts: Array = []    # waterfall lips (debug views)


# ================================================================ height field

static func shore_r(a: float) -> float:
	var r := R0 * (1.0 + 0.07 * sin(3.0 * a + 1.3) + 0.045 * sin(5.0 * a + 0.4) + 0.025 * sin(9.0 * a + 2.0))
	var da := wrapf(a - COVE_A, -PI, PI)
	return r - 30.0 * exp(-da * da / 0.05)


static func _base(x: float, z: float) -> float:
	var d := sqrt(x * x + z * z)
	var s := d / shore_r(atan2(z, x))
	if s >= 1.0:
		return lerpf(0.0, -7.0, clampf((s - 1.0) / 0.12, 0.0, 1.0))
	if s > 0.88:
		return lerpf(2.0, 0.0, (s - 0.88) / 0.12)
	return 2.0 + 3.0 * smoothstep(0.88, 0.55, s) + 1.1 * sin(x * 0.09) * sin(z * 0.11) * smoothstep(0.88, 0.7, s)


static func _volcano(x: float, z: float) -> float:
	var dv := Vector2(x - VC.x, z - VC.y).length()
	if dv >= V_R:
		return 0.0
	var hv := V_H * pow(1.0 - dv / V_R, 1.6)
	var rim := V_H * pow(1.0 - RIM_R / V_R, 1.6)
	if dv < RIM_R:
		hv = lerpf(LAVA_Y - 0.8, rim + 1.0, smoothstep(6.5, RIM_R, dv))
	else:
		hv += 1.4 * exp(-pow((dv - RIM_R) / 2.2, 2.0))
		# jungle terraces on the south flank
		var av := atan2(z - VC.y, x - VC.x)
		var w := clampf(1.0 - absf(wrapf(av - PI * 0.5, -PI, PI)) / 1.25, 0.0, 1.0)
		w = smoothstep(0.0, 0.45, w) * smoothstep(3.0, 6.0, hv) * smoothstep(42.0, 34.0, hv)
		if w > 0.0:
			var f := hv / STEP
			var k := floorf(f)
			var hq := (k + smoothstep(0.72, 1.0, f - k)) * STEP
			hv = lerpf(hv, hq, w)
	return hv


static func raw_height(x: float, z: float) -> float:
	return _base(x, z) + _volcano(x, z)


static func _init_cache() -> void:
	_ready_cache = true
	# river: resample the path every ~3 m; the bed only ever goes downhill
	_riv = PackedVector2Array()
	for i in RIVER.size() - 1:
		var a: Vector2 = RIVER[i]
		var b: Vector2 = RIVER[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 3.0))
		for k in n:
			_riv.append(a.lerp(b, float(k) / n))
	_riv.append(RIVER[RIVER.size() - 1])
	_bed = PackedFloat32Array()
	_dep = PackedFloat32Array()
	var prev := 999.0
	for i in _riv.size():
		var u := float(i) / float(_riv.size() - 1)
		var gorge := 5.0 * smoothstep(0.3, 0.42, u) * smoothstep(0.66, 0.54, u)
		var bh := minf(prev, raw_height(_riv[i].x, _riv[i].y) - 1.4 - gorge)
		if i == _riv.size() - 1:
			bh = -1.2
		bh = maxf(bh, -1.2)
		prev = bh
		_bed.append(bh)
		_dep.append(gorge)
	_pad_h = PackedFloat32Array()
	for pd in PADS:
		_pad_h.append(raw_height(pd[0].x, pd[0].y))
	_pool_h = PackedFloat32Array()
	for pl in POOLS:
		_pool_h.append(raw_height(pl[0].x, pl[0].y))
	_tube_h = Vector2(raw_height(TUBE_A.x, TUBE_A.y), raw_height(TUBE_B.x, TUBE_B.y))


## [distance, bed height, segment index] to the river (or [999,...]).
static func river_at(x: float, z: float) -> Array:
	if not _ready_cache:
		_init_cache()
	if x < 2.0 or x > 42.0 or z < -18.0 or z > 90.0:
		return [999.0, 0.0, -1]
	var best := 999.0
	var bh := 0.0
	var bi := -1
	var p := Vector2(x, z)
	for i in _riv.size() - 1:
		var a := _riv[i]
		var b := _riv[i + 1]
		var ab := b - a
		var tt := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
		var d := p.distance_to(a + ab * tt)
		if d < best:
			best = d
			bh = lerpf(_bed[i], _bed[i + 1], tt)
			bi = i
	return [best, bh, bi]


## Ground height at island-local (x, z).
static func height(x: float, z: float) -> float:
	if not _ready_cache:
		_init_cache()
	var h := raw_height(x, z)
	# village pads
	for i in PADS.size():
		var c: Vector2 = PADS[i][0]
		var r: float = PADS[i][1]
		var dp := Vector2(x - c.x, z - c.y).length()
		if dp < r + 8.0:
			h = lerpf(h, _pad_h[i], smoothstep(r + 8.0, r, dp))
	# lava tube floor
	var ta := TUBE_A
	var tb := TUBE_B
	var ab := tb - ta
	var tq := clampf((Vector2(x, z) - ta).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var td := Vector2(x, z).distance_to(ta + ab * tq)
	if td < 8.0:
		h = lerpf(h, lerpf(_tube_h.x, _tube_h.y, tq), smoothstep(8.0, 4.2, td) * smoothstep(-0.15, 0.05, tq) * smoothstep(1.15, 0.95, tq))
	# hot spring basins
	for i in POOLS.size():
		var c: Vector2 = POOLS[i][0]
		var r: float = POOLS[i][1]
		var dp := Vector2(x - c.x, z - c.y).length()
		if dp < r + 3.0:
			h = lerpf(h, _pool_h[i], smoothstep(r + 3.0, r, dp))
			if dp < r:
				h = _pool_h[i] - 1.1 * (1.0 - (dp / r) * (dp / r))
	# river channel + banks
	var rv := river_at(x, z)
	var rd: float = rv[0]
	if rd < 9.0:
		var bed: float = rv[1]
		var dep: float = _dep[clampi(int(rv[2]), 0, _dep.size() - 1)]
		var inner := 2.4
		var outer := 9.0 if dep < 1.0 else 5.5
		h = lerpf(bed, h, smoothstep(inner, outer, rd))
	return h


func gh(x: float, z: float) -> float:
	return height(x, z)


# ================================================================ build

func build(w) -> void:
	for st in build_steps(w):
		(st as Callable).call()


## Boot time: build() in pieces, in order (a staged boot runs one per frame).
func build_steps(w) -> Array:
	return [_b_ground.bind(w), _b_water, _b_villages, _b_folk, _b_pyramids, _b_shows.bind(w)]


func _b_ground(w) -> void:
	set_process(false)   # until every piece exists
	world = w
	position += OFFSET
	props_body = StaticBody3D.new()
	props_body.name = "VeggieProps"
	add_child(props_body)
	_terrain()


func _b_water() -> void:
	_river()
	_volcano_bits()
	_stairs()
	_springs()
	_tube()
	_bridge()


func _b_villages() -> void:
	_villages()
	_cove()
	_plants()


func _b_folk() -> void:
	_folk()
	GM.bake(self)


func _b_pyramids() -> void:
	pyramids = PyramidScript.new()
	add_child(pyramids)
	pyramids.build(self)


func _b_shows(w) -> void:
	trivia = TriviaScript.new()
	add_child(trivia)
	trivia.build(self)
	content = ContentScript.new()
	add_child(content)
	content.setup(self)
	asparagus = AsparagusScript.new()
	asparagus.name = "AsparagusIslet"
	asparagus.position = position + ISLET
	w.add_child(asparagus)
	asparagus.build(w)
	set_process(true)
	if "--vperf" in OS.get_cmdline_user_args():
		_vperf.call_deferred()


func _terrain() -> void:
	var stp := 2.0
	var half := 106.0
	var n := int(half * 2.0 / stp) + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			hs[j * n + i] = height(-half + i * stp, -half + j * stp)
	var sts: Array = []
	for k in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)
	var counts := [0, 0, 0, 0]
	for j in n - 1:
		for i in n - 1:
			var h00 := hs[j * n + i]
			var h10 := hs[j * n + i + 1]
			var h01 := hs[(j + 1) * n + i]
			var h11 := hs[(j + 1) * n + i + 1]
			if h00 < -4.0 and h10 < -4.0 and h01 < -4.0 and h11 < -4.0:
				continue
			var x0 := -half + i * stp
			var z0 := -half + j * stp
			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x0 + stp, h10, z0)
			var p01 := Vector3(x0, h01, z0 + stp)
			var p11 := Vector3(x0 + stp, h11, z0 + stp)
			var qn := (p11 - p00).cross(p10 - p01).normalized()
			if qn.y < 0.0:
				qn = -qn
			var ha := (h00 + h10 + h01 + h11) * 0.25
			var kd := 0
			if qn.y < 0.72:
				kd = 2
			elif ha < 2.1:
				kd = 1
			if ha > 40.0 and kd != 1:
				kd = 3
			for tri in [[p00, p10, p11, i, j, i + 1, j, i + 1, j + 1], [p00, p11, p01, i, j, i + 1, j + 1, i, j + 1]]:
				var st: SurfaceTool = sts[kd]
				counts[kd] += 1
				for q in 3:
					var v: Vector3 = tri[q]
					st.set_normal(_vnorm(hs, n, int(tri[3 + q * 2]), int(tri[4 + q * 2]), stp))
					st.add_vertex(v)
	var cols := [GRASS_C, SAND_C, ROCK_C, BASALT_C]
	var kinds := [0, 1, 2, 2]
	for k in 4:
		if counts[k] == 0:
			continue
		var mesh: ArrayMesh = (sts[k] as SurfaceTool).commit()
		var body := StaticBody3D.new()
		body.name = "VeggieTerrain%d" % k
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Toon.terrain_mat(cols[k], kinds[k])
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		add_child(body)
		mi.set_instance_shader_parameter("y0", 0.0)
		if k == 0:
			body.set_meta("grassy", true)


static func _vnorm(hs: PackedFloat32Array, n: int, i: int, j: int, stp: float) -> Vector3:
	var il := maxi(0, i - 1)
	var ir := mini(n - 1, i + 1)
	var jd := maxi(0, j - 1)
	var ju := mini(n - 1, j + 1)
	var dx := hs[j * n + ir] - hs[j * n + il]
	var dz := hs[ju * n + i] - hs[jd * n + i]
	return Vector3(-dx / (stp * (ir - il)), 1.0, -dz / (stp * (ju - jd))).normalized()


func _solid_cyl(pos: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = pos + Vector3(0, h * 0.5, 0)
	props_body.add_child(cs)


func _solid_box(pos: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation.y = rot_y
	props_body.add_child(cs)


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


# ================================================================ water

static var _river_mat: ShaderMaterial
static var _falls_mat: ShaderMaterial

static func river_mat() -> ShaderMaterial:
	if _river_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 a : source_color = vec3(0.42, 0.78, 0.95);
uniform vec3 b : source_color = vec3(0.26, 0.58, 0.88);
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	float n = vn(vec2(UV.x * 5.0, UV.y * 0.6 - TIME * 1.6));
	float n2 = vn(vec2(UV.x * 9.0 + 3.0, UV.y * 1.1 - TIME * 2.4));
	vec3 c = mix(b, a, step(0.5, n));
	c = mix(c, vec3(0.96, 0.99, 1.0), step(0.78, n2));
	c = mix(c, vec3(0.96, 0.99, 1.0), step(0.42, abs(UV.x - 0.5)) * step(0.4, n));
	ALBEDO = c;
}
"""
		_river_mat = ShaderMaterial.new()
		_river_mat.shader = sh
	return _river_mat


func _river() -> void:
	if not _ready_cache:
		_init_cache()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vacc := 0.0
	for i in _riv.size() - 1:
		var a := Vector3(_riv[i].x, _bed[i] + 0.5, _riv[i].y)
		var b := Vector3(_riv[i + 1].x, _bed[i + 1] + 0.5, _riv[i + 1].y)
		var dir := (b - a)
		var side := Vector3(-dir.z, 0, dir.x).normalized() * 2.6
		var v0 := vacc
		vacc += dir.length()
		for q in [[a - side, Vector2(0, v0)], [b - side, Vector2(0, vacc)], [b + side, Vector2(1, vacc)], [a - side, Vector2(0, v0)], [b + side, Vector2(1, vacc)], [a + side, Vector2(1, v0)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(q[1])
			st.add_vertex(q[0])
		if _bed[i] - _bed[i + 1] > 2.5:
			falls_pts.append([a, b])
			var wfn := Node3D.new()   # Sfx ambience: waterfall roar
			wfn.position = b
			wfn.add_to_group("audio_waterfall")
			add_child(wfn)
	var mi := MeshInstance3D.new()
	mi.name = "River"
	mi.mesh = st.commit()
	mi.material_override = river_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# foam puffs at the foot of each drop (the falls themselves are the steep ribbon)
	for fp in falls_pts:
		var foot: Vector3 = fp[1]
		for k in 5:
			var ang := k * TAU / 5.0
			_ball(self, 0.7 + 0.2 * (k % 2), Color("f4f8ff"), foot + Vector3(cos(ang) * 1.6, 0.05, sin(ang) * 1.6), Vector3(1, 0.5, 1), false)


# ================================================================ volcano

func _volcano_bits() -> void:
	var c := Vector3(VC.x, height(VC.x, VC.y) + 0.75, VC.y)   # lava sits just above the crater floor
	lava = MeshInstance3D.new()
	lava.name = "Lava"
	lava.mesh = Toon.cyl_mesh(7.6, 7.6, 0.3, 24)
	lava.material_override = Toon.mat(Color("ff6a1e"), false, 2.6)
	lava.position = c
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lava)
	lava.add_to_group("audio_lava")   # Sfx ambience: bubbling lava loop
	for k in 4:
		var a := k * 1.7
		var blob := _ball(lava, 0.9, Color("ffb03a"), Vector3(cos(a) * 3.5, 0.2, sin(a) * 3.0), Vector3(1, 0.5, 1), false)
		blob.material_override = Toon.mat(Color("ffb03a"), false, 3.0)
		blob.name = "Blob%d" % k
	# lava burns (and bounces Wren out, Mario style)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 7.4
	sh.height = 1.6
	cs.shape = sh
	area.add_child(cs)
	area.position = c
	add_child(area)
	area.body_entered.connect(_on_lava)
	# glowing fissures down the north flank
	for k in 3:
		var a := -PI * 0.5 + (k - 1) * 0.5
		var prev := Vector3.ZERO
		for s in 7:
			var d := RIM_R + 2.0 + s * 6.5
			var x := VC.x + cos(a + sin(s * 0.9) * 0.08) * d
			var z := VC.y + sin(a + sin(s * 0.9) * 0.08) * d
			var p := Vector3(x, height(x, z) + 0.08, z)
			if s > 0:
				var seg := p - prev
				var m := Toon.box(self, Vector3(0.5, 0.12, seg.length() + 0.3), Color("ff7a2a"), (p + prev) * 0.5, Vector3.ZERO, false)
				_aim(m, (p + prev) * 0.5, p)
				m.material_override = Toon.mat(Color("ff7a2a"), false, 2.2)
			prev = p
	# smoke column, drifting downwind
	smoke = CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 26
	smoke.lifetime = 11.0
	smoke.preprocess = 11.0
	var pm := Toon.sphere_mesh(1.0, 1.7, 8, 4)
	# puffs dither away close to the lens, so gliding through them never blinds the view
	var smat := Toon.mat(Color("b8b0b8"), false).duplicate() as StandardMaterial3D
	smat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	smat.distance_fade_min_distance = 7.0
	smat.distance_fade_max_distance = 20.0
	pm.material = smat
	smoke.mesh = pm
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 4.0
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.initial_velocity_min = 2.4
	smoke.initial_velocity_max = 3.6
	smoke.gravity = Vector3(0.6, 0.15, 0.2)
	smoke.scale_amount_min = 2.4
	smoke.scale_amount_max = 3.8
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(0.5, 1.6))
	curve.add_point(Vector2(1, 2.6))
	smoke.scale_amount_curve = curve
	smoke.position = c + Vector3(0, 2.0, 0)
	smoke.visibility_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 90, 120))
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)
	# the lookout on the south rim
	var lp := Vector3(VC.x, 0, VC.y + RIM_R + 1.6)
	lp.y = height(lp.x, lp.z)
	Toon.box(self, Vector3(4.4, 0.3, 3.6), WOOD, lp + Vector3(0, 0.3, 0))
	_solid_box(lp + Vector3(0, 0.3, 0), Vector3(4.4, 0.3, 3.6))
	for sx in [-1.0, 1.0]:
		Toon.cyl(self, 0.12, 0.14, 3.4, WOOD.darkened(0.2), lp + Vector3(2.0 * sx, 1.7, 1.6))
	Toon.cyl(self, 0.06, 0.06, 5.0, WOOD.darkened(0.3), lp + Vector3(-1.9, 2.5, -1.5))
	Toon.box(self, Vector3(0.05, 1.0, 1.6), Color("f4efe2"), lp + Vector3(-1.9, 4.4, -0.7))
	PropsScript.signpost(self, lp + Vector3(1.4, 0.45, 1.2), "Lookout Sign", ["VOLCANO LOOKOUT. Elevation: VERY.", "Rules: 1. No pushing. 2. No looking down. 3. Seriously, don't look down."], 0)


func _on_lava(b: Node) -> void:
	if b != Game.player:
		return
	if Game.hazard(2, b.global_position + Vector3(0, -1, 0)):
		return   # gentle overworld (gentle agent): a "Whoops!" poof instead of a burn
	if "velocity" in b:
		b.velocity = Vector3(randf_range(-3, 3), 17.0, randf_range(-3, 3)) + (global_position + Vector3(VC.x, 0, VC.y + 14) - b.global_position).normalized() * 6.0
	Game.hud.toast("YOWCH! Lava is hot! (Who knew?)", 2.5)


## Wooden switchback stairs up the steep top of the cone (south face).
func _stairs() -> void:
	var pts: Array = []
	var dvs := [40.0, 33.0, 27.0, 22.0, 17.5, 13.6]
	for i in dvs.size():
		var sx := -4.5 if i % 2 == 0 else 4.5
		if i == dvs.size() - 1:
			sx = 0.0
		var x: float = VC.x + sx
		var z: float = VC.y + dvs[i]
		pts.append(Vector3(x, height(x, z) + 0.35, z))
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		Toon.ramp(self, a, b, 2.2, WOOD)
		for e in [a, b]:
			Toon.cyl(self, 0.1, 0.12, 1.4, WOOD.darkened(0.25), e + Vector3(1.1, 0.4, 0))
			Toon.cyl(self, 0.1, 0.12, 1.4, WOOD.darkened(0.25), e + Vector3(-1.1, 0.4, 0))


# ================================================================ springs, tube, bridge

func _springs() -> void:
	for i in POOLS.size():
		var c: Vector2 = POOLS[i][0]
		var r: float = POOLS[i][1]
		var y: float = _pool_h[i] - 0.35
		var w := Toon.cyl(self, r - 0.1, r - 0.1, 0.1, Color("8fe8d8"), Vector3(c.x, y, c.y), Vector3.ZERO, false, 20)
		w.material_override = Toon.mat(Color("8fe8d8"), false, 0.35)
		w.add_to_group("audio_spring")   # Sfx ambience: bubbling spring
		for k in 7:
			var a := k * TAU / 7.0 + i
			Toon.rock(self, Vector3(c.x + cos(a) * (r + 0.4), _pool_h[i] - 0.1, c.y + sin(a) * (r + 0.4)), 0.6, ROCK_C.lightened(0.1), 0.6)
		var steam := CPUParticles3D.new()
		steam.amount = 5
		steam.lifetime = 3.5
		steam.preprocess = 3.5
		var pm := Toon.sphere_mesh(0.6, 1.0, 6, 3)
		pm.material = Toon.mat(Color("f4f6fa"), false)
		steam.mesh = pm
		steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		steam.emission_sphere_radius = r * 0.6
		steam.direction = Vector3.UP
		steam.initial_velocity_min = 0.6
		steam.initial_velocity_max = 1.1
		steam.gravity = Vector3(0, 0.2, 0)
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.3))
		curve.add_point(Vector2(0.4, 1.0))
		curve.add_point(Vector2(1, 0.0))
		steam.scale_amount_curve = curve
		steam.position = Vector3(c.x, y + 0.2, c.y)
		steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(steam)
	PropsScript.signpost(self, _at(44, -10) + Vector3(0, 0, 0), "Hot Springs", ["HOT SPRINGS. Soak your stems!", "(Scrawled underneath:) NO BOILING. We have lost three potatoes this way."], 200)


## A lava tube: a rocky arch tunnel up the volcano's west flank, warm cracks
## glowing in the floor, and a chest at the top end.
func _tube() -> void:
	var a3 := Vector3(TUBE_A.x, _tube_h.x, TUBE_A.y)
	var b3 := Vector3(TUBE_B.x, _tube_h.y, TUBE_B.y)
	var dir := (b3 - a3)
	var ln := Vector2(dir.x, dir.z).length()
	var fwd := Vector3(dir.x, 0, dir.z).normalized()
	var yaw := atan2(fwd.x, fwd.z)
	var side := fwd.cross(Vector3.UP)
	# a smooth basalt half-pipe (outer shell, inner wall, end rims): one mesh + trimesh
	var b := GM.begin()
	var ri := 3.4
	var ro := 5.0
	var segs := 14
	var rings := maxi(2, int(ln / 2.0))
	var col := BASALT_C
	for k in rings:
		var c0 := a3.lerp(b3, float(k) / rings)
		var c1 := a3.lerp(b3, float(k + 1) / rings)
		for j in segs:
			var t0 := lerpf(-0.3, PI + 0.3, float(j) / segs)
			var t1 := lerpf(-0.3, PI + 0.3, float(j + 1) / segs)
			var d0 := side * cos(t0) + Vector3.UP * sin(t0)
			var d1 := side * cos(t1) + Vector3.UP * sin(t1)
			var wob0 := 1.0 + 0.06 * sin(k * 1.7 + j * 2.3)
			var wob1 := 1.0 + 0.06 * sin((k + 1) * 1.7 + j * 2.3)
			_tri_facing(b, c0 + d0 * ro * wob0, c1 + d0 * ro * wob1, c1 + d1 * ro * wob1, d0 + d1, col)
			_tri_facing(b, c0 + d0 * ro * wob0, c1 + d1 * ro * wob1, c0 + d1 * ro * wob0, d0 + d1, col)
			_tri_facing(b, c0 + d0 * ri, c1 + d0 * ri, c1 + d1 * ri, -(d0 + d1), col.lightened(0.06))
			_tri_facing(b, c0 + d0 * ri, c1 + d1 * ri, c0 + d1 * ri, -(d0 + d1), col.lightened(0.06))
			if k == 0 or k == rings - 1:
				var cc := c0 if k == 0 else c1
				var wb := wob0 if k == 0 else wob1
				var nf := -fwd if k == 0 else fwd
				_tri_facing(b, cc + d0 * ri, cc + d0 * ro * wb, cc + d1 * ro * wb, nf, ROCK_C)
				_tri_facing(b, cc + d0 * ri, cc + d1 * ro * wb, cc + d1 * ri, nf, ROCK_C)
	var mesh := GM.commit(b)
	var body := StaticBody3D.new()
	body.name = "LavaTube"
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = GM.vmat(true)
	body.add_child(mi)
	var tcs := CollisionShape3D.new()
	tcs.shape = mesh.create_trimesh_shape()
	body.add_child(tcs)
	add_child(body)
	# mossy cap along the ridge so it belongs to the jungle
	for k in 4:
		var mc := a3.lerp(b3, (k + 0.5) / 4.0) + Vector3(0, ro - 0.3, 0)
		var moss := _ball(self, 1.6, GRASS_C.darkened(0.1), mc, Vector3(1.4, 0.35, 1.8))
		moss.rotation.y = yaw
	# glowing cracks along the floor
	for sx in [-1.0, 1.0]:
		var m := Toon.box(self, Vector3(0.35, 0.1, ln), Color("ff7a2a"), (a3 + b3) * 0.5 + side * 1.6 * sx + Vector3(0, 0.08, 0), Vector3.ZERO, false)
		_aim(m, (a3 + b3) * 0.5 + side * 1.6 * sx + Vector3(0, 0.08, 0), b3 + side * 1.6 * sx + Vector3(0, 0.08, 0))
		m.material_override = Toon.mat(Color("ff7a2a"), false, 2.0)
	PropsScript.chest(self, b3 - fwd * 2.5 + Vector3(0, 0.05, 0), "vg_tube", {"glass": 50}, yaw + PI)
	PropsScript.signpost(self, a3 - fwd * 2.0 + side * 3.6, "Spooky Sign", ["LAVA TUBE. Warm. Dark. Probably fine.", "Root Tribe Note: whoever keeps hiding treasure in here, PLEASE stop. It's making the scouts brave."], rad_to_deg(yaw) + 180.0)


## Place `n` (a direct child) at local `at`, its -Z pointing at local `to`.
func _aim(n: Node3D, at: Vector3, to: Vector3) -> void:
	n.transform = Transform3D(Basis.looking_at(to - at, Vector3.UP), at)


static func _tri_facing(b: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, want: Vector3, col: Color) -> void:
	var n := (p2 - p0).cross(p1 - p0)
	if n.dot(want) < 0.0:
		GM.tri(b, p0, p2, p1, col)
	else:
		GM.tri(b, p0, p1, p2, col)


## A rope bridge over the river gorge (below the waterfall).
func _bridge() -> void:
	if not _ready_cache:
		_init_cache()
	var mid := int(_riv.size() * 0.48)
	var p := _riv[mid]
	var q := _riv[mid + 1]
	var along := (q - p).normalized()
	var perp := Vector2(-along.y, along.x)
	var e0v := p + perp * 9.5
	var e1v := p - perp * 9.5
	var e0 := Vector3(e0v.x, raw_height(e0v.x, e0v.y) + 0.25, e0v.y)
	var e1 := Vector3(e1v.x, raw_height(e1v.x, e1v.y) + 0.25, e1v.y)
	var n := 12
	var prev := e0
	for k in n + 1:
		var u := float(k) / n
		var pt := e0.lerp(e1, u) - Vector3(0, sin(u * PI) * 1.1, 0)
		if k > 0:
			var seg := pt - prev
			var c := (pt + prev) * 0.5
			var plank := Toon.box(self, Vector3(2.2, 0.14, seg.length() * 0.85), Color("b98a52") if k % 2 == 0 else Color("a8743f"), c)
			_aim(plank, c, pt)
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(2.2, 0.3, seg.length() + 0.1)
			cs.shape = sh
			cs.transform = plank.transform
			props_body.add_child(cs)
			# rope rails
			var sd := Vector3(perp.x * 0.0, 0, 0)
			var right := (pt - prev).cross(Vector3.UP).normalized()
			for sx in [-1.0, 1.0]:
				var r0: Vector3 = prev + right * 1.15 * sx + Vector3(0, 1.0, 0)
				var r1: Vector3 = pt + right * 1.15 * sx + Vector3(0, 1.0, 0)
				var rope := Toon.cyl(self, 0.04, 0.04, r0.distance_to(r1), Color("d9c08a"), (r0 + r1) * 0.5 + sd, Vector3.ZERO, true, 5)
				_aim(rope, (r0 + r1) * 0.5, r1)
				rope.rotate_object_local(Vector3.RIGHT, PI * 0.5)
				if k % 3 == 0:
					Toon.cyl(self, 0.03, 0.03, 1.0, Color("d9c08a"), pt + right * 1.15 * sx + Vector3(0, 0.5, 0), Vector3.ZERO, true, 4)
		prev = pt
	for e in [e0, e1]:
		var right := (e1 - e0).cross(Vector3.UP).normalized()
		for sx in [-1.0, 1.0]:
			Toon.cyl(self, 0.16, 0.2, 2.0, WOOD.darkened(0.25), e + right * 1.3 * sx + Vector3(0, 0.8, 0))
			_solid_cyl(e + right * 1.3 * sx - Vector3(0, 0.2, 0), 0.2, 2.0)
	set_meta("bridge", [e0, e1])
	if "--vbridge" in OS.get_cmdline_user_args():
		_vbridge_ray.call_deferred((e0 + e1) * 0.5)
		print("VBRIDGE e0=", e0, " e1=", e1, " mid river=", p, " bed=", _bed[mid], " h(mid)=", height(p.x, p.y), " riv n=", _riv.size(), " falls=", falls_pts.size())


# ================================================================ villages

func _hut(c: Vector3, tribe: String, rot_y: float, unfinished: bool = false) -> void:
	var tc: Dictionary = TRIBES[tribe]
	var door := Vector3(sin(rot_y), 0, cos(rot_y))
	match tribe:
		"root":   # earthy burrow mound with a round door
			_ball(self, 2.6, Color("9a6a3e"), c + Vector3(0, 0.4, 0), Vector3(1, 0.85, 1))
			_ball(self, 1.1, Color("6cc04a"), c + Vector3(0, 2.4, 0), Vector3(1.3, 0.45, 1.3))
			Toon.cyl(self, 0.9, 0.9, 0.2, Color("3a2416"), c + door * 2.35 + Vector3(0, 0.85, 0), Vector3(90, rad_to_deg(rot_y), 0), false)
			Toon.add_mesh(self, Toon.torus_mesh(0.85, 1.08), tc["a"], c + door * 2.4 + Vector3(0, 0.85, 0), Vector3(90, rad_to_deg(rot_y), 0))
			_solid_cyl(c - Vector3(0, 0.5, 0), 2.4, 2.8)
		"leafy":  # round hut, big leaf roof
			Toon.cyl(self, 1.9, 2.0, 2.0, Color("e6d2a0"), c + Vector3(0, 1.0, 0))
			if not unfinished:
				# solid leaf roof: the camera boom stops at it instead of clipping inside
				Toon.solid(self, Toon.cyl_mesh(0.0, 3.0, 2.0, 16), tc["a"], c + Vector3(0, 3.0, 0))
				_ball(self, 0.3, tc["b"], c + Vector3(0, 4.05, 0))
			Toon.box(self, Vector3(1.0, 1.5, 0.2), Color("3a2416"), c + door * 1.95 + Vector3(0, 0.75, 0), Vector3(0, rad_to_deg(rot_y), 0), false)
			_solid_cyl(c, 2.0, 2.2)
		"pod":    # long pod-shaped dome on its side
			var pod := _ball(self, 1.7, Color("7cc24a"), c + Vector3(0, 0.75, 0), Vector3(1.5, 0.85, 1.0))
			pod.rotation.y = rot_y + PI * 0.5
			var seam := _ball(self, 1.72, tc["b"], c + Vector3(0, 0.75, 0), Vector3(1.52, 0.86, 0.12))
			seam.rotation.y = rot_y + PI * 0.5
			Toon.cyl(self, 0.12, 0.16, 0.5, tc["a"], c + Vector3(0, 2.1, 0), Vector3(0, 0, 25))
			Toon.box(self, Vector3(0.9, 1.3, 0.2), Color("2a1a2a"), c + door * 1.66 + Vector3(0, 0.65, 0), Vector3(0, rad_to_deg(rot_y), 0), false)
			_solid_cyl(c, 1.7, 2.0)
	if unfinished:
		for k in 4:
			var a := k * TAU / 4.0 + 0.4
			Toon.cyl(self, 0.1, 0.12, 3.0, WOOD, c + Vector3(cos(a) * 2.0, 1.5, sin(a) * 2.0))


func _banner(c: Vector3, tribe: String) -> void:
	var tc: Dictionary = TRIBES[tribe]
	Toon.cyl(self, 0.14, 0.18, 6.0, WOOD.darkened(0.15), c + Vector3(0, 3.0, 0))
	_solid_cyl(c, 0.2, 6.0)
	var b := GM.begin()
	GM.add(b, Toon.box_mesh(Vector3(0.06, 2.2, 1.5)), GM.xf(Vector3(0, 0, 0.82)), tc["a"])
	GM.add(b, Toon.box_mesh(Vector3(0.08, 0.3, 1.52)), GM.xf(Vector3(0, -1.0, 0.82)), tc["b"])
	match tribe:
		"root":
			GM.add(b, Toon.cyl_mesh(0.32, 0.0, 0.9, 8), GM.xf(Vector3(0.06, 0.1, 0.82)), Color("fff2d0"))
		"leafy":
			GM.add(b, Toon.sphere_mesh(0.4, 0.8, 8, 4), GM.xf(Vector3(0.06, 0.2, 0.82), Vector3(0, 0, 25), Vector3(0.3, 1.0, 0.6)), Color("fff2d0"))
		"pod":
			for k in 3:
				GM.add(b, Toon.sphere_mesh(0.17, 0.34, 8, 4), GM.xf(Vector3(0.06, 0.45 - k * 0.38, 0.82)), Color("fff2d0"))
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(b)
	mi.material_override = GM.sway_mat()
	mi.position = c + Vector3(0, 4.7, 0)
	mi.rotation.y = randf() * TAU
	add_child(mi)


func _fire(c: Vector3, big: bool = false) -> Node3D:
	for k in 7:
		var a := k * TAU / 7.0
		Toon.rock(self, c + Vector3(cos(a) * 1.1, 0.15, sin(a) * 1.1), 0.32, Color("8d8a99"), 0.7)
	for k in 3:
		Toon.cyl(self, 0.12, 0.12, 1.6, Color("6b4423"), c + Vector3(0, 0.2, 0), Vector3(90, k * 60, 0))
	var f := Node3D.new()
	f.name = "Fire"
	f.position = c + Vector3(0, 0.3, 0)
	f.add_to_group("douse_fire")   # Spout's spray puts it out for a while (waterpack.gd)
	add_child(f)
	var s := 1.5 if big else 1.0
	var o := Toon.cyl(f, 0.0, 0.55 * s, 1.4 * s, Color("ff8a2a"), Vector3(0, 0.7 * s, 0), Vector3.ZERO, false, 8)
	o.material_override = Toon.mat(Color("ff8a2a"), false, 2.2)
	var i := Toon.cyl(f, 0.0, 0.32 * s, 0.9 * s, Color("ffe04a"), Vector3(0, 0.45 * s, 0.05), Vector3.ZERO, false, 8)
	i.material_override = Toon.mat(Color("ffe04a"), false, 2.6)
	f.add_to_group("audio_fire")   # Sfx ambience: crackle loop (silent while hidden)
	fires.append(f)
	return f


func _pot(c: Vector3) -> void:
	for k in 3:
		var a := k * TAU / 3.0
		Toon.cyl(self, 0.05, 0.05, 2.2, WOOD.darkened(0.3), c + Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6), Vector3(cos(a + PI * 0.5) * 16.0, 0, sin(a + PI * 0.5) * 16.0))
	_ball(self, 0.55, Color("3a3440"), c + Vector3(0, 1.0, 0), Vector3(1, 0.8, 1))
	var soup := Toon.cyl(self, 0.45, 0.45, 0.05, Color("e8a83a"), c + Vector3(0, 1.38, 0), Vector3.ZERO, false)
	soup.material_override = Toon.mat(Color("e8a83a"), false, 0.4)


func _woodpile(c: Vector3) -> void:
	for k in 5:
		Toon.cyl(self, 0.16, 0.16, 1.6, Color("8a5a2b"), c + Vector3((k % 3 - 1) * 0.34, 0.18 + (k / 3) * 0.3, 0), Vector3(90, 0, 0), true, 8)


func _drum(c: Vector3) -> void:
	Toon.cyl(self, 0.5, 0.45, 0.9, Color("b5653a"), c + Vector3(0, 0.45, 0))
	Toon.cyl(self, 0.52, 0.52, 0.06, Color("f2e0b8"), c + Vector3(0, 0.92, 0))
	_solid_cyl(c, 0.5, 0.95)


func _villages() -> void:
	# --- Root Tribe: burrows in the west lowlands
	var rc := _at(ROOT_V.x, ROOT_V.y)
	for k in 5:
		var a := k * TAU / 5.0 + 0.3
		var p := _at(ROOT_V.x + cos(a) * 12.0, ROOT_V.y + sin(a) * 12.0)
		_hut(p, "root", atan2(-cos(a), -sin(a)), k == 4)
	_banner(rc + Vector3(4.0, 0, -3.5), "root")
	feast_fire = _fire(rc, true)
	feast_fire.visible = Game.flag("vg_done")   # it went out...
	_pot(rc + Vector3(3.2, 0, 2.0))
	_woodpile(_at(ROOT_V.x - 9, ROOT_V.y + 14))
	_drum(rc + Vector3(-5.0, 0, 3.5))
	# long feast table
	Toon.box(self, Vector3(6.0, 0.25, 1.4), WOOD, rc + Vector3(0, 0.8, -6.0))
	for sx in [-1.0, 1.0]:
		Toon.box(self, Vector3(0.3, 0.8, 1.2), WOOD.darkened(0.2), rc + Vector3(2.6 * sx, 0.4, -6.0))
	_solid_box(rc + Vector3(0, 0.5, -6.0), Vector3(6.0, 1.0, 1.4))
	# --- Leafy Tribe: up on the jungle terraces
	var lc := _at(LEAFY_V.x, LEAFY_V.y)
	for k in 3:
		var a := k * TAU / 3.0 + 1.2
		var p := _at(LEAFY_V.x + cos(a) * 7.0, LEAFY_V.y + sin(a) * 7.0)
		_hut(p, "leafy", atan2(-cos(a), -sin(a)), k == 2)
	_banner(lc + Vector3(2.5, 0, 3.0), "leafy")
	_fire(lc + Vector3(-1.0, 0, 1.0))
	_drum(lc + Vector3(3.5, 0, -1.5))
	# terrace garden: (non-sentient) lettuces in neat rows. Probably non-sentient.
	for row in 3:
		var rp := _at(LEAFY_V.x - 5.0 + row * 1.6, LEAFY_V.y - 7.0)
		Toon.box(self, Vector3(1.1, 0.25, 5.0), Color("7a5432"), rp + Vector3(0, 0.1, 0), Vector3.ZERO, false)
		for k in 4:
			_ball(self, 0.32, Color("8fd14f") if (row + k) % 2 == 0 else Color("6cc04a"), rp + Vector3(0, 0.35, -1.8 + k * 1.2), Vector3(1, 0.7, 1))
	# --- Pod Tribe: pod domes in the north-east
	var pc := _at(POD_V.x, POD_V.y)
	for k in 4:
		var a := k * TAU / 4.0 + 0.8
		var p := _at(POD_V.x + cos(a) * 9.5, POD_V.y + sin(a) * 9.5)
		_hut(p, "pod", atan2(-cos(a), -sin(a)), k == 3)
	_banner(pc + Vector3(-3.0, 0, 3.0), "pod")
	_fire(pc)
	_pot(pc + Vector3(2.6, 0, -1.8))
	_woodpile(_at(POD_V.x + 12, POD_V.y + 6))
	_drum(pc + Vector3(-3.2, 0, -2.5))
	# signposts between the villages (friendly rivalry)
	PropsScript.signpost(self, _at(-38, 34), "Root Tribe Sign", ["ROOT TRIBE. Est. a long time ago, underground.", "\"We were here FIRST. We were here before the ground, basically.\""], 30)
	PropsScript.signpost(self, _at(-6, 28), "Leafy Tribe Sign", ["LEAFY TRIBE. Highest village on the island!", "(A carrot has added: \"except the LOOKOUT. Nice try.\")"], 160)
	PropsScript.signpost(self, _at(42, -46), "Pod Tribe Sign", ["POD TRIBE. Peas. Peppers. Pals.", "\"Leafies and Roots welcome! Bring snacks. Leave the snacks. Go.\""], 250)


func _cove() -> void:
	# fishing rocks round the shore
	for a in [0.35, 2.55, 1.66, 3.6]:
		var r := shore_r(a) + 1.5
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		Toon.rock(self, p + Vector3(0, 0.3, 0), 2.0, ROCK_C, 0.75)
	# beached canoes on the cove sand
	for k in 2:
		var a := COVE_A + (k - 0.5) * 0.18
		var r := shore_r(a) - 5.0
		var p := _at(cos(a) * r, sin(a) * r)
		var c := MeshInstance3D.new()
		c.mesh = Folk.prop_mesh("canoe")
		c.material_override = GM.vmat(true)
		c.position = p + Vector3(0, 0.15, 0)
		c.rotation.y = a + 0.4
		add_child(c)


## Jungle trees, ferns and boulders: MultiMesh (a handful of draw calls).
func _plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7727
	var trees: Array = []
	var ferns: Array = []
	var rocks: Array = []
	var palms := 0
	var tries := 0
	while tries < 1600:
		tries += 1
		var x := rng.randf_range(-100, 100)
		var z := rng.randf_range(-100, 100)
		var d := sqrt(x * x + z * z)
		var s := d / shore_r(atan2(z, x))
		if s > 0.97:
			continue
		var h := height(x, z)
		var nrm := Vector3(height(x - 1, z) - height(x + 1, z), 2.0, height(x, z - 1) - height(x, z + 1)).normalized()
		if _blocked(x, z):
			continue
		if s > 0.82 and h < 2.6 and palms < 11 and rng.randf() < 0.4:
			Toon.palm(self, Vector3(x, h, z), rng.randf_range(5.0, 7.5), 18)
			palms += 1
			continue
		if h < 2.5 or h > 38.0:
			if h > 38.0 and nrm.y > 0.6 and rocks.size() < 40 and rng.randf() < 0.3:
				rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.8)), Vector3(x, h - 0.2, z)))
			continue
		if nrm.y < 0.8:
			if rocks.size() < 40 and rng.randf() < 0.25:
				rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.6)), Vector3(x, h - 0.2, z)))
			continue
		if trees.size() < 70 and rng.randf() < 0.55:
			var sc := rng.randf_range(0.85, 1.35)
			trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, h - 0.1, z)))
			_solid_cyl(Vector3(x, h - 0.2, z), 0.4 * sc, 3.0 * sc)
		elif ferns.size() < 45:   # readability pass: calmer forest floor (was 80)
			ferns.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), Vector3(x, h - 0.05, z)))
	_multi(_tree_mesh(), trees, GM.sway_mat())
	_multi(_fern_mesh(), ferns, GM.sway_mat(), false)
	_multi(_rock_mesh(), rocks, GM.vmat(true))


func _blocked(x: float, z: float) -> bool:
	for pd in PADS:
		var c: Vector2 = pd[0]
		if Vector2(x - c.x, z - c.y).length() < float(pd[1]) + 2.0:
			return true
	for pl in POOLS:
		var c2: Vector2 = pl[0]
		if Vector2(x - c2.x, z - c2.y).length() < float(pl[1]) + 3.0:
			return true
	if float(river_at(x, z)[0]) < 6.0:
		return true
	if PyramidScript.blocked(x, z):
		return true
	var ab := TUBE_B - TUBE_A
	var tq := clampf((Vector2(x, z) - TUBE_A).dot(ab) / ab.length_squared(), 0.0, 1.0)
	if Vector2(x, z).distance_to(TUBE_A + ab * tq) < 7.0:
		return true
	# stairs corridor + volcano path
	if absf(x - VC.x) < 8.0 and z > VC.y and z < VC.y + 44.0:
		return true
	var da := wrapf(atan2(z, x) - COVE_A, -PI, PI)
	if absf(da) < 0.3 and sqrt(x * x + z * z) > 50.0:
		return true   # keep the cove beach open
	return false


func _multi(mesh: Mesh, xfs: Array, mat: Material, shadow: bool = true) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


static func _tree_mesh() -> ArrayMesh:
	var b := GM.begin()
	GM.add(b, Toon.cyl_mesh(0.28, 0.4, 3.6, 7), GM.xf(Vector3(0, 1.8, 0)), Color("7a5432"))
	GM.add(b, Toon.sphere_mesh(1.9, 2.6, 8, 4), GM.xf(Vector3(0, 4.2, 0)), Color("3f8f3a"))
	GM.add(b, Toon.sphere_mesh(1.3, 1.8, 7, 3), GM.xf(Vector3(1.2, 3.6, 0.5)), Color("4fa83d"))
	GM.add(b, Toon.sphere_mesh(1.2, 1.6, 7, 3), GM.xf(Vector3(-1.0, 3.8, -0.7)), Color("357f33"))
	return GM.commit(b)


static func _fern_mesh() -> ArrayMesh:
	var b := GM.begin()
	for k in 4:
		var a := k * TAU / 4.0
		GM.add(b, Toon.sphere_mesh(0.22, 0.44, 5, 2), GM.xf(Vector3(cos(a) * 0.45, 0.35, sin(a) * 0.45), Vector3(0, -rad_to_deg(a), 40), Vector3(2.8, 0.35, 1.0)), Color("5fb348") if k % 2 == 0 else Color("4a9a3a"))
	return GM.commit(b)


static func _rock_mesh() -> ArrayMesh:
	var b := GM.begin()
	GM.add(b, Toon.sphere_mesh(1.0, 1.3, 7, 4), GM.xf(Vector3(0, 0.3, 0), Vector3(0, 0, 8), Vector3(1.3, 1.0, 1.0)), BASALT_C.lightened(0.1))
	GM.add(b, Toon.sphere_mesh(0.6, 0.8, 6, 3), GM.xf(Vector3(0.9, 0.1, 0.3)), BASALT_C)
	return GM.commit(b)


# ================================================================ folk

func _spawn(kind: String, nm: String, role: String, pos: Vector3, o: Dictionary = {}):
	var f = Folk.new()
	f.kind = kind
	f.npc_name = nm
	f.role = role
	f.isle = self
	f.position = Vector3(pos.x, height(pos.x, pos.z), pos.z)
	f.pts = o.get("pts", [])
	f.acc = o.get("acc", "")
	f.acc_col = o.get("acc_col", Color("e0453a"))
	f.lines = o.get("lines", [])
	f.mood = o.get("mood", "smile")
	f.yaw0 = o.get("yaw", 0.0)
	f.rad = o.get("rad", 6.0)
	f.scale_k = o.get("scale", 1.0)
	if o.has("tint"):
		f.tint = o["tint"]
	if o.has("critter"):
		f.critter = o["critter"]
		f.lag = o.get("lag", 0.8)
	if o.has("leader"):
		f.leader = o["leader"]
	add_child(f)
	folk.append(f)
	return f


func _v(x: float, z: float) -> Vector3:
	return Vector3(x, 0, z)


func _critter(c: Vector2, r: float) -> Folk.Critter:
	var cr := Folk.Critter.new()
	cr.center = Vector3(c.x, 0, c.y)
	cr.radius = r
	cr.isle = self
	cr.ang = randf() * TAU
	add_child(cr)
	return cr


func _folk() -> void:
	var R := ROOT_V
	var L := LEAFY_V
	var P := POD_V
	var ra: Color = TRIBES["root"]["a"]
	var la: Color = TRIBES["leafy"]["a"]
	var pa: Color = TRIBES["pod"]["a"]
	var fire_r := _v(R.x, R.y)
	# ---------------- Root Tribe
	chief = _spawn("potato", "Chief Tuberius", "wander", _v(R.x + 2.5, R.y - 3.0), {"acc": "crown", "acc_col": ra, "rad": 2.0, "mood": "grin"})
	chief.on_talk = _talk_chief
	chief.important = not Game.flag("vg_done")
	_spawn("carrot", "Carrotine", "cook", _v(R.x + 3.2, R.y + 3.2), {"pts": [_v(R.x + 3.2, R.y + 2.0)], "acc": "headband", "acc_col": TRIBES["root"]["b"], "lines": [
		"Stew's nearly ready! It's been nearly ready for three days.",
		"Secret ingredient? Love. And gravel. Mostly gravel.",
		"The Pod Tribe says their stew is better. Their stew is SOUP. Thin, sad soup.",
	]})
	_spawn("carrot", "Rootie Tootie", "drum", _v(R.x - 5.0, R.y + 2.6), {"pts": [_v(R.x - 5.0, R.y + 3.5)], "mood": "grin", "lines": [
		"BOOM-ba-BOOM! That's the 'dinner' beat. There's also a 'run' beat. It's faster.",
		"I drum so the Leafy Tribe can hear us up the hill. And get JEALOUS.",
	]})
	_spawn("potato", "Taterbug", "carry", _v(R.x - 9, R.y + 13), {"pts": [_v(R.x - 8, R.y + 12.5), _v(R.x - 1.5, R.y + 1.5)], "scale": 0.8, "lines": [
		"Firewood! Gotta keep the fire fed! The fire is ALWAYS hungry. Like me.",
		"I carried seven logs today! Well. One log. Seven times.",
	]})
	_spawn("radish", "Radisha", "gather", _v(R.x - 14, R.y - 6), {"pts": [_v(R.x - 10, R.y - 3), _v(R.x - 20, R.y - 10), _v(R.x - 16, R.y - 16), _v(R.x - 24, R.y - 4)], "acc": "straw", "lines": [
		"Berries! Roots! More berries! I gather, therefore I am... gathering.",
		"The blue berries are tasty. The red ones are ALSO tasty but you see sounds for a day.",
	]})
	_spawn("onion", "Granny Allium", "wander", _v(R.x - 3, R.y - 7), {"rad": 3.0, "mood": "smile", "lines": [
		"Oh, a visitor! *sniff* Sorry dear, I'm an onion. Everybody cries around me. It's very moving.",
		"In my day, we survived on nothing but sunlight and gossip.",
		"The Leafies are lovely, really. Bit leafy.",
	]})
	_spawn("onion", "Builder Shallot", "build", _v(R.x + 8, R.y - 10), {"pts": [_at(R.x + cos(4 * TAU / 5.0 + 0.3) * 12.0, R.y + sin(4 * TAU / 5.0 + 0.3) * 12.0), _v(R.x + 6.5, R.y - 7.5), _v(R.x + 9.5, R.y - 11.0)], "acc": "headband", "acc_col": Color("ffd23f"), "lines": [
		"This burrow will have a VIEW. Of dirt. It's a burrow.",
		"Measure twice, cut once, cry constantly. That's onion carpentry.",
	]})
	var c1 := _critter(Vector2(R.x - 4, R.y + 30), 9.0)
	_spawn("carrot", "Murphy the Brave", "hunt", _v(R.x - 4, R.y + 22), {"critter": c1, "lag": 0.7, "acc": "headband", "acc_col": ra, "mood": "grin", "lines": [
		"Shh! I'm HUNTING. The Snuffle doesn't know I'm here. ...It knows. It's looking at me.",
		"One day I'll catch it. Then I'll... pat it, I guess? I hadn't planned this far.",
	]})
	_spawn("potato", "Spudnik", "hunt", _v(R.x - 2, R.y + 22), {"critter": c1, "lag": 1.25, "lines": [
		"Hunting is mostly running. Then running the other way. Then lying down.",
		"The Snuffle bit my spear. My spear is now scared of the Snuffle.",
	]})
	# ---------------- Leafy Tribe (terraces)
	_spawn("broccoli", "Chieftess Brocca", "wander", _v(L.x + 1.5, L.y - 2.0), {"acc": "crown", "acc_col": la, "rad": 2.0, "lines": [
		"Welcome to the Leafy Tribe! Highest village on the island. Breathe in that thin, superior air.",
		"Tuberius thinks Roots are best because they're 'grounded'. HA. We have a VIEW.",
		"We're terraced farmers. Every step is a farm. Every farm is a step. It's a lot of steps.",
	]})
	_spawn("cucumber", "Cumber", "build", _v(L.x + 5, L.y + 4), {"pts": [_at(L.x + cos(2 * TAU / 3.0 + 1.2) * 7.0, L.y + sin(2 * TAU / 3.0 + 1.2) * 7.0), _v(L.x + 3.5, L.y + 5.0), _v(L.x + 1.0, L.y + 6.0)], "acc": "headband", "acc_col": TRIBES["leafy"]["b"], "lines": [
		"I'm building a hut with a roof this time. Last one was more of a 'floor with ambition'.",
		"Cool as a cucumber? I'm SWEATING. It's a volcano island!",
	]})
	_spawn("corn", "Kernel Cobb", "scout", _v(L.x, L.y + 8), {"pts": [_v(L.x + 2, L.y + 9), _v(-10, 44), _v(-36, 46), _v(R.x + 10, R.y + 8), _v(-36, 46), _v(-10, 44)], "acc": "straw", "lines": [
		"Kernel Cobb, chief scout! I've mapped the whole island. It's round. Mostly.",
		"Report: Roots are cooking. Pods are cooking. Everyone is cooking. Nobody is eating. Suspicious.",
		"I'm all ears! ...Literally. I'm corn.",
	]})
	_spawn("broccoli", "Floretta", "drum", _v(L.x + 3.5, L.y - 2.6), {"pts": [_v(L.x + 3.5, L.y - 1.5)], "scale": 0.85, "mood": "grin", "lines": [
		"Our drum is up the HILL, so our drumming is technically LOUDER. Science!",
	]})
	_spawn("cucumber", "Gherkin", "gather", _v(L.x - 6, L.y + 2), {"pts": [_v(L.x - 4, L.y + 1), _v(L.x - 12, L.y + 6), _v(L.x - 14, L.y - 2)], "scale": 0.7, "lines": [
		"I'm not small, I'm a GHERKIN. It's a whole different thing.",
		"When I grow up I want to be a pickle. They're so brave. And salty.",
	]})
	# ---------------- Pod Tribe
	_spawn("pepper", "Chief Paprika", "wander", _v(P.x - 2, P.y + 2), {"acc": "crown", "acc_col": pa, "rad": 2.5, "mood": "grin", "lines": [
		"Chief Paprika of the Pod Tribe! We're hot stuff. Literally. Don't lick me.",
		"The secret to surviving on a volcano island? Be spicier than the volcano.",
		"Roots dig. Leafies climb. Pods? We ROLL. Downhill. Usually by accident.",
	]})
	_spawn("tomato", "Tomasina", "cook", _v(P.x + 2.6, P.y - 0.6), {"pts": [_v(P.x + 2.6, P.y - 1.8)], "acc": "headband", "acc_col": TRIBES["pod"]["b"], "lines": [
		"Tomato soup! Made from... oh no. Oh no. I never thought about this.",
		"Is a tomato a fruit or a vegetable? I'm a COOK, dear. Hand me that spoon.",
	]})
	_spawn("eggplant", "Aubergina", "carry", _v(P.x + 12, P.y + 6), {"pts": [_v(P.x + 11, P.y + 5), _v(P.x + 1.5, P.y + 1.0)], "lines": [
		"Wood for the fire! Pod Tribe fires burn PURPLE. ...They don't. But they FEEL purple.",
		"I'm not an egg. I'm not a plant. I'm a mystery. Carrying logs.",
	]})
	_spawn("pepper", "Jalapeño Jo", "drum", _v(P.x - 3.2, P.y - 3.6), {"pts": [_v(P.x - 3.2, P.y - 2.5)], "tint": Color("3f9a3a"), "mood": "grin", "lines": [
		"I play the drum HOT. Too hot. The drum filed a complaint.",
	]})
	var c2 := _critter(Vector2(P.x + 6, P.y + 20), 7.5)
	_spawn("pea", "Pim", "hunt", _v(P.x + 4, P.y + 14), {"critter": c2, "lag": 0.55, "acc": "headband", "acc_col": pa, "lines": [
		"We're the Pea Patrol! Pim, Pom and Pum! We hunt in a pod. Obviously.",
	]})
	_spawn("pea", "Pom", "hunt", _v(P.x + 5, P.y + 14), {"critter": c2, "lag": 0.85, "lines": [
		"Pim says charge! Pum says retreat! I say... lunch?",
	]})
	_spawn("pea", "Pum", "hunt", _v(P.x + 6, P.y + 14), {"critter": c2, "lag": 1.15, "mood": "o", "lines": [
		"Is it behind us? IS IT BEHIND US?! ...Oh. It's in front. Okay. CHARGE!",
	]})
	_spawn("tomato", "Cherry", "gather", _v(P.x - 10, P.y - 6), {"pts": [_v(P.x - 8, P.y - 4), _v(P.x - 18, P.y - 2), _v(P.x - 14, P.y - 14)], "scale": 0.65, "lines": [
		"I'm a cherry tomato. I'm small, so I hide in the salad bowl when the Roots visit.",
	]})
	# ---------------- fishers + cove
	for fd in [[0.35, "Captain Kale", "cucumber", "straw", ["Fishing tip: the fish want the hook. They just don't KNOW they want it.", "Caught a boot yesterday. Cooked it. The Pod Tribe ate it. Didn't even notice."]],
			[2.55, "Old Spudsworth", "potato", "straw", ["Been fishing off this rock forty years. Caught... let's say 'several'.", "Shh. The fish can hear you. They're very nosy fish."]],
			[3.6, "Reel Radish", "radish", "", ["Every fish I catch, I let go. I'm a very bad hunter but a very good friend.", "Ooh, a nibble! ...No. That was my own line. I nibbled it."]]]:
		var a: float = fd[0]
		var r := shore_r(a) + 1.5
		var rp := Vector3(cos(a) * r, 0, sin(a) * r)
		var f = _spawn(fd[2], fd[1], "fish", rp, {"acc": fd[3], "yaw": atan2(cos(a), sin(a)), "lines": fd[4]})
		f.set_meta("rock", rp)
		f.fixed_y = 1.75
	var cove_c := Vector2(cos(COVE_A) * (shore_r(COVE_A) + 18.0), sin(COVE_A) * (shore_r(COVE_A) + 18.0))
	_spawn("pepper", "Paddles", "canoe", _v(cove_c.x, cove_c.y), {"pts": [_v(cove_c.x, cove_c.y)], "rad": 7.0, "tint": Color("ffd23f"), "lines": [
		"Canoe life! It's like walking, but wet and wobbly.",
		"I paddle in circles so I always know the way home.",
	]})
	_spawn("corn", "Husk", "fish", _v(cos(COVE_A - 0.22) * (shore_r(COVE_A - 0.22) - 2.0), sin(COVE_A - 0.22) * (shore_r(COVE_A - 0.22) - 2.0)), {"yaw": COVE_A + 0.3, "lines": [
		"Beach fishing! I've caught nothing, but I've got a TAN.",
	]})
	# ---------------- mushroom scouts + the lookout
	morel = _spawn("mushroom", "Lookout Morel", "lookout", Vector3(VC.x + 0.6, 0, VC.y + RIM_R + 1.6), {"yaw": PI, "tint": Color("a86a3a"), "mood": "o"})
	morel.on_talk = _talk_morel
	morel.fixed_y = height(VC.x, VC.y + RIM_R + 1.6) + 0.45
	morel.important = Game.flag("vg_quest") and not Game.flag("vg_ember")
	_spawn("mushroom", "Shiitake", "scout", _v(VC.x - 4, VC.y + 42), {"pts": [_v(VC.x - 4, VC.y + 44), _v(TUBE_A.x - 3, TUBE_A.y - 4), _v(-60, -2), _v(R.x + 6, R.y - 2), _v(-30, 20)], "acc": "headband", "acc_col": Color("3f6fd9"), "lines": [
		"Spore Scout Shiitake! I explore the lava tube daily. It's warm in there. Like a hug from a rock.",
		"We mushrooms don't pick tribes. We just... grow wherever. Mostly in the dark.",
	]})
	_spawn("mushroom", "Chanterelle", "scout", _v(44, -14), {"pts": [_v(46, -12), _v(52, 12), _v(36, 24), _v(P.x - 6, P.y + 10)], "tint": Color("f2a23a"), "lines": [
		"I scout the hot springs. Very dangerous work. Very relaxing work.",
		"The springs are a neutral zone. All tribes soak together. Nobody talks about stew.",
	]})
	_spawn("onion", "Soaky Sam", "wander", _v(POOLS[0][0].x, POOLS[0][0].y), {"rad": 1.2, "tint": Color("f2e0a0"), "mood": "smile", "lines": [
		"Ahhh. Hot spring. I'm becoming soup and I don't even care.",
	]})
	_spawn("radish", "Lavender", "wander", _v(POOLS[1][0].x, POOLS[1][0].y), {"rad": 1.0, "scale": 0.9, "lines": [
		"I'm Root Tribe, she's Pod Tribe, he's... an onion. In the springs, we're all just warm.",
	]})
	if Game.flag("vg_done"):
		_feast_seating()


## After the Ember Feast the rival chiefs come down to the Root table.
func _feast_seating() -> void:
	var guests := {
		"Chieftess Brocca": [Vector2(-2.0, -7.6), "Fine. FINE. The Root stew is... acceptable. Don't tell anyone I had thirds."],
		"Chief Paprika": [Vector2(2.0, -7.6), "Best feast in years! I only set the table on fire twice. Personal best!"],
	}
	for f in folk:
		if is_instance_valid(f) and guests.has(f.npc_name):
			var g: Array = guests[f.npc_name]
			var off: Vector2 = g[0]
			f.position = Vector3(ROOT_V.x + off.x, height(ROOT_V.x + off.x, ROOT_V.y + off.y), ROOT_V.y + off.y)
			f.home = f.position
			f.tgt = f.position
			f.rad = 1.2
			if not f.lines.has(g[1]):
				f.lines.insert(0, g[1])
				f.line_i = 0


# ================================================================ quest

func _talk_chief(_f) -> void:
	if Game.flag("vg_done"):
		Game.say([["Chief Tuberius", ["The feast fire burns bright! All three tribes ate together. Nobody started a food fight. Well. One small one.", "You're an honorary Root, Wren. You may now live underground. If you want. No pressure.", "Paprika says Pods won the cook-off. Brocca says Leafies won. I say: I won. I'm the chief. Of me."].pick_random()]])
		return
	if Game.flag("vg_ember"):
		await Game.say([
			["Chief Tuberius", "The EMBER POT! From the volcano itself! Quick, quick, into the fire!"],
			["★", "Wren tips the glowing ember into the feast fire. WHOOSH!"],
			["Chief Tuberius", "Look at it ROAR! The Great Three-Tribe Feast is ON! Roots, Leafies, Pods, everyone eats tonight!"],
			["Chief Tuberius", "For a human you're very brave. And very tall. Here, this'll help you climb even higher."],
		])
		Game.set_flag("vg_done")
		chief.important = false
		_feast_flare()
		_feast_seating()
		await Story.give_stamina_vessel()
		Game.add_glass(30)
		Game.hud.toast("+30 {cur}", 2.5)
		Story.finish_quest("veggie")
		return
	if Game.flag("vg_quest"):
		Game.say([["Chief Tuberius", "The Ember Pot is up on the crater rim with Lookout Morel. Follow the wooden stairs up the south side! Mind the lava. It's very... lava-y."]])
		return
	await Game.say([
		["Chief Tuberius", "Halt! Who goes th- oh, a visitor! Welcome to Veggie Survival Island! I am Chief Tuberius of the Root Tribe."],
		["Chief Tuberius", "Tonight is the Great Three-Tribe Feast. Roots, Leafies AND Pods, all at one table. Very rare. Very tense. Very delicious."],
		["Chief Tuberius", "But our feast fire went OUT. Only a volcano ember can light it. Tradition! Also we lost the matches."],
		["Chief Tuberius", "Lookout Morel keeps the Ember Pot up on the crater rim, but Morel is... afraid of coming down. Would you fetch it?"],
	])
	Game.set_flag("vg_quest")
	Story.start_quest("veggie")
	morel.important = true
	Game.hud.toast("Climb the volcano and get the Ember Pot from Lookout Morel.", 4.0)


func _talk_morel(_f) -> void:
	if Game.flag("vg_quest") and not Game.flag("vg_ember"):
		await Game.say([
			["Lookout Morel", "Eek! Oh. A climber. You came all the way UP here? On PURPOSE?"],
			["Lookout Morel", "The Ember Pot? For the feast? Take it, take it! It's been keeping my cap warm, but I'm a mushroom. I like damp."],
			["★", "You got the Ember Pot! It's warm and smells like toast. Bring it to Chief Tuberius."],
		])
		Game.set_flag("vg_ember")
		morel.important = false
		chief.important = true
		return
	Game.say([["Lookout Morel", ["I'm the lookout! I look out. Then I look in. Then I get dizzy and sit down.", "I can see the whole sea from here. There's a monkey island south. They throw things. Rude.", "I came up to watch the sunrise once. That was four years ago. Going down is SCARY.", "See that islet off the south-west? Asparagus. Very posh. They waved at me once. Ironically."].pick_random()]])


func _feast_flare() -> void:
	if feast_fire == null:
		return
	var tw := create_tween()
	feast_fire.visible = true
	tw.tween_property(feast_fire, "scale", Vector3.ONE * 2.4, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(feast_fire, "scale", Vector3.ONE * 1.5, 1.2)
	for f in folk:
		if is_instance_valid(f) and f.position.distance_to(feast_fire.position) < 26.0:
			f.cheer()


# ================================================================ tick

func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	if d > 320.0:
		return
	for i in fires.size():
		var f: Node3D = fires[i]
		var k := 1.0 + 0.08 * sin(t * 13.0 + i) + 0.05 * sin(t * 21.0 + i * 2.0)
		var base := 1.5 if (f == feast_fire and Game.flag("vg_done")) else (0.35 if f == feast_fire else 1.0)
		f.scale = Vector3(base * (2.0 - k), base * k, base * (2.0 - k))
	if lava:
		for k in 4:
			var b := lava.get_node_or_null("Blob%d" % k)
			if b:
				var ph := fmod(t * 0.4 + k * 0.27, 1.0)
				b.scale = Vector3.ONE * sin(ph * PI) * 1.2 + Vector3(0.01, 0.01, 0.01)
	if smoke and fmod(t, 2.0) < delta:
		var wv = Game.get("wind_dir")
		var wd := Vector2(1, 0)
		if wv is Vector2:
			wd = wv
		elif wv is Vector3:
			wd = Vector2(wv.x, wv.z)
		smoke.gravity = Vector3(wd.x * 0.8, 0.15, wd.y * 0.8)
	if asparagus:
		asparagus.tick_banner()


func debug_views() -> Array:
	var o := global_position
	var out := [
		{"name": "90_veggie_sea", "boat": true, "pos": o + Vector3(30, 0, 150), "yaw": atan2(30.0, 150.0), "pitch": -0.05},
		_look("91_veggie_root", ROOT_V + Vector2(12, 12), ROOT_V, -0.2),
		_look("96_veggie_chief", ROOT_V + Vector2(2.5, 0.6), ROOT_V + Vector2(2.5, -3.0), -0.12),
		_look("96_veggie_granny", ROOT_V + Vector2(-3.0, -3.6), ROOT_V + Vector2(-3.0, -7.0), -0.12),
		_look("96_veggie_paprika", POD_V + Vector2(-2.0, 5.4), POD_V + Vector2(-2.0, 2.0), -0.12),
		_look("96_veggie_brocca", LEAFY_V + Vector2(1.5, 1.4), LEAFY_V + Vector2(1.5, -2.0), -0.12),
		_look("91_veggie_leafy", LEAFY_V + Vector2(2, 12), LEAFY_V, -0.2),
		_look("91_veggie_pod", POD_V + Vector2(-6, 8), POD_V, -0.2),
		_look("91_veggie_hunt", POD_V + Vector2(6, 9), POD_V + Vector2(6, 20), -0.15),
		_look("92_veggie_rim", Vector2(VC.x + 3.0, VC.y + RIM_R + 0.2), VC, -0.6),
		_look("92_veggie_stairs", VC + Vector2(5, 48), VC, 0.2),
		_look("93_veggie_springs", Vector2(42, 16), POOLS[0][0], -0.3),
		_look("93_veggie_tube", TUBE_A + (TUBE_A - TUBE_B).normalized() * 9.0, TUBE_A, -0.1),
		_look("97_veggie_fisher", Vector2(cos(2.4), sin(2.4)) * (shore_r(2.4) - 6.0), Vector2(cos(2.55), sin(2.55)) * (shore_r(2.55) + 1.5), -0.15),
		_look("97_veggie_morel", Vector2(VC.x - 3.0, VC.y + RIM_R + 6.0), Vector2(VC.x + 0.6, VC.y + RIM_R + 1.6), -0.1),
		_look("94_veggie_cove", Vector2(cos(COVE_A) * 50.0, sin(COVE_A) * 50.0), Vector2(cos(COVE_A) * 90.0, sin(COVE_A) * 90.0), -0.15),
	]
	if has_meta("bridge"):
		var br: Array = get_meta("bridge")
		var e0: Vector3 = br[0]
		var e1: Vector3 = br[1]
		var st := e0 + (e0 - e1).normalized() * 5.0
		out.append(_look("94_veggie_bridge", Vector2(st.x, st.z), Vector2(e1.x, e1.z), -0.15))
		var mid := (e0 + e1) * 0.5
		var perp := (e1 - e0).cross(Vector3.UP).normalized()
		out.append({"name": "94_veggie_bridge_mid", "pos": to_global(mid + Vector3(0, 0.6, 0)), "yaw": atan2(-(e1 - e0).x, -(e1 - e0).z), "pitch": -0.35, "face": atan2(perp.x, perp.z)})
	if pyramids:
		out += pyramids.debug_views()
	if trivia:
		out += trivia.debug_views()
	if asparagus:
		out += asparagus.debug_views()
	return out


## A foot view at island-local `from` looking toward `to`.
func _look(nm: String, from: Vector2, to: Vector2, pitch: float) -> Dictionary:
	var l := to - from
	return {"name": nm, "pos": _gp(from), "yaw": atan2(-l.x, -l.y), "pitch": pitch, "face": atan2(l.x, l.y)}


func _gp(v: Vector2) -> Vector3:
	return to_global(Vector3(v.x, height(v.x, v.y) + 0.5, v.y))


## -- --vperf: frame time / draw calls at a few views around this island
## (sea approach, villages), like main.gd's --perf. Quits when done.
func _vperf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 40:
		await get_tree().process_frame
	if Game.hud:
		Game.hud.title_open = false
		Game.hud.title.visible = false
	get_tree().paused = false
	var p = Game.player
	var views := [
		["sea_south", to_global(Vector3(30, 0, 150)), atan2(30.0, 150.0), -0.08, true],
		["sea_islet", asparagus.global_position + Vector3(40, 0, 60), atan2(40.0, 60.0), -0.08, true],
		["root_village", to_global(Vector3(ROOT_V.x + 12, height(ROOT_V.x + 12, ROOT_V.y + 12) + 0.5, ROOT_V.y + 12)), atan2(12.0, 12.0), -0.2, false],
		["pod_village", to_global(Vector3(POD_V.x - 6, height(POD_V.x - 6, POD_V.y + 10) + 0.5, POD_V.y + 10)), atan2(-6.0, 10.0), -0.2, false],
	]
	var vrid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vrid, true)
	for v in views:
		if v[4]:
			Game.boat.unlocked = true
			Game.boat.global_position = v[1]
			Game.boat.rotation.y = v[2]
			if not p.in_boat:
				Game.boat.board()
		else:
			if p.in_boat:
				Game.boat.occupied = false
				p.exit_boat(v[1])
			p.global_position = v[1]
			p.velocity = Vector3.ZERO
		Game.rig.yaw = v[2]
		Game.rig.pitch = v[3]
		Game.rig.snap()
		for i in 60:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var dc := 0.0
		var gpu := 0.0
		var prims := 0.0
		var cpu := 0.0
		for i in 300:
			await get_tree().process_frame
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			cpu += Performance.get_monitor(Performance.TIME_PROCESS)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
		var ms := (Time.get_ticks_usec() - t0) / 300000.0
		print("VPERF %s: %.2f ms/frame (%.0f fps), gpu %.2f ms, %.0f draw calls, %.0fk tris, cpu process %.2f ms" % [v[0], ms, 1000.0 / ms, gpu / 300.0, dc / 300.0, prims / 300000.0, cpu / 300.0 * 1000.0])
		if v[0] == "sea_south" and "--vsplit" in OS.get_cmdline_user_args():
			await _vsplit()
	get_tree().quit()


## --vperf --vsplit: tris/draws at the sea view with parts of the island hidden.
func _vsplit() -> void:
	var groups := {
		"folk": folk.duplicate(),
		"multimesh": get_children().filter(func(c): return c is MultiMeshInstance3D),
		"palms": get_children().filter(func(c): return c is Node3D and c.get_child_count() == 2 and c.get_child(0) is MeshInstance3D and (c.get_child(0) as MeshInstance3D).material_override == GM.sway_mat()),
		"terrain": get_children().filter(func(c): return str(c.name).begins_with("VeggieTerrain")),
		"baked": get_children().filter(func(c): return str(c.name).begins_with("Baked")),
		"grass": [Game.main.get_node_or_null("CuttableGrass")] if Game.main else [],
		"asparagus": [asparagus],
	}
	for k in groups:
		var hidden: Array = []
		for n in groups[k]:
			if n is Node3D and (n as Node3D).visible:
				(n as Node3D).visible = false
				hidden.append(n)
		for i in 20:
			await get_tree().process_frame
		var prims := 0.0
		var dc := 0.0
		for i in 60:
			await get_tree().process_frame
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		print("VSPLIT without %s (%d nodes): %.0fk tris, %.0f draws" % [k, hidden.size(), prims / 60000.0, dc / 60.0])
		for n in hidden:
			n.visible = true


## Toon.ball with fewer segments (scenery seen from far away).
func _ball(parent: Node, r: float, c: Color, pos: Vector3, sc: Vector3 = Vector3.ONE, outline: bool = true) -> MeshInstance3D:
	var m := Toon.add_mesh(parent, Toon.sphere_mesh(r, -1.0, 10, 5), c, pos, Vector3.ZERO, outline)
	m.scale = sc
	return m


func _vbridge_ray(m: Vector3) -> void:
	for i in 5:
		await get_tree().physics_frame
	var from := to_global(m + Vector3(0, 10, 0))
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 30, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	print("VBRIDGE ray at mid: ", hit.get("position", "none"), " collider=", hit.get("collider", null), " expected y~", m.y - 1.1)
