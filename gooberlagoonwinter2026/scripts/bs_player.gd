extends CharacterBody3D
## BIOSLOP hero body (CORE). Created by bs_main.start_run (one per party entry).
## Contract fields: slot, device, hero_id, color, hp, max_hp, lives, score, weapon,
## ammo, bombs, alive, facing, aim, in_vehicle, inp, invuln, team = 0.
## Extra read-only state others may use: state (pose name), crouching, on_ground,
## medium ("air"/"water"/"space"/"lowgrav"), out (arcade: no lives left), model.
## Controls (BsInput): the stick walks (its x) AND aims: 12 directions, snapped every
## 30°, on the ground and in the air; you face the side the stick points to (straight
## up/down keep your facing); stick centred = shoot straight ahead. □/R1 fire (bonks a
## foe that is touching you), ✕ jump (down+✕ on a jump-through drops), ○ goo grenade,
## △ hop in/out of a vehicle. ✕ in the air = double jump (hold back = backflip; ✕ again at the top = triple jump). On the ground, stick straight down (±15°) = crouch
## (small hit box, shoots forward low); down-diagonals aim down-forward standing; in
## the air straight down shoots down. No plant/aim-lock button (user decision).
## Touch damage: overlapping any "bs_enemy" hurts, unless the foe has
## `touch_dmg` set to 0 (or `alive` false).
## Riding: while in_vehicle != null this body skips its own physics; the vehicle
## sets global_position each frame and CORE poses the model "ride".
## Jump-throughs: nodes in group "bs_platform" with plat_top() -> Vector3(x0, x1, top_y)
## (bs_kit.platform makes them). Players land on them from above and pass up
## through them; real physics only collides with layer 1.
##
## EXTERNAL CONTROL (for PLAYGROUND gizmos: swing bars, zip lines, chains, springs...)
##   p.grab(gizmo) -> bool      take the hero over (false if down / riding / slung /
##       already held). While held_by != null the hero runs NO physics of its own: the
##       gizmo sets p.global_position every physics frame and reads p.inp (BsInput dict:
##       move, jump_p, jump, fire...). The hero still aims (12 dir) and shoots. Pose name
##       = gizmo.hold_pose if the gizmo has that property, else "hang".
##   p.release(vel := Vector3.ZERO)   give control back with that velocity (z ignored).
##       Holding ✕ after an upward release keeps the normal jump-cut (let go = shorter).
##   p.launch(vel)   springs / bounce goo: set velocity, keep control, leave the ground,
##       clear coyote/buffer and jump-cut so the full launch height is kept.
##   If the hero is forced off (goes down, slingshot, vehicle) while held, CORE calls
##   gizmo.player_dropped(p) if the gizmo has it, then held_by = null.
##   p.riding_platform   the mover node under your feet (read-only) or null.
## MOVING FLOORS: standing on a node that moves carries the hero when the floor node
##   (or one of its 3 parents) has move_delta() -> Vector3 (this physics frame's
##   movement; move it with process_physics_priority < 0 so it moves before heroes),
##   or meta "bs_mover" pointing at such a node (Kit.mover sets that). Works for solid
##   floors (layer 1) and jump-through "bs_platform" nodes.
## WALL-JUMP (only on climbable walls: a body in group "bs_walljump", or its parent is;
##   Kit.wall(..., {"walljump": true}) / Kit.shaft_wall make them): falling while pressing
##   into one = wall slide (slow fall, dust; state "wallslide", facing away from the wall);
##   the kick poses "walljump" for 0.3 s. respawn_drop poses "revive" for 0.6 s.
##   ✕ while touching it (or up to WJ_COYOTE s after) kicks up and away. Pressing toward
##   the wall is NOT needed to kick. `wall_sliding` is read-only; hook "wall_jump".
## STRAGGLER SLINGSHOT: pinned at the back screen edge ~0.5 s (or far behind) while a
##   friend is well ahead = ragdoll tumble launched toward the lead player (rightmost
##   living), lands near them, no damage, brief invuln. state "sling", model pose
##   "tumble". Not while riding or held. launch() poses "bounce" while rising.

const BsInput = preload("res://scripts/bs_input.gd")
const W = preload("res://scripts/bs_weapons.gd")
const Toon = preload("res://scripts/toon.gd")

# feel (metres, seconds)
const RUN := 7.2
const ACCEL_G := 70.0
const ACCEL_A := 45.0
const GRAV := 36.0
const FALL_MULT := 1.35
const JUMP_V := 13.6
const JUMP_CUT := 0.45
const MAX_FALL := 24.0
const COYOTE := 0.11
const BUFFER := 0.13
const HURT_INVULN := 1.6
const RESPAWN_INVULN := 2.2

var main: Node
var slot := 0
var device := -1
var hero_id := ""
var color := Color("ff5a5a")
var hp := 5
var max_hp := 5
var lives := 3
var score := 0
var weapon := "pistol"
var ammo := -1
var fun_id := ""           # FUNWEAPONS (bs_funweapons.gd): fun weapon in hand ("" = none); weapon/ammo stay saved underneath
var fun_uses := 0          # FUNWEAPONS: uses left
var fun_rj_used := false   # FUNWEAPONS: party-cannon rocket jump used this airtime
var bombs := 10
var alive := true
var out := false
var facing := 1
var aim := Vector2.RIGHT
var in_vehicle: Node = null
var inp: Dictionary = {}
var invuln := 0.0
var team := 0

var model: Node3D
var tag: Label3D           # "P1 ▼" over the head in the slot colour (co-op only)
var ring: MeshInstance3D   # find-my-hero: a soft slot-coloured ring on the ground under the hero (always)
var _ring_ray := PhysicsRayQueryParameters3D.new()
var _blink_faded := false
const BLINK_FADE := 0.6       # invuln blink "off" beat: 40% visible, never gone

