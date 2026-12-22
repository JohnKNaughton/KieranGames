extends RefCounted
## BIOSLOP END-OF-RUN AWARDS (AWARDS agent): per-player stats + silly trophies on a podium.
##
## TRACKING (SHELL wires it at run start; works on any bs_main):
##   var A = load("res://scripts/bs_awards.gd")
##   A.begin(main, party)        -> a fresh tracker node "BsAwards" under main (old one replaced)
##   A.tracker(main)             -> the tracker or null
##   trk.result()                -> {"mode": "run", "players": [stat Dictionaries], "started": n, "cleared": n}
##   Stats per player (from main.hook + polling, keyed by hero slot): kills, deaths, falls, revived,
##   rescues (captives), friends, shots, hits, bombs, pickups, boss_dmg, hurt, air (s), jumps,
##   walljumps, ride {kind: seconds}, ride_kills, score; plus slot, hero, color.
##   Shots fired by a ride count for its rider (the ride passes the hero as shooter); blasts by a
##   ride count for its last driver (`ride.slot`).
##
## PODIUM (after a run, or after a PILLOW BRAWL round):
##   A.show(parent, result, pads, done: Callable, flow = null) -> Control (full screen, own CanvasLayer)
##   `result` = trk.result(), or for a brawl: {"mode": "brawl", "players": [{slot, hero, color,
##   score, bonks, kos, ...any run stat}]}. ✕ (any device) after a short beat calls `done` and frees it.
##   A.pick(players, mode) -> Array (per player: Array of award Dictionaries {id, name, blurb, stat})
##   Every player gets 1-2 awards, never 0 (a fallback trophy if nothing stood out).
##   A.stat_line(player) -> String   e.g. "8 splats · 2 naps · 61% aim"
## Tests: bs_steps_awards.gd (`-- --steps=awards`), shots `awards_podium_1p` / `awards_podium_4p`.

const UI := preload("res://scripts/ui_kit.gd")
const PAUSE := preload("res://scripts/bs_pause.gd")
const HEROES_PATH := "res://scripts/bs_heroes.gd"
const ROSTER_PATH := "res://scripts/bs_roster.gd"

const GOLD := Color("ffd23f")
const SLIME := Color("9bff3a")
const RIDE_NAMES := {"slop_tank": "Tank", "slop_camel": "Camel", "bubble_sub": "Sub", "moon_buggy": "Buggy",
	"jet_pod": "Jet", "hop_mech": "Hop Mech", "mega_mech": "Mega Mech"}

