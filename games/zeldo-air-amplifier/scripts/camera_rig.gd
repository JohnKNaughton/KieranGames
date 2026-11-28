extends Node3D
## Free-orbit third person camera: mouse / right stick, recenter, aim zoom,
## boat view, telescope, lock-on framing, auto-follow while running, smoothed
## collision, plus a separate camera for cutscenes.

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
	Game.rig = self


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := 0.3 if mode == "telescope" else (0.6 if mode == "aim" else 1.0)
		k *= float(Game.settings.get("mouse_sens", 1.0))
		var inv := -1.0 if Game.settings.get("invert_y", false) else 1.0
		var invx := -1.0 if Game.settings.get("invert_x", false) else 1.0
		if mode != "lock":
			yaw -= event.relative.x * sens * k * invx
		pitch -= event.relative.y * sens * k * inv
		idle_input = 0.0
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func snap() -> void:
	if target:
		global_position = target.global_position + Vector3(0, 1.6, 0)
		focus_off = Vector3.ZERO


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
		elif p.get("riding") != null:
			mode = "horse"
		elif str(p.get("state")) == "glide":
			mode = "glide"
		elif p.lock_target != null and is_instance_valid(p.lock_target):
			mode = "lock"
			lock_t = p.lock_target
		else:
			mode = "normal"
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	if Game.lock_count > 0:
		stick = Vector2.ZERO
	var k := 0.3 if mode == "telescope" else (0.6 if mode == "aim" else 1.0)
	k *= float(Game.settings.get("pad_cam_speed", 1.0))
	var inv := -1.0 if Game.settings.get("invert_y", false) else 1.0
	var invx := -1.0 if Game.settings.get("invert_x", false) else 1.0
	if mode != "lock":
		yaw -= stick.x * 2.8 * delta * k * invx
	pitch -= stick.y * 2.0 * delta * k * inv
	if stick.length() > 0.1:
		idle_input = 0.0
	idle_input += delta
	var top := 1.0 if mode == "telescope" or mode == "aim" else 0.45
	pitch = clampf(pitch, -1.25, top)

	var want_focus := Vector3.ZERO
	if p and recenter_t > 0.0:
		recenter_t -= delta
		var behind: float = (p.boat_ref.rotation.y if p.in_boat else p.model.rotation.y) + PI
		yaw = lerp_angle(yaw, behind, 1.0 - exp(-14.0 * delta))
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
	elif p and p.in_boat and idle_input > 1.5 and absf(p.boat_ref.speed) > 3.0 and mode == "boat":
		yaw = lerp_angle(yaw, p.boat_ref.rotation.y + PI, 1.0 - exp(-1.2 * delta))
	elif p and mode == "horse" and idle_input > 0.5:
		# riding: swing in behind the horse, harder while galloping
		var h = p.riding
		var hs := Vector2(h.velocity.x, h.velocity.z).length()
		if hs > 4.0:
			var behind3: float = h.rotation.y + PI
			if absf(angle_difference(yaw, behind3)) < 2.6:
				var rate3 := (2.2 if hs > 14.0 else 0.9) * clampf(hs / 11.0, 0.0, 1.0)
				yaw = lerp_angle(yaw, behind3, 1.0 - exp(-rate3 * delta))
				pitch = lerpf(pitch, -0.28, 1.0 - exp(-0.8 * delta))
	elif p and mode == "glide":
		# hang glider: ease in behind her heading, looking a touch down
		if idle_input > 0.5:
			var gb: float = p.model.rotation.y + PI
			yaw = lerp_angle(yaw, gb, 1.0 - exp(-1.8 * delta))
			pitch = lerpf(pitch, -0.2, 1.0 - exp(-1.0 * delta))
	elif p and mode == "normal" and idle_input > 0.8 and p.is_on_floor():
		# gentle auto-follow: swing in behind Wren while she runs
		var hv := Vector2(p.velocity.x, p.velocity.z)
		if hv.length() > 4.0:
			var behind2: float = atan2(hv.x, hv.y) + PI
			var diff := absf(angle_difference(yaw, behind2))
			if diff < 2.4:   # don't whip around when she runs at the camera
				var rate := 0.9 * clampf(hv.length() / 11.0, 0.0, 1.0)
				yaw = lerp_angle(yaw, behind2, 1.0 - exp(-rate * delta))
	focus_off = focus_off.lerp(want_focus, 1.0 - exp(-5.0 * delta))

	var tgt := target.global_position + Vector3(0, 1.6, 0) + focus_off
	if mode == "telescope":
		tgt = target.global_position + Vector3(0, 1.5, 0)
	var prev_y := global_position.y
	global_position = global_position.lerp(tgt, 1.0 - exp(-14.0 * delta))
	if mode == "boat":
		# ocean agent: Crankshaw heaves on the swell; ease the camera's height so it glides
		global_position.y = lerpf(prev_y, tgt.y, 1.0 - exp(-2.5 * delta))
	rotation = Vector3(0, yaw, 0)
	pitch_node.rotation.x = pitch

	var want_len := 7.5
	var want_off := Vector3.ZERO
	var want_fov := 70.0
	match mode:
		"aim":
			want_len = 2.4
			want_off = Vector3(0.75, 0.2, 0)
			want_fov = 55.0
		"boat":
			want_len = 15.0     # Crankshaw is ~9 m long
			want_off = Vector3(0, 1.5, 0)
			want_fov = 72.0
		"horse":
			var gal: bool = p.riding.gallop_t > 0.0
			want_len = 10.5 if gal else 9.5
			want_off = Vector3(0, 1.1, 0)
			want_fov = 77.0 if gal else 72.0
		"telescope":
			want_len = 0.01
			want_fov = 14.0
		"glide":
			var gs: float = p.velocity.length()
			want_len = 10.5 + clampf((gs - 12.0) * 0.12, 0.0, 2.5)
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
	# hide Wren when the camera is inside her head (not while a cutscene camera
	# films her: the gameplay spring arm may be squashed against a wall)
	if p and not cine_cam.current:
		p.model.visible = p.model.visible and hit_len > 0.8
