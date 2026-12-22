extends Node3D
## A bouncy, limbless vegetable villager (Veggie Survival Island and the
## asparagus islet). Clean Wind-Waker shapes: 2-4 flat colours, big eyes
## (char_models.gd face/eye kit), at most ONE accessory. Props (spear, rod,
## logs...) float beside them, cartoon style. Each veggie runs one simple
## looping role; the island owns positions (local to the island root) and
## supplies ground height through isle.gh(x, z).
##
## Set before add_child: kind, npc_name, role, pts, acc, acc_col, lines, isle.
## Optional: on_talk (Callable), mood, scale_k, yaw0, leader (mimic), critter.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")
const Ocean = preload("res://scripts/ocean.gd")   # canoes ride the swell

const KINDS := ["tomato", "cucumber", "carrot", "pea", "onion", "potato", "broccoli", "pepper", "eggplant", "corn", "radish", "mushroom", "asparagus"]

static var _cache := {}
static var _props := {}

var kind := "tomato"
var npc_name := "Veggie"
var role := "wander"
var pts: Array = []          # role points (island-local)
var acc := ""                # headband | straw | tophat | monocle | crown | ""
var acc_col := Color("e0453a")
var tint := Color(0, 0, 0, 0)  # optional body colour override
var mood := "smile"
var lines: Array = []
var isle                     # has gh(x, z) -> float
var on_talk: Callable
var scale_k := 1.0
var yaw0 := 0.0
var leader                   # mimic: the grown-up to copy
var critter                  # hunt: the critter to chase
var lag := 0.8               # hunt: how far behind (radians)
var rad := 6.0               # wander radius
var prop_kind := ""
var interact_radius := 3.0
var important := false
var glide := false           # asparagus never hop. Hopping is common.

var model: Node3D
var body: Node3D
var prop: Node3D
var tag: Label3D
var bang: Label3D
var home := Vector3.ZERO
var tgt := Vector3.ZERO
var st := 0
var tm := 0.0
var t := 0.0
var hop_t := 0.0
var moving := false
var speed := 2.0
var act := 0.0               # 0..1 current pose (mimics copy this)
var act_buf: Array = []
var line_i := 0
var trip := 0.0
var trip_cd := 8.0
var bob: Node3D              # fishing bobber / croquet ball / thrown fish
var line_mi: MeshInstance3D
var fish: Node3D
var fish_t := -1.0
var catch_cd := 10.0
var canoe_a := 0.0
var _gxz := Vector2(1e9, 1e9)   # ground height cache
var _g := 0.0
var shout_t := 0.0
var fixed_y := -999.0         # stand on a rock / platform instead of the ground
var last_dir := 1.0
var echo_src := ""


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("veggie_folk")
	home = position
	tgt = position
	t = randf() * 10.0
	hop_t = randf()
	trip_cd = randf_range(6.0, 14.0)
	catch_cd = randf_range(6.0, 14.0)
	line_i = randi() % maxi(1, lines.size())
	model = Node3D.new()
	model.name = "Model"
	model.scale = Vector3.ONE * scale_k
	model.rotation.y = yaw0
	add_child(model)
	build_model(model, kind, acc, acc_col, mood, tint)
	body = model.get_node("Body")
	if kind == "asparagus":
		glide = true
		model.rotation.x = -0.12   # nose in the air
	_setup_role()
	var top := height_of(kind) * scale_k
	tag = Toon.sign_label(self, npc_name, Vector3(0, top + 0.55, 0), 40)
	Sfx.register_voice(npc_name, kind)   # each veggie kind has its own babble
	tag.visible = false
	bang = Toon.sign_label(self, "!", Vector3(0, top + 1.0, 0), 100, Color("ffd23f"))
	bang.visible = false
	var sb := StaticBody3D.new()
	sb.collision_layer = 8
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.4 * scale_k
	sh.height = maxf(0.6, top)
	cs.shape = sh
	cs.position.y = sh.height * 0.5
	sb.add_child(cs)
	add_child(sb)
	_ground_snap()


func get_prompt() -> String:
	return "Talk: " + npc_name


func interact() -> void:
	Sfx.npc_greet(npc_name)
	if on_talk.is_valid():
		on_talk.call(self)
		return
	if lines.is_empty():
		return
	var l = lines[line_i % lines.size()]
	line_i += 1
	if l is Array:
		Game.say(l)
	else:
		Game.say([[npc_name, str(l)]])


## A short shout over the head (visible from further away than the name).
func shout(text: String, dur: float = 1.8) -> void:
	tag.text = text
	tag.modulate = Color("ffe9a0")
	shout_t = dur


