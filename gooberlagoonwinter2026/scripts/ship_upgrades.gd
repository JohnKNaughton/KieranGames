extends Node3D
## Old Rudder's ship upgrades, bought at the Naval Yard in Windmere (naval_yard.gd).
## Each upgrade is a save flag "ship_<id>" (flags persist in the save), shows a
## part on the boat model, and appears in the pause menu's Items tab under SHIP
## (names / descriptions live in Game.ITEMS as "ship_<id>").
##
## This node is attached to the boat (boat.gd _attach_ship_upgrades()) and
## runs the gadgets while Wren sails:
##   Bow Cannon  - {attack}/{fire} while sailing (not aiming): a cartoon
##                 cannonball. Its little blast counts as a "bomb" hit, so it
##                 breaks cracked rocks, crates, barrels, mines and hits enemies.
##   Harpoon     - {roll} while sailing: hooks the nearest loot ahead (floating
##                 barrels, dropped rubies) and reels it in.
##   Broadside   - {sprint} while sailing: three cannonballs out of each side.
##   Swift Canvas  speed x1.25 (boat.gd reads upgrade_speed_mult()).
##   Ironbound Hull  less damage while aboard (Game.damage -> hull_reduce()).
##   Lighthouse Lantern  brighter, longer-reaching stern lantern.
##   Crow's Nest  unopened chests show on the Sea Chart (draw_chart()).
##   Foghorn Figurehead  honks automatically at sea enemies that get close, and
##                 they scatter.
##   Sail colours  cosmetic; the rook emblem stays on every colour.

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const BombScript = preload("res://scripts/bomb.gd")
const Model = preload("res://scripts/boat_model.gd")

## [id, price, requires ("" = none)]. Names/descriptions: Game.ITEMS["ship_" + id].
const UPGRADES := [
	["lantern", 30, ""],
	["cannon", 40, ""],
	["sails", 50, ""],
	["hull", 60, ""],
	["nest", 70, ""],
	["harpoon", 80, ""],
	["horn", 90, ""],
	["broadside", 150, "cannon"],
]
## Sail colours: id -> [name, price, canvas, trim]. "classic" is the default.
const SAILS := {
	"classic": ["Classic Cream", 0, Color(0.965, 0.93, 0.84), Color(0.77, 0.27, 0.23)],
	"sunset": ["Sunset Stripe", 30, Color(1.0, 0.78, 0.55), Color(0.85, 0.3, 0.45)],
	"lagoon": ["Lagoon Teal", 30, Color(0.62, 0.9, 0.86), Color(0.17, 0.42, 0.62)],
	"plum": ["Midnight Plum", 40, Color(0.55, 0.42, 0.68), Color(0.95, 0.78, 0.3)],
}

var boat: Node3D
var parts := {}           # id -> Node3D on the boat
var cannon_cd := 0.0
var broad_cd := 0.0
var harpoon_cd := 0.0
var horn_cd := 0.0
var t := 0.0


# ------------------------------------------------------------------ data helpers

static func owned(id: String) -> bool:
	return Game.flag("ship_" + id)


static func price(id: String) -> int:
	for u in UPGRADES:
		if u[0] == id:
			return int(u[1])
	if SAILS.has(id):
		return int(SAILS[id][1])
	return 0


static func requires(id: String) -> String:
	for u in UPGRADES:
		if u[0] == id:
			return str(u[2])
	return ""


static func title(id: String) -> String:
	var k := "ship_" + id
	if Game.ITEMS.has(k):
		return str(Game.ITEMS[k][0])
	if SAILS.has(id):
		return str(SAILS[id][0]) + " Sail"
	return id


static func sail_owned(id: String) -> bool:
	return id == "classic" or Game.flag("ship_sail_" + id)


static func sail_worn() -> String:
	var s := str(Game.flags.get("ship_sail_worn", "classic"))
	return s if SAILS.has(s) else "classic"


