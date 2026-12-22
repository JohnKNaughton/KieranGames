extends RefCounted
## BIOSLOP "Stuck Interns" (HEROES agent): goofy lab interns wrapped in slop
## cocoons and tied to posts. Shoot or touch one to free it: it wriggles out,
## salutes, tosses its item (bs_main.spawn_pickup) and runs off screen left.
##
## API:
##   var Captives = load("res://scripts/bs_captives.gd")
##   Captives.spawn(at: Vector3, item: String, biome: String = "") -> Node3D
##       (spawn(item, at) works too: bs_main.spawn_captive calls it that way.
##       An empty biome reads bs_main.mission.biome.)
##       Adds itself under bs_main.mission (else bs_main, else stays unparented:
##       check get_parent() == null and add it yourself). `at` = feet on the
##       ground, z should be 0. biome picks the look: beach/city/launch = lab
##       coat, trench = scuba, station/moon = astronaut, core/"" = by position.
##   The node (hittable, group "bs_hittable" + "bs_captive"):
##       team = -1, alive (true until freed), bs_box() -> Rect2, bs_hit(...)
##       free_now(from: Node = null)     frees it (same as being shot/touched)
##       item: String, freed: bool, item_given: bool, dropped: Node3D (pickup or null)
##       signal released(item: String, at: Vector3)
##   Touch: any node in bs_main.players (alive, team 0) whose bs_box overlaps.
##   Score: +500 to the rescuer's slot (if `from` has `slot`).
## All timing is physics-step based (tests wait on `item_given`).

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const LOOKS := ["lab", "scuba", "astro"]
static var _cache := {}


static func look_for(biome: String, at: Vector3) -> String:
	match biome:
		"trench": return "scuba"
		"station", "moon": return "astro"
		"beach", "city", "launch": return "lab"
	return LOOKS[posmod(int(floor(at.x / 7.0)), LOOKS.size())]


static func spawn(a, b, biome: String = "") -> Node3D:
	# accepts spawn(at, item) or spawn(item, at) (bs_main calls the latter)
	var at := Vector3.ZERO
	var item := ""
	if a is Vector3:
		at = a
		item = str(b)
	else:
		item = str(a)
		at = b if b is Vector3 else Vector3.ZERO
	var main: Node = null
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		main = (ml as SceneTree).get_first_node_in_group("bs_main")
	var host: Node = null
	if main != null:
		var m = main.get("mission")
		host = m if m is Node else main
		if biome == "" and m is Node and "biome" in m:
			biome = str(m.get("biome"))
	var look := look_for(biome, at)
	var n := Intern.new()
	n.name = "StuckIntern"
	n.item = item
	n.look = look
	_build(n, look, int(absf(at.x * 3.1)) % 3)
	n.position = at
	if host != null:
		host.add_child(n)
		n.global_position = at
	return n


