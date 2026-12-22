extends Node3D
## ======================================================================= FUNWEAPONS
## BIOSLOP fun weapons (FUNWEAPONS, 2026-12-17; the user's spec is BIOSLOP.md "## Fun weapons").
## Throwaway toys with a few uses each. Picking one up swaps it in for your gun; your gun and
## its ammo stay saved underneath (p.weapon / p.ammo are never touched) and come back the
## moment the uses run out ("BACK TO ...!"). Double-tap △ on foot tosses it early. Each one
## also times out (LIFE / LIFE_RARE s on foot) so nothing sticks around.
##
## bs_main makes ONE of these in _ready (`main.funw`, guarded). It runs only on campaign
## missions (ids 1-9, incl. the M7 finale), never in PILLOW BRAWL / playground / sandbox, and
## never under the bs_test harness unless a test sets `force = true`.
##
## Sources (steady, never a flood: at most MAX_ITEMS unclaimed on screen):
##   - parachute crates every CRATE_EVERY s, aimed at an empty-handed hero on foot (whoever went
##     longest without one); they land on a floor that hero can walk to, on screen (find_land)
##   - level stands: a stand appears ahead every STAND_GAP m of progress (and one per lock
##     arena / boss fight); its toy respawns STAND_RESPAWN s after it's taken
##   - beaten foes: DROP_CHANCE per kill (DROP_CD s apart), only over reachable floor
## Anyone with free hands can grab any of them by touch; riders and heroes already holding
## a fun weapon walk past them (bots skip them too: item.can_take(p)).
##
## PLAYER HOOKUP (bs_player.gd, marked FUNWEAPONS): vars `fun_id` ("" = none) and `fun_uses`;
## `_combat()` calls `main.funw.combat(self)` first while fun_id != "" (true = handled).
## HUD (bs_hud.gd, marked FUNWEAPONS): the weapon box shows badge(id) and "x<uses>".
## BOTS (bs_bot.gd, marked FUNWEAPONS): fetch only items they can take; combat() only lets a
## bot use one when a foe is in reach (or it has sat unused for BOT_IDLE s).
##
## API (tests and other agents):
##   funw.give(p, id)            put fun weapon `id` in hero p's hands now
##   funw.spawn_crate(p = null) -> Node    parachute crate aimed at p (null = pick an empty-handed hero)
##   funw.spawn_drop(id, at) -> Node       a loose item that pops out at `at` (foe drops use this)
##   funw.try_stand() -> bool              place a respawning stand ahead of the lead hero now
##   funw.find_land(p) -> Vector3          a reachable on-screen floor near p (Vector3.INF = none)
##   funw.combat(p) -> bool                (bs_player) handles □ while a fun weapon is in hand
##   funw.active() -> bool, funw.stats (Dictionary), force, spawners, crate_every
##   static data(id), ids(), badge(id) -> [text, Color], build_model(id) -> Node3D
## Hooks emitted via main.emit_hook: "fun_pickup" {player, id, rare}, "fun_use" {player, id,
## left}, "fun_done" {player, id, why}; the pickup also goes through main.on_pickup(p, "fun_<id>").
##
## HOW TO ADD A WEAPON: see BIOSLOP.md "## FUNWEAPONS API".

const W = preload("res://scripts/bs_weapons.gd")
const Toon = preload("res://scripts/toon.gd")
const ITEM_PATH := "res://scripts/bs_fun_item.gd"

const CAMPAIGN := [1, 2, 3, 4, 5, 6, 7, 8, 9]
const LIFE := 30.0              # s a common one lasts in hand (on foot)
const LIFE_RARE := 22.0
const CRATE_EVERY := Vector2(16.0, 23.0)
const CRATE_FIRST := 9.0
const STAND_GAP := 70.0
const STAND_RESPAWN := 18.0
const DROP_CHANCE := 0.07
const DROP_CD := 8.0
const MAX_ITEMS := 3
const RARE_CRATE := 0.12
const RARE_STAND := 0.06
const RARE_DROP := 0.08
const HUD_BAND := 0.2           # top fraction of the screen under the HUD panels
const BOT_IDLE := 6.0
const MAX_MINES := 6
const MAX_DUCKS := 4

## The table. name/short/badge/call are placeholders (WRITING_NEEDED.md).
##   col/col2 colours, uses, cd (s between uses), rare, w (spawn weight), reach (m: bots use
##   it when a foe is this close), call (pickup callout), sfx (pickup sound, bs_sfx id), how.
const WEAPONS := {
	"noodle": {"name": "POOL NOODLE", "short": "NOODLE", "badge": "NDL", "col": Color("ff5ad0"), "col2": Color("fff27a"),
		"uses": 8, "cd": 0.3, "w": 12, "reach": 3.8, "call": "BOINGY BOINGY!", "sfx": "spring_boing",
		"how": "sweep: a huge floppy swing that bonks everything in front and BATS enemy shots back"},
	"rang": {"name": "BOOMER-CHICKEN", "short": "CHICKEN", "badge": "BKK", "col": Color("ffe14a"), "col2": Color("ff5a3a"),
		"uses": 5, "cd": 0.4, "w": 11, "reach": 11.0, "call": "BAWK-A-RANG!", "sfx": "swing_fling",
		"how": "boomerang: flies out through foes and comes back to your hand (hits twice)"},
	"ball": {"name": "MEGA BOUNCY BALL", "short": "BOUNCY", "badge": "BNC", "col": Color("4fd8ff"), "col2": Color("ff4f9a"),
		"uses": 4, "cd": 0.5, "w": 11, "reach": 12.0, "call": "BOING BOING BOING!", "sfx": "spring_super",
		"how": "bounce: a big ball that ricochets off floors and walls, bonking foes as it goes"},
	"plunger": {"name": "PLUNGER YANKER", "short": "PLUNGER", "badge": "YNK", "col": Color("ff4040"), "col2": Color("c98a4a"),
		"uses": 5, "cd": 0.5, "w": 10, "reach": 12.0, "call": "COME HERE, YOU!", "sfx": "sling_twang",
		"how": "pull: sticks to a foe and yanks it right over to you (big foes just get bonked)"},
	"bubble": {"name": "BUBBLE TRAPPER", "short": "BUBBLES", "badge": "BUB", "col": Color("8ae6ff"), "col2": Color("ff9ad8"),
		"uses": 4, "cd": 0.5, "w": 10, "reach": 10.0, "call": "BLUB BLUB!", "sfx": "goo_squelch",
		"how": "trap: a floaty bubble that traps a foe (no shooting, no touching) and pops it"},
	"whoopee": {"name": "WHOOPEE MINES", "short": "WHOOPEE", "badge": "PFT", "col": Color("ff7ab0"), "col2": Color("a8306a"),
		"uses": 3, "cd": 0.45, "w": 10, "reach": 7.0, "call": "PRANK TIME!", "sfx": "goo_squelch",
		"how": "plant: drop cushions on the floor; a foe stepping near sets off a goo blast"},
	"hammer": {"name": "SQUEAKY HAMMER", "short": "HAMMER", "badge": "SQK", "col": Color("ff5a5a"), "col2": Color("ffd23f"),
		"uses": 4, "cd": 0.45, "w": 10, "reach": 4.5, "call": "SQUEAK SQUEAK!", "sfx": "mush_bonk",
		"how": "slam: hop up and smash down; a shockwave bonks everything on the floor near you"},
	"cannon": {"name": "PARTY CANNON", "short": "PARTY", "badge": "PTY", "col": Color("b07aff"), "col2": Color("5ed46a"),
		"uses": 5, "cd": 0.5, "w": 11, "reach": 6.5, "call": "IT'S A PARTY!", "sfx": "horn_start",
		"how": "blast: a short confetti cone that shoves foes and eats shots; the kick pushes you back (aim down to rocket-jump)"},
	"duck": {"name": "DUCKY TURRET", "short": "DUCKY", "badge": "DUK", "col": Color("ffd84a"), "col2": Color("ff8a2a"),
		"uses": 3, "cd": 0.6, "w": 9, "reach": 14.0, "call": "QUACK SQUAD!", "sfx": "hat_pop",
		"how": "plant: set down a rubber duck that shoots the nearest foe for 8 s"},
	"gumball": {"name": "GUMBALL GATLING", "short": "GUMBALL", "badge": "GUM", "col": Color("ff4f7a"), "col2": Color("5af0ff"),
		"uses": 5, "cd": 0.38, "w": 11, "reach": 12.0, "call": "SWEET TOOTH!", "sfx": "spring_boing",
		"how": "spread: blasts a 5-ball rainbow fan of bouncy gumballs across the arena"},
	"anvil": {"name": "SKY ANVIL", "short": "ANVIL", "badge": "ANV", "col": Color("6a7088"), "col2": Color("ffd23f"),
		"uses": 4, "cd": 0.55, "w": 10, "reach": 14.0, "call": "WATCH OUT BELOW!", "sfx": "boom_m",
		"how": "drop: summons a 16-ton cartoon anvil over the nearest foe ahead for a giant ground slam"},
	# ---- rare and overpowered
	"disco": {"name": "DISCO DOOM BALL", "short": "DISCO", "badge": "DSC", "col": Color("dff0ff"), "col2": Color("ff4fd8"),
		"uses": 2, "cd": 0.8, "rare": true, "w": 4, "reach": 30.0, "call": "BOOGIE TIME!", "sfx": "unlock_fanfare",
		"how": "summon: a disco ball floats over you for 5 s, zapping every foe on screen"},
	"nado": {"name": "SLOPNADO", "short": "SLOPNADO", "badge": "NDO", "col": Color("7dff4f"), "col2": Color("2a9a3a"),
		"uses": 2, "cd": 1.0, "rare": true, "w": 4, "reach": 14.0, "call": "WHOOOOOSH!", "sfx": "spice_blow",
		"how": "sweep: a slop tornado rolls along the floor, sucking in small foes and shots"},
	"beam": {"name": "RAINBOW MEGA-BEAM", "short": "MEGA-BEAM", "badge": "MEGA", "col": Color("ff4fb0"), "col2": Color("5af0ff"),
		"uses": 3, "cd": 0.3, "rare": true, "w": 4, "reach": 30.0, "call": "ALL THE COLOURS!", "sfx": "unlock_fanfare",
		"how": "beam: a fat beam through everything on screen for 1.3 s; steer it with the stick"},
}

var main: Node = null
var force := false              # tests: run even under the bs_test harness / on mission 0
var spawners := true            # crates / stands / foe drops (tests switch them off)
var auto_on := true             # false under the bs_test harness (set in setup)
var crate_every := CRATE_EVERY
var drop_chance := DROP_CHANCE
var stats := {}
var _st := {}                   # hero -> state Dictionary (see give)
var _ents: Array = []           # live projectiles / plants (Dictionaries, "k" = kind)
var _stands: Array = []
var _since := {}                # hero -> seconds with empty hands (crate targeting)
var _crate_t := CRATE_FIRST
var _drop_cd := 0.0
var _next_stand_x := -INF
var _stand_try := 0.0
var _lock_stood := false
var _rng := RandomNumberGenerator.new()
var _item_scr: Script = null
var _sfx_t := {}
var _t := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


# ===================================================================== data

static func data(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["noodle"])


static func ids() -> Array:
	return WEAPONS.keys()


static func is_fun(id: String) -> bool:
	return WEAPONS.has(id)


## [badge text, colour] for the HUD's weapon box
static func badge(id: String) -> Array:
	var w: Dictionary = data(id)
	return [String(w["badge"]), w["col"]]


## Transform for a Y-axis mesh spanning a -> b (len_scale stretches a unit-height mesh).
static func seg_xform(a: Vector3, b: Vector3, len_scale: float = 1.0) -> Transform3D:
	var d := b - a
	var l := d.length()
	var y := d / l if l > 0.0001 else Vector3.UP
	var ref := Vector3(0, 0, 1) if absf(y.z) < 0.9 else Vector3(1, 0, 0)
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x, y * len_scale, z), (a + b) * 0.5)


# ===================================================================== setup / flow

func _ready() -> void:
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 50   # after heroes and foes (traps and the beam win the frame)
	_ray.collision_mask = 1
	reset_stats()
	var m := get_parent()
	if m != null and m.is_in_group("bs_main"):
		setup(m)


func setup(m: Node) -> void:
	if main == m:
		return
	main = m
	var tp: Node = main.get_parent()
	auto_on = not (tp != null and tp.is_in_group("bs_test") and tp.has_method("ok"))
	if main.has_signal("mission_started"):
		main.mission_started.connect(_on_mission_started)
	if main.has_signal("hook"):
		main.hook.connect(_on_hook)