## Buy an upgrade (no checks on rubies beyond enough-to-pay). Returns true if bought.
static func buy(id: String) -> bool:
	var cost := price(id)
	if owned(id) or Game.glass < cost:
		return false
	Game.add_glass(-cost)
	Game.set_flag("ship_" + id)
	refresh()
	return true


static func buy_sail(id: String) -> bool:
	if not SAILS.has(id):
		return false
	if not sail_owned(id):
		var cost := price(id)
		if Game.glass < cost:
			return false
		Game.add_glass(-cost)
		Game.set_flag("ship_sail_" + id)
	Game.flags["ship_sail_worn"] = id
	Game.request_save()
	refresh()
	return true


## Pause menu: "ship" header + one entry per owned upgrade (Game.ITEMS ids).
static func menu_entries() -> Array:
	var out: Array = []
	for u in UPGRADES:
		if owned(str(u[0])):
			out.append("ship_" + str(u[0]))
	if not out.is_empty() or sail_worn() != "classic":
		out.push_front("ship")
	return out


## Speed multiplier read by boat.gd.
static func speed_mult() -> float:
	return 1.25 if owned("sails") else 1.0   # the only boat-speed upgrade (Kettle's Swift Sail retired)


## Ironbound Hull: damage taken aboard Old Rudder is softened.
static func hull_reduce(halves: int) -> int:
	if not owned("hull") or Game.player == null or not Game.player.in_boat:
		return halves
	if halves >= 2:
		return halves - 1
	return 0 if randf() < 0.5 else halves


## Attach (once) and refresh the parts on the boat.
static func ensure(b: Node3D) -> Node3D:
	if b == null or not is_instance_valid(b):
		return null
	var n := b.get_node_or_null("ShipUpgrades")
	if n == null:
		n = load("res://scripts/ship_upgrades.gd").new()
		n.name = "ShipUpgrades"
		n.boat = b
		b.add_child(n)
	n.call("rebuild")
	return n


static func refresh() -> void:
	if Game.boat and is_instance_valid(Game.boat):
		ensure(Game.boat)


## Sea Chart hook (ui_widgets MapView): Crow's Nest marks unopened chests.
static func draw_chart(ci: CanvasItem, o: Vector2, cell: float) -> void:
	load("res://scripts/sea_giants.gd").draw_chart(ci, o, cell)   # sea creature agent: the friendly giants (always shown)
	if not owned("nest") or Game.main == null:
		return
	load("res://scripts/naval_encounters.gd").draw_chart(ci, o, cell)   # naval agent: prowling sea foes
	for n in Game.main.get_tree().get_nodes_in_group("interactable"):
		if not (n is Node3D) or n.get("reward") == null or n.get("lid") == null or bool(n.get("opened")):
			continue
		var w: Vector3 = (n as Node3D).global_position
		if ci.has_method("on_sheet") and not ci.call("on_sheet", w):
			continue   # the other sheet of the chart (MapView)
		if w.y > 60.0:
			continue   # chests inside Keep interiors (built high above the sea)
		var mp := o + Vector2((w.x + Game.CELL * 2.5) / Game.CELL, (w.z + Game.CELL * 2.5) / Game.CELL) * cell
		ci.draw_rect(Rect2(mp - Vector2(6, 5), Vector2(12, 10)), Color("1d2540"))
		ci.draw_rect(Rect2(mp - Vector2(4.5, 3.5), Vector2(9, 7)), Color("e8b44a"))
		ci.draw_line(mp - Vector2(4.5, 0), mp + Vector2(4.5, 0), Color("7a4a24"), 1.5)


# ------------------------------------------------------------------ the model parts

func rebuild() -> void:
	if boat == null:
		boat = get_parent()
	for id in parts.keys():
		if is_instance_valid(parts[id]):
			(parts[id] as Node).get_parent().remove_child(parts[id])
			parts[id].queue_free()
	parts.clear()
	for u in UPGRADES:
		var id := str(u[0])
		if owned(id):
			var p := Node3D.new()
			p.name = "Ship_" + id
			boat.add_child(p)
			parts[id] = p
			call("_part_" + id, p)
	_apply_sail()


