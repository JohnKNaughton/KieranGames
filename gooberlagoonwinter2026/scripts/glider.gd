extends Node3D
## Wren's hang glider. The port on the Sky Temple (veggie_pyramids.gd) straps
## one on and launches her off the ramp; once she has flown, {jump} in mid-air
## from any high point pops it open again.
##
## Flight is the player state "glide" (player.gd calls fly() from its state
## match and skips gravity). Feel:
##   steer with move left/right, push forward to dive (gains speed), pull back
##   to climb (trades speed for height), gentle sink, stall below ~7 m/s.
##   Wind (Game.wind_dir / wind_strength) pushes her; into the wind is slower.
##   Thermals (lift_at) over the volcano crater, the warm temple stones and
##   every sunny island let her climb: circle in them.
##   {crouch} or {interact} lets go; touching ground stows it, water drops her
##   into a swim. The glider then flutters home to the port rack by itself.
##   Past the map edge, the edge leviathan (if present) does its thing.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Ocean = preload("res://scripts/ocean.gd")

const TRIM := 13.0          # cruise airspeed (m/s)
const MIN_SPEED := 5.0
const MAX_SPEED := 34.0
const STALL := 7.5
const SINK := 1.15          # m/s at trim (glide ratio ~11:1)
const TURN := 1.45          # rad/s at full stick
const WIND_PUSH := 7.0      # m/s of drift at wind_strength 1
const FLAG := "glider_flown"
const BUMP_LAND := 0.55     # player.gd STEP_H: a lip she would just step up on foot
const SAIL_A := Color("ff6b3d")
const SAIL_B := Color("ffd23f")

static var _th: Array = []          # [Vector2 xz, radius, strength, top y, sunny]
static var _th_ready := false
static var _extra: Array = []       # thermals added by builders (add_thermal)

var p                       # player
var worn := false
var speed := 0.0
var heading := 0.0
var bank := 0.0
var pitch_v := 0.0
var dive := 0.0
var t := 0.0
var lift := 0.0             # current thermal lift (m/s), HUD / tests
var test_input = null       # Vector2: tests steer without the keyboard
var launch_pos := Vector3.ZERO
var max_dist := 0.0
var air_check := 0.0
var flap_cd := 0.0
var wheee_cd := 0.0
var last_reason := ""
var wing: Node3D
var sail: MeshInstance3D
var ribbons: Array = []
var shadow: MeshInstance3D
var streaks: CPUParticles3D
var wind_p: AudioStreamPlayer
var edge_lv: Node = null
var lv_search := 0.0
var gnd_t := 0.0
var gnd_near := false


# ================================================================ statics

## Adds a thermal column (world xz, radius, strength m/s, top y).
static func add_thermal(xz: Vector2, r: float, s: float, top: float) -> void:
	_extra.append([xz, r, s, top, false])
	_th_ready = false


static func _build_thermals() -> void:
	_th_ready = true
	_th = []
	for e in _extra:
		_th.append(e)
	var m = Game.main
	var w = m.get("world") if m != null else null
	var vi = w.get("veggie_isle") if w != null else null
	if vi != null and is_instance_valid(vi):
		var vc: Vector3 = vi.to_global(Vector3(vi.VC.x, 0, vi.VC.y))
		_th.append([Vector2(vc.x, vc.z), 26.0, 7.5, 235.0, false])   # the volcano crater
	for cell in Game.island_names.keys():
		if not (cell is Vector2i):
			continue
		var c := Game.cell_center(cell.x, cell.y)
		_th.append([Vector2(c.x, c.z), 60.0, 2.6, 115.0, true])     # sun-warmed island


## Upward air speed (m/s) at a world position.
static func lift_at(pos: Vector3) -> float:
	if not _th_ready or _th.is_empty():
		_build_thermals()
	var day := 1.0
	var m = Game.main
	if m != null and "time_of_day" in m:
		day = clampf(sin((float(m.time_of_day) - 6.0) / 12.0 * PI), 0.0, 1.0)
	var best := 0.0
	var q := Vector2(pos.x, pos.z)
	for th in _th:
		var r: float = th[1]
		var d := q.distance_to(th[0])
		if d >= r:
			continue
		var k := 1.0 - (d / r) * (d / r)
		var s: float = th[2]
		if th[4]:
			s *= 0.35 + 0.65 * day
		var top: float = th[3]
		best = maxf(best, s * k * clampf((top - pos.y) / 30.0, 0.0, 1.0))
	return best