## The trophy shelf. how: max | min. min_v: the value must reach this (max) / stay at or under it
## (min). w: how much we like handing it out. mode: run | brawl | any. need_shots: accuracy gates.
const CATALOG := [
	{"id": "shredder", "name": "Slop Shredder", "blurb": "Splatted the most slop.", "stat": "kills", "how": "max", "min_v": 5, "w": 1.0, "mode": "any"},
	{"id": "napper", "name": "Professional Napper", "blurb": "Most naps taken mid-battle.", "stat": "deaths", "how": "max", "min_v": 2, "w": 1.5, "mode": "run"},
	{"id": "untouchable", "name": "Untouchable Noodle", "blurb": "Never went down. Not once.", "stat": "deaths", "how": "min", "min_v": 0, "w": 1.3, "mode": "run"},
	{"id": "saviour", "name": "Saved Everyone", "blurb": "Freed the most captives.", "stat": "rescues", "how": "max", "min_v": 1, "w": 1.4, "mode": "run"},
	{"id": "butterfingers", "name": "Butterfingers", "blurb": "Fell off the most things.", "stat": "falls", "how": "max", "min_v": 1, "w": 1.6, "mode": "run"},
	{"id": "hogger", "name": "Hogged the Ride", "blurb": "Wouldn't share the wheel.", "stat": "ride_top", "how": "max", "min_v": 10.0, "w": 1.5, "mode": "any"},
	{"id": "pacifist", "name": "Pacifist", "blurb": "Fewest splats. Peace and love.", "stat": "kills", "how": "min", "min_v": 2, "w": 1.2, "mode": "run", "multi": true},
	{"id": "goblin", "name": "Bomb Goblin", "blurb": "Threw the most goo bombs.", "stat": "bombs", "how": "max", "min_v": 4, "w": 1.3, "mode": "any"},
	{"id": "eagle", "name": "Eagle Eyeballs", "blurb": "Best aim in the squad.", "stat": "acc", "how": "max", "min_v": 0.45, "w": 1.1, "mode": "any", "need_shots": 25},
	{"id": "spray", "name": "Spray and Pray", "blurb": "Most shots missed. Bold!", "stat": "misses", "how": "max", "min_v": 60, "w": 1.0, "mode": "any"},
	{"id": "trigger", "name": "Trigger Happy", "blurb": "Never let go of fire.", "stat": "shots", "how": "max", "min_v": 80, "w": 0.8, "mode": "any"},
	{"id": "vacuum", "name": "Snack Vacuum", "blurb": "Hoovered up the most pickups.", "stat": "pickups", "how": "max", "min_v": 3, "w": 1.0, "mode": "any"},
	{"id": "bully", "name": "Boss Bully", "blurb": "Dealt the most boss damage.", "stat": "boss_dmg", "how": "max", "min_v": 20.0, "w": 1.3, "mode": "run"},
	{"id": "flyer", "name": "Frequent Flyer", "blurb": "Spent the most time airborne.", "stat": "air", "how": "max", "min_v": 15.0, "w": 0.9, "mode": "any"},
	{"id": "social", "name": "Social Butterfly", "blurb": "Made the most new friends.", "stat": "friends", "how": "max", "min_v": 1, "w": 1.2, "mode": "run"},
	{"id": "sponge", "name": "Bullet Sponge", "blurb": "Took the most hits for the team.", "stat": "hurt", "how": "max", "min_v": 6, "w": 1.0, "mode": "any"},
	{"id": "ninelives", "name": "Nine Lives", "blurb": "Got revived the most.", "stat": "revived", "how": "max", "min_v": 1, "w": 1.2, "mode": "run"},
	{"id": "bouncy", "name": "Bouncy Castle", "blurb": "Jumped the most. Boing!", "stat": "jumps", "how": "max", "min_v": 40, "w": 0.8, "mode": "any"},
	{"id": "wallhug", "name": "Wall Hugger", "blurb": "Most wall jumps. Loves walls.", "stat": "walljumps", "how": "max", "min_v": 3, "w": 1.0, "mode": "any"},
	{"id": "roadrage", "name": "Road Rage", "blurb": "Most splats from a ride.", "stat": "ride_kills", "how": "max", "min_v": 3, "w": 1.2, "mode": "any"},
	{"id": "grounded", "name": "Feet Firmly Planted", "blurb": "Least time in the air.", "stat": "air", "how": "min", "min_v": 6.0, "w": 0.7, "mode": "run", "multi": true},
	{"id": "pillow_champ", "name": "Pillow Champ", "blurb": "Bonked the most buddies.", "stat": "bonks", "how": "max", "min_v": 1, "w": 1.6, "mode": "brawl"},
	{"id": "pincushion", "name": "Pillow Pincushion", "blurb": "Got poofed the most.", "stat": "kos", "how": "max", "min_v": 1, "w": 1.4, "mode": "brawl"},
	{"id": "feather", "name": "Light as a Feather", "blurb": "Got poofed the least.", "stat": "kos", "how": "min", "min_v": 1, "w": 1.1, "mode": "brawl", "multi": true},
]
## Nobody leaves empty-handed.
const FALLBACKS := [
	{"id": "moral", "name": "Moral Support", "blurb": "The squad's number one fan."},
	{"id": "vibes", "name": "Vibes Manager", "blurb": "Kept the mood immaculate."},
	{"id": "showed", "name": "Showed Up!", "blurb": "And honestly? That's enough."},
	{"id": "snackholder", "name": "Snack Holder", "blurb": "Somebody had to hold the snacks."},
]


# ================================================================ tracking

static func begin(main: Node, party: Array = []) -> Node:
	if main == null:
		return null
	var old := main.get_node_or_null("BsAwards")
	if old != null:
		main.remove_child(old)
		old.queue_free()
	var trk := Tracker.new()
	trk.name = "BsAwards"
	trk.party = party.duplicate(true)
	main.add_child(trk)
	trk.setup(main)
	return trk


static func tracker(main: Node) -> Node:
	return main.get_node_or_null("BsAwards") if main != null and is_instance_valid(main) else null


static func blank_stats(slot: int, hero: String = "", col: Color = Color.WHITE) -> Dictionary:
	return {"slot": slot, "hero": hero, "color": col, "kills": 0, "deaths": 0, "falls": 0, "revived": 0, "rescues": 0,
		"friends": 0, "shots": 0, "hits": 0, "bombs": 0, "pickups": 0, "boss_dmg": 0.0, "hurt": 0, "air": 0.0,
		"jumps": 0, "walljumps": 0, "ride": {}, "ride_kills": 0, "score": 0, "bonks": 0, "kos": 0}


