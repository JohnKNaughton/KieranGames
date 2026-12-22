extends Node3D
## Embermaw Keep (SE, volcanic). The Gloam's heat cracked the keep open and
## its halls now hang in a smoking caldera high above the island. The gate
## opens once the Keeps are open (flag "keeps_open", set at Windmere).
##
## Rooms (local -Z is "deeper"):
##   R0 Cinder Landing  - chest with the Rime Rod (item "icerod")
##   R1 Lava Hall       - freeze the lava river into ice slabs to cross;
##                        Magma Slugs (freeze, then smash)
##   R2 The Cauldron    - boss: Lord Sizzleshell, a molten hermit-crab king
##                        who thinks he's a chef. Freeze him, flip him, bonk.
##   then Rook's scratched message on the arena wall, Gem Container, vent out.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")
const IceRod = preload("res://scripts/icerod.gd")
const Story = preload("res://scripts/story.gd")
const Cine = preload("res://scripts/cine.gd")   # cine agent: shared cutscene camera kit

const ROCK := Color("4a3634")
const FLOOR := Color("8a6a5a")
const FLOOR2 := Color("a58a78")
const LAVA := Color("ff6a1f")
const LAVA2 := Color("ffc23a")
const GLOAM := Color("8a2a3a")
const ARENA_Z := -64.0

var keep_node: Node3D
var gate
var lava_hall
var boss
var boss_started := false
var exit_vent
var rook_wall
var checkpoints: Array = []
var reached := 0
var smoke_t := 0.0
var vents: Array = []


func entry_point() -> Vector3:
	return to_global(Vector3(0, 0.4, 3))


func outside_point() -> Vector3:
	return keep_node.to_global(Vector3(0, 0.5, 8.5))


static func say_banter(squall: String, solo: String) -> Array:
	if Game.flag("squall_joined"):
		return ["Squall", squall]
	return ["Wren", solo]


# ====================================================================== outside

func setup(k: Node3D) -> void:
	keep_node = k
	gate = EmberGate.new()
	gate.keep = self
	gate.position = Vector3(0, 0, 2.4)
	k.add_child(gate)
	PropsScript.signpost(k, Vector3(5.5, 0, 9), "The Molten Gate", [
		"The gate glows like the inside of an oven. A thick Gloam seal pulses across it.",
		"Burnt into the lintel: \"ONLY THE COLD-HEARTED MAY PASS.\" Underneath, in chalk: \"or anyone with a hat. it's hot. -R\"",
	], 0)
	# lava rivers and smoking vents on the island
	for sx in [-1.0, 1.0]:
		var r := Toon.box(k, Vector3(2.2, 0.12, 16), LAVA, Vector3(sx * 9.0, 0.06, 12), Vector3(0, sx * 12.0, 0), false)
		r.material_override = Toon.mat(LAVA, false, 2.2)
		var r2 := Toon.box(k, Vector3(1.0, 0.14, 16), LAVA2, Vector3(sx * 9.0, 0.07, 12), Vector3(0, sx * 12.0, 0), false)
		r2.material_override = Toon.mat(LAVA2, false, 2.5)
	for p in [Vector3(-14, 0, 4), Vector3(13, 0, 6), Vector3(-6, 0, 16)]:
		Toon.cyl(k, 0.6, 1.3, 1.0, ROCK.darkened(0.3), p + Vector3(0, 0.5, 0))
		var glow := Toon.cyl(k, 0.5, 0.5, 0.1, LAVA, p + Vector3(0, 1.02, 0), Vector3.ZERO, false)
		glow.material_override = Toon.mat(LAVA, false, 2.0)
		vents.append(k.to_global(p + Vector3(0, 1.2, 0)))
	if Game.flag("em_done"):
		_eye_dark()


func _eye_dark() -> void:
	if keep_node and keep_node.has_meta("eye"):
		var eye: MeshInstance3D = keep_node.get_meta("eye")
		eye.material_override = Toon.mat(Color("2b2f45"), true, 0.0)


# ====================================================================== inside

func _ready() -> void:
	set_meta("no_climb", true)   # dungeon walls stay puzzle walls (no climbing past doors)
	Game.set_flag("boss_active", false)
	# the caldera: a sea of lava far below everything
	var sea := Toon.box(self, Vector3(160, 0.5, 200), LAVA, Vector3(0, -18, -30), Vector3.ZERO, false)
	sea.material_override = Toon.mat(LAVA, false, 1.6)
	for i in 10:
		var a := i * TAU / 10.0
		Toon.cyl(self, 4.0, 9.0, 40.0, ROCK.darkened(0.2), Vector3(cos(a) * 60.0, -4.0, -30 + sin(a) * 75.0), Vector3.ZERO, true, 7)
	_landing()
	preload("res://scripts/puzzle_embermaw.gd").build(self)   # optional: the Cinder Vault
	_lava_hall()
	_arena()
	var kp := Area3D.new()
	kp.collision_layer = 0
	kp.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(160, 4, 200)
	cs.shape = sh
	kp.add_child(cs)
	kp.position = Vector3(0, -15, -30)
	add_child(kp)
	kp.body_entered.connect(burn)