func reset_stats() -> void:
	stats = {"crates": 0, "stands": 0, "drops": 0, "given": 0, "used": 0, "swapbacks": 0,
		"landed": 0, "landed_bad": 0, "lost": 0, "tossed": 0, "timeouts": 0}


func active() -> bool:
	if main == null or not is_instance_valid(main) or main.mission == null:
		return false
	if str(main.state) != "playing" or bool(main.get("brawl")):
		return false
	if force:
		return true
	return auto_on and str(main.get("custom_script")) == "" and CAMPAIGN.has(int(main.mission_idx))


func _on_mission_started(_idx = 0) -> void:
	clear_all()
	_crate_t = CRATE_FIRST
	_drop_cd = 4.0
	_next_stand_x = -INF
	_lock_stood = false
	_since.clear()


## Everything back to normal: heroes get their guns, plants and items vanish.
func clear_all() -> void:
	for p in _st.keys():
		_strip(p)
	_st.clear()
	for e in _ents:
		_end(e, false)
	_ents.clear()
	for s in _stands:
		if is_instance_valid(s["node"]):
			(s["node"] as Node).queue_free()
	_stands.clear()
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("bs_fun_item"):
			if is_instance_valid(n):
				n.taken = true
				n.queue_free()


func _on_hook(nm: String, d: Dictionary) -> void:
	match nm:
		"down":
			var p = d.get("player")
			if p != null and is_instance_valid(p) and _st.has(p):
				_strip(p)   # down = it's gone (the gun underneath goes back to the Pea Shooter as usual)
		"kill":
			_maybe_drop(d)
		"mission_clear":
			if main != null and main.has_meta("bs_test") and stats.get("given", 0) > 0:
				print("[FUNWEAPONS] m%d %s" % [int(main.mission_idx), str(stats)])


# ===================================================================== frame

func _physics_process(delta: float) -> void:
	if main == null or not is_instance_valid(main) or bool(main.get("paused")):
		return
	_t += delta
	for k in _sfx_t.keys():
		_sfx_t[k] = float(_sfx_t[k]) - delta
	_tick_heroes(delta)
	_tick_ents(delta)
	if active() and spawners:
		_tick_spawners(delta)
	elif main.mission == null:
		_stands.clear()


func _tick_heroes(delta: float) -> void:
	for p in main.players:
		if is_instance_valid(p) and str(p.get("fun_id")) == "" and bool(p.alive):
			_since[p] = float(_since.get(p, 30.0)) + delta
	for p in _st.keys():
		if not is_instance_valid(p):
			_st.erase(p)
			continue
		var s: Dictionary = _st[p]
		if not bool(p.alive) or str(p.fun_id) != String(s["id"]):
			_strip(p)
			continue
		s["cd"] = float(s["cd"]) - delta
		var riding: bool = p.in_vehicle != null
		if not riding:
			s["life"] = float(s["life"]) - delta
			s["idle"] = float(s["idle"]) + delta
			# double-tap △ on foot: toss it early
			var ip: Dictionary = p.inp if p.inp is Dictionary else {}
			if bool(ip.get("act_p", false)):
				if float(s["tap"]) > 0.0 and not _busy(s):
					stats["tossed"] = int(stats["tossed"]) + 1
					_swap_back(p, "TOSSED IT!")
					continue
				s["tap"] = 0.4
		s["tap"] = maxf(0.0, float(s["tap"]) - delta)
		if int(s["slam"]) > 0:
			_slam_step(p, s, delta)
		if float(s["beam"]) > 0.0:
			_beam_step(p, s, delta)
		if not _busy(s):
			if int(s["uses"]) <= 0:
				_swap_back(p, "")
				continue
			if float(s["life"]) <= 0.0:
				stats["timeouts"] = int(stats["timeouts"]) + 1
				_swap_back(p, "TIME'S UP!")
				continue
		_pose_prop(p, s, delta)


func _busy(s: Dictionary) -> bool:
	return int(s["slam"]) > 0 or float(s["beam"]) > 0.0 or int(s["out"]) > 0


# ===================================================================== hero side

## Put fun weapon `id` in p's hands (replaces one already held). `from` = the item (or null).
func give(p: Node, id: String, _from: Node = null) -> void:
	if p == null or not is_instance_valid(p) or not WEAPONS.has(id):
		return
	if _st.has(p):
		_strip(p)
	var w: Dictionary = data(id)
	var rare: bool = bool(w.get("rare", false))
	var s := {"id": id, "uses": int(w["uses"]), "cd": 0.2, "life": LIFE_RARE if rare else LIFE, "idle": 0.0,
		"tap": 0.0, "slam": 0, "slam_t": 0.0, "beam": 0.0, "beam_hit": {}, "beam_node": null, "beam_mat": null,
		"anim": 0.0, "out": 0, "prop": null, "label": null, "segs": []}
	_st[p] = s
	p.fun_id = id
	p.fun_uses = int(s["uses"])
	_since[p] = 0.0
	_attach(p, s)
	stats["given"] = int(stats["given"]) + 1
	var head: Vector3 = (p as Node3D).global_position + Vector3(0, 2.6, 0)
	if main.fx != null:
		main.fx.text(head + Vector3(0, 0.5, 0), String(w["name"]) + "!", (w["col"] as Color).lerp(Color.WHITE, 0.25), 1.35)
		main.fx.text(head + Vector3(0, -0.4, 0), String(w["call"]), Color.WHITE, 0.95)
		main.fx.confetti(head, 14 if not rare else 30)
	_play(String(w["sfx"]), head)
	_play("pickup", head)
	if rare:
		_play("oneup", head)
		if main.hud != null and main.hud.has_method("flash"):
			main.hud.flash(String(w["name"]) + "!!", w["col"])
		main.shake(0.3)
	main.add_score(int(p.slot), 100, null)
	if main.has_method("on_pickup"):
		main.on_pickup(p, "fun_" + id)
	main.emit_hook("fun_pickup", {"player": p, "id": id, "rare": rare})


## (bs_player._combat) a fun weapon in hand takes over □. True = handled (no gun, no bonk).
func combat(p: Node) -> bool:
	if not _st.has(p) or str(p.get("fun_id")) == "":
		return false
	var s: Dictionary = _st[p]
	if _busy(s) or int(s["uses"]) <= 0:
		return true
	var w: Dictionary = data(String(s["id"]))
	var ip: Dictionary = p.inp if p.inp is Dictionary else {}
	if not bool(ip.get("fire_p", false)) or float(s["cd"]) > 0.0:
		return true
	if _is_bot(p) and not _bot_ok(p, s, w):
		return true
	if not _use(p, s):
		return true
	s["uses"] = int(s["uses"]) - 1
	p.fun_uses = int(s["uses"])
	s["cd"] = float(w["cd"])
	s["idle"] = 0.0
	stats["used"] = int(stats["used"]) + 1
	if p.get("shots") != null:
		p.shots += 1
	p.set("_shoot_t", 0.25)
	main.emit_hook("fun_use", {"player": p, "id": s["id"], "left": s["uses"]})
	return true


func _is_bot(p: Node) -> bool:
	var b := p.get_node_or_null("Bot")
	return b != null and bool(b.get("enabled"))


## Bots use a fun weapon only when a foe is in reach (or it has gone unused for BOT_IDLE s).
func _bot_ok(p: Node, s: Dictionary, w: Dictionary) -> bool:
	if float(s["idle"]) > BOT_IDLE:
		return true
	var reach: float = float(w["reach"])
	var pc := (p as Node3D).global_position + Vector3(0, 1.0, 0)
	var r: Rect2 = main.screen_rect()
	for n in _targets():
		if int(n.get("team")) != 1:
			continue
		var c := _center(n)
		if not r.has_point(Vector2(c.x, c.y)):
			continue
		var d := c - pc
		if d.length() <= reach and (reach > 12.0 or signf(d.x) == float(p.facing) or absf(d.x) < 1.2):
			return true
	return false


## who may take items right now (P1 IS THE QUARTERMASTER dare: only P1)
func may_take(p: Node) -> bool:
	var dt := main.get_node_or_null("BsDares") if main != null else null
	if dt != null and str(dt.get("status")) == "live" and dt.get("dare") is Dictionary:
		if str((dt.dare as Dictionary).get("kind", "")) == "one_picker" and int(p.slot) != 0:
			return false
	return true


## PEA SHOOTERS ONLY (dare or the Purist mutator): no new fun weapons.
func _peas_only() -> bool:
	var dt := main.get_node_or_null("BsDares")
	if dt != null and str(dt.get("status")) == "live" and dt.get("dare") is Dictionary and str((dt.dare as Dictionary).get("kind", "")) == "peas":
		return true
	var mu := main.get_node_or_null("BsMutators")
	return mu != null and mu.has_method("is_on") and bool(mu.is_on("pea"))


func _swap_back(p: Node, why: String) -> void:
	var s: Dictionary = _st.get(p, {})
	var id := String(s.get("id", ""))
	stats["swapbacks"] = int(stats["swapbacks"]) + 1
	var gun := String(W.get_w(str(p.weapon))["name"]).to_upper()
	var at: Vector3 = (p as Node3D).global_position + Vector3(0, 2.7, 0)
	if main.fx != null:
		var col: Color = (p.color as Color).lightened(0.35)
		main.fx.text(at, (why + " " if why != "" else "") + "BACK TO " + gun + "!", col, 1.05)
		main.fx.confetti(p.muzzle_pos(), 10)
		main.fx.puff(p.muzzle_pos(), Color(1, 1, 1), 6)
	_play("hat_pop", at)
	_strip(p)
	p.set("_fire_cd", 0.25)
	main.emit_hook("fun_done", {"player": p, "id": id, "why": why})


func _strip(p: Node) -> void:
	var s: Dictionary = _st.get(p, {})
	for k in ["prop", "label", "beam_node"]:
		var n = s.get(k)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_st.erase(p)
	if is_instance_valid(p):
		p.fun_id = ""
		p.fun_uses = 0


func _attach(p: Node, s: Dictionary) -> void:
	var id := String(s["id"])
	var prop := build_model(id)
	prop.name = "FunProp"
	p.add_child(prop)
	s["prop"] = prop
	if id == "noodle":
		var segs: Array = []
		var n: Node = prop.get_node_or_null("s0")
		while n != null:
			segs.append(n)
			n = n.get_node_or_null("s%d" % segs.size())
		s["segs"] = segs
	var w: Dictionary = data(id)
	var l := Label3D.new()
	l.name = "FunCount"
	l.font_size = 46
	l.pixel_size = 0.01
	l.outline_size = 16
	l.modulate = (w["col"] as Color).lerp(Color.WHITE, 0.3)
	l.outline_modulate = Toon.INK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 6
	l.outline_render_priority = 5
	l.position = Vector3(0, 2.6, 0)
	p.add_child(l)
	s["label"] = l


func _aim(p: Node) -> Vector2:
	var a: Vector2 = p.aim
	if a.length() < 0.1:
		a = Vector2(float(p.facing), 0)
	return a.normalized()


func _pose_prop(p: Node, s: Dictionary, delta: float) -> void:
	var prop: Node3D = s["prop"]
	var lab: Label3D = s["label"]
	if prop == null or not is_instance_valid(prop):
		return
	var riding: bool = p.in_vehicle != null
	var a := _aim(p)
	var id := String(s["id"])
	prop.visible = not riding and int(s["out"]) == 0
	var base_y := 0.68 if bool(p.crouching) else 1.12
	prop.position = Vector3(a.x * 0.35, base_y + a.y * 0.35, 0.5)
	var ang := a.angle()
	var flip := a.x < -0.01 or (absf(a.x) <= 0.01 and int(p.facing) < 0)
	var sgn := -1.0 if flip else 1.0
	if float(s["anim"]) > 0.0:
		s["anim"] = maxf(0.0, float(s["anim"]) - delta)
		var k := 1.0 - float(s["anim"]) / 0.22
		ang += deg_to_rad(lerpf(80.0, -70.0, k)) * sgn
	if id == "hammer" and int(s["slam"]) > 0:
		ang = deg_to_rad(95.0) if not flip else deg_to_rad(85.0)   # held overhead, then down on landing
	prop.rotation = Vector3(0, 0, ang)
	prop.scale = Vector3(1, -1 if flip else 1, 1)
	var segs: Array = s["segs"]
	for i in segs.size():
		if i == 0 or not is_instance_valid(segs[i]):
			continue
		var droop := -0.09 + sin(_t * 7.0 + i * 0.8) * 0.07
		if float(s["anim"]) > 0.0:
			droop += 0.22   # the tip lags behind the swing
		(segs[i] as Node3D).rotation.z = droop
	if lab != null and is_instance_valid(lab):
		var w: Dictionary = data(id)
		lab.visible = not riding
		lab.text = "%s x%d" % [String(w["short"]), int(s["uses"])]
		var tg = p.get("tag")
		if tg is Label3D and (tg as Label3D).visible:
			var tp: Vector3 = (tg as Label3D).position
			lab.position = tp + (Vector3(0, 0.85, 0) if tp.y > 0.0 else Vector3(0, -0.85, 0))
		else:
			lab.position = Vector3(0, 2.6, 0)
		if float(s["life"]) < 4.0:
			lab.modulate.a = 1.0 if fmod(_t, 0.4) < 0.25 else 0.35
		else:
			lab.modulate.a = 1.0


