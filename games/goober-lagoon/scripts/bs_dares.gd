extends Node
## BIOSLOP DARE CARDS (DARES). Before each mission the squad is offered ONE optional dare.
## Everybody votes ACCEPT / SKIP like the snack draft (◀▶ move, ✕ lock, ○ unlock; 20 s after
## the first lock the rest auto-lock). Simple majority accepts; a tie skips.
## Accepted: a small HUD tag (bottom-left) shows the dare and its live state. Fail it: a sad
## trombone and the tag gets crossed out. Clear it: a fanfare + bonus Lab goo (jars) at the
## end of the run (META's award_run reads summary["dares"]). Never a punishment.
##
##   const Dares = preload("res://scripts/bs_dares.gd")
##   var card = Dares.offer(main, {pads, dare (force an id), seed})   (null if no dare fits)
##   var accepted: bool = await card.done
##   Dares.tracker(main) -> the run's tracker node ("BsDares" under main; made on demand)
##   Dares.reset(main)   (run start: forget the last run's dares)
##   tracker.results() -> [{id, name, mission, ok, jars}]   (finished dares this run)
##   tracker.status  "" | "live" | "won" | "failed",  tracker.dare (the live dare dict)
## Shell: bs_title opens the card on mission_begun (after the snack draft). META: end_run puts
## tracker.results() into the run summary; award_run pays the jars + saves stats/feats.
##
## A dare is {id, name, desc, kind, jars, ...args}. Kinds (all checked from hooks / polling):
##   peas          fail: someone fires a weapon that isn't the Pea Shooter (on foot)
##   no_bombs      fail: someone throws a goo grenade
##   no_deaths     fail: a hero goes down (args x0/x1: only while the lead hero is in that span)
##   boss_safe     fail: a hero goes down after the boss shows up
##   boss_time     win: the boss pops within `t` s of showing up (else fail)
##   all_captives  win at clear: every captive in the mission was freed
##   ride          fail: the squad passes x without anybody riding a `ride` vehicle
##   no_floor      fail: a hero stands on the real floor between x0 and x1 (riding counts too)
##   kills         win at clear: the squad popped `n` foes this mission
##   speed         win at clear: the mission took under `t` s
## CO-OP dares ("coop": true; only offered with 2+ heroes; x0/x1 = optional span by lead x):
##   together      fail: living heroes spread more than `d` m apart for over a second
##   leader        fail: somebody runs more than `d` m ahead of P1 for over a second
##   no_sling      fail: a straggler gets slingshotted up to the squad
##   one_picker    fail: anybody but P1 picks up a weapon
##   share_kills   win at clear: EVERY hero popped at least `n` foes
##   ride_all      fail: at x, a living hero isn't riding (any of `rides`, or any vehicle)
##   ride_turns    fail: at x, a hero never took a turn on a `ride` vehicle this mission
## DESERT dares (CORE, user Q62 C; D1 = mission 8, D2 = mission 9 only):
##   no_worm_sign  fail: the mission's worm sign (DUNEFOES' bs_worm_sign, mission.ws) warns anybody
##   worm_food     win: the worm sign chomps heroes `n` times (fail at clear)
##   shield_pops   win: the squad pops `n` shield foes (bs_dune_foe `shielded`); fail at clear
## The worm ones are only offered where the mission has a worm sign (mission.ws).

signal done(accepted: bool)   # (unused on the tracker; the Card emits its own)

const UI = preload("res://scripts/ui_kit.gd")
const PAUSE = preload("res://scripts/bs_pause.gd")
const SLOT_COLORS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]
const NODE_NAME := "BsDares"

## the generic pool (any mission)
const GENERIC := [
	{"id": "g_peas", "name": "PEA SHOOTERS ONLY", "desc": "Nobody fires anything but the Pea Shooter. Rides are fine.", "kind": "peas", "jars": 20},
	{"id": "g_no_bombs", "name": "NO BOMBS", "desc": "Not a single goo grenade. Keep them in your pockets.", "kind": "no_bombs", "jars": 15},
	{"id": "g_no_deaths", "name": "NOBODY FALLS DOWN", "desc": "The whole squad clears the mission without going down once.", "kind": "no_deaths", "jars": 30},
	{"id": "g_kills", "name": "POP 50 FOES", "desc": "The squad pops at least 50 foes this mission.", "kind": "kills", "n": 50, "jars": 15},
	{"id": "g_boss_safe", "name": "BOSS WITHOUT A SCRATCH", "desc": "Nobody goes down once the boss shows up.", "kind": "boss_safe", "jars": 20},
	{"id": "g_no_sling", "name": "NO ONE LEFT BEHIND", "desc": "Nobody gets slingshotted back to the squad. Wait for your friends!", "kind": "no_sling", "coop": true, "jars": 20},
	{"id": "g_leader", "name": "FOLLOW THE LEADER", "desc": "Nobody runs more than 4 m ahead of P1. P1 sets the pace!", "kind": "leader", "d": 4.0, "coop": true, "jars": 20},
	{"id": "g_quarter", "name": "P1 IS THE QUARTERMASTER", "desc": "Only P1 may pick up weapons. Everyone else: say please.", "kind": "one_picker", "coop": true, "jars": 15},
	{"id": "g_share", "name": "SHARE THE POPS", "desc": "Every hero pops at least 8 foes this mission. No hogging!", "kind": "share_kills", "n": 8, "coop": true, "jars": 15},
]

