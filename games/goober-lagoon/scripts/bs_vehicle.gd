extends CharacterBody3D
## BIOSLOP ride base (RIDES agent). Every ride is a bs_veh_<kind>.gd that
## extends this file and overrides _setup / _drive / _seat_gun / _anim.
##
## Contract (BIOSLOP.md "RIDES API"):
##   groups "bs_vehicle" + "bs_hittable"; team 0 while occupied, -1 empty
##   seats: int; occupants: Array (null = free seat; index 0 = driver)
##   can_board(p) -> bool, board(p), unboard(p), hp, max_hp, alive
##   bs_box() -> Rect2 (world XY), bs_hit(dmg, at, kind, from)
## Extra hooks for CORE / LEVELS / tests:
##   seat_of(p) -> int, driver() -> Node, seat_world(i) -> Vector3
##   eject_all(), kamikaze(), destroy() (instant 0 hp), rider_shoots (bool:
##   the seat-0 rider keeps their own gun, e.g. slop_camel)
##   display_name: String (HUD vehicle bar label)
##
## Boarding is mutual and idempotent: board(p) seats p, then calls
## p.enter_vehicle(self) if p.in_vehicle isn't us yet; p.enter_vehicle(v) may
## call v.board(p) (no-op when already seated). Same for unboard/exit_vehicle.
## The vehicle NEVER reads act_p: the player owns △ (enter when out, leave
## when in) so one press can't both leave and re-enter.
##
## Kamikaze: the driver holds ○+✕ together (0.35 s) -> everyone ejects and the
## empty ride charges forward and explodes on the first slop it touches.

const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")
const Toon = preload("res://scripts/toon.gd")

const GRAV := 32.0
const INK := Color(0.10, 0.07, 0.13)

static var _mesh_cache := {}

var kind := ""
var display_name := "Ride"
var veh_name := "Ride"                   # bs_hud reads this
var seats := 1
var occupants: Array = []
var hp := 120.0
var max_hp := 120.0
var team := -1
var alive := true
var facing := 1
var medium := "air"
var rider_shoots := false

## tuning (subclasses set these in _setup)
const VIS_BACK := 0.9   # the ride's model (and its riders) sit this far behind the z = 0 play plane
var box_size := Vector2(3.0, 2.0)       # hit box w,h (bottom-centre at origin)
var view_hw := -1.0   # half-width of the whole mesh (either facing) for the screen clamp; -1 = measure once
var seat_pos: Array = []                # Vector3 local, x toward facing
var speed := 7.0
var accel := 40.0
var jump_v := 12.0
var flourishes: Dictionary = {}   # tests: what -> count (in / win / bounce / tada ...)
var armor := 1.0                        # damage multiplier
var ram_speed := 20.0
var boom_r := 5.0
var can_swim := false                   # true: free movement in water
var can_fly := false                    # true: free movement everywhere
var floaty := 1.0                       # extra gravity scale
var crush_dmg := 2.0                    # per 0.2 s to foes we roll into
var always_crush := false               # stompy feet: crush even when standing still
var heavy := false                      # mechs: crumblers break at once under them
var toy_weight := 1.0                   # how hard wind / updrafts push this ride
var bounce_k := 1.0                     # spring / goo / mushroom launch scale
var slot := 0                           # last driver's slot (score credit for blasts)
var toy_bounces := 0                    # tests
var crumbled := 0                       # tests

## state
var state := "idle"                     # idle | ride | ram | dying
var gun_aim: Array = []                 # Vector2 per seat
var cools: Array = []                   # Dictionary per seat: name -> sec
var fired := 0                          # bullets fired (tests)
var main: Node = null

var flip: Node3D                        # mirrors x when facing left
var body: Node3D                        # bob / squash / tilt holder
var _t := 0.0
var _flip_vis := 1.0
var _squash := 0.0
var _was_floor := true
var _hold_kami := 0.0
var _die_t := 0.0
var _ejected := false
var _ram_t := 0.0
var _flash_t := 0.0
var _smoke_t := 0.0
var _puffs: Array = []
var _puff_i := 0
var _engine_t := 0.0
var _land_cool := 0.0


# ================================================================ setup

func _init() -> void:
	# run AFTER players each physics frame: a player's own △ exit happens
	# first, then we place riders after moving (no one-frame lag).
	process_physics_priority = 10
	collision_layer = 1 << 4
	collision_mask = 1 | 2
	axis_lock_linear_z = true
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)


func _ready() -> void:
	add_to_group("bs_vehicle")
	add_to_group("bs_hittable")
	flip = Node3D.new()
	flip.name = "Flip"
	flip.position.z = -VIS_BACK   # drawn a little behind the play plane: heroes on foot show in front
	add_child(flip)
	body = Node3D.new()
	body.name = "Body"
	flip.add_child(body)
	_setup()
	if display_name == "Ride" and kind != "":
		display_name = kind.capitalize()
	veh_name = display_name
	max_hp = maxf(max_hp, 1.0)
	hp = max_hp
	occupants.resize(seats)
	for i in seats:
		occupants[i] = null
		gun_aim.append(Vector2(1, 0))
		cools.append({})
	while seat_pos.size() < seats:
		seat_pos.append(Vector3(0, box_size.y, 0))
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	# tall rides collide with their lower part only, so they squeeze under
	# low platforms instead of wedging (the hit box stays full height)
	var ch := minf(box_size.y * 0.9, 3.2)
	bx.size = Vector3(box_size.x * 0.9, ch, 1.4)
	cs.shape = bx
	cs.position = Vector3(0, ch * 0.5 + 0.05, 0)
	_shape = bx
	_shape_y = ch * 0.5 + 0.05
	add_child(cs)
	_make_puffs()
	_make_cue()
	_face_now()


## Subclass: set kind tuning + build the model under `body`.
func _setup() -> void:
	pass


# ================================================================ public API

func driver() -> Node:
	if occupants.size() > 0 and occupants[0] != null and is_instance_valid(occupants[0]):
		return occupants[0]
	return null


func occupied() -> bool:
	for o in occupants:
		if o != null and is_instance_valid(o):
			return true
	return false


