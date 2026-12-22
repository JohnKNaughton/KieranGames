extends RefCounted
## BIOSLOP enemy catalog + spawner (FOES).
##   var Enemies = load("res://scripts/bs_enemies.gd")
##   Enemies.spawn(kind, at: Vector3, opts := {}) -> Node3D   (adds itself under bs_main.mission)
##   Enemies.KINDS[kind] = {biome, hp, score, blurb, size: Vector2(w, h), ai, ...}
##   Enemies.kinds_for(biome) -> Array[String]
## opts (all optional): parent (Node), facing (+1/-1), ai (override), hp (override),
##   hp_mul, speed_mul, home_y, ceil_y (ceiling drippers), passive (bool: no shots),
##   score (override), awake (bool: skip the wait-for-camera sleep)
## Behaviour ids (ai): walk, chase, keep, leap, hover, dive, ceiling, turret, roll,
##   mine, eel, zerog, worm, tank. Shot ids are enemy bullet kinds in bs_bullets
##   (see the Status notes in BIOSLOP.md): e_ball, e_fast, e_lob, e_rocket, e_laser.
## The Slop Baron's lot: goofy slop mutants and his bumbling goons. They burst
## into goo + confetti when beaten; nobody gets hurt-hurt.

const ENEMY := preload("res://scripts/bs_enemy.gd")

