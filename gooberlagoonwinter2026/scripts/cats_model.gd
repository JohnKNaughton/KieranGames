extends RefCounted
## "Cats of various sizes": one baked mesh per cat (cats_data.gd look), built
## in unit space (standing, facing +z, top of the ears at y = 1) and scaled to
## the cat's height by its MeshInstance3D. Animation is all in one shared
## vertex shader driven by per-instance uniforms (no skeleton, one draw call +
## its ink pass per cat): vertex colour ALPHA tags each part (CODE_*):
##   legs swing / fold, the tail waves, the head turns and dips, eyes blink.
## Instance uniforms (set_instance_shader_parameter):
##   g1 (hip y, eye y, neck y, neck z)   g2 (tail y, tail z, head y, head z)
##   a1 (walk phase, walk amount, loaf 0..1, stretch 0..1)
##   a2 (groom 0..1, look yaw, look pitch, blink 0..1)
##   a3 (tail amount, tail speed, paw swipe 0..1, breathing seed)

const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")
const Toon = preload("res://scripts/toon.gd")

const CODE_BODY := 15
const CODE_TAIL := 5
const CODE_HEAD := 6
const CODE_EYE_INK := 7
const CODE_EYE := 8
const INK := Color(0.10, 0.07, 0.13)
const PINK := Color("ff9fb0")

static var _mat: ShaderMaterial
static var _meshes := {}

const POSE := """
instance uniform vec4 g1 = vec4(0.3, 0.8, 0.7, 0.2);
instance uniform vec4 g2 = vec4(0.4, -0.3, 0.8, 0.3);
instance uniform vec4 a1 = vec4(0.0);
instance uniform vec4 a2 = vec4(0.0);
instance uniform vec4 a3 = vec4(0.0, 2.0, 0.0, 0.0);
vec3 rot_y(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z); }
vec3 rot_x(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z); }
vec3 pose(vec3 v, float ca, inout vec3 n) {
	int code = int(round(ca * 15.0));
	float hip = g1.x;
	vec3 neck = vec3(0.0, g1.z, g1.w);
	vec3 tail0 = vec3(0.0, g2.x, g2.y);
	vec3 headc = vec3(0.0, g2.z, g2.w);
	float loaf = a1.z;
	float st = a1.w;
	if (code == 8) { v = mix(v, headc, a2.w * 0.92); }
	if (code == 7) { v.y = mix(v.y, g1.y - 0.012, a2.w * 0.9); }
	if (code >= 1 && code <= 4) {
		float ph = a1.x + ((code == 1 || code == 4) ? 0.0 : 3.14159);
		float k = clamp((hip - v.y) / hip, 0.0, 1.0);
		v.z += sin(ph) * a1.y * k * hip * 0.55;
		v.y += max(0.0, cos(ph)) * a1.y * k * hip * 0.2;
		if (code == 1) {
			float g = max(a2.x * 0.8, a3.z);
			v.z += g * k * hip * 1.0;
			v.y += g * k * hip * 0.9;
		}
		if (code <= 2) {
			v.z += st * k * hip * 0.7;
			v.y *= 1.0 - st * 0.45;
		}
		v.y *= 1.0 - 0.85 * loaf;
		return v;
	}
	if (code == 6 || code == 7 || code == 8) {
		vec3 d = v - neck;
		d = rot_x(d, -(a2.z + a2.x * 0.55));
		d = rot_y(d, a2.y);
		v = neck + d;
		n = rot_y(rot_x(n, -(a2.z + a2.x * 0.55)), a2.y);
	}
	if (code == 5) {
		float d = distance(v, tail0);
		v.x += sin(TIME * a3.y + d * 5.0) * a3.x * d * d * 1.6;
		v.y -= loaf * d * 0.25;
	}
	if (code == 15) {
		float br = sin(TIME * 2.2 + a3.w) * 0.018 * (1.0 + loaf);
		v.x *= 1.0 + br;
		v.y += br * 0.5 * max(0.0, v.y - hip);
	}
	v.y -= 0.85 * hip * loaf;
	v.y -= st * hip * 0.5 * smoothstep(-0.12, 0.3, v.z);
	v.y += st * hip * 0.12 * smoothstep(0.0, -0.3, v.z);
	return v;
}
"""


static var _plain: ShaderMaterial
static var _in_mat: ShaderMaterial
static var _in_plain: ShaderMaterial