func _apply_sail() -> void:
	var m = boat.get("sail_mat")
	if m is ShaderMaterial:
		var s: Array = SAILS[sail_worn()]
		(m as ShaderMaterial).set_shader_parameter("canvas", s[2])
		(m as ShaderMaterial).set_shader_parameter("trim", s[3])


const IRON := Color("4a4f5e")
const BRASS := Color("e0b04a")
const WOOD := Color("7a4a24")


func _part_cannon(p: Node3D) -> void:
	# a stubby brass bow chaser on a little red carriage, just aft of the figurehead
	p.position = Vector3(0, 1.32, 3.55)
	Toon.box(p, Vector3(0.62, 0.22, 0.7), Color("b2372f"), Vector3(0, -0.08, 0))
	for s in [-1.0, 1.0]:
		Toon.cyl(p, 0.13, 0.13, 0.07, WOOD, Vector3(0.34 * s, -0.12, 0.18), Vector3(0, 0, 90), true, 10)
	Toon.cyl(p, 0.14, 0.19, 0.95, BRASS, Vector3(0, 0.14, 0.25), Vector3(90, 0, 0), true, 12)
	Toon.cyl(p, 0.17, 0.17, 0.1, BRASS.darkened(0.2), Vector3(0, 0.14, 0.72), Vector3(90, 0, 0), true, 12)
	Toon.ball(p, 0.17, BRASS, Vector3(0, 0.14, -0.22))
	var muzzle := Toon.cyl(p, 0.09, 0.09, 0.02, Color("1a1420"), Vector3(0, 0.14, 0.78), Vector3(90, 0, 0), false, 10)
	muzzle.name = "Muzzle"


func _part_nest(p: Node3D) -> void:
	# a barrel-shaped lookout just above the yard, with a tiny rook flag
	p.position = Vector3(0, 6.05, Model.MAST_Z)
	Toon.cyl(p, 0.5, 0.42, 0.42, Color("b5793e"), Vector3(0, 0.0, 0), Vector3.ZERO, true, 14)
	Toon.cyl(p, 0.53, 0.53, 0.06, IRON, Vector3(0, 0.18, 0), Vector3.ZERO, false, 14)
	Toon.cyl(p, 0.45, 0.45, 0.06, IRON, Vector3(0, -0.17, 0), Vector3.ZERO, false, 14)
	Toon.box(p, Vector3(0.03, 0.3, 0.03), WOOD, Vector3(0.38, 0.35, 0))
	Toon.box(p, Vector3(0.02, 0.14, 0.22), Color("1d1a26"), Vector3(0.38, 0.42, -0.12), Vector3.ZERO, false)


func _part_hull(p: Node3D) -> void:
	# iron bands with brass rivets along both sides
	for s in [-1.0, 1.0]:
		for i in 7:
			var u := 0.12 + i * 0.12
			var a: Vector3 = Model.hull_pt(u, 0.6, s)
			var b: Vector3 = Model.hull_pt(u + 0.06, 0.6, s)
			var mid := (a + b) * 0.5 + Vector3(0.04 * s, 0, 0)
			var yaw := rad_to_deg(atan2(b.x - a.x, b.z - a.z))
			Toon.box(p, Vector3(0.05, 0.2, a.distance_to(b) + 0.08), IRON, mid, Vector3(0, yaw, 0), false)
			Toon.ball(p, 0.045, BRASS, mid + Vector3(0.03 * s, 0, 0), Vector3.ONE, false)
	# an iron cap on the stem
	Toon.box(p, Vector3(0.14, 0.9, 0.12), IRON, Vector3(0, 1.0, Model.ZB - 0.15), Vector3(-14, 0, 0), false)


