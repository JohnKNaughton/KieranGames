extends Node3D
## CLOUDPERCH MARKET: Giant floating Avian Sky Island high above Windmere (y = 185 m).
## Features a cliffside sky airstrip, glowing updraft crystals, cascading sky waterfalls,
## floating hot-air balloons, AI sky-patrol biplanes, bustling cobblestone feather market,
## rooftop lookout parkour, 10 hilarious pop-culture bird knockoff NPCs, biplane upgrade
## emporium, and quest hubs for Air Taxi, Battle Zone Carrier Flotilla, and Sky Ring Course!

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const PropsScript = preload("res://scripts/props.gd")
const Story = preload("res://scripts/story.gd")
const Glider = preload("res://scripts/glider.gd")
const Biplane = preload("res://scripts/sky_biplane.gd")

const SKY_Y := 185.0
const R := 66.0
const GRASS := Color("62bf58")
const STONE := Color("e6decb")
const CLIFF := Color("c6baa4")
const CLIFF2 := Color("9c8f7a")
const COBBLE := Color("ddd3be")
const WOOD := Color("a8743f")
const DARKWOOD := Color("654020")
const GOLD := Color("ffd23f")
const SKY_CYAN := Color("68e6ff")
const CRIMSON := Color("d94038")
const CREAM := Color("faf2df")
const TEAL := Color("2eb5b0")

var t := 0.0
var weathervane: Node3D
var balloons: Array = []           # [Node3D, base_pos, phase]
var ai_planes: Array = []          # [Node3D, radius, height, speed, phase, prop]
var bird_actors: Array = []        # [Node3D, wing_l, wing_r, phase, runner_r]
var quests_node: Node = null
var flotilla_node: Node = null
var zipline_node: Node = null


func _ready() -> void:
	name = "CloudperchMarket"
	var center := Game.cell_center(2, 2) + Vector3(0.0, SKY_Y, 0.0)
	position = center
	set_meta("sky_landmark", true)
	add_to_group("chart_marker")
	Game.add_island_spot("Cloudperch Market", center, 130.0)

	_build_sky_hull()
	_build_sky_airstrip()
	_build_market_town()
	_build_lookout_spire()
	_build_waterfalls_and_balloons()
	_build_ai_patrol_planes()
	_build_avian_cast()
	_register_thermals_and_music(center)

	# Attach Sky Quests manager (Air Taxi + Sky Ring Stunt Course)
	var QuestsScript = load("res://scripts/sky_quests.gd")
	quests_node = QuestsScript.new()
	quests_node.sky_island = self
	add_child(quests_node)

	# Attach Battle Zone Carrier Flotilla (north-east of Fort Turtlebury, cell 2,0)
	var FlotScript = load("res://scripts/sky_flotilla.gd")
	flotilla_node = FlotScript.new()
	Game.main.add_child(flotilla_node)

	# Attach Windmere <-> Cloudperch Sky-Zip Express (giant twin cables + ambient zooming NPCs!)
	var ZipScript = load("res://scripts/sky_zipline.gd")
	zipline_node = ZipScript.new()
	Game.main.add_child(zipline_node)


func chart_markers() -> Array:
	return [{"pos": global_position, "kind": "star", "color": Color("68e6ff"), "label": "Cloudperch Market (Sky)"}]


# =================================================================== sky island hull

func _build_sky_hull() -> void:
	# Broad sunlit sky plateau + tapered floating limestone underside
	Toon.land(self, R + 6.0, R + 1.0, -5.0, 0.0, STONE)
	Toon.land(self, R - 1.5, R - 4.0, 0.0, 1.4, GRASS)
	# Sculpted floating rock spire underbelly tapering down into glowing updraft crystals
	Toon.cyl(self, R * 0.42, R * 0.94, 18.0, CLIFF, Vector3(0, -14.0, 0), Vector3.ZERO, true, 16)
	Toon.cyl(self, R * 0.14, R * 0.44, 22.0, CLIFF2, Vector3(0, -33.0, 0), Vector3.ZERO, true, 12)
	# Glowing cyan Sky-Lift Updraft Crystals anchoring the island in mid-air!
	for k in 7:
		var a := k * TAU / 7.0
		var rad := 16.0 if k > 0 else 0.0
		var cy := -36.0 if k > 0 else -47.0
		var cry := Toon.cyl(self, 0.0, 3.2 if k == 0 else 2.2, 12.0 if k == 0 else 8.5, SKY_CYAN, Vector3(cos(a) * rad, cy, sin(a) * rad), Vector3(180, 0, 0), false, 6)
		cry.material_override = Toon.mat(SKY_CYAN, false, 1.9)
	# Fluffy sunlit cloud skirt hugging cleanly underneath the limestone rim
	for k in 12:
		var a := k * TAU / 12.0 + 0.15
		var cr := R * 0.88 + sin(k * 2.1) * 6.0
		var cl := Toon.ball(self, 10.0 + (k % 3) * 2.5, Color("ffffff"), Vector3(cos(a) * cr, -14.5 + (k % 2) * 2.0, sin(a) * cr), Vector3(1.5, 0.48, 1.25), false)
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Five floating satellite rocklets around the perimeter (keeping SW airstrip approach clear!)
	for k in 6:
		var a := k * TAU / 6.0 + 0.35
		if absf(wrapf(a - deg_to_rad(152.0), -PI, PI)) < 0.65:
			continue
		var d := R + 24.0 + (k % 2) * 10.0
		var sy := -4.0 + (k % 3) * 6.0
		var sp := Vector3(cos(a) * d, sy, sin(a) * d)
		Toon.cyl(self, 4.5, 8.5, 8.0, CLIFF, sp + Vector3(0, -4.0, 0), Vector3.ZERO, false, 8)
		Toon.cyl(self, 8.6, 8.6, 1.2, GRASS, sp + Vector3(0, 0.4, 0), Vector3.ZERO, false, 8)
		Toon.palm(self, sp + Vector3(1.2, 1.0, -0.5), 5.8, 12.0)


# =================================================================== sky airstrip

