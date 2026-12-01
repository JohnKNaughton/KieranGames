extends CharacterBody3D
## A rideable toon horse. Chunky barrel body, big eyes, tufty mane and tail.
## CONTRACT (keep the signature):
##   const HorseScript = preload("res://scripts/horse.gd")
##   HorseScript.spawn(parent, pos, look, horse_name) -> Node3D
##   HorseScript.preset("chestnut") -> look Dictionary
## look keys (all optional): coat: Color, mane: Color, socks: Color,
## blaze: bool, spots: Color, size: float (1.0 = normal), saddle: Color, fancy: bool
##
## Unridden it idles, grazes and wanders within ~6 m of its anchor, and perks
## up when Wren comes close. Interact to ride. While ridden this node drives the
## movement (Wren's player.gd just sits on seat_point()): steer with move,
## sprint spends a spur for a gallop burst, jump is a big hop, interact
## dismounts (or rides aboard Old Rudder when he's close).
## Horses never swim: they stop at the shoreline, and if one ends up in the sea
## it scrambles back to the last dry spot.
## Persistence: Game.horses[id] = save_state(); Game.horse_with = id.

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")

const WALK := 7.0
const TROT := 11.0
const GALLOP := 18.0
const GRAVITY := 26.0
const JUMP_V := 11.6            # ~2.6 m high with GRAVITY 26
## Triple jump: jump again right as you land, while moving; each hop goes higher.
const CHAIN_JUMP_V := [11.6, 14.0, 17.0]   # ~2.6 m, ~3.8 m, ~5.6 m
const CHAIN_WINDOW := 0.3
const CHAIN_MIN_SPEED := 6.0
## Horse stunts (same inputs as Wren on foot; crouch = C / R2):
##   crouch + jump stopped     -> backflip       crouch + jump at a trot/gallop -> long jump
##   reverse the stick + jump  -> side flip      crouch in the air -> belly-flop ground pound
##   attack in the air at speed -> superhero dive. Hop 2 of the triple jump spins,
##   hop 3 is a full front flip. Stunts never hurt anyone riding.
const HB_BACKFLIP_V := 18.5      # ~6.6 m: the highest horse jump
const HB_BACKFLIP_BACK := 5.0
const HB_SIDEFLIP_V := 17.5      # ~5.9 m
const HB_SIDEFLIP_FWD := 7.0
const HB_LONG_V := 9.5           # ~1.7 m high, ~16 m long
const HB_LONG_SPEED := 24.0
const HB_LONG_MIN := 9.0
const HB_POUND_HANG := 0.34
const HB_POUND_V := 34.0
const HB_POUND_R := 4.2
const HB_DIVE_MIN := 8.0
const HB_DIVE_SPEED := 24.0
const FLIP_DUR := {"spin": 0.75, "flip": 1.05, "backflip": 1.1, "sideflip": 1.0}
signal stunt_performed(move: String)
const MAX_SPURS := 4
const SPUR_TIME := 1.5          # seconds of gallop per spur
const SPUR_RECHARGE := 2.4      # seconds per spur to refill
const WANDER_R := 6.0
const DECK_SEAT := Vector3(0, 0.44, -1.2)   # = boat_model.gd SEAT

var horse_name := ""
var id := ""
var look := {}
var sz := 1.0
var interact_radius := 3.0

# --- state ---
var home := Vector3.ZERO
var anchor := Vector3.ZERO
var last_safe := Vector3.ZERO
var rider = null                # the player while ridden
var follow: Node3D = null       # co-op spare horse: trots after this horse (no rider)
var follow_off := Vector3.ZERO  # where, in the leader's frame
var aboard = null               # the boat while on Old Rudder's deck
var heading := 0.0
var speed := 0.0
var turn_vel := 0.0
var hold_t := 0.0
var gallop_t := 0.0
var spurs := float(MAX_SPURS)
var recharge_delay := 0.0
var sprint_was := false
var air_t := 0.0
var water_cd := 0.0
var safe_t := 0.0
var trample_t := 0.0
var trampled := {}
var ai := "idle"
var ai_t := 2.0
var wander_to := Vector3.ZERO
var noticed := false
var nicker_cd := 0.0
var sparkle_t := 0.0
var _ready_done := false

# --- model ---
var model: Node3D
var torso: Node3D
var neck: Node3D
var head: Node3D
var tail: Node3D
var tail_segs: Array = []
var legs: Array = []            # [pivot, knee] x4: LF, RF, LH, RH
var ears: Array = []
var eyes: Array = []
var mane_tufts: Array = []
var shapes: Array = []
var t := 0.0
var ph := 0.0
var foot_prev := [0.0, 0.0, 0.0, 0.0]
var blink_t := 2.0
var dust_t := 0.0
var sq := 0.0
var was_air := false
var jump_chain := 0             # 0 none, 1-3 = which hop of the triple jump
var chain_window := 0.0
var ride_air := false
var leap_t := -1.0              # (legacy, unused: the third hop is now a front flip)
# --- stunts
var stunt := ""                 # "" | spin flip backflip sideflip long pound splat dive slide stagger
var stunt_t := 0.0
var stunt_done := false         # the flip's rotation finished in the air
var stunt_turns := 0.0          # completed fraction of the flip/spin (for tests)
var stunt_peak_turns := 0.0
var flip_side := 1.0
var yaw_off := 0.0              # side flip: visual yaw that unwinds to the new heading
var stagger_from := Quaternion.IDENTITY
var cheer_t := 0.0              # > 0: successful landing, Wren cheers
var skid_t := 0.0
var skid_dir := 0.0
var crouch_prev := false
var crouch_k := 0.0
var lean_z := 0.0
var pitch_x := 0.0
var stunt_rot := Basis()        # the model's stunt rotation (horse-local), Wren copies it
var stunt_stretch := Vector3.ONE
var pound_hit := false
var look_yaw := 0.0
var graze_k := 0.0
var perk_k := 0.0


static func spawn(parent: Node, pos: Vector3, look_: Dictionary = {}, name_: String = "Horse") -> Node3D:
	var h = load("res://scripts/horse.gd").new()
	h.horse_name = name_
	h.id = name_
	h.look = look_
	h.position = pos
	parent.add_child(h)
	return h


## Named default looks for the stable.
static func preset(kind: String) -> Dictionary:
	match kind:
		"chestnut":
			return {"coat": Color("a8552a"), "mane": Color("5e2812"), "blaze": true, "saddle": Color("7a3b1c")}
		"dapple", "grey", "dapple_grey":
			return {"coat": Color("c9ccd3"), "mane": Color("5f636e"), "spots": Color("9da2ad"), "socks": Color("eef0f4"), "saddle": Color("2f4d7a")}
		"black":
			return {"coat": Color("2e2a36"), "mane": Color("17131c"), "socks": Color("f4f1ea"), "blaze": true, "saddle": Color("a8322d")}
		"palomino":
			return {"coat": Color("e8b968"), "mane": Color("fbf4e2"), "saddle": Color("6b8f3a")}
		"pinto", "paint":
			return {"coat": Color("f3ede2"), "mane": Color("3a2a20"), "spots": Color("8b4a22"), "saddle": Color("2a8a8a")}
		"pony":
			return {"coat": Color("d39a62"), "mane": Color("f6e3bd"), "size": 0.72, "blaze": true, "saddle": Color("d0457a")}
		"fancy", "gold":
			return {"coat": Color("f0c24e"), "mane": Color("fffaf0"), "socks": Color("fffaf0"), "fancy": true, "size": 1.08, "saddle": Color("6a2c8f")}
	return {"coat": Color("8f5a2e"), "mane": Color("3e2414"), "saddle": Color("7a4a24")}


static func preset_names() -> Array:
	return ["chestnut", "dapple", "black", "palomino", "pinto", "pony", "fancy"]


## Live state of every horse merged into Game.horses (for save_game).
static func save_all(tree: SceneTree) -> Dictionary:
	for h in tree.get_nodes_in_group("horse"):
		if is_instance_valid(h) and h.has_method("save_state"):
			Game.horses[h.id] = h.save_state()
	return Game.horses


