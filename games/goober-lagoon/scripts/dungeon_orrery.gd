extends Node3D
## THE MOONWELL ORRERY (optional dungeon, open from the start).
## A drowned star-gazers' clocktower. The old star-keepers ran the tides with
## a giant brass orrery, then sank the whole tower on purpose (see the
## Star-Keepers' Log after the boss). Reached by sailing (or swimming) into the
## whirlpool west of the Hollow Crag (WHIRL, cell B4); the interior floats
## INNER_Y above it like the Keeps do.
##
## Built by world_islands.gd:  load("res://scripts/dungeon_orrery.gd").make(self)
## Flags: or_entered, or_map, or_compass, or_key1/2 (small keys found),
## or_door1/2 (small-key doors opened), or_bells, or_sluice, or_crack_n,
## or_crack_e, or_mini (Sir Puffington beaten), or_lantern (chest),
## or_bigkey, or_bigdoor, or_drawbridge, or_boss (Professor Octavo beaten),
## or_log (lore read), or_done (outro played). Item "tidelantern".
## Gem Container "c_orrery". Side quest "orrery".
##
## Rooms (local -Z is "deeper"; floor tops at y = 0):
##   R0 Whirlpool Landing  - map chest, exit spout
##   R1 Bell Gallery       - ring the three star-bells smallest -> biggest
##                           (arrows; the Claw Glove or a bomb work too) -> Small Key
##   R2 Pump Room          - ground-pound three brass plates to lift the sluice gate
##                           (Spout's spray turns an optional waterwheel: rubies)
##   R3 Cracked Cistern    - bomb the cracked wall (bomb flowers; or shoot one);
##                           east crack hides the Compass; ivy ledge: treasure + fairy
##   R4 Clockwork Pool     - mini-boss Sir Puffington -> the Tide Lantern
##   R5 Tide Basin         - low tide: sunken chest (Small Key); lantern -> high
##                           tide: rafts float up into stepping stones
##   R6 Starlight Hall     - lantern lights the hidden star-path over the chasm;
##                           Big Key; pound plate lowers a drawbridge back
##   R7 Antechamber        - pots + a fairy
##   R8 The Great Orrery   - boss Professor Octavo; Gem Container, the Log, spout out

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")
const Story = preload("res://scripts/story.gd")
const Cine = preload("res://scripts/cine.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Gloam = preload("res://scripts/enemy_gloam.gd")
const PuzzleCommon = preload("res://scripts/puzzle_common.gd")
const Lantern = preload("res://scripts/tide_lantern.gd")
const Bosses = preload("res://scripts/dungeon_orrery_bosses.gd")
const Grapple = preload("res://scripts/grapple.gd")

const WHIRL := Vector3(-360, 0, 180)
const INNER_Y := 260.0
const STONE := Color("4a5a78")
const STONE2 := Color("5d6f92")
const FLOOR := Color("8a96b0")
const FLOOR2 := Color("a7b2c8")
const BRASS := Color("d9a84a")
const BRASS_D := Color("9a7230")
const WATER := Color("2f6fb0")
const STAR := Color("fff3a0")
const MOON := Color("cfe6ff")
const MINI_Z := -106.0
const BOSS_Z := -216.0
const BASIN_Z := -137.0
const STARHALL_Z := -166.0

## Rooms for the dungeon map: [name, centre z, width, depth]
const ROOMS := [
	["Whirlpool Landing", 0.0, 16.0, 16.0],
	["Bell Gallery", -24.0, 20.0, 20.0],
	["Pump Room", -50.0, 22.0, 20.0],
	["Cracked Cistern", -76.0, 20.0, 20.0],
	["Clockwork Pool", -106.0, 26.0, 26.0],
	["Tide Basin", -138.0, 22.0, 26.0],
	["Starlight Hall", -166.0, 22.0, 30.0],
	["Antechamber", -187.0, 14.0, 12.0],
	["The Great Orrery", -216.0, 34.0, 34.0],
]

var outside: Node3D
var whirl_node: Node3D
var checkpoints: Array = []
var reached := 0
var bells: Array = []
var bell_seq: Array = []
var sluice
var pound_on := {}
var basin
var star_tiles: Array = []
var drawbridge: StaticBody3D
var mini
var mini_started := false
var mini_bars
var boss
var boss_started := false
var lore_wall
var map_hud
var ivy: Node3D
var chests := {}       # chest id -> node (for the compass)
var _was_inside := false
var _music_mine := false
var _seen_room := -1


## Build the interior high over the whirlpool and the whirlpool itself at sea.
static func make(world: Node3D) -> Node3D:
	var script: GDScript = load("res://scripts/dungeon_orrery.gd")
	var d: Node3D = script.new()
	d.name = "Orrery"
	d.position = WHIRL + Vector3(0, INNER_Y, 0)
	d.rotation.y = PI   # the halls run south, so the whole tower stays inside the whirlpool's chart square
	world.add_child(d)
	var o := Node3D.new()
	o.name = "OrreryWhirlpool"
	o.position = WHIRL
	world.add_child(o)
	d.call("setup_outside", o)
	return d


func entry_point() -> Vector3:
	return to_global(Vector3(0, 0.4, 3))


func outside_point() -> Vector3:
	return outside.to_global(Vector3(0, 1.4, 12.5))


func keys() -> int:
	var n := 0
	for k in ["or_key1", "or_key2"]:
		if Game.flag(k):
			n += 1
	for d in ["or_door1", "or_door2"]:
		if Game.flag(d):
			n -= 1
	return maxi(0, n)


func is_inside() -> bool:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat:
		return false
	var lp: Vector3 = to_local(p.global_position)
	return absf(lp.x) < 40.0 and lp.z < 14.0 and lp.z > -240.0 and lp.y > -30.0 and lp.y < 40.0


static func say_banter(squall: String, solo: String) -> Array:
	if Game.flag("squall_joined"):
		return ["Squall", squall]
	return ["Wren", solo]


# ====================================================================== outside

func setup_outside(o: Node3D) -> void:
	outside = o
	o.set_meta("no_cull", false)
	# a brass "star-buoy" platform to stand on beside the whirlpool
	Toon.solid(o, Toon.cyl_mesh(4.2, 4.6, 2.0, 20), BRASS_D, Vector3(0, 0.2, 13.0))
	Toon.cyl(o, 4.3, 4.3, 0.14, FLOOR2, Vector3(0, 1.25, 13.0), Vector3.ZERO, false, 20)
	for i in 10:
		var a := i * TAU / 10.0
		if absf(sin(a)) > 0.85 and cos(a) < 0.0:
			pass
		Toon.cyl(o, 0.08, 0.08, 1.0, BRASS, Vector3(cos(a) * 4.0, 1.8, 13.0 + sin(a) * 4.0))
	PropsScript.signpost(o, Vector3(2.6, 1.2, 14.3), "Star-Buoy", [
		"A brass plaque, green with age: \"MOONWELL ORRERY. Observers please enter via the whirlpool. Mind the gap. The gap is the whole sea.\"",
		"Underneath, scratched more recently: \"closed for repairs (forever)\".",
	], 200)
	# a tall bell-buoy mast with a glowing star, so it's easy to spot from afar
	Toon.cyl(o, 0.14, 0.2, 8.0, BRASS_D, Vector3(-3.0, 5.2, 13.0))
	Toon.cyl(o, 0.25, 0.7, 0.9, BRASS, Vector3(-3.0, 8.2, 13.0))
	var bstar := Toon.add_mesh(o, Toon.prism_mesh(Vector3(1.2, 1.2, 0.25)), STAR, Vector3(-3.0, 9.8, 13.0), Vector3.ZERO, false)
	bstar.material_override = Toon.mat(STAR, false, 2.6)
	var bl := OmniLight3D.new()
	bl.light_color = MOON
	bl.omni_range = 18.0
	bl.light_energy = 1.4
	bl.position = Vector3(-3.0, 9.6, 13.0)
	o.add_child(bl)
	whirl_node = Whirlpool.new()
	whirl_node.keep = self
	o.add_child(whirl_node)
	var ent := WhirlEntrance.new()
	ent.keep = self
	ent.position = Vector3(0, 1.3, 9.7)
	o.add_child(ent)


## Sea Chart (ui_widgets.gd MapView): a little swirl where the whirlpool is.
## Always shown, so it's findable early; named once its square is visited.
static func draw_chart(ci: Control, o: Vector2, cell: float) -> void:
	if not ci.has_method("_w2m") or (ci.has_method("on_sheet") and not ci.call("on_sheet", WHIRL)):
		return
	var c: Vector2 = ci.call("_w2m", WHIRL, o, cell)
	var r := cell * 0.11
	ci.draw_circle(c, r + 3.0, Color("1d2540"))
	ci.draw_circle(c, r, Color("2f6fb0"))   # (its swirl turns on the chart's live layer: draw_chart_live)
	if Game.flag("or_boss"):
		ci.draw_string(ThemeDB.fallback_font, c + Vector2(-cell * 0.5, -r - 4.0), "✓", HORIZONTAL_ALIGNMENT_CENTER, cell, 16, Color("7dff7a"))
	var seen: bool = Game.visited.has(Game.cell_of(WHIRL)) or Game.flag("sq_orrery")
	ci.draw_string(ThemeDB.fallback_font, c + Vector2(-cell * 0.6, r + 14.0), "Moonwell Orrery" if seen else "whirlpool?", HORIZONTAL_ALIGNMENT_CENTER, cell * 1.2, 12, Color("1d2540"))


## The whirlpool's turning swirl, drawn every frame on the chart's live layer
## (MapTop), over the disc draw_chart put on the cached squares.
static func draw_chart_live(ci: Control, o: Vector2, cell: float) -> void:
	if not ci.has_method("_w2m") or (ci.has_method("on_sheet") and not ci.call("on_sheet", WHIRL)):
		return
	var c: Vector2 = ci.call("_w2m", WHIRL, o, cell)
	var r := cell * 0.11
	var t := Game.now() * 1.5
	for i in 3:
		var a0 := t + i * TAU / 3.0
		ci.draw_arc(c, r * (0.35 + i * 0.22), a0, a0 + PI * 1.2, 12, MOON, 2.0)


# ====================================================================== inside

func _ready() -> void:
	set_meta("no_climb", true)   # dungeon walls stay puzzle walls
	# the drowned depths far below everything (a fall = a splash back to the checkpoint)
	var sea := Toon.box(self, Vector3(140, 0.5, 300), WATER.darkened(0.35), Vector3(0, -16, -110), Vector3.ZERO, false)
	sea.material_override = Toon.mat(WATER.darkened(0.3), false, 0.5)
	for i in 12:
		var a := i * TAU / 12.0
		Toon.cyl(self, 3.5, 7.0, 46.0, STONE.darkened(0.3), Vector3(cos(a) * 55.0, -2.0, -110 + sin(a) * 135.0), Vector3.ZERO, true, 7)
	# drifting star-motes over the halls
	for i in 26:
		var m := Toon.ball(self, randf_range(0.1, 0.22), STAR, Vector3(randf_range(-26, 26), randf_range(6, 16), randf_range(-235, 10)), Vector3.ONE, false)
		m.material_override = Toon.mat(STAR, false, 2.4)
	_landing()
	_bell_gallery()
	_pump_room()
	_cistern()
	_mini_arena()
	_tide_basin()
	_star_hall()
	_antechamber()
	_boss_arena()
	var kp := Area3D.new()
	kp.collision_layer = 0
	kp.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(140, 4, 300)
	cs.shape = sh
	kp.add_child(cs)
	kp.position = Vector3(0, -13, -110)
	add_child(kp)
	kp.body_entered.connect(splash)
	map_hud = MapHud.new()
	map_hud.keep = self
	add_child(map_hud)
	Music.register_theme("orrery", song(), "", 0.0, true)


## A tune for the drowned clocktower: music-box ticks over slow, watery harp.
static func song() -> Dictionary:
	var A := "E5:1 G5:1 B5:1 | A5:2 G5:1 | F#5:1 A5:1 D6:1 | B5:3 | C6:1 B5:1 A5:1 | G5:1 E5:1 G5:1 | F#5:1.5 G5:0.5 A5:1 | E5:3"
	var B := "B5:1 D6:1 B5:1 | A5:2 F#5:1 | G5:1 B5:1 G5:1 | E5:3 | C5:1 E5:1 G5:1 | B5:1.5 A5:0.5 G5:1 | F#5:1 D5:1 F#5:1 | E5:3"
	return {
		"bpm": 76, "bpb": 3, "echo": 0.5, "gain": 0.8,
		"chords": "Em C G D | Am Em B7 Em | Em G C Em | Am Em B7 Em",
		"parts": [
			{"inst": "musicbox", "vol": 0.42, "pan": 0.25, "notes": A + " " + B, "oct": 0},
			{"inst": "glock", "vol": 0.06, "pan": 0.5, "notes": "-:24 " + A, "oct": 1},
			{"inst": "harp", "vol": 0.26, "pan": -0.4, "seq": "0:1 1 2", "low": 48},
			{"inst": "eerie", "vol": 0.1, "seq": "c*", "low": 52},
			{"inst": "pizz", "vol": 0.12, "pan": 0.1, "seq": "0:1 - 1", "low": 40},
			{"inst": "bass", "vol": 0.22, "seq": "0:3", "low": 28, "rel": 0.6},
		],
	}


## Walls 5 m tall, 4 m gaps where open_n / open_s.
func _room(cz: float, w: float, d: float, open_n: bool, open_s: bool, col: Color = FLOOR, floor_box: bool = true, open_e: bool = false) -> void:
	if floor_box:
		Toon.solid_box(self, Vector3(w, 2, d), col, Vector3(0, -1, cz))
	# the stone column the room stands on (under the basin / chasm rooms it starts deeper)
	Toon.cyl(self, minf(w, d) * 0.5, 1.5, 12.0, STONE.darkened(0.2), Vector3(0, -8.0 if floor_box else -16.5, cz), Vector3.ZERO, true, 10)
	var hw := w * 0.5
	var hd := d * 0.5
	for sx in [-1.0, 1.0]:
		if sx > 0.0 and open_e:
			var seg := (d - 4.0) * 0.5
			for sz in [-1.0, 1.0]:
				Toon.solid_box(self, Vector3(1, 5, seg), STONE, Vector3(hw - 0.5, 2.5, cz + sz * (2.0 + seg * 0.5)))
			continue
		Toon.solid_box(self, Vector3(1, 5, d), STONE, Vector3(sx * (hw - 0.5), 2.5, cz))
	for side in [[-1.0, open_n], [1.0, open_s]]:
		var z: float = cz + side[0] * (hd - 0.5)
		if side[1]:
			var seg2 := (w - 4.0) * 0.5
			for sx in [-1.0, 1.0]:
				Toon.solid_box(self, Vector3(seg2, 5, 1), STONE, Vector3(sx * (2.0 + seg2 * 0.5), 2.5, z))
			Toon.box(self, Vector3(4.6, 0.6, 1.2), BRASS_D, Vector3(0, 5.0, z))   # brass lintel
		else:
			Toon.solid_box(self, Vector3(w, 5, 1), STONE, Vector3(0, 2.5, z))
	# corner lamps: brass posts with little captured stars
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (hw - 1.0), 0, cz + sz * (hd - 1.0))
			Toon.cyl(self, 0.12, 0.16, 3.0, BRASS_D, p + Vector3(0, 1.5, 0))
			var g := Toon.ball(self, 0.3, STAR, p + Vector3(0, 3.2, 0))
			g.material_override = Toon.mat(STAR, false, 2.2)
	# brass portholes full of drowned blue light along the side walls
	var n := int(d / 6.0)
	for sx in [-1.0, 1.0]:
		if sx > 0.0 and open_e:
			continue
		for i in n:
			var z: float = cz - d * 0.5 + (i + 0.5) * d / n
			Toon.cyl(self, 0.75, 0.75, 0.12, BRASS, Vector3(sx * (hw - 1.04), 3.3, z), Vector3(0, 0, 90), false)
			var gl := Toon.cyl(self, 0.58, 0.58, 0.14, Color("5fb8ff"), Vector3(sx * (hw - 1.06), 3.3, z), Vector3(0, 0, 90), false)
			gl.material_override = Toon.mat(Color("7fc8ff"), false, 1.1)
	# a compass-rose inlay in the floor
	if floor_box:
		Toon.cyl(self, 2.2, 2.2, 0.04, BRASS_D, Vector3(0, 0.02, cz), Vector3.ZERO, false, 24)
		Toon.cyl(self, 1.9, 1.9, 0.05, FLOOR2.lightened(0.1), Vector3(0, 0.025, cz), Vector3.ZERO, false, 24)
		for k in 4:
			Toon.box(self, Vector3(0.35, 0.06, 3.6), BRASS, Vector3(0, 0.03, cz), Vector3(0, 45.0 * k, 0), false)
	# blue-and-cream tide stripes along the walls
	for sx in [-1.0, 1.0]:
		var s := Toon.box(self, Vector3(0.06, 0.25, d - 2.0), MOON, Vector3(sx * (hw - 1.03), 1.3, cz), Vector3.ZERO, false)
		s.material_override = Toon.mat(MOON, false, 0.6)


