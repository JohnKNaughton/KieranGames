extends "res://scripts/isle_extras.gd"
## Monkeyshine Isle extra: THE MONKEY TALENT SHOW. Ringmaster Bongo's little
## stage. Three monkey acts perform; you're the judge. Every score gets a
## reaction, the top score wins the Golden Banana, and the first full show
## pays you a judge's fee. Flags: xt_talent_done.
## Also THE BANANA BOAT RACE: sail Old Rudder through the start gate off the
## dock and round eight big banana gates (in order, the next one glows) back to
## the start. No time limit; a first finish pays, beating PAR wins the cup.
## The start gate only arms after you've met Admiral Nanners on the dock.
## Flags: xt_race_met, xt_race_best (seconds x10), xt_race_done, xt_race_par.

const STAGE := Vector3(-34, 0, 20)
## [name, fur, hat, act, intro, [react 10, 7, 4, 1]]
const ACTS := [
	["Coco the Juggler", Color("e0913a"), Color("e0453a"), "juggle", "Coco will juggle THREE coconuts! Last week it was two. Growth!",
		["TEN?! I'm going to juggle with joy! (Please don't look at the coconut I dropped.)", "Seven! I'll take it. I'll juggle it.", "Four... I juggled my feelings too. They fell.", "ONE? The coconuts were nervous! It wasn't me!"]],
	["Professor Peel", Color("8d8a99"), Color("161018"), "flute", "Professor Peel will play a tune on the banana flute. Yes, it's a real banana. No, he won't eat it. Probably.",
		["A ten! Music is the food of... no, wait, bananas are the food of me.", "Seven. Respectable. Like a banana in a waistcoat.", "Four. My banana was slightly flat. Bananas usually are.", "One?! *eats the flute in protest*"]],
	["Twirly Pete", Color("4a2e1a"), Color("4fa83d"), "spin", "Twirly Pete will spin on his head! Medical monkeys are standing by.",
		["TEN! I'm still dizzy but I'm HAPPY dizzy!", "Seven! The world is spinning! Is that the seven or me?", "Four... my head hurts in a disappointed way.", "One. I'm going to go lie down. Upside down. As usual."]],
]
const SCORES := [10, 7, 4, 1]
const RACE_R := 90.0
const GATES := 8
const GATE_HIT := 11.0
const PAR := 55.0
const NANNERS := Vector3(1.5, 1.0, 73.0)


func build() -> void:
	var p := STAGE + Vector3(0, G, 0)
	# a little wooden stage with a red curtain and bamboo frame
	Toon.box(self, Vector3(6.0, 0.6, 4.0), Color("a8743f"), p + Vector3(0, 0.3, 0))
	Toon.box(self, Vector3(6.2, 0.1, 4.2), Color("6b4423"), p + Vector3(0, 0.62, 0), Vector3.ZERO, false)
	for sx in [-2.9, 2.9]:
		Toon.cyl(self, 0.14, 0.16, 4.2, Color("c9b06a"), p + Vector3(sx, 2.1, -1.8))
	Toon.cyl(self, 0.12, 0.12, 6.0, Color("c9b06a"), p + Vector3(0, 4.1, -1.8), Vector3(0, 0, 90))
	for k in 7:
		Toon.box(self, Vector3(0.82, 3.4, 0.12), Color("c0303a").lightened(0.06 * (k % 2)), p + Vector3(-2.5 + k * 0.83, 2.3, -1.9))
	var title := Toon.sign_label(self, "MONKEY TALENT SHOW", p + Vector3(0, 4.7, -1.7), 60, Color("ffd23f"))
	title.modulate = Color("ffd23f")
	# a judge's chair facing the stage
	Toon.box(self, Vector3(1.0, 0.5, 1.0), Color("e0453a"), p + Vector3(0, 0.25, 7.0))
	Toon.box(self, Vector3(1.0, 1.0, 0.2), Color("e0453a"), p + Vector3(0, 0.75, 7.5))
	Toon.sign_label(self, "JUDGE", p + Vector3(0, 1.6, 7.5), 40, Color("fbf8f2"))
	_npc("bongo", "Ringmaster Bongo", {"species": "monkey", "fur": Color("b8452f"), "shirt": Color("e0453a"), "pants": Color("161018"), "hat": "captain", "hat_color": Color("161018")}, p + Vector3(3.8, 0, 2.4), _talk_bongo)
	_spot("seat", p + Vector3(0, 0.6, 7.0), "Judge the show", _talk_bongo)
	for i in ACTS.size():
		var a: Array = ACTS[i]
		var n := Node3D.new()
		n.position = p + Vector3(-2.0 + i * 2.0, 0.62, -0.9)
		add_child(n)
		var m := Node3D.new()
		n.add_child(m)
		CM.monkey(m, a[1], a[2], i)
		bits["act%d" % i] = n
		bits["model%d" % i] = m
		bits["home%d" % i] = n.position
	# props: three coconuts (juggling) and a banana (flute)
	var cj := Node3D.new()
	add_child(cj)
	bits["cocos"] = cj
	cj.visible = false
	for k in 3:
		Toon.ball(cj, 0.18, Color("6b4423"), Vector3.ZERO)
	var ban := Toon.cyl(self, 0.05, 0.07, 0.7, Color("ffd23f"), Vector3.ZERO, Vector3(0, 0, 80))
	ban.visible = false
	bits["banana"] = ban
	_race_build()


