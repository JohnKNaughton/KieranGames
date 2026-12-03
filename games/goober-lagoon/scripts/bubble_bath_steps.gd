extends RefCounted
## Checks for Bubble Bath at Giant's Bathtub (bubble_bath.gd). Run alone with
##   side_test.tscn -- --steps=bubble_bath
## or from side_steps.gd:  await preload("res://scripts/bubble_bath_steps.gd").run(T)

const MG = preload("res://scripts/minigame_ui.gd")
const Acts = preload("res://scripts/activities.gd")
const Coop = preload("res://scripts/coop.gd")


## Empty sky, no new bubbles: only what the test places.
static func _still(bb) -> void:
	for i in bb.POOL:
		bb._free_slot(i)
	bb.spawn_t = 9999.0


static func _ground(T, bb, off: Vector3) -> Vector3:
	var y: float = T._ray_y(bb.to_global(off))
	return Vector3(off.x, y - bb.global_position.y, off.z)


static func run(T) -> void:
	var isle: Node3D = null
	for e in T.world.isle_nodes:
		if str(e[0]) == "Giant's Bathtub":
			isle = e[1]
	var bb = isle.get_node_or_null("BubbleBath") if isle != null else null
	T.check("bath: Bubble Bath is built on Giant's Bathtub", bb != null)
	if bb == null:
		return
	var duck = null
	for n in isle.get_children():
		if "npc_name" in n and str(n.npc_name) == "The Duck":
			duck = n
	T.check("bath: an activity of The Duck's island", Acts.of("Giant's Bathtub").any(func(r): return str(r[0]) == "Bubble Bath") and Acts.is_host("The Duck"))
	var p = T.player
	p.invuln = 999.0
	Game.flags.erase("bb_won")
	Game.flags.erase("bb_best")
	# --- clear, flat spots in front of The Duck
	var spot := Vector3.ZERO
	for k in 16:
		var a := PI * 0.5 + k * 0.4
		var q := Vector3(cos(a) * 9.0, bb.g, sin(a) * 9.0)
		if absf(_ground(T, bb, q).y - bb.g) < 0.3:
			spot = _ground(T, bb, q)
			break
	T.check("bath: open ground round the tub", spot != Vector3.ZERO)
	var here: Vector3 = bb.to_global(spot)

	# --- talk: the old quacks still come first; "Not now" leaves; "Pop bubbles!" starts
	T.near(duck, Vector3(0, 0.3, 2.0))
	await T.frames(4)
	var q0: int = T.world.duck_quacks
	await T.talk(duck, [1])
	T.check("bath: 'Not now' keeps the old chat and starts nothing", T.world.duck_quacks == q0 + 1 and bb.phase == "")
	await T.talk(duck, [0])
	await T.frames(3)
	T.check("bath: 'Pop bubbles!' starts it (card, score, bubbles)", bb.phase == "on" and MG.last_card == "start" and MG.last_title == "Bubble Bath" and T.hud.timer_label.text.begins_with("Bubbles") and bb.live_count() >= 3, "phase=%s live=%d hud=%s" % [bb.phase, bb.live_count(), T.hud.timer_label.text])
	T.check("bath: 45 to 60 seconds", bb.TIME >= 45.0 and bb.TIME <= 60.0)
	var n0: int = bb.made
	T.check("bath: more bubbles keep coming", await T._wait_for(func(): return bb.made > n0, 6.0))

	# --- jump into one: hovering at jump height, standing under it isn't enough
	_still(bb)
	T.tp(here + Vector3(0, 0.1, 0))
	await T._wait_for(func(): return p.is_on_floor(), 3.0)
	bb.score = 0
	bb.place(0, spot, false)
	bb.bubbles[0]["pos"] = Vector3(spot.x, float(bb.bubbles[0]["top"]), spot.z)
	await T.frames(6)
	T.check("bath: a hovering bubble is above Wren's head", bb.bubbles[0]["live"] and bb.score == 0)
	Input.action_press("jump")
	await T.frames(4)
	Input.action_release("jump")
	T.check("bath: jumping into a bubble pops it (+1)", await T._wait_for(func(): return bb.score == 1 and not bb.bubbles[0]["live"], 2.0), "score=%d" % bb.score)
	await T._wait_for(func(): return p.is_on_floor(), 3.0)

	# --- sword: the real attack button, bubble out of touching range
	if not Game.has("sword"):
		Game.give_item("sword", false)
	T.tp(here + Vector3(0, 0.1, 0))
	p.state = "normal"
	await T._wait_for(func(): return p.is_on_floor() and Game.can_act(), 3.0)
	await T.frames(4)
	_still(bb)
	var f: Vector3 = p._facing()
	bb.place(0, spot + f * 1.75, false)
	bb.bubbles[0]["top"] = spot.y + 1.2
	await T.frames(4)
	T.check("bath: near but not touching, no pop", bb.bubbles[0]["live"] and bb.score == 1, "score=%d" % bb.score)
	Input.action_press("attack")
	await T.frames(3)
	Input.action_release("attack")
	T.check("bath: a normal attack pops a bubble (+1)", await T._wait_for(func(): return bb.score == 2, 2.0), "score=%d state=%s" % [bb.score, p.state])
	bb.place(1, spot + Vector3(0, 0, 3.0), true)
	bb.pop(1)
	T.check("bath: a golden bubble is worth three", bb.score == 5, "score=%d" % bb.score)
	bb.pop(1)
	T.check("bath: a bubble only counts once", bb.score == 5)

	# --- couch co-op: helpers' jumps and swings add to the same score
	var co = Coop.ensure()
	co.allow_missing_pads = true
	var made: Array = []
	for d in [40, 41]:
		var h = co.claim(d)
		h.sim_on = true
		co.pick_confirm(h)
		made.append(h)
	await T.frames(4)
	_still(bb)
	T.tp(here + Vector3(0, 0.1, 0))
	T.check("bath: helpers count as players", bb.bodies().size() == 3, str(bb.bodies().size()))
	bb.score = 0
	var ha = made[0]
	ha.global_position = bb.to_global(_ground(T, bb, spot + Vector3(2.5, 0, 0)) + Vector3(0, 0.1, 0))
	ha.velocity = Vector3.ZERO
	await T._wait_for(func(): return ha.is_on_floor(), 3.0)
	var hl: Vector3 = bb.to_local(ha.global_position)
	bb.place(0, hl, false)
	bb.bubbles[0]["pos"] = Vector3(hl.x, float(bb.bubbles[0]["top"]), hl.z)
	await T.frames(2)
	ha.sim = {"jump": true}
	var ok_a: bool = await T._wait_for(func(): return bb.score >= 1, 2.0)
	ha.sim = {}
	T.check("bath: a helper's jump scores for everyone", ok_a and bb.score == 1, "score=%d" % bb.score)
	var hb = made[1]
	hb.global_position = bb.to_global(_ground(T, bb, spot + Vector3(-2.5, 0, 0)) + Vector3(0, 0.1, 0))
	hb.velocity = Vector3.ZERO
	await T._wait_for(func(): return hb.is_on_floor(), 3.0)
	var bl: Vector3 = bb.to_local(hb.global_position)
	var hf: Vector3 = hb._facing()
	_still(bb)
	bb.place(2, bl + Vector3(hf.x, 0, hf.z).normalized() * 1.95, true)
	bb.bubbles[2]["top"] = bl.y + 1.2
	await T.frames(2)
	T.check("bath: a helper beside a bubble doesn't pop it", bb.score == 1, "score=%d" % bb.score)
	hb.sim = {"attack": true}
	var ok_b: bool = await T._wait_for(func(): return bb.score >= 4, 2.0)
	hb.sim = {}
	T.check("bath: a helper's swing scores for everyone", ok_b and bb.score == 4, "score=%d" % bb.score)
	bb.place(3, bb.to_local(p.global_position), false)
	T.check("bath: Wren adds to the same score", await T._wait_for(func(): return bb.score == 5, 2.0), "score=%d" % bb.score)
	for h in made:
		co.remove(h)
	await T.frames(3)

	# --- nothing hurts
	p.invuln = 0.0
	var hp := Game.health
	bb.place(0, bb.to_local(p.global_position), false)
	await T.frames(6)
	T.check("bath: bubbles never hurt", not bb.bubbles[0]["live"] and Game.health == hp)
	p.invuln = 999.0

	# --- below the goal: no prize, best saved
	_still(bb)
	var rub: int = Game.glass
	bb.score = 9
	bb.left = 0.05
	await T._wait_for(func(): return bb.phase == "", 4.0)
	await T.idle()
	T.check("bath: short of the goal: results, best kept, no prize", MG.last_card == "results" and MG.last_title == "Bubble Bath" and bb.best() == 9 and not Game.flag("bb_won") and Game.glass == rub, "best=%d rub=%d/%d" % [bb.best(), Game.glass, rub])
	T.check("bath: score widget gone, bubbles gone", T.hud.timer_label.text == "" and bb.live_count() == 0 and not bb.is_physics_processing())

	# --- first win pays once; best only goes up
	bb.start()
	_still(bb)
	bb.score = bb.GOAL
	bb.left = 0.05
	await T._wait_for(func(): return bb.phase == "", 6.0)
	await T.idle()
	T.check("bath: first win pays %d rubies" % bb.REWARD, Game.flag("bb_won") and Game.glass == rub + bb.REWARD and Acts.done("bb_won"), "%d -> %d" % [rub, Game.glass])
	T.check("bath: new best called out", bb.best() == bb.GOAL and MG.last_lines.any(func(l): return str(l).begins_with("NEW BEST")), str(MG.last_lines))
	bb.start()
	_still(bb)
	bb.score = bb.GOAL + 1
	bb.left = 0.05
	await T._wait_for(func(): return bb.phase == "", 6.0)
	await T.idle()
	T.check("bath: a second win pays nothing more", Game.glass == rub + bb.REWARD and bb.best() == bb.GOAL + 1, "%d" % Game.glass)
	bb.start()
	_still(bb)
	bb.score = 2
	bb.left = 0.05
	await T._wait_for(func(): return bb.phase == "", 6.0)
	await T.idle()
	T.check("bath: a worse round keeps the best", bb.best() == bb.GOAL + 1)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.flags))
	T.check("bath: best survives the save file", int(saved.get("bb_best", 0)) == bb.GOAL + 1)

	# --- Play again / Leave (the real choice)
	MG.allow_retry = true
	bb.start()
	_still(bb)
	bb.left = 0.05
	T.answers = [0]
	var re: bool = await T._wait_for(func(): return bb.phase == "on" and bb.left > 10.0, 8.0)
	T.check("bath: 'Play again' starts a fresh round", re and bb.score == 0)
	_still(bb)
	bb.left = 0.05
	T.answers = [1]
	await T._wait_for(func(): return bb.phase == "", 6.0)
	await T.idle()
	await T.wait(0.5)
	T.check("bath: 'Leave' leaves", bb.phase == "" and Game.lock_count == 0)
	T.answers.clear()
	MG.allow_retry = false

	# --- sailing / walking off mid-game
	bb.start()
	await T.frames(2)
	T.tp(T.home.spawn_point() + Vector3(0, 0.5, 0))
	T.check("bath: leaving the island just stops it", await T._wait_for(func(): return bb.phase == "", 5.0) and T.hud.timer_label.text == "" and bb.best() == bb.GOAL + 1)
	MG.clear()
	await T.idle()