class Tracker:
	extends Node
	var main: Node = null
	var party: Array = []
	var stats: Dictionary = {}       # slot -> stats
	var started := 0
	var cleared := 0

	func setup(m: Node) -> void:
		main = m
		process_mode = Node.PROCESS_MODE_PAUSABLE
		if main.has_signal("hook") and not main.hook.is_connected(_on_hook):
			main.hook.connect(_on_hook)
		for e in party:
			if e is Dictionary:
				_row(int(e.get("slot", 0)))

	func _row(slot: int) -> Dictionary:
		if not stats.has(slot):
			var hero := ""
			var col := Color.WHITE
			for e in party:
				if e is Dictionary and int(e.get("slot", -1)) == slot:
					hero = str(e.get("hero", ""))
					col = e.get("color", Color.WHITE) if e.get("color") is Color else Color.WHITE
			var d := {"slot": slot, "hero": hero, "color": col, "kills": 0, "deaths": 0, "falls": 0, "revived": 0, "rescues": 0,
				"friends": 0, "shots": 0, "hits": 0, "bombs": 0, "pickups": 0, "boss_dmg": 0.0, "hurt": 0, "air": 0.0,
				"jumps": 0, "walljumps": 0, "ride": {}, "ride_kills": 0, "score": 0, "bonks": 0, "kos": 0}
			stats[slot] = d
		return stats[slot]

	## The hero slot behind a node: a hero, or a ride (its last driver), else -1.
	func slot_of(n) -> int:
		if n == null or not (n is Object) or not is_instance_valid(n):
			return -1
		var o := n as Object
		if o is Node and (o as Node).is_in_group("bs_vehicle"):
			var s = o.get("slot")
			return int(s) if s != null else -1
		if o.get("hero_id") != null and o.get("slot") != null:
			return int(o.get("slot"))
		return -1

	func _is_ride(n) -> bool:
		return n != null and n is Node and is_instance_valid(n) and (n as Node).is_in_group("bs_vehicle")

	func _on_hook(nm: String, d: Dictionary) -> void:
		match nm:
			"mission_start":
				started += 1
			"mission_clear":
				cleared += 1
			"kill":
				var s := slot_of(d.get("by"))
				if s >= 0:
					var r := _row(s)
					r["kills"] = int(r["kills"]) + 1
					var by = d.get("by")
					if _is_ride(by) or (by is Object and is_instance_valid(by) and (by as Object).get("in_vehicle") != null):
						r["ride_kills"] = int(r["ride_kills"]) + 1
			"bullet_hit":
				var s2 := slot_of(d.get("by"))
				if s2 >= 0:
					var r2 := _row(s2)
					r2["hits"] = int(r2["hits"]) + 1
					var tn = d.get("target")
					if tn is Node and is_instance_valid(tn) and (tn as Node).is_in_group("bs_boss"):
						r2["boss_dmg"] = float(r2["boss_dmg"]) + float(d.get("dmg", 0.0))
			"captive":
				var s3 := slot_of(d.get("by"))
				if s3 >= 0:
					_row(s3)["rescues"] = int(_row(s3)["rescues"]) + 1
			"shot":
				_add(d, "shots", maxi(1, int(d.get("count", 1))))
			"bomb":
				_add(d, "bombs", 1)
			"pickup":
				_add(d, "pickups", 1)
			"friend":
				if bool(d.get("new", true)):
					_add(d, "friends", 1)
			"revive":
				_add(d, "revived", 1)
			"hurt":
				_add(d, "hurt", 1)
			"jump":
				_add(d, "jumps", 1)
			"wall_jump":
				_add(d, "walljumps", 1)
			"down":
				_add(d, "deaths", 1)
				var p = d.get("player")
				if p is Object and is_instance_valid(p) and str((p as Object).get("last_hit_kind")) == "fell":
					_add(d, "falls", 1)

	func _add(d: Dictionary, key: String, n) -> void:
		var s := slot_of(d.get("player"))
		if s < 0:
			return
		var r := _row(s)
		r[key] = r[key] + n

	func _physics_process(delta: float) -> void:
		if main == null or not is_instance_valid(main):
			return
		var ps = main.get("players")
		if not (ps is Array):
			return
		for p in ps:
			if not (p is Node3D) or not is_instance_valid(p) or p.get("alive") == false:
				continue
			var r := _row(int(p.get("slot")))
			if str(r["hero"]) == "" and p.get("hero_id") != null:
				r["hero"] = str(p.get("hero_id"))
				r["color"] = p.get("color") if p.get("color") is Color else Color.WHITE
			var v = p.get("in_vehicle")
			if v != null and is_instance_valid(v):
				var k := str(v.get("kind"))
				var rd: Dictionary = r["ride"]
				rd[k] = float(rd.get(k, 0.0)) + delta
			elif p is CharacterBody3D and not (p as CharacterBody3D).is_on_floor():
				r["air"] = float(r["air"]) + delta

	## A snapshot for the podium (scores read from the live heroes).
	func result() -> Dictionary:
		var ps = main.get("players") if main != null and is_instance_valid(main) else null
		if ps is Array:
			for p in ps:
				if p is Node and is_instance_valid(p) and p.get("slot") != null:
					var r := _row(int(p.get("slot")))
					r["score"] = int(p.get("score")) if p.get("score") != null else 0
					if str(r["hero"]) == "" and p.get("hero_id") != null:
						r["hero"] = str(p.get("hero_id"))
						r["color"] = p.get("color") if p.get("color") is Color else Color.WHITE
		var keys := stats.keys()
		keys.sort()
		var out: Array = []
		for k in keys:
			out.append((stats[k] as Dictionary).duplicate(true))
		return {"mode": "run", "players": out, "started": started, "cleared": cleared}