func _build_sky_airstrip() -> void:
	# Generous 50 m x 14 m cliffside Sky Airstrip jutting SW into open sky (yaw = -62 deg)
	var strip := Node3D.new()
	strip.name = "CloudperchAirstrip"
	var local_c := Vector3(-44.0, 1.4, 24.0)
	var yaw := deg_to_rad(-62.0)
	strip.position = local_c
	strip.rotation.y = yaw
	add_child(strip)

	Toon.solid_box(strip, Vector3(14.5, 1.2, 52.0), Color("8d7a60"), Vector3(0, -0.3, 6.0))
	Toon.box(strip, Vector3(13.2, 0.08, 50.5), Color("5c5244"), Vector3(0, 0.33, 6.0), Vector3.ZERO, false)
	# Heavy timber sky-trusses under the overhanging launch end
	for z in [16.0, 24.0, 30.0]:
		for sx in [-5.8, 5.8]:
			Toon.cyl(strip, 0.30, 0.35, 9.0, DARKWOOD, Vector3(sx, -4.2, z), Vector3(-28, 0, 0), false)
	# Crisp white runway thresholds & center dashes
	for sx in [-4.5, -2.2, 2.2, 4.5]:
		Toon.box(strip, Vector3(0.7, 0.05, 3.2), CREAM, Vector3(sx, 0.38, -15.5), Vector3.ZERO, false)
		Toon.box(strip, Vector3(0.7, 0.05, 3.2), CREAM, Vector3(sx, 0.38, 28.0), Vector3.ZERO, false)
	for k in 7:
		Toon.box(strip, Vector3(0.5, 0.05, 2.8), CREAM, Vector3(0, 0.38, -10.0 + k * 5.6), Vector3.ZERO, false)
	# Glowing golden landing lights along both edges + bright aerial Approach Arch!
	for k in 8:
		var lz := -16.0 + k * 6.4
		for sx in [-6.7, 6.7]:
			Toon.cyl(strip, 0.1, 0.12, 1.0, DARKWOOD, Vector3(sx, 0.8, lz))
			var g := Toon.ball(strip, 0.22, GOLD, Vector3(sx, 1.45, lz), Vector3.ONE, false)
			g.material_override = Toon.mat(GOLD, false, 2.2)
	# Golden Sky-Approach Ring hovering at the runway end so pilots spot it from afar!
	var arch := Toon.add_mesh(strip, Toon.torus_mesh(8.5, 9.2), GOLD, Vector3(0, 7.5, 34.0), Vector3(90, 0, 0), false)
	arch.material_override = Toon.mat(GOLD, false, 1.5)
	arch.add_to_group("cam_fade")

	# Cloudperch Flight Control Tower + rotating brass weathervane
	var tc := Vector3(11.5, 0.3, -10.0)
	Toon.solid_box(strip, Vector3(5.6, 11.0, 5.6), CREAM, tc + Vector3(0, 5.5, 0))
	Toon.box(strip, Vector3(6.8, 3.2, 6.8), Color("2c6294"), tc + Vector3(0, 12.2, 0))
	Toon.box(strip, Vector3(7.2, 1.5, 7.2), Color("8fe8ff"), tc + Vector3(0, 12.2, 0), Vector3.ZERO, false)
	Toon.cyl(strip, 0.0, 4.8, 3.4, CRIMSON, tc + Vector3(0, 15.5, 0), Vector3.ZERO, true, 4)
	Toon.sign_label(strip, "CLOUDPERCH AIRSTRIP", tc + Vector3(-0.5, 8.8, 3.2), 42, GOLD)
	weathervane = Node3D.new()
	weathervane.position = tc + Vector3(0, 17.5, 0)
	strip.add_child(weathervane)
	Toon.cyl(weathervane, 0.08, 0.08, 1.8, GOLD, Vector3.ZERO, Vector3.ZERO, false)
	Toon.box(weathervane, Vector3(0.14, 0.3, 3.2), GOLD, Vector3(0, 0.7, 0), Vector3.ZERO, false)

	# Two colorful parked NPC Biplanes beside the Sky Hangar!
	_build_parked_npc_plane(strip, Vector3(12.0, 0.35, 3.5), deg_to_rad(-110.0), Color("2f76d8"), CREAM)
	_build_parked_npc_plane(strip, Vector3(12.5, 0.35, 14.5), deg_to_rad(-95.0), Color("f0b429"), Color("388e3c"))

	# Register Cloudperch Sky Airstrip for Barnaby's autopilot return & Sky Whistle!
	var park_world: Vector3 = to_global(local_c + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.55, -8.5))
	Biplane.register_airstrip("Cloudperch Sky Airstrip", park_world, global_rotation.y + yaw)

	# Hidden Sky Hangar Chest tucked behind the control tower!
	PropsScript.chest(strip, tc + Vector3(5.2, 0.0, -3.6), "sky_chest_hangar", {"glass": 45}, 180)


static func _build_parked_npc_plane(parent: Node3D, at: Vector3, yaw_r: float, body_col: Color, trim_col: Color) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw_r
	parent.add_child(n)
	Toon.box(n, Vector3(1.1, 0.95, 2.6), body_col, Vector3(0, 1.15, 0.1))
	Toon.cyl(n, 0.18, 0.52, 2.4, body_col, Vector3(0, 1.15, -2.2), Vector3(-90, 0, 0), false, 10)
	Toon.cyl(n, 0.45, 0.54, 1.1, trim_col, Vector3(0, 1.15, 1.9), Vector3(90, 0, 0), false, 10)
	Toon.box(n, Vector3(6.8, 0.14, 1.35), body_col, Vector3(0, 0.85, 0.75))
	Toon.box(n, Vector3(7.6, 0.15, 1.45), body_col, Vector3(0, 2.25, 0.95))
	for sx in [-2.6, 2.6]:
		Toon.cyl(n, 0.04, 0.04, 1.4, DARKWOOD, Vector3(sx, 1.55, 0.85), Vector3.ZERO, false, 6)
	Toon.box(n, Vector3(2.8, 0.1, 0.8), trim_col, Vector3(0, 1.25, -3.1), Vector3.ZERO, false)
	Toon.box(n, Vector3(0.12, 1.0, 0.8), trim_col, Vector3(0, 1.7, -3.0), Vector3.ZERO, false)
	var prop := Node3D.new()
	prop.name = "Prop"
	prop.position = Vector3(0, 1.15, 2.55)
	Toon.box(prop, Vector3(2.0, 0.16, 0.06), GOLD, Vector3.ZERO, Vector3.ZERO, false)
	n.add_child(prop)
	return n


# =================================================================== market town

