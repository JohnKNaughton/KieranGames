extends Node3D
## Side landmarks out on the open sea between the main islands. Spawned by
## windmere.gd (world.side). Everything here is built for scrambling around:
## sheer faces to free-climb (with stamina), rest ledges, cliff caves and a
## reward at the top or end of every climb.
##
##   Glimmer Point     (south of Windmere)  lighthouse with an outside spiral
##                     stair; Keeper Wick at the top (quest "lighthouse").
##                     At night Old Moonbeam, a friendly ghost, sits by a campfire.
##   Sentinel Spire    (north-east of Windmere) a three-tier stone spire. Tier 1
##                     has ruined steps; tier 2 is one 22 m sheer face that needs
##                     a Stamina Vessel to free-climb; tier 3 is short. Chest with
##                     a Gem Shard + the Glowshroom on top. Maple the
##                     Mountaineer at the foot (quest "climb": Stamina Vessel).
##   Hollow Crag       (south-west of Windmere) a hollow sea-stack: walk in, climb
##                     the ledges inside the chimney to the rim and ring the
##                     summit bell. A cracked wall inside hides the Whispering
##                     Cave (bombs) with a Gem Shard.
##   Driftwood Key     (north of Windmere) a cliff with Hermit Brine's cave half
##                     way up (driftwood plank steps). Riddle -> treasure chart.
##                     A hidden ledge on the back of the cliff has a Gem Shard.
##   Skull Sandbar     (west of Windmere) dig at the X with the chart.
##   Sunken Lights     three glowing rings at sea: sail over them.
##   Gullstep Stacks   (between Spike Sands and Pebble Pile) a spiral of sea
##                     pillars, each a jump higher than the last. Stamina Vessel
##                     in the chest on the last one. Fall in and swim back.
##   The Old Aqueduct  (west, between Kelpie Cove and Monkeyshine) a ruined
##                     stone aqueduct between two sea-stacks: rubble steps up,
##                     walk the deck, jump the broken spans, scale the far stack.
##   Reefring          (between Bottle Beach and the Gullstep Stacks) three rings
##                     of sea rocks, one gap each: steer Old Rudder through the
##                     maze to the islet in the middle (bigger Quiver).
##   Echo Grotto       (east, between Bellbuoy and Mushroom Atoll) a ring of
##                     cliffs: sail Old Rudder through the arch into a hidden
##                     lagoon. Beach chest = Sea Dog Cap. Climb to the rim for the view.
## Flags: side_glowshroom, side_lamp_lit, side_chart, side_bell, side_dug,
## side_moon_met, sunk_<i>, side_crag_wall, schest_<id>.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Story = preload("res://scripts/story.gd")
const Enemies = preload("res://scripts/enemies.gd")

const LIGHT_POS := Vector3(-70, 0, 205)
const SPIRE_POS := Vector3(205, 0, -150)
const CRAG_POS := Vector3(-205, 0, 205)
const BRINE_POS := Vector3(-80, 0, -215)
const SKULL_POS := Vector3(-195, 0, -110)
const GROTTO_POS := Vector3(480, 0, 160)
const STACKS_POS := Vector3(-320, 0, 480)
const AQUA_POS := Vector3(-480, 0, 160)
const REEF_POS := Vector3(-160, 0, 480)
const REEF_RINGS := [[14.0, 0.0], [24.0, 2.3], [34.0, 4.4]]   # [radius, gap angle]
const REEF_GAP := 12.0         # metres of open water in each ring
const AQUA_Y := 10.0           # deck height of the old aqueduct
const STACK_N := 14
const STACK_R := 13.0
const STACK_DA := 0.33
const STACK_RISE := 0.85
const SUNKEN := [Vector3(480, 0, -160), Vector3(160, 0, -480), Vector3(-480, 0, -160)]

## [banner title, centre, radius] for the landmark title cards.
const TITLES := [
	["Glimmer Point", LIGHT_POS, 30.0], ["Sentinel Spire", SPIRE_POS, 34.0], ["Hollow Crag", CRAG_POS, 36.0],
	["Driftwood Key", BRINE_POS, 32.0], ["Skull Sandbar", SKULL_POS, 26.0], ["Echo Grotto", GROTTO_POS, 30.0],
	["Gullstep Stacks", STACKS_POS, 24.0], ["Reefring", REEF_POS, 40.0], ["The Old Aqueduct", AQUA_POS, 34.0],
]

const SAND := Color("f2dc9b")
const GRASS := Color("54a83c")
const ROCK := Color("8d8a99")
const DARK_ROCK := Color("6f6a7d")
const WOOD := Color("a8743f")

const SPIRE_T2 := 22.0          # height of the Sentinel's long middle face
const SPIRE_TOP := 10.0 + SPIRE_T2 + 6.0   # summit above the grass
const STAIR_N := 36
const STAIR_R := 5.6
const STAIR_DA := 0.36
const STAIR_RISE := 0.5        # walkable without jumping (step-up is 0.55)
const TOWER_H := 18.0

var world
var wick
var moonbeam
var maple
var brine
var lamp: MeshInstance3D
var lamp_light: OmniLight3D
var beam: Node3D
var campfire: Node3D
var glowshroom: Node3D
var bell: Node3D
var sunken: Array = []
var landmarks := {}         # name -> Node3D (tests / screenshots)
var t := 0.0
var title_seen := {}
var skull_crabs := false
var conch_rock: Node3D
var cat: Node3D
var chimes: Array = []
var chime_seq: Array = []
var chime_chest_pos := Vector3.ZERO
const CHIME_LEN := [0.5, 1.4, 0.9]     # short, long, middle
const CHIME_ORDER := [0, 1, 2]        # short, long, in between
var conch_shell: Node3D
var title_cd := 0.0


func build(w) -> void:
	world = w
	apply_stamina()
	_glimmer_point()
	_sentinel_spire()
	_hollow_crag()
	_driftwood_key()
	_skull_sandbar()
	_sunken_lights()
	_echo_grotto()
	_gullstep_stacks()
	_old_aqueduct()
	_reefring()
	var fol = load("res://scripts/side_followers.gd").new()
	fol.name = "MonkeyFollowers"
	add_child(fol)
	call_deferred("_wear_hat")


func _wear_hat() -> void:
	Story.refresh_hat()


static func apply_stamina() -> void:
	Game.max_stamina = 100.0 + 25.0 * float(int(Game.flags.get("stamina_vessels", 0)))


static func is_night() -> bool:
	var m = Game.main
	if m == null or not is_instance_valid(m) or not ("time_of_day" in m):
		return false
	var h := float(m.time_of_day)
	return h >= 20.0 or h < 5.0


func _isle(name: String, pos: Vector3, r: float, g: float = 2.0, grass: Color = GRASS, sand: Color = SAND) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	add_child(n)
	Toon.land(n, r + 8.0, r, -5.0, 1.0, sand)
	if g > 1.05:
		Toon.land(n, r - 3.0, r - 6.0, 1.0, g, grass)
	landmarks[name] = n
	return n


func _npc(parent: Node, who: String, look: Dictionary, pos: Vector3, talk: Callable):
	return world._npc(parent, who, look, pos, talk)


func _spot(parent: Node, pos: Vector3, prompt: String, use: Callable, can: Callable = Callable(), radius: float = 2.6) -> Spot:
	var s := Spot.new()
	s.prompt = prompt
	s.on_use = use
	s.can = can
	s.interact_radius = radius
	s.position = pos
	parent.add_child(s)
	return s


func _chest(parent: Node, pos: Vector3, id: String, on_open: Callable, rot_y: float = 0.0) -> SideChest:
	var c := SideChest.new()
	c.id = id
	c.on_open = on_open
	c.position = pos
	c.rotation_degrees.y = rot_y
	parent.add_child(c)
	return c


func _glow(parent: Node, pos: Vector3, c: Color, r: float = 0.35, rng: float = 6.0) -> MeshInstance3D:
	var b := Toon.ball(parent, r, c, pos, Vector3(1, 1.4, 1), false)
	b.material_override = Toon.mat(c, false, 1.6)
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = rng
	l.light_energy = 0.8
	l.position = pos
	parent.add_child(l)
	return b


## A square spiral of ledges just inside (or outside) a square of half-size h.
## Returns the top of the last ledge. s0 = start along the perimeter.
func _square_ledges(parent: Node, h: float, y0: float, n: int, s0: float, step: float, rise: float, c: Color, gaps: Array = []) -> Vector3:
	var y := y0
	var s := s0
	var last := Vector3.ZERO
	for i in n:
		s += step + (1.3 if i in gaps else 0.0)
		y += rise
		var p := _sq_point(h, s)
		Toon.solid_box(parent, Vector3(2.2, 0.5, 2.2), c, Vector3(p.x, y - 0.25, p.z), Vector3(0, randf_range(-6, 6), 0))
		last = Vector3(p.x, y, p.z)
	return last


## Break up a box-shaped cliff with non-colliding boulders half sunk into its
## outer faces (so climbing and walking aren't snagged). skip_side: 0 N, 1 E, 2 S, 3 W.
func _roughen(parent: Node, hx: float, hz: float, y0: float, y1: float, c: Color, n: int, skip_side: int = -1, gaps: Dictionary = {}) -> void:
	for i in n:
		var side := i % 4
		if side == skip_side:
			continue
		var u := randf_range(-1.0, 1.0)
		var y := randf_range(y0 + 0.5, y1 - 0.5)
		var r := randf_range(0.9, 1.8)
		if gaps.has(side) and absf(u * (hx if side % 2 == 0 else hz)) < float(gaps[side]):
			continue
		var p := Vector3.ZERO
		match side:
			0:
				p = Vector3(u * hx, y, -hz - r * 0.25)
			1:
				p = Vector3(hx + r * 0.25, y, u * hz)
			2:
				p = Vector3(u * hx, y, hz + r * 0.25)
			_:
				p = Vector3(-hx - r * 0.25, y, u * hz)
		var flat := Vector3(1.0, randf_range(0.5, 0.8), 0.55) if side % 2 == 0 else Vector3(0.55, randf_range(0.5, 0.8), 1.0)
		Toon.ball(parent, r, c.lightened(randf_range(-0.08, 0.08)), p, flat)


