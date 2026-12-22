extends CharacterBody3D
## Wren: walk, sprint, jump, roll, sword, bow, swim, ride the boat.

const Toon = preload("res://scripts/toon.gd")
const Arrow = preload("res://scripts/arrow.gd")
const WaterPack = preload("res://scripts/waterpack.gd")

## Emitted on every special move: "jump1" / "jump2" / "jump3" (triple-jump
## hops), "backflip", "sideflip", "long_jump", "wall_kick", "ground_pound",
## "dive", and Spout's "hover" (when a hover starts) and "rocket".
signal move_performed(move: String)

const WALK := 6.5
const SPRINT := 11.0
const AIM_SPEED := 3.0
const SWIM_SPEED := 4.2
const ROLL_SPEED := 13.5
const ROLL_TIME := 0.42
const JUMP_V := 9.5
## Triple jump: land and jump again quickly while running; each hop goes higher.
const CHAIN_JUMP_V := [9.5, 12.0, 15.5]
const CHAIN_WINDOW := 0.28      # seconds after landing to chain the next jump
const CHAIN_MIN_SPEED := 3.5    # must be moving to chain
const GRAVITY := 26.0
const SWIM_Y := -1.0
const OceanSwell = preload("res://scripts/ocean.gd")

const COST_JUMP := 6.0
const COST_ROLL := 18.0
const DRAIN_SPRINT := 22.0
const DRAIN_SWIM := 5.0
const REGEN := 34.0

var model: Node3D
var body_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var sword: Node3D
var bow_back: Node3D
var bow_hand: Node3D
var shape: CollisionShape3D

var state := "normal"          # normal | roll | attack | hurt | cutscene
var t_state := 0.0
var roll_dir := Vector3.FORWARD
var rolled_hits: Array = []
var combo := 0
var combo_window := 0.0
var hit_done := false
var fire_cd := 0.0
var invuln := 0.0
var regen_delay := 0.0
var coyote := 0.0
var jump_buffer := 0.0
var jump_chain := 0             # 0 none, 1-3 = which hop of the triple jump
var chain_window := 0.0
var flip_t := 0.0
var last_safe := Vector3.ZERO
var safe_timer := 0.0
var anim_t := 0.0
var in_boat := false
var boat_ref: Node3D
var riding: Node3D = null       # the horse Wren is riding (horse.gd drives it)
var plane_ref: Node3D = null    # Barnaby's WW1 biplane (sky_biplane.gd drives it)
var zip_ref: Node3D = null      # Windmere <-> Cloudperch Sky-Zip Express (sky_zipline.gd drives it)
var vehicle_ref: Node3D = null  # Submarine, Jet-Ski, Giant Rubber Ducky, Human Cannon (drive_player)
var aiming := false
var telescope := false
var swimming := false
var swim_crawl := false         # sprinting in the water (front crawl, 2x speed)
var drowning := false
var interact_target: Node = null
var knock := Vector3.ZERO
# --- lock-on (Z-target) ---
const LOCK_RANGE := 20.0
const LOCK_BREAK := 28.0
const DODGE_TIME := 0.45
const STEP_H := 0.55
var lock_target: Node3D = null
var lock_candidate: Node3D = null
var lock_scan := 0.0
var dodge_kind := ""
var iframe := 0.0
var _tilted := false
# --- free climbing (BotW-style): any steep world surface, drains stamina ---
const CLIMB_SPEED := 2.7
const CLIMB_DRAIN := 11.0       # per second while moving on the wall
const CLIMB_HOLD := 2.0         # per second while hanging still
const COST_CLIMB_JUMP := 20.0
const CLIMB_LUNGE_T := 0.24
const MANTLE_T := 0.42
var is_climbing := false        # read by the HUD (stamina wheel)
var climb_n := Vector3.BACK     # wall normal while climbing
var climb_cd := 0.0
var climb_push := 0.0
var climb_lunge := 0.0
var climb_lunge_v := Vector3.ZERO
var climb_ph := 0.0
var mantle_from := Vector3.ZERO
var mantle_to := Vector3.ZERO
var _climb_ok := {}             # collider instance id -> climbable?
var air_time := 0.0
var stuck_t := 0.0
var stuck_check := 0.0
# --- gentle overworld "Whoops!" respawn (gentle agent) ---
const PIN_STUCK_T := 15.0       # s of pushing the stick without getting anywhere
var whoopsing := false
var safe_trail: Array = []      # a few older safe spots (the soft-lock fallback)
var _pin_t := 0.0
var _pin_at := Vector3.ZERO
var _whoops_t := -100.0
var _whoops_at := Vector3.INF
# --- signature acrobatics (crouch = C / R2) ---
const BACKFLIP_V := 16.0        # crouch + jump standing: highest single jump
const BACKFLIP_BACK := 4.0
const SIDEFLIP_V := 15.0        # reverse the stick while running + jump
const SIDEFLIP_FWD := 5.5
const SKID_WINDOW := 0.3
const LONG_V := 8.0             # run + crouch + jump: low and very far
const LONG_SPEED := 15.5
const LONG_MIN_SPEED := 4.5
const WALLKICK_V := 12.5        # touch a wall in the air, then jump
const WALLKICK_PUSH := 7.5
const WALLKICK_WINDOW := 0.2
const AIR_GRAB_DELAY := 0.15    # air wall grabs wait this long so a wall kick can win
const POUND_HANG := 0.22        # crouch in the air: flip, hang, slam
const POUND_V := 32.0
const POUND_RADIUS := 3.0
const DIVE_SPEED := 14.0        # attack in the air while moving: belly dive
const SLIDE_T := 0.75
var air_move := ""              # "" | backflip | sideflip | long | wallkick
var air_lock := 0.0             # no steering for this long after a flip / kick
var air_keep := 0.0             # horizontal speed the move carries through the air
var air_move_t := 0.0
var crouching := false
var crouch_in := false
var crouch_edge := false
var _crouch_prev := false
var skid_t := 0.0
var skid_dir := Vector3.FORWARD
var wall_kick_t := 0.0
var wall_kick_n := Vector3.BACK
var move_hits: Array = []
# --- spin attack (hold attack to charge, release to spin) ---
const SPIN_CHARGE := 0.75
const SPIN_TIME := 0.48
const SPIN_RADIUS := 2.7
var charge_t := 0.0
var charge_ready := false
var spin_hits: Array = []
var _charge_fx := 0.0
var pack: Node = null           # the water pack (waterpack.gd) when worn
var glider: Node = null         # hang glider (glider.gd): state "glide"
var pik: Node = null            # Pikpik Island's mode (pikpik_mode.gd) while she's on it


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.5
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)
	_build_model()
	last_safe = global_position
	Game.player = self


# ------------------------------------------------------------------ model

func _build_model() -> void:
	# Wren's look lives in char_models.gd (model agent); rig names unchanged
	var rig: Dictionary = preload("res://scripts/char_models.gd").wren(self)
	model = rig["model"]
	body_pivot = rig["body_pivot"]
	arm_l = rig["arm_l"]
	arm_r = rig["arm_r"]
	leg_l = rig["leg_l"]
	leg_r = rig["leg_r"]
	# sword in right hand
	sword = Node3D.new()
	sword.position = Vector3(0, -0.5, 0)
	arm_r.add_child(sword)
	Toon.box(sword, Vector3(0.08, 0.95, 0.15), Color("c49a63"), Vector3(0, -0.5, 0))
	Toon.box(sword, Vector3(0.32, 0.07, 0.1), Color("6b4423"), Vector3(0, -0.02, 0))
	sword.visible = false
	var trail = preload("res://scripts/fx.gd").Trail.new()
	trail.name = "SwordTrail"
	trail.a_node = sword
	trail.off_base = Vector3(0, -0.3, 0)
	trail.off_tip = Vector3(0, -1.0, 0)
	model.add_child(trail)
	# bow on back / in hand
	bow_back = Node3D.new()
	bow_back.position = Vector3(0, 0.15, -0.34)
	bow_back.rotation_degrees = Vector3(0, 0, 35)
	body_pivot.add_child(bow_back)
	_bow_mesh(bow_back)
	bow_back.visible = false
	bow_hand = Node3D.new()
	bow_hand.position = Vector3(0, -0.5, 0.05)
	bow_hand.rotation_degrees = Vector3(90, 0, 0)
	arm_l.add_child(bow_hand)
	_bow_mesh(bow_hand)
	bow_hand.visible = false