func _room(cz: float, w: float, d: float, open_n: bool, open_s: bool, col: Color = FLOOR, floor_box: bool = true) -> void:
	if floor_box:
		Toon.solid_box(self, Vector3(w, 2, d), col, Vector3(0, -1, cz))
	Toon.cyl(self, minf(w, d) * 0.5, 1.0, 12.0, ROCK.darkened(0.15), Vector3(0, -8.0, cz), Vector3.ZERO, true, 9)
	var hw := w * 0.5
	var hd := d * 0.5
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(1, 2.4, d), ROCK, Vector3(sx * (hw - 0.5), 1.2, cz))
	for side in [[-1.0, open_n], [1.0, open_s]]:
		var z: float = cz + side[0] * (hd - 0.5)
		if side[1]:
			var seg := (w - 4.0) * 0.5
			for sx in [-1.0, 1.0]:
				Toon.solid_box(self, Vector3(seg, 2.4, 1), ROCK, Vector3(sx * (2.0 + seg * 0.5), 1.2, z))
		else:
			Toon.solid_box(self, Vector3(w, 2.4, 1), ROCK, Vector3(0, 1.2, z))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (hw - 0.8), 0, cz + sz * (hd - 0.8))
			Toon.cyl(self, 0.35, 0.5, 3.6, ROCK.darkened(0.25), p + Vector3(0, 1.8, 0))
			var fl := Toon.ball(self, 0.45, LAVA2, p + Vector3(0, 3.9, 0), Vector3(1, 1.4, 1))
			fl.material_override = Toon.mat(LAVA2, false, 2.2)


func _bridge(z0: float, z1: float) -> void:
	var len := absf(z1 - z0)
	Toon.solid_box(self, Vector3(4.4, 1.2, len + 1.0), FLOOR2, Vector3(0, -0.6, (z0 + z1) * 0.5))
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(0.4, 1.4, len + 1.0), ROCK, Vector3(sx * 2.4, 0.7, (z0 + z1) * 0.5))


func _landing() -> void:
	_room(0, 16, 16, true, false, FLOOR2)
	checkpoints.append(Vector3(0, 0.4, 3))
	Toon.sign_label(self, "Embermaw Keep", Vector3(0, 6, -7), 90, Color("ffb38a"))
	exit_vent = SteamVent.new()
	exit_vent.keep = self
	exit_vent.position = Vector3(0, 0, 5.5)
	add_child(exit_vent)
	var c = PropsScript.chest(self, Vector3(0, 0, -4), "em_rod", {"item": "icerod"}, 0)
	c.name = "RodChest"
	PropsScript.signpost(self, Vector3(4, 0, 2), "Cracked Plaque", [
		"EMBERMAW KEEP. Forge of the old wind-smiths. Now mostly a very large frying pan.",
		"Whoever forged the cold, take it. You will need it more than we did.",
	], 200)
	_bridge(-8, -14)


func _lava_hall() -> void:
	var cz := -28.0
	# floor in two halves with a 10 m lava river between (z -23 .. -33)
	Toon.solid_box(self, Vector3(22, 2, 8.5), FLOOR, Vector3(0, -1, -18.75))
	Toon.solid_box(self, Vector3(22, 2, 6.5), FLOOR, Vector3(0, -1, -36.25))
	_room(cz, 22, 26, true, true, FLOOR, false)
	checkpoints.append(Vector3(0, 0.4, -17))
	lava_hall = LavaPool.new()
	lava_hall.keep = self
	lava_hall.size = Vector2(20, 10)
	lava_hall.position = Vector3(0, 0, -28)
	add_child(lava_hall)
	checkpoints.append(Vector3(0, 0.4, -36))
	PropsScript.signpost(self, Vector3(-4, 0, -16), "Lava Hall", [
		"A river of lava. No bridge. The bridge is IN the lava. Melted. Sorry.",
		"(Put the Rime Rod in your item slot and press {item}. Hold {aim} to aim with the crosshair.)",
	], 180)
	if not Game.flag("em_slugs"):
		for p in [Vector3(-6, 0.2, -20), Vector3(6, 0.2, -36)]:
			var s := MagmaSlug.new()
			s.position = p
			s.keep = self
			add_child(s)
		preload("res://scripts/enemy_gloam.gd").twanglet(self, Vector3(-5, 0.2, -37))   # combat agent: archer across the lava
	PropsScript.crate(self, Vector3(9, 0, -16), "heart", true)
	PropsScript.crate(self, Vector3(-9, 0, -37), "arrows", true)
	_bridge(-41, -47)


func _arena() -> void:
	var cz := ARENA_Z
	Toon.solid(self, Toon.cyl_mesh(16, 16, 2, 28), FLOOR, Vector3(0, -1, cz))
	Toon.cyl(self, 15.0, 1.0, 12.0, ROCK.darkened(0.15), Vector3(0, -8.0, cz), Vector3.ZERO, true, 9)
	checkpoints.append(Vector3(0, 0.4, -50))
	for i in 26:
		var a := i * TAU / 26.0
		var p := Vector3(sin(a) * 15.6, 1.2, cz + cos(a) * 15.6)
		if absf(p.x) < 2.6 and p.z > cz:
			continue
		var w := Toon.solid_box(self, Vector3(4.0, 2.4, 1), ROCK, p)
		w.rotation.y = a
	# a giant cooking cauldron at the back (the boss's "kitchen")
	Toon.cyl(self, 3.0, 2.2, 2.6, Color("2b2228"), Vector3(0, 1.3, cz - 12))
	var soup := Toon.cyl(self, 2.8, 2.8, 0.1, LAVA, Vector3(0, 2.62, cz - 12), Vector3.ZERO, false)
	soup.material_override = Toon.mat(LAVA, false, 2.0)
	vents.append(to_global(Vector3(0, 3, cz - 12)))
	rook_wall = RookWall.new()
	rook_wall.keep = self
	rook_wall.position = Vector3(9.5, 0, cz - 11)
	rook_wall.rotation.y = deg_to_rad(-40)
	add_child(rook_wall)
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
	if not Game.flag("em_boss"):
		boss = Sizzleshell.new()
		boss.keep = self
		boss.position = Vector3(0, 0, cz - 6)
		add_child(boss)
	else:
		_after_boss_props()