# ===================================================================== using them

func _use(p: Node, s: Dictionary) -> bool:
	var id := String(s["id"])
	match id:
		"noodle":
			return _use_noodle(p, s)
		"rang":
			return _use_rang(p, s)
		"ball":
			return _use_ball(p)
		"plunger":
			return _use_plunger(p, s)
		"bubble":
			return _use_bubble(p)
		"whoopee":
			return _use_mine(p)
		"hammer":
			return _use_hammer(p, s)
		"cannon":
			return _use_cannon(p)
		"duck":
			return _use_duck(p)
		"gumball":
			return _use_gumball(p)
		"anvil":
			return _use_anvil(p)
		"disco":
			return _use_disco(p)
		"nado":
			return _use_nado(p)
		"beam":
			return _use_beam(p, s)
	return false


func _use_noodle(p: Node, s: Dictionary) -> bool:
	var a := _aim(p)
	var hand: Vector3 = p.muzzle_pos()
	var c := hand + Vector3(a.x, a.y, 0) * 1.7
	var rect := Rect2(c.x - 2.1, c.y - 1.8, 4.2, 3.6)
	var hit := _hit_rect(p, rect, 2.5, "fun_noodle")
	for n in hit:
		if _small(n):
			_shove(n, Vector3(a.x * 1.5, maxf(a.y, 0.0) * 1.5 + 0.3, 0))
	var nb := _reflect(rect.grow(0.4), p, a)
	s["anim"] = 0.22
	_play("spring_boing", c)
	if (not hit.is_empty() or nb > 0) and main.fx != null:
		main.fx.text(c + Vector3(0, 1.0, 0), "BOING!" if nb == 0 else "RETURN TO SENDER!", Color("fff27a"), 1.0)
		main.shake(0.15)
	return true


func _use_rang(p: Node, s: Dictionary) -> bool:
	if int(s["out"]) > 0:
		return false
	var a := _aim(p)
	var hand: Vector3 = p.muzzle_pos()
	var node := _holder(build_model("rang"), 0.6)
	s["out"] = 1
	_add({"k": "rang", "o": p, "p": hand, "v": Vector3(a.x, a.y, 0) * 17.0, "t": 0.0, "back": false, "hit": {}, "node": node})
	_play("swing_fling", hand)
	return true


func _use_ball(p: Node) -> bool:
	var a := _aim(p)
	var hand: Vector3 = p.muzzle_pos()
	var node := _holder(build_model("ball"), 0.5)
	node.scale = Vector3.ONE * 1.25
	_add({"k": "ball", "o": p, "p": hand + Vector3(a.x, a.y, 0) * 0.4, "v": Vector3(a.x * 13.0, a.y * 12.0 + 5.0, 0), "t": 0.0, "n": 0, "cool": {}, "node": node})
	_play("spring_super", hand)
	return true


func _use_plunger(p: Node, s: Dictionary) -> bool:
	if int(s["out"]) > 0:
		return false
	var a := _aim(p)
	var hand: Vector3 = p.muzzle_pos()
	var head := Node3D.new()
	var cup := Toon.cyl(head, 0.3, 0.09, 0.3, Color("ff4040"), Vector3(0, 0, 0), Vector3(0, 0, -90))
	cup.material_override = Toon.mat(Color("ff4040"), true, 0.3)
	Toon.cyl(head, 0.05, 0.05, 0.5, Color("c98a4a"), Vector3(-0.35, 0, 0), Vector3(0, 0, 90), true, 6)
	_mission().add_child(head)
	var rope := MeshInstance3D.new()
	rope.mesh = Toon.cyl_mesh(0.035, 0.035, 1.0, 5)
	rope.material_override = Toon.mat(Color("f4e6c8"), false)
	_mission().add_child(rope)
	s["out"] = 1
	_add({"k": "plunger", "o": p, "p": hand, "v": Vector3(a.x, a.y, 0) * 26.0, "t": 0.0, "t2": 0.0, "st": "out", "foe": null, "node": head, "rope": rope})
	_play("sling_twang", hand)
	return true


func _use_bubble(p: Node) -> bool:
	var a := _aim(p)
	var hand: Vector3 = p.muzzle_pos()
	var node := Node3D.new()
	var b := MeshInstance3D.new()
	b.mesh = Toon.sphere_mesh(1.0, -1.0, 16, 8)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.6, 0.92, 1.0, 0.33)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.emission_enabled = true
	bm.emission = Color(0.55, 0.85, 1.0)
	bm.emission_energy_multiplier = 0.35
	bm.rim_enabled = true
	bm.rim = 1.0
	b.material_override = bm
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(b)
	var hl := Toon.ball(node, 0.18, Color.WHITE, Vector3(-0.4, 0.45, 0.6), Vector3.ONE, false)
	hl.material_override = Toon.mat(Color.WHITE, false, 1.0)
	node.scale = Vector3.ONE * 0.6
	_mission().add_child(node)
	_add({"k": "bubble", "o": p, "p": hand + Vector3(a.x, a.y, 0) * 0.8, "v": Vector3(a.x, a.y, 0) * 6.5, "t": 0.0, "foe": null, "trap": 0.0, "r": 0.6, "node": node})
	_play("goo_squelch", hand)
	return true


func _use_mine(p: Node) -> bool:
	var n := 0
	for e in _ents:
		if String(e["k"]) == "mine":
			n += 1
	if n >= MAX_MINES:
		for e in _ents:
			if String(e["k"]) == "mine":
				e["life"] = 0.0
				break
	var f := float(p.facing)
	var node := _holder(build_model("whoopee"), 0.45)
	node.scale = Vector3.ONE * 1.3
	var at: Vector3 = (p as Node3D).global_position + Vector3(f * 0.7, 0.7, 0)
	_add({"k": "mine", "o": p, "p": at, "v": Vector3(f * 3.5, 4.0, 0), "landed": false, "arm": 0.45, "life": 20.0, "trig": -1.0, "ft": 0.0, "node": node})
	_play("goo_squelch", at)
	return true


func _use_hammer(p: Node, s: Dictionary) -> bool:
	if p.get("held_by") != null or p.in_vehicle != null:
		return false
	if bool(p.on_ground):
		p.launch(Vector3(float(p.facing) * 2.0, 12.5, 0))
		s["slam"] = 1
	else:
		p.velocity = Vector3(p.velocity.x * 0.3, -22.0, 0)
		s["slam"] = 2
	s["slam_t"] = 0.0
	_play("jump", (p as Node3D).global_position)
	return true


func _slam_step(p: Node, s: Dictionary, delta: float) -> void:
	s["slam_t"] = float(s["slam_t"]) + delta
	if p.get("held_by") != null or p.in_vehicle != null or float(s["slam_t"]) > 2.2:
		s["slam"] = 0
		return
	if int(s["slam"]) == 1:
		if p.velocity.y <= 0.0 or float(s["slam_t"]) > 0.7:
			s["slam"] = 2
		return
	p.velocity.y = minf(p.velocity.y, -22.0)
	p.velocity.x *= 0.9
	if bool(p.on_ground) and float(s["slam_t"]) > 0.05:
		s["slam"] = 0
		_quake(p)
		p.velocity.y = 6.0


func _quake(p: Node) -> void:
	var at: Vector3 = (p as Node3D).global_position
	var rect := Rect2(at.x - 4.3, at.y - 0.5, 8.6, 2.8)
	var hit := _hit_rect(p, rect, 5.0, "fun_hammer")
	for n in hit:
		if _small(n):
			_shove(n, Vector3(signf(_center(n).x - at.x) * 1.2, 1.0, 0))
	if main.fx != null:
		for dx in [-3.0, -1.5, 1.5, 3.0]:
			main.fx.puff(at + Vector3(dx, 0.1, 0.4), Color(1, 0.95, 0.8), 4)
		main.fx.confetti(at + Vector3(0, 0.5, 0), 12)
		main.fx.text(at + Vector3(0, 2.2, 0), "SQUEAK!", Color("ffd23f"), 1.2)
	main.shake(0.5)
	_play("mush_bonk", at)
	_play("boom_s", at)


func _use_cannon(p: Node) -> bool:
	var a := _aim(p)
	var a3 := Vector3(a.x, a.y, 0)
	var hand: Vector3 = p.muzzle_pos()
	var reach := 6.8
	var cosmax := cos(deg_to_rad(34.0))
	for n in _targets():
		var d := _center(n) - hand
		var l := d.length()
		if l <= reach and (l < 1.3 or d.normalized().dot(a3) >= cosmax):
			if _hit(p, n, 3.0, "fun_cannon", _center(n)) and _small(n):
				_shove(n, a3 * 1.8)
	_eat(func(q: Vector3) -> bool:
		var d2 := q - hand
		return d2.length() <= reach and d2.normalized().dot(a3) >= cosmax)
	if p.get("held_by") == null and p.in_vehicle == null:
		if a.y < -0.5:
			# aimed down: a confetti rocket-jump, once per airtime (QA8 S-1: chained blasts in
			# lowgrav carried a hero 37 m up and dropped friends off the bottom of the screen)
			if p.on_ground or not bool(p.get("fun_rj_used")):
				p.velocity.y = maxf(p.velocity.y, 13.0)
				if not p.on_ground:
					p.set("fun_rj_used", true)
		else:
			p.velocity.x -= a.x * 9.0
			p.velocity.y -= a.y * 4.0
	if main.fx != null:
		main.fx.muzzle(hand, a3, data("cannon")["col"])
		main.fx.confetti(hand + a3 * 2.0, 14)
		main.fx.confetti(hand + a3 * 4.2, 14)
		main.fx.text(hand + a3 * 3.0 + Vector3(0, 1.2, 0), "PARTY!", Color("b07aff").lerp(Color.WHITE, 0.3), 1.0)
	main.shake(0.22)
	_play("boom_s", hand)
	return true


func _use_duck(p: Node) -> bool:
	var n := 0
	for e in _ents:
		if String(e["k"]) == "duck":
			n += 1
	if n >= MAX_DUCKS:
		for e in _ents:
			if String(e["k"]) == "duck":
				e["life"] = 0.0
				break
	var f := float(p.facing)
	var node := _holder(build_model("duck"), 0.35)
	node.scale = Vector3.ONE * 1.5
	var at: Vector3 = (p as Node3D).global_position + Vector3(f * 0.8, 0.8, 0)
	_add({"k": "duck", "o": p, "p": at, "v": Vector3(f * 3.0, 3.5, 0), "landed": false, "life": 8.0, "shoot": 0.4, "ft": 0.0, "face": f, "node": node})
	_play("hat_pop", at)
	return true


func _use_gumball(p: Node) -> bool:
	var a := _aim(p)
	var base := a.angle()
	var hand: Vector3 = p.muzzle_pos()
	var cols := [Color("ff4f7a"), Color("ffd23f"), Color("5ed46a"), Color("4fd8ff"), Color("c870ff")]
	for i in 5:
		var ang := base + deg_to_rad((float(i) - 2.0) * 7.5)
		var d2 := Vector2(cos(ang), sin(ang))
		var nd := Node3D.new()
		_mx(nd, Toon.sphere_mesh(0.24, -1.0, 12, 6), cols[i], Vector3.ZERO, Vector3.ZERO, 0.5)
		_mx(nd, Toon.sphere_mesh(0.07, -1.0, 6, 3), Color.WHITE, Vector3(-0.08, 0.1, 0.18), Vector3.ZERO, 1.0, false)
		_mission().add_child(nd)
		_add({"k": "ball", "o": p, "p": hand + Vector3(d2.x, d2.y, 0) * 0.35, "v": Vector3(d2.x * 16.0, d2.y * 14.0 + 2.8, 0),
			"t": 0.0, "n": 0, "cool": {}, "node": nd, "r": 0.44, "dmg": 2.0, "max_b": 6, "kind": "fun_gumball"})
	if main.fx != null:
		main.fx.muzzle(hand, Vector3(a.x, a.y, 0), Color("ff4f7a"))
	_play("spring_boing", hand)
	return true