## The same shader without the ink pass (cats far from the camera).
## indoor: the tomb cats (cats_desert.gd) ignore the pyramid's shadow, like
## the tomb's walls, so they read clearly inside.
static func plain_material(indoor: bool = false) -> ShaderMaterial:
	if indoor:
		if _in_plain == null:
			_in_plain = ShaderMaterial.new()
			_in_plain.shader = material(true).shader
		return _in_plain
	if _plain == null:
		_plain = ShaderMaterial.new()
		_plain.shader = material().shader
	return _plain


static func material(indoor: bool = false) -> ShaderMaterial:
	if indoor and _in_mat != null:
		return _in_mat
	if not indoor and _mat != null:
		return _mat
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode diffuse_toon, specular_toon" + (", shadows_disabled" if indoor else "") + ";\n" + POSE + """
varying vec3 vc;
void vertex() {
	vec3 n = NORMAL;
	VERTEX = pose(VERTEX, COLOR.a, n);
	NORMAL = n;
	vc = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, step(COLOR.rgb, vec3(0.04045)));
}
void fragment() {
	ALBEDO = vc;
	ROUGHNESS = 0.8;
	RIM = 0.3;
	RIM_TINT = 0.55;
}
"""
	var ink := Shader.new()
	ink.code = "shader_type spatial;\nrender_mode unshaded, cull_front;\n" + POSE + """
