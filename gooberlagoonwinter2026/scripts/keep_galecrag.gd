extends Node3D
## Galecrag Keep (NE): the first real dungeon. The Gloam's winds have torn the
## keep's upper halls into the sky, so the dungeon is a chain of floating crag
## rooms high above the keep island. The gate opens with the 3 Gale Feathers.
##
## Rooms (local -Z is "deeper"):
##   R0 Updraft Landing
##   R1 Hall of Eyes       - shoot two Gloam eyes with arrows
##   R2 Shell Court        - Shellbrutes + Puffgusts; chest with the Claw Glove
##   R3 Hook Gap           - timed eye opens the far door; zip across on rings;
##                           secret ring ledge with a chest
##   R4 Yank Hall          - block stuck in a corner: shove + yank onto the plate
##   R5 The Nest           - mini-boss: Thundertum, the Gloamwing's chick;
##                           Squall the seagull in a cage

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Grapple = preload("res://scripts/grapple.gd")
const Story = preload("res://scripts/story.gd")
const Cine = preload("res://scripts/cine.gd")   # cine agent: shared cutscene camera kit

const FEATHERS := ["feather_crowley", "feather_mushroom", "feather_whale"]
const ROCK := Color("5a5f73")
const FLOOR := Color("9aa0b5")
const FLOOR2 := Color("b7bccd")
const GLOAM := Color("4a3a8a")
const WIND := Color("8fe3ef")
const NEST_Z := -172.0

var keep_node: Node3D
var gate
var door1
var door2
var door3
var door4
var door_nest
var eyes: Array = []
var court_left := 0
var timed_eye
var block
var chick
var boss_started := false
var cage_door: Node3D
var squall_npc: Node3D
var exit_draft
var checkpoints: Array = []
var reached := 0


static func feathers() -> int:
	var n := 0
	for f in FEATHERS:
		if Game.flag(f):
			n += 1
	return n


func entry_point() -> Vector3:
	return to_global(Vector3(0, 0.4, 3))


func outside_point() -> Vector3:
	return keep_node.to_global(Vector3(0, 0.5, 8.5))


# ====================================================================== build

## Called by world_islands with the keep building (its +Z faces the hub; the
## gate sits at local (0, 0, 2.4)).
func setup(k: Node3D) -> void:
	keep_node = k
	gate = GaleGate.new()
	gate.keep = self
	gate.position = Vector3(0, 0, 2.4)
	k.add_child(gate)
	PropsScript.signpost(k, Vector3(5.5, 0, 9), "The Sealed Gate", [
		"A wall of swirling Gloam blocks the gate. Three feather-shaped hollows are carved into it.",
		"Scratched underneath: \"THE WIND REMEMBERS ITS FEATHERS.\"",
		"Underneath THAT, in different handwriting: \"Crowley wuz here.\"",
	], 0)
	if Game.flag("galecrag_done"):
		_eye_dark()


func _ready() -> void:
	set_meta("no_climb", true)   # dungeon walls stay puzzle walls (no climbing past doors)
	Game.set_flag("boss_active", false)
	_landing()
	preload("res://scripts/puzzle_galecrag.gd").build(self)   # optional: the Gale Chimney
	_hall_of_eyes()
	_shell_court()
	_hook_gap()
	_yank_hall()
	_nest()
	var kp := Area3D.new()
	kp.collision_layer = 0
	kp.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(140, 4, 300)
	cs.shape = sh
	kp.add_child(cs)
	kp.position = Vector3(0, -16, -95)
	add_child(kp)
	kp.body_entered.connect(_on_fall)


func _floating_rock(cx: float, cz: float, r: float) -> void:
	Toon.cyl(self, r, 1.0, 12.0, ROCK.darkened(0.15), Vector3(cx, -8.0, cz), Vector3.ZERO, true, 9)
	Toon.cyl(self, 2.0, 0.0, 6.0, ROCK.darkened(0.3), Vector3(cx + r * 0.3, -16.0, cz - r * 0.2), Vector3.ZERO, true, 7)


## A square room, floor top at y=0, rails on all sides with 4m gaps in the
## middle of the north / south walls when open_n / open_s.
func _room(cz: float, w: float, d: float, open_n: bool, open_s: bool, col: Color = FLOOR) -> void:
	Toon.solid_box(self, Vector3(w, 2, d), col, Vector3(0, -1, cz))
	_floating_rock(0, cz, minf(w, d) * 0.5)
	var hw := w * 0.5
	var hd := d * 0.5
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(1, 2.2, d), ROCK, Vector3(sx * (hw - 0.5), 1.1, cz))
	for side in [[-1.0, open_n], [1.0, open_s]]:
		var z: float = cz + side[0] * (hd - 0.5)
		if side[1]:
			var seg := (w - 4.0) * 0.5
			for sx in [-1.0, 1.0]:
				Toon.solid_box(self, Vector3(seg, 2.2, 1), ROCK, Vector3(sx * (2.0 + seg * 0.5), 1.1, z))
		else:
			Toon.solid_box(self, Vector3(w, 2.2, 1), ROCK, Vector3(0, 1.1, z))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_orb_post(Vector3(sx * (hw - 0.7), 0, cz + sz * (hd - 0.7)))


func _orb_post(p: Vector3) -> void:
	Toon.cyl(self, 0.35, 0.45, 5.0, ROCK.darkened(0.2), p + Vector3(0, 2.5, 0))
	var orb := Toon.ball(self, 0.45, GLOAM, p + Vector3(0, 5.3, 0))
	orb.material_override = Toon.mat(GLOAM.lightened(0.3), false, 1.6)


func _bridge(z0: float, z1: float) -> void:
	var len := absf(z1 - z0)
	var cz := (z0 + z1) * 0.5
	Toon.solid_box(self, Vector3(4.4, 1.2, len + 1.0), FLOOR2, Vector3(0, -0.6, cz))
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(0.4, 1.4, len + 1.0), ROCK, Vector3(sx * 2.4, 0.7, cz))


## A doorway with pillars and a lintel; returns its Door (null if id == "").
func _door(z: float, id: String):
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(1.2, 5, 1.4), ROCK.darkened(0.25), Vector3(sx * 2.6, 2.5, z))
	Toon.solid_box(self, Vector3(6.4, 1, 1.4), ROCK.darkened(0.25), Vector3(0, 5.5, z))
	var eye := Toon.ball(self, 0.35, Color("ffe04a"), Vector3(0, 5.5, z + 0.75), Vector3(1.6, 1, 0.4))
	eye.material_override = Toon.mat(Color("ffe04a"), false, 2.0)
	if id == "":
		return null
	var d := Door.new()
	d.id = id
	d.position = Vector3(0, 0, z)
	add_child(d)
	return d