func _limb(parent: Node3D, pos: Vector3, sleeve: Color, skin: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	Toon.ball(pivot, 0.1, sleeve, Vector3(0, -0.02, 0))
	Toon.cyl(pivot, 0.088, 0.066, 0.36, sleeve, Vector3(0, -0.2, 0))
	Toon.cyl(pivot, 0.072, 0.068, 0.05, Color("f3e6c4"), Vector3(0, -0.38, 0), Vector3.ZERO, false)
	Toon.ball(pivot, 0.078, skin, Vector3(0, -0.45, 0), Vector3(0.9, 1.1, 0.9))
	return pivot


func _leg(parent: Node3D, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	Toon.cyl(pivot, 0.1, 0.075, 0.34, Color("e0c08a"), Vector3(0, -0.15, 0))
	Toon.cyl(pivot, 0.088, 0.092, 0.14, Color("6b4423"), Vector3(0, -0.34, 0))
	Toon.cyl(pivot, 0.098, 0.098, 0.04, Color("8a5a30"), Vector3(0, -0.27, 0), Vector3.ZERO, false)
	Toon.ball(pivot, 0.12, Color("6b4423"), Vector3(0, -0.42, 0.05), Vector3(0.85, 0.7, 1.4))
	return pivot


func _bow_mesh(parent: Node3D) -> void:
	for i in 5:
		var a := deg_to_rad(-60.0 + i * 30.0)
		var w := 0.05 if i == 2 else 0.04
		Toon.cyl(parent, w, w, 0.24, Color("7a4a24"), Vector3(sin(a) * 0.12 - 0.12, (i - 2) * 0.2, 0), Vector3(0, 0, -rad_to_deg(a) * 0.6), true, 8)
	Toon.cyl(parent, 0.055, 0.055, 0.12, Color("2aa198"), Vector3(-0.12, 0, 0), Vector3.ZERO, false, 8)
	Toon.box(parent, Vector3(0.015, 0.95, 0.015), Color("eeeeee"), Vector3(0.0, 0, 0), Vector3.ZERO, false)


# ------------------------------------------------------------------ main loop

func _physics_process(delta: float) -> void:
	anim_t += delta
	invuln = maxf(0.0, invuln - delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	combo_window = maxf(0.0, combo_window - delta)
	model.visible = invuln <= 0.0 or int(invuln * 16.0) % 2 == 0
	sword.visible = Game.has("sword") and not aiming
	bow_back.visible = Game.has("bow") and not aiming and not (pack != null and pack.worn)
	if pack == null and Game.has("spout"):
		pack = WaterPack.attach(self)
	bow_hand.visible = aiming

	if in_boat:
		_boat_tick(delta)
		return
	if riding != null:
		_ride_tick(delta)
		return
	if plane_ref != null:
		if is_instance_valid(plane_ref):
			_plane_tick(delta)
			return
		plane_ref = null
	if zip_ref != null:
		if is_instance_valid(zip_ref):
			zip_ref.call("drive_player", self, delta)
			return
		zip_ref = null
	if vehicle_ref != null:
		if is_instance_valid(vehicle_ref):
			vehicle_ref.call("drive_player", self, delta)
			return
		vehicle_ref = null
	if pik != null:
		pik.drive(self, delta)       # Pikpik Island: its own controls
		return

	var can := Game.can_act() and state != "cutscene"
	var input := Vector2.ZERO
	if can and not telescope:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw: float = Game.rig.yaw
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var drained := false

	climb_cd = maxf(0.0, climb_cd - delta)
	# --- swimming hysteresis ---
	if state == "climb" or state == "mantle":
		pass
	elif not swimming and global_position.y < _swim_y() - 0.15:
		swimming = true
		Sfx.play("splash")
		if state == "roll" or state == "attack":
			state = "normal"
	elif swimming and global_position.y > _swim_y() + 0.2:
		swimming = false

	# --- aim / telescope ---
	aiming = can and not swimming and not telescope and Game.has("bow") and Input.is_action_pressed("aim") and state == "normal"
	if telescope and can and (Game.pressed("cancel") or Game.pressed("interact")):
		toggle_telescope()
	iframe = maxf(0.0, iframe - delta)
	_update_lock(delta, can)
	crouch_in = can and not telescope and not aiming and lock_target == null and not swimming and InputMap.has_action("crouch") and Input.is_action_pressed("crouch")
	crouch_edge = crouch_in and not _crouch_prev
	_crouch_prev = crouch_in
	crouching = false               # _normal() sets it while she squats
	skid_t = maxf(0.0, skid_t - delta)
	wall_kick_t = maxf(0.0, wall_kick_t - delta)
	air_move_t += delta

	if swimming:
		drained = _swim(delta, dir)
	else:
		match state:
			"roll":
				drained = true
				_roll(delta)
			"dodge":
				drained = true
				_dodge(delta)
			"attack":
				_attack(delta, dir)
			"hurt":
				t_state += delta
				velocity.x = knock.x
				velocity.z = knock.z
				knock = knock.move_toward(Vector3.ZERO, 30.0 * delta)
				if t_state > 0.3:
					state = "normal"
			"cutscene":
				velocity.x = move_toward(velocity.x, 0, 40 * delta)
				velocity.z = move_toward(velocity.z, 0, 40 * delta)
			"climb":
				drained = _climb(delta, input, can)
			"mantle":
				drained = true
				_mantle(delta)
			"pound":
				_pound(delta)
			"pound_land":
				_pound_land(delta)
			"dive":
				_dive(delta, dir)
			"slide":
				_slide(delta, can)
			"spin":
				_spin(delta)
			"glide":
				if glider != null and is_instance_valid(glider):
					drained = glider.fly(delta, input, can)
				else:
					state = "normal"
			_:
				if glider != null and state == "normal":
					glider.air_deploy(can)
				if state != "glide":
					drained = _normal(delta, dir, can)
		_charge_tick(delta, can)
		if state != "climb" and state != "mantle" and state != "glide" and not (state == "pound" and t_state < POUND_HANG):
			velocity.y -= GRAVITY * delta
		if is_on_floor():
			if coyote < -0.25:
				Sfx.play("land", 0.08, -4.0)
				if coyote < -0.8:
					Game.rumble(0.5, 0.7, 0.18)
			if coyote <= 0.0:
				if velocity.y <= 0.5:
					# just landed: open the window for the next hop (the 3rd hop ends the chain)
					if jump_chain >= 1 and jump_chain < 3:
						chain_window = CHAIN_WINDOW
					else:
						jump_chain = 0
						chain_window = 0.0
				# else: this is the take-off frame of a jump; leave the chain alone
			else:
				chain_window = maxf(0.0, chain_window - delta)
				if chain_window <= 0.0:
					jump_chain = 0
			coyote = 0.12
		else:
			coyote -= delta

	if pack != null and is_instance_valid(pack) and pack.has_method("drive"):
		pack.drive(self, delta, can)
	var want_h := Vector3(velocity.x, 0, velocity.z)
	if state != "mantle":
		move_and_slide()
	# touched a wall mid-air while moving into it: open the wall-kick window
	if state == "normal" and not swimming and not is_on_floor() and is_on_wall() and want_h.length() > 2.0:
		var wn := get_wall_normal()
		if absf(wn.y) < 0.4 and want_h.normalized().dot(Vector3(wn.x, 0, wn.z).normalized()) < -0.3:
			wall_kick_t = WALLKICK_WINDOW
			wall_kick_n = Vector3(wn.x, 0, wn.z).normalized()
	if is_on_floor() or swimming or is_climbing or in_boat:
		if velocity.y <= 0.5 and air_move_t > 0.1:
			air_move = ""
	var stepped := false
	if not swimming and (state == "normal" or state == "roll" or state == "attack" or state == "dodge" or state == "slide") and is_on_wall() and want_h.length() > 1.0 and (is_on_floor() or coyote > 0.0 or velocity.y < 1.5):
		stepped = _step_up(want_h, delta)
	if not stepped and state == "normal" and can:
		_try_grab(dir, delta)
	is_climbing = state == "climb" or state == "mantle"
	_update_stamina(delta, drained)
	_track_safe(delta)
	_void_guard(delta)
	_animate(delta)
	_dodge_pose()
	_find_interact(can)
	if can and interact_target and not telescope and not is_climbing and Game.pressed("interact"):
		interact_target.interact()
	if can and not is_climbing and Game.pressed("item"):
		Game.use_item(Game.slot_item)


## Step / ledge forgiveness: if a small lip blocks her, hop her up onto it.
func _step_up(want: Vector3, delta: float) -> bool:
	var dirn := want.normalized()
	if get_wall_normal().dot(dirn) > -0.3:
		return false
	var t := global_transform
	var up := Vector3(0, STEP_H, 0)
	if test_move(t, up):
		return false
	t.origin += up
	var fwd := dirn * clampf(want.length() * delta * 2.0, 0.15, 0.35)
	if test_move(t, fwd):
		return false
	t.origin += fwd
	var col := KinematicCollision3D.new()
	if not test_move(t, -up - Vector3(0, 0.05, 0), col):
		return false
	if col.get_normal().y < 0.7:
		return false
	t.origin += col.get_travel()
	global_position = t.origin
	if velocity.y < 0.0:
		velocity.y = 0.0
	coyote = 0.12
	return true


# ------------------------------------------------------------------ climbing

## Can Wren climb this collider? Static world geometry only, and nothing
## under a node tagged meta "no_climb" (dungeon walls, doors, the Citadel).
func _climbable(c: Object) -> bool:
	if c == null or not is_instance_valid(c):
		return false
	var id := c.get_instance_id()
	if _climb_ok.has(id):
		return _climb_ok[id]
	var ok := false
	if c is StaticBody3D or c is CSGShape3D:
		ok = (c.collision_layer & 1) != 0
		var n: Node = c
		while ok and n != null:
			if n.has_meta("no_climb"):
				ok = false
			n = n.get_parent()
	if _climb_ok.size() > 4000:
		_climb_ok.clear()
	_climb_ok[id] = ok
	return ok


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


## Push into a steep wall (briefly on the ground, at once in the air) to grab it.
func _try_grab(dir: Vector3, delta: float) -> void:
	if climb_cd > 0.0 or aiming or telescope or lock_target or in_boat or riding != null or plane_ref != null or zip_ref != null or vehicle_ref != null:
		climb_push = 0.0
		return
	if Game.exhausted or Game.stamina < 4.0 or dir.length() < 0.3 or not is_on_wall():
		climb_push = 0.0
		return
	if not get_tree().get_nodes_in_group("held_bomb").is_empty():
		return
	var wn := Vector3.ZERO
	var col: Object = null
	for i in get_slide_collision_count():
		var k := get_slide_collision(i)
		var n := k.get_normal()
		if absf(n.y) < 0.6 and _climbable(k.get_collider()):
			wn = n
			col = k.get_collider()
			break
	if col == null:
		# pressed flat against the wall the slide reports only the floor:
		# probe straight ahead instead
		var fd := Vector3(dir.x, 0, dir.z).normalized()
		var gp0 := global_position
		var hit := _ray(gp0 + Vector3.UP * 0.9, gp0 + Vector3.UP * 0.9 + fd * 0.9)
		if hit and absf(hit.normal.y) < 0.6 and _climbable(hit.collider):
			wn = hit.normal
			col = hit.collider
	if col == null:
		climb_push = 0.0
		return
	var hn := Vector3(wn.x, 0, wn.z).normalized()
	if dir.normalized().dot(-hn) < 0.55:
		climb_push = 0.0
		return
	climb_push += delta
	if is_on_floor() and not swimming and climb_push < 0.16:
		return
	# in the air, wait a beat so a wall kick (jump) can come first
	if not is_on_floor() and not swimming and climb_push < AIR_GRAB_DELAY:
		return
	climb_push = 0.0
	climb_n = wn
	# low wall (top below the chest): vault onto it if there's room, never cling
	var gp := global_position
	if _ray(gp + Vector3.UP * 1.25 + hn * 0.2, gp + Vector3.UP * 1.25 - hn * 1.1).is_empty():
		_try_mantle(hn)
		return
	state = "climb"
	t_state = 0.0
	climb_lunge = 0.0
	swimming = false
	jump_chain = 0
	air_move = ""
	velocity = Vector3.ZERO
	model.rotation.y = atan2(-hn.x, -hn.z)
	Sfx.play("land", 0.08, -6.0)


func _release(push: float, up: float = 0.0) -> void:
	state = "normal"
	is_climbing = false
	climb_cd = 0.35
	climb_lunge = 0.0
	var hn := Vector3(climb_n.x, 0, climb_n.z).normalized()
	velocity = hn * push + Vector3(0, up, 0)
	coyote = 0.0


func _climb(delta: float, input: Vector2, can: bool) -> bool:
	t_state += delta
	var n := climb_n
	var hn := Vector3(n.x, 0, n.z).normalized()
	var upw := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	var right := (-hn).cross(Vector3.UP).normalized()
	var mv := Vector2(input.x, -input.y) if can else Vector2.ZERO
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-hn.x, -hn.z), 1.0 - exp(-14.0 * delta))
	# --- out of stamina: slip off
	if Game.stamina <= 0.0 or Game.exhausted:
		Game.exhausted = true
		_release(2.0)
		Game.hud.toast("Too tired to hold on!", 1.5)
		return true
	# --- let go / kick off
	if can and (Game.pressed("roll") or Game.pressed("cancel")):
		_release(2.5)
		return true
	if can and climb_lunge <= 0.0 and Game.pressed("jump"):
		if mv.y < -0.5:
			# hop backwards off the wall
			_release(6.0, 7.5)
			model.rotation.y = atan2(hn.x, hn.z)
			Sfx.play("jump")
			Game.stamina -= COST_JUMP
			return true
		var ld := right * mv.x + upw * maxf(mv.y, 0.0)
		if ld.length() < 0.3:
			ld = upw
		climb_lunge_v = ld.normalized() * 9.5
		climb_lunge = CLIMB_LUNGE_T
		Game.stamina -= COST_CLIMB_JUMP
		Sfx.play("jump", 0.05, -2.0)
	if climb_lunge > 0.0:
		climb_lunge -= delta
		velocity = climb_lunge_v - n * 1.5
		climb_ph += delta * 14.0
	else:
		velocity = (right * mv.x + upw * mv.y) * CLIMB_SPEED - n * 1.5
		climb_ph += delta * 7.0 * mv.length()
		Game.stamina -= (CLIMB_DRAIN * clampf(mv.length(), 0.0, 1.0) + CLIMB_HOLD) * delta
	# --- probe the wall at chest and feet height
	var gp := global_position
	var chest := _ray(gp + Vector3.UP * 1.25 + hn * 0.2, gp + Vector3.UP * 1.25 - hn * 1.1)
	if chest and _climbable(chest.collider):
		var cn: Vector3 = chest.normal
		if cn.y > 0.72:
			_try_mantle(hn)
			return true
		if cn.y > -0.45:
			climb_n = climb_n.slerp(cn, 1.0 - exp(-12.0 * delta)).normalized()
	elif chest:
		# something we may not climb (a door, a dungeon wall): let go
		_release(1.5)
		return true
	else:
		# outside corner: look around it in the direction of travel and follow
		if absf(mv.x) > 0.2:
			var side := right * signf(mv.x)
			var o := gp + Vector3.UP * 1.25 - hn * 0.75 + side * 0.7
			var h2 := _ray(o, o - side * 1.5)
			if h2 and absf(h2.normal.y) < 0.6 and _climbable(h2.collider):
				climb_n = h2.normal
				return true
		var feet := _ray(gp + Vector3.UP * 0.3 + hn * 0.2, gp + Vector3.UP * 0.3 - hn * 1.1)
		if feet:
			if not _try_mantle(hn):
				# no room on top: hang at the lip
				if velocity.y > 0.0:
					velocity.y = 0.0
		else:
			_release(1.0)
			return true
	# inside corner: sliding sideways into another steep face turns onto it
	if absf(mv.x) > 0.2:
		for i in get_slide_collision_count():
			var k := get_slide_collision(i)
			var kn := k.get_normal()
			if absf(kn.y) < 0.6 and kn.dot(climb_n) < 0.8 and kn.dot(right * signf(mv.x)) < -0.3 and _climbable(k.get_collider()):
				climb_n = climb_n.slerp(kn, 1.0 - exp(-10.0 * delta)).normalized()
				break
	# --- down into water / onto the ground
	if gp.y < SWIM_Y - 0.1:
		_release(0.5)
		return true
	if is_on_floor() and mv.y < -0.2 and t_state > 0.2:
		_release(0.6)
		return true
	return true


## Pull up over the lip of a ledge (top of a climb or a caught jump).
func _try_mantle(hn: Vector3) -> bool:
	var gp := global_position
	for reach in [0.7, 1.05, 1.35]:
		var top: Vector3 = gp - hn * float(reach) + Vector3.UP * 2.45
		var hit := _ray(top, top - Vector3.UP * 2.75)
		if hit.is_empty() or hit.normal.y < 0.7:
			continue
		var to: Vector3 = hit.position + Vector3.UP * 0.05
		if to.y < gp.y - 0.4 or to.y > gp.y + 2.2:
			continue
		if test_move(Transform3D(global_basis, to), Vector3.UP * 0.5):
			continue
		mantle_from = gp
		mantle_to = to
		state = "mantle"
		t_state = 0.0
		velocity = Vector3.ZERO
		Sfx.play("jump", 0.05, -5.0)
		return true
	return false


func _mantle(delta: float) -> void:
	t_state += delta
	var k := clampf(t_state / MANTLE_T, 0.0, 1.0)
	var lift := mantle_to.y + 0.15
	var p := mantle_from
	if k < 0.6:
		var a := k / 0.6
		p.y = lerpf(mantle_from.y, lift, 1.0 - pow(1.0 - a, 2.0))
	else:
		var b := (k - 0.6) / 0.4
		p = Vector3(lerpf(mantle_from.x, mantle_to.x, b), lerpf(lift, mantle_to.y, b), lerpf(mantle_from.z, mantle_to.z, b))
	global_position = p
	velocity = Vector3.ZERO
	if k >= 1.0:
		state = "normal"
		is_climbing = false
		climb_cd = 0.25
		coyote = 0.12


## Soft-lock guard: fell out of the world, or fell for far too long.
func _void_guard(delta: float) -> void:
	# counts only real falling, so hovering / gliding moves never trip it
	if is_on_floor() or swimming or is_climbing or state == "cutscene" or state == "glide" or velocity.y > -6.0:
		air_time = 0.0
	else:
		air_time += delta
	# wedged inside geometry: a slimmed capsule still overlapping the world
	stuck_check -= delta
	if stuck_check <= 0.0 and state != "cutscene" and not is_climbing:
		stuck_check = 0.5
		var q := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.2
		cap.height = 1.0
		q.shape = cap
		q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.85, 0))
		q.collision_mask = 1
		q.exclude = [get_rid()]
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			stuck_t = 0.0
		else:
			stuck_t += 0.5
	if stuck_t >= 3.0:
		stuck_t = 0.0
		air_time = 99.0
	if whoopsing:
		air_time = 0.0
		return
	if global_position.y < -30.0 or air_time > 9.0 or not global_position.is_finite():
		air_time = 0.0
		if not last_safe.is_finite():
			last_safe = Vector3(0, 5, 0)
		if global_position.is_finite() and not Game.in_dungeon():
			whoops()   # gentle overworld: the cute poof back to safety
			return
		Game.hud.toast("Whoops! Back to solid ground.", 2.0)
		respawn()
		return
	# gentle overworld: pushing the stick for ages without getting anywhere
	# (wedged in a nook, down a pit with no way out) -> Whoops, to an older spot
	var pushing := Game.can_act() and state == "normal" and not swimming and Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.5
	if pushing and global_position.distance_to(_pin_at) < 2.0:
		_pin_t += delta
	else:
		_pin_t = 0.0
		_pin_at = global_position
	if _pin_t > PIN_STUCK_T:
		_pin_t = 0.0
		if not Game.in_dungeon():
			whoops(true)


