extends Node3D
## Thornwood Keep (NW): the second dungeon. A Gloam-rooted bramble grew so
## huge it tore the keep's inner gardens up above the clouds on a giant
## thorny stalk. The bramble gate burns away with a bomb from the bomb flower
## that grows beside it (once Galecrag has fallen and the Gloam's grip weakens).
##
## Rooms (local -Z is "deeper"):
##   R0 Thorn Landing    - pick a bomb flower, blow up a bramble wall
##   R1 Snap Court       - Snapbulbs; chest with the Bomb Bag
##   R2 Switch Garden    - two sleepy Gloam buds: shoot the bomb flower beside
##                         the high one; roll a bomb down the ramp into the
##                         caged one. Puffcaps.
##   R3 Ironthorn Gap    - Ironthorn shrugs off bombs: yank the Big Bloom off
##                         its pillar with the Claw Glove and blast it. Secret
##                         cracked rock with a chest.
##   R4 Petunia's Bed    - boss: Petunia, a giant Gloam-rooted flower
##   R5 Rook's Cell      - Rook's carving, Grandpa's compass, Fern the florist

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Grapple = preload("res://scripts/grapple.gd")
const GK = preload("res://scripts/keep_galecrag.gd")
const BombScript = preload("res://scripts/bomb.gd")
const Fx = preload("res://scripts/fx.gd")
const Story = preload("res://scripts/story.gd")
const Cine = preload("res://scripts/cine.gd")   # cine agent: shared cutscene camera kit

const STONE := Color("5a6a4a")
const FLOOR := Color("93a06c")
const FLOOR2 := Color("aab585")
const HEDGE := Color("2f5a2c")
const THORN := Color("3a2a1a")
const GLOAM := Color("5b3a7a")
const ARENA_Z := -125.0
const CELL_Z := -152.0

var keep_node: Node3D
var gate
var gate_flower
var stalk_out
var walls := {}
var court_left := 0
var switches: Array = []
var door2
var door_arena
var door_exit
var boss
var boss_started := false
var fern
var fern_cage: Node3D
var exit_vine
var checkpoints: Array = []
var reached := 0
var minions: Array = []
var cell_seen := false


## Dialog without Squall's lines if he hasn't joined yet (any Keep order).
func _say(lines: Array) -> void:
	await Game.say(Story.cast(lines))


func entry_point() -> Vector3:
	return to_global(Vector3(0, 0.4, 3))


func outside_point() -> Vector3:
	return keep_node.to_global(Vector3(0, 0.5, 9.5))


# ====================================================================== outside

## Called by world_islands with the keep building (its +Z faces the hub; the
## gate sits at local (0, 0, 2.4)).
func setup(k: Node3D) -> void:
	keep_node = k
	gate = BrambleGate.new()
	gate.keep = self
	gate.position = Vector3(0, 0, 2.4)
	k.add_child(gate)
	gate_flower = PropsScript.bomb_flower(k, Vector3(-4.2, 0, 6.5))
	gate_flower.regrow = 4.0
	gate_flower.set_dormant(not Game.flag("keeps_open"))
	PropsScript.signpost(k, Vector3(5.5, 0, 9), "The Bramble Gate", [
		"Black brambles have grown right over the gate, thick as a ship's rope and twice as rude.",
		"Carved in the stone, half hidden by thorns: \"WHAT GROWS MAY BURN. WHAT BURNS MAY BLOOM.\"",
		"Underneath, scratched much more recently: \"plant is called petunia. dont ask. -R\"",
	], 0)
	stalk_out = Stalk.new()
	stalk_out.keep = self
	stalk_out.inside = false
	stalk_out.position = Vector3(0, 0, 4.2)
	k.add_child(stalk_out)
	stalk_out.visible = Game.flag("tw_open")
	# the giant bramble stalk that holds the gardens up in the sky
	var isle: Node3D = k.get_parent()
	var base: Vector3 = isle.to_local(k.to_global(Vector3(0, 14, -6)))
	var top: Vector3 = isle.to_local(to_global(Vector3(0, -6, 0)))
	var segs := 9
	for i in segs:
		var a: float = float(i) / segs
		var b: float = float(i + 1) / segs
		var pa: Vector3 = base.lerp(top, a) + Vector3(sin(a * 9.0) * 4.0, 0, cos(a * 7.0) * 3.0) * sin(a * PI)
		var pb: Vector3 = base.lerp(top, b) + Vector3(sin(b * 9.0) * 4.0, 0, cos(b * 7.0) * 3.0) * sin(b * PI)
		var seg := Node3D.new()
		isle.add_child(seg)
		var yv := (pb - pa).normalized()
		var xv := yv.cross(Vector3.FORWARD).normalized()
		seg.basis = Basis(xv, yv, xv.cross(yv))
		seg.position = (pa + pb) * 0.5
		Toon.cyl(seg, 3.0 - a * 1.4, 3.2 - a * 1.4, pa.distance_to(pb) + 1.5, Color("3d5a2c"), Vector3.ZERO, Vector3.ZERO, true, 10)
		for j in 3:
			var ang := j * TAU / 3.0 + i
			Toon.cyl(seg, 0.0, 0.5, 2.4, THORN, Vector3(cos(ang) * 3.0, sin(ang) * 3.0, 0), Vector3(0, 0, rad_to_deg(ang) - 90), false, 6)
	if Game.flag("tw_done"):
		_eye_dark()


func _eye_dark() -> void:
	if keep_node and keep_node.has_meta("eye"):
		var eye: MeshInstance3D = keep_node.get_meta("eye")
		eye.material_override = Toon.mat(Color("2b2f45"), true, 0.0)


func on_gate_burnt() -> void:
	Game.set_flag("tw_open")
	stalk_out.visible = true
	Music.stinger("item_get")
	await _say([
		["★", "The bomb goes off with a WHUMPH! The black brambles shriek, curl up and crumble into smoking ash!"],
		["Squall", "HA! Look at 'em shrivel! That's what you get for being pointy, plants!"],
		["Wren", "There's a... stalk. A GIANT bramble stalk, growing out of the keep and straight up into the clouds."],
		["Old Rudder (from the shore)", "If you're climbing a beanstalk, I'm not waiting. ...I'm waiting. But I'm not HAPPY about it."],
	])
	Game.set_objective("Climb the bramble stalk at Thornwood Keep's gate")


# ====================================================================== inside

func _ready() -> void:
	set_meta("no_climb", true)   # dungeon walls stay puzzle walls (no climbing past doors)
	Game.set_flag("boss_active", false)
	_landing()
	preload("res://scripts/puzzle_thornwood.gd").build(self)   # optional: the Thirsty Terrace
	_snap_court()
	_switch_garden()
	_ironthorn_gap()
	_arena()
	_rooks_cell()
	var kp := Area3D.new()
	kp.collision_layer = 0
	kp.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(140, 4, 260)
	cs.shape = sh
	kp.add_child(cs)
	kp.position = Vector3(0, -16, -80)
	add_child(kp)
	kp.body_entered.connect(_on_fall)


func _roots(cx: float, cz: float, r: float) -> void:
	Toon.cyl(self, r, 1.0, 10.0, Color("4a3a24"), Vector3(cx, -7.0, cz), Vector3.ZERO, true, 9)
	for i in 4:
		var a := i * TAU / 4.0 + cz
		Toon.cyl(self, 0.3, 0.9, 9.0, Color("3d5a2c"), Vector3(cx + cos(a) * r * 0.6, -9.0, cz + sin(a) * r * 0.6), Vector3(cos(a) * 25.0, 0, sin(a) * 25.0), false, 6)


## A square garden room, floor top at y=0, mossy walls with 4m gaps in the
## middle of the north / south walls when open_n / open_s.
func _room(cz: float, w: float, d: float, open_n: bool, open_s: bool, col: Color = FLOOR) -> void:
	Toon.solid_box(self, Vector3(w, 2, d), col, Vector3(0, -1, cz))
	_roots(0, cz, minf(w, d) * 0.5)
	var hw := w * 0.5
	var hd := d * 0.5
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(1, 2.4, d), STONE, Vector3(sx * (hw - 0.5), 1.2, cz))
		Toon.bramble(self, Vector3(sx * (hw - 0.5), 2.2, cz - d * 0.25), Vector3(1.4, 1.2, d * 0.35))
	for side in [[-1.0, open_n], [1.0, open_s]]:
		var z: float = cz + side[0] * (hd - 0.5)
		if side[1]:
			var seg := (w - 4.0) * 0.5
			for sx in [-1.0, 1.0]:
				Toon.solid_box(self, Vector3(seg, 2.4, 1), STONE, Vector3(sx * (2.0 + seg * 0.5), 1.2, z))
		else:
			Toon.solid_box(self, Vector3(w, 2.4, 1), STONE, Vector3(0, 1.2, z))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_post(Vector3(sx * (hw - 0.7), 0, cz + sz * (hd - 0.7)))


