extends Node
## Monkeysphere Island: everybody in balls. Takes over Wren, the co-op helpers,
## the camera and the HUD while Wren is past the dock's gate, with one view per
## player (solo keeps the ordinary full screen).
##
## Hooks (the same ones Pikpik Island uses, all guarded by `pik != null`):
##   player.gd      `pik`: drive() replaces her whole movement tick
##   camera_rig.gd  `pik`: cam_overlay() places the finished camera
##   hud.gd         `pik.hides_hud`: the ordinary HUD layer is off
##   coop_helper.gd `pik.helper_ball()`: replaces a helper's whole tick
##   side_followers.gd  meta "ms_ball" on a monkey: it's rolling, leave it be
## Leaving (gate, boat, any script moving or boarding Wren, reload) puts all of
## it back; nothing here is static and nothing outlives this node.

const Ball = preload("res://scripts/monkeysphere_ball.gd")
const Map = preload("res://scripts/monkeysphere_map.gd")
const Snd = preload("res://scripts/monkeysphere_sfx.gd")
const HudS = preload("res://scripts/monkeysphere_hud.gd")
const SplitViews = preload("res://scripts/split_views.gd")
const Fx = preload("res://scripts/fx.gd")
const Roster = preload("res://scripts/coop_roster.gd")
const MonkeyIsle = preload("res://scripts/monkey_island.gd")

const P1_COL := Color("ffe08a")
const BOARD_R := 15.0
const HOLD_T := 1.2                  # s a hand-turned camera is left alone

var isle: Node3D
var active := false
var hides_hud := false
var sv: SplitViews = null            # the split screen
var views: Array:                    # View, in player order
	get: return sv.views if sv != null else []
var split: int:                      # how many SubViewports are up (0 = the ordinary screen)
	get: return sv.split if sv != null else 0
var hidden_isles: Array:             # far islands switched off for the small views
	get: return sv.hidden_isles if sv != null else []
var _layer: CanvasLayer:
	get: return sv.layer if sv != null else null
var board_ok := false

var _rig = null
var _last_pos := Vector3.ZERO
var _model_xf := Transform3D.IDENTITY
var _helper_xf := {}                 # helper -> its model's transform before
var _rig_yaw := 0.0
var _mouse_y := 0.0
var _enter_t := 0.0
var _left_t := 0.0
var _sig := ""
var _last_hud_best := 0
var idle_t := 0.0
var _sprint_was := true


## One player's window on the island.
class View extends SplitViews.View:
	var r:                           # the Roller
		get: return target
	var h := Vector3(0, 0, 1)        # heading
	var v := Vector3.UP
	var pitch := 0.0
	var hold := 0.0
	var focus := Vector3.ZERO
	var dist := 8.0
	var fresh := true


static func attach(island: Node3D) -> Node:
	var m: Node = load("res://scripts/monkeysphere_mode.gd").new()
	m.name = "BallMode"
	m.isle = island
	island.add_child(m)
	return m


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # the views stay up behind the pause menu
	sv = SplitViews.new()
	sv.name = "Split"
	sv.home = isle
	sv.make_view = func(): return View.new()
	add_child(sv)


func _exit_tree() -> void:
	leave("quiet")


# ====================================================================== in and out

func _local(p: Vector3) -> Vector3:
	return isle.to_local(p)


## Inland of the gate, standing on the island (not the dock)?
func in_ball_land(pos: Vector3) -> bool:
	var q := _local(pos)
	var r := Vector2(q.x, q.z).length()
	if r > 99.0 or q.y > 80.0 or q.y < -1.5:
		return false
	return not (absf(q.x) < 6.0 and q.z < Map.GATE_Z + 1.4)


func _ready_to_enter(p) -> bool:
	if Game.hud == null or Game.hud.title_open or not Game.can_act() or p.whoopsing or p.in_boat:
		return false
	if p.get("pik") != null or not in_ball_land(p.global_position):
		return false
	if p.riding != null:
		if p.riding.has_method("dismount"):
			p.riding.dismount()
			Game.hud.toast("Horses wait by the dock. They don't fit in a ball. We checked.", 3.0)
		return false
	if Game.rig == null or Game.rig.cine_cam.current:
		return false
	return str(p.state) in ["normal", "roll", "glide", "slide", "dive", "pound_land"] and (p.is_on_floor() or p.swimming or _local(p.global_position).y < 12.0)


