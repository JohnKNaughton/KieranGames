extends Node3D
## Hoofbeat Isle (cell 3,4; replaced Gull's Rest). A big flat island with a
## timed horse jump course hosted by Colonel Canter.
##   start gate -> 12 obstacles + 3 checkpoint arches -> finish gate
## The timer and checkpoints only count while you're riding a horse, so the
## course can't be cheesed on foot with Wren's triple jump.
## Medals (Game.flags): hb_bronze / hb_silver / hb_gold (+Gem Container
## "c_hoofbeat" and the golden horse, who then lives in Windmere's VIP stall).
## Gull's Rest's 3 targets moved here (chest id "isle_3_4"), with a bonus
## "hb_trick" for hitting all three during one mounted run.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const NPCScript = preload("res://scripts/npc.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame start / results cards
const HorseScript = preload("res://scripts/horse.gd")
const Grass = preload("res://scripts/grass.gd")
const WindmereScript = preload("res://scripts/windmere.gd")

const G := 2.0
const R := 76.0
const SAND := Color("f2dc9b")
const GRASS := Color("62b844")
const DIRT := Color("d9b77a")
const WOOD := Color("a8743f")
const DARKWOOD := Color("6b4423")
const WHITE := Color("fbf6ea")
const A := 50.0          # track ellipse half-width (x)
const B := 40.0          # track ellipse half-depth (z)
const TRACK_W := 10.0

const GOLD_T := 26.0
const SILVER_T := 34.0
const BRONZE_T := 50.0
const MAX_T := 120.0
const PRIZE := {"bronze": 20, "silver": 50, "gold": 100}

const START_TH := 0.12
const FINISH_TH := TAU - 0.12
const CP_TH := [1.85, 3.25, 4.7]
## [theta, kind]
const OBSTACLES := [
	[0.45, "hedge"], [0.8, "rail"], [1.15, "water"], [1.5, "logs"],
	[2.2, "cow"], [2.55, "hay"], [2.9, "oxer"],
	[3.6, "wall"], [3.95, "water"], [4.3, "logs"],
	[5.1, "hedge"], [5.5, "triple"],
]
const TARGET_TH := [1.0, 3.4, 5.3]
const DOCK_DIR := Vector3(-0.4472136, 0, -0.8944272)   # toward Windmere

var world
var host
var gates := {}            # "start" / "finish" / "cp0".. -> Node3D
var cow_node: Node3D
var zzz: Label3D
var golden_horse
var rentals: Array = []
var podium: Node3D
var trophies := {}
var targets: Array = []
var chest_spawned := false
var target_hits := {}      # index -> true, ever (the chest)
var run_target_hits := {}  # index -> true, during this ride (the trick shot)
# course state
var running := false
var elapsed := 0.0
var next_cp := 0
var cow_jumped := false
var inside := {}           # gate name -> bool (edge detection)
var force_riding := false  # tests
var last_medal := ""
var t := 0.0


func build(w) -> void:
	world = w
	Toon.land(self, R + 8.0, R, -5.0, 1.0, SAND)
	Toon.land(self, R - 3.0, R - 8.0, 1.0, G, GRASS)
	_track()
	_gates()
	for o in OBSTACLES:
		_obstacle(float(o[0]), str(o[1]))
	_targets()
	_infield()
	_dock()
	_edge()


# ====================================================================== geometry helpers

static func track_pos(th: float) -> Vector3:
	return Vector3(cos(th) * A, G, sin(th) * B)


static func track_yaw(th: float) -> float:
	var tg := Vector3(-sin(th) * A, 0, cos(th) * B)
	return atan2(tg.x, tg.z)


## A node on the track at angle th, local +z pointing along the riding direction.
func _on_track(th: float, out: float = 0.0) -> Node3D:
	var n := Node3D.new()
	var p := track_pos(th)
	var radial := Vector3(cos(th) * B, 0, sin(th) * A).normalized()
	n.position = p + radial * out
	n.rotation.y = track_yaw(th)
	add_child(n)
	return n