func _after_boss_props() -> void:
	PropsScript.container(self, Vector3(0, 0.6, ARENA_Z), "c_embermaw")
	var v := SteamVent.new()
	v.keep = self
	v.position = Vector3(-6, 0, ARENA_Z - 8)
	add_child(v)


func _on_arena_enter(b: Node) -> void:
	if b != Game.player or boss_started or Game.flag("em_boss") or boss == null:
		return
	start_boss()


func start_boss() -> void:
	boss_started = true
	Game.set_flag("boss_active", true)
	# cine agent: speaker-driven shots (Sizzleshell over Wren's shoulder, close-ups)
	Cine.begin(self)
	Cine.sting("danger")
	Cine.shake(0.3, 0.5)
	Cine.boss_auto(boss, ["Lord Sizzleshell", "???"], 16.0, 3.0)
	await Game.say([
		["???", "WHO TRACKS ASH INTO MY KITCHEN?!"],
		["★", "The cauldron bubbles over. Out climbs a crab the size of a cottage, shell glowing like a forge, wearing a cauldron for a crown and a very small apron."],
		["Lord Sizzleshell", "I am LORD SIZZLESHELL, Head Chef of the Gloam! And tonight's special is... SEARED SAILOR!"],
		["Wren", "I'm not on the menu!"],
		say_banter("He's hotter than a stove. Ice him, kid! Freeze him solid, then BONK him over so his soft belly's up!", "He's glowing hot... but hot things hate cold. Freeze him, then knock him over!"),
	])
	Cine.end()
	if is_instance_valid(boss):
		boss.wake()


func on_boss_phase2() -> void:
	Music.set_boss_phase(2)
	Game.hud.toast("Lord Sizzleshell: You've RUINED my soufflé! Now I'm REALLY cooking! (He's twice as hot. One frost won't be enough.)", 5.0)


func on_boss_beaten() -> void:
	Game.set_flag("em_boss")
	Game.set_flag("boss_active", false)
	var bs: Node3D = boss
	boss = null
	Music.stinger("item_get")
	Cine.begin(self)
	Cine.boss_auto(bs, ["Lord Sizzleshell"], 14.0, 2.5)
	await Game.say([
		["Lord Sizzleshell", "My... my crown... my APRON... *sizzle*"],
		["Lord Sizzleshell", "Fine! FINE! I'm closing the restaurant! Terrible reviews! ONE STAR!"],
		["★", "Lord Sizzleshell scuttles backwards into his cauldron and sinks out of sight with a sad 'blorp'. The heat in the room drops at once."],
		say_banter("And THAT'S how you cool a kitchen. ...Hey. There's writing scratched on the wall over there.", "It's cooling down... wait. Someone scratched something into the wall over there."),
	])
	Cine.end()
	_after_boss_props()
	Game.set_objective("Read the scratches on the Cauldron wall")


func read_rook_wall() -> void:
	var first := not Game.flag("em_read")
	Game.set_flag("em_read")
	await Game.say([
		["★", "Scratched into the stone, in Rook's terrible handwriting:"],
		["Rook's message", "\"WREN. If you're reading this, the big bird dragged me through here too. It is SO hot. I smell like toast.\""],
		["Rook's message", "\"Remember when Grandpa's stove caught fire and he just said 'Panic later. Bucket now.'? I keep saying it. It helps.\""],
		["Rook's message", "\"I'm okay. Don't you dare quit. -R   P.S. the crab can't cook.\""],
	])
	if not first:
		return
	await Game.say([
		["Wren", "...Panic later. Bucket now. Grandpa said that every single time something went wrong. Even when it was just burnt porridge."],
		["Wren", "He used to say a cool head beats a hot temper. I always thought he meant me."],
		say_banter("He did mean you, kid. ...Don't look at me like that. I'm a seagull. I'm very wise.", "Okay. Cool head. Rook's out there, and he's still making jokes. So he's fine. He has to be."),
	])
	Game.set_objective("Grab the Gem Container and ride the steam vent out of Embermaw Keep")


func _process(delta: float) -> void:
	_attach_rod()
	var p = Game.player
	if p == null:
		return
	smoke_t -= delta
	if smoke_t <= 0.0:
		smoke_t = 0.5
		for v in vents:
			if p.global_position.distance_to(v) < 90.0:
				Fx.dust(v, 1, Color("8a7f7a"), 0.7)
	if p.in_boat:
		return
	var lp: Vector3 = to_local(p.global_position)
	if absf(lp.y) < 8.0 and absf(lp.x) < 30.0 and p.is_on_floor():
		for i in range(checkpoints.size() - 1, reached, -1):
			if lp.z < checkpoints[i].z + 0.5:
				reached = i
				break


