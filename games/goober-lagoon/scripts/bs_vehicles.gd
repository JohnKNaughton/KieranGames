extends RefCounted
## BIOSLOP ride catalog + spawn (RIDES agent).
##   var Vehicles = load("res://scripts/bs_vehicles.gd")
##   Vehicles.spawn(kind, at, parent = null) -> Node3D   (parent defaults to
##       bs_main.mission, else bs_main, else the current scene)
##   Vehicles.KINDS[kind] = {name, biome, seats, blurb, controls}
##   Vehicles.nearest_boardable(p, reach = 2.8) -> Node3D or null: the ride
##       a player standing at p's position can hop into with △ (CORE calls this
##       from bs_player when act_p is pressed and in_vehicle is null).
##   Vehicles.all() -> Array of live rides

const KINDS := {
	"slop_tank": {"name": "Slop Tank", "biome": "beach", "seats": 2,
		"blurb": "A squat little tank with a big opinion.",
		"controls": "stick: drive + aim turret 360 | X: tank hop | SQUARE: machine gun | CIRCLE: cannon shell | seat 2: top gunner (stick aims, SQUARE fires)"},
	"bubble_sub": {"name": "Bubble Sub", "biome": "trench", "seats": 2,
		"blurb": "Brass, bubbles and portholes. Flops on land.",
		"controls": "stick: swim 8-way | X: bubble dash | SQUARE: twin nose guns | CIRCLE: torpedo | seat 2: dome gunner (stick aims, SQUARE fires)"},
	"hop_mech": {"name": "Hop Mech", "biome": "launch", "seats": 1,
		"blurb": "Two big legs. Mostly knees.",
		"controls": "stick: walk + aim arm cannon | X: huge jump (hold for higher) | SQUARE: arm cannon | CIRCLE: in the air = STOMP, on the ground = cannon shell"},
	"jet_pod": {"name": "Jet Pod", "biome": "station", "seats": 1,
		"blurb": "A flying gumdrop with twin blasters.",
		"controls": "stick: fly 8-way | X: boost roll (brief dodge) | SQUARE: twin blasters | CIRCLE: homing missiles"},
	"moon_buggy": {"name": "Moon Buggy", "biome": "moon", "seats": 3,
		"blurb": "Six bouncy wheels and a roll bar.",
		"controls": "stick: drive | X: big floaty jump | SQUARE: forward gun | CIRCLE: up-cannon flak | seats 2-3: stand in the back, stick aims, SQUARE fires your own gun"},
	"mega_mech": {"name": "Mega Mech", "biome": "core", "seats": 4,
		"blurb": "Four friends, one enormous robot.",
		"controls": "stick: stomp along | X: jump | SQUARE: chest cannon | CIRCLE: missile volley | seats 2-4: shoulder/back turrets (stick aims, SQUARE fires)"},
	"slop_camel": {"name": "Slop Camel", "biome": "any", "seats": 1,
		"blurb": "A robot camel. Two humps, one seat, zero manners.",
		"controls": "stick: sprint | X: jump, X again in the air: flap double-jump | SQUARE: your own gun (aim with stick) | CIRCLE: peck dash"},
	"old_mouthy": {"name": "Old Mouthy", "biome": "desert", "seats": 4,
		"blurb": "A sandworm the size of a bus. Mostly mouth. Very friendly.",
		"controls": "stick: slither | X: lunge hop | CIRCLE: CHOMP | hold DOWN: burrow (can't be hurt), let go: SURPRISE CHOMP | everyone: SQUARE fires your own gun (seats 2-4 aim with the stick)"},
	"flapcopter": {"name": "Flapcopter", "biome": "desert", "seats": 2,
		"blurb": "A dragonfly you sit in. Flaps a lot, complains never.",
		"controls": "stick: fly 8-way (glides down when you let go) | X: FLAP | SQUARE: nose gun | CIRCLE: goo bomb | seat 2: tail gunner (stick aims, SQUARE fires)"},
}

const ORDER := ["slop_tank", "bubble_sub", "hop_mech", "jet_pod", "moon_buggy", "mega_mech", "slop_camel", "old_mouthy", "flapcopter"]

## Every ride: hold CIRCLE + X together = eject and send the empty ride ramming
## forward to explode (kamikaze).


static func spawn(kind: String, at: Vector3, parent: Node = null) -> Node3D:
	var path := "res://scripts/bs_veh_%s.gd" % kind
	if not KINDS.has(kind) or not ResourceLoader.exists(path):
		push_warning("bs_vehicles: unknown ride '%s'" % kind)
		return null
	var scr = load(path)
	if scr == null:
		return null
	var v: Node3D = scr.new()
	v.set("kind", kind)
	v.set("display_name", String(KINDS[kind]["name"]))
	v.name = "Ride_" + kind
	var par := parent
	if par == null:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			var m := tree.get_first_node_in_group("bs_main")
			if m != null:
				var ms = m.get("mission")
				par = ms if ms != null and is_instance_valid(ms) else m
			if par == null:
				par = tree.current_scene
	if par == null:
		return v
	v.position = Vector3(at.x, at.y, 0.0)
	par.add_child(v)
	v.global_position = Vector3(at.x, at.y, 0.0)
	return v


static func all() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return []
	return tree.get_nodes_in_group("bs_vehicle")


static func nearest_boardable(p: Node3D, reach: float = 2.8) -> Node3D:
	if p == null:
		return null
	var best: Node3D = null
	var bd := INF
	for v in all():
		if not is_instance_valid(v) or not v.has_method("can_board") or not v.can_board(p):
			continue
		var bx: Vector2 = v.get("box_size")
		var c: Vector3 = v.global_position + Vector3(0, bx.y * 0.5, 0)
		var dx := absf(p.global_position.x - c.x) - bx.x * 0.5
		var dy := absf(p.global_position.y + 0.8 - c.y) - bx.y * 0.5
		var d := maxf(dx, 0.0) + maxf(dy, 0.0)
		if d <= reach and d < bd:
			bd = d
			best = v
	return best
