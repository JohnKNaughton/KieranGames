extends CharacterBody3D
## A couch co-op helper (P2..P8, coop agent). A light controller with
## player.gd's movement numbers: run / sprint, triple jump, backflip, long
## jump, ground pound, roll, swim, a 3-hit sword combo and the spin attack.
## Reads ONLY its own pad (Input.get_joy_axis / is_joy_button_pressed by
## device), or `sim` (tests). Uses P1's bow and equipped item with unlimited
## ammo. Damage comes out of the shared health (coop.gd hurt()).
## Round 2: free climbing (own stamina), wall kicks, side flips, belly dives,
## a glider of their own, Spout (P1's nozzle, bottomless) and the horse tower.
## Owned and spawned by coop.gd.

const Roster = preload("res://scripts/coop_roster.gd")
const SpoutLook = preload("res://scripts/waterpack_model.gd")
const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Arrow = preload("res://scripts/arrow.gd")
const PL = preload("res://scripts/player.gd")          # P1's move numbers (climb, wall kick, flips, dive)
const GliderS = preload("res://scripts/glider.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

## Where each character wears the pack (feet at y 0, facing +Z) and how big:
## snug against a round belly, a carrot's cone, a monkey's back...
const PACK_FIT := {
	"momo": [Vector3(0, 0.62, -0.47), 0.72],
	"sprout": [Vector3(0, 0.85, -0.44), 0.72],
	"ottie": [Vector3(0, 0.72, -0.36), 0.7],
	"ribbit": [Vector3(0, 0.62, -0.49), 0.7],
	"pip": [Vector3(0, 0.7, -0.36), 0.7],
	"cappy": [Vector3(0, 0.62, -0.52), 0.72],
	"juni": [Vector3(0, 0.67, -0.34), 0.66],
	"bun": [Vector3(0, 0.68, -0.35), 0.68],
}

const LAYER := 1 << 12            # helpers' own physics layer (bit 13)
const WALK := 6.5
const SPRINT := 11.0
const SWIM_SPEED := 4.2
const CATCH_UP := 1.2             # +20% moving toward / alongside P1
const JUMP_V := [9.5, 12.0, 15.5]
const CHAIN_WINDOW := 0.28
const BACKFLIP_V := 16.0
const LONG_V := 8.0
const LONG_SPEED := 15.5
const GRAVITY := 26.0
const ROLL_SPEED := 13.5
const ROLL_TIME := 0.42
const POUND_V := 32.0
const SPIN_CHARGE := 0.75
const OFFSCREEN_GRACE := 1.2
const FAR := 38.0
const TOSS_TIME := 0.95
const MAX_STAMINA := 100.0        # helpers' own climbing stamina (P1's drains at half rate)
const STAMINA_REGEN := 40.0
const HOVER_LIFT := 1.2
const TURBO_SPEED := 20.0
const HORSE_HOP_T := 0.55         # round 3: somersault hop on the horse tower

var num := 2                     # player number (2..8)
var device := -1                 # joypad id (-1 = simulated only)
var col := Color.WHITE
var char_i := 0
var mode := "pick"               # pick | play | toss | boat
var state := "normal"            # normal | roll | attack | spin | pound | hurt
var t_state := 0.0
var model: Node3D
var char_node: Node3D
var sword: Node3D
var ring: MeshInstance3D
var tag: Label3D
var shape: CollisionShape3D

## Simulated input (tests): {"move": Vector2, "jump": bool, ...}. Used when
## sim_on is true instead of reading the pad.
var sim := {}
var sim_on := false
var inp := {}
var prev := {}

var coyote := 0.0
var jump_chain := 0
var chain_t := 0.0
var air_move := ""
var air_keep := 0.0
var roll_dir := Vector3.FORWARD
var combo := 0
var combo_t := 0.0
var hit_done := false
var charge := 0.0
var hits: Array = []
var invuln := 0.0
var knock := Vector3.ZERO
var swimming := false
var fire_cd := 0.0
var item_cd := 0.0
var offscreen_t := 0.0
var toss_from := Vector3.ZERO
var toss_to := Vector3.ZERO
var was_locked := false
var anim_t := 0.0
var last_speed_mult := 1.0       # read by tests (catch-up)
var hurt_cd := 0.0
var held_bomb = null
var tag_rect := Rect2()          # coop.gd's on-screen tag layout (tests)
var stamina := MAX_STAMINA
var climb_n := Vector3.BACK
var climb_push := 0.0
var climb_cd := 0.0
var climb_lunge := 0.0
var climb_lunge_v := Vector3.ZERO
var climb_ph := 0.0
var mantle_from := Vector3.ZERO
var mantle_to := Vector3.ZERO
var wall_kick_t := 0.0
var wall_kick_n := Vector3.BACK
var jump_buf := 0.0
var skid_t := 0.0
var skid_dir := Vector3.FORWARD
var spout_charge := 0.0
var spout_used := ""             # last Spout nozzle fired (tests)
var backpack: Node3D             # a little Spout on their back while P1 has him slotted
var pack_tail: Node3D            # an upright (monkey) tail that has to make room for it
var wing: Node3D                 # their own hang glider (state "glide")
var glide_speed := 0.0
var glide_heading := 0.0
var p1_glided := false
var hop_t := 0.0
var hop_from := Vector3.ZERO
var moves_done := {}             # move name -> times (tests)
var in_boat := false             # enemies read this on their target (helpers on deck never are one)
var air_lock := 0.0              # round 3: no steering right after a flip / wall kick (as P1)
var horse_hop := 0.0             # round 3: Cross on the horse tower: a little flip hop (seconds left)
var horse_hops := 0              # (tests)


func _ready() -> void:
	add_to_group("coop_helper")
	collision_layer = LAYER
	collision_mask = 1 | 2 | 8 | LAYER
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.5
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.4
	shape.shape = cap
	shape.position.y = 0.7
	add_child(shape)
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	sword = Node3D.new()
	model.add_child(sword)
	sword.position = Vector3(0.38, 0.75, 0.1)
	Toon.box(sword, Vector3(0.07, 0.07, 0.75), Color("e9eef5"), Vector3(0, 0, 0.45))
	Toon.box(sword, Vector3(0.26, 0.07, 0.07), Color("c49a63"), Vector3(0, 0, 0.08))
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.72
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.scale = Vector3(1, 0.08, 1)
	ring.top_level = true
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = true
	tag.pixel_size = 0.0016
	tag.font_size = 30
	tag.outline_size = 10
	tag.outline_modulate = Color(0.08, 0.05, 0.12)
	tag.position = Vector3(0, 2.05, 0)
	tag.render_priority = 10
	tag.outline_render_priority = 9
	add_child(tag)
	# mini Spout (P1's water pack, helper-sized; set_character straps it on) and
	# a hang glider of their own
	backpack = Node3D.new()
	SpoutLook.build_light(backpack)
	backpack.visible = false
	wing = Node3D.new()
	wing.position = Vector3(0, 1.85, 0)
	wing.scale = Vector3.ONE * 0.5
	model.add_child(wing)
	var sail := MeshInstance3D.new()
	sail.mesh = GliderS.wing_mesh(col, col.lightened(0.45))
	sail.material_override = GM.vmat(true)
	wing.add_child(sail)
	wing.visible = false
	set_player(num, col)
	set_character(char_i)


func set_player(n: int, c: Color) -> void:
	num = n
	col = c
	if tag:
		tag.text = "P%d" % n
		tag.modulate = c.lightened(0.25)
	if ring:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		ring.material_override = m


func set_character(i: int) -> void:
	char_i = posmod(i, Roster.count())
	if char_node and is_instance_valid(char_node):
		char_node.remove_child(backpack)
		char_node.queue_free()
	char_node = Roster.build(char_i, col)
	model.add_child(char_node)
	# on the character itself, so the pack flips and leans along with them
	var fit: Array = PACK_FIT.get(str(Roster.entry(char_i)["id"]), PACK_FIT["ottie"])
	backpack.position = fit[0]
	backpack.scale = Vector3.ONE * float(fit[1])
	char_node.add_child(backpack)
	pack_tail = char_node.find_child("Tail", true, false) as Node3D


func char_name() -> String:
	return str(Roster.entry(char_i)["name"])


# ------------------------------------------------------------------ input

## Reads this helper's own pad (or `sim`) into `inp`; keeps last frame in `prev`.
func poll_input() -> void:
	prev = inp
	var d := {}
	if sim_on:
		d = sim.duplicate()
		if not d.has("move"):
			d["move"] = Vector2.ZERO
	elif device >= 0:
		var mv := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if mv.length() < 0.22:
			mv = Vector2.ZERO
		d["troop_prev"] = Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT)
		d["troop_next"] = Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)
		if Game.player == null or Game.player.get("pik") == null:     # Pikpik Island: the d-pad picks the troop
			if d["troop_prev"]:
				mv.x = -1.0
			if d["troop_next"]:
				mv.x = 1.0
		d["move"] = mv.limit_length(1.0)
		d["jump"] = Input.is_joy_button_pressed(device, JOY_BUTTON_A)
		d["roll"] = Input.is_joy_button_pressed(device, JOY_BUTTON_B)
		d["attack"] = Input.is_joy_button_pressed(device, JOY_BUTTON_X)
		d["item"] = Input.is_joy_button_pressed(device, JOY_BUTTON_Y)
		d["sprint"] = Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_STICK)
		d["crouch"] = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.4 or Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER)
		d["fire"] = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	else:
		d["move"] = Vector2.ZERO
	inp = d