func enter() -> void:
	if active:
		return
	var p = Game.player
	active = true
	hides_hud = true
	if p.pik == null:
		p.pik = self
	# --- put away whatever she was doing
	if str(p.state) == "glide" and p.glider != null and is_instance_valid(p.glider) and p.glider.has_method("stow"):
		p.glider.stow()
	p.state = "normal"
	p.aiming = false
	p.telescope = false
	p.lock_target = null
	p.lock_candidate = null
	p.charge_t = 0.0
	p.charge_ready = false
	p.air_move = ""
	p.jump_chain = 0
	p.chain_window = 0.0
	p.crouching = false
	p.swimming = false
	p.swim_crawl = false
	p.is_climbing = false
	for b in get_tree().get_nodes_in_group("held_bomb"):
		b.queue_free()
		Game.add_bombs(1)
	if p.pack != null and is_instance_valid(p.pack) and "model" in p.pack and p.pack.model != null:
		p.pack.worn = false
		p.pack.model.visible = false
	Game.clear_buffer()
	Game.hud.set_prompt("")
	_model_xf = p.model.transform
	p.shape.disabled = true
	p.velocity = Vector3.ZERO
	# a save / Continue from in here puts her on the dock, on foot
	p.last_safe = dock_point()
	p.safe_trail.clear()
	p.safe_trail.append(p.last_safe)
	var q := _local(p.global_position)
	var at := Vector3(q.x, 0, q.z).limit_length(Map.RAIL_R - Ball.R - 0.6)
	at = _clear_spot(at)
	var yaw := rad_to_deg(p.model.rotation.y)
	if absf(q.x) < 8.0 and q.z < -88.0:
		yaw = 0.0
	var r = isle.add_roller("player", p, p.model, P1_COL, at, yaw, 1)
	r.ball.cp = _nearest_cp(at)
	_place_body(p, r)
	_rig = Game.rig
	if _rig != null:
		_rig.pik = self
		_rig_yaw = _rig.yaw
	_sync()
	_pop(p.global_position, P1_COL)
	Snd.play("roll_in", -5.0)
	idle_t = 0.0
	_sprint_was = true


func dock_point() -> Vector3:
	return isle.to_global(Vector3(0, 1.42, -107.0))


## A ball-sized spot on the ground at (x, z), clear of posts.
func _clear_spot(at: Vector3) -> Vector3:
	for po in isle.map.posts_near(at):
		var f: Vector3 = po["p"]
		var d := Vector3(at.x - f.x, 0, at.z - f.z)
		var rr: float = float(po["r"]) + Ball.R + 0.1
		if d.length() < rr and f.y < 10.0:
			at = Vector3(f.x, 0, f.z) + (d.normalized() if d.length() > 0.05 else Vector3(0, 0, -1)) * rr
	return Vector3(at.x, Map.ground(at.x, at.z) + Ball.R + 0.1, at.z)


func _nearest_cp(at: Vector3) -> int:
	var best := 0
	var bd := 1e9
	for i in isle.map.checkpoints.size():
		var d: float = at.distance_squared_to(isle.map.checkpoints[i]["p"])
		if d < bd:
			bd = d
			best = i
	return best


func _pop(world: Vector3, col: Color) -> void:
	Fx.light_burst(world + Vector3(0, 1.0, 0), col)


