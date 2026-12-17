extends Node
## BIOSLOP PARTY MUTATORS + STARTING LOADOUTS + SLOP+ (META). One node under bs_main ("BsMutators"),
## made by Meta.begin_run(main, cfg). It writes its share of `main.mods` as a DELTA (multipliers
## multiply in / divide out, additive keys add / subtract) so it never clobbers UPGRADES, and
## listens to `main.hook` for the per-kill toys. clear() takes every change back out.
##   cfg = {"mutators": [ids], "loadouts": [unlock ids], "slop_plus": bool}
##   Mutators.MUTATORS {id: {name, blurb, jar}}   Mutators.jar_bonus(id) -> float
## Mutator ids: bighead confetti bonk tiny moon turbo pea pinata balloon explode rain shuffle

const MUTATORS := {
	"bighead": {"name": "Big Head Mode", "jar": 0.0, "col": Color("ffb3d9")},
	"confetti": {"name": "Confetti Overload", "jar": 0.0, "col": Color("ffd23f")},
	"bonk": {"name": "Friendly Bonk", "jar": 0.0, "col": Color("7ee0ff")},
	"tiny": {"name": "Teeny Squad", "jar": 0.05, "col": Color("b8f27a")},
	"moon": {"name": "Moon Gravity", "jar": 0.0, "col": Color("d9d9ff")},
	"turbo": {"name": "Turbo", "jar": 0.15, "col": Color("ff7b3a")},
	"pea": {"name": "Pea Shooter Purist", "jar": 0.2, "col": Color("9bff3a")},
	"pinata": {"name": "Pinata Party", "jar": 0.0, "col": Color("ff5ad2")},
	"balloon": {"name": "Balloon World", "jar": 0.1, "col": Color("ff6060")},
	"explode": {"name": "Everything Explodes", "jar": 0.05, "col": Color("ff9f3a")},
	"rain": {"name": "Slop Rain", "jar": 0.2, "col": Color("4fc21f")},
	"shuffle": {"name": "Mutator Roulette", "jar": 0.1, "col": Color("c77dff")},
}

## [key, value, "mul" | "add"]
const MOD_FX := {
	"bighead": [["head_scale", 1.8, "mul"]],   # 1.8: a big silly head that still shows the hero under it
	"tiny": [["hero_scale", 0.6, "mul"]],
	"moon": [["gravity", 0.4, "mul"]],
	"turbo": [["game_speed", 1.3, "mul"]],
	"pea": [["dmg", 2.0, "mul"], ["bullet_size", 1.6, "mul"]],
}
const SLOP_PLUS_FX := [["enemy_hp", 1.5, "mul"], ["enemy_speed", 1.15, "mul"], ["elite_chance", 0.25, "add"], ["enemy_fire_rate", 1.2, "mul"]]
const PINATA_DROPS := ["heart", "goo", "heavy", "spread", "flame", "laser", "rocket", "goo", "heart"]
const BALLOON_SKIP := ["ceiling_dripper", "crater_worm", "turret_nest", "barrel_roller", "airlock_blob"]

var main: Node = null
var cfg := {}
var active: Array = []           # mutator ids live now
var loadouts: Array = []
var slop_plus := false
var _applied: Array = []         # [key, value, kind] actually written into main.mods
var _rng := RandomNumberGenerator.new()
var _rain_t := 3.0
var _bonk_cd := {}
var _lives_given := false
var _balloons := {}              # enemy instance id -> balloon node (or null once popped)


static func jar_bonus(id: String) -> float:
	return float((MUTATORS.get(id, {}) as Dictionary).get("jar", 0.0))


static func mut_name(id: String) -> String:
	return str((MUTATORS.get(id, {}) as Dictionary).get("name", id))


