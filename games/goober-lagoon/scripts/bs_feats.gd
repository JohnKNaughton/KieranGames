extends Node
## BIOSLOP FEATS (META): the catalog (static) + the RUN TRACKER (this Node).
##   const Feats = preload("res://scripts/bs_feats.gd")
##   Feats.FEATS                     Array of {id, name, blurb, jars, gift (an unlock id or "")}
##   Feats.get_feat(id) -> Dictionary
##   Feats.evaluate(sum, prof) -> Array of feat ids earned by this run summary + lifetime profile
##                                (already-done feats are filtered out by bs_meta.award_run)
## The tracker is made by Meta.begin_run(main, cfg) (a child of bs_main, name "BsFeats").
## It listens to bs_main's signals (mission_started / mission_begun / mission_cleared / all_out /
## player_down), CORE's `hook(name, data)` signal when it exists, and Grotto.listen; anything
## the hooks don't cover is polled each physics frame (cheap: players, bosses, captives, rides).
## summary() -> Dictionary (the shape Meta.award_run reads):
##   start, reached, cleared: [idx], progress (0..1 of the last mission reached and not cleared),
##   bosses, rescues, kills, deaths, continues, friends_new, friends_met, players, difficulty,
##   slop_plus, mutators: [ids], cleared_game, true_clear, snacks, feats: [ids hit in-run],
##   m_times: {idx: sec}, m_deaths: {idx: n}

const SAVE = preload("res://scripts/bs_save.gd")   # CORE: the campaign ORDER (pos_of)
const FEATS := [
	{"id": "first_splat", "name": "First Splat", "jars": 10, "blurb": "Pop your very first slop foe."},
	{"id": "full_table", "name": "Full Table", "jars": 15, "blurb": "Start a run with four players."},
	{"id": "clean_plate", "name": "Clean Plate", "jars": 40, "blurb": "Beat Mission 1 with zero squad spin-outs."},
	{"id": "intern_affairs", "name": "Intern-al Affairs", "jars": 30, "gift": "hero_intern", "blurb": "Free every stuck intern in one mission."},
	{"id": "pea_brain", "name": "Pea Brain", "jars": 40, "gift": "mut_pea", "blurb": "Beat a boss using only Pea Shooters (no letter guns, no rides)."},
	{"id": "kamikaze_kid", "name": "Kamikaze Kid", "jars": 50, "blurb": "Destroy an airship with a rammed (kamikaze) ride."},
	{"id": "group_hug", "name": "Group Hug", "jars": 30, "blurb": "Finish a mission with all four players standing."},
	{"id": "friend_deep", "name": "Friend of the Deep", "jars": 30, "blurb": "Meet every grotto friend in Mission 2."},
	{"id": "social", "name": "Social Butterfly", "jars": 40, "blurb": "Meet 8 grotto friends (any runs)."},
	{"id": "everybody", "name": "Everybody's Pal", "jars": 100, "blurb": "Meet every grotto friend in the game."},
	{"id": "slop_stopper", "name": "Slop Stopper", "jars": 100, "blurb": "Beat the game (Missions 1 to 6 in one run)."},
	{"id": "hat_trick", "name": "Hat Trick", "jars": 150, "blurb": "Beat the game three times."},
	{"id": "untouchable", "name": "Untouchable", "jars": 60, "blurb": "Clear any mission on ARCADE with zero spin-outs."},
	{"id": "flawless_finale", "name": "Flawless Finale", "jars": 120, "blurb": "Clear Mission 6 with zero spin-outs."},
	{"id": "speed_slurper", "name": "Speed Slurper", "jars": 40, "blurb": "Clear Mission 1 in under 6 minutes."},
	{"id": "boss_bully", "name": "Boss Bully", "jars": 50, "blurb": "Defeat 10 bosses (lifetime)."},
	{"id": "popcorn", "name": "Popcorn Party", "jars": 30, "blurb": "Pop 500 foes (lifetime)."},
	{"id": "tsunami", "name": "Goo Tsunami", "jars": 100, "blurb": "Pop 5000 foes (lifetime)."},
	{"id": "ride_sampler", "name": "Ride Sampler", "jars": 30, "blurb": "Ride 3 different rides in one run."},
	{"id": "grenadier", "name": "Goo Grenadier", "jars": 25, "blurb": "Throw 40 goo grenades in one run."},
	{"id": "stubborn", "name": "Stubborn Slop", "jars": 25, "blurb": "Use a CONTINUE and still clear that mission."},
	{"id": "mayhem", "name": "Mutant Mayhem", "jars": 40, "blurb": "Clear a mission with 3 or more mutators on."},
	{"id": "plus_survivor", "name": "SLOP+ Survivor", "jars": 40, "blurb": "Clear a mission on SLOP+."},
	{"id": "plus_champ", "name": "SLOP+ Champion", "jars": 200, "blurb": "Beat the game on SLOP+."},
	{"id": "spin_cycle", "name": "Spin Cycle", "jars": 25, "blurb": "100 squad spin-outs (lifetime). It's about the journey."},
	{"id": "snack_attack", "name": "Snack Attack", "jars": 40, "blurb": "Own 10 Power Snacks in one run."},
	{"id": "true_believer", "name": "True Believer", "jars": 300, "blurb": "Beat the TRUE FINALE."},
	{"id": "lab_rat", "name": "Lab Rat", "jars": 50, "blurb": "Buy 10 things in the Slop Lab."},
	{"id": "jar_hoarder", "name": "Jar Hoarder", "jars": 50, "blurb": "Have 800 Goo Jars at once."},
	{"id": "mad_scientist", "name": "Mad Scientist", "jars": 500, "blurb": "Own every single unlock in the Lab."},
]

