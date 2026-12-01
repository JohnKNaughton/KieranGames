extends Node3D
## Barnacle's Naval Yard: a little dry dock on Windmere's west shore, just
## south of Dulcie's Dock. Bo Barnacle the shipwright sells Old Rudder's
## upgrades for rubies (ship_upgrades.gd has the prices and the parts).
## windmere.gd builds it: NavalYard.new() at local (-112, 0, 30), facing the sea (-x).

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const NPCScript = preload("res://scripts/npc.gd")
const Ship = preload("res://scripts/ship_upgrades.gd")

const G := 2.2
const WOOD := Color("a8743f")
const DARK := Color("6b4423")
const ROPE := Color("e2cf9c")

var bo                      # the shipwright NPC
var t := 0.0
var hook: Node3D

const WEAPONS := ["cannon", "harpoon", "broadside"]
const REFITS := ["sails", "hull", "lantern", "nest", "horn"]


func build() -> void:
	# local frame: +x inland (east), -x out to sea (west)
	# the slipway: a wide plank ramp running down the beach into the water
	Toon.solid_box(self, Vector3(26.0, 0.4, 9.0), WOOD, Vector3(-10.0, 0.2, 0), Vector3(0, 0, 4.5))
	for s in [-1.0, 1.0]:
		# stone walls either side of the dock, stepping down to the sea
		Toon.solid_box(self, Vector3(24.0, 2.6, 1.4), Color("b9b2a3"), Vector3(-9.0, 0.3, 5.2 * s))
		for k in 4:
			Toon.cyl(self, 0.28, 0.32, 4.6, DARK, Vector3(-3.0 - k * 6.0, 0.6, 5.2 * s))
	# a half-built hull on the cradle: keel + ribs (it's for "a very important customer")
	Toon.box(self, Vector3(9.0, 0.35, 0.4), DARK, Vector3(-6.0, 1.6, 0), Vector3(0, 0, 4.5))
	for k in 6:
		var x := -9.6 + k * 1.45
		var y := 1.6 + (x + 6.0) * 0.078
		for s in [-1.0, 1.0]:
			Toon.box(self, Vector3(0.22, 2.2, 0.22), WOOD.lightened(0.1), Vector3(x, y + 0.8, 1.05 * s), Vector3(22.0 * s, 0, 0))
	for s in [-1.0, 1.0]:
		Toon.box(self, Vector3(1.2, 1.0, 0.5), DARK, Vector3(-5.0, 1.2, 1.4 * s))
	# the crane: an A-frame with a swinging hook
	for s in [-1.0, 1.0]:
		Toon.cyl(self, 0.18, 0.22, 8.0, DARK, Vector3(2.0, G + 3.6, 3.6 + 0.9 * s), Vector3(12.0 * s, 0, 0))
	Toon.cyl(self, 0.16, 0.16, 7.5, DARK, Vector3(-1.2, G + 7.4, 3.6), Vector3(0, 0, 90))
	hook = Node3D.new()
	hook.position = Vector3(-4.4, G + 7.3, 3.6)
	add_child(hook)
	Toon.cyl(hook, 0.03, 0.03, 3.0, ROPE, Vector3(0, -1.5, 0), Vector3.ZERO, false, 4)
	Toon.cyl(hook, 0.12, 0.12, 0.5, Color("4a4f5e"), Vector3(0, -3.1, 0), Vector3(0, 0, 90), true, 8)
	# workshop shed on the grass with a striped awning
	Toon.house(self, Vector3(9.0, G, -7.0), 7, 6, 4.2, Color("f2e1c4"), Color("2b4a8a"), 90)
	Toon.box(self, Vector3(4.6, 0.12, 2.2), Color("e0453a"), Vector3(4.0, G + 3.0, -1.6), Vector3(14, 0, 0), false)
	# workbench, a barrel of nails, a display cannon and a stack of planks
	Toon.solid_box(self, Vector3(3.0, 1.0, 1.2), WOOD, Vector3(4.5, G + 0.5, 1.4))
	Toon.box(self, Vector3(0.5, 0.2, 0.2), Color("8a8f99"), Vector3(4.0, G + 1.1, 1.4))
	Toon.cyl(self, 0.45, 0.4, 1.0, Color("b5793e"), Vector3(6.4, G + 0.5, 3.4))
	Toon.cyl(self, 0.15, 0.2, 1.1, Color("e0b04a"), Vector3(5.0, G + 0.75, -2.6), Vector3(90, 30, 0))
	Toon.box(self, Vector3(0.7, 0.35, 0.8), Color("b2372f"), Vector3(5.0, G + 0.2, -2.6))
	for k in 4:
		Toon.box(self, Vector3(4.0, 0.16, 0.5), WOOD.lightened(0.05 * k), Vector3(7.0, G + 0.1 + k * 0.17, 5.6), Vector3(0, k * 6.0, 0))
	# little bunting between the crane and the shed
	for k in 7:
		var c: Color = [Color("e0453a"), Color("ffd23f"), Color("3f6fd9")][k % 3]
		Toon.box(self, Vector3(0.05, 0.45, 0.4), c, Vector3(2.0 + k * 1.0, G + 5.0 + absf(k - 3.0) * 0.12, 3.6 - k * 0.9), Vector3(0, 45, 0), false)
	Toon.sign_label(self, "Barnacle's Naval Yard", Vector3(4.0, G + 5.2, -1.0), 54, Color("ffd23f"))
	PropsScript.signpost(self, Vector3(2.5, G, -4.0), "Naval Yard", [
		"BARNACLE'S NAVAL YARD - est. last Tuesday",
		"Cannons! Harpoons! Fancy sails! Paid in rubies, fitted while you wait.",
		"No refunds. No krakens. No exceptions.",
	], 90)
	var look := {"skin": Color("c98b5e"), "shirt": Color("3f6fd9"), "pants": Color("4a3a2a"), "hair": Color("e8e2d0"), "hair_style": "short", "beard": Color("e8e2d0"), "hat": "captain", "hat_color": Color("2b2f45"), "apron": Color("8a5a30"), "wide": 1.15}
	bo = NPCScript.new()
	bo.npc_name = "Bo Barnacle"
	bo.look = look
	bo.on_talk = talk
	bo.position = Vector3(1.6, G, 1.0)   # in front of the workbench (x 3..6)
	bo.important = not Game.flag("met_bo")
	add_child(bo)
	var work := Node3D.new()   # shipwright hammering + sawing at the cradle (ambience_world EMIT_GROUPS)
	work.position = Vector3(-6.0, 1.8, 0)
	work.add_to_group("audio_hammer")
	add_child(work)