func _build_market_town() -> void:
	# Cobblestone Feather Plaza right at the heart of Cloudperch
	Toon.cyl(self, 28.0, 29.0, 0.25, COBBLE, Vector3(4.0, 1.45, -2.0), Vector3.ZERO, false, 24)
	# Central Golden Egg Fountain!
	var fc := Vector3(4.0, 1.55, -2.0)
	Toon.cyl(self, 5.4, 5.8, 1.1, STONE, fc + Vector3(0, 0.55, 0), Vector3.ZERO, true, 16)
	var pool := Toon.cyl(self, 4.7, 4.7, 0.2, Color("56d4ff"), fc + Vector3(0, 0.98, 0), Vector3.ZERO, false, 16)
	pool.material_override = Toon.mat(Color("56d4ff"), false, 0.6)
	Toon.cyl(self, 1.4, 1.8, 2.6, STONE, fc + Vector3(0, 1.8, 0), Vector3.ZERO, true, 10)
	var egg := Toon.ball(self, 1.65, GOLD, fc + Vector3(0, 4.5, 0), Vector3(0.85, 1.25, 0.85))
	egg.material_override = Toon.mat(GOLD, true, 0.45)
	Toon.sign_label(self, "FEATHER PLAZA", fc + Vector3(0, 7.2, 0), 46, GOLD)

	# 6 Vibrant Striped Market Stalls circling Feather Plaza!
	var stall_defs := [
		[Vector3(-12.0, 1.55, -18.0), 32.0, Color("7646b8"), CREAM, "HOOTSWORTH'S SKY EMPORIUM"],
		[Vector3(10.0, 1.55, -23.0), -12.0, CRIMSON, GOLD, "FEATHER & SEED BAKERY"],
		[Vector3(26.0, 1.55, -10.0), -68.0, TEAL, CREAM, "AVIAN AIR TAXI DESK"],
		[Vector3(24.0, 1.55, 12.0), -118.0, Color("f08c2b"), CREAM, "GOLDEN EGG BANK"],
		[Vector3(4.0, 1.55, 22.0), 178.0, Color("3c78d8"), GOLD, "SKY ACE OUTFITTERS"],
		[Vector3(-18.0, 1.55, 4.0), 102.0, Color("d94f8a"), CREAM, "CLOUD BERRY JUICE BAR"],
	]
	for sd in stall_defs:
		_build_market_stall(sd[0], float(sd[1]), sd[2], sd[3], str(sd[4]))

	# Charming Pastel Birdhouses / Avian Cottages around the outer ring
	Toon.house(self, Vector3(36.0, 1.4, -26.0), 7.5, 6.5, 4.6, CREAM, Color("3a7ad9"), -35)
	Toon.house(self, Vector3(44.0, 1.4, 2.0), 7.0, 6.0, 4.2, Color("fff0cf"), Color("e05248"), -85)
	Toon.house(self, Vector3(-28.0, 1.4, -30.0), 7.5, 6.5, 4.6, Color("f7e8ff"), Color("7f54c4"), 38)
	Toon.house(self, Vector3(26.0, 1.4, 34.0), 6.5, 5.5, 4.0, CREAM, TEAL, -145)

	# Chocobob's Cozy Golden Roost (east meadow)
	var rc := Vector3(38.0, 1.4, 20.0)
	for k in 10:
		var a := k * TAU / 10.0
		if k == 5:
			continue
		Toon.cyl(self, 0.14, 0.16, 1.5, WOOD, rc + Vector3(cos(a) * 6.5, 0.75, sin(a) * 6.5))
	Toon.solid_box(self, Vector3(2.4, 1.2, 1.6), Color("e8c95a"), rc + Vector3(3.0, 0.6, -2.5))
	Toon.sign_label(self, "CHOCOBOB'S ROOST", rc + Vector3(0, 3.6, -6.8), 38, GOLD)

	# Festive Sky Bunting + Trees + Ruby sparkles
	for k in 8:
		var a := k * TAU / 8.0
		var pos := fc + Vector3(cos(a) * 18.0, 0.0, sin(a) * 18.0)
		Toon.cyl(self, 0.1, 0.12, 5.6, DARKWOOD, pos + Vector3(0, 2.8, 0))
		var orb := Toon.ball(self, 0.30, GOLD if k % 2 == 0 else SKY_CYAN, pos + Vector3(0, 5.8, 0), Vector3.ONE, false)
		orb.material_override = Toon.mat(GOLD if k % 2 == 0 else SKY_CYAN, false, 1.6)
	for tp in [Vector3(-42, 1.4, -12), Vector3(-16, 1.4, -44), Vector3(18, 1.4, -44), Vector3(50, 1.4, -14), Vector3(46, 1.4, 24), Vector3(8, 1.4, 46)]:
		Toon.palm(self, tp, randf_range(6.2, 8.2), randf_range(8, 18))
	for rp in [Vector3(-6, 1.7, -8), Vector3(14, 1.7, -10), Vector3(15, 1.7, 6), Vector3(-8, 1.7, 10), Vector3(4, 1.7, -14)]:
		PropsScript.drop(to_global(rp), "glass")


func _build_market_stall(at: Vector3, yaw_deg: float, col1: Color, col2: Color, title: String) -> void:
	var st := Node3D.new()
	st.position = at
	st.rotation.y = deg_to_rad(yaw_deg)
	add_child(st)
	Toon.solid_box(st, Vector3(6.4, 1.25, 2.4), WOOD, Vector3(0, 0.62, 0))
	Toon.box(st, Vector3(6.6, 0.18, 2.6), CREAM, Vector3(0, 1.32, 0), Vector3.ZERO, false)
	for sx in [-2.9, 2.9]:
		for sz in [-1.0, 1.0]:
			Toon.cyl(st, 0.10, 0.12, 3.6, DARKWOOD, Vector3(sx, 1.8, sz))
	# Striped awning roof
	for k in 5:
		var ax := -2.56 + k * 1.28
		Toon.solid_box(st, Vector3(1.28, 0.22, 3.4), col1 if k % 2 == 0 else col2, Vector3(ax, 3.65, 0.1), Vector3(-12, 0, 0))
	Toon.sign_label(st, title, Vector3(0, 4.65, 1.5), 34, GOLD)
	PropsScript.crate(st, Vector3(-3.8, 0.0, 0.2), "random", true)
	PropsScript.crate(st, Vector3(3.8, 0.0, -0.3), "random", true)


# =================================================================== sky lookout spire

func _build_lookout_spire() -> void:
	# Stepped pastel Sky Lookout Spire on the northern cliff (fun rooftop parkour climb!)
	var sc := Vector3(2.0, 1.4, -44.0)
	Toon.solid_box(self, Vector3(12.0, 6.0, 12.0), STONE, sc + Vector3(0, 3.0, 0))
	Toon.solid_box(self, Vector3(8.5, 6.0, 8.5), CREAM, sc + Vector3(0, 9.0, 0))
	Toon.solid_box(self, Vector3(6.0, 5.5, 6.0), Color("e6f2ff"), sc + Vector3(0, 14.75, 0))
	# Spire balcony rim + golden dome
	Toon.solid_box(self, Vector3(7.4, 0.5, 7.4), GOLD, sc + Vector3(0, 17.6, 0))
	var beacon := Toon.ball(self, 1.4, SKY_CYAN, sc + Vector3(0, 21.5, 0), Vector3.ONE, false)
	beacon.material_override = Toon.mat(SKY_CYAN, false, 2.2)
	Toon.cyl(self, 0.25, 0.45, 3.6, GOLD, sc + Vector3(0, 19.3, 0), Vector3.ZERO, false)
	# Stepping sky-platforms spiraling up the spire so Wren can climb or glide right up!
	for k in 9:
		var a := deg_to_rad(130.0 + k * 38.0)
		var rad := lerpf(7.6, 4.6, float(k) / 8.0)
		var py := 1.8 + k * 1.9
		Toon.solid_box(self, Vector3(2.8, 0.45, 2.8), WOOD if k % 2 == 0 else TEAL, sc + Vector3(cos(a) * rad, py, sin(a) * rad), Vector3(0, -rad_to_deg(a), 0))
	# Hidden Sky Spire Chest at the summit!
	PropsScript.chest(self, sc + Vector3(1.8, 17.85, 0.0), "sky_chest_spire", {"glass": 50}, 180)
	Toon.sign_label(self, "SKY LOOKOUT SPIRE", sc + Vector3(0, 24.0, 0), 42, SKY_CYAN)


# =================================================================== waterfalls & balloons

