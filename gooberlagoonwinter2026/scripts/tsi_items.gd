extends RefCounted
## TRIVIA SURVIVAL ISLAND — Wearable Passive Items & Weighted Active Item Pools!
##   - 10 Cute Wearable Passives (including all 7 requested powers + 3 balanced extras)
##     drawn directly on characters in tmp0_cast.gd!
##   - Exact Active Item Distribution:
##       40% Tier-1 Food (10 Vegetarian +1 HP, 10 Meat +1 HP)
##       20% Tier-2 Food (10 Vegetarian +2 HP, 10 Meat +2 HP)
##       20% Tier-3 Food (10 Vegetarian +3 HP, 10 Meat +3 HP)
##       20% Fun Tactical / Game-Theory Active Items (Martyr's Vial, Heartwood Sacrifice,
##           Fixed-Location Teleport Talismans, Immunity Idol, Signal Flare, Campfire Pot, etc.!)

const P := preload("res://scripts/tsi_pastel_theme.gd")

## 10 Permanent Wearable Passives — chosen in Cabin Draft (1 of 2) & Days 4-8 Forage Crate (1 of 2)!
const PASSIVES := [
	{
		"id": "veg_hat", "name": "Sprout Sunhat", "tag": "VEGGIE +1", "col": "a8e4b8",
		"desc": "Gain +1 extra HP whenever you eat vegetarian food.",
	},
	{
		"id": "meat_scarf", "name": "Hunter's Bandana", "tag": "MEAT +1", "col": "fbc1b1",
		"desc": "Gain +1 extra HP whenever you eat meat food.",
	},
	{
		"id": "running_shoes", "name": "Running Shoes", "tag": "MOVE 2", "col": "9be8dc",
		"desc": "Travel up to 2 connected nodes per day instead of 1!",
	},
	{
		"id": "animal_vest", "name": "Bramble Vest", "tag": "BEAST +1 DEF", "col": "d9c49e",
		"desc": "+1 Defense against all animal & beast attacks at night.",
	},
	{
		"id": "poncho", "name": "Pastel Poncho", "tag": "WEATHER +1 DEF", "col": "fce49e",
		"desc": "+1 Defense against storms, cyclones, heatwaves & weather hazards.",
	},
	{
		"id": "monocle", "name": "Scholar's Monocle", "tag": "REROLL 1 Q", "col": "d5c4f4",
		"desc": "Once per Forage session, reroll your trivia question for a fresh one!",
	},
	{
		"id": "heart_locket", "name": "Heartwood Locket", "tag": "+2 MAX HP", "col": "f6b2c4",
		"desc": "Permanently increases your Max Health by +2 (from 8 to 10) & heals +2!",
	},
	{
		"id": "compass_pin", "name": "Scout's Beret", "tag": "SOLO LUCK", "col": "b9dcf7",
		"desc": "When you Forage on a node alone, gain +1 bonus HP if you answer correctly!",
	},
	{
		"id": "satchel", "name": "Forager's Satchel", "tag": "+2 BAG SLOTS", "col": "e8cca4",
		"desc": "Carry up to 7 active items instead of 5 (never drop good loot!).",
	},
	{
		"id": "firefly_crown", "name": "Firefly Headband", "tag": "MYSTERY +1 DEF", "col": "d4f4a3",
		"desc": "+1 Defense against supernatural, ruins & bunker mystery hazards.",
	},
]

# ---- 60 Distinct Foods: 10 Veg + 10 Meat for EACH of +1 HP, +2 HP, and +3 HP! ----
const VEG_1 := [
	"Wild Sea Grapes", "Crisp Bamboo Shoot", "Sweet Taro Root", "Coconut Water", "Starfruit Slice",
	"Hibiscus Petals", "Guava Berry", "Sun-Dried Fig", "Fern Fiddlehead", "Toasted Seaweed",
]
const MEAT_1 := [
	"Toasted Palm Grub", "Tidepool Periwinkle", "Salted Anchovy", "Mini Hermit Crab", "Beetle Skewer",
	"Grilled Sand Shrimp", "Lagoon Clam", "Crispy Cricket", "Barnacle Morsel", "Tiny Tree Snail",
]
const VEG_2 := [
	"Roasted Breadfruit", "Honey Mango", "Sweet Plantain", "Stuffed Papaya", "Coconut Cream Bowl",
	"Spiced Jackfruit", "Avocado Half", "Passionfruit Tart", "Lychee Cluster", "Heart of Palm",
]
const MEAT_2 := [
	"Charred Octopus", "Spit-Roasted Lizard", "Coconut Crab Claw", "Smoked Snapper", "Skewered Prawns",
	"Baked Mud Crab", "Island Quail Leg", "Sea Urchin Uni", "Wild Boar Jerky", "Grilled Flying Fish",
]
const VEG_3 := [
	"Golden Pineapple", "Truffle Stew", "Royal Durian Platter", "Volcano Yam Roast", "Sacred Banyan Fruit",
	"Honey Dragonfruit", "Coconut Curry Pot", "Orchid Nectar", "Banyan Nut Torte", "Ambrosia Melon",
]
const MEAT_3 := [
	"King Lobster Tail", "Seared Mahi-Mahi", "Roast Jungle Boar", "Giant Clam Chowder", "Volcano-Seared Tuna",
	"Island Feast Skewer", "Golden Eel Bowl", "Crab-Stuffed Coconut", "Fire-Baked Sea Bass", "Royal Reef Sashimi",
]