static func _meshes(look: String, var_i: int) -> Array:
	var key := "%s|%d" % [look, var_i]
	if _cache.has(key):
		return _cache[key]
	var skins := [Color("f7cfa8"), Color("c98d5e"), Color("8a5a3a")]
	var hairs := [Color("6b3f22"), Color("2a1d24"), Color("e8b44a")]
	var skin: Color = skins[var_i]
	var hair: Color = hairs[(var_i + 1) % 3]
	var b := GM.begin()          # body (freed intern)
	var fb := GM.begin()
	var eb := GM.begin()
	var ab := GM.begin()         # arms (one mesh, waved/saluted)
	var lb := GM.begin()         # leg
	var hc := Vector3(0, 1.22, 0.02)
	var hr := 0.33
	var top := Color("f4f1ea")
	var pants := Color("4a5a8a")
	var shoe := Color("3a2a22")
	match look:
		"scuba":
			top = Color("ff8a2a")
			pants = Color("ff8a2a")
			shoe = Color("2a6ad0")
		"astro":
			top = Color("e8eef4")
			pants = Color("e8eef4")
			shoe = Color("8a98a8")
	CM.cyl(lb, 0.065, 0.065, 0.36, pants, Vector3(0, -0.2, 0))
	CM.ball(lb, 0.1, shoe, Vector3(0, -0.4, 0.05), Vector3(1.0, 0.6, 1.5))
	CM.cyl(b, 0.22, 0.3, 0.55, top, Vector3(0, 0.75, 0))
	if look == "lab":
		CM.box(b, Vector3(0.03, 0.45, 0.02), top.darkened(0.15), Vector3(0, 0.72, 0.27), Vector3(-8, 0, 0))
		CM.box(b, Vector3(0.12, 0.2, 0.02), Color("4fa3ff"), Vector3(0.12, 0.86, 0.24))   # name badge lanyard
		CM.box(b, Vector3(0.09, 0.07, 0.02), Color.WHITE, Vector3(0.12, 0.78, 0.25))
	CM.ball(b, hr, skin, hc)
	match look:
		"lab":
			CM.ball(b, 0.35, hair, hc + Vector3(0, 0.12, -0.05), Vector3(1.05, 0.7, 1.0))
			for i in 4:
				CM.ball(b, 0.09, hair, hc + Vector3(-0.2 + i * 0.13, 0.32, 0.1), Vector3(1, 1.4, 1), Vector3(0, 0, -30 + i * 20))
		"scuba":
			CM.ball(b, 0.35, Color("2a2c3a"), hc + Vector3(0, 0.08, -0.03), Vector3(1.04, 0.8, 1.0))
			CM.torus(b, 0.3, 0.36, Color("2a2c3a"), hc + Vector3(0, 0.06, 0.0), Vector3(-10, 0, 0), Vector3(1, 0.7, 1))
			CM.torus(b, 0.2, 0.26, Color("2a6ad0"), hc + Vector3(0, -0.02, 0.27), Vector3(90, 0, 0), Vector3(1.25, 1, 0.75))
			CM.cyl(b, 0.03, 0.03, 0.45, Color("ffd23f"), hc + Vector3(0.3, 0.18, 0.0))       # snorkel
		"astro":
			CM.torus(b, 0.32, 0.4, Color("8a98a8"), hc + Vector3(0, -0.3, 0), Vector3.ZERO, Vector3(1, 1.2, 1))
			CM.ball(b, 0.36, Color("e8eef4"), hc + Vector3(0, 0.1, -0.08), Vector3(1.05, 0.9, 0.9))
			CM.cyl(b, 0.015, 0.015, 0.25, Color("8a98a8"), hc + Vector3(0.2, 0.42, -0.05))
			CM.ball(b, 0.045, Color("e0453a"), hc + Vector3(0.2, 0.55, -0.05))
	var o := {"eu": 0.36, "ev": -0.04, "ew": 0.2, "eh": 0.26, "iris": Color("3a2416"), "mood": "o", "mouth_v": -0.42, "blush": Color("f59a9a"), "brow": hair.darkened(0.3)}
	if look == "lab":
		for sx in [-1.0, 1.0]:      # big round glasses
			var sp := CM.surf(hc, hr, Vector3.ONE, 0.36 * sx, -0.06)
			CM.dot(fb, sp[0], sp[1], 0.095, 0.095, CM.INK, 0.0)
			CM.dot(fb, sp[0], sp[1], 0.08, 0.08, skin.lightened(0.2), 0.002)
	var eo := hc + Vector3(0, 0, hr * 0.85)
	CM.face(fb, eb, eo, hc, hr, Vector3.ONE, o)
	# one arm, hanging from its shoulder pivot (used twice)
	CM.cyl(ab, 0.06, 0.055, 0.38, top, Vector3(0, -0.18, 0))
	CM.ball(ab, 0.08, skin if look == "lab" else Color("e8eef4") if look == "astro" else Color("2a2c3a"), Vector3(0, -0.39, 0))
	# the slop cocoon + post (removed on release)
	var cb := GM.begin()
	var slop := Color("8bd43a")
	var slop2 := Color("b05ad0")
	CM.ball(cb, 0.42, slop, Vector3(0, 0.72, 0), Vector3(1.0, 1.55, 0.9), Vector3.ZERO, 18)
	for i in 5:
		var ang := i * 1.3
		CM.ball(cb, 0.16, slop2 if i % 2 == 0 else slop.lightened(0.15), Vector3(cos(ang) * 0.32, 0.35 + i * 0.17, sin(ang) * 0.2 + 0.12), Vector3(1.2, 0.7, 0.8))
	for p in [Vector3(0.2, 0.12, 0.2), Vector3(-0.25, 0.08, 0.1), Vector3(0.05, 0.02, 0.28)]:
		CM.ball(cb, 0.09, slop, p, Vector3(0.8, 1.6, 0.8))
	CM.torus(cb, 0.38, 0.46, Color("c9a26a"), Vector3(0, 0.55, 0), Vector3.ZERO, Vector3(1, 1.4, 0.95))   # rope
	CM.torus(cb, 0.4, 0.48, Color("c9a26a"), Vector3(0, 0.95, 0), Vector3.ZERO, Vector3(1, 1.4, 0.95))
	var pb := GM.begin()
	CM.cyl(pb, 0.09, 0.11, 1.9, Color("8a5a3a"), Vector3(0, 0.95, -0.42))
	CM.ball(pb, 0.12, Color("8a5a3a").lightened(0.1), Vector3(0, 1.9, -0.42), Vector3(1, 0.5, 1))
	CM.box(pb, Vector3(0.5, 0.3, 0.04), Color("f4f1ea"), Vector3(0, 1.72, -0.3), Vector3(0, 0, 4))     # "HELP" sign
	CM.box(pb, Vector3(0.36, 0.06, 0.01), Color("e0453a"), Vector3(0, 1.74, -0.275), Vector3(0, 0, 4))
	var out := [GM.commit(b), GM.commit(fb), GM.commit(eb), eo, GM.commit(ab), GM.commit(lb), GM.commit(cb), GM.commit(pb)]
	_cache[key] = out
	return out