# ================================================================ picking awards

static func value_of(p: Dictionary, stat: String):
	match stat:
		"acc":
			var sh := int(p.get("shots", 0))
			return clampf(float(p.get("hits", 0)) / float(sh), 0.0, 1.0) if sh > 0 else 0.0
		"misses":
			return maxi(0, int(p.get("shots", 0)) - int(p.get("hits", 0)))
		"ride_top":
			return _ride_top(p)[1]
	return p.get(stat, 0)


static func _ride_top(p: Dictionary) -> Array:
	var best := ""
	var bt := 0.0
	var rd = p.get("ride", {})
	if rd is Dictionary:
		for k in rd.keys():
			if float(rd[k]) > bt:
				bt = float(rd[k])
				best = str(k)
	return [best, bt]


static func _eligible(p: Dictionary, aw: Dictionary) -> bool:
	if aw.has("need_shots") and int(p.get("shots", 0)) < int(aw["need_shots"]):
		return false
	return true


static func _award_of(aw: Dictionary, p: Dictionary) -> Dictionary:
	var a := {"id": str(aw["id"]), "name": str(aw["name"]), "blurb": str(aw["blurb"]), "stat": str(aw.get("stat", ""))}
	if str(aw["id"]) == "hogger":
		var k := str(_ride_top(p)[0])
		a["name"] = "Hogged the " + str(RIDE_NAMES.get(k, k.capitalize()))
	return a


static func pick(players: Array, mode: String = "run") -> Array:
	var n := players.size()
	var out: Array = []
	for i in n:
		out.append([])
	if n == 0:
		return out
	var cands: Array = []
	for aw in CATALOG:
		var am := str(aw.get("mode", "any"))
		if am != "any" and am != mode:
			continue
		var how := str(aw["how"])
		var vals: Array = []
		var best = null
		for p in players:
			if not _eligible(p, aw):
				vals.append(null)
				continue
			var v = value_of(p, str(aw["stat"]))
			vals.append(v)
			if best == null or (how == "max" and v > best) or (how == "min" and v < best):
				best = v
		if best == null:
			continue
		if how == "max" and best < aw["min_v"]:
			continue
		if how == "min" and best > aw["min_v"]:
			continue
		if how == "min" and n == 1 and not bool(aw.get("solo_min", true)):
			continue
		var winners: Array = []
		var second = null
		for i in n:
			if vals[i] == null:
				continue
			if vals[i] == best:
				winners.append(i)
			elif second == null or (how == "max" and vals[i] > second) or (how == "min" and vals[i] < second):
				second = vals[i]
		if n > 1 and winners.size() == n:
			continue   # everybody tied: not special
		if winners.size() > 1 and not bool(aw.get("multi", false)) and winners.size() > 2:
			continue
		var dom := 1.0
		if second != null:
			if how == "max":
				dom = (float(best) + 1.0) / (float(second) + 1.0)
			else:
				dom = (float(second) + 1.0) / (float(best) + 1.0)
		cands.append({"aw": aw, "winners": winners, "s": float(aw["w"]) * minf(dom, 4.0) / float(winners.size())})
	cands.sort_custom(func(a, b): return float(a["s"]) > float(b["s"]))
	for c in cands:
		var ws: Array = c["winners"]
		var room := true
		for i in ws:
			if (out[i] as Array).size() >= 2:
				room = false
		if not room:
			continue
		for i in ws:
			(out[i] as Array).append(_award_of(c["aw"], players[i]))
	var fb := 0
	for i in n:
		if (out[i] as Array).is_empty():
			var f: Dictionary = FALLBACKS[fb % FALLBACKS.size()]   # each left-out hero a different one
			fb += 1
			(out[i] as Array).append({"id": str(f["id"]), "name": str(f["name"]), "blurb": str(f["blurb"]), "stat": ""})
	return out