static func wind_vec() -> Vector3:
	var wd = Game.get("wind_dir")
	var ws = Game.get("wind_strength")
	var v := Vector2(1, 0)
	if wd is Vector2:
		v = wd
	var s := 0.5 if ws == null else float(ws)
	return Vector3(v.x, 0, v.y) * s * WIND_PUSH


## A delta wing with radial panel stripes, keel and control bar (local: nose +Z).
static func wing_mesh(a: Color, b: Color) -> ArrayMesh:
	var bd := GM.begin()
	var nose := Vector3(0, 0.05, 1.5)
	var tail := Vector3(0, 0.12, -0.55)
	for side in [-1.0, 1.0]:
		var tip := Vector3(3.7 * side, 0.32, -1.0)
		var pts: Array = []
		for k in 4:
			var u := k / 3.0
			pts.append(tip.lerp(tail, u) + Vector3(0, -0.12 * sin(u * PI), 0))
		for k in 3:
			var col: Color = a if k % 2 == 0 else b
			var p0: Vector3 = pts[k]
			var p1: Vector3 = pts[k + 1]
			GM.tri(bd, nose, p0, p1, col)
			GM.tri(bd, nose, p1, p0, col.darkened(0.12))
		# leading edge tube
		var le := tip - nose
		GM.add(bd, Toon.cyl_mesh(0.05, 0.05, le.length(), 6), Transform3D(Basis.looking_at(le.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5), (nose + tip) * 0.5), Color("e8e4dc"))
	# keel
	GM.add(bd, Toon.cyl_mesh(0.05, 0.05, 2.3, 6), GM.xf(Vector3(0, 0.08, 0.45), Vector3(90, 0, 0)), Color("8a8f99"))
	# A-frame struts + control bar
	for side in [-1.0, 1.0]:
		var top := Vector3(0, 0.05, 0.55)
		var bot := Vector3(0.75 * side, -1.45, 0.75)
		var s := bot - top
		GM.add(bd, Toon.cyl_mesh(0.035, 0.035, s.length(), 6), Transform3D(Basis.looking_at(s.normalized(), Vector3.FORWARD) * Basis(Vector3.RIGHT, PI * 0.5), (top + bot) * 0.5), Color("8a8f99"))
	GM.add(bd, Toon.cyl_mesh(0.04, 0.04, 1.6, 6), GM.xf(Vector3(0, -1.45, 0.75), Vector3(0, 0, 90)), Color("3a3440"))
	# hang strap
	GM.add(bd, Toon.cyl_mesh(0.025, 0.025, 1.1, 5), GM.xf(Vector3(0, -0.5, 0.15)), Color("3a3440"))
	return GM.commit(bd)


static func attach(pl) -> Node3D:
	if pl == null or not is_instance_valid(pl):
		return null
	var g = pl.get("glider")
	if g != null and is_instance_valid(g):
		return g
	var gs = load("res://scripts/glider.gd")
	var n: Node3D = gs.new()
	n.name = "Glider"
	n.p = pl
	pl.add_child(n)
	pl.set("glider", n)
	return n


# ================================================================ build

