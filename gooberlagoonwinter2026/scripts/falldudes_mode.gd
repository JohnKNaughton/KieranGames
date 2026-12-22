extends Node
## Fall Dudes: everybody in jumbo suits. Takes over Wren, the co-op helpers,
## the camera and the HUD while Wren is past the dock's gate, with one view per
## player (split_views.gd; solo keeps the ordinary full screen).
##
## Hooks (the same ones Pikpik and Monkeysphere use, all guarded by `pik != null`):
##   player.gd      `pik`: drive() replaces her whole movement tick
##   camera_rig.gd  `pik`: cam_overlay() places the finished camera
##   hud.gd         `pik.hides_hud`: the ordinary HUD layer is off
##   coop_helper.gd `pik.helper_ball()`: replaces a helper's whole tick
## Leaving (gate, boat, any script moving or boarding Wren, reload) puts all of
## it back; nothing here is static and nothing outlives this node.

const Map = preload("res://scripts/falldudes_map.gd")
const Snd = preload("res://scripts/falldudes_sfx.gd")
const HudS = preload("res://scripts/falldudes_hud.gd")
const SplitViews = preload("res://scripts/split_views.gd")
const Fx = preload("res://scripts/fx.gd")

const P1_COL := Color("ff7f50")
const BOARD_R := 15.0
const HOLD_T := 1.4                  # s a hand-turned camera is left alone
const CAM_MASK := 1

var isle: Node3D
var active := false
var hides_hud := false
var sv: SplitViews = null
var views: Array:
	get: return sv.views if sv != null else []
var split: int:
	get: return sv.split if sv != null else 0
var hidden_isles: Array:
	get: return sv.hidden_isles if sv != null else []
var _layer: CanvasLayer:
	get: return sv.layer if sv != null else null
var board_ok := false
var idle_t := 0.0
var shown_t := 0.0                   # s since stepping in (the hints show at first)

var _rig = null
var _last_pos := Vector3.ZERO
var _rig_yaw := 0.0
var _mouse_y := 0.0
var _enter_t := 0.0
var _left_t := 0.0
var _sig := ""
var _grab_was := false


## One player's window on the island.
class View extends SplitViews.View:
	var h := Vector3(0, 0, 1)        # heading (island space, flat)
	var pitch := 0.0
	var hold := 0.0
	var focus := Vector3.ZERO
	var dist := 9.5
	var fresh := true
	var eye := Vector3.ZERO          # island space (waking the stages it sees)
	var stage := -2                  # for the stage-name banner
	var banner := ""
	var banner_t := 0.0


static func attach(island: Node3D) -> Node:
	var m: Node = load("res://scripts/falldudes_mode.gd").new()
	m.name = "DudeMode"
	m.isle = island
	island.add_child(m)
	return m


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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


## Inland of the gate, on the island (not the dock)?
func in_land(pos: Vector3) -> bool:
	var q := _local(pos)
	var r := Vector2(q.x, q.z).length()
	if r > Map.LAND_R + 1.0 or q.y > 80.0 or q.y < -1.5:
		return false
	return not (absf(q.x) < 6.0 and q.z < Map.GATE_Z + 1.4)


func _ready_to_enter(p) -> bool:
	if Game.hud == null or Game.hud.title_open or not Game.can_act() or p.whoopsing or p.in_boat:
		return false
	if p.get("pik") != null or not in_land(p.global_position):
		return false
	if p.riding != null:
		if p.riding.has_method("dismount"):
			p.riding.dismount()
			Game.hud.toast("Horses wait by the dock. The suits don't come in horse size.", 3.0)
		return false
	if Game.rig == null or Game.rig.cine_cam.current:
		return false
	return str(p.state) in ["normal", "roll", "glide", "slide", "dive", "pound_land"] and (p.is_on_floor() or p.swimming or _local(p.global_position).y < 4.0)