## why: "gate" (on foot to the dock), "board" (into Old Rudder), "moved" (a
## script put Wren somewhere: leave her there), "quiet" (the world is going).
func leave(why := "gate") -> void:
	if not active:
		return
	active = false
	hides_hud = false
	var quiet := why == "quiet"
	_bank_best()
	var p = Game.player
	var ok: bool = p != null and is_instance_valid(p)
	var r1 = isle.roller_of(p) if ok else null
	if quiet:
		ok = false                   # the world is going away: only undo what isn't part of it
		if p != null and is_instance_valid(p) and p.get("pik") == self:
			p.pik = null
	var was: Vector3 = p.global_position if ok else Vector3.ZERO
	if ok and p.get("pik") == self:
		p.pik = null
	if ok:
		p.model.transform = _model_xf
		p.model.rotation = Vector3(0, atan2(r1.ball.face.x, r1.ball.face.z) if r1 != null else _model_xf.basis.get_euler().y, 0)
		p.model.scale = Vector3.ONE
		p.model.position = Vector3.ZERO
		for n in [p.arm_l, p.arm_r, p.leg_l, p.leg_r]:
			if n != null and is_instance_valid(n):
				n.rotation = Vector3.ZERO
		p.shape.disabled = p.in_boat
		p.velocity = Vector3.ZERO
		p.state = "normal" if str(p.state) != "cutscene" else "cutscene"
		p.air_time = 0.0
		p.stuck_t = 0.0
		if why == "gate" or why == "board":
			p.global_position = isle.to_global(Vector3(clampf(_local(was).x, -2.0, 2.0), 1.45, -104.0))
			p.model.rotation.y = PI
			p.last_safe = dock_point()
	# --- helpers step out beside her
	for r in isle.rollers.duplicate():
		if quiet:
			isle.remove_roller(r)
		elif r.kind == "helper":
			_drop_helper(r, true)
		elif r.kind == "follower":
			_drop_follower(r, ok)
		elif r.kind == "player":
			isle.remove_roller(r)
	_helper_xf.clear()
	if sv != null and is_instance_valid(sv):
		sv.close()
	_sig = ""
	if _rig != null and is_instance_valid(_rig):
		if _rig.get("pik") == self:
			_rig.pik = null
		_rig.cam.basis = Basis.IDENTITY
		_rig.recenter_t = 0.0
		if not quiet:
			_rig.snap()
	_rig = null
	Game.clear_buffer()
	_enter_t = 0.0
	_left_t = 0.5
	if not quiet and ok:
		_pop(p.global_position, P1_COL)
		Snd.play("pop_out", -5.0)
		Game.request_save()


func _bank_best() -> void:
	var best := int(Game.flags.get("ms_best", 0))
	for r in isle.players():
		best = maxi(best, r.bananas)
	if best > int(Game.flags.get("ms_best", 0)):
		Game.flags["ms_best"] = best


# ====================================================================== who is in

## Rollers keep step with who's playing (live join / leave) and who follows.
func _sync() -> void:
	var p = Game.player
	var want: Array = []
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h.is_inside_tree() and not h.is_queued_for_deletion() and h.mode != "pick":
			want.append(h)
	for r in isle.rollers.duplicate():
		if r.kind == "helper" and (not is_instance_valid(r.who) or not r.who in want):
			_bank_best()
			isle.remove_roller(r)
	for h in want:
		if isle.roller_of(h) == null:
			_add_helper(h)
	var fol: Array = []
	var sf = Game.main.get_node_or_null("SideContent/MonkeyFollowers") if Game.main != null else null
	if sf != null:
		fol = sf.followers
	for r in isle.rollers.duplicate():
		if r.kind == "follower" and (not is_instance_valid(r.who) or not r.who in fol):
			_drop_follower(r, is_instance_valid(r.who), false)
	for m in fol:
		if is_instance_valid(m) and isle.roller_of(m) == null:
			var at := _beside(isle.roller_of(p), fol.find(m) + 8)
			m.set_meta("ms_ball", true)
			m.anim_t = -1.0
			m.model.transform = Transform3D.IDENTITY
			var r = isle.add_roller("follower", m, m, MonkeyIsle.HATS[m.idx % MonkeyIsle.HATS.size()], at, 0.0)
			r.ai = {"goal": at, "t": 0.0}
	var sig := ""
	for r in isle.players():
		sig += "%d," % r.ball.num
	if sig != _sig:
		_sig = sig
		_lay_out()