func _part_lantern(p: Node3D) -> void:
	# a polished brass reflector behind the stern lantern
	var g := boat.get_node_or_null("LanternGlass") as Node3D
	if g:
		p.position = g.position
		g.scale = Vector3(1.35, 1.25, 1.35)
	Toon.cyl(p, 0.24, 0.24, 0.04, BRASS, Vector3(0, 0.0, 0.2), Vector3(90, 0, 0), true, 14)
	Toon.cyl(p, 0.06, 0.2, 0.12, BRASS, Vector3(0, 0.3, 0), Vector3.ZERO, true, 10)


func _part_horn(p: Node3D) -> void:
	# a curly brass horn tucked under Old Rudder's chin
	p.position = Model.FACE_POS + Vector3(0, -0.55, -0.25)
	Toon.cyl(p, 0.05, 0.07, 0.4, BRASS, Vector3(0.18, 0, 0), Vector3(0, 0, 90), true, 8)
	Toon.cyl(p, 0.24, 0.06, 0.38, BRASS, Vector3(0.05, 0.1, 0.25), Vector3(70, 0, 0), true, 14)
	Toon.cyl(p, 0.19, 0.19, 0.02, Color("6a4a20"), Vector3(0.05, 0.16, 0.43), Vector3(70, 0, 0), false, 14)


func _part_harpoon(p: Node3D) -> void:
	# a rope reel and a little launcher on the port rail
	p.position = Vector3(1.05, 1.2, 2.3)
	Toon.box(p, Vector3(0.3, 0.2, 0.4), WOOD, Vector3.ZERO)
	Toon.cyl(p, 0.2, 0.2, 0.22, Color("e2cf9c"), Vector3(0, 0.22, -0.05), Vector3(0, 0, 90), true, 12)
	Toon.cyl(p, 0.05, 0.05, 0.8, IRON, Vector3(0.05, 0.22, 0.4), Vector3(90, 0, 0), true, 8)
	Toon.cyl(p, 0.0, 0.1, 0.18, Color("c8ccd8"), Vector3(0.05, 0.22, 0.86), Vector3(90, 0, 0), true, 8)


func _part_broadside(p: Node3D) -> void:
	# a stubby cannon poking out of each side, amidships
	for s in [-1.0, 1.0]:
		var a: Vector3 = Model.hull_pt(0.45, 0.85, s)
		Toon.cyl(p, 0.11, 0.14, 0.6, Color("2b2f45"), a + Vector3(0.15 * s, 0.05, 0), Vector3(0, 0, 90), true, 10)
		Toon.cyl(p, 0.13, 0.13, 0.06, BRASS, a + Vector3(0.43 * s, 0.05, 0), Vector3(0, 0, 90), false, 10)


func _part_sails(p: Node3D) -> void:
	# Swift Canvas: a little jib triangle forward of the mast (visible tell)
	p.position = Vector3(0, 0, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, Model.MAST_TOP - 0.4, Model.MAST_Z + 0.15)
	var tack := Vector3(0, 1.75, Model.ZB - 0.7)
	var clew := Vector3(0, 1.9, Model.MAST_Z + 0.6)
	for v in [top, tack, clew, top, clew, tack]:
		st.set_normal(Vector3.RIGHT)
		st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := Toon.mat(Color("f4efe2"), false)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	p.add_child(mi)


# ------------------------------------------------------------------ gadgets