func _use_anvil(p: Node) -> bool:
	var pp: Vector3 = (p as Node3D).global_position
	var f := float(p.facing)
	var tx := pp.x + f * 5.5
	var ty := pp.y
	var best_d := 14.5
	for n in _targets():
		var c := _center(n)
		var dx := (c.x - pp.x) * f
		if dx > 0.3 and dx < best_d and absf(c.y - pp.y) < 8.0:
			best_d = dx
			tx = c.x
			ty = (n.bs_box() as Rect2).position.y
	var nd := Node3D.new()
	var body_c := Color("4e556b")
	var hi_c := Color("8b94ad")
	_mx(nd, Toon.box_mesh(Vector3(1.5, 0.34, 0.9)), body_c, Vector3(0, -0.35, 0), Vector3.ZERO, 0.15)
	_mx(nd, Toon.box_mesh(Vector3(0.95, 0.42, 0.72)), body_c, Vector3(0, 0.0, 0), Vector3.ZERO, 0.15)
	_mx(nd, Toon.box_mesh(Vector3(1.75, 0.36, 0.96)), hi_c, Vector3(0, 0.36, 0), Vector3.ZERO, 0.22)
	_mx(nd, Toon.cyl_mesh(0.06, 0.24, 0.75, 10), hi_c, Vector3(1.12, 0.36, 0), Vector3(0, 0, -90), 0.2)
	var lbl := Label3D.new()
	lbl.text = "16T"
	lbl.font_size = 54
	lbl.outline_size = 14
	lbl.pixel_size = 0.0085
	lbl.modulate = Color("ffd23f")
	lbl.outline_modulate = Toon.INK
	lbl.position = Vector3(0, 0.34, 0.52)
	nd.add_child(lbl)
	_mission().add_child(nd)
	var start_at := Vector3(tx, ty + 8.5, 0)
	_add({"k": "anvil", "o": p, "p": start_at, "vy": 0.0, "wait": 0.12, "floor_y": ty, "hit": {}, "node": nd})
	_play("swing_fling", start_at)
	return true


func _use_disco(p: Node) -> bool:
	var node := _holder(build_model("disco"), 0.5)
	node.scale = Vector3.ONE * 1.8
	var at: Vector3 = (p as Node3D).global_position + Vector3(0, 3.4, 0)
	_add({"k": "disco", "o": p, "p": at, "life": 5.0, "shoot": 0.15, "node": node})
	if main.fx != null:
		main.fx.text(at + Vector3(0, 1.2, 0), "BOOGIE!", Color("ff4fd8"), 1.2)
	_play("unlock_fanfare", at)
	return true


func _use_nado(p: Node) -> bool:
	var f := float(p.facing)
	var node := Node3D.new()
	var green := Color("7dff4f")
	for i in 5:
		var ring := MeshInstance3D.new()
		ring.mesh = Toon.cyl_mesh(0.55 + 0.38 * (i + 1), 0.4 + 0.38 * i, 0.95, 14)
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(green.r, green.g, green.b, 0.55) if i % 2 == 0 else Color(0.3, 0.75, 0.25, 0.6)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.emission_enabled = true
		rm.emission = green
		rm.emission_energy_multiplier = 0.5
		rm.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring.material_override = rm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0, 0.48 + 0.92 * i, 0)
		ring.name = "r%d" % i
		node.add_child(ring)
	for j in 6:
		var blob := Toon.ball(node, 0.18, Color("4a8a2a") if j % 2 == 0 else Color("c9a86a"), Vector3(cos(j * 1.1) * 1.3, 0.8 + j * 0.65, sin(j * 1.1) * 1.3))
		blob.name = "d%d" % j
	_mission().add_child(node)
	var at: Vector3 = (p as Node3D).global_position + Vector3(f * 1.6, 0, 0)
	var key := "funnado%d" % _rng.randi()
	if main.sfx != null and main.sfx.has_method("start_loop"):
		main.sfx.start_loop("wind_loop", key, -2.0, node, at)
	_add({"k": "nado", "o": p, "p": at, "dir": f, "life": 4.8, "tick": 0.0, "node": node, "key": key})
	if main.fx != null:
		main.fx.text(at + Vector3(0, 3.5, 0), "SLOPNADO!", green, 1.3)
	_play("spice_blow", at)
	main.shake(0.3)
	return true


func _use_beam(p: Node, s: Dictionary) -> bool:
	if p.in_vehicle != null:
		return false
	s["beam"] = 1.3
	s["beam_hit"] = {}
	var holder := Node3D.new()
	var outer := MeshInstance3D.new()
	outer.mesh = Toon.cyl_mesh(0.62, 0.62, 1.0, 14)
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.albedo_color = Color(1, 0.3, 0.7, 0.6)
	om.cull_mode = BaseMaterial3D.CULL_DISABLED
	outer.material_override = om
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(outer)
	var inner := MeshInstance3D.new()
	inner.mesh = Toon.cyl_mesh(0.26, 0.26, 1.0, 10)
	inner.material_override = Toon.flat(Color(1, 1, 1))
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(inner)
	_mission().add_child(holder)
	s["beam_node"] = holder
	s["beam_mat"] = om
	_play("unlock_fanfare", (p as Node3D).global_position)
	main.shake(0.35)
	return true


func _beam_step(p: Node, s: Dictionary, delta: float) -> void:
	s["beam"] = float(s["beam"]) - delta
	var holder = s["beam_node"]
	if float(s["beam"]) <= 0.0 or p.in_vehicle != null or not bool(p.alive):
		s["beam"] = 0.0
		if holder != null and is_instance_valid(holder):
			(holder as Node).queue_free()
		s["beam_node"] = null
		return
	var a := _aim(p)
	var a3 := Vector3(a.x, a.y, 0)
	var hand: Vector3 = p.muzzle_pos()
	var blen := 34.0
	var tail := hand + a3 * blen
	if holder != null and is_instance_valid(holder):
		var hn := holder as Node3D
		var th := 1.0 + sin(_t * 30.0) * 0.12
		var xf := seg_xform(hand + Vector3(0, 0, 0.3), tail + Vector3(0, 0, 0.3), blen)
		xf.basis.x *= th
		xf.basis.z *= th
		hn.global_transform = xf
		var om = s["beam_mat"]
		if om is StandardMaterial3D:
			var hc := Color.from_hsv(fmod(_t * 1.5, 1.0), 0.75, 1.0)
			(om as StandardMaterial3D).albedo_color = Color(hc.r, hc.g, hc.b, 0.6)
	var hits: Dictionary = s["beam_hit"]
	for n in _targets():
		var bx: Rect2 = n.bs_box()
		var c := bx.get_center()
		var d := _seg_dist(Vector2(hand.x, hand.y), Vector2(tail.x, tail.y), c)
		if d > 0.9 + minf(bx.size.x, bx.size.y) * 0.5:
			continue
		if float(hits.get(n, -1.0)) > _t:
			continue
		hits[n] = _t + 0.1
		_hit(p, n, 1.5, "fun_beam", Vector3(c.x, c.y, 0.3))
	_eat(func(q: Vector3) -> bool: return _seg_dist(Vector2(hand.x, hand.y), Vector2(tail.x, tail.y), Vector2(q.x, q.y)) < 1.1)
	p.velocity.x *= 0.8
	main.shake(0.06)
	if _cool("beam_sfx", 0.15):
		_play("shot_laser", hand)


# ===================================================================== projectiles / plants

func _add(e: Dictionary) -> void:
	_ents.append(e)
	var n = e.get("node")
	if n is Node3D and (n as Node3D).is_inside_tree():
		(n as Node3D).global_position = e["p"]


func _tick_ents(delta: float) -> void:
	if _ents.is_empty():
		return
	var r: Rect2 = main.screen_rect()
	var keep: Array = []
	for e in _ents:
		var alive := true
		var nd = e.get("node")
		if nd == null or not is_instance_valid(nd):
			alive = false
		else:
			match String(e["k"]):
				"rang":
					alive = _step_rang(e, delta)
				"ball":
					alive = _step_ball(e, delta, r)
				"plunger":
					alive = _step_plunger(e, delta)
				"bubble":
					alive = _step_bubble(e, delta, r)
				"mine":
					alive = _step_mine(e, delta, r)
				"duck":
					alive = _step_duck(e, delta, r)
				"disco":
					alive = _step_disco(e, delta, r)
				"nado":
					alive = _step_nado(e, delta, r)
				"anvil":
					alive = _step_anvil(e, delta)
		if alive and nd != null and is_instance_valid(nd):
			var p3: Vector3 = e["p"]
			if p3.x < r.position.x - 6.0 or p3.y < r.position.y - 8.0:
				alive = false
		if alive:
			(nd as Node3D).global_position = e["p"]
			keep.append(e)
		else:
			_end(e, true)
	_ents = keep


## Free an entity's nodes; let a trapped foe go; give a thrown toy back to its owner.
func _end(e: Dictionary, fx_on: bool) -> void:
	for k in ["node", "rope"]:
		var n = e.get(k)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	var foe = e.get("foe")
	if foe != null and is_instance_valid(foe):
		_untrap(foe, e)
	if String(e["k"]) in ["rang", "plunger"]:
		var o = e.get("o")
		if o != null and is_instance_valid(o) and _st.has(o):
			(_st[o] as Dictionary)["out"] = 0
	if fx_on and main.fx != null and String(e["k"]) in ["disco", "duck", "mine", "nado", "ball"]:
		main.fx.puff(e["p"], Color(1, 1, 1), 6)


func _step_rang(e: Dictionary, dt: float) -> bool:
	e["t"] = float(e["t"]) + dt
	var o = e["o"]
	var p3: Vector3 = e["p"]
	var v: Vector3 = e["v"]
	if not bool(e["back"]):
		var sp := v.length() - 24.0 * dt
		if sp <= 2.0 or float(e["t"]) > 0.75:
			e["back"] = true
			(e["hit"] as Dictionary).clear()
		else:
			v = v.normalized() * sp
		if not _wall(p3, p3 + v * dt * 1.5).is_empty():
			e["back"] = true
			(e["hit"] as Dictionary).clear()
			v = -v * 0.5
	if bool(e["back"]):
		if o == null or not is_instance_valid(o) or not bool(o.alive):
			return float(e["t"]) < 1.5
		var to: Vector3 = (o.muzzle_pos() as Vector3) - p3
		if to.length() < 0.9:
			return false   # caught
		v = v.lerp(to.normalized() * 19.0, minf(1.0, dt * 6.0))
	if float(e["t"]) > 3.2:
		return false
	e["v"] = v
	p3 += v * dt
	e["p"] = p3
	(e["node"] as Node3D).rotation.z += dt * 16.0
	var hit: Dictionary = e["hit"]
	for n in _targets():
		if hit.has(n):
			continue
		if _circle_hits(p3, 0.7, n.bs_box()):
			hit[n] = true
			_hit(o, n, 2.2, "fun_rang", p3)
			if _cool("rang_sfx", 0.1):
				_play("hit", p3)
	return true


func _step_ball(e: Dictionary, dt: float, r: Rect2) -> bool:
	e["t"] = float(e["t"]) + dt
	var max_b := int(e.get("max_b", 9))
	if float(e["t"]) > 4.5 or int(e["n"]) > max_b:
		return false
	var p3: Vector3 = e["p"]
	var v: Vector3 = e["v"]
	v.y -= 22.0 * dt
	var step := v * dt
	var rad := float(e.get("r", 0.65))
	var mask := 1 | (2 if v.y < 0.0 else 0)
	var hit := _wall(p3, p3 + step + step.normalized() * minf(0.5, rad), mask)
	if not hit.is_empty():
		var nrm: Vector3 = hit["normal"]
		p3 = (hit["position"] as Vector3) + nrm * minf(0.52, rad + 0.02)
		v = v.bounce(nrm) * 0.85
		if nrm.y > 0.5 and v.y < 8.0:
			v.y = 9.0   # always a good bounce off the floor
		e["n"] = int(e["n"]) + 1
		if _cool("ball_sfx", 0.12):
			_play("spring_boing", p3)
	else:
		p3 += step
	e["p"] = p3
	e["v"] = v
	(e["node"] as Node3D).rotation.z -= v.x * dt * 1.6
	var cool: Dictionary = e["cool"]
	var dmg := float(e.get("dmg", 3.0))
	var bkind := String(e.get("kind", "fun_ball"))
	for n in _targets():
		if float(cool.get(n, -1.0)) > _t:
			continue
		if _circle_hits(p3, rad, n.bs_box()):
			cool[n] = _t + 0.35
			_hit(e["o"], n, dmg, bkind, p3)
			v.y = maxf(v.y, 6.0)
			e["v"] = v
	return r.grow(4.0).has_point(Vector2(p3.x, p3.y))


