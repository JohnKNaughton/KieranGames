extends Node
## POWER SNACKS effects (UPGRADES). One per bs_main (group "bs_snack_fx"), made by
## Snacks.fx(main). Holds the run's snacks, writes UPGRADES' share of bs_main.mods (as a delta,
## so META / mutators can share the dictionary) and runs every non-mod effect from CORE's
## hook(name, data) signal plus a light per-frame pass (bullet tweaks, shields, orbiters...).
##   give(id), reset(), owned: Array, eff: Dictionary (summed effect values), level(key) -> float
## Readability caps: puddles 8, confetti bombs 4, drones 2, rings <= 12 shots, one zap line per hit,
## text pops rate-limited. Hero shots only; enemy bullets are never recoloured.

const Snacks = preload("res://scripts/bs_snacks.gd")
const UI = preload("res://scripts/ui_kit.gd")

const ZAP_COL := Color(1.0, 0.55, 0.95)
const MAX_PUDDLES := 8
const MAX_CBOMBS := 4
const MAX_DRONES := 2

var main: Node = null
var owned: Array = []
var applied: Dictionary = {}     # our share of main.mods (key -> value)
var eff: Dictionary = {}         # effect key -> summed value
var rng := RandomNumberGenerator.new()
var row: CanvasLayer = null      # the HUD snack row
var _row_ctl: Control = null
var _sid := 0
var _goos: Array = []            # tracked hero grenades [dict]
var _puddles: Array = []         # {p: Vector3, r, t, mi, tick}
var _cbombs: Array = []          # {p, t, mi}
var _drones: Array = []          # {node, p: player, t, cd}
var _zaps: Array = []            # {a, b, t}
var _shield := {}                # player -> {"up": bool, "t": float, "mi": MeshInstance3D}
var _hf_cd := {}                 # "a:b" -> sec
var _orb_mm: MultiMeshInstance3D = null
var _orb_hit := {}               # enemy -> cooldown
var _orb_eat := {}               # player -> cooldown
var _lines: MeshInstance3D = null
var _imesh: ImmediateMesh = null
var _kills := 0
var _nuke_kills := 0
var _boss_acc := 0.0
var _rain_cd := 0.0
var _regen_t := 0.0
var _bomb_t := 0.0
var _ride_t := 0.0
var _tether_t := 0.0
var _text_cd := 0.0
var _chain_n := 0
var _raging: Node = null
var _shots := {}                 # player -> shots for golden
var _land_boom := {}             # player -> true after respawn (drop boom)
var _t := 0.0
var stats := {"crits": 0, "chains": 0, "puddles": 0, "highfives": 0, "tether_zaps": 0, "orbit_hits": 0,
	"orbit_eats": 0, "shield_pops": 0, "dodges": 0, "rings": 0, "cbombs": 0, "boomerangs": 0, "clusters": 0,
	"buddy_revives": 0, "huddled": 0, "drones": 0, "nukes": 0, "rain": 0, "stomps": 0, "gifts": 0}


func _init() -> void:
	add_to_group("bs_snack_fx")
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 50     # after players and bullets: see new shots, react to the frame
	rng.randomize()


func setup(m: Node) -> void:
	main = m
	if main.has_signal("hook") and not main.hook.is_connected(_on_hook):
		main.hook.connect(_on_hook)
	_pre = _Pre.new()
	_pre.fx = self
	_pre.process_physics_priority = -50   # before bullets move: dodges + shields
	_pre.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pre)
	_build_row()


var _pre: Node = null


class _Pre extends Node:
	var fx
	func _physics_process(delta: float) -> void:
		if fx != null:
			fx.pre_step(delta)


# ---------------------------------------------------------------- owning snacks

func level(key: String) -> float:
	return float(eff.get(key, 0.0))


func give(id: String) -> void:
	var s := Snacks.get_s(id)
	if s.is_empty():
		return
	owned.append(id)
	_recompute()
	var e: Dictionary = s.get("eff", {})
	if e.has("mystery"):
		_mystery(id)
	if e.has("arcade_life") and main != null and main.difficulty == "arcade":
		for p in main.players:
			p.lives = maxi(1, int(p.lives) + int(e["arcade_life"]))
	if e.has("bombs_now") and main != null:
		for p in main.players:
			p.give_bombs(int(e["bombs_now"]))
	if e.has("shield"):
		for p in _players():
			_shield_state(p)["up"] = true
	if row != null:
		_row_ctl.queue_redraw()


func reset() -> void:
	owned.clear()
	_recompute()
	_clear_runtime()
	if _row_ctl != null:
		_row_ctl.queue_redraw()


func _mystery(self_id: String) -> void:
	# eat one random owned snack (not mystery meat), then add 2 random non-fusion snacks
	var cands: Array = []
	for o in owned:
		if String(o) != "mystery_meat":
			cands.append(o)
	var ate := ""
	if not cands.is_empty():
		ate = String(cands[rng.randi() % cands.size()])
		owned.erase(ate)
	var np: int = main.players.size() if main != null else 1
	var unl: Array = []
	var pl := Snacks.pool(owned, unl, np)
	var adds: Array = []
	for id in pl:
		if not Snacks.is_fusion(String(id)) and String(id) != "mystery_meat" and String(id) != ate:
			adds.append(id)
	adds.shuffle()
	for i in mini(2, adds.size()):
		owned.append(adds[i])
	_recompute()
	if main != null and main.hud != null and main.hud.has_method("flash"):
		main.hud.flash("MYSTERY MEAT!", Color("b07ad0"))


