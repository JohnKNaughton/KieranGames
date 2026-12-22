extends RefCounted
## Tall, CUTTABLE toon grass.
##   const Grass = preload("res://scripts/grass.gd")
##   Grass.patch(parent, center: Vector3, radius: float, count: int = 20)
## Adds a patch of tall cuttable grass on the ground around center (local to
## parent). Cut by the sword, rolls, bombs, arrows and galloping horses:
## anything that calls on_hit(dmg, from, how). Drops occasional sea glass,
## hearts (when hurt) and arrows (with the bow). Regrows after ~60 s offscreen.
##
## Cost: one MultiMesh (1 draw call) and one StaticBody3D per patch. The body
## sits on layer 4 (the "hittable" layer: sword overlap, arrows, bombs find it)
## with collision_mask 0, so it never blocks Wren, horses, the boat or enemies
## (none of them mask layer 4). Each clump is a small low cylinder shape owned
## directly by the body (no nodes), disabled while the clump is a stub.
## Bodies that should count as grassy ground for auto-scatter can set_meta("grassy", true).

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial
static var _shape: CylinderShape3D

const SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled, world_vertex_coords;
uniform vec3 push = vec3(0.0, -999.0, 0.0);
uniform vec3 wind = vec3(1.0, 0.0, 0.5);   // xy = direction (XZ), z = strength
uniform vec3 tip_col : source_color = vec3(0.92, 0.98, 0.42);
varying vec3 tint;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = INSTANCE_CUSTOM.a;
	vec3 base = INSTANCE_CUSTOM.rgb;
	float k = UV.y;
	// dark roots -> rich body -> sunny tips; stubs show a pale cut end
	tint = mix(base * 0.55, base * 1.12, smoothstep(0.0, 0.55, k));
	tint = mix(tint, tip_col, smoothstep(0.62, 1.0, k) * 0.7);
	if (h < 0.5) { tint = mix(base * 0.6, vec3(0.80, 0.86, 0.45), smoothstep(0.3, 1.0, k)); }
	VERTEX.y = o.y + (VERTEX.y - o.y) * h;
	float w = k * k * h;
	// sway leans and gusts along the global wind (gfx_ticker.gd feeds wind)
	float gust = 0.5 + 0.5 * sin(TIME * 1.1 - dot(o.xz, wind.xy) * 0.12);
	float sway = sin(TIME * 1.5 + o.x * 0.31 + o.z * 0.23) * 0.08 + sin(TIME * 3.3 + o.z * 0.7) * 0.03;
	vec2 wd = normalize(wind.xy + vec2(0.0001));
	vec3 bend = vec3(wd.x, 0.0, wd.y) * (sway + wind.z * (0.05 + 0.12 * gust));
	vec3 d = VERTEX - push;
	d.y = 0.0;
	float dl = length(d);
	if (dl < 1.3 && abs(o.y - push.y) < 1.8) {
		bend += (d / max(dl, 0.05)) * (1.3 - dl) * 0.75;
	}
	VERTEX += bend * w;
	VERTEX.y -= length(bend) * w * 0.35;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	ALBEDO = FRONT_FACING ? tint : tint * 0.88;
	ROUGHNESS = 1.0;
}
"""


static func patch(parent: Node, center: Vector3, radius: float, count: int = 20) -> void:
	var p := Patch.new()
	p.position = center
	p.radius = radius
	p.count = count
	p.seed_v = hash(Vector3i(center.round()) * 7 + Vector3i(count, 0, int(radius * 10.0)))
	parent.add_child(p)


static func mesh() -> ArrayMesh:
	if _mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 9
		for i in n:
			var a := i * TAU / n + (0.35 if i % 2 else 0.0)
			var h := 0.95 + float((i * 5) % 4) * 0.12
			var off := Vector3(cos(a), 0, sin(a)) * (0.06 + (i % 3) * 0.05)
			_blade(st, a, h, 0.085 + (i % 2) * 0.03, off)
		st.generate_normals()
		_mesh = st.commit()
	return _mesh


## A chunky curved blade: 2 segments, wide base, pointed tip leaning outward.
static func _blade(st: SurfaceTool, ang: float, h: float, w: float, off: Vector3) -> void:
	var dir := Vector3(cos(ang), 0, sin(ang))
	var side := Vector3(-dir.z, 0, dir.x)
	var p0 := off
	var p1 := off + dir * 0.12 + Vector3(0, h * 0.55, 0)
	var p2 := off + dir * 0.38 + Vector3(0, h, 0)
	var a0 := p0 - side * w
	var b0 := p0 + side * w
	var a1 := p1 - side * w * 0.7
	var b1 := p1 + side * w * 0.7
	for v in [[a0, 0.0], [b0, 0.0], [a1, 0.55], [b0, 0.0], [b1, 0.55], [a1, 0.55], [a1, 0.55], [b1, 0.55], [p2, 1.0]]:
		st.set_uv(Vector2(1.0, v[1]))
		st.add_vertex(v[0])


static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	return _mat


static func shape() -> CylinderShape3D:
	if _shape == null:
		_shape = CylinderShape3D.new()
		_shape.radius = 0.42
		_shape.height = 0.7
	return _shape


## Called every frame by main: grass bends away from Wren's feet.
static func tick() -> void:
	if _mat == null:
		return
	var p = Game.player
	if p and is_instance_valid(p):
		_mat.set_shader_parameter("push", p.global_position)


## Is this collider grassy ground? (terrain shader kind 0, a grass-coloured toon
## material, or meta "grassy")
static func is_grassy(c: Object) -> bool:
	return _ground_kind(c) == 0


## 0 grass, 1 sand, 3 wood/dock, -1 other
static func _ground_kind(c: Object) -> int:
	if c == null or not (c is Node):
		return -1
	if c.has_meta("grassy"):
		return 0 if c.get_meta("grassy") else -1
	for ch in (c as Node).get_children():
		if ch is MeshInstance3D:
			var m: Material = (ch as MeshInstance3D).material_override
			if m is ShaderMaterial:
				var k = (m as ShaderMaterial).get_shader_parameter("kind")
				if k != null:
					return int(k) if int(k) <= 1 else -1
			elif m is StandardMaterial3D:
				var col: Color = (m as StandardMaterial3D).albedo_color
				var tk := Toon.terrain_kind(col)
				if tk == 0 or tk == 1:
					return tk
				if col.h > 0.05 and col.h < 0.12 and col.s > 0.45 and col.v > 0.5 and col.v < 0.75:
					return 3
			return -1
	return -1


## Flat decorative overlays (plazas, paths, rugs) that rays pass through.
static func _decal_zones(root: Node, out: Array) -> void:
	for ch in root.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh and not (ch is MultiMeshInstance3D):
			var mi := ch as MeshInstance3D
			var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
			if bb.size.y < 0.4 and maxf(bb.size.x, bb.size.z) > 1.6 and not (mi.get_parent() is CollisionObject3D):
				var m: Material = mi.material_override
				var green := false
				if m is StandardMaterial3D:
					green = Toon.terrain_kind((m as StandardMaterial3D).albedo_color) == 0
				if not green:
					out.append(bb.grow(1.2))
		if ch.get_child_count() > 0 and not (ch is Patch):
			_decal_zones(ch, out)


static func _hittables(root: Node, out: Array) -> void:
	for ch in root.get_children():
		if ch is Node3D and not (ch is Patch) and (ch.has_method("on_hit") or ch.is_in_group("interactable")):
			out.append((ch as Node3D).global_position)
		if ch.get_child_count() > 0:
			_hittables(ch, out)


## World build: scatter patches over grassy ground on Gullhaven, Windmere and
## the small islands. Returns ambient sites for critters.gd:
## {"grass", "beach", "dock", "edge", "hub", "home", "patches"} (Arrays of Vector3).
## `skip` (staged boot): cells already scattered by an earlier call.
static func auto_scatter(main: Node3D, spawn: Vector3 = Vector3.INF, skip: Dictionary = {}) -> Dictionary:
	var sites := {"grass": [], "beach": [], "dock": [], "edge": [], "hub": [], "home": [], "patches": [], "spawn": spawn}
	var tree := main.get_tree()
	for i in 2:
		await tree.physics_frame
		if not is_instance_valid(main) or not main.is_inside_tree() or Game.main != main:
			return sites   # the scene was reloaded meanwhile
	var space := main.get_world_3d().direct_space_state
	var zones: Array = []
	_decal_zones(main, zones)
	var avoid: Array = []
	_hittables(main, avoid)
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var root: Node3D = main.get_node_or_null("CuttableGrass")
	if root == null:
		root = Node3D.new()
		root.name = "CuttableGrass"
		main.add_child(root)
	var cells: Array = []
	for cell in Game.island_kinds.keys():
		var kind: String = Game.island_kinds[cell]
		if kind == "keep" or skip.has(cell):
			continue
		cells.append(cell)
	var done_cells := 0
	var total_cells := maxi(1, cells.size())
	for cell in cells:
		var kind: String = Game.island_kinds[cell]
		if not skip.is_empty():   # staged far pass: an island per frame behind the title
			await tree.process_frame
			while is_instance_valid(main) and main.is_inside_tree() and Game.main == main and bool(main.get("_boot_paused")):
				await tree.process_frame
			if not is_instance_valid(main) or not main.is_inside_tree() or Game.main != main:
				return sites   # the scene was reloaded meanwhile
			space = main.get_world_3d().direct_space_state
		done_cells += 1
		if "_boot_grass_frac" in main:
			main.set("_boot_grass_frac", float(done_cells) / float(total_cells))
		var c: Vector3 = Game.cell_center(cell.x, cell.y)
		var step := 3.5 if kind != "small" else 4.0
		var R := 74.0
		if kind == "hub":
			R = 118.0   # Windmere: the pastures are outside the city walls
		var grass_pts: Array = []
		var x := -R
		while x <= R:
			var z := -R
			while z <= R:
				var jx := x + rng.randf_range(-1.2, 1.2)
				var jz := z + rng.randf_range(-1.2, 1.2)
				var from := Vector3(c.x + jx, 60.0, c.z + jz)
				var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 61.5, 0), 1)
				var hit := space.intersect_ray(q)
				z += step
				if hit.is_empty() or hit.normal.y < 0.86:
					continue
				var hp: Vector3 = hit.position
				var gk := _ground_kind(hit.collider)
				if gk == 0 and hp.y > 1.2 and hp.y < 30.0:
					if not _in_zones(hp, zones):
						grass_pts.append(hp)
				elif gk == 1 and hp.y > 0.5 and hp.y < 1.3:
					sites["beach"].append(hp)
				elif gk == 3 and hp.y > 0.6 and hp.y < 1.4:
					sites["dock"].append(hp)
			x += step
		# grass points next to sand = edges (frogs, turtles look from here)
		for gp in grass_pts:
			var v: Vector3 = gp
			sites["grass"].append(v)
			if kind == "hub":
				sites["hub"].append(v)
			elif kind == "home":
				sites["home"].append(v)
		_pick_edges(grass_pts, sites["edge"], c)
		# choose patch centres
		# readability pass: fewer, clearer patches (was 6 / home 18 / hub 20)
		var want := 4
		if kind == "home":
			want = 10
		elif kind == "hub":
			want = 12
		var chosen: Array = []
		var shuffled := grass_pts.duplicate()
		_shuffle(shuffled, rng)
		# Gullhaven: a few obvious patches close to the start so cutting is discoverable
		if kind == "home" and spawn != Vector3.INF:
			var near: Array = []
			for gp in grass_pts:
				var d := Vector2(gp.x - spawn.x, gp.z - spawn.z).length()
				if d > 4.5 and d < 11.0:
					near.append(gp)
			_shuffle(near, rng)
			for gp in near:
				if chosen.size() >= 3:
					break
				if _ok_center(gp, chosen, avoid, space, 6.0):
					chosen.append(gp)
		for gp in shuffled:
			if chosen.size() >= want:
				break
			if spawn != Vector3.INF and gp.distance_to(spawn) < 6.0:
				continue
			if _ok_center(gp, chosen, avoid, space, 10.0):
				chosen.append(gp)
		for i in chosen.size():
			var cp: Vector3 = chosen[i]
			var p := Patch.new()
			p.position = cp
			p.radius = rng.randf_range(2.2, 3.4) if i >= 3 or kind != "home" else 2.6
			p.count = int(p.radius * p.radius * 2.2) + rng.randi_range(0, 4)
			p.seed_v = rng.randi()
			p.strict = true
			p.zones = zones
			p.avoid = avoid
			p.ready_now = true
			root.add_child(p)
			sites["patches"].append(cp)
	return sites


static func _pick_edges(pts: Array, out: Array, c: Vector3) -> void:
	# the outermost grass points per angular sector
	var best := {}
	for gp in pts:
		var v: Vector3 = gp
		var a := int(floor((atan2(v.z - c.z, v.x - c.x) + PI) / TAU * 24.0))
		var d := Vector2(v.x - c.x, v.z - c.z).length()
		if not best.has(a) or best[a][0] < d:
			best[a] = [d, v]
	for k in best:
		out.append(best[k][1])


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


static func _in_zones(p: Vector3, zones: Array) -> bool:
	for z in zones:
		var bb: AABB = z
		if p.x > bb.position.x and p.x < bb.end.x and p.z > bb.position.z and p.z < bb.end.z and absf(p.y - bb.get_center().y) < 1.5:
			return true
	return false


static func _ok_center(p: Vector3, chosen: Array, avoid: Array, space: PhysicsDirectSpaceState3D, spacing: float) -> bool:
	for o in chosen:
		if (o as Vector3).distance_to(p) < spacing:
			return false
	for o in avoid:
		var a: Vector3 = o
		if Vector2(a.x - p.x, a.z - p.z).length() < 5.0 and absf(a.y - p.y) < 4.0:
			return false
	# open space: nothing solid (walls, fences, rocks, NPCs) right around it
	var sh := SphereShape3D.new()
	sh.radius = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), p + Vector3(0, 2.2, 0))
	q.collision_mask = 1 | 8
	return space.intersect_shape(q, 1).is_empty()


## One patch of clumps: a MultiMesh for looks, a layer-4 body for hits.
class Patch extends StaticBody3D:
	var radius := 3.0
	var count := 20
	var seed_v := 0
	var strict := false          # auto-scatter: only on grassy ground, outside zones
	var zones: Array = []
	var avoid: Array = []
	var ready_now := false
	var clumps := PackedVector3Array()   # local positions
	var tints: Array = []
	var cut_at := PackedFloat32Array()   # -1 = standing
	var owners := PackedInt32Array()
	var mm: MultiMesh
	var tick_t := 0.0

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		set_meta("bomb_bounce", true)   # flying bombs pass/bounce instead of going off
		add_to_group("cuttable_grass")
		set_process(false)
		if not ready_now:
			await get_tree().physics_frame
			await get_tree().physics_frame
		if is_inside_tree():
			_build()

	func _build() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		var space := get_world_3d().direct_space_state
		var gp := global_position
		var base_col := Color("4fae3a")
		var pts: Array = []
		var tries := 0
		while pts.size() < count and tries < count * 3:
			tries += 1
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * radius
			var w := gp + Vector3(cos(a) * r, 0, sin(a) * r)
			var q := PhysicsRayQueryParameters3D.create(w + Vector3(0, 2.5, 0), w - Vector3(0, 2.5, 0), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or hit.normal.y < 0.75:
				continue
			var hp: Vector3 = hit.position
			if strict:
				if not Grass_is_grassy(hit.collider):
					continue
				if _zoned(hp):
					continue
			var crowd := false
			for o in pts:
				if (o as Vector3).distance_to(hp) < 0.55:
					crowd = true
					break
			if not crowd:
				pts.append(hp)
		if pts.is_empty():
			queue_free()
			return
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = ResourceLoader.load("res://scripts/grass.gd").mesh()
		mm.instance_count = pts.size()
		var shp: Shape3D = ResourceLoader.load("res://scripts/grass.gd").shape()
		for i in pts.size():
			var lp := to_local(pts[i])
			clumps.append(lp)
			cut_at.append(-1.0)
			var sc := rng.randf_range(0.85, 1.25)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.15), sc))
			mm.set_instance_transform(i, Transform3D(b, lp - Vector3(0, 0.03, 0)))
			var tint := base_col.lerp(Color("7cc63e"), rng.randf_range(0.0, 0.5)).darkened(rng.randf_range(0.0, 0.1))
			tints.append(tint)
			mm.set_instance_custom_data(i, Color(tint.r, tint.g, tint.b, 1.0))
			var o := create_shape_owner(self)
			shape_owner_add_shape(o, shp)
			shape_owner_set_transform(o, Transform3D(Basis(), lp + Vector3(0, 0.35, 0)))
			owners.append(o)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = ResourceLoader.load("res://scripts/grass.gd").material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 100.0   # tufts are lost in the scatter beyond this
		mi.visibility_range_end_margin = 12.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)

	func Grass_is_grassy(c: Object) -> bool:
		return ResourceLoader.load("res://scripts/grass.gd").is_grassy(c)

	func _zoned(p: Vector3) -> bool:
		for z in zones:
			var bb: AABB = z
			if p.x > bb.position.x and p.x < bb.end.x and p.z > bb.position.z and p.z < bb.end.z and absf(p.y - bb.get_center().y) < 1.5:
				return true
		for o in avoid:
			var a: Vector3 = o
			if Vector2(a.x - p.x, a.z - p.z).length() < 2.2 and absf(a.y - p.y) < 3.0:
				return true
		return false

	## Anything that hits the patch cuts the clumps within its reach.
	func on_hit(_dmg: int, from: Vector3, how: String) -> void:
		if mm == null:
			return
		var c := from
		var r := 1.5
		var p = Game.player
		match how:
			"sword":
				r = 1.75
				if p and is_instance_valid(p) and from.distance_to(p.global_position) < 0.5:
					var f := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
					c = from + f * 1.25
			"roll":
				r = 1.2
				if p and is_instance_valid(p) and from.distance_to(p.global_position) < 0.5:
					c = from + p.roll_dir * 0.8
			"bomb":
				r = 3.6
			"horse":
				r = 1.9
			"arrow":
				r = 1.6
		var n := 0
		var first := Vector3.ZERO
		for i in clumps.size():
			if cut_at[i] >= 0.0:
				continue
			var w := to_global(clumps[i])
			if Vector2(w.x - c.x, w.z - c.z).length() < r and absf(w.y - c.y) < 2.6:
				_cut(i, w)
				if n == 0:
					first = w
				n += 1
		if n > 0:
			Sfx.play("swish", 0.12, -2.0 if n < 4 else 1.0)
			set_process(true)

	func _cut(i: int, w: Vector3) -> void:
		cut_at[i] = Game.now()
		var t: Color = tints[i]
		mm.set_instance_custom_data(i, Color(t.r, t.g, t.b, 0.24))
		shape_owner_set_disabled(owners[i], true)
		Fx.grass_cut(w + Vector3(0, 0.45, 0), t)
		var r := randf()
		var props = load("res://scripts/props.gd")
		if r < 0.20:
			props.drop(w + Vector3(0, 0.25, 0), "glass")
		elif r < 0.28 and Game.health < Game.max_gems * 2:
			props.drop(w + Vector3(0, 0.25, 0), "heart")
		elif r < 0.34 and Game.has("bow"):
			props.drop(w + Vector3(0, 0.25, 0), "arrows")

	func _process(delta: float) -> void:
		tick_t -= delta
		if tick_t > 0.0:
			return
		tick_t = 1.0
		var cam := get_viewport().get_camera_3d()
		var now := Game.now()
		var left := 0
		for i in clumps.size():
			if cut_at[i] < 0.0:
				continue
			if now - cut_at[i] < 60.0:
				left += 1
				continue
			var w := to_global(clumps[i])
			var hidden := cam == null or cam.global_position.distance_to(w) > 45.0 or not cam.is_position_in_frustum(w)
			if hidden:
				cut_at[i] = -1.0
				var t: Color = tints[i]
				mm.set_instance_custom_data(i, Color(t.r, t.g, t.b, 1.0))
				shape_owner_set_disabled(owners[i], false)
			else:
				left += 1
		if left == 0:
			set_process(false)

	## For tests: how many clumps are standing / cut.
	func standing() -> int:
		var n := 0
		for v in cut_at:
			if v < 0.0:
				n += 1
		return n