void vertex() {
	vec3 n = NORMAL;
	vec3 v = pose(VERTEX, COLOR.a, n);
	vec3 wp = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	float sc = max(0.001, length(MODEL_MATRIX[0].xyz));
	float wg = clamp(distance(wp, CAMERA_POSITION_WORLD) * 0.0032, 0.022, 0.55);
	VERTEX = v + normalize(n) * (wg / sc);
}
void fragment() {
	ALBEDO = vec3(0.10, 0.07, 0.13);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	var im := ShaderMaterial.new()
	im.shader = ink
	m.next_pass = im
	if indoor:
		_in_mat = m
	else:
		_mat = m
	return m


# ------------------------------------------------------------------ build

static func _code(c: Color, code: int) -> Color:
	return Color(c.r, c.g, c.b, float(code) / 15.0)


static func _mark(b: Dictionary, from: int, code: int) -> void:
	var c: PackedColorArray = b["c"]
	for i in range(from, c.size()):
		c[i].a = float(code) / 15.0
	b["c"] = c


static func _n3(p: Vector3, s: float) -> float:
	return sin(p.x * 1.7 + s) * sin(p.y * 2.3 + p.z * 1.1 + s * 1.3) * 0.6 + sin(p.z * 2.9 - p.x * 1.3 + s * 0.7) * 0.4


## Paint a part's vertices with the coat pattern. part: torso head leg tail ear muzzle paw
static func _paint(b: Dictionary, from: int, d: Dictionary, part: String, geo: Dictionary) -> void:
	var v: PackedVector3Array = b["v"]
	var c: PackedColorArray = b["c"]
	var base: Color = d["coat"][0]
	var sec: Color = d["coat"][1]
	var thr: Color = d["coat"][2]
	var pat: String = d["pattern"]
	var sd: float = float(d["seed"]) * 0.013
	var hip: float = geo["hip"]
	var ty: float = geo["torso_y"]
	var hc: Vector3 = geo["head_c"]
	for i in range(from, v.size()):
		var p := v[i]
		var col := base
		match pat:
			"tabby":
				var s := 0.0
				if part == "torso":
					s = sin(p.z * 40.0 + sin(p.x * 9.0 + sd) * 1.2)
					if p.y < ty - 0.06:
						s = -1.0
				elif part == "leg":
					s = sin(p.y * 45.0)
				elif part == "tail":
					s = sin(p.y * 36.0 + p.z * 30.0)
				elif part == "head":
					s = sin(p.x * 70.0) if p.y > hc.y + 0.06 and p.z > hc.z - 0.02 and absf(p.x) < 0.06 else -1.0
				col = sec if s > 0.35 else base
				if part == "muzzle":
					col = thr
			"tuxedo":
				col = base
				if part == "torso" and (p.y < ty - 0.04 or (p.z > 0.15 and p.y < ty + 0.06)):
					col = thr
				if part == "paw" or part == "muzzle":
					col = thr
				if part == "leg" and p.y < hip * 0.35:
					col = thr
			"calico":
				var n := _n3(p * 9.0, sd)
				col = base if n < -0.15 else (sec if n > 0.3 else thr)
				if part == "muzzle" or part == "paw":
					col = thr
			"spots":
				var cell := (p * 11.0).floor()
				var h := fposmod(sin(cell.x * 12.9898 + cell.y * 78.233 + cell.z * 37.719 + sd) * 43758.5453, 1.0)
				var ctr := (cell + Vector3(0.5, 0.5, 0.5)) / 11.0
				col = sec if h > 0.45 and p.distance_to(ctr) < 0.035 and part in ["torso", "leg", "head"] else base
				if part == "muzzle":
					col = thr
			"points":
				col = thr.lerp(base, 0.35)
				var dark := false
				if part == "ear" or part == "tail" or part == "paw":
					dark = true
				elif part == "leg" and p.y < hip * 0.6:
					dark = true
				elif (part == "head" or part == "muzzle") and p.z > hc.z + 0.07 and p.y < hc.y + 0.05:
					dark = true
				if dark:
					col = sec
			"bicolor":
				col = base
				if (part == "torso" and p.y < ty) or part == "paw" or part == "muzzle" or (part == "leg" and p.y < hip * 0.5):
					col = thr
				if part == "head" and p.y < hc.y - 0.03 and p.z > hc.z:
					col = thr
			"tortie":
				var n2 := _n3(p * 17.0, sd + 3.0)
				col = base if n2 > 0.0 else sec
				if part == "muzzle":
					col = base.lerp(thr, 0.5)
			"socks":
				col = base
				if part == "paw" or (part == "leg" and p.y < hip * 0.45):
					col = thr
				if (part == "head" or part == "muzzle") and absf(p.x) < 0.028 + maxf(0.0, hc.y - p.y) * 0.5 and p.z > hc.z:
					col = thr
			"saddle":
				col = thr.lerp(base, 0.5)
				if part == "torso" and p.y > ty + 0.05:
					col = sec
				if part == "tail":
					col = sec if sin(p.y * 40.0 + p.z * 30.0) > 0.0 else base
				if part == "ear":
					col = sec
			"skunk":
				# Classic glossy midnight skunk with bold twin white dorsal stripes & snowy plume tail!
				col = base
				if part == "torso" and p.y > ty + 0.03 and absf(p.x) > 0.018 and absf(p.x) < 0.088:
					col = thr
				elif part == "head" and p.y > hc.y + 0.035 and absf(p.x) < 0.038:
					col = thr
				elif part == "tail" and (absf(p.x) < 0.055 or p.y > ty + 0.24):
					col = thr
				elif part == "muzzle":
					col = sec
			_:
				col = base
				if part == "muzzle":
					col = base.lerp(thr, 0.35)
		c[i] = Color(col.r, col.g, col.b, c[i].a)
	b["c"] = c


static func _sph(seg: int) -> SphereMesh:
	var k := "s%d" % seg
	if not _meshes.has(k):
		_meshes[k] = Toon.sphere_mesh(1.0, -1.0, seg, maxi(4, seg / 2))
	return _meshes[k]


static func _cyl(top: float, bot: float, h: float, seg: int) -> Mesh:
	var k := "c%.3f|%.3f|%.3f|%d" % [top, bot, h, seg]
	if not _meshes.has(k):
		var m := Toon.cyl_mesh(top, bot, h, seg)
		(m as CylinderMesh).rings = 4
		_meshes[k] = m
	return _meshes[k]


static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * (PI / 180.0)).scaled(sc), pos)


