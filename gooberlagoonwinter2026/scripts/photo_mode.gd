extends Node
## PHOTO MODE (photo agent). Freezes the game and gives a free camera within
## RADIUS of Wren. Filters, frames, cheap depth-of-field, Wren poses and a
## time-of-day scrub; the shutter saves a PNG to user://photos/.
##
## Lives as a child of the HUD ("PhotoMode", made by hud.gd). Opened from the
## pause menu's Photos tab or the P key in play.
##
## Controls (keyboard / pad):
##   move        WASD               / left stick
##   look        mouse              / right stick
##   up / down   Space / Shift      / R1 / L1
##   roll        Z / C (X resets)   / "Roll" row
##   zoom (FOV)  wheel or - / =     / L2 / R2
##   options     arrow keys         / d-pad
##   orbit Wren  T (camera keeps looking at her) / Y
##   hide panel  H                  / X
##   shutter     Enter, P or click  / A
##   exit        Esc / Backspace    / B
##
## Public: open() -> bool, close(), take_photo() -> String (await it),
##   save_image(img) -> String, list_photos() -> Array, thumb(path) -> Texture2D,
##   latest_photo() -> String. Static: inst() -> PhotoMode node or null.
## Tab helpers for hud.gd: build_tab(hud), tab_input(hud).

const UI := preload("res://scripts/ui_kit.gd")
const CM := preload("res://scripts/char_models.gd")

const PHOTO_DIR := "user://photos"
const RADIUS := 14.0
const FILTERS := ["Normal", "Sepia Storybook", "Ink Sketch", "Sunset Glow", "Night Cool", "Cel Boost"]
const FRAMES := ["None", "Polaroid", "Storybook", "Film Strip", "Driftwood"]
const POSES := ["As she is", "Wave", "Victory", "Sit", "Laugh", "Thinking"]
const DOFS := ["Off", "Soft", "Strong"]
const ROWS := ["filter", "frame", "pose", "face", "time", "dof", "roll", "fov", "hud", "orbit"]
const ROW_NAMES := ["Filter", "Frame", "Wren's pose", "Wren looks", "Time of day", "Focus blur", "Roll", "Zoom (FOV)", "HUD", "Orbit Wren"]

var active := false
var filter := 0
var frame := 0
var pose := 0
var face_cam := false
var dof := 0
var roll := 0.0
var fov := 60.0
var hide_hud := true
var orbit := false
var row := 0
var tod := 10.0
var panel_hidden := false
var cam_pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var busy := false
var last_path := ""
var gallery_sel := 0          # pause-menu Photos tab: 0 = "Open Photo Mode", 1.. = photos

var _saved := {}
var _rig_saved := {}
var _fx_layer: CanvasLayer
var _fx_rect: ColorRect
var _frame_ctl: Control
var _ui_layer: CanvasLayer
var _panel: PanelContainer
var _rows_box: VBoxContainer
var _help: Label
var _flash: ColorRect
var _toast: Label
var _toast_t := 0.0
var _mouse := Vector2.ZERO
var _wheel := 0.0
var _ev := {}                 # one-shot presses gathered in _input
var _pad_prev := {}
var _pose_t := 0.0
var _thumbs := {}
var cam: Camera3D            # photo mode's own camera (no cutscene letterbox)


static func inst() -> Node:
	if Game.hud == null or not is_instance_valid(Game.hud):
		return null
	return Game.hud.get_node_or_null("PhotoMode")


func _init() -> void:
	name = "PhotoMode"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100       # read input before the HUD does, then swallow it
	_build_ui()


# ====================================================================== open / close

func can_open() -> bool:
	var p = Game.player
	if active or busy or p == null or not is_instance_valid(p) or Game.rig == null:
		return false
	if Game.rig.cine_cam.current:
		return false   # a cutscene owns the camera
	var h = Game.hud
	if h != null and (h.title_open or h.dialog_active):
		return false
	return true


