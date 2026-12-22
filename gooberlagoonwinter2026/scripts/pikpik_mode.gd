extends Node3D
## Pikpik Island: the island's own camera, controls, cursors, HUD and captains
## (CORE, agent P). Only while Wren is on the island's land.
##
## The island, once its terrain, gates, pods and tasks exist:
##     mode = preload("res://scripts/pikpik_mode.gd").attach(self)   # mode.squad
## The mode watches Wren and island.on_land() itself: nothing else to call.
##
## How the rest of the game hooks in (all guarded by `pik != null`):
##   player.gd      `pik`: drive() replaces her whole movement tick
##   camera_rig.gd  `pik`: yaw only, then cam_overlay() lifts the view
##   hud.gd         no item wheel / slot / tips; hint_items()
##   coop_helper.gd helper_drive() eats the pad buttons, leaves the stick
## Leaving clears all of them; nothing of the normal game's state is touched.

signal entered
signal left

const Squad = preload("res://scripts/pikpik_squad.gd")
const Models = preload("res://scripts/pikpik_models.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")

const WALK := 7.0
const ENTER_T := 0.15                # on land this long before the mode starts
const LEAVE_T := 0.12
const CAM_IN := 1.3
const CAM_OUT := 0.9
const CAM_PITCH := -0.98             # about 56 degrees
const CAM_PITCH_HIGH := -1.25        # something tall is in the way
const ZOOMS := [17.0, 22.0, 28.0]
const CAM_FOV := 52.0
const REACH_MIN := 2.0
const REACH_MAX := 9.0
const THROW_EVERY := 0.17
const WHISTLE_GROW := 0.85           # s to full size
const WHISTLE_R0 := 2.6
const WHISTLE_R1 := 9.0
const WHISTLE_MAX := 1.6             # s: then it's out of breath
const SNAP_R := 1.7
const P1_COL := Color("ffe08a")

var island: Node3D = null
var squad: Node3D = null
var active := false
var zoom := 1                        # index into ZOOMS
var p1 = null                        # Wren's Captain while active
var cam_k := 0.0                     # 0 = the normal camera, 1 = all the way up

var _on_t := 0.0
var _cam_focus := Vector3.ZERO
var _cam_len := 22.0
var _cam_pitch := CAM_PITCH
var _cam_block := 0
var _card_t := -1000.0
var _reach_in := 0.0                 # mouse / right stick pushes the cursor in and out
var _hud: Control = null
var _looks := {}                     # Captain -> cursor nodes
var _whistle_snd: AudioStreamPlayer
var _cue: Node3D = null
var _spots: Array = []
var _rig = null
var _warm := true
var _nobody_t := -10.0


static func attach(isle: Node3D) -> Node3D:
	var m: Node3D = load("res://scripts/pikpik_mode.gd").new()
	m.name = "PikMode"
	m.island = isle
	m.squad = Squad.new()
	m.squad.name = "Squad"
	m.squad.island = isle
	m.squad.mode = m
	isle.add_child(m)
	m.add_child(m.squad)
	return m


func _ready() -> void:
	_whistle_snd = AudioStreamPlayer.new()
	_whistle_snd.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_whistle_snd.volume_db = -9.0
	add_child(_whistle_snd)
	_cue = SproutCue.new()
	_cue.mode = self
	add_child(_cue)
	for ty in Models.TYPES:
		var s := PodSpot.new()
		s.mode = self
		s.type = ty
		add_child(s)
		_spots.append(s)


func _exit_tree() -> void:
	if active:
		leave(true)
	if _rig != null and is_instance_valid(_rig) and _rig.get("pik") == self:
		_rig.pik = null
	_rig = null
	cam_k = 0.0


## A Pod has been unlocked (after island.unlocked[type] = true).
func pod_unlocked(type: String) -> void:
	var pod = island.pods.get(type)
	if pod != null and is_instance_valid(pod):
		Fx.light_burst((pod as Node3D).global_position + Vector3(0, 3.0, 0), Models.COLORS[type])
	Models.play("cheer", -3.0, 0.02)


# ------------------------------------------------------------------ in and out

