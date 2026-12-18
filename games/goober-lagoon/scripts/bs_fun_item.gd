extends Node3D
## FUNWEAPONS (2026-12-17): one fun-weapon pickup lying in the world. bs_funweapons.gd makes
## them (never make one yourself: use main.funw.spawn_crate / spawn_drop / the stands).
## Group "bs_pickup" (bots fetch it, the ghost can nudge it). Contract with them:
##   kind ("fun_<id>"), taken, vel, landed, can_take(p) -> bool (bots skip what they can't take).
## Modes:
##   "chute"  a parachute crate: drifts straight down at CHUTE_V to land_y (picked by
##            bs_funweapons.find_land, so it lands on a floor a hero can walk to, on screen).
##   "drop"   a loose item (beaten foe): pops up and falls onto the floor below (ray 1|2).
##   "stand"  sits on a respawning level stand; never falls, never expires.
## Collected by any living hero on foot whose hands are free (fun_id == ""), by touch.
## A landed item re-checks its floor and falls again if the floor went away (crumbling
## platforms); anything that scrolls off the left edge or drops below the screen is freed.

const FW = preload("res://scripts/bs_funweapons.gd")
const Toon = preload("res://scripts/toon.gd")

const CHUTE_V := 4.4         # m/s down under the parachute
const GRAV := 24.0

var main: Node = null
var mgr: Node = null
var wid := "noodle"
var kind := "fun_noodle"
var mode := "drop"
var taken := false
var vel := Vector3.ZERO
var landed := false
var land_y := NAN
var target: Node = null       # the empty-handed hero a parachute crate was aimed at
var stand: Node3D = null
var t := 0.0
var life := 45.0              # seconds before an unclaimed crate / drop fizzles (stands: never)
var landed_ok := true         # (tests) false if it ever settled somewhere bad
var lost := false             # (tests) fell out of the screen / pit
var vis: Node3D
var chute: Node3D
var model: Node3D
var label: Label3D
var _fold := 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _floor_t := 0.0


func setup(m: Node, mg: Node, id: String, md: String) -> void:
	main = m
	mgr = mg
	wid = id
	kind = "fun_" + id
	mode = md


func _ready() -> void:
	add_to_group("bs_pickup")
	add_to_group("bs_fun_item")
	_ray.collision_mask = 1 | 2
	var w: Dictionary = FW.data(wid)
	var c: Color = w["col"]
	var rare: bool = bool(w.get("rare", false))
	vis = Node3D.new()
	add_child(vis)
	if mode != "stand":
		# a chunky crate in the weapon's colour with white bands (gold for the rare ones)
		var cc := Color("ffcf3a") if rare else c
		var crate := Node3D.new()
		vis.add_child(crate)
		var bx := Toon.box(crate, Vector3(1.05, 0.9, 0.9), cc, Vector3(0, 0.45, 0))
		bx.material_override = Toon.mat(cc, true, 0.35)
		for sx in [-0.36, 0.36]:
			Toon.box(crate, Vector3(0.16, 0.94, 0.94), Color.WHITE, Vector3(sx, 0.45, 0), Vector3.ZERO, false)
		Toon.box(crate, Vector3(1.09, 0.16, 0.94), Color.WHITE, Vector3(0, 0.45, 0), Vector3.ZERO, false)
		var q := Label3D.new()
		q.text = "!" if not rare else "★"
		q.font_size = 96
		q.pixel_size = 0.009
		q.outline_size = 22
		q.modulate = Color.WHITE
		q.outline_modulate = Toon.INK
		q.position = Vector3(0, 0.45, 0.48)
		crate.add_child(q)
	model = FW.build_model(wid)
	model.position = Vector3(0, 1.45 if mode != "stand" else 0.9, 0.2)
	model.scale = Vector3.ONE * 0.85
	vis.add_child(model)
	label = Label3D.new()
	label.text = String(w["name"]) + ("\n★ RARE ★" if rare else "")
	label.font_size = 40
	label.pixel_size = 0.0105
	label.outline_size = 14
	label.modulate = c.lerp(Color.WHITE, 0.35)
	label.outline_modulate = Toon.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 4
	label.outline_render_priority = 3
	label.position = Vector3(0, 2.45 if mode != "stand" else 1.95, 0)
	add_child(label)
	if mode == "chute":
		chute = _build_chute(c, rare)
		vis.add_child(chute)
		label.visible = false
	if mode == "stand":
		life = INF
		landed = true


## A big striped canopy you can spot from the sofa: weapon colour + white, glowing a little.
static func _build_chute(c: Color, rare: bool) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, 0.9, 0)
	var cano := Node3D.new()
	cano.position = Vector3(0, 2.6, 0)
	n.add_child(cano)
	var hm := SphereMesh.new()
	hm.radius = 1.8
	hm.height = 1.8
	hm.is_hemisphere = true
	hm.radial_segments = 16
	hm.rings = 6
	var dome := MeshInstance3D.new()
	dome.mesh = hm
	dome.scale = Vector3(1.0, 0.7, 0.75)
	dome.material_override = Toon.mat(Color("ffcf3a") if rare else c, true, 0.45)
	cano.add_child(dome)
	# white gores (stripes) over the dome
	for i in 3:
		var g := MeshInstance3D.new()
		g.mesh = hm
		g.scale = Vector3(0.16, 0.715, 0.765)
		g.rotation.y = float(i) * PI / 3.0
		g.material_override = Toon.mat(Color.WHITE, false, 0.3)
		cano.add_child(g)
	var rim := Toon.cyl(cano, 1.82, 1.82, 0.16, Color.WHITE, Vector3(0, 0.02, 0), Vector3.ZERO, false, 18)
	rim.scale = Vector3(1, 1, 0.75)
	# lines from the rim to the crate
	for sx in [-1.0, 1.0]:
		for sz in [-0.5, 0.5]:
			var top := Vector3(sx * 1.6, 2.6, sz * 1.0)
			var bot := Vector3(sx * 0.45, 0.0, sz * 0.4)
			var mid := (top + bot) * 0.5
			var ln := Toon.cyl(n, 0.025, 0.025, top.distance_to(bot), Color(0.95, 0.95, 0.95), mid, Vector3.ZERO, false, 4)
			ln.transform = FW.seg_xform(bot, top)
	return n


