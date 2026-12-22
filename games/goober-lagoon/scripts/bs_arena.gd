extends "res://scripts/bs_mission.gd"
## PILLOW BRAWL arenas (ARENA). One small screen, walls at both ends, a few toys.
## bs_brawl.gd starts it with main.set_meta("brawl_arena", i) + main.start_run_script(..., PATH).
##   ARENAS[i] = [title, biome]
##   pads: Array[Vector3]  spawn / respawn spots (bs_brawl picks the one farthest from others)
##   drop_x0 / drop_x1 / drop_y: where crates and rides fall in
## The camera is locked to X0..X1 (the whole arena on screen).
##   hills: Array[Rect2]   KING OF THE SLOP HILL spots (bs_brawl cycles through them)
##   hill_routes: Array    per hill, ground-level x's to head for first when the hill is up high
##                         (a spring, a step); bs_brawl.bot_goal walks bots there, then up
##   ax0 / ax1             this arena's walls = the camera lock (MOON BOUNCE is narrower)
## Gimmicks: RING STATION has a ZERO-G band (medium "space") above the deck; SUNKEN BALLROOM
## floods: the water rises to ~4.5 m and drains again (FLOOD_PERIOD s, `flood_y` = its top).

const Play = preload("res://scripts/bs_play.gd")

const ARENAS := [
	["PILLOW FORT", "beach"],
	["BUBBLE ROOFTOPS", "city"],
	["MOON BOUNCE", "moon"],
	["RING STATION", "station"],
	["SUNKEN BALLROOM", "trench"],
	["SLOP VOLCANO", "core"],
	["CLOUDPERCH SKYDECK", "launch"],
	["GOOBER GALLEON", "beach"],
	["NEON ARCADE", "city"],
	["CRYSTAL CAVERNS", "trench"],
]
const X0 := -1.0
const X1 := 31.0

var arena_id := 0
var pads: Array = []
var drop_x0 := 3.0
var drop_x1 := 27.0
var drop_y := 15.0
var hills: Array = []
var hill_routes: Array = []
var ax0 := X0
var ax1 := X1
var st: Dictionary
const FLOOD_PERIOD := 22.0
const FLOOD_LOW := -0.6
const FLOOD_HIGH := 4.6
var flood_y := -100.0          # SUNKEN BALLROOM: current water top (else -100)
var _flood: Node3D = null
var _flood_i := -1             # its entry in media
var _flood_t := 0.0
var _warned := false


func _init() -> void:
	title = "PILLOW BRAWL"
	subtitle = ""
	music = "m1"
	length = 40.0
	spawn = Vector3(6, 0.5, 0)


func build_steps() -> Array:
	if main != null and main.has_meta("brawl_arena"):
		arena_id = clampi(int(main.get_meta("brawl_arena")), 0, ARENAS.size() - 1)
	subtitle = str(ARENAS[arena_id][0])
	biome = str(ARENAS[arena_id][1])
	music = "brawl"   # AUDIO: the Pillow Brawl theme
	st = Kit.style(biome)
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, X0 - 30.0, X1 + 30.0),
		_build_arena,
		_walls,
		func(): Kit.finish(self),
	]


func _walls() -> void:
	Kit.wall(self, ax0 - 1.0, -4.0, 1.2, 26.0, st)
	Kit.wall(self, ax1 - 0.2, -4.0, 1.2, 26.0, st)