func _bridge(z0: float, z1: float) -> void:
	var len := absf(z1 - z0)
	Toon.solid_box(self, Vector3(4.4, 1.2, len + 1.0), FLOOR2, Vector3(0, -0.6, (z0 + z1) * 0.5))
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(0.4, 1.4, len + 1.0), BRASS_D, Vector3(sx * 2.4, 0.7, (z0 + z1) * 0.5))


func _chest(pos: Vector3, id: String, kind: String, reward: Dictionary = {}, rot: float = 0.0) -> OrChest:
	var c := OrChest.new()
	c.id = id
	c.kind = kind
	c.keep = self
	c.reward = reward
	c.position = pos
	c.rotation_degrees.y = rot
	add_child(c)
	chests[id] = c
	return c


## A chest that drops from above with a puff (puzzle solved).
func _drop_chest(pos: Vector3, id: String, kind: String, reward: Dictionary = {}) -> OrChest:
	var c := _chest(pos + Vector3(0, 6, 0), id, kind, reward)
	var tw := c.create_tween()
	tw.tween_property(c, "position", pos, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Fx.dust(c.global_position, 8, Color("e8e0dc"), 0.6))
	Sfx.play("chest", 0.0, -2.0)
	Music.stinger("secret")
	return c


func _landing() -> void:
	_room(0, 16, 16, true, false, FLOOR2)
	checkpoints.append(Vector3(0, 0.4, 3))
	Toon.sign_label(self, "The Moonwell Orrery", Vector3(0, 7, -7.6), 84, MOON)
	var sp := WaterSpout.new()
	sp.keep = self
	sp.position = Vector3(0, 0, 5.6)
	add_child(sp)
	_chest(Vector3(-4.5, 0, -4.0), "or_map", "map", {}, 0)
	PropsScript.signpost(self, Vector3(4.2, 0, 1.5), "Brass Plaque", [
		"THE MOONWELL ORRERY. Here the star-keepers counted the sky and kept the tides on time.",
		"Rules of the Observatory: 1) No running. 2) No splashing. 3) No asking what happened to the ninth star.",
	], 200)
	# a big clock face on the back wall
	var face := Toon.cyl(self, 3.0, 3.0, 0.2, Color("f4efe2"), Vector3(0, 7.0, -7.4), Vector3(90, 0, 0))
	face.material_override = Toon.mat(Color("f4efe2"), true, 0.3)
	for i in 12:
		var a := i * TAU / 12.0
		Toon.box(self, Vector3(0.12, 0.5, 0.1), Color("2b2f45"), Vector3(sin(a) * 2.5, 7.0 + cos(a) * 2.5, -7.25), Vector3(0, 0, -rad_to_deg(a)), false)
	var hands := Node3D.new()
	hands.name = "ClockHands"
	hands.position = Vector3(0, 7.0, -7.2)
	add_child(hands)
	Toon.box(hands, Vector3(0.18, 2.0, 0.08), Color("2b2f45"), Vector3(0, 0.9, 0), Vector3.ZERO, false)
	Toon.box(hands, Vector3(0.14, 1.4, 0.08), BRASS, Vector3(0.5, 0.4, 0.02), Vector3(0, 0, -50), false)
	PropsScript.crate(self, Vector3(5.5, 0, -5.5), "arrows", true)
	PropsScript.crate(self, Vector3(-5.5, 0, 5.0), "heart", true)
	_bridge(-8, -14)