## Gentle overworld (gentle agent): a quick poof + fade back to her LAST SAFE
## STEP (where she last stood on solid ground), a "Whoops!" pop, and no health
## lost. `older`: skip the newest safe step (it may be the trap itself).
func whoops(older: bool = false) -> void:
	if whoopsing or in_boat:
		return
	whoopsing = true
	air_time = 0.0
	stuck_t = 0.0
	velocity = Vector3.ZERO
	var Fx = preload("res://scripts/fx.gd")
	Game.lock()
	Sfx.play("blip", 0.05, -2.0)
	if global_position.is_finite():
		Fx.dust(global_position + Vector3(0, 0.7, 0), 8, Color("fffaf0"), 0.55)
	if Game.hud:
		await Game.hud.fade(1.0, 0.25)
	if not is_inside_tree():
		Game.unlock()
		whoopsing = false
		return
	# the same spot twice in a row (or a stuck push): it's a trap, go further back
	var now: float = Time.get_ticks_msec() / 1000.0
	if not older and now - _whoops_t < 12.0 and last_safe.distance_to(_whoops_at) < 2.5:
		older = true
	var to := last_safe if last_safe.is_finite() else Vector3(0, 5, 0)
	if older:
		to = _older_safe(to)
	last_safe = to
	respawn()
	_whoops_t = now
	_whoops_at = last_safe
	invuln = maxf(invuln, 1.0)
	Game.rig.snap()
	if Game.hud:
		await Game.hud.fade(0.0, 0.3)
	Fx.dust(global_position + Vector3(0, 0.7, 0), 8, Color("fffaf0"), 0.55)
	Game.unlock()
	Game.hud.toast("Whoops!", 1.6)
	whoopsing = false