func _physics_process(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		if active:
			leave()
		return
	if _warm and squad.awake():
		_warm = Models.warm_sound()      # one little sound per tick, well before landing
	var here: bool = _on_island(p)
	if not active:
		_on_t = _on_t + delta if here and _ready_to_enter(p) else 0.0
		if _on_t >= ENTER_T:
			enter()
		return
	if p.in_boat or p.riding != null or _far(p):
		leave()
		return
	_on_t = _on_t + delta if not here else 0.0
	if _on_t >= LEAVE_T:
		leave()
		return
	_captains_tick(delta)


func _on_island(p) -> bool:
	if p.in_boat or _far(p):
		return false
	return bool(island.on_land(p.global_position))


func _far(p) -> bool:
	return Vector2(p.global_position.x - island.global_position.x, p.global_position.z - island.global_position.z).length() > 150.0 or p.global_position.y > island.global_position.y + 60.0


func _ready_to_enter(p) -> bool:
	if Game.hud == null or Game.hud.title_open or Game.lock_count > 0 or p.whoopsing:
		return false
	if p.riding != null:
		# horses wait at the dock
		if p.riding.has_method("dismount") and Game.can_act():
			p.riding.dismount()
			Game.hud.toast("Horses wait by the dock here. The Pikpiks are shy.", 3.0)
		return false
	return p.is_on_floor() and str(p.state) == "normal" and not p.swimming and not p.is_climbing and get_tree().get_nodes_in_group("grapple_shot").is_empty()


func enter() -> void:
	if active:
		return
	var p = Game.player
	active = true
	_on_t = 0.0
	# --- put away whatever she was holding or doing
	p.aiming = false
	if p.telescope:
		p.telescope = false
	p.lock_target = null
	p.lock_candidate = null
	p.charge_t = 0.0
	p.charge_ready = false
	p.air_move = ""
	p.jump_chain = 0
	p.chain_window = 0.0
	p.crouching = false
	p.swim_crawl = false
	for b in get_tree().get_nodes_in_group("held_bomb"):
		b.queue_free()                 # tucked back into her bomb bag
		Game.add_bombs(1)
	if p.pack != null and is_instance_valid(p.pack) and "model" in p.pack and p.pack.model != null:
		p.pack.worn = false
		p.pack.model.visible = false
	Game.clear_buffer()
	p.pik = self
	_rig = Game.rig
	if _rig != null:
		if cam_k <= 0.0:
			_cam_focus = p.global_position + Vector3(0, 1.0, 0)
			_cam_pitch = CAM_PITCH
			_cam_len = ZOOMS[zoom]
		_rig.pik = self
	# --- Wren's whistle
	p1 = _add_captain(p, false)
	if squad.field() == 0:
		_muster()
	else:
		# the squad waiting by the shore falls in
		squad.call_in(p1, p.global_position, 14.0)
	_first_type(p1)
	_hud_show(true)
	if Game.now() - _card_t > 60.0:
		Game.hud.banner("Pikpik Patrol", "")
	_card_t = Game.now()
	entered.emit()


## Nobody is out: everyone piles out of the nearest open Pod.
func _muster() -> void:
	var best: Node3D = null
	var bd := 1e9
	for ty in Models.TYPES:
		var pod = island.pods.get(ty)
		if pod != null and is_instance_valid(pod) and bool(island.unlocked.get(ty, false)):
			var d: float = (pod as Node3D).global_position.distance_to(Game.player.global_position)
			if d < bd:
				bd = d
				best = pod
	if best != null:
		squad.release(best.global_position + Vector3(0, 1.4, 0), p1)


func leave(quiet := false) -> void:
	if not active:
		return
	active = false
	_on_t = 0.0
	_whistle_snd.stop()
	for c in squad.captains.duplicate():
		_drop(c)
	p1 = null
	var p = Game.player
	if p != null and is_instance_valid(p) and p.get("pik") == self:
		p.pik = null
		p.arm_l.rotation = Vector3.ZERO
		p.arm_r.rotation = Vector3.ZERO
	Game.clear_buffer()
	_hud_show(false)
	if _cue != null:
		_cue.target = null
	if not quiet:
		left.emit()


func _hud_show(on: bool) -> void:
	if Game.hud == null or not is_instance_valid(Game.hud):
		return
	if on and (_hud == null or not is_instance_valid(_hud)):
		_hud = SquadHud.new()
		_hud.mode = self
		_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
		Game.hud.hud_layer.add_child(_hud)
	if _hud != null and is_instance_valid(_hud):
		_hud.visible = on


# ------------------------------------------------------------------ captains

func _add_captain(node: Node3D, helper: bool):
	var c = Squad.Captain.new()
	c.node = node
	c.helper = helper
	c.num = node.num if helper else 1
	c.col = node.col if helper else P1_COL
	c.trail = node.global_position
	var yaw: float = node.model.rotation.y
	c.aim = Vector3(sin(yaw), 0, cos(yaw))
	c.cursor = node.global_position + c.aim * c.reach
	c.target = c.cursor
	squad.captains.append(c)
	_looks[c] = _make_cursor(c)
	return c


func _drop(c) -> void:
	squad.drop_captain(c)
	if c.helper and is_instance_valid(c.node):
		c.node.inp = c.btn.get("raw", c.node.inp)      # a held button isn't a fresh press
	var l = _looks.get(c)
	if l != null:
		for n in l.values():
			if n is Node and is_instance_valid(n):
				n.queue_free()
	_looks.erase(c)


func _first_type(c) -> void:
	if int(c.counts[c.type]) == 0:
		var ty: String = squad.next_type(c, 1)
		if ty != "":
			c.type = ty


func captain_of(node):
	for c in squad.captains:
		if c.node == node:
			return c
	return null


## Helpers come and go: keep the captain list in step.
func _captains_tick(_delta: float) -> void:
	for c in squad.captains.duplicate():
		if c.helper and (not is_instance_valid(c.node) or not c.node.is_inside_tree() or c.node.mode == "pick" or c.node.is_queued_for_deletion()):
			_drop(c)
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if h.mode != "pick" and not h.is_queued_for_deletion() and captain_of(h) == null:
			var c = _add_captain(h, true)
			h.state = "normal"
			h.charge = 0.0
			h.velocity.y = minf(h.velocity.y, 2.0)
			if h.held_bomb != null and is_instance_valid(h.held_bomb):
				h.held_bomb.queue_free()
				h.held_bomb = null
			squad.call_in(c, h.global_position, 1.0)
	var near = null
	if p1 != null and Game.can_act():
		near = squad.sprout_near(p1.node.global_position, 2.6)
	_cue.target = near
	if near != null:
		_cue.global_position = near.pos


# ------------------------------------------------------------------ Wren

## Called by player.gd instead of her whole normal tick.
func drive(p, delta: float) -> void:
	var can: bool = Game.can_act() and str(p.state) != "cutscene"
	var input := Vector2.ZERO
	if can:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir: Vector3 = Basis(Vector3.UP, Game.rig.yaw) * Vector3(input.x, 0, input.y)
	p.sword.visible = false
	p.bow_back.visible = false
	p.bow_hand.visible = false
	p.iframe = maxf(0.0, p.iframe - delta)
	var sy: float = p._swim_y()
	if not p.swimming and p.global_position.y < sy - 0.15:
		p.swimming = true
		Sfx.play("splash")
	elif p.swimming and p.global_position.y > sy + 0.2:
		p.swimming = false
	if p.swimming:
		p._swim(delta, dir)
	else:
		match str(p.state):
			"hurt":
				p.t_state += delta
				p.velocity.x = p.knock.x
				p.velocity.z = p.knock.z
				p.knock = p.knock.move_toward(Vector3.ZERO, 30.0 * delta)
				if p.t_state > 0.3:
					p.state = "normal"
			"cutscene":
				p.velocity.x = move_toward(p.velocity.x, 0.0, 40.0 * delta)
				p.velocity.z = move_toward(p.velocity.z, 0.0, 40.0 * delta)
			_:
				p.state = "normal"
				var spd := _tilt(input) * WALK
				p.velocity.x = move_toward(p.velocity.x, dir.normalized().x * spd, 60.0 * delta)
				p.velocity.z = move_toward(p.velocity.z, dir.normalized().z * spd, 60.0 * delta)
				if spd > 0.1:
					p.model.rotation.y = lerp_angle(p.model.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-14.0 * delta))
		p.velocity.y -= p.GRAVITY * delta
		p.coyote = 0.12 if p.is_on_floor() else p.coyote - delta
	var want := Vector3(p.velocity.x, 0, p.velocity.z)
	p.move_and_slide()
	if not p.swimming and p.is_on_wall() and want.length() > 1.0 and (p.is_on_floor() or p.coyote > 0.0):
		p._step_up(want, delta)
	p.is_climbing = false
	p._update_stamina(delta, false)
	p._track_safe(delta)
	p._void_guard(delta)
	if p1 == null:
		return
	# --- the whistle and the throwing arm (the cursor moves first, so a throw
	# or whistle goes where the cursor is this step, not where it was)
	var b := {}
	if can:
		b = {
			"throw": Input.is_action_pressed("attack"), "throw_j": Game.pressed("attack"),
			"whistle": Input.is_action_pressed("jump"), "whistle_j": Game.pressed("jump"),
			"dismiss_j": Game.pressed("roll"),
		}
		var step := 0
		if Game.pressed("item_prev"):
			step = -1
		elif Game.pressed("item_next"):
			step = 1
		if step != 0:
			Game.pressed("nav_left")
			Game.pressed("nav_right")
		b["step"] = step
		if Game.pressed("recenter") or Game.pressed("lock_on"):
			Game.pressed("recenter")
			Game.pressed("lock_on")
			zoom = (zoom + 1) % ZOOMS.size()
			UI.play_ui("tick")
		var stick: float = Input.get_axis("cam_up", "cam_down")
		if absf(stick) > 0.2:
			_reach_in -= stick * delta * 9.0
		p1.reach = clampf(p1.reach + _reach_in, REACH_MIN, REACH_MAX)
		_reach_in = 0.0
	else:
		p1.whistle = 0.0
		_reach_in = 0.0
	_cursor(p1, dir if can else Vector3.ZERO, delta)
	if can:
		_orders(p1, b, dir, delta)
	p._animate(delta)
	_pose(p, p1, delta)
	_interact(p, can)


