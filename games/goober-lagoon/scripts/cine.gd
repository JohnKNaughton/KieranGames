extends RefCounted
## CINEMATICS kit (cine agent). One shared helper so every story cutscene is
## staged the same way: framed shots, slow dollies / orbits, hard cuts, the
## Wind Waker "dramatic zoom" on a reaction face, shakes, slow-mo, flashes,
## colour grades and stingers, plus HOLD-TO-SKIP.
##
##   const Cine = preload("res://scripts/cine.gd")
##   Cine.begin(self)                  # once per cutscene (nests safely)
##   Cine.shot(pos, look, 50.0)        # hard cut
##   Cine.dolly(a, b, look_a, look_b, 6.0)    # slow camera move (non-blocking)
##   Cine.orbit(center, r, h, a0, a1, 8.0)    # slow arc around a point (non-blocking)
##   Cine.track(node)                  # keep looking at a moving node
##   Cine.face(model)                  # dramatic zoom on a face (non-blocking)
##   await Cine.hold(1.2)              # a beat (returns at once while skipping)
##   Cine.shake(0.4, 0.6) / Cine.slowmo(0.3, 0.8) / Cine.flash() / Cine.grade(c, a)
##   Cine.sting("victory")             # Music.stinger, quiet while skipping
##   Cine.end()                        # ALWAYS: restores the gameplay camera
##
## The letterbox bars come for free: hud.gd shows them while the cutscene
## camera is current.
##
## SKIP (user design: any viewing, including the first): hold {skip}
## (Backspace / B / ○) for ~1 s during a cutscene; a small ring in the top
## right corner fills while held. Then holds return at once, the world runs
## at 4x, dialog lines auto-advance (choices still wait for the player) and
## the camera jumps to the end of its move. Every cutscene still runs its own
## code to the end, so no story state is skipped.
## Safety: if the cutscene's owner node is freed mid-scene, end() runs itself.

const Fx = preload("res://scripts/fx.gd")
const CM = preload("res://scripts/char_models.gd")

static var _dir: Director = null


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _d() -> Director:
	if _dir != null and is_instance_valid(_dir):
		return _dir
	var tree := _tree()
	if tree == null:
		return null
	_dir = Director.new()
	_dir.name = "CineDirector"
	tree.root.add_child(_dir)
	return _dir


static func _rig():
	if Game.rig != null and is_instance_valid(Game.rig):
		return Game.rig
	return null


static func _cam() -> Camera3D:
	var r = _rig()
	if r == null:
		return null
	return r.cine_cam


# ------------------------------------------------------------------ lifetime

## Start a cutscene. `who` (optional): if it is freed before end(), the
## director cleans up on its own (no stuck camera).
static func begin(who: Node = null) -> void:
	var d := _d()
	if d == null:
		return
	d.depth += 1
	if d.depth == 1:
		d.start(who)


## Finish a cutscene: stop camera moves, restore the gameplay camera, fov,
## time scale and grade. Safe to call when nothing is running.
## keep_cam: leave the cutscene camera where it is (a fade or the next
## cutscene takes over right away, e.g. the rescue handing over to ending.gd).
static func end(keep_cam: bool = false) -> void:
	var d := _d()
	if d == null or d.depth <= 0:
		return
	d.depth -= 1
	if d.depth == 0:
		d.finish(keep_cam)


## The world is about to reload (Continue, Load Runs, Reset island, Quit to
## title): drop any cutscene in progress. The director lives on the tree root,
## so it would outlast the reload with its depth, lock and camera moves still
## running, and the script that would end() it never resumes. The caller
## resets Game's lock count itself.
static func abort() -> void:
	if _dir != null and is_instance_valid(_dir):
		if _dir.ts_owned:
			Engine.time_scale = 1.0
		_dir.queue_free()
	_dir = null


static func active() -> bool:
	return _dir != null and is_instance_valid(_dir) and _dir.depth > 0


static func skipping() -> bool:
	return active() and _dir.skipping


# ------------------------------------------------------------------ camera