# ---------------------------------------------------------------- R1 bells

func _bell_gallery() -> void:
	var cz := -24.0
	_room(cz, 20, 20, true, true)
	checkpoints.append(Vector3(0, 0.4, -17))
	PropsScript.signpost(self, Vector3(-3.5, 0, -16), "Bell Gallery", [
		"Three star-bells hang high on the walls: a small one, a middling one and a great big one.",
		"Carved underneath: \"WAKE THE STARS AS THEY RISE: THE LITTLEST FIRST, THE GRANDEST LAST.\"",
		"(They're too high to reach. Arrows ring them. So would anything else rude enough.)",
	], 180)
	var spots := [[Vector3(-9.2, 4.4, -21.0), 0.45, 90.0], [Vector3(9.2, 4.6, -26.0), 0.7, -90.0], [Vector3(-9.2, 4.8, -29.0), 1.0, 90.0]]
	for i in 3:
		var b := StarBell.new()
		b.keep = self
		b.idx = i
		b.size = float(spots[i][1])
		b.position = spots[i][0]
		b.rotation_degrees.y = float(spots[i][2])
		add_child(b)
		bells.append(b)
	PropsScript.crate(self, Vector3(7.5, 0, -16.5), "arrows", true)
	PropsScript.crate(self, Vector3(-7.5, 0, -31.5), "arrows", true)
	var d := Door.new()
	d.keep = self
	d.kind = "small"
	d.flag_id = "or_door1"
	d.position = Vector3(0, 0, cz - 9.5)
	add_child(d)
	if Game.flag("or_bells") or Game.flag("or_key1"):
		_chest(Vector3(0, 0, -25), "or_key1", "key")
	_bridge(-34, -40)


func ring_bell(idx: int) -> void:
	if Game.flag("or_bells"):
		return
	bell_seq.append(idx)
	var want: int = bell_seq.size() - 1
	if idx != want:
		bell_seq.clear()
		Sfx.play("blip", 0.0, -2.0)
		Game.hud.toast(["BONG-onk. That sounded wrong. The bells sulk back to silence.", "The star-bells clang out of tune. Littlest first!"].pick_random(), 2.5)
		for b in bells:
			b.set_lit(false)
		return
	bells[idx].set_lit(true)
	if bell_seq.size() == 3:
		Game.set_flag("or_bells")
		Game.hud.toast("Ding... dong... DONNNG! The three bells chime together, and something drops from the ceiling!", 3.0)
		_drop_chest(Vector3(0, 0, -25), "or_key1", "key")


# ---------------------------------------------------------------- R2 pump room

func _pump_room() -> void:
	var cz := -50.0
	_room(cz, 22, 20, true, true, FLOOR, true, true)
	checkpoints.append(Vector3(0, 0.4, -43))
	PropsScript.signpost(self, Vector3(-3.5, 0, -42), "Pump Room", [
		"The sluice gate is stuck shut. Three brass plates are set into the floor, each stamped with a little fist.",
		"\"PUMP WITH FEELING.\" (Jump, then %s in the air to ground-pound a plate.)" % "{crouch}",
	], 180)
	sluice = Sluice.new()
	sluice.position = Vector3(0, 0, cz - 9.5)
	add_child(sluice)
	# plate ledge: a 1 m step, then the 2 m ledge
	Toon.solid_box(self, Vector3(6, 2.0, 4), STONE2, Vector3(-7.5, 1.0, cz - 5.5))
	Toon.solid_box(self, Vector3(2.0, 1.0, 2.4), STONE2.lightened(0.1), Vector3(-3.5, 0.5, cz - 5.5))
	var plate_pos := [Vector3(-6.0, 0, cz + 4.0), Vector3(6.5, 0, cz + 1.0), Vector3(-8.0, 2.0, cz - 5.5)]
	for i in 3:
		var k := i
		PuzzleCommon.pound_switch(self, plate_pos[i], func(on: bool): _on_plate(k, on), BRASS)
	if Game.flag("or_sluice"):
		sluice.set_open(3, true)
		for c in get_children():
			if c is PuzzleCommon.PoundSwitch:
				c.down = true
	elif not Game.flag("or_r2_mobs"):
		Gloam.blobbit(self, Vector3(4, 0.3, cz - 3), _mob_dead)
		Gloam.blobbit(self, Vector3(-2, 0.3, cz + 2), _mob_dead)
	# optional: the old waterwheel in the east alcove (Spout's spray turns it)
	Toon.solid_box(self, Vector3(4, 2, 4), FLOOR, Vector3(13, -1, cz))
	Toon.solid_box(self, Vector3(1, 5, 4), STONE, Vector3(15.5, 2.5, cz))
	for sz in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(4, 5, 1), STONE, Vector3(13, 2.5, cz + sz * 2.5))
	var wheel := Waterwheel.new()
	wheel.keep = self
	wheel.position = Vector3(14.6, 2.0, cz)
	add_child(wheel)
	if Game.flag("or_wheel"):
		_chest(Vector3(12.5, 0, cz), "or_wheel_chest", "glass", {"glass": 30}, 270)
	_bridge(-60, -66)


func _mob_dead() -> void:
	var left := 0
	for c in get_children():
		if c is Gloam.Blobbit and not c.is_queued_for_deletion() and c.get("dead") != true:
			left += 1
	if left <= 1:
		Game.set_flag("or_r2_mobs")


func _on_plate(i: int, on: bool) -> void:
	pound_on[i] = on
	var n := 0
	for k in pound_on:
		if pound_on[k]:
			n += 1
	if Game.flag("or_sluice"):
		return
	sluice.set_open(n)
	if n >= 3:
		Game.set_flag("or_sluice")
		Music.stinger("secret")
		Game.hud.toast("KA-CHUNK! The sluice gate grinds all the way up. Water gurgles away somewhere below.", 3.0)
	else:
		Game.hud.toast("Clunk! The sluice gate lifts a little. (%d/3)" % n, 2.0)


func on_wheel_spun() -> void:
	if Game.flag("or_wheel"):
		return
	Game.set_flag("or_wheel")
	Game.hud.toast("The old waterwheel creaks round and round... a hatch pops open!", 3.0)
	_drop_chest(Vector3(12.5, 0, -50), "or_wheel_chest", "glass", {"glass": 30})


# ---------------------------------------------------------------- R3 cistern

func _cistern() -> void:
	var cz := -76.0
	_room(cz, 20, 20, true, true, FLOOR, true, true)
	checkpoints.append(Vector3(0, 0.4, -69))
	PropsScript.signpost(self, Vector3(3.5, 0, -68), "Cracked Cistern", [
		"The way north is plugged with cracked stone. Bomb flowers grow in the damp corners. Funny, that.",
		"(Pick a bomb flower with {interact} and throw it. Or shoot one with an arrow while it's next to the crack!)",
	], 180)
	var crack_n := PropsScript.cracked_rock(self, Vector3(0, 0, cz - 9.6), "or_crack_n", Vector3(4.6, 4.4, 1.6), ["Cracked stone, plugging the doorway. It sounds hollow.", "A good BOOM would probably do it."])
	if crack_n:
		crack_n.name = "CrackNorth"
	PropsScript.bomb_flower(self, Vector3(-6.5, 0, cz - 6.5))
	PropsScript.bomb_flower(self, Vector3(2.6, 0, cz - 7.6))
	PropsScript.bomb_flower(self, Vector3(6.5, 0, cz + 3.5))
	# east alcove behind a second crack: the Compass
	Toon.solid_box(self, Vector3(4, 2, 4), FLOOR, Vector3(12, -1, cz))
	Toon.solid_box(self, Vector3(1, 5, 4), STONE, Vector3(14.5, 2.5, cz))
	for sz in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(4, 5, 1), STONE, Vector3(12, 2.5, cz + sz * 2.5))
	var crack_e := PropsScript.cracked_rock(self, Vector3(9.6, 0, cz), "or_crack_e", Vector3(1.6, 4.4, 4.2))
	if crack_e:
		crack_e.name = "CrackEast"
	_chest(Vector3(12.3, 0, cz), "or_compass", "compass", {}, 270)
	# the ivy ledge (west): climb the ivy, or wall-kick up the gap beside it
	Toon.solid_box(self, Vector3(4, 4.5, 6), STONE2, Vector3(-7.5, 2.25, cz + 4.0))
	var ivy_root := Node3D.new()   # outside the no_climb dungeon root, so it's climbable
	ivy_root.name = "OrreryIvy"
	ivy_root.transform = get_parent().global_transform.affine_inverse() * Transform3D(Basis(), to_global(Vector3(-5.35, 2.25, cz + 4.0)))
	var wall := Toon.solid_box(ivy_root, Vector3(0.3, 4.5, 5.0), Color("3f7a4a"), Vector3.ZERO)
	wall.name = "IvyWall"
	for i in 14:
		Toon.ball(ivy_root, randf_range(0.3, 0.5), Color("5cb85c").darkened(randf_range(0, 0.3)), Vector3(0.2, randf_range(-2.0, 2.0), randf_range(-2.3, 2.3)), Vector3(0.4, 1, 1), false)
	ivy = ivy_root
	get_parent().add_child.call_deferred(ivy_root)
	_chest(Vector3(-7.8, 4.5, cz + 4.0), "or_ledge", "glass", {"glass": 50}, 90)
	PuzzleCommon.fairy(self, Vector3(-8.0, 4.6, cz + 2.0))
	Enemies.crab(self, Vector3(4, 0.3, cz + 2))
	Enemies.crab(self, Vector3(-3, 0.3, cz - 3))
	_bridge(-86, -93.5)


