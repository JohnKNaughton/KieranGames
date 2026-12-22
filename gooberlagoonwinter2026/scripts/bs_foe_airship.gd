extends "res://scripts/bs_enemy.gd"
## BIOSLOP airship mini-bosses (FOES): slop_blimp, goon_carrier, moon_mothership.
## Spawned like any foe (Enemies.spawn / waves). They enter from the right edge,
## cross the screen slowly at the spawn height (x is screen-relative, so they
## keep coming while the camera scrolls), drop troops and telegraphed bombs,
## and show a health bar while on screen. Escaping off the left edge = no score.
## Parts (bs_foe_part): two ENGINES (breakable, x1.5: each one lost slows it and
## it smokes) and the GONDOLA / bridge / beam-port (x1.5). The big envelope or
## hull itself takes x1. On death it tips nose-down and crashes spectacularly.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const PartScr = preload("res://scripts/bs_foe_part.gd")

const NAMES := {"slop_blimp": "THE LADY SLOPPINGTON", "goon_carrier": "GOON CARRIER", "moon_mothership": "THE MOTHERSHIP"}

var x_local := 0.0
var engines: Array = []
var eng_parts: Array = []
var gondola_part: Node3D
var drop_t := 2.5
var bomb_t := 2.0
var bomb_tell := -1.0
var engines_lost := 0
var crashing := false
var shown_bar := false
var hull_c := Color.WHITE
var _horned := false            # AUDIO: horn once on entry, engine drone while on screen


func _ready() -> void:
	if kind != "":
		name = kind.to_upper()     # a readable node name (hits already report `kind`)
	add_to_group("bs_hittable")
	add_to_group("bs_enemy")
	add_to_group("bs_airship")
	main = get_tree().get_first_node_in_group("bs_main")
	home = global_position
	awake = true
	contact = false
	touch_dmg = 0.0   # flying into the hull is harmless: only bombs and troops hurt
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	body = Node3D.new()
	body.name = "Body"
	model.add_child(body)
	match kind:
		"goon_carrier":
			_build_carrier()
		"moon_mothership":
			_build_mothership()
		_:
			_build_blimp()
	pupils = body.find_child("Pupils", true, false) as Node3D
	if pupils:
		_pupil_home = pupils.position
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mi)
	var sr := _screen()
	x_local = (sr.size.x + size.x * 0.5 + 2.0) if sr.size.x > 0.0 else 0.0
	if sr.size.x > 0.0:
		global_position.x = sr.position.x + x_local
	if easy():
		speed *= 0.8
	if elite:
		_elite_dress()


func _elite_hp_k() -> float:
	return 1.5


func _elite_speed_k() -> float:
	return 1.1


func easy() -> bool:
	return _easy()


func _yaw_for(_f: int) -> float:
	return 0.0


func _engine(at: Vector3, col: Color, prop: bool) -> Node3D:
	var en := Node3D.new()
	en.position = at
	body.add_child(en)
	var b := GM.begin()
	CM.ball(b, 0.55, col, Vector3.ZERO, Vector3(1.4, 0.8, 0.8))
	CM.cyl(b, 0.08, 0.08, 1.0, Models.STEEL, Vector3(0, 0.6, 0), Vector3.ZERO, 6)
	CM.commit(en, b)
	if prop:
		var p := Node3D.new()
		p.name = "Prop"
		p.position = Vector3(0, 0, 0.5)
		en.add_child(p)
		var pb := GM.begin()
		for i in 3:
			CM.ball(pb, 0.6, Models.CREAM, Vector3.ZERO, Vector3(0.22, 1.0, 0.05), Vector3(0, 0, i * 120.0))
		CM.commit(p, pb)
		props.append(p)
	else:
		var g := Node3D.new()
		g.position = Vector3(0.75, 0, 0)
		en.add_child(g)
		var gb := GM.begin()
		CM.cyl(gb, 0.35, 0.05, 0.8, Color("ffb03a"), Vector3(0.3, 0, 0), Vector3(0, 0, -90), 10)
		CM.commit(g, gb, "flat")
	engines.append(en)
	return en


func _parts(gond: Rect2, e1: Vector3, e2: Vector3) -> void:
	gondola_part = PartScr.make(self, self, "gondola", gond, Vector3.ZERO, 1.5, -1.0, false)
	for e in [e1, e2]:
		eng_parts.append(PartScr.make(self, self, "engine", Rect2(-0.8, -0.6, 1.6, 1.2), e, 1.5, max_hp * 0.12, false))