func _build_arena() -> void:
	match arena_id:
		0:
			# PILLOW FORT: a sandy floor, three ledges, springs in the corners, a swing up top
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.platform(self, 3.5, 3.6, 5.0, st)
			Kit.platform(self, 21.5, 3.6, 5.0, st)
			Kit.platform(self, 11.5, 6.8, 7.0, st)
			Kit.block(self, 9.0, 0.0, 1.6, 1.5, st)    # steps up to the side ledges (a jump is ~2.5 m)
			Kit.block(self, 19.4, 0.0, 1.6, 1.5, st)
			hill_routes = [[], [9.8], [20.2]]
			Play.spring(self, 1.5, 0.0, 9.0, st)
			Play.spring(self, 28.5, 0.0, 9.0, st)
			Play.swing_bar(self, 15.0, 12.6, 2.6, st)
			Kit.prop(self, "palm", 2.0, 0.0, -3.0)
			Kit.prop(self, "palm", 27.0, 0.0, -3.2, 1.2)
			Kit.prop(self, "rock", 15.0, 0.0, -2.8)
			pads = [Vector3(3, 0, 0), Vector3(27, 0, 0), Vector3(6, 3.6, 0), Vector3(24, 3.6, 0), Vector3(15, 6.8, 0), Vector3(12.5, 0, 0), Vector3(17.5, 0, 0)]   # clear of the steps
		1:
			# BUBBLE ROOFTOPS: two roofs over a bubbly gap (a goo net, never a pit), a lift in the gap
			Kit.ground(self, X0 - 2.0, 11.0, 0.0, st)
			Kit.ground(self, 19.0, X1 + 2.0, 0.0, st)
			# hills: the roof between the roofs (springs at both gap edges) and one on each roof
			# near the gap, so the other side can always pile in (no far-corner camping)
			hills = [Rect2(5.5, 0.0, 5.0, 3.0), Rect2(12.0, 8.2, 6.0, 3.0), Rect2(19.5, 0.0, 5.0, 3.0)]
			hill_routes = [[], [9.8, 20.2], []]
			Play.spring(self, 9.8, 0.0, 10.5, st)
			Play.spring(self, 20.2, 0.0, 10.5, st)
			Kit.ground(self, 11.0, 19.0, -3.0, st)
			Play.bounce_goo(self, 11.0, 19.0, -3.0, st, 6.5)
			Play.riser(self, 13.0, 0.5, 4.0, st, 5.0, 4.0)
			Play.mushroom(self, 5.0, 0.0, st, 6.0)
			Play.mushroom(self, 25.0, 0.0, st, 6.0)
			Kit.platform(self, 1.0, 6.0, 4.0, st)
			Kit.platform(self, 25.0, 6.0, 4.0, st)
			Kit.platform(self, 12.0, 8.2, 6.0, st)
			Kit.prop(self, "lamp", 7.0, 0.0, -2.2)
			Kit.prop(self, "lamp", 23.0, 0.0, -2.2)
			pads = [Vector3(2, 0, 0), Vector3(28, 0, 0), Vector3(3, 6, 0), Vector3(27, 6, 0), Vector3(15, 8.2, 0), Vector3(7, 0, 0), Vector3(23, 0, 0)]
		3:
			# RING STATION: a deck with two decks above it; the upper half is a ZERO-G band
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.platform(self, 3.0, 4.0, 6.0, st)
			Kit.platform(self, 21.0, 4.0, 6.0, st)
			Kit.platform(self, 12.0, 4.0, 6.0, st)
			Kit.platform(self, 7.0, 10.0, 4.0, st)
			Kit.platform(self, 19.0, 10.0, 4.0, st)
			Kit.zone(self, "space", Rect2(X0 - 2.0, 6.0, X1 - X0 + 4.0, 30.0))
			_band(Rect2(X0, 6.0, X1 - X0, 6.6), Color(0.55, 0.4, 1.0, 0.13), "ZERO-G")
			Kit.block(self, X0 - 2.0, 12.6, X1 - X0 + 4.0, 3.0, st, st["wall"])   # the roof: nobody floats off the top
			Play.spring(self, 15.0, 0.0, 8.0, st)
			Kit.prop(self, "antenna", 2.0, 0.0, -3.0)
			Kit.prop(self, "pipe", 27.0, 0.0, -2.6)
			pads = [Vector3(2, 0, 0), Vector3(28, 0, 0), Vector3(5, 4, 0), Vector3(24, 4, 0), Vector3(9, 10, 0), Vector3(10, 0, 0), Vector3(20, 0, 0)]
			hills = [Rect2(12.0, 4.0, 6.0, 3.0), Rect2(1.0, 0.0, 6.0, 3.0), Rect2(23.0, 0.0, 6.0, 3.0)]
			hill_routes = [[15.0], [], []]   # the middle deck: the spring under it
		4:
			# SUNKEN BALLROOM: a dance floor with a stage and balconies; the flood comes and goes
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.block(self, 11.0, 0.0, 8.0, 1.2, st)
			Kit.platform(self, 1.0, 5.5, 5.0, st)
			Kit.platform(self, 24.0, 5.5, 5.0, st)
			Kit.platform(self, 11.5, 7.0, 7.0, st)
			Play.mushroom(self, 7.5, 0.0, st, 5.5)
			Play.mushroom(self, 22.5, 0.0, st, 5.5)
			Play.spring(self, 10.2, 0.0, 9.5, st)    # up to the chandelier deck (the stage-top hill)
			Play.spring(self, 19.8, 0.0, 9.5, st)
			Kit.prop(self, "column", 4.0, 0.0, -2.8)
			Kit.prop(self, "column", 26.0, 0.0, -2.8)
			Kit.prop(self, "coral", 15.0, 1.2, -2.4)
			_flood = Kit.water(self, X0 - 1.0, X1 + 1.0, 6.0, -6.0, st)
			_flood_i = media.size() - 1
			_set_flood(FLOOD_LOW)
			pads = [Vector3(2, 0, 0), Vector3(28, 0, 0), Vector3(3, 5.5, 0), Vector3(26, 5.5, 0), Vector3(15, 7, 0), Vector3(13, 1.2, 0), Vector3(17, 1.2, 0)]
			hills = [Rect2(11.0, 1.2, 8.0, 3.0), Rect2(11.5, 7.0, 7.0, 3.0), Rect2(1.0, 5.5, 5.0, 3.0)]
			hill_routes = [[], [10.2, 19.8], [7.5]]   # the deck: a spring by the stage; the left balcony: the mushroom
		5:
			# SLOP VOLCANO: twin volcanic shelves over a bouncy magma crater + obsidian bridge & high summit
			Kit.ground(self, X0 - 2.0, 9.5, 0.0, st)
			Kit.ground(self, 20.5, X1 + 2.0, 0.0, st)
			Kit.ground(self, 9.5, 20.5, -2.6, st)
			Play.bounce_goo(self, 9.5, 20.5, -2.6, st, 8.8)
			Kit.platform(self, 10.5, 2.8, 9.0, st)
			Kit.platform(self, 1.5, 5.2, 5.5, st)
			Kit.platform(self, 23.0, 5.2, 5.5, st)
			Kit.platform(self, 11.5, 8.2, 7.0, st)
			Play.spring(self, 8.2, 0.0, 10.5, st)
			Play.spring(self, 21.8, 0.0, 10.5, st)
			Kit.prop(self, "rock", 3.5, 0.0, -2.8, 1.3)
			Kit.prop(self, "rock", 26.5, 0.0, -2.8, 1.3)
			Kit.prop(self, "pipe", 15.0, 2.8, -2.8)
			pads = [Vector3(2.5, 0, 0), Vector3(27.5, 0, 0), Vector3(4.0, 5.2, 0), Vector3(26.0, 5.2, 0), Vector3(15.0, 8.2, 0), Vector3(15.0, 2.8, 0), Vector3(6.5, 0, 0)]
			hills = [Rect2(10.5, 2.8, 9.0, 3.0), Rect2(11.5, 8.2, 7.0, 3.0), Rect2(2.0, 0.0, 6.0, 3.0)]
			hill_routes = [[8.2, 21.8], [8.2, 21.8], []]
		6:
			# CLOUDPERCH SKYDECK: high-altitude carrier deck with corner jet updrafts, bounce shrooms & sky swing
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.platform(self, 4.2, 4.0, 5.8, st)
			Kit.platform(self, 20.0, 4.0, 5.8, st)
			Kit.platform(self, 10.5, 7.6, 9.0, st)
			Play.updraft(self, 1.2, 0.0, 1.8, 8.4, st)
			Play.updraft(self, 27.0, 0.0, 1.8, 8.4, st)
			Play.mushroom(self, 11.2, 0.0, st, 6.4)
			Play.mushroom(self, 18.8, 0.0, st, 6.4)
			Play.swing_bar(self, 15.0, 12.2, 2.5, st)
			Kit.prop(self, "flag", 3.5, 0.0, -2.6, 1.2)
			Kit.prop(self, "flag", 26.5, 0.0, -2.6, 1.2)
			Kit.prop(self, "antenna", 15.0, 7.6, -2.6)
			Kit.prop(self, "girder", 8.0, 0.0, -3.0)
			Kit.prop(self, "girder", 22.0, 0.0, -3.0)
			pads = [Vector3(4.5, 0, 0), Vector3(25.5, 0, 0), Vector3(7.0, 4.0, 0), Vector3(23.0, 4.0, 0), Vector3(15.0, 7.6, 0), Vector3(15.0, 0, 0), Vector3(9.5, 0, 0)]
			hills = [Rect2(12.0, 0.0, 6.0, 3.0), Rect2(10.5, 7.6, 9.0, 3.0), Rect2(4.2, 4.0, 5.8, 3.0)]
			hill_routes = [[], [11.2, 18.8], [2.1]]
		7:
			# GOOBER GALLEON: pirate ship battle deck with raised bow/stern, dual masts & rigging crow's nest!
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.block(self, X0 - 1.0, 0.0, 6.2, 2.1, st)
			Kit.block(self, 24.8, 0.0, 7.2, 2.1, st)
			Kit.platform(self, 7.2, 4.6, 5.6, st)
			Kit.platform(self, 17.2, 4.6, 5.6, st)
			Kit.platform(self, 11.0, 8.5, 8.0, st)
			Play.spring(self, 4.5, 2.1, 8.8, st)
			Play.spring(self, 25.5, 2.1, 8.8, st)
			Play.swing_bar(self, 15.0, 12.4, 2.4, st)
			Kit.prop(self, "column", 10.0, 0.0, -2.6, 1.4)
			Kit.prop(self, "column", 20.0, 0.0, -2.6, 1.4)
			Kit.prop(self, "flag", 2.0, 2.1, -2.4, 1.3)
			Kit.prop(self, "flag", 28.0, 2.1, -2.4, 1.3)
			Kit.prop(self, "barrel", 15.0, 0.0, -2.4, 1.1)
			pads = [Vector3(2.2, 2.1, 0), Vector3(27.8, 2.1, 0), Vector3(10.0, 4.6, 0), Vector3(20.0, 4.6, 0), Vector3(15.0, 8.5, 0), Vector3(11.5, 0, 0), Vector3(18.5, 0, 0)]
			hills = [Rect2(12.0, 0.0, 6.0, 3.0), Rect2(11.0, 8.5, 8.0, 3.0), Rect2(7.2, 4.6, 5.6, 3.0)]
			hill_routes = [[], [4.5, 25.5], [4.5]]
		8:
			# NEON ARCADE: retro cabinet battle deck with twin corner springs, central stage & high balconies!
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.block(self, 11.5, 0.0, 7.0, 1.8, st)
			Kit.platform(self, 11.0, 4.4, 8.0, st)
			Kit.platform(self, 1.5, 6.8, 6.0, st)
			Kit.platform(self, 22.5, 6.8, 6.0, st)
			Kit.platform(self, 12.0, 9.2, 6.0, st)
			Play.spring(self, 2.2, 0.0, 10.2, st)
			Play.spring(self, 27.8, 0.0, 10.2, st)
			Play.mushroom(self, 9.2, 0.0, st, 6.6)
			Play.mushroom(self, 20.8, 0.0, st, 6.6)
			Kit.prop(self, "lamp", 5.5, 0.0, -2.2)
			Kit.prop(self, "lamp", 24.5, 0.0, -2.2)
			Kit.prop(self, "girder", 15.0, 4.4, -2.6)
			Kit.prop(self, "antenna", 15.0, 9.2, -2.4)
			pads = [Vector3(4.0, 0, 0), Vector3(26.0, 0, 0), Vector3(4.5, 6.8, 0), Vector3(25.5, 6.8, 0), Vector3(15.0, 4.4, 0), Vector3(15.0, 9.2, 0), Vector3(15.0, 1.8, 0)]
			hills = [Rect2(11.0, 4.4, 8.0, 3.0), Rect2(12.0, 9.2, 6.0, 3.0), Rect2(1.5, 6.8, 6.0, 3.0)]
			hill_routes = [[9.2, 20.8], [9.2, 20.8], [2.2]]
		9:
			# CRYSTAL CAVERNS: glowing underground grotto with central bouncy chasm, geysers & crystal bridges!
			Kit.ground(self, X0 - 2.0, 11.0, 0.0, st)
			Kit.ground(self, 19.0, X1 + 2.0, 0.0, st)
			Kit.ground(self, 11.0, 19.0, -2.4, st)
			Play.bounce_goo(self, 11.0, 19.0, -2.4, st, 8.2)
			Kit.platform(self, 3.0, 3.5, 6.2, st)
			Kit.platform(self, 20.8, 3.5, 6.2, st)
			Kit.platform(self, 10.5, 6.4, 9.0, st)
			Kit.platform(self, 12.2, 9.6, 5.6, st)
			Play.updraft(self, 1.4, 0.0, 1.7, 8.2, st)
			Play.updraft(self, 26.9, 0.0, 1.7, 8.2, st)
			Play.spring(self, 9.8, 0.0, 9.8, st)
			Play.spring(self, 20.2, 0.0, 9.8, st)
			Kit.prop(self, "coral", 5.5, 0.0, -2.4, 1.4)
			Kit.prop(self, "coral", 24.5, 0.0, -2.4, 1.4)
			Kit.prop(self, "column", 15.0, 6.4, -2.6, 1.2)
			pads = [Vector3(4.0, 0, 0), Vector3(26.0, 0, 0), Vector3(6.0, 3.5, 0), Vector3(24.0, 3.5, 0), Vector3(15.0, 6.4, 0), Vector3(15.0, 9.6, 0), Vector3(8.0, 0, 0)]
			hills = [Rect2(10.5, 6.4, 9.0, 3.0), Rect2(3.0, 3.5, 6.2, 3.0), Rect2(20.8, 3.5, 6.2, 3.0)]
			hill_routes = [[9.8, 20.2], [1.4], [26.9]]
		_:
			# MOON BOUNCE: low gravity, two seesaws, high ledges, a fan by each wall. Narrower
			# than the others (walls at 3 / 27): low gravity spreads fights out on a wide screen.
			ax0 = 3.0
			ax1 = 27.0
			drop_x0 = 6.0
			drop_x1 = 24.0
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.zone(self, "lowgrav", Rect2(X0 - 2.0, -6.0, X1 - X0 + 4.0, 40.0))
			Play.tipper(self, 6.0, 3.2, 5.0, st)
			Play.tipper(self, 19.0, 3.2, 5.0, st)
			Kit.platform(self, 3.0, 8.0, 4.0, st)
			Kit.platform(self, 23.0, 8.0, 4.0, st)
			Kit.platform(self, 8.0, 5.8, 2.5, st)     # steps: seesaw -> step -> ledge
			Kit.platform(self, 19.5, 5.8, 2.5, st)
			Play.updraft(self, 3.3, 0.0, 1.5, 7.6, st)    # fans by the walls, up to the high ledges
			Play.updraft(self, 25.2, 0.0, 1.5, 7.6, st)   # (the middle stays clear for the floor hill)
			Kit.prop(self, "antenna", 5.0, 0.0, -3.0)
			Kit.prop(self, "rock", 24.0, 0.0, -2.6)
			pads = [Vector3(5, 0, 0), Vector3(25, 0, 0), Vector3(5, 8, 0), Vector3(25, 8, 0), Vector3(10, 0, 0), Vector3(20, 0, 0), Vector3(15, 0, 0)]
			hills = [Rect2(12.0, 0.0, 6.0, 3.0), Rect2(3.0, 8.0, 4.0, 3.0), Rect2(23.0, 8.0, 4.0, 3.0)]
			hill_routes = [[], [8.5], [21.5]]
	if hills.is_empty():
		hills = [Rect2(12.0, 0.0, 6.0, 3.0), Rect2(3.5, 3.6, 5.0, 3.0), Rect2(21.5, 3.6, 5.0, 3.0)]
	spawn = pads[0] + Vector3(0, 0.5, 0)


