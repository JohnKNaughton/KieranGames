extends Node
## PILLOW BRAWL (ARENA): a party round for 1-4 humans (+ BOTS up to 4 heroes) on one screen.
##   var Brawl = load("res://scripts/bs_brawl.gd")
##   Brawl.start(main, party, arena := 0, setup := false, mode := "brawl", bots := 0) -> Node
##     setup = true: the SETUP screen first (mode / arena / bots, then START) - the title uses it.
## MODES (MODES[id] = name, win target, score word, hero-on-hero damage):
##   brawl  PILLOW BRAWL: friendly fire (CORE: main.brawl; bs_bullets _brawl_hit, main.explode).
##          A KO = pillow poof + 1 BONK to whoever hit you last (within BONK_MEMORY s).
##   potato HOT POTATO: shots only shove (main.brawl_dmg = 0). One hero holds a ticking goo bomb
##          (number over their head); touch someone to pass it. At 0 the holder pops and every
##          other living hero scores 1.
##   hill   KING OF THE SLOP HILL: friendly fire on; stand ALONE in the glowing zone to score 1 a
##          second. The zone hops to the next of the arena's `hills` every HILL_EVERY s.
## Every mode: 3 hearts (mod max_hp -2), EASY rules (no lives, no continue), ~2 s respawn on the
## farthest pad, ROUND_T s or first to the mode's target. Weapon crates drop in; rides too (not in
## potato). After a round: AWARDS' podium, then the scoreboard: AGAIN / NEW ARENA / MODE / BACK.
## BOTS (BOTS' bs_bot.gd): empty slots filled on the setup screen; marked "BOT" over the head and on
## the scoreboard. bot_goal(hero) tells a bot where to go in potato / hill.
## Hooks (main.emit_hook): "brawl_bonk" {by, target}, "brawl_end" {bonks, kos, winners, arena, mode}.
## Tests: begin(), choose("again" | "new" | "mode" | "back"), state ("setup" | "build" | "intro" |
##   "play" | "awards" | "over"), bonks (= points) / kos (slot -> int), t_left, holder, fuse,
##   hill_rect(), crates_dropped, rides_dropped, end_round(), bot_slots.