## The newest remembered safe spot at least 4 m away from `from`.
func _older_safe(from: Vector3) -> Vector3:
	for i in range(safe_trail.size() - 1, -1, -1):
		var v: Vector3 = safe_trail[i]
		if v.distance_to(from) > 4.0 and v.distance_to(from) < 60.0 and v.distance_to(global_position) > 4.0:
			return v
	return from


# ------------------------------------------------------------------ lock-on

func lock_point(n: Node3D) -> Vector3:
	var h := 1.4
	if "lock_height" in n:
		h = float(n.lock_height)
	elif n is Area3D:
		h = 0.2
	return n.global_position + Vector3(0, h, 0)


func _valid_target(n) -> bool:
	return n != null and is_instance_valid(n) and n.is_inside_tree() and not n.is_queued_for_deletion() and n.is_visible_in_tree()


func _pick_target(exclude: Node3D) -> Node3D:
	var cam: Camera3D = Game.rig.cam
	var cf := -cam.global_basis.z
	cf.y = 0
	cf = cf.normalized()
	var best: Node3D = null
	var bs := 1e9
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == exclude or not (e is Node3D) or not _valid_target(e):
			continue
		var to: Vector3 = e.global_position - global_position
		var d := to.length()
		if d > LOCK_RANGE:
			continue
		var flat := Vector3(to.x, 0, to.z)
		var ang := 0.0 if flat.length() < 0.1 else acos(clampf(cf.dot(flat.normalized()), -1.0, 1.0))
		if ang > deg_to_rad(100.0) and d > 7.0:
			continue
		var s := d + ang * 9.0
		if s < bs:
			bs = s
			best = e
	return best


func _update_lock(delta: float, can: bool) -> void:
	if lock_target and not _valid_target(lock_target) and not swimming and not telescope and not in_boat:
		# target down: hop straight to the next one nearby (Zelda-style)
		var nxt := _pick_target(lock_target)
		lock_target = nxt if nxt != null and nxt.global_position.distance_to(global_position) < LOCK_RANGE * 0.75 else null
	if lock_target and (not _valid_target(lock_target) or swimming or telescope or in_boat or lock_target.global_position.distance_to(global_position) > LOCK_BREAK):
		lock_target = null
	if lock_target and can and not telescope and (Input.is_action_just_pressed("cam_left") or Input.is_action_just_pressed("cam_right")):
		_cycle_lock(1.0 if Input.is_action_just_pressed("cam_right") else -1.0)
	lock_scan -= delta
	if lock_scan <= 0.0:
		lock_scan = 0.15
		lock_candidate = null if lock_target else _pick_target(null)
	if not can or telescope:
		return
	if Game.pressed("lock_on"):
		if lock_target:
			lock_target = null
			Sfx.play("menu", 0.0, -4.0)
		else:
			var t := _pick_target(null)
			if t and not in_boat and not swimming:
				lock_target = t
				lock_candidate = null
				Sfx.play("menu", 0.0, 2.0)
			else:
				Game.rig.recenter()


## Flick the camera stick (or tap an arrow key) while locked on: switch to
## the next enemy on that side.
func _cycle_lock(side: float) -> void:
	var cam: Camera3D = Game.rig.cam
	var right := cam.global_basis.x
	right.y = 0
	right = right.normalized()
	var cur := lock_target.global_position
	var best: Node3D = null
	var bs := 1e9
	var wrap: Node3D = null
	var ws := -1e9
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == lock_target or not (e is Node3D) or not _valid_target(e):
			continue
		if e.global_position.distance_to(global_position) > LOCK_RANGE:
			continue
		var s: float = (e.global_position - cur).dot(right) * side
		if s > 0.0 and s < bs:
			bs = s
			best = e
		if -s > ws:
			ws = -s
			wrap = e
	var pick: Node3D = best if best != null else wrap
	if pick != null:
		lock_target = pick
		Sfx.play("menu", 0.0, 4.0)


func _start_dodge(dir: Vector3) -> void:
	var to := lock_target.global_position - global_position
	to.y = 0
	var f := to.normalized() if to.length() > 0.1 else _facing()
	var right := f.cross(Vector3.UP)
	var fa := dir.dot(f)
	var sa := dir.dot(right)
	state = "dodge"
	t_state = 0.0
	iframe = 0.25
	if dir.length() < 0.1 or fa < -0.5:
		dodge_kind = "backflip"
		roll_dir = -f
		velocity.y = 7.0
		Sfx.play("jump", 0.05, -2.0)
	elif absf(sa) >= absf(fa):
		dodge_kind = "side"
		roll_dir = (right * signf(sa)).normalized()
		velocity.y = 4.5
		Sfx.play("roll", 0.05)
	else:
		# forward while locked: a normal roll at the target
		state = "roll"
		dodge_kind = ""
		rolled_hits.clear()
		roll_dir = f
		model.rotation.y = atan2(f.x, f.z)
		Sfx.play("roll")


func _dodge(delta: float) -> void:
	t_state += delta
	var spd := (9.0 if dodge_kind == "backflip" else 11.0) * (1.0 - 0.5 * t_state / DODGE_TIME)
	velocity.x = roll_dir.x * spd
	velocity.z = roll_dir.z * spd
	if lock_target and _valid_target(lock_target):
		var to := lock_target.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-20.0 * delta))
	if (t_state >= DODGE_TIME and is_on_floor()) or t_state > 1.0:
		state = "normal"
		dodge_kind = ""


func _dodge_pose() -> void:
	if state != "dodge":
		if _tilted:
			_tilted = false
			body_pivot.rotation.z = 0.0
		return
	_tilted = true
	if dodge_kind == "backflip":
		body_pivot.rotation.x = -clampf(t_state / (DODGE_TIME * 0.95), 0.0, 1.0) * TAU
	elif dodge_kind == "side":
		var right := Vector3(cos(model.rotation.y), 0, -sin(model.rotation.y))
		body_pivot.rotation.z = -signf(roll_dir.dot(right)) * sin(clampf(t_state / DODGE_TIME, 0.0, 1.0) * PI) * 0.5


func _normal(delta: float, dir: Vector3, can: bool) -> bool:
	var drained := false
	var speed := WALK
	if aiming:
		speed = AIM_SPEED
		model.rotation.y = lerp_angle(model.rotation.y, Game.rig.yaw + PI, 1.0 - exp(-20.0 * delta))
		if fire_cd <= 0.0 and (Game.pressed("fire") or Game.pressed("attack")):
			shoot()
	elif lock_target:
		speed = WALK * 0.9
		var to := lock_target.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-16.0 * delta))
		if can and Game.has("bow") and fire_cd <= 0.0 and Game.pressed("fire"):
			shoot()
	elif can and dir.length() > 0.1 and Input.is_action_pressed("sprint") and not _spout_firing() and not Game.exhausted and Game.stamina > 0.0:
		speed = SPRINT
		Game.stamina -= DRAIN_SPRINT * delta
		drained = true
	if charge_t > 0.3:
		speed = minf(speed, WALK * 0.55)
	var target := dir * speed
	var accel := 60.0 if is_on_floor() else 22.0
	var hv0 := Vector2(velocity.x, velocity.z).length()
	var on_ground := is_on_floor()
	crouching = crouch_in and on_ground
	if crouching:
		# crouch: stop (a run slides to a halt, so a long jump can follow)
		target = Vector3.ZERO
		accel = 14.0
	elif on_ground and dir.length() > 0.5 and hv0 > 5.0 and not lock_target and not aiming:
		# yanked the stick against a run: a skid, ready for a side somersault
		if dir.normalized().dot(Vector3(velocity.x, 0, velocity.z) / hv0) < -0.5:
			skid_t = SKID_WINDOW
			skid_dir = dir.normalized()
	var steer := true
	if air_move != "" and not on_ground:
		air_lock -= delta
		if air_lock > 0.0 or dir.length() < 0.1:
			steer = false
		else:
			target = dir * maxf(speed, air_keep)
			accel = 10.0 if air_move == "long" else 16.0
	if steer:
		velocity.x = move_toward(velocity.x, target.x, accel * delta)
		velocity.z = move_toward(velocity.z, target.z, accel * delta)
	if dir.length() > 0.1 and not aiming and not lock_target and not crouching and (air_move == "" or air_lock <= 0.0):
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-14.0 * delta))
	if not can:
		return drained
	# --- air moves: wall kick, ground pound, dive
	if not on_ground and coyote <= 0.0 and not aiming:
		if wall_kick_t > 0.0 and Game.stamina >= COST_JUMP and Game.pressed("jump", 0.18):
			_wall_kick()
			return true
		if crouch_edge or Game.pressed("roll"):
			_start_pound()
			return true
		var hva := Vector2(velocity.x, velocity.z).length()
		if Game.peek("attack") and hva > 3.0 and (air_move == "long" or not Game.has("sword") or (absf(velocity.y) < 4.5 and air_move == "")):
			Game.pressed("attack")
			_start_dive(dir)
			return drained
	# jump: buffered press + coyote time
	if coyote > 0.0 and Game.stamina >= COST_JUMP and not Game.exhausted and Game.peek("jump") and (crouching or skid_t > 0.0) and not lock_target:
		Game.pressed("jump")
		Game.stamina -= COST_JUMP
		coyote = 0.0
		if crouching and hv0 >= LONG_MIN_SPEED:
			_special_jump("long")
		elif crouching:
			_special_jump("backflip")
		else:
			_special_jump("sideflip")
		return true
	if coyote > 0.0 and Game.stamina >= COST_JUMP and not Game.exhausted and Game.pressed("jump"):
		var hvel := Vector2(velocity.x, velocity.z).length()
		air_move = ""
		if chain_window > 0.0 and jump_chain >= 1 and jump_chain < 3 and hvel > CHAIN_MIN_SPEED and not lock_target:
			jump_chain += 1
		else:
			jump_chain = 1
		chain_window = 0.0
		velocity.y = CHAIN_JUMP_V[jump_chain - 1]
		Sfx.play("jump")
		move_performed.emit("jump%d" % jump_chain)
		if jump_chain == 3:
			flip_t = 0.0
			Game.rumble(0.4, 0.5, 0.15)
			Sfx.play("roll")
			preload("res://scripts/fx.gd").dust(global_position, 7, Color("efe3c8"), 0.4)
		elif jump_chain == 2:
			preload("res://scripts/fx.gd").dust(global_position, 3, Color("efe3c8"), 0.3)
		Game.stamina -= COST_JUMP
		drained = true
		coyote = 0.0
	if is_on_floor() and not aiming and lock_target and Game.peek("roll"):
		if Game.stamina >= COST_ROLL and not Game.exhausted:
			Game.pressed("roll")
			Game.stamina -= COST_ROLL
			drained = true
			_start_dodge(dir)
	elif is_on_floor() and not aiming and Game.pressed("roll"):
		if Game.stamina >= COST_ROLL and not Game.exhausted:
			Game.stamina -= COST_ROLL
			drained = true
			state = "roll"
			Sfx.play("roll")
			t_state = 0.0
			rolled_hits.clear()
			roll_dir = dir.normalized() if dir.length() > 0.1 else _facing()
			model.rotation.y = atan2(roll_dir.x, roll_dir.z)
			invuln = maxf(invuln, 0.0)
	if Game.has("sword") and not aiming and Game.pressed("attack"):
		_start_attack(dir)
	return drained