## "8 splats · 2 naps · 61% aim" (+ the stat behind their first award if it adds something).
static func stat_line(p: Dictionary, first_stat: String = "", mode: String = "run") -> String:
	var parts: Array = []
	if mode == "brawl":
		var bk := int(p.get("bonks", 0))
		var ko := int(p.get("kos", 0))
		parts.append("%d bonk%s" % [bk, "" if bk == 1 else "s"])
		parts.append("%d poof%s" % [ko, "" if ko == 1 else "s"])
	else:
		var k := int(p.get("kills", 0))
		parts.append("%d splat%s" % [k, "" if k == 1 else "s"])
		var d := int(p.get("deaths", 0))
		parts.append("%d nap%s" % [d, "" if d == 1 else "s"])
	var extra := ""
	match first_stat:
		"acc", "misses":
			extra = "%d%% aim" % int(round(float(value_of(p, "acc")) * 100.0))
		"ride_top":
			var rt := _ride_top(p)
			extra = "%s in the %s" % [_clock(float(rt[1])), str(RIDE_NAMES.get(str(rt[0]), str(rt[0])))]
		"rescues":
			extra = "%d rescued" % int(p.get("rescues", 0))
		"falls":
			extra = "%d tumbles" % int(p.get("falls", 0))
		"bombs":
			extra = "%d bombs" % int(p.get("bombs", 0))
		"boss_dmg":
			extra = "%d boss dmg" % int(p.get("boss_dmg", 0.0))
		"air":
			extra = "%s airborne" % _clock(float(p.get("air", 0.0)))
		"pickups":
			extra = "%d pickups" % int(p.get("pickups", 0))
		"friends":
			extra = "%d new friends" % int(p.get("friends", 0))
		"hurt":
			extra = "%d ouches" % int(p.get("hurt", 0))
		"revived":
			extra = "%d revives" % int(p.get("revived", 0))
		"jumps":
			extra = "%d jumps" % int(p.get("jumps", 0))
		"walljumps":
			extra = "%d wall jumps" % int(p.get("walljumps", 0))
		"shots":
			extra = "%d shots" % int(p.get("shots", 0))
		"ride_kills":
			extra = "%d ride splats" % int(p.get("ride_kills", 0))
	if extra == "" and int(p.get("shots", 0)) >= 10:
		extra = "%d%% aim" % int(round(float(value_of(p, "acc")) * 100.0))
	if extra != "":
		parts.append(extra)
	return " · ".join(parts)


static func _clock(s: float) -> String:
	var t := int(round(s))
	return "%d:%02d" % [floori(t / 60.0), t % 60] if t >= 60 else "%ds" % t


# ================================================================ the podium

static func show(parent: Node, result: Dictionary, pads = null, done: Callable = Callable(), flow = null) -> Control:
	var mode := str(result.get("mode", "run"))
	var players: Array = result.get("players", [])
	var awards := pick(players, mode)
	var lines: Array = []
	for i in players.size():
		var fa: Array = awards[i]
		lines.append(stat_line(players[i], str(fa[0].get("stat", "")) if not fa.is_empty() else "", mode))
	# podium order: best score first
	var order: Array = range(players.size())
	order.sort_custom(func(a, b):
		var sa := int(players[a].get("score", 0)) + int(players[a].get("bonks", 0)) * 100
		var sb := int(players[b].get("score", 0)) + int(players[b].get("bonks", 0)) * 100
		return sa > sb if sa != sb else int(a) < int(b))
	var layer := CanvasLayer.new()
	layer.layer = 60
	layer.name = "BsAwardsLayer"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	var pod := Podium.new()
	pod.players = players
	pod.awards = awards
	pod.lines = lines
	pod.order = order
	pod.mode = mode
	pod.pads = pads
	pod.flow = flow
	pod.done_cb = done
	layer.add_child(pod)
	pod.build()
	return pod