func setup(m: Node, p_cfg: Dictionary = {}) -> void:
	main = m
	cfg = p_cfg
	name = "BsMutators"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.randomize()
	slop_plus = bool(cfg.get("slop_plus", false))
	loadouts = (cfg.get("loadouts", []) as Array).duplicate()
	for id in cfg.get("mutators", []):
		_turn_on(str(id))
	if slop_plus:
		for fx in SLOP_PLUS_FX:
			_mod_in(fx)
	for l in loadouts:
		var d := _udata(str(l))
		if d.has("bombs"):
			_mod_in(["bombs", int(d["bombs"]), "add"])
		if d.has("heart") and str(main.get("difficulty")) != "arcade":
			_mod_in(["max_hp", int(d["heart"]), "add"])
	for pair in [["mission_started", _on_started], ["mission_begun", _on_begun]]:
		if main.has_signal(pair[0]) and not main.is_connected(pair[0], pair[1]):
			main.connect(pair[0], pair[1])
	if main.has_signal("hook") and not main.is_connected("hook", _on_hook):
		main.connect("hook", _on_hook)


func _udata(uid: String) -> Dictionary:
	var U = load("res://scripts/bs_unlocks.gd")
	return U.data(uid)


func is_on(id: String) -> bool:
	return active.has(id)


func _turn_on(id: String) -> void:
	if active.has(id) or not MUTATORS.has(id):
		return
	active.append(id)
	for fx in MOD_FX.get(id, []):
		_mod_in(fx)


func _mod_in(fx: Array) -> void:
	var mods = main.get("mods") if main != null else null
	if not (mods is Dictionary):
		return
	var k := str(fx[0])
	if str(fx[2]) == "mul":
		mods[k] = float(mods.get(k, 1.0)) * float(fx[1])
	else:
		mods[k] = mods.get(k, 0) + fx[1]
	_applied.append(fx)


## Take every mod change back out (run over / a new run).
func clear() -> void:
	var mods = main.get("mods") if main != null and is_instance_valid(main) else null
	if mods is Dictionary:
		for fx in _applied:
			var k := str(fx[0])
			if not mods.has(k):
				continue
			if str(fx[2]) == "mul":
				mods[k] = float(mods[k]) / float(fx[1])
				if absf(float(mods[k]) - 1.0) < 0.0001:
					mods.erase(k)
			else:
				mods[k] = mods[k] - fx[1]
				if is_zero_approx(float(mods[k])):
					mods.erase(k)
	_applied.clear()
	active.clear()
	for b in _balloons.values():
		if is_instance_valid(b):
			(b as Node).queue_free()
	_balloons.clear()


func _exit_tree() -> void:
	if not _applied.is_empty():
		clear()


# ------------------------------------------------------------------ mission events

func _on_started(_idx: int = 0) -> void:
	if is_on("shuffle"):
		var pool: Array = []
		var M = load("res://scripts/bs_meta.gd")
		for id in M.mutators_owned():
			if not active.has(str(id)) and str(id) != "shuffle":
				pool.append(str(id))
		if pool.is_empty():
			for id in MUTATORS.keys():
				if not active.has(id) and id != "shuffle":
					pool.append(id)
		if not pool.is_empty():
			var pick: String = pool[_rng.randi() % pool.size()]
			_turn_on(pick)
			_flash("ROULETTE: %s!" % mut_name(pick).to_upper(), MUTATORS[pick]["col"])


