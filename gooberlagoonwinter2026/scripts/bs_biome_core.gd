extends RefCounted
## BIOSLOP Slop Core decor (LEVELS-C): pulsing goo veins, wobbling tendrils,
## giant googly eyes, rift rings and the throbbing heart of the Slop.
##   const Core = preload("res://scripts/bs_biome_core.gd")
##   var B := Core.begin()            # {"d": toon, "g": glow, "p": pulsing goo}
##   Core.vein / tendril / eye / rift / bubbles (B, ...)
##   Core.commit(m, B, "CoreDecor")   # 3 draw calls. Call AFTER Kit.finish.
##   Core.heart(m, pos, r) -> Node3D  # animate with Core.beat(node, t)

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Moon = preload("res://scripts/bs_biome_moon.gd")

const GOO := Color("7dff4f")
const GOO_D := Color("3a9a2a")
const FLESH := Color("8a3a74")
const MAGENTA := Color("ff4fc8")
const PURPLE := Color("5a2a6a")

const PULSE_SH := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform float speed = 2.2;
uniform float boost = 1.7;
varying float ph;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ph = sin(TIME * speed - w.x * 0.18 + w.y * 0.1);
	VERTEX += NORMAL * ph * 0.08;
}
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb * (boost * (0.72 + 0.28 * ph)) + vec3(0.25, 0.5, 0.15) * rim * rim;
}
"""

static var _pulse: ShaderMaterial


static func pulse_mat() -> ShaderMaterial:
	if _pulse == null:
		var sh := Shader.new()
		sh.code = PULSE_SH
		_pulse = ShaderMaterial.new()
		_pulse.shader = sh
	return _pulse


static func begin() -> Dictionary:
	return {"d": GM.begin(), "g": GM.begin(), "p": GM.begin()}


static func commit(m: Node3D, B: Dictionary, nm: String) -> void:
	Moon.commit(m, B, nm)
	var b: Dictionary = B["p"]
	if (b["v"] as PackedVector3Array).size() > 0:
		var mi := MeshInstance3D.new()
		mi.name = nm + "_Pulse"
		mi.mesh = GM.commit(b)
		mi.material_override = pulse_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(mi)
	B["p"] = GM.begin()


## A wavy glowing goo vein from x0 to x1 around height y at depth z.
static func vein(B: Dictionary, x0: float, x1: float, y: float, z: float, amp: float = 1.2, r: float = 0.35, col: Color = GOO) -> void:
	var prev := Vector3(x0, y, z)
	var x := x0
	var k := 0
	while x < x1:
		x += 1.6
		k += 1
		var p := Vector3(x, y + sin(x * 0.35 + z) * amp, z + cos(x * 0.21) * 0.3)
		var d := p - prev
		var mid := (p + prev) * 0.5
		var ang := atan2(d.y, d.x)
		GM.add(B["p"], Toon.cyl_mesh(r, r, d.length() + r, 6), GM.xf(mid, Vector3(0, 0, rad_to_deg(ang) - 90.0)), col.lerp(GOO_D, 0.3 * float(k % 2)))
		if k % 4 == 0:
			GM.add(B["p"], Toon.sphere_mesh(r * 1.9, -1.0, 8, 4), GM.xf(p), col)
		prev = p


## A wobbly goo tendril: stacked shrinking blobs, leaning a bit.
static func tendril(B: Dictionary, x: float, y: float, z: float, h: float, lean: float = 0.0, col: Color = GOO) -> void:
	var n := int(h / 0.9)
	for i in n:
		var f := float(i) / maxf(1.0, float(n))
		var r := lerpf(0.9, 0.22, f) * (h / 8.0 + 0.5)
		GM.add(B["p"], Toon.sphere_mesh(r, -1.0, 8, 5), GM.xf(Vector3(x + sin(f * 3.0) * lean, y + i * 0.85, z)), col.lerp(MAGENTA, f * 0.25))


## A giant googly eye (toon; facing the camera).
static func eye(B: Dictionary, x: float, y: float, z: float, r: float, look: Vector2 = Vector2(-0.3, -0.1)) -> void:
	Moon.ball(B, Vector3(x, y, z), r * 1.12, FLESH)
	# ART (QA7 V-12): off-white, and the iris/pupil sit ON the eye (they were buried inside it,
	# so a bare white blob read as a health-cross pickup)
	Moon.ball(B, Vector3(x, y, z + r * 0.15), r, Color("ddd4c6"))
	var iris := Vector3(x + look.x * r * 0.45, y + look.y * r * 0.45, z + r * 1.08)
	Moon.ball(B, iris, r * 0.48, Color("7a3a6e"), Vector3(1, 1, 0.3))
	Moon.ball(B, iris + Vector3(0, 0, r * 0.1), r * 0.24, Color("140a18"), Vector3(1, 1, 0.3))


## A rift ring (the biome-hopping portal): glowing torus + swirl.
static func rift(B: Dictionary, x: float, y: float, z: float, r: float, col: Color = MAGENTA) -> void:
	GM.add(B["g"], Toon.torus_mesh(r - 0.5, r), GM.xf(Vector3(x, y, z), Vector3(90, 0, 0)), col)
	GM.add(B["g"], Toon.torus_mesh(r - 1.4, r - 1.1), GM.xf(Vector3(x, y, z - 0.3), Vector3(90, 0, 0)), GOO)
	for i in 8:
		var a := float(i) / 8.0 * TAU
		GM.add(B["p"], Toon.sphere_mesh(0.5, -1.0, 8, 4), GM.xf(Vector3(x + cos(a) * (r + 0.4), y + sin(a) * (r + 0.4), z)), GOO)


## Floating glow bubbles in a strip.
static func bubbles(B: Dictionary, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, n: int, seed_v: int, col: Color = GOO) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in n:
		# toon, not glowing, and pushed back: bright dots would read as bullets
		GM.add(B["d"], Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(Vector3(rng.randf_range(x0, x1), rng.randf_range(y0, y1), minf(-5.0, rng.randf_range(z0, z1))), Vector3.ZERO, Vector3.ONE * rng.randf_range(0.15, 0.4)), col.lerp(MAGENTA, rng.randf() * 0.4).lerp(Color("6a5a72"), 0.55).darkened(0.25))   # ART (QA7 V-4/V-12): desaturated, not goo green


## Goo stalagmite/rock spires in the background.
static func spires(B: Dictionary, x0: float, x1: float, z: float, seed_v: int, col: Color = PURPLE) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	# ART: organic stacked goo spires (were plain cones), built in one Art batch
	var Art = load("res://scripts/bs_art.gd")
	var ab = Art.begin()
	var x := x0
	while x < x1:
		var h := rng.randf_range(5.0, 16.0)
		var tip: Vector3 = Art.goo_spire(ab, rng, x, -2.0, z + rng.randf_range(-3.0, 3.0), h, rng.randf_range(1.5, 3.0), col.lerp(FLESH, rng.randf() * 0.5))
		if rng.randf() < 0.4:
			# ART (QA7 V-4): dull plum knob, not a glowing lime ball (read as a shot)
			GM.add(B["d"], Toon.sphere_mesh(0.6, -1.0, 8, 4), GM.xf(tip, Vector3.ZERO), col.lightened(0.15))
		x += rng.randf_range(4.0, 9.0)
	Art.into(B["d"], ab)


## The Heart of the Slop: a huge throbbing goo ball with veins and one big eye.
static func heart(m: Node3D, pos: Vector3, r: float) -> Node3D:
	var n := Node3D.new()
	n.name = "SlopHeart"
	m.add_child(n)
	n.position = pos
	var B := begin()
	GM.add(B["p"], Toon.sphere_mesh(r, -1.0, 28, 14), GM.xf(Vector3.ZERO), GOO_D)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 14:
		var a := rng.randf() * TAU
		var b := rng.randf_range(-1.2, 1.2)
		var d := Vector3(cos(a) * cos(b), sin(b), absf(sin(a)) * cos(b) + 0.2).normalized()
		GM.add(B["p"], Toon.sphere_mesh(r * rng.randf_range(0.15, 0.3), -1.0, 10, 5), GM.xf(d * r * 0.92), GOO.lerp(MAGENTA, rng.randf() * 0.3))
	eye(B, 0.0, r * 0.15, r * 0.78, r * 0.32, Vector2(-0.4, -0.2))
	Moon.commit(n, B, "HeartToon")
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(B["p"])
	mi.material_override = pulse_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


static func beat(n: Node3D, t: float) -> void:
	if n == null or not is_instance_valid(n):
		return
	var k := 1.0 + 0.05 * sin(t * 4.2) + 0.04 * maxf(0.0, sin(t * 8.4))
	n.scale = Vector3(k, 1.0 / k * 1.02, k)