func seat_of(p: Node) -> int:
	return occupants.find(p)


func free_seat() -> int:
	for i in occupants.size():
		if occupants[i] == null:
			return i
	return -1


func can_board(p: Node) -> bool:
	if not alive or state == "dying" or state == "ram" or p == null:
		return false
	if seat_of(p) >= 0:
		return false
	if p.get("alive") == false:
		return false
	var iv = p.get("in_vehicle")
	if iv != null and is_instance_valid(iv) and iv != self:
		return false
	return free_seat() >= 0


func board(p: Node) -> void:
	if p == null or seat_of(p) >= 0:
		return
	if not can_board(p):
		return
	var s := free_seat()
	occupants[s] = p
	gun_aim[s] = Vector2(facing, 0)
	state = "ride"
	if s > 0 and main != null and not bool(main.get("brawl")):
		# Co-Op Multi-Crew Gunner Boarding Boost!
		hp = minf(max_hp, hp + max_hp * 0.12)
		if main.get("fx") != null:
			main.fx.spark(global_position + Vector3(0, box_size.y * 0.7, 0), Color("7dffea"))
			main.fx.text(global_position + Vector3(0, box_size.y + 0.8, 0), "GUNNER IN!", Color("7dffea"), 0.95)
	team = 0
	_squash = 0.35
	if s == 0 and p.get("slot") != null:
		slot = int(p.get("slot"))
	_flourish("in")
	if not p.has_method("enter_vehicle"):
		_sfx("veh_in", 0.0)
	if p.get("in_vehicle") != self:
		if p.has_method("enter_vehicle"):
			p.enter_vehicle(self)
		else:
			p.set("in_vehicle", self)
	_place_riders()


func unboard(p: Node, eject: bool = false) -> void:
	var s := seat_of(p)
	if s < 0:
		return
	occupants[s] = null
	if is_instance_valid(p):
		p.set_meta("bs_left_f", Engine.get_physics_frames())
	if s == 0:
		_promote_driver()
	if not occupied():
		team = -1
		if state == "ride":
			state = "idle"
	if is_instance_valid(p) and not p.has_method("exit_vehicle"):
		_sfx("veh_out", 0.0)
	if is_instance_valid(p) and p.get("in_vehicle") == self:
		if p.has_method("exit_vehicle"):
			p.exit_vehicle(eject)
		else:
			p.set("in_vehicle", null)


## Everyone out with the big pop-up (exit_vehicle(true)).
func eject_all() -> void:
	var riders: Array = []
	for o in occupants:
		if o != null and is_instance_valid(o):
			riders.append(o)
	for i in occupants.size():
		occupants[i] = null
	team = -1
	if state == "ride":
		state = "idle"
	for p in riders:
		p.set_meta("bs_left_f", Engine.get_physics_frames())
		if p.get("in_vehicle") == self:
			if p.has_method("exit_vehicle"):
				p.exit_vehicle(true)
			else:
				p.set("in_vehicle", null)


## Instantly drop to 0 hp (tests, scripted events).
func destroy() -> void:
	if alive and state != "dying":
		hp = 0.0
		_start_dying()


## Eject and send the empty ride charging forward to explode.
func kamikaze() -> void:
	if not alive or state == "dying" or state == "ram":
		return
	eject_all()
	_cue.visible = false
	state = "ram"
	_ram_t = 0.0
	velocity = Vector3(facing * ram_speed, maxf(velocity.y, 4.0 if not (can_fly or can_swim) else 0.0), 0)
	_sfx("veh_out", 2.0)
	_squash = 0.5


## World position of seat i (where its rider stands).
func seat_world(i: int) -> Vector3:
	var sp: Vector3 = seat_pos[i] if i < seat_pos.size() else Vector3(0, box_size.y, 0)
	var bob := body.position.y if body else 0.0
	return global_position + Vector3(sp.x * facing * _flip_vis_abs(), sp.y + bob, sp.z)


func _flip_vis_abs() -> float:
	return maxf(absf(_flip_vis), 0.3)


# ================================================================ hittable

## The ride's body box, parked or not (bs_box is empty while parked).
func ride_rect() -> Rect2:
	return Rect2(global_position.x - box_size.x * 0.5, global_position.y, box_size.x, box_size.y)


func bs_box() -> Rect2:
	# Parked / charging / dying rides are scenery: not a target for anyone.
	if not alive or state == "ram" or state == "dying" or not occupied():
		return Rect2(global_position.x, global_position.y, 0, 0)
	return Rect2(global_position.x - box_size.x * 0.5, global_position.y, box_size.x, box_size.y)


func bs_hit(dmg: float, at: Vector3, kind_id: String, from: Node) -> void:
	if not alive or state == "dying" or state == "ram" or not occupied():
		return
	if from != null and is_instance_valid(from) and from.get("team") == 0:
		return
	hp = maxf(0.0, hp - dmg * armor)
	_flash_t = 0.08
	_squash = maxf(_squash, 0.12)
	_sfx("hit", -4.0)
	if hp <= 0.0:
		_start_dying()


# ================================================================ loop

func _physics_process(dt: float) -> void:
	if main == null or not is_instance_valid(main):
		main = get_tree().get_first_node_in_group("bs_main")
		_hooked = false
	if main != null and not _hooked:
		_hooked = true
		if main.has_signal("hook") and not main.is_connected("hook", _on_hook):
			main.connect("hook", _on_hook)
	if main != null and main.get("paused") == true:
		return
	_t += dt
	medium = _medium_here()
	_prune()
	match state:
		"dying":
			_dying(dt)
			return
		"ram":
			_plat_mask(dt, {})
			_ram(dt)
			_toys(dt, {})
			_anim_base(dt)
			return
	_act_board()
	_cue_tick(dt)
	var d := driver()
	var inp: Dictionary = _inp(d)
	if d != null and d.get("slot") != null:
		slot = int(d.get("slot"))
	inp = _plat_mask(dt, inp)
	_drive(dt, inp)
	move_and_slide()
	_toys(dt, inp)
	_separate(dt)
	_clamp_screen()
	_landing()
	for i in occupants.size():
		var p = occupants[i]
		if p != null:
			for k in cools[i].keys():
				cools[i][k] = float(cools[i][k]) - dt
			_seat_gun(i, dt, _inp(p))
	_kami_check(dt, inp)
	_touch(dt)
	_place_riders()
	_anim_base(dt)
	_anim(dt)
	_smoke(dt)
	_engine(dt)