func _add_helper(h) -> void:
	var lead = isle.roller_of(Game.player)
	if h.mode == "toss" or h.mode == "boat" or h.mode == "horse":
		h.mode = "play"
	h.state = "normal"
	h.charge = 0.0
	h.velocity = Vector3.ZERO
	h.swimming = false
	if h.held_bomb != null and is_instance_valid(h.held_bomb):
		h.held_bomb.queue_free()
		h.held_bomb = null
	if h.wing != null:
		h.wing.visible = false
	if h.char_node != null and is_instance_valid(h.char_node):
		h.char_node.rotation = Vector3.ZERO
		h.char_node.position = Vector3.ZERO
	_helper_xf[h] = h.model.transform
	h.shape.disabled = true
	var at := _beside(lead, h.num)
	# right next to Wren's landing spot, or where they already stand
	if in_ball_land(h.global_position) and h.global_position.distance_to(Game.player.global_position) < 20.0:
		var q := _local(h.global_position)
		at = _clear_spot(Vector3(q.x, 0, q.z).limit_length(Map.RAIL_R - Ball.R - 0.6))
	var r = isle.add_roller("helper", h, h.model, h.col, at, rad_to_deg(atan2(lead.ball.face.x, lead.ball.face.z)) if lead != null else 0.0, h.num)
	r.ball.cp = lead.ball.cp if lead != null else 0
	_place_body(h, r)
	_pop(h.global_position, h.col)


## A spot next to P1's ball (on the same road, if she's on one).
func _beside(lead, k: int) -> Vector3:
	if lead == null:
		return _clear_spot(Vector3(0, 0, -90))
	var b = lead.ball
	var a := k * 2.4
	var rad := 2.6 + 0.35 * k
	if b.state == "free" and b.p.y < 12.0:
		return _clear_spot((Vector3(b.p.x + cos(a) * rad, 0, b.p.z + sin(a) * rad)).limit_length(Map.RAIL_R - Ball.R - 0.6))
	var c: Vector3 = isle.map.checkpoints[b.cp]["p"]
	return c + Vector3(cos(a), 0, sin(a)) * minf(rad, 3.5) + Vector3(0, Ball.R + 0.6, 0)


func _drop_helper(r, near_p1: bool) -> void:
	var h = r.who
	isle.remove_roller(r)
	if not is_instance_valid(h) or not h.is_inside_tree():
		return
	h.model.transform = _helper_xf.get(h, Transform3D.IDENTITY)
	h.model.position = Vector3.ZERO
	h.shape.disabled = false
	h.velocity = Vector3.ZERO
	h.state = "normal"
	h.tag.visible = true
	h.ring.visible = true
	h.offscreen_t = 0.0
	h.inp = h.inp.duplicate()
	h.prev = h.inp
	if near_p1:
		h.place_near_p1()


func _drop_follower(r, ok: bool, home := true) -> void:
	var m = r.who
	isle.remove_roller(r)
	if not ok or not is_instance_valid(m):
		return
	if m.has_meta("ms_ball"):
		m.remove_meta("ms_ball")
	var at: Vector3 = m.global_position
	m.global_basis = Basis.IDENTITY
	m.global_position = at
	m.model.transform = Transform3D.IDENTITY
	if home and m.following:
		m.global_position = Game.player.global_position + Vector3(0, 0, 1.5)


func _place_body(n, r) -> void:
	n.global_position = isle.to_global(r.ball.p) - Vector3(0, Ball.R - 0.1, 0)
	if n == Game.player:
		_last_pos = n.global_position


# ====================================================================== driving

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var p = Game.player
	if p == null or not is_instance_valid(p):
		if active:
			leave("quiet")
		return
	_left_t = maxf(0.0, _left_t - delta)
	if not active:
		_enter_t = _enter_t + delta if _left_t <= 0.0 and isle.awake and _ready_to_enter(p) else 0.0
		if _enter_t > 0.08:
			enter()
		return
	if p.in_boat or p.riding != null or p.get("pik") != self:
		leave("moved")
		return
	_sync()


