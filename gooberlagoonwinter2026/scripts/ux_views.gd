extends RefCounted
## --only=UX : arrival views (UX agent). Old Rudder parked off each custom
## island's landing side, camera behind him looking in: is the dock / beach
## and its welcome sign clear from the water?

static func debug_views(main: Node3D) -> Array:
	var out: Array = []
	var w = main.world
	if w == null:
		return out
	var list: Array = [["windmere", w.windmere], ["gullhaven", main.home], ["monkey", w.monkey_isle], ["spike", w.volley],
		["hoofbeat", w.hoofbeat], ["veggie", w.veggie_isle], ["disco", w.beegee_isle], ["zoo", w.zoo_isle],
		["lullaby", w.lullaby_isle], ["fort", w.battle_isle]]
	var k := 0
	for e in list:
		var n = e[1]
		if n == null or not (n is Node3D):
			continue
		var c: Vector3 = (n as Node3D).global_position
		var r: float = float(n.get("R")) if n.get("R") != null else 70.0
		var dir := Vector3(0, 0, 1)   # most docks face south (+Z)
		var bp := c + dir * (r + 26.0)
		bp.y = 0.0
		out.append({"name": "UX%02d_%s" % [k, e[0]], "boat": true, "pos": bp, "yaw": atan2(dir.x, dir.z), "pitch": -0.1, "heading": atan2(-dir.x, -dir.z)})
		k += 1
	# activity hosts from ~9 m: is the ★ marker clear but not shouty?
	var want := ["Coach Honk", "Glitter Gus", "Keeper Marnie"]
	var found := {}
	_find_npcs(w, want, found)
	for nm in want:
		if not found.has(nm):
			continue
		var t: Vector3 = (found[nm] as Node3D).global_position
		var c2: Vector3 = Game.cell_center(Game.cell_of(t).x, Game.cell_of(t).y)
		var d := Vector3(c2.x - t.x, 0, c2.z - t.z).normalized()
		var pos := t + d * 9.0
		pos.y = t.y + 0.3
		var look := t - pos
		out.append({"name": "UXM_" + str(nm).replace(" ", "_"), "pos": pos, "yaw": atan2(-look.x, -look.z), "pitch": -0.12, "face": atan2(look.x, look.z)})
	return out


static func _find_npcs(n: Node, want: Array, found: Dictionary) -> void:
	for c in n.get_children():
		if "npc_name" in c and want.has(str(c.get("npc_name"))) and not found.has(str(c.get("npc_name"))):
			found[str(c.get("npc_name"))] = c
		_find_npcs(c, want, found)