## After a Continue rebuilt the world: put horses back (ridden / on deck).
static func restore_all(tree: SceneTree) -> void:
	for h in tree.get_nodes_in_group("horse"):
		if is_instance_valid(h) and h.has_method("restore"):
			h.restore()


static func find(tree: SceneTree, hid: String) -> Node3D:
	for h in tree.get_nodes_in_group("horse"):
		if h.id == hid:
			return h
	return null


# ====================================================================== setup

func _ready() -> void:
	if id == "":
		id = horse_name
	add_to_group("interactable")
	add_to_group("horse")
	process_physics_priority = -1     # move before Wren reads the saddle
	sz = float(look.get("size", 1.0))
	interact_radius = 3.0 * maxf(sz, 0.8)
	collision_layer = 8
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.6
	safe_margin = 0.02
	_build_shapes()
	_build_model()
	t = randf() * 10.0
	ph = randf()
	heading = rotation.y
	home = global_position
	anchor = home
	last_safe = home
	ai_t = randf_range(0.5, 3.0)
	_ready_done = true
	if Game.horses.has(id):
		_apply_saved(Game.horses[id])
		if not Game.pending_continue and Game.started:
			call_deferred("restore")


func _build_shapes() -> void:
	var a := CollisionShape3D.new()
	var c1 := CapsuleShape3D.new()
	c1.radius = 0.5 * sz
	c1.height = 1.7 * sz
	a.shape = c1
	a.position.y = 0.85 * sz
	add_child(a)
	var b := CollisionShape3D.new()
	var c2 := CapsuleShape3D.new()
	c2.radius = 0.42 * sz
	c2.height = 2.3 * sz
	b.shape = c2
	b.position = Vector3(0, 1.3 * sz, 0.1 * sz)
	b.rotation.x = PI * 0.5
	add_child(b)
	shapes = [a, b]


func _set_solid(on: bool) -> void:
	for s in shapes:
		s.disabled = not on


func _build_model() -> void:
	var fancy: bool = bool(look.get("fancy", false))
	var coat: Color = look.get("coat", Color("f0c24e") if fancy else Color("8f5a2e"))
	var mane: Color = look.get("mane", Color("fffaf0") if fancy else coat.darkened(0.5))
	var socks = look.get("socks", null)
	var spots = look.get("spots", null)
	var saddle: Color = look.get("saddle", Color("7a4a24"))
	var blaze: bool = bool(look.get("blaze", false))
	var leather := Color("5a3418")
	var gold := Color("ffd23f")
	var tack_trim: Color = gold if fancy else Color("c9b48a")
	var hoof := Color("ffd23f") if fancy else Color("4a3328")
	var muzzle_c := coat.lerp(Color("f3d6c0"), 0.35) if coat.get_luminance() > 0.25 else coat.lightened(0.18)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)

	model = Node3D.new()
	model.scale = Vector3.ONE * sz
	add_child(model)
	torso = Node3D.new()
	torso.position = Vector3(0, 1.22, 0)
	model.add_child(torso)
	# rounded barrel: middle + chest + rump
	Toon.ball(torso, 0.5, coat, Vector3(0, 0, 0.0), Vector3(0.95, 0.9, 1.5))
	Toon.ball(torso, 0.47, coat, Vector3(0, 0.04, 0.48), Vector3(1.0, 1.0, 0.95))
	Toon.ball(torso, 0.49, coat, Vector3(0, 0.07, -0.5), Vector3(1.02, 0.96, 0.95))
	# belly highlight
	Toon.ball(torso, 0.4, coat.lightened(0.12), Vector3(0, -0.2, 0.0), Vector3(0.95, 0.55, 1.6), false)
	if spots != null:
		var sc: Color = spots
		for i in 9:
			var a := rng.randf_range(-2.4, 2.4)
			var zz := rng.randf_range(-0.75, 0.65)
			var yy := rng.randf_range(-0.15, 0.32)
			var r := rng.randf_range(0.12, 0.22)
			var sx := signf(a) if absf(a) > 0.3 else 1.0
			var pos := Vector3(sx * 0.44, yy, zz)
			Toon.ball(torso, r, sc, pos, Vector3(0.35, 1.0, 1.25), false)
	# --- legs: LF, RF, LH, RH
	for i in 4:
		var front := i < 2
		var sx := -1.0 if i % 2 == 0 else 1.0
		var hip := Node3D.new()
		hip.position = Vector3(0.25 * sx, -0.12, 0.55 if front else -0.55)
		torso.add_child(hip)
		if not front:
			Toon.ball(hip, 0.24, coat, Vector3(0, -0.08, 0), Vector3(0.85, 1.25, 1.1))
		else:
			Toon.ball(hip, 0.2, coat, Vector3(0, -0.06, 0.02), Vector3(0.85, 1.2, 1.0))
		Toon.capsule(hip, 0.14, 0.6, coat, Vector3(0, -0.26, 0))
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.52, 0)
		hip.add_child(knee)
		var lower: Color = socks if socks != null else coat.darkened(0.08)
		Toon.capsule(knee, 0.1, 0.52, lower, Vector3(0, -0.22, 0))
		if socks != null:
			Toon.ball(knee, 0.135, lower, Vector3(0, -0.4, 0), Vector3(1.0, 0.7, 1.0))
		Toon.cyl(knee, 0.11, 0.135, 0.13, hoof, Vector3(0, -0.5, 0.01))
		legs.append([hip, knee])
	# --- saddle blanket, seat, stirrups
	var blanket: Color = Color("6a2c8f") if fancy else saddle.lightened(0.35)
	if fancy:
		blanket = saddle
	Toon.ball(torso, 0.5, blanket, Vector3(0, 0.3, -0.04), Vector3(1.0, 0.36, 0.78))
	var seat_c: Color = saddle.darkened(0.15) if not fancy else Color("8a4a24")
	Toon.ball(torso, 0.33, seat_c, Vector3(0, 0.45, -0.05), Vector3(0.95, 0.32, 1.15))
	Toon.ball(torso, 0.1, seat_c.darkened(0.1), Vector3(0, 0.55, 0.3), Vector3(1.1, 1.0, 0.9))
	Toon.box(torso, Vector3(0.44, 0.13, 0.09), seat_c.darkened(0.1), Vector3(0, 0.55, -0.4), Vector3(-25, 0, 0))
	# (model agent: stirrups, girth and rosettes trimmed for a cleaner read)
	# --- neck & head
	neck = Node3D.new()
	neck.position = Vector3(0, 0.22, 0.64)
	neck.rotation.x = 0.55
	torso.add_child(neck)
	Toon.capsule(neck, 0.23, 0.95, coat, Vector3(0, 0.36, 0))
	Toon.ball(neck, 0.26, coat, Vector3(0, 0.05, 0.02), Vector3(1.0, 1.0, 1.1))
	var n_tufts := 7 if fancy else 6
	for i in n_tufts:
		var tf := Node3D.new()
		tf.position = Vector3(0.03 * (1.0 if i % 2 == 0 else -1.0), 0.05 + i * 0.13, -0.18)
		neck.add_child(tf)
		if fancy:
			Toon.capsule(tf, 0.09, 0.42 - i * 0.02, mane, Vector3(0.05, -0.08, -0.12), Vector3(-45, 0, 12))
		else:
			Toon.ball(tf, 0.12, mane, Vector3(0, 0, -0.03), Vector3(0.6, 1.05, 1.15))
		mane_tufts.append(tf)
	head = Node3D.new()
	head.position = Vector3(0, 0.78, 0.02)
	head.rotation.x = -0.25
	neck.add_child(head)
	Toon.ball(head, 0.3, coat, Vector3(0, 0.05, 0.04), Vector3(0.85, 0.92, 1.05))
	Toon.ball(head, 0.24, muzzle_c, Vector3(0, -0.07, 0.34), Vector3(0.86, 0.82, 1.15))
	for sx in [-1.0, 1.0]:
		Toon.ball(head, 0.045, Color("3a2026"), Vector3(0.09 * sx, -0.02, 0.6), Vector3(1.0, 0.7, 0.6), false)
	# little smile
	Toon.add_mesh(head, Toon.torus_mesh(0.1, 0.12), Color("3a2026"), Vector3(0, -0.17, 0.5), Vector3(80, 0, 0), false).scale = Vector3(1.0, 1.0, 0.5)
	if blaze:
		Toon.ball(head, 0.13, Color("fbf7f0"), Vector3(0, 0.12, 0.27), Vector3(0.5, 1.4, 0.38), false)
		Toon.ball(head, 0.12, Color("fbf7f0"), Vector3(0, 0.0, 0.47), Vector3(0.6, 0.9, 0.5), false)
	# big expressive eyes
	for sx in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(0.19 * sx, 0.14, 0.17)
		head.add_child(e)
		preload("res://scripts/char_models.gd").horse_eye(e, sx)   # flat anime eye, same kit as the cast (model agent)
		eyes.append(e)
		var ear := Node3D.new()
		ear.position = Vector3(0.13 * sx, 0.3, -0.04)
		head.add_child(ear)
		Toon.cyl(ear, 0.0, 0.08, 0.28, coat, Vector3(0, 0.13, 0), Vector3.ZERO, true, 8)
		Toon.cyl(ear, 0.0, 0.045, 0.18, Color("f2a6a6"), Vector3(0, 0.1, 0.035), Vector3.ZERO, false, 8)
		ears.append(ear)
	# forelock
	Toon.ball(head, 0.11, mane, Vector3(0.04, 0.33, 0.12), Vector3(0.9, 0.7, 1.1))
	Toon.ball(head, 0.09, mane, Vector3(-0.06, 0.3, 0.2), Vector3(0.9, 0.7, 1.1))
	# bridle
	Toon.add_mesh(head, Toon.torus_mesh(0.2, 0.235), leather, Vector3(0, -0.06, 0.37), Vector3(90, 0, 0), false).scale = Vector3(0.92, 1.0, 0.82)
	if fancy:
		var plume := Toon.capsule(head, 0.06, 0.34, Color("e0456a"), Vector3(0, 0.48, -0.02), Vector3(-15, 0, 0))
		plume.name = "Plume"
	# --- tail
	tail = Node3D.new()
	tail.position = Vector3(0, 0.25, -0.9)
	tail.rotation.x = 0.55
	torso.add_child(tail)
	var parent: Node3D = tail
	var segs := 4 if fancy else 3
	for i in segs:
		var sg := Node3D.new()
		sg.position = Vector3(0, -0.02 if i == 0 else -0.28, 0)
		parent.add_child(sg)
		var r := 0.14 + i * 0.025 if i < segs - 1 else 0.12
		Toon.ball(sg, r, mane, Vector3(0, -0.15, 0), Vector3(0.85, 1.45, 0.85))
		tail_segs.append(sg)
		parent = sg