static func _sq_point(h: float, s: float) -> Vector3:
	var per := 8.0 * h
	s = fposmod(s, per)
	if s < 2.0 * h:
		return Vector3(-h + s, 0, -h)
	s -= 2.0 * h
	if s < 2.0 * h:
		return Vector3(h, 0, -h + s)
	s -= 2.0 * h
	if s < 2.0 * h:
		return Vector3(h - s, 0, h)
	s -= 2.0 * h
	return Vector3(-h, 0, h - s)


# ====================================================================== Glimmer Point

func _glimmer_point() -> void:
	var g := 2.0
	var n := _isle("GlimmerPoint", LIGHT_POS, 20.0, g)
	# tower: white with red bands, door facing Windmere (north)
	Toon.solid(n, Toon.cyl_mesh(3.0, 3.6, TOWER_H, 16), Color("f7f3ea"), Vector3(0, g + TOWER_H * 0.5, 0))
	for k in 3:
		var y := g + 3.5 + k * 5.0
		var rr := 3.6 - (y - g) / TOWER_H * 0.6 + 0.05
		Toon.cyl(n, rr, rr + 0.02, 1.4, Color("e0453a"), Vector3(0, y, 0), Vector3.ZERO, false)
	Toon.box(n, Vector3(1.6, 2.4, 0.3), Color("6b4423"), Vector3(0, g + 1.2, -3.55))
	# spiral stair round the outside
	for i in STAIR_N:
		var a := i * STAIR_DA + PI * 0.5
		var y := g + STAIR_RISE * (i + 1)
		Toon.solid_box(n, Vector3(2.2, 0.4, 1.9), Color("c9c3d6") if i % 2 == 0 else Color("b8b2c6"), Vector3(cos(a) * STAIR_R, y - 0.2, sin(a) * STAIR_R), Vector3(0, -rad_to_deg(a), 0))
	# gallery + lamp room
	var top := g + TOWER_H
	Toon.solid(n, Toon.cyl_mesh(4.6, 4.6, 0.4, 20), Color("3b3b4a"), Vector3(0, top, 0))
	var arrive := (STAIR_N - 1) * STAIR_DA + PI * 0.5
	for k in 14:
		var a := k * TAU / 14.0
		if absf(angle_difference(a, arrive)) < 0.7:
			continue
		Toon.cyl(n, 0.06, 0.06, 1.0, Color("3b3b4a"), Vector3(cos(a) * 4.4, top + 0.7, sin(a) * 4.4))
	Toon.cyl(n, 1.6, 1.6, 0.3, Color("3b3b4a"), Vector3(0, top + 0.35, 0))
	lamp = Toon.ball(n, 1.3, Color("8a8f99"), Vector3(0, top + 1.8, 0), Vector3(1, 1.1, 1), false)
	Toon.cyl(n, 0.0, 1.9, 1.4, Color("e0453a"), Vector3(0, top + 3.6, 0))
	lamp_light = OmniLight3D.new()
	lamp_light.light_color = Color("ffe9a8")
	lamp_light.omni_range = 45.0
	lamp_light.light_energy = 2.0
	lamp_light.position = Vector3(0, top + 1.8, 0)
	n.add_child(lamp_light)
	beam = Node3D.new()
	beam.position = Vector3(0, top + 1.8, 0)
	n.add_child(beam)
	var bm := Toon.box(beam, Vector3(0.5, 0.5, 26.0), Color("fff2a8"), Vector3(0, 0, 14.0), Vector3.ZERO, false)
	bm.material_override = Toon.mat(Color("fff2a8"), false, 1.2)
	bm.transparency = 0.6
	_set_lamp(Game.flag("side_lamp_lit"))
	Toon.sign_label(n, "Glimmer Point", Vector3(0, g + 1.0, -7.0), 76, Color("ffd23f"))
	# Keeper Wick waits on the gallery
	var wa := arrive + 2.2
	wick = _npc(n, "Keeper Wick", {"skin": Color("e8b896"), "shirt": Color("2b4a8a"), "pants": Color("3b3b4a"), "hair": Color("e8e2d0"), "beard": Color("e8e2d0"), "hat": "fisher", "hat_color": Color("2b4a8a"), "glasses": true}, Vector3(cos(wa) * 3.4, top + 0.2, sin(wa) * 3.4), talk_wick)
	wick.important = not Game.flag("sq_lighthouse_done")
	# beach: rowboat, crates, night campfire + Old Moonbeam
	Toon.box(n, Vector3(1.6, 0.6, 3.6), WOOD, Vector3(10, g + 0.3, 9), Vector3(0, 30, 8))
	PropsScript.crate(n, Vector3(-6, g, 8))
	PropsScript.crate(n, Vector3(-7.4, g, 6.6), "random", true)
	campfire = Node3D.new()
	campfire.position = Vector3(9, g, -6)
	n.add_child(campfire)
	for k in 6:
		var a := k * TAU / 6.0
		Toon.ball(campfire, 0.3, DARK_ROCK, Vector3(cos(a) * 0.8, 0.15, sin(a) * 0.8))
	var fl := _glow(campfire, Vector3(0, 0.45, 0), Color("ff9a3c"), 0.4, 10.0)
	fl.scale = Vector3(1, 1.8, 1)
	Toon.box(n, Vector3(2.2, 0.4, 0.6), WOOD, Vector3(9, g + 0.2, -8.2))
	moonbeam = _npc(n, "Old Moonbeam", {"skin": Color("bfe6ff"), "shirt": Color("8fb8e8"), "pants": Color("6a8ac0"), "hair": Color("f4f8ff"), "beard": Color("f4f8ff"), "hat": "captain", "hat_color": Color("dfefff")}, Vector3(9, g, -8.6), talk_moonbeam)
	moonbeam.important = not Game.flag("side_moon_met")


func _set_lamp(on: bool) -> void:
	if lamp:
		lamp.material_override = Toon.mat(Color("fff2a8"), false, 2.5) if on else Toon.mat(Color("8a8f99"), true, 0.0)
	if lamp_light:
		lamp_light.visible = on
	if beam:
		beam.visible = on


func talk_wick() -> void:
	if Game.flag("side_letter1") and not Game.flag("side_letter2"):
		await Game.say([
			["Keeper Wick", "A letter? From BRINE? That old barnacle still owes me a rowboat."],
			["Keeper Wick", "\"Dear Wick. You were wrong about the stars. Love, Brine.\" ...Forty years and he's still on about the stars."],
			["Keeper Wick", "Take him my reply. And tell him the North Star does NOT wobble."],
		])
		Game.set_flag("side_letter2")
		return
	if Game.flag("sq_lighthouse_done"):
		var lines := {
			"start": "Light's on, sea's calm. That's the whole job. Well, that and talking to gulls.",
			"keeps": "Three Keeps woke up the night the light went out. Coincidence? I've been a keeper forty years. There are no coincidences. There are only gulls.",
			"one": "One Keep fallen! I saw the Gloam lift off it from up here. Like smoke off a blown-out candle.",
			"two": "Two Sigils! The sea's been glittering at night. You're doing that, you know.",
			"citadel": "That dark castle out there... my light reaches it now. Sail by the beam, girl. It'll bring you home.",
			"rescued": "Your brother's back! I saw two little figures on Old Rudder's deck through my glass. I may have cried. Lens fog. Lens fog.",
		}
		var wl := str(lines.get(Story.progress_tag(), lines["start"]))
		if is_night() and randf() < 0.5:
			wl = ["Night shift! Best shift. The light does all the work and I eat biscuits.", "See that ghost by the campfire? That's Moonbeam. Lovely fellow. Terrible at cards. Cheats. Can see through them."].pick_random()
		Game.say([["Keeper Wick", wl]])
		return
	if Game.flag("side_glowshroom"):
		await Game.say([
			["Keeper Wick", "Is that... a GLOWSHROOM? From the top of the Sentinel?! You climbed THAT? I get winded climbing into bed!"],
			["Keeper Wick", "Into the lamp it goes. Glowshrooms burn for a hundred years if you're polite to them. ...Thank you, mushroom."],
		])
		Game.set_flag("side_glowshroom", false)
		Game.set_flag("side_lamp_lit")
		_set_lamp(true)
		Sfx.play("chest")
		if Game.hud:
			Game.hud.toast("The Glimmer Point light blazes back to life!", 3.5)
		await Game.say([["Keeper Wick", "LOOK at her shine! Ships can find Windmere again. Take this, keeper's thanks."]])
		await Story.give_shard("lighthouse")
		await Story.give_cosmetic("keeper_cap")
		Story.finish_quest("lighthouse")
		wick.important = false
		return
	if Game.flag("sq_lighthouse"):
		Game.say([["Keeper Wick", "Still dark, still dark. A Glowshroom grows on the very top of the Sentinel Spire, north-east of Windmere. Mind the climb. Rest on the ledges!"]])
		return
	await Game.say([
		["Keeper Wick", "Puff... puff... You came all the way up the stairs? Thirty-six of 'em. I counted. Every morning. Out loud."],
		["Keeper Wick", "I'm Wick. I keep the light. Or I DID, until it went out the night those Keeps woke up. Now ships bump into Windmere. Windmere does not enjoy it."],
		["Keeper Wick", "Only a Glowshroom will relight her. One grows at the tip-top of the Sentinel Spire, north-east of Windmere. A big stone needle. You can't miss it. Ships do, but you won't."],
		["Wren", "I'll bring you one!"],
		["Keeper Wick", "Rest on the ledges on the way up. A tired climber is a falling climber. A falling climber is a pancake."],
	])
	Story.start_quest("lighthouse")