func _ready() -> void:
	wing = Node3D.new()
	wing.name = "Wing"
	wing.position = Vector3(0, 2.05, 0.0)
	add_child(wing)
	sail = MeshInstance3D.new()
	sail.mesh = wing_mesh(SAIL_A, SAIL_B)
	sail.material_override = GM.vmat(true)
	wing.add_child(sail)
	# streamer ribbons at the wingtips and the keel tail: they flutter
	for at in [Vector3(-3.7, 0.32, -1.0), Vector3(3.7, 0.32, -1.0), Vector3(0, 0.12, -0.6)]:
		var r := Node3D.new()
		r.position = at
		wing.add_child(r)
		var prev: Node3D = r
		for k in 3:
			var seg := Node3D.new()
			seg.position = Vector3(0, 0, -0.42 if k > 0 else 0.0)
			prev.add_child(seg)
			var m := Toon.box(seg, Vector3(0.12, 0.02, 0.44), Color("ffffff") if k % 2 == 0 else Color("4fc3f7"), Vector3(0, 0, -0.21), Vector3.ZERO, false)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ribbons.append(seg)
			prev = seg
	# a soft round shadow on the ground or sea below her
	shadow = MeshInstance3D.new()
	shadow.top_level = true
	shadow.mesh = Toon.cyl_mesh(2.6, 2.6, 0.02, 20)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.05, 0.04, 0.12, 0.32)
	shadow.material_override = sm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.scale = Vector3(1.0, 1.0, 0.55)
	add_child(shadow)
	# wind streaks rushing past at speed
	streaks = CPUParticles3D.new()
	streaks.emitting = false
	streaks.amount = 20
	streaks.lifetime = 0.45
	streaks.local_coords = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, 2.6)
	var stm := StandardMaterial3D.new()
	stm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stm.albedo_color = Color(1, 1, 1, 0.26)
	bm.material = stm
	streaks.mesh = bm
	streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	streaks.emission_box_extents = Vector3(5.0, 3.0, 2.0)
	streaks.position = Vector3(0, 1.4, 9.0)
	streaks.direction = Vector3(0, 0, -1)
	streaks.spread = 0.0
	streaks.gravity = Vector3.ZERO
	streaks.initial_velocity_min = 38.0
	streaks.initial_velocity_max = 48.0
	streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streaks.visibility_aabb = AABB(Vector3(-8, -6, -30), Vector3(16, 12, 45))
	add_child(streaks)
	wind_p = AudioStreamPlayer.new()
	wind_p.bus = "SFX"
	wind_p.volume_db = -30.0
	add_child(wind_p)
	visible = false
	shadow.visible = false


# ================================================================ flight

func launch(dir: Vector3, spd: float) -> void:
	if p == null:
		return
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = p._facing()
	dir = dir.normalized()
	worn = true
	visible = true
	shadow.visible = true
	p.state = "glide"
	p.t_state = 0.0
	p.swimming = false
	p.air_move = ""
	p.jump_chain = 0
	p.lock_target = null
	heading = atan2(dir.x, dir.z)
	speed = clampf(spd, MIN_SPEED, MAX_SPEED)
	bank = 0.0
	dive = 0.0
	p.velocity = dir * speed + Vector3(0, 1.0, 0)
	p.model.rotation.y = heading
	rotation.y = heading
	launch_pos = p.global_position
	max_dist = 0.0
	last_reason = ""
	Sfx.play("glide_whoosh", 0.05, -2.0)
	var st = Sfx._streams.get("glide_wind_loop") if "_streams" in Sfx else null
	if st != null:
		wind_p.stream = st
		wind_p.volume_db = -30.0
		wind_p.play()
	if not Game.flag(FLAG):
		Game.set_flag(FLAG)
	if Game.hud:
		_drop_air_tip()
		Game.hud.tip("glider", "Gliding: {move} Steer · forward dives (fast) · back climbs   {crouch} / {interact} Let go", ["crouch", "interact"])


## The "{jump} open your glider" hint is for falling, not flying: once she is
## up in the air, drop it from the tip queue (and hide it if it is showing).
func _drop_air_tip() -> void:
	var h = Game.hud
	if not ("_tip_queue" in h):
		return
	var q: Array = h._tip_queue
	for i in range(q.size() - 1, -1, -1):
		if str(q[i].get("id", "")) == "glider_air":
			q.remove_at(i)
	var cur: Dictionary = h._tip_cur
	if not cur.is_empty() and str(cur.get("id", "")) == "glider_air":
		h._tip_t = 99.0   # the HUD fades it out next frame