func tick(delta: float) -> void:
	var ph := str(st["phase"])
	if ph != "" and ph != "race":
		return
	var p = Game.player
	var ib: bool = p.in_boat and Game.boat != null
	var lp := isle.to_local(Game.boat.global_position if ib else p.global_position)
	if ph == "race":
		st["pt"] = float(st["pt"]) + delta
		_set_timer("BANANA BOAT RACE  gate %d/%d   %.1fs" % [mini(int(st["next"]), GATES), GATES, float(st["pt"])])
		var ar := bits["race_arrow"] as Label3D
		ar.visible = true
		ar.position = gate_pos(int(st["next"]) % GATES) + Vector3(0, 11.0 + sin(t * 4.0) * 0.6, 0)
	race_step(lp, ib)


## Gate k's centre (island-local, sea level). Gate 0 = start/finish, south,
## nudged a little west so its posts aren't on the dock's approach line (they
## used to sit right where the boat camera trails in and out of the dock).
func gate_pos(k: int) -> Vector3:
	var a := _gate_a(k)
	return Vector3(cos(a) * RACE_R, 0.0, sin(a) * RACE_R)


func _gate_a(k: int) -> float:
	return PI * 0.5 + TAU * float(k) / float(GATES) + (0.14 if k == 0 else 0.0)


func _race_build() -> void:
	var yel := Color("ffd23f")
	for k in GATES:
		var c := gate_pos(k)
		var tang := Vector3(-sin(_gate_a(k)), 0, cos(_gate_a(k)))
		var side := tang.cross(Vector3.UP)
		var g := Node3D.new()
		g.position = c
		add_child(g)
		for sx in [-1.0, 1.0]:
			var b: Vector3 = side * 7.0 * sx
			Toon.cyl(g, 0.7, 0.9, 1.4, Color("fbf8f2"), b + Vector3(0, 0.3, 0))
			Toon.cyl(g, 0.25, 0.25, 6.0, yel, b + Vector3(0, 3.6, 0), Vector3.ZERO, false)
		# a big banana arch across the top
		var arch := Toon.cyl(g, 0.55, 0.55, 14.4, yel, Vector3(0, 6.8, 0), Vector3.ZERO, false)
		arch.rotation = Vector3(0, atan2(side.z, -side.x), PI * 0.5)
		var lab := Toon.sign_label(g, "START / FINISH" if k == 0 else str(k), Vector3(0, 8.6, 0), 120, Color("fff2a8"))
		bits["gate%d" % k] = g
		bits["glab%d" % k] = lab
		for gm in g.get_children():
			gm.add_to_group("cam_fade")   # camera_rig.gd fades them while they block the view
	var arrow := Toon.sign_label(self, "▼", Vector3.ZERO, 260, Color("ff8f3f"))
	arrow.visible = false
	bits["race_arrow"] = arrow
	_npc("nanners", "Admiral Nanners", {"species": "monkey", "fur": Color("e0913a"), "shirt": Color("3f6fd9"), "pants": Color("fbf8f2"), "hat": "captain", "hat_color": Color("fbf8f2")}, NANNERS, _talk_nanners)
	_sign(NANNERS + Vector3(-2.0, 0, -1.0), "Banana Boat Race", ["THE BANANA BOAT RACE! Sail through the START gate off the end of this dock.", "Then go round the island through all eight banana gates, in order. The next gate has a big orange arrow.", "No time limit. Beat %d seconds to win the Banana Boat Cup." % int(PAR)], 180.0)