# ---------------------------------------------------------------- R4 mini-boss

func _mini_arena() -> void:
	var cz := MINI_Z
	Toon.solid(self, Toon.cyl_mesh(13, 13, 2, 28), FLOOR2, Vector3(0, -1, cz))
	Toon.cyl(self, 12.0, 1.5, 12.0, STONE.darkened(0.2), Vector3(0, -8.0, cz), Vector3.ZERO, true, 10)
	checkpoints.append(Vector3(0, 0.4, -96))
	_ring_wall(cz, 12.6, 22)
	# a shallow decorative pool ring + floating gear
	var pool := Toon.cyl(self, 5.0, 5.0, 0.06, WATER, Vector3(0, 0.04, cz), Vector3.ZERO, false, 24)
	pool.material_override = Toon.mat(WATER.lightened(0.2), false, 0.6)
	pool.transparency = 0.3
	mini_bars = Door.new()
	mini_bars.keep = self
	mini_bars.kind = "bars"
	mini_bars.flag_id = "or_mini"
	mini_bars.position = Vector3(0, 0, cz - 12.6)
	add_child(mini_bars)
	var trig := _trigger(Vector3(0, 1.5, cz), 9.0)
	trig.body_entered.connect(_on_mini_enter)
	if not Game.flag("or_mini"):
		mini = Bosses.Puffington.new()
		mini.keep = self
		mini.position = Vector3(0, 0, cz - 5)
		add_child(mini)
	else:
		_chest(Vector3(0, 0, cz), "or_lantern", "item", {"item": "tidelantern"})
	_bridge(-119, -125)


func _ring_wall(cz: float, r: float, n: int) -> void:
	for i in n:
		var a := i * TAU / n
		var p := Vector3(sin(a) * r, 2.5, cz + cos(a) * r)
		if absf(p.x) < 2.8:
			continue
		var w := Toon.solid_box(self, Vector3(TAU * r / n + 0.4, 5, 1), STONE, p)
		w.rotation.y = a


func _trigger(pos: Vector3, r: float) -> Area3D:
	var trig := Area3D.new()
	trig.collision_layer = 0
	trig.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = 4.0
	cs.shape = sh
	trig.add_child(cs)
	trig.position = pos
	add_child(trig)
	return trig


func _on_mini_enter(b: Node) -> void:
	if b != Game.player or mini_started or Game.flag("or_mini") or mini == null:
		return
	start_mini()


func start_mini() -> void:
	mini_started = true
	Game.set_flag("boss_active", true)
	Cine.begin(self)
	Cine.sting("danger")
	Cine.boss_auto(mini, ["Sir Puffington", "???"], 11.0, 1.6)
	await Game.say([
		["???", "TICK. TOCK. Who's WINDING me up?!"],
		["★", "A brass pufferfish the size of a wardrobe bobs up out of the pool. A big wind-up key turns slowly in its back."],
		["Sir Puffington", "I am SIR PUFFINGTON, Keeper of the Lantern! I puff! I roll! I am EXTREMELY round!"],
		["Wren", "You've got a key sticking out of your back."],
		["Sir Puffington", "It is a HANDLE OF HONOUR. En garde!"],
		say_banter("When he puffs up, get out of the way. Let him roll into a wall, then whack that key!", "Spiky when he puffs... but if he rolls into a wall, that key looks very whackable."),
	])
	Cine.end()
	if is_instance_valid(mini):
		mini.wake()
		Game.hud.boss_bar("Sir Puffington", 1.0)


## Wren left the pool mid-fight (fainted, fell): reset the fight, no soft-lock.
func reset_mini() -> void:
	mini_started = false
	Game.set_flag("boss_active", false)
	Game.hud.boss_bar("")
	if is_instance_valid(mini):
		mini.reset()


func on_mini_beaten() -> void:
	Game.set_flag("or_mini")
	Game.set_flag("boss_active", false)
	Game.hud.boss_bar("")
	var m: Node3D = mini
	mini = null
	Music.stinger("item_get")
	mini_bars.refresh()
	Cine.begin(self)
	if is_instance_valid(m):
		Cine.boss_auto(m, ["Sir Puffington"], 10.0, 1.6)
	await Game.say([
		["Sir Puffington", "Pffffffft... I have come... unwound..."],
		["★", "Sir Puffington deflates into a sad little brass balloon and drifts up into the dark. Somewhere, a lid goes CLICK."],
	])
	Cine.end()
	_drop_chest(Vector3(0, 0, MINI_Z), "or_lantern", "item", {"item": "tidelantern"})
	Game.set_objective("Moonwell Orrery: open the chest Sir Puffington was guarding")


func on_lantern_got() -> void:
	Game.slot_item = "tidelantern"
	Game.stats_changed.emit()
	await Game.say([
		say_banter("A lantern with a MOON in it. Sure. Why not. Ring it near that big empty basin, kid.", "There's a tiny moon sloshing around inside it... The basin past here is marked with the same moon."),
	])
	Game.set_objective("Moonwell Orrery: use the Tide Lantern in the Tide Basin")


# ---------------------------------------------------------------- R5 tide basin

func _tide_basin() -> void:
	var cz := -138.0
	# south ledge (z -125..-130) and north ledge (z -144..-151)
	Toon.solid_box(self, Vector3(22, 2, 5), FLOOR, Vector3(0, -1, -127.5))
	Toon.solid_box(self, Vector3(22, 2, 7), FLOOR, Vector3(0, -1, -147.5))
	# the basin: floor 8 m down, walls around it
	Toon.solid_box(self, Vector3(20, 2, 14), FLOOR.darkened(0.25), Vector3(0, -9, BASIN_Z))
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(1, 8, 26), STONE, Vector3(sx * 10.6, -4.0, cz))
	for z in [-129.5, -144.5]:
		Toon.solid_box(self, Vector3(20, 6, 1), STONE.darkened(0.1), Vector3(0, -5.0, z))
	_room(cz, 22, 26, true, true, FLOOR, false)
	checkpoints.append(Vector3(0, 0.4, -127.5))
	checkpoints.append(Vector3(0, 0.4, -146.5))
	# ramp down along the west wall at low tide
	Toon.ramp(self, Vector3(-8.0, 0.0, -130.2), Vector3(-8.0, -8.0, -143.0), 3.0, FLOOR2)
	PropsScript.signpost(self, Vector3(4.0, 0, -126.0), "Tide Basin", [
		"A deep, dry basin. Two brass rafts sit on the bottom like stranded turtles. A crescent moon is carved into the rim.",
		"\"WHEN THE MOON SAYS RISE, THE SEA SAYS YES.\"",
	], 180)
	basin = TideBasin.new()
	basin.keep = self
	basin.position = Vector3(0, 0, BASIN_Z)
	add_child(basin)
	_chest(Vector3(6.0, -8.0, BASIN_Z + 1.0), "or_key2", "key", {}, 180)
	var d := Door.new()
	d.keep = self
	d.kind = "small"
	d.flag_id = "or_door2"
	d.position = Vector3(0, 0, cz - 12.5)
	add_child(d)
	PropsScript.crate(self, Vector3(8.5, 0, -127.0), "heart", true)
	_hook(Vector3(-4.0, 4.6, -146.0), Vector3(0, -4.1, -1.2))   # optional Claw Glove shortcut over the basin


# ---------------------------------------------------------------- R6 starlight hall

func _star_hall() -> void:
	var cz := STARHALL_Z
	Toon.solid_box(self, Vector3(22, 2, 5), FLOOR, Vector3(0, -1, -153.5))
	Toon.solid_box(self, Vector3(22, 2, 9), FLOOR, Vector3(0, -1, -176.5))
	_room(cz, 22, 30, true, true, FLOOR, false)
	checkpoints.append(Vector3(0, 0.4, -153.5))
	checkpoints.append(Vector3(0, 0.4, -175.0))
	PropsScript.signpost(self, Vector3(-4.0, 0, -152.5), "Starlight Hall", [
		"A dark chasm. Faint star-shapes twinkle over it, like footprints somebody forgot to finish.",
		"Carved on the post: \"HERE THE STAR-KEEPERS WALKED ON MOONLIGHT. BRING YOUR OWN.\"",
	], 180)
	# hidden star tiles across the chasm (z -156 .. -172)
	var zs := [-157.6, -161.0, -164.4, -167.8, -170.6]
	var xs := [-1.4, 1.6, -1.2, 1.4, 0.0]
	for i in zs.size():
		var t := StarTile.new()
		t.position = Vector3(xs[i], 0, zs[i])
		add_child(t)
		star_tiles.append(t)
	# the return drawbridge (east side), lowered by the far plate
	drawbridge = Toon.solid_box(self, Vector3(3.0, 1.0, 17.0), BRASS_D, Vector3(8.5, -0.5, -164.0))
	drawbridge.name = "Drawbridge"
	_set_drawbridge(Game.flag("or_drawbridge"), false)
	PuzzleCommon.pound_switch(self, Vector3(8.0, 0, -174.5), func(_on: bool): lower_drawbridge(), BRASS)
	_chest(Vector3(-6.0, 0, -177.0), "or_bigkey", "bigkey", {}, 0)
	_hook(Vector3(-3.0, 4.6, -173.0), Vector3(0, -4.1, -1.4))   # optional Claw Glove shortcut over the chasm
	var bd := Door.new()
	bd.keep = self
	bd.kind = "big"
	bd.flag_id = "or_bigdoor"
	bd.position = Vector3(0, 0, cz - 14.5)
	add_child(bd)