func open() -> bool:
	if not can_open():
		return false
	var p = Game.player
	var rig = Game.rig
	active = true
	_saved = {
		"paused": get_tree().paused,
		"mouse": Input.mouse_mode,
		"hud_vis": Game.hud.visible if Game.hud else true,
		"tod": float(Game.main.time_of_day) if Game.main != null and "time_of_day" in Game.main else -1.0,
		"life_mode": Node.PROCESS_MODE_INHERIT,
	}
	tod = float(_saved["tod"]) if float(_saved["tod"]) >= 0.0 else 10.0
	get_tree().paused = true
	var ct: Transform3D = rig.cam.global_transform
	cam_pos = ct.origin
	var fwd: Vector3 = -ct.basis.z
	yaw = atan2(-fwd.x, -fwd.z)
	pitch = asin(clampf(fwd.y, -1.0, 1.0))
	fov = clampf(rig.cam.fov, 20.0, 100.0)
	roll = 0.0
	pose = 0
	_pose_t = 0.0
	_save_rig(p)
	_saved["player_mode"] = p.process_mode
	p.process_mode = Node.PROCESS_MODE_DISABLED   # nothing animates over the pose while frozen
	var life = p.model.find_child("Life", true, false)
	if life:
		_saved["life_mode"] = life.process_mode
		life.process_mode = Node.PROCESS_MODE_ALWAYS   # keep blinking while frozen
	if cam == null or not is_instance_valid(cam):
		cam = Camera3D.new()
		cam.name = "PhotoCam"
		cam.top_level = true
		cam.far = 1600.0
		rig.add_child(cam)
	cam.attributes = null
	cam.current = true
	_apply_cam()
	_clamp_cam()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ui_layer.visible = true
	_fx_layer.visible = true
	panel_hidden = false
	_refresh_ui()
	_apply_fx()
	Game.clear_buffer()
	_ev.clear()
	UI.play_ui("open")
	return true


func close() -> void:
	if not active:
		return
	active = false
	var p = Game.player
	var rig = Game.rig
	if p != null and is_instance_valid(p):
		p.process_mode = int(_saved.get("player_mode", Node.PROCESS_MODE_INHERIT))
		_restore_rig(p)
		var life = p.model.find_child("Life", true, false)
		if life:
			life.process_mode = int(_saved.get("life_mode", Node.PROCESS_MODE_INHERIT))
			if "emote" in life:
				life.emote = ""
		p.model.position.y = 0.0
	if rig != null and is_instance_valid(rig):
		rig.end_cine()   # gameplay camera current again
	if cam != null and is_instance_valid(cam):
		cam.attributes = null
		cam.current = false
	var t0 := float(_saved.get("tod", -1.0))
	if t0 >= 0.0 and Game.main != null and "time_of_day" in Game.main:
		Game.main.time_of_day = t0
		_sky_now()
	if Game.hud:
		Game.hud.visible = bool(_saved.get("hud_vis", true))
	_ui_layer.visible = false
	_fx_layer.visible = false
	get_tree().paused = bool(_saved.get("paused", false))
	Input.mouse_mode = int(_saved.get("mouse", Input.MOUSE_MODE_CAPTURED))
	if not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.clear_buffer()
	Game.unlock_time = Game.now() + 0.3
	UI.play_ui("close")


func _save_rig(p) -> void:
	_rig_saved.clear()
	for n in [p.model, p.body_pivot, p.arm_l, p.arm_r, p.leg_l, p.leg_r]:
		if n != null and is_instance_valid(n):
			_rig_saved[n] = (n as Node3D).transform


func _restore_rig(_p) -> void:
	for n in _rig_saved:
		if is_instance_valid(n):
			(n as Node3D).transform = _rig_saved[n]


# ====================================================================== input

func _input(event: InputEvent) -> void:
	if not active:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P:
			_ev["hotkey"] = true
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += event.relative
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_wheel -= 1.0
			MOUSE_BUTTON_WHEEL_DOWN:
				_wheel += 1.0
			MOUSE_BUTTON_LEFT:
				_ev["shutter"] = true
			MOUSE_BUTTON_RIGHT:
				_ev["exit"] = true
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_P, KEY_F12:
				_ev["shutter"] = true
			KEY_ESCAPE, KEY_BACKSPACE, KEY_TAB:
				_ev["exit"] = true
			KEY_UP:
				_ev["row_up"] = true
			KEY_DOWN:
				_ev["row_down"] = true
			KEY_LEFT:
				_ev["dec"] = true
			KEY_RIGHT:
				_ev["inc"] = true
			KEY_H:
				_ev["panel"] = true
			KEY_T:
				_ev["orbit"] = true
			KEY_X:
				_ev["roll0"] = true
	elif event is InputEventKey and event.pressed and event.echo:
		match event.physical_keycode:
			KEY_LEFT:
				_ev["dec"] = true
			KEY_RIGHT:
				_ev["inc"] = true
			KEY_UP:
				_ev["row_up"] = true
			KEY_DOWN:
				_ev["row_down"] = true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A:
				_ev["shutter"] = true
			JOY_BUTTON_B, JOY_BUTTON_START:
				_ev["exit"] = true
			JOY_BUTTON_DPAD_UP:
				_ev["row_up"] = true
			JOY_BUTTON_DPAD_DOWN:
				_ev["row_down"] = true
			JOY_BUTTON_DPAD_LEFT:
				_ev["dec"] = true
			JOY_BUTTON_DPAD_RIGHT:
				_ev["inc"] = true
			JOY_BUTTON_X:
				_ev["panel"] = true
			JOY_BUTTON_Y:
				_ev["orbit"] = true