func _ring(pos: Vector3, land: Vector3) -> void:
	var r := Grapple.HookRing.new()
	r.position = pos
	r.land = land
	add_child(r)


func _landing() -> void:
	_room(0, 16, 16, true, false, FLOOR2)
	checkpoints.append(Vector3(0, 0.4, 3))
	Toon.sign_label(self, "Galecrag Keep", Vector3(0, 7, -7), 90, Color("c9c0ff"))
	exit_draft = Updraft.new()
	exit_draft.keep = self
	exit_draft.position = Vector3(0, 0, 5.5)
	add_child(exit_draft)
	PropsScript.signpost(self, Vector3(4, 0, 2), "Weathered Plaque", [
		"GALECRAG KEEP. Once a lighthouse for the winds. Now a very rude castle in the sky.",
		"Fall off and the updraft will catch you. It will NOT catch your dignity.",
	], 200)
	for p in [Vector3(-5, 0, -4), Vector3(-6, 0, 4), Vector3(6, 0, -5)]:
		PropsScript.crate(self, p, "random", true)
	_bridge(-8, -14)
	_door(-8.3, "")


func _hall_of_eyes() -> void:
	var cz := -27.0
	_room(cz, 26, 26, true, true)
	checkpoints.append(Vector3(0, 0.4, -16))
	Toon.solid(self, Toon.cyl_mesh(1.4, 1.8, 7.0, 8), ROCK, Vector3(-8, 3.5, cz - 2))
	var e1 := EyeSwitch.new()
	e1.position = Vector3(-8, 7.6, cz - 2)
	e1.callback = _on_eye
	add_child(e1)
	var e2 := EyeSwitch.new()
	e2.position = Vector3(8, 6.5, cz - 12.6)
	e2.callback = _on_eye
	add_child(e2)
	Toon.solid_box(self, Vector3(3, 0.6, 1.4), ROCK.darkened(0.2), Vector3(8, 5.7, cz - 12.6))
	eyes = [e1, e2]
	PropsScript.signpost(self, Vector3(-3, 0, cz + 10), "Hall of Eyes", [
		"Two Gloam eyes watch this hall. They only blink for the swift and the pointy.",
		"(Hold {aim} to aim the bow and {fire} to shoot.)",
	], 180)
	door1 = _door(cz - 13.0, "gk_door1")
	if Game.flag("gk_door1"):
		for e in eyes:
			e.set_on(false)
	else:
		Enemies.puffgust(self, Vector3(-4, 1.4, cz - 4))
		Enemies.puffgust(self, Vector3(5, 1.4, cz + 2))
		preload("res://scripts/enemy_gloam.gd").bulwark(self, Vector3(4, 0.2, cz - 7))   # combat agent: shield-bearer
	_bridge(cz - 13, cz - 19)


func _on_eye() -> void:
	for e in eyes:
		if not e.lit:
			return
	if not door1.opened:
		Game.hud.toast("Both eyes squeeze shut. The door rumbles open!")
		door1.open()


func _shell_court() -> void:
	var cz := -59.0
	_room(cz, 26, 26, true, true)
	checkpoints.append(Vector3(0, 0.4, -48))
	PropsScript.signpost(self, Vector3(3, 0, cz + 10), "Shell Court", [
		"BEWARE THE SHELLBRUTES. Their shells are hard. Their heads are harder.",
		"A note is pinned beneath: \"roll into 'em and they flip like pancakes. big angry pancakes\"",
	], 180)
	for p in [Vector3(-10, 0, cz + 9), Vector3(10, 0, cz + 9), Vector3(-10, 0, cz - 9), Vector3(10, 0, cz - 9)]:
		PropsScript.crate(self, p, "random", true)
	door2 = _door(cz - 13.0, "gk_door2")
	if Game.flag("gk_door2"):
		_glove_chest(cz)
	else:
		court_left = 3
		for p in [Vector3(-5, 0.6, cz - 3), Vector3(5, 0.6, cz - 3)]:
			Enemies.shellbrute(self, p, _on_court_kill)
		Enemies.puffgust(self, Vector3(0, 1.4, cz - 7), _on_court_kill)
	_bridge(cz - 13, cz - 19)


func _on_court_kill() -> void:
	court_left -= 1
	if court_left == 0:
		Game.hud.toast("The court goes quiet. A chest appears, and the door groans open!")
		Sfx.play("chest", 0.0)
		_glove_chest(-59.0)
		door2.open()


func _glove_chest(cz: float) -> void:
	var c = PropsScript.chest(self, Vector3(0, 0, cz), "gk_glove", {"item": "grapple"}, 0)
	c.name = "GloveChest"


func _hook_gap() -> void:
	# near ledge z -78..-86, pit, pillar at -98, far ledge -110..-118
	var near_z := -82.0
	var far_z := -114.0
	Toon.solid_box(self, Vector3(26, 2, 8), FLOOR, Vector3(0, -1, near_z))
	Toon.solid_box(self, Vector3(26, 2, 8), FLOOR, Vector3(0, -1, far_z))
	_floating_rock(0, near_z, 6)
	_floating_rock(0, far_z, 6)
	Toon.solid(self, Toon.cyl_mesh(2.0, 1.2, 12.0, 8), FLOOR2, Vector3(0, -5.0, -98))
	_floating_rock(0, -98, 2.5)
	checkpoints.append(Vector3(0, 0.4, -80))
	checkpoints.append(Vector3(0, 1.4, -98))
	checkpoints.append(Vector3(0, 0.4, -112))
	for sx in [-1.0, 1.0]:
		for z in [near_z, far_z]:
			Toon.solid_box(self, Vector3(1, 2.2, 8), ROCK, Vector3(sx * 12.5, 1.1, z))
		Toon.solid_box(self, Vector3(9, 2.2, 1), ROCK, Vector3(sx * 6.5, 1.1, -78.5))
		Toon.solid_box(self, Vector3(9, 2.2, 1), ROCK, Vector3(sx * 6.5, 1.1, -117.5))
	Toon.box(self, Vector3(26, 0.2, 0.3), WIND, Vector3(0, 0.1, -86), Vector3.ZERO, false)
	Toon.box(self, Vector3(26, 0.2, 0.3), WIND, Vector3(0, 0.1, -110), Vector3.ZERO, false)
	# rings: one over the pillar, one over the far ledge
	_ring(Vector3(0, 4.8, -98.6), Vector3(0, -3.4, 0.6))
	_ring(Vector3(0, 4.0, -111.2), Vector3(0, -3.6, -0.8))
	# timed eye on the near side: shoot (or yank) it and the far door opens briefly
	Toon.solid(self, Toon.cyl_mesh(0.9, 1.2, 4.0, 8), ROCK, Vector3(9, 2.0, -84))
	timed_eye = EyeSwitch.new()
	timed_eye.position = Vector3(9, 4.6, -84)
	timed_eye.timed = 14.0
	timed_eye.callback = _on_timed_eye
	add_child(timed_eye)
	PropsScript.signpost(self, Vector3(-3, 0, -80), "Hook Gap", [
		"No bridge. No stairs. Just a long way down and some very shiny rings.",
		"The far door opens when the watching eye is shut, but only for a little while. The eye gets bored.",
	], 180)
	# secret: a high ledge on the left with its own ring and chest
	Toon.solid_box(self, Vector3(4, 1, 4), FLOOR2, Vector3(-10, 5.5, -90))
	_floating_rock(-10, -90, 1.8)
	_ring(Vector3(-10, 9.2, -90.6), Vector3(0, -3.2, 0.8))
	PropsScript.chest(self, Vector3(-10, 6.0, -91.2), "gk_secret", {"glass": 60}, 0)
	door3 = _door(-117.6, "gk_door3")
	_bridge(-118, -124)