func _build_waterfalls_and_balloons() -> void:
	# 3 Dramatic Sky Waterfalls tumbling off Cloudperch into the clouds!
	var wf_spots := [
		[Vector3(56.0, 1.2, -32.0), -58.0],
		[Vector3(-34.0, 1.2, -52.0), 145.0],
		[Vector3(34.0, 1.2, 52.0), -145.0],
	]
	var wmat := Toon.mat(Color("66e0ff"), false, 0.85).duplicate() as StandardMaterial3D
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.albedo_color = Color(0.42, 0.88, 1.0, 0.78)
	for wf in wf_spots:
		var p: Vector3 = wf[0]
		var yr: float = deg_to_rad(float(wf[1]))
		var n := Node3D.new()
		n.position = p
		n.rotation.y = yr
		add_child(n)
		var fall := Toon.box(n, Vector3(6.2, 62.0, 1.2), Color("66e0ff"), Vector3(0, -30.0, 2.0), Vector3.ZERO, false)
		fall.material_override = wmat
		fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mist := Toon.ball(n, 5.2, Color("ffffff"), Vector3(0, -58.0, 2.0), Vector3(1.5, 0.6, 1.4), false)
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Hidden Waterfall Chest on a mossy ledge beside the eastern waterfall!
	PropsScript.chest(self, Vector3(51.0, 1.4, -27.5), "sky_chest_falls", {"glass": 40}, -60)

	# 4 Bobbing Pastel Hot-Air Mooring Balloons floating around Cloudperch!
	var bcols := [CRIMSON, Color("3c8ce8"), Color("f5b82e"), Color("9d5ce6")]
	for k in 4:
		var a := k * TAU / 4.0 + 0.65
		var bp := Vector3(cos(a) * 62.0, 24.0 + (k % 2) * 8.0, sin(a) * 62.0)
		var bn := Node3D.new()
		bn.position = bp
		add_child(bn)
		Toon.ball(bn, 6.2, bcols[k], Vector3(0, 6.8, 0), Vector3(0.92, 1.18, 0.92))
		Toon.add_mesh(bn, Toon.torus_mesh(5.2, 5.8), CREAM, Vector3(0, 6.8, 0), Vector3.ZERO, false)
		Toon.box(bn, Vector3(2.2, 1.6, 2.2), WOOD, Vector3(0, -1.6, 0))
		for sx in [-0.9, 0.9]:
			Toon.cyl(bn, 0.04, 0.04, 3.0, DARKWOOD, Vector3(sx, 0.5, 0), Vector3.ZERO, false, 4)
		# Tether rope down to island edge
		Toon.cyl(bn, 0.05, 0.05, 22.0, CREAM, Vector3(0, -13.0, 0), Vector3.ZERO, false, 4)
		balloons.append([bn, bp, float(k) * 1.6])


# =================================================================== AI sky-patrol planes

func _build_ai_patrol_planes() -> void:
	var configs := [
		[108.0, 18.0, 0.34, 0.0, Color("3f8ff0"), GOLD],
		[134.0, 32.0, -0.26, 2.4, Color("57c45e"), CREAM],
	]
	for cfg in configs:
		var p := _build_parked_npc_plane(self, Vector3.ZERO, 0.0, cfg[4], cfg[5])
		var prop := p.get_node_or_null("Prop")
		ai_planes.append([p, float(cfg[0]), float(cfg[1]), float(cfg[2]), float(cfg[3]), prop])


# =================================================================== pop-culture bird knockoffs

func _build_avian_cast() -> void:
	# 1. Commander Kazoo (breegull flight marshal on the airstrip — Carrier Flotilla quest!)
	_spawn_bird("Commander Kazoo", Vector3(-34.0, 1.6, 17.5), 115.0, {
		"body": Color("e03e2d"), "belly": Color("ffe17a"), "wing": Color("c42c1e"),
		"beak": Color("f5b62e"), "beak_len": 0.42, "crest": Color("e03e2d"),
		"hat": "aviator", "scarf": Color("3f8ff0"), "scale": 1.12,
	}, _talk_kazoo, true)

	# 2. Admiral Duckworth (indignant sailor-capped white duck at Air Taxi desk!)
	_spawn_bird("Admiral Duckworth", Vector3(22.0, 1.55, -8.5), -68.0, {
		"body": Color("ffffff"), "belly": Color("f2f6ff"), "wing": Color("e6edf5"),
		"beak": Color("ff9f24"), "beak_flat": true, "beak_len": 0.36,
		"hat": "sailor", "shirt": Color("2752b8"), "scarf": CRIMSON, "scale": 1.05,
	}, _talk_duckworth, true)

	# 3. Sir Falco McCloud (cool blue space-ace falcon by his blue racer — Sky Ring Course!)
	_spawn_bird("Sir Falco McCloud", Vector3(-28.0, 1.6, 26.0), 38.0, {
		"body": Color("2e6bd4"), "belly": Color("eef6ff"), "wing": Color("1f4ea8"),
		"beak": Color("f0c43e"), "beak_len": 0.34, "crest": Color("d93a32"),
		"visor": Color("48ff7a"), "scarf": CRIMSON, "scale": 1.15,
	}, _talk_falco, true)

	# 4. Professor Hootsworth (spectacled snowy wizard-owl — Biplane Upgrades & Hats shop!)
	_spawn_bird("Professor Hootsworth", Vector3(-10.0, 1.55, -14.5), 32.0, {
		"body": Color("f5f0e6"), "belly": Color("ddd2be"), "wing": Color("cfc2a8"),
		"beak": Color("e8a832"), "beak_len": 0.22, "glasses": true,
		"hat": "wizard", "shirt": Color("5f3ca6"), "scale": 1.15,
	}, _talk_hootsworth, false)

	# 5. Big Canary (towering joyful 3.2 m bright-yellow feathered neighbor by the fountain!)
	_spawn_bird("Big Canary", Vector3(-3.0, 1.55, -6.5), 25.0, {
		"body": Color("ffe033"), "belly": Color("fff280"), "wing": Color("f5c822"),
		"beak": Color("ff8c2e"), "beak_len": 0.38, "crest": Color("ffe033"),
		"scale": 2.35,
	}, _talk_big_canary, false)

	# 6. Beep-Beep Strider (speedy indigo desert sprint-bird zooming around Feather Plaza!)
	_spawn_bird("Beep-Beep Strider", Vector3(4.0, 1.55, 16.0), 0.0, {
		"body": Color("3b5fe0"), "belly": Color("9ad8ff"), "wing": Color("2a45b5"),
		"beak": Color("f5b62e"), "beak_len": 0.48, "crest": Color("5b3fe0"),
		"tall": true, "scale": 1.05, "runner_r": 21.0,
	}, _talk_strider, false)

	# 7. Lady Kestrel (regal golden-winged sky-watcher atop Sky Lookout Spire!)
	_spawn_bird("Lady Kestrel", Vector3(0.4, 19.25, -44.0), 10.0, {
		"body": Color("e8a832"), "belly": CREAM, "wing": Color("c97b24"),
		"beak": Color("ffe27a"), "beak_len": 0.32, "hat": "crown", "scale": 1.15,
	}, _talk_kestrel, false)

	# 8. Chocobob (fluffy giant golden riding-bird clucking in the Roost!)
	_spawn_bird("Chocobob", Vector3(38.0, 1.4, 20.0), -110.0, {
		"body": Color("ffd84a"), "belly": Color("fff4b0"), "wing": Color("f2b824"),
		"beak": Color("f08e2b"), "beak_len": 0.34, "crest": Color("ffd84a"),
		"tall": true, "scale": 1.65,
	}, _talk_chocobob, false)

	# 9. Puffin McScrooge (top-hatted monocled sea-puffin guarding a ruby pile at Sky Bank!)
	_spawn_bird("Puffin McScrooge", Vector3(20.5, 1.55, 10.5), -118.0, {
		"body": Color("1f2430"), "belly": Color("ffffff"), "wing": Color("1a1e28"),
		"beak": Color("ff7828"), "beak_len": 0.35, "hat": "tophat", "glasses": true,
		"shirt": Color("274ca8"), "scale": 1.05,
	}, _talk_mcscrooge, false)

	# 10. Captain Crowbeard (pirate-hatted dramatic raven telling tales by the pier!)
	_spawn_bird("Captain Crowbeard", Vector3(-16.0, 1.55, 12.0), 75.0, {
		"body": Color("222330"), "belly": Color("323446"), "wing": Color("181924"),
		"beak": Color("d9b24a"), "beak_len": 0.42, "hat": "pirate", "scarf": CRIMSON, "scale": 1.12,
	}, _talk_crowbeard, false)