## per mission (1..7; 7 = the true finale)
const MISSION := {
	1: [
		{"id": "m1_tank", "name": "TANK TOUR", "desc": "Somebody rides the Slop Tank all the way to the fortress gate.", "kind": "ride", "ride": "slop_tank", "x": 296.0, "jars": 20},
		{"id": "m1_wave", "name": "OUTRUN THE WAVE", "desc": "Nobody goes down while the slop tsunami chases you.", "kind": "no_deaths", "x0": 150.0, "x1": 246.0, "jars": 20},
		{"id": "m1_interns", "name": "SAVE EVERY INTERN", "desc": "Free every captive in Slop Beach and Sogsworth.", "kind": "all_captives", "jars": 20},
		{"id": "m1_bathy", "name": "QUICK DIP", "desc": "Pop the Baron's Bathysphere within 75 seconds.", "kind": "boss_time", "t": 75.0, "jars": 25},
		{"id": "m1_turns", "name": "TAKE TURNS!", "desc": "Every hero drives the Slop Tank at least once before the fortress gate.", "kind": "ride_turns", "ride": "slop_tank", "x": 296.0, "coop": true, "jars": 25},
		{"id": "m1_hands", "name": "HOLD HANDS ON THE BEACH", "desc": "Stay within 6 m of each other all the way across Slop Beach.", "kind": "together", "d": 6.0, "x0": 10.0, "x1": 140.0, "coop": true, "jars": 20},
	],
	2: [
		{"id": "m2_reef", "name": "DON'T TOUCH THE REEF", "desc": "Nobody touches the trench floor (subs count too).", "kind": "no_floor", "x0": 112.0, "x1": 330.0, "jars": 25},
		{"id": "m2_gulper_chase", "name": "SWIM FOR IT", "desc": "Beat the Gulper chase with no deaths.", "kind": "no_deaths", "x0": 548.0, "x1": 600.0, "jars": 20},
		{"id": "m2_interns", "name": "SAVE EVERY INTERN", "desc": "Free every captive in the Abyss Trench.", "kind": "all_captives", "jars": 20},
		{"id": "m2_gulper", "name": "FAST FOOD", "desc": "Pop the Grand Gulper within 60 seconds.", "kind": "boss_time", "t": 60.0, "jars": 25},
		{"id": "m2_convoy", "name": "SUB CONVOY", "desc": "Everybody is in a Bubble Sub when the convoy reaches the wreck.", "kind": "ride_all", "rides": ["bubble_sub"], "x": 300.0, "coop": true, "jars": 25},
		{"id": "m2_buddy", "name": "BUDDY SWIM", "desc": "Stay within 6 m of each other through the deep dark.", "kind": "together", "d": 6.0, "x0": 340.0, "x1": 460.0, "coop": true, "jars": 20},
	],
	3: [
		{"id": "m3_mech", "name": "STOMPY ARRIVAL", "desc": "Somebody rides the Hop Mech to the foot of the gantry.", "kind": "ride", "ride": "hop_mech", "x": 500.0, "jars": 20},
		{"id": "m3_climb", "name": "CAREFUL CLIMBERS", "desc": "Nobody goes down on the gantry climb.", "kind": "no_deaths", "x0": 520.0, "x1": 562.0, "jars": 25},
		{"id": "m3_interns", "name": "SAVE EVERY INTERN", "desc": "Free every captive on the launch base.", "kind": "all_captives", "jars": 20},
		{"id": "m3_crane", "name": "CRANE CRUNCH", "desc": "Pop the gantry crane within 45 seconds.", "kind": "boss_time", "t": 45.0, "jars": 25},
		{"id": "m3_camel", "name": "EVERYONE RIDES THE CAMEL", "desc": "Every hero takes a turn on the Slop Camel before the gantry.", "kind": "ride_turns", "ride": "slop_camel", "x": 500.0, "coop": true, "jars": 25},
		{"id": "m3_rope", "name": "ROPE TEAM", "desc": "Climb the gantry within 8 m of each other. Nobody races ahead!", "kind": "together", "d": 8.0, "x0": 520.0, "x1": 562.0, "coop": true, "jars": 20},
	],
	4: [
		{"id": "m4_zerog", "name": "FLOAT LIKE A PRO", "desc": "Nobody goes down in the zero-g breach.", "kind": "no_deaths", "x0": 200.0, "x1": 292.0, "jars": 20},
		{"id": "m4_pods", "name": "KEEP YOUR POD", "desc": "Somebody is still in a Jet Pod at the end of the spacewalk.", "kind": "ride", "ride": "jet_pod", "x": 640.0, "jars": 20},
		{"id": "m4_interns", "name": "SAVE EVERY INTERN", "desc": "Free every captive on the station.", "kind": "all_captives", "jars": 20},
		{"id": "m4_eye", "name": "STARING CONTEST", "desc": "Close the Station Eye within 70 seconds.", "kind": "boss_time", "t": 70.0, "jars": 25},
		{"id": "m4_tether", "name": "SPACEWALK TETHER", "desc": "Stay within 6 m of each other through the zero-g breach.", "kind": "together", "d": 6.0, "x0": 200.0, "x1": 292.0, "coop": true, "jars": 25},
		{"id": "m4_quarter", "name": "P1 HOLDS THE KEYS", "desc": "Only P1 may pick up weapons on the station.", "kind": "one_picker", "coop": true, "jars": 20},
	],
	5: [
		{"id": "m5_buggy", "name": "RALLY CHAMPS", "desc": "Somebody drives a Moon Buggy all the way to Main Street.", "kind": "ride", "ride": "moon_buggy", "x": 640.0, "jars": 20},
		{"id": "m5_dome", "name": "DOME SWEET DOME", "desc": "Nobody goes down in the Comet Dome.", "kind": "no_deaths", "x0": 256.0, "x1": 388.0, "jars": 20},
		{"id": "m5_interns", "name": "SAVE EVERY INTERN", "desc": "Free every captive in Lunaville.", "kind": "all_captives", "jars": 20},
		{"id": "m5_worm", "name": "EARLY BIRD", "desc": "Pop the Moon Worm within 70 seconds.", "kind": "boss_time", "t": 70.0, "jars": 25},
		{"id": "m5_carpool", "name": "CARPOOL!", "desc": "Everybody is riding something when you reach Main Street.", "kind": "ride_all", "x": 600.0, "coop": true, "jars": 25},
		{"id": "m5_leader", "name": "MOONWALK PARADE", "desc": "Nobody passes P1 (more than 3 m ahead) in the Comet Dome.", "kind": "leader", "d": 3.0, "x0": 256.0, "x1": 388.0, "coop": true, "jars": 20},
	],
	6: [
		{"id": "m6_mech", "name": "MECH MARCH", "desc": "Somebody is still piloting the Mega Mech at the heart's door.", "kind": "ride", "ride": "mega_mech", "x": 880.0, "jars": 25},
		{"id": "m6_trench", "name": "DEJA BLUE", "desc": "Nobody goes down in the trench flashback.", "kind": "no_deaths", "x0": 240.0, "x1": 330.0, "jars": 20},
		{"id": "m6_peas", "name": "PEAS AT THE CORE", "desc": "Pea Shooters only, all the way to the heart of the slop.", "kind": "peas", "jars": 30},
		{"id": "m6_heart", "name": "HEARTBREAKERS", "desc": "Pop the Slop itself within 90 seconds.", "kind": "boss_time", "t": 90.0, "jars": 30},
		{"id": "m6_all_mech", "name": "ALL ABOARD THE MEGA MECH", "desc": "All heroes are in the Mega Mech at the heart's door.", "kind": "ride_all", "rides": ["mega_mech"], "x": 880.0, "coop": true, "jars": 30},
		{"id": "m6_share", "name": "SHARE THE SLOP", "desc": "Every hero pops at least 12 foes at the core.", "kind": "share_kills", "n": 12, "coop": true, "jars": 20},
	],
	7: [
		{"id": "m7_rush", "name": "SURVIVE LUNCH RUSH", "desc": "Nobody goes down during the lunch rush.", "kind": "no_deaths", "x0": 470.0, "x1": 620.0, "jars": 30},
		{"id": "m7_pods", "name": "TRAY TABLES UP", "desc": "Somebody is still in a Jet Pod as the rush ends.", "kind": "ride", "ride": "jet_pod", "x": 610.0, "jars": 25},
		{"id": "m7_interns", "name": "SAVE EVERY INTERN", "desc": "Free every captive in the Cosmic Cafeteria.", "kind": "all_captives", "jars": 25},
		{"id": "m7_no_bombs", "name": "NO FOOD FIGHTS", "desc": "No goo grenades in Mom's cafeteria.", "kind": "no_bombs", "jars": 30},
		{"id": "m7_mom", "name": "CLEAN PLATE", "desc": "Beat the finale boss within 120 seconds.", "kind": "boss_time", "t": 120.0, "jars": 40},
		{"id": "m7_formation", "name": "FLYING FORMATION", "desc": "Everybody is in a Jet Pod as the lunch rush ends.", "kind": "ride_all", "rides": ["jet_pod"], "x": 610.0, "coop": true, "jars": 30},
		{"id": "m7_conga", "name": "CAFETERIA CONGA", "desc": "Conga line! Nobody passes P1 (more than 3 m ahead) before the lunch rush.", "kind": "leader", "d": 3.0, "x0": 0.0, "x1": 470.0, "coop": true, "jars": 25},
	],
	8: [   # D1 THE DUNE SEA (desert dares: names + blurbs are placeholders, WRITING_NEEDED.md)
		{"id": "d1_rhythm", "name": "WALK WITHOUT RHYTHM", "desc": "Not one WORM SIGN all chapter. Hop, hop, rock, hop!", "kind": "no_worm_sign", "jars": 25},
		{"id": "d1_food", "name": "WORM FOOD", "desc": "Get chomped by the worm sign 3 times. It doesn't hurt. Much.", "kind": "worm_food", "n": 3, "jars": 15},
	],
	9: [   # D2 SPICE CITADEL
		{"id": "d2_slow", "name": "SLOW AND STEADY", "desc": "Pop 5 shield goons. Remember: the slow shot gets through!", "kind": "shield_pops", "n": 5, "jars": 20},
	],
}

