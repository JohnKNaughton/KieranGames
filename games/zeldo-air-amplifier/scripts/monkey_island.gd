extends Node3D
## Monkeyshine Isle (cell 0,3). Cheeky monkeys throw coconuts and snatch sea
## glass until you feed them a banana and NAME them (food names). Friends then
## sniff out hidden golden coconuts: small 1 pt, medium 3, big 10. Spend points
## with Queen Cocoletta on her coconut throne.
## Side quest "bandit": Bandit, a golden monkey, stole the Queen's crown. Catch
## him (he slips on his own banana peels) for the Monkey Crown hat + a Gem Shard.
## Rude monkeys throw banana peels (Wren slips) and snatch the hat she wears.
## Flags: mk_friend_<i>, mk_name_<i>, mk_coco_<i>, mk_points, mk_container,
## mk_hat_<i> (hat a monkey is holding), mk_bandit (caught).

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Story = preload("res://scripts/story.gd")
const Followers = preload("res://scripts/side_followers.gd")
const Cosmetics = preload("res://scripts/side_cosmetics.gd")
## One personality per monkey slot: [mood, quips]
const MOODS := [
	["show-off", ["Ook! (Backflip. It checks you saw. Another backflip.)", "Ook ook! (It wants you to watch it climb. Again.)"]],
	["poet", ["Ooo... (It stares at the sea, deep in thought.)", "Ook. (It hands you a leaf. It seems important.)"]],
	["grumpy", ["Hmph. (It follows you. It's not happy about it.)", "Ook. (A grumpy ook.)"]],
	["dramatic", ["OOOK! (It fakes a faint. Then peeks.)", "Eek! (It was a leaf. It's fine now.)"]],
	["foodie", ["Ook? (It sniffs your pockets for snacks.)", "Mmm-ook. (Still thinking about that banana.)"]],
	["sleepy", ["Ooo-ahh... (Big yawn.)", "...ook. (It nodded off on your foot.)"]],
]

const G := 2.0
const R := 56.0
const CELL := Vector2i(0, 3)
const NAMES := ["Rice", "Cheese", "Cherries", "Broccoli", "Mr. Pickles", "Dumpling", "Waffles", "Nacho", "Tofu", "Meatball", "Biscuit", "Turnip", "Gnocchi", "Pudding", "Sardine", "Pancake", "Noodle", "Pretzel", "Mochi", "Kumquat", "Burrito", "Crumpet", "Radish", "Taco"]
const FURS := [Color("8a5a2b"), Color("e0913a"), Color("8d8a99"), Color("4a2e1a"), Color("efe3c8"), Color("b8452f")]
const HATS := [Color("e0453a"), Color("ff8fd0"), Color("161018"), Color("3f6fd9"), Color("4fa83d"), Color("ffd23f")]
const TREES := [Vector3(-22, 0, 10), Vector3(18, 0, 14), Vector3(-10, 0, -20), Vector3(24, 0, -14), Vector3(-32, 0, -8), Vector3(4, 0, -34)]
## [pos, size (1/3/10), friends needed to reveal (0 = visible)]
const COCOS := [
	[Vector3(4, 0, 46), 1, 0], [Vector3(-14, 0, 30), 1, 0], [Vector3(30, 0, 30), 1, 1], [Vector3(-38, 0, 14), 1, 1],
	[Vector3(-4, 0, 4), 1, 0], [Vector3(36, 0, -2), 3, 1], [Vector3(-26, 0, -26), 3, 2], [Vector3(16, 0, -30), 3, 2],
	[Vector3(-44, 0, 2), 3, 3], [Vector3(40, 0, 18), 3, 3], [Vector3(10, 0, 26), 10, 4], [Vector3(-18, 0, -40), 10, 5],
	[Vector3(0, 0, -12), 10, 6],
]

var world
var monkeys: Array = []
var cocos: Array = []
var queen
var has_banana := false
var throw_cd := 4.0
var t := 0.0
var shown := false
var bandit
var peels: Array = []
var quip_cd := 12.0
var bonfire: Node3D
var party := false          # night: the rude monkeys dance round a bonfire instead
const FIRE := Vector3(-4, 0, 14)


static func points() -> int:
	return int(Game.flags.get("mk_points", 0))


static func add_points(n: int) -> void:
	Game.flags["mk_points"] = points() + n
	Game.request_save()


static func friends() -> int:
	var n := 0
	for i in 6:
		if Game.flag("mk_friend_%d" % i):
			n += 1
	return n


