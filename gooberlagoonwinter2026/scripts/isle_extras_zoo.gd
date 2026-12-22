extends "res://scripts/isle_extras.gd"
## Puddlewick Zoo extra: THE ESCAPE ARTISTS. Five animals have slipped out of
## their enclosures and are hiding around the island. Find each one and talk
## it into going home ({interact}). Keeper Pim gives hints. Side quest "xt_zoo".
## Flags: xt_zoo_<i> (sent home), sq_xt_zoo(_done), xt_zoo_paid.

## [name, kind, colour, scale, local pos, hint, excuse]
const RUNAWAYS := [
	["Waddles", "penguin", Color("2b2f45"), 0.6, Vector3(-50, 0, -30), "Waddles loves the cold, shady side of the island, out west past the octopus.", "I was NOT escaping. I was going for a very long walk in one direction. Fine. FINE."],
	["Lady Flapsworth", "flamingo", Color("ff9ec4"), 0.55, Vector3(46, 0, -38), "Lady Flapsworth went east, past the walruses. She thinks they're rude.", "One simply needed a change of scenery, darling. The scenery has been changed. I shall return."],
	["Pickles", "goat", Color("f2e1c4"), 0.6, Vector3(-46, 0, 34), "Pickles is near the otters, south-west, eating something he shouldn't. Probably a sign.", "Mmmeh. I ate a map. The map said 'You are here'. I WAS there. Now I'll go back."],
	["Speedy", "turtle", Color("5aa05a"), 0.6, Vector3(-30, 0, 50), "Speedy escaped three weeks ago. He's made it as far as the gift shop. Go easy on him.", "This... was... my... big... break...  ...okay... carry... me...?"],
	["Noodle", "capybara", Color("b08a5a"), 0.75, Vector3(10, 0, -58), "Noodle is somewhere behind the aquarium, at the very north. Probably asleep. Probably smiling.", "Oh, hello. I wasn't escaping. I was relaxing in a new location. It was very nice. Okay, let's go."],
]
const PIM := Vector3(8, 0, 53)


func build() -> void:
	var p := PIM + Vector3(0, G, 0)
	_npc("pim", "Keeper Pim", {"species": "human", "skin": Color("d9a37a"), "hair": Color("3a2a1a"), "shirt": Color("4f8a3a"), "pants": Color("c9a27a"), "hat": "sunhat", "hat_color": Color("c9a27a")}, p, _talk_pim)
	_sign(p + Vector3(2.6, 0, -0.6), "WANTED (Gently)", ["HAVE YOU SEEN THESE ANIMALS? Five residents are 'on holiday' without permission.", "Do NOT chase. Ask nicely. They respond well to manners. Except Pickles."], 200.0)
	for i in RUNAWAYS.size():
		var r: Array = RUNAWAYS[i]
		var a := Node3D.new()
		a.position = (r[4] as Vector3) + Vector3(0, G, 0)
		add_child(a)
		var m: Node3D = CM.animal(str(r[1]), r[2], float(r[3]), Color(0, 0, 0, 0), {})
		a.add_child(m)
		a.rotation.y = randf() * TAU
		bits["run%d" % i] = a
		bits["snap_run%d" % i] = a
		var ii := i
		_spot("run%d" % i, (r[4] as Vector3) + Vector3(0, G, 0), "Talk to %s" % r[0], func() -> void: await send_home(ii), func() -> bool: return not Game.flag("xt_zoo_%d" % ii), 2.6)
		a.visible = not Game.flag("xt_zoo_%d" % i)


func home_count() -> int:
	var n := 0
	for i in RUNAWAYS.size():
		if Game.flag("xt_zoo_%d" % i):
			n += 1
	return n


func _talk_pim() -> void:
	var n := home_count()
	if n >= RUNAWAYS.size():
		if not Game.flag("xt_zoo_paid"):
			await Game.say([["Keeper Pim", "All five, home and accounted for! Speedy even got a nap in. You're a natural zookeeper, Wren."], ["Keeper Pim", "Here: your pay, and the official WANTED poster, signed by all five. Pickles ate a corner of it. That's his signature."]])
			_pay(40, "xt_zoo_paid")
			Game.set_flag("sq_xt_zoo_done")
			await _trophy("xt_trophy_zoo", "Escape Artists Poster")
		else:
			await Game.say([["Keeper Pim", "Everybody's home. For now. Waddles keeps looking at the gate. I see you, Waddles."]])
		return
	if not Game.flag("sq_xt_zoo"):
		await Game.say([["Keeper Pim", "Oh thank goodness, a helper! Five of our animals have gone on what they call 'holiday' and I call 'escaping'."], ["Keeper Pim", "They're all still on the island. Find them and ask them to come home. Nicely! Here's where I'd look first:"]])
		Story.start_quest("xt_zoo")
	else:
		await Game.say([["Keeper Pim", "%d of five home! Still missing:" % n]])
	for i in RUNAWAYS.size():
		if not Game.flag("xt_zoo_%d" % i):
			await Game.say([["Keeper Pim", str(RUNAWAYS[i][5])]])
			break


func send_home(i: int) -> void:
	if Game.flag("xt_zoo_%d" % i):
		return
	var r: Array = RUNAWAYS[i]
	if not Game.flag("sq_xt_zoo"):
		Story.start_quest("xt_zoo")
	await Game.say([[str(r[0]), str(r[6])]])
	Game.set_flag("xt_zoo_%d" % i)
	Game.request_save()
	Sfx.play("pop")
	var a := bits["run%d" % i] as Node3D
	Fx.sparks(a.global_position + Vector3(0, 1.0, 0), Color("fff2a8"), 10)
	var tw := create_tween()
	tw.tween_property(a, "position:y", a.position.y + 1.2, 0.25)
	tw.tween_property(a, "scale", Vector3.ONE * 0.05, 0.25)
	tw.tween_callback(func() -> void: a.visible = false)
	var n := home_count()
	Game.hud.toast("%s is heading home! (%d/%d)" % [r[0], n, RUNAWAYS.size()], 3.0)
	if n >= RUNAWAYS.size():
		Game.hud.toast("All the escape artists are home! Tell Keeper Pim by the gate.", 4.0)


func tick(_delta: float) -> void:
	# runaways do a little guilty shuffle when Wren is close
	for i in RUNAWAYS.size():
		var a := bits["run%d" % i] as Node3D
		if a.visible and _near(a.position, 18.0):
			a.rotation.y += sin(t * 2.0 + i) * 0.02