## our share of main.mods, applied as a delta (multipliers multiply in/out, others add/subtract)
func _recompute() -> void:
	var target := {}
	eff = {}
	for id in owned:
		var s := Snacks.get_s(String(id))
		for k in (s.get("mods", {}) as Dictionary):
			var v = s["mods"][k]
			if Snacks.MULT.has(k):
				target[k] = float(target.get(k, 1.0)) * float(v)
			else:
				target[k] = float(target.get(k, 0.0)) + float(v)
		for k in (s.get("eff", {}) as Dictionary):
			eff[k] = float(eff.get(k, 0.0)) + float(s["eff"][k])
	if main == null or main.get("mods") == null:
		applied = target
		return
	var mods: Dictionary = main.mods
	if mods.is_empty():
		applied = {}   # someone called reset_mods(): our old share is gone already
	var keys: Array = target.keys()
	for k in applied.keys():
		if not keys.has(k):
			keys.append(k)
	for k in keys:
		if Snacks.MULT.has(k):
			var old := float(applied.get(k, 1.0))
			var nw := float(target.get(k, 1.0))
			var cur := float(mods.get(k, 1.0))
			var v := cur / old * nw if absf(old) > 0.0001 else nw
			if absf(v - 1.0) < 0.0001:
				mods.erase(k)
			else:
				mods[k] = v
		else:
			var old2 := float(applied.get(k, 0.0))
			var nw2 := float(target.get(k, 0.0))
			var v2 := float(mods.get(k, 0.0)) - old2 + nw2
			if absf(v2) < 0.0001:
				mods.erase(k)
			else:
				mods[k] = int(round(v2)) if absf(v2 - round(v2)) < 0.0001 else v2
	applied = target


func _clear_runtime() -> void:
	for pd in _puddles:
		if is_instance_valid(pd["mi"]):
			(pd["mi"] as Node).queue_free()
	_puddles.clear()
	for cb in _cbombs:
		if is_instance_valid(cb["mi"]):
			(cb["mi"] as Node).queue_free()
	_cbombs.clear()
	for d in _drones:
		if is_instance_valid(d["node"]):
			(d["node"] as Node).queue_free()
	_drones.clear()
	for p in _shield.keys():
		var st: Dictionary = _shield[p]
		if is_instance_valid(st.get("mi")):
			(st["mi"] as Node).queue_free()
	_shield.clear()
	_goos.clear()
	_zaps.clear()
	_kills = 0
	_nuke_kills = 0
	_boss_acc = 0.0
	_raging = null


# ---------------------------------------------------------------- helpers

func _players() -> Array:
	var out: Array = []
	if main == null:
		return out
	for p in main.players:
		if is_instance_valid(p):
			out.append(p)
	return out


func _alive_players() -> Array:
	var out: Array = []
	for p in _players():
		if bool(p.alive) and not bool(p.get("out")):
			out.append(p)
	return out


func _centre(n: Node) -> Vector3:
	if n != null and n.has_method("bs_box"):
		var r: Rect2 = n.bs_box()
		var c := r.get_center()
		return Vector3(c.x, c.y, 0)
	return (n as Node3D).global_position if n is Node3D else Vector3.ZERO


func _foes() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var tm = n.get("team")
		if tm == null or int(tm) != 1:
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		out.append(n)
	return out


func _on_screen(n: Node) -> bool:
	if main == null:
		return true
	var r: Rect2 = main.screen_rect().grow(1.0)
	var c := _centre(n)
	return r.has_point(Vector2(c.x, c.y))


## damage a foe directly, with CORE's kill bookkeeping (score/kill hook come from the foe + after_hit)
func _hurt(tn: Node, dmg: float, at: Vector3, kind: String, by: Node) -> void:
	if tn == null or not is_instance_valid(tn) or not tn.has_method("bs_hit"):
		return
	var al = tn.get("alive")
	var was := al == null or bool(al)
	tn.bs_hit(dmg, at, kind, by)
	if main != null and main.has_method("after_hit"):
		main.after_hit(tn, was, by, kind, dmg, at, false)


func _text(at: Vector3, s: String, col: Color, size: float = 0.9) -> void:
	if _text_cd > 0.0 or main == null or main.fx == null:
		return
	_text_cd = 0.25
	main.fx.text(at, s, col, size)


func _ring(at: Vector3, n: int, by: Node, kind: String = "pea", spd: float = 22.0) -> void:
	if main == null or main.bullets == null:
		return
	n = clampi(n, 0, 12)
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + TAU * float(i) / float(n)
		main.bullets.spawn(at, Vector3(cos(a), sin(a), 0) * spd, kind, 0, by, 1.0, {"child": true, "life": 0.7})
	stats["rings"] += 1


func _boom(at: Vector3, r: float, dmg: float, size: String = "s", by: Node = null) -> void:
	if main != null:
		main.explode(at, r, dmg, 0, size, by)