func _step_anvil(e: Dictionary, dt: float) -> bool:
	var p3: Vector3 = e["p"]
	var wait := float(e["wait"])
	if wait > 0.0:
		e["wait"] = wait - dt
		(e["node"] as Node3D).rotation.z = sin(_t * 48.0) * 0.12
		return true
	(e["node"] as Node3D).rotation.z = 0.0
	var vy := minf(float(e["vy"]) + 90.0 * dt, 36.0)
	e["vy"] = vy
	var nxt := p3 - Vector3(0.0, vy * dt, 0.0)
	var hit_map: Dictionary = e["hit"]
	for n in _targets():
		if hit_map.has(n):
			continue
		var bx: Rect2 = n.bs_box()
		if bx.intersects(Rect2(nxt.x - 1.1, nxt.y - 0.8, 2.2, 1.8)):
			hit_map[n] = true
			_hit(e["o"], n, 4.5, "fun_anvil", Vector3(nxt.x, nxt.y, 0.3))
	var wh := _wall(p3, nxt - Vector3(0.0, 0.55, 0.0))
	var slammed := not wh.is_empty() or nxt.y <= float(e["floor_y"]) + 0.45
	if slammed:
		var land := (wh["position"] as Vector3) if not wh.is_empty() else Vector3(nxt.x, float(e["floor_y"]), 0.0)
		var rect := Rect2(land.x - 2.8, land.y - 0.4, 5.6, 2.6)
		for n in _targets():
			if not hit_map.has(n) and (n.bs_box() as Rect2).intersects(rect):
				hit_map[n] = true
				_hit(e["o"], n, 4.0, "fun_anvil", _center(n))
		if main.fx != null:
			for dx in [-1.8, -0.7, 0.7, 1.8]:
				main.fx.puff(land + Vector3(dx, 0.15, 0.35), Color(0.95, 0.92, 0.85), 4)
			main.fx.confetti(land + Vector3(0, 0.8, 0), 10)
			main.fx.text(land + Vector3(0, 2.2, 0), "CLANG!!", Color("ffd23f"), 1.25)
		main.shake(0.45)
		_play("boom_m", land)
		return false
	e["p"] = nxt
	return true


func _step_plunger(e: Dictionary, dt: float) -> bool:
	var o = e["o"]
	if o == null or not is_instance_valid(o) or not bool(o.alive) or o.in_vehicle != null:
		return false
	e["t"] = float(e["t"]) + dt
	var hand: Vector3 = o.muzzle_pos()
	var p3: Vector3 = e["p"]
	var v: Vector3 = e["v"]
	match String(e["st"]):
		"out":
			var nx := p3 + v * dt
			var wh := _wall(p3, nx + v.normalized() * 0.3)
			if not wh.is_empty():
				p3 = (wh["position"] as Vector3) - v.normalized() * 0.25
				e["st"] = "stick"
				e["t2"] = 0.0
				_play("goo_squelch", p3)
			else:
				p3 = nx
				for n in _targets():
					if _circle_hits(p3, 0.5, n.bs_box()):
						var big := not _small(n)
						_hit(o, n, 3.0, "fun_plunger", p3)
						var al = n.get("alive")
						if not big and (al == null or bool(al)) and not n.has_meta("fun_trapped"):
							e["st"] = "yank"
							e["foe_n"] = n
							e["off"] = (n as Node3D).global_position - p3
						else:
							e["st"] = "stick"
						e["t2"] = 0.0
						_play("goo_squelch", p3)
						break
				if String(e["st"]) == "out" and (p3.distance_to(hand) > 13.0 or float(e["t"]) > 0.7):
					e["st"] = "back"
		"stick":
			e["t2"] = float(e["t2"]) + dt
			if float(e["t2"]) > 0.22:
				e["st"] = "back"
		"yank":
			e["t2"] = float(e["t2"]) + dt
			var n = e.get("foe_n")
			var want := hand + Vector3(_aim(o).x, _aim(o).y, 0) * 1.7
			var to := want - p3
			if n == null or not is_instance_valid(n) or not bool(n.get("alive") if n.get("alive") != null else true):
				e["st"] = "back"
			elif to.length() < 0.5 or float(e["t2"]) > 0.9:
				_yank_done(n, p3)
				e["st"] = "back"
			else:
				var mv := to.normalized() * minf(to.length(), 17.0 * dt)
				if not _shove(n, mv):
					_yank_done(n, p3)
					e["st"] = "back"
				else:
					p3 += mv
		"back":
			var tb := hand - p3
			if tb.length() < 0.7:
				return false
			p3 += tb.normalized() * minf(tb.length(), 24.0 * dt)
			if float(e["t"]) > 3.0:
				return false
	e["p"] = p3
	var head := e["node"] as Node3D
	var dir := p3 - hand
	head.rotation = Vector3(0, 0, atan2(dir.y, dir.x))
	var rope = e.get("rope")
	if rope != null and is_instance_valid(rope):
		(rope as Node3D).global_transform = seg_xform(hand, p3, maxf(0.05, hand.distance_to(p3)))
	return true


func _yank_done(n: Node, at: Vector3) -> void:
	if n.get("cd") != null:
		n.set("cd", maxf(float(n.get("cd")), 1.0))   # dazed: a second without shooting
	if main.fx != null:
		main.fx.text(at + Vector3(0, 1.2, 0), "YOINK!", Color("ff4040").lerp(Color.WHITE, 0.3), 1.0)
	_play("sling_twang", at)


func _step_bubble(e: Dictionary, dt: float, r: Rect2) -> bool:
	e["t"] = float(e["t"]) + dt
	var p3: Vector3 = e["p"]
	var node := e["node"] as Node3D
	var foe = e.get("foe")
	if foe == null:
		if float(e["t"]) > 3.2:
			_pop_fx(p3)
			return false
		var v: Vector3 = e["v"]
		var nx := p3 + v * dt + Vector3(0, sin(float(e["t"]) * 5.0) * 0.6 * dt, 0)
		if not _wall(p3, nx + v.normalized() * 0.6).is_empty():
			_pop_fx(p3)
			return false
		p3 = nx
		e["p"] = p3
		node.scale = Vector3.ONE * (0.6 + sin(float(e["t"]) * 9.0) * 0.04)
		for n in _targets():
			if not _circle_hits(p3, 0.7, n.bs_box()):
				continue
			if _small(n) and int(n.get("team")) == 1 and not n.has_meta("fun_trapped"):
				_trap(e, n)
				return true
			_hit(e["o"], n, 2.0, "fun_bubble", p3)
			_pop_fx(p3)
			return false
		return r.grow(3.0).has_point(Vector2(p3.x, p3.y))
	# trapping
	e["trap"] = float(e["trap"]) - dt
	if not is_instance_valid(foe) or (foe.get("alive") != null and not bool(foe.get("alive"))):
		e["foe"] = null
		_pop_fx(p3)
		return false
	if float(e["trap"]) <= 0.0:
		_untrap(foe, e)
		e["foe"] = null
		_hit(e["o"], foe, 6.0, "fun_bubble", p3)
		_pop_fx(p3)
		if main.fx != null:
			main.fx.text(p3 + Vector3(0, 1.3, 0), "POP!", Color("8ae6ff"), 1.1)
		return false
	if _wall(p3, p3 + Vector3(0, float(e["r"]) + 0.6, 0)).is_empty() and p3.y + float(e["r"]) < r.end.y - r.size.y * HUD_BAND:
		p3 += Vector3(0, 0.6, 0) * dt
	e["p"] = p3
	(foe as Node3D).global_position = p3 + (e["off"] as Vector3)
	if foe.get("vel") is Vector3:
		foe.set("vel", Vector3.ZERO)
	if foe.get("cd") != null:
		foe.set("cd", maxf(float(foe.get("cd")), 0.6))
	node.scale = Vector3.ONE * (float(e["r"]) * (1.0 + sin(float(e["t"]) * 7.0) * 0.05))
	node.rotation.z = sin(float(e["t"]) * 3.0) * 0.2
	return true


func _trap(e: Dictionary, n: Node) -> void:
	var bx: Rect2 = n.bs_box()
	e["foe"] = n
	e["td"] = n.get("touch_dmg")
	if e["td"] != null:
		n.set("touch_dmg", 0.0)
	n.set_meta("fun_trapped", true)
	var c := _center(n)
	e["p"] = c
	e["off"] = (n as Node3D).global_position - c
	e["r"] = clampf(maxf(bx.size.x, bx.size.y) * 0.75, 0.8, 1.6)
	e["trap"] = 2.6
	e["t"] = 0.0
	if main.fx != null:
		main.fx.text(c + Vector3(0, 1.5, 0), "BLUB!", Color("8ae6ff"), 1.0)
	_play("goo_squelch", c)


func _untrap(n: Node, e: Dictionary) -> void:
	if not is_instance_valid(n):
		return
	if n.has_meta("fun_trapped"):
		n.remove_meta("fun_trapped")
	if e.get("td") != null and n.get("touch_dmg") != null:
		n.set("touch_dmg", e["td"])
	e["td"] = null


func _pop_fx(at: Vector3) -> void:
	if main.fx != null:
		main.fx.splash(at)
	_play("balloon_pop", at)


## Falling plants (mines, ducks): fall onto the floor below, re-fall if it goes away.
func _fall(e: Dictionary, dt: float, r: Rect2) -> bool:
	var p3: Vector3 = e["p"]
	if bool(e["landed"]):
		e["ft"] = float(e["ft"]) - dt
		if float(e["ft"]) <= 0.0:
			e["ft"] = 0.2
			if _wall(p3 + Vector3(0, 0.3, 0), p3 + Vector3(0, -0.25, 0), 1 | 2).is_empty():
				e["landed"] = false
				e["v"] = Vector3.ZERO
		return true
	var v: Vector3 = e["v"]
	v.y -= 24.0 * dt
	var nx := p3 + v * dt
	var side := _wall(p3 + Vector3(0, 0.3, 0), nx + Vector3(signf(v.x) * 0.3, 0.3, 0))
	if not side.is_empty() and (side["normal"] as Vector3).y < 0.4:
		v.x = 0.0
		nx.x = p3.x
	var hit := _wall(p3 + Vector3(0, 0.3, 0), nx + Vector3(0, -0.05, 0), 1 | 2) if v.y < 0.0 else {}
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.4:
		p3 = (hit["position"] as Vector3) + Vector3(0, 0.02, 0)
		e["landed"] = true
		v = Vector3.ZERO
	else:
		p3 = nx
	e["p"] = p3
	e["v"] = v
	return p3.y > r.position.y - 4.0


func _step_mine(e: Dictionary, dt: float, r: Rect2) -> bool:
	if not _fall(e, dt, r):
		return false
	var p3: Vector3 = e["p"]
	var node := e["node"] as Node3D
	e["life"] = float(e["life"]) - dt
	if float(e["life"]) <= 0.0:
		return false
	e["arm"] = float(e["arm"]) - dt
	if float(e["trig"]) < 0.0:
		node.scale = Vector3.ONE * 1.3 * (1.0 + sin(_t * 4.0) * 0.04)
		if bool(e["landed"]) and float(e["arm"]) <= 0.0:
			var zone := Rect2(p3.x - 1.5, p3.y - 0.3, 3.0, 2.2)
			for n in _targets():
				if int(n.get("team")) == 1 and (n.bs_box() as Rect2).intersects(zone):
					e["trig"] = 0.14
					break
		return true
	e["trig"] = float(e["trig"]) - dt
	node.scale = Vector3.ONE * 1.3 * (1.0 + (0.14 - float(e["trig"])) * 5.0)
	if float(e["trig"]) <= 0.0:
		var o = e["o"]
		var by: Node = o if o != null and is_instance_valid(o) else null
		main.explode(p3 + Vector3(0, 0.5, 0), 3.0, 7.0 * float(main.mod("dmg", 1.0)), 0, "m", by)
		if main.fx != null:
			main.fx.text(p3 + Vector3(0, 2.0, 0), "PFFFRRT!", Color("ff7ab0"), 1.2)
			main.fx.goo(p3 + Vector3(0, 0.5, 0), 14, Color("ff7ab0"))
		_play("goo_squelch", p3)
		return false
	return true