func enter() -> void:
	if active:
		return
	var p = Game.player
	active = true
	hides_hud = true
	if p.pik == null:
		p.pik = self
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
	Game.clear_buffer()
	Game.hud.set_prompt("")
	p.shape.disabled = true
	p.velocity = Vector3.ZERO
	# a save / Continue from in here puts her on the dock, on foot
	p.last_safe = dock_point()
	p.safe_trail.clear()
	p.safe_trail.append(p.last_safe)
	var q := _local(p.global_position)
	var at := Vector3(q.x, maxf(q.y, Map.ground(q.x, q.z)) + 0.1, q.z)
	var hide: Array = [p.arm_l, p.arm_r, p.leg_l, p.leg_r, p.sword, p.bow_back, p.bow_hand]
	if p.pack != null and is_instance_valid(p.pack) and "model" in p.pack and p.pack.model != null:
		hide.append(p.pack.model)
	var w = isle.add_player("player", p, p.model, p.body_pivot, P1_COL, 1, "Wren", hide, at, p.model.rotation.y)
	p.body_pivot.rotation = Vector3.ZERO
	_place(w)
	_rig = Game.rig
	if _rig != null:
		_rig.pik = self
		_rig_yaw = _rig.yaw
	_sync()
	Snd.play("puff", -4.0)
	idle_t = 0.0
	shown_t = 0.0
	_grab_was = true


func dock_point() -> Vector3:
	return isle.to_global(Vector3(0, Map.DOCK_Y + 0.05, -106.0))


## why: "gate" (walked out to the dock), "board" (into Old Rudder), "moved" (a
## script put Wren somewhere: leave her there), "quiet" (the world is going).
func leave(why := "gate") -> void:
	if not active:
		return
	active = false
	hides_hud = false
	var quiet := why == "quiet"
	var p = Game.player
	var ok: bool = p != null and is_instance_valid(p) and not quiet
	if p != null and is_instance_valid(p) and p.get("pik") == self:
		p.pik = null
	var face := Vector3(0, 0, 1)
	var was: Vector3 = p.global_position if ok else Vector3.ZERO
	# everyone out of their suits (their own models exactly as they were)
	for w in isle.whos.duplicate():
		if w.kind == "player":
			face = w.d.face
			isle.remove_who(w)
		elif w.kind == "helper":
			_drop_helper(w, not quiet)
	if ok:
		p.model.rotation = Vector3(0, atan2(face.x, face.z), 0)
		for n in [p.arm_l, p.arm_r, p.leg_l, p.leg_r]:
			if n != null and is_instance_valid(n):
				n.rotation = Vector3.ZERO
		p.shape.disabled = p.in_boat
		p.velocity = Vector3.ZERO
		p.state = "normal" if str(p.state) != "cutscene" else "cutscene"
		p.air_time = 0.0
		p.stuck_t = 0.0
		if why == "gate" or why == "board":
			p.global_position = isle.to_global(Vector3(clampf(_local(was).x, -2.0, 2.0), Map.DOCK_Y + 0.05, -104.0))
			p.model.rotation.y = PI
			p.last_safe = dock_point()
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
	if ok:
		Fx.light_burst(p.global_position + Vector3(0, 1.0, 0), P1_COL)
		Snd.play("pop", -6.0)
		Game.request_save()


# ====================================================================== who is in

## Suits keep step with who's playing (live join / leave).
func _sync() -> void:
	var want: Array = []
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h.is_inside_tree() and not h.is_queued_for_deletion() and h.mode != "pick":
			want.append(h)
	for w in isle.whos.duplicate():
		if w.kind == "helper" and (not is_instance_valid(w.who) or not w.who in want):
			_drop_helper(w, false)
	for h in want:
		if isle.who_of(h) == null:
			_add_helper(h)
	var sig := ""
	for w in isle.players():
		sig += "%d," % w.num
	if sig != _sig:
		_sig = sig
		_lay_out()


func _add_helper(h) -> void:
	var lead = isle.who_of(Game.player)
	if h.mode == "toss" or h.mode == "boat" or h.mode == "horse":
		h.mode = "play"
	h.state = "normal"
	h.charge = 0.0
	h.velocity = Vector3.ZERO
	h.swimming = false
	if h.held_bomb != null and is_instance_valid(h.held_bomb):
		h.held_bomb.queue_free()
		h.held_bomb = null
	if h.char_node != null and is_instance_valid(h.char_node):
		h.char_node.rotation = Vector3.ZERO
		h.char_node.position = Vector3.ZERO
	h.shape.disabled = true
	var at := Vector3(0, Map.G + 0.2, -92.0)
	var yaw := 0.0
	if in_land(h.global_position) and lead != null and h.global_position.distance_to(Game.player.global_position) < 20.0:
		at = _local(h.global_position) + Vector3(0, 0.2, 0)
	elif lead != null:
		var side := Vector3(lead.d.face.z, 0, -lead.d.face.x)
		at = lead.d.p + side * (1.4 * (1.0 if h.num % 2 == 0 else -1.0)) * (1.0 + (h.num - 2) / 2) + Vector3(0, 0.4, 0)
		yaw = atan2(lead.d.face.x, lead.d.face.z)
	var nm: String = str(h.char_name()) if h.has_method("char_name") else "P%d" % h.num
	var w = isle.add_player("helper", h, h.model, h.char_node, h.col, h.num, nm, [h.sword, h.backpack, h.wing, h.ring, h.tag], at, yaw)
	_place(w)