func _pad_axis(axis: JoyAxis) -> float:
	var best := 0.0
	for d in Input.get_connected_joypads():
		var v := Input.get_joy_axis(d, axis)
		if absf(v) > absf(best):
			best = v
	return best if absf(best) > 0.18 else 0.0


func _pad_btn(b: JoyButton) -> bool:
	for d in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(d, b):
			return true
	return false


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 3.0)
	if not active:
		if _ev.get("hotkey", false):
			_ev.erase("hotkey")
			var h = Game.hud
			if h != null and not (h.menu_open or h.map_open or h.title_open or h.dialog_active) and not get_tree().paused and Game.can_act():
				open()
		return
	if Game.player == null or not is_instance_valid(Game.player) or Game.rig == null:
		active = false
		return
	var ev := _ev.duplicate()
	_ev.clear()
	if not busy:
		_handle(ev, delta)
	if not active:
		return
	_apply_pose(delta)
	_apply_cam()
	if Game.hud:
		Game.hud.visible = not hide_hud
	Game.clear_buffer()      # nothing reaches the HUD / player while frozen


func _handle(ev: Dictionary, delta: float) -> void:
	if ev.get("exit", false):
		close()
		return
	if ev.get("shutter", false):
		take_photo()
		return
	if ev.get("panel", false):
		panel_hidden = not panel_hidden
		_refresh_ui()
	if ev.get("orbit", false):
		orbit = not orbit
		_refresh_ui()
	if ev.get("roll0", false):
		roll = 0.0
		_refresh_ui()
	if ev.get("row_up", false):
		row = (row - 1 + ROWS.size()) % ROWS.size()
		UI.play_ui("move")
		_refresh_ui()
	if ev.get("row_down", false):
		row = (row + 1) % ROWS.size()
		UI.play_ui("move")
		_refresh_ui()
	if ev.get("dec", false):
		change(ROWS[row], -1)
	if ev.get("inc", false):
		change(ROWS[row], 1)
	# --- free camera
	var mv := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		mv.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		mv.y += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		mv.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		mv.x += 1.0
	mv += Vector2(_pad_axis(JOY_AXIS_LEFT_X), _pad_axis(JOY_AXIS_LEFT_Y))
	mv = mv.limit_length(1.0)
	var up := 0.0
	if Input.is_physical_key_pressed(KEY_SPACE) or _pad_btn(JOY_BUTTON_RIGHT_SHOULDER):
		up += 1.0
	if Input.is_physical_key_pressed(KEY_SHIFT) or _pad_btn(JOY_BUTTON_LEFT_SHOULDER):
		up -= 1.0
	var look := Vector2(_pad_axis(JOY_AXIS_RIGHT_X), _pad_axis(JOY_AXIS_RIGHT_Y)) * 2.2 * delta
	var sens := 0.0025 * float(Game.settings.get("mouse_sens", 1.0))
	look += _mouse * sens
	_mouse = Vector2.ZERO
	if Game.settings.get("invert_y", false):
		look.y = -look.y
	if Game.settings.get("invert_x", false):
		look.x = -look.x
	var zoom := _wheel * 3.0
	_wheel = 0.0
	if Input.is_physical_key_pressed(KEY_MINUS):
		zoom += 30.0 * delta
	if Input.is_physical_key_pressed(KEY_EQUAL):
		zoom -= 30.0 * delta
	zoom += (_pad_axis(JOY_AXIS_TRIGGER_LEFT) - _pad_axis(JOY_AXIS_TRIGGER_RIGHT)) * 30.0 * delta
	if absf(zoom) > 0.0:
		fov = clampf(fov + zoom, 15.0, 100.0)
		_refresh_ui()
	var rl := 0.0
	if Input.is_physical_key_pressed(KEY_Z):
		rl += 1.0
	if Input.is_physical_key_pressed(KEY_C):
		rl -= 1.0
	if rl != 0.0:
		roll = clampf(roll + rl * 40.0 * delta, -45.0, 45.0)
		_refresh_ui()
	var speed := 5.0 * delta
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var fwd := -b.z
	var right := b.x
	if orbit:
		# orbit: strafe circles round Wren, forward/back dollies in and out
		var c := _wren_center()
		var off := cam_pos - c
		var ang := atan2(off.x, off.z) + mv.x * 1.2 * delta - look.x
		var dist := clampf(Vector2(off.x, off.z).length() + mv.y * speed, 1.2, RADIUS)
		var h := off.y + up * speed - look.y * 3.0
		cam_pos = c + Vector3(sin(ang) * dist, h, cos(ang) * dist)
	else:
		cam_pos += (fwd * -mv.y + right * mv.x) * speed + Vector3.UP * up * speed
		yaw -= look.x
		pitch = clampf(pitch - look.y, -1.45, 1.45)
	_clamp_cam()


