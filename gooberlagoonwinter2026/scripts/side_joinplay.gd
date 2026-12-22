extends RefCounted
## Join the live tournament: Wren signs up at a court's "Sign up" post
## (volleyball or pickleball), takes the place of one animal in the next pair
## and plays doubles with the other one. Same mechanic as the challenge
## courts: run under the ring to return the ball. Winners stay on (Wren keeps
## the near side and faces the next pair, +sea glass per win); a loss rotates
## her out and her partner's team goes to the back of the line as usual.
## Walk off the court, board the boat or use "Leave game" to quit at any time;
## the AI takes her place and the rotation carries on.
##
## Hosts (volleyball_island.gd, side_pickleball.gd) provide: courts (Array of
## court dicts), queue, TEAMS, G, _animal(parent,...)/isle, score(d, side_a),
## _board(d), _new_match(d) and a `join` Dictionary of tuning:
##   {"half": court half length, "width": half width, "arc": ball arc height,
##    "catch": catch radius, "kind": "volley"|"pickle", "ring": Color}
## Court dict keys used here: wren_q (signed up), wren (playing), streak.

const Toon = preload("res://scripts/toon.gd")

static var host = null          # host currently holding Wren (queued or playing)
static var court: Dictionary = {}
static var ai_skill_override := -1.0   # tests: chance the AI side returns


static func is_busy() -> bool:
	return host != null and is_instance_valid(host) and not court.is_empty()


static func playing() -> bool:
	return is_busy() and bool(court.get("wren", false))


## Build a "Sign up" post beside court `d` of host `h`.
static func add_post(h, d: Dictionary, idx: int) -> void:
	var cfg: Dictionary = h.join
	var c: Vector3 = d["c"]
	var at: Vector3 = c + Vector3(-float(cfg["half"]) * 0.6, h.G, float(cfg["width"]) + 2.2)
	var parent: Node3D = h
	Toon.cyl(parent, 0.1, 0.12, 2.2, Color("6b4423"), at + Vector3(0, 1.1, 0))
	Toon.box(parent, Vector3(1.6, 0.8, 0.12), Color("fbf6ea"), at + Vector3(0, 2.0, 0))
	var lab := Toon.sign_label(parent, "SIGN UP", at + Vector3(0, 2.0, 0.1), 40, Color("2b2f45"))
	lab.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lab.outline_size = 0
	lab.visibility_range_end = 25.0
	var sp = load("res://scripts/side_content.gd").Spot.new()
	sp.prompt = "Join game"
	sp.interact_radius = 2.4
	sp.position = at
	sp.name = "JoinPost%d" % idx
	sp.on_use = func(): await use_post(h, d)
	sp.can = func(): return not (h.get("ch") is Dictionary and not h.ch.is_empty())
	parent.add_child(sp)
	d["post"] = sp


static func _prompt(d: Dictionary) -> void:
	var sp = d.get("post")
	if sp == null or not is_instance_valid(sp):
		return
	if d.get("wren", false):
		sp.prompt = "Leave game"
	elif d.get("wren_q", false):
		sp.prompt = "Leave the queue"
	else:
		sp.prompt = "Join game"


static func use_post(h, d: Dictionary) -> void:
	if d.get("wren", false):
		var r: int = await Game.ask("Sign-up post", "Leave the game? Your partner will finish without you.", ["Leave game", "Keep playing"])
		if r == 0:
			leave(h, d, "You leave the court. Your partner waves a sad paddle.")
		return
	if d.get("wren_q", false):
		d["wren_q"] = false
		host = null
		court = {}
		_prompt(d)
		Game.hud.toast("You take your name off the list.", 2.0)
		return
	if is_busy():
		Game.say([["Sign-up post", "You're already signed up on another court!"]])
		return
	var partner_team: int = h.queue[0] if not h.queue.is_empty() else d["b"]
	var tm: Array = h.TEAMS[partner_team]
	var r2: int = await Game.ask("Sign-up post", "Join the next game? You'll partner one of %s against whoever's winning. Winners stay on!" % tm[0], ["Sign me up!", "Not now"])
	if r2 != 0:
		return
	d["wren_q"] = true
	d["streak"] = 0
	host = h
	court = d
	_prompt(d)
	Game.hud.toast("Signed up! You're on when this match ends. Stay near the court.", 3.5)