func _flat_disc(col: Color, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.12
	cm.radial_segments = 16
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col * 0.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _ball(col: Color, r: float, alpha: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col, alpha)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _world() -> Node:
	if main == null:
		return null
	if main.mission != null and is_instance_valid(main.mission):
		return main.mission
	return main.world


# ---------------------------------------------------------------- hooks

func _on_hook(nm: String, d: Dictionary) -> void:
	if owned.is_empty():
		if nm == "mission_start":
			_clear_runtime()
		return
	match nm:
		"mission_start":
			_on_mission_start()
		"bullet_hit":
			_on_bullet_hit(d)
		"kill":
			_on_kill(d)
		"jump":
			var p: Node = d.get("player")
			if level("jump_ring") > 0.0 and p != null:
				_ring(_centre(p), int(level("jump_ring")) + 0, p)
		"land":
			_on_land(d)
		"shot":
			_on_shot(d)
		"down":
			_on_down(d)
		"revive":
			var p2: Node = d.get("player")
			if level("revive_ring") > 0.0 and p2 != null:
				_ring(_centre(p2), int(level("revive_ring")), p2, "spread", 18.0)
				_boom(_centre(p2), 3.0, 6.0, "m", p2)
		"respawn":
			if level("stomp") > 0.0:
				_land_boom[d.get("player")] = true
		"vehicle_in":
			var v: Node = d.get("vehicle")
			if v != null and level("veh_armour") > 0.0 and not v.has_meta("snk_arm"):
				v.set_meta("snk_arm", true)
				var k := 1.0 + level("veh_armour")
				v.max_hp = float(v.max_hp) * k
				v.hp = float(v.hp) * k
		"vehicle_out":
			var p3: Node = d.get("player")
			if level("exit_boom") > 0.0 and p3 != null:
				_boom(_centre(p3), 3.8, 10.0, "m", p3)
				_text(_centre(p3) + Vector3(0, 1.6, 0), "ESPRESSO!", Color("ffd23f"))
		"captive":
			_on_captive(d)
		"pickup":
			if level("potluck") > 0.0:
				for p4 in _players():
					p4.give_bombs(int(level("potluck")))
		"sling":
			var p5: Node = d.get("player")
			if level("sling_ring") > 0.0 and p5 != null:
				_ring(_centre(p5), int(level("sling_ring")), p5)
		"boss_kill":
			_boss_acc = 0.0


func _on_mission_start() -> void:
	_clear_runtime()
	# someone reset main.mods since we wrote our share? write it again
	if main != null and main.get("mods") != null:
		for k in applied.keys():
			if not (main.mods as Dictionary).has(k):
				applied = {}
				_recompute()
				break
	if main != null and main.get("revives_used") != null:
		pass   # CORE resets revives per mission
	for p in _players():
		if level("bombs_now") > 0.0:
			p.give_bombs(int(level("bombs_now")))
		if level("shield") > 0.0:
			_shield_state(p)["up"] = true


func _on_bullet_hit(d: Dictionary) -> void:
	var tn: Node = d.get("target")
	var by: Node = d.get("by")
	var at: Vector3 = d.get("pos", Vector3.ZERO)
	var dmg := float(d.get("dmg", 1.0))
	if tn == null or not is_instance_valid(tn):
		return
	var tm = tn.get("team")
	if tm == null or int(tm) != 1:
		return
	if level("crit") > 0.0 and rng.randf() < level("crit"):
		stats["crits"] += 1
		_hurt(tn, dmg * 2.0, at, "crit", by)
		_text(at + Vector3(0, 0.8, 0), "CRIT!", Color("ffd23f"), 0.9)
	if level("chain") > 0.0 and _chain_n < 6:
		var best: Node = null
		var bd := 5.5
		for f in _foes():
			if f == tn:
				continue
			var dd := _centre(f).distance_to(at)
			if dd < bd:
				bd = dd
				best = f
		if best != null:
			_chain_n += 1
			stats["chains"] += 1
			_zaps.append({"a": at, "b": _centre(best), "t": 0.12})
			_hurt(best, dmg * 0.5 * level("chain"), _centre(best), "zap", by)
	var pch := level("puddle")
	if pch > 0.0 and rng.randf() < pch:
		_puddle(at)
	if level("boss_rain") > 0.0 and tn.is_in_group("bs_boss"):
		_boss_acc += dmg
		if _boss_acc >= 10.0 and _rain_cd <= 0.0:
			_boss_acc = 0.0
			_rain_cd = 1.2 / level("boss_rain")
			_rain(tn, by)


func _rain(boss: Node, by: Node) -> void:
	if main == null:
		return
	var c := _centre(boss)
	var r: Rect2 = main.screen_rect()
	for i in 2:
		var x := c.x + rng.randf_range(-2.0, 2.0)
		main.bullets.spawn(Vector3(x, r.end.y - 0.5, 0), Vector3(rng.randf_range(-1.5, 1.5), -3.0, 0), "goo", 0, by if is_instance_valid(by) else null, 6.0, {"child": true})
	stats["rain"] += 1


func _on_kill(d: Dictionary) -> void:
	var at: Vector3 = d.get("pos", Vector3.ZERO)
	var tn: Node = d.get("target")
	if tn != null and is_instance_valid(tn):
		at = _centre(tn)
	var by: Node = d.get("by")
	_kills += 1
	if level("confetti_bomb") > 0.0 and _cbombs.size() < MAX_CBOMBS and rng.randf() < level("confetti_bomb"):
		var mi := _ball(Color("ff5ad0"), 0.32)
		var w := _world()
		if w != null:
			w.add_child(mi)
			mi.global_position = at
			_cbombs.append({"p": at, "t": 0.9, "mi": mi})
	if level("kill_heal") > 0.0 and _kills % maxi(5, int(20.0 / level("kill_heal"))) == 0:
		for p in _alive_players():
			p.heal(1)
		_text(at + Vector3(0, 1.0, 0), "GARLIC HEAL!", Color("ff9ad8"))
	if level("kill_peas") > 0.0 and main != null and main.bullets.count() < 220:
		var shooter: Node = by if by != null and is_instance_valid(by) and by.get("hero_id") != null else null
		if shooter == null and not _alive_players().is_empty():
			shooter = _alive_players()[0]
		for i in int(level("kill_peas")):
			var a := PI * 0.5 + rng.randf_range(-0.9, 0.9)
			main.bullets.spawn(at, Vector3(cos(a), sin(a), 0) * 16.0, "pea", 0, shooter, 1.5, {"child": true, "home": true, "life": 1.6})
	if level("nuke") > 0.0:
		_nuke_kills += 1
		if _nuke_kills >= 30:
			_nuke_kills = 0
			_nuke()


func _nuke() -> void:
	stats["nukes"] += 1
	if main != null and main.hud != null and main.hud.has_method("flash"):
		main.hud.flash("NACHO NUKE!", Color("ffc23a"))
	if main != null:
		main.shake(1.0)
	var who: Node = null
	if not _alive_players().is_empty():
		who = _alive_players()[0]
	for f in _foes():
		if _on_screen(f):
			if main != null and main.fx != null:
				main.fx.confetti(_centre(f), 6)
			_hurt(f, 12.0, _centre(f), "nuke", who)


func _on_land(d: Dictionary) -> void:
	var p: Node = d.get("player")
	if p == null:
		return
	var fs := absf(float(d.get("fall_speed", 0.0)))
	if level("land_ring") > 0.0 and fs > 7.0:
		_ring(_centre(p), int(level("land_ring")), p)
	if level("stomp") > 0.0 and (fs > 15.0 or _land_boom.get(p, false)):
		_land_boom.erase(p)
		stats["stomps"] += 1
		_boom((p as Node3D).global_position + Vector3(0, 0.4, 0), 2.6, 4.0 * level("stomp"), "s", p)


func _on_shot(d: Dictionary) -> void:
	var p: Node = d.get("player")
	if p == null:
		return
	if _raging == p:
		p.set("_fire_cd", float(p.get("_fire_cd")) / 1.5)
	if level("golden") > 0.0:
		_shots[p] = int(_shots.get(p, 0)) + 1
		if int(_shots[p]) % 5 == 0:
			var aim: Vector2 = d.get("dir", Vector2.RIGHT)
			main.bullets.spawn(d.get("pos", _centre(p)), Vector3(aim.x, aim.y, 0) * 20.0, "slug", 0, p, 6.0, {"child": true, "r": 3.2, "color": Color("ffd23f"), "life": 1.6})
			var gb: Dictionary = main.bullets.b.back()
			gb["boom"] = 2.4
			gb["snk"] = true
	if level("mirror") > 0.0:
		var aim2: Vector2 = d.get("dir", Vector2.RIGHT)
		var W = load("res://scripts/bs_weapons.gd")
		var w: Dictionary = W.get_w(String(d.get("weapon", "pistol")))
		main.bullets.spawn(d.get("pos", _centre(p)), Vector3(-aim2.x, aim2.y if absf(aim2.x) > 0.1 else -aim2.y, 0) * float(w["speed"]), String(w["bullet"]), 0, p, float(w["dmg"]))


func _on_down(d: Dictionary) -> void:
	var p: Node = d.get("player")
	if p == null or level("buddy_revive") <= 0.0:
		return
	var pos := (p as Node3D).global_position
	for q in _alive_players():
		if q == p:
			continue
		if (q as Node3D).global_position.distance_to(pos) < 6.5:
			stats["buddy_revives"] += 1
			p.set("_down_t", 0.45)
			if main != null and main.difficulty == "arcade":
				p.lives = int(p.lives) + 1
				p.out = false
			_text(pos + Vector3(0, 2.0, 0), "BUDDY SAVE!", Color("ffb0b0"), 1.0)
			return


func _on_captive(d: Dictionary) -> void:
	var at: Vector3 = d.get("pos", Vector3.ZERO)
	if level("captive_gift") > 0.0 and main != null:
		stats["gifts"] += 1
		for i in int(level("captive_gift")):
			var kind: String = ["heart", "goo", "heart"][rng.randi() % 3]
			main.spawn_pickup(kind, at + Vector3(rng.randf_range(-1.0, 1.0), 1.2, 0))
	if level("captive_cheer") > 0.0:
		for p in _alive_players():
			p.heal(1)
			p.invuln = maxf(float(p.invuln), 3.0)
		_text(at + Vector3(0, 2.2, 0), "WOOO! GO HEROES!", Color("ff5a8a"), 1.0)
	if level("drone") > 0.0:
		_spawn_drone(d.get("by"))


func _spawn_drone(by) -> void:
	var al := _alive_players()
	if al.is_empty():
		return
	var p: Node = by if by != null and is_instance_valid(by) and al.has(by) else al[rng.randi() % al.size()]
	if _drones.size() >= MAX_DRONES:
		var old: Dictionary = _drones.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node).queue_free()
	var n := Node3D.new()
	var body := _ball(Color("6ad0ff"), 0.34)
	n.add_child(body)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.42
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ff9ad8")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.rotation_degrees = Vector3(90, 0, 0)
	n.add_child(ring)
	var w := _world()
	if w == null:
		return
	w.add_child(n)
	n.global_position = _centre(p) + Vector3(0, 1.8, 0)
	_drones.append({"node": n, "p": p, "t": 20.0, "cd": 0.3})
	stats["drones"] += 1


