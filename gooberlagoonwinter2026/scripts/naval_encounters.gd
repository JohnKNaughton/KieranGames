extends Node3D
## Naval encounters: cute-goofy Gloam boats and sea critters that patrol a few
## stretches of open sea between the islands, so Old Rudder's upgrades
## (ship_upgrades.gd) have something to do. Built by main.gd as
## "NavalEncounters" (meta "cull_root": perf_cull hides each zone root on its
## own, since this node is wider than MAX_SPREAD).
##
##   Bloblet Raft    two Gloam blobs on a log raft. Circles the boat and lobs
##                   purple bombs (a red ring on the water shows where).
##                   HP 6: 3 arrows, 1 thrown bomb, 1 cannonball, 2 rams.
##   Puffmine        a sleepy spiky mine that drifts. Sail close and it wakes
##                   up, blinks red and beeps, then goes off. Any hit pops it
##                   from a distance; ramming it at speed boops it away.
##   Grabbletoot     a shy pink squid. A shadow and bubbles chase the bow, it
##                   rises in front (ram it now to bonk it!) and otherwise
##                   grabs the bow: Old Rudder crawls and gets squeezed every few
##                   seconds (it wobbles first). Hit its head: 3 arrows /
##                   1 bomb / 1 cannonball. It lets go after a while anyway.
##   The Soggy Grin  a galleon mini-boss captained by Cap'n Grumblegrin. Ports
##                   glow and smoke, red rings mark three shells per volley.
##                   HP 30: 10 arrows, 4 bombs, 5 cannonballs, 2 broadsides.
##
## Bomb-type hits (bombs, cannonballs, broadsides) count double against boats.
## Damage to Wren goes through Game.damage (Ironbound Hull softens it). The
## Foghorn scares them off (scare()); the Crow's Nest marks them on the chart.
## Sunk foes drop SeaLoot (naval_kit.gd) the harpoon reels in.

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const CM = preload("res://scripts/char_models.gd")
const CFX = preload("res://scripts/combat_fx.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Kit = preload("res://scripts/naval_kit.gd")

const GULLHAVEN := Vector2(-640, 640)
const SAFE_HOME_R := 420.0      # nothing ever patrols this close to Gullhaven
const WAKE_R := 260.0           # a zone fills when Wren comes this close
const SLEEP_R := 520.0          # ...and empties (no cooldown) when she leaves
const ACT_R := 190.0            # foes only think when Wren is this close
const RESPAWN := 210.0          # seconds after a zone is cleared
const RESPAWN_BOSS := 480.0

## Patrol zones in open sea between islands (cell corners clear of the
## side-content landmarks, the battle island's lane at (2,0) and Gullhaven).
## [centre (x, z), foes, leash radius]
const ZONES := [
	[Vector2(240, 120), ["mine", "mine", "mine", "mine"], 34.0],          # east of Windmere: a gentle first taste
	[Vector2(160, 400), ["raft", "raft"], 36.0],
	[Vector2(-80, -400), ["raft", "mine", "mine"], 32.0],
	[Vector2(480, 480), ["galleon", "mine", "mine"], 50.0],             # The Soggy Grin
	[Vector2(-480, -600), ["squid", "mine"], 34.0],
	[Vector2(480, -320), ["raft", "raft", "raft"], 40.0],
	[Vector2(-360, -120), ["squid", "raft"], 36.0],
]

const SIGHT_LINES := {
	"raft": "Old Rudder: Gloam RAFTS! Blobs! On LOGS! Watch for their bombs, Wren... red ring means MOVE.",
	"mine": "Old Rudder: Puffmines. Don't poke them. Don't sail NEAR them. Or shoot them from far away, that works too.",
	"squid": "Old Rudder: Is that a SHADOW under us? I don't like shadows. Ram it if it pops up, Wren!",
	"galleon": "Old Rudder: That's... a GALLEON. A Gloam galleon. With a FACE on the sail. I'm not jealous. I'm NOT.",
}
const RAM_LINES := [
	"Old Rudder: RAMMING SPEED! ...Ow. Worth it.",
	"Old Rudder: Take THAT! With my FACE!",
	"Old Rudder: Bonk! I'm a warship now.",
]
const SINK_LINES := [
	"Old Rudder: Glub glub, blobs! Grab the loot, Wren!",
	"Old Rudder: Ha! Sunk! Who's a little rowboat NOW?",
	"Old Rudder: Down she goes! Ooh, shinies are floating up.",
	"Old Rudder: That's what you get for floating near ME.",
]
const GRAB_LINES := [
	"Old Rudder: EW! IT'S GOT MY BOW! Shoot its big squishy head!",
	"Old Rudder: Get it OFF! It's sticky! It's SO sticky!",
]

var zones: Array = []          # {root, foes, cd, sunk, ok, checked}
var tick_t := 0.0
var force := false             # tests: spawn even before the story allows it


func _ready() -> void:
	name = "NavalEncounters"
	set_meta("cull_root", true)
	add_to_group("naval_encounters")
	for z in ZONES:
		var c: Vector2 = z[0]
		var r := Node3D.new()
		r.name = "Zone_%d_%d" % [int(c.x), int(c.y)]
		add_child(r)
		r.position = Vector3(c.x, 0, c.y)
		zones.append({"root": r, "foes": [], "cd": 0.0, "sunk": 0, "ok": true, "checked": false, "def": z})


static func find() -> Node:
	if Game.main == null:
		return null
	return Game.main.get_node_or_null("NavalEncounters")


func _allowed() -> bool:
	return force or (Game.flag("rook_taken") and not Game.flag("gloam_beaten_all_seas"))


func _process(delta: float) -> void:
	for z in zones:
		z["cd"] = float(z["cd"]) - delta
	tick_t -= delta
	if tick_t > 0.0:
		return
	tick_t = 0.5
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var pp: Vector3 = p.global_position
	for z in zones:
		var foes: Array = z["foes"]
		var alive: Array = foes.filter(func(f): return is_instance_valid(f) and not f.is_queued_for_deletion())
		if alive.size() < foes.size() and alive.is_empty() and int(z["sunk"]) > 0:
			var boss := false
			for k in z["def"][1]:
				if str(k) == "galleon":
					boss = true
			z["cd"] = RESPAWN_BOSS if boss else RESPAWN
			z["sunk"] = 0
		z["foes"] = alive
		var root: Node3D = z["root"]
		var d := Vector2(pp.x - root.position.x, pp.z - root.position.z).length()
		if alive.is_empty():
			if d < WAKE_R and float(z["cd"]) <= 0.0 and pp.y < 40.0 and _allowed() and _zone_ok(z):
				_fill(z)
		else:
			if d > SLEEP_R:
				for f in alive:
					f.queue_free()
				z["foes"] = []
				z["sunk"] = 0
			elif d < 130.0:
				for f in alive:
					_sighted(str(f.get("kind")))


func _sighted(kind: String) -> void:
	var fl := "naval_seen_" + kind
	if Game.flag(fl) or Game.player == null or not Game.player.in_boat:
		return
	if Game.hud == null or Game.hud.dialog_active:
		return
	Game.set_flag(fl)
	Game.hud.toast(SIGHT_LINES.get(kind, "Old Rudder: Trouble ahead!"), 5.5)


## Open water all round the zone: no shore flattening, no land.
func _zone_ok(z: Dictionary) -> bool:
	if bool(z["checked"]):
		return bool(z["ok"])
	if Ocean._shore_row < Ocean.SHORE_RES:
		return false   # shore map still baking: try again later
	z["checked"] = true
	var c: Vector2 = z["def"][0]
	var r: float = float(z["def"][2])
	var ok := water_ok(Vector3(c.x, 0, c.y))
	for i in 12:
		var a := i * TAU / 12.0
		if not water_ok(Vector3(c.x + cos(a) * r, 0, c.y + sin(a) * r)):
			ok = false
	if Vector2(c.x, c.y).distance_to(GULLHAVEN) < SAFE_HOME_R:
		ok = false
	z["ok"] = ok
	if not ok:
		var why := ""
		for i in 12:
			var a := i * TAU / 12.0
			var pp := Vector3(c.x + cos(a) * r, 0, c.y + sin(a) * r)
			if not water_ok(pp):
				why += " %s shore=%.2f" % [str(Vector2i(int(pp.x), int(pp.z))), Ocean.shore_at(pp.x, pp.z)]
		push_warning("naval: zone %s is not open water, skipped:%s" % [str(c), why])
	return ok


static func water_ok(p: Vector3) -> bool:
	if Ocean._shore_row >= Ocean.SHORE_RES and Ocean.shore_at(p.x, p.z) < 0.9:
		return false
	if Game.main == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80.0, p.z), Vector3(p.x, -8.0, p.z), 1)
	var w3: World3D = (Game.main as Node3D).get_world_3d()
	var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
	return not (hit and hit.position.y > -1.0)