## Called by the host's _new_match(d) after it spawned the four players.
static func on_new_match(h, d: Dictionary) -> void:
	if not d.get("wren_q", false):
		return
	d["wren_q"] = false
	# wandered off, sailing or in a cutscene when her turn came: drop out of the queue
	var p = Game.player
	var near_court := false
	if p != null and is_instance_valid(p) and p.is_inside_tree() and h.is_inside_tree():
		var lp: Vector3 = h.to_local(p.global_position)
		near_court = Vector2(lp.x - d["c"].x, lp.z - d["c"].z).length() < 35.0 and not p.in_boat
	if not near_court or Game.lock_count > 0:
		d["keep_b"] = false
		if host == h:
			host = null
			court = {}
		_prompt(d)
		if Game.hud and near_court:
			Game.hud.toast("Your turn came up, but you were busy. Sign up again any time!", 3.0)
		return
	d["wren"] = true
	d["recv"] = ""
	# Wren replaces the first animal of team B (the near-side pair)
	var players: Array = d["players"]
	if players.size() >= 3 and is_instance_valid(players[2]):
		players[2].queue_free()
		players[2] = null
	_place_wren(h, d)
	_prompt(d)
	var tm: Array = h.TEAMS[d["b"]]
	Game.hud.toast("You're up! You and %s vs %s. Run under the ring!" % [tm[0], h.TEAMS[d["a"]][0]], 3.5)


static func _place_wren(h, d: Dictionary) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat:
		return
	var c: Vector3 = d["c"]
	p.global_position = h.to_global(c + Vector3(float(h.join["half"]) * 0.4, h.G + 0.3, 0))
	p.velocity = Vector3.ZERO


static func _ring(h, d: Dictionary) -> Node3D:
	var r = d.get("ring")
	if r != null and is_instance_valid(r):
		return r
	var n := Node3D.new()
	h.add_child(n)
	var col: Color = h.join.get("ring", Color("ffd23f"))
	var m := Toon.add_mesh(n, Toon.torus_mesh(0.9, 1.2), col, Vector3(0, 0.06, 0), Vector3.ZERO, false)
	m.material_override = Toon.mat(col, false, 1.2)
	n.visible = false
	d["ring"] = n
	return n


## Wren stops playing: the AI fills her spot and the match carries on.
static func leave(h, d: Dictionary, msg: String = "") -> void:
	d["wren"] = false
	d["wren_q"] = false
	d["recv"] = ""
	var r = d.get("ring")
	if r != null and is_instance_valid(r):
		r.visible = false
	var players: Array = d["players"]
	if players.size() >= 3 and (players[2] == null or not is_instance_valid(players[2])):
		var tm: Array = h.TEAMS[d["b"]]
		var c: Vector3 = d["c"]
		var a: Node3D = h._join_animal(tm[2], tm[1], c + Vector3(float(h.join["half"]) * 0.4, h.G, -1.5))
		a.rotation.y = -PI * 0.5
		players[2] = a
	if host == h:
		host = null
		court = {}
	_prompt(d)
	if msg != "" and Game.hud:
		Game.hud.toast(msg, 2.5)


## Match point reached while Wren plays. Returns true if handled.
static func match_end(h, d: Dictionary) -> bool:
	if not d.get("wren", false):
		return false
	var wren_won: bool = d["sb"] > d["sa"]
	if wren_won:
		# Wren's pair stays on (near side); the beaten pair goes to the back
		d["streak"] = int(d.get("streak", 0)) + 1
		var n: int = d["streak"]
		var loser: int = d["a"]
		h.queue.append(loser)
		h.wins[d["b"]] = int(h.wins.get(d["b"], 0)) + 1
		d["a"] = h.queue.pop_front()
		Game.add_glass(5 * n)
		Music.stinger("item_get")
		if "cheer" in h:
			h.cheer = 1.0
		Game.hud.toast("YOU WIN! Winners stay on! +%d {cur} (%d in a row)" % [5 * n, n], 3.5)
		d["wren_q"] = true          # play the next pair straight away
		d["keep_b"] = true
		h._new_match(d)
		return true
	# lost: Wren rotates out, her partner's team goes to the back of the line
	var winner: int = d["a"]
	h.queue.append(d["b"])
	h.wins[winner] = int(h.wins.get(winner, 0)) + 1
	d["wren"] = false
	d["streak"] = 0
	if host == h:
		host = null
		court = {}
	_prompt(d)
	Game.hud.toast("You lost this one. Your partner's pair goes to the back of the line. Sign up again any time!", 3.5)
	h._new_match(d)
	return true