func _hook(pos: Vector3, land: Vector3) -> void:
	var r := Grapple.HookRing.new()
	r.position = pos
	add_child(r)
	r.land = global_basis * land


func _set_drawbridge(down: bool, anim: bool = true) -> void:
	var cs: CollisionShape3D = null
	for c in drawbridge.get_children():
		if c is CollisionShape3D:
			cs = c
	if cs:
		cs.disabled = not down
	if not anim:
		drawbridge.visible = down
		return
	drawbridge.visible = true
	drawbridge.scale = Vector3(1, 1, 0.05)
	var tw := drawbridge.create_tween()
	tw.tween_property(drawbridge, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func lower_drawbridge() -> void:
	if Game.flag("or_drawbridge"):
		return
	Game.set_flag("or_drawbridge")
	_set_drawbridge(true, true)
	Sfx.play("chest", 0.0, -2.0)
	Game.hud.toast("Clank-clank-clank... a brass drawbridge unfolds along the east wall. A shortcut back!", 3.0)


# ---------------------------------------------------------------- R7 antechamber

func _antechamber() -> void:
	var cz := -187.0
	_room(cz, 14, 12, true, true, FLOOR2)
	checkpoints.append(Vector3(0, 0.4, -184))
	PuzzleCommon.fairy(self, Vector3(-4.0, 0.2, cz))
	PropsScript.crate(self, Vector3(4.5, 0, cz + 3.0), "heart", true)
	PropsScript.crate(self, Vector3(4.5, 0, cz - 3.0), "arrows", true)
	PropsScript.crate(self, Vector3(-4.5, 0, cz - 3.5), "heart", true)
	PropsScript.signpost(self, Vector3(3.0, 0, cz + 4.0), "A Polite Notice", [
		"PROFESSOR IS COUNTING. DO NOT DISTURB. DO NOT WHISTLE. DO NOT SAY ANY NUMBERS OUT LOUD.",
	], 180)
	_bridge(-193, -199)


# ---------------------------------------------------------------- R8 boss

func _boss_arena() -> void:
	var cz := BOSS_Z
	Toon.solid(self, Toon.cyl_mesh(17, 17, 2, 32), FLOOR2, Vector3(0, -1, cz))
	Toon.cyl(self, 16.0, 2.0, 12.0, STONE.darkened(0.2), Vector3(0, -8.0, cz), Vector3.ZERO, true, 10)
	checkpoints.append(Vector3(0, 0.4, -202))
	_ring_wall(cz, 16.6, 30)
	# the Great Orrery overhead: brass rings and painted planets, slowly turning
	var orr := Node3D.new()
	orr.name = "GreatOrrery"
	orr.position = Vector3(0, 13, cz)
	add_child(orr)
	for i in 3:
		var ring := Toon.add_mesh(orr, Toon.torus_mesh(6.0 + i * 3.0, 6.4 + i * 3.0), BRASS, Vector3.ZERO, Vector3(90 if i == 1 else 0, 0, 20 * i), false)
		ring.material_override = Toon.mat(BRASS, false, 0.4)
	var moon := Toon.ball(orr, 2.0, MOON, Vector3.ZERO)
	moon.material_override = Toon.mat(MOON, true, 1.2)
	for i in 5:
		var a := i * TAU / 5.0
		Toon.ball(orr, 0.7 + (i % 3) * 0.3, [Color("e0453a"), Color("5fb8ff"), Color("8fd14f"), Color("ffb02e"), Color("c070ff")][i], Vector3(cos(a) * (6 + i), 0, sin(a) * (6 + i)))
	var trig := _trigger(Vector3(0, 1.5, cz), 13.0)
	trig.body_entered.connect(_on_boss_enter)
	lore_wall = LoreWall.new()
	lore_wall.keep = self
	lore_wall.position = Vector3(-10.0, 0, cz - 10.0)
	lore_wall.rotation.y = deg_to_rad(40)
	add_child(lore_wall)
	if not Game.flag("or_boss"):
		boss = Bosses.Octavo.new()
		boss.keep = self
		boss.position = Vector3(0, 0, cz - 8)
		add_child(boss)
	else:
		_after_boss_props()


func _after_boss_props() -> void:
	PropsScript.container(self, Vector3(0, 0.6, BOSS_Z), "c_orrery")
	if get_node_or_null("BossSpout") == null:
		var v := WaterSpout.new()
		v.name = "BossSpout"
		v.keep = self
		v.position = Vector3(7, 0, BOSS_Z - 8)
		add_child(v)


func _on_boss_enter(b: Node) -> void:
	if b != Game.player or boss_started or Game.flag("or_boss") or boss == null:
		return
	start_boss()


func start_boss() -> void:
	boss_started = true
	Game.set_flag("boss_active", true)
	Cine.begin(self)
	Cine.sting("danger")
	Cine.shake(0.25, 0.5)
	Cine.boss_auto(boss, ["Professor Octavo", "???"], 16.0, 3.5)
	await Game.say([
		["???", "SILENCE in the observatory! I am COUNTING!"],
		["★", "Up from the orrery's well slides an enormous violet octopus in a star-spangled robe, a monocle the size of a cartwheel, and two brass planets clutched in his tentacles."],
		["Professor Octavo", "Four thousand, one hundred and... oh, NOW I've lost count. Do you know how long it takes to count the stars, child? FOREVER. That's the POINT."],
		["Wren", "Why are you guarding a tower at the bottom of the sea?"],
		["Professor Octavo", "I'm keeping the TIDE in, obviously. Now hold still while I put you into ORBIT!"],
		say_banter("Dodge the slams, then bonk the tentacle that gets stuck. And JUMP when he spins those planets!", "Dodge the slams... bonk a stuck tentacle... and jump over the planets. Okay. Okay okay okay."),
	])
	Cine.end()
	if is_instance_valid(boss):
		boss.wake()


func reset_boss() -> void:
	boss_started = false
	Game.set_flag("boss_active", false)
	Game.hud.boss_bar("")
	if is_instance_valid(boss):
		boss.reset()


func on_boss_phase2() -> void:
	Music.set_boss_phase(2)
	Game.hud.toast("Professor Octavo: Very WELL! HIGH TIDE! (He's too slippery in the water. Ring the Tide Lantern to drain it!)", 5.0)


func on_boss_beaten() -> void:
	Game.set_flag("or_boss")
	Game.set_flag("boss_active", false)
	Game.hud.boss_bar("")
	var bs: Node3D = boss
	boss = null
	Music.stinger("item_get")
	Cine.begin(self)
	if is_instance_valid(bs):
		Cine.boss_auto(bs, ["Professor Octavo"], 15.0, 3.0)
	await Game.say([
		["Professor Octavo", "My stars... my lovely, lovely stars... I'd nearly reached a MILLION."],
		["Professor Octavo", "Fine. FINE. Go and read the Log, then. Nobody EVER reads the Log."],
		["★", "He slurps backwards into the orrery's well and folds himself up like a very offended umbrella. The water hush-hushes away."],
	])
	Cine.end()
	_after_boss_props()
	Game.set_objective("Moonwell Orrery: read the Star-Keepers' Log, then ride the spout back up")


func read_log() -> void:
	var first := not Game.flag("or_log")
	Game.set_flag("or_log")
	await Game.say([
		["Star-Keepers' Log", "\"Night 4,117. The ninth star went out tonight. Not dark. HUNGRY.\""],
		["Star-Keepers' Log", "\"Night 4,118. It fell. Somewhere past the edge of the chart. Where it landed, the sea went grey.\""],
		["Star-Keepers' Log", "\"Night 4,120. The grey is spreading. We call it the Gloam. We are sinking the Orrery, so the fallen star cannot see us looking back.\""],
	])
	if not first:
		return
	await Game.say([
		["Wren", "The Gloam came from a STAR? A star that fell... somewhere past the edge of the chart."],
		say_banter("Nobody sails past the edge of the chart, kid. Something big and grumpy lives there.", "Grandpa always said nobody sails past the edge of the chart. I never asked him why."),
	])


# ====================================================================== flow

func _process(delta: float) -> void:
	Lantern.attach_visual()
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var inside := is_inside()
	if inside != _was_inside:
		_was_inside = inside
		if inside:
			if Music.force_track == "":
				Music.force_track = "orrery"
				_music_mine = true
		elif _music_mine:
			if Music.force_track == "orrery":
				Music.force_track = ""
			_music_mine = false
	if inside and Game.flag("boss_active") and _music_mine and Music.force_track == "orrery":
		Music.force_track = ""   # let the boss theme in
	elif inside and not Game.flag("boss_active") and _music_mine and Music.force_track == "":
		Music.force_track = "orrery"
	if not inside:
		# the fights reset if Wren ends up outside their rooms (no soft-locks)
		if mini_started and not Game.flag("or_mini"):
			reset_mini()
		if boss_started and not Game.flag("or_boss"):
			reset_boss()
		return
	var lp: Vector3 = to_local(p.global_position)
	if mini_started and not Game.flag("or_mini") and Vector2(lp.x, lp.z - MINI_Z).length() > 14.0:
		reset_mini()
	if boss_started and not Game.flag("or_boss") and Vector2(lp.x, lp.z - BOSS_Z).length() > 18.0:
		reset_boss()
	if absf(lp.y) < 7.5 and absf(lp.x) < 30.0 and p.is_on_floor():
		for i in range(checkpoints.size() - 1, reached, -1):
			if lp.z < checkpoints[i].z + 0.5:
				reached = i
				break
	var r := room_at(lp)
	if r >= 0 and r != _seen_room:
		_seen_room = r
		Game.set_flag("or_seen_%d" % r)


func room_at(lp: Vector3) -> int:
	for i in ROOMS.size():
		var row: Array = ROOMS[i]
		if absf(lp.z - float(row[1])) <= float(row[3]) * 0.5 and absf(lp.x) <= float(row[2]) * 0.5 + 4.0:
			return i
	return -1


## A fall into the drowned depths: back to the last checkpoint, damp.
func splash(b: Node) -> void:
	if b != Game.player:
		return
	var cp: Vector3 = to_global(checkpoints[reached])
	b.last_safe = cp
	b.global_position = cp
	b.velocity = Vector3.ZERO
	Game.rig.snap()
	Sfx.play("splash", 0.0, 2.0)
	Game.hud.toast(["SPLOOSH! A friendly current carries you back up.", "Glub glub. The Orrery spits you back out.", "Brr! Back to solid ground, slightly soggier."].pick_random())
	Game.damage(1)


func warp(inside: bool) -> void:
	Game.lock()
	Sfx.play("splash", 0.0, 2.0)
	await Game.hud.fade(1.0, 0.5)
	var p = Game.player
	if p.in_boat:
		var bt = Game.boat
		bt.occupied = false
		bt.sail_up = false
		bt.speed = 0.0
		bt.global_position = outside.to_global(Vector3(-8.0, 0.0, 17.0))
		p.exit_boat(entry_point())
	# the dungeon's own objectives are temporary: remember the story one, put it back outside
	if inside and not _is_or_obj(Game.objective):
		Game.flags["or_prev_obj"] = Game.objective
	elif not inside and _is_or_obj(Game.objective):
		Game.set_objective(str(Game.flags.get("or_prev_obj", "")))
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
	if inside:
		Game.hud.banner("The Moonwell Orrery")
	if inside and not Game.flag("or_entered"):
		Game.set_flag("or_entered")
		Story.start_quest("orrery")
		Game.set_objective("Explore the Moonwell Orrery")
		Cine.begin(self)
		Cine.establish(-global_basis.z)
		Cine.grade(MOON, 0.08, 2.0)
		await Game.say([
			["★", "Round and round and DOWN the whirlpool... and SPLOOSH. Wren lands in a dry, echoing hall full of ticking."],
			["Wren", "A whole tower... under the sea? And it's still ticking."],
		])
		Cine.face(p.model, 2.4, 1.15, 0.45)
		await Game.say([say_banter("Clocks. Underwater. Somebody had WAY too much free time.", "Hello? ...Nobody. Just me and about a thousand clocks.")])
		Cine.end()
	elif not inside and Game.flag("or_boss") and not Game.flag("or_done"):
		await outro()


static func _is_or_obj(o: String) -> bool:
	return o.begins_with("Moonwell Orrery") or o == "Explore the Moonwell Orrery"


func outro() -> void:
	Game.set_flag("or_done")
	Cine.begin(self)
	var c: Vector3 = outside.global_position
	Cine.dolly(c + Vector3(16, 6, 16), c + Vector3(12, 9, 12), c, c + Vector3(0, 2, 0), 4.0, 55.0, 48.0)
	if whirl_node:
		whirl_node.calm()
	Cine.sting("victory")
	await Cine.hold(1.0)
	await Game.say([
		["★", "Behind Wren, the whirlpool slows... and settles into a lazy, glittering swirl. For a moment the water is full of reflected stars, in broad daylight."],
		["Old Rudder (from the boat)", "You were down there for AGES. I counted. I got to eleven and then I got bored."],
		["Wren", "A fallen star, Old Rudder. The Gloam came from a fallen star."],
		["Old Rudder", "...I'm a boat, Wren. I don't know what to do with that. Can we go somewhere with fewer omens?"],
	])
	Cine.end()
	Story.finish_quest("orrery")


# ====================================================================== pieces

## A treasure chest with a dungeon item: key, bigkey, map, compass, glass, item.
class OrChest extends PropsScript.Chest:
	var kind := "key"
	var keep

	func interact() -> void:
		await super.interact()
		match kind:
			"key":
				Music.stinger("item_get")
				await Game.say([["★ Small Key!", "A little brass key with a crescent moon for a handle. It opens one locked door in the Moonwell Orrery."]])
			"bigkey":
				Music.stinger("item_get")
				await Game.say([["★ Big Key!", "A heavy brass key shaped like a comet. It opens the great door to the Professor's observatory."]])
			"map":
				Music.stinger("item_get")
				await Game.say([["★ Orrery Map!", "A star-chart of the drowned tower. The rooms show on the little map at the left of your screen."]])
			"compass":
				Music.stinger("item_get")
				await Game.say([["★ Orrery Compass!", "Its needle points at treasure. Unopened chests now show on the map, and the boss room glows red."]])
			"item":
				if keep:
					await keep.on_lantern_got()


## A locked door: kind "small" (Small Key), "big" (Big Key) or "bars" (opens
## when flag_id is set by the room).
class Door extends StaticBody3D:
	var keep
	var kind := "small"
	var flag_id := ""
	var interact_radius := 3.2
	var slab: Node3D
	var cs: CollisionShape3D
	var opening := false

	func _ready() -> void:
		set_meta("no_climb", true)
		slab = Node3D.new()
		add_child(slab)
		if kind == "bars":
			for i in 5:
				Toon.cyl(slab, 0.1, 0.1, 4.6, BRASS_D, Vector3(-1.6 + i * 0.8, 2.3, 0))
			Toon.box(slab, Vector3(4.0, 0.25, 0.25), BRASS, Vector3(0, 4.4, 0))
		else:
			Toon.box(slab, Vector3(4.0, 4.6, 0.6), STONE2.darkened(0.2), Vector3(0, 2.3, 0))
			Toon.box(slab, Vector3(3.2, 3.8, 0.1), BRASS_D, Vector3(0, 2.3, 0.33), Vector3.ZERO, false)
			Toon.box(slab, Vector3(3.2, 3.8, 0.1), BRASS_D, Vector3(0, 2.3, -0.33), Vector3.ZERO, false)
			var lock_c := BRASS if kind == "small" else Color("c070ff")
			var lk := Toon.ball(slab, 0.45 if kind == "small" else 0.75, lock_c, Vector3(0, 2.0, 0.45), Vector3(1, 1, 0.5))
			lk.material_override = Toon.mat(lock_c, true, 0.8)
			Toon.ball(slab, 0.45 if kind == "small" else 0.75, lock_c, Vector3(0, 2.0, -0.45), Vector3(1, 1, 0.5))
			if kind == "big":
				Toon.sign_label(slab, "★", Vector3(0, 3.8, 0.4), 120, STAR)
			add_to_group("interactable")
		cs = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4.2, 4.8, 0.8)
		cs.shape = sh
		cs.position.y = 2.4
		add_child(cs)
		if Game.flag(flag_id):
			_set_open()

	func is_open() -> bool:
		return cs.disabled

	func _set_open() -> void:
		cs.disabled = true
		slab.visible = false
		remove_from_group("interactable")

	func refresh() -> void:
		if Game.flag(flag_id) and not cs.disabled and not opening:
			_open_anim()

	func can_interact() -> bool:
		return not cs.disabled and not opening and kind != "bars"

	func get_prompt() -> String:
		if kind == "big":
			return "Unlock (Big Key)" if Game.flag("or_bigkey") else "Examine the great door"
		return "Unlock (Small Key)" if keep.keys() > 0 else "Examine the locked door"

	func interact() -> void:
		if cs.disabled or opening:
			return
		if kind == "big":
			if not Game.flag("or_bigkey"):
				Game.say([["Great Door", "A huge brass door with a comet-shaped keyhole. Behind it, something very large is counting out loud."]])
				return
		elif keep.keys() <= 0:
			Game.say([["Locked Door", "Locked. The keyhole is shaped like a little crescent moon. (You need a Small Key.)"]])
			return
		Game.set_flag(flag_id)
		Sfx.play("chest", 0.0, 2.0)
		Game.hud.toast("Click! The %s turns and the door grinds open." % ("Big Key" if kind == "big" else "Small Key"), 2.0)
		_open_anim()

	func _open_anim() -> void:
		opening = true
		var tw := create_tween()
		tw.tween_property(slab, "position:y", -4.8, 1.0).set_trans(Tween.TRANS_QUAD)
		await tw.finished
		_set_open()
		opening = false