## A light tilt only swings the cursor; a real push walks.
func _tilt(v: Vector2) -> float:
	return clampf((v.length() - 0.35) / 0.6, 0.0, 1.0)


func _interact(p, can: bool) -> void:
	p._find_interact(can)
	var n = p.interact_target
	if n != null:
		# no horses and no boat whistle here: whistling means something else
		var scr = n.get_script()
		if n.is_in_group("horse") or (scr != null and str(scr.resource_path).ends_with("boat_whistle.gd")):
			p.interact_target = null
			Game.hud.set_prompt("")
			n = null
	if can and n != null and Game.pressed("interact"):
		n.interact()


func _pose(p, c, delta: float) -> void:
	c.pose = maxf(0.0, c.pose - delta)
	if c.whistle > 0.0:
		p.arm_r.rotation = Vector3(-2.3, 0.5, 0)      # two fingers to her lips
	elif c.pose > 0.0:
		var k: float = c.pose / 0.22
		p.arm_r.rotation = Vector3(lerpf(-0.6, -2.8, k), 0, 0)


# ------------------------------------------------------------------ helpers

## coop_helper.gd, each tick before its own movement: the pad's buttons become
## whistle / throw / troop orders; only the stick is left for the helper.
func helper_drive(h, delta: float) -> void:
	var raw: Dictionary = h.inp
	h.inp = {"move": raw.get("move", Vector2.ZERO)}
	h.jump_buf = 0.0
	h.sword.visible = false
	h.backpack.visible = false
	var c = captain_of(h)
	if c == null:
		return
	var prev: Dictionary = c.btn.get("raw", {})
	c.btn = {"raw": raw}
	var mv: Vector2 = raw.get("move", Vector2.ZERO)
	var dir: Vector3 = Basis(Vector3.UP, Game.rig.yaw) * Vector3(mv.x, 0, mv.y)
	# a light tilt aims without walking, as Wren
	h.inp["move"] = mv.normalized() * _tilt(mv) if mv.length() > 0.01 else Vector2.ZERO
	var b := {
		"throw": bool(raw.get("attack", false)), "throw_j": _edge(raw, prev, "attack"),
		"whistle": bool(raw.get("jump", false)), "whistle_j": _edge(raw, prev, "jump"),
		"dismiss_j": _edge(raw, prev, "roll"),
		"step": int(_edge(raw, prev, "troop_next")) - int(_edge(raw, prev, "troop_prev")),
	}
	if _edge(raw, prev, "item"):
		_pluck_round(c)
	_cursor(c, dir, delta)
	_orders(c, b, dir, delta)
	c.pose = maxf(0.0, c.pose - delta)