func held(b: String) -> bool:
	return bool(inp.get(b, false))


func just(b: String) -> bool:
	return bool(inp.get(b, false)) and not bool(prev.get(b, false))


## Stick flicked left (-1) / right (+1) this frame (roster browsing).
func flick() -> int:
	var x: float = (inp.get("move", Vector2.ZERO) as Vector2).x
	var px: float = (prev.get("move", Vector2.ZERO) as Vector2).x
	if x > 0.6 and px <= 0.6:
		return 1
	if x < -0.6 and px >= -0.6:
		return -1
	return 0


# ------------------------------------------------------------------ per frame

func _physics_process(delta: float) -> void:
	anim_t += delta
	if mode == "pick":
		visible = false
		shape.disabled = true
		return
	visible = true
	poll_input()
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	invuln = maxf(0.0, invuln - delta)
	hurt_cd = maxf(0.0, hurt_cd - delta)
	fire_cd = maxf(0.0, fire_cd - delta)
	item_cd = maxf(0.0, item_cd - delta)
	combo_t = maxf(0.0, combo_t - delta)
	climb_cd = maxf(0.0, climb_cd - delta)
	wall_kick_t = maxf(0.0, wall_kick_t - delta)
	jump_buf = maxf(0.0, jump_buf - delta)
	skid_t = maxf(0.0, skid_t - delta)
	if just("jump"):
		jump_buf = 0.18
	backpack.visible = Game.slot_item == "spout"
	if pack_tail != null:
		pack_tail.rotation.x = -1.4 if backpack.visible else 0.0      # out from under the pack
	model.visible = invuln <= 0.0 or int(invuln * 16.0) % 2 == 0
	sword.visible = Game.has("sword")
	var locked: bool = not Game.can_act() or str(p.state) == "cutscene"
	if p.get("pik") != null and p.pik.has_method("helper_ball") and p.pik.helper_ball(self, delta):
		return                               # Monkeysphere Island: rolling in a ball
	if mode == "toss":
		_toss(delta)
		_ring_tick()
		return
	if p.in_boat and Game.boat:
		if mode != "boat":
			_board()
		_boat_tick(delta, locked)
		_ring_tick()
		return
	if mode == "boat":
		_hop_off()
	var pl = p.get("plane_ref")
	if pl != null and is_instance_valid(pl):
		if mode != "plane":
			_board_plane()
		_plane_tick(delta, pl)
		_ring_tick()
		return
	if mode == "plane":
		exit_plane_ground(p.global_position + Vector3(2.0, 0.4, 0.0))
	var lead = p.get("riding")
	if lead != null and is_instance_valid(lead) and (mode == "play" or mode == "horse"):
		if mode != "horse":
			_mount_horse()
		_horse_tick(delta, locked)
		_ring_tick()
		return
	if mode == "horse":
		_hop_off_horse()
	if locked:
		_frozen(delta, p)
		was_locked = true
		_ring_tick()
		return
	if was_locked:
		was_locked = false
		if global_position.distance_to(p.global_position) > 14.0 or not _on_screen():
			place_near_p1()
	if p.get("pik") != null:
		p.pik.helper_drive(self, delta)      # Pikpik Island: a mini-captain
	_play(delta, p)
	_ring_tick()


## Cutscenes / dialogue: stand still; get carried along if P1 is moved far
## (the leviathan's ride, scripted teleports).
func _frozen(delta: float, p) -> void:
	state = "normal"
	velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
	if global_position.distance_to(p.global_position) > 30.0:
		place_near_p1()
		return
	velocity.y -= GRAVITY * delta
	if global_position.y < Game.WATER_Y - 0.6:
		velocity.y = maxf(velocity.y, 0.0)
	move_and_slide()


func _play(delta: float, p) -> void:
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var yaw: float = Game.rig.yaw if Game.rig else 0.0
	var dir := Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y)
	# --- swim hysteresis (same depth rule as player.gd)
	var sy := -1.0 + Ocean.height_at(global_position.x, global_position.z) - Game.WATER_Y
	if not swimming and global_position.y < sy - 0.15 and state != "climb" and state != "mantle":
		swimming = true
		if state == "glide":
			_stow_glider()
		state = "normal"
		Sfx.play_at("splash", global_position, 0.1, -4.0)
	elif swimming and global_position.y > sy + 0.2:
		swimming = false
	# --- catch-up boost: moving toward or alongside P1
	var mult := 1.0
	var to_p: Vector3 = p.global_position - global_position
	to_p.y = 0.0
	if dir.length() > 0.1 and to_p.length() > 2.5:
		var dn := dir.normalized()
		var pv := Vector3(p.velocity.x, 0, p.velocity.z)
		if dn.dot(to_p.normalized()) > 0.3 or (pv.length() > 1.5 and dn.dot(pv.normalized()) > 0.6):
			mult = CATCH_UP
	last_speed_mult = mult
	t_state += delta
	# stamina: their own, refills whenever they're not hanging on a wall
	if state != "climb" and state != "mantle":
		stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * delta)
	# P1 took off on her glider: everyone nearby launches with her
	var p_glide: bool = str(p.state) == "glide"
	if p_glide and not p1_glided and state != "glide" and global_position.distance_to(p.global_position) < 20.0:
		var side := Vector3(-cos(p.model.rotation.y), 0, sin(p.model.rotation.y))
		global_position = p.global_position + side * (2.2 * float((num % 2) * 2 - 1)) * float(num / 2) + Vector3(0, 0.4 * num, 0)
		_start_glide(Vector3(p.velocity.x, 0, p.velocity.z), Vector2(p.velocity.x, p.velocity.z).length())
	elif p_glide and state == "normal" and not swimming and not is_on_floor() and velocity.y < -1.0 and _high_up():
		# tossed back to a gliding P1 (or fell off a cliff next to her)
		_start_glide(Vector3(p.velocity.x, 0, p.velocity.z), Vector2(p.velocity.x, p.velocity.z).length())
	p1_glided = p_glide
	if swimming:
		var sp := SWIM_SPEED * (2.0 if held("sprint") else 1.0) * mult
		velocity.x = move_toward(velocity.x, dir.x * sp, 20.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * sp, 20.0 * delta)
		velocity.y = (sy - global_position.y) * 6.0
		_face(dir, delta, 8.0)
	else:
		match state:
			"roll":
				var k := 1.0 - (t_state / ROLL_TIME) * 0.5
				velocity.x = roll_dir.x * ROLL_SPEED * k
				velocity.z = roll_dir.z * ROLL_SPEED * k
				_strike(global_position + roll_dir * 0.7 + Vector3(0, 0.6, 0), 0.8, 1, "roll")
				if t_state >= ROLL_TIME:
					state = "normal"
			"attack":
				_attack(delta, dir)
			"spin":
				velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
				model.rotation.y += delta * TAU / 0.48 * 1.15
				if t_state >= 0.06:
					_strike(global_position + Vector3(0, 0.9, 0), 2.7, 2, "sword")
				if t_state >= 0.48:
					state = "normal"
			"pound":
				velocity.x = 0.0
				velocity.z = 0.0
				velocity.y = 0.0 if t_state < 0.22 else -POUND_V
				if t_state >= 0.22 and is_on_floor():
					state = "normal"
					Fx.dust(global_position, 8, Color("efe3c8"), 0.45)
					Sfx.play_at("land", global_position, 0.05, -2.0)
					hits.clear()
					_strike(global_position + Vector3(0, 0.4, 0), 3.0, 2, "pound")
				elif t_state > 4.0:
					state = "normal"
			"climb":
				_climb(delta, mv)
			"mantle":
				_mantle(delta)
			"dive":
				_dive(delta, dir)
			"slide":
				_slide(delta)
			"glide":
				_glide(delta, mv)
			"hurt":
				velocity.x = knock.x
				velocity.z = knock.z
				knock = knock.move_toward(Vector3.ZERO, 30.0 * delta)
				if t_state > 0.3:
					state = "normal"
			_:
				_normal(delta, dir, mult)
		_charge_tick(delta)
		if not (state == "pound" and t_state < 0.22) and state != "climb" and state != "mantle" and state != "glide":
			velocity.y -= GRAVITY * delta
		if is_on_floor():
			if coyote <= 0.0 and velocity.y <= 0.5:
				if jump_chain >= 1 and jump_chain < 3:
					chain_t = CHAIN_WINDOW
				else:
					jump_chain = 0
				air_move = ""
			else:
				chain_t = maxf(0.0, chain_t - delta)
				if chain_t <= 0.0:
					jump_chain = 0
			coyote = 0.12
		else:
			coyote -= delta
	_separate(p, delta)
	var want_h := Vector3(velocity.x, 0, velocity.z)
	if state != "mantle":
		move_and_slide()
	# touched a wall mid-air while moving into it: wall-kick window (as P1)
	if state == "normal" and not swimming and not is_on_floor() and is_on_wall() and want_h.length() > 2.0:
		var wn := get_wall_normal()
		if absf(wn.y) < 0.4 and want_h.normalized().dot(Vector3(wn.x, 0, wn.z).normalized()) < -0.3:
			wall_kick_t = PL.WALLKICK_WINDOW
			wall_kick_n = Vector3(wn.x, 0, wn.z).normalized()
			if jump_buf > 0.0 and not is_on_floor():
				_wall_kick()
	if state == "normal":
		_try_grab(dir, delta)
	_items(dir)
	_hurt_check()
	_animate(delta)
	_rubber_band(delta, p)