func _build_blimp() -> void:
	hull_c = Color("b07ae8")
	var b := GM.begin()
	CM.ball(b, 1.7, hull_c, Vector3.ZERO, Vector3(2.7, 1.0, 1.0), Vector3.ZERO, 24)
	for i in 4:
		CM.torus(b, 1.6, 1.75, hull_c.darkened(0.2), Vector3(-2.4 + i * 1.6, 0, 0), Vector3(0, 0, 90), Vector3(1, 0.06, 1) * Vector3(1, 1, 1))
	for a in [0.0, 90.0, -90.0]:
		CM.box(b, Vector3(1.4, 0.1, 1.2), Models.FEZ, Vector3(4.4, 0, 0), Vector3(a, 0, 0))     # tail fins
	CM.box(b, Vector3(1.4, 1.0, 0.1), Models.BRASS, Vector3(0.5, 0.3, 1.66))                   # "B" crest
	CM.ball(b, 0.3, Models.FEZ, Vector3(0.5, 0.3, 1.72), Vector3(1.2, 1.2, 0.3))
	# gondola (the Baron's tea room) under the belly
	CM.box(b, Vector3(3.0, 1.0, 1.3), Models.BRASS, Vector3(-0.5, -2.2, 0))
	for i in 4:
		CM.box(b, Vector3(0.4, 0.4, 0.05), Color("bfe9ff"), Vector3(-1.6 + i * 0.75, -2.15, 0.67))
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.04, 0.04, 0.9, CM.INK, Vector3(-0.5 + sx * 1.2, -1.5, 0), Vector3.ZERO, 4)
	Models._eyes(b, body, Vector3(-4.0, 0.35, 0.75), 0.35, 0.42, 12.0, hull_c.darkened(0.3))   # the blimp has a face
	Models._mouth(b, Vector3(-4.3, -0.4, 0.7), 0.3, 0.12)
	CM.commit(body, b)
	_engine(Vector3(-2.6, -1.4, 1.0), Models.STEEL, true)
	_engine(Vector3(2.4, -1.4, 1.0), Models.STEEL, true)
	_parts(Rect2(-2.1, -2.8, 3.2, 1.2), Vector3(-2.6, -1.4, 0), Vector3(2.4, -1.4, 0))


func _build_carrier() -> void:
	hull_c = Color("8f93a8")
	var b := GM.begin()
	CM.ball(b, 1.6, hull_c, Vector3(0, -0.2, 0), Vector3(3.4, 0.8, 1.1))
	CM.box(b, Vector3(10.0, 0.3, 2.4), hull_c.lightened(0.15), Vector3(0, 0.45, 0))      # deck
	for i in 8:
		CM.box(b, Vector3(0.6, 0.05, 0.2), Models.HAZ, Vector3(-4.2 + i * 1.2, 0.62, 0.9))
	CM.box(b, Vector3(1.6, 1.6, 1.4), Models.SUIT, Vector3(2.5, 1.4, -0.3))                # bridge tower
	CM.cyl(b, 0.3, 0.35, 0.4, Models.FEZ, Vector3(2.5, 2.4, -0.3), Vector3.ZERO, 12)
	Models._eyes(b, body, Vector3(2.5, 1.55, 0.45), 0.22, 0.3, 14.0, Models.SUIT.darkened(0.3))
	CM.box(b, Vector3(2.2, 0.9, 1.0), Models.BRASS, Vector3(-0.5, -1.65, 0))             # troop hatch
	CM.commit(body, b)
	_engine(Vector3(-3.6, -1.2, 1.0), Models.STEEL, false)
	_engine(Vector3(3.6, -1.2, 1.0), Models.STEEL, false)
	_parts(Rect2(-1.7, -2.2, 2.4, 1.0), Vector3(-3.6, -1.2, 0), Vector3(3.6, -1.2, 0))


