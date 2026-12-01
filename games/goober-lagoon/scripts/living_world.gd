extends Node
## Living world: villagers keep a daily routine on Gullhaven and Windmere.
## main.gd adds this in _ambient (after the critters director).
##   - extra townsfolk walk between spots by the clock: stalls / the dock by day,
##     the Salty Gull tavern porch or the Gullhaven bonfire in the evening, home
##     (indoors: hidden, windows lit) at night. Old Tam naps on his bench (zz),
##     Watchman Ned walks the harbour road with a lantern after dark.
##   - quest folk NEVER move: some just doze at night (npc.gd `sleepy`, "z z Z")
##     and wake when Wren talks to them.
##   - shops close at night: "CLOSED" signs on Kettle's and the market stalls.
##     Kettle's has a night bell: ring it and a sleepy Mama Kettle serves Wren
##     anyway (grumbling). Pim's pebble stand closes too.
## Villagers stay well clear (>5 m) of the quest NPCs the tests talk to.
##   add_sites(main, sites)   extra critter spots (roof cats, hives, harbours)

const Toon = preload("res://scripts/toon.gd")
const NPCScript = preload("res://scripts/npc.gd")
const SideScript = preload("res://scripts/side_content.gd")

const G := 2.2

var home: Node3D
var wm: Node3D
var walkers: Array = []
var evening_props: Array = []    # visible ~17:00-24:00
var night_signs: Array = []      # visible at night (shops closed)
var kettle
var bell_spot
var t := 0.0
var tick := 0.0
var was_night := -1


## Extra critter slots (critters.gd reads "roofs", "hives", "harbours").
static func add_sites(main: Node3D, sites: Dictionary) -> void:
	var space := main.get_world_3d().direct_space_state
	var roofs: Array = []
	var wmn = main.world.windmere if main.world and "windmere" in main.world else null
	var probes: Array = [[main.home, Vector3(6, 0, 31)]]
	if wmn:
		for rp in wmn.roof_probes():
			probes.append([wmn, Vector3(rp.x, 0, rp.z)])
	for pr in probes:
		var n: Node3D = pr[0]
		var lp: Vector3 = pr[1]
		var q := PhysicsRayQueryParameters3D.create(n.to_global(lp + Vector3(0, 30, 0)), n.to_global(lp), 1)
		var hit := space.intersect_ray(q)
		if hit:
			roofs.append(hit.position)
	sites["roofs"] = roofs
	var harb: Array = [main.home.to_global(Vector3(68, 0, 4))]
	if wmn:
		sites["hives"] = [wmn.to_global(wmn.hive_spot())]
		harb.append(wmn.to_global(Vector3(-128, 0, 4)))
	sites["harbours"] = harb


func _ready() -> void:
	name = "LivingWorld"
	var m = Game.main
	home = m.home
	wm = m.world.windmere if m.world and "windmere" in m.world else null
	_gullhaven()
	if wm:
		_windmere()
	_sleepers()


# ====================================================================== people

## Every villager walks a polyline of local waypoints; schedule entries are
## [from_hour, waypoint_index, mode] with mode "idle" | "home" (hidden indoors)
## | "sleep" (zz on the spot) | "patrol" (ping-pong to the next index).
func _villager(island: Node3D, n: String, look: Dictionary, path: Array, sched: Array, lines: Dictionary) -> void:
	var npc = NPCScript.new()
	npc.npc_name = n
	npc.look = look
	npc.interact_radius = 2.4
	npc.position = path[0]
	var w := Walker.new()
	w.npc = npc
	w.island = island
	w.path = path
	w.sched = sched
	w.lines = lines
	npc.on_talk = w.talk
	island.add_child(npc)
	npc.add_child(w)
	walkers.append(w)


