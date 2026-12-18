extends Node
## GHOST HECKLER (party round). A knocked-out hero waiting to respawn (or out of lives,
## waiting on the CONTINUE card) floats as a cute see-through ghost of their own hero,
## tinted with their slot colour, driven by their own pad / keyboard.
##   stick / arrows  drift anywhere on screen
##   ✕ (keyboard K)  BOO! in reach, first match wins:
##                     a weak foe (<= WEAK_HP, not elite, never a boss part) -> 1 chip damage
##                     a pickup -> a little hop toward the nearest living teammate
##                     a living teammate on the ground -> a tiny straight-up bounce
##                   then a short cooldown.
## Never: no collision, not "bs_hittable" (bullets fly through), not a player (the camera
## never frames it), never hurts a hero (PILLOW BRAWL too: it only bonks team-1 "bs_enemy").
## An idle ghost drifts back toward the squad so it never gets lost at a screen edge.
##
## Wiring: bs_main._ready does `_opt("res://scripts/bs_ghost.gd")` (one guarded line); this
## node finds main as its parent and watches main.players. Nothing in bs_player changes.
## Hooks (main.emit_hook): "ghost_bonk" {slot, target}, "ghost_nudge" {slot, kind, to},
## "ghost_poke" {slot, target}. API for tests: ghost_of(p) -> Node3D or null.

const BsInput = preload("res://scripts/bs_input.gd")

const APPEAR := 0.5        # s after a down before the ghost rises (the OOF spin plays first)
const SPEED := 8.0
const REACH := 1.9
const WEAK_HP := 8.0
const CHIP := 1.0
const BOO_CD := 0.8
const POKE_V := 5.0
const POKE_GAP := 72       # physics frames (1.2 s) before the same teammate can be poked again

var main: Node
var ghosts := {}     # player instance id -> Ghost
var _wait := {}      # player instance id -> seconds spent down without a ghost


func _ready() -> void:
	add_to_group("bs_ghosts")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var par := get_parent()
	if par != null and par.is_in_group("bs_main"):
		main = par
	else:
		main = get_tree().get_first_node_in_group("bs_main")


func ghost_of(p: Node) -> Node3D:
	if p == null:
		return null
	var g = ghosts.get(p.get_instance_id())
	return g if g != null and is_instance_valid(g) else null


func _active() -> bool:
	if main == null or main.get("paused"):
		return false
	var s := str(main.get("state"))
	return not (s in ["idle", "title", "done", "building", "clear"])


func _physics_process(dt: float) -> void:
	if main == null:
		return
	var seen := {}
	var on := _active()
	var pl = main.get("players")
	if pl is Array:
		for p in pl:
			if not is_instance_valid(p) or not (p is Node3D):
				continue
			var id: int = (p as Node).get_instance_id()
			var want: bool = on and not bool(p.get("alive")) and p.get("in_vehicle") == null and (p as Node).process_mode != Node.PROCESS_MODE_DISABLED
			if not want:
				_wait.erase(id)
				continue
			_wait[id] = float(_wait.get(id, 0.0)) + dt
			var g = ghosts.get(id)
			if (g == null or not is_instance_valid(g)) and float(_wait[id]) >= APPEAR:
				g = _spawn(p)
				ghosts[id] = g
			if g != null and is_instance_valid(g):
				seen[id] = true
				g.step(dt)
	for id in ghosts.keys():
		if not seen.has(id):
			var g = ghosts[id]
			if g != null and is_instance_valid(g):
				g.vanish()
			ghosts.erase(id)


func _spawn(p: Node3D) -> Node3D:
	var g := Ghost.new()
	g.main = main
	g.p = p
	g.mgr = self
	var host: Node = main.get("world") if main.get("world") is Node else main
	host.add_child(g)
	var r: Rect2 = main.screen_rect()
	var at := p.global_position
	at.x = clampf(at.x, r.position.x + 1.0, r.end.x - 1.0)
	at.y = clampf(at.y + 1.0, r.position.y + 1.0, r.end.y - 2.5)
	g.global_position = Vector3(at.x, at.y, 0.6)
	g.build()
	return g


