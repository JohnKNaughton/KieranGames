extends Node3D
## GRUMBLETIDE, grumpy keeper of the chart's edge (leviathan agent).
## The map has no invisible wall any more. Sail or swim past the outer edge of
## the chart (TRIGGER m from the centre on x or z; SOUTH_Z on the south side,
## where the second 5x5 grid lies) and a colossal sea
## serpent rises out of a darkening whirl, scoops up Old Rudder with Wren aboard
## (or just Wren when she swims, monkey followers and a deck horse included),
## rears up and TOSSES them in a big arc back to a random open-water spot in
## the central 9 cells of that grid (pick_landing / spot_ok). About 6.4 s; once seen it can
## be skipped with {cancel} / {jump} / {interact}.
## Unoccupied Old Rudder drifting out on his own is quietly put back in the
## middle (Wren can whistle for him). Spawned by main.gd; checks in
## leviathan_steps.gd (side_steps.gd). Screenshots: --only=LV.

const Ocean = preload("res://scripts/ocean.gd")
const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Naval = preload("res://scripts/naval_encounters.gd")
const SF = preload("res://scripts/side_followers.gd")

const SPEAKER := "Grumbletide"
const TRIGGER := 835.0          # |x| or -z past this (the grid ends at 800)
const SOUTH_Z := TRIGGER + 320.0 * 5.0   # z past this (the southern grid, Game.SOUTH, ends at 2400)
const CENTRE_HALF := 480.0      # the central 9 cells (1..3, 1..3) span -480..480
const INSET := 70.0             # keep this far inside that block's outer edges
const LAND_CLEAR := 40.0        # open water all round, at least this far
const ZONE_CLEAR := 80.0        # metres past a naval zone's leash radius
const CITADEL := Vector2(160, 160)
const CITADEL_R := 160.0
const FORT := Vector2(0, -640)  # Fort Turtlebury, cell (2,0): its flares, fleet and lane
const FORT_R := 300.0
const LANE := Rect2(60, -800, 80, 420)
const FALLBACK := Vector3(300, 0, -100)   # verified open water (leviathan_steps.gd)
const FALLBACK_S := Vector3(160, 0, 1440) # the same in the southern grid (a cell corner, far from any island)
# northfront agent: once "north_front_open" is set (first landing at Fort
# Turtlebury), the secret row north of row 0 over columns 1..3 (x -480..480,
# z -1120..-800) is open sea; Grumbletide guards that strip's own outer edges.
const NORTH_FLAG := "north_front_open"
const NORTH_X := 515.0          # |x| past this inside the strip (cells end at 480)
const NORTH_Z := 1155.0         # -z past this (the strip ends at 1120)

# timeline (s)
const T_RISE := 1.0
const T_UP := 2.3
const T_GRAB := 2.75
const T_HELD := 3.1
const T_RELEASE := 3.85
const FLY := 2.05
const T_LAND := T_RELEASE + FLY
const T_END := T_LAND + 0.6

# head keyframes (titan-local: +Z towards the target): [t, head pos, pitch (+ = nose up), jaw open]
const KEYS := [
	[0.0, Vector3(0, -62, -12), 0.6, 0.0],
	[T_RISE, Vector3(0, -52, -8), 0.6, 0.0],
	[T_UP, Vector3(0, 42, 4), -0.1, 0.55],
	[2.6, Vector3(0, 45, 7), -0.22, 0.3],
	[T_HELD, Vector3(0, 6, 40), -0.5, 0.05],
	[T_RELEASE, Vector3(0, 84, -14), 0.95, 0.4],
	[T_RELEASE + 0.45, Vector3(0, 74, -20), 0.5, 0.1],
	[T_RELEASE + 1.9, Vector3(0, -75, -30), 0.4, 0.0],
]

const BODY := Color("2f7f9c")
const BODY_DK := Color("22607a")
const BODY_LT := Color("49a3bd")
const BELLY := Color("f0e2b6")
const CORAL := Color("f08a52")
const BARNACLE := Color("ece4cf")
const EYE_GOLD := Color("ffc23d")

const LINES_RISE := [
	"Grumbletide: HRRRMMM. This is where the chart ENDS, little one.",
	"Grumbletide: HRRMM. You again? The edge is MINE to mind.",
	"Grumbletide: Nothing out here but fog and me. And I'm busy.",
]
const LINES_TOSS := [
	"Grumbletide: Back you go!",
	"Grumbletide: Back you go, little one. Mind the landing.",
	"Grumbletide: Shoo. SHOO.",
]
const CRANK_GRAB := [
	"Old Rudder: HEY! Put me DOWN, you overgrown bath plug!",
	"Old Rudder: Not AGAIN! My keel! My DIGNITY!",
	"Old Rudder: I am a BOAT, not a BEACH BALL!",
]
const CRANK_LAND := [
	"Old Rudder: ...I meant to do that. Nobody saw anything.",
	"Old Rudder: I've got sea serpent spit in my rigging. Lovely.",
	"Old Rudder: Next time we READ THE CHART, Wren.",
]

const SR := 22050

var busy := false
var kind := ""                  # "boat" or "swim"
var st := 0.0
var tosses := 0                 # completed tosses (tests)
var last_landing := Vector3.INF
var skip_req := false
var skipping := false
var cool := 0.0
var rng := RandomNumberGenerator.new()

var origin := Vector3.ZERO      # where the target was grabbed (xz, y 0)
var out_dir := Vector3.RIGHT    # outward (off the map)
var side_dir := Vector3.FORWARD
var landing := Vector3.ZERO
var land_yaw := 0.0
var start_pos := Vector3.ZERO
var release_pos := Vector3.ZERO
var start_yaw := 0.0
var fired := {}
var shake := 0.0
var shape_was := false
var horse_ref: Node3D = null

var titan: Node3D
var head: Node3D
var jaw: Node3D
var segs: Array = []            # neck segment nodes
var humps: Array = []           # [node, local base, phase]
var collar: MeshInstance3D
var whirl: Node3D
var whirl_rings: Array = []
var whirl_disc: MeshInstance3D
var overlay: ColorRect
var parts: Array = []           # giant splash droplets {n, v, life, max, s}
var puff_mesh: SphereMesh

var _streams := {}
var _smutex := Mutex.new()
var _stask := -1


func _init() -> void:
	name = "LeviathanEdge"