func _spawn_bird(bname: String, pos: Vector3, yaw_deg: float, style: Dictionary, talk: Callable, important: bool) -> Node3D:
	var holder := Node3D.new()
	holder.name = bname.replace(" ", "_")
	holder.position = pos
	holder.rotation.y = deg_to_rad(yaw_deg)
	holder.add_to_group("interactable")
	holder.set_meta("cue", "Talk")
	add_child(holder)

	var sc := float(style.get("scale", 1.0))
	var tall := bool(style.get("tall", false))
	var body_col: Color = style.get("body", Color("48a8e8"))
	var belly_col: Color = style.get("belly", CREAM)
	var wing_col: Color = style.get("wing", body_col.darkened(0.15))
	var beak_col: Color = style.get("beak", Color("ffaa2b"))
	var blen: float = float(style.get("beak_len", 0.32))

	var rig := Node3D.new()
	rig.scale = Vector3.ONE * sc
	holder.add_child(rig)

	var leg_h := 0.72 if tall else 0.36
	# Cute orange bird feet & legs
	for sx in [-0.15, 0.15]:
		Toon.cyl(rig, 0.04, 0.045, leg_h, beak_col, Vector3(sx, leg_h * 0.5, 0), Vector3.ZERO, false, 6)
		Toon.box(rig, Vector3(0.18, 0.05, 0.28), beak_col, Vector3(sx, 0.03, 0.08), Vector3.ZERO, false)

	# Plump feathered body + belly patch + tail feathers
	var by := leg_h + 0.48
	Toon.ball(rig, 0.46, body_col, Vector3(0, by, 0), Vector3(0.95, 1.12, 0.92))
	Toon.ball(rig, 0.36, belly_col, Vector3(0, by - 0.04, 0.16), Vector3(0.86, 0.96, 0.72), false)
	if style.has("shirt"):
		Toon.cyl(rig, 0.40, 0.44, 0.45, style["shirt"], Vector3(0, by - 0.06, 0), Vector3.ZERO, false, 10)
	# Tail feathers
	Toon.box(rig, Vector3(0.32, 0.10, 0.52), wing_col, Vector3(0, by - 0.18, -0.45), Vector3(24, 0, 0))
	# Animated wings
	var wl := Node3D.new()
	wl.position = Vector3(-0.42, by + 0.10, 0.0)
	rig.add_child(wl)
	Toon.ball(wl, 0.24, wing_col, Vector3(-0.10, -0.14, -0.02), Vector3(0.42, 1.35, 0.85))
	var wr := Node3D.new()
	wr.position = Vector3(0.42, by + 0.10, 0.0)
	rig.add_child(wr)
	Toon.ball(wr, 0.24, wing_col, Vector3(0.10, -0.14, -0.02), Vector3(0.42, 1.35, 0.85))

	# Head + expressive toon eyes + custom beak + hats/accessories
	var hy := by + (0.72 if tall else 0.58)
	if tall:
		Toon.cyl(rig, 0.12, 0.16, 0.36, body_col, Vector3(0, by + 0.45, 0.05), Vector3(12, 0, 0), false, 8)
	Toon.ball(rig, 0.34, body_col, Vector3(0, hy, 0.04), Vector3(1.0, 0.95, 1.0))
	for sx in [-0.14, 0.14]:
		Toon.ball(rig, 0.075, Color("ffffff"), Vector3(sx, hy + 0.06, 0.29), Vector3.ONE, false)
		Toon.ball(rig, 0.042, Color("15151d"), Vector3(sx, hy + 0.06, 0.34), Vector3.ONE, false)
	if bool(style.get("beak_flat", false)):
		Toon.box(rig, Vector3(0.28, 0.10, blen), beak_col, Vector3(0, hy - 0.04, 0.32 + blen * 0.4))
	else:
		Toon.cyl(rig, 0.0, 0.13, blen, beak_col, Vector3(0, hy - 0.02, 0.30 + blen * 0.45), Vector3(90, 0, 0), true, 8)

	if style.has("crest"):
		for k in 3:
			Toon.box(rig, Vector3(0.08, 0.28, 0.12), style["crest"], Vector3(0, hy + 0.36, -0.04 - k * 0.09), Vector3(-22 - k * 14, 0, 0), false)
	if style.has("scarf"):
		Toon.add_mesh(rig, Toon.torus_mesh(0.20, 0.29), style["scarf"], Vector3(0, hy - 0.26, 0.02), Vector3.ZERO, false)
	if bool(style.get("glasses", false)):
		for sx in [-0.14, 0.14]:
			Toon.add_mesh(rig, Toon.torus_mesh(0.08, 0.11), GOLD, Vector3(sx, hy + 0.06, 0.35), Vector3(90, 0, 0), false)
	if style.has("visor"):
		var vis := Toon.box(rig, Vector3(0.22, 0.14, 0.05), style["visor"], Vector3(0.14, hy + 0.06, 0.36), Vector3.ZERO, false)
		vis.material_override = Toon.mat(style["visor"], false, 1.5)
	match str(style.get("hat", "")):
		"aviator":
			Toon.ball(rig, 0.35, Color("6e3f22"), Vector3(0, hy + 0.08, 0.02), Vector3(1.04, 0.65, 1.05))
			for sx in [-0.12, 0.12]:
				Toon.cyl(rig, 0.08, 0.08, 0.06, GOLD, Vector3(sx, hy + 0.18, 0.28), Vector3(80, 0, 0), false, 10)
		"sailor":
			Toon.cyl(rig, 0.26, 0.32, 0.20, Color("2654c4"), Vector3(0, hy + 0.32, 0.02))
			Toon.box(rig, Vector3(0.06, 0.22, 0.04), Color("161924"), Vector3(0.05, hy + 0.20, -0.26), Vector3(-18, 0, 0), false)
		"wizard":
			Toon.cyl(rig, 0.0, 0.42, 0.72, Color("5f3ca6"), Vector3(0, hy + 0.60, 0.0), Vector3(-8, 0, 0))
			Toon.cyl(rig, 0.50, 0.50, 0.07, Color("48298a"), Vector3(0, hy + 0.26, 0.0), Vector3.ZERO, false)
		"tophat":
			Toon.cyl(rig, 0.24, 0.24, 0.46, Color("1d1e26"), Vector3(0, hy + 0.50, 0.02))
			Toon.cyl(rig, 0.40, 0.40, 0.06, Color("1d1e26"), Vector3(0, hy + 0.28, 0.02), Vector3.ZERO, false)
			Toon.cyl(rig, 0.25, 0.25, 0.08, CRIMSON, Vector3(0, hy + 0.34, 0.02), Vector3.ZERO, false)
		"pirate":
			Toon.box(rig, Vector3(0.82, 0.32, 0.36), Color("1e1f2b"), Vector3(0, hy + 0.36, 0.02))
			Toon.box(rig, Vector3(0.84, 0.06, 0.38), GOLD, Vector3(0, hy + 0.50, 0.02), Vector3.ZERO, false)
		"crown":
			Toon.add_mesh(rig, Toon.torus_mesh(0.22, 0.29), GOLD, Vector3(0, hy + 0.28, 0.02))

	# Floating name tag + quest exclamation marker when important
	var lbl := Toon.sign_label(holder, bname, Vector3(0, (hy + 0.85) * sc, 0), 34, GOLD if important else CREAM)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	# Attach lightweight interactable proxy script via dynamic inner helper
	var proxy := BirdNPC.new()
	proxy.npc_name = bname
	proxy.interact_radius = 4.2 * maxf(1.0, sc * 0.7)
	proxy.on_talk = talk
	holder.add_child(proxy)
	holder.remove_from_group("interactable")
	bird_actors.append([holder, wl, wr, randf() * TAU, float(style.get("runner_r", 0.0))])
	return holder