func _process(delta: float) -> void:
	t += delta
	if hook:
		hook.rotation.z = sin(t * 0.9) * 0.08


func talk() -> void:
	if not Game.flag("met_bo"):
		Game.set_flag("met_bo")
		bo.important = false
		await Game.say([
			["Bo Barnacle", "Ahoy! Bo Barnacle, shipwright. Is that OLD RUDDER? I haven't seen that hull since your grandpa scraped it off a reef!"],
			["Old Rudder (from the dock)", "I was NOT scraped. I was GENTLY RECOVERED."],
			["Bo Barnacle", "Bring me rubies and I'll bolt things on him. Cannons. Sails. A nice horn. He'll hate all of it."],
			["Old Rudder (from the dock)", "...Will it be a SHINY horn?"],
		])
	while true:
		var r: int = await Game.ask("Bo Barnacle", _hello(), ["Weapons", "Ship refits", "Sail colours", "Chat", "Leave"])
		match r:
			0:
				if not await _menu(WEAPONS, "Weapons! Every boat needs a bit of BOOM."):
					continue
			1:
				if not await _menu(REFITS, "Refits! Make him faster, tougher, shinier."):
					continue
			2:
				await _sails()
				continue
			3:
				await Game.say([["Bo Barnacle", _chat()]])
				continue
			_:
				Game.say([["Bo Barnacle", ["Fair winds! Mind the rocks. And the gulls. And the other rocks.", "Come back when your pockets clink!", "Tell Old Rudder I said he looks very... sturdy."].pick_random()]])
		return


func _hello() -> String:
	return "What'll it be, captain? You've got %s." % Game.cur(Game.glass)


func _chat() -> String:
	var lines := [
		"The cannon fires with {attack} while you're sailing. Rocks, crates, mines... if it's rude, it's a target.",
		"A Crow's Nest lets you spot treasure chests on your Sea Chart. Very handy. Very high. I don't go up there.",
		"Swift Canvas! Twenty-five percent faster. Thirty if you shout. ...No, it's twenty-five.",
		"The Foghorn scares off gulls and nasties. Old Rudder honks it himself. He's been practising.",
		"Your grandpa Alder bought a horn off me once. Never paid. I'm not saying you owe me. I'm just SAYING.",
		"Every colour of sail keeps the rook on it. Rook painted that himself, you know. Wouldn't let anyone touch it.",
	]
	if Ship.owned("cannon") and not Ship.owned("broadside"):
		lines.append("Got the bow cannon? A Broadside Battery fires out BOTH sides with {sprint}. It's my masterpiece. It's 150 rubies.")
	return lines.pick_random()