func _ready() -> void:
	process_priority = 100           # after the boat, player, horse and monkeys
	rng.randomize()
	if Sfx.has_method("register_voice"):
		Sfx.register_voice(SPEAKER, "titan")
	puff_mesh = Toon.sphere_mesh(1.0, -1.0, 10, 5)
	_build_titan()
	_build_whirl()
	var cl := CanvasLayer.new()
	cl.layer = -1                    # tints the 3D view, under the HUD
	add_child(cl)
	overlay = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.color = Color(0.04, 0.05, 0.16, 0.0)
	overlay.visible = false
	cl.add_child(overlay)
	_stask = WorkerThreadPool.add_task(_synth_all, false, "leviathan sfx")


func _exit_tree() -> void:
	if _stask != -1:
		WorkerThreadPool.wait_for_task_completion(_stask)
		_stask = -1
	if busy:
		busy = false
		Game.unlock()
		if Game.rig != null and is_instance_valid(Game.rig):
			Game.rig.end_cine()


# ====================================================================== trigger

static func outside(p: Vector3) -> bool:
	if absf(p.x) <= TRIGGER and p.z >= -TRIGGER and p.z <= SOUTH_Z:
		return false
	return not in_north(p)


## Inside the opened northern strip (northfront.gd), past the old edge.
static func in_north(p: Vector3) -> bool:
	return p.z < 0.0 and absf(p.x) <= NORTH_X and -p.z <= NORTH_Z and Game.flag(NORTH_FLAG)


func _process(delta: float) -> void:
	# no island title cards pop up while Grumbletide carries us over the chart
	if Game.hud and Game.hud.banner_block != busy:
		Game.hud.banner_block = busy
		if busy:
			Game.hud.banner_card.modulate.a = 0.0
	if busy:
		_seq(delta)
		return
	_tick_parts(delta)
	cool = maxf(0.0, cool - delta)
	if cool > 0.0 or Game.lock_count > 0:
		return
	var p = Game.player
	var b = Game.boat
	if p == null or not is_instance_valid(p) or b == null or not is_instance_valid(b):
		return
	if p.get("drowning") or str(p.state) == "cutscene" or Game.hud == null or Game.hud.dialog_active:
		return
	if p.in_boat:
		if outside(b.global_position):
			start("boat")
	elif outside(p.global_position) and p.global_position.y < 60.0:
		start("swim")
	elif b.unlocked and not b.occupied and outside(b.global_position):
		return_boat()


## Old Rudder drifted out with nobody aboard: put him back in the middle.
func return_boat() -> void:
	var b = Game.boat
	var spot := pick_landing(rng, get_world_3d().direct_space_state, mid_z(b.global_position))
	b.global_position = Vector3(spot.x, 0.0, spot.z)
	b.rotation = Vector3(0, rng.randf() * TAU, 0)
	_reset_boat(b)
	cool = 1.0
	if Game.hud:
		Game.hud.toast("Old Rudder (far off): WHOA-! Something huge just flung me back to the middle of the chart. Whistle when you want me.", 4.5)


# ====================================================================== landing spot

## Middle (z) of the 5x5 grid a point belongs to: 0, or the southern grid's.
static func mid_z(p: Vector3) -> float:
	return Game.SOUTH if p.z > Game.CELL * 2.5 else 0.0


## A random open-water point in the central 9 cells (see spot_ok) of the grid
## whose middle is at z = mz.
static func pick_landing(r: RandomNumberGenerator, space: PhysicsDirectSpaceState3D, mz: float = 0.0) -> Vector3:
	var lo := -CENTRE_HALF + INSET
	var hi := CENTRE_HALF - INSET
	for i in 900:
		var p := Vector3(r.randf_range(lo, hi), 0.0, mz + r.randf_range(lo, hi))
		if spot_ok(p, space, mz):
			return p
	return FALLBACK if mz == 0.0 else FALLBACK_S


## Inside the central block (inset), far from land, naval zone centres, the
## Citadel and Fort Turtlebury; water under the spot and on two rings round it.
static func spot_ok(p: Vector3, space: PhysicsDirectSpaceState3D, mz: float = 0.0) -> bool:
	var lim := CENTRE_HALF - INSET
	if absf(p.x) > lim or absf(p.z - mz) > lim:
		return false
	var xz := Vector2(p.x, p.z)
	for z in Naval.ZONES:
		if xz.distance_to(z[0]) < float(z[2]) + ZONE_CLEAR:
			return false
	if xz.distance_to(CITADEL) < CITADEL_R or xz.distance_to(FORT) < FORT_R or LANE.has_point(xz):
		return false
	if Ocean._shore_row >= Ocean.SHORE_RES and Ocean.shore_at(p.x, p.z) < 0.97:
		return false
	if space == null:
		return true
	if not water_at(space, p):
		return false
	for ring in [20.0, LAND_CLEAR, LAND_CLEAR + 15.0]:
		for k in 12:
			var a := k * TAU / 12.0
			if not water_at(space, p + Vector3(cos(a), 0.0, sin(a)) * float(ring)):
				return false
	# and nothing at all (sea rocks, piers, wrecks) poking up within LAND_CLEAR + 5 m
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = LAND_CLEAR + 5.0
	cyl.height = 6.0
	q.shape = cyl
	q.transform = Transform3D(Basis(), Vector3(p.x, 0.0, p.z))
	q.collision_mask = 1
	var ex: Array[RID] = []
	for n in [Game.player, Game.boat]:
		if n != null and is_instance_valid(n) and n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	return space.intersect_shape(q, 1).is_empty()


## Open water straight down (same rule as naval_encounters.water_ok).
static func water_at(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 90.0, p.z), Vector3(p.x, -8.0, p.z), 1)
	var hit := space.intersect_ray(q)
	return hit.is_empty() or float(hit.position.y) <= -1.0


# ====================================================================== sequence