func _gullhaven() -> void:
	# evening bonfire on the village green + Old Tam's bench
	var fire := _bonfire(home, Vector3(38, G, 12))
	evening_props.append(fire)
	_bench(home, Vector3(41.4, G, 8.2), -40.0)
	# Pim's pebble stand shuts for the night (Pim stays, dozing)
	night_signs.append(_sign(home, "CLOSED\n(pebbles are sleeping)", Vector3(2, G + 1.7, 12.25), 30))
	var nell_look := {"skin": Color("e8b896"), "shirt": Color("3f8fb0"), "pants": Color("3b3b4a"), "hair": Color("d97a3b"), "hair_style": "ponytail", "hat": "fisher", "hat_color": Color("f2c230"), "scale": 0.95}
	# dock -> green -> bonfire -> home (6,31)
	_villager(home, "Fisher Nell", nell_look,
		[Vector3(62, 1.0, 2.6), Vector3(52, 1.0, 3.0), Vector3(40.6, G, 13.6), Vector3(30, G, 26), Vector3(12, G, 36), Vector3(6, G, 34.4)],
		[[5.5, 0, "idle"], [17.3, 2, "idle"], [21.6, 5, "home"]],
		{"day": ["Fish are biting! Mostly me. Ow.", "Mornin'! Old Rudder snored all night. The whole dock shook.", "I talk to the fish. They don't talk back. Rude."],
		"eve": ["Best part of the day: warm fire, cold feet, smelly boots.", "Tam tells the same story every night. I love it every night."],
		"night": ["Off to bed. Early tide tomorrow!"]})
	var hob_look := {"skin": Color("8d5a3b"), "shirt": Color("c8402f"), "pants": Color("e0c08a"), "hair": Color("1d140e"), "beard": Color("1d140e"), "apron": Color("fbf6ea"), "wide": 1.2}
	# nets -> green -> bonfire, home (-25,34) up the west lane
	_villager(home, "Netmender Hob", hob_look,
		[Vector3(-25, G, 37.6), Vector3(-19.5, G, 38), Vector3(-19.5, G, 29), Vector3(-19.5, G, 4.0), Vector3(-17, G, 1.4), Vector3(-10, G, 0.5), Vector3(10, G, 3.0), Vector3(35.4, G, 10.4)],
		[[6.5, 4, "idle"], [17.0, 7, "idle"], [22.0, 0, "home"]],
		{"day": ["Every hole in a net is a fish's front door. I close the doors.", "Knot, knot. Who's there? Another knot.", "Your Grandma Oona darned my socks once. Best socks in the sea."],
		"eve": ["Nothing like a fire after a day of knots.", "Rook used to throw pinecones in the fire to make 'em pop. Hope he's alright."],
		"night": ["Bed. Now. My fingers are knotted."]})
	var tam_look := {"skin": Color("f2c6a0"), "shirt": Color("6b8a5a"), "pants": Color("5a4a6b"), "hair": Color("ecebf2"), "beard": Color("ecebf2"), "hat": "straw", "scale": 0.92, "wide": 1.1}
	# dock end (fishing) -> his bench by the fire, where he dozes all night
	_villager(home, "Old Tam", tam_look,
		[Vector3(72, 1.0, 5.4), Vector3(52, 1.0, 5.0), Vector3(41.2, G, 8.8)],
		[[7.0, 0, "idle"], [16.5, 2, "idle"], [21.0, 2, "sleep"], [5.0, 2, "idle"]],
		{"day": ["Caught nothing all morning. Perfect day.", "In my day the sea was saltier. You could stand a spoon in it.", "That dog follows everyone. He followed ME once. All the way to the privy."],
		"eve": ["Sit, sit! Did I ever tell you about the octopus that stole my boot? ...Both boots."],
		"night": ["Mmf? I wasn't asleep. I was resting my eyes. Loudly."]})


