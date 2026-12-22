extends "res://scripts/isle_extras.gd"
## Veggie Survival Island extra: THE GREAT VEGGIE COOK-OFF. Chef Capo the
## travelling capybara runs a cooking contest judged by one vegetable from each
## tribe. Build a dish in four steps; every judge likes different things
## (Root: hearty, Leafy: fresh and green, Pod: spicy and colourful). Score 22+
## out of 30 to win. Flags: xt_cook_best, xt_cook_won.

const STATION := Vector3(-60, 0, 50)
const WIN := 22
const JUDGES := [["Judge Tater", "R", Color("c9a27a")], ["Judge Brock", "L", Color("4fa83d")], ["Judge Pepita", "P", Color("e0453a")]]
## [question, [[choice, {judge: points}, colour], ...]]
const COURSES := [
	["First, the base of the dish.", [["Mashed potato cloud", {"R": 4}, Color("f2e1c4")], ["Broccoli forest", {"L": 4}, Color("4fa83d")], ["Pea pod boats", {"P": 2, "L": 2}, Color("8fd45a")], ["Plain rice", {}, Color("fbf8f2")]]],
	["Now a sauce.", [["Tomato tango", {"P": 3, "R": 1}, Color("e0453a")], ["Cucumber cool-down", {"L": 3, "P": 1}, Color("bfe8a0")], ["Onion gravy", {"R": 3, "L": -1}, Color("8a5a35")], ["Ketchup from a bottle", {"P": -1, "R": -1}, Color("c0303a")]]],
	["Something crunchy on top.", [["Toasted corn", {"L": 2, "R": 2}, Color("ffd23f")], ["Radish crisps", {"R": 3, "P": 1}, Color("ff6f8f")], ["Chili pepper sprinkles", {"P": 4, "R": -1}, Color("ff4a2a")]]],
	["And the garnish!", [["Edible flowers", {"L": 1, "R": 1, "P": 2}, Color("ff8fd0")], ["One single heroic parsley", {"L": 3}, Color("2f8a2a")], ["Nothing. Let it speak for itself.", {"R": -1, "L": -1, "P": -1}, Color("fbf8f2")]]],
]
const LIKES := {
	"R": ["Hearty! Filling! This dish has ROOTS.", "Mm. Could use more potato. Everything could use more potato.", "Where is the earthiness? Where is the SOIL?"],
	"L": ["So fresh! So green! I feel photosynthesised.", "Nice, but I've seen greener. I've BEEN greener.", "This is beige. I am disappointed in beige."],
	"P": ["SPICY! COLOURFUL! My pod is POPPING!", "Tasty. Needs a little more zing. Zing is important.", "Bland! Bland bland bland. I'm going back in my pod."],
}


func build() -> void:
	var s := Node3D.new()
	s.position = STATION + Vector3(0, G, 0)
	add_child(s)
	bits["snap_station"] = s
	bits["station"] = s
	# a cook-off counter with a bubbling pot on a little fire
	Toon.box(s, Vector3(3.6, 1.0, 1.2), Color("a8743f"), Vector3(0, 0.5, 0))
	Toon.box(s, Vector3(3.8, 0.1, 1.4), Color("f7efdc"), Vector3(0, 1.05, 0), Vector3.ZERO, false)
	Toon.cyl(s, 0.5, 0.42, 0.6, Color("3a3a44"), Vector3(-1.1, 1.4, 0))
	var soup := Toon.cyl(s, 0.44, 0.44, 0.04, Color("e0913a"), Vector3(-1.1, 1.68, 0), Vector3.ZERO, false)
	bits["soup"] = soup
	var dish := Node3D.new()
	dish.position = Vector3(0.9, 1.12, 0)
	s.add_child(dish)
	Toon.cyl(dish, 0.5, 0.4, 0.08, Color("fbf8f2"), Vector3(0, 0.04, 0))
	bits["dish"] = dish
	var ban := Toon.sign_label(s, "GREAT VEGGIE COOK-OFF", Vector3(0, 3.0, -0.4), 56, Color("ffd23f"))
	ban.modulate = Color("ffd23f")
	for k in 7:
		Toon.box(s, Vector3(0.52, 0.5, 0.06), [Color("e0453a"), Color("4fa83d"), Color("ffd23f")][k % 3], Vector3(-1.56 + k * 0.52, 2.4, -0.5), Vector3(0, 0, 0), false)
	Toon.cyl(s, 0.05, 0.05, 2.6, Color("8a5a35"), Vector3(-1.9, 1.3, -0.5))
	Toon.cyl(s, 0.05, 0.05, 2.6, Color("8a5a35"), Vector3(1.9, 1.3, -0.5))
	# the three judges on a bench behind the counter
	for i in JUDGES.size():
		var j := Node3D.new()
		j.position = Vector3(-1.4 + i * 1.4, 0.0, -2.2)
		s.add_child(j)
		var c: Color = JUDGES[i][2]
		Toon.ball(j, 0.42, c, Vector3(0, 0.6, 0), Vector3(1.0, 1.25, 1.0))
		Toon.ball(j, 0.08, Color("161018"), Vector3(-0.14, 0.8, 0.38), Vector3.ONE, false)
		Toon.ball(j, 0.08, Color("161018"), Vector3(0.14, 0.8, 0.38), Vector3.ONE, false)
		Toon.box(j, Vector3(0.3, 0.06, 0.04), Color("161018"), Vector3(0, 0.56, 0.4), Vector3.ZERO, false)
		Toon.cyl(j, 0.05, 0.1, 0.4, Color("2f8a2a"), Vector3(0, 1.2, 0), Vector3.ZERO, false)
		var card := Toon.sign_label(j, "", Vector3(0, 1.8, 0.2), 54, Color("fbf8f2"))
		bits["card%d" % i] = card
		bits["judge%d" % i] = j
	_npc("capo", "Chef Capo", {"species": "capybara", "shirt": Color("fbf8f2"), "pants": Color("2b2f45"), "hat": "beanie", "hat_color": Color("fbf8f2"), "apron": Color("fbf8f2")}, STATION + Vector3(-2.6, G, 1.8), _talk_capo)