func start(k: String) -> void:
	if busy:
		return
	var p = Game.player
	var b = Game.boat
	kind = k
	busy = true
	skipping = false
	skip_req = false
	st = 0.0
	fired = {}
	shake = 0.0
	Game.lock()
	var tp: Vector3 = b.global_position if kind == "boat" else p.global_position
	origin = Vector3(tp.x, 0.0, tp.z)
	# outward: whichever edges we are past
	var o := Vector3(0, 0, 0)
	if absf(tp.x) > TRIGGER - 1.0:
		o.x = signf(tp.x)
	if tp.z < -(TRIGGER - 1.0):
		o.z = -1.0
	elif tp.z > SOUTH_Z - 1.0:
		o.z = 1.0
	if Game.flag(NORTH_FLAG) and tp.z < -TRIGGER:
		# the northern strip: whichever of its own edges we crossed
		o = Vector3(signf(tp.x) if absf(tp.x) > NORTH_X - 1.0 else 0.0, 0.0, -1.0 if -tp.z > NORTH_Z - 1.0 else 0.0)
	if o.length() < 0.1:
		o = Vector3(tp.x, 0, tp.z)
	out_dir = o.normalized() if o.length() > 0.01 else Vector3.RIGHT
	side_dir = Vector3(-out_dir.z, 0.0, out_dir.x)
	landing = pick_landing(rng, get_world_3d().direct_space_state, mid_z(tp))
	var fl := Vector3(landing.x - origin.x, 0, landing.z - origin.z)
	land_yaw = atan2(fl.x, fl.z)
	start_pos = tp
	start_yaw = b.rotation.y if kind == "boat" else 0.0
	# player: out of every special state
	if p.get("telescope"):
		p.telescope = false
	p.aiming = false
	p.lock_target = null
	if p.riding != null and is_instance_valid(p.riding):
		p.riding.dismount()
		tp = p.global_position
	horse_ref = b.horse if kind == "boat" and b.get("horse") != null and is_instance_valid(b.horse) else null
	if kind == "boat":
		b.speed = 0.0
		b.sail_up = false
		b.set_physics_process(false)
	# the titan rises just beyond, facing the target
	titan.global_position = origin + out_dir * 64.0
	var zf := -out_dir
	titan.global_basis = Basis(Vector3.UP.cross(zf).normalized(), Vector3.UP, zf)
	titan.visible = true
	whirl.global_position = origin + out_dir * 34.0
	whirl.visible = true
	overlay.visible = true
	_pose_titan(0.0)
	if Game.flag("leviathan_seen") and Game.hud:
		Game.hud.toast(Game.fmt("{cancel} Skip"), 1.2)


## Ask to skip (the button, or tests). Only once the toss has been seen.
func request_skip() -> void:
	if busy and not skipping and st < T_LAND - 0.3:
		skip_req = true


func _seq(delta: float) -> void:
	st += delta
	if not skipping:
		if not skip_req and Game.flag("leviathan_seen") and st > 0.15 and (Game.pressed("cancel") or Game.pressed("jump") or Game.pressed("interact")):
			skip_req = true
		if skip_req:
			_skip()
	_pose_titan(st)
	_whirl_tick(delta)
	_events()
	_drive_target()
	_camera(delta)
	_tick_parts(delta)
	if st >= T_END or st > 14.0:
		_finish()


func _skip() -> void:
	skipping = true
	if Game.hud:
		await Game.hud.fade(1.0, 0.25)
	if not busy:
		if Game.hud:
			Game.hud.fade(0.0, 0.3)
		return
	if st < T_GRAB:
		_set_grabbed()
	for e in [0.0, T_RISE, 1.5, 1.9, 2.05, T_GRAB, T_HELD, T_RELEASE, T_RELEASE + 0.7]:
		fired[e] = true
	if st < T_RELEASE:
		release_pos = landing + Vector3(0, 30, 0)
	st = maxf(st, T_LAND - 0.15)
	if Game.hud:
		Game.hud.fade(0.0, 0.35)


func _finish() -> void:
	if not busy:
		return
	busy = false
	var p = Game.player
	var b = Game.boat
	titan.visible = false
	whirl.visible = false
	overlay.visible = false
	overlay.color = Color(0.04, 0.05, 0.16, 0.0)
	var wy := Ocean.height_at(landing.x, landing.z)
	if kind == "boat":
		b.global_position = Vector3(landing.x, wy, landing.z)
		b.rotation = Vector3(0, land_yaw, 0)
		_reset_boat(b)
		b.set_physics_process(true)
		if horse_ref != null and is_instance_valid(horse_ref):
			horse_ref.on_deck_tick(0.0)
		p.global_position = b.seat.global_position
		p.state = "normal"
		p.iframe = 0.0
	else:
		p.global_position = Vector3(landing.x, swim_y_at(landing) - 0.35, landing.z)
		p.velocity = Vector3.ZERO
		p.shape.disabled = shape_was
		p.state = "normal"
		p.swimming = true
		p.iframe = 1.5
		p.model.rotation.y = land_yaw
	p.lock_target = null
	_followers_land(p)
	var rig = Game.rig
	if rig != null and is_instance_valid(rig):
		rig.end_cine()
		rig.yaw = land_yaw + PI
		rig.pitch = -0.3
		rig.snap()
	Game.set_flag("leviathan_seen")
	tosses += 1
	last_landing = landing
	cool = 1.5
	Game.unlock()
	# Old Rudder left behind past the edge while Wren swam out: bring him back too
	if kind == "swim" and b.unlocked and not b.occupied and outside(b.global_position):
		return_boat()


static func swim_y_at(at: Vector3) -> float:
	return -1.0 + Ocean.height_at(at.x, at.z) - Game.WATER_Y


func _reset_boat(b) -> void:
	b.speed = 0.0
	b.sail_up = false
	b.straight_t = 0.0
	b.boost = 0.0
	b.turn_rate = 0.0
	b.heel = 0.0
	var wy := Ocean.height_at(b.global_position.x, b.global_position.z)
	b.wave_y = wy
	b.wave_vy = 0.0
	b.wave_pitch = 0.0
	b.wave_pitch_v = 0.0
	b.wave_roll = 0.0
	b.wave_roll_v = 0.0
	b.set("_wave_last", Vector2(1e9, 1e9))
	b.global_position.y = wy + 0.08
	var m = Game.main
	if m != null and "wake_pts" in m:
		m.wake_pts.clear()
		m.wake_last = Vector2(b.global_position.x, b.global_position.z)
		m.wake_yaw = b.rotation.y


# ---------------------------------------------------------------- events

func _at(t: float) -> bool:
	if st >= t and not fired.has(t):
		fired[t] = true
		return true
	return false