## The Gale Conch errand. Returns true if Moonbeam talked about it.
func _moonbeam_conch() -> bool:
	if Game.has("conch"):
		return false
	if Game.flag("side_conch_shell"):
		await Game.say([
			["Old Moonbeam", "Alder's conch! Still smells of him. Salt and burnt toast."],
			["Old Moonbeam", "Hold still. A ghost's breath is just the thing for tuning shells. Hoooo..."],
		])
		await Game.give_item("conch")
		Story.finish_quest("conch")
		await Game.say([["Old Moonbeam", "Blow it and the wind turns where you look. Alder used it to win races. He never admitted it."]])
		return true
	if Story.sigils() >= 2 and not Game.flag("sq_conch"):
		await Game.say([
			["Old Moonbeam", "Two Sigils! Then you're ready for this. Alder had a conch that could call the wind."],
			["Old Moonbeam", "He hid it in the Echo Grotto, east of Windmere. On the rock by the little beach. Bring it here at night and I'll tune it."],
		])
		Story.start_quest("conch")
		return true
	if Game.flag("sq_conch"):
		Game.say([["Old Moonbeam", "The Echo Grotto, east of Windmere. Sail in through the arch. The shell's on the rock by the beach."]])
		return true
	if randf() < 0.3:
		Game.say([["Old Moonbeam", "Come back when you've two Wind Sigils. I've something of Alder's to give you."]])
		return true
	return false


func talk_moonbeam() -> void:
	if not Game.flag("side_moon_met"):
		Game.set_flag("side_moon_met")
		moonbeam.important = false
		await Game.say([
			["Old Moonbeam", "Oh! A living person! Sit, sit. The fire's warm. I'm not, but the fire is."],
			["Old Moonbeam", "I'm Moonbeam. I sailed these waters with a fellow called Alder, long ago. Your nose looks just like his. Ambitious."],
			["Wren", "You knew Grandpa?! Wait... are you a GHOST?"],
			["Old Moonbeam", "Only at night. In the daytime I'm a nap. Here, stardust. I collected it off the waves. It's worth a few {cur} to the living."],
		])
		Game.add_glass(40)
		if Game.hud:
			Game.hud.toast("+40 {cur}", 2.5)
		return
	if await _moonbeam_conch():
		return
	var tips := [
		"Where the water glows in rings, something shiny sleeps below. Sail over it and Old Rudder will grumble it up.",
		"Hermit Brine's cliff has a back side. Nobody ever looks at the back side of anything.",
		"The Hollow Crag hums. Hollow things hum. Inside, one wall hums louder than the others... BOOM, as Alder used to say.",
		"Count the stars over the Sentinel Spire. There's always one more than you counted.",
		"Rest when your arms shake, child. Every cliff has a ledge if you look for it.",
		"East of Windmere there's a ring of cliffs with a door just big enough for a boat. Shout inside. Something shouts back.",
	]
	var by_prog := {
		"rescued": "Your brother's home. Alder would've danced. Badly. He was a TERRIBLE dancer.",
		"citadel": "The Citadel's up. Alder fought the Gloam once, you know. He said the trick was to never let it see you scared. ...He was scared the whole time.",
		"two": "Two Sigils hum in your bag. I can hear them from here. They sing like sailors. Off-key.",
	}
	var tag := Story.progress_tag()
	var line: String = str(by_prog[tag]) if by_prog.has(tag) and randf() < 0.5 else str(tips.pick_random())
	Game.say([["Old Moonbeam", line]])


# ====================================================================== Sentinel Spire

func _sentinel_spire() -> void:
	var g := 2.0
	var n := _isle("SentinelSpire", SPIRE_POS, 24.0, g, Color("7aa84a"))
	for i in 7:
		var a := i * TAU / 7.0 + 0.3
		Toon.rock(n, Vector3(cos(a) * 25.5, 0.6, sin(a) * 25.5), randf_range(1.4, 2.6), ROCK)
	# three tiers; each tier top is a rest ledge for the next climb
	Toon.solid_box(n, Vector3(12, 10, 12), ROCK, Vector3(0, g + 5.0, 0))
	# tier 2: one long sheer face (22 m, no ledges). Needs more than the
	# starting stamina: Maple's Stamina Vessel makes it.
	Toon.solid_box(n, Vector3(8, SPIRE_T2, 8), ROCK.darkened(0.05), Vector3(0, g + 10.0 + SPIRE_T2 * 0.5, 0), Vector3(0, 8, 0))
	Toon.solid_box(n, Vector3(5, 6, 5), ROCK.darkened(0.1), Vector3(0, g + 13.0 + SPIRE_T2, 0), Vector3(0, -6, 0))
	_roughen(n, 6.0, 6.0, g, g + 10.0, ROCK, 24, -1, {2: 3.0})
	# moss and old banners
	for k in 4:
		var a := k * PI * 0.5 + 0.4
		Toon.box(n, Vector3(3.0, 0.15, 3.0), Color("5c9a3c"), Vector3(cos(a) * 4.4, g + 10.05, sin(a) * 4.4), Vector3.ZERO, false)
	Toon.cyl(n, 0.08, 0.08, 4.0, Color("6b4423"), Vector3(1.6, g + SPIRE_TOP + 2.0, 1.6))
	Toon.box(n, Vector3(1.6, 1.0, 0.05), Color("e0453a"), Vector3(2.4, g + SPIRE_TOP + 3.3, 1.6), Vector3.ZERO, false)
	# tier 1: crumbling steps up the south-west corner (no climbing needed)
	for i in 9:
		if i == 3:
			continue    # a broken step: hop the gap
		var p := Vector3(-7.2 + i * 1.6, g + 1.25 * (i + 1 if i < 3 else i), 7.3 if i < 5 else 7.3 - (i - 4) * 0.2)
		Toon.solid_box(n, Vector3(1.8, 0.5, 2.2), Color("b8b2c6"), p - Vector3(0, 0.25, 0), Vector3(0, randf_range(-8, 8), 0))
	# a little sky alcove half way up tier 1's west face (climb to it)
	var al := Vector3(-7.3, g + 5.0, -1.5)
	Toon.solid_box(n, Vector3(2.8, 0.5, 3.0), Color("b8b2c6"), al - Vector3(0, 0.25, 0))
	Toon.solid_box(n, Vector3(2.8, 0.5, 3.0), ROCK.darkened(0.1), al + Vector3(0, 2.6, 0))
	Toon.solid_box(n, Vector3(2.8, 2.6, 0.4), ROCK.darkened(0.1), al + Vector3(0, 1.3, -1.3))
	_chest(n, al + Vector3(0.2, 0, 0.4), "schest_alcove", _alcove_chest, -90)
	_glow(n, al + Vector3(0.6, 1.9, -0.9), Color("ffcf7a"), 0.18, 5.0)
	var top := g + SPIRE_TOP
	_chest(n, Vector3(-0.8, top, 0.6), "schest_sentinel", _shard_chest.bind("sentinel"), 180)
	if not Game.flag("side_glowshroom") and not Game.flag("side_lamp_lit"):
		glowshroom = Node3D.new()
		glowshroom.position = Vector3(1.2, top, -1.0)
		n.add_child(glowshroom)
		Toon.cyl(glowshroom, 0.12, 0.16, 0.6, Color("e8e2ff"), Vector3(0, 0.3, 0))
		var cap := _glow(glowshroom, Vector3(0, 0.7, 0), Color("7af0ff"), 0.45, 8.0)
		cap.scale = Vector3(1.3, 0.6, 1.3)
		var sp := _spot(glowshroom, Vector3.ZERO, "Pick the Glowshroom", _pick_glowshroom, Callable(), 2.2)
		sp.name = "GlowSpot"
	PropsScript.signpost(n, Vector3(-1.4, top, -1.4), "Carved stone", ["\"From here you can see every island my boat ever bumped into.\" -- A.", "(Grandpa Alder was here!)"], 45)
	# Maple the Mountaineer at the foot
	maple = _npc(n, "Maple the Mountaineer", {"skin": Color("c98b5e"), "shirt": Color("e0453a"), "pants": Color("4a3a2b"), "hair": Color("1d140e"), "hair_style": "bun", "hat": "bandana", "hat_color": Color("ffd23f")}, Vector3(-4, g, 12), talk_maple)
	maple.important = not Game.flag("sq_climb_done")
	Toon.box(n, Vector3(1.0, 1.2, 0.6), Color("3f6fd9"), Vector3(-5.4, g + 0.6, 12.6), Vector3(0, 20, 0))   # backpack
	Toon.cyl(n, 0.6, 0.6, 0.6, Color("c9a26b"), Vector3(-2.6, g + 0.3, 13.4))   # coil of rope


func _alcove_chest() -> void:
	Game.add_glass(30)
	await Game.say([["★ Sky alcove!", "30 {cur}. Carved inside the lid: \"A + M were here. M fell off. A laughed.\""]])


func _pick_glowshroom() -> void:
	Game.set_flag("side_glowshroom")
	Sfx.play("glass")
	Music.stinger("item_get")
	if is_instance_valid(glowshroom):
		glowshroom.queue_free()
	glowshroom = null
	var lines: Array = [["★ Glowshroom!", "A mushroom that glows like a little moon. It's warm, and it's humming. Mushrooms shouldn't hum."]]
	if Game.flag("sq_lighthouse"):
		lines.append(["Wren", "Keeper Wick's lamp! Back to Glimmer Point, south of Windmere."])
	else:
		lines.append(["Wren", "Somebody, somewhere, needs a glowing mushroom. I just know it."])
	await Game.say(lines)


func _shard_chest(id: String) -> void:
	await Story.give_shard(id)
	if id == "cave":
		Story.finish_quest("cave")


