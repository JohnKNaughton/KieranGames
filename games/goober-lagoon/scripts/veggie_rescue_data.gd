extends RefCounted
## VEGGIE RESCUE (veggie rescue agent): the data side. Ten stranded veggie
## groups per adventure (2-4 veggies each), picked at random when a new
## adventure starts and saved in Game.flags["vr_groups"], so a run keeps the
## same spots through save / load. Two kinds:
##   "beach"  a survival camp on a real beach of an ordinary island
##   "sea"    a little raft tied to a buoy out in open water
## This file: names, lines, clues and the spot picker (static, no state).
## veggie_rescue.gd owns the live quest.

const Naval = preload("res://scripts/naval_encounters.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Folk = preload("res://scripts/veggie_folk.gd")

const GROUPS := 10
const MIN_GAP := 230.0          # metres between any two groups (relaxed if the map can't fit them)

## Island kinds (Game.island_kinds) whose beaches may hold a camp. Everything
## else is left alone: home, the veggies' own island, the hub city, Keeps, the
## battle fronts and the island modes (Pikpik, Monkeysphere, Fall Dudes) and any
## kind added later until someone vouches for it here.
const BEACH_KINDS := ["small", "zoo", "volley", "beegee", "lullaby", "horse", "monkey"]
const NO_BEACH := ["Gullhaven", "Veggie Survival Island", "Windmere", "Fort Turtlebury", "Giant's Bathtub"]

## Kinds a rescued veggie can be (asparagus glide instead of hop: they stay posh at home).
const KINDS := ["tomato", "cucumber", "carrot", "pea", "onion", "potato", "broccoli", "pepper", "eggplant", "corn", "radish", "mushroom"]
const NAMES := {
	"tomato": ["Tomasina", "Saucy Sue", "Big Red", "Roma Rhonda", "Cherry", "Tommy Toss"],
	"cucumber": ["Dill", "Cool Hank", "Gherkin Gail", "Cuke", "Brine Brian", "Sir Crunchalot"],
	"carrot": ["Carrie", "Crunch", "Root Rudy", "Orangina Jo", "Stick", "Snapper"],
	"pea": ["Pip", "Podsworth", "Sweet Pea", "Peabody", "Lil Green", "Pea Wee"],
	"onion": ["Shallotte", "Layers", "Ollie", "Teary Terry", "Bulb", "Scallion Sal"],
	"potato": ["Spud", "Mash", "Russet Russ", "Tot", "Wedgie", "Lumpy Lou"],
	"broccoli": ["Floret Flo", "Brockley", "Treetop", "Bushy Barb", "Stalky", "Little Forest"],
	"pepper": ["Chili Chuck", "Bell", "Sweet Paps", "Hottie Hal", "Pimento", "Capsi"],
	"eggplant": ["Eggbert", "Purple Pete", "Aubrey", "Plum Duff", "Velvet", "Gloss"],
	"corn": ["Cobbly", "Kernel Kip", "Husk", "Popper", "Ear Eddie", "Maize Mae"],
	"radish": ["Radley", "Rosy", "Zing", "Pinky", "Rad Rad", "Spicy Lil"],
	"mushroom": ["Button", "Morsel", "Fungus Gus", "Cappy", "Shroomy", "Spore Tim"],
}
const ACCS := ["", "", "headband", "straw", "tophat", "monocle"]
const ACC_COLS := [Color("e0453a"), Color("3f6fd9"), Color("ffd23f"), Color("ff8fd0"), Color("54a83c"), Color("f28a1e")]

## [first line, follow-up] said by the group's leader when Wren finds them.
const BEACH_LINES := [
	["A PERSON! A real person! We've been stranded here for three days. Or three minutes. We don't have a clock. We have a coconut.", "We built a hut. It's mostly leaves. The leaves are mostly gone."],
	["Ahoy! Welcome to Camp Not-Drowning! Population: us. Main export: waving.", "We spelled SOS with sticks. A crab moved one. Now it says SOB. Which is fair."],
	["You found us! Our canoe sank. Well, it was a cucumber. Long story. Delicious ending.", "We've been living on sea air and optimism. Mostly air."],
	["Shh! We're surviving. It's very serious. ...Okay, we're mostly sunbathing.", "Do you know the way to Veggie Survival Island? We know the way to THIS beach. We know it VERY well."],
	["Hello! Do you have snacks? We're vegetables, so we can't eat each other. We checked.", "Our signal fire has been burning for days. It's working! You came!"],
]
const SEA_LINES := [
	["We tied our raft to this buoy so we wouldn't drift away. Now we can't drift HOME either. Flaw in the plan.", "The buoy's our friend now. We call it Buoy. It doesn't say much."],
	["Ahoy, boat person! We're on a raft! On the SEA! Vegetables aren't meant to float! ...We do float, actually. Surprisingly well.", "A fish asked us for directions. We said 'down'."],
	["A BOAT! Wave, everyone, WAVE! Not like that, you'll tip us!", "We've been clinging to this buoy like it owes us money."],
	["Help! Our raft is made of lettuce and it's getting soggy!", "Is that a talking seal on your boat? Fancy. Our boat is a salad."],
]
const ASK := "Can you lead us home to Veggie Survival Island?"
const YES_LINES := [
	"HOORAY! Lead the way, tall stranger! We'll be right behind you. Bouncing.",
	"Home! We're going HOME! Somebody tell the coconut!",
	"Yes yes yes! Everyone pack up! ...We have nothing to pack. Everyone just stand up!",
]
const NOT_YET := "We'll be right here. Waving. Forever, if we have to. No pressure."

## Little jokes about real islands, for the elder's clues ("" = a generic one).
const ISLE_JOKES := {
	"Lonely Palm": "It's got one palm tree and it's VERY lonely. Say hello to it while you're there.",
	"Kelpie Cove": "A retired sea witch lives there. Don't ask her for a love potion. Or a weather report.",
	"Mizzen's Market": "Hold on to your rubies. And your veggies.",
	"Tollbooth Isle": "That tollkeeper will try to charge them rent for sitting on his sand.",
	"Bellbuoy Rock": "Listen for the bell. Then listen for the screaming. That'll be them.",
	"Mushroom Atoll": "Purple mushrooms everywhere. Tell them NOT to eat any. Tell them twice.",
	"Painter's Perch": "There's a painter there. She'll probably paint them. They'll probably pose.",
	"Scarecrow Isle": "Crowley the scarecrow lives there. He's lovely. Terrible at scaring. Great at hugs.",
	"Whale Bones": "There's a giant whale skeleton there. It's very old. Older than me, and I'm VERY old.",
	"Cactus Key": "Mind the crabs. And the cactuses. Cacti. Prickly things.",
	"Lantern Rock": "Someone keeps lighting the lantern there. Nobody knows who. Spooky. Lovely, but spooky.",
	"Old Watchtower": "There's an old tower there. Climb it and you can see your own house. Probably.",
	"Pebble Pile": "A man there talks to rocks. The rocks are excellent listeners.",
	"Snapjack Shoal": "Snappy crabs there. They snap. It's in the name.",
	"Twin Teeth": "Two big pointy rocks, like teeth. Don't let them bite your boat.",
	"Bottle Beach": "Bottles wash up there with messages in them. Mostly 'help'. Some of those are from them.",
	"Stormwatch Spire": "Lightning hits that spire twice a day. Tell them to stand somewhere else.",
	"Frostbite Islet": "It's FREEZING there. A frozen pea is a sad pea.",
	"Puddlewick Zoo": "It's a zoo! They'd better not end up IN it.",
	"Spike Sands": "Volleyball island. They're probably the ball by now.",
	"Dolphin Disco Isle": "Dolphins. Disco. They've probably been dancing for days.",
	"Lullaby Island": "Everyone there is asleep. They probably are too. Shout.",
	"Hoofbeat Isle": "Horses! Jumping! On purpose! Tell them not to get trodden on.",
	"Monkeyshine Isle": "Monkeys there. They throw things. Hopefully not vegetables.",
}
const SEA_JOKES := [
	"Sail till you see a little flag waving like it's trying to hail a taxi.",
	"Look for a buoy with a raft on it. And smoke. They always make smoke. It's their hobby.",
	"They're bobbing out there like croutons in soup. Brave, brave croutons.",
	"Follow the smell of toasted cucumber. Don't ask.",
]
const ELDER := "Granny Allium"


static func compass(d: Vector2) -> String:
	var a := fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)   # 0 = north (-z), clockwise
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return names[int(round(a / 45.0)) % 8]