func _events() -> void:
	if _at(0.0):
		_play("rumble", origin, 2.0)
		shake = 0.25
		Game.rumble(0.3, 0.2, 0.8)
	if _at(T_RISE):
		var bp := titan.global_position
		_giant_splash(bp + side_dir * 4.0 - out_dir * 6.0, 1.4)
		_play("splash", bp, 2.0)
		shake = 1.0
		Game.rumble(0.7, 1.0, 0.6)
	if _at(1.5):
		for h in humps:
			_giant_splash(h[0].global_position * Vector3(1, 0, 1), 0.8)
	if _at(1.9):
		if Game.hud:
			Game.hud.toast(LINES_RISE[0] if not Game.flag("leviathan_seen") else LINES_RISE[rng.randi_range(1, LINES_RISE.size() - 1)], 2.6)
	if _at(2.05):
		_play("roar", head.global_position, 4.0)
		shake = 1.3
		Game.rumble(0.8, 0.9, 1.0)
	if _at(T_GRAB):
		_giant_splash(Vector3(start_pos.x, 0, start_pos.z), 0.7)
		_play("splash", start_pos, -2.0)
		shake = maxf(shake, 0.6)
		_set_grabbed()
	if _at(T_HELD):
		if kind == "boat" and Game.hud:
			Game.hud.toast(CRANK_GRAB.pick_random(), 2.0)
	if _at(T_RELEASE):
		release_pos = _attach_point()
		_play("whoosh", release_pos, 2.0)
		if Game.hud:
			Game.hud.toast(LINES_TOSS[0] if tosses == 0 else LINES_TOSS.pick_random(), 2.2)
		_play("roar", head.global_position, -4.0)
	if _at(T_RELEASE + 0.7):
		_giant_splash(titan.global_position, 1.2)
	if _at(T_LAND):
		_giant_splash(landing, 1.0)
		Fx.splash(landing, true)
		_play("splash", landing, 3.0)
		shake = 0.9
		Game.rumble(0.8, 1.0, 0.4)
		if kind == "boat" and Game.hud:
			Game.hud.toast(CRANK_LAND.pick_random(), 3.5)


func _set_grabbed() -> void:
	var p = Game.player
	if kind == "swim":
		start_pos = p.global_position
		shape_was = p.shape.disabled
		p.shape.disabled = true
		p.swimming = false
	else:
		start_pos = Game.boat.global_position


# ---------------------------------------------------------------- the target

func _attach_point() -> Vector3:
	return head.to_global(Vector3(0, 8.8, 21.0))


func _drive_target() -> void:
	var p = Game.player
	var b = Game.boat
	var pos := start_pos
	var pitch := 0.0
	var roll := 0.0
	var yaw := start_yaw
	if st < T_GRAB:
		if kind == "boat":
			var wy := Ocean.height_at(start_pos.x, start_pos.z)
			pos = Vector3(start_pos.x, wy + 0.08, start_pos.z)
			roll = sin(st * 5.0) * 0.06 * clampf(st, 0.0, 1.0)
			pitch = -0.08 * clampf((st - T_RISE) * 2.0, 0.0, 1.0)
		else:
			p.iframe = 1.0
			return     # Wren just floats (input is locked)
	elif st < T_HELD:
		var k := smoothstep(T_GRAB, T_HELD, st)
		pos = start_pos.lerp(_attach_point(), k) + Vector3.UP * sin(k * PI) * 5.0
		pitch = -0.35 * k
		roll = sin(k * PI) * 0.25
	elif st < T_RELEASE:
		pos = _attach_point()
		pitch = clampf(-head.rotation.x, -0.6, 0.6) * 0.8
		roll = sin(st * 9.0) * 0.08
	elif st < T_LAND:
		var k := clampf((st - T_RELEASE) / FLY, 0.0, 1.0)
		var dist := Vector2(landing.x - release_pos.x, landing.z - release_pos.z).length()
		var apex := 45.0 + dist * 0.085
		var ly := swim_y_at(landing) if kind == "swim" else Ocean.height_at(landing.x, landing.z)
		var lp := Vector3(landing.x, ly, landing.z)
		pos = release_pos.lerp(lp, k) + Vector3.UP * (4.0 * apex * k * (1.0 - k))
		yaw = lerp_angle(start_yaw, land_yaw, smoothstep(0.0, 0.5, k))
		pitch = lerpf(0.5, -0.45, k) * sin(k * PI) * 1.4
		roll = TAU * smoothstep(0.1, 0.85, k)
	else:
		var wy2 := Ocean.height_at(landing.x, landing.z)
		pos = Vector3(landing.x, wy2 + 0.08, landing.z)
		yaw = land_yaw
		if kind == "swim":
			pos.y = swim_y_at(landing) - 0.35
	if kind == "boat":
		b.global_position = pos
		b.rotation = Vector3(pitch, yaw, wrapf(roll, -PI, PI))
		if horse_ref != null and is_instance_valid(horse_ref):
			horse_ref.on_deck_tick(0.0)
		p.global_position = b.seat.global_position
		p.velocity = Vector3.ZERO
		p.iframe = 1.0
	else:
		p.global_position = pos
		p.velocity = Vector3.ZERO
		p.state = "cutscene"
		p.iframe = 1.0
		if st < T_LAND:
			p.swimming = false
			p.model.rotation.y = yaw
	_followers_ride(p)


## Monkey followers come along: on the deck, or clinging round Wren.
func _followers_ride(p) -> void:
	var inst = SF.inst
	if inst == null or st < T_GRAB:
		return
	for i in inst.followers.size():
		var m = inst.followers[i]
		if not is_instance_valid(m):
			continue
		if kind == "boat":
			var tgt: Dictionary = SF.target_for(m)
			if tgt.has("pos"):
				m.global_position = tgt["pos"]
		else:
			var a: float = i * TAU / maxf(1.0, inst.followers.size()) + st * 3.0
			m.global_position = p.global_position + Vector3(cos(a) * 1.4, 0.4 + 0.3 * i, sin(a) * 1.4)


func _followers_land(p) -> void:
	var inst = SF.inst
	if inst == null:
		return
	for i in inst.followers.size():
		var m = inst.followers[i]
		if not is_instance_valid(m):
			continue
		if kind == "boat":
			var tgt: Dictionary = SF.target_for(m)
			if tgt.has("pos"):
				m.global_position = tgt["pos"]
		else:
			var a: float = i * TAU / maxf(1.0, inst.followers.size())
			var q: Vector3 = p.global_position + Vector3(cos(a) * 2.0, 0.0, sin(a) * 2.0)
			q.y = Game.WATER_Y - 0.3
			m.global_position = q


# ---------------------------------------------------------------- camera

