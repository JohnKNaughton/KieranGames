extends RefCounted
## Checks for the Brain Sprouts! quiz show (trivia_show.gd) and the
## content_*.gd extras. Driven from side_steps.gd:
##   await preload("res://scripts/trivia_steps.gd").run(T)

const Story = preload("res://scripts/story.gd")
const Q = preload("res://scripts/trivia_questions.gd")


static func run(T) -> void:
	var w = T.world
	var vi = w.veggie_isle if "veggie_isle" in w else null
	var tv = vi.trivia if vi and "trivia" in vi else null
	T.check("trivia: stage built (host, 2 teams, fans, gong, board)", tv != null and tv.host != null and tv.members["root"].size() == 2 and tv.members["pod"].size() == 2 and tv.fans["root"].size() >= 3 and tv.fans["pod"].size() >= 3 and tv.gong != null and tv.board_score != null)
	if tv == null:
		return
	# question bank: 30+, every right answer unique among its options
	var bank_ok: bool = Q.QUESTIONS.size() >= 30
	for q in Q.QUESTIONS:
		var opts: Array = q.slice(1)
		var uniq := {}
		for o in opts:
			uniq[o] = true
		if opts.size() < 3 or uniq.size() != opts.size():
			bank_ok = false
	var sh: Array = tv.shuffled(Q.QUESTIONS[0])
	T.check("trivia: 30+ questions, shuffled options keep the answer", bank_ok and sh[0][sh[1]] == Q.QUESTIONS[0][1], "%d questions" % Q.QUESTIONS.size())
	# stage floor is solid
	var sp: Vector3 = vi.to_global(tv._w(Vector3(0, 0, -0.9)))
	T.check("trivia: stage platform has collision", absf(T._ray_y(sp) - (vi.global_position.y + tv.top_y)) < 0.4, "%.2f vs %.2f" % [T._ray_y(sp), vi.global_position.y + tv.top_y])
	# ambient AI rounds score
	tv._reset_scores()
	var tm: String = tv.ai_round(true)
	var tm2: String = tv.ai_round(false)
	T.check("trivia: AI rounds score (right +1, wrong +0)", int(tv.score[tm]) >= 1 and int(tv.score["root"]) + int(tv.score["pod"]) == 1 and tm2 != "", "%s" % str(tv.score))
	T.check("trivia: question shows on the board", str(tv.board_q.text).begins_with("Q"))
	# ambient loop runs on its own while Wren is nearby
	T.tp(vi.to_global(tv._w(Vector3(0, 0, 9.0))) + Vector3(0, 0.6, 0))
	var r0: int = tv.ai_rounds
	tv.phase = "idle"
	tv.phase_t = 0.0
	var ran: bool = await T._wait_for(func(): return tv.ai_rounds > r0, 9.0)
	var lpw: Vector3 = vi.to_local(T.player.global_position)
	T.check("trivia: AI teams play rounds ambiently", ran, "phase=%s t=%.2f playing=%s d=%.1f ts=%.2f paused=%s rounds=%d/%d" % [tv.phase, tv.phase_t, tv.wren_playing, Vector2(lpw.x - tv.SPOT.x, lpw.z - tv.SPOT.y).length(), Engine.time_scale, T.get_tree().paused, tv.ai_rounds, r0])
	# Wren joins and wins (always answers right; the AI never buzzes first)
	var sh0: int = Story.shards()
	T.near(tv.host, Vector3(0, 0.3, 1.2))
	await T.frames(2)
	tv.ai_buzz_override = 0.0
	tv.on_question = func(i: int) -> void: T.answers = [i]
	T.answers = [0]
	tv.host.interact()
	var joined: bool = await T._wait_for(func(): return tv.wren_playing, 6.0)
	var pod: Vector3 = vi.to_global(tv._w(Vector3(0, 0.6, -0.9)))
	T.check("trivia: Wren joins at the guest podium", joined and str(tv.guest_sign.text) == "WREN" and T.player.global_position.distance_to(pod) < 1.5, "%s vs %s" % [str(T.player.global_position), str(pod)])
	var done: bool = await T._wait_for(func(): return not tv.wren_playing, 60.0)
	await T.idle()
	tv.on_question = Callable()
	tv.ai_buzz_override = -1.0
	T.check("trivia: Wren answers 3 right and wins", done and tv.wren_wins >= 1, "wins=%d score=%s" % [tv.wren_wins, str(tv.score)])
	T.check("trivia: first win -> Gem Shard + quest done", Game.flag("shard_trivia") and Story.shards() == sh0 + 1 and Story.quest_state("trivia") == "done")
	# a rematch pays sea glass, and a wrong answer doesn't score
	var g0: int = Game.glass
	tv.ai_buzz_override = 0.0
	tv.on_question = func(i: int) -> void: T.answers = [i]
	T.answers = [0]
	tv.host.interact()
	await T._wait_for(func(): return tv.wren_playing, 6.0)
	await T._wait_for(func(): return not tv.wren_playing, 60.0)
	await T.idle()
	tv.on_question = Callable()
	tv.ai_buzz_override = -1.0
	T.check("trivia: rematch win pays rubies", Game.glass >= g0 + 25 and Story.shards() == sh0 + 1, "%d -> %d" % [g0, Game.glass])
	T.check("journal: Brain Sprouts! listed", Story.side_quests().any(func(q): return q["id"] == "trivia" and q["state"] == "done"))
	T.answers = []
	await _content_steps(T, vi)