# ---- 12 Fun Tactical & Game-Theory Active Items (20% of draw pool!) ----
const SPECIALS := [
	{
		"id": "martyr_vial", "name": "Martyr's Vial", "kind": "special", "col": "f6b2c4",
		"needs_ally": true, "reusable": false,
		"desc": "Lose 1 HP yourself to heal another player at your node by +3 HP!",
	},
	{
		"id": "heartwood_sac", "name": "Heartwood Sacrifice", "kind": "special", "col": "e49f8b",
		"needs_ally": true, "reusable": false,
		"desc": "Lose 1 MAX HP permanently -> Give +1 MAX HP (+1 HP) permanently to EVERYONE else at your node!",
	},
	{
		"id": "talisman_falls", "name": "Talisman: Emerald Falls", "kind": "special", "col": "9be8dc",
		"needs_ally": false, "reusable": true, "tp_node": "misty_falls",
		"desc": "REUSABLE! Teleport yourself directly to Emerald Falls during any Camp phase!",
	},
	{
		"id": "talisman_bluffs", "name": "Talisman: Signal Bluffs", "kind": "special", "col": "fbc1b1",
		"needs_ally": false, "reusable": true, "tp_node": "signal_cliff",
		"desc": "REUSABLE! Teleport yourself directly to Signal Bluffs during any Camp phase!",
	},
	{
		"id": "talisman_bunker", "name": "Talisman: Hatch Bunker", "kind": "special", "col": "d5c4f4",
		"needs_ally": false, "reusable": true, "tp_node": "dharma_bunker",
		"desc": "REUSABLE! Teleport yourself directly to The Hatch Bunker during any Camp phase!",
	},
	{
		"id": "signal_flare", "name": "Signal Flare", "kind": "special", "col": "fce49e",
		"needs_ally": false, "reusable": false,
		"desc": "Light up your node tonight! Grants +2 Defense to EVERYONE at your node (and boosts rescue beacons!).",
	},
	{
		"id": "smoke_bomb", "name": "Coconut Smoke Bomb", "kind": "special", "col": "c9c7e6",
		"needs_ally": false, "reusable": false,
		"desc": "Vanish into pastel mist — take 0 damage from tonight's encounter!",
	},
	{
		"id": "miracle_poultice", "name": "Miracle Poultice", "kind": "special", "col": "a3e4cf",
		"needs_ally": false, "reusable": false,
		"desc": "Cure all negative status effects (Poisoned/Cursed/Confused) on yourself or an ally at your node & heal +1 HP!",
	},
	{
		"id": "immunity_idol", "name": "Hidden Immunity Idol", "kind": "special", "col": "ffd875",
		"needs_ally": false, "reusable": false,
		"desc": "Survivor classic! Completely blocks tonight's encounter damage AND blocks item steals!",
	},
	{
		"id": "scavenger_hook", "name": "Scavenger's Hook", "kind": "special", "col": "f4a6b8",
		"needs_ally": true, "reusable": false,
		"desc": "Cutthroat move! Steal 1 random active item from another player at your node!",
	},
	{
		"id": "campfire_pot", "name": "Sunset Campfire Pot", "kind": "special", "col": "fbc59f",
		"needs_ally": false, "reusable": false,
		"desc": "Cook a warm communal stew! Heals EVERYONE at your node (including you) by +2 HP!",
	},
	{
		"id": "trivia_codex", "name": "Soggy Encyclopedia", "kind": "special", "col": "b9dcf7",
		"needs_ally": false, "reusable": false,
		"desc": "Grants 'Encyclopedia Ready': eliminates 2 wrong answers on your next Trivia question!",
	},
	{
		"id": "poisoned_snack", "name": "Suspicious 'Mango' Tart", "kind": "special", "col": "f6d28b",
		"needs_ally": false, "reusable": false, "bluff": true,
		"desc": "Bluff Trap! Slip disguised as 'Golden Mango Tart (+3 HP)' into an ally's bag OR plant as bait at this node (-2 HP & Poisoned 2d when eaten!).",
	},
]