# ====================================================================== interaction

func get_prompt() -> String:
	return "Ride " + horse_name


func can_interact() -> bool:
	return rider == null and aboard == null


func interact() -> void:
	var p = Game.player
	if p and can_interact() and not p.in_boat:
		mount(p)


func mount(p) -> void:
	if p == null or p.in_boat or rider != null:
		return
	if p.get("riding") != null and p.riding != self:
		return
	rider = p
	aboard = null
	_set_solid(true)
	p.riding = self
	p.shape.disabled = true
	p.velocity = Vector3.ZERO
	p.state = "normal"
	p.lock_target = null
	p.swimming = false
	p.aiming = false
	p.model.rotation.y = heading
	p.global_position = seat_point()
	p.set_meta("ride_pos", p.global_position)
	ai = "idle"
	speed = 0.0
	Game.horse_with = id
	Sfx.play("neigh", 0.1, -5.0)
	if not Game.flag("horse_hint"):
		Game.set_flag("horse_hint")
		Game.hud.toast(Game.fmt("Riding " + horse_name + "!   {move} steer   {sprint} gallop (uses a spur)   {jump} jump   {interact} hop off"), 6.0)


## Hop off beside the horse. Returns where Wren landed.
func dismount() -> Vector3:
	var p = rider
	if p == null:
		return global_position
	var spot := _dismount_spot()
	_release()
	p.global_position = spot + Vector3(0, 0.15, 0)
	p.shape.disabled = false
	p.velocity = Vector3(0, 3.0, 0)
	p.last_safe = spot
	p.safe_timer = 0.0
	Sfx.play("land", 0.08, -4.0)
	anchor = home if global_position.distance_to(home) < 14.0 else global_position
	ai = "idle"
	ai_t = 1.5
	noticed = true
	Game.request_save()
	return spot


func _release() -> void:
	var p = rider
	rider = null
	_set_stunt("")
	crouch_k = 0.0
	if p and is_instance_valid(p):
		p.riding = null
		p.state = "normal"
		p.model.rotation.x = 0.0
		p.model.rotation.z = 0.0
		p.body_pivot.rotation.x = 0.0
		p.leg_l.rotation.z = 0.0
		p.leg_r.rotation.z = 0.0
	gallop_t = 0.0
	speed = 0.0
	velocity = Vector3.ZERO


func _dismount_spot() -> Vector3:
	var right := Vector3(cos(heading), 0, -sin(heading))
	var fwd := Vector3(sin(heading), 0, cos(heading))
	var space := get_world_3d().direct_space_state
	for off in [right * 1.4 * sz, -right * 1.4 * sz, -fwd * 2.2 * sz, fwd * 2.4 * sz]:
		var p: Vector3 = global_position + off
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p + Vector3(0, -3.0, 0), 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit or hit.position.y < -0.2 or absf(hit.position.y - global_position.y) > 1.6:
			continue
		var sh := SphereShape3D.new()
		sh.radius = 0.35
		var sq_ := PhysicsShapeQueryParameters3D.new()
		sq_.shape = sh
		sq_.transform = Transform3D(Basis(), hit.position + Vector3(0, 0.9, 0))
		sq_.collision_mask = 1 | 8
		sq_.exclude = [get_rid()]
		if space.intersect_shape(sq_, 1).is_empty():
			return hit.position
	return global_position + Vector3(0, 0.1, 0)


## Where Wren's origin sits while riding (she's posed so her hips meet the seat).
func seat_point() -> Vector3:
	return torso.to_global(Vector3(0, 0.36, -0.08))


func ride_prompt() -> String:
	return "Ride aboard" if _boat_near() else "Hop off"


func ride_interact() -> void:
	var b = _boat_near()
	if b:
		b.board_horse(self)
	else:
		dismount()


func _boat_near():
	var b = Game.boat
	if b == null or not is_instance_valid(b) or not b.unlocked or b.occupied:
		return null
	var r: float = (b.interact_radius if "interact_radius" in b else 7.0) + 1.5
	var d := Vector2(b.global_position.x - global_position.x, b.global_position.z - global_position.z).length()
	return b if d < r else null


# ====================================================================== boat

## Called by boat.board_horse(): Wren stops riding, the horse steps onto the deck.
func go_aboard(b) -> void:
	_release()
	aboard = b
	_set_solid(false)
	Game.horse_with = id
	Sfx.play("hoof", 0.1, -2.0)
	Sfx.play("land", 0.1, -2.0)
	on_deck_tick(0.0)


## Local position of the horse on Old Rudder's deck (head clear of the mast).
func deck_offset() -> Vector3:
	return Vector3(0, 0.44, 0.45 - 1.3 * sz)


## Driven by boat.gd after it moves each physics frame.
func on_deck_tick(delta: float) -> void:
	if aboard == null or not is_instance_valid(aboard):
		return
	global_transform = aboard.global_transform * Transform3D(Basis(), deck_offset())
	heading = aboard.rotation.y
	velocity = Vector3.ZERO
	if delta > 0.0:
		_animate(delta, true)
	if "seat" in aboard and aboard.seat:
		aboard.seat.global_position = seat_point()


