extends RefCounted
## Every island's activities in one table (UX agent). Feeds:
##   - the Journal's "ACTIVITIES" list (hud.gd _activities_text), with ticks
##   - the Sea Chart's activity badges on visited islands (draw_chart)
##   - the little "★" marker over activity hosts and "Play:" spots
##     (npc.gd / side_content.gd Spot call marker_wanted())
##
## Rows: [display name, done-key, host npc name ("" = none)]. done-key forms:
##   "flag"            Game.flag(flag)
##   "a|b"             any of the flags
##   "n:prefix:count"  all of prefix0 .. prefix(count-1)
##   "q:id"            story.gd side quest id is done (sq_<id>_done)
##   ""                no completion (ambient fun): never ticked, no marker

const ISLANDS := {
	"Windmere": [Vector2i(2, 2), [
		["Ring the bells", "wm_rang_bells", ""],
		["Play the organ", "wm_organ", ""],
		["Zip line", "wm_zipped", ""],
		["Cannon launch", "wm_cannon", ""],
		["Wishing well", "wm_wished", ""],
		["Juggling Jules", "wm_juggle_fast|wm_jules_tip", "Juggling Jules"],
		["Pie-eating contest", "wm_pie_champ", "Pie Marshal Crumble"],
		["Hen round-up", "wm_hens_done", "Henrietta"],
		["Lost & Found", "wm_lf_done", "Mr. Fumble"],
		["Lamplighter", "q:lamplighter", ""],
	]],
	"Monkeyshine Isle": [Vector2i(0, 3), [
		["Monkey friends", "n:mk_friend_:6", ""],
		["Golden coconuts", "n:mk_coco_:13", ""],
		["Catch the Bandit", "mk_bandit|sq_bandit_done", "Queen Cocoletta (Retired)"],
		["Treetop Trail", "mk_treetop", ""],
	]],
	"Spike Sands": [Vector2i(1, 3), [
		["Volleyball challenge", "shard_volley|sq_volley_done", "Coach Honk"],
		["Beat the Walrus Wall", "cos_visor", ""],
		["Pickleball Open", "sq_pickle_done|shard_pickle", "Pickle Pete"],
		["Tiki Tony's hot sauce", "q:sauce", ""],
	]],
	"Hoofbeat Isle": [Vector2i(3, 4), [
		["Jump course: bronze", "hb_bronze|hb_silver|hb_gold", "Colonel Canter"],
		["Jump course: gold", "hb_gold", ""],
		["Trick shot", "hb_trick", ""],
	]],
	"Veggie Survival Island": [Vector2i(0, 2), [
		["The Ember Feast", "vg_done|sq_veggie_done", ""],
		["Brain Sprouts trivia", "shard_trivia|sq_trivia_done", "Quizmaster Portobello"],
		["Heirloom seeds", "q:seeds", ""],
		["Sky Port glider", "glider_flown", "Amelia Aubergine"],
		["Lava tube chest", "vg_tube", ""],
	]],
	"Dolphin Disco Isle": [Vector2i(2, 3), [
		["Glow Tiles", "sq_disco_done|shard_disco", "Glitter Gus"],
		["Race Zippy", "dp_race", ""],
		["Disco Pearls", "n7:dp_", ""],
	]],
	"Puddlewick Zoo": [Vector2i(1, 1), [
		["Zoo Passport", "q:zoo", ""],
		["Ray Wrangle", "zoo_wrangled", "Keeper Marnie"],
	]],
	"Fort Turtlebury": [Vector2i(2, 0), [
		["The daring wreck", "battle_wreck", ""],
	]],
	"Lullaby Island": [Vector2i(4, 2), [
		["Lazy river float", "", ""],
	]],
	"Monkeysphere Island": [Vector2i(1, 5), [
		["Roll for bananas", "ms_rolled", ""],
	]],
	"Fall Dudes": [Vector2i(0, 6), [
		["Climb to the top", "fd_top", ""],
	]],
	"Hawk's Bay Skatepark": [Vector2i(2, 5), [
		["Spell S-K-A-T-E", "thps_skate", "Tony Squawk"],
		["Find the Secret Tape", "thps_tape", ""],
		["Score 50,000+ pts", "thps_50k", ""],
	]],
	"Prism Run City": [Vector2i(3, 5), [
		["Reach the Sky Spire", "me_spire", "Faithful Echo"],
		["Sub-45s Time Trial", "me_gold", ""],
		["Collect 5 Runner Bags", "me_bags", ""],
	]],
	"Roll-a-Mari Atoll": [Vector2i(4, 5), [
		["Roll a 6m Katamari", "km_6m", "King of All Goobers"],
		["Cosmic 10m Superstar", "km_10m", ""],
	]],
	"Crazy Cabby Isle": [Vector2i(2, 6), [
		["Deliver 3 Crazy Fares", "ct_3fares", "B.D. Goober"],
		["Crazy License ($2,500)", "ct_license", ""],
	]],
	"Pikpik Island": [Vector2i(0, 5), [
		["Wake the Soggies", "pik_pod_soggy", ""],
		["Wake the Zippies", "pik_pod_zippy", ""],
		["The Golden Teapot", "pik_done", "Professor Crumbwell"],
		["All twelve treasures", "pik_all", "Dot"],
	]],
	"Pebble Pile": [Vector2i(1, 4), [["Stone skipping", "if_skip_won", ""]]],
	"Snapjack Shoal": [Vector2i(1, 4), [["Hermit housing", "q:hermits", ""]]],
	"Twin Teeth": [Vector2i(2, 4), [["Tide cave", "if_tide_chest", "Old Tom Tidesworth"]]],
	"Bottle Beach": [Vector2i(2, 4), [["Bottle Post", "q:bottlepost", ""]]],
	"Lonely Palm": [Vector2i(1, 2), [["Plant three palms", "if_palm_done", ""]]],
	"Kelpie Cove": [Vector2i(1, 2), [["Potion of Mild Fizz", "q:potion", ""]]],
	"Tollbooth Isle": [Vector2i(3, 3), [["Permission to Sit", "q:permit", ""]]],
	"Mushroom Atoll": [Vector2i(4, 3), [["Toadstool song", "if_choir_done", "Grandma Chanterelle"]]],
	"Bellbuoy Rock": [Vector2i(3, 2), [["Fishing derby", "if_fish_won", "Captain Gully"]]],
	"Lantern Rock": [Vector2i(0, 1), [["Lantern relay", "if_lantern_done", ""]]],
	"Old Watchtower": [Vector2i(0, 1), [["Flag signals", "if_signal_done", "Lookout Lenny"]]],
	"Whale Bones": [Vector2i(2, 1), [["Ghost riddles", "if_marrow_dug|if_marrow_chest", "Captain Marrow"]]],
	"Cactus Key": [Vector2i(2, 1), [["Sandcastle contest", "if_castle_won", ""]]],
	"Painter's Perch": [Vector2i(3, 1), [["Portrait pose", "if_pose_done", "Ines"]]],
	"Giant's Bathtub": [Vector2i(4, 1), [["Lost ducklings", "q:ducklings", ""]]],
	"Scarecrow Isle": [Vector2i(4, 1), [["Crow scaring", "if_crow_won", ""]]],
	"Mizzen's Market": [Vector2i(1, 0), [["Find-the-Pearl", "if_cups_won", ""]]],
	"Stormwatch Spire": [Vector2i(3, 0), [["Statue riddle", "if_statue_dug|if_statue_chest", ""]]],
	"Frostbite Islet": [Vector2i(3, 0), [["Yeti hide-and-seek", "if_yeti_done", "Yolanda"]]],
	"Citadel Shellmont": [Vector2i(1, -1), [["Wall-walk chest", "nf_citadel_chest", ""]]],
	"Sparklebash Fields": [Vector2i(2, -1), [["Hill chest", "nf_field_chest", ""]]],
	"Honkhaven": [Vector2i(3, -1), [["Castle yard chest", "nf_harbour_chest", ""]]],
	"Open sea": [Vector2i(-9, -9), [
		["Friends of the Deep", "q:deep", ""],
		["Moonwell Orrery", "or_boss|or_done", ""],
	]],
}