func _on_timed_eye() -> void:
	if timed_eye.lit:
		if not door3.opened:
			door3.open(false, false)
			Game.hud.toast("The far door slides open... for now. Hurry across!")
	elif door3.opened:
		var p = Game.player
		if p and to_local(p.global_position).z < -117.0:
			door3.keep_open()
			return
		door3.close()
		Game.hud.toast("The eye pops back open. The far door slams shut!")


func _yank_hall() -> void:
	var cz := -136.0
	_room(cz, 26, 24, true, true)
	checkpoints.append(Vector3(0, 0.4, -126))
	var plate_pos := Vector2(-3, -136)
	var plate := Toon.cyl(self, 1.1, 1.1, 0.12, Color("ffd23f"), Vector3(plate_pos.x, 0.06, plate_pos.y), Vector3.ZERO, false)
	plate.material_override = Toon.mat(Color("ffd23f"), false, 0.8)
	block = ShoveBlock.new()
	block.id = "gk_door4"
	block.bounds = Rect2(-11.5, -146.5, 23, 19)
	block.plate = plate_pos
	block.callback = _on_plate
	block.position = Vector3(plate_pos.x, 0, plate_pos.y) if Game.flag("gk_door4") else Vector3(-11, 0, -146)
	add_child(block)
	PropsScript.signpost(self, Vector3(3, 0, -126), "Yank Hall", [
		"The door listens only to the weight of the golden plate.",
		"Bonk the block to shove it away. But a block stuck in a corner needs a different kind of friend. A grabby friend.",
	], 180)
	door4 = _door(cz - 12.0, "gk_door4")
	if not Game.flag("gk_door4"):
		Enemies.puffgust(self, Vector3(6, 1.4, cz + 4))
		Enemies.puffgust(self, Vector3(7, 1.4, cz - 7))
	PropsScript.crate(self, Vector3(9, 0, cz + 8), "arrows")
	PropsScript.crate(self, Vector3(9, 0, cz + 6), "heart")
	_bridge(cz - 12, cz - 18)


func _on_plate() -> void:
	if not door4.opened:
		Game.hud.toast("Click! The block settles on the plate and the door slides open.")
		door4.open()


func _nest() -> void:
	var cz := NEST_Z
	Toon.solid(self, Toon.cyl_mesh(17, 17, 2, 28), FLOOR, Vector3(0, -1, cz))
	_floating_rock(0, cz, 15)
	checkpoints.append(Vector3(0, 0.4, -157))
	for i in 28:
		var a := i * TAU / 28.0
		var p := Vector3(sin(a) * 16.6, 1.1, cz + cos(a) * 16.6)
		if absf(p.x) < 2.6 and p.z > cz:
			continue
		var w := Toon.solid_box(self, Vector3(3.9, 2.2, 1), ROCK, p)
		w.rotation.y = a
	# a giant messy nest of driftwood, with eggshell bits
	for i in 14:
		var a := i * TAU / 14.0
		Toon.cyl(self, 0.22, 0.25, 5.0, Color("a8743f"), Vector3(sin(a) * 5.0, 0.3 + (i % 2) * 0.3, cz + cos(a) * 5.0), Vector3(90, rad_to_deg(a) + 70, 0), false)
	for p in [Vector3(1.5, 0.2, 1.0), Vector3(-2.0, 0.2, -1.2)]:
		Toon.ball(self, 0.6, Color("eef6ff"), Vector3(p.x, 0.2, cz + p.z), Vector3(1, 0.5, 1))
	for p in [Vector3(-12, 0, cz + 6), Vector3(12, 0, cz + 6), Vector3(-12, 0, cz - 6), Vector3(12, 0, cz - 6)]:
		PropsScript.crate(self, p, "arrows", true)
	door_nest = _door(-154.6, "gk_nest_tmp")
	door_nest.open(true, false)
	# Squall's cage at the back of the nest
	var cage := Node3D.new()
	cage.position = Vector3(0, 0, cz - 12.5)
	add_child(cage)
	Toon.cyl(cage, 1.4, 1.4, 0.3, ROCK.darkened(0.3), Vector3(0, 0.15, 0))
	Toon.cyl(cage, 0.3, 1.6, 0.8, GLOAM, Vector3(0, 3.4, 0))
	cage_door = Node3D.new()
	cage.add_child(cage_door)
	for i in 10:
		var a := i * TAU / 10.0
		Toon.cyl(cage_door, 0.06, 0.06, 3.0, Color("2b2238"), Vector3(sin(a) * 1.3, 1.65, cos(a) * 1.3), Vector3.ZERO, false)
	var gull := Node3D.new()
	gull.position = Vector3(0, 0.3, 0)
	gull.scale = Vector3.ONE * 1.1
	cage.add_child(gull)
	Grapple.gull_model(gull)
	squall_npc = gull
	if Game.flag("squall_joined"):
		cage.visible = false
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
	trig.body_entered.connect(_on_nest_enter)
	if not Game.flag("gk_boss"):
		chick = Thundertum.new()
		chick.position = Vector3(0, 0.2, cz - 2)
		chick.keep = self
		add_child(chick)
	else:
		_after_boss_props()