func _windmere() -> void:
	# positions come from the spiral city (windmere.gd lw_spots())
	var L: Dictionary = wm.lw_spots()
	# The Salty Gull: a tavern porch in front of the tavern on the Market Ward
	var tav := Node3D.new()
	tav.position = L["tavern"]
	tav.rotation_degrees.y = float(L["tavern_yaw"])
	wm.add_child(tav)
	Toon.cyl(tav, 0.8, 0.8, 0.08, Color("a8743f"), Vector3(0, 0.85, 0), Vector3.ZERO, true, 12)
	Toon.cyl(tav, 0.1, 0.14, 0.85, Color("6b4423"), Vector3(0, 0.42, 0), Vector3.ZERO, false, 6)
	for bp in L["benches"]:
		_bench(wm, bp, float(L["tavern_yaw"]) + 90.0)
	Toon.sign_label(wm, "The Salty Gull", L["tavern_sign"], 44, Color("ffd23f"))
	var lamp := Node3D.new()
	lamp.position = Vector3(0, 1.1, 0)
	tav.add_child(lamp)
	var globe := Toon.ball(lamp, 0.16, Color("ffd890"), Vector3.ZERO, Vector3.ONE, false)
	globe.material_override = Toon.mat(Color("ffd890"), false, 2.5)
	var ol := OmniLight3D.new()
	ol.light_color = Color("ffc864")
	ol.omni_range = 7.0
	ol.light_energy = 1.4
	ol.shadow_enabled = false
	ol.distance_fade_enabled = true
	ol.distance_fade_begin = 50.0
	ol.distance_fade_length = 15.0
	lamp.add_child(ol)
	lamp.add_to_group("audio_chimes")
	evening_props.append(lamp)
	# shops closed at night; Kettle's has a night bell
	night_signs.append(_sign(wm, "CLOSED for the night
Ring the bell if it's urgent!", L["kettle_sign"], 40))
	for p in L["stall_signs"]:
		night_signs.append(_sign(wm, "Closed. Back at sunup!", p, 28))
	kettle = wm.get_parent().shop_npc if wm.get_parent() and "shop_npc" in wm.get_parent() else null
	_night_bell(L["kettle_bell"])
	var brill_look := {"skin": Color("c98b5e"), "shirt": Color("5ac8e6"), "pants": Color("2b3a5a"), "hair": Color("1d140e"), "hair_style": "short", "apron": Color("e8f0ff"), "wide": 1.15}
	_villager(wm, "Fishmonger Brill", brill_look, L["brill"],
		[[6.0, 0, "idle"], [17.5, 4, "idle"], [23.0, 5, "home"]],
		{"day": ["Fresh fish! Fresh-ish fish! Fish!", "Today's special: whatever the seagull didn't steal.", "Smell that? That's the smell of SUCCESS. And haddock."],
		"eve": ["Shop's shut, feet are up. The Salty Gull does a lovely seaweed cider.", "I live upstairs. Very handy. Very loud."],
		"night": ["Night night. Mind the gulls, they don't sleep. They PLOT."]})
	var plum_look := {"skin": Color("f5d0b0"), "shirt": Color("8e5bb5"), "pants": Color("4fa83d"), "hair": Color("6b4423"), "hair_style": "bun", "apron": Color("fbf6ea"), "scale": 0.92}
	_villager(wm, "Greengrocer Plum", plum_look, L["plum"],
		[[6.5, 1, "idle"], [17.4, 3, "idle"], [22.6, 4, "home"]],
		{"day": ["Plums! Turnips! A carrot shaped like Old Rudder! Two coins to look at it.", "An apple a day keeps the Gloamwing away. Probably. Untested.", "Fern buys all my flowers. Then sells them back to me. Business!"],
		"eve": ["The Salty Gull! Finally! My feet have been yelling since noon.", "Brill says fish are vegetables of the sea. Brill is wrong."],
		"night": ["Bedtime. The turnips need their beauty sleep. So do I."]})
	var wynn_look := {"skin": Color("7a4a2e"), "shirt": Color("e86a9a"), "pants": Color("5a4a6b"), "hair": Color("161018"), "hair_style": "long", "scarf": Color("ffd23f"), "glasses": true}
	_bench(wm, L["wynn_bench"], float(L["wynn_bench_yaw"]))
	_villager(wm, "Weaver Wynn", wynn_look, L["wynn"],
		[[7.0, 0, "idle"], [17.0, 2, "idle"], [21.4, 3, "home"]],
		{"day": ["Scarves, sails, socks. If it's woolly, I wove it.", "I knitted Old Rudder a little sail cosy. He said 'hmph'. That means he loves it."],
		"eve": ["Evenings on the porch are for knitting and nosying.", "Look at that sunset. I'm going to weave it. Orange is hard."],
		"night": ["In I go! Lamps on, kettle on, cat on my lap."]})
	var jory_look := {"skin": Color("e8b896"), "shirt": Color("f28a1e"), "pants": Color("3b5f8a"), "hair": Color("f2c230"), "hair_style": "spiky", "hat": "bandana", "hat_color": Color("e0453a")}
	_villager(wm, "Dockhand Jory", jory_look, L["jory"],
		[[6.0, 0, "idle"], [16.8, 2, "idle"], [21.8, 5, "home"]],
		{"day": ["Rope here, crate there, boat... somewhere. It's always somewhere.", "Dulcie runs a tight dock. I run a loose one. We balance out."],
		"eve": ["Fish Market's shut. Best bench on the island, this.", "Hear that? Gulls winding down. Soon it's just waves. Lovely."],
		"night": ["Bed! Dulcie wants me up at dawn. Dulcie IS dawn."]})
	var ned_look := {"skin": Color("f2c6a0"), "shirt": Color("2b3a5a"), "pants": Color("2b2f45"), "hair": Color("bbbbbb"), "beard": Color("bbbbbb"), "hat": "captain", "hat_color": Color("2b2f45"), "scale": 1.05}
	_villager(wm, "Watchman Ned", ned_look, L["ned"],
		[[6.0, 0, "home"], [19.6, 2, "patrol"]],
		{"day": ["Zzz..."],
		"eve": ["Evening! All's well. Well, mostly well. Well-ish."],
		"night": ["Halt! Who goes there? Oh, it's you. All's well!", "Twelve o'clock and all's... is it twelve? Something o'clock and all's well!", "I watch the harbour so the harbour doesn't get up to anything."]})
	# Ned carries a lantern on his rounds
	var ned = walkers[walkers.size() - 1].npc
	var ln := Node3D.new()
	ln.position = Vector3(0.42, 1.0, 0.25)
	ned.add_child(ln)
	Toon.cyl(ln, 0.12, 0.12, 0.26, Color("3b3b4a"), Vector3.ZERO, Vector3.ZERO, false, 6)
	var lg := Toon.ball(ln, 0.1, Color("ffd890"), Vector3.ZERO, Vector3.ONE, false)
	lg.material_override = Toon.mat(Color("ffd890"), false, 3.0)
	var nl := OmniLight3D.new()
	nl.light_color = Color("ffc864")
	nl.omni_range = 5.0
	nl.light_energy = 1.0
	nl.distance_fade_enabled = true
	nl.distance_fade_begin = 40.0
	nl.distance_fade_length = 12.0
	ln.add_child(nl)


## Quest NPCs stay put; at night a few of them nod off.
func _sleepers() -> void:
	for n in [home.marlo, home.gus, home.pim]:
		if n != null and is_instance_valid(n):
			n.sleepy = true
	if wm:
		for c in wm.get_children():
			if c.get_script() == NPCScript and c.npc_name in ["Farmer Oats", "Pip the Shepherd", "Toby", "Mama Kettle"]:
				c.sleepy = true


# ====================================================================== props

func _bench(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees.y = yaw
	parent.add_child(b)
	Toon.box(b, Vector3(1.8, 0.1, 0.5), Color("a8743f"), Vector3(0, 0.45, 0))
	for sx in [-0.75, 0.75]:
		Toon.box(b, Vector3(0.1, 0.45, 0.4), Color("6b4423"), Vector3(sx, 0.22, 0), Vector3.ZERO, false)


func _bonfire(parent: Node3D, pos: Vector3) -> Node3D:
	var f := Node3D.new()
	f.position = pos
	parent.add_child(f)
	for i in 6:
		var a := i * TAU / 6.0
		Toon.ball(f, 0.22, Color("8d8a99"), Vector3(cos(a) * 0.75, 0.1, sin(a) * 0.75), Vector3(1, 0.6, 1), false)
	for i in 3:
		Toon.cyl(f, 0.08, 0.1, 1.1, Color("6b4423"), Vector3(0, 0.2, 0), Vector3(80, i * 60.0, 0), false, 6)
	var fl := Toon.cyl(f, 0.0, 0.32, 1.0, Color("ff7a2a"), Vector3(0, 0.75, 0), Vector3.ZERO, false, 5)
	fl.material_override = Toon.mat(Color("ff7a2a"), false, 1.1)
	var fl2 := Toon.cyl(f, 0.0, 0.17, 0.62, Color("ffd23f"), Vector3(0.04, 0.6, 0.04), Vector3.ZERO, false, 5)
	fl2.material_override = Toon.mat(Color("ffd23f"), false, 1.4)
	f.set_meta("flames", [fl, fl2])
	var ol := OmniLight3D.new()
	ol.light_color = Color("ff9a40")
	ol.omni_range = 9.0
	ol.light_energy = 1.6
	ol.position.y = 1.0
	ol.distance_fade_enabled = true
	ol.distance_fade_begin = 55.0
	ol.distance_fade_length = 15.0
	f.add_child(ol)
	f.add_to_group("audio_fire")
	return f


func _sign(parent: Node3D, text: String, pos: Vector3, size: int) -> Label3D:
	var l := Toon.sign_label(parent, text, pos, size, Color("ffe9a8"))
	l.visible = false
	return l


## Kettle's night bell: at night Mama Kettle dozes behind the counter and the
## bell is how you get served (she grumbles, then opens up anyway).
func _night_bell(pos: Vector3) -> void:
	var b := Node3D.new()
	b.position = pos
	wm.add_child(b)
	Toon.cyl(b, 0.05, 0.06, 1.6, Color("3b3b4a"), Vector3(0, 0.8, 0), Vector3.ZERO, false, 6)
	Toon.box(b, Vector3(0.5, 0.06, 0.06), Color("3b3b4a"), Vector3(0.2, 1.6, 0), Vector3.ZERO, false)
	Toon.cyl(b, 0.06, 0.2, 0.26, Color("ffd23f"), Vector3(0.4, 1.45, 0), Vector3.ZERO, true, 10)
	var sp = SideScript.Spot.new()
	sp.prompt = "Ring the night bell"
	sp.interact_radius = 2.2
	sp.position = pos
	sp.can = func(): return SideScript.is_night() and kettle != null and is_instance_valid(kettle)
	sp.on_use = _ring_bell
	wm.add_child(sp)
	bell_spot = sp


func _ring_bell() -> void:
	Sfx.play_at("shop_bell", bell_spot.global_position, 0.05, 0.0)
	await get_tree().create_timer(0.35, false).timeout
	Sfx.play_at("shop_bell", bell_spot.global_position, 0.05, -2.0)
	if kettle == null or not is_instance_valid(kettle):
		return
	kettle.awake_t = 40.0
	await Game.say([["Mama Kettle", [
		"Mmf... wha... who's ringing at THIS hour? Oh, it's you, sweetie. Fine, fine. Just this once. Again.",
		"I was having the LOVELIEST dream about a shop that closes at night. Go on then, what do you need?",
		"*yaaawn* The bell's for emergencies, dear. ...Is it an arrow emergency? It's always an arrow emergency.",
	].pick_random()]])
	if kettle.on_talk.is_valid():
		await kettle.on_talk.call()


# ====================================================================== tick

func _process(delta: float) -> void:
	t += delta
	for p in evening_props:
		if (p as Node3D).visible and p.has_meta("flames"):
			var fl: Array = p.get_meta("flames")
			(fl[0] as Node3D).scale = Vector3(1.0 + sin(t * 9.0) * 0.08, 1.0 + sin(t * 13.0) * 0.18, 1.0 + cos(t * 8.0) * 0.08)
			(fl[1] as Node3D).scale = Vector3.ONE * (1.0 + sin(t * 17.0) * 0.15)
	tick -= delta
	if tick > 0.0:
		return
	tick = 0.5
	var h: float = Game.main.time_of_day
	var eve := h >= 17.0 or h < 0.5
	for p in evening_props:
		(p as Node3D).visible = eve
	var night := 1 if SideScript.is_night() else 0
	if night != was_night:
		was_night = night
		for s in night_signs:
			(s as Node3D).visible = night == 1
	# at night Kettle is reached through her bell (tests still call interact())
	if kettle != null and is_instance_valid(kettle):
		var asleep: bool = kettle.is_asleep()
		if asleep and kettle.is_in_group("interactable"):
			kettle.remove_from_group("interactable")
		elif not asleep and not kettle.is_in_group("interactable"):
			kettle.add_to_group("interactable")


# ====================================================================== walker

## Drives one villager along its polyline by the clock. Child of the NPC.
class Walker extends Node:
	var npc
	var island: Node3D
	var path: Array = []
	var sched: Array = []
	var lines: Dictionary = {}
	var at := 0                  # current waypoint index
	var goal := 0
	var mode := "idle"
	var patrol_a := 0
	var patrol_b := 0
	var hidden := false
	var check_t := 0.0
	var walk_t := 0.0
	var pause_t := 0.0
	var first := true
	var last_h := -1.0

	func _entry(h: float) -> Array:
		# the latest entry whose hour has passed (wrapping past midnight)
		var best: Array = sched[sched.size() - 1]
		var best_h := -1.0
		for e in sched:
			var eh: float = e[0]
			if eh <= h and eh > best_h:
				best_h = eh
				best = e
		if best_h < 0.0:
			var mx := -1.0
			for e in sched:
				if float(e[0]) > mx:
					mx = e[0]
					best = e
		return best

	func phase() -> String:
		var h: float = Game.main.time_of_day
		if h >= 5.0 and h < 17.0:
			return "day"
		if h >= 17.0 and h < 21.0:
			return "eve"
		return "night"

	func talk() -> void:
		var ls: Array = lines.get(phase(), lines.get("day", ["..."]))
		pause_t = 6.0
		await Game.say([[npc.npc_name, ls.pick_random()]])

	func _set_hidden(on: bool) -> void:
		if hidden == on:
			return
		hidden = on
		npc.visible = not on
		npc.set_process(not on)
		if on:
			npc.remove_from_group("interactable")
		else:
			npc.add_to_group("interactable")
		for c in npc.get_children():
			if c is StaticBody3D:
				(c as StaticBody3D).collision_layer = 0 if on else 8

	func _cam_d() -> float:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return 0.0
		return cam.global_position.distance_to(npc.global_position)

	func _process(delta: float) -> void:
		check_t -= delta
		if check_t <= 0.0:
			check_t = 0.5
			var e := _entry(float(Game.main.time_of_day))
			var g: int = e[1]
			var m: String = e[2]
			if m == "patrol":
				patrol_a = g
				patrol_b = g + 1
				if mode != "patrol":
					goal = patrol_b
			else:
				goal = g
			if m != mode:
				mode = m
				if m != "home":
					_set_hidden(false)
				npc.sleepy = m == "sleep"
			# far from the camera, the first frame, or the clock jumped (a save
			# loaded, a screenshot view, a test): just be there
			var hnow := float(Game.main.time_of_day)
			var jumped := last_h >= 0.0 and absf(hnow - last_h) > 0.5 and absf(hnow - last_h) < 23.5
			last_h = hnow
			if first or jumped or _cam_d() > 75.0:
				if at != goal or first:
					at = goal
					npc.position = path[at]
					_snap()
				first = false
		if hidden:
			return
		pause_t = maxf(0.0, pause_t - delta)
		var busy: bool = Game.hud != null and Game.hud.dialog_active
		var p = Game.player
		var pd := 1e9
		if p != null and is_instance_valid(p):
			pd = (p.global_position as Vector3).distance_to(npc.global_position)
		if at == goal:
			_arrived()
			return
		if pause_t > 0.0 or (busy and pd < 6.0) or pd < 1.6:
			npc.model.position.y = 0.0
			return
		# walk toward the next waypoint along the polyline
		var nxt := at + (1 if goal > at else -1)
		var tgt: Vector3 = path[nxt]
		var cur: Vector3 = npc.position
		var to := Vector3(tgt.x - cur.x, 0, tgt.z - cur.z)
		var step := 2.3 * delta
		if to.length() <= step:
			at = nxt
			npc.position = Vector3(tgt.x, npc.position.y, tgt.z)
		else:
			npc.position += to.normalized() * step
		npc.face_player = false
		npc.rotation.y = lerp_angle(npc.rotation.y, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))
		npc.model.rotation.y = lerp_angle(npc.model.rotation.y, 0.0, 1.0 - exp(-8.0 * delta))
		walk_t += delta
		npc.model.position.y = absf(sin(walk_t * 8.0)) * 0.07
		# follow the ground (sand slopes, the dock)
		var gp: Vector3 = npc.global_position
		var q := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 2.0, 0), gp - Vector3(0, 3.0, 0), 1)
		var hit: Dictionary = npc.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			npc.global_position.y = (hit.position as Vector3).y

	## Stand exactly on whatever is underfoot (sand slopes, dock planks).
	func _snap() -> void:
		if not npc.is_inside_tree():
			return
		var gp: Vector3 = npc.global_position
		var q := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 3.0, 0), gp - Vector3(0, 6.0, 0), 1)
		var hit: Dictionary = npc.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			npc.global_position.y = (hit.position as Vector3).y

	func _arrived() -> void:
		if npc.model.position.y != 0.0:
			_snap()
		npc.model.position.y = 0.0
		npc.face_player = true
		if mode == "home":
			_set_hidden(true)
		elif mode == "patrol":
			goal = patrol_a if goal == patrol_b else patrol_b
			pause_t = randf_range(2.0, 4.0)