## A star-shaped bell high on the wall. Rung by arrows, bombs, the Claw Glove
## or a sword (if you can reach). keep.ring_bell(idx) checks the order.
class StarBell extends StaticBody3D:
	var keep
	var idx := 0
	var size := 0.6
	var bell: Node3D
	var glow: MeshInstance3D
	var lit := false
	var swing := 0.0
	var cd := 0.0

	func _ready() -> void:
		add_to_group("grapple_target")
		Toon.box(self, Vector3(0.2, 0.2, 1.4), BRASS_D, Vector3(0, 0.9, 0.5))
		bell = Node3D.new()
		bell.position = Vector3(0, 0.8, 1.1)
		add_child(bell)
		Toon.cyl(bell, size * 0.35, size, size * 1.3, BRASS, Vector3(0, -size * 0.65, 0))
		Toon.ball(bell, size * 0.25, BRASS_D, Vector3(0, -size * 1.35, 0))
		glow = Toon.add_mesh(bell, Toon.prism_mesh(Vector3(size, size, 0.1)), STAR, Vector3(0, -size * 0.6, size * 0.75), Vector3.ZERO, false)
		glow.material_override = Toon.mat(STAR, false, 0.3)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = size + 0.25
		cs.shape = sh
		cs.position = bell.position + Vector3(0, -size * 0.6, 0)
		add_child(cs)

	func set_lit(v: bool) -> void:
		lit = v
		glow.material_override = Toon.mat(STAR, false, 2.6 if v else 0.3)

	func _process(delta: float) -> void:
		cd -= delta
		swing = move_toward(swing, 0.0, delta * 0.8)
		bell.rotation.x = sin(Game.now() * 12.0) * swing * 0.4

	func ring() -> void:
		if cd > 0.0:
			return
		cd = 0.6
		swing = 1.0
		Sfx.play("glass", 0.0, 6.0 - idx * 5.0)
		Fx.sparks(bell.global_position, STAR, 6)
		keep.ring_bell(idx)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if how in ["arrow", "bomb", "sword", "roll", "grapple"]:
			ring()

	func on_grapple(_from: Vector3) -> void:
		ring()


