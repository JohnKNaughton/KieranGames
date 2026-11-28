extends Node3D
## The Spike Sands Resort: a sandy annex on the west side of Spike Sands with
## stilt bungalows over the water, a pool with loungers, umbrellas and a diving
## board, a tiki bar with Tiki Tony the walrus bartender, sunbathers, swimmers
## and sippers. Built by volleyball_island.gd (child of the island, so it is
## culled with it). Ambient animation only runs while the camera is near.

const Toon = preload("res://scripts/toon.gd")

const G := 2.0
const C := Vector3(-100, 0, 0)        # annex centre (local to Spike Sands)
const AR := 40.0                      # annex radius
const POOL := Vector3(-96, 0, -4)
const POOL_SIZE := Vector2(16, 8)
const WOOD := Color("a8743f")
const STRAW := Color("e8c87a")

var isle                              # volleyball_island.gd
var swimmers: Array = []              # [Node3D, phase]
var sippers: Array = []
var bartender: Node3D
var guests: Array = []                # talkable spots (tests)
var t := 0.0


func build(island) -> void:
	isle = island
	position = Vector3.ZERO
	Toon.land(self, AR + 8.0, AR, -5.0, 1.0, isle.SAND, C.x, C.z, 24)
	Toon.land(self, AR - 3.0, AR - 6.0, 1.0, G, isle.SAND.lightened(0.1), C.x, C.z, 24)
	Toon.sign_label(self, "SPIKE SANDS RESORT", C + Vector3(14, G + 8.0, 22), 110, Color("ff9ec4"))
	_pool()
	_bungalows()
	_tiki_bar()
	_beach_life()
	for k in 8:
		var a := k * TAU / 8.0 + 0.3
		var p := C + Vector3(cos(a), 0, sin(a)) * (AR - 7.0)
		if absf(angle_difference(a, 0.0)) < 0.6:
			continue   # keep the walk to the courts open
		Toon.palm(self, p + Vector3(0, G, 0), randf_range(5.0, 7.0))


# ------------------------------------------------------------------ pool

func _pool() -> void:
	var w := POOL_SIZE.x
	var d := POOL_SIZE.y
	# rim (solid), tiles and water (water is visual: you can wade in it)
	for z in [-d * 0.5 - 0.4, d * 0.5 + 0.4]:
		Toon.solid_box(self, Vector3(w + 1.6, 0.5, 0.8), Color("fbf6ea"), POOL + Vector3(0, G + 0.25, z))
	for x in [-w * 0.5 - 0.4, w * 0.5 + 0.4]:
		Toon.solid_box(self, Vector3(0.8, 0.5, d), Color("fbf6ea"), POOL + Vector3(x, G + 0.25, 0))
	Toon.box(self, Vector3(w, 0.05, d), Color("7fd8f0"), POOL + Vector3(0, G + 0.02, 0), Vector3.ZERO, false)
	var water := Toon.box(self, Vector3(w, 0.06, d), Color("5ac8e6"), POOL + Vector3(0, G + 0.35, 0), Vector3.ZERO, false)
	water.add_to_group("audio_pool")   # audio agent: lapping water + splashes
	water.material_override = Toon.mat(Color("5ac8e6"), false, 0.25)
	water.transparency = 0.35
	# diving board at the east end
	Toon.solid_box(self, Vector3(1.2, 1.4, 1.2), Color("fbf6ea"), POOL + Vector3(w * 0.5 + 1.4, G + 0.7, 0))
	Toon.solid_box(self, Vector3(3.6, 0.15, 0.8), Color("3f6fd9"), POOL + Vector3(w * 0.5 - 0.4, G + 1.45, 0))
	# loungers + umbrellas along the north side
	for i in 4:
		var lp := POOL + Vector3(-6.0 + i * 4.0, 0, -d * 0.5 - 3.2)
		_lounger(lp, [Color("e0453a"), Color("ffd23f"), Color("3f6fd9"), Color("4fb848")][i])
		if i % 2 == 0:
			Toon.cyl(self, 0.07, 0.07, 3.0, Color("fbf6ea"), lp + Vector3(1.6, G + 1.5, -0.6))
			Toon.cyl(self, 0.1, 2.0, 0.6, [Color("ff9ec4"), Color("ffd23f")][i / 2], lp + Vector3(1.6, G + 3.0, -0.6), Vector3.ZERO, true, 10)
	# swimmers
	var kinds := ["otter", "frog", "hippo", "seal"]
	for i in kinds.size():
		var s: Node3D = isle._animal(self, kinds[i], Color(0, 0, 0, 0), POOL + Vector3(-5.0 + i * 3.4, G - 0.2, randf_range(-2.0, 2.0)), {"swim_ring": [Color("ffd23f"), Color("ff9ec4"), Color("7fd8f0"), Color("e0453a")][i]})
		swimmers.append([s, randf() * TAU, s.position])
	_guest(POOL + Vector3(-5.0, G, -0.5), "Splashy (otter)", ["Cannonball! ...No? Fine. Small ball.", "The pool's warmer than the sea. I don't ask why. I just float."], 2.4)