func _fill(z: Dictionary) -> void:
	var root: Node3D = z["root"]
	var kinds: Array = z["def"][1]
	var r: float = z["def"][2]
	var i := 0
	var out: Array = []
	for k in kinds:
		var a := float(i) / float(kinds.size()) * TAU + randf() * 0.5
		var rr := r * (0.15 if str(k) == "galleon" else randf_range(0.35, 0.8))
		var f := spawn_foe(str(k), root.global_position + Vector3(cos(a) * rr, 0, sin(a) * rr), root)
		f.leash = r
		f.zone = z
		out.append(f)
		i += 1
	z["foes"] = out
	z["sunk"] = 0


## Build one foe (tests call this directly).
func spawn_foe(kind: String, pos: Vector3, parent: Node3D = null) -> Foe:
	var f: Foe
	match kind:
		"raft":
			f = Raft.new()
		"mine":
			f = Mine.new()
		"squid":
			f = Squid.new()
		_:
			f = Galleon.new()
	f.kind = kind
	f.home = Vector3(pos.x, 0, pos.z)
	f.mgr = self
	if parent == null:
		parent = self
	parent.add_child(f)
	f.global_position = Vector3(pos.x, Ocean.height_at(pos.x, pos.z), pos.z)
	return f


## Screenshot lineup (main.gd shot "N1_naval_foes"): one of each, frozen.
func shot_lineup(base: Vector3, cf: Vector3, side: Vector3) -> void:
	set_process(false)
	clear_all()
	if Game.boat:
		base = Game.boat.global_position
	var g := spawn_foe("galleon", base + cf * 46.0 - side * 14.0)
	g.yaw = atan2(side.x, side.z)
	g.set("state", "engage")
	g.call("_bar")
	var r := spawn_foe("raft", base + cf * 17.0 + side * 6.0)
	r.yaw = atan2(-side.x, -side.z)
	var m := spawn_foe("mine", base + cf * 11.0 - side * 5.0)
	m.yaw = atan2(-cf.x, -cf.z)
	var q := spawn_foe("squid", base + cf * 25.0 - side * 1.0)
	q.call("_submerge", false)
	q.set("state", "rise")
	q.float_y = 0.0
	q.yaw = atan2(-cf.x, -cf.z)
	for f in [g, r, m, q]:
		f.frozen = true


func on_foe_sunk(f: Foe) -> void:
	var z = f.zone
	if z is Dictionary:
		z["sunk"] = int(z["sunk"]) + 1


func clear_all() -> void:
	for z in zones:
		for f in z["foes"]:
			if is_instance_valid(f):
				f.queue_free()
		z["foes"] = []
		z["sunk"] = 0
	for f in get_tree().get_nodes_in_group("naval_foe"):
		f.queue_free()


## Foghorn (ship_upgrades.gd honk()): everything nearby backs off.
static func scare_all(from: Vector3, r: float) -> void:
	if Game.main == null:
		return
	for f in Game.main.get_tree().get_nodes_in_group("naval_foe"):
		if is_instance_valid(f) and (f as Node3D).global_position.distance_to(from) < r:
			f.scare(from)


## Crow's Nest (ship_upgrades.gd draw_chart): red markers for prowling foes.
static func draw_chart(ci: CanvasItem, o: Vector2, cell: float) -> void:
	if Game.main == null:
		return
	for f in Game.main.get_tree().get_nodes_in_group("naval_foe"):
		if not is_instance_valid(f) or bool(f.get("sinking")):
			continue
		var w: Vector3 = (f as Node3D).global_position
		if ci.has_method("on_sheet") and not ci.call("on_sheet", w):
			continue   # the other sheet of the chart (MapView)
		var mp := o + Vector2((w.x + Game.CELL * 2.5) / Game.CELL, (w.z + Game.CELL * 2.5) / Game.CELL) * cell
		var big := str(f.get("kind")) == "galleon"
		var rr := 7.0 if big else 4.5
		ci.draw_circle(mp, rr + 1.5, Color("1d2540"))
		ci.draw_circle(mp, rr, Color("e0453a") if str(f.get("kind")) != "mine" else Color("8a5cc0"))
		ci.draw_line(mp - Vector2(rr, rr) * 0.45, mp + Vector2(rr, rr) * 0.45, Color.WHITE, 1.5)
		ci.draw_line(mp + Vector2(-rr, rr) * 0.45, mp + Vector2(rr, -rr) * 0.45, Color.WHITE, 1.5)