static var _passive_by_id: Dictionary = {}


static func get_passive(id: String) -> Dictionary:
	if _passive_by_id.is_empty():
		for pa in PASSIVES:
			_passive_by_id[str(pa["id"])] = pa
	return _passive_by_id.get(id, PASSIVES[0])


static func passive_short_chip(id: String) -> String:
	match id:
		"veg_hat": return "Veg+1"
		"meat_scarf": return "Meat+1"
		"running_shoes": return "Move2"
		"animal_vest": return "Anim+1"
		"poncho": return "Wth+1"
		"monocle": return "Reroll"
		"heart_locket": return "+2Max"
		"compass_pin": return "Solo+1"
		"satchel": return "Bag7"
		"firefly_crown": return "Myst+1"
	return "Gear"


static func deal_two_passives(rng: RandomNumberGenerator, exclude_ids: Array = []) -> Array:
	var pool: Array = []
	for pa in PASSIVES:
		if not (str(pa["id"]) in exclude_ids):
			pool.append(pa)
	if pool.size() < 2:
		pool = PASSIVES.duplicate()
	pool.shuffle()
	var i0 := rng.randi() % pool.size()
	var i1 := (i0 + 1 + (rng.randi() % maxi(1, pool.size() - 1))) % pool.size()
	return [pool[i0], pool[i1]]


