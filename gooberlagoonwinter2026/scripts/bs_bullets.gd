extends Node3D
## BIOSLOP bullets (CORE). Pooled, NOT physics bodies. One MultiMesh draws them all.
## Each physics frame every bullet sweeps its segment against the 2D boxes of the
## "bs_hittable" group (bs_box() Rect2 in world XY) and raycasts layer 1 (world).
##   main.bullets.spawn(from: Vector3, vel: Vector3, kind: String, team: int,
##                      shooter: Node, dmg: float = -1.0, opts: Dictionary = {}) -> int
##   main.fire(from, dir, kind, team, shooter) is the friendly wrapper (dir is a
##   direction; speed and damage come from KINDS, or pass a velocity longer than 1.5).
## Team rules: team 0 bullets hit team 1 and team -1 (crates, captives); team 1 bullets
## hit team 0 only. Bullets skip targets whose `alive` is false or `invuln` > 0.
## opts: {"dmg": f, "life": s, "r": radius scale, "color": Color, "gravity": f,
##        "home": bool, "pierce": bool}
## MODS: team-0 bullets whose shooter is a hero (has hero_id) read bs_main.mod():
##   dmg, bullet_size, bullet_speed (not goo), bullet_life, pierce (int: extra foes a shot
##   passes through), bounce (int: wall bounces), split (int: mini shots fan out on the
##   first foe hit), homing (float: >0 = homing, bigger = sharper), explode_r (float: shots
##   pop in a blast of that radius), grenade_r (x goo blast radius), grenade_dmg (x).

const CAP := 320