func _process(delta: float) -> void:
	t += delta
	if boat == null or not is_instance_valid(boat):
		return
	cannon_cd -= delta
	broad_cd -= delta
	harpoon_cd -= delta
	horn_cd -= delta
	if owned("lantern"):
		var l = boat.get("lantern_light")
		var lm = boat.get("lantern_mat")
		if l is OmniLight3D and lm is StandardMaterial3D:
			var nk: float = (lm as StandardMaterial3D).emission_energy_multiplier / 3.5
			(l as OmniLight3D).omni_range = 17.0
			(l as OmniLight3D).light_energy = 2.4 * nk * 1.9 * (0.92 + 0.08 * sin(t * 11.0))
	var p = Game.player
	if p == null or not is_instance_valid(p) or not p.in_boat or not bool(boat.get("occupied")):
		return
	if owned("horn") and horn_cd <= 0.0:
		_horn_check()
	if not Game.can_act() or p.telescope or Game.hud == null or Game.hud.dialog_active:
		return
	if owned("cannon") and not p.aiming and cannon_cd <= 0.0 and (Game.pressed("attack") or Game.pressed("fire")):
		fire_cannon()
	if owned("broadside") and broad_cd <= 0.0 and Game.pressed("sprint"):
		fire_broadside()
	# boat jump agent: ○ / roll now raises & lowers the sail, so the harpoon moved to D-pad down (nozzle)
	if owned("harpoon") and harpoon_cd <= 0.0 and Input.is_action_just_pressed("nozzle"):
		fire_harpoon()


func _fwd() -> Vector3:
	return Vector3(sin(boat.rotation.y), 0, cos(boat.rotation.y))


## Nearest thing worth shooting within a cone ahead (aim assist), or INF.
func _assist(from: Vector3, dir: Vector3, cone_deg: float, reach: float) -> Vector3:
	var best := Vector3.INF
	var bd := reach
	var cands: Array = get_tree().get_nodes_in_group("enemy")
	for n in get_tree().get_nodes_in_group("ship_target"):
		cands.append(n)
	for n in cands:
		if not (n is Node3D) or not is_instance_valid(n):
			continue
		var to: Vector3 = (n as Node3D).global_position - from
		var flat := Vector3(to.x, 0, to.z)
		var d := flat.length()
		if d < 2.0 or d > bd:
			continue
		if rad_to_deg(flat.normalized().angle_to(dir)) > cone_deg:
			continue
		bd = d
		best = (n as Node3D).global_position
	return best


func fire_cannon() -> void:
	cannon_cd = 0.9
	var c := parts.get("cannon") as Node3D
	var from: Vector3 = c.to_global(Vector3(0, 0.14, 0.85)) if c else boat.global_position + Vector3(0, 1.5, 4.5)
	var dir := _fwd()
	var tgt := _assist(from, dir, 22.0, 60.0)
	var v := dir * 44.0 + Vector3(0, 4.0, 0)
	if tgt != Vector3.INF:
		var to := tgt - from
		var flat := Vector3(to.x, 0, to.z)
		var tt := flat.length() / 44.0
		v = flat.normalized() * 44.0 + Vector3(0, (to.y + 0.5 * 14.0 * tt * tt) / maxf(tt, 0.05), 0)
	v += dir * maxf(0.0, float(boat.get("speed")))
	_spawn_ball(from, v)
	Fx.dust(from, 4, Color("e8e2d0"), 0.5)
	if Sfx.has_method("has_sound") and Sfx.has_sound("cannon_boom"):
		Sfx.play("cannon_boom", 0.08, -3.0)
	else:
		Sfx.play("bomb_throw", 0.1, 2.0)
		Sfx.play("explosion", 0.1, -16.0)
	Game.rumble(0.3, 0.4, 0.15)
	if c:
		var tw := c.create_tween()
		c.position.z = 3.35
		tw.tween_property(c, "position:z", 3.55, 0.25)


func fire_broadside() -> void:
	broad_cd = 3.0
	var right := _fwd().cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		for k in 3:
			var off := _fwd() * (float(k) - 1.0) * 1.1
			var from: Vector3 = boat.global_position + Vector3(0, 1.1, 0) + off - right * s * 1.9
			_spawn_ball(from, -right * s * 34.0 + Vector3(0, 5.0, 0) + _fwd() * float(boat.get("speed")))
	if Sfx.has_method("has_sound") and Sfx.has_sound("broadside"):
		Sfx.play("broadside", 0.06, -2.0)
	else:
		Sfx.play("explosion", 0.1, -10.0)
	Game.rumble(0.5, 0.6, 0.3)
	if Game.rig and Game.rig.has_method("shake"):
		Game.rig.shake(0.25)