const ARENA_PATH := "res://scripts/bs_arena.gd"
const BOT_PATH := "res://scripts/bs_bot.gd"
const LOBBY_PATH := "res://scripts/bs_lobby.gd"
const UI := preload("res://scripts/ui_kit.gd")
const PAUSE := preload("res://scripts/bs_pause.gd")
const ROUND_T := 90.0
const ARENA_X0 := -1.0          # = bs_arena.gd X0 / X1
const ARENA_X1 := 31.0
const INTRO_T := 1.8
const BONK_MEMORY := 5.0
const CRATE_EVERY := 7.0
const RIDE_FIRST := 22.0
const RIDE_EVERY := 30.0
const HILL_EVERY := 20.0
const CRATE_ITEMS := ["heavy", "flame", "laser", "rocket", "spread", "goo", "heart"]
const RIDES := ["slop_camel", "hop_mech", "slop_camel", "hop_mech", "slop_camel"]
const AWARDS_PATH := "res://scripts/bs_awards.gd"
const MODE_IDS := ["brawl", "potato", "hill", "crown", "coins", "titan"]
const MODES := {
	"brawl": {"name": "PILLOW BRAWL", "win": 10, "word": "BONKS", "dmg": 1.0, "tip": "Bonk your buddies!"},
	"potato": {"name": "HOT POTATO", "win": 5, "word": "POINTS", "dmg": 0.0, "tip": "Touch someone to pass the goo bomb!"},
	"hill": {"name": "KING OF THE SLOP HILL", "win": 15, "word": "POINTS", "dmg": 1.0, "tip": "Stand alone in the glowing zone!"},
	"crown": {"name": "GOLDEN SLOP CROWN", "win": 15, "word": "POINTS", "dmg": 1.0, "tip": "Grab the crown & keep it on your head to score!"},
	"coins": {"name": "GOLDEN COIN RUSH", "win": 25, "word": "COINS", "dmg": 1.0, "tip": "Grab coins & rubies — bonk rivals to spill their stash!"},
	"titan": {"name": "SLOP TITAN", "win": 10, "word": "POINTS", "dmg": 1.0, "tip": "Team up to topple the giant 6-heart Titan (+2)! Titan gets +1 per bonk!"},
}
const HOT_RING := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform float flash = 0.0;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = smoothstep(0.45, 0.58, r) * (1.0 - smoothstep(0.88, 1.0, r));
	ALBEDO = mix(vec3(1.0, 0.25, 0.1), vec3(1.0, 0.95, 0.5), flash) * 1.3;
	ALPHA = a * (0.8 + 0.2 * flash);
}
"""
const HILL_RATE := 1.0   # points a second, standing alone in the zone (first to 15 / 13 / 12: rounds of ~50-90 s)
const HILL_GLOW := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.85, 0.25, 1.0);
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = step(0.5, fract((wp.x + wp.z) * 0.9 - TIME * 1.6));
	ALBEDO = mix(col.rgb * 0.75, min(col.rgb * 1.5 + vec3(0.15), vec3(1.4)), s);
}
"""
const HILL_BEAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(1.0, 0.85, 0.25, 1.0);
void fragment() {
	float up = 1.0 - UV.y;
	float edge = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	ALBEDO = col.rgb * 1.2;
	ALPHA = (0.1 + 0.32 * (1.0 - up)) * edge;
}
"""
const MENU := [["again", "AGAIN!"], ["new", "NEW ARENA"], ["mode", "MODE"], ["back", "BACK"]]
const SETUP_ROWS := ["mode", "arena", "bots", "start", "back"]

var main: Node = null
var party: Array = []          # everyone playing (humans + bots)
var humans: Array = []         # the lobby's party
var bot_slots: Array = []
var bots := 0
var mode := "brawl"
var arena := 0
var state := "build"
var t_left := ROUND_T
var bonks := {}                # slot -> points (bonks in PILLOW BRAWL)
var kos := {}
var winners: Array = []
var crates_dropped := 0
var rides_dropped := 0
var menu_sel := 0
var setup_sel := 0
var pads = null
var podium: Control = null     # AWARDS' trophy podium while it's up (state "awards")
var holder: Node = null        # HOT POTATO: who has the bomb
var fuse := 0.0
var pops := 0
var crown_holder: Node = null  # GOLDEN SLOP CROWN: who wears the crown
var titan_holder: Node = null  # SLOP TITAN: the giant 6-heart boss player!

var _t := 0.0                  # round clock (s, counts while not paused)
var _intro := 0.0
var _over_t := 0.0
var _setup_t := 0.0
var _last_by := {}             # slot -> [hero, _t]
var _crate_t := 3.0
var _ride_t := RIDE_FIRST
var _crates: Array = []        # [{n: Node3D, v: float}]
var _rides: Array = []
var _ui: CanvasLayer = null
var _cv: Control = null
var _ray := PhysicsRayQueryParameters3D.new()
var _bomb: Node3D = null
var _bomb_lbl: Label3D = null
var _bomb_wait := 2.0
var _pass_cd := 0.0
var _hill_i := 0
var _hill_t := HILL_EVERY
var _hill_acc := {}
var _hill: Node3D = null
var _hill_mat: ShaderMaterial = null    # pad + posts (glow, marching stripes)
var _hill_beam: ShaderMaterial = null   # the soft light column behind the zone
var _crown: Node3D = null
var _crown_pos := Vector3(15.0, 7.0, 0.0)
var _crown_vel := Vector3.ZERO
var _crown_cd := 0.0
var _crown_dropper: Node = null
var _crown_acc := {}
var _coins: Array = []          # GOLDEN COIN RUSH: [{n: Node3D, p: Vector3, v: Vector3, val: int, life: float}]
var _coin_t := 0.6
var _titan_ring: MeshInstance3D = null
var timer_a := 1.0             # the round timer's fade (down while a hero is behind it)
var _base_y := {}              # KING OF THE SLOP HILL bots: slot -> the y they last stood on
var _flee := {}                # HOT POTATO bots: slot -> [goal Vector2, re-pick at _t]
var _hill_owner := -1          # slot scoring right now, -2 = contested, -1 = empty


static func start(m: Node, p_party: Array, p_arena: int = 0, setup: bool = false, p_mode: String = "brawl", p_bots: int = 0) -> Node:
	var tree := m.get_tree()
	for old in tree.get_nodes_in_group("bs_brawl"):
		if old.has_method("_shutdown"):
			old._shutdown()
	var b = load("res://scripts/bs_brawl.gd").new()
	b.main = m
	b.humans = p_party.duplicate(true)
	b.arena = p_arena
	b.mode = p_mode if MODES.has(p_mode) else "brawl"
	b.bots = clampi(p_bots, 0, 4 - p_party.size())
	m.add_child(b)
	if setup:
		b.bots = 4 - p_party.size() if p_party.size() == 1 else 0
		b.state = "setup"
		b._setup_t = 0.0
	else:
		b.begin()
	return b


func _ready() -> void:
	add_to_group("bs_brawl")
	process_mode = Node.PROCESS_MODE_ALWAYS
	pads = PAUSE.Pads.new()
	_ray.collision_mask = 1 | 2
	_ui = CanvasLayer.new()
	_ui.layer = 40
	add_child(_ui)
	_cv = Control.new()
	_cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cv.draw.connect(_draw_ui)
	_ui.add_child(_cv)
	if main != null:
		main.mission_begun.connect(_on_begun)
		main.hook.connect(_on_hook)


static func arena_count() -> int:
	return (load("res://scripts/bs_arena.gd").ARENAS as Array).size()


## Build the party (humans + bots in the free slots) and the arena.
func begin() -> void:
	bots = clampi(bots, maxi(0, 2 - humans.size()), 4 - humans.size())
	party = humans.duplicate(true)
	bot_slots = []
	var used := {}
	for e in humans:
		used[int(e.get("slot", 0))] = true
	var roster: Array = load(LOBBY_PATH).load_roster() if ResourceLoader.exists(LOBBY_PATH) else []
	var n := 0
	for s in 4:
		if n >= bots:
			break
		if used.has(s):
			continue
		var hid := ""
		if not roster.is_empty():
			hid = str((roster[(s * 3 + randi() % roster.size()) % roster.size()] as Dictionary).get("id", ""))
		party.append({"slot": s, "device": 100 + s, "hero": hid, "color": main.SLOT_COLORS[s], "bot": true})
		bot_slots.append(s)
		n += 1
	party.sort_custom(func(a, b): return int(a["slot"]) < int(b["slot"]))
	_load_arena()


func _load_arena() -> void:
	state = "build"
	_clear_drops()
	main.paused = false
	for nm in ["BsFeats", "BsMutators"]:   # a finished run's feat tracker / mutators must not see the brawl
		var old := main.get_node_or_null(nm)
		if old != null:
			main.remove_child(old)
			old.queue_free()
	main.reset_mods()
	main.mods["max_hp"] = -2   # 3 hearts: a KO takes a few hits
	main.set_meta("brawl_arena", arena)
	main.start_run_script(party, "easy", ARENA_PATH)
	main.brawl = true
	main.brawl_dmg = float(MODES[mode]["dmg"])


func _is_ours() -> bool:
	if main == null or not is_instance_valid(main):
		return false
	var ms = main.get("mission")
	if ms == null or not is_instance_valid(ms):
		return false
	var sc = (ms as Node).get_script()
	return sc != null and str(sc.resource_path) == ARENA_PATH


func _on_begun(_idx: int = 0) -> void:
	if not _is_ours():
		_shutdown()
		return
	main.brawl = true
	main.brawl_dmg = float(MODES[mode]["dmg"])
	_attach_bots()
	_reset_round()


func _attach_bots() -> void:
	for p in main.players:
		if not bot_slots.has(int(p.slot)):
			continue
		if p.get_node_or_null("Bot") == null and ResourceLoader.exists(BOT_PATH):
			var bot = load(BOT_PATH).attach(main, p)
			bot.use_rides = mode != "potato"
		var tg = p.get("tag")
		if tg is Label3D:
			(tg as Label3D).text = "BOT %d\n▼" % (int(p.slot) + 1)   # which slot (bs_tags fans them out)


func is_bot(p: Node) -> bool:
	return p != null and bot_slots.has(int(p.slot))


## Fresh round in the arena that's already built.
func _reset_round() -> void:
	_clear_drops()
	if main.bullets != null:
		main.bullets.clear()
	main.paused = false
	bonks = {}
	kos = {}
	winners = []
	_last_by = {}
	t_left = ROUND_T
	_t = 0.0
	_intro = INTRO_T
	_crate_t = 3.0
	_ride_t = RIDE_FIRST
	crates_dropped = 0
	rides_dropped = 0
	podium = null
	holder = null
	fuse = 0.0
	pops = 0
	_bomb_wait = 1.0
	_pass_cd = 0.0
	_hill_i = 0
	_hill_t = HILL_EVERY
	_hill_acc = {}
	_hill_owner = -1
	crown_holder = null
	_crown_pos = Vector3(15.0, 7.5, 0.0)
	_crown_vel = Vector3.ZERO
	_crown_cd = 0.0
	_crown_dropper = null
	_crown_acc = {}
	_clear_coins()
	_coin_t = 0.5
	_clear_titan()
	_mode_props()
	if ResourceLoader.exists(AWARDS_PATH):
		load(AWARDS_PATH).begin(main, party)   # AWARDS' stat tracker for this round
	if main.cam != null and main.cam.has_method("snap_lock"):
		main.cam.snap_lock(ax0(), ax1())   # before placing: heroes are kept on screen
	var ms = main.mission
	var pl: Array = (ms.get("pads") as Array) if ms.get("pads") is Array else [ms.spawn]
	var order := [0, 1, 4, 5, 2, 3, 6]
	var i := 0
	for p in main.players:
		var sl := int(p.slot)
		bonks[sl] = 0
		kos[sl] = 0
		var pad: Vector3 = pl[order[i % order.size()] % pl.size()]
		i += 1
		if not p.alive:
			p.respawn_drop()
		if p.in_vehicle != null and p.has_method("exit_vehicle"):
			p.exit_vehicle(false)
		_place(p, pad)
		p.hp = p.max_hp
		p.score = 0
		p.weapon = "pistol"
		p.ammo = -1
		p.invuln = maxf(float(p.invuln), INTRO_T + 0.5)
		p.facing = 1 if pad.x < 15.0 else -1
	state = "intro"


func _place(p: Node, pad: Vector3) -> void:
	p.global_position = pad + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	p.set("cam_y", pad.y)
	p.set("plat", null)


func _physics_process(dt: float) -> void:
	if main == null or not is_instance_valid(main):
		queue_free()
		return
	if state == "setup":
		_setup_t += dt
		var sh = main.get("shell")
		if _setup_t > 0.5 and sh != null and is_instance_valid(sh) and not (str(sh.get("state")) in ["run", "paused"]):
			_shutdown()   # the shell left (e.g. quit from its pause menu): don't linger over the title
		return
	if state != "build" and not _is_ours():
		_shutdown()
		return
	if state != "build" and main.cam != null and not bool(main.cam.locked):
		main.cam.lock(ax0(), ax1())   # the whole arena on one screen
	if state == "awards":
		main.paused = true
		return
	if state == "over":
		if not main.paused and _over_t > 0.3:
			main.paused = true   # (a pause menu closed over the scoreboard)
		_over_t += dt
		return
	if state == "build" or main.paused:
		return
	if state == "intro":
		_intro -= dt
		if _intro <= 0.0:
			state = "play"
			main.play_sfx("horn_start")
		return
	_t += dt
	if t_left > 10.0 and t_left - dt <= 10.0:
		main.play_sfx("sudden_death")   # AUDIO: the last-10-seconds sting
	t_left = maxf(0.0, t_left - dt)
	match mode:
		"potato":
			_potato_step(dt)
		"hill":
			_hill_step(dt)
		"crown":
			_crown_step(dt)
		"coins":
			_coins_step(dt)
		"titan":
			_titan_step(dt)
	for p in main.players:
		p.score = int(bonks.get(int(p.slot), 0))
	_crate_step(dt)
	if mode != "potato":
		_ride_step(dt)
	var top := 0
	for k in bonks:
		top = maxi(top, int(bonks[k]))
	if t_left <= 0.0 or top >= win_target():
		end_round()


## Who drives the setup screen / scoreboard: the humans' devices still present, else
## (QA5 L-4/L-5: their pads unplugged) any plugged-in pad plus the keyboard (main.menu_devices).
func _devs() -> Array:
	var devs: Array = []
	for e in humans:
		devs.append(int(e.get("device", -1)))
	if devs.is_empty():
		devs.append(-1)
	if main != null and is_instance_valid(main) and main.has_method("menu_devices"):
		return main.menu_devices(devs)
	return devs


func _process(delta: float) -> void:
	pads.poll(delta)
	# the flow's pause menu is up (it lives on a lower layer): hide our screens and leave
	# the input to it (QA5: the setup screen covered the menu and read the same keys)
	var sh = main.get("shell") if main != null and is_instance_valid(main) else null
	var flow_paused: bool = sh != null and is_instance_valid(sh) and str(sh.get("state")) == "paused"
	if _ui != null:
		_ui.visible = not flow_paused
	if flow_paused:
		return
	if _cv != null and (state == "intro" or state == "play"):
		var tvs := _cv.get_viewport_rect().size
		timer_a = move_toward(timer_a, 0.3 if timer_blocked(timer_rect(tvs), tvs) else 1.0, 0.08)   # per frame: hitstop scales delta
	if _cv != null:
		_cv.queue_redraw()
	if state == "setup":
		_setup_input()
		return
	if state != "over" or _over_t < 1.0:
		return
	var devs := _devs()
	if pads.any_p("left", devs) != -99 or pads.any_p("up", devs) != -99:
		menu_sel = (menu_sel - 1 + MENU.size()) % MENU.size()
		main.play_sfx("ui_move")
	elif pads.any_p("right", devs) != -99 or pads.any_p("down", devs) != -99:
		menu_sel = (menu_sel + 1) % MENU.size()
		main.play_sfx("ui_move")
	elif pads.any_p("ok", devs) != -99:
		main.play_sfx("ui_ok")
		choose(str(MENU[menu_sel][0]))


# ------------------------------------------------------------------ setup screen

func _setup_input() -> void:
	if _setup_t < 0.3:
		return
	var devs := _devs()
	var row: String = SETUP_ROWS[setup_sel]
	if pads.any_p("up", devs) != -99:
		setup_sel = (setup_sel - 1 + SETUP_ROWS.size()) % SETUP_ROWS.size()
		main.play_sfx("ui_move")
	elif pads.any_p("down", devs) != -99:
		setup_sel = (setup_sel + 1) % SETUP_ROWS.size()
		main.play_sfx("ui_move")
	elif pads.any_p("left", devs) != -99:
		setup_change(row, -1)
	elif pads.any_p("right", devs) != -99:
		setup_change(row, 1)
	elif pads.any_p("back", devs) != -99:
		choose("back")
	elif pads.any_p("ok", devs) != -99:
		main.play_sfx("ui_ok")
		if row == "start":
			begin()
		elif row == "back":
			choose("back")
		else:
			setup_change(row, 1)


func _input(event: InputEvent) -> void:
	if _ui == null or not _ui.visible or _cv == null:
		return
	var vs := _cv.get_viewport_rect().size
	if state == "setup" and _setup_t >= 0.3:
		var w := 900.0
		var x0 := vs.x * 0.5 - w * 0.5
		if event is InputEventMouseMotion:
			var mp: Vector2 = (event as InputEventMouseMotion).position
			var y := 200.0
			for i in SETUP_ROWS.size():
				var rr := Rect2(x0, y, w, 82.0)
				if rr.has_point(mp):
					if setup_sel != i:
						setup_sel = i
						main.play_sfx("ui_move")
					break
				y += (148.0 if SETUP_ROWS[i] == "mode" else 98.0)
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = (event as InputEventMouseButton).position
			var y := 200.0
			for i in SETUP_ROWS.size():
				var rr := Rect2(x0, y, w, 82.0)
				if rr.has_point(mp):
					setup_sel = i
					var row: String = SETUP_ROWS[i]
					if row == "start":
						main.play_sfx("ui_ok")
						begin()
					elif row == "back":
						choose("back")
					else:
						var step_d := -1 if mp.x < x0 + w * 0.58 else 1
						setup_change(row, step_d)
					get_viewport().set_input_as_handled()
					break
				y += (148.0 if SETUP_ROWS[i] == "mode" else 98.0)
	elif state == "over" and _over_t >= 1.0:
		var w2 := 820.0
		var n_rows: int = (main.players as Array).size() if main != null else 4
		var h2 := 250.0 + float(n_rows) * 74.0
		var r2 := Rect2(vs.x * 0.5 - w2 * 0.5, vs.y * 0.5 - h2 * 0.5, w2, h2)
		var mx := r2.position.x + 30.0
		var mw := (w2 - 60.0) / float(MENU.size())
		if event is InputEventMouseMotion:
			var mp2: Vector2 = (event as InputEventMouseMotion).position
			for i in MENU.size():
				var br := Rect2(mx + i * mw + 6.0, r2.end.y - 92.0, mw - 12.0, 60.0)
				if br.has_point(mp2):
					if menu_sel != i:
						menu_sel = i
						main.play_sfx("ui_move")
					break
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mp2: Vector2 = (event as InputEventMouseButton).position
			for i in MENU.size():
				var br := Rect2(mx + i * mw + 6.0, r2.end.y - 92.0, mw - 12.0, 60.0)
				if br.has_point(mp2):
					menu_sel = i
					main.play_sfx("ui_ok")
					choose(str(MENU[i][0]))
					get_viewport().set_input_as_handled()
					break


## Setup screen: step a row's value (mode / arena / bots).
func setup_change(row: String, d: int) -> void:
	match row:
		"mode":
			mode = MODE_IDS[(MODE_IDS.find(mode) + d + MODE_IDS.size()) % MODE_IDS.size()]
		"arena":
			arena = (arena + d + arena_count()) % arena_count()
		"bots":
			var lo := maxi(0, 2 - humans.size())
			var hi := 4 - humans.size()
			bots = lo + (bots - lo + d + (hi - lo + 1)) % (hi - lo + 1) if hi >= lo else 0
		_:
			return
	main.play_sfx("ui_move")


# ------------------------------------------------------------------ round end

## End the round now: freeze the arena and show the podium, then the scoreboard.
func end_round() -> void:
	if state == "over" or state == "awards":
		return
	state = "over"
	_over_t = 0.0
	menu_sel = 0
	_drop_bomb()
	if mode == "potato":
		_potato_tags()   # the holder's tag back to plain
	var top := -1
	for k in bonks:
		top = maxi(top, int(bonks[k]))
	winners = []
	for k in bonks:
		if int(bonks[k]) == top:
			winners.append(int(k))
	main.paused = true
	main.play_sfx("horn_end")
	main.emit_hook("brawl_end", {"bonks": bonks.duplicate(), "kos": kos.duplicate(), "winners": winners.duplicate(), "arena": arena, "mode": mode})
	_show_awards()


## AWARDS' podium (Pillow Champ & co.) first; ✕ there brings up the scoreboard.
func _show_awards() -> void:
	if not ResourceLoader.exists(AWARDS_PATH):
		return
	var A = load(AWARDS_PATH)
	var rows: Array = []
	var trk = A.tracker(main)
	if trk != null and trk.has_method("result"):
		rows = (trk.result() as Dictionary).get("players", [])
	var have := {}
	for r in rows:
		have[int(r.get("slot", -1))] = r
	var out: Array = []
	for p in main.players:
		var sl := int(p.slot)
		var r: Dictionary = (have[sl] as Dictionary).duplicate(true) if have.has(sl) else A.blank_stats(sl, str(p.hero_id), p.color)
		r["slot"] = sl
		r["color"] = p.color
		r["bonks"] = int(bonks.get(sl, 0))
		r["kos"] = int(kos.get(sl, 0))
		r["score"] = int(bonks.get(sl, 0))
		r["tag"] = _tag(sl)   # "BOT 2" on the podium card, like the head tags and scoreboard
		out.append(r)
	state = "awards"
	podium = A.show(self, {"mode": "brawl", "players": out}, pads, _awards_done)


func _close_podium() -> void:
	if podium != null and is_instance_valid(podium):
		var lay := podium.get_parent()
		if lay != null and lay.name == "BsAwardsLayer":
			lay.queue_free()
		else:
			podium.queue_free()
	podium = null


func _awards_done() -> void:
	podium = null
	if state == "awards":
		state = "over"
		_over_t = 0.0


func choose(c: String) -> void:
	_close_podium()
	match c:
		"again":
			_reset_round()
		"new":
			arena = (arena + 1) % arena_count()
			_load_arena()
		"mode":
			state = "setup"
			setup_sel = 0
			_setup_t = 0.0
		"back":
			var sh = main.get("shell")
			_shutdown()
			if sh != null and is_instance_valid(sh) and sh.has_method("end_run") and sh.has_method("show_title"):
				sh.end_run(sh.show_title, true)
			else:
				main.quit_to_bioslop_title()


## Leave brawl mode (campaign rules back) and go away.
func _shutdown() -> void:
	if is_queued_for_deletion():
		return
	_close_podium()
	_clear_drops()
	_clear_titan()
	if main != null and is_instance_valid(main):
		for p in main.players:
			var bt = p.get_node_or_null("Bot") if is_instance_valid(p) else null
			if bt != null:
				bt.queue_free()   # (releases its fake keys)
		main.brawl = false
		main.brawl_dmg = 1.0
		main.reset_mods()
		if state == "over" or state == "setup":
			main.paused = false
		if main.has_meta("brawl_arena"):
			main.remove_meta("brawl_arena")
		if main.mission_begun.is_connected(_on_begun):
			main.mission_begun.disconnect(_on_begun)
		if main.hook.is_connected(_on_hook):
			main.hook.disconnect(_on_hook)
	state = "build"
	queue_free()


# ------------------------------------------------------------------ bonks

func _hero_of(n) -> Node:
	if n == null or not (n is Node) or not is_instance_valid(n):
		return null
	if (n as Node).is_in_group("bs_player"):
		return n
	if (n as Node).has_method("driver"):
		var d = n.driver()
		if d is Node and is_instance_valid(d):
			return d
	return null


func _on_hook(nm: String, d: Dictionary) -> void:
	if state != "play" and state != "intro":
		return
	var p = d.get("player")
	if p == null or not is_instance_valid(p):
		return
	var sl := int(p.slot)
	match nm:
		"hurt":
			var att := _hero_of(d.get("from"))
			if att != null and att != p:
				_last_by[sl] = [att, _t]
			if mode == "crown" and p == crown_holder and _crown_cd <= 0.0:
				var push_dir := 1.0 if (att == null or (p as Node3D).global_position.x >= (att as Node3D).global_position.x) else -1.0
				_drop_crown(p, Vector3(push_dir * 6.5, 9.2, 0.0))
		"down":
			kos[sl] = int(kos.get(sl, 0)) + 1
			var at: Vector3 = (p as Node3D).global_position + Vector3(0, 1.0, 0.5)
			if main.fx != null:
				main.fx.puff(at, Color(1, 1, 1), 14)   # the pillow poof: feathers everywhere
				main.fx.puff(at + Vector3(0, 0.6, 0), Color(1.0, 0.92, 0.96), 8)
			main.play_sfx("pillow_poof", at)
			var lb = _last_by.get(sl, null)
			_last_by.erase(sl)
			if mode != "potato" and lb is Array and is_instance_valid(lb[0]) and _t - float(lb[1]) <= BONK_MEMORY:
				var att2: Node = lb[0]
				var asl := int(att2.slot)
				if mode == "brawl":
					bonks[asl] = int(bonks.get(asl, 0)) + 1
					att2.score = int(bonks[asl])
				elif mode == "titan":
					if p == titan_holder:
						bonks[asl] = int(bonks.get(asl, 0)) + 2
						att2.score = int(bonks[asl])
						if main.fx != null:
							main.fx.text((att2 as Node3D).global_position + Vector3(0, 3.0, 0), "TITAN SLAIN! +2", Color("ffd23f"), 1.35)
							main.fx.confetti((att2 as Node3D).global_position + Vector3(0, 1.4, 0), 18)
						_set_titan(att2)
					elif att2 == titan_holder:
						bonks[asl] = int(bonks.get(asl, 0)) + 1
						att2.score = int(bonks[asl])
						if main.fx != null:
							main.fx.text((att2 as Node3D).global_position + Vector3(0, 3.4, 0), "TITAN SMASH! +1", Color("ff4f6a"), 1.25)
				if main.fx != null and mode != "titan":
					main.fx.text((att2 as Node3D).global_position + Vector3(0, 2.6, 0), "BONK! +1" if mode == "brawl" else "BONK!", att2.color, 1.2)
				main.play_sfx("bonk_point", (att2 as Node3D).global_position)
				main.emit_hook("brawl_bonk", {"by": att2, "target": p})
			elif mode == "titan" and p == titan_holder:
				_clear_titan()
			if p == holder:
				_drop_bomb()
			if p == crown_holder:
				_drop_crown(p, Vector3(randf_range(-4.5, 4.5), 9.5, 0.0))
			if mode == "coins":
				var cur_c := int(bonks.get(sl, 0))
				var spill := mini(6, cur_c / 2)
				if spill > 0:
					bonks[sl] = cur_c - spill
					p.score = int(bonks[sl])
					for _si in spill:
						_spawn_coin(at + Vector3(0.0, 0.5, 0.0), Vector3(randf_range(-7.5, 7.5), randf_range(6.5, 11.5), 0.0), 1, p)
					if main.fx != null:
						main.fx.text(at + Vector3(0.0, 2.0, 0.0), "-%d COINS!" % spill, Color("ffd23f"), 1.1)
		"respawn":
			_place(p, _best_pad(p))


## The spawn pad farthest from every other living hero.
func _best_pad(me: Node) -> Vector3:
	var ms = main.mission
	var pl: Array = (ms.get("pads") as Array) if ms.get("pads") is Array else [ms.spawn]
	var best: Vector3 = pl[0]
	var best_d := -1.0
	for pad in pl:
		var dmin := 1e9
		for q in main.players:
			if q == me or not q.alive:
				continue
			dmin = minf(dmin, (q as Node3D).global_position.distance_to(pad))
		if dmin > best_d:
			best_d = dmin
			best = pad
	return best


func _living() -> Array:
	var out: Array = []
	for q in main.players:
		if q.alive:
			out.append(q)
	return out


# ------------------------------------------------------------------ modes

## Build the mode's props in the arena (the bomb, the hill zone).
func _mode_props() -> void:
	if _bomb != null and is_instance_valid(_bomb):
		_bomb.queue_free()
	_bomb = null
	if _hill != null and is_instance_valid(_hill):
		_hill.queue_free()
	_hill = null
	if _crown != null and is_instance_valid(_crown):
		_crown.queue_free()
	_crown = null
	if _titan_ring != null and is_instance_valid(_titan_ring):
		_titan_ring.queue_free()
	_titan_ring = null
	var ms = main.mission
	if mode == "potato":
		_bomb = Node3D.new()
		_bomb.name = "PotatoBomb"
		ms.add_child(_bomb)
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.38
		sm.height = 0.76
		ball.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("3c9a2a")
		mat.emission_enabled = true
		mat.emission = Color("7dff4f")
		mat.emission_energy_multiplier = 0.6
		ball.material_override = mat
		ball.name = "Ball"
		_bomb.add_child(ball)
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 0.1
		cm.height = 0.35
		cap.mesh = cm
		cap.position = Vector3(0.18, 0.55, 0)
		cap.rotation_degrees = Vector3(0, 0, -25)
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color("ffd23f")
		fm.emission_enabled = true
		fm.emission = Color("ffb03a")
		cap.material_override = fm
		_bomb.add_child(cap)
		_bomb_lbl = Label3D.new()
		_bomb_lbl.font_size = 120
		_bomb_lbl.outline_size = 24
		_bomb_lbl.pixel_size = 0.01
		_bomb_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bomb_lbl.no_depth_test = true
		_bomb_lbl.render_priority = 6
		_bomb_lbl.outline_render_priority = 5
		_bomb_lbl.modulate = Color("fff3a0")
		_bomb_lbl.outline_modulate = Color(0.1, 0.07, 0.13)
		_bomb_lbl.position = Vector3(0, 3.0, 0)   # well above the P#/BOT tag
		_bomb.add_child(_bomb_lbl)
		_bomb_lbl.visible = false   # QA3 C8: the fuse count lives in the holder's own tag now
		# a big flashing hot ring on the floor under the holder (top_level: it stays on the floor)
		var hr := MeshInstance3D.new()
		hr.name = "HotRing"
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.6, 2.2)
		hr.mesh = pm
		var rsh := Shader.new()
		rsh.code = HOT_RING
		var rm := ShaderMaterial.new()
		rm.shader = rsh
		rm.render_priority = 2
		hr.material_override = rm
		hr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hr.top_level = true
		_bomb.add_child(hr)
		_bomb.visible = false
	elif mode == "hill":
		# a glowing pad with marching stripes, two light posts and a soft light column behind,
		# all tinted to whoever holds it; a small "HILL" on the pad's front edge
		_hill = Node3D.new()
		_hill.name = "SlopHill"
		ms.add_child(_hill)
		var sh := Shader.new()
		sh.code = HILL_GLOW
		_hill_mat = ShaderMaterial.new()
		_hill_mat.shader = sh
		var sh2 := Shader.new()
		sh2.code = HILL_BEAM
		_hill_beam = ShaderMaterial.new()
		_hill_beam.shader = sh2
		for nm in ["Pad", "PostL", "PostR"]:
			var mi := MeshInstance3D.new()
			mi.name = nm
			mi.mesh = BoxMesh.new()
			mi.material_override = _hill_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hill.add_child(mi)
		var beam := MeshInstance3D.new()
		beam.name = "Beam"
		beam.mesh = QuadMesh.new()
		beam.material_override = _hill_beam
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hill.add_child(beam)
		var lbl := Label3D.new()
		lbl.name = "Label"
		lbl.text = "HILL"
		lbl.font_size = 64
		lbl.outline_size = 16
		lbl.pixel_size = 0.0085
		lbl.modulate = Color("fff3a0")
		lbl.outline_modulate = Color(0.1, 0.07, 0.13)
		lbl.no_depth_test = true
		lbl.render_priority = 3
		lbl.outline_render_priority = 2
		_hill.add_child(lbl)
		_set_hill_col(Color(1.0, 0.85, 0.25))
		_place_hill()
	elif mode == "crown":
		_crown = Node3D.new()
		_crown.name = "SlopCrown"
		ms.add_child(_crown)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color("ffd23f")
		gmat.metallic = 0.55
		gmat.roughness = 0.25
		gmat.emission_enabled = true
		gmat.emission = Color("ffb81c")
		gmat.emission_energy_multiplier = 0.55
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.42
		bm.bottom_radius = 0.36
		bm.height = 0.34
		band.mesh = bm
		band.material_override = gmat
		_crown.add_child(band)
		for k in 5:
			var ang := float(k) * TAU / 5.0
			var sp := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.03
			sm.bottom_radius = 0.12
			sm.height = 0.32
			sp.mesh = sm
			sp.position = Vector3(cos(ang) * 0.34, 0.28, sin(ang) * 0.34)
			sp.material_override = gmat
			_crown.add_child(sp)
			var gem := MeshInstance3D.new()
			var gm := SphereMesh.new()
			gm.radius = 0.08
			gm.height = 0.16
			gem.mesh = gm
			gem.position = Vector3(cos(ang) * 0.34, 0.44, sin(ang) * 0.34)
			var jmat := StandardMaterial3D.new()
			jmat.albedo_color = Color("ff3b6b") if k % 2 == 0 else Color("5af0ff")
			jmat.emission_enabled = true
			jmat.emission = jmat.albedo_color
			jmat.emission_energy_multiplier = 0.9
			gem.material_override = jmat
			_crown.add_child(gem)
		_crown_pos = Vector3((ax0() + ax1()) * 0.5, 7.2, 0.0)
		_crown.global_position = _crown_pos
	elif mode == "titan":
		_titan_ring = MeshInstance3D.new()
		_titan_ring.name = "TitanRing"
		var pm_t := PlaneMesh.new()
		pm_t.size = Vector2(4.4, 2.6)
		_titan_ring.mesh = pm_t
		var rsh_t := Shader.new()
		rsh_t.code = HOT_RING
		var rm_t := ShaderMaterial.new()
		rm_t.shader = rsh_t
		rm_t.render_priority = 2
		_titan_ring.material_override = rm_t
		_titan_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_titan_ring.visible = false
		ms.add_child(_titan_ring)


func _set_hill_col(c: Color) -> void:
	if _hill_mat != null:
		_hill_mat.set_shader_parameter("col", c)
	if _hill_beam != null:
		_hill_beam.set_shader_parameter("col", c)
	if _hill != null and _hill.get_node_or_null("Label") != null:
		(_hill.get_node("Label") as Label3D).modulate = c.lightened(0.35)


func hill_rect() -> Rect2:
	var hs: Array = main.mission.get("hills") if main.mission.get("hills") is Array else []
	if hs.is_empty():
		return Rect2(12, 0, 6, 3)
	return hs[_hill_i % hs.size()]


func _place_hill() -> void:
	if _hill == null:
		return
	var r := hill_rect()
	var w := r.size.x
	var h := r.size.y
	_hill.position = Vector3(r.get_center().x, r.position.y, 0)   # origin = the floor, mid-zone
	var parts := {
		"Pad": [Vector3(w, 0.14, 2.2), Vector3(0, 0.07, 0)],
		"PostL": [Vector3(0.16, h, 0.16), Vector3(-w * 0.5, h * 0.5, 0.9)],
		"PostR": [Vector3(0.16, h, 0.16), Vector3(w * 0.5, h * 0.5, 0.9)],
	}
	for nm in parts.keys():
		var mi: MeshInstance3D = _hill.get_node(nm)
		(mi.mesh as BoxMesh).size = parts[nm][0]
		mi.position = parts[nm][1]
	var beam: MeshInstance3D = _hill.get_node("Beam")
	(beam.mesh as QuadMesh).size = Vector2(w, h)
	beam.position = Vector3(0, h * 0.5, -1.0)
	# the "HILL" word sits on the pad's front edge, just under the floor line: under every
	# hero's feet, so it never meets the tag row or hit words (QA3 C6)
	(_hill.get_node("Label") as Label3D).position = Vector3(0, -0.28, 1.2)


func _hill_step(dt: float) -> void:
	_hill_t -= dt
	if _hill_t <= 0.0:
		_hill_t = HILL_EVERY
		_hill_i += 1
		_place_hill()
		var r := hill_rect()
		if main.fx != null:
			main.fx.text(Vector3(r.get_center().x, r.end.y + 1.5, 1), "THE HILL MOVED!", Color("fff3a0"), 1.4)
		main.play_sfx("alarm")
	var zone := hill_rect().grow(0.2)
	var inside: Array = []
	for q in main.players:
		if q.alive and zone.has_point((q.bs_box() as Rect2).get_center()):
			inside.append(q)
	var col := Color(1.0, 0.85, 0.25)
	if inside.size() == 1:
		var q = inside[0]
		var sl := int(q.slot)
		_hill_acc[sl] = float(_hill_acc.get(sl, 0.0)) + dt * HILL_RATE
		var before := int(bonks.get(sl, 0))
		bonks[sl] = int(floor(float(_hill_acc[sl])))
		if int(bonks[sl]) > before:
			main.play_sfx("coin", (q as Node3D).global_position)
		_hill_owner = sl
		col = Color(q.color.r, q.color.g, q.color.b)
	elif inside.size() > 1:
		_hill_owner = -2
		col = Color(0.85, 0.85, 0.9)
	else:
		_hill_owner = -1
	_set_hill_col(col)


## HOT POTATO: 0..1, blinking faster as the fuse runs down.
func _hot_flash() -> float:
	return 0.5 + 0.5 * sin(_t * (6.0 + 14.0 / maxf(fuse, 0.6)))


## HOT POTATO: the holder's head tag carries the fuse ("BOT 2 ●4") and flashes hot;
## everyone else's tag is back to plain.
func _potato_tags() -> void:
	for q in main.players:
		var tg = q.get("tag")
		if not (tg is Label3D):
			continue
		var lb: Label3D = tg
		var sl := int(q.slot)
		var want := "%s\n▼" % _tag(sl)
		if q == holder and holder != null and state == "play":
			want = "%s ●%d\n▼" % [_tag(sl), int(ceil(fuse))]
			lb.modulate = Color(q.color).lerp(Color("ff3a2a") if fuse < 3.0 else Color("fff3a0"), _hot_flash())
		else:
			lb.modulate = (q.color as Color).lightened(0.15)
		var up: String = str(lb.get_meta("tag_up")) if lb.has_meta("tag_up") else lb.text
		if up != want:
			lb.text = want   # bs_tags picks the new text up (and flips it under the feet if needed)


func _potato_step(dt: float) -> void:
	_potato_tags()
	if holder == null or not is_instance_valid(holder) or not holder.alive:
		holder = null
		if _bomb != null:
			_bomb.visible = false
		_bomb_wait -= dt
		if _bomb_wait <= 0.0:
			var alive := _living()
			if alive.size() >= 2:
				holder = alive[randi() % alive.size()]
				fuse = randf_range(9.0, 14.0)
				_pass_cd = 1.0
				main.play_sfx("alarm")
				if main.fx != null:
					main.fx.text((holder as Node3D).global_position + Vector3(0, 3.4, 0), "HOT POTATO!", Color("7dff4f"), 1.4)
		return
	fuse -= dt
	_pass_cd -= dt
	if _pass_cd <= 0.0:
		var hb: Rect2 = (holder.bs_box() as Rect2).grow(0.25)
		for q in main.players:
			if q == holder or not q.alive:
				continue
			if hb.intersects(q.bs_box()):
				holder = q
				_pass_cd = 0.8
				main.play_sfx("pickup", (q as Node3D).global_position)
				if main.fx != null:
					main.fx.text((q as Node3D).global_position + Vector3(0, 3.4, 0), "PASS!", q.color, 0.9)
				break
	if _bomb != null:
		_bomb.visible = true
		_bomb.global_position = (holder as Node3D).global_position + Vector3(0.55 * float(holder.facing), 1.0, 0.75)   # in the hand
		var k := 1.0 + 0.25 * absf(sin(_t * (4.0 + 10.0 / maxf(fuse, 0.6))))
		(_bomb.get_node("Ball") as Node3D).scale = Vector3.ONE * k
		_bomb_lbl.position = Vector3(-0.55 * float(holder.facing), 3.0, 0)   # centred over the holder, above the tag
		_bomb_lbl.text = str(int(ceil(fuse)))
		_bomb_lbl.modulate = Color("ff5a7a") if fuse < 3.0 else Color("fff3a0")
		var hr: MeshInstance3D = _bomb.get_node("HotRing")
		var rg = holder.get("ring")
		var gp: Vector3 = (rg as Node3D).global_position if rg is Node3D and (rg as Node3D).visible else (holder as Node3D).global_position + Vector3(0, 0.05, 0)
		hr.global_position = gp + Vector3(0, 0.01, 0)
		hr.set_instance_shader_parameter("flash", _hot_flash())
	if fuse <= 0.0:
		_pop()


## HOT POTATO: the holder pops; everyone else alive scores 1.
func _pop() -> void:
	var h = holder
	holder = null
	_bomb_wait = 2.5
	pops += 1
	if _bomb != null:
		_bomb.visible = false
	var at: Vector3 = (h as Node3D).global_position + Vector3(0, 1.0, 0.5)
	if main.fx != null:
		main.fx.goo(at, 24, Color("7dff4f"))
		main.fx.text(at + Vector3(0, 2.2, 0), "SPLAT!", Color("7dff4f"), 1.4)
	main.play_sfx("boom_m", at)
	for q in main.players:
		if q != h and q.alive:
			bonks[int(q.slot)] = int(bonks.get(int(q.slot), 0)) + 1
	if h.alive:
		h.invuln = 0.0
		h.hp = 1
		h.bs_hit(1.0, at, "potato", null)   # pops them (the "down" hook adds the KO)


func _drop_bomb() -> void:
	holder = null
	if _bomb != null and is_instance_valid(_bomb):
		_bomb.visible = false


func _drop_crown(who: Node, vel: Vector3) -> void:
	crown_holder = null
	_crown_dropper = who
	_crown_cd = 0.75
	if who != null and is_instance_valid(who):
		_crown_pos = (who as Node3D).global_position + Vector3(0.0, 2.0, 0.0)
	_crown_vel = vel
	main.play_sfx("spring_boing", _crown_pos)
	if main.fx != null:
		main.fx.text(_crown_pos + Vector3(0, 1.0, 0), "CROWN LOOSE!", Color("ffd23f"), 1.2)
		main.fx.confetti(_crown_pos, 10)


func _crown_step(dt: float) -> void:
	if _crown == null or not is_instance_valid(_crown):
		return
	_crown_cd = maxf(0.0, _crown_cd - dt)
	if crown_holder != null and (not is_instance_valid(crown_holder) or not crown_holder.alive):
		_drop_crown(crown_holder, Vector3(0.0, 7.0, 0.0))
	if crown_holder != null and is_instance_valid(crown_holder):
		var hp3: Vector3 = (crown_holder as Node3D).global_position
		_crown_pos = hp3 + Vector3(0.0, 2.2 + sin(_t * 7.0) * 0.08, 0.0)
		_crown.global_position = _crown_pos
		_crown.rotation.y += dt * 3.0
		_crown.rotation.z = sin(_t * 6.0) * 0.1
		var sl := int(crown_holder.slot)
		_crown_acc[sl] = float(_crown_acc.get(sl, 0.0)) + dt * 1.25
		var before := int(bonks.get(sl, 0))
		bonks[sl] = int(floor(float(_crown_acc[sl])))
		if int(bonks[sl]) > before:
			main.play_sfx("coin", hp3)
			if main.fx != null:
				main.fx.spark(_crown_pos, Color("ffd23f"))
		return
	# loose crown physics + bounce
	_crown_vel.y -= 15.0 * dt
	var nxt := _crown_pos + _crown_vel * dt
	var lx := ax0() + 1.2
	var rx := ax1() - 1.2
	if nxt.x < lx:
		nxt.x = lx
		_crown_vel.x = absf(_crown_vel.x) * 0.65
	elif nxt.x > rx:
		nxt.x = rx
		_crown_vel.x = -absf(_crown_vel.x) * 0.65
	if _crown_vel.y < 0.0:
		_ray.from = _crown_pos + Vector3(0, 0.25, 0)
		_ray.to = nxt + Vector3(0, -0.45, 0)
		var hit := _crown.get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty():
			nxt.y = (hit["position"] as Vector3).y + 0.55
			if absf(_crown_vel.y) > 2.2:
				_crown_vel.y = absf(_crown_vel.y) * 0.5
				_crown_vel.x *= 0.72
			else:
				_crown_vel = Vector3.ZERO
	if nxt.y < -4.0:
		nxt = Vector3((lx + rx) * 0.5, 8.0, 0.0)
		_crown_vel = Vector3.ZERO
	_crown_pos = nxt
	_crown.global_position = _crown_pos + Vector3(0, sin(_t * 4.5) * 0.14, 0)
	_crown.rotation.y += dt * 4.2
	_crown.rotation.z = 0.0
	var cbox := Rect2(_crown_pos.x - 0.85, _crown_pos.y - 0.85, 1.7, 1.7)
	for q in main.players:
		if not q.alive:
			continue
		if _crown_cd > 0.0 and q == _crown_dropper:
			continue
		if cbox.intersects(q.bs_box()):
			crown_holder = q
			_crown_dropper = null
			_crown_cd = 0.35
			main.play_sfx("pickup", (q as Node3D).global_position)
			if main.fx != null:
				main.fx.text((q as Node3D).global_position + Vector3(0, 3.0, 0), "GOT THE CROWN!", Color("ffd23f"), 1.25)
				main.fx.confetti(_crown_pos, 12)
			break


func _clear_coins() -> void:
	for c in _coins:
		if is_instance_valid(c["n"]):
			(c["n"] as Node).queue_free()
	_coins.clear()


func _spawn_coin(at: Vector3, vel: Vector3, val: int = 1, ignore_p: Node = null) -> void:
	if main == null or main.mission == null:
		return
	var nd := Node3D.new()
	nd.name = "BrawlCoin"
	main.mission.add_child(nd)
	var mesh_i := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if val >= 3:
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.84
		mesh_i.mesh = sm
		mesh_i.scale = Vector3(0.85, 1.2, 0.85)
		mat.albedo_color = Color("ff3264")
		mat.emission_enabled = true
		mat.emission = Color("ff4880")
		mat.emission_energy_multiplier = 0.85
	else:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.36
		cm.bottom_radius = 0.36
		cm.height = 0.14
		mesh_i.mesh = cm
		mesh_i.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mat.albedo_color = Color("ffd23f")
		mat.metallic = 0.5
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color("ffb820")
		mat.emission_energy_multiplier = 0.65
	mesh_i.material_override = mat
	nd.add_child(mesh_i)
	nd.global_position = at
	_coins.append({"n": nd, "p": at, "v": vel, "val": val, "life": 14.0, "ign": ignore_p, "ign_t": 0.6 if ignore_p != null else 0.0})


func _coins_step(dt: float) -> void:
	_coin_t -= dt
	if _coin_t <= 0.0 and _coins.size() < 9:
		_coin_t = randf_range(0.85, 1.45)
		var x := randf_range(ax0() + 2.5, ax1() - 2.5)
		var ruby := randf() < 0.20
		_spawn_coin(Vector3(x, 12.5, 0.0), Vector3(randf_range(-3.0, 3.0), -1.5, 0.0), 3 if ruby else 1)
	var lx := ax0() + 1.0
	var rx := ax1() - 1.0
	var keep: Array = []
	for c in _coins:
		if not is_instance_valid(c["n"]):
			continue
		c["life"] = float(c["life"]) - dt
		if float(c["life"]) <= 0.0:
			(c["n"] as Node).queue_free()
			continue
		c["ign_t"] = maxf(0.0, float(c["ign_t"]) - dt)
		var nd: Node3D = c["n"]
		var pos: Vector3 = c["p"]
		var vel: Vector3 = c["v"]
		vel.y -= 16.0 * dt
		var nxt := pos + vel * dt
		if nxt.x < lx:
			nxt.x = lx
			vel.x = absf(vel.x) * 0.65
		elif nxt.x > rx:
			nxt.x = rx
			vel.x = -absf(vel.x) * 0.65
		if vel.y < 0.0:
			_ray.from = pos + Vector3(0, 0.2, 0)
			_ray.to = nxt + Vector3(0, -0.4, 0)
			var hit := nd.get_world_3d().direct_space_state.intersect_ray(_ray)
			if not hit.is_empty():
				nxt.y = (hit["position"] as Vector3).y + 0.45
				if absf(vel.y) > 2.2:
					vel.y = absf(vel.y) * 0.52
					vel.x *= 0.72
				else:
					vel = Vector3.ZERO
		if nxt.y < -5.0:
			(nd as Node).queue_free()
			continue
		c["p"] = nxt
		c["v"] = vel
		nd.global_position = nxt + Vector3(0.0, sin(_t * 6.0 + nxt.x) * 0.1, 0.0)
		nd.rotation.y += dt * (5.2 if int(c["val"]) >= 3 else 4.0)
		var cbox := Rect2(nxt.x - 0.7, nxt.y - 0.7, 1.4, 1.4)
		var got := false
		for q in main.players:
			if not q.alive:
				continue
			if float(c["ign_t"]) > 0.0 and q == c["ign"]:
				continue
			if cbox.intersects(q.bs_box()):
				var sl := int(q.slot)
				var vv := int(c["val"])
				bonks[sl] = int(bonks.get(sl, 0)) + vv
				q.score = int(bonks[sl])
				main.play_sfx("coin", nxt)
				if main.fx != null:
					main.fx.spark(nxt, Color("ff4880") if vv >= 3 else Color("ffd23f"))
					if vv >= 3:
						main.fx.text(nxt + Vector3(0, 1.0, 0), "+3 RUBY!", Color("ff5c92"), 1.05)
				got = true
				break
		if got:
			nd.queue_free()
		else:
			keep.append(c)
	_coins = keep


func _clear_titan() -> void:
	titan_holder = null
	if main != null and is_instance_valid(main):
		for q in main.players:
			if is_instance_valid(q):
				q.set("bonus_max_hp", 0)
				q.set("bonus_scale", 1.0)
				if q.has_method("_sync_mods"):
					q._sync_mods()
	if _titan_ring != null and is_instance_valid(_titan_ring):
		_titan_ring.visible = false


func _set_titan(who: Node) -> void:
	_clear_titan()
	if who == null or not is_instance_valid(who) or not who.alive:
		return
	titan_holder = who
	who.set("bonus_max_hp", 3)
	who.set("bonus_scale", 1.55)
	if who.has_method("_sync_mods"):
		who._sync_mods()
	who.hp = who.max_hp
	if main != null:
		main.play_sfx("horn_start", (who as Node3D).global_position)
		if main.fx != null:
			main.fx.text((who as Node3D).global_position + Vector3(0, 3.4, 0), "NEW SLOP TITAN!", Color("ff5a7a"), 1.35)
			main.fx.confetti((who as Node3D).global_position + Vector3(0, 1.5, 0), 16)


func _titan_step(_dt: float) -> void:
	if titan_holder == null or not is_instance_valid(titan_holder) or not titan_holder.alive:
		var alive := _living()
		if not alive.is_empty():
			_set_titan(alive[randi() % alive.size()])
	if _titan_ring != null and is_instance_valid(_titan_ring):
		if titan_holder != null and is_instance_valid(titan_holder) and titan_holder.alive:
			_titan_ring.visible = true
			var rg = titan_holder.get("ring")
			var on_fl: bool = (titan_holder is CharacterBody3D) and (titan_holder as CharacterBody3D).is_on_floor()
			var gp: Vector3 = (titan_holder as Node3D).global_position + Vector3(0, 0.06, 0) if on_fl else ((rg as Node3D).global_position if rg is Node3D and (rg as Node3D).visible else (titan_holder as Node3D).global_position + Vector3(0, 0.06, 0))
			_titan_ring.global_position = gp + Vector3(0, 0.02, 0)
			_titan_ring.set_instance_shader_parameter("flash", 0.5 + 0.5 * sin(_t * 6.5))
		else:
			_titan_ring.visible = false


## BOTS: where a bot should head in this mode (Vector2), or null = just fight.
func bot_goal(p: Node) -> Variant:
	if state != "play" or main == null:
		return null
	match mode:
		"potato":
			if holder == null or not is_instance_valid(holder):
				return null
			var hp3: Vector3 = (holder as Node3D).global_position
			if holder == p:
				var best = null
				var bd := 1e9
				for q in main.players:
					if q == p or not q.alive:
						continue
					var dd: float = (q as Node3D).global_position.distance_to(hp3)
					if dd < bd:
						bd = dd
						best = q
				return Vector2((best as Node3D).global_position.x, (best as Node3D).global_position.y) if best != null else null
			return _flee_goal(p, hp3)
		"hill":
			var r := hill_rect()
			var me2: Vector3 = (p as Node3D).global_position
			var sl2 := int(p.slot)
			if (p as CharacterBody3D).is_on_floor() or not _base_y.has(sl2):
				_base_y[sl2] = me2.y   # where it last stood: a jump off the floor still counts as the floor
			var routes = main.mission.get("hill_routes")
			if me2.y < r.position.y - 0.6 and routes is Array and _hill_i % maxi(1, (routes as Array).size()) < (routes as Array).size():
				var rt: Array = (routes as Array)[_hill_i % (routes as Array).size()]
				if not rt.is_empty():
					var bx := float(rt[0])
					for x in rt:
						if absf(float(x) - me2.x) < absf(bx - me2.x):
							bx = float(x)
					if absf(bx - me2.x) > 0.8 and float(_base_y[sl2]) < r.position.y - 2.6:
						return Vector2(bx, me2.y)   # a raised hill: the step / spring first
			return r.get_center()
		"crown":
			if crown_holder == p:
				var near: Node3D = null
				var bd2 := 1e9
				var me3: Vector3 = (p as Node3D).global_position
				for q in main.players:
					if q == p or not q.alive:
						continue
					var dd2: float = (q as Node3D).global_position.distance_to(me3)
					if dd2 < bd2:
						bd2 = dd2
						near = q
				return _flee_goal(p, near.global_position) if near != null else null
			elif crown_holder != null and is_instance_valid(crown_holder):
				var chp: Vector3 = (crown_holder as Node3D).global_position
				return Vector2(chp.x, chp.y)
			return Vector2(_crown_pos.x, _crown_pos.y)
		"coins":
			var me4: Vector3 = (p as Node3D).global_position
			var best_c: Variant = null
			var bc_s := 1e9
			for c in _coins:
				if not is_instance_valid(c["n"]):
					continue
				var cp: Vector3 = c["p"]
				var sc_c := cp.distance_to(me4) - (4.0 if int(c["val"]) >= 3 else 0.0)
				if sc_c < bc_s:
					bc_s = sc_c
					best_c = Vector2(cp.x, cp.y)
			return best_c
		"titan":
			if titan_holder != null and is_instance_valid(titan_holder) and titan_holder.alive:
				if titan_holder != p:
					var tp: Vector3 = (titan_holder as Node3D).global_position
					return Vector2(tp.x, tp.y)
				var me5: Vector3 = (p as Node3D).global_position
				var near_t: Node3D = null
				var bd5 := 1e9
				for q in main.players:
					if q == p or not q.alive:
						continue
					var dd5: float = (q as Node3D).global_position.distance_to(me5)
					if dd5 < bd5:
						bd5 = dd5
						near_t = q
				return Vector2(near_t.global_position.x, near_t.global_position.y) if near_t != null else null
	return null


## HOT POTATO, not holding: run to a spawn pad far from the bomb, pick a new one when
## there (or when the holder closes in), so bots keep dodging instead of hugging a wall.
func _flee_goal(p: Node, hp3: Vector3) -> Variant:
	var me: Vector3 = (p as Node3D).global_position
	var sl := int(p.slot)
	var cur = _flee.get(sl, null)
	var now := _t
	var redo: bool = cur == null or now >= float(cur[1])
	if not redo:
		var g: Vector2 = cur[0]
		if absf(g.x - me.x) < 1.0 and absf(g.y - me.y) < 1.5:
			redo = true   # got there: keep moving
		elif Vector2(hp3.x, hp3.y).distance_to(g) < 4.0:
			redo = true   # the bomb is heading there
	if redo:
		var pl: Array = main.mission.get("pads") if main.mission.get("pads") is Array else []
		var best := Vector2(me.x, me.y)
		var bs := -1e9
		for pd in pl:
			var v := Vector2((pd as Vector3).x, (pd as Vector3).y)
			if absf(v.x - me.x) < 1.0 and absf(v.y - me.y) < 1.5:
				continue
			var sc: float = v.distance_to(Vector2(hp3.x, hp3.y)) - 0.35 * v.distance_to(Vector2(me.x, me.y)) + randf_range(0.0, 4.0)
			if sc > bs:
				bs = sc
				best = v
		cur = [best, now + randf_range(2.5, 4.5)]
		_flee[sl] = cur
	return cur[0]


## Points to win this round: HOT POTATO and KING OF THE SLOP HILL scale with the crowd.
func win_target() -> int:
	var w := int(MODES[mode]["win"])
	if mode == "potato" and main != null:
		w = clampi(main.players.size() + 1, 3, w)          # 2 heroes: 3, 3: 4, 4: 5
	elif mode == "brawl" and main != null:
		w = clampi(w - (4 - main.players.size()) * 2, 6, w)   # 2 heroes: 6, 3: 8, 4: 10 (a 1-on-1 trades ~1 bonk / 6 s)
	elif (mode == "hill" or mode == "crown") and main != null:
		w = int(w - maxi(0, main.players.size() - 2) * 1.5)   # 2 heroes: 15, 3: 13, 4: 12 (more pile-ups)
	elif mode == "coins" and main != null:
		w = clampi(w - (4 - main.players.size()) * 3, 18, w)
	elif mode == "titan" and main != null:
		w = clampi(w - (4 - main.players.size()) * 1, 7, w)
	return w


## The arena's walls (the camera lock): MOON BOUNCE is narrower than the rest.
func ax0() -> float:
	var ms = main.get("mission") if main != null else null
	return float(ms.get("ax0")) if ms != null and is_instance_valid(ms) and ms.get("ax0") != null else ARENA_X0


func ax1() -> float:
	var ms = main.get("mission") if main != null else null
	return float(ms.get("ax1")) if ms != null and is_instance_valid(ms) and ms.get("ax1") != null else ARENA_X1


# ------------------------------------------------------------------ crates + rides

func _crate_step(dt: float) -> void:
	_crate_t -= dt
	var live := 0
	for c in _crates:
		if is_instance_valid(c["n"]):
			live += 1
	if _crate_t <= 0.0:
		_crate_t = CRATE_EVERY * randf_range(0.8, 1.2)
		if live < 3 and main.get_tree().get_nodes_in_group("bs_pickup").size() < 5:
			_drop_crate()
	var keep: Array = []
	for c in _crates:
		if not is_instance_valid(c["n"]):
			continue   # (a restart freed the arena under it: QA5 P-7a; never assign a freed one typed)
		var n: Node3D = c["n"]
		var pos := n.global_position
		var nxt := pos + Vector3(0, -2.6 * dt, 0)
		n.rotation.z = sin(_t * 2.0 + float(c["ph"])) * 0.15
		var pop := false
		_ray.from = pos + Vector3(0, 0.1, 0)
		_ray.to = nxt + Vector3(0, -0.45, 0)
		var hit := n.get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty() or nxt.y < -6.0:
			pop = true
		var box := Rect2(pos.x - 0.6, pos.y - 0.6, 1.2, 1.2)
		for p in main.players:
			if p.alive and box.intersects(p.bs_box()):
				pop = true
		if pop:
			var at := pos + Vector3(0, 0.2, 0)
			if main.fx != null:
				main.fx.puff(at, Color(1, 1, 1), 8)
			main.play_sfx("crate_break", at)
			main.spawn_pickup(str(c["item"]), at)
			n.queue_free()
			continue
		n.global_position = nxt
		keep.append(c)
	_crates = keep


func _drop_crate() -> void:
	var ms = main.mission
	var x := randf_range(float(ms.get("drop_x0")), float(ms.get("drop_x1")))
	var item: String = CRATE_ITEMS[randi() % CRATE_ITEMS.size()]
	var n := Node3D.new()
	n.name = "BrawlCrate"
	ms.add_child(n)
	n.global_position = Vector3(x, float(ms.get("drop_y")), 0)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 1.0)
	box.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("c98a4a")
	mat.emission_enabled = true
	mat.emission = Color("ffb03a")
	mat.emission_energy_multiplier = 0.35
	box.material_override = mat
	n.add_child(box)
	var chute := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.0
	sm.is_hemisphere = true
	chute.mesh = sm
	chute.position = Vector3(0, 1.5, 0)
	chute.scale = Vector3(1.2, 0.6, 0.8)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color("fff4fa")
	cm.emission_enabled = true
	cm.emission = Color("ffd6ec")
	cm.emission_energy_multiplier = 0.25
	chute.material_override = cm
	n.add_child(chute)
	var q := Label3D.new()
	q.text = "?"
	q.font_size = 96
	q.outline_size = 18
	q.modulate = Color("fff3a0")
	q.position = Vector3(0, 0, 0.55)
	q.pixel_size = 0.008
	n.add_child(q)
	_crates.append({"n": n, "item": item, "ph": randf() * TAU})
	crates_dropped += 1


func _ride_step(dt: float) -> void:
	_ride_t -= dt
	if _ride_t > 0.0:
		return
	_ride_t = RIDE_EVERY
	var live := 0
	for r in _rides:
		if is_instance_valid(r) and bool(r.get("alive")):
			live += 1
	if live >= 1 or not ResourceLoader.exists("res://scripts/bs_vehicles.gd"):
		return
	var ms = main.mission
	var x := randf_range(float(ms.get("drop_x0")) + 4.0, float(ms.get("drop_x1")) - 4.0)
	var kind: String = RIDES[arena % RIDES.size()]
	var v = load("res://scripts/bs_vehicles.gd").spawn(kind, Vector3(x, float(ms.get("drop_y")), 0), ms)
	if v != null:
		_rides.append(v)
		rides_dropped += 1
		if main.fx != null:
			main.fx.text(Vector3(x, float(ms.get("drop_y")) - 3.0, 1), "RIDE DROP!", Color("5af0ff"), 1.4)
		main.play_sfx("alarm")


func _clear_drops() -> void:
	_clear_coins()
	for c in _crates:
		if is_instance_valid(c["n"]):
			(c["n"] as Node).queue_free()
	_crates.clear()
	for r in _rides:
		if is_instance_valid(r):
			if r.has_method("eject_all"):
				r.eject_all()
			(r as Node).queue_free()
	_rides.clear()
	if main != null and is_instance_valid(main) and main.is_inside_tree():
		for pk in main.get_tree().get_nodes_in_group("bs_pickup"):
			(pk as Node).queue_free()


# ------------------------------------------------------------------ screen

func _tag(sl: int) -> String:
	return ("BOT %d" % (sl + 1)) if bot_slots.has(sl) else "P%d" % (sl + 1)


## The round timer box: bottom centre, in the arena's floor strip.
func timer_rect(vs: Vector2) -> Rect2:
	return Rect2(vs.x * 0.5 - 130, vs.y - 80.0, 260, 72)


## Is a hero (feet to head) on screen behind the timer box?
func timer_blocked(tr: Rect2, vs: Vector2) -> bool:
	var cam := _cv.get_viewport().get_camera_3d() if _cv != null else null
	if cam == null or main == null:
		return false
	var rv := _cv.get_viewport().get_visible_rect().size
	var sc := vs / rv if rv.x > 0.0 and rv.y > 0.0 else Vector2.ONE
	var zone := tr.grow(10.0)
	for q in main.players:
		if not is_instance_valid(q) or not q.alive:
			continue
		var b: Rect2 = q.bs_box()
		var a := cam.unproject_position(Vector3(b.position.x, b.position.y, 0)) * sc
		var c := cam.unproject_position(Vector3(b.end.x, b.end.y, 0)) * sc
		var sr := Rect2(Vector2(minf(a.x, c.x), minf(a.y, c.y)), (c - a).abs())
		if sr.intersects(zone):
			return true
	return false


func _draw_ui() -> void:
	if main == null or not is_instance_valid(main) or state == "build" or state == "awards":
		return
	var vs := _cv.get_viewport_rect().size
	var f := UI.font_title()
	var cx := vs.x * 0.5
	var md: Dictionary = MODES[mode]
	if state == "setup":
		_draw_setup(vs, f)
		return
	if state == "intro" or state == "play":
		var secs := int(ceil(t_left))
		var col := Color("fff3a0") if secs > 10 else Color("ff5a7a")
		# bottom centre, in the arena's floor strip; fades right down while a hero (or a
		# ride) is behind it, e.g. in BUBBLE ROOFTOPS' alley
		var tr := timer_rect(vs)   # (timer_a fades in _process: headless runs never draw)
		var by := tr.position.y
		UI.draw_rr(_cv, tr, Color(0.06, 0.08, 0.2, 0.8 * timer_a), 16)
		UI.draw_text(_cv, f, Vector2(tr.position.x, by + 44), "%d:%02d" % [int(secs / 60.0), secs % 60], 46, Color(col, timer_a), 9, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		UI.draw_text(_cv, f, Vector2(tr.position.x, by + 65), "FIRST TO %d %s" % [win_target(), str(md["word"])], 18, Color(1, 1, 1, 0.9 * timer_a), 5, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		if state == "play" and mode == "potato" and holder != null and is_instance_valid(holder) and main.hud != null and main.hud.has_method("panel_rect"):
			# the holder's HUD panel: a flashing hot frame and a "GOO BOMB" tab on its bottom edge
			var pr: Rect2 = main.hud.panel_rect(int(holder.slot), vs)
			var fl := _hot_flash()
			var hc := Color("ff3a2a").lerp(Color("fff3a0"), fl)
			var sb := StyleBoxFlat.new()
			sb.draw_center = false
			sb.border_color = hc
			sb.set_border_width_all(7)
			sb.set_corner_radius_all(24)
			_cv.draw_style_box(sb, pr.grow(5.0))
			var tab := Rect2(pr.get_center().x - 78, pr.end.y - 6, 156, 32)
			UI.draw_rr(_cv, tab, hc, 12)
			UI.draw_text(_cv, f, Vector2(tab.position.x, tab.position.y + 24), "GOO BOMB! %d" % int(ceil(fuse)), 20, Color(0.1, 0.05, 0.1), 0, HORIZONTAL_ALIGNMENT_CENTER, tab.size.x)
		elif state == "play" and mode == "crown" and crown_holder != null and is_instance_valid(crown_holder) and main.hud != null and main.hud.has_method("panel_rect"):
			var pr2: Rect2 = main.hud.panel_rect(int(crown_holder.slot), vs)
			var gl := 0.5 + 0.5 * sin(_t * 8.0)
			var cc := Color("ffd23f").lerp(Color("fff8c4"), gl)
			var sb2 := StyleBoxFlat.new()
			sb2.draw_center = false
			sb2.border_color = cc
			sb2.set_border_width_all(6)
			sb2.set_corner_radius_all(24)
			_cv.draw_style_box(sb2, pr2.grow(4.0))
			var kh_c := str(main.hud.key_hint(crown_holder)) if main.hud.has_method("key_hint") else ""
			var tab2 := Rect2(pr2.get_center().x - 68, pr2.end.y + (32.0 if kh_c != "" else -6.0), 136, 30)
			UI.draw_rr(_cv, tab2, cc, 12)
			UI.draw_text(_cv, f, Vector2(tab2.position.x, tab2.position.y + 22), "★ CROWN ★", 19, Color(0.12, 0.07, 0.02), 0, HORIZONTAL_ALIGNMENT_CENTER, tab2.size.x)
		elif state == "play" and mode == "titan" and titan_holder != null and is_instance_valid(titan_holder) and main.hud != null and main.hud.has_method("panel_rect"):
			var pr3: Rect2 = main.hud.panel_rect(int(titan_holder.slot), vs)
			var gl3 := 0.5 + 0.5 * sin(_t * 7.0)
			var tc3 := Color("ff3b5c").lerp(Color("ffd23f"), gl3)
			var sb3 := StyleBoxFlat.new()
			sb3.draw_center = false
			sb3.border_color = tc3
			sb3.set_border_width_all(7)
			sb3.set_corner_radius_all(24)
			_cv.draw_style_box(sb3, pr3.grow(5.0))
			var kh_t := str(main.hud.key_hint(titan_holder)) if main.hud.has_method("key_hint") else ""
			var tab3 := Rect2(pr3.get_center().x - 84, pr3.end.y + (32.0 if kh_t != "" else -6.0), 168, 30)
			UI.draw_rr(_cv, tab3, tc3, 12)
			UI.draw_text(_cv, f, Vector2(tab3.position.x, tab3.position.y + 22), "★ SLOP TITAN ★", 18, Color(0.12, 0.03, 0.05), 0, HORIZONTAL_ALIGNMENT_CENTER, tab3.size.x)
		if state == "play" and _t < 0.9:
			UI.draw_text(_cv, f, Vector2(0, vs.y * 0.45), "GO!" if mode != "brawl" else "BONK!", 120, Color("ff7a5a"), 16, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		if state == "intro":
			var nm := str(main.mission.get("subtitle")) if main.mission != null and is_instance_valid(main.mission) else ""   # (QA5 P-7b: quit mid-intro)
			UI.draw_text(_cv, f, Vector2(0, vs.y * 0.40), str(md["name"]) + "!", 88, Color("fff3a0"), 14, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			UI.draw_text(_cv, f, Vector2(0, vs.y * 0.40 + 64), nm, 44, Color("9ad7f5"), 10, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			UI.draw_text(_cv, f, Vector2(0, vs.y * 0.40 + 112), str(md["tip"]), 34, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		return
	# scoreboard
	_cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.02, 0.08, 0.55))
	var w := 820.0
	var rows: Array = []
	for p in main.players:
		rows.append(p)
	rows.sort_custom(func(a, b): return int(bonks.get(int(a.slot), 0)) > int(bonks.get(int(b.slot), 0)))
	var h := 250.0 + rows.size() * 74.0
	var r := Rect2(cx - w * 0.5, vs.y * 0.5 - h * 0.5, w, h)
	UI.draw_rr(_cv, r.grow(6), Color("f4efe2"), 28)
	UI.draw_rr(_cv, r, Color(0.07, 0.09, 0.22), 24)
	var head := "ROUND OVER!"
	var hcol := Color("fff3a0")
	if winners.size() == 1:
		var wp = _player_of(int(winners[0]))
		var ws := int(winners[0])
		head = "%s WINS!" % _tag(ws)
		if wp != null:
			hcol = wp.color
	elif winners.size() > 1 and int(bonks.get(int(winners[0]), 0)) > 0:
		head = "IT'S A TIE!"
	UI.draw_text(_cv, f, Vector2(r.position.x, r.position.y + 70), head, 64, hcol, 12, HORIZONTAL_ALIGNMENT_CENTER, w)
	var y := r.position.y + 112
	for i in rows.size():
		var p = rows[i]
		var sl := int(p.slot)
		var rr := Rect2(r.position.x + 40, y, w - 80, 62)
		UI.draw_rr(_cv, rr, Color(1, 1, 1, 0.07), 14)
		UI.draw_rr(_cv, Rect2(rr.position.x + 10, rr.position.y + 10, 86, 42), p.color, 10)
		UI.draw_text(_cv, f, Vector2(rr.position.x + 10, rr.position.y + 42), _tag(sl), 22, Color.WHITE, 6, HORIZONTAL_ALIGNMENT_CENTER, 86)
		var crown := " ★" if winners.has(sl) and int(bonks.get(sl, 0)) > 0 else ""
		UI.draw_text(_cv, f, Vector2(rr.position.x + 112, rr.position.y + 44), "%d %s%s" % [int(bonks.get(sl, 0)), str(md["word"]), crown], 36, p.color.lightened(0.2), 8)
		UI.draw_text(_cv, f, Vector2(rr.position.x + 380, rr.position.y + 42), "got poofed %d" % int(kos.get(sl, 0)), 26, Color(1, 1, 1, 0.75), 6, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 400)
		y += 74
	var mx := r.position.x + 30
	var mw := (w - 60) / MENU.size()
	for i in MENU.size():
		var br := Rect2(mx + i * mw + 6, r.end.y - 92, mw - 12, 60)
		var on := i == menu_sel
		UI.draw_rr(_cv, br, Color("ffd23f") if on else Color(1, 1, 1, 0.1), 14)
		UI.draw_text(_cv, f, Vector2(br.position.x, br.position.y + 42), str(MENU[i][1]), 28, Color(0.08, 0.05, 0.12) if on else Color.WHITE, 0 if on else 6, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	if _over_t >= 1.0:
		var gx := cx - 140.0
		gx += UI.draw_glyph(_cv, "ok", Vector2(gx, r.end.y + 34), 34) + 8
		UI.draw_text(_cv, f, Vector2(gx, r.end.y + 46), "choose   ←→ move", 26, Color.WHITE, 6)


func _draw_setup(vs: Vector2, f: Font) -> void:
	_cv.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.06, 0.16, 1.0 if not _is_ours() else 0.8))
	var cx := vs.x * 0.5
	UI.draw_text(_cv, f, Vector2(0, 130), "PILLOW BRAWL", 96, Color("fff3a0"), 14, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	var w := 900.0
	var x0 := cx - w * 0.5
	var y := 200.0
	var ar: Array = load(ARENA_PATH).ARENAS
	for i in SETUP_ROWS.size():
		var row: String = SETUP_ROWS[i]
		var on := i == setup_sel
		var rr := Rect2(x0, y, w, 82)
		UI.draw_rr(_cv, rr, Color("ffd23f") if on else Color(1, 1, 1, 0.08), 18)
		var tc := Color(0.08, 0.05, 0.12) if on else Color.WHITE
		var ol := 0 if on else 6
		match row:
			"mode":
				UI.draw_text(_cv, f, Vector2(x0 + 30, y + 54), "MODE", 30, tc, ol)
				UI.draw_text(_cv, f, Vector2(x0 + 220, y + 50), "◀  %s  ▶" % str(MODES[mode]["name"]), 36, tc, ol, HORIZONTAL_ALIGNMENT_CENTER, w - 250)
				UI.draw_text(_cv, f, Vector2(x0, y + 120), str(MODES[mode]["tip"]), 28, Color("9ad7f5"), 6, HORIZONTAL_ALIGNMENT_CENTER, w)
				y += 50
			"arena":
				UI.draw_text(_cv, f, Vector2(x0 + 30, y + 54), "ARENA", 30, tc, ol)
				UI.draw_text(_cv, f, Vector2(x0 + 220, y + 50), "◀  %s  ▶" % str(ar[arena][0]), 36, tc, ol, HORIZONTAL_ALIGNMENT_CENTER, w - 250)
			"bots":
				UI.draw_text(_cv, f, Vector2(x0 + 30, y + 54), "+ BOTS", 30, tc, ol)
				UI.draw_text(_cv, f, Vector2(x0 + 220, y + 50), "◀  %d  ▶   (%d heroes)" % [bots, humans.size() + bots], 36, tc, ol, HORIZONTAL_ALIGNMENT_CENTER, w - 250)
			"start":
				UI.draw_text(_cv, f, Vector2(x0, y + 56), "START!", 44, tc, ol, HORIZONTAL_ALIGNMENT_CENTER, w)
			"back":
				UI.draw_text(_cv, f, Vector2(x0, y + 54), "BACK", 32, tc, ol, HORIZONTAL_ALIGNMENT_CENTER, w)
		y += 98
	var gx := cx - 230.0
	gx += UI.draw_glyph(_cv, "ok", Vector2(gx, y + 20), 34) + 8
	UI.draw_text(_cv, f, Vector2(gx, y + 32), "pick   ↑↓ row   ←→ change", 26, Color.WHITE, 6)


func _player_of(sl: int) -> Node:
	for p in main.players:
		if int(p.slot) == sl:
			return p
	return null
