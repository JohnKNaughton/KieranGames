extends Node3D
## A shmup-style squadron of flying foes (FOES). Made by Enemies.squadron().
## Members fly a shared pattern in SCREEN space (metres from the visible
## area's bottom-left), so formations stay on screen while the camera scrolls.
## Patterns: "sine", "loop", "v", "dive", "circle".
## Wipe the whole squadron -> "+1000 SQUADRON!" + a letter-gun drop.

const PATTERNS := ["sine", "loop", "v", "dive", "circle"]
const BONUS := 1000
const DROPS := ["heavy", "spread", "laser", "rocket", "flame"]

var pattern := "sine"
var n := 5
var members: Array = []
var kills := 0
var gone := 0
var t := 0.0
var v0 := 0.65           # base height as a fraction of the screen
var main: Node
var dive_x: Array = []   # per member: the hero's screen-x captured when its dive starts
var last_pos := Vector3.ZERO
var last_slot := 0
var bonus_given := false
var dir := -1.0          # -1: enters from the right (default)
var _announced := false  # AUDIO: "squad_incoming" once, on its first frame


func setup(p: String, count: int, at: Vector3) -> void:
	pattern = p if p in PATTERNS else "sine"
	n = count
	main = get_tree().get_first_node_in_group("bs_main") if is_inside_tree() else null
	var sr := _sr()
	if sr.size.y > 0.0:
		v0 = clampf((at.y - sr.position.y) / sr.size.y, 0.35, 0.85)
	for i in n:
		dive_x.append(-1.0)


func _sr() -> Rect2:
	if main == null and is_inside_tree():
		main = get_tree().get_first_node_in_group("bs_main")
	if main and main.has_method("screen_rect"):
		return main.screen_rect()
	return Rect2(-15, -1.5, 30, 17)


func add_member(e: Node3D) -> void:
	members.append(e)
	e.died.connect(_on_died)
	e.tree_exiting.connect(_on_gone.bind(e))


func _on_died(e: Node3D) -> void:
	if e.get("quiet_death") == true:
		return
	kills += 1
	last_pos = e.global_position
	var f = e.get("_last_from")
	if f is Node:
		last_slot = int(e._slot_of(f))
	if kills >= n and not bonus_given:
		bonus_given = true
		_bonus()


func _on_gone(_e: Node3D) -> void:
	gone += 1
	if gone >= n:
		queue_free()


func _bonus() -> void:
	if main == null:
		return
	var at := last_pos + Vector3(0, 0.5, 0)
	if main.has_method("add_score"):
		main.add_score(last_slot, BONUS, null)
	var fx = main.get("fx")
	if fx != null and fx.has_method("text"):
		fx.text(at + Vector3(0, 1.2, 0), "+%d SQUADRON!" % BONUS, Color("ffd23f"), 1.4)
		if fx.has_method("confetti"):
			fx.confetti(at, 30)
	if main.has_method("spawn_pickup"):
		main.spawn_pickup(DROPS[randi() % DROPS.size()], at)
	var s = main.get("sfx")
	if s != null and s.has_method("play"):
		s.play("squad_wiped" if s.has_method("has") and s.has("squad_wiped") else "oneup")


func _physics_process(dt: float) -> void:
	if main and bool(main.get("paused")):
		return
	if not _announced:
		_announced = true
		var s = main.get("sfx") if main != null else null
		if s != null and s.has_method("play"):
			s.play("squad_incoming")
	t += dt


