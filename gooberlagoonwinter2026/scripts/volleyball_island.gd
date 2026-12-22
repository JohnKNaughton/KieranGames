extends Node3D
## Spike Sands (cell 1,3; replaced Lonely Palm, which moved to share 1,2 with
## Kelpie Cove). Silly animal doubles beach volleyball on two courts, with a
## cycling tournament (winners stay on, a new team rotates in), spectators
## and Coach Honk the goose announcer. Tournament state is per session.
## Three AI courts rotate eight teams. On the Challenge Court (south) Wren teams
## up with Otto the otter: talk to Coach Honk, pick a team, first to 5 wins.
## Run under the ball's landing ring to bump it back. Side quest "volley":
## first win = Gem Shard, beating The Walrus Wall = Champion's Visor.

const Toon = preload("res://scripts/toon.gd")
const Story = preload("res://scripts/story.gd")
const JoinPlay = preload("res://scripts/side_joinplay.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame start / score / results cards
## Tuning for joining live matches (side_joinplay.gd)
var join := {"half": 8.0, "width": 4.0, "arc": 5.0, "catch": 2.4, "kind": "volley", "ring": Color("ffd23f")}

const G := 2.0
const R := 70.0
const SAND := Color("f6e2a6")
const WIN_PTS := 7
const COURTS := [Vector3(-18, 0, 0), Vector3(18, 0, 0), Vector3(0, 0, -34)]
const CHALLENGE := Vector3(-14, 0, 44)
const CH_WIN := 5
## [team index, difficulty label, return chance]
const RIVALS := [[4, "easy", 0.55], [2, "tricky", 0.68], [5, "the champs", 0.8]]

## [team name, colour, animal A, animal B]
const TEAMS := [
	["The Sandy Clams", Color("e0453a"), "crab", "crab"],
	["Beak Squad", Color("3f6fd9"), "penguin", "toucan"],
	["Hip Hop Hippos", Color("b07ad9"), "hippo", "hippo"],
	["Flamingo Flingos", Color("ff7eb6"), "flamingo", "flamingo"],
	["Frog Legs FC", Color("4fb848"), "frog", "frog"],
	["The Walrus Wall", Color("8a5a2b"), "walrus", "seal"],
	["The Pig Pen", Color("ffb3c4"), "pig", "pig"],
	["Goat Rodeo", Color("e8c84a"), "goat", "goat"],
]
const ANIMAL := {
	"crab": [Color("e8553a"), 0.55], "penguin": [Color("2b2f45"), 0.6], "toucan": [Color("161018"), 0.5],
	"hippo": [Color("a99bc9"), 0.95], "flamingo": [Color("ff9ec4"), 0.5], "frog": [Color("6fcf4a"), 0.55],
	"walrus": [Color("a8743f"), 1.0], "seal": [Color("8d8a99"), 0.7], "pig": [Color("ffb3c4"), 0.65],
	"goat": [Color("f2e1c4"), 0.6], "otter": [Color("7a5230"), 0.55], "turtle": [Color("5aa05a"), 0.6], "capybara": [Color("a8743f"), 0.7],
}

var world
var announcer
var courts: Array = []      # Dictionary per court
var queue: Array = []       # team indices waiting to play
var wins := {}              # team index -> matches won
var t := 0.0
var crowd: Array = []       # spectator Node3Ds (bob / wave)
var points_scored := 0      # tests
var matches_done := 0       # tests
# --- challenge match (Wren + Otto vs a team)
var ch := {}                # empty = no match
var ch_ball: Node3D
var ch_ring: Node3D
var otto: Node3D
var ch_rivals: Array = []   # rival player models
var ch_skill_override := -1.0   # tests: force rival return chance
var ch_wins := 0            # tests
var cheer := 0.0            # crowd goes wild for a moment after Wren scores
var resort                  # side_resort.gd (west annex)
var pickle                  # side_pickleball.gd (east annex)
const TAUNTS := {
	4: ["Frog Legs FC", "Ribbit! (They do a synchronised hop. It's honestly impressive.)"],
	2: ["Hip Hop Hippos", "We're gonna BUMP, SET and SPIKE you! ...Then nap."],
	5: ["The Walrus Wall", "Nothing gets past the Wall. NOTHING. Not even lunch."],
}


func build(w) -> void:
	world = w
	Toon.land(self, R + 8.0, R, -5.0, 1.0, SAND)
	Toon.land(self, R - 4.0, R - 8.0, 1.0, G, SAND.lightened(0.1))
	for i in 14:
		var a := i * TAU / 14.0 + 0.2
		Toon.palm(self, Vector3(cos(a), 0, sin(a)) * (R - 6.0) + Vector3(0, G, 0), randf_range(5.5, 7.5))
	Toon.sign_label(self, "SPIKE SANDS", Vector3(0, G + 9.0, -16), 96, Color("ffd23f"))
	# boardwalk + dock toward the south-west (Gullhaven)
	Toon.box(self, Vector3(60, 0.3, 4), Color("a8743f"), Vector3(0, G + 0.15, 14))
	Toon.box(self, Vector3(6, 0.4, 30), Color("a8743f"), Vector3(-30, 0.8, R + 8.0))
	# snack shack
	Toon.solid_box(self, Vector3(6, 3, 4), Color("ffd23f"), Vector3(30, G + 1.5, 22))
	Toon.box(self, Vector3(7, 0.4, 5), Color("e0453a"), Vector3(30, G + 3.3, 22))
	Toon.sign_label(self, "FRIES & FISHSTICKS", Vector3(30, G + 4.4, 22), 40, Color("fff7e0"))
	# umbrellas
	for p in [Vector3(-36, 0, 20), Vector3(-8, 0, 24), Vector3(10, 0, 26), Vector3(40, 0, -18)]:
		Toon.cyl(self, 0.08, 0.08, 3.0, Color("fbf6ea"), p + Vector3(0, G + 1.5, 0))
		Toon.cyl(self, 0.1, 2.2, 0.7, [Color("e0453a"), Color("3f6fd9"), Color("ffd23f")].pick_random(), p + Vector3(0, G + 3.1, 0), Vector3.ZERO, true, 10)
	# sleepy turtle under the first umbrella
	_animal(self, "turtle", Color("fbf6ea"), Vector3(-36, G, 21))
	Toon.sign_label(self, "z z Z", Vector3(-36, G + 2.2, 21), 50, Color("e8e2ff"))
	# kid sandcastle
	_animal(self, "otter", Color("ffd23f"), Vector3(10, G, 30))
	Toon.cyl(self, 0.9, 1.1, 1.0, Color("e8c48a"), Vector3(11.8, G + 0.5, 30))
	Toon.cyl(self, 0.4, 0.5, 0.8, Color("e8c48a"), Vector3(11.8, G + 1.4, 30))
	for i in TEAMS.size():
		queue.append(i)
		wins[i] = 0
	for ci in COURTS.size():
		_court(ci, COURTS[ci])
	_challenge_court()
	# the resort (west) and the pickleball annex (east): side_resort.gd, side_pickleball.gd
	resort = preload("res://scripts/side_resort.gd").new()
	resort.name = "Resort"
	add_child(resort)
	resort.build(self)
	pickle = preload("res://scripts/side_pickleball.gd").new()
	pickle.name = "Pickleball"
	add_child(pickle)
	pickle.build(self)
	# announcer: Coach Honk on a lifeguard chair between the courts
	Toon.box(self, Vector3(2, 3, 2), Color("fbf6ea"), Vector3(0, G + 1.5, -8))
	announcer = world._npc(self, "Coach Honk", {"skin": Color("fbf6ea"), "shirt": Color("e0453a"), "pants": Color("2b2f45"), "hat": "captain", "hat_color": Color("ffd23f")}, Vector3(0, G, -4), talk_announcer)
	Toon.cyl(self, 0.12, 0.35, 0.8, Color("ffd23f"), Vector3(0.8, G + 1.4, -3.6), Vector3(0, 0, 70))


func _animal(parent: Node3D, kind: String, team: Color, pos: Vector3, extras: Dictionary = {}) -> Node3D:
	# chibi animal look lives in char_models.gd (model agent); extras: sunglasses, visor,
	# sunhat, swim_ring, towel, paddle, sweatband (Colors)
	var a: Array = ANIMAL.get(kind, ANIMAL["pig"])
	var n: Node3D = preload("res://scripts/char_models.gd").animal(kind, a[0], a[1], team, extras)
	n.position = pos
	parent.add_child(n)
	return n


func _court(ci: int, c: Vector3) -> void:
	Toon.box(self, Vector3(16, 0.05, 8), Color("f9eab8"), c + Vector3(0, G + 0.03, 0), Vector3.ZERO, false)
	for z in [-4.0, 4.0]:
		Toon.box(self, Vector3(16, 0.06, 0.15), Color("fbf6ea"), c + Vector3(0, G + 0.05, z), Vector3.ZERO, false)
	for x in [-8.0, 8.0]:
		Toon.box(self, Vector3(0.15, 0.06, 8), Color("fbf6ea"), c + Vector3(x, G + 0.05, 0), Vector3.ZERO, false)
	for z in [-4.6, 4.6]:
		Toon.cyl(self, 0.08, 0.08, 2.6, Color("6b4423"), c + Vector3(0, G + 1.3, z))
	Toon.box(self, Vector3(0.05, 0.8, 9.2), Color("fbf6ea"), c + Vector3(0, G + 2.1, 0), Vector3.ZERO, false)
	var board := scoreboard(self, c + Vector3(0, G, -6.2))
	# bleachers on the far side with cheering fans
	for i in 3:
		Toon.solid_box(self, Vector3(14, 0.5 * (i + 1), 1.4), [Color("e0453a"), Color("fbf6ea"), Color("3f6fd9")][i], c + Vector3(0, G + 0.25 * (i + 1), -8.0 - i * 1.4))
	var kinds := ANIMAL.keys()
	for i in 7:
		var row := i % 3
		var f := _animal(self, kinds[(i * 5 + ci) % kinds.size()], Color("ffd23f"), c + Vector3(-6 + i * 2.0, G + 0.5 * (row + 1), -8.0 - row * 1.4))
		f.set_meta("y0", G + 0.5 * (row + 1))
		crowd.append(f)
	var ball := Toon.ball(self, 0.35, Color("fbf6ea"), c + Vector3(0, G + 3, 0))
	var d := {"c": c, "board": board, "ball": ball, "players": [], "a": -1, "b": -1, "sa": 0, "sb": 0,
		"from": Vector3.ZERO, "to": Vector3.ZERO, "ft": 0.0, "dur": 1.2, "hits": 0, "side": 1, "pause": 1.0}
	courts.append(d)
	_new_match(d)
	JoinPlay.add_post(self, d, ci)


func _new_match(d: Dictionary) -> void:
	for p in d["players"]:
		if is_instance_valid(p):
			p.queue_free()
	d["players"] = []
	if d["a"] < 0:
		d["a"] = queue.pop_front()
	if d.get("keep_b", false):
		d["keep_b"] = false          # Wren's pair stays on (side_joinplay.gd)
	else:
		d["b"] = queue.pop_front()
	d["sa"] = 0
	d["sb"] = 0
	var c: Vector3 = d["c"]
	for side in 2:
		var tm: Array = TEAMS[d["a"] if side == 0 else d["b"]]
		var sx := -1.0 if side == 0 else 1.0
		for k in 2:
			var p := _animal(self, tm[2 + k], tm[1], c + Vector3(sx * (3.0 + k * 2.5), G, -1.5 + k * 3.0))
			p.rotation.y = PI * 0.5 * -sx
			d["players"].append(p)
	_board(d)
	d["pause"] = 1.5
	JoinPlay.on_new_match(self, d)
	if _here():
		Game.hud.toast("Coach Honk: NEW MATCH! %s vs %s! HONK!" % [TEAMS[d["a"]][0], TEAMS[d["b"]][0]], 3.0)


## A chunky wooden scoreboard on two posts (Wind Waker sign style). Returns
## the Label3D to write the score into. Faces +Z (towards the court).
func scoreboard(parent: Node3D, base: Vector3, width: float = 6.0) -> Label3D:
	var wood := Color("8a5a2b")
	for sx in [-1.0, 1.0]:
		Toon.cyl(parent, 0.14, 0.17, 3.4, wood.darkened(0.25), base + Vector3(sx * (width * 0.5 - 0.3), 1.7, 0))
	Toon.box(parent, Vector3(width, 1.9, 0.25), wood, base + Vector3(0, 3.3, 0))
	Toon.box(parent, Vector3(width - 0.3, 1.6, 0.05), Color("2b2f45"), base + Vector3(0, 3.3, 0.14), Vector3.ZERO, false)
	var l := Label3D.new()
	l.font_size = 72
	l.outline_size = 10
	l.pixel_size = 0.006
	l.modulate = Color("fff7e0")
	l.outline_modulate = Color("161018")
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.position = base + Vector3(0, 3.55, 0.2)
	l.font_size = 140
	parent.add_child(l)
	# team names under the big score (only readable up close anyway)
	var names := Label3D.new()
	names.font_size = 36
	names.outline_size = 8
	names.pixel_size = 0.006
	names.modulate = Color("ffd23f")
	names.outline_modulate = Color("161018")
	names.position = base + Vector3(0, 2.75, 0.2)
	names.visibility_range_end = 22.0
	parent.add_child(names)
	l.set_meta("names", names)
	return l


## Write "A vs B" + the score onto a scoreboard() label.
static func board_text(l: Label3D, a: String, sa: int, b: String, sb: int) -> void:
	l.text = "%d - %d" % [sa, sb]
	var n = l.get_meta("names", null)
	if n:
		n.text = "%s  vs  %s" % [a, b]


## Small floating name tags only show up close (like NPC name tags).
static func near_tag(l: Label3D, dist: float = 14.0) -> Label3D:
	l.visibility_range_end = dist
	l.visibility_range_end_margin = 2.0
	return l


func _join_animal(kind: String, team: Color, pos: Vector3) -> Node3D:
	return _animal(self, kind, team, pos)


func _board(d: Dictionary) -> void:
	board_text(d["board"], TEAMS[d["a"]][0], d["sa"], TEAMS[d["b"]][0], d["sb"])


## Announcer toasts only while Wren is actually on Spike Sands.
## Wren on the main Spike Sands beach (not the resort / pickleball annexes):
## Coach Honk's point calls only play there.
func _on_main_beach() -> bool:
	var p = Game.player
	if not is_inside_tree() or p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return false
	return Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < R + 8.0


func _here() -> bool:
	var p = Game.player
	if not is_inside_tree() or p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return false
	return Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < R + 80.0   # incl. the resort + pickleball annexes


func _near() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.global_position.distance_to(global_position) < 150.0


## Serve / volley: ball flies from the current side to the other.
func _launch(d: Dictionary) -> void:
	var c: Vector3 = d["c"]
	d["side"] = -d["side"]
	var sx: float = d["side"]
	d["from"] = d["ball"].position
	d["to"] = c + Vector3(sx * randf_range(2.0, 7.0), G + 1.2, randf_range(-3.0, 3.0))
	d["ft"] = 0.0
	d["dur"] = randf_range(0.9, 1.4)
	d["hits"] += 1


func score(d: Dictionary, side_a: bool) -> void:
	points_scored += 1
	if side_a:
		d["sa"] += 1
	else:
		d["sb"] += 1
	_board(d)
	d["hits"] = 0
	d["pause"] = 1.6
	if _here():
		Sfx.ambience.shot("cheer", global_position + Vector3(randf_range(-12, 12), 3, randf_range(-12, 12)), -4.0, 0.08)
	if _on_main_beach() and ch.is_empty():
		Game.hud.toast("Coach Honk: POINT %s! %d-%d!" % [TEAMS[d["a"] if side_a else d["b"]][0], d["sa"], d["sb"]], 1.6)
	if d["sa"] >= WIN_PTS or d["sb"] >= WIN_PTS:
		matches_done += 1
		if JoinPlay.match_end(self, d):
			return
		var winner: int = d["a"] if d["sa"] > d["sb"] else d["b"]
		var loser: int = d["b"] if winner == d["a"] else d["a"]
		wins[winner] += 1
		queue.append(loser)
		d["a"] = winner
		if _on_main_beach() and ch.is_empty():
			Game.hud.toast("Coach Honk: %s WIN! Winners stay on! %s, to the back of the line!" % [TEAMS[winner][0], TEAMS[loser][0]], 3.0)
		_new_match(d)


func _process(delta: float) -> void:
	t += delta
	cheer = maxf(0.0, cheer - delta * 0.6)
	if not ch.is_empty():
		_ch_tick(delta)
	var near := _near()
	for i in crowd.size():
		if near:
			crowd[i].position.y = float(crowd[i].get_meta("y0", _crowd_y(i))) + maxf(0.0, sin(t * (3.0 + cheer * 4.0) - i * 0.6)) * (0.5 + cheer * 0.9)
	for d in courts:
		if d.get("wren", false):
			JoinPlay.tick(self, d, delta)   # Wren is playing on this court
			continue
		if d["pause"] > 0.0:
			d["pause"] -= delta
			if d["pause"] <= 0.0:
				d["ball"].position = d["c"] + Vector3(-float(d["side"]) * 6.0, G + 1.5, 0)
				_launch(d)
			continue
		d["ft"] += delta / float(d["dur"])
		var f := clampf(d["ft"], 0.0, 1.0)
		if near:
			var p: Vector3 = (d["from"] as Vector3).lerp(d["to"], f)
			p.y += sin(f * PI) * 5.0
			d["ball"].position = p
			# the closest player on the receiving side runs under the ball and hops
			var best: Node3D = null
			var bd := 1e9
			for pl in d["players"]:
				if signf(pl.position.x - d["c"].x) == signf(d["side"]):
					var dd: float = pl.position.distance_to(d["to"])
					if dd < bd:
						bd = dd
						best = pl
			if best:
				var tgt: Vector3 = d["to"]
				best.position.x = move_toward(best.position.x, tgt.x, delta * 6.0)
				best.position.z = move_toward(best.position.z, tgt.z, delta * 6.0)
				best.position.y = G + (maxf(0.0, sin(f * PI * 2.0)) * 0.6 if f > 0.7 else 0.0)
		if f >= 1.0:
			# chance the rally ends grows each touch
			if randf() < 0.12 + d["hits"] * 0.06:
				score(d, d["side"] > 0)
			else:
				_launch(d)


func _crowd_y(i: int) -> float:
	return G + 0.5 * ((i % 3) + 1)


func talk_announcer() -> void:
	if not ch.is_empty():
		Game.say([["Coach Honk", "Eyes on the ball, kid! HONK!"]])
		return
	var first := not Game.flag("sq_volley")
	if first:
		await Game.say([
			["Coach Honk", "HONK! Welcome to the SPIKE SANDS INVITATIONAL! Winners stay on, losers go to the back of the line. And get a fishstick. Everyone gets a fishstick."],
			["Coach Honk", "You've got the legs for it, kid. Want a game? Otto the otter needs a partner. Nobody wants Otto. Otto bites."],
		])
		Story.start_quest("volley")
	var opts: Array = []
	for r in RIVALS:
		opts.append("%s (%s)" % [TEAMS[r[0]][0], r[1]])
	opts.append("How's the tournament?")
	opts.append("Maybe later")
	var c: int = await Game.ask("Coach Honk", "Challenge Court's open! Pick your rivals. First to %d!" % CH_WIN, opts)
	if c >= 0 and c < RIVALS.size():
		if JoinPlay.is_busy():
			Game.say([["Coach Honk", "You're signed up on a tournament court! One game at a time, champ. HONK."]])
			return
		start_challenge(c)
		return
	if c != RIVALS.size():
		return
	var lines: Array = []
	for d in courts:
		lines.append("%s %d - %d %s" % [TEAMS[d["a"]][0], d["sa"], d["sb"], TEAMS[d["b"]][0]])
	var best := 0
	for k in wins:
		if wins[k] > wins[best]:
			best = k
	await Game.say([
		["Coach Honk", "HONK! Welcome to the SPIKE SANDS INVITATIONAL! Winners stay on, losers go to the back of the line. And get a fishstick. Everyone gets a fishstick."],
		["Coach Honk", "Right now: " + " | ".join(lines)],
		["Coach Honk", Story.react_or("honk", "Tournament leader: %s with %d wins! HONK HONK!" % [TEAMS[best][0], wins[best]])],
	])


func debug_views() -> Array:
	var c := global_position
	return [
		{"name": "60_vb_courts", "pos": c + Vector3(0, G + 6.0, 20), "yaw": 0.0, "pitch": -0.3},
		{"name": "61_vb_challenge", "pos": c + CHALLENGE + Vector3(-12, G + 0.3, 12), "yaw": atan2(-12.0, 12.0), "pitch": -0.25},
		{"name": "62_vb_resort", "pos": c + Vector3(-76, G + 0.3, 14), "yaw": atan2(14.0, 14.0) + PI * 0.25, "pitch": -0.12},
		{"name": "63_vb_pickleball", "pos": c + Vector3(80, G + 0.3, -14), "yaw": -PI * 0.5 + 0.3, "pitch": -0.15},
	]


# ====================================================================== challenge court

func _challenge_court() -> void:
	var c := CHALLENGE
	Toon.box(self, Vector3(16, 0.05, 8), Color("ffe7a8"), c + Vector3(0, G + 0.03, 0), Vector3.ZERO, false)
	for z in [-4.0, 4.0]:
		Toon.box(self, Vector3(16, 0.06, 0.15), Color("e0453a"), c + Vector3(0, G + 0.05, z), Vector3.ZERO, false)
	for x in [-8.0, 8.0]:
		Toon.box(self, Vector3(0.15, 0.06, 8), Color("e0453a"), c + Vector3(x, G + 0.05, 0), Vector3.ZERO, false)
	for z in [-4.6, 4.6]:
		Toon.cyl(self, 0.08, 0.08, 2.6, Color("6b4423"), c + Vector3(0, G + 1.3, z))
	Toon.box(self, Vector3(0.05, 0.8, 9.2), Color("fbf6ea"), c + Vector3(0, G + 2.1, 0), Vector3.ZERO, false)
	Toon.sign_label(self, "CHALLENGE COURT", c + Vector3(0, G + 4.5, -5.0), 72, Color("ffd23f"))
	# a crowd standing round it
	var kinds := ANIMAL.keys()
	for i in 10:
		var side := -1.0 if i < 5 else 1.0
		var f := _animal(self, kinds[(i * 3 + 1) % kinds.size()], Color("e0453a") if side < 0 else Color("3f6fd9"), c + Vector3(-8 + (i % 5) * 4.0, G, side * 7.5 + randf_range(-0.6, 0.6)))
		f.rotation.y = 0.0 if side < 0 else PI
		f.set_meta("y0", G)
		crowd.append(f)
	otto = _animal(self, "otter", Color("2aa198"), c + Vector3(-5, G, 2.5))
	otto.rotation.y = PI * 0.5
	near_tag(Toon.sign_label(otto, "Otto", Vector3(0, 2.0, 0), 44, Color("9ff0e6")))
	ch_ball = Toon.ball(self, 0.35, Color("fbf6ea"), c + Vector3(0, G + 0.35, 6.5))
	ch_ring = Node3D.new()
	add_child(ch_ring)
	var rm := Toon.add_mesh(ch_ring, Toon.torus_mesh(0.9, 1.2), Color("ffd23f"), Vector3(0, 0.06, 0), Vector3.ZERO, false)
	rm.material_override = Toon.mat(Color("ffd23f"), false, 1.2)
	ch_ring.visible = false


func _ch_world(local: Vector3) -> Vector3:
	return to_global(local)


func start_challenge(ri: int) -> void:
	var r: Array = RIVALS[ri]
	for m in ch_rivals:
		if is_instance_valid(m):
			m.queue_free()
	ch_rivals.clear()
	var tm: Array = TEAMS[r[0]]
	for k in 2:
		var m := _animal(self, tm[2 + k], tm[1], CHALLENGE + Vector3(3.5 + k * 2.5, G, -1.5 + k * 3.0))
		m.rotation.y = -PI * 0.5
		ch_rivals.append(m)
	ch = {"ri": ri, "team": r[0], "skill": float(r[2]), "sw": 0, "so": 0, "side": 1, "from": Vector3.ZERO, "to": Vector3.ZERO,
		"ft": 0.0, "dur": 1.3, "hits": 0, "pause": 2.0, "recv": "", "serve": -1}
	var p = Game.player
	if p and is_instance_valid(p) and not p.in_boat:
		p.global_position = to_global(CHALLENGE + Vector3(-4, G + 0.3, -1))
		p.velocity = Vector3.ZERO
		if Game.rig:
			Game.rig.yaw = -PI * 0.5
			Game.rig.snap()
	ch_ball.position = CHALLENGE + Vector3(-6, G + 1.5, 0)
	MG.start("Volleyball Challenge", "Run under the yellow ring to bump the ball back! First to %d." % CH_WIN, [["move", "Run"]])
	if TAUNTS.has(int(r[0])):
		Game.say([[str(TAUNTS[int(r[0])][0]), str(TAUNTS[int(r[0])][1])], ["Otto", "*chitter* (Otto bites the ball. For luck.)"]])
	_ch_board()


func _ch_board() -> void:
	if ch.is_empty():
		MG.score("")
		return
	MG.score("Wren & Otto  %d  -  %d  %s" % [ch["sw"], ch["so"], TEAMS[ch["team"]][0]])


## side: -1 = toward Wren's half (x < centre), +1 = toward the rivals.
func _ch_launch(side: int) -> void:
	ch["side"] = side
	ch["from"] = ch_ball.position
	var c := CHALLENGE
	if side < 0:
		ch["recv"] = "otto" if randf() < 0.3 else "wren"
		ch["to"] = c + Vector3(-randf_range(1.5, 7.0), G + 0.4, randf_range(-3.2, 3.2))
		ch_ring.position = Vector3(ch["to"].x, G, ch["to"].z)
		ch_ring.visible = ch["recv"] == "wren"
	else:
		ch["recv"] = "rival"
		ch["to"] = c + Vector3(randf_range(1.5, 7.0), G + 1.2, randf_range(-3.2, 3.2))
		ch_ring.visible = false
	ch["ft"] = 0.0
	ch["dur"] = randf_range(1.2, 1.6) if side < 0 else randf_range(0.9, 1.3)
	ch["hits"] += 1


func _ch_point(wren_side: bool) -> void:
	ch_ring.visible = false
	if wren_side:
		cheer = 1.0
		ch["sw"] += 1
		Sfx.play("target")
		Game.hud.toast(["Coach Honk: POINT, WREN & OTTO!", "Coach Honk: HONK! What a spike!", "Coach Honk: Otto is doing a victory wiggle!"].pick_random(), 1.8)
	else:
		ch["so"] += 1
		Game.hud.toast(["Coach Honk: Point %s!" % TEAMS[ch["team"]][0], "Coach Honk: Oof. Shake it off!"].pick_random(), 1.8)
	ch["hits"] = 0
	ch["pause"] = 1.6
	ch["serve"] = -1 if wren_side else 1
	_ch_board()
	if ch["sw"] >= CH_WIN or ch["so"] >= CH_WIN:
		_ch_end(ch["sw"] >= CH_WIN)


func _ch_end(won: bool) -> void:
	var ri: int = ch["ri"]
	var score := "%d-%d" % [ch["sw"], ch["so"]]
	ch = {}
	ch_ring.visible = false
	_ch_board()
	ch_ball.position = CHALLENGE + Vector3(0, G + 0.35, 6.5)
	if not won:
		await Game.say([["Coach Honk", "%s to them. Good hustle! Have a fishstick and try again. HONK." % score]])
		if await MG.results("Volleyball Challenge", {"score": "%s vs %s" % [score, TEAMS[RIVALS[ri][0]][0]], "won": false}):
			start_challenge(ri)
		return
	var reward := "Gem Shard" if not Game.flag("shard_volley") else Game.cur(20)
	if ri == RIVALS.size() - 1 and not Game.flag("cos_visor"):
		reward += " + Champion's Visor"
	ch_wins += 1
	Music.stinger("item_get")
	await Game.say([["Coach Honk", "WREN AND OTTO WIN, %s! The crowd goes WILD! Otto bit the referee! The referee is ME!" % score]])
	if not Game.flag("shard_volley"):
		await Story.give_shard("volley")
		Story.finish_quest("volley")
	else:
		Game.add_glass(20)
		Game.hud.toast("+20 {cur}", 2.0)
	if ri == RIVALS.size() - 1 and not Game.flag("cos_visor"):
		await Game.say([["Coach Honk", "You beat THE WALRUS WALL?! Nobody beats the Wall! Here, the champion's visor. Wear it with pride. Wash it sometimes."]])
		await Story.give_cosmetic("visor")
	if await MG.results("Volleyball Challenge", {"score": "%s vs %s" % [score, TEAMS[RIVALS[ri][0]][0]], "reward": reward, "won": true}):
		start_challenge(ri)


func _ch_tick(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat or to_local(p.global_position).distance_to(CHALLENGE + Vector3(0, G, 0)) > 18.0:
		Game.hud.toast("Coach Honk: Forfeit! You left the court! HONK!", 2.5)
		ch = {}
		ch_ring.visible = false
		_ch_board()
		return
	if Game.lock_count > 0:
		return
	if ch["pause"] > 0.0:
		ch["pause"] -= delta
		if ch["pause"] <= 0.0:
			var sv: int = ch["serve"]
			ch_ball.position = CHALLENGE + Vector3(6.0 * sv, G + 1.5, 0)
			_ch_launch(-sv)
		return
	ch["ft"] += delta / float(ch["dur"])
	var f := clampf(ch["ft"], 0.0, 1.0)
	var bp: Vector3 = (ch["from"] as Vector3).lerp(ch["to"], f)
	bp.y += sin(f * PI) * 5.0
	ch_ball.position = bp
	# Otto and the rivals run to the ball
	var tgt: Vector3 = ch["to"]
	if ch["recv"] == "otto":
		otto.position.x = move_toward(otto.position.x, tgt.x, delta * 7.0)
		otto.position.z = move_toward(otto.position.z, tgt.z, delta * 7.0)
	elif ch["recv"] == "rival" and not ch_rivals.is_empty():
		var best: Node3D = ch_rivals[0]
		for m in ch_rivals:
			if m.position.distance_to(tgt) < best.position.distance_to(tgt):
				best = m
		best.position.x = move_toward(best.position.x, tgt.x, delta * 6.0)
		best.position.z = move_toward(best.position.z, tgt.z, delta * 6.0)
	if f < 1.0:
		return
	match str(ch["recv"]):
		"wren":
			var lp: Vector3 = to_local(p.global_position)
			if Vector2(lp.x - tgt.x, lp.z - tgt.z).length() < 2.4:
				Sfx.play("blip")
				if Game.hud and ch["hits"] < 3:
					Game.hud.toast("BUMP!", 0.8)
				_ch_launch(1)
			else:
				_ch_point(false)
		"otto":
			if randf() < 0.85:
				_ch_launch(1)
			else:
				Game.hud.toast("Otto dove... and missed. Otto is lying face down in the sand.", 2.0)
				_ch_point(false)
		_:
			var sk: float = ch_skill_override if ch_skill_override >= 0.0 else float(ch["skill"]) - ch["hits"] * 0.03
			if randf() < sk:
				_ch_launch(-1)
			else:
				_ch_point(true)