# ---------------------------------------------------------------- per frame

## before bullets move: dodges (fortune cookie / tiny tapas) and bubble shields
func pre_step(delta: float) -> void:
	if main == null or owned.is_empty() or bool(main.paused) or main.bullets == null:
		return
	var dodge := minf(level("dodge"), 0.6)
	var has_shield := level("shield") > 0.0
	if dodge <= 0.0 and not has_shield:
		return
	var ps := _alive_players()
	for p in ps:
		if p.in_vehicle != null or float(p.invuln) > 0.0:
			continue
		var box: Rect2 = (p.bs_box() as Rect2).grow(0.35)
		var st: Dictionary = _shield_state(p) if has_shield else {}
		for d in main.bullets.b:
			if int(d["team"]) != 1:
				continue
			var pos: Vector3 = d["p"]
			var nx: Vector3 = pos + (d["v"] as Vector3) * delta * 1.5
			var a2 := Vector2(pos.x, pos.y)
			var b2 := Vector2(nx.x, nx.y)
			if main.bullets.seg_rect(a2, b2, box, float(d["r"])) < 0.0:
				continue
			if (d["hit"] as Array).has(p):
				continue
			if has_shield and bool(st.get("up", false)):
				_pop_shield(p, st)
				d["boom"] = 0.0
				d["life"] = 0.0
				continue
			if dodge > 0.0:
				var key := "snk_dg%d" % int(p.slot)
				if not d.has(key):
					d[key] = rng.randf() < dodge
					if bool(d[key]):
						stats["dodges"] += 1
						(d["hit"] as Array).append(p)
						_text((p as Node3D).global_position + Vector3(0, 2.2, 0), "MISSED ME!", Color("9ad7f5"), 0.7)
		# touch damage pops the shield too
		if has_shield and bool(st.get("up", false)):
			var pb: Rect2 = p.bs_box()
			for f in get_tree().get_nodes_in_group("bs_enemy"):
				if not is_instance_valid(f):
					continue
				var al = f.get("alive")
				if al != null and not bool(al):
					continue
				var td = f.get("touch_dmg")
				if td != null and float(td) <= 0.0:
					continue
				if pb.intersects(f.bs_box()):
					_pop_shield(p, st)
					break


func _shield_state(p: Node) -> Dictionary:
	if not _shield.has(p):
		_shield[p] = {"up": true, "t": 0.0, "mi": null}
	return _shield[p]


func _pop_shield(p: Node, st: Dictionary) -> void:
	st["up"] = false
	st["t"] = 10.0 / maxf(1.0, level("shield"))
	p.invuln = maxf(float(p.invuln), 0.6)
	stats["shield_pops"] += 1
	if main != null and main.fx != null:
		main.fx.goo(_centre(p), 10, Color("c8a0ff"))
	if main != null:
		main.play_sfx("goo_pop", _centre(p))
	_text(_centre(p) + Vector3(0, 1.6, 0), "POP!", Color("c8a0ff"), 0.9)
	if level("shield_boom") > 0.0:
		_boom(_centre(p), 3.2, 6.0, "s", p)