func _drop_helper(w, near_p1: bool) -> void:
	var h = w.who
	isle.remove_who(w)
	if not is_instance_valid(h) or not h.is_inside_tree():
		return
	h.shape.disabled = false
	h.velocity = Vector3.ZERO
	h.state = "normal"
	h.offscreen_t = 0.0
	h.inp = h.inp.duplicate()
	h.prev = h.inp
	if near_p1:
		h.place_near_p1()


func _place(w) -> void:
	if not is_instance_valid(w.who):
		return
	w.who.global_position = isle.to_global(w.d.p)
	if w.who == Game.player:
		_last_pos = w.who.global_position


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
	shown_t += delta


## player.gd, instead of her whole normal tick.
func drive(p, delta: float) -> void:
	p.sword.visible = false
	p.bow_back.visible = false
	p.bow_hand.visible = false
	p.iframe = maxf(0.0, p.iframe - delta)
	p.invuln = 0.0
	p._update_stamina(delta, false)
	var w = isle.who_of(p)
	if w == null:
		leave("moved")
		return
	var d = w.d
	# only the island moves her (somewhere between last tick's spot and this
	# one's, even after a rescue): anywhere else, a script put her there
	var near := Geometry3D.get_closest_point_to_segment(p.global_position, isle.to_global(d.was), isle.to_global(d.p))
	if p.global_position.distance_to(near) > 1.2 and p.global_position.distance_to(_last_pos) > 1.2:
		leave("moved")               # Whoops!, a warp, a cutscene: somebody moved her
		return
	d.stick = Vector3.ZERO
	var can: bool = Game.can_act() and str(p.state) != "cutscene" and not Game.rig.cine_cam.current
	board_ok = can and _boat_near(d)
	var gh: bool = Input.is_action_pressed("aim") or Input.is_action_pressed("crouch")
	if can:
		var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		d.stick = stick_dir(w, mv)
		var act := {}
		if Game.pressed("jump"):
			d.jump = true
			act["jump"] = true
		d.jump_held = Input.is_action_pressed("jump")
		if Game.pressed("roll"):
			d.dive = true
		if Game.pressed("attack") or Game.pressed("fire"):
			act["attack"] = true
		var item: bool = Game.pressed("item")
		if (gh and not _grab_was) or item:
			act["grab"] = true
		act["grab_held"] = gh or item
		w.act = act
		idle_t = 0.0 if mv.length() > 0.2 else idle_t + delta
		if board_ok and Game.pressed("interact"):
			leave("board")
			Game.boat.interact()
			return
	_grab_was = gh
	p.velocity = Vector3(d.v.x, 0, d.v.z)


func _boat_near(d) -> bool:
	var bo = Game.boat
	if bo == null or not is_instance_valid(bo) or not bool(bo.unlocked) or bo.occupied:
		return false
	var q: Vector3 = _local(bo.global_position) - d.p
	return Vector2(q.x, q.z).length() < BOARD_R and absf(q.y) < 8.0


## The stick as a direction on the ground, seen from that player's camera.
func stick_dir(w, mv: Vector2) -> Vector3:
	if mv.length() < 0.12:
		return Vector3.ZERO
	var v = view_of(w)
	var f: Vector3 = v.h if v != null else w.d.face
	f = Vector3(f.x, 0, f.z).normalized()
	var rt := f.cross(Vector3.UP).normalized()
	return (f * -mv.y + rt * mv.x).limit_length(1.0)