func can_take(p: Node) -> bool:
	if taken or p == null or not is_instance_valid(p):
		return false
	if not bool(p.get("alive")) or bool(p.get("out")) or p.get("in_vehicle") != null:
		return false
	if str(p.get("fun_id")) != "":
		return false
	if mgr != null and is_instance_valid(mgr) and mgr.has_method("may_take") and not mgr.may_take(p):
		return false
	return true


func bs_box() -> Rect2:
	var p := global_position
	return Rect2(p.x - 0.75, p.y, 1.5, 1.8)


func _physics_process(delta: float) -> void:
	if taken or main == null or not is_instance_valid(main):
		return
	if bool(main.get("paused")):
		return
	t += delta
	var r: Rect2 = main.screen_rect()
	if not landed:
		if mode == "chute" and vel == Vector3.ZERO and not is_nan(land_y):
			# the camera ran on while it floated down: drift forward to a fresh reachable spot
			if global_position.x < r.position.x + 2.5 and mgr != null and is_instance_valid(mgr):
				var sp: Vector3 = mgr.find_land(target) if target != null and is_instance_valid(target) else Vector3.INF
				if sp == Vector3.INF:
					sp = mgr.find_land(main.lead_player()) if main.lead_player() != null else Vector3.INF
				if sp != Vector3.INF:
					global_position.x = sp.x
					land_y = sp.y
					global_position.y = maxf(global_position.y, land_y + 0.5)
			global_position.y = maxf(global_position.y - CHUTE_V * delta, land_y)
			vis.rotation.z = sin(t * 1.7) * 0.12
			if global_position.y <= land_y + 0.001:
				_settle()
		else:
			vel.y -= GRAV * delta
			var p0 := global_position
			var p1 := p0 + vel * delta
			var hit := {}
			if vel.y < 0.0:
				_ray.from = p0 + Vector3(0, 0.4, 0)
				_ray.to = p1 + Vector3(0, -0.05, 0)
				hit = get_world_3d().direct_space_state.intersect_ray(_ray)
			if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.4:
				global_position = (hit["position"] as Vector3) + Vector3(0, 0.02, 0)
				_settle()
			else:
				global_position = p1
			# a pop never pokes up into the HUD band
			if r.size.x > 0.0 and vel.y > 0.0 and global_position.y + 2.0 > r.end.y - r.size.y * 0.2:
				vel.y = 0.0
	else:
		vis.rotation.z = lerpf(vis.rotation.z, 0.0, 6.0 * delta)
		if mode != "stand":
			_floor_t -= delta
			if _floor_t <= 0.0:
				_floor_t = 0.15
				_ray.from = global_position + Vector3(0, 0.35, 0)
				_ray.to = global_position + Vector3(0, -0.25, 0)
				if get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
					landed = false   # the floor went away: fall again
					vel = Vector3.ZERO
					mode = "drop"
	# the parachute folds away once down
	if chute != null:
		if landed:
			_fold = minf(1.0, _fold + delta * 2.5)
			chute.scale = Vector3.ONE * maxf(0.01, 1.0 - _fold)
			chute.visible = _fold < 1.0
		else:
			chute.visible = true
	if model != null:
		model.rotation.y = sin(t * 2.2) * 0.7
		model.position.y = (1.45 if mode != "stand" else 0.9) + sin(t * 3.0) * 0.12
	# blink before fizzling
	life -= delta
	if life < 5.0:
		vis.visible = fmod(t, 0.3) < 0.2
	if life <= 0.0:
		if main.fx != null:
			main.fx.puff(global_position + Vector3(0, 0.6, 0.3), Color(1, 1, 1), 6)
		_gone()
		return
	if global_position.x < r.position.x - 3.0 or global_position.y < r.position.y - 6.0:
		lost = global_position.y < r.position.y - 6.0
		if lost:
			landed_ok = false
		_gone()
		return
	var box := bs_box()
	for p in main.living_players():
		if (p.bs_box() as Rect2).intersects(box) and can_take(p):
			collect(p)
			return


func _settle() -> void:
	landed = true
	vel = Vector3.ZERO
	label.visible = true
	if main != null and main.has_method("play_sfx"):
		main.play_sfx("land", global_position)
	if main != null and main.fx != null:
		main.fx.puff(global_position + Vector3(0, 0.1, 0.4), Color(1, 1, 1), 5)
	if mgr != null and is_instance_valid(mgr) and mgr.has_method("_item_landed"):
		mgr._item_landed(self)


func collect(p: Node) -> void:
	if taken:
		return
	taken = true
	if mgr != null and is_instance_valid(mgr):
		mgr.give(p, wid, self)
	_gone()


func _gone() -> void:
	taken = true
	if mgr != null and is_instance_valid(mgr) and mgr.has_method("_item_gone"):
		mgr._item_gone(self)
	queue_free()