func _after_boss_props() -> void:
	PropsScript.container(self, Vector3(0, 0.6, NEST_Z), "c_galecrag")
	var d := Updraft.new()
	d.keep = self
	d.position = Vector3(5, 0, NEST_Z - 8)
	add_child(d)


func _on_nest_enter(b: Node) -> void:
	if b != Game.player or boss_started or Game.flag("gk_boss") or chick == null:
		return
	start_boss()


func start_boss() -> void:
	boss_started = true
	door_nest.close()
	Game.set_flag("boss_active", true)
	# cine agent: speaker-driven shots (Thundertum over Wren's shoulder, close-ups)
	Cine.begin(self)
	Cine.sting("danger")
	Cine.boss_auto(chick, ["Thundertum", "???"], 16.0, 3.0)
	await Game.say([
		["???", "PSST! Hey! You! Over here, in the cage! The one that smells like regret!"],
		["Seagull", "Name's Squall. Don't stare, it's rude. Also? Don't. Move. HE's waking up."],
		["???", "...bwaaAAAK?"],
		["★", "Something ENORMOUS rises out of the nest. It's fluffy. It's lopsided. It's wearing half an eggshell as a hat."],
		["Squall", "That's the Gloamwing's kid. I call him Thundertum. Huge. Fluffy. Brain the size of a pea. A small pea. A disappointing pea."],
		["Thundertum", "BWEEK! BWEEK BWEEK!"],
		["Squall", "Translation: 'Is that a snack?'"],
		["Wren", "I am NOT a snack!"],
		["Thundertum", "BWAAAAK! *happy flapping*"],
		["Squall", "Translation: 'Is that a snack I can PLAY with first?' ...Kid, he flies. You don't. Shoot him outta the sky, or yank him down with that claw. Then BONK him while he's seeing stars!"],
	])
	Cine.end()
	if is_instance_valid(chick):
		chick.wake()


func on_chick_round(round_left: int) -> void:
	var lines := [
		"Squall: Translation: 'OW. That was my FAVORITE head.'",
		"Squall: Translation: 'Mom said I'm allowed to eat anything I can catch.' ...Don't get caught.",
		"Squall: He's getting cranky. Cranky is good. Cranky is TIRED.",
	]
	Game.hud.toast(lines[clampi(2 - round_left, 0, 2)], 4.0)


func on_chick_beaten() -> void:
	Game.set_flag("gk_boss")
	Game.set_flag("boss_active", false)
	var ck: Node3D = chick
	chick = null
	Music.stinger("item_get")
	Cine.begin(self)
	Cine.boss_auto(ck, ["Thundertum"], 14.0, 2.5)
	if ck != null and is_instance_valid(ck):
		Cine.emote(ck, "sad", 3.0)
	await Game.say([
		["Thundertum", "Bwa... bwaaaa... *sniffle*"],
		["Squall", "Translation: 'I'm telling my MOM.' ...Yeah. That's the part that worries me."],
		["★", "Thundertum flaps off into the clouds, wobbling like a pillow in a hurricane. Something shiny falls out of its fluff."],
	])
	Game.lock()   # held while the cage opens: the beat isn't over until Squall has joined (no save, no wandering off)
	Cine.end()
	_after_boss_props()
	door_nest.open(false, false)
	var tw := create_tween()
	tw.tween_property(cage_door, "position:y", 3.4, 0.6).set_trans(Tween.TRANS_BACK)
	await tw.finished
	Game.unlock()
	await Game.say([
		["Squall", "FINALLY. Three days in there. The room service was terrible and the room was a BIRD."],
		["Wren", "Have you seen my brother? Rook? Messy hair, carries a bow, terrible jokes?"],
		["Squall", "The kid who kept calling the chick 'Captain Nugget'? Yeah. Loud. Brave. Bad at whistling."],
		["Squall", "The Gloamwing hauled him off two nights ago. It keeps moving him, keep to keep, like it's showing him OFF to something."],
		["Squall", "Every time it flew in, it squawked about the Sigils. Three Keeps, three Wind Sigils, and some 'Citadel' that wakes up when they're together. Creepy bird. Bad breath."],
		["Squall", "Rook said if a scowly girl with a telescope ever showed up, I should tell her: 'Don't you dare quit.'"],
		["Wren", "...That's Rook."],
		["Squall", "Great. Lovely. Very touching. I'm coming with you, by the way. You clearly need adult supervision."],
		["Wren", "You're a SEAGULL."],
		["Squall", "An ADULT seagull."],
	])
	squall_npc.get_parent().visible = false
	Game.set_flag("squall_joined")
	await Game.give_item("squall")
	Grapple.attach_visuals()
	Game.set_objective("Grab the Gem Container, then ride the updraft out of Galecrag Keep")


func _process(_delta: float) -> void:
	var p = Game.player
	if p == null or p.in_boat:
		return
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
	Game.hud.toast(["Whoosh! The updraft blows you back up.", "The wind catches you. It looks disappointed in you.", "Fwoomp! Back to safety. Mind the edges!"].pick_random())
	Game.damage(1)


## Fade out, move Wren into (or out of) the keep, fade back in.
func warp(inside: bool) -> void:
	Game.lock()
	Sfx.play("sail")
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
	if inside and not Game.flag("gk_entered"):
		Game.set_flag("gk_entered")
		Game.set_objective("Explore Galecrag Keep and find Rook")
		Cine.begin(self)
		Cine.establish(-global_basis.z)
		await Game.say([["Wren", "Whoa. The whole top of the keep is... floating?!"]])
		Cine.face(p.model, 2.4, 1.15, 0.45)
		await Game.say([["Wren", "The Gloam's wind tore it right off. Rook, I'm coming!"]])
		Cine.end()
	elif not inside and Game.flag("gk_boss") and not Game.flag("galecrag_done"):
		await victory()


func unseal() -> void:
	Game.lock()
	Music.stinger("item_get")
	gate.feathers_glow()
	await get_tree().create_timer(0.8).timeout
	Game.unlock()
	var lines: Array = [["★", "The Gloam seal is thin and cracked, like it's already given up. You push your hand into it..."]]
	if feathers() >= 3:
		lines.append(["★", "...and the three Gale Feathers in your bag hum along with the wind. WHOOOOSH! The Gloam is blown apart like a dandelion!"])
	else:
		lines.append(["★", "...and the wind behind it pushes back, then gives way. WHOOOOSH! The Gloam is blown apart like a dandelion!"])
	await Game.say(lines)
	Game.set_flag("galecrag_open")
	gate.open_up()
	await Game.say([
		["Wren", "It's open! ...and there's wind pouring UP out of the gate. Straight up."],
		["Old Rudder (from the shore)", "Don't you DARE ask me to fly. I am a boat of the SEA."],
	])
	Game.set_objective("Step into the updraft at Galecrag Keep's gate")