static func _build(n: Node3D, look: String, var_i: int) -> void:
	var m := _meshes(look, var_i)
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	CM.place(body, m[0], "body", "Mesh")
	CM.place(body, m[1], "flat", "Face")
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = m[3]
	body.add_child(en)
	CM.place(en, m[2], "flat", "")
	var arms: Array = []
	for sx in [-1.0, 1.0]:
		var ap := Node3D.new()
		ap.position = Vector3(sx * 0.29, 0.98, 0)
		ap.rotation.z = sx * 0.12
		body.add_child(ap)
		CM.place(ap, m[4], "body", "")
		arms.append(ap)
	var legs: Array = []
	for sx in [-1.0, 1.0]:
		var lp := Node3D.new()
		lp.position = Vector3(sx * 0.12, 0.45, 0)
		body.add_child(lp)
		CM.place(lp, m[5], "body", "")
		legs.append(lp)
	var coc := CM.place(n, m[6], "body", "Cocoon")
	var post := CM.place(n, m[7], "body", "Post")
	CM.life(n, [en], null, [], 0.0)
	var it := n as Intern
	it.body = body
	it.arms = arms
	it.legs = legs
	it.cocoon = coc
	it.post = post


## The live captive node.
class Intern extends Node3D:
	signal released(item: String, at: Vector3)
	var team := -1
	var alive := true
	var item := ""
	var look := "lab"
	var freed := false
	var item_given := false
	var dropped: Node3D
	var body: Node3D
	var arms: Array = []         # [left, right] shoulder pivots
	var legs: Array = []
	var cocoon: Node3D
	var post: Node3D
	var _t := 0.0
	var _ft := -1.0          # time since freed
	var _rescuer: Node
	var _run_x := 0.0

	func _ready() -> void:
		add_to_group("bs_hittable")
		add_to_group("bs_captive")

	func bs_box() -> Rect2:
		var p := global_position if is_inside_tree() else position
		return Rect2(p.x - 0.5, p.y, 1.0, 1.7)

	func bs_hit(_dmg: float, _at: Vector3, _kind: String, from: Node) -> void:
		if not alive:
			return
		if from != null and "team" in from and int(from.get("team")) != 0:
			return
		free_now(from)

	func free_now(from: Node = null) -> void:
		if freed:
			return
		freed = true
		alive = false
		_rescuer = from
		_ft = 0.0
		var main := _main()
		if main != null:
			var sfx = main.get("sfx")
			if sfx != null and sfx.has_method("play_at"):
				sfx.play_at("captive_free", global_position)
			var fx = main.get("fx")
			if fx != null and fx.has_method("goo"):
				fx.goo(global_position + Vector3(0, 0.8, 0), 10, Color("8bd43a"))
			var pts := 500
			var chain := 1
			if from != null and from.get("rescue_chain") != null:
				chain = int(from.get("rescue_chain")) + 1
				from.set("rescue_chain", chain)
				pts = 500 * mini(chain, 5)
			if main.has_method("add_style"):
				main.add_style(12.0)
			if fx != null:
				if fx.has_method("ring"):
					fx.ring(global_position + Vector3(0, 0.9, 0), 0.3, 1.9, 0.28, Color(1.45, 1.38, 0.55, 0.85))
				if fx.has_method("confetti"):
					fx.confetti(global_position + Vector3(0, 1.2, 0), 10 + mini(chain * 4, 16))
				if chain >= 2 and fx.has_method("text"):
					fx.text(global_position + Vector3(0, 2.6, 0), "%dx RESCUE! +%d" % [chain, pts], Color("ffe855"), 1.05)
			if from != null and "slot" in from and main.has_method("add_score"):
				main.add_score(int(from.get("slot")), pts, global_position + Vector3(0, 2.0, 0))

	func _main() -> Node:
		if not is_inside_tree():
			return null
		return get_tree().get_first_node_in_group("bs_main")

	func _physics_process(delta: float) -> void:
		_t += delta
		if not freed:
			# struggling in the cocoon: a little wobble + touch check
			body.rotation.z = sin(_t * 5.0) * 0.06
			cocoon.rotation.z = sin(_t * 5.0) * 0.06
			cocoon.scale = Vector3(1.0 + sin(_t * 9.0) * 0.02, 1.0 - sin(_t * 9.0) * 0.02, 1.0)
			_touch_check()
			return
		_ft += delta
		var main := _main()
		if _ft < 0.45:
			# wriggle out: cocoon shakes, shrinks, splats
			var k := _ft / 0.45
			cocoon.rotation.z = sin(_ft * 50.0) * 0.2 * (1.0 - k)
			cocoon.scale = Vector3.ONE * (1.0 + k * 0.35)
			cocoon.position.y = -k * 0.8
			body.rotation.z = sin(_ft * 40.0) * 0.15
			body.position.y = sin(k * PI) * 0.3
			if k > 0.75:
				cocoon.visible = false
		elif _ft < 1.15:
			cocoon.visible = false
			body.rotation.z = 0.0
			body.position.y = 0.0
			body.rotation.y = lerpf(body.rotation.y, 0.0, 0.3)
			# salute (right arm up to the brow) ... then toss the item
			var sk := clampf((_ft - 0.45) / 0.15, 0.0, 1.0)
			var ra := arms[1] as Node3D
			ra.rotation = Vector3(-2.0 * sk, 0.0, 0.12 - 0.85 * sk)
			(arms[0] as Node3D).rotation = Vector3(0, 0, -0.12)
			if _ft > 0.85 and not item_given:
				_give(main)
		else:
			if not item_given:
				_give(main)
			# run off screen left: windmill arms, cartoon legs, a hop now and then
			var rt := _ft - 1.15
			body.rotation.y = -PI * 0.5
			for i in arms.size():
				(arms[i] as Node3D).rotation = Vector3(rt * 25.0 + i * PI, 0, 0)
			for i in legs.size():
				(legs[i] as Node3D).rotation.x = sin(rt * 24.0 + i * PI) * 1.1
			body.position.y = absf(sin(rt * 12.0)) * 0.18
			body.rotation.x = 0.0
			body.rotation.z = sin(rt * 12.0) * 0.12
			var spd := minf(9.0, 2.0 + rt * 14.0)
			position.x -= spd * delta
			_run_x += spd * delta
			post.position.x += spd * delta      # the post stays behind
			var gone := _run_x > 40.0 or rt > 6.0
			if main != null and main.has_method("screen_rect"):
				var r: Rect2 = main.screen_rect()
				if global_position.x < r.position.x - 3.0:
					gone = true
			if gone:
				queue_free()

	func _give(main: Node) -> void:
		item_given = true
		var at := (global_position if is_inside_tree() else position) + Vector3(0.6, 1.4, 0)
		if main != null and main.has_method("spawn_pickup") and item != "":
			var p = main.spawn_pickup(item, at)
			if p is Node3D:
				dropped = p
		var sfx = main.get("sfx") if main != null else null
		if sfx != null and sfx.has_method("play_at"):
			sfx.play_at("thanks", at)
		released.emit(item, at)

	func _touch_check() -> void:
		var main := _main()
		if main == null:
			return
		var ps = main.get("players")
		if not (ps is Array):
			return
		var me := bs_box()
		for p in ps:
			if p == null or not is_instance_valid(p) or not p.has_method("bs_box"):
				continue
			if "alive" in p and not bool(p.get("alive")):
				continue
			var r: Rect2 = p.bs_box()
			if r.intersects(me):
				free_now(p)
				return