func build(w) -> void:
	world = w
	Toon.land(self, R + 8.0, R, -5.0, 1.0, Color("f2dc9b"))
	Toon.land(self, R - 4.0, R - 10.0, 1.0, G, Color("3f9a3a"))
	for i in 14:
		var a := i * TAU / 14.0
		Toon.palm(self, Vector3(cos(a) * (R - 8.0), G, sin(a) * (R - 8.0)), randf_range(5.0, 7.5))
	for p in TREES:
		_tree(p)
	_treetops()
	_bonfire()
	# ruins + throne
	for i in 5:
		var a := i * TAU / 5.0
		Toon.solid(self, Toon.cyl_mesh(0.8, 1.0, 3.0 + i, 8), Color("9c9484"), Vector3(cos(a) * 9.0, G + (3.0 + i) * 0.5, -12 + sin(a) * 9.0))
	# dock to the south
	Toon.solid_box(self, Vector3(6, 0.4, 24), Color("a8743f"), Vector3(0, 0.8, R + 8.0))
	Toon.sign_label(self, "Monkeyshine Isle", Vector3(0, 6.0, R), 64, Color("ffd23f"))
	# banana tree
	var bt := BananaTree.new()
	bt.isle = self
	bt.position = Vector3(8, G, 34)
	add_child(bt)
	# queen
	for i in 12:
		Toon.ball(self, 0.7, Color("8a5a2b"), Vector3(-16 + (i % 4) * 1.1 - 1.6, G + 0.6 + (i / 4) * 0.9, 20))
	queen = world._npc(self, "Queen Cocoletta (Retired)", {"skin": Color("a87a4a"), "shirt": Color("8a3ab8"), "pants": Color("6b4423"), "hair": Color("e8e2d0"), "hat": "captain", "hat_color": Color("ffd23f")}, Vector3(-16, G, 22), talk_queen)
	for i in 6:
		var m := Monkey.new()
		m.isle = self
		m.idx = i
		m.position = TREES[i] + Vector3(0, G + 7.5, 0)
		add_child(m)
		monkeys.append(m)
	bandit = Bandit.new()
	bandit.isle = self
	bandit.position = Vector3(-20, G, 6)
	add_child(bandit)
	for i in COCOS.size():
		if Game.flag("mk_coco_%d" % i):
			continue
		var c := Coco.new()
		c.isle = self
		c.idx = i
		c.size = int(COCOS[i][1])
		c.need = int(COCOS[i][2])
		c.position = COCOS[i][0] + Vector3(0, G, 0)
		add_child(c)
		cocos.append(c)


func _tree(p: Vector3) -> void:
	Toon.solid(self, Toon.cyl_mesh(0.5, 0.9, 7.0, 8), Color("7a4a24"), p + Vector3(0, G + 3.5, 0))
	Toon.ball(self, 4.0, Color("2f8a3a"), p + Vector3(0, G + 8.5, 0), Vector3(1.2, 0.6, 1.2))
	for k in 3:
		Toon.cyl(self, 0.06, 0.06, 4.0, Color("4fb848"), p + Vector3(cos(k * 2.1) * 3.0, G + 5.5, sin(k * 2.1) * 3.0), Vector3.ZERO, false)


## The Treetop Trail: steps up the first tree, treehouse decks and rope
## bridges (one with planks missing: jump!) to a chest on the last tree.
const DECK_Y := 4.0
const TRAIL := [0, 4, 2, 5]      # TREES indices, in order