## △ near a ride hops in (players on foot). Runs after bs_player (priority),
## so the same press that just left a ride can't re-board one.
func _act_board() -> void:
	if main == null or free_seat() < 0:
		return
	var ps = main.get("players")
	var list: Array = ps if ps is Array else get_tree().get_nodes_in_group("bs_player")
	for p in list:
		if p == null or not is_instance_valid(p) or p.get("in_vehicle") != null:
			continue
		if not bool(_inp(p).get("act_p", false)):
			continue
		if p.has_meta("bs_left_f") and Engine.get_physics_frames() - int(p.get_meta("bs_left_f")) < 3:
			continue
		var V = load("res://scripts/bs_vehicles.gd")
		if V.nearest_boardable(p) != self:
			continue
		if p.has_method("enter_vehicle"):
			p.enter_vehicle(self)
		else:
			board(p)
		if free_seat() < 0:
			return


var _touch_t := 0.0
var _crush_t := 0.0
var _cue: Label3D
var _cue_t := 0.0
var _cue_on := false


## A bobbing "△ HOP IN" over the ride while someone on foot is close enough.
func _make_cue() -> void:
	_cue = Label3D.new()
	_cue.name = "HopCue"
	_cue.text = "△ HOP IN"
	_cue.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cue.no_depth_test = true
	_cue.font_size = 72
	_cue.outline_size = 22
	_cue.pixel_size = 0.012   # QA6 C-4: big enough to read from the couch on a TV
	_cue.modulate = Color("ffd23f")
	_cue.outline_modulate = Color(0.1, 0.07, 0.13)
	_cue.position = Vector3(0, box_size.y + 0.9, 0)
	_cue.visible = false
	if ResourceLoader.exists("res://scripts/ui_kit.gd"):
		var uk = load("res://scripts/ui_kit.gd")
		if uk != null:
			_cue.font = uk.font_title()
	add_child(_cue)


func _cue_tick(dt: float) -> void:
	_cue_t -= dt
	if _cue_t <= 0.0:
		_cue_t = 0.1
		_cue_on = false
		if main != null and free_seat() >= 0:
			var ps = main.get("players")
			if ps is Array:
				for p in ps:
					if is_instance_valid(p) and p.get("in_vehicle") == null and p.get("alive") != false:
						var d: Vector3 = (p as Node3D).global_position - global_position
						if absf(d.x) < box_size.x * 0.5 + 4.5 and d.y > -3.0 and d.y < box_size.y + 2.0:
							_cue_on = true
							break
	_cue.visible = _cue_on
	if _cue_on:
		# QA3 (LEVELS-C): with riders aboard, their tag row sits over the roof ("△ HP4P IN"), so the
		# cue drops under the ride instead
		var has_rider := false
		for o in occupants:
			if o != null and is_instance_valid(o):
				has_rider = true
				break
		_cue.position.y = (-0.9 if has_rider else box_size.y + 1.1) + sin(_t * 5.0) * 0.15
		var pul := 1.0 + 0.08 * sin(_t * 7.0)
		_cue.scale = Vector3(pul, pul, pul)


## Rolling over slop: crush foes we touch; their touch nibbles our hp.
func _touch(dt: float) -> void:
	_touch_t -= dt
	_crush_t -= dt
	if _crush_t > 0.0:
		return
	_crush_t = 0.2
	var me := Rect2(global_position.x - box_size.x * 0.5, global_position.y, box_size.x, box_size.y)
	for n in get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(n) or n.get("alive") == false or not n.has_method("bs_box"):
			continue
		if not me.intersects(n.bs_box()):
			continue
		if absf(velocity.x) > 2.0 or velocity.y < -4.0 or (always_crush and occupied()):
			var was: bool = n.get("alive") != false
			n.bs_hit(crush_dmg * modf("dmg", 1.0), n.global_position + Vector3(0, 0.6, 0), "crush", driver())
			if main != null and main.has_method("after_hit"):
				main.after_hit(n, was, driver(), "crush", crush_dmg, n.global_position, false)
		var td = n.get("touch_dmg")
		if _touch_t <= 0.0 and (td == null or float(td) > 0.0):
			_touch_t = 0.8
			bs_hit(1.0 if td == null else float(td), global_position, "touch", n)


## Subclass: set `velocity` from the driver's input (inp may be {}).
func _drive(dt: float, inp: Dictionary) -> void:
	ground_drive(dt, inp, speed, jump_v)


## Subclass: seat i shoots with its rider's input.
func _seat_gun(_i: int, _dt: float, _inp_d: Dictionary) -> void:
	pass


## Subclass: animate parts (wheels, legs, turret).
func _anim(_dt: float) -> void:
	pass


# ================================================================ movement helpers

func grav_scale() -> float:
	match medium:
		"water":
			return 0.32
		"space":
			return 0.08
		"lowgrav":
			return 0.3
	return 1.0


func on_ground() -> bool:
	return is_on_floor()


## Side-scroll ground movement with gravity + jump (✕ just pressed).
func ground_drive(dt: float, inp: Dictionary, spd: float, jv: float) -> void:
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var target := mv.x * spd
	if medium == "water":
		target *= 0.6
	velocity.x = move_toward(velocity.x, target, accel * dt * (1.0 if absf(mv.x) > 0.1 else 1.4))
	if absf(mv.x) > 0.25:
		facing = 1 if mv.x > 0.0 else -1
	velocity.y -= GRAV * grav_scale() * floaty * dt
	if medium == "water":
		velocity.y = maxf(velocity.y, -6.0)
	if inp.get("jump_p", false) and is_on_floor():
		velocity.y = jv * (0.75 if medium == "water" else 1.0)
		_squash = 0.3
		_sfx("jump", -2.0)
	# short hop: let go of ✕ early -> fall sooner
	if velocity.y > 0.0 and not inp.get("jump", false) and medium != "lowgrav":
		velocity.y -= GRAV * 0.8 * dt