# ------------------------------------------------------------------ acrobatics

func _move_sfx(id: String, fallback: String, pitch: float = 0.0) -> void:
	if Sfx.has_method(id):
		Sfx.call(id)
	else:
		Sfx.play(fallback, 0.05, pitch)


## Backflip / side somersault / long jump: launched from the ground.
func _special_jump(kind: String) -> void:
	var FxS = preload("res://scripts/fx.gd")
	jump_chain = 0
	chain_window = 0.0
	skid_t = 0.0
	air_move = kind
	air_move_t = 0.0
	var f := _facing()
	match kind:
		"backflip":
			velocity = -f * BACKFLIP_BACK + Vector3.UP * BACKFLIP_V
			air_keep = BACKFLIP_BACK
			air_lock = 0.35
			Game.rumble(0.3, 0.4, 0.12)
			FxS.dust(global_position, 6, Color("efe3c8"), 0.35)
			_move_sfx("backflip", "jump", 2.0)
		"sideflip":
			model.rotation.y = atan2(skid_dir.x, skid_dir.z)
			velocity = skid_dir * SIDEFLIP_FWD + Vector3.UP * SIDEFLIP_V
			air_keep = SIDEFLIP_FWD
			air_lock = 0.25
			FxS.dust(global_position, 6, Color("efe3c8"), 0.35)
			Game.rumble(0.3, 0.4, 0.12)
			_move_sfx("sideflip", "jump", 1.0)
		"long":
			var hd := Vector3(velocity.x, 0, velocity.z)
			var d := hd.normalized() if hd.length() > 0.5 else f
			var spd := maxf(LONG_SPEED, hd.length())
			model.rotation.y = atan2(d.x, d.z)
			velocity = d * spd + Vector3.UP * LONG_V
			air_keep = spd
			air_lock = 0.0
			FxS.dust(global_position, 5, Color("efe3c8"), 0.3)
			_move_sfx("long_jump", "jump", -1.0)
	Sfx.play("roll", 0.05, -6.0)
	move_performed.emit("long_jump" if kind == "long" else kind)


func _wall_kick() -> void:
	var FxS = preload("res://scripts/fx.gd")
	Game.stamina -= COST_JUMP
	wall_kick_t = 0.0
	climb_push = 0.0
	climb_cd = 0.3
	jump_chain = 0
	air_move = "wallkick"
	air_move_t = 0.0
	air_keep = WALLKICK_PUSH
	air_lock = 0.22
	velocity = wall_kick_n * WALLKICK_PUSH + Vector3.UP * WALLKICK_V
	model.rotation.y = atan2(wall_kick_n.x, wall_kick_n.z)
	FxS.dust(global_position + Vector3.UP * 0.8 - wall_kick_n * 0.35, 4, Color("efe3c8"), 0.3)
	Game.rumble(0.35, 0.3, 0.1)
	_move_sfx("wall_kick", "jump", 3.0)
	move_performed.emit("wall_kick")


func _start_pound() -> void:
	state = "pound"
	t_state = 0.0
	air_move = ""
	jump_chain = 0
	velocity = Vector3.ZERO
	_move_sfx("pound_spin", "roll", 2.0)
	move_performed.emit("ground_pound")


func _pound(delta: float) -> void:
	t_state += delta
	if t_state < POUND_HANG:
		velocity = Vector3.ZERO
		return
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = -POUND_V
	if is_on_floor():
		_pound_impact()
	elif t_state > 4.0:
		state = "normal"


func _pound_impact() -> void:
	var FxS = preload("res://scripts/fx.gd")
	state = "pound_land"
	t_state = 0.0
	velocity = Vector3.ZERO
	coyote = 0.12
	model.set_meta("sq", -0.4)
	var gp := global_position
	FxS.dust(gp, 12, Color("efe3c8"), 0.5)
	FxS.impact(gp + Vector3.UP * 0.2, Color(1, 1, 0.9), 1.3)
	Game.rumble(0.8, 0.9, 0.22)
	FxS.hitstop(0.06)
	if Game.rig != null and is_instance_valid(Game.rig) and Game.rig.cam != null:
		FxS._shake(Game.rig.cam, 0.18, 0.25)
	_move_sfx("ground_pound", "land", -6.0)
	# a cracked rock / floor right under her feet gives way like a bomb hit it
	var under := _ray(gp + Vector3.UP * 0.3, gp - Vector3.UP * 0.6)
	var cracked: Object = null
	if under and under.collider != null and under.collider.has_method("on_hit") and under.collider.get("broken") == false:
		cracked = under.collider
		cracked.on_hit(1, gp, "bomb")
	# shockwave: stuns / bonks enemies and breaks pots and crates nearby
	for c in _overlap(gp + Vector3.UP * 0.5, POUND_RADIUS):
		if c.has_method("on_hit") and c != self and c != cracked:
			c.on_hit(1, gp, "pound")


func _pound_land(delta: float) -> void:
	t_state += delta
	velocity.x = 0.0
	velocity.z = 0.0
	if t_state > 0.3:
		state = "normal"


func _start_dive(dir: Vector3) -> void:
	state = "dive"
	t_state = 0.0
	move_hits.clear()
	jump_chain = 0
	var hd := Vector3(velocity.x, 0, velocity.z)
	var d := dir.normalized() if dir.length() > 0.3 else (hd.normalized() if hd.length() > 0.5 else _facing())
	var spd := clampf(hd.length() + 4.0, 10.0, DIVE_SPEED + 3.0)
	if air_move != "long":
		spd = minf(spd, DIVE_SPEED)
	air_move = ""
	model.rotation.y = atan2(d.x, d.z)
	velocity = d * spd + Vector3.UP * maxf(velocity.y * 0.4, 3.5)
	_move_sfx("dive", "roll", -2.0)
	move_performed.emit("dive")


func _move_hits() -> void:
	for c in _overlap(global_position + _facing() * 0.8 + Vector3(0, 0.4, 0), 0.8):
		if c not in move_hits and c.has_method("on_hit") and c != self:
			move_hits.append(c)
			c.on_hit(1, global_position, "dive" if "takes_dive" in c else "roll")


func _dive(delta: float, dir: Vector3) -> void:
	t_state += delta
	var hd := Vector3(velocity.x, 0, velocity.z)
	if dir.length() > 0.3 and hd.length() > 0.5:
		# a little steering through the air
		var nd := hd.normalized().slerp(dir.normalized(), clampf(2.5 * delta, 0.0, 1.0))
		hd = nd * hd.length()
		velocity.x = hd.x
		velocity.z = hd.z
		model.rotation.y = atan2(nd.x, nd.z)
	_move_hits()
	if is_on_floor() and t_state > 0.05:
		state = "slide"
		t_state = 0.0
		preload("res://scripts/fx.gd").dust(global_position, 6, Color("efe3c8"), 0.35)
		Sfx.play("land", 0.08, -4.0)
	elif is_on_wall() and t_state > 0.05 and hd.length() < 2.0:
		# bonk
		state = "normal"
		velocity = -_facing() * 3.0 + Vector3.UP * 2.0
		Sfx.play("land", 0.05, -2.0)
	elif t_state > 3.0:
		state = "normal"


## Belly slide after a dive. Jump to roll back up onto your feet.
func _slide(delta: float, can: bool) -> void:
	t_state += delta
	var hd := Vector3(velocity.x, 0, velocity.z)
	hd = hd.move_toward(Vector3.ZERO, 13.0 * delta)
	velocity.x = hd.x
	velocity.z = hd.z
	_move_hits()
	if not is_on_floor() and coyote <= 0.0:
		state = "dive"
		t_state = 0.1
		return
	if can and t_state > 0.1 and Game.stamina >= COST_JUMP and Game.pressed("jump"):
		state = "normal"
		Game.stamina -= COST_JUMP
		velocity.y = 8.0
		coyote = 0.0
		Sfx.play("jump")
		return
	if t_state >= SLIDE_T and hd.length() < 3.0:
		state = "normal"


## R1 is both sprint and Spout's fire button: while Spout is worn, R1 fires
## (sprint stays on Shift and L3).
func _spout_firing() -> bool:
	return pack != null and pack.worn and InputMap.has_action("spout") and Input.is_action_pressed("spout")


## True while Wren sits aboard the boat (Old Rudder).
func is_aboard() -> bool:
	return in_boat


## Swim depth that rides the ocean swell (ocean.gd; flat near shore).
func _swim_y() -> float:
	return SWIM_Y + OceanSwell.height_at(global_position.x, global_position.z) - Game.WATER_Y


func _swim(delta: float, dir: Vector3) -> bool:
	aiming = false
	state = "normal"
	# Swimming is free (no stamina). Hold sprint for a front crawl at 2x speed.
	swim_crawl = dir.length() > 0.1 and Input.is_action_pressed("sprint") and not _spout_firing()
	var target := dir * SWIM_SPEED * (2.0 if swim_crawl else 1.0)
	velocity.x = move_toward(velocity.x, target.x, 20.0 * delta)
	velocity.z = move_toward(velocity.z, target.z, 20.0 * delta)
	velocity.y = (_swim_y() - global_position.y) * 6.0
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-8.0 * delta))
	return false