## player.gd, instead of her whole normal tick.
func drive(p, delta: float) -> void:
	p.sword.visible = false
	p.bow_back.visible = false
	p.bow_hand.visible = false
	p.iframe = maxf(0.0, p.iframe - delta)
	p.invuln = 0.0
	p._update_stamina(delta, false)
	var r = isle.roller_of(p)
	if r == null:
		leave("moved")
		return
	if p.global_position.distance_to(_last_pos) > 1.0:
		leave("moved")               # Whoops!, a warp, a cutscene: somebody moved her
		return
	var b = r.ball
	b.stick = Vector3.ZERO
	b.brake = false
	var can: bool = Game.can_act() and str(p.state) != "cutscene" and not Game.rig.cine_cam.current
	board_ok = can and _boat_near(b)
	if can:
		var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		b.stick = stick_dir(r, mv)
		if Game.pressed("jump"):
			b.hop = true
		var spr := Input.is_action_pressed("sprint")      # (not one of Game's buffered buttons)
		if (spr and not _sprint_was) or Game.pressed("attack") or Game.pressed("fire"):
			b.boost = true
		_sprint_was = spr
		b.brake = Input.is_action_pressed("roll") or Input.is_action_pressed("aim")
		Game.pressed("roll")
		idle_t = 0.0 if mv.length() > 0.2 else idle_t + delta
		if board_ok and Game.pressed("interact"):
			leave("board")
			Game.boat.interact()
			return
	_pose(p, r, delta)


func _boat_near(b) -> bool:
	var bo = Game.boat
	if bo == null or not is_instance_valid(bo) or not bool(bo.unlocked) or bo.occupied:
		return false
	var d: Vector3 = _local(bo.global_position) - b.p
	return Vector2(d.x, d.z).length() < BOARD_R and absf(d.y) < 8.0


## The stick as a direction in the world, seen from that player's camera.
func stick_dir(r, mv: Vector2) -> Vector3:
	if mv.length() < 0.12:
		return Vector3.ZERO
	var w = view_of(r)
	var h: Vector3 = w.h if w != null else r.ball.face
	var up: Vector3 = r.ball.up if r.ball.grip else Vector3.UP
	var f := h - up * h.dot(up)
	if f.length() < 0.1:
		f = r.ball.face - up * r.ball.face.dot(up)
	f = f.normalized()
	var rt := f.cross(up).normalized()
	return (f * -mv.y + rt * mv.x).limit_length(1.0)


func _pose(p, r, delta: float) -> void:
	# little legs going like mad
	var b = r.ball
	var sp: float = minf(b.speed(), 20.0)
	var k := clampf(sp / 7.0, 0.0, 1.0)
	var sw: float = sin(r.run_t) * k
	p.body_pivot.rotation = Vector3(0.08 + sp * 0.008, 0, 0)
	p.body_pivot.position.y = 0.85
	if b.state == "track" or b.grounded:
		p.leg_l.rotation = Vector3(sw * 1.1, 0, 0)
		p.leg_r.rotation = Vector3(-sw * 1.1, 0, 0)
		p.arm_l.rotation = Vector3(-sw * 0.9, 0, -0.12)
		p.arm_r.rotation = Vector3(sw * 0.9, 0, 0.12)
	else:
		var fl := sin(r.run_t * 2.0) * 0.3
		p.leg_l.rotation = Vector3(-0.35 + fl, 0, 0)
		p.leg_r.rotation = Vector3(-0.35 - fl, 0, 0)
		p.arm_l.rotation = Vector3(-2.5 + fl, 0, -0.4)
		p.arm_r.rotation = Vector3(-2.5 - fl, 0, 0.4)
	p.velocity = Vector3(b.v.x, 0, b.v.z).limit_length(8.0)
	p.anim_t += delta * 0.0


## coop_helper.gd, instead of a helper's whole tick. True = handled.
func helper_ball(h, _delta: float) -> bool:
	if not active or h.mode == "pick":
		return false
	var r = isle.roller_of(h)
	if r == null:
		return true                  # joining this very tick: _sync() makes the ball
	if h.mode != "play":
		h.mode = "play"
	h.sword.visible = false
	h.backpack.visible = false
	h.wing.visible = false
	h.ring.visible = false
	h.tag.visible = false
	h.model.visible = true
	h.jump_buf = 0.0
	var b = r.ball
	b.stick = Vector3.ZERO
	b.brake = false
	if Game.can_act() and not Game.rig.cine_cam.current:
		b.stick = stick_dir(r, h.inp.get("move", Vector2.ZERO))
		if h.just("jump"):
			b.hop = true
		if h.just("attack") or h.just("sprint") or h.just("fire"):
			b.boost = true
		b.brake = h.held("roll") or h.held("crouch")
	h.velocity = Vector3.ZERO
	return true