## coop_helper.gd, instead of a helper's whole tick. True = handled.
func helper_ball(h, _delta: float) -> bool:
	if not active or h.mode == "pick":
		return false
	var w = isle.who_of(h)
	if w == null:
		return true                  # joining this very tick: _sync() suits them up
	if h.mode != "play":
		h.mode = "play"
	h.sword.visible = false
	h.backpack.visible = false
	h.wing.visible = false
	h.ring.visible = false
	h.tag.visible = false
	h.model.visible = true
	h.jump_buf = 0.0
	var d = w.d
	d.stick = Vector3.ZERO
	if Game.can_act() and not Game.rig.cine_cam.current:
		d.stick = stick_dir(w, h.inp.get("move", Vector2.ZERO))
		var act := {}
		if h.just("jump"):
			d.jump = true
			act["jump"] = true
		d.jump_held = h.held("jump")
		if h.just("roll"):
			d.dive = true
		if h.just("attack") or h.just("fire"):
			act["attack"] = true
		if h.just("crouch") or h.just("item"):
			act["grab"] = true
		act["grab_held"] = h.held("crouch") or h.held("item")
		w.act = act
	h.velocity = Vector3.ZERO
	return true


## The island has just moved every dude: the people inside go along.
func after_step(_delta: float) -> void:
	if not active:
		return
	for w in isle.players():
		_place(w)
	var w1 = isle.who_of(Game.player)
	if w1 == null:
		return
	var q: Vector3 = w1.d.p
	if q.z < Map.GATE_Z - 0.8 and absf(q.x) < 5.0 and q.y < 6.0 and w1.d.state != "held":
		leave("gate")


func rumble(w, k: float) -> void:
	if not bool(Game.settings.get("rumble", true)):
		return
	if w.kind == "helper":
		if is_instance_valid(w.who) and int(w.who.device) >= 0:
			Input.start_joy_vibration(int(w.who.device), k * 0.5, k, 0.15)
	elif w.kind == "player" and Game.using_pad:
		var dev := -1
		var co = Game.main.get_node_or_null("Coop") if Game.main != null else null
		if co != null and "p1_device" in co:
			dev = int(co.p1_device)
		if dev >= 0:
			Input.start_joy_vibration(dev, k * 0.5, k, 0.15)
		elif co == null or co.helpers.is_empty():
			Game.rumble(k * 0.5, k, 0.15)


## Where the cameras are (island space): stages they can see keep moving.
func cam_eyes() -> Array:
	var out: Array = []
	if not active:
		return out
	for v in views:
		out.append(v.eye)
	return out


# ====================================================================== other hooks

func hint_items() -> Array:
	return [["move", "Run"], ["jump", "Jump"], ["roll", "Dive"], ["attack", "Shove / Swing"], ["aim", "Grab / Throw"]]


func helper_drive(_h, _delta: float) -> void:
	pass


func mouse_reach(dy: float) -> void:
	_mouse_y += dy


## camera_rig.gd, at the end of its own frame.
func cam_overlay(rig, delta: float) -> void:
	if not active or views.is_empty():
		return
	var v = views[0]
	var turn := angle_difference(_rig_yaw, rig.yaw)
	var dy: float = Input.get_axis("cam_up", "cam_down") if Game.lock_count == 0 else 0.0
	_turn(v, turn, -dy * 1.6 * delta - _mouse_y * 0.0025)
	_mouse_y = 0.0
	if Game.pressed("recenter") or Game.pressed("lock_on"):
		v.h = v.target.d.face
		v.pitch = 0.0
		v.hold = 0.0
	_follow(v, delta)
	rig.cam.global_transform = v.xf
	rig.cam.fov = v.fov
	var hw: Vector3 = isle.global_transform.basis * v.h
	rig.yaw = atan2(-hw.x, -hw.z)
	rig._last_yaw = rig.yaw
	_rig_yaw = rig.yaw


func _turn(v, yaw: float, pitch: float) -> void:
	if absf(yaw) > 0.0004 or absf(pitch) > 0.0004:
		v.h = v.h.rotated(Vector3.UP, yaw).normalized()
		v.pitch = clampf(v.pitch + pitch, -0.45, 0.8)
		v.hold = HOLD_T


# ====================================================================== cameras

func view_of(w):
	for v in views:
		if v.target == w:
			return v
	return null