func _wren_center() -> Vector3:
	return Game.player.global_position + Vector3(0, 1.0, 0)


func _clamp_cam() -> void:
	var c := _wren_center()
	var off := cam_pos - c
	if off.length() > RADIUS:
		cam_pos = c + off.normalized() * RADIUS
	cam_pos.y = maxf(cam_pos.y, minf(c.y - 1.4, Game.WATER_Y + 0.4))
	if orbit:
		var d := c - cam_pos
		if d.length() > 0.05:
			yaw = atan2(-d.x, -d.z)
			pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _apply_cam() -> void:
	var cc: Camera3D = cam
	cc.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, deg_to_rad(roll))), cam_pos)
	cc.fov = fov
	if dof > 0:
		var ca := cc.attributes as CameraAttributesPractical
		if ca == null:
			ca = CameraAttributesPractical.new()
			cc.attributes = ca
		var d := cam_pos.distance_to(_wren_center())
		ca.dof_blur_far_enabled = true
		ca.dof_blur_far_distance = d + (2.0 if dof == 2 else 4.0)
		ca.dof_blur_far_transition = 3.0 if dof == 2 else 8.0
		ca.dof_blur_near_enabled = d > 2.2
		ca.dof_blur_near_distance = maxf(0.2, d - 1.8)
		ca.dof_blur_near_transition = 1.0
		ca.dof_blur_amount = 0.16 if dof == 2 else 0.08
	else:
		cc.attributes = null


## Change one option row by +-1 (also used by tests).
func change(key: String, dir: int) -> void:
	match key:
		"filter":
			filter = (filter + dir + FILTERS.size()) % FILTERS.size()
		"frame":
			frame = (frame + dir + FRAMES.size()) % FRAMES.size()
		"pose":
			pose = (pose + dir + POSES.size()) % POSES.size()
			_pose_t = 0.0
			if Game.player:
				_restore_rig(Game.player)
				var life = Game.player.model.find_child("Life", true, false)
				if life and "emote" in life:
					life.emote = ""
				Game.player.model.position.y = 0.0
		"face":
			face_cam = not face_cam
			if Game.player:
				_restore_rig(Game.player)
		"time":
			tod = fmod(tod + dir * 1.0 + 24.0, 24.0)
			if Game.main != null and "time_of_day" in Game.main:
				Game.main.time_of_day = tod
				_sky_now()
		"dof":
			dof = (dof + dir + DOFS.size()) % DOFS.size()
		"roll":
			roll = clampf(roll + dir * 5.0, -45.0, 45.0)
		"fov":
			fov = clampf(fov + dir * 5.0, 15.0, 100.0)
		"hud":
			hide_hud = not hide_hud
		"orbit":
			orbit = not orbit
	UI.play_ui("tick")
	_apply_fx()
	_refresh_ui()


func _sky_now() -> void:
	if Game.main != null and Game.main.has_method("_sky_tick"):
		Game.main._sky_tick(0.0)


# ====================================================================== poses

func _apply_pose(delta: float) -> void:
	var p = Game.player
	_pose_t += delta
	var t := _pose_t
	if pose != 0 or face_cam:
		_restore_rig(p)
	if face_cam:
		var d: Vector3 = cam_pos - p.global_position
		if Vector2(d.x, d.z).length() > 0.1:
			p.model.global_rotation.y = atan2(d.x, d.z)
	var arm_l: Node3D = p.arm_l
	var arm_r: Node3D = p.arm_r
	var leg_l: Node3D = p.leg_l
	var leg_r: Node3D = p.leg_r
	var bp: Node3D = p.body_pivot
	match POSES[pose]:
		"Wave":
			arm_r.rotation = Vector3(-2.7, 0.0, 0.35 + sin(t * 9.0) * 0.4)
			arm_l.rotation = Vector3(0.0, 0.0, -0.12)
			bp.rotation.z = -0.05
		"Victory":
			var hop := absf(sin(t * 5.0)) * 0.08
			arm_l.rotation = Vector3(-2.9, 0.0, -0.45)
			arm_r.rotation = Vector3(-2.9, 0.0, 0.45)
			leg_l.rotation = Vector3(0.0, 0.0, -0.12)
			leg_r.rotation = Vector3(0.0, 0.0, 0.12)
			bp.position.y = 0.85 + hop
		"Sit":
			bp.position.y = 0.42
			bp.rotation.x = -0.08
			leg_l.rotation = Vector3(-1.45, 0.0, -0.08)
			leg_r.rotation = Vector3(-1.45, 0.0, 0.08)
			arm_l.rotation = Vector3(-0.35, 0.0, -0.35)
			arm_r.rotation = Vector3(-0.35, 0.0, 0.35)
		"Laugh":
			var life = p.model.find_child("Life", true, false)
			if life and life.has_method("play") and str(life.get("emote")) != "laugh":
				life.play("laugh", 9999.0)
			arm_l.rotation = Vector3(-0.7, 0.0, -0.55)
			arm_r.rotation = Vector3(-0.7, 0.0, 0.55)
			bp.rotation.x = 0.08 + sin(t * 16.0) * 0.04
			bp.position.y = 0.85 + absf(sin(t * 16.0)) * 0.04
		"Thinking":
			arm_r.rotation = Vector3(-2.2, 0.0, -0.75)
			arm_l.rotation = Vector3(-0.9, 0.0, 0.7)
			bp.rotation.z = 0.06
			bp.rotation.x = 0.04