func _on_begun(_idx: int = 0) -> void:
	_balloons.clear()
	var players = main.get("players")
	if not (players is Array):
		return
	var weapon := ""
	var rides: Array = []
	var extra_life := false
	for l in loadouts:
		var d := _udata(str(l))
		if d.has("weapon"):
			weapon = str(d["weapon"])
		if d.has("ride") and not rides.has(str(d["ride"])):
			rides.append(str(d["ride"]))
		if d.has("heart"):
			extra_life = true
	for p in players:
		if not is_instance_valid(p):
			continue
		if weapon != "" and not is_on("pea") and p.has_method("give_weapon"):
			p.give_weapon(weapon)
		if extra_life and not _lives_given and str(main.get("difficulty")) == "arcade":
			p.lives = int(p.lives) + 1
	_lives_given = true
	# every owned Call-In parks its ride; several park side by side (RIDES)
	var ms = main.get("mission")
	var sp: Vector3 = ms.spawn if ms != null and ms.get("spawn") is Vector3 else Vector3.ZERO
	var slot_i := 0
	for ride in rides:
		var at := sp + Vector3(4.0 + slot_i * 5.0, 1.0, 0.0)
		var med := str(main.medium_at(at)) if main.has_method("medium_at") else "air"
		if (ride == "slop_tank" and med == "air") or (ride == "slop_camel" and med in ["air", "lowgrav"]):
			if main.has_method("spawn_vehicle"):
				main.spawn_vehicle(ride, at)
				slot_i += 1
	if not active.is_empty():
		var names: Array = []
		for id in active:
			names.append(mut_name(id))
		_flash(" + ".join(names).to_upper(), Color("c77dff"))


func _flash(text: String, col: Color) -> void:
	var h = main.get("hud")
	if h != null and is_instance_valid(h) and h.has_method("flash"):
		h.flash(text, col)


# ------------------------------------------------------------------ hooks

func _on_hook(hname: String, data: Dictionary = {}) -> void:
	match hname:
		"kill":
			var pos: Vector3 = data.get("pos", Vector3.ZERO) if data.get("pos") is Vector3 else Vector3.ZERO
			var tn = data.get("target")
			if is_instance_valid(tn) and tn is Node3D:
				pos = (tn as Node3D).global_position + Vector3(0, 0.8, 0)
			var is_boss := bool(data.get("boss", false))
			if is_on("confetti") and main.fx != null:
				main.fx.confetti(pos, 40)
				main.fx.confetti(pos + Vector3(0, 1, 0), 24)
			if is_on("explode") and not is_boss:
				call_deferred("_boom", pos)
			if is_on("pinata") and not is_boss:
				if main.fx != null:
					main.fx.confetti(pos, 14)
				if _rng.randf() < 0.14:
					call_deferred("_drop", pos)
		"jump":
			if is_on("confetti") and main.fx != null and data.get("pos") is Vector3:
				main.fx.confetti(data["pos"], 8)
		"pickup":
			if is_on("pea"):
				var p = data.get("player")
				if p != null and is_instance_valid(p) and str(p.get("weapon")) != "pistol":
					p.give_weapon("pistol")


func _boom(pos: Vector3) -> void:
	if main != null and is_instance_valid(main) and main.has_method("explode"):
		main.explode(pos, 3.2, 3.0, 0, "m")


func _drop(pos: Vector3) -> void:
	if main != null and is_instance_valid(main) and main.has_method("spawn_pickup"):
		var k: String = PINATA_DROPS[_rng.randi() % PINATA_DROPS.size()]
		if is_on("pea") and not (k in ["heart", "goo"]):
			k = "heart"
		main.spawn_pickup(k, pos)


# ------------------------------------------------------------------ per frame

func _physics_process(delta: float) -> void:
	if main == null or not is_instance_valid(main) or str(main.get("state")) != "playing":
		return
	if is_on("pea"):
		for p in main.players:
			if is_instance_valid(p) and str(p.weapon) != "pistol" and p.get("in_vehicle") == null:
				p.give_weapon("pistol")
	if is_on("bonk"):
		_bonk_tick(delta)
	if is_on("rain"):
		_rain_tick(delta)
	if is_on("balloon"):
		_balloon_tick(delta)