## The island has just moved every ball: the people inside go along.
func after_balls(_delta: float) -> void:
	if not active:
		return
	var p = Game.player
	for r in isle.players():
		if is_instance_valid(r.who):
			_place_body(r.who, r)
	var r1 = isle.roller_of(p)
	if r1 == null:
		return
	var q: Vector3 = r1.ball.p
	if q.z < Map.GATE_Z - 0.8 and absf(q.x) < 5.0 and q.y < 9.0 and r1.ball.state == "free":
		leave("gate")


func got_bananas(r) -> void:
	if r.bananas >= 25 and not Game.flag("ms_rolled"):
		Game.set_flag("ms_rolled")


func rumble(r, k: float) -> void:
	if not bool(Game.settings.get("rumble", true)):
		return
	if r.kind == "helper":
		if int(r.who.device) >= 0:
			Input.start_joy_vibration(int(r.who.device), k * 0.5, k, 0.15)
	elif Game.using_pad:
		var dev := -1
		var co = Game.main.get_node_or_null("Coop") if Game.main != null else null
		if co != null and "p1_device" in co:
			dev = int(co.p1_device)
		if dev >= 0:
			Input.start_joy_vibration(dev, k * 0.5, k, 0.15)
		elif co == null or co.helpers.is_empty():
			Game.rumble(k * 0.5, k, 0.15)


# ====================================================================== other hooks

func hint_items() -> Array:
	return [["move", "Roll"], ["jump", "Hop"], ["sprint", "Boost"], ["roll", "Brake"]]


func helper_drive(_h, _delta: float) -> void:
	pass


func mouse_reach(dy: float) -> void:
	_mouse_y += dy


## camera_rig.gd, at the end of its own frame.
func cam_overlay(rig, delta: float) -> void:
	if not active or views.is_empty():
		return
	var w = views[0]
	var turn := angle_difference(_rig_yaw, rig.yaw)
	var dy: float = Input.get_axis("cam_up", "cam_down") if Game.lock_count == 0 else 0.0
	_turn(w, turn, -dy * 1.6 * delta - _mouse_y * 0.0025)
	_mouse_y = 0.0
	_follow(w, delta)
	rig.cam.global_transform = w.xf
	rig.cam.fov = w.fov
	rig.yaw = atan2(-w.h.x, -w.h.z)
	rig._last_yaw = rig.yaw
	_rig_yaw = rig.yaw


func _turn(w, yaw: float, pitch: float) -> void:
	if absf(yaw) > 0.0004 or absf(pitch) > 0.0004:
		w.h = w.h.rotated(w.v, yaw).normalized()
		w.pitch = clampf(w.pitch + pitch, -0.5, 0.75)
		w.hold = HOLD_T


# ====================================================================== cameras

func view_of(r):
	for w in views:
		if w.r == r:
			return w
	return null