# ====================================================================== shutter

## Hide the panel, grab the frame, save it. Returns the path ("" if the
## viewport can't render, e.g. headless). Await it.
func take_photo() -> String:
	if busy:
		return ""
	busy = true
	var was := _panel.visible
	_panel.visible = false
	_help.visible = false
	_toast.visible = false
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var tex := get_viewport().get_texture()
		if tex != null:
			img = tex.get_image()
	else:
		await get_tree().process_frame
	_panel.visible = was and not panel_hidden
	_help.visible = not panel_hidden
	_toast.visible = true
	var path := ""
	if img != null and not img.is_empty():
		path = save_image(img)
	_flash.color.a = 0.9
	UI.play_ui("confirm")
	if path != "":
		show_toast("Saved!  (Pause menu > Photos)")
	else:
		show_toast("Click! (couldn't save the picture here)")
	busy = false
	return path


## Write `img` as user://photos/zaa_<timestamp>.png. Returns the path or "".
func save_image(img: Image) -> String:
	if img == null or img.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PHOTO_DIR))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "%s/zaa_%s.png" % [PHOTO_DIR, stamp]
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s/zaa_%s_%d.png" % [PHOTO_DIR, stamp, n]
		n += 1
	if img.save_png(path) != OK:
		return ""
	last_path = path
	Game.flags["photo_last"] = path
	Game.flags["photos_taken"] = int(Game.flags.get("photos_taken", 0)) + 1
	Game.request_save()
	_thumbs.erase(path)
	return path


func list_photos() -> Array:
	var out: Array = []
	var d := DirAccess.open(PHOTO_DIR)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".png"):
			out.append(PHOTO_DIR + "/" + f)
	out.sort()
	out.reverse()   # newest first (timestamped names sort by time)
	return out


func latest_photo() -> String:
	var lp := str(Game.flags.get("photo_last", ""))
	if lp != "" and FileAccess.file_exists(lp):
		return lp
	var all := list_photos()
	return str(all[0]) if not all.is_empty() else ""


## Small cached texture of a saved photo (null if it can't be read).
func thumb(path: String, w: int = 320) -> Texture2D:
	var key := "%s@%d" % [path, w]
	if _thumbs.has(key):
		return _thumbs[key]
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	var h := maxi(1, int(float(w) * img.get_height() / maxf(1.0, img.get_width())))
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var tex := ImageTexture.create_from_image(img)
	_thumbs[key] = tex
	return tex


func show_toast(text: String, dur: float = 2.2) -> void:
	_toast.text = text
	_toast_t = dur
	_toast.modulate.a = 1.0


# ====================================================================== UI

func _build_ui() -> void:
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 8              # over the world, under the HUD (10)
	_fx_layer.visible = false
	add_child(_fx_layer)
	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FX_SHADER
	sm.shader = sh
	_fx_rect.material = sm
	_fx_layer.add_child(_fx_rect)
	_frame_ctl = FrameDraw.new()
	_frame_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.add_child(_frame_ctl)
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 30
	_ui_layer.visible = false
	add_child(_ui_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.07, 0.18, 0.82), UI.GOLD, 16, 3, 16))
	UI.anchor(_panel, 1, 0, -400, 24, 376, 0)
	root.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_panel.add_child(vb)
	var ttl := UI.label("PHOTO MODE", 26, UI.GOLD, 6, UI.font_title())
	vb.add_child(ttl)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 0)
	vb.add_child(_rows_box)
	for i in ROWS.size():
		var l := UI.label("", 19, Color.WHITE, 5)
		l.custom_minimum_size = Vector2(340, 30)
		_rows_box.add_child(l)
	_help = UI.label("", 16, UI.CREAM, 5)
	UI.anchor(_help, 0, 0, 24, 20, 1100, 112)
	root.add_child(_help)
	_toast = UI.label("", 30, UI.GOLD_SOFT, 8)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(_toast, 0.5, 0, -400, 60, 800, 50)
	_toast.modulate.a = 0.0
	root.add_child(_toast)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)