## player.gd state "glide". Returns true if stamina drained (never).
func fly(delta: float, input: Vector2, can: bool) -> bool:
	t += delta
	p.t_state += delta
	if test_input is Vector2:
		input = test_input
	if not can:
		input = Vector2.ZERO
	# let go
	if can and p.t_state > 0.35 and (p.crouch_edge or Game.pressed("interact") or Game.pressed("cancel")):
		stow("release")
		return false
	# touched down / bumped something
	if p.t_state > 0.25:
		if p.is_on_floor():
			stow("land")
			return false
		if p.is_on_wall() and _low_lip(p.get_wall_normal()):
			stow("land")   # a lump at her feet (a root, a kerb) is touching down, not a BONK
			return false
		if p.is_on_wall():
			var wn: Vector3 = p.get_wall_normal()
			var fwd := Vector3(sin(heading), 0, cos(heading))
			if absf(wn.y) < 0.6 and fwd.dot(Vector3(wn.x, 0, wn.z).normalized()) < -0.75 and speed > 9.0:
				stow("bonk")
				p.velocity = Vector3(wn.x, 0, wn.z).normalized() * 4.0 + Vector3(0, 2.0, 0)
				return false
			# glancing: slide the heading along the wall
			var along := fwd - Vector3(wn.x, 0, wn.z).normalized() * fwd.dot(Vector3(wn.x, 0, wn.z).normalized())
			if along.length() > 0.1:
				heading = lerp_angle(heading, atan2(along.x, along.z), 0.5)
			speed = maxf(MIN_SPEED, speed * 0.97)
	# steering
	var turn := -input.x
	heading = wrapf(heading + turn * TURN * delta * clampf(speed / TRIM, 0.6, 1.3), -PI, PI)
	bank = lerpf(bank, input.x * 0.55, 1.0 - exp(-4.0 * delta))
	dive = lerpf(dive, clampf(-input.y, -1.0, 1.0), 1.0 - exp(-3.5 * delta))
	var vy := -SINK
	if dive > 0.05:
		# nose down: trade height for speed
		speed += dive * 11.0 * delta
		vy = -(SINK + dive * (4.0 + speed * 0.22))
	elif dive < -0.05:
		# pull up: trade speed for height (until she runs out of it)
		var c := -dive
		var spare := clampf(speed - STALL, 0.0, 14.0)
		vy = lerpf(-SINK, spare * 0.55, c)
		speed -= c * (3.0 + spare * 0.35) * delta
	# drag / recovery toward trim
	if speed > TRIM:
		speed = move_toward(speed, TRIM, (0.9 + (speed - TRIM) * 0.06) * delta * (1.0 - maxf(dive, 0.0)))
	elif dive >= -0.05:
		speed = move_toward(speed, TRIM, 1.6 * delta)
		vy -= (TRIM - speed) * 0.12
	if speed < STALL:
		vy -= (STALL - speed) * 1.1
	speed = clampf(speed, MIN_SPEED, MAX_SPEED)
	lift = lift_at(p.global_position)
	vy += lift
	# ground effect: skimming low over land she floats down gently and bleeds
	# speed, so a landing is a soft touch-down instead of a thump (not when diving)
	gnd_t -= delta
	if gnd_t <= 0.0:
		gnd_t = 0.1
		var from: Vector3 = p.global_position + Vector3(0, 0.3, 0)
		gnd_near = not p._ray(from, from - Vector3(0, 3.5, 0)).is_empty()
	if gnd_near and dive <= 0.05 and vy < -0.7:
		vy = lerpf(vy, -0.7, 0.7)
		speed = move_toward(speed, STALL + 1.0, 2.5 * delta)
	var air := Vector3(sin(heading), 0, cos(heading)) * speed
	var gnd := air + wind_vec()
	p.velocity.x = gnd.x
	p.velocity.z = gnd.z
	p.velocity.y = lerpf(p.velocity.y, vy, 1.0 - exp(-3.0 * delta))
	if p.global_position.y > 320.0:
		p.velocity.y = minf(p.velocity.y, 0.0)
	p.model.rotation.y = heading
	max_dist = maxf(max_dist, Vector2(p.global_position.x - launch_pos.x, p.global_position.z - launch_pos.z).length())
	if lift > 1.5 and Game.hud:
		Game.hud.tip("thermal", "Rising air! Circle inside a thermal to climb.", [])
	_edge_check()
	return false