const KINDS := ["peas", "no_bombs", "no_deaths", "boss_safe", "boss_time", "all_captives", "ride", "no_floor", "kills", "speed",
	"together", "leader", "no_sling", "one_picker", "share_kills", "ride_all", "ride_turns",
	"no_worm_sign", "worm_food", "shield_pops"]
const GRACE := 1.0   # together / leader: how long you may be out of line before it counts


# ------------------------------------------------------------------ catalog

static func all_dares() -> Array:
	var out: Array = GENERIC.duplicate(true)
	for k in MISSION.keys():
		for d in MISSION[k]:
			out.append((d as Dictionary).duplicate(true))
	return out


static func get_dare(id: String) -> Dictionary:
	for d in all_dares():
		if str(d["id"]) == id:
			return d
	return {}


## the dares that fit this mission right now (mission ones first, then the generic pool).
## all_captives is left out when the mission has no captives; boss ones when it has no boss.
static func pool(main: Node, idx: int) -> Array:
	var out: Array = []
	var ms = main.get("mission") if main != null else null
	var n_cap := captive_count(ms)
	var has_boss := _has_boss(ms)
	var squad := hero_count(main)
	for d in MISSION.get(idx, []) + GENERIC:
		var k := str(d["kind"])
		if bool(d.get("coop", false)) and squad < 2:
			continue   # co-op dares need friends to yell at
		if k == "all_captives" and ms != null and n_cap == 0:
			continue
		if (k == "boss_time" or k == "boss_safe") and ms != null and not has_boss:
			continue
		if (k == "no_worm_sign" or k == "worm_food") and (ms == null or ms.get("ws") == null):
			continue   # desert dares: only where the worm sign lives
		out.append((d as Dictionary).duplicate(true))
	return out


static func hero_count(main: Node) -> int:
	if main == null:
		return 1
	var pl = main.get("players")
	var n := 0
	if pl is Array:
		for p in pl:
			if is_instance_valid(p):
				n += 1
	if n == 0 and main.get("party") is Array:
		n = (main.party as Array).size()
	return maxi(n, 1)


static func captive_count(ms) -> int:
	if ms == null or ms.get("events") == null:
		return 0
	var n := 0
	for e in ms.events:
		if e is Dictionary and str(e.get("type", "")) == "captive":
			n += 1
	return n


static func _has_boss(ms) -> bool:
	if ms == null or ms.get("events") == null:
		return true
	for e in ms.events:
		if e is Dictionary and str(e.get("type", "")) == "boss":
			return true
	return false


static func tracker(main: Node) -> Node:
	if main == null:
		return null
	var t := main.get_node_or_null(NODE_NAME)
	if t == null:
		t = load("res://scripts/bs_dares.gd").new()
		t.name = NODE_NAME
		main.add_child(t)
		t.setup(main)
	return t