## Hard cut to a framed shot.
static func shot(pos: Vector3, look: Vector3, fov: float = 55.0) -> void:
	var d := _d()
	var r = _rig()
	if d == null or r == null:
		return
	d.stop_moves()
	d.track_node = null
	var dv := look - pos
	if dv.length() < 0.05 or absf(dv.normalized().y) > 0.995:
		look += Vector3(0, 0, 0.3)
	r.cine(pos, look)
	d.look = look
	r.cine_cam.fov = fov


## Slow camera move from a to b, looking from look_a to look_b. Non-blocking;
## pair with `await Cine.hold(t)` or a Game.say(). fov_b < 0 keeps fov_a.
static func dolly(a: Vector3, b: Vector3, look_a: Vector3, look_b: Vector3, dur: float, fov_a: float = 55.0, fov_b: float = -1.0) -> void:
	var d := _d()
	var r = _rig()
	if d == null or r == null:
		return
	shot(a, look_a, fov_a)
	var fb := fov_a if fov_b < 0.0 else fov_b
	d.move(func(k: float) -> void:
		var cam: Camera3D = r.cine_cam
		cam.global_position = a.lerp(b, k)
		d.look = look_a.lerp(look_b, k)
		cam.fov = lerpf(fov_a, fb, k)
	, dur)


## Glide from wherever the cutscene camera is now to a new framing.
static func push(b: Vector3, look_b: Vector3, dur: float, fov_b: float = -1.0) -> void:
	var c := _cam()
	if c == null:
		return
	var d := _d()
	if not c.current:
		shot(b, look_b, 55.0 if fov_b < 0.0 else fov_b)
		return
	dolly(c.global_position, b, d.look, look_b, dur, c.fov, fov_b)


## Arc around `center` at radius r, height h, from angle a0 to a1 (radians,
## 0 = +Z side). Looks at center + look_h. Non-blocking.
static func orbit(center: Vector3, r: float, h: float, a0: float, a1: float, dur: float, fov: float = 55.0, look_h: float = 0.0) -> void:
	var d := _d()
	var rig = _rig()
	if d == null or rig == null:
		return
	var lk := center + Vector3(0, look_h, 0)
	shot(center + Vector3(sin(a0) * r, h, cos(a0) * r), lk, fov)
	d.move(func(k: float) -> void:
		var a := lerpf(a0, a1, k)
		rig.cine_cam.global_position = center + Vector3(sin(a) * r, h, cos(a) * r)
		d.look = lk
	, dur, Tween.TRANS_LINEAR)


## Keep the camera aimed at a moving node (plus an offset). null stops it.
## Call after shot()/dolly() (a new shot clears tracking).
static func track(node: Node3D, off: Vector3 = Vector3.ZERO) -> void:
	var d := _d()
	if d == null:
		return
	d.track_node = node
	d.track_off = off


## Wind Waker dramatic zoom: cut in front of a character's face, then punch
## the lens in fast. `model` faces +Z (Wren's model, NPC models). Non-blocking.
static func face(model: Node3D, dist: float = 2.6, head_h: float = 1.25, side: float = 0.5, emote: String = "") -> void:
	if model == null or not is_instance_valid(model):
		return
	var fwd := model.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.BACK
	var right := fwd.cross(Vector3.UP).normalized()
	var s := model.global_basis.get_scale().y
	# (tuned from screenshots: the chibi eyes sit ~0.35 above the old head_h)
	var head := model.global_position + Vector3(0, (head_h + 0.35) * s, 0)
	var pos := head + fwd * dist * 1.35 * s + right * side * s + Vector3(0, 0.1 * s, 0)
	shot(pos, head, 46.0)
	var d := _d()
	var rig = _rig()
	if d != null and rig != null:
		d.move(func(k: float) -> void:
			rig.cine_cam.fov = lerpf(46.0, 31.0, k)
		, 0.32, Tween.TRANS_EXPO, Tween.EASE_OUT)
	if emote != "":
		CM.emote(model, emote)