## Where member i should be now (world XY), and whether its run is over.
## Returns [Vector3 pos, bool done, bool shoot_window]
func slot_pos(i: int) -> Array:
	var sr := _sr()
	var w := sr.size.x
	var h := sr.size.y
	var lt := t - _stagger() * float(i)
	var x := w + 3.0
	var y := h * v0
	var done := false
	var shoot := false
	if lt < 0.0:
		return [_w(sr, Vector2(w + 3.0, y)), false, false]
	match pattern:
		"sine":
			var sp := 7.5
			x = w + 3.0 - lt * sp
			y = h * v0 + sin(lt * 2.4) * 2.2
			shoot = fmod(lt, 2.6) > 2.3
			done = x < -4.0
		"loop":
			var sp2 := 8.0
			var lx := w * 0.55
			var d := lt * sp2
			var travel_in := w + 3.0 - lx
			var loop_len := TAU * 3.0
			if d < travel_in:
				x = w + 3.0 - d
			elif d < travel_in + loop_len:
				var a := (d - travel_in) / 3.0
				x = lx - sin(a) * 3.0
				y = h * v0 + (1.0 - cos(a)) * 3.0
				shoot = a > PI * 0.9 and a < PI * 1.1
			else:
				x = lx - (d - travel_in - loop_len)
			done = x < -4.0
		"v":
			var k := (i + 1) / 2
			var side := 1.0 if i % 2 == 1 else -1.0
			var slot := Vector2(w * 0.68 + k * 1.6, h * v0 + side * k * 1.1)
			var from := Vector2(w + 4.0 + k * 1.6, slot.y)
			var lt2 := t   # the V moves as one (no stagger)
			if lt2 < 1.6:
				var e := ease(lt2 / 1.6, 0.4)
				var p := from.lerp(slot, e)
				x = p.x
				y = p.y
			elif lt2 < 4.6:
				x = slot.x + sin(lt2 * 2.0) * 0.3
				y = slot.y + sin(lt2 * 3.0 + i) * 0.25
				shoot = lt2 > 3.0 and lt2 < 3.3
			else:
				var u := lt2 - 4.6
				x = slot.x - u * u * 4.0 - u * 3.0
				y = slot.y + u * u * 2.0
			done = x < -4.0 or y > h + 4.0
		"dive":
			if dive_x[i] < 0.0:
				dive_x[i] = _hero_x(sr) if lt > 0.0 else -1.0
			var hx: float = dive_x[i]
			var dur := 2.4
			var u2 := clampf(lt / dur, 0.0, 1.0)
			var p0 := Vector2(w + 2.0, h * 0.92)
			var p1 := Vector2(hx + 2.0, 1.0)
			var p2 := Vector2(hx - 8.0, h + 3.0)
			var q := p0.lerp(p1, u2).lerp(p1.lerp(p2, u2), u2)
			x = q.x
			y = q.y
			shoot = u2 > 0.3 and u2 < 0.34
			done = lt > dur
		"circle":
			var c := Vector2(w * 0.6, h * v0)
			var r := 4.0
			var sp3 := 2.0
			if lt < 1.2:
				var p3 := Vector2(w + 3.0, c.y).lerp(c + Vector2(r, 0), lt / 1.2)
				x = p3.x
				y = p3.y
			elif lt < 1.2 + TAU * 1.5 / sp3:
				var a2 := (lt - 1.2) * sp3
				x = c.x + cos(a2) * r
				y = c.y + sin(a2) * r
				shoot = fmod(a2, TAU) > PI * 0.95 and fmod(a2, TAU) < PI * 1.05
			else:
				var u3 := lt - 1.2 - TAU * 1.5 / sp3
				x = c.x - r - u3 * 9.0
				y = c.y + u3 * 2.0
			done = x < -4.0
	return [_w(sr, Vector2(x, y)), done, shoot]


func _stagger() -> float:
	match pattern:
		"dive":
			return 0.45
		"circle":
			return 0.55
		_:
			return 0.38


func _hero_x(sr: Rect2) -> float:
	if main and main.has_method("nearest_player"):
		var p = main.nearest_player(Vector3(sr.get_center().x, sr.get_center().y, 0))
		if p is Node3D:
			return clampf((p as Node3D).global_position.x - sr.position.x, 3.0, sr.size.x - 3.0)
	return sr.size.x * 0.4


func _w(sr: Rect2, p: Vector2) -> Vector3:
	return Vector3(sr.position.x + p.x, sr.position.y + p.y, 0)