# size = hit box (w, h) in metres. anchor: "feet" (default), "center", "hang".
const KINDS := {
	# ---------------------------------------------------------------- beach
	"slop_crab": {"biome": "beach", "hp": 3, "score": 100, "size": Vector2(1.3, 0.9), "ai": "chase", "speed": 2.6,
		"blurb": "A crab that fell in the Slop. Now it is mostly Slop, a little bit crab, and all attitude."},
	"goon_grunt": {"biome": "beach", "hp": 4, "score": 150, "size": Vector2(0.9, 1.9), "ai": "keep", "speed": 2.2, "keep": 7.0,
		"fire": "e_ball", "rate": 2.2, "burst": 1, "range": 16.0,
		"blurb": "One of the Slop Baron's goons. Diving suit, fez, slop rifle, no idea what he's doing."},
	"goon_bazooka": {"biome": "beach", "hp": 6, "score": 250, "size": Vector2(0.9, 1.9), "ai": "keep", "speed": 1.6, "keep": 10.0,
		"fire": "e_rocket", "rate": 3.6, "burst": 1, "range": 20.0, "windup": 0.7,
		"blurb": "Carries a slop bazooka. Reads the manual between shots. Has read it eleven times."},
	"slop_tank": {"biome": "beach", "hp": 30, "score": 1000, "size": Vector2(2.8, 2.2), "ai": "tank", "speed": 1.2, "keep": 9.0,
		"fire": "e_rocket", "rate": 2.8, "burst": 1, "range": 22.0, "lob": "e_lob", "windup": 0.6, "heavy": true,
		"blurb": "A goon in a bathtub on treads. The tub is full of Slop. The goon is full of confidence."},
	"slop_gull": {"biome": "beach", "hp": 2, "score": 120, "size": Vector2(1.0, 0.8), "anchor": "center", "ai": "dive", "speed": 9.0, "grav": false,
		"blurb": "A seagull made of Slop. It still wants your chips."},
	# ---------------------------------------------------------------- city (Sogsworth)
	"slophead": {"biome": "city", "hp": 4, "score": 150, "size": Vector2(1.0, 1.9), "ai": "leap", "speed": 4.5, "jump": 9.0,
		"blurb": "A Sogsworth gentleman who drank the Miracle Slop tonic. Leaps about. Very rude."},
	"deco_bot": {"biome": "city", "hp": 7, "score": 250, "size": Vector2(1.1, 2.2), "ai": "keep", "speed": 1.8, "keep": 8.0,
		"fire": "e_fast", "rate": 2.4, "burst": 3, "range": 18.0,
		"blurb": "Sogsworth's finest security robot. Gleaming chrome, sunburst crest, slop in the gears."},
	"ceiling_dripper": {"biome": "city", "hp": 3, "score": 150, "size": Vector2(1.3, 1.5), "anchor": "hang", "ai": "ceiling", "grav": false,
		"fire": "e_drip", "rate": 1.6,
		"blurb": "Lives on the ceiling. Drips on people. Giggles about it."},
	"waiter_bot": {"biome": "city", "hp": 5, "score": 200, "size": Vector2(0.9, 2.0), "ai": "keep", "speed": 2.0, "keep": 8.0,
		"fire": "e_lob", "rate": 2.6, "burst": 1, "range": 16.0, "lobber": true,
		"blurb": "Your table is ready. Your slop cocktail is ready. It is being thrown at you."},
	# ---------------------------------------------------------------- trench
	"angler_slop": {"biome": "trench", "hp": 6, "score": 250, "size": Vector2(1.7, 1.4), "anchor": "center", "ai": "hover", "speed": 2.2, "grav": false,
		"fire": "e_ball", "rate": 2.5, "burst": 2, "range": 16.0,
		"blurb": "Lures you in with a pretty light, then spits slop. Rude, but honest about it."},
	"jelly_mine": {"biome": "trench", "hp": 2, "score": 100, "size": Vector2(1.1, 1.0), "anchor": "center", "ai": "mine", "grav": false,
		"blurb": "A jellyfish who wants a hug. A very, very explosive hug."},
	"torpedo_eel": {"biome": "trench", "hp": 3, "score": 200, "size": Vector2(2.4, 0.7), "anchor": "center", "ai": "eel", "speed": 9.0, "grav": false,
		"blurb": "An eel that thinks it's a torpedo. Nobody has the heart to tell it."},
	"sub_goon": {"biome": "trench", "hp": 10, "score": 400, "size": Vector2(2.4, 1.3), "anchor": "center", "ai": "hover", "speed": 2.6, "grav": false,
		"fire": "e_fast", "rate": 2.0, "burst": 3, "range": 18.0,
		"blurb": "A goon in a brass mini-sub. The periscope is for looking cool."},
	# ---------------------------------------------------------------- launch
	"jet_goon": {"biome": "launch", "hp": 4, "score": 200, "size": Vector2(0.9, 1.9), "anchor": "center", "ai": "hover", "speed": 3.4, "grav": false,
		"fire": "e_ball", "rate": 2.0, "burst": 1, "range": 16.0, "sputter": true,
		"blurb": "A goon with a jetpack. He got it for his birthday. It coughs. He's still learning."},
	"turret_nest": {"biome": "launch", "hp": 12, "score": 400, "size": Vector2(2.0, 1.6), "ai": "turret",
		"fire": "e_fast", "rate": 2.2, "burst": 4, "range": 20.0,
		"blurb": "A goon in a sandbag donut with a double slop gun. He's not coming out."},
	"barrel_roller": {"biome": "launch", "hp": 3, "score": 120, "size": Vector2(1.1, 1.1), "anchor": "center", "ai": "roll", "speed": 5.5, "noface": true,
		"blurb": "A happy fuel barrel full of Slop. It rolls toward you. It wants to be friends. Boom."},
	"fuel_blob": {"biome": "launch", "hp": 3, "score": 120, "size": Vector2(1.1, 0.9), "ai": "leap", "speed": 3.5, "jump": 8.0,
		"blurb": "Rocket fuel that went Slop. Bouncy. Spicy."},
	# ---------------------------------------------------------------- station
	"zerog_floater": {"biome": "station", "hp": 4, "score": 150, "size": Vector2(1.3, 1.3), "anchor": "center", "ai": "zerog", "speed": 2.0, "grav": false,
		"fire": "e_ball", "rate": 3.5, "burst": 1, "range": 14.0,
		"blurb": "A blob in a space helmet, drifting towards you for a cuddle."},
	"laser_drone": {"biome": "station", "hp": 5, "score": 250, "size": Vector2(1.0, 1.0), "anchor": "center", "ai": "hover", "speed": 3.0, "grav": false,
		"fire": "e_laser", "rate": 2.8, "burst": 1, "range": 18.0, "windup": 0.6,
		"blurb": "The station's laser drone. One big pink eye. Takes its job very seriously."},
	"airlock_blob": {"biome": "station", "hp": 14, "score": 500, "size": Vector2(2.0, 2.3), "ai": "walk", "speed": 1.4, "split": "slop_blob", "heavy": true,
		"blurb": "A big blob squeezed into a tiny spacesuit. Splits into little blobs when popped."},
	# ---------------------------------------------------------------- moon
	"moon_hopper": {"biome": "moon", "hp": 4, "score": 150, "size": Vector2(1.0, 1.8), "ai": "leap", "speed": 4.0, "jump": 9.0,
		"blurb": "A moon bunny-frog on a pogo spring. Boing."},
	"crater_worm": {"biome": "moon", "hp": 6, "score": 300, "size": Vector2(1.1, 2.6), "ai": "worm", "speed": 4.0,
		"fire": "e_lob", "rate": 1.0, "burst": 3,
		"blurb": "Lives under the moon dust. Pops up to say hello with three slop balls."},
	"mini_ufo": {"biome": "moon", "hp": 5, "score": 250, "size": Vector2(1.9, 0.9), "anchor": "center", "ai": "dive", "speed": 8.0, "grav": false, "noface": true,
		"fire": "e_ball", "rate": 2.0, "burst": 1,
		"blurb": "A tiny flying saucer driven by an even tinier blob. Honks."},
	# ---------------------------------------------------------------- core (and any)
	"slop_blob": {"biome": "core", "hp": 2, "score": 80, "size": Vector2(1.1, 0.9), "ai": "leap", "speed": 3.2, "jump": 6.5,
		"blurb": "A little bit of the Slop Itself. It giggles."},
	"mega_blob": {"biome": "core", "hp": 24, "score": 800, "size": Vector2(3.0, 2.8), "ai": "walk", "speed": 1.2, "split": "slop_blob", "splits": 3, "heavy": true,
		"blurb": "A lot of the Slop Itself. It giggles louder."},
	"goo_eye": {"biome": "core", "hp": 6, "score": 300, "size": Vector2(1.3, 1.3), "anchor": "center", "ai": "hover", "speed": 2.0, "grav": false, "noface": true,
		"fire": "e_fast", "rate": 2.4, "burst": 2, "range": 18.0,
		"blurb": "The Slop is watching. Literally."},
}