func _treetops() -> void:
	var wood := Color("a8743f")
	var t0: Vector3 = TREES[TRAIL[0]]
	for k in 4:
		var a := 2.4 + k * 0.9
		Toon.solid_box(self, Vector3(1.6, 0.35, 1.6), wood.darkened(0.1 * (k % 2)), t0 + Vector3(cos(a) * 3.6, G + 1.0 * k + 0.8, sin(a) * 3.6))
	for i in TRAIL.size():
		var c: Vector3 = TREES[TRAIL[i]]
		Toon.solid_box(self, Vector3(4.2, 0.3, 4.2), wood, c + Vector3(0, G + DECK_Y - 0.15, 0))
		for sx in [-1.0, 1.0]:
			Toon.cyl(self, 0.06, 0.06, 1.0, wood.darkened(0.2), c + Vector3(sx * 2.0, G + DECK_Y + 0.5, 2.0))
		if i == 0:
			continue
		var prev: Vector3 = TREES[TRAIL[i - 1]]
		var d := (c - prev)
		d.y = 0.0
		var dir := d.normalized()
		var a0 := prev + dir * 2.1 + Vector3(0, G + DECK_Y, 0)
		var a1 := c - dir * 2.1 + Vector3(0, G + DECK_Y, 0)
		if i == 2:
			# planks missing in the middle: a 2.2 m gap to jump
			var mid := (a0 + a1) * 0.5
			Toon.ramp(self, a0, mid - dir * 1.1, 1.4, wood.lightened(0.1), 0.2)
			Toon.ramp(self, mid + dir * 1.1, a1, 1.4, wood.lightened(0.1), 0.2)
		else:
			Toon.ramp(self, a0, a1, 1.4, wood.lightened(0.1), 0.2)
		for side in [-1.0, 1.0]:
			var off: Vector3 = dir.cross(Vector3.UP) * 0.75 * float(side) + Vector3(0, 0.9, 0)
			var rope := Toon.cyl(self, 0.03, 0.03, (a1 - a0).length(), Color("e8d9a8"), (a0 + a1) * 0.5 + off, Vector3.ZERO, false, 5)
			rope.look_at_from_position(rope.position, rope.position + (a1 - a0), Vector3.UP)
			rope.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var last: Vector3 = TREES[TRAIL[TRAIL.size() - 1]]
	var ch = load("res://scripts/side_content.gd").SideChest.new()
	ch.id = "mk_treetop"
	ch.on_open = _treetop_chest
	ch.position = last + Vector3(1.0, G + DECK_Y, 1.0)
	ch.rotation_degrees.y = 200
	ch.name = "TreetopChest"
	add_child(ch)
	Toon.sign_label(self, "Treetop Trail", t0 + Vector3(0, G + 2.6, 3.0), 64, Color("ffd23f"))


func _bonfire() -> void:
	bonfire = Node3D.new()
	bonfire.position = FIRE + Vector3(0, G, 0)
	add_child(bonfire)
	for k in 7:
		var a := k * TAU / 7.0
		Toon.ball(bonfire, 0.3, Color("8d8a99"), Vector3(cos(a) * 1.0, 0.15, sin(a) * 1.0))
	var f := Toon.ball(bonfire, 0.5, Color("ff9a3c"), Vector3(0, 0.6, 0), Vector3(1, 1.8, 1), false)
	f.material_override = Toon.mat(Color("ff9a3c"), false, 1.8)
	f.add_to_group("douse_fire")   # Spout's spray puts it out for a while (waterpack.gd)
	var l := OmniLight3D.new()
	l.light_color = Color("ffb35c")
	l.omni_range = 14.0
	l.light_energy = 1.5
	l.position.y = 1.2
	bonfire.add_child(l)
	bonfire.visible = false


func _night_party() -> void:
	var night: bool = load("res://scripts/side_content.gd").is_night()
	if night == party:
		return
	party = night
	if bonfire:
		bonfire.visible = night
	for m in monkeys:
		if m.friend:
			continue
		var a: float = m.idx * TAU / 6.0
		m.home = (FIRE + Vector3(cos(a) * 3.2, G + 0.2, sin(a) * 3.2)) if night else (TREES[m.idx] + Vector3(0, G + 7.5, 0))
		m.tag.text = "♪" if night else "???"


## Talk to a monkey friend: come along / go home.
const COME_LINES := [
	"Ook! (%s grabs your scarf. That's a yes.)",
	"Eee! (%s salutes. Badly. With a foot.)",
	"Ook ook! (%s packs a banana for the road.)",
]
const HOME_LINES := [
	"Ook. (%s waves, does one last backflip and bounces off home.)",
	"Eee... (%s hugs your leg, then scampers off to Monkeyshine.)",
]


func chat(m) -> void:
	var nm: String = m.monkey_name()
	if m.following:
		var r: int = await Game.ask(nm, "Ook? (%s looks up at you.)" % nm, ["Go home to Monkeyshine", "Stay with me"])
		if r == 0:
			await Game.say([[nm, str(HOME_LINES.pick_random()) % nm]])
			Followers.dismiss(m)
		else:
			Game.say([[nm, "Ook! (%s does a happy spin.)" % nm]])
		return
	var r2: int = await Game.ask(nm, "%s %s" % [nm, str((MOODS[m.idx][1] as Array).pick_random())], ["Want to come along?", "Never mind"])
	if r2 != 0:
		return
	if Followers.count() >= Followers.MAX:
		Game.say([[nm, "Ook... (%s counts your monkeys on its fingers and runs out of fingers. Too many!)" % nm]])
		return
	if Followers.recruit(m):
		await Game.say([[nm, str(COME_LINES.pick_random()) % nm]])
		m.perform("backflip", 0.1)