## Called by boat.disembark(): step ashore with Wren still in the saddle.
func go_ashore(pos: Vector3, p) -> void:
	var b = aboard
	aboard = null
	if b and is_instance_valid(b) and "seat" in b and b.seat:
		b.seat.position = DECK_SEAT
	_set_solid(true)
	rotation = Vector3.ZERO
	global_position = pos + Vector3(0, 0.15, 0)
	if b:
		var away: Vector3 = pos - b.global_position
		if Vector2(away.x, away.z).length() > 0.2:
			heading = atan2(away.x, away.z)
	rotation.y = heading
	last_safe = pos
	anchor = global_position
	velocity = Vector3.ZERO
	Fx.dust(global_position, 5)
	Sfx.play("hoof", 0.1, -2.0)
	if p:
		mount(p)


# ====================================================================== save / load

func save_state() -> Dictionary:
	var gp := global_position
	if aboard != null or gp.y < -0.3:
		gp = last_safe
	var c := Game.cell_of(gp)
	return {
		"pos": [gp.x, gp.y, gp.z], "yaw": heading, "cell": "%d,%d" % [c.x, c.y],
		"ridden": rider != null, "aboard": aboard != null,
	}


func _apply_saved(st: Dictionary) -> void:
	var pa: Array = st.get("pos", [])
	if pa.size() == 3:
		global_position = Vector3(float(pa[0]), float(pa[1]), float(pa[2])) + Vector3(0, 0.1, 0)
		last_safe = global_position
		anchor = home if global_position.distance_to(home) < 14.0 else global_position
	heading = float(st.get("yaw", heading))
	rotation.y = heading


## Re-mount / re-board after a Continue.
func restore() -> void:
	if not Game.horses.has(id):
		return
	var st: Dictionary = Game.horses[id]
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	if bool(st.get("aboard", false)) and p.in_boat and Game.boat and Game.boat.get("horse") == null:
		Game.boat.board_horse(self, true)
	elif bool(st.get("ridden", false)) and not p.in_boat and p.get("riding") == null:
		mount(p)
		Game.rig.snap()


# ====================================================================== main loop

func _physics_process(delta: float) -> void:
	t += delta
	nicker_cd -= delta
	water_cd -= delta
	if aboard != null:
		if not is_instance_valid(aboard):
			aboard = null
			_rescue(false)
		return
	if rider != null:
		if not is_instance_valid(rider) or rider.get("riding") != self:
			rider = null
		else:
			_ride(delta)
			_post_move(delta)
			return
	if follow != null:
		if is_instance_valid(follow):
			_follow_tick(delta)
			_post_move(delta)
			return
		follow = null
	var p = Game.player
	if p != null and is_instance_valid(p) and p.global_position.distance_to(global_position) > 160.0:
		return    # far away: sleep
	_wander(delta, p)
	_post_move(delta)


## Couch co-op (coop.gd): a spare horse for extra helpers trots after the
## leader (P1's horse) at `follow_off` (leader-local), hops when it hops and
## copies its flips. Nobody steers it.
func _follow_tick(delta: float) -> void:
	var f: Node3D = follow
	var fh: float = float(f.get("heading"))
	var want: Vector3 = f.global_position + Basis(Vector3.UP, fh) * follow_off
	var to := want - global_position
	to.y = 0.0
	if to.length() > 30.0 or absf(want.y - global_position.y) > 12.0:
		global_position = want + Vector3(0, 0.4, 0)
		velocity = Vector3.ZERO
		Fx.dust(global_position, 8, Color("efe3c8"), 0.5)
		return
	var lead := Vector3(f.velocity.x, 0, f.velocity.z)
	var hv := lead + to * 2.2
	hv = hv.limit_length(GALLOP * 1.4)
	if to.length() < 0.6 and lead.length() < 0.5:
		hv = Vector3.ZERO
	var hs := hv.length()
	if hs > 1.0:
		heading = lerp_angle(heading, atan2(hv.x, hv.z), 1.0 - exp(-8.0 * delta))
	else:
		heading = lerp_angle(heading, fh, 1.0 - exp(-3.0 * delta))
	speed = hs
	velocity.x = hv.x
	velocity.z = hv.z
	var fl: String = str(f.get("stunt"))
	if fl in ["spin", "flip", "backflip", "sideflip"]:
		if stunt != fl:
			_set_stunt(fl)
		stunt_t = float(f.get("stunt_t"))
		flip_side = float(f.get("flip_side"))
	elif stunt != "":
		_set_stunt("")
	if is_on_floor() and f.velocity.y > 6.0 and not f.is_on_floor():
		velocity.y = f.velocity.y
		Fx.dust(global_position, 5, Color("efe3c8"), 0.4)
	velocity.y -= GRAVITY * delta
	move_and_slide()


func _post_move(delta: float) -> void:
	rotation.y = heading
	var on_floor := is_on_floor()
	if on_floor:
		air_t = 0.0
	else:
		air_t += delta
	# safety: never lost in the sea or under the world
	if global_position.y < -0.8 or (on_floor and global_position.y < -0.35) or global_position.y < -40.0:
		_rescue(true)
		return
	safe_t += delta
	if on_floor and safe_t > 0.4 and global_position.y > 0.3:
		safe_t = 0.0
		if not _is_water(global_position):
			last_safe = global_position
	_animate(delta, on_floor)


func _rescue(splash: bool) -> void:
	_set_stunt("")
	if splash:
		Fx.splash(Vector3(global_position.x, 0.0, global_position.z), true)
		Sfx.play("splash")
	var to := last_safe
	if to.y < 0.2 or to.y < -30.0:
		to = home
	_set_solid(true)
	rotation = Vector3(0, heading, 0)
	global_position = to + Vector3(0, 0.4, 0)
	velocity = Vector3.ZERO
	speed = 0.0
	gallop_t = 0.0
	Sfx.play("neigh", 0.08, -2.0)
	Fx.dust(global_position, 6)
	if rider and Game.hud:
		Game.hud.toast(horse_name + " scrambles back to dry land. Horses don't do swimming!")


func _is_water(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, maxf(global_position.y, p.y) + 2.5, p.z), Vector3(p.x, -6.0, p.z), 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.position.y < -0.25


# ---------------------------------------------------------------- ridden