static func done(key: String) -> bool:
	if key == "":
		return false
	if key.begins_with("q:"):
		return Game.flag("sq_" + key.substr(2) + "_done")
	if key.begins_with("n7:"):
		var ids := ["tower", "rings", "beat", "secret", "spout", "race", "pound"]
		for i in ids:
			if not Game.flag(key.substr(3) + i):
				return false
		return true
	if key.begins_with("n:"):
		var parts := key.split(":")
		for i in int(parts[2]):
			if not Game.flag(parts[1] + str(i)):
				return false
		return true
	for f in key.split("|"):
		if Game.flag(f):
			return true
	return false


## Rows other scripts add at build time (e.g. new island content):
##   load("res://scripts/activities.gd").register("Monkeyshine Isle", "Banana Boat Race", "mk_race_won", "Host Name")
static var extra := {}


static func register(island: String, title: String, done_key: String = "", host: String = "") -> void:
	var rows: Array = extra.get(island, [])
	for r in rows:
		if str(r[0]) == title:
			return
	rows.append([title, done_key, host])
	extra[island] = rows


## The island's rows, or [] if it has none.
static func of(island: String) -> Array:
	var base: Array = ISLANDS[island][1] if ISLANDS.has(island) else []
	if extra.has(island):
		return base + (extra[island] as Array)
	return base