## Over-the-shoulder: camera behind `viewer` (usually Wren), looking past
## her at `subject` (+ look_h up), with a slow push in. Non-blocking.
static func ots(subject: Node3D, viewer: Node3D, look_h: float = 1.5, back: float = 3.2, side: float = 1.1, h: float = 2.0, fov: float = 50.0) -> void:
	if subject == null or viewer == null or not is_instance_valid(subject) or not is_instance_valid(viewer):
		return
	var sp := subject.global_position + Vector3(0, look_h, 0)
	var vp := viewer.global_position
	var dir := Vector3(sp.x - vp.x, 0, sp.z - vp.z)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD
	var right := dir.cross(Vector3.UP).normalized()
	var a := vp - dir * back + right * side + Vector3(0, h, 0)
	var b := vp - dir * (back - 0.8) + right * side * 0.9 + Vector3(0, h - 0.1, 0)
	dolly(a, b, sp, sp, 6.0, fov, fov - 6.0)


## Low wide angle on a big subject from `dist` away on the viewer's side,
## tilting up slowly (bosses rising, reveals). Non-blocking.
static func low_wide(subject: Node3D, viewer: Node3D, dist: float = 14.0, look_h: float = 2.5, tilt: float = 3.0, fov: float = 60.0) -> void:
	if subject == null or not is_instance_valid(subject):
		return
	var sp := subject.global_position
	var vp := viewer.global_position if viewer != null and is_instance_valid(viewer) else sp + Vector3(0, 0, dist)
	var dir := Vector3(vp.x - sp.x, 0, vp.z - sp.z)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.BACK
	var right := dir.cross(Vector3.UP).normalized()
	var a := sp + dir * dist + right * dist * 0.35 + Vector3(0, 0.9, 0)
	var b := sp + dir * (dist - 2.0) + right * dist * 0.3 + Vector3(0, 1.3, 0)
	dolly(a, b, sp + Vector3(0, look_h, 0), sp + Vector3(0, look_h + tilt, 0), 5.0, fov, fov - 6.0)


## Speaker-driven camera: while dialog plays, cut to a new shot whenever the
## speaker changes. `shots` maps a speaker name (exact, or a prefix such as
## "Old Rudder" for "Old Rudder (from the shore)") to a Callable that frames
## the shot; "*" is the fallback. Cleared by end() or auto({}).
static func auto(shots: Dictionary) -> void:
	var d := _d()
	if d == null:
		return
	d.auto_map = shots
	d.auto_spk = ""


## Boss-fight dialog staging (the Keeps): the boss's lines over Wren's
## shoulder, narration on a low wide angle with a rumble, Wren (and Squall,
## who rides on her) in close-up. `names` = the boss's speaker names.
static func boss_auto(boss: Node3D, names: Array, dist: float = 14.0, look_h: float = 2.5) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var m: Dictionary = {}
	var on_boss := func() -> void:
		ots(boss, p, look_h, 3.4, 1.2, 1.9, 52.0)
	for n in names:
		m[str(n)] = on_boss
	m["★"] = func() -> void:
		low_wide(boss, p, dist, look_h)
		shake(0.25, 0.5)
	m["Wren"] = func() -> void:
		if boss != null and is_instance_valid(boss):
			turn(p.model, boss.global_position)
		face(p.model, 2.4, 1.15, 0.45)
	m["Squall"] = func() -> void:
		face(p.model, 2.6, 1.25, -0.6)
	m["*"] = on_boss
	auto(m)


## After a Keep falls, outside its gate: the narration looks up at the Keep
## (`look_at`, e.g. its evil eye), Wren gets close-ups, everyone else a slow
## orbit around her.
static func keep_auto(look_at_pos: Vector3) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var wp: Vector3 = p.global_position
	var dir := Vector3(look_at_pos.x - wp.x, 0, look_at_pos.z - wp.z)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD
	var right := dir.cross(Vector3.UP).normalized()
	turn(p.model, look_at_pos)
	var narr := func() -> void:
		dolly(wp - dir * 4.0 + right * 1.5 + Vector3(0, 1.0, 0), wp - dir * 2.5 + right * 1.0 + Vector3(0, 0.8, 0), look_at_pos + Vector3(0, -3, 0), look_at_pos, 7.0, 55.0, 46.0)
	var wren := func() -> void:
		face(p.model, 2.4, 1.15, 0.45)
	var a0 := atan2(-dir.x, -dir.z)
	var others := func() -> void:
		orbit(wp, 4.8, 1.8, a0 + 0.5, a0 + 1.2, 10.0, 50.0, 1.4)
	auto({"★": narr, "Wren": wren, "*": others})