## Hop, squash and land happily (used for reactions).
func cheer() -> void:
	var tw := create_tween()
	tw.tween_property(body, "position:y", 0.9, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(body, "position:y", 0.0, 0.22).set_ease(Tween.EASE_IN)


# ================================================================ roles

func _setup_role() -> void:
	match role:
		"hunt":
			prop_kind = "spear"
			speed = 3.6
		"fish", "canoe":
			prop_kind = "rod"
		"carry":
			prop_kind = "logs"
			speed = 1.7
		"cook":
			prop_kind = "spoon"
		"drum":
			prop_kind = "drum"
		"build":
			prop_kind = "hammer"
		"lookout":
			prop_kind = "spyglass"
		"gather":
			prop_kind = "basket"
		"tea":
			prop_kind = "cup"
		"croquet":
			prop_kind = "mallet"
		"serve":
			prop_kind = "tray"
			speed = 1.1
		"scout":
			prop_kind = "stick"
			speed = 2.4
		"promenade":
			speed = 0.9
	if role == "mimic" and leader:
		prop_kind = leader.prop_kind
		speed = leader.speed * 1.15
	if prop_kind != "":
		prop = Node3D.new()
		prop.name = "Prop"
		model.add_child(prop)
		CM.place(prop, prop_mesh(prop_kind), "body")
		if prop_kind in ["spear", "stick", "rod", "hammer", "spoon", "mallet"]:
			(prop.get_child(0) as Node3D).scale = Vector3.ONE * clampf(height_of(kind) / 1.4, 0.55, 1.0)
		_prop_rest()
	if role == "carry":
		prop.visible = false
	if role == "fish" or role == "canoe":
		bob = Node3D.new()
		add_child(bob)
		Toon.ball(bob, 0.12, Color("f4efe2"), Vector3.ZERO, Vector3.ONE, false)
		Toon.ball(bob, 0.09, Color("e0453a"), Vector3(0, 0.07, 0), Vector3.ONE, false)
		line_mi = MeshInstance3D.new()
		line_mi.mesh = Toon.cyl_mesh(0.012, 0.012, 1.0, 4)
		line_mi.material_override = Toon.flat(Color("f4efe2"))
		line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line_mi)
	if role == "canoe":
		var c := Node3D.new()
		c.name = "Canoe"
		add_child(c)
		CM.place(c, prop_mesh("canoe"), "body")
		canoe_a = randf() * TAU
	if role == "croquet":
		bob = Node3D.new()
		Toon.ball(bob, 0.16, [Color("e0453a"), Color("3f6fd9"), Color("ffd23f")][randi() % 3], Vector3(0, 0.16, 0))
		get_parent().add_child.call_deferred(bob)
		bob.position = position + Vector3(0.8, 0, 0.6)


## Where the prop sits when idle (model space, facing +Z).
func _prop_rest() -> void:
	if prop == null:
		return
	var w := width_of(kind)
	var hy := height_of(kind)
	prop.rotation = Vector3.ZERO
	prop.position = Vector3(w + 0.12, hy * 0.42, 0.1)
	match prop_kind:
		"logs":
			prop.position = Vector3(0, hy + 0.05, 0)
		"drum":
			prop.position = Vector3(0, 0, w + 0.45)
		"basket":
			prop.position = Vector3(w + 0.2, 0.0, 0.15)
		"cup":
			prop.position = Vector3(w * 0.7 + 0.1, hy * 0.58, w * 0.7)
		"tray":
			prop.position = Vector3(0, hy * 0.75, w + 0.25)
		"spyglass":
			prop.position = Vector3(0.12, hy * 0.62, w + 0.05)


func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	var d := 999.0
	if p != null and is_instance_valid(p):
		d = global_position.distance_to(p.global_position)
	if d > 170.0 and fish_t < 0.0:
		return
	if shout_t > 0.0:
		shout_t -= delta
		if shout_t <= 0.0:
			tag.text = npc_name
			tag.modulate = Color.WHITE
	# same rule as npc.gd: no name tags over dialog / cutscenes / title
	var busy: bool = Game.hud != null and (Game.hud.dialog_active or Game.hud.title_open or not Game.can_act())
	tag.visible = (d < 9.0 or (shout_t > 0.0 and d < 35.0)) and not busy
	if shout_t <= 0.0:
		# name tags fade in like npc.gd's (crowds like the trivia benches read cleaner)
		tag.modulate.a = clampf((9.0 - d) / 3.0, 0.0, 1.0)
		tag.outline_modulate.a = tag.modulate.a
	else:
		tag.outline_modulate.a = 1.0
	bang.visible = false   # interact_cue.gd draws the gold "!" bubble now (one cue language)
	moving = false
	if trip > 0.0:
		trip -= delta
		model.rotation.x = lerpf(model.rotation.x, 1.35 if trip > 0.35 else 0.0, 1.0 - exp(-14.0 * delta))
		_ground_snap()
		return
	if d < 3.4 and role != "canoe" and role != "hunt":
		var to: Vector3 = p.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-6.0 * delta))
	else:
		_role(delta)
	act_buf.append(act)
	if act_buf.size() > 18:
		act_buf.pop_front()
	_ground_snap()
	_fish_tick(delta)