## [done, total] over trackable (non-ambient) rows.
static func tally(island: String) -> Array:
	var d := 0
	var n := 0
	for a in of(island):
		if str(a[1]) == "":
			continue
		n += 1
		if done(str(a[1])):
			d += 1
	return [d, n]


static func seen(island: String) -> bool:
	if not ISLANDS.has(island):
		return false
	var c: Vector2i = ISLANDS[island][0]
	if c.y < 0 and not Game.flag("north_front_open"):
		return false
	return true


## "Talk: Coach Honk" hosts an activity that's not done yet: the NPC shows a ★.
static func host_pending(npc_name: String) -> bool:
	if npc_name == "":
		return false
	for isl in ISLANDS:
		for a in of(isl):
			if str(a[2]) == npc_name and str(a[1]) != "":
				return not done(str(a[1]))
	return false


static func is_host(npc_name: String) -> bool:
	if npc_name == "":
		return false
	for isl in ISLANDS:
		for a in of(isl):
			if str(a[2]) == npc_name:
				return true
	return false


## Journal text: one block per visited island.
static func journal_text() -> String:
	var t := "ACTIVITIES\n"
	var any := false
	for isl in ISLANDS:
		if not seen(isl):
			continue
		var rows := of(isl)
		var tl := tally(isl)
		any = true
		t += "   %s   %d / %d\n" % [isl, int(tl[0]), int(tl[1])]
		for a in rows:
			var k := str(a[1])
			var mark := "·" if k == "" else ("✓" if done(k) else "○")
			t += "      %s %s\n" % [mark, str(a[0])]
	if not any:
		t += "   Visit an island to find its games and challenges.\n"
	return t


## Sea Chart: a little "★ 2/4" tag on every visible island cell that has activities.
static func draw_chart(cv: Control, o: Vector2, cell: float) -> void:
	var per := {}
	for isl in ISLANDS:
		var c: Vector2i = ISLANDS[isl][0]
		if c.y < 0 and not Game.flag("north_front_open"):
			continue
		if c == Vector2i(-9, -9):
			continue
		if cv.has_method("on_sheet") and not cv.call("on_sheet", Game.cell_center(c.x, c.y)):
			continue   # the other sheet of the chart (MapView)
		var tl := tally(isl)
		var acc: Array = per.get(c, [0, 0])
		per[c] = [int(acc[0]) + int(tl[0]), int(acc[1]) + int(tl[1])]
	var f: Font = cv.get("font") if cv.get("font") != null else ThemeDB.fallback_font
	for c in per:
		var dn: int = per[c][0]
		var tot: int = per[c][1]
		if tot <= 0:
			continue
		var cc: Vector2i = c
		var w := cell * 0.5 - 6.0
		var p := o + Vector2(cc.x + 1, cc.y) * cell + Vector2(-w - 4.0, 4.0)
		var all := dn >= tot
		var bg := Color("2f7a3a") if all else Color("1d2540")
		cv.draw_rect(Rect2(p, Vector2(w, 17)), Color(bg, 0.85))
		cv.draw_string(f, p + Vector2(0, 13), ("★ %d/%d" % [dn, tot]), HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color("fff3a0") if not all else Color.WHITE)


## A small bobbing gold "★" over an activity (a host NPC or a "Play:" spot):
## shows from ~14 m only, fades out up close (the prompt takes over) and while
## dialog / cutscenes run. `pending` (optional) hides it once the activity is done.
## Readability pass: the ★ is now drawn by interact_cue.gd (one cue language for
## every interactable), so this only leaves an empty anchor node.
static func add_marker(parent: Node3D, height: float, _pending: Callable = Callable()) -> Node3D:
	var m := Node3D.new()
	m.name = "ActivityMarker"
	m.position = Vector3(0, height, 0)
	parent.add_child(m)
	return m