func talk_maple() -> void:
	if Game.flag("sq_climb_done"):
		var lines := [
			"Arms like noodles? Good. That's how you know they're working.",
			"I climbed the Sentinel in nine minutes once. Then I sat on top for nine hours because I was scared of going down.",
			"Pro tip: jump off the top into the sea. Faster. Wetter. Terrifying.",
			"I left a spare charm on the Gullstep Stacks, between Spike Sands and Pebble Pile. Jump for it.",
		]
		if Story.progress_tag() == "rescued":
			lines.append("Heard your brother's home. Bring him here, I'll teach him to climb. Everyone in your family seems to end up on top of something.")
		Game.say([["Maple", str(lines.pick_random())]])
		return
	if Game.flag("side_bell"):
		await Game.say([
			["Maple", "I HEARD that bell from here! DONG! You climbed the Hollow Crag's chimney! Your grip's getting strong, kid."],
			["Maple", "Here. My old climbing charm. It's a Stamina Vessel. You'll hang on longer, climb higher and complain less."],
		])
		await Story.give_stamina_vessel()
		Story.finish_quest("climb")
		maple.important = false
		return
	if Game.flag("sq_climb"):
		Game.say([["Maple", "The Hollow Crag is south-west of Windmere. Walk into the hollow, climb the ledges up the inside, ring the bell on the rim. I'll hear it. I hear EVERYTHING. It's a curse."]])
		return
	await Game.say([
		["Maple", "Whoa there! Going UP the Sentinel? In THOSE arms? The middle face is twenty-two metres of nothing. No ledges. You'll run out of puff halfway."],
		["Maple", "Rest on every ledge you find. Let go before your stamina runs dry or you'll be a Wren-shaped hole in the sand."],
		["Maple", "Want to train? Climb the Hollow Crag south-west of Windmere and ring the bell on its rim. Do that, and I'll give you something that helps."],
	])
	Story.start_quest("climb")


# ====================================================================== Hollow Crag

func _hollow_crag() -> void:
	var g := 2.0
	var n := _isle("HollowCrag", CRAG_POS, 26.0, g, Color("6f9a4a"))
	var H := 18.0
	var outer := 11.0      # half-size of the outside of the walls
	var th := 3.0
	var inner := outer - th
	var cy := g + H * 0.5
	# north, east, west walls
	Toon.solid_box(n, Vector3(outer * 2.0, H, th), DARK_ROCK, Vector3(0, cy, -outer + th * 0.5))
	# east wall has a low doorway (z -1.8..1.8) into the Whispering Cave, sealed by a cracked wall
	var ew := outer - th - 1.8
	Toon.solid_box(n, Vector3(th, H, ew), DARK_ROCK, Vector3(outer - th * 0.5, cy, -1.8 - ew * 0.5))
	Toon.solid_box(n, Vector3(th, H, ew), DARK_ROCK, Vector3(outer - th * 0.5, cy, 1.8 + ew * 0.5))
	Toon.solid_box(n, Vector3(th, H - 3.6, 3.6), DARK_ROCK, Vector3(outer - th * 0.5, g + 3.6 + (H - 3.6) * 0.5, 0))
	Toon.solid_box(n, Vector3(th, H, outer * 2.0 - th * 2.0), DARK_ROCK, Vector3(-outer + th * 0.5, cy, 0))
	# south wall with a doorway (4 wide, 4.5 tall)
	var side_w := outer - 2.0
	Toon.solid_box(n, Vector3(side_w, H, th), DARK_ROCK, Vector3(-2.0 - side_w * 0.5, cy, outer - th * 0.5))
	Toon.solid_box(n, Vector3(side_w, H, th), DARK_ROCK, Vector3(2.0 + side_w * 0.5, cy, outer - th * 0.5))
	Toon.solid_box(n, Vector3(4.0, H - 4.5, th), DARK_ROCK, Vector3(0, g + 4.5 + (H - 4.5) * 0.5, outer - th * 0.5))
	# boulders hugging the outside so it reads as a sea-stack, not a box
	for k in 10:
		var a := k * TAU / 10.0 + 0.2
		if absf(angle_difference(a, PI * 0.5)) < 0.45 or absf(angle_difference(a, 0.0)) < 0.5:
			continue
		Toon.rock(n, Vector3(cos(a) * (outer + 1.0), g + randf_range(1.0, 4.0), sin(a) * (outer + 1.0)), randf_range(2.4, 3.6), ROCK, 0.8)
	_roughen(n, outer, outer, g, g + H, DARK_ROCK, 44, -1, {1: 5.0, 2: 4.0})
	Toon.ball(n, 2.0, Color("6f9a4a"), Vector3(-outer + 1.0, g + H, -outer + 1.0), Vector3(1.2, 0.4, 1.2))
	Toon.palm(n, Vector3(outer - 1.5, g + H, -outer + 1.5), 4.5, 20)
	# crystals glowing inside the chimney
	for k in 6:
		var a := k * TAU / 6.0
		_glow(n, Vector3(cos(a) * (inner - 0.4), g + 1.5 + k * 2.5, sin(a) * (inner - 0.4)), Color("9ad7ff") if k % 2 == 0 else Color("c79aff"), 0.3, 7.0)
	# ledges spiral up the inside walls to the rim
	var last := _square_ledges(n, inner - 1.1, g, 17, inner * 6.0 - 0.5, 3.0, 1.0, ROCK.lightened(0.1), [5, 11])
	# a last little ledge right under the rim so it's an easy step up
	Toon.solid_box(n, Vector3(2.2, 0.5, 2.2), ROCK.lightened(0.1), Vector3(last.x * 1.05, g + H - 0.6, last.z * 1.05))
	# the summit bell on the north rim
	var rim := g + H
	bell = Node3D.new()
	bell.position = Vector3(0, rim, -outer + th * 0.5)
	n.add_child(bell)
	Toon.cyl(bell, 0.1, 0.1, 3.0, Color("6b4423"), Vector3(-1.0, 1.5, 0))
	Toon.cyl(bell, 0.1, 0.1, 3.0, Color("6b4423"), Vector3(1.0, 1.5, 0))
	Toon.box(bell, Vector3(2.4, 0.2, 0.2), Color("6b4423"), Vector3(0, 3.0, 0))
	Toon.cyl(bell, 0.25, 0.7, 1.0, Color("ffd23f"), Vector3(0, 2.3, 0))
	_spot(bell, Vector3(0, 0.2, 0), "Ring the bell", _ring_bell, Callable(), 2.8)
	# the Whispering Cave: a little room behind the east wall's cracked doorway
	var nook := Vector3(outer, g, 0)
	Toon.solid_box(n, Vector3(5, 4.5, 0.6), DARK_ROCK, nook + Vector3(2.0, 2.25, -3.0))
	Toon.solid_box(n, Vector3(5, 4.5, 0.6), DARK_ROCK, nook + Vector3(2.0, 2.25, 3.0))
	Toon.solid_box(n, Vector3(0.6, 4.5, 6.6), DARK_ROCK, nook + Vector3(4.5, 2.25, 0))
	Toon.solid_box(n, Vector3(5.6, 0.6, 6.6), DARK_ROCK, nook + Vector3(2.0, 4.8, 0))
	_glow(n, nook + Vector3(3.0, 3.2, 1.8), Color("c79aff"), 0.3, 6.0)
	_chest(n, nook + Vector3(3.0, 0, 0), "schest_cave", _shard_chest.bind("cave"), -90)
	PropsScript.signpost(n, nook + Vector3(2.2, 0, -2.2), "Whispering stone", ["The stone whispers: \"...the Gloam fears the wind... the wind fears nothing... except maybe Old Rudder's singing...\"", "(Somebody scratched \"A + M, best crew\" underneath.)"], -90)
	if not Game.flag("side_crag_wall"):
		var cw := CaveWall.new()
		cw.id = "side_crag_wall"
		cw.size = Vector3(3.0, 3.6, 3.6)
		cw.position = Vector3(outer - th * 0.5, g, 0)
		n.add_child(cw)
		landmarks["CaveWall"] = cw
	Toon.sign_label(n, "Hollow Crag", Vector3(0, g + 6.0, outer + 2.5), 76, Color("ffd23f"))


func _ring_bell() -> void:
	Sfx.play("chest")
	if bell:
		var tw := create_tween()
		tw.tween_property(bell, "rotation:z", 0.25, 0.12)
		tw.tween_property(bell, "rotation:z", -0.2, 0.2)
		tw.tween_property(bell, "rotation:z", 0.0, 0.25)
	if Game.flag("side_bell"):
		Game.hud.toast("DONNNG! (The bell sounds great. You feel great.)", 2.5)
		return
	Game.set_flag("side_bell")
	if Game.rig and Game.rig.has_method("shake"):
		Game.rig.shake(0.3)
	var lines: Array = [["★", "DONNNNG! The bell rolls out across the sea. Somewhere far away, a mountaineer cheers."]]
	if Game.flag("sq_climb"):
		lines.append(["Wren", "Maple must have heard that. Back to the Sentinel Spire!"])
	else:
		lines.append(["Squall", "Great view. Great bell. Can we go before you ring it again? My ears are ringing. My FEATHERS are ringing."])
	await Game.say(Story.cast(lines))


# ====================================================================== Driftwood Key

