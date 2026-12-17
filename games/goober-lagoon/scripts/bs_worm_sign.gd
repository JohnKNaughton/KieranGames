extends Node3D
## BIOSLOP worm sign (DUNEFOES, 2026-12-17): the "walk without rhythm" desert hazard.
## A goofy parody: the sand notices anyone who strolls on open sand for too long.
##
## Two ways to use it (LEVELS-A owns D1's own meter in bs_m8; this is optional):
##
## 1) Drop-in hazard node:
##      var WS = load("res://scripts/bs_worm_sign.gd")
##      var ws = WS.new()
##      mission.add_child(ws)
##      ws.setup([Vector2(x0, x1), ...], {"fill": 4.0})   # open-sand x ranges
##    Per hero: walking on open sand fills a rhythm meter (~fill seconds). Standing
##    still fills it slowly; HOPPING knocks it right down (a hop during the warning
##    makes the chomp miss); rocks (outside the ranges),
##    rides and the air drain it. At 50% a sand ripple starts chasing the hero, at
##    100% a "WORM SIGN!" warning ring rumbles under the ripple for WARN seconds; if the
##    hero is still on open sand near it, the jaws CHOMP: the hero is tossed in the air
##    with NO damage and a short invulnerability. Never an instant kill.
##    ws.enabled = false pauses it (boss fights, cut scenes). ws.meter(hero) -> 0..1.
##
## 2) The visual kit, for your own logic:
##      WS.ripple(parent, at, k)    a one-shot ripple mound + puffs at `at` (k 0..1)
##      WS.warn(parent, at)         the warning ring + "WORM SIGN!" text (~1 s)
##      WS.chomp(main, at, hero)    the jaws pop + a harmless toss of `hero` (may be null)

const FILL := 4.0          # seconds of open-sand strolling to fill the meter
const WARN := 1.1          # warning ring time before the chomp
const RIPPLE_AT := 0.5
const RIPPLE_SPEED := 5.5  # the ripple follows at this speed (a running hero can outpace it)

var ranges: Array = []     # Array[Vector2(x0, x1)]
var enabled := true
var fill := FILL
var chomps := 0            # tests read this
var _m := {}               # hero -> {"k": float, "rip": Node3D, "warn": float, "rx": float}
var main: Node


func setup(sand_ranges: Array, o: Dictionary = {}) -> void:
	ranges = sand_ranges
	fill = float(o.get("fill", FILL))


func _ready() -> void:
	name = "WormSign"
	main = get_tree().get_first_node_in_group("bs_main")


func on_sand(x: float) -> bool:
	for r in ranges:
		var v: Vector2 = r
		if x >= v.x and x <= v.y:
			return true
	return false


func meter(hero: Node) -> float:
	return float((_m.get(hero, {}) as Dictionary).get("k", 0.0))


func _physics_process(dt: float) -> void:
	if main == null or (main.get("paused") != null and bool(main.get("paused"))):
		return
	if not main.has_method("living_players"):
		return
	var heroes: Array = main.living_players()
	for h in _m.keys():
		if not is_instance_valid(h) or not h in heroes:
			_clear(h)
	for h in heroes:
		if not (h is Node3D):
			continue
		if not _m.has(h):
			_m[h] = {"k": 0.0, "rip": null, "warn": -1.0, "rx": (h as Node3D).global_position.x}
		_tick(h, _m[h], dt)