func _talk_nanners() -> void:
	Game.set_flag("xt_race_met")
	var b := int(Game.flags.get("xt_race_best", 0))
	if b > 0:
		await Game.say([["Admiral Nanners", "Your best lap: %.1f seconds! %s" % [b / 10.0, "Fastest banana on the sea!" if b <= int(PAR * 10.0) else "Par is %d. Hug the island on the turns!" % int(PAR)]]])
		return
	await Game.say([["Admiral Nanners", "Ahoy! Admiral Nanners, Banana Navy. The Banana Navy is me. And this hat."], ["Admiral Nanners", "Fancy a race? Hop in your boat and sail through the START gate off the end of my dock. Then round the island through every banana gate!"], ["Admiral Nanners", "Follow the big orange arrow. No rush, no time limit. But if you're FAST, there's a cup in it."]])


## Race logic, from the boat's position (tests call this directly).
func race_step(lp: Vector3, in_boat: bool) -> void:
	var ph := str(st["phase"])
	if ph == "" and in_boat and Game.flag("xt_race_met") and t > float(st.get("cool", 0.0)):
		if Vector2(lp.x - gate_pos(0).x, lp.z - gate_pos(0).z).length() < GATE_HIT:
			_begin("race")
			st["next"] = 1
			Sfx.play("whistle")
			Game.hud.toast("BANANA BOAT RACE! Sail through all eight banana gates, then back here!", 3.5)
		return
	if ph != "race":
		return
	if not in_boat or Vector2(lp.x, lp.z).length() > RACE_R * 2.2:
		_finish()
		st["cool"] = t + 3.0
		(bits["race_arrow"] as Label3D).visible = false
		Game.hud.toast("Banana Boat Race stopped. Sail through the START gate to try again.", 3.0)
		return
	var nx: int = st["next"]
	var gp := gate_pos(nx % GATES)
	if Vector2(lp.x - gp.x, lp.z - gp.z).length() < GATE_HIT:
		if nx >= GATES:
			_race_done(float(st["pt"]))
			return
		_note(nx % 8)
		Fx.sparks(isle.to_global(gp + Vector3(0, 6.8, 0)), Color("ffd23f"), 14)
		st["next"] = nx + 1


func _race_done(sec: float) -> void:
	_finish()
	st["cool"] = t + 10.0
	(bits["race_arrow"] as Label3D).visible = false
	Sfx.play("score_ding")
	var tenths := int(round(sec * 10.0))
	var best := int(Game.flags.get("xt_race_best", 0))
	if best == 0 or tenths < best:
		Game.flags["xt_race_best"] = tenths
	Game.hud.toast("FINISH! %.1f seconds%s" % [sec, "  (new best!)" if best == 0 or tenths < best else ""], 4.0)
	if not Game.flag("xt_race_done"):
		_pay(15, "xt_race_done")
	if sec <= PAR and not Game.flag("xt_race_par"):
		_pay(40, "xt_race_par")
		await _trophy("xt_trophy_race", "Banana Boat Cup")


func _talk_bongo() -> void:
	if busy():
		return
	await Game.say([["Ringmaster Bongo", "Ladies, gentlemen and monkeys! Welcome to the MONKEY TALENT SHOW! We need a judge. You have a face. You'll do."]])
	var c := await Game.ask("Ringmaster Bongo", "Take the judge's chair?", ["Let the show begin!", "Not now"])
	if c != 0:
		return
	await run_show()