func _edge(now: Dictionary, prev: Dictionary, k: String) -> bool:
	return bool(now.get(k, false)) and not bool(prev.get(k, false))


# ------------------------------------------------------------------ orders

func _orders(c, b: Dictionary, _dir: Vector3, delta: float) -> void:
	c.throw_cd = maxf(0.0, c.throw_cd - delta)
	if int(b["step"]) != 0:
		var ty: String = squad.next_type(c, int(b["step"]))
		if ty != "":
			c.type = ty
			UI.play_ui("tick")
			if _hud != null and is_instance_valid(_hud) and not c.helper:
				_hud.bump = 1.0
	if bool(b["throw_j"]):
		c.throwing = true
	elif not bool(b["throw"]):
		c.throwing = false
	if bool(b["throw_j"]) or (c.throwing and c.throw_cd <= 0.0):
		_throw(c)
	if bool(b["dismiss_j"]):
		var n: int = squad.dismiss(c)
		if n > 0:
			Models.play("yip", -6.0)
			Fx.sparks(c.node.global_position + Vector3(0, 1.2, 0), c.col, 5)
	# --- whistle: a circle that grows from the cursor while held
	if bool(b["whistle_j"]) and c.whistle <= 0.0:
		c.whistle = 0.001
		c.whistle_r = WHISTLE_R0
		if not c.helper:
			_whistle_snd.stream = Models.sound("whistle")
			_whistle_snd.play()
		else:
			Models.play_at("yip", c.node.global_position, 0.0)
	if c.whistle > 0.0:
		c.whistle += delta
		c.whistle_r = lerpf(WHISTLE_R0, WHISTLE_R1, clampf(c.whistle / WHISTLE_GROW, 0.0, 1.0))
		squad.call_in(c, c.target, c.whistle_r)
		if not bool(b["whistle"]) and c.whistle > 0.18 or c.whistle > WHISTLE_MAX:
			c.whistle = 0.0
			_first_type(c)
			if not c.helper:
				_whistle_snd.stop()