func _collider(p: Node3D, pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	p.add_child(b)


func _track() -> void:
	var segs := 56
	for i in segs:
		var a0 := i * TAU / segs
		var a1 := (i + 1) * TAU / segs
		var p0 := track_pos(a0)
		var p1 := track_pos(a1)
		var d := p1 - p0
		var m := Toon.box(self, Vector3(TRACK_W, 0.06, d.length() + 0.8), DIRT, (p0 + p1) * 0.5 + Vector3(0, 0.03, 0), Vector3.ZERO, false)
		m.rotation.y = atan2(d.x, d.z)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# white marker posts on the inner rail every few segments
	for i in 28:
		var th := i * TAU / 28
		var radial := Vector3(cos(th) * B, 0, sin(th) * A).normalized()
		var p := track_pos(th) - radial * (TRACK_W * 0.5 + 0.6)
		Toon.box(self, Vector3(0.18, 0.9, 0.18), WHITE if i % 2 == 0 else Color("e0453a"), p + Vector3(0, 0.45, 0))


func _arch(th: float, title: String, col: Color, key: String) -> void:
	var n := _on_track(th)
	for sx in [-1.0, 1.0]:
		Toon.solid(n, Toon.cyl_mesh(0.3, 0.36, 7.0, 10), col, Vector3(sx * 5.8, 3.5, 0))
		Toon.ball(n, 0.45, Color("ffd23f"), Vector3(sx * 5.8, 7.2, 0))
	Toon.box(n, Vector3(12.2, 1.1, 0.4), col.darkened(0.15), Vector3(0, 6.6, 0))
	if key == "finish":
		for i in 12:
			Toon.box(n, Vector3(1.0, 0.5, 0.45), Color("161018") if i % 2 == 0 else WHITE, Vector3(-5.5 + i * 1.0, 6.85, 0), Vector3.ZERO, false)
			Toon.box(n, Vector3(1.0, 0.5, 0.45), WHITE if i % 2 == 0 else Color("161018"), Vector3(-5.5 + i * 1.0, 6.35, 0), Vector3.ZERO, false)
	var l := Toon.sign_label(n, title, Vector3(0, 8.0, 0), 64, Color("fff7e0"))
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	var l2 := Toon.sign_label(n, title, Vector3(0, 8.0, 0), 64, Color("fff7e0"))
	l2.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l2.rotation.y = PI
	gates[key] = n


func _gates() -> void:
	_arch(START_TH, "START", Color("4fa83d"), "start")
	_arch(FINISH_TH, "FINISH", Color("e0453a"), "finish")
	for i in CP_TH.size():
		_arch(float(CP_TH[i]), "CHECKPOINT %d" % (i + 1), Color("3f6fd9"), "cp%d" % i)


## Jumps: about 0.8-1.3 m tall, 8 m wide, with flag wings on each side.
func _obstacle(th: float, kind: String) -> void:
	var n := _on_track(th)
	var wdt := 8.0
	var h := 1.0
	match kind:
		"hedge":
			h = 1.1
			Toon.box(n, Vector3(wdt, h - 0.2, 1.4), Color("3f8f3a"), Vector3(0, (h - 0.2) * 0.5, 0))
			for i in 7:
				Toon.ball(n, 0.55, Color("4fa83d"), Vector3(-3.4 + i * 1.13, h - 0.25, 0), Vector3(1, 0.7, 1.3))
		"rail":
			h = 1.0
			for y in [0.35, 0.7, 1.0]:
				Toon.cyl(n, 0.1, 0.1, wdt, Color("e0453a") if y > 0.9 else WHITE, Vector3(0, y, 0), Vector3(0, 0, 90))
		"water":
			h = 0.8
			Toon.box(n, Vector3(wdt, h, 0.8), Color("3f8f3a"), Vector3(0, h * 0.5, -1.2))
			var pool := Toon.box(n, Vector3(wdt, 0.08, 3.6), Color("5ac8e6"), Vector3(0, 0.05, 1.4), Vector3.ZERO, false)
			pool.material_override = Toon.mat(Color("5ac8e6"), false, 0.25)
			Toon.box(n, Vector3(wdt + 0.4, 0.15, 0.25), WHITE, Vector3(0, 0.08, 3.3), Vector3.ZERO, false)
		"logs":
			h = 0.95
			for i in 3:
				var y := 0.28 if i < 2 else 0.72
				var z := -0.3 + i * 0.6 if i < 2 else 0.0
				Toon.cyl(n, 0.3, 0.3, wdt, Color("8a5a2b"), Vector3(0, y, z), Vector3(0, 0, 90), true, 10)
				for sx in [-1.0, 1.0]:
					Toon.cyl(n, 0.24, 0.24, 0.05, Color("e8c48a"), Vector3(sx * wdt * 0.5, y, z), Vector3(0, 0, 90), false, 10)
		"hay":
			h = 1.0
			for i in 4:
				Toon.solid_box(n, Vector3(1.9, 1.0, 1.1), Color("e8c45a"), Vector3(-2.9 + i * 1.95, 0.5, 0))
		"oxer":
			h = 1.1
			for z in [-0.8, 0.8]:
				Toon.cyl(n, 0.1, 0.1, wdt, Color("3f6fd9"), Vector3(0, h, z), Vector3(0, 0, 90))
				Toon.cyl(n, 0.1, 0.1, wdt, WHITE, Vector3(0, h * 0.55, z), Vector3(0, 0, 90))
		"wall":
			h = 1.2
			Toon.box(n, Vector3(wdt, h, 0.7), Color("c8402f"), Vector3(0, h * 0.5, 0))
			for r in 3:
				Toon.box(n, Vector3(wdt + 0.02, 0.05, 0.72), Color("f2e1c4"), Vector3(0, 0.3 + r * 0.32, 0), Vector3.ZERO, false)
			Toon.box(n, Vector3(wdt + 0.2, 0.15, 0.85), Color("c9c3d6"), Vector3(0, h + 0.05, 0))
		"triple":
			h = 1.3
			for i in 3:
				var y := 0.8 + i * 0.25
				Toon.cyl(n, 0.1, 0.1, wdt, Color("ffd23f") if i % 2 == 0 else WHITE, Vector3(0, y, -0.9 + i * 0.9), Vector3(0, 0, 90))
		"cow":
			h = 1.2
			_cow(n)
	_collider(n, Vector3(0, h * 0.5, 0), Vector3(wdt, h, 0.5 if kind != "cow" else 1.6))
	# wings with little flags (red on the right, white on the left, like the real thing)
	for sx in [-1.0, 1.0]:
		Toon.solid(n, Toon.cyl_mesh(0.12, 0.14, 2.2, 8), WHITE, Vector3(sx * (wdt * 0.5 + 0.3), 1.1, 0))
		Toon.box(n, Vector3(0.05, 0.4, 0.6), Color("e0453a") if sx > 0 else WHITE, Vector3(sx * (wdt * 0.5 + 0.3), 2.0, 0.3), Vector3.ZERO, false)


func _cow(n: Node3D) -> void:
	cow_node = Node3D.new()
	cow_node.rotation.y = PI * 0.5
	n.add_child(cow_node)
	Toon.ball(cow_node, 1.0, WHITE, Vector3(0, 0.62, 0), Vector3(1.0, 0.62, 1.9))
	for p in [Vector3(0.5, 0.95, 0.6), Vector3(-0.45, 0.9, -0.7), Vector3(0.2, 1.0, -0.2)]:
		Toon.ball(cow_node, 0.38, Color("161018"), p, Vector3(1.2, 0.5, 1.4), false)
	Toon.ball(cow_node, 0.5, WHITE, Vector3(0, 0.55, 2.1), Vector3(1, 0.85, 1.2))
	Toon.ball(cow_node, 0.34, Color("ff9ec4"), Vector3(0, 0.42, 2.6), Vector3(1.2, 0.8, 0.7))
	for sx in [-1.0, 1.0]:
		Toon.box(cow_node, Vector3(0.12, 0.03, 0.04), Color("161018"), Vector3(0.22 * sx, 0.72, 2.5), Vector3.ZERO, false)
		Toon.cyl(cow_node, 0.0, 0.08, 0.35, Color("f2e1c4"), Vector3(0.35 * sx, 1.05, 2.0), Vector3(0, 0, -40 * sx))
		Toon.ball(cow_node, 0.18, WHITE, Vector3(0.55 * sx, 0.85, 1.95), Vector3(1.4, 0.5, 0.8))
	Toon.cyl(cow_node, 0.04, 0.04, 1.0, WHITE, Vector3(0, 0.6, -1.9), Vector3(70, 0, 0))
	Toon.ball(cow_node, 0.1, Color("161018"), Vector3(0, 0.4, -2.35))
	# a cowbell, naturally
	Toon.cyl(cow_node, 0.08, 0.14, 0.2, Color("ffd23f"), Vector3(0, 0.15, 1.75))
	zzz = Toon.sign_label(n, "z z Z", Vector3(1.0, 2.4, 0), 70, Color("e8e2ff"))
	PropsScript.signpost(self, track_pos(2.2) - Vector3(cos(2.2) * B, 0, sin(2.2) * A).normalized() * 8.0, "Sign", [
		"PLEASE DO NOT WAKE GERTRUDE.",
		"Gertrude has been asleep since Tuesday. Which Tuesday? Unknown.",
		"Jumping over her is fine. She's used to it. She's a professional.",
	], 0)


func _targets() -> void:
	var id := "isle_3_4"
	var reward := {"glass": 40}
	var chest_pos := Vector3(30, G, 14)
	if Game.flag(id):
		chest_spawned = true
		PropsScript.chest(self, chest_pos, id, reward, -90)
	for ti in TARGET_TH.size():
		var th: float = TARGET_TH[ti]
		var radial := Vector3(cos(th) * B, 0, sin(th) * A).normalized()
		var lp := track_pos(th) + radial * 11.0
		Toon.rock(self, lp + Vector3(0, 0.0, 0), 1.6, Color("8d8a99"))
		targets.append(PropsScript.target(self, to_global(lp), to_global(track_pos(th) + Vector3(0, 2, 0)), _on_target.bind(ti, chest_pos, id, reward), 3.0))


func _on_target(ti: int, chest_pos: Vector3, id: String, reward: Dictionary) -> void:
	target_hits[ti] = true
	if running:
		run_target_hits[ti] = true
		if run_target_hits.size() == 3 and not Game.flag("hb_trick"):
			Game.set_flag("hb_trick")
			Game.add_glass(30)
			Game.hud.toast("TRICK SHOT! All three targets in one ride! +30 {cur}")
	if target_hits.size() == 3 and not Game.flag(id) and not chest_spawned:
		chest_spawned = true
		Game.hud.toast("All three targets hit! A chest appeared by the winner's circle!")
		PropsScript.chest(self, chest_pos, id, reward, -90)


func _infield() -> void:
	# winner's circle: a three-step podium, the Colonel and his megaphone
	var c := Vector3(30, G, 0)
	Toon.cyl(self, 8.5, 8.5, 0.12, Color("f4efe2"), c + Vector3(0, 0.06, 0), Vector3.ZERO, false, 24)
	podium = Node3D.new()
	podium.position = c + Vector3(-3, 0, -2)
	podium.rotation.y = PI * 0.5
	add_child(podium)
	Toon.solid_box(podium, Vector3(1.8, 1.4, 1.8), Color("ffd23f"), Vector3(0, 0.7, 0))
	Toon.solid_box(podium, Vector3(1.8, 1.0, 1.8), Color("c9c3d6"), Vector3(-1.8, 0.5, 0))
	Toon.solid_box(podium, Vector3(1.8, 0.7, 1.8), Color("d9884a"), Vector3(1.8, 0.35, 0))
	Toon.sign_label(self, "Winner's Circle", c + Vector3(-3, 4.2, -2), 48, Color("ffd23f"))
	for m in ["gold", "silver", "bronze"]:
		if Game.flag("hb_" + m):
			_trophy(m)
	host = world._npc(self, "Colonel Canter", {"skin": Color("f2c6a0"), "shirt": Color("c8402f"), "pants": Color("f4efe2"), "hair": Color("e8e2d0"), "hair_style": "bald", "beard": Color("e8e2d0"), "hat": "captain", "hat_color": Color("2b2f45"), "wide": 1.3, "scale": 1.05}, c + Vector3(4, 0, 4), talk_host)
	host.important = not Game.flag("hb_met")
	Toon.cyl(self, 0.12, 0.35, 0.8, Color("ffd23f"), c + Vector3(5.0, 1.3, 4.4), Vector3(0, 0, 70))
	PropsScript.signpost(self, c + Vector3(10, 0, -6), "Course rules", [
		"HOOFBEAT ISLE JUMP COURSE",
		"1. Ride through START. The clock only runs while you're in the saddle.",
		"2. Pass all three CHECKPOINT arches in order. Jump everything.",
		"3. Ride through FINISH. GOLD %d s, SILVER %d s, BRONZE %d s." % [int(GOLD_T), int(SILVER_T), int(BRONZE_T)],
		"4. Bonus: shoot all three targets during one ride. Show-off.",
	], -90)
	# grandstand
	var gs := Node3D.new()
	gs.position = Vector3(8, G, -18)
	gs.rotation.y = PI * 0.15
	add_child(gs)
	var seat_cols := [Color("e0453a"), Color("fbf6ea"), Color("3f6fd9")]
	for i in 4:
		Toon.solid_box(gs, Vector3(16, 0.7 * (i + 1), 1.6), seat_cols[i % 3], Vector3(0, 0.35 * (i + 1), -i * 1.6))
	for sx in [-8.0, 8.0]:
		Toon.cyl(gs, 0.12, 0.12, 5.0, DARKWOOD, Vector3(sx, 2.5, -5.6))
	for i in 5:
		Toon.box(gs, Vector3(3.4, 0.08, 4.0), Color("e0453a") if i % 2 == 0 else WHITE, Vector3(-6.8 + i * 3.4, 5.0, -4.0), Vector3(-10, 0, 0), false)
	# rental horses, tied up by a little shelter near the start
	var rs := Vector3(38, G, 18)
	Toon.solid_box(self, Vector3(8, 0.3, 4), DARKWOOD, rs + Vector3(0, 3.0, -1.5))
	for sx in [-3.8, 3.8]:
		Toon.cyl(self, 0.12, 0.12, 3.0, DARKWOOD, rs + Vector3(sx, 1.5, -3.2))
	Toon.sign_label(self, "Rental Horses (free!) (please return)", rs + Vector3(0, 4.2, -1.5), 40, Color("fff7e0"))
	var looks := [
		{"coat": Color("a86a3a"), "mane": Color("f5e6c8"), "blaze": true, "saddle": Color("3f6fd9")},
		{"coat": Color("8a8f99"), "mane": Color("2b2f45"), "spots": Color("fbf6ea"), "saddle": Color("e0453a")},
	]
	var names := ["Clip-Clop", "Noodle"]
	for i in 2:
		var h := HorseScript.spawn(self, rs + Vector3(-2.2 + i * 4.4, 0, 0), looks[i], names[i])
		h.rotation.y = PI * 0.5
		rentals.append(h)
	for p in [Vector3(-10, G, 6), Vector3(-24, G, -8), Vector3(0, G, 18)]:
		Grass.patch(self, p, 7.0, 16)
	for p in [Vector3(-16, G, 14), Vector3(-30, G, 4), Vector3(14, G, 14)]:
		_tree(p, randf_range(3.6, 4.6))


func _trophy(medal: String) -> void:
	if trophies.has(medal) or podium == null:
		return
	var x := 0.0 if medal == "gold" else (-1.8 if medal == "silver" else 1.8)
	var y := 1.4 if medal == "gold" else (1.0 if medal == "silver" else 0.7)
	var c: Color = {"gold": Color("ffd23f"), "silver": Color("e8e8f0"), "bronze": Color("d9884a")}[medal]
	var n := Node3D.new()
	n.position = Vector3(x, y, 0)
	podium.add_child(n)
	Toon.cyl(n, 0.25, 0.32, 0.2, c.darkened(0.2), Vector3(0, 0.1, 0))
	Toon.cyl(n, 0.06, 0.06, 0.4, c, Vector3(0, 0.4, 0))
	var cup := Toon.cyl(n, 0.42, 0.18, 0.55, c, Vector3(0, 0.85, 0))
	cup.material_override = Toon.mat(c, true, 0.35)
	trophies[medal] = n


func _tree(p: Vector3, h: float) -> void:
	Toon.solid(self, Toon.cyl_mesh(0.28, 0.4, h, 8), Color("8a5a2b"), p + Vector3(0, h * 0.5, 0))
	Toon.ball(self, h * 0.45, Color("4fb848"), p + Vector3(0, h * 1.15, 0), Vector3(1, 0.85, 1))


func _dock() -> void:
	var start := DOCK_DIR * (R - 2.0)
	var ln := 30.0
	var mid := start + DOCK_DIR * ln * 0.5
	Toon.solid_box(self, Vector3(8, 0.4, ln), WOOD, Vector3(mid.x, 0.8, mid.z), Vector3(0, rad_to_deg(atan2(DOCK_DIR.x, DOCK_DIR.z)), 0))
	var side := DOCK_DIR.cross(Vector3.UP)
	var k := 5.0
	while k < ln:
		for s in [-1.0, 1.0]:
			var p: Vector3 = start + DOCK_DIR * k + side * 3.7 * s
			Toon.cyl(self, 0.2, 0.22, 4.4, DARKWOOD, Vector3(p.x, -1.2, p.z))
		k += 5.0
	Toon.sign_label(self, "Hoofbeat Isle", start + DOCK_DIR * 6.0 + Vector3(0, 5.0, 0), 64, Color("ffd23f"))
	# a path from the dock to the track
	var a := start
	var b := DOCK_DIR * (B + 6.0)
	var d := b - a
	var m := Toon.box(self, Vector3(6, 0.06, d.length()), DIRT, (a + b) * 0.5 + Vector3(0, G + 0.03, 0), Vector3.ZERO, false)
	m.rotation.y = atan2(d.x, d.z)


func _edge() -> void:
	for i in 18:
		var a := i * TAU / 18.0 + 0.15
		var dir := Vector3(cos(a), 0, sin(a))
		if dir.dot(DOCK_DIR) > 0.96:
			continue
		Toon.palm(self, dir * (R - 5.0) + Vector3(0, 1.0, 0), randf_range(5.0, 7.0))
	for i in 8:
		var a := randf() * TAU
		Toon.rock(self, Vector3(cos(a) * (R + 2.0), 0.6, sin(a) * (R + 2.0)), randf_range(1.3, 2.4), Color("8d8a99"))
	# bunting between the start and finish arches
	for i in 9:
		var p := Vector3(A + 7.0, G + 3.2 - absf(i - 4.0) * 0.12, -8.0 + i * 2.0)
		Toon.box(self, Vector3(0.05, 0.5, 0.5), [Color("e0453a"), Color("ffd23f"), Color("3f6fd9")][i % 3], p, Vector3(0, 0, 0), false)
	for z in [-8.5, 8.5]:
		Toon.cyl(self, 0.1, 0.1, 3.6, DARKWOOD, Vector3(A + 7.0, G + 1.8, z))


# ====================================================================== riding check

## True if Wren is in the saddle. Duck-typed against the player so it works
## with whatever horse.gd exposes.
func riding() -> bool:
	if force_riding:
		return true
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return false
	for k in ["riding", "mounted", "on_horse", "horse", "mount"]:
		if k in p:
			var v = p.get(k)
			if v is bool:
				if v:
					return true
			elif v is Object:
				if is_instance_valid(v):
					return true
	if "state" in p and str(p.get("state")) in ["riding", "horse", "mounted"]:
		return true
	return false


# ====================================================================== course API

func course_start() -> void:
	running = true
	elapsed = 0.0
	next_cp = 0
	cow_jumped = false
	run_target_hits.clear()
	# targets pop back up for a fresh trick-shot attempt
	for tg in targets:
		if is_instance_valid(tg) and tg.hit:
			tg.hit = false
			tg.ring.material_override = Toon.mat(Color("e0453a"), false)
	Game.hud.toast("Colonel Canter: AND THEY'RE OFF!", 2.0)
	MG.start("Hoofbeat Jump Course", "Ride through all three arches, then the finish! Gold under %d s." % int(GOLD_T), [["sprint", "Gallop"], ["jump", "Jump"]])


func course_cancel(why: String) -> void:
	if not running:
		return
	running = false
	Game.hud.set_timer("")
	Game.hud.toast(why, 4.0)


func course_checkpoint(i: int) -> void:
	if not running or i != next_cp:
		return
	next_cp += 1
	Game.hud.toast("Checkpoint %d/%d  %.1f s" % [next_cp, CP_TH.size(), elapsed], 1.8)


func course_finish() -> void:
	if not running:
		return
	if next_cp < CP_TH.size():
		Game.hud.toast("Colonel Canter: You MISSED a checkpoint! Ride through all three arches!", 3.0)
		return
	running = false
	Game.hud.set_timer("")
	var tm := elapsed
	var best := float(Game.flags.get("hb_best_time", 0.0))
	if best <= 0.0 or tm < best:
		Game.flags["hb_best_time"] = snappedf(tm, 0.01)
		Game.request_save()
	var medal := ""
	if tm <= GOLD_T:
		medal = "gold"
	elif tm <= SILVER_T:
		medal = "silver"
	elif tm <= BRONZE_T:
		medal = "bronze"
	last_medal = medal
	var fresh_medal := medal != "" and not Game.flag("hb_" + medal)
	_award(medal, tm)
	var mname: String = {"gold": "Gold medal", "silver": "Silver medal", "bronze": "Bronze medal", "": "No medal"}[medal]
	MG.results("Hoofbeat Jump Course", {"score": "%.1f s  (%s)" % [tm, mname], "best": "%.1f s" % float(Game.flags.get("hb_best_time", tm)),
		"new_best": best <= 0.0 or tm < best, "reward": (Game.cur(int(PRIZE[medal])) if fresh_medal else ""), "won": medal != "",
		"note": "Ride through START to go again"}, false)


func _award(medal: String, tm: float) -> void:
	if medal == "":
		Game.say([["Colonel Canter", "%.1f seconds! A finish! Not a MEDAL finish, but the Colonel has seen worse. The Colonel has BEEN worse. Bronze is %d seconds. Again!" % [tm, int(BRONZE_T)]]])
		return
	var title: String = {"gold": "GOLD", "silver": "SILVER", "bronze": "BRONZE"}[medal]
	var fresh := not Game.flag("hb_" + medal)
	# earning a better medal also counts the lower ones (but only pays this one)
	for m in ["bronze", "silver", "gold"]:
		Game.set_flag("hb_" + m, Game.flag("hb_" + m) or m == medal)
		if Game.flag("hb_" + m):
			_trophy(m)
		if m == medal:
			break
	if not fresh:
		Game.say([["Colonel Canter", "%.1f seconds! %s again! The crowd goes mild! (You've already got that prize, champ. Go faster!)" % [tm, title]]])
		return
	var glass: int = PRIZE[medal]
	Game.add_glass(glass)
	var lines: Array = [["Colonel Canter", "%.1f SECONDS! THAT'S A %s! The Colonel is weeping! These are MANLY tears!" % [tm, title]], ["★ %s medal!" % title, "+%d {cur}" % glass]]
	if medal == "gold":
		if not Game.flag("c_hoofbeat"):
			Game.set_flag("c_hoofbeat")
			Game.add_container()
			lines.append(["★ Gem Container!", "Your Health Gems went up by one!"])
		lines.append(["Colonel Canter", "And for the champion, the Hoofbeat tradition: a GOLDEN horse, all your own! Her name is Sunny Goldbottom. She's FANCY. Don't let her near puddles."])
		lines.append(["Colonel Canter", "She'll board at Clementine's Stables in Windmere when you're done here. Clementine will be insufferable about it."])
		Game.set_flag("hb_golden_horse")
		spawn_golden()
	elif medal == "silver":
		lines.append(["Colonel Canter", "Gold is %d seconds, champ. Gold comes with a Gem Container AND a golden horse. Just saying. The Colonel is just SAYING." % int(GOLD_T)])
	else:
		lines.append(["Colonel Canter", "Silver is %d seconds. Gallop with {sprint}, and jump EARLY. Horses hate surprises. So does the Colonel." % int(SILVER_T)])
	await Game.say(lines)


func spawn_golden() -> void:
	if golden_horse != null and is_instance_valid(golden_horse):
		return
	golden_horse = HorseScript.spawn(self, Vector3(26, G, 6), WindmereScript.GOLDEN_LOOK, "Sunny Goldbottom")
	golden_horse.rotation.y = PI * 0.5


# ====================================================================== host dialog

func talk_host() -> void:
	if not Game.flag("hb_met"):
		await Game.say([
			["Colonel Canter", "HALT! Who approaches the Colonel? A CHALLENGER! The Colonel can smell it! Also hay. Mostly hay."],
			["Colonel Canter", "Welcome to Hoofbeat Isle, finest jump course on the sea! The Colonel built it himself. The Colonel also fell off it himself. Many times."],
			["Colonel Canter", "Ride through START, through all three CHECKPOINTS, over EVERY jump, and through FINISH. The clock only counts in the SADDLE. Feet are for walking, not for glory!"],
			["Colonel Canter", "GOLD, %d seconds: a Gem Container and a GOLDEN HORSE. Silver, %d. Bronze, %d. Each pays {cur} once." % [int(GOLD_T), int(SILVER_T), int(BRONZE_T)]],
			["Colonel Canter", "No horse? Take Clip-Clop or Noodle from the rental post. Or bring one from Clementine's on your boat. The Colonel respects a horse that SAILS."],
		])
		Game.set_flag("hb_met")
		host.important = false
		return
	var best := float(Game.flags.get("hb_best_time", 0.0))
	var hello := "The Colonel salutes you!" + (" Your best: %.1f s." % best if best > 0.0 else " No time on the board yet!")
	if Game.flag("hb_gold"):
		hello = "THE CHAMPION RETURNS! The Colonel had a statue made. It's of the Colonel, but you're in the background." + (" Best: %.1f s." % best if best > 0.0 else "")
	var react: String = load("res://scripts/story.gd").react("canter")
	if react != "" and randf() < 0.5:
		hello = react + " " + hello
	var r: int = await Game.ask("Colonel Canter", hello, ["How does the course work?", "Medal times?", "Any tips?", "Carry on, Colonel"])
	match r:
		0:
			Game.say([["Colonel Canter", "START, CHECKPOINT 1, 2, 3, FINISH! In the saddle the whole way. Hop off and you're DISQUALIFIED. The Colonel is strict but fair. Mostly strict."]])
		1:
			var got: Array = []
			for m in ["gold", "silver", "bronze"]:
				if Game.flag("hb_" + m):
					got.append(m)
			Game.say([["Colonel Canter", "GOLD %d s, SILVER %d s, BRONZE %d s. You've got: %s." % [int(GOLD_T), int(SILVER_T), int(BRONZE_T), ", ".join(got) if not got.is_empty() else "nothing yet. Yet!"]]])
		2:
			Game.say([["Colonel Canter", [
				"Hold {sprint} to gallop. A galloping horse jumps further. A walking horse jumps... politely.",
				"Don't wake Gertrude. Jumping over her is fine. WAKING her is a whole afternoon.",
				"The targets? Shoot all three in ONE ride and the Colonel will be very impressed. And pay you.",
				"Cut the corners on the bends, champ. The arches are wide. The Colonel's waistline is wider.",
			].pick_random()]])
		_:
			Game.say([["Colonel Canter", "CARRY ON! The Colonel will be here. The Colonel is always here. The Colonel lives in the grandstand."]])


# ====================================================================== per frame

func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	if zzz:
		zzz.position.y = 2.4 + sin(t * 1.5) * 0.25
		var near := 1.0
		if p != null and is_instance_valid(p):
			near = clampf((26.0 - zzz.global_position.distance_to(p.global_position)) / 8.0, 0.0, 1.0)
		zzz.modulate.a = (0.6 + 0.4 * sin(t * 1.5)) * near
		zzz.outline_modulate.a = zzz.modulate.a
		zzz.visible = near > 0.0
	if p == null or not is_instance_valid(p):
		return
	if Game.cell_of(p.global_position) != Vector2i(3, 4):
		if running:
			course_cancel("Colonel Canter: You left the ISLAND?! That's not on the course!")
		return
	var ride := riding()
	if running:
		elapsed += delta
		Game.hud.set_timer("%.1f s   CP %d/%d" % [elapsed, next_cp, CP_TH.size()])
		if not ride:
			course_cancel("Colonel Canter: DISMOUNTED! Hooves on the course, please! Ride through START to try again.")
			return
		if elapsed > MAX_T:
			course_cancel("Colonel Canter: Time's UP! The Colonel got bored. Ride through START to try again.")
			return
		if cow_node and not cow_jumped:
			var cl: Vector3 = (cow_node.get_parent() as Node3D).to_local(p.global_position)
			if absf(cl.x) < 4.5 and absf(cl.z) < 2.0 and cl.y > 0.9:
				cow_jumped = true
				Game.hud.toast("Gertrude: ...zzz... moo... zzz. (She slept right through it. Again.)", 2.5)
	for key in gates:
		var g: Node3D = gates[key]
		var lp := g.to_local(p.global_position)
		var now_in := absf(lp.x) < 6.0 and absf(lp.z) < 2.5 and lp.y > -1.0 and lp.y < 9.0
		var was_in: bool = inside.get(key, false)
		inside[key] = now_in
		if not now_in or was_in or not ride:
			continue
		if key == "start":
			if not running or (next_cp == 0 and elapsed > 2.0):
				course_start()
		elif key == "finish":
			course_finish()
		else:
			course_checkpoint(int(str(key).substr(2)))


func debug_views() -> Array:
	var c := global_position
	var s := track_pos(START_TH)
	var cp := track_pos(1.6)
	return [
		{"name": "40_hb_start", "pos": c + s + Vector3(12, 0.3, -16), "yaw": WindmereScript.look_yaw(s + Vector3(12, 0, -16), s + Vector3(-4, 0, 6)), "pitch": -0.15},
		{"name": "41_hb_course", "pos": c + Vector3(24, G + 0.3, -6), "yaw": WindmereScript.look_yaw(Vector3(24, 0, -6), cp), "pitch": -0.18},
		{"name": "42_hb_cow", "pos": c + track_pos(1.95) + Vector3(0, 0.3, 0), "yaw": WindmereScript.look_yaw(track_pos(1.95), track_pos(2.2)), "pitch": -0.2},
		{"name": "43_hb_dock", "boat": true, "pos": c + DOCK_DIR * (R + 40.0) + Vector3(8, 0, 0), "yaw": WindmereScript.look_yaw(DOCK_DIR * (R + 40.0), Vector3.ZERO)},
	]