func _physics_process(delta: float) -> void:
	if main == null or not is_instance_valid(main):
		return
	if bool(main.paused):
		return
	_t += delta
	_text_cd = maxf(0.0, _text_cd - delta)
	_rain_cd = maxf(0.0, _rain_cd - delta)
	_chain_n = 0
	_draw_lines_begin()
	if owned.is_empty() or main.state != "playing":
		_draw_lines_end()
		_update_shield_meshes(delta)
		if _orb_mm != null:
			_orb_mm.multimesh.visible_instance_count = 0
		return
	_patch_bullets()
	_step_goos()
	_step_shields(delta)
	_step_coop(delta)
	_step_orbit(delta)
	_step_puddles(delta)
	_step_cbombs(delta)
	_step_drones(delta)
	_step_timers(delta)
	_step_zaps(delta)
	_draw_lines_end()
	_update_shield_meshes(delta)


func _patch_bullets() -> void:
	var huddle := level("huddle")
	var hr := 5.0 + level("huddle_range")
	var disco := level("disco") > 0.0
	var wob := level("wobble")
	var boomer := level("boomerang") > 0.0
	var bsplit := level("bounce_split") > 0.0
	var bomb_b := int(level("bomb_bounce"))
	var al := _alive_players()
	for d in main.bullets.b:
		if int(d["team"]) != 0:
			continue
		if d.has("snk"):
			if bsplit and d.has("snk_b") and int(d["bounce"]) < int(d["snk_b"]):
				d["snk_b"] = int(d["bounce"])
				if main.bullets.count() < 240:
					var a := rng.randf() * TAU
					main.bullets.spawn(d["p"], Vector3(cos(a), sin(a), 0) * 22.0, "pea", 0, d["shooter"], float(d["dmg"]) * 0.5, {"child": true, "life": 0.6})
			if d.has("snk_boomer") and not d.has("snk_turned") and float(d["age"]) > float(d["life"]) * 0.42:
				d["snk_turned"] = true
				var sh = d["shooter"]
				var back := -(d["v"] as Vector3)
				if sh != null and is_instance_valid(sh):
					var to: Vector3 = _centre(sh) - (d["p"] as Vector3)
					to.z = 0.0
					if to.length() > 0.5:
						back = to.normalized() * (d["v"] as Vector3).length()
				d["v"] = back
				d["life"] = float(d["life"]) + float(d["age"]) * 1.1
				(d["hit"] as Array).clear()
				stats["boomerangs"] += 1
			continue
		d["snk"] = true
		_sid += 1
		d["snk_id"] = _sid
		var sh2 = d["shooter"]
		var hero: bool = sh2 != null and is_instance_valid(sh2) and sh2.get("hero_id") != null
		if not hero:
			continue
		var kind := String(d["kind"])
		if kind == "goo":
			if bomb_b > 0:
				d["bounce"] = int(d["bounce"]) + bomb_b
				d["damp"] = 0.7
			if not d.has("child") or level("cluster_gen") > 0.0:
				_goos.append(d)
			continue
		if d.has("child"):
			continue
		var mult := 1.0
		if huddle > 0.0:
			for q in al:
				if q != sh2 and (q as Node3D).global_position.distance_to((sh2 as Node3D).global_position) < hr:
					mult *= 1.0 + huddle
					stats["huddled"] += 1
					d["col"] = (d["col"] as Color).lerp(Color("ffd23f"), 0.5)
					break
		if _raging == sh2:
			mult *= 2.0
			d["col"] = Color("ff3b3b")
		d["dmg"] = float(d["dmg"]) * mult
		if disco:
			d["col"] = Color.from_hsv(fmod(_t * 1.7 + float(_sid) * 0.13, 1.0), 0.75, 1.0)
		if wob > 0.0:
			d["v"] = (d["v"] as Vector3).rotated(Vector3.BACK, deg_to_rad(rng.randf_range(-wob, wob)))
		if boomer:
			d["snk_boomer"] = true
		if bsplit:
			d["snk_b"] = int(d["bounce"])


## hero grenades: popcorn clusters and fondue puddles when they pop
func _step_goos() -> void:
	if _goos.is_empty():
		return
	var live := {}
	for d in main.bullets.b:
		if d.has("snk_id"):
			live[int(d["snk_id"])] = true
	var keep: Array = []
	for d in _goos:
		if live.has(int(d["snk_id"])):
			keep.append(d)
			continue
		var at: Vector3 = d["p"]
		if level("bomb_puddle") > 0.0:
			_puddle(at)
		var n := int(level("cluster"))
		var gen := int(d.get("snk_gen", 0))
		if n > 0 and (not d.has("child") or (level("cluster_gen") > 0.0 and gen < 1 and d.has("snk_gen"))):
			stats["clusters"] += 1
			for i in n:
				var a := PI * 0.5 + (float(i) - float(n - 1) * 0.5) * 0.7
				var sh = d["shooter"] if is_instance_valid(d["shooter"]) else null
				main.bullets.spawn(at + Vector3(0, 0.3, 0), Vector3(cos(a) * 5.0, sin(a) * 9.0, 0), "goo", 0, sh, float(d["dmg"]) * 0.45, {"child": true, "r": 0.7})
				var cd: Dictionary = main.bullets.b.back()
				cd["boom"] = float(cd["boom"]) * 0.6
				cd["snk_gen"] = gen + (1 if d.has("child") else 0)
	_goos = keep


func _step_shields(delta: float) -> void:
	if level("shield") <= 0.0:
		return
	for p in _players():
		var st := _shield_state(p)
		if not bool(st["up"]):
			st["t"] = float(st["t"]) - delta
			if float(st["t"]) <= 0.0 and bool(p.alive):
				st["up"] = true
				if main.fx != null:
					main.fx.puff(_centre(p), Color("c8a0ff"), 4)