func _normal(delta: float, dir: Vector3, mult: float) -> void:
	var on_ground := is_on_floor()
	var speed := (SPRINT if held("sprint") else WALK) * mult
	if charge > 0.3:
		speed = minf(speed, WALK * 0.55)
	var crouch := held("crouch") and on_ground
	var target := Vector3.ZERO if crouch else dir * speed
	var hv0 := Vector2(velocity.x, velocity.z).length()
	if on_ground and not crouch and dir.length() > 0.5 and hv0 > 5.0:
		# yanked the stick against a run: a skid, ready for a side somersault
		if dir.normalized().dot(Vector3(velocity.x, 0, velocity.z) / hv0) < -0.5:
			skid_t = PL.SKID_WINDOW
			skid_dir = dir.normalized()
	var accel := 60.0 if on_ground else 22.0
	var steer := true
	if air_move != "" and not on_ground:
		air_lock -= delta
		target = dir * maxf(speed, air_keep) if dir.length() > 0.1 else Vector3(velocity.x, 0, velocity.z)
		accel = 10.0
		steer = air_lock <= 0.0      # P1's rule: a kick / flip carries before you can steer
	if steer:
		velocity.x = move_toward(velocity.x, target.x, accel * delta)
		velocity.z = move_toward(velocity.z, target.z, accel * delta)
	if not crouch and (air_move == "" or air_lock <= 0.0):
		_face(dir, delta, 14.0)
	# air: wall kick, belly dive, ground pound
	if not on_ground and coyote <= 0.0 and wall_kick_t > 0.0 and jump_buf > 0.0:
		_wall_kick()
		return
	var hva := Vector2(velocity.x, velocity.z).length()
	if not on_ground and coyote <= 0.0 and just("attack") and hva > 3.0 and (air_move == "long" or not Game.has("sword") or (absf(velocity.y) < 4.5 and air_move == "")):
		_start_dive(dir)
		return
	if not on_ground and coyote <= 0.0 and just("jump") and _high_up() and velocity.y < -2.0 and Game.flag(GliderS.FLAG):
		_start_glide(Vector3(velocity.x, 0, velocity.z), maxf(hva, 10.0))
		return
	if not on_ground and coyote <= 0.0 and (just("roll") or just("crouch")):
		state = "pound"
		t_state = 0.0
		air_move = ""
		jump_chain = 0
		velocity = Vector3.ZERO
		hits.clear()
		Sfx.play_at("roll", global_position, 0.05, 2.0)
		return
	if coyote > 0.0 and just("jump"):
		coyote = 0.0
		jump_buf = 0.0
		var hv := Vector2(velocity.x, velocity.z).length()
		var f := _facing()
		if skid_t > 0.0 and not (crouch or held("crouch")):
			skid_t = 0.0
			model.rotation.y = atan2(skid_dir.x, skid_dir.z)
			velocity = skid_dir * PL.SIDEFLIP_FWD + Vector3.UP * PL.SIDEFLIP_V
			air_move = "sideflip"
			air_lock = 0.25
			air_keep = PL.SIDEFLIP_FWD
			jump_chain = 0
			_did("sideflip")
			Sfx.play_at("jump", global_position, 0.05, 1.0)
			Fx.dust(global_position, 6, Color("efe3c8"), 0.35)
			return
		if crouch or held("crouch"):
			if hv >= 4.5:
				var d := Vector3(velocity.x, 0, velocity.z).normalized()
				velocity = d * maxf(LONG_SPEED, hv) * mult + Vector3.UP * LONG_V
				air_move = "long"
				air_lock = 0.0
				air_keep = maxf(LONG_SPEED, hv)
			else:
				velocity = -f * 4.0 + Vector3.UP * BACKFLIP_V
				air_move = "backflip"
				air_lock = 0.35
				air_keep = 4.0
			Sfx.play_at("jump", global_position, 0.05, 2.0)
			Fx.dust(global_position, 5, Color("efe3c8"), 0.3)
			jump_chain = 0
			return
		if chain_t > 0.0 and jump_chain >= 1 and jump_chain < 3 and hv > 3.5:
			jump_chain += 1
		else:
			jump_chain = 1
		chain_t = 0.0
		air_move = ""
		velocity.y = JUMP_V[jump_chain - 1]
		Sfx.play_at("jump", global_position, 0.05, 1.0 + jump_chain)
		if jump_chain == 3:
			Fx.dust(global_position, 6, Color("efe3c8"), 0.4)
		return
	if on_ground and just("roll"):
		state = "roll"
		t_state = 0.0
		hits.clear()
		roll_dir = dir.normalized() if dir.length() > 0.1 else _facing()
		model.rotation.y = atan2(roll_dir.x, roll_dir.z)
		Sfx.play_at("roll", global_position, 0.05)
		return
	if Game.has("sword") and just("attack"):
		_start_attack(dir)


func _start_attack(dir: Vector3) -> void:
	combo = (combo + 1) % 3 if combo_t > 0.0 else 0
	state = "attack"
	t_state = 0.0
	hit_done = false
	if dir.length() > 0.1:
		model.rotation.y = atan2(dir.x, dir.z)
	else:
		var e := _nearest_enemy(5.0)
		if e:
			var d: Vector3 = e.global_position - global_position
			model.rotation.y = atan2(d.x, d.z)
	Sfx.play_at("swing", global_position, 0.1)


func _attack(delta: float, dir: Vector3) -> void:
	var dur := 0.38 if combo == 2 else 0.28
	var f := _facing()
	var lunge := 6.0 if t_state < 0.1 else 0.0
	velocity.x = f.x * lunge
	velocity.z = f.z * lunge
	sword.rotation.y = lerpf(1.2, -1.4, clampf(t_state / dur, 0.0, 1.0))
	if not hit_done and t_state >= 0.08:
		hit_done = true
		hits.clear()
		_strike(global_position + f * 1.2 + Vector3(0, 0.9, 0), 1.45 if combo == 2 else 1.25, 2 if combo == 2 else 1, "sword")
	if t_state >= dur:
		state = "normal"
		combo_t = 0.35
		sword.rotation.y = 0.0
	elif t_state > dur * 0.6 and combo < 2 and just("attack"):
		_start_attack(dir)


