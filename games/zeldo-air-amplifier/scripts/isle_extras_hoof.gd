extends "res://scripts/isle_extras.gd"
## Hoofbeat Isle extra: TRIXIE'S STUNT SHOW. A 60-second score attack on
## horseback using the horse acrobatics (horse.gd stunt_performed). Combos
## (moves within COMBO_GAP of each other) raise the multiplier, repeating the
## same move twice in a row scores half. Bronze / silver / gold rosettes.
## Flags: xt_stunt_best, xt_stunt_bronze / _silver / _gold.

const SHOW_TIME := 60.0
const COMBO_GAP := 2.5
const MAX_MULT := 5
const POINTS := {"jump1": 10, "jump2": 20, "jump3": 50, "backflip": 40, "sideflip": 40, "long_jump": 30, "dive": 35, "ground_pound": 30}
const MOVE_NAMES := {"jump1": "Hop", "jump2": "Spin Hop", "jump3": "Front Flip", "backflip": "Backflip", "sideflip": "Side Flip", "long_jump": "Long Jump", "dive": "Superhero Dive", "ground_pound": "Belly Flop"}
const MEDALS := [[300, "bronze", 30], [650, "silver", 50], [1100, "gold", 80]]
const BOOTH := Vector3(-32, 0, 46)


func build() -> void:
	var p := BOOTH + Vector3(0, G, 0)
	# a little judges' booth: striped awning, scoreboard
	Toon.box(self, Vector3(4.0, 1.1, 1.2), Color("f7efdc"), p + Vector3(0, 0.55, -1.2))
	Toon.box(self, Vector3(4.2, 0.12, 1.4), Color("8a5a35"), p + Vector3(0, 1.15, -1.2), Vector3.ZERO, false)
	for k in 6:
		Toon.box(self, Vector3(0.7, 0.08, 1.6), Color("e0453a") if k % 2 == 0 else Color("fbf8f2"), p + Vector3(-1.75 + k * 0.7, 2.6, -1.1), Vector3(-14, 0, 0), false)
	for sx in [-1.9, 1.9]:
		Toon.cyl(self, 0.07, 0.07, 2.6, Color("8a5a35"), p + Vector3(sx, 1.3, -0.4))
	var board := Toon.sign_label(self, "STUNT SHOW", p + Vector3(0, 3.4, -1.2), 64, Color("ffd23f"))
	bits["board"] = board
	_best_label()
	_sign(p + Vector3(3.2, 0, 0.6), "Trixie's Stunt Show", ["TRIXIE'S STUNT SHOW! 60 seconds. Ride a horse. Do tricks. Judges score.", "Hop three times for a flip. Jump while turning hard for a side flip. Jump while pulling back for a backflip.", "Chain tricks quickly for a combo. Doing the same trick twice in a row bores the judges."], 200.0)
	_npc("trixie", "Trixie Trot", {"species": "rabbit", "shirt": Color("e0453a"), "pants": Color("2b2f45"), "hat": "visor", "hat_color": Color("ffd23f")}, p + Vector3(0, 0, 1.6), _talk_trixie)
	# two judge rabbits on stools with score cards
	for k in 2:
		var j := Node3D.new()
		j.position = p + Vector3(-1.2 + k * 2.4, 1.15, -1.2)
		add_child(j)
		var card := Toon.sign_label(j, "", Vector3(0, 1.3, 0.3), 48, Color("fbf8f2"))
		bits["card%d" % k] = card
		Toon.ball(j, 0.32, [Color("c9a27a"), Color("f2efe8")][k], Vector3(0, 0.35, 0))
		Toon.ball(j, 0.24, [Color("c9a27a"), Color("f2efe8")][k], Vector3(0, 0.8, 0))
		for sx in [-0.1, 0.1]:
			Toon.ball(j, 0.08, [Color("c9a27a"), Color("f2efe8")][k], Vector3(sx, 1.12, 0), Vector3(0.6, 2.2, 0.6))
			Toon.ball(j, 0.035, Color("161018"), Vector3(sx, 0.86, 0.21), Vector3.ONE, false)
	_label("hud", p + Vector3(0, 5.0, 0), 72)


func _best_label() -> void:
	var b := int(Game.flags.get("xt_stunt_best", 0))
	(bits["board"] as Label3D).text = "STUNT SHOW" + (("\nBest: %d" % b) if b > 0 else "")


func _riding() -> Node3D:
	var p = Game.player
	if p != null and "riding" in p and p.riding != null and is_instance_valid(p.riding):
		return p.riding
	return null