func _ride(delta: float) -> void:
	var p = rider
	var can: bool = Game.can_act() and p.state != "cutscene"
	var input := Vector2.ZERO
	if can and not p.telescope:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw: float = Game.rig.yaw if Game.rig else 0.0
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var mag := minf(dir.length(), 1.0)
	var on_floor := is_on_floor()
	# --- stunt inputs (same as Wren on foot)
	var crouch: bool = can and not p.aiming and not p.telescope and InputMap.has_action("crouch") and Input.is_action_pressed("crouch")
	var crouch_edge := crouch and not crouch_prev
	crouch_prev = crouch
	stunt_t += delta
	cheer_t = maxf(0.0, cheer_t - delta)
	skid_t = maxf(0.0, skid_t - delta)
	_stunt_tick()
	var locked := stunt in ["backflip", "sideflip", "long", "pound", "splat", "dive", "slide"]
	if stunt == "splat":
		mag = 0.0
	# --- spurs: tap sprint for a gallop burst; holding chains the next spur
	var sp: bool = can and Input.is_action_pressed("sprint") and not p.aiming
	if sp and gallop_t <= 0.0 and (not sprint_was or mag > 0.3):
		if spurs >= 1.0:
			spurs -= 1.0
			gallop_t = SPUR_TIME
			recharge_delay = 1.0
			Sfx.play("gallop", 0.05, -2.0)
			if randf() < 0.5:
				Sfx.play("neigh", 0.1, -6.0)
			Fx.dust(global_position, 5, Color("efe3c8"), 0.45)
		elif not sprint_was:
			Sfx.play("nicker", 0.1, -2.0)
			Game.hud.toast(horse_name + " is out of breath. Spurs refill in a moment.", 1.6)
	sprint_was = sp
	if gallop_t > 0.0:
		gallop_t -= delta
		recharge_delay = 1.0
	else:
		recharge_delay -= delta
		if recharge_delay <= 0.0:
			spurs = minf(float(MAX_SPURS), spurs + delta / SPUR_RECHARGE)
	# --- target speed: walk, settle into a trot when holding a direction
	if mag > 0.1:
		hold_t += delta
	else:
		hold_t = 0.0
	var target := 0.0
	if mag > 0.1:
		target = lerpf(WALK, TROT, clampf((hold_t - 0.5) / 0.6, 0.0, 1.0)) * clampf(mag * 1.15, 0.0, 1.0)
	if gallop_t > 0.0:
		target = GALLOP
	if p.aiming:
		target = minf(target, WALK * 0.6)
	var crouching := crouch and on_floor and (stunt == "" or stunt == "settle")
	if crouching or stunt in ["splat", "slide"]:
		target = 0.0       # crouch: skid to a halt (a long jump can still follow)
	elif stunt == "stagger":
		target *= 0.3
	crouch_k = lerpf(crouch_k, 1.0 if crouching else 0.0, 1.0 - exp(-14.0 * delta))
	# --- steering with momentum
	var want_rate := 0.0
	if mag > 0.1:
		var want := atan2(dir.x, dir.z)
		var diff := angle_difference(heading, want)
		var max_turn := lerpf(4.4, 2.0, clampf(speed / GALLOP, 0.0, 1.0)) * (0.45 if not on_floor else 1.0)
		want_rate = clampf(diff * 5.0, -max_turn, max_turn)
		if absf(diff) > 2.0 and speed > 5.0:
			target *= 0.45
		# yank the stick back at speed: a skid, and jump now for a side flip
		if on_floor and absf(diff) > 2.3 and speed > 6.0 and skid_t <= 0.0 and stunt == "":
			skid_t = 0.35
			skid_dir = want
			Fx.dust(global_position, 6, Color("efe3c8"), 0.45)
			Sfx.play("hoof", 0.1, -2.0)
		elif skid_t > 0.0:
			skid_dir = want
	if locked or crouching:
		want_rate = 0.0
	turn_vel = move_toward(turn_vel, want_rate, 16.0 * delta)
	heading = wrapf(heading + turn_vel * delta, -PI, PI)
	var acc := (10.0 if target > speed else 15.0) * (0.25 if not on_floor else 1.0)
	if stunt == "dive":
		acc = 0.0
	elif stunt == "slide":
		acc = 16.0
	speed = move_toward(speed, target, acc * delta)
	var fwd := Vector3(sin(heading), 0, cos(heading))
	# --- refuse deep water
	if speed > 0.1 and _is_water(global_position + fwd * (1.5 * sz + speed * 0.12)):
		if on_floor:
			if speed > 6.0 or water_cd <= 0.0:
				Sfx.play("nicker", 0.1, -1.0)
				if water_cd <= 0.0:
					Game.hud.toast(horse_name + " digs in at the water's edge. Nope. Not swimming.", 2.0)
					water_cd = 5.0
			speed = 0.0
			gallop_t = 0.0
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	velocity.y -= GRAVITY * delta
	# --- triple-jump window: opens on landing from hop 1 or 2
	if on_floor and ride_air:
		_stunt_land()
		if jump_chain >= 1 and jump_chain < 3:
			chain_window = CHAIN_WINDOW
		else:
			jump_chain = 0
			chain_window = 0.0
	elif on_floor:
		chain_window = maxf(0.0, chain_window - delta)
		if chain_window <= 0.0:
			jump_chain = 0
	ride_air = not on_floor
	# --- jump: buffered press
	var jump_ok := not (stunt == "splat" and stunt_t < 0.3) and stunt != "pound"
	if can and on_floor and not p.aiming and jump_ok and Game.pressed("jump"):
		if crouch:
			_launch("long" if speed >= HB_LONG_MIN else "backflip")
		elif skid_t > 0.0:
			_launch("sideflip")
		else:
			if chain_window > 0.0 and jump_chain >= 1 and jump_chain < 3 and speed > CHAIN_MIN_SPEED:
				jump_chain += 1
			else:
				jump_chain = 1
			chain_window = 0.0
			velocity.y = CHAIN_JUMP_V[jump_chain - 1]
			speed = maxf(speed, 4.0)
			velocity.x = fwd.x * speed
			velocity.z = fwd.z * speed
			Sfx.play("jump", 0.05, -2.0)
			Sfx.play("neigh", 0.08, -7.0 if jump_chain < 3 else 0.0)
			Fx.dust(global_position, 6 + jump_chain * 3, Color("efe3c8"), 0.45 + jump_chain * 0.1)
			_set_stunt("")
			if jump_chain == 2:
				_set_stunt("spin")      # hop 2: a full pirouette, horse and rider
				Sfx.pound_spin()
			elif jump_chain == 3:
				_set_stunt("flip")      # hop 3: a full front flip
				Sfx.play("mv_flip", 0.05, 0.0)
				if Sfx.has_method("wren_effort"):
					Sfx.wren_effort("hyah")
				Fx.sparks(global_position + Vector3(0, 1.5 * sz, 0), Color("fff2a8"), 14)
				if Game.has_method("rumble"):
					Game.rumble(0.4, 0.6, 0.2)
			_emit("jump%d" % jump_chain)
	# --- air moves: belly-flop ground pound (crouch), superhero dive (attack)
	if can and not on_floor and air_t > 0.1:
		if crouch_edge and stunt not in ["pound", "splat", "dive"]:
			_set_stunt("pound")
			jump_chain = 0
			Sfx.pound_spin()
			Sfx.play("neigh", 0.1, -3.0)
			_emit("ground_pound")
		elif dive_ready() and Game.pressed("attack"):
			var cap := HB_DIVE_SPEED + (4.0 if stunt == "long" else 0.0)
			_set_stunt("dive")
			jump_chain = 0
			speed = clampf(maxf(speed, 0.0) + 6.0, 18.0, cap)
			velocity.y = maxf(velocity.y * 0.4, 4.5)
			Sfx.dive()
			Sfx.play("neigh", 0.1, -2.0)
			_emit("dive")
	if stunt == "pound":
		speed = 0.0
		if stunt_t < HB_POUND_HANG:
			velocity = Vector3.ZERO         # hang in the air, flip...
		else:
			velocity = Vector3(0, -HB_POUND_V, 0)   # ...then SLAM
	elif stunt in ["dive", "long", "backflip", "sideflip", "slide", "stagger"]:
		var f2 := Vector3(sin(heading), 0, cos(heading))
		velocity.x = f2.x * speed
		velocity.z = f2.z * speed
	move_and_slide()
	if stunt == "pound" and stunt_t >= HB_POUND_HANG and is_on_floor():
		_pound_impact()
	if is_on_wall() and speed > 3.0 and get_wall_normal().dot(fwd) < -0.75:
		if speed > 13.0:
			Sfx.play("hit", 0.1, -6.0)
		speed *= 0.4
	if speed > 12.0 and on_floor:
		_trample(delta, fwd)


# ---------------------------------------------------------------- stunts

func _set_stunt(kind: String) -> void:
	stunt = kind
	stunt_t = 0.0
	stunt_done = false
	stunt_turns = 0.0
	stunt_peak_turns = 0.0
	pound_hit = false


func _emit(move: String) -> void:
	stunt_performed.emit(move)
	if rider != null and is_instance_valid(rider) and rider.has_signal("move_performed"):
		rider.move_performed.emit(move)


## In the air at speed: attack is a superhero dive, not a sword swing.
func dive_ready() -> bool:
	if rider == null or is_on_floor() or air_t < 0.1:
		return false
	if stunt in ["pound", "splat", "dive", "slide"]:
		return false
	return Vector2(velocity.x, velocity.z).length() > HB_DIVE_MIN