func _charge_tick(delta: float) -> void:
	if Game.has("sword") and held("attack") and is_on_floor() and (state == "normal" or state == "attack") and not swimming:
		charge += delta
		if charge >= SPIN_CHARGE and int(charge * 8.0) % 2 == 0:
			Fx.sparks(global_position + _facing() * 0.9 + Vector3(0, 1.0, 0), Color("bfe9ff"), 1)
		return
	if charge >= SPIN_CHARGE and (state == "normal" or state == "attack"):
		state = "spin"
		t_state = 0.0
		hits.clear()
		Sfx.play_at("swing", global_position, 0.05, -3.0)
	charge = 0.0


## Hits everything with on_hit() in a sphere (once per swing).
func _strike(pos: Vector3, radius: float, dmg: int, how: String) -> void:
	var sh := SphereShape3D.new()
	sh.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), pos)
	q.collision_mask = 1 | 4 | 8
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	for r in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var c = r.collider
		if c == null or c in hits or c == Game.player or c.is_in_group("coop_helper"):
			continue
		hits.append(c)
		if c.has_method("on_hit"):
			c.on_hit(dmg, global_position, how)


func _nearest_enemy(r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and is_instance_valid(e) and e.is_visible_in_tree():
			var d: float = (e as Node3D).global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = e
	return best


func _facing() -> Vector3:
	return Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))


func _face(dir: Vector3, delta: float, rate: float) -> void:
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-rate * delta))


## Gentle separation from P1 and the other helpers (P1 is never pushed).
func _separate(p, delta: float) -> void:
	var others: Array = [p]
	others.append_array(get_tree().get_nodes_in_group("coop_helper"))
	for o in others:
		if o == self or not is_instance_valid(o) or (o.has_method("is_aboard") and o.is_aboard()):
			continue
		var d: Vector3 = global_position - (o as Node3D).global_position
		d.y = 0.0
		var l := d.length()
		if l < 0.95 and absf(global_position.y - (o as Node3D).global_position.y) < 1.6:
			var away := d / l if l > 0.01 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
			velocity += away * (0.95 - l) * 30.0 * delta * 4.0


# ------------------------------------------------------------------ acrobatics (P1's numbers, player.gd)

func _did(move: String) -> void:
	moves_done[move] = int(moves_done.get(move, 0)) + 1


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


## Same climbable rule (and cache) as P1: player.gd _climbable().
func _climbable(c: Object) -> bool:
	var p = Game.player
	if p != null and is_instance_valid(p) and p.has_method("_climbable"):
		return p._climbable(c)
	return c is StaticBody3D and ((c as StaticBody3D).collision_layer & 1) != 0


## High enough over ground / sea to open a glider (glider.gd air_deploy rule).
func _high_up() -> bool:
	var from := global_position + Vector3(0, 0.5, 0)
	if not _ray(from, from - Vector3(0, 8.0, 0)).is_empty():
		return false
	var sea_gap := global_position.y - (Ocean.height_at(global_position.x, global_position.z) - Game.WATER_Y)
	return sea_gap >= 7.0


func _wall_kick() -> void:
	wall_kick_t = 0.0
	jump_buf = 0.0
	climb_push = 0.0
	climb_cd = 0.3
	jump_chain = 0
	air_move = "wallkick"
	air_lock = 0.22
	air_keep = PL.WALLKICK_PUSH
	velocity = wall_kick_n * PL.WALLKICK_PUSH + Vector3.UP * PL.WALLKICK_V
	model.rotation.y = atan2(wall_kick_n.x, wall_kick_n.z)
	Fx.dust(global_position + Vector3.UP * 0.8 - wall_kick_n * 0.35, 4, Color("efe3c8"), 0.3)
	Sfx.play_at("jump", global_position, 0.05, 3.0)
	_did("wall_kick")


func _start_dive(dir: Vector3) -> void:
	state = "dive"
	t_state = 0.0
	hits.clear()
	jump_chain = 0
	var hd := Vector3(velocity.x, 0, velocity.z)
	var d := dir.normalized() if dir.length() > 0.3 else (hd.normalized() if hd.length() > 0.5 else _facing())
	var spd := clampf(hd.length() + 4.0, 10.0, PL.DIVE_SPEED + 3.0)
	if air_move != "long":
		spd = minf(spd, PL.DIVE_SPEED)
	air_move = ""
	model.rotation.y = atan2(d.x, d.z)
	velocity = d * spd + Vector3.UP * maxf(velocity.y * 0.4, 3.5)
	Sfx.play_at("roll", global_position, 0.05, -2.0)
	_did("dive")


func _dive(delta: float, dir: Vector3) -> void:
	var hd := Vector3(velocity.x, 0, velocity.z)
	if dir.length() > 0.3 and hd.length() > 0.5:
		var nd := hd.normalized().slerp(dir.normalized(), clampf(2.5 * delta, 0.0, 1.0))
		hd = nd * hd.length()
		velocity.x = hd.x
		velocity.z = hd.z
		model.rotation.y = atan2(nd.x, nd.z)
	_strike(global_position + _facing() * 0.8 + Vector3(0, 0.4, 0), 0.8, 1, "roll")
	if is_on_floor() and t_state > 0.05:
		state = "slide"
		t_state = 0.0
		Fx.dust(global_position, 6, Color("efe3c8"), 0.35)
		Sfx.play_at("land", global_position, 0.08, -4.0)
	elif is_on_wall() and t_state > 0.05 and hd.length() < 2.0:
		state = "normal"
		velocity = -_facing() * 3.0 + Vector3.UP * 2.0
	elif t_state > 3.0:
		state = "normal"


func _slide(delta: float) -> void:
	var hd := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, 13.0 * delta)
	velocity.x = hd.x
	velocity.z = hd.z
	_strike(global_position + _facing() * 0.8 + Vector3(0, 0.4, 0), 0.8, 1, "roll")
	if not is_on_floor() and coyote <= 0.0:
		state = "dive"
		t_state = 0.1
		return
	if t_state > 0.1 and just("jump"):
		state = "normal"
		velocity.y = 8.0
		coyote = 0.0
		Sfx.play_at("jump", global_position, 0.05, 1.0)
		return
	if t_state >= PL.SLIDE_T and hd.length() < 3.0:
		state = "normal"


# ------------------------------------------------------------------ free climbing (player.gd rules)

## Push into a steep climbable wall (briefly on the ground, at once in the air).
func _try_grab(dir: Vector3, delta: float) -> void:
	if Game.player != null and Game.player.get("pik") != null:
		return
	if climb_cd > 0.0 or stamina < 4.0 or dir.length() < 0.3 or not is_on_wall() or held_bomb != null:
		climb_push = 0.0
		return
	var wn := Vector3.ZERO
	var colr: Object = null
	for i in get_slide_collision_count():
		var k := get_slide_collision(i)
		var n := k.get_normal()
		if absf(n.y) < 0.6 and _climbable(k.get_collider()):
			wn = n
			colr = k.get_collider()
			break
	if colr == null:
		var fd := Vector3(dir.x, 0, dir.z).normalized()
		var hit := _ray(global_position + Vector3.UP * 0.9, global_position + Vector3.UP * 0.9 + fd * 0.9)
		if hit and absf(hit.normal.y) < 0.6 and _climbable(hit.collider):
			wn = hit.normal
			colr = hit.collider
	if colr == null:
		climb_push = 0.0
		return
	var hn := Vector3(wn.x, 0, wn.z).normalized()
	if dir.normalized().dot(-hn) < 0.55:
		climb_push = 0.0
		return
	climb_push += delta
	if is_on_floor() and not swimming and climb_push < 0.16:
		return
	if not is_on_floor() and not swimming and climb_push < PL.AIR_GRAB_DELAY:
		return
	climb_push = 0.0
	climb_n = wn
	if _ray(global_position + Vector3.UP * 1.25 + hn * 0.2, global_position + Vector3.UP * 1.25 - hn * 1.1).is_empty():
		_try_mantle(hn)
		return
	state = "climb"
	t_state = 0.0
	climb_lunge = 0.0
	swimming = false     # round 3: grab straight out of the sea, like P1
	jump_chain = 0
	air_move = ""
	velocity = Vector3.ZERO
	model.rotation.y = atan2(-hn.x, -hn.z)
	Sfx.play_at("land", global_position, 0.08, -6.0)
	_did("climb")