class BirdNPC extends Node3D:
	var npc_name := "Bird"
	var interact_radius := 4.2
	var on_talk: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Talk")

	func get_prompt() -> String:
		return "Talk to " + npc_name

	func interact() -> void:
		if on_talk.is_valid():
			on_talk.call()


# =================================================================== bird dialogue & quests

func _talk_kazoo() -> void:
	if flotilla_node != null and flotilla_node.has_method("talk_kazoo"):
		flotilla_node.call("talk_kazoo")
		return
	Game.say([["Commander Kazoo", "SQUAWK-HA! Keep those wings level, pilot!"]])


func _talk_duckworth() -> void:
	if quests_node != null and quests_node.has_method("talk_duckworth"):
		quests_node.call("talk_duckworth")
		return
	Game.say([["Admiral Duckworth", "QUACK-BLABBER! The Air Taxi dispatch is open for business!"]])


func _talk_falco() -> void:
	if quests_node != null and quests_node.has_method("talk_falco"):
		quests_node.call("talk_falco")
		return
	Game.say([["Sir Falco McCloud", "Hey Einstein, try doing a BARREL ROLL!"]])


func _talk_hootsworth() -> void:
	var opts: Array = []
	var actions: Array = []
	if not Game.flag("biplane_blasters"):
		opts.append("Triple Brass Blasters (45 {cur})")
		actions.append("blasters")
	if not Game.flag("biplane_turbo"):
		opts.append("Turbo Supercharger (55 {cur})")
		actions.append("turbo")
	if not Game.flag("biplane_rainbow"):
		opts.append("Rainbow Smoke Trails (30 {cur})")
		actions.append("rainbow")
	if not Game.flag("cos_aviator_goggles"):
		opts.append("Ace Aviator Goggles Hat (40 {cur})")
		actions.append("goggles")
	if opts.is_empty():
		await Game.say([
			["Professor Hootsworth", "Hoo-hoo! You've acquired EVERY enchanted aviation marvel in my Sky Emporium!"],
			["Professor Hootsworth", "Captain Barnaby sends his most distinguished barks!"],
		])
		return
	opts.append("Just browsing")
	actions.append("leave")
	await Game.say([["Professor Hootsworth", "Hoo-hoo! Welcome to Hootsworth's Sky Emporium! Care to upgrade that splendid WW1 biplane?"]])
	var pick: int = await Game.ask("Hootsworth's Sky Emporium", "What catches your eagle eye? (You have %d {cur})" % Game.glass, opts)
	if pick < 0 or pick >= actions.size():
		return
	var act: String = str(actions[pick])
	var prices := {"blasters": 45, "turbo": 55, "rainbow": 30, "goggles": 40}
	if not prices.has(act):
		return
	var cost: int = int(prices[act])
	if Game.glass < cost:
		await Game.say([["Professor Hootsworth", "Hoo! You're a few {cur} short for that wonder. Deliver an Air Taxi fare or blast those Flotilla carriers!"]])
		return
	Game.glass -= cost
	Game.stats_changed.emit()
	var pl = Biplane.active_plane()
	match act:
		"blasters":
			Game.set_flag("biplane_blasters")
			if pl:
				pl.call("refresh_upgrades")
			Music.stinger("item_get")
			await Game.say([["Professor Hootsworth", "Marvelous! A third rapid-fire Brass Blaster bolted straight onto your nose cowling!"]])
		"turbo":
			Game.set_flag("biplane_turbo")
			Music.stinger("item_get")
			await Game.say([["Professor Hootsworth", "Splendid! Your Turbo Boost now blasts through the clouds at 76 m/s!"]])
		"rainbow":
			Game.set_flag("biplane_rainbow")
			if pl:
				pl.call("refresh_upgrades")
			Music.stinger("item_get")
			await Game.say([["Professor Hootsworth", "Magnificent! Your wingtip ribbons now trail vivid rainbow sky-colors!"]])
		"goggles":
			await Story.give_cosmetic("aviator_goggles")
	Game.request_save()


func _talk_big_canary() -> void:
	await Game.say([
		["Big Canary", "Oh boy, hi there! Welcome to Cloudperch Market!"],
		["Big Canary", "Today's sky adventure is brought to you by the letter W — for WINGS, WIND, and WREN!"],
		["Big Canary", "And please give your cute beagle copilot an extra ear-scratch from me!"],
	])


func _talk_strider() -> void:
	await Game.say([
		["Beep-Beep Strider", "MEEP-MEEP!"],
		["Beep-Beep Strider", "(He zips two laps around your boots before you finish blinking.) MEEP!"],
	])


func _talk_kestrel() -> void:
	await Game.say([
		["Lady Kestrel", "Ah, a fearless climber — or a graceful sky-glider! Look out over the whole archipelago from up here."],
		["Lady Kestrel", "Every island below sparkles like a jewel. Don't forget to open the Sky Chest right beside me!"],
	])


func _talk_chocobob() -> void:
	await Game.say([
		["Chocobob", "KWEH!!"],
		["Chocobob", "(Chocobob puffs out his giant golden feathers happily. He seems very proud of his hairstyle.)"],
	])


