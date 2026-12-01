extends "res://scripts/isle_extras.gd"
## Fort Turtlebury extra: CORPORAL HONKWORTH'S CANNON GALLERY. The Honking
## Armada's practice cannon on the south beach. Five bullseye rafts bob out at sea; the barrel sweeps left
## and right, press {interact} to fire when it lines up. Ten glitter balls.
## Flags: xt_cannon_best, xt_cannon_ok (3+), xt_cannon_won (all five).

const CANNON := Vector3(-15, 0, 71)
const SHOTS := 10
## decoys: [bearing (rad, 0 = straight out to sea, +z), distance]
const DECOYS := [[-0.55, 24.0], [-0.22, 34.0], [0.05, 27.0], [0.32, 38.0], [0.6, 25.0]]
const SWEEP := 0.85


func build() -> void:
	var p := CANNON + Vector3(0, G, 0)
	_npc("gertie", "Corporal Honkworth", {"species": "bird", "fur": Color("fbfbf8"), "shirt": Color("6b3f8a"), "pants": Color("3b3348"), "hat": "bandana", "hat_color": Color("ffd23f")}, p + Vector3(-2.6, 0, -1.2), _talk_gertie)
	var c := Node3D.new()
	c.position = p
	add_child(c)
	Toon.box(c, Vector3(1.4, 0.5, 1.8), Color("8a5a35"), Vector3(0, 0.35, 0))
	for sx in [-0.75, 0.75]:
		for sz in [-0.6, 0.6]:
			Toon.cyl(c, 0.32, 0.32, 0.14, Color("6b4423"), Vector3(sx, 0.32, sz), Vector3(0, 0, 90))
	var barrel := Node3D.new()
	barrel.position = Vector3(0, 0.85, 0)
	c.add_child(barrel)
	Toon.cyl(barrel, 0.28, 0.36, 2.0, Color("3a4a5a"), Vector3(0, 0.1, 0.6), Vector3(80, 0, 0))
	Toon.cyl(barrel, 0.34, 0.34, 0.16, Color("ffd23f"), Vector3(0, 0.28, 1.55), Vector3(80, 0, 0), false)
	bits["barrel"] = barrel
	_spot("cannon", p + Vector3(0, 0.4, -1.6), "Fire the cannon", _use_cannon, Callable(), 2.4)
	_sign(p + Vector3(2.6, 0, -1.4), "Cannon Practice", ["ARMADA CANNON PRACTICE. Glitter only. Aim at the BULLSEYES, not the turtles. We are at war, but we are POLITE.", "The barrel sweeps. Press when it points at a bullseye. Ten shots, five bullseyes. No penalty for missing."], 200.0)
	var dec := Node3D.new()
	add_child(dec)
	bits["decoys"] = dec
	for i in DECOYS.size():
		var d := Node3D.new()
		d.position = _decoy_pos(i)
		dec.add_child(d)
		Toon.box(d, Vector3(1.8, 0.3, 1.8), Color("a8743f"), Vector3(0, 0.15, 0))
		Toon.cyl(d, 1.1, 1.1, 0.12, Color("fbf8f2"), Vector3(0, 1.4, 0), Vector3(90, 0, 0))
		Toon.cyl(d, 0.75, 0.75, 0.14, Color("e0453a"), Vector3(0, 1.4, 0.01), Vector3(90, 0, 0), false)
		Toon.cyl(d, 0.4, 0.4, 0.16, Color("fbf8f2"), Vector3(0, 1.4, 0.02), Vector3(90, 0, 0), false)
		Toon.cyl(d, 0.15, 0.15, 0.18, Color("e0453a"), Vector3(0, 1.4, 0.03), Vector3(90, 0, 0), false)
		Toon.box(d, Vector3(0.12, 1.0, 0.12), Color("8a5a35"), Vector3(0, 0.6, -0.1), Vector3.ZERO, false)
		d.rotation.y = atan2(CANNON.x - d.position.x, CANNON.z - d.position.z)
	_label("hud", p + Vector3(0, 3.2, 0), 56)


func _decoy_pos(i: int) -> Vector3:
	var a: float = DECOYS[i][0]
	var dist: float = DECOYS[i][1]
	return CANNON + Vector3(sin(a) * dist, 0.1, cos(a) * dist)


func _talk_gertie() -> void:
	if busy():
		return
	var b := int(Game.flags.get("xt_cannon_best", 0))
	await Game.say([["Corporal Honkworth", "HONK! Corporal Honkworth, Armada gunnery. Forty-one years of siege and I've never hit a turtle. Never WANTED to. Bullseyes only." if b == 0 else "Best so far: %d bullseyes. The bullseyes have started looking nervous." % b]])
	var c := await Game.ask("Corporal Honkworth", "Fancy some cannon practice? Ten shots, five bullseyes.", ["Load her up!", "Not now"])
	if c == 0:
		start_gallery()


func _use_cannon() -> void:
	if busy():
		return
	await _talk_gertie()


func start_gallery() -> void:
	var p := CANNON + Vector3(0, G, 0)
	Game.player.global_position = isle.to_global(p + Vector3(0, 0.6, -1.8))
	Game.player.velocity = Vector3.ZERO
	_begin("aim", true)
	st["shots"] = SHOTS
	st["hit"] = []
	st["aim"] = 0.0
	var dec := bits["decoys"] as Node3D
	for d in dec.get_children():
		(d as Node3D).visible = true
		(d as Node3D).scale = Vector3.ONE
	(bits["hud"] as Label3D).visible = true
	Game.hud.toast(Game.fmt("Press {interact} when the barrel points at a bullseye! ({cancel} to stop)"), 3.5)


