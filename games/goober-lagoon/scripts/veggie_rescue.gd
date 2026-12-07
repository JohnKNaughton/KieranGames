extends Node3D
## VEGGIE RESCUE (veggie rescue agent): ten groups of stranded vegetables per
## adventure, tied up at sea buoys or camping on random beaches. Find one,
## talk ("Lead them home"), and they hop after Wren on land and sit in a
## sidecar lashed to Old Rudder at sea. Bring them to Granny Allium at the
## Root Tribe village on Veggie Survival Island and they move in there. All
## ten home: the whole archipelago throws a party there (veggie_rescue_party.gd)
## and Wren gets a keepsake for her house. While groups are missing, Granny
## marks up to three of them on the sea chart and gives a clue for each.
##
## Lives under main (main.gd adds it); sets itself up once the world is built
## and the title is gone. State is all in Game.flags (saved with the run):
##   vr_groups   [{id, kind "beach"|"sea", pos [x,y,z], yaw, near, veg
##                 [[kind, name, acc, col]...], st 0 stranded / 1 carried / 2 home, line}]
##               picked at random when an adventure has none yet (= a new
##               adventure), so every run differs and keeps its spots.
##   vr_marked   [ids] Granny put on the chart (only unfound ones are drawn)
##   vr_intro    Granny explained the quest
##   vr_party_done / vr_keepsake   the finale ran / the keepsake was given
## Carried groups (st 1) come back after a load as followers next to Wren (or
## in the sidecar if she loads at the helm).
## Followers: no collision; a trail of Wren's own footsteps (so they keep to
## where she walked); far behind or off-screen -> pop to the trail. They wait
## (hold) while she's in a dungeon, indoors, or on an island mode (Pikpik,
## Monkeysphere, Fall Dudes); if she went there by boat they wait in the
## sidecar. Chart: the "chart_marker" hook (ui_widgets.gd MapView).

const Data = preload("res://scripts/veggie_rescue_data.gd")
const Camp = preload("res://scripts/veggie_rescue_camp.gd")
const Buddy = preload("res://scripts/veggie_rescue_buddy.gd")
const Sidecar = preload("res://scripts/veggie_rescue_sidecar.gd")
const Fx = preload("res://scripts/fx.gd")
const SF = preload("res://scripts/side_followers.gd")
const Story = preload("res://scripts/story.gd")
const Ocean = preload("res://scripts/ocean.gd")

const PARTY_PATH := "res://scripts/veggie_rescue_party.gd"
const HOLD_KINDS := ["pikpik", "monkeysphere", "falldudes", "keep"]
const CATCH_UP := 22.0         # metres behind: pop to the trail
const MAX_MARKS := 3

static var inst = null

var groups: Array = []
var camps := {}                # id -> Camp
var buddies: Array = []        # carried Buddy nodes (trailing order)
var sidecar: Node3D
var village                    # veggie_rescue_party.gd (built on Veggie Survival Island)
var is_setup := false
var talk_busy := false
var prev_talk := Callable()    # Granny's own talk (content_quests.gd heirloom seeds): kept, offered in a menu
var party_running := false
var trail: Array = []          # Wren's footsteps, newest first (world)
var _last_p := Vector3.INF
var _wait := 0
var _stage := 0                # staged setup (see _setup_step)
var _stage_camps: Array = []   # groups still to build a camp for
var _stage_wait := 0
var _party_req := false        # the village script is loading on a thread
var next_seed := -1            # (tests) the seed the next staged setup picks spots with
var _party_gen := 0            # finales started (stale progress toasts check it)
# test hooks
var teleports := 0
var holds := 0
var keepsakes := 0


func _init() -> void:
	name = "VeggieRescue"


func _ready() -> void:
	inst = self
	add_to_group("chart_marker")


func _exit_tree() -> void:
	if inst == self:
		inst = null


# ====================================================================== setup

