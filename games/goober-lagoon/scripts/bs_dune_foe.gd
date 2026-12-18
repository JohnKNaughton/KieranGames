extends "res://scripts/bs_enemy.gd"
## BIOSLOP desert foes (DUNEFOES, 2026-12-17) for D1 THE DUNE SEA (bs_m8) and D2 SPICE
## CITADEL (bs_m9). A loving parody: every name here is our own and goofy.
## Spawned like any foe: Enemies.spawn(kind, at, opts) or a mission wave
## {kind, x, y, delay, opts}. bs_enemies._all() merges KINDS below (biome "desert").
##
## Kinds (and their extra opts):
##   shield_goon      shield bubble; fast shots bounce off, SLOW hits get through
##   shield_trooper   the same, tougher (crest + shoulder pads, magenta suit)
##   sand_trout       a little wriggler that hides in the sand and leaps out to nibble.
##                    opts.swarm = n (1..8) spawns n of them around the spot (default 3)
##   spice_cultist    a bouncy robed hopper with big blue eyes; chants
##   harvester_drone  a small flyer: dips to scoop spice from the sand, then shoots
##   thopter_goon     a goon in a flappy-winged pod; hovers and shoots
##
## SLOW vs FAST (the shield rule, see is_slow()):
##   FAST = the bullet of any bs_weapons row WITHOUT "slow": true (pea, laser, spread;
##   also the weapon ids pistol/laser/spread) -> pings off the bubble.
##   The Heavy Slopper (slug) is SLOW: Dusty Dewdrop's grotto gift is the counter for D2.
##   Everything else is SLOW and gets through: melee (bonk), boom (goo grenades, rocket
##   blasts, every explosion), heavy (slug), flame, rocket, crush (ride rams), peck, chomp, stomp...
##   Safety net: after SOAK fast pings in a row the bubble fizzles for a few seconds,
##   so even a squad that never bonks or bombs can still win.

const DM := preload("res://scripts/bs_dune_models.gd")
const W := preload("res://scripts/bs_weapons.gd")

const KINDS := {
	"shield_goon": {"biome": "desert", "hp": 4, "score": 250, "size": Vector2(1.5, 2.0), "ai": "shield", "speed": 1.6,
		"fire": "e_ball", "rate": 2.6, "burst": 1, "range": 15.0, "windup": 0.6, "shield": true, "soak": 24,
		"script": "res://scripts/bs_dune_foe.gd",
		"blurb": "A goon with a shield belt. Fast shots go PING. Slow ones go BONK. He has not worked out why."},
	"shield_trooper": {"biome": "desert", "hp": 9, "score": 450, "size": Vector2(1.6, 2.2), "ai": "shield", "speed": 1.3,
		"fire": "e_ball", "rate": 2.4, "burst": 2, "range": 16.0, "windup": 0.7, "shield": true, "soak": 36,
		"script": "res://scripts/bs_dune_foe.gd",
		"blurb": "A shield goon who did the advanced course. Still can't stop a slow bonk. Nobody can."},
	"sand_trout": {"biome": "desert", "hp": 1, "score": 60, "size": Vector2(0.9, 0.7), "ai": "trout", "speed": 3.2,
		"script": "res://scripts/bs_dune_foe.gd", "mirror": true,
		"blurb": "Little sand wrigglers. They come in gangs and they nibble. Ticklish, mostly."},
	"spice_cultist": {"biome": "desert", "hp": 3, "score": 150, "size": Vector2(0.9, 1.9), "ai": "cultist", "speed": 4.2, "jump": 10.0,
		"script": "res://scripts/bs_dune_foe.gd",
		"blurb": "Had far too much spice. Eyes went blue. Now bounces everywhere, chanting about snacks."},
	"harvester_drone": {"biome": "desert", "hp": 4, "score": 200, "size": Vector2(1.2, 0.9), "anchor": "center", "ai": "harvester",
		"speed": 3.2, "grav": false, "fire": "e_ball", "rate": 2.2, "burst": 2, "range": 16.0,
		"script": "res://scripts/bs_dune_foe.gd", "mirror": true,
		"blurb": "A little spice scooper. Scoops, shoots, scoops again. Never empties its bin."},
	"thopter_goon": {"biome": "desert", "hp": 4, "score": 200, "size": Vector2(1.8, 1.6), "anchor": "center", "ai": "thopter",
		"speed": 3.0, "grav": false, "fire": "e_ball", "rate": 2.3, "burst": 1, "range": 16.0,
		"script": "res://scripts/bs_dune_foe.gd", "mirror": true,
		"blurb": "A goon in a flapping dragonfly pod. The wings go flap. The goon goes 'wheee'."},
}