## Ground-launched stunts: backflip, side flip, long jump.
func _launch(kind: String) -> void:
	_set_stunt(kind)
	jump_chain = 0
	chain_window = 0.0
	match kind:
		"backflip":
			velocity.y = HB_BACKFLIP_V
			speed = -HB_BACKFLIP_BACK
			Sfx.backflip()
			Sfx.play("neigh", 0.08, -2.0)
		"sideflip":
			var old := heading
			heading = skid_dir
			yaw_off = wrapf(old - heading, -PI, PI)
			flip_side = 1.0 if yaw_off >= 0.0 else -1.0
			speed = HB_SIDEFLIP_FWD
			velocity.y = HB_SIDEFLIP_V
			skid_t = 0.0
			Sfx.sideflip()
			Sfx.play("neigh", 0.08, -2.0)
		"long":
			velocity.y = HB_LONG_V
			speed = maxf(speed * 1.3, HB_LONG_SPEED)
			Sfx.long_jump()
			Sfx.play("gallop", 0.05, -2.0)
	var f := Vector3(sin(heading), 0, cos(heading))
	velocity.x = f.x * speed
	velocity.z = f.z * speed
	rotation.y = heading
	Fx.dust(global_position, 12, Color("efe3c8"), 0.6)
	if Game.has_method("rumble"):
		Game.rumble(0.3, 0.5, 0.15)
	_emit("long_jump" if kind == "long" else kind)


## Timed stunt states on the ground.
func _stunt_tick() -> void:
	match stunt:
		"settle":
			if stunt_t > 0.15:
				_set_stunt("")
		"stagger":
			if stunt_t > 0.9:
				_set_stunt("")
		"splat":
			if stunt_t > 0.65:
				_set_stunt("")
				_cheer()
		"slide":
			if stunt_t > 0.3 and Engine.get_physics_frames() % 4 == 0:
				Fx.dust(global_position, 2, Color("efe3c8"), 0.4)
			if stunt_t > 0.6 or (stunt_t > 0.2 and absf(speed) < 2.0):
				_set_stunt("")
				_cheer()
		"spin", "flip", "backflip", "sideflip", "long", "dive", "pound":
			if stunt_t > 4.0:
				_set_stunt("")


func _cheer() -> void:
	cheer_t = 1.0
	Sfx.play("neigh", 0.06, 0.0)     # happy whinny
	Fx.sparks(global_position + Vector3(0, 2.6 * sz, 0), Color("fff2a8"), 10)


## Just touched down: how did the stunt land?
func _stunt_land() -> void:
	match stunt:
		"pound":
			if stunt_t >= HB_POUND_HANG:
				_pound_impact()
		"dive":
			_set_stunt("slide")
			sq = -0.3
			Fx.dust(global_position, 14, Color("efe3c8"), 0.6)
			Sfx.play("land", 0.08, 0.0)
		"long":
			_set_stunt("settle")
			stagger_from = Quaternion(stunt_rot.orthonormalized())
			sq = -0.3
			_cheer()
		"spin", "flip", "backflip", "sideflip":
			var k := stunt_t / float(FLIP_DUR[stunt])
			var was := stunt
			stagger_from = Quaternion(stunt_rot.orthonormalized())
			if k >= 0.8:
				_set_stunt("settle")
				sq = -0.28
				if was != "spin":
					_cheer()
			else:
				# landed mid-flip: a dizzy, wobbly stagger (no damage)
				_set_stunt("stagger")
				speed *= 0.35
				sq = -0.4
				Sfx.play("nicker", 0.12, 0.0)
				Sfx.play("land", 0.1, 0.0)
				Fx.dust(global_position, 10, Color("efe3c8"), 0.55)


## Belly-flop slam: breaks what Wren's ground pound breaks.
func _pound_impact() -> void:
	if pound_hit:
		return
	_set_stunt("splat")
	pound_hit = true
	velocity = Vector3.ZERO
	speed = 0.0
	sq = -0.5
	var gp := global_position
	Fx.dust(gp, 22, Color("efe3c8"), 0.8)
	for i in 12:
		var a := TAU * i / 12.0
		Fx.dust(gp + Vector3(cos(a), 0.1, sin(a)) * 2.6 * sz, 2, Color("efe3c8"), 0.55)
	Fx.impact(gp + Vector3.UP * 0.3, Color(1, 1, 0.9), 2.2)
	Fx.hitstop(0.07)
	if Game.rig != null and is_instance_valid(Game.rig) and Game.rig.cam != null:
		Fx._shake(Game.rig.cam, 0.25, 0.3)
	if Game.has_method("rumble"):
		Game.rumble(0.9, 1.0, 0.25)
	Sfx.ground_pound()
	Sfx.play("land", 0.08, 0.0)
	Sfx.play("nicker", 0.1, -2.0)
	var space := get_world_3d().direct_space_state
	var ex: Array = [get_rid()]
	if rider != null and is_instance_valid(rider):
		ex.append(rider.get_rid())
	var rq := PhysicsRayQueryParameters3D.create(gp + Vector3.UP * 0.3, gp - Vector3.UP * 0.8, 1)
	rq.exclude = ex
	var under := space.intersect_ray(rq)
	var cracked: Object = null
	if under and under.collider != null and under.collider.has_method("on_hit") and under.collider.get("broken") == false:
		cracked = under.collider
		cracked.on_hit(1, gp, "bomb")
	var sh := SphereShape3D.new()
	sh.radius = HB_POUND_R * sz
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), gp + Vector3.UP * 0.5)
	q.collision_mask = 1 | 4 | 8
	q.collide_with_areas = true
	q.exclude = ex
	var done := []
	for r in space.intersect_shape(q, 24):
		var c = r.collider
		if c == null or c == cracked or c in done or c == rider or not c.has_method("on_hit"):
			continue
		if c.is_in_group("horse"):
			continue
		done.append(c)
		c.on_hit(1, gp, "pound")


## The model's stunt rotation and stretch for this frame (horse-local).
func _calc_stunt() -> void:
	var R := Basis()
	var st := Vector3.ONE
	match stunt:
		"spin", "flip", "backflip", "sideflip":
			var k := clampf(stunt_t / float(FLIP_DUR[stunt]), 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			stunt_turns = e
			stunt_peak_turns = maxf(stunt_peak_turns, e)
			match stunt:
				"spin":
					R = Basis(Vector3.UP, TAU * e)
				"flip":
					R = Basis(Vector3.RIGHT, TAU * e)
				"backflip":
					R = Basis(Vector3.RIGHT, -TAU * e)
				"sideflip":
					R = Basis(Vector3.UP, yaw_off * (1.0 - e)) * Basis(Vector3.BACK, TAU * e * flip_side)
			var tk := sin(k * PI)
			st = Vector3(1.0 + 0.06 * tk, 1.0 - 0.1 * tk, 1.0 - 0.12 * tk)   # tucked ball
		"long":
			R = Basis(Vector3.RIGHT, lerpf(-0.3, 0.25, clampf(stunt_t / 0.75, 0.0, 1.0)))
			st = Vector3(0.88, 0.9, 1.3)
		"dive":
			R = Basis(Vector3.RIGHT, 0.22)
			st = Vector3(0.85, 0.85, 1.4)
		"slide":
			R = Basis(Vector3.RIGHT, 0.08)
			st = Vector3(1.1, 0.8, 1.25)
		"pound":
			var hk := clampf(stunt_t / HB_POUND_HANG, 0.0, 1.0)
			R = Basis(Vector3.RIGHT, TAU * (1.0 - pow(1.0 - hk, 2.0)))
			stunt_turns = hk
			stunt_peak_turns = maxf(stunt_peak_turns, hk)
			if hk >= 1.0:
				st = Vector3(0.95, 1.15, 0.95)
		"splat":
			st = Vector3(1.45, 0.5, 1.2).lerp(Vector3.ONE, clampf((stunt_t - 0.25) / 0.4, 0.0, 1.0))
		"stagger", "settle":
			var dur := 0.9 if stunt == "stagger" else 0.15
			var k2 := clampf(stunt_t / dur, 0.0, 1.0)
			R = Basis(stagger_from.slerp(Quaternion.IDENTITY, k2 * k2 * (3.0 - 2.0 * k2)))
			if stunt == "stagger":
				var w := 1.0 - k2
				R = R * Basis(Vector3.BACK, sin(t * 13.0) * 0.22 * w) * Basis(Vector3.UP, sin(t * 9.0) * 0.25 * w)
	stunt_rot = R
	stunt_stretch = stunt_stretch.lerp(st, 0.35)


func _trample(delta: float, fwd: Vector3) -> void:
	trample_t -= delta
	if trample_t > 0.0:
		return
	trample_t = 0.08
	var now := Game.now()
	for k in trampled.keys():
		if now - float(trampled[k]) > 1.0:
			trampled.erase(k)
	var sh := SphereShape3D.new()
	sh.radius = 1.1 * sz
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), global_position + fwd * 1.7 * sz + Vector3(0, 0.6, 0))
	q.collision_mask = 1 | 4 | 8 | 16 | 32
	q.collide_with_areas = true
	var ex: Array = [get_rid()]
	if rider:
		ex.append(rider.get_rid())
	q.exclude = ex
	for r in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var c = r.collider
		if c == null or not c.has_method("on_hit") or trampled.has(c.get_instance_id()):
			continue
		if c.is_in_group("npc") or c.is_in_group("horse"):
			continue
		trampled[c.get_instance_id()] = now
		c.on_hit(1, global_position, "horse")