func _let_go(push: float, up: float = 0.0) -> void:
	state = "normal"
	climb_cd = 0.35
	climb_lunge = 0.0
	var hn := Vector3(climb_n.x, 0, climb_n.z).normalized()
	velocity = hn * push + Vector3(0, up, 0)
	coyote = 0.0


func _climb(delta: float, stick: Vector2) -> void:
	var n := climb_n
	var hn := Vector3(n.x, 0, n.z).normalized()
	var upw := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	var right := (-hn).cross(Vector3.UP).normalized()
	var mv := Vector2(stick.x, -stick.y)
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-hn.x, -hn.z), 1.0 - exp(-14.0 * delta))
	if stamina <= 0.0:
		_let_go(2.0)
		return
	if just("roll") or just("crouch"):
		_let_go(2.5)
		return
	if climb_lunge <= 0.0 and just("jump"):
		if mv.y < -0.5:
			_let_go(6.0, 7.5)
			model.rotation.y = atan2(hn.x, hn.z)
			Sfx.play_at("jump", global_position, 0.05)
			return
		var ld := right * mv.x + upw * maxf(mv.y, 0.0)
		if ld.length() < 0.3:
			ld = upw
		climb_lunge_v = ld.normalized() * 9.5
		climb_lunge = PL.CLIMB_LUNGE_T
		stamina -= PL.COST_CLIMB_JUMP * 0.5
		Sfx.play_at("jump", global_position, 0.05, -2.0)
	if climb_lunge > 0.0:
		climb_lunge -= delta
		velocity = climb_lunge_v - n * 1.5
		climb_ph += delta * 14.0
	else:
		velocity = (right * mv.x + upw * mv.y) * PL.CLIMB_SPEED - n * 1.5
		climb_ph += delta * 7.0 * mv.length()
		stamina -= (PL.CLIMB_DRAIN * clampf(mv.length(), 0.0, 1.0) + PL.CLIMB_HOLD) * 0.5 * delta
	var gp := global_position
	var chest := _ray(gp + Vector3.UP * 1.25 + hn * 0.2, gp + Vector3.UP * 1.25 - hn * 1.1)
	if chest and _climbable(chest.collider):
		var cn: Vector3 = chest.normal
		if cn.y > 0.72:
			_try_mantle(hn)
			return
		if cn.y > -0.45:
			climb_n = climb_n.slerp(cn, 1.0 - exp(-12.0 * delta)).normalized()
	elif chest:
		_let_go(1.5)
		return
	else:
		# round 3 (P1's rule): outside corner, look around it and follow
		if absf(mv.x) > 0.2:
			var sd := right * signf(mv.x)
			var o := gp + Vector3.UP * 1.25 - hn * 0.75 + sd * 0.7
			var h2 := _ray(o, o - sd * 1.5)
			if h2 and absf(h2.normal.y) < 0.6 and _climbable(h2.collider):
				climb_n = h2.normal
				# step round onto the new face (the chest probe would miss it from here)
				global_position = (h2.position as Vector3) + (h2.normal as Vector3) * 0.42 - Vector3.UP * 1.25
				model.rotation.y = atan2(-climb_n.x, -climb_n.z)
				return
		var feet := _ray(gp + Vector3.UP * 0.3 + hn * 0.2, gp + Vector3.UP * 0.3 - hn * 1.1)
		if feet:
			if not _try_mantle(hn) and velocity.y > 0.0:
				velocity.y = 0.0
		else:
			_let_go(1.0)
			return
	# round 3 (P1's rule): inside corner, sliding into another steep face turns onto it
	if absf(mv.x) > 0.2:
		for i in get_slide_collision_count():
			var k := get_slide_collision(i)
			var kn := k.get_normal()
			if absf(kn.y) < 0.6 and kn.dot(climb_n) < 0.8 and kn.dot(right * signf(mv.x)) < -0.3 and _climbable(k.get_collider()):
				climb_n = climb_n.slerp(kn, 1.0 - exp(-10.0 * delta)).normalized()
				break
	# back under the (wavy) sea: let go and swim
	if gp.y < PL.SWIM_Y + Ocean.height_at(gp.x, gp.z) - Game.WATER_Y - 0.3:
		_let_go(0.5)
		return
	if is_on_floor() and mv.y < -0.2 and t_state > 0.2:
		_let_go(0.6)


func _try_mantle(hn: Vector3) -> bool:
	var gp := global_position
	for reach in [0.7, 1.0]:
		var top: Vector3 = gp - hn * float(reach) + Vector3.UP * 2.3
		var hit := _ray(top, top - Vector3.UP * 2.6)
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
		Sfx.play_at("jump", global_position, 0.05, -5.0)
		_did("mantle")
		return true
	return false


func _mantle(_delta: float) -> void:
	var k := clampf(t_state / PL.MANTLE_T, 0.0, 1.0)
	var lift := mantle_to.y + 0.15
	var q := mantle_from
	if k < 0.6:
		q.y = lerpf(mantle_from.y, lift, 1.0 - pow(1.0 - k / 0.6, 2.0))
	else:
		var b := (k - 0.6) / 0.4
		q = Vector3(lerpf(mantle_from.x, mantle_to.x, b), lerpf(lift, mantle_to.y, b), lerpf(mantle_from.z, mantle_to.z, b))
	global_position = q
	velocity = Vector3.ZERO
	if k >= 1.0:
		state = "normal"
		climb_cd = 0.25
		coyote = 0.12


# ------------------------------------------------------------------ hang glider (glider.gd numbers)