func _hook(nm: String, data: Dictionary) -> void:
	if main != null and main.has_method("emit_hook"):
		main.emit_hook(nm, data)


## ------------------------------------------------------------------ one ghost

class Ghost extends Node3D:
	var main: Node
	var mgr: Node
	var p: Node3D
	var body: Node3D
	var model: Node3D
	var label: Label3D
	var vel := Vector3.ZERO
	var t := 0.0
	var cd := 0.0
	var idle := 0.0
	var squash := 0.0
	var fade := 0.0
	var _yaw := PI * 0.5
	var boos := 0          # tests / awards
	var last_boo := ""     # "bonk" / "nudge" / "poke" / "air"
	var _glaze: StandardMaterial3D   # a light slot-coloured sheen over the hero (ghostly, readable)
	var _drift_on := false           # AUDIO: "BOOO!" on appearing, then the soft drift loop

	func build() -> void:
		name = "Ghost_P%d" % (int(p.get("slot")) + 1)
		var col: Color = p.get("color") if p.get("color") is Color else Color.WHITE
		body = Node3D.new()
		add_child(body)
		var H = load("res://scripts/bs_heroes.gd")
		if H != null and H.has_method("build"):
			model = H.build(str(p.get("hero_id")), col)
		if model != null:
			model.scale = Vector3.ONE * 0.72
			model.position = Vector3(0, 0.35, 0)
			body.add_child(model)
		# a wavy ghost tail where the legs were, a halo, a soft slot-coloured glow
		var tail := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 1.15
		tail.mesh = sm
		tail.position = Vector3(0, 0.45, 0)
		tail.scale = Vector3(1.0, 1.0, 0.8)
		tail.material_override = _mat(col.lerp(Color.WHITE, 0.6), 0.55, 1.0)
		body.add_child(tail)
		var halo := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.2
		tm.outer_radius = 0.28
		halo.mesh = tm
		halo.position = Vector3(0, 1.75, 0)
		halo.rotation = Vector3(0.35, 0, 0)
		halo.material_override = _mat(Color("fff2a0"), 0.9, 1.2)
		body.add_child(halo)
		_glaze = _mat(col.lerp(Color.WHITE, 0.45), 0.3, 1.0)
		_ghostify(body)
		label = Label3D.new()
		var dev := int(p.get("device"))
		var key := "K" if dev == -1 else ("✕/K" if dev == -3 else "✕")
		label.text = "P%d BOO %s" % [int(p.get("slot")) + 1, key]
		label.font_size = 44   # ART (QA7 V-19): the normal P-tag size and slot colour (was 30, ~14 px)
		label.pixel_size = 0.01
		label.outline_size = 14
		label.modulate = col.lightened(0.15)
		label.outline_modulate = Color(0.1, 0.07, 0.13)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.render_priority = 5
		label.outline_render_priority = 4
		label.position = Vector3(0, 2.25, 0)
		add_child(label)
		body.scale = Vector3.ONE * 0.2
		if main != null and main.get("fx") != null:
			main.fx.puff(global_position + Vector3(0, 0.8, 0.3), col.lerp(Color.WHITE, 0.6), 6)

	func _mat(c: Color, a: float, glow: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(c.r * glow, c.g * glow, c.b * glow, a)
		m.cull_mode = BaseMaterial3D.CULL_BACK
		return m

	func _ghostify(n: Node) -> void:
		if n is GeometryInstance3D:
			var gi := n as GeometryInstance3D
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if gi.material_override == null or not (gi.material_override is StandardMaterial3D and (gi.material_override as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
				gi.transparency = 0.3
				gi.material_overlay = _glaze
		for c in n.get_children():
			_ghostify(c)

	func step(dt: float) -> void:
		t += dt
		cd = maxf(0.0, cd - dt)
		var inp: Dictionary = BsInput.read(int(p.get("device")))
		var mv: Vector2 = inp.get("move", Vector2.ZERO)
		var want := Vector3(mv.x, mv.y, 0) * SPEED
		if mv.length() < 0.1:
			idle += dt
			if idle > 1.5:
				var c := _squad_center()
				if c != Vector3.INF:
					var d := c - global_position
					d.z = 0
					if d.length() > 3.0:
						want = d.normalized() * 2.5
		else:
			idle = 0.0
		vel = vel.lerp(want, minf(1.0, 7.0 * dt))
		var pos := global_position + vel * dt
		var r: Rect2 = main.screen_rect()
		pos.x = clampf(pos.x, r.position.x + 0.7, r.end.x - 0.7)
		pos.y = clampf(pos.y, r.position.y + 0.3, r.end.y - 2.4)
		pos.z = 0.6
		global_position = pos
		_drift_audio()
		# look: bob, lean into the drift, face the way it goes, pop in
		if absf(vel.x) > 0.5:
			_yaw = PI * 0.5 * signf(vel.x)
		var k := minf(1.0, body.scale.y + dt * 4.0) if fade == 0.0 else body.scale.y
		squash = maxf(0.0, squash - dt * 4.0)
		body.scale = Vector3(k * (1.0 + squash * 0.35), k * (1.0 - squash * 0.3), k)
		body.position.y = sin(t * 3.2) * 0.15
		body.rotation = Vector3(0, lerp_angle(body.rotation.y, _yaw + (-0.7 if _yaw > 0 else 0.7), minf(1.0, 8.0 * dt)), clampf(-vel.x * 0.03, -0.3, 0.3))
		if model != null and model.has_method("pose"):
			model.pose("float", t, Vector2(signf(_yaw), 0))
		if label != null:
			label.modulate.a = 0.85 + 0.15 * sin(t * 2.0)   # ART (QA7 V-19): steadier, readable
		if bool(inp.get("jump_p", false)) and cd <= 0.0:
			boo()

	func _squad_center() -> Vector3:
		var lp: Array = main.living_players() if main.has_method("living_players") else []
		if lp.is_empty():
			return Vector3.INF
		var c := Vector3.ZERO
		for q in lp:
			c += (q as Node3D).global_position
		return c / float(lp.size()) + Vector3(0, 2.6, 0)

	func _dist(r: Rect2) -> float:
		var at := Vector2(global_position.x, global_position.y + 1.0)
		var cp := Vector2(clampf(at.x, r.position.x, r.end.x), clampf(at.y, r.position.y, r.end.y))
		return cp.distance_to(at)

	## ✕: the nearest thing in reach gets the boo (weak foe > pickup > teammate).
	func boo() -> void:
		cd = BOO_CD
		squash = 1.0
		boos += 1
		var at := global_position + Vector3(0, 1.0, 0.3)
		var fx = main.get("fx")
		var slot := int(p.get("slot"))
		var foe := _weak_foe()
		if foe != null:
			last_boo = "bonk"
			var was := bool(foe.get("alive"))
			var fat := (foe.bs_box() as Rect2).get_center()
			foe.bs_hit(CHIP, Vector3(fat.x, fat.y, 0), "ghost", p)
			if main.has_method("after_hit"):
				main.after_hit(foe, was, p, "ghost", CHIP, Vector3(fat.x, fat.y, 0), false)
			if fx != null:
				fx.text(Vector3(fat.x, fat.y + 1.0, 0.5), "BONK!", p.color, 0.9)
				fx.puff(Vector3(fat.x, fat.y, 0.5), Color(1, 1, 1), 5)
			_sfx("ghost_bonk")
			mgr._hook("ghost_bonk", {"slot": slot, "target": foe})
			return
		var pk := _pickup()
		if pk != null:
			var to: Node3D = main.nearest_player(pk.global_position) if main.has_method("nearest_player") else null
			if to != null:
				last_boo = "nudge"
				var dx := to.global_position.x - pk.global_position.x
				pk.set("vel", Vector3(clampf(dx * 1.3, -7.0, 7.0), 7.5, 0))
				pk.set("landed", false)
				if fx != null:
					fx.puff(pk.global_position + Vector3(0, 0.6, 0.4), Color(1, 1, 1), 4)
				_sfx("ghost_poke")
				mgr._hook("ghost_nudge", {"slot": slot, "kind": str(pk.get("kind")), "to": to})
				return
		var mate := _teammate()
		if mate != null:
			last_boo = "poke"
			mate.set_meta("bs_ghost_poke_f", Engine.get_physics_frames())
			var v: Vector3 = mate.get("velocity")
			if mate.has_method("launch"):
				mate.launch(Vector3(v.x, maxf(v.y, POKE_V), 0))   # the springs' path (plat/coyote reset)
			else:
				mate.set("velocity", Vector3(v.x, maxf(v.y, POKE_V), 0))
			if fx != null:
				fx.text(mate.global_position + Vector3(0, 2.6, 0.5), "boop", p.color, 0.7)
			_sfx("ghost_poke")
			mgr._hook("ghost_poke", {"slot": slot, "target": mate})
			return
		last_boo = "air"
		if fx != null:
			fx.text(at + Vector3(0, 0.9, 0), "BOO!", p.color, 0.8)
		_sfx("ghost_boo")

	func _weak_foe() -> Node:
		var best: Node = null
		var bd := REACH
		for n in get_tree().get_nodes_in_group("bs_enemy"):
			if not is_instance_valid(n) or not n.has_method("bs_box") or not n.has_method("bs_hit"):
				continue
			var al = n.get("alive")
			if al != null and not bool(al):
				continue
			var tm = n.get("team")
			if tm == null or int(tm) != 1:
				continue
			if n.is_in_group("bs_boss") or n.get("boss") != null or n.has_method("is_harmful"):
				continue
			var mh = n.get("max_hp")
			if mh == null or float(mh) > WEAK_HP or bool(n.get("elite")):
				continue
			var d := _dist(n.bs_box())
			if d <= bd:
				bd = d
				best = n
		return best

	func _pickup() -> Node3D:
		var best: Node3D = null
		var bd := REACH
		for n in get_tree().get_nodes_in_group("bs_pickup"):
			if not is_instance_valid(n) or bool(n.get("taken")):
				continue
			var gp := (n as Node3D).global_position
			var d := _dist(Rect2(gp.x - 0.6, gp.y, 1.2, 1.6))
			if d <= bd:
				bd = d
				best = n
		return best

	func _teammate() -> Node3D:
		var now := Engine.get_physics_frames()
		var best: Node3D = null
		var bd := REACH
		for q in main.living_players():
			if q == p or not (q is CharacterBody3D) or q.get("in_vehicle") != null or q.get("held_by") != null:
				continue
			if not bool(q.get("on_ground")):
				continue
			if now - int((q as Node).get_meta("bs_ghost_poke_f", -100000)) < POKE_GAP:
				continue
			var dd := _dist(q.bs_box())
			if dd <= bd:
				bd = dd
				best = q
		return best

	func _sfx(id: String) -> void:
		if main != null and main.has_method("play_sfx"):
			main.play_sfx(id, global_position)

	## AUDIO (guarded): a boo when it first appears, then a quiet drift loop that follows it
	## (the loop stops by itself when this ghost is freed).
	func _drift_audio() -> void:
		var s = main.get("sfx") if main != null else null
		if s == null:
			return
		var key := "ghost%d" % int(p.get("slot"))   # one loop player per slot (reused)
		if not _drift_on:
			_drift_on = true
			_sfx("ghost_boo")
			if s.has_method("start_loop"):
				s.start_loop("ghost_drift", key, -6.0, self, global_position)
		elif s.has_method("loop_at"):
			s.loop_at(key, global_position)

	## respawned (or the run moved on): a puff and gone
	func vanish() -> void:
		fade = 1.0
		if main != null and main.get("fx") != null:
			main.fx.puff(global_position + Vector3(0, 0.8, 0.3), Color(1, 1, 1), 6)
		queue_free()