func _step_duck(e: Dictionary, dt: float, r: Rect2) -> bool:
	if not _fall(e, dt, r):
		return false
	e["life"] = float(e["life"]) - dt
	if float(e["life"]) <= 0.0:
		if main.fx != null:
			main.fx.text((e["p"] as Vector3) + Vector3(0, 1.4, 0), "QUACK!", Color("ffd84a"), 0.9)
		return false
	var p3: Vector3 = e["p"]
	var node := e["node"] as Node3D
	node.rotation.y = lerpf(node.rotation.y, 0.0 if float(e["face"]) > 0.0 else PI, minf(1.0, dt * 10.0))
	if not bool(e["landed"]):
		return true
	e["shoot"] = float(e["shoot"]) - dt
	if float(e["shoot"]) > 0.0:
		return true
	e["shoot"] = 0.32
	var mz := p3 + Vector3(float(e["face"]) * 0.4, 0.75, 0)
	var best = null
	var bd := 15.0
	for n in _targets():
		if int(n.get("team")) != 1:
			continue
		var c := _center(n)
		if not r.has_point(Vector2(c.x, c.y)):
			continue
		var d := c.distance_to(mz)
		if d < bd and _wall(mz, c).is_empty():
			bd = d
			best = n
	if best != null:
		var dir := (_center(best) - mz).normalized()
		e["face"] = signf(dir.x) if absf(dir.x) > 0.05 else float(e["face"])
		var o = e["o"]
		main.bullets.spawn(mz, dir * 30.0, "pea", 0, o if o != null and is_instance_valid(o) else null, 1.2)
		node.scale = Vector3.ONE * 1.5 * Vector3(1.15, 0.85, 1.0)
		if _cool("duck_sfx", 0.2):
			_play("shot_pistol", mz)
	else:
		node.scale = Vector3.ONE * 1.5
	return true


func _step_disco(e: Dictionary, dt: float, r: Rect2) -> bool:
	e["life"] = float(e["life"]) - dt
	if float(e["life"]) <= 0.0:
		if main.fx != null:
			main.fx.confetti(e["p"], 20)
		return false
	var o = e["o"]
	var p3: Vector3 = e["p"]
	if o != null and is_instance_valid(o) and bool(o.alive):
		p3 = p3.lerp((o as Node3D).global_position + Vector3(0, 3.4, 0), minf(1.0, dt * 5.0))
	p3.x = clampf(p3.x, r.position.x + 1.5, r.end.x - 1.5)
	p3.y = minf(p3.y, r.end.y - r.size.y * HUD_BAND - 1.0)
	e["p"] = p3
	var node := e["node"] as Node3D
	node.rotation.y += dt * 4.0
	e["shoot"] = float(e["shoot"]) - dt
	if float(e["shoot"]) > 0.0:
		return true
	e["shoot"] = 0.12
	var pool: Array = []
	for n in _targets():
		if int(n.get("team")) == 1:
			var c := _center(n)
			if r.has_point(Vector2(c.x, c.y)):
				pool.append(n)
	if pool.is_empty():
		return true
	var tg = pool[_rng.randi() % pool.size()]
	var dir := (_center(tg) - p3).normalized()
	var hc := Color.from_hsv(fmod(_t * 2.3, 1.0), 0.7, 1.0)
	main.bullets.spawn(p3, dir * 55.0, "laser", 0, o if o != null and is_instance_valid(o) else null, 1.3, {"color": hc})
	if _cool("disco_sfx", 0.18):
		_play("shot_laser", p3)
	return true


func _step_nado(e: Dictionary, dt: float, r: Rect2) -> bool:
	e["life"] = float(e["life"]) - dt
	if float(e["life"]) <= 0.0:
		if main.fx != null:
			main.fx.goo((e["p"] as Vector3) + Vector3(0, 1.0, 0), 16, Color("7dff4f"))
		return false
	var p3: Vector3 = e["p"]
	var dir := float(e["dir"])
	if not _wall(p3 + Vector3(0, 1.0, 0), p3 + Vector3(dir * 1.4, 1.0, 0)).is_empty() or p3.x + dir * 1.5 > r.end.x or p3.x + dir * 1.5 < r.position.x:
		dir = -dir
		e["dir"] = dir
	p3.x += dir * 4.8 * dt
	var fh := _wall(p3 + Vector3(0, 2.5, 0), p3 + Vector3(0, -3.0, 0), 1 | 2)
	if not fh.is_empty():
		p3.y = lerpf(p3.y, (fh["position"] as Vector3).y, minf(1.0, dt * 8.0))
	e["p"] = p3
	var node := e["node"] as Node3D
	node.rotation.y += dt * 9.0
	for i in 5:
		var ring := node.get_node_or_null("r%d" % i) as Node3D
		if ring != null:
			ring.position.x = sin(_t * 6.0 + i * 0.9) * 0.18 * i
	e["tick"] = float(e["tick"]) - dt
	var dmg_now := float(e["tick"]) <= 0.0
	if dmg_now:
		e["tick"] = 0.2
	for n in _targets():
		var c := _center(n)
		var dx := p3.x - c.x
		if absf(dx) > 4.2 or c.y < p3.y - 1.0 or c.y > p3.y + 6.0:
			continue
		if _small(n) and not n.has_meta("fun_trapped"):
			_shove(n, Vector3(signf(dx) * minf(absf(dx), 6.0 * dt), clampf(p3.y + 2.0 - c.y, -1.0, 1.0) * 3.0 * dt, 0))
		if dmg_now and absf(dx) < 1.9:
			_hit(e["o"], n, 1.4, "fun_nado", c)
	_eat(func(q: Vector3) -> bool: return absf(q.x - p3.x) < 2.2 and q.y > p3.y - 0.5 and q.y < p3.y + 5.5)
	if main.sfx != null and main.sfx.has_method("loop_at"):
		main.sfx.loop_at(String(e["key"]), p3)
	return true


# ===================================================================== hitting

## Everything a hero-side toy may hit: foes (team 1) and crates / captives (team -1). Not
## heroes, not rides.
func _targets() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if not is_instance_valid(n) or not n.is_inside_tree() or n.is_in_group("bs_player") or n.is_in_group("bs_vehicle"):
			continue
		var tm = n.get("team")
		var team: int = int(tm) if tm != null else 1
		if team != 1 and team != -1:
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		if n.get("hidden_box") == true:
			continue
		out.append(n)
	return out


func _center(n: Node) -> Vector3:
	var c: Vector2 = (n.bs_box() as Rect2).get_center()
	return Vector3(c.x, c.y, 0)


func _hit(by, n: Node, dmg: float, kind: String, at: Vector3) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	var iv = n.get("invuln")
	if iv != null and float(iv) > 0.0:
		return false
	var who: Node = by if by != null and is_instance_valid(by) else null
	var al = n.get("alive")
	var was: bool = al == null or bool(al)
	var d := dmg * float(main.mod("dmg", 1.0))
	n.bs_hit(d, at, kind, who)
	if main.has_method("after_hit"):
		main.after_hit(n, was, who, kind, d, at, false)
	if who != null and who.get("hits") != null:
		who.hits += 1
	if main.fx != null:
		main.fx.spark(at, Color(1, 1, 0.7))
	return true


func _hit_rect(p: Node, rect: Rect2, dmg: float, kind: String) -> Array:
	var out: Array = []
	for n in _targets():
		var bx: Rect2 = n.bs_box()
		if bx.intersects(rect):
			var c := bx.get_center()
			if _hit(p, n, dmg, kind, Vector3(c.x, c.y, 0.3)):
				out.append(n)
	return out


func _is_boss(n: Node) -> bool:
	if main.mission != null and main.mission.get("boss") == n:
		return true
	var a: Node = n
	for i in 5:
		if a == null:
			return false
		if a.is_in_group("bs_boss"):
			return true
		a = a.get_parent()
	return false


## small enough to push, pull and trap: an ordinary foe, never a boss or its parts
func _small(n: Node) -> bool:
	if not is_instance_valid(n) or not (n is Node3D) or not n.is_in_group("bs_enemy") or _is_boss(n):
		return false
	if n.is_in_group("bs_boss_part"):
		return false   # QA8 M-2: airship / boss parts never get moved
	var mh = n.get("max_hp")
	if mh == null:
		mh = n.get("hp")
	return mh != null and float(mh) > 0.0 and float(mh) <= 14.0


## Move a small foe by d unless a wall is in the way. False = blocked.
func _shove(n: Node, d: Vector3) -> bool:
	if not _small(n) or d.length() < 0.0001:
		return false
	var c := _center(n)
	var hit := _wall(c, c + d + d.normalized() * 0.5)
	if not hit.is_empty():
		var room := (hit["position"] as Vector3).distance_to(c) - 0.5
		if room <= 0.05:
			return false
		d = d.normalized() * minf(d.length(), room)
	(n as Node3D).global_position += Vector3(d.x, d.y, 0)
	return true


## Bat enemy shots inside rect back the way the hero aims: they become the hero's shots.
func _reflect(rect: Rect2, p: Node, a: Vector2) -> int:
	if main.bullets == null:
		return 0
	var n := 0
	for d in main.bullets.b:
		if int(d["team"]) != 1:
			continue
		var q: Vector3 = d["p"]
		if not rect.has_point(Vector2(q.x, q.y)):
			continue
		var spd := maxf(16.0, (d["v"] as Vector3).length() * 1.4)
		d["team"] = 0
		d["shooter"] = p
		d["v"] = Vector3(a.x, a.y, 0) * spd
		d["g"] = 0.0
		d["hit"] = []
		d["age"] = 0.0
		d["dmg"] = maxf(float(d["dmg"]), 2.0)
		d["col"] = (p.color as Color).lightened(0.25)
		n += 1
	return n


## Remove enemy shots where f(pos) is true (eaten by confetti, tornado, beam).
func _eat(f: Callable) -> int:
	if main.bullets == null:
		return 0
	var keep: Array = []
	var n := 0
	for d in main.bullets.b:
		if int(d["team"]) == 1 and bool(f.call(d["p"])):
			n += 1
			if main.fx != null and n <= 6:
				main.fx.puff(d["p"], Color(1, 1, 1), 2)
		else:
			keep.append(d)
	if n > 0:
		main.bullets.b = keep
	return n


static func _circle_hits(c: Vector3, rad: float, bx: Rect2) -> bool:
	var cp := Vector2(clampf(c.x, bx.position.x, bx.end.x), clampf(c.y, bx.position.y, bx.end.y))
	return cp.distance_to(Vector2(c.x, c.y)) <= rad


static func _seg_dist(a: Vector2, b: Vector2, q: Vector2) -> float:
	var ab := b - a
	var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (a + ab * t).distance_to(q)


func _wall(a: Vector3, b: Vector3, mask: int = 1) -> Dictionary:
	if not is_inside_tree() or a.distance_squared_to(b) < 0.000001:
		return {}
	_ray.from = Vector3(a.x, a.y, 0)
	_ray.to = Vector3(b.x, b.y, 0)
	_ray.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_ray(_ray)


func _play(id: String, at: Vector3) -> void:
	if main != null and main.has_method("play_sfx"):
		main.play_sfx(id, at)


## true at most once per `sec` for this key
func _cool(key: String, sec: float) -> bool:
	if float(_sfx_t.get(key, 0.0)) > 0.0:
		return false
	_sfx_t[key] = sec
	return true


func _mission() -> Node:
	return main.mission if main.mission != null else main.world


func _holder(model: Node3D, cx: float) -> Node3D:
	var h := Node3D.new()
	model.position = Vector3(-cx, 0, 0)
	h.add_child(model)
	_mission().add_child(h)
	return h


# ===================================================================== sources

func _tick_spawners(delta: float) -> void:
	if _peas_only():
		return
	var r: Rect2 = main.screen_rect()
	var boss_on: bool = main.mission.get("boss") != null and is_instance_valid(main.mission.get("boss"))
	# ---- parachute crates, aimed at empty hands
	_crate_t -= delta
	if _crate_t <= 0.0:
		if live_items() >= MAX_ITEMS:
			_crate_t = 4.0
		else:
			var c := spawn_crate()
			if c != null:
				_crate_t = _rng.randf_range(crate_every.x, crate_every.y) * (1.25 if boss_on else 1.0)
			else:
				_crate_t = 2.5
	_drop_cd -= delta
	# ---- stands: one every STAND_GAP m of progress, one per lock arena
	if _next_stand_x == -INF:
		_next_stand_x = r.end.x + 10.0
	var locked: bool = main.cam != null and bool(main.cam.get("locked"))
	if not locked:
		_lock_stood = false
	var want := r.end.x >= _next_stand_x or (locked and not _lock_stood)
	if want:
		_stand_try -= delta
		if _stand_try <= 0.0:
			_stand_try = 1.0
			if try_stand():
				_next_stand_x = r.end.x + STAND_GAP
				if locked:
					_lock_stood = true
	# ---- stands respawn their toy
	var keep: Array = []
	for s in _stands:
		var nd = s["node"]
		if nd == null or not is_instance_valid(nd):
			continue
		var sp: Vector3 = (nd as Node3D).global_position
		if sp.x < r.position.x - 4.0 or sp.y < r.position.y - 8.0:
			(nd as Node).queue_free()
			continue
		keep.append(s)
		var it = s["item"]
		var ring = (nd as Node).get_node_or_null("Ring")
		if it == null or not is_instance_valid(it) or bool(it.taken):
			s["item"] = null
			s["t"] = float(s["t"]) - delta
			if ring is MeshInstance3D:
				(ring as MeshInstance3D).material_override = Toon.mat(Color("5a5a7a"), false, 0.0)
			if float(s["t"]) <= 0.0 and r.grow(-1.0).has_point(Vector2(sp.x, sp.y + 0.5)) and live_items() < MAX_ITEMS + 1:
				s["item"] = _make_item(_roll(RARE_STAND), "stand", sp + Vector3(0, 0.35, 0))
				s["t"] = STAND_RESPAWN
				if ring is MeshInstance3D:
					(ring as MeshInstance3D).material_override = Toon.mat(Color("ffd23f"), false, 0.9)
				if main.fx != null:
					main.fx.confetti(sp + Vector3(0, 1.0, 0), 8)
	_stands = keep