const AIRSHIPS := ["slop_blimp", "goon_carrier", "moon_mothership"]

static var _by_id: Dictionary = {}


static func get_feat(id: String) -> Dictionary:
	if _by_id.is_empty():
		for f in FEATS:
			_by_id[str(f["id"])] = f
	return _by_id.get(id, {})


static func ids() -> Array:
	var out: Array = []
	for f in FEATS:
		out.append(str(f["id"]))
	return out


## Feats earned by a run (in-run feats from the tracker + summary/lifetime checks).
## `prof` is the profile AFTER this run's stats were added (bs_meta.award_run does that first).
static func evaluate(sum: Dictionary, prof: Dictionary) -> Array:
	var out: Array = []
	for f in (sum.get("feats", []) as Array):
		if not out.has(str(f)):
			out.append(str(f))
	var st: Dictionary = prof.get("stats", {})
	var cleared: Array = sum.get("cleared", [])
	var mdeaths: Dictionary = sum.get("m_deaths", {})
	var mtimes: Dictionary = sum.get("m_times", {})
	var add := func(id: String) -> void:
		if not out.has(id):
			out.append(id)
	if int(sum.get("kills", 0)) >= 1:
		add.call("first_splat")
	if int(sum.get("players", 1)) >= 4:
		add.call("full_table")
	for idx in cleared:
		if int(idx) < 1:
			continue   # the sandbox / playground never counts
		var d := int(mdeaths.get(int(idx), mdeaths.get(str(idx), 99)))
		if int(idx) == 1 and d == 0:
			add.call("clean_plate")
		if int(idx) == 6 and d == 0:
			add.call("flawless_finale")
		if d == 0 and str(sum.get("difficulty", "easy")) == "arcade":
			add.call("untouchable")
		if int(idx) == 1 and float(mtimes.get(1, mtimes.get("1", 9999.0))) < 360.0:
			add.call("speed_slurper")
		if bool(sum.get("slop_plus", false)):
			add.call("plus_survivor")
		if (sum.get("mutators", []) as Array).size() >= 3:
			add.call("mayhem")
	if bool(sum.get("cleared_game", false)):
		add.call("slop_stopper")
		if bool(sum.get("slop_plus", false)):
			add.call("plus_champ")
	if bool(sum.get("true_clear", false)):
		add.call("true_believer")
	if int(st.get("clears", 0)) >= 3:
		add.call("hat_trick")
	if int(st.get("bosses", 0)) >= 10:
		add.call("boss_bully")
	if int(st.get("kills", 0)) >= 500:
		add.call("popcorn")
	if int(st.get("kills", 0)) >= 5000:
		add.call("tsunami")
	if int(st.get("deaths", 0)) >= 100:
		add.call("spin_cycle")
	if int(sum.get("snacks", 0)) >= 10:
		add.call("snack_attack")
	var G = _grotto()
	if G != null:
		if G.found_count() >= 8:
			add.call("social")
		if G.found_count() >= G.total():
			add.call("everybody")
		var deep: Array = G.mission_friends(2)
		var all_deep := not deep.is_empty()
		for fid in deep:
			if not G.is_found(str(fid)):
				all_deep = false
		if all_deep:
			add.call("friend_deep")
	return out


static func _grotto():
	if ResourceLoader.exists("res://scripts/bs_grotto.gd"):
		return load("res://scripts/bs_grotto.gd")
	return null


# ===================================================================== RUN TRACKER (Node)

var main: Node = null
var cfg := {}
var sum := {}
var _hooked := false
var _m := {}                 # this mission: idx, cont, captives_total, freed{}, t0
var _bosses := {}            # instance id -> {node, tainted, done}
var _bombs := {}             # slot -> last bombs
var _rides := {}             # kind -> true
var _enemies := {}           # instance id -> [node, kind, pos]  (poll fallback for kills of airships)
var _grotto_cb: Callable
var _snack_t := 0
var _hook_kills := 0