## First steps inside a Keep: a high establishing shot looking deeper in
## (`forward`), easing down behind Wren. Non-blocking.
static func establish(forward: Vector3) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var f := Vector3(forward.x, 0, forward.z)
	f = f.normalized() if f.length() > 0.05 else Vector3.FORWARD
	var wp: Vector3 = p.global_position
	turn(p.model, wp + f * 10.0)
	dolly(wp - f * 3.0 + Vector3(0, 9.0, 0), wp - f * 5.5 + Vector3(0, 2.6, 0), wp + f * 40.0 + Vector3(0, 4, 0), wp + f * 30.0 + Vector3(0, 2, 0), 6.0, 62.0, 55.0)


## A beat. Returns at once while skipping. Game time (slow-mo stretches it).
static func hold(sec: float) -> void:
	var tree := _tree()
	if tree == null:
		return
	var t0 := Time.get_ticks_msec()
	var t := 0.0
	while t < sec:
		if skipping():
			return
		await tree.process_frame
		t += tree.root.get_process_delta_time()
		if Time.get_ticks_msec() - t0 > int(sec * 8000.0) + 2000:
			return   # never hang (paused tree, broken delta)


# ------------------------------------------------------------------ effects

## Shake whichever camera is live.
static func shake(mag: float = 0.35, dur: float = 0.5) -> void:
	var r = _rig()
	if r == null:
		return
	var c: Camera3D = r.cine_cam if r.cine_cam.current else r.cam
	if c != null:
		Fx._shake(c, mag, dur)
	Game.rumble(clampf(mag, 0.0, 1.0), clampf(mag * 1.5, 0.0, 1.0), dur)


## Slow motion for `real_sec` real seconds. No-op headless / while skipping.
static func slowmo(scale: float = 0.3, real_sec: float = 0.8) -> void:
	var d := _d()
	if d == null or skipping() or DisplayServer.get_name() == "headless":
		return
	d.slow(scale, real_sec)


## Full-screen flash (white by default), fading out over `dur`.
static func flash(c: Color = Color(1, 1, 1), peak: float = 0.8, dur: float = 0.5) -> void:
	var d := _d()
	if d == null:
		return
	d.flash(c, peak, dur)
	if Game.main != null and is_instance_valid(Game.main) and "flash" in Game.main:
		Game.main.flash = 1.0   # lightning-style ambient pop on the world


## Tint the whole picture toward `c` at strength `a` (0 clears) over `dur`.
## Cleared automatically by end().
static func grade(c: Color, a: float, dur: float = 1.0) -> void:
	var d := _d()
	if d == null:
		return
	d.grade(c, a, dur)


## Music stinger (quiet while skipping, so a skip doesn't machine-gun jingles).
static func sting(name: String) -> void:
	if skipping():
		return
	Music.stinger(name)


## Turn a character model (faces +Z) toward a world point, yaw only.
static func turn(model: Node3D, at: Vector3) -> void:
	if model == null or not is_instance_valid(model):
		return
	var to := at - model.global_position
	to.y = 0.0
	if to.length() < 0.01:
		return
	var want := atan2(to.x, to.z)
	var par := model.get_parent() as Node3D
	model.rotation.y = want - (par.global_rotation.y if par != null else 0.0)


## Emote helper that tolerates null / freed models.
static func emote(model: Node, kind: String, dur: float = -1.0) -> void:
	if model != null and is_instance_valid(model):
		CM.emote(model, kind, dur)


# ====================================================================== director