func _post(p: Vector3) -> void:
	Toon.cyl(self, 0.35, 0.45, 4.0, STONE.darkened(0.2), p + Vector3(0, 2.0, 0))
	var bud := Toon.ball(self, 0.45, GLOAM, p + Vector3(0, 4.3, 0), Vector3(1, 1.3, 1))
	bud.material_override = Toon.mat(GLOAM.lightened(0.3), false, 1.4)
	for i in 3:
		var a := i * TAU / 3.0
		Toon.ball(self, 0.25, HEDGE, p + Vector3(cos(a) * 0.4, 3.9, sin(a) * 0.4), Vector3(1.2, 0.4, 0.8), false)


func _bridge(z0: float, z1: float) -> void:
	var len := absf(z1 - z0)
	var cz := (z0 + z1) * 0.5
	Toon.solid_box(self, Vector3(4.4, 1.2, len + 1.0), FLOOR2, Vector3(0, -0.6, cz))
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(0.4, 1.4, len + 1.0), Color("6b4423"), Vector3(sx * 2.4, 0.7, cz))
		Toon.bramble(self, Vector3(sx * 2.4, 1.2, cz), Vector3(0.6, 0.6, len * 0.6))


## A doorway: pillars + lintel. id "" = open arch; otherwise a Galecrag-style
## Door (saved by its flag).
func _door(z: float, id: String):
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(1.2, 5, 1.4), STONE.darkened(0.25), Vector3(sx * 2.6, 2.5, z))
	Toon.solid_box(self, Vector3(6.4, 1, 1.4), STONE.darkened(0.25), Vector3(0, 5.5, z))
	Toon.bramble(self, Vector3(0, 6.0, z), Vector3(6.4, 0.8, 1.2))
	if id == "":
		return null
	var d := GK.Door.new()
	d.id = id
	d.position = Vector3(0, 0, z)
	add_child(d)
	return d


## A bramble wall in a doorway (or anywhere). Burns away with a bomb.
func _wall(pos: Vector3, id: String, size: Vector3 = Vector3(4.2, 4.6, 1.2), iron: bool = false):
	if Game.flag(id):
		return null
	var w := BrambleWall.new()
	w.id = id
	w.size = size
	w.iron = iron
	w.keep = self
	w.position = pos
	add_child(w)
	walls[id] = w
	return w


func _landing() -> void:
	_room(0, 16, 16, true, false, FLOOR2)
	checkpoints.append(Vector3(0, 0.4, 3))
	Toon.sign_label(self, "Thornwood Keep", Vector3(0, 7, -7), 90, Color("b8e0a0"))
	exit_vine = Stalk.new()
	exit_vine.keep = self
	exit_vine.inside = true
	exit_vine.position = Vector3(0, 0, 5.5)
	add_child(exit_vine)
	PropsScript.signpost(self, Vector3(4, 0, 2), "Mossy Plaque", [
		"THORNWOOD KEEP. Once the finest gardens in the sea. Now the finest gardens in the SKY, which is worse.",
		"Bomb flowers grow wild here. Pick one with {interact}, then throw it with {interact} or {item}. Try not to hug it.",
	], 200)
	for p in [Vector3(-6, 0, 5), Vector3(6, 0, 5), Vector3(6, 0, -5)]:
		PropsScript.crate(self, p, "random", true)
	PropsScript.bomb_flower(self, Vector3(-4, 0, -3))
	_bridge(-8, -14)
	_door(-8.3, "")
	_wall(Vector3(0, 0, -8.3), "tw_w0")


func _snap_court() -> void:
	var cz := -27.0
	_room(cz, 26, 26, true, true)
	checkpoints.append(Vector3(0, 0.4, -16))
	PropsScript.signpost(self, Vector3(-3, 0, cz + 10), "Snap Court", [
		"KEEP OFF THE GRASS. The grass bites.",
		"A note pinned below, in very shaky writing: \"they pop up when you get close. hit them THEN. not before. ow.\"",
	], 180)
	for p in [Vector3(-10, 0, cz + 9), Vector3(10, 0, cz + 9), Vector3(-10, 0, cz - 9), Vector3(10, 0, cz - 9)]:
		PropsScript.crate(self, p, "random", true)
	PropsScript.bomb_flower(self, Vector3(9, 0, cz - 5))
	if Game.flag("tw_court"):
		_bag_chest()
	else:
		court_left = 3
		for p in [Vector3(-5, 0, cz + 2), Vector3(5, 0, cz - 2), Vector3(0, 0, cz - 7)]:
			Enemies.snapbulb(self, p, _on_court_kill)
	_door(cz - 13.0, "")
	_wall(Vector3(0, 0, cz - 13.0), "tw_w1")
	_bridge(cz - 13, cz - 19)


func _on_court_kill() -> void:
	court_left -= 1
	if court_left == 0:
		Game.set_flag("tw_court")
		Game.hud.toast("The last Snapbulb wilts. A chest pushes up out of the flowerbed!")
		Sfx.play("chest", 0.0)
		_bag_chest()


func _bag_chest() -> void:
	var c = PropsScript.chest(self, Vector3(0, 0, -27), "tw_bag", {"item": "bombs"}, 0)
	c.name = "BagChest"


func _switch_garden() -> void:
	var cz := -59.0
	_room(cz, 26, 26, true, true)
	checkpoints.append(Vector3(0, 0.4, -48))
	PropsScript.signpost(self, Vector3(3, 0, cz + 10), "Switch Garden", [
		"Two sleepy Gloam buds guard the door. They only wake up for a really good BANG.",
		"The high bud can't be reached by hand. Its neighbor, though, looks VERY shootable.",
		"The low bud sulks in a cage. Cages have gaps. Bombs are round. Ramps go down. Do the math.",
	], 180)
	# S1: a high bud on a pillar with a bomb flower beside it (arrow + bomb)
	Toon.solid(self, Toon.cyl_mesh(1.6, 1.9, 5.0, 10), STONE, Vector3(8, 2.5, cz - 7))
	var s1 := BombSwitch.new()
	s1.position = Vector3(7.4, 5.0, cz - 7.4)
	s1.callback = _on_switch
	add_child(s1)
	var hf = PropsScript.bomb_flower(self, Vector3(8.7, 5.0, cz - 6.5))
	hf.regrow = 4.0
	# S2: a caged bud at the bottom of a ramp
	Toon.solid_box(self, Vector3(8, 3, 4), STONE.lightened(0.1), Vector3(-8, 1.5, cz + 9))
	for i in 3:
		Toon.solid_box(self, Vector3(1.4, 0.9 * (i + 1), 4), FLOOR2, Vector3(-2.6 - i * 1.4, 0.45 * (i + 1), cz + 9))
	Toon.ramp(self, Vector3(-8, 3.0, cz + 7.0), Vector3(-8, 0.0, cz - 2.5), 2.4, FLOOR2, 0.5)
	for sx in [-1.0, 1.0]:
		var rail := Toon.solid_box(self, Vector3(0.3, 0.6, 10.2), Color("6b4423"), Vector3(-8 + sx * 1.35, 1.8, cz + 2.25))
		rail.rotation.x = -atan2(3.0, 9.5)
	var pen_z := cz - 5.5
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(0.6, 2.6, 6.4), STONE, Vector3(-8 + sx * 3.0, 1.3, pen_z))
		Toon.solid_box(self, Vector3(1.8, 2.6, 0.6), STONE, Vector3(-8 + sx * 2.1, 1.3, pen_z + 2.9))
	Toon.solid_box(self, Vector3(6.6, 2.6, 0.6), STONE, Vector3(-8, 1.3, pen_z - 3.0))
	Toon.solid_box(self, Vector3(6.6, 0.3, 6.6), STONE.darkened(0.2), Vector3(-8, 2.75, pen_z))
	var bars := Toon.solid_box(self, Vector3(2.4, 1.8, 0.2), Color("2b2238"), Vector3(-8, 1.75, pen_z + 2.9))
	bars.set_meta("bomb_bounce", true)
	for i in 6:
		Toon.cyl(self, 0.05, 0.05, 1.8, Color("8a8f99"), Vector3(-9.0 + i * 0.4, 1.75, pen_z + 3.05), Vector3.ZERO, false)
	var s2 := BombSwitch.new()
	s2.position = Vector3(-8, 0.6, pen_z - 1.0)
	s2.callback = _on_switch
	add_child(s2)
	switches = [s1, s2]
	PropsScript.bomb_flower(self, Vector3(-10.5, 3.0, cz + 10))
	PropsScript.bomb_flower(self, Vector3(3, 0, cz + 1))
	door2 = _door(cz - 13.0, "tw_door2")
	if Game.flag("tw_door2"):
		for s in switches:
			s.set_lit(false)
	else:
		Enemies.puffcap(self, Vector3(4, 0, cz + 5))
		Enemies.puffcap(self, Vector3(-1, 0, cz - 8))
	_bridge(cz - 13, cz - 19)