func _build_mothership() -> void:
	hull_c = Color("c8c8d8")
	var b := GM.begin()
	CM.ball(b, 2.0, hull_c, Vector3.ZERO, Vector3(2.5, 0.42, 1.2))
	CM.torus(b, 4.3, 5.0, Color("6ad0ff"), Vector3(0, -0.1, 0), Vector3.ZERO, Vector3(1, 1, 0.48))
	CM.ball(b, 1.5, Color(0.75, 0.95, 1.0), Vector3(0, 0.7, -0.4), Vector3(1.2, 0.8, 0.6))
	CM.ball(b, 1.1, Models.SLOP, Vector3(0, 0.75, 0.3), Vector3(1.2, 0.85, 0.75))
	Models._eyes(b, body, Vector3(0, 1.05, 1.05), 0.25, 0.32)
	Models._mouth(b, Vector3(0, 0.5, 1.1), 0.2, 0.1)
	CM.cyl(b, 0.8, 1.1, 0.5, Color("ffd23f"), Vector3(0, -0.9, 0), Vector3.ZERO, 16)      # beam port
	CM.commit(body, b)
	var gl := Node3D.new()
	gl.name = "Glow"
	gl.position = Vector3(0, -0.4, 0)
	body.add_child(gl)
	var gb := GM.begin()
	for i in 10:
		var a := TAU * i / 10.0
		CM.ball(gb, 0.16, Color("ffe14a") if i % 2 == 0 else Color("ff5ad0"), Vector3(cos(a) * 4.4, 0, sin(a) * 1.9))
	CM.commit(gl, gb, "flat")
	glow = gl
	_engine(Vector3(-3.4, -0.9, 1.0), Color("b07ae8"), false)
	_engine(Vector3(3.4, -0.9, 1.0), Color("b07ae8"), false)
	_parts(Rect2(-1.2, -1.7, 2.4, 1.0), Vector3(-3.4, -0.9, 0), Vector3(3.4, -0.9, 0))


# ------------------------------------------------------------------ brain

func _ai_airship(dt: float) -> void:
	var sr := _screen()
	vel = Vector3.ZERO
	var sp := speed * (1.0 - 0.3 * engines_lost)
	x_local -= sp * dt
	if sr.size.x > 0.0:
		global_position.x = sr.position.x + x_local
		if x_local < -size.x * 0.5 - 3.0:
			_bar(false)
			quiet_death = true
			alive = false
			queue_free()     # it got away
			return
	global_position.y = home.y + sin(t * 0.9) * 0.35
	var on_screen := sr.size.x <= 0.0 or (x_local < sr.size.x + size.x * 0.3)
	if on_screen:
		_bar(true)
		_drops(dt)
		_bombs(dt)
		_engine_audio()
	for i in engines.size():
		if not (engines[i] as Node3D).visible and fmod(t + i * 0.3, 0.35) < dt:
			_puff((engines[i] as Node3D).global_position, Color(0.35, 0.32, 0.38))


func _drops(dt: float) -> void:
	drop_t -= dt
	if drop_t > 0.0 or passive:
		return
	drop_t = (4.0 if not _easy() else 5.0) * (0.75 if elite else 1.0)
	var live := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if e.get("kind") != null and e != self:
			live += 1
	if live >= 6:
		return
	var list: Array = spec.get("drops", ["para_trooper"])
	var k: String = list[randi() % list.size()]
	var E = load("res://scripts/bs_enemies.gd")
	var at := gondola_part.global_position + Vector3(gondola_part.box.get_center().x, gondola_part.box.position.y - 0.4, 0)
	var o := {"awake": true, "parent": get_parent(), "facing": -1}
	if k == "para_trooper" or k == "umbrella_goon":
		at.y -= 2.2
	elif k == "balloon_goon" or k == "prop_goon" or k == "jet_goon" or k == "mini_ufo":
		o["home_y"] = at.y - 3.0
	var e2: Node3D = E.spawn(k, at, o)
	if e2 and e2.has_method("launch") and k in ["moon_hopper", "slop_blob"]:
		e2.launch(Vector3(-2.0, 1.0, 0))


func _bombs(dt: float) -> void:
	if not spec.get("bomb", false) or passive:
		return
	var bay := gondola_part.global_position + Vector3(gondola_part.box.get_center().x, gondola_part.box.position.y, 0)
	if bomb_tell >= 0.0:
		bomb_tell += dt
		_wob = 0.5
		if bomb_tell > 0.55:
			bomb_tell = -1.0
			fire_vel(bay, Vector3(0, -2.0, 0), "enemy_bomb")
			if elite:   # golden bomb bay: a little spread of three
				fire_vel(bay, Vector3(-2.5, -1.0, 0), "enemy_bomb")
				fire_vel(bay, Vector3(2.5, -1.0, 0), "enemy_bomb")
		return
	bomb_t -= dt
	if bomb_t <= 0.0 and _tgt and absf(_tpos().x - bay.x) < 5.0:
		bomb_t = 2.2 if not _easy() else 3.0
		bomb_tell = 0.0
		FoeFx.warn(get_parent(), bay + Vector3(0, -1.0, 1.5), 0.8, 0.5)