func tick(delta: float) -> void:
	var dec := bits["decoys"] as Node3D
	for i in dec.get_child_count():
		(dec.get_child(i) as Node3D).position.y = 0.1 + sin(t * 1.4 + i) * 0.15
	var ph := str(st["phase"])
	if ph == "":
		return
	if ph == "aim":
		st["pt"] = float(st["pt"]) + delta
		st["aim"] = sin(float(st["pt"]) * 1.3) * SWEEP
	(bits["barrel"] as Node3D).rotation.y = float(st["aim"])
	var hud := bits["hud"] as Label3D
	hud.text = "Shots: %d   Bullseyes: %d/5" % [int(st["shots"]), (st["hit"] as Array).size()]
	_set_timer("CANNON  %d/5  shots left %d" % [(st["hit"] as Array).size(), int(st["shots"])])
	if ph != "aim" or float(st["pt"]) < 0.5:
		return   # (ignore the button press that closed the dialog)
	if Game.pressed("cancel"):
		end_gallery(true)
		return
	if Game.pressed("interact") or Game.pressed("attack") or Game.pressed("confirm"):
		fire(float(st["aim"]))


## Which standing decoy a shot at bearing `aim` hits (-1 = splash).
func hit_index(aim: float) -> int:
	var best := -1
	var bd := 99.0
	for i in DECOYS.size():
		if i in (st.get("hit", []) as Array):
			continue
		var tol := atan(1.3 / float(DECOYS[i][1]))
		var d := absf(aim - float(DECOYS[i][0]))
		if d < tol and d < bd:
			bd = d
			best = i
	return best


func fire(aim: float) -> void:
	if str(st["phase"]) != "aim" or int(st["shots"]) <= 0:
		return
	st["phase"] = "fly"
	st["aim"] = aim
	st["shots"] = int(st["shots"]) - 1
	var i := hit_index(aim)
	var p := CANNON + Vector3(0, G + 1.0, 0)
	var dist: float = DECOYS[i][1] if i >= 0 else 36.0
	var to := CANNON + Vector3(sin(aim) * dist, 0.6, cos(aim) * dist)
	Sfx.play("cannon_boom", 0.1, -4.0)
	Fx.dust(isle.to_global(p + Vector3(sin(aim), 0, cos(aim)) * 1.6), 8, Color("fff2a8"), 0.6)
	var ball := Toon.ball(self, 0.28, Color("ff8fd0"), p)
	ball.material_override = _glow(Color("ff8fd0"), 1.4)
	var dur := 0.7 * (0.2 if bool(st.get("fast", false)) else 1.0)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: ball.position = p.lerp(to, k) + Vector3(0, sin(k * PI) * 5.0, 0), 0.0, 1.0, dur)
	await tw.finished
	ball.queue_free()
	if i >= 0:
		(st["hit"] as Array).append(i)
		var d := (bits["decoys"] as Node3D).get_child(i) as Node3D
		Fx.sparks(d.global_position + Vector3(0, 1.0, 0), Color("ff8fd0"), 18)
		Sfx.play("score_ding")
		var tw2 := create_tween()
		tw2.tween_property(d, "scale", Vector3(1.0, 0.05, 1.0), 0.25)
		tw2.tween_callback(func() -> void: d.visible = false)
		Game.hud.toast("BULLSEYE!", 1.2)
	else:
		Fx.splash(isle.to_global(to))
		Sfx.play("splash_small")
	if str(st["phase"]) != "fly":
		return
	st["phase"] = "aim"
	if (st["hit"] as Array).size() >= DECOYS.size() or int(st["shots"]) <= 0:
		end_gallery()


func end_gallery(quit: bool = false) -> void:
	if str(st["phase"]) == "":
		return
	var n := (st["hit"] as Array).size()
	_finish()
	(bits["hud"] as Label3D).visible = false
	(bits["barrel"] as Node3D).rotation.y = 0.0
	if n > int(Game.flags.get("xt_cannon_best", 0)):
		Game.flags["xt_cannon_best"] = n
	if quit and n == 0:
		return
	await show_result(n)


func show_result(n: int) -> void:
	if n >= DECOYS.size():
		if not Game.flag("xt_cannon_won"):
			await Game.say([["Corporal Honkworth", "ALL FIVE?! Forty-one years and I've never seen the like! HONK! Take this, the Golden Glitter Ball. Polish it on Sundays."]])
			_pay(40, "xt_cannon_won")
			await _trophy("xt_trophy_cannon", "Golden Glitter Ball")
		else:
			await Game.say([["Corporal Honkworth", "Five for five, again! The bullseyes have filed a complaint."]])
	elif n >= 3:
		if not Game.flag("xt_cannon_ok"):
			await Game.say([["Corporal Honkworth", "%d bullseyes! Not bad for a landlubber. Here, rubies. Don't spend them on cannonballs." % n]])
			_pay(15, "xt_cannon_ok")
		else:
			await Game.say([["Corporal Honkworth", "%d! Fire as the barrel slows at the ends of its swing, it's easier to line up." % n]])
	else:
		await Game.say([["Corporal Honkworth", "%d bullseye%s. The sea is VERY glittery now. Try waiting for the barrel to line up, then press." % [n, "" if n == 1 else "s"]]])