func _drown() -> void:
	if not Game.in_dungeon():
		Game.stamina = Game.max_stamina
		whoops()   # gentle overworld: no drowning damage, just a Whoops back to her last safe step
		return
	drowning = true
	Game.lock()
	Game.hud.toast("Too tired to swim!")
	await Game.hud.fade(1.0, 0.5)
	Game.unlock()
	invuln = 0.0
	Game.damage(2)
	respawn()
	Game.stamina = Game.max_stamina
	await Game.hud.fade(0.0, 0.5)
	drowning = false


func _roll(delta: float) -> void:
	t_state += delta
	var k := 1.0 - (t_state / ROLL_TIME) * 0.5
	velocity.x = roll_dir.x * ROLL_SPEED * k
	velocity.z = roll_dir.z * ROLL_SPEED * k
	for c in _overlap(global_position + roll_dir * 0.7 + Vector3(0, 0.6, 0), 0.8):
		if c not in rolled_hits and c.has_method("on_hit"):
			rolled_hits.append(c)
			c.on_hit(1, global_position, "roll")
	if t_state >= ROLL_TIME:
		state = "normal"


func _start_attack(dir: Vector3) -> void:
	combo = (combo + 1) % 3 if combo_window > 0.0 else 0
	state = "attack"
	Sfx.play("swing", 0.1)
	t_state = 0.0
	hit_done = false
	if lock_target and _valid_target(lock_target):
		var lt := lock_target.global_position - global_position
		model.rotation.y = atan2(lt.x, lt.z)
	elif dir.length() > 0.1:
		model.rotation.y = atan2(dir.x, dir.z)
	else:
		var tgt := _nearest_enemy(5.0)
		if tgt:
			var d: Vector3 = tgt.global_position - global_position
			model.rotation.y = atan2(d.x, d.z)


func _attack(delta: float, dir: Vector3) -> void:
	t_state += delta
	var dur := 0.38 if combo == 2 else 0.28
	var lunge := 6.0 if t_state < 0.1 else 0.0
	var f := _facing()
	velocity.x = f.x * lunge
	velocity.z = f.z * lunge
	if not hit_done and t_state >= 0.08:
		hit_done = true
		var dmg := 2 if combo == 2 else 1
		var struck := false
		for c in _overlap(global_position + f * 1.2 + Vector3(0, 0.9, 0), 1.45 if combo == 2 else 1.25):
			if c.has_method("on_hit"):
				c.on_hit(dmg, global_position, "sword")
				Game.rumble(0.45, 0.6 if combo == 2 else 0.3, 0.12 if combo == 2 else 0.08)
				if c.is_in_group("enemy"):
					struck = true
		if struck:
			# a beat of hit-stop sells the impact (longer on the combo finisher)
			preload("res://scripts/fx.gd").hitstop(0.075 if combo == 2 else 0.045)
		if combo == 2 and Game.rig != null and is_instance_valid(Game.rig) and Game.rig.cam != null:
			preload("res://scripts/fx.gd")._shake(Game.rig.cam, 0.08, 0.15)
	if t_state >= dur:
		state = "normal"
		combo_window = 0.35
	# combo input is buffered from early in the swing
	if t_state > dur * 0.6 and combo < 2 and Game.pressed("attack", 0.4):
		_start_attack(dir)


func _charge_tick(delta: float, can: bool) -> void:
	var holding := can and Game.has("sword") and not aiming and not swimming and riding == null and (state == "normal" or state == "attack") and Input.is_action_pressed("attack") and is_on_floor()
	if holding:
		charge_t += delta
		if charge_t >= SPIN_CHARGE and not charge_ready:
			charge_ready = true
			Sfx.play("blip", 0.0, 4.0)
			Game.rumble(0.2, 0.0, 0.08)
		if charge_ready:
			_charge_fx -= delta
			if _charge_fx <= 0.0:
				_charge_fx = 0.12
				preload("res://scripts/fx.gd").sparks(global_position + _facing() * 0.9 + Vector3(0, 1.0, 0), Color("bfe9ff"), 2)
		return
	if charge_ready and can and (state == "normal" or state == "attack"):
		_start_spin()
	charge_t = 0.0
	charge_ready = false


func _start_spin() -> void:
	charge_t = 0.0
	charge_ready = false
	state = "spin"
	t_state = 0.0
	spin_hits.clear()
	combo = 0
	combo_window = 0.0
	Sfx.play("swing", 0.05, -3.0)
	Sfx.play("roll", 0.05, 3.0)
	Game.rumble(0.5, 0.5, 0.2)
	move_performed.emit("spin")


## Spin attack: a full 360 sweep that hits everything around her for 2.
func _spin(delta: float) -> void:
	t_state += delta
	velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
	model.rotation.y += delta * TAU / SPIN_TIME * 1.15
	if t_state >= 0.06:
		var struck := false
		for c in _overlap(global_position + Vector3(0, 0.9, 0), SPIN_RADIUS):
			if c not in spin_hits and c.has_method("on_hit") and c != self:
				spin_hits.append(c)
				c.on_hit(2, global_position, "sword")
				if c.is_in_group("enemy"):
					struck = true
		if struck:
			Game.rumble(0.6, 0.7, 0.15)
			preload("res://scripts/fx.gd").hitstop(0.05)
	if t_state >= SPIN_TIME:
		state = "normal"


func shoot() -> void:
	if Game.arrows <= 0:
		Game.hud.toast("Out of arrows! Break pots and crates to find more.")
		fire_cd = 0.5
		return
	Game.add_arrows(-1)
	Sfx.play("arrow")
	fire_cd = 0.35
	var cam: Camera3D = Game.rig.cam
	var center := cam.get_viewport().get_visible_rect().size * 0.5
	var from := cam.project_ray_origin(center)
	var d := cam.project_ray_normal(center)
	var q := PhysicsRayQueryParameters3D.create(from, from + d * 300.0, 1 | 4)
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var target: Vector3 = hit.position if hit else from + d * 300.0
	if lock_target and not aiming and _valid_target(lock_target):
		target = lock_point(lock_target)
	var spawn := global_position + Vector3(0, 1.35, 0) + _facing() * 0.6
	var a := Arrow.new()
	Game.main.add_child(a)
	a.launch(spawn, (target - spawn).normalized() * 58.0, [get_rid()])


func _overlap(pos: Vector3, radius: float) -> Array:
	var sh := SphereShape3D.new()
	sh.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), pos)
	q.collision_mask = 1 | 4 | 8
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var out: Array = []
	for r in get_world_3d().direct_space_state.intersect_shape(q, 24):
		if r.collider and r.collider not in out:
			out.append(r.collider)
	return out


func _nearest_enemy(r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: float = e.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = e
	return best


func _facing() -> Vector3:
	return Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))


# ------------------------------------------------------------------ stamina / safety

func _update_stamina(delta: float, drained: bool) -> void:
	if drained:
		regen_delay = 0.7
	else:
		regen_delay -= delta
		if regen_delay <= 0.0:
			Game.stamina = minf(Game.max_stamina, Game.stamina + REGEN * delta)
	Game.stamina = maxf(Game.stamina, 0.0)
	if Game.stamina <= 0.0:
		Game.exhausted = true
	elif Game.exhausted and Game.stamina >= 40.0:
		Game.exhausted = false


func _track_safe(delta: float) -> void:
	if is_on_floor() and not swimming and global_position.y > 0.6 and state == "normal":
		safe_timer += delta
		if safe_timer > 0.5:
			safe_timer = 0.0
			last_safe = global_position
			if safe_trail.is_empty() or (safe_trail.back() as Vector3).distance_to(last_safe) > 4.0:
				safe_trail.append(last_safe)
				if safe_trail.size() > 6:
					safe_trail.pop_front()


func respawn() -> void:
	if riding != null and is_instance_valid(riding):
		riding.global_position = last_safe + Vector3(0, 0.3, 0)
		riding.velocity = Vector3.ZERO
		set_meta("ride_pos", riding.seat_point())
	global_position = last_safe + Vector3(0, 0.3, 0)
	lock_target = null
	velocity = Vector3.ZERO
	swimming = false
	state = "normal"
	Game.rig.snap()


func on_damaged(from: Vector3) -> void:
	Sfx.play("hurt")
	Game.rumble(0.7, 0.9, 0.3)
	invuln = 1.2
	if in_boat or riding != null:
		return
	var away := Vector3.ZERO
	if from != Vector3.INF:
		away = global_position - from
		away.y = 0
	knock = away.normalized() * 9.0
	velocity.y = 4.0
	state = "hurt"
	t_state = 0.0
	aiming = false


# ------------------------------------------------------------------ interaction

func _find_interact(can: bool) -> void:
	interact_target = null
	if not can or telescope:
		Game.hud.set_prompt("")
		return
	var best: Node = null
	var bd := 1e9
	# UX agent: when two things are in reach, prefer the one Wren faces
	# (score = distance x 0.85 straight ahead .. x 1.45 behind her: gentle, so a
	# thing right at her feet still beats one a few steps ahead)
	var face := Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	for n in get_tree().get_nodes_in_group("interactable"):
		if not n.is_visible_in_tree():
			continue
		if n.has_method("can_interact") and not n.can_interact():
			continue
		var r: float = n.interact_radius if "interact_radius" in n else 2.8
		var d: float = n.global_position.distance_to(global_position)
		if d >= r:
			continue
		var to: Vector3 = n.global_position - global_position
		to.y = 0.0
		var dot: float = face.dot(to.normalized()) if to.length() > 0.05 else 1.0
		var sc: float = d * (1.15 - 0.3 * dot)
		if sc < bd:
			bd = sc
			best = n
	interact_target = best
	Game.hud.set_prompt(best.get_prompt() if best else "")


## While sailing: the nearest "boat_talk" node in reach (sea_giants.gd's
## friendly giants), measured from Old Rudder's seat.
func _boat_talk_target() -> Node:
	var best: Node = null
	var bd := 1e9
	for n in get_tree().get_nodes_in_group("boat_talk"):
		if not n.is_visible_in_tree() or (n.has_method("can_interact") and not n.can_interact()):
			continue
		var r: float = n.interact_radius if "interact_radius" in n else 10.0
		var d: float = (n as Node3D).global_position.distance_to(global_position)
		if d < r and d < bd:
			bd = d
			best = n
	return best