static func _snacks_scr():
	if ResourceLoader.exists("res://scripts/bs_snacks.gd"):
		var S = load("res://scripts/bs_snacks.gd")
		if S != null and S.has_method("owned"):
			return S
	return null


func setup(m: Node, p_cfg: Dictionary = {}) -> void:
	main = m
	cfg = p_cfg
	name = "BsFeats"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	sum = {"start": -1, "reached": 0, "cleared": [], "progress": 0.0, "bosses": 0, "rescues": 0, "kills": 0,
		"deaths": 0, "continues": 0, "friends_new": 0, "friends_met": 0, "players": 1,
		"difficulty": "easy", "slop_plus": bool(cfg.get("slop_plus", false)),
		"mutators": (cfg.get("mutators", []) as Array).duplicate(), "cleared_game": false, "true_clear": false,
		"snacks": 0, "feats": [], "m_times": {}, "m_deaths": {}, "grenades": 0, "rides": 0}
	for pair in [["mission_started", _on_started], ["mission_begun", _on_begun], ["mission_cleared", _on_cleared],
			["all_out", _on_all_out]]:
		if main.has_signal(pair[0]) and not main.is_connected(pair[0], pair[1]):
			main.connect(pair[0], pair[1])
	if main.has_signal("hook"):
		main.connect("hook", _on_hook)
		_hooked = true
	var G = _grotto()
	if G != null:
		_grotto_cb = _on_friend
		G.listen(_grotto_cb)


func _exit_tree() -> void:
	var G = _grotto()
	if G != null and _grotto_cb.is_valid():
		G.unlisten(_grotto_cb)


func feat(id: String) -> void:
	if not (sum["feats"] as Array).has(id):
		(sum["feats"] as Array).append(id)


func _on_started(idx: int = 0) -> void:
	if int(sum["start"]) < 0:
		sum["start"] = idx
	if SAVE.pos_of(idx) > SAVE.pos_of(int(sum["reached"])):   # furthest chapter by campaign ORDER (ids 8/9 sit early)
		sum["reached"] = idx
	sum["progress"] = 0.0
	_m = {"idx": idx, "cont": false, "captives_total": 0, "freed": {}}
	_bosses.clear()
	_enemies.clear()
	if main != null:
		sum["difficulty"] = str(main.get("difficulty"))
		var pl = main.get("party")
		if pl is Array:
			sum["players"] = maxi(1, (pl as Array).size())


func _on_begun(_idx: int = 0) -> void:
	var ms = main.get("mission") if main != null else null
	var n := 0
	if ms != null and ms.get("events") is Array:
		for e in ms.get("events"):
			if e is Dictionary and str(e.get("type", "")) == "captive":
				n += 1
	_m["captives_total"] = n
	_m["x0"] = float(ms.get("spawn").x) if ms != null and ms.get("spawn") is Vector3 else 0.0
	_m["len"] = float(ms.get("length")) if ms != null and ms.get("length") != null else 200.0


func _on_cleared(idx: int = 0, stats: Dictionary = {}) -> void:
	_poll()
	if not (sum["cleared"] as Array).has(idx):
		(sum["cleared"] as Array).append(idx)
	sum["progress"] = 0.0
	(sum["m_deaths"] as Dictionary)[idx] = int(stats.get("deaths", 0))
	(sum["m_times"] as Dictionary)[idx] = float(stats.get("time", 9999.0))
	if _m.get("cont", false):
		feat("stubborn")
	var tot := int(_m.get("captives_total", 0))
	var freed := (_m.get("freed", {}) as Dictionary).size()
	if tot > 0 and freed >= tot:
		feat("intern_affairs")
	if main != null:
		var standing := 0
		for p in (main.get("players") as Array):
			if is_instance_valid(p) and bool(p.get("alive")):
				standing += 1
		if standing >= 4:
			feat("group_hug")
	if idx == 6 and int(sum["start"]) == 1:
		sum["cleared_game"] = true
	if idx == 7:
		sum["true_clear"] = true


func _on_all_out() -> void:
	_m["cont"] = true
	sum["continues"] = int(sum["continues"]) + 1


func _on_friend(_id: String, is_new: bool) -> void:
	sum["friends_met"] = int(sum["friends_met"]) + 1
	if is_new:
		sum["friends_new"] = int(sum["friends_new"]) + 1


