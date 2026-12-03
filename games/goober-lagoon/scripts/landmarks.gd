extends Node
## LANDMARKS (world-readability agent): the shared "where do I go?" language.
##   - Landing flag: every island's landing spot gets the same chunky white pole
##     with red bands and a big golden pennant, readable from the sea. Custom
##     islands: beside their Welcome sign. Gullhaven: the end of its dock.
##   - Stepping-stone paths: pale outlined stones from each custom island's
##     landing to its main activity hosts (the ★ people). One MultiMesh per
##     island, no collision, no lights.
## Added by world_islands.gd after activities.gd WelcomeSigns, whose placed
## signs it reads once they're down. Screenshots: --only=RD (isle_extras.gd).

const Toon = preload("res://scripts/toon.gd")
const ACTS = preload("res://scripts/activities.gd")
const GrassScript = preload("res://scripts/grass.gd")

const FLAG := Color("ffcf26")
const POLE := Color("fbf7ee")
const BAND := Color("e0453a")
const STONE := Color("efe3c2")
const STONE_SAND := Color("b48a5a")
const STEP := 1.55

var world
var flags: Array = []        # [island name, Node3D] (tests / views read this)
var paths := {}              # island name -> stone count


func _ready() -> void:
	name = "Landmarks"
	for i in 6:
		if not is_inside_tree():   # the world reloaded while we waited
			return
		await get_tree().physics_frame
	if world == null:
		return
	var ws = world.get_node_or_null("WelcomeSigns")
	var tries := 0
	while ws != null and (ws.placed as Array).is_empty() and tries < 30:
		tries += 1
		if not is_inside_tree():
			return
		await get_tree().physics_frame
	if ws != null:
		for e in ws.placed:
			var sp = e[1]
			if not is_instance_valid(sp):
				continue
			var isl: Node3D = (sp as Node3D).get_parent() as Node3D
			var at: Vector3 = (sp as Node3D).global_position
			var fp := _ground(at + Vector3(-2.2, 0, 0.6), at.y)
			flags.append([str(e[0]), landing_flag(isl, isl.to_local(fp))])
			_path_for(str(e[0]), isl, at)
	var home = Game.main.get("home") if Game.main else null
	if home is Node3D:
		# the end of Gullhaven's dock (home_island.gd _dock: deck top y 1.0, x 54..80)
		flags.append(["Gullhaven", landing_flag(home, Vector3(79.2, 1.0, 2.3))])


