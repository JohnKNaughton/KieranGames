extends Node3D
## BIOSLOP boss base (FOES).
##   var b = load("res://scripts/bs_boss_<id>.gd").new()
##   b.setup(arena: Rect2)    # world XY rect of the lock arena; adds itself under
##                            # bs_main.mission if it has no parent yet
##   signal defeated          # after the big final explosion
## Subclasses override: _build() (model + parts), _think(dt) (attacks),
##   _on_phase(i), _on_part_broken(part), _death_start(). They set boss_name,
##   base_hp, phase_at (hp fractions where phases begin, e.g. [0.66, 0.33]).
## HP scales with the party size; damage comes in through bs_foe_part parts
## (weak points, armour, breakable bits). The HUD bar goes through
## bs_main.hud.boss_bar(name, frac) (guarded).

signal defeated
signal phase_changed(i: int)

const Enemy := preload("res://scripts/bs_enemy.gd")
const Part := preload("res://scripts/bs_foe_part.gd")
const FoeFx := preload("res://scripts/bs_foe_fx.gd")
const Models := preload("res://scripts/bs_foe_models.gd")

var boss_name := "BOSS"
var base_hp := 300.0
var phase_at: Array = [0.66, 0.33]
var arena := Rect2()   # set by setup()
var hp := 300.0
var max_hp := 300.0
var phase := 0
var alive := true
var team := 1
var main: Node = null
var state := "intro"
var st := 0.0
var t := 0.0
var intro_time := 2.2
var parts: Array = []
var dying := false
var dmg_taken := 0.0
var _flash_meshes: Array = []
var _flash := 0.0
var _flash_on := false
var _flash_cd := 0.0          # hit pulses at most ~4 per second (4 heroes firing never wash it white)
var solo_k := 1.0          # extra HP scale for a solo hero (a boss whose length is set by its windows, not DPS)
static var _pulse_mat: StandardMaterial3D
var _tgt: Node3D = null
var _tgt_t := 0.0
var _built := false
var _prebuilt := false
## Contact rule (family-friendly): touching a boss is a cartoon BUMP (shove +
## a short invuln, no damage). A "touch" part only HURTS while the boss is in
## one of its telegraphed attack states: harm_states = {part_id: [states]} or
## {part_id: "always"}. Trailing digits are ignored ("seg3" -> "seg").
var harm_states: Dictionary = {}
const BUMP_V := 9.0


## Optional: build the boss NOW (e.g. during the mission build, behind the
## MISSION card) so the fight starts without a hitch. It stays hidden, asleep
## and unhittable (not in any group) until setup(arena) wakes it. Freeing a
## prebuilt boss that never woke is fine.
func prebuild(a: Rect2, host: Node = null) -> void:
	if _built or _prebuilt:
		return
	arena = a
	_prebuilt = true
	if get_parent() == null:
		if host == null:
			var tree := Engine.get_main_loop() as SceneTree
			var m: Node = tree.get_first_node_in_group("bs_main") if tree else null
			if m != null:
				var mi = m.get("mission")
				host = mi if mi is Node else m
			elif tree:
				host = tree.current_scene
		if host:
			host.add_child(self)
	if not is_inside_tree():
		return
	main = get_tree().get_first_node_in_group("bs_main")
	_build()
	for mi2 in find_children("*", "MeshInstance3D", true, false):
		_flash_meshes.append(mi2)
	remove_from_group("bs_boss")
	for pp in parts:
		if is_instance_valid(pp):
			for g in ["bs_hittable", "bs_enemy", "bs_boss_part"]:
				pp.remove_from_group(g)
	visible = false
	set_physics_process(false)


func setup(a: Rect2) -> void:
	if _prebuilt and a.size.x <= 0.0:
		a = arena
	arena = a
	if get_parent() == null:
		var tree := Engine.get_main_loop() as SceneTree
		var m: Node = tree.get_first_node_in_group("bs_main") if tree else null
		var host: Node = null
		if m != null:
			var mi = m.get("mission")
			host = mi if mi is Node else m
		elif tree:
			host = tree.current_scene
		if host:
			host.add_child(self)
	if is_inside_tree() and not _built:
		_start()