func _role(delta: float) -> void:
	match role:
		"wander":
			if tm > 0.0:
				tm -= delta
			elif _move_to(tgt, delta):
				tm = randf_range(1.0, 3.2)
				var a := randf() * TAU
				tgt = home + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, rad)
		"scout", "promenade", "serve":
			if pts.is_empty():
				return
			if tm > 0.0:
				tm -= delta
				model.rotation.y += sin(t * 2.0) * delta * 1.4
				act = 0.5 + 0.5 * sin(t * 3.0)
			elif _move_to(pts[st % pts.size()], delta):
				st += 1
				tm = randf_range(1.2, 2.6) if role != "serve" else 1.4
		"carry":
			var dst: Vector3 = pts[st % 2]
			if tm > 0.0:
				tm -= delta
				body.scale.y = 1.0 - 0.18 * sin(clampf(tm / 0.8, 0.0, 1.0) * PI)
				if tm <= 0.0:
					prop.visible = st % 2 == 0
					st += 1
			elif _move_to(dst, delta):
				tm = 0.8
		"cook":
			_face_point(pts[0] if not pts.is_empty() else home + Vector3(0, 0, 1), delta)
			act = fmod(t * 0.5, 1.0)
			prop.position = Vector3(sin(t * 3.0) * 0.25 + width_of(kind) * 0.3, height_of(kind) * 0.35, width_of(kind) + 0.35 + cos(t * 3.0) * 0.12)
			prop.rotation.z = 0.6
			if fmod(t, 7.0) < delta:
				cheer()
		"drum":
			_face_point(pts[0] if not pts.is_empty() else home + Vector3(0, 0, 1), delta)
			var beat := absf(sin(t * PI * 2.0))
			act = beat
			body.position.y = beat * 0.22
			body.scale = Vector3(1.0 + (1.0 - beat) * 0.08, 1.0 - (1.0 - beat) * 0.1, 1.0 + (1.0 - beat) * 0.08)
			prop.scale = Vector3.ONE * (1.0 + (1.0 - beat) * 0.06)
		"build":
			if tm > 0.0:
				tm -= delta
				_face_point(pts[0], delta)
				var sw := absf(sin(t * 7.0))
				act = sw
				prop.rotation.x = -sw * 1.3
				body.position.y = sw * 0.08
				if tm <= 0.0:
					st += 1
			elif _move_to(pts[1 + st % (pts.size() - 1)], delta):
				tm = randf_range(2.5, 4.5)
		"gather":
			if tm > 0.0:
				tm -= delta
				body.scale.y = 0.82 + 0.18 * absf(cos(tm * 3.0))
				act = 1.0 - absf(cos(tm * 3.0))
				if tm <= 0.0:
					body.scale.y = 1.0
					st += 1
			elif _move_to(pts[st % pts.size()], delta):
				tm = 1.6 if st % pts.size() != 0 else 0.8
		"lookout":
			model.rotation.y = yaw0 + sin(t * 0.35) * 1.1
			act = 0.5 + 0.5 * sin(t * 0.35)
			if fmod(t, 9.0) < delta:
				cheer()
		"fish":
			model.rotation.y = lerp_angle(model.rotation.y, yaw0, 1.0 - exp(-4.0 * delta))
			act = 0.5 + 0.5 * sin(t * 1.3)
			prop.rotation.x = -0.15 - 0.08 * sin(t * 1.3)
		"canoe":
			canoe_a += delta * 0.12
			var c: Vector3 = pts[0] if not pts.is_empty() else home
			var r: float = rad
			position.x = c.x + cos(canoe_a) * r
			position.z = c.z + sin(canoe_a) * r
			model.rotation.y = atan2(-sin(canoe_a), cos(canoe_a))
			var cn := get_node_or_null("Canoe")
			if cn:
				cn.rotation.y = model.rotation.y
				cn.rotation.z = sin(t * 1.4) * 0.06
			act = 0.5 + 0.5 * sin(t * 1.3)
		"hunt":
			_hunt(delta)
		"tea":
			var k := clampf(sin(t * 0.9) * 2.0 - 1.0, 0.0, 1.0)
			act = k
			_pose_cup(k)
		"croquet":
			_croquet(delta)
		"mimic":
			_mimic(delta)


func _pose_cup(k: float) -> void:
	if prop == null:
		return
	var w := width_of(kind)
	var hy := height_of(kind)
	prop.position = Vector3(lerpf(w * 0.7 + 0.1, 0.05, k), lerpf(hy * 0.58, hy * 0.62, k), lerpf(w * 0.7, w + 0.12, k))
	prop.rotation.x = -k * 0.7


func _hunt(delta: float) -> void:
	if critter == null or not is_instance_valid(critter):
		return
	trip_cd -= delta
	if trip_cd <= 0.0:
		trip_cd = randf_range(9.0, 16.0)
		trip = 1.3
		shout(["Oof!", "Ow.", "I meant to do that."].pick_random(), 1.3)
		return
	var want: Vector3 = critter.point_at(critter.ang - lag)
	speed = 3.2 if critter.dir_s > 0.0 else 4.4   # running AWAY is always faster
	if critter.dir_s != last_dir:
		last_dir = critter.dir_s
		shout(["CHARGE!", "GET IT!", "FOR THE TRIBE!"].pick_random() if critter.dir_s > 0.0 else ["RETREAT!", "RUN!", "IT TURNED AROUND!", "NOPE NOPE NOPE"].pick_random())
	_move_to(want, delta)
	act = 0.5 + 0.5 * sin(t * 9.0)
	if prop:
		prop.rotation.x = 1.2 + sin(t * 9.0) * 0.15   # spear held out front