func _leviathan() -> Node:
	if edge_lv != null and is_instance_valid(edge_lv):
		return edge_lv
	if t < lv_search:
		return null
	lv_search = t + 3.0
	edge_lv = get_tree().root.find_child("LeviathanEdge", true, false)
	return edge_lv


func _edge_check() -> void:
	var gp: Vector3 = p.global_position
	var sz := maxf(gp.z - Game.SOUTH, -gp.z)   # how far out on z: past the north edge or the southern grid's south edge
	if absf(gp.x) < 760.0 and sz < 760.0:
		return
	# the edge leviathan (leviathan_edge.gd) scoops her up and tosses her back
	var lv := _leviathan()
	if lv != null and "TRIGGER" in lv and lv.has_method("start"):
		var trig: float = float(lv.TRIGGER)
		if absf(gp.x) <= trig and sz <= trig:
			return
		if lv.has_method("in_north") and lv.in_north(gp):   # northfront agent: the opened northern row
			return
		if bool(lv.get("busy")):
			return
		if float(lv.get("cool")) <= 0.0 and Game.lock_count == 0:
			lv.start("swim")
			return
		if absf(gp.x) <= trig + 30.0 and sz <= trig + 30.0:
			return
	var lim := Game.CELL * 2.5 - 18.0 if lv == null else 860.0
	if absf(gp.x) < lim and sz < lim:
		return
	# fallback: a big gust turns her back toward the middle of the map
	var to := Vector3(-gp.x, 0, -gp.z).normalized()
	heading = atan2(to.x, to.z)
	speed = maxf(speed * 0.7, TRIM)
	p.global_position.x = clampf(gp.x, -lim + 1.0, lim - 1.0)
	p.global_position.z = clampf(gp.z, -lim + 1.0, lim + Game.SOUTH - 1.0)
	if Game.hud:
		Game.hud.toast("Whoa! Something HUGE breathes out below and blows you back!", 2.5)


## The "wall" she touched is only a low lip (a root, a kerb, a lump of ground):
## lifted by a step's height she would clear it, so it's touching down.
func _low_lip(wn: Vector3) -> bool:
	var into := -Vector3(wn.x, 0.0, wn.z)
	if into.length() < 0.1:
		return false
	var t: Transform3D = p.global_transform
	var up := Vector3(0, BUMP_LAND, 0)
	if p.test_move(t, up):
		return false
	t.origin += up
	return not p.test_move(t, into.normalized() * 0.4)


## Put the glider away. reason: land | water | release | bonk | edge | ""

func stow(reason: String = "") -> void:
	if not worn:
		return
	worn = false
	last_reason = reason
	visible = false
	shadow.visible = false
	streaks.emitting = false
	wind_p.stop()
	if p.state == "glide":
		p.state = "normal"
		p.t_state = 0.0
	if reason == "land":   # touch down: a couple of running steps, not a skid
		p.velocity = Vector3(p.velocity.x * 0.35, 0.0, p.velocity.z * 0.35)
	if reason == "release":
		p.velocity = Vector3(p.velocity.x * 0.6, minf(p.velocity.y, 0.0), p.velocity.z * 0.6)
	Sfx.play("glide_flap", 0.06, -4.0)
	_fly_home()
	match reason:
		"water":
			Game.hud.toast("Splash! The glider bobs off home to the port.", 2.5)
		"bonk":
			Game.hud.toast("BONK. The glider wobbles home in embarrassment.", 2.5)
	get_tree().call_group("glider_port", "glider_away")


## The empty glider floats back to the port rack by itself (pure visual).
func _fly_home() -> void:
	var w = get_tree().current_scene
	if w == null or not (w is Node):
		return
	var ghost := Node3D.new()
	ghost.top_level = true
	w.add_child(ghost)
	ghost.global_transform = wing.global_transform
	var mi := MeshInstance3D.new()
	mi.mesh = sail.mesh
	mi.material_override = sail.material_override
	ghost.add_child(mi)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "global_position", ghost.global_position + Vector3(0, 14, 0) + Vector3(sin(heading), 0, cos(heading)) * 6.0, 2.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(ghost, "scale", Vector3.ONE * 0.05, 2.0).set_ease(Tween.EASE_IN)
	tw.tween_callback(ghost.queue_free)