## The landing flag. `pos` is local to `parent`, on the ground.
static func landing_flag(parent: Node3D, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "LandingFlag"
	root.position = pos
	parent.add_child(root)
	var h := 8.2
	Toon.cyl(root, 0.13, 0.16, h, POLE, Vector3(0, h * 0.5, 0), Vector3.ZERO, true, 8)
	for y in [1.4, 3.6, 5.8]:
		Toon.cyl(root, 0.165, 0.165, 0.45, BAND, Vector3(0, y, 0), Vector3.ZERO, false, 8)
	Toon.cyl(root, 0.32, 0.4, 0.3, Color("6b4423"), Vector3(0, 0.15, 0), Vector3.ZERO, true, 8)
	# a big solid golden pennant (static, lightly self-lit so it never goes murky)
	var pen := Toon.add_mesh(root, Toon.prism_mesh(Vector3(1.9, 3.3, 0.14)), FLAG, Vector3(1.78, h - 1.05, 0), Vector3(0, 0, -90))
	pen.name = "Pennant"
	pen.material_override = Toon.mat(FLAG, true, 0.35)
	pen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top := Toon.ball(root, 0.24, FLAG, Vector3(0, h + 0.12, 0), Vector3.ONE, true)
	top.material_override = Toon.mat(FLAG, true, 0.6)
	return root


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_viewport().get_world_3d().direct_space_state.intersect_ray(q)


func _ground(p: Vector3, fallback_y: float) -> Vector3:
	var h := _ray(Vector3(p.x, p.y + 20.0, p.z), Vector3(p.x, p.y - 20.0, p.z))
	return Vector3(p.x, float(h.position.y) if not h.is_empty() else fallback_y, p.z)


## Stones from the landing to (up to) three activity hosts on this island,
## nearest first; islands without hosts get a short path toward their middle.
func _path_for(isl_name: String, isl: Node3D, start: Vector3) -> void:
	var goals: Array = []
	_find_hosts(isl, goals)
	goals.sort_custom(func(a, b): return start.distance_to(a) < start.distance_to(b))
	if goals.size() > 3:
		goals.resize(3)
	if goals.is_empty():
		var mid := isl.global_position
		var dir := Vector3(mid.x - start.x, 0, mid.z - start.z)
		goals.append(start + dir.normalized() * minf(dir.length() * 0.6, 28.0))
	var xf: Array = []          # [Transform3D, on_sand]
	var used: Array = []
	for g in goals:
		_stones(start, g, xf, used)
	if xf.is_empty():
		return
	# pale stones on grass, warm darker ones on sand: the path reads on both
	var inv := isl.global_transform.affine_inverse()
	for sand in [false, true]:
		var mine: Array = xf.filter(func(e): return e[1] == sand)
		if mine.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Toon.cyl_mesh(0.5, 0.56, 0.12, 7)
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, inv * (mine[i][0] as Transform3D))
		var mi := MultiMeshInstance3D.new()
		mi.name = "PathStonesSand" if sand else "PathStones"
		mi.multimesh = mm
		mi.material_override = Toon.mat(STONE_SAND if sand else STONE, true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 170.0
		isl.add_child(mi)
	paths[isl_name] = xf.size()


## Docks, decks and stages are box bodies; island ground never is.
static func _boxy(c: Object) -> bool:
	if not (c is Node):
		return true
	for ch in (c as Node).get_children():
		if ch is CollisionShape3D:
			return (ch as CollisionShape3D).shape is BoxShape3D
	return false


func _find_hosts(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Node3D and "npc_name" in c and ACTS.is_host(str(c.get("npc_name"))):
			out.append((c as Node3D).global_position)
		if c.get_child_count() > 0 and not (c is CollisionObject3D):
			_find_hosts(c, out)


func _stones(a: Vector3, b: Vector3, out: Array, used: Array) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var ln := flat.length()
	if ln < 4.0:
		return
	var dir := flat / ln
	var side := dir.cross(Vector3.UP)
	var prev_y := a.y
	var d := 1.6
	var k := 0
	while d < ln - 2.6:
		var p := a + dir * d + side * (0.28 if k % 2 == 0 else -0.28)
		d += STEP
		k += 1
		var h := _ray(Vector3(p.x, maxf(a.y, b.y) + 12.0, p.z), Vector3(p.x, minf(a.y, b.y) - 6.0, p.z))
		if h.is_empty():
			continue
		var hp: Vector3 = h.position
		var nrm: Vector3 = h.normal
		if nrm.y < 0.8 or absf(hp.y - prev_y) > 1.1 or hp.y < 0.45:
			continue   # cliff, rooftop / prop, or the surf line
		var gk := GrassScript._ground_kind(h.collider)
		if (gk != 0 and gk != 1) or _boxy(h.collider):
			prev_y = hp.y
			continue   # only on open grass / sand: docks, decks and plazas are already paths
		prev_y = hp.y
		var near := false
		for u in used:
			if (u as Vector3).distance_to(hp) < 1.0:
				near = true
				break
		if near:
			continue
		used.append(hp)
		var up := nrm.normalized()
		var fwd := side.cross(up).normalized()
		var bs := Basis(up.cross(fwd).normalized(), up, fwd)
		bs = bs * Basis(Vector3.UP, float((k * 37) % 360) * 0.0174533)
		var s := 0.85 + float((k * 13) % 5) * 0.06
		out.append([Transform3D(bs.scaled(Vector3(s, 1.0, s)), hp + up * 0.02), gk == 1])


# ====================================================================== shots

## --only=RD : arrival at each island's landing, looking inland, plus a high
## view from the sea (isle_extras.gd debug_views appends these).
static func debug_views(main: Node3D) -> Array:
	var out: Array = []
	if main.world == null:
		return out
	var ws = main.world.get_node_or_null("WelcomeSigns")
	if ws != null:
		var k := 0
		for e in ws.placed:
			var sp = e[1]
			if not is_instance_valid(sp):
				continue
			var at: Vector3 = (sp as Node3D).global_position
			var key: String = str(e[0]).split(" ")[0].to_lower()
			out.append({"name": "RD%d_%s_land" % [k, key], "pos": at + Vector3(1.5, 0.3, -2.5), "yaw": 0.0, "pitch": -0.32, "face": PI})
			out.append({"name": "RD%d_%s_sea" % [k, key], "boat": true, "pos": Vector3(at.x, 0, at.z + 34.0), "yaw": 0.0, "pitch": -0.22, "heading": PI})
			k += 1
	var home = main.get("home")
	if home is Node3D:
		out.append({"name": "RDh_home_dock", "boat": true, "pos": (home as Node3D).to_global(Vector3(112, 0, 10)), "yaw": PI * 0.5, "pitch": -0.2, "heading": -PI * 0.5})
		out.append({"name": "RDh_home_village", "pos": (home as Node3D).to_global(Vector3(2, 2.3, 10)), "yaw": PI * 0.75, "pitch": -0.28})
	return out