## A little frosty rod on Wren's back while it's in the item slot.
func _attach_rod() -> void:
	var p = Game.player
	if p == null or p.body_pivot == null:
		return
	var r = p.body_pivot.get_node_or_null("RimeRod")
	if r == null and Game.has("icerod"):
		r = Node3D.new()
		r.name = "RimeRod"
		r.position = Vector3(0.18, 0.2, -0.32)
		r.rotation_degrees = Vector3(0, 0, -30)
		p.body_pivot.add_child(r)
		Toon.cyl(r, 0.04, 0.05, 0.9, Color("6b5a8a"), Vector3.ZERO)
		var gem := Toon.ball(r, 0.11, IceRod.ICE, Vector3(0, 0.5, 0), Vector3(1, 1.5, 1))
		gem.material_override = Toon.mat(IceRod.ICE, true, 1.5)
	if r:
		r.visible = Game.slot_item == "icerod"


## Lava (or a fall into the caldera): back to the last checkpoint, singed.
func burn(b: Node) -> void:
	if b != Game.player:
		return
	var cp: Vector3 = to_global(checkpoints[reached])
	b.last_safe = cp
	b.global_position = cp
	b.velocity = Vector3.ZERO
	Game.rig.snap()
	Sfx.play("hurt", 0.0, 2.0)
	Game.hud.toast(["HOT HOT HOT! You scramble back to safety.", "Ow! Your boots are smoking.", "The lava spits you back out. It doesn't like the taste."].pick_random())
	Game.damage(2)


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
	if inside and not Game.flag("em_entered"):
		Game.set_flag("em_entered")
		Game.set_objective("Explore Embermaw Keep")
		Cine.begin(self)
		Cine.establish(-global_basis.z)
		Cine.grade(Color("ff6a1f"), 0.08, 2.0)
		await Game.say([["Wren", "Whoa... the whole keep is hanging over a lake of LAVA."]])
		Cine.face(p.model, 2.4, 1.15, 0.45)
		await Game.say([say_banter("Great. A bird. In an oven. This is how my grandmother went.", "Rook, if you're here... I'm coming. Just... carefully.")])
		Cine.end()
	elif not inside and Game.flag("em_boss") and not Game.flag("em_done"):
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
		PropsScript.fx_burst(eye_pos + Vector3(randf_range(-3, 3), randf_range(-2, 2), 0), [LAVA2, IceRod.ICE, Color("fff3a0")].pick_random(), 14)
		Sfx.play("glass", 0.05, 2.0)
		await get_tree().create_timer(0.3).timeout
	_eye_dark()
	Cine.flash(Color(1, 0.97, 0.85), 0.55, 0.7)
	Cine.shake(0.3, 0.5)
	Music.stinger("victory")
	Game.unlock()
	Game.set_flag("em_done")
	var before: int = Story.sigils()
	var lines: Array = [
		["★", "With Lord Sizzleshell gone, the Gloam's heat breaks. Embermaw's evil eye cools, cracks, and goes dark. Steam pours off the mountain like a sigh."],
		["Old Rudder (from the shore)", "Is it over? Is the hot part over? My caulking is MELTING, Wren."],
	]
	if Game.flag("squall_joined"):
		lines.append(["Squall", "She froze a crab king, bathtub. Show some respect."])
		lines.append(["Old Rudder", "I'll show respect when my planks stop STEAMING."])
	lines.append(["★", "A shard of cooled light rises from the keep and settles in Wren's hands: a Wind Sigil, warm as a heartbeat."])
	if before == 0:
		lines.append(["Wren", "The first sigil... Two more Keeps to go. Rook, hang on."])
	elif before == 1:
		lines.append(["Wren", "That's two sigils. Just one Keep left. I can feel it pulling."])
	else:
		lines.append(["Wren", "That's all three... The sea feels different. Like something's waking up."])
	await Game.say(lines)
	Cine.end()
	await Story.keep_cleared("embermaw")


# ====================================================================== pieces

class EmberGate extends StaticBody3D:
	var keep
	var interact_radius := 4.5
	var seal: MeshInstance3D
	var cs: CollisionShape3D

	func _ready() -> void:
		add_to_group("interactable")
		seal = Toon.box(self, Vector3(6, 10, 0.6), GLOAM, Vector3(0, 5, 0))
		seal.material_override = Toon.mat(GLOAM.lightened(0.2), false, 1.8)
		cs = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(6, 10, 1)
		cs.shape = sh
		cs.position = Vector3(0, 5, 0)
		add_child(cs)
		_refresh()

	func _refresh() -> void:
		var open: bool = Game.flag("keeps_open")
		seal.visible = not open
		cs.disabled = open

	func _process(_delta: float) -> void:
		if seal.visible == Game.flag("keeps_open"):
			_refresh()

	func get_prompt() -> String:
		return "Enter Embermaw Keep" if Game.flag("keeps_open") else "Examine the seal"

	func interact() -> void:
		_refresh()
		if Game.flag("keeps_open"):
			keep.warp(true)
			return
		Game.say([
			["The Molten Gate", "The Gloam seal throbs with heat. It's far too strong to break."],
			["Wren", "It's like the whole sea is holding it shut... Grandma said to visit Windmere first. Maybe someone there knows how to weaken it."],
		])