func _update_shield_meshes(_delta: float) -> void:
	for p in _shield.keys():
		var st: Dictionary = _shield[p]
		var show: bool = is_instance_valid(p) and bool(st.get("up", false)) and bool(p.alive) and p.in_vehicle == null and level("shield") > 0.0 and main.state == "playing"
		var mi = st.get("mi")
		if show and (mi == null or not is_instance_valid(mi)):
			mi = _ball(Color("c8a0ff"), 1.05, 0.22)
			var w := _world()
			if w == null:
				continue
			w.add_child(mi)
			st["mi"] = mi
		if mi != null and is_instance_valid(mi):
			(mi as Node3D).visible = show
			if show:
				(mi as Node3D).global_position = _centre(p)
				var s := 1.0 + sin(_t * 5.0) * 0.04
				(mi as Node3D).scale = Vector3(s, s, s) * float(main.mod("hero_scale", 1.0))


func _step_coop(delta: float) -> void:
	var al := _alive_players()
	var n_party: int = main.players.size()
	# last one standing
	if level("rage") > 0.0 and n_party >= 2:
		var r: Node = al[0] if al.size() == 1 else null
		if r != _raging:
			_raging = r
			if r != null:
				_text(_centre(r) + Vector3(0, 2.0, 0), "LAST BOWL RAGE!", Color("ff3b3b"), 1.1)
	else:
		_raging = null
	# high fives (cooldowns always drain, so a stale one can't block a later High-Five Fries)
	for k in _hf_cd.keys():
		_hf_cd[k] = float(_hf_cd[k]) - delta
	if level("highfive") > 0.0:
		for i in al.size():
			for j in range(i + 1, al.size()):
				var a: Node3D = al[i]
				var b: Node3D = al[j]
				var key := "%d:%d" % [int(a.get("slot")), int(b.get("slot"))]
				if float(_hf_cd.get(key, 0.0)) > 0.0:
					continue
				if a.global_position.distance_to(b.global_position) < 1.0 and a.get("in_vehicle") == null and b.get("in_vehicle") == null:
					_hf_cd[key] = 8.0
					stats["highfives"] += 1
					a.heal(1)
					b.heal(1)
					var mid := (_centre(a) + _centre(b)) * 0.5
					if main.fx != null:
						main.fx.confetti(mid + Vector3(0, 0.6, 0), 14)
					_text_cd = 0.0
					_text(mid + Vector3(0, 1.8, 0), "HIGH FIVE!", Color("ffd23f"), 1.1)
					main.play_sfx("coin", mid)
					if main.difficulty == "arcade":
						a.invuln = maxf(float(a.invuln), 2.0)
						b.invuln = maxf(float(b.invuln), 2.0)
					if level("hug_boom") > 0.0:
						_boom(mid, 4.0, 8.0, "m", a)
	# tether lightning
	if level("tether") > 0.0 and al.size() >= 2:
		_tether_t -= delta
		var zap := _tether_t <= 0.0
		if zap:
			_tether_t = 0.3
		var foes: Array = _foes() if zap else []
		# beams link neighbours left to right (3 beams for 4 heroes, not 6: readable)
		var chain := al.duplicate()
		chain.sort_custom(func(x, y): return (x as Node3D).global_position.x < (y as Node3D).global_position.x)
		al = chain
		for i in al.size():
			for j in range(i + 1, mini(i + 2, al.size())):
				var a2: Vector3 = _centre(al[i])
				var b2: Vector3 = _centre(al[j])
				if a2.distance_to(b2) > 14.0:
					continue
				_bolt(a2, b2, ZAP_COL)
				if not zap:
					continue
				for f in foes:
					if not is_instance_valid(f):
						continue
					var rc: Rect2 = f.bs_box()
					if main.bullets.seg_rect(Vector2(a2.x, a2.y), Vector2(b2.x, b2.y), rc, 0.25) >= 0.0:
						stats["tether_zaps"] += 1
						_hurt(f, 1.4 * level("tether"), _centre(f), "zap", al[i])
						var ch := int(level("tether_chain"))
						if ch > 0:
							_chain_from(f, ch, 1.0 * level("tether"), al[i], foes)


func _chain_from(f: Node, n: int, dmg: float, by: Node, foes: Array) -> void:
	var from := _centre(f)
	var done: Array = [f]
	for k in n:
		var best: Node = null
		var bd := 6.0
		for g in foes:
			if done.has(g) or not is_instance_valid(g):
				continue
			var al = g.get("alive")
			if al != null and not bool(al):
				continue
			var dd := _centre(g).distance_to(from)
			if dd < bd:
				bd = dd
				best = g
		if best == null:
			return
		done.append(best)
		_zaps.append({"a": from, "b": _centre(best), "t": 0.15})
		_hurt(best, dmg, _centre(best), "zap", by)
		from = _centre(best)


