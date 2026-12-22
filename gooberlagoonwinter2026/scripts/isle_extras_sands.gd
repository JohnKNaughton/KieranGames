extends "res://scripts/isle_extras.gd"
## Spike Sands extra: CLICKY'S TREASURE DIG. Beachcomber Bea lends you Clicky,
## a crab who beeps like a metal detector: the closer the buried treasure, the
## faster he beeps (and the redder he glows). When he goes bananas, dig
## ({interact}). Six treasures; side quest "xt_dig".
## Flags: xt_dig_<i> (dug), xt_dig_on (Clicky lent), sq_xt_dig(_done).

const LOOT := [
	["an old boot", 1, "It's an old boot. Clicky is very proud of it. Don't tell him."],
	["a bottle cap", 5, "A shiny bottle cap! Worth five rubies to a collector. Bea is a collector."],
	["a little ruby pouch", 15, "A pouch of rubies! Someone's lost holiday money. Finders keepers, says Bea."],
	["a rusty anchor badge", 10, "A rusty anchor badge. Says 'WORLD'S OKAYEST SAILOR'. Lovely."],
	["a golden spoon", 15, "A golden spoon! For very fancy soup. Or very fancy digging."],
	["a captain's pocket watch", 25, "A captain's pocket watch, still ticking! Bea says it's the best find in years."],
]
const SPOTS := [Vector3(-44, 0, -36), Vector3(46, 0, -36), Vector3(-54, 0, 4), Vector3(54, 0, 16), Vector3(-28, 0, 52), Vector3(20, 0, -52)]
const BEA := Vector3(36, 0, 40)
const DIG_R := 2.2


func build() -> void:
	var p := BEA + Vector3(0, G, 0)
	_npc("bea", "Beachcomber Bea", {"species": "otter", "shirt": Color("f2a93b"), "pants": Color("3f6fd9"), "hat": "sunhat", "hat_color": Color("f7efdc")}, p, _talk_bea)
	# Bea's beach hut: a striped windbreak, a bucket and a spade
	for k in 5:
		Toon.box(self, Vector3(0.9, 1.4, 0.06), Color("e0453a") if k % 2 == 0 else Color("fbf8f2"), p + Vector3(-1.8 + k * 0.9, 0.7, -1.6), Vector3(0, (k - 2) * 8.0, 0))
	Toon.cyl(self, 0.28, 0.22, 0.4, Color("3f9be0"), p + Vector3(1.4, 0.2, 0.4))
	Toon.box(self, Vector3(0.1, 1.0, 0.1), Color("8a5a35"), p + Vector3(1.9, 0.6, -0.2), Vector3(0, 0, 14))
	Toon.box(self, Vector3(0.36, 0.42, 0.05), Color("9aa3ad"), p + Vector3(2.05, 0.15, -0.2), Vector3(0, 0, 14))
	_sign(p + Vector3(-3.2, 0, 0.8), "Clicky's Treasure Dig", ["BEACHCOMBER BEA: CRAB-ASSISTED TREASURE HUNTING. Ask for Clicky.", "Faster beeps = closer treasure. When Clicky dances, DIG.", "Six treasures are buried on Spike Sands. Volleyballs don't count."], 160.0)
	# Clicky: a little red crab with a dish antenna
	var c := Node3D.new()
	c.position = p + Vector3(0.9, 0, 0.9)
	add_child(c)
	bits["clicky"] = c
	var body := Toon.ball(c, 0.3, Color("e0553a"), Vector3(0, 0.25, 0), Vector3(1.3, 0.7, 1.0))
	bits["clicky_body"] = body
	for sx in [-1.0, 1.0]:
		Toon.ball(c, 0.12, Color("e0553a"), Vector3(0.42 * sx, 0.3, 0.2), Vector3(1.0, 0.7, 1.2))
		Toon.cyl(c, 0.025, 0.025, 0.25, Color("c0453a"), Vector3(0.1 * sx, 0.5, 0.12), Vector3.ZERO, false)
		Toon.ball(c, 0.07, Color("fbf8f2"), Vector3(0.1 * sx, 0.63, 0.12), Vector3.ONE, false)
		Toon.ball(c, 0.035, Color("161018"), Vector3(0.1 * sx, 0.64, 0.18), Vector3.ONE, false)
	Toon.cyl(c, 0.02, 0.02, 0.4, Color("9aa3ad"), Vector3(0, 0.6, -0.1), Vector3.ZERO, false)
	Toon.cyl(c, 0.18, 0.04, 0.06, Color("c9d2db"), Vector3(0, 0.82, -0.1), Vector3(-30, 0, 0), false)
	var beep := Toon.sign_label(c, "", Vector3(0, 1.4, 0), 48, Color("fff2a8"))
	bits["beep"] = beep
	bits["snap_clicky"] = c
	st["beep_t"] = 0.0
	for i in SPOTS.size():
		var ii := i
		_spot("dig%d" % i, SPOTS[i] + Vector3(0, G, 0), "Dig here", func() -> void: await dig(ii), func() -> bool: return _can_dig(ii), DIG_R)
	if Game.flag("xt_dig_on"):
		st["hunt"] = true