## Mid-air relaunch: once she has flown, {jump} while falling high above the
## ground opens the glider. player.gd calls this in state "normal".
func air_deploy(can: bool) -> void:
	if worn or not can or not Game.flag(FLAG) or p.is_on_floor() or p.in_boat or p.riding != null or p.is_climbing:
		return
	if p.velocity.y > -2.0 or p.wall_kick_t > 0.0 or p.global_position.y < 6.0:
		return
	air_check -= get_physics_process_delta_time()
	var jump := Game.peek("jump")
	if air_check > 0.0 and not jump:
		return
	air_check = 0.12
	var from: Vector3 = p.global_position + Vector3(0, 0.5, 0)
	var hit: Dictionary = p._ray(from, from - Vector3(0, 8.0, 0))
	var sea_gap: float = p.global_position.y - (Ocean.height_at(p.global_position.x, p.global_position.z) - Game.WATER_Y)
	if not hit.is_empty() or sea_gap < 7.0:
		return
	if Game.hud and not worn and p.state == "normal":
		Game.hud.tip("glider_air", "High up and falling? {jump} Open your glider!", ["jump"])
	if jump and Game.pressed("jump"):
		var hv := Vector3(p.velocity.x, 0, p.velocity.z)
		launch(hv if hv.length() > 1.0 else p._facing(), maxf(hv.length(), 10.0))


func _physics_process(delta: float) -> void:
	if p == null or not is_instance_valid(p):
		return
	if worn and p.state != "glide":
		stow("water" if p.swimming else "")
	# the leviathan has her now: put the glider away (it drives her from here)
	if worn and edge_lv != null and is_instance_valid(edge_lv) and bool(edge_lv.get("busy")) and float(edge_lv.get("st")) > 2.6:
		stow("edge")
	if not worn:
		return
	rotation.y = heading
	# wing banks into turns, noses down in a dive
	pitch_v = lerpf(pitch_v, dive * 0.35, 1.0 - exp(-5.0 * delta))
	wing.rotation = Vector3(pitch_v, 0, -bank * 0.9)
	var hv := Vector2(p.velocity.x, p.velocity.z).length()
	var k := clampf((hv - 8.0) / 20.0, 0.0, 1.0)
	sail.scale = Vector3(1.0, 1.0 + sin(t * (14.0 + hv)) * 0.06 * (0.3 + k), 1.0)
	for i in ribbons.size():
		var seg: Node3D = ribbons[i]
		seg.rotation.x = sin(t * (9.0 + hv * 0.6) + i * 1.3) * (0.25 + k * 0.4)
		seg.rotation.y = sin(t * 7.0 + i) * 0.12
	streaks.emitting = hv > 18.0
	# wind rush scales with speed
	if wind_p.playing:
		wind_p.volume_db = lerpf(-24.0, -4.0, clampf((hv - 6.0) / 24.0, 0.0, 1.0))
		wind_p.pitch_scale = clampf(0.75 + hv / 40.0, 0.7, 1.6)
	flap_cd -= delta
	if flap_cd <= 0.0 and (absf(bank) > 0.4 or hv > 22.0):
		flap_cd = randf_range(1.6, 3.2)
		Sfx.play("glide_flap", 0.1, -10.0 + k * 6.0)
	# shadow straight below on the ground or the sea
	var from: Vector3 = p.global_position + Vector3(0, 0.2, 0)
	var hit: Dictionary = p._ray(from, from - Vector3(0, 260.0, 0))
	var gy: float = Ocean.height_at(from.x, from.z) - Game.WATER_Y + 0.08
	if not hit.is_empty():
		gy = maxf(gy, hit.position.y + 0.06)
	var hgt := from.y - gy
	shadow.visible = hgt < 200.0
	shadow.global_position = Vector3(from.x, gy, from.z)
	shadow.global_rotation = Vector3(0, heading, 0)
	var s := clampf(1.2 - hgt / 160.0, 0.45, 1.2)
	shadow.scale = Vector3(s * 1.4, 1.0, s * 0.75)