func _ready() -> void:
	if not _prebuilt:
		add_to_group("bs_boss")
	if not _built and not _prebuilt and arena.size.x > 0.0:
		_start()


func _start() -> void:
	_built = true
	main = get_tree().get_first_node_in_group("bs_main")
	var np := 1
	if main and main.has_method("living_players"):
		np = maxi(1, (main.living_players() as Array).size())
	var k := 1.0 + 0.6 * float(np - 1)
	if np == 1:
		k *= solo_k
	if main and str(main.get("difficulty")) == "easy":
		k *= 0.85
	max_hp = base_hp * k
	hp = max_hp
	if _prebuilt:
		add_to_group("bs_boss")
		for pp in parts:
			if is_instance_valid(pp) and pp.alive:
				for g in ["bs_hittable", "bs_enemy", "bs_boss_part"]:
					pp.add_to_group(g)
		visible = true
		set_physics_process(true)
	else:
		_build()
		for mi in find_children("*", "MeshInstance3D", true, false):
			_flash_meshes.append(mi)
	_bar()
	_sfx("boss_roar")
	var an = main.get("announcer") if main else null
	if an != null and an.has_method("say"):
		an.say("boss")
	_shake(0.5)


# ------------------------------------------------------------------ overridables

func _build() -> void:
	var b := Node3D.new()
	add_child(b)
	Part.make(self, self, "body", Rect2(-1.5, 0, 3, 3), Vector3.ZERO, 1.0, -1.0, true)


func _think(_dt: float) -> void:
	pass


func _on_phase(_i: int) -> void:
	pass


func _on_part_broken(_p: Node3D) -> void:
	pass


func _death_start() -> void:
	pass


# ------------------------------------------------------------------ damage

func part_hit(p: Node3D, dmg: float, at: Vector3, _kind: String, _from: Node) -> void:
	if not alive or dying or state == "intro":
		return
	hp = maxf(0.0, hp - dmg)
	dmg_taken += dmg
	if _flash_cd <= 0.0:
		_flash = 0.06
		_flash_cd = 0.25
	_bar()
	var want := 0
	for i in phase_at.size():
		if hp / max_hp <= float(phase_at[i]):
			want = i + 1
	if want > phase:
		phase = want
		_on_phase(phase)
		phase_changed.emit(phase)
		_shake(0.55)
		_sfx("boss_roar")
		if main != null and main.get("fx") != null:
			var ptxt := "FINAL PHASE!" if phase >= phase_at.size() else ("PHASE %d!" % (phase + 1))
			main.fx.text(at + Vector3(0, 2.2, 0), ptxt, Color("ff7a4a"), 1.35)
			main.fx.goo(at + Vector3(0, 0.8, 0), 14, Color("ff5a5a"))
	if hp <= 0.0:
		_die()


func part_broken(p: Node3D) -> void:
	if dying or not alive:
		return    # the killing shot broke a part: don't heal/stagger, let it die
	var c := p.global_position + Vector3(p.box.get_center().x, p.box.get_center().y, 0)
	_boom(c, 2.2, "m")
	if main != null and not bool(main.get("brawl")):
		if main.has_method("hitstop"):
			main.hitstop(0.06)
		_shake(0.45)
		for pl in (main.players as Array):
			if is_instance_valid(pl) and pl.alive:
				main.add_score(int(pl.slot), 500, null)
		if main.has_method("add_style"):
			main.add_style(18.0)
		if main.get("fx") != null:
			if main.fx.has_method("ring"):
				main.fx.ring(c, 0.4, 3.4, 0.34, Color(1.55, 1.38, 0.48, 0.92))
			main.fx.confetti(c, 18)
			main.fx.text(c + Vector3(0, 1.5, 0), "ARMOR BREAK! +500", Color("ffd23f"), 1.2)
		if main.has_method("spawn_pickup"):
			main.spawn_pickup("gem", c)
	_on_part_broken(p)