func _on_switch() -> void:
	for s in switches:
		if not s.lit:
			Game.hud.toast("The bud blooms with a happy POP! One more to go...")
			return
	if not door2.opened:
		Game.hud.toast("Both buds bloom! The door rumbles open!")
		door2.open()


func _ironthorn_gap() -> void:
	var cz := -88.0
	_room(cz, 26, 20, true, true)
	checkpoints.append(Vector3(0, 0.4, -80))
	PropsScript.signpost(self, Vector3(-3, 0, cz + 8), "Ironthorn Gap", [
		"IRONTHORN: the toughest bramble there is. An ordinary bomb just gives it a nice warm feeling.",
		"Only a Big Bloom packs enough bang. The Big Bloom grows where no hand can reach.",
		"(No HAND, anyway. Something with a claw on a cable, maybe... or just give its rickety pillar a good BOOM and catch what falls.)",
	], 180)
	Toon.bramble(self, Vector3(-8, 0.2, cz - 4), Vector3(4.5, 1.6, 4.5))
	var big = PropsScript.bomb_flower(self, Vector3(-8, 7.0, cz - 4), true, true)
	big.regrow = 5.0
	big.name = "BigBloom"
	var pillar := ShakyPillar.new()
	pillar.bloom = big
	pillar.position = Vector3(-8, 3.5, cz - 4)
	pillar.name = "BloomPillar"
	add_child(pillar)
	_door(cz - 9.5, "")
	_wall(Vector3(0, 0, cz - 9.5), "tw_w3", Vector3(4.2, 4.6, 1.4), true)
	# secret nook in the NE corner behind a cracked rock
	Toon.solid_box(self, Vector3(0.8, 2.4, 3.4), STONE, Vector3(8.6, 1.2, cz - 7.8))
	Toon.solid_box(self, Vector3(4.4, 0.4, 5.2), STONE.darkened(0.2), Vector3(10.4, 2.75, cz - 7.0))
	PropsScript.chest(self, Vector3(10.8, 0, cz - 8.4), "tw_secret", {"glass": 50}, 180)
	PropsScript.cracked_rock(self, Vector3(10.8, 0, cz - 5.6), "tw_secret_rock", Vector3(3.4, 2.6, 1.6), [
		"The rock in the corner is riddled with cracks. Something behind it glints.",
		"A BOOM would sort this out. Everything is easier with a BOOM.",
	])
	PropsScript.bomb_flower(self, Vector3(5, 0, cz + 4))
	PropsScript.crate(self, Vector3(-11, 0, cz + 7), "arrows")
	PropsScript.crate(self, Vector3(-11, 0, cz + 5), "heart")
	if not Game.flag("tw_w3"):
		Enemies.snapbulb(self, Vector3(4, 0, cz - 3))
		Enemies.puffcap(self, Vector3(-3, 0, cz - 6))
		preload("res://scripts/enemy_gloam.gd").blobbit(self, Vector3(-6, 0.3, cz + 2))   # combat agent: splitting blob
	_bridge(cz - 10, cz - 20)


func _arena() -> void:
	var cz := ARENA_Z
	Toon.solid(self, Toon.cyl_mesh(17, 17, 2, 28), FLOOR, Vector3(0, -1, cz))
	_roots(0, cz, 15)
	checkpoints.append(Vector3(0, 0.4, -110))
	for i in 28:
		var a := i * TAU / 28.0
		var p := Vector3(sin(a) * 16.6, 1.2, cz + cos(a) * 16.6)
		if absf(p.x) < 2.6:
			continue
		var w := Toon.solid_box(self, Vector3(3.9, 2.4, 1), STONE, p)
		w.rotation.y = a
		if i % 3 == 0:
			Toon.bramble(self, Vector3(p.x, 2.3, p.z), Vector3(3.0, 1.0, 1.0))
	# a flowerbed of dirt around the boss
	Toon.cyl(self, 4.5, 4.8, 0.2, Color("6b4a2e"), Vector3(0, 0.05, cz - 2), Vector3.ZERO, false, 20)
	for p in [Vector3(-12, 0, cz + 6), Vector3(12, 0, cz + 6), Vector3(-12, 0, cz - 6), Vector3(12, 0, cz - 6)]:
		var f = PropsScript.bomb_flower(self, p)
		f.regrow = 4.0
	for p in [Vector3(-9, 0, cz + 11), Vector3(9, 0, cz + 11)]:
		PropsScript.crate(self, p, "heart", true)
	door_arena = _door(-108.4, "tw_arena_tmp")
	door_arena.open(true, false)
	door_exit = _door(cz - 16.6, "tw_exit")
	var trig := Area3D.new()
	trig.collision_layer = 0
	trig.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 11.0
	sh.height = 4.0
	cs.shape = sh
	trig.add_child(cs)
	trig.position = Vector3(0, 1.5, cz)
	add_child(trig)
	trig.body_entered.connect(_on_arena_enter)
	if not Game.flag("tw_boss"):
		boss = Petunia.new()
		boss.keep = self
		boss.position = Vector3(0, 0, cz - 2)
		add_child(boss)
	else:
		_after_boss_props()
	_bridge(cz - 17, cz - 21)


func _after_boss_props() -> void:
	PropsScript.container(self, Vector3(0, 0.6, ARENA_Z + 6), "c_thornwood")
	# the wilted Petunia, sulking
	Toon.cyl(self, 0.5, 0.7, 2.0, Color("6b7a4a"), Vector3(0, 1.0, ARENA_Z - 2))
	Toon.ball(self, 1.4, Color("b07a9a"), Vector3(0.8, 0.8, ARENA_Z - 0.5), Vector3(1.2, 0.5, 1.0))


func _rooks_cell() -> void:
	var cz := CELL_Z
	_room(cz, 14, 12, false, true, FLOOR2)
	checkpoints.append(Vector3(0, 0.4, -147))
	# Rook's cage: broken open, empty
	var cage := Node3D.new()
	cage.position = Vector3(-3.5, 0, cz - 2)
	add_child(cage)
	Toon.cyl(cage, 1.4, 1.4, 0.3, STONE.darkened(0.3), Vector3(0, 0.15, 0))
	for i in 10:
		var a := i * TAU / 10.0
		var bent := i == 2 or i == 3
		Toon.cyl(cage, 0.07, 0.1, 3.0, THORN, Vector3(sin(a) * 1.3, 1.5, cos(a) * 1.3), Vector3(0, 0, 35 if bent else 0), false, 6)
	Toon.cyl(cage, 0.2, 1.6, 0.8, HEDGE, Vector3(0, 3.3, 0))
	Toon.box(cage, Vector3(0.9, 0.08, 0.5), Color("c49a63"), Vector3(0.2, 0.34, 0.2), Vector3(0, 30, 0), false)
	var carving := Carving.new()
	carving.keep = self
	carving.position = Vector3(-3.5, 0, cz - 5.4)
	add_child(carving)
	PropsScript.chest(self, Vector3(3.5, 0, cz - 3.5), "tw_compass", {"item": "compass"}, 0)
	# Fern the florist, captive in a bramble cage until Petunia wilts
	fern_cage = Node3D.new()
	fern_cage.position = Vector3(3.5, 0, cz + 2.0)
	add_child(fern_cage)
	for i in 8:
		var a := i * TAU / 8.0
		Toon.cyl(fern_cage, 0.07, 0.1, 2.6, THORN, Vector3(sin(a) * 1.1, 1.3, cos(a) * 1.1), Vector3.ZERO, false, 6)
	Toon.cyl(fern_cage, 0.2, 1.3, 0.6, HEDGE, Vector3(0, 2.8, 0))
	if not Game.flag("tw_fern"):
		fern = load("res://scripts/npc.gd").new()
		fern.npc_name = "Fern the Florist"
		fern.look = {"skin": Color("e8b896"), "shirt": Color("4fa83d"), "pants": Color("6b4e3d"), "hair": Color("d97a3b"), "hair_style": "bun", "apron": Color("ffd9e6"), "hat": "straw"}
		fern.on_talk = _talk_fern
		fern.interact_radius = 2.8
		fern.position = Vector3(3.5, 0, cz + 2.0)
		add_child(fern)
		fern.important = Game.flag("tw_boss")
	if Game.flag("tw_boss"):
		fern_cage.visible = false
	var exit := Stalk.new()
	exit.keep = self
	exit.inside = true
	exit.position = Vector3(0, 0, cz - 1)
	add_child(exit)
	var trig := Area3D.new()
	trig.collision_layer = 0
	trig.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(12, 4, 8)
	cs.shape = sh
	trig.add_child(cs)
	trig.position = Vector3(0, 1.5, cz - 1)
	add_child(trig)
	trig.body_entered.connect(_on_cell_enter)


func _on_cell_enter(b: Node) -> void:
	if b != Game.player or cell_seen or Game.flag("tw_cell_seen") or not Game.flag("tw_boss"):
		return
	cell_seen = true
	Game.set_flag("tw_cell_seen")
	await _say([
		["Wren", "Rook? ROOK!"],
		["★", "A cage of black thorns... bent open from the inside. It's empty. There's a blanket made of leaves, and three apple cores lined up very neatly."],
		["Wren", "...He's not here."],
		["Squall", "Kid. Hey. Look at the wall. Somebody's been carving."],
	])
	read_carving()