func _bar(on: bool) -> void:
	if main == null:
		return
	var h = main.get("hud")
	if h == null or not h.has_method("boss_bar"):
		return
	if on and alive:
		h.boss_bar(bar_name(), clampf(hp / max_hp, 0.01, 1.0))
		shown_bar = true
	elif shown_bar:
		h.boss_bar("", 0.0)
		shown_bar = false


# ------------------------------------------------------------------ damage

func part_hit(_p: Node3D, dmg: float, at: Vector3, k: String, from: Node) -> void:
	bs_hit(dmg, at, k, from)


func part_broken(p: Node3D) -> void:
	if not alive:
		return
	var i := eng_parts.find(p)
	if i >= 0:
		var en: Node3D = engines[i]
		en.visible = false
		engines_lost += 1
		var c := en.global_position
		if main and main.has_method("explode"):
			main.explode(c, 2.0, 0.0, 1, "m")
		bark("My engine!" if kind != "moon_mothership" else "Bleep bloop OW", c + Vector3(0, 1.5, 0))


func bs_hit(dmg: float, at: Vector3, hit_kind: String, from: Node) -> void:
	if not alive:
		return
	_last_from = from
	hp -= dmg
	_hit_flash(0.07)
	if hp <= 0.0:
		die(from)


func die(from: Node = null, quiet: bool = false) -> void:
	if not alive:
		return
	alive = false
	quiet_death = quiet
	remove_from_group("bs_hittable")
	remove_from_group("bs_enemy")
	for p in eng_parts + [gondola_part]:
		if is_instance_valid(p):
			p.kill()
	_bar(false)
	var c := center()
	var s = main.get("sfx") if main else null
	if s != null and s.has_method("stop_loop"):
		s.stop_loop("airship%d" % get_instance_id())
	if not quiet:
		_sfx("airship_crash", c)
	if not quiet and main and main.has_method("add_score"):
		main.add_score(_slot_of(from), score, c + Vector3(0, 2.0, 0))
	died.emit(self)
	if quiet:
		queue_free()
		return
	# the crash: nose down, smoke and pops, then one big splat
	crashing = true
	bark("Abandon ship!" if kind != "moon_mothership" else "Mummy's going home!", c + Vector3(0, 2.5, 0))
	var tw := create_tween()
	tw.tween_property(model, "rotation:z", 0.45, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "global_position", global_position + Vector3(-2.5, -6.0, 0), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i in 6:
		tw.parallel().tween_callback(_crash_pop).set_delay(0.25 * i)
	tw.tween_callback(_crash_end)


func _engine_audio() -> void:
	var s = main.get("sfx") if main else null
	if s == null:
		return
	if not _horned:
		_horned = true
		_sfx("airship_horn", global_position)
	if s.has_method("start_loop") and s.has_method("loop_at"):
		var key := "airship%d" % get_instance_id()
		s.start_loop("airship_loop", key, -2.0, self, global_position)
		s.loop_at(key, global_position)
		if s.has_method("loop_pitch"):
			s.loop_pitch(key, 1.0 - 0.08 * engines_lost)


func _crash_pop() -> void:
	if not is_inside_tree():
		return
	var c := global_position + Vector3(randf_range(-size.x * 0.4, size.x * 0.4), randf_range(-1.0, 1.0), 0.8)
	if main and main.has_method("explode"):
		main.explode(c, 1.6, 0.0, 1, "s")
	if main and main.has_method("shake"):
		main.shake(0.2)


func _crash_end() -> void:
	var c := global_position
	if main and main.has_method("explode"):
		main.explode(c, 5.0, 0.0, 1, "l")
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("goo"):
		fx.goo(c, 30, Models.SLOP)
		fx.confetti(c, 40)
	else:
		FoeFx.goo_pop(get_parent(), c, Models.SLOP, 2.5)
	if main and main.has_method("shake"):
		main.shake(0.8)
	if main and main.has_method("hitstop"):
		main.hitstop(0.12)
	_sfx("boom_l", c)
	if elite:
		_elite_pop(c)
	queue_free()


func _exit_tree() -> void:
	_bar(false)


## The boss-bar name; elites get "GOLDEN" after a leading "THE" ("THE GOLDEN LADY SLOPPINGTON").
func bar_name() -> String:
	var nm := str(NAMES.get(kind, "AIRSHIP"))
	if not elite:
		return nm
	if nm.begins_with("THE "):
		return "THE GOLDEN " + nm.substr(4)
	return "GOLDEN " + nm