func _talk_mcscrooge() -> void:
	var done_n := int(Game.flags.get("sky_taxi_done", 0))
	var flot := "DEFEATED!" if Game.flag("sq_sky_flotilla_done") else "still patrolling Fort Turtlebury"
	await Game.say([
		["Puffin McScrooge", "Bless me feathers! Ye've got %d {cur} jingling in yer pocket, lass!" % Game.glass],
		["Puffin McScrooge", "Let's check the Sky Ledger: Air Taxi deliveries: %d · Carrier Flotilla: %s. Work smarter, not harder — fly a biplane!" % [done_n, flot]],
	])


func _talk_crowbeard() -> void:
	await Game.say([
		["Captain Crowbeard", "CAW-HARR! Ye see that smoke on the northern horizon by Fort Turtlebury?"],
		["Captain Crowbeard", "Three giant Honking Armada Aircraft Carriers and two snooty Escort Blimps! Commander Kazoo's been itching for an ace pilot to light 'em up with fireworks!"],
	])


# =================================================================== thermals, music & process

func _register_thermals_and_music(center: Vector3) -> void:
	# Massive rising updraft thermal from Windmere up toward Cloudperch + perimeter sky-geyser!
	Glider.add_thermal(Vector2(center.x + 58.0, center.z + 18.0), 34.0, 9.5, SKY_Y + 65.0)
	Glider.add_thermal(Vector2(center.x - 52.0, center.z - 22.0), 28.0, 8.0, SKY_Y + 55.0)
	# Register windswept Andean/flamenco sky-island theme (Dragon Roost Island spirit!):
	# Warm mid-register breathy bamboo panflute, upfront driving Spanish nylon acoustic guitars,
	# shimmering charango, lyrical folk fiddle, crisp flamenco palmas handclaps, wooden castanets & cajon!
	if Music and Music.has_method("register_theme"):
		var INTRO_GTR := "A4:0.5 E5:0.5 A5:0.5 E5:0.5 C5:0.5 E5:0.5 A5:0.5 E5:0.5 | G4:0.5 D5:0.5 G5:0.5 D5:0.5 B4:0.5 D5:0.5 G5:0.5 D5:0.5 | F4:0.5 C5:0.5 F5:0.5 C5:0.5 A4:0.5 C5:0.5 F5:0.5 C5:0.5 | G4:0.5 B4:0.5 D5:0.5 G5:0.5 B5:0.5 A5:0.5 G5:0.5 E5:0.5"
		var A1 := "A4:0.5 C5:0.5 E5:1.0! D5:0.5 C5:0.5 B4:0.5 A4:0.5 | B4:1.0! G4:0.5 B4:0.5 D5:1.0 C5:0.5 B4:0.5 | A4:0.5 C5:0.5 F5:1.0! E5:0.5 D5:0.5 C5:0.5 A4:0.5 | B4:0.5 C5:0.25 B4:0.25 A4:0.5 G4:1.5 E4:0.5 G4:0.5 | A4:0.5 C5:0.5 E5:1.5! G5:0.5 E5:0.5 D5:0.5 | D5:1.0 B4:0.5 G4:0.5 B4:0.5 D5:0.5 C5:0.5 B4:0.5 | A4:0.5 C5:0.5 B4:0.5 A4:0.5 B4:0.5 D5:0.5 C5:0.5 B4:0.5 | A4:2.5 -:0.5 E5:0.5 G5:0.5"
		var A2 := "A5:1.0! E5:0.5 A5:0.5 G5:0.5 E5:0.5 D5:0.5 C5:0.5 | D5:1.0! B4:0.5 D5:0.5 G5:1.0 E5:0.5 D5:0.5 | C5:0.5 E5:0.5 A5:1.0! G5:0.5 F5:0.5 E5:0.5 C5:0.5 | G5:1.5! E5:0.5 C5:1.0 E5:0.5 G5:0.5 | A5:1.0! G5:0.5 F5:0.5 D5:1.0 F5:0.5 E5:0.5 | E5:0.5 D5:0.25 E5:0.25 D5:0.5 C5:0.5 A4:1.0 C5:1.0 | B4:0.5 E5:0.5 G#5:1.0! E5:0.5 D5:0.5 C5:0.5 B4:0.5 | A4:2.5 -:0.5 C5:0.5 E5:0.5"
		var B := "F5:1.5! E5:0.5 C5:1.0 A4:0.5 C5:0.5 | G5:1.5! E5:0.5 D5:1.0 B4:0.5 D5:0.5 | A5:1.5! G5:0.5 E5:1.0 C5:0.5 E5:0.5 | G5:1.5! E5:0.5 D5:1.5 B4:0.5 | F5:1.0 E5:0.5 D5:0.5 A4:1.0 D5:0.5 C5:0.5 | G5:1.0 E5:0.5 B4:0.5 E5:1.5! G5:0.5 | A5:0.5 G5:0.5 F5:0.5 A5:0.5 B5:0.5 A5:0.5 G5:0.5 B5:0.5 | B5:1.5! G#5:0.5 E5:1.0 B4:0.5 E5:0.5"
		var A3 := "A5:0.5 G5:0.5 E5:0.5 C5:0.5 E5:0.5 G5:0.5 A5:1.0! | G5:1.0 D5:0.5 B4:0.5 D5:0.5 G5:0.5 E5:0.5 D5:0.5 | C5:0.5 F5:0.5 A5:1.0! G5:0.5 F5:0.5 E5:0.5 C5:0.5 | D5:0.5 E5:0.25 D5:0.25 C5:0.5 B4:1.0 D5:0.5 G5:0.5 E5:0.5 | F5:1.0! E5:0.5 C5:0.5 A4:1.0 C5:0.5 F5:0.5 | G5:1.0! E5:0.5 D5:0.5 B4:1.0 D5:0.5 G5:0.5 | B4:0.5 E5:0.5 G#5:0.5 B5:0.5 G#5:0.5 B5:0.5 G#5:1.0! | A5:2.0 -:2.0"
		var H_A2 := "E5:1.0 C5:0.5 E5:0.5 E5:0.5 C5:0.5 B4:0.5 A4:0.5 | B4:1.0 G4:0.5 B4:0.5 D5:1.0 C5:0.5 B4:0.5 | A4:0.5 C5:0.5 F5:1.0 E5:0.5 D5:0.5 C5:0.5 A4:0.5 | E5:1.5 C5:0.5 G4:1.0 C5:0.5 E5:0.5 | F5:1.0 E5:0.5 D5:0.5 A4:1.0 D5:0.5 C5:0.5 | C5:1.0 B4:0.5 A4:0.5 E4:1.0 A4:1.0 | G#4:0.5 B4:0.5 E5:1.0 B4:0.5 A4:0.5 G#4:0.5 E4:0.5 | E4:2.5 -:1.5"
		var H_B := "C5:1.5 C5:0.5 A4:1.0 F4:0.5 A4:0.5 | D5:1.5 B4:0.5 B4:1.0 G4:0.5 B4:0.5 | E5:1.5 E5:0.5 C5:1.0 G4:0.5 C5:0.5 | D5:1.5 B4:0.5 B4:1.5 G4:0.5 | D5:1.0 C5:0.5 A4:0.5 F4:1.0 A4:0.5 A4:0.5 | E5:1.0 B4:0.5 G4:0.5 B4:1.5 E5:0.5 | F5:0.5 E5:0.5 C5:0.5 F5:0.5 G5:0.5 F5:0.5 D5:0.5 G5:0.5 | G#5:1.5 E5:0.5 B4:1.0 G#4:0.5 B4:0.5"
		var H_A3 := "E5:0.5 E5:0.5 C5:0.5 A4:0.5 C5:0.5 E5:0.5 E5:1.0 | D5:1.0 B4:0.5 G4:0.5 B4:0.5 D5:0.5 C5:0.5 B4:0.5 | A4:0.5 C5:0.5 F5:1.0 E5:0.5 D5:0.5 C5:0.5 A4:0.5 | B4:1.0 A4:0.5 G4:1.0 B4:0.5 D5:0.5 B4:0.5 | C5:1.0 C5:0.5 A4:0.5 F4:1.0 A4:0.5 C5:0.5 | D5:1.0 B4:0.5 B4:0.5 G4:1.0 B4:0.5 D5:0.5 | G#4:0.5 B4:0.5 E5:0.5 G#5:0.5 E5:0.5 G#5:0.5 E5:1.0 | E5:2.0 -:2.0"
		Music.register_theme("cloudperch", {
			"bpm": 120,
			"bpb": 4,
			"echo": 0.22,
			"chords": "Am G F G | Am G F G Am G F:2 G:2 Am | Am G F C Dm Am E7 Am | F G C G/B Dm Em F:2 G:2 E7 | Am G F G F G E7 Am",
			"parts": [
				# Warm, breathy Andean bamboo panflute lead in rich tenor-alto range (A4..A5)!
				{"inst": "panflute", "vol": 0.50, "notes": "-:16 " + A1 + " " + A2 + " " + B + " " + A3},
				# Front-and-center Spanish nylon acoustic guitar intro & rhythmic picking!
				{"inst": "nylon", "vol": 0.66, "pan": 0.34, "notes": INTRO_GTR + " -:128"},
				# Driving flamenco / island syncopated nylon guitar strumming across all 36 bars!
				{"inst": "nylon", "vol": 0.72, "pan": -0.40, "seq": "0:0.5 c:0.5! -:0.5 c:0.5 0:0.5 c:0.5! c:0.5 -:0.5", "low": 45},
				# Bright nimble nylon counter-arpeggio shimmering on right channel
				{"inst": "nylon", "vol": 0.40, "pan": 0.42, "seq": "0:0.25 1 2 3 2 1 2 3", "low": 57, "bars": [[4, 36]]},
				# High Andean charango offbeat sparkles (A2, Bridge, Climax)
				{"inst": "charango", "vol": 0.36, "pan": 0.48, "seq": "-:0.5 2:0.5 3:0.5 -:0.5 4:0.5 3:0.5 2:0.5 1:0.5", "low": 64, "bars": [[12, 36]]},
				# Lyrical folk fiddle harmonizing warmly a 3rd/6th below the panflute!
				{"inst": "fiddle", "vol": 0.22, "pan": -0.34, "notes": "-:48 " + H_A2 + " " + H_B + " " + H_A3},
				# Subtle soaring strings swelling behind the Bridge & Climax
				{"inst": "strings", "vol": 0.11, "pan": 0.30, "seq": "c*", "low": 57, "attack": 0.25, "bars": [[20, 35]]},
				# Syncopated acoustic folk bass groove
				{"inst": "bass", "vol": 0.52, "seq": "0:1.5 2:1.5 0:1", "low": 33},
				# ICONIC crisp flamenco palmas handclaps (right up front from bar 0!)
				{"kit": "....P......pp...", "step": 0.25, "vol": 0.74, "pan": -0.26},
				# Crisp Spanish/Andean wooden castanet snaps!
				{"kit": "..a...a...a..aa.", "step": 0.25, "vol": 0.58, "pan": 0.32},
				# Warm cajon / folk hand-drum groove
				{"kit": "k.....k.k..k....", "step": 0.25, "vol": 0.44},
				# Driving 16th-note windswept shaker
				{"kit": "h.h.h.h.h.h.h.h.", "step": 0.25, "vol": 0.24, "pan": 0.44},
				# Festive tambourine shimmer kicking in on A2, Bridge & Climax
				{"kit": "....t.......t...", "step": 0.25, "vol": 0.32, "pan": -0.44, "bars": [[12, 36]]},
			],
		})