func _follow(w, delta: float) -> void:
	var b = w.r.ball
	var p: Vector3 = w.r.smooth(Engine.get_physics_interpolation_fraction())
	var want: Vector3 = w.h
	var rate := 0.0
	var up := Vector3.UP
	var sp: float = b.speed()
	w.hold = maxf(0.0, w.hold - delta)
	match b.state:
		"track":
			want = b.rib.ft if b.rib != null else w.h
			if b.rib != null:
				b.rib.at(b.s)
				want = b.rib.ft * (1.0 if b.vs >= 0.0 else -1.0)
			rate = 4.0 * clampf(absf(b.vs) / 8.0, 0.0, 1.0)
			if b.grip:
				rate = 12.0
				up = b.up
			else:
				up = Vector3.UP.lerp(b.up, 0.35).normalized()
		"fly", "bubble", "hold":
			want = Vector3(sin(b.fly_yaw), 0, cos(b.fly_yaw))
			rate = 3.0 if b.state != "hold" else 5.0
		_:
			var hv := Vector3(b.v.x, 0, b.v.z)
			if hv.length() > 2.5:
				want = hv.normalized()
				rate = 1.9 * clampf(hv.length() / 12.0, 0.0, 1.0)
				# rolling at the camera: let it back off, don't whip round
				if want.dot(w.h) < -0.5:
					rate *= 0.35
	if w.hold > 0.0 and not b.grip:
		rate = 0.0
	if w.fresh:
		w.fresh = false
		w.h = b.face
		w.v = Vector3.UP
		want = w.h
		w.focus = p
	var vr := 9.0 if b.grip else 4.5
	w.v = _toward(w.v, up, 1.0 - exp(-vr * delta))
	if rate > 0.0:
		w.h = _toward(w.h, want, 1.0 - exp(-rate * delta))
	var f: Vector3 = w.h - w.v * w.h.dot(w.v)
	if f.length() < 0.05:
		f = b.face - w.v * b.face.dot(w.v)
	if f.length() < 0.05:
		f = w.v.cross(Vector3.RIGHT)
	f = f.normalized()
	w.h = f
	if b.state == "track" and not b.grip and absf(w.pitch) > 0.0 and w.hold <= 0.0:
		w.pitch = lerpf(w.pitch, 0.0, 1.0 - exp(-1.2 * delta))
	if w.focus.distance_to(p) > 40.0:
		w.focus = p
	w.focus = w.focus.lerp(p, 1.0 - exp(-22.0 * delta))
	var cosy := 1.0 if split <= 2 else 0.9
	w.dist = lerpf(w.dist, (7.6 + minf(sp, 30.0) * 0.11) * cosy, 1.0 - exp(-3.0 * delta))
	w.fov = lerpf(w.fov, 68.0 + clampf(sp - 10.0, 0.0, 20.0) * 0.6, 1.0 - exp(-4.0 * delta))
	var a: float = 0.34 + w.pitch
	# slopes: look down the hill, not into it
	if not b.grip and b.state == "track" and b.rib != null:
		a += clampf(-want.y, -0.35, 0.5) * 0.6
	var eye: Vector3 = w.focus - f * (cos(a) * w.dist) + w.v * (sin(a) * w.dist + 0.7)
	if not b.grip:
		if eye.y < 14.0 and Vector2(eye.x, eye.z).length() < 125.0:
			eye.y = maxf(eye.y, Map.ground(eye.x, eye.z) + 0.9)
		eye.y = maxf(eye.y, 0.9)
		# stay outside the tower
		var o := Vector2(eye.x, eye.z)
		if eye.y < Map.SUMMIT_Y - 0.5 and o.length() < Map.TOWER_R + 0.8 and o.length() > 0.1:
			o = o.normalized() * (Map.TOWER_R + 0.8)
			eye.x = o.x
			eye.z = o.y
	var look: Vector3 = w.focus + f * 3.2 + w.v * 1.0
	if eye.distance_to(look) < 0.3:
		look = eye + f
	var upv: Vector3 = w.v if absf((look - eye).normalized().dot(w.v)) < 0.98 else f
	w.xf = isle.global_transform * Transform3D(Basis.IDENTITY, eye).looking_at(look, upv)


static func _toward(a: Vector3, b: Vector3, k: float) -> Vector3:
	var v := a.lerp(b, k)
	if v.length() < 0.15:
		v = a + a.cross(Vector3(0.31, 0.83, 0.47)).normalized() * 0.4
	return v.normalized()


# ====================================================================== views

func _lay_out() -> void:
	if not active:
		return
	if _layer == null:
		var hd = HudS.new()
		hd.mode = self
		sv.set_overlay(hd)
	var list: Array = []
	for r in isle.players():
		list.append({"player": r.who, "col": r.col, "target": r, "num": r.ball.num,
			"name": "Wren" if r.kind == "player" else str(r.who.char_name())})
	sv.set_players(list)
	for w in views:
		_follow(w, 0.016)


func _process(delta: float) -> void:
	if not active:
		return
	var paused := get_tree().paused
	if not paused:
		for i in range(1, views.size()):
			var w = views[i]
			if not is_instance_valid(w.r.who):
				continue
			var c: Vector2 = Vector2.ZERO
			var h = w.r.who
			if h.sim_on:
				c = h.sim.get("cam", Vector2.ZERO)
			elif h.device >= 0:
				c = Vector2(Input.get_joy_axis(h.device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(h.device, JOY_AXIS_RIGHT_Y))
			if c.length() < 0.2 or Game.lock_count > 0:
				c = Vector2.ZERO
			_turn(w, -c.x * 2.8 * delta, -c.y * 1.6 * delta)
			_follow(w, delta)