## Tests / cheats: deal raw damage straight to the pool.
func damage(dmg: float) -> void:
	if parts.is_empty():
		hp = maxf(0.0, hp - dmg)
		if hp <= 0.0:
			_die()
		return
	if state == "intro":
		go("fight")
	part_hit(parts[0], dmg, global_position, "test", null)


func add_part(id: String, box_r: Rect2, at: Vector3, m: float = 1.0, part_hp: float = -1.0, hurts: bool = false, parent: Node3D = null) -> Node3D:
	var p := Part.make(self, parent if parent else self, id, box_r, at, m, part_hp, hurts)
	parts.append(p)
	return p


# ------------------------------------------------------------------ loop

func _physics_process(dt: float) -> void:
	if not _built:
		return
	if main and bool(main.get("paused")):
		return
	t += dt
	st += dt
	_tgt_t -= dt
	if _tgt_t <= 0.0 or (_tgt != null and not is_instance_valid(_tgt)):
		_tgt = _nearest()
		_tgt_t = 0.3
	if dying:
		for p in parts:
			if is_instance_valid(p):
				p.touch_dmg = 0.0   # a dying boss hurts no one
		_dying(dt)
	else:
		if state == "intro" and st >= intro_time:
			go("fight")
		_think(dt)
		_update_harm()
		_touch()
	_flash -= dt
	_flash_cd -= dt
	var want := _flash > 0.0
	if want != _flash_on:
		_flash_on = want
		for mi in _flash_meshes:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).material_overlay = (_flash_material() if not dying else _die_material()) if want else null
	_clear_view(dt)


## A hit pulse: a light warm tint over the boss (never solid white), so it keeps its colours.
static func _flash_material() -> StandardMaterial3D:
	if _pulse_mat == null:
		_pulse_mat = StandardMaterial3D.new()
		_pulse_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pulse_mat.albedo_color = Color(1.0, 0.95, 0.8, 0.3)
		_pulse_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _pulse_mat


## ART (QA7 V-12): the death blink is a 50% white wash (Enemy's 75% one turned the whole boss
## into a solid white block that hid the heroes around it).
static var _die_mat: StandardMaterial3D
static func _die_material() -> StandardMaterial3D:
	if _die_mat == null:
		_die_mat = StandardMaterial3D.new()
		_die_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_die_mat.albedo_color = Color(1, 1, 1, 0.5)
		_die_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _die_mat


## CLARITY: a boss body mesh that sits in front of the play plane and blocks the
## camera's view of a living hero goes see-through (like Kit's occluder fade).
## Meshes over a part that is harmful RIGHT NOW (a telegraphed attack) stay solid.
const VIEW_FADE := 0.45      # at most 45% see-through, and only while a hero is really hidden
var _view_fade: Dictionary = {}   # instance_id -> current transparency
## Opt-in (QA7): nodes whose meshes also fade when a hero merely OVERLAPS them on screen
## (bright hands heroes climb around), not only when fully hidden. Empty = old behaviour.
var fade_overlap: Array = []
var _ov_ids: Dictionary = {}
var _ov_n := -1

