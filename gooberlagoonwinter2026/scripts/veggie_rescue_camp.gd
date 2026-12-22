extends Node3D
## A stranded veggie group's camp (veggie rescue agent): a beach survival camp
## or a raft tied to a sea buoy, with its 2-4 veggies (veggie_rescue_buddy.gd).
## Findable from far off: a tall pole with a bright flag and a smoke column
## above the fire (no real lights: the flames are emissive shapes). Props are
## baked into a couple of meshes. Talk to it (interact cue via npc_name; from
## Old Rudder too, via "boat_talk", for the sea ones): veggie_rescue.gd runs the
## talk ("Lead them home" / "Not yet").

const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Buddy = preload("res://scripts/veggie_rescue_buddy.gd")

const FAR := 900.0             # flag + smoke draw distance
const NEAR := 170.0            # animate inside this

var group: Dictionary = {}
var mgr                        # veggie_rescue.gd
var sea := false
var npc_name := "Veggies"
var interact_radius := 6.0
var buddies: Array = []
var raft: Node3D               # sea: the bobbing part (raft + buoy)
var fire: Node3D
var smoke: Array = []
var flag_mi: MeshInstance3D
var t := 0.0

static var _meshes := {}


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("vr_camp")
	sea = str(group.get("kind", "")) == "sea"
	npc_name = str(group["veg"][0][1]) if not (group.get("veg", []) as Array).is_empty() else "Veggies"
	interact_radius = 13.0 if sea else 6.0
	if sea:
		add_to_group("boat_talk")
	rotation.y = float(group.get("yaw", 0.0))
	var root: Node3D = self
	if sea:
		raft = Node3D.new()
		raft.name = "Raft"
		add_child(raft)
		root = raft
		GM.place(root, _mesh("buoy"), Vector3.ZERO, 0.0, true, 500.0)
		GM.place(root, _mesh("raft"), Vector3(0, 0, 3.4), 0.0, true, 500.0)
	else:
		GM.place(root, _mesh("camp"), Vector3.ZERO, 0.0, true, 400.0)
	var pole_at := Vector3(0.9, 0.35, 4.4) if sea else Vector3(-3.3, 0.0, 0.4)
	flag_mi = GM.place(root, _mesh("flag"), pole_at, 0.0, true, FAR)
	flag_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fire_at := Vector3(-0.7, 0.42, 3.0) if sea else Vector3(0, 0.05, 1.3)
	fire = Node3D.new()
	fire.name = "Fire"
	fire.position = fire_at
	root.add_child(fire)
	var s := 0.7 if sea else 1.0
	var o := Toon.cyl(fire, 0.0, 0.42 * s, 1.1 * s, Color("ff8a2a"), Vector3(0, 0.55 * s, 0), Vector3.ZERO, false, 8)
	o.material_override = Toon.mat(Color("ff8a2a"), false, 2.2)
	var i := Toon.cyl(fire, 0.0, 0.25 * s, 0.7 * s, Color("ffe04a"), Vector3(0, 0.38 * s, 0.04), Vector3.ZERO, false, 8)
	i.material_override = Toon.mat(Color("ffe04a"), false, 2.6)
	for mi in [o, i]:
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as MeshInstance3D).visibility_range_end = 300.0
	# smoke column: soft puffs drifting up from the fire, seen from far away
	var smat := Toon.mat(Color("d9d4de"), false)
	for k in 5:
		var pm := MeshInstance3D.new()
		pm.mesh = Toon.sphere_mesh(0.45 + k * 0.16, -1.0, 10, 6)
		pm.material_override = smat
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pm.visibility_range_end = FAR
		pm.position = fire_at + Vector3(0, 2.4 + k * 2.4, 0)
		root.add_child(pm)
		smoke.append(pm)
	# the veggies, round the fire (sea: on the raft)
	var veg: Array = group.get("veg", [])
	for k in veg.size():
		var v: Array = veg[k]
		var b := Buddy.new()
		b.kind = str(v[0])
		b.npc_name = str(v[1])
		b.acc = str(v[2])
		b.acc_col = Color(str(v[3]))
		b.group_id = int(group.get("id", 0))
		b.mode = "camp"
		b.waver = k == 0
		var a := -0.9 + k * (1.8 / maxf(1.0, veg.size() - 1.0))
		var at: Vector3
		if sea:
			at = Vector3(0.0, 0.42, 3.4) + Vector3(sin(a) * 0.9, 0, cos(a) * 0.55 - 0.1)
		else:
			at = fire_at + Vector3(sin(a + PI) * 1.9, -0.05, cos(a + PI) * 1.9) if k > 0 else Vector3(1.6, 0.0, 2.6)
		b.position = at
		root.add_child(b)
		b.rotation.y = (atan2(-at.x, -at.z) if k > 0 else 0.0)
		b.scale = Vector3.ONE * (0.78 if sea else 1.0)
		buddies.append(b)
	_tick_raft(0.0)