## Unclaimed fun items on (or near) the screen.
func live_items() -> int:
	var r: Rect2 = main.screen_rect().grow(2.0)
	var n := 0
	for it in get_tree().get_nodes_in_group("bs_fun_item"):
		if is_instance_valid(it) and not bool(it.taken) and r.has_point(Vector2((it as Node3D).global_position.x, (it as Node3D).global_position.y)):
			n += 1
	return n


func _roll(rare_p: float) -> String:
	var rare := _rng.randf() < rare_p
	var pool: Array = []
	var tot := 0.0
	for id in WEAPONS:
		if bool((WEAPONS[id] as Dictionary).get("rare", false)) == rare:
			pool.append(id)
			tot += float(WEAPONS[id]["w"])
	var k := _rng.randf() * tot
	for id in pool:
		k -= float(WEAPONS[id]["w"])
		if k <= 0.0:
			return String(id)
	return String(pool[pool.size() - 1])


func _make_item(id: String, md: String, at: Vector3) -> Node3D:
	if _item_scr == null:
		_item_scr = load(ITEM_PATH)
	var it: Node3D = _item_scr.new()
	it.setup(main, self, id, md)
	_mission().add_child(it)
	it.global_position = at
	return it


## The empty-handed hero on foot who has waited longest (with a little luck).
func _pick_target() -> Node:
	var aimed := {}
	for it in get_tree().get_nodes_in_group("bs_fun_item"):
		if is_instance_valid(it) and not bool(it.taken) and it.get("target") != null:
			aimed[it.target] = true
	var best: Node = null
	var bs := -1.0
	for p in main.living_players():
		if p.in_vehicle != null or str(p.get("fun_id")) != "" or aimed.has(p) or not may_take(p):
			continue
		var w := float(_since.get(p, 30.0)) + _rng.randf() * 4.0
		if w > bs:
			bs = w
			best = p
	return best


## A parachute crate aimed at p (null = pick). Null if nobody qualifies or no safe spot.
func spawn_crate(p: Node = null, id: String = "") -> Node3D:
	if main == null or main.mission == null:
		return null
	if p == null:
		p = _pick_target()
	if p == null:
		return null
	var spot := find_land(p)
	if spot == Vector3.INF:
		return null
	var r: Rect2 = main.screen_rect()
	# start with the whole canopy (~4.8 m over the crate) in view, just under the HUD band
	var top := r.end.y - r.size.y * HUD_BAND - 5.0
	var up := _wall(spot + Vector3(0, 1.0, 0), Vector3(spot.x, top + 5.0, 0))
	if not up.is_empty():
		top = minf(top, (up["position"] as Vector3).y - 5.0)
	top = maxf(top, spot.y + 1.0)
	var it := _make_item(id if WEAPONS.has(id) else _roll(RARE_CRATE), "chute", Vector3(spot.x, top, 0))
	it.land_y = spot.y
	it.target = p
	stats["crates"] = int(stats["crates"]) + 1
	_play("chute_fwump", it.global_position)
	return it


## A loose item that pops out at `at` and falls onto the floor below.
func spawn_drop(id: String, at: Vector3) -> Node3D:
	if main == null or main.mission == null:
		return null
	var it := _make_item(id if WEAPONS.has(id) else _roll(RARE_DROP), "drop", at)
	it.vel = Vector3(0, 6.0, 0)
	stats["drops"] = int(stats["drops"]) + 1
	return it


func _maybe_drop(d: Dictionary) -> void:
	if not active() or not spawners or _drop_cd > 0.0 or _peas_only():
		return
	var tn = d.get("target")
	if tn == null or not is_instance_valid(tn) or bool(d.get("boss", false)) or _is_boss(tn):
		return
	if _rng.randf() >= drop_chance or live_items() >= MAX_ITEMS:
		return
	var at: Vector3 = d.get("pos", Vector3.INF) if d.get("pos") is Vector3 else _center(tn)
	if at.x < main.screen_rect().position.x + 5.0:
		return   # at the trailing edge: the camera would scroll it away before anyone gets there
	var land := _reachable_below(at)
	if land == Vector3.INF:
		return
	_drop_cd = DROP_CD
	spawn_drop("", Vector3(land.x, maxf(at.y, land.y + 0.3), 0))


## A floor under `at`, on screen and walkable for some living hero on foot, else INF.
func _reachable_below(at: Vector3) -> Vector3:
	var r: Rect2 = main.screen_rect()
	if not _clear(Vector3(at.x, at.y - 0.4, 0)) and not _clear(at):
		return Vector3.INF
	for q in main.living_players():
		if q.in_vehicle != null:
			continue
		var ref := _ref_y(q)
		var fy := _floor_at(at.x, minf(at.y + 0.3, ref + 2.2), ref - 3.0)
		if is_nan(fy) or not _ok_spot(at.x, fy, r):
			continue
		if _wall(Vector3((q as Node3D).global_position.x, ref + 1.0, 0), Vector3(at.x, fy + 0.8, 0)).is_empty():
			return Vector3(at.x, fy, 0)
	return Vector3.INF


## A floor near hero p that p can walk/hop to, on screen, below the HUD band; INF = none.
func find_land(p: Node) -> Vector3:
	if p == null or not is_instance_valid(p) or not is_inside_tree():
		return Vector3.INF
	var r: Rect2 = main.screen_rect()
	var px: float = (p as Node3D).global_position.x
	var ref := _ref_y(p)
	# swimmers and floaters (water / space / low gravity) reach floors far below and a bit above
	var md := str(p.get("medium"))
	var up := 4.0 if md in ["water", "space", "lowgrav"] else 2.2
	var dn := 14.0 if md in ["water", "space", "lowgrav"] else 3.0
	if md in ["water", "space"]:
		ref = (p as Node3D).global_position.y
	for off in [4.0, 5.5, 2.5, 7.0, 1.4, 8.5, -2.0, 0.0, -3.5, -5.0]:
		var x: float = px + float(off)
		if x < r.position.x + 2.0 or x > r.end.x - 2.0:
			continue
		var fy := _floor_at(x, ref + up, ref - dn)
		if is_nan(fy) or not _ok_spot(x, fy, r):
			continue
		if not _wall(Vector3(px, ref + 1.0, 0), Vector3(x, fy + 0.8, 0)).is_empty():
			continue   # a wall between them
		return Vector3(x, fy, 0)
	return Vector3.INF


func _ref_y(p: Node) -> float:
	var cy = p.get("cam_y")
	var y: float = (p as Node3D).global_position.y
	if cy != null and bool(p.get("on_ground")):
		return y
	if cy != null and absf(float(cy) - y) < 6.0:
		return float(cy)
	return y


func _ok_spot(x: float, fy: float, r: Rect2) -> bool:
	if fy < r.position.y + 0.5 or fy + 2.2 > r.end.y - r.size.y * HUD_BAND:
		return false
	if x < r.position.x + 1.5 or x > r.end.x - 1.5:
		return false
	return _clear(Vector3(x, fy, 0))