func _bonk_tick(delta: float) -> void:
	for k in _bonk_cd.keys():
		_bonk_cd[k] = float(_bonk_cd[k]) - delta
		if float(_bonk_cd[k]) <= 0.0:
			_bonk_cd.erase(k)
	var ps: Array = main.players
	for a in ps:
		if not is_instance_valid(a) or not bool(a.alive) or a.in_vehicle != null or a.velocity.y > 0.5:
			continue
		for b in ps:
			if a == b or not is_instance_valid(b) or not bool(b.alive) or b.in_vehicle != null:
				continue
			var key := "%d:%d" % [a.slot, b.slot]
			if _bonk_cd.has(key):
				continue
			var dx := absf(a.global_position.x - b.global_position.x)
			var dy: float = a.global_position.y - (b.global_position.y + 1.55)
			if dx < 0.75 and dy > -0.45 and dy < 0.35:
				_bonk_cd[key] = 0.4
				if a.has_method("launch"):
					a.launch(Vector3(a.velocity.x, 17.0, 0.0))
				else:
					a.velocity.y = 17.0
				if main.fx != null:
					main.fx.puff(b.global_position + Vector3(0, 1.7, 0), Color(1, 1, 1), 6)
					main.fx.text(b.global_position + Vector3(0, 2.6, 0), "BONK!", Color("7ee0ff"), 1.1)
				main.play_sfx("land", b.global_position)


func _rain_tick(delta: float) -> void:
	_rain_t -= delta
	if _rain_t > 0.0:
		return
	_rain_t = _rng.randf_range(2.2, 3.8)
	if main.cam != null and bool(main.cam.get("locked")) and main.mission != null and main.mission.get("boss") != null:
		_rain_t = 5.0   # gentler during boss fights
	var r: Rect2 = main.screen_rect()
	var foes := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if is_instance_valid(e) and bool(e.get("alive")):
			foes += 1
	if foes >= 28:
		return
	var x := _rng.randf_range(r.position.x + r.size.x * 0.3, r.end.x - 2.0)
	var y := r.end.y + 2.0
	if main.has_method("spawn_enemy"):
		main.spawn_enemy("slop_blob", Vector3(x, y, 0), {"awake": true})
	if main.fx != null:
		main.fx.goo(Vector3(x, r.end.y - 0.5, 0), 6)


func _balloon_tick(_delta: float) -> void:
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(e) or e.is_in_group("bs_boss"):
			continue
		var eid := e.get_instance_id()
		if not _balloons.has(eid):
			if str(e.get("anchor")) != "feet" or e.get("grav_on") != true or BALLOON_SKIP.has(str(e.get("kind"))) \
					or not bool(e.get("awake")) or not bool(e.get("on_floor")):
				continue
			var b := _make_balloon(e)
			_balloons[eid] = b
			e.set("grav_on", false)
			e.set_meta("bs_balloon_y", (e as Node3D).global_position.y + 2.6)
			continue
		var bal = _balloons[eid]
		if not is_instance_valid(bal):
			continue
		if not bool(e.get("alive")) or float(e.get("hp")) < float(e.get("max_hp")) - 0.01:
			# POP! down he goes
			if main.fx != null:
				main.fx.confetti((bal as Node3D).global_position, 10)
			main.play_sfx("goo_pop", (bal as Node3D).global_position)
			(bal as Node).queue_free()
			_balloons[eid] = null
			e.set("grav_on", true)
			continue
		var ty := float(e.get_meta("bs_balloon_y", 3.0)) + sin(Time.get_ticks_msec() * 0.003 + eid % 7) * 0.35
		var v: Vector3 = e.get("vel")
		v.y = clampf((ty - (e as Node3D).global_position.y) * 2.0, -2.0, 2.5)
		e.set("vel", v)


func _make_balloon(e: Node) -> Node3D:
	var root := Node3D.new()
	root.name = "MetaBalloon"
	var col := Color.from_hsv(_rng.randf(), 0.75, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col * 0.35
	mat.roughness = 0.25
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.3
	sm.radial_segments = 12
	sm.rings = 6
	ball.mesh = sm
	ball.material_override = mat
	ball.position = Vector3(0, 3.1, 0)
	root.add_child(ball)
	var str_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.02
	cm.height = 1.4
	cm.radial_segments = 4
	str_mi.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.95, 0.95)
	str_mi.material_override = smat
	str_mi.position = Vector3(0, 1.9, 0)
	root.add_child(str_mi)
	e.add_child(root)
	return root