# ---------------------------------------------------------------- unridden

func _wander(delta: float, p) -> void:
	var dpl := 1e9
	if p != null and is_instance_valid(p):
		dpl = p.global_position.distance_to(global_position)
	var near: bool = dpl < 7.0 and p.get("riding") == null and not p.in_boat
	if near and not noticed:
		noticed = true
		if nicker_cd <= 0.0:
			nicker_cd = 10.0
			Sfx.play("nicker", 0.12, -3.0)
		if ai == "wander" or ai == "graze":
			ai = "idle"
			ai_t = 2.5
	elif dpl > 10.0:
		noticed = false
	ai_t -= delta
	var target_speed := 0.0
	var want_rate := 0.0
	if ai == "wander" and not near:
		var to := wander_to - global_position
		to.y = 0
		if to.length() < 0.6 or ai_t <= 0.0:
			ai = "idle"
			ai_t = randf_range(2.0, 4.0)
		else:
			var diff := angle_difference(heading, atan2(to.x, to.z))
			want_rate = clampf(diff * 3.0, -1.6, 1.6)
			target_speed = 2.2 if absf(diff) < 1.0 else 0.6
	elif near:
		var tp: Vector3 = p.global_position - global_position
		var diff2 := angle_difference(heading, atan2(tp.x, tp.z))
		if absf(diff2) > 1.4:
			want_rate = clampf(diff2 * 1.5, -0.9, 0.9)   # shuffle round to look at her
	if ai_t <= 0.0 and not near:
		var r := randf()
		if r < 0.35:
			ai = "graze"
			ai_t = randf_range(3.0, 6.0)
		elif r < 0.75:
			ai = "wander"
			ai_t = 6.0
			var a := randf() * TAU
			var rr := randf_range(1.5, WANDER_R)
			wander_to = anchor + Vector3(cos(a) * rr, 0, sin(a) * rr)
			if global_position.distance_to(anchor) > WANDER_R:
				wander_to = anchor
			if _is_water(wander_to):
				ai = "idle"
		else:
			ai = "idle"
			ai_t = randf_range(2.0, 4.0)
	turn_vel = move_toward(turn_vel, want_rate, 6.0 * delta)
	heading = wrapf(heading + turn_vel * delta, -PI, PI)
	speed = move_toward(speed, target_speed, 4.0 * delta)
	var fwd := Vector3(sin(heading), 0, cos(heading))
	if speed > 0.1 and _is_water(global_position + fwd * 1.6 * sz):
		speed = 0.0
		ai = "idle"
		ai_t = 2.0
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if is_on_wall() and ai == "wander":
		ai = "idle"
		ai_t = 1.5


# ====================================================================== animation