func _talk_capo() -> void:
	if busy():
		return
	var b := int(Game.flags.get("xt_cook_best", 0))
	await Game.say([["Chef Capo", "Bonjour-ish! I am Chef Capo. I travel the seas cooking for vegetables. Yes, it's awkward. We don't talk about it."] if b == 0 else ["Chef Capo", "Back in my kitchen! Your best is %d out of 30. Tater still talks about it." % b]])
	var c := await Game.ask("Chef Capo", "Enter the Great Veggie Cook-Off?", ["Let's cook!", "What do the judges like?", "Not now"])
	if c == 1:
		await Game.say([["Chef Capo", "Judge Tater, Root Tribe: hearty, filling, earthy. Judge Brock, Leafy Tribe: fresh and GREEN."], ["Chef Capo", "Judge Pepita, Pod Tribe: spicy and colourful. Please one, upset another. That's cooking. That's LIFE."]])
		return
	if c != 0:
		return
	await cook()


## Four Game.ask choices (one per course) build the dish; then the judges score.
func cook() -> void:
	_begin("cook", true)
	var dish := bits["dish"] as Node3D
	for k in range(dish.get_child_count() - 1, 0, -1):
		dish.get_child(k).queue_free()
	var pts := {"R": 3, "L": 3, "P": 3}
	for k in COURSES.size():
		var opts: Array = []
		for o in COURSES[k][1]:
			opts.append(str(o[0]))
		var ans: int = await Game.ask("Chef Capo", str(COURSES[k][0]), opts)
		var a := clampi(ans, 0, opts.size() - 1)
		var pick: Array = COURSES[k][1][a]
		var d: Dictionary = pick[1]
		for jk in d:
			pts[jk] = int(pts[jk]) + int(d[jk])
		Toon.ball(dish, 0.2 - k * 0.025, pick[2], Vector3(0, 0.15 + k * 0.12, 0), Vector3(1.5 - k * 0.2, 0.6, 1.5 - k * 0.2), false)
		Sfx.play("pop", 0.15)
	var total := 0
	var lines: Array = []
	for i in JUDGES.size():
		var jk: String = JUDGES[i][1]
		var sc := clampi(int(pts[jk]), 1, 10)
		total += sc
		(bits["card%d" % i] as Label3D).text = str(sc)
		var mood := 0 if sc >= 8 else (1 if sc >= 5 else 2)
		lines.append([str(JUDGES[i][0]), "%s  %d!" % [LIKES[jk][mood], sc]])
	await Game.say(lines)
	_finish()
	st["last"] = total
	if total > int(Game.flags.get("xt_cook_best", 0)):
		Game.flags["xt_cook_best"] = total
	for i in JUDGES.size():
		(bits["card%d" % i] as Label3D).text = ""
	if total >= WIN:
		if not Game.flag("xt_cook_won"):
			await Game.say([["Chef Capo", "%d out of 30! A WINNER! The vegetables have spoken, and for once they agree!" % total], ["Chef Capo", "The Golden Ladle is yours. Stir things with it. Stir them WELL."]])
			_pay(40, "xt_cook_won")
			await _trophy("xt_trophy_cook", "Golden Ladle")
		else:
			await Game.say([["Chef Capo", "%d! Magnifique. You could open a restaurant. For vegetables. Which is weird. Don't." % total]])
	else:
		await Game.say([["Chef Capo", "%d out of 30. You need %d to win! Try to please more than one judge at once." % [total, WIN]]])


func tick(_delta: float) -> void:
	var soup := bits["soup"] as Node3D
	soup.position.y = 1.68 + sin(t * 5.0) * 0.02
	if busy():
		for i in JUDGES.size():
			(bits["judge%d" % i] as Node3D).rotation.y = sin(t * 2.0 + i) * 0.25
