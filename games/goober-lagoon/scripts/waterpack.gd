extends RefCounted
## Spout: a cheerful, slightly nervous robot water tank that rides on Wren's
## back. Built and lent by Pell the tinkerer, whose Pump Shed sits on
## Gullhaven's north-east grass (home_island.gd calls build()).
##
## Equip Spout in the item slot. Hold {spout} (R1 / Q) to use the current nozzle, press
## {nozzle} (D-pad down / X) to switch:  Spray (an arcing stream: knocks enemies back,
## puts fires out, crusts lava, sprouts flowers, calls on_water() on anything
## that has it), Hover (twin jets in the air, limited puff per landing),
## Rocket (hold to charge, blasts straight up), Turbo (spins up, fast dash,
## skims across the sea). Wade or swim in the sea, or stand by a refill spot
## (group "spout_refill", e.g. Pell's trough), to refill.
## Effects: waterpack_fx.gd (pooled); gauge: waterpack_hud.gd; look: waterpack_model.gd.
##
## player.gd calls attach() once Wren owns Spout and drive() every physics frame.

const Toon = preload("res://scripts/toon.gd")
const NPCScript = preload("res://scripts/npc.gd")
const UI = preload("res://scripts/ui_kit.gd")

const NAME := "Spout"
const TINKER := "Pell"
const FLAG_GOT := "spout_got"
const NOZZLES := ["spray", "hover", "rocket", "turbo"]
const NOZZLE_NAMES := {"spray": "Spray", "hover": "Hover", "rocket": "Rocket", "turbo": "Turbo"}
const MAX_WATER := 100.0

const TEAL := Color("3fb8b0")
const TEAL_D := Color("2a7f86")
const BRASS := Color("d9a84a")
const GLASS := Color("bfeaff")
const SHED_WALL := Color("8fb4c9")
const SHED_ROOF := Color("e0742a")
const PLANK := Color("a8743f")
const DARK := Color("6b4423")


# ====================================================================== building