func _eye_dark() -> void:
	if keep_node and keep_node.has_meta("eye"):
		var eye: MeshInstance3D = keep_node.get_meta("eye")
		eye.material_override = Toon.mat(Color("2b2f45"), true, 0.0)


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
		PropsScript.fx_burst(eye_pos + Vector3(randf_range(-3, 3), randf_range(-2, 2), 0), [Color("fff3a0"), Color("c9c0ff"), WIND].pick_random(), 14)
		PropsScript.fx_burst(keep_node.to_global(Vector3(randf_range(-3, 3), randf_range(2, 9), 3)), Color("fff3a0"), 12)
		Sfx.play("glass", 0.05, 2.0)
		await get_tree().create_timer(0.3).timeout
	_eye_dark()
	Cine.flash(Color(1, 0.97, 0.85), 0.55, 0.7)
	Cine.shake(0.3, 0.5)
	Music.stinger("victory")
	Game.unlock()
	await Game.say([
		["★", "With Thundertum gone, the Gloam loses its grip on Galecrag! The last of the seal shatters into a million sparkles... and the Keep's evil eye goes dark."],
		["Old Rudder (from the shore)", "Hrmph. Well. I SUPPOSE that calls for a victory shanty. Ahem."],
		["Old Rudder", "♪ Ohhh the bird was BIG, and the bird was DUMB... ♪"],
		["Old Rudder", "♪ ...and Wren went BONK on its fluffy... TUM... ♪"],
		["Old Rudder", "♪ Yo ho, yo ho... something something... the end. ♪"],
		["Squall", "That was the worst thing I have ever heard. And I once heard a whale with hiccups."],
		["Old Rudder", "WHO is THAT. Why is there a SEAGULL on my captain?!"],
		["Squall", "Relax, bathtub. I'm the brains of this operation now."],
		["Old Rudder", "BATHTUB?! I am a vessel of DISTINCTION!"],
		["Squall", "You're a vessel of SPLINTERS."],
		["Wren", "Okay! OKAY. Squall says the Gloamwing keeps moving Rook between the Keeps. And it wants the Sigils. So we get them first. Together. Nicely."],
		["Squall & Old Rudder", "...Hmph."],
	])
	Cine.end()
	Game.set_flag("galecrag_done")
	if Game.slot_item == "" or Game.slot_item in ["pebble", "receipt", "portrait"]:
		Game.slot_item = "squall"
		Game.stats_changed.emit()
	await Story.keep_cleared("galecrag")


## Squall's progress-aware hints (the "squall" item).
static func squall_hint() -> void:
	var lines: Array = []
	var in_tw: bool = Game.flag("tw_open") and not Game.flag("tw_done")
	if Game.flag("citadel_risen"):
		lines.append("The big scary castle, kid. The Citadel. Rook's in there. I can FEEL it in my feathers. Which are still singed, by the way.")
	elif not in_tw:
		lines.append("Keeps still standing: " + Story.remaining_text() + ". Pick one. I'll complain about all of them equally.")
		if not Game.flag("sigil_thornwood"):
			lines.append("Thornwood, top-left of the chart. There's a flower by the gate shaped like a BOMB. Pick it, throw it at the brambles. Plants hate that. I love it.")
	if Game.has("bombs") and (not Game.flag("sec_home_stash") or not Game.flag("sec_0_1") or not Game.flag("sec_2_0")):
		lines.append("Cracked rocks, kid. Lantern Rock. Frostbite Islet. Even that boring home island of yours. You have BOMBS. Use them.")
	if not in_tw:
		pass
	elif Game.flag("tw_boss"):
		lines.append("Rook's cell is through the door behind the wilted lady. Read the wall, grab the chest, slide down the stalk.")
	elif Game.flag("tw_w3"):
		lines.append("Petunia. Big mouth. When she opens it, throw a bomb in. Then slash her face while she's dizzy. Do I need to draw you a diagram?")
	elif Game.flag("tw_door2"):
		lines.append("Ironthorn laughs at normal bombs. Yank the Big Bloom off that pillar with your claw, or bomb the pillar till it drops. Then give the wall a REAL hug. A bomb hug.")
	elif Game.has("bombs"):
		lines.append("Two sleepy buds. The high one: shoot the bomb flower next to it. The caged one: get on the platform and roll a bomb down the ramp. Physics, kid.")
	elif Game.flag("tw_entered"):
		lines.append("Snapbulbs hide in the dirt. Let 'em pop up, THEN bonk 'em. Something in that courtyard smells like gunpowder and treasure.")
	else:
		lines.append("The stalk, kid. Climb the giant bramble stalk at the gate. I'll be on your shoulder, judging you.")
	if Game.glass >= 120 and not Game.flag("c_shop"):
		lines.append("You've got enough {cur} for Kettle's Gem Container. Just saying. I'm not your mom. I'm better.")
	if not Game.flag("c_lonely_palm"):
		lines.append("There's a palm out there all by itself. Lonely palms always hide something. It's a whole thing with palms.")
	lines.append("Fun fact: Old Rudder snores. Boats shouldn't be able to snore. And yet.")
	lines.append("I've seen cleaner barnacles than that boat. I've seen cleaner barnacles ON that boat.")
	lines.append("Rook used to feed me crusts at the lighthouse. Don't tell anyone. I have a reputation.")
	if Game.has("bombs"):
		lines.append("You can lob bombs from the boat, you know. Those bramble mines near Thornwood? Bye-bye mines.")
		lines.append("If you hold a bomb too long it goes off IN YOUR HANDS. Near MY FACE. Throw. It. AWAY.")

	var pick: String = lines[0] if randf() < 0.5 else lines.pick_random()
	Game.say([["Squall", pick]])


# ====================================================================== pieces