func _clear_view(dt: float) -> void:
	if main == null or not main.has_method("living_players"):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var heroes: Array = main.living_players()
	# QA3: what to keep in view: [legs, middle, head] per hero; a rider's body is its RIDE
	# (a sub inside the Gulper never counted), so riders use the ride's box
	var looks: Array = []
	var seen_rides := {}
	for h in heroes:
		if not (h is Node3D):
			continue
		var rv = h.get("in_vehicle")
		if rv != null and is_instance_valid(rv) and (rv as Object).has_method("bs_box"):
			if seen_rides.has((rv as Object).get_instance_id()):
				continue
			seen_rides[(rv as Object).get_instance_id()] = true
			var vb: Rect2 = rv.bs_box()
			var vz: float = (rv as Node3D).global_position.z
			var vx := vb.get_center().x
			looks.append([Vector3(vx, vb.position.y + vb.size.y * 0.25, vz), Vector3(vx, vb.get_center().y, vz), Vector3(vx, vb.position.y + vb.size.y * 0.75, vz)])
		else:
			var hp0 := (h as Node3D).global_position
			looks.append([hp0 + Vector3(0, 0.6, 0), hp0 + Vector3(0, 0.95, 0), hp0 + Vector3(0, 1.4, 0)])
	var hot: Array = []
	if not dying:
		for p in parts:
			if is_instance_valid(p) and p.alive and p.enabled and is_harmful(p):
				hot.append((p.bs_box() as Rect2).grow(0.3))
	if _ov_n != fade_overlap.size():
		_ov_n = fade_overlap.size()
		_ov_ids.clear()
		for n in fade_overlap:
			if n is Node and is_instance_valid(n):
				for m2 in (n as Node).find_children("*", "MeshInstance3D", true, false):
					_ov_ids[m2.get_instance_id()] = true
				if n is MeshInstance3D:
					_ov_ids[(n as Node).get_instance_id()] = true
	for mi in _flash_meshes:
		if not is_instance_valid(mi):
			continue
		var g := mi as MeshInstance3D
		var id := g.get_instance_id()
		var goal := 0.0
		if g.mesh != null and g.is_visible_in_tree():
			var bb: AABB = g.global_transform * g.get_aabb()
			if bb.end.z > 0.3:
				var blocks := false
				# really hidden: the hero's middle, or both legs and head, behind the mesh's middle
				# (shrink x/y only: a thin mesh shrunk in z went negative and flooded the log)
				var sh := minf(bb.size.x, bb.size.y) * 0.12
				var inner := AABB(bb.position + Vector3(sh, sh, 0), Vector3(bb.size.x - sh * 2.0, bb.size.y - sh * 2.0, bb.size.z)).abs()
				for lk in looks:
					if inner.intersects_segment(cp, lk[1]) or (inner.intersects_segment(cp, lk[0]) and inner.intersects_segment(cp, lk[2])):
						blocks = true
						break
				if not blocks and _ov_ids.has(id):
					var r3 := Rect2(bb.position.x, bb.position.y, bb.size.x, bb.size.y).grow(0.4)
					for lk in looks:
						if r3.has_point(Vector2((lk[1] as Vector3).x, (lk[1] as Vector3).y)):
							blocks = true
							break
				if blocks:
					var r2 := Rect2(bb.position.x, bb.position.y, bb.size.x, bb.size.y)
					var telegraph := false
					for r in hot:
						if (r as Rect2).intersects(r2):
							telegraph = true
							break
					if not telegraph:
						goal = VIEW_FADE
		var now := float(_view_fade.get(id, 0.0))
		if is_equal_approx(now, goal):
			continue
		now = move_toward(now, goal, dt * 4.0)
		if now <= 0.0:
			_view_fade.erase(id)
		else:
			_view_fade[id] = now
		g.transparency = now


## How many boss meshes are faded for clarity right now (tests).
func view_faded() -> int:
	return _view_fade.size()


func go(s: String) -> void:
	state = s
	st = 0.0


func _touch() -> void:
	if main == null or not main.has_method("living_players"):
		return
	for p in parts:
		if not is_instance_valid(p) or not p.touch or not p.alive or not p.enabled:
			continue
		var r: Rect2 = p.bs_box().grow(-0.2)
		for pl in main.living_players():
			if pl is Node and pl.has_method("bs_box") and r.intersects(pl.bs_box()):
				if float(p.touch_dmg) > 0.0 and is_harmful(p):
					pl.bs_hit(1.0, Vector3(r.get_center().x, r.get_center().y, 0), "touch", self)
				else:
					bump(pl, r)


## Is this part harmful to touch right now?
func is_harmful(p: Node3D) -> bool:
	if not p.touch:
		return false
	var id := str(p.part_id).rstrip("0123456789")
	var hs = harm_states.get(id, null)
	if hs == null:
		return false
	if hs is String:
		return hs == "always"
	return state in (hs as Array)


func _update_harm() -> void:
	for p in parts:
		if is_instance_valid(p):
			p.touch_dmg = 1.0 if is_harmful(p) else 0.0