func _throw(c) -> void:
	_first_type(c)
	var u = squad.throw(c, c.target, c.snap)
	c.throw_cd = THROW_EVERY
	c.pose = 0.24
	if u == null:
		c.pose = 0.0
		c.throw_cd = 0.35
		if c.n == 0 and Game.now() - _nobody_t > 1.0:
			_nobody_t = Game.now()
			Models.play("nope", -8.0)
			if not c.helper:
				Game.hud.toast("{jump} Whistle to call Pikpiks, then {attack} throw!", 2.5, 0)
		return
	var yaw := atan2(c.aim.x, c.aim.z)
	c.node.model.rotation.y = lerp_angle(c.node.model.rotation.y, yaw, 0.6)
	if not c.helper:
		Game.rumble(0.12, 0.0, 0.05)


func _pluck_round(c) -> void:
	var k := 0
	for u in squad.units.duplicate():
		if u.state == "sprout" and Vector2(u.pos.x - c.node.global_position.x, u.pos.z - c.node.global_position.z).length() < 3.2 and absf(u.pos.y - c.node.global_position.y) < 3.0:
			squad.pluck(u, c)
			k += 1
	if k > 0:
		Game.rumble(0.25, 0.2, 0.1)
		_first_type(c)


# ------------------------------------------------------------------ cursors