## Builds the cat. -> {"mesh": ArrayMesh, "g1": Vector4, "g2": Vector4,
## "hip", "torso": [centre Vector3, radii Vector3], "head": [centre, radius],
## "len": nose-to-rump length, "legs": [Vector3 x4]} (all in unit space).
static func build(d: Dictionary) -> Dictionary:
	var b := GM.begin()
	var chonk: float = d["chonk"]
	var L: float = 0.30 * float(d["leg"])
	var rx: float = 0.15 * chonk
	var ry: float = 0.13 * (0.6 + 0.4 * chonk)
	var rz: float = 0.30
	var ty: float = L + 0.12
	var rh := 0.155
	var hs := Vector3(1.12, 0.95, 1.0)
	var hc := Vector3(0, ty + ry + 0.05, 0.27)
	var ear: float = d["ear"]
	var fluff: float = d["fluff"]
	var geo := {"hip": L, "torso_y": ty, "head_c": hc}
	var base: Color = d["coat"][0]
	# torso
	var f := (b["v"] as PackedVector3Array).size()
	GM.add(b, _sph(16), _x(Vector3(0, ty, 0), Vector3.ZERO, Vector3(rx, ry, rz)), _code(base, CODE_BODY))
	_paint(b, f, d, "torso", geo)
	# chest fluff
	f = (b["v"] as PackedVector3Array).size()
	GM.add(b, _sph(12), _x(Vector3(0, ty + 0.01, 0.2), Vector3.ZERO, Vector3(rx * 0.8, ry * 0.85, 0.12)), _code(base, CODE_BODY))
	_paint(b, f, d, "torso", geo)
	# legs (front-left, front-right, back-left, back-right) + paws
	var lx := 0.085 * sqrt(chonk)
	var legs := [Vector3(lx, 0, 0.17), Vector3(-lx, 0, 0.17), Vector3(lx, 0, -0.19), Vector3(-lx, 0, -0.19)]
	for k in 4:
		var lp: Vector3 = legs[k]
		f = (b["v"] as PackedVector3Array).size()
		GM.add(b, _cyl(0.046, 0.042, L + 0.06, 7), _x(Vector3(lp.x, (L + 0.06) * 0.5, lp.z)), _code(base, k + 1))
		_paint(b, f, d, "leg", geo)
		f = (b["v"] as PackedVector3Array).size()
		GM.add(b, _sph(8), _x(Vector3(lp.x, 0.032, lp.z + 0.012), Vector3.ZERO, Vector3(0.052, 0.036, 0.064)), _code(base, k + 1))
		_paint(b, f, d, "paw", geo)
	# tail: a soft question mark
	var t0 := Vector3(0, ty + 0.03, -rz * 0.88)
	var tp: Array = []
	for k in 6:
		var t := float(k) / 5.0
		tp.append([t0 + Vector3(0.05 * sin(t * 2.4), 0.42 * pow(t, 1.25), -0.15 * sin(t * PI * 0.75)), (0.045 - 0.012 * t) * fluff])
	f = (b["v"] as PackedVector3Array).size()
	for k in 5:
		var pa: Vector3 = tp[k][0]
		var pb: Vector3 = tp[k + 1][0]
		var ra: float = tp[k][1]
		var rb: float = tp[k + 1][1]
		var dv := pb - pa
		var up := dv.normalized()
		var bx := Basis(up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized(), up, Vector3.ZERO)
		bx.z = bx.x.cross(bx.y).normalized()
		GM.add(b, _cyl(rb, ra, dv.length(), 7), Transform3D(bx, (pa + pb) * 0.5), _code(base, CODE_TAIL))
		GM.add(b, _sph(7), _x(pb, Vector3.ZERO, Vector3.ONE * rb * 1.02), _code(base, CODE_TAIL))
	GM.add(b, _sph(8), _x(tp[0][0], Vector3.ZERO, Vector3.ONE * float(tp[0][1])), _code(base, CODE_TAIL))
	GM.add(b, _sph(8), _x((tp[5][0] as Vector3) + Vector3(0, 0.02, -0.005), Vector3.ZERO, Vector3(1.0, 1.4, 1.0) * float(tp[5][1]) * 1.35), _code(base, CODE_TAIL))
	_paint(b, f, d, "tail", geo)
	# head
	f = (b["v"] as PackedVector3Array).size()
	GM.add(b, _sph(16), _x(hc, Vector3.ZERO, hs * rh), _code(base, CODE_HEAD))
	_paint(b, f, d, "head", geo)
	# cheeks / muzzle
	for sx in [-1.0, 1.0]:
		f = (b["v"] as PackedVector3Array).size()
		GM.add(b, _sph(8), _x(hc + Vector3(0.042 * sx, -0.058, 0.118), Vector3.ZERO, Vector3(0.055, 0.042, 0.045)), _code(base, CODE_HEAD))
		_paint(b, f, d, "muzzle", geo)
	# ears (outer coat cone + inner pink; skunk hides tiny round ears under a fake cardboard cat-ear headband!)
	if bool(d.get("is_skunk", false)):
		for sx in [-1.0, 1.0]:
			var ep0 := hc + Vector3(0.092 * sx, rh * 0.55, -0.02)
			GM.add(b, _sph(8), _x(ep0, Vector3.ZERO, Vector3(0.032, 0.036, 0.024)), _code(base, CODE_HEAD))
	else:
		for sx in [-1.0, 1.0]:
			var ep := hc + Vector3(0.095 * sx, rh * 0.72, -0.01)
			f = (b["v"] as PackedVector3Array).size()
			GM.add(b, _cyl(0.0, 0.062, 0.13 * ear, 7), _x(ep + Vector3(0.012 * sx, 0.05 * ear, 0), Vector3(-6, 0, -20 * sx)), _code(base, CODE_HEAD))
			_paint(b, f, d, "ear", geo)
			GM.add(b, _cyl(0.0, 0.036, 0.085 * ear, 6), _x(ep + Vector3(0.012 * sx, 0.045 * ear, 0.024), Vector3(-6, 0, -20 * sx)), _code(PINK, CODE_HEAD))
	# face
	var eye_y := 0.0
	for sx in [-1.0, 1.0]:
		var s: Array = CM.surf(hc, rh, hs, 0.36 * sx, 0.06)
		eye_y = (s[0] as Vector3).y
		f = (b["v"] as PackedVector3Array).size()
		_dot(b, s[0], s[1], 0.04, 0.05, INK, 0.0)
		_mark(b, f, CODE_EYE_INK)
		f = (b["v"] as PackedVector3Array).size()
		var iris: Color = d["eye"]
		_dot(b, s[0], s[1], 0.034, 0.044, iris, 0.004)
		_dot(b, s[0], s[1], 0.018, 0.03, INK, 0.008, 0.0, -0.003)
		_dot(b, s[0], s[1], 0.011, 0.011, Color.WHITE, 0.012, 0.01 * sx, 0.016)
		_mark(b, f, CODE_EYE)
		# blush
		var bl: Array = CM.surf(hc, rh, hs, 0.55 * sx, -0.25)
		f = (b["v"] as PackedVector3Array).size()
		_dot(b, bl[0], bl[1], 0.028, 0.016, Color("ff8fa8").lerp(base, 0.25), 0.002)
		_mark(b, f, CODE_HEAD)
	var nose: Array = CM.surf(hc + Vector3(0, -0.035, 0.035), rh, hs, 0.0, -0.05)
	f = (b["v"] as PackedVector3Array).size()
	_dot(b, nose[0], nose[1], 0.02, 0.014, PINK.darkened(0.1), 0.01)
	# the little "w" mouth: four short strokes
	var mp := [Vector2(-0.13, -0.47), Vector2(-0.065, -0.53), Vector2(0.0, -0.47), Vector2(0.065, -0.53), Vector2(0.13, -0.47)]
	for k in 4:
		var m0: Vector2 = mp[k]
		var m1: Vector2 = mp[k + 1]
		var mid := (m0 + m1) * 0.5
		var ms: Array = CM.surf(hc, rh, hs, mid.x, mid.y)
		var ang := rad_to_deg(atan2(m1.y - m0.y, m1.x - m0.x))
		_dot(b, ms[0], ms[1], (m1 - m0).length() * rh * 0.62, 0.008, INK, 0.012, 0.0, 0.0, ang)
	_mark(b, f, CODE_HEAD)
	# whiskers
	var dark := base.get_luminance() < 0.35
	var wc := Color("f4f1ea") if dark else Color("4a4552")
	for sx in [-1.0, 1.0]:
		for k in 3:
			var wp := hc + Vector3(0.085 * sx, -0.05 + 0.014 * (k - 1), 0.13)
			GM.add(b, Toon.box_mesh(Vector3(0.11, 0.006, 0.006)), _x(wp + Vector3(0.05 * sx, 0, 0), Vector3(0, -12.0 * sx, (k - 1) * 9.0 * sx)), _code(wc, CODE_HEAD))
	_accessory(b, d, hc, rh, hs, ty, ry)
	# normalise: top of the ears at y = 1
	var top := hc.y + rh * 0.72 + 0.13 * ear * 0.95 + 0.02
	var s0 := 1.0 / top
	var vv: PackedVector3Array = b["v"]
	for i in vv.size():
		vv[i] *= s0
	b["v"] = vv
	var neck := Vector3(0, ty + ry * 0.5, 0.16) * s0
	var mesh := GM.commit(b)
	var sb := GM.begin()
	GM.add(sb, _sph(8), _x(Vector3(0, ty, 0) * s0, Vector3.ZERO, Vector3(rx, ry, rz) * s0), _code(base, CODE_BODY))
	GM.add(sb, _sph(8), _x(hc * s0, Vector3.ZERO, hs * rh * s0), _code(base, CODE_HEAD))
	for k in 4:
		var lp: Vector3 = legs[k]
		GM.add(sb, _cyl(0.046 * s0, 0.046 * s0, (L + 0.06) * s0, 5), _x(Vector3(lp.x, (L + 0.06) * 0.5, lp.z) * s0), _code(base, k + 1))
	for k in 3:
		var tq: Vector3 = tp[k * 2 + 1][0]
		GM.add(sb, _sph(5), _x(tq * s0, Vector3.ZERO, Vector3.ONE * 0.05 * fluff * s0), _code(base, CODE_TAIL))
	var shadow := GM.commit(sb)
	var lg: Array = []
	for lp in legs:
		lg.append((lp as Vector3) * s0)
	return {
		"mesh": mesh,
		"shadow": shadow,
		"g1": Vector4(L * s0, eye_y * s0, neck.y, neck.z),
		"g2": Vector4(t0.y * s0, t0.z * s0, hc.y * s0, hc.z * s0),
		"hip": L * s0,
		"torso": [Vector3(0, ty, 0) * s0, Vector3(rx, ry, rz) * s0],
		"head": [hc * s0, rh * s0],
		"len": (hc.z + rh + rz) * s0,
		"width": maxf(rx, lx + 0.05) * 2.0 * s0,
		"legs": lg,
	}