func _driftwood_key() -> void:
	var g := 2.0
	var n := _isle("DriftwoodKey", BRINE_POS, 22.0, g, Color("8fae4a"))
	# the cliff: lower block, then an upper block with a cave notch on the south face
	Toon.solid_box(n, Vector3(14, 7, 14), ROCK, Vector3(0, g + 3.5, 0))
	Toon.solid_box(n, Vector3(14, 7, 8), ROCK, Vector3(0, g + 10.5, -3.0))
	Toon.solid_box(n, Vector3(4, 7, 6), ROCK, Vector3(-5.0, g + 10.5, 4.0))
	Toon.solid_box(n, Vector3(4, 7, 6), ROCK, Vector3(5.0, g + 10.5, 4.0))
	Toon.solid_box(n, Vector3(6, 3, 6), ROCK, Vector3(0, g + 12.5, 4.0))
	Toon.box(n, Vector3(14.4, 0.3, 14.4), Color("6fa84a"), Vector3(0, g + 14.1, 0), Vector3.ZERO, false)
	_roughen(n, 7.0, 7.0, g, g + 14.0, ROCK, 36, -1, {2: 6.0})
	Toon.palm(n, Vector3(4.5, g + 14.2, -4.5), 5.0, 15)
	# driftwood plank steps up the south face to the cave
	for i in 5:
		var x := -4.5 + (i % 2) * 3.2 if i < 4 else 1.6
		Toon.solid_box(n, Vector3(2.8, 0.3, 1.8), WOOD.darkened(0.1 * (i % 2)), Vector3(x, g + 1.2 * (i + 1) - 0.15, 7.9), Vector3(0, 0, randf_range(-4, 4)))
	Toon.solid_box(n, Vector3(3.0, 0.3, 1.8), WOOD, Vector3(0, g + 6.85, 7.9))
	# Brine's cave: a hammock, a lantern, a pile of junk he calls treasure
	var cave := Vector3(0, g + 7.0, 3.0)
	_glow(n, cave + Vector3(-2.2, 2.4, -1.5), Color("ffcf7a"), 0.25, 8.0)
	Toon.box(n, Vector3(2.6, 0.12, 1.0), Color("e8c48a"), cave + Vector3(1.4, 1.1, -1.6), Vector3(0, 0, 6), false)
	for k in 5:
		Toon.ball(n, 0.35, [Color("8a5a2b"), Color("c9c3d6"), Color("ffd23f")][k % 3], cave + Vector3(-1.8 + k * 0.3, 0.3, 1.4 - k * 0.2))
	brine = _npc(n, "Hermit Brine", {"skin": Color("d9a77a"), "shirt": Color("8a7a5a"), "pants": Color("5a4a3b"), "hair": Color("c9c3d6"), "beard": Color("c9c3d6"), "hair_style": "long", "hat": "straw"}, cave + Vector3(0.5, 0, 0), talk_brine)
	brine.important = not Game.flag("side_chart")
	# the hidden ledge on the BACK of the cliff (north face), with a chest
	Toon.solid_box(n, Vector3(4.0, 0.5, 2.6), ROCK.lightened(0.1), Vector3(2.0, g + 9.75, -8.3))
	_chest(n, Vector3(2.0, g + 10.0, -8.3), "schest_ledge", _shard_chest.bind("ledge"), 180)
	Toon.ball(n, 0.6, Color("5c9a3c"), Vector3(0.4, g + 10.2, -8.6), Vector3(1.2, 0.6, 1))
	# the clifftop chime puzzle: ring the three chimes in the gulls' order
	var top := g + 14.0
	for k in 3:
		var cp := Vector3(-4.0 + k * 3.0, top, -3.5)
		Toon.cyl(n, 0.08, 0.08, 2.6, WOOD, cp + Vector3(0, 1.3, 0))
		Toon.box(n, Vector3(1.0, 0.08, 0.08), WOOD, cp + Vector3(0.4, 2.55, 0), Vector3.ZERO, false)
		var ln: float = CHIME_LEN[k]
		var tube := Toon.cyl(n, 0.13, 0.13, ln, Color("e8c84a"), cp + Vector3(0.8, 2.5 - ln * 0.5, 0), Vector3.ZERO, true, 10)
		chimes.append(tube)
		_spot(n, cp + Vector3(0.4, 0, 0.6), "Ring the chime", _ring_chime.bind(k), func(): return not Game.flag("side_chimes"), 1.8)
	PropsScript.signpost(n, Vector3(4.5, top, 1.5), "Weathered sign", ["\"Short, then long, then in between.", "That's how the gulls sing at dawn.\" -- Brine"], 180)
	chime_chest_pos = Vector3(0.5, top, 1.5)
	if Game.flag("side_chimes"):
		_chest(n, chime_chest_pos, "schest_chimes", _chime_chest, 180)
	Toon.sign_label(n, "Driftwood Key", Vector3(0, g + 1.0, 11.0), 76, Color("ffd23f"))


func _ring_chime(k: int) -> void:
	Sfx.play("target", 0.0, -2.0 + k)
	if k < chimes.size():
		var tw := create_tween()
		tw.tween_property(chimes[k], "rotation:z", 0.35, 0.1)
		tw.tween_property(chimes[k], "rotation:z", -0.25, 0.15)
		tw.tween_property(chimes[k], "rotation:z", 0.0, 0.2)
	chime_seq.append(k)
	var want: Array = CHIME_ORDER.slice(0, chime_seq.size())
	if chime_seq != want:
		chime_seq.clear()
		Game.hud.toast("Clonk. That didn't sound right. (The gulls snicker.)", 2.5)
		return
	if chime_seq.size() < CHIME_ORDER.size():
		Game.hud.toast(["Ting!", "Tong!", "Tang!"][k], 1.0)
		return
	Game.set_flag("side_chimes")
	chime_seq.clear()
	Sfx.play("chest")
	Game.hud.toast("The chimes ring together... and a chest rises out of the turf!", 3.0)
	var n: Node3D = landmarks["DriftwoodKey"]
	var c := _chest(n, chime_chest_pos - Vector3(0, 1.0, 0), "schest_chimes", _chime_chest, 180)
	var tw2 := create_tween()
	tw2.tween_property(c, "position:y", chime_chest_pos.y, 0.8).set_trans(Tween.TRANS_BACK)


func _chime_chest() -> void:
	Game.add_glass(40)
	await Game.say([["★ Clifftop treasure!", "40 {cur} and a cap made of gull feathers. The gulls look offended."]])
	await Story.give_cosmetic("feather_cap")


func talk_brine() -> void:
	if Game.flag("side_letter2") and not Game.flag("sq_letters_done"):
		await Game.say([
			["Hermit Brine", "He wrote BACK? Give it here. \"The North Star does not wobble.\" HA! It wobbles when I squint."],
			["Hermit Brine", "Thank you, girl. Here, my old bomb satchel. Holds more boom. I never needed it. I'm a hermit, I don't do boom."],
		])
		Game.max_bombs += 10
		Game.add_bombs(10)
		Story.finish_quest("letters")
		await Game.say([["★ Bigger Bomb Bag!", "You can now carry %d bombs." % Game.max_bombs]])
		return
	if Game.flag("side_dug") and not Game.flag("side_letter1"):
		await Game.say([
			["Hermit Brine", "You found my treasure! Then you're trustworthy. Mostly. Could you take a letter to Wick, the lighthouse keeper at Glimmer Point?"],
			["Hermit Brine", "We argue about the stars. Have done for forty years. It's my turn."],
		])
		Game.set_flag("side_letter1")
		Story.start_quest("letters")
		return
	if Game.flag("side_chart"):
		var lines := {
			"start": "Dug it up yet? The X is on the skull sandbar west of Windmere. Skulls point the way. Skulls are helpful like that.",
			"keeps": "The Keeps woke up. I felt it in my knees. My knees are never wrong. My knees predicted the Great Soup Flood.",
			"one": "One Keep down! I celebrated by eating a whole crab. Shell and all. I regret it.",
			"two": "Two Keeps! You're making the rest of us hermits look lazy.",
			"citadel": "That castle in the sea... I'd hide in my cave, if I wasn't already in my cave.",
			"rescued": "You brought your brother home! Come by sometime, both of you. I'll show you my junk. My TREASURE. Same thing.",
		}
		var tag := Story.progress_tag()
		if not Game.flag("side_dug"):
			tag = "start"
		var bl := str(lines.get(tag, lines["start"]))
		if is_night() and randf() < 0.5:
			bl = "Shh. I'm counting stars. Four thousand and six. Four thousand and... you made me lose count. Start again. One."
		Game.say([["Hermit Brine", bl]])
		return
	if not Game.flag("side_brine_met"):
		Game.set_flag("side_brine_met")
		await Game.say([
			["Hermit Brine", "A VISITOR! Up my planks! Nobody climbs my planks. Except crabs. And they never knock."],
			["Hermit Brine", "I'm Brine. I've lived in this cave thirty years. I have a TREASURE CHART. I'll give it to anyone clever enough to answer my riddle."],
		])
		Story.start_quest("chart")
	var opts := ["A river", "Old Rudder", "A sleepy horse", "Squall"]
	var r: int = await Game.ask("Hermit Brine", "I have a mouth but never eat. I have a bed but never sleep. I run and run but have no feet. What am I?", opts)
	match r:
		0:
			await Game.say([
				["Hermit Brine", "A RIVER! Correct! Oh, I hate it when they get it right. I love it. I hate it."],
				["Hermit Brine", "Here's my chart. The X sits on a sandbar shaped like a skull, west of Windmere, on the way to Kelpie Cove. Bring a strong back."],
				["★ Treasure Chart!", "A crinkly old chart. There's a skull, an X and a coffee stain shaped like a duck."],
			])
			Game.set_flag("side_chart")
			brine.important = false
			Story.finish_quest("chart")
			Story.start_quest("dig")
		1:
			Game.say([["Hermit Brine", "Old Rudder? He has a mouth and never stops using it. Wrong! Think about it and climb back up."]])
		2:
			Game.say([["Hermit Brine", "A sleepy horse has a bed AND sleeps in it. Lucky horse. Wrong!"]])
		_:
			Game.say([["Hermit Brine", "Squall has feet. Rude little feet. Wrong!"]])


# ====================================================================== Skull Sandbar

func _skull_sandbar() -> void:
	var g := 1.2
	var n := _isle("SkullSandbar", SKULL_POS, 16.0, g, SAND.lightened(0.05))
	# a skull of rocks: cranium ring, two dark eye pits, teeth
	for k in 12:
		var a := PI + k * PI / 11.0
		Toon.rock(n, Vector3(cos(a) * 9.0, 0.8, sin(a) * 7.0 - 1.0), 1.1, Color("e8e2d0"), 0.6)
	for sx in [-1.0, 1.0]:
		Toon.rock(n, Vector3(sx * 3.4, 1.0, -2.5), 1.5, Color("2b2f45"), 0.5)
	for k in 5:
		Toon.box(n, Vector3(0.9, 0.5, 0.6), Color("f4efe2"), Vector3(-2.4 + k * 1.2, g + 0.25, 4.0))
	Toon.palm(n, Vector3(10, g, 6), 5.5, 20)
	# Snapjacks guard the X: they scuttle out when Wren comes close (see _process)
	var x := Vector3(0, g, -5.5)
	if not Game.flag("side_dug"):
		for r in [45, -45]:
			Toon.box(n, Vector3(2.6, 0.06, 0.45), Color("d94848"), x + Vector3(0, 0.03, 0), Vector3(0, r, 0), false)
	_spot(n, x, "Dig", _dig, func(): return not Game.flag("side_dug"), 2.4)
	if Game.flag("side_dug"):
		_chest(n, x, "schest_dig", Callable(), 0)
	landmarks["SkullX"] = n