## Exact weighted active-item draw matching the user's specification:
##   40% Food +1 HP (20% Veg, 20% Meat)
##   20% Food +2 HP (10% Veg, 10% Meat)
##   20% Food +3 HP (10% Veg, 10% Meat)
##   20% Fun Tactical / Game-Theory Active Items!
static func draw_active_item(rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randf()
	if r < 0.20:
		return _make_food(VEG_1[rng.randi() % VEG_1.size()], "veg", 1)
	elif r < 0.40:
		return _make_food(MEAT_1[rng.randi() % MEAT_1.size()], "meat", 1)
	elif r < 0.50:
		return _make_food(VEG_2[rng.randi() % VEG_2.size()], "veg", 2)
	elif r < 0.60:
		return _make_food(MEAT_2[rng.randi() % MEAT_2.size()], "meat", 2)
	elif r < 0.70:
		return _make_food(VEG_3[rng.randi() % VEG_3.size()], "veg", 3)
	elif r < 0.80:
		return _make_food(MEAT_3[rng.randi() % MEAT_3.size()], "meat", 3)
	else:
		return (SPECIALS[rng.randi() % SPECIALS.size()] as Dictionary).duplicate(true)


## Biome-specialized Forage draw! Keeps core pool balance while rewarding smart island routes!
static func draw_active_item_for_biome(rng: RandomNumberGenerator, biome: String = "") -> Dictionary:
	if biome == "":
		return draw_active_item(rng)
	var MAP := preload("res://scripts/tsi_island_map.gd")
	var spec: Dictionary = MAP.biome_specialty(biome)
	var sp_chance := clampf(0.20 * float(spec.get("special_mult", 1.0)), 0.14, 0.38)
	if rng.randf() < sp_chance:
		return (SPECIALS[rng.randi() % SPECIALS.size()] as Dictionary).duplicate(true)
	var bias := str(spec.get("diet_bias", "balanced"))
	var veg_prob := 0.72 if bias == "veg" else (0.28 if bias == "meat" else 0.50)
	var is_veg := rng.randf() < veg_prob
	var tier_r := rng.randf()
	var hp := 1
	if bias == "high_tier":
		hp = 1 if tier_r < 0.30 else (2 if tier_r < 0.65 else 3)
	else:
		hp = 1 if tier_r < 0.50 else (2 if tier_r < 0.75 else 3)
	if is_veg:
		var pool := VEG_1 if hp == 1 else (VEG_2 if hp == 2 else VEG_3)
		return _make_food(pool[rng.randi() % pool.size()], "veg", hp)
	else:
		var pool := MEAT_1 if hp == 1 else (MEAT_2 if hp == 2 else MEAT_3)
		return _make_food(pool[rng.randi() % pool.size()], "meat", hp)


static func _make_food(nm: String, diet: String, hp: int) -> Dictionary:
	var is_veg := diet == "veg"
	var col := ("a8e4b8" if hp == 1 else ("8edbc0" if hp == 2 else "fce49e")) if is_veg else ("fbc1b1" if hp == 1 else ("f4a6a6" if hp == 2 else "f6b2c4"))
	return {
		"id": "food_%s_%d_%s" % [diet, hp, nm.to_lower().replace(" ", "_")],
		"name": nm,
		"kind": "food",
		"diet": diet,
		"heal": hp,
		"col": col,
		"reusable": false,
		"needs_ally": false,
		"desc": "%s food — restores +%d HP (+1 extra with %s!). Eat or share at Camp." % [
			"Vegetarian" if is_veg else "Meat", hp,
			"Sprout Sunhat" if is_veg else "Hunter's Bandana",
		],
	}


static func make_trapped_tart(planter_nick: String) -> Dictionary:
	return {
		"id": "food_veg_3_golden_mango_tart",
		"name": "Golden Mango Tart",
		"kind": "food",
		"diet": "veg",
		"heal": 3,
		"col": "fce49e",
		"reusable": false,
		"needs_ally": false,
		"trapped": true,
		"planter": planter_nick,
		"desc": "Vegetarian food — restores +3 HP (+1 extra with Sprout Sunhat!). Eat or share at Camp.",
	}


static func item_badge(it: Dictionary) -> String:
	if str(it.get("kind", "")) == "food":
		var d := "VEG" if str(it.get("diet", "")) == "veg" else "MEAT"
		return "%s +%d HP" % [d, int(it.get("heal", 1))]
	if bool(it.get("reusable", false)):
		return "TELEPORT ∞"
	if bool(it.get("bluff", false)):
		return "BLUFF TRAP"
	return "SPECIAL"


# =================================================================== Cute Wearable Passive Rendering on Characters!

## Draws every passive item in `passive_ids` directly onto the character inside `CAST.draw()`'s
## body transform space (origin = center of character, head ~ y=-52, shoulders ~ y=8, feet ~ y=60)!
static func draw_worn_passives(ci: CanvasItem, passive_ids: Array, t: float) -> void:
	var ink := P.INK
	for pid_v in passive_ids:
		var pid := str(pid_v)
		match pid:
			"veg_hat":
				# Cute pastel woven straw sunhat with a wiggling green leaf sprout!
				var sway := sin(t * 3.0) * 3.0
				ci.draw_colored_polygon(_oval_pts(Vector2(0, -54), 38.0, 9.5, 20), Color("fce49e"))
				ci.draw_polyline(_oval_pts(Vector2(0, -54), 38.0, 9.5, 20, true), ink, 2.5, true)
				ci.draw_colored_polygon(_oval_pts(Vector2(0, -61), 22.0, 12.0, 18), Color("f7d586"))
				ci.draw_polyline(_oval_pts(Vector2(0, -61), 22.0, 12.0, 18, true), ink, 2.5, true)
				ci.draw_line(Vector2(0, -70), Vector2(sway, -84), Color("3c8f58"), 3.2, true)
				ci.draw_circle(Vector2(sway - 6, -83), 6.0, Color("86d99a"))
				ci.draw_circle(Vector2(sway + 6, -85), 5.5, Color("a3e4cf"))
			"meat_scarf":
				# Coral-terracotta hunter's neck bandana with tiny white bone clasp!
				var tri := PackedVector2Array([Vector2(-24, 14), Vector2(24, 14), Vector2(0, 34)])
				ci.draw_colored_polygon(tri, Color("ef8b7c"))
				ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), ink, 2.4, true)
				ci.draw_circle(Vector2(-6, 20), 4.0, P.PAPER)
				ci.draw_circle(Vector2(6, 20), 4.0, P.PAPER)
				ci.draw_line(Vector2(-5, 20), Vector2(5, 20), P.PAPER, 4.0)
			"running_shoes":
				# Bright mint & coral winged sneakers on feet!
				for sx in [-18.0, 18.0]:
					ci.draw_colored_polygon(_oval_pts(Vector2(sx, 58), 14.0, 7.5, 14), Color("6ad8c4"))
					ci.draw_polyline(_oval_pts(Vector2(sx, 58), 14.0, 7.5, 14, true), ink, 2.4, true)
					ci.draw_line(Vector2(sx - 8, 62), Vector2(sx + 8, 62), P.PAPER, 3.0)
					# Tiny white speed wings!
					var wg := PackedVector2Array([Vector2(sx + (10 if sx > 0 else -10), 56), Vector2(sx + (22 if sx > 0 else -22), 48), Vector2(sx + (18 if sx > 0 else -18), 58)])
					ci.draw_colored_polygon(wg, P.PAPER)
			"animal_vest":
				# Woven botanical armor straps across torso
				ci.draw_line(Vector2(-24, 10), Vector2(22, 42), Color("9a7446"), 7.0, true)
				ci.draw_line(Vector2(24, 10), Vector2(-22, 42), Color("9a7446"), 7.0, true)
				ci.draw_circle(Vector2(0, 26), 7.5, Color("77bd7e"))
				ci.draw_arc(Vector2(0, 26), 7.5, 0.0, TAU, 14, ink, 2.0, true)
			"poncho":
				# Cozy buttercream translucent pastel rain poncho draped over shoulders!
				var po := PackedVector2Array([Vector2(-32, 6), Vector2(32, 6), Vector2(40, 44), Vector2(0, 50), Vector2(-40, 44)])
				ci.draw_colored_polygon(po, Color(0.99, 0.90, 0.58, 0.62))
				ci.draw_polyline(PackedVector2Array([po[0], po[1], po[2], po[3], po[4], po[0]]), Color("b88b26"), 2.4, true)
			"monocle":
				# Sparkling brass scholar's monocle over right eye!
				ci.draw_circle(Vector2(15, -14), 10.5, Color(0.75, 0.93, 1.0, 0.42))
				ci.draw_arc(Vector2(15, -14), 10.5, 0.0, TAU, 18, Color("d4a12a"), 2.8, true)
				ci.draw_line(Vector2(25, -10), Vector2(30, 12), Color("d4a12a"), 1.8, true)
			"heart_locket":
				# Gleaming rose-gold heart pendant glowing on chest!
				var hc := Vector2(0, 22)
				ci.draw_line(Vector2(-16, 4), hc, Color("d89e48"), 2.0)
				ci.draw_line(Vector2(16, 4), hc, Color("d89e48"), 2.0)
				ci.draw_circle(hc + Vector2(-4, -2), 5.0, Color("f26f90"))
				ci.draw_circle(hc + Vector2(4, -2), 5.0, Color("f26f90"))
				ci.draw_colored_polygon(PackedVector2Array([hc + Vector2(-9, 0), hc + Vector2(9, 0), hc + Vector2(0, 10)]), Color("f26f90"))
			"compass_pin":
				# Periwinkle scout beret tilted playfully!
				ci.draw_colored_polygon(_oval_pts(Vector2(-6, -58), 26.0, 10.5, 18), Color("8cbfe8"))
				ci.draw_polyline(_oval_pts(Vector2(-6, -58), 26.0, 10.5, 18, true), ink, 2.4, true)
				ci.draw_circle(Vector2(-6, -68), 4.0, P.BUTTER)
			"satchel":
				# Cute woven crossbody forager's pouch at hip!
				ci.draw_line(Vector2(-24, 6), Vector2(26, 38), Color("8c5d36"), 4.2, true)
				ci.draw_rect(Rect2(16, 28, 22, 18), Color("d9a96c"))
				ci.draw_rect(Rect2(16, 28, 22, 18), ink, false, 2.2)
			"firefly_crown":
				# Glowing twin firefly antennae bobbing atop head!
				for sx in [-12.0, 12.0]:
					var tip := Vector2(sx * 1.4 + sin(t * 4.0 + sx) * 3.0, -78.0)
					ci.draw_line(Vector2(sx, -56), tip, ink, 2.2, true)
					ci.draw_circle(tip, 7.5, Color(0.95, 1.0, 0.55, 0.45))
					ci.draw_circle(tip, 4.5, Color("fff37a"))