static func reset(main: Node) -> void:
	if main == null:
		return
	var t := main.get_node_or_null(NODE_NAME)
	if t != null:
		main.remove_child(t)
		t.queue_free()


## Show the dare card for the current mission. Returns the card (await card.done -> bool),
## or null when nothing fits. opts: pads, dare (force an id), seed.
static func offer(main: Node, opts: Dictionary = {}) -> Node:
	if main == null:
		return null
	var trk := tracker(main)
	var idx := int(main.get("mission_idx")) if main.get("mission_idx") != null else 1
	if not opts.has("dare") and trk.offered.has(idx):
		return null   # one card per mission per run (a restart / continue doesn't re-ask)
	trk.offered[idx] = true
	var d: Dictionary = {}
	if opts.has("dare"):
		d = get_dare(str(opts["dare"]))
	else:
		var p := pool(main, idx)
		if p.is_empty():
			return null
		var rng := RandomNumberGenerator.new()
		if opts.has("seed"):
			rng.seed = int(opts["seed"])
		else:
			rng.randomize()
		# mission dares twice as likely as generic ones; avoid repeating last mission's pick
		var bag: Array = []
		for e in p:
			if trk.last_offer != "" and str(e["id"]) == trk.last_offer and p.size() > 1:
				continue
			bag.append(e)
			if str(e["id"]).begins_with("m"):
				bag.append(e)
		d = bag[rng.randi() % bag.size()]
	if d.is_empty():
		return null
	trk.last_offer = str(d["id"])
	var card := Card.new()
	main.add_child(card)
	card.open(main, trk, d, opts.get("pads", null))
	return card


# ------------------------------------------------------------------ tracker (one per run)

var main: Node = null
var dare: Dictionary = {}
var status := ""             # "" | live | won | failed
var mission := 0
var why := ""                # fail reason (shown small on the tag)
var last_offer := ""
var offered := {}            # mission idx -> true (cards already shown this run)
var _results: Array = []
var _bombs := {}             # slot -> last bomb count
var _ammo := {}              # "slot:weapon" -> last ammo count
var _kills := 0
var _caps := 0
var _boss_t := -1.0
var _m_t := 0.0
var _apart := 0.0            # together / leader: seconds out of line
var _pops := {}              # slot -> foes popped (share_kills)
var _turns := {}             # slot -> took a turn on the ride (ride_turns)
var _ws_w0 := -1             # desert: the worm sign's warnings / chomps when the dare started
var _ws_c0 := -1
var _shields := 0            # shield_pops: shield foes popped
var _flash := 0.0
var done_t := 0.0     # seconds since the dare was won / failed (the chip fades after CHIP_HOLD)
const CHIP_HOLD := 4.0
var compact := false   # chip drawn as just its icon (a boss bar is up)
# ART (QA7 V-17): a live chip shrinks to its icon after CHIP_SHOW s (it hid foes bottom-left);
# it opens again on any change (begin / fail / win) and while paused
const CHIP_SHOW := 4.0
var _seen := 0.0
var mini := false
var chip_rect := Rect2()   # last drawn chip (tests)
var _hooked := false
var _layer: CanvasLayer
var _tag: Control
var _t := 0.0