# ---------------------------------------------------------------- AERIAL (added 2026-12-16 ~09:10)
# Formation flyers ("swoop"): use Enemies.squadron(kind, pattern, at, n). Spawned alone they dive-bomb.
const AIR_KINDS := {
	"gull_rider": {"biome": "beach", "hp": 2, "score": 100, "size": Vector2(1.3, 1.1), "anchor": "center", "ai": "swoop", "grav": false,
		"fire": "e_ball", "speed": 8.0, "pattern": "sine",
		"blurb": "A goon riding a slop gull like a pony. Neither of them knows where they're going."},
	"chandelier_bat": {"biome": "city", "hp": 1, "score": 100, "size": Vector2(1.1, 1.0), "anchor": "center", "ai": "swoop", "grav": false,
		"speed": 8.0, "pattern": "loop",
		"blurb": "A slop bat wearing a stolen chandelier crystal. Very fancy. Very flappy."},
	"manta_swooper": {"biome": "trench", "hp": 2, "score": 100, "size": Vector2(2.0, 0.8), "anchor": "center", "ai": "swoop", "grav": false,
		"fire": "e_ball", "speed": 8.0, "pattern": "sine",
		"blurb": "Glides in squadrons. Practises its loop-de-loops every morning."},
	"swoop_jet": {"biome": "launch", "hp": 2, "score": 120, "size": Vector2(1.8, 0.9), "anchor": "center", "ai": "swoop", "grav": false,
		"fire": "e_fast", "speed": 9.0, "pattern": "v",
		"blurb": "The Baron's jet squadron. Their formation flying is ninety percent shouting."},
	"drone_swarmer": {"biome": "station", "hp": 1, "score": 80, "size": Vector2(0.8, 0.8), "anchor": "center", "ai": "swoop", "grav": false,
		"fire": "e_ball", "speed": 8.0, "pattern": "circle",
		"blurb": "Little station drones that only do things in groups. Even blinking."},
	"saucer_swooper": {"biome": "moon", "hp": 2, "score": 120, "size": Vector2(1.3, 0.7), "anchor": "center", "ai": "swoop", "grav": false,
		"fire": "e_ball", "speed": 9.0, "pattern": "dive",
		"blurb": "Tiny saucers that dive in formation and go 'wheee' on the way back up."},
	# goons aloft (shoot the balloon / umbrella / chute and down they come)
	"balloon_goon": {"biome": "beach", "hp": 3, "score": 150, "size": Vector2(0.9, 1.9), "ai": "balloon", "grav": false, "speed": 1.6,
		"fire": "e_ball", "rate": 2.6, "burst": 1, "range": 16.0, "lift_box": Rect2(-0.6, 2.7, 1.4, 1.5), "lift_hp": 1.0,
		"blurb": "A goon floating on one balloon. Pop it. He'll either splat or land very cross."},
	"prop_goon": {"biome": "launch", "hp": 3, "score": 150, "size": Vector2(0.9, 2.3), "ai": "hover", "grav": false, "speed": 2.6,
		"fire": "e_ball", "rate": 2.4, "burst": 1, "range": 16.0,
		"blurb": "A propeller-hat goon. The hat does all the work. The goon takes all the credit."},
	"umbrella_goon": {"biome": "city", "hp": 3, "score": 150, "size": Vector2(0.9, 1.9), "ai": "chute", "grav": true, "speed": 2.0,
		"fire": "e_ball", "rate": 2.8, "burst": 1, "range": 16.0, "lift_box": Rect2(-1.4, 2.5, 2.3, 1.0), "lift_hp": 2.0,
		"blurb": "Floats down under a bubble-umbrella, very politely, while shooting at you."},
	"para_trooper": {"biome": "launch", "hp": 3, "score": 150, "size": Vector2(0.9, 1.9), "ai": "chute", "grav": true, "speed": 2.0, "freefall": 0.7,
		"fire": "e_ball", "rate": 2.6, "burst": 1, "range": 16.0, "lift_box": Rect2(-1.3, 2.7, 2.6, 1.3), "lift_hp": 2.0,
		"blurb": "Drops in from above. Chute pops open. Pop the chute and it's a short trip down."},
	# airships: flying mini-bosses that cross the screen (bs_foe_airship.gd)
	"slop_blimp": {"biome": "beach", "hp": 70, "score": 3000, "size": Vector2(9.0, 3.4), "anchor": "center", "ai": "airship", "grav": false,
		"script": "res://scripts/bs_foe_airship.gd", "drops": ["para_trooper", "balloon_goon"], "bomb": true,
		"blurb": "The Baron's personal blimp, the 'Lady Sloppington'. Drops goons and bombs. Pop the engines!"},
	"goon_carrier": {"biome": "launch", "hp": 90, "score": 4000, "size": Vector2(11.0, 3.0), "anchor": "center", "ai": "airship", "grav": false,
		"script": "res://scripts/bs_foe_airship.gd", "drops": ["para_trooper", "prop_goon", "jet_goon"], "bomb": true,
		"blurb": "A flying aircraft-carrier tub. Launches jet goons, drops paratroopers, loses bits."},
	"moon_mothership": {"biome": "moon", "hp": 90, "score": 4000, "size": Vector2(10.0, 3.2), "anchor": "center", "ai": "airship", "grav": false,
		"script": "res://scripts/bs_foe_airship.gd", "drops": ["mini_ufo", "moon_hopper"], "bomb": true,
		"blurb": "Mum of all saucers. Beams down hoppers and lets the little saucers out to play."},
}