class Podium:
	extends Control
	signal finished
	var players: Array = []
	var awards: Array = []
	var lines: Array = []
	var order: Array = []          # player indices, best first
	var mode := "run"
	var pads
	var flow
	var done_cb: Callable = Callable()
	var auto_close := -1.0         # >= 0: closes by itself this long after ✕ is allowed (test harness runs)
	var t := 0.0
	var closed := false
	var heroes: Array = []         # per player index: model or null
	var places: Dictionary = {}    # player index -> rank (0 = 1st)
	var cam: Camera3D
	var vp: SubViewport
	var overlay: Control
	var _own_pads := false
	var _conf: Array = []

	const STEP_H := [1.3, 0.9, 0.6, 0.35]
	const STEP_COL := [Color("ffd23f"), Color("c9d4e0"), Color("e0905a"), Color("8fd46a")]

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		process_mode = Node.PROCESS_MODE_ALWAYS

	## podium x for a rank among n (1st centre, 2nd left, 3rd right, 4th far right)
	func _x_of(rank: int, n: int) -> float:
		var gap := 2.7
		if n == 1:
			return 0.0
		if n == 2:
			return [-gap * 0.5, gap * 0.5][rank]
		var xs := [0.0, -gap, gap, gap * 2.0]
		var shift := -gap * 0.5 if n == 4 else 0.0
		return float(xs[rank]) + shift

	func build() -> void:
		if pads == null:
			pads = PAUSE.Pads.new()
			_own_pads = true
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(svc)
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_2X
		svc.add_child(vp)
		var root := Node3D.new()
		vp.add_child(root)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.75, 0.75, 0.85)
		e.ambient_light_energy = 0.7
		env.environment = e
		root.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, -30, 0)
		sun.light_energy = 1.1
		root.add_child(sun)
		cam = Camera3D.new()
		cam.fov = 34.0
		root.add_child(cam)
		var n := players.size()
		var span := 2.7 * maxf(1.0, float(n - 1)) + 2.6
		var dist := 11.8 + maxf(0.0, span * 1.1 - 11.8)
		cam.position = Vector3(0, 2.6, dist)
		cam.look_at_from_position(cam.position, Vector3(0, 1.05, 0), Vector3.UP)
		var H = load(HEROES_PATH) if ResourceLoader.exists(HEROES_PATH) else null
		heroes.resize(n)
		for rank in order.size():
			var i: int = order[rank]
			places[i] = rank
			var x := _x_of(rank, n)
			var h: float = STEP_H[mini(rank, 3)]
			var blk := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.3, h, 1.8)
			blk.mesh = bm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = STEP_COL[mini(rank, 3)]
			mat.roughness = 0.6
			blk.material_override = mat
			blk.position = Vector3(x, h * 0.5, 0)
			root.add_child(blk)
			var num := Label3D.new()
			num.text = str(rank + 1)
			num.font_size = 120
			num.outline_size = 24
			num.modulate = Color.WHITE
			num.outline_modulate = Color(0.1, 0.07, 0.13)
			num.position = Vector3(x, h * 0.5, 0.92)
			num.pixel_size = 0.006
			root.add_child(num)
			var p: Dictionary = players[i]
			var model: Node3D = null
			if H != null:
				model = H.build(str(p.get("hero", "")), p.get("color", Color.WHITE) if p.get("color") is Color else Color.WHITE)
			if model != null:
				model.position = Vector3(x, h, 0.1)
				model.rotation.y = 1.1   # a strong 3/4 turn: the raised blaster swings out to the side, clear of the face
				root.add_child(model)
			heroes[i] = model
		overlay = Control.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(overlay)
		overlay.draw.connect(_draw_overlay)
		_sfx("drumroll")   # AUDIO: the podium drumroll (cymbal at ~2.2 s)

	func _sfx(id: String) -> void:
		if flow != null and is_instance_valid(flow) and flow.has_method("sfx"):
			flow.sfx(id)

	## seconds until card k (by podium rank) pops in
	func _reveal_at(rank: int) -> float:
		return 0.5 + float(players.size() - 1 - rank) * 0.45

	func can_close() -> bool:
		return t >= _reveal_at(0) + 0.6

	func _process(delta: float) -> void:
		if closed:
			return
		var t0 := t
		t += delta
		if _own_pads:
			pads.poll(minf(delta, 0.1))
		for i in heroes.size():
			var m = heroes[i]
			if m != null and is_instance_valid(m) and m.has_method("pose"):
				var rank := int(places.get(i, 3))
				m.pose("win" if rank == 0 and t > _reveal_at(0) else "cheer", t + float(i) * 0.37, Vector2.ZERO)
		for rank in order.size():
			var at := _reveal_at(rank)
			if t0 < at and t >= at:
				_sfx("trophy_ding")
				if rank == 0:
					_sfx("feat_trumpet")
					_sfx("crowd_ooh")
				elif rank == order.size() - 1:
					_sfx("crowd_aww")   # last place: a sympathetic "aww"
				_burst(rank)
		for c in _conf:
			c["v"] = (c["v"] as Vector2) + Vector2(0, 520.0) * delta
			c["p"] = (c["p"] as Vector2) + (c["v"] as Vector2) * delta
			c["life"] = float(c["life"]) - delta
		_conf = _conf.filter(func(c): return float(c["life"]) > 0.0)
		if can_close() and pads != null and pads.any_p("ok") != -99:
			close()
		elif auto_close >= 0.0 and t >= _reveal_at(0) + 0.6 + auto_close:
			close()
		queue_redraw()
		if overlay != null:
			overlay.queue_redraw()

	func _burst(rank: int) -> void:
		var c := _col_x(order[rank])
		for k in 26:
			var a := randf_range(-PI * 0.9, -PI * 0.1)
			_conf.append({"p": Vector2(c, size.y * 0.3), "v": Vector2(cos(a), sin(a)) * randf_range(250.0, 620.0),
				"life": randf_range(0.8, 1.6), "c": Color.from_hsv(randf(), 0.7, 1.0), "r": randf_range(4.0, 8.0)})

	func close() -> void:
		if closed:
			return
		closed = true
		_sfx("ui_ok")
		finished.emit()
		var cb := done_cb
		var lay := get_parent()
		if lay != null:
			lay.queue_free()
		else:
			queue_free()
		if cb.is_valid():
			cb.call()

	## screen x of player i's podium column
	func _col_x(i: int) -> float:
		var m = heroes[i] if i < heroes.size() else null
		var x := _x_of(int(places.get(i, 0)), players.size())
		var w := Vector3(x, 1.0, 0)
		if m != null and is_instance_valid(m):
			w = (m as Node3D).global_position
		if cam != null and vp != null and cam.is_inside_tree():
			var sp := cam.unproject_position(w)
			var vs := Vector2(vp.size)
			if vs.x > 0.0:
				return sp.x * size.x / vs.x
		return size.x * 0.5

	func _draw() -> void:
		# backdrop: a warm stage gradient with spotlights
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.07, 0.05, 0.14))
		for k in 12:
			var f := float(k) / 12.0
			draw_rect(Rect2(0, size.y * (0.35 + f * 0.05), size.x, size.y * 0.06), Color(0.25, 0.12, 0.35, 0.05))
		for k in 3:
			var cx := size.x * (0.2 + 0.3 * float(k)) + sin(t * 0.7 + k) * 60.0
			var pts := PackedVector2Array([Vector2(cx - 20, 0), Vector2(cx + 20, 0), Vector2(cx + 220, size.y * 0.72), Vector2(cx - 220, size.y * 0.72)])
			draw_colored_polygon(pts, Color(1.0, 0.95, 0.7, 0.05))
		draw_rect(Rect2(0, size.y * 0.66, size.x, size.y * 0.34), Color(0.12, 0.08, 0.2))

	func _draw_overlay() -> void:
		var ci := overlay
		var s := minf(size.x / 1600.0, size.y / 900.0)
		var f := UI.font()
		var title := "PILLOW BRAWL TROPHIES!" if mode == "brawl" else "TROPHY TIME!"
		var bob := sin(t * 3.0) * 4.0 * s
		UI.draw_text(ci, f, Vector2(0, 92 * s + bob), title, int(76 * s), GOLD, int(12 * s), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var n := players.size()
		var cw := minf(380.0 * s, size.x / float(maxi(1, n)) - 16.0 * s)
		# cards sit in even columns, left to right in the heroes' podium order on screen
		var by_x: Array = range(n)
		by_x.sort_custom(func(a, b): return _x_of(int(places.get(a, 0)), n) < _x_of(int(places.get(b, 0)), n))
		for rank in order.size():
			var i: int = order[rank]
			var at := _reveal_at(rank)
			if t < at:
				continue
			var pop := clampf((t - at) / 0.25, 0.0, 1.0)
			var sc := 1.0 + sin(pop * PI) * 0.12
			var p: Dictionary = players[i]
			var col: Color = p.get("color", Color.WHITE) if p.get("color") is Color else Color.WHITE
			var aw: Array = awards[i]
			var ch := (84.0 + 78.0 * float(aw.size()) + 44.0) * s
			var cx := size.x * (float(by_x.find(i)) + 0.5) / float(n) if n > 2 else clampf(_col_x(i), cw * 0.5 + 6.0, size.x - cw * 0.5 - 6.0)
			var cr := Rect2(cx - cw * 0.5 * sc, size.y - ch - 26.0 * s, cw * sc, ch)
			UI.draw_rr(ci, cr.grow(4.0 * s), Color(0, 0, 0, 0.6 * pop), 18.0 * s)
			UI.draw_rr(ci, cr, Color(0.08, 0.07, 0.17, 0.95 * pop), 16.0 * s)
			UI.draw_rr(ci, Rect2(cr.position, Vector2(cr.size.x, 8.0 * s)), col, 4.0 * s)
			var y := cr.position.y + 44.0 * s
			UI.draw_text(ci, f, Vector2(cr.position.x, y), "%s  %s" % [str(p.get("tag", "P%d" % (int(p.get("slot", i)) + 1))), _hero_name(str(p.get("hero", "")))], int(30 * s), col, int(6 * s), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
			y += 16.0 * s
			for a in aw:
				y += 40.0 * s
				_trophy(ci, Vector2(cr.position.x + 30.0 * s, y - 12.0 * s), 15.0 * s)
				UI.draw_text(ci, f, Vector2(cr.position.x + 60.0 * s, y), str(a["name"]), int(30 * s), GOLD, int(6 * s), HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 68.0 * s)
				y += 32.0 * s
				var bw := cr.size.x - 68.0 * s
				UI.draw_text(ci, UI.font_regular(), Vector2(cr.position.x + 60.0 * s, y), str(a["blurb"]), _fit(str(a["blurb"]), int(24 * s), bw, int(19 * s)), Color(1, 1, 1, 0.9), int(4 * s), HORIZONTAL_ALIGNMENT_LEFT, bw)
				y += 2.0 * s
			y += 42.0 * s
			UI.draw_text(ci, UI.font_regular(), Vector2(cr.position.x, y), str(lines[i]), _fit(str(lines[i]), int(24 * s), cr.size.x - 16.0 * s, int(19 * s)), Color("9ad7f5"), int(4 * s), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
		for c in _conf:
			var rr := float(c["r"]) * s
			ci.draw_rect(Rect2((c["p"] as Vector2) - Vector2(rr, rr * 0.5), Vector2(rr * 2.0, rr)), Color(c["c"], clampf(float(c["life"]) * 2.0, 0.0, 1.0)))
		if can_close():
			var a2 := 0.6 + 0.4 * sin(t * 5.0)
			UI.draw_text(ci, f, Vector2(0, 44 * s), "✕ / ENTER: CONTINUE", int(27 * s), Color(1, 1, 1, a2), int(6 * s), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 28.0 * s)

	## biggest size from fs down to lo at which text fits width w (regular font)
	func _fit(text: String, fs: int, w: float, lo: int) -> int:
		var k := fs
		while k > lo and UI.font_regular().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x > w:
			k -= 1
		return k

	func _trophy(ci: CanvasItem, c: Vector2, r: float) -> void:
		var ink := Color(0.1, 0.07, 0.13)
		var cup := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r * 0.6, r * 0.3), c + Vector2(-r * 0.6, r * 0.3)])
		ci.draw_rect(Rect2(c + Vector2(-r * 0.7, r * 0.6), Vector2(r * 1.4, r * 0.45)), ink)
		ci.draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.2), Vector2(r * 0.4, r * 0.5)), GOLD.darkened(0.2))
		ci.draw_colored_polygon(cup, GOLD)
		ci.draw_polyline(PackedVector2Array([cup[0], cup[1], cup[2], cup[3], cup[0]]), ink, maxf(1.0, r * 0.15))
		ci.draw_arc(c + Vector2(-r, -r * 0.45), r * 0.4, PI * 0.5, PI * 1.5, 8, GOLD, maxf(1.0, r * 0.2))
		ci.draw_arc(c + Vector2(r, -r * 0.45), r * 0.4, -PI * 0.5, PI * 0.5, 8, GOLD, maxf(1.0, r * 0.2))

	func _hero_name(id: String) -> String:
		if id == "" or not ResourceLoader.exists(ROSTER_PATH):
			return id.capitalize()
		var R = load(ROSTER_PATH)
		if str(R.entry(R.index_of(id)).get("id", "")) != id:
			return id.replace("_", " ").capitalize()
		return str(R.name_of(id))