func setup(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	if main != null and not _hooked:
		_hooked = true
		if main.has_signal("hook"):
			main.hook.connect(_on_hook)
		if main.has_signal("player_down"):
			main.player_down.connect(_on_down)
	_layer = CanvasLayer.new()
	_layer.layer = 11
	add_child(_layer)
	_tag = Control.new()
	_tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.draw.connect(_draw_tag)
	_layer.add_child(_tag)


## start tracking dare `d` for the current mission (the card calls this on ACCEPT)
func begin(d: Dictionary) -> void:
	_finish_open("ran out of mission")
	dare = d.duplicate(true)
	status = "live"
	why = ""
	mission = int(main.get("mission_idx")) if main != null and main.get("mission_idx") != null else 0
	_kills = 0
	_caps = 0
	_boss_t = -1.0
	_m_t = 0.0
	_apart = 0.0
	_pops.clear()
	_turns.clear()
	_ws_w0 = -1
	_ws_c0 = -1
	_shields = 0
	_flash = 1.0
	_seen = 0.0
	_bombs.clear()
	_ammo.clear()
	if main != null:
		for p in main.players:
			if is_instance_valid(p):
				_bombs[int(p.slot)] = int(p.bombs)


func results() -> Array:
	var out := _results.duplicate(true)
	if status == "live":
		out.append(_record(false))
	return out


func won_count() -> int:
	var n := 0
	for r in results():
		if bool(r["ok"]):
			n += 1
	return n


func _record(ok: bool) -> Dictionary:
	return {"id": str(dare.get("id", "")), "name": str(dare.get("name", "")), "mission": mission, "ok": ok,
		"jars": int(dare.get("jars", 0)) if ok else 0}


## an unfinished dare from an earlier mission (game over, quit) just counts as not done
func _finish_open(reason: String) -> void:
	if status == "live":
		why = reason
		_results.append(_record(false))
	status = ""
	dare = {}


func fail(reason: String) -> void:
	if status != "live":
		return
	status = "failed"
	why = reason
	_flash = 1.0
	done_t = 0.0
	_results.append(_record(false))
	_sfx("dare_fail")
	_seen = 0.0
	# ART (QA7 V-8): no giant centre-screen "DARE FAILED" (it landed on bosses and heroes);
	# the chip turns red, says FAILED and shakes instead


func win() -> void:
	if status != "live":
		return
	status = "won"
	why = ""
	_flash = 1.0
	done_t = 0.0
	_results.append(_record(true))
	if main != null:
		_sfx("dare_win")
		if main.get("hud") != null and main.hud.has_method("flash"):
			main.hud.flash("DARE DONE!", Color("9bff3a"))


func _on_hook(name: String, data: Dictionary) -> void:
	if status != "live":
		return
	var k := str(dare.get("kind", ""))
	match name:
		"kill":
			_kills += 1
			if k == "kills" and _kills >= int(dare.get("n", 50)):
				win()
			for sl in _killer_slots(data.get("by")):
				_pops[sl] = int(_pops.get(sl, 0)) + 1
			var tg = data.get("target")
			if k == "shield_pops" and tg != null and is_instance_valid(tg) and tg.get("shielded") == true:
				_shields += 1
				if _shields >= int(dare.get("n", 5)):
					win()
		"sling":
			if k == "no_sling" and _in_span():
				var sp = data.get("player")
				fail("P%d got slingshotted" % (int(sp.slot) + 1) if sp != null and is_instance_valid(sp) else "someone got slingshotted")
		"pickup":
			var pp = data.get("player")
			var pk := str(data.get("kind", ""))
			if k == "one_picker" and pp != null and is_instance_valid(pp) and int(pp.slot) != 0 and not (pk in ["goo", "heart", "life", "gem"]):
				fail("P%d grabbed a weapon" % (int(pp.slot) + 1))
		"vehicle_in":
			var vp = data.get("player")
			var vv = data.get("vehicle")
			if vp != null and is_instance_valid(vp) and vv != null and is_instance_valid(vv) and str(vv.get("kind")) == str(dare.get("ride", "")):
				_turns[int(vp.slot)] = true
		"captive":
			_caps += 1
		"boss_start":
			if _boss_t < 0.0:
				_boss_t = 0.0
		"boss_kill":
			if k == "boss_time":
				if _boss_t >= 0.0 and _boss_t <= float(dare.get("t", 60.0)):
					win()
				else:
					fail("too slow")
			elif k == "boss_safe":
				win()
		"mission_clear":
			_on_clear()


func _on_clear() -> void:
	if status != "live":
		return
	match str(dare.get("kind", "")):
		"all_captives":
			var need := captive_count(main.get("mission") if main != null else null)
			if _caps >= need:
				win()
			else:
				fail("%d of %d interns" % [_caps, need])
		"kills":
			fail("%d of %d foes" % [_kills, int(dare.get("n", 50))])
		"shield_pops":
			fail("%d of %d shields" % [_shields, int(dare.get("n", 5))])
		"worm_food":
			fail("chomped %d of %d" % [maxi(_ws_count("chomps") - _ws_c0, 0), int(dare.get("n", 3))])
		"share_kills":
			var need := int(dare.get("n", 8))
			for p in main.players:
				if is_instance_valid(p) and int(_pops.get(int(p.slot), 0)) < need:
					fail("P%d popped only %d" % [int(p.slot) + 1, int(_pops.get(int(p.slot), 0))])
					return
			win()
		"speed":
			if _m_t <= float(dare.get("t", 300.0)):
				win()
			else:
				fail("too slow")
		"boss_time":
			fail("too slow")
		_:
			win()   # peas / no_bombs / no_deaths / boss_safe / ride / no_floor: survived to the end


func _on_down(p) -> void:
	if status != "live":
		return
	var k := str(dare.get("kind", ""))
	if k == "no_deaths":
		if dare.has("x0"):
			var lx := _lead_x()
			if lx < float(dare["x0"]) or lx > float(dare["x1"]):
				return
		fail("someone went down")
	elif k == "boss_safe" and _boss_t >= 0.0:
		fail("someone went down")


## which hero slots get credit for a kill: the shooter, or everybody in the shooting vehicle
func _killer_slots(by) -> Array:
	var out: Array = []
	if by == null or not is_instance_valid(by) or main == null:
		return out
	if by in main.players:
		out.append(int(by.slot))
		return out
	var occ = by.get("occupants")
	if occ is Array:
		for o in occ:
			if o != null and is_instance_valid(o) and o in main.players:
				out.append(int(o.slot))
	return out


## inside the dare's x0..x1 span (by the lead hero); no span = the whole mission
func _in_span() -> bool:
	if not dare.has("x0"):
		return true
	var lx := _lead_x()
	return lx >= float(dare["x0"]) and lx <= float(dare["x1"])


## the heroes a co-op check looks at: alive, on the field, not mid-slingshot
func _squad() -> Array:
	var out: Array = []
	for p in main.players:
		if is_instance_valid(p) and bool(p.alive) and not bool(p.get("out")) and float(p.get("_sling_t")) <= 0.0:
			out.append(p)
	return out


func _lead_x() -> float:
	var x := -1.0e9
	if main == null:
		return x
	for p in main.players:
		if is_instance_valid(p) and bool(p.alive):
			x = maxf(x, (p as Node3D).global_position.x)
	if x < -1.0e8 and main.get("cam") != null and main.cam.has_method("right_edge"):
		x = main.cam.right_edge()
	return x


func _physics_process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 1.5)
	_seen += delta
	if status == "won" or status == "failed":
		done_t += delta
	if _tag != null:
		# a resolved dare shows its result for CHIP_HOLD s, then the chip fades away (QA2)
		var fade := 1.0 if status == "live" else clampf(1.0 - (done_t - CHIP_HOLD) / 0.6, 0.0, 1.0)
		_tag.modulate.a = fade
		_tag.visible = status != "" and fade > 0.0 and main != null and str(main.get("state")) in ["playing", "paused"]
		_tag.queue_redraw()
	if status != "live" or main == null or str(main.get("state")) != "playing" or bool(main.get("paused")):
		return
	_m_t += delta
	if _boss_t >= 0.0:
		_boss_t += delta
	var k := str(dare.get("kind", ""))
	if k == "no_worm_sign" or k == "worm_food":
		var w := _ws_count("warnings")
		var c := _ws_count("chomps")
		if w >= 0 and _ws_w0 < 0:
			_ws_w0 = w
			_ws_c0 = c
		if _ws_w0 >= 0:
			if k == "no_worm_sign" and w > _ws_w0:
				fail("WORM SIGN!")
			elif k == "worm_food" and c - _ws_c0 >= int(dare.get("n", 3)):
				win()
		return
	for p in main.players:
		if not is_instance_valid(p):
			continue
		var sl := int(p.slot)
		match k:
			"peas":
				# a non-pea weapon firing: the fire button held, or its ammo going down
				var am := int(p.ammo)
				var key := "%d:%s" % [sl, str(p.weapon)]
				var used := am >= 0 and _ammo.has(key) and am < int(_ammo[key])
				_ammo[key] = am
				if p.in_vehicle == null and bool(p.alive) and str(p.weapon) != "pistol" and (used or (p.inp is Dictionary and bool(p.inp.get("fire", false)))):
					fail("P%d fired the %s" % [sl + 1, str(p.weapon)])
					return
			"no_bombs":
				var b := int(p.bombs)
				if b < int(_bombs.get(sl, b)):
					fail("P%d threw a bomb" % (sl + 1))
					return
				_bombs[sl] = b
			"no_floor":
				var pos: Vector3 = (p as Node3D).global_position
				if bool(p.alive) and pos.x >= float(dare["x0"]) and pos.x <= float(dare["x1"]):
					var on := bool(p.get("on_ground")) if p.in_vehicle == null else true
					var ms = main.get("mission")
					if on and ms != null and ms.has_method("ground_y") and pos.y <= float(ms.ground_y(pos.x)) + 0.35:
						fail("P%d touched the floor" % (sl + 1))
						return
	if k == "together" or k == "leader":
		var sq := _squad()
		var bad := ""
		if sq.size() >= 2 and _in_span():
			var dd := float(dare.get("d", 6.0))
			if k == "together":
				var far := 0.0
				for a in sq:
					for b in sq:
						far = maxf(far, (a as Node3D).global_position.distance_to((b as Node3D).global_position))
				if far > dd:
					bad = "the squad split up (%d m)" % int(far)
			else:
				var p1 = null
				for p in sq:
					if int(p.slot) == 0:
						p1 = p
				if p1 != null:
					for p in sq:
						if p != p1 and (p as Node3D).global_position.x > (p1 as Node3D).global_position.x + dd:
							bad = "P%d passed P1" % (int(p.slot) + 1)
		_apart = _apart + delta if bad != "" else 0.0
		if _apart > GRACE:
			fail(bad)
			return
	if k == "ride_all" or k == "ride_turns":
		if _lead_x() >= float(dare.get("x", 0.0)):
			var rides: Array = dare.get("rides", [])
			for p in main.players:
				if not is_instance_valid(p) or bool(p.get("out")):
					continue
				if k == "ride_turns":
					if not _turns.has(int(p.slot)):
						fail("P%d never got a turn" % (int(p.slot) + 1))
						return
				elif bool(p.alive):
					var v = p.in_vehicle
					var ok := v != null and is_instance_valid(v) and (rides.is_empty() or str(v.get("kind")) in rides)
					if not ok:
						fail("P%d was walking" % (int(p.slot) + 1))
						return
			win()
		elif k == "ride_turns":
			for p in main.players:
				if is_instance_valid(p) and p.in_vehicle != null and is_instance_valid(p.in_vehicle) and str(p.in_vehicle.get("kind")) == str(dare.get("ride", "")):
					_turns[int(p.slot)] = true
		return
	if k == "ride":
		var lx := _lead_x()
		if lx >= float(dare.get("x", 0.0)):
			var riding := false
			for p in main.players:
				if is_instance_valid(p) and p.in_vehicle != null and is_instance_valid(p.in_vehicle) and str(p.in_vehicle.get("kind")) == str(dare.get("ride", "")):
					riding = true
			if riding:
				win()
			else:
				fail("nobody was riding")