## Nearest named island (Game.island_spots) to a world point: [name, centre].
static func nearest_isle(p: Vector3) -> Array:
	var best := ""
	var bc := Vector3.ZERO
	var bd := INF
	for n in Game.island_spots:
		var c: Vector3 = Game.island_spots[n][0]
		var d := Vector2(p.x - c.x, p.z - c.z).length()
		if d < bd:
			bd = d
			best = str(n)
			bc = c
	return [best, bc]


static func chart_code(p: Vector3) -> String:
	var c := Game.cell_of(p)
	return "%s%d" % [String.chr(65 + clampi(c.x, 0, 25)), c.y + 1]


## The elder's funny spoken clue for a group (a Dictionary from vr_groups).
static func clue(g: Dictionary) -> String:
	var p := pos_of(g)
	var who := leader_name(g)
	var code := chart_code(p)
	if str(g.get("kind", "")) == "beach":
		var isle := str(g.get("near", ""))
		var joke: String = ISLE_JOKES.get(isle, "Follow the smoke. They're probably cooking something terrible.")
		return "%s's lot are camped on a beach at %s, square %s. %s" % [who, isle, code, joke]
	var ni: Array = nearest_isle(p)
	var dir := compass(Vector2(p.x - ni[1].x, p.z - ni[1].z))
	var joke2: String = SEA_JOKES[int(g.get("id", 0)) % SEA_JOKES.size()]
	return "%s's lot are on a raft tied to a buoy %s of %s, square %s. %s" % [who, dir, ni[0], code, joke2]