func _tick(h: Node3D, d: Dictionary, dt: float) -> void:
	var p := h.global_position
	var grounded := bool(h.get("on_ground")) if h.get("on_ground") != null else true
	var riding = h.get("in_vehicle")
	var sand := enabled and on_sand(p.x) and grounded and riding == null
	var vx := 0.0
	var v = h.get("velocity")
	if v is Vector3:
		vx = absf((v as Vector3).x)
	var k: float = d["k"]
	if float(d["warn"]) >= 0.0:
		# warning: the ripple stops tracking; step off the sand or hop to dodge
		d["warn"] = float(d["warn"]) + dt
		if not grounded and v is Vector3 and (v as Vector3).y > 2.0:
			d["dodged"] = true     # a hop during the warning breaks the rhythm: it misses
		var rip: Node3D = d["rip"]
		if rip and is_instance_valid(rip):
			rip.scale = Vector3.ONE * (1.0 + float(d["warn"]) * 0.6 + sin(Time.get_ticks_msec() * 0.05) * 0.06)
		if float(d["warn"]) >= WARN:
			var rx: float = d["rx"]
			if sand and absf(p.x - rx) < 2.2 and not bool(d.get("dodged", false)):
				chomp(main, Vector3(rx, p.y, 0), h)
				chomps += 1
			else:
				chomp(main, Vector3(rx, p.y, 0), null)   # it bites the empty sand (still a show)
			d["k"] = 0.0
			d["warn"] = -1.0
			d["dodged"] = false
			_drop_ripple(d)
		return
	if not sand:
		k -= dt * (0.9 if not grounded else 0.6)   # air and rocks calm the sand
		if not grounded and v is Vector3 and (v as Vector3).y > 2.0:
			k -= 0.35 * dt * 10.0                    # a hop breaks the rhythm
	else:
		k += dt / fill * (1.0 if vx > 0.8 else 0.35)
	k = clampf(k, 0.0, 1.0)
	d["k"] = k
	if k >= RIPPLE_AT:
		var rip2: Node3D = d["rip"]
		if rip2 == null or not is_instance_valid(rip2):
			d["rx"] = p.x - signf(vx + 0.01) * 5.0
			rip2 = _mound()
			if get_parent():
				get_parent().add_child(rip2)
			else:
				add_child(rip2)
			d["rip"] = rip2
			_sfx("worm_rumble", p)
		var rx2: float = d["rx"]
		rx2 = move_toward(rx2, p.x, RIPPLE_SPEED * dt)
		d["rx"] = rx2
		rip2.global_position = Vector3(rx2, _ground(rx2, p.y) + 0.02, 0.25)
		rip2.scale = Vector3.ONE * (0.6 + k * 0.6)
		if randf() < dt * 14.0:
			_puff(Vector3(rx2 + randf_range(-0.6, 0.6), rip2.global_position.y + 0.1, 0.35))
		if k >= 1.0:
			d["warn"] = 0.0
			warn(get_parent() if get_parent() else self, Vector3(rx2, rip2.global_position.y, 0))
	else:
		_drop_ripple(d)


func _ground(x: float, fallback: float) -> float:
	var m = main.get("mission") if main else null
	if m != null and m.has_method("ground_y"):
		return float(m.ground_y(x))
	return fallback


func _drop_ripple(d: Dictionary) -> void:
	var r = d.get("rip")
	if r is Node and is_instance_valid(r):
		(r as Node).queue_free()
	d["rip"] = null


func _clear(h) -> void:
	var d: Dictionary = _m.get(h, {})
	_drop_ripple(d)
	_m.erase(h)


func _puff(at: Vector3) -> void:
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("puff"):
		fx.puff(at, Color(0.5, 0.27, 0.12), 2)


func _sfx(id: String, at: Vector3) -> void:
	var s = main.get("sfx") if main else null
	if s != null and s.has_method("play_at"):
		s.play_at(id, at)


# ------------------------------------------------------------------ the visual kit

static func _umat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


