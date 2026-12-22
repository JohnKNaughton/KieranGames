extends Node3D
## Pooled battle effects for the Northern Front (northfront.gd): glitter
## flares with trails, spell bolts, glitter sparks, flashes, smoke / dust
## puffs and flat shockwave rings. Everything is drawn by THREE MultiMeshes
## (additive billboards, soft smoke spheres, additive rings): no lights, no
## per-effect nodes. Positions are local to this node (placed at the cell
## centre, unrotated). Call step(delta) only while the cell is active.
## Nobody gets hurt: impacts call `on_impact` (owner decides: poof, splash,
## rock the boat a little).

const Toon = preload("res://scripts/toon.gd")

var np := 40          # projectile pool
var tr := 8           # trail dots per projectile
var nsp := 220        # spark pool (spells, glitter bursts, embers)
var nfl := 28         # flash pool
var npf := 150        # puff pool
var nrg := 14         # ring pool
var extra := 0        # caller-driven additive slots (beacons, orbs), set via glow()

var on_impact: Callable          # func(pos: Vector3, col: Color, size: float, kind: String)
var proj: Array = []
var sparks: Array = []
var flashes: Array = []
var puffs: Array = []
var rings: Array = []
var flare_mm: MultiMesh
var puff_mm: MultiMesh
var ring_mm: MultiMesh
var night := 0.0
var t := 0.0
var shots := 0
var hits := 0
var _zero := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -60, 0))
var _glow_n := 0

static var _flare_shader: Shader
static var _puff_shader: Shader
static var _ring_shader: Shader


func setup(n_proj: int = 40, n_spark: int = 220, n_puff: int = 150, n_extra: int = 0) -> void:
	np = n_proj
	nsp = n_spark
	npf = n_puff
	extra = n_extra
	_shaders()
	var half := 200.0
	var aabb := AABB(Vector3(-half, -20, -half), Vector3(half * 2.0, 140, half * 2.0))
	var fm := ShaderMaterial.new()
	fm.shader = _flare_shader
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	flare_mm = MultiMesh.new()
	flare_mm.transform_format = MultiMesh.TRANSFORM_3D
	flare_mm.use_colors = true
	flare_mm.mesh = q
	flare_mm.instance_count = np * (tr + 1) + nsp + nfl + extra
	_mmi("Flares", flare_mm, fm, aabb)
	var pm := ShaderMaterial.new()
	pm.shader = _puff_shader
	puff_mm = MultiMesh.new()
	puff_mm.transform_format = MultiMesh.TRANSFORM_3D
	puff_mm.use_colors = true
	puff_mm.mesh = Toon.sphere_mesh(0.5, -1.0, 10, 5)
	puff_mm.instance_count = npf
	_mmi("Puffs", puff_mm, pm, aabb)
	var rm := ShaderMaterial.new()
	rm.shader = _ring_shader
	var rq := QuadMesh.new()
	rq.size = Vector2(2, 2)
	rq.orientation = PlaneMesh.FACE_Y
	ring_mm = MultiMesh.new()
	ring_mm.transform_format = MultiMesh.TRANSFORM_3D
	ring_mm.use_colors = true
	ring_mm.mesh = rq
	ring_mm.instance_count = nrg
	_mmi("Rings", ring_mm, rm, aabb)
	for i in np:
		proj.append({"on": false, "p0": Vector3.ZERO, "p1": Vector3.ZERO, "h": 10.0, "t": 0.0, "dur": 1.0, "col": Color.WHITE, "size": 1.0, "trail": [], "tt": 0.0, "kind": "", "st": 0.0, "shown": true})
	for i in nsp:
		sparks.append({"t": 9.0, "life": 1.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "g": 0.0, "col": Color.WHITE, "size": 1.0, "shown": true})
	for i in nfl:
		flashes.append({"t": 9.0, "life": 0.4, "pos": Vector3.ZERO, "col": Color.WHITE, "size": 1.0, "shown": true})
	for i in npf:
		puffs.append({"t": 9.0, "life": 1.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "size": 1.0, "col": Color.WHITE, "shown": true})
	for i in nrg:
		rings.append({"t": 9.0, "life": 0.6, "pos": Vector3.ZERO, "col": Color.WHITE, "r": 4.0, "shown": true})
	for i in flare_mm.instance_count:
		flare_mm.set_instance_transform(i, _zero)
		flare_mm.set_instance_color(i, Color(0, 0, 0, 0))
	for i in npf:
		puff_mm.set_instance_transform(i, _zero)
		puff_mm.set_instance_color(i, Color(0, 0, 0, 0))
	for i in nrg:
		ring_mm.set_instance_transform(i, _zero)
		ring_mm.set_instance_color(i, Color(0, 0, 0, 0))


