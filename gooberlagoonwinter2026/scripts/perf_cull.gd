extends Node
## Distance culling for whole islands. Works on root nodes only (children of
## the world, the home island and main's sea barrels), so anything other
## scripts add to an island is culled with it. A root far from both the camera
## and Wren is hidden (the horizon silhouettes in main.gd stand in for it);
## a root whose children spread over a huge area is split into its children.
## Only nodes this script hid are ever shown again (meta "_culled").
## Run with -- --nocull to switch it off.

const SHOW_DIST := 470.0       # hide beyond this (silhouettes start at 430)
const HYST := 20.0
const MAX_SPREAD := 170.0      # roots wider than this are culled per child
## Size-based draw distance for every mesh under a root that has none yet:
## pebbles vanish at ~45 m, trees at ~150 m, big landmarks never.
const RANGE_PER_M := 55.0
const RANGE_MIN := 45.0
const BIG := 9.0               # radius (m) from which a mesh keeps no limit
const NO_SHADOW_R := 0.35      # tiny bits stop casting shadows
var ranged := 0

var main: Node3D
var roots: Array = []          # [Node3D, Vector2 center]
var sig := -1
var recheck := 0.0
var enabled := true
var pinned: Array = []


func _init(m: Node3D) -> void:
	main = m
	name = "PerfCull"


func _ready() -> void:
	process_priority = -10
	enabled = not "--nocull" in OS.get_cmdline_user_args()
	set_process(enabled)


func _signature() -> int:
	var s := 0
	for ch in main.get_children():
		if ch.name == "SideContent" or ch.has_meta("cull_root"):
			s += 7 + ch.get_child_count() * 31
	if main.world:
		s += main.world.get_child_count() * 1000
	if main.home:
		s += main.home.get_child_count() * 1000000
	if main.has_node("SideContent"):   # content agent
		s += 7
		var fol = main.get_node_or_null("SideContent/MonkeyFollowers")
		if fol and "changes" in fol:
			s += int(fol.changes) * 17   # monkeys moved between Monkeyshine and main
	return s


func _spread(n: Node3D) -> float:
	var c := n.global_position
	var r := 0.0
	for ch in n.get_children():
		if ch is Node3D:
			var p: Vector3 = ch.global_position
			r = maxf(r, Vector2(p.x - c.x, p.z - c.z).length())
	return r


func _add(n: Node, depth: int) -> void:
	if not (n is Node3D) or n.name == "Citadel" or n == Game.player or n == Game.boat:
		return
	if n.has_meta("no_cull"):
		return
	var n3: Node3D = n
	if depth < 2 and _spread(n3) > MAX_SPREAD:
		for ch in n3.get_children():
			_add(ch, depth + 1)
		return
	var c := n3.global_position
	roots.append([n3, Vector2(c.x, c.z)])
	_ranges(n3)


func _ranges(n: Node) -> void:
	if n is GeometryInstance3D and not n.has_meta("_vr"):
		var g: GeometryInstance3D = n
		g.set_meta("_vr", true)
		if g.visibility_range_end <= 0.0 and not (g is MultiMeshInstance3D) and not (g is GPUParticles3D) and not (g is CPUParticles3D):
			var ab: AABB = g.get_aabb()
			var s: Vector3 = g.global_basis.get_scale()
			var r: float = ab.size.length() * 0.5 * maxf(s.x, maxf(s.y, s.z))
			if r < BIG and r > 0.0:
				g.visibility_range_end = maxf(RANGE_MIN, r * RANGE_PER_M)
				g.visibility_range_end_margin = 8.0
				ranged += 1
			if r < NO_SHADOW_R:
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_ranges(ch)


func collect() -> void:
	for e in roots:
		var n = e[0]
		if is_instance_valid(n) and n.has_meta("_culled"):
			n.visible = true
			n.remove_meta("_culled")
	roots.clear()
	if main.world:
		for ch in main.world.get_children():
			_add(ch, 0)
	if main.home:
		_add(main.home, 0)
	if main.has_node("SideContent"):   # content agent: sea landmarks (side_content.gd), culled per landmark
		for ch in main.get_node("SideContent").get_children():
			_add(ch, 1)
	for ch in main.get_children():
		if ch.name == "SideContent" or ch.has_meta("cull_root"):
			# static content added straight under main (landmarks etc.):
			# opt in with meta "cull_root"; wide roots split per child
			_add(ch, 0)
		elif ch.has_meta("sea_barrel"):
			_add(ch, 2)
	sig = _signature()


func _process(delta: float) -> void:
	if not enabled or main.world == null:
		return
	recheck -= delta
	if recheck <= 0.0:
		recheck = 1.0
		if _signature() != sig:
			collect()
	var cam := main.get_viewport().get_camera_3d()
	var p = Game.player
	if cam == null or p == null:
		return
	var a := Vector2(cam.global_position.x, cam.global_position.z)
	var b := Vector2(p.global_position.x, p.global_position.z)
	# High-altitude flight visibility: expand draw radius smoothly when flying high
	var alt := maxf(cam.global_position.y, p.global_position.y)
	var eff_dist := SHOW_DIST + clampf((alt - 24.0) / 140.0, 0.0, 1.0) * 780.0
	# horses live under their home island: one that travels with Wren pins it
	pinned.clear()
	for h in get_tree().get_nodes_in_group("horse"):
		if h == p.riding or h.get("aboard") != null or (Game.horse_with != "" and h.get("id") == Game.horse_with):
			pinned.append(h)
	for e in roots:
		var n = e[0]
		if not is_instance_valid(n):
			continue
		var c: Vector2 = e[1]
		var d := minf(a.distance_to(c), b.distance_to(c))
		for h in pinned:
			if n == h or n.is_ancestor_of(h):
				d = 0.0
		var lim := eff_dist * 1.45 if n.has_meta("sky_landmark") else eff_dist
		if n.has_meta("_culled"):
			if d < lim - HYST:
				n.remove_meta("_culled")
				n.visible = true
		elif n.visible and d > lim:
			n.set_meta("_culled", true)
			n.visible = false


## --perf helper: which kinds of node run _process / _physics_process.
func dump_processing() -> void:
	var proc := {}
	var phys := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var key := n.get_class()
		var sc = n.get_script()
		if sc:
			key = str(sc.resource_path).get_file() + ":" + n.get_class()
		if n.is_processing():
			proc[key] = int(proc.get(key, 0)) + 1
		if n.is_physics_processing():
			phys[key] = int(phys.get(key, 0)) + 1
	for d in [["process", proc], ["physics", phys]]:
		var arr: Array = []
		for k in d[1]:
			arr.append([d[1][k], k])
		arr.sort_custom(func(a, b): return a[0] > b[0])
		print("PROC %s: %s" % [d[0], str(arr.slice(0, 14))])


## Tests / screenshots: show everything again right now.
func show_all() -> void:
	for e in roots:
		var n = e[0]
		if is_instance_valid(n) and n.has_meta("_culled"):
			n.remove_meta("_culled")
			n.visible = true


## --perf helper: meshes per direct child of main (finds uncullable piles).
func dump_roots() -> void:
	var out: Array = []
	for ch in main.get_children():
		var n := 0
		var stack: Array = [ch]
		while not stack.is_empty():
			var x: Node = stack.pop_back()
			stack.append_array(x.get_children())
			if x is GeometryInstance3D:
				n += 1
		if n > 20:
			out.append([n, str(ch.name)])
	out.sort_custom(func(a, b): return a[0] > b[0])
	print("PROC meshes per main child: ", out.slice(0, 12))