## The Queen sums up each monkey friend's personality.
func _monkey_report() -> void:
	var lines: Array = []
	var says := {
		"show-off": "%s does backflips for anyone. Even fish.",
		"poet": "%s writes poems. On leaves. Then eats them.",
		"grumpy": "%s is grumpy. It likes you. It will never say so.",
		"dramatic": "%s faints twice a day. Ignore it. It's fine.",
		"foodie": "%s once ate a whole pineapple. Sideways.",
		"sleepy": "%s sleeps on my throne. I let it. Don't tell anyone.",
	}
	for m in monkeys:
		if m.friend:
			lines.append(["Queen Cocoletta", str(says[MOODS[m.idx][0]]) % m.monkey_name()])
	if lines.is_empty():
		lines.append(["Queen Cocoletta", "You have no monkey friends yet. Bananas, child. Bananas are the key to every heart."])
	elif lines.size() >= 6:
		lines.append(["Queen Cocoletta", "All six adore you. I'm a little jealous. Only a little. A royal amount."])
	await Game.say(lines)


func _treetop_chest() -> void:
	Game.add_glass(30)
	await Story.give_shard("treetop")


func near_player() -> bool:
	var p = Game.player
	return p != null and is_instance_valid(p) and not p.in_boat and Game.cell_of(p.global_position) == CELL and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < R + 25.0


func _process(delta: float) -> void:
	t += delta
	if int(t * 2.0) != int((t - delta) * 2.0):
		_night_party()
	if not near_player():
		if shown:
			shown = false
			Game.hud.set_timer("")
		return
	shown = true
	Game.hud.set_timer("Golden coconuts: %d pts" % points())
	if Game.lock_count > 0:
		return
	throw_cd -= delta
	if throw_cd <= 0.0 and party:
		throw_cd = 8.0
		Game.hud.toast(["The monkeys are dancing round the bonfire. Nobody throws coconuts on party night.", "Ook-ook-AAH! (Moon dance!)"].pick_random(), 3.0)
	elif throw_cd <= 0.0:
		throw_cd = randf_range(5.0, 9.0)
		var bad: Array = monkeys.filter(func(m): return not m.friend and m.global_position.distance_to(Game.player.global_position) < 26.0)
		if not bad.is_empty():
			var r := randf()
			if r < 0.2 and Story.worn_hat() != "":
				bad.pick_random().steal_hat()
			elif r < 0.35 and Game.glass > 0:
				bad.pick_random().steal()
			elif r < 0.65:
				bad.pick_random().throw_peel()
			else:
				bad.pick_random().throw_at()
	quip_cd -= delta
	if quip_cd <= 0.0:
		quip_cd = randf_range(18.0, 30.0)
		var pals: Array = monkeys.filter(func(m): return m.friend)
		if not pals.is_empty():
			var pm = pals.pick_random()
			Game.hud.toast("%s: %s" % [pm.monkey_name(), str((MOODS[pm.idx][1] as Array).pick_random())], 3.0)


func used_names() -> Array:
	var out: Array = []
	for i in 6:
		var n := str(Game.flags.get("mk_name_%d" % i, ""))
		if n != "":
			out.append(n)
	return out


func befriend(m) -> void:
	has_banana = false
	var free: Array = NAMES.filter(func(n): return not n in used_names())
	free.shuffle()
	var opts: Array = free.slice(0, 4)
	await Game.say([["Monkey", "*munch munch* ...The monkey hugs your leg. It wants a NAME!"]])
	var r: int = await Game.ask("Name your monkey!", "What will you call it?", opts)
	var nm: String = opts[clampi(r, 0, opts.size() - 1)]
	Game.flags["mk_name_%d" % m.idx] = nm
	Game.set_flag("mk_friend_%d" % m.idx)
	m.make_friend()
	if m.stolen > 0:
		Game.add_glass(m.stolen)
		m.stolen = 0
	Sfx.play("glass")
	await Game.say([["★ New friend!", "%s! It cartwheels with joy and screeches '%s! %s!' at everyone. (%d/6 monkey friends)" % [nm, nm.to_upper(), nm.to_upper(), friends()]], [nm, "Ook! (Friends sniff out hidden golden coconuts!)"]])
	var hat := str(Game.flags.get("mk_hat_%d" % m.idx, ""))
	if hat != "":
		Game.flags["mk_hat_%d" % m.idx] = ""
		Game.flags["cosmetic_worn"] = hat
		m.show_hat("")
		Story.refresh_hat()
		await Game.say([[nm, "Ook. (It gives your hat back. A bit chewed.)"]])


func on_coco(c) -> void:
	Game.set_flag("mk_coco_%d" % c.idx)
	add_points(c.size)
	Music.stinger("item_get")
	var label := "small" if c.size == 1 else ("medium" if c.size == 3 else "BIG")
	Game.hud.toast("★ A %s golden coconut! +%d pts (total %d)" % [label, c.size, points()], 4.0)