## 8-way free movement (sub in water, jet pod anywhere).
func free_drive(dt: float, inp: Dictionary, spd: float, acc: float) -> void:
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var tv := Vector3(mv.x, mv.y, 0) * spd
	velocity = velocity.move_toward(tv, acc * dt)
	velocity.z = 0.0
	if absf(mv.x) > 0.25:
		facing = 1 if mv.x > 0.0 else -1


## Rotate seat i's aim toward the stick (classic 360° turret).
func stick_aim(i: int, inp: Dictionary, turn: float, dt: float) -> Vector2:
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var a: Vector2 = gun_aim[i]
	if mv.length() > 0.35:
		var want := mv.normalized()
		var ang := a.angle_to(want)
		var step := turn * dt
		a = a.rotated(clampf(ang, -step, step)).normalized()
	gun_aim[i] = a
	return a


## Seat cooldown helper: true (and re-armed) when `name` is ready.
func ready_gun(i: int, nm: String, rate: float) -> bool:
	var c: float = float(cools[i].get(nm, 0.0))
	if c > 0.0:
		return false
	cools[i][nm] = rate / maxf(0.1, modf("fire_rate", 1.0))
	return true


## main.mod(key) as a float (CORE's squad-wide mods: snacks, META, mutators).
func modf(key: String, dflt: float) -> float:
	if main != null and main.has_method("mod"):
		return float(main.mod(key, dflt))
	return dflt


func _clamp_screen() -> void:
	if main == null or not main.has_method("screen_rect"):
		return
	var r: Rect2 = main.screen_rect()
	if r.size.x <= 0.0:
		return
	# parked rides scroll off naturally; far behind = gone (perf)
	if not occupied():
		if global_position.x < minf(r.position.x, r.end.x) - 25.0 or global_position.y < minf(r.position.y, r.end.y) - 30.0:
			alive = false
			queue_free()
		return
	# fell into a pit with riders aboard: pop everyone out and blow up
	if global_position.y < minf(r.position.y, r.end.y) - 4.0:
		destroy()
		return
	var x0 := minf(r.position.x, r.end.x)
	var x1 := maxf(r.position.x, r.end.x)
	var y0 := minf(r.position.y, r.end.y)
	var y1 := maxf(r.position.y, r.end.y)
	if view_hw < 0.0:
		view_hw = mesh_half_width()
	var hw := maxf(box_size.x * 0.5, view_hw)   # the mesh is wider than the hit box: keep all of it on screen
	var p := global_position
	if p.x < x0 + hw:
		p.x = x0 + hw
		velocity.x = maxf(velocity.x, 0.0)
	elif p.x > x1 - hw:
		p.x = x1 - hw
		velocity.x = minf(velocity.x, 0.0)
	if p.y > y1 - box_size.y:
		p.y = y1 - box_size.y
		velocity.y = minf(velocity.y, 0.0)
	if (can_fly or (can_swim and medium == "water")) and p.y < y0 + 0.2:
		p.y = y0 + 0.2
		velocity.y = maxf(velocity.y, 0.0)
	global_position = p


const SEP_SPEED := 3.0   # m/s: how fast two overlapping rides drift apart (a nudge, not a wall)
var sep_nudges := 0      # tests: frames this ride was nudged off another

## Soft ride-to-ride separation: when this ride's box overlaps another ride's, slide it
## sideways away a little each frame (move_and_collide, so it never goes through walls).
## No velocity change, no collision: rides never block or launch each other; parked
## same-kind rides (4 subs on one spot) spread out instead of stacking exactly.
func _separate(dt: float) -> void:
	var me := ride_rect()
	var push := 0.0
	for n in get_tree().get_nodes_in_group("bs_vehicle"):
		if n == self or not is_instance_valid(n) or not (n is Node3D) or str(n.get("state")) == "dying" or not n.has_method("ride_rect"):
			continue
		var o: Rect2 = n.ride_rect()
		if not me.intersects(o):
			continue
		var ox := minf(me.end.x, o.end.x) - maxf(me.position.x, o.position.x)
		var dx: float = global_position.x - (n as Node3D).global_position.x
		var dir := signf(dx)
		if absf(dx) < 0.01:
			dir = 1.0 if get_instance_id() > n.get_instance_id() else -1.0
		push += dir * minf(ox, 1.0)
	if push == 0.0:
		return
	sep_nudges += 1
	move_and_collide(Vector3(clampf(push, -1.0, 1.0) * SEP_SPEED * dt, 0, 0))


## Half-width of the visible model around the origin, for either facing (the widest side).
func mesh_half_width() -> float:
	var inv := global_transform.affine_inverse()
	var w := 0.0
	for n in find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or (_cue != null and _cue.is_ancestor_of(m)):
			continue
		var ab: AABB = (inv * m.global_transform) * m.get_aabb()
		w = maxf(w, maxf(absf(ab.position.x), absf(ab.end.x)))
	return w


func _landing() -> void:
	_land_cool -= get_physics_process_delta_time()
	var f := is_on_floor()
	if f and not _was_floor and _land_cool <= 0.0:
		_squash = 0.4
		_land_cool = 0.25
		_on_land()
	_was_floor = f


## Subclass hook (hop_mech stomp shockwave, etc.)
func _on_land() -> void:
	_sfx("land", -6.0)


func _kami_check(dt: float, inp: Dictionary) -> void:
	if inp.is_empty():
		_hold_kami = 0.0
		return
	var both := false
	if inp.has("bomb"):
		both = bool(inp.get("bomb", false)) and bool(inp.get("jump", false))
		_hold_kami = _hold_kami + dt if both else 0.0
		if _hold_kami >= 0.35:
			kamikaze()
	else:
		# no held-○ key from BsInput yet: ○ and ✕ pressed on the same frame
		if inp.get("bomb_p", false) and inp.get("jump_p", false):
			kamikaze()