func _dig() -> void:
	if not Game.flag("side_chart"):
		Game.say([["Wren", "There's a big X drawn in the sand. ...Probably just a seagull being dramatic. If only I had a map that said what's here."]])
		return
	Game.set_flag("side_dug")
	Sfx.play("explosion", 0.1, -14.0)
	if Game.hud:
		Game.hud.toast("Dig, dig, dig...", 1.5)
	var n: Node3D = landmarks["SkullSandbar"]
	var c := _chest(n, Vector3(0, 0.0, -5.5), "schest_dig", Callable(), 0)
	c.opened = true
	var tw := create_tween()
	tw.tween_property(c, "position:y", 1.2, 0.8).set_trans(Tween.TRANS_BACK)
	await tw.finished
	await c.open_lid()
	Game.add_glass(100)
	await Game.say([["★ Brine's Treasure!", "Under the X: a chest with 100 {cur}, a gold tooth (gross), and a sliver of something glowing red."]])
	await Story.give_shard("dig")
	Story.finish_quest("dig")


# ====================================================================== Sunken lights

func _sunken_lights() -> void:
	for i in SUNKEN.size():
		if Game.flag("sunk_%d" % i):
			continue
		var r := SunkenRing.new()
		r.isle = self
		r.idx = i
		r.position = SUNKEN[i]
		add_child(r)
		sunken.append(r)


func sunken_found() -> int:
	var n := 0
	for i in SUNKEN.size():
		if Game.flag("sunk_%d" % i):
			n += 1
	return n


func haul(r) -> void:
	Game.set_flag("sunk_%d" % r.idx)
	Story.start_quest("sunken")
	sunken.erase(r)
	r.queue_free()
	Sfx.play("splash")
	var n := sunken_found()
	var lines: Array = []
	if n == 1:
		lines.append(["Old Rudder", "Glowing water. That means something shiny sank here. Hold the tiller, I'll fish it up with my... I don't have hands. Hold on."])
		lines.append(["★", "Old Rudder dips low, grumbles something about his barnacles, and bobs back up with a crusty chest on his bow."])
	else:
		lines.append(["Old Rudder", ["Another one. The sea's a terrible place to keep your valuables.", "Hrrrnnngh. Got it. My keel's going to feel that tomorrow."][n % 2]])
	Game.add_glass(50)
	lines.append(["★ Sunken treasure! (%d/3)" % n, "50 {cur}, slightly soggy."])
	await Game.say(lines)
	if n >= SUNKEN.size():
		await Game.say(Story.cast([["Squall", "That's all three. Do I get a cut? I watched. Watching is WORK."]]))
		await Story.give_shard("sunken")
		Story.finish_quest("sunken")


# ====================================================================== Echo Grotto

func _echo_grotto() -> void:
	var n := Node3D.new()
	n.name = "EchoGrotto"
	n.position = GROTTO_POS
	add_child(n)
	landmarks["EchoGrotto"] = n
	var o := 17.0       # outer half-size
	var th := 5.0
	var H := 15.0
	var y0 := -6.0
	var cy := y0 + H * 0.5 + 3.0
	var hh := H + 6.0
	# north, south, east walls; west wall has a 10-wide arch at the waterline
	Toon.solid_box(n, Vector3(o * 2.0, hh, th), ROCK, Vector3(0, cy, -o + th * 0.5))
	Toon.solid_box(n, Vector3(o * 2.0, hh, th), ROCK, Vector3(0, cy, o - th * 0.5))
	Toon.solid_box(n, Vector3(th, hh, o * 2.0 - th * 2.0), ROCK, Vector3(o - th * 0.5, cy, 0))
	var seg := o - th - 5.0
	Toon.solid_box(n, Vector3(th, hh, seg), ROCK, Vector3(-o + th * 0.5, cy, -5.0 - seg * 0.5))
	Toon.solid_box(n, Vector3(th, hh, seg), ROCK, Vector3(-o + th * 0.5, cy, 5.0 + seg * 0.5))
	var top := y0 + hh
	# the arch's lintel is visual only: Old Rudder's "is there land here?" ray
	# test looks straight down from the sky and would see a solid lintel
	Toon.box(n, Vector3(th, top - 9.0, 10.0), ROCK, Vector3(-o + th * 0.5, 9.0 + (top - 9.0) * 0.5, 0))
	_roughen(n, o, o, 0.0, top, ROCK, 48, -1, {3: 6.0})
	for k in 4:
		Toon.ball(n, 2.4, Color("5c9a3c"), Vector3(cos(k * 1.6 + 0.4) * (o - 2.5), top, sin(k * 1.6 + 0.4) * (o - 2.5)), Vector3(1.3, 0.35, 1.3))
	Toon.palm(n, Vector3(o - 2.5, top, o - 2.5), 5.0, 18)
	# hanging moss over the arch
	for k in 5:
		Toon.box(n, Vector3(0.25, randf_range(1.0, 2.6), 0.1), Color("4fa83d"), Vector3(-o - 0.1, 8.4, -4.0 + k * 2.0), Vector3.ZERO, false)
	# hidden beach in the lagoon (north-east corner) with a chest + glow
	var bc := Vector3(5.0, 0, -5.0)
	Toon.land(n, 7.0, 5.5, -5.0, 1.0, SAND, bc.x, bc.z, 18)
	_chest(n, bc + Vector3(1.0, 1.0, -1.0), "schest_grotto", _grotto_chest, 225)
	_glow(n, bc + Vector3(-1.5, 2.5, -3.0), Color("9ad7ff"), 0.3, 9.0)
	PropsScript.signpost(n, bc + Vector3(-2.5, 1.0, 1.5), "Carved stone", ["ECHO GROTTO", "(Shout something. ...It shouts back. Rude.)"], 45)
	Toon.sign_label(n, "Echo Grotto", Vector3(-o - 1.0, 10.5, 0), 76, Color("ffd23f"))
	_spot(n, bc + Vector3(-3.5, 1.0, 3.0), "Shout!", _shout, Callable(), 2.0)
	# Alder's conch (only there while Moonbeam's errand is on)
	conch_rock = Node3D.new()
	conch_rock.position = bc + Vector3(3.0, 1.0, 2.5)
	n.add_child(conch_rock)
	Toon.rock(conch_rock, Vector3(0, 0.2, 0), 0.9, ROCK)
	conch_shell = Node3D.new()
	conch_shell.position = Vector3(0, 0.75, 0)
	conch_rock.add_child(conch_shell)
	Toon.cyl(conch_shell, 0.0, 0.28, 0.6, Color("ffe7d0"), Vector3(0, 0.0, 0), Vector3(0, 0, 80))
	Toon.ball(conch_shell, 0.22, Color("ff9ec4"), Vector3(0.2, 0.0, 0), Vector3(0.6, 1.0, 1.0))
	_glow(conch_shell, Vector3(0, 0.3, 0), Color("9ad7ff"), 0.12, 5.0)
	_spot(conch_rock, Vector3(0, 0.5, 0), "Take the conch", _take_conch, func(): return Game.flag("sq_conch") and not Game.flag("side_conch_shell") and not Game.has("conch"), 2.4)


func _take_conch() -> void:
	Game.set_flag("side_conch_shell")
	Music.stinger("item_get")
	await Game.say([["★ Alder's Conch!", "A spiral shell, cold and humming. It needs tuning. Old Moonbeam waits at Glimmer Point, at night."]])


func _shout() -> void:
	var calls := [["HELLO!", "...hello... hello... llo..."], ["ROOK!", "...rook... rook... ook..."], ["I'M WREN!", "...wren... wren... ren..."]]
	var c: Array = calls.pick_random()
	var lines: Array = [["Wren", str(c[0])], ["Echo", str(c[1])]]
	lines.append(["Squall", ["Great. Now there's TWO of you.", "Don't shout 'Squall'. I'll answer it. I can't help it."].pick_random()])
	await Game.say(Story.cast(lines))


func _grotto_chest() -> void:
	Game.add_glass(60)
	await Game.say([["★ Hidden treasure!", "60 {cur}, and a salty old captain's cap."]])
	await Story.give_cosmetic("pennant")


# ====================================================================== The Old Aqueduct