const RING_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0);
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = smoothstep(0.5, 0.6, r) * (1.0 - smoothstep(0.9, 1.0, r));
	// slot colour with a darker inner edge, so it reads on pale floors (moon, snow) too
	ALBEDO = mix(col.rgb * 0.45, col.rgb, smoothstep(0.55, 0.7, r));
	ALPHA = a * col.a;
}
"""
var state := "idle"
var anim_t := 0.0
var crouching := false
var on_ground := false
var medium := "air"
var plat: Node = null
var _coyote := 0.0
var _buf := 0.0
var _fire_cd := 0.0
var _melee_cd := 0.0
var _shoot_t := 0.0
var _throw_t := 0.0
var _hurt_t := 0.0
var _down_t := 0.0
var _drop_t := 0.0
var _jump_held := false
var _prev_feet := 0.0
var _air_t := 0.0
var _peak_fall := 0.0
var _yaw := PI * 0.5
var _spin := 0.0
var _rng := RandomNumberGenerator.new()
var shots_fired := 0       # for tests
var shots := 0             # stats for SHELL's tally
var hits := 0
var kills := 0
var streak := 0              # rapid kill-streak counter (decays after 3.6 s)
var streak_t := 0.0
var overcharge_t := 0.0      # golden rapid-fire overdrive on duplicate weapon pickup!
var rescue_chain := 0        # classic Metal Slug unbroken no-death captive rescue chain!
var rescues := 0
var jumps := 0
var base_max_hp := 5       # max_hp before the "max_hp" mod
var bonus_max_hp := 0      # per-hero bonus HP (e.g. Slop Titan mode)
var bonus_scale := 1.0     # per-hero visual scale multiplier (e.g. Slop Titan mode)
var _scale_now := 1.0
var _head_now := 1.0
var _head_model: Node = null
var held_by: Node = null    # a PLAYGROUND gizmo controlling us (see header)
var riding_platform: Node = null
var last_hit_kind := ""     # what last hurt this hero: "touch", "boom", a bullet kind, "fell" (BOTS read it on a down)
var last_hit_by := ""       # who: "BOSS NAME/part", a foe kind, ...
var deaths := 0            # times this hero went down this run (both difficulties)
var slings := 0
var _sling_t := 0.0
var _bounce_t := 0.0
var _pin_t := 0.0
var _floor_mover: Node = null
var last_safe := Vector3.ZERO   # last solid, still, on-screen footing (respawns come back here)
var has_safe := false
var _fall_long := 0.0
const FALL_OUT := 1.5            # s of terminal-speed falling = out of the level: whoop back
const WJ_COYOTE := 0.14
const WJ_SLIDE := 3.2        # max slide speed (m/s down)
const WJ_KICK_X := 8.0
const WJ_LOCK := 0.16        # s of reduced steering after a kick (so it isn't cancelled)
var wall_sliding := false
var walljumps := 0
var _wj_t := 0.0             # wall contact coyote
var _wj_n := 0.0             # wall normal x (+1 = wall on our left)
var _wj_lock := 0.0
var _wjump_t := 0.0          # "walljump" pose time after a kick
var _revive_t := 0.0         # "revive" pose time after a respawn drop
# DOUBLE JUMP (user, 2026-12-17): one extra jump in the air. Pressed while holding AWAY from
# the way you were going, it becomes a slightly higher backwards somersault.
# TRIPLE JUMP (user): after the double jump OR the backflip, pressing ✕ right at the top
# (|vertical speed| <= TJ_WINDOW_V) launches an even bigger forward-flipping third jump.
# A press outside the window uses up the chance.
const DJ_V := 0.88           # double jump height vs a normal jump
const FLIP_V := 1.0          # backflip launch vs a normal jump (higher than the double jump)
const FLIP_VX := 6.0         # backflip push backwards (m/s)
const FLIP_TIME := 0.5       # one full turn
const TJ_V := 1.3            # triple jump launch vs a normal jump
const TJ_WINDOW_V := 3.6     # "at the top": vertical speed within ±this (≈0.2 s window)
const TJ_TIME := 0.6
var air_jumps := 0           # extra jumps left (1 after leaving the ground)
var double_jumps := 0        # counters for tests
var backflips := 0
var triple_jumps := 0
var _tj_ready := false       # a double jump / backflip happened; the triple jump can be timed
var _flip_t := 0.0           # > 0 while somersaulting
var _flip_len := FLIP_TIME
var _flip_back := false      # true = backflip (light steer only)
var _flip_dir := 0.0         # roll direction: +1 = rolling toward +x
var _takeoff_dir := 1.0      # the way you were going when you left the ground (backflip = hold the other way)
var _flip_posed := false     # the model is offset for the spin this frame
var _flip_pos0 := Vector3.ZERO
var _dj_t := 0.0             # "double jump" pose time
var cam_y := 0.0           # the height the camera frames you at (last footing; jumps don't drag it)


func setup(m: Node, entry: Dictionary, difficulty: String) -> void:
	main = m
	slot = int(entry.get("slot", 0))
	device = int(entry.get("device", -1))
	hero_id = String(entry.get("hero", ""))
	color = entry.get("color", Color("ff5a5a"))
	if difficulty == "arcade":
		max_hp = 1
		lives = 3
	else:
		max_hp = 5
		lives = 99
	base_max_hp = max_hp
	max_hp = maxi(1, base_max_hp + int(_mod("max_hp", 0)))
	hp = max_hp
	bombs = mini(int(W.GOO["start"]) + int(_mod("bombs", 0)), _bomb_max())
	name = "P%d" % (slot + 1)


## a squad mod from bs_main.mods (UPGRADES / META / mutators)
func _mod(key: String, def = 1.0):
	if main != null and main.has_method("mod"):
		return main.mod(key, def)
	return def


func _hook(nm: String, data: Dictionary) -> void:
	if main != null and main.has_method("emit_hook"):
		data["player"] = self
		main.emit_hook(nm, data)


func _bomb_max() -> int:
	return int(W.GOO["max"]) + int(_mod("bomb_max", 0))


## live mods: max_hp changes heal/trim, hero_scale resizes the model
func _sync_mods() -> void:
	var want := maxi(1, base_max_hp + int(_mod("max_hp", 0)) + bonus_max_hp)
	if want != max_hp:
		var dlt := want - max_hp
		max_hp = want
		hp = clampi(hp + maxi(dlt, 0), 1 if alive else 0, max_hp)
	if model == null:
		return
	var sc := float(_mod("hero_scale", 1.0)) * bonus_scale
	if sc != _scale_now:
		_scale_now = sc
		model.scale = Vector3.ONE * sc
	var hs := float(_mod("head_scale", 1.0))
	if (hs != _head_now or model != _head_model) and model.has_method("set_head_scale"):
		_head_now = hs
		_head_model = model
		model.set_head_scale(hs)


func _ready() -> void:
	_rng.randomize()
	add_to_group("bs_hittable")
	add_to_group("bs_player")
	collision_layer = 1 << 2
	collision_mask = 1
	axis_lock_linear_z = true
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)
	floor_constant_speed = true
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.6
	cs.shape = cap
	cs.position = Vector3(0, 0.8, 0)
	add_child(cs)
	_build_model()
	tag = Label3D.new()
	tag.text = "P%d\n▼" % (slot + 1)
	tag.font_size = 44
	tag.pixel_size = 0.01
	tag.outline_size = 14
	tag.modulate = color.lightened(0.15)
	tag.outline_modulate = Color(0.1, 0.07, 0.13)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.render_priority = 5
	tag.outline_render_priority = 4
	tag.line_spacing = -18.0
	tag.position = Vector3(0, 2.55, 0)
	add_child(tag)
	ring = MeshInstance3D.new()
	ring.name = "FindRing"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.9, 1.25)
	ring.mesh = pm
	var rsh := Shader.new()
	rsh.code = RING_SHADER
	var rmat := ShaderMaterial.new()
	rmat.shader = rsh
	rmat.set_shader_parameter("col", Color(color.r, color.g, color.b, 0.8))
	rmat.render_priority = 1
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	ring.visible = false
	add_child(ring)
	_ring_ray.collision_mask = 1


func _build_model() -> void:
	var path := "res://scripts/bs_heroes.gd"
	if ResourceLoader.exists(path):
		var hs = load(path)
		if hs != null and hs.has_method("build"):
			var mdl = hs.build(hero_id, color)
			if mdl is Node3D and (mdl as Node3D).has_method("pose"):
				model = mdl
	if model == null:
		model = Placeholder.new()
		(model as Placeholder).make(color)
	add_child(model)


# ---------------------------------------------------------------- API

func give_weapon(id: String) -> void:
	if id == "goo":
		give_bombs(5)
		return
	if not W.is_weapon(id):
		return
	var full_ammo := maxi(1, int(round(float(W.get_w(id)["ammo"]) * float(_mod("ammo", 1.0)))))
	if weapon == id and id != "pistol":
		# WEAPON OVERCHARGE!! Picking up a duplicate of your held gun grants bonus ammo + 6s golden overdrive!
		ammo = mini(int(round(float(full_ammo) * 1.8)), ammo + int(round(float(full_ammo) * 0.65)))
		overcharge_t = 6.0
		if main != null:
			if main.has_method("add_style"):
				main.add_style(10.0)
			if main.fx != null:
				if main.fx.has_method("ring"):
					main.fx.ring(global_position + Vector3(0, 1.0, 0), 0.35, 2.5, 0.30, Color(1.55, 1.38, 0.45, 0.90))
				main.fx.confetti(global_position + Vector3(0, 1.2, 0), 16)
				main.fx.text(global_position + Vector3(0, 2.5, 0), "OVERCHARGED!!", Color("ffe855"), 1.15)
		return
	weapon = id
	ammo = full_ammo


func give_bombs(n: int) -> void:
	bombs = mini(bombs + n, _bomb_max())


func heal(n: int) -> void:
	hp = mini(hp + n, max_hp)


func enter_vehicle(v: Node) -> void:
	if v == null or in_vehicle != null:
		return
	_drop_hold()
	_sling_t = 0.0
	_spin = 0.0
	_flip_t = 0.0
	_tj_ready = false
	in_vehicle = v
	crouching = false
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	plat = null
	if v.has_method("board"):
		v.board(self)
	_hook("vehicle_in", {"vehicle": v})
	if main != null:
		main.play_sfx("veh_in", global_position)


func exit_vehicle(eject: bool = false) -> void:
	if in_vehicle == null:
		return
	var v := in_vehicle
	in_vehicle = null
	if is_instance_valid(v) and v.has_method("unboard"):
		v.unboard(self)
	_hook("vehicle_out", {"vehicle": v, "eject": eject})
	collision_layer = 1 << 2
	collision_mask = 1
	global_position.z = 0.0
	velocity = Vector3(0, 15.0 if eject else 9.0, 0)
	if eject:
		invuln = maxf(invuln, 2.0)
	if main != null:
		main.play_sfx("veh_out", global_position)


# ---------------------------------------------------------------- external control

func grab(gizmo: Node) -> bool:
	if gizmo == null or not alive or in_vehicle != null or held_by != null or _sling_t > 0.0:
		return false
	held_by = gizmo
	plat = null
	riding_platform = null
	_floor_mover = null
	crouching = false
	velocity = Vector3.ZERO
	_coyote = 0.0
	_buf = 0.0
	return true


func release(vel: Vector3 = Vector3.ZERO) -> void:
	if held_by == null:
		return
	held_by = null
	velocity = Vector3(vel.x, vel.y, 0.0)
	plat = null
	_coyote = 0.0
	_buf = 0.0
	_peak_fall = 0.0
	_prev_feet = global_position.y
	_jump_held = vel.y > 0.0 and bool(inp.get("jump", false))
	global_position.z = 0.0


func launch(vel: Vector3) -> void:
	if not alive or in_vehicle != null:
		return
	if held_by != null:
		release(vel)
	velocity = Vector3(vel.x, vel.y, 0.0)
	plat = null
	_coyote = 0.0
	_buf = 0.0
	_jump_held = false
	_peak_fall = 0.0
	_drop_t = 0.12   # don't re-land on the jump-through you just left
	on_ground = false
	_bounce_t = 0.7


func _drop_hold() -> void:
	if held_by == null:
		return
	var g := held_by
	held_by = null
	if is_instance_valid(g) and g.has_method("player_dropped"):
		g.player_dropped(self)


func _held_step(delta: float) -> void:
	if not is_instance_valid(held_by):
		held_by = null
		return
	global_position.z = 0.0
	cam_y = global_position.y - 1.0
	_prev_feet = global_position.y
	on_ground = false
	crouching = false
	_combat()
	_touch_damage()
	if not is_instance_valid(held_by):   # a touch hit can drop the hold (and kill) mid-step
		held_by = null
		return
	var hp_name = held_by.get("hold_pose")
	state = String(hp_name) if hp_name != null else "hang"
	if _hurt_t > 0.0:
		state = "hurt"
	_pose(delta)
	if main != null and main.cam != null and global_position.y < main.screen_rect().position.y - 3.0:
		_drop_hold()
		_fell()
	elif main != null and main.cam != null and global_position.x < main.screen_rect().position.x - 1.2:
		# left behind on a swing/rope while the party moved on: let go and catch up
		_drop_hold()
		_edges()


## carried by whatever moves under our feet (see header)
func _mover_delta(n: Node) -> Vector3:
	var a := n
	for i in 4:
		if a == null:
			break
		if a.has_method("move_delta"):
			return a.move_delta()
		if a.has_meta("bs_mover"):
			var mv = a.get_meta("bs_mover")
			if is_instance_valid(mv) and mv.has_method("move_delta"):
				return mv.move_delta()
		a = a.get_parent()
	return Vector3.ZERO


func _is_mover(n: Node) -> bool:
	var a := n
	for i in 4:
		if a == null:
			return false
		if a.has_method("move_delta") or a.has_meta("bs_mover"):
			return true
		a = a.get_parent()
	return false


# ---------------------------------------------------------------- safe ground / fall-out

func _track_safe(now_ground: bool, delta: float) -> void:
	if now_ground and (medium == "air" or medium == "lowgrav") and _floor_mover == null and held_by == null and _sling_t <= 0.0:
		var ok := plat == null or not _is_mover(plat)
		if ok and plat == null:
			for ci in get_slide_collision_count():
				var col = get_slide_collision(ci).get_collider()
				if col is Node and ((col as Node).is_in_group("bs_hittable") or (col as Node).is_in_group("bs_vehicle")):
					ok = false   # crates break, rides drive off
		if ok and main != null and main.cam != null and main.screen_rect().has_point(Vector2(global_position.x, global_position.y + 0.5)):
			last_safe = global_position
			has_safe = true
	# falling at full speed for FALL_OUT s = left the level (no floor below): whoop back
	if not now_ground and medium == "air" and velocity.y <= -MAX_FALL * 0.9:
		_fall_long += delta
		if _fall_long >= FALL_OUT:
			_fall_long = 0.0
			_fell()
	else:
		_fall_long = 0.0


# ---------------------------------------------------------------- wall-jump

func _wall_check(mv: Vector2) -> void:
	wall_sliding = false
	if is_on_floor() or plat != null or (medium != "air" and medium != "lowgrav"):
		_wj_t = 0.0
		return
	var nx := 0.0
	if is_on_wall():
		for ci in get_slide_collision_count():
			var c := get_slide_collision(ci)
			var n := c.get_normal()
			if absf(n.x) > 0.7 and _is_wj(c.get_collider()):
				nx = signf(n.x)
				break
	if nx == 0.0:
		# touching without pressing in: probe a little toward both sides
		for sd in [-1.0, 1.0]:
			var kc := move_and_collide(Vector3(sd * 0.12, 0, 0), true)
			if kc != null and absf(kc.get_normal().x) > 0.7 and _is_wj(kc.get_collider()):
				nx = signf(kc.get_normal().x)
				break
	if nx == 0.0:
		return
	_wj_t = WJ_COYOTE
	_wj_n = nx
	if mv.x * -nx > 0.3 and velocity.y < 0.0:
		wall_sliding = true
		facing = 1 if nx > 0.0 else -1
		if main != null and main.fx != null and int(anim_t * 20.0) % 4 == 0:
			main.fx.puff(global_position + Vector3(-nx * 0.35, 1.2, 0.2), Color(0.9, 0.85, 0.75), 1)


func _is_wj(n) -> bool:
	if not (n is Node):
		return false
	var a: Node = n
	for i in 3:
		if a == null:
			return false
		if a.is_in_group("bs_walljump"):
			return true
		a = a.get_parent()
	return false


# ---------------------------------------------------------------- slingshot

const SLING_T := 0.85

func _try_sling() -> bool:
	if main == null or _sling_t > 0.0 or in_vehicle != null or held_by != null or not alive:
		return false
	var lead = main.lead_player(self)
	if lead == null or not is_instance_valid(lead) or lead == self:
		return false
	var lp: Vector3 = (lead as Node3D).global_position
	if lp.x - global_position.x < 4.0:
		return false
	var r: Rect2 = main.screen_rect()
	var tx := clampf(lp.x - 1.6, r.position.x + 1.5, r.end.x - 1.5)
	tx = _safe_x(tx, r)
	var ty := lp.y + 0.5
	var lcy = lead.get("cam_y")
	var gy := _floor_at(tx, float(lcy) if lcy != null else lp.y, 10.0)
	if not is_nan(gy) and gy > r.position.y + 0.6 and gy < r.end.y - 1.0:
		ty = gy + 0.5   # land on the ground near the leader (they may be mid-jump)
	var t := SLING_T
	var g := GRAV * 0.8
	velocity = Vector3((tx - global_position.x) / t, (ty - global_position.y + 0.5 * g * t * t) / t, 0.0)
	_sling_t = t
	slings += 1
	_hook("sling", {"to": lead})
	plat = null
	crouching = false
	collision_mask = 0
	invuln = maxf(invuln, t + 1.0)
	_pin_t = 0.0
	if main != null:
		main.play_sfx("jump", global_position)
		if main.fx != null:
			main.fx.puff(global_position + Vector3(0, 0.8, 0), Color(1, 1, 1), 6)
			main.fx.text(global_position + Vector3(0, 2.4, 0), "WHEEE!", color, 0.9)
	return true


func _sling_step(delta: float) -> void:
	_sling_t -= delta
	velocity.y -= GRAV * 0.8 * delta
	global_position += velocity * delta
	global_position.z = 0.0
	_spin += delta * 16.0 * float(facing)
	state = "sling"
	if model != null:
		model.rotation = Vector3(0, _yaw, 0)
		model.visible = true
		_set_blink(false)
		if model.has_method("pose"):
			model.pose("tumble", anim_t, aim)   # HEROES spin the body about the belly
	if tag != null:
		tag.visible = main != null and main.players.size() > 1
	if main != null and main.fx != null and int(anim_t * 30.0) % 3 == 0:
		main.fx.puff(global_position + Vector3(0, 0.8, 0), Color(1, 1, 1, 0.7), 1)
	if _sling_t <= 0.0:
		_sling_t = 0.0
		_spin = 0.0
		_flip_t = 0.0
		collision_mask = 1
		velocity.x *= 0.25
		velocity.y = minf(velocity.y, 0.0)
		_prev_feet = global_position.y + 0.5
		_peak_fall = 0.0
		cam_y = global_position.y
		if model != null:
			model.rotation = Vector3(0, _yaw, 0)


func respawn_drop() -> void:
	if in_vehicle != null:
		exit_vehicle(false)
	var r: Rect2 = main.screen_rect() if main != null else Rect2(-15, -4, 30, 17)
	var spot := _spawn_spot(r) if main != null and is_inside_tree() else Vector3.INF
	if spot != Vector3.INF:
		# land on the floor the squad is playing on (never on roofs above it)
		global_position = spot + Vector3(0, 1.4, 0)
		cam_y = spot.y
	else:
		# nothing safe on screen (e.g. the platform crumbled in a y_up room): go back to our
		# last safe ground (or the floor under it), and bring the camera down to it
		var rs := Vector3.INF
		if has_safe and main != null and is_inside_tree() and last_safe.x > r.position.x + 0.5 and last_safe.x < r.end.x - 0.5:
			var fy := _floor_at(last_safe.x, last_safe.y, 30.0)
			if not is_nan(fy):
				rs = Vector3(last_safe.x, fy, 0)
		if rs != Vector3.INF:
			global_position = rs + Vector3(0, 1.4, 0)
			cam_y = rs.y
			if main.cam != null and main.cam.has_method("recover_to"):
				main.cam.recover_to(rs)
			spot = rs
	if spot == Vector3.INF:
		var x := r.position.x + r.size.x * 0.3 + slot * 1.2
		var lead = main.lead_player(self) if main != null else null
		if lead != null:
			x = clampf((lead as Node3D).global_position.x - 1.5 + slot * 0.6, r.position.x + 2.0, r.end.x - 2.0)
		x = _safe_x(x, r)
		global_position = Vector3(x, r.end.y - 1.0, 0)
		cam_y = r.get_center().y - 4.0
	_prev_feet = global_position.y
	_fall_long = 0.0
	velocity = Vector3(0, -6.0, 0)
	alive = true
	out = false
	hp = max_hp
	invuln = RESPAWN_INVULN
	_hurt_t = 0.0
	_spin = 0.0
	_flip_t = 0.0
	_tj_ready = false
	plat = null
	_drop_t = 0.0
	_sling_t = 0.0
	_pin_t = 0.0
	_drop_hold()
	collision_layer = 1 << 2
	collision_mask = 1
	if model != null:
		model.visible = true
		model.rotation = Vector3.ZERO
	state = "fall"
	invuln = RESPAWN_INVULN * float(_mod("invuln", 1.0))
	_revive_t = 0.6
	_hook("respawn", {})


## Where a respawn/whoop lands: solid floor near the lead hero's FOOTING (rays start just
## above it, so corridor roofs and ceilings above the squad are ignored), else a friend's or
## our own last safe spot on screen, else a column scan of the screen. INF = none found.
func _spawn_spot(r: Rect2) -> Vector3:
	var refs: Array = []
	var lead = main.lead_player(self)
	if lead != null and is_instance_valid(lead):
		var lcy = lead.get("cam_y")
		refs.append(Vector2((lead as Node3D).global_position.x - 1.5 + slot * 0.6, float(lcy) if lcy != null else (lead as Node3D).global_position.y))
	var view := r.grow(1.0)
	for q in main.players:
		if q == self or not is_instance_valid(q) or not q.alive or not bool(q.get("has_safe")):
			continue
		var qs: Vector3 = q.last_safe
		if view.has_point(Vector2(qs.x, qs.y)):
			refs.append(Vector2(qs.x, qs.y))
	if has_safe and view.has_point(Vector2(last_safe.x, last_safe.y)):
		refs.append(Vector2(last_safe.x, last_safe.y))
	for ref in refs:
		var rv: Vector2 = ref
		for i in 13:
			var off := float((i + 1) / 2) * 1.5 * (1.0 if i % 2 == 1 else -1.0)
			var x := clampf(rv.x + off, r.position.x + 1.5, r.end.x - 1.5)
			var fy := _floor_at(x, rv.y, 10.0)
			if not is_nan(fy) and fy > r.position.y + 0.3 and fy < r.end.y - 2.0 and _clear_at(Vector3(x, fy, 0)):
				return Vector3(x, fy, 0)
	# no known squad floor (e.g. vertical rooms): scan the screen from its top band
	for i in 13:
		var off2 := float((i + 1) / 2) * 1.6 * (1.0 if i % 2 == 1 else -1.0)
		var x2 := clampf(r.get_center().x + off2, r.position.x + 1.5, r.end.x - 1.5)
		var fy2 := _floor_at(x2, r.end.y - 3.0, r.size.y - 3.5)
		if not is_nan(fy2) and fy2 > r.position.y + 0.3 and _clear_at(Vector3(x2, fy2, 0)):
			return Vector3(x2, fy2, 0)
	return Vector3.INF


## top of the highest floor (solid or jump-through) under x between ref_y + 3 and ref_y - down
func _floor_at(x: float, ref_y: float, down: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, ref_y + 3.0, 0), Vector3(x, ref_y - down, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var best := NAN
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.5:
		best = (hit["position"] as Vector3).y
	for pl in get_tree().get_nodes_in_group("bs_platform"):
		if not pl.has_method("plat_top"):
			continue
		var t: Vector3 = pl.plat_top()
		if x < t.x + 0.3 or x > t.y - 0.3 or t.z > ref_y + 3.0 or t.z < ref_y - down:
			continue
		if _is_mover(pl):
			continue
		if is_nan(best) or t.z > best:
			best = t.z
	return best


## room for a hero standing at p (not inside a wall or under a low ceiling)
func _clear_at(p: Vector3) -> bool:
	var ss := get_world_3d().direct_space_state
	for hy in [0.6, 1.3, 2.0]:
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = p + Vector3(0, hy, 0)
		pq.collision_mask = 1
		if not ss.intersect_point(pq, 1).is_empty():
			return false
	return true


## Nearest x (to the wanted one) with solid ground on screen, so a drop-in never lands in a pit.
func _safe_x(want: float, r: Rect2) -> float:
	if main == null or main.mission == null or not main.mission.has_method("ground_y"):
		return want
	for i in 17:
		var off := float((i + 1) / 2) * 1.5 * (1.0 if i % 2 == 1 else -1.0)
		var x := clampf(want + off, r.position.x + 1.5, r.end.x - 1.5)
		var gy: float = main.mission.ground_y(x)
		if gy > r.position.y + 0.6 and gy < r.end.y - 2.5:
			return x
	return want


func bs_box() -> Rect2:
	var p := global_position
	var k := clampf(_scale_now, 0.3, 2.5)   # "hero_scale" mod shrinks/grows the real hit box
	var h := (1.0 if crouching else 1.65) * k
	return Rect2(p.x - 0.38 * k, p.y + 0.05, 0.76 * k, h)


func bs_hit(dmg: float, at: Vector3, kind: String, from: Node) -> void:
	if not alive or invuln > 0.0 or in_vehicle != null:
		return
	if dmg <= 0.0:
		# no damage = no hurt: at most a little shove away from the source
		var sx := signf(global_position.x - at.x)
		if sx != 0.0 and absf(velocity.x) < 3.0:
			velocity.x = sx * 3.0
		return
	if kind == "touch" and not _touch_allowed(from):
		return
	if main != null and main.get("god"):
		return
	last_hit_kind = kind
	last_hit_by = _hit_name(from)
	if main != null:
		main.play_sfx("hurt", global_position)
		main.shake(0.35)
		main.hitstop(0.05)
		if main.has_method("drop_style"):
			main.drop_style(24.0)
	if main != null and main.difficulty == "arcade":
		_down()
		return
	hp -= 1
	_hurt_t = 0.35
	invuln = HURT_INVULN * float(_mod("invuln", 1.0))
	_hook("hurt", {"from": from, "kind": kind, "hp": hp})
	var kx := -float(facing)
	if from is Node3D:
		kx = signf(global_position.x - (from as Node3D).global_position.x)
		if kx == 0.0:
			kx = -float(facing)
	velocity = Vector3(kx * 6.0, 7.0, 0)
	if hp <= 0:
		_down()


func _down() -> void:
	_drop_hold()
	_sling_t = 0.0
	if main != null and int(_mod("revive", 0)) > int(main.get("revives_used")):
		_revive()
		return
	alive = false
	deaths += 1
	if tag != null:
		tag.visible = false
	_spin = 0.0
	_flip_t = 0.0
	_tj_ready = false
	crouching = false
	plat = null
	collision_mask = 0
	velocity = Vector3(-float(facing) * 3.0, 12.0, 0)
	weapon = "pistol"
	ammo = -1
	overcharge_t = 0.0
	rescue_chain = 0
	if main != null:
		main.play_sfx("death", global_position)
		if main.fx != null:
			main.fx.confetti(global_position + Vector3(0, 1, 0.5), 20)
			main.fx.text(global_position + Vector3(0, 2.4, 0), "OOF!", color, 1.2)
	if main != null and main.difficulty == "arcade":
		lives -= 1
		if lives > 0:
			_down_t = 1.6
		else:
			out = true
			_down_t = 0.0
	else:
		_down_t = 2.0
	_down_t *= float(_mod("respawn_time", 1.0))
	if main != null:
		main.on_player_down(self)
	_hook("down", {"deaths": deaths, "total_deaths": int(main.get("total_deaths")) if main != null else deaths})


## "revive" mod: a squad charge saves a hero from going down (once per charge per mission)
func _revive() -> void:
	main.revives_used = int(main.revives_used) + 1
	var r: Rect2 = main.screen_rect()
	if global_position.y < r.position.y + 0.5:
		respawn_drop()
	hp = maxi(1, int(ceil(max_hp * 0.5)))
	invuln = maxf(invuln, 2.5)
	velocity = Vector3(0, 10.0, 0)
	if main.fx != null:
		main.fx.text(global_position + Vector3(0, 2.4, 0), "REVIVED!", color, 1.2)
		main.fx.confetti(global_position + Vector3(0, 1, 0.5), 14)
	_hook("revive", {})


## arcade continue: full lives, score reset, drop back in.
func continue_play() -> void:
	lives = 3
	score = 0
	out = false
	respawn_drop()


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	inp = BsInput.read(device)
	if main != null and main.state != "playing" and main.state != "continue":
		inp = {"move": Vector2.ZERO}
	anim_t += delta
	invuln = maxf(0.0, invuln - delta)
	_sync_mods()
	_hurt_t = maxf(0.0, _hurt_t - delta)
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_melee_cd = maxf(0.0, _melee_cd - delta)
	_shoot_t = maxf(0.0, _shoot_t - delta)
	_throw_t = maxf(0.0, _throw_t - delta)
	_drop_t = maxf(0.0, _drop_t - delta)
	_bounce_t = maxf(0.0, _bounce_t - delta)
	_wjump_t = maxf(0.0, _wjump_t - delta)
	_revive_t = maxf(0.0, _revive_t - delta)
	_flip_t = maxf(0.0, _flip_t - delta)
	_dj_t = maxf(0.0, _dj_t - delta)
	if streak_t > 0.0:
		streak_t = maxf(0.0, streak_t - delta)
		if streak_t <= 0.0:
			streak = 0
	if overcharge_t > 0.0:
		overcharge_t = maxf(0.0, overcharge_t - delta)
		if alive and in_vehicle == null and main != null and main.fx != null and Engine.get_physics_frames() % 7 == 0:
			var sp_at := muzzle_pos() + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.2, 0.25), -0.1)
			main.fx.blob(sp_at, Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(1.2, 2.5), 0.0), 0.12, 0.28, Color(1.55, 1.42, 0.55, 0.82), 0.0, 0.02)
	if in_vehicle != null:
		if not is_instance_valid(in_vehicle):
			in_vehicle = null
			collision_layer = 1 << 2
			collision_mask = 1
		else:
			if inp.get("act_p", false):
				exit_vehicle(false)
			state = "ride"
			_pose(delta)
			return
	if not alive:
		_dead_step(delta)
		return
	if held_by != null:
		_held_step(delta)
		if held_by != null or not alive:
			return
	if _sling_t > 0.0:
		_sling_step(delta)
		return
	var was_medium := medium
	medium = main.medium_at(global_position + Vector3(0, 0.9, 0)) if main != null else "air"
	if medium == "water" and was_medium != "water" and main != null:
		if main.fx != null:
			main.fx.splash(global_position + Vector3(0, 0.9, 0))
		main.play_sfx("splash", global_position)
	_move(delta)
	_combat()
	_check_buddy_revive()
	_edges()
	_touch_damage()
	_pick_state()
	_pose(delta)


func _dead_step(delta: float) -> void:
	velocity.y -= GRAV * 0.8 * delta
	global_position += velocity * delta
	_spin += delta * 14.0
	state = "die"
	if model != null:
		model.rotation = Vector3(0, _yaw, _spin)
		model.visible = global_position.y > (main.screen_rect().position.y - 4.0 if main != null else -50.0)
		_set_blink(false)
		if model.has_method("pose"):
			model.pose("die", anim_t, aim)
	if out:
		return
	_down_t -= delta
	if _down_t <= 0.0:
		respawn_drop()


func _move(delta: float) -> void:
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var grav := GRAV
	var run := RUN
	var jump_v := JUMP_V
	var max_fall := MAX_FALL
	run *= float(_mod("move_speed", 1.0))
	jump_v *= float(_mod("jump", 1.0))
	grav *= float(_mod("gravity", 1.0))
	match medium:
		"water":
			grav = 9.0
			run = 4.6
			jump_v = 6.5
			max_fall = 3.2
		"space":
			grav = 2.6
			run = 5.2
			jump_v = 4.0
			max_fall = 4.0
		"lowgrav":
			grav = 14.0
			jump_v = 10.5
			max_fall = 11.0
	var was_ground := on_ground
	on_ground = is_on_floor() or plat != null
	if on_ground:
		_takeoff_dir = signf(velocity.x) if absf(velocity.x) > 1.0 else float(facing)
		_coyote = COYOTE
		_air_t = 0.0
		air_jumps = 1
		_flip_t = 0.0
		_tj_ready = false
		fun_rj_used = false   # FUNWEAPONS: the party-cannon rocket jump is back
	else:
		_coyote = maxf(0.0, _coyote - delta)
		_air_t += delta
		if wall_sliding:   # a wall slide gives the double jump back
			air_jumps = 1
			_tj_ready = false
	if inp.get("jump_p", false):
		_buf = BUFFER
	else:
		_buf = maxf(0.0, _buf - delta)
	crouching = on_ground and mv.length() >= 0.35 and absf(wrapf(mv.angle() + PI * 0.5, -PI, PI)) <= deg_to_rad(15.0)
	# horizontal
	var want := 0.0
	if not crouching:
		want = mv.x * run
		if absf(mv.x) > 0.25:
			want = signf(mv.x) * maxf(absf(mv.x), 0.6) * run
	if absf(mv.x) > 0.25 and _flip_t <= 0.0:   # a backflip keeps you facing forward
		facing = 1 if mv.x > 0.0 else -1
	var acc := ACCEL_G if on_ground else ACCEL_A
	if _flip_t > 0.0 and _flip_back:
		acc *= 0.25   # the backflip carries you back; a light steer only
	_wj_t = maxf(0.0, _wj_t - delta)
	_wj_lock = maxf(0.0, _wj_lock - delta)
	if _wj_lock > 0.0:
		acc *= 0.15
	if medium == "space":
		acc = 9.0
	if _hurt_t > 0.0:
		acc *= 0.15
	elif on_ground and medium != "space" and want != 0.0 and signf(want) != signf(velocity.x):
		velocity.x = 0.0   # snappy turn-around
	velocity.x = move_toward(velocity.x, want, acc * delta)
	# jumping
	var jumped := false
	if _buf > 0.0:
		if plat != null and mv.y < -0.5:
			plat = null
			_drop_t = 0.3
			velocity.y = -2.0
			_buf = 0.0
			_coyote = 0.0
			crouching = false
		elif _coyote > 0.0:
			velocity.y = jump_v
			_buf = 0.0
			_coyote = 0.0
			plat = null
			jumped = true
			_jump_held = true
			jumps += 1
			if main != null:
				main.play_sfx("jump", global_position)
			_hook("jump", {"pos": global_position})
		elif _wj_t > 0.0 and (medium == "air" or medium == "lowgrav"):
			velocity = Vector3(_wj_n * WJ_KICK_X, jump_v * 0.95, 0)
			facing = 1 if _wj_n > 0.0 else -1
			_takeoff_dir = float(facing)
			_buf = 0.0
			_wj_t = 0.0
			_wj_lock = WJ_LOCK
			_wjump_t = 0.3
			_jump_held = true
			jumped = true
			wall_sliding = false
			walljumps += 1
			if main != null:
				main.play_sfx("jump", global_position)
				if main.fx != null:
					main.fx.puff(global_position + Vector3(-_wj_n * 0.4, 0.6, 0), Color(0.95, 0.9, 0.8), 4)
			_hook("wall_jump", {"pos": global_position, "dir": _wj_n})
		elif _tj_ready and air_jumps <= 0 and (medium == "air" or medium == "lowgrav") and not on_ground:
			# TRIPLE JUMP: only if the press lands at the top of the double jump / backflip
			_buf = 0.0
			_tj_ready = false
			if absf(velocity.y) <= TJ_WINDOW_V:
				velocity.y = jump_v * TJ_V
				if absf(mv.x) > 0.4:
					facing = 1 if mv.x > 0.0 else -1
					velocity.x = signf(mv.x) * maxf(absf(velocity.x), run)
				_flip_t = TJ_TIME
				_flip_len = TJ_TIME
				_flip_back = false
				_flip_dir = float(facing)   # a forward somersault
				_jump_held = true
				jumped = true
				triple_jumps += 1
				if main != null:
					main.play_sfx("jump", global_position)
					if main.fx != null:
						main.fx.puff(global_position + Vector3(0, 0.1, 0), Color(1.0, 0.92, 0.4), 9)
						main.fx.confetti(global_position + Vector3(0, 0.6, 0), 8)
						main.fx.text(global_position + Vector3(0, 2.4, 0), "WAHOO!", Color(1.0, 0.92, 0.4), 0.7)
				_hook("triple_jump", {"pos": global_position})
		elif air_jumps > 0 and (medium == "air" or medium == "lowgrav") and not on_ground:
			# DOUBLE JUMP, or a backwards somersault when holding away from your travel
			var travel := _takeoff_dir   # the way you left the ground (or the wall)
			var back := absf(mv.x) > 0.4 and signf(mv.x) != travel
			air_jumps -= 1
			_buf = 0.0
			_jump_held = false   # always full height (no jump-cut), so the triple's timing is fair
			jumped = true
			plat = null
			if back:
				velocity.y = jump_v * FLIP_V
				velocity.x = signf(mv.x) * maxf(FLIP_VX, absf(velocity.x) * 0.5)
				facing = int(travel)   # keep looking forward while flipping back
				_flip_t = FLIP_TIME
				_flip_len = FLIP_TIME
				_flip_back = true
				_flip_dir = signf(mv.x)
				backflips += 1
			else:
				velocity.y = jump_v * DJ_V
				_dj_t = 0.25
				double_jumps += 1
			_tj_ready = true
			if main != null:
				main.play_sfx("jump", global_position)
				if main.fx != null:
					main.fx.puff(global_position + Vector3(0, 0.1, 0), Color(0.95, 0.95, 1.0), 5)
			_hook("backflip" if back else "double_jump", {"pos": global_position})
		elif medium == "water" and main != null and main.medium_at(global_position + Vector3(0, 2.3, 0)) != "water":
			velocity.y = JUMP_V * 0.95   # at the surface: leap out onto the bank
			_buf = 0.0
			_jump_held = true
			if main.fx != null:
				main.fx.splash(global_position + Vector3(0, 1.2, 0))
		elif medium == "water" or medium == "space":
			velocity.y = maxf(velocity.y, jump_v)   # swim stroke / jet puff
			_buf = 0.0
			if main != null and main.fx != null and medium == "space":
				main.fx.puff(global_position, Color(0.8, 0.9, 1.0), 3)
	var jh: bool = inp.get("jump", false)
	if medium == "water" and jh and not on_ground and main != null:
		if main.medium_at(global_position + Vector3(0, 2.3, 0)) != "water" and velocity.y < 4.0:
			velocity.y = JUMP_V * 0.95   # held ✕ at the surface: hop out
			_jump_held = true
		else:
			velocity.y = minf(velocity.y + 16.0 * delta, 3.4)   # held ✕ swims up
	if not jh and _jump_held:
		_jump_held = false
		if velocity.y > 0.0 and medium == "air" and not on_ground:
			velocity.y *= JUMP_CUT
	if not on_ground or jumped:
		var g := grav
		if velocity.y < 0.0 and medium == "air":
			g *= FALL_MULT
		if medium == "space" and jh:
			g = -6.0
		velocity.y = maxf(velocity.y - g * delta, -max_fall)
		if wall_sliding and velocity.y < -WJ_SLIDE:
			velocity.y = move_toward(velocity.y, -WJ_SLIDE, 60.0 * delta)
		if medium == "space":
			velocity.y = minf(velocity.y, 5.0)
	_peak_fall = minf(_peak_fall, velocity.y)
	# move
	_prev_feet = global_position.y
	if plat != null and not jumped:
		velocity.y = 0.0
	if _floor_mover != null and not jumped:
		if is_instance_valid(_floor_mover) and _floor_mover.is_inside_tree():
			global_position += _mover_delta(_floor_mover)
		else:
			_floor_mover = null
	move_and_slide()
	global_position.z = 0.0
	_floor_mover = null
	_wall_check(mv)
	if is_on_floor():
		for ci in get_slide_collision_count():
			var col = get_slide_collision(ci).get_collider()
			if col is Node and _is_mover(col):
				_floor_mover = col
				break
	_platforms(jumped)
	riding_platform = _floor_mover if _floor_mover != null else (plat if plat != null and _is_mover(plat) else null)
	var now_ground := is_on_floor() or plat != null
	if now_ground and not was_ground and _air_t > 0.05:
		_hook("land", {"pos": global_position, "fall_speed": -_peak_fall})
	if now_ground and not was_ground and _peak_fall < -9.0 and main != null:
		if main.fx != null:
			main.fx.puff(global_position, Color(0.9, 0.85, 0.75), 5)
			if _peak_fall < -14.0:
				main.fx.puff(global_position + Vector3(-0.45, 0.05, 0.0), Color(0.95, 0.9, 0.82), 4)
				main.fx.puff(global_position + Vector3(0.45, 0.05, 0.0), Color(0.95, 0.9, 0.82), 4)
		main.play_sfx("land", global_position)
	if now_ground:
		_peak_fall = 0.0
	on_ground = now_ground
	var py := global_position.y
	if now_ground or medium != "air" or py < cam_y:
		cam_y = py
	_track_safe(now_ground, delta)


func _platforms(jumped: bool) -> void:
	var feet := global_position.y
	if plat != null:
		if not is_instance_valid(plat) or not plat.is_inside_tree() or jumped:
			plat = null
		else:
			if plat.has_method("move_delta") or plat.has_meta("bs_mover"):
				global_position.x += _mover_delta(plat).x   # ride moving platforms
			else:
				var dp = plat.get("delta_pos")
				if dp is Vector3:
					global_position.x += (dp as Vector3).x
			var t: Vector3 = plat.plat_top()
			if global_position.x < t.x - 0.35 or global_position.x > t.y + 0.35:
				plat = null
			else:
				global_position.y = t.z
				velocity.y = 0.0
				return
	if _drop_t > 0.0 or velocity.y > 0.0 or main == null:
		return
	for pl in get_tree().get_nodes_in_group("bs_platform"):
		var t2: Vector3 = pl.plat_top()
		if global_position.x < t2.x - 0.3 or global_position.x > t2.y + 0.3:
			continue
		if _prev_feet >= t2.z - 0.06 and feet <= t2.z + 0.02:
			global_position.y = t2.z
			velocity.y = 0.0
			plat = pl
			return


const AIM_STEP := PI / 6.0   # 12 directions


## 360° aim snapped every 30°. Facing follows the stick's side; straight up/down keep it.
func _aim_dir(mv: Vector2, lock: bool) -> Vector2:
	if crouching:
		return Vector2(facing, 0)
	if mv.length() < 0.35:
		return Vector2(facing, 0)
	var a := snappedf(mv.angle(), AIM_STEP)
	var d := Vector2.from_angle(a)
	if mv.x != 0.0 and mv.y != 0.0 and absf(absf(mv.x) - absf(mv.y)) < 0.0001:
		# a digital diagonal (keyboard / D-pad) sits exactly on a 45° rounding tie: make it
		# 30° off horizontal (60° with lock held), mirrored exactly on every side (BOTS)
		var e := PI / 3.0 if lock else PI / 6.0
		d = Vector2(signf(mv.x) * cos(e), signf(mv.y) * sin(e))
	if absf(d.x) < 0.01:
		d.x = 0.0
	if wall_sliding:
		d.x = absf(d.x) * float(facing)   # back to the wall: aim away from it (mirrored)
		return d
	if _flip_t > 0.0:
		return d   # mid-somersault: keep facing the way the flip started
	if d.x > 0.0:
		facing = 1
	elif d.x < 0.0:
		facing = -1
	return d


func muzzle_pos() -> Vector3:
	if model != null and model.has_method("muzzle"):
		var mz = model.muzzle()
		if mz is Vector3:
			var g: Vector3 = mz
			g.z = 0.0
			return g
	var base_y := 0.62 if crouching else 1.12
	if medium == "water" or medium == "space":
		base_y = 0.9
	return global_position + Vector3(aim.x * 0.75, base_y + aim.y * 0.55, 0.0)


func _combat() -> void:
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	aim = _aim_dir(mv, inp.get("lock", false))
	# FUNWEAPONS: a fun weapon in hand takes over □ until its uses run out (bs_funweapons.gd)
	if fun_id != "" and main != null and main.get("funw") != null and main.funw.combat(self):
		if inp.get("bomb_p", false) and bombs > 0:
			_throw()
		return
	var fire_p: bool = inp.get("fire_p", false)
	var fire: bool = inp.get("fire", false)
	if fire_p and _melee_cd <= 0.0:
		var tgt := _melee_target()
		if tgt != null:
			_melee(tgt)
			return
		if _parry_bullet():
			return
	var rate: float = float(W.get_w(weapon)["rate"]) / maxf(0.1, float(_mod("fire_rate", 1.0)))
	if fire_p and _fire_cd <= rate * 0.45:
		_shoot()   # mashing beats holding, a little
	elif fire and _fire_cd <= 0.0 and bool(W.get_w(weapon)["auto"]):
		_shoot()
	if inp.get("bomb_p", false) and bombs > 0:
		_throw()


func _melee_target() -> Node:
	var reach: float = W.MELEE["reach"]
	var me := bs_box()
	var zone := Rect2(me.position.x + (me.size.x if facing > 0 else -reach), me.position.y, reach, me.size.y)
	zone = zone.merge(me.grow(0.1))
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		var tm = n.get("team")
		if tm == null or int(tm) == 0:
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		if (n.bs_box() as Rect2).intersects(zone):
			return n
	return null


func _parry_bullet() -> bool:
	if main == null or main.bullets == null:
		return false
	var bs_arr: Array = main.bullets.b
	if bs_arr.is_empty():
		return false
	var me := bs_box()
	var reach := 1.95
	var zone := Rect2(me.position.x + (me.size.x * 0.3 if facing > 0 else -reach), me.position.y - 0.2, reach + me.size.x * 0.7, me.size.y + 0.5)
	var is_brawl := bool(main.get("brawl"))
	for bd in bs_arr:
		var bteam := int(bd["team"])
		var bkind := String(bd["kind"])
		if bkind == "enemy_laser":
			continue
		var hostile: bool = (bteam == 1) or (is_brawl and bd["shooter"] != self and bteam == 0)
		if not hostile:
			continue
		var bp: Vector3 = bd["p"]
		if not zone.has_point(Vector2(bp.x, bp.y)):
			continue
		# MELEE BULLET PARRY!! Swat hostile shot right back along your aim vector!
		var old_v: Vector3 = bd["v"]
		var aim_v := Vector3(aim.x, aim.y, 0.0)
		if aim_v.length_squared() < 0.01:
			aim_v = Vector3(float(facing), 0.0, 0.0)
		var spd := maxf(old_v.length() * 2.1, 24.0)
		bd["team"] = 0
		bd["shooter"] = self
		bd["v"] = aim_v.normalized() * spd
		bd["dmg"] = maxf(float(bd["dmg"]) * 3.0, 4.0)
		bd["col"] = Color("ffe855")
		bd["life"] = 1.6
		bd["age"] = 0.0
		bd["hit"] = []
		_melee_cd = 0.24
		_fire_cd = 0.10
		_shoot_t = 0.24
		main.add_score(slot, 150, bp + Vector3(0, 0.6, 0))
		if main.has_method("add_style"):
			main.add_style(14.0)
		main.play_sfx("hit", bp)
		main.hitstop(0.055)
		main.shake(0.18)
		if main.fx != null:
			if main.fx.has_method("ring"):
				main.fx.ring(bp, 0.25, 2.1, 0.26, Color(1.55, 1.42, 0.55, 0.90))
			main.fx.spark(bp, Color("ffe855"))
			main.fx.confetti(bp, 8)
			main.fx.text(bp + Vector3(0, 1.0, 0), "PARRY!", Color("ffe855"), 1.05)
		_hook("parry", {"pos": bp, "kind": bkind})
		return true
	return false


func _check_buddy_revive() -> void:
	if main == null or bool(main.get("brawl")) or main.players.size() <= 1:
		return
	for q in main.players:
		if q == self or not is_instance_valid(q):
			continue
		if q.alive or q.out or float(q._down_t) <= 0.35:
			continue
		var qp: Vector3 = (q as Node3D).global_position
		if absf(qp.x - global_position.x) <= 2.4 and absf(qp.y - global_position.y) <= 2.8:
			q._down_t = 0.08
			rescues += 1
			main.add_score(slot, 200, global_position + Vector3(0, 2.0, 0))
			if main.has_method("add_style"):
				main.add_style(12.0)
			main.play_sfx("pickup", global_position)
			if main.fx != null:
				if main.fx.has_method("ring"):
					main.fx.ring(global_position + Vector3(0, 1.0, 0), 0.3, 2.0, 0.28, Color(0.55, 1.45, 0.72, 0.85))
				main.fx.confetti(global_position + Vector3(0, 1.2, 0), 12)
				main.fx.text(global_position + Vector3(0, 2.4, 0), "GOTCHA! +200", Color("7dff8a"), 1.05)


func _melee(tgt: Node) -> void:
	_melee_cd = float(W.MELEE["rate"])
	_fire_cd = 0.12
	_shoot_t = 0.25
	var c: Vector2 = (tgt.bs_box() as Rect2).get_center()
	var at := Vector3(c.x, c.y, 0.3)
	var al = tgt.get("alive")
	var mdmg := float(W.MELEE["dmg"]) * float(_mod("dmg", 1.0))
	tgt.bs_hit(mdmg, at, "melee", self)
	if main != null and main.has_method("after_hit"):
		main.after_hit(tgt, al == null or bool(al), self, "melee", mdmg, at, false)
	if main != null:
		if main.has_method("add_style"):
			main.add_style(5.0)
		main.play_sfx("hit", at)
		main.hitstop(0.06)
		main.shake(0.2)
		if main.fx != null:
			main.fx.spark(at, Color(1, 1, 0.6))
			for _mi in 4:
				main.fx.chip(at, Vector3(facing * _rng.randf_range(3.5, 7.5), _rng.randf_range(1.5, 5.5), 0.0), 0.18, 0.35, Color("ffe866"), 14.0)
			main.fx.text(at + Vector3(0, 0.8, 0), "BONK!", Color(1, 0.95, 0.4), 0.9)


func on_kill_streak(at: Vector3) -> void:
	streak += 1
	streak_t = 3.6
	if main == null or main.brawl:
		return
	if streak in [3, 5, 8, 12, 15, 20]:
		main.add_score(slot, streak * 50, at + Vector3(0, 1.1, 0))
		if main.fx != null:
			var label := "%dx STREAK!" % streak
			var col := Color("ffd23f")
			if streak >= 15:
				label = "%dx GODLIKE!!" % streak
				col = Color("ff66ff")
			elif streak >= 12:
				label = "%dx UNSTOPPABLE!" % streak
			elif streak >= 8:
				label = "%dx SLOP LEGEND!" % streak
			elif streak >= 5:
				label = "%dx ON FIRE!" % streak
			main.fx.text(at + Vector3(0, 1.8, 0), label, col, 1.2 if streak >= 15 else 1.05)
			if streak >= 5:
				main.fx.confetti(at + Vector3(0, 1.0, 0), 22 if streak >= 15 else 14)
			if streak >= 15:
				main.fx.spark(at + Vector3(0, 1.2, 0), Color("ffd23f"))


func _shoot() -> void:
	var w: Dictionary = W.get_w(weapon)
	var oc_rate := 1.30 if (overcharge_t > 0.0 and weapon != "pistol") else 1.0
	var oc_dmg := 1.20 if (overcharge_t > 0.0 and weapon != "pistol") else 1.0
	_fire_cd = float(w["rate"]) / maxf(0.1, float(_mod("fire_rate", 1.0)) * oc_rate)
	_shoot_t = 0.22
	shots_fired += 1
	shots += 1
	var mp := muzzle_pos()
	var base := aim.angle()
	var n: int = int(w["count"]) + int(_mod("extra_shots", 0))
	var fan: float = deg_to_rad(float(w["fan"]))
	if n > int(w["count"]) and fan < 0.01:
		fan = deg_to_rad(9.0)
	for i in n:
		var a := base + (float(i) - float(n - 1) * 0.5) * fan + deg_to_rad(_rng.randf_range(-1, 1) * float(w["spread"]))
		var dir := Vector3(cos(a), sin(a), 0)
		var spd: float = float(w["speed"]) * (_rng.randf_range(0.85, 1.15) if weapon == "flame" else 1.0)
		var vel := dir * spd
		if weapon == "flame":
			vel += Vector3(velocity.x * 0.5, 0, 0)
		main.bullets.spawn(mp, vel, String(w["bullet"]), 0, self, float(w["dmg"]) * oc_dmg)
	_hook("shot", {"weapon": weapon, "dir": aim, "pos": mp, "count": n})
	if main.fx != null:
		var low_mag := (weapon != "pistol" and ammo > 0 and ammo <= 5)
		var mcol: Color = Color("ffe866") if oc_rate > 1.0 else (Color("ff7a28") if low_mag else w["color"])
		main.fx.muzzle(mp, Vector3(aim.x, aim.y, 0), mcol)
		if weapon != "flame" and weapon != "laser":
			var ej := Vector3(-facing * _rng.randf_range(2.2, 4.2), _rng.randf_range(3.5, 5.8), _rng.randf_range(-0.5, 0.5))
			var ccol := Color("ff4f4f") if weapon == "spread" else Color("f5cc58")
			main.fx.chip(mp - Vector3(facing * 0.25, 0.05, 0.0), ej, 0.14, 0.52, ccol, 18.0)
	main.play_sfx(String(w["sfx"]), mp)
	if float(w["kick"]) > 0.0:
		main.shake(float(w["kick"]))
	if weapon == "pistol":
		return
	ammo -= 1
	if ammo <= 0:
		weapon = "pistol"
		ammo = -1
		if main.fx != null:
			main.fx.text(global_position + Vector3(0, 2.3, 0), "OUT OF AMMO!", color.lightened(0.35), 0.85)   # the hero's own colour, bigger (QA contrast)


func _throw() -> void:
	bombs -= 1
	_throw_t = 0.3
	var up := 9.0
	var fx := 7.5 * facing
	if aim.y > 0.5:
		up = 13.0
		fx = 4.0 * facing if absf(aim.x) > 0.1 else 1.0 * facing
	elif aim.y < -0.5:
		up = 2.0
	var vel := Vector3(fx + velocity.x * 0.4, up, 0)
	main.bullets.spawn(global_position + Vector3(facing * 0.4, 1.4, 0), vel, "goo", 0, self, float(W.GOO["dmg"]))
	main.play_sfx("jump", global_position)
	_hook("bomb", {"pos": global_position, "vel": vel})


func _edges() -> void:
	if main == null or main.cam == null:
		return
	var r: Rect2 = main.screen_rect()
	var p := global_position
	if p.x < r.position.x - 1.2:
		# stuck far behind: slingshot to the leader (or pop forward if there's no one)
		if not _try_sling():
			respawn_drop()
			invuln = maxf(invuln, 1.0)
		return
	if p.x < r.position.x + 0.45:
		p.x = r.position.x + 0.45
		if velocity.x < 0.0:
			velocity.x = 0.0
		_pin_t += get_physics_process_delta_time()
		if _pin_t >= 0.5 and not (main.cam.get("locked") == true):
			global_position = p
			if _try_sling():
				return
	else:
		_pin_t = 0.0
	if p.x > r.end.x - 0.45:
		p.x = r.end.x - 0.45
		if velocity.x > 0.0:
			velocity.x = 0.0
	global_position = p
	if p.y < r.position.y - 3.0:
		_fell()


func _fell() -> void:
	last_hit_kind = "fell"
	last_hit_by = ""
	if main != null and main.difficulty == "arcade":
		if invuln > 0.0:
			respawn_drop()
		else:
			_down()
		return
	if invuln <= 0.0:
		hp -= 1
		if main != null:
			main.play_sfx("hurt", global_position)
	if hp <= 0:
		_down()
	else:
		var keep_hp := hp
		respawn_drop()
		hp = keep_hp
		invuln = HURT_INVULN


func _touch_damage() -> void:
	if invuln > 0.0:
		return
	var me := bs_box().grow(-0.12)
	for n in get_tree().get_nodes_in_group("bs_enemy"):
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		var td = n.get("touch_dmg")
		if td != null and float(td) <= 0.0:
			continue
		if not n.has_method("bs_box") or not _touch_allowed(n):
			continue
		if (n.bs_box() as Rect2).intersects(me):
			bs_hit(1.0, global_position + Vector3(0, 1, 0), "touch", n)
			return


## Boss rule: touching a boss is a harmless bump. Only a part the boss says is
## harmful RIGHT NOW (a telegraphed attack) may hurt by touch.
func _touch_allowed(n: Node) -> bool:
	if n == null or not is_instance_valid(n):
		return true
	var b = n.get("boss")
	if b is Node and is_instance_valid(b) and (b as Node).has_method("is_harmful"):
		return not bool(b.get("dying")) and bool(b.is_harmful(n))
	if n.has_method("is_harmful") and n.get("parts") is Array:
		return false   # the boss node itself is never a touch hazard
	return true


func _hit_name(n: Node) -> String:
	if n == null or not is_instance_valid(n):
		return ""
	var b = n.get("boss")
	if b is Node and is_instance_valid(b):
		return "%s/%s" % [str(b.get("boss_name")), str(n.get("part_id"))]
	var k = n.get("kind")
	return str(k) if k != null else String(n.name)


func _pick_state() -> void:
	if main != null and main.state == "clear" and on_ground:
		state = "cheer"   # HEROES' MISSION COMPLETE pose
	elif _hurt_t > 0.0:
		state = "hurt"
	elif wall_sliding:
		state = "wallslide"
	elif _wjump_t > 0.0 and not on_ground:
		state = "walljump"
	elif _revive_t > 0.0:
		state = "revive"
	elif medium == "water" and not on_ground:
		state = "swim"
	elif medium == "space" and not on_ground:
		state = "float"
	elif crouching:
		state = "crouch"
	elif _throw_t > 0.0:
		state = "throw"
	elif not on_ground and _bounce_t > 0.0 and velocity.y > 0.0:
		state = "bounce"
	elif not on_ground:
		state = "jump" if velocity.y > 0.0 else "fall"
	elif absf(velocity.x) > 0.6:
		state = "run"
	elif _shoot_t > 0.0:
		state = "shoot"
	else:
		state = "idle"


## Find-my-hero ring: on the floor right under the hero (up to 8 m down), hidden while riding / KO'd.
func _ring_step() -> void:
	if ring == null:
		return
	if not alive or state == "ride" or in_vehicle != null or not is_inside_tree():
		ring.visible = false
		return
	var from := global_position + Vector3(0, 0.4, 0)
	_ring_ray.from = from
	_ring_ray.to = from - Vector3(0, 8.4, 0)
	_ring_ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_ring_ray)
	if hit.is_empty():
		ring.visible = false
		return
	ring.visible = true
	var gy: float = (hit["position"] as Vector3).y
	ring.global_position = Vector3(global_position.x, gy + 0.05, global_position.z)
	var k := clampf(1.0 - (global_position.y - gy) / 10.0, 0.45, 1.0)   # a bit smaller the higher you are
	ring.scale = Vector3(k, 1.0, k)
	var rmat := ring.material_override as ShaderMaterial
	if rmat != null:
		if overcharge_t > 0.0:
			var pulse := 0.5 + 0.5 * sin(anim_t * 16.0)
			var gcol := color.lerp(Color("ffe855"), 0.55 + pulse * 0.4)
			rmat.set_shader_parameter("col", Color(gcol.r, gcol.g, gcol.b, 0.92))
		else:
			rmat.set_shader_parameter("col", Color(color.r, color.g, color.b, 0.8))


## Invuln blink: the hero fades to ~40% on the "off" beats instead of vanishing, so you can
## always find them (4 heroes respawned together used to all disappear on the same frame).
func _set_blink(faded: bool) -> void:
	if faded == _blink_faded or model == null:
		return
	_blink_faded = faded
	for g in model.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).transparency = BLINK_FADE if faded else 0.0


func _pose(delta: float) -> void:
	if tag != null:
		tag.visible = main != null and main.players.size() > 1 and alive and state != "ride"
	_ring_step()
	if model == null:
		return
	var want := (PI * 0.5 - 0.45) if facing > 0 else (-PI * 0.5 + 0.45)
	if state == "ride":
		want = (PI * 0.5 - 0.3) if facing > 0 else (-PI * 0.5 + 0.3)
	_yaw = lerp_angle(_yaw, want, clampf(delta * 18.0, 0.0, 1.0))
	model.rotation = Vector3(0, _yaw, 0)
	if _flip_posed:
		model.position = _flip_pos0
		_flip_posed = false
	if _flip_t > 0.0 and alive and state != "ride" and not on_ground:
		_flip_pos0 = model.position
		_flip_posed = true
		# somersault in the screen plane, turning around the hero's middle
		var p := clampf(1.0 - _flip_t / maxf(_flip_len, 0.01), 0.0, 1.0)
		var roll := -_flip_dir * TAU * (p * p * (3.0 - 2.0 * p))
		var sc := model.scale
		var r := Basis(Vector3(0, 0, 1), roll)
		model.transform.basis = r * Basis(Vector3.UP, _yaw) * Basis.from_scale(sc)
		var pivot := Vector3(0, 0.9 * sc.y, 0)
		model.position = _flip_pos0 + pivot - r * pivot
	model.visible = true
	_set_blink(invuln > 0.0 and alive and int(invuln * 14.0) % 2 == 1)
	if model.has_method("pose"):
		model.pose(state, anim_t, aim)


# ---------------------------------------------------------------- placeholder model

## Capsule hero used until HEROES' bs_heroes.gd exists. Same pose() contract.
class Placeholder extends Node3D:
	const TN = preload("res://scripts/toon.gd")
	var body: Node3D
	var gun: Node3D
	var head: Node3D

	func make(c: Color) -> void:
		body = Node3D.new()
		add_child(body)
		TN.capsule(body, 0.36, 1.25, c, Vector3(0, 0.78, 0))
		head = TN.ball(body, 0.34, Color(1.0, 0.86, 0.72), Vector3(0, 1.5, 0))
		TN.ball(head, 0.08, Color(0.1, 0.07, 0.13), Vector3(0.11, 0.05, 0.3), Vector3.ONE, false)
		TN.ball(head, 0.08, Color(0.1, 0.07, 0.13), Vector3(-0.11, 0.05, 0.3), Vector3.ONE, false)
		TN.box(head, Vector3(0.72, 0.12, 0.72), c.darkened(0.3), Vector3(0, 0.22, 0))
		gun = Node3D.new()
		gun.position = Vector3(0, 1.1, 0)
		body.add_child(gun)
		TN.box(gun, Vector3(0.16, 0.16, 0.7), Color(0.25, 0.25, 0.3), Vector3(0, 0, 0.45))
		TN.ball(gun, 0.1, Color(1.0, 0.86, 0.72), Vector3(0, 0, 0.1))

	func pose(st: String, t: float, aim_v: Vector2) -> void:
		var sq := 1.0
		var bob := 0.0
		match st:
			"run":
				bob = absf(sin(t * 16.0)) * 0.12
				body.rotation.x = 0.15
			"crouch":
				sq = 0.62
				body.rotation.x = 0.0
			"jump", "fall", "bounce":
				body.rotation.x = -0.1
			"tumble":
				body.rotation.x = t * 16.0
			_:
				body.rotation.x = 0.0
				bob = sin(t * 3.0) * 0.02
		body.scale = Vector3(1.0 + (1.0 - sq) * 0.5, sq, 1.0)
		body.position.y = bob
		# aim pitch: local +Z is forward (facing); aim up = rotate around X negative
		gun.rotation.x = -atan2(aim_v.y, absf(aim_v.x) + 0.0001)
