extends RefCounted
## Spout: a cheerful, slightly nervous robot water tank that rides on Wren's
## back. Built and lent by Pell the tinkerer, whose Pump Shed sits on
## Gullhaven's north-east grass (home_island.gd calls build()).
##
## Equip Spout in the item slot. Hold {spout} (Q / R1) to use the current nozzle, press
## {nozzle} to switch:  Spray (squirt: knocks enemies back, spins pinwheels,
## calls on_water() on anything that has it), Hover (thrust in the air),
## Rocket (hold to charge, blasts straight up), Turbo (fast dash on land,
## skims across the sea). Wade or swim in the sea to refill.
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


## Spout himself: a little teal barrel with a porthole face, brass bands,
## a stubby spray nozzle over the shoulder and twin hover jets underneath.
static func make_model(root: Node3D) -> Node3D:
	return Look.make(root)


class Look:
	## Uses char_models.gd's spout(root) when the model agent provides one
	## (it should return a Node3D named "SpoutModel", optionally with "Eyes",
	## "Bulb" and "Nozzle" children); otherwise the built-in look below.
	static func make(root: Node3D) -> Node3D:
		var cm: GDScript = load("res://scripts/char_models.gd")
		for md in cm.get_script_method_list():
			if str(md.get("name", "")) == "spout":
				var n = cm.call("spout", root)
				if n is Node3D:
					if (n as Node3D).get_parent() == null:
						root.add_child(n)
					(n as Node3D).name = "SpoutModel"
					return n
				break
		return _make(root)

	static func _make(root: Node3D) -> Node3D:
		# Spout's look lives in char_models.gd (model agent); same node contract
		return preload("res://scripts/char_models.gd").spout(root)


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
		var c: Color = cols[randi() % cols.size()]
		Toon.cyl(self, 0.025, 0.03, 0.4, Color("46963a"), Vector3(0, 0.2, 0), Vector3.ZERO, false, 5)
		Toon.box(self, Vector3(0.18, 0.02, 0.08), Color("54a83c"), Vector3(0.08, 0.15, 0), Vector3(0, 0, 25), false)
		for i in 5:
			var a := i * TAU / 5.0
			Toon.ball(self, 0.08, c, Vector3(cos(a) * 0.1, 0.42, sin(a) * 0.1), Vector3(1, 0.4, 1), false)
		var mid := Color("ff8a2a") if c == Color("ffd23f") else Color("ffd23f")
		Toon.ball(self, 0.06, mid, Vector3(0, 0.44, 0), Vector3.ONE, false)
		rotation.y = randf() * TAU
		scale = Vector3.ONE * 0.05
		create_tween().tween_property(self, "scale", Vector3.ONE * randf_range(0.9, 1.3), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		life -= delta
		if life < 1.0:
			scale = Vector3.ONE * maxf(life, 0.01)
		if life <= 0.0:
			queue_free()


class Drop extends MeshInstance3D:
	var vel := Vector3.ZERO
	var life := 0.6

	func _process(delta: float) -> void:
		life -= delta
		vel.y -= 18.0 * delta
		global_position += vel * delta
		scale = Vector3.ONE * clampf(life * 2.0, 0.2, 1.0)
		if life <= 0.0 or global_position.y < Game.WATER_Y - 0.5:
			queue_free()


## Spout's water meter, drawn in the HUD's chunky style (pill + tank icon).
## Sits above the wind compass / sail gauge in the bottom-left corner.
class Meter extends Control:
	var pack
	var shown := -1.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS   # keeps hiding while the tree is paused

	func _process(_d: float) -> void:
		# own CanvasLayer: hide under the pause menu / title / map like the HUD does
		var h = Game.hud
		var menus: bool = get_tree().paused or (h != null and (h.title_open or h.menu_open or h.map_open))
		var cl := get_parent() as CanvasLayer
		if cl != null:
			cl.visible = not menus

	func _draw() -> void:
		if pack == null:
			return
		var k: float = clampf(pack.water / MAX_WATER, 0.0, 1.0)
		shown = k if shown < 0.0 else lerpf(shown, k, 0.35)
		var w := 210.0
		var h := 18.0
		var x0 := 50.0
		var low := k <= 0.2
		# backing pill
		var sb := UI.panel(Color(0.05, 0.06, 0.16, 0.78), Color(UI.INK, 0.9), 22, 3, 0)
		sb.shadow_size = 0
		draw_style_box(sb, Rect2(Vector2(0, -4), Vector2(x0 + w + 16.0, 44.0)))
		# tank icon
		var c := Vector2(24, 18)
		draw_circle(c, 15.0, UI.INK)
		draw_circle(c, 12.0, Color("3fb8b0"))
		draw_rect(Rect2(c + Vector2(-5, -12 + 24 * (1.0 - shown)), Vector2(10, 24 * shown)).intersection(Rect2(c - Vector2(5, 12), Vector2(10, 24))), Color("5fd3ff"))
		draw_arc(c, 12.0, 0, TAU, 24, Color(1, 1, 1, 0.35), 2.0, true)
		# nozzle name
		var f := UI.font()
		UI.draw_text(self, f, Vector2(x0, 10), "SPOUT  " + str(NOZZLE_NAMES[pack.nozzle]).to_upper(), 14, UI.SKY, 4)
		# bar
		var r := Rect2(Vector2(x0, 16), Vector2(w, h))
		draw_rect(r.grow(3.0), UI.INK)
		draw_rect(r, Color(0.12, 0.2, 0.3))
		var col := Color("5fd3ff")
		if low:
			col = Color("ff8a5a") if int(Game.now() * 5.0) % 2 == 0 else Color("ffb08a")
		draw_rect(Rect2(r.position, Vector2(w * shown, h)), col)
		draw_rect(Rect2(r.position, Vector2(w * shown, h * 0.35)), Color(1, 1, 1, 0.28))
		for i in range(1, 4):
			var tx := r.position.x + w * i / 4.0
			draw_line(Vector2(tx, r.position.y), Vector2(tx, r.end.y), Color(UI.INK, 0.6), 2.0)
		if pack.charge > 0.0:
			var ck := clampf(pack.charge / Pack.ROCKET_CHARGE, 0.0, 1.0)
			draw_rect(Rect2(Vector2(x0, r.end.y + 4.0), Vector2(w, 5)), Color(UI.INK, 0.8))
			draw_rect(Rect2(Vector2(x0, r.end.y + 4.0), Vector2(w * ck, 5)), UI.GOLD)


class Pack extends Node3D:
	const SPRAY_DRAIN := 9.0
	const HOVER_DRAIN := 20.0
	const TURBO_DRAIN := 7.0
	const ROCKET_COST := 25.0
	const ROCKET_CHARGE := 0.85
	const ROCKET_V := 25.0
	const TURBO_SPEED := 17.0
	const REFILL := 45.0

	var water := MAX_WATER
	var nozzle := "spray"
	var charge := 0.0
	var worn := false
	var active := ""            # nozzle in use this frame ("" = idle), read by tests
	var model: Node3D
	var anchor: Node3D
	var meter: Meter
	var layer: CanvasLayer
	var _noz_prev := false
	var _drop_t := 0.0
	var _hit_t := 0.0
	var _chat_t := 0.0
	var _was_full := true
	var _was_empty := false
	var _blink := 2.0
	var _drop_mesh: SphereMesh
	var _drop_mat: StandardMaterial3D
	var _hit_cd := {}
	var _last_active := ""
	var _drive_ms := 0
	var _save_t := 0.0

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
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.13
		_drop_mesh.height = 0.26
		_drop_mesh.radial_segments = 6
		_drop_mesh.rings = 3
		_drop_mat = StandardMaterial3D.new()
		_drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_drop_mat.albedo_color = Color(0.7, 0.92, 1.0, 0.85)
		_drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		layer = CanvasLayer.new()
		layer.layer = 5
		add_child(layer)
		meter = Meter.new()
		meter.pack = self
		layer.add_child(meter)
		# the water level rides along in the save (flags dict, as a number)
		water = clampf(float(Game.flags.get("spout_water", MAX_WATER)), 0.0, MAX_WATER)

	func _process(delta: float) -> void:
		# not driven this frame (boat, horse, cutscene teleport): go quiet
		if Time.get_ticks_msec() - _drive_ms > 120:
			active = ""
			charge = 0.0
			meter.visible = false
		_save_t -= delta
		if _save_t <= 0.0:
			_save_t = 1.0
			Game.flags["spout_water"] = snappedf(water, 0.1)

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

	## Called by player.gd every physics frame, after her own movement and
	## before move_and_slide.
	func drive(p, delta: float, can: bool) -> void:
		_drive_ms = Time.get_ticks_msec()
		worn = Game.slot_item == "spout" and Game.has("spout")
		model.visible = worn
		_last_active = active
		active = ""
		var vs := get_viewport().get_visible_rect().size
		meter.position = Vector2(22, vs.y - 262)   # above the HUD's wind compass / sail gauge
		meter.visible = worn and Game.can_act()
		meter.queue_redraw()
		_anim(delta)
		# refill in the sea
		if _in_sea(p):
			if water < MAX_WATER:
				water = minf(MAX_WATER, water + REFILL * delta)
				_was_empty = false
				if water >= MAX_WATER and not _was_full and worn:
					_say("Glug glug... FULL! I feel so heavy. So powerful.", true)
					Sfx.play("splash", 0.1, -6.0)
			_was_full = water >= MAX_WATER
		elif water < MAX_WATER - 1.0:
			_was_full = false
		if not worn:
			charge = 0.0
			return
		# switch nozzle
		var nz: bool = can and InputMap.has_action("nozzle") and Input.is_action_pressed("nozzle")
		if nz and not _noz_prev:
			nozzle = NOZZLES[(NOZZLES.find(nozzle) + 1) % NOZZLES.size()]
			charge = 0.0
			var tips := {"spray": "SPRAY nozzle! Squirt things. Politely.", "hover": "HOVER nozzle! Hold {spout} in the air. Please don't drop me.",
				"rocket": "ROCKET nozzle! Hold {spout} to charge... oh no, oh no, oh YES.", "turbo": "TURBO nozzle! Hold {spout} to zoom. Even over the sea!"}
			_say(tips[nozzle], true)
		_noz_prev = nz
		var ok_state: bool = p.state == "normal" and not p.is_climbing and not p.aiming and not p.telescope and p.riding == null and not p.in_boat
		var hold: bool = can and ok_state and (Input.is_action_pressed("item") or (InputMap.has_action("spout") and Input.is_action_pressed("spout")))
		if not hold:
			if charge > 0.0 and nozzle == "rocket":
				charge = maxf(0.0, charge - delta * 3.0)
			return
		if water <= 0.5:
			if not _was_empty:
				_was_empty = true
				_say("I'm... empty. Bone dry. Find me some sea!", true)
				Sfx.play("blip", 0.0, -4.0)
			return
		match nozzle:
			"spray":
				_spray(p, delta)
			"hover":
				_hover(p, delta)
			"rocket":
				_rocket(p, delta)
			"turbo":
				_turbo(p, delta)
		water = maxf(0.0, water)

	func _nozzle_pos() -> Vector3:
		var n := model.get_node_or_null("SpoutModel/Nozzle") as Node3D
		return n.global_position if n else global_position + Vector3(0, 1.4, 0)

	func _emit(from: Vector3, vel: Vector3, life: float = 0.6) -> void:
		var r := get_tree().current_scene
		if r == null:
			return
		var d := Drop.new()
		d.mesh = _drop_mesh
		d.material_override = _drop_mat
		d.vel = vel
		d.life = life
		r.add_child(d)
		d.global_position = from

	func _spray(p, delta: float) -> void:
		active = "spray"
		water -= SPRAY_DRAIN * delta
		var f: Vector3 = p._facing()
		# she plants her feet while squirting
		var hv := Vector3(p.velocity.x, 0, p.velocity.z)
		if hv.length() > 3.0:
			hv = hv.normalized() * 3.0
			p.velocity.x = hv.x
			p.velocity.z = hv.z
		_drop_t -= delta
		if _drop_t <= 0.0:
			_drop_t = 0.016
			for k in 2:
				var jit := Vector3(randf_range(-0.5, 0.5), randf_range(0.8, 1.8), randf_range(-0.5, 0.5))
				_emit(_nozzle_pos() + f * 0.3, f * randf_range(13.0, 16.0) + jit, 0.5)
		_hit_t -= delta
		if _hit_t > 0.0:
			return
		_hit_t = 0.1
		_soak_world(p, f)
		var now := Game.now()
		var seen := {}
		for k in 4:
			var at: Vector3 = p.global_position + Vector3(0, 1.0 - k * 0.1, 0) + f * (1.5 + k * 1.6)
			for c in p._overlap(at, 0.9):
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
					# a soaking shove, no damage
					c.on_hit(0, p.global_position, "roll")
		if _hit_cd.size() > 64:
			_hit_cd.clear()

	## Fires go out, lava crusts over for a moment, and wet ground sprouts flowers.
	func _soak_world(p, f: Vector3) -> void:
		var gp: Vector3 = p.global_position
		for n in get_tree().get_nodes_in_group("douse_fire"):
			if not (n is Node3D) or not (n as Node3D).is_visible_in_tree() or n.has_meta("doused"):
				continue
			var rel: Vector3 = (n as Node3D).global_position - gp
			var along := rel.dot(f)
			var off := rel - f * along
			if along > 0.3 and along < 7.5 and Vector2(off.x, off.z).length() < 1.8 and absf(rel.y) < 3.5:
				_douse(n)
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		var stand := PhysicsRayQueryParameters3D.create(gp + Vector3.UP * 0.3, gp - Vector3.UP * 1.0, 1)
		stand.exclude = [p.get_rid()]
		var under := space.intersect_ray(stand)
		var on_crust: bool = not under.is_empty() and under.collider != null and (under.collider as Node).is_in_group("spout_crust")
		for k in [1, 2, 3]:
			var at: Vector3 = gp + Vector3(0, 1.4, 0) + f * (1.5 + k * 1.6)
			var q := PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 7, 0), 1 | 32)
			q.exclude = [p.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty() or hit.collider == null:
				continue
			var col: Node = hit.collider
			if col.is_in_group("frostable_lava"):
				# a brief steaming crust (no chaining: not while standing on one)
				if not on_crust:
					_crust(col, hit.position)
				else:
					Fx_.dust(hit.position, 3, Color("f4f4f4"), 0.5)
				break
			if hit.normal.y > 0.8 and hit.position.y > Game.WATER_Y + 0.3 and _is_terrain(col) and randf() < 0.22:
				_bloom(hit.position)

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

	func _hover(p, delta: float) -> void:
		if _last_active != "hover" and p.has_signal("move_performed"):
			p.move_performed.emit("hover")
		active = "hover"
		water -= HOVER_DRAIN * delta
		p.air_move = ""
		if p.is_on_floor():
			p.velocity.y = maxf(p.velocity.y, 4.0)
		else:
			p.velocity.y = move_toward(p.velocity.y, 1.2, 60.0 * delta)
		p.air_time = 0.0
		_drop_t -= delta
		if _drop_t <= 0.0:
			_drop_t = 0.025
			for x in [-0.09, 0.09]:
				var base: Vector3 = model.global_transform * Vector3(x, -0.35, 0)
				_emit(base, Vector3(randf_range(-0.8, 0.8), -9.0, randf_range(-0.8, 0.8)), 0.4)

	func _rocket(p, delta: float) -> void:
		active = "rocket"
		if water < ROCKET_COST:
			if Game.now() - _chat_t > 3.0:
				_say("Not enough water for a rocket! I need at least a quarter tank.", true)
			return
		charge += delta
		# brace: she slows down while it builds pressure
		p.velocity.x *= exp(-8.0 * delta)
		p.velocity.z *= exp(-8.0 * delta)
		if p.velocity.y < 0.0 and not p.is_on_floor():
			p.velocity.y *= exp(-6.0 * delta)
		if charge >= ROCKET_CHARGE:
			charge = 0.0
			water -= ROCKET_COST
			p.velocity.y = ROCKET_V
			if p.has_signal("move_performed"):
				p.move_performed.emit("rocket")
			p.air_move = ""
			p.jump_chain = 0
			p.coyote = 0.0
			Game.rumble(0.8, 1.0, 0.3)
			Sfx.play("splash", 0.05, 2.0)
			Sfx.play("jump", 0.05, -4.0)
			if p.has_method("_move_sfx"):
				p._move_sfx("spout_rocket", "roll", -6.0)
			for i in 26:
				var a := TAU * i / 26.0
				_emit(p.global_position + Vector3(0, 0.6, 0), Vector3(cos(a) * 5.0, -6.0 - randf() * 4.0, sin(a) * 5.0), 0.6)
			preload("res://scripts/fx.gd").splash(p.global_position)

	func _turbo(p, delta: float) -> void:
		active = "turbo"
		water -= TURBO_DRAIN * delta
		var f: Vector3 = p._facing()
		p.velocity.x = f.x * TURBO_SPEED
		p.velocity.z = f.z * TURBO_SPEED
		p.air_move = ""
		# skim the sea: hold her on the surface (and pop her out of a swim)
		var gp: Vector3 = p.global_position
		# (ocean.gd: the surface rides the swell, so she skims over it)
		var sea_y: float = preload("res://scripts/ocean.gd").height_at(gp.x, gp.z)
		if not p.is_on_floor() and gp.y < sea_y + 0.4:
			p.velocity.y = (sea_y + 0.08 - gp.y) * 14.0
			p.swimming = false
			p.air_time = 0.0
			p.coyote = 0.12
		_drop_t -= delta
		if _drop_t <= 0.0:
			_drop_t = 0.03
			var back: Vector3 = model.global_transform * Vector3(0, -0.3, -0.2)
			_emit(back, -f * 6.0 + Vector3(randf_range(-1, 1), 2.5, randf_range(-1, 1)), 0.45)

	func _anim(delta: float) -> void:
		var sm := model.get_node_or_null("SpoutModel") as Node3D
		if sm == null:
			return
		# nervous jiggle, a big shiver while charging, blinking eyes
		var t := Game.now()
		sm.position = Vector3(0, sin(t * 5.0) * 0.01, 0)
		if charge > 0.0:
			sm.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.02 * charge
		_blink -= delta
		var eyes := sm.get_node_or_null("Eyes") as Node3D
		if eyes:
			eyes.scale.y = 0.15 if _blink < 0.12 else 1.0
			if _blink <= 0.0:
				_blink = randf_range(1.8, 4.0)
		var bulb := sm.get_node_or_null("Bulb") as Node3D
		if bulb:
			bulb.visible = water > 20.0 or int(t * 6.0) % 2 == 0