# ================================================================== base foe

class Foe extends Area3D:
	var kind := "raft"
	var hp := 6
	var max_hp := 6
	var arrow_dmg := 2
	var ram_dmg := 3
	var hit_r := 2.0           # ram / push radius (flat)
	var home := Vector3.ZERO
	var leash := 40.0
	var zone = null
	var mgr: Node
	var t := 0.0
	var yaw := 0.0
	var model: Node3D
	var flash := 0.0
	var sinking := false
	var sink_t := 0.0
	var sink_dur := 2.2
	var ram_cd := 0.0
	var scared := 0.0
	var scare_from := Vector3.ZERO
	var frozen := false         # tests: hold still, no attacks
	var float_y := 0.0
	var tilt_k := 0.7
	var alert: Label3D
	var awake := false

	func _ready() -> void:
		add_to_group("enemy")
		add_to_group("naval_foe")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		model = Node3D.new()
		model.name = "Model"
		add_child(model)
		yaw = randf() * TAU
		build()
		_shape()
		alert = Label3D.new()
		alert.text = "!"
		alert.font_size = 160
		alert.outline_size = 36
		alert.modulate = Color("ff4a3a")
		alert.outline_modulate = Color("1d1a26")
		alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		alert.no_depth_test = true
		alert.position = Vector3(0, alert_y(), 0)
		alert.visible = false
		add_child(alert)

	func _shape() -> void:
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = hit_r
		cs.shape = sh
		cs.position.y = 0.6
		add_child(cs)

	func build() -> void:
		pass

	func alert_y() -> float:
		return 3.2

	func fwd() -> Vector3:
		return Vector3(sin(yaw), 0, cos(yaw))

	func _wren():
		var p = Game.player
		if p == null or not is_instance_valid(p):
			return null
		return p

	func sailing() -> bool:
		var p = _wren()
		return p != null and p.in_boat and Game.boat != null and bool(Game.boat.get("occupied"))

	func wren_pos() -> Vector3:
		var p = _wren()
		if p == null:
			return Vector3(1e6, 0, 1e6)
		if p.in_boat and Game.boat:
			return Game.boat.global_position
		return p.global_position

	func flat_to(v: Vector3) -> Vector3:
		var d := v - global_position
		d.y = 0.0
		return d

	func _physics_process(delta: float) -> void:
		if sinking:
			_sink_tick(delta)
			return
		var wp := wren_pos()
		awake = flat_to(wp).length() < ACT_R
		if not awake:
			return
		t += delta
		flash -= delta
		ram_cd -= delta
		scared -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		if not frozen:
			tick(delta)
		_ram_check()
		_float(delta)

	func tick(_delta: float) -> void:
		pass

	## Move along dir at spd, staying in open water and on the leash.
	func go(dir: Vector3, spd: float, delta: float, turn: float = 2.0) -> void:
		dir.y = 0.0
		if dir.length() < 0.01:
			return
		var off := Vector2(global_position.x - home.x, global_position.z - home.z)
		if off.length() > leash + 25.0:
			dir = (home - global_position)
			dir.y = 0.0
		var want := atan2(dir.x, dir.z)
		yaw = lerp_angle(yaw, want, 1.0 - exp(-turn * delta))
		var np := global_position + fwd() * spd * delta
		if Ocean._shore_row >= Ocean.SHORE_RES and Ocean.shore_at(np.x, np.z) < 0.85:
			yaw += PI * 0.5 * delta * 4.0   # nose away from the shallows
			return
		global_position.x = np.x
		global_position.z = np.z

	func _float(delta: float) -> void:
		var gp := global_position
		var wy := Ocean.height_at(gp.x, gp.z)
		global_position.y = lerpf(gp.y, wy + float_y, 1.0 - exp(-10.0 * delta))
		rotation.y = yaw
		var n: Vector3 = Basis(Vector3.UP, yaw).inverse() * Ocean.normal_at(gp.x, gp.z)
		model.rotation.x = lerpf(model.rotation.x, atan2(n.z, n.y) * tilt_k, 1.0 - exp(-5.0 * delta))
		model.rotation.z = lerpf(model.rotation.z, -atan2(n.x, n.y) * tilt_k, 1.0 - exp(-5.0 * delta))

	## Old Rudder bumping into us: a fast ram hurts; a slow one just nudges.
	func _ram_check() -> void:
		if not sailing() or not can_be_rammed():
			return
		var b: Node3D = Game.boat
		var d := flat_to(b.global_position)
		var dist := d.length()
		if dist > hit_r + 3.4:
			return
		var spd := float(b.get("speed"))
		var away := -d.normalized() if dist > 0.01 else Vector3.RIGHT
		if absf(spd) > 9.0 and ram_cd <= 0.0:
			ram_cd = 1.2
			b.set("speed", spd * 0.3)
			Game.rumble(0.7, 0.9, 0.3)
			Fx.impact(global_position + Vector3(0, 1.2, 0) - away * hit_r * 0.6, Color(1, 1, 0.9), 1.4)
			Fx.splash(global_position - away * hit_r, true)
			Sfx.play("hit", 0.05, 2.0)
			if randf() < 0.6 and Game.hud:
				Game.hud.toast(RAM_LINES.pick_random(), 2.5)
			on_rammed(away)
		elif not (self is Galleon):
			global_position += away * 0.08

	func can_be_rammed() -> bool:
		return true

	func on_rammed(away: Vector3) -> void:
		on_hit(ram_dmg, global_position - away, "ram")
		if not sinking:
			global_position += away * 2.0

	func on_hit(dmg: int, from: Vector3, how: String) -> void:
		if sinking:
			return
		var d := dmg
		if how == "bomb":
			d = dmg * 2         # boats hate explosions
		elif how == "arrow":
			d = arrow_dmg
		hp -= d
		flash = 0.45
		Sfx.play_at("hit", global_position, 0.08, 0.0)
		Fx.impact(global_position + Vector3(0, 1.0, 0) + (from - global_position).normalized() * 0.5, Color(1, 1, 0.9), 0.9)
		if hp <= 0:
			sink()
		else:
			hurt(how)

	func hurt(_how: String) -> void:
		pass

	func scare(from: Vector3) -> void:
		scared = 4.5
		scare_from = from

	func sink() -> void:
		if sinking:
			return
		sinking = true
		sink_t = 0.0
		alert.visible = false
		model.visible = true
		remove_from_group("enemy")
		collision_layer = 0
		set_deferred("monitorable", false)
		Sfx.play_at("enemy_die", global_position, 0.08, 0.0)
		Kit.poof(global_position + Vector3(0, 1.0, 0), 6, 1.0)
		if mgr and is_instance_valid(mgr):
			mgr.call("on_foe_sunk", self)
		on_sink_start()

	func on_sink_start() -> void:
		if Game.hud and randf() < 0.7:
			Game.hud.toast(SINK_LINES.pick_random(), 2.8)

	func _sink_tick(delta: float) -> void:
		var prev := sink_t
		sink_t += delta
		var k := clampf(sink_t / sink_dur, 0.0, 1.0)
		var gp := global_position
		global_position.y = Ocean.height_at(gp.x, gp.z) - k * k * 4.0
		model.rotation.x = lerpf(model.rotation.x, -0.5, 1.0 - exp(-2.0 * delta))
		model.rotation.z = sin(sink_t * 7.0) * 0.12 * (1.0 - k)
		if int(prev * 3.5) != int(sink_t * 3.5):
			Kit.poof(gp + Vector3(randf_range(-1.5, 1.5) * hit_r * 0.6, 0.6, randf_range(-1.5, 1.5) * hit_r * 0.6), 3, 0.7)
			Fx.splash(Vector3(gp.x, Game.WATER_Y, gp.z))
		if sink_t >= sink_dur:
			Kit.scatter(Vector3(gp.x, 0, gp.z), loot(), 2.5 + hit_r)
			Sfx.play("splash", 0.1, -2.0)
			queue_free()

	func loot() -> Array:
		return Kit.small_drop()

	## The shared cartoon blob crewmate (goofy purple Gloam blob).
	func blob(parent: Node3D, pos: Vector3, s: float, c: Color = Color("6a4a9c")) -> Node3D:
		var b := Node3D.new()
		b.position = pos
		parent.add_child(b)
		Toon.ball(b, 0.5 * s, c, Vector3(0, 0.45 * s, 0), Vector3(1.1, 0.85, 1.0))
		Toon.ball(b, 0.22 * s, c.lightened(0.25), Vector3(-0.18 * s, 0.75 * s, 0.1 * s), Vector3.ONE, false)
		for sx in [-1.0, 1.0]:
			Toon.ball(b, 0.14 * s, Color.WHITE, Vector3(0.16 * s * sx, 0.58 * s, 0.4 * s), Vector3.ONE, false)
			Toon.ball(b, 0.07 * s, Color("1d1a26"), Vector3(0.17 * s * sx, 0.58 * s, 0.52 * s), Vector3.ONE, false)
		Toon.box(b, Vector3(0.22 * s, 0.05 * s, 0.05 * s), Color("1d1a26"), Vector3(0, 0.36 * s, 0.47 * s), Vector3.ZERO, false)
		return b


