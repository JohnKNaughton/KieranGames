extends "res://scripts/bs_mission.gd"
## PILLOW BRAWL arenas (ARENA). One small screen, walls at both ends, a few toys.
## bs_brawl.gd starts it with main.set_meta("brawl_arena", i) + main.start_run_script(..., PATH).
##   ARENAS[i] = [title, biome]
##   pads: Array[Vector3]  spawn / respawn spots (bs_brawl picks the one farthest from others)
##   drop_x0 / drop_x1 / drop_y: where crates and rides fall in
## The camera is locked to X0..X1 (the whole arena on screen).

const Play = preload("res://scripts/bs_play.gd")

const ARENAS := [
	["PILLOW FORT", "beach"],
	["BUBBLE ROOFTOPS", "city"],
	["MOON BOUNCE", "moon"],
]
const X0 := -1.0
const X1 := 31.0

var arena_id := 0
var pads: Array = []
var drop_x0 := 3.0
var drop_x1 := 27.0
var drop_y := 15.0
var st: Dictionary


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
	Kit.wall(self, X0 - 1.0, -4.0, 1.2, 26.0, st)
	Kit.wall(self, X1 - 0.2, -4.0, 1.2, 26.0, st)


func _build_arena() -> void:
	match arena_id:
		0:
			# PILLOW FORT: a sandy floor, three ledges, springs in the corners, a swing up top
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.platform(self, 3.5, 3.6, 5.0, st)
			Kit.platform(self, 21.5, 3.6, 5.0, st)
			Kit.platform(self, 11.5, 6.8, 7.0, st)
			Play.spring(self, 1.5, 0.0, 9.0, st)
			Play.spring(self, 28.5, 0.0, 9.0, st)
			Play.swing_bar(self, 15.0, 12.6, 2.6, st)
			Kit.prop(self, "palm", 2.0, 0.0, -3.0)
			Kit.prop(self, "palm", 27.0, 0.0, -3.2, 1.2)
			Kit.prop(self, "rock", 15.0, 0.0, -2.8)
			pads = [Vector3(3, 0, 0), Vector3(27, 0, 0), Vector3(6, 3.6, 0), Vector3(24, 3.6, 0), Vector3(15, 6.8, 0), Vector3(10, 0, 0), Vector3(20, 0, 0)]
		1:
			# BUBBLE ROOFTOPS: two roofs over a bubbly gap (a goo net, never a pit), a lift in the gap
			Kit.ground(self, X0 - 2.0, 11.0, 0.0, st)
			Kit.ground(self, 19.0, X1 + 2.0, 0.0, st)
			Kit.ground(self, 11.0, 19.0, -3.0, st)
			Play.bounce_goo(self, 11.0, 19.0, -3.0, st, 6.5)
			Play.riser(self, 13.0, 0.5, 4.0, st, 5.0, 4.0)
			Play.mushroom(self, 5.0, 0.0, st, 6.0)
			Play.mushroom(self, 25.0, 0.0, st, 6.0)
			Kit.platform(self, 1.0, 6.0, 4.0, st)
			Kit.platform(self, 25.0, 6.0, 4.0, st)
			Kit.platform(self, 12.0, 9.0, 6.0, st)
			Kit.prop(self, "lamp", 9.0, 0.0, -2.2)
			Kit.prop(self, "lamp", 21.0, 0.0, -2.2)
			pads = [Vector3(2, 0, 0), Vector3(28, 0, 0), Vector3(3, 6, 0), Vector3(27, 6, 0), Vector3(15, 9, 0), Vector3(8, 0, 0), Vector3(22, 0, 0)]
		_:
			# MOON BOUNCE: low gravity, two seesaws, high ledges, a fan in the middle
			Kit.ground(self, X0 - 2.0, X1 + 2.0, 0.0, st)
			Kit.zone(self, "lowgrav", Rect2(X0 - 2.0, -6.0, X1 - X0 + 4.0, 40.0))
			Play.tipper(self, 5.0, 3.2, 6.0, st)
			Play.tipper(self, 19.0, 3.2, 6.0, st)
			Kit.platform(self, 1.0, 8.0, 4.0, st)
			Kit.platform(self, 25.0, 8.0, 4.0, st)
			Play.updraft(self, 14.0, 0.0, 2.0, 9.0, st)
			Kit.prop(self, "antenna", 3.0, 0.0, -3.0)
			Kit.prop(self, "rock", 26.0, 0.0, -2.6)
			pads = [Vector3(2, 0, 0), Vector3(28, 0, 0), Vector3(3, 8, 0), Vector3(27, 8, 0), Vector3(10, 0, 0), Vector3(20, 0, 0)]
	spawn = pads[0] + Vector3(0, 0.5, 0)


func on_begin() -> void:
	if main != null and main.cam != null:
		main.cam.lock(X0, X1)
		main.cam.floor_y = 3.0