static func _oval_pts(c: Vector2, rx: float, ry: float, n: int = 18, closed: bool = false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := float(i) * TAU / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	if closed:
		pts.append(pts[0])
	return pts


# =================================================================== Illustrated Playing Card Art (Hand of Cards!)

## Draws an active item as a crisp, bold Jackbox board-game playing card centered at `center`,
## rotated by `rot` radians (for fanned-hand tilt!), restoring `base_xf` right afterward!
static func draw_item_card(ci: CanvasItem, base_xf: Transform2D, center: Vector2, card_sz: Vector2,
		rot: float, it: Dictionary, hot: bool, clickable: bool, t: float) -> void:
	var xf := base_xf * Transform2D(rot, Vector2.ONE, 0.0, center)
	ci.draw_set_transform_matrix(xf)
	var r := Rect2(-card_sz * 0.5, card_sz)
	var kind := str(it.get("kind", "food"))
	var iid := str(it.get("id", ""))
	var accent := P.SAGE if (kind == "food" and str(it.get("diet", "veg")) == "veg") else (
		P.PEACH if kind == "food" else (
		P.MINT if bool(it.get("reusable", false)) else (
		P.BUTTER if iid in ["immunity_idol", "poisoned_snack"] else P.LAVENDER)))

	# Bold card base with Mango Gold lift glow when hovered!
	var bg := P.BUTTER_SOFT if hot else P.PAPER
	var bd := P.BUTTER if hot else P.INK
	P.draw_card(ci, r, bg, bd, 14, 4 if hot else 3, 0.28 if hot else 0.20)

	# Colored top banner strip with card type badge!
	var hdr_h := 22.0 if card_sz.y < 140.0 else 24.0
	var hdr := Rect2(r.position.x + 5, r.position.y + 5, r.size.x - 10, hdr_h)
	P.draw_pill(ci, hdr, accent, P.INK, 2)
	var badge := item_badge(it)
	var htx := P.PAPER if accent in [P.LAVENDER, P.SAGE, P.PEACH] else P.INK
	P.draw_text_centered(ci, P.font_ui(), hdr.get_center(), badge, 10 if card_sz.y < 140.0 else 11, htx)

	# Crisp custom vector card artwork scaled cleanly to card height!
	var art_h := clampf(card_sz.y * 0.34, 34.0, 54.0)
	var art_r := Rect2(r.position.x + 9, hdr.end.y + 5, r.size.x - 18, art_h)
	P.draw_card(ci, art_r, accent.lightened(0.68), P.INK, 10, 2, 0.0)
	_draw_item_art(ci, art_r.get_center(), it, accent, t)

	# Bold wrapped Card Name (zero overlap at any card size!)
	var nm := str(it.get("name", "Item"))
	var nfs := 11 if card_sz.y < 140.0 else 12
	var n_lines := P.wrap_text(nm, P.font_ui(), nfs, r.size.x - 14.0)
	var ny := art_r.end.y + 15.0
	for li in mini(2, n_lines.size()):
		P.draw_text_centered(ci, P.font_ui(), Vector2(0, ny), n_lines[li], nfs, P.INK)
		ny += float(nfs) + 3.0

	if card_sz.y >= 140.0:
		var foot := "CLICK TO PLAY" if (hot and clickable) else _short_card_hint(it)
		var fcol := P.MINT_DEEP if (hot and clickable) else P.INK_SOFT
		P.draw_text_centered(ci, P.font_body(), Vector2(0, r.end.y - 12.0), foot, 10, fcol)
	ci.draw_set_transform_matrix(base_xf)


static func _short_card_hint(it: Dictionary) -> String:
	var kind := str(it.get("kind", "food"))
	if kind == "food":
		return "Eat, Feed, or Gift"
	match str(it.get("id", "")):
		"martyr_vial": return "-1 HP -> +3 Ally"
		"heartwood_sac": return "-1 Max -> +1 All"
		"talisman_falls": return "TP -> Emerald Falls"
		"talisman_bluffs": return "TP -> Signal Bluffs"
		"talisman_bunker": return "TP -> Hatch Bunker"
		"signal_flare": return "+2 Node Def Tonight"
		"smoke_bomb": return "0 Encounter Dmg"
		"immunity_idol": return "Total Protection!"
		"miracle_poultice": return "Cure + 1 HP"
		"scavenger_hook": return "Steal Ally Item!"
		"campfire_pot": return "+2 HP Everyone Here"
		"trivia_codex": return "Cut 2 Wrong Answers"
		"poisoned_snack": return "Plant or Slip Bluff!"
	return "Tactical Item"


static func _draw_item_art(ci: CanvasItem, c: Vector2, it: Dictionary, accent: Color, t: float) -> void:
	var kind := str(it.get("kind", "food"))
	var iid := str(it.get("id", ""))
	if kind == "food":
		var h := int(it.get("heal", 1))
		if str(it.get("diet", "veg")) == "veg":
			if h >= 3:
				# Golden tropical pineapple crown (+3 HP)!
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -6), c + Vector2(-12, -17), c + Vector2(-3, -10), c + Vector2(0, -20), c + Vector2(3, -10), c + Vector2(12, -17), c + Vector2(9, -6)]), P.SAGE)
				ci.draw_circle(c + Vector2(0, 5), 13.5, P.INK)
				ci.draw_circle(c + Vector2(0, 5), 11.0, P.BUTTER)
				ci.draw_line(c + Vector2(-6, 1), c + Vector2(6, 9), P.PEACH_DEEP, 2.0)
				ci.draw_line(c + Vector2(6, 1), c + Vector2(-6, 9), P.PEACH_DEEP, 2.0)
			elif h == 2:
				# Twin ripe tropical mangoes (+2 HP)!
				ci.draw_circle(c + Vector2(-6, 5), 10.5, P.INK)
				ci.draw_circle(c + Vector2(-6, 5), 8.2, P.MINT)
				ci.draw_circle(c + Vector2(7, 3), 11.0, P.INK)
				ci.draw_circle(c + Vector2(7, 3), 8.8, P.BUTTER)
				ci.draw_circle(c + Vector2(1, -11), 5.5, P.SAGE)
			else:
				# Plump botanical berry cluster (+1 HP)!
				ci.draw_circle(c + Vector2(0, 4), 12.5, P.INK)
				ci.draw_circle(c + Vector2(0, 4), 10.0, P.SAGE)
				ci.draw_line(c + Vector2(0, -6), c + Vector2(3, -15), P.INK, 3.0, true)
				ci.draw_circle(c + Vector2(8, -13), 5.5, P.SAGE)
				ci.draw_circle(c + Vector2(-6, -12), 4.5, P.MINT)
		else:
			if h >= 3:
				# Sizzling island roast platter (+3 HP)!
				ci.draw_line(c + Vector2(-16, 4), c + Vector2(16, 4), P.INK, 7.0, true)
				ci.draw_line(c + Vector2(-16, 4), c + Vector2(16, 4), P.PAPER, 3.5, true)
				ci.draw_circle(c + Vector2(0, 2), 14.0, P.INK)
				ci.draw_circle(c + Vector2(0, 2), 11.5, P.ROSE)
				ci.draw_circle(c + Vector2(4, -2), 3.6, P.BUTTER)
			elif h == 2:
				# Fresh grilled reef fish (+2 HP)!
				var fpts := PackedVector2Array([c + Vector2(-16, 2), c + Vector2(-6, -10), c + Vector2(10, -8), c + Vector2(16, 2), c + Vector2(10, 12), c + Vector2(-6, 12)])
				ci.draw_colored_polygon(fpts, P.PEACH)
				fpts.append(fpts[0])
				ci.draw_polyline(fpts, P.INK, 2.4, true)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 2), c + Vector2(-22, -7), c + Vector2(-22, 11)]), P.PEACH_DEEP)
				ci.draw_circle(c + Vector2(9, -1), 2.5, P.INK)
			else:
				# Savory island meat drumstick (+1 HP)!
				ci.draw_line(c + Vector2(-14, 7), c + Vector2(8, -7), P.INK, 7.0, true)
				ci.draw_line(c + Vector2(-14, 7), c + Vector2(8, -7), P.PAPER, 3.5, true)
				ci.draw_circle(c + Vector2(-15, 8), 4.0, P.PAPER)
				ci.draw_circle(c + Vector2(5, -4), 12.0, P.INK)
				ci.draw_circle(c + Vector2(5, -4), 9.6, P.PEACH)
				ci.draw_circle(c + Vector2(8, -7), 3.0, P.BUTTER_SOFT)
		return
	match iid:
		"miracle_poultice":
			# Crisp herbal healing leaf + emerald cross!
			ci.draw_circle(c, 15.0, P.INK)
			ci.draw_circle(c, 12.8, P.MINT_SOFT)
			ci.draw_rect(Rect2(c + Vector2(-3.5, -9.5), Vector2(7.0, 19.0)), P.MINT_DEEP)
			ci.draw_rect(Rect2(c + Vector2(-9.5, -3.5), Vector2(19.0, 7.0)), P.MINT_DEEP)
			ci.draw_circle(c + Vector2(11, -11), 4.5, P.BUTTER)
		"trivia_codex":
			# Open illustrated Soggy Encyclopedia with golden ribbon & "?" sparkle!
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -9), c + Vector2(0, -12), c + Vector2(0, 11), c + Vector2(-16, 13)]), P.PAPER)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(16, -9), c + Vector2(0, -12), c + Vector2(0, 11), c + Vector2(16, 13)]), P.BUTTER_SOFT)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-16, -9), c + Vector2(0, -12), c + Vector2(16, -9), c + Vector2(16, 13), c + Vector2(0, 11), c + Vector2(-16, 13), c + Vector2(-16, -9)]), P.INK, 2.4, true)
			ci.draw_line(c + Vector2(0, -12), c + Vector2(0, 11), P.INK, 2.2)
			ci.draw_line(c + Vector2(5, 11), c + Vector2(8, 17), P.ROSE, 3.0, true)
			P.draw_text_centered(ci, P.font_ui(), c + Vector2(-8, 1), "?", 13, P.LAVENDER_DEEP)
			P.draw_text_centered(ci, P.font_ui(), c + Vector2(8, 1), "!", 13, P.MINT_DEEP)
		"immunity_idol":
			var pts := PackedVector2Array([c + Vector2(-12, 14), c + Vector2(-15, -8), c + Vector2(-6, 0), c + Vector2(0, -16), c + Vector2(6, 0), c + Vector2(15, -8), c + Vector2(12, 14)])
			ci.draw_colored_polygon(pts, P.BUTTER)
			pts.append(pts[0])
			ci.draw_polyline(pts, P.INK, 2.5, true)
			ci.draw_circle(c + Vector2(0, 4), 4.0, P.ROSE)
		"talisman_falls", "talisman_bluffs", "talisman_bunker":
			var r1 := 14.0 + sin(t * 4.0) * 1.5
			ci.draw_circle(c, r1, P.MINT)
			ci.draw_arc(c, r1, 0.0, TAU, 20, P.INK, 2.5, true)
			ci.draw_arc(c, r1 * 0.55, t * 2.0, t * 2.0 + PI * 1.4, 16, P.PAPER, 3.0, true)
			ci.draw_circle(c, 3.5, P.BUTTER)
		"martyr_vial", "heartwood_sac":
			ci.draw_circle(c + Vector2(-5, -2), 7.5, P.ROSE)
			ci.draw_circle(c + Vector2(5, -2), 7.5, P.ROSE)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 0), c + Vector2(12, 0), c + Vector2(0, 14)]), P.ROSE)
			ci.draw_circle(c, 3.5, P.PAPER)
		"signal_flare":
			ci.draw_line(c + Vector2(-12, 12), c + Vector2(6, -6), P.INK, 7.0, true)
			ci.draw_line(c + Vector2(-12, 12), c + Vector2(6, -6), P.PEACH, 4.0, true)
			ci.draw_circle(c + Vector2(10, -10), 7.0 + sin(t * 8.0) * 1.5, P.BUTTER)
		"smoke_bomb":
			ci.draw_circle(c + Vector2(-7, 3), 9.0, P.LAVENDER)
			ci.draw_circle(c + Vector2(7, 4), 8.5, P.LAVENDER_SOFT)
			ci.draw_circle(c + Vector2(0, -4), 10.0, P.PAPER)
			ci.draw_arc(c + Vector2(0, -4), 10.0, 0.0, TAU, 16, P.INK, 2.0, true)
		"scavenger_hook":
			ci.draw_arc(c + Vector2(2, 2), 11.0, -PI * 0.2, PI * 1.25, 18, P.INK, 4.5, true)
			ci.draw_line(c + Vector2(-10, -12), c + Vector2(-6, 0), P.INK, 4.0, true)
		"campfire_pot":
			ci.draw_circle(c + Vector2(0, 4), 12.0, P.INK)
			ci.draw_circle(c + Vector2(0, 2), 9.0, P.PEACH)
			ci.draw_line(c + Vector2(-5, -10), c + Vector2(-3, -16), P.BUTTER, 2.5, true)
			ci.draw_line(c + Vector2(4, -10), c + Vector2(6, -16), P.BUTTER, 2.5, true)
		"poisoned_snack":
			ci.draw_circle(c + Vector2(0, 3), 13.0, P.INK)
			ci.draw_circle(c + Vector2(0, 3), 10.5, P.BUTTER)
			ci.draw_circle(c + Vector2(-4, 1), 2.5, P.LAVENDER_DEEP)
			ci.draw_circle(c + Vector2(4, 1), 2.5, P.LAVENDER_DEEP)
			ci.draw_arc(c + Vector2(0, 6), 5.0, 0.1, PI - 0.1, 10, P.LAVENDER_DEEP, 2.2, true)
		_:
			ci.draw_rect(Rect2(c - Vector2(12, 11), Vector2(24, 22)), accent)
			ci.draw_rect(Rect2(c - Vector2(12, 11), Vector2(24, 22)), P.INK, false, 2.5)
			ci.draw_line(c + Vector2(0, -11), c + Vector2(0, 11), P.INK, 2.0)