class GaleGate extends StaticBody3D:
	var keep
	var interact_radius := 4.5
	var seal: MeshInstance3D
	var cs: CollisionShape3D
	var sockets: Array = []
	var draft: MeshInstance3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("interactable")
		seal = Toon.box(self, Vector3(6, 10, 0.6), GLOAM, Vector3(0, 5, 0))
		seal.material_override = Toon.mat(GLOAM.lightened(0.15), false, 1.8)
		cs = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(6, 10, 1)
		cs.shape = sh
		cs.position = Vector3(0, 5, 0)
		add_child(cs)
		for i in 3:
			var s := Toon.box(self, Vector3(0.5, 1.4, 0.2), Color("2b2238"), Vector3(-1.6 + i * 1.6, 6.0, 0.4), Vector3(0, 0, 20 - i * 20), false)
			sockets.append(s)
		draft = Toon.cyl(self, 2.2, 2.6, 10.0, WIND, Vector3(0, 5, 1.0), Vector3.ZERO, false)
		draft.material_override = Toon.mat(WIND, false, 1.2)
		draft.transparency = 0.6
		if Game.flag("galecrag_open"):
			_opened_look()
		else:
			draft.visible = false
		refresh()

	func refresh() -> void:
		for i in 3:
			var lit: bool = Game.flag(FEATHERS[i])
			sockets[i].material_override = Toon.mat(Color("f4fbff") if lit else Color("2b2238"), false, 1.5 if lit else 0.0)

	func _process(delta: float) -> void:
		t += delta
		if draft.visible:
			draft.rotation.y += delta * 3.0
			draft.scale.x = 1.0 + sin(t * 5.0) * 0.05

	func get_prompt() -> String:
		return "Enter the updraft" if Game.flag("galecrag_open") else "Examine the seal"

	func interact() -> void:
		refresh()
		if Game.flag("galecrag_open"):
			keep.warp(true)
			return
		if Game.flag("keeps_open"):
			keep.unseal()
			return
		Game.say([["The Sealed Gate", "A wall of swirling Gloam blocks the gate. It's thick and humming. Three feather-shaped hollows are carved into it."], ["Wren", "It won't budge. Maybe someone in Windmere knows how these Keeps work..."]])


	func feathers_glow() -> void:
		for s in sockets:
			s.material_override = Toon.mat(Color("f4fbff"), false, 3.0)

	func open_up() -> void:
		var tw := create_tween()
		tw.tween_property(seal, "scale", Vector3(0.01, 0.01, 0.01), 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		Props.fx_burst(global_position + Vector3(0, 5, 1), GLOAM.lightened(0.3), 16)
		await tw.finished
		_opened_look()

	func _opened_look() -> void:
		seal.visible = false
		cs.disabled = true
		for s in sockets:
			s.visible = false
		draft.visible = true


class Props:
	static func fx_burst(pos: Vector3, c: Color, n: int = 8) -> void:
		PropsScript.fx_burst(pos, c, n)


class Updraft extends Node3D:
	var keep
	var interact_radius := 2.6
	var col: MeshInstance3D

	func _ready() -> void:
		add_to_group("interactable")
		Toon.cyl(self, 1.4, 1.4, 0.15, Color("e8f8fb"), Vector3(0, 0.08, 0), Vector3.ZERO, false)
		col = Toon.cyl(self, 1.0, 1.3, 5.0, WIND, Vector3(0, 2.5, 0), Vector3.ZERO, false)
		col.material_override = Toon.mat(WIND, false, 1.0)
		col.transparency = 0.65

	func _process(delta: float) -> void:
		col.rotation.y += delta * 4.0

	func get_prompt() -> String:
		return "Ride the downdraft to the gate"

	func interact() -> void:
		keep.warp(false)


class Door extends StaticBody3D:
	var id := ""
	var opened := false
	var locked_open := false
	var panel: MeshInstance3D
	var cs: CollisionShape3D
	## Bigger doors: set before add_child. (Never scale the body itself:
	## physics bodies need uniform scale.)
	var size_scale := Vector3.ONE

	func _ready() -> void:
		set_meta("no_climb", true)
		var piv := Node3D.new()
		piv.scale = size_scale
		add_child(piv)
		panel = Toon.box(piv, Vector3(4.0, 4.8, 0.7), Color("3a2f5a"), Vector3(0, 2.4, 0))
		Toon.box(panel, Vector3(0.9, 0.9, 0.1), Color("ffe04a"), Vector3(0, 0.6, 0.4), Vector3(0, 0, 45), false)
		cs = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4.0, 4.8, 0.8) * size_scale
		cs.shape = sh
		cs.position = Vector3(0, 2.4 * size_scale.y, 0)
		add_child(cs)
		if Game.flag(id):
			opened = true
			locked_open = true
			panel.position.y = -2.4
			panel.visible = false
			cs.disabled = true

	func open(instant: bool = false, persist: bool = true) -> void:
		if persist:
			keep_open()
		if opened:
			return
		opened = true
		cs.set_deferred("disabled", true)
		if instant:
			panel.position.y = -2.4
			panel.visible = false
			return
		Sfx.play("chest", 0.0, -2.0)
		if persist:
			Music.stinger("secret")   # puzzle solved
		panel.visible = true
		var tw := create_tween()
		tw.tween_property(panel, "position:y", -2.4, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func(): panel.visible = false)

	## Remember the door as open for good (saved in flags).
	func keep_open() -> void:
		locked_open = true
		Game.set_flag(id)

	func close() -> void:
		if not opened or locked_open:
			return
		opened = false
		cs.set_deferred("disabled", false)
		panel.visible = true
		Sfx.play("break", 0.0, -2.0)
		var tw := create_tween()
		tw.tween_property(panel, "position:y", 2.4, 0.35).set_trans(Tween.TRANS_BOUNCE)


## A Gloam eye. Shut it with an arrow or yank its lid shut with the Claw
## Glove. A timed eye pops back open after `timed` seconds.
class EyeSwitch extends StaticBody3D:
	var callback: Callable
	var lit := false
	var timed := 0.0
	var left := 0.0
	var lid: MeshInstance3D
	var iris: MeshInstance3D

	func _ready() -> void:
		add_to_group("grapple_target")
		var white := Toon.ball(self, 0.9, Color("f4efe2"), Vector3.ZERO, Vector3(1.3, 1.0, 0.6))
		white.material_override = Toon.mat(Color("f4efe2"), true, 0.2)
		iris = Toon.ball(self, 0.45, GLOAM, Vector3(0, 0, 0.45), Vector3(1, 1, 0.5), false)
		iris.material_override = Toon.mat(GLOAM.lightened(0.2), false, 1.5)
		lid = Toon.ball(self, 0.95, Color("4fd36a"), Vector3.ZERO, Vector3(1.35, 1.05, 0.65))
		lid.visible = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.1
		cs.shape = sh
		add_child(cs)

	func _process(delta: float) -> void:
		var p = Game.player
		if p and not lit:
			var to: Vector3 = p.global_position - global_position
			rotation.y = atan2(to.x, to.z)
		if lit and timed > 0.0:
			left -= delta
			lid.visible = left > 3.0 or int(left * 6.0) % 2 == 0
			if left <= 0.0:
				lit = false
				lid.visible = false
				iris.visible = true
				Sfx.play("blip")
				if callback.is_valid():
					callback.call()

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if lit:
			return
		if how != "arrow":
			Sfx.play("blip")
			Game.hud.toast("The eye just glares at you. It won't blink for a blade. Try an arrow!")
			return
		set_on(true)

	func on_grapple(_from: Vector3) -> void:
		if not lit:
			set_on(true)

	func set_on(notify: bool) -> void:
		lit = true
		left = timed
		lid.visible = true
		iris.visible = false
		if notify:
			Sfx.play("target", 0.0)
			Props.fx_burst(global_position, Color("ffd23f"), 10)
			if callback.is_valid():
				callback.call()