func _start_glide(dir: Vector3, spd: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = _facing()
	dir = dir.normalized()
	state = "glide"
	t_state = 0.0
	swimming = false
	air_move = ""
	jump_chain = 0
	glide_heading = atan2(dir.x, dir.z)
	glide_speed = clampf(spd, GliderS.MIN_SPEED, GliderS.MAX_SPEED)
	velocity = dir * glide_speed + Vector3(0, 1.0, 0)
	model.rotation.y = glide_heading
	wing.visible = true
	Sfx.play_at("glide_whoosh", global_position, 0.05, -6.0)
	_did("glide")


func _stow_glider() -> void:
	if wing:
		wing.visible = false
	if state == "glide":
		state = "normal"
	if char_node:
		char_node.rotation.x = 0.0


## Steer left / right, push forward to dive (faster), pull back to climb.
func _glide(delta: float, stick: Vector2) -> void:
	if t_state > 0.35 and (just("roll") or just("crouch")):
		_stow_glider()
		return
	if t_state > 0.25 and is_on_floor():
		_stow_glider()
		Sfx.play_at("land", global_position, 0.05, -2.0)
		return
	if stick.length() < 0.2 and _glide_follow(delta):
		return
	var push := -stick.y
	glide_heading = wrapf(glide_heading - stick.x * GliderS.TURN * delta, -PI, PI)
	glide_speed += (push * 9.0 - (glide_speed - GliderS.TRIM) * 0.35) * delta
	var vy := -GliderS.SINK - maxf(push, 0.0) * 4.0
	if push < 0.0 and glide_speed > GliderS.STALL:
		vy += -push * 3.0
		glide_speed -= -push * 5.0 * delta
	glide_speed = clampf(glide_speed, GliderS.MIN_SPEED, GliderS.MAX_SPEED)
	vy += GliderS.lift_at(global_position)
	var fwd := Vector3(sin(glide_heading), 0, cos(glide_heading))
	velocity = fwd * glide_speed + Vector3(0, vy, 0) + GliderS.wind_vec() * 0.3
	model.rotation.y = lerp_angle(model.rotation.y, glide_heading, 1.0 - exp(-10.0 * delta))


## Round 3: this helper's spot in a little flock round a gliding P1: P2 and
## P3 on her wingtips, P4 / P5 further out, the rest just below and behind
## (the camera looks down from behind her, so nobody hides her or drifts
## off screen). (side, back, up) in metres, P1's flight frame.
const GLIDE_SLOTS := [Vector3(-3.0, 1.0, -1.0), Vector3(3.0, 1.0, -1.0), Vector3(-5.6, 2.0, -1.6), Vector3(5.6, 2.0, -1.6),
	Vector3(-1.6, 1.4, -3.2), Vector3(1.6, 1.4, -3.2), Vector3(0.0, 2.6, -5.2)]


func glide_slot() -> Vector3:
	var p = Game.player
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	var fwd := hv.normalized() if hv.length() > 1.0 else Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var side := Vector3(fwd.z, 0, -fwd.x)
	var s: Vector3 = GLIDE_SLOTS[clampi(num - 2, 0, GLIDE_SLOTS.size() - 1)]
	return p.global_position + side * s.x - fwd * s.y + Vector3(0, s.z, 0)


## Hands off the stick while P1 glides = fly in formation with her. Returns
## false if P1 isn't gliding (then the helper just glides on alone).
func _glide_follow(delta: float) -> bool:
	var p = Game.player
	if p == null or not is_instance_valid(p) or str(p.state) != "glide":
		return false
	var slot := glide_slot()
	var to := slot - global_position
	var want := Vector3(p.velocity.x, 0, p.velocity.z) + Vector3(to.x, 0, to.z) * 1.4
	if want.length() > 0.5:
		var th := atan2(want.x, want.z)
		var turn := clampf(angle_difference(glide_heading, th), -GliderS.TURN * 1.5 * delta, GliderS.TURN * 1.5 * delta)
		glide_heading = wrapf(glide_heading + turn, -PI, PI)
	glide_speed = move_toward(glide_speed, clampf(want.length(), GliderS.MIN_SPEED, GliderS.MAX_SPEED + 4.0), 12.0 * delta)
	var vy := clampf(p.velocity.y + to.y * 1.5, -9.0, 6.0) + GliderS.lift_at(global_position)
	var fwd := Vector3(sin(glide_heading), 0, cos(glide_heading))
	velocity = fwd * glide_speed + Vector3(0, vy, 0)
	model.rotation.y = lerp_angle(model.rotation.y, glide_heading, 1.0 - exp(-10.0 * delta))
	return true


# ------------------------------------------------------------------ Spout (P1's nozzle, unlimited water)

## Hold Triangle while P1 has Spout slotted: her current nozzle, bottomless tank.
func _spout(delta: float) -> void:
	if not held("item") or mode != "play" or swimming or state == "climb" or state == "glide":
		spout_charge = 0.0
		return
	var nz := "hover"
	var pk = Game.player.get("pack") if Game.player else null
	if pk != null and is_instance_valid(pk) and "nozzle" in pk:
		nz = str(pk.nozzle)
	var f := _facing()
	match nz:
		"hover":
			air_move = ""
			if is_on_floor():
				velocity.y = maxf(velocity.y, 4.0)
			else:
				velocity.y = move_toward(velocity.y, HOVER_LIFT, 60.0 * delta)
			if Engine.get_physics_frames() % 3 == 0:
				Fx.sparks(global_position + Vector3(0, 0.3, 0), Color("bfeaff"), 2)
		"rocket":
			spout_charge += delta
			velocity.x *= exp(-8.0 * delta)
			velocity.z *= exp(-8.0 * delta)
			if spout_charge >= 0.85:
				spout_charge = 0.0
				velocity.y = 25.0
				air_move = ""
				jump_chain = 0
				coyote = 0.0
				Sfx.play_at("splash", global_position, 0.05, 2.0)
				Fx.splash(global_position)
		"turbo":
			velocity.x = f.x * TURBO_SPEED
			velocity.z = f.z * TURBO_SPEED
			var sea_y: float = Ocean.height_at(global_position.x, global_position.z)
			if not is_on_floor() and global_position.y < sea_y + 0.4:
				velocity.y = (sea_y + 0.08 - global_position.y) * 14.0
				swimming = false
				coyote = 0.12
		_:
			# spray: a squirt that calls on_water() on things ahead
			if Engine.get_physics_frames() % 4 == 0:
				Fx.sparks(global_position + Vector3(0, 1.1, 0) + f * 1.5, Color("6fd0ff"), 3)
				var sh := SphereShape3D.new()
				sh.radius = 1.2
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = sh
				q.transform = Transform3D(Basis(), global_position + Vector3(0, 1.0, 0) + f * 2.4)
				q.collision_mask = 1 | 4 | 8
				q.collide_with_areas = true
				q.exclude = [get_rid()]
				for r in get_world_3d().direct_space_state.intersect_shape(q, 12):
					var c = r.collider
					if c != null and c.has_method("on_water"):
						c.on_water(self)
	# [spout hook] draw this helper's jets with P1's pooled Spout effects (waterpack.gd helper_fx)
	if pk != null and is_instance_valid(pk) and pk.has_method("helper_fx") and backpack != null:
		(backpack.get_node("SpoutModel/Jets") as Node3D).rotation.x = PI * 0.5 if nz == "turbo" else 0.0
		pk.helper_fx(self, nz, backpack.global_transform, f)
	spout_used = nz


# ------------------------------------------------------------------ horse tower (coop.gd seats)

func _mount_horse() -> void:
	mode = "horse"
	state = "normal"
	shape.disabled = true
	swimming = false
	_stow_glider()
	if held_bomb != null and is_instance_valid(held_bomb):
		held_bomb.queue_free()
		held_bomb = null
	hop_t = 0.0
	hop_from = global_position
	velocity = Vector3.ZERO
	Sfx.play_at("jump", global_position, 0.05, 3.0)


## Stacked on Wren's head (or a spare horse's saddle): glued to the horse,
## flailing through every flip it does.
func _horse_tick(delta: float, locked: bool) -> void:
	var co = load("res://scripts/coop.gd").inst
	if co == null:
		return
	var seat: Array = co.horse_seat(self)
	var hz: Node3D = seat[0]
	if hz == null or not is_instance_valid(hz):
		return
	var lvl: int = seat[1]
	var on_p1: bool = seat[2]
	var hb: Basis = (Basis(Vector3.UP, hz.rotation.y) * hz.stunt_rot).orthonormalized()
	var h_off := (1.0 + 1.25 * float(lvl - 1)) if on_p1 else (-0.35 if lvl == 0 else 0.8 + 1.25 * float(lvl - 1))
	var wobble := Vector3(sin(anim_t * 2.3 + num) * 0.05 * float(lvl), 0, 0)
	var want: Vector3 = hz.seat_point() + hb * (Vector3.UP * h_off + wobble)
	# round 3: Cross = a little somersault hop off your perch, landing back on it
	if not locked and horse_hop <= 0.0 and hop_t >= 0.4 and just("jump"):
		horse_hop = HORSE_HOP_T
		horse_hops += 1
		_did("horse_hop")
		Sfx.play_at("jump", global_position, 0.05, 2.0 + float(num) * 0.3)
	var hop_k := 0.0
	if horse_hop > 0.0:
		horse_hop = maxf(0.0, horse_hop - delta)
		hop_k = 1.0 - horse_hop / HORSE_HOP_T
		want += Vector3.UP * sin(hop_k * PI) * 1.7
	hop_t += delta
	if hop_t < 0.4:
		var k := hop_t / 0.4
		global_position = hop_from.lerp(want, k) + Vector3(0, sin(k * PI) * 2.5, 0)
	else:
		global_position = want
	velocity = hz.velocity
	model.transform.basis = hb
	var wild: bool = str(hz.get("stunt")) != "" or not hz.is_on_floor()
	if char_node:
		var amp := 0.5 if wild else 0.08
		char_node.rotation.z = sin(anim_t * (17.0 if wild else 3.0) + num) * amp
		char_node.rotation.x = sin(anim_t * 13.0 + num * 2.0) * 0.35 if wild else lerpf(char_node.rotation.x, 0.0, 0.2)
		char_node.position.y = absf(sin(anim_t * 9.0 + num)) * (0.15 if wild else 0.03)
		if horse_hop > 0.0:
			char_node.rotation.x = -TAU * hop_k
			char_node.rotation.z = 0.0
	if not locked:
		_items(Vector3.ZERO)


func _hop_off_horse() -> void:
	mode = "play"
	state = "normal"
	model.transform.basis = Basis(Vector3.UP, model.rotation.y)
	if char_node:
		char_node.rotation = Vector3.ZERO
		char_node.position.y = 0.0
	shape.disabled = false
	place_near_p1()
	velocity = Vector3(0, 5.0, 0)
	Fx.dust(global_position, 5, Color("efe3c8"), 0.4)


# ------------------------------------------------------------------ items

func _items(dir: Vector3) -> void:
	if held_bomb != null and is_instance_valid(held_bomb):
		held_bomb.global_position = global_position + Vector3(0, 2.0, 0)
	if just("fire") and fire_cd <= 0.0:
		shoot_bow()
	if Game.slot_item == "spout":
		_spout(get_physics_process_delta_time())
	elif just("item") and item_cd <= 0.0:
		use_item()


## P1's bow, unlimited arrows. Aims at the nearest enemy in front.
func shoot_bow() -> bool:
	if not Game.has("bow"):
		return false
	fire_cd = 0.35
	var f := _facing()
	var spawn := global_position + Vector3(0, 1.2, 0) + f * 0.6
	var aim := f
	var best := deg_to_rad(25.0)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var tp: Vector3 = (e as Node3D).global_position + Vector3(0, 0.6, 0)
		if tp.distance_to(spawn) > 40.0:
			continue
		var a := f.angle_to((tp - spawn).normalized())
		if a < best:
			best = a
			aim = (tp - spawn).normalized()
	var a2 := Arrow.new()
	Game.main.add_child(a2)
	a2.launch(spawn, aim * 58.0 + Vector3(0, 1.0, 0), [get_rid()])
	Sfx.play_at("arrow", global_position)
	return true


## P1's equipped item (Game.slot_item), unlimited ammo. Returns the item used.
func use_item() -> String:
	var id := Game.slot_item
	item_cd = 0.4
	var f := _facing()
	var hand := global_position + Vector3(0, 1.2, 0) + f * 0.5
	match id:
		"bombs":
			var BombS = load("res://scripts/bomb.gd")
			if held_bomb != null and is_instance_valid(held_bomb):
				held_bomb.vel = f * (15.0 if mode == "boat" else 9.0) + Vector3(0, 8.0, 0)
				held_bomb.state = "fly"
				held_bomb = null
				Sfx.play_at("bomb_throw", global_position, 0.1)
			else:
				held_bomb = BombS.spawn(global_position + Vector3(0, 2.0, 0), Vector3.ZERO, BombS.FUSE)
				held_bomb.state = "coop_held"   # not "held": P1's bomb code ignores it
		"icerod":
			var IceS = load("res://scripts/icerod.gd")
			var b = IceS.Bolt.new()
			Game.main.add_child(b)
			b.launch(hand, (f + Vector3(0, -0.18, 0)).normalized() * IceS.SPEED, [get_rid()])
			Sfx.play_at("arrow", global_position, 0.05, 2.0)
		"grapple":
			_grapple(f)
		"spout":
			pass    # held, not tapped: _spout()
		"":
			pass
		_:
			# keepsakes / tools without a helper version: a happy hop
			if is_on_floor():
				velocity.y = 6.0
			Fx.sparks(global_position + Vector3(0, 1.8, 0), col, 4)
	return id


## Claw Glove (helper version): zip to a golden ring ahead, or yank the
## grapple target ahead toward the helper.
func _grapple(f: Vector3) -> void:
	var hand := global_position + Vector3(0, 1.2, 0)
	var best = null
	var ba := deg_to_rad(35.0)
	for n in get_tree().get_nodes_in_group("grapple_target"):
		if not (n is Node3D) or not n.is_visible_in_tree():
			continue
		var tp: Vector3 = (n as Node3D).global_position
		var dist := hand.distance_to(tp)
		if dist > 32.0 or dist < 1.5:
			continue
		var a := f.angle_to(Vector3(tp.x - hand.x, 0, tp.z - hand.z).normalized())
		if a < ba:
			ba = a
			best = n
	Sfx.play_at("arrow", global_position, 0.0, 2.0)
	if best == null:
		return
	_cable_flash(hand, (best as Node3D).global_position)
	if best.has_method("landing"):
		var to: Vector3 = best.landing()
		var tw := create_tween()
		tw.tween_property(self, "global_position", to, clampf(global_position.distance_to(to) / 26.0, 0.25, 0.9)).set_trans(Tween.TRANS_SINE)
		velocity = Vector3.ZERO
	elif best.has_method("on_grapple"):
		best.on_grapple(global_position)


func _cable_flash(a: Vector3, b: Vector3) -> void:
	var c := Node3D.new()
	Game.main.add_child(c)
	c.global_position = a
	Toon.box(c, Vector3(0.05, 0.05, 1.0), Color("2b2f45"), Vector3(0, 0, -0.5), Vector3.ZERO, false)
	if absf((b - a).normalized().y) < 0.99:
		c.look_at(b, Vector3.UP)
	c.scale = Vector3(1, 1, a.distance_to(b))
	get_tree().create_timer(0.25).timeout.connect(c.queue_free)


# ------------------------------------------------------------------ damage

## Enemy contact: a helper standing in a fight gets nipped now and then.
## (On top of enemies targeting the nearest player: Game.target_near.)
func _hurt_check() -> void:
	if invuln > 0.0 or hurt_cd > 0.0 or state == "roll" or state == "spin":
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e) or not e.is_visible_in_tree():
			continue
		if "hp" in e and int(e.get("hp")) <= 0:
			continue
		var d: Vector3 = (e as Node3D).global_position - global_position
		if absf(d.y) < 1.5 and Vector2(d.x, d.z).length() < 1.05:
			hurt(1, (e as Node3D).global_position)
			return