func _croquet(delta: float) -> void:
	if pts.is_empty() or bob == null:
		return
	match st:
		0:   # walk to the ball
			var bp: Vector3 = bob.position - (Vector3(pts[tm_i() % pts.size()]) - bob.position).normalized() * 0.7
			if _move_to(bp, delta):
				st = 1
				tm = 1.2
		1:   # line up, swing
			_face_point(pts[tm_i() % pts.size()], delta)
			tm -= delta
			var k := clampf(1.0 - tm / 1.2, 0.0, 1.0)
			act = k
			prop.rotation.x = lerpf(-1.0, 0.8, ease(k, 4.0))
			if tm <= 0.0:
				st = 2
				tm = 0.0
		2:   # the ball rolls (it never goes through the hoop)
			var goal: Vector3 = Vector3(pts[tm_i() % pts.size()]) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
			var tw := create_tween()
			tw.tween_property(bob, "position", Vector3(goal.x, isle.gh(goal.x, goal.z), goal.z), 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			st = 3
			tm = 1.6
		3:
			tm -= delta
			prop.rotation.x = lerpf(prop.rotation.x, 0.0, 1.0 - exp(-4.0 * delta))
			act = 0.0
			if tm <= 0.0:
				hop_t = 0.0
				set_meta("hoop", int(get_meta("hoop", 0)) + 1)
				st = 0
				shout(["Bother.", "Missed. Splendidly.", "Hmph."].pick_random())


func tm_i() -> int:
	return int(get_meta("hoop", 0))


func _mimic(delta: float) -> void:
	if leader == null or not is_instance_valid(leader):
		return
	var off := Vector3(0.9, 0, -0.7).rotated(Vector3.UP, leader.model.rotation.y)
	var want: Vector3 = leader.position + off
	if Vector2(want.x - position.x, want.z - position.z).length() > 0.5:
		_move_to(want, delta)
	else:
		model.rotation.y = lerp_angle(model.rotation.y, leader.model.rotation.y, 1.0 - exp(-5.0 * delta))
	# copy the grown-up's pose a beat late (very seriously)
	var buf: Array = leader.act_buf
	var k: float = buf[0] if not buf.is_empty() else 0.0
	act = k
	match prop_kind:
		"cup":
			_pose_cup(k)
		"mallet":
			prop.rotation.x = lerpf(-1.0, 0.8, k) if k > 0.01 else 0.0
	body.scale = leader.body.scale
	model.rotation.x = leader.model.rotation.x - 0.08
	# ...and echo whatever the grown-up just said, a little late
	if leader.shout_t > 0.0 and leader.shout_t < 1.3 and echo_src == "":
		echo_src = leader.tag.text
		shout(echo_src.trim_suffix(".") + "!")
	elif leader.shout_t <= 0.0:
		echo_src = ""


func _face_point(p: Vector3, delta: float) -> void:
	var to := p - position
	if Vector2(to.x, to.z).length() > 0.05:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-5.0 * delta))


## Hop toward dst (island-local, y ignored). True when arrived.
func _move_to(dst: Vector3, delta: float) -> bool:
	var to := Vector3(dst.x - position.x, 0, dst.z - position.z)
	var dist := to.length()
	if dist < 0.3:
		return true
	var step := minf(speed * delta, dist)
	position.x += to.x / dist * step
	position.z += to.z / dist * step
	model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))
	moving = true
	hop_t += delta * (2.4 if not glide else 0.0) * (speed / 2.0 if speed > 2.0 else 1.0)
	return false


func _ground_snap() -> void:
	if role == "canoe":
		var gp := global_position
		position.y = 0.15 + sin(t * 1.4) * 0.05 + (Ocean.height_at(gp.x, gp.z) - Game.WATER_Y)
		return
	if absf(position.x - _gxz.x) + absf(position.z - _gxz.y) > 0.05:
		_gxz = Vector2(position.x, position.z)
		_g = isle.gh(position.x, position.z) if isle else 0.0
	var g := _g if fixed_y < -900.0 else fixed_y
	if glide:
		position.y = g
		model.rotation.z = sin(t * 1.6) * 0.05 if moving else lerpf(model.rotation.z, 0.0, 0.1)
		return
	var ph := fmod(hop_t, 1.0)
	if not moving and ph > 0.04:
		hop_t += get_process_delta_time() * 2.4
		ph = fmod(hop_t, 1.0)
	var lift := sin(ph * PI) * 0.45 * scale_k
	position.y = g + lift
	if role != "drum" and role != "carry" and role != "gather":
		var sq := 1.0 - 0.14 * maxf(0.0, 1.0 - ph * 6.0) * (1.0 if moving else 0.0) + 0.06 * sin(ph * PI) * (1.0 if moving else 0.0)
		body.scale = Vector3(1.0 + (1.0 - sq) * 0.7, sq, 1.0 + (1.0 - sq) * 0.7)


func _fish_tick(delta: float) -> void:
	if bob == null or (role != "fish" and role != "canoe"):
		return
	var tip := model.global_transform * (prop.transform * Vector3(0, 1.9, 1.6))
	var bw: Vector3 = global_position + model.global_basis.z * (3.4 if role == "fish" else 2.4)
	bw.y = Ocean.height_at(bw.x, bw.z) + 0.05 + sin(t * 3.0) * 0.04
	catch_cd -= delta
	if catch_cd < 1.2 and catch_cd > 0.0:
		bw.y -= 0.18 * absf(sin(t * 18.0))   # nibble!
	if catch_cd <= 0.0 and fish_t < 0.0:
		fish_t = 0.0
		catch_cd = randf_range(10.0, 20.0)
		if fish == null:
			fish = Node3D.new()
			add_child(fish)
			CM.place(fish, prop_mesh("fish"), "body")
		fish.visible = true
		cheer()
		shout(["GOT ONE!", "Fish!", "Dinner!", "A tiddler!"].pick_random())
	bob.global_position = bw
	var mid := (tip + bw) * 0.5
	var dv := tip - bw
	line_mi.global_position = mid
	if dv.length() > 0.01:
		line_mi.global_basis = Basis(Quaternion(Vector3.UP, dv.normalized())).scaled(Vector3(1, dv.length(), 1))
	if fish_t >= 0.0:
		fish_t += delta
		var k := clampf(fish_t / 1.1, 0.0, 1.0)
		var top := global_position + Vector3(0, height_of(kind) * scale_k + 0.4, 0)
		fish.global_position = bw.lerp(top, k) + Vector3(0, sin(k * PI) * 2.2, 0)
		fish.rotation.z = fish_t * 9.0
		if k >= 1.0:
			fish.visible = false
			fish_t = -1.0


# ================================================================ critter