class SteamVent extends Node3D:
	var keep
	var interact_radius := 2.6
	var col: MeshInstance3D

	func _ready() -> void:
		add_to_group("interactable")
		Toon.cyl(self, 1.4, 1.6, 0.3, Color("3a2c2c"), Vector3(0, 0.15, 0))
		col = Toon.cyl(self, 0.9, 1.2, 5.0, Color("e8e0dc"), Vector3(0, 2.6, 0), Vector3.ZERO, false)
		col.transparency = 0.7

	func _process(delta: float) -> void:
		col.rotation.y += delta * 3.0

	func get_prompt() -> String:
		return "Ride the steam vent out"

	func interact() -> void:
		keep.warp(false)


## A pit of lava. Touching it burns; frost bolts freeze slabs of ice on it.
class LavaPool extends StaticBody3D:
	var keep
	var size := Vector2(10, 10)
	var surface: MeshInstance3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("frostable_lava")
		collision_layer = 32
		collision_mask = 0
		surface = Toon.box(self, Vector3(size.x, 0.2, size.y), LAVA, Vector3(0, -1.3, 0), Vector3.ZERO, false)
		surface.material_override = Toon.mat(LAVA, false, 2.0)
		for i in 6:
			var b := Toon.ball(self, randf_range(0.3, 0.7), LAVA2, Vector3(randf_range(-size.x, size.x) * 0.4, -1.2, randf_range(-size.y, size.y) * 0.4), Vector3(1, 0.4, 1), false)
			b.material_override = Toon.mat(LAVA2, false, 2.4)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(size.x, 0.4, size.y)
		cs.shape = sh
		cs.position.y = -1.2
		add_child(cs)
		var kill := Area3D.new()
		kill.collision_layer = 0
		kill.collision_mask = 2
		var kcs := CollisionShape3D.new()
		var ksh := BoxShape3D.new()
		ksh.size = Vector3(size.x, 1.6, size.y)
		kcs.shape = ksh
		kcs.position.y = -1.6
		kill.add_child(kcs)
		add_child(kill)
		kill.body_entered.connect(func(b): keep.burn(b))

	func _process(delta: float) -> void:
		t += delta
		surface.position.y = -1.3 + sin(t * 1.5) * 0.04

	func on_frost(point: Vector3, _dir: Vector3) -> void:
		var lp := to_local(point)
		var hx := size.x * 0.5 - 1.6
		var hz := size.y * 0.5 - 0.2
		lp = Vector3(clampf(lp.x, -hx, hx), 0.0, clampf(lp.z, -hz, hz))
		freeze_at(lp)

	func freeze_at(lp: Vector3):
		var s := IceRod.IceSlab.new()
		s.position = lp
		add_child(s)
		Sfx.play("splash", 0.1, -2.0)
		Fx.dust(to_global(lp), 4, Color("e8e0dc"), 0.6)
		return s

	func slabs() -> Array:
		var out: Array = []
		for c in get_children():
			if c is IceRod.IceSlab:
				out.append(c)
		return out


class RookWall extends StaticBody3D:
	var keep
	var interact_radius := 3.0

	func _ready() -> void:
		add_to_group("interactable")
		Toon.box(self, Vector3(4, 3.2, 0.6), ROCK.lightened(0.15), Vector3(0, 1.6, 0))
		for i in 5:
			Toon.box(self, Vector3(randf_range(1.2, 3.0), 0.08, 0.05), Color("f4efe2"), Vector3(randf_range(-0.4, 0.4), 0.8 + i * 0.45, 0.32), Vector3(0, 0, randf_range(-6, 6)), false)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4, 3.2, 0.6)
		cs.shape = sh
		cs.position.y = 1.6
		add_child(cs)

	func can_interact() -> bool:
		return Game.flag("em_boss")

	func get_prompt() -> String:
		return "Read the scratches"

	func interact() -> void:
		keep.read_rook_wall()


# ====================================================================== enemies

