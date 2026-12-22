extends Node3D
## Third person camera that a newcomer never has to steer: it drifts in behind
## the direction of travel (on foot, at the helm, on horseback, gliding),
## leads a little along the path ahead, pulls back for open sea and big vistas
## and settles closer in towns. Mouse / right stick still work and are left
## alone for a while (MANUAL_HOLD) before auto-follow eases back in. Also:
## recenter, aim zoom, telescope, lock-on framing, smoothed collision with
## side "whiskers" that slide round thin blockers, fading of non-solid props
## that get in the way (group "cam_fade"), and a separate cutscene camera.

const MANUAL_HOLD := 1.6      # s the camera keeps the angle the player chose
const AUTO_RAMP := 1.6        # s over which auto-follow then fades back in
const PROBES := 8             # openness probe directions (one ray per frame)
const MAX_SWING := 1.3        # rad/s cap on auto yaw (no sudden swings)
## Props without collision that can come between the camera and Wren (race
## gate poles, arches, big signs) join this group and fade while they block.
const FADE_GROUP := "cam_fade"

var target: Node3D
var yaw := PI
var pitch := -0.3
var pitch_node: Node3D
var spring: SpringArm3D
var cam: Camera3D
var cine_cam: Camera3D
var mode := "normal"
var cur_len := 7.5
var cur_off := Vector3.ZERO
var hit_len := 7.5             # smoothed collision-limited distance
var recenter_t := 0.0
var idle_input := 0.0
var sens := 0.0025
var focus_off := Vector3.ZERO  # lock-on shifts the focus toward the target
var lead := Vector3.ZERO       # look-ahead along the direction of travel
var openness := 0.6            # 0 = tight streets, 1 = open sea / big vista
var auto_k := 0.0              # 0..1 how much auto-follow is steering now
var _probe := PackedFloat32Array()
var _probe_i := 0
var _last_yaw := PI
var _last_pitch := -0.3
var _faded: Dictionary = {}     # instance id -> GeometryInstance3D being faded
var _fade_ok: Dictionary = {}   # instance id -> bool (cached _fadeable verdict)
var pik: Node = null            # Pikpik Island's overhead camera (pikpik_mode.gd), else null


func _ready() -> void:
	pitch_node = Node3D.new()
	add_child(pitch_node)
	# The spring arm only measures collision; the camera is moved by us so the
	# pull-in is instant but the push-back out is smooth (no popping).
	spring = SpringArm3D.new()
	spring.spring_length = cur_len
	spring.collision_mask = 1
	var s := SphereShape3D.new()
	s.radius = 0.35
	spring.shape = s
	spring.margin = 0.2
	pitch_node.add_child(spring)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 1600.0
	pitch_node.add_child(cam)
	cam.current = true
	cine_cam = Camera3D.new()
	cine_cam.top_level = true
	cine_cam.fov = 60.0
	cine_cam.far = 1600.0
	add_child(cine_cam)
	_probe.resize(PROBES)
	_probe.fill(0.6)
	Game.rig = self


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.3 if mode == "telescope" else (0.6 if mode == "aim" else 1.0)
		k *= float(Game.settings.get("mouse_sens", 1.0))
		var inv := -1.0 if Game.settings.get("invert_y", false) else 1.0
		var invx := -1.0 if Game.settings.get("invert_x", false) else 1.0
		if mode != "lock":
			yaw -= event.relative.x * sens * k * invx
		if pik != null and pik.active:
			pik.mouse_reach(event.relative.y)
		else:
			pitch -= event.relative.y * sens * k * inv
		idle_input = 0.0
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func snap() -> void:
	if target:
		global_position = target.global_position + Vector3(0, 1.6, 0)
		focus_off = Vector3.ZERO
		lead = Vector3.ZERO


func recenter() -> void:
	recenter_t = 0.3


func cine(pos: Vector3, look: Vector3) -> void:
	cine_cam.global_position = pos
	cine_cam.look_at(look)
	cine_cam.current = true


func end_cine() -> void:
	cam.current = true