## The whole show. Answers: one Game.ask per act (0..3 = 10 / 7 / 4 / 1).
func run_show() -> void:
	var p := STAGE + Vector3(0, G, 0)
	_begin("show", true)
	Game.player.global_position = isle.to_global(p + Vector3(0, 0.6, 6.0))
	Game.player.velocity = Vector3.ZERO
	var m = Game.player.get("model")
	if m != null and m is Node3D:
		(m as Node3D).rotation.y = PI
	var given: Array = []
	for i in ACTS.size():
		var a: Array = ACTS[i]
		await Game.say([["Ringmaster Bongo", a[4]]])
		await _perform(i)
		var s := await Game.ask("Ringmaster Bongo", "Judge, your score for %s?" % a[0], ["10! Magnificent!", "7. Solid.", "4. Hmm.", "1. Boo!"])
		s = clampi(s, 0, 3)
		given.append(SCORES[s])
		await Game.say([[str(a[0]), str(a[5][s])]])
	var top := 0
	for i in given.size():
		if int(given[i]) > int(given[top]):
			top = i
	var ties := given.count(given[top])
	_finish()
	if ties == 3:
		await Game.say([["Ringmaster Bongo", "A THREE-WAY TIE! Everybody wins! Everybody gets a banana! This is the best and worst day of my career!"]])
	else:
		await Game.say([["Ringmaster Bongo", "And the Golden Banana goes to... %s!" % ACTS[top][0]], [str(ACTS[top][0]), "I'd like to thank my mum, my tree, and the judge, who has excellent taste."]])
	_cheer(top)
	st["last"] = given
	if not Game.flag("xt_talent_done"):
		await Game.say([["Ringmaster Bongo", "Thank you, judge! Here's your fee. And a little Golden Banana of your own, for judging so... judgily."]])
		_pay(25, "xt_talent_done")
		await _trophy("xt_trophy_talent", "Golden Banana Award")
	else:
		await Game.say([["Ringmaster Bongo", "Same time tomorrow! Bring your opinions!"]])


func _perform(i: int) -> void:
	var n := bits["act%d" % i] as Node3D
	var mdl := bits["model%d" % i] as Node3D
	var home: Vector3 = bits["home%d" % i]
	var p := STAGE + Vector3(0, G + 0.62, 0.4)
	var tw := create_tween()
	tw.tween_property(n, "position", p, 0.4)
	await tw.finished
	var dur := 2.6 * (0.15 if bool(st.get("fast", false)) else 1.0)
	var t0 := t
	match str(ACTS[i][3]):
		"juggle":
			var cj := bits["cocos"] as Node3D
			cj.visible = true
			while t - t0 < dur:
				for k in 3:
					var ph := (t - t0) * 6.0 + k * TAU / 3.0
					(cj.get_child(k) as Node3D).position = p + Vector3(cos(ph) * 0.5, 1.7 + sin(ph) * 0.5, 0.4)
				await get_tree().process_frame
			cj.visible = false
			Sfx.play("pok", 0.1)
		"flute":
			var b := bits["banana"] as Node3D
			b.visible = true
			b.position = p + Vector3(0.25, 1.15, 0.35)
			var tune := [0, 2, 4, 5, 4, 2, 0, 7]
			for k in tune.size():
				_note(tune[k])
				mdl.position.y = 0.12
				await get_tree().create_timer(dur / tune.size() * 0.5, false).timeout
				mdl.position.y = 0.0
				await get_tree().create_timer(dur / tune.size() * 0.5, false).timeout
			b.visible = false
		"spin":
			mdl.rotation.x = PI
			mdl.position.y = 1.3
			while t - t0 < dur:
				mdl.rotation.y += 0.35
				await get_tree().process_frame
			mdl.rotation = Vector3.ZERO
			mdl.position.y = 0.0
			Sfx.play("mv_spin")
	var tw2 := create_tween()
	tw2.tween_property(n, "position", home, 0.4)
	await tw2.finished


func _cheer(i: int) -> void:
	var n := bits["act%d" % i] as Node3D
	Fx.sparks(n.global_position + Vector3(0, 1.6, 0), Color("ffd23f"), 16)
	Sfx.play("score_ding")
	var tw := create_tween()
	tw.tween_property(n, "position:y", n.position.y + 0.8, 0.2)
	tw.tween_property(n, "position:y", n.position.y, 0.25)
