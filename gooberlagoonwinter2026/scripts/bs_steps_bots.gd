extends RefCounted
## BOTS tests: the bot brain drives real bs_players through the fake-input path.
##   -- --steps=bots
## Full mission playtests live in scenes/bs_playtest.tscn (see bs_playtest.gd).

const Bot = preload("res://scripts/bs_bot.gd")


static func run(t) -> void:
	var main: Node = t.main
	await t.start(2, "easy", 0)
	var p0: Node3D = t.player(0)
	var p1: Node3D = t.player(1)
	t.ok(p0 != null and p1 != null, "bots: two players in the sandbox")
	if p0 == null or p1 == null:
		return
	var b0 = Bot.attach(main, p0)
	var b1 = Bot.attach(main, p1)
	var x0 := p0.global_position.x
	await t.wait_phys(120)
	var o: Dictionary = b0.last
	t.ok(o.has("move") and o["move"] is Vector2 and o.has("fire") and o.has("jump"), "bots: think() gives a BsInput-shaped Dictionary")
	t.ok(p0.global_position.x > x0 + 3.0, "bots: P1 bot walks right (%.1f -> %.1f)" % [x0, p0.global_position.x])
	t.ok(int(p0.shots) + int(p1.shots) > 0 or main.mission.live_foes() == 0, "bots: they shoot (%d shots)" % (int(p0.shots) + int(p1.shots)))
	var done: bool = await t.wait_until(func(): return str(main.state) == "clear", 60 * 240)
	t.ok(done, "bots: two bots clear the sandbox on their own (cam x %.0f, state %s)" % [float(main.cam.cx), main.state])
	b0.enabled = false
	b1.enabled = false
	b0.release()
	b1.release()
	b0.queue_free()
	b1.queue_free()
	await t.wait_phys(2)