func _ram(dt: float) -> void:
	_ram_t += dt
	velocity.x = move_toward(velocity.x, facing * ram_speed, 60.0 * dt)
	if not (can_fly or can_swim):
		velocity.y -= GRAV * grav_scale() * dt
	else:
		velocity.y = move_toward(velocity.y, 0.0, 20.0 * dt)
	move_and_slide()
	body.rotation.z = sin(_t * 40.0) * 0.06
	var me := Rect2(global_position.x - box_size.x * 0.5, global_position.y, box_size.x, box_size.y)
	var hit := false
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if n == self or not is_instance_valid(n) or n.get("team") != 1 or n.get("alive") == false:
			continue
		if n.has_method("bs_box") and me.intersects(n.bs_box()):
			hit = true
			break
	var off := false
	if main != null and main.has_method("screen_rect"):
		var r: Rect2 = main.screen_rect()
		off = r.size.x > 0.0 and (global_position.x > maxf(r.position.x, r.end.x) + 2.0 or global_position.x < minf(r.position.x, r.end.x) - 2.0)
	if hit or is_on_wall() or off or _ram_t > 2.4:
		_blow_up(boom_r * 1.25, 25.0)


func _start_dying() -> void:
	_cue.visible = false
	state = "dying"
	_die_t = 0.0
	_ejected = false
	_sfx("alarm", -6.0)


func _dying(dt: float) -> void:
	_die_t += dt
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * dt)
	if not (can_fly or (can_swim and medium == "water")):
		velocity.y -= GRAV * grav_scale() * dt
	else:
		velocity.y = move_toward(velocity.y, -1.0, 10.0 * dt)
	move_and_slide()
	flip.visible = int(_die_t * 18.0) % 2 == 0
	body.rotation.z = sin(_die_t * 50.0) * 0.08
	_place_riders()
	if _die_t >= 0.5 and not _ejected:
		_ejected = true
		eject_all()
	if _die_t >= 0.75:
		_blow_up(boom_r, 10.0)


func _blow_up(r: float, dmg: float) -> void:
	if not alive:
		return
	alive = false
	_engine_off()
	eject_all()
	var at := global_position + Vector3(0, box_size.y * 0.5, 0)
	if main != null:
		if main.has_method("explode"):
			main.explode(at, r, dmg * modf("dmg", 1.0), 0, "l", self)
		if main.has_method("shake"):
			main.shake(0.7)
	_sfx("boom_l", 0.0)
	remove_from_group("bs_hittable")
	remove_from_group("bs_vehicle")
	state = "dead"
	visible = false
	set_physics_process(false)
	queue_free()


func _prune() -> void:
	for i in occupants.size():
		var p = occupants[i]
		if typeof(p) == TYPE_NIL:   # (a freed rider is TYPE_OBJECT: pruned below)
			continue
		if not is_instance_valid(p) or p.get("alive") == false or (p.get("in_vehicle") != null and p.get("in_vehicle") != self):
			occupants[i] = null
			if i == 0:
				_promote_driver()
	if not occupied():
		team = -1
		if state == "ride":
			state = "idle"


## Driver left: the next rider slides into the driver's seat.
func _promote_driver() -> void:
	if occupants[0] != null:
		return
	for i in range(1, occupants.size()):
		if occupants[i] != null:
			occupants[0] = occupants[i]
			occupants[i] = null
			return


func _place_riders() -> void:
	for i in occupants.size():
		var p = occupants[i]
		if p == null or not is_instance_valid(p):
			continue
		var n3 := p as Node3D
		if n3 != null:
			n3.global_position = seat_world(i) + Vector3(0, 0, -VIS_BACK)   # riders sit IN the ride (bs_player resets z on exit)
		if "velocity" in p:
			p.velocity = velocity
		if "facing" in p:
			p.facing = facing
		if "aim" in p:
			p.aim = gun_aim[i]


func _face_now() -> void:
	_flip_vis = float(facing)
	_apply_flip()


func _apply_flip() -> void:
	var sx := _flip_vis
	if absf(sx) < 0.08:
		sx = 0.08 * signf(sx if sx != 0.0 else 1.0)
	flip.scale = Vector3(sx, 1, 1)
	flip.rotation.y = -0.32 * signf(sx)


func _anim_base(dt: float) -> void:
	_flip_vis = move_toward(_flip_vis, float(facing), dt * 9.0)
	_apply_flip()
	_squash = move_toward(_squash, 0.0, dt * 2.2)
	var sq := sin(_squash * PI * 2.0) * _squash
	body.scale = Vector3(1.0 + sq * 0.35, 1.0 - sq * 0.35, 1.0 + sq * 0.2)
	if _flash_t > 0.0:
		_flash_t -= dt
		flip.visible = int(_t * 60.0) % 2 == 0 or _flash_t <= 0.0
	elif state != "dying":
		flip.visible = true


# ================================================================ firing

## Ride bullet profiles on top of bs_bullets.KINDS:
## id -> [bs_bullets kind, speed, dmg, opts, bs_sfx id]
const VB := {
	"mg":      ["slug", 38.0, 1.2, {}, "shot_heavy"],
	"heavy":   ["slug", 36.0, 1.0, {}, "shot_heavy"],
	"shell":   ["rocket", 24.0, 7.0, {"home": false, "r": 1.7, "gravity": 7.0, "color": Color(1.0, 0.85, 0.3)}, "shot_rocket"],
	"torpedo": ["rocket", 15.0, 7.0, {"home": false, "r": 1.5, "life": 3.0, "color": Color(1.0, 0.9, 0.35)}, "shot_rocket"],
	"homing":  ["rocket", 16.0, 3.5, {"home": true}, "shot_rocket"],
	"blaster": ["pea", 42.0, 1.3, {"r": 1.15, "color": Color(0.4, 1.0, 0.9)}, "shot_laser"],
	"flak":    ["spread", 26.0, 1.5, {"r": 1.3, "color": Color(1.0, 0.95, 0.4)}, "shot_spread"],
	"beam":    ["laser", 55.0, 1.0, {}, "shot_laser"],
}