func _old_aqueduct() -> void:
	var n := _isle("OldAqueduct", AQUA_POS, 12.0, 1.6, Color("7aa84a"))
	var stone := Color("c9b99a")
	var a := Vector3(-6, 0, 0)            # west stack (start)
	var b := Vector3(26, 0, 0)            # east stack (goal), out in the water
	Toon.solid_box(n, Vector3(7, AQUA_Y + 5.0, 7), ROCK, a + Vector3(0, (AQUA_Y + 5.0) * 0.5 - 5.0, 0))
	Toon.solid_box(n, Vector3(7, AQUA_Y + 9.0, 7), ROCK, b + Vector3(0, (AQUA_Y + 9.0) * 0.5 - 5.0, 0))
	_roughen(n, 3.5, 3.5, 0.5, AQUA_Y, ROCK, 0)
	# rubble steps up the west stack's south side
	for k in 7:
		var y := 1.6 + 1.2 * (k + 1)
		var x := -9.5 + (k % 3) * 2.2 if k < 6 else -6.0
		Toon.solid_box(n, Vector3(2.0, 0.5, 2.0), stone.darkened(0.08 * (k % 2)), Vector3(x, y - 0.25, 4.6 + (k % 2) * 0.4), Vector3(0, randf_range(-12, 12), 0))
	# the aqueduct: piers + deck spans, two of them broken
	var x0 := a.x + 3.5
	var x1 := b.x - 3.5
	var span := (x1 - x0) / 5.0
	for i in 5:
		var sx := x0 + span * i
		var ex := sx + span
		if i == 1 or i == 3:
			# broken span: two stubs with a 2.2 m gap
			var mid := (sx + ex) * 0.5
			Toon.solid_box(n, Vector3(mid - 1.1 - sx, 0.8, 2.6), stone, Vector3((sx + mid - 1.1) * 0.5, AQUA_Y - 0.4, 0))
			Toon.solid_box(n, Vector3(ex - (mid + 1.1), 0.8, 2.6), stone, Vector3((ex + mid + 1.1) * 0.5, AQUA_Y - 0.4, 0))
			for k in 3:
				Toon.box(n, Vector3(0.8, 0.5, 0.8), stone.darkened(0.15), Vector3(mid + randf_range(-1.0, 1.0), randf_range(-0.5, 0.3), randf_range(-1.5, 1.5)), Vector3(randf() * 40.0, randf() * 90.0, 0))
		else:
			Toon.solid_box(n, Vector3(span, 0.8, 2.6), stone, Vector3((sx + ex) * 0.5, AQUA_Y - 0.4, 0))
		if i > 0:
			Toon.solid_box(n, Vector3(1.4, AQUA_Y + 4.2, 2.2), stone.darkened(0.05), Vector3(sx, (AQUA_Y - 0.8) * 0.5 - 2.5, 0))
		# arch underside
		Toon.cyl(n, 1.6, 1.6, 2.4, stone.darkened(0.1), Vector3((sx + ex) * 0.5, AQUA_Y - 2.0, 0), Vector3(90, 0, 0), false)
	# goal: chest + lookout on top of the east stack (4 m above the deck: climb it)
	var top := b + Vector3(0, AQUA_Y + 4.0, 0)
	Toon.box(n, Vector3(7.2, 0.15, 7.2), Color("5c9a3c"), top + Vector3(0, 0.05, 0), Vector3.ZERO, false)
	_chest(n, top + Vector3(1.2, 0.0, 0.8), "schest_aqueduct", _aqueduct_chest, 90)
	_cat_spot(n, top + Vector3(-1.0, 0.0, 2.2))
	PropsScript.signpost(n, top + Vector3(-1.8, 0, -1.6), "Carved stone", ["\"The old folk carried water to the sky. Nobody remembers why.\"", "(Underneath, in Grandpa's scratchy letters: \"For the view, obviously.\" -- A.)"], -90)
	# rubble steps up the east stack from the deck end (two, then a short climb)
	Toon.solid_box(n, Vector3(1.6, 0.5, 1.6), stone, b + Vector3(-4.3, AQUA_Y + 1.0, 2.2))
	Toon.solid_box(n, Vector3(1.6, 0.5, 1.6), stone, b + Vector3(-4.3, AQUA_Y + 2.2, -0.2))
	Toon.sign_label(n, "The Old Aqueduct", a + Vector3(-3.0, 3.5, 6.5), 76, Color("ffd23f"))


## A small ginger cat (Nettie's Whiskers).
static func cat_model() -> Node3D:
	var c := Node3D.new()
	var fur := Color("e0913a")
	Toon.ball(c, 0.3, fur, Vector3(0, 0.3, 0), Vector3(1.0, 0.9, 1.4))
	Toon.ball(c, 0.22, fur, Vector3(0, 0.6, 0.32))
	for sx in [-1.0, 1.0]:
		Toon.cyl(c, 0.0, 0.08, 0.14, fur, Vector3(0.11 * sx, 0.84, 0.32))
		Toon.ball(c, 0.035, Color("161018"), Vector3(0.08 * sx, 0.64, 0.52), Vector3.ONE, false)
	Toon.cyl(c, 0.04, 0.05, 0.5, fur.darkened(0.15), Vector3(0, 0.5, -0.42), Vector3(-40, 0, 0))
	return c


func _cat_spot(n: Node3D, at: Vector3) -> void:
	if Game.flag("side_cat_found"):
		return
	cat = cat_model()
	cat.position = at
	cat.rotation.y = PI * 0.5
	n.add_child(cat)
	_spot(n, at, "Pick up the cat", _pick_cat, func(): return not Game.flag("side_cat_found"), 2.0)


func _pick_cat() -> void:
	Game.set_flag("side_cat_found")
	Story.start_quest("whiskers")
	if is_instance_valid(cat):
		cat.queue_free()
	await Game.say([["Whiskers", "Mrrrp? (A ginger cat with a collar: WHISKERS. If found, return to Nettie, Gullhaven.)"], ["★", "You tuck Whiskers under your arm. She purrs like a tiny boat engine."]])


func _aqueduct_chest() -> void:
	Game.add_glass(30)
	await Game.say([["★ Treasure!", "30 {cur}, and the best view on the whole sea."]])
	await Story.give_shard("aqueduct")


# ====================================================================== Reefring

func _reefring() -> void:
	var n := Node3D.new()
	n.name = "Reefring"
	n.position = REEF_POS
	add_child(n)
	landmarks["Reefring"] = n
	for ring in REEF_RINGS:
		var r: float = ring[0]
		var gap_a: float = ring[1]
		var half_gap: float = REEF_GAP * 0.5 / r
		var steps := int(TAU * r / 4.2)
		for i in steps:
			var a := i * TAU / steps
			if absf(angle_difference(a, gap_a)) < half_gap + 0.2:
				continue
			var rr := randf_range(2.3, 2.9)
			var rk := Toon.rock(n, Vector3(cos(a) * r, -0.6, sin(a) * r), rr, DARK_ROCK.lerp(ROCK, randf()), 0.75)
			rk.set_meta("no_climb", true)
		# a buoy marks each gap
		Toon.cyl(n, 0.35, 0.5, 1.6, Color("e0453a"), Vector3(cos(gap_a) * (r + 1.0), 0.4, sin(gap_a) * (r + 1.0)))
	# the islet in the middle
	Toon.land(n, 9.0, 5.0, -5.0, 1.2, SAND, 0, 0, 18)
	Toon.palm(n, Vector3(-1.5, 1.2, -1.0), 4.5, 12)
	PropsScript.chest(n, Vector3(1.2, 1.2, 1.0), "schest_reef", {"arrows": true}, 30)
	PropsScript.signpost(n, Vector3(-2.5, 1.2, 2.0), "Sign", ["REEFRING", "\"Every ring has a door. They never line up.\" -- A."], 0)


# ====================================================================== Gullstep Stacks

static func stack_top(i: int) -> Vector3:
	var a := i * STACK_DA
	return STACKS_POS + Vector3(cos(a) * STACK_R, 1.8 + i * STACK_RISE, sin(a) * STACK_R)


func _gullstep_stacks() -> void:
	var n := _isle("GullstepStacks", STACKS_POS, 8.0, 1.0)
	Toon.palm(n, Vector3(-2, 1.0, -2), 4.5, 15)
	PropsScript.signpost(n, Vector3(STACK_R - 6.0, 1.0, -1.5), "Sign", ["GULLSTEP STACKS", "Something good waits on the last stack. Jump, rest, jump. -- M."], -90)
	for i in STACK_N + 1:
		var last := i == STACK_N
		var p := stack_top(i)
		var r := 2.4 if last else randf_range(1.0, 1.25)
		var h := p.y + 5.0
		var b := Toon.solid(n, Toon.cyl_mesh(r, r * 1.35, h, 9), ROCK.darkened(randf_range(0.0, 0.12)), Vector3(p.x - STACKS_POS.x, p.y - h * 0.5, p.z - STACKS_POS.z), Vector3(0, randf() * 40.0, 0))
		b.set_meta("no_climb", true)   # a jumping challenge: no climbing up the stacks
		Toon.cyl(b, r + 0.05, r + 0.05, 0.12, Color("5c9a3c"), Vector3(0, h * 0.5 + 0.02, 0), Vector3.ZERO, false, 9)
		if i % 4 == 2:
			Toon.ball(n, 0.25, Color("f7f3ea"), p - STACKS_POS + Vector3(0.3, 0.2, 0.2))   # a resting gull's egg. Probably.
	# a plank walk out to the first stack
	var p0 := stack_top(0) - STACKS_POS
	var d0 := Vector3(p0.x, 0, p0.z).normalized()
	Toon.ramp(n, d0 * 6.5 + Vector3(0, 1.05, 0), d0 * (STACK_R - 0.9) + Vector3(0, p0.y + 0.02, 0), 1.6, WOOD, 0.3)
	var top := stack_top(STACK_N) - STACKS_POS
	_chest(n, top + Vector3(0, 0.1, 0), "schest_stacks", _stacks_chest, rad_to_deg(-STACK_N * STACK_DA))
	var flag_pole := Toon.cyl(n, 0.05, 0.05, 2.4, Color("6b4423"), top + Vector3(1.6, 1.3, 0))
	flag_pole.name = "StackFlag"
	Toon.box(n, Vector3(0.9, 0.5, 0.04), Color("e0453a"), top + Vector3(2.05, 2.2, 0), Vector3.ZERO, false)


func _stacks_chest() -> void:
	await Game.say([["★ Maple's spare charm!", "A note: \"Made it? Told you you could. -- M.\""]])
	await Story.give_stamina_vessel()


# ====================================================================== per frame

func _process(delta: float) -> void:
	t += delta
	if beam and beam.visible:
		beam.rotation.y += delta * 0.8
	title_cd -= delta
	if title_cd <= 0.0:
		title_cd = 0.5
		_titles()
		_spawn_skull_crabs()
	if conch_shell:
		conch_shell.visible = Game.flag("sq_conch") and not Game.flag("side_conch_shell") and not Game.has("conch")
		conch_shell.rotation.y += delta
	var night := is_night()
	if moonbeam and is_instance_valid(moonbeam):
		moonbeam.visible = night
	if campfire:
		campfire.visible = night
	var p = Game.player
	if p != null and is_instance_valid(p) and not Game.flag("sq_cave") and not Game.flag("side_crag_wall") and int(t * 4.0) % 4 == 0:
		var d: Vector3 = p.global_position - CRAG_POS
		if absf(d.x) < 8.0 and absf(d.z) < 8.0 and d.y < 6.0:
			Story.start_quest("cave")
			Game.hud.toast("Wren: ...Is that wall HUMMING?", 3.0)
	if glowshroom and is_instance_valid(glowshroom):
		glowshroom.position.y = 2.0 + SPIRE_TOP + sin(t * 2.0) * 0.05