func hurt(halves: int, from: Vector3 = Vector3.INF) -> bool:
	if invuln > 0.0 or Game.health <= 0:
		return false
	hurt_cd = 1.4
	invuln = 1.2
	var Coop = load("res://scripts/coop.gd")
	Coop.shared_damage(halves)
	Sfx.play_at("hurt", global_position, 0.05, 3.0)
	if from != Vector3.INF and mode == "play":
		var away := global_position - from
		away.y = 0.0
		knock = away.normalized() * 9.0
		velocity.y = 4.0
		state = "hurt"
		t_state = 0.0
	return true


# ------------------------------------------------------------------ rubber band

func _on_screen() -> bool:
	if Game.rig == null or Game.rig.cam == null:
		return true
	var cam: Camera3D = Game.rig.cam
	if Game.rig.get("mode") == "cine" and Game.rig.cine_cam:
		cam = Game.rig.cine_cam
	return cam.is_position_in_frustum(global_position + Vector3(0, 0.8, 0))


func _rubber_band(delta: float, p) -> void:
	var far: bool = global_position.distance_to(p.global_position) > FAR
	if global_position.y < -25.0:
		start_toss()
		return
	if far or not _on_screen():
		offscreen_t += delta
		if offscreen_t > OFFSCREEN_GRACE or global_position.distance_to(p.global_position) > FAR * 2.0:
			start_toss()
	else:
		offscreen_t = 0.0


## Cartoon ragdoll toss back to P1's side.
func start_toss() -> void:
	var p = Game.player
	if p == null:
		return
	offscreen_t = 0.0
	mode = "toss"
	state = "normal"
	t_state = 0.0
	toss_from = global_position
	toss_to = spot_near_p1()
	shape.disabled = true
	velocity = Vector3.ZERO
	Fx.dust(global_position, 4, Color("efe3c8"), 0.4)
	Sfx.play_at("roll", toss_to, 0.05, 4.0)


func _toss(delta: float) -> void:
	t_state += delta
	var k := clampf(t_state / TOSS_TIME, 0.0, 1.0)
	var p = Game.player
	if p:
		toss_to = toss_to.lerp(spot_near_p1(), 1.0 - exp(-2.0 * delta)) if k < 0.7 else toss_to
	var h := clampf(toss_from.distance_to(toss_to) * 0.35, 4.0, 14.0)
	global_position = toss_from.lerp(toss_to, k) + Vector3(0, sin(k * PI) * h, 0)
	model.rotation.x += delta * 14.0
	model.rotation.z = sin(t_state * 11.0) * 0.6
	if k >= 1.0:
		mode = "play"
		model.rotation.x = 0.0
		model.rotation.z = 0.0
		shape.disabled = false
		velocity = Vector3(0, 2.0, 0)
		Fx.dust(global_position, 6, Color("efe3c8"), 0.4)
		Sfx.play_at("land", global_position, 0.05, -2.0)