func read_carving() -> void:
	Game.set_flag("tw_carving")
	await _say([
		["Carved in the wall", "WREN -"],
		["Carved in the wall", "if you're reading this, you got past Petunia. (I named her. she's actually ok once she stops trying to eat you.)"],
		["Carved in the wall", "the big bird came back. it keeps moving me, keep to keep. it says the Gloam wants to 'meet' me once the three Sigils wake up. rude."],
		["Carved in the wall", "I found GRANDPA'S COMPASS in here. his initials and everything. Wren, HE WAS HERE. he fought these things. nobody ever told us."],
		["Carved in the wall", "I hid it in the chest for you. it doesn't point north. follow it anyway."],
		["Carved in the wall", "don't you dare quit.  - R.   p.s. if you meet a rude seagull called Squall, he owes me crusts"],
		["Squall", "...I don't owe him ANYTHING. ...Okay, I owe him a few crusts."],
		["Wren", "Grandpa fought the Gloam...? Hang on, Rook. Wherever that bird takes you, I'm coming."],
	])
	if not Game.flag("tw_compass"):
		Game.set_objective("Open the chest in Rook's cell")


func _talk_fern() -> void:
	if not Game.flag("tw_boss"):
		_say([["Fern the Florist", "Psst! Don't mind me, I'm just a florist in a cage. The plant out there? Petunia? Bomb her in the mouth, sweetheart. She's got a terrible gag reflex."]])
		return
	await _say([
		["Fern the Florist", "You did it! Petunia's wilted and the cage just... flopped open. I'm free! I can feel my TOES again!"],
		["Wren", "Who are you? Were you here with Rook?"],
		["Fern the Florist", "Fern. I run the flower stall in Windmere. The big bird grabbed me because I 'talk to plants'. I DO talk to plants. They don't usually talk BACK."],
		["Fern the Florist", "Your brother kept me sane. Sang sea shanties at Petunia until she cried. Then the bird came back and carried him off over the clouds. It said something about 'the Citadel'."],
		["Fern the Florist", "He scratched something on that wall before it took him. And he made me promise to tell you: he's not scared. ...He was a LITTLE scared. But mostly not."],
		["Squall", "Lady, you smell like a compost heap that went to a wedding."],
		["Fern the Florist", "Thank you! It's lavender and fertilizer. Well, I'm sliding down that stalk and going HOME. Visit my stall! Bring the rude bird!"],
		["Wren", "Bye, Fern. Get home safe."],
	])
	Game.set_flag("tw_fern")
	Sfx.play("jump")
	if is_instance_valid(fern):
		PropsScript.fx_burst(fern.global_position + Vector3(0, 1, 0), Color("ffd9e6"), 12)
		fern.queue_free()
		fern = null
	var w = Game.main.world if Game.main and "world" in Game.main else null
	if w and w.has_method("spawn_fern"):
		w.spawn_fern()


func _on_arena_enter(b: Node) -> void:
	if b != Game.player or boss_started or Game.flag("tw_boss") or boss == null:
		return
	start_boss()


func start_boss() -> void:
	boss_started = true
	door_arena.close()
	Game.set_flag("boss_active", true)
	# cine agent: speaker-driven shots (Petunia over Wren's shoulder, close-ups)
	Cine.begin(self)
	Cine.sting("danger")
	Cine.boss_auto(boss, ["Petunia", "???"], 16.0, 3.0)
	await _say([
		["★", "The flowerbed in the middle of the garden rumbles. Something ENORMOUS uncurls from the dirt..."],
		["???", "Ohhh, a VISITOR. How lovely. Do you have ANY idea how hard it is to get good fertilizer above the clouds?"],
		["Wren", "...Is that flower TALKING?"],
		["Petunia", "I am PETUNIA, darling. Gloam-rooted, sky-grown, and absolutely STARVING."],
		["Squall", "Petunia? PETUNIA?! Who names a man-eating plant PETUNIA?"],
		["Petunia", "The BOY did. He said it suited me. I was going to eat him, but that horrid bird took him back. So now..."],
		["Petunia", "...I'll have YOU. And the seagull for dessert."],
		["Wren", "That mouth is HUGE. If she opens it wide... I bet a bomb would give her a REALLY bad tummy ache."],
		["Squall", "I'm STRINGY! I'm all beak! ...Kid. When she opens that big mouth? Give her something SPICY. Bombs. I mean bombs."],
	])
	Cine.end()
	if is_instance_valid(boss):
		boss.wake()


func on_boss_phase(phase: int) -> void:
	Music.set_boss_phase(phase)
	match phase:
		2:
			await _say([
				["Petunia", "*hic* ...Excuse me. Pardon. That was NOT a breath mint."],
				["Petunia", "Children! Mummy needs HELP!"],
				["Squall", "She has KIDS?! Oh, that's horrifying. Aim for the open mouth again, kid!"],
			])
			spawn_minions()
		3:
			await _say([
				["Petunia", "*HIC* ...FINE. You like bombs so much? HAVE SOME OF MINE!"],
				["Wren", "She's spitting BOMBS now?! ...Wait. If I pick them up, I can feed them right back to her!"],
				["Squall", "She's spitting BOMBS now?! ...Wait. Wren. Pick 'em up and feed 'em BACK. It's recycling!"],
			])


func spawn_minions() -> void:
	for p in [Vector3(-7, 0, ARENA_Z + 4), Vector3(7, 0, ARENA_Z + 4)]:
		minions.append(Enemies.snapbulb(self, p))


func on_boss_beaten() -> void:
	Game.set_flag("tw_boss")
	Game.set_flag("boss_active", false)
	for m in minions:
		if is_instance_valid(m):
			m._die()
	minions.clear()
	var bs: Node3D = boss
	boss = null
	Music.stinger("item_get")
	Cine.begin(self)
	Cine.boss_auto(bs, ["Petunia"], 14.0, 2.5)
	await _say([
		["Petunia", "I was going to... bloom... so... BEAUTIFULLY..."],
		["★", "Petunia droops, flops and wilts into a sad heap of petals. A wisp of Gloam slithers out of her roots and fizzles away into nothing."],
		["Squall", "She's not dead, relax. She's just... composting. Thinking about her choices."],
		["Petunia (muffled)", "...rude..."],
	])
	Cine.end()
	_after_boss_props()
	door_exit.open()
	door_arena.open(false, false)
	if is_instance_valid(fern_cage):
		var tw := create_tween()
		tw.tween_property(fern_cage, "position:y", -3.0, 0.8).set_trans(Tween.TRANS_BACK)
		tw.tween_callback(func(): fern_cage.visible = false)
	if is_instance_valid(fern):
		fern.important = true
	Game.set_objective("Go through the door behind Petunia and look for Rook")


func _process(_delta: float) -> void:
	if gate_flower and gate_flower.dormant and Game.flag("keeps_open"):
		gate_flower.set_dormant(false)
	var p = Game.player
	if p == null or p.in_boat:
		return
	if keep_node and not Game.flag("tw_gate_hint") and Game.flag("keeps_open") and not Game.flag("tw_open") and p.global_position.distance_to(keep_node.to_global(Vector3(0, 0, 8))) < 12.0 and Game.lock_count == 0:
		Game.set_flag("tw_gate_hint")
		if Game.flag("squall_joined"):
			_say([
				["Squall", "Ugh. Brambles. Big, black, Gloam-y brambles. Wait... see that flower by the gate? The one shaped like a BOMB?"],
				["Squall", "Pick it with " + Game.btn("interact") + ", then throw it at the thorns with " + Game.btn("interact") + " again. Or don't, and hug it. Your call. (Don't hug it.)"],
			])
		else:
			_say([
				["Wren", "Brambles everywhere... wait. That flower by the gate looks EXACTLY like a bomb. With a fuse and everything."],
				["Wren", "Maybe if I pick it " + Game.btn("interact") + " and throw it " + Game.btn("interact") + " at the thorns... from a SAFE distance."],
			])
	var lp: Vector3 = to_local(p.global_position)
	if absf(lp.y) < 8.0 and absf(lp.x) < 30.0 and p.is_on_floor():
		for i in range(checkpoints.size() - 1, reached, -1):
			if lp.z < checkpoints[i].z + 0.5:
				reached = i
				break


func _on_fall(b: Node) -> void:
	if b != Game.player:
		return
	var cp: Vector3 = to_global(checkpoints[reached])
	b.last_safe = cp
	b.global_position = cp
	b.velocity = Vector3.ZERO
	Game.rig.snap()
	Game.hud.toast(["A big leafy vine catches you and flings you back up. Thwip!", "The bramble catches you. It looks smug about it.", "Boing! Back to safety. Mind the edges!"].pick_random())
	Game.damage(1)


