extends "res://scripts/bs_mission.gd"
## BIOSLOP sandbox (CORE): a short test mission that touches everything:
## flat ground, jump-throughs, a slope, a pit, crates, a barrel, a captive, waves,
## a vehicle spot, water, a low-gravity strip, a lock arena, a boss slot, the end.
## Also a worked example for LEVELS: build in small steps, then Kit.finish().

const GROUND_END := 262.0

var st: Dictionary


func _init() -> void:
	title = "SLOP SANDBOX"
	subtitle = "a test range for squad heroes"
	music = "m1"
	length = GROUND_END
	spawn = Vector3(4, 0.2, 0)
	biome = "beach"


func build_steps() -> Array:
	st = Kit.style(biome)
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, -40.0, GROUND_END + 40.0),
		_part_start,
		_part_slope,
		_part_water,
		_part_arena,
		_part_events,
		func(): Kit.finish(self),
	]


func _part_start() -> void:
	Kit.ground(self, -20.0, 60.0, 0.0, st)
	Kit.platform(self, 13.0, 3.0, 5.0, st)
	Kit.platform(self, 21.0, 5.6, 4.0, st)
	Kit.platform(self, 28.0, 3.0, 6.0, st)
	Kit.crate(self, 9.0, 0.0, "heavy")
	Kit.crate(self, 33.0, 3.0, "spread")
	Kit.crate(self, 42.0, 0.0, "goo")
	Kit.crate(self, 42.0, 1.3)
	Kit.barrel(self, 50.0, 0.0)
	Kit.wall(self, 55.0, 0.0, 1.6, 1.8, st)
	Kit.label(self, "BIOSLOP SANDBOX", 6.0, 6.5, -3.0, Color("ffd23f"))
	Kit.prop(self, "palm", 2.0, 0.0, -3.0)
	Kit.prop(self, "palm", 24.0, 0.0, -3.2, 1.2)
	Kit.prop(self, "rock", 37.0, 0.0, -2.6)
	Kit.prop(self, "barrel", 46.0, 0.0, -2.2)
	Kit.prop(self, "sign_post", 7.5, 0.0, -1.6)


func _part_slope() -> void:
	Kit.slope(self, 60.0, 0.0, 72.0, 3.0, st)
	Kit.ground(self, 72.0, 100.0, 3.0, st)
	Kit.pit(self, 100.0, 104.0, st)
	Kit.ground(self, 104.0, 128.0, 3.0, st)
	Kit.platform(self, 84.0, 6.5, 5.0, st)
	Kit.crate(self, 80.0, 3.0, "laser")
	Kit.crate(self, 110.0, 3.0, "rocket")
	Kit.prop(self, "palm", 76.0, 3.0, -3.0)
	Kit.prop(self, "lamp", 92.0, 3.0, -2.0)
	Kit.prop(self, "coral", 108.0, 3.0, -2.2)


func _part_water() -> void:
	Kit.ground(self, 128.0, 152.0, -3.0, st)
	Kit.water(self, 128.0, 152.0, 2.4, -3.0, st)
	Kit.block(self, 138.0, -3.0, 3.0, 2.0, st)
	Kit.ground(self, 152.0, 178.0, 3.0, st)
	Kit.label(self, "LOW GRAVITY", 165.0, 9.0, -3.0, Color("5af0ff"))
	Kit.platform(self, 166.0, 10.0, 4.0, st)
	Kit.crate(self, 168.0, 10.0, "flame")
	Kit.prop(self, "antenna", 160.0, 3.0, -3.0)
	Kit.zone(self, "lowgrav", Rect2(156.0, -10.0, 22.0, 60.0))


func _part_arena() -> void:
	Kit.ground(self, 178.0, GROUND_END, 3.0, st)
	Kit.platform(self, 204.0, 7.0, 5.0, st)
	Kit.platform(self, 216.0, 7.0, 5.0, st)
	Kit.prop(self, "girder", 196.0, 3.0, -4.0)
	Kit.prop(self, "girder", 226.0, 3.0, -4.0)
	Kit.prop(self, "flag", 240.0, 3.0, -1.5)
	Kit.label(self, "BOSS ARENA", 212.0, 13.0, -4.0, Color("ff7ad9"))


func _part_events() -> void:
	events = [
		{"x": 20.0, "type": "say", "text": "Welcome to the slop sandbox! Shoot stuff!", "who": "RADIO"},
		{"x": 40.0, "type": "wave", "foes": [
			{"kind": "dummy", "x": 44.0, "y": 0.0, "opts": {"hop": false}},
			{"kind": "dummy", "x": 47.0, "y": 0.0, "delay": 0.6, "opts": {"hop": true}},
		]},
		{"x": 70.0, "type": "wave", "foes": [
			{"kind": "slop_grunt", "x": 82.0, "y": 3.0},
			{"kind": "slop_grunt", "x": 88.0, "y": 3.0, "delay": 1.0},
		]},
		{"x": 98.0, "type": "lock", "w": 30.0, "until": "clear"},
		{"x": 98.0, "type": "wave", "foes": [
			{"kind": "dummy", "x": 94.0, "y": 8.0, "opts": {"shoot": 2.0}},
			{"kind": "dummy", "x": 80.0, "y": 8.0, "delay": 1.5, "opts": {"hop": true}},
		]},
		{"x": 105.0, "type": "checkpoint"},
		{"x": 118.0, "type": "captive", "item": "spread", "y": 3.0},
		{"x": 184.0, "type": "vehicle", "kind": "slop_tank", "y": 3.0},
		{"x": 156.0, "type": "medium", "kind": "lowgrav", "x0": 156.0, "x1": 178.0},
		{"x": 190.0, "type": "wave", "foes": [
			{"kind": "dummy", "x": 192.0, "y": 3.0, "opts": {"hop": true}},
		]},
		{"x": 232.0, "type": "boss", "id": "sandbox", "arena": Rect2(202.0, 3.0, 30.0, 17.0)},
		{"x": 246.0, "type": "end"},
	]