# ================================================================== Bloblet Raft

class Raft extends Foe:
	var state := "patrol"
	var cd := 3.0
	var ang := 0.0
	var crew: Array = []
	var held: Node3D
	var circle_dir := 1.0

	func build() -> void:
		hp = 6
		max_hp = 6
		hit_r = 2.2
		float_y = 0.05
		ang = randf() * TAU
		circle_dir = 1.0 if randf() < 0.5 else -1.0
		cd = randf_range(2.5, 4.0)
		var wood := Color("8a5a2e")
		for i in 5:
			Toon.cyl(model, 0.28, 0.28, 3.4, wood.lightened(0.06 * (i % 2)), Vector3(-1.1 + i * 0.55, 0.15, 0), Vector3(90, 0, 0), true, 8)
		Toon.box(model, Vector3(2.9, 0.08, 0.3), Color("5a3a1e"), Vector3(0, 0.42, 1.2), Vector3.ZERO, false)
		Toon.box(model, Vector3(2.9, 0.08, 0.3), Color("5a3a1e"), Vector3(0, 0.42, -1.2), Vector3.ZERO, false)
		# a wonky mast with a patched purple sail and a painted grin
		Toon.cyl(model, 0.07, 0.09, 3.2, Color("6b4423"), Vector3(0, 1.9, -0.5), Vector3(0, 0, 4))
		var sail := Toon.box(model, Vector3(1.9, 1.5, 0.06), Color("8a5cc0"), Vector3(0.08, 2.5, -0.45), Vector3(0, 0, 4))
		sail.name = "Sail"
		Toon.box(model, Vector3(0.4, 0.4, 0.07), Color("b58ad8"), Vector3(-0.5, 2.1, -0.43), Vector3(0, 0, 12), false)
		for sx in [-1.0, 1.0]:
			Toon.ball(model, 0.17, Color.WHITE, Vector3(0.38 * sx, 2.75, -0.38), Vector3(1, 1, 0.3), false)
			Toon.ball(model, 0.08, Color("1d1a26"), Vector3(0.36 * sx, 2.72, -0.33), Vector3(1, 1, 0.3), false)
		Toon.box(model, Vector3(0.8, 0.08, 0.05), Color("1d1a26"), Vector3(0.05, 2.3, -0.39), Vector3(0, 0, -6), false)
		Toon.box(model, Vector3(0.5, 0.3, 0.03), Color("1d1a26"), Vector3(0.25, 3.45, -0.5), Vector3.ZERO, false)
		crew.append(blob(model, Vector3(-0.6, 0.35, 0.7), 1.0))
		crew.append(blob(model, Vector3(0.7, 0.35, 0.5), 0.9, Color("7c5ab0")))
		held = Node3D.new()
		held.position = Vector3(0, 1.35, 0)
		crew[0].add_child(held)
		Toon.ball(held, 0.32, Color("5b3f86"))
		var sp := Toon.ball(held, 0.1, Color("ffd23f"), Vector3(0, 0.42, 0), Vector3.ONE, false)
		sp.material_override = Toon.mat(Color("ffd23f"), false, 3.0)
		held.visible = false

	func tick(delta: float) -> void:
		cd -= delta
		for i in crew.size():
			var c: Node3D = crew[i]
			c.scale = Vector3(1.0, 1.0 + 0.06 * sin(t * 5.0 + i * 2.0), 1.0)
		var wp := wren_pos()
		var to := flat_to(wp)
		var hunting := sailing() and to.length() < 75.0 and scared <= 0.0
		if scared > 0.0:
			var away := global_position - scare_from
			go(away, 11.0, delta, 3.0)
			state = "patrol"
			held.visible = false
			alert.visible = false
			return
		match state:
			"patrol":
				ang += delta * 0.18 * circle_dir
				var goal := home + Vector3(cos(ang), 0, sin(ang)) * leash * 0.6
				go(goal - global_position, 4.5, delta)
				if hunting:
					state = "hunt"
			"hunt":
				if not hunting:
					state = "patrol"
					return
				ang = atan2(-to.z, -to.x) + circle_dir * 0.6
				var goal := wp + Vector3(cos(ang), 0, sin(ang)) * 19.0
				go(goal - global_position, 10.5, delta, 2.5)
				if cd <= 0.0 and to.length() < 36.0 and Game.can_act():
					state = "windup"
					t = 0.0
					held.visible = true
					alert.visible = true
					Sfx.play_at("bomb_fuse", global_position, 0.05, -4.0)
			"windup":
				go(to, 2.0, delta, 4.0)
				var c0: Node3D = crew[0]
				c0.position.y = 0.35 + absf(sin(t * 12.0)) * 0.25
				held.visible = true
				alert.visible = int(t * 8.0) % 2 == 0
				if t > 1.25:
					_throw(wp)
					state = "hunt"
					cd = randf_range(3.5, 5.5)
					held.visible = false
					alert.visible = false
					c0.position.y = 0.35

	func _throw(wp: Vector3) -> void:
		var lead := Vector3.ZERO
		if Game.boat:
			var b: Node3D = Game.boat
			lead = Vector3(sin(b.rotation.y), 0, cos(b.rotation.y)) * float(b.get("speed")) * 0.9
		Kit.lob(held.global_position, wp + lead, 1.5, 1, 3.0)
		Sfx.play_at("bomb_throw", global_position, 0.1, 0.0)

	func hurt(_how: String) -> void:
		state = "hunt"
		held.visible = false
		alert.visible = false
		cd = maxf(cd, 1.5)

	func on_sink_start() -> void:
		super.on_sink_start()
		# the crew pops off and paddles away in a huff
		for c in crew:
			var n: Node3D = c
			var tw := n.create_tween()
			tw.tween_property(n, "position", n.position + Vector3(randf_range(-2, 2), 2.5, randf_range(-2, 2)), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(n, "position", n.position + Vector3(randf_range(-4, 4), -2.0, randf_range(-4, 4)), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(n, "scale", Vector3(0.01, 0.01, 0.01), 0.25)


# ================================================================== Puffmine

class Mine extends Foe:
	var fuse := -1.0
	var drift := 0.0
	var eyes: Array = []
	var lids: Array = []
	var body: MeshInstance3D
	var push := Vector3.ZERO
	var calm_mat: StandardMaterial3D
	var red_mat: StandardMaterial3D

	func build() -> void:
		hp = 1
		max_hp = 1
		hit_r = 1.1
		float_y = 0.35
		tilt_k = 0.4
		drift = randf() * TAU
		body = Toon.ball(model, 0.9, Color("3e6f7a"), Vector3(0, 0.3, 0))
		calm_mat = body.material_override if body.material_override is StandardMaterial3D else Toon.mat(Color("3e6f7a"))
		red_mat = Toon.mat(Color("e0453a"), true, 0.6)
		Toon.ball(model, 0.55, Color("8fd3c8"), Vector3(0, 0.05, 0.42), Vector3(1.1, 0.7, 0.6), false)
		for i in 10:
			var a := i * TAU / 10.0
			var up := 0.35 if i % 2 == 0 else -0.25
			var d := Vector3(cos(a), up, sin(a)).normalized()
			var s := Toon.cyl(model, 0.14, 0.0, 0.42, Color("e8d6a8"), Vector3(0, 0.3, 0) + d * 0.95, Vector3.ZERO, false, 6)
			s.basis = Basis(Quaternion(Vector3.UP, d))
		Toon.cyl(model, 0.18, 0.18, 0.25, Color("c8324a"), Vector3(0, 1.25, 0))
		for sx in [-1.0, 1.0]:
			var e := Toon.ball(model, 0.2, Color.WHITE, Vector3(0.3 * sx, 0.55, 0.78), Vector3(1, 1, 0.5), false)
			eyes.append(e)
			Toon.ball(e, 0.5, Color("1d1a26"), Vector3(0, 0, 0.5), Vector3(1, 1, 0.6), false)
			var lid := Toon.ball(model, 0.22, Color("3e6f7a"), Vector3(0.3 * sx, 0.64, 0.79), Vector3(1.05, 0.55, 0.5), false)
			lids.append(lid)

	func alert_y() -> float:
		return 2.4

	func can_be_rammed() -> bool:
		return fuse < 0.0 or fuse > 0.25

	func tick(delta: float) -> void:
		drift += delta * 0.12
		var goal := home + Vector3(cos(drift), 0, sin(drift * 0.8)) * leash * 0.5
		if push.length() > 0.1:
			global_position += push * delta
			push = push.move_toward(Vector3.ZERO, 8.0 * delta)
		elif scared > 0.0:
			go(global_position - scare_from, 4.0, delta, 2.0)
		else:
			go(goal - global_position, 0.9, delta, 0.5)
		var d := flat_to(wren_pos()).length()
		if fuse < 0.0:
			for l in lids:
				(l as Node3D).visible = true
			if d < 7.5 and Game.can_act():
				_arm(1.4)
		else:
			fuse -= delta
			for l in lids:
				(l as Node3D).visible = false
			var blink := int(fuse * (6.0 if fuse > 0.6 else 14.0)) % 2 == 0
			alert.visible = blink
			body.material_override = red_mat if blink else calm_mat
			model.scale = Vector3.ONE * (1.0 + 0.25 * (1.0 - clampf(fuse / 1.4, 0.0, 1.0)))
			if int((fuse + delta) * 5.0) != int(fuse * 5.0):
				Sfx.play_at("blip", global_position, 0.02, 2.0)
			if fuse <= 0.0:
				boom()

	func _arm(f: float) -> void:
		if fuse >= 0.0:
			fuse = minf(fuse, f)
			return
		fuse = f
		Sfx.play_at("enemy_alert", global_position, 0.05, 0.0)

	func on_hit(_dmg: int, _from: Vector3, _how: String) -> void:
		if sinking:
			return
		if fuse < 0.0 or fuse > 0.12:
			fuse = 0.12
			flash = 0.2

	func on_rammed(away: Vector3) -> void:
		# boop! it skips off sideways and goes off well clear of the hull
		var side := Vector3(-away.z, 0, away.x)
		var b: Node3D = Game.boat
		var bf := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
		if side.dot(away) < 0.0:
			side = -side
		push = (away + side * 0.5).normalized() * 14.0 - bf * 4.0
		_arm(0.9)
		Sfx.play_at("pok", global_position, 0.05, 2.0)

	func boom() -> void:
		var at := global_position + Vector3(0, 0.4, 0)
		Fx.explosion(at, 4.5)
		Fx.splash(Vector3(at.x, Game.WATER_Y, at.z), true)
		Sfx.play_at("explosion", at, 0.08, 0.0)
		if Kit.wren_near(at, 4.6):
			Game.damage(2, at)
			Game.rumble(0.7, 0.9, 0.3)
		# set off neighbours (chain reaction)
		for f in get_tree().get_nodes_in_group("naval_foe"):
			if f != self and is_instance_valid(f) and (f as Node3D).global_position.distance_to(at) < 5.5:
				f.on_hit(2, at, "bomb")
		sinking = true
		remove_from_group("enemy")
		if mgr and is_instance_valid(mgr):
			mgr.call("on_foe_sunk", self)
		if randf() < 0.6:
			Kit.scatter(Vector3(at.x, 0, at.z), ["ruby1", "ruby1"] if randf() < 0.7 else ["ruby5"], 2.0)
		queue_free()


# ================================================================== Grabbletoot

class Squid extends Foe:
	var state := "lurk"
	var st := 0.0
	var cd := 4.0
	var shadow: MeshInstance3D
	var head: Node3D
	var arms: Array = []
	var grab_t := 0.0
	var squeeze := 2.5
	var hits_taken := 0
	var bubble_t := 0.0

	func build() -> void:
		hp = 6
		max_hp = 6
		hit_r = 1.8
		tilt_k = 0.3
		head = Node3D.new()
		model.add_child(head)
		var pink := Color("ff8fb0")
		Toon.ball(head, 1.2, pink, Vector3(0, 1.4, 0), Vector3(1.0, 1.25, 0.95))
		Toon.ball(head, 0.4, pink.lightened(0.3), Vector3(-0.45, 2.2, 0.35), Vector3.ONE, false)
		Toon.ball(head, 0.25, pink.lightened(0.3), Vector3(0.55, 1.9, 0.6), Vector3.ONE, false)
		CM.boss_eye(head, Vector3(-0.42, 1.25, 1.0), Vector3(-0.3, 0.05, 1.0), 0.42, 0.55, Color("2a1d24"), -1.0)
		CM.boss_eye(head, Vector3(0.42, 1.25, 1.0), Vector3(0.3, 0.05, 1.0), 0.42, 0.55, Color("2a1d24"), 1.0)
		Toon.ball(head, 0.18, Color("c8324a"), Vector3(0, 0.75, 1.08), Vector3(1.2, 0.7, 0.6), false)
		for i in 6:
			var a := (float(i) / 6.0) * TAU
			var arm := Node3D.new()
			arm.position = Vector3(cos(a) * 0.8, 0.4, sin(a) * 0.8)
			arm.rotation.y = -a + PI * 0.5
			head.add_child(arm)
			for k in 4:
				Toon.ball(arm, 0.28 - k * 0.05, pink.darkened(0.05 * k), Vector3(0, -0.1 * k, 0.45 + k * 0.42), Vector3.ONE, k == 0)
			arms.append(arm)
		shadow = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.0
		cm.bottom_radius = 2.0
		cm.height = 0.02
		shadow.mesh = cm
		var sm := Toon.flat(Color(0.05, 0.08, 0.2, 0.45))
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shadow.material_override = sm
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow.top_level = true
		add_child(shadow)
		_submerge(true)

	func alert_y() -> float:
		return 4.4

	func _submerge(on: bool) -> void:
		head.visible = not on
		shadow.visible = on
		collision_layer = 0 if on else 4
		if on:
			remove_from_group("enemy")
		elif not is_in_group("enemy"):
			add_to_group("enemy")

	func can_be_rammed() -> bool:
		return state == "rise"

	func _bow_spot() -> Vector3:
		var b: Node3D = Game.boat
		return b.global_position + Vector3(sin(b.rotation.y), 0, cos(b.rotation.y)) * 7.0

	func tick(delta: float) -> void:
		st += delta
		cd -= delta
		for i in arms.size():
			var a: Node3D = arms[i]
			a.rotation.x = sin(t * 3.0 + i) * 0.25 + (0.5 if state == "grab" and i < 2 else 0.0)
		var gp := global_position
		shadow.global_position = Vector3(gp.x, Ocean.height_at(gp.x, gp.z) + 0.05, gp.z)
		var b: Node3D = Game.boat
		if scared > 0.0 and state != "lurk":
			_let_go(6.0)
		match state:
			"lurk":
				float_y = -3.0
				go(home + Vector3(cos(t * 0.2), 0, sin(t * 0.2)) * leash * 0.4 - global_position, 2.0, delta, 1.0)
				if cd <= 0.0 and scared <= 0.0 and sailing() and flat_to(wren_pos()).length() < 55.0 and Game.can_act():
					state = "stalk"
					st = 0.0
			"stalk":
				float_y = -2.0
				_bubbles(delta)
				var spot := _bow_spot()
				var to := flat_to(spot)
				var bs := absf(float(b.get("speed"))) if b else 0.0
				go(to, minf(bs + 6.0, 24.0), delta, 6.0)
				if not sailing() or st > 14.0:
					state = "lurk"
					cd = 6.0
				elif to.length() < 2.5 and st > 2.5:
					state = "rise"
					st = 0.0
					_submerge(false)
					alert.visible = true
					Fx.splash(Vector3(gp.x, Game.WATER_Y, gp.z), true)
					Sfx.play_at("splash", gp, 0.1, 0.0)
			"rise":
				# surfaced right in Old Rudder's path: ram it now for a bonk
				float_y = lerpf(-2.0, 0.0, clampf(st / 0.6, 0.0, 1.0))
				yaw = lerp_angle(yaw, atan2(-flat_to(b.global_position).x, -flat_to(b.global_position).z) + PI, 1.0 - exp(-6.0 * delta))
				alert.visible = int(st * 8.0) % 2 == 0
				for a in arms:
					(a as Node3D).rotation.x = -0.6
				if st > 1.2:
					state = "grab"
					st = 0.0
					grab_t = 0.0
					squeeze = 2.5
					alert.visible = false
					Sfx.play("plant_chomp", 0.05, 0.0)
					if Game.hud:
						Game.hud.toast(GRAB_LINES.pick_random(), 3.0)
			"grab":
				float_y = 0.0
				grab_t += delta
				var spot := _bow_spot()
				var g2 := Vector3(spot.x, global_position.y, spot.z)
				global_position = global_position.lerp(g2, 1.0 - exp(-12.0 * delta)) if grab_t < 0.5 else g2
				yaw = b.rotation.y + PI
				squeeze -= delta
				if squeeze < 0.9:
					head.scale = Vector3(1.0 + 0.12 * sin(st * 30.0), 1.0 - 0.1 * absf(sin(st * 30.0)), 1.0)
					alert.visible = true
				else:
					head.scale = Vector3.ONE
					alert.visible = false
				if squeeze <= 0.0:
					squeeze = 3.0
					head.scale = Vector3.ONE
					if Game.can_act() and sailing():
						Game.damage(1, global_position)
						Game.rumble(0.6, 0.8, 0.3)
						Sfx.play("hit", 0.05, -4.0)
				if grab_t > 12.0 or not sailing():
					_let_go(5.0)
			"flinch":
				if st > 0.6:
					state = "grab"
					st = 0.0
					squeeze = maxf(squeeze, 1.8)

	## While grabbing it holds Old Rudder's bow: he crawls along.
	func _process(_delta: float) -> void:
		if not sinking and (state == "grab" or state == "flinch") and Game.boat:
			var b: Node3D = Game.boat
			var s := float(b.get("speed"))
			if absf(s) > 2.5:
				b.set("speed", signf(s) * 2.5)

	func _bubbles(delta: float) -> void:
		bubble_t -= delta
		if bubble_t <= 0.0:
			bubble_t = 0.25
			var gp := global_position
			Fx.dust(Vector3(gp.x + randf_range(-1, 1), Ocean.height_at(gp.x, gp.z) + 0.1, gp.z + randf_range(-1, 1)), 2, Color(0.9, 0.97, 1.0), 0.35)

	func _let_go(wait: float) -> void:
		state = "lurk"
		cd = wait
		alert.visible = false
		head.scale = Vector3.ONE
		hits_taken = 0
		_submerge(true)
		var gp := global_position
		Fx.splash(Vector3(gp.x, Game.WATER_Y, gp.z), true)
		global_position += Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))

	func on_rammed(away: Vector3) -> void:
		on_hit(ram_dmg, global_position - away, "ram")
		if not sinking:
			CFX.stun_stars(self, 3.6, 1.5)
			if Game.hud:
				Game.hud.toast("Old Rudder: BONK! Right on the noggin!", 2.5)
			_let_go(7.0)

	func hurt(_how: String) -> void:
		hits_taken += 1
		if state == "grab":
			state = "flinch"
			st = 0.0
			head.scale = Vector3(1.2, 0.8, 1.2)
		if hits_taken >= 2 and state != "lurk":
			_let_go(8.0)

	func on_sink_start() -> void:
		shadow.visible = false
		if Game.hud:
			Game.hud.toast("Old Rudder: And STAY off my bow, you big squishy... thing!", 3.0)

	func _exit_tree() -> void:
		if shadow and is_instance_valid(shadow):
			shadow.queue_free()