## content_quests.gd: The Heirloom Seeds + Hot Sauce Diplomacy.
static func _content_steps(T, vi) -> void:
	var C = vi.content if "content" in vi else null
	T.check("content: quests set up (Granny + Paprika hooked)", C != null and C.granny != null and C.paprika != null)
	if C == null or C.granny == null:
		return
	var placed: Array = C.seeds.filter(func(x): return x != null and is_instance_valid(x))
	T.check("seeds: six seeds placed on five islands", placed.size() == C.SEEDS.size(), "%d" % placed.size())
	var ground_ok := true
	var bad := ""
	for sd in placed:
		var at: Vector3 = sd.global_position
		var rq := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), at - Vector3(0, 4.0, 0), 1)
		var hit: Dictionary = T.player.get_world_3d().direct_space_state.intersect_ray(rq)
		var gy: float = hit.position.y if hit else -99.0
		if absf(gy - sd.global_position.y) > 1.2:
			ground_ok = false
			bad += " #%d(%.1f vs %.1f)" % [sd.idx, sd.global_position.y, gy]
	T.check("seeds: each sits on the ground", ground_ok, bad)
	T.near(C.granny, Vector3(0, 0.3, 1.6))
	await T.frames(2)
	T.check("seeds: Granny Allium starts the quest", await T.talk(C.granny) and Story.quest_state("seeds") == "active")
	for sd in placed:
		T.tp(sd.global_position + Vector3(0, 0.5, 1.0))
		await T.frames(2)
		sd.interact()
		await T.wait(0.5)
		await T.idle()
	T.check("seeds: all six picked up", C.found() == C.SEEDS.size() and C.granny.important, "%d" % C.found())
	var sh0: int = Story.shards()
	T.near(C.granny, Vector3(0, 0.3, 1.6))
	await T.frames(2)
	T.check("seeds: Granny's reward (shard + garden)", await T.talk(C.granny) and Game.flag("shard_seeds") and Story.shards() == sh0 + 1 and C.garden != null and Story.quest_state("seeds") == "done")
	# Hot Sauce Diplomacy
	T.near(C.paprika, Vector3(0, 0.3, 1.6))
	await T.frames(2)
	T.check("sauce: Paprika hands over the hot sauce", await T.talk(C.paprika) and Game.flag("sauce_carry") and Story.quest_state("sauce") == "active")
	var rs = T.world.volley.resort if T.world.volley else null
	var tony = null
	if rs:
		for g in rs.guests:
			if "prompt" in g and str(g.prompt).contains("Tiki Tony"):
				tony = g
	T.check("sauce: Tiki Tony found", tony != null)
	if tony == null:
		return
	T.near(tony, Vector3(0, 0.3, 0.6))
	await T.frames(2)
	T.check("sauce: Tony tastes it", await T.talk(tony) and Game.flag("sauce_tony") and not Game.flag("sauce_carry"))
	var g0: int = Game.glass
	T.near(C.paprika, Vector3(0, 0.3, 1.6))
	await T.frames(2)
	T.check("sauce: report back to Paprika (+60)", await T.talk(C.paprika) and Story.quest_state("sauce") == "done" and Game.glass == g0 + 60)
	var ids: Array = Story.side_quests().map(func(q): return q["id"])
	T.check("journal + completion: new quests counted", "seeds" in ids and "sauce" in ids and "trivia" in ids and Story.SIDE_QUESTS.size() == (Story.completion()["parts"] as Array).filter(func(p): return p["label"] == "Side quests")[0]["total"])