## A fuzzy little Snuffle that the hunters chase round and round. Every so
## often it turns around and the hunters run away instead.
class Critter extends Node3D:
	var center := Vector3.ZERO
	var radius := 8.0
	var ang := 0.0
	var dir_s := 1.0
	var isle
	var t := 0.0
	var flip_cd := 9.0
	var body: Node3D

	func _ready() -> void:
		body = Node3D.new()
		add_child(body)
		var b := GM.begin()
		var fb := GM.begin()
		var fur := Color("b07a4a")
		CM.ball(b, 0.32, fur, Vector3(0, 0.3, 0), Vector3(1.1, 0.9, 1.2))
		for sx in [-1.0, 1.0]:
			CM.ball(b, 0.09, fur.darkened(0.15), Vector3(0.16 * sx, 0.62, -0.02), Vector3(0.7, 1.6, 0.6), Vector3(0, 0, -18 * sx))
		CM.ball(b, 0.09, Color("f4dcc0"), Vector3(0, 0.27, -0.38))
		for sx in [-1.0, 1.0]:
			var s := CM.surf(Vector3(0, 0.33, 0.05), 0.32, Vector3(1.1, 0.9, 1.2), 0.34 * sx, 0.12)
			CM.bead_eye(fb, s[0], s[1], 0.06)
		CM.ball(b, 0.05, Color("3a2a24"), Vector3(0, 0.3, 0.38))
		CM.commit(body, b, "body")
		CM.commit(body, fb, "flat", "", CM.FACE_VIS)
		t = randf() * 5.0

	func point_at(a: float) -> Vector3:
		var wob := 1.0 + 0.18 * sin(a * 3.0)
		var p := center + Vector3(cos(a) * radius * wob, 0, sin(a) * radius * 0.8 * wob)
		return p

	func _process(delta: float) -> void:
		var p = Game.player
		if p != null and is_instance_valid(p) and global_position.distance_to(p.global_position) > 170.0:
			return
		t += delta
		flip_cd -= delta
		if flip_cd <= 0.0:
			flip_cd = randf_range(7.0, 13.0)
			dir_s = -dir_s
		ang += delta * dir_s * (3.0 / radius) * (1.4 if dir_s < 0.0 else 1.0)
		var q := point_at(ang)
		var nx := point_at(ang + 0.05 * dir_s)
		position = Vector3(q.x, (isle.gh(q.x, q.z) if isle else 0.0) + absf(sin(t * 11.0)) * 0.25, q.z)
		rotation.y = atan2(nx.x - q.x, nx.z - q.z)
		body.scale = Vector3(1.0, 0.9 + absf(sin(t * 11.0)) * 0.15, 1.0)


# ================================================================ models

static func height_of(k: String) -> float:
	match k:
		"tomato": return 0.98
		"cucumber": return 1.6
		"carrot": return 1.45
		"pea": return 0.66
		"onion": return 1.25
		"potato": return 0.84
		"broccoli": return 1.25
		"pepper": return 1.1
		"eggplant": return 1.3
		"corn": return 1.45
		"radish": return 1.05
		"mushroom": return 1.05
		"asparagus": return 1.75
	return 1.0


static func width_of(k: String) -> float:
	match k:
		"tomato": return 0.54
		"cucumber", "carrot", "corn": return 0.38
		"pea": return 0.32
		"onion", "eggplant", "pepper": return 0.46
		"potato": return 0.55
		"broccoli": return 0.55
		"radish": return 0.4
		"mushroom": return 0.55
		"asparagus": return 0.26
	return 0.45


## Builds Body (toon + ink), Face (flat) and blinking Eyes under `model`.
static func build_model(model: Node3D, k: String, a: String, ac: Color, md: String, tn: Color) -> void:
	var key := "%s|%s|%s|%s|%s" % [k, a, ac.to_html(), md, tn.to_html()]
	var meshes: Array
	if _cache.has(key):
		meshes = _cache[key]
	else:
		meshes = _bake(k, a, ac, md, tn)
		_cache[key] = meshes
	var body := Node3D.new()
	body.name = "Body"
	model.add_child(body)
	CM.place(body, meshes[0], "body")
	CM.place(body, meshes[1], "flat", "Face", CM.FACE_VIS)
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = meshes[3]
	body.add_child(en)
	CM.place(en, meshes[2], "flat", "", CM.FACE_VIS)
	CM.life(model, [en], null, [], 0.0)


