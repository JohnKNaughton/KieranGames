extends Node3D
## "BRAIN SPROUTS!" - the veggie trivia contest on Veggie Survival Island
## (south lowlands, between the Root village and the beach). Built by
## veggie_island.gd: trivia = TriviaScript.new(); add_child(trivia); trivia.build(self).
##
## A little game-show stage: three podiums (Root Tribe team "The Square Roots",
## a GUEST podium for Wren, Pod Tribe team "The Pod-casters"), Quizmaster
## Portobello (a mushroom: mushrooms don't pick tribes), a gong, a scoreboard
## and benches of cheering fans from both tribes.
##   - Ambient: the two AI teams play rounds on their own (question on the
##     board, a buzz, a guess, cheers or groans, score). First to 5.
##   - Talk to Portobello to JOIN: Wren takes the guest podium and answers
##     multiple-choice questions (Game.ask). First to 3 wins.
##   - First win: a Gem Shard (shard_trivia) + side quest "Brain Sprouts".
##     Later wins: sea glass.
## Flags: sq_trivia / sq_trivia_done, shard_trivia, trivia_wins (int in Game.flags).
## Test hooks: ai_buzz_override (-1 = normal, 0 = AI never buzzes first),
## on_question (Callable(correct_idx) called right before each Game.ask).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Story = preload("res://scripts/story.gd")
const Q = preload("res://scripts/trivia_questions.gd")

const SPOT := Vector2(-32.0, 58.0)     # island-local stage centre (a flattened pad)
const PAD_R := 11.0
const HOST := "Quizmaster Portobello"
const AI_WIN := 5
const WREN_WIN := 3
const MAX_Q := 9
const TEAMS := {
	"root": {"name": "The Square Roots", "short": "ROOTS", "col": Color("f2862a")},
	"pod": {"name": "The Pod-casters", "short": "PODS", "col": Color("c0304a")},
}

var isle
var stage: Node3D
var host
var members := {"root": [], "pod": []}
var fans := {"root": [], "pod": [], "leafy": []}
var lights := {}            # team id -> buzzer bulb MeshInstance3D
var gong: Node3D
var board_title: Label3D
var board_q: Label3D
var board_score: Label3D
var guest_sign: Label3D
var deck: Array = []
var score := {"root": 0, "pod": 0, "wren": 0}
var round_n := 0
var ai_rounds := 0          # AI rounds finished (tests)
var phase := "idle"         # idle | ask | buzz | result | win
var phase_t := 2.0
var cur: Array = []         # [question, answer, wrong...]
var buzz_team := ""
var wren_playing := false
var wren_wins := 0
var ai_buzz_override := -1.0
var on_question: Callable
var t := 0.0
var top_y := 0.0


# ================================================================ build

func build(v) -> void:
	isle = v
	name = "TriviaShow"
	var h: float = isle.height(SPOT.x, SPOT.y)
	top_y = h + 0.6
	stage = Node3D.new()
	stage.name = "Stage"
	stage.position = Vector3(SPOT.x, h, SPOT.y)
	stage.rotation.y = PI          # stage-local +Z (the audience side) faces the island's north
	add_child(stage)
	_stage_bits()
	_cast()
	GM.bake(stage)
	_live_bits()
	_shuffle_deck()
	_update_board()


## Stage-local -> island-local.
func _w(p: Vector3) -> Vector3:
	return stage.transform * p