func on_begin() -> void:
	if main != null and main.cam != null:
		main.cam.lock(ax0, ax1)
		main.cam.floor_y = 3.0
	# one fixed screen, heroes always on the play plane: platforms and toys never fade out
	# (the camera's occluder fade made MOON BOUNCE's seesaws look like see-through placeholders)
	for n in get_tree().get_nodes_in_group("bs_cam_fade"):
		if is_ancestor_of(n):
			n.remove_from_group("bs_cam_fade")


## A see-through tinted band with a label (RING STATION's zero-g strip).
func _band(r: Rect2, col: Color, text: String) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(r.size.x, r.size.y, 0.2)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(r.get_center().x, r.get_center().y, -1.6)
	add_child(mi)
	Kit.label(self, text, r.get_center().x, r.end.y - 1.2, -1.5, Color(0.8, 0.7, 1.0))


## SUNKEN BALLROOM: move the flood (visual + water medium) so its top sits at y.
func _set_flood(y: float) -> void:
	flood_y = y
	if _flood != null:
		_flood.position.y = y - 6.0
	if _flood_i >= 0 and _flood_i < media.size():
		media[_flood_i] = ["water", Rect2(X0 - 1.0, -6.0, X1 - X0 + 2.0, y + 6.0)]


func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if _flood == null or not started or (main != null and bool(main.get("paused"))):
		return
	_flood_t += dt
	# rest low, rise, hold high, drain (a smooth step each way)
	var ph := fposmod(_flood_t, FLOOD_PERIOD) / FLOOD_PERIOD
	var k := 0.0
	if ph < 0.35:
		k = 0.0
	elif ph < 0.5:
		k = smoothstep(0.35, 0.5, ph)
	elif ph < 0.8:
		k = 1.0
	else:
		k = 1.0 - smoothstep(0.8, 0.95, ph)
	_set_flood(lerpf(FLOOD_LOW, FLOOD_HIGH, k))
	if ph > 0.27 and ph < 0.35:
		if not _warned and main != null and main.fx != null:
			_warned = true
			main.fx.text(Vector3(15, 3.5, 1), "FLOOD INCOMING!", Color("5af0ff"), 1.6)
			main.play_sfx("alarm")
	else:
		_warned = false