## A sub-menu of upgrades. Returns true when the talk should end.
func _menu(ids: Array, intro: String) -> bool:
	var opts: Array = []
	for id in ids:
		var nm := Ship.title(id)
		if Ship.owned(id):
			opts.append(nm + "  (fitted)")
		elif Ship.requires(id) != "" and not Ship.owned(Ship.requires(id)):
			opts.append(nm + "  (needs %s)" % Ship.title(Ship.requires(id)))
		else:
			opts.append("%s - %s" % [nm, Game.cur(Ship.price(id))])
	opts.append("Back")
	var r: int = await Game.ask("Bo Barnacle", intro + " You've got %s." % Game.cur(Game.glass), opts)
	if r < 0 or r >= ids.size():
		return false
	var id: String = ids[r]
	var key := "ship_" + id
	var desc := str(Game.ITEMS[key][1]) if Game.ITEMS.has(key) else ""
	if Ship.owned(id):
		await Game.say([["Bo Barnacle", "Already bolted on! " + desc]])
		return false
	var need := Ship.requires(id)
	if need != "" and not Ship.owned(need):
		await Game.say([["Bo Barnacle", "Can't fit that without a %s first. Things go BOOM in the wrong order, see." % Ship.title(need)]])
		return false
	var cost := Ship.price(id)
	if Game.glass < cost:
		await Game.say([["Bo Barnacle", "That's %s, and you've got %d. Smash some crates! Shoot some barrels! Rubies are everywhere if you're rude enough." % [Game.cur(cost), Game.glass]]])
		return false
	var c: int = await Game.ask("Bo Barnacle", "%s: %s\nBuy it for %s?" % [Ship.title(id), desc, Game.cur(cost)], ["Buy it!", "Not yet"])
	if c != 0:
		return false
	Ship.buy(id)
	Sfx.play("chest", 0.03)
	Music.stinger("item_get")
	if Game.rig and Game.rig.has_method("shake"):
		Game.rig.shake(0.2)
	await Game.say([
		["Bo Barnacle", ["*CLANG* *BONK* *tighten*... done! Look at him go.", "Hammer, hammer, bolt, bolt... and a lick of paint. Beautiful!", "There. Fitted! Don't tell him I used glue."].pick_random()],
		["★ Ship upgrade!", "%s fitted to Old Rudder!\n%s\n(See it in Menu > Items, under SHIP.)" % [Ship.title(id), desc]],
		["Old Rudder (from the dock)", _crank_react(id)],
	])
	return true


func _crank_react(id: String) -> String:
	match id:
		"cannon":
			return "A CANNON? On my NOSE? ...I feel powerful. I feel DANGEROUS. Let's go bonk a rock."
		"harpoon":
			return "A harpoon. So now I'm a fishing boat. Wonderful. Fetch, Old Rudder. FETCH."
		"broadside":
			return "Cannons on BOTH cheeks. I'm basically a battleship now. Call me SIR."
		"sails":
			return "Ooh. Breezy. I feel ten years younger. Eleven, even."
		"hull":
			return "Iron bands! Hit me, sea! Go on! ...Gently, though."
		"lantern":
			return "Now everyone can see me at night. As they should."
		"nest":
			return "There's a BARREL on my MAST. If a seagull lives in it, I'm sinking on purpose."
		"horn":
			return "BWAAAMP! ...Oh, that's lovely. That's my voice now."
	return "Hmph. Fine. It's fine. I love it."


func _sails() -> void:
	var ids: Array = Ship.SAILS.keys()
	var opts: Array = []
	for id in ids:
		var nm := str(Ship.SAILS[id][0])
		if Ship.sail_worn() == id:
			opts.append(nm + "  (flying now)")
		elif Ship.sail_owned(id):
			opts.append(nm + "  (owned)")
		else:
			opts.append("%s - %s" % [nm, Game.cur(Ship.price(id))])
	opts.append("Back")
	var r: int = await Game.ask("Bo Barnacle", "Fresh canvas! Every colour keeps Rook's emblem, don't you worry.", opts)
	if r < 0 or r >= ids.size():
		return
	var id: String = ids[r]
	if Ship.sail_worn() == id:
		await Game.say([["Bo Barnacle", "That one's flying right now! Lovely, isn't it?"]])
		return
	if not Ship.sail_owned(id) and Game.glass < Ship.price(id):
		await Game.say([["Bo Barnacle", "That's %s, sailor. Paint's not free. Neither am I." % Game.cur(Ship.price(id))]])
		return
	Ship.buy_sail(id)
	Sfx.play("sail", 0.05)
	await Game.say([["Bo Barnacle", "Up she goes! %s, with the rook front and centre." % str(Ship.SAILS[id][0])], ["Old Rudder (from the dock)", "Do I look... dashing? Don't answer that. I KNOW I do."]])