## Fade out, move Wren into (or out of) the keep, fade back in.
func warp(inside: bool) -> void:
	Game.lock()
	Sfx.play("sail")
	var h = BombScript.held()
	if h:
		h.queue_free()
	await Game.hud.fade(1.0, 0.5)
	var p = Game.player
	var to: Vector3 = entry_point() if inside else outside_point()
	p.global_position = to
	p.velocity = Vector3.ZERO
	p.last_safe = to
	if inside:
		reached = 0
	Game.rig.snap()
	await get_tree().create_timer(0.25).timeout
	await Game.hud.fade(0.0, 0.5)
	Game.unlock()
	if inside and not Game.flag("tw_entered"):
		Game.set_flag("tw_entered")
		Game.set_objective("Explore Thornwood Keep and find Rook")
		Cine.begin(self)
		Cine.establish(-global_basis.z)
		await _say([["Wren", "Whoa... a whole garden, up above the clouds!"]])
		Cine.face(p.model, 2.6, 1.25, -0.6)
		await _say([["Squall", "A garden that BITES. I can hear it chewing. Stay close to the bird, kid."]])
		Cine.end()
	elif not inside and Game.flag("tw_boss") and not Game.flag("tw_done"):
		await victory()


func victory() -> void:
	Game.lock()
	var eye_pos: Vector3 = keep_node.to_global(Vector3(0, 14, 2.2))
	# cine agent: look up at the Keep's eye as the seal bursts, then stage the banter
	Cine.begin(self)
	Cine.keep_auto(eye_pos)
	var wp0: Vector3 = Game.player.global_position
	Cine.dolly(wp0 + (wp0 - eye_pos).normalized() * 6.0 + Vector3(0, 1.0, 0), wp0 + (wp0 - eye_pos).normalized() * 4.0 + Vector3(0, 0.8, 0), eye_pos + Vector3(0, -4, 0), eye_pos, 2.0, 55.0, 42.0)
	for i in 4:
		Cine.shake(0.15, 0.25)
		PropsScript.fx_burst(eye_pos + Vector3(randf_range(-3, 3), randf_range(-2, 2), 0), [Color("fff3a0"), Color("b8e0a0"), Color("ff7fb0")].pick_random(), 14)
		PropsScript.fx_burst(keep_node.to_global(Vector3(randf_range(-3, 3), randf_range(2, 9), 3)), Color("fff3a0"), 12)
		Sfx.play("glass", 0.05, 2.0)
		await get_tree().create_timer(0.3).timeout
	_eye_dark()
	Cine.flash(Color(1, 0.97, 0.85), 0.55, 0.7)
	Cine.shake(0.3, 0.5)
	Music.stinger("victory")
	Game.unlock()
	var lines := [
		["★", "With Petunia wilted, the Gloam loses its grip on Thornwood! Its evil eye flickers... and goes dark. The brambles on the walls burst into ordinary, harmless roses."],
		["Old Rudder (from the shore)", "WREN! You're alive! I mean. Hrmph. Obviously. I was NOT pacing. Boats can't pace."],
	]
	if Game.has("compass"):
		lines.append_array([
			["Wren", "Old Rudder... Rook found this. It was Grandpa's."],
			["Old Rudder", "...That's Alder's compass. Your grandfather's. I'd know that dented brass anywhere."],
			["Old Rudder", "He lost it the night we sailed into the Gloam. Fifty years ago. We never talked about that night. Not to Oona. Not to anyone."],
			["Wren", "You KNEW? You knew Grandpa fought the Gloam and you never SAID?"],
			["Old Rudder", "...Some stories are heavy, girl. I was waiting until you were strong enough to carry one. ...Looks like you are."],
			["Squall", "Wow. The bathtub has FEELINGS."],
			["Old Rudder", "I will capsize you, bird."],
		])
	lines.append_array([
		["Wren", "Rook's not here anymore. The Gloamwing keeps moving him. But he left me Grandpa's compass, and a message: the Gloam wants the Sigils."],
		["Old Rudder", "Then we get them first. Hrmph. I'm still not climbing a beanstalk."],
	])
	await _say(lines)
	Cine.end()
	Game.set_flag("tw_done")
	if Game.flag("squall_joined") and (Game.slot_item == "" or Game.slot_item in ["pebble", "receipt", "portrait"]):
		Game.slot_item = "squall"
		Game.stats_changed.emit()
	await Story.keep_cleared("thornwood")


## Grandpa's compass (the "compass" item).
static func compass_hint() -> void:
	var lines: Array = []
	var target := ""
	if Game.flag("citadel_risen"):
		target = "the churning sea southeast of Windmere, where the Citadel rose. It's practically vibrating."
	else:
		var best := 1e9
		var p = Game.player
		for k in Story.remaining():
			var c: Vector2i = Story.CELLS[k]
			var d: float = p.global_position.distance_to(Game.cell_center(c.x, c.y)) if p else 0.0
			if d < best:
				best = d
				target = Story.NAMES[k] + ". Toward the Gloam."
	lines.append("The needle never points north. Right now it swings toward " + target)
	lines.append("On the back, scratched in tiny letters: \"A.  -  For whoever needs to find their way home.\"")
	lines.append("The lid is dented, like someone once used it to bonk something. Hard. Grandpa?")
	Game.say([["Grandpa's Compass", lines[0] if randf() < 0.6 else lines.pick_random()]])


func debug_views() -> Array:
	return [
		{"name": "30_tw_gate", "pos": outside_point() + Vector3(0, 0.5, 0), "yaw": keep_node.global_rotation.y, "pitch": -0.15},
		{"name": "31_tw_landing", "pos": to_global(Vector3(0, 0.5, 4)), "yaw": 0.0, "pitch": -0.2, "items": ["bombs"]},
		{"name": "32_tw_court", "pos": to_global(Vector3(0, 0.5, -16)), "yaw": 0.0, "pitch": -0.25},
		{"name": "33_tw_switch", "pos": to_global(Vector3(-1, 0.5, -46.5)), "yaw": 0.2, "pitch": -0.2},
		{"name": "34_tw_ironthorn", "pos": to_global(Vector3(3, 0.5, -80)), "yaw": 0.15, "pitch": -0.1},

		{"name": "35_tw_arena", "pos": to_global(Vector3(0, 0.5, -109)), "yaw": 0.0, "pitch": -0.1},
		{"name": "36_tw_cell", "pos": to_global(Vector3(0, 0.5, -146)), "yaw": 0.0, "pitch": -0.2},
	]


# ====================================================================== pieces