func _spawn_ball(from: Vector3, v: Vector3) -> void:
	var b := Cannonball.new()
	b.vel = v
	Game.main.add_child(b)
	b.global_position = from


func fire_harpoon() -> void:
	harpoon_cd = 1.2
	var from: Vector3 = boat.global_position + Vector3(0, 1.4, 0) + _fwd() * 2.3
	var best: Node3D = null
	var bd := 48.0
	for n in Game.main.get_tree().get_nodes_in_group("ship_loot") + _barrels():
		if not (n is Node3D) or not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		var to: Vector3 = (n as Node3D).global_position - from
		var flat := Vector3(to.x, 0, to.z)
		if flat.length() > bd or rad_to_deg(flat.normalized().angle_to(_fwd())) > 40.0:
			continue
		bd = flat.length()
		best = n
	var hook := Harpoon.new()
	hook.target = best
	hook.boat = boat
	hook.dir = _fwd()
	Game.main.add_child(hook)
	hook.global_position = from
	Sfx.play("harpoon_whizz" if Sfx.has_method("has_sound") and Sfx.has_sound("harpoon_whizz") else "bomb_throw", 0.1, -2.0)


func _barrels() -> Array:
	var out: Array = []
	# floating barrels (main.gd) and sea-borne pickups carry the "sea_barrel" meta
	for n in Game.main.get_children():
		if n is Node3D and n.has_meta("sea_barrel"):
			out.append(n)
	return out


func _horn_check() -> void:
	var bp: Vector3 = boat.global_position
	var scared := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var d := (e as Node3D).global_position.distance_to(bp)
		if d > 16.0:
			continue
		scared += 1
	if scared == 0:
		return
	horn_cd = 9.0
	honk()


## The Foghorn Figurehead: BWAAAMP. Sea enemies nearby scatter.
func honk() -> void:
	var bp: Vector3 = boat.global_position
	if Sfx.has_method("has_sound") and Sfx.has_sound("foghorn"):
		Sfx.play("foghorn", 0.04, -3.0)
	else:
		Sfx.play("thunder", 0.05, -14.0)
		Sfx.play("sail", 0.05, 4.0)
	if Game.hud:
		Game.hud.toast(["Old Rudder: BWAAAAMP! ...Excuse me.", "Old Rudder: HOOOONK! Off my sea, you pests!", "Old Rudder: BWOOOP! That's my scary voice."].pick_random(), 2.0)
	var h := parts.get("horn") as Node3D
	if h:
		Fx.dust(h.global_position + _fwd() * 0.6, 5, Color("fff7e0"), 0.6)
	load("res://scripts/naval_encounters.gd").scare_all(bp, 30.0)   # naval agent: rafts, mines, squid, galleon back off
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var n := e as Node3D
		if n.global_position.distance_to(bp) > 26.0:
			continue
		if "state" in n and "t" in n and str(n.get("state")) in ["circle", "dive", "climb"]:
			n.set("state", "climb")
			n.set("t", -2.5)    # flaps away for a few seconds
			if "life" in n and randf() < 0.5:
				n.set("life", 3.5)   # ...and half of them don't come back
		elif n is CharacterBody3D:
			var away := n.global_position - bp
			away.y = 0
			n.velocity = away.normalized() * 10.0 + Vector3(0, 5, 0)


# ------------------------------------------------------------------ projectiles