func _mmi(n: String, mm: MultiMesh, m: Material, aabb: AABB) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.name = n
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = aabb
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _shaders() -> void:
	if _flare_shader != null:
		return
	_flare_shader = Shader.new()
	_flare_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec4 col;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	col = COLOR;
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = dot(d, d);
	float halo = exp(-r * 4.5);
	float core = exp(-r * 40.0);
	ALBEDO = col.rgb * halo + vec3(core) * 2.2;
	ALPHA = clamp((halo + core) * col.a, 0.0, 1.0);
}
"""
	_puff_shader = Shader.new()
	_puff_shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
varying vec4 col;
void vertex() { col = COLOR; }
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = col.rgb * (0.8 + 0.2 * f);
	ALPHA = col.a * smoothstep(0.0, 0.6, f);
}
"""
	_ring_shader = Shader.new()
	_ring_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec4 col;
void vertex() { col = COLOR; }
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float band = exp(-pow((r - 0.86) * 11.0, 2.0));
	float inner = smoothstep(0.86, 0.2, r) * 0.18;
	ALBEDO = col.rgb * (band + inner);
	ALPHA = clamp((band + inner) * col.a, 0.0, 1.0) * step(r, 1.0);
}
"""


# ================================================================== spawning

## A lobbed glitter flare (kind "flare"), a straight-ish spell bolt ("bolt")
## or a firework shell ("shell", bursts in the air). Returns false when the
## pool is full.
func launch(from: Vector3, to: Vector3, c: Color, size: float = 1.0, h: float = 10.0, speed: float = 1.0, kind: String = "flare") -> bool:
	for pr in proj:
		if pr["on"]:
			continue
		pr["on"] = true
		pr["p0"] = from
		pr["p1"] = to
		pr["h"] = h
		pr["t"] = 0.0
		pr["dur"] = clampf(from.distance_to(to) / 34.0, 0.6, 3.6) / speed
		pr["col"] = c
		pr["size"] = size
		var tr0: Array = []
		for k in tr:
			tr0.append(from)
		pr["trail"] = tr0
		pr["tt"] = 0.0
		pr["st"] = 0.0
		pr["kind"] = kind
		shots += 1
		return true
	return false


func flash(p: Vector3, c: Color, size: float, life: float = 0.45) -> void:
	for f in flashes:
		if float(f["t"]) >= float(f["life"]):
			f["t"] = 0.0
			f["life"] = life
			f["pos"] = p
			f["col"] = c
			f["size"] = size
			return


func puff(p: Vector3, vel: Vector3, c: Color, size: float, life: float) -> void:
	for f in puffs:
		if float(f["t"]) >= float(f["life"]):
			f["t"] = 0.0
			f["life"] = life
			f["pos"] = p
			f["vel"] = vel
			f["col"] = c
			f["size"] = size
			return


func spark(p: Vector3, vel: Vector3, c: Color, size: float, life: float, g: float = 6.0) -> void:
	for f in sparks:
		if float(f["t"]) >= float(f["life"]):
			f["t"] = 0.0
			f["life"] = life
			f["pos"] = p
			f["vel"] = vel
			f["col"] = c
			f["size"] = size
			f["g"] = g
			return


func ring(p: Vector3, c: Color, r: float, life: float = 0.6) -> void:
	for f in rings:
		if float(f["t"]) >= float(f["life"]):
			f["t"] = 0.0
			f["life"] = life
			f["pos"] = p
			f["col"] = c
			f["r"] = r
			return


## Glitter burst: n sparks flying out of p.
func burst(p: Vector3, c: Color, n: int = 10, spd: float = 6.0, size: float = 0.6) -> void:
	for k in n:
		var v := Vector3(randf_range(-1, 1), randf_range(0.2, 1.3), randf_range(-1, 1)).normalized() * spd * randf_range(0.5, 1.0)
		spark(p, v, c, size * randf_range(0.7, 1.3), randf_range(0.5, 1.0), 7.0)


## The big cartoon POOF: flash + shockwave ring + glitter + smoke.
func boom(p: Vector3, c: Color, size: float = 1.0, ground_y: float = -999.0) -> void:
	flash(p + Vector3(0, 0.5, 0), c, 6.0 * size, 0.5)
	ring(Vector3(p.x, (ground_y if ground_y > -900.0 else p.y) + 0.25, p.z), c, 7.0 * size, 0.55)
	burst(p, c, int(6 + 4 * size), 7.0 * size, 0.7)
	var tint := Color(minf(1.0, c.r * 0.25 + 0.75), minf(1.0, c.g * 0.25 + 0.75), minf(1.0, c.b * 0.25 + 0.75), 0.85)
	for k in 3:
		puff(p + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 2.6), randf_range(-1.5, 1.5)), tint, 1.8 * size, 1.3)


## A water splash plume (no damage).
func splash(p: Vector3, size: float = 1.0) -> void:
	for k in 4:
		puff(Vector3(p.x + randf_range(-0.8, 0.8), 0.2, p.z + randf_range(-0.8, 0.8)), Vector3(randf_range(-1.0, 1.0), randf_range(5.0, 9.0) * size, randf_range(-1.0, 1.0)), Color(0.95, 0.98, 1.0, 0.9), 1.1 * size, 0.9)
	ring(Vector3(p.x, 0.15, p.z), Color(0.7, 0.9, 1.0), 5.0 * size, 0.7)


## Brown dust cloud (hooves, wheels).
func dust(p: Vector3, size: float = 1.0) -> void:
	puff(p + Vector3(randf_range(-0.6, 0.6), 0.3, randf_range(-0.6, 0.6)), Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1)), Color(0.86, 0.76, 0.6, 0.7), 1.4 * size, 1.4)


## Additive slot driven by the caller every frame (beacons, wand orbs).
## Call glow_begin() then glow(p, c, s) for each, up to `extra`.
func glow_begin() -> void:
	_glow_n = 0


func glow(p: Vector3, c: Color, s: float) -> void:
	if _glow_n >= extra:
		return
	var i := np * (tr + 1) + nsp + nfl + _glow_n
	flare_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), p))
	flare_mm.set_instance_color(i, c)
	_glow_n += 1


func glow_end() -> void:
	for k in range(_glow_n, extra):
		var i := np * (tr + 1) + nsp + nfl + k
		flare_mm.set_instance_transform(i, _zero)


func active_count() -> int:
	var n := 0
	for pr in proj:
		if pr["on"]:
			n += 1
	return n


# ================================================================== update

func step(delta: float) -> void:
	t += delta
	var boost := 1.0 + night * 0.6
	var idx := 0
	for pr in proj:
		if pr["on"]:
			var tt: float = float(pr["t"]) + delta
			pr["t"] = tt
			var u := tt / float(pr["dur"])
			var kind: String = pr["kind"]
			if u >= 1.0 or (kind == "shell" and u >= 0.55):
				pr["on"] = false
				hits += 1
				var endp: Vector3 = pr["p1"]
				if kind == "shell":
					var p0s: Vector3 = pr["p0"]
					endp = p0s.lerp(endp, u) + Vector3(0, 4.0 * float(pr["h"]) * u * (1.0 - u), 0)
				if on_impact.is_valid():
					on_impact.call(endp, pr["col"], float(pr["size"]), kind)
			else:
				var p0: Vector3 = pr["p0"]
				var p1: Vector3 = pr["p1"]
				var pos := p0.lerp(p1, u) + Vector3(0, 4.0 * float(pr["h"]) * u * (1.0 - u), 0)
				var c: Color = pr["col"]
				if kind.begins_with("bolt"):
					pos += Vector3(sin(t * 17.0 + idx), cos(t * 13.0 + idx), 0) * 0.5
				var trl: Array = pr["trail"]
				pr["tt"] = float(pr["tt"]) + delta
				if float(pr["tt"]) > 0.028:
					pr["tt"] = 0.0
					trl.pop_back()
					trl.push_front(pos)
				pr["st"] = float(pr["st"]) + delta
				if float(pr["st"]) > (0.05 if kind.begins_with("bolt") else 0.1):
					pr["st"] = 0.0
					if kind.begins_with("bolt"):
						spark(pos, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.5, c, 0.5, 0.6, 0.5)
					elif night < 0.55 and float(pr["size"]) > 0.6:
						var mx := maxf(0.01, maxf(c.r, maxf(c.g, c.b)))
						puff(pos, Vector3(0, 0.4, 0), Color(0.55 + 0.45 * c.r / mx, 0.55 + 0.45 * c.g / mx, 0.55 + 0.45 * c.b / mx, 0.5 * (1.0 - night)), 0.8 * float(pr["size"]), 1.0)
				pr["shown"] = true
				var s: float = float(pr["size"]) * boost
				flare_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ONE * s * (3.4 + sin(t * 30.0 + idx) * 0.4)), pos))
				flare_mm.set_instance_color(idx, Color(c.r, c.g, c.b, 1.0))
				for k in tr:
					var f: float = 1.0 - float(k + 1) / float(tr + 1)
					flare_mm.set_instance_transform(idx + 1 + k, Transform3D(Basis.from_scale(Vector3.ONE * s * (0.8 + 2.0 * f)), trl[k]))
					flare_mm.set_instance_color(idx + 1 + k, Color(c.r, c.g, c.b, 0.7 * f))
				idx += tr + 1
				continue
		if pr["shown"]:
			pr["shown"] = false
			for k in tr + 1:
				flare_mm.set_instance_transform(idx + k, _zero)
		idx += tr + 1
	for f in sparks:
		var ft: float = float(f["t"])
		var life: float = float(f["life"])
		if ft < life:
			ft += delta
			f["t"] = ft
			var v: Vector3 = f["vel"]
			v.y -= float(f["g"]) * delta
			v *= 1.0 - minf(1.0, 0.8 * delta)
			f["vel"] = v
			var sp: Vector3 = (f["pos"] as Vector3) + v * delta
			f["pos"] = sp
			var k := ft / life
			var c: Color = f["col"]
			var tw := 0.6 + 0.4 * sin(t * 40.0 + idx * 1.7)
			flare_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ONE * float(f["size"]) * boost * (1.0 - k * 0.5) * tw), sp))
			flare_mm.set_instance_color(idx, Color(c.r, c.g, c.b, 1.0 - k))
			f["shown"] = true
		elif f["shown"]:
			f["shown"] = false
			flare_mm.set_instance_transform(idx, _zero)
		idx += 1
	for f in flashes:
		var ft: float = float(f["t"])
		var life: float = float(f["life"])
		if ft < life:
			ft += delta
			f["t"] = ft
			var k := clampf(ft / life, 0.0, 1.0)
			var c: Color = f["col"]
			flare_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ONE * float(f["size"]) * boost * (0.5 + k * 1.2)), f["pos"]))
			flare_mm.set_instance_color(idx, Color(c.r, c.g, c.b, (1.0 - k) * (1.0 - k)))
			f["shown"] = true
		elif f["shown"]:
			f["shown"] = false
			flare_mm.set_instance_transform(idx, _zero)
		idx += 1
	var j := 0
	for f in puffs:
		var ft: float = float(f["t"])
		var life: float = float(f["life"])
		if ft < life:
			ft += delta
			f["t"] = ft
			var k := clampf(ft / life, 0.0, 1.0)
			var v: Vector3 = f["vel"]
			v.y -= 3.0 * delta if v.y > 3.0 else 0.0
			v *= 1.0 - minf(1.0, 1.5 * delta)
			f["vel"] = v
			f["pos"] = (f["pos"] as Vector3) + v * delta
			var c: Color = f["col"]
			puff_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * float(f["size"]) * (0.6 + k * 1.1)), f["pos"]))
			puff_mm.set_instance_color(j, Color(c.r, c.g, c.b, c.a * (1.0 - k)))
			f["shown"] = true
		elif f["shown"]:
			f["shown"] = false
			puff_mm.set_instance_transform(j, _zero)
		j += 1
	j = 0
	for f in rings:
		var ft: float = float(f["t"])
		var life: float = float(f["life"])
		if ft < life:
			ft += delta
			f["t"] = ft
			var k := clampf(ft / life, 0.0, 1.0)
			var c: Color = f["col"]
			var rr: float = float(f["r"]) * (0.25 + 0.75 * sqrt(k))
			ring_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3(rr, 1.0, rr)), f["pos"]))
			ring_mm.set_instance_color(j, Color(c.r, c.g, c.b, (1.0 - k) * 1.4))
			f["shown"] = true
		elif f["shown"]:
			f["shown"] = false
			ring_mm.set_instance_transform(j, _zero)
		j += 1


## Hide every effect at once (cell went inactive).
func clear() -> void:
	for pr in proj:
		pr["on"] = false
	for arr in [sparks, flashes, puffs, rings]:
		for f in arr:
			f["t"] = 99.0
	step(0.0)