## Per-frame court logic while Wren plays (replaces the AI tick for this court).
static func tick(h, d: Dictionary, delta: float) -> void:
	var p = Game.player
	var cfg: Dictionary = h.join
	var c: Vector3 = d["c"]
	if p == null or not is_instance_valid(p):
		return
	# walked off, sailed away: leave cleanly
	var lp: Vector3 = h.to_local(p.global_position)
	if p.in_boat or Vector2(lp.x - c.x, lp.z - c.z).length() > float(cfg["half"]) + float(cfg["width"]) + 6.0:
		leave(h, d, "You walked off the court. Your partner plays on without you.")
		return
	if Game.lock_count > 0:
		return   # dialog / cutscene: freeze the point
	var ring := _ring(h, d)
	if d["pause"] > 0.0:
		d["pause"] -= delta
		if d["pause"] <= 0.0:
			d["ball"].position = c + Vector3(-float(d["side"]) * float(cfg["half"]) * 0.7, h.G + 1.4, 0)
			_launch(h, d)
		return
	d["ft"] += delta / float(d["dur"])
	var f := clampf(d["ft"], 0.0, 1.0)
	var bp: Vector3 = (d["from"] as Vector3).lerp(d["to"], f)
	bp.y += sin(f * PI) * float(cfg["arc"])
	d["ball"].position = bp
	var tgt: Vector3 = d["to"]
	var players: Array = d["players"]
	# AI on the far side (side -1) and the partner (index 3) run to the ball
	if d["side"] < 0:
		var best: Node3D = null
		var bd := 1e9
		for i in 2:
			if i < players.size() and players[i] != null and is_instance_valid(players[i]):
				var dd: float = players[i].position.distance_to(tgt)
				if dd < bd:
					bd = dd
					best = players[i]
		if best:
			best.position.x = move_toward(best.position.x, tgt.x, delta * 6.0)
			best.position.z = move_toward(best.position.z, tgt.z, delta * 6.0)
	elif d.get("recv", "") == "partner" and players.size() >= 4 and players[3] != null and is_instance_valid(players[3]):
		players[3].position.x = move_toward(players[3].position.x, tgt.x, delta * 7.0)
		players[3].position.z = move_toward(players[3].position.z, tgt.z, delta * 7.0)
	if f < 1.0:
		return
	if d["side"] > 0:
		ring.visible = false
		if d.get("recv", "") == "wren":
			if Vector2(lp.x - tgt.x, lp.z - tgt.z).length() < float(cfg["catch"]):
				if cfg["kind"] == "pickle" and Sfx.has_method("pickleball_pok"):
					Sfx.pickleball_pok(p.global_position + Vector3(0, 1, 0))
				else:
					Sfx.play("blip")
				_launch(h, d)
			else:
				_point(h, d, true)
		elif randf() < 0.85:
			_launch(h, d)
		else:
			_point(h, d, true)
	else:
		var sk: float = ai_skill_override if ai_skill_override >= 0.0 else 0.72 - d["hits"] * 0.04
		if randf() < sk:
			_launch(h, d)
		else:
			_point(h, d, false)


static func _launch(h, d: Dictionary) -> void:
	var cfg: Dictionary = h.join
	var c: Vector3 = d["c"]
	d["side"] = -d["side"]
	var sx: float = d["side"]
	d["from"] = d["ball"].position
	var half: float = cfg["half"]
	var wid: float = cfg["width"]
	d["to"] = c + Vector3(sx * randf_range(1.2, half - 0.8), h.G + 0.4, randf_range(-wid + 1.0, wid - 1.0))
	d["ft"] = 0.0
	d["hits"] += 1
	var ring := _ring(h, d)
	if sx > 0:
		d["recv"] = "partner" if randf() < 0.3 else "wren"
		d["dur"] = randf_range(1.2, 1.5)
		ring.position = Vector3(d["to"].x, h.G, d["to"].z)
		ring.visible = d["recv"] == "wren"
	else:
		d["recv"] = "ai"
		d["dur"] = randf_range(0.8, 1.1)
		ring.visible = false
	if cfg["kind"] == "pickle" and Sfx.has_method("pickleball_pok") and h.is_inside_tree():
		Sfx.pickleball_pok(h.to_global(d["from"]))


## A point ends while Wren plays. `to_a`: the far (AI) side scored.
static func _point(h, d: Dictionary, to_a: bool) -> void:
	_ring(h, d).visible = false
	d["recv"] = ""
	if not to_a and "cheer" in h:
		h.cheer = 1.0
	if Game.hud:
		Game.hud.toast("Point to you!" if not to_a else "Point to %s." % h.TEAMS[d["a"]][0], 1.4)
	# hand over to the host's normal scoring (it calls match_end at match point)
	h.score(d, to_a)