# ====================================================================== shots

static func _view(n: String, from: Vector3, to: Vector3, extra: Dictionary = {}) -> Dictionary:
	var look := to - from
	var v := {"name": n, "pos": from, "yaw": atan2(-look.x, -look.z), "pitch": -0.18, "face": atan2(look.x, look.z)}
	v.merge(extra, true)
	return v


## --only=LW : living-world screenshots (main._autoshot appends these).
static func debug_views(main: Node3D) -> Array:
	var h: Node3D = main.home
	var out: Array = []
	out.append(_view("LW1_gull_wheel", h.to_global(Vector3(40, G + 0.3, -6)), h.to_global(Vector3(68, 10, 4)), {"pitch": 0.15}))
	out.append(_view("LW2_bonfire_eve", h.to_global(Vector3(30, G + 0.3, 4)), h.to_global(Vector3(38, G, 12)), {"time": 19.2}))
	out.append(_view("LW3_dog", h.to_global(Vector3(-6, G + 0.3, 13)), h.to_global(Vector3(0, G, 8)), {"face": PI}))
	out.append(_view("LW4_tam_asleep", h.to_global(Vector3(36, G + 0.3, 3)), h.to_global(Vector3(41, G, 9)), {"time": 22.5}))
	var wmn = main.world.windmere if main.world and "windmere" in main.world else null
	if wmn:
		var V: Dictionary = wmn.lw_spots()["views"]
		out.append(_view("LW5_market_day", wmn.to_global(V["market"][0]), wmn.to_global(V["market"][1]), {"time": 10.0}))
		out.append(_view("LW6_tavern_eve", wmn.to_global(V["tavern"][0]), wmn.to_global(V["tavern"][1]), {"time": 18.6}))
		out.append(_view("LW7_kettle_bell_night", wmn.to_global(V["kettle"][0]), wmn.to_global(V["kettle"][1]), {"time": 22.5}))
		out.append(_view("LW8_bees", wmn.to_global(V["bees"][0]), wmn.to_global(V["bees"][1]), {"time": 11.0}))
		out.append(_view("LW9_ned_night", wmn.to_global(V["ned"][0]), wmn.to_global(V["ned"][1]), {"time": 23.0}))
	var sea: Vector3 = h.to_global(Vector3(150, 0, 30))
	out.append({"name": "LWA_aurora", "boat": true, "pos": sea, "yaw": 0.0, "pitch": 0.05, "heading": 0.0, "time": 23.0, "moment": "aurora", "wind_s": 0.3, "wind": Vector2(0, 1)})
	out.append({"name": "LWB_dawn_fog", "boat": true, "pos": sea, "yaw": PI * 1.5, "pitch": -0.06, "heading": 0.0, "time": 6.2, "moment": "fog", "wind": Vector2(0, 1)})
	for i in 4:
		out.append({"name": "LWC_rainbow_%d" % i, "boat": true, "pos": sea, "yaw": i * PI * 0.5, "pitch": 0.0, "heading": 0.0, "time": 15.5, "moment": "rainbow", "wind": Vector2(0, 1)})
	return out