static func _accessory(b: Dictionary, d: Dictionary, hc: Vector3, rh: float, hs: Vector3, ty: float, ry: float) -> void:
	var ac: Color = d["acc_col"]
	var gold := Color("ffcf26")
	var top := hc + Vector3(0, rh * hs.y * 0.92, 0)
	var neck := Vector3(0, ty + ry * 0.62, 0.2)
	var H := CODE_HEAD
	var B := CODE_BODY
	match str(d["acc"]):
		"bow":
			var p := top + Vector3(0.07, -0.01, 0.02)
			GM.add(b, _sph(10), _x(p + Vector3(0.035, 0, 0), Vector3(0, 0, 20), Vector3(0.04, 0.028, 0.02)), _code(ac, H))
			GM.add(b, _sph(10), _x(p + Vector3(-0.035, 0, 0), Vector3(0, 0, -20), Vector3(0.04, 0.028, 0.02)), _code(ac, H))
			GM.add(b, _sph(8), _x(p, Vector3.ZERO, Vector3(0.016, 0.016, 0.016)), _code(ac.darkened(0.2), H))
		"tophat":
			GM.add(b, _cyl(0.1, 0.1, 0.012, 12), _x(top + Vector3(0, 0.0, 0), Vector3(-8, 0, 6)), _code(Color("2e2a36"), H))
			GM.add(b, _cyl(0.062, 0.066, 0.13, 12), _x(top + Vector3(0.006, 0.066, -0.008), Vector3(-8, 0, 6)), _code(Color("2e2a36"), H))
			GM.add(b, _cyl(0.068, 0.068, 0.025, 12), _x(top + Vector3(0.002, 0.018, -0.002), Vector3(-8, 0, 6)), _code(ac, H))
		"crown":
			GM.add(b, _cyl(0.068, 0.06, 0.045, 14), _x(top + Vector3(0, 0.012, 0)), _code(gold, H))
			for k in 5:
				var a := TAU * k / 5.0
				GM.add(b, _sph(8), _x(top + Vector3(cos(a) * 0.064, 0.042, sin(a) * 0.064), Vector3.ZERO, Vector3(0.016, 0.022, 0.016)), _code(gold, H))
			GM.add(b, _sph(8), _x(top + Vector3(0, 0.014, 0.066), Vector3.ZERO, Vector3(0.014, 0.014, 0.008)), _code(ac, H))
		"partyhat":
			GM.add(b, _cyl(0.0, 0.058, 0.16, 12), _x(top + Vector3(-0.02, 0.07, 0), Vector3(0, 0, 14)), _code(ac, H))
			GM.add(b, _cyl(0.04, 0.046, 0.02, 12), _x(top + Vector3(-0.012, 0.04, 0), Vector3(0, 0, 14)), _code(Color.WHITE, H))
			GM.add(b, _sph(8), _x(top + Vector3(-0.058, 0.152, 0), Vector3.ZERO, Vector3(0.024, 0.024, 0.024)), _code(gold, H))
		"beret":
			GM.add(b, _sph(12), _x(top + Vector3(0.02, 0.006, -0.01), Vector3(0, 0, -14), Vector3(0.105, 0.03, 0.1)), _code(ac, H))
			GM.add(b, _cyl(0.006, 0.008, 0.03, 6), _x(top + Vector3(0.016, 0.04, -0.01)), _code(ac.darkened(0.3), H))
		"flower":
			var p := hc + Vector3(-0.1, rh * 0.62, 0.05)
			for k in 5:
				var a := TAU * k / 5.0
				GM.add(b, _sph(8), _x(p + Vector3(cos(a) * 0.026, sin(a) * 0.026, 0.0), Vector3.ZERO, Vector3(0.02, 0.02, 0.01)), _code(ac, H))
			GM.add(b, _sph(8), _x(p + Vector3(0, 0, 0.006), Vector3.ZERO, Vector3(0.014, 0.014, 0.01)), _code(gold, H))
		"collar":
			GM.add(b, _tor(0.105, 0.125), _x(neck, Vector3(70, 0, 0), Vector3(1.0, 1.0, 0.9)), _code(ac, B))
			GM.add(b, _sph(10), _x(neck + Vector3(0, -0.08, 0.06), Vector3.ZERO, Vector3(0.026, 0.026, 0.026)), _code(gold, B))
		"scarf":
			GM.add(b, _tor(0.09, 0.135), _x(neck, Vector3(70, 0, 0), Vector3(1.0, 1.0, 1.3)), _code(ac, B))
			GM.add(b, Toon.box_mesh(Vector3(0.05, 0.12, 0.02)), _x(neck + Vector3(0.06, -0.08, 0.06), Vector3(10, 0, 12)), _code(ac.darkened(0.12), B))
		"bowtie":
			var p := neck + Vector3(0, -0.06, 0.08)
			GM.add(b, _sph(10), _x(p + Vector3(0.03, 0, 0), Vector3(0, 0, 15), Vector3(0.034, 0.024, 0.016)), _code(ac, B))
			GM.add(b, _sph(10), _x(p + Vector3(-0.03, 0, 0), Vector3(0, 0, -15), Vector3(0.034, 0.024, 0.016)), _code(ac, B))
			GM.add(b, _sph(8), _x(p, Vector3.ZERO, Vector3(0.014, 0.014, 0.014)), _code(ac.darkened(0.25), B))
		"monocle":
			var s: Array = CM.surf(hc, rh, hs, -0.36, 0.06)
			GM.add(b, _tor(0.043, 0.052), Transform3D(CM._frame(s[1]) * Basis(Vector3.RIGHT, PI * 0.5), (s[0] as Vector3) + (s[1] as Vector3) * 0.02), _code(gold, H))
			GM.add(b, _cyl(0.003, 0.003, 0.09, 4), _x((s[0] as Vector3) + Vector3(-0.03, -0.06, 0.01), Vector3(0, 0, -20)), _code(gold, H))
		"glasses":
			for sx in [-1.0, 1.0]:
				var s: Array = CM.surf(hc, rh, hs, 0.36 * sx, 0.06)
				GM.add(b, _tor(0.042, 0.052), Transform3D(CM._frame(s[1]) * Basis(Vector3.RIGHT, PI * 0.5), (s[0] as Vector3) + (s[1] as Vector3) * 0.022), _code(ac, H))
			GM.add(b, Toon.box_mesh(Vector3(0.05, 0.008, 0.008)), _x(hc + Vector3(0, 0.012, rh + 0.012)), _code(ac, H))
		"wizard":
			GM.add(b, _cyl(0.11, 0.11, 0.01, 12), _x(top + Vector3(0, 0.0, 0), Vector3(-6, 0, 0)), _code(ac, H))
			GM.add(b, _cyl(0.0, 0.07, 0.26, 14), _x(top + Vector3(0, 0.13, -0.015), Vector3(-12, 0, 8)), _code(ac, H))
			GM.add(b, _sph(8), _x(top + Vector3(0.03, 0.09, 0.05), Vector3.ZERO, Vector3(0.016, 0.016, 0.008)), _code(gold, H))
			GM.add(b, _sph(8), _x(top + Vector3(-0.025, 0.16, 0.03), Vector3.ZERO, Vector3(0.012, 0.012, 0.006)), _code(gold, H))
		"beanie":
			GM.add(b, _sph(12), _x(top + Vector3(0, -0.03, -0.005), Vector3.ZERO, Vector3(0.13, 0.08, 0.125)), _code(ac, H))
			GM.add(b, _cyl(0.132, 0.132, 0.03, 12), _x(top + Vector3(0, -0.035, -0.005)), _code(ac.lightened(0.3), H))
			GM.add(b, _sph(10), _x(top + Vector3(0, 0.055, -0.005), Vector3.ZERO, Vector3(0.03, 0.03, 0.03)), _code(Color.WHITE, H))
		"bandana":
			GM.add(b, _tor(0.1, 0.12), _x(neck, Vector3(70, 0, 0)), _code(ac, B))
			GM.add(b, _sph(10), _x(neck + Vector3(0, -0.07, 0.09), Vector3(20, 0, 0), Vector3(0.07, 0.06, 0.02)), _code(ac, B))
			GM.add(b, _sph(6), _x(neck + Vector3(0.025, -0.06, 0.105), Vector3.ZERO, Vector3(0.008, 0.008, 0.004)), _code(Color.WHITE, B))
		"cardboard_ears":
			# Hilarious "100% Real Cat" disguise: elastic headband, crooked cardboard triangle ears, masking tape & fake nose sticker!
			var cb := Color("cfa268")
			var tape := Color("f5ebd1")
			GM.add(b, _tor(0.105, 0.118), _x(hc + Vector3(0, rh * 0.42, 0.0), Vector3(82, 0, 0)), _code(Color("e8434f"), H))
			for sx in [-1.0, 1.0]:
				var sxf: float = float(sx)
				var ep := hc + Vector3(0.095 * sxf, rh * 0.72, 0.01)
				var tilt: float = -14.0 * sxf + (9.0 if sxf > 0.0 else -3.0)   # slightly crooked!
				GM.add(b, Toon.box_mesh(Vector3(0.095, 0.115, 0.014)), _x(ep + Vector3(0.005 * sxf, 0.055, 0.0), Vector3(-5, 0, tilt)), _code(cb, H))
				GM.add(b, Toon.box_mesh(Vector3(0.052, 0.068, 0.018)), _x(ep + Vector3(0.005 * sxf, 0.05, 0.004), Vector3(-5, 0, tilt)), _code(Color("ff7fa6"), H))
				GM.add(b, Toon.box_mesh(Vector3(0.055, 0.018, 0.022)), _x(ep + Vector3(0.0, 0.005, 0.008), Vector3(0, 0, 16.0 * sxf)), _code(tape, H))
			# Cute "MEOW" wooden collar tag
			GM.add(b, _tor(0.102, 0.122), _x(neck, Vector3(70, 0, 0)), _code(Color("4fa3ff"), B))
			GM.add(b, Toon.box_mesh(Vector3(0.07, 0.042, 0.012)), _x(neck + Vector3(0, -0.075, 0.078), Vector3(18, 0, -6)), _code(tape, B))


## A flat ellipse sticker (like char_models dot(), on a low-poly disc).
static func _dot(b: Dictionary, p: Vector3, n: Vector3, w: float, h: float, c: Color, lift: float = 0.0, lx: float = 0.0, ly: float = 0.0, roll: float = 0.0) -> void:
	if not _meshes.has("disc"):
		_meshes["disc"] = Toon.sphere_mesh(1.0, -1.0, 8, 2)
	var fr: Basis = CM._frame(n)
	var bs := fr * Basis(Vector3.BACK, deg_to_rad(roll)) * Basis.from_scale(Vector3(w, h, 0.003))
	var o := p + fr.x * lx + fr.y * ly + n * (0.006 + lift)
	GM.add(b, _meshes["disc"], Transform3D(bs, o), c)


static func _tor(inner: float, outer: float) -> Mesh:
	var k := "t%.3f|%.3f" % [inner, outer]
	if not _meshes.has(k):
		var tm := Toon.torus_mesh(inner, outer)
		tm.rings = 12
		tm.ring_segments = 6
		_meshes[k] = tm
	return _meshes[k]