func dug_count() -> int:
	var n := 0
	for i in SPOTS.size():
		if Game.flag("xt_dig_%d" % i):
			n += 1
	return n


func _can_dig(i: int) -> bool:
	return bool(st.get("hunt", false)) and not Game.flag("xt_dig_%d" % i)


func _nearest() -> int:
	var best := -1
	var bd := 1e9
	var q := _ploc()
	for i in SPOTS.size():
		if Game.flag("xt_dig_%d" % i):
			continue
		var d := Vector2(q.x - SPOTS[i].x, q.z - SPOTS[i].z).length()
		if d < bd:
			bd = d
			best = i
	st["near_d"] = bd
	return best


func _talk_bea() -> void:
	var n := dug_count()
	if n >= SPOTS.size():
		await Game.say([["Beachcomber Bea", "All six! You and Clicky are the best beachcombing team since me and Clicky. Come back any time, he likes you."]])
		return
	if not bool(st.get("hunt", false)):
		await Game.say([["Beachcomber Bea", "Ahoy! I'm Bea. This is Clicky. Clicky is a crab, but ALSO a metal detector. Long story. Mostly about a radio."], ["Beachcomber Bea", "Take him for a walk. He beeps faster near buried treasure. When he does his little dance, dig! There are six on this beach."]])
		st["hunt"] = true
		Game.set_flag("xt_dig_on")
		Story.start_quest("xt_dig")
		Game.request_save()
		return
	await Game.say([["Beachcomber Bea", "%d of six found! Clicky's beeping is the best guide. Fast beeps mean warm, slow beeps mean cold. Like my tea." % n]])


func tick(delta: float) -> void:
	var c := bits["clicky"] as Node3D
	if not bool(st.get("hunt", false)) or dug_count() >= SPOTS.size():
		(bits["beep"] as Label3D).text = ""
		return
	# Clicky scuttles along beside Wren
	var target := _ploc() + Vector3(0.9, 0, 0.9)
	var d := Vector2(target.x - c.position.x, target.z - c.position.z)
	if d.length() > 0.4:
		var step := minf(d.length(), maxf(5.0, d.length() * 2.0) * delta)
		var dir := d.normalized()
		c.position.x += dir.x * step
		c.position.z += dir.y * step
		c.rotation.y = atan2(dir.x, dir.y) + PI * 0.5
		c.position.y = lerpf(c.position.y, ground_y(c.position, c.position.y), minf(1.0, delta * 10.0))
	if d.length() > 30.0:
		c.position = target
	var i := _nearest()
	if i < 0:
		return
	var nd: float = st["near_d"]
	var gap := clampf(nd / 14.0, 0.12, 2.2)
	st["beep_t"] = float(st["beep_t"]) + delta
	var body := bits["clicky_body"] as Node3D
	if nd < DIG_R:
		(bits["beep"] as Label3D).text = "BEEPBEEPBEEP!"
		c.rotation.y += delta * 9.0
		if float(st["beep_t"]) > 0.15:
			st["beep_t"] = 0.0
			Sfx.play("blip", 0.2, -8.0)
		return
	if float(st["beep_t"]) > gap:
		st["beep_t"] = 0.0
		Sfx.play("blip", 0.05, -10.0 + clampf(10.0 - nd * 0.3, 0.0, 8.0))
		(bits["beep"] as Label3D).text = "beep!" if nd > 12.0 else "BEEP!"
		var tw := create_tween()
		tw.tween_property(body, "scale", Vector3(1.4, 0.55, 1.1), 0.06)
		tw.tween_property(body, "scale", Vector3(1.3, 0.7, 1.0), 0.1)
	elif float(st["beep_t"]) > 0.25:
		(bits["beep"] as Label3D).text = ""


func dig(i: int) -> void:
	if not _can_dig(i):
		return
	Game.set_flag("xt_dig_%d" % i)
	var at: Vector3 = (spots["dig%d" % i] as Node3D).global_position
	Fx.dust(at, 16, Color("efe3c8"), 0.8)
	Sfx.play("chest")
	# a sandy mound where you dug
	Toon.ball(self, 0.5, Color("e9d6a0"), isle.to_local(at) + Vector3(0.8, -0.1, 0), Vector3(1.4, 0.4, 1.2))
	var l: Array = LOOT[dug_count() - 1]
	await Game.say([["Clicky", "Click! Click-click!"], ["★ Treasure!", "You dug up %s! %s" % [l[0], l[2]]]])
	_pay(int(l[1]))
	if dug_count() >= SPOTS.size():
		Game.set_flag("sq_xt_dig_done")
		await Game.say([["Clicky", "CLICK CLICK CLICK CLICK!"], ["Beachcomber Bea", "(from across the beach) THAT'S ALL SIX! Clicky, you magnificent crab! Keep the treasure chest, Wren, it's for you!"]])
		await _trophy("xt_trophy_dig", "Beachcomber's Treasure Chest")
		st["hunt"] = false
		var c := bits["clicky"] as Node3D
		c.position = BEA + Vector3(0.9, G, 0.9)