## Goofy death barks (shown as a little pop of text, never every time).
const BARKS := ["Blorp!", "Sploosh!", "Not the fez!", "Tell the Baron I tried!", "Squelch!", "Bloop?", "My tonic!", "Gloop gloop!", "Worth it!", "Hee hee!", "Mommy!", "Pop!"]


static func _all() -> Dictionary:
	if _merged.is_empty():
		_merged = KINDS.duplicate()
		_merged.merge(AIR_KINDS)
		# DUNEFOES (2026-12-17): the desert roster lives in bs_dune_foe.gd (biome "desert")
		if ResourceLoader.exists("res://scripts/bs_dune_foe.gd"):
			_merged.merge(load("res://scripts/bs_dune_foe.gd").KINDS)
	return _merged


static var _merged := {}


## The full catalog (ground + aerial). KINDS keeps the original 26; ALL adds the flyers.
static func all_kinds() -> Dictionary:
	return _all()


static func kinds_for(biome: String) -> Array:
	var out: Array = []
	var all := _all()
	for k in all:
		if biome == "any" or str(all[k]["biome"]) == biome:
			out.append(k)
	return out


## opts (all optional): awake, passive, facing, hp, hp_mul, speed_mul, score, ai,
## home_y, parent, no_despawn, elite (SLOP+ gold foe: x2 hp +1, x1.3 speed, x2 score,
## a family trick; airships x1.5 hp). Without "elite", bs_main.mod("elite_chance", 0)
## rolls it. bs_main.mod("enemy_hp"/"enemy_speed", 1.0) scale every foe (not bosses).
static func spawn(kind: String, at: Vector3, opts: Dictionary = {}) -> Node3D:
	var spec: Dictionary = _all().get(kind, KINDS["slop_blob"])
	if str(spec.get("ai", "")) == "swoop" and not opts.has("squad"):
		var sq: Array = squadron(kind, str(spec.get("pattern", "dive")), at, 1, opts)
		return sq[0] if not sq.is_empty() else null
	var e: Node3D = load(str(spec["script"])).new() if spec.has("script") else ENEMY.new()
	e.setup(kind, spec, opts)
	var parent: Node = opts.get("parent", null)
	if parent == null:
		var tree := Engine.get_main_loop() as SceneTree
		var main: Node = tree.get_first_node_in_group("bs_main") if tree else null
		if main != null:
			var m = main.get("mission")
			parent = m if m is Node else main
		elif tree:
			parent = tree.current_scene
	e.position = Vector3(at.x, at.y, 0.0)
	if parent != null:
		parent.add_child(e)
		e.global_position = Vector3(at.x, at.y, 0.0)
	return e