static func pos_of(g: Dictionary) -> Vector3:
	var a = g.get("pos", [])
	if a is Array and (a as Array).size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


static func leader_name(g: Dictionary) -> String:
	var v = g.get("veg", [])
	if v is Array and not (v as Array).is_empty() and v[0] is Array and (v[0] as Array).size() >= 2:
		return str(v[0][1])
	return "Some veggies"


# ====================================================================== the crew

## 2-4 veggies for a group: [[kind, name, acc, acc_col_html], ...]. `used` = names taken.
static func make_crew(rng: RandomNumberGenerator, used: Dictionary) -> Array:
	var n := rng.randi_range(2, 4)
	var out: Array = []
	for i in n:
		var k: String = KINDS[rng.randi() % KINDS.size()]
		var pool: Array = NAMES[k]
		var nm := ""
		for tries in pool.size():
			var cand: String = pool[(rng.randi() + tries) % pool.size()]
			if not used.has(cand):
				nm = cand
				break
		if nm == "":
			nm = "%s %d" % [pool[0], used.size()]
		used[nm] = true
		var acc: String = ACCS[rng.randi() % ACCS.size()] if i > 0 else ["headband", "straw", "tophat"][rng.randi() % 3]
		var ac: Color = ACC_COLS[rng.randi() % ACC_COLS.size()]
		out.append([k, nm, acc, ac.to_html(false)])
	return out


# ====================================================================== spot picker

static func _ray(space: PhysicsDirectSpaceState3D, x: float, z: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 140.0, z), Vector3(x, -12.0, z), 1)
	return space.intersect_ray(q)