## CORE's hook layer (when present): kill / boss_kill / vehicle_in / bomb / snack ...
func _on_hook(hname: String, data: Dictionary = {}) -> void:
	match hname:
		"kill":
			_hook_kills += 1
			sum["kills"] = maxi(int(sum["kills"]), _hook_kills)
			var tn = data.get("target")
			var k := str(data.get("kind", ""))
			if is_instance_valid(tn) and tn is Node and tn.get("kind") != null:
				k = str(tn.get("kind"))
			if AIRSHIPS.has(k):
				var from = data.get("by", data.get("from"))
				if is_instance_valid(from) and from is Node and (from as Node).is_in_group("bs_vehicle"):
					feat("kamikaze_kid")
				elif is_instance_valid(tn) and tn is Node3D and get_tree() != null:
					for v in get_tree().get_nodes_in_group("bs_vehicle"):
						if is_instance_valid(v) and str(v.get("state")) in ["ram", "dying"] and (v as Node3D).global_position.distance_to((tn as Node3D).global_position) < 16.0:
							feat("kamikaze_kid")
		"snack":
			sum["snacks"] = int(sum["snacks"]) + 1


func _physics_process(_delta: float) -> void:
	if main == null or not is_instance_valid(main):
		return
	_poll()


func _poll() -> void:
	var players = main.get("players")
	if not (players is Array):
		return
	var kills := 0
	var resc := 0
	for p in players:
		if not is_instance_valid(p):
			continue
		kills += int(p.get("kills")) if p.get("kills") != null else 0
		resc += int(p.get("rescues")) if p.get("rescues") != null else 0
		var slot := int(p.get("slot"))
		var b := int(p.get("bombs")) if p.get("bombs") != null else 0
		if _bombs.has(slot) and b < int(_bombs[slot]):
			sum["grenades"] = int(sum["grenades"]) + (int(_bombs[slot]) - b)
		_bombs[slot] = b
		var v = p.get("in_vehicle")
		if v != null and is_instance_valid(v):
			var vk := str(v.get("kind")) if v.get("kind") != null else str(v.name)
			if not _rides.has(vk):
				_rides[vk] = true
				sum["rides"] = _rides.size()
	sum["kills"] = maxi(int(sum["kills"]), kills)
	sum["rescues"] = maxi(int(sum["rescues"]), resc)
	if main.get("total_deaths") != null:
		sum["deaths"] = maxi(int(sum["deaths"]), int(main.get("total_deaths")))
	if int(sum["grenades"]) >= 40:
		feat("grenadier")
	if int(sum["rides"]) >= 3:
		feat("ride_sampler")
	_snack_t -= 1
	if _snack_t <= 0:
		_snack_t = 30
		var S = _snacks_scr()
		if S != null:
			var own = S.owned(main)
			if own is Array:
				sum["snacks"] = maxi(int(sum["snacks"]), (own as Array).size())
	# progress through the current mission
	var cam = main.get("cam")
	if cam != null and is_instance_valid(cam) and _m.has("len") and str(main.get("state")) == "playing":
		var fr := clampf((float(cam.global_position.x) - float(_m.get("x0", 0.0))) / maxf(float(_m["len"]), 1.0), 0.0, 1.0)
		sum["progress"] = maxf(float(sum["progress"]), fr)
	var tree := get_tree()
	if tree == null:
		return
	# captives (freed this mission)
	for c in tree.get_nodes_in_group("bs_captive"):
		if is_instance_valid(c) and bool(c.get("freed")):
			(_m.get("freed", {}) as Dictionary)[c.get_instance_id()] = true
	# bosses: count kills, Pea Brain
	for bnode in tree.get_nodes_in_group("bs_boss"):
		var bid := bnode.get_instance_id()
		if not _bosses.has(bid):
			_bosses[bid] = {"tainted": false, "done": false}
		var rec: Dictionary = _bosses[bid]
		if rec["done"]:
			continue
		var dead := bool(bnode.get("dying")) or not bool(bnode.get("alive"))
		if dead:
			rec["done"] = true
			sum["bosses"] = int(sum["bosses"]) + 1
			if not rec["tainted"]:
				feat("pea_brain")
			continue
		for p in players:
			if is_instance_valid(p) and bool(p.get("alive")):
				if str(p.get("weapon")) != "pistol" or (p.get("in_vehicle") != null and is_instance_valid(p.get("in_vehicle"))):
					rec["tainted"] = true
	# airships rammed (fallback when CORE has no hook)
	if not _hooked:
		for e in tree.get_nodes_in_group("bs_enemy"):
			if not is_instance_valid(e):
				continue
			var k := str(e.get("kind"))
			if not AIRSHIPS.has(k):
				continue
			var eid := e.get_instance_id()
			if not _enemies.has(eid):
				_enemies[eid] = true
			if not bool(e.get("alive")) and _enemies[eid] == true:
				_enemies[eid] = false
				for v in tree.get_nodes_in_group("bs_vehicle"):
					if is_instance_valid(v) and str(v.get("state")) in ["ram", "dying"] and (v as Node3D).global_position.distance_to((e as Node3D).global_position) < 16.0:
						feat("kamikaze_kid")


func summary() -> Dictionary:
	if main != null and is_instance_valid(main):
		_poll()
	return sum.duplicate(true)