func _camera(delta: float) -> void:
	var rig = Game.rig
	if rig == null or not is_instance_valid(rig):
		return
	shake = move_toward(shake, 0.0, delta * 0.9)
	var up := Vector3.UP
	var near_cam := origin - out_dir * 22.0 + side_dir * 9.0 + up * 5.5
	var near_look := origin + out_dir * 60.0 + up * 8.0
	var far_cam := origin - out_dir * 62.0 + side_dir * 42.0 + up * 17.0
	var cam := near_cam
	var look := near_look
	var tgt := _target_now()
	if st < T_RISE:
		cam = near_cam - out_dir * st * 3.0
	elif st < T_UP + 0.4:
		var k := smoothstep(T_RISE, T_UP + 0.4, st)
		cam = (near_cam - out_dir * 3.0).lerp(far_cam, k)
		look = near_look.lerp(titan.global_position + up * 32.0, k)
	elif st < T_RELEASE + 0.15:
		cam = far_cam
		look = (titan.global_position + up * 32.0).lerp(tgt, 0.45)
	elif st < T_LAND:
		var fd := Vector3(landing.x - release_pos.x, 0, landing.z - release_pos.z).normalized()
		var fs := Vector3(-fd.z, 0, fd.x)
		var k := (st - T_RELEASE) / FLY
		if k < 0.68:
			# from below and behind: Old Rudder against the sky
			cam = tgt - fd * 38.0 + fs * 16.0 - up * 9.0
			look = tgt + fd * 6.0 + up * 3.0
		else:
			cam = landing - fd * 58.0 + fs * 30.0 + up * 17.0
			look = tgt
	else:
		var fd2 := Vector3(landing.x - release_pos.x, 0, landing.z - release_pos.z).normalized()
		var fs2 := Vector3(-fd2.z, 0, fd2.x)
		cam = landing - fd2 * 58.0 + fs2 * 30.0 + up * 17.0
		look = landing + up * 1.5
	if shake > 0.0:
		var a := shake * shake * 2.2
		cam += Vector3(randf_range(-a, a), randf_range(-a, a) * 0.6, randf_range(-a, a))
	cam.y = maxf(cam.y, Ocean.height_at(cam.x, cam.z) + 2.0)
	if cam.distance_to(look) < 0.5 or absf((look - cam).normalized().y) > 0.98:
		look += side_dir * 3.0
	rig.cine(cam, look)


func _target_now() -> Vector3:
	if kind == "boat":
		return Game.boat.global_position
	return Game.player.global_position


# ====================================================================== the titan (model + pose)