## A cartoon shove away from the boss: no damage, a little hop, short invuln.
func bump(pl: Node, r: Rect2) -> void:
	if not (pl is Node3D):
		return
	var pos := (pl as Node3D).global_position
	var kx := signf(pos.x - r.get_center().x)
	if kx == 0.0:
		kx = -1.0
	var v = pl.get("velocity")
	if v is Vector3:
		pl.set("velocity", Vector3(kx * BUMP_V, maxf((v as Vector3).y, 5.5), 0))
	pl.set("_hurt_t", 0.18)    # bs_player: damps steering so the shove reads
	var now := Time.get_ticks_msec()
	var last := int(pl.get_meta("bs_bump_ms", 0))
	if now - last > 700:
		pl.set_meta("bs_bump_ms", now)
		var iv = pl.get("invuln")
		if iv != null and float(iv) < 0.4:
			pl.set("invuln", 0.4)
		var fx = main.get("fx") if main else null
		if fx != null and fx.has_method("puff"):
			fx.puff(pos + Vector3(-kx * 0.4, 1.0, 0.5), Color(1, 1, 1), 5)
		if main and main.has_method("play_sfx"):
			main.play_sfx("land", pos)


func _bar() -> void:
	if main == null:
		return
	var h = main.get("hud")
	if h != null and h.has_method("boss_bar"):
		h.boss_bar(boss_name, hp / max_hp if alive and not dying else 0.0)


# ------------------------------------------------------------------ helpers

func _nearest() -> Node3D:
	if main and main.has_method("nearest_player"):
		var n = main.nearest_player(global_position)
		if n is Node3D:
			return n
	return null


func tpos() -> Vector3:
	if _tgt and is_instance_valid(_tgt):
		return _tgt.global_position + Vector3(0, 0.9, 0)
	return Vector3(arena.position.x + 4.0, arena.position.y + 1.0, 0)


func floor_y() -> float:
	return arena.position.y


func easy() -> bool:
	return main != null and str(main.get("difficulty")) == "easy"


## A bullet with an exact velocity. kinds: enemy (orange ball), enemy_big (pink),
## enemy_laser (streak), enemy_bomb (arcing, explodes).
func shot(at: Vector3, v: Vector3, kind: String = "enemy", opts: Dictionary = {}) -> void:
	if main == null:
		return
	if easy():
		v *= 0.85
	var bl = main.get("bullets")
	if bl != null and bl.has_method("spawn"):
		bl.spawn(Vector3(at.x, at.y, 0), v, kind, 1, self, -1.0, opts)
	elif main.has_method("fire"):
		main.fire(at, v.normalized(), kind, 1, self)
	var fx = main.get("fx")
	if fx != null and fx.has_method("muzzle"):
		fx.muzzle(at, v.normalized(), Color(1.0, 0.6, 0.25))
	_sfx("enemy_shot", -2.0)


func aimed(at: Vector3, spd: float, kind: String = "enemy", spread_deg: float = 0.0) -> void:
	var d := tpos() - at
	d.z = 0
	d = d.normalized().rotated(Vector3.BACK, deg_to_rad(spread_deg))
	shot(at, d * spd, kind)


func fan(at: Vector3, spd: float, n: int, arc_deg: float, kind: String = "enemy", aim: bool = true, base_dir: Vector3 = Vector3.LEFT) -> void:
	var d := (tpos() - at) if aim else base_dir
	d.z = 0
	d = d.normalized()
	for i in n:
		var a := 0.0 if n <= 1 else (float(i) / float(n - 1) - 0.5) * deg_to_rad(arc_deg)
		shot(at, d.rotated(Vector3.BACK, a) * spd, kind)


func lob_at(at: Vector3, dst: Vector3) -> void:
	shot(at, Enemy.lob_vel(at, dst, 18.0), "enemy_bomb")


func minion(kind: String, at: Vector3, opts: Dictionary = {}) -> Node3D:
	var o := opts.duplicate()
	o["awake"] = true
	o["no_despawn"] = true
	if not o.has("parent"):
		o["parent"] = get_parent()
	var E = load("res://scripts/bs_enemies.gd")
	return E.spawn(kind, at, o)