func _animate(delta: float, on_floor: bool) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var bl := 1.0 - exp(-12.0 * delta)
	var air := not on_floor and air_t > 0.06 and aboard == null
	# gait selection
	var amp := clampf(hv / 4.0, 0.0, 0.42)
	var freq := 0.9 + hv * 0.1
	var offs := [0.25, 0.75, 0.0, 0.5]          # walk: four-beat
	if hv > 14.5:
		offs = [0.55, 0.65, 0.0, 0.1]          # gallop: rotary
		amp = 0.85
		freq = 2.5
	elif hv > 8.0:
		offs = [0.0, 0.5, 0.5, 0.0]            # trot: diagonal pairs
		amp = 0.6
		freq = 2.2
	ph = fposmod(ph + delta * freq, 1.0)
	var near_p := false
	var p = Game.player
	if p != null and is_instance_valid(p):
		near_p = rider != null or p.global_position.distance_to(global_position) < 25.0
	for i in 4:
		var front := i < 2
		var hip: Node3D = legs[i][0]
		var knee: Node3D = legs[i][1]
		var phi: float = TAU * (ph + float(offs[i]))
		var up := -sin(phi) * amp
		var kb := maxf(0.0, cos(phi)) * amp * (1.7 if front else 1.1)
		if air:
			up = -1.05 if front else 0.75
			kb = 1.9 if front else 0.35
			if velocity.y < -3.0:
				up = -0.45 if front else 0.35   # reach for the landing
				kb = 0.5 if front else 0.2
		elif graze_k > 0.5 and front:
			up = -0.12 if i == 0 else 0.08
		elif crouch_k > 0.05:
			up = lerpf(up, -0.3 if front else 0.55, crouch_k)
			kb = lerpf(kb, 1.0 if front else 1.6, crouch_k)
		# stunt poses: tuck, stretch, starfish splay, wobble
		var spl := 0.0
		var lb := bl
		var sxl := -1.0 if i % 2 == 0 else 1.0
		match stunt:
			"spin", "flip", "backflip", "sideflip":
				up = -1.3 if front else -0.7
				kb = 2.3 if front else 3.5
				lb = 1.0 - exp(-20.0 * delta)
			"long", "dive", "slide":
				up = -1.45 if front else 1.35
				kb = 0.15 if front else 0.0
				lb = 1.0 - exp(-20.0 * delta)
			"pound":
				if stunt_t < HB_POUND_HANG:
					up = -1.3 if front else -0.7
					kb = 2.3 if front else 3.5
				else:
					up = 0.0
					kb = 0.2
					spl = sxl * 1.1
				lb = 1.0 - exp(-24.0 * delta)
			"splat":
				up = -0.3 if front else 0.3
				kb = 0.1
				spl = sxl * 1.45
				lb = 1.0 - exp(-30.0 * delta)
			"stagger":
				up = sin(t * 15.0 + i * 1.7) * 0.45
				kb = 0.4 + sin(t * 11.0 + i) * 0.3
		hip.rotation.x = lerpf(hip.rotation.x, up, lb)
		hip.rotation.z = lerpf(hip.rotation.z, spl, lb)
		knee.rotation.x = lerpf(knee.rotation.x, kb if front else -kb * 0.4, lb)
		# footfalls: hoof clops
		var fr := fposmod(ph + float(offs[i]), 1.0)
		if hv > 0.8 and on_floor and near_p and fr < float(foot_prev[i]):
			if hv > 14.5:
				if i == 2:
					Sfx.play("gallop", 0.06, -4.0 if rider else -10.0)
					if rider:
						Game.rumble(0.25, 0.1, 0.07)
			else:
				Sfx.play("hoof", 0.12, (-8.0 if rider else -14.0) + (2.0 if hv > 8.0 else 0.0))
		foot_prev[i] = fr
	# torso bob / rock
	var bob := 0.0
	var rock := 0.0
	if hv > 14.5:
		bob = sin(TAU * ph) * 0.09
		rock = sin(TAU * ph + 0.6) * 0.11
	elif hv > 8.0:
		bob = absf(sin(TAU * ph * 2.0)) * 0.08
	elif hv > 0.5:
		bob = absf(sin(TAU * ph * 2.0)) * 0.03
	else:
		bob = sin(t * 2.0) * 0.012   # breathing
	var pitch := rock
	var stunting := stunt != "" and stunt != "settle"
	if air:
		pitch = clampf(-velocity.y * 0.035, -0.35, 0.35)
	if stunting:
		pitch = 0.0
	# grazing pose
	var want_graze := 1.0 if (ai == "graze" and rider == null and aboard == null and hv < 0.5) else 0.0
	graze_k = lerpf(graze_k, want_graze, 1.0 - exp(-3.0 * delta))
	pitch += graze_k * 0.08
	torso.position.y = lerpf(torso.position.y, 1.22 + bob - graze_k * 0.04 - crouch_k * 0.28, bl * 1.5)
	torso.rotation.x = lerpf(torso.rotation.x, pitch, bl)
	# neck & head
	var neck_x := 0.55 + clampf(hv / GALLOP, 0.0, 1.0) * 0.35 + graze_k * 1.55
	if air:
		neck_x = 0.35 if velocity.y > 0.0 else 0.75
	var head_extra := 0.0
	match stunt:
		"long", "dive", "slide":
			neck_x = 1.3            # superhero: neck stretched dead ahead
			head_extra = -0.75
		"spin", "flip", "backflip", "sideflip":
			neck_x = 0.95
			head_extra = 0.2
		"pound":
			neck_x = 0.95 if stunt_t < HB_POUND_HANG else 0.1
			head_extra = -0.3
		"splat":
			neck_x = 1.85           # chin in the dirt
			head_extra = 0.3
		"stagger":
			neck_x = 0.6 + sin(t * 7.0) * 0.35
	neck.rotation.x = lerpf(neck.rotation.x, neck_x + sin(TAU * ph * 2.0) * 0.05 * amp + sin(t * 1.3) * 0.02, bl)
	var head_x := -0.25 - clampf(hv / GALLOP, 0.0, 1.0) * 0.15 + graze_k * (0.55 + sin(t * 7.0) * 0.08)
	head.rotation.x = lerpf(head.rotation.x, head_x + head_extra, bl)
	# look at Wren when she's near and we're not ridden
	var want_look := 0.0
	var want_perk := 0.0
	if rider == null and p != null and is_instance_valid(p) and aboard == null:
		var tp: Vector3 = p.global_position - global_position
		if tp.length() < 7.0 and graze_k < 0.5:
			want_look = clampf(angle_difference(heading, atan2(tp.x, tp.z)), -0.8, 0.8)
			want_perk = 1.0
	if rider != null:
		want_perk = 0.6 if hv < 14.5 else -1.0    # pinned back at a gallop
	look_yaw = lerpf(look_yaw, want_look, 1.0 - exp(-4.0 * delta))
	head.rotation.y = look_yaw * 0.6 + (sin(t * 9.0) * 0.4 if stunt == "stagger" else 0.0)
	neck.rotation.z = -look_yaw * 0.25
	perk_k = lerpf(perk_k, want_perk, 1.0 - exp(-6.0 * delta))
	for i in 2:
		var ear: Node3D = ears[i]
		var sx := -1.0 if i == 0 else 1.0
		var tw := sin(t * 9.0 + i * 2.0) * 0.15 if fposmod(t + i * 1.7, 5.0) < 0.4 else 0.0
		ear.rotation.x = lerpf(-0.35, 0.25, clampf(perk_k, 0.0, 1.0)) + minf(perk_k, 0.0) * 0.7 + tw
		ear.rotation.z = sx * -lerpf(0.55, 0.12, clampf(perk_k, 0.0, 1.0))
		if stunting:
			# ears flop about like socks on a line
			ear.rotation.x = -0.6 + sin(t * 22.0 + i * 1.3) * 0.7
			ear.rotation.z = sx * -(1.0 + sin(t * 17.0 + i) * 0.35)
	# blink
	blink_t -= delta
	var shut := blink_t < 0.0
	if blink_t < -0.12:
		blink_t = randf_range(2.0, 5.0)
	for e in eyes:
		e.scale.y = lerpf(e.scale.y, 0.12 if shut else 1.0, 1.0 - exp(-40.0 * delta))
	# tail swish, lifting when moving
	var sw := sin(t * 1.7) * 0.32 + (sin(t * 11.0) * 0.25 if fposmod(t, 6.0) < 0.5 else 0.0)
	tail.rotation.x = lerpf(tail.rotation.x, 1.6 + sin(t * 14.0) * 0.3 if stunting else 0.5 + clampf(hv / GALLOP, 0.0, 1.0) * 0.75 + (0.5 if air else 0.0), bl)
	tail.rotation.z = sw * (1.0 - clampf(hv / 10.0, 0.0, 0.7))
	for i in tail_segs.size():
		var sg: Node3D = tail_segs[i]
		sg.rotation.z = sin(t * 1.7 - 0.7 * (i + 1)) * 0.22
		sg.rotation.x = sin(t * (3.0 + hv * 0.4) - i) * (0.04 + hv * 0.01) + (0.12 * i if hv > 8.0 else 0.0)
	# mane flutter
	for i in mane_tufts.size():
		var tf: Node3D = mane_tufts[i]
		var flow := clampf(hv / GALLOP, 0.0, 1.0)
		tf.rotation.x = -flow * 0.5 + sin(t * (4.0 + hv * 0.5) + i * 0.9) * (0.05 + flow * 0.18)
		if stunting:
			tf.rotation.x += sin(t * 20.0 + i * 1.1) * 0.55 - 0.3
	# lean into turns + squash on landing
	var lean := clampf(-turn_vel * hv * 0.028, -0.32, 0.32)
	if stunting:
		lean = 0.0
	lean_z = lerpf(lean_z, lean, 1.0 - exp(-6.0 * delta))
	if air and not was_air:
		sq = 0.12
	if not air and was_air:
		sq = minf(sq, -0.16)
		Fx.dust(global_position, 8, Color("efe3c8"), 0.5)
		Sfx.play("land", 0.08, -1.0)
		Sfx.play("hoof", 0.08, -2.0)
	was_air = air
	sq = lerpf(sq, 0.0, 1.0 - exp(-8.0 * delta))
	# stunt rotation turns the whole horse about its barrel (Wren copies it)
	_calc_stunt()
	var R: Basis = stunt_rot * Basis(Vector3.BACK, lean_z)
	var S := Vector3(sz * (1.0 - sq * 0.4) * stunt_stretch.x, sz * (1.0 + sq) * stunt_stretch.y, sz * (1.0 - sq * 0.4) * stunt_stretch.z)
	var piv := Vector3(0, 1.22 * sz, 0)
	model.transform = Transform3D(R * Basis.from_scale(S), piv - R * piv)
	# dust while trotting / galloping
	dust_t -= delta
	if on_floor and dust_t <= 0.0 and aboard == null:
		var back := global_position - Vector3(sin(heading), 0, cos(heading)) * 0.8 * sz
		if hv > 14.5:
			Fx.dust(back, 2, Color("efe3c8"), 0.42)
			dust_t = 0.08
		elif hv > 8.0:
			Fx.dust(back, 1, Color("efe3c8"), 0.3)
			dust_t = 0.22
	# golden prize horse sparkle
	if bool(look.get("fancy", false)) and near_p:
		sparkle_t -= delta
		if sparkle_t <= 0.0:
			sparkle_t = randf_range(0.35, 0.9)
			var sp := global_position + Vector3(randf_range(-0.6, 0.6), randf_range(1.0, 2.4), randf_range(-1.0, 1.2)) * sz
			Fx.sparks(sp, Color("fff6b0"), 3)
		var plume := head.get_node_or_null("Plume")
		if plume:
			plume.rotation.x = deg_to_rad(-15.0) - clampf(hv / GALLOP, 0.0, 1.0) * 0.8 + sin(t * 6.0) * 0.08