func _ball(parent: Node3D, c: Color, pos: Vector3, sc: Vector3, glow: float = 0.0, outline: bool = true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = puff_mesh if sc.length() < 3.0 else _big_sphere()
	m.material_override = Toon.mat(c, outline, glow)
	m.position = pos
	m.scale = sc
	parent.add_child(m)
	return m


var _big_sph: SphereMesh
func _big_sphere() -> SphereMesh:
	if _big_sph == null:
		_big_sph = Toon.sphere_mesh(1.0, -1.0, 24, 12)
	return _big_sph


## A node whose local +Z points along `n` (for eyes, barnacles).
func _facing(n: Vector3, sc: Vector3) -> Basis:
	var z := n.normalized()
	var helper := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := helper.cross(z).normalized()
	var y := z.cross(x)
	return Basis(x * sc.x, y * sc.y, z * sc.z)


func _plate(parent: Node3D, pos: Vector3, h: float, l: float, tilt: float = 0.0) -> void:
	# a coral dorsal plate (triangle in the local YZ plane), barnacle at its root
	var m := MeshInstance3D.new()
	m.mesh = Toon.prism_mesh(Vector3(l, h, maxf(0.9, h * 0.22)))
	m.material_override = Toon.mat(CORAL)
	m.position = pos + Vector3(0, h * 0.42, 0)
	m.rotation = Vector3(0, PI * 0.5, tilt)
	parent.add_child(m)


func _barnacle(parent: Node3D, pos: Vector3, n: Vector3, s: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Toon.cyl_mesh(0.45, 1.0, 1.1, 8)
	m.material_override = Toon.mat(BARNACLE)
	var b := _facing(n, Vector3.ONE * s)
	# cylinders stand on Y: tip that axis along the normal
	m.transform = Transform3D(Basis(b.x, b.z, -b.y), pos + n.normalized() * s * 0.3)
	parent.add_child(m)
	var hole := MeshInstance3D.new()
	hole.mesh = Toon.cyl_mesh(0.22, 0.22, 0.2, 6)
	hole.material_override = Toon.mat(Color("5a4a52"), false)
	hole.transform = Transform3D(Basis(b.x, b.z, -b.y), pos + n.normalized() * s * 0.86)
	parent.add_child(hole)


func _build_titan() -> void:
	titan = Node3D.new()
	titan.name = "Grumbletide"
	titan.top_level = true
	titan.visible = false
	add_child(titan)
	var brng := RandomNumberGenerator.new()
	brng.seed = 4242
	# --- neck / body segments
	for i in 11:
		var sg := Node3D.new()
		titan.add_child(sg)
		var u := float(i) / 10.0
		var r := lerpf(15.5, 11.5, u)
		_ball(sg, BODY, Vector3.ZERO, Vector3(r, r * 0.94, r * 1.2))
		_ball(sg, BELLY, Vector3(0, -r * 0.32, r * 0.12), Vector3(r * 0.82, r * 0.7, r * 1.08))
		if i % 2 == 0:
			_plate(sg, Vector3(0, r * 0.78, 0), r * 0.62, r * 0.9, -0.35)
		if i % 3 == 1:
			for k in 3:
				var a := brng.randf_range(-1.2, 1.2)
				var nrm := Vector3(sin(a), cos(a) * 0.8, brng.randf_range(-0.3, 0.3))
				_barnacle(sg, Vector3(sin(a) * r * 0.95, cos(a) * r * 0.85, nrm.z * r), nrm, brng.randf_range(1.2, 2.0))
		segs.append(sg)
	# --- head
	head = Node3D.new()
	head.name = "Head"
	titan.add_child(head)
	_ball(head, BODY, Vector3(0, 2, 0), Vector3(16, 12.5, 19))                 # cranium
	_ball(head, BODY_LT, Vector3(0, 0, 16), Vector3(13, 7.5, 13))             # upper snout
	_ball(head, Color("4a2a3a"), Vector3(0, -4.5, 15), Vector3(10.5, 4.0, 12), 0.0, false)   # mouth inside
	for sx in [-1.0, 1.0]:
		_ball(head, Color("1d3d4c"), Vector3(sx * 4.2, 4.5, 25.3), Vector3(1.4, 1.0, 1.0), 0.0, false)   # nostrils
		# frilled coral fins ("ears")
		var fin := _ball(head, CORAL, Vector3(sx * 15.5, 5, -6), Vector3(1.8, 9, 7.5))
		fin.rotation = Vector3(0.25, sx * 0.35, sx * -0.55)
		# whisker barbels drooping off the snout
		for k in 12:
			var wr := lerpf(1.5, 0.6, k / 11.0)
			_ball(head, BELLY, Vector3(sx * (11.5 + k * 1.05), -4.0 - k * 1.0 - k * k * 0.07, 22.5 + k * 0.35), Vector3.ONE * wr)
		# eyes: big, glowing, grumpy (heavy lid + slanted brow)
		var en := Vector3(sx * 0.74, 0.18, 0.65).normalized()
		var ec := Vector3(sx * 10.2, 6.0, 9.5)
		var scl := _ball(head, Color("fff6dc"), ec, Vector3.ONE * 5.0, 0.5)
		scl.name = "Sclera"
		var iris := MeshInstance3D.new()
		iris.mesh = _big_sphere()
		iris.material_override = Toon.mat(EYE_GOLD, false, 3.2)
		iris.transform = Transform3D(_facing(en, Vector3(3.5, 3.6, 1.6)), ec + en * 3.85)
		head.add_child(iris)
		var pupil := MeshInstance3D.new()
		pupil.mesh = puff_mesh
		pupil.material_override = Toon.mat(Color("1a1020"), false)
		pupil.transform = Transform3D(_facing(en - Vector3(sx * 0.12, 0, 0), Vector3(1.5, 2.1, 0.7)), ec + en * 4.85)
		head.add_child(pupil)
		var hl := MeshInstance3D.new()
		hl.mesh = puff_mesh
		hl.material_override = Toon.mat(Color.WHITE, false, 3.0)
		hl.transform = Transform3D(_facing(en, Vector3(0.65, 0.65, 0.3)), ec + en * 5.35 + Vector3(-sx * 0.9, 1.1, 0))
		head.add_child(hl)
		var lid := _ball(head, BODY_DK, ec + Vector3(0, 3.6, 0.3), Vector3(5.6, 2.6, 5.6))
		lid.rotation = Vector3(-0.15, 0, sx * 0.22)
		var brow := _ball(head, BODY_DK, Vector3(sx * 7.6, 10.6, 12.5), Vector3(7.2, 2.4, 4.6))
		brow.rotation = Vector3(0.1, sx * -0.2, sx * 0.38)
	# crest of barnacled coral plates and a couple of seaweed tufts
	for k in 4:
		_plate(head, Vector3(0, 13.0 - k * 0.9, 6.0 - k * 6.5), 6.5 - k * 0.8, 6.0, -0.45)
	for k in 14:
		var d := Vector3(brng.randf_range(-0.9, 0.9), brng.randf_range(0.35, 1.0), brng.randf_range(-0.8, 0.5)).normalized()
		var sp := Vector3(0, 2, 0) + Vector3(d.x * 16.0, d.y * 12.5, d.z * 19.0) * 0.96
		if absf(sp.x) < 3.0:
			continue
		_barnacle(head, sp, Vector3(d.x / 16.0, d.y / 12.5, d.z / 19.0), brng.randf_range(1.0, 1.9))
	for k in 3:
		var wd := _ball(head, Color("4f9a4a"), Vector3(-5.0 + k * 5.0, 13.6, -7.0 - k * 2.0), Vector3(2.2, 1.0, 4.5))
		wd.rotation = Vector3(-0.4, k * 0.7, 0.2)
	# lower jaw (hinged), tongue and two blunt tusks
	jaw = Node3D.new()
	jaw.name = "Jaw"
	jaw.position = Vector3(0, -5.5, 2.0)
	head.add_child(jaw)
	_ball(jaw, BELLY, Vector3(0, -2.0, 14.0), Vector3(12, 5.2, 15))
	_ball(jaw, Color("e07a8a"), Vector3(0, 1.2, 13.0), Vector3(7.5, 1.8, 9), 0.0, false)
	for sx in [-1.0, 1.0]:
		var tusk := MeshInstance3D.new()
		tusk.mesh = Toon.cyl_mesh(0.35, 1.9, 6.5, 10)
		tusk.material_override = Toon.mat(Color("fbf6e6"))
		tusk.position = Vector3(sx * 7.0, 3.0, 26.0)
		tusk.rotation = Vector3(0.15, 0, sx * -0.12)
		jaw.add_child(tusk)
	# --- two coils of back breaking the surface (sells the length) + a tail fluke
	var hump_at := [Vector3(-52, 0, -34), Vector3(46, 0, -78), Vector3(-30, 0, -128)]
	for hi in hump_at.size():
		var hn := Node3D.new()
		titan.add_child(hn)
		var tail: bool = hi == 2
		for k in 5:
			var a := PI * (0.1 + 0.8 * k / 4.0)
			var rr := 10.0 if not tail else 7.0
			var bp := Vector3(0, sin(a) * 15.0, cos(a) * 20.0)
			_ball(hn, BODY, bp, Vector3(rr, rr * 0.95, rr * 1.15))
			if k % 2 == 0:
				_plate(hn, bp + Vector3(0, rr * 0.75, 0), rr * 0.6, rr * 0.9, -0.3)
		if tail:
			var fl := _ball(hn, CORAL, Vector3(0, 20, -24), Vector3(16, 2.2, 7))
			fl.rotation = Vector3(-0.7, 0, 0)
		hn.rotation.y = [0.5, -0.4, 1.1][hi]
		humps.append([hn, hump_at[hi], 0.3 * hi])
	# foam collar where the neck meets the sea
	collar = MeshInstance3D.new()
	collar.mesh = Toon.torus_mesh(13.0, 20.0)
	collar.material_override = Toon.mat(Color(0.96, 0.98, 1.0), false)
	titan.add_child(collar)


func _key(t: float) -> Array:
	if t <= float(KEYS[0][0]):
		return [KEYS[0][1], KEYS[0][2], KEYS[0][3]]
	for i in range(1, KEYS.size()):
		var k1: Array = KEYS[i]
		if t <= float(k1[0]):
			var k0: Array = KEYS[i - 1]
			var f := smoothstep(float(k0[0]), float(k1[0]), t)
			return [(k0[1] as Vector3).lerp(k1[1], f), lerpf(k0[2], k1[2], f), lerpf(k0[3], k1[3], f)]
	var kl: Array = KEYS[-1]
	return [kl[1], kl[2], kl[3]]


func _pose_titan(t: float) -> void:
	var k := _key(t)
	var hp: Vector3 = k[0]
	var pitch: float = k[1]
	# a slow living sway
	hp.x += sin(t * 1.3) * 2.5
	head.position = hp
	head.rotation = Vector3(-pitch, sin(t * 1.1) * 0.08, sin(t * 0.9) * 0.05)
	jaw.rotation.x = float(k[2]) * 0.55 + (sin(t * 14.0) * 0.04 if t > 2.0 and t < 2.9 else 0.0)
	# neck: quadratic bezier from deep behind to the back of the skull
	var hb := head.position + head.basis * Vector3(0, -1.0, -12.0)
	var b0 := Vector3(0, -42, -52)
	var c := Vector3(hb.x * 0.5, lerpf(b0.y, hb.y, 0.3), hb.z + 12.0)
	var water_u := -1.0
	var prev_y := 0.0
	for i in segs.size():
		var u := float(i) / float(segs.size() - 1) * 0.97
		var p := b0 * (1.0 - u) * (1.0 - u) + c * 2.0 * u * (1.0 - u) + hb * u * u
		var tg := (c - b0) * 2.0 * (1.0 - u) + (hb - c) * 2.0 * u
		var sg: Node3D = segs[i]
		var z := tg.normalized() if tg.length() > 0.01 else Vector3.FORWARD
		var x := Vector3.RIGHT
		var y := z.cross(x).normalized()
		x = y.cross(z).normalized()
		sg.transform = Transform3D(Basis(x, y, z), p)
		if i > 0 and water_u < 0.0 and signf(p.y) != signf(prev_y):
			water_u = float(i)
			collar.position = Vector3(p.x, 0.25 - titan.global_position.y + Ocean.height_at(titan.global_position.x, titan.global_position.z), p.z)
		prev_y = p.y
	var rise := smoothstep(T_RISE, T_UP + 0.4, t) * (1.0 - smoothstep(T_RELEASE + 0.3, T_RELEASE + 1.9, t))
	collar.visible = water_u >= 0.0
	collar.scale = Vector3.ONE * (0.8 + 0.25 * sin(t * 3.0)) * maxf(rise, 0.2)
	for h in humps:
		var hn: Node3D = h[0]
		var base: Vector3 = h[1]
		var r2 := smoothstep(0.0, 1.0, clampf(rise * 1.3 - float(h[2]), 0.0, 1.0))
		hn.position = base + Vector3(0, lerpf(-42.0, -4.0, r2) + sin(t * 1.7 + float(h[2]) * 5.0) * 1.2, 0)


# ====================================================================== whirl / darkening

func _build_whirl() -> void:
	whirl = Node3D.new()
	whirl.name = "EdgeWhirl"
	whirl.top_level = true
	whirl.visible = false
	add_child(whirl)
	whirl_disc = MeshInstance3D.new()
	whirl_disc.mesh = Toon.cyl_mesh(1.0, 1.0, 0.05, 40)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.03, 0.07, 0.2, 0.0)
	whirl_disc.material_override = dm
	whirl_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	whirl.add_child(whirl_disc)
	for i in 4:
		var r := MeshInstance3D.new()
		r.mesh = Toon.torus_mesh(0.93, 1.0)
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(0.85, 0.95, 1.0, 0.0)
		r.material_override = rm
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		whirl.add_child(r)
		whirl_rings.append(r)


func _whirl_tick(_delta: float) -> void:
	var dark := smoothstep(0.0, 1.1, st) * (1.0 - smoothstep(T_RELEASE + 0.2, T_RELEASE + 1.2, st))
	overlay.color = Color(0.04, 0.05, 0.16, 0.32 * dark)
	var wp := whirl.global_position
	whirl.global_position.y = Ocean.height_at(wp.x, wp.z) + 0.35
	whirl.rotation.y = -st * 0.9
	var rad := lerpf(30.0, 105.0, smoothstep(0.0, 1.6, st))
	whirl_disc.scale = Vector3(rad, 1.0, rad)
	(whirl_disc.material_override as StandardMaterial3D).albedo_color = Color(0.03, 0.07, 0.2, 0.55 * dark)
	for i in whirl_rings.size():
		var r: MeshInstance3D = whirl_rings[i]
		var ph := fposmod(st * 0.45 + i * 0.25, 1.0)    # rings spiral inwards
		var rr := rad * lerpf(1.0, 0.15, ph)
		r.scale = Vector3(rr, 1.0, rr * 0.92)
		r.rotation.y = st * (1.6 + i * 0.4)
		(r.material_override as StandardMaterial3D).albedo_color = Color(0.85, 0.95, 1.0, 0.75 * dark * sin(ph * PI))


# ====================================================================== giant splash

func _giant_splash(at: Vector3, s: float) -> void:
	var wy := Ocean.height_at(at.x, at.z)
	var c := Vector3(at.x, wy, at.z)
	var m = Game.main
	if m != null and m.has_method("add_ring"):
		m.add_ring(c, 8.0 * s)
	for k in 6:
		Fx.splash(c + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)) * s, true)
	var n := int(22 * s) + 6
	for i in n:
		if parts.size() > 160:
			break
		var a := randf() * TAU
		var col := i < 6
		var mi := MeshInstance3D.new()
		mi.mesh = puff_mesh
		mi.material_override = Toon.mat(Color(0.97, 0.99, 1.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.top_level = true
		var off := Vector3(cos(a), 0, sin(a)) * (randf_range(0.0, 3.0) if col else randf_range(4.0, 12.0)) * s
		mi.global_position = c + off
		var v := Vector3(cos(a) * randf_range(3.0, 11.0), randf_range(16.0, 30.0), sin(a) * randf_range(3.0, 11.0)) * s
		if col:
			v = Vector3(cos(a) * 2.0, randf_range(26.0, 38.0) * s, sin(a) * 2.0)
		var sz := randf_range(1.6, 3.4) * s * (1.5 if col else 1.0)
		mi.scale = Vector3.ONE * sz
		parts.append({"n": mi, "v": v, "life": 0.0, "max": randf_range(1.3, 2.0), "s": sz})


func _tick_parts(delta: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var d: Dictionary = parts[i]
		var mi: MeshInstance3D = d["n"]
		d["life"] = float(d["life"]) + delta
		var v: Vector3 = d["v"]
		v.y -= 26.0 * delta
		d["v"] = v
		var k := float(d["life"]) / float(d["max"])
		if k >= 1.0 or not is_instance_valid(mi) or (mi.global_position.y < -3.0 and v.y < 0.0):
			if is_instance_valid(mi):
				mi.queue_free()
			parts.remove_at(i)
			continue
		mi.global_position += v * delta
		mi.scale = Vector3.ONE * float(d["s"]) * (1.0 + 0.6 * k) * (1.0 - smoothstep(0.7, 1.0, k))


# ====================================================================== shots (main.gd --only=LV)

## Start a toss for a screenshot, `t` s in (main.gd waits ~0.8 s more).
func debug_start(t: float) -> void:
	var p = Game.player
	if not busy:
		start("boat" if p.in_boat else "swim")
	st = maxf(0.0, t - 0.8)
	for e in [0.0, T_RISE, 1.5, 1.9, 2.05, T_GRAB, T_HELD, T_RELEASE, T_RELEASE + 0.7, T_LAND]:
		if float(e) < st:
			fired[e] = true
	if st >= T_GRAB:
		_set_grabbed()
	if st >= T_RELEASE:
		release_pos = _attach_point()


func debug_abort() -> void:
	if busy:
		_finish()


# ====================================================================== sound (synth on a worker)

func _play(sound: String, at: Vector3, db: float = 0.0) -> void:
	_smutex.lock()
	var s: AudioStreamWAV = _streams.get(sound)
	_smutex.unlock()
	if s == null or not Sfx.has_method("play_ex"):
		return
	# far playback: one huge creature, heard across the bay
	var lp := at
	var cam := get_viewport().get_camera_3d()
	if cam:
		lp = cam.global_position
	var k := clampf(1.0 - lp.distance_to(at) / 1400.0, 0.1, 1.0)
	Sfx.play_ex(s, "SFX", 0.04, db + linear_to_db(k))


func _synth_all() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var out := {}
	out["rumble"] = _wav(_s_rumble(r))
	out["roar"] = _wav(_s_roar(r))
	out["whoosh"] = _wav(_s_whoosh(r))
	out["splash"] = _wav(_s_splash(r))
	_smutex.lock()
	_streams = out
	_smutex.unlock()


static func _s_rumble(r: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 3.4
	var n := int(dur * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var a1 := TAU * 70.0 / SR
	var a2 := TAU * 260.0 / SR
	for i in n:
		var t := float(i) / SR
		var w := r.randf() * 2.0 - 1.0
		lp += (w - lp) * a1
		lp2 += (w - lp2) * a2
		var env := smoothstep(0.0, 0.9, t) * (1.0 - smoothstep(dur - 1.3, dur, t))
		var x := lp * 9.0 + lp2 * 0.8 + sin(TAU * 33.0 * t + sin(TAU * 0.7 * t) * 2.0) * 0.45 + sin(TAU * 49.0 * t) * 0.2
		b[i] = x * env * (0.8 + 0.2 * sin(TAU * 1.3 * t))
	return b


## A huge, grumpy, rising-then-falling groan ("HRRRRMMMMM").
static func _s_roar(r: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 2.5
	var n := int(dur * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	var lp2 := 0.0
	var nz := 0.0
	var ac := TAU * 1100.0 / SR
	for i in n:
		var t := float(i) / SR
		var f := lerpf(52.0, 74.0, smoothstep(0.0, 0.55, t))
		f = lerpf(f, 40.0, smoothstep(0.9, dur, t))
		f *= 1.0 + 0.025 * sin(TAU * 4.2 * t)
		ph += f / SR
		ph2 += f * 1.012 / SR
		var x := 0.0
		for h in range(1, 9):
			x += sin(TAU * ph * h) / float(h) + 0.5 * sin(TAU * ph2 * h) / float(h)
		x *= 1.0 - 0.3 * (0.5 + 0.5 * sin(TAU * 21.0 * t))          # growl
		nz += ((r.randf() * 2.0 - 1.0) - nz) * (TAU * 900.0 / SR)
		x += nz * 1.4 * smoothstep(0.0, 0.3, t)
		lp += (x - lp) * ac
		lp2 += (lp - lp2) * ac
		var env := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(dur - 0.8, dur, t))
		b[i] = tanh(lp2 * 1.8) * env
	return b


static func _s_whoosh(r: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 1.6
	var n := int(dur * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var low := 0.0
	var band := 0.0
	for i in n:
		var t := float(i) / SR
		var k := t / dur
		var fc := 250.0 + 1700.0 * sin(PI * clampf(k * 1.2, 0.0, 1.0))
		var f := 2.0 * sin(PI * fc / SR)
		var x := r.randf() * 2.0 - 1.0
		low += f * band
		var high := x - low - 0.7 * band
		band += f * high
		b[i] = band * pow(sin(PI * k), 1.5)
	return b


static func _s_splash(r: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 2.0
	var n := int(dur * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / SR
		var fc := lerpf(5000.0, 700.0, clampf(t / 0.9, 0.0, 1.0))
		lp += ((r.randf() * 2.0 - 1.0) - lp) * clampf(TAU * fc / SR, 0.0, 1.0)
		var x := lp * exp(-t / 0.45) * minf(1.0, t / 0.012)
		ph += lerpf(60.0, 32.0, minf(t / 0.4, 1.0)) / SR
		x += sin(TAU * ph) * exp(-t / 0.22) * 1.2
		if t > 0.35 and r.randf() < 0.004 * exp(-(t - 0.35) / 0.6):
			x += (r.randf() - 0.5) * 1.5               # falling droplets patter
		b[i] = x
	return b


static func _wav(b: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.0001
	for v in b:
		peak = maxf(peak, absf(v))
	var g := 0.9 / peak
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		var v := clampi(int(b[i] * g * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	return w


## Ready for play() (tests).
func sounds_ready() -> bool:
	_smutex.lock()
	var ok := _streams.size() >= 4
	_smutex.unlock()
	return ok