## A dark sand mound with an orange crest line: reads against pale sand.
static func _mound() -> Node3D:
	var root := Node3D.new()
	root.name = "WormRipple"
	for i in 3:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.7 - i * 0.12
		sm.height = 0.5 - i * 0.08
		mi.mesh = sm
		mi.material_override = _umat(Color("6b3415") if i != 1 else Color("ff8a1e"))
		mi.position = Vector3(-0.8 + i * 0.8, 0.0, 0.0)
		mi.scale = Vector3(1.4, 0.6, 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


static func ripple(parent: Node, at: Vector3, k: float = 1.0) -> Node3D:
	var r := _mound()
	parent.add_child(r)
	r.global_position = Vector3(at.x, at.y, 0.25)
	r.scale = Vector3.ONE * (0.6 + clampf(k, 0.0, 1.0) * 0.6)
	var tw := r.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(r, "scale", Vector3(0.01, 0.01, 0.01), 0.25)
	tw.tween_callback(r.queue_free)
	return r


## The warning: a pulsing orange ring on the sand + "WORM SIGN!" (shared popup layout).
static func warn(parent: Node, at: Vector3) -> Node3D:
	var ring := MeshInstance3D.new()
	ring.name = "WormWarn"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.5
	tm.outer_radius = 1.9
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _umat(Color("ff5a1a"))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = Vector3(at.x, at.y + 0.06, 0.3)
	var tw := ring.create_tween().set_loops(4)
	tw.tween_property(ring, "scale", Vector3(1.25, 1, 1.25), 0.14)
	tw.tween_property(ring, "scale", Vector3(0.9, 1, 0.9), 0.14)
	var tw2 := ring.create_tween()
	tw2.tween_interval(WARN + 0.05)
	tw2.tween_callback(ring.queue_free)
	var tree := parent.get_tree()
	var main: Node = tree.get_first_node_in_group("bs_main") if tree else null
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("text"):
		fx.text(at + Vector3(0, 2.6, 0), "WORM SIGN! HOP!", Color("ff8a1e"), 1.0)
	var s = main.get("sfx") if main else null
	if s != null and s.has_method("play_at"):
		s.play_at("worm_rumble", at)
	return ring


## The chomp: big maroon jaws with white teeth burst up, sand flies, and `hero` is tossed
## (no damage, a little invulnerability). It knocks you about; it never takes a life.
static func chomp(main: Node, at: Vector3, hero: Node) -> void:
	if main == null:
		return
	var host: Node = main.get("mission") if main.get("mission") is Node else main
	var jaws := Node3D.new()
	jaws.name = "WormJaws"
	host.add_child(jaws)
	jaws.global_position = Vector3(at.x, at.y - 2.6, 0.2)
	for sx in [-1.0, 1.0]:
		var half := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 1.1
		cm.height = 2.8
		half.mesh = cm
		half.material_override = _umat(Color("a0244a"))
		half.position = Vector3(sx * 0.9, 1.3, 0)
		half.rotation.z = -sx * 0.35
		half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jaws.add_child(half)
		for i in 3:
			var tooth := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.3, 0.45, 0.3)
			tooth.mesh = pm
			tooth.material_override = _umat(Color.WHITE)
			tooth.position = Vector3(sx * (0.45 - i * 0.05), 0.6 + i * 0.6, 0.5)
			tooth.rotation.z = sx * PI * 0.5
			jaws.add_child(tooth)
	var tw := jaws.create_tween()
	tw.tween_property(jaws, "global_position:y", at.y - 0.4, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(jaws, "global_position:y", at.y - 3.2, 0.35)
	tw.tween_callback(jaws.queue_free)
	var fx = main.get("fx")
	if fx != null:
		if fx.has_method("puff"):
			for i in 4:
				fx.puff(at + Vector3(randf_range(-1.5, 1.5), 0.2, 0.4), Color(0.5, 0.27, 0.12), 3)
		if fx.has_method("text"):
			fx.text(at + Vector3(0, 3.2, 0), "CHOMP!", Color("ff5a8a"), 1.1)
	if main.has_method("shake"):
		main.shake(0.35)
	var s = main.get("sfx")
	if s != null and s.has_method("play_at"):
		s.play_at("worm_chomp", at)
	if hero != null and is_instance_valid(hero):
		if hero.has_method("launch"):
			var away := -1.0 if randf() < 0.5 else 1.0
			hero.launch(Vector3(away * 5.0, 15.0, 0))
		if hero.get("invuln") != null:
			hero.invuln = maxf(float(hero.invuln), 1.2)