func toggle_telescope() -> void:
	if swimming:
		return
	telescope = not telescope
	aiming = false
	Game.hud.toast("Looking through the telescope. " + Game.btn("item") + " to put it away." if telescope else "")


# ------------------------------------------------------------------ boat

func enter_boat(b: Node3D) -> void:
	in_boat = true
	boat_ref = b
	shape.disabled = true
	velocity = Vector3.ZERO
	swimming = false
	state = "normal"


func exit_boat(pos: Vector3) -> void:
	in_boat = false
	boat_ref = null
	shape.disabled = false
	global_position = pos
	velocity = Vector3.ZERO
	last_safe = pos
	aiming = false
	Game.rig.snap()


func _boat_tick(delta: float) -> void:
	var can := Game.can_act()
	global_position = boat_ref.seat.global_position
	aiming = can and not telescope and Game.has("bow") and Input.is_action_pressed("aim")
	if aiming:
		model.rotation.y = lerp_angle(model.rotation.y, Game.rig.yaw + PI, 1.0 - exp(-20.0 * delta))
		if fire_cd <= 0.0 and (Game.pressed("fire") or Game.pressed("attack")):
			shoot()
	else:
		model.rotation.y = lerp_angle(model.rotation.y, boat_ref.rotation.y, 1.0 - exp(-10.0 * delta))
	if telescope and can and (Game.pressed("cancel") or Game.pressed("interact")):
		toggle_telescope()
	_update_lock(delta, can)
	_update_stamina(delta, false)
	_animate(delta)
	interact_target = null
	var talk_to: Node = _boat_talk_target() if can and not telescope else null
	if can and not telescope and boat_ref.shore_point != null:
		Game.hud.set_prompt("Go ashore")
		if Game.pressed("interact"):
			boat_ref.disembark()
	elif talk_to != null:
		interact_target = talk_to
		Game.hud.set_prompt(talk_to.get_prompt())
		if Game.pressed("interact"):
			talk_to.interact()
	else:
		Game.hud.set_prompt("")
	if can and Game.pressed("item"):
		Game.use_item(Game.slot_item)


# ------------------------------------------------------------------ horse (horse.gd moves; Wren sits)

func _on_horse() -> bool:
	return riding != null or (in_boat and boat_ref != null and boat_ref.get("horse") != null)


func _plane_tick(_delta: float) -> void:
	interact_target = null
	if Game.hud:
		Game.hud.set_prompt("")
	body_pivot.position.y = 0.0
	arm_l.rotation.x = -0.85
	arm_r.rotation.x = -0.85
	leg_l.rotation.x = -1.1
	leg_r.rotation.x = -1.1


func _horse_stunting() -> bool:
	return riding != null and "stunt" in riding and str(riding.stunt) != ""


func _ride_tick(delta: float) -> void:
	var can := Game.can_act() and state != "cutscene"
	# a door or cutscene teleported Wren: let go of the horse where it stands
	var rp: Vector3 = get_meta("ride_pos", global_position)
	if global_position.distance_to(rp) > 4.0:
		var to := global_position
		riding.dismount()
		global_position = to
		last_safe = to
		return
	global_position = riding.seat_point()
	set_meta("ride_pos", global_position)
	velocity = riding.velocity
	last_safe = riding.last_safe
	lock_target = null
	aiming = can and not telescope and Game.has("bow") and Input.is_action_pressed("aim")
	if telescope and can and (Game.pressed("cancel") or Game.pressed("interact")):
		toggle_telescope()
	if aiming:
		model.rotation.y = lerp_angle(model.rotation.y, Game.rig.yaw + PI, 1.0 - exp(-20.0 * delta))
		if fire_cd <= 0.0 and (Game.pressed("fire") or Game.pressed("attack")):
			shoot()
	else:
		model.rotation.y = lerp_angle(model.rotation.y, riding.rotation.y, 1.0 - exp(-14.0 * delta))
	if _horse_stunting():
		# glued in the saddle: turn with the horse through every flip and spin
		var hb: Basis = Basis(Vector3.UP, riding.rotation.y) * riding.stunt_rot * Basis(Vector3.BACK, float(riding.lean_z))
		model.quaternion = hb.orthonormalized().get_rotation_quaternion()
	else:
		model.rotation.x = 0.0
		model.rotation.z = float(riding.lean_z) if "lean_z" in riding else riding.model.rotation.z
	_ride_attack(delta, can)
	_update_stamina(delta, false)
	_animate(delta)
	interact_target = null
	var bomb_held := not get_tree().get_nodes_in_group("held_bomb").is_empty()
	if can and not telescope and not bomb_held:
		Game.hud.set_prompt(riding.ride_prompt())
		if Game.pressed("interact"):
			riding.ride_interact()
			return
	else:
		Game.hud.set_prompt("")
	if can and Game.pressed("item"):
		if Game.slot_item == "grapple":
			Game.hud.toast("Not from the saddle! Hop off to use the Claw Glove.")
		else:
			Game.use_item(Game.slot_item)


## Sword swing from horseback: a wide, low sweep beside the horse.
func _ride_attack(delta: float, can: bool) -> void:
	if state == "attack":
		t_state += delta
		var dur := 0.38 if combo == 2 else 0.28
		if not hit_done and t_state >= 0.08:
			hit_done = true
			var f := _facing()
			for c in _overlap(global_position + f * 1.5 + Vector3(0, -0.3, 0), 1.7):
				if c != riding and c.has_method("on_hit"):
					c.on_hit(2 if combo == 2 else 1, global_position, "sword")
		if t_state >= dur:
			state = "normal"
			combo_window = 0.35
		elif t_state > dur * 0.6 and combo < 2 and Game.pressed("attack", 0.4):
			_ride_swing()
	elif can and Game.has("sword") and not aiming and not (riding != null and riding.has_method("dive_ready") and riding.dive_ready()) and Game.pressed("attack"):
		_ride_swing()


func _ride_swing() -> void:
	combo = (combo + 1) % 3 if combo_window > 0.0 else 0
	state = "attack"
	t_state = 0.0
	hit_done = false
	Sfx.play("swing", 0.1)


# ------------------------------------------------------------------ animation