class BrambleGate extends StaticBody3D:
	var keep
	var interact_radius := 4.5
	var cs: CollisionShape3D
	var clump: Node3D
	var hint_t := -10.0

	func _ready() -> void:
		add_to_group("interactable")
		clump = Node3D.new()
		add_child(clump)
		Toon.box(clump, Vector3(6, 10, 0.5), Color("1f2a18"), Vector3(0, 5, 0))
		Toon.bramble(clump, Vector3(0, 0, 0.4), Vector3(6.4, 10.0, 1.2))
		for i in 6:
			var a := i * PI / 5.0
			Toon.cyl(clump, 0.25, 0.4, 7.0, Color("2b3a22"), Vector3(cos(a) * 2.4, 4.0 + sin(a) * 2.5, 0.6), Vector3(0, 0, rad_to_deg(a) + 90), true, 6)
		var eye := Toon.ball(clump, 0.4, GLOAM, Vector3(0, 6.5, 0.8), Vector3(1.4, 1, 0.5))
		eye.material_override = Toon.mat(GLOAM.lightened(0.3), false, 1.8)
		cs = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(6, 10, 1.2)
		cs.shape = sh
		cs.position = Vector3(0, 5, 0.2)
		add_child(cs)
		if Game.flag("tw_open"):
			_opened_look()

	func can_interact() -> bool:
		return not Game.flag("tw_open")

	func get_prompt() -> String:
		return "Examine the brambles"

	func interact() -> void:
		var lines := [["The Bramble Gate", "Black brambles, thick as a ship's rope, choke the gate. The thorns twitch when you get close."]]
		if not Game.flag("keeps_open"):
			lines.append(["Wren", "There's a flower by the gate, but it's shut tight and wrapped in Gloam. Maybe someone in Windmere knows what's going on with these Keeps..."])
		elif Game.flag("squall_joined"):
			lines.append(["Squall", "The bomb flower, kid. Pick it " + Game.btn("interact") + ", throw it " + Game.btn("interact") + ". Plants vs. explosions. Explosions win."])
		else:
			lines.append(["Wren", "That flower by the gate looks like a bomb. Pick it " + Game.btn("interact") + ", throw it " + Game.btn("interact") + "... and stand WELL back."])
		Game.say(lines)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if Game.flag("tw_open"):
			return
		if how != "bomb":
			if Game.now() - hint_t > 4.0:
				hint_t = Game.now()
				Sfx.play("blip")
				Game.hud.toast("The thorns just bend and snap back. Swords won't cut it. Something with a BOOM might.")
			return
		Game.set_flag("tw_open")
		var tw := create_tween()
		tw.tween_property(clump, "scale", Vector3(1.1, 0.01, 1.1), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		PropsScript.fx_burst(global_position + Vector3(0, 4, 1), Color("2b3a22"), 18)
		PropsScript.fx_burst(global_position + Vector3(0, 6, 1), Color("ff9a3a"), 12)
		cs.set_deferred("disabled", true)
		await tw.finished
		_opened_look()
		keep.on_gate_burnt()

	func _opened_look() -> void:
		clump.visible = false
		cs.disabled = true


## The giant bramble stalk: climb up into the keep, or slide back down.
class Stalk extends Node3D:
	var keep
	var inside := true
	var interact_radius := 2.6
	var t := 0.0
	var vine: Node3D

	func _ready() -> void:
		add_to_group("interactable")
		vine = Node3D.new()
		add_child(vine)
		Toon.cyl(vine, 0.5, 0.7, 0.3, Color("4a3a24"), Vector3(0, 0.15, 0))
		for i in 5:
			var y := 0.6 + i * 1.1
			Toon.cyl(vine, 0.32, 0.36, 1.2, Color("3d6b2c"), Vector3(sin(i * 1.3) * 0.15, y, cos(i * 1.1) * 0.15), Vector3(sin(i) * 8.0, 0, cos(i) * 8.0))
			Toon.ball(vine, 0.35, Color("4fa83d"), Vector3(0.45 * (1 if i % 2 == 0 else -1), y, 0.1), Vector3(1.4, 0.3, 0.8), false)
		var flower := Toon.ball(vine, 0.3, Color("ff7fb0"), Vector3(0, 6.0, 0), Vector3(1.3, 0.6, 1.3))
		flower.material_override = Toon.mat(Color("ff7fb0"), true, 0.6)

	func _process(delta: float) -> void:
		t += delta
		vine.rotation.y = sin(t * 0.8) * 0.15

	func can_interact() -> bool:
		return visible

	func get_prompt() -> String:
		return "Slide down the bramble stalk" if inside else "Climb the bramble stalk"

	func interact() -> void:
		keep.warp(not inside)


class BrambleWall extends StaticBody3D:
	var id := ""
	var size := Vector3(4.2, 4.6, 1.2)
	var iron := false
	var keep
	var hint_t := -10.0
	var burnt := false

	func _ready() -> void:
		var c := Color("1f3a1c") if not iron else Color("3a3f4a")
		Toon.box(self, Vector3(size.x, size.y, size.z * 0.5), c, Vector3(0, size.y * 0.5, 0))
		Toon.bramble(self, Vector3(0, 0, size.z * 0.3), Vector3(size.x, size.y, size.z * 0.6))
		Toon.bramble(self, Vector3(0, 0, -size.z * 0.3), Vector3(size.x, size.y, size.z * 0.6))
		for i in 7:
			var a := i * 0.9
			Toon.cyl(self, 0.0, 0.12, 0.55, Color("8a8f99") if iron else THORN, Vector3(cos(a) * size.x * 0.4, size.y * (0.15 + 0.12 * i), size.z * 0.5), Vector3(90, 0, 0), false, 6)
		if iron:
			Toon.sign_label(self, "IRONTHORN", Vector3(0, size.y + 0.6, 0), 40, Color("c9c3d6"))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position.y = size.y * 0.5
		add_child(cs)

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		if burnt:
			return
		if how != "bomb" or (iron and dmg < 8):
			if Game.now() - hint_t > 3.5:
				hint_t = Game.now()
				Sfx.play("blip")
				if iron and how == "bomb":
					Game.hud.toast("The Ironthorn shrugs off the blast. It looks... comfier, if anything. You need a BIGGER boom.")
				elif how != "arrow":
					Game.hud.toast("The thorns bend and snap right back. A bomb would clear these.")
			return
		burnt = true
		Game.set_flag(id)
		Sfx.play("break", 0.0, 2.0)
		PropsScript.fx_burst(global_position + Vector3(0, size.y * 0.5, 0), Color("2b3a22") if not iron else Color("8a8f99"), 18)
		PropsScript.fx_burst(global_position + Vector3(0, size.y * 0.6, 0), Color("ff9a3a"), 10)
		Game.hud.toast("The brambles crackle, shrivel and crumble away!" if not iron else "KA-BLOOM! The Ironthorn bursts apart like a rusty pinecone!")
		queue_free()


## A sleepy Gloam bud. Only a blast wakes it (it blooms and stays open).
class BombSwitch extends StaticBody3D:
	var callback: Callable
	var lit := false
	var bud: MeshInstance3D
	var bloom: Node3D
	var hint_t := -10.0

	func _ready() -> void:
		Toon.cyl(self, 0.15, 0.2, 0.9, HEDGE, Vector3(0, -0.45, 0))
		bud = Toon.ball(self, 0.55, GLOAM, Vector3(0, 0.25, 0), Vector3(0.9, 1.3, 0.9))
		bud.material_override = Toon.mat(GLOAM.lightened(0.2), true, 0.8)
		for sx in [-1.0, 1.0]:
			Toon.box(bud, Vector3(0.25, 0.04, 0.05), Color("161018"), Vector3(0.18 * sx, 0.1, 0.5), Vector3(0, 0, 10 * sx), false)
		bloom = Node3D.new()
		bloom.position.y = 0.3
		add_child(bloom)
		for i in 6:
			var a := i * TAU / 6.0
			Toon.ball(bloom, 0.35, Color("ffd23f"), Vector3(cos(a) * 0.5, 0, sin(a) * 0.5), Vector3(1.3, 0.3, 0.8))
		var core := Toon.ball(bloom, 0.3, Color("fff3a0"), Vector3(0, 0.1, 0))
		core.material_override = Toon.mat(Color("fff3a0"), false, 2.5)
		bloom.visible = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.8
		cs.shape = sh
		cs.position.y = 0.25
		add_child(cs)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if lit:
			return
		if how != "bomb":
			if Game.now() - hint_t > 3.0:
				hint_t = Game.now()
				Sfx.play("blip")
				Game.hud.toast("The bud snores. Zzz. It'll take a real BANG to wake it.")
			return
		set_lit(true)

	func set_lit(notify: bool) -> void:
		lit = true
		bud.visible = false
		bloom.visible = true
		if notify:
			Sfx.play("target", 0.0)
			PropsScript.fx_burst(global_position + Vector3(0, 0.4, 0), Color("ffd23f"), 12)
			if callback.is_valid():
				callback.call()


## The Big Bloom's rickety pillar: a blast at its base shakes the bloom loose
## (it drops, fizzing, for Wren to pick up). The Claw Glove is the neat way.
class ShakyPillar extends StaticBody3D:
	var bloom
	var hint_t := -10.0

	func _ready() -> void:
		Toon.add_mesh(self, Toon.cyl_mesh(1.3, 1.8, 7.0, 10), STONE, Vector3.ZERO)
		for i in 4:
			Toon.box(self, Vector3(0.1, 1.2, 0.08), Color("2b2238"), Vector3(cos(i * 1.7) * 1.55, -2.0 + i * 0.6, sin(i * 1.7) * 1.55), Vector3(0, -rad_to_deg(i * 1.7) + 90, 25), false)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.6
		sh.height = 7.0
		cs.shape = sh
		add_child(cs)
		set_meta("bomb_bounce", true)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if how != "bomb":
			if how == "sword" and Game.now() - hint_t > 3.0:
				hint_t = Game.now()
				Game.hud.toast("The pillar wobbles a tiny bit. It's cracked at the base... a BOOM might shake something loose.")
			return
		if bloom == null or not is_instance_valid(bloom) or not bloom.grown:
			return
		var tw := create_tween()
		tw.tween_property(self, "rotation:z", 0.06, 0.08)
		tw.tween_property(self, "rotation:z", -0.04, 0.1)
		tw.tween_property(self, "rotation:z", 0.0, 0.1)
		Game.hud.toast("The pillar shudders... and the Big Bloom tumbles down, fizzing! Grab it!")
		var b = BombScript.spawn(bloom._take(), Vector3(randf_range(-1, 1), 1.0, 2.5), 6.0, true)
		b.state = "fly"


## Rook's carving on the cell wall.
class Carving extends StaticBody3D:
	var keep
	var interact_radius := 2.8

	func _ready() -> void:
		add_to_group("interactable")
		Toon.box(self, Vector3(3.0, 2.4, 0.4), Color("8a8f7a"), Vector3(0, 1.4, 0))
		for i in 6:
			Toon.box(self, Vector3(randf_range(1.2, 2.4), 0.06, 0.05), Color("2b2238"), Vector3(randf_range(-0.3, 0.3), 2.2 - i * 0.28, 0.22), Vector3(0, 0, randf_range(-4, 4)), false)
		Toon.box(self, Vector3(0.3, 0.3, 0.05), Color("2b2238"), Vector3(1.0, 0.5, 0.22), Vector3(0, 0, 45), false)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(3.0, 2.4, 0.4)
		cs.shape = sh
		cs.position.y = 1.4
		add_child(cs)

	func get_prompt() -> String:
		return "Read the carving"

	func interact() -> void:
		keep.read_carving()


# ====================================================================== boss

## Petunia: a giant, posh, Gloam-rooted flower who is absolutely starving.
## Loop: she sways, tracks Wren and chomps. Every so often she opens her
## enormous mouth (AAAH): throw a bomb in! Gulp... BOOM, she flops down,
## dizzy: slash her face with the sword. Three phases:
##   1: chomps          2: + spits thorn seeds, calls two Snapbulbs
##   3: keeps her mouth shut, but spits her OWN bombs at Wren, then laughs
##      with her mouth wide open. Pick a bomb up and feed it back to her.
class Petunia extends Node3D:
	var keep
	var phase := 1
	var state := "dormant"   # dormant | idle | wind | chomp | back | open | spit | bombspit | gulp | stunned | rise | gone
	var t := 0.0
	var next_act := 2.5
	var face_hits := 0
	var hit_cd := 0.0
	var head: Node3D
	var head_area: Area3D
	var jaw_t: Node3D
	var jaw_b: Node3D
	var throat: MeshInstance3D
	var segs: Array = []
	var stars: Node3D
	var rest := Vector3(0, 5.2, 0.6)
	var lunge_to := Vector3.ZERO
	var head_from := Vector3.ZERO
	var opens := 0
	var clang_t := -10.0
	var bob := 0.0

	func _ready() -> void:
		add_to_group("bomb_eater")
		# roots + leaves
		for i in 6:
			var a := i * TAU / 6.0 + 0.3
			Toon.cyl(self, 0.25, 0.6, 5.0, Color("4a3a24"), Vector3(cos(a) * 2.6, 0.3, sin(a) * 2.6), Vector3(sin(a) * 80.0, 0, -cos(a) * 80.0), true, 7)
			var glow := Toon.ball(self, 0.3, GLOAM, Vector3(cos(a) * 3.6, 0.35, sin(a) * 3.6))
			glow.material_override = Toon.mat(GLOAM.lightened(0.3), false, 1.6)
		for sx in [-1.0, 1.0]:
			Toon.ball(self, 1.6, Color("4fa83d"), Vector3(1.8 * sx, 0.6, 0.6), Vector3(1.6, 0.25, 0.8))
		for i in 9:
			segs.append(Toon.ball(self, 0.65 - i * 0.03, Color("5a9a3a").darkened(0.05 * (i % 2)), Vector3.ZERO))
		head = Node3D.new()
		head.position = Vector3(0, 0.8, 0)
		add_child(head)
		# petals in a ring around the face, facing +Z
		for i in 10:
			var a := i * TAU / 10.0
			var pc := Color("e0457a") if i % 2 == 0 else Color("ff7fb0")
			Toon.ball(head, 0.95, pc, Vector3(cos(a) * 1.9, sin(a) * 1.9, -0.25), Vector3(1.0, 0.7, 0.35))
		Toon.cyl(head, 1.45, 1.45, 0.5, Color("ffd23f"), Vector3(0, 0, 0), Vector3(90, 0, 0))
		for sx in [-1.0, 1.0]:
			preload("res://scripts/char_models.gd").boss_eye(head, Vector3(0.6 * sx, 0.6, 0.47), Vector3(0.25 * sx, 0.0, 1.0), 0.3, 0.38, Color("b0306a"), sx, Vector2.ZERO)   # model agent
			for j in 3:
				Toon.box(head, Vector3(0.05, 0.22, 0.04), Color("161018"), Vector3(0.6 * sx + (j - 1) * 0.12, 0.98, 0.35), Vector3(0, 0, (j - 1) * -25.0), false)
			Toon.ball(head, 0.2, Color("ff9ab8"), Vector3(1.0 * sx, 0.2, 0.35), Vector3(1, 0.6, 0.4), false)
		throat = Toon.ball(head, 0.75, Color("3a1030"), Vector3(0, -0.45, 0.35), Vector3(1.1, 0.8, 0.6))
		throat.material_override = Toon.mat(Color("6a2a8a"), false, 1.2)
		jaw_t = Node3D.new()
		jaw_t.position = Vector3(0, -0.2, 0.4)
		head.add_child(jaw_t)
		jaw_b = Node3D.new()
		jaw_b.position = Vector3(0, -0.5, 0.4)
		head.add_child(jaw_b)
		Toon.ball(jaw_t, 0.9, Color("a8243a"), Vector3(0, -0.1, 0.15), Vector3(1.1, 0.25, 0.6))
		Toon.ball(jaw_b, 0.9, Color("8a1c30"), Vector3(0, 0.0, 0.15), Vector3(1.1, 0.25, 0.6))
		for i in 6:
			var x := -0.7 + i * 0.28
			Toon.cyl(jaw_t, 0.08, 0.0, 0.25, Color("f4efe2"), Vector3(x, -0.25, 0.5), Vector3.ZERO, false, 6)
			Toon.cyl(jaw_b, 0.0, 0.08, 0.25, Color("f4efe2"), Vector3(x, 0.12, 0.5), Vector3.ZERO, false, 6)
		head_area = Head.new()
		head_area.boss = self
		head.add_child(head_area)
		stars = Node3D.new()
		stars.position = Vector3(0, 2.4, 0)
		head.add_child(stars)
		for i in 4:
			var s := Toon.add_mesh(stars, Toon.prism_mesh(Vector3(0.45, 0.45, 0.1)), Color("ffd23f"), Vector3(cos(i * TAU / 4.0) * 1.4, 0, sin(i * TAU / 4.0) * 1.4), Vector3.ZERO, false)
			s.material_override = Toon.mat(Color("ffd23f"), false, 1.8)
		stars.visible = false
		Toon.sign_label(self, "Petunia", Vector3(0, 9.0, 0), 56, Color("ffb0d0"))
		head.scale = Vector3.ONE * 0.5
		_place_stem()

	func wake() -> void:
		if state == "dormant":
			Sfx.play("plant_chomp")
			_go("rise")

	func _go(s: String) -> void:
		state = s
		t = 0.0

	func mouth() -> Vector3:
		return head.to_global(Vector3(0, -0.35, 0.9))

	func _player_local() -> Vector3:
		var p = Game.target_near(global_position)
		if p == null:
			return Vector3(0, 0, 8)
		return to_local(p.global_position)

	func _place_stem() -> void:
		# Jolt only takes uniform scale on bodies: undo the head's squash on its hitbox
		if head_area and head.scale.x > 0.01 and head.scale.y > 0.01 and head.scale.z > 0.01:
			var u := (head.scale.x + head.scale.y + head.scale.z) / 3.0
			head_area.scale = Vector3(u / head.scale.x, u / head.scale.y, u / head.scale.z)
		var a := Vector3(0, 0.4, 0)
		var b := head.position
		var c := Vector3(0, b.y * 0.55, -1.6 + b.z * 0.3)
		for i in segs.size():
			var k := float(i + 1) / float(segs.size() + 1)
			segs[i].position = a.lerp(c, k).lerp(c.lerp(b, k), k)

	func _jaw(open: float) -> void:
		jaw_t.rotation.x = -open * 0.7
		jaw_b.rotation.x = open * 0.6
		throat.visible = open > 0.2

	func _process(delta: float) -> void:
		t += delta
		hit_cd -= delta
		bob += delta
		var pl := _player_local()
		var flat := Vector3(pl.x, 0, pl.z)
		match state:
			"dormant":
				head.position = Vector3(0, 0.9, 0.3)
				_jaw(0.0)
			"rise":
				var k := clampf(t / 1.2, 0.0, 1.0)
				head.position = Vector3(0, 0.9, 0.3).lerp(rest, k)
				head.scale = Vector3.ONE * lerpf(0.5, 1.0, k)
				_jaw(sin(k * PI) * 0.8)
				if k >= 1.0:
					next_act = randf_range(1.6, 2.4)
					_go("idle")
			"idle":
				_track(pl, delta)
				head.position = head.position.lerp(rest + Vector3(sin(bob * 1.3) * 0.5, sin(bob * 2.1) * 0.25, 0), 1.0 - exp(-4.0 * delta))
				_jaw(0.1 + sin(bob * 3.0) * 0.05)
				if t > next_act:
					_choose(flat)
			"wind":
				_track(pl, delta)
				head.position = head.position.lerp(rest + Vector3(0, 1.0, -1.5), 1.0 - exp(-8.0 * delta))
				_jaw(minf(1.0, t * 2.0))
				if t > 0.75:
					head_from = head.position
					var d := flat
					if d.length() > 8.0:
						d = d.normalized() * 8.0
					lunge_to = Vector3(d.x, 1.4, d.z)
					Sfx.play("plant_chomp", 0.05, 2.0)
					_go("chomp")
			"chomp":
				var k2 := clampf(t / 0.22, 0.0, 1.0)
				head.position = head_from.lerp(lunge_to, k2 * k2)
				_jaw(1.0 - k2)
				if k2 >= 1.0:
					var p = Game.target_near(head.global_position)
					if p and Game.can_act() and p.global_position.distance_to(head.global_position) < 2.8:
						Game.damage_body(p, 2 if phase == 1 else 3, head.global_position)
					Fx.dust(head.global_position - Vector3(0, 1.0, 0), 6, Color("8a7f64"), 0.5)
					_go("back")
			"back":
				if t > 0.5:
					head.position = head.position.lerp(rest, 1.0 - exp(-5.0 * delta))
				if t > 1.2:
					next_act = randf_range(1.2, 2.2) if phase > 1 else randf_range(1.8, 2.8)
					_go("idle")
			"open", "taunt":
				_track(pl, delta)
				head.position = head.position.lerp(Vector3(0, 3.4, 1.8) + Vector3(sin(bob * 2.0) * 0.3, 0, 0), 1.0 - exp(-5.0 * delta))
				_jaw(1.0)
				if t > (3.0 if state == "open" else 3.2):
					Game.hud.toast("Petunia: Mmmph. Nothing? How DISAPPOINTING." if state == "open" else "Petunia: Ha... ha... *cough* ...where was I?", 2.0)
					next_act = randf_range(1.5, 2.5)
					_go("idle")
			"spit":
				_track(pl, delta)
				_jaw(0.8)
				if int((t - delta) / 0.45) != int(t / 0.45) and t < 1.5:
					_spit_seed(pl)
				if t > 1.6:
					next_act = randf_range(1.0, 2.0)
					_go("idle")
			"bombspit":
				_track(pl, delta)
				_jaw(0.9)
				if int((t - delta) / 0.6) != int(t / 0.6) and t < 1.3:
					_spit_bomb(pl)
				if t > 1.4:
					Game.hud.toast("Petunia: AHAHAHAHA! Catch, darling!", 2.5)
					_go("taunt")
			"gulp":
				head.scale = Vector3(1.0 + sin(t * 30.0) * 0.06 + t * 0.2, 1.0 + t * 0.15, 1.0)
				_jaw(0.0)
				if t > 1.0:
					head.scale = Vector3.ONE
					Fx.explosion(head.global_position, 2.5)
					Sfx.play("explosion", 0.05)
					PropsScript.fx_burst(head.global_position, Color("ff7fb0"), 18)
					stars.visible = true
					face_hits = 0
					head_from = head.position
					var d2 := flat.normalized() * minf(flat.length(), 5.5) if flat.length() > 0.1 else Vector3(0, 0, 5)
					lunge_to = Vector3(d2.x, 1.3, d2.z)
					Fx.hitstop(0.1)
					Game.hud.toast("KA-BLOOMPH! Petunia flops over, dizzy! Slash her face!", 2.5)
					_go("stunned")
			"stunned":
				head.position = head.position.lerp(lunge_to, 1.0 - exp(-8.0 * delta))
				head.rotation.z = sin(t * 3.0) * 0.25
				stars.rotation.y += delta * 4.0
				_jaw(0.4)
				if t > 6.0:
					stars.visible = false
					head.rotation.z = 0.0
					Game.hud.toast("Petunia shakes the stars out of her petals. \"How RUDE.\"", 2.5)
					next_act = 1.5
					_go("back")
			"gone":
				head.position = head.position.lerp(Vector3(0, 0.8, 1.2), 1.0 - exp(-3.0 * delta))
				head.scale = head.scale.lerp(Vector3.ONE * 0.6, 1.0 - exp(-2.0 * delta))
				head.rotation.z = lerpf(head.rotation.z, 0.8, 1.0 - exp(-2.0 * delta))
				_jaw(0.2)
				if t > 2.5:
					queue_free()
		_place_stem()

	func _track(pl: Vector3, delta: float) -> void:
		if Vector2(pl.x, pl.z).length() < 0.5:
			return
		rotation.y += atan2(pl.x, pl.z) * (1.0 - exp(-3.0 * delta))

	func _choose(flat: Vector3) -> void:
		opens += 1
		if phase == 3:
			if opens % 2 == 0:
				Sfx.play("plant_chomp", 0.05, -2.0)
				_go("bombspit")
			else:
				_go("wind")
			return
		if opens % 3 == 0 or (opens % 3 == 2 and flat.length() > 6.0):
			Game.hud.toast("Petunia: AAAAAHHH... (her mouth is wide open!)", 2.0)
			_go("open")
		elif phase == 2 and opens % 3 == 1 and flat.length() > 4.0:
			_go("spit")
		else:
			_go("wind")

	func _spit_seed(pl: Vector3) -> void:
		var s := ThornSeed.new()
		Game.main.add_child(s)
		var from := mouth()
		s.global_position = from
		var target: Vector3 = to_global(pl) + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		var d := target - from
		var tt := 0.9
		s.vel = Vector3(d.x / tt, (d.y + 0.5 * 18.0 * tt * tt) / tt, d.z / tt)
		Sfx.play("arrow", 0.1, -2.0)

	func _spit_bomb(pl: Vector3) -> void:
		var from := mouth()
		var target: Vector3 = to_global(pl) + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
		var d := target - from
		var tt := 1.0
		var v := Vector3(d.x / tt, (d.y + 0.5 * 22.0 * tt * tt) / tt, d.z / tt)
		var b = BombScript.spawn(from, v, 3.4)
		b.set_meta("spit", true)
		Sfx.play("swing", 0.1)

	func try_swallow(b) -> bool:
		if state != "open" and state != "taunt":
			return false
		if b.state == "held" or b.global_position.distance_to(mouth()) > 2.6 or (b.has_meta("spit") and b.t < 1.2):
			return false
		Sfx.play("plant_chomp")
		Game.hud.toast("GULP!", 1.5)
		_go("gulp")
		return true

	func hit(dmg: int, how: String) -> void:
		if state == "stunned":
			if how == "sword":
				if hit_cd > 0.0:
					return
				hit_cd = 0.15
				face_hits += dmg
				Sfx.play("hit")
				PropsScript.fx_burst(head.global_position, Color("ff7fb0"), 8)
				if face_hits >= 4:
					stars.visible = false
					head.rotation.z = 0.0
					_next_phase()
			elif how == "arrow" and Game.now() - clang_t > 2.0:
				clang_t = Game.now()
				Game.hud.toast("The arrow pings off a petal. Get up close and use your sword!")
			return
		if state == "dormant" or state == "gone":
			return
		if Game.now() - clang_t > 3.0:
			clang_t = Game.now()
			Sfx.play("blip")
			if how == "bomb":
				Game.hud.toast(["Petunia: Ptoo! Darling, that tickles. Try my MOUTH.", "Petunia: *sneeze* Mind the petals!"].pick_random())
			else:
				Game.hud.toast("Petunia: Ha! These petals are LACQUERED, sweetie. Feed me a bomb first!")

	func _next_phase() -> void:
		phase += 1
		if phase > 3:
			_beaten()
			return
		opens = 0
		_go("back")
		keep.on_boss_phase(phase)

	func _beaten() -> void:
		preload("res://scripts/combat_fx.gd").finisher(head.global_position, Color("ffd0e8"))   # combat agent: finishing blow
		Sfx.play("enemy_die")
		PropsScript.fx_burst(head.global_position, Color("ff7fb0"), 24)
		PropsScript.fx_burst(global_position + Vector3(0, 1, 0), GLOAM, 18)
		remove_from_group("bomb_eater")
		head_area.remove_from_group("enemy")
		_go("gone")
		keep.on_boss_beaten()


class Head extends Area3D:
	var boss
	var lock_height := 0.0

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.9
		cs.shape = sh
		add_child(cs)

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		if boss and is_instance_valid(boss):
			boss.hit(dmg, how)


## A thorny seed Petunia spits in an arc. Stings on contact.
class ThornSeed extends Node3D:
	var vel := Vector3.ZERO
	var life := 3.0

	func _ready() -> void:
		Toon.ball(self, 0.25, Color("6b4423"), Vector3.ZERO)
		for i in 4:
			Toon.cyl(self, 0.0, 0.06, 0.3, Color("2b2238"), Vector3.ZERO, Vector3(i * 45.0, 0, 90), false, 4)

	func _process(delta: float) -> void:
		life -= delta
		vel.y -= 18.0 * delta
		global_position += vel * delta
		rotation.x += delta * 8.0
		var p = Game.target_near(global_position)
		if p and (p.global_position + Vector3(0, 0.9, 0)).distance_to(global_position) < 0.9:
			if Game.can_act():
				Game.damage_body(p, 1, global_position)
			queue_free()
			return
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + vel * delta + Vector3(0, -0.2, 0), 1)
		if life <= 0.0 or not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			Fx.dust(global_position, 3, Color("8a7f64"), 0.3)
			queue_free()