func _spawn_skull_crabs() -> void:
	if skull_crabs or Game.flag("side_dug"):
		return
	var p = Game.player
	if p == null or not is_instance_valid(p) or Vector2(p.global_position.x - SKULL_POS.x, p.global_position.z - SKULL_POS.z).length() > 60.0:
		return
	skull_crabs = true
	var n: Node3D = landmarks["SkullSandbar"]
	for k in 3:
		var a := k * TAU / 3.0 + 0.5
		Enemies.crab(n, Vector3(cos(a) * 6.0, 1.7, sin(a) * 6.0 - 2.0))


## Name of the landmark at `pos` ("" if none). The HUD can use it too.
static func landmark_at(pos: Vector3) -> String:
	for row in TITLES:
		var c: Vector3 = row[1]
		if Vector2(pos.x - c.x, pos.z - c.z).length() < float(row[2]):
			return str(row[0])
	return ""


func _titles() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or Game.hud == null or Game.lock_count > 0:
		return
	var nm := landmark_at(p.global_position)
	if nm == "":
		return
	if Game.now() - float(title_seen.get(nm, -100.0)) > 60.0:
		Game.hud.banner(nm, "Landmark")
	title_seen[nm] = Game.now()


func debug_views() -> Array:
	var out: Array = []
	var gl := LIGHT_POS
	out.append({"name": "70_side_lighthouse", "pos": gl + Vector3(14, 2.3, 14), "yaw": atan2(14.0, 14.0), "pitch": 0.3})
	out.append({"name": "71_side_lighthouse_top", "pos": gl + Vector3(0, 20.4, 4.0).rotated(Vector3.UP, 0.4), "yaw": 0.4 + PI, "pitch": -0.2})
	out.append({"name": "72_side_spire", "pos": SPIRE_POS + Vector3(-10, 2.3, 18), "yaw": atan2(-10.0, 18.0), "pitch": 0.25})
	out.append({"name": "73_side_crag", "pos": CRAG_POS + Vector3(0, 2.3, 19), "yaw": 0.0, "pitch": -0.05})
	out.append({"name": "74_side_crag_inside", "pos": CRAG_POS + Vector3(-3, 2.3, 4), "yaw": 0.3, "pitch": 0.45})
	out.append({"name": "75_side_driftwood", "pos": BRINE_POS + Vector3(6, 2.3, 18), "yaw": atan2(6.0, 18.0), "pitch": 0.1})
	out.append({"name": "76_side_skull", "pos": SKULL_POS + Vector3(0, 1.5, 14), "yaw": 0.0, "pitch": -0.35})
	out.append({"name": "77_side_sunken", "boat": true, "pos": SUNKEN[0] + Vector3(0, 0, 14), "yaw": 0.0, "pitch": -0.25})
	out.append({"name": "79_side_grotto", "pos": GROTTO_POS + Vector3(2.0, 1.3, -1.0), "yaw": PI * 0.5 - 0.3, "pitch": 0.1})
	out.append({"name": "7a_side_stacks", "pos": STACKS_POS + Vector3(-12, 1.3, 14), "yaw": atan2(-12.0, 14.0), "pitch": 0.2})
	out.append({"name": "7b_side_aqueduct", "pos": AQUA_POS + Vector3(-14, 1.9, 16), "yaw": atan2(-14.0, 16.0) - 0.4, "pitch": 0.15})
	out.append({"name": "7c_side_chimes", "pos": BRINE_POS + Vector3(0.5, 16.3, 4.5), "yaw": 0.0, "pitch": -0.15})
	out.append({"name": "7d_side_reef", "boat": true, "pos": REEF_POS + Vector3(0, 0, 48), "yaw": 0.0, "pitch": -0.2})
	out.append({"name": "78_side_moonbeam", "pos": gl + Vector3(9, 2.3, -2.5), "yaw": 0.0, "pitch": -0.15, "time": 22.5})
	return out


# ====================================================================== classes

class Spot extends Node3D:
	var prompt := "Look"
	var interact_radius := 2.6
	var on_use: Callable
	var can: Callable

	func _ready() -> void:
		add_to_group("interactable")
		# UX agent: every "Play: ..." spot gets the activity ★ (activities.gd)
		if prompt.begins_with("Play:"):
			load("res://scripts/activities.gd").add_marker(self, 2.6, can_interact)

	func can_interact() -> bool:
		return not can.is_valid() or bool(can.call())

	func get_prompt() -> String:
		return prompt

	func interact() -> void:
		if on_use.is_valid():
			await on_use.call()


class SideChest extends Node3D:
	var id := ""
	var on_open: Callable
	var opened := false
	var interact_radius := 2.6
	var lid: Node3D

	func _ready() -> void:
		add_to_group("interactable")
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.4, 1.0, 1.0)
		cs.shape = sh
		cs.position.y = 0.5
		body.add_child(cs)
		add_child(body)
		Toon.box(self, Vector3(1.4, 0.8, 1.0), Color("5a3a8a"), Vector3(0, 0.4, 0))
		Toon.box(self, Vector3(1.45, 0.12, 1.05), Color("ffd23f"), Vector3(0, 0.75, 0), Vector3.ZERO, false)
		lid = Node3D.new()
		lid.position = Vector3(0, 0.8, -0.5)
		add_child(lid)
		Toon.box(lid, Vector3(1.4, 0.35, 1.0), Color("6b4a9a"), Vector3(0, 0.17, 0.5))
		Toon.box(lid, Vector3(0.22, 0.3, 0.06), Color("ffd23f"), Vector3(0, 0.05, 1.02))
		if Game.flag(id):
			opened = true
			lid.rotation_degrees.x = -100

	func can_interact() -> bool:
		return not opened

	func get_prompt() -> String:
		return "Open"

	func open_lid() -> void:
		Sfx.play("chest", 0.03)
		Game.rumble(0.35, 0.2, 0.25)
		var tw := create_tween()
		tw.tween_property(lid, "rotation_degrees:x", -100.0, 0.5).set_trans(Tween.TRANS_BACK)
		await tw.finished

	func interact() -> void:
		if opened:
			return
		opened = true
		Game.set_flag(id)
		await open_lid()
		if on_open.is_valid():
			await on_open.call()


## A cracked, humming wall that only a bomb breaks (not a PropsScript.CrackedRock,
## so the main story test's overworld rock count stays the same).
class CaveWall extends StaticBody3D:
	var id := ""
	var size := Vector3(3, 3.6, 3.6)
	var interact_radius := 3.4
	var broken := false
	var hint_t := -10.0

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("bomb_bounce", true)
		var c := Color("9a93a6")
		Toon.box(self, size, c, Vector3(0, size.y * 0.5, 0))
		for i in 4:
			Toon.box(self, Vector3(size.x + 0.1, size.y * 0.22, 0.14), Color("2b2238"), Vector3(0, size.y * (0.22 + i * 0.15), -0.4 + (i % 2) * 0.6), Vector3(35 if i % 2 == 0 else -35, 0, 0), false)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position.y = size.y * 0.5
		add_child(cs)

	func can_interact() -> bool:
		return not broken

	func get_prompt() -> String:
		return "Examine"

	func interact() -> void:
		Story.start_quest("cave")
		Game.say([["Cracked Wall", "This bit of wall is riddled with cracks, and it hums like a seashell."], ["Cracked Wall", Game.fmt("A good BOOM would probably do it.")]])

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if broken:
			return
		if how != "bomb":
			if Game.now() - hint_t > 4.0 and how != "arrow":
				hint_t = Game.now()
				Game.hud.toast("Tink. The wall hums back at you. Something BOOMIER might work.")
			return
		broken = true
		Game.set_flag(id)
		Story.start_quest("cave")
		Sfx.play("break", 0.0, 2.0)
		PropsScript.fx_burst(global_position + Vector3(0, size.y * 0.5, 0), Color("9a93a6"), 16)
		Game.hud.toast("KA-BOOM! The wall crumbles into a hidden cave!", 3.0)
		queue_free()


class SunkenRing extends Node3D:
	var isle
	var idx := 0
	var tt := 0.0
	var ring: MeshInstance3D
	var busy := false
	var hinted := false

	func _ready() -> void:
		ring = Toon.add_mesh(self, Toon.torus_mesh(2.6, 3.4), Color("fff2a8"), Vector3(0, 0.15, 0), Vector3.ZERO, false)
		ring.material_override = Toon.mat(Color("fff2a8"), false, 1.8)
		var c := Toon.cyl(self, 0.4, 2.4, 9.0, Color("fff2a8"), Vector3(0, 4.5, 0), Vector3.ZERO, false)
		c.material_override = Toon.mat(Color("fff2a8"), false, 1.0)
		c.transparency = 0.75
		var l := OmniLight3D.new()
		l.light_color = Color("fff2a8")
		l.omni_range = 12.0
		l.position.y = 2.0
		add_child(l)

	func _process(delta: float) -> void:
		tt += delta
		ring.scale = Vector3.ONE * (1.0 + sin(tt * 2.5) * 0.08)
		var p = Game.player
		if busy or p == null or not is_instance_valid(p) or not p.in_boat or Game.lock_count > 0:
			return
		var b = Game.boat
		if b == null:
			return
		var d := Vector2(b.global_position.x - global_position.x, b.global_position.z - global_position.z).length()
		if d < 6.0:
			busy = true
			isle.haul(self)
		elif d < 45.0 and not hinted:
			hinted = true
			Game.hud.toast(["Old Rudder: Glowing water, dead ahead. Something shiny sank there. Steer over it.", "Old Rudder: See that glow? Sunken treasure. Sail right over it, I'll do the rest. Grumpily."][idx % 2], 4.0)