## Fire one ride bullet (VB id, or any bs_bullets kind) from `from` toward dir.
func shoot(from: Vector3, dir: Vector2, bullet: String, shooter: Node, sfx_db: float = -4.0) -> void:
	var d := dir.normalized() if dir.length() > 0.01 else Vector2(facing, 0)
	from.z = 0.0
	fired += 1
	if main == null:
		return
	var prof: Array = VB.get(bullet, [bullet, -1.0, -1.0, {}, ""])
	var bl = main.get("bullets")
	if bl != null and is_instance_valid(bl) and bl.has_method("spawn"):
		var sp := float(prof[1])
		if sp <= 0.0:
			var kd = bl.get("KINDS")
			sp = float((kd as Dictionary).get(String(prof[0]), {}).get("speed", 30.0)) if kd is Dictionary else 30.0
		bl.spawn(from, Vector3(d.x, d.y, 0) * sp, String(prof[0]), 0, shooter, float(prof[2]), prof[3])
	elif main.has_method("fire"):
		main.fire(from, Vector3(d.x, d.y, 0), String(prof[0]), 0, shooter)
	if String(prof[4]) != "":
		_sfx(String(prof[4]), sfx_db)


## Fire a rider's OWN weapon (slop_camel rider, buggy passengers): uses the
## bs_weapons row (rate, count, fan, spread, bullet, speed, dmg) and ammo.
func shoot_own(p: Node, i: int, dir: Vector2, from: Vector3) -> void:
	var wid := str(p.get("weapon")) if p.get("weapon") != null else "pistol"
	var row := _weapon_row(wid)
	if not ready_gun(i, "own", maxf(float(row.get("rate", 0.15)), 0.05)):
		return
	var cnt := int(row.get("count", 1)) + int(modf("extra_shots", 0.0))
	var fan := deg_to_rad(float(row.get("fan", 0.0)))
	if fan <= 0.0 and cnt > 1:
		fan = deg_to_rad(9.0)
	var spr := deg_to_rad(float(row.get("spread", 0.0)))
	var kind_b := str(row.get("bullet", "pea"))
	var bl = main.get("bullets") if main != null else null
	for k in cnt:
		var a := dir.rotated((k - (cnt - 1) * 0.5) * fan + randf_range(-spr, spr) * 0.5)
		fired += 1
		if bl != null and is_instance_valid(bl) and bl.has_method("spawn"):
			bl.spawn(Vector3(from.x, from.y, 0), Vector3(a.x, a.y, 0) * float(row.get("speed", 30.0)), kind_b, 0, p, float(row.get("dmg", 1.0)))
		elif main != null and main.has_method("fire"):
			main.fire(Vector3(from.x, from.y, 0), Vector3(a.x, a.y, 0), kind_b, 0, p)
	_sfx(str(row.get("sfx", "shot_pistol")), -3.0)
	var am = p.get("ammo")
	if wid != "pistol" and am != null and int(am) > 0:
		p.set("ammo", int(am) - 1)
		if int(am) - 1 <= 0 and p.has_method("give_weapon"):
			p.give_weapon("pistol")


static func _weapon_row(wid: String) -> Dictionary:
	if ResourceLoader.exists("res://scripts/bs_weapons.gd"):
		var s = load("res://scripts/bs_weapons.gd")
		if s != null:
			var w = s.get_script_constant_map().get("WEAPONS")
			if w is Dictionary:
				var r = (w as Dictionary).get(wid, (w as Dictionary).get("pistol"))
				if r is Dictionary:
					return r
	return {"rate": 0.15, "bullet": "pea", "speed": 30.0, "dmg": 1.0, "sfx": "shot_pistol"}


# ================================================================ fx / sfx

func _inp(p) -> Dictionary:
	if p == null or not is_instance_valid(p):
		return {}
	var d = p.get("inp")
	return d if d is Dictionary else {}


func _medium_here() -> String:
	if main == null:
		return "air"
	var at := global_position + Vector3(0, box_size.y * 0.5, 0)
	if main.has_method("medium_at"):
		return String(main.medium_at(at))
	var m = main.get("mission")
	if m != null and is_instance_valid(m) and m.has_method("medium_at"):
		return String(m.medium_at(at))
	return "air"


func _sfx(id: String, db: float) -> void:
	if main == null:
		return
	var s = main.get("sfx")
	if s == null:
		return
	if s.has_method("play_at"):
		s.play_at(id, global_position, db)
	elif s.has_method("play"):
		s.play(id, db)


var _loop_on := false


## Engine hum while anyone's aboard (bs_sfx start_loop / loop_pitch / stop_loop).
func _engine(_dt: float) -> void:
	var s = main.get("sfx") if main != null else null
	if s == null or not s.has_method("start_loop"):
		return
	var key := "veh%d" % get_instance_id()
	var want := occupied() and alive and state != "dying"
	if want and not _loop_on:
		_loop_on = true
		s.start_loop("engine_loop", key, -12.0)
	elif not want and _loop_on:
		_engine_off()
		return
	if _loop_on and s.has_method("loop_pitch"):
		s.loop_pitch(key, 0.85 + clampf(velocity.length() / maxf(speed, 1.0), 0.0, 1.5) * 0.35)


func _engine_off() -> void:
	if not _loop_on:
		return
	_loop_on = false
	var s = main.get("sfx") if main != null else null
	if s != null and s.has_method("stop_loop"):
		s.stop_loop("veh%d" % get_instance_id())


func _exit_tree() -> void:
	# deferred: stopping a loop can add a player node, and at teardown the
	# parent is busy ("Parent node is busy setting up children")
	if not _loop_on:
		return
	_loop_on = false
	var s = main.get("sfx") if main != null and is_instance_valid(main) else null
	if s != null and s.has_method("stop_loop"):
		s.call_deferred("stop_loop", "veh%d" % get_instance_id())