func _can_setup() -> bool:
	var m = Game.main
	if m == null or not is_instance_valid(m) or m.get("world") == null or Game.player == null or not is_instance_valid(Game.player):
		return false
	if not bool(m.get("boot_done")) or not m.world.is_built():
		return false
	if Game.hud == null or bool(Game.hud.get("title_open")) or Game.pending_continue:
		return false
	return Game.boat != null and is_instance_valid(Game.boat)


func setup() -> void:
	while not is_setup:
		_setup_step(true)


## Setup, one piece a frame, so starting an adventure doesn't hitch:
## 1) once the shore map is done, pick (new adventure) or load the ten spots,
##    all in one go, so a seed always gives the same layout, and save them; the village script starts
##    loading on a thread (compiling it was most of the old hitch)
## 2) one camp a frame, then the sidecar
## 3) the village (once its script is in), carried followers, Granny's hook.
## `now` = do it all this frame (no waiting on the thread).
func _setup_step(now: bool = false) -> void:
	if is_setup:
		return
	if _stage == 0:
		# the sea spots skip shallows using the shore map, built a few rows a
		# frame at boot: wait for it, so a seed always picks the same spots
		if not now and Ocean._shore_row < Ocean.SHORE_RES and _stage_wait < 900:
			_stage_wait += 1
			return
		_stage_wait = 0
		groups = load_groups()
		if groups.size() != Data.GROUPS:
			groups = generate(next_seed)
			save_groups()
		next_seed = -1
		_stage_camps.clear()
		for g in groups:
			if int(g["st"]) == 0:
				_stage_camps.append(g)
		if not now and not ResourceLoader.has_cached(PARTY_PATH):
			_party_req = ResourceLoader.load_threaded_request(PARTY_PATH) == OK
		_stage = 1
		return
	if _stage == 1:
		if not _stage_camps.is_empty():
			_make_camp(_stage_camps.pop_front())
			return
		_ensure_sidecar()
		_stage = 2
		return
	if _party_req and not now and _stage_wait < 900 and ResourceLoader.load_threaded_get_status(PARTY_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_stage_wait += 1
		return
	_build_rest()
	_sync_quest()
	is_setup = true


## The village script: from the thread if it was loading there.
func _party_script() -> Script:
	if _party_req:
		_party_req = false
		if ResourceLoader.load_threaded_get_status(PARTY_PATH) != ResourceLoader.THREAD_LOAD_FAILED:
			var r = ResourceLoader.load_threaded_get(PARTY_PATH)
			if r is Script:
				return r
	return load(PARTY_PATH)


## The journal row (story.gd SIDE_QUESTS "vrescue") for runs from before it
## existed: started once Granny explained or a group was found, done after the party.
func _sync_quest() -> void:
	if (Game.flag("vr_intro") or found_count() > 0) and not Game.flag("sq_vrescue"):
		Game.set_flag("sq_vrescue")
	if Game.flag("vr_party_done") and not Game.flag("sq_vrescue_done"):
		Game.set_flag("sq_vrescue_done")


## Throw away this run's groups and pick new ones (tests; a new adventure
## starts with no vr_groups and gets here through setup()).
func regenerate(seed_v: int = -1) -> void:
	_clear_world()
	groups = generate(seed_v)
	Game.flags.erase("vr_marked")
	save_groups()
	_build_world()


func generate(seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	if seed_v < 0:
		rng.randomize()
	else:
		rng.seed = seed_v
	var w = Game.main.world
	var orr: Node = w.get_node_or_null("Orrery")
	var op := (orr as Node3D).global_position if orr is Node3D else Vector3.INF
	var space := (Game.player as Node3D).get_world_3d().direct_space_state
	return Data.generate(rng, space, get_tree(), op)


## vr_groups from the save, checked (an odd or hand-edited save regenerates).
func load_groups() -> Array:
	var raw = Game.flags.get("vr_groups", [])
	var out: Array = []
	if not (raw is Array):
		return out
	for g in raw:
		if not (g is Dictionary):
			return []
		var d: Dictionary = (g as Dictionary).duplicate(true)
		var p = d.get("pos")
		var v = d.get("veg")
		if not (p is Array) or (p as Array).size() != 3 or not (v is Array) or (v as Array).is_empty():
			return []
		for e in v:
			if not (e is Array) or (e as Array).size() < 4:
				return []
		d["id"] = out.size()
		d["st"] = clampi(int(d.get("st", 0)), 0, 2)
		d["line"] = int(d.get("line", 0))
		d["yaw"] = float(d.get("yaw", 0.0))
		d["kind"] = "sea" if str(d.get("kind", "")) == "sea" else "beach"
		out.append(d)
	return out


func save_groups() -> void:
	Game.flags["vr_groups"] = groups.duplicate(true)
	Game.request_save()


func _build_world() -> void:
	for g in groups:
		if int(g["st"]) == 0:
			_make_camp(g)
	_ensure_sidecar()
	_build_rest()


func _build_rest() -> void:
	var vi = _veggie_isle()
	if vi != null and village == null:
		village = _party_script().new()
		village.name = "VeggieHomecoming"
		village.mgr = self
		vi.add_child(village)
	elif village != null and is_instance_valid(village):
		for g in groups:
			if int(g["st"]) == 2:
				village._add_home(g, false)
	for g in groups:
		if int(g["st"]) == 1:
			_spawn_carried(g)
	_hook_elder()


func _clear_world() -> void:
	for id in camps:
		if is_instance_valid(camps[id]):
			camps[id].queue_free()
	camps.clear()
	for b in buddies:
		if is_instance_valid(b):
			b.queue_free()
	buddies.clear()
	if village != null and is_instance_valid(village):
		village.reset_homes()


func _make_camp(g: Dictionary) -> void:
	var c := Camp.new()
	c.name = "VeggieCamp%d" % int(g["id"])
	c.group = g
	c.mgr = self
	var p := Data.pos_of(g)
	c.position = Vector3(p.x, p.y if str(g["kind"]) == "beach" else 0.0, p.z)
	add_child(c)
	camps[int(g["id"])] = c


func _ensure_sidecar() -> void:
	if sidecar != null and is_instance_valid(sidecar):
		return
	var b = Game.boat
	if b == null or not is_instance_valid(b):
		return
	sidecar = Sidecar.new()
	sidecar.boat = b
	b.add_child(sidecar)


func _spawn_carried(g: Dictionary) -> void:
	var p := (Game.player as Node3D).global_position
	for v in g["veg"]:
		var b := _new_buddy(g, v)
		add_child(b)
		b.global_position = p + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
		b.mode = "follow"
		b.target = b.global_position
		buddies.append(b)


func _new_buddy(g: Dictionary, v: Array) -> Node3D:
	var b := Buddy.new()
	b.kind = str(v[0])
	b.npc_name = str(v[1])
	b.acc = str(v[2])
	b.acc_col = Color(str(v[3]))
	b.group_id = int(g["id"])
	return b


func _veggie_isle():
	var w = Game.main.world if Game.main else null
	return w.veggie_isle if w != null and "veggie_isle" in w and w.veggie_isle != null and is_instance_valid(w.veggie_isle) else null


## Granny Allium (an elder of the Root Tribe, by the feast table) runs the
## drop-off and the clues. Her own lines stay for small talk.
func elder():
	var vi = _veggie_isle()
	if vi == null:
		return null
	for f in vi.folk:
		if is_instance_valid(f) and str(f.npc_name) == Data.ELDER:
			return f
	return null


func _hook_elder() -> void:
	var f = elder()
	if f == null:
		return
	if f.on_talk != Callable(self, "talk_elder"):
		if f.on_talk.is_valid():
			prev_talk = f.on_talk
		f.on_talk = talk_elder
	f.important = f.important or carried_count() > 0


## Granny still has her own heirloom-seeds quest (content_quests.gd): while it's
## unfinished and no veggies need dropping off, talking asks which topic.
func elder_menu() -> bool:
	if not prev_talk.is_valid() or Game.flag("sq_seeds_done"):
		return false
	if carried_count() > 0:
		return false
	return not (home_count() >= groups.size() and not Game.flag("vr_party_done"))


# ====================================================================== queries

func count_state(st: int) -> int:
	var n := 0
	for g in groups:
		if int(g["st"]) == st:
			n += 1
	return n


func found_count() -> int:
	return count_state(1) + count_state(2)


func carried_count() -> int:
	return count_state(1)


func home_count() -> int:
	return count_state(2)


func marked() -> Array:
	var out: Array = []
	var raw = Game.flags.get("vr_marked", [])
	if raw is Array:
		for v in raw:
			var id := int(v)
			if id >= 0 and id < groups.size() and int(groups[id]["st"]) == 0 and not id in out:
				out.append(id)
	return out


func seated_count() -> int:
	return sidecar.count() if sidecar != null and is_instance_valid(sidecar) else 0


## The MARKER HOOK (ui_widgets.gd MapView): the groups Granny marked.
func chart_markers() -> Array:
	var out: Array = []
	for id in marked():
		out.append({"pos": Data.pos_of(groups[id]), "label": "Stranded veggies!", "color": Color("ff8a3c"), "draw": _draw_icon})
	return out


func _draw_icon(ci: CanvasItem, at: Vector2, cell: float) -> void:
	var r := clampf(cell * 0.075, 7.0, 15.0)
	var ink := Color("1a2a4a")
	ci.draw_circle(at, r + 2.5, ink)
	ci.draw_circle(at, r, Color("e8402e"))          # a little tomato
	for k in 3:
		var a := -PI * 0.5 + (k - 1) * 0.7
		ci.draw_line(at + Vector2(0, -r * 0.8), at + Vector2(cos(a), sin(a)) * r * 1.35 + Vector2(0, -r * 0.5), Color("4fa83d"), maxf(2.0, r * 0.28))
	for sx in [-1.0, 1.0]:
		ci.draw_circle(at + Vector2(sx * r * 0.36, -r * 0.05), r * 0.22, Color.WHITE)
		ci.draw_circle(at + Vector2(sx * r * 0.36, -r * 0.0), r * 0.12, ink)
	ci.draw_arc(at + Vector2(0, r * 0.25), r * 0.3, 0.3, PI - 0.3, 8, ink, maxf(1.5, r * 0.12))


# ====================================================================== talking

## A stranded group: a quirky hello, then "Lead them home" / "Not yet".
func talk_camp(camp) -> void:
	if talk_busy or party_running:
		return
	var g: Dictionary = camp.group
	if int(g["st"]) != 0:
		return
	talk_busy = true
	var who := Data.leader_name(g)
	var pool: Array = Data.SEA_LINES if str(g["kind"]) == "sea" else Data.BEACH_LINES
	var ln: Array = pool[int(g.get("line", 0)) % pool.size()]
	await Game.say([[who, ln[0]], [who, ln[1]]])
	if not is_instance_valid(camp):
		talk_busy = false
		return
	var r: int = await Game.ask(who, Data.ASK, ["Lead them home", "Not yet"])
	if r == 0:
		await Game.say([[who, Data.YES_LINES[int(g["id"]) % Data.YES_LINES.size()]]])
		recruit(int(g["id"]))
	else:
		await Game.say([[who, Data.NOT_YET]])
	talk_busy = false


## Group `id` joins Wren: the camp's own veggies become followers.
func recruit(id: int) -> bool:
	if id < 0 or id >= groups.size() or int(groups[id]["st"]) != 0:
		return false
	var g: Dictionary = groups[id]
	g["st"] = 1
	var c = camps.get(id)
	if c != null and is_instance_valid(c):
		for b in c.buddies:
			if not is_instance_valid(b):
				continue
			var gp: Vector3 = b.global_position
			b.get_parent().remove_child(b)
			add_child(b)
			b.global_position = gp
			b.scale = Vector3.ONE
			b.rotation = Vector3(0, b.rotation.y, 0)
			b.mode = "follow"
			b.target = gp
			b.set_process(true)
			b.cheer()
			buddies.append(b)
		Fx.dust(c.global_position + Vector3(0, 0.6, 0), 8, Color("efe3c8"), 0.6)
		c.queue_free()
	else:
		_spawn_carried(g)
	camps.erase(id)
	save_groups()
	Story.start_quest("vrescue")
	var f = elder()
	if f != null:
		f.important = true
	if Game.hud:
		Game.hud.toast("Veggies found: %d of %d groups! Lead them to Veggie Survival Island." % [found_count(), groups.size()], 4.0, -1, _toast_keep())
	return true


## Granny Allium. Carrying veggies: drop-off (and the finale once all ten are
## home). Otherwise the clues: up to three unfound groups marked on the chart.
func talk_elder(_f = null) -> void:
	if talk_busy or party_running:
		return
	if elder_menu():
		talk_busy = true
		var t: int = await Game.ask(Data.ELDER, "Hello, dear! What's on your mind?", ["Your heirloom seeds", "The stranded veggies"])
		talk_busy = false
		if t == 0:
			await prev_talk.call(_f)
			return
	talk_busy = true
	var g_name := Data.ELDER
	if carried_count() > 0:
		var names := PackedStringArray()
		for g in groups:
			if int(g["st"]) == 1:
				names.append(Data.leader_name(g))
		await Game.say([[g_name, "Oh my stars and stalks! Is that... %s?! Come here, you lot! *sniff* Sorry. Onion. I cry at everything." % _and_list(names)],
			[g_name, "Welcome home, sprouts. There's a spot for every one of you by the feast fire."]])
		await drop_off()
		talk_busy = false
		if home_count() >= groups.size() and not Game.flag("vr_party_done"):
			await finale()
		return
	if Game.flag("vr_party_done"):
		var r: int = await Game.ask(g_name, "Every veggie is home, dearie! Fancy another party?", ["Throw the party again!", "Just saying hello"])
		talk_busy = false
		if r == 0:
			await finale(true)
		else:
			await Game.say([[g_name, "In my day we partied for a week. Now my knees party for a week. Without me."]])
		return
	var lines: Array = []
	if not Game.flag("vr_intro"):
		Game.set_flag("vr_intro")
		Story.start_quest("vrescue")
		lines.append([g_name, "Oh, a visitor! *sniff* Sorry, dear, onion. Listen: a storm blew ten groups of our sprouts clean off the island. Ten! Some are camping on far-off beaches, some are clinging to buoys at sea."])
		lines.append([g_name, "Find them, ask them home, and bring them to me. They'll follow you anywhere. Even onto that grumpy boat."])
	var unfound: Array = []
	for g in groups:
		if int(g["st"]) == 0:
			unfound.append(int(g["id"]))
	if unfound.is_empty():
		lines.append([g_name, "Every group's been found! Bless you. Now bring the stragglers home, dear."])
		await Game.say(lines)
		talk_busy = false
		return
	var m := mark_more()
	lines.append([g_name, "My old nose can smell where some of them are. I'll mark them on your sea chart with little veggie faces." if m.size() > 1 else "My old nose can smell one more lot. I'll mark them on your sea chart."])
	for id in m:
		lines.append([g_name, Data.clue(groups[id])])
	lines.append([g_name, "%d of %d groups still out there. Off you go, dear. And wrap up warm." % [unfound.size(), groups.size()]])
	await Game.say(lines)
	if Game.hud:
		Game.hud.toast("Granny Allium marked %d stranded veggie group%s on your sea chart." % [m.size(), "" if m.size() == 1 else "s"], 4.0)
	talk_busy = false


## Mark unfound groups until up to MAX_MARKS are on the chart; returns them.
func mark_more() -> Array:
	var m := marked()
	var cand: Array = []
	for g in groups:
		var id := int(g["id"])
		if int(g["st"]) == 0 and not id in m:
			cand.append(id)
	cand.shuffle()
	while m.size() < MAX_MARKS and not cand.is_empty():
		m.append(cand.pop_back())
	Game.flags["vr_marked"] = m.duplicate()
	Game.request_save()
	return m


## Toast `keep` for the quest's progress lines: a line still up or waiting
## (behind the drop-off dialog) goes as soon as a finale starts, never mid-party
## or after it.
func _toast_keep() -> Callable:
	var gen := _party_gen
	return func() -> bool: return gen == _party_gen and not party_running


static func _and_list(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return names[0] if names.size() == 1 else "you"
	return ", ".join(names.slice(0, names.size() - 1)) + " and " + names[names.size() - 1]


## Every carried group moves into the village (the followers hop to their new home).
func drop_off() -> int:
	var ids: Array = []
	for g in groups:
		if int(g["st"]) == 1:
			g["st"] = 2
			ids.append(int(g["id"]))
	if ids.is_empty():
		return 0
	var movers := buddies.duplicate()
	buddies.clear()
	for b in movers:
		if is_instance_valid(b):
			var gp: Vector3 = b.global_position
			b.get_parent().remove_child(b)
			add_child(b)
			b.global_position = gp
			b.scale = Vector3.ONE
			b.rotation = Vector3.ZERO
	save_groups()
	if village != null and is_instance_valid(village):
		await village.welcome(ids, movers)
	for b in movers:
		if is_instance_valid(b):
			b.queue_free()
	var f = elder()
	if f != null:
		f.important = not Game.flag("sq_seeds")   # (her seeds quest's own "come talk to me")
	if Game.hud:
		Game.hud.toast("%d of %d veggie groups home!" % [home_count(), groups.size()], 4.0, -1, _toast_keep())
	return ids.size()


## All ten home: the party (once; Granny can throw it again), then the keepsake.
func finale(replay: bool = false) -> void:
	if party_running or village == null or not is_instance_valid(village):
		return
	party_running = true
	_party_gen += 1   # (the progress toasts' keep: one still up or queued goes now)
	await village.party(replay)
	party_running = false
	if not Game.flag("vr_party_done"):
		Game.set_flag("vr_party_done")
	Story.finish_quest("vrescue")
	if not Game.flag("vr_keepsake"):
		Game.set_flag("vr_keepsake")
		keepsakes += 1
		await Game.say([[Data.ELDER, "Before you go, dear: the sprouts made you something. Every one of them carved a bit. The carrots did the eyes. Badly."],
			["★", "You got the Homecoming Totem! Find it in your house's Decorate storage."]])
		Game.request_save()


# ====================================================================== followers

func _process(delta: float) -> void:
	if not is_setup:
		if _can_setup():
			_wait += 1
			if _wait > 2:   # the world's colliders exist after a physics step
				_setup_step()   # one piece a frame
		return
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	_ensure_sidecar()
	if Engine.get_process_frames() % 60 == 0:
		_hook_elder()   # (someone else re-hooked Granny? chain them again)
	_trail(p)
	if buddies.is_empty():
		if sidecar != null and sidecar.visible and sidecar.count() == 0:
			sidecar.visible = false
		return
	var in_boat: bool = p.in_boat and p.boat_ref == Game.boat
	var hold := not in_boat and forbidden(p)
	var cam := get_viewport().get_camera_3d()
	var i := 0
	for b in buddies:
		if not is_instance_valid(b):
			continue
		if in_boat:
			if b.mode != "seat":
				_seat(b)
		elif hold:
			if b.mode == "follow":
				b.mode = "hold"
				holds += 1
		else:
			var want := target_for(i, p)
			if b.mode == "seat":
				_unseat(b, want)
			elif b.mode == "hold":
				b.mode = "follow"
			b.target = want
			var d: float = b.global_position.distance_to(want)
			if d > CATCH_UP or (d > 9.0 and cam != null and not cam.is_position_in_frustum(b.global_position)):
				b.global_position = want
				teleports += 1
				Fx.dust(want + Vector3(0, 0.4, 0), 3, Color("efe3c8"), 0.4)
		i += 1
	if sidecar != null:
		sidecar.visible = sidecar.count() > 0
	_reseat()


## Somewhere Wren goes without them (they wait where they are, or in the sidecar).
func forbidden(p) -> bool:
	var pos: Vector3 = (p as Node3D).global_position
	if pos.y > 100.0 or Game.in_dungeon(pos) or p.get("pik") != null:
		return true
	if str(Game.island_kinds.get(Game.cell_of(pos), "")) in HOLD_KINDS:
		return true
	return SF._inside_dungeon(p)


## Wren's footsteps: a point every 0.35 m she walks or swims (a jump of more
## than 8 m in one frame = a teleport: start over).
func _trail(p) -> void:
	var gp: Vector3 = (p as Node3D).global_position
	if p.in_boat:
		_last_p = gp
		trail.clear()
		return
	if not _last_p.is_finite() or gp.distance_to(_last_p) > 8.0:
		trail = [gp]
	elif (p.is_on_floor() or bool(p.get("swimming"))) and (trail.is_empty() or gp.distance_to(trail[0]) > 0.35):
		trail.push_front(gp)
		if trail.size() > 60:
			trail.resize(60)
	_last_p = gp


## Follower i's spot: rows of three along Wren's trail, ~1.7 m behind her.
func target_for(i: int, p) -> Vector3:
	var back := 1.7 + 1.05 * float(i / 3)
	var lat := (float(i % 3) - 1.0) * 0.8
	var gp: Vector3 = (p as Node3D).global_position
	var pts: Array = [gp] + trail
	var acc := 0.0
	for k in range(1, pts.size()):
		var a: Vector3 = pts[k - 1]
		var b: Vector3 = pts[k]
		var seg := a.distance_to(b)
		if acc + seg >= back:
			var u := (back - acc) / maxf(seg, 0.001)
			var at := a.lerp(b, u)
			var dir := Vector3(a.x - b.x, 0, a.z - b.z).normalized()
			return at + Vector3(dir.z, 0, -dir.x) * lat
		acc += seg
	var m = p.get("model")
	var yaw: float = (m as Node3D).global_rotation.y if m is Node3D else 0.0
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var last: Vector3 = pts[pts.size() - 1]
	var rest := back - acc
	return last - fwd * rest + Vector3(fwd.z, 0, -fwd.x) * lat


func _seat(b) -> void:
	_ensure_sidecar()
	if sidecar == null:
		return
	var from: Vector3 = b.global_position
	b.get_parent().remove_child(b)
	sidecar.seats.add_child(b)
	b.mode = "seat"
	b.scale = Vector3.ONE * b.seat_scale
	b.rotation = Vector3.ZERO
	b.position = Sidecar.seat(sidecar.count() - 1)
	b.set_shadows(false)
	b.kick(4.0)
	if from.distance_to(b.global_position) > 3.0:
		Fx.dust(b.global_position + Vector3(0, 0.3, 0), 2, Color("ffffff"), 0.35)
	sidecar.visible = true


func _unseat(b, at: Vector3) -> void:
	b.get_parent().remove_child(b)
	add_child(b)
	b.global_position = at
	b.mode = "follow"
	b.target = at
	b.scale = Vector3.ONE
	b.rotation = Vector3.ZERO
	b.jump_y = 0.0
	b.set_shadows(true)
	b.cheer()


## Keep seat order tidy (a group got dropped off / a follower was freed).
func _reseat() -> void:
	if sidecar == null or sidecar.count() == 0:
		return
	var k := 0
	for b in sidecar.seats.get_children():
		var want := Sidecar.seat(k)
		if (b as Node3D).position.distance_to(want) > 0.01:
			(b as Node3D).position = want
		k += 1