func _make_cursor(c) -> Dictionary:
	var d := {}
	var mk := func(mesh: Mesh, mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		return mi
	d["ink"] = mk.call(Models.ring_mesh(0.34), Models.flat_mat(Color(0.08, 0.06, 0.14, 0.75)))
	d["ring"] = mk.call(Models.ring_mesh(0.2), Models.flat_mat(Color.WHITE))
	d["dot"] = mk.call(Models.ring_mesh(0.999), Models.flat_mat(Color.WHITE))
	d["whistle"] = mk.call(Models.ring_mesh(0.05), Models.flat_mat(Color(c.col, 0.95)))
	d["whistle2"] = mk.call(Models.ring_mesh(0.03, 12), Models.flat_mat(Color(1, 1, 1, 0.55)))
	(d["ink"].material_override as StandardMaterial3D).render_priority = 7
	(d["ring"].material_override as StandardMaterial3D).render_priority = 9
	(d["dot"].material_override as StandardMaterial3D).render_priority = 9
	return d


func _cursor(c, dir: Vector3, delta: float) -> void:
	var at: Vector3 = c.node.global_position
	if dir.length() > 0.12:
		var want := dir.normalized()
		var ang: float = c.aim.signed_angle_to(want, Vector3.UP)
		c.aim = c.aim.rotated(Vector3.UP, ang * (1.0 - exp(-13.0 * delta))).normalized()
	var raw: Vector3 = at + c.aim * c.reach
	raw.y = squad._gy(raw)
	# a task or foe under the cursor pulls it in
	var snap: Node3D = null
	var bd := SNAP_R
	for t in squad._tasks:
		if not squad._ok_task(t) or bool(t.is_done()):
			continue
		var tp: Vector3 = (t as Node3D).global_position
		var d := Vector2(tp.x - raw.x, tp.z - raw.z).length() - (0.8 if t == c.snap else 0.0)
		if d < bd and absf(tp.y - raw.y) < 5.0:
			bd = d
			snap = t
	var fits: bool = snap != null or squad.can_land(at, raw, c.type)
	if not fits:
		# a wall is in the way: if that wall is the job, aim at it
		bd = 1.5
		for t in squad._tasks:
			if squad._ok_task(t) and not bool(t.is_done()) and bool(t.accepts(c.type)):
				var tp: Vector3 = (t as Node3D).global_position
				var q := Geometry2D.get_closest_point_to_segment(Vector2(tp.x, tp.z), Vector2(at.x, at.z), Vector2(raw.x, raw.z))
				var d := Vector2(tp.x, tp.z).distance_to(q) - (0.8 if t == c.snap else 0.0)
				if d < bd and absf(tp.y - raw.y) < 5.0:
					bd = d
					snap = t
	c.snap = snap
	c.target = raw
	if snap != null:
		c.target = Vector3(snap.global_position.x, squad._gy(snap.global_position), snap.global_position.z)
	c.ok = fits or snap != null
	c.cursor = c.cursor.lerp(c.target, 1.0 - exp(-26.0 * delta))


func _draw_cursors() -> void:
	var photo := false
	var pm = Game.hud.get_node_or_null("PhotoMode") if Game.hud != null and is_instance_valid(Game.hud) else null
	if pm != null and bool(pm.get("active")):
		photo = true
	var show: bool = active and not photo and Game.rig != null and not Game.rig.cine_cam.current and not Game.hud.dialog_active and Game.lock_count == 0
	for c in _looks:
		var l: Dictionary = _looks[c]
		var on: bool = show and is_instance_valid(c.node) and (c.node as Node3D).visible and (not c.helper or c.node.mode == "play")
		var pulse := 1.0 + 0.06 * sin(Game.now() * 6.0)
		var r := (0.95 if c.snap == null else 1.25) * pulse
		var p: Vector3 = c.cursor + Vector3(0, 0.12, 0)
		for k in ["ink", "ring", "dot"]:
			l[k].visible = on
		if on:
			var col: Color = c.col if c.ok else Color(1.0, 0.35, 0.3)
			l["ink"].global_transform = Transform3D(Basis.from_scale(Vector3(r * 1.08, 1, r * 1.08)), p)
			l["ring"].global_transform = Transform3D(Basis.from_scale(Vector3(r, 1, r)), p + Vector3(0, 0.01, 0))
			(l["ring"].material_override as StandardMaterial3D).albedo_color = col
			# the middle shows which troop is next (empty ring = nobody to throw)
			var has: bool = int(c.counts[c.type]) > 0
			l["dot"].visible = has
			l["dot"].global_transform = Transform3D(Basis.from_scale(Vector3(0.42, 1, 0.42)), p + Vector3(0, 0.02, 0))
			(l["dot"].material_override as StandardMaterial3D).albedo_color = Models.COLORS[c.type]
		var w: bool = on and c.whistle > 0.0
		l["whistle"].visible = w
		l["whistle2"].visible = w
		if w:
			var wr: float = c.whistle_r
			var wp: Vector3 = c.target + Vector3(0, 0.14, 0)
			l["whistle"].global_transform = Transform3D(Basis.from_scale(Vector3(wr, 1, wr)), wp)
			var k2 := fmod(Game.now() * 2.2, 1.0)
			l["whistle2"].global_transform = Transform3D(Basis(Vector3.UP, Game.now() * 1.5).scaled(Vector3(wr * k2, 1, wr * k2)), wp)


func _process(delta: float) -> void:
	if not _looks.is_empty():
		_draw_cursors()
	if _rig != null and is_instance_valid(_rig) and _rig.pik == self and not active and cam_k <= 0.0:
		_rig.pik = null
		_rig = null
	if active and _hud != null and is_instance_valid(_hud):
		_hud.tick(delta)


# ------------------------------------------------------------------ camera

## Mouse up / down nudges the cursor in and out (camera_rig.gd).
func mouse_reach(dy: float) -> void:
	_reach_in -= dy * 0.012


## camera_rig.gd, at the end of its own frame: lifts the finished normal view
## up to the overhead one (and back down when the mode is over).
func cam_overlay(rig, delta: float) -> void:
	cam_k = move_toward(cam_k, 1.0 if active else 0.0, delta / (CAM_IN if active else CAM_OUT))
	if cam_k <= 0.0:
		return
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat:
		cam_k = 0.0                   # aboard: the boat's camera, at once
		return
	var e := smoothstep(0.0, 1.0, cam_k)
	var focus: Vector3 = p.global_position + Vector3(0, 0.8, 0)
	if p1 != null:
		focus += p1.aim * p1.reach * 0.22
	if _cam_focus.distance_to(focus) > 30.0:
		_cam_focus = focus
	_cam_focus = _cam_focus.lerp(focus, 1.0 - exp(-6.0 * delta))
	_cam_len = lerpf(_cam_len, float(ZOOMS[zoom]), 1.0 - exp(-5.0 * delta))
	_cam_block -= 1
	if _cam_block <= 0:
		_cam_block = 8
		var dir: Vector3 = Basis(Vector3.UP, rig.yaw) * Basis(Vector3.RIGHT, CAM_PITCH) * Vector3(0, 0, 1)
		var o: Vector3 = p.global_position + Vector3(0, 1.5, 0)
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * ZOOMS[zoom], 1)
		var hit: Dictionary = rig.get_world_3d().direct_space_state.intersect_ray(q)
		set_meta("cam_hit", not hit.is_empty())
	var want_p := CAM_PITCH_HIGH if bool(get_meta("cam_hit", false)) else CAM_PITCH
	_cam_pitch = lerpf(_cam_pitch, want_p, 1.0 - exp(-2.5 * delta))
	rig.global_position = rig.global_position.lerp(_cam_focus, e)
	rig.pitch_node.rotation.x = lerpf(rig.pitch, _cam_pitch, e)
	rig.cam.position = rig.cam.position.lerp(Vector3(0, 0, _cam_len), e)
	rig.cam.fov = lerpf(rig.cam.fov, CAM_FOV, e)