func _step_orbit(delta: float) -> void:
	var n := int(level("orbit"))
	if n <= 0:
		if _orb_mm != null:
			_orb_mm.multimesh.visible_instance_count = 0
		return
	n = mini(n, 8)
	var big := level("orbit_big") > 0.0
	if _orb_mm == null or not is_instance_valid(_orb_mm):
		_orb_mm = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mm.mesh = sm
		mm.instance_count = 40
		_orb_mm.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.emission_enabled = true
		mat.emission = Color(0.15, 0.25, 0.05)
		_orb_mm.material_override = mat
		_orb_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orb_mm.custom_aabb = AABB(Vector3(-100000, -100000, -50), Vector3(200000, 200000, 100))
		main.world.add_child(_orb_mm)
	for k in _orb_hit.keys():
		_orb_hit[k] = float(_orb_hit[k]) - delta
		if float(_orb_hit[k]) <= 0.0:
			_orb_hit.erase(k)
	var foes := _foes()
	var idx := 0
	var rad := 1.7 if not big else 2.1
	var r_ball := 0.26 if not big else 0.42
	for p in _alive_players():
		if p.in_vehicle != null:
			continue
		var c := _centre(p)
		_orb_eat[p] = maxf(0.0, float(_orb_eat.get(p, 0.0)) - delta)
		for i in n:
			var a := _t * 3.2 + TAU * float(i) / float(n)
			var pos := c + Vector3(cos(a) * rad, sin(a) * rad * 0.8, 0.35)
			var oi := i % 4
			var col: Color = [Color("5a8a2a"), Color("2a2a2a"), Color("6aa03a"), Color("a0502c")][oi] if not big else Color("b0602c")
			if idx < 40:
				_orb_mm.multimesh.set_instance_transform(idx, Transform3D(Basis().scaled(Vector3.ONE * r_ball), pos))
				_orb_mm.multimesh.set_instance_color(idx, col)
				idx += 1
			var hb := Rect2(pos.x - r_ball, pos.y - r_ball, r_ball * 2.0, r_ball * 2.0)
			for f in foes:
				if _orb_hit.has(f) or not is_instance_valid(f):
					continue
				if hb.intersects(f.bs_box()):
					_orb_hit[f] = 0.4
					stats["orbit_hits"] += 1
					_hurt(f, (1.5 if not big else 3.0), pos, "orbit", p)
			if float(_orb_eat[p]) <= 0.0:
				for d in main.bullets.b:
					if int(d["team"]) != 1:
						continue
					var bp: Vector3 = d["p"]
					if Vector2(bp.x - pos.x, bp.y - pos.y).length() < r_ball + float(d["r"]):
						d["life"] = 0.0
						d["boom"] = 0.0
						_orb_eat[p] = 0.5
						stats["orbit_eats"] += 1
						if main.fx != null:
							main.fx.spark(pos, Color("8fd14f"))
						break
	_orb_mm.multimesh.visible_instance_count = idx


func _puddle(at: Vector3) -> void:
	var w := _world()
	if w == null:
		return
	var big := level("puddle_big") > 0.0
	var r := 1.3 if not big else 2.2
	var gy := at.y
	if main.mission != null and main.mission.has_method("ground_y"):
		var g := float(main.mission.ground_y(at.x))
		if g <= at.y + 0.5 and at.y - g < 4.0:
			gy = g
	if _puddles.size() >= MAX_PUDDLES:
		var old: Dictionary = _puddles.pop_front()
		if is_instance_valid(old["mi"]):
			(old["mi"] as Node).queue_free()
	var mi := _flat_disc(Color(0.45, 1.0, 0.3, 0.75) if not big else Color(1.0, 0.8, 0.25, 0.8), r)
	w.add_child(mi)
	mi.global_position = Vector3(at.x, gy + 0.06, 0)
	mi.scale = Vector3(1, 1, 0.5)
	_puddles.append({"p": Vector3(at.x, gy, 0), "r": r, "t": 4.0 if not big else 7.0, "mi": mi, "tick": 0.0})
	stats["puddles"] += 1


func _step_puddles(delta: float) -> void:
	if _puddles.is_empty():
		return
	var foes: Array = []
	var keep: Array = []
	for pd in _puddles:
		pd["t"] = float(pd["t"]) - delta
		pd["tick"] = float(pd["tick"]) - delta
		var mi = pd["mi"]
		if float(pd["t"]) <= 0.0 or not is_instance_valid(mi):
			if is_instance_valid(mi):
				(mi as Node).queue_free()
			continue
		var s := clampf(float(pd["t"]) * 2.0, 0.0, 1.0) * (1.0 + sin(_t * 6.0 + float(pd["p"].x)) * 0.05)
		(mi as Node3D).scale = Vector3(s, 1, s * 0.5)
		if float(pd["tick"]) <= 0.0:
			pd["tick"] = 0.5
			if foes.is_empty():
				foes = _foes()
			var p: Vector3 = pd["p"]
			var rr := float(pd["r"])
			var zone := Rect2(p.x - rr, p.y - 0.3, rr * 2.0, 1.1)
			for f in foes:
				if is_instance_valid(f) and zone.intersects(f.bs_box()):
					_hurt(f, 1.0 if rr < 2.0 else 1.6, p, "goo", null)
		keep.append(pd)
	_puddles = keep


func _step_cbombs(delta: float) -> void:
	var keep: Array = []
	for cb in _cbombs:
		cb["t"] = float(cb["t"]) - delta
		var mi = cb["mi"]
		if is_instance_valid(mi):
			var s := 1.0 + (0.9 - float(cb["t"])) * 0.8
			(mi as Node3D).scale = Vector3(s, s, s)
			(mi as Node3D).visible = int(float(cb["t"]) * 12.0) % 2 == 0 or float(cb["t"]) > 0.45
		if float(cb["t"]) <= 0.0:
			if is_instance_valid(mi):
				(mi as Node).queue_free()
			stats["cbombs"] += 1
			_boom(cb["p"], 2.4, 4.0, "s")
			if main.fx != null:
				main.fx.confetti(cb["p"], 18)
			continue
		keep.append(cb)
	_cbombs = keep


func _step_drones(delta: float) -> void:
	var keep: Array = []
	var foes: Array = []
	for dr in _drones:
		var n = dr["node"]
		dr["t"] = float(dr["t"]) - delta
		if not is_instance_valid(n) or float(dr["t"]) <= 0.0 or not is_instance_valid(dr["p"]):
			if is_instance_valid(n):
				if main.fx != null:
					main.fx.puff((n as Node3D).global_position, Color("6ad0ff"), 5)
				(n as Node).queue_free()
			continue
		var p: Node = dr["p"]
		var want := _centre(p) + Vector3(-0.9 * float(p.facing), 1.9 + sin(_t * 3.0) * 0.2, 0.2)
		(n as Node3D).global_position = (n as Node3D).global_position.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
		(n as Node3D).rotation.y += delta * 4.0
		dr["cd"] = float(dr["cd"]) - delta
		if float(dr["cd"]) <= 0.0 and bool(p.alive):
			dr["cd"] = 0.35
			if foes.is_empty():
				foes = _foes()
			var best: Node = null
			var bd := 15.0
			var np := (n as Node3D).global_position
			for f in foes:
				if is_instance_valid(f):
					var dd := _centre(f).distance_to(np)
					if dd < bd:
						bd = dd
						best = f
			if best != null:
				var dir := (_centre(best) - np).normalized()
				dir.z = 0.0
				main.bullets.spawn(np, dir * 28.0, "pea", 0, p, 1.0, {"child": true, "color": Color("6ad0ff")})
		keep.append(dr)
	_drones = keep