func _make_puffs() -> void:
	for i in 8:
		var mi := MeshInstance3D.new()
		mi.mesh = Toon.sphere_mesh(0.35, -1.0, 8, 4)
		mi.material_override = Toon.mat(Color(0.32, 0.3, 0.33), false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.top_level = true
		add_child(mi)
		_puffs.append([mi, 0.0])


## Low-hp smoke: grey puffs out of the engine (cheap pooled spheres).
func _smoke(dt: float) -> void:
	var frac := hp / max_hp
	if frac < 0.4 and alive:
		_smoke_t -= dt
		if _smoke_t <= 0.0:
			_smoke_t = 0.08 + frac * 0.4
			var pf: Array = _puffs[_puff_i % _puffs.size()]
			_puff_i += 1
			var mi: MeshInstance3D = pf[0]
			mi.global_position = global_position + Vector3(-facing * box_size.x * 0.25, box_size.y * 0.85, 0.3)
			mi.visible = true
			pf[1] = 1.0
			if frac < 0.2:
				mi.material_override = Toon.mat(Color(0.18, 0.16, 0.2) if _puff_i % 2 == 0 else Color(1.0, 0.55, 0.15), false, 0.0 if _puff_i % 2 == 0 else 1.5)
	for pf in _puffs:
		var l: float = pf[1]
		if l <= 0.0:
			continue
		l -= dt * 1.4
		pf[1] = l
		var mi: MeshInstance3D = pf[0]
		mi.global_position += Vector3(-velocity.x * 0.1, 2.2, 0) * dt
		var s := (1.0 - l) * 1.6 + 0.3
		mi.scale = Vector3.ONE * s * clampf(l * 3.0, 0.0, 1.0)
		if l <= 0.0:
			mi.visible = false


# ================================================================ playground toys

var _shape: BoxShape3D
var _shape_y := 1.0
var _q: PhysicsShapeQueryParameters3D
var _drop_t := 0.0
var _plat_on: Node = null
var _hooked := false


## Jump-through platforms + toys (layer 2) are one-way for rides, like heroes:
## a ride only collides with a layer-2 body whose top is at/below its feet while it
## isn't rising. Anything beside or above the feet is a per-body collision exception,
## so rides pass up through, and sideways through, platforms and toys; ↓+✕ drops.
var _exc: Dictionary = {}        # body instance id -> body (current exceptions)
var _qbox: BoxShape3D
var pass_throughs := 0           # tests: platform contacts skipped (side / below)


func _plat_mask(dt: float, inp: Dictionary) -> Dictionary:
	_drop_t = maxf(0.0, _drop_t - dt)
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	if bool(inp.get("jump_p", false)) and mv.y < -0.6 and _plat_on != null and is_on_floor() and not (can_fly or can_swim):
		_drop_t = 0.35
		inp = inp.duplicate()
		inp["jump_p"] = false
		inp["jump"] = false
	set_collision_mask_value(2, true)
	_one_way(dt)
	return inp


func _one_way(dt: float) -> void:
	if _shape == null or not is_inside_tree():
		return
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new()
		_qbox = BoxShape3D.new()
		_q.shape = _qbox
		_q.collision_mask = 2
		_q.exclude = [get_rid()]
	var reach := absf(velocity.x) * dt + 1.0
	var fall := maxf(0.0, -velocity.y * dt) + 0.6
	_qbox.size = Vector3(_shape.size.x + reach * 2.0, _shape.size.y + fall + 0.6, 4.0)
	_q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, _shape_y + 0.3 - fall * 0.5, 0))
	var hits: Array = get_world_3d().direct_space_state.intersect_shape(_q, 24)
	var feet := global_position.y
	var rising := velocity.y > 0.5 or _drop_t > 0.0
	var seen: Dictionary = {}
	for h in hits:
		var b = h.get("collider")
		if not (b is CollisionObject3D) or not is_instance_valid(b):
			continue
		var id: int = (b as Object).get_instance_id()
		if seen.has(id):
			continue
		seen[id] = true
		var top := _body_top(b as CollisionObject3D)
		var solid := not rising and feet >= top - 0.12
		if solid:
			if _exc.has(id):
				remove_collision_exception_with(b)
				_exc.erase(id)
		elif not _exc.has(id):
			add_collision_exception_with(b)
			_exc[id] = b
			pass_throughs += 1
	for id in _exc.keys():
		if seen.has(id):
			continue
		var o = _exc[id]
		if o != null and is_instance_valid(o):
			remove_collision_exception_with(o)
		_exc.erase(id)


## Top of a layer-2 body under this ride: the platform's plat_top() (a tipper's
## tilted surface at our x, with slack for its slope), else its shapes' bounding box.
func _body_top(b: CollisionObject3D) -> float:
	var pl: Node = b.get_parent()
	if pl != null and pl.has_method("plat_top"):
		var t: Vector3 = pl.plat_top()
		if t.z > -1.0e8:
			if str(pl.get("kind")) == "tipper":
				var tip := float(pl.get("tip")) if pl.get("tip") != null else 0.0
				var cx := (t.x + t.y) * 0.5
				return t.z + tan(tip) * (clampf(global_position.x, t.x, t.y) - cx) - 0.35
			return t.z
	var top := -1.0e9
	for ch in b.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape != null:
			var cs := ch as CollisionShape3D
			var bb: AABB
			if cs.shape is BoxShape3D:
				var sz: Vector3 = (cs.shape as BoxShape3D).size
				bb = AABB(-sz * 0.5, sz)
			else:
				bb = cs.shape.get_debug_mesh().get_aabb()
			top = maxf(top, (cs.global_transform * bb).end.y)
	return top