# ------------------------------------------------------------------ HUD

func hint_items() -> Array:
	return [["attack", "Throw"], ["jump", "Whistle"], ["item_next", "Troop"], ["roll", "Dismiss"], ["recenter", "Zoom"]]


## Bottom centre: the three troops (the current one big), how many follow
## Wren / are out; a small chip per co-op helper above.
class SquadHud extends Control:
	const M = preload("res://scripts/pikpik_models.gd")
	const K = preload("res://scripts/ui_kit.gd")
	var mode
	var bump := 0.0
	var _key := ""

	var lift := 0.0                  # makes room for the button hints while they show

	func tick(delta: float) -> void:
		var b0 := bump
		var l0 := lift
		lift = move_toward(lift, 1.0 if Game.hud.hint_row.modulate.a > 0.02 and Game.hud.hint_row.visible else 0.0, delta * 4.0)
		if lift != l0:
			queue_redraw()
		bump = move_toward(bump, 0.0, delta * 4.0)
		var key := ""
		for c in mode.squad.captains:
			key += "%d%s%s|" % [c.num, c.type, c.counts.values()]
		key += str(mode.squad.field())
		if key != _key or b0 > 0.0:
			_key = key
			queue_redraw()

	func _draw() -> void:
		var c = mode.p1
		if c == null:
			return
		var f := K.font()
		var types: Array = []
		for ty in M.TYPES:
			if bool(mode.island.unlocked.get(ty, false)) or mode.squad.population(ty) > 0:
				types.append(ty)
		if types.is_empty():
			return
		var w := 118.0
		var total := w * types.size() + 150.0
		var x := size.x * 0.5 - total * 0.5
		var y := size.y - 96.0 - 70.0 * smoothstep(0.0, 1.0, lift)
		draw_style_box(K.panel(Color(0.06, 0.08, 0.2, 0.72), Color(1, 1, 1, 0.28), 26, 3, 0), Rect2(x, y, total, 84))
		for i in types.size():
			var ty: String = types[i]
			var on: bool = ty == c.type
			var cx := x + w * (i + 0.5) + 6.0
			var n := int(c.counts[ty])
			var a := 1.0 if n > 0 else 0.4
			if on:
				draw_style_box(K.panel(Color(M.COLORS[ty], 0.35), Color(1, 0.95, 0.7, 0.95), 20, 4, 0), Rect2(cx - w * 0.5 + 3, y + 6, w - 6, 72))
			icon(ty, Vector2(cx - 24, y + 46 - bump * (6.0 if on else 0.0)), 22.0 * (1.15 if on else 0.9), a)
			K.draw_text(self, f, Vector2(cx + 2, y + 56), str(n), 38 if on else 32, Color(1, 1, 1, a), 8)
		var tx := x + w * types.size() + 10.0
		K.draw_text(self, f, Vector2(tx, y + 38), "%d with you" % c.n, 22, Color("fff3cf"), 6)
		K.draw_text(self, f, Vector2(tx, y + 66), "%d out" % mode.squad.field(), 20, Color(0.8, 0.86, 1.0), 6)
		# co-op: one chip per helper
		var k := 0
		for h in mode.squad.captains:
			if not h.helper:
				continue
			var hx: float = size.x * 0.5 + (k - (mode.squad.captains.size() - 2) * 0.5) * 112.0
			draw_style_box(K.panel(Color(0.06, 0.08, 0.2, 0.7), h.col, 14, 3, 0), Rect2(hx - 52, y - 46, 104, 38))
			K.draw_text(self, f, Vector2(hx - 44, y - 19), "P%d" % h.num, 20, h.col.lightened(0.3), 5)
			icon(h.type, Vector2(hx + 4, y - 25), 12.0, 1.0)
			K.draw_text(self, f, Vector2(hx + 20, y - 19), str(h.n), 22, Color.WHITE, 5)
			k += 1

	## A Pikpik's head: round, with the type's own topper.
	func icon(ty: String, c: Vector2, r: float, a: float) -> void:
		var col := Color(M.COLORS[ty], a)
		var ink := Color(0.1, 0.07, 0.13, a)
		match ty:
			"toasty":
				for o in [[-0.5, 0.9, 0.35], [0.5, 0.9, 0.35], [0.0, 1.5, 0.45]]:
					var bx := c + Vector2(o[0] * r, -r * 0.6)
					draw_colored_polygon(PackedVector2Array([bx + Vector2(-o[2] * r, 0), bx + Vector2(o[0] * r * 0.4, -o[1] * r), bx + Vector2(o[2] * r, 0)]), Color(1.0, 0.65, 0.2, a))
			"soggy":
				draw_circle(c + Vector2(0, -r * 0.75), r * 0.24, Color(1.0, 0.62, 0.77, a))
				draw_rect(Rect2(c.x - r * 1.45, c.y - r * 0.85, r * 2.9, r * 0.38), Color(0.36, 0.88, 0.74, a))
			_:
				draw_rect(Rect2(c.x - r * 0.12, c.y - r * 1.8, r * 0.24, r * 1.2), Color(0.44, 0.81, 0.34, a))
				draw_circle(c + Vector2(0, -r * 1.85), r * 0.3, Color(1.0, 0.91, 0.3, a))
		draw_circle(c, r * 1.1, ink)
		draw_circle(c, r, col)
		for s in [-1.0, 1.0]:
			draw_circle(c + Vector2(s * r * 0.38, -r * 0.05), r * 0.34, Color(1, 1, 1, a))
			draw_circle(c + Vector2(s * r * 0.34, -r * 0.02), r * 0.2, ink)