func _talk_trixie() -> void:
	if busy():
		return
	var lines := [["Trixie Trot", "Welcome to the STUNT SHOW! Sixty seconds, one horse, maximum PIZZAZZ."]]
	if int(Game.flags.get("xt_stunt_best", 0)) > 0:
		lines = [["Trixie Trot", "Back for more? Your best is %d. The judges remember. They never forget. It's a problem." % int(Game.flags["xt_stunt_best"])]]
	await Game.say(lines)
	var c := await Game.ask("Trixie Trot", "Ready to perform?", ["Start the show!", "How do I score?", "Not now"])
	if c == 1:
		await Game.say([["Trixie Trot", "Every trick scores. Hop, hop, HOP for a front flip. Jump mid-turn for a side flip. Jump while pulling back for a backflip."], ["Trixie Trot", "In the air: crouch for a belly flop, attack for a superhero dive. Chain tricks fast and the multiplier climbs to x5!"], ["Trixie Trot", "Bronze at %d, silver at %d, gold at %d. Don't repeat yourself. The judges HATE that." % [MEDALS[0][0], MEDALS[1][0], MEDALS[2][0]]]])
		return
	if c != 0:
		return
	if _riding() == null:
		await Game.say([["Trixie Trot", "You need a HORSE for a horse show, sweetie. The rental horses are tied up by the start gate. Hop on and come back!"]])
		return
	start_show()


## Starts the 60 s show (tests call this too).
func start_show() -> void:
	_begin("show")
	st["score"] = 0
	st["mult"] = 1
	st["last_t"] = -99.0
	st["last_move"] = ""
	st["moves"] = {}
	st["horse"] = _riding()
	var h = st["horse"]
	if h != null and h.has_signal("stunt_performed") and not h.stunt_performed.is_connected(on_stunt):
		h.stunt_performed.connect(on_stunt)
	(bits["hud"] as Label3D).visible = true
	Sfx.play("pop")
	Game.hud.toast("GO! Do tricks for 60 seconds!", 2.5)


func tick(delta: float) -> void:
	if str(st["phase"]) != "show":
		return
	st["pt"] = float(st["pt"]) + delta
	var left := SHOW_TIME - float(st["pt"])
	if float(st["pt"]) - float(st["last_t"]) > COMBO_GAP:
		st["mult"] = 1
	_set_timer("STUNT SHOW  %d   x%d   %ds" % [int(st["score"]), int(st["mult"]), int(ceil(left))])
	(bits["hud"] as Label3D).text = "%d\nx%d" % [int(st["score"]), int(st["mult"])]
	(bits["hud"] as Label3D).global_position = Game.player.global_position + Vector3(0, 4.2, 0)
	if left <= 0.0 or (_riding() == null and float(st["pt"]) > 1.0):
		end_show(left > 0.0)


## horse.gd stunt_performed handler. Returns the points scored.
func on_stunt(move: String) -> int:
	if str(st["phase"]) != "show":
		return 0
	var base := int(POINTS.get(move, 0))
	if base == 0:
		return 0
	var now: float = st["pt"]
	if now - float(st["last_t"]) <= COMBO_GAP:
		st["mult"] = mini(int(st["mult"]) + 1, MAX_MULT)
	else:
		st["mult"] = 1
	var pts := base * int(st["mult"])
	if move == str(st["last_move"]):
		pts = pts / 2
	st["score"] = int(st["score"]) + pts
	st["last_t"] = now
	st["last_move"] = move
	(st["moves"] as Dictionary)[move] = true
	if Game.hud:
		Game.hud.toast("%s! +%d%s" % [MOVE_NAMES.get(move, move), pts, ("  (x%d combo)" % int(st["mult"])) if int(st["mult"]) > 1 else ""], 1.2)
	Sfx.play("score_ding", 0.05, -4.0)
	for k in 2:
		(bits["card%d" % k] as Label3D).text = str(clampi(int(pts / 8) + k, 1, 10))
	return pts


func end_show(quit: bool = false) -> void:
	if str(st["phase"]) != "show":
		return
	var h = st.get("horse")
	if h != null and is_instance_valid(h) and h.stunt_performed.is_connected(on_stunt):
		h.stunt_performed.disconnect(on_stunt)
	var score := int(st["score"])
	var variety := (st["moves"] as Dictionary).size()
	_finish()
	(bits["hud"] as Label3D).visible = false
	for k in 2:
		(bits["card%d" % k] as Label3D).text = ""
	await show_result(score, variety, quit)


func show_result(score: int, variety: int, quit: bool = false) -> void:
	if score > int(Game.flags.get("xt_stunt_best", 0)):
		Game.flags["xt_stunt_best"] = score
		_best_label()
	if quit and score == 0:
		await Game.say([["Trixie Trot", "You got off the horse! That's not a trick, that's a dismount. Show's over, folks!"]])
		return
	var line := "%d points, %d different tricks." % [score, variety]
	var got := ""
	for m in MEDALS:
		if score >= int(m[0]):
			got = str(m[1])
	if got == "":
		await Game.say([["Trixie Trot", line + " The judges are... polite. Bronze is %d. Chain your tricks for combos!" % MEDALS[0][0]]])
		return
	await Game.say([["Trixie Trot", line + " That's %s! The crowd is going WILD. The crowd is two rabbits. They're going mildly wild." % got.to_upper()]])
	for m in MEDALS:
		if score >= int(m[0]) and not Game.flag("xt_stunt_" + str(m[1])):
			_pay(int(m[2]), "xt_stunt_" + str(m[1]))
	if got == "gold" and not Game.flag("xt_trophy_stunt"):
		await Game.say([["Trixie Trot", "GOLD! Take this rosette. It's enormous. Hang it somewhere people can see it. Like your face."]])
		await _trophy("xt_trophy_stunt", "Stunt Show Rosette")