static func _bake(k: String, a: String, ac: Color, md: String, tn: Color) -> Array:
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var has_t := tn.a > 0.0
	var leaf := Color("4fa83d")
	var c := Vector3(0, 0.5, 0)     # face ellipsoid
	var r := 0.5
	var hs := Vector3.ONE
	var o := {"eu": 0.36, "ev": 0.08, "ew": 0.21, "eh": 0.28, "iris": Color("3a2416"), "blush": Color("ff8f9a"), "mood": md, "mouth_v": -0.3, "lash": false}
	var top := Vector3(0, height_of(k), 0)
	match k:
		"tomato":
			var red := tn if has_t else Color("e8402e")
			CM.ball(b, 0.5, red, Vector3(0, 0.48, 0), Vector3(1.08, 0.92, 1.0))
			for i in 5:
				var ang := i * TAU / 5.0
				CM.ball(b, 0.13, leaf, Vector3(cos(ang) * 0.15, 0.9, sin(ang) * 0.15), Vector3(1.4, 0.35, 0.7), Vector3(0, -rad_to_deg(ang), 0))
			CM.cyl(b, 0.04, 0.05, 0.14, leaf.darkened(0.2), Vector3(0, 0.98, 0))
			c = Vector3(0, 0.48, 0)
			hs = Vector3(1.08, 0.92, 1.0)
			o["blush"] = Color("ff9a7a")
		"cucumber":
			var g := tn if has_t else Color("4f9a3a")
			CM.cyl(b, 0.34, 0.36, 0.9, g, Vector3(0, 0.8, 0))
			CM.ball(b, 0.34, g, Vector3(0, 1.25, 0))
			CM.ball(b, 0.36, g, Vector3(0, 0.36, 0))
			for i in 4:
				var ang := i * 1.9 + 0.7
				CM.ball(b, 0.05, g.lightened(0.25), Vector3(cos(ang) * 0.34, 0.55 + i * 0.22, sin(ang) * 0.34 - 0.04))
			c = Vector3(0, 1.0, 0)
			r = 0.35
			o["eu"] = 0.4
			o["ew"] = 0.25
			o["eh"] = 0.32
			o["mouth_v"] = -0.42
		"carrot":
			var og := tn if has_t else Color("f2862a")
			CM.cyl(b, 0.4, 0.13, 1.05, og, Vector3(0, 0.7, 0))
			CM.ball(b, 0.13, og, Vector3(0, 0.17, 0))
			CM.ball(b, 0.4, og, Vector3(0, 1.22, 0), Vector3(1, 0.3, 1))
			for i in 3:
				CM.ball(b, 0.09, leaf, Vector3((i - 1) * 0.1, 1.42, 0), Vector3(0.8, 2.2, 0.8), Vector3(0, 0, (i - 1) * -22))
			c = Vector3(0, 0.98, 0)
			r = 0.34
			o["eu"] = 0.38
			o["ew"] = 0.24
			o["eh"] = 0.3
			o["mouth_v"] = -0.46
		"pea":
			var pg := tn if has_t else Color("8fd14f")
			CM.ball(b, 0.32, pg, Vector3(0, 0.32, 0))
			CM.cyl(b, 0.02, 0.03, 0.16, leaf.darkened(0.15), Vector3(0.03, 0.68, 0), Vector3(0, 0, -20))
			CM.ball(b, 0.05, leaf, Vector3(0.09, 0.76, 0), Vector3(1.6, 0.5, 1.0))
			c = Vector3(0, 0.32, 0)
			r = 0.32
			o["eu"] = 0.36
			o["ew"] = 0.23
			o["eh"] = 0.3
			o["ev"] = 0.1
		"onion":
			var on := tn if has_t else Color("e9d3ea")
			CM.ball(b, 0.46, on, Vector3(0, 0.46, 0), Vector3(1, 0.95, 1))
			CM.cyl(b, 0.03, 0.22, 0.38, on, Vector3(0, 0.98, 0))
			CM.cyl(b, 0.025, 0.03, 0.3, leaf, Vector3(0.04, 1.28, 0), Vector3(0, 0, -12))
			CM.ball(b, 0.08, on.darkened(0.25), Vector3(0, 0.03, 0), Vector3(1.2, 0.4, 1.2))
			c = Vector3(0, 0.46, 0)
			r = 0.46
			hs = Vector3(1, 0.95, 1)
			o["iris"] = Color("5a3a6a")
		"potato":
			var pt := tn if has_t else Color("c99a5e")
			CM.ball(b, 0.48, pt, Vector3(0, 0.42, 0), Vector3(1.15, 0.85, 0.95))
			for sp in [Vector3(-0.42, 0.55, -0.2), Vector3(0.3, 0.7, -0.3), Vector3(0.45, 0.3, -0.12)]:
				CM.ball(b, 0.045, pt.darkened(0.3), sp, Vector3(1, 1, 0.5))
			c = Vector3(0, 0.42, 0)
			r = 0.48
			hs = Vector3(1.15, 0.85, 0.95)
			o["ev"] = 0.12
		"broccoli":
			var stalk := Color("a6d46e")
			var fl := tn if has_t else Color("3f8f3a")
			CM.cyl(b, 0.34, 0.4, 0.75, stalk, Vector3(0, 0.375, 0))
			CM.ball(b, 0.34, fl, Vector3(0, 1.0, 0))
			for i in 5:
				var ang := i * TAU / 5.0 + 0.3
				CM.ball(b, 0.26, fl, Vector3(cos(ang) * 0.3, 0.86, sin(ang) * 0.3))
			c = Vector3(0, 0.36, 0)
			r = 0.38
			o["eu"] = 0.4
			o["ev"] = 0.12
			o["ew"] = 0.22
			o["eh"] = 0.3
			o["mouth_v"] = -0.38
		"pepper":
			var pp := tn if has_t else Color("e0352b")
			CM.ball(b, 0.44, pp, Vector3(0, 0.48, 0), Vector3(1, 1.05, 1))
			for ang in [deg_to_rad(30.0), deg_to_rad(150.0), deg_to_rad(270.0)]:
				CM.ball(b, 0.26, pp, Vector3(cos(ang) * 0.25, 0.52, sin(ang) * 0.25), Vector3(1, 1.5, 1))
			CM.cyl(b, 0.05, 0.07, 0.2, leaf.darkened(0.2), Vector3(0, 0.98, 0))
			CM.ball(b, 0.06, leaf.darkened(0.2), Vector3(0.06, 1.09, 0), Vector3(1.6, 0.8, 0.8))
			c = Vector3(0, 0.48, 0)
			r = 0.44
			hs = Vector3(1, 1.05, 1)
		"eggplant":
			var ep := tn if has_t else Color("6a3a9a")
			CM.ball(b, 0.46, ep, Vector3(0, 0.44, 0))
			CM.ball(b, 0.3, ep, Vector3(0, 0.9, -0.02), Vector3(1, 1.15, 1))
			CM.cyl(b, 0.16, 0.3, 0.12, leaf, Vector3(0, 1.2, -0.02))
			CM.cyl(b, 0.04, 0.05, 0.14, leaf.darkened(0.2), Vector3(0, 1.3, -0.02))
			c = Vector3(0, 0.5, 0)
			r = 0.46
			o["iris"] = Color("2a1a3a")
			o["blush"] = Color("ff8fd0")
		"corn":
			var cn := tn if has_t else Color("f5cf3a")
			CM.ball(b, 0.33, cn, Vector3(0, 0.7, 0), Vector3(1, 2.0, 1))
			for sx in [-1.0, 1.0]:
				CM.ball(b, 0.3, leaf, Vector3(0.24 * sx, 0.46, -0.04), Vector3(0.45, 1.5, 0.75), Vector3(0, 0, -12 * sx))
			CM.ball(b, 0.08, Color("c99a5e"), Vector3(0, 1.38, 0), Vector3(1.4, 1, 1))
			c = Vector3(0, 0.78, 0)
			r = 0.33
			hs = Vector3(1, 1.7, 1)
			o["eu"] = 0.4
			o["ew"] = 0.24
			o["eh"] = 0.3
			o["ev"] = 0.02
			o["mouth_v"] = -0.34
		"radish":
			var rd := tn if has_t else Color("d8385a")
			CM.ball(b, 0.4, rd, Vector3(0, 0.5, 0))
			CM.ball(b, 0.28, Color("f6eef0"), Vector3(0, 0.22, 0), Vector3(1, 0.8, 1))
			CM.cyl(b, 0.07, 0.01, 0.3, Color("f6eef0"), Vector3(0, 0.05, -0.18), Vector3(-60, 0, 0))
			for i in 3:
				CM.ball(b, 0.1, leaf, Vector3((i - 1) * 0.12, 1.0, 0), Vector3(0.8, 2.0, 0.6), Vector3(0, 0, (i - 1) * -25))
			c = Vector3(0, 0.52, 0)
			r = 0.4
		"mushroom":
			var cap := tn if has_t else Color("d9483b")
			CM.cyl(b, 0.27, 0.33, 0.62, Color("f4e6c8"), Vector3(0, 0.31, 0))
			CM.ball(b, 0.55, cap, Vector3(0, 0.74, 0), Vector3(1, 0.55, 1))
			for sp in [Vector3(0.0, 1.03, 0.05), Vector3(0.3, 0.92, 0.25), Vector3(-0.32, 0.9, 0.18)]:
				CM.ball(b, 0.09, Color("fff6e8"), sp, Vector3(1, 0.4, 1))
			c = Vector3(0, 0.3, 0)
			r = 0.32
			o["eu"] = 0.4
			o["ev"] = 0.06
			o["ew"] = 0.22
			o["eh"] = 0.3
			o["mouth_v"] = -0.4
		"asparagus":
			var ag := tn if has_t else Color("78b043")
			var tip := Color("6a5a8e")
			CM.cyl(b, 0.25, 0.27, 1.3, ag, Vector3(0, 0.65, 0))
			CM.ball(b, 0.26, ag, Vector3(0, 1.3, 0), Vector3(1, 0.8, 1))
			CM.ball(b, 0.21, tip, Vector3(0, 1.5, 0), Vector3(1, 1.3, 1))
			CM.cyl(b, 0.0, 0.14, 0.2, tip, Vector3(0, 1.72, 0))
			CM.cyl(b, 0.02, 0.1, 0.16, ag.darkened(0.15), Vector3(0, 0.62, 0.24), Vector3(30, 0, 0), 6)
			c = Vector3(0, 1.05, 0)
			r = 0.27
			o["eu"] = 0.42
			o["ew"] = 0.26
			o["eh"] = 0.26
			o["ev"] = 0.06
			o["mouth_v"] = -0.44
			o["lash"] = true
			o["brow"] = ag.darkened(0.5)
			o["blush"] = Color("ffb0c0")
	# --- the ONE accessory
	var band_y := c.y + r * hs.y * 0.6
	var band_r := r * hs.x * 0.8 + 0.01
	if k in ["carrot", "corn", "cucumber", "asparagus", "broccoli", "mushroom"]:
		band_y = c.y + r * hs.y * 0.62
		band_r = r * 0.82
	if k == "mushroom":
		band_y = 0.62
		band_r = 0.28
	if k == "broccoli":
		band_y = 1.2
		band_r = 0.26
	match a:
		"headband":
			CM.torus(b, band_r - 0.02, band_r + 0.05, ac, Vector3(0, band_y, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
		"crown":
			CM.torus(b, band_r - 0.02, band_r + 0.05, ac, Vector3(0, band_y, 0), Vector3.ZERO, Vector3(1, 1.2, 1))
			for i in 3:
				var ang := PI * 0.5 + (i - 1) * 0.55
				CM.cyl(b, 0.0, 0.08, 0.22, Color("ffd23f"), Vector3(cos(ang) * band_r, band_y + 0.12, sin(ang) * band_r))
		"straw":
			CM.cyl(b, 0.02, 0.36, 0.2, Color("e8c860"), top + Vector3(0, 0.02, 0))
		"tophat":
			CM.cyl(b, 0.2, 0.2, 0.36, Color("221a26"), top + Vector3(0, 0.16, 0))
			CM.cyl(b, 0.3, 0.3, 0.03, Color("221a26"), top + Vector3(0, 0.0, 0))
			CM.cyl(b, 0.205, 0.205, 0.06, ac, top + Vector3(0, 0.05, 0))
		"monocle":
			var s := CM.surf(c, r, hs, o["eu"], o["ev"])
			var n: Vector3 = s[1]
			GM.add(b, _torus_m(), Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis.from_scale(Vector3.ONE * r * o["ew"] * 1.25), s[0] + n * 0.03), Color("e8c23a"))
	var eo := c + Vector3(0, 0, r * hs.z * 0.85)
	CM.face(fb, eb, eo, c, r, hs, o)
	return [GM.commit(b), GM.commit(fb), GM.commit(eb), eo]


static var _tor: TorusMesh

static func _torus_m() -> TorusMesh:
	if _tor == null:
		_tor = TorusMesh.new()
		_tor.inner_radius = 0.82
		_tor.outer_radius = 1.0
		_tor.rings = 16
		_tor.ring_segments = 6
	return _tor


## Props: one baked mesh each (model space; facing +Z).
static func prop_mesh(k: String) -> ArrayMesh:
	if _props.has(k):
		return _props[k]
	var b := GM.begin()
	var wood := Color("a8743f")
	match k:
		"spear":
			CM.cyl(b, 0.03, 0.035, 1.6, wood, Vector3(0, 0.8, 0), Vector3.ZERO, 6)
			CM.cyl(b, 0.0, 0.08, 0.24, Color("8d8a99"), Vector3(0, 1.7, 0), Vector3.ZERO, 6)
			CM.ball(b, 0.06, Color("e0453a"), Vector3(0, 1.52, 0), Vector3(1, 0.6, 1))
		"stick":
			CM.cyl(b, 0.035, 0.04, 1.3, wood, Vector3(0, 0.65, 0), Vector3.ZERO, 6)
			CM.ball(b, 0.08, Color("4fa83d"), Vector3(0.02, 1.32, 0), Vector3(1.5, 0.6, 0.6))
		"rod":
			CM.cyl(b, 0.018, 0.035, 2.4, wood, Vector3(0, 1.0, 0.9), Vector3(48, 0, 0), 6)
		"logs":
			for i in 3:
				CM.cyl(b, 0.09, 0.09, 0.8, Color("8a5a2b"), Vector3((i - 1) * 0.17, 0.09 + (0.13 if i == 1 else 0.0), 0), Vector3(90, 0, 0), 8)
		"spoon":
			CM.cyl(b, 0.025, 0.025, 0.8, wood, Vector3(0, 0.4, 0), Vector3.ZERO, 6)
			CM.ball(b, 0.08, wood, Vector3(0, 0.0, 0), Vector3(1, 0.5, 1.3))
		"drum":
			CM.cyl(b, 0.3, 0.26, 0.55, Color("b5653a"), Vector3(0, 0.28, 0))
			CM.cyl(b, 0.31, 0.31, 0.04, Color("f2e0b8"), Vector3(0, 0.57, 0))
			CM.torus(b, 0.27, 0.32, Color("7a3a1a"), Vector3(0, 0.14, 0))
		"hammer":
			CM.cyl(b, 0.03, 0.03, 0.6, wood, Vector3(0, 0.3, 0), Vector3.ZERO, 6)
			CM.box(b, Vector3(0.24, 0.12, 0.12), Color("8d8a99"), Vector3(0, 0.62, 0))
		"spyglass":
			CM.cyl(b, 0.06, 0.08, 0.5, Color("c9a040"), Vector3(0, 0, 0.2), Vector3(90, 0, 0), 8)
		"basket":
			CM.cyl(b, 0.28, 0.22, 0.3, Color("d9a95a"), Vector3(0, 0.15, 0))
			for i in 3:
				CM.ball(b, 0.09, [Color("e0453a"), Color("8a3ab8"), Color("ffd23f")][i], Vector3((i - 1) * 0.12, 0.32, 0.02))
		"cup":
			CM.cyl(b, 0.08, 0.06, 0.1, Color("f7f3ea"), Vector3(0, 0.05, 0), Vector3.ZERO, 10)
			CM.cyl(b, 0.12, 0.12, 0.015, Color("f7f3ea"), Vector3(0, -0.005, 0), Vector3.ZERO, 10)
			CM.torus(b, 0.02, 0.035, Color("f7f3ea"), Vector3(0.09, 0.05, 0), Vector3(90, 0, 0))
		"tray":
			CM.cyl(b, 0.34, 0.34, 0.03, Color("d8d8e0"), Vector3(0, 0, 0), Vector3.ZERO, 14)
			CM.cyl(b, 0.08, 0.1, 0.18, Color("f7f3ea"), Vector3(0, 0.1, 0), Vector3.ZERO, 10)
			CM.ball(b, 0.035, Color("f7f3ea"), Vector3(0, 0.21, 0))
		"mallet":
			CM.cyl(b, 0.025, 0.025, 0.9, wood, Vector3(0, 0.45, 0), Vector3.ZERO, 6)
			CM.cyl(b, 0.07, 0.07, 0.26, Color("3f6fd9"), Vector3(0, 0.0, 0), Vector3(0, 0, 90), 8)
		"canoe":
			CM.ball(b, 1.0, Color("8a5a2b"), Vector3(0, 0.05, 0), Vector3(0.55, 0.32, 1.9))
			CM.ball(b, 0.85, Color("5a3a1e"), Vector3(0, 0.2, 0), Vector3(0.45, 0.12, 1.7))
			CM.cyl(b, 0.03, 0.03, 1.0, wood, Vector3(0.55, 0.35, -0.5), Vector3(70, 0, -10), 6)
		"fish":
			CM.ball(b, 0.16, Color("ff9a3a"), Vector3.ZERO, Vector3(0.6, 0.8, 1.4))
			CM.cyl(b, 0.0, 0.14, 0.16, Color("ff9a3a"), Vector3(0, 0, -0.26), Vector3(-90, 0, 0), 6)
	_props[k] = GM.commit(b)
	return _props[k]