## A round, cheerful cannonball. Bursts on whatever it hits (a small "bomb"
## blast), or plops into the sea with a splash.
class Cannonball extends Node3D:
	var vel := Vector3.ZERO
	var life := 2.6
	var done := false

	func _ready() -> void:
		Toon.ball(self, 0.26, Color("2b2f45"), Vector3.ZERO)
		Toon.ball(self, 0.08, Color.WHITE, Vector3(-0.1, 0.12, 0.12), Vector3.ONE, false)

	func _physics_process(delta: float) -> void:
		if done:
			return
		life -= delta
		vel.y -= 14.0 * delta
		var np := global_position + vel * delta
		var q := PhysicsRayQueryParameters3D.create(global_position, np, 1 | 4 | 8 | 16)
		q.collide_with_areas = true
		var ex: Array = []
		if Game.player:
			ex.append(Game.player.get_rid())
		q.exclude = ex
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var solid: bool = hit and hit.collider != null and (not (hit.collider is Area3D) or hit.collider.has_method("on_hit"))
		if solid and not (Game.boat and hit.collider is Node and (Game.boat as Node).is_ancestor_of(hit.collider)):
			_burst(hit.position)
			return
		if np.y < Game.WATER_Y:
			Fx.splash(Vector3(np.x, Game.WATER_Y, np.z))
			Sfx.play("splash", 0.1, -4.0)
			BombScript.blast(Vector3(np.x, Game.WATER_Y + 0.3, np.z), 1.8, 2, false)
			queue_free()
			done = true
			return
		global_position = np
		rotation.x += delta * 6.0
		if life <= 0.0:
			_burst(global_position)

	func _burst(p: Vector3) -> void:
		done = true
		BombScript.blast(p, 2.6, 3, false)
		queue_free()


## The harpoon: flies to its target (or straight ahead), then reels the loot
## back alongside the boat, where it gets collected.
class Harpoon extends Node3D:
	var target: Node3D
	var boat: Node3D
	var dir := Vector3.FORWARD
	var phase := "out"
	var t := 0.0
	var rope: MeshInstance3D
	var head: Node3D

	func _ready() -> void:
		top_level = true
		head = Node3D.new()
		add_child(head)
		Toon.cyl(head, 0.0, 0.12, 0.3, Color("c8ccd8"), Vector3(0, 0, 0.15), Vector3(90, 0, 0), true, 8)
		rope = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.03
		cm.bottom_radius = 0.03
		cm.height = 1.0
		cm.radial_segments = 4
		rope.mesh = cm
		rope.material_override = Toon.flat(Color("e2cf9c"))
		rope.top_level = true
		add_child(rope)

	func _anchor() -> Vector3:
		if boat and is_instance_valid(boat):
			return boat.global_position + Vector3(0, 1.4, 0) + Vector3(sin(boat.rotation.y), 0, cos(boat.rotation.y)) * 2.3
		return global_position

	func _process(delta: float) -> void:
		t += delta
		var a := _anchor()
		match phase:
			"out":
				var goal: Vector3 = target.global_position + Vector3(0, 0.4, 0) if target and is_instance_valid(target) else a + dir * 30.0
				global_position = global_position.move_toward(goal, 55.0 * delta)
				if global_position.distance_to(goal) < 0.4 or t > 1.2:
					phase = "reel"
					if target and is_instance_valid(target):
						Sfx.play("hit", 0.05, -2.0)
					Sfx.play("reel_click", 0.05, 0.0)
			"reel":
				global_position = global_position.move_toward(a, 30.0 * delta)
				if target and is_instance_valid(target):
					target.global_position = Vector3(global_position.x, target.global_position.y, global_position.z)
				if global_position.distance_to(a) < 1.6:
					if target and is_instance_valid(target) and target.has_method("on_hit") and target.has_meta("sea_barrel"):
						target.on_hit(1, a, "harpoon")
					queue_free()
					return
		if t > 4.0:
			queue_free()
			return
		var mid := (a + global_position) * 0.5
		var len := maxf(0.05, a.distance_to(global_position))
		rope.global_position = mid
		var up := (global_position - a).normalized()
		if up.length() > 0.01:
			var x := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
			rope.global_basis = Basis(x, up * len, x.cross(up).normalized())
		var lk := global_position - a
		if lk.length() > 0.1:
			head.global_basis = Basis.looking_at(-lk.normalized() if phase == "reel" else lk.normalized(), Vector3.UP)