func _process(delta: float) -> void:
	if target == null:
		return
	var p = Game.player
	var lock_t: Node3D = null
	if p:
		if p.telescope:
			mode = "telescope"
		elif p.aiming:
			mode = "aim"
		elif p.in_boat:
			mode = "boat"
		elif p.get("plane_ref") != null:
			mode = "plane"
		elif p.get("vehicle_ref") != null:
			mode = "vehicle"
		elif p.get("riding") != null:
			mode = "horse"
		elif str(p.get("state")) == "glide":
			mode = "glide"
		elif p.lock_target != null and is_instance_valid(p.lock_target):
			mode = "lock"
			lock_t = p.lock_target
		else:
			mode = "normal"
	# a script (cutscene, teleport, a test) placed the camera: respect it like
	# the player's own stick for a moment
	if absf(angle_difference(yaw, _last_yaw)) > 0.0005 or absf(pitch - _last_pitch) > 0.0005:
		idle_input = 0.0
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	if Game.lock_count > 0:
		stick = Vector2.ZERO
	var k := 0.3 if mode == "telescope" else (0.6 if mode == "aim" else 1.0)
	k *= float(Game.settings.get("pad_cam_speed", 1.0))
	var inv := -1.0 if Game.settings.get("invert_y", false) else 1.0
	var invx := -1.0 if Game.settings.get("invert_x", false) else 1.0
	if mode != "lock":
		yaw -= stick.x * 2.8 * delta * k * invx
	if pik == null or not pik.active:
		pitch -= stick.y * 2.0 * delta * k * inv
	if stick.length() > 0.1:
		idle_input = 0.0
	idle_input += delta
	auto_k = smoothstep(MANUAL_HOLD, MANUAL_HOLD + AUTO_RAMP, idle_input)
	if pik != null and pik.active:
		auto_k = 0.0

	# --- where is she heading, and how fast (drives follow, lead and openness)
	var head_dir := Vector3.ZERO   # flat unit direction of travel
	var spd := 0.0
	var full := 11.0               # speed at which auto-follow is at full rate
	var behind := yaw
	if p:
		match mode:
			"boat":
				var bt = p.boat_ref
				spd = absf(float(bt.speed))
				full = 14.0
				behind = bt.rotation.y + PI
				head_dir = Vector3(sin(bt.rotation.y), 0, cos(bt.rotation.y))
			"plane":
				var pl = p.plane_ref
				spd = absf(float(pl.speed))
				full = 35.0
				behind = float(pl.heading) + PI
				head_dir = Vector3(sin(float(pl.heading)), 0, cos(float(pl.heading)))
			"vehicle":
				var vh = p.vehicle_ref
				var vh_hv = vh.get("cam_heading") if vh != null else null
				var vh_sv = vh.get("cam_speed") if vh != null else null
				var vh_h: float = float(vh_hv) if vh_hv != null else float(p.model.rotation.y)
				spd = absf(float(vh_sv)) if vh_sv != null else 12.0
				full = 26.0
				behind = vh_h + PI
				head_dir = Vector3(sin(vh_h), 0, cos(vh_h))
			"horse":
				var h = p.riding
				spd = Vector2(h.velocity.x, h.velocity.z).length()
				behind = h.rotation.y + PI
				head_dir = Vector3(sin(h.rotation.y), 0, cos(h.rotation.y))
			"glide":
				spd = Vector2(p.velocity.x, p.velocity.z).length()
				full = 8.0
				behind = p.model.rotation.y + PI
				head_dir = Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
			_:
				var hv := Vector2(p.velocity.x, p.velocity.z)
				# climbing, mantling, attacks, dodges, knock-backs: hold still
				if str(p.get("state")) in ["normal", "roll", "slide"]:
					spd = hv.length()
				if spd > 0.5:
					head_dir = Vector3(hv.x, 0, hv.y) / spd
					behind = atan2(hv.x, hv.y) + PI
	var move_k := clampf((spd - 1.0) / (full - 1.0), 0.0, 1.0)

	var want_focus := Vector3.ZERO
	var want_pitch := -0.3
	if p and recenter_t > 0.0:
		recenter_t -= delta
		var rb: float = (p.boat_ref.rotation.y if p.in_boat else p.model.rotation.y) + PI
		yaw = lerp_angle(yaw, rb, 1.0 - exp(-14.0 * delta))
		pitch = lerpf(pitch, -0.3, 1.0 - exp(-14.0 * delta))
	elif lock_t:
		# frame Wren and the target: sit behind her, looking at the target
		var to: Vector3 = lock_t.global_position - target.global_position
		var flat := Vector3(to.x, 0, to.z)
		if flat.length() > 0.3:
			yaw = lerp_angle(yaw, atan2(flat.x, flat.z) + PI, 1.0 - exp(-7.0 * delta))
		pitch = lerpf(pitch, clampf(-0.32 - to.y * 0.03, -0.8, 0.1), 1.0 - exp(-3.0 * delta))
		want_focus = to.limit_length(14.0) * 0.4
		want_focus.y = clampf(want_focus.y, -1.0, 2.0)
	elif p and auto_k > 0.0:
		match mode:
			"boat":
				# at the helm: swing in astern, a low sea-level view
				if spd > 3.0:
					_follow(behind, 1.2 * move_k, PI, delta)
				want_pitch = -0.2 + openness * 0.04
			"plane":
				# biplane flight: swift chase behind the tail, gentle pitch follow
				var pl = p.plane_ref
				_follow(behind, 3.2, PI, delta)
				want_pitch = clampf(-0.18 + float(pl.pitch_ang) * 0.45, -0.58, 0.32)
				move_k = 1.0
			"vehicle":
				var vh = p.vehicle_ref
				var vh_pv = vh.get("cam_pitch") if vh != null else null
				_follow(behind, 2.8, PI, delta)
				want_pitch = float(vh_pv) if vh_pv != null else -0.22
				move_k = 1.0
			"horse":
				# riding: swing in behind the horse, harder while galloping
				if spd > 4.0:
					var hr := 2.2 if spd > 14.0 else 1.0
					_follow(behind, hr * clampf(spd / 11.0, 0.0, 1.0), 2.6, delta)
				want_pitch = -0.27
			"glide":
				# hang glider: ease in behind her heading, looking a touch down
				_follow(behind, 1.8, PI, delta)
				want_pitch = -0.2
				move_k = 1.0
			"normal":
				# on foot: drift in behind her while she runs; never whip round
				# when she runs at the camera (Wind Waker style, it backs off)
				if spd > 2.0:
					var air := 1.0 if p.is_on_floor() else 0.5
					_follow(behind, 1.0 * move_k * air, 2.4, delta)
				want_pitch = -0.33 + openness * 0.08
		if mode in ["boat", "horse", "glide", "normal", "plane", "vehicle"]:
			pitch = lerpf(pitch, want_pitch, 1.0 - exp((-2.4 if mode in ["plane", "vehicle"] else -0.9) * auto_k * move_k * delta))
	var top := 1.0 if mode == "telescope" or mode == "aim" else 0.45
	pitch = clampf(pitch, -1.25, top)
	focus_off = focus_off.lerp(want_focus, 1.0 - exp(-5.0 * delta))

	# --- openness: one horizontal probe per frame, only re-judged on the move
	# (standing still, the camera holds dead steady)
	if mode in ["normal", "boat", "horse", "glide"] and spd > 1.0:
		_probe_open(mode)
		var avg := 0.0
		for f in _probe:
			avg += f
		avg /= float(PROBES)
		if mode == "normal" or mode == "horse":
			# up high (cliff tops, pyramids, towers) is a vista
			avg += clampf((target.global_position.y - 14.0) / 30.0, 0.0, 0.5)
		openness = lerpf(openness, clampf(avg, 0.0, 1.0), 1.0 - exp(-0.7 * delta))

	# --- look-ahead: frame the path in front of her
	var want_lead := Vector3.ZERO
	if mode in ["normal", "boat", "horse", "plane", "vehicle"] and lock_t == null:
		var lk := 1.0 if mode == "normal" else (3.0 if mode == "boat" else (4.2 if mode == "plane" else (2.6 if mode == "vehicle" else 1.6)))
		want_lead = head_dir * lk * move_k
	lead = lead.lerp(want_lead, 1.0 - exp(-1.8 * delta))
	var head := target.global_position + Vector3(0, 1.6, 0)
	if lead.length() > 0.05 and mode != "boat" and mode != "plane" and mode != "vehicle":   # (open sea / sky: vehicle parts would trip the ray)
		# keep the pivot a good metre off walls: the collision sphere starts there
		var ll := lead.length()
		var lq := PhysicsRayQueryParameters3D.create(head, head + lead / ll * (ll + 1.0), 1)
		var lh := get_world_3d().direct_space_state.intersect_ray(lq)
		if lh:
			lead = lead / ll * clampf(head.distance_to(lh.position) - 1.0, 0.0, ll)
	var lead_ok := lead

	var tgt := head + focus_off + lead_ok
	if mode == "telescope":
		tgt = target.global_position + Vector3(0, 1.5, 0)
	var prev_y := global_position.y
	global_position = global_position.lerp(tgt, 1.0 - exp(-14.0 * delta))
	if mode == "boat":
		# ocean agent: Old Rudder heaves on the swell; ease the camera's height so it glides
		global_position.y = lerpf(prev_y, tgt.y, 1.0 - exp(-2.5 * delta))
	elif mode == "normal" or mode == "horse" or mode == "glide":
		# steadier height: hops and bumps don't bob the whole view
		var yr := 7.0 if mode == "normal" else 9.0
		var ny := lerpf(prev_y, tgt.y, 1.0 - exp(-yr * delta))
		global_position.y = clampf(ny, tgt.y - 2.0, tgt.y + 2.0)
	rotation = Vector3(0, yaw, 0)
	pitch_node.rotation.x = pitch

	var want_len := 7.5
	var want_off := Vector3.ZERO
	var want_fov := 70.0
	match mode:
		"normal":
			want_len = lerpf(6.4, 8.8, openness)
		"aim":
			want_len = 2.4
			want_off = Vector3(0.75, 0.2, 0)
			want_fov = 55.0
		"boat":
			want_len = lerpf(13.0, 17.5, openness)     # Old Rudder is ~9 m long
			want_off = Vector3(0, 1.5, 0)
			want_fov = 72.0
		"plane":
			var pl = p.plane_ref
			var b_amt := float(pl.boost_amt) if pl != null else 0.0
			want_len = 11.8 + b_amt * 2.4
			want_off = Vector3(0, 1.8, 0)
			want_fov = 74.0 + b_amt * 14.0
		"vehicle":
			var vh = p.vehicle_ref
			var vh_lv = vh.get("cam_len") if vh != null else null
			var vh_fv = vh.get("cam_fov") if vh != null else null
			want_len = float(vh_lv) if vh_lv != null else 11.5
			want_off = Vector3(0, 1.6, 0)
			want_fov = float(vh_fv) if vh_fv != null else 74.0
		"horse":
			var gal: bool = p.riding.gallop_t > 0.0
			want_len = lerpf(8.6, 10.2, openness) + (1.0 if gal else 0.0)
			want_off = Vector3(0, 1.1, 0)
			want_fov = 77.0 if gal else 72.0
		"telescope":
			want_len = 0.01
			want_fov = 14.0
		"glide":
			var gs: float = p.velocity.length()
			want_len = 10.0 + openness * 1.0 + clampf((gs - 12.0) * 0.12, 0.0, 2.5)
			want_off = Vector3(0, 1.4, 0)
			want_fov = 76.0 + clampf((gs - 12.0) * 0.7, 0.0, 16.0)
		"lock":
			var dist: float = lock_t.global_position.distance_to(target.global_position) if lock_t else 0.0
			want_len = clampf(6.5 + dist * 0.25, 6.5, 10.0)
			want_off = Vector3(0.5, 0.3, 0)
			want_fov = 66.0
	var b := 1.0 - exp(-10.0 * delta)
	cur_len = lerpf(cur_len, want_len, b)
	cur_off = cur_off.lerp(want_off, b)
	spring.spring_length = cur_len
	spring.position = cur_off
	# collision smoothing: snap in fast, ease back out
	var hl := minf(spring.get_hit_length(), cur_len)
	if mode == "telescope":
		hit_len = cur_len
	elif hl < hit_len:
		hit_len = hl
	else:
		hit_len = lerpf(hit_len, hl, 1.0 - exp(-3.5 * delta))
	hit_len = minf(hit_len, cur_len)
	cam.position = cur_off + Vector3(0, 0, hit_len)
	cam.fov = lerpf(cam.fov, want_fov, b)
	# something solid behind her while she moves: slide round it to the
	# clearer side instead of sitting squashed against it
	if hl < cur_len * 0.6 and auto_k > 0.3 and move_k > 0.1 and lock_t == null and mode in ["normal", "horse", "boat"]:
		_whisker(delta)
	if pik != null:
		pik.cam_overlay(self, delta)
	_fade_blockers(delta)
	# hide Wren when the camera is inside her head (not while a cutscene camera
	# films her: the gameplay spring arm may be squashed against a wall)
	if p and not cine_cam.current and pik == null:
		p.model.visible = p.model.visible and hit_len > 0.8
	_last_yaw = yaw
	_last_pitch = pitch


