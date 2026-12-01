extends Node3D
## The Spike Sands Pickleball Open: an annex on the east side of Spike Sands
## with three small courts (low nets, paddles), animal doubles pairs rotating
## between courts (winners stay on), spectators who cheer, and Pickle Pete the
## goat referee. Talk to Pete to challenge a pair (singles, first to 5): run
## under the green ring to dink the ball back. First win = 40 sea glass + quest
## "pickle". Built by volleyball_island.gd; ticks only while the camera is near.

const Toon = preload("res://scripts/toon.gd")
const Story = preload("res://scripts/story.gd")
const JoinPlay = preload("res://scripts/side_joinplay.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame start / score / results cards
## Tuning for joining live matches (side_joinplay.gd)
var join := {"half": HALF, "width": WIDTH, "arc": 1.8, "catch": 2.0, "kind": "pickle", "ring": Color("9ff06a")}

const G := 2.0
const C := Vector3(104, 0, -8)         # annex centre (local to Spike Sands)
const AR := 38.0
const COURTS := [Vector3(98, 0, -32), Vector3(98, 0, -16), Vector3(98, 0, 0)]
const CHALLENGE := Vector3(100, 0, 16)
const HALF := 5.5                      # half court length (x)
const WIDTH := 5.0                     # court width (z)
const WIN := 7
const CH_WIN := 5
## [pair name, team colour, animal A, animal B]
const TEAMS := [
	["The Dink Ducks", Color("ffd23f"), "toucan", "toucan"],
	["Paddle Pigs", Color("ff9ec4"), "pig", "pig"],
	["Kitchen Crabs", Color("e0453a"), "crab", "crab"],
	["Lob Goats", Color("e8c84a"), "goat", "goat"],
	["Smash Seals", Color("3f6fd9"), "seal", "seal"],
	["Turtle Power", Color("4fb848"), "turtle", "turtle"],
	["Frog Fry", Color("6fcf4a"), "frog", "otter"],
	["Hippo-Critics", Color("b07ad9"), "hippo", "penguin"],
]

var isle
var courts: Array = []
var queue: Array = []
var wins := {}
var crowd: Array = []
var pete: Node3D
var t := 0.0
var cheer := 0.0
var matches_done := 0                  # tests
var points := 0                        # tests
# --- challenge (Wren singles vs one animal)
var ch := {}
var ch_ball: Node3D
var ch_ring: Node3D
var ch_rival: Node3D
var ch_skill_override := -1.0
var ch_wins := 0


func build(island) -> void:
	isle = island
	Toon.land(self, AR + 8.0, AR, -5.0, 1.0, isle.SAND, C.x, C.z, 24)
	Toon.land(self, AR - 3.0, AR - 6.0, 1.0, G, isle.SAND.lightened(0.1), C.x, C.z, 24)
	Toon.sign_label(self, "PICKLEBALL OPEN", C + Vector3(-10, G + 8.0, -2), 110, Color("9ff06a"))
	for i in TEAMS.size():
		queue.append(i)
		wins[i] = 0
	for ci in COURTS.size():
		_court(ci, COURTS[ci])
	_challenge_court()
	# Pickle Pete, the goat referee, on a little high chair
	Toon.box(self, Vector3(1.4, 1.6, 1.4), Color("fbf6ea"), C + Vector3(-14, G + 0.8, 16))
	pete = isle._animal(self, "goat", Color(0, 0, 0, 0), C + Vector3(-14, G + 1.6, 16), {"visor": Color("9ff06a")})
	isle.near_tag(Toon.sign_label(pete, "Pickle Pete", Vector3(0, 2.2, 0), 44, Color("9ff06a")))
	var sp = load("res://scripts/side_content.gd").Spot.new()
	sp.prompt = "Talk: Pickle Pete"
	sp.on_use = talk_pete
	sp.interact_radius = 3.0
	sp.position = C + Vector3(-14, G, 18)
	sp.name = "PeteSpot"
	add_child(sp)
	for k in 6:
		var a := k * TAU / 6.0 + 0.5
		Toon.palm(self, C + Vector3(cos(a), 0, sin(a)) * (AR - 6.0) + Vector3(0, G, 0), randf_range(5.0, 7.0))


func _court(ci: int, c: Vector3) -> void:
	Toon.box(self, Vector3(HALF * 2.0, 0.05, WIDTH * 2.0), Color("5aa0d8"), c + Vector3(0, G + 0.03, 0), Vector3.ZERO, false)
	Toon.box(self, Vector3(2.8, 0.06, WIDTH * 2.0), Color("7fc0e8"), c + Vector3(0, G + 0.04, 0), Vector3.ZERO, false)   # the kitchen
	for z in [-WIDTH, WIDTH]:
		Toon.box(self, Vector3(HALF * 2.0, 0.07, 0.12), Color("fbf6ea"), c + Vector3(0, G + 0.05, z), Vector3.ZERO, false)
	Toon.box(self, Vector3(0.05, 0.5, WIDTH * 2.0 + 0.6), Color("2b2f45"), c + Vector3(0, G + 0.65, 0), Vector3.ZERO, false)   # low net
	for z in [-WIDTH - 0.3, WIDTH + 0.3]:
		Toon.cyl(self, 0.05, 0.05, 0.95, Color("2b2f45"), c + Vector3(0, G + 0.47, z))
	var board: Label3D = isle.scoreboard(self, c + Vector3(0, G, -WIDTH - 1.2), 6.4)
	# a few spectators on the far side
	var kinds := ["pig", "goat", "otter", "frog", "penguin"]
	for i in 4:
		var f: Node3D = isle._animal(self, kinds[(i + ci) % kinds.size()], Color("9ff06a"), c + Vector3(-4.5 + i * 3.0, G, -WIDTH - 2.4))
		f.set_meta("y0", G)
		crowd.append(f)
	var ball := Toon.ball(self, 0.16, Color("d8f04a"), c + Vector3(0, G + 1.0, 0))
	var d := {"c": c, "board": board, "ball": ball, "players": [], "a": -1, "b": -1, "sa": 0, "sb": 0,
		"from": Vector3.ZERO, "to": Vector3.ZERO, "ft": 0.0, "dur": 0.8, "hits": 0, "side": 1, "pause": 1.0 + ci * 0.4}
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
			var p: Node3D = isle._animal(self, tm[2 + k], tm[1], c + Vector3(sx * (2.2 + k * 1.8), G, -2.0 + k * 4.0), {"paddle": (tm[1] as Color).darkened(0.25)})
			p.rotation.y = PI * 0.5 * -sx
			p.scale = Vector3.ONE * 0.8
			d["players"].append(p)
	_board(d)
	d["pause"] = 1.2
	JoinPlay.on_new_match(self, d)


func _join_animal(kind: String, team: Color, pos: Vector3) -> Node3D:
	var a: Node3D = isle._animal(self, kind, team, pos, {"paddle": team.darkened(0.25)})
	a.scale = Vector3.ONE * 0.8
	return a


func _board(d: Dictionary) -> void:
	isle.board_text(d["board"], TEAMS[d["a"]][0], d["sa"], TEAMS[d["b"]][0], d["sb"])


func _launch(d: Dictionary) -> void:
	var c: Vector3 = d["c"]
	if Sfx.has_method("pickleball_pok") and isle._near() and is_inside_tree():
		Sfx.pickleball_pok(to_global(d["ball"].position))
	d["side"] = -d["side"]
	var sx: float = d["side"]
	d["from"] = d["ball"].position
	d["to"] = c + Vector3(sx * randf_range(1.0, HALF - 0.5), G + 0.6, randf_range(-WIDTH + 1.0, WIDTH - 1.0))
	d["ft"] = 0.0
	d["dur"] = randf_range(0.6, 1.0)
	d["hits"] += 1


## A rally ends: point to side A or B. Winners stay on, losers rotate out.
func score(d: Dictionary, side_a: bool) -> void:
	points += 1
	cheer = 1.0
	if isle._here() and is_inside_tree():
		var wp := to_global(d["c"])
		if Sfx.has_method("pickleball_pok"):
			Sfx.pickleball_pok(to_global(d["ball"].position), true)
		if Sfx.has_method("applause") and randf() < 0.5:
			Sfx.applause(wp)
	if side_a:
		d["sa"] += 1
	else:
		d["sb"] += 1
	_board(d)
	d["hits"] = 0
	d["pause"] = 1.2
	if d["sa"] >= WIN or d["sb"] >= WIN:
		matches_done += 1
		if JoinPlay.match_end(self, d):
			return
		var winner: int = d["a"] if d["sa"] > d["sb"] else d["b"]
		var loser: int = d["b"] if winner == d["a"] else d["a"]
		wins[winner] += 1
		queue.append(loser)
		d["a"] = winner
		if isle._here() and ch.is_empty():
			Game.hud.toast("Pickle Pete: %s win! %s, next pair up!" % [TEAMS[winner][0], TEAMS[loser][0]], 2.5)
			if Sfx.has_method("score_call") and is_inside_tree():
				Sfx.score_call("Pickle Pete", to_global(d["c"]))
		_new_match(d)


func _process(delta: float) -> void:
	t += delta
	cheer = maxf(0.0, cheer - delta * 0.7)
	if not ch.is_empty():
		_ch_tick(delta)
	if not isle._near():
		return   # far away: no animation at all
	for i in crowd.size():
		crowd[i].position.y = float(crowd[i].get_meta("y0", G)) + maxf(0.0, sin(t * (3.0 + cheer * 5.0) - i * 0.8)) * (0.25 + cheer * 0.6)
	for d in courts:
		tick_court(d, delta)


func tick_court(d: Dictionary, delta: float) -> void:
	if d.get("wren", false):
		JoinPlay.tick(self, d, delta)   # Wren is playing on this court
		return
	if d["pause"] > 0.0:
		d["pause"] -= delta
		if d["pause"] <= 0.0:
			d["ball"].position = d["c"] + Vector3(-float(d["side"]) * 4.0, G + 1.0, 0)
			_launch(d)
		return
	d["ft"] += delta / float(d["dur"])
	var f := clampf(d["ft"], 0.0, 1.0)
	var p: Vector3 = (d["from"] as Vector3).lerp(d["to"], f)
	p.y += sin(f * PI) * 1.6
	d["ball"].position = p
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
		best.position.x = move_toward(best.position.x, tgt.x, delta * 5.0)
		best.position.z = move_toward(best.position.z, tgt.z, delta * 5.0)
	if f >= 1.0:
		if randf() < 0.1 + d["hits"] * 0.05:
			score(d, d["side"] > 0)
		else:
			_launch(d)


# ------------------------------------------------------------------ Pete + challenge

func talk_pete() -> void:
	if not ch.is_empty():
		Game.say([["Pickle Pete", "Stay out of the kitchen! ...Unless the ball's in it. Then GO."]])
		return
	if not Game.flag("sq_pickle"):
		await Game.say([
			["Pickle Pete", "Baa-lcome to the Pickleball Open! It's like tennis, but smaller, louder and with more goats."],
			["Pickle Pete", "Want to play? Singles on the challenge court. Beat a pair's captain to 5 and I'll pay you in {cur}."],
		])
		Story.start_quest("pickle")
	var opts: Array = []
	for i in 3:
		opts.append("%s (%s)" % [TEAMS[[1, 3, 4][i]][0], ["easy", "tricky", "tough"][i]])
	opts.append("How's the tournament?")
	opts.append("Maybe later")
	var r: int = await Game.ask("Pickle Pete", Story.react_or("pete", "Pick your rival!"), opts)
	if r >= 0 and r < 3:
		if JoinPlay.is_busy():
			Game.say([["Pickle Pete", "You're already signed up on a court! One game at a time."]])
			return
		start_challenge([1, 3, 4][r], [0.5, 0.62, 0.75][r])
		return
	if r == 3:
		var lines: Array = []
		for d in courts:
			lines.append("%s %d-%d %s" % [TEAMS[d["a"]][0], d["sa"], d["sb"], TEAMS[d["b"]][0]])
		Game.say([["Pickle Pete", "Right now: " + " | ".join(lines)]])


func _challenge_court() -> void:
	var c := CHALLENGE
	Toon.box(self, Vector3(HALF * 2.0, 0.05, WIDTH * 2.0), Color("4fb848"), c + Vector3(0, G + 0.03, 0), Vector3.ZERO, false)
	Toon.box(self, Vector3(0.05, 0.5, WIDTH * 2.0 + 0.6), Color("2b2f45"), c + Vector3(0, G + 0.65, 0), Vector3.ZERO, false)
	Toon.sign_label(self, "CHALLENGE COURT", c + Vector3(0, G + 3.2, -WIDTH - 1.4), 72, Color("9ff06a"))
	ch_ball = Toon.ball(self, 0.16, Color("d8f04a"), c + Vector3(0, G + 0.2, WIDTH + 1.0))
	ch_ring = Node3D.new()
	add_child(ch_ring)
	var rm := Toon.add_mesh(ch_ring, Toon.torus_mesh(0.7, 0.95), Color("9ff06a"), Vector3(0, 0.06, 0), Vector3.ZERO, false)
	rm.material_override = Toon.mat(Color("9ff06a"), false, 1.2)
	ch_ring.visible = false


func start_challenge(team: int, skill: float) -> void:
	if is_instance_valid(ch_rival):
		ch_rival.queue_free()
	var tm: Array = TEAMS[team]
	ch_rival = isle._animal(self, tm[2], tm[1], CHALLENGE + Vector3(3.0, G, 0), {"paddle": (tm[1] as Color).darkened(0.25), "sweatband": Color.WHITE})
	ch_rival.rotation.y = -PI * 0.5
	ch = {"team": team, "skill": skill, "sw": 0, "so": 0, "from": Vector3.ZERO, "to": Vector3.ZERO, "ft": 0.0, "dur": 1.0, "hits": 0, "pause": 1.6, "recv": "", "serve": 1}
	var p = Game.player
	if p and is_instance_valid(p) and not p.in_boat:
		p.global_position = to_global(CHALLENGE + Vector3(-3.0, G + 0.3, 0))
		p.velocity = Vector3.ZERO
	ch_ball.position = CHALLENGE + Vector3(4.0, G + 1.0, 0)
	MG.start("Pickleball Challenge", "Run under the green ring to dink it back! First to %d." % CH_WIN, [["move", "Run"]])
	_ch_board()


func _ch_board() -> void:
	MG.score("" if ch.is_empty() else "Wren  %d  -  %d  %s" % [ch["sw"], ch["so"], TEAMS[ch["team"]][0]])


func _ch_launch(side: int) -> void:
	ch["from"] = ch_ball.position
	var c := CHALLENGE
	if side < 0:
		ch["recv"] = "wren"
		ch["to"] = c + Vector3(-randf_range(1.0, HALF - 0.5), G + 0.3, randf_range(-WIDTH + 1.0, WIDTH - 1.0))
		ch_ring.position = Vector3(ch["to"].x, G, ch["to"].z)
		ch_ring.visible = true
	else:
		ch["recv"] = "rival"
		ch["to"] = c + Vector3(randf_range(1.0, HALF - 0.5), G + 0.6, randf_range(-WIDTH + 1.0, WIDTH - 1.0))
		ch_ring.visible = false
	ch["ft"] = 0.0
	ch["dur"] = randf_range(1.1, 1.4) if side < 0 else randf_range(0.7, 1.0)
	ch["hits"] += 1


func _ch_point(wren: bool) -> void:
	ch_ring.visible = false
	cheer = 1.0
	if wren:
		ch["sw"] += 1
	else:
		ch["so"] += 1
	ch["hits"] = 0
	ch["pause"] = 1.3
	ch["serve"] = -1 if wren else 1
	_ch_board()
	if ch["sw"] >= CH_WIN or ch["so"] >= CH_WIN:
		_ch_end(ch["sw"] >= CH_WIN)


func _ch_end(won: bool) -> void:
	var score_txt := "%d-%d" % [ch["sw"], ch["so"]]
	var team: int = ch["team"]
	var skill: float = ch["skill"]
	var vs := "%s vs %s" % [score_txt, TEAMS[team][0]]
	ch = {}
	ch_ring.visible = false
	_ch_board()
	if not won:
		await Game.say([["Pickle Pete", "%s. Close one! Shake paws and try again." % score_txt]])
		if await MG.results("Pickleball Challenge", {"score": vs, "won": false}):
			start_challenge(team, skill)
		return
	var reward := Game.cur(40) + " + Gem Shard" if not Game.flag("sq_pickle_done") else Game.cur(10)
	ch_wins += 1
	Music.stinger("item_get")
	if not Game.flag("sq_pickle_done"):
		Game.add_glass(40)
		await Game.say([["Pickle Pete", "%s! A natural! Here's 40 {cur}, and this shiny thing I found in the net. Don't spend it all on coconuts." % score_txt]])
		Story.finish_quest("pickle")
		await Story.give_shard("pickle")
	else:
		Game.add_glass(10)
		await Game.say([["Pickle Pete", "%s! Again! Ten {cur}, champ." % score_txt]])
	if await MG.results("Pickleball Challenge", {"score": vs, "reward": reward, "won": true}):
		start_challenge(team, skill)


func _ch_tick(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat or to_local(p.global_position).distance_to(CHALLENGE + Vector3(0, G, 0)) > 14.0:
		Game.hud.toast("Pickle Pete: You left the court! Match off!", 2.5)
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
			ch_ball.position = CHALLENGE + Vector3(4.0 * sv, G + 1.0, 0)
			_ch_launch(-sv)
		return
	ch["ft"] += delta / float(ch["dur"])
	var f := clampf(ch["ft"], 0.0, 1.0)
	var bp: Vector3 = (ch["from"] as Vector3).lerp(ch["to"], f)
	bp.y += sin(f * PI) * 1.8
	ch_ball.position = bp
	var tgt: Vector3 = ch["to"]
	if ch["recv"] == "rival" and is_instance_valid(ch_rival):
		ch_rival.position.x = move_toward(ch_rival.position.x, tgt.x, delta * 6.0)
		ch_rival.position.z = move_toward(ch_rival.position.z, tgt.z, delta * 6.0)
	if f < 1.0:
		return
	if ch["recv"] == "wren":
		var lp: Vector3 = to_local(p.global_position)
		if Vector2(lp.x - tgt.x, lp.z - tgt.z).length() < 2.0:
			if Sfx.has_method("pickleball_pok"):
				Sfx.pickleball_pok(p.global_position + Vector3(0, 1, 0))
			else:
				Sfx.play("blip")
			_ch_launch(1)
		else:
			_ch_point(false)
	else:
		var sk: float = ch_skill_override if ch_skill_override >= 0.0 else float(ch["skill"]) - ch["hits"] * 0.03
		if randf() < sk:
			_ch_launch(-1)
		else:
			_ch_point(true)
