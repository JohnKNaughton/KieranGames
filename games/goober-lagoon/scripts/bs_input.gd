extends RefCounted
## BIOSLOP input (CORE). Raw per-device reads, never the InputMap.
##   const BsInput = preload("res://scripts/bs_input.gd")
##   var inp: Dictionary = BsInput.read(device)   # device -1 = keyboard, 0..7 = pads
## Keys: move (Vector2, y+ = up), fire, fire_p, jump, jump_p, bomb_p, act_p,
##       pause_p, ok_p, back_p, lock (L1 held / keyboard Shift), down (bool),
##       up (bool), left_p, right_p, up_p, down_p (menu edges).
## Edges ("_p") are computed per context: reads inside _physics_process share
## one edge state per physics frame, reads from _process share another, so
## several readers in the same frame all see the same press.
## Fake input for tests and bots: BsInput.press(device, key, frames) holds a key
## (fire, jump, bomb, act, pause, ok, back, lock, left, right, up, down) for N
## physics frames; BsInput.hold(device, key, on) holds until released.
## Devices >= 100 are "virtual" (only fake input), used by tests for 4 players.

const DEADZONE := 0.28

static var _prev := {}      # "ctx|device" -> {key: bool}
static var _cache := {}     # "ctx|device" -> [frame, Dictionary]
static var _fake := {}      # device -> {key: frames_left (-1 = held)}
static var _fake_frame := -1
static var _fake_stick := {}  # device -> Vector2 (tests/bots: an analog stick)


## Fake analog stick for a device (Vector2.ZERO clears it).
static func stick(device: int, v: Vector2) -> void:
	if v == Vector2.ZERO:
		_fake_stick.erase(device)
	else:
		_fake_stick[device] = v


static func press(device: int, key: String, frames: int = 2) -> void:
	if not _fake.has(device):
		_fake[device] = {}
	(_fake[device] as Dictionary)[key] = frames


static func hold(device: int, key: String, on: bool) -> void:
	if not _fake.has(device):
		_fake[device] = {}
	if on:
		(_fake[device] as Dictionary)[key] = -1
	else:
		(_fake[device] as Dictionary).erase(key)


static func clear_fake() -> void:
	_fake.clear()
	_fake_stick.clear()


static func _tick_fake() -> void:
	var f := Engine.get_physics_frames()
	if f == _fake_frame:
		return
	_fake_frame = f
	for d in _fake.keys():
		var m: Dictionary = _fake[d]
		for k in m.keys():
			var n: int = m[k]
			if n > 0:
				n -= 1
				if n == 0:
					m.erase(k)
				else:
					m[k] = n


static func _fk(device: int, key: String) -> bool:
	if not _fake.has(device):
		return false
	return (_fake[device] as Dictionary).has(key)


static func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


static func _btn(device: int, b: JoyButton) -> bool:
	return Input.is_joy_button_pressed(device, b)


static func read(device: int) -> Dictionary:
	if device == -3:   # keyboard + pad 0 together (standalone / solo)
		var a: Dictionary = read(-1)
		var b: Dictionary = read(0)
		var o := {}
		for k in a.keys():
			if a[k] is Vector2:
				o[k] = a[k] if (a[k] as Vector2).length() >= (b[k] as Vector2).length() else b[k]
			else:
				o[k] = bool(a[k]) or bool(b[k])
		return o
	var in_phys := Engine.is_in_physics_frame()
	var ctx := "p" if in_phys else "f"
	var frame: int = Engine.get_physics_frames() if in_phys else Engine.get_process_frames()
	var ck := "%s|%d" % [ctx, device]
	if _cache.has(ck):
		var c: Array = _cache[ck]
		if c[0] == frame:
			return c[1]
	if in_phys:
		_tick_fake()
	var mv := Vector2.ZERO
	var raw := {}
	var real := device >= 0 and device < 100
	if device == -1:
		if _key(KEY_LEFT) or _key(KEY_A):
			mv.x -= 1.0
		if _key(KEY_RIGHT) or _key(KEY_D):
			mv.x += 1.0
		if _key(KEY_UP) or _key(KEY_W):
			mv.y += 1.0
		if _key(KEY_DOWN) or _key(KEY_S):
			mv.y -= 1.0
		raw["fire"] = _key(KEY_J)
		raw["jump"] = _key(KEY_K) or _key(KEY_SPACE)
		raw["bomb"] = _key(KEY_L)
		raw["act"] = _key(KEY_I)
		raw["pause"] = _key(KEY_ENTER) or _key(KEY_ESCAPE) or _key(KEY_P)
		raw["ok"] = _key(KEY_ENTER) or _key(KEY_K) or _key(KEY_SPACE) or _key(KEY_J)
		raw["back"] = _key(KEY_ESCAPE) or _key(KEY_BACKSPACE)
		raw["lock"] = _key(KEY_SHIFT)
	elif real:
		var ax := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), -Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if ax.length() > DEADZONE:
			mv = ax.normalized() * clampf((ax.length() - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)
		if _btn(device, JOY_BUTTON_DPAD_LEFT):
			mv.x = -1.0
		if _btn(device, JOY_BUTTON_DPAD_RIGHT):
			mv.x = 1.0
		if _btn(device, JOY_BUTTON_DPAD_UP):
			mv.y = 1.0
		if _btn(device, JOY_BUTTON_DPAD_DOWN):
			mv.y = -1.0
		raw["fire"] = _btn(device, JOY_BUTTON_X) or _btn(device, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.5
		raw["jump"] = _btn(device, JOY_BUTTON_A)
		raw["bomb"] = _btn(device, JOY_BUTTON_B)
		raw["act"] = _btn(device, JOY_BUTTON_Y)
		raw["pause"] = _btn(device, JOY_BUTTON_START)
		raw["ok"] = _btn(device, JOY_BUTTON_A)
		raw["back"] = _btn(device, JOY_BUTTON_B) or _btn(device, JOY_BUTTON_BACK)
		raw["lock"] = _btn(device, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) > 0.5
	for k in ["fire", "jump", "bomb", "act", "pause", "ok", "back", "lock"]:
		raw[k] = bool(raw.get(k, false)) or _fk(device, k)
	if _fake_stick.has(device):
		mv = _fake_stick[device]
	if _fk(device, "left"):
		mv.x = -1.0
	if _fk(device, "right"):
		mv.x = 1.0
	if _fk(device, "up"):
		mv.y = 1.0
	if _fk(device, "down"):
		mv.y = -1.0
	if mv.length() > 1.0:
		mv = mv.normalized()
	raw["left"] = mv.x < -0.5
	raw["right"] = mv.x > 0.5
	raw["up"] = mv.y > 0.5
	raw["down"] = mv.y < -0.5
	var prev: Dictionary = _prev.get(ck, {})
	var out := {"move": mv, "lock": raw["lock"], "fire": raw["fire"], "jump": raw["jump"],
		"up": raw["up"], "down": raw["down"], "bomb": raw["bomb"]}
	for k in ["fire", "jump", "bomb", "act", "pause", "ok", "back", "left", "right", "up", "down"]:
		out[k + "_p"] = bool(raw[k]) and not bool(prev.get(k, false))
	_prev[ck] = raw
	_cache[ck] = [frame, out]
	return out


## Any pad (or keyboard) that pressed ✕/Enter this frame, -2 if none. For "press to join".
static func any_join() -> int:
	var devs: Array = [-1]
	for d in Input.get_connected_joypads():
		devs.append(int(d))
	for d in devs:
		var i: Dictionary = read(int(d))
		if i["jump_p"] or i["ok_p"]:
			return int(d)
	return -2