## Ease yaw toward `behind` at `rate` (scaled by auto_k), unless she is
## heading more than `max_diff` away (i.e. coming at the camera).
func _follow(behind: float, rate: float, max_diff: float, delta: float) -> void:
	var diff := angle_difference(yaw, behind)
	if absf(diff) > max_diff:
		return
	var step := diff * (1.0 - exp(-rate * auto_k * delta))
	yaw += clampf(step, -MAX_SWING * delta, MAX_SWING * delta)


## One horizontal ray per frame round the focus: how far can we see?
func _probe_open(m: String) -> void:
	var reach := 40.0 if m == "boat" else (30.0 if m == "glide" else 18.0)
	var start := 5.0 if m == "boat" else 1.0    # past Old Rudder's own mast
	var o := target.global_position + Vector3(0, 4.5 if m == "boat" else 2.0, 0)
	var a := TAU * float(_probe_i) / float(PROBES)
	var d := Vector3(sin(a), 0.08, cos(a)).normalized()
	var q := PhysicsRayQueryParameters3D.create(o + d * start, o + d * reach, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var f := 1.0
	if hit:
		f = clampf((o.distance_to(hit.position) - start) / (reach - start), 0.0, 1.0)
	_probe[_probe_i] = f
	_probe_i = (_probe_i + 1) % PROBES


func _whisker(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var o := pitch_node.to_global(cur_off)
	var clear := [0.0, 0.0]
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var bs := Basis(Vector3.UP, yaw + s * 0.5) * Basis(Vector3.RIGHT, pitch)
		var to: Vector3 = o + bs * Vector3(0, 0, cur_len)
		var q := PhysicsRayQueryParameters3D.create(o, to, 1)
		var hit := space.intersect_ray(q)
		clear[i] = (o.distance_to(hit.position) / cur_len) if hit else 1.0
	var dc: float = clear[1] - clear[0]
	if absf(dc) > 0.25:
		yaw += signf(dc) * 0.9 * auto_k * delta


## Fade see-through props while they sit between the camera and Wren or right
## against the lens, and fade them back in once clear. Anything small without
## its own collision (hanging signs, lamp posts, canopies, poles) is found by a
## render-side ray; bigger props can opt in with the FADE_GROUP group (the
## banana race gates). Characters, Old Rudder and Wren herself never fade.
func _fade_blockers(delta: float) -> void:
	var want: Dictionary = {}
	if cam.current and not cine_cam.current:
		var cpos := cam.global_position
		var aim := target.global_position + Vector3(0, 1.1, 0)
		var seg := aim - cpos
		var tip := cpos + seg * maxf(0.0, 1.0 - 0.45 / maxf(seg.length(), 0.01))
		for id in RenderingServer.instances_cull_ray(cpos - seg.normalized() * 0.3, tip, get_world_3d().scenario):
			var g := instance_from_id(id) as GeometryInstance3D
			if g != null and _fadeable(g):
				want[g.get_instance_id()] = g
		for n in get_tree().get_nodes_in_group(FADE_GROUP):
			var g2 := n as GeometryInstance3D
			if g2 == null or not g2.is_visible_in_tree() or g2.global_position.distance_squared_to(cpos) > 3600.0:
				continue
			var box: AABB = (g2.global_transform * g2.get_aabb()).grow(0.5)
			var near_lens := cpos.clamp(box.position, box.end).distance_to(cpos) < 5.0
			if near_lens or box.intersects_segment(cpos, aim):
				want[g2.get_instance_id()] = g2
	for id in want:
		if not _faded.has(id):
			_faded[id] = want[id]
	for id in _faded.keys():
		var g3 = _faded[id]
		if not is_instance_valid(g3):
			_faded.erase(id)
			continue
		var gi := g3 as GeometryInstance3D
		var goal := 0.75 if want.has(id) else 0.0
		gi.transparency = move_toward(gi.transparency, goal, delta * 4.0)
		if goal == 0.0 and gi.transparency <= 0.0:
			_faded.erase(id)


## Small, see-through-able, not a character / the boat / Wren. Cached.
func _fadeable(g: GeometryInstance3D) -> bool:
	var id := g.get_instance_id()
	if _faded.has(id):
		return true
	if _fade_ok.has(id):
		return bool(_fade_ok[id])
	var ok := true
	if g is MultiMeshInstance3D or g is CPUParticles3D or g is GPUParticles3D or not g.is_visible_in_tree() or g.transparency > 0.0:
		ok = false
	else:
		var box: AABB = g.global_transform * g.get_aabb()
		if box.get_longest_axis_size() > 7.0 or box.size.y < 0.6:
			ok = false   # buildings, terrain, sea: those are solid or underfoot
	var n: Node = g
	var depth := 0
	while ok and n != null and depth < 10:
		if n is CharacterBody3D or n is RigidBody3D or (n is CollisionObject3D and ((n as CollisionObject3D).collision_layer & 1) != 0):
			ok = false   # characters, and props the spring arm already handles
		elif n == target or n == Game.boat:
			ok = false
		n = n.get_parent()
		depth += 1
	if _fade_ok.size() > 4000:
		_fade_ok.clear()
	_fade_ok[id] = ok
	return ok