## The sluice gate: lifts a third per pressed plate; fully open = passable.
class Sluice extends StaticBody3D:
	var slab: Node3D
	var cs: CollisionShape3D
	var level := 0

	func _ready() -> void:
		set_meta("no_climb", true)
		slab = Node3D.new()
		add_child(slab)
		Toon.box(slab, Vector3(4.0, 4.6, 0.5), Color("6b5a40"), Vector3(0, 2.3, 0))
		for i in 4:
			Toon.box(slab, Vector3(4.1, 0.2, 0.6), BRASS_D, Vector3(0, 0.5 + i * 1.2, 0), Vector3.ZERO, false)
		cs = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4.2, 4.8, 0.8)
		cs.shape = sh
		cs.position.y = 2.4
		add_child(cs)

	func set_open(n: int, instant: bool = false) -> void:
		level = clampi(n, 0, 3)
		var y := level * 1.6
		if instant:
			slab.position.y = y
		else:
			var tw := create_tween()
			tw.tween_property(slab, "position:y", y, 0.8).set_trans(Tween.TRANS_BACK)
			Sfx.play("chest", 0.0, -4.0)
		cs.disabled = level >= 3

	func is_open() -> bool:
		return cs.disabled


## Optional: an old waterwheel. Spray it with Spout and it opens a hatch.
class Waterwheel extends StaticBody3D:
	var keep
	var hub: Node3D
	var spin := 0.0
	var soak := 0.0

	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0
		hub = Node3D.new()
		add_child(hub)
		for i in 8:
			var a := i * TAU / 8.0
			Toon.box(hub, Vector3(0.2, 1.6, 0.25), Color("8a5a2b"), Vector3(0, cos(a) * 1.0, sin(a) * 1.0), Vector3(rad_to_deg(a), 0, 0))
		Toon.cyl(hub, 0.3, 0.3, 0.4, BRASS, Vector3.ZERO, Vector3(0, 0, 90))
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.6
		cs.shape = sh
		add_child(cs)

	func on_water(_p) -> void:
		spin = minf(spin + 3.0, 20.0)
		soak += 1.0
		if soak >= 6.0 and keep:
			keep.on_wheel_spun()

	func _process(delta: float) -> void:
		hub.rotation.x += spin * delta
		spin = move_toward(spin, 0.0, 2.0 * delta)


## The tide basin: low tide = a dry pit with a sunken chest; high tide = the
## rafts float up flush with the ledges. Lantern: toggle_tide().
class TideBasin extends Node3D:
	var keep
	var high := false
	var level := -7.65
	var target := -7.65
	var water: MeshInstance3D
	var rafts: Array = []
	var moving := false
	const LOW := -7.65
	const HIGH := -0.35

	func _ready() -> void:
		add_to_group("tide_basin")
		water = Toon.box(self, Vector3(20, 0.3, 14), WATER, Vector3(0, LOW - 0.15, 0), Vector3.ZERO, false)
		water.material_override = Toon.mat(WATER.lightened(0.15), false, 0.5)
		water.transparency = 0.35
		for z in [3.5, -3.0]:
			var r := Raft.new()
			r.position = Vector3(1.0, LOW, z)
			add_child(r)
			rafts.append(r)
		# moon ring on the rim
		var ring := Toon.add_mesh(self, Toon.torus_mesh(1.1, 1.4), MOON, Vector3(4.0, 0.08, 9.4), Vector3.ZERO, false)
		ring.material_override = Toon.mat(MOON, false, 1.6)
		Toon.cyl(self, 0.5, 0.5, 0.06, STONE2, Vector3(4.0, 0.03, 9.4), Vector3.ZERO, false)

	func toggle_tide() -> void:
		set_high(not high)

	func set_high(v: bool, instant: bool = false) -> void:
		high = v
		target = HIGH if v else LOW
		Sfx.play("splash", 0.0, 3.0)
		if instant:
			level = target
			_apply()
		if Game.hud and not instant:
			Game.hud.toast("The little moon in the lantern pulls... and the tide comes RUSHING in!" if v else "The moonlight dims... and the tide drains away with a big slurp.", 2.5)
		# anyone standing in the basin floats up onto a raft
		var p = Game.player
		if v and p and is_instance_valid(p) and not p.in_boat:
			var lp := to_local(p.global_position)
			if absf(lp.x) < 10.0 and absf(lp.z) < 7.0 and lp.y < -1.0:
				var best: Node3D = rafts[0]
				for r in rafts:
					if (r as Node3D).position.distance_to(lp) < best.position.distance_to(lp):
						best = r
				if best.position.distance_to(lp) > 2.6:
					p.global_position = best.global_position + Vector3(0, 0.5, 0)
					p.velocity = Vector3.ZERO

	func _apply() -> void:
		water.position.y = level - 0.15
		for r in rafts:
			(r as Node3D).position.y = level

	func _physics_process(delta: float) -> void:
		if absf(level - target) > 0.001:
			level = move_toward(level, target, delta * 3.2)
			_apply()
		# at high tide, slipping off the rafts is a splash back to the ledge
		if high and absf(level - HIGH) < 0.05 and keep:
			var p = Game.player
			if p and is_instance_valid(p) and not p.in_boat:
				var lp := to_local(p.global_position)
				if absf(lp.x) < 10.0 and absf(lp.z) < 7.0 and lp.y < level - 0.6:
					keep.splash(p)


## A brass raft: rides the tide (the player rides along).
class Raft extends AnimatableBody3D:
	func _ready() -> void:
		sync_to_physics = false
		Toon.box(self, Vector3(4.0, 0.7, 4.0), Color("8a5a2b"), Vector3(0, 0, 0))
		Toon.box(self, Vector3(4.1, 0.15, 4.1), BRASS, Vector3(0, 0.3, 0), Vector3.ZERO, false)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4.0, 0.7, 4.0)
		cs.shape = sh
		add_child(cs)

	func top_y() -> float:
		return global_position.y + 0.35


## A star tile over the chasm: invisible (a faint twinkle) until the Tide
## Lantern's moonlight touches it, then solid for LIFE seconds.
class StarTile extends StaticBody3D:
	const LIFE := 14.0
	var t := 0.0
	var mesh: MeshInstance3D
	var twinkle: MeshInstance3D
	var cs: CollisionShape3D

	func _ready() -> void:
		add_to_group("star_reveal")
		mesh = Toon.box(self, Vector3(2.8, 0.4, 2.8), STAR, Vector3(0, -0.2, 0), Vector3(0, 45, 0), false)
		mesh.material_override = Toon.mat(STAR, false, 1.8)
		mesh.transparency = 0.25
		twinkle = Toon.add_mesh(self, Toon.prism_mesh(Vector3(0.35, 0.35, 0.06)), STAR, Vector3(0, 0.3, 0), Vector3.ZERO, false)
		twinkle.material_override = Toon.mat(STAR, false, 2.4)
		cs = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(2.8, 0.4, 2.8)
		cs.shape = sh
		cs.position.y = -0.2
		add_child(cs)
		_show(false)

	func _show(v: bool) -> void:
		mesh.visible = v
		cs.disabled = not v
		twinkle.visible = not v

	func is_solid() -> bool:
		return not cs.disabled

	func reveal() -> void:
		t = LIFE
		_show(true)
		Fx.sparks(global_position, STAR, 5)

	func _process(delta: float) -> void:
		twinkle.rotation.y += delta * 2.0
		twinkle.scale = Vector3.ONE * (0.6 + absf(sin(Game.now() * 2.5 + position.z)) * 0.6)
		if t > 0.0:
			t -= delta
			if t < 3.0:
				mesh.visible = int(t * 6.0) % 2 == 0
			if t <= 0.0:
				_show(false)