func _solid_box(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	stage.add_child(sb)


func _stage_bits() -> void:
	var wood := Color("a8743f")
	var plank := Color("c99a5e")
	# the stage platform + a step at the front
	Toon.box(stage, Vector3(13.0, 0.6, 6.5), wood, Vector3(0, 0.3, -1.0))
	Toon.box(stage, Vector3(13.2, 0.08, 6.7), plank, Vector3(0, 0.62, -1.0), Vector3.ZERO, false)
	Toon.box(stage, Vector3(4.0, 0.3, 1.0), wood.darkened(0.1), Vector3(0, 0.15, 2.7))
	_solid_box(Vector3(0, 0.3, -1.0), Vector3(13.0, 0.6, 6.5))
	_solid_box(Vector3(0, 0.15, 2.7), Vector3(4.0, 0.3, 1.0))
	# bunting over the back
	for k in 12:
		var x := -6.0 + k * 1.1
		var c: Color = [Color("f2862a"), Color("ffd23f"), Color("c0304a"), Color("6cc04a")][k % 4]
		Toon.box(stage, Vector3(0.5, 0.5, 0.05), c, Vector3(x, 5.6 - 0.25 * sin(k * 0.52), -4.1), Vector3(0, 0, 45), false)
	for sx in [-1.0, 1.0]:
		Toon.cyl(stage, 0.16, 0.2, 6.0, wood.darkened(0.25), Vector3(6.4 * sx, 3.0, -4.2))
	# scoreboard (behind the podiums)
	Toon.box(stage, Vector3(8.0, 3.2, 0.3), Color("2b2f45"), Vector3(0, 3.9, -4.0))
	Toon.box(stage, Vector3(8.3, 0.25, 0.4), Color("ffd23f"), Vector3(0, 5.55, -4.0), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		Toon.cyl(stage, 0.12, 0.12, 2.4, wood.darkened(0.3), Vector3(3.5 * sx, 1.6, -4.05))
	_solid_box(Vector3(0, 3.0, -4.0), Vector3(8.0, 5.0, 0.4))
	board_title = _board_label("BRAIN SPROUTS!", Vector3(0, 5.0, -3.82), 110, Color("ffd23f"))
	board_score = _board_label("", Vector3(0, 4.2, -3.82), 72, Color.WHITE)
	board_q = _board_label("", Vector3(0, 3.1, -3.82), 48, Color("bfe8ff"))
	board_q.width = 1250.0
	board_q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# podiums: Roots left, guest middle, Pods right (seen from the audience)
	for e in [["root", -4.0], ["wren", 0.0], ["pod", 4.0]]:
		var id: String = e[0]
		var x: float = e[1]
		var col: Color = TEAMS[id]["col"] if TEAMS.has(id) else Color("3f6fd9")
		Toon.box(stage, Vector3(2.6, 0.5, 1.0), col, Vector3(x, 0.85, 0.0))
		Toon.box(stage, Vector3(2.8, 0.14, 1.2), Color("fff2d0"), Vector3(x, 1.15, 0.0), Vector3.ZERO, false)
		_solid_box(Vector3(x, 0.85, 0.0), Vector3(2.6, 0.5, 1.0))
		var nm: String = TEAMS[id]["name"] if TEAMS.has(id) else "GUEST"
		var lb := Label3D.new()
		lb.text = nm
		lb.font_size = 32
		lb.outline_size = 10
		lb.pixel_size = 0.006
		lb.position = Vector3(x, 0.85, 0.52)
		stage.add_child(lb)
		if id == "wren":
			guest_sign = lb
	# host lectern (stage left)
	Toon.box(stage, Vector3(1.0, 1.4, 0.8), Color("6a3aa8"), Vector3(-6.3, 1.3, 0.6))
	_solid_box(Vector3(-6.3, 1.3, 0.6), Vector3(1.0, 1.4, 0.8))
	# audience benches (two tribes, an aisle down the middle)
	for row in 2:
		for sx in [-1.0, 1.0]:
			var p := Vector3(4.2 * sx, 0.25, 5.5 + row * 2.2)
			Toon.box(stage, Vector3(4.6, 0.18, 0.7), wood, p + Vector3(0, 0.25, 0))
			for k in [-1.8, 1.8]:
				Toon.box(stage, Vector3(0.2, 0.5, 0.6), wood.darkened(0.2), p + Vector3(k, 0.0, 0), Vector3.ZERO, false)
	# welcome sign by the aisle
	var sg := preload("res://scripts/props.gd").signpost(isle, _w(Vector3(1.8, 0, 11.0)), "Brain Sprouts Sign", ["BRAIN SPROUTS! The island's only quiz show. Tonight: ROOTS vs PODS!", "(Underneath, smaller:) \"Guests welcome. Talk to the Quizmaster. No eating the contestants.\""], 0)
	sg.position.y = isle.height(sg.position.x, sg.position.z)


## Moving parts (buzzer bulbs, the gong): added after the stage is baked.
func _live_bits() -> void:
	var wood := Color("a8743f")
	for e in [["root", -4.0], ["wren", 0.0], ["pod", 4.0]]:
		var bulb := Toon.ball(stage, 0.2, Color("ffe04a"), Vector3(e[1], 1.35, 0.15), Vector3.ONE, false)
		bulb.material_override = Toon.mat(Color("6a5a3a"), false)
		lights[e[0]] = bulb
	# the gong (stage right, audience view)
	Toon.cyl(stage, 0.08, 0.08, 3.2, wood.darkened(0.2), Vector3(6.6 - 1.0, 2.2, -0.6))
	Toon.cyl(stage, 0.08, 0.08, 3.2, wood.darkened(0.2), Vector3(6.6 + 1.0, 2.2, -0.6))
	Toon.cyl(stage, 0.08, 0.08, 2.2, wood.darkened(0.2), Vector3(6.6, 3.7, -0.6), Vector3(0, 0, 90))
	gong = Node3D.new()
	gong.name = "Gong"
	gong.position = Vector3(6.6, 3.6, -0.6)
	stage.add_child(gong)
	var disc := Toon.cyl(gong, 0.85, 0.85, 0.1, Color("e8b040"), Vector3(0, -1.05, 0), Vector3(90, 0, 0))
	disc.material_override = Toon.mat(Color("e8b040"), true, 0.3)
	Toon.cyl(gong, 0.3, 0.3, 0.12, Color("c8902a"), Vector3(0, -1.05, 0.06), Vector3(90, 0, 0), false)


func _board_label(text: String, pos: Vector3, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 12
	l.modulate = col
	l.outline_modulate = Color(0.1, 0.07, 0.13)
	l.pixel_size = 0.006
	l.position = pos
	stage.add_child(l)
	return l


func _cast() -> void:
	# stage-local yaw 0 = facing the audience (+Z); folk yaw is island-local
	var face_aud := PI
	host = isle._spawn("mushroom", HOST, "stand", _w(Vector3(-6.3, 0, 1.5)), {"acc": "tophat", "acc_col": Color("6a3aa8"), "tint": Color("c98a5a"), "yaw": face_aud - PI * 0.35, "mood": "grin"})
	host.fixed_y = top_y
	host.on_talk = _talk_host
	host.important = not Game.flag("sq_trivia")
	var R := [["carrot", "Professor Parsnip", "monocle"], ["potato", "Mash Hamilton", "headband"]]
	var P := [["pea", "Peabody", "headband"], ["pepper", "Capsi Kum", ""]]
	for i in 2:
		var r: Array = R[i]
		var m = isle._spawn(r[0], r[1], "stand", _w(Vector3(-4.6 + i * 1.2, 0, -0.9)), {"acc": r[2], "acc_col": TEAMS["root"]["col"], "yaw": face_aud, "mood": "grin", "lines": _member_lines(r[1])})
		m.fixed_y = top_y
		members["root"].append(m)
		var p: Array = P[i]
		var m2 = isle._spawn(p[0], p[1], "stand", _w(Vector3(3.4 + i * 1.2, 0, -0.9)), {"acc": p[2], "acc_col": TEAMS["pod"]["col"], "yaw": face_aud, "mood": "grin", "lines": _member_lines(p[1])})
		m2.fixed_y = top_y
		members["pod"].append(m2)
	# fans: Roots on the left benches, Pods on the right, a few Leafies standing at the back
	var fr := [["potato", "Hash"], ["radish", "Rosie Radish"], ["onion", "Chive"], ["carrot", "Little Nantes"]]
	var fp := [["tomato", "Roma"], ["eggplant", "Aubie"], ["pea", "Chickpea"], ["pepper", "Habanera"]]
	for i in 4:
		var row := i / 2
		var x := -5.6 + (i % 2) * 2.6
		var f = isle._spawn(fr[i][0], fr[i][1], "stand", _w(Vector3(x, 0, 5.5 + row * 2.2 - 0.05)), {"yaw": 0.0, "scale": 0.85, "lines": _fan_lines("root")})
		f.fixed_y = isle.height(f.position.x, f.position.z) + 0.45
		fans["root"].append(f)
		var f2 = isle._spawn(fp[i][0], fp[i][1], "stand", _w(Vector3(-x, 0, 5.5 + row * 2.2 - 0.05)), {"yaw": 0.0, "scale": 0.85, "lines": _fan_lines("pod")})
		f2.fixed_y = isle.height(f2.position.x, f2.position.z) + 0.45
		fans["pod"].append(f2)
	for e in [["broccoli", "Brussels", -1.5], ["cucumber", "Zuke", 1.5]]:
		var lf = isle._spawn(e[0], e[1], "stand", _w(Vector3(e[2], 0, 10.0)), {"yaw": 0.0, "lines": _fan_lines("leafy")})
		fans["leafy"].append(lf)


func _member_lines(who: String) -> Array:
	match who:
		"Professor Parsnip":
			return ["I'm the brains of the Square Roots. I know EVERYTHING underground. Above ground I'm guessing.", "A parsnip is a carrot that went to university. Look it up. Don't, actually. Trust me."]
		"Mash Hamilton":
			return ["I'm the muscle. In a quiz. I hit the buzzer REALLY hard.", "Professor Parsnip says I'm 'enthusiastic'. I think that's a compliment. I've decided it is."]
		"Peabody":
			return ["Pod-casters, ready! I listen to everything. I'm a PEA. I'm basically all ears. No wait, that's corn.", "We practise every night. Mostly we practise high-fives."]
	return ["Spicy answers only! Some of them are even right.", "If I get one wrong I just say it louder. Works about half the time."]


func _fan_lines(tribe: String) -> Array:
	match tribe:
		"root":
			return ["GO ROOTS! Dig deep! Dig DEEPER! ...Not literally, Mash, sit down.", "I painted my face orange. I'm a carrot. It was already orange. I painted it MORE orange."]
		"pod":
			return ["POD-CASTERS! POD-CASTERS! I've lost my voice. I'll find another.", "Our team rolls downhill and so does our score sometimes. We LOVE them anyway."]
	return ["We Leafies are neutral. We're just here for the drama. And the view. It's a terrible view.", "I'm cheering for whoever is losing. It keeps things exciting."]


# ================================================================ helpers

func _shuffle_deck() -> void:
	deck = []
	for i in Q.QUESTIONS.size():
		deck.append(i)
	deck.shuffle()


func _next_q() -> Array:
	if deck.is_empty():
		_shuffle_deck()
	return Q.QUESTIONS[deck.pop_back()]


## [options (shuffled), index of the right one]
static func shuffled(q: Array) -> Array:
	var opts: Array = q.slice(1)
	var right: String = q[1]
	opts.shuffle()
	return [opts, opts.find(right)]


func _team_scored(id: String) -> void:
	score[id] = int(score[id]) + 1
	_update_board()
	if TEAMS.has(id):
		for m in members[id]:
			m.cheer()
		for f in fans[id]:
			f.cheer()
			if randf() < 0.5:
				f.shout(["YAAAY!", "WOO!", "GO GO GO!", "THAT'S OUR TEAM!"].pick_random())
	Sfx.play_at("quiz_right", isle.to_global(_w(Vector3(0, 4, -4))), 0.0, 0.0)
	Sfx.applause(isle.to_global(_w(Vector3(0, 1, 6))), -6.0)


func _groan(id: String) -> void:
	if TEAMS.has(id):
		for f in fans[id]:
			if randf() < 0.6:
				f.shout(["Ohhh...", "NOOO!", "*sniff*", "So close!"].pick_random())
	Sfx.play_at("quiz_wrong", isle.to_global(_w(Vector3(0, 4, -4))), 0.03, -4.0)


func _buzz(id: String) -> void:
	if lights.has(id):
		var b: MeshInstance3D = lights[id]
		b.material_override = Toon.mat(Color("ffe04a"), false, 2.6)
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector3.ONE * 1.6, 0.08)
		tw.tween_property(b, "scale", Vector3.ONE, 0.15)
	Sfx.play_at("quiz_buzz", isle.to_global(_w(Vector3(0, 2, 0))), 0.04, -2.0)


func _lights_off() -> void:
	for id in lights:
		(lights[id] as MeshInstance3D).material_override = Toon.mat(Color("6a5a3a"), false)


func _bang_gong() -> void:
	var tw := create_tween()
	tw.tween_property(gong, "rotation:x", 0.25, 0.08)
	tw.tween_property(gong, "rotation:x", -0.15, 0.25)
	tw.tween_property(gong, "rotation:x", 0.0, 0.4)
	Sfx.play_at("gong", isle.to_global(_w(gong.position)), 0.03, 0.0)


func _update_board() -> void:
	if board_score == null:
		return
	if wren_playing:
		board_score.text = "ROOTS %d    WREN %d    PODS %d" % [score["root"], score["wren"], score["pod"]]
	else:
		board_score.text = "ROOTS %d      PODS %d" % [score["root"], score["pod"]]
	if guest_sign:
		guest_sign.text = "WREN" if wren_playing else "GUEST"


func _reset_scores() -> void:
	score = {"root": 0, "pod": 0, "wren": 0}
	round_n = 0
	_lights_off()
	_update_board()


# ================================================================ ambient AI rounds

func _process(delta: float) -> void:
	t += delta
	if wren_playing:
		return
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var lp: Vector3 = isle.to_local(p.global_position)
	if Vector2(lp.x - SPOT.x, lp.z - SPOT.y).length() > 70.0:
		return
	phase_t -= delta
	if phase_t > 0.0:
		return
	match phase:
		"idle", "win":
			if phase == "win":
				_reset_scores()
			_ai_ask()
		"ask":
			_ai_buzz()
		"buzz":
			_ai_result(randf() < 0.6)


func _ai_ask() -> void:
	cur = _next_q()
	round_n += 1
	_lights_off()
	board_q.text = "Q%d: %s" % [round_n, cur[0]]
	host.shout(["Question %d!" % round_n, "Fingers on buzzers!", "Here's a toughie!", "Ooh, I like this one!"].pick_random(), 2.2)
	phase = "ask"
	phase_t = 3.5


func _ai_buzz() -> void:
	buzz_team = ["root", "pod"].pick_random()
	_buzz(buzz_team)
	var m = members[buzz_team].pick_random()
	m.shout("BZZT!", 1.0)
	phase = "buzz"
	phase_t = 1.6


func _ai_result(right: bool) -> void:
	var m = members[buzz_team][0]
	var guess: String = cur[1] if right else cur[randi_range(2, cur.size() - 1)]
	m.shout(guess + "?", 2.0)
	ai_rounds += 1
	if right:
		host.shout("CORRECT!", 1.8)
		_team_scored(buzz_team)
	else:
		host.shout("Wrong! It's %s!" % cur[1], 2.4)
		_groan(buzz_team)
	phase = "result"
	phase_t = 3.0
	if int(score[buzz_team]) >= AI_WIN:
		_bang_gong()
		host.shout("%s WIN!" % TEAMS[buzz_team]["name"], 3.5)
		board_q.text = "%s win the match!" % TEAMS[buzz_team]["name"]
		phase = "win"
		phase_t = 6.0
	else:
		phase = "idle"


## One whole AI round right now (tests): returns the team that buzzed.
func ai_round(right: bool) -> String:
	_ai_ask()
	_ai_buzz()
	_ai_result(right)
	return buzz_team


# ================================================================ Wren plays

func _talk_host(_f) -> void:
	if wren_playing:
		return
	var first := not Game.flag("sq_trivia")
	if first:
		await Game.say([
			[HOST, "Welcome, welcome, WELCOME to BRAIN SPROUTS! The only quiz show on the island! Also the only show."],
			[HOST, "I'm your Quizmaster, Portobello. Mushrooms don't pick tribes, so I'm perfectly fair. Perfectly. Fungally."],
			[HOST, "Tonight: the Square Roots versus the Pod-casters! Questions about the whole wide sea. Islands, folk, legends!"],
			[HOST, "A HUMAN? A sailor! You must know the sea better than anyone here. Most of my contestants have never left this beach."],
		])
		Story.start_quest("trivia")
		host.important = false
	var r: int = await Game.ask(HOST, "Care to step up to the guest podium? First to %d points wins!" % WREN_WIN, ["Let's play!", "How does it work?", "Just watching"])
	if r == 1:
		await Game.say([
			[HOST, "I read a question. You pick an answer. If it's right, a point! If it's wrong, the teams can steal it."],
			[HOST, "Sometimes a team buzzes in before you. They're FAST. Mash Hamilton broke three buzzers last week."],
			[HOST, "First to %d wins. Win and there's a prize! A REAL one. Not like last week's. Last week's prize was a rock." % WREN_WIN],
		])
		r = await Game.ask(HOST, "So! Ready?", ["Let's play!", "Not yet"])
		if r != 0:
			return
	if r != 0:
		Game.say([[HOST, Story.react_or("portobello", ["Pull up a bench! Mind the Pod fans. They're spicy.", "Watching is ALSO a skill. Not one I give prizes for.", "Come back when your brain's sprouted!"].pick_random())]])
		return
	await play_match()


func play_match() -> void:
	wren_playing = true
	Game.lock()
	_reset_scores()
	board_q.text = "Guest challenger: WREN!"
	# Wren steps up to the guest podium
	var p = Game.player
	if p and is_instance_valid(p) and not p.in_boat:
		p.global_position = isle.to_global(_w(Vector3(0, 0.9, -0.9)))
		p.velocity = Vector3.ZERO
		var fwd: Vector3 = isle.global_basis * stage.basis * Vector3(0, 0, 1)
		if "rotation" in p:
			p.rotation.y = atan2(fwd.x, fwd.z)
		if Game.rig and Game.rig.has_method("snap"):
			Game.rig.snap()
	_bang_gong()
	Sfx.play("quiz_jingle", 0.0, -5.0)
	for f in fans["leafy"]:
		f.shout("A CHALLENGER!", 2.0)
	await Game.say([[HOST, ["A challenger approaches! Give it up for WREN of Gullhaven!", "Our guest tonight: WREN! She has a BOAT. That TALKS. Ooooh.", "Back for more, Wren? The Square Roots have been studying. Mostly napping. But near books."].pick_random()],
		["Professor Parsnip", ["A human? Pfft. Can she even photosynthesise?", "I've read every book on this island. Both of them."].pick_random()],
		["Peabody", ["Good luck! We won't need it! Wait, that came out wrong. Or right?", "Pod-casters, HUDDLE! ...Okay, huddle over. We're ready."].pick_random()]])
	var asked := 0
	while asked < MAX_Q and score["wren"] < WREN_WIN and score["root"] < WREN_WIN and score["pod"] < WREN_WIN:
		asked += 1
		round_n += 1
		cur = _next_q()
		board_q.text = "Q%d: %s" % [round_n, cur[0]]
		_lights_off()
		var wren_turn := true
		var chance := 0.3 if ai_buzz_override < 0.0 else ai_buzz_override
		if randf() < chance:
			var tm: String = ["root", "pod"].pick_random()
			_buzz(tm)
			var mem = members[tm].pick_random()
			var right := randf() < 0.55
			var guess: String = cur[1] if right else cur[randi_range(2, cur.size() - 1)]
			await Game.say([[HOST, "Question %d! %s" % [round_n, cur[0]]], ["★", "BZZT! %s buzzed in first!" % TEAMS[tm]["name"]], [mem.npc_name, "Is it... %s?" % guess]])
			if right:
				_team_scored(tm)
				await Game.say([[HOST, ["CORRECT! Ooh, they're quick tonight!", "RIGHT! A point to %s!" % TEAMS[tm]["name"], "Correct! Wren, you'll have to be faster than that!"].pick_random()]])
				wren_turn = false
			else:
				_groan(tm)
				await Game.say([[HOST, "WRONG! Wren, it's yours to steal!"]])
		if wren_turn:
			_buzz("wren")
			var sh: Array = shuffled(cur)
			if on_question.is_valid():
				on_question.call(int(sh[1]))
			var pick: int = await Game.ask(HOST, "Q%d: %s" % [round_n, cur[0]], sh[0])
			if pick == int(sh[1]):
				_team_scored("wren")
				for tm in fans:
					for f in fans[tm]:
						if randf() < 0.35:
							f.cheer()
				await Game.say([[HOST, ["CORRECT! The human knows things!", "YES! Right on the nose! Do humans have noses? Yes. Good.", "Correct! Somebody's been sailing around!", "RIGHT! Ten points! I mean one point. I get excited."].pick_random()]])
			else:
				_groan("")
				var stealer: String = ["root", "pod"].pick_random()
				var lines: Array = [[HOST, "Ohhh, no! The answer was %s." % cur[1]]]
				if randf() < 0.5:
					lines.append([members[stealer][0].npc_name, "I KNEW that! Steal!"])
					lines.append([HOST, "And %s steal the point!" % TEAMS[stealer]["name"]])
					_team_scored(stealer)
				await Game.say(lines)
	# the result
	_bang_gong()
	var won: bool = score["wren"] > score["root"] and score["wren"] > score["pod"]
	board_q.text = ("WREN WINS!" if won else "Better luck next time, Wren!")
	if won:
		for tm in fans:
			for f in fans[tm]:
				f.cheer()
		Sfx.applause(isle.to_global(_w(Vector3(0, 1, 6))), -2.0)
		Sfx.play("quiz_jingle", 0.0, -5.0)
		wren_wins += 1
		Game.flags["trivia_wins"] = int(Game.flags.get("trivia_wins", 0)) + 1
		await Game.say([[HOST, "And that's the match! WREN WINS! The guest podium has never seen a winner! It's been here a week."],
			["Professor Parsnip", "Impossible! I'm demanding a recount! ...Of what? I don't know. Something."],
			["Peabody", "Good game! We'll get you next time! Probably! Maybe! Hopefully!"]])
		if not Game.flag("shard_trivia"):
			await Game.say([[HOST, "Your prize! Found it in the lava tube. It sparkles. I'm told that's good."]])
			await Story.give_shard("trivia")
			Story.finish_quest("trivia")
		else:
			Game.add_glass(25)
			if Game.hud:
				Game.hud.toast("+25 {cur}", 2.5)
	else:
		await Game.say([[HOST, ["Not tonight, Wren! But the crowd LOVED you. The crowd loves everyone. They're vegetables.", "So close! Come back any time. The questions never run out. Well. They do. Then I start again."].pick_random()]])
	wren_playing = false
	_reset_scores()
	board_q.text = ""
	phase = "idle"
	phase_t = 3.0
	Game.unlock()


## What the heroine might be asked (screenshots / debug).
func debug_views() -> Array:
	var from := _w(Vector3(0, 0, 9.0))
	var to := _w(Vector3(0, 0, -2.0))
	var l := Vector2(to.x - from.x, to.z - from.z)
	var out: Array = [{"name": "95_veggie_trivia", "pos": isle.to_global(Vector3(from.x, isle.height(from.x, from.z) + 0.5, from.z)), "yaw": atan2(-l.x, -l.y), "pitch": -0.08, "face": atan2(l.x, l.y)}]
	var f2 := _w(Vector3(1.5, 0, 4.2))
	var l2 := Vector2(to.x - f2.x, to.z - f2.z)
	out.append({"name": "95_veggie_trivia_podiums", "pos": isle.to_global(Vector3(f2.x, isle.height(f2.x, f2.z) + 0.5, f2.z)), "yaw": atan2(-l2.x, -l2.y), "pitch": -0.05, "face": atan2(l2.x, l2.y)})
	return out