func _step_timers(delta: float) -> void:
	if level("regen") > 0.0:
		_regen_t += delta
		if _regen_t >= 10.0:
			_regen_t = 0.0
			for p in _alive_players():
				if int(p.hp) < int(p.max_hp):
					p.heal(1)
					if main.fx != null:
						main.fx.text(_centre(p) + Vector3(0, 1.4, 0), "+1 PIZZA", Color("ffb03a"), 0.7)
	if level("bomb_regen") > 0.0:
		_bomb_t += delta
		if _bomb_t >= 12.0 / level("bomb_regen"):
			_bomb_t = 0.0
			for p in _alive_players():
				p.give_bombs(1)
	if level("ride_heal") > 0.0:
		_ride_t += delta
		if _ride_t >= 6.0:
			_ride_t = 0.0
			for p in _alive_players():
				if p.in_vehicle != null:
					p.heal(1)
	if level("veh_regen") > 0.0:
		for v in get_tree().get_nodes_in_group("bs_vehicle"):
			if not is_instance_valid(v):
				continue
			var occ = v.get("occupants")
			# only rides with someone aboard (occupants is seat-sized, so ask occupied())
			var aboard: bool = v.occupied() if v.has_method("occupied") else (occ is Array and not (occ as Array).is_empty())
			if aboard and v.get("hp") != null:
				v.hp = minf(float(v.max_hp), float(v.hp) + level("veh_regen") * delta)


func _step_zaps(delta: float) -> void:
	var keep: Array = []
	for z in _zaps:
		z["t"] = float(z["t"]) - delta
		if float(z["t"]) > 0.0:
			_bolt(z["a"], z["b"], Color("ffe86a"))
			keep.append(z)
	_zaps = keep


# ---------------------------------------------------------------- zappy lines (one ImmediateMesh)

func _draw_lines_begin() -> void:
	if _lines == null or not is_instance_valid(_lines):
		_imesh = ImmediateMesh.new()
		_lines = MeshInstance3D.new()
		_lines.mesh = _imesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_lines.material_override = mat
		_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lines.custom_aabb = AABB(Vector3(-100000, -100000, -50), Vector3(200000, 200000, 100))
		main.world.add_child(_lines)
	_imesh.clear_surfaces()
	_line_n = 0


var _line_n := 0
var _line_open := false


func _bolt(a: Vector3, b: Vector3, col: Color) -> void:
	if _imesh == null:
		return
	if not _line_open:
		_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_line_open = true
	var segs := 7
	var dir := b - a
	var nrm := Vector3(-dir.y, dir.x, 0).normalized()
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var pt := a.lerp(b, t)
		if i < segs:
			pt += nrm * sin(_t * 40.0 + float(i) * 2.3) * 0.28
		_quad(prev, pt, 0.11, col)
		_quad(prev, pt, 0.045, Color(1, 1, 1))
		prev = pt
	_line_n += 1


func _quad(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := b - a
	var n := Vector3(-d.y, d.x, 0).normalized() * w
	var z := Vector3(0, 0, 0.3 if w < 0.1 else 0.28)
	var v := [a - n + z, a + n + z, b + n + z, b - n + z]
	for idx in [0, 1, 2, 0, 2, 3]:
		_imesh.surface_set_color(col)
		_imesh.surface_add_vertex(v[idx])


func _draw_lines_end() -> void:
	if _line_open:
		_imesh.surface_end()
		_line_open = false


# ---------------------------------------------------------------- HUD snack row

func _build_row() -> void:
	row = CanvasLayer.new()
	row.layer = 9
	row.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(row)
	_row_ctl = Control.new()
	_row_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row_ctl.draw.connect(_draw_row)
	row.add_child(_row_ctl)


func _process(_delta: float) -> void:
	if _row_ctl == null:
		return
	var show: bool = not owned.is_empty() and main != null and main.state in ["playing", "clear", "continue", "building"] and not bool(get_meta("hide_row", false))
	row.visible = show
	if show and Engine.get_process_frames() % 6 == 0:
		_row_ctl.queue_redraw()


func _draw_row() -> void:
	var vs := _row_ctl.get_viewport_rect().size
	var ids: Array = []
	var counts := {}
	for o in owned:
		if not counts.has(o):
			ids.append(o)
		counts[o] = int(counts.get(o, 0)) + 1
	var sz := 30.0
	var gap := 4.0
	var maxn := int((vs.x * 0.5) / (sz + gap))
	var shown := mini(ids.size(), maxn)
	var w := shown * (sz + gap) + 8.0
	var x0 := 14.0
	var y0 := vs.y - sz - 18.0
	# SHELL's boss bar owns the bottom centre: sit above its backing while it shows
	if main != null and main.hud != null and main.hud.has_method("boss_visible") and bool(main.hud.boss_visible()):
		y0 = vs.y - 130.0 - sz
	UI.draw_rr(_row_ctl, Rect2(x0 - 4.0, y0 - 4.0, w, sz + 8.0), Color(0.05, 0.06, 0.17, 0.55), 10)
	var f := UI.font_title()
	for i in shown:
		var id := String(ids[i])
		var c := Vector2(x0 + i * (sz + gap) + sz * 0.5, y0 + sz * 0.5)
		var s := Snacks.get_s(id)
		var rc: Color = Snacks.RARITY_COL.get(String(s.get("rarity", "common")), Color.WHITE)
		_row_ctl.draw_circle(c, sz * 0.5, Color(rc, 0.35))
		Snacks.draw_icon(_row_ctl, id, c, sz * 0.38)
		if int(counts[id]) > 1:
			UI.draw_text(_row_ctl, f, c + Vector2(2, sz * 0.5 + 2), "x%d" % int(counts[id]), 13, Color.WHITE, 4)
	if ids.size() > shown:
		UI.draw_text(_row_ctl, f, Vector2(x0 + w, y0 + sz * 0.7), "+%d" % (ids.size() - shown), 18, Color.WHITE, 4)