func _animate(delta: float) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var k := clampf(hv / 7.0, 0.0, 1.4)
	var swing := sin(anim_t * (7.0 + hv * 0.8)) * k
	var bl := 1.0 - exp(-18.0 * delta)
	body_pivot.rotation.x = 0.0
	body_pivot.rotation.z = 0.0
	body_pivot.position.y = 0.85 + absf(sin(anim_t * (7.0 + hv * 0.8))) * 0.06 * k
	var al := Vector3(-swing * 0.8, 0, 0)
	var ar := Vector3(swing * 0.8, 0, 0)
	var ll := swing * 0.9
	var lr := -swing * 0.9
	if _on_horse():
		ll = -1.15
		lr = -1.15
		body_pivot.position.y = 0.6
		body_pivot.rotation.x = 0.1 + (0.25 if riding != null and hv > 14.0 else 0.0)
		al = Vector3(-0.9, 0, -0.25)
		ar = Vector3(-0.9, 0, 0.25)
		if riding != null and "stunt" in riding:
			var hst: String = riding.stunt
			var f := anim_t
			match hst:
				"spin":
					ar = Vector3(-3.0, 0, 0.1)          # one fist punched to the sky
					al = Vector3(-0.4, 0, -1.3)
				"flip", "backflip", "sideflip", "stagger":
					# hold on? never! flail everything
					al = Vector3(-2.2 + sin(f * 19.0) * 1.0, 0, -1.0 + sin(f * 13.0) * 0.5)
					ar = Vector3(-2.2 + sin(f * 19.0 + 2.0) * 1.0, 0, 1.0 + sin(f * 13.0 + 1.0) * 0.5)
					ll = -0.4 + sin(f * 21.0) * 0.7
					lr = -0.4 + sin(f * 21.0 + PI) * 0.7
					body_pivot.rotation.x = -0.35 if hst == "backflip" else 0.35
				"long":
					body_pivot.rotation.x = 0.55
					al = Vector3(-2.9, 0, -0.25)
					ar = Vector3(-2.9, 0, 0.25)
				"dive", "slide":
					# superhero: one arm thrust ahead, the other tucked at her side
					body_pivot.rotation.x = 0.85 if hst == "dive" else 0.7
					ar = Vector3(-3.05, 0, 0.05)
					al = Vector3(0.25, 0, -0.3)
					ll = 0.2
					lr = 0.2
				"pound":
					al = Vector3(-3.1, 0, -0.35)        # arms straight up: wheee
					ar = Vector3(-3.1, 0, 0.35)
					ll = -0.2
					lr = -0.2
				"splat":
					body_pivot.rotation.x = 0.5
					al = Vector3(0, 0, -1.4)
					ar = Vector3(0, 0, 1.4)
			if float(riding.cheer_t) > 0.0:
				al = Vector3(-2.9 + sin(f * 14.0) * 0.25, 0, -0.5)   # both arms up: CHEER
				ar = Vector3(-2.9 + sin(f * 14.0 + PI) * 0.25, 0, 0.5)
				body_pivot.rotation.x = -0.1
	elif in_boat:
		ll = -1.4
		lr = -1.4
		body_pivot.position.y = 0.6
		al = Vector3(-0.3, 0, -0.2)
		ar = Vector3(-0.3, 0, 0.2)
	elif state == "climb":
		# hand-over-hand: arms reach up alternately, knees step
		var c := sin(climb_ph)
		body_pivot.rotation.x = -0.12
		body_pivot.position.y = 0.85 + absf(c) * 0.04
		al = Vector3(-2.75 + c * 0.45, 0, -0.35)
		ar = Vector3(-2.75 - c * 0.45, 0, 0.35)
		ll = -0.55 - c * 0.5
		lr = -0.55 + c * 0.5
	elif state == "mantle":
		var mk := clampf(t_state / MANTLE_T, 0.0, 1.0)
		body_pivot.rotation.x = 0.35 * sin(mk * PI)
		al = Vector3(lerpf(-2.9, -0.6, mk), 0, -0.3)
		ar = Vector3(lerpf(-2.9, -0.6, mk), 0, 0.3)
		ll = -1.3 * sin(mk * PI)
		lr = -0.4 * sin(mk * PI)
	elif swimming:
		body_pivot.rotation.x = 1.0
		body_pivot.position.y = 0.85
		if swim_crawl:
			# front crawl: big alternating overarm strokes and a quick flutter kick
			var c := anim_t * 9.0
			al = Vector3(-1.6 + sin(c) * 1.5, 0, -0.3)
			ar = Vector3(-1.6 + sin(c + PI) * 1.5, 0, 0.3)
			ll = sin(c * 2.0) * 0.6
			lr = -sin(c * 2.0) * 0.6
		else:
			var p := sin(anim_t * 6.0)
			al = Vector3(-2.6 + p * 0.6, 0, -0.4)
			ar = Vector3(-2.6 - p * 0.6, 0, 0.4)
			ll = p * 0.5
			lr = -p * 0.5
	elif state == "glide":
		# hang glider: prone under the keel, hands on the control bar
		body_pivot.rotation.x = 1.3
		body_pivot.rotation.z = -float(glider.get("bank")) * 0.5 if glider != null else 0.0
		body_pivot.position.y = 0.95
		al = Vector3(-1.75, 0, -0.45)
		ar = Vector3(-1.75, 0, 0.45)
		ll = 0.12 + sin(anim_t * 3.0) * 0.06
		lr = 0.18 - sin(anim_t * 3.0) * 0.06
	elif state == "roll":
		body_pivot.rotation.x = (t_state / ROLL_TIME) * TAU
		body_pivot.position.y = 0.55
		ll = -1.6
		lr = -1.6
		al = Vector3(-2.2, 0, 0)
		ar = Vector3(-2.2, 0, 0)
	elif state == "pound":
		# tucked front flip during the hang, then a knees-first plummet
		var pk := clampf(t_state / POUND_HANG, 0.0, 1.0)
		body_pivot.rotation.x = (1.0 - pow(1.0 - pk, 2.0)) * TAU
		body_pivot.position.y = 0.75
		ll = -1.6
		lr = -1.6
		al = Vector3(-0.4, 0, -0.9) if pk < 1.0 else Vector3(0.2, 0, -0.6)
		ar = Vector3(-0.4, 0, 0.9) if pk < 1.0 else Vector3(0.2, 0, 0.6)
	elif state == "pound_land" or crouching:
		body_pivot.position.y = 0.58
		body_pivot.rotation.x = 0.3
		ll = -1.5
		lr = -1.5
		al = Vector3(-0.7, 0, -0.35)
		ar = Vector3(-0.7, 0, 0.35)
		if state == "pound_land":
			al = Vector3(0.1, 0, -1.1)
			ar = Vector3(0.1, 0, 1.1)
	elif state == "dive" or state == "slide":
		# superhero dive; on the ground, a belly slide
		body_pivot.rotation.x = 1.35 if state == "dive" else 1.5
		body_pivot.position.y = 0.6 if state == "dive" else 0.32
		al = Vector3(-3.0, 0, -0.2)
		ar = Vector3(-3.0, 0, 0.2)
		ll = 0.25
		lr = 0.15
	elif air_move == "backflip" and not is_on_floor():
		var bk := clampf(air_move_t / 0.7, 0.0, 1.0)
		body_pivot.rotation.x = -(1.0 - pow(1.0 - bk, 2.0)) * TAU
		ll = -1.3
		lr = -1.3
		al = Vector3(-2.9, 0, -0.4)
		ar = Vector3(-2.9, 0, 0.4)
	elif air_move == "sideflip" and not is_on_floor():
		# cartwheeling somersault, arms flung wide
		var sk := clampf(air_move_t / 0.65, 0.0, 1.0)
		body_pivot.rotation.z = (1.0 - pow(1.0 - sk, 2.0)) * TAU
		ll = -0.3
		lr = -0.3
		al = Vector3(0, 0, -1.5)
		ar = Vector3(0, 0, 1.5)
	elif air_move == "long" and not is_on_floor():
		# stretched out flat, arms reaching ahead
		body_pivot.rotation.x = 0.95
		al = Vector3(-2.9, 0, -0.25)
		ar = Vector3(-2.9, 0, 0.25)
		ll = 0.5
		lr = 0.2
	elif air_move == "wallkick" and not is_on_floor() and air_move_t < 0.45:
		body_pivot.rotation.x = -0.35
		ll = -1.7
		lr = 0.5
		al = Vector3(-2.9, 0, -0.6)
		ar = Vector3(-1.2, 0, 1.0)
	elif not is_on_floor() and jump_chain == 3 and flip_t < 0.6:
		# third hop of the triple jump: tucked front flip, arms out wide
		flip_t += delta
		var fk := clampf(flip_t / 0.6, 0.0, 1.0)
		body_pivot.rotation.x = (1.0 - pow(1.0 - fk, 2.0)) * TAU
		ll = -1.5
		lr = -1.5
		al = Vector3(-1.2, 0, -1.2)
		ar = Vector3(-1.2, 0, 1.2)
	elif not is_on_floor():
		ll = -0.9
		lr = 0.3
		al = Vector3(-2.6, 0, -0.3)
		ar = Vector3(-2.6, 0, 0.3)
		if jump_chain == 2:
			# second hop: one arm punches up
			ar = Vector3(-3.0, 0, 0.1)
			al = Vector3(-0.4, 0, -0.5)
	if state == "spin":
		ar = Vector3(-1.5, -1.2, 0)
		al = Vector3(-0.3, 0, -1.2)
	if state == "attack":
		var dur := 0.38 if combo == 2 else 0.28
		var t := clampf(t_state / (dur * 0.6), 0.0, 1.0)
		t = 1.0 - pow(1.0 - t, 3.0)
		if combo == 2:
			ar = Vector3(lerpf(-3.1, -0.5, t), 0, 0)
		else:
			var side := 1.0 if combo == 0 else -1.0
			ar = Vector3(-1.5, lerpf(1.5, -1.5, t) * side, 0)
		arm_r.rotation = ar
	else:
		arm_r.rotation = arm_r.rotation.lerp(ar, bl)
	if aiming:
		al = Vector3(-1.57, 0, 0)
		arm_r.rotation = Vector3(-1.4, 0.5, 0)
	arm_l.rotation = arm_l.rotation.lerp(al, bl)
	leg_l.rotation.x = lerpf(leg_l.rotation.x, ll, bl)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, lr, bl)
	var splay := 0.42 if _on_horse() else 0.0
	leg_l.rotation.z = -splay
	leg_r.rotation.z = splay
	# --- cosmetic extras: breathing, run lean, squash/stretch, scarf flutter,
	# dust puffs, sword trail and hit sparks. State lives in model meta.
	var FxS = preload("res://scripts/fx.gd")
	var grounded := is_on_floor() and not in_boat and not swimming and riding == null
	var normal_state := state == "normal" or state == "attack"
	# idle breathing + run lean
	if grounded and normal_state and not crouching:
		if hv < 0.4:
			var br := sin(anim_t * 2.4)
			body_pivot.position.y += br * 0.015
			arm_l.rotation.z += -0.05 - br * 0.03
			arm_r.rotation.z += 0.05 + br * 0.03
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, clampf(hv / 11.0, 0.0, 1.0) * 0.2, 1.0)
	# squash & stretch on take-off and landing
	var was_air: bool = model.get_meta("air", false)
	var air_t: float = model.get_meta("air_t", 0.0)
	var sq: float = model.get_meta("sq", 0.0)
	var air := not is_on_floor() and not in_boat and not swimming and riding == null
	if air and not was_air and velocity.y > 2.0:
		sq = 0.2
	if not air and was_air and air_t > 0.2 and not swimming and not in_boat:
		sq = -0.24
		FxS.dust(global_position, 5, Color("efe3c8"), 0.32)
	air_t = air_t + delta if air else 0.0
	sq = lerpf(sq, 0.0, 1.0 - exp(-9.0 * delta))
	var wob := sq
	model.scale = Vector3(1.0 - wob * 0.5, 1.0 + wob, 1.0 - wob * 0.5)
	model.set_meta("air", air)
	model.set_meta("air_t", air_t)
	model.set_meta("sq", sq)
	# scarf flutter
	var tail := body_pivot.get_node_or_null("ScarfTail")
	if tail:
		var flow := 0.25 + clampf(hv, 0.0, 14.0) * 0.09 + (0.6 if in_boat and Game.boat and absf(Game.boat.speed) > 4.0 else 0.0) + (0.9 if _horse_stunting() else 0.0)
		var fl := sin(anim_t * (6.0 + hv * 0.5)) * (0.12 + k * 0.12)
		tail.rotation = Vector3(flow + fl, 0.0, sin(anim_t * 3.1) * 0.12)
		var tip: Node3D = tail.get_node("Tip")
		tip.rotation.x = flow * 0.5 + sin(anim_t * (6.0 + hv * 0.5) - 1.2) * (0.2 + k * 0.15)
	# dust while sprinting / dodging / rolling
	var dt: float = model.get_meta("dust_t", 0.0) - delta
	if grounded and dt <= 0.0:
		if state == "roll" or state == "dodge":
			FxS.dust(global_position, 2, Color("efe3c8"), 0.3)
			dt = 0.06
		elif hv > 8.5:
			FxS.dust(global_position - _facing() * 0.3, 1, Color("efe3c8"), 0.26)
			dt = 0.13
	model.set_meta("dust_t", dt)
	# sword trail + sparks when a swing connects with something nearby
	var trail := model.get_node_or_null("SwordTrail")
	if trail:
		trail.active = (state == "attack" or state == "spin") and sword.visible
	var hd: bool = model.get_meta("hit_done", false)
	if state == "attack" and hit_done and not hd:
		var e := _nearest_enemy(2.6)
		if e:
			FxS.sparks(e.global_position + Vector3(0, 0.8, 0))
	model.set_meta("hit_done", hit_done and state == "attack")