## Magma Slug: a slow, glowing slug. Too hot to touch. Freeze it into an ice
## block (it becomes a stepping stone), then smash the block with a sword.
class MagmaSlug extends CharacterBody3D:
	var keep
	var frozen := 0.0
	var dead := false
	var t := 0.0
	var cd := 0.0
	var model: Node3D
	var ice: MeshInstance3D
	var home := Vector3.ZERO

	func _ready() -> void:
		add_to_group("enemy")
		add_to_group("frostable")
		collision_layer = 4
		collision_mask = 1
		home = position
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.6, 1.4, 2.0)
		cs.shape = sh
		cs.position.y = 0.7
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		Toon.ball(model, 0.7, Color("3a2a2a"), Vector3(0, 0.45, 0), Vector3(1.0, 0.6, 1.6))
		for i in 4:
			var g := Toon.ball(model, 0.22, LAVA, Vector3(0, 0.82, -0.7 + i * 0.45), Vector3(1.4, 0.5, 1), false)
			g.material_override = Toon.mat(LAVA, false, 2.0)
		for sx in [-1.0, 1.0]:
			Toon.cyl(model, 0.04, 0.05, 0.5, Color("3a2a2a"), Vector3(0.22 * sx, 1.0, 0.9), Vector3(20, 0, 15 * sx))
			Toon.ball(model, 0.15, Color("fff3e0"), Vector3(0.26 * sx, 1.26, 1.0))   # model agent: cute stalk eyes
			preload("res://scripts/char_models.gd").critter_eye(model, Vector3(0.26 * sx, 1.24, 1.2), Vector3(0.26 * sx, 1.26, 1.0), 0.15, 0.085, Color("c23a1a"))
		ice = Toon.box(self, Vector3(1.9, 1.6, 2.3), IceRod.ICE, Vector3(0, 0.8, 0))
		ice.material_override = Toon.mat(IceRod.ICE, true, 0.3)
		ice.transparency = 0.35
		ice.visible = false

	func is_frozen() -> bool:
		return frozen > 0.0

	func _physics_process(delta: float) -> void:
		t += delta
		cd -= delta
		velocity.y -= 26.0 * delta
		if frozen > 0.0:
			frozen -= delta
			velocity.x = 0.0
			velocity.z = 0.0
			ice.rotation.z = sin(t * 40.0) * 0.03 if frozen < 3.0 else 0.0
			if frozen <= 0.0:
				_thaw()
		else:
			var p = Game.target_near(global_position)
			var move := Vector3.ZERO
			if p and not p.in_boat:
				var to: Vector3 = p.global_position - global_position
				to.y = 0
				if to.length() < 9.0 and global_position.distance_to(get_parent().to_global(home)) < 9.0:
					move = to.normalized() * 1.6
					if to.length() < 1.8 and cd <= 0.0 and Game.can_act():
						cd = 1.2
						Game.damage_body(p, 1, global_position)
						Fx.sparks(p.global_position + Vector3(0, 1, 0), LAVA2, 5)
			velocity.x = move.x
			velocity.z = move.z
			if move.length() > 0.1:
				model.rotation.y = lerp_angle(model.rotation.y, atan2(move.x, move.z), 1.0 - exp(-5.0 * delta))
			model.scale = Vector3(1.0 + sin(t * 6.0) * 0.06, 1.0, 1.0 - sin(t * 6.0) * 0.06)
		move_and_slide()

	func on_frost(_p: Vector3, _d: Vector3) -> void:
		if dead:
			return
		var was := frozen > 0.0
		frozen = 10.0
		if was:
			return
		ice.visible = true
		collision_layer = 1     # solid ice: a stepping stone
		remove_from_group("enemy")
		Sfx.play("target", 0.0, -2.0)
		IceRod.burst(global_position + Vector3(0, 1, 0), true)

	func _thaw() -> void:
		ice.visible = false
		collision_layer = 4
		add_to_group("enemy")
		Sfx.play("splash", 0.1, -4.0)
		Fx.dust(global_position + Vector3(0, 1, 0), 5, Color("e8e0dc"), 0.5)

	func on_hit(_dmg: int, from: Vector3, how: String) -> void:
		if dead:
			return
		if frozen > 0.0 and how in ["sword", "roll", "bomb", "arrow"]:
			_die()
			return
		if how == "bomb":
			_die()
			return
		Sfx.play("blip")
		Fx.sparks(global_position + Vector3(0, 1, 0), LAVA2, 4)
		if how == "sword":
			Game.damage(1, global_position)
			Game.hud.toast(["HSSSS! Too hot to hit! Freeze it first.", "Your sword sizzles. The slug looks smug."].pick_random())
		elif how == "arrow":
			Game.hud.toast("The arrow bursts into flames. Ice might work better.")

	func _die() -> void:
		dead = true
		Fx.hitstop(0.07)
		Sfx.play("break", 0.0, 2.0)
		Sfx.play("enemy_die")
		IceRod.burst(global_position + Vector3(0, 0.8, 0), true)
		PropsScript.fx_burst(global_position + Vector3(0, 0.6, 0), IceRod.ICE, 14)
		PropsScript.drop(global_position + Vector3(0, 0.4, 0))
		if keep:
			keep.on_slug_dead(self)
		queue_free()


func on_slug_dead(_s) -> void:
	var left := 0
	for c in get_children():
		if c is MagmaSlug and not c.dead:
			left += 1
	if left == 0:
		Game.set_flag("em_slugs")
		Game.hud.toast("SMASH! The last Magma Slug shatters into a cloud of steam.")