func _process(delta: float) -> void:
	t += delta
	if weathervane:
		weathervane.rotation.y += delta * 1.4
	# Bobbing mooring balloons
	for b in balloons:
		var bn: Node3D = b[0]
		var base: Vector3 = b[1]
		var ph: float = b[2]
		bn.position.y = base.y + sin(t * 1.1 + ph) * 2.2
		bn.rotation.y = sin(t * 0.4 + ph) * 0.25
	# Circling AI Sky-Patrol Biplanes!
	for ap in ai_planes:
		var pn: Node3D = ap[0]
		var rad: float = ap[1]
		var hy: float = ap[2]
		var spd: float = ap[3]
		var ph: float = ap[4]
		var prop = ap[5]
		var a := t * spd + ph
		pn.position = Vector3(cos(a) * rad, hy + sin(t * 0.9 + ph) * 4.5, sin(a) * rad)
		var tang := Vector3(-sin(a) * signf(spd), 0.0, cos(a) * signf(spd))
		pn.rotation.y = atan2(tang.x, tang.z)
		pn.rotation.z = -0.32 * signf(spd)
		if prop:
			prop.rotation.z += delta * 36.0
	# Bird idle wing-flaps + Beep-Beep Strider sprinting happily around Feather Plaza!
	var p = Game.player
	var near_sky: bool = p != null and is_instance_valid(p) and (p as Node3D).global_position.distance_to(global_position) < 165.0
	if near_sky:
		for ba in bird_actors:
			var h: Node3D = ba[0]
			var wl: Node3D = ba[1]
			var wr: Node3D = ba[2]
			var ph: float = ba[3]
			var rr: float = ba[4]
			var fl := sin(t * (12.0 if rr > 0.0 else 3.2) + ph) * (0.35 if rr > 0.0 else 0.09)
			wl.rotation.z = fl
			wr.rotation.z = -fl
			if rr > 0.0:
				var sa := t * 0.72 + ph
				h.position = Vector3(4.0 + cos(sa) * rr, 1.55, -2.0 + sin(sa) * rr)
				h.rotation.y = atan2(-sin(sa), cos(sa))
	# Trigger Dragon Roost-inspired Cloudperch sky music while approaching or visiting high above Windmere!
	var near_music: bool = p != null and is_instance_valid(p) and (p as Node3D).global_position.distance_to(global_position) < 215.0 and p.global_position.y > SKY_Y - 58.0
	if Music:
		if near_music:
			if Music.force_track == "" and Music.is_ready("cloudperch"):
				Music.force_track = "cloudperch"
		elif Music.force_track == "cloudperch":
			Music.force_track = ""