## The water spout that carries Wren back up to the whirlpool.
class WaterSpout extends Node3D:
	var keep
	var interact_radius := 2.6
	var col: MeshInstance3D

	func _ready() -> void:
		add_to_group("interactable")
		Toon.cyl(self, 1.4, 1.6, 0.3, BRASS_D, Vector3(0, 0.15, 0))
		col = Toon.cyl(self, 0.9, 1.2, 5.0, Color("8fd3ff"), Vector3(0, 2.6, 0), Vector3.ZERO, false)
		col.material_override = Toon.mat(Color("8fd3ff"), false, 0.8)
		col.transparency = 0.5

	func _process(delta: float) -> void:
		col.rotation.y += delta * 3.0
		col.scale.y = 1.0 + sin(Game.now() * 4.0) * 0.05

	func get_prompt() -> String:
		return "Ride the water spout up"

	func interact() -> void:
		keep.warp(false)


## The Star-Keepers' Log, carved on a brass panel (readable after the boss).
class LoreWall extends StaticBody3D:
	var keep
	var interact_radius := 3.0

	func _ready() -> void:
		add_to_group("interactable")
		Toon.box(self, Vector3(4, 3.2, 0.5), BRASS_D, Vector3(0, 1.6, 0))
		for i in 6:
			Toon.box(self, Vector3(randf_range(1.4, 3.2), 0.08, 0.05), STAR, Vector3(randf_range(-0.3, 0.3), 0.7 + i * 0.4, 0.28), Vector3.ZERO, false)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(4, 3.2, 0.5)
		cs.shape = sh
		cs.position.y = 1.6
		add_child(cs)

	func can_interact() -> bool:
		return Game.flag("or_boss")

	func get_prompt() -> String:
		return "Read the Star-Keepers' Log"

	func interact() -> void:
		keep.read_log()


## The whirlpool at sea: a spinning swirl; sail (or swim) in to dive.
class Whirlpool extends Node3D:
	var keep
	var interact_radius := 16.0
	var swirl: Node3D
	var spd := 1.6
	var _swim_t := 0.0

	func _ready() -> void:
		add_to_group("boat_talk")
		swirl = Node3D.new()
		swirl.position.y = 0.15
		add_child(swirl)
		for i in 4:
			var r := 9.0 - i * 2.0
			var ring := Toon.add_mesh(swirl, Toon.torus_mesh(r - 0.5, r), [Color("e8f6ff"), Color("9fd8ff"), Color("5fb8ff"), Color("2f6fb0")][i], Vector3(0, -i * 0.35, 0), Vector3.ZERO, false)
			ring.material_override = Toon.mat([Color("e8f6ff"), Color("9fd8ff"), Color("5fb8ff"), Color("2f6fb0")][i], false, 0.5)
			ring.transparency = 0.3
			ring.scale = Vector3(1.0, 0.4, 1.0)
		# three foamy spiral arms curling down into the middle
		for arm in 3:
			for j in 16:
				var k := j / 16.0
				var a := arm * TAU / 3.0 + k * PI * 1.6
				var r := 10.5 - k * 9.0
				var foam := Toon.box(swirl, Vector3(0.5 - k * 0.25, 0.1, 1.6), Color(1, 1, 1), Vector3(cos(a) * r, 0.12 - k * 0.9, sin(a) * r), Vector3(0, -rad_to_deg(a), 0), false)
				foam.material_override = Toon.mat(Color(1, 1, 1), false, 0.6)
		var core := Toon.cyl(swirl, 2.4, 0.1, 3.0, Color("1d3a6a"), Vector3(0, -1.6, 0), Vector3.ZERO, false)
		core.material_override = Toon.mat(Color("1d3a6a"), false, 0.0)
		var l := OmniLight3D.new()
		l.light_color = MOON
		l.omni_range = 14.0
		l.light_energy = 1.2
		l.position.y = 2.0
		add_child(l)
		Toon.sign_label(self, "Moonwell Whirlpool", Vector3(0, 6, 0), 70, MOON)

	func calm() -> void:
		spd = 0.5

	func _process(delta: float) -> void:
		swirl.rotation.y += delta * spd
		var p = Game.player
		if p == null or not is_instance_valid(p):
			return
		var d: float = Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		# first sight: start the side quest
		if d < 80.0 and not Game.flag("sq_orrery") and not Game.flag("sq_orrery_done") and Game.flag("rook_taken"):
			Story.start_quest("orrery")
			if p.in_boat and Game.hud:
				Game.hud.toast("Old Rudder: A WHIRLPOOL. With a brass bell on it. That's not a whirlpool, Wren, that's a DOORBELL.", 5.0)
		# swimming into the middle pulls you down
		if not p.in_boat and p.swimming and d < 4.0 and Game.can_act():
			_swim_t += delta
			if _swim_t > 0.5:
				_swim_t = 0.0
				keep.warp(true)
		else:
			_swim_t = 0.0

	func get_prompt() -> String:
		return "Dive into the whirlpool"

	func interact() -> void:
		keep.warp(true)


## On the star-buoy platform: dive in on foot.
class WhirlEntrance extends Node3D:
	var keep
	var interact_radius := 2.8

	func _ready() -> void:
		add_to_group("interactable")
		Toon.cyl(self, 0.9, 1.0, 0.25, BRASS, Vector3(0, 0.1, 0))
		var ring := Toon.add_mesh(self, Toon.torus_mesh(0.6, 0.85), MOON, Vector3(0, 0.26, 0), Vector3.ZERO, false)
		ring.material_override = Toon.mat(MOON, false, 1.6)

	func get_prompt() -> String:
		return "Dive into the whirlpool"

	func interact() -> void:
		keep.warp(true)


## Keys / Big Key / map + compass, at the left of the screen while inside.
class MapHud extends CanvasLayer:
	var keep
	var panel: Control

	func _ready() -> void:
		layer = 5
		panel = MapDraw.new()
		panel.keep = keep
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.position = Vector2(18, 230)
		panel.size = Vector2(150, 320)
		add_child(panel)
		panel.visible = false

	func _process(_d: float) -> void:
		var on: bool = keep.is_inside() and not (Game.hud and Game.hud.get("title_open"))
		if Cine.active():
			on = false
		panel.visible = on
		if on:
			panel.size = Vector2(150, 320 if Game.flag("or_map") else 56)
			panel.queue_redraw()


class MapDraw extends Control:
	var keep

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.1, 0.2, 0.55))
		draw_string(font, Vector2(10, 22), "Keys: %d" % keep.keys(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("fff7e0"))
		if Game.flag("or_bigkey") and not Game.flag("or_bigdoor"):
			draw_string(font, Vector2(90, 22), "BIG", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("c070ff"))
		if not Game.flag("or_map"):
			draw_string(font, Vector2(10, 46), "(no map yet)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.6))
			return
		# rooms: 240 m of tower squeezed into the panel
		var sc := 1.15
		var ox := size.x * 0.5
		var oy := 40.0
		var cur: int = -1
		var p = Game.player
		var lp := Vector3.ZERO
		if p:
			lp = keep.to_local(p.global_position)
			cur = keep.room_at(lp)
		for i in ROOMS.size():
			var row: Array = ROOMS[i]
			var w: float = float(row[2]) * sc * 0.5
			var d: float = float(row[3]) * sc
			var c := Vector2(ox, oy + (8.0 - float(row[1])) * sc)
			var r := Rect2(c - Vector2(w, d) * 0.5, Vector2(w, d))
			var seen: bool = Game.flag("or_seen_%d" % i)
			var col := Color("5aa9e6") if seen else Color(0.6, 0.7, 0.85, 0.35)
			if i == cur:
				col = Color("ffd23f")
			if i == ROOMS.size() - 1 and Game.flag("or_compass") and not Game.flag("or_boss"):
				col = Color("e0453a") if i != cur else col
			draw_rect(r, col)
			draw_rect(r, Color("1d2540"), false, 1.5)
		if Game.flag("or_compass"):
			for id in keep.chests:
				var ch = keep.chests[id]
				if is_instance_valid(ch) and not ch.opened:
					var cl: Vector3 = keep.to_local(ch.global_position)
					draw_circle(Vector2(ox + cl.x * sc * 0.5, oy + (8.0 - cl.z) * sc), 3.0, Color("ffd23f"))
		if p:
			draw_circle(Vector2(ox + lp.x * sc * 0.5, oy + (8.0 - lp.z) * sc), 3.5, Color("e0453a"))


# ====================================================================== tour

## Screenshot tour (main.gd --shot, --only=OR).
func debug_views() -> Array:
	return [
		{"name": "OR0_whirlpool", "pos": outside_point() + Vector3(0, 0.3, 4.0), "yaw": 0.0, "pitch": -0.25},
		{"name": "OR1_landing", "pos": to_global(Vector3(0, 0.5, 0.5)), "yaw": PI + 0.0, "pitch": -0.1},
		{"name": "OR2_bells", "pos": to_global(Vector3(0, 0.5, -16)), "yaw": PI + 0.0, "pitch": 0.05},
		{"name": "OR3_pump", "pos": to_global(Vector3(3, 0.5, -42)), "yaw": PI + 0.0, "pitch": -0.2},
		{"name": "OR4_cistern", "pos": to_global(Vector3(2, 0.5, -68)), "yaw": PI + 0.1, "pitch": -0.15},
		{"name": "OR5_pool", "pos": to_global(Vector3(0, 0.5, -95)), "yaw": PI + 0.0, "pitch": -0.2},
		{"name": "OR6_basin", "pos": to_global(Vector3(2, 0.5, -127.5)), "yaw": PI + 0.0, "pitch": -0.6, "items": ["tidelantern"]},
		{"name": "OR7_stars", "pos": to_global(Vector3(-2, 0.5, -153)), "yaw": PI + 0.0, "pitch": -0.3, "items": ["tidelantern"]},
		{"name": "OR8_orrery", "pos": to_global(Vector3(0, 0.5, -201)), "yaw": PI + 0.0, "pitch": -0.05},
	]