func _clear(at: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var ss := get_world_3d().direct_space_state
	for hy in [0.5, 1.3]:
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = at + Vector3(0, hy, 0)
		pq.collision_mask = 1
		if not ss.intersect_point(pq, 1).is_empty():
			return false
	return true


## top of the highest still floor (solid or jump-through) at x between top and bot.
func _floor_at(x: float, top: float, bot: float) -> float:
	var best := NAN
	var hit := _wall(Vector3(x, top, 0), Vector3(x, bot, 0))
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.5:
		var col = hit.get("collider")
		if not _moving(col) and not _crate_like(col):
			best = (hit["position"] as Vector3).y
	for pl in get_tree().get_nodes_in_group("bs_platform"):
		if not pl.has_method("plat_top") or _moving(pl):
			continue
		var t: Vector3 = pl.plat_top()
		if x < t.x + 0.4 or x > t.y - 0.4 or t.z > top or t.z < bot:
			continue
		if is_nan(best) or t.z > best:
			best = t.z
	return best


static func _moving(n) -> bool:
	var a = n
	for i in 4:
		if a == null or not is_instance_valid(a) or not (a is Node):
			return false
		if (a as Node).has_method("move_delta") or (a as Node).has_meta("bs_mover"):
			return true
		a = (a as Node).get_parent()
	return false


static func _crate_like(n) -> bool:
	var a = n
	for i in 3:
		if a == null or not is_instance_valid(a) or not (a is Node):
			return false
		if (a as Node).is_in_group("bs_crate") or (a as Node).is_in_group("bs_hittable"):
			return true
		a = (a as Node).get_parent()
	return false


## Place a respawning stand ahead of the lead hero (on foot). True when placed.
func try_stand() -> bool:
	if main == null or main.mission == null:
		return false
	var lead: Node = null
	for p in main.living_players():
		if p.in_vehicle != null:
			continue
		if lead == null or (p as Node3D).global_position.x > (lead as Node3D).global_position.x:
			lead = p
	if lead == null:
		return false
	var r: Rect2 = main.screen_rect()
	var px: float = (lead as Node3D).global_position.x
	var ref := _ref_y(lead)
	var md := str(lead.get("medium"))
	var up := 4.0 if md in ["water", "space", "lowgrav"] else 2.2
	var dn := 14.0 if md in ["water", "space", "lowgrav"] else 3.0
	if md in ["water", "space"]:
		ref = (lead as Node3D).global_position.y
	for off in [7.0, 9.0, 5.0, 11.0, 3.5, -3.0]:
		var x: float = minf(px + float(off), r.end.x - 2.5)
		var fy := _floor_at(x, ref + up, ref - dn)
		if is_nan(fy) or not _ok_spot(x, fy, r):
			continue
		if not _wall(Vector3(px, ref + 1.0, 0), Vector3(x, fy + 0.8, 0)).is_empty():
			continue
		var too_close := false
		for s in _stands:
			if is_instance_valid(s["node"]) and absf((s["node"] as Node3D).global_position.x - x) < 6.0:
				too_close = true
		if too_close:
			continue
		var nd := _build_stand()
		_mission().add_child(nd)
		nd.global_position = Vector3(x, fy, 0)
		_stands.append({"node": nd, "item": null, "t": 0.0})
		stats["stands"] = int(stats["stands"]) + 1
		return true
	return false


func _build_stand() -> Node3D:
	var n := Node3D.new()
	n.name = "FunStand"
	Toon.cyl(n, 0.62, 0.78, 0.32, Color("3a3360"), Vector3(0, 0.16, 0))
	Toon.cyl(n, 0.5, 0.6, 0.08, Color("ff5ad0"), Vector3(0, 0.36, 0), Vector3.ZERO, false)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = Toon.torus_mesh(0.62, 0.8)
	ring.position = Vector3(0, 0.36, 0)
	ring.material_override = Toon.mat(Color("ffd23f"), false, 0.9)
	n.add_child(ring)
	var l := Label3D.new()
	l.text = "FUN!"
	l.font_size = 30
	l.pixel_size = 0.009
	l.outline_size = 10
	l.modulate = Color("ffd23f")
	l.outline_modulate = Toon.INK
	l.position = Vector3(0, 0.17, 0.8)
	n.add_child(l)
	return n


## (bs_fun_item) bookkeeping when an item settles
func _item_landed(it: Node) -> void:
	stats["landed"] = int(stats["landed"]) + 1
	var at: Vector3 = (it as Node3D).global_position
	var r: Rect2 = main.screen_rect()
	var ok := r.grow(1.0).has_point(Vector2(at.x, at.y + 0.5)) and _clear(at)
	if not ok:
		it.landed_ok = false
		stats["landed_bad"] = int(stats["landed_bad"]) + 1
		if main.has_meta("bs_test"):
			print("[FUNWEAPONS] bad landing m%d %s at %s screen %s clear %s" % [int(main.mission_idx), str(it.mode), str(at), str(r), str(_clear(at))])


func _item_gone(it: Node) -> void:
	if bool(it.get("lost")):
		stats["lost"] = int(stats["lost"]) + 1


# ===================================================================== models

static func _mx(par: Node, mesh: Mesh, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, glow: float = 0.25, outline: bool = true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Toon.mat(c, outline, glow)
	m.position = pos
	m.rotation_degrees = rot
	par.add_child(m)
	return m


## A chunky, glowing, instantly-readable toy pointing along +X from its handle (origin).
static func build_model(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Fun_" + id
	var w: Dictionary = data(id)
	var c: Color = w["col"]
	var c2: Color = w["col2"]
	match id:
		"noodle":
			# a long floppy foam noodle: segments each parented to the last, so it flops
			var par: Node3D = n
			for i in 7:
				var seg := Node3D.new()
				seg.name = "s%d" % i
				seg.position = Vector3(0.0 if i == 0 else 0.36, 0, 0)
				par.add_child(seg)
				_mx(seg, Toon.cyl_mesh(0.16, 0.16, 0.38, 12), c if i % 2 == 0 else c.lightened(0.18), Vector3(0.18, 0, 0), Vector3(0, 0, 90))
				par = seg
			_mx(par, Toon.cyl_mesh(0.17, 0.17, 0.08, 12), c2, Vector3(0.38, 0, 0), Vector3(0, 0, 90), 0.5)
		"rang":
			_mx(n, Toon.sphere_mesh(0.28, -1.0, 12, 6), c, Vector3(0.45, 0, 0)).scale = Vector3(1.7, 0.85, 0.85)
			_mx(n, Toon.cyl_mesh(0.07, 0.08, 0.35, 8), c, Vector3(0.95, 0.06, 0), Vector3(0, 0, 70))
			_mx(n, Toon.sphere_mesh(0.16, -1.0, 10, 5), c, Vector3(1.15, 0.16, 0))
			for k in 3:
				_mx(n, Toon.sphere_mesh(0.06, -1.0, 6, 3), c2, Vector3(1.08 + k * 0.07, 0.32 + (0.03 if k == 1 else 0.0), 0), Vector3.ZERO, 0.4)
			_mx(n, Toon.box_mesh(Vector3(0.2, 0.07, 0.12)), Color("ff9a2a"), Vector3(1.33, 0.14, 0), Vector3.ZERO, 0.3)
			_mx(n, Toon.sphere_mesh(0.035, -1.0, 6, 3), Toon.INK, Vector3(1.22, 0.2, 0.13), Vector3.ZERO, 0.0, false)
			_mx(n, Toon.sphere_mesh(0.035, -1.0, 6, 3), Toon.INK, Vector3(1.22, 0.2, -0.13), Vector3.ZERO, 0.0, false)
			for k in 2:
				_mx(n, Toon.cyl_mesh(0.025, 0.025, 0.3, 4), Color("ff9a2a"), Vector3(0.05, -0.12 + k * 0.1, 0), Vector3(0, 0, 90), 0.2, false)
		"ball":
			_mx(n, Toon.sphere_mesh(0.45, -1.0, 16, 8), c, Vector3(0.5, 0, 0), Vector3.ZERO, 0.35)
			_mx(n, Toon.torus_mesh(0.42, 0.5), c2, Vector3(0.5, 0, 0), Vector3(90, 0, 0), 0.4, false)
			_mx(n, Toon.torus_mesh(0.42, 0.5), Color.WHITE, Vector3(0.5, 0, 0), Vector3(0, 0, 90), 0.4, false)
		"plunger":
			_mx(n, Toon.cyl_mesh(0.05, 0.05, 0.9, 6), c2, Vector3(0.45, 0, 0), Vector3(0, 0, 90), 0.1)
			_mx(n, Toon.cyl_mesh(0.3, 0.09, 0.3, 14), c, Vector3(1.0, 0, 0), Vector3(0, 0, -90), 0.35)
		"bubble":
			_mx(n, Toon.cyl_mesh(0.045, 0.045, 0.75, 6), c2, Vector3(0.37, 0, 0), Vector3(0, 0, 90), 0.2)
			_mx(n, Toon.torus_mesh(0.22, 0.3), c2, Vector3(0.95, 0, 0), Vector3(90, 0, 0), 0.5)
			var bub := MeshInstance3D.new()
			bub.mesh = Toon.sphere_mesh(0.28, -1.0, 12, 6)
			bub.material_override = Toon.flat(Color(0.6, 0.92, 1.0, 0.45))
			bub.position = Vector3(1.3, 0.25, 0)
			n.add_child(bub)
		"whoopee":
			_mx(n, Toon.sphere_mesh(0.36, -1.0, 14, 7), c, Vector3(0.45, 0, 0), Vector3.ZERO, 0.35).scale = Vector3(1.0, 0.5, 0.9)
			_mx(n, Toon.cyl_mesh(0.07, 0.1, 0.22, 8), c2, Vector3(0.88, 0.02, 0), Vector3(0, 0, 90), 0.2)
		"hammer":
			_mx(n, Toon.cyl_mesh(0.06, 0.06, 0.9, 6), c2, Vector3(0.45, 0, 0), Vector3(0, 0, 90), 0.3)
			_mx(n, Toon.cyl_mesh(0.32, 0.32, 0.8, 14), c, Vector3(1.0, 0, 0), Vector3.ZERO, 0.35)
			for sy in [-0.25, 0.25]:
				_mx(n, Toon.cyl_mesh(0.335, 0.335, 0.08, 14), Color.WHITE, Vector3(1.0, sy, 0), Vector3.ZERO, 0.3, false)
		"cannon":
			_mx(n, Toon.cyl_mesh(0.22, 0.22, 0.95, 12), c, Vector3(0.48, 0, 0), Vector3(0, 0, 90), 0.35)
			for k in 3:
				_mx(n, Toon.cyl_mesh(0.235, 0.235, 0.08, 12), c2, Vector3(0.2 + k * 0.27, 0, 0), Vector3(0, 0, 90), 0.4, false)
			_mx(n, Toon.cyl_mesh(0.38, 0.22, 0.26, 14), Color("ffd23f"), Vector3(1.05, 0, 0), Vector3(0, 0, -90), 0.4)
			for k in 4:
				_mx(n, Toon.sphere_mesh(0.06, -1.0, 6, 3), [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")][k], Vector3(1.22, -0.18 + k * 0.12, 0.1 * (k % 2)), Vector3.ZERO, 0.6, false)
		"duck":
			_mx(n, Toon.sphere_mesh(0.3, -1.0, 12, 6), c, Vector3(0.35, 0, 0), Vector3.ZERO, 0.3).scale = Vector3(1.3, 0.9, 0.95)
			_mx(n, Toon.sphere_mesh(0.2, -1.0, 12, 6), c, Vector3(0.62, 0.3, 0), Vector3.ZERO, 0.3)
			_mx(n, Toon.box_mesh(Vector3(0.2, 0.07, 0.16)), c2, Vector3(0.84, 0.27, 0), Vector3.ZERO, 0.3)
			_mx(n, Toon.sphere_mesh(0.04, -1.0, 6, 3), Toon.INK, Vector3(0.72, 0.38, 0.14), Vector3.ZERO, 0.0, false)
			_mx(n, Toon.cyl_mesh(0.06, 0.06, 0.35, 6), Color("8a8a9a"), Vector3(0.3, 0.32, 0), Vector3(0, 0, 70), 0.0)
		"gumball":
			_mx(n, Toon.box_mesh(Vector3(0.46, 0.28, 0.28)), c, Vector3(0.32, -0.04, 0), Vector3.ZERO, 0.35)
			_mx(n, Toon.cyl_mesh(0.09, 0.11, 0.5, 10), c2, Vector3(0.78, -0.02, 0), Vector3(0, 0, 90), 0.3)
			var globe := MeshInstance3D.new()
			globe.mesh = Toon.sphere_mesh(0.32, -1.0, 12, 6)
			globe.material_override = Toon.flat(Color(0.9, 0.96, 1.0, 0.38))
			globe.position = Vector3(0.34, 0.34, 0)
			n.add_child(globe)
			var gcols := [Color("ff4f7a"), Color("ffd23f"), Color("5ed46a"), Color("4fd8ff"), Color("c870ff")]
			for k in 5:
				var a2 := float(k) * TAU / 5.0
				_mx(n, Toon.sphere_mesh(0.1, -1.0, 8, 4), gcols[k], Vector3(0.34 + cos(a2) * 0.14, 0.3 + sin(a2) * 0.12, (k % 2 - 0.5) * 0.14), Vector3.ZERO, 0.6, false)
		"anvil":
			_mx(n, Toon.box_mesh(Vector3(0.6, 0.18, 0.36)), c2, Vector3(0.42, -0.1, 0), Vector3.ZERO, 0.35)
			_mx(n, Toon.box_mesh(Vector3(0.46, 0.18, 0.28)), c, Vector3(0.45, 0.12, 0), Vector3.ZERO, 0.2)
			_mx(n, Toon.box_mesh(Vector3(0.68, 0.18, 0.34)), c.lightened(0.2), Vector3(0.45, 0.28, 0), Vector3.ZERO, 0.28)
			_mx(n, Toon.cyl_mesh(0.03, 0.1, 0.28, 8), c.lightened(0.2), Vector3(0.88, 0.28, 0), Vector3(0, 0, -90), 0.2)
		"disco":
			_mx(n, Toon.sphere_mesh(0.42, -1.0, 12, 6), c, Vector3(0.5, 0, 0), Vector3.ZERO, 0.7)
			var cols := [Color("ff4fd8"), Color("5af0ff"), Color("ffd23f"), Color("7dff4f")]
			for k in 12:
				var th := float(k) * 2.4
				var ph := float(k % 4) * 0.7 - 1.0
				var d := Vector3(cos(th) * cos(ph), sin(ph), sin(th) * cos(ph)) * 0.42
				_mx(n, Toon.box_mesh(Vector3(0.11, 0.11, 0.11)), cols[k % 4], Vector3(0.5, 0, 0) + d, Vector3(k * 20.0, k * 33.0, 0), 1.0, false)
			_mx(n, Toon.cyl_mesh(0.02, 0.02, 0.4, 4), Color("cccccc"), Vector3(0.5, 0.6, 0), Vector3.ZERO, 0.0, false)
		"nado":
			var jar := MeshInstance3D.new()
			jar.mesh = Toon.cyl_mesh(0.3, 0.3, 0.75, 12)
			jar.material_override = Toon.flat(Color(0.8, 1.0, 0.85, 0.35))
			jar.position = Vector3(0.5, 0, 0)
			n.add_child(jar)
			_mx(n, Toon.cyl_mesh(0.25, 0.04, 0.6, 10), c, Vector3(0.5, 0, 0), Vector3.ZERO, 0.6)
			_mx(n, Toon.cyl_mesh(0.33, 0.33, 0.1, 12), Color("8a8a9a"), Vector3(0.5, 0.42, 0), Vector3.ZERO, 0.0)
		"beam":
			_mx(n, Toon.box_mesh(Vector3(0.6, 0.34, 0.3)), c, Vector3(0.28, 0, 0), Vector3.ZERO, 0.35)
			_mx(n, Toon.box_mesh(Vector3(0.14, 0.34, 0.2)), Color("3a3360"), Vector3(0.05, -0.28, 0), Vector3(0, 0, -15), 0.0)
			_mx(n, Toon.cyl_mesh(0.1, 0.1, 0.55, 10), Color("e8e8f0"), Vector3(0.82, 0.02, 0), Vector3(0, 0, 90), 0.2)
			var rc := [Color("ff4040"), Color("ffd23f"), Color("5af0ff")]
			for k in 3:
				_mx(n, Toon.cyl_mesh(0.15, 0.15, 0.06, 10), rc[k], Vector3(0.68 + k * 0.13, 0.02, 0), Vector3(0, 0, 90), 0.8, false)
			_mx(n, Toon.sphere_mesh(0.13, -1.0, 10, 5), c2, Vector3(1.12, 0.02, 0), Vector3.ZERO, 1.2, false)
			_mx(n, Toon.box_mesh(Vector3(0.3, 0.12, 0.06)), c2, Vector3(0.3, 0.22, 0), Vector3.ZERO, 0.6, false)
	return n