## A radio bark through SHELL's HUD (guarded).
func say(s: String, who: String = "") -> void:
	var h = main.get("hud") if main else null
	if h != null and h.has_method("say"):
		h.say(s, who if who != "" else boss_name)


## Fresh baked mesh under parent (CharModels kit): returns the MeshInstance3D.
func bake(parent: Node3D, b: Dictionary, kind: String = "body") -> MeshInstance3D:
	return load("res://scripts/char_models.gd").commit(parent, b, kind)


func node(parent: Node3D, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func live_minions() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if e.get("kind") != null:
			n += 1
	return n


func warn(at: Vector3, sec: float, s: float = 1.0) -> void:
	FoeFx.warn(get_parent(), at, s, sec)


func _shake(a: float) -> void:
	if main and main.has_method("shake"):
		main.shake(a)


func _sfx(id: String, db: float = 0.0) -> void:
	if main == null:
		return
	var s = main.get("sfx")
	if s == null:
		return
	if s.has_method("play_at"):
		s.play_at(id, global_position, db)
	elif s.has_method("play"):
		s.play(id, db)


func _boom(at: Vector3, r: float, sz: String = "m") -> void:
	if main and main.has_method("explode"):
		main.explode(at, r, 0.0, 1, sz)
	else:
		FoeFx.goo_pop(get_parent(), at, Color("ffb02e"), r * 0.5)


# ------------------------------------------------------------------ death

func _die() -> void:
	if dying:
		return
	dying = true
	for p in parts:
		if is_instance_valid(p):
			p.kill()
	go("dying")
	_bar()
	_death_start()


func _dying(dt: float) -> void:
	# a rumbling chain of pops for 2.4 s, then one huge goo-and-confetti blast
	if st < 2.4:
		if fmod(st, 0.22) < dt:
			var c := _rand_point()
			_boom(c, randf_range(1.2, 2.2), "s" if randf() < 0.5 else "m")
			_shake(0.25)
		_flash = 0.05 if fmod(st, 0.12) < 0.06 else 0.0
		position.x += sin(st * 50.0) * 0.03
		return
	if state == "dying":
		go("gone")
		var c2 := _center()
		if main and main.has_method("hitstop"):
			main.hitstop(0.25)
		_shake(1.2)
		_boom(c2, 6.0, "l")
		var fx = main.get("fx") if main else null
		if fx != null and fx.has_method("goo"):
			fx.goo(c2, 40, Models.SLOP)
			fx.confetti(c2, 60)
			if fx.has_method("explosion"):
				fx.explosion(c2 + Vector3(2, 1, 0), 4.0)
				fx.explosion(c2 + Vector3(-2, -0.5, 0), 3.5)
		else:
			FoeFx.goo_pop(get_parent(), c2, Models.SLOP, 3.0)
		_sfx("boom_l", 4.0)
		alive = false
		visible = false
		if main and main.has_method("add_score"):
			for pl in (main.get("players") if main.get("players") != null else []):
				if pl and pl.get("slot") != null:
					main.add_score(int(pl.slot), 5000, c2 if int(pl.slot) == 0 else null)
		defeated.emit()
		var tw := create_tween()
		tw.tween_interval(0.5)
		tw.tween_callback(queue_free)


func _rand_point() -> Vector3:
	var live: Array = []
	for p in parts:
		if is_instance_valid(p):
			live.append(p)
	if live.is_empty():
		return global_position + Vector3(randf_range(-2, 2), randf_range(0, 3), 0.5)
	var p0: Node3D = live[randi() % live.size()]
	var r: Rect2 = p0.box
	return p0.global_position + Vector3(r.position.x + randf() * r.size.x, r.position.y + randf() * r.size.y, 0.6)


func _center() -> Vector3:
	if parts.is_empty() or not is_instance_valid(parts[0]):
		return global_position + Vector3(0, 2, 0)
	var p0: Node3D = parts[0]
	return p0.global_position + Vector3(p0.box.get_center().x, p0.box.get_center().y, 0.5)