func _value(key: String) -> String:
	match key:
		"filter":
			return FILTERS[filter]
		"frame":
			return FRAMES[frame]
		"pose":
			return POSES[pose]
		"face":
			return "At the camera" if face_cam else "Her own way"
		"time":
			var hh := int(tod) % 24
			return "%d:%02d %s" % [(hh + 11) % 12 + 1, int(fmod(tod, 1.0) * 60.0), "am" if hh < 12 else "pm"]
		"dof":
			return DOFS[dof]
		"roll":
			return "%d°" % int(round(roll))
		"fov":
			return "%d°" % int(round(fov))
		"hud":
			return "Hidden" if hide_hud else "Shown"
		"orbit":
			return "On" if orbit else "Off"
	return ""


func _refresh_ui() -> void:
	if _rows_box == null:
		return
	_panel.visible = active and not panel_hidden and not busy
	_help.visible = active and not panel_hidden
	for i in ROWS.size():
		var l: Label = _rows_box.get_child(i)
		var sel := i == row
		l.text = ("▸ " if sel else "   ") + "%s:  ‹ %s ›" % [ROW_NAMES[i], _value(ROWS[i])]
		l.label_settings.font_color = UI.GOLD if sel else Color.WHITE
	if Game.using_pad:
		_help.text = "Left stick move · Right stick look · R1/L1 up/down · L2/R2 zoom\nD-pad options · Y orbit Wren · X hide panel\nA take photo · B exit"
	else:
		_help.text = "WASD move · Mouse look · Space/Shift up/down · Wheel or -/= zoom · Z/C roll (X resets)\nArrow keys options · T orbit Wren · H hide panel\nEnter / P / click take photo · Esc exit"


func _apply_fx() -> void:
	var sm := _fx_rect.material as ShaderMaterial
	sm.set_shader_parameter("mode", filter)
	_fx_rect.visible = filter != 0
	_frame_ctl.set("style", frame)
	_frame_ctl.queue_redraw()


class FrameDraw extends Control:
	var style := 0

	func _draw() -> void:
		var s := size
		match style:
			1:   # polaroid: white card, thick chin
				var c := Color("fbf8f0")
				draw_rect(Rect2(0, 0, s.x, 34), c)
				draw_rect(Rect2(0, 0, 34, s.y), c)
				draw_rect(Rect2(s.x - 34, 0, 34, s.y), c)
				draw_rect(Rect2(0, s.y - 120, s.x, 120), c)
				draw_rect(Rect2(34, 34, s.x - 68, s.y - 154), Color(0, 0, 0, 0.25), false, 2.0)
				var f := preload("res://scripts/ui_kit.gd").font_title()
				var cap := "Wren's adventure  ·  " + Time.get_date_string_from_system()
				draw_string(f, Vector2(60, s.y - 46), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("3a3550"))
			2:   # storybook: navy page edge, double gold rule, corner flourishes
				var nv := Color("1b2350")
				var gd := Color("ffd23f")
				draw_rect(Rect2(0, 0, s.x, 26), nv)
				draw_rect(Rect2(0, s.y - 26, s.x, 26), nv)
				draw_rect(Rect2(0, 0, 26, s.y), nv)
				draw_rect(Rect2(s.x - 26, 0, 26, s.y), nv)
				draw_rect(Rect2(30, 30, s.x - 60, s.y - 60), gd, false, 4.0)
				draw_rect(Rect2(40, 40, s.x - 80, s.y - 80), gd, false, 1.5)
				for cx in [46.0, s.x - 46.0]:
					for cy in [46.0, s.y - 46.0]:
						draw_circle(Vector2(cx, cy), 14.0, gd)
						draw_circle(Vector2(cx, cy), 8.0, nv)
						draw_circle(Vector2(cx, cy), 3.5, gd)
			3:   # film strip
				var bk := Color(0.06, 0.05, 0.07)
				draw_rect(Rect2(0, 0, s.x, 64), bk)
				draw_rect(Rect2(0, s.y - 64, s.x, 64), bk)
				var x := 18.0
				while x < s.x:
					draw_rect(Rect2(x, 20, 26, 24), Color("f4efe2"))
					draw_rect(Rect2(x, s.y - 44, 26, 24), Color("f4efe2"))
					x += 56.0
			4:   # driftwood: warm planks with nail heads
				var wd := Color("a8743f")
				var dk := Color("6b4423")
				for r in [Rect2(0, 0, s.x, 40), Rect2(0, s.y - 40, s.x, 40), Rect2(0, 0, 40, s.y), Rect2(s.x - 40, 0, 40, s.y)]:
					draw_rect(r, wd)
					draw_rect(r, dk, false, 3.0)
				for cx in [20.0, s.x - 20.0]:
					for cy in [20.0, s.y - 20.0]:
						draw_circle(Vector2(cx, cy), 6.0, Color("d8c8a0"))
						draw_circle(Vector2(cx, cy), 6.0, dk, false, 1.5)