func talk_queen() -> void:
	if not Game.flag("sq_bandit"):
		await Game.say([
			["Queen Cocoletta", "Halt! Have you seen my CROWN?"],
			["Queen Cocoletta", "Bandit took it. The golden one. He's fast, but he never watches where he steps."],
		])
		Story.start_quest("bandit")
		return
	if Game.flag("mk_bandit") and not Game.flag("sq_bandit_done"):
		await Game.say([
			["Queen Cocoletta", "My crown! It's sticky. Royalty is often sticky."],
			["Queen Cocoletta", "Take this. A spare, for emergencies."],
		])
		await Story.give_cosmetic("monkey_hat")
		await Story.give_shard("bandit")
		Story.finish_quest("bandit")
		queen.important = false
		if is_instance_valid(bandit):
			bandit.make_tame()
		return
	if not Game.flag("mk_bandit"):
		Game.hud.toast("Queen Cocoletta: Bandit is still out there with my crown!", 3.0)
	var opts := ["Gem Container - 25 pts" if not Game.flag("mk_container") else "(sold out)", "50 {cur} - 5 pts", "Arrow + bomb refill - 3 pts", "Just visiting", "How are my monkeys?"]
	var r: int = await Game.ask("Queen Cocoletta", "I am Queen Cocoletta, ninth of my name, retired. Bring me GOLDEN COCONUTS! You have %d points. My subjects are rude until fed a banana and given a delicious name." % points(), opts)
	if r == 4:
		await _monkey_report()
		return
	if r == 3:
		var rq: String = Story.react("queen")
		if rq != "":
			Game.say([["Queen Cocoletta", rq]])
			return
	var cost: int = [25, 5, 3, 0][clampi(r, 0, 3)]
	if r == 3 or (r == 0 and Game.flag("mk_container")):
		Game.say([["Queen Cocoletta", "Ook. Off you go, banana-bringer."]])
		return
	if points() < cost:
		Game.say([["Queen Cocoletta", "Not enough coconuts! My throne is VERY particular."]])
		return
	add_points(-cost)
	match r:
		0:
			Game.set_flag("mk_container")
			Game.add_container()
			Game.say([["★ Gem Container!", "Your Health Gems went up by one!"]])
		1:
			Game.add_glass(50)
			Game.say([["Queen Cocoletta", "Fifty shiny shards. Don't let my subjects see."]])
		2:
			Game.add_arrows(99)
			Game.add_bombs(99)
			Game.say([["Queen Cocoletta", "Pointy sticks and boom-fruit, refilled!"]])


## A banana peel lands at `at` (flies from `from`). Wren slips if she runs over it.
func drop_peel(at: Vector3, from: Vector3 = Vector3.INF) -> Node3D:
	var pl := Peel.new()
	pl.isle = self
	add_child(pl)
	at.y = global_position.y + G + 0.05
	if from != Vector3.INF:
		pl.global_position = from
		var tw := create_tween()
		tw.tween_property(pl, "global_position", at, 0.6)
	else:
		pl.global_position = at
	peels.append(pl)
	while peels.size() > 8:
		var o = peels.pop_front()
		if is_instance_valid(o):
			o.queue_free()
	return pl


func slip(p) -> void:
	if p.state == "hurt" or p.in_boat:
		return
	var fwd: Vector3 = p.velocity
	fwd.y = 0.0
	p.knock = fwd.normalized() * 9.0 if fwd.length() > 0.5 else Vector3.ZERO
	p.velocity.y = 6.0
	p.state = "hurt"
	p.t_state = 0.0
	Sfx.play("hurt", 0.1, -4.0)
	Game.hud.toast(["WHOOPS! Banana peel.", "SPLAT. Banana peel. The monkeys clap."].pick_random(), 2.5)


func on_bandit_caught() -> void:
	Game.set_flag("mk_bandit")
	Story.start_quest("bandit")
	Music.stinger("item_get")
	await Game.say([
		["Bandit", "EEK! (He drops the crown.)"],
		["★", "You got Queen Cocoletta's crown! Take it back to her throne."],
	])
	if queen:
		queen.important = true


func debug_views() -> Array:
	var c := global_position
	return [
		{"name": "50_mk_beach", "pos": c + Vector3(0, G + 0.3, 40), "yaw": 0.0, "pitch": -0.15},
		{"name": "51_mk_dock", "boat": true, "pos": c + Vector3(0, 0, R + 50.0), "yaw": 0.0},
		{"name": "52_mk_bandit", "pos": c + Vector3(-20, G + 0.3, 14), "yaw": 0.0, "pitch": -0.2},
	]


