extends CharacterBody3D
## A couch co-op helper (P2..P8, coop agent). A light controller with
## player.gd's movement numbers: run / sprint, triple jump, backflip, long
## jump, ground pound, roll, swim, a 3-hit sword combo and the spin attack.
## Reads ONLY its own pad (Input.get_joy_axis / is_joy_button_pressed by
## device), or `sim` (tests). Uses P1's bow and equipped item with unlimited
## ammo. Damage comes out of the shared health (coop.gd hurt()).
## Owned and spawned by coop.gd.

const Roster = preload("res://scripts/coop_roster.gd")
const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Arrow = preload("res://scripts/arrow.gd")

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
		char_node.queue_free()
	char_node = Roster.build(char_i, col)
	model.add_child(char_node)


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
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT):
			mv.x = -1.0
		if Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT):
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
	model.visible = invuln <= 0.0 or int(invuln * 16.0) % 2 == 0
	sword.visible = Game.has("sword")
	var locked: bool = not Game.can_act() or str(p.state) == "cutscene"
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
	if locked:
		_frozen(delta, p)
		was_locked = true
		_ring_tick()
		return
	if was_locked:
		was_locked = false
		if global_position.distance_to(p.global_position) > 14.0 or not _on_screen():
			place_near_p1()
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
	if not swimming and global_position.y < sy - 0.15:
		swimming = true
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
			"hurt":
				velocity.x = knock.x
				velocity.z = knock.z
				knock = knock.move_toward(Vector3.ZERO, 30.0 * delta)
				if t_state > 0.3:
					state = "normal"
			_:
				_normal(delta, dir, mult)
		_charge_tick(delta)
		if not (state == "pound" and t_state < 0.22):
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
	move_and_slide()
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
	var accel := 60.0 if on_ground else 22.0
	if air_move != "" and not on_ground:
		target = dir * maxf(speed, air_keep) if dir.length() > 0.1 else Vector3(velocity.x, 0, velocity.z)
		accel = 10.0
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	if not crouch:
		_face(dir, delta, 14.0)
	# air: ground pound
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
		var hv := Vector2(velocity.x, velocity.z).length()
		var f := _facing()
		if crouch or held("crouch"):
			if hv >= 4.5:
				var d := Vector3(velocity.x, 0, velocity.z).normalized()
				velocity = d * maxf(LONG_SPEED, hv) * mult + Vector3.UP * LONG_V
				air_move = "long"
				air_keep = maxf(LONG_SPEED, hv)
			else:
				velocity = -f * 4.0 + Vector3.UP * BACKFLIP_V
				air_move = "backflip"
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


# ------------------------------------------------------------------ items

func _items(dir: Vector3) -> void:
	if held_bomb != null and is_instance_valid(held_bomb):
		held_bomb.global_position = global_position + Vector3(0, 2.0, 0)
	if just("fire") and fire_cd <= 0.0:
		shoot_bow()
	if just("item") and item_cd <= 0.0:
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
## (Enemies only target P1; this is how helpers share the risk.)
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


func is_aboard() -> bool:
	return mode == "boat"


# ------------------------------------------------------------------ looks

func _animate(delta: float) -> void:
	if char_node == null:
		return
	var hv := Vector2(velocity.x, velocity.z).length()
	var bob := 0.0
	if is_on_floor() and hv > 0.5 and state == "normal":
		bob = absf(sin(anim_t * (9.0 + hv))) * 0.12
	char_node.position.y = lerpf(char_node.position.y, bob, 1.0 - exp(-20.0 * delta))
	# flips: backflip and the 3rd jump spin the body
	if not is_on_floor() and (air_move == "backflip" or jump_chain == 3):
		char_node.rotation.x -= delta * (11.0 if air_move == "backflip" else -11.0)
	elif state == "roll":
		char_node.rotation.x += delta * 18.0
	else:
		char_node.rotation.x = lerp_angle(char_node.rotation.x, 0.0, 1.0 - exp(-14.0 * delta))
	char_node.rotation.z = lerpf(char_node.rotation.z, clampf(-hv * 0.012, -0.12, 0.12), 1.0 - exp(-6.0 * delta))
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