func _lounger(p: Vector3, c: Color) -> void:
	Toon.box(self, Vector3(1.0, 0.3, 2.4), Color("fbf6ea"), p + Vector3(0, G + 0.35, 0))
	Toon.box(self, Vector3(1.0, 0.1, 1.0), c, p + Vector3(0, G + 0.75, -1.0), Vector3(35, 0, 0))
	Toon.box(self, Vector3(1.6, 0.04, 2.0), c.lightened(0.3), p + Vector3(0, G + 0.53, 0.2), Vector3.ZERO, false)


# ------------------------------------------------------------------ bungalows

func _bungalows() -> void:
	var spots := [Vector3(-138, 0, -18), Vector3(-143, 0, 2), Vector3(-138, 0, 22)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var deck_y := G + 0.5
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				Toon.cyl(self, 0.18, 0.22, 7.5, WOOD.darkened(0.3), p + Vector3(sx * 2.6, deck_y - 3.6, sz * 2.6))
		Toon.solid_box(self, Vector3(6.4, 0.3, 6.4), WOOD, p + Vector3(0, deck_y - 0.15, 0))
		Toon.house(self, p + Vector3(0, deck_y, 0), 4.4, 4.0, 3.0, [Color("fbf6ea"), Color("ffe7d0"), Color("e8f4ff")][i], [Color("e0453a"), Color("3f6fd9"), Color("4fb848")][i], 90)
		# boardwalk back to the beach
		var land_pt := C + (p - C).normalized() * (AR - 8.0)
		Toon.ramp(self, Vector3(land_pt.x, G, land_pt.z), Vector3(p.x, deck_y, p.z) + (C - p).normalized() * 3.2, 1.8, WOOD.lightened(0.05), 0.25)
	_guest(spots[1] + Vector3(2.0, G + 0.5, 2.5), "Mr. Flamingo", ["Room 2. Ocean view. Ocean smell. Ocean noise. Five stars.", "I asked for extra towels. They gave me a seal. He's very absorbent."], 2.4, "flamingo")


# ------------------------------------------------------------------ tiki bar

func _tiki_bar() -> void:
	var b := C + Vector3(14, 0, 18)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Toon.cyl(self, 0.16, 0.18, 3.2, WOOD.darkened(0.2), b + Vector3(sx * 2.6, G + 1.6, sz * 1.8))
	# solid thatch: the camera boom stops at it instead of clipping into the outline hull
	Toon.solid(self, Toon.cyl_mesh(0.0, 4.4, 1.6, 10), STRAW, b + Vector3(0, G + 4.0, 0))
	Toon.solid_box(self, Vector3(5.0, 1.1, 0.8), WOOD, b + Vector3(0, G + 0.55, 1.2))
	Toon.box(self, Vector3(5.4, 0.12, 1.1), Color("6b4423"), b + Vector3(0, G + 1.16, 1.2))
	for k in 4:
		var cup := Toon.cyl(self, 0.09, 0.07, 0.22, [Color("ff9ec4"), Color("ffd23f"), Color("7fd8f0"), Color("ff7a3c")][k], b + Vector3(-1.6 + k * 1.0, G + 1.33, 1.25))
		cup.name = "Drink%d" % k
	Toon.sign_label(self, "TIKI TONY'S", b + Vector3(0, G + 5.4, 0), 72, Color("ffd23f"))
	for k in 3:
		Toon.cyl(self, 0.35, 0.3, 0.9, WOOD, b + Vector3(-1.6 + k * 1.6, G + 0.45, 2.6))
	bartender = isle._animal(self, "walrus", Color(0, 0, 0, 0), b + Vector3(0, G, -0.2), {"sunhat": Color("e8c87a")})
	var tiki_audio := Node3D.new()
	tiki_audio.position = b + Vector3(0, G + 1.5, 0)
	tiki_audio.add_to_group("audio_tiki")   # audio agent: calypso loop
	add_child(tiki_audio)
	var sp = _spot(b + Vector3(0, G, 2.4), "Talk: Tiki Tony", _talk_tony, 2.6)
	guests.append(sp)
	# sippers at the bar
	for k in 2:
		var s: Node3D = isle._animal(self, ["toucan", "capybara"][k], Color(0, 0, 0, 0), b + Vector3(-1.6 + k * 3.2, G + 0.9, 2.6), {"sunglasses": Color("1d1418")} if k == 0 else {"towel": Color("ff8fb1")})
		s.rotation.y = PI
		sippers.append([s, randf() * TAU, s.position])


func _talk_tony() -> void:
	if await preload("res://scripts/content_quests.gd").tony_hook():   # Hot Sauce Diplomacy
		return
	var lines := [
		"Welcome to Tiki Tony's! Coconut milk, coconut water, or coconut. We have one supplier.",
		"The drink with the little umbrella? That's just an umbrella. In a cup. People love it.",
		"I used to play volleyball. Then I found out you can just... sit. Life-changing.",
	]
	var r: int = await Game.ask("Tiki Tony", load("res://scripts/story.gd").react_or("tony", str(lines.pick_random())), ["A cold coconut, please (5 {cur})", "Any gossip?", "Just looking"])
	match r:
		0:
			if Game.glass < 5:
				Game.say([["Tiki Tony", "Five {cur}, friend. Coconuts don't grow on... okay, they do. Still five."]])
				return
			Game.add_glass(-5)
			Game.heal(4)
			Sfx.play("glass")
			Game.say([["Tiki Tony", "One cold coconut! You feel two Health Gems' worth of refreshed."]])
		1:
			Game.say([["Tiki Tony", ["The pickleball crowd and the volleyball crowd don't talk. It's a whole thing.", "Coach Honk's been eyeing my tiki torch. He says it's for 'night games'. Sure, Honk.", "Mr. Flamingo has been on that balcony for three days. He's fine. He's a flamingo."].pick_random()]])


# ------------------------------------------------------------------ beach life

func _beach_life() -> void:
	# sunbathers on towels
	var towels := [Vector3(-78, 0, 24), Vector3(-84, 0, 28), Vector3(-114, 0, 26), Vector3(-80, 0, -24)]
	var kinds := ["pig", "crab", "penguin", "turtle"]
	for i in towels.size():
		var p: Vector3 = towels[i]
		Toon.box(self, Vector3(1.4, 0.04, 2.4), [Color("ff9ec4"), Color("7fd8f0"), Color("ffd23f"), Color("e0453a")][i], p + Vector3(0, G + 0.03, 0), Vector3(0, i * 25.0, 0), false)
		var a: Node3D = isle._animal(self, kinds[i], Color(0, 0, 0, 0), p + Vector3(0, G + 0.1, 0), {"sunglasses": Color("1d1418")} if i % 2 == 0 else {"sunhat": Color("fff2a8")})
		a.rotation = Vector3(-PI * 0.5, i * 0.4, 0)
		a.position.y += 0.35
	_guest(towels[0] + Vector3(1.6, G, 0), "Sir Oinksley", ["Do NOT block my sun. I am working on my tan. I am a pig. It's going great.", "Sunscreen? I'm wearing mud. Mud is nature's sunscreen."], 2.4)
	isle.near_tag(Toon.sign_label(self, "z z Z", towels[3] + Vector3(0, G + 1.4, 0), 44, Color("e8e2ff")), 20.0)


## A talkable guest (a Spot with short lines). If `kind` is given, also place
## a standing animal there.
func _guest(pos: Vector3, who: String, lines: Array, radius: float, kind: String = "") -> void:
	if kind != "":
		isle._animal(self, kind, Color("ff9ec4"), pos + Vector3(0, 0, -0.8))
	var sp = _spot(pos, "Talk: " + who, func(): Game.say([[who, str(lines.pick_random())]]), radius)
	guests.append(sp)


func _spot(pos: Vector3, prompt: String, use: Callable, radius: float):
	var s = load("res://scripts/side_content.gd").Spot.new()
	s.prompt = prompt
	s.on_use = use
	s.interact_radius = radius
	s.position = pos
	add_child(s)
	return s


func _process(delta: float) -> void:
	t += delta
	if not isle or not isle._near():
		return   # far away: ambient animation paused
	for s in swimmers:
		var n: Node3D = s[0]
		var ph: float = s[1]
		var home: Vector3 = s[2]
		n.position = home + Vector3(sin(t * 0.4 + ph) * 2.5, sin(t * 2.0 + ph) * 0.12, cos(t * 0.3 + ph) * 0.8)
		n.rotation.y = t * 0.4 + ph
	for s in sippers:
		var n2: Node3D = s[0]
		n2.position.y = (s[2] as Vector3).y + maxf(0.0, sin(t * 1.5 + s[1])) * 0.15
	if bartender:
		bartender.rotation.y = sin(t * 0.7) * 0.6