class BananaTree extends Node3D:
	var isle
	var interact_radius := 3.0

	func _ready() -> void:
		add_to_group("interactable")
		Toon.cyl(self, 0.3, 0.4, 4.0, Color("7a5a24"), Vector3(0, 2, 0))
		Toon.ball(self, 2.2, Color("56c95a"), Vector3(0, 4.5, 0), Vector3(1.3, 0.5, 1.3))
		for k in 4:
			Toon.cyl(self, 0.12, 0.12, 0.6, Color("ffd23f"), Vector3(cos(k * 1.6) * 0.8, 3.6, sin(k * 1.6) * 0.8), Vector3(0, 0, 30))

	func get_prompt() -> String:
		return "Pick a banana"

	func interact() -> void:
		isle.has_banana = true
		Game.hud.toast(Game.fmt("You picked a banana! Find a cheeky monkey and offer it with {interact}."), 4.0)


class Monkey extends Node3D:
	var isle
	var idx := 0
	var friend := false
	var stolen := 0
	var home := Vector3.ZERO
	var tag: Label3D
	var model: Node3D
	var interact_radius := 9.0
	var tt := 0.0

	func _ready() -> void:
		add_to_group("interactable")
		home = position
		tt = randf() * 5.0
		model = Node3D.new()
		add_child(model)
		preload("res://scripts/char_models.gd").monkey(model, FURS[idx], HATS[idx], idx)   # model agent
		tag = Toon.sign_label(self, "???", Vector3(0, 2.0, 0), 40)
		if Game.flag("mk_friend_%d" % idx):
			make_friend()
		else:
			show_hat(str(Game.flags.get("mk_hat_%d" % idx, "")))

	func make_friend() -> void:
		friend = true
		interact_radius = 1.8
		tag.text = "♥ " + str(Game.flags.get("mk_name_%d" % idx, "Monkey"))
		tag.modulate = Color("ff9ec4")

	func can_interact() -> bool:
		return friend or isle.has_banana

	func get_prompt() -> String:
		return ("Chat with " + monkey_name()) if friend else "Offer banana"

	func interact() -> void:
		if friend:
			await isle.chat(self)
		else:
			await isle.befriend(self)

	# --- follower: mirrored moves + going home
	var following := false
	var anim_kind := ""
	var anim_t := -1.0
	var anim_delay := 0.0

	## Copy one of Wren's moves after `delay` seconds (a mini version).
	func perform(move: String, delay: float = 0.0) -> void:
		anim_kind = move
		anim_delay = delay
		anim_t = 0.0

	func _anim(delta: float) -> void:
		if anim_t < 0.0:
			model.position.y = absf(sin(tt * 7.0)) * 0.12 if following else model.position.y
			return
		if anim_delay > 0.0:
			anim_delay -= delta
			return
		anim_t += delta
		var dur := 0.8 if anim_kind in ["triple_jump", "long_jump", "backflip", "sideflip"] else 0.55
		var f := clampf(anim_t / dur, 0.0, 1.0)
		var h: float = {"triple_jump": 2.2, "long_jump": 1.0, "backflip": 1.8, "sideflip": 1.6, "wall_kick": 1.4, "ground_pound": 1.6, "dive": 0.6, "hop": 0.9}.get(anim_kind, 0.8)
		model.position.y = sin(f * PI) * h
		model.rotation.x = 0.0
		model.rotation.z = 0.0
		match anim_kind:
			"backflip":
				model.rotation.x = -f * TAU
			"sideflip", "wall_kick":
				model.rotation.z = f * TAU
			"triple_jump":
				model.rotation.y += delta * 14.0
			"ground_pound":
				if f > 0.6:
					model.position.y = 0.0
					model.scale = Vector3(1.3, 0.6, 1.3)
			"dive", "long_jump":
				model.rotation.x = 0.9 * sin(f * PI)
		if f >= 1.0:
			anim_t = -1.0
			model.rotation.x = 0.0
			model.rotation.z = 0.0
			model.scale = Vector3.ONE

	func go_home() -> void:
		perform("hop", 0.0)
		tag.text = "♥ " + monkey_name()
		var tw := create_tween()
		tw.tween_property(self, "global_position", global_position + Vector3(0, 6.0, 0), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await tw.finished
		position = home

	func throw_at() -> void:
		var p = Game.player
		var c := Toon.ball(isle, 0.35, Color("8a5a2b"), isle.to_local(global_position), Vector3.ONE)
		tag.text = "OOH-OOH-AH-AH!"
		var tw := create_tween()
		tw.tween_property(c, "global_position", p.global_position + Vector3(0, 1, 0), 0.9)
		await tw.finished
		if is_instance_valid(p) and c.global_position.distance_to(p.global_position + Vector3(0, 1, 0)) < 1.5:
			if Game.health > 2:
				Game.damage(1, global_position)
			Game.hud.toast("BONK! A monkey beaned you with a coconut. It's laughing.", 2.5)
		c.queue_free()
		if not friend:
			tag.text = "???"

	func monkey_name() -> String:
		return str(Game.flags.get("mk_name_%d" % idx, "Monkey"))

	func show_hat(id: String) -> void:
		var old := model.get_node_or_null("StolenHat")
		if old:
			old.queue_free()
		if id == "":
			return
		var h := Node3D.new()
		h.name = "StolenHat"
		h.position = Vector3(0, 1.55, 0)
		h.scale = Vector3.ONE * 0.9
		model.add_child(h)
		Cosmetics.build(h, id)

	func steal_hat() -> void:
		var hat := Story.worn_hat()
		if hat == "" or str(Game.flags.get("mk_hat_%d" % idx, "")) != "":
			return
		Game.flags["mk_hat_%d" % idx] = hat
		Game.flags["cosmetic_worn"] = ""
		Story.refresh_hat()
		show_hat(hat)
		Sfx.play("glass")
		Game.hud.toast("A monkey swiped your hat! Befriend it to get it back.", 3.5)

	func throw_peel() -> void:
		var p = Game.player
		if p == null or not is_instance_valid(p):
			return
		var fwd: Vector3 = p.velocity
		fwd.y = 0.0
		var at: Vector3 = p.global_position + (fwd.normalized() * 3.0 if fwd.length() > 1.0 else Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
		tag.text = "HEE HEE!"
		isle.drop_peel(at, global_position)
		await get_tree().create_timer(1.2).timeout
		if not friend:
			tag.text = "???"

	func steal() -> void:
		var n := mini(Game.glass, randi_range(2, 5))
		Game.add_glass(-n)
		stolen += n
		Game.hud.toast("A monkey snatched %d {cur} and scampered up a tree! (Befriend it to get it back.)" % n, 3.5)

	func _process(delta: float) -> void:
		tt += delta
		var p = Game.player
		if following:
			Followers.drive(self, delta)
			_anim(delta)
			if p != null and is_instance_valid(p) and isle.near_player():
				for c in isle.cocos:
					if is_instance_valid(c) and not c.visible and isle.friends() >= c.need and c.global_position.distance_to(p.global_position) < 16.0:
						c.reveal(tag.text)
			return
		_anim(delta)
		if friend and p != null and is_instance_valid(p) and isle.near_player():
			var want: Vector3 = p.global_position + Vector3(cos(idx * 1.05) * 2.5, 0.0, sin(idx * 1.05) * 2.5)
			global_position = global_position.lerp(want, 1.0 - exp(-2.0 * delta))
			global_position.y = want.y + absf(sin(tt * 6.0)) * 0.6
			for c in isle.cocos:
				if is_instance_valid(c) and not c.visible and isle.friends() >= c.need and c.global_position.distance_to(p.global_position) < 16.0:
					c.reveal(tag.text)
		else:
			position = home + Vector3(sin(tt) * 1.5, absf(sin(tt * 3.0)) * 0.4, 0)
		model.rotation.y += delta * (0.5 if friend else 1.5)


class Coco extends Node3D:
	var isle
	var idx := 0
	var size := 1
	var need := 0
	var tt := 0.0

	func _ready() -> void:
		var s := 0.3 if size == 1 else (0.5 if size == 3 else 0.85)
		var b := Toon.ball(self, s, Color("ffc93c"), Vector3(0, s + 0.2, 0), Vector3(1, 1.1, 1))
		b.material_override = Toon.mat(Color("ffc93c"), true, 0.8)
		var l := OmniLight3D.new()
		l.light_color = Color("ffd23f")
		l.omni_range = 4.0
		l.position.y = 1.0
		add_child(l)
		visible = need == 0

	func reveal(who: String) -> void:
		visible = true
		Sfx.play("glass")
		Game.hud.toast(who + " screeches and points: a hidden golden coconut!", 3.0)

	func _process(delta: float) -> void:
		tt += delta
		rotation.y += delta
		var p = Game.player
		if visible and p != null and is_instance_valid(p) and p.global_position.distance_to(global_position) < 2.0:
			isle.on_coco(self)
			queue_free()


class Peel extends Node3D:
	var isle
	var life := 30.0

	func _ready() -> void:
		for k in 3:
			Toon.box(self, Vector3(0.14, 0.05, 0.42), Color("ffe14d"), Vector3(0, 0.03, 0.15).rotated(Vector3.UP, k * 2.1), Vector3(0, rad_to_deg(k * 2.1), 0), false)
		Toon.ball(self, 0.1, Color("e8c84a"), Vector3(0, 0.06, 0))

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		var p = Game.player
		if p == null or not is_instance_valid(p) or Game.lock_count > 0:
			return
		var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
		if d < 0.9 and absf(p.global_position.y - global_position.y) < 1.0 and Vector2(p.velocity.x, p.velocity.z).length() > 2.5:
			isle.slip(p)
			queue_free()
		elif isle.bandit and is_instance_valid(isle.bandit) and isle.bandit.running and isle.bandit.global_position.distance_to(global_position) < 0.9:
			isle.bandit.slip()
			queue_free()


## Bandit: a golden monkey with the Queen's crown. Runs from Wren, drops
## banana peels behind him and slips on them too. Touch him to catch him.
class Bandit extends Node3D:
	const SPEED := 8.0
	const HOME := Vector3(-16, 0, 26)
	var isle
	var model: Node3D
	var crown: Node3D
	var tag: Label3D
	var tame := false
	var running := false
	var dizzy := 0.0
	var dir := Vector3.FORWARD
	var juke := 0.0
	var peel_cd := 3.0
	var tt := 0.0

	func _ready() -> void:
		model = Node3D.new()
		add_child(model)
		preload("res://scripts/char_models.gd").monkey(model, Color("f2c230"), Color(), 1, true)   # model agent
		crown = Node3D.new()
		crown.position = Vector3(0, 1.65, 0)
		model.add_child(crown)
		Toon.cyl(crown, 0.24, 0.2, 0.16, Color("ffd23f"), Vector3.ZERO)
		for k in 5:
			var a := k * TAU / 5.0
			Toon.cyl(crown, 0.0, 0.05, 0.14, Color("ffd23f"), Vector3(cos(a) * 0.2, 0.14, sin(a) * 0.2), Vector3.ZERO, false)
		tag = Toon.sign_label(self, "Bandit", Vector3(0, 2.2, 0), 44, Color("ffd23f"))
		tag.visibility_range_end = 16.0
		if Game.flag("mk_bandit"):
			crown.visible = false
		if Game.flag("sq_bandit_done"):
			make_tame()

	func make_tame() -> void:
		tame = true
		crown.visible = false
		tag.text = "♥ Bandit"
		tag.modulate = Color("ff9ec4")
		position = HOME + Vector3(2, isle.G, 0)

	func slip() -> void:
		dizzy = 2.5
		running = false
		Game.hud.toast("Bandit slipped on his own peel! Grab him!", 2.5)

	func _process(delta: float) -> void:
		tt += delta
		model.position.y = absf(sin(tt * (9.0 if running else 3.0))) * (0.35 if running else 0.1)
		var p = Game.player
		if tame or Game.flag("mk_bandit") or p == null or not is_instance_valid(p) or not isle.near_player():
			running = false
			model.rotation.y += delta * 0.6
			return
		var to: Vector3 = global_position - p.global_position
		to.y = 0.0
		var d := to.length()
		if d < 1.7 and Game.lock_count == 0 and absf(p.global_position.y - global_position.y) < 2.0:
			crown.visible = false
			running = false
			isle.on_bandit_caught()
			return
		if not Game.flag("sq_bandit") or Game.lock_count > 0:
			return
		if dizzy > 0.0:
			dizzy -= delta
			model.rotation.y += delta * 12.0
			return
		running = d < 11.0
		if not running:
			return
		juke -= delta
		if juke <= 0.0:
			juke = randf_range(0.6, 1.4)
			dir = to.normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0))
		var local: Vector3 = position + dir * SPEED * delta
		if Vector2(local.x, local.z).length() > isle.R - 14.0:
			# cornered at the shore: dart sideways along it
			dir = dir.rotated(Vector3.UP, PI * 0.6)
			local = position + dir * SPEED * delta
			var flat := Vector2(local.x, local.z).limit_length(isle.R - 14.0)
			local = Vector3(flat.x, local.y, flat.y)
		position = Vector3(local.x, isle.G, local.z)
		model.rotation.y = atan2(dir.x, dir.z)
		peel_cd -= delta
		if peel_cd <= 0.0:
			peel_cd = randf_range(2.0, 3.5)
			isle.drop_peel(global_position - dir * 1.5)