## Pell's Pump Shed. `pos` is in the parent's local space, the door faces
## the parent's local +Z turned by rot_y degrees.
static func build(parent: Node3D, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	var s := Node3D.new()
	s.name = "PellsPumpShed"
	s.position = pos
	s.rotation_degrees.y = rot_y
	parent.add_child(s)
	var W := 8.0
	var D := 7.0
	var H := 3.6
	# stone footing + plank floor
	Toon.solid_box(s, Vector3(W + 0.6, 0.3, D + 0.6), Color("9c8b74"), Vector3(0, 0.1, 0))
	Toon.box(s, Vector3(W, 0.06, D), PLANK, Vector3(0, 0.28, 0), Vector3.ZERO, false)
	# walls: back, sides, front with a doorway
	Toon.solid_box(s, Vector3(W, H, 0.3), SHED_WALL, Vector3(0, H * 0.5, -D * 0.5))
	Toon.solid_box(s, Vector3(0.3, H, D), SHED_WALL, Vector3(-W * 0.5, H * 0.5, 0))
	Toon.solid_box(s, Vector3(0.3, H, D), SHED_WALL, Vector3(W * 0.5, H * 0.5, 0))
	var side := (W - 2.4) * 0.5
	Toon.solid_box(s, Vector3(side, H, 0.3), SHED_WALL, Vector3(-(W - side) * 0.5, H * 0.5, D * 0.5))
	Toon.solid_box(s, Vector3(side, H, 0.3), SHED_WALL, Vector3((W - side) * 0.5, H * 0.5, D * 0.5))
	Toon.solid_box(s, Vector3(2.4, 0.9, 0.3), SHED_WALL, Vector3(0, H - 0.45, D * 0.5))
	# plank trim + corner posts
	for x in [-W * 0.5, W * 0.5]:
		for z in [-D * 0.5, D * 0.5]:
			Toon.box(s, Vector3(0.36, H + 0.1, 0.36), DARK, Vector3(x, H * 0.5, z))
	Toon.box(s, Vector3(0.2, 2.7, 0.36), DARK, Vector3(-1.2, 1.35, D * 0.5))
	Toon.box(s, Vector3(0.2, 2.7, 0.36), DARK, Vector3(1.2, 1.35, D * 0.5))
	# round porthole windows on the sides
	for x in [-W * 0.5 - 0.17, W * 0.5 + 0.17]:
		Toon.cyl(s, 0.55, 0.55, 0.08, BRASS, Vector3(x, 2.1, 0), Vector3(0, 0, 90), false, 14)
		Toon.cyl(s, 0.42, 0.42, 0.1, GLASS, Vector3(x, 2.1, 0), Vector3(0, 0, 90), false, 14)
	# pitched roof (walkable)
	var half := W * 0.5 + 0.6
	var pitch := 24.0
	var rl := half / cos(deg_to_rad(pitch))
	var rise := half * tan(deg_to_rad(pitch))
	Toon.solid_box(s, Vector3(rl, 0.25, D + 1.0), SHED_ROOF, Vector3(-half * 0.5, H + rise * 0.5, 0), Vector3(0, 0, pitch))
	Toon.solid_box(s, Vector3(rl, 0.25, D + 1.0), SHED_ROOF, Vector3(half * 0.5, H + rise * 0.5, 0), Vector3(0, 0, -pitch))
	for z in [-D * 0.5, D * 0.5]:
		Toon.box(s, Vector3(W, 0.8, 0.2), SHED_WALL.darkened(0.08), Vector3(0, H + 0.35, z), Vector3.ZERO, false)
	# water tower on stilts beside the shed, with a pipe into the wall
	var tw := Vector3(W * 0.5 + 1.8, 0, -1.5)
	for k in 4:
		var o := Vector3(0.7 if k % 2 == 0 else -0.7, 0, 0.7 if k < 2 else -0.7)
		Toon.cyl(s, 0.09, 0.11, 3.0, DARK, tw + o + Vector3(0, 1.5, 0))
	Toon.solid(s, Toon.cyl_mesh(1.1, 1.1, 1.6, 14), TEAL, tw + Vector3(0, 3.8, 0))
	for y in [3.2, 4.4]:
		Toon.cyl(s, 1.14, 1.14, 0.12, BRASS, tw + Vector3(0, y, 0), Vector3.ZERO, false, 14)
	Toon.cyl(s, 0.0, 1.25, 0.6, SHED_ROOF, tw + Vector3(0, 4.9, 0))
	Toon.cyl(s, 0.08, 0.08, 1.9, BRASS, tw + Vector3(-1.0, 2.9, 0), Vector3(0, 0, 90), false, 8)
	Toon.cyl(s, 0.08, 0.08, 1.2, BRASS, tw + Vector3(0, 3.0, 0) + Vector3(-0.05, -0.6, 0), Vector3.ZERO, false, 8)
	# a water trough under the tower: stand by it to top Spout up (group "spout_refill")
	var tr := tw + Vector3(0, 0, 2.3)
	Toon.solid_box(s, Vector3(1.8, 0.55, 0.9), PLANK, tr + Vector3(0, 0.275, 0))
	Toon.box(s, Vector3(1.55, 0.06, 0.65), Color("5fd3ff"), tr + Vector3(0, 0.56, 0), Vector3.ZERO, false)
	for x in [-0.95, 0.95]:
		Toon.box(s, Vector3(0.1, 0.62, 1.0), DARK, tr + Vector3(x, 0.31, 0))
	Toon.cyl(s, 0.07, 0.07, 1.4, BRASS, tw + Vector3(0, 2.2, 1.1), Vector3(-35, 0, 0), false, 8)
	Toon.cyl(s, 0.06, 0.08, 0.2, BRASS, tr + Vector3(0, 1.1, -0.2), Vector3.ZERO, false, 8)
	var fill := Node3D.new()
	fill.name = "SpoutRefill"
	fill.position = tr + Vector3(0, 0.3, 0)
	fill.set_meta("refill_r", 2.2)
	fill.add_to_group("spout_refill")
	s.add_child(fill)
	Toon.sign_label(s, "FILL UP HERE", tr + Vector3(0, 1.05, 0.5), 40, Color("5fd3ff"))
	# Pell's test pinwheel by the door: squirt it with Spout and it whirls
	var pw := Pinwheel.new()
	pw.position = Vector3(3.4, 1.3, D * 0.5 + 2.2)
	s.add_child(pw)
	# inside: workbench, gears, the pedestal where Spout waits
	Toon.solid_box(s, Vector3(3.4, 1.0, 1.2), PLANK, Vector3(-1.8, 0.8, -D * 0.5 + 0.9))
	for i in 3:
		Toon.cyl(s, 0.28 - i * 0.06, 0.28 - i * 0.06, 0.08, BRASS, Vector3(-2.8 + i * 0.6, 1.36, -D * 0.5 + 0.8), Vector3(90, 0, 0), false, 10)
	Toon.box(s, Vector3(0.5, 0.35, 0.35), Color("c0392b"), Vector3(-0.8, 1.48, -D * 0.5 + 0.9))
	Toon.solid(s, Toon.cyl_mesh(0.45, 0.55, 0.9, 12), Color("9c8b74"), Vector3(2.0, 0.75, -D * 0.5 + 1.2))
	var shown := Node3D.new()
	shown.name = "SpoutOnDisplay"
	shown.position = Vector3(2.0, 1.5, -D * 0.5 + 1.2)
	shown.rotation.y = PI      # Spout's face is on his back (-Z): turn it to the door (model agent)
	s.add_child(shown)
	make_model(shown)
	shown.visible = not Game.has("spout")
	# hanging lantern
	var lamp := Toon.ball(s, 0.22, Color("fff3a0"), Vector3(0, H - 0.5, 0))
	lamp.material_override = Toon.mat(Color("fff3a0"), true, 1.2)
	# sign over the door
	Toon.sign_label(s, "PELL'S PUMP SHED", Vector3(0, H + 0.55, D * 0.5 + 0.25), 90, Color("ffd23f"))
	Toon.sign_label(s, "inventions • repairs • no refunds", Vector3(0, H - 0.2, D * 0.5 + 0.25), 44)
	# Pell, the tinkerer
	var npc = NPCScript.new()
	npc.npc_name = TINKER
	npc.look = {"skin": Color("e8b896"), "shirt": Color("3fb8b0"), "pants": Color("5a4a6b"), "hair": Color("f0f0f0"), "hair_style": "spiky", "glasses": true, "apron": Color("8a5a30"), "scale": 0.85, "wide": 1.1}
	npc.position = Vector3(-0.6, 0.3, -0.6)
	npc.important = not Game.has("spout")
	npc.on_talk = func() -> void: _talk_pell(npc, shown)
	s.add_child(npc)
	return s


static func _talk_pell(npc, shown: Node3D) -> void:
	if not Game.has("spout"):
		await Game.say([
			[TINKER, "Oh! A visitor! Mind the wires. And the other wires. Don't mind THAT wire, it's fine."],
			[TINKER, "I'm Pell. I tinker. And this is my best tinker yet... meet Spout!"],
			[NAME, "H-hello! I'm a water tank! I hold water! That's... mostly my whole deal."],
			[TINKER, "He sprays, he hovers, he rockets, he zooms! He's just never been outside the shed."],
			[NAME, "Outside?! With the... the SKY? Is it wet out there? Please say it's wet."],
			[TINKER, "Take him along, Wren. Bring him back when you've saved the world or whatever."],
		])
		Game.set_flag(FLAG_GOT)
		shown.visible = false
		npc.important = false
		await Game.give_item("spout")
		Game.slot_item = "spout"
		Game.stats_changed.emit()
		Game.say([[TINKER, Game.fmt("He's in your item slot now. Hold {spout} to use a nozzle, {nozzle} to switch nozzles. Wade or swim in the sea to fill him up!")], [NAME, "I'll try not to leak. Much."]])
		return
	var lines := [
		[[TINKER, "How's Spout holding up? Any leaks? Small leaks are personality."]],
		[[TINKER, Game.fmt("Rocket nozzle tip: hold {spout} until he squeaks, then WHOOSH. Straight up. Don't look down.")]],
		[[TINKER, Game.fmt("Turbo nozzle skims right over the sea. Hold {spout} and steer! Spout hates it. Secretly loves it.")]],
		[[TINKER, Game.fmt("Out of water? Wade into the sea. He refills himself. I'm very proud of that bit.")]],
	]
	Game.say(lines[randi() % lines.size()])


## Spout himself: a chubby teal pump-pack with a water porthole (and two
## nervous eyes), a pressure dial, a pump plunger, a hose to the spray head
## over the shoulder and two swivelling jet pods (waterpack_model.gd).
static func make_model(root: Node3D) -> Node3D:
	return Look.make(root)


class Look:
	## Spout's own look (waterpack_model.gd): Pell's water-pump backpack.
	static func make(root: Node3D) -> Node3D:
		return preload("res://scripts/waterpack_model.gd").build(root)


class Pinwheel extends StaticBody3D:
	var spin := 0.6
	var hub: Node3D

	func _ready() -> void:
		collision_layer = 1
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.6
		cs.shape = sh
		add_child(cs)
		Toon.cyl(self, 0.05, 0.05, 1.0, Color("6b4423"), Vector3(0, -0.6, 0), Vector3.ZERO, false, 6)
		hub = Node3D.new()
		add_child(hub)
		var cols := [Color("e0453a"), Color("ffd23f"), Color("3fb8b0"), Color("f7f3ea")]
		for i in 4:
			var arm := Node3D.new()
			arm.rotation.z = i * PI * 0.5
			hub.add_child(arm)
			Toon.box(arm, Vector3(0.28, 0.5, 0.03), cols[i], Vector3(0.12, 0.28, 0.05), Vector3(0, 25, 0), false)
		Toon.ball(hub, 0.07, Color("d9a84a"), Vector3(0, 0, 0.08), Vector3.ONE, false)

	func on_water(_p) -> void:
		spin = minf(spin + 2.5, 30.0)

	func _process(delta: float) -> void:
		hub.rotation.z -= spin * delta
		spin = move_toward(spin, 0.6, 3.0 * delta)


# ====================================================================== worn pack

static func attach(p: Node3D) -> Node:
	var pk := Pack.new()
	pk.name = "Spout"
	p.add_child(pk)
	return pk


const Fx_ = preload("res://scripts/fx.gd")


## Lava cooled by Spout: a dark, steaming crust that holds you up for a moment.
class Crust extends StaticBody3D:
	var life := 1.8
	var mesh: Node3D
	var puff := 0.0

	func _ready() -> void:
		add_to_group("spout_crust")
		collision_layer = 1
		collision_mask = 0
		mesh = Node3D.new()
		add_child(mesh)
		Toon.cyl(mesh, 0.95, 0.8, 1.4, Color("4a3b3b"), Vector3(0, -0.7, 0), Vector3.ZERO, true, 9)
		for i in 3:
			var a := randf() * TAU
			Toon.box(mesh, Vector3(0.08, 0.04, 0.7), Color("ff8a2a"), Vector3(cos(a) * 0.3, 0.01, sin(a) * 0.3), Vector3(0, rad_to_deg(a), 0), false)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.95
		sh.height = 1.4
		cs.shape = sh
		cs.position.y = -0.7
		add_child(cs)
		mesh.scale = Vector3(0.3, 1, 0.3)
		create_tween().tween_property(mesh, "scale", Vector3.ONE, 0.15)

	func _process(delta: float) -> void:
		life -= delta
		puff -= delta
		if puff <= 0.0:
			puff = 0.3
			Fx_.dust(global_position + Vector3(randf_range(-0.5, 0.5), 0.2, randf_range(-0.5, 0.5)), 1, Color("eeeeee"), 0.35)
		if life < 0.6:
			mesh.position.y = -(0.6 - life) * 1.2
			mesh.rotation.z = sin(life * 60.0) * 0.04
		if life <= 0.0:
			queue_free()


## A little flower that pops up where Spout waters the ground.
class Bloom extends Node3D:
	var life := 30.0

	func _ready() -> void:
		add_to_group("spout_bloom")
		var cols := [Color("ff7eb6"), Color("ffd23f"), Color("f7f3ea"), Color("b58cff"), Color("ff6b5a")]
		var ci := randi() % cols.size()
		# perf: one shared baked mesh per colour (one draw + ink pass per flower)
		var cache: Dictionary = Engine.get_meta("spout_bloom_meshes", {})
		if not cache.has(ci):
			var c: Color = cols[ci]
			var CMk = preload("res://scripts/char_models.gd")
			var b: Dictionary = CMk.GM.begin()
			CMk.cyl(b, 0.025, 0.03, 0.4, Color("46963a"), Vector3(0, 0.2, 0), Vector3.ZERO, 5)
			CMk.box(b, Vector3(0.18, 0.02, 0.08), Color("54a83c"), Vector3(0.08, 0.15, 0), Vector3(0, 0, 25))
			for i in 5:
				var a := i * TAU / 5.0
				CMk.ball(b, 0.08, c, Vector3(cos(a) * 0.1, 0.42, sin(a) * 0.1), Vector3(1, 0.4, 1), Vector3.ZERO, 8)
			var mid := Color("ff8a2a") if c == Color("ffd23f") else Color("ffd23f")
			CMk.ball(b, 0.06, mid, Vector3(0, 0.44, 0), Vector3.ONE, Vector3.ZERO, 8)
			cache[ci] = CMk.GM.commit(b)
			Engine.set_meta("spout_bloom_meshes", cache)
		var mi := MeshInstance3D.new()
		mi.mesh = cache[ci]
		mi.material_override = preload("res://scripts/gfx_mesh.gd").vmat(true)
		mi.visibility_range_end = 60.0
		add_child(mi)
		rotation.y = randf() * TAU
		scale = Vector3.ONE * 0.05
		create_tween().tween_property(self, "scale", Vector3.ONE * randf_range(0.9, 1.3), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		life -= delta
		if life < 1.0:
			scale = Vector3.ONE * maxf(life, 0.01)
		if life <= 0.0:
			queue_free()


const Model = preload("res://scripts/waterpack_model.gd")
const FxScript = preload("res://scripts/waterpack_fx.gd")
const GaugeScript = preload("res://scripts/waterpack_hud.gd")
const OceanS = preload("res://scripts/ocean.gd")
const NOZZLE_TIPS := {
	"spray": "SPRAY nozzle! Hold {spout} to squirt things. Politely.",
	"hover": "HOVER nozzle! Hold {spout} in the air and I'll float you. For a bit. Please don't drop me.",
	"rocket": "ROCKET nozzle! Hold {spout} to build pressure... oh no, oh no, oh YES.",
	"turbo": "TURBO nozzle! Hold {spout} to zoom. Even over the sea!",
}


## The worn pack. Controls (only while Spout is the slotted item):
##   hold {spout} (R1 / Q) or {item}: use the nozzle;  {nozzle} (D-pad down / X): next nozzle.
##   Spray   forward water stream with a real arc; she plants her feet and
##           gets nudged back; aim higher/lower with the camera.
##   Hover   in the air: twin jets, a little lift then a slow floaty sink,
##           steer gently with the stick; a hover puff gauge refills on landing.
##   Rocket  hold to build pressure, it fires by itself: straight up, very high.
##   Turbo   spins up, then a fast dash that steers wide and skims the sea.
## Not slotted: nothing here touches the controls (R1 stays sprint).
class Pack extends Node3D:
	const SPRAY_DRAIN := 8.0
	const HOVER_DRAIN := 12.0
	const TURBO_DRAIN := 7.0
	const ROCKET_COST := 25.0
	const ROCKET_CHARGE := 0.85
	const ROCKET_V := 25.0
	const TURBO_SPEED := 20.0
	const TURBO_SPOOL := 0.25
	const TURBO_TURN := 2.4          # rad/s once at speed: turbo steers wide
	const HOVER_TIME := 2.6          # seconds of hover per landing
	const HOVER_SPEED := 6.0
	const HOVER_RISE := 2.6          # m/s up at the start of a hover...
	const HOVER_SINK := -1.2         # ...easing to this slow sink
	const REFILL := 45.0
	const SPRAY_SPEED := 18.0
	const STREAM_G := 18.0           # = FxScript.DROP_G so drops ride the ribbon
	const PUSHBACK := 0.7
	const DROP_COL := Color(0.95, 0.99, 1.0, 1.0)
	const SHEATH_COL := Color(0.45, 0.8, 1.0, 0.6)

	var water := MAX_WATER
	var nozzle := "spray"
	var charge := 0.0
	var hover_fuel := 1.0            # 0..1, refills on the ground / in water
	var worn := false
	var grounded := true
	var refilling := false
	var active := ""                 # nozzle in use this frame ("" = idle), read by tests / audio
	var stream_end := Vector3.ZERO   # where the spray lands
	var stream_hit := false
	var model: Node3D
	var anchor: Node3D
	var fx: Node3D
	var gauge: Control
	var layer: CanvasLayer
	# read by the gauge (plain vars: no const lookups through an untyped ref)
	var max_w := MAX_WATER
	var low_water := 20.0
	var rocket_charge := ROCKET_CHARGE
	var nozzle_labels: Dictionary = NOZZLE_NAMES

	var _noz_prev := false
	var _hit_t := 0.0
	var _trace_t := 0.0
	var _pud_t := 0.0
	var _chat_t := -10.0
	var _was_full := true
	var _was_empty := false
	var _blink := 2.0
	var _hit_cd := {}
	var _last_active := ""
	var _drive_ms := 0
	var _save_t := 0.0
	var _hover_t := 0.0
	var _spool := 0.0
	var _turbo_dir := Vector3.FORWARD
	var _blast_t := 0.0
	var _t_hit := 0.4
	var _stream_n := Vector3.UP
	var _stream_col: Object = null
	var _ground_y := -1e9
	var _ground_n := Vector3.UP
	var _ground_hit := false
	var _ground_t := 0.0
	var _rq: PhysicsRayQueryParameters3D
	var _sq: PhysicsShapeQueryParameters3D
	var _tipped := {}
	var _fill_shown := -1.0
	var _needle := 0.0
	var _jet_ang := 0.0
	var _jet_spread := 0.0
	var _lean := Vector2.ZERO
	var _lean_applied := Vector2.ZERO
	var _lean_pf := -1
	var _refill_scan := 0
	var _near_refill := false
	var _tip_shown := ""
	var _sputter_t := 0.0
	var _plunger_y := 0.0
	var _helper_strips := {}         # coop helpers: id -> [strips, msec]
	var cost_us := 0                 # perf: usec spent in drive() (spout_test --spoutperf)
	var _parts := {}                 # cached model nodes (name -> Node3D or null)

	func _ready() -> void:
		var p = get_parent()
		anchor = p.body_pivot
		# the character-model agent may add a dedicated back/torso node
		for n in ["BackSocket", "Back", "Torso", "Chest"]:
			var f = p.body_pivot.find_child(n, true, false)
			if f is Node3D:
				anchor = f
				break
		model = Node3D.new()
		model.name = "SpoutWorn"
		model.position = Vector3(0, 0.28, -0.4) if anchor == p.body_pivot else Vector3(0, 0, -0.3)
		anchor.add_child(model)
		Look.make(model)
		for nm in ["SpoutModel", "SpoutModel/Eyes", "SpoutModel/Bulb", "SpoutModel/Dial/Needle", "SpoutModel/Plunger", "SpoutModel/Nozzle", "SpoutModel/JetL", "SpoutModel/JetR"]:
			_parts[nm.trim_prefix("SpoutModel/")] = model.get_node_or_null(nm)
		var pl := _parts["Plunger"] as Node3D
		_plunger_y = pl.position.y if pl else 0.0
		fx = FxScript.new()
		fx.name = "SpoutFx"
		add_child(fx)
		layer = CanvasLayer.new()
		layer.layer = 5
		add_child(layer)
		gauge = GaugeScript.new()
		gauge.pack = self
		layer.add_child(gauge)
		_rq = PhysicsRayQueryParameters3D.new()
		_rq.collision_mask = 1 | 4 | 8 | 32
		_rq.exclude = [p.get_rid()]
		_sq = PhysicsShapeQueryParameters3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.0
		_sq.shape = sh
		_sq.collision_mask = 1 | 4 | 8
		_sq.collide_with_areas = true
		_sq.exclude = [p.get_rid()]
		# the water level rides along in the save (flags dict, as a number)
		water = clampf(float(Game.flags.get("spout_water", MAX_WATER)), 0.0, MAX_WATER)

	## True while player.gd is calling drive() (not on the boat / horse / cutscene teleport).
	func driven() -> bool:
		return Time.get_ticks_msec() - _drive_ms <= 120

	func _process(delta: float) -> void:
		if not driven():
			active = ""
			charge = 0.0
			fx.strips.clear()
			_lean = Vector2.ZERO
		_save_t -= delta
		if _save_t <= 0.0:
			_save_t = 1.0
			Game.flags["spout_water"] = snappedf(water, 0.1)
		# helper jets (coop): keep only fresh ones
		if not _helper_strips.is_empty():
			var now := Time.get_ticks_msec()
			for id in _helper_strips.keys():
				if now - int(_helper_strips[id][1]) > 90:
					_helper_strips.erase(id)
		# a gentle body lean on top of player.gd's pose (it resets the pose every physics frame)
		var bp = get_parent().body_pivot
		if bp != null:
			var pf := Engine.get_physics_frames()
			if pf != _lean_pf:
				_lean_pf = pf
				_lean_applied = Vector2.ZERO
			if _lean != _lean_applied:
				bp.rotation.x += _lean.x - _lean_applied.x
				bp.rotation.z += _lean.y - _lean_applied.y
				_lean_applied = _lean

	func _exit_tree() -> void:
		if model != null and is_instance_valid(model):
			model.queue_free()

	func _say(t: String, force: bool = false) -> void:
		if Game.hud == null or (not force and Game.now() - _chat_t < 6.0):
			return
		_chat_t = Game.now()
		Game.hud.toast(NAME + ": " + Game.fmt(t), 2.2)

	func _in_sea(p) -> bool:
		return p.swimming or (p.global_position.y < Game.WATER_Y - 0.12 and not p.in_boat)

	## Standing by a refill spot (group "spout_refill", meta "refill_r" = radius):
	## Pell's trough, and any pond / fountain that joins the group.
	func _at_refill(p) -> bool:
		_refill_scan -= 1
		if _refill_scan > 0:
			return _near_refill
		_refill_scan = 6
		_near_refill = false
		var gp: Vector3 = p.global_position
		for n in get_tree().get_nodes_in_group("spout_refill"):
			if not (n is Node3D) or not (n as Node3D).is_visible_in_tree():
				continue
			var q: Vector3 = (n as Node3D).global_position
			var r: float = float(n.get_meta("refill_r", 1.6))
			if Vector2(q.x - gp.x, q.z - gp.z).length() < r and absf(q.y - gp.y) < 1.8:
				_near_refill = true
				break
		return _near_refill

	func _fire_held() -> bool:
		return Input.is_action_pressed("item") or (InputMap.has_action("spout") and Input.is_action_pressed("spout"))

	func _input_dir(_p) -> Vector3:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var yaw: float = Game.rig.yaw if Game.rig else 0.0
		return Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)

	## Called by player.gd every physics frame, after her own movement and
	## before move_and_slide.
	func drive(p, delta: float, can: bool) -> void:
		var us := Time.get_ticks_usec()
		_drive(p, delta, can)
		cost_us += Time.get_ticks_usec() - us

	func _drive(p, delta: float, can: bool) -> void:
		_drive_ms = Time.get_ticks_msec()
		worn = Game.slot_item == "spout" and Game.has("spout")
		model.visible = worn
		_last_active = active
		active = ""
		fx.strips.clear()
		for id in _helper_strips:
			fx.strips.append_array(_helper_strips[id][0])
		_lean = _lean.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
		grounded = p.is_on_floor() or p.swimming
		# refill: wading / swimming in the sea, or at a refill spot
		refilling = false
		if _in_sea(p) or _at_refill(p):
			if water < MAX_WATER:
				refilling = true
				water = minf(MAX_WATER, water + REFILL * delta)
				_was_empty = false
				if water >= MAX_WATER and not _was_full and worn:
					_say("Glug glug... FULL! I feel so heavy. So powerful.", true)
					Sfx.play("splash", 0.1, -6.0)
			_was_full = water >= MAX_WATER
		elif water < MAX_WATER - 1.0:
			_was_full = false
		if grounded:
			hover_fuel = minf(1.0, hover_fuel + delta * 3.0)
			_hover_t = 0.0
		_blast_t = maxf(0.0, _blast_t - delta)
		if not worn:
			charge = 0.0
			_spool = 0.0
			_anim(p, delta)
			return
		# switch nozzle (edge-triggered)
		var nz: bool = can and InputMap.has_action("nozzle") and Input.is_action_pressed("nozzle")
		if nz and not _noz_prev:
			set_nozzle(NOZZLES[(NOZZLES.find(nozzle) + 1) % NOZZLES.size()])
		_noz_prev = nz
		var ok_state: bool = p.state == "normal" and not p.is_climbing and not p.aiming and not p.telescope and p.riding == null and not p.in_boat
		var hold: bool = can and ok_state and _fire_held()
		if not (hold and nozzle == "rocket") and charge > 0.0:
			charge = maxf(0.0, charge - delta * 3.0)
		if not (hold and nozzle == "turbo"):
			_spool = 0.0
		if hold:
			if water <= 0.5:
				if not _was_empty:
					_was_empty = true
					_say("I'm... empty. Bone dry. Find me some sea!", true)
					Sfx.play("blip", 0.0, -4.0)
				_sputter(p, delta)
			else:
				match nozzle:
					"spray":
						_spray(p, delta)
					"hover":
						_hover(p, delta)
					"rocket":
						_rocket(p, delta)
					"turbo":
						_turbo(p, delta)
		if _blast_t > 0.0:
			_rocket_column(p)
		water = clampf(water, 0.0, MAX_WATER)
		_anim(p, delta)

	## Pick a nozzle (also used by tests / shots). First time each: a tip toast.
	func set_nozzle(n: String) -> void:
		if not n in NOZZLES:
			return
		nozzle = n
		charge = 0.0
		_spool = 0.0
		if worn and not _tipped.has(n):
			_tipped[n] = true
			_say(NOZZLE_TIPS[n], true)

	func _nozzle_pos(p, f: Vector3) -> Vector3:
		var n := _parts.get("Nozzle") as Node3D
		var at: Vector3 = n.global_position if n else p.global_position + Vector3(0, 1.45, 0)
		return at + f * 0.08

	func _jet_tip(side: String) -> Vector3:
		var j := _parts.get("Jet" + side) as Node3D
		if j == null:
			return global_position
		return j.global_transform * Vector3(0, -0.13, 0)

	func _overlap(p, at: Vector3) -> Array:
		_sq.transform = Transform3D(Basis(), at)
		var out: Array = []
		for r in p.get_world_3d().direct_space_state.intersect_shape(_sq, 16):
			if r.collider and r.collider not in out:
				out.append(r.collider)
		return out

	## Cheap ground probe under her (one ray every few frames).
	func _probe_ground(p, delta: float) -> void:
		_ground_t -= delta
		if _ground_t > 0.0:
			return
		_ground_t = 0.05
		var gp: Vector3 = p.global_position
		_rq.from = gp + Vector3.UP * 0.2
		_rq.to = gp - Vector3.UP * 4.0
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(_rq)
		var sea: float = Game.WATER_Y
		if hit.is_empty():
			_ground_hit = gp.y - sea < 4.0
			_ground_y = sea if _ground_hit else gp.y - 4.0
			_ground_n = Vector3.UP
		else:
			var hy: float = (hit.position as Vector3).y
			_ground_hit = true
			_ground_y = maxf(hy, sea)
			_ground_n = hit.normal if hy > sea else Vector3.UP

	# ------------------------------------------------------------------ spray

	func _spray(p, delta: float) -> void:
		active = "spray"
		water -= SPRAY_DRAIN * delta
		var f: Vector3 = p._facing()
		var on_floor: bool = p.is_on_floor()
		# she plants her feet (slow walk) and the jet nudges her back
		var hv := Vector3(p.velocity.x, 0, p.velocity.z)
		if hv.length() > 3.0:
			hv = hv.normalized() * 3.0
		hv -= f * (PUSHBACK if on_floor else 1.6)
		p.velocity.x = hv.x
		p.velocity.z = hv.z
		if not on_floor and p.velocity.y < -3.0:
			p.velocity.y = move_toward(p.velocity.y, -3.0, 20.0 * delta)   # a squirt in the air hangs a touch
		_lean.x = lerpf(_lean.x, -0.1, 0.3)
		# aim: tilting the camera up / down raises / lowers the arc
		var pitch: float = float(Game.rig.pitch) if Game.rig else -0.3
		# (a dead zone round the auto-camera's usual -0.2..-0.35, so only a deliberate tilt aims)
		var tilt := pitch + 0.27
		tilt = signf(tilt) * maxf(0.0, absf(tilt) - 0.09)
		var elev := deg_to_rad(clampf(-3.0 + tilt * 55.0, -18.0, 30.0))
		var v0 := f * cos(elev) * SPRAY_SPEED + Vector3.UP * sin(elev) * SPRAY_SPEED
		var n0 := _nozzle_pos(p, f)
		_trace_t -= delta
		if _trace_t <= 0.0:
			_trace_t = 0.04
			_trace_arc(p, n0, v0)
		# the stream: a ribbon along the arc, droplets riding it, splashes where it lands
		var pts := PackedVector3Array()
		var g := Vector3(0, -STREAM_G, 0)
		for i in 10:
			var t := _t_hit * i / 9.0
			pts.append(n0 + v0 * t + g * (0.5 * t * t))
		fx.strips.append([pts, 0.07, 0.17, DROP_COL, SHEATH_COL])
		var end_y := stream_end.y - 0.15
		for k in 2:
			var jit := Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.8), randf_range(-0.6, 0.6))
			fx.emit(n0, v0 * randf_range(0.92, 1.04) + jit, _t_hit + 0.15, randf_range(0.7, 1.1), end_y)
		if stream_hit:
			for k in 2:
				var sv := _stream_n * randf_range(1.5, 3.0) + Vector3(randf_range(-2.0, 2.0), randf_range(1.0, 3.0), randf_range(-2.0, 2.0)) - v0 * 0.06
				fx.emit(stream_end + _stream_n * 0.1, sv, 0.4, 0.75, end_y - 0.3)
			_pud_t -= delta
			if _pud_t <= 0.0 and _stream_n.y > 0.6 and stream_end.y > Game.WATER_Y + 0.15:
				_pud_t = 0.12
				fx.puddle(stream_end, _stream_n, 0.9)
		_hit_t -= delta
		if _hit_t <= 0.0:
			_hit_t = 0.1
			_soak(p, n0, v0)

	## Follow the stream's arc with a few rays: where does it land?
	func _trace_arc(p, n0: Vector3, v0: Vector3) -> void:
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		var g := Vector3(0, -STREAM_G, 0)
		var prev := n0
		var dt := 0.12
		stream_hit = false
		_stream_col = null
		for i in range(1, 9):
			var t := i * dt
			var pt := n0 + v0 * t + g * (0.5 * t * t)
			_rq.from = prev
			_rq.to = pt
			var hit := space.intersect_ray(_rq)
			if not hit.is_empty():
				var hp: Vector3 = hit.position
				var seg := prev.distance_to(pt)
				_t_hit = (i - 1) * dt + dt * (prev.distance_to(hp) / maxf(seg, 0.001))
				stream_end = hp
				_stream_n = hit.normal
				_stream_col = hit.collider
				stream_hit = true
				return
			if pt.y < Game.WATER_Y:
				var u := (prev.y - Game.WATER_Y) / maxf(prev.y - pt.y, 0.001)
				_t_hit = (i - 1) * dt + dt * u
				stream_end = prev.lerp(pt, u)
				_stream_n = Vector3.UP
				stream_hit = true
				return
			prev = pt
		_t_hit = 8 * dt
		stream_end = prev

	## What the water touches: things with on_water(), a shove for enemies,
	## fires go out, lava crusts over, wet grass sprouts flowers.
	func _soak(p, n0: Vector3, v0: Vector3) -> void:
		var now := Game.now()
		var seen := {}
		var g := Vector3(0, -STREAM_G, 0)
		var samples: Array = []
		for k in 4:
			var t := _t_hit * (0.2 + 0.8 * k / 3.0)
			samples.append(n0 + v0 * t + g * (0.5 * t * t))
		for s in samples:
			for c in _overlap(p, (s as Vector3) + Vector3(0, -0.45, 0)):
				if c == p or seen.has(c):
					continue
				seen[c] = true
				var id: int = c.get_instance_id()
				if now - float(_hit_cd.get(id, -10.0)) < 0.45:
					continue
				_hit_cd[id] = now
				if c.has_method("on_water"):
					c.on_water(p)
				elif c.is_in_group("enemy") and c.has_method("on_hit"):
					c.on_hit(0, p.global_position, "roll")    # a soaking shove, no damage
		if _hit_cd.size() > 64:
			_hit_cd.clear()
		for n in get_tree().get_nodes_in_group("douse_fire"):
			if not (n is Node3D) or not (n as Node3D).is_visible_in_tree() or n.has_meta("doused"):
				continue
			var fp: Vector3 = (n as Node3D).global_position
			for s in samples + [n0.lerp(samples[0], 0.5)]:
				var d: Vector3 = fp - (s as Vector3)
				if Vector2(d.x, d.z).length() < 1.8 and d.y > -3.0 and d.y < 1.5:
					_douse(n)
					break
		if not stream_hit or _stream_col == null or not is_instance_valid(_stream_col):
			return
		var col: Node = _stream_col as Node
		if col.is_in_group("frostable_lava"):
			# a brief steaming crust (no chaining: not while standing on one)
			var gp: Vector3 = p.global_position
			_rq.from = gp + Vector3.UP * 0.3
			_rq.to = gp - Vector3.UP * 1.0
			var under: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(_rq)
			var on_crust: bool = not under.is_empty() and under.collider != null and (under.collider as Node).is_in_group("spout_crust")
			if not on_crust:
				_crust(col, stream_end)
			else:
				Fx_.dust(stream_end, 3, Color("f4f4f4"), 0.5)
		elif _stream_n.y > 0.8 and stream_end.y > Game.WATER_Y + 0.3 and _is_terrain(col) and randf() < 0.22:
			_bloom(stream_end)

	func _is_terrain(col: Node) -> bool:
		if not (col is StaticBody3D):
			return false
		for c in col.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial:
				return true
		return false

	func _douse(n: Node3D) -> void:
		n.set_meta("doused", true)
		var hidden: Array = [n]
		n.visible = false
		var par := n.get_parent()
		var cands: Array = n.find_children("*", "OmniLight3D", true, false)
		if par != null:
			for c in par.get_children():
				if c is OmniLight3D and (c as Node3D).global_position.distance_to(n.global_position) < 2.5:
					cands.append(c)
		for l in cands:
			if (l as Node3D).visible:
				(l as Node3D).visible = false
				hidden.append(l)
		Fx_.dust(n.global_position + Vector3.UP * 0.4, 8, Color("eeeeee"), 0.6)
		Sfx.play("splash", 0.1, -2.0)
		_say("Psssh! Fire's out. I'm a hero. A soggy hero.")
		# it smoulders back to life after a while
		# (weakref: the torch may be freed before then; a captured freed Object
		# makes the lambda log "Lambda capture at index 1 was freed")
		var wn: WeakRef = weakref(n)
		get_tree().create_timer(12.0).timeout.connect(func() -> void:
			for h in hidden:
				if is_instance_valid(h):
					(h as Node3D).visible = true
			var nn = wn.get_ref()
			if nn != null:
				(nn as Node).remove_meta("doused"))

	func _crust(pool: Node, pos: Vector3) -> void:
		var crusts := get_tree().get_nodes_in_group("spout_crust")
		for c in crusts:
			var cp: Vector3 = (c as Node3D).global_position
			if Vector2(cp.x - pos.x, cp.z - pos.z).length() < 1.4:
				c.life = maxf(c.life, 1.2)
				return
		if crusts.size() >= 3:
			return
		var cr := Crust.new()
		pool.add_child(cr)
		var lp: Vector3 = (pool as Node3D).to_local(pos)
		cr.position = Vector3(lp.x, 0.0, lp.z)
		Fx_.dust(pos + Vector3.UP * 0.3, 6, Color("f4f4f4"), 0.6)
		Sfx.play("splash", 0.1, -3.0)
		_say("HSSSS! It's crusting! Quick, it won't last!")

	func _bloom(pos: Vector3) -> void:
		var bl := get_tree().get_nodes_in_group("spout_bloom")
		if bl.size() >= 16:
			return
		for b in bl:
			if (b as Node3D).global_position.distance_to(pos) < 0.9:
				return
		var r := get_tree().current_scene
		if r == null:
			return
		var fl := Bloom.new()
		r.add_child(fl)
		fl.global_position = pos

	# ------------------------------------------------------------------ hover

	func _hover(p, delta: float) -> void:
		if hover_fuel <= 0.0:
			if _last_active == "hover":
				Sfx.play("blip", 0.05, -6.0)
				_say("Out of puff! Land so I can catch my breath!")
			_sputter(p, delta)
			return
		if _last_active != "hover":
			if p.has_signal("move_performed"):
				p.move_performed.emit("hover")
		active = "hover"
		water -= HOVER_DRAIN * delta
		hover_fuel = maxf(0.0, hover_fuel - delta / HOVER_TIME)
		_hover_t += delta
		p.air_move = ""
		p.air_time = 0.0
		if p.is_on_floor():
			p.velocity.y = maxf(p.velocity.y, 5.0)       # lift off
		else:
			# classic hover: catch her, a little lift, then a slow floaty sink
			var target := lerpf(HOVER_RISE, HOVER_SINK, clampf(_hover_t / 1.4, 0.0, 1.0))
			if hover_fuel < 0.15:
				target = lerpf(-3.0, target, hover_fuel / 0.15)   # sputtering out
			p.velocity.y = move_toward(p.velocity.y, target, 50.0 * delta)
		# gentle steering: capped, smoothed air drift with the stick
		var dir := _input_dir(p)
		var hv := Vector3(p.velocity.x, 0, p.velocity.z)
		if hv.length() > HOVER_SPEED:
			hv = hv.normalized() * move_toward(hv.length(), HOVER_SPEED, 12.0 * delta)
		hv = hv.move_toward(dir * HOVER_SPEED, 9.0 * delta)
		p.velocity.x = hv.x
		p.velocity.z = hv.z
		# lean into the drift (forward / sideways, relative to her facing)
		var f: Vector3 = p._facing()
		var rt := Vector3(f.z, 0, -f.x)
		_lean = Vector2(clampf(hv.dot(f) / HOVER_SPEED, -1.0, 1.0) * 0.22, clampf(hv.dot(rt) / HOVER_SPEED, -1.0, 1.0) * 0.2)
		# twin jets down to the ground
		_probe_ground(p, delta)
		_jets_down(p, 3.2, 0.045, 0.11)

	## Twin downward jets from the pods, splashing where they meet the ground.
	func _jets_down(p, reach: float, w0: float, w1: float) -> void:
		var t := Game.now()
		for side in ["L", "R"]:
			var a := _jet_tip(side)
			var low := maxf(_ground_y, a.y - reach)
			var hit := _ground_hit and _ground_y > a.y - reach
			var sway := Vector3(sin(t * 23.0 + (0.0 if side == "L" else 2.0)), 0, cos(t * 19.0)) * 0.06
			var f: Vector3 = p._facing()
			var rt := Vector3(f.z, 0, -f.x)
			var out := _splay(f, signf((a - p.global_position).dot(rt) + 0.0001))    # the pods splay: two clear jets
			var b: Vector3 = Vector3(a.x, low, a.z) + sway + out * clampf((a.y - low) / reach, 0.3, 1.0)
			var pts := PackedVector3Array([a, a.lerp(b, 0.35), a.lerp(b, 0.7), b])
			fx.strips.append([pts, w0, w1, DROP_COL, SHEATH_COL])
			fx.emit(a, (b - a).normalized() * 11.0 + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), 0.4, 0.8, low)
			if hit and randf() < 0.7:
				var o := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
				fx.emit(b + Vector3.UP * 0.1, o * randf_range(2.0, 3.5) + Vector3.UP * randf_range(1.5, 3.0), 0.4, 0.7, low - 0.2)
		if _ground_hit and _ground_n.y > 0.6 and _ground_y > Game.WATER_Y + 0.15 and p.global_position.y - _ground_y < reach:
			_pud_t -= get_physics_process_delta_time()
			if _pud_t <= 0.0:
				_pud_t = 0.25
				fx.puddle(Vector3(p.global_position.x, _ground_y, p.global_position.z), _ground_n, 1.0)

	## Which way a hover jet leans (s = -1 left pod, +1 right pod; f = facing).
	## Sideways seen from the front or back; the closer the camera gets to
	## side-on, the more one leans forward and the other back, so there are two
	## jets on screen from every side (the sign flip at side-on is hidden: there
	## the two pods line up).
	func _splay(f: Vector3, s: float) -> Vector3:
		var rt := Vector3(f.z, 0, -f.x)
		var fore := 0.0
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var across := cam.global_basis.x.dot(rt)
			fore = (1.0 - absf(across)) * (1.0 if across * cam.global_basis.x.dot(f) >= 0.0 else -1.0)
		return (rt + f * fore) * (0.45 * s)

	## Empty tank / out of puff: a sad little dribble.
	func _sputter(p, delta: float) -> void:
		_sputter_t -= delta
		if _sputter_t > 0.0:
			return
		_sputter_t = 0.12
		var a := _jet_tip("L" if randf() < 0.5 else "R")
		fx.emit(a, Vector3(randf_range(-0.5, 0.5), -1.0, randf_range(-0.5, 0.5)), 0.5, 0.6, p.global_position.y - 0.2)

	# ------------------------------------------------------------------ rocket

	func _rocket(p, delta: float) -> void:
		active = "rocket"
		if water < ROCKET_COST:
			if Game.now() - _chat_t > 3.0:
				_say("Not enough water for a rocket! I need at least a quarter tank.", true)
			_sputter(p, delta)
			return
		charge += delta
		# brace: she slows down while it builds pressure
		p.velocity.x *= exp(-8.0 * delta)
		p.velocity.z *= exp(-8.0 * delta)
		if p.velocity.y < 0.0 and not p.is_on_floor():
			p.velocity.y *= exp(-6.0 * delta)
		_lean = Vector2(0.12 * minf(1.0, charge / ROCKET_CHARGE), 0.0)
		# pressure mist from the pods
		if Engine.get_physics_frames() % 3 == 0:
			var a := _jet_tip("L" if randf() < 0.5 else "R")
			fx.emit(a, Vector3(randf_range(-1.5, 1.5), randf_range(-2.0, 0.5), randf_range(-1.5, 1.5)) * (0.5 + charge), 0.3, 0.5)
		if charge >= ROCKET_CHARGE:
			charge = 0.0
			water -= ROCKET_COST
			p.velocity.y = ROCKET_V
			if p.has_signal("move_performed"):
				p.move_performed.emit("rocket")
			p.air_move = ""
			p.jump_chain = 0
			p.coyote = 0.0
			_blast_t = 0.35
			Game.rumble(0.8, 1.0, 0.3)
			Sfx.play("splash", 0.05, 2.0)
			Sfx.play("jump", 0.05, -4.0)
			if p.has_method("_move_sfx"):
				p._move_sfx("spout_rocket", "roll", -6.0)
			var gp: Vector3 = p.global_position
			for i in 24:
				var a := TAU * i / 24.0
				fx.emit(gp + Vector3(0, 0.3, 0), Vector3(cos(a) * 6.0, randf_range(1.0, 3.5), sin(a) * 6.0), 0.55, 1.1, gp.y - 0.3)
			_probe_ground(p, 1.0)
			if _ground_hit and _ground_n.y > 0.6 and _ground_y > Game.WATER_Y + 0.15:
				fx.puddle(Vector3(gp.x, _ground_y, gp.z), _ground_n, 1.4)
			preload("res://scripts/fx.gd").splash(gp)

	## Right after a rocket: a thick water column below her.
	func _rocket_column(p) -> void:
		var a := (_jet_tip("L") + _jet_tip("R")) * 0.5
		var k := _blast_t / 0.35
		var b := a - Vector3.UP * (2.0 + (1.0 - k) * 6.0)
		fx.strips.append([PackedVector3Array([a, a.lerp(b, 0.5), b]), 0.12 * k + 0.05, 0.4 * k + 0.1, DROP_COL, SHEATH_COL])
		for i in 2:
			fx.emit(a, Vector3(randf_range(-1.2, 1.2), -14.0, randf_range(-1.2, 1.2)), 0.45, 1.2)

	# ------------------------------------------------------------------ turbo

	func _turbo(p, delta: float) -> void:
		active = "turbo"
		water -= TURBO_DRAIN * delta
		var dir := _input_dir(p)
		if _last_active != "turbo" or _spool == 0.0:
			_turbo_dir = p._facing()
		_spool += delta
		var spun := clampf(_spool / TURBO_SPOOL, 0.0, 1.0)
		if dir.length() > 0.2:
			var want := dir.normalized()
			if spun < 1.0:
				_turbo_dir = want                    # aim freely while it spins up
			else:
				var ang := _turbo_dir.signed_angle_to(want, Vector3.UP)
				_turbo_dir = _turbo_dir.rotated(Vector3.UP, clampf(ang, -TURBO_TURN * delta, TURBO_TURN * delta))
		var sp := lerpf(9.0, TURBO_SPEED, spun)
		p.velocity.x = _turbo_dir.x * sp
		p.velocity.z = _turbo_dir.z * sp
		p.model.rotation.y = atan2(_turbo_dir.x, _turbo_dir.z)
		p.air_move = ""
		_lean = Vector2(0.35 * spun, 0.0)
		# skim the sea: hold her on the surface (and pop her out of a swim)
		var gp: Vector3 = p.global_position
		var sea_y: float = OceanS.height_at(gp.x, gp.z)
		var on_sea := false
		if not p.is_on_floor() and gp.y < sea_y + 0.4:
			p.velocity.y = (sea_y + 0.08 - gp.y) * 14.0
			p.swimming = false
			p.air_time = 0.0
			p.coyote = 0.12
			on_sea = true
		# bump things out of the way
		_hit_t -= delta
		if _hit_t <= 0.0 and spun >= 1.0:
			_hit_t = 0.1
			var now := Game.now()
			for c in _overlap(p, gp + Vector3(0, 0.8, 0) + _turbo_dir * 1.3):
				if c == p:
					continue
				var id: int = c.get_instance_id()
				if now - float(_hit_cd.get(id, -10.0)) < 0.45:
					continue
				_hit_cd[id] = now
				if c.has_method("on_water"):
					c.on_water(p)
				elif c.is_in_group("enemy") and c.has_method("on_hit"):
					c.on_hit(0, gp, "roll")
		# twin jets blasting backwards + a wake
		for side in ["L", "R"]:
			var a := _jet_tip(side)
			var b := a - _turbo_dir * (0.6 + 1.0 * spun) + Vector3(0, -0.25, 0)
			fx.strips.append([PackedVector3Array([a, a.lerp(b, 0.5), b]), 0.05, 0.13 + 0.05 * spun, DROP_COL, SHEATH_COL])
			fx.emit(b, -_turbo_dir * 5.0 + Vector3(randf_range(-1, 1), randf_range(0.5, 2.5), randf_range(-1, 1)), 0.4, 0.8, sea_y - 0.2)
		if on_sea and spun >= 1.0:
			var rt := Vector3(_turbo_dir.z, 0, -_turbo_dir.x)
			for sx in [-1.0, 1.0]:
				fx.emit(Vector3(gp.x, sea_y + 0.1, gp.z), rt * (sx * randf_range(2.0, 4.0)) + Vector3.UP * randf_range(2.0, 4.0) - _turbo_dir * 2.0, 0.5, 0.9, sea_y - 0.2)

	# ------------------------------------------------------------------ coop helpers

	## coop_helper.gd: show a helper's (bottomless) nozzle with the same pooled
	## effects. `pack` = their worn pack's transform, `f` = their facing.
	func helper_fx(h: Node3D, nz: String, pack: Transform3D, f: Vector3) -> void:
		var id := h.get_instance_id()
		var at := pack.origin
		var out: Array = []          # this helper's strips
		match nz:
			"spray":
				var v0 := f * SPRAY_SPEED * 0.8
				var n0 := pack * Model.NOZZLE_AT + f * 0.08
				var pts := PackedVector3Array()
				for i in 6:
					var t := 0.07 * i
					pts.append(n0 + v0 * t + Vector3(0, -STREAM_G * 0.5 * t * t, 0))
				out.append([pts, 0.04, 0.1, DROP_COL, SHEATH_COL])
				fx.emit(n0, v0 + Vector3(randf_range(-0.5, 0.5), randf_range(0, 1), randf_range(-0.5, 0.5)), 0.4, 0.7, at.y - 1.2)
			"turbo":
				for s in [-1.0, 1.0]:
					var a := pack * Vector3(Model.JET_X * s, Model.JET_Y, -Model.JET_TIP)      # pods swung back
					out.append([PackedVector3Array([a, a - f * 1.2 + Vector3(0, -0.25, 0)]), 0.035, 0.08, DROP_COL, SHEATH_COL])
			_:
				for s in [-1.0, 1.0]:
					var a := pack * Vector3(Model.JET_X * s, Model.JET_Y - Model.JET_TIP, 0)
					var b := a + Vector3(0, -1.8, 0) + _splay(f, s) * 0.6
					out.append([PackedVector3Array([a, a.lerp(b, 0.5), b]), 0.035, 0.08, DROP_COL, SHEATH_COL])
					if Engine.get_physics_frames() % 4 == (0 if s < 0.0 else 2):
						fx.emit(a, (b - a).normalized() * 9.0 + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 0.3, 0.6)
		_helper_strips[id] = [out, Time.get_ticks_msec()]

	# ------------------------------------------------------------------ look

	func _anim(p, delta: float) -> void:
		var sm := _parts.get("SpoutModel") as Node3D
		if sm == null or not worn:
			return
		var t := Game.now()
		# nervous jiggle, a big shiver while charging, blinking eyes
		sm.position = Vector3(0, sin(t * 5.0) * 0.01, 0)
		if charge > 0.0:
			sm.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.02 * charge
		_blink -= delta
		var eyes := _parts.get("Eyes") as Node3D
		if eyes:
			eyes.scale.y = 0.15 if _blink < 0.12 else 1.0
			if _blink <= 0.0:
				_blink = randf_range(1.8, 4.0)
		var bulb := _parts.get("Bulb") as Node3D
		if bulb:
			bulb.visible = water > low_water or int(t * 6.0) % 2 == 0
		# water window
		var lvl := water / MAX_WATER
		if absf(lvl - _fill_shown) > 0.004:
			_fill_shown = lvl
			Model.set_fill(model, lvl)
		# pressure needle: rocket charge, hover puff, else the tank
		var nk := lvl
		if charge > 0.0:
			nk = charge / ROCKET_CHARGE
		elif nozzle == "hover":
			nk = hover_fuel
		_needle = lerpf(_needle, nk, 1.0 - exp(-10.0 * delta))
		var nd := _parts.get("Dial/Needle") as Node3D
		if nd:
			nd.rotation.y = PI * (0.15 + 0.7 * _needle)
		# pump plunger bobs while the water flows
		var pl := _parts.get("Plunger") as Node3D
		if pl:
			pl.position.y = _plunger_y + (sin(t * 22.0) * 0.022 if active != "" else 0.0)
		# jet pods: down for hover / rocket, swung back for turbo, splayed while hovering
		var ja := PI * 0.5 if nozzle == "turbo" else 0.0
		var js := 0.22 if active == "hover" else 0.0
		_jet_ang = lerpf(_jet_ang, ja, 1.0 - exp(-12.0 * delta))
		_jet_spread = lerpf(_jet_spread, js, 1.0 - exp(-12.0 * delta))
		for side in ["L", "R"]:
			var j := _parts.get("Jet" + side) as Node3D
			if j:
				j.rotation = Vector3(_jet_ang, 0, _jet_spread * (-1.0 if side == "L" else 1.0))
				var big := 1.35 if nozzle == "rocket" else 1.0
				j.scale = j.scale.lerp(Vector3.ONE * big, 1.0 - exp(-10.0 * delta))
		if _tip_shown != nozzle:
			_tip_shown = nozzle
			Model.set_tip(model, nozzle)