## A formation of n flyers flying `pattern` (sine, loop, v, dive, circle; "" = the
## kind's own). `at.y` sets the formation height (x is ignored: they always enter
## from the right edge of the screen). Wiping all n gives "+1000 SQUADRON!" and a
## letter-gun drop. Works with any flying kind; swoop kinds look best.
## Returns the member nodes.
static func squadron(kind: String, pattern: String, at: Vector3, n: int = 5, opts: Dictionary = {}) -> Array:
	var spec: Dictionary = _all().get(kind, AIR_KINDS["swoop_jet"])
	var tree := Engine.get_main_loop() as SceneTree
	var main: Node = tree.get_first_node_in_group("bs_main") if tree else null
	var parent: Node = opts.get("parent", null)
	if parent == null:
		if main != null:
			var m = main.get("mission")
			parent = m if m is Node else main
		elif tree:
			parent = tree.current_scene
	if parent == null:
		return []
	var sq: Node3D = load("res://scripts/bs_foe_squad.gd").new()
	sq.name = "Squadron"
	parent.add_child(sq)
	var pat := pattern if pattern != "" else str(spec.get("pattern", "sine"))
	n = clampi(n, 1, 8)
	sq.setup(pat, n, at)
	var gold := bool(opts.get("elite", false))
	if not opts.has("elite") and main != null and main.has_method("mod"):
		gold = randf() < float(main.mod("elite_chance", 0.0))   # the whole squad or none
	var out: Array = []
	for i in n:
		var o := opts.duplicate()
		o["elite"] = gold
		o["squad"] = sq
		o["squad_i"] = i
		o["awake"] = true
		o["no_despawn"] = true
		o["parent"] = parent
		o["ai"] = "swoop"
		var r: Array = sq.slot_pos(i)
		var e: Node3D = spawn(kind, r[0], o)
		if e:
			sq.add_member(e)
			out.append(e)
	return out