const FX_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform int mode = 0;

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float edge(vec2 uv, vec2 px) {
	float tl = lum(texture(screen_tex, uv + px * vec2(-1.0, -1.0)).rgb);
	float t  = lum(texture(screen_tex, uv + px * vec2( 0.0, -1.0)).rgb);
	float tr = lum(texture(screen_tex, uv + px * vec2( 1.0, -1.0)).rgb);
	float l  = lum(texture(screen_tex, uv + px * vec2(-1.0,  0.0)).rgb);
	float r  = lum(texture(screen_tex, uv + px * vec2( 1.0,  0.0)).rgb);
	float bl = lum(texture(screen_tex, uv + px * vec2(-1.0,  1.0)).rgb);
	float b  = lum(texture(screen_tex, uv + px * vec2( 0.0,  1.0)).rgb);
	float br = lum(texture(screen_tex, uv + px * vec2( 1.0,  1.0)).rgb);
	float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
	float gy = -tl - 2.0 * t - tr + bl + 2.0 * b + br;
	return sqrt(gx * gx + gy * gy);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(screen_tex, uv).rgb;
	vec2 px = SCREEN_PIXEL_SIZE * 1.4;
	float vig = smoothstep(0.95, 0.35, length(uv - 0.5) * 1.25);
	if (mode == 1) {          // sepia storybook
		float y = lum(c);
		vec3 sep = vec3(y * 1.07 + 0.06, y * 0.88 + 0.04, y * 0.66 + 0.02);
		vec3 soft = textureLod(screen_tex, uv, 1.5).rgb;
		sep = mix(sep, vec3(lum(soft) * 1.07 + 0.06, lum(soft) * 0.88 + 0.04, lum(soft) * 0.66), 0.35);
		float grain = (hash(floor(FRAGCOORD.xy * 0.7)) - 0.5) * 0.06;
		c = mix(vec3(0.33, 0.22, 0.12), sep + grain, 0.35 + 0.65 * vig);
	} else if (mode == 2) {   // ink sketch on paper
		float e = edge(uv, px);
		float y = lum(c);
		vec3 paper = vec3(0.97, 0.94, 0.86) - (hash(floor(FRAGCOORD.xy * 0.5)) * 0.04);
		float hatch = 0.0;
		float d1 = mod(FRAGCOORD.x + FRAGCOORD.y, 7.0);
		float d2 = mod(FRAGCOORD.x - FRAGCOORD.y, 7.0);
		if (y < 0.55 && d1 < 1.2) { hatch = 0.55; }
		if (y < 0.3 && d2 < 1.2) { hatch = 0.8; }
		float ink = clamp(smoothstep(0.18, 0.5, e) + hatch, 0.0, 1.0);
		c = mix(paper, vec3(0.13, 0.12, 0.2), ink * 0.85);
	} else if (mode == 3) {   // sunset glow
		vec3 glow = textureLod(screen_tex, uv, 4.0).rgb;
		c = c * vec3(1.18, 0.96, 0.78) + glow * vec3(0.35, 0.18, 0.06);
		c += vec3(0.22, 0.08, 0.10) * (1.0 - uv.y) * 0.6;
		c = mix(c * vec3(0.7, 0.45, 0.45), c, vig);
	} else if (mode == 4) {   // night-vision-ish cool tint
		float y = lum(c);
		c = vec3(0.25, 0.75, 0.95) * pow(y, 0.8) * 1.25 + vec3(0.0, 0.05, 0.08);
		c *= 0.88 + 0.12 * step(0.5, fract(FRAGCOORD.y * 0.5));
		c += (hash(FRAGCOORD.xy + vec2(TIME)) - 0.5) * 0.05;
		c *= 0.35 + 0.65 * vig;
	} else if (mode == 5) {   // cel-shading boost: punchy colour, banded light, ink lines
		float y = lum(c);
		c = mix(vec3(y), c, 1.45);
		c = floor(c * 5.0 + 0.5) / 5.0;
		float e = edge(uv, SCREEN_PIXEL_SIZE);
		c = mix(c, vec3(0.08, 0.05, 0.12), smoothstep(0.3, 0.7, e));
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""


# ====================================================================== pause-menu tab (hud.gd)

## Build the Photos tab into hud.menu_content. Returns the footer items.
static func build_tab(hud) -> Array:
	var pm = inst()
	var parent: Control = hud.menu_content
	if pm == null:
		parent.add_child(UI.label("Photo mode isn't available right now.", 24, UI.DIM, 5))
		return [["cancel", "Close"]]
	var photos: Array = pm.list_photos()
	pm.gallery_sel = clampi(pm.gallery_sel, 0, photos.size())
	var open_row = load("res://scripts/ui_widgets.gd").ListRow.new()
	open_row.text = "📷  Open Photo Mode"
	open_row.fs = 26
	open_row.selected = pm.gallery_sel == 0
	open_row.position = Vector2(20, 4)
	open_row.size = Vector2(440, 54)
	open_row.clicked.connect(func() -> void:
		pm.gallery_sel = 0
		_open_from_menu(hud))
	parent.add_child(open_row)
	var hint := UI.label("Freeze time and frame the moment.\nHotkey in play: P", 17, UI.DIM, 4)
	hint.position = Vector2(30, 62)
	parent.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.position = Vector2(20, 120)
	parent.add_child(grid)
	var shown := mini(photos.size(), 12)
	var first := 0
	if pm.gallery_sel > 12:
		first = pm.gallery_sel - 12
		shown = mini(photos.size() - first, 12)
	for i in shown:
		var idx := first + i
		var cell := PanelContainer.new()
		var on: bool = pm.gallery_sel == idx + 1
		var sb := UI.panel(Color(1, 1, 1, 0.06), UI.GOLD if on else Color(1, 1, 1, 0.15), 8, 3 if on else 1, 4)
		sb.shadow_size = 0
		cell.add_theme_stylebox_override("panel", sb)
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(136, 77)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.texture = pm.thumb(str(photos[idx]), 240)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(tr)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				pm.gallery_sel = idx + 1
				hud._build_tab())
		grid.add_child(cell)
	if photos.is_empty():
		var none := UI.label("No photos yet. Open Photo Mode and say cheese!", 20, UI.DIM, 4)
		none.position = Vector2(30, 140)
		parent.add_child(none)
	# big preview on the right
	var pv := PanelContainer.new()
	var psb := UI.panel(Color("fbf8f0"), UI.INK, 6, 2, 12)
	pv.add_theme_stylebox_override("panel", psb)
	pv.position = Vector2(500, 10)
	pv.size = Vector2(700, 460)
	parent.add_child(pv)
	var pvb := VBoxContainer.new()
	pv.add_child(pvb)
	var big := TextureRect.new()
	big.custom_minimum_size = Vector2(676, 380)
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pvb.add_child(big)
	var cap := UI.label("", 18, Color("3a3550"), 0)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvb.add_child(cap)
	var sel_path := ""
	if pm.gallery_sel > 0 and pm.gallery_sel <= photos.size():
		sel_path = str(photos[pm.gallery_sel - 1])
	elif not photos.is_empty():
		sel_path = str(photos[0])
	if sel_path != "":
		big.texture = pm.thumb(sel_path, 960)
		var nm := sel_path.get_file().trim_suffix(".png").replace("zaa_", "")
		var star := "   ★ in the house photo frame" if str(Game.flags.get("photo_frame", "")) == sel_path else ""
		cap.text = "Photo %d of %d  ·  %s%s" % [maxi(1, pm.gallery_sel), photos.size(), nm.replace("_", "  "), star]
	else:
		cap.text = "Your photos will show up here."
	var where := UI.label("Saved in: " + ProjectSettings.globalize_path(PHOTO_DIR), 14, UI.DIM, 3)
	where.position = Vector2(500, 486)
	parent.add_child(where)
	if pm.gallery_sel == 0:
		return [["nav", "Choose"], ["confirm", "Open Photo Mode"], ["tab_prev", ""], ["tab_next", "Tabs"], ["cancel", "Close"]]
	return [["nav", "Choose"], ["confirm", "Hang in Wren's photo frame"], ["tab_prev", ""], ["tab_next", "Tabs"], ["cancel", "Close"]]


static func _open_from_menu(hud) -> void:
	var pm = inst()
	if pm == null:
		return
	hud._close_overlays()
	if not pm.open():
		hud.toast("Photo mode isn't available right now.")


## Photos tab input (called from hud._menu_input).
static func tab_input(hud) -> void:
	var pm = inst()
	if pm == null:
		return
	var n: int = pm.list_photos().size()
	if hud._navp("nav_up"):
		pm.gallery_sel = (pm.gallery_sel - 1 + n + 1) % (n + 1)
		UI.play_ui("move")
		hud._build_tab()
	elif hud._navp("nav_down"):
		pm.gallery_sel = (pm.gallery_sel + 1) % (n + 1)
		UI.play_ui("move")
		hud._build_tab()
	elif Game.pressed("confirm"):
		if pm.gallery_sel == 0:
			UI.play_ui("confirm")
			_open_from_menu(hud)
		else:
			var photos: Array = pm.list_photos()
			if pm.gallery_sel - 1 < photos.size():
				Game.flags["photo_frame"] = str(photos[pm.gallery_sel - 1])
				Game.request_save()
				UI.play_ui("confirm")
				hud.toast("Hung in the photo frame in Wren's house!")
				hud._build_tab()