# ------------------------------------------------------------------ interactables

## "Pluck" over the nearest sprout.
class SproutCue extends Node3D:
	var mode
	var target = null
	var interact_radius := 2.8

	func _ready() -> void:
		add_to_group("interactable")
		top_level = true
		set_meta("no_cue", true)

	func get_prompt() -> String:
		return "Pluck"

	func can_interact() -> bool:
		return mode.active and target != null

	func interact() -> void:
		if can_interact():
			mode._pluck_round(mode.p1)


## A Pod's door: call Pikpiks out, send them in.
class PodSpot extends Node3D:
	const M = preload("res://scripts/pikpik_models.gd")
	var mode
	var type := "toasty"
	var interact_radius := 3.6
	var busy := false

	func _ready() -> void:
		add_to_group("interactable")
		top_level = true
		set_meta("no_cue", true)

	func _physics_process(_delta: float) -> void:
		var pod = mode.island.pods.get(type)
		if pod != null and is_instance_valid(pod):
			global_position = (pod as Node3D).global_position

	func get_prompt() -> String:
		return "%s Pod" % M.NAMES[type]

	func can_interact() -> bool:
		return mode.active and bool(mode.island.unlocked.get(type, false)) and mode.island.pods.get(type) != null and not busy

	func interact() -> void:
		if not can_interact() or mode.p1 == null:
			return
		busy = true
		var sq = mode.squad
		var many: String = M.PLURALS[type]
		var rest: int = sq.resting(type)
		var here: int = sq.count(type)
		var r: int = await Game.ask("%s Pod" % M.NAMES[type], "%d out, %d resting inside." % [here, rest], ["%s, come out!" % many, "%s, rest" % many, "Everyone home!", "Never mind"])
		busy = false
		if not is_instance_valid(mode) or not mode.active or mode.p1 == null:
			return
		match r:
			0:
				var n: int = sq.release(global_position + Vector3(0, 1.4, 0), mode.p1, type)
				if n == 0:
					Game.hud.toast("%d Pikpiks are out already. Send some home first!" % sq.CAP if rest > 0 else "Nobody home: every %s is out." % M.NAMES[type], 2.5)
			1:
				sq.send_home(type)
			2:
				sq.send_home()