class Director extends Node:
	var depth := 0
	var owner_ref: WeakRef = null
	var has_owner := false
	var skipping := false
	var hold_t := 0.0
	var last_ms := 0
	var tw: Tween = null
	var look := Vector3.ZERO
	var track_node: Node3D = null
	var track_off := Vector3.ZERO
	var ts_owned := false
	var slow_until := 0
	var adv_frames := 0
	var layer: CanvasLayer
	var grade_rect: ColorRect
	var flash_rect: ColorRect
	var hint: Label
	var ring: Control
	var ring_k := 0.0
	var grade_tw: Tween = null
	var locked := false
	var auto_map: Dictionary = {}
	var auto_spk := ""

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		layer = CanvasLayer.new()
		layer.layer = 85
		add_child(layer)
		grade_rect = _rect(Color(0, 0, 0, 0))
		flash_rect = _rect(Color(1, 1, 1, 0))
		# "hold to skip" ring + label, top right (clear of the dialog box)
		ring = Control.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.anchor_left = 1.0
		ring.anchor_right = 1.0
		ring.offset_left = -64
		ring.offset_right = -24
		ring.offset_top = 80
		ring.offset_bottom = 120
		ring.visible = false
		ring.draw.connect(_draw_ring)
		layer.add_child(ring)
		hint = Label.new()
		hint.add_theme_font_size_override("font_size", 16)
		hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
		hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		hint.add_theme_constant_override("outline_size", 5)
		hint.anchor_left = 1.0
		hint.anchor_right = 1.0
		hint.offset_left = -330
		hint.offset_right = -72
		hint.offset_top = 88
		hint.offset_bottom = 112
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.visible = false
		layer.add_child(hint)

	func _draw_ring() -> void:
		var c := ring.size * 0.5
		var r := minf(c.x, c.y) - 4.0
		ring.draw_circle(c, r + 3.0, Color(0, 0, 0, 0.35))
		ring.draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 3.0, true)
		if ring_k > 0.001:
			ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * ring_k, 40, Color(1, 0.9, 0.45, 1.0), 4.0, true)
		# a little "fast-forward" glyph in the middle
		var w := r * 0.42
		for i in 2:
			var x := c.x - w + i * w
			ring.draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - w * 0.8), Vector2(x + w, c.y), Vector2(x, c.y + w * 0.8)]), Color(1, 1, 1, 0.85))

	func _rect(c: Color) -> ColorRect:
		var r := ColorRect.new()
		r.color = c
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(r)
		return r

	func start(who: Node) -> void:
		skipping = false
		hold_t = 0.0
		last_ms = Time.get_ticks_msec()
		has_owner = who != null
		owner_ref = weakref(who) if who != null else null
		track_node = null
		# a cutscene holds the game lock for its whole length (no input, and
		# tests' idle() waits for it), released once in finish()
		if not locked:
			locked = true
			Game.lock()

	func finish(keep_cam: bool = false) -> void:
		depth = 0
		auto_map = {}
		auto_spk = ""
		stop_moves()
		track_node = null
		var r = Game.rig
		if r != null and is_instance_valid(r) and not keep_cam:
			if r.cine_cam.current:
				r.end_cine()
			r.cine_cam.fov = 60.0
			r.cine_cam.h_offset = 0.0
			r.cine_cam.v_offset = 0.0
		if ts_owned:
			ts_owned = false
			Engine.time_scale = 1.0
		slow_until = 0
		skipping = false
		hold_t = 0.0
		grade(Color(0, 0, 0), 0.0, 0.3 if keep_cam else 0.6)
		hint.visible = false
		ring.visible = false
		if locked:
			locked = false
			Game.unlock()

	func stop_moves() -> void:
		if tw != null and tw.is_valid():
			tw.kill()
		tw = null

	func move(f: Callable, dur: float, trans: int = Tween.TRANS_SINE, ease_t: int = Tween.EASE_IN_OUT) -> void:
		stop_moves()
		tw = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		tw.tween_method(f, 0.0, 1.0, maxf(dur, 0.01)).set_trans(trans).set_ease(ease_t)
		if skipping:
			tw.custom_step(dur + 1.0)

	func slow(scale: float, real_sec: float) -> void:
		if Engine.time_scale > scale:
			Engine.time_scale = scale
		ts_owned = true
		slow_until = Time.get_ticks_msec() + int(real_sec * 1000.0)

	func flash(c: Color, peak: float, dur: float) -> void:
		if DisplayServer.get_name() == "headless":
			return
		flash_rect.color = Color(c.r, c.g, c.b, peak)
		var t := create_tween()
		t.set_ignore_time_scale(true)
		t.tween_property(flash_rect, "color:a", 0.0, dur)

	func grade(c: Color, a: float, dur: float) -> void:
		if grade_tw != null and grade_tw.is_valid():
			grade_tw.kill()
		var from := grade_rect.color
		if from.a < 0.01:
			from = Color(c.r, c.g, c.b, 0.0)
		var to := Color(c.r, c.g, c.b, a) if a > 0.0 else Color(from.r, from.g, from.b, 0.0)
		grade_tw = create_tween()
		grade_tw.set_ignore_time_scale(true)
		grade_tw.tween_method(func(k: float) -> void: grade_rect.color = from.lerp(to, k), 0.0, 1.0, maxf(dur, 0.01))

	func _process(_delta: float) -> void:
		var now := Time.get_ticks_msec()
		var real := float(now - last_ms) / 1000.0
		last_ms = now
		if depth <= 0:
			return
		# owner freed mid-scene: clean up instead of leaving a stuck camera
		if has_owner and (owner_ref == null or owner_ref.get_ref() == null):
			finish()
			return
		var r = Game.rig
		if r != null and is_instance_valid(r) and r.cine_cam.current:
			var tracking := track_node != null and is_instance_valid(track_node)
			if tracking:
				look = track_node.global_position + track_off
			var moving := tw != null and tw.is_valid() and tw.is_running()
			var dv: Vector3 = look - r.cine_cam.global_position
			if (tracking or moving) and dv.length() > 0.05 and absf(dv.normalized().y) < 0.995:
				r.cine_cam.look_at(look)
		_auto_tick()
		# slow-mo timeout (real time)
		if slow_until > 0 and now >= slow_until:
			slow_until = 0
			Engine.time_scale = 4.0 if skipping else 1.0
		var title := Game.hud != null and bool(Game.hud.get("title_open"))
		if get_tree().paused or title:
			hint.visible = false
			ring.visible = false
			return
		ring.visible = true
		hint.visible = true
		if not skipping:
			if Input.is_action_pressed("cancel"):
				hold_t += real
			else:
				hold_t = maxf(0.0, hold_t - real * 2.0)
			ring_k = clampf(hold_t / 0.9, 0.0, 1.0)
			hint.text = "Hold %s to skip" % Game.btn("skip")
			ring.modulate.a = 0.6 + 0.4 * ring_k
			hint.modulate.a = 0.6 + 0.4 * ring_k
			ring.queue_redraw()
			if hold_t >= 0.9:
				_start_skip()
		else:
			hint.text = "Skipping..."
			ring_k = 1.0
			ring.queue_redraw()
			# zip through dialog lines (choices still wait for the player)
			var h = Game.hud
			if h != null and bool(h.get("dialog_active")) and not bool(h.get("choosing")):
				adv_frames += 1
				if adv_frames >= 2:
					adv_frames = 0
					h.advanced.emit()
			else:
				adv_frames = 0

	func _auto_tick() -> void:
		if auto_map.is_empty():
			return
		var h = Game.hud
		if h == null or not bool(h.get("dialog_active")):
			return
		var spk := str(h.get("speaker"))
		if spk == auto_spk:
			return
		auto_spk = spk
		var f = null
		if auto_map.has(spk):
			f = auto_map[spk]
		else:
			for k in auto_map.keys():
				if str(k) != "*" and spk.begins_with(str(k)):
					f = auto_map[k]
					break
		if f == null:
			f = auto_map.get("*", null)
		if f is Callable and (f as Callable).is_valid():
			(f as Callable).call()

	func _start_skip() -> void:
		skipping = true
		hold_t = 0.0
		if tw != null and tw.is_valid() and tw.is_running():
			tw.custom_step(999.0)
		slow_until = 0
		ts_owned = true
		Engine.time_scale = 4.0
		grade(Color(0, 0, 0), 0.0, 0.2)