## The mission's worm sign counter ("warnings" / "chomps"); -1 if there's no worm sign.
func _ws_count(key: String) -> int:
	var ms = main.get("mission") if main != null else null
	var ws = ms.get("ws") if ms != null and is_instance_valid(ms) else null
	if ws == null or not is_instance_valid(ws) or ws.get(key) == null:
		return -1
	return int(ws.get(key))


# ------------------------------------------------------------------ HUD tag (bottom-left)

func _draw_tag() -> void:
	if status == "" or dare.is_empty():
		return
	var c := _tag
	var vs := c.get_viewport_rect().size
	var f := UI.font_title()
	var name_s := str(dare.get("name", ""))
	var st_s: String = {"live": "IN PROGRESS", "won": "DONE! +%d LAB GOO" % int(dare.get("jars", 0)), "failed": "FAILED"}.get(status, "")
	if status == "failed" and why != "":
		st_s = "FAILED: " + why
		if main != null and main.players.size() == 1:
			st_s = st_s.replace("someone", "you").replace("nobody was", "you weren't")
	var col: Color = {"live": Color("ffd23f"), "won": Color("9bff3a"), "failed": Color("ff8a8a")}.get(status, Color.WHITE)
	var w := maxf(f.get_string_size("DARE: " + name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, f.get_string_size(st_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x) + 92.0
	var pop := 1.0 + _flash * 0.15
	# while a boss bar is up the chip shrinks to just its card icon, left of the bar (QA3 C4:
	# the full chip covered the bar's left end)
	compact = main != null and main.get("hud") != null and main.hud.has_method("boss_visible") and bool(main.hud.boss_visible())
	mini = status == "live" and _seen > CHIP_SHOW and not (main != null and bool(main.get("paused")))
	if compact or mini:
		w = 64.0
	var r := Rect2(Vector2(18.0, vs.y - 96.0), Vector2(w, 78.0) * (1.0 if (compact or mini) else pop))
	if status == "failed" and done_t < 0.7:
		r.position.x += sin(_t * 55.0) * 7.0 * (1.0 - done_t / 0.7)   # ART (QA7 V-8): a little shake
	var ca := 0.6 if mini else 0.9   # ART (QA7 V-17): see-through when tucked away
	UI.draw_rr(c, r.grow(4.0), Color(0.06, 0.04, 0.1, ca), 18)
	UI.draw_rr(c, r, Color(0.16, 0.1, 0.24, ca), 15)
	# the little card icon
	var ic := Rect2(r.position + Vector2(12.0, 12.0), Vector2(40.0, 54.0))
	UI.draw_rr(c, ic, col, 8)
	UI.draw_text(c, f, ic.position + Vector2(0.0, 40.0), "!" if status == "live" else ("✓" if status == "won" else "✗"), 32, Color(0.1, 0.06, 0.14), 0, HORIZONTAL_ALIGNMENT_CENTER, ic.size.x)
	chip_rect = r.grow(4.0)
	if compact or mini:
		return
	UI.draw_text(c, f, r.position + Vector2(64.0, 34.0), "DARE: " + name_s, 26, Color.WHITE, 6)
	var bob := sin(_t * 4.0) * 1.5 if status == "live" else 0.0
	UI.draw_text(c, f, r.position + Vector2(64.0, 63.0 + bob), st_s, 21, col, 5)
	if status == "failed":
		# crossed out
		var y := r.position.y + 25.0
		c.draw_line(Vector2(r.position.x + 60.0, y), Vector2(r.position.x + 64.0 + f.get_string_size("DARE: " + name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, y - 2.0), Color("ff5a5a"), 5.0)


# ------------------------------------------------------------------ sounds

## AUDIO's dare_* ids go through main.play_sfx (guarded: no rig = silent). Only when there is
## no sfx rig at all does the failed dare fall back to the little synth trombone below.
func _sfx(id: String) -> void:
	if main == null:
		return
	if main.get("sfx") != null:
		main.play_sfx(id)
	elif id == "dare_fail":
		_trombone()


func _trombone() -> void:
	var rate := 22050
	var notes := [[311.13, 0.34], [293.66, 0.34], [277.18, 0.34], [261.63, 1.0]]
	var data := PackedByteArray()
	for nt in notes:
		var fq: float = nt[0]
		var dur: float = nt[1]
		var n := int(dur * rate)
		for i in n:
			var tt := float(i) / rate
			var vib := 1.0 + (0.012 * sin(TAU * 5.5 * tt) if dur > 0.5 else 0.0)
			var ph := TAU * fq * vib * tt
			var env := minf(1.0, tt * 30.0) * minf(1.0, (dur - tt) * 8.0)
			var s := (sin(ph) * 0.6 + sin(ph * 2.0) * 0.25 + sin(ph * 3.0) * 0.15) * env * 0.5
			var v := int(clampf(s, -1.0, 1.0) * 32000.0)
			data.append(v & 0xff)
			data.append((v >> 8) & 0xff)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	var pl := AudioStreamPlayer.new()
	pl.stream = wav
	pl.volume_db = -6.0
	if AudioServer.get_bus_index("SFX") >= 0:
		pl.bus = "SFX"
	add_child(pl)
	pl.play()
	pl.finished.connect(pl.queue_free)


# ------------------------------------------------------------------ the dare card (vote)

class Card extends CanvasLayer:
	signal done(accepted: bool)
	const UIk = preload("res://scripts/ui_kit.gd")
	const PAUSEk = preload("res://scripts/bs_pause.gd")
	const COLS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]
	const AUTO_LOCK := 20.0
	const TIMEOUT := 30.0       # nobody voted at all by then (headless flows, empty couch): SKIP
	var main: Node
	var trk: Node
	var dare: Dictionary
	var pads = null
	var _own_pads := false
	var voters: Array = []      # [{device, slot, color, cur (0 accept / 1 skip), locked}]
	var state := "intro"        # intro | vote | reveal | closed
	var accepted := false
	var _t := 0.0
	var _st := 0.0
	var _lock_t := -1.0
	var _paused_world := false
	var _ctl: Control

	func _init() -> void:
		layer = 31
		process_mode = Node.PROCESS_MODE_ALWAYS

	func open(m: Node, tracker_node: Node, d: Dictionary, p) -> void:
		main = m
		trk = tracker_node
		dare = d
		pads = p
		if pads == null:
			pads = PAUSEk.Pads.new()
			_own_pads = true
		_ctl = Control.new()
		_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ctl.draw.connect(_draw_all)
		add_child(_ctl)
		var party: Array = main.party if main.get("party") != null else []
		for e in party:
			var sl := int(e.get("slot", 0))
			voters.append({"device": int(e.get("device", -1)), "slot": sl, "color": e.get("color", COLS[sl % 4]), "cur": 0, "locked": false})
		if voters.is_empty():
			voters.append({"device": -1, "slot": 0, "color": COLS[0], "cur": 0, "locked": false})
		if main.get("state") == "playing" and not bool(main.paused):
			main.paused = true
			_paused_world = true
		main.play_sfx("dare_offer")

	## tests / bots: set a vote (0 = ACCEPT, 1 = SKIP)
	func vote(device: int, idx: int, lock: bool = true) -> void:
		for v in voters:
			if int(v["device"]) == device:
				v["cur"] = clampi(idx, 0, 1)
				v["locked"] = lock

	func tally() -> Array:
		var a := 0
		var s := 0
		for v in voters:
			if bool(v["locked"]) and not bool(v.get("abstain", false)):
				if int(v["cur"]) == 0:
					a += 1
				else:
					s += 1
		return [a, s]

	func _process(delta: float) -> void:
		if state == "closed":
			return
		_t += delta
		_st += delta
		if _own_pads:
			pads.poll(delta)
		match state:
			"intro":
				if _st > 0.6:
					state = "vote"
					_st = 0.0
			"vote":
				_step_vote(delta)
			"reveal":
				if _st > 1.3:
					_close()
		_ctl.queue_redraw()

	func _step_vote(delta: float) -> void:
		for v in voters:
			var dv := int(v["device"])
			# an unplugged pad can't hold the vote: it abstains (BOTS' draft rule)
			if not bool(v["locked"]) and pads.has_method("connected") and not pads.connected(dv):
				v["locked"] = true
				v["abstain"] = true
				continue
			if bool(v.get("abstain", false)) and pads.has_method("connected") and pads.connected(dv):
				v["locked"] = false   # plugged back in: vote again
				v["abstain"] = false
			if pads.p(dv, "back") and bool(v["locked"]):
				v["locked"] = false
				main.play_sfx("ui_back")
				continue
			if bool(v["locked"]):
				continue
			if pads.p(dv, "left") or pads.p(dv, "right") or pads.p(dv, "up") or pads.p(dv, "down"):
				v["cur"] = 1 - int(v["cur"])
				main.play_sfx("ui_move")
			elif pads.p(dv, "ok"):
				v["locked"] = true
				main.play_sfx("vote_lock")
				if _lock_t < 0.0:
					_lock_t = 0.0
		if _lock_t >= 0.0:
			_lock_t += delta
			if _lock_t > AUTO_LOCK:
				for v in voters:
					v["locked"] = true
		elif _st > TIMEOUT:
			for v in voters:   # nobody touched it: skip quietly
				v["cur"] = 1
				v["locked"] = true
		for v in voters:
			if not bool(v["locked"]):
				return
		var tl := tally()
		accepted = int(tl[0]) > int(tl[1])   # simple majority; a tie skips
		state = "reveal"
		_st = 0.0
		main.play_sfx("dare_accept" if accepted else "ui_back")

	func _close() -> void:
		if state == "closed":
			return
		state = "closed"
		if _paused_world and is_instance_valid(main):
			main.paused = false
		if accepted and trk != null:
			trk.begin(dare)
		done.emit(accepted)
		queue_free()

	func _draw_all() -> void:
		var c := _ctl
		var vs := c.get_viewport_rect().size
		var a := clampf(_t / 0.35, 0.0, 1.0)
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.02, 0.06, 0.84 * a))
		var f := UIk.font_title()
		var cw := 560.0
		var ch := 330.0
		var drop := (1.0 - a) * -60.0
		var r := Rect2(Vector2((vs.x - cw) * 0.5, vs.y * 0.5 - ch * 0.5 - 50.0 + drop), Vector2(cw, ch))
		var tilt := sin(_t * 1.7) * 0.6
		UIk.draw_text(c, f, Vector2(0.0, r.position.y - 26.0), "DARE CARD!", 60, Color("ffd23f"), 10, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		UIk.draw_rr(c, r.grow(8.0), Color(0.06, 0.04, 0.1), 28)
		UIk.draw_rr(c, r, Color("2a1a3a"), 24)
		UIk.draw_rr(c, Rect2(r.position + Vector2(14.0, 14.0), Vector2(cw - 28.0, 64.0)), Color("ff7ad9"), 16)
		UIk.draw_text(c, f, r.position + Vector2(0.0, 60.0 + tilt), str(dare.get("name", "")), 40, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, cw)
		_wrap(str(dare.get("desc", "")), r.position + Vector2(36.0, 128.0), cw - 72.0, 28, Color("f4efe2"), f)
		UIk.draw_text(c, f, r.position + Vector2(0.0, ch - 30.0), "CLEAR IT: +%d LAB GOO" % int(dare.get("jars", 0)), 30, Color("9bff3a"), 7, HORIZONTAL_ALIGNMENT_CENTER, cw)
		# ACCEPT / SKIP tiles
		var tw := 230.0
		var th := 76.0
		var ty := r.end.y + 34.0
		var tiles := [Rect2(Vector2(vs.x * 0.5 - tw - 20.0, ty), Vector2(tw, th)), Rect2(Vector2(vs.x * 0.5 + 20.0, ty), Vector2(tw, th))]
		var labels := ["ACCEPT!", "SKIP"]
		var tcols := [Color("5ed46a"), Color("8a8aa0")]
		for i in 2:
			var tr: Rect2 = tiles[i]
			var hot := state == "reveal" and ((i == 0) == accepted)
			var grow := 6.0 if hot else 0.0
			UIk.draw_rr(c, tr.grow(4.0 + grow), Color(0.06, 0.04, 0.1), 20)
			UIk.draw_rr(c, tr.grow(grow), (tcols[i] as Color).lightened(0.2) if hot else tcols[i], 18)
			UIk.draw_text(c, f, tr.position + Vector2(0.0, 52.0), labels[i], 38, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, tw)
			_draw_cursors(i, tr)
		var hint := "◀ ▶ choose   ✕ lock vote   ○ change your mind"
		if state == "reveal":
			hint = "DARE ACCEPTED! GOOD LUCK!" if accepted else "Maybe next time."
		UIk.draw_text(c, f, Vector2(0.0, ty + th + 92.0), hint, 26, Color("f4efe2"), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)

	func _draw_cursors(i: int, r: Rect2) -> void:
		var here: Array = []
		for v in voters:
			if int(v["cur"]) == i:
				here.append(v)
		var f := UIk.font_title()
		var w := 52.0
		var x0 := r.get_center().x - (here.size() * w + (here.size() - 1) * 6.0) * 0.5
		var y := r.end.y + 14.0
		for k in here.size():
			var v: Dictionary = here[k]
			var col: Color = v["color"]
			var lk := bool(v["locked"])
			var x := x0 + k * (w + 6.0)
			var bob := 0.0 if lk else sin(_t * 7.0 + k) * 3.0
			var tri := PackedVector2Array([Vector2(x + w * 0.5, y - 10.0 + bob), Vector2(x + w * 0.5 - 9.0, y + 2.0 + bob), Vector2(x + w * 0.5 + 9.0, y + 2.0 + bob)])
			_ctl.draw_colored_polygon(tri, col)
			var br := Rect2(x, y + bob, w, 34.0)
			UIk.draw_rr(_ctl, br.grow(3.0), Color(0.08, 0.05, 0.12), 12)
			UIk.draw_rr(_ctl, br, col if lk else col.darkened(0.45), 10)
			UIk.draw_text(_ctl, f, Vector2(x, y + 25.0 + bob), ("✓P%d" if lk else "P%d") % (int(v["slot"]) + 1), 23, Color.WHITE, 5, HORIZONTAL_ALIGNMENT_CENTER, w)

	func _wrap(text: String, at: Vector2, width: float, fs: int, col: Color, f: Font) -> void:
		var words := text.split(" ")
		var line := ""
		var y := at.y
		for wd in words:
			var tryl := (line + " " + wd).strip_edges()
			if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
				UIk.draw_text(_ctl, f, Vector2(at.x, y), line, fs, col, 5, HORIZONTAL_ALIGNMENT_CENTER, width)
				y += fs * 1.25
				line = wd
			else:
				line = tryl
		if line != "":
			UIk.draw_text(_ctl, f, Vector2(at.x, y), line, fs, col, 5, HORIZONTAL_ALIGNMENT_CENTER, width)