## Springs / goo / mushrooms bounce rides, movers and conveyors carry them,
## crumblers crumble under them (mechs smash them at once), wind and updrafts
## push them (by toy_weight).
func _toys(dt: float, inp: Dictionary) -> void:
	_plat_on = null
	if is_on_floor():
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			if c.get_normal().y < 0.6:
				continue
			var col = c.get_collider()
			if col is Node and is_instance_valid(col):
				var g: Node = (col as Node).get_parent()
				if g != null and g.is_in_group("bs_platform"):
					_plat_on = g
					break
	var g2 := _plat_on
	if g2 != null:
		if g2.has_method("launch_speed"):
			var mv: Vector2 = inp.get("move", Vector2.ZERO)
			if (occupied() or state == "ram") and mv.y > -0.6:
				var sup := bool(inp.get("jump", false)) or bool(inp.get("jump_p", false))
				var v: float = float(g2.launch_speed(sup)) * bounce_k * (0.75 if medium == "water" else 1.0)
				var a := deg_to_rad(float(g2.get("angle"))) if g2.get("angle") != null else 0.0
				velocity = Vector3(velocity.x + sin(a) * v, cos(a) * v, 0)
				g2.set("_sq", 1.0)
				if g2.get("launches") != null:
					g2.set("launches", int(g2.get("launches")) + 1)
				toy_bounces += 1
				_squash = 0.55
				_was_floor = false
				_sfx("jump", 0.0)
				_flourish("bounce")
				if sup:
					_pop_text("BOING!", Color(1, 0.95, 0.4))
		elif g2.has_method("move_delta"):
			var d: Vector3 = g2.move_delta()
			if d.length() < 2.0:
				global_position += Vector3(d.x, d.y, 0)
			if str(g2.get("kind")) == "crumbler" and str(g2.get("state")) == "solid":
				crumbled += 1
				if heavy and g2.has_method("_break"):
					g2.call("_break")
					_pop_text("CRUNCH!", Color(1.0, 0.8, 0.5))
					if main != null and main.has_method("shake"):
						main.shake(0.25)
				else:
					g2.set("state", "shake")
					g2.set("_t", 0.0)
	# wind + updrafts
	if toy_weight <= 0.0:
		return
	var c2 := Vector2(global_position.x, global_position.y + minf(box_size.y * 0.5, 1.5))
	for gz in get_tree().get_nodes_in_group("bs_gizmo"):
		var rc = gz.get("rect")
		var fo = gz.get("force")
		if not (rc is Rect2) or not (fo is Vector2) or gz.get("on") == false:
			continue
		if not (rc as Rect2).has_point(c2):
			continue
		var f: Vector2 = fo
		if f.y != 0.0:
			var mu := float(gz.get("max_up")) if gz.get("max_up") != null else 9.0
			if f.y > 0.0:
				velocity.y = minf(velocity.y + f.y * toy_weight * dt, maxf(velocity.y, mu))
			else:
				velocity.y = maxf(velocity.y + f.y * toy_weight * dt, -20.0)
		if f.x != 0.0:
			move_and_collide(Vector3(f.x * toy_weight * dt, 0, 0))


# ================================================================ flourishes + hooks

func _on_hook(hname: String, _data: Dictionary) -> void:
	if not alive or state == "dying" or state == "ram" or not occupied():
		return
	if hname == "mission_clear" or hname == "boss_kill":
		_flourish("win")


## Signature flourish. what: in | win | bounce. Subclasses add their own and
## call super for the shared happy hop.
func _flourish(what: String) -> void:
	flourishes[what] = int(flourishes.get(what, 0)) + 1
	if what == "win" and is_on_floor() and not (can_fly or can_swim):
		velocity.y = maxf(velocity.y, jump_v * 0.55)
		_squash = 0.5


func _pop_text(txt: String, col: Color) -> void:
	var f := _fx()
	if f != null and f.has_method("text"):
		f.text(global_position + Vector3(0, box_size.y + 0.6, 0.5), txt, col, 0.9)


func _fx() -> Node:
	var f = main.get("fx") if main != null else null
	return f if f is Node and is_instance_valid(f) else null


# ================================================================ model kit

## Baked mesh cached per key (built once per game by `build(b)`).
static func cmesh(key: String, build: Callable) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var b := GM.begin()
	build.call(b)
	var m := GM.commit(b)
	_mesh_cache[key] = m
	return m


## Place cached mesh `key` under parent. kind: body (ink outline) | flat | noline
func part(parent: Node3D, key: String, build: Callable, pos: Vector3 = Vector3.ZERO, kind_m: String = "body") -> MeshInstance3D:
	var mi := CM.place(parent, cmesh(key, build), kind_m)
	mi.position = pos
	return mi


func pivot(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n


## Big googly cartoon eye pair facing the camera-ish (+Z, tilted toward +X).
static func eyes_on(b: Dictionary, c: Vector3, r: float, gap: float, n: Vector3 = Vector3(0.45, 0.1, 1.0)) -> void:
	var nn := n.normalized()
	for k in [-1.0, 1.0]:
		var p: Vector3 = c + Vector3(gap * 0.5 * k, 0, 0)
		CM.dot(b, p, nn, r * 1.18, r * 1.25, INK, 0.0)
		CM.dot(b, p, nn, r, r * 1.08, Color(1, 1, 1), 0.004)
		CM.dot(b, p, nn, r * 0.55, r * 0.62, INK, 0.008, r * 0.28, -r * 0.05)
		CM.dot(b, p, nn, r * 0.2, r * 0.2, Color(1, 1, 1), 0.012, r * 0.4, r * 0.2)


## One big googly eye at p facing n (radius r).
static func eye_at(b: Dictionary, p: Vector3, n: Vector3, r: float) -> void:
	CM.dot(b, p, n, r * 1.18, r * 1.25, INK, 0.0)
	CM.dot(b, p, n, r, r * 1.08, Color(1, 1, 1), 0.004)
	CM.dot(b, p, n, r * 0.55, r * 0.62, INK, 0.008, r * 0.28, -r * 0.05)
	CM.dot(b, p, n, r * 0.2, r * 0.2, Color(1, 1, 1), 0.012, r * 0.4, r * 0.2)


## A flat-ish dark "eye strip" brow.
static func brow(b: Dictionary, c: Vector3, w: float, tilt: float, n: Vector3 = Vector3(0.45, 0.1, 1.0)) -> void:
	CM.dot(b, c, n.normalized(), w, w * 0.22, INK, 0.006, 0, 0, tilt)


## Muzzle world position: local (x forward, y up) from the vehicle origin.
func local_pt(v: Vector3) -> Vector3:
	return global_position + Vector3(v.x * facing, v.y + body.position.y, 0)