static func water_at(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var hit := _ray(space, p.x, p.z)
	return hit.is_empty() or float(hit.position.y) < -0.7


static func _shape_clear(space: PhysicsDirectSpaceState3D, centre: Vector3, r: float, h: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = h
	q.shape = cyl
	q.transform = Transform3D(Basis(), centre)
	q.collision_mask = 1
	var ex: Array[RID] = []
	for n in [Game.player, Game.boat]:
		if n != null and is_instance_valid(n) and n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	# things that swim or sail about (whales, enemy boats, helpers) don't count
	for hit in space.intersect_shape(q, 16):
		var o = hit.get("collider")
		if not (o is CharacterBody3D or o is RigidBody3D):
			return false
	return true


## Anything a player talks to, or a door / sign, too close to a camp spot?
static func _crowded(tree: SceneTree, p: Vector3, r: float) -> bool:
	for grp in ["interactable", "npc", "veggie_folk"]:
		for n in tree.get_nodes_in_group(grp):
			if n is Node3D and is_instance_valid(n) and not (n as Node).is_in_group("vr_camp"):
				var q: Vector3 = (n as Node3D).global_position
				if absf(q.y - p.y) < 12.0 and Vector2(q.x - p.x, q.z - p.z).length() < r:
					return true
	return false


## A beach spot on island `name` (centre c, spot radius r), or {} if none.
## Marches in from the sea along random bearings to the first sand, then steps
## a few metres inland and checks: dry, flat, open (no props), nobody around,
## open water behind it for Old Rudder, not inside a dungeon.
static func beach_spot(rng: RandomNumberGenerator, space: PhysicsDirectSpaceState3D, tree: SceneTree, c: Vector3, r: float) -> Dictionary:
	var a0 := rng.randf() * TAU
	for k in 18:
		var a := a0 + k * (TAU / 18.0) * 7.0   # hop round the island in a scattered order
		var dir := Vector3(cos(a), 0.0, sin(a))
		var shore := -1.0
		var d := r
		while d > 4.0:
			var q: Vector3 = c + dir * d
			var hit := _ray(space, q.x, q.z)
			if not hit.is_empty() and float(hit.position.y) > 0.3:
				shore = d
				break
			d -= 2.5
		if shore < 0.0:
			continue
		# open water seaward, so the camp is reachable (and seen) from a boat
		if not water_at(space, c + dir * (shore + 9.0)) or not water_at(space, c + dir * (shore + 18.0)):
			continue
		var at: Vector3 = c + dir * (shore - 5.0)
		var h0 := _ray(space, at.x, at.z)
		if h0.is_empty():
			continue
		var y0 := float(h0.position.y)
		if y0 < 0.45 or y0 > 4.0 or (h0.normal as Vector3).y < 0.86:
			continue
		var flat := true
		for j in 8:
			var b := j * TAU / 8.0
			var s: Vector3 = at + Vector3(cos(b), 0, sin(b)) * 3.2
			var hs := _ray(space, s.x, s.z)
			if hs.is_empty() or absf(float(hs.position.y) - y0) > 0.75 or (hs.normal as Vector3).y < 0.8 or float(hs.position.y) < 0.25:
				flat = false
				break
		if not flat:
			continue
		var top := Vector3(at.x, y0, at.z)
		if not _shape_clear(space, top + Vector3(0, 0.9 + 1.6, 0), 3.4, 3.2):
			continue
		if _crowded(tree, top, 11.0) or Game.in_dungeon(top):
			continue
		return {"pos": top, "yaw": atan2(dir.x, dir.z)}
	return {}


## Open sea for a buoy: inside the chart, clear of islands, rocks, naval patrol
## zones, the Citadel, Fort Turtlebury's lane and the Orrery's whirlpool.
static func sea_ok(space: PhysicsDirectSpaceState3D, p: Vector3, orrery: Vector3) -> bool:
	return sea_why(space, p, orrery) == ""


## Why a sea spot is no good ("" = fine).
static func sea_why(space: PhysicsDirectSpaceState3D, p: Vector3, orrery: Vector3) -> String:
	if absf(p.x) > 735.0 or p.z < -735.0 or p.z > Game.SOUTH + 735.0:
		return "off the chart"
	var xz := Vector2(p.x, p.z)
	for z in Naval.ZONES:
		if xz.distance_to(z[0]) < float(z[2]) + 90.0:
			return "naval zone"
	if xz.distance_to(Vector2(160, 160)) < 170.0 or xz.distance_to(Vector2(0, -640)) < 300.0 or Rect2(40, -820, 120, 460).has_point(xz):
		return "citadel / fort lane"
	if orrery.is_finite() and xz.distance_to(Vector2(orrery.x, orrery.z)) < 110.0:
		return "orrery"
	for n in Game.island_spots:
		var c: Vector3 = Game.island_spots[n][0]
		if xz.distance_to(Vector2(c.x, c.z)) < maxf(130.0, float(Game.island_spots[n][1]) * 0.95):
			return "near island"
	if Ocean._shore_row >= Ocean.SHORE_RES and Ocean.shore_at(p.x, p.z) < 0.9:
		return "shallow (shore)"
	if space == null:
		return ""
	if not water_at(space, p):
		return "no water"
	for ring in [14.0, 30.0]:
		for k in 10:
			var a := k * TAU / 10.0
			if not water_at(space, p + Vector3(cos(a), 0.0, sin(a)) * float(ring)):
				return "ring not all water"
	return "" if _shape_clear(space, Vector3(p.x, 0.0, p.z), 26.0, 8.0) else "something solid nearby"


static func _far_enough(p: Vector3, taken: Array, gap: float) -> bool:
	for q in taken:
		if Vector2(p.x - q.x, p.z - q.z).length() < gap:
			return false
	return true


## The ten groups for a new adventure. Each: {id, kind, pos [x,y,z], yaw,
## near (island name, beach only), veg [[kind, name, acc, col]...], st 0}.
static func generate(rng: RandomNumberGenerator, space: PhysicsDirectSpaceState3D, tree: SceneTree, orrery: Vector3 = Vector3.INF) -> Array:
	var n_sea := rng.randi_range(3, 5)
	# --- beach candidates: one spot per allowed island, islands shuffled
	var isles: Array = []
	for nm in Game.island_spots:
		if str(nm) in NO_BEACH:
			continue
		var c: Vector3 = Game.island_spots[nm][0]
		var kind := str(Game.island_kinds.get(Game.cell_of(c), ""))
		if not kind in BEACH_KINDS:
			continue
		isles.append(nm)
	isles.sort()
	for i in range(isles.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = isles[i]
		isles[i] = isles[j]
		isles[j] = tmp
	var picks: Array = []     # [kind, pos, yaw, near]
	var taken: Array = []
	for gap in [MIN_GAP, MIN_GAP * 0.7, MIN_GAP * 0.45]:
		for nm in isles:
			if picks.size() >= GROUPS - n_sea:
				break
			var used := false
			for pk in picks:
				if str(pk[3]) == str(nm):
					used = true
			if used:
				continue
			var sp: Array = Game.island_spots[nm]
			var c: Vector3 = sp[0]
			if not _far_enough(c, taken, gap * 0.8):
				continue
			var spot := beach_spot(rng, space, tree, c, float(sp[1]) * (0.55 if float(sp[1]) < 120.0 else 0.85))
			if spot.is_empty() or not _far_enough(spot["pos"], taken, gap):
				continue
			picks.append(["beach", spot["pos"], spot["yaw"], str(nm)])
			taken.append(spot["pos"])
	# --- sea buoys: a couple in the southern grid first, then anywhere
	for gap in [MIN_GAP, MIN_GAP * 0.7, MIN_GAP * 0.45, 60.0]:
		var tries := 0
		while picks.size() < GROUPS and tries < 1400:
			tries += 1
			var n_south := _count_south(picks)
			var z0 := -730.0
			var z1 := Game.SOUTH + 730.0
			if n_south < 2:
				z0 = 870.0                      # a couple in the southern grid (its islands are all island modes)
			elif n_south == picks.size() - (GROUPS - n_sea) and tries < 900:
				z1 = 700.0                      # then one up north
			var p := Vector3(rng.randf_range(-730.0, 730.0), 0.0, rng.randf_range(z0, z1))
			if not _far_enough(p, taken, gap) or not sea_ok(space, p, orrery):
				continue
			picks.append(["sea", p, rng.randf() * TAU, ""])
			taken.append(p)
		if picks.size() >= GROUPS:
			break
	var used_names := {}
	var out: Array = []
	for i in picks.size():
		var pk: Array = picks[i]
		var pv: Vector3 = pk[1]
		out.append({"id": i, "kind": pk[0], "pos": [snappedf(pv.x, 0.01), snappedf(pv.y, 0.01), snappedf(pv.z, 0.01)], "yaw": snappedf(float(pk[2]), 0.001),
			"near": pk[3], "veg": make_crew(rng, used_names), "st": 0, "line": rng.randi() % 5})
	return out


static func _count_south(picks: Array) -> int:
	var n := 0
	for pk in picks:
		if (pk[1] as Vector3).z > Game.CELL * 2.5:
			n += 1
	return n