## A free spot beside / behind P1, on the ground (raycast), never inside walls.
func spot_near_p1() -> Vector3:
	var p = Game.player
	var base: Vector3 = p.global_position
	# beside / ahead of P1 as the camera sees her: never between her and the camera
	var fwd := Vector3.FORWARD
	if Game.rig and Game.rig.cam:
		fwd = -Game.rig.cam.global_transform.basis.z
	elif "model" in p and p.model:
		fwd = Vector3(sin(p.model.global_rotation.y), 0, cos(p.model.global_rotation.y))
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var side := Vector3(-fwd.z, 0, fwd.x)
	var offs: Array = [side * 1.5, -side * 1.5, side * 2.6 + fwd * 0.8, -side * 2.6 + fwd * 0.8, fwd * 1.8 + side * 0.9, fwd * 1.8 - side * 0.9, fwd * 2.7]
	var o: Vector3 = offs[clampi(num - 2, 0, offs.size() - 1)]
	var want: Vector3 = base + o
	var space := get_world_3d().direct_space_state
	# don't land on the far side of a wall
	var q := PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.9, 0), want + Vector3(0, 0.9, 0), 1)
	var hit := space.intersect_ray(q)
	if hit:
		want = base
	var g := PhysicsRayQueryParameters3D.create(want + Vector3(0, 3.0, 0), want + Vector3(0, -6.0, 0), 1)
	var gh := space.intersect_ray(g)
	if gh:
		want.y = (gh.position as Vector3).y + 0.05
	return want


func place_near_p1() -> void:
	global_position = spot_near_p1()
	velocity = Vector3.ZERO
	state = "normal"
	offscreen_t = 0.0


# ------------------------------------------------------------------ boat

func _board() -> void:
	mode = "boat"
	state = "normal"
	shape.disabled = true
	velocity = Vector3.ZERO
	swimming = false
	if held_bomb != null and is_instance_valid(held_bomb):
		held_bomb.queue_free()
		held_bomb = null
	Sfx.play_at("jump", global_position, 0.05, 3.0)


## Floorboard spots (boat local, boat_model.gd frame): clear of Wren's seat
## (z -1.2), the mast (z 1.3) and the monkeys' spots (z >= 2.0).
const DECK_SLOTS := [Vector3(-0.6, 0.44, -2.3), Vector3(0.6, 0.44, -2.3), Vector3(-0.75, 0.44, -0.2), Vector3(0.75, 0.44, -0.2),
	Vector3(-0.75, 0.44, 0.6), Vector3(0.75, 0.44, 0.6), Vector3(0.0, 0.44, -2.75)]


func deck_pos() -> Vector3:
	var b: Node3D = Game.boat
	var slot: Vector3 = DECK_SLOTS[clampi(num - 2, 0, DECK_SLOTS.size() - 1)]
	return b.to_global(slot)


func _boat_tick(delta: float, locked: bool) -> void:
	var b: Node3D = Game.boat
	var want := deck_pos()
	global_position = global_position.lerp(want, 1.0 - exp(-14.0 * delta)) if global_position.distance_to(want) < 6.0 else want
	global_position.y = want.y + absf(sin(anim_t * 5.0 + num)) * 0.04
	if locked:
		return
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	if mv.length() > 0.2:
		var yaw: float = Game.rig.yaw if Game.rig else 0.0
		var dir := Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y)
		_face(dir, delta, 10.0)
	else:
		model.rotation.y = lerp_angle(model.rotation.y, b.global_rotation.y, 1.0 - exp(-2.0 * delta))
	if just("jump"):
		model.position.y = 0.0
		create_tween().tween_property(model, "position:y", 0.0, 0.35).from(0.6)
	_items(Vector3.ZERO)


func _hop_off() -> void:
	mode = "play"
	shape.disabled = false
	place_near_p1()
	velocity = Vector3(0, 5.0, 0)


func _board_plane() -> void:
	mode = "plane"
	state = "normal"
	if wing:
		wing.visible = false
	shape.disabled = true
	velocity = Vector3.ZERO
	swimming = false
	Sfx.play_at("jump", global_position, 0.05, 3.0)


func _plane_tick(delta: float, pl: Node3D) -> void:
	var seats: Array = pl.get("wing_seats") if "wing_seats" in pl else []
	var slot_i := maxi(0, num - 2)
	var local_s: Vector3 = seats[slot_i % seats.size()] if not seats.is_empty() else Vector3(2.0, 2.58, 1.0)
	var cr: Node3D = pl.get("craft_root") if "craft_root" in pl else pl
	global_position = cr.to_global(local_s)
	model.rotation.y = float(pl.get("heading"))
	velocity = pl.velocity
	anim_t += delta
	if char_node:
		char_node.position.y = absf(sin(anim_t * 6.5 + float(num))) * 0.08
	if (just("attack") or just("fire")) and pl.has_method("fire_coop_balloon"):
		pl.call("fire_coop_balloon", global_position + Vector3(0, 0.7, 0), col)


func eject_from_plane(fwd: Vector3, spd: float) -> void:
	mode = "play"
	shape.disabled = false
	var spread := Vector3(-fwd.z, 0.0, fwd.x).normalized() * (float(num - 2) * 1.8 - 1.5)
	global_position += Vector3(0, 1.6, 0) + spread
	_start_glide(fwd, spd)


func exit_plane_ground(at: Vector3) -> void:
	mode = "play"
	state = "normal"
	shape.disabled = false
	global_position = at
	velocity = Vector3(0, 4.0, 0)


func is_aboard() -> bool:
	return mode == "boat" or mode == "horse" or mode == "plane"


# ------------------------------------------------------------------ looks

func _animate(delta: float) -> void:
	if char_node == null:
		return
	var hv := Vector2(velocity.x, velocity.z).length()
	var bob := 0.0
	if is_on_floor() and hv > 0.5 and state == "normal":
		bob = absf(sin(anim_t * (9.0 + hv))) * 0.12
	char_node.position.y = lerpf(char_node.position.y, bob, 1.0 - exp(-20.0 * delta))
	char_node.rotation.y = 0.0
	if state == "glide":
		char_node.rotation.x = lerp_angle(char_node.rotation.x, 1.25, 1.0 - exp(-10.0 * delta))
		char_node.rotation.z = lerpf(char_node.rotation.z, clampf(-(inp.get("move", Vector2.ZERO) as Vector2).x * 0.4, -0.4, 0.4), 1.0 - exp(-6.0 * delta))
		return
	if state == "climb" or state == "mantle":
		char_node.rotation.x = lerp_angle(char_node.rotation.x, -0.12, 1.0 - exp(-10.0 * delta))
		char_node.rotation.z = sin(climb_ph) * 0.12
		char_node.position.y = absf(sin(climb_ph)) * 0.05
		return
	if state == "dive" or state == "slide":
		char_node.rotation.x = lerp_angle(char_node.rotation.x, 1.35, 1.0 - exp(-14.0 * delta))
		char_node.position.y = lerpf(char_node.position.y, 0.25, 1.0 - exp(-14.0 * delta))
		return
	# flips: backflip and the 3rd jump spin the body; side flip / wall kick cartwheel
	var cart := not is_on_floor() and (air_move == "sideflip" or air_move == "wallkick")
	if cart:
		char_node.rotation.z += delta * 12.0
	if not is_on_floor() and (air_move == "backflip" or jump_chain == 3):
		char_node.rotation.x -= delta * (11.0 if air_move == "backflip" else -11.0)
	elif state == "roll":
		char_node.rotation.x += delta * 18.0
	else:
		char_node.rotation.x = lerp_angle(char_node.rotation.x, 0.0, 1.0 - exp(-14.0 * delta))
	if not cart:
		char_node.rotation.z = lerp_angle(wrapf(char_node.rotation.z, -PI, PI), clampf(-hv * 0.012, -0.12, 0.12), 1.0 - exp(-10.0 * delta))
	if state != "attack":
		sword.rotation.y = lerpf(sword.rotation.y, 0.0, 1.0 - exp(-10.0 * delta))


func _ring_tick() -> void:
	if ring == null:
		return
	var at := global_position + Vector3(0, 0.06, 0)
	if mode == "play" and not is_on_floor() and not swimming:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -12.0, 0), 1)
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if h:
			at = (h.position as Vector3) + Vector3(0, 0.06, 0)
	ring.global_position = at
	ring.visible = mode != "toss" and mode != "pick"
	# round 3: the glider only shows while gliding (a toss / boat / horse hop
	# used to leave it up over their head)
	if wing and wing.visible and (state != "glide" or mode != "play"):
		wing.visible = false