func get_prompt() -> String:
	return "Talk: " + npc_name


func can_interact() -> bool:
	return Game.can_act() and mgr != null


func interact() -> void:
	if mgr != null and Game.lock_count == 0:
		Sfx.npc_greet(npc_name)
		mgr.talk_camp(self)


## The leader's spot (tests, cutscenes).
func leader() -> Node3D:
	return buddies[0] if not buddies.is_empty() else self


func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	var d := 9999.0
	if p != null and is_instance_valid(p):
		d = global_position.distance_to((p as Node3D).global_position)
	var near := d < NEAR
	for b in buddies:
		if is_instance_valid(b) and b.is_processing() != near:
			b.set_process(near)
	_tick_raft(delta)
	if not near:
		return
	var k := 1.0 + 0.1 * sin(t * 13.0) + 0.06 * sin(t * 21.0)
	fire.scale = Vector3(2.0 - k, k, 2.0 - k)
	for j in smoke.size():
		var pm: MeshInstance3D = smoke[j]
		var u := fmod(t * 0.12 + j / float(smoke.size()), 1.0)
		var base: Vector3 = fire.position
		pm.position = base + Vector3(sin(t * 0.4 + j) * 0.6 + u * 2.5, 1.6 + u * 12.0, u * 1.2)
		pm.scale = Vector3.ONE * (0.5 + u * 1.0)
	flag_mi.rotation.y = sin(t * 1.3) * 0.12


func _tick_raft(_delta: float) -> void:
	if raft == null:
		return
	var gp := global_position
	var h := Ocean.height_at(gp.x, gp.z)
	raft.position.y = h - Game.WATER_Y - 0.15
	raft.rotation.z = sin(t * 0.9) * 0.05
	raft.rotation.x = sin(t * 0.7 + 1.0) * 0.04


# ====================================================================== meshes