class Marker extends Node3D:
	var pending: Callable
	var lbl: Label3D
	var t := 0.0
	var check_t := 0.0
	var want := true

	func _ready() -> void:
		lbl = Label3D.new()
		lbl.text = "★"
		lbl.font_size = 170
		lbl.outline_size = 26
		lbl.modulate = Color("ffd23f")
		lbl.outline_modulate = Color(0.08, 0.05, 0.12)
		lbl.pixel_size = 0.006
		lbl.fixed_size = false
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.visibility_range_end = 30.0   # the script fades it by distance to Wren; this only culls
		lbl.visibility_range_end_margin = 6.0
		lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(lbl)
		t = randf() * 5.0

	func _process(delta: float) -> void:
		t += delta
		check_t -= delta
		if check_t <= 0.0:
			check_t = 0.6
			want = not pending.is_valid() or bool(pending.call())
		var p = Game.player
		if p == null or not is_instance_valid(p) or not want:
			lbl.visible = false
			return
		var busy: bool = Game.hud != null and (Game.hud.dialog_active or Game.hud.title_open or not Game.can_act())
		var d: float = global_position.distance_to(p.global_position)
		# only when close and relevant: from ~14 m, gone once the prompt shows (clarity first)
		var a := clampf((d - 3.0) / 2.0, 0.0, 1.0) * clampf((14.0 - d) / 3.0, 0.0, 1.0)
		lbl.visible = a > 0.01 and not busy
		lbl.modulate.a = a
		lbl.outline_modulate.a = a
		lbl.position.y = sin(t * 3.0) * 0.12
		lbl.rotation.y = 0.0


## Welcome signposts (UX agent): one "Things to do here" sign where Old Rudder
## lands on each custom island's dock side (+Z, where the docks are). Placed
## once the physics world is up, using the same probes as boat.gd.
const WELCOME := ["Monkeyshine Isle", "Spike Sands", "Hoofbeat Isle", "Veggie Survival Island",
	"Dolphin Disco Isle", "Puddlewick Zoo", "Lullaby Island", "Fort Turtlebury"]

static func welcome_lines(island: String) -> Array:
	var names: Array = []
	for a in of(island):
		names.append(str(a[0]))
	return ["Welcome to %s!" % island, "Things to do here: %s." % ", ".join(names),
		"Your Journal (in the pause menu) ticks them off as you go."]


class WelcomeSigns extends Node:
	var world
	var placed: Array = []    # [island, Signpost] (tests read this)

	func _ready() -> void:
		name = "WelcomeSigns"
		for i in 3:
			if not is_inside_tree():   # the world reloaded while we waited
				return
			await get_tree().physics_frame
		var nodes := {"Monkeyshine Isle": world.monkey_isle, "Spike Sands": world.volley, "Hoofbeat Isle": world.hoofbeat,
			"Veggie Survival Island": world.veggie_isle, "Dolphin Disco Isle": world.beegee_isle, "Puddlewick Zoo": world.zoo_isle,
			"Lullaby Island": world.lullaby_isle, "Fort Turtlebury": world.battle_isle}
		for isl in nodes:
			var n = nodes[isl]
			if n == null or not (n is Node3D):
				continue
			var at = _landing((n as Node3D).global_position)
			if at == null:
				continue
			var lines: Array = []
			for a in (ISLANDS[isl][1] as Array):
				lines.append(str(a[0]))
			var body: Array = ["Welcome to %s!" % isl, "Things to do here: %s." % ", ".join(lines), "Your Journal (in the pause menu) ticks them off as you go."]
			var sp = preload("res://scripts/props.gd").signpost(n, (n as Node3D).to_local(at), "Welcome!", body, 0.0)
			sp.name = "WelcomeSign"
			placed.append([isl, sp])

	func _ray(from: Vector3, to: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		return get_viewport().get_world_3d().direct_space_state.intersect_ray(q)

	func _land(p: Vector3) -> bool:
		var h := _ray(Vector3(p.x, 80.0, p.z), Vector3(p.x, -8.0, p.z))
		return not h.is_empty() and h.position.y > -0.7

	func _clear(p: Vector3) -> bool:
		var sh := SphereShape3D.new()
		sh.radius = 0.7
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform = Transform3D(Basis(), p + Vector3(0, 1.3, 0))
		q.collision_mask = 1 | 8
		return get_viewport().get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

	## The spot 3 m inland from where a boat sailing north at the island bumps.
	func _landing(c: Vector3):
		for side in [0.0, 6.0, -6.0, 12.0, -12.0]:
			var r := 150.0
			var x: float = c.x + float(side)
			while r > 4.0 and not _land(Vector3(x, 0, c.z + r - 4.6)):
				r -= 0.5
			if r <= 4.0:
				continue
			for d in [3.0, 4.5, 6.0, 8.0, 9.5, 11.0]:
				var h := _ray(Vector3(x, 60.0, c.z + r - d), Vector3(x, -6.0, c.z + r - d))
				if h.is_empty() or h.position.y <= 0.3 or h.normal.y <= 0.6:
					continue
				for k in [3.0, 4.5, 2.0]:
					var g := _ray(Vector3(x + 1.6, 60.0, c.z + r - d - k), Vector3(x + 1.6, -6.0, c.z + r - d - k))
					if g.is_empty() or g.normal.y < 0.8 or absf(g.position.y - h.position.y) > 1.5:
						continue
					var p: Vector3 = g.position
					if _clear(p):
						return p
				break
		return null