# ================================================================== The Soggy Grin

class Galleon extends Foe:
	var state := "patrol"
	var cd := 4.0
	var bomb_cd := 7.0
	var ang := 0.0
	var ports := {}          # side (-1 / 1) -> Array of MeshInstance3D
	var port_mat: StandardMaterial3D
	var captain: Node3D
	var bar: Label3D
	var side := 1.0
	var marks: Array = []

	func build() -> void:
		hp = 30
		max_hp = 30
		arrow_dmg = 3
		ram_dmg = 3
		hit_r = 6.5
		float_y = 0.1
		model.scale = Vector3.ONE * 1.45   # a proper mini-boss next to Old Rudder
		tilt_k = 0.5
		sink_dur = 3.6
		ang = randf() * TAU
		var hull := Color("4a3358")
		var trim := Color("e0b04a")
		# a chubby hull: stacked boxes with a rounded bow
		Toon.box(model, Vector3(4.4, 1.8, 10.0), hull, Vector3(0, 0.6, 0))
		Toon.box(model, Vector3(3.6, 0.6, 9.4), hull.lightened(0.1), Vector3(0, -0.4, 0))
		Toon.ball(model, 2.2, hull, Vector3(0, 0.6, 4.8), Vector3(1.0, 0.82, 0.9))
		Toon.box(model, Vector3(4.6, 0.18, 10.2), trim, Vector3(0, 1.55, 0), Vector3.ZERO, false)
		Toon.box(model, Vector3(4.2, 1.6, 2.8), hull.lightened(0.05), Vector3(0, 2.2, -3.8))   # stern castle
		Toon.box(model, Vector3(4.4, 0.14, 3.0), trim, Vector3(0, 3.05, -3.8), Vector3.ZERO, false)
		# big goofy face on the bow
		for sx in [-1.0, 1.0]:
			Toon.ball(model, 0.45, Color.WHITE, Vector3(0.75 * sx, 1.2, 6.55), Vector3(1, 1, 0.4), false)
			Toon.ball(model, 0.2, Color("1d1a26"), Vector3(0.7 * sx, 1.15, 6.72), Vector3(1, 1, 0.4), false)
		Toon.box(model, Vector3(1.6, 0.18, 0.1), Color("1d1a26"), Vector3(0, 0.45, 6.6), Vector3(0, 0, 0), false)
		Toon.box(model, Vector3(0.3, 0.3, 0.1), Color.WHITE, Vector3(-0.35, 0.3, 6.62), Vector3.ZERO, false)
		Toon.box(model, Vector3(0.3, 0.3, 0.1), Color.WHITE, Vector3(0.35, 0.3, 6.62), Vector3.ZERO, false)
		# masts + saggy purple sails with a painted grin
		for mz in [1.8, -1.2]:
			Toon.cyl(model, 0.14, 0.18, 8.0, Color("6b4423"), Vector3(0, 5.2, mz))
			var s := Toon.box(model, Vector3(4.8, 3.4, 0.1), Color("8a5cc0"), Vector3(0, 5.8, mz + 0.15))
			s.name = "Sail"
			Toon.box(model, Vector3(2.4, 0.22, 0.04), Color("1d1a26"), Vector3(0, 5.2, mz + 0.22), Vector3(0, 0, 0), false)
			for sx in [-1.0, 1.0]:
				Toon.box(model, Vector3(0.5, 0.5, 0.04), Color.WHITE, Vector3(0.8 * sx, 6.4, mz + 0.22), Vector3(0, 0, 45), false)
		Toon.box(model, Vector3(0.8, 0.5, 0.04), Color("1d1a26"), Vector3(0.4, 9.4, 1.8), Vector3.ZERO, false)
		# cannon ports, three a side
		port_mat = Toon.mat(Color("1d1a26"), false).duplicate()
		for sx in [-1.0, 1.0]:
			var arr: Array = []
			for k in 3:
				var z := -1.6 + k * 2.2
				Toon.cyl(model, 0.26, 0.3, 0.7, Color("2b2f45"), Vector3(2.35 * sx, 0.85, z), Vector3(0, 0, 90), true, 10)
				var m := Toon.cyl(model, 0.22, 0.22, 0.04, Color("1d1a26"), Vector3(2.72 * sx, 0.85, z), Vector3(0, 0, 90), false, 10)
				m.material_override = port_mat
				arr.append(m)
			ports[sx] = arr
		# Cap'n Grumblegrin: a big blob in a tricorn on the stern castle
		captain = blob(model, Vector3(0, 3.1, -3.8), 1.6, Color("5a3f8a"))
		Toon.cyl(captain, 0.55, 0.7, 0.35, Color("1d1a26"), Vector3(0, 1.45, 0), Vector3.ZERO, true, 3)
		Toon.box(captain, Vector3(0.3, 0.15, 0.05), Color.WHITE, Vector3(0, 1.5, 0.55), Vector3.ZERO, false)
		bar = Label3D.new()
		bar.font_size = 96
		bar.outline_size = 16
		bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bar.no_depth_test = true
		bar.position = Vector3(0, 15.5, 0)
		bar.modulate = Color("ffe08a")
		bar.outline_modulate = Color("1d1a26")
		add_child(bar)
		_bar()

	func _shape() -> void:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(7.2, 5.6, 18.5)
		cs.shape = sh
		cs.position.y = 1.6
		add_child(cs)

	func alert_y() -> float:
		return 13.0

	func _bar() -> void:
		var n := int(ceil(float(hp) / float(max_hp) * 10.0))
		bar.text = "The Soggy Grin\n" + "[" + "#".repeat(maxi(0, n)) + "-".repeat(10 - maxi(0, n)) + "]"
		bar.visible = state != "patrol" and not sinking

	func tick(delta: float) -> void:
		cd -= delta
		bomb_cd -= delta
		captain.scale = Vector3(1, 1.0 + 0.05 * sin(t * 4.0), 1)
		var wp := wren_pos()
		var to := flat_to(wp)
		var engage := sailing() and to.length() < 95.0 and scared <= 0.0
		if scared > 0.0:
			go(global_position - scare_from, 7.0, delta, 0.8)
		match state:
			"patrol":
				ang += delta * 0.06
				if scared <= 0.0:
					go(home + Vector3(cos(ang), 0, sin(ang)) * leash * 0.7 - global_position, 5.0, delta, 0.6)
				if engage:
					state = "engage"
					cd = 3.0
					_bar()
			"engage":
				if not engage and scared <= 0.0:
					state = "patrol"
					_bar()
					return
				# keep the boat on the beam at ~34 m
				var r := to.normalized()
				var tangent := Vector3(-r.z, 0, r.x) * (1.0 if fwd().dot(Vector3(-r.z, 0, r.x)) >= 0.0 else -1.0)
				var dist := to.length()
				var want := tangent + r * clampf((dist - 34.0) / 20.0, -0.8, 0.8)
				if scared <= 0.0:
					go(want, 6.5, delta, 0.7)
				if cd <= 0.0 and dist < 70.0 and Game.can_act():
					side = 1.0 if fwd().cross(Vector3.UP).dot(r) < 0.0 else -1.0
					state = "aim"
					t = 0.0
					_start_volley(wp)
				elif bomb_cd <= 0.0 and dist < 40.0 and Game.can_act():
					bomb_cd = randf_range(7.0, 10.0)
					Kit.lob(captain.global_position + Vector3(0, 2.0, 0), wp, 1.6, 1, 3.0)
					Sfx.play_at("bomb_throw", global_position, 0.1, 0.0)
			"aim":
				go(fwd(), 3.0, delta, 0.5)
				var glow := int(t * 10.0) % 2 == 0
				port_mat.albedo_color = Color("ff7a3a") if glow else Color("1d1a26")
				port_mat.emission_enabled = glow
				port_mat.emission = Color("ff5a2a")
				alert.visible = glow
				if int((t - delta) * 4.0) != int(t * 4.0):
					for m in ports[side]:
						Fx.dust((m as Node3D).global_position, 1, Color("d8d2c6"), 0.5)
				if t > 1.4:
					_fire()
					state = "engage"
					cd = randf_range(5.0, 6.5)
					port_mat.albedo_color = Color("1d1a26")
					port_mat.emission_enabled = false
					alert.visible = false

	func _start_volley(wp: Vector3) -> void:
		# red rings go down on the water right away: three spots across the
		# boat's path. Sail out of them!
		marks.clear()
		var b: Node3D = Game.boat
		var bf := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y)) if b else Vector3.FORWARD
		var spd := float(b.get("speed")) if b else 0.0
		var c := wp + bf * spd * 1.2
		for k in 3:
			var p := c + bf * (float(k) - 1.0) * 6.0
			marks.append(p)
		Sfx.play_at("enemy_alert", global_position, 0.05, 0.0)

	func _fire() -> void:
		var arr: Array = ports[side]
		for k in 3:
			var m: Node3D = arr[k]
			var to: Vector3 = marks[k]
			Kit.lob(m.global_position, to, 1.3 + k * 0.12, 2, 3.2, "shell")
			Kit.poof(m.global_position, 2, 0.6)
		Sfx.play_at("explosion", global_position, 0.1, -4.0)

	func hurt(_how: String) -> void:
		if state == "patrol":
			state = "engage"
		_bar()
		captain.scale = Vector3(1.3, 0.7, 1.3)

	func on_rammed(away: Vector3) -> void:
		on_hit(ram_dmg, global_position - away, "ram")
		if Game.boat:
			Game.boat.global_position -= away * 1.5

	func on_sink_start() -> void:
		bar.visible = false
		var first := not Game.flag("naval_galleon_sunk")
		Game.set_flag("naval_galleon_sunk")
		if Game.hud:
			if first:
				Game.hud.toast("Old Rudder: WE SANK A GALLEON! Me! A rowboat with a face! Tell EVERYONE!", 5.0)
			else:
				Game.hud.toast("Old Rudder: Sunk her AGAIN. Don't they ever learn?", 3.0)
		Game.rumble(0.6, 0.8, 0.6)

	func _sink_tick(delta: float) -> void:
		super._sink_tick(delta)
		if is_instance_valid(captain) and sink_t < 0.6:
			captain.position.y += delta * 6.0

	func loot() -> Array:
		var ks: Array = ["ruby20", "ruby20", "ruby5", "ruby5", "ruby5", "ruby5", "ruby1", "ruby1", "heart", "heart"]
		if Game.has("bow"):
			ks.append("arrows")
			ks.append("arrows")
		if Game.has("bombs"):
			ks.append("bombs")
		return ks