## A stone block on a 2m grid. A sword bonk or roll shoves it one step away
## from Wren; a Claw Glove yank pulls it one step toward her.
class ShoveBlock extends AnimatableBody3D:
	var id := ""
	var bounds := Rect2()
	var plate := Vector2.ZERO
	var callback: Callable
	var moving := false
	var done := false

	func _ready() -> void:
		add_to_group("grapple_target")
		sync_to_physics = false
		Toon.box(self, Vector3(1.9, 1.9, 1.9), Color("8a8fa3"), Vector3(0, 0.95, 0))
		for z in [0.96, -0.96]:
			Toon.box(self, Vector3(1.0, 1.0, 0.1), WIND, Vector3(0, 1.0, z), Vector3(0, 0, 45), false)
		var ring := Toon.add_mesh(self, Toon.torus_mesh(0.2, 0.32), Color("ffc93c"), Vector3(0, 2.0, 0))
		ring.material_override = Toon.mat(Color("ffc93c"), true, 0.8)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.9, 1.9, 1.9)
		cs.shape = sh
		cs.position.y = 0.95
		add_child(cs)
		done = Game.flag(id)

	func on_hit(_dmg: int, from: Vector3, how: String) -> void:
		if how == "sword" or how == "roll":
			push(from, 1.0)

	func on_grapple(from: Vector3) -> void:
		push(from, -1.0)

	func push(from: Vector3, sgn: float) -> void:
		if moving or done:
			return
		var lf: Vector3 = get_parent().to_local(from)
		var d := (position - lf) * sgn
		var step := Vector3.ZERO
		if absf(d.x) > absf(d.z):
			step.x = signf(d.x) * 2.0
		else:
			step.z = signf(d.z) * 2.0
		var to := position + step
		if not bounds.has_point(Vector2(to.x, to.z)):
			Sfx.play("blip")
			Game.hud.toast("The block won't budge that way.")
			return
		moving = true
		Sfx.play("break", 0.05, -6.0)
		var tw := create_tween()
		tw.tween_property(self, "position", to, 0.25).set_trans(Tween.TRANS_QUAD)
		await tw.finished
		moving = false
		if Vector2(position.x, position.z).distance_to(plate) < 0.5:
			done = true
			Sfx.play("target", 0.0)
			if callback.is_valid():
				callback.call()


# ====================================================================== mini-boss