const CHANTS := ["Spiiice!", "Snack sea!", "Blue eyes!", "The spice must snack!", "Boing!", "Worm worm worm!", "Spice nice!"]

const TIP := "THE SLOW SHOT GETS THROUGH!"
const HINT := "BONK IT! BOMB IT!"

# ------------------------------------------------------------------ slow vs fast

static var _fast := {}


## True when a hit of this kind gets through a shield bubble (see the header).
static func is_slow(hit_kind: String) -> bool:
	if _fast.is_empty():
		for id in W.WEAPONS:
			var row: Dictionary = W.WEAPONS[id]
			if not bool(row.get("slow", false)):
				_fast[id] = true
				_fast[str(row["bullet"])] = true
	return not _fast.has(hit_kind)


# ------------------------------------------------------------------ state

var shielded := false     # this kind has a bubble
var shield_on := false
var deflects := 0         # fast shots pinged off (tests read this)
var _soak := 0
var _down_t := 0.0
var _ping := 0.0
var _pierce := 0.0
var _hint_n := 0
var _bubble: MeshInstance3D
var _bmat: ShaderMaterial
var _chant_t := 0.0
var _puff_t := 0.0

static var _hint_f := -100000
static var _volley_f := -100000  # harvester drones: one volley anywhere per ~1.2 s
var _floor_y := NAN
var _aim_at := Vector3.ZERO
var _aim_line: MeshInstance3D
var _aim_mat: StandardMaterial3D
static var _bite_f := -100000   # trout: one nibble anywhere per ~0.75 s (arcade: no squad wipes)
var _bit := false               # trout: this trout already nibbled someone this surfacing
static var _chant_f := -100000

const BUBBLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
uniform float flash = 0.0;
uniform float pierce = 0.0;
uniform float seed = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(f, 2.0);
	float bands = 0.5 + 0.5 * sin(lp.y * 14.0 - TIME * 5.0 + seed);
	float flick = 0.8 + 0.2 * sin(TIME * 23.0 + seed * 3.0) * sin(TIME * 7.0 + seed);
	vec3 c = mix(vec3(0.08, 0.5, 1.0), vec3(0.45, 0.88, 1.0), bands * 0.5 + rim * 0.4);   // saturated blue: reads on pale sand
	c = mix(c, vec3(1.0), flash);
	c = mix(c, vec3(1.0, 0.55, 0.15), pierce);
	ALBEDO = c;
	ALPHA = clamp((0.1 + rim * 0.85 + bands * 0.07) * flick + flash * 0.45 + pierce * 0.4, 0.0, 0.95);
}
"""
static var _bshader: Shader


func _build_model() -> Node3D:
	return DM.build(kind)


func _ready() -> void:
	super._ready()
	shielded = bool(spec.get("shield", false))
	if shielded:
		touch_dmg = 0.0      # the bubble is bouncy: walking into it never hurts (go bonk!)
		_make_bubble()
		_set_shield(true)
	if ai == "trout":
		# QA6 F-1: heroes' own _touch_damage hurts on ANY foe with touch_dmg > 0, which went
		# around the bite limiter below. 0 here = the trout's _touch() is the ONLY way it bites.
		touch_dmg = 0.0
		var n := clampi(int(opts.get("swarm", 3)), 1, 8)
		if n > 1:
			var E = load("res://scripts/bs_enemies.gd")
			for i in range(1, n):
				var o := opts.duplicate()
				o["swarm"] = 1
				o["parent"] = get_parent()
				o["trout_wait"] = 0.25 * float(i)
				var off := (1.0 if i % 2 == 1 else -1.0) * (0.9 + 0.8 * float((i - 1) / 2))
				E.spawn(kind, global_position + Vector3(off, 0.1, 0), o)
	if ai == "harvester" or ai == "thopter":
		# fly above the sand, whatever height the wave asked for
		var h := _ray(global_position + Vector3(0, 1, 0), global_position + Vector3(0, -30, 0), 1)
		if not h.is_empty():
			var g0 := (h["position"] as Vector3).y
			_floor_y = g0
			home.y = maxf(home.y, g0 + (4.0 if ai == "harvester" else 5.0))
			if ai == "harvester":
				# low enough that an up-shot or a jump-shot reaches it, its shots come in at a
				# readable slant instead of straight down (bot sweep b13: Beefo's drones at +9 m)
				home.y = minf(home.y, g0 + 6.5)
	if ai == "harvester":
		touch_dmg = 0.0      # the scoop is harmless; the drone only hurts with its marked shots
	_chant_t = randf_range(1.0, 3.0)
	if ai == "thopter":
		model.position.y = -1.1     # the pod sits in the middle of its centred hit box


func _yaw_for(f: int) -> float:
	if bool(spec.get("mirror", false)):
		return 0.25           # side-on models: mirrored in _animate, a slight turn to the camera
	return super._yaw_for(f)


func _animate(dt: float) -> void:
	super._animate(dt)
	if bool(spec.get("mirror", false)) and model:
		model.scale.x = lerpf(model.scale.x, float(facing), minf(1.0, 12.0 * dt))
	if ai == "thopter":
		for i in wings.size():
			(wings[i] as Node3D).rotation.z = sin(t * 32.0) * 0.55 * (1.0 if i == 0 else -1.0)
	elif ai == "harvester" and glow and state == "scoop":
		glow.scale = Vector3.ONE * (1.0 + st * 1.2)
	elif ai == "harvester" and glow and (state == "aim" or state == "fire"):
		glow.scale = Vector3.ONE * (1.6 + 0.5 * sin(t * 30.0))
	if shielded and _bubble:
		_ping = maxf(0.0, _ping - dt * 4.0)
		_pierce = maxf(0.0, _pierce - dt * 3.0)
		var k := 1.0 + _ping * 0.12 + sin(t * 9.0) * 0.015
		_bubble.scale = Vector3(k, k, k)
		_bmat.set_shader_parameter("flash", _ping)
		_bmat.set_shader_parameter("pierce", _pierce)


# ------------------------------------------------------------------ the shield

func _make_bubble() -> void:
	if _bshader == null:
		_bshader = Shader.new()
		_bshader.code = BUBBLE_SHADER
	_bubble = MeshInstance3D.new()
	_bubble.name = "ShieldBubble"
	var sm := SphereMesh.new()
	var r := size.x * 0.55
	sm.radius = r
	sm.height = size.y * 1.12
	sm.radial_segments = 20
	sm.rings = 10
	_bubble.mesh = sm
	_bmat = ShaderMaterial.new()
	_bmat.shader = _bshader
	_bmat.set_shader_parameter("seed", randf() * 10.0)
	_bubble.material_override = _bmat
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.position = Vector3(0, size.y * 0.5, 0)
	add_child(_bubble)


func _set_shield(on: bool) -> void:
	shield_on = on
	if _bubble:
		_bubble.visible = on


func bs_hit(dmg: float, at: Vector3, hit_kind: String, from: Node) -> void:
	if not alive or hidden_box:
		return
	if shielded:
		_tip(from)
		if shield_on and not is_slow(hit_kind):
			_deflect(at, from)
			return
		if shield_on:
			_pierce = 1.0
	super.bs_hit(dmg, at, hit_kind, from)


## A fast shot pings off: no damage, a bright flash, sparks flying back, a "ping".
func _deflect(at: Vector3, from: Node) -> void:
	awake = true
	deflects += 1
	_soak += 1
	_ping = 1.0
	var c := center()
	var n := Vector3(at.x - c.x, at.y - c.y, 0)
	if n.length() < 0.05:
		n = Vector3(-float(facing), 0.3, 0)
	n = n.normalized()
	var hit_at := c + n * size.x * 0.55
	hit_at.z = 0.4
	var fx = main.get("fx") if main else null
	if fx != null:
		if fx.has_method("spark"):
			fx.spark(hit_at, Color(0.5, 0.95, 1.0))
		if fx.has_method("blob"):
			for i in 3:
				var d := n.rotated(Vector3.BACK, randf_range(-0.7, 0.7)) + Vector3(0, 0.5, 0)
				fx.blob(hit_at, d.normalized() * randf_range(9.0, 14.0), 0.14, 0.28, Color(0.8, 1.0, 1.0), 6.0, 0.03)
	_sfx("shield_ping", hit_at, -2.0)
	_hint_n += 1
	if _hint_n >= 4:
		var f := Engine.get_physics_frames()
		if f - _hint_f > 300:     # at most one hint every ~5 s anywhere
			_hint_f = f
			_hint_n = 0
			_say(HINT, Color("4fd8ff"), 0.9)
	var soak := int(spec.get("soak", 24))
	if _soak >= soak:
		_fizzle()


## The safety net: a bubble that soaked SOAK fast pings pops for a few seconds.
func _fizzle() -> void:
	_soak = 0
	_set_shield(false)
	_down_t = 4.0
	_sfx("shield_break", center())
	_say("FIZZLE!", Color("ffd04a"), 0.9)
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("confetti"):
		fx.confetti(center(), 10)


## The first time a hero hits a shield foe in a mission: the big popup tip.
func _tip(from: Node) -> void:
	if main == null or from == null or not is_instance_valid(from):
		return
	if from.get("hero_id") == null and from.get("slot") == null and from.get("driver") == null:
		return
	var m = main.get("mission")
	var key := str(m.get_instance_id()) if m is Object else "run"
	if str(main.get_meta("dune_shield_tip", "")) == key:
		return
	main.set_meta("dune_shield_tip", key)
	_hint_f = Engine.get_physics_frames()
	_say(TIP, Color("ffe14a"), 1.15)


func _say(txt: String, col: Color, sz: float) -> void:
	var fx = main.get("fx") if main else null
	var at := center() + Vector3(0, size.y * 0.5 + 1.2, 0)
	if fx != null and fx.has_method("text"):
		fx.text(at, txt, col, sz)
	else:
		FoeFx.bark(get_parent(), at, txt)


# ------------------------------------------------------------------ behaviours

## Shield goons: walk in confidently (they never back off, so a bonk is always reachable)
## and plink slow orange balls with a clear wind-up.
func _ai_shield(dt: float) -> void:
	if shielded and not shield_on:
		_down_t -= dt
		_wob = maxf(_wob, 0.3)
		if _down_t <= 0.0:
			_set_shield(true)
			_ping = 1.0
			_sfx("shield_ping", center())
	_face_target()
	var d := _dx()
	var want := 0.0
	if absf(d) > 3.5 and shots_left <= 0:
		want = signf(d) * speed
		if on_floor and (_ledge_ahead() or hit_wall):
			want = 0.0
	if on_floor:
		vel.x = lerpf(vel.x, want, 6.0 * dt)
	_gunner(dt)


## Sand trout: hide under the sand (a moving puff trail), pop up with a wiggle, leap,
## nibble-chase for a bit, then dig back in. Never hidden for long (a lock can't stall).
func _ai_trout(dt: float) -> void:
	match state:
		"idle":
			state = "under"
			st = -float(opts.get("trout_wait", 0.0))
			hidden_box = true
			contact = false
			body.position.y = -0.8
		"under":
			body.position.y = -0.8
			_face_target()
			if on_floor:
				vel.x = lerpf(vel.x, float(facing) * speed * 0.8 if absf(_dx()) > 0.6 else 0.0, 4.0 * dt)
			_trail(dt, 0.14)
			if (st > 0.8 and _tgt and absf(_dx()) < 3.2) or st > 2.6:
				state = "pop"
				st = 0.0
		"pop":
			# telegraph: stop, the sand boils, a pink head peeks out and wiggles
			vel.x = lerpf(vel.x, 0.0, 10.0 * dt)
			body.position.y = lerpf(-0.8, -0.3, minf(1.0, st / 0.6))
			body.rotation.z = sin(t * 40.0) * 0.25
			_trail(dt, 0.06)
			if st > 0.85:
				body.rotation.z = 0.0
				body.position.y = 0.0
				hidden_box = false
				contact = true
				_face_target()
				vel = Vector3(float(facing) * minf(6.0, absf(_dx()) * 1.6 + 1.0), 7.5, 0)
				on_floor = false
				state = "leap"
				st = 0.0
				_sfx("land", global_position, -6.0)
		"leap":
			if on_floor and st > 0.1:
				state = "chase"
				st = 0.0
		"chase":
			_face_target()
			if on_floor:
				var want := float(facing) * speed
				if _ledge_ahead():
					want = 0.0
				vel.x = lerpf(vel.x, want, 6.0 * dt)
				if (hit_wall or randf() < dt * 0.6) and st > 0.4:
					vel.y = 5.0     # little wriggle-hops
			body.rotation.y = sin(t * 18.0) * 0.35
			if st > 3.0:
				state = "dig"
				st = 0.0
		"dig":
			vel.x = lerpf(vel.x, 0.0, 8.0 * dt)
			body.position.y = lerpf(0.0, -0.8, minf(1.0, st / 0.4))
			_trail(dt, 0.08)
			if st > 0.3:
				hidden_box = true
				contact = false
			if st > 0.45:
				state = "under"
				st = 0.0
				_bit = false


## Trout nibbles are kid-fair: each trout bites ONE hero per surfacing, and only one trout
## bite lands anywhere per ~0.75 s, so a swarm can't down a whole squad in one frame.
func _touch() -> void:
	if ai != "trout":
		super._touch()
		return
	if _bit or hidden_box or main == null or not main.has_method("living_players"):
		return
	if Engine.get_physics_frames() - _bite_f < 45:
		return
	var r := bs_box().grow(-0.12)
	for pl in main.living_players():
		if pl is Node and pl.has_method("bs_box") and pl.has_method("bs_hit") and r.intersects(pl.bs_box()):
			if pl.get("invuln") != null and float(pl.invuln) > 0.0:
				continue
			pl.bs_hit(1.0, center(), "touch", self)
			_bit = true
			_bite_f = Engine.get_physics_frames()
			return


func _trail(dt: float, every: float) -> void:
	_puff_t -= dt
	if _puff_t <= 0.0 and _onscreen:
		_puff_t = every
		var fx = main.get("fx") if main else null
		if fx != null and fx.has_method("puff"):
			fx.puff(global_position + Vector3(randf_range(-0.3, 0.3), 0.1, 0.3), Color(0.55, 0.32, 0.16), 2)


## Spice cultists: bounce at you and chant (a shared limiter keeps the screen tidy).
func _ai_cultist(dt: float) -> void:
	_ai_leap(dt)
	_chant_t -= dt
	if _chant_t <= 0.0:
		_chant_t = randf_range(3.5, 6.5)
		var f := Engine.get_physics_frames()
		if _onscreen and f - _chant_f > 75:
			_chant_f = f
			var fx = main.get("fx") if main else null
			if fx != null and fx.has_method("text"):
				fx.text(center() + Vector3(0, 1.6, 0), str(CHANTS[randi() % CHANTS.size()]), Color("7fb8ff"), 0.7)


## Harvester drones: hover and shoot; every few seconds dip to the sand, scoop spice
## (orange puffs, the tank glows), and rise again. No shots while scooping.
func _ai_harvester(dt: float) -> void:
	match state:
		"idle", "hover":
			state = "hover"
			_drone_fly(dt)
			if cd <= 0.0 and _in_range() and not passive and _drone_turn():
				_start_aim()
			elif st > 5.0:
				state = "dip"
				st = 0.0
		"aim":
			# TELEGRAPH: the drone stops, its tank glows, and a blinking aim line marks where
			# the shots WILL go (locked at the start: step out of the line and they miss)
			vel = vel.lerp(Vector3.ZERO, 8.0 * dt)
			_wob = 0.4
			_aim_show(true)
			if st > _aim_time():
				state = "fire"
				st = 0.0
				shots_left = int(spec.get("burst", 2))
				cd = 0.0
		"fire":
			vel = vel.lerp(Vector3.ZERO, 8.0 * dt)
			if cd <= 0.0 and shots_left > 0:
				var from := muzzle()
				shoot((_aim_at - from).normalized(), "e_ball", 0.0, from)
				shots_left -= 1
				cd = 0.22
			if shots_left <= 0:
				_aim_show(false)
				cd = _rate() + 0.6
				state = "hover"
				st = 0.0
		"dip":
			_aim_show(false)
			vel.x = lerpf(vel.x, 0.0, 3.0 * dt)
			var gy := home.y - 2.0
			if not is_nan(_floor_y):
				gy = maxf(gy, _floor_y + 3.2)    # never dips into heroes' heads
			vel.y = lerpf(vel.y, clampf((gy - global_position.y) * 2.5, -5.0, 5.0), 4.0 * dt)
			if st > 0.9:
				state = "scoop"
				st = 0.0
		"scoop":
			vel = vel.lerp(Vector3.ZERO, 6.0 * dt)
			_wob = 0.5
			_puff_t -= dt
			if _puff_t <= 0.0:
				_puff_t = 0.08
				var fx = main.get("fx") if main else null
				if fx != null and fx.has_method("puff"):
					fx.puff(center() + Vector3(randf_range(-0.5, 0.5), -0.6, 0.3), Color("ff8a1e"), 2)
			if st > 1.0:
				state = "hover"
				st = 0.0


func die(from: Node = null, quiet: bool = false) -> void:
	_aim_show(false)
	super.die(from, quiet)


func _aim_time() -> float:
	return 1.0 if _easy() else 0.8


## Only one drone volley may start anywhere per ~1.2 s, so two drones never cross-fire at once.
func _drone_turn() -> bool:
	var f := Engine.get_physics_frames()
	if f - _volley_f < 72:
		return false
	_volley_f = f
	return true


func _start_aim() -> void:
	state = "aim"
	st = 0.0
	_face_target()
	var tp := _tpos()
	_aim_at = Vector3(tp.x, tp.y - 0.2, 0)
	_sfx("enemy_charge", center(), -4.0)


## Hover beside the target (not straight above it: shots come in at a slant you can see).
func _drone_fly(dt: float) -> void:
	_face_target()
	var side := 1.0 if (get_instance_id() % 2) == 0 else -1.0
	var tx := _tpos().x + side * 6.0
	var ty := home.y + sin(t * 1.7) * 0.5
	var to := Vector3(tx, ty, 0) - global_position
	vel.x = lerpf(vel.x, clampf(to.x, -speed, speed), 2.0 * dt)
	vel.y = lerpf(vel.y, clampf(to.y * 1.5, -speed, speed), 2.5 * dt)


## The aim line: a fat blinking red-orange beam from the drone to the locked spot.
func _aim_show(on: bool) -> void:
	if not on:
		if _aim_line:
			_aim_line.visible = false
		return
	if _aim_line == null:
		_aim_line = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = 1.0
		cm.radial_segments = 6
		cm.rings = 1
		_aim_line.mesh = cm
		_aim_mat = StandardMaterial3D.new()
		_aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_aim_mat.no_depth_test = true
		_aim_mat.albedo_color = Color(1.0, 0.25, 0.1, 0.8)
		_aim_line.material_override = _aim_mat
		_aim_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_aim_line)
	var a := muzzle()
	var d := _aim_at - a
	var l := maxf(0.5, d.length())
	_aim_line.visible = true
	# orient the cylinder's +Y along d
	var y := d / l
	var x := y.cross(Vector3.BACK)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	_aim_line.global_transform = Transform3D(Basis(x, y * l, z), a + d * 0.5 + Vector3(0, 0, 0.3))
	var blink := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 30.0))
	_aim_mat.albedo_color = Color(1.0, 0.25 + 0.4 * blink, 0.1, 0.45 + 0.45 * blink)


## Thopter goons: hover with a flappy bob (the wings flap via the base animate).
func _ai_thopter(dt: float) -> void:
	_ai_hover(dt)
	vel.y += sin(t * 5.0) * 1.2 * dt