## Lord Sizzleshell, Head Chef of the Gloam: a molten hermit-crab king with a
## cauldron crown. Loop: chases + claw slams. Freeze him (phase 2: two frost
## hits), bonk him with the sword to flip him onto his back, then slash his
## soft belly three times. Two rounds.
class Sizzleshell extends Area3D:
	var keep
	var rounds := 2
	var phase := 1
	var state := "sleep"     # sleep | walk | slam | frozen | flipped | gone
	var t := 0.0
	var frost := 0
	var hits := 0
	var cd := 0.0
	var flash := 0.0
	var center := Vector3.ZERO
	var model: Node3D
	var shell: MeshInstance3D
	var ice: MeshInstance3D
	var claw_l: Node3D
	var claw_r: Node3D
	var stars: Node3D

	func _ready() -> void:
		add_to_group("enemy")
		add_to_group("frostable")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		center = Vector3(0, 0, ARENA_Z)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 2.4
		cs.shape = sh
		cs.position.y = 2.0
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		var red := Color("c8402a")
		Toon.ball(model, 1.8, red, Vector3(0, 1.4, 0.4), Vector3(1.3, 0.7, 1.0))
		shell = Toon.ball(model, 2.0, Color("4a3030"), Vector3(0, 2.6, -0.8), Vector3(1.0, 1.0, 1.0))
		for i in 6:
			var a := i * TAU / 6.0
			var g := Toon.ball(model, 0.45, LAVA, Vector3(cos(a) * 1.5, 2.8 + sin(a) * 1.2, -1.6), Vector3(1, 1, 0.5), false)
			g.material_override = Toon.mat(LAVA, false, 2.2)
		# cauldron crown + tiny apron
		Toon.cyl(model, 0.9, 0.7, 0.8, Color("2b2228"), Vector3(0, 4.9, -0.6))
		var soup := Toon.cyl(model, 0.8, 0.8, 0.06, LAVA2, Vector3(0, 5.3, -0.6), Vector3.ZERO, false)
		soup.material_override = Toon.mat(LAVA2, false, 2.2)
		Toon.box(model, Vector3(1.4, 1.0, 0.1), Color("f4efe2"), Vector3(0, 1.2, 1.95), Vector3(-15, 0, 0))
		for sx in [-1.0, 1.0]:
			Toon.cyl(model, 0.08, 0.1, 0.8, red, Vector3(0.6 * sx, 2.4, 1.4))
			Toon.ball(model, 0.34, Color("fff6e8"), Vector3(0.6 * sx, 2.95, 1.45))   # eyeball on its stalk (model agent)
			preload("res://scripts/char_models.gd").boss_eye(model, Vector3(0.6 * sx, 2.95, 1.76), Vector3(0.15 * sx, 0.0, 1.0), 0.2, 0.24, Color("e07a1a"), sx, Vector2.ZERO)
			Toon.box(model, Vector3(0.5, 0.1, 0.1), Color("161018"), Vector3(0.6 * sx, 3.25, 1.6), Vector3(0, 0, -20 * sx), false)
			for i in 3:
				Toon.cyl(model, 0.12, 0.16, 1.6, red.darkened(0.2), Vector3(1.9 * sx, 0.6, 0.8 - i * 0.8), Vector3(0, 0, 55 * sx))
		claw_l = Node3D.new()
		claw_l.position = Vector3(-2.2, 1.6, 1.6)
		model.add_child(claw_l)
		claw_r = Node3D.new()
		claw_r.position = Vector3(2.2, 1.6, 1.6)
		model.add_child(claw_r)
		for c in [claw_l, claw_r]:
			Toon.ball(c, 0.8, red.lightened(0.1), Vector3(0, 0, 0.5), Vector3(1, 0.7, 1.4))
			Toon.box(c, Vector3(0.3, 0.3, 0.9), Color("f4efe2"), Vector3(0, 0.2, 1.3), Vector3.ZERO, false)
		ice = Toon.ball(self, 3.0, IceRod.ICE, Vector3(0, 2.0, 0), Vector3(1.1, 0.9, 1.1))
		ice.material_override = Toon.mat(IceRod.ICE, true, 0.3)
		ice.transparency = 0.45
		ice.visible = false
		stars = Node3D.new()
		stars.position = Vector3(0, 4.0, 0)
		add_child(stars)
		for i in 4:
			var s := Toon.add_mesh(stars, Toon.prism_mesh(Vector3(0.5, 0.5, 0.12)), Color("ffd23f"), Vector3(cos(i * TAU / 4.0) * 1.8, 0, sin(i * TAU / 4.0) * 1.8), Vector3.ZERO, false)
			s.material_override = Toon.mat(Color("ffd23f"), false, 1.8)
		stars.visible = false
		Toon.sign_label(self, "Lord Sizzleshell", Vector3(0, 6.6, 0), 56, Color("ffb38a"))

	func wake() -> void:
		if state == "sleep":
			_go("walk")

	func _go(s: String) -> void:
		state = s
		t = 0.0

	func _pl() -> Vector3:
		var p = Game.target_near(global_position)
		if p == null:
			return center
		return get_parent().to_local(p.global_position)

	func _process(delta: float) -> void:
		t += delta
		cd -= delta
		flash -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		var pl := _pl()
		var to := pl - position
		to.y = 0
		match state:
			"sleep":
				model.position.y = sin(t * 1.2) * 0.1
			"walk":
				var spd := 3.0 if phase == 1 else 4.6
				var d := to.normalized()
				position += d * spd * delta if to.length() > 3.2 else Vector3.ZERO
				var off := position - center
				if Vector2(off.x, off.z).length() > 12.0:
					position = center + off.normalized() * 12.0
				model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-4.0 * delta))
				model.position.y = absf(sin(t * 8.0)) * 0.15
				claw_l.rotation.x = sin(t * 6.0) * 0.3
				claw_r.rotation.x = -sin(t * 6.0) * 0.3
				if to.length() < 4.5 and cd <= 0.0:
					_go("slam")
			"slam":
				var k := t / 0.7
				claw_l.rotation.x = -1.2 if k < 0.7 else 0.6
				claw_r.rotation.x = -1.2 if k < 0.7 else 0.6
				if k >= 0.7 and k - delta / 0.7 < 0.7:
					Sfx.play("explosion", 0.1, -6.0)
					var hitp: Vector3 = get_parent().to_global(position + Vector3(sin(model.rotation.y), 0, cos(model.rotation.y)) * 3.0)
					Fx.sparks(hitp, LAVA2, 10)
					Fx.dust(hitp, 6, Color("8a7f7a"), 0.7)
					if to.length() < 5.5 and Game.can_act():
						Game.damage_body(Game.target_near(global_position), 2 if phase == 1 else 3, get_parent().to_global(position))
				if k >= 1.3:
					cd = 2.0 if phase == 1 else 1.2
					_go("walk")
			"frozen":
				ice.rotation.y = sin(t * 30.0) * 0.03 if t > 3.5 else 0.0
				if t > 5.0:
					_unfreeze("He bursts out of the ice in a cloud of steam! HOT HOT HOT!")
			"flipped":
				stars.rotation.y += delta * 4.0
				model.rotation.z = lerpf(model.rotation.z, PI, 1.0 - exp(-10.0 * delta))
				model.position.y = lerpf(model.position.y, 3.2, 1.0 - exp(-10.0 * delta))
				claw_l.rotation.x = sin(t * 18.0) * 0.6
				claw_r.rotation.x = cos(t * 18.0) * 0.6
				if t > 5.0:
					_recover()
			"gone":
				position.y -= delta * 2.0
				if t > 3.0:
					queue_free()

	func _unfreeze(msg: String) -> void:
		ice.visible = false
		frost = 0
		Sfx.play("splash", 0.0, 2.0)
		Fx.dust(get_parent().to_global(position + Vector3(0, 2, 0)), 8, Color("e8e0dc"), 0.9)
		Game.hud.toast(msg, 2.5)
		cd = 1.0
		_go("walk")

	func _recover() -> void:
		stars.visible = false
		model.rotation.z = 0.0
		model.position.y = 0.0
		hits = 0
		Game.hud.toast("Lord Sizzleshell flips back over! \"How DARE you season me without permission!\"", 3.0)
		_go("walk")

	func on_frost(_p: Vector3, _d: Vector3) -> void:
		if state != "walk" and state != "slam":
			return
		frost += 1
		var need := 1 if phase == 1 else 2
		if frost < need:
			Sfx.play("splash", 0.0, 3.0)
			Fx.dust(get_parent().to_global(position + Vector3(0, 3, 0)), 6, Color("e8e0dc"), 0.8)
			Game.hud.toast("FSSSHH! He steams... but he's still too hot. Again!", 2.0)
			return
		frost = 0
		ice.visible = true
		claw_l.rotation.x = 0.0
		claw_r.rotation.x = 0.0
		Sfx.play("target", 0.0)
		IceRod.burst(get_parent().to_global(position + Vector3(0, 2, 0)), true)
		Game.hud.toast("Frozen solid! BONK him over!", 2.0)
		_go("frozen")

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		match state:
			"frozen":
				if how == "sword" or how == "roll" or how == "bomb":
					ice.visible = false
					stars.visible = true
					hits = 0
					Fx.hitstop(0.1)
					Sfx.play("break", 0.0, 3.0)
					IceRod.burst(get_parent().to_global(position + Vector3(0, 2, 0)), true)
					Game.hud.toast("CRACK! The ice shatters and he flips onto his back! Hit his belly!", 2.5)
					_go("flipped")
			"flipped":
				if how != "sword" and how != "bomb":
					return
				flash = 0.25
				Sfx.play("hit")
				Fx.sparks(get_parent().to_global(position + Vector3(0, 3, 0)), Color("fff2a8"), 6)
				hits += dmg
				if hits >= 3:
					Fx.hitstop(0.12)
					rounds -= 1
					stars.visible = false
					model.rotation.z = 0.0
					model.position.y = 0.0
					hits = 0
					if rounds <= 0:
						_beaten()
					else:
						phase = 2
						var g := Toon.mat(Color("ffe8a0"), false, 2.6)
						shell.material_override = g
						keep.on_boss_phase2()
						_go("walk")
			"walk", "slam":
				if how == "sword":
					Sfx.play("blip")
					Fx.sparks(get_parent().to_global(position + Vector3(0, 2, 0)), LAVA2, 5)
					Game.hud.toast("CLANG! His shell is red-hot. Freeze him first!", 2.0)

	func _beaten() -> void:
		preload("res://scripts/combat_fx.gd").finisher(get_parent().to_global(position + Vector3(0, 2, 0)), Color("ffd08a"))   # combat agent: finishing blow
		Sfx.play("enemy_die")
		Fx.explosion(get_parent().to_global(position + Vector3(0, 2, 0)), 3.5)
		remove_from_group("enemy")
		remove_from_group("frostable")
		_go("gone")
		keep.on_boss_beaten()


# ====================================================================== tour

func debug_views() -> Array:
	tour_prep()
	return [
		{"name": "40_em_gate", "pos": outside_point() + Vector3(0, 0.5, 0), "yaw": keep_node.global_rotation.y, "pitch": -0.15},
		{"name": "41_em_landing", "pos": to_global(Vector3(0, 0.5, 4)), "yaw": 0.0, "pitch": -0.2, "items": ["icerod"]},
		{"name": "42_em_lava", "pos": to_global(Vector3(-3, 0.5, -16)), "yaw": 0.15, "pitch": -0.3, "freeze": true},
		{"name": "43_em_arena", "pos": to_global(Vector3(0, 0.5, -50)), "yaw": 0.0, "pitch": -0.12},
	]


## Screenshot tour: show some ice on the lava hall (and keep it there).
func tour_prep() -> void:
	IceRod.no_melt = true
	if lava_hall and lava_hall.slabs().is_empty():
		lava_hall.freeze_at(Vector3(-1, 0, 3))
		lava_hall.freeze_at(Vector3(0.5, 0, -0.5))
		lava_hall.freeze_at(Vector3(2, 0, -3.5))