func _follow(v, delta: float) -> void:
	var w = v.target
	if w == null:
		return
	var d = w.d
	var p: Vector3 = d.was.lerp(d.p, Engine.get_physics_interpolation_fraction())
	v.hold = maxf(0.0, v.hold - delta)
	if v.fresh:
		v.fresh = false
		v.h = Vector3(d.face.x, 0, d.face.z).normalized()
		v.focus = p
	# swing round behind somebody running, gently, and never whip round to
	# face them when they run at the camera
	var hv := Vector3(d.v.x, 0, d.v.z)
	if v.hold <= 0.0 and d.state == "run" and hv.length() > 3.0 and d.launched <= 0.0:
		var want := hv.normalized()
		var rate := 1.3 * clampf(hv.length() / 7.0, 0.0, 1.0)
		if want.dot(v.h) < -0.3:
			rate *= 0.15
		v.h = v.h.slerp(want, 1.0 - exp(-rate * delta)).normalized() if v.h.dot(want) > -0.99 else v.h
	v.h = Vector3(v.h.x, 0, v.h.z).normalized()
	if v.focus.distance_to(p) > 30.0:
		v.focus = p
	var fy := 1.0 - exp(-(14.0 if absf(p.y - v.focus.y) > 3.5 else 4.5) * delta)
	var fx := 1.0 - exp(-16.0 * delta)
	v.focus = Vector3(lerpf(v.focus.x, p.x, fx), lerpf(v.focus.y, p.y, fy), lerpf(v.focus.z, p.z, fx))
	var n: int = views.size()
	v.dist = lerpf(v.dist, 9.5 if n <= 2 else 8.4, 1.0 - exp(-3.0 * delta))
	var a: float = 0.36 + v.pitch
	var look: Vector3 = v.focus + v.h * 2.2 + Vector3(0, 1.3, 0)
	var eye: Vector3 = v.focus - v.h * (cos(a) * v.dist) + Vector3(0, sin(a) * v.dist + 1.6, 0)
	# don't look through the tower: pull in in front of whatever is in the way
	var from: Vector3 = v.focus + Vector3(0, 1.4, 0)
	var space := isle.get_world_3d().direct_space_state if isle.is_inside_tree() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(isle.to_global(from), isle.to_global(eye), CAM_MASK)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = isle.to_local(hit["position"])
			var dir := (eye - from).normalized()
			eye = hp - dir * 0.35
			if eye.distance_to(from) < 1.2:
				eye = from - dir * 1.2 + Vector3(0, 0.6, 0)
	eye.y = maxf(eye.y, Map.ground(eye.x, eye.z) + 0.8)
	eye.y = maxf(eye.y, 0.6)
	v.eye = eye
	v.fov = lerpf(v.fov, 72.0 if n <= 2 else 76.0, 1.0 - exp(-4.0 * delta))
	if eye.distance_to(look) < 0.3:
		look = eye + v.h
	v.xf = isle.global_transform * Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP)
	# the stage-name banner, when someone sets foot on a new stage
	v.banner_t = maxf(0.0, v.banner_t - delta)
	var k := -1
	if d.grounded and str(d.area).begins_with("stage:"):
		k = int(str(d.area).substr(6))
	if k >= 0 and k != v.stage:
		v.stage = k
		v.banner = "%d  %s" % [k + 1, str(Map.STAGES[k]["name"])]
		v.banner_t = 2.6
	elif d.grounded and (d.area == "summit"):
		v.stage = 10


# ====================================================================== views

func _lay_out() -> void:
	if not active:
		return
	if _layer == null:
		var hd = HudS.new()
		hd.mode = self
		sv.set_overlay(hd)
	var list: Array = []
	for w in isle.players():
		list.append({"player": w.who, "col": w.col, "target": w, "num": w.num, "name": w.name})
	sv.set_players(list)
	for v in views:
		_follow(v, 0.016)


func _process(delta: float) -> void:
	if not active:
		return
	if get_tree().paused:
		return
	for i in range(1, views.size()):
		var v = views[i]
		var h = v.target.who if v.target != null else null
		if h == null or not is_instance_valid(h):
			continue
		var c := Vector2.ZERO
		if h.sim_on:
			c = h.sim.get("cam", Vector2.ZERO)
		elif h.device >= 0:
			c = Vector2(Input.get_joy_axis(h.device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(h.device, JOY_AXIS_RIGHT_Y))
		if c.length() < 0.2 or Game.lock_count > 0:
			c = Vector2.ZERO
		_turn(v, -c.x * 2.8 * delta, -c.y * 1.6 * delta)
		_follow(v, delta)
	if views.size() > 0 and (_rig == null or not is_instance_valid(_rig) or _rig.get("pik") != self):
		_follow(views[0], delta)