## Thundertum, the Gloamwing's chick: enormous, fluffy, not clever. Thinks
## Wren is food AND a toy. Loop: circles overhead and dive-bombs; an arrow or
## a Claw Glove yank brings it crashing down, stunned; bonk it with the sword.
## Three rounds.
class Thundertum extends Area3D:
	var keep
	var rounds := 3
	var round_hits := 0
	var state := "nest"    # nest | fly | dive | fall | stunned | takeoff | gone
	var t := 0.0
	var ang := 0.0
	var dive_from := Vector3.ZERO
	var dive_to := Vector3.ZERO
	var fall_from := Vector3.ZERO
	var next_dive := 4.0
	var hit_cd := 0.0
	var flash := 0.0
	var model: Node3D
	var wing_l: Node3D
	var wing_r: Node3D
	var stars: Node3D
	var bounce_t := 0.0
	var center := Vector3.ZERO

	func _ready() -> void:
		add_to_group("enemy")
		add_to_group("grapple_target")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		center = position
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 2.6
		cs.shape = sh
		cs.position.y = 2.4
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		var fluff := Color("8f86b8")
		Toon.ball(model, 2.5, fluff, Vector3(0, 2.4, 0), Vector3(1.0, 0.95, 1.0))
		for i in 9:
			var a := i * TAU / 9.0
			Toon.ball(model, 0.9, fluff.lightened(0.08 * (i % 3)), Vector3(cos(a) * 2.1, 2.0 + sin(i * 1.7) * 0.8, sin(a) * 2.1))
		Toon.ball(model, 1.5, Color("d8d2ee"), Vector3(0, 2.0, 1.3), Vector3(1.1, 1.0, 0.7))
		# head tuft and eggshell hat
		for i in 3:
			Toon.box(model, Vector3(0.18, 1.0, 0.18), fluff.darkened(0.2), Vector3(-0.3 + i * 0.3, 5.0, 0.2), Vector3(0, 0, -20 + i * 20), false)
		var shell := Toon.add_mesh(model, Toon.sphere_mesh(1.2, 1.2, 12, 6), Color("f4fbff"), Vector3(0.4, 4.5, 0.1), Vector3(0, 0, -18))
		shell.material_override = Toon.mat(Color("f4fbff"), true, 0.2)
		for i in 4:
			Toon.box(model, Vector3(0.4, 0.3, 0.1), Color("f4fbff"), Vector3(-0.5 + i * 0.4, 4.0, 1.1), Vector3(0, 0, 45), false)
		# big dumb face
		for sx in [-1.0, 1.0]:
			preload("res://scripts/char_models.gd").boss_eye(model, Vector3(0.85 * sx, 3.3, 2.2), Vector3(0.3 * sx, 0.12, 1.0), 0.46, 0.58, Color("6a5aa8"), sx, Vector2(-0.35 * sx, 0.25))   # model agent
			Toon.ball(model, 0.28, Color("ff9ab8"), Vector3(1.4 * sx, 2.65, 1.85), Vector3(1, 0.6, 0.4), false)
		Toon.ball(model, 0.75, Color("f2a93b"), Vector3(0, 2.6, 2.5), Vector3(1.2, 0.5, 1.0))
		Toon.ball(model, 0.6, Color("e08a1e"), Vector3(0, 2.25, 2.35), Vector3(1.1, 0.4, 0.9))
		for sx in [-1.0, 1.0]:
			Toon.cyl(model, 0.12, 0.12, 0.9, Color("f2a93b"), Vector3(0.8 * sx, 0.35, 0.2))
			Toon.ball(model, 0.35, Color("f2a93b"), Vector3(0.8 * sx, 0.0, 0.5), Vector3(1.2, 0.3, 1.6))
		wing_l = Node3D.new()
		wing_l.position = Vector3(-2.3, 2.8, 0)
		model.add_child(wing_l)
		wing_r = Node3D.new()
		wing_r.position = Vector3(2.3, 2.8, 0)
		model.add_child(wing_r)
		Toon.ball(wing_l, 0.8, fluff.darkened(0.15), Vector3(-0.8, 0, 0), Vector3(1.6, 0.35, 1.0))
		Toon.ball(wing_r, 0.8, fluff.darkened(0.15), Vector3(0.8, 0, 0), Vector3(1.6, 0.35, 1.0))
		stars = Node3D.new()
		stars.position = Vector3(0, 5.6, 0)
		add_child(stars)
		for i in 4:
			var s := Toon.add_mesh(stars, Toon.prism_mesh(Vector3(0.5, 0.5, 0.12)), Color("ffd23f"), Vector3(cos(i * TAU / 4.0) * 1.6, 0, sin(i * TAU / 4.0) * 1.6), Vector3.ZERO, false)
			s.material_override = Toon.mat(Color("ffd23f"), false, 1.8)
		stars.visible = false
		Toon.sign_label(self, "Thundertum", Vector3(0, 6.4, 0), 56, Color("c9c0ff"))

	func wake() -> void:
		if state == "nest":
			_go("takeoff")

	func _go(s: String) -> void:
		state = s
		t = 0.0

	func _player_local() -> Vector3:
		var p = Game.target_near(global_position)
		if p == null:
			return center
		return get_parent().to_local(p.global_position)

	func _process(delta: float) -> void:
		t += delta
		hit_cd -= delta
		flash -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		var pl := _player_local()
		var to_p := pl - position
		var flap := 0.15
		match state:
			"nest":
				model.position.y = sin(t * 1.5) * 0.08
				model.rotation.z = sin(t * 0.8) * 0.05
			"takeoff":
				flap = sin(t * 22.0) * 0.9
				position = position.lerp(center + Vector3(0, 7.5, 0), 1.0 - exp(-2.5 * delta))
				if t > 1.2:
					ang = atan2(position.x - center.x, position.z - center.z)
					next_dive = randf_range(3.0, 4.5)
					_go("fly")
			"fly":
				flap = sin(t * 16.0) * 0.9
				ang += delta * 0.7
				var want := center + Vector3(sin(ang) * 9.0, 7.5 + sin(t * 2.0) * 0.8, cos(ang) * 9.0)
				var prev := position
				position = position.lerp(want, 1.0 - exp(-2.5 * delta))
				_face(position - prev, delta)
				if t > next_dive:
					dive_from = position
					dive_to = pl + Vector3(0, -0.6, 0)
					Game.hud.toast("BWAAAK! (Squall: \"Incoming! He wants a cuddle! DON'T let him cuddle you!\")", 2.5)
					_go("dive")
			"dive":
				flap = 1.2
				var k := clampf(t / 1.1, 0.0, 1.0)
				position = dive_from.lerp(dive_to, k * k)
				_face(dive_to - dive_from, delta)
				if hit_cd <= 0.0 and Game.can_act() and to_p.length() < 3.0:
					hit_cd = 1.0
					Game.damage_body(Game.target_near(global_position), 2, get_parent().to_global(position))
				if k >= 1.0:
					_go("takeoff")
			"fall":
				flap = -0.6
				var k2 := clampf(t / 0.6, 0.0, 1.0)
				var ground := Vector3(fall_from.x, 0.2, fall_from.z)
				position = fall_from.lerp(ground, k2 * k2)
				model.rotation.x = lerpf(0.0, -0.5, k2)
				if k2 >= 1.0:
					Sfx.play("break", 0.0, 2.0)
					Props.fx_burst(get_parent().to_global(position + Vector3(0, 0.5, 0)), Color("8f86b8"), 18)
					round_hits = 0
					stars.visible = true
					_go("stunned")
			"stunned":
				stars.rotation.y += delta * 4.0
				model.rotation.z = sin(t * 3.0) * 0.18
				bounce_t -= delta
				if t > 5.5:
					_recover()
			"gone":
				position += Vector3(0.4, 1.0, -1.0) * 9.0 * delta
				flap = sin(t * 30.0) * 1.2
				model.rotation.z = sin(t * 10.0) * 0.4
				if t > 3.0:
					queue_free()
		wing_l.rotation.z = flap
		wing_r.rotation.z = -flap

	func _face(v: Vector3, delta: float) -> void:
		if Vector2(v.x, v.z).length() > 0.01:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(v.x, v.z), 1.0 - exp(-6.0 * delta))

	func _recover() -> void:
		stars.visible = false
		model.rotation = Vector3(0, model.rotation.y, 0)
		Game.hud.toast("Thundertum shakes off the stars. BWEEK! (Squall: \"He thinks this is a GAME.\")")
		_go("takeoff")

	func _knock_down() -> void:
		Sfx.play("target", 0.0)
		Sfx.play("hurt", 0.0, 3.0)
		fall_from = position
		_go("fall")
		Game.hud.toast("Down he goes! BONK HIM!", 2.0)

	func on_grapple(_from: Vector3) -> void:
		if state == "fly" or state == "dive" or state == "takeoff":
			_knock_down()

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		match state:
			"fly", "dive", "takeoff":
				if how == "arrow":
					_knock_down()
			"stunned":
				if how == "arrow":
					Game.hud.toast("The arrow sinks into the fluff. He doesn't even notice. Use your sword!")
					return
				if how == "roll":
					return
				flash = 0.25
				Sfx.play("hit")
				round_hits += dmg
				if round_hits >= 3:
					rounds -= 1
					stars.visible = false
					if rounds <= 0:
						_beaten()
					else:
						keep.on_chick_round(rounds)
						_go("takeoff")

	func _beaten() -> void:
		preload("res://scripts/combat_fx.gd").finisher(get_parent().to_global(position + Vector3(0, 3, 0)), Color("e8e4ff"))   # combat agent: finishing blow
		Sfx.play("enemy_die")
		Props.fx_burst(get_parent().to_global(position + Vector3(0, 3, 0)), Color("8f86b8"), 24)
		remove_from_group("enemy")
		remove_from_group("grapple_target")
		_go("gone")
		keep.on_chick_beaten()