func _mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var b := GM.begin()
	var wood := Color("a8743f")
	var dark := Color("6b4423")
	var leaf := Color("5fb348")
	var stone := Color("8d8a99")
	match id:
		"camp":
			# stone fire ring + crossed logs
			for k in 7:
				var a := k * TAU / 7.0
				GM.add(b, Toon.sphere_mesh(0.28, 0.36, 8, 4), GM.xf(Vector3(cos(a) * 0.95, 0.12, 1.3 + sin(a) * 0.95)), stone)
			for k in 3:
				GM.add(b, Toon.cyl_mesh(0.09, 0.09, 1.3, 6), GM.xf(Vector3(0, 0.16, 1.3), Vector3(90, k * 60, 0)), dark)
			# lean-to: two posts, a slanted leaf roof, a ridge log
			for sx in [-1.0, 1.0]:
				GM.add(b, Toon.cyl_mesh(0.07, 0.08, 1.9, 6), GM.xf(Vector3(-2.2 + sx * 1.1, 0.95, -1.4)), wood)
			GM.add(b, Toon.box_mesh(Vector3(2.7, 0.12, 2.4)), GM.xf(Vector3(-2.2, 1.05, -2.2), Vector3(-38, 0, 0)), leaf)
			GM.add(b, Toon.box_mesh(Vector3(2.5, 0.1, 0.5)), GM.xf(Vector3(-2.2, 1.7, -1.3), Vector3(-38, 0, 0)), leaf.lightened(0.15))
			GM.add(b, Toon.cyl_mesh(0.08, 0.08, 2.6, 6), GM.xf(Vector3(-2.2, 1.9, -1.4), Vector3(0, 0, 90)), dark)
			GM.add(b, Toon.box_mesh(Vector3(1.6, 0.06, 1.2)), GM.xf(Vector3(-2.2, 0.04, -2.2)), Color("e8c87a"))   # straw mat
			# SOS board on two stakes
			for sx in [-1.0, 1.0]:
				GM.add(b, Toon.cyl_mesh(0.06, 0.06, 1.5, 6), GM.xf(Vector3(2.4 + sx * 0.75, 0.75, -1.0)), dark)
			GM.add(b, Toon.box_mesh(Vector3(2.0, 0.9, 0.1)), GM.xf(Vector3(2.4, 1.15, -1.0)), Color("f4e6c4"))
			_sos(b, Vector3(2.4, 1.15, -0.94), 0.26)
			# a sunken-cucumber "canoe" wreck and a crate
			GM.add(b, Toon.sphere_mesh(0.45, 0.9, 10, 6), GM.xf(Vector3(1.8, 0.15, -2.6), Vector3(0, 70, 80), Vector3(0.8, 2.4, 0.8)), Color("4f9a3a"))
			GM.add(b, Toon.box_mesh(Vector3(0.7, 0.6, 0.7)), GM.xf(Vector3(3.3, 0.3, 0.6), Vector3(0, 22, 0)), wood)
			GM.add(b, Toon.box_mesh(Vector3(0.74, 0.08, 0.74)), GM.xf(Vector3(3.3, 0.62, 0.6), Vector3(0, 22, 0)), dark)
			# SOS written in pebbles on the sand, for passing boats
			_sos(b, Vector3(0.3, 0.06, 4.4), 0.7, true)
		"raft":
			for k in 6:
				GM.add(b, Toon.cyl_mesh(0.22, 0.22, 2.6, 8), GM.xf(Vector3(-1.1 + k * 0.44, 0.15, 0), Vector3(90, 0, 0)), wood if k % 2 == 0 else wood.darkened(0.12))
			for z in [-0.9, 0.9]:
				GM.add(b, Toon.box_mesh(Vector3(2.7, 0.08, 0.22)), GM.xf(Vector3(0, 0.36, z)), dark)
			# a leaf umbrella and the fire pot
			GM.add(b, Toon.cyl_mesh(0.04, 0.04, 1.9, 6), GM.xf(Vector3(1.0, 1.25, -0.7)), dark)
			GM.add(b, Toon.sphere_mesh(0.9, 0.5, 10, 4), GM.xf(Vector3(1.0, 2.15, -0.7), Vector3.ZERO, Vector3(1, 0.6, 1)), leaf)
			GM.add(b, Toon.cyl_mesh(0.3, 0.22, 0.3, 10), GM.xf(Vector3(-0.7, 0.5, -0.4)), Color("4a4458"))
			# rope back to the buoy
			GM.add(b, Toon.cyl_mesh(0.035, 0.035, 2.6, 5), GM.xf(Vector3(0, 0.5, -2.1), Vector3(76, 0, 0)), Color("e8d6a0"))
		"buoy":
			var red := Color("e0453a")
			var white := Color("fbf6ea")
			GM.add(b, Toon.cyl_mesh(0.75, 0.95, 0.7, 10), GM.xf(Vector3(0, 0.1, 0)), red)
			GM.add(b, Toon.cyl_mesh(0.42, 0.62, 0.7, 10), GM.xf(Vector3(0, 0.8, 0)), white)
			GM.add(b, Toon.cyl_mesh(0.28, 0.42, 0.6, 10), GM.xf(Vector3(0, 1.45, 0)), red)
			GM.add(b, Toon.cyl_mesh(0.06, 0.06, 0.7, 6), GM.xf(Vector3(0, 2.05, 0)), Color("4a4458"))
			GM.add(b, Toon.sphere_mesh(0.2, -1.0, 8, 4), GM.xf(Vector3(0, 2.45, 0)), Color("ffd23f"))
		"flag":
			GM.add(b, Toon.cyl_mesh(0.08, 0.11, 6.6, 6), GM.xf(Vector3(0, 3.3, 0)), Color("f4efe4"))
			GM.add(b, Toon.sphere_mesh(0.16, -1.0, 8, 4), GM.xf(Vector3(0, 6.65, 0)), Color("ffd23f"))
			GM.add(b, Toon.box_mesh(Vector3(0.06, 1.6, 2.6)), GM.xf(Vector3(0, 5.7, 1.35)), Color("ff6a2a"))
			GM.add(b, Toon.box_mesh(Vector3(0.07, 0.4, 2.6)), GM.xf(Vector3(0, 5.7, 1.35)), Color("fff2a8"))
	var m := GM.commit(b)
	_meshes[id] = m
	return m


## "SOS" in chunky strokes, in the board's plane (or flat on the sand).
static func _sos(b: Dictionary, at: Vector3, s: float, ground: bool = false) -> void:
	var col := Color("e0453a") if not ground else Color("9a93a0")
	var strokes := [
		# S: three bars + two uprights
		[-1.6, 0.8, 1.0, 0.25], [-1.6, 0.0, 1.0, 0.25], [-1.6, -0.8, 1.0, 0.25], [-2.0, 0.4, 0.25, 0.8], [-1.2, -0.4, 0.25, 0.8],
		# O
		[0.0, 0.8, 1.0, 0.25], [0.0, -0.8, 1.0, 0.25], [-0.4, 0.0, 0.25, 1.8], [0.4, 0.0, 0.25, 1.8],
		# S
		[1.6, 0.8, 1.0, 0.25], [1.6, 0.0, 1.0, 0.25], [1.6, -0.8, 1.0, 0.25], [1.2, 0.4, 0.25, 0.8], [2.0, -0.4, 0.25, 0.8],
	]
	for st in strokes:
		var size: Vector3
		var pos: Vector3
		if ground:
			size = Vector3(float(st[2]) * s, 0.12, float(st[3]) * s)
			pos = at + Vector3(float(st[0]) * s, 0, -float(st[1]) * s)
		else:
			size = Vector3(float(st[2]) * s, float(st[3]) * s, 0.04)
			pos = at + Vector3(float(st[0]) * s, float(st[1]) * s, 0)
		GM.add(b, Toon.box_mesh(size), GM.xf(pos), col)