## kind -> look and behaviour. r = radius, st = stretch along travel,
## life = seconds, g = gravity, pierce = keeps going, boom = explode radius on hit.
const KINDS := {
	"pea":    {"r": 0.19, "st": 1.8, "col": Color(1.0, 0.9, 0.2), "life": 1.6, "dmg": 1.0, "speed": 30.0},
	"slug":   {"r": 0.17, "st": 3.0, "col": Color(1.0, 0.6, 0.1), "life": 1.4, "dmg": 1.0, "speed": 36.0},
	"flame":  {"r": 0.30, "st": 1.2, "col": Color(1.0, 0.45, 0.12), "life": 0.42, "dmg": 1.2, "speed": 15.0, "grow": 1.6, "drag": 2.0, "rise": 5.0},
	"laser":  {"r": 0.14, "st": 9.0, "col": Color(0.35, 0.95, 1.0), "life": 1.0, "dmg": 0.8, "speed": 55.0, "pierce": true},
	"rocket": {"r": 0.22, "st": 2.6, "col": Color(1.0, 0.35, 0.7), "life": 2.6, "dmg": 5.0, "speed": 17.0, "home": true, "boom": 2.2},
	"spread": {"r": 0.2, "st": 1.5, "col": Color(1.0, 0.3, 0.3), "life": 1.2, "dmg": 1.0, "speed": 28.0},
	"goo":    {"r": 0.30, "st": 1.0, "col": Color(0.5, 1.0, 0.3), "life": 2.2, "dmg": 8.0, "speed": 13.0, "g": 24.0, "boom": 3.2, "bounce": true},
	"enemy":      {"r": 0.34, "st": 1.0, "col": Color(1.0, 0.42, 0.0), "life": 4.0, "dmg": 1.0, "speed": 9.0},
	"enemy_big":  {"r": 0.55, "st": 1.0, "col": Color(1.0, 0.12, 0.6), "life": 5.0, "dmg": 1.0, "speed": 7.0},
	"enemy_laser": {"r": 0.16, "st": 7.0, "col": Color(1.0, 0.15, 0.6), "life": 2.0, "dmg": 1.0, "speed": 26.0},
	"enemy_bomb": {"r": 0.38, "st": 1.0, "col": Color(1.0, 0.35, 0.0), "life": 4.0, "dmg": 1.0, "speed": 10.0, "g": 18.0, "boom": 2.0},
}

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (COLOR.a < 0.5) {
		// enemy shot: saturated glowing ball, hot centre, dark ink rim (reads on any sky)
		vec3 c = COLOR.rgb * 1.12;
		c = mix(c, COLOR.rgb * 1.5 + vec3(0.12, 0.1, 0.05), smoothstep(0.82, 1.0, f));
		c = mix(vec3(0.16, 0.03, 0.08), c, smoothstep(0.22, 0.42, f));
		ALBEDO = c;
	} else {
		// hero shot: the shooter's slot colour in the core, a bright WHITE rim (enemy shots
		// have a dark ink rim), so ours never read as incoming fire
		vec3 c = COLOR.rgb * 1.1;
		ALBEDO = mix(vec3(1.35, 1.35, 1.35), c, smoothstep(0.28, 0.5, f));
	}
}
"""

const HERO_NEUTRAL := Color(0.75, 0.95, 1.0)   # hero-side shots with no slot (driverless rides, turrets)

var main: Node
var mm: MultiMesh
var mmi: MultiMeshInstance3D
var b: Array = []          # live bullets (Dictionaries)
var _targets: Array = []   # [node, Rect2, team] gathered once per frame
var _ray := PhysicsRayQueryParameters3D.new()
var hits_total := 0        # for tests
var last_vel := Vector3.ZERO   # velocity of the most recent spawn (tests)


func _ready() -> void:
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mm.mesh = sm
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mmi.material_override = mat
	mmi.custom_aabb = AABB(Vector3(-100000, -100000, -50), Vector3(200000, 200000, 100))
	add_child(mmi)
	_ray.collision_mask = 1
	_ray.hit_from_inside = false


func clear() -> void:
	b.clear()
	mm.visible_instance_count = 0


func count() -> int:
	return b.size()


func spawn(from: Vector3, vel: Vector3, kind: String, team: int, shooter: Node, dmg: float = -1.0, opts: Dictionary = {}) -> int:
	if b.size() >= CAP:
		b.pop_front()
	var k: Dictionary = KINDS.get(kind, KINDS["enemy"])
	from.z = 0.0
	vel.z = 0.0
	last_vel = vel
	var d := {
		"p": from, "v": vel, "kind": kind, "team": team, "shooter": shooter,
		"dmg": dmg if dmg >= 0.0 else float(opts.get("dmg", k["dmg"])),
		"life": float(opts.get("life", k["life"])), "age": 0.0,
		"r": float(k["r"]) * float(opts.get("r", 1.0)),
		"col": opts.get("color", k["col"]),
		"g": float(opts.get("gravity", k.get("g", 0.0))),
		"home": bool(opts.get("home", k.get("home", false))),
		"pierce": bool(opts.get("pierce", k.get("pierce", false))),
		"boom": float(k.get("boom", 0.0)),
		"bounce": 1 if bool(k.get("bounce", false)) else 0,
		"damp": 0.45,
		"pierce_n": 0,
		"split": 0,
		"home_k": 1.0,
		"hit": [],
	}
	if team == 0 and main != null and shooter != null and is_instance_valid(shooter) and shooter.get("hero_id") != null and not opts.has("child"):
		_apply_mods(d, kind)
	if opts.has("child"):
		d["child"] = true
		d["split"] = 0
	if team == 0 and not opts.has("color"):
		# every hero shot wears its shooter's slot colour (one family, never enemy orange/pink)
		d["col"] = HERO_NEUTRAL
		var who := shooter
		if who != null and is_instance_valid(who) and who.get("color") == null and who.has_method("driver"):
			who = who.driver()   # a ride's shots wear its driver's colour
		if who != null and is_instance_valid(who) and who.get("color") is Color:
			d["col"] = (who.get("color") as Color).lightened(0.25)
	b.append(d)
	return b.size()


func _apply_mods(d: Dictionary, kind: String) -> void:
	var m = main
	if m.mods.is_empty():
		return
	if kind == "goo":
		d["dmg"] = float(d["dmg"]) * float(m.mod("dmg", 1.0)) * float(m.mod("grenade_dmg", 1.0))
		d["boom"] = float(d["boom"]) * float(m.mod("grenade_r", 1.0))
		return
	d["dmg"] = float(d["dmg"]) * float(m.mod("dmg", 1.0))
	d["r"] = float(d["r"]) * float(m.mod("bullet_size", 1.0))
	d["v"] = (d["v"] as Vector3) * float(m.mod("bullet_speed", 1.0))
	d["life"] = float(d["life"]) * float(m.mod("bullet_life", 1.0))
	d["pierce_n"] = int(m.mod("pierce", 0))
	var bn := int(m.mod("bounce", 0))
	if bn > 0:
		d["bounce"] = int(d["bounce"]) + bn
		d["damp"] = 1.0
	d["split"] = int(m.mod("split", 0))
	var hk := float(m.mod("homing", 0.0))
	if hk > 0.0:
		d["home"] = true
		d["home_k"] = hk
	var er := float(m.mod("explode_r", 0.0))
	if er > 0.0:
		d["boom"] = maxf(float(d["boom"]), er)
	last_vel = d["v"]


func _gather() -> void:
	_targets.clear()
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		var tm = n.get("team")
		var team: int = int(tm) if tm != null else 1
		var r: Rect2 = n.bs_box()
		_targets.append([n, r, team])


## Segment (a->b) vs rect grown by r: entry fraction 0..1, or -1.
static func seg_rect(a: Vector2, bb: Vector2, rc: Rect2, r: float) -> float:
	var g := rc.grow(r)
	var d := bb - a
	var t0 := 0.0
	var t1 := 1.0
	for ax in 2:
		var p0: float = a[ax]
		var dd: float = d[ax]
		var lo: float = g.position[ax]
		var hi: float = g.end[ax]
		if absf(dd) < 0.000001:
			if p0 < lo or p0 > hi:
				return -1.0
		else:
			var ta := (lo - p0) / dd
			var tb := (hi - p0) / dd
			if ta > tb:
				var tmp := ta
				ta = tb
				tb = tmp
			t0 = maxf(t0, ta)
			t1 = minf(t1, tb)
			if t0 > t1:
				return -1.0
	return t0


## PILLOW BRAWL (main.brawl): a hero's shot may hit any OTHER hero (not its own ride).
func _brawl_hit(d: Dictionary, tn: Node) -> bool:
	if main == null or not bool(main.get("brawl")) or not tn.is_in_group("bs_player"):
		return false
	var sh = d["shooter"]
	if sh == null or not is_instance_valid(sh):
		return true
	return sh != tn and tn.get("in_vehicle") != sh


func _can_hit(team: int, tteam: int) -> bool:
	if team == 0:
		return tteam == 1 or tteam == -1
	if team == 1:
		return tteam == 0
	return false


func _physics_process(delta: float) -> void:
	if main != null and main.get("paused"):
		return
	if b.is_empty():
		mm.visible_instance_count = 0
		return
	_gather()
	var space := get_world_3d().direct_space_state
	var view: Rect2 = main.screen_rect().grow(6.0) if main != null else Rect2(-1e6, -1e6, 2e6, 2e6)
	var keep: Array = []
	for d in b:
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) > float(d["life"]):
			_expire(d, true)
			continue
		var v: Vector3 = d["v"]
		var kind: String = d["kind"]
		var kd: Dictionary = KINDS.get(kind, KINDS["enemy"])
		if float(d["g"]) > 0.0:
			v.y -= float(d["g"]) * delta
		if kd.has("drag"):
			v *= maxf(0.0, 1.0 - float(kd["drag"]) * delta)
		if kd.has("rise"):
			v.y += float(kd["rise"]) * delta
		if bool(d["home"]):
			v = _home(d, v, delta)
		d["v"] = v
		var p0: Vector3 = d["p"]
		var p1: Vector3 = p0 + v * delta
		if main != null and main.fx != null:
			var pf := Engine.get_physics_frames()
			if kind == "rocket" and pf % 3 == 0:
				main.fx.blob(p0 + Vector3(0, 0, -0.35), -v * 0.08 + Vector3(0, 0.6, 0), 0.17, 0.24, Color(1.2, 0.92, 1.08, 0.58), 0.0, 0.03)
			elif kind == "goo" and pf % 4 == 0:
				main.fx.blob(p0 + Vector3(0, 0, -0.3), Vector3(0, 0.4, 0), 0.13, 0.22, Color(0.62, 1.35, 0.36, 0.65), 4.0, 0.02)
		var dead := false
		# world ray
		var wall_t := 2.0
		var wall_n := Vector3.ZERO
		if p0.distance_squared_to(p1) > 0.0000001:
			_ray.from = p0
			_ray.to = p1
			var hit := space.intersect_ray(_ray)
			if not hit.is_empty():
				wall_t = p0.distance_to(hit["position"]) / maxf(0.0001, p0.distance_to(p1))
				wall_n = hit["normal"]
		# hittables
		var a2 := Vector2(p0.x, p0.y)
		var b2 := Vector2(p1.x, p1.y)
		var best_t := 2.0
		var best: Array = []
		var sweep := Rect2(a2, b2 - a2).abs().grow(float(d["r"]))
		var bteam: int = d["team"]
		# GOO GRENADE AIRBURST!! Shooting a friendly mid-air Goo Grenade triggers a boosted sky shockwave!
		if bteam == 0 and kind != "goo" and not bool(d.get("child", false)) and main != null:
			var airburst_hit := false
			for gb in b:
				if gb == d or String(gb["kind"]) != "goo" or int(gb["team"]) != 0 or float(gb["life"]) <= 0.0 or float(gb["age"]) < 0.08:
					continue
				var gp: Vector3 = gb["p"]
				var gr := Rect2(gp.x - 0.78, gp.y - 0.78, 1.56, 1.56)
				if seg_rect(a2, b2, gr, float(d["r"])) >= 0.0:
					var ab_boom := float(gb["boom"])
					var ab_dmg := float(gb["dmg"])
					gb["boom"] = 0.0
					gb["life"] = -1.0
					var sh_ab = d["shooter"] if is_instance_valid(d["shooter"]) else null
					main.explode(gp, ab_boom * 1.45, ab_dmg * 1.35, 0, "m", sh_ab)
					if sh_ab != null and sh_ab.get("slot") != null:
						main.add_score(int(sh_ab.get("slot")), 200, gp + Vector3(0, 0.8, 0))
					if main.has_method("add_style"):
						main.add_style(16.0)
					if main.fx != null:
						if main.fx.has_method("ring"):
							main.fx.ring(gp, 0.4, 3.8, 0.34, Color(0.75, 1.55, 0.45, 0.92))
						main.fx.goo(gp, 20, Color("a6ff4f"))
						main.fx.confetti(gp, 14)
						main.fx.text(gp + Vector3(0, 1.2, 0), "AIRBURST! +200", Color("b8ff55"), 1.15)
					main.hitstop(0.05)
					airburst_hit = true
					break
			if airburst_hit:
				dead = true
				continue
		for tg in _targets:
			if not sweep.intersects(tg[1]):
				continue
			var tt: int = tg[2]
			if bteam == 0:
				if tt != 1 and tt != -1 and not _brawl_hit(d, tg[0]):
					continue
			elif bteam != 1 or tt != 0:
				continue
			var tn: Node = tg[0]
			if tn == d["shooter"]:
				continue
			if (d["hit"] as Array).has(tn):
				continue
			var iv = tn.get("invuln")
			if iv != null and float(iv) > 0.0:
				continue
			var t := seg_rect(a2, b2, tg[1], float(d["r"]))
			if t < 0.0 or t > wall_t:
				continue
			if bool(d["pierce"]):
				_hit_target(d, tn, p0.lerp(p1, t))
				(d["hit"] as Array).append(tn)
			elif t < best_t:
				best_t = t
				best = tg
		if not best.is_empty() and int(d["pierce_n"]) > 0:
			# pierce mod: hit it and keep flying
			var atp := p0.lerp(p1, best_t)
			_hit_target(d, best[0], atp)
			(d["hit"] as Array).append(best[0])
			d["pierce_n"] = int(d["pierce_n"]) - 1
			_split(d, atp, best[0])
			best = []
			if wall_t > 1.0:
				d["p"] = p1
		if not best.is_empty():
			var at := p0.lerp(p1, best_t)
			d["p"] = at
			_hit_target(d, best[0], at)
			_split(d, at, best[0])
			_expire(d, false)
			dead = true
		elif wall_t <= 1.0:
			var at := p0.lerp(p1, wall_t)
			if int(d["bounce"]) > 0 and wall_n != Vector3.ZERO:
				d["bounce"] = int(d["bounce"]) - 1
				var vv: Vector3 = v.bounce(wall_n) * float(d["damp"])
				d["v"] = vv
				d["p"] = at + wall_n * 0.05
			else:
				d["p"] = at
				_expire(d, false)
				dead = true
		else:
			d["p"] = p1
		if not dead and not view.has_point(Vector2(p1.x, p1.y)):
			dead = true
		if not dead:
			keep.append(d)
	b = keep
	_draw()


func _home(d: Dictionary, v: Vector3, delta: float) -> Vector3:
	var p: Vector3 = d["p"]
	var best: Node = null
	var bd := 18.0 * 18.0
	for tg in _targets:
		if not _can_hit(int(d["team"]), int(tg[2])) or int(tg[2]) == -1:
			continue
		var c: Vector2 = (tg[1] as Rect2).get_center()
		var to := Vector3(c.x, c.y, 0) - p
		if to.length_squared() < bd and to.normalized().dot(v.normalized()) > 0.3:
			bd = to.length_squared()
			best = tg[0]
	if best == null:
		return v * (1.0 + delta * 0.8)
	var c2: Vector2 = (best.bs_box() as Rect2).get_center()
	var want := (Vector3(c2.x, c2.y, 0) - p).normalized() * v.length()
	return v.slerp(want, clampf(delta * 4.0 * float(d.get("home_k", 1.0)), 0.0, 1.0)) if v.length() > 0.01 else want


## split mod: a few half-damage mini shots fan out from the first foe hit
func _split(d: Dictionary, at: Vector3, tn: Node) -> void:
	var n := int(d["split"])
	if n <= 0:
		return
	d["split"] = 0
	var v: Vector3 = d["v"]
	var base := atan2(v.y, v.x)
	var spd := maxf(14.0, v.length() * 0.8)
	for i in n:
		var a := base + (float(i) - float(n - 1) * 0.5) * deg_to_rad(28.0)
		spawn(at, Vector3(cos(a), sin(a), 0) * spd, String(d["kind"]) if String(d["kind"]) != "laser" else "pea", int(d["team"]), d["shooter"] if is_instance_valid(d["shooter"]) else null, float(d["dmg"]) * 0.5, {"child": true, "life": 0.5})
		(b[b.size() - 1]["hit"] as Array).append(tn)


func _hit_target(d: Dictionary, tn: Node, at: Vector3) -> void:
	hits_total += 1
	var sh = d["shooter"]
	if sh != null and is_instance_valid(sh) and sh.get("hits") != null and int(d["team"]) == 0:
		sh.hits += 1
	if float(d["boom"]) > 0.0:
		if main != null and main.has_method("emit_hook"):
			main.emit_hook("bullet_hit", {"target": tn, "by": sh if is_instance_valid(sh) else null, "kind": String(d["kind"]), "dmg": float(d["dmg"]), "pos": at})
		return   # the explosion does the damage
	var al = tn.get("alive")
	var was := al == null or bool(al)
	var by: Node = d["shooter"] if is_instance_valid(d["shooter"]) else null
	var dmg := float(d["dmg"])
	var is_crit := false
	if int(d["team"]) == 0 and tn.is_in_group("bs_enemy") and not (String(d["kind"]) in ["flame", "goo"]):
		var mhp = tn.get("max_hp")
		if mhp != null and float(mhp) >= 6.0 and tn.has_method("bs_box"):
			var tr: Rect2 = tn.bs_box()
			if tr.size.y > 0.4 and at.y >= tr.position.y + tr.size.y * 0.68:
				dmg *= 1.35
				is_crit = true
	if main != null and bool(main.get("brawl")) and tn.is_in_group("bs_player"):
		dmg *= float(main.get("brawl_dmg"))   # HOT POTATO: 0 = shots only shove
	tn.bs_hit(dmg, at, String(d["kind"]), by)
	if main != null and main.has_method("after_hit"):
		main.after_hit(tn, was, by, String(d["kind"]), dmg, at, true)
	if main != null and main.fx != null:
		main.fx.spark(at, Color("fff688") if is_crit else d["col"])
		if is_crit:
			if main.has_method("add_style"):
				main.add_style(4.0)
			var now_f := Engine.get_physics_frames()
			var last_cf := int(tn.get_meta("bs_crit_f", -999))
			if now_f - last_cf >= 24:
				tn.set_meta("bs_crit_f", now_f)
				main.fx.text(at + Vector3(0, 0.75, 0), "CRIT!", Color("fff36b"), 0.85)


func _expire(d: Dictionary, timeout: bool) -> void:
	var boom := float(d["boom"])
	if boom > 0.0 and main != null:
		var sz := "s"
		if boom >= 3.0:
			sz = "m"
		main.explode(d["p"], boom, float(d["dmg"]), int(d["team"]), sz, d["shooter"] if is_instance_valid(d["shooter"]) else null)
		if String(d["kind"]) == "goo" and main.fx != null:
			main.fx.goo(d["p"], 14, Color(0.45, 0.95, 0.3))
	elif not timeout and main != null and main.fx != null:
		main.fx.spark(d["p"], d["col"])


func _draw() -> void:
	var n := b.size()
	mm.visible_instance_count = n
	for i in n:
		var d: Dictionary = b[i]
		var kd: Dictionary = KINDS.get(String(d["kind"]), KINDS["enemy"])
		var r: float = d["r"]
		if kd.has("grow"):
			r *= 1.0 + float(kd["grow"]) * float(d["age"]) / maxf(0.01, float(d["life"]))
		var v: Vector3 = d["v"]
		var st: float = kd["st"]
		var fwd := Vector3.RIGHT
		if v.length_squared() > 0.01:
			fwd = v.normalized()
		var up := Vector3(-fwd.y, fwd.x, 0.0)
		var bs := Basis(fwd * r * st, up * r, Vector3(0, 0, r * 1.2))
		var pos: Vector3 = d["p"]
		if st > 2.5:
			pos -= fwd * r * st * 0.6   # trail behind the tip
		mm.set_instance_transform(i, Transform3D(bs, pos))
		var c: Color = d["col"]
		if String(d["kind"]) == "flame":
			var fk := clampf(float(d["age"]) / float(d["life"]), 0.0, 1.0)
			c = c.lerp(Color(1.0, 0.15, 0.05), fk) if int(d["team"]) == 1 else c.lerp(Color(1.35, 1.32, 1.15), fk * 0.65)
		elif String(d["kind"]) == "laser" or String(d["kind"]) == "rocket":
			var pulse := 1.18 + sin(float(d["age"]) * 40.0) * 0.18
			c = Color(c.r * pulse, c.g * pulse, c.b * pulse, c.a)
		c.a = 0.0 if int(d["team"]) == 1 else 1.0
		mm.set_instance_color(i, c)
