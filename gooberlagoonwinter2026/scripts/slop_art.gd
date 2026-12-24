extends RefCounted
## SUPER SLOP BROS — Deluxe Cel-Shaded Cartoon Character Art Engine!
## 42+ bespoke iconic/comedy silhouettes, expressive articulated humanoids,
## quadrupeds, birds, mechs, live milling-crowd renderer, large pedestal showcase,
## matching high-contrast portraits, items, assists, Master Slop Hand, and crisp UI-font VFX!

const UI := preload("res://scripts/ui_kit.gd")

const PLAYER_COLORS := [
	Color("ff4448"), # P1 Red
	Color("3a8eff"), # P2 Blue
	Color("ffd428"), # P3 Gold
	Color("3cd458"), # P4 Green
	Color("ff8426"), # P5 Orange
	Color("44e4e8"), # P6 Cyan
	Color("e856d4"), # P7 Pink
	Color("b668ff"), # P8 Violet
]

const TEAM_COLORS := [
	Color("ff3e46"), # Team 0: Red
	Color("3a8eff"), # Team 1: Blue
	Color("36d45a"), # Team 2: Green
	Color("ffd232"), # Team 3: Gold
]

const TEAM_NAMES := ["RED", "BLUE", "GREEN", "GOLD"]

const INK_BASE := Color("101320")
const SKIN_LIGHT := Color("ffd6b4")
const SKIN_WARM := Color("f2ba8c")
const SKIN_TAN := Color("d69664")
const SKIN_PALE := Color("f7e4d6")
const SKIN_GREEN := Color("6ec24c")
const SKIN_YELLOW := Color("ffd93b")
const SKIN_GRAY := Color("c6ccd8")

static var _trait_cache: Dictionary = {}
static var _ellipse_unit_cache: Dictionary = {}


static func slot_color(slot_idx: int, team_mode: bool = false, team_idx: int = 0) -> Color:
	if team_mode:
		return TEAM_COLORS[posmod(team_idx, TEAM_COLORS.size())]
	return PLAYER_COLORS[posmod(slot_idx, PLAYER_COLORS.size())]


static func alt_palette(base1: Color, base2: Color, alt_idx: int) -> Array:
	match posmod(alt_idx, 4):
		1:
			return [base2.lightened(0.06), base1.lightened(0.08)]
		2:
			return [Color.from_hsv(fmod(base1.h + 0.36, 1.0), clampf(base1.s * 1.05, 0.45, 0.95), clampf(base1.v, 0.65, 1.0)), Color("ffd43b")]
		3:
			return [base1.darkened(0.52).lerp(Color("1c162e"), 0.45), Color("ff4468") if base2.h > 0.25 else Color("4cf2ff")]
		_:
			return [base1, base2]


# ==============================================================================
# CHARACTER TRAIT & BESPOKE SILHOUETTE CLASSIFIER (O(1) CACHED FOR ALL 240!)
# ==============================================================================

static func _traits(fighter: Dictionary) -> Dictionary:
	var fid: int = int(fighter.get("id", -1))
	if fid >= 0 and _trait_cache.has(fid):
		return _trait_cache[fid]

	var nm: String = str(fighter.get("name", ""))
	var low: String = nm.to_lower()
	var shape: String = str(fighter.get("shape", "std"))
	var hat: String = str(fighter.get("hat", "none"))
	var arch: String = str(fighter.get("arch", "plumber"))
	var c1: Color = fighter.get("col1", Color("5588ff"))
	var c2: Color = fighter.get("col2", Color("ffdd44"))

	var special: String = ""
	var skin: Color = SKIN_LIGHT
	var is_animal: bool = false
	var is_mech: bool = false
	var hair: String = "short"
	var hair_col: Color = Color("3b2618")
	var eye_style: String = "cartoon"
	var outfit: String = "tunic"
	var mustache: int = 0 # 0=none, 1=curvy, 2=zigzag, 3=walrus
	var beard: bool = false
	var blush: bool = false
	var cape: bool = (arch == "swordie" or arch == "mage")
	var wings: bool = (hat == "halo" or low.contains("gloamwing") or low.contains("charizardo") or low.contains("ridley") or low.contains("morrigan") or low.contains("sephi"))

	# ---- 1. BESPOKE ICONIC & COMEDY SILHOUETTES ----
	if low.contains("plumbero") or low.contains("greenigio") or low.contains("wario") or low.contains("waluigoid"):
		special = "plumber"
		skin = SKIN_LIGHT
		mustache = 2 if (low.contains("wario") or low.contains("waluig")) else 1
		outfit = "overalls"
		hair_col = Color("3c2314")
	elif low.contains("kirbo") or low.contains("jiggly") or low.contains("fall-bean"):
		special = "puff"
		eye_style = "anime_sparkle"
		blush = true
	elif low.contains("sonk") or low.contains("knuckz") or low.contains("tailsy") or low.contains("crashy") or low.contains("ratchet"):
		special = "hedgehog"
		is_animal = true
		skin = SKIN_WARM
	elif low.contains("puck-man"):
		special = "puckman"
	elif low.contains("steve-o") or low.contains("creeper") or low.contains("meat-cube"):
		special = "blocky_hero"
	elif low.contains("tetris"):
		special = "tetris"
	elif low.contains("among-sus"):
		special = "crewmate"
	elif low.contains("sponge-bobble"):
		special = "sponge"
	elif low.contains("pat-starfish"):
		special = "starfish"
	elif low.contains("toaster"):
		special = "toaster"
	elif low.contains("traffic cone"):
		special = "cone"
	elif low.contains("grand piano"):
		special = "piano"
	elif low.contains("whole taco"):
		special = "taco"
	elif low.contains("moon itself"):
		special = "moon"
	elif low.contains("banana peel"):
		special = "banana"
	elif low.contains("skibidi"):
		special = "toilet"
	elif low.contains("shark with legs"):
		special = "shark"
	elif low.contains("crazy taxi"):
		special = "taxi"
	elif low.contains("office chair"):
		special = "chair"
	elif low.contains("roomba"):
		special = "roomba"
	elif low.contains("forklift"):
		special = "forklift"
	elif low.contains("404 not found"):
		special = "error404"
	elif low.contains("old rudder"):
		special = "sailboat"
	elif low.contains("shai-hulud"):
		special = "sandworm"
	elif low.contains("sanz") or low.contains("papy") or low.contains("skeleton"):
		special = "skeleton"
	elif low.contains("hollow bug") or low.contains("hornet"):
		special = "hollow"
	elif low.contains("daft vader"):
		special = "vader"
		cape = true
	elif low.contains("shrek"):
		special = "shrek"
		skin = Color("74b844")
	elif low.contains("glados-spud"):
		special = "potato"
	elif low.contains("flowey"):
		special = "flower"
	elif low.contains("sack-boyo"):
		special = "burlap"
	elif low.contains("totoro"):
		special = "totoro"
	elif low.contains("moby cloud"):
		special = "whale"
	elif low.contains("kraken") or low.contains("octavius") or low.contains("octo-dad"):
		special = "octopus"
	elif low.contains("slop itself"):
		special = "slime"
	elif low.contains("toadstool"):
		special = "mushroom"
	elif low.contains("r2-goober") or low.contains("wall-beep") or low.contains("bender") or low.contains("astro-botto") or low.contains("turntable"):
		special = "robot_dome"
		is_mech = true
	elif low.contains("peekachu") or low.contains("yosho") or low.contains("froggerton") or low.contains("pepe") or low.contains("wizard frog") or low.contains("kermit") or low.contains("slippy"):
		special = "critter_iconic"
		is_animal = true
		blush = low.contains("peekachu")
	elif low.contains("cup-bro") or low.contains("q-bort"):
		special = "cup"
	elif low.contains("groot"):
		special = "tree"
	elif low.contains("nyan"):
		special = "nyan"
	elif hat == "beak" or low.contains("goose") or low.contains("duck") or low.contains("gull") or low.contains("honk") or low.contains("falco") or low.contains("chocobob") or low.contains("chicken") or low.contains("kazoo") or low.contains("strider"):
		if not low.contains("hiryu") and not low.contains("banjo"):
			special = "bird"
			is_animal = true
	elif shape == "quad":
		special = "quadruped"
		is_animal = true

	# ---- 2. RICH TRAITS FOR HUMANOIDS, CRITTERS, MECHS & HEROES ----
	if special == "":
		# Detect mechs / helmeted / full-suit heroes
		if hat in ["visor", "helmet"] or low.contains("mega dude") or low.contains("bomber") or low.contains("meta knight") or low.contains("eva unit") or low.contains("v1-") or low.contains("robo-") or low.contains("mando") or low.contains("iron-tin") or low.contains("master chef") or low.contains("sammy aran") or low.contains("slop trooper") or low.contains("doom-guyver") or low.contains("shovel buddy") or low.contains("brassie"):
			is_mech = true
			if low.contains("cap'n falafel") or low.contains("mega dude") or low.contains("bomber") or low.contains("viewtiful") or low.contains("gordon") or low.contains("terminator") or low.contains("neo-") or low.contains("dr. omelette") or low.contains("arthur") or low.contains("thor") or low.contains("dig-dugger") or low.contains("sir rowan") or low.contains("granny") or low.contains("captain jet"):
				is_mech = false
				skin = SKIN_LIGHT
			else:
				skin = c1.lightened(0.08)
				eye_style = "cool_visor"
				outfit = "armor"

		# Detect non-human skin / fur tones
		if low.contains("hulk") or low.contains("yogurts") or low.contains("bowsy") or low.contains("t-rex"):
			skin = Color("5ec04c")
			is_animal = low.contains("bowsy") or low.contains("t-rex")
		elif low.contains("homer"):
			skin = SKIN_YELLOW
			hair = "none"
		elif low.contains("ganon"):
			skin = Color("5c6e58")
			hair = "spiky_anime"
			hair_col = Color("c83224")
			beard = true
		elif low.contains("kratos"):
			skin = Color("ede8e2")
			hair = "bald_shine"
			beard = true
			hair_col = Color("2a221c")
		elif low.contains("squid-clarinet"):
			skin = Color("76c2b2")
			is_animal = true
		elif low.contains("perry"):
			skin = Color("28bfa8")
			is_animal = true
		elif low.contains("dr. omelette"):
			skin = SKIN_LIGHT
			mustache = 3
			hair = "bald_shine"
			eye_style = "sunglasses"
		elif low.contains("chew-barker") or low.contains("kong") or low.contains("donkey") or low.contains("diddy") or low.contains("banjo") or low.contains("freddy") or low.contains("doge") or low.contains("cheems") or low.contains("garf") or low.contains("snoopy") or low.contains("jake") or low.contains("bluey") or low.contains("gumball") or low.contains("faux") or low.contains("wolf") or low.contains("lucari") or low.contains("mew-three") or low.contains("charizardo") or low.contains("ridley") or low.contains("godzilla") or low.contains("bugs") or low.contains("e.t.") or low.contains("beefo") or low.contains("gloamwing") or low.contains("earthworm") or low.contains("midna") or low.contains("balatro") or low.contains("vampire") or low.contains("lucreto") or low.contains("cocoletta") or low.contains("pepsi"):
			is_animal = true
			skin = c1
			if low.contains("donkey") or low.contains("diddy") or low.contains("banjo") or low.contains("faux") or low.contains("doge") or low.contains("cheems") or low.contains("bugs") or low.contains("snoopy"):
				blush = false
		elif not is_mech:
			# Distinct warm human skin variation
			var h_skin: int = abs(hash(nm)) % 4
			if low.contains("saitama") or low.contains("gigachad") or low.contains("isaac"):
				skin = SKIN_PALE if low.contains("isaac") else (SKIN_GRAY if low.contains("gigachad") else SKIN_LIGHT)
			elif low.contains("luffy") or low.contains("broku") or low.contains("ryuu") or low.contains("akuma") or low.contains("kratos") or low.contains("zagreus") or low.contains("florida"):
				skin = SKIN_WARM
			elif h_skin == 2:
				skin = SKIN_TAN
			elif h_skin == 3:
				skin = SKIN_WARM
			else:
				skin = SKIN_LIGHT

		# Hair & facial features for humanoids
		if low.contains("saitama") or low.contains("pik-card") or low.contains("isaac") or low.contains("heavy weapons"):
			hair = "bald_shine"
		elif low.contains("gandalf") or low.contains("lincolator") or low.contains("gnome") or low.contains("barnacle") or low.contains("e=mc") or low.contains("zangief") or low.contains("peppino"):
			beard = not low.contains("peppino") and not low.contains("e=mc")
			mustache = 1 if (low.contains("peppino") or low.contains("e=mc")) else 0
			hair = "afro" if low.contains("e=mc") else "short"
			hair_col = Color("e6eaf2") if (low.contains("gandalf") or low.contains("e=mc") or low.contains("gnome") or low.contains("barnacle")) else Color("2a221c")
		elif low.contains("apricot") or low.contains("zolda") or low.contains("sailor") or low.contains("tifa") or low.contains("bayo") or low.contains("madeline") or low.contains("chell") or low.contains("morrigan") or low.contains("chun") or low.contains("oona") or low.contains("granny"):
			hair = "long_flowing"
			eye_style = "anime_sparkle"
			if low.contains("apricot") or low.contains("zolda") or low.contains("sailor"):
				hair_col = Color("ffda44")
				outfit = "dress"
			elif low.contains("madeline"):
				hair_col = Color("e03c2c")
			elif low.contains("morrigan"):
				hair_col = Color("44d88c")
			elif low.contains("oona") or low.contains("granny"):
				hair_col = Color("e8edf6")
			else:
				hair_col = Color("1e1a26")
		elif hat == "spiky" or low.contains("broku") or low.contains("veggie") or low.contains("cloudy") or low.contains("sephi") or low.contains("sora") or low.contains("chrono") or low.contains("phoenix") or low.contains("zagreus") or low.contains("akuma") or low.contains("dante"):
			hair = "spiky_anime"
			if low.contains("cloudy") or low.contains("ken-do") or low.contains("guile") or low.contains("duke") or low.contains("naru") or low.contains("little prince") or low.contains("lonk"):
				hair_col = Color("ffd23f")
			elif low.contains("sephi") or low.contains("ultra-broku") or low.contains("dante"):
				hair_col = Color("dce6f5")
			elif low.contains("akuma") or low.contains("chrono") or low.contains("roy"):
				hair_col = Color("d8322c")
			elif low.contains("marf") or low.contains("ike"):
				hair_col = Color("284cb8")
			else:
				hair_col = Color("1e202c")
		elif low.contains("lonk") or low.contains("little prince") or low.contains("thor") or low.contains("naru") or low.contains("terry") or low.contains("shaggy") or low.contains("wren") or low.contains("marf") or low.contains("roy") or low.contains("luke"):
			hair = "short"
			if low.contains("marf"):
				hair_col = Color("2852c8")
			elif low.contains("roy"):
				hair_col = Color("df3630")
			elif low.contains("wren"):
				hair_col = Color("5a3820")
			elif low.contains("shaggy"):
				hair_col = Color("8c5424")
			else:
				hair_col = Color("ffd23f")

		# Outfits
		if low.contains("lincolator") or low.contains("phoenix") or low.contains("t-rex") or low.contains("spike cowboy") or low.contains("octo-dad") or low.contains("neo"):
			outfit = "suit_tie"
		elif low.contains("ryuu") or low.contains("ken-do") or low.contains("broku") or low.contains("akuma") or low.contains("kazuya") or low.contains("zangief") or low.contains("little mac"):
			outfit = "gi_belt"
		elif low.contains("apricot") or low.contains("zolda") or low.contains("sailor") or low.contains("oona") or low.contains("cocoletta"):
			outfit = "dress"
		elif arch == "heavy" or hat in ["helmet", "visor"]:
			outfit = "armor"
		elif arch in ["spacie", "speedster", "zoner"]:
			outfit = "jacket"
		else:
			outfit = "tunic"

		if low.contains("neo") or low.contains("terminator") or low.contains("duke") or low.contains("gordon") or low.contains("kraken"):
			eye_style = "sunglasses"
		elif low.contains("spidey") or low.contains("bat-dude") or low.contains("v1") or low.contains("meta knight") or low.contains("lucreto"):
			eye_style = "glow_slit"

	var out := {
		"special": special,
		"skin": skin,
		"is_animal": is_animal,
		"is_mech": is_mech,
		"hair": hair,
		"hair_col": hair_col,
		"eye_style": eye_style,
		"outfit": outfit,
		"mustache": mustache,
		"beard": beard,
		"blush": blush,
		"cape": cape,
		"wings": wings,
	}
	if fid >= 0:
		_trait_cache[fid] = out
	return out


# ==============================================================================
# PUBLIC ENTRY POINTS: PORTRAIT, CROWD, SHOWCASE, & BATTLE FIGHTER
# ==============================================================================

static func draw_portrait(c: CanvasItem, fighter: Dictionary, center: Vector2, radius: float, alt_idx: int = 0) -> void:
	var pal := alt_palette(fighter.get("col1", Color("5588ff")), fighter.get("col2", Color("ffdd44")), alt_idx)
	var c1: Color = pal[0]
	var c2: Color = pal[1]
	var tr: Dictionary = _traits(fighter)
	var special: String = str(tr["special"])
	var s: float = radius / 23.0
	var ink := INK_BASE

	# Bust portrait uses our real bespoke silhouettes (cropped/centered nicely inside radius!)
	if special != "":
		_draw_bespoke_character(c, special, fighter, tr, center + Vector2(0.0, 2.5 * s), s * 0.96, 1.0, 0.0, 0.0, false, false, false, false, c1, c2, ink, true)
		return

	var head_p: Vector2 = center + Vector2(0.0, 1.0 * s)
	var hat: String = str(fighter.get("hat", "none"))
	var weapon: String = str(fighter.get("weapon", "none"))
	var shape: String = str(fighter.get("shape", "std"))
	var skin: Color = tr["skin"] if alt_idx == 0 else (tr["skin"] if not bool(tr["is_animal"]) and not bool(tr["is_mech"]) else c1)

	# Background cape or weapon peek
	if bool(tr["cape"]):
		var cp := PackedVector2Array([
			head_p + Vector2(-9.0 * s, 9.0 * s),
			head_p + Vector2(-19.0 * s, 20.0 * s),
			head_p + Vector2(12.0 * s, 20.0 * s),
		])
		c.draw_colored_polygon(cp, c2.darkened(0.18))
	if weapon != "none" and radius >= 14.0:
		_draw_weapon(c, weapon, head_p + Vector2(14.5 * s, 4.0 * s), 1.0, -0.62, s * 0.68, c2)

	# Shoulders & Collar
	var sh_p := head_p + Vector2(0.0, 14.0 * s)
	_draw_cel_ellipse(c, sh_p, 13.5 * s, 8.5 * s, c1, ink, 2.0 * s, 12)
	c.draw_colored_polygon(PackedVector2Array([
		head_p + Vector2(-5.5 * s, 8.5 * s),
		head_p + Vector2(0.0, 14.5 * s),
		head_p + Vector2(5.5 * s, 8.5 * s),
	]), c2)

	# Head + Hair + Expressive Face + Hat
	_draw_humanoid_head(c, head_p, 1.0, s * 1.04, shape, hat, tr, c1, c2, skin, ink, "idle", 0.0, false)


## Fast, crisp, adorable full-body renderer for ALL 240 fighters milling live on CSS stage!
static func draw_crowd_fighter(c: CanvasItem, fighter: Dictionary, foot_pos: Vector2, s: float, anim_t: float, facing: float, action: String, alt_idx: int = 0, alpha: float = 1.0, highlighted: bool = false) -> void:
	var pal := alt_palette(fighter.get("col1", Color("5588ff")), fighter.get("col2", Color("ffdd44")), alt_idx)
	var c1: Color = pal[0]
	var c2: Color = pal[1]
	var tr: Dictionary = _traits(fighter)
	var ink := Color(INK_BASE.r, INK_BASE.g, INK_BASE.b, alpha)
	if alpha < 0.99:
		c1 = c1.lerp(Color("161c34"), 0.55)
		c2 = c2.lerp(Color("161c34"), 0.55)
		c1.a = alpha
		c2.a = alpha

	# Ground shadow oval under feet
	c.draw_colored_polygon(_ellipse_pts(foot_pos + Vector2(0.0, 1.0 * s), 16.5 * s, 4.4 * s, 10), Color(0.0, 0.0, 0.0, 0.36 * alpha))
	if highlighted:
		c.draw_colored_polygon(_ellipse_pts(foot_pos + Vector2(0.0, 1.0 * s), 21.0 * s, 6.2 * s, 12), Color(1.0, 0.88, 0.34, 0.38))

	var body_center := foot_pos + Vector2(0.0, -23.0 * s)
	var walk_stride: float = sin(anim_t * 14.0) * 7.5 * s if action == "walk" else 0.0
	var bob: float = absf(sin(anim_t * 14.0)) * 3.0 * s if action == "walk" else sin(anim_t * 3.6) * 1.6 * s
	var is_wave: bool = (action == "wave" or action == "cheer")
	var is_cheer: bool = (action == "cheer")
	var blink: bool = fmod(anim_t * 0.72 + float(int(fighter.get("id", 0)) * 0.37), 4.6) > 4.42

	var special: String = str(tr["special"])
	if special != "":
		_draw_bespoke_character(c, special, fighter, tr, body_center + Vector2(0.0, -bob), s, facing, anim_t, walk_stride, is_wave, is_cheer, false, blink, c1, c2, ink, false)
	else:
		_draw_cartoon_humanoid(c, fighter, tr, body_center + Vector2(0.0, -bob), s, facing, anim_t, walk_stride, is_wave, is_cheer, false, false, blink, c1, c2, ink, 1.0, 1.0, 0.0, -0.35, Vector2.ZERO, false, false, str(fighter.get("weapon", "none")))


## Full-detail animated pedestal fighter for CSS Right-Side Showcase AND Victory Podium!
static func draw_showcase_fighter(c: CanvasItem, fighter: Dictionary, foot_pos: Vector2, s: float, anim_t: float, alt_idx: int = 0, mood: String = "idle") -> void:
	var pal := alt_palette(fighter.get("col1", Color("5588ff")), fighter.get("col2", Color("ffdd44")), alt_idx)
	var c1: Color = pal[0]
	var c2: Color = pal[1]
	var tr: Dictionary = _traits(fighter)
	var ink := INK_BASE

	var is_cheer: bool = (mood == "cheer")
	var is_clap: bool = (mood == "clap")
	var hop: float = absf(sin(anim_t * 5.8)) * (14.0 * s) if is_cheer else (absf(sin(anim_t * 7.2)) * (2.6 * s) if is_clap else sin(anim_t * 3.4) * (2.6 * s))
	var facing: float = 1.0
	var stride: float = sin(anim_t * 11.6) * (6.0 * s) if is_cheer else 0.0
	var blink: bool = (not is_cheer) and (fmod(anim_t, 3.8) > 3.64)

	# Contact floor shadow
	var sh_scale: float = clampf(1.0 - hop / (38.0 * s), 0.55, 1.0)
	c.draw_colored_polygon(_ellipse_pts(foot_pos + Vector2(0.0, 2.0 * s), 20.0 * s * sh_scale, 5.5 * s * sh_scale, 14), Color(0.0, 0.0, 0.0, 0.38))

	var body_center := foot_pos + Vector2(0.0, -24.0 * s - hop)
	var hop_k := absf(sin(anim_t * 5.8)) if is_cheer else 0.0
	var clap_ph := absf(sin(anim_t * 7.2)) if is_clap else 0.0
	var sc_sx := lerpf(1.12, 0.92, hop_k) if is_cheer else ((1.0 + (1.0 - clap_ph) * 0.045) if is_clap else (1.0 - sin(anim_t * 3.4) * 0.025))
	var sc_sy := lerpf(0.90, 1.12, hop_k) if is_cheer else ((1.0 - (1.0 - clap_ph) * 0.035) if is_clap else (1.0 + sin(anim_t * 3.4) * 0.032))
	var sc_tilt := sin(anim_t * 5.8) * 0.09 if is_cheer else (sin(anim_t * 3.6) * 0.035 if is_clap else 0.0)
	if is_cheer:
		for si_v in 4:
			var sa_v := anim_t * 3.6 + float(si_v) * PI * 0.5
			var sp_v := body_center + Vector2(cos(sa_v) * 28.0 * s, sin(sa_v) * 20.0 * s - 8.0 * s)
			c.draw_circle(sp_v, 2.8 * s, Color("ffe866"))
	var special: String = str(tr["special"])
	if special != "":
		var lxf_s := Transform2D(sc_tilt, body_center) * Transform2D().scaled(Vector2(sc_sx, sc_sy)) * Transform2D(0.0, -body_center)
		c.draw_set_transform_matrix(lxf_s)
		_draw_bespoke_character(c, special, fighter, tr, body_center, s, facing, anim_t, stride, is_cheer, is_cheer, false, blink, c1, c2, ink, false)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		_draw_cartoon_humanoid(c, fighter, tr, body_center, s, facing, anim_t, stride, is_cheer, is_cheer, false, false, blink, c1, c2, ink, sc_sx, sc_sy, sc_tilt, -0.35 + sin(anim_t * 3.0) * 0.12, Vector2.ZERO, false, false, "none" if is_clap else str(fighter.get("weapon", "none")))
	# Classic Smash Bros polite clapping hands & comic clap bursts for podium runners-up!
	if is_clap:
		var clap_gap := (1.0 - clap_ph) * 6.8 * s
		var cp_mid := body_center + Vector2(1.0 * s, 4.0 * s)
		var lh := cp_mid + Vector2(-clap_gap - 2.6 * s, sin(anim_t * 7.2) * 1.4 * s)
		var rh := cp_mid + Vector2(clap_gap + 2.6 * s, -sin(anim_t * 7.2) * 1.4 * s)
		c.draw_circle(lh, 4.8 * s, ink)
		c.draw_circle(lh, 3.2 * s, Color("fff7ee"))
		c.draw_circle(rh, 4.8 * s, ink)
		c.draw_circle(rh, 3.2 * s, Color("fff7ee"))
		if clap_ph > 0.86:
			for cli in 3:
				var cla := -PI * 0.72 + float(cli) * 0.36
				var p0 := cp_mid + Vector2(cos(cla), sin(cla)) * (6.5 * s)
				var p1 := cp_mid + Vector2(cos(cla), sin(cla)) * (13.0 * s)
				c.draw_line(p0, p1, Color("ffe866"), 2.2 * s)


# ==============================================================================
# DRAMATIC CHARACTER-THEMED MATCH-START ENTRANCES (7 STYLES!)
# ==============================================================================

static func entrance_style_for(fighter: Dictionary) -> String:
	var low: String = str(fighter.get("name", "")).to_lower()
	var arch: String = str(fighter.get("arch", "plumber"))
	if low.contains("plumbero") or low.contains("greenigio") or low.contains("wario") or low.contains("waluig") or low.contains("bowsy") or low.contains("toadstool") or low.contains("yosho") or low.contains("apricot") or low.contains("donkey") or low.contains("diddy") or arch == "plumber":
		return "pipe"
	if low.contains("r2-") or low.contains("sammy") or low.contains("mega dude") or low.contains("faux") or low.contains("falco") or low.contains("v1-") or low.contains("master chef") or low.contains("slop trooper") or low.contains("mando") or low.contains("iron-tin") or low.contains("daft vader") or low.contains("luke") or low.contains("pik-card") or low.contains("wall-beep") or low.contains("bender") or low.contains("astro") or arch in ["zoner", "spacie"]:
		return "beam"
	if low.contains("barnaby") or low.contains("snoopy") or low.contains("goose") or low.contains("banjo") or low.contains("wren") or low.contains("little prince") or low.contains("fall-bean") or low.contains("kirbo") or low.contains("jiggly") or low.contains("duck") or low.contains("gull") or arch == "puff":
		return "parachute"
	if low.contains("toaster") or low.contains("garf") or low.contains("steve") or low.contains("piano") or low.contains("taco") or low.contains("bat-dude") or low.contains("among-sus") or low.contains("balatro") or low.contains("solid") or arch in ["wildcard", "trickster"]:
		return "crate"
	if low.contains("sanz") or low.contains("papy") or low.contains("zolda") or low.contains("gandalf") or low.contains("hollow") or low.contains("bayo") or low.contains("sephi") or low.contains("mew") or low.contains("flowey") or low.contains("skeleton") or arch == "mage":
		return "portal"
	if low.contains("peekachu") or low.contains("thor") or low.contains("broku") or low.contains("veggie") or low.contains("saitama") or low.contains("kratos") or low.contains("godzilla") or low.contains("shrek") or low.contains("super-buddy") or arch in ["heavy", "brawler"]:
		return "lightning"
	return "skydrop"


static func entrance_draw_offset(style: String, ent_p: float) -> Vector2:
	var p := clampf(ent_p, 0.0, 1.0)
	match style:
		"pipe":
			# Pop up out of warp pipe & hop onto spawn!
			if p < 0.55:
				return Vector2(0.0, lerpf(36.0, -28.0, p / 0.55))
			var k := (p - 0.55) / 0.45
			return Vector2(0.0, -sin((1.0 - k) * PI * 0.5) * 28.0)
		"parachute":
			var inv := 1.0 - p
			return Vector2(sin(p * TAU * 1.4) * 26.0 * inv, -240.0 * inv * inv)
		"crate":
			if p < 0.65:
				return Vector2(sin(p * 42.0) * 3.0, 0.0)
			var kb := (p - 0.65) / 0.35
			return Vector2(0.0, -sin(kb * PI) * 30.0)
		"portal":
			return Vector2(0.0, -sin(p * PI) * 18.0)
		"lightning", "skydrop":
			var fall_k := clampf(p / 0.72, 0.0, 1.0)
			return Vector2(0.0, -320.0 * pow(1.0 - fall_k, 2.2))
		_:
			return Vector2(0.0, -16.0 * (1.0 - p))


static func draw_entrance_prop(c: CanvasItem, f: RefCounted, base_pos: Vector2, ent_p: float, team_mode: bool, front_layer: bool) -> void:
	var p := clampf(ent_p, 0.0, 1.0)
	if p >= 0.99:
		return
	var style: String = entrance_style_for(f.data)
	var pcol := slot_color(int(f.slot), team_mode, int(f.team))
	var fade := clampf((1.0 - p) * 3.8, 0.0, 1.0)
	var ink := Color(0.07, 0.08, 0.14, fade)
	match style:
		"pipe":
			if not front_layer:
				return
			var py := base_pos.y + 22.0 + (1.0 - fade) * 44.0
			var pr := Rect2(base_pos.x - 24.0, py - 12.0, 48.0, 44.0)
			var lip := Rect2(base_pos.x - 30.0, py - 22.0, 60.0, 15.0)
			c.draw_rect(pr, Color(0.14, 0.66, 0.24, fade), true)
			c.draw_rect(Rect2(pr.position.x + 6.0, pr.position.y, 10.0, pr.size.y), Color(0.42, 0.94, 0.44, fade), true)
			c.draw_rect(pr, ink, false, 3.0)
			c.draw_rect(lip, Color(0.18, 0.76, 0.28, fade), true)
			c.draw_rect(Rect2(lip.position.x + 8.0, lip.position.y + 2.0, 12.0, lip.size.y - 4.0), Color(0.55, 1.0, 0.56, fade), true)
			c.draw_rect(lip, ink, false, 3.0)
		"beam":
			var bw := lerpf(42.0, 4.0, p)
			if not front_layer:
				c.draw_rect(Rect2(base_pos.x - bw * 0.5, base_pos.y - 360.0, bw, 386.0), Color(0.32, 0.94, 1.0, 0.34 * fade), true)
				c.draw_rect(Rect2(base_pos.x - bw * 0.22, base_pos.y - 360.0, bw * 0.44, 386.0), Color(1.0, 1.0, 1.0, 0.58 * fade), true)
			else:
				for ri in 3:
					var ry := base_pos.y + 22.0 - fmod(p * 110.0 + float(ri) * 26.0, 74.0)
					c.draw_arc(Vector2(base_pos.x, ry), 26.0 * (1.0 - p * 0.4), 0.0, TAU, 16, Color(0.45, 0.96, 1.0, 0.78 * fade), 2.8)
		"parachute":
			if not front_layer:
				return
			var fp := base_pos + entrance_draw_offset("parachute", p)
			var cp := fp + Vector2(0.0, -56.0)
			c.draw_line(fp + Vector2(-10.0, -14.0), cp + Vector2(-28.0, 4.0), Color(0.95, 0.96, 1.0, 0.8 * fade), 2.0)
			c.draw_line(fp + Vector2(10.0, -14.0), cp + Vector2(28.0, 4.0), Color(0.95, 0.96, 1.0, 0.8 * fade), 2.0)
			c.draw_line(fp + Vector2(0.0, -16.0), cp + Vector2(0.0, 2.0), Color(0.95, 0.96, 1.0, 0.8 * fade), 1.8)
			var canopy := PackedVector2Array()
			for ci in 11:
				var ca := PI + float(ci) * PI / 10.0
				canopy.append(cp + Vector2(cos(ca) * 32.0, sin(ca) * 22.0 + 4.0))
			c.draw_colored_polygon(canopy, Color(pcol.r, pcol.g, pcol.b, fade))
			c.draw_colored_polygon(PackedVector2Array([cp + Vector2(-11.0, 4.0), cp + Vector2(-10.0, -16.0), cp + Vector2(10.0, -16.0), cp + Vector2(11.0, 4.0)]), Color(1.0, 0.98, 0.92, fade))
			c.draw_polyline(canopy, ink, 2.6)
		"crate":
			if not front_layer:
				return
			if p < 0.65:
				var shk := sin(p * 42.0) * 3.0
				var cr := Rect2(base_pos.x - 24.0 + shk, base_pos.y - 26.0, 48.0, 48.0)
				c.draw_rect(cr, Color("b87a38"), true)
				c.draw_rect(cr, ink, false, 3.0)
				c.draw_line(cr.position, cr.end, Color("7c4a1c"), 4.0)
				c.draw_line(Vector2(cr.end.x, cr.position.y), Vector2(cr.position.x, cr.end.y), Color("7c4a1c"), 4.0)
				UI.draw_text(c, UI.font_title(), Vector2(cr.position.x, cr.position.y + 33.0), "?", 24, Color("ffe866"), 5, HORIZONTAL_ALIGNMENT_CENTER, 48.0)
			else:
				var bk := (p - 0.65) / 0.35
				for bi in 6:
					var ba := -PI * 0.9 + float(bi) * 0.36
					var bp := base_pos + Vector2(cos(ba), sin(ba)) * (bk * 68.0)
					c.draw_rect(Rect2(bp - Vector2(7.0, 4.0), Vector2(14.0, 8.0)), Color(0.75, 0.48, 0.22, 1.0 - bk), true)
		"portal":
			var rad := sin(p * PI) * 42.0
			if not front_layer and rad > 2.0:
				c.draw_circle(base_pos, rad, Color(0.46, 0.14, 0.88, 0.55 * fade))
				c.draw_arc(base_pos, rad, p * 9.0, p * 9.0 + PI * 1.5, 20, Color(0.88, 0.52, 1.0, fade), 4.5)
				c.draw_arc(base_pos, rad * 0.68, -p * 12.0, -p * 12.0 + PI * 1.3, 16, Color(1.0, 0.90, 0.45, fade), 3.0)
		"lightning":
			if not front_layer:
				if p < 0.78:
					var zig := PackedVector2Array([
						base_pos + Vector2(-12.0, -360.0), base_pos + Vector2(16.0, -250.0),
						base_pos + Vector2(-18.0, -160.0), base_pos + Vector2(14.0, -70.0),
						base_pos + Vector2(0.0, 22.0),
					])
					c.draw_polyline(zig, Color(1.0, 0.92, 0.32, 0.72 * fade), 14.0)
					c.draw_polyline(zig, Color(1.0, 1.0, 1.0, 0.95 * fade), 5.0)
				else:
					var rk := (p - 0.78) / 0.22
					c.draw_arc(base_pos + Vector2(0.0, 18.0), lerpf(16.0, 62.0, rk), 0.0, TAU, 20, Color(1.0, 0.90, 0.35, 1.0 - rk), 4.5)
		_:
			if not front_layer:
				if p < 0.72:
					var fp2 := base_pos + entrance_draw_offset("skydrop", p)
					c.draw_line(fp2 + Vector2(-12.0, -56.0), fp2 + Vector2(-12.0, 12.0), Color(1.0, 1.0, 1.0, 0.55 * fade), 3.0)
					c.draw_line(fp2 + Vector2(12.0, -48.0), fp2 + Vector2(12.0, 14.0), Color(pcol.r, pcol.g, pcol.b, 0.75 * fade), 3.5)
				else:
					var rk2 := (p - 0.72) / 0.28
					c.draw_arc(base_pos + Vector2(0.0, 20.0), lerpf(12.0, 56.0, rk2), 0.0, TAU, 18, Color(1.0, 0.96, 0.85, 0.85 * (1.0 - rk2)), 3.6)


# ==============================================================================
# BATTLE FIGHTER RENDERER (FULL CEL-SHADED SILHOUETTES + MELEE COMBAT VFX!)
# ==============================================================================

static func draw_fighter(c: CanvasItem, f: RefCounted, team_mode: bool, show_boxes: bool = false, shadow_y: float = INF, draw_pos_opt: Vector2 = Vector2(INF, INF), draw_tag: bool = true, cam_xf: Transform2D = Transform2D.IDENTITY) -> void:
	if str(f.state) == "ko":
		return
	var data: Dictionary = f.data
	var tr: Dictionary = _traits(data)
	var pal := alt_palette(data.get("col1", Color("5588ff")), data.get("col2", Color("ffdd44")), int(f.alt_idx))
	var c1: Color = pal[0]
	var c2: Color = pal[1]
	var arch: String = str(data.get("arch", "plumber"))
	var held: String = str(f.held_item)
	var weapon: String = str(data.get("weapon", "none"))
	if held == "bat":
		weapon = "homerun"
	elif held == "beam_sword":
		weapon = "beam_sword"
	elif held == "ray_gun":
		weapon = "ray_gun"
	elif held == "fire_flower":
		weapon = "fire_flower"
	if float(f.hammer_t) > 0.0:
		weapon = "gold_hammer"

	var ink := INK_BASE
	var pcol := slot_color(int(f.slot), team_mode, int(f.team))
	var anim_t: float = float(f.anim_t)
	var s: float = f.eff_scale() if f.has_method("eff_scale") else float(f.scale_vis)

	# Warp Star Steerable Meteor Target Reticle!
	if float(f.warp_star_t) > 0.0 and str(f.warp_star_phase) == "aim":
		var wx: float = float(f.warp_star_x)
		var ty: float = shadow_y if shadow_y < 9000.0 else 140.0
		var pulse_w := 0.65 + 0.35 * sin(anim_t * 24.0)
		c.draw_line(Vector2(wx, -460.0), Vector2(wx, ty), Color(1.0, 0.90, 0.32, 0.36 * pulse_w), 28.0)
		c.draw_line(Vector2(wx, -460.0), Vector2(wx, ty), Color(1.0, 1.0, 0.85, 0.76 * pulse_w), 6.0)
		c.draw_arc(Vector2(wx, ty - 10.0), 54.0 * (0.85 + 0.15 * pulse_w), 0.0, TAU, 24, Color("ffe855"), 4.6)
		c.draw_line(Vector2(wx - 68.0, ty - 10.0), Vector2(wx + 68.0, ty - 10.0), Color("ff5838"), 3.2)
		var pill_r := Rect2(wx - 82.0, ty - 96.0, 164.0, 26.0)
		UI.draw_rr(c, pill_r.grow(2.0), Color("ffe855"), 8.0)
		UI.draw_rr(c, pill_r, Color(0.06, 0.08, 0.16, 0.92), 7.0)
		UI.draw_text(c, UI.font_title(), Vector2(pill_r.position.x, pill_r.position.y + 18.0), "◄ STEER METEOR ►", 13, Color("ffe855"), 4, HORIZONTAL_ALIGNMENT_CENTER, pill_r.size.x)
		return

	# True Live Hitstop SDI Vibration Shudder (uses real wall-clock ticks so it vibrates even during hitstop freeze!)
	var hs_t: float = float(f.hitstop_t)
	var shudder := Vector2.ZERO
	if hs_t > 0.0:
		var ht := float(Time.get_ticks_msec()) * 0.095 + float(f.slot) * 1.7
		var amp := clampf(4.0 + hs_t * 44.0, 4.0, 10.5)
		shudder = Vector2(sin(ht) * amp, cos(ht * 1.37) * amp * 0.65)
	var base_p: Vector2 = (f.pos as Vector2) if draw_pos_opt.x > 1e8 else draw_pos_opt
	var pos: Vector2 = base_p + shudder
	var facing: float = float(f.facing)
	var f_vel: Vector2 = f.vel as Vector2

	# Projected Ground Contact Shadow (gives crisp depth & landing alignment while airborne!)
	if bool(f.on_ground):
		c.draw_colored_polygon(_ellipse_pts(pos + Vector2(0.0, 23.0 * s), 20.5 * s, 5.4 * s, 12), Color(0, 0, 0, 0.34))
	elif shadow_y < 9000.0 and shadow_y > pos.y + 18.0:
		var alt := clampf((shadow_y - pos.y) / 260.0, 0.0, 1.0)
		var sh_r := lerpf(18.5, 7.0, alt) * s
		var sh_a := lerpf(0.28, 0.07, alt)
		c.draw_colored_polygon(_ellipse_pts(Vector2(pos.x, shadow_y + 1.0), sh_r, sh_r * 0.26, 12), Color(0, 0, 0, sh_a))

	# Aurelia Sky-Citadel Wind-Chime Blessing Halo!
	if float(f.sky_blessing_t) > 0.0:
		c.draw_arc(pos, 32.0 * s + sin(anim_t * 10.0) * 2.5, 0.0, TAU, 18, Color(1.0, 0.88, 0.36, 0.65), 2.8)

	# Overdrive / Super-Slop Turbo Aura!
	if float(f.turbo_aura_t) > 0.0:
		var ta_p := 34.0 * s + sin(anim_t * 22.0) * 3.5
		c.draw_circle(pos, ta_p, Color(1.0, 0.86, 0.22, 0.22))
		c.draw_arc(pos, ta_p, 0.0, TAU, 20, Color("ffe855"), 3.6)
		c.draw_arc(pos, ta_p * 0.78, anim_t * 8.0, anim_t * 8.0 + PI * 1.3, 14, Color("7ceeff"), 2.4)

	# Chrono Time-Freeze / Cryo Chill Frost Aura!
	if float(f.freeze_t) > 0.0:
		c.draw_circle(pos, 32.0 * s, Color(0.45, 0.92, 1.0, 0.32))
		c.draw_arc(pos, 31.0 * s, 0.0, TAU, 18, Color("98f6ff"), 3.2)
		c1 = c1.lerp(Color("7ceeff"), 0.55)
		c2 = c2.lerp(Color("d8fbff"), 0.55)

	# Giga-Slop Final Smash Colossal Blazing Aura!
	if float(f.giga_t) > 0.0:
		c.draw_circle(pos, 42.0 * s, Color(1.0, 0.42, 0.12, 0.24))
		c.draw_arc(pos, 38.0 * s + sin(anim_t * 18.0) * 4.0, 0.0, TAU, 24, Color("ff9238"), 4.2)

	# Spacie Fire-Fox Ignition Charge Flame-Orb + Directional Aim Arrow!
	if float(f.firefox_t) > 0.0:
		var fdir: Vector2 = f.firefox_dir
		c.draw_circle(pos, 38.0 * s + sin(anim_t * 32.0) * 6.0, Color(1.0, 0.42, 0.10, 0.42))
		c.draw_circle(pos, 24.0 * s, Color(1.0, 0.82, 0.28, 0.65))
		c.draw_line(pos, pos + fdir * 54.0 * s, Color("ffe866"), 5.0)
		c.draw_circle(pos + fdir * 54.0 * s, 7.0, Color.WHITE)

	# Rainbow Final Smash Aura!!
	if bool(f.final_ready):
		var rc := Color.from_hsv(fmod(anim_t * 1.8, 1.0), 0.9, 1.0)
		c.draw_circle(pos, 39.0 * s, Color(rc.r, rc.g, rc.b, 0.24))
		c.draw_arc(pos, 35.0 * s + sin(anim_t * 14.0) * 3.0, 0.0, TAU, 20, rc, 3.8)

	# Rage Embers above 100% damage!!
	if float(f.percent) >= 100.0:
		for ri in 3:
			var ph := fmod(anim_t * 2.2 + float(ri) * 0.33, 1.0)
			var ep := pos + Vector2(sin(anim_t * 5.0 + float(ri) * 2.1) * 16.0 * s, 10.0 * s - ph * 48.0 * s)
			c.draw_circle(ep, (4.4 - ph * 3.0) * s, Color(1.0, 0.35, 0.14, (1.0 - ph) * 0.74))

	# Starman rainbow glow!
	if float(f.star_t) > 0.0:
		c1 = Color.from_hsv(fmod(anim_t * 3.8, 1.0), 0.85, 1.0)
		c2 = Color.from_hsv(fmod(anim_t * 3.8 + 0.45, 1.0), 0.9, 1.0)
		c.draw_circle(pos, 35.0 * s, Color(c1.r, c1.g, c1.b, 0.28))

	# Counter Stance Shimmering Parry Glint!
	if float(f.counter_t) > 0.0:
		var ct_r := 32.0 * s + sin(anim_t * 32.0) * 3.0
		c.draw_circle(pos, ct_r, Color(0.45, 0.92, 1.0, 0.24))
		c.draw_arc(pos, ct_r, 0.0, TAU, 20, Color("7ceeff"), 3.2)
		var gp_c := pos + Vector2(facing * 12.0 * s, -12.0 * s)
		c.draw_line(gp_c + Vector2(-14.0, 0.0), gp_c + Vector2(14.0, 0.0), Color.WHITE, 2.6)
		c.draw_line(gp_c + Vector2(0.0, -14.0), gp_c + Vector2(0.0, 14.0), Color("ffe855"), 2.6)

	# Spin-Special Cyclone & Drill Motion Blur Ring!
	var spc_now: String = str(f.active_spc_id)
	var is_spin_move: bool = (str(f.state) == "attack" and (spc_now in ["spin_wheel", "tornado_kick", "whirl_fort", "screw_attack"] or (str(f.move_name) == "air_dair" and bool(f.hitbox_multihit))))
	if is_spin_move:
		var sp_col := Color("64e8ff") if bool(f.hitbox_elec) else c2.lightened(0.2)
		c.draw_circle(pos, 32.0 * s, Color(sp_col.r, sp_col.g, sp_col.b, 0.24))
		c.draw_arc(pos, 33.0 * s, anim_t * 24.0, anim_t * 24.0 + PI * 1.45, 16, sp_col, 4.2)
		c.draw_arc(pos, 24.0 * s, -anim_t * 28.0, -anim_t * 28.0 + PI * 1.25, 14, Color(1.0, 1.0, 1.0, 0.8), 2.8)

	# High-Voltage Electric Quirk / Aura Rage Visual Sparkle!
	if str(f.quirk) == "electric_body" and int(anim_t * 14.0 + float(f.slot)) % 3 == 0:
		var ea := anim_t * 9.0 + float(f.slot)
		var ep0 := pos + Vector2(cos(ea) * 18.0 * s, sin(ea) * 20.0 * s)
		var ep1 := ep0 + Vector2(cos(ea + 1.2) * 12.0 * s, sin(ea + 1.2) * 12.0 * s)
		c.draw_line(ep0, ep1, Color("ffe855"), 2.2)
	if str(f.quirk) == "aura_rage" and float(f.percent) >= 75.0:
		var ar_k := clampf((float(f.percent) - 75.0) / 80.0, 0.25, 1.0)
		c.draw_arc(pos, (28.0 + sin(anim_t * 20.0) * 3.0) * s, 0.0, TAU, 18, Color(1.0, 0.36, 0.16, 0.45 * ar_k), 3.0)

	# Golden Super-Armor aura
	if bool(f.armored):
		c.draw_circle(pos, 33.0 * s, Color(1.0, 0.85, 0.25, 0.28))
		c.draw_arc(pos, 32.0 * s, 0.0, TAU, 16, Color("ffe866"), 3.2)

	# Crisp Melee Ledge-Invulnerability & Respawn Invulnerability Countdown Halo!
	if str(f.state) == "ledge" and float(f.invuln) > 0.0:
		c.draw_circle(pos, 30.0 * s, Color(1.0, 0.96, 0.72, 0.24))
		c.draw_arc(pos, 29.0 * s, 0.0, TAU, 18, Color("fff088"), 3.2)
	elif float(f.respawn_t) > 0.0 or (float(f.invuln) > 0.45 and float(f.star_t) <= 0.0 and float(f.giga_t) <= 0.0):
		var inv_frac := clampf(float(f.invuln) / 1.8, 0.0, 1.0)
		var inv_r := 32.0 * s
		c.draw_arc(pos, inv_r, -PI * 0.5, -PI * 0.5 + TAU * inv_frac, 22, Color(1.0, 0.94, 0.45, 0.82), 3.4)
		if float(f.respawn_t) > 0.0:
			var plat_p := pos + Vector2(0.0, 26.0 * s)
			c.draw_colored_polygon(PackedVector2Array([
				plat_p + Vector2(-24.0 * s, 0.0), plat_p + Vector2(24.0 * s, 0.0),
				plat_p + Vector2(14.0 * s, 9.0 * s), plat_p + Vector2(-14.0 * s, 9.0 * s),
			]), Color("ffd43b"))
			c.draw_line(plat_p + Vector2(-24.0 * s, 0.0), plat_p + Vector2(24.0 * s, 0.0), Color.WHITE, 2.4)

	if float(f.invuln) > 0.0 and int(floorf(float(f.invuln) * 24.0)) % 2 == 0:
		c1 = c1.lightened(0.45)
		c2 = c2.lightened(0.45)
	if float(f.hit_flash) > 0.0:
		c1 = Color.WHITE
		c2 = Color("fff2a0")
	if float(f.charge_t) > 0.0:
		var cp := clampf(float(f.charge_t) / 0.85, 0.0, 1.0)
		c.draw_arc(pos, (28.0 + cp * 12.0) * s, 0.0, TAU, 18, Color(1.0, 0.90, 0.35, 0.45 + 0.35 * sin(anim_t * 28.0)), 3.2)
		if int(floorf(anim_t * 24.0)) % 2 == 0:
			c1 = c1.lerp(Color("ffe866"), 0.58)

	# Motion Afterimage Trails!
	var spd_now: float = (f.vel as Vector2).length()
	if (str(f.state) == "attack" and (str(f.move_name) == "side_b" or str(f.move_name) == "up_b" or str(f.move_name) == "falcon_punch")) \
			or (arch == "speedster" and str(f.state) == "run" and absf((f.vel as Vector2).x) > 420.0) \
			or (str(f.state) == "hitstun" and spd_now > 420.0) \
			or float(f.sky_blessing_t) > 0.0 \
			or float(f.omni_t) > 0.0 \
			or str(f.state) == "dodge":
		var tr_col := Color("ff6e24") if ((str(f.move_name) == "up_b" and arch == "spacie") or str(f.move_name) == "falcon_punch") else (Color("ffe088") if (str(f.state) == "hitstun" or float(f.sky_blessing_t) > 0.0) else c1)
		for gi in [1, 2, 3]:
			var gp := pos - (f.vel as Vector2) * (0.018 * float(gi))
			c.draw_circle(gp, (16.5 - float(gi) * 2.5) * s, Color(tr_col.r, tr_col.g, tr_col.b, 0.28 / float(gi)))

	# Expressive Nintendo Squash-and-Stretch + Multi-Phase Action Kinematics!
	var sx := 1.0
	var sy := 1.0
	var tilt := 0.0
	var st_s: String = str(f.state)
	var mname_s: String = str(f.move_name)
	if float(f.squat_t) > 0.0:
		sx = 1.28
		sy = 0.68
	elif float(f.land_squash_t) > 0.0:
		var lk := clampf(float(f.land_squash_t) / 0.14, 0.0, 1.0)
		sx = lerpf(1.0, 1.26, lk)
		sy = lerpf(1.0, 0.74, lk)
	elif st_s == "crouch" or float(f.charge_t) > 0.0:
		var ck := 1.0 + sin(anim_t * 32.0) * 0.06 if float(f.charge_t) > 0.0 else 1.0
		sx = 1.24 * ck
		sy = 0.74 / ck
		tilt = -0.18 * facing if float(f.charge_t) > 0.0 else 0.0
	elif float(f.skid_t) > 0.0:
		tilt = -0.26 * facing
		sx = 1.08
		sy = 0.92
	elif st_s == "idle":
		# Subtle lively breathing bob!
		var br := sin(anim_t * 3.8 + float(f.slot) * 1.3)
		sy = 1.0 + br * 0.028
		sx = 1.0 - br * 0.020
	elif st_s == "run":
		tilt = 0.20 * facing
		sy = 1.0 + sin(anim_t * 24.0) * 0.08
		sx = 1.0 - sin(anim_t * 24.0) * 0.05
	elif st_s == "hitstun":
		tilt = anim_t * 16.0 * (-facing)
		sx = 0.90
		sy = 1.14
	elif st_s == "ledge":
		tilt = -0.14 * facing
		sy = 1.08
		sx = 0.94
	elif st_s == "dodge":
		sx = 0.84
		sy = 0.84
	elif st_s == "attack" and mname_s != "":
		var m_t: float = float(f.move_t)
		var m_st: float = maxf(0.01, float(f.move_start))
		var m_en: float = maxf(m_st + 0.01, float(f.move_end))
		if m_t < m_st:
			tilt = -0.24 * facing
			sx = 0.90
			sy = 1.10
		elif m_t <= m_en:
			tilt = 0.30 * facing if str(f.move_dir) != "back" else -0.28 * facing
			sx = 1.18
			sy = 0.88
		else:
			tilt = 0.12 * facing
			sx = 1.04
			sy = 0.96
		if mname_s == "air_nair" or is_spin_move or (mname_s == "up_b" and arch in ["heavy", "zoner"]):
			tilt = anim_t * 24.0 * facing
	elif not bool(f.on_ground):
		if float(f.jump_spin_t) > 0.0:
			var jprog := 1.0 - clampf(float(f.jump_spin_t) / 0.34, 0.0, 1.0)
			tilt = jprog * TAU * facing
			sx = 0.92
			sy = 1.08
			c.draw_arc(pos, 26.0 * s, jprog * TAU, jprog * TAU + PI * 1.1, 14, Color(1.0, 1.0, 1.0, (1.0 - jprog) * 0.65), 3.0)
		else:
			var vy: float = (f.vel as Vector2).y
			if vy < -80.0:
				sx = 0.88
				sy = 1.18
			elif vy > 180.0:
				sx = 0.90
				sy = 1.14

	if float(f.respawn_t) > 0.0:
		var rp := pos + Vector2(0.0, 26.0 * s)
		c.draw_colored_polygon(PackedVector2Array([
			rp + Vector2(-24.0, 10.0), rp + Vector2(24.0, 10.0), rp + Vector2(10.0, 52.0), rp + Vector2(-10.0, 52.0),
		]), Color(1.0, 0.92, 0.55, 0.16))
		c.draw_colored_polygon(PackedVector2Array([
			rp + Vector2(-34.0, 0.0), rp + Vector2(34.0, 0.0), rp + Vector2(22.0, 11.0), rp + Vector2(-22.0, 11.0),
		]), Color("f4f6ff"))
		c.draw_line(rp + Vector2(-34.0, 0.0), rp + Vector2(34.0, 0.0), Color("ffe466"), 4.0)
		c.draw_line(rp + Vector2(-30.0, 4.0), rp + Vector2(30.0, 4.0), pcol, 2.4)

	# 3-Way Directional Taunt Pose, Sparkles & Outlined Comic Speech Bubble!
	if float(f.taunt_t) > 0.0:
		var tdir: String = str(f.taunt_dir)
		var t_font := UI.font()
		var tline: String = str(data.get("tagline", ""))
		if tdir == "up":
			sy *= 1.15 + sin(anim_t * 16.0) * 0.05
			sx *= 0.90
			for ti_u in 5:
				var up_h := fmod(anim_t * 56.0 + float(ti_u) * 18.0, 62.0) * s
				var ux := sin(anim_t * 9.0 + float(ti_u) * 1.4) * 26.0 * s
				c.draw_circle(pos + Vector2(ux, -10.0 * s - up_h), 4.0, Color("64f4ff") if ti_u % 2 == 0 else Color("ffe866"))
			tline = "★ " + str(data.get("final_name", "LET'S GO!!"))
		elif tdir == "down":
			sy *= 0.84 + absf(sin(anim_t * 14.0)) * 0.07
			sx *= 1.16
			tilt += sin(anim_t * 14.0) * 0.18
			for ti_d in 3:
				var na := anim_t * 5.0 + float(ti_d) * 2.1
				var np := pos + Vector2(cos(na) * 30.0 * s, -28.0 * s - absf(sin(na)) * 18.0 * s)
				c.draw_circle(np, 3.8, Color("ff8ce6"))
				c.draw_line(np + Vector2(3.0, 0.0), np + Vector2(3.0, -10.0), Color("ff8ce6"), 2.2)
			var quips := ["TOO SLOW!", "SHOW ME YOUR MOVES!", "CAN'T TOUCH THIS!", "GG EZ!", "WATCH THIS!"]
			tline = str(quips[absi(int(data.get("id", 0))) % quips.size()])
		else:
			tilt += sin(anim_t * 10.0) * 0.10
			for ti in 4:
				var ta := anim_t * 7.0 + float(ti) * PI * 0.5
				var tp_s := pos + Vector2(cos(ta) * 34.0 * s, sin(ta) * 24.0 * s - 8.0 * s)
				c.draw_circle(tp_s, 4.2, Color("ffe866"))
		if tline != "":
			var tw_b := clampf(t_font.get_string_size(tline, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22.0, 110.0, 280.0)
			var br_t := Rect2(pos.x - tw_b * 0.5, pos.y - 98.0 * s, tw_b, 26.0)
			UI.draw_rr(c, br_t.grow(2.5), ink, 11.0)
			UI.draw_rr(c, br_t, Color("eefcff") if tdir == "up" else (Color("fff0fa") if tdir == "down" else Color("fffdf2")), 9.0)
			c.draw_string(t_font, Vector2(br_t.position.x + 6.0, br_t.position.y + 18.0), tline, HORIZONTAL_ALIGNMENT_CENTER, br_t.size.x - 12.0, 13, Color("141828"))

	var body_off := Vector2(0.0, 4.0 * s * (1.0 - sy))
	var center := pos + body_off
	if st_s == "dodge":
		c1.a = 0.42
		c2.a = 0.42
		ink.a = 0.42

	# Multi-phase Attack Arm / Hand Kinematics (Wind-up -> Strike -> Follow-Through!)
	var arm_ang: float = -0.35
	var hand_off := Vector2(15.0 * facing * s, 3.0 * s)
	var is_attacking: bool = (st_s == "attack" or float(f.charge_t) > 0.0)
	var is_hurt: bool = (st_s == "hitstun" or st_s == "dizzy")
	var is_sleeping: bool = (st_s == "attack" and mname_s == "down_b_rest" and float(f.move_t) > 0.14)
	if float(f.charge_t) > 0.0:
		hand_off = Vector2(-12.0 * facing * s, -4.0 * s)
		arm_ang = -2.15
	elif st_s == "ledge":
		hand_off = Vector2(10.0 * facing * s, -22.0 * s)
		arm_ang = -1.35
	elif st_s == "attack":
		var prog := clampf(float(f.move_t) / maxf(0.08, float(f.move_dur)), 0.0, 1.0)
		var is_windup: bool = float(f.move_t) < float(f.move_start)
		var swing := -0.45 if is_windup else sin(prog * PI)
		match str(f.move_dir):
			"up":
				hand_off = Vector2(5.0 * facing * s, (-18.0 - 18.0 * swing) * s)
				arm_ang = -1.55 + (0.45 if is_windup else 0.0)
			"down":
				hand_off = Vector2(8.0 * facing * s, (16.0 + 17.0 * swing) * s)
				arm_ang = 1.25 - (0.5 if is_windup else 0.0)
			"back":
				hand_off = Vector2((-14.0 - 22.0 * swing) * facing * s, 2.0 * s)
				arm_ang = PI - 0.15
			_:
				hand_off = Vector2((14.0 + 25.0 * swing) * facing * s, 1.0 * s)
				arm_ang = -1.35 if is_windup else (-0.15 + (prog - 0.5) * 1.75)
	elif st_s == "grab":
		hand_off = Vector2(24.0 * facing * s, 2.0 * s)
	if float(f.hammer_t) > 0.0:
		var hsw := sin(anim_t * 28.0)
		arm_ang = -1.35 + hsw * 1.45
		hand_off = Vector2((14.0 + cos(anim_t * 28.0) * 10.0) * facing * s, (-6.0 + hsw * 14.0) * s)

	# Falcon-Slop Punch blazing phoenix flame fist!
	if st_s == "attack" and mname_s == "falcon_punch":
		var fp_p := center + hand_off
		c.draw_circle(fp_p, 24.0 * s + sin(anim_t * 36.0) * 4.0, Color(1.0, 0.42, 0.12, 0.55))
		c.draw_circle(fp_p, 13.0 * s, Color("ffe866"))

	var stride: float = sin(anim_t * 22.0) * 10.5 * s if st_s == "run" else 0.0
	var special: String = str(tr["special"])
	var is_charging: bool = float(f.charge_t) > 0.0
	var is_dizzy: bool = (st_s == "dizzy")
	var is_panic: bool = (st_s == "hitstun" and (float(f.percent) >= 85.0 or spd_now > 520.0))
	var natural_blink: bool = (not is_attacking and not is_hurt and not is_charging and fmod(anim_t + float(int(data.get("id", 0))) * 0.73, 3.6) < 0.11)
	var use_xform: bool = (cam_xf != Transform2D.IDENTITY)
	if special != "":
		# Apply full Nintendo squash-and-stretch, lean, double-jump somersault & hitstun tumble to ALL 42+ bespoke icons!
		if use_xform and (absf(tilt) > 0.01 or absf(sx - 1.0) > 0.01 or absf(sy - 1.0) > 0.01):
			var lxf := Transform2D(tilt, center) * Transform2D().scaled(Vector2(sx, sy)) * Transform2D(0.0, -center)
			c.draw_set_transform_matrix(cam_xf * lxf)
		_draw_bespoke_character(c, special, data, tr, center, s, facing, anim_t, stride, float(f.taunt_t) > 0.0, float(f.taunt_t) > 0.0, is_hurt, is_sleeping or natural_blink, c1, c2, ink, false)
		if weapon != "none" or is_attacking or st_s == "grab" or float(f.stored_charge) > 0.15:
			var hp_b := center + hand_off
			if weapon != "none":
				_draw_weapon(c, weapon, hp_b, facing, arm_ang, s, c2)
			if is_attacking or st_s == "grab":
				c.draw_circle(hp_b, 5.5 * s, ink)
				c.draw_circle(hp_b, 3.8 * s, Color("fff4e4"))
		if use_xform and (absf(tilt) > 0.01 or absf(sx - 1.0) > 0.01 or absf(sy - 1.0) > 0.01):
			c.draw_set_transform_matrix(cam_xf)
	else:
		# Apply full-body 360° somersault / spin-move / hitstun tumble rotation to humanoids too!
		var big_rot: bool = use_xform and (st_s == "hitstun" or float(f.jump_spin_t) > 0.0 or is_spin_move or mname_s == "air_nair")
		if big_rot:
			var lxf2 := Transform2D(tilt, center) * Transform2D(0.0, -center)
			c.draw_set_transform_matrix(cam_xf * lxf2)
		var expr_ov := "sleep" if is_sleeping else ("dizzy" if is_dizzy else ("panic" if is_panic else ("hurt" if is_hurt else ("charge" if is_charging else ("attack" if is_attacking else ("cheer" if float(f.taunt_t) > 0.0 else "idle"))))))
		_draw_cartoon_humanoid(c, data, tr, center, s, facing, anim_t, stride, float(f.taunt_t) > 0.0, float(f.taunt_t) > 0.0, is_attacking, is_hurt, is_sleeping or natural_blink, c1, c2, ink, sx, sy, 0.0 if big_rot else tilt, arm_ang, hand_off, st_s == "attack" or st_s == "grab" or st_s == "ledge" or is_charging or float(f.hammer_t) > 0.0, true, weapon, f_vel, expr_ov)
		if big_rot:
			c.draw_set_transform_matrix(cam_xf)

	# Translucent Faceted Cel-Shaded Ice Crystal Encasement when Frozen!
	if float(f.freeze_t) > 0.0:
		var ic_r := Rect2(center.x - 24.0 * s, center.y - 30.0 * s, 48.0 * s, 56.0 * s)
		c.draw_colored_polygon(PackedVector2Array([
			ic_r.position + Vector2(6.0 * s, 0.0), Vector2(ic_r.end.x - 4.0 * s, ic_r.position.y + 4.0 * s),
			ic_r.end + Vector2(2.0 * s, -4.0 * s), Vector2(ic_r.position.x - 2.0 * s, ic_r.end.y),
		]), Color(0.55, 0.94, 1.0, 0.38))
		c.draw_line(ic_r.position + Vector2(10.0 * s, 6.0 * s), ic_r.position + Vector2(28.0 * s, 26.0 * s), Color(1.0, 1.0, 1.0, 0.72), 2.8)
		c.draw_line(ic_r.position + Vector2(6.0 * s, 22.0 * s), ic_r.position + Vector2(22.0 * s, 42.0 * s), Color(1.0, 1.0, 1.0, 0.55), 2.0)

	# Held carry items above head (Crate, Bumper, Bob-Slop, Poison Mushroom!)
	if held in ["crate", "bumper", "bomb", "mushroom_mini"]:
		draw_item(c, {"kind": held, "pos": pos + Vector2(facing * 6.0 * s, -34.0 * s), "seed": 0.0, "hp": 12.0, "max_hp": 12.0}, anim_t)

	# Sleeping Zzz (Jiggly Rest)
	if is_sleeping:
		UI.draw_text(c, UI.font_title(), pos + Vector2(14.0 * facing * s, -32.0 * s - fmod(anim_t * 16.0, 12.0)), "Zzz", 15, Color("ff9ae8"), 5)

	# Stored Zoner Charge Glow!
	if float(f.stored_charge) > 0.15:
		var hp_c := center + hand_off
		var cr := lerpf(5.0, 14.0, clampf(float(f.stored_charge), 0.0, 1.0)) * s
		c.draw_circle(hp_c, cr * 1.35, Color(0.35, 0.92, 1.0, 0.35))
		c.draw_circle(hp_c, cr, Color("6cf2ff"))
		c.draw_circle(hp_c, cr * 0.5, Color.WHITE)

	if bool(f.hitbox_active):
		_draw_slash_crescent(c, pos, f.hitbox_off as Vector2, float(f.hitbox_rad), str(f.move_dir), facing, bool(f.hitbox_meteor), bool(f.hitbox_sweet), Color("64e8ff") if bool(f.hitbox_elec) else pcol, bool(f.hitbox_elec))

	if float(f.judge_t) > 0.0 and int(f.judge_num) > 0:
		var jn: int = int(f.judge_num)
		var jr := Rect2(pos.x - 20.0, pos.y - 102.0 * s, 40.0, 36.0)
		var jcol := Color("ff3248") if jn == 9 else (Color("64e8ff") if jn in [6, 8] else Color("ffe855"))
		UI.draw_rr(c, jr.grow(3.0), ink, 8.0)
		UI.draw_rr(c, jr, Color("141828"), 6.0)
		UI.draw_text(c, UI.font_title(), Vector2(jr.position.x, jr.position.y + 27.0), str(jn), 26, jcol, 5, HORIZONTAL_ALIGNMENT_CENTER, jr.size.x)

	if show_boxes:
		c.draw_arc(f.pos as Vector2, 20.0 * s, 0.0, TAU, 18, Color("38ff68"), 2.0)
		if bool(f.hitbox_active):
			c.draw_arc((f.pos as Vector2) + (f.hitbox_off as Vector2), float(f.hitbox_rad), 0.0, TAU, 18, Color("ff3238"), 2.4)

	if float(f.reflect_t) > 0.0:
		var hex := _ellipse_pts(pos, 30.0 * s, 30.0 * s, 6)
		c.draw_colored_polygon(hex, Color(0.28, 0.86, 1.0, 0.34))
		c.draw_polyline(_ellipse_pts(pos, 30.0 * s, 30.0 * s, 6, true), Color("72f2ff"), 3.4)

	if st_s == "shield" and float(f.shield_hp) > 0.0:
		var sr := lerpf(13.0, 34.0, clampf(float(f.shield_hp) / 100.0, 0.0, 1.0)) * s
		var is_ps := float(f.shield_age) < 0.095
		var is_low := float(f.shield_hp) < 28.0
		var s_base := Color("ff3b38") if (is_low and int(anim_t * 14.0) % 2 == 0) else pcol
		var sc := Color(1.0, 1.0, 1.0, 0.52) if is_ps else Color(s_base.r, s_base.g, s_base.b, 0.34)
		c.draw_circle(pos, sr, sc)
		c.draw_arc(pos, sr, 0.0, TAU, 24, Color.WHITE if is_ps else Color(s_base.r, s_base.g, s_base.b, 0.94), 3.6 if is_ps else 3.0)
		c.draw_arc(pos + Vector2(-sr * 0.25, -sr * 0.25), sr * 0.35, -2.5, -0.7, 10, Color(1, 1, 1, 0.72), 2.4)

	if st_s == "dizzy":
		for i in 3:
			var a: float = anim_t * 5.2 + float(i) * TAU / 3.0
			var sp := center + Vector2(cos(a) * 16.0 * s, -27.0 * s + sin(a) * 4.5 * s)
			c.draw_circle(sp, 4.0 * s, Color("ffe844"))

	# Sleek Outlined Smash Player Tag Pointer + Held Ray Gun Ammo Badge!
	if draw_tag:
		draw_fighter_tag(c, f, team_mode, base_p)


## Separate batched pass for P1..C8 tags so fighters draw 100% vector geometry with zero mid-loop font pipeline flushes!
static func draw_fighter_tag(c: CanvasItem, f: RefCounted, team_mode: bool, render_pos: Vector2 = Vector2(INF, INF)) -> void:
	if str(f.state) == "ko":
		return
	if float(f.warp_star_t) > 0.0 and str(f.warp_star_phase) == "aim":
		return
	var pos: Vector2 = (f.pos as Vector2) if render_pos.x > 1e8 else render_pos
	var s: float = f.eff_scale() if f.has_method("eff_scale") else float(f.scale_vis)
	var pcol := slot_color(int(f.slot), team_mode, int(f.team))
	var tag_p := pos + Vector2(0.0, -45.0 * s)
	var tri := PackedVector2Array([
		tag_p + Vector2(-8.0, -7.0), tag_p + Vector2(8.0, -7.0), tag_p + Vector2(0.0, 2.0),
	])
	c.draw_colored_polygon(tri, pcol)
	c.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), INK_BASE, 1.8)
	var lbl := ("P%d" % (int(f.slot) + 1)) if not bool(f.is_cpu) else ("C%d" % (int(f.slot) + 1))
	if str(f.held_item) == "ray_gun":
		lbl += " [%d]" % int(f.ray_ammo)
	var st_glyph := ""
	if float(f.freeze_t) > 0.0:
		st_glyph = " ❄"
	elif float(f.turbo_aura_t) > 0.0:
		st_glyph = " ⚡"
	elif bool(f.final_ready):
		st_glyph = " ★"
	UI.draw_text(c, UI.font_title(), tag_p + Vector2(-34.0, -10.0), lbl + st_glyph, 13, Color("98f6ff") if st_glyph == " ❄" else (Color("ffe855") if st_glyph != "" else pcol.lightened(0.32)), 5, HORIZONTAL_ALIGNMENT_CENTER, 68.0)


static func draw_crown_at(c: CanvasItem, center: Vector2, s: float = 1.0) -> void:
	var pts := PackedVector2Array([
		center + Vector2(-15.0 * s, 7.0 * s),
		center + Vector2(-18.0 * s, -8.0 * s),
		center + Vector2(-7.5 * s, -1.0 * s),
		center + Vector2(0.0, -13.0 * s),
		center + Vector2(7.5 * s, -1.0 * s),
		center + Vector2(18.0 * s, -8.0 * s),
		center + Vector2(15.0 * s, 7.0 * s),
	])
	c.draw_circle(center + Vector2(0.0, -2.0 * s), 20.0 * s, Color(1.0, 0.88, 0.30, 0.24))
	c.draw_colored_polygon(pts, Color("ffd83b"))
	c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], pts[0]]), INK_BASE, 2.2 * s)
	c.draw_circle(center + Vector2(0.0, 1.0 * s), 3.0 * s, Color("ff3252"))
	c.draw_circle(center + Vector2(-9.0 * s, 2.0 * s), 2.2 * s, Color("4cf2ff"))
	c.draw_circle(center + Vector2(9.0 * s, 2.0 * s), 2.2 * s, Color("4cf2ff"))


# ==============================================================================
# CEL-SHADED CARTOON HUMANOID ENGINE (ARTICULATED ARMS, BOOTS, OUTFITS, HAIR!)
# ==============================================================================

static func _draw_cartoon_humanoid(
		c: CanvasItem, fighter: Dictionary, tr: Dictionary, center: Vector2, s: float,
		facing: float, anim_t: float, stride: float, is_wave: bool, is_cheer: bool,
		is_attack: bool, is_hurt: bool, is_sleep: bool, c1: Color, c2: Color, ink: Color,
		sx: float, sy: float, tilt: float, arm_ang: float, hand_override: Vector2,
		use_hand_override: bool, battle_mode: bool, weapon: String, vel_opt: Vector2 = Vector2.ZERO, expr_opt: String = "") -> void:

	var f: float = 1.0 if facing >= 0.0 else -1.0
	var shape: String = str(fighter.get("shape", "std"))
	var hat: String = str(fighter.get("hat", "none"))
	var arch: String = str(fighter.get("arch", "plumber"))
	var outfit: String = str(tr["outfit"])
	var is_animal: bool = bool(tr["is_animal"])
	var is_mech: bool = bool(tr["is_mech"])
	var skin: Color = tr["skin"]
	if is_animal or is_mech:
		skin = c1
	skin.a = c1.a
	# Velocity-driven secondary physics lag for flowing capes, tails, and long hair!
	var lag := Vector2(clampf(-vel_opt.x * 0.022, -12.0, 12.0), clampf(-vel_opt.y * 0.018, -10.0, 8.0)) * s

	# ---- BACK LAYER: TAILS, WINGS, CAPES ----
	if hat in ["ears_fox", "ears_cat", "ears_dog"] or is_animal:
		var wag := sin(anim_t * 10.0) * 5.0 * s
		var tb := center + Vector2(-10.0 * f * s, 9.0 * s)
		var tt := tb + Vector2(-13.0 * f * s, -5.0 * s + wag) + lag * 0.55
		c.draw_line(tb, tt, ink, 6.8 * s)
		c.draw_line(tb, tt, c1, 4.0 * s)
		c.draw_circle(tt, 3.6 * s, c2)
	if bool(tr["wings"]):
		var flap := sin(anim_t * 11.0) * 5.5 * s
		var w_col := Color(0.95, 0.96, 1.0, c1.a) if hat == "halo" else c2
		var wp := PackedVector2Array([
			center + Vector2(-4.0 * f * s, -4.0 * s),
			center + Vector2(-24.0 * f * s, -14.0 * s + flap) + lag * 0.35,
			center + Vector2(-20.0 * f * s, 4.0 * s + flap * 0.5) + lag * 0.45,
		])
		c.draw_colored_polygon(wp, w_col)
		c.draw_polyline(wp, ink, 1.8 * s)
	if bool(tr["cape"]):
		var flt := sin(anim_t * 9.0) * 4.5 * s
		var cape_pts := PackedVector2Array([
			center + Vector2(-3.0 * f * s, -5.0 * s),
			center + Vector2(-22.0 * f * s, 16.0 * s + flt) + lag,
			center + Vector2(-6.0 * f * s, 19.0 * s - flt * 0.4) + lag * 0.75,
		])
		c.draw_colored_polygon(cape_pts, c2.darkened(0.14))
		c.draw_polyline(cape_pts, ink, 1.8 * s)

	# ---- BACK ARM ----
	var back_sh := center + Vector2(-7.0 * f * s, -1.5 * s * sy)
	var back_wave := -12.0 * s + sin(anim_t * 14.0) * 5.0 * s if is_cheer else 6.0 * s
	var back_hand := back_sh + Vector2((-7.5 * f - stride * 0.35 / maxf(0.1, s)) * s, back_wave)
	c.draw_line(back_sh, back_hand, ink, 6.8 * s)
	c.draw_line(back_sh, back_hand, c1.darkened(0.18), 4.0 * s)
	var glove_col := Color(0.97, 0.96, 0.94, c1.a) if not is_animal else skin.lightened(0.15)
	c.draw_circle(back_hand, 4.4 * s, ink)
	c.draw_circle(back_hand, 2.9 * s, glove_col)

	# ---- ARTICULATED 2-SEGMENT LEGS (BENT KNEES!) & CARTOON BOOTS ----
	var leg_y0 := 10.0 * s * sy
	var foot_y := 21.0 * s * sy
	var l_hip := center + Vector2(-5.2 * s * sx, leg_y0)
	var r_hip := center + Vector2(5.2 * s * sx, leg_y0)
	var l_lift := -absf(stride) * 0.32 if stride * f > 0.0 else 0.0
	var r_lift := -absf(stride) * 0.32 if stride * f < 0.0 else 0.0
	var l_foot := center + Vector2(-5.5 * s + stride, foot_y + l_lift)
	var r_foot := center + Vector2(5.5 * s - stride, foot_y + r_lift)
	var l_knee := l_hip.lerp(l_foot, 0.52) + Vector2(2.8 * f * s + stride * 0.25, -1.6 * s)
	var r_knee := r_hip.lerp(r_foot, 0.52) + Vector2(2.8 * f * s - stride * 0.25, -1.6 * s)
	var pants_col := c2.darkened(0.22)
	if shape != "float":
		c.draw_polyline(PackedVector2Array([l_hip, l_knee, l_foot]), ink, 7.2 * s, true)
		c.draw_polyline(PackedVector2Array([l_hip, l_knee, l_foot]), pants_col, 4.4 * s, true)
		c.draw_polyline(PackedVector2Array([r_hip, r_knee, r_foot]), ink, 7.2 * s, true)
		c.draw_polyline(PackedVector2Array([r_hip, r_knee, r_foot]), pants_col, 4.4 * s, true)
		var boot_col := Color("6e3b1c", c1.a) if outfit in ["tunic", "overalls"] else c2
		for fp in [l_foot, r_foot]:
			var bv: Vector2 = fp
			_draw_cel_ellipse(c, bv + Vector2(2.2 * f * s, 0.5 * s), 6.2 * s, 3.8 * s, boot_col, ink, 1.8 * s, 10)
			c.draw_line(bv + Vector2(-3.2 * s, 3.4 * s), bv + Vector2(6.5 * f * s, 3.4 * s), Color(0.95, 0.96, 1.0, c1.a), 1.6 * s)

	# ---- TAILORED TORSO & OUTFIT DETAILS ----
	var tw: float = (13.8 if shape == "wide" else (10.0 if shape == "tall" else 11.2)) * s * sx
	var th: float = (11.5 if shape != "tall" else 14.0) * s * sy
	var torso_p := center + Vector2(0.0, 4.5 * s * sy)

	if outfit == "dress":
		var dr_pts := PackedVector2Array([
			torso_p + Vector2(-tw * 0.72, -th * 0.9),
			torso_p + Vector2(tw * 0.72, -th * 0.9),
			torso_p + Vector2(tw * 1.38, th * 1.1),
			torso_p + Vector2(-tw * 1.38, th * 1.1),
		])
		c.draw_colored_polygon(dr_pts, c1)
		c.draw_polyline(PackedVector2Array([dr_pts[0], dr_pts[1], dr_pts[2], dr_pts[3], dr_pts[0]]), ink, 2.2 * s)
		c.draw_line(torso_p + Vector2(-tw * 0.85, -th * 0.1), torso_p + Vector2(tw * 0.85, -th * 0.1), c2, 3.2 * s)
		c.draw_circle(torso_p + Vector2(2.0 * f * s, -th * 0.1), 2.8 * s, Color("ffe866", c1.a))
	else:
		_draw_cel_ellipse(c, torso_p, tw, th, c1, ink, 2.2 * s, 14)
		if outfit == "suit_tie":
			# Crisp white V-shirt & tie!
			c.draw_colored_polygon(PackedVector2Array([
				torso_p + Vector2(-3.8 * s, -th * 0.82),
				torso_p + Vector2(5.2 * f * s, -th * 0.82),
				torso_p + Vector2(1.5 * f * s, th * 0.3),
			]), Color(0.97, 0.97, 0.99, c1.a))
			c.draw_line(torso_p + Vector2(1.5 * f * s, -th * 0.72), torso_p + Vector2(1.5 * f * s, th * 0.35), c2, 2.8 * s)
		elif outfit == "gi_belt":
			# Martial arts V-collar + sash belt!
			c.draw_line(torso_p + Vector2(-4.0 * s, -th * 0.7), torso_p + Vector2(2.0 * f * s, 0.0), c2, 2.4 * s)
			c.draw_line(torso_p + Vector2(5.5 * f * s, -th * 0.7), torso_p + Vector2(2.0 * f * s, 0.0), c2, 2.4 * s)
			c.draw_rect(Rect2(torso_p.x - tw * 0.88, torso_p.y + th * 0.18, tw * 1.76, 3.6 * s), c2, true)
		elif outfit == "armor":
			# Chest emblem + armored shoulder pauldrons!
			c.draw_rect(Rect2(torso_p.x - tw * 0.6, torso_p.y - th * 0.45, tw * 1.2, th * 0.65), c2.darkened(0.08), true)
			c.draw_circle(torso_p + Vector2(2.5 * f * s, -th * 0.12), 3.4 * s, Color("6cf2ff", c1.a))
			c.draw_circle(center + Vector2(-tw * 0.82, -2.5 * s), 4.6 * s, c2)
			c.draw_circle(center + Vector2(tw * 0.82, -2.5 * s), 4.6 * s, c2)
		elif outfit == "jacket":
			# Zippered jacket stripe + collar!
			c.draw_line(torso_p + Vector2(2.0 * f * s, -th * 0.85), torso_p + Vector2(2.0 * f * s, th * 0.85), c2, 3.2 * s)
			c.draw_rect(Rect2(torso_p.x - tw * 0.85, torso_p.y + th * 0.3, tw * 1.7, 3.2 * s), ink, true)
		else:
			# Hero belt + gold buckle!
			c.draw_rect(Rect2(torso_p.x - tw * 0.9, torso_p.y + th * 0.22, tw * 1.8, 3.6 * s), Color("3c2618", c1.a), true)
			c.draw_rect(Rect2(torso_p.x + 1.0 * f * s - 2.6 * s, torso_p.y + th * 0.16, 5.2 * s, 4.8 * s), Color("ffd43b", c1.a), true)

	# ---- EXPRESSIVE HEAD, HAIR, FACE, & HAT ----
	var head_y: float = (-13.5 if shape != "tall" else -16.5) * s * sy
	var head_p := center + Vector2(sin(tilt) * 10.0 * s, head_y)
	var expr := expr_opt if expr_opt != "" else ("sleep" if is_sleep else ("hurt" if is_hurt else ("attack" if is_attack else ("cheer" if is_cheer else "idle"))))
	_draw_humanoid_head(c, head_p, f, s * 0.95, shape, hat, tr, c1, c2, skin, ink, expr, anim_t, is_sleep)

	# ---- FRONT ARM, GLOVE, & WEAPON ----
	var front_sh := center + Vector2(5.5 * f * s, -1.0 * s * sy)
	var hand_p: Vector2
	var w_ang: float = arm_ang
	if use_hand_override:
		hand_p = center + hand_override
	elif is_wave or is_cheer:
		var wv := sin(anim_t * 14.0) * 6.5 * s
		hand_p = front_sh + Vector2(9.5 * f * s, -12.5 * s + wv)
		w_ang = -1.25 + sin(anim_t * 14.0) * 0.35
	else:
		hand_p = front_sh + Vector2((8.5 * f + stride * 0.35 / maxf(0.1, s)) * s, 6.2 * s)
		w_ang = -0.35

	var front_elb := front_sh.lerp(hand_p, 0.48) + Vector2(-2.2 * f * s, 3.4 * s)
	c.draw_polyline(PackedVector2Array([front_sh, front_elb, hand_p]), ink, 7.0 * s, true)
	c.draw_polyline(PackedVector2Array([front_sh, front_elb, hand_p]), c1.lightened(0.08), 4.2 * s, true)
	if weapon != "none":
		_draw_weapon(c, weapon, hand_p, f, w_ang, s * (0.95 if battle_mode else 0.82), c2)
	c.draw_circle(hand_p, 4.8 * s, ink)
	c.draw_circle(hand_p, 3.2 * s, glove_col)


static func _draw_humanoid_head(
		c: CanvasItem, head: Vector2, f: float, s: float, shape: String, hat: String,
		tr: Dictionary, c1: Color, c2: Color, skin: Color, ink: Color, expr: String,
		anim_t: float, blink: bool) -> void:

	var rx: float = (13.2 if shape == "wide" else 11.4) * s
	var ry: float = (11.8 if shape == "tall" else 11.2) * s
	var hair: String = str(tr["hair"])
	var hair_col: Color = tr["hair_col"]
	hair_col.a = c1.a

	# Flowing hair behind head
	if hair == "long_flowing":
		var h_back := PackedVector2Array([
			head + Vector2(-12.5 * f * s, -6.0 * s),
			head + Vector2(-17.0 * f * s, 12.0 * s),
			head + Vector2(-4.0 * f * s, 14.0 * s),
			head + Vector2(8.0 * f * s, -4.0 * s),
		])
		c.draw_colored_polygon(h_back, hair_col.darkened(0.12))
		c.draw_polyline(h_back, ink, 1.8 * s)

	# Side Ear (on non-mech humanoids)
	if not bool(tr["is_mech"]) and not bool(tr["is_animal"]):
		c.draw_circle(head + Vector2(-9.5 * f * s, 1.5 * s), 3.4 * s, ink)
		c.draw_circle(head + Vector2(-9.5 * f * s, 1.5 * s), 2.1 * s, skin.darkened(0.08))

	# Cel-shaded Head Base
	_draw_cel_ellipse(c, head, rx, ry, skin, ink, 2.2 * s, 16)

	# Animal Muzzle / Snout patch
	if bool(tr["is_animal"]):
		c.draw_colored_polygon(_ellipse_pts(head + Vector2(4.5 * f * s, 3.8 * s), 6.2 * s, 4.2 * s, 10), Color(0.98, 0.91, 0.80, c1.a))
		c.draw_circle(head + Vector2(7.8 * f * s, 1.8 * s), 2.1 * s, ink)

	# Rosy Cheeks
	if bool(tr["blush"]):
		c.draw_circle(head + Vector2(-1.5 * f * s, 3.5 * s), 2.3 * s, Color(1.0, 0.42, 0.56, 0.55 * c1.a))
		c.draw_circle(head + Vector2(8.5 * f * s, 3.5 * s), 2.3 * s, Color(1.0, 0.42, 0.56, 0.55 * c1.a))

	# Beard / Mustache
	if bool(tr["beard"]):
		var bd := PackedVector2Array([
			head + Vector2(-6.5 * f * s, 4.5 * s),
			head + Vector2(9.5 * f * s, 4.5 * s),
			head + Vector2(5.5 * f * s, 15.0 * s),
			head + Vector2(-2.0 * f * s, 14.0 * s),
		])
		c.draw_colored_polygon(bd, hair_col)
		c.draw_polyline(bd, ink, 1.6 * s)
	var m_kind: int = int(tr["mustache"])
	if m_kind == 1:
		c.draw_colored_polygon(_ellipse_pts(head + Vector2(4.8 * f * s, 4.6 * s), 6.5 * s, 2.4 * s, 10), hair_col)
	elif m_kind == 3:
		# Big Dr. Omelette walrus mustache!
		var wm := PackedVector2Array([
			head + Vector2(-7.0 * f * s, 5.5 * s), head + Vector2(4.5 * f * s, 2.5 * s),
			head + Vector2(16.0 * f * s, 6.2 * s), head + Vector2(11.0 * f * s, 9.0 * s), head + Vector2(-4.0 * f * s, 8.2 * s),
		])
		c.draw_colored_polygon(wm, Color("b8541c", c1.a))
		c.draw_polyline(wm, ink, 1.5 * s)

	# Expressive Eyes + Eyebrows + Mouth
	_draw_face_expression(c, head, f, s, str(tr["eye_style"]), expr, blink, ink, c2, anim_t, hat)

	# Hair Top (when not fully covered by a solid helmet/cap/wizard hat)
	if not bool(tr["is_mech"]) and not bool(tr["is_animal"]) and not (hat in ["helmet", "vader", "wizard", "afro", "hood"]):
		if hair == "spiky_anime":
			for ang_v in [-2.3, -1.85, -1.4, -0.95]:
				var a: float = float(ang_v) if f > 0.0 else (-PI - float(ang_v))
				var dv := Vector2(cos(a), sin(a))
				var pv := Vector2(-dv.y, dv.x)
				var hb := head + Vector2(-1.0 * f * s, -7.5 * s)
				c.draw_colored_polygon(PackedVector2Array([hb + pv * 4.2 * s, hb + dv * 15.0 * s, hb - pv * 4.2 * s]), ink)
				c.draw_colored_polygon(PackedVector2Array([hb + pv * 2.8 * s, hb + dv * 12.6 * s, hb - pv * 2.8 * s]), hair_col)
		elif hair == "short" or hair == "long_flowing":
			var bang := PackedVector2Array([
				head + Vector2(-11.5 * f * s, -2.0 * s),
				head + Vector2(-9.5 * f * s, -11.0 * s),
				head + Vector2(2.0 * f * s, -12.8 * s),
				head + Vector2(10.5 * f * s, -6.5 * s),
				head + Vector2(4.0 * f * s, -4.5 * s),
				head + Vector2(-3.5 * f * s, -6.0 * s),
			])
			c.draw_colored_polygon(bang, hair_col)
			c.draw_polyline(bang, ink, 1.7 * s)
		elif hair == "bald_shine":
			c.draw_circle(head + Vector2(-3.5 * f * s, -6.2 * s), 2.8 * s, Color(1, 1, 1, 0.72 * c1.a))

	# Headgear / Hat on top!
	_draw_hat(c, hat, head, f, s, c1, c2, ink)


static func _draw_face_expression(c: CanvasItem, head: Vector2, f: float, s: float, eye_style: String, expr: String, blink: bool, ink: Color, accent: Color, _anim_t: float, hat: String) -> void:
	var eb := head + Vector2(3.6 * f * s, -1.2 * s)
	if hat == "vader":
		return
	if eye_style == "cool_visor":
		var vr := Rect2(eb + Vector2(-6.5 * s, -3.2 * s), Vector2(13.5 * s, 6.2 * s))
		c.draw_rect(vr.grow(1.6 * s), ink, true)
		c.draw_rect(vr, Color("4cf2ff", ink.a), true)
		c.draw_line(vr.position + Vector2(2.0 * s, 1.8 * s), vr.position + Vector2(9.0 * s, 1.8 * s), Color(1, 1, 1, 0.9 * ink.a), 1.6 * s)
		return
	if eye_style == "sunglasses":
		for ex in [-3.4 * s, 3.8 * s]:
			var gr := Rect2(eb + Vector2(float(ex) - 3.4 * s, -2.5 * s), Vector2(6.8 * s, 4.6 * s))
			c.draw_rect(gr, ink, true)
			c.draw_line(gr.position + Vector2(1.0 * s, 1.2 * s), gr.position + Vector2(4.5 * s, 1.2 * s), Color(1, 1, 1, 0.55 * ink.a), 1.2 * s)
		c.draw_line(eb + Vector2(-6.5 * s, -1.2 * s), eb + Vector2(7.0 * s, -1.2 * s), ink, 1.6 * s)
		return
	if eye_style == "glow_slit":
		for ex in [-3.0 * s, 3.8 * s]:
			var ep := eb + Vector2(float(ex), 0.0)
			c.draw_colored_polygon(PackedVector2Array([
				ep + Vector2(-2.8 * s, -1.8 * s), ep + Vector2(2.8 * s, -0.4 * s), ep + Vector2(-1.0 * s, 2.0 * s),
			]), Color("ffe855", ink.a) if accent.v < 0.4 else accent.lightened(0.35))
		return

	if expr == "dizzy":
		for ex in [-3.4 * s, 4.0 * s]:
			var ep := eb + Vector2(float(ex), 0.0)
			c.draw_arc(ep, 3.0 * s, _anim_t * 7.0, _anim_t * 7.0 + PI * 1.5, 10, ink, 1.8 * s)
			c.draw_circle(ep, 1.2 * s, ink)
		c.draw_arc(head + Vector2(3.8 * f * s, 5.2 * s), 2.4 * s, PI + 0.3, TAU - 0.3, 8, ink, 1.6 * s)
		return

	if expr == "panic":
		for ex in [-3.4 * s, 4.0 * s]:
			var ep := eb + Vector2(float(ex), 0.0)
			c.draw_circle(ep, 3.6 * s, Color(1, 1, 1, ink.a))
			c.draw_arc(ep, 3.6 * s, 0.0, TAU, 10, ink, 1.6 * s)
			c.draw_circle(ep, 1.2 * s, ink)
		c.draw_colored_polygon(_ellipse_pts(head + Vector2(3.8 * f * s, 5.2 * s), 3.4 * s, 3.8 * s, 8), Color("961e2e", ink.a))
		return

	if expr == "hurt":
		for ex in [-3.8 * s, 4.0 * s]:
			var ep := eb + Vector2(float(ex), 0.0)
			c.draw_line(ep + Vector2(-2.4, -2.4) * s, ep + Vector2(2.4, 2.4) * s, ink, 2.0 * s)
			c.draw_line(ep + Vector2(-2.4, 2.4) * s, ep + Vector2(2.4, -2.4) * s, ink, 2.0 * s)
		c.draw_circle(head + Vector2(3.8 * f * s, 5.2 * s), 2.7 * s, ink)
		return

	if blink or expr == "sleep":
		for ex in [-3.2 * s, 3.8 * s]:
			var ep := eb + Vector2(float(ex), 0.5 * s)
			c.draw_line(ep + Vector2(-2.4 * s, 0.0), ep + Vector2(2.4 * s, 0.0), ink, 2.0 * s)
	else:
		var is_anime: bool = (eye_style == "anime_sparkle")
		for ex in [-3.0 * s, 3.8 * s]:
			var ep := eb + Vector2(float(ex), 0.0)
			var er_y: float = (2.3 * s if expr == "charge" else (3.8 * s if is_anime else 3.1 * s))
			var er_x: float = 2.8 * s if is_anime else 2.7 * s
			c.draw_colored_polygon(_ellipse_pts(ep, er_x, er_y, 10), Color(1, 1, 1, ink.a))
			var iris_col := Color("2b78e8", ink.a) if is_anime else ink
			c.draw_circle(ep + Vector2(0.8 * f * s, 0.2 * s), 1.8 * s, iris_col)
			if is_anime:
				c.draw_circle(ep + Vector2(0.8 * f * s, 0.4 * s), 1.0 * s, ink)
			c.draw_circle(ep + Vector2(0.1 * f * s, -1.1 * s), 0.85 * s, Color(1, 1, 1, ink.a))
		# Dynamic Eyebrows!
		if expr == "attack" or expr == "charge":
			c.draw_line(eb + Vector2(-5.8 * s, -4.6 * s), eb + Vector2(6.8 * s, -1.8 * s), ink, 2.2 * s)
		elif expr == "cheer":
			c.draw_arc(eb + Vector2(-3.0 * s, -3.5 * s), 2.5 * s, PI + 0.4, TAU - 0.4, 6, ink, 1.5 * s)
			c.draw_arc(eb + Vector2(3.8 * s, -3.5 * s), 2.5 * s, PI + 0.4, TAU - 0.4, 6, ink, 1.5 * s)

	# Expressive Mouth
	if hat != "beak":
		var mp := head + Vector2(4.0 * f * s, 4.6 * s)
		if expr == "charge":
			# Fierce gritted Smash-charge teeth!
			c.draw_rect(Rect2(mp.x - 3.6 * s, mp.y - 1.6 * s, 7.2 * s, 3.2 * s), Color(1, 1, 1, ink.a), true)
			c.draw_rect(Rect2(mp.x - 3.6 * s, mp.y - 1.6 * s, 7.2 * s, 3.2 * s), ink, false, 1.4 * s)
		elif expr == "attack":
			c.draw_colored_polygon(_ellipse_pts(mp, 3.4 * s, 2.3 * s, 8), Color("8a1e2e", ink.a))
		elif expr == "cheer":
			c.draw_colored_polygon(_ellipse_pts(mp, 3.6 * s, 2.6 * s, 8), Color("c82c42", ink.a))
			c.draw_line(mp + Vector2(-3.2 * s, -1.2 * s), mp + Vector2(3.2 * s, -1.2 * s), Color(1, 1, 1, ink.a), 1.4 * s)
		else:
			c.draw_arc(mp + Vector2(0.0, -0.6 * s), 3.0 * s, 0.25, 2.5, 8, ink, 1.5 * s)


# ==============================================================================
# 42+ BESPOKE HANDCRAFTED ICONIC & COMEDY SILHOUETTES!!
# ==============================================================================

static func _draw_bespoke_character(
		c: CanvasItem, sp: String, fighter: Dictionary, tr: Dictionary, center: Vector2,
		s: float, facing: float, anim_t: float, stride: float, is_wave: bool, is_cheer: bool,
		is_hurt: bool, blink: bool, c1: Color, c2: Color, ink: Color, portrait_only: bool) -> void:

	var f: float = 1.0 if facing >= 0.0 else -1.0
	var nm_low: String = str(fighter.get("name", "")).to_lower()
	var a_col: float = c1.a
	var hat: String = str(fighter.get("hat", "none"))
	var wv_y: float = -12.0 * s + sin(anim_t * 14.0) * 5.0 * s if (is_wave or is_cheer) else 4.0 * s

	match sp:
		"plumber":
			# Iconic Overall-Wearing Mustachioed Jump Bro (Plumbero / Greenigio / Wario / Waluigoid!)
			var is_tall := nm_low.contains("green") or nm_low.contains("waluig")
			var is_wide := nm_low.contains("wario")
			var ty_off: float = -3.0 * s if is_tall else 0.0
			var tw := (14.5 if is_wide else 11.2) * s
			if not portrait_only:
				# Boots
				for sx in [-1.0, 1.0]:
					var fp := center + Vector2((float(sx) * 5.8 + (stride if sx < 0 else -stride)) * s, 20.5 * s)
					_draw_cel_ellipse(c, fp + Vector2(2.0 * f * s, 0.0), 6.2 * s, 3.8 * s, Color("6a361a", a_col), ink, 1.8 * s, 10)
				# Torso shirt + Denim Overalls + Twin Gold Buttons!
				var tp := center + Vector2(0.0, 5.5 * s)
				_draw_cel_ellipse(c, tp, tw, 11.5 * s, c1, ink, 2.2 * s, 14)
				c.draw_colored_polygon(_ellipse_pts(tp + Vector2(0.0, 4.2 * s), tw * 0.92, 7.6 * s, 12), c2)
				c.draw_line(tp + Vector2(-4.5 * s, -7.0 * s), tp + Vector2(-4.5 * s, 2.0 * s), c2, 3.4 * s)
				c.draw_line(tp + Vector2(4.5 * s, -7.0 * s), tp + Vector2(4.5 * s, 2.0 * s), c2, 3.4 * s)
				c.draw_circle(tp + Vector2(-4.2 * s, 1.2 * s), 2.1 * s, Color("ffd43b", a_col))
				c.draw_circle(tp + Vector2(4.6 * s, 1.2 * s), 2.1 * s, Color("ffd43b", a_col))
				# White Gloved Arms!
				var lp := center + Vector2(-11.5 * f * s, -1.0 * s + (wv_y * 0.6 if is_cheer else 4.0 * s))
				var rp := center + Vector2(12.5 * f * s, -1.0 * s + wv_y)
				c.draw_line(center + Vector2(-6.0 * f * s, 1.0 * s), lp, ink, 6.4 * s)
				c.draw_line(center + Vector2(-6.0 * f * s, 1.0 * s), lp, c1, 3.8 * s)
				c.draw_line(center + Vector2(6.0 * f * s, 1.0 * s), rp, ink, 6.4 * s)
				c.draw_line(center + Vector2(6.0 * f * s, 1.0 * s), rp, c1, 3.8 * s)
				c.draw_circle(lp, 4.8 * s, ink)
				c.draw_circle(lp, 3.3 * s, Color(0.98, 0.98, 1.0, a_col))
				c.draw_circle(rp, 4.8 * s, ink)
				c.draw_circle(rp, 3.3 * s, Color(0.98, 0.98, 1.0, a_col))
			# Peach Head + Big Cartoon Nose + Thick Iconic Mustache + Emblemed Cap!
			var hp := center + Vector2(0.0, (-12.5 * s + ty_off) if not portrait_only else 1.5 * s)
			var sk := Color(SKIN_LIGHT.r, SKIN_LIGHT.g, SKIN_LIGHT.b, a_col)
			# Hair back & ear
			c.draw_circle(hp + Vector2(-9.5 * f * s, 2.0 * s), 3.6 * s, Color("4a2a16", a_col))
			c.draw_circle(hp + Vector2(-8.8 * f * s, 2.5 * s), 2.4 * s, sk.darkened(0.06))
			_draw_cel_ellipse(c, hp, 11.8 * s, 11.0 * s, sk, ink, 2.2 * s, 14)
			# Eyes
			for ex in [-2.2 * s, 3.6 * s]:
				var ep := hp + Vector2((3.0 * f) * s + float(ex), -1.8 * s)
				if blink:
					c.draw_line(ep + Vector2(-2.2 * s, 0.0), ep + Vector2(2.2 * s, 0.0), ink, 1.8 * s)
				else:
					c.draw_colored_polygon(_ellipse_pts(ep, 2.5 * s, 3.6 * s, 8), Color(1, 1, 1, a_col))
					c.draw_circle(ep + Vector2(0.6 * f * s, 0.2 * s), 1.5 * s, Color("2464d8", a_col))
					c.draw_circle(ep + Vector2(0.2 * f * s, -0.8 * s), 0.7 * s, Color(1, 1, 1, a_col))
			# Thick Mustache!
			var m_col := Color("2e1a10", a_col)
			if int(tr["mustache"]) == 2:
				var zz := PackedVector2Array([
					hp + Vector2(-5.5 * f * s, 4.8 * s), hp + Vector2(4.0 * f * s, 2.6 * s),
					hp + Vector2(15.2 * f * s, 1.6 * s), hp + Vector2(11.0 * f * s, 6.4 * s), hp + Vector2(-3.0 * f * s, 6.8 * s),
				])
				c.draw_colored_polygon(zz, m_col)
			else:
				_draw_cel_ellipse(c, hp + Vector2(4.8 * f * s, 5.0 * s), 7.6 * s, 2.9 * s, m_col, ink, 1.2 * s, 10)
			# Big Round Cartoon Nose (pink for Wario/Waluigi!)
			var nose_c := Color("ff7ca8", a_col) if (is_wide or nm_low.contains("waluig")) else sk.darkened(0.05)
			_draw_cel_ellipse(c, hp + Vector2(7.6 * f * s, 1.8 * s), 4.8 * s, 3.6 * s, nose_c, ink, 1.5 * s, 10)
			_draw_hat(c, "cap", hp, f, s * 1.05, c1, c2, ink)
			var cap_ltr := "W" if is_wide else ("L" if nm_low.contains("waluig") else ("G" if nm_low.contains("green") else "P"))
			if s >= 0.95:
				c.draw_string(UI.font_title(), hp + Vector2(3.5 * f * s - 4.0 * s, -8.2 * s), cap_ltr, HORIZONTAL_ALIGNMENT_CENTER, 8.0 * s, maxi(7, int(round(6.8 * s))), c1.darkened(0.15))

		"puff":
			# Kirbo / Jiggly-Poof / Fall-Bean: Adorable Plump Puffball w/ Big Sparkling Anime Eyes & Oversized Shoes!
			var pc := center + Vector2(0.0, 2.0 * s if not portrait_only else 0.0)
			var is_bean := nm_low.contains("fall-bean")
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var fp := pc + Vector2((float(sx) * 7.8 + (stride if sx < 0 else -stride)) * s, 17.5 * s)
					_draw_cel_ellipse(c, fp + Vector2(2.5 * f * s, 0.0), 8.2 * s, 4.8 * s, c2, ink, 2.0 * s, 12)
				# Stubby little arms waving!
				_draw_cel_ellipse(c, pc + Vector2(-14.5 * f * s, -1.0 * s + (wv_y * 0.5 if is_cheer else 0.0)), 5.8 * s, 4.2 * s, c1, ink, 1.8 * s, 10)
				_draw_cel_ellipse(c, pc + Vector2(14.5 * f * s, -2.0 * s + (wv_y * 0.6 if (is_wave or is_cheer) else 0.0)), 5.8 * s, 4.2 * s, c1, ink, 1.8 * s, 10)
			_draw_cel_ellipse(c, pc, 15.8 * s, (17.5 if is_bean else 15.0) * s, c1, ink, 2.4 * s, 18)
			if is_bean:
				_draw_cel_ellipse(c, pc + Vector2(3.5 * f * s, -4.0 * s), 7.8 * s, 6.2 * s, Color(0.98, 0.98, 1.0, a_col), ink, 1.6 * s, 12)
				for ex in [-2.6 * s, 2.6 * s]:
					c.draw_colored_polygon(_ellipse_pts(pc + Vector2(3.5 * f * s + float(ex), -4.2 * s), 1.3 * s, 3.0 * s, 8), ink)
				_draw_hat(c, "crown", pc + Vector2(0.0, -5.0 * s), f, s, c1, c2, ink)
			else:
				# Rosy pink cheek ovals
				c.draw_colored_polygon(_ellipse_pts(pc + Vector2(-4.5 * f * s, 2.5 * s), 3.4 * s, 1.9 * s, 8), Color(1.0, 0.36, 0.58, 0.65 * a_col))
				c.draw_colored_polygon(_ellipse_pts(pc + Vector2(10.5 * f * s, 2.5 * s), 3.4 * s, 1.9 * s, 8), Color(1.0, 0.36, 0.58, 0.65 * a_col))
				# Huge tall sparkling Kirbo/Jiggly anime eyes!
				for ex in [-3.4 * s, 3.8 * s]:
					var ep := pc + Vector2(3.4 * f * s + float(ex), -2.8 * s)
					if blink:
						c.draw_line(ep + Vector2(-2.5 * s, 0.0), ep + Vector2(2.5 * s, 0.0), ink, 2.0 * s)
					else:
						c.draw_colored_polygon(_ellipse_pts(ep, 2.7 * s, 5.2 * s, 10), ink)
						c.draw_colored_polygon(_ellipse_pts(ep + Vector2(0.0, 1.2 * s), 1.9 * s, 3.0 * s, 8), Color("2878ff", a_col) if nm_low.contains("kirbo") else Color("34d0c4", a_col))
						c.draw_circle(ep + Vector2(-0.3 * s, -2.0 * s), 1.4 * s, Color(1, 1, 1, a_col))
				# Cute open "Poyo!" smile
				c.draw_colored_polygon(_ellipse_pts(pc + Vector2(3.5 * f * s, 3.8 * s), 3.2 * s, 2.4 * s, 8), Color("d63254", a_col))
				if nm_low.contains("jiggly"):
					c.draw_arc(pc + Vector2(2.0 * f * s, -12.5 * s), 4.6 * s, 0.2, TAU - 0.8, 12, ink, 2.2 * s)
					_draw_hat(c, "ears_cat", pc, f, s, c1, c2, ink)

		"hedgehog":
			# Sonk / Knuckz / Tailsy / Crashy / Ratchet: Swept Quills/Ears, Tan Belly/Muzzle, Buckled Sneakers!
			var has_twin_tails := nm_low.contains("tails")
			if not portrait_only:
				if has_twin_tails:
					for ti in [-1.0, 1.0]:
						var tt := center + Vector2(-19.0 * f * s, (4.0 + float(ti) * 6.5 + sin(anim_t * 18.0 + float(ti)) * 4.0) * s)
						c.draw_line(center + Vector2(-7.0 * f * s, 9.0 * s), tt, ink, 7.6 * s)
						c.draw_line(center + Vector2(-7.0 * f * s, 9.0 * s), tt, c1, 4.8 * s)
						c.draw_circle(tt, 3.8 * s, Color(0.98, 0.96, 0.92, a_col))
				# Iconic red-with-white-stripe speed sneakers!
				for sx in [-1.0, 1.0]:
					var fp := center + Vector2((float(sx) * 5.6 + (stride if sx < 0 else -stride)) * s, 20.5 * s)
					c.draw_line(center + Vector2(float(sx) * 4.0 * s, 10.0 * s), fp, ink, 5.4 * s)
					c.draw_line(center + Vector2(float(sx) * 4.0 * s, 10.0 * s), fp, c1, 3.0 * s)
					_draw_cel_ellipse(c, fp + Vector2(2.8 * f * s, 0.0), 7.2 * s, 4.0 * s, Color("e42e2e", a_col), ink, 1.8 * s, 10)
					c.draw_line(fp + Vector2(1.5 * f * s, -3.5 * s), fp + Vector2(3.5 * f * s, 3.5 * s), Color(1, 1, 1, a_col), 2.5 * s)
				# Torso + Tan Belly Oval!
				_draw_cel_ellipse(c, center + Vector2(0.0, 5.5 * s), 9.6 * s, 10.5 * s, c1, ink, 2.2 * s, 14)
				c.draw_colored_polygon(_ellipse_pts(center + Vector2(2.0 * f * s, 6.0 * s), 6.2 * s, 7.4 * s, 10), Color(SKIN_WARM.r, SKIN_WARM.g, SKIN_WARM.b, a_col))
				# Gloved Arms
				var hp_r := center + Vector2(11.5 * f * s, 1.5 * s + wv_y * 0.7)
				c.draw_line(center + Vector2(4.0 * f * s, 1.0 * s), hp_r, ink, 5.2 * s)
				c.draw_line(center + Vector2(4.0 * f * s, 1.0 * s), hp_r, Color(SKIN_WARM.r, SKIN_WARM.g, SKIN_WARM.b, a_col), 2.8 * s)
				c.draw_circle(hp_r, 4.8 * s, ink)
				c.draw_circle(hp_r, 3.3 * s, Color(1, 1, 1, a_col))
			# Swept-back iconic quills + Pointed Ears + Head + Tan Muzzle + Connected Attitude Eyes!
			var hp := center + Vector2(0.0, -12.0 * s if not portrait_only else 1.5 * s)
			if not has_twin_tails and not nm_low.contains("crash") and not nm_low.contains("ratchet"):
				for qy in [-7.5, -1.0, 5.0]:
					var qp := PackedVector2Array([
						hp + Vector2(-4.0 * f * s, (float(qy) - 4.0) * s),
						hp + Vector2(-22.0 * f * s, (float(qy) - 2.0) * s),
						hp + Vector2(-4.0 * f * s, (float(qy) + 4.0) * s),
					])
					c.draw_colored_polygon(qp, c1.darkened(0.06))
					c.draw_polyline(qp, ink, 2.0 * s)
				# Pointed hedgehog ears!
				for sx_e in [-5.5, 3.5]:
					var eb_h := hp + Vector2(float(sx_e) * f * s, -8.5 * s)
					var e_tri := PackedVector2Array([eb_h + Vector2(-3.6 * s, 2.0 * s), eb_h + Vector2(1.5 * f * s, -8.5 * s), eb_h + Vector2(3.6 * s, 2.0 * s)])
					c.draw_colored_polygon(e_tri, c1)
					c.draw_polyline(e_tri, ink, 1.8 * s)
					c.draw_circle(eb_h + Vector2(0.5 * f * s, -2.0 * s), 1.6 * s, Color(SKIN_WARM.r, SKIN_WARM.g, SKIN_WARM.b, a_col))
			else:
				_draw_hat(c, "ears_fox", hp, f, s, c1, c2, ink)
			_draw_cel_ellipse(c, hp, 12.2 * s, 11.4 * s, c1, ink, 2.2 * s, 16)
			# Tan muzzle + upturned nose!
			_draw_cel_ellipse(c, hp + Vector2(5.4 * f * s, 4.4 * s), 7.8 * s, 4.8 * s, Color(SKIN_WARM.r, SKIN_WARM.g, SKIN_WARM.b, a_col), ink, 1.5 * s, 10)
			c.draw_circle(hp + Vector2(12.8 * f * s, 1.8 * s), 2.2 * s, ink)
			# Connected expressive eyes
			c.draw_colored_polygon(_ellipse_pts(hp + Vector2(4.4 * f * s, -2.2 * s), 6.8 * s, 5.0 * s, 12), Color(1, 1, 1, a_col))
			c.draw_polyline(_ellipse_pts(hp + Vector2(4.4 * f * s, -2.2 * s), 6.8 * s, 5.0 * s, 12, true), ink, 1.4 * s)
			for ex_s in [2.4, 7.0]:
				c.draw_colored_polygon(_ellipse_pts(hp + Vector2(float(ex_s) * f * s, -1.8 * s), 1.5 * s, 2.8 * s, 8), Color("20b24c", a_col))
				c.draw_colored_polygon(_ellipse_pts(hp + Vector2(float(ex_s) * f * s, -1.8 * s), 0.9 * s, 1.8 * s, 8), ink)
				c.draw_circle(hp + Vector2((float(ex_s) - 0.5) * f * s, -3.0 * s), 0.7 * s, Color(1, 1, 1, a_col))
			c.draw_line(hp + Vector2(-2.0 * f * s, -6.8 * s), hp + Vector2(11.0 * f * s, -4.6 * s), ink, 2.2 * s)

		"puckman":
			# Classic Yellow Pie-Wedge Puck-Man with Animated Chomping Mouth & Red Boots!
			var pc := center + Vector2(0.0, -1.0 * s if not portrait_only else 0.0)
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var fp := pc + Vector2((float(sx) * 6.0 + (stride if sx < 0 else -stride)) * s, 20.5 * s)
					c.draw_line(pc + Vector2(float(sx) * 4.0 * s, 12.0 * s), fp, ink, 5.2 * s)
					_draw_cel_ellipse(c, fp + Vector2(2.5 * f * s, 0.0), 6.8 * s, 4.0 * s, Color("e83030", a_col), ink, 1.8 * s, 10)
			var chomp: float = 0.25 + absf(sin(anim_t * 9.0)) * 0.42
			var rad: float = 16.5 * s
			var pts := PackedVector2Array([pc])
			var segs := 18
			var start_a: float = chomp if f > 0.0 else (PI + chomp)
			var end_a: float = TAU - chomp if f > 0.0 else (TAU + PI - chomp)
			for i in segs + 1:
				var a := lerpf(start_a, end_a, float(i) / float(segs))
				pts.append(pc + Vector2(cos(a) * rad, sin(a) * rad))
			pts.append(pc)
			c.draw_colored_polygon(pts, c1)
			c.draw_polyline(pts, ink, 2.4 * s)
			c.draw_circle(pc + Vector2(2.5 * f * s, -7.2 * s), 2.5 * s, ink)
			if not portrait_only:
				c.draw_circle(pc + Vector2(-13.0 * f * s, 4.0 * s + wv_y * 0.5), 4.6 * s, Color("ff8c24", a_col))
				c.draw_arc(pc + Vector2(-13.0 * f * s, 4.0 * s + wv_y * 0.5), 4.6 * s, 0.0, TAU, 10, ink, 1.8 * s)

		"blocky_hero":
			# Steve-o Blox / Creeper-Aw-Man / Super Meat-Cube: Authentic Sharp Pixel-Block Silhouettes!
			var is_creeper := nm_low.contains("creeper")
			var is_meat := nm_low.contains("meat")
			if is_meat:
				var mr := Rect2(center - Vector2(14.0 * s, 13.0 * s), Vector2(28.0 * s, 26.0 * s))
				if not portrait_only:
					for sx in [-1.0, 1.0]:
						c.draw_line(center + Vector2(float(sx) * 5.0 * s, 12.0 * s), center + Vector2((float(sx) * 6.0 + (stride if sx < 0 else -stride)) * s, 22.0 * s), ink, 4.5 * s)
				c.draw_rect(mr.grow(2.2 * s), ink, true)
				c.draw_rect(mr, c1, true)
				c.draw_rect(Rect2(mr.position.x + 2.0 * s, mr.position.y + 2.0 * s, mr.size.x - 4.0 * s, 4.5 * s), c1.lightened(0.28), true)
				for ex in [-4.5 * s, 4.5 * s]:
					c.draw_circle(center + Vector2(3.0 * f * s + float(ex), -3.0 * s), 2.8 * s, ink)
					c.draw_circle(center + Vector2(3.0 * f * s + float(ex) - 0.6 * s, -3.6 * s), 1.0 * s, Color(1, 1, 1, a_col))
				c.draw_rect(Rect2(center.x + 3.0 * f * s - 6.0 * s, center.y + 3.0 * s, 12.0 * s, 4.5 * s), Color(1, 1, 1, a_col), true)
				c.draw_rect(Rect2(center.x + 3.0 * f * s - 6.0 * s, center.y + 3.0 * s, 12.0 * s, 4.5 * s), ink, false, 1.4 * s)
			else:
				if not portrait_only:
					# Blocky legs & torso!
					var tr_r := Rect2(center + Vector2(-9.0 * s, -3.0 * s), Vector2(18.0 * s, 16.0 * s))
					var leg_l := Rect2(center + Vector2((-8.5 + stride * 0.4 / maxf(0.1, s)) * s, 12.0 * s), Vector2(7.5 * s, 11.0 * s))
					var leg_r := Rect2(center + Vector2((1.0 - stride * 0.4 / maxf(0.1, s)) * s, 12.0 * s), Vector2(7.5 * s, 11.0 * s))
					c.draw_rect(leg_l.grow(1.8 * s), ink, true)
					c.draw_rect(leg_l, c1 if is_creeper else c2, true)
					c.draw_rect(leg_r.grow(1.8 * s), ink, true)
					c.draw_rect(leg_r, c1.darkened(0.12) if is_creeper else c2.darkened(0.12), true)
					c.draw_rect(tr_r.grow(2.0 * s), ink, true)
					c.draw_rect(tr_r, c1, true)
					if not is_creeper:
						var arm_r := Rect2(center + Vector2(8.5 * f * s - 3.5 * s, -2.0 * s + (wv_y * 0.4 if is_wave else 0.0)), Vector2(7.0 * s, 13.0 * s))
						c.draw_rect(arm_r.grow(1.6 * s), ink, true)
						c.draw_rect(arm_r, Color(SKIN_TAN.r, SKIN_TAN.g, SKIN_TAN.b, a_col), true)
				# Blocky Pixel Head!
				var hr := Rect2(center + Vector2(-11.0 * s, (-23.0 if not portrait_only else -11.0) * s), Vector2(22.0 * s, 21.0 * s))
				c.draw_rect(hr.grow(2.2 * s), ink, true)
				c.draw_rect(hr, c1 if is_creeper else Color(SKIN_TAN.r, SKIN_TAN.g, SKIN_TAN.b, a_col), true)
				if is_creeper:
					# Iconic Creeper Pixel Face!
					c.draw_rect(Rect2(hr.position + Vector2(3.5 * s, 4.5 * s), Vector2(5.0 * s, 5.0 * s)), ink, true)
					c.draw_rect(Rect2(hr.position + Vector2(13.5 * s, 4.5 * s), Vector2(5.0 * s, 5.0 * s)), ink, true)
					c.draw_rect(Rect2(hr.position + Vector2(8.5 * s, 9.5 * s), Vector2(5.0 * s, 6.5 * s)), ink, true)
					c.draw_rect(Rect2(hr.position + Vector2(6.0 * s, 12.5 * s), Vector2(3.0 * s, 6.5 * s)), ink, true)
					c.draw_rect(Rect2(hr.position + Vector2(13.0 * s, 12.5 * s), Vector2(3.0 * s, 6.5 * s)), ink, true)
				else:
					# Steve pixel hair, eyes & beard!
					c.draw_rect(Rect2(hr.position, Vector2(22.0 * s, 5.5 * s)), Color("462d1b", a_col), true)
					c.draw_rect(Rect2(hr.position + Vector2(3.0 * s, 8.5 * s), Vector2(5.5 * s, 3.0 * s)), Color(1, 1, 1, a_col), true)
					c.draw_rect(Rect2(hr.position + Vector2(13.5 * s, 8.5 * s), Vector2(5.5 * s, 3.0 * s)), Color(1, 1, 1, a_col), true)
					c.draw_rect(Rect2(hr.position + Vector2(5.5 * s, 8.5 * s), Vector2(3.0 * s, 3.0 * s)), Color("4a38a8", a_col), true)
					c.draw_rect(Rect2(hr.position + Vector2(13.5 * s, 8.5 * s), Vector2(3.0 * s, 3.0 * s)), Color("4a38a8", a_col), true)
					c.draw_rect(Rect2(hr.position + Vector2(6.5 * s, 14.0 * s), Vector2(9.0 * s, 5.0 * s)), Color("643e26", a_col), true)

		"tetris":
			# Literal 4-Square Beveled Orange L-Tetromino!
			var bs: float = 11.5 * s
			var ox := center.x - bs * 0.9
			var oy := center.y - bs * 1.45
			var blocks := [Vector2(0, 0), Vector2(0, 1), Vector2(0, 2), Vector2(1, 2)]
			for b in blocks:
				var bv: Vector2 = b
				var r := Rect2(ox + bv.x * bs, oy + bv.y * bs, bs, bs)
				c.draw_rect(r.grow(1.8 * s), ink, true)
				c.draw_rect(r, c1, true)
				c.draw_rect(Rect2(r.position + Vector2(1.5 * s, 1.5 * s), Vector2(bs - 3.0 * s, 2.8 * s)), c1.lightened(0.36), true)
				c.draw_rect(Rect2(r.position + Vector2(1.5 * s, bs - 3.8 * s), Vector2(bs - 3.0 * s, 2.4 * s)), c1.darkened(0.24), true)
			# Googly eyes on top two blocks!
			for ex in [-2.6 * s, 3.2 * s]:
				var ep := Vector2(ox + bs * 0.5 + float(ex), oy + bs * 0.6)
				c.draw_circle(ep, 2.8 * s, Color(1, 1, 1, a_col))
				c.draw_circle(ep + Vector2(0.8 * f * s, 0.0), 1.3 * s, ink)

		"crewmate":
			# Iconic Among-Sus Crewmate: Backpack + Bean Suit + Giant Cyan Glass Visor!
			var bc := center + Vector2(0.0, 2.0 * s)
			# Backpack behind
			var bp_r := Rect2(bc + Vector2((-16.5 if f > 0 else 8.5) * s, -8.0 * s), Vector2(8.0 * s, 17.5 * s))
			c.draw_rect(bp_r.grow(2.0 * s), ink, true)
			c.draw_rect(bp_r, c1.darkened(0.14), true)
			# Bean Legs
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var lr := Rect2(bc + Vector2((float(sx) * 5.2 - 4.0 + (stride * 0.45 if sx < 0 else -stride * 0.45)) * s, 10.0 * s), Vector2(8.0 * s, 11.0 * s))
					c.draw_rect(lr.grow(1.8 * s), ink, true)
					c.draw_rect(lr, c1.darkened(0.08 if sx < 0 else 0.0), true)
			# Rounded Bean Torso-Head
			_draw_cel_ellipse(c, bc + Vector2(0.0, -3.5 * s), 13.0 * s, 16.5 * s, c1, ink, 2.4 * s, 16)
			# Giant Glossy Cyan Visor!
			var vp := bc + Vector2(5.2 * f * s, -8.5 * s)
			_draw_cel_ellipse(c, vp, 9.2 * s, 5.8 * s, Color("7ce8ff", a_col), ink, 2.2 * s, 14)
			c.draw_colored_polygon(_ellipse_pts(vp + Vector2(-2.2 * s, -1.8 * s), 4.0 * s, 1.8 * s, 8), Color(1, 1, 1, 0.9 * a_col))

		"sponge":
			# Sponge-Bobble: Wavy Yellow Sponge w/ Holes, Buck Teeth, Red Tie & Square Brown Pants!
			var sr := Rect2(center + Vector2(-13.5 * s, (-17.5 if not portrait_only else -13.0) * s), Vector2(27.0 * s, 26.0 * s))
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var fx := center.x + (float(sx) * 6.0 + (stride if sx < 0 else -stride)) * s
					c.draw_line(Vector2(fx, sr.end.y + 4.0 * s), Vector2(fx, center.y + 21.0 * s), ink, 3.6 * s)
					_draw_cel_ellipse(c, Vector2(fx + 2.5 * f * s, center.y + 21.5 * s), 5.2 * s, 3.0 * s, Color("1a1c24", a_col), ink, 1.5 * s, 8)
			c.draw_rect(sr.grow(2.2 * s), ink, true)
			c.draw_rect(sr, c1, true)
			# Sponge pores
			c.draw_circle(sr.position + Vector2(4.0 * s, 4.0 * s), 2.2 * s, Color("c4b220", a_col))
			c.draw_circle(sr.position + Vector2(22.5 * s, 5.5 * s), 1.8 * s, Color("c4b220", a_col))
			c.draw_circle(sr.position + Vector2(4.5 * s, 15.0 * s), 1.7 * s, Color("c4b220", a_col))
			# White Shirt + Brown Square Pants + Red Tie!
			c.draw_rect(Rect2(sr.position.x, sr.end.y - 7.5 * s, sr.size.x, 3.5 * s), Color(1, 1, 1, a_col), true)
			c.draw_rect(Rect2(sr.position.x, sr.end.y - 4.0 * s, sr.size.x, 7.5 * s), c2, true)
			c.draw_rect(Rect2(sr.position.x, sr.end.y - 4.0 * s, sr.size.x, 7.5 * s), ink, false, 1.8 * s)
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(center.x + 1.5 * f * s, sr.end.y - 7.0 * s),
				Vector2(center.x + 4.0 * f * s, sr.end.y - 1.0 * s),
				Vector2(center.x + 1.5 * f * s, sr.end.y + 2.5 * s),
				Vector2(center.x - 1.0 * f * s, sr.end.y - 1.0 * s),
			]), Color("e42828", a_col))
			# Big Cheerful Eyes + Twin Buck Teeth!
			for ex in [-4.2 * s, 4.2 * s]:
				var ep := Vector2(center.x + 1.5 * f * s + float(ex), sr.position.y + 9.0 * s)
				c.draw_circle(ep, 4.2 * s, Color(1, 1, 1, a_col))
				c.draw_arc(ep, 4.2 * s, 0.0, TAU, 10, ink, 1.4 * s)
				c.draw_circle(ep + Vector2(0.7 * f * s, 0.0), 2.1 * s, Color("3aa8ff", a_col))
				c.draw_circle(ep + Vector2(0.7 * f * s, 0.0), 1.0 * s, ink)
			c.draw_arc(Vector2(center.x + 1.5 * f * s, sr.position.y + 13.0 * s), 5.5 * s, 0.25, 2.85, 8, ink, 1.6 * s)
			c.draw_rect(Rect2(center.x + 1.5 * f * s - 3.6 * s, sr.position.y + 16.0 * s, 3.0 * s, 3.2 * s), Color(1, 1, 1, a_col), true)
			c.draw_rect(Rect2(center.x + 1.5 * f * s + 0.6 * s, sr.position.y + 16.0 * s, 3.0 * s, 3.2 * s), Color(1, 1, 1, a_col), true)

		"starfish":
			# Pat-Starfish: Pink 5-Point Star Body + Green Shorts!
			var pts := PackedVector2Array([
				center + Vector2(0.0, -24.0 * s),
				center + Vector2(6.5 * s, -6.0 * s),
				center + Vector2(19.0 * s, -2.0 * s + wv_y * 0.4),
				center + Vector2(10.5 * s, 7.0 * s),
				center + Vector2(13.0 * s, 22.0 * s),
				center + Vector2(0.0, 14.0 * s),
				center + Vector2(-13.0 * s, 22.0 * s),
				center + Vector2(-10.5 * s, 7.0 * s),
				center + Vector2(-19.0 * s, -2.0 * s),
				center + Vector2(-6.5 * s, -6.0 * s),
			])
			c.draw_colored_polygon(pts, c1)
			var cl := pts.duplicate()
			cl.append(pts[0])
			c.draw_polyline(cl, ink, 2.2 * s)
			if not portrait_only:
				c.draw_rect(Rect2(center.x - 11.0 * s, center.y + 6.0 * s, 22.0 * s, 10.0 * s), c2, true)
				c.draw_rect(Rect2(center.x - 11.0 * s, center.y + 6.0 * s, 22.0 * s, 10.0 * s), ink, false, 1.8 * s)
			for ex in [-3.2 * s, 3.2 * s]:
				c.draw_colored_polygon(_ellipse_pts(center + Vector2(float(ex), -7.0 * s), 2.8 * s, 3.8 * s, 8), Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(float(ex) + 0.5 * f * s, -6.8 * s), 1.3 * s, ink)
			c.draw_arc(center + Vector2(0.0, 0.5 * s), 4.2 * s, 0.2, 2.9, 8, ink, 1.8 * s)

		"toaster":
			# Sentient Chrome Toaster w/ Two Bouncing Golden Slices of Toast!
			var pop: float = absf(sin(anim_t * 5.0)) * (6.5 * s if (is_wave or is_cheer) else 2.2 * s)
			# Popping toast slices behind!
			for tx in [-7.0 * s, 3.0 * s]:
				var tr_s := Rect2(center.x + float(tx) - 4.5 * s, center.y - 20.5 * s - pop, 12.5 * s, 14.0 * s)
				c.draw_rect(tr_s.grow(1.8 * s), ink, true)
				c.draw_rect(tr_s, Color("d8923c", a_col), true)
				c.draw_rect(tr_s.grow(-2.0 * s), Color("f5d288", a_col), true)
			# Chrome toaster body
			var body := Rect2(center + Vector2(-15.5 * s, -10.5 * s), Vector2(31.0 * s, 25.0 * s))
			c.draw_rect(body.grow(2.2 * s), ink, true)
			c.draw_rect(body, c1, true)
			# Vertical glossy chrome reflection streaks!
			c.draw_rect(Rect2(body.position.x + 3.5 * s, body.position.y + 2.0 * s, 4.5 * s, body.size.y - 4.0 * s), Color(1, 1, 1, 0.55 * a_col), true)
			c.draw_rect(Rect2(body.end.x - 7.0 * s, body.position.y + 2.0 * s, 4.5 * s, body.size.y - 4.0 * s), c1.darkened(0.24), true)
			# Side toaster lever!
			c.draw_rect(Rect2(body.end.x + 1.0 * s, body.position.y + 7.0 * s + pop * 0.5, 5.5 * s, 3.6 * s), c2, true)
			# Expressive Toaster Face!
			for ex in [-5.0 * s, 5.0 * s]:
				var ep := center + Vector2(2.0 * f * s + float(ex), 0.0)
				c.draw_circle(ep, 3.2 * s, Color(1, 1, 1, a_col))
				c.draw_circle(ep + Vector2(0.8 * f * s, 0.0), 1.6 * s, ink)
			c.draw_arc(center + Vector2(2.0 * f * s, 6.2 * s), 4.0 * s, 0.2, 2.9, 8, ink, 1.8 * s)
			if not portrait_only:
				for sx in [-8.0 * s, 8.0 * s]:
					c.draw_rect(Rect2(center.x + float(sx) - 3.5 * s, body.end.y, 7.0 * s, 5.0 * s), ink, true)

		"cone":
			# Safety-Orange Traffic Cone w/ 3D Trapezoid Base, Reflective Stripes, Angry Eyes & Little Arms!
			var base_y := center.y + 18.0 * s
			var b_poly := PackedVector2Array([
				Vector2(center.x - 14.0 * s, base_y - 5.0 * s), Vector2(center.x + 14.0 * s, base_y - 5.0 * s),
				Vector2(center.x + 18.5 * s, base_y + 3.0 * s), Vector2(center.x - 18.5 * s, base_y + 3.0 * s),
			])
			c.draw_colored_polygon(b_poly, Color("262a36", a_col))
			c.draw_polyline(PackedVector2Array([b_poly[0], b_poly[1], b_poly[2], b_poly[3], b_poly[0]]), ink, 2.2 * s)
			if not portrait_only:
				c.draw_line(center + Vector2(-9.0 * s, 1.0 * s), center + Vector2(-16.5 * s, 5.0 * s), ink, 3.8 * s)
				c.draw_line(center + Vector2(9.0 * s, 1.0 * s), center + Vector2(16.5 * s, -3.0 * s + wv_y * 0.5), ink, 3.8 * s)
				c.draw_circle(center + Vector2(-16.5 * s, 5.0 * s), 3.4 * s, Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(16.5 * s, -3.0 * s + wv_y * 0.5), 3.4 * s, Color(1, 1, 1, a_col))
			var cone := PackedVector2Array([
				Vector2(center.x - 13.5 * s, base_y - 3.5 * s),
				Vector2(center.x - 3.4 * s, center.y - 23.5 * s),
				Vector2(center.x + 3.4 * s, center.y - 23.5 * s),
				Vector2(center.x + 13.5 * s, base_y - 3.5 * s),
			])
			c.draw_colored_polygon(cone, c1)
			c.draw_polyline(PackedVector2Array([cone[0], cone[1], cone[2], cone[3], cone[0]]), ink, 2.2 * s)
			# Twin reflective white stripes!
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(center.x - 7.8 * s, center.y - 8.5 * s), Vector2(center.x + 7.8 * s, center.y - 8.5 * s),
				Vector2(center.x + 9.4 * s, center.y - 3.0 * s), Vector2(center.x - 9.4 * s, center.y - 3.0 * s),
			]), Color(0.98, 0.98, 1.0, a_col))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(center.x - 10.6 * s, center.y + 3.0 * s), Vector2(center.x + 10.6 * s, center.y + 3.0 * s),
				Vector2(center.x + 11.8 * s, center.y + 7.5 * s), Vector2(center.x - 11.8 * s, center.y + 7.5 * s),
			]), Color(0.98, 0.98, 1.0, a_col))
			for ex in [-3.4 * s, 3.4 * s]:
				c.draw_circle(center + Vector2(1.5 * f * s + float(ex), -5.8 * s), 2.6 * s, Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(2.1 * f * s + float(ex), -5.8 * s), 1.3 * s, ink)
			c.draw_line(center + Vector2(-5.5 * s, -9.8 * s), center + Vector2(1.5 * s, -7.8 * s), ink, 2.2 * s)
			c.draw_line(center + Vector2(8.0 * s, -9.8 * s), center + Vector2(1.5 * s, -7.8 * s), ink, 2.2 * s)

		"piano":
			# Glossy Black Grand Piano w/ Propped Open Lid, Gold Strings & Full White/Black Keyboard!
			var lid_lift: float = 3.0 * s + absf(sin(anim_t * 6.0)) * 3.0 * s
			var lid := PackedVector2Array([
				center + Vector2(-17.0 * s, -4.0 * s),
				center + Vector2(12.0 * s, -22.0 * s - lid_lift),
				center + Vector2(17.5 * s, -16.0 * s - lid_lift),
				center + Vector2(-12.0 * s, -1.0 * s),
			])
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-14.0 * s, -4.0 * s), center + Vector2(12.0 * s, -17.0 * s - lid_lift), center + Vector2(15.0 * s, -4.0 * s),
			]), Color("c8982e", a_col))
			c.draw_colored_polygon(lid, Color("181b26", a_col))
			c.draw_polyline(lid, Color("5a6484", a_col), 1.6 * s)
			# Piano Box & Ivory Keys!
			var pb := Rect2(center + Vector2(-17.5 * s, -5.0 * s), Vector2(35.0 * s, 17.5 * s))
			c.draw_rect(pb.grow(2.0 * s), ink, true)
			c.draw_rect(pb, Color("1c202c", a_col), true)
			var kr := Rect2(pb.position.x + 2.5 * s, pb.position.y + 7.5 * s, pb.size.x - 5.0 * s, 8.0 * s)
			c.draw_rect(kr, Color(0.98, 0.98, 0.95, a_col), true)
			for ki in 6:
				var kx := kr.position.x + float(ki) * (kr.size.x / 6.0)
				c.draw_line(Vector2(kx, kr.position.y), Vector2(kx, kr.end.y), ink, 1.0 * s)
				if ki in [0, 1, 3, 4]:
					c.draw_rect(Rect2(kx + 2.0 * s, kr.position.y, 2.8 * s, 4.6 * s), ink, true)
			for ex in [-4.5 * s, 4.5 * s]:
				c.draw_circle(center + Vector2(float(ex), -1.0 * s), 2.5 * s, Color("ffe866", a_col))
				c.draw_circle(center + Vector2(float(ex) + 0.6 * f * s, -1.0 * s), 1.2 * s, ink)
			if not portrait_only:
				for lx in [-13.0 * s, 13.0 * s]:
					c.draw_line(Vector2(center.x + float(lx), pb.end.y), Vector2(center.x + float(lx), center.y + 22.0 * s), ink, 4.2 * s)

		"taco":
			# Overflowing Crunchy Golden Taco w/ Lush Lettuce, Chunky Salsa Tomatoes, Cheese & Sneakers!
			var tc := center + Vector2(0.0, 7.0 * s)
			# Lush Lettuce, Beef, Shredded Cheese & Salsa bursting above shell!
			for lx in [-13.5, -7.0, 0.0, 7.0, 13.5]:
				var ly := -16.5 + absf(float(lx)) * 0.38
				c.draw_circle(tc + Vector2(float(lx) * s, ly * s), 6.2 * s, ink)
				c.draw_circle(tc + Vector2(float(lx) * s, ly * s), 4.8 * s, Color("44d44c", a_col))
			for tx in [-9.5, -1.5, 6.5, 11.5]:
				var ty_t := -18.5 + absf(float(tx)) * 0.35
				c.draw_circle(tc + Vector2(float(tx) * s, ty_t * s), 3.6 * s, Color("ec3030", a_col))
			c.draw_circle(tc + Vector2(-4.5 * s, -19.5 * s), 3.0 * s, Color("ffe844", a_col))
			c.draw_circle(tc + Vector2(3.5 * s, -20.0 * s), 3.0 * s, Color("ffe844", a_col))
			# Half-Moon Crispy Toasted Shell!
			var shell := PackedVector2Array()
			for i in 15:
				var a := PI + float(i) * PI / 14.0
				shell.append(tc + Vector2(cos(a) * 19.5 * s, sin(a) * 15.8 * s))
			shell.append(tc + Vector2(19.5 * s, 4.0 * s))
			shell.append(tc + Vector2(-19.5 * s, 4.0 * s))
			c.draw_colored_polygon(shell, c1)
			var scl := shell.duplicate()
			scl.append(shell[0])
			c.draw_polyline(scl, ink, 2.2 * s)
			# Toasted tortilla speckles!
			c.draw_circle(tc + Vector2(-10.5 * s, -2.5 * s), 1.6 * s, Color("b87a1c", a_col))
			c.draw_circle(tc + Vector2(11.0 * s, -1.5 * s), 1.5 * s, Color("b87a1c", a_col))
			c.draw_circle(tc + Vector2(-7.0 * s, 1.5 * s), 1.4 * s, Color("b87a1c", a_col))
			for ex in [-4.5 * s, 4.5 * s]:
				c.draw_circle(tc + Vector2(2.0 * f * s + float(ex), -4.0 * s), 3.2 * s, Color(1, 1, 1, a_col))
				c.draw_circle(tc + Vector2(2.8 * f * s + float(ex), -4.0 * s), 1.6 * s, ink)
			c.draw_arc(tc + Vector2(2.0 * f * s, 0.2 * s), 4.0 * s, 0.2, 2.9, 8, ink, 1.7 * s)
			if not portrait_only:
				for sx in [-7.0 * s, 7.0 * s]:
					var fx_t := tc.x + float(sx) + (stride if sx < 0 else -stride)
					c.draw_line(tc + Vector2(float(sx), 4.0 * s), Vector2(fx_t, tc.y + 13.5 * s), ink, 4.0 * s)
					_draw_cel_ellipse(c, Vector2(fx_t + 2.0 * f * s, tc.y + 14.5 * s), 4.8 * s, 2.8 * s, Color("e63434", a_col), ink, 1.4 * s, 8)

		"moon":
			# Menacing Cratered Lunar Orb!
			_draw_cel_ellipse(c, center, 18.0 * s, 18.0 * s, c1, ink, 2.4 * s, 18)
			c.draw_circle(center + Vector2(-8.0 * s, -7.0 * s), 4.0 * s, c2)
			c.draw_circle(center + Vector2(9.0 * s, -5.0 * s), 3.2 * s, c2)
			c.draw_circle(center + Vector2(-6.0 * s, 9.0 * s), 2.8 * s, c2)
			for ex in [-5.2 * s, 5.2 * s]:
				c.draw_circle(center + Vector2(float(ex), -2.5 * s), 3.8 * s, ink)
				c.draw_circle(center + Vector2(float(ex), -2.5 * s), 2.2 * s, Color("ffb822", a_col))
			c.draw_rect(Rect2(center.x - 8.5 * s, center.y + 4.5 * s, 17.0 * s, 5.5 * s), Color(1, 1, 1, a_col), true)
			c.draw_rect(Rect2(center.x - 8.5 * s, center.y + 4.5 * s, 17.0 * s, 5.5 * s), ink, false, 1.8 * s)

		"banana":
			# Splayed Slippery Banana Peel!
			var b_pts := PackedVector2Array([
				center + Vector2(0.0, -18.0 * s),
				center + Vector2(6.5 * s, -4.0 * s),
				center + Vector2(18.0 * s, 15.0 * s),
				center + Vector2(6.0 * s, 11.0 * s),
				center + Vector2(0.0, 19.0 * s),
				center + Vector2(-6.0 * s, 11.0 * s),
				center + Vector2(-18.0 * s, 15.0 * s),
				center + Vector2(-6.5 * s, -4.0 * s),
			])
			c.draw_colored_polygon(b_pts, c1)
			var bcl := b_pts.duplicate()
			bcl.append(b_pts[0])
			c.draw_polyline(bcl, ink, 2.2 * s)
			c.draw_rect(Rect2(center.x - 2.4 * s, center.y - 21.0 * s, 4.8 * s, 5.0 * s), c2, true)
			for ex in [-3.4 * s, 3.4 * s]:
				c.draw_circle(center + Vector2(float(ex), -1.0 * s), 2.6 * s, Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(float(ex) + 0.6 * f * s, -1.0 * s), 1.3 * s, ink)

		"toilet":
			# Porcelain Toilet Tank & Bowl w/ Goofy Grinning Head Popping Out!
			var tank := Rect2(center + Vector2((-14.5 if f > 0 else 5.5) * s, -12.0 * s), Vector2(9.0 * s, 21.0 * s))
			c.draw_rect(tank.grow(1.8 * s), ink, true)
			c.draw_rect(tank, Color(0.95, 0.97, 1.0, a_col), true)
			var bowl := Rect2(center + Vector2(-10.0 * s, 2.0 * s), Vector2(22.0 * s, 16.0 * s))
			c.draw_rect(bowl.grow(2.0 * s), ink, true)
			c.draw_rect(bowl, Color(0.92, 0.95, 1.0, a_col), true)
			# Popping Head!
			var hp := center + Vector2(2.0 * f * s, -9.5 * s - absf(sin(anim_t * 6.0)) * 2.5 * s)
			_draw_cel_ellipse(c, hp, 9.2 * s, 9.8 * s, Color(SKIN_LIGHT.r, SKIN_LIGHT.g, SKIN_LIGHT.b, a_col), ink, 2.0 * s, 12)
			for ex in [-3.0 * s, 3.4 * s]:
				c.draw_circle(hp + Vector2(1.5 * f * s + float(ex), -2.0 * s), 2.8 * s, Color(1, 1, 1, a_col))
				c.draw_circle(hp + Vector2(1.8 * f * s + float(ex), -2.0 * s), 1.4 * s, ink)
			c.draw_rect(Rect2(hp.x - 4.0 * s, hp.y + 3.0 * s, 9.5 * s, 3.5 * s), Color(1, 1, 1, a_col), true)

		"shark":
			# Great White Shark Top Body w/ Tail Fin, Dorsal Fin & Jagged Teeth on Buff Sneakered Legs!
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var fp := center + Vector2((float(sx) * 5.8 + (stride if sx < 0 else -stride)) * s, 21.0 * s)
					c.draw_line(center + Vector2(float(sx) * 4.5 * s, 6.0 * s), fp, ink, 7.2 * s)
					c.draw_line(center + Vector2(float(sx) * 4.5 * s, 6.0 * s), fp, Color(SKIN_WARM.r, SKIN_WARM.g, SKIN_WARM.b, a_col), 4.6 * s)
					_draw_cel_ellipse(c, fp + Vector2(2.5 * f * s, 0.0), 6.4 * s, 3.8 * s, Color("df3630", a_col), ink, 1.8 * s, 10)
			# Tail Fin & Dorsal Fin!
			var tfin := PackedVector2Array([
				center + Vector2(-13.0 * f * s, -4.0 * s),
				center + Vector2(-24.0 * f * s, -12.0 * s),
				center + Vector2(-20.0 * f * s, 1.0 * s),
			])
			c.draw_colored_polygon(tfin, c1.darkened(0.08))
			c.draw_polyline(tfin, ink, 2.0 * s)
			var fin := PackedVector2Array([
				center + Vector2(-4.0 * f * s, -13.0 * s),
				center + Vector2(-12.0 * f * s, -27.0 * s),
				center + Vector2(4.5 * f * s, -15.0 * s),
			])
			c.draw_colored_polygon(fin, c1)
			c.draw_polyline(fin, ink, 2.0 * s)
			# Shark Head & White Belly + Jagged Tooth Grin!
			_draw_cel_ellipse(c, center + Vector2(2.0 * f * s, -6.5 * s), 17.5 * s, 12.2 * s, c1, ink, 2.2 * s, 16)
			c.draw_colored_polygon(_ellipse_pts(center + Vector2(4.0 * f * s, -0.5 * s), 13.5 * s, 6.4 * s, 10), Color(0.95, 0.97, 1.0, a_col))
			c.draw_circle(center + Vector2(9.5 * f * s, -10.5 * s), 2.7 * s, ink)
			c.draw_circle(center + Vector2(9.0 * f * s, -11.2 * s), 0.95 * s, Color(1, 1, 1, a_col))
			c.draw_colored_polygon(PackedVector2Array([
				center + Vector2(3.0 * f * s, -4.0 * s), center + Vector2(18.0 * f * s, -3.0 * s), center + Vector2(8.5 * f * s, 4.2 * s),
			]), Color("c82838", a_col))
			# Crisp white jagged shark teeth!
			for ti_s in 3:
				var tx_s := (5.0 + float(ti_s) * 4.0) * f * s
				c.draw_colored_polygon(PackedVector2Array([
					center + Vector2(tx_s, -3.8 * s), center + Vector2(tx_s + 3.2 * f * s, -3.5 * s), center + Vector2(tx_s + 1.6 * f * s, -0.5 * s),
				]), Color(1, 1, 1, a_col))

		"taxi":
			# Chunky Yellow Crazy Taxi Cab w/ Checkered Stripe & Spinning Tires!
			var cab := Rect2(center + Vector2(-18.0 * s, -4.0 * s), Vector2(36.0 * s, 16.0 * s))
			var roof := Rect2(center + Vector2(-10.0 * s, -14.0 * s), Vector2(20.0 * s, 11.0 * s))
			c.draw_rect(roof.grow(2.0 * s), ink, true)
			c.draw_rect(roof, c1, true)
			c.draw_rect(Rect2(roof.position + Vector2(2.5 * s, 2.0 * s), Vector2(15.0 * s, 7.0 * s)), Color("6ee0ff", a_col), true)
			c.draw_rect(Rect2(center.x - 5.5 * s, roof.position.y - 5.0 * s, 11.0 * s, 4.5 * s), Color("ffd43b", a_col), true)
			c.draw_rect(cab.grow(2.2 * s), ink, true)
			c.draw_rect(cab, c1, true)
			# Checker stripe!
			for ci in 6:
				if ci % 2 == 0:
					c.draw_rect(Rect2(cab.position.x + float(ci) * 6.0 * s, cab.position.y + 6.0 * s, 6.0 * s, 4.5 * s), ink, true)
			# Headlight + Tires!
			c.draw_circle(Vector2(cab.end.x if f > 0 else cab.position.x, cab.position.y + 5.0 * s), 3.4 * s, Color("fff088", a_col))
			for wx in [-10.5 * s, 10.5 * s]:
				c.draw_circle(Vector2(center.x + float(wx), cab.end.y + 3.0 * s), 6.2 * s, ink)
				c.draw_circle(Vector2(center.x + float(wx), cab.end.y + 3.0 * s), 2.8 * s, Color("d4dce8", a_col))

		"chair":
			# Office Chair 3000 w/ Ergonomic Backrest, Chrome Stem & 5 Casters!
			var back := Rect2(center + Vector2(-10.5 * s, -21.0 * s), Vector2(21.0 * s, 19.0 * s))
			c.draw_rect(back.grow(2.0 * s), ink, true)
			c.draw_rect(back, c1, true)
			c.draw_rect(Rect2(center.x - 13.0 * s, center.y - 1.0 * s, 26.0 * s, 6.0 * s), ink, true)
			c.draw_rect(Rect2(center.x - 11.5 * s, center.y, 23.0 * s, 3.8 * s), c1.lightened(0.14), true)
			c.draw_line(center + Vector2(0.0, 5.0 * s), center + Vector2(0.0, 17.0 * s), c2, 4.2 * s)
			c.draw_line(center + Vector2(-13.0 * s, 18.0 * s), center + Vector2(13.0 * s, 18.0 * s), c2, 3.4 * s)
			for cx in [-12.0 * s, 0.0, 12.0 * s]:
				c.draw_circle(center + Vector2(float(cx), 20.5 * s), 2.6 * s, ink)
			for ex in [-4.0 * s, 4.0 * s]:
				c.draw_circle(center + Vector2(float(ex), -12.0 * s), 2.6 * s, Color("64e8ff", a_col))

		"roomba":
			# Angry Roomba w/ Glowing Crimson LED Ring & Duct-Taped Sword!
			var rc := center + Vector2(0.0, 8.0 * s if not portrait_only else 3.0 * s)
			# Duct-taped Sword sticking out front!
			_draw_weapon(c, "sword", rc + Vector2(4.0 * f * s, -9.0 * s), f, -0.25 + sin(anim_t * 10.0) * 0.15, s * 0.88, c2)
			c.draw_rect(Rect2(rc.x - 4.0 * s, rc.y - 12.0 * s, 9.0 * s, 5.0 * s), Color("c8d0dc", a_col), true)
			# Vacuum Disc!
			_draw_cel_ellipse(c, rc, 18.5 * s, 9.5 * s, c1, ink, 2.4 * s, 16)
			c.draw_arc(rc + Vector2(0.0, -1.5 * s), 7.0 * s, 0.0, TAU, 14, c2, 2.8 * s)
			c.draw_circle(rc + Vector2(10.0 * f * s, -2.0 * s), 2.4 * s, Color("ff3238", a_col))

		"forklift":
			# Yellow OSHA Forklift w/ Roll Cage & Steel Forks!
			var fl := Rect2(center + Vector2(-15.0 * s, -2.0 * s), Vector2(22.0 * s, 14.0 * s))
			c.draw_rect(Rect2(center.x - 12.0 * s, center.y - 17.0 * s, 16.0 * s, 15.0 * s), ink, false, 3.0 * s)
			c.draw_circle(center + Vector2(-4.0 * s, -19.5 * s), 3.4 * s, Color("ff781c", a_col))
			c.draw_rect(fl.grow(2.0 * s), ink, true)
			c.draw_rect(fl, c1, true)
			# Mast + Lifting Forks!
			var mx := center.x + 10.0 * f * s
			c.draw_line(Vector2(mx, center.y - 19.0 * s), Vector2(mx, center.y + 15.0 * s), Color("3c4458", a_col), 4.0 * s)
			var fy := center.y + 10.0 * s - absf(sin(anim_t * 4.5)) * (8.0 * s if is_wave else 2.0 * s)
			c.draw_line(Vector2(mx, fy), Vector2(mx + 14.0 * f * s, fy), Color("dce4f2", a_col), 3.4 * s)
			for wx in [-10.0 * s, 3.0 * s]:
				c.draw_circle(Vector2(center.x + float(wx), fl.end.y + 3.0 * s), 5.6 * s, ink)
				c.draw_circle(Vector2(center.x + float(wx), fl.end.y + 3.0 * s), 2.4 * s, Color("c8d0dc", a_col))

		"error404":
			# Retro Glitching 404 Browser Error Window!
			var wr := Rect2(center + Vector2(-17.5 * s, -16.0 * s), Vector2(35.0 * s, 26.0 * s))
			var gx := sin(anim_t * 28.0) * 1.8 * s
			c.draw_rect(Rect2(wr.position + Vector2(gx, 0.0), wr.size), Color(0.2, 0.92, 1.0, 0.45 * a_col), true)
			c.draw_rect(wr.grow(2.0 * s), ink, true)
			c.draw_rect(wr, c1, true)
			c.draw_rect(Rect2(wr.position, Vector2(wr.size.x, 6.5 * s)), c2, true)
			c.draw_circle(wr.end - Vector2(4.0 * s, wr.size.y - 3.2 * s), 1.8 * s, Color(1, 1, 1, a_col))
			UI.draw_text(c, UI.font_title(), Vector2(wr.position.x, wr.position.y + 20.5 * s), "404", maxi(8, int(round(13.5 * s))), Color("ff5c72", a_col), 2, HORIZONTAL_ALIGNMENT_CENTER, wr.size.x)
			if not portrait_only:
				for sx in [-6.0 * s, 6.0 * s]:
					c.draw_line(Vector2(center.x + float(sx), wr.end.y), Vector2(center.x + float(sx) + (stride if sx < 0 else -stride), center.y + 21.0 * s), c2, 3.4 * s)

		"sailboat":
			# Old Rudder: Charming Red & Cream Talking Goober Sailboat!
			var hull := PackedVector2Array([
				center + Vector2(-19.0 * s, 4.0 * s), center + Vector2(19.0 * s, 4.0 * s),
				center + Vector2(12.5 * s, 17.5 * s), center + Vector2(-13.5 * s, 17.5 * s),
			])
			c.draw_line(center + Vector2(0.0, 4.0 * s), center + Vector2(0.0, -23.0 * s), Color("7a4e26", a_col), 3.6 * s)
			var sail := PackedVector2Array([
				center + Vector2(1.5 * f * s, -22.0 * s),
				center + Vector2(16.0 * f * s, 1.0 * s),
				center + Vector2(1.5 * f * s, 1.0 * s),
			])
			c.draw_colored_polygon(sail, Color(0.98, 0.96, 0.90, a_col))
			c.draw_polyline(PackedVector2Array([sail[0], sail[1], sail[2], sail[0]]), ink, 1.8 * s)
			c.draw_colored_polygon(hull, c1)
			c.draw_polyline(PackedVector2Array([hull[0], hull[1], hull[2], hull[3], hull[0]]), ink, 2.2 * s)
			for ex in [4.5 * f * s, 10.0 * f * s]:
				c.draw_circle(center + Vector2(float(ex), 9.5 * s), 2.5 * s, Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(float(ex) + 0.6 * f * s, 9.5 * s), 1.2 * s, ink)

		"sandworm":
			# Shai-Hulud Segmented Desert Worm w/ Glowing Ringed Maw!
			for si in 4:
				var k := float(si)
				var sp_w := center + Vector2((-10.0 + k * 4.5) * f * s + sin(anim_t * 6.0 + k) * 2.5 * s, (15.0 - k * 8.5) * s)
				_draw_cel_ellipse(c, sp_w, (14.5 - k * 1.1) * s, 7.8 * s, c1.darkened(k * 0.06), ink, 2.0 * s, 12)
			var maw := center + Vector2(5.5 * f * s, -12.0 * s)
			_draw_cel_ellipse(c, maw, 12.0 * s, 12.0 * s, c1, ink, 2.2 * s, 14)
			c.draw_circle(maw, 7.8 * s, Color("2e160c", a_col))
			c.draw_arc(maw, 8.2 * s, 0.0, TAU, 14, c2, 2.4 * s)

		"skeleton":
			# Sanz / Papy / Spooky Skeleton: Crisp Ivory Skull w/ Glowing Eye + Open Zip Hoodie / Scarf!
			var is_sanz := nm_low.contains("sanz")
			var is_papy := nm_low.contains("papy")
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var fp := center + Vector2((float(sx) * 5.2 + (stride if sx < 0 else -stride)) * s, 21.0 * s)
					c.draw_line(center + Vector2(float(sx) * 4.0 * s, 10.0 * s), fp, ink, 5.2 * s)
					c.draw_line(center + Vector2(float(sx) * 4.0 * s, 10.0 * s), fp, Color("181a24", a_col) if is_sanz else Color(0.96, 0.95, 0.90, a_col), 3.0 * s)
					_draw_cel_ellipse(c, fp + Vector2(2.0 * f * s, 0.0), 5.8 * s, 3.4 * s, Color("ff80b0", a_col) if is_sanz else c2, ink, 1.6 * s, 8)
				_draw_cel_ellipse(c, center + Vector2(0.0, 5.5 * s), (13.4 if is_sanz else 9.5) * s, 11.5 * s, c1 if is_sanz else Color("242632", a_col), ink, 2.2 * s, 12)
				if is_sanz:
					# White shirt down center of open blue hoodie + fluffy gray hood collar!
					c.draw_rect(Rect2(center.x - 3.6 * s, center.y - 3.0 * s, 7.2 * s, 14.0 * s), Color(0.97, 0.97, 1.0, a_col), true)
					_draw_cel_ellipse(c, center + Vector2(0.0, -3.5 * s), 12.2 * s, 4.2 * s, Color("d4dce8", a_col), ink, 1.5 * s, 10)
				if is_papy:
					c.draw_rect(Rect2(center.x - 10.5 * s, center.y - 5.5 * s, 21.0 * s, 5.5 * s), c2, true)
			var hp := center + Vector2(0.0, -11.5 * s if not portrait_only else 1.0 * s)
			_draw_cel_ellipse(c, hp, 12.2 * s, 10.8 * s, Color(0.97, 0.96, 0.93, a_col), ink, 2.2 * s, 14)
			c.draw_circle(hp + Vector2((-2.5 + 3.0 * f) * s, -1.0 * s), 3.2 * s, ink)
			c.draw_circle(hp + Vector2((4.2 + 3.0 * f) * s, -1.0 * s), 3.2 * s, ink)
			if is_sanz:
				c.draw_circle(hp + Vector2((4.2 + 3.0 * f) * s, -1.0 * s), 2.1 * s, Color("4cf2ff", a_col))
			# Wide bony tooth grin!
			c.draw_rect(Rect2(hp.x + 1.5 * f * s - 5.5 * s, hp.y + 3.5 * s, 11.0 * s, 3.8 * s), Color(1, 1, 1, a_col), true)
			c.draw_rect(Rect2(hp.x + 1.5 * f * s - 5.5 * s, hp.y + 3.5 * s, 11.0 * s, 3.8 * s), ink, false, 1.6 * s)
			for gi_sk in [-2.5, 0.5, 3.5]:
				c.draw_line(hp + Vector2((float(gi_sk) + 1.5 * f) * s, 3.5 * s), hp + Vector2((float(gi_sk) + 1.5 * f) * s, 7.3 * s), ink, 1.3 * s)

		"hollow":
			# Hollow Bug / Hornet-Shaw: Pure White Crescent-Horned Mask + Flowing Cloak + Nail Sword!
			var is_hornet := nm_low.contains("hornet")
			var cloak_c := c1 if is_hornet else c2
			if not portrait_only:
				_draw_weapon(c, "sword", center + Vector2(10.0 * f * s, 4.0 * s + wv_y * 0.4), f, -0.45, s * 0.85, Color("dce8ff", a_col))
				var ck := PackedVector2Array([
					center + Vector2(-7.0 * s, -4.0 * s), center + Vector2(7.0 * s, -4.0 * s),
					center + Vector2(14.0 * s, 21.0 * s), center + Vector2(-14.0 * s, 21.0 * s),
				])
				c.draw_colored_polygon(ck, cloak_c)
				c.draw_polyline(PackedVector2Array([ck[0], ck[1], ck[2], ck[3], ck[0]]), ink, 2.2 * s)
			var hp := center + Vector2(0.0, -11.5 * s if not portrait_only else 2.0 * s)
			for sx in [-1.0, 1.0]:
				var h_pts := PackedVector2Array([
					hp + Vector2(float(sx) * 4.0 * s, -8.0 * s),
					hp + Vector2(float(sx) * (7.5 if is_hornet else 10.5) * s, (-24.5 if is_hornet else -21.0) * s),
					hp + Vector2(float(sx) * 10.5 * s, -6.0 * s),
				])
				c.draw_colored_polygon(h_pts, Color(0.98, 0.98, 1.0, a_col))
				c.draw_polyline(h_pts, ink, 2.0 * s)
			_draw_cel_ellipse(c, hp, 11.2 * s, 10.4 * s, Color(0.98, 0.98, 1.0, a_col), ink, 2.2 * s, 14)
			for ex in [-3.4 * s, 3.8 * s]:
				c.draw_colored_polygon(_ellipse_pts(hp + Vector2(2.2 * f * s + float(ex), 0.5 * s), 2.6 * s, 3.8 * s, 8), ink)

		"vader":
			# Daft Vader: Flared Glossy Black Helmet w/ Angled Eye Lenses, Breath Grille, Cape & Red Saber!
			if not portrait_only:
				var cape_v := PackedVector2Array([
					center + Vector2(-9.5 * s, -5.0 * s), center + Vector2(9.5 * s, -5.0 * s),
					center + Vector2(18.0 * s, 22.0 * s), center + Vector2(-18.0 * s, 22.0 * s),
				])
				c.draw_colored_polygon(cape_v, Color("14161e", a_col))
				c.draw_polyline(cape_v, Color("3c445c", a_col), 1.6 * s)
				c.draw_rect(Rect2(center.x - 4.8 * s, center.y + 1.0 * s, 9.6 * s, 8.0 * s), Color("363e52", a_col), true)
				c.draw_circle(center + Vector2(-1.8 * s, 4.8 * s), 1.5 * s, Color("ff3b38", a_col))
				c.draw_circle(center + Vector2(2.0 * s, 4.8 * s), 1.5 * s, Color("4cf2ff", a_col))
				_draw_weapon(c, "saber", center + Vector2(12.0 * f * s, 2.0 * s + wv_y * 0.5), f, -0.55, s * 0.88, c2)
			var hp := center + Vector2(0.0, -12.0 * s if not portrait_only else 1.0 * s)
			_draw_hat(c, "vader", hp, f, s * 1.15, c1, c2, ink)
			# Glossy helmet highlight & angular lenses!
			c.draw_line(hp + Vector2(-6.5 * s, -12.0 * s), hp + Vector2(2.0 * s, -14.5 * s), Color(0.8, 0.86, 1.0, 0.35 * a_col), 2.0 * s)
			c.draw_colored_polygon(PackedVector2Array([
				hp + Vector2(-7.5 * s, -4.5 * s), hp + Vector2(-1.2 * s, -2.5 * s), hp + Vector2(-6.0 * s, -1.0 * s),
			]), Color("3c4864", a_col))
			c.draw_colored_polygon(PackedVector2Array([
				hp + Vector2(7.5 * s, -4.5 * s), hp + Vector2(1.2 * s, -2.5 * s), hp + Vector2(6.0 * s, -1.0 * s),
			]), Color("3c4864", a_col))

		"shrek":
			# Shrek-o: Big Friendly Green Ogre w/ Trumpet Ears & Medieval Vest!
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var fp := center + Vector2((float(sx) * 7.0 + (stride if sx < 0 else -stride)) * s, 21.0 * s)
					_draw_cel_ellipse(c, fp + Vector2(2.0 * f * s, 0.0), 6.8 * s, 4.0 * s, Color("4a2e1a", a_col), ink, 1.8 * s, 10)
				_draw_cel_ellipse(c, center + Vector2(0.0, 6.0 * s), 15.0 * s, 12.5 * s, c2, ink, 2.2 * s, 14)
				c.draw_rect(Rect2(center.x - 13.0 * s, center.y - 2.0 * s, 8.5 * s, 14.0 * s), Color("56341c", a_col), true)
				c.draw_rect(Rect2(center.x + 4.5 * s, center.y - 2.0 * s, 8.5 * s, 14.0 * s), Color("56341c", a_col), true)
			var hp := center + Vector2(0.0, -11.5 * s if not portrait_only else 1.5 * s)
			for sx in [-1.0, 1.0]:
				c.draw_line(hp + Vector2(float(sx) * 10.0 * s, -4.0 * s), hp + Vector2(float(sx) * 17.5 * s, -10.0 * s), ink, 5.6 * s)
				c.draw_line(hp + Vector2(float(sx) * 10.0 * s, -4.0 * s), hp + Vector2(float(sx) * 17.5 * s, -10.0 * s), c1, 3.2 * s)
				c.draw_circle(hp + Vector2(float(sx) * 18.0 * s, -10.5 * s), 3.0 * s, c1)
			_draw_cel_ellipse(c, hp, 12.8 * s, 11.5 * s, c1, ink, 2.2 * s, 14)
			for ex in [-3.4 * s, 3.8 * s]:
				c.draw_circle(hp + Vector2(2.0 * f * s + float(ex), -1.8 * s), 2.7 * s, Color(1, 1, 1, a_col))
				c.draw_circle(hp + Vector2(2.6 * f * s + float(ex), -1.8 * s), 1.3 * s, ink)
			c.draw_arc(hp + Vector2(2.0 * f * s, 4.0 * s), 4.8 * s, 0.2, 2.9, 8, ink, 1.8 * s)

		"bird":
			# Authentic Expressive Avian Silhouette (Goose, Duck, Gull, Falco, Chocobob, Deedeedoo!)
			var has_knife := nm_low.contains("knife")
			var bc := center + Vector2(0.0, 6.0 * s if not portrait_only else 1.0 * s)
			if not portrait_only:
				for sx in [-1.0, 1.0]:
					var fx := center.x + (float(sx) * 5.2 + (stride if sx < 0 else -stride)) * s
					c.draw_line(Vector2(fx, bc.y + 7.0 * s), Vector2(fx, center.y + 20.5 * s), Color("ff921c", a_col), 3.2 * s)
					c.draw_line(Vector2(fx - 2.0 * s, center.y + 21.0 * s), Vector2(fx + 6.5 * f * s, center.y + 21.0 * s), Color("ff921c", a_col), 3.4 * s)
				# Plump bird body + flapping wing!
				_draw_cel_ellipse(c, bc, 14.5 * s, 10.5 * s, c1, ink, 2.2 * s, 14)
				var wing_ang := sin(anim_t * 14.0) * 6.0 * s if (is_wave or is_cheer) else 0.0
				_draw_cel_ellipse(c, bc + Vector2(-4.0 * f * s, -1.0 * s - wing_ang * 0.5), 8.2 * s, 5.2 * s, c1.darkened(0.12), ink, 1.8 * s, 10)
			# Bird Neck & Head + Bright Orange Bill!
			var hp := center + Vector2(5.5 * f * s, -10.5 * s if not portrait_only else 0.0)
			if not portrait_only:
				c.draw_line(bc + Vector2(5.0 * f * s, -5.0 * s), hp + Vector2(0.0, 5.0 * s), ink, 9.5 * s)
				c.draw_line(bc + Vector2(5.0 * f * s, -5.0 * s), hp + Vector2(0.0, 5.0 * s), c1, 6.4 * s)
			_draw_cel_ellipse(c, hp, 9.8 * s, 9.0 * s, c1, ink, 2.0 * s, 14)
			var bk := PackedVector2Array([
				hp + Vector2(7.0 * f * s, -2.5 * s),
				hp + Vector2(20.5 * f * s, 1.5 * s),
				hp + Vector2(7.0 * f * s, 5.5 * s),
			])
			c.draw_colored_polygon(bk, Color("ff981e", a_col))
			c.draw_polyline(PackedVector2Array([bk[0], bk[1], bk[2], bk[0]]), ink, 1.8 * s)
			if has_knife:
				# Goose w/ Knife holding a gleaming kitchen knife right in its beak!!
				c.draw_line(hp + Vector2(14.0 * f * s, 2.5 * s), hp + Vector2(31.0 * f * s, -5.5 * s), ink, 5.2 * s)
				c.draw_line(hp + Vector2(15.0 * f * s, 2.0 * s), hp + Vector2(30.0 * f * s, -5.0 * s), Color("e6f0ff", a_col), 2.8 * s)
			c.draw_circle(hp + Vector2(3.5 * f * s, -2.0 * s), 2.5 * s, Color(1, 1, 1, a_col))
			c.draw_circle(hp + Vector2(4.2 * f * s, -2.0 * s), 1.4 * s, ink)
			if hat != "beak" and hat != "none":
				_draw_hat(c, hat, hp, f, s * 0.9, c1, c2, ink)

		"quadruped":
			# Authentic 4-Legged Animal Silhouette (Captain Barnaby, Spyro, Capybara Zen, Scooby, Ammy, Aurelion Stag!)
			var bc := center + Vector2(-2.0 * f * s, 6.5 * s if not portrait_only else 4.0 * s)
			if not portrait_only:
				# Wagging Tail
				var twag := sin(anim_t * 14.0) * 5.0 * s
				c.draw_line(bc + Vector2(-14.0 * f * s, -1.0 * s), bc + Vector2(-23.0 * f * s, -8.5 * s + twag), ink, 5.4 * s)
				c.draw_line(bc + Vector2(-14.0 * f * s, -1.0 * s), bc + Vector2(-23.0 * f * s, -8.5 * s + twag), c1, 3.0 * s)
				# 4 Trotting Legs!
				for lx in [-11.0, -5.0, 5.0, 11.0]:
					var st_l := stride * (0.7 if float(lx) < 0 else -0.7)
					c.draw_line(bc + Vector2(float(lx) * s, 4.0 * s), bc + Vector2(float(lx) * s + st_l, 15.5 * s), ink, 5.6 * s)
					c.draw_line(bc + Vector2(float(lx) * s, 4.0 * s), bc + Vector2(float(lx) * s + st_l, 15.5 * s), c1.darkened(0.12 if float(lx) < 0 else 0.0), 3.2 * s)
				_draw_cel_ellipse(c, bc, 16.0 * s, 9.2 * s, c1, ink, 2.2 * s, 14)
				if nm_low.contains("barnaby"):
					# Red WW1 Aviator Scarf!
					c.draw_line(bc + Vector2(9.0 * f * s, -4.0 * s), bc + Vector2(-12.0 * f * s, -8.0 * s + sin(anim_t * 10.0) * 3.0 * s), Color("df2e2e", a_col), 4.4 * s)
			var hp := center + Vector2(10.5 * f * s if not portrait_only else 0.0, -6.5 * s if not portrait_only else 0.0)
			_draw_cel_ellipse(c, hp, 10.6 * s, 9.5 * s, c1, ink, 2.2 * s, 14)
			# Snout
			_draw_cel_ellipse(c, hp + Vector2(8.5 * f * s, 2.2 * s), 5.6 * s, 4.0 * s, c1.lightened(0.16), ink, 1.5 * s, 10)
			c.draw_circle(hp + Vector2(13.0 * f * s, 0.5 * s), 2.1 * s, ink)
			if nm_low.contains("racoon"):
				c.draw_rect(Rect2(hp.x - 1.0 * s, hp.y - 4.5 * s, 9.5 * s, 4.6 * s), Color("1a1c26", a_col), true)
			c.draw_circle(hp + Vector2(3.8 * f * s, -2.0 * s), 2.6 * s, Color(1, 1, 1, a_col))
			c.draw_circle(hp + Vector2(4.4 * f * s, -2.0 * s), 1.3 * s, ink)
			if nm_low.contains("capybara"):
				# Unbothered Orange Tangerine balanced on Capybara Zen's head!!
				_draw_cel_ellipse(c, hp + Vector2(0.0, -12.5 * s), 5.2 * s, 4.8 * s, Color("ff941c", a_col), ink, 1.6 * s, 10)
				c.draw_circle(hp + Vector2(2.0 * s, -17.2 * s), 2.0 * s, Color("48c848", a_col))
			elif nm_low.contains("aurelion"):
				# Radiant Golden Antlers!
				for sx in [-1.0, 1.0]:
					c.draw_line(hp + Vector2(float(sx) * 4.0 * s, -8.0 * s), hp + Vector2(float(sx) * 11.0 * s, -22.0 * s), Color("ffd43b", a_col), 3.4 * s)
			elif hat == "ears_dog":
				# Cute floppy side beagle/hound ear behind the eye (never blocking the snout!)
				var ear_p := hp + Vector2(-6.2 * f * s, 2.8 * s)
				_draw_cel_ellipse(c, ear_p, 4.8 * s, 8.8 * s, c1.darkened(0.32), ink, 1.8 * s, 10)
				if nm_low.contains("barnaby"):
					# Brass WW1 Aviator Goggles on Captain Barnaby's forehead!!
					c.draw_line(hp + Vector2(-9.0 * f * s, -6.5 * s), hp + Vector2(8.0 * f * s, -6.5 * s), Color("4a2e16", a_col), 2.6 * s)
					_draw_cel_ellipse(c, hp + Vector2(3.0 * f * s, -6.8 * s), 4.2 * s, 3.2 * s, Color("7ceeff", a_col), Color("d89a2c", a_col), 1.6 * s, 10)
			elif hat != "none":
				_draw_hat(c, hat, hp, f, s * 0.92, c1, c2, ink)

		"potato":
			# GLaDOS-Spud: Wired Potato w/ Glowing Aperture Optic!
			_draw_cel_ellipse(c, center, 15.0 * s, 12.2 * s, c1, ink, 2.2 * s, 14)
			c.draw_rect(Rect2(center.x - 9.0 * s, center.y - 14.0 * s, 10.0 * s, 6.0 * s), Color("348c44", a_col), true)
			c.draw_circle(center + Vector2(6.5 * f * s, -1.0 * s), 5.5 * s, ink)
			c.draw_circle(center + Vector2(6.5 * f * s, -1.0 * s), 3.5 * s, Color("ffe048", a_col))

		"flower":
			# Flowey-Grin: 6 Golden Petals + Grinning White Face!
			if not portrait_only:
				c.draw_line(center + Vector2(0.0, 6.0 * s), center + Vector2(0.0, 21.0 * s), Color("3ca83c", a_col), 4.6 * s)
			var fc := center + Vector2(0.0, -4.0 * s if not portrait_only else 0.0)
			for pi in 6:
				var a := float(pi) * TAU / 6.0 + sin(anim_t * 3.0) * 0.1
				_draw_cel_ellipse(c, fc + Vector2(cos(a) * 11.5 * s, sin(a) * 11.5 * s), 5.8 * s, 5.8 * s, c1, ink, 1.8 * s, 10)
			_draw_cel_ellipse(c, fc, 9.5 * s, 9.5 * s, Color(0.99, 0.99, 1.0, a_col), ink, 2.0 * s, 12)
			for ex in [-3.2 * s, 3.2 * s]:
				c.draw_circle(fc + Vector2(float(ex), -2.2 * s), 1.8 * s, ink)
			c.draw_arc(fc + Vector2(0.0, 1.5 * s), 4.6 * s, 0.15, 2.95, 8, ink, 1.8 * s)

		"burlap":
			# Sack-Boyo: Stitched Knitted Doll w/ Button Eyes & Metallic Chest Zipper!
			if not portrait_only:
				_draw_cel_ellipse(c, center + Vector2(0.0, 8.0 * s), 10.5 * s, 11.0 * s, c1, ink, 2.0 * s, 12)
				c.draw_line(center + Vector2(0.0, 0.0), center + Vector2(0.0, 15.0 * s), Color("cfd8e6", a_col), 2.4 * s)
				c.draw_circle(center + Vector2(0.0, 2.0 * s), 2.2 * s, Color("ffd43b", a_col))
			var hp := center + Vector2(0.0, -9.5 * s if not portrait_only else 0.0)
			_draw_cel_ellipse(c, hp, 13.0 * s, 12.2 * s, c1, ink, 2.2 * s, 14)
			c.draw_line(hp + Vector2(0.0, -11.5 * s), hp + Vector2(0.0, -5.0 * s), Color(0.94, 0.90, 0.80, a_col), 1.8 * s)
			for ex in [-4.5 * s, 4.5 * s]:
				c.draw_circle(hp + Vector2(1.5 * f * s + float(ex), -1.0 * s), 3.1 * s, ink)
				c.draw_circle(hp + Vector2(1.5 * f * s + float(ex) - 0.8 * s, -1.8 * s), 0.9 * s, Color(1, 1, 1, a_col))
			c.draw_arc(hp + Vector2(1.5 * f * s, 3.8 * s), 4.2 * s, 0.2, 2.9, 8, ink, 1.8 * s)

		"totoro":
			# Totoro-Fluff: Giant Slate-Gray Forest Spirit w/ Cream Chevron Belly & Leaf Hat!
			_draw_cel_ellipse(c, center + Vector2(0.0, 2.5 * s), 17.5 * s, 19.5 * s, c1, ink, 2.4 * s, 16)
			_draw_cel_ellipse(c, center + Vector2(1.5 * f * s, 7.5 * s), 12.8 * s, 12.2 * s, c2, ink, 1.4 * s, 14)
			for ci in [-5.0, 0.0, 5.0]:
				c.draw_line(center + Vector2((float(ci) - 2.0) * s, 5.5 * s), center + Vector2(float(ci) * s, 3.5 * s), c1.darkened(0.2), 1.8 * s)
				c.draw_line(center + Vector2(float(ci) * s, 3.5 * s), center + Vector2((float(ci) + 2.0) * s, 5.5 * s), c1.darkened(0.2), 1.8 * s)
			_draw_hat(c, "ears_cat", center + Vector2(0.0, -9.0 * s), f, s, c1, c2, ink)
			_draw_hat(c, "leaf", center + Vector2(0.0, -10.5 * s), f, s, c1, c2, ink)
			for ex in [-5.5 * s, 5.5 * s]:
				c.draw_circle(center + Vector2(1.5 * f * s + float(ex), -7.5 * s), 2.8 * s, Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(1.8 * f * s + float(ex), -7.5 * s), 1.4 * s, ink)

		"whale":
			# Moby Cloud Flying Sky Whale!
			var wc := center + Vector2(0.0, 2.0 * s)
			var tail := PackedVector2Array([
				wc + Vector2(-14.0 * f * s, 0.0), wc + Vector2(-24.0 * f * s, -9.0 * s), wc + Vector2(-24.0 * f * s, 6.0 * s),
			])
			c.draw_colored_polygon(tail, c1)
			_draw_cel_ellipse(c, wc, 18.0 * s, 12.5 * s, c1, ink, 2.2 * s, 16)
			c.draw_colored_polygon(_ellipse_pts(wc + Vector2(2.0 * f * s, 5.0 * s), 14.0 * s, 6.0 * s, 10), Color("e6f6ff", a_col))
			c.draw_circle(wc + Vector2(9.5 * f * s, -3.5 * s), 2.6 * s, Color(1, 1, 1, a_col))
			c.draw_circle(wc + Vector2(10.2 * f * s, -3.5 * s), 1.3 * s, ink)
			c.draw_line(wc + Vector2(3.0 * f * s, -12.0 * s), wc + Vector2(3.0 * f * s, -20.0 * s), Color("7ceeff", a_col), 2.6 * s)

		"octopus":
			# Bulbous Octopus Head + Curling Tentacles!
			if not portrait_only:
				for ti in [-10.0, -5.0, 0.0, 5.0, 10.0]:
					var sw := sin(anim_t * 8.0 + float(ti)) * 3.0 * s
					c.draw_line(center + Vector2(float(ti) * s, 4.0 * s), center + Vector2(float(ti) * 1.3 * s + sw, 21.0 * s), ink, 6.2 * s)
					c.draw_line(center + Vector2(float(ti) * s, 4.0 * s), center + Vector2(float(ti) * 1.3 * s + sw, 21.0 * s), c1, 3.8 * s)
			_draw_cel_ellipse(c, center + Vector2(0.0, -6.0 * s if not portrait_only else 0.0), 14.5 * s, 13.0 * s, c1, ink, 2.2 * s, 16)
			for ex in [-4.5 * s, 4.5 * s]:
				c.draw_circle(center + Vector2(2.0 * f * s + float(ex), -5.0 * s if not portrait_only else 0.0), 3.0 * s, Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(2.6 * f * s + float(ex), -5.0 * s if not portrait_only else 0.0), 1.5 * s, ink)
			if hat != "none":
				_draw_hat(c, hat, center + Vector2(0.0, -9.0 * s if not portrait_only else -2.0 * s), f, s, c1, c2, ink)

		"slime":
			# Wobbling Translucent Glossy Slop Ooze!
			var wb := sin(anim_t * 8.0) * 2.0 * s
			_draw_cel_ellipse(c, center + Vector2(0.0, 6.0 * s), 17.5 * s + wb, 14.5 * s - wb * 0.6, c1, ink, 2.2 * s, 16)
			c.draw_circle(center + Vector2(-6.5 * s, 2.0 * s), 3.2 * s, Color(1, 1, 1, 0.45 * a_col))
			for ex in [-4.8 * s, 4.8 * s]:
				c.draw_circle(center + Vector2(2.0 * f * s + float(ex), 3.0 * s), 3.2 * s, Color(1, 1, 1, a_col))
				c.draw_circle(center + Vector2(2.6 * f * s + float(ex), 3.0 * s), 1.6 * s, ink)

		"mushroom":
			# Toadstool Tim: Huge Spotted Mushroom Cap + Vest!
			if not portrait_only:
				_draw_cel_ellipse(c, center + Vector2(0.0, 9.0 * s), 10.5 * s, 9.5 * s, Color("2e64d8", a_col), ink, 2.0 * s, 12)
			var hp := center + Vector2(0.0, -3.5 * s if not portrait_only else 4.0 * s)
			_draw_cel_ellipse(c, hp + Vector2(0.0, -9.5 * s), 16.5 * s, 12.2 * s, Color(0.98, 0.96, 0.92, a_col), ink, 2.2 * s, 16)
			c.draw_circle(hp + Vector2(-8.0 * s, -12.0 * s), 4.5 * s, c2)
			c.draw_circle(hp + Vector2(8.0 * s, -12.0 * s), 4.5 * s, c2)
			c.draw_circle(hp + Vector2(0.0, -16.0 * s), 4.2 * s, c2)
			_draw_cel_ellipse(c, hp, 9.8 * s, 8.2 * s, Color(SKIN_LIGHT.r, SKIN_LIGHT.g, SKIN_LIGHT.b, a_col), ink, 2.0 * s, 12)
			for ex in [-3.2 * s, 3.2 * s]:
				c.draw_colored_polygon(_ellipse_pts(hp + Vector2(1.5 * f * s + float(ex), -1.0 * s), 1.6 * s, 3.2 * s, 8), ink)

		"robot_dome":
			# R2-Goober / Wall-Beep / Bender-Bot / Astro-Botto / DJ Turntable!
			if nm_low.contains("astro"):
				if not portrait_only:
					_draw_cel_ellipse(c, center + Vector2(0.0, 8.5 * s), 9.5 * s, 9.5 * s, c1, ink, 2.0 * s, 12)
					c.draw_circle(center + Vector2(-5.5 * s, 20.5 * s), 4.5 * s, c2)
					c.draw_circle(center + Vector2(5.5 * s, 20.5 * s), 4.5 * s, c2)
				var hp := center + Vector2(0.0, -8.5 * s if not portrait_only else 0.0)
				_draw_cel_ellipse(c, hp, 13.8 * s, 12.2 * s, c1, ink, 2.2 * s, 14)
				_draw_cel_ellipse(c, hp + Vector2(2.2 * f * s, 0.0), 10.2 * s, 7.6 * s, Color("141826", a_col), ink, 1.4 * s, 12)
				for ex in [-3.4 * s, 3.8 * s]:
					c.draw_circle(hp + Vector2(2.4 * f * s + float(ex), -0.5 * s), 2.5 * s, Color("4cf2ff", a_col))
			elif nm_low.contains("r2-"):
				var rb := Rect2(center + Vector2(-12.5 * s, -4.0 * s), Vector2(25.0 * s, 21.0 * s))
				_draw_cel_ellipse(c, center + Vector2(0.0, -4.0 * s), 12.5 * s, 11.5 * s, Color("cfd8e8", a_col), ink, 2.2 * s, 14)
				c.draw_rect(rb.grow(2.0 * s), ink, true)
				c.draw_rect(rb, c1, true)
				c.draw_rect(Rect2(rb.position + Vector2(4.0 * s, 3.0 * s), Vector2(17.0 * s, 4.0 * s)), c2, true)
				c.draw_circle(center + Vector2(4.0 * f * s, -8.5 * s), 3.2 * s, ink)
				c.draw_circle(center + Vector2(4.0 * f * s, -8.5 * s), 1.6 * s, Color("ff3b38", a_col))
			elif nm_low.contains("turntable"):
				var tr_d := Rect2(center + Vector2(-18.0 * s, -12.0 * s), Vector2(36.0 * s, 24.0 * s))
				c.draw_rect(tr_d.grow(2.2 * s), ink, true)
				c.draw_rect(tr_d, c1, true)
				for vx in [-9.0 * s, 9.0 * s]:
					c.draw_circle(center + Vector2(float(vx), 0.0), 7.5 * s, ink)
					c.draw_circle(center + Vector2(float(vx), 0.0), 3.0 * s, c2)
			else:
				# Bender / Wall-Beep
				var bb := Rect2(center + Vector2(-11.5 * s, -8.0 * s), Vector2(23.0 * s, 22.0 * s))
				c.draw_rect(bb.grow(2.2 * s), ink, true)
				c.draw_rect(bb, c1, true)
				_draw_cel_ellipse(c, center + Vector2(2.0 * f * s, -10.5 * s), 11.0 * s, 5.5 * s, Color("141826", a_col), ink, 2.0 * s, 12)
				for ex in [-3.8 * s, 3.8 * s]:
					c.draw_circle(center + Vector2(2.0 * f * s + float(ex), -10.5 * s), 3.0 * s, Color("fff088", a_col))
					c.draw_circle(center + Vector2(2.5 * f * s + float(ex), -10.5 * s), 1.2 * s, ink)
				_draw_hat(c, "antenna", center + Vector2(0.0, -8.0 * s), f, s, c1, c2, ink)

		"critter_iconic":
			# Peekachu / Yosho / Froggerton / Pepe / Wizard Frog / Kermit / Slippy!
			var is_pika := nm_low.contains("peekachu")
			var is_yosho := nm_low.contains("yosho")
			var pc := center + Vector2(0.0, 2.0 * s if not portrait_only else 0.0)
			if is_pika:
				# Zigzag Lightning Tail!
				if not portrait_only:
					var lt := PackedVector2Array([
						pc + Vector2(-9.0 * f * s, 9.0 * s), pc + Vector2(-18.0 * f * s, 2.0 * s),
						pc + Vector2(-14.0 * f * s, -2.0 * s), pc + Vector2(-24.0 * f * s, -11.0 * s),
					])
					c.draw_polyline(lt, ink, 6.2 * s)
					c.draw_polyline(lt, c1, 3.6 * s)
					_draw_cel_ellipse(c, pc + Vector2(0.0, 7.0 * s), 11.5 * s, 11.2 * s, c1, ink, 2.2 * s, 14)
				var hp := pc + Vector2(0.0, -8.5 * s if not portrait_only else 0.0)
				_draw_hat(c, "ears_long", hp, f, s, c1, ink, ink)
				_draw_cel_ellipse(c, hp, 11.5 * s, 10.5 * s, c1, ink, 2.2 * s, 14)
				c.draw_circle(hp + Vector2(-2.5 * f * s, 3.0 * s), 3.0 * s, Color("ee2c2c", a_col))
				c.draw_circle(hp + Vector2(8.8 * f * s, 3.0 * s), 3.0 * s, Color("ee2c2c", a_col))
				for ex in [-2.6 * s, 4.4 * s]:
					c.draw_circle(hp + Vector2(2.0 * f * s + float(ex), -1.5 * s), 2.3 * s, ink)
					c.draw_circle(hp + Vector2(1.6 * f * s + float(ex), -2.2 * s), 0.9 * s, Color(1, 1, 1, a_col))
			elif is_yosho:
				if not portrait_only:
					_draw_cel_ellipse(c, pc + Vector2(-9.0 * f * s, 4.0 * s), 7.5 * s, 8.5 * s, c2, ink, 2.0 * s, 10)
					_draw_cel_ellipse(c, pc + Vector2(0.0, 7.0 * s), 11.0 * s, 11.5 * s, c1, ink, 2.2 * s, 14)
				var hp := pc + Vector2(1.0 * f * s, -9.5 * s if not portrait_only else 0.0)
				_draw_cel_ellipse(c, hp, 10.0 * s, 9.5 * s, c1, ink, 2.0 * s, 12)
				# Giant iconic green dino nose!
				_draw_cel_ellipse(c, hp + Vector2(10.5 * f * s, 1.5 * s), 8.2 * s, 6.8 * s, c1, ink, 2.0 * s, 12)
				c.draw_colored_polygon(_ellipse_pts(hp + Vector2(2.0 * f * s, -7.5 * s), 4.5 * s, 5.2 * s, 10), Color(1, 1, 1, a_col))
				c.draw_circle(hp + Vector2(3.2 * f * s, -7.5 * s), 1.8 * s, ink)
			else:
				# Iconic Frog w/ Twin Raised Eyes on top of head!
				if not portrait_only:
					_draw_cel_ellipse(c, pc + Vector2(0.0, 8.5 * s), 12.2 * s, 10.5 * s, c2 if nm_low.contains("wizard") else c1, ink, 2.0 * s, 14)
				var hp := pc + Vector2(0.0, -6.5 * s if not portrait_only else 2.0 * s)
				_draw_cel_ellipse(c, hp, 13.5 * s, 9.5 * s, c1, ink, 2.2 * s, 14)
				for ex in [-5.8 * s, 5.8 * s]:
					var ep := hp + Vector2(1.5 * f * s + float(ex), -8.5 * s)
					_draw_cel_ellipse(c, ep, 4.6 * s, 4.6 * s, Color(1, 1, 1, a_col), ink, 1.8 * s, 10)
					c.draw_circle(ep + Vector2(1.0 * f * s, 0.0), 2.0 * s, ink)
				c.draw_arc(hp + Vector2(1.5 * f * s, 1.5 * s), 7.0 * s, 0.15, 2.95, 10, Color("c83448", a_col) if nm_low.contains("pepe") else ink, 2.2 * s)
				if hat != "none":
					_draw_hat(c, hat, hp + Vector2(0.0, -3.5 * s), f, s, c1, c2, ink)

		"cup":
			# Cup-Bro w/ Bendy Red-Striped Straw OR Q-Bort w/ Tubular Snout!
			var is_cup := nm_low.contains("cup")
			if is_cup:
				if not portrait_only:
					_draw_cel_ellipse(c, center + Vector2(0.0, 9.5 * s), 8.5 * s, 9.0 * s, Color("1a1c24", a_col), ink, 2.0 * s, 12)
					c.draw_rect(Rect2(center.x - 8.5 * s, center.y + 10.0 * s, 17.0 * s, 6.0 * s), c2, true)
				var hp := center + Vector2(0.0, -7.5 * s if not portrait_only else 1.5 * s)
				c.draw_line(hp + Vector2(-4.0 * f * s, -8.0 * s), hp + Vector2(-9.0 * f * s, -21.0 * s), c2, 4.2 * s)
				c.draw_arc(hp + Vector2(-11.0 * f * s, 0.0), 5.5 * s, 0.0, TAU, 10, ink, 3.6 * s)
				_draw_cel_ellipse(c, hp, 12.2 * s, 10.5 * s, Color(0.98, 0.98, 1.0, a_col), ink, 2.2 * s, 14)
				for ex in [-3.2 * s, 3.8 * s]:
					c.draw_colored_polygon(_ellipse_pts(hp + Vector2(2.5 * f * s + float(ex), -1.0 * s), 2.8 * s, 4.2 * s, 8), Color(1, 1, 1, a_col))
					c.draw_circle(hp + Vector2(3.2 * f * s + float(ex), -1.0 * s), 1.6 * s, ink)
			else:
				# Q-Bort!
				_draw_cel_ellipse(c, center, 13.5 * s, 13.0 * s, c1, ink, 2.2 * s, 14)
				c.draw_line(center + Vector2(7.0 * f * s, 1.0 * s), center + Vector2(19.0 * f * s, 4.0 * s), ink, 8.8 * s)
				c.draw_line(center + Vector2(7.0 * f * s, 1.0 * s), center + Vector2(18.5 * f * s, 3.8 * s), c1, 5.8 * s)
				c.draw_circle(center + Vector2(19.0 * f * s, 4.0 * s), 3.4 * s, ink)
				for ex in [-2.0 * s, 4.5 * s]:
					c.draw_circle(center + Vector2(float(ex), -5.0 * s), 3.0 * s, Color(1, 1, 1, a_col))
					c.draw_circle(center + Vector2(float(ex) + 0.8 * f * s, -5.0 * s), 1.4 * s, ink)

		"tree":
			# Groot-Twig: Wooden Bark Crown & Sprouting Leaves!
			if not portrait_only:
				var tr_b := Rect2(center + Vector2(-9.5 * s, -3.0 * s), Vector2(19.0 * s, 21.0 * s))
				c.draw_rect(tr_b.grow(2.0 * s), ink, true)
				c.draw_rect(tr_b, c1, true)
			var hp := center + Vector2(0.0, -11.0 * s if not portrait_only else 1.0 * s)
			var crown := PackedVector2Array([
				hp + Vector2(-11.0 * s, 9.0 * s), hp + Vector2(-12.5 * s, -12.0 * s),
				hp + Vector2(-6.0 * s, -6.0 * s), hp + Vector2(0.0, -16.0 * s),
				hp + Vector2(6.0 * s, -6.0 * s), hp + Vector2(12.5 * s, -12.0 * s), hp + Vector2(11.0 * s, 9.0 * s),
			])
			c.draw_colored_polygon(crown, c1)
			c.draw_polyline(crown, ink, 2.0 * s)
			c.draw_circle(hp + Vector2(7.5 * s, -11.0 * s), 4.0 * s, c2)
			for ex in [-4.0 * s, 4.0 * s]:
				c.draw_circle(hp + Vector2(float(ex), 0.0), 2.4 * s, ink)
				c.draw_circle(hp + Vector2(float(ex) - 0.6 * s, -0.6 * s), 0.9 * s, Color(1, 1, 1, a_col))

		"nyan":
			# Nyan Pop-Cat: Rainbow Trail + Pink Frosted Pop-Tart + Gray Cat Head!
			if not portrait_only:
				var cols := [Color("ff3b38"), Color("ff9c24"), Color("ffe838"), Color("44d858"), Color("3a9eff")]
				for ri in cols.size():
					c.draw_line(center + Vector2(-14.0 * f * s, (-6.0 + float(ri) * 3.0) * s), center + Vector2(-28.0 * f * s, (-6.0 + float(ri) * 3.0 + sin(anim_t * 10.0) * 2.0) * s), cols[ri], 3.0 * s)
			var pt := Rect2(center + Vector2(-14.5 * s, -10.5 * s), Vector2(26.0 * s, 21.0 * s))
			c.draw_rect(pt.grow(2.2 * s), ink, true)
			c.draw_rect(pt, Color("f0c888", a_col), true)
			c.draw_rect(pt.grow(-2.8 * s), c1, true)
			c.draw_circle(pt.position + Vector2(6.0 * s, 6.0 * s), 1.6 * s, Color("ff3b88", a_col))
			c.draw_circle(pt.position + Vector2(12.0 * s, 14.0 * s), 1.6 * s, Color("3ce8ff", a_col))
			var ch := center + Vector2(10.5 * f * s, 0.0)
			_draw_hat(c, "ears_cat", ch, f, s * 0.78, c2, c1, ink)
			_draw_cel_ellipse(c, ch, 8.8 * s, 7.6 * s, c2, ink, 2.0 * s, 12)
			for ex in [-2.6 * s, 3.0 * s]:
				c.draw_circle(ch + Vector2(float(ex), -1.0 * s), 1.6 * s, ink)


# ==============================================================================
# CEL-SHADING PRIMITIVE, HATS & WEAPONS
# ==============================================================================

static var _cel_idx_cache: Dictionary = {}


static func _cel_ellipse_indices(segs: int) -> PackedInt32Array:
	if _cel_idx_cache.has(segs):
		return _cel_idx_cache[segs]
	# 4 layered triangle fans (ink, shadow, cel-lit, specular) packed into ONE Vulkan draw call!
	var s_spec := 8
	var total_tris := segs * 3 + s_spec
	var idx := PackedInt32Array()
	idx.resize(total_tris * 3)
	var p := 0
	var base := 0
	for layer in 4:
		var n := s_spec if layer == 3 else segs
		for i in n:
			idx[p] = base
			idx[p + 1] = base + 1 + i
			idx[p + 2] = base + 1 + ((i + 1) % n)
			p += 3
		base += n + 1
	_cel_idx_cache[segs] = idx
	return idx


static func _draw_cel_ellipse(c: CanvasItem, center: Vector2, rx: float, ry: float, col: Color, ink: Color, bw: float, segs: int = 14) -> void:
	# Packs all 4 cel-shaded ellipse layers (ink + shadow + lit face + specular glint) into ONE single Vulkan draw call!
	var unit: PackedVector2Array
	if _ellipse_unit_cache.has(segs):
		unit = _ellipse_unit_cache[segs]
	else:
		unit = PackedVector2Array()
		unit.resize(segs)
		for i in segs:
			var a := float(i) * TAU / float(segs)
			unit[i] = Vector2(cos(a), sin(a))
		_ellipse_unit_cache[segs] = unit
	var unit8: PackedVector2Array
	if _ellipse_unit_cache.has(8):
		unit8 = _ellipse_unit_cache[8]
	else:
		unit8 = PackedVector2Array()
		unit8.resize(8)
		for i in 8:
			var a := float(i) * TAU / 8.0
			unit8[i] = Vector2(cos(a), sin(a))
		_ellipse_unit_cache[8] = unit8

	var total_v := (segs + 1) * 3 + 9
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.resize(total_v)
	cols.resize(total_v)
	var shade_col := col.darkened(0.18)
	var spec_col := Color(1.0, 1.0, 1.0, 0.34 * col.a)

	# Layer 0: Ink Outline
	var o := 0
	pts[o] = center; cols[o] = ink; o += 1
	var irx := rx + bw; var iry := ry + bw
	for i in segs:
		var u := unit[i]
		pts[o] = Vector2(center.x + u.x * irx, center.y + u.y * iry)
		cols[o] = ink; o += 1
	# Layer 1: Cel Shadow Base
	pts[o] = center; cols[o] = shade_col; o += 1
	for i in segs:
		var u := unit[i]
		pts[o] = Vector2(center.x + u.x * rx, center.y + u.y * ry)
		cols[o] = shade_col; o += 1
	# Layer 2: Sunlit Top-Left Cel Face
	var lc := Vector2(center.x - rx * 0.08, center.y - ry * 0.10)
	var lrx := rx * 0.88; var lry := ry * 0.86
	pts[o] = lc; cols[o] = col; o += 1
	for i in segs:
		var u := unit[i]
		pts[o] = Vector2(lc.x + u.x * lrx, lc.y + u.y * lry)
		cols[o] = col; o += 1
	# Layer 3: Specular Rim Glint
	var sc := Vector2(center.x - rx * 0.34, center.y - ry * 0.36)
	var srx := rx * 0.24; var sry := ry * 0.18
	pts[o] = sc; cols[o] = spec_col; o += 1
	for i in 8:
		var u := unit8[i]
		pts[o] = Vector2(sc.x + u.x * srx, sc.y + u.y * sry)
		cols[o] = spec_col; o += 1

	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _cel_ellipse_indices(segs), pts, cols)


static func _draw_hat(c: CanvasItem, hat: String, head: Vector2, facing: float, s: float, c1: Color, c2: Color, ink: Color) -> void:
	var f := 1.0 if facing >= 0.0 else -1.0
	match hat:
		"cap":
			var top := head + Vector2(0.0, -9.5 * s)
			c.draw_colored_polygon(_ellipse_pts(top, 13.2 * s, 6.0 * s, 12), ink)
			c.draw_colored_polygon(_ellipse_pts(top, 11.2 * s, 4.5 * s, 12), c1.darkened(0.05))
			var brim := PackedVector2Array([
				top + Vector2(-2.0 * f * s, 0.5 * s), top + Vector2(17.5 * f * s, 1.5 * s),
				top + Vector2(15.0 * f * s, 4.8 * s), top + Vector2(-2.0 * f * s, 3.8 * s),
			])
			c.draw_colored_polygon(brim, ink)
			c.draw_line(top + Vector2(0.0, 2.2 * s), top + Vector2(15.0 * f * s, 2.7 * s), c1.lightened(0.12), 2.5 * s)
			c.draw_circle(top + Vector2(3.5 * f * s, -1.0 * s), 3.2 * s, Color(1, 1, 1, c1.a))
		"crown":
			var b := head + Vector2(0.0, -11.0 * s)
			var pts := PackedVector2Array([
				b + Vector2(-9.5 * s, 2.0 * s), b + Vector2(-11.0 * s, -9.5 * s), b + Vector2(-4.5 * s, -3.5 * s),
				b + Vector2(0.0, -12.0 * s), b + Vector2(4.5 * s, -3.5 * s), b + Vector2(11.0 * s, -9.5 * s), b + Vector2(9.5 * s, 2.0 * s),
			])
			c.draw_colored_polygon(pts, Color("ffd43b", c1.a))
			c.draw_polyline(pts, ink, 2.0 * s)
			c.draw_circle(b + Vector2(0.0, -3.0 * s), 2.3 * s, Color("e83858", c1.a))
		"spiky":
			var b := head + Vector2(0.0, -9.0 * s)
			for ang in [-2.35, -1.9, -1.45, -1.0]:
				var a: float = float(ang) if f > 0.0 else (-PI - float(ang))
				var dir := Vector2(cos(a), sin(a))
				var perp := Vector2(-dir.y, dir.x)
				c.draw_colored_polygon(PackedVector2Array([b + perp * 4.2 * s, b + dir * 15.8 * s, b - perp * 4.2 * s]), ink)
				c.draw_colored_polygon(PackedVector2Array([b + perp * 2.8 * s, b + dir * 13.2 * s, b - perp * 2.8 * s]), c2 if c1.v < 0.25 else c1)
		"visor":
			var v := head + Vector2(4.5 * f * s, -2.0 * s)
			var r := Rect2(v - Vector2(8.0 * s, 3.6 * s), Vector2(16.0 * s, 7.2 * s))
			c.draw_rect(r.grow(1.8 * s), ink, true)
			c.draw_rect(r, Color("4cf2ff", c1.a), true)
			c.draw_line(r.position + Vector2(2.0 * s, 2.0 * s), r.position + Vector2(10.5 * s, 2.0 * s), Color(1, 1, 1, c1.a), 1.6 * s)
		"ears_fox", "ears_cat":
			var tall_k := 1.25 if hat == "ears_fox" else 0.92
			for sx in [-1.0, 1.0]:
				var b := head + Vector2(float(sx) * 7.2 * s, -8.5 * s)
				var tip := b + Vector2(float(sx) * 4.8 * s, -12.0 * tall_k * s)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-4.5 * s, 3.0 * s), tip, b + Vector2(4.5 * s, 3.0 * s)]), ink)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-2.8 * s, 2.0 * s), tip + Vector2(0.0, 3.0 * s), b + Vector2(2.8 * s, 2.0 * s)]), c1)
				c.draw_circle(b + Vector2(float(sx) * 1.4 * s, -2.2 * s), 2.0 * s, c2)
		"ears_dog":
			for sx in [-1.0, 1.0]:
				var p := head + Vector2(float(sx) * 11.2 * s, 2.5 * s)
				c.draw_colored_polygon(_ellipse_pts(p, 5.0 * s, 9.2 * s, 10), ink)
				c.draw_colored_polygon(_ellipse_pts(p, 3.4 * s, 7.4 * s, 10), c2)
		"ears_long":
			for sx in [-1.0, 1.0]:
				var b := head + Vector2(float(sx) * 5.8 * s, -9.5 * s)
				var tip := b + Vector2(float(sx) * 8.0 * s, -16.5 * s)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-3.8 * s, 2.0 * s), tip, b + Vector2(3.8 * s, 2.0 * s)]), ink)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-2.2 * s, 1.0 * s), tip.lerp(b, 0.28), b + Vector2(2.2 * s, 1.0 * s)]), c1)
		"hood":
			var pts := PackedVector2Array([
				head + Vector2(-12.5 * f * s, -5.0 * s), head + Vector2(-20.5 * f * s, -11.0 * s),
				head + Vector2(-2.5 * f * s, -14.2 * s), head + Vector2(10.0 * f * s, -8.5 * s),
			])
			c.draw_colored_polygon(pts, c1.darkened(0.08))
			c.draw_polyline(pts, ink, 2.0 * s)
		"bandana":
			var r := Rect2(head + Vector2(-12.0 * s, -9.2 * s), Vector2(24.0 * s, 4.8 * s))
			c.draw_rect(r.grow(1.4 * s), ink, true)
			c.draw_rect(r, c2, true)
			c.draw_colored_polygon(PackedVector2Array([
				head + Vector2(-11.5 * f * s, -6.8 * s), head + Vector2(-21.5 * f * s, -3.5 * s), head + Vector2(-19.5 * f * s, -9.2 * s),
			]), c2)
		"horns":
			for sx in [-1.0, 1.0]:
				var b := head + Vector2(float(sx) * 8.2 * s, -8.5 * s)
				var tip := b + Vector2(float(sx) * 9.0 * s, -11.0 * s)
				var h := PackedVector2Array([b + Vector2(-3.4 * s, 3.0 * s), tip, b + Vector2(3.4 * s, 1.0 * s)])
				c.draw_colored_polygon(h, Color("f6ebd0", c1.a))
				c.draw_polyline(h, ink, 1.8 * s)
		"wizard":
			var b := head + Vector2(0.0, -9.5 * s)
			c.draw_colored_polygon(_ellipse_pts(b, 16.5 * s, 4.4 * s, 12), ink)
			c.draw_colored_polygon(_ellipse_pts(b, 14.5 * s, 3.2 * s, 12), c2)
			var cone := PackedVector2Array([b + Vector2(-9.8 * s, 0.0), b + Vector2(-3.0 * f * s, -19.5 * s), b + Vector2(9.8 * s, 0.0)])
			c.draw_colored_polygon(cone, c2)
			c.draw_polyline(cone, ink, 2.0 * s)
			c.draw_circle(b + Vector2(0.0, -6.8 * s), 2.3 * s, Color("ffe866", c1.a))
		"tophat":
			var b := head + Vector2(0.0, -10.0 * s)
			c.draw_rect(Rect2(b + Vector2(-14.0 * s, -2.5 * s), Vector2(28.0 * s, 4.5 * s)), ink, true)
			c.draw_rect(Rect2(b + Vector2(-9.2 * s, -17.0 * s), Vector2(18.4 * s, 15.5 * s)), ink, true)
			c.draw_rect(Rect2(b + Vector2(-7.5 * s, -15.0 * s), Vector2(15.0 * s, 12.2 * s)), Color("262a38", c1.a), true)
			c.draw_rect(Rect2(b + Vector2(-7.5 * s, -5.6 * s), Vector2(15.0 * s, 2.8 * s)), c2, true)
		"halo":
			c.draw_polyline(_ellipse_pts(head + Vector2(0.0, -17.0 * s), 11.2 * s, 3.6 * s, 14, true), Color("ffe45c", c1.a), 3.0 * s)
		"antenna":
			var b := head + Vector2(0.0, -11.5 * s)
			c.draw_line(b, b + Vector2(0.0, -10.5 * s), ink, 2.4 * s)
			c.draw_circle(b + Vector2(0.0, -11.5 * s), 4.2 * s, ink)
			c.draw_circle(b + Vector2(0.0, -11.5 * s), 2.8 * s, c2)
		"leaf":
			var b := head + Vector2(0.0, -11.5 * s)
			c.draw_line(b, b + Vector2(2.0 * f * s, -8.0 * s), Color("3c8832", c1.a), 2.4 * s)
			c.draw_colored_polygon(_ellipse_pts(b + Vector2(6.5 * f * s, -10.0 * s), 6.2 * s, 3.4 * s, 10), Color("58d84c", c1.a))
		"vader":
			var b := head + Vector2(0.0, -1.5 * s)
			var pts := PackedVector2Array([
				b + Vector2(-15.5 * s, 7.5 * s), b + Vector2(-12.2 * s, -11.5 * s),
				b + Vector2(0.0, -15.2 * s), b + Vector2(12.2 * s, -11.5 * s), b + Vector2(15.5 * s, 7.5 * s),
			])
			c.draw_colored_polygon(pts, Color("171922", c1.a))
			c.draw_polyline(pts, Color("56607a", c1.a), 2.0 * s)
			c.draw_line(b + Vector2(-5.5 * s, 3.5 * s), b + Vector2(5.5 * s, 3.5 * s), Color("7c8aa4", c1.a), 2.4 * s)
		"helmet":
			var b := head + Vector2(0.0, -4.0 * s)
			var pts := _ellipse_pts(b + Vector2(0.0, -4.8 * s), 13.8 * s, 9.2 * s, 12)
			c.draw_colored_polygon(pts, c1.darkened(0.12))
			c.draw_polyline(pts, ink, 2.0 * s)
			c.draw_rect(Rect2(b + Vector2(-2.8 * s, -13.5 * s), Vector2(5.6 * s, 7.6 * s)), c2, true)
		"afro":
			var b := head + Vector2(0.0, -8.5 * s)
			for off in [Vector2(-9.5, -1.0), Vector2(9.5, -1.0), Vector2(-5.8, -7.8), Vector2(5.8, -7.8), Vector2(0.0, -10.2)]:
				c.draw_circle(b + (off as Vector2) * s, 8.2 * s, ink)
			for off2 in [Vector2(-9.5, -1.0), Vector2(9.5, -1.0), Vector2(-5.8, -7.8), Vector2(5.8, -7.8), Vector2(0.0, -10.2)]:
				c.draw_circle(b + (off2 as Vector2) * s, 6.4 * s, c2)


static func _draw_weapon(c: CanvasItem, weapon: String, hand: Vector2, facing: float, angle: float, s: float, accent: Color) -> void:
	var f := 1.0 if facing >= 0.0 else -1.0
	var dir := Vector2(cos(angle) * f, sin(angle))
	var perp := Vector2(-dir.y, dir.x)
	var ink := Color(INK_BASE.r, INK_BASE.g, INK_BASE.b, accent.a)
	match weapon:
		"sword":
			var tip := hand + dir * 32.0 * s
			c.draw_line(hand - perp * 6.8 * s, hand + perp * 6.8 * s, Color("ffd23f", accent.a), 4.2 * s)
			c.draw_line(hand, tip, ink, 7.6 * s)
			c.draw_line(hand + dir * 2.0 * s, tip - dir * 1.5 * s, Color("e8f2ff", accent.a), 4.4 * s)
		"saber":
			var tip := hand + dir * 36.0 * s
			c.draw_line(hand - dir * 5.5 * s, hand + dir * 3.8 * s, Color("444b5a", accent.a), 5.2 * s)
			c.draw_line(hand + dir * 3.0 * s, tip, Color(accent.r, accent.g, accent.b, 0.56 * accent.a), 11.2 * s)
			c.draw_line(hand + dir * 3.0 * s, tip, Color(1, 1, 1, accent.a), 4.0 * s)
		"hammer":
			var tip := hand + dir * 24.0 * s
			c.draw_line(hand, tip, Color("8a552c", accent.a), 4.2 * s)
			var h0 := tip - perp * 10.0 * s
			var h1 := tip + perp * 10.0 * s
			c.draw_line(h0, h1, ink, 13.5 * s)
			c.draw_line(h0, h1, accent, 9.4 * s)
		"wand":
			var tip := hand + dir * 26.0 * s
			c.draw_line(hand, tip, Color("8a52c8", accent.a), 3.6 * s)
			c.draw_circle(tip, 6.2 * s, Color("ffe866", accent.a))
			c.draw_circle(tip, 3.2 * s, Color(1, 1, 1, accent.a))
		"blaster":
			var tip := hand + dir * 18.0 * s
			c.draw_line(hand, tip, ink, 9.4 * s)
			c.draw_line(hand + dir * 1.5 * s, tip - dir * 1.0 * s, Color("66748c", accent.a), 5.8 * s)
			c.draw_circle(tip, 3.6 * s, accent)
		"wrench":
			var tip := hand + dir * 24.0 * s
			c.draw_line(hand, tip, ink, 6.4 * s)
			c.draw_line(hand, tip, Color("cfd8e6", accent.a), 3.6 * s)
			c.draw_circle(tip, 6.2 * s, Color("cfd8e6", accent.a))
			c.draw_circle(tip + dir * 2.8 * s, 3.0 * s, ink)
		"shield":
			var sc := hand + dir * 8.0 * s
			c.draw_circle(sc, 13.0 * s, ink)
			c.draw_circle(sc, 10.4 * s, accent)
			c.draw_circle(sc, 5.2 * s, Color("ffe055", accent.a))
		"pan":
			var tip := hand + dir * 17.0 * s
			c.draw_line(hand, tip, Color("2e323c", accent.a), 3.8 * s)
			c.draw_circle(tip + dir * 4.8 * s, 9.4 * s, ink)
			c.draw_circle(tip + dir * 4.8 * s, 7.0 * s, Color("484f60", accent.a))
		"guitar":
			var tip := hand + dir * 28.0 * s
			c.draw_line(hand, tip, Color("6a4424", accent.a), 4.0 * s)
			c.draw_circle(hand + dir * 7.8 * s, 10.4 * s, ink)
			c.draw_circle(hand + dir * 7.8 * s, 8.2 * s, accent)
			c.draw_circle(hand + dir * 7.8 * s, 3.0 * s, Color("241a12", accent.a))
		"club":
			var tip := hand + dir * 26.0 * s
			c.draw_line(hand, tip, ink, 9.0 * s)
			c.draw_line(hand, tip, Color("b47c3c", accent.a), 5.8 * s)
		"homerun":
			var tip := hand + dir * 38.0 * s
			c.draw_line(hand, tip, ink, 11.0 * s)
			c.draw_line(hand, tip, Color("ffe066", accent.a), 7.2 * s)
			c.draw_circle(tip, 5.8 * s, Color(1, 1, 1, accent.a))
		"beam_sword":
			var tip := hand + dir * (44.0 * s)
			c.draw_line(hand, hand + dir * (10.0 * s), Color("3c4660", accent.a), 6.5 * s)
			c.draw_line(hand + dir * (9.0 * s), tip, Color(0.35, 0.94, 1.0, 0.42 * accent.a), 14.0 * s)
			c.draw_line(hand + dir * (9.0 * s), tip, Color("7ceeff", accent.a), 7.5 * s)
			c.draw_line(hand + dir * (9.0 * s), tip, Color(1, 1, 1, accent.a), 3.2 * s)
		"gold_hammer":
			var tip := hand + dir * (34.0 * s)
			c.draw_line(hand, tip, ink, 7.0 * s)
			c.draw_line(hand, tip, Color("d89a38", accent.a), 4.2 * s)
			var h_perp := Vector2(-dir.y, dir.x)
			c.draw_line(tip - h_perp * (13.0 * s), tip + h_perp * (13.0 * s), ink, 17.5 * s)
			c.draw_line(tip - h_perp * (11.0 * s), tip + h_perp * (11.0 * s), Color("ffd43b", accent.a), 13.0 * s)
			c.draw_line(tip - h_perp * (4.0 * s), tip + h_perp * (4.0 * s), Color("ff4448", accent.a), 13.0 * s)
		"ray_gun":
			var tip := hand + dir * (24.0 * s)
			c.draw_line(hand, tip, ink, 10.5 * s)
			c.draw_line(hand + dir * 2.0 * s, tip - dir * 1.5 * s, Color("c8d4e8", accent.a), 6.5 * s)
			c.draw_line(hand + dir * 6.0 * s, tip - dir * 4.0 * s, Color("38e868", accent.a), 3.0 * s)
			c.draw_circle(tip, 5.2 * s, Color("64ff88", accent.a))
			c.draw_circle(tip, 2.4 * s, Color.WHITE)
		"fire_flower":
			var tip := hand + dir * (16.0 * s)
			c.draw_line(hand, tip, Color("38b848", accent.a), 4.0 * s)
			c.draw_circle(tip, 11.5 * s, ink)
			c.draw_circle(tip, 9.5 * s, Color("ff4428", accent.a))
			c.draw_circle(tip, 6.2 * s, Color("ffbe28", accent.a))
			c.draw_circle(tip, 3.2 * s, Color(1, 1, 1, accent.a))


# ==============================================================================
# SLASHES, ITEMS, ASSISTS, PROJECTILES, VFX & MASTER SLOP HAND
# ==============================================================================

static func _draw_slash_crescent(c: CanvasItem, pos: Vector2, off: Vector2, rad: float, mdir: String, facing: float, meteor: bool, sweet: bool, pcol: Color, elec: bool = false) -> void:
	var hb_p := pos + off
	var col := pcol.lightened(0.24)
	if elec:
		col = Color("64e8ff")
	elif meteor:
		col = Color("ff581a")
	elif sweet:
		col = Color("ffe855")
	# Outer soft Smash impact glow!
	c.draw_circle(hb_p, rad * 0.96, Color(col.r, col.g, col.b, 0.20))
	var a0 := -1.28
	var a1 := 1.28
	match mdir:
		"up":
			a0 = -PI + 0.28
			a1 = -0.28
		"down":
			a0 = 0.28
			a1 = PI - 0.28
		"back":
			if facing > 0.0:
				a0 = PI - 1.32
				a1 = PI + 1.32
			else:
				a0 = -1.32
				a1 = 1.32
		_:
			if facing < 0.0:
				a0 = PI - 1.32
				a1 = PI + 1.32
	var segs := 16
	var glow_out := PackedVector2Array()
	var outer := PackedVector2Array()
	var mid_c := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in segs + 1:
		var k := float(i) / float(segs)
		var ang := lerpf(a0, a1, k)
		var thick := sin(k * PI)
		var r_glow := rad * (1.02 + 0.34 * thick)
		var r_out := rad * (0.94 + 0.26 * thick)
		var r_mid := rad * (0.91 + 0.08 * thick)
		var r_in := rad * (0.86 - 0.52 * thick)
		var dv := Vector2(cos(ang), sin(ang))
		glow_out.append(hb_p + dv * r_glow)
		outer.append(hb_p + dv * r_out)
		mid_c.append(hb_p + dv * r_mid)
		inner.append(hb_p + dv * r_in)
	# Layer 1: Wide outer translucent colored motion smear ribbon
	var glow_poly := PackedVector2Array()
	for pt in glow_out:
		glow_poly.append(pt)
	for i in range(inner.size() - 1, -1, -1):
		glow_poly.append(inner[i])
	c.draw_colored_polygon(glow_poly, Color(col.r, col.g, col.b, 0.32))
	# Layer 2: Crisp main vibrant slash smear crescent
	var poly := PackedVector2Array()
	for pt in outer:
		poly.append(pt)
	for i in range(inner.size() - 1, -1, -1):
		poly.append(inner[i])
	c.draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.84))
	# Layer 3: Razor-bright white-hot leading edge & inner motion core!
	var hot_poly := PackedVector2Array()
	for pt in outer:
		hot_poly.append(pt)
	for i in range(mid_c.size() - 1, -1, -1):
		hot_poly.append(mid_c[i])
	c.draw_colored_polygon(hot_poly, Color(1.0, 1.0, 1.0, 0.72))
	# Layer 4: Crisp Comic Ink Edge + Anime 4-Point Sweetspot Star Glint!
	c.draw_polyline(outer, Color(0.06, 0.08, 0.14, 0.55), 4.6)
	c.draw_polyline(outer, Color(1.0, 1.0, 1.0, 0.98), 2.6)
	if sweet or meteor:
		var mid_a := (a0 + a1) * 0.5
		var tip_p := hb_p + Vector2(cos(mid_a), sin(mid_a)) * (rad * 1.18)
		c.draw_line(tip_p + Vector2(-11.0, 0.0), tip_p + Vector2(11.0, 0.0), Color.WHITE, 2.8)
		c.draw_line(tip_p + Vector2(0.0, -11.0), tip_p + Vector2(0.0, 11.0), Color("ffe866"), 2.8)
		for si_s in [-0.45, 0.0, 0.45]:
			var sa := mid_a + float(si_s)
			var sd := Vector2(cos(sa), sin(sa))
			c.draw_line(hb_p + sd * (rad * 1.05), hb_p + sd * (rad * 1.46), Color(1.0, 0.96, 0.78, 0.90), 2.5)
	if elec:
		for ei in 4:
			var ea := lerpf(a0, a1, float(ei) / 3.0)
			var ed := Vector2(cos(ea), sin(ea))
			var ep := Vector2(-ed.y, ed.x)
			var p_mid := hb_p + ed * (rad * 0.75) + ep * (8.0 if ei % 2 == 0 else -8.0)
			c.draw_line(hb_p, p_mid, Color("64e8ff"), 3.6)
			c.draw_line(p_mid, hb_p + ed * (rad * 1.25), Color.WHITE, 2.2)


static func draw_item(c: CanvasItem, it: Dictionary, t: float) -> void:
	var pos: Vector2 = it["pos"]
	var kind: String = str(it["kind"])
	var ink := INK_BASE
	var flash: bool = float(it.get("hit_flash", 0.0)) > 0.0
	var spawn_beam: float = float(it.get("spawn_beam", 0.0))
	if spawn_beam > 0.0:
		var ba := clampf(spawn_beam / 0.65, 0.0, 1.0)
		var bcol := Color("ffe855") if kind in ["slopball", "star", "warp_star", "hammer"] else Color("7ceeff")
		c.draw_rect(Rect2(pos.x - 16.0 * ba, pos.y - 480.0, 32.0 * ba, 495.0), Color(bcol.r, bcol.g, bcol.b, 0.24 * ba), true)
		c.draw_line(Vector2(pos.x, pos.y - 480.0), Vector2(pos.x, pos.y + 15.0), Color(1.0, 1.0, 1.0, 0.65 * ba), 3.5 * ba)
	var bob := 0.0 if kind in ["crate", "spring_pad"] else sin(t * 5.0 + float(it.get("seed", 0.0))) * 3.5
	var p := pos + Vector2(0.0, bob)
	if kind != "crate" and kind != "spring_pad":
		c.draw_circle(p, 22.0, Color(1.0, 0.92, 0.55, 0.18))
	match kind:
		"crate":
			# Smashable Wooden Slop Crate with corner iron braces & progressive hit cracks!
			var cr := Rect2(p + Vector2(-22.0, -22.0), Vector2(44.0, 44.0))
			c.draw_rect(cr.grow(2.6), ink, true)
			c.draw_rect(cr, Color.WHITE if flash else Color("b8783a"), true)
			c.draw_rect(cr.grow(-5.0), Color("e6c89a") if flash else Color("985c28"), true)
			c.draw_line(cr.position + Vector2(4.0, 4.0), cr.end - Vector2(4.0, 4.0), Color("c88c48"), 5.5)
			c.draw_line(Vector2(cr.end.x - 4.0, cr.position.y + 4.0), Vector2(cr.position.x + 4.0, cr.end.y - 4.0), Color("c88c48"), 5.5)
			c.draw_rect(cr.grow(-1.0), Color("4a546a"), false, 3.0)
			# Draw fracture cracks as HP drops!
			var hp_f := clampf(float(it.get("hp", 12.0)) / maxf(1.0, float(it.get("max_hp", 12.0))), 0.0, 1.0)
			if hp_f < 0.72:
				c.draw_polyline(PackedVector2Array([p + Vector2(-14.0, -10.0), p + Vector2(-2.0, 0.0), p + Vector2(12.0, 12.0)]), ink, 2.8)
				c.draw_polyline(PackedVector2Array([p + Vector2(-2.0, 0.0), p + Vector2(10.0, -12.0)]), ink, 2.4)
		"tomato":
			c.draw_circle(p, 14.0, ink)
			c.draw_circle(p, 11.6, Color("ff3b48"))
			c.draw_colored_polygon(_ellipse_pts(p + Vector2(0.0, -11.0), 8.0, 3.5, 8), Color("46d84c"))
			c.draw_circle(p + Vector2(-3.5, -3.0), 3.0, Color(1, 1, 1, 0.65))
		"heart":
			# Classic Legend Heart Container (-60% Heal!)
			var pulse_h := 1.0 + sin(t * 7.0) * 0.08
			var hr := 10.5 * pulse_h
			c.draw_circle(p + Vector2(-6.5 * pulse_h, -4.0), hr, ink)
			c.draw_circle(p + Vector2(6.5 * pulse_h, -4.0), hr, ink)
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-16.0 * pulse_h, -2.0), p + Vector2(16.0 * pulse_h, -2.0), p + Vector2(0.0, 17.0 * pulse_h)]), ink)
			c.draw_circle(p + Vector2(-6.5 * pulse_h, -4.0), hr * 0.78, Color("ff3868"))
			c.draw_circle(p + Vector2(6.5 * pulse_h, -4.0), hr * 0.78, Color("ff3868"))
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-13.0 * pulse_h, -2.0), p + Vector2(13.0 * pulse_h, -2.0), p + Vector2(0.0, 14.0 * pulse_h)]), Color("ff3868"))
			c.draw_circle(p + Vector2(-7.0, -6.5), 2.8, Color(1, 1, 1, 0.78))
		"bomb":
			# Walking Bob-Slop w/ Wind-Up Gold Key, Cute Feet, & Flashing Crimson Alert!
			var walking: bool = bool(it.get("walking", false))
			var flash_red: bool = walking and int(t * 16.0) % 2 == 0
			var wdir: float = float(it.get("walk_dir", 1.0))
			var step_b := sin(t * 20.0) * 5.0 if walking else 0.0
			# Yellow wind-up feet!
			c.draw_circle(p + Vector2(-5.5 + step_b, 13.0), 4.4, Color("ffd43b"))
			c.draw_circle(p + Vector2(5.5 - step_b, 13.0), 4.4, Color("ffd43b"))
			# Spinning brass wind-up key on back!
			c.draw_line(p + Vector2(-wdir * 12.0, 0.0), p + Vector2(-wdir * 20.0, 0.0), Color("ffd43b"), 3.2)
			c.draw_arc(p + Vector2(-wdir * 21.0, -3.5), 3.6, 0.0, TAU, 10, Color("ffd43b"), 2.2)
			c.draw_arc(p + Vector2(-wdir * 21.0, 3.5), 3.6, 0.0, TAU, 10, Color("ffd43b"), 2.2)
			c.draw_circle(p, 14.0, ink)
			c.draw_circle(p, 11.6, Color("ff3238") if flash_red else Color("262c3e"))
			c.draw_circle(p + Vector2(0.0, -14.0), 5.2 + sin(t * 28.0) * 1.4, Color("ff922e"))
			c.draw_circle(p + Vector2(0.0, -14.0), 2.6, Color("fff4a0"))
			c.draw_circle(p + Vector2(wdir * 3.0 - 3.0, -2.0), 2.5, Color.WHITE)
			c.draw_circle(p + Vector2(wdir * 3.0 + 3.5, -2.0), 2.5, Color.WHITE)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := float(i) * TAU / 10.0 - PI * 0.5 + t * 2.4
				var rr := 15.5 if i % 2 == 0 else 7.2
				pts.append(p + Vector2(cos(a) * rr, sin(a) * rr))
			c.draw_colored_polygon(pts, Color("ffe838"))
			c.draw_polyline(pts, ink, 2.0)
		"warp_star":
			# Radiant Spinning Kirby Warp Star with glowing cosmic aura!
			c.draw_circle(p, 28.0 + sin(t * 9.0) * 4.0, Color(1.0, 0.88, 0.30, 0.28))
			var pts_w := PackedVector2Array()
			for i in 10:
				var a := float(i) * TAU / 10.0 - PI * 0.5 + t * 4.2
				var rr := 19.0 if i % 2 == 0 else 8.8
				pts_w.append(p + Vector2(cos(a) * rr, sin(a) * rr))
			c.draw_colored_polygon(pts_w, Color("ffbe28"))
			c.draw_polyline(pts_w, ink, 2.4)
			c.draw_circle(p, 6.0, Color("fff8cc"))
		"mushroom_big", "mushroom_mini":
			# Super Mushroom (Red+Cream Giant!) vs Poison Mushroom (Purple+Green Mini!)
			var is_big := (kind == "mushroom_big")
			var cap_c := Color("ff3238") if is_big else Color("8a34d8")
			var dot_c := Color("fff8ea") if is_big else Color("88ff58")
			_draw_cel_ellipse(c, p + Vector2(0.0, 6.5), 8.2, 7.5, Color("f6dfc0"), ink, 2.0, 12)
			_draw_cel_ellipse(c, p + Vector2(0.0, -4.5), 14.5, 10.5, cap_c, ink, 2.2, 14)
			c.draw_circle(p + Vector2(-6.5, -6.0), 3.6, dot_c)
			c.draw_circle(p + Vector2(6.5, -6.0), 3.6, dot_c)
			c.draw_circle(p + Vector2(0.0, -10.0), 3.2, dot_c)
			c.draw_circle(p + Vector2(-2.6, 5.5), 1.5, ink)
			c.draw_circle(p + Vector2(2.6, 5.5), 1.5, ink)
		"bumper":
			# Classic Floating Spinning Smash Bumper!
			var dep: bool = bool(it.get("deployed", false))
			var br := 22.0 if dep else 16.0
			var pulse_b := 1.0 + sin(t * 14.0) * 0.08
			c.draw_circle(p, br * pulse_b + 3.0, ink)
			c.draw_circle(p, br * pulse_b, Color("ff3a8c"))
			c.draw_arc(p, br * 0.72 * pulse_b, 0.0, TAU, 16, Color("ffe855"), 4.2)
			var spts := PackedVector2Array()
			for si_b in 10:
				var sa_b := float(si_b) * TAU / 10.0 + t * (5.5 if dep else 2.2)
				var sr_b := (br * 0.56 if si_b % 2 == 0 else br * 0.26) * pulse_b
				spts.append(p + Vector2(cos(sa_b) * sr_b, sin(sa_b) * sr_b))
			c.draw_colored_polygon(spts, Color.WHITE)
		"ray_gun":
			c.draw_line(p + Vector2(-14.0, 6.0), p + Vector2(-6.0, 12.0), ink, 8.0)
			c.draw_line(p + Vector2(-14.0, 2.0), p + Vector2(15.0, -4.0), ink, 11.0)
			c.draw_line(p + Vector2(-12.0, 2.0), p + Vector2(14.0, -4.0), Color("cfd8e8"), 6.8)
			c.draw_circle(p + Vector2(15.0, -4.0), 5.2, Color("64ff88"))
			c.draw_circle(p + Vector2(15.0, -4.0), 2.4, Color.WHITE)
		"fire_flower":
			c.draw_line(p + Vector2(0.0, 3.0), p + Vector2(0.0, 15.0), Color("38b848"), 4.2)
			c.draw_circle(p + Vector2(0.0, -3.0), 12.5, ink)
			c.draw_circle(p + Vector2(0.0, -3.0), 10.2, Color("ff4428"))
			c.draw_circle(p + Vector2(0.0, -3.0), 6.8, Color("ffbe28"))
			c.draw_circle(p + Vector2(0.0, -3.0), 3.6, Color.WHITE)
		"lightning":
			# Golden Thunderbolt Icon (shrinks ALL rivals!)
			var bolt := PackedVector2Array([
				p + Vector2(4.0, -17.0), p + Vector2(-9.0, 1.0), p + Vector2(0.0, 1.0),
				p + Vector2(-5.0, 17.0), p + Vector2(10.0, -2.0), p + Vector2(1.0, -2.0),
			])
			c.draw_circle(p, 22.0, Color(1.0, 0.90, 0.28, 0.25))
			c.draw_colored_polygon(bolt, Color("ffe838"))
			c.draw_polyline(PackedVector2Array([bolt[0], bolt[1], bolt[2], bolt[3], bolt[4], bolt[5], bolt[0]]), ink, 2.2)
		"spring_pad":
			# Wildcard Bouncy Stage Trampoline Spring!
			c.draw_line(p + Vector2(-14.0, 10.0), p + Vector2(14.0, 4.0), Color("cfd8e8"), 4.0)
			c.draw_line(p + Vector2(14.0, 4.0), p + Vector2(-14.0, -2.0), Color("cfd8e8"), 4.0)
			c.draw_rect(Rect2(p + Vector2(-22.0, -10.0), Vector2(44.0, 10.0)).grow(2.0), ink, true)
			c.draw_rect(Rect2(p + Vector2(-22.0, -10.0), Vector2(44.0, 10.0)), Color("ff3b48"), true)
			c.draw_rect(Rect2(p + Vector2(-18.0, -9.0), Vector2(36.0, 3.0)), Color("ffe866"), true)
		"bat":
			c.draw_line(p + Vector2(-15.0, 12.0), p + Vector2(15.0, -12.0), ink, 11.0)
			c.draw_line(p + Vector2(-15.0, 12.0), p + Vector2(15.0, -12.0), Color("ffe066"), 7.0)
			c.draw_circle(p + Vector2(15.0, -12.0), 5.0, Color.WHITE)
		"slopball":
			# Smash Ball w/ Damageable Rainbow HP Ring & Glowing Fracture Cracks!!
			var rc := Color.from_hsv(fmod(t * 0.8, 1.0), 0.9, 1.0)
			var sb_hp := clampf(float(it.get("hp", 22.0)) / maxf(1.0, float(it.get("max_hp", 22.0))), 0.0, 1.0)
			c.draw_circle(p, 30.0 + sin(t * 8.0) * 3.5, Color(rc.r, rc.g, rc.b, 0.30))
			c.draw_circle(p, 20.0, ink)
			c.draw_circle(p, 17.5, Color.WHITE if flash else rc)
			c.draw_line(p + Vector2(-17.0, 4.0), p + Vector2(17.0, 4.0), ink, 4.0)
			c.draw_line(p + Vector2(-5.0, -17.0), p + Vector2(-5.0, 17.0), ink, 6.0)
			c.draw_arc(p, 23.0, -PI * 0.5, -PI * 0.5 + TAU * sb_hp, 24, Color("ffe866"), 3.4)
			if sb_hp < 0.72:
				c.draw_polyline(PackedVector2Array([p + Vector2(-10.0, -10.0), p, p + Vector2(12.0, 8.0)]), Color.WHITE, 2.8)
			if sb_hp < 0.42:
				c.draw_polyline(PackedVector2Array([p + Vector2(10.0, -12.0), p, p + Vector2(-10.0, 12.0)]), Color("ffe855"), 2.8)
		"capsule":
			c.draw_circle(p, 15.0, ink)
			c.draw_circle(p, 12.6, Color.WHITE)
			c.draw_arc(p, 9.0, PI, TAU, 12, Color("ff3b48"), 7.5)
			c.draw_line(p + Vector2(-12.5, 0.0), p + Vector2(12.5, 0.0), ink, 3.0)
			c.draw_circle(p, 4.2, ink)
			c.draw_circle(p, 2.4, Color("7ceeff"))
		"hammer":
			c.draw_line(p + Vector2(-10.0, 14.0), p + Vector2(10.0, -10.0), ink, 8.0)
			c.draw_line(p + Vector2(-10.0, 14.0), p + Vector2(10.0, -10.0), Color("d89a38"), 4.5)
			c.draw_line(p + Vector2(0.0, -18.0), p + Vector2(18.0, -2.0), ink, 17.0)
			c.draw_line(p + Vector2(2.0, -16.0), p + Vector2(16.0, -4.0), Color("ffd43b"), 12.5)
			c.draw_line(p + Vector2(6.0, -13.0), p + Vector2(12.0, -7.0), Color("ff4448"), 12.5)
		"beam_sword":
			c.draw_line(p + Vector2(-15.0, 13.0), p + Vector2(-6.0, 5.0), Color("3c4660"), 6.5)
			c.draw_line(p + Vector2(-6.0, 5.0), p + Vector2(18.0, -16.0), Color(0.35, 0.94, 1.0, 0.45), 14.0)
			c.draw_line(p + Vector2(-6.0, 5.0), p + Vector2(18.0, -16.0), Color("7ceeff"), 7.5)
			c.draw_line(p + Vector2(-6.0, 5.0), p + Vector2(18.0, -16.0), Color.WHITE, 3.0)


static func draw_assist(c: CanvasItem, a: Dictionary, t: float) -> void:
	var kind: String = str(a["kind"])
	var pos: Vector2 = a["pos"]
	var dir: float = float(a.get("dir", 1.0))
	var col: Color = a.get("col", Color("ffd43b"))
	var ink := INK_BASE
	match kind:
		"biplane":
			c.draw_rect(Rect2(pos + Vector2(-34.0, -10.0), Vector2(68.0, 20.0)), ink, true)
			c.draw_rect(Rect2(pos + Vector2(-31.0, -7.5), Vector2(62.0, 15.0)), Color("df3630"), true)
			c.draw_rect(Rect2(pos + Vector2(-8.0, -24.0), Vector2(22.0, 48.0)), Color("f6e4c4"), true)
			c.draw_circle(pos + Vector2(4.0 * dir, -10.0), 8.0, Color("b8783a"))
			c.draw_line(pos + Vector2(34.0 * dir, -16.0), pos + Vector2(34.0 * dir, 16.0), Color("ffe066"), 4.0)
		"whale":
			c.draw_colored_polygon(_ellipse_pts(pos, 72.0, 44.0, 18), ink)
			c.draw_colored_polygon(_ellipse_pts(pos, 68.0, 40.0, 18), Color("4ea8e8"))
			c.draw_colored_polygon(_ellipse_pts(pos + Vector2(0.0, 14.0), 54.0, 18.0, 14), Color("e6f4ff"))
			c.draw_circle(pos + Vector2(32.0 * dir, -8.0), 7.0, Color.WHITE)
			c.draw_circle(pos + Vector2(34.0 * dir, -8.0), 3.6, ink)
			c.draw_arc(pos, 74.0, 0.0, TAU, 24, col, 3.0)
		"kraken":
			var sway := sin(t * 9.0) * 18.0
			for oi in [-42.0, 0.0, 42.0]:
				var base_p := pos + Vector2(float(oi), 120.0)
				var top_p := pos + Vector2(float(oi) + sway, -95.0)
				c.draw_line(base_p, top_p, ink, 26.0)
				c.draw_line(base_p, top_p, Color("8a34b8"), 20.0)
				c.draw_circle(top_p, 13.0, Color("ff66a8"))
		"xwing":
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(44.0 * dir, 0.0),
				pos + Vector2(-34.0 * dir, -14.0),
				pos + Vector2(-34.0 * dir, 14.0),
			]), Color("dce6f5"))
			c.draw_line(pos + Vector2(-24.0 * dir, -32.0), pos + Vector2(8.0 * dir, -8.0), Color("e6423c"), 7.0)
			c.draw_line(pos + Vector2(-24.0 * dir, 32.0), pos + Vector2(8.0 * dir, 8.0), Color("e6423c"), 7.0)
			c.draw_circle(pos + Vector2(-36.0 * dir, -8.0), 7.0, Color("ff8038"))
			c.draw_circle(pos + Vector2(-36.0 * dir, 8.0), 7.0, Color("ff8038"))
			c.draw_circle(pos + Vector2(4.0 * dir, -2.0), 7.5, Color("3c6ea8"))
		"aurelion":
			c.draw_circle(pos, 56.0, Color(1.0, 0.88, 0.35, 0.24))
			c.draw_colored_polygon(_ellipse_pts(pos, 42.0, 22.0, 14), Color("ffe066"))
			var hp_a := pos + Vector2(32.0 * dir, -26.0)
			c.draw_circle(hp_a, 15.0, Color("fff4b0"))
			c.draw_line(hp_a + Vector2(0.0, -10.0), hp_a + Vector2(12.0 * dir, -40.0), Color("ffd43b"), 5.5)
			c.draw_line(hp_a + Vector2(0.0, -10.0), hp_a + Vector2(-10.0 * dir, -38.0), Color("ffd43b"), 5.5)
			c.draw_arc(pos, 58.0, 0.0, TAU, 24, Color("ffe866"), 3.2)
		"gravesby":
			# Sir Gravesby (Trivia Survival Island Scholar Owl!) hovering in pastel gold aura!
			c.draw_circle(pos, 46.0, Color(0.95, 0.82, 0.45, 0.24))
			_draw_cel_ellipse(c, pos, 26.0, 30.0, Color("7e5a9b"), ink, 2.4, 16)
			_draw_cel_ellipse(c, pos + Vector2(0.0, 6.0), 17.0, 18.0, Color("f6e8d4"), ink, 1.5, 14)
			for ex_g in [-8.0, 8.0]:
				c.draw_circle(pos + Vector2(float(ex_g), -8.0), 6.2, Color("ffe866"))
				c.draw_circle(pos + Vector2(float(ex_g), -8.0), 3.0, ink)
			c.draw_rect(Rect2(pos + Vector2(-18.0, -34.0), Vector2(36.0, 7.0)), ink, true)
			c.draw_rect(Rect2(pos + Vector2(-12.0, -48.0), Vector2(24.0, 16.0)), Color("262a3c"), true)
		"tusk":
			# Tusk-Tusk (Holiday Narwhal!) charging across the arena with festive scarf, tail flukes & golden horn!
			c.draw_circle(pos, 52.0, Color(0.55, 0.92, 1.0, 0.24))
			# Adorable wagging narwhal tail flukes!
			var tw_t := sin(t * 14.0) * 6.0
			var tail_t := PackedVector2Array([
				pos + Vector2(-38.0 * dir, 0.0), pos + Vector2(-62.0 * dir, -18.0 + tw_t),
				pos + Vector2(-52.0 * dir, 0.0), pos + Vector2(-62.0 * dir, 18.0 + tw_t),
			])
			c.draw_colored_polygon(tail_t, Color("5eb2e6"))
			c.draw_polyline(PackedVector2Array([tail_t[0], tail_t[1], tail_t[2], tail_t[3], tail_t[0]]), ink, 2.0)
			_draw_cel_ellipse(c, pos, 44.0, 26.0, Color("78c8f6"), ink, 2.4, 16)
			_draw_cel_ellipse(c, pos + Vector2(0.0, 10.0), 34.0, 11.0, Color("eefaff"), ink, 1.4, 12)
			# Festive red-white winter holiday scarf!
			c.draw_line(pos + Vector2(-6.0 * dir, -20.0), pos + Vector2(-2.0 * dir, 20.0), Color("e63846"), 8.0)
			c.draw_line(pos + Vector2(-8.0 * dir, -10.0), pos + Vector2(-30.0 * dir, -2.0 + tw_t * 0.6), Color("e63846"), 7.0)
			# Iconic spiral golden narwhal tusk!
			var horn := PackedVector2Array([
				pos + Vector2(38.0 * dir, -6.0), pos + Vector2(90.0 * dir, -12.0), pos + Vector2(38.0 * dir, 6.0),
			])
			c.draw_colored_polygon(horn, Color("ffe466"))
			c.draw_polyline(PackedVector2Array([horn[0], horn[1], horn[2], horn[0]]), ink, 2.0)
			# Sparkling eye + rosy cheek + happy smile!
			c.draw_circle(pos + Vector2(22.0 * dir, -6.0), 4.6, ink)
			c.draw_circle(pos + Vector2(23.5 * dir, -7.5), 1.8, Color.WHITE)
			c.draw_circle(pos + Vector2(18.0 * dir, 2.0), 4.0, Color(1.0, 0.45, 0.62, 0.65))
			c.draw_arc(pos + Vector2(26.0 * dir, 4.0), 5.5, 0.1, 2.6, 8, ink, 2.0)
		"wren":
			# Wren the Sky-Island Avian Hero soaring & flinging giant golden boomerangs!
			var flap_w := sin(t * 16.0) * 18.0
			c.draw_colored_polygon(PackedVector2Array([
				pos, pos + Vector2(-34.0 * dir, -18.0 + flap_w), pos + Vector2(-20.0 * dir, 10.0),
			]), Color("2c82d8"))
			_draw_cel_ellipse(c, pos, 22.0, 16.0, Color("3c9af0"), ink, 2.2, 14)
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(18.0 * dir, -4.0), pos + Vector2(32.0 * dir, 1.0), pos + Vector2(18.0 * dir, 6.0),
			]), Color("ff9a24"))
			c.draw_circle(pos + Vector2(11.0 * dir, -4.0), 3.8, Color.WHITE)
			c.draw_circle(pos + Vector2(12.0 * dir, -4.0), 2.0, ink)


static func draw_projectile(c: CanvasItem, p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	var r: float = float(p["rad"])
	var col: Color = p["col"]
	var kind: String = str(p["kind"])
	var style: String = str(p.get("style", ""))
	if style != "" and kind != "final_beam" and kind != "thunder" and kind != "flame_pillar":
		if _draw_bespoke_projectile(c, style, p):
			return
	match kind:
		"laser":
			var vel: Vector2 = p["vel"]
			var dir := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
			c.draw_line(pos - dir * 22.0, pos + dir * 10.0, Color(col.r, col.g, col.b, 0.48), 9.5)
			c.draw_line(pos - dir * 18.0, pos + dir * 8.0, col, 4.6)
			c.draw_line(pos - dir * 12.0, pos + dir * 6.0, Color.WHITE, 2.2)
		"wave":
			c.draw_arc(pos, r * 1.15, -1.15, 1.15, 12, col, 6.5)
			c.draw_arc(pos, r * 0.85, -1.0, 1.0, 10, Color.WHITE, 2.8)
		"bomb":
			c.draw_circle(pos, r + 2.5, Color("141720"))
			c.draw_circle(pos, r, Color("2a3040"))
			c.draw_circle(pos + Vector2(0.0, -r * 0.82), 4.4, Color("ff9a2e"))
			c.draw_circle(pos + Vector2(0.0, -r * 0.82), 2.4, Color("fff2a0"))
		"thunder":
			c.draw_line(pos + Vector2(0.0, -300.0), pos, Color("64e8ff"), 18.0)
			c.draw_line(pos + Vector2(0.0, -300.0), pos, Color.WHITE, 7.5)
			c.draw_circle(pos, r * 1.3, Color(0.45, 0.92, 1.0, 0.65))
		"missile":
			var vel_m: Vector2 = p["vel"]
			var mdir := vel_m.normalized() if vel_m.length() > 1.0 else Vector2.RIGHT
			var mperp := Vector2(-mdir.y, mdir.x)
			c.draw_circle(pos - mdir * 16.0, 7.5, Color(1.0, 0.72, 0.25, 0.7))
			c.draw_colored_polygon(PackedVector2Array([
				pos + mdir * 16.0, pos - mdir * 10.0 + mperp * 7.0, pos - mdir * 10.0 - mperp * 7.0,
			]), Color("dce4f2"))
			c.draw_circle(pos + mdir * 8.0, 4.5, Color("ff4448"))
		"arc_fire":
			c.draw_circle(pos, r + 4.0, Color(1.0, 0.45, 0.14, 0.48))
			c.draw_circle(pos, r, Color("ff6224"))
			c.draw_circle(pos, r * 0.5, Color("fff088"))
		"flame_pillar":
			var ph_f := float(p.get("life", 0.5))
			var fh := 82.0 * clampf(ph_f * 2.2, 0.35, 1.0)
			var w_f := r * 0.95
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-w_f, 0.0), pos + Vector2(-w_f * 0.8, -fh * 0.7), pos + Vector2(-w_f * 0.35, -fh * 0.45),
				pos + Vector2(0.0, -fh * 1.12), pos + Vector2(w_f * 0.38, -fh * 0.48), pos + Vector2(w_f * 0.82, -fh * 0.75), pos + Vector2(w_f, 0.0),
			]), Color(1.0, 0.34, 0.1, 0.78))
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-w_f * 0.55, 0.0), pos + Vector2(-w_f * 0.3, -fh * 0.52), pos + Vector2(0.0, -fh * 0.85),
				pos + Vector2(w_f * 0.3, -fh * 0.52), pos + Vector2(w_f * 0.55, 0.0),
			]), Color("ffe866"))
		"final_beam":
			var dir: Vector2 = p.get("vel", Vector2.RIGHT).normalized()
			var p1 := pos + dir * 1200.0
			c.draw_line(pos, p1, Color(col.r, col.g, col.b, 0.42), r * 2.6)
			c.draw_line(pos, p1, col.lightened(0.25), r * 1.4)
			c.draw_line(pos, p1, Color.WHITE, r * 0.65)
			if style == "gaster":
				_draw_gaster_blaster(c, pos, dir, r * 1.15)
			elif style == "kame_beam":
				c.draw_circle(pos, r * 1.35, Color(0.25, 0.85, 1.0, 0.55))
				c.draw_circle(pos, r * 0.85, Color.WHITE)
		"thrown_bat":
			var spin_b := float(p.get("life", 0.0)) * 22.0
			var db := Vector2(cos(spin_b), sin(spin_b))
			c.draw_line(pos - db * 20.0, pos + db * 22.0, Color("121520"), 11.0)
			c.draw_line(pos - db * 19.0, pos + db * 21.0, Color("ffe066"), 7.0)
			c.draw_circle(pos + db * 21.0, 5.5, Color.WHITE)
		"thrown_sword":
			var spin_s := float(p.get("life", 0.0)) * 24.0
			var ds := Vector2(cos(spin_s), sin(spin_s))
			c.draw_line(pos - ds * 24.0, pos + ds * 24.0, Color(0.35, 0.94, 1.0, 0.45), 14.0)
			c.draw_line(pos - ds * 22.0, pos + ds * 22.0, Color("7ceeff"), 7.0)
			c.draw_line(pos - ds * 22.0, pos + ds * 22.0, Color.WHITE, 3.0)
		"fireball", "fire_puff":
			c.draw_circle(pos, r + 5.0, Color(1.0, 0.36, 0.08, 0.42))
			c.draw_circle(pos, r, Color("ff6224"))
			c.draw_circle(pos, r * 0.55, Color("fff088"))
		"star_shot":
			var spts_p := PackedVector2Array()
			var sp_ang := float(p.get("life", 0.0)) * 12.0
			for si_p in 10:
				var a_p := float(si_p) * TAU / 10.0 + sp_ang
				var rr_p := r * (1.15 if si_p % 2 == 0 else 0.52)
				spts_p.append(pos + Vector2(cos(a_p) * rr_p, sin(a_p) * rr_p))
			c.draw_colored_polygon(spts_p, Color("ffe855"))
			c.draw_polyline(spts_p, Color.WHITE, 2.0)
		"hadou":
			c.draw_circle(pos, r + 7.0, Color(0.28, 0.86, 1.0, 0.35))
			c.draw_circle(pos, r, Color("4cf2ff"))
			c.draw_circle(pos, r * 0.58, Color.WHITE)
		"tjolt":
			c.draw_circle(pos, r + 5.0, Color(1.0, 0.92, 0.32, 0.40))
			c.draw_circle(pos, r * 0.85, Color("ffe838"))
			for ti_j in 4:
				var ta_j := float(p.get("life", 0.0)) * 18.0 + float(ti_j) * PI * 0.5
				c.draw_line(pos, pos + Vector2(cos(ta_j), sin(ta_j)) * (r * 1.45), Color.WHITE, 2.4)
		"ray_bolt":
			var rv: Vector2 = p["vel"]
			var rdir := rv.normalized() if rv.length() > 1.0 else Vector2.RIGHT
			c.draw_line(pos - rdir * 28.0, pos + rdir * 12.0, Color(0.32, 1.0, 0.48, 0.48), 10.0)
			c.draw_line(pos - rdir * 24.0, pos + rdir * 10.0, Color("64ff88"), 4.8)
			c.draw_line(pos - rdir * 16.0, pos + rdir * 8.0, Color.WHITE, 2.2)
		"black_hole", "mini_hole":
			var t_bh := float(p.get("life", 1.0))
			c.draw_circle(pos, r * 1.45, Color(0.52, 0.16, 0.95, 0.22))
			c.draw_arc(pos, r * 1.2, t_bh * 8.0, t_bh * 8.0 + PI * 1.4, 22, Color("d482ff"), 5.0)
			c.draw_arc(pos, r * 0.85, -t_bh * 11.0, -t_bh * 11.0 + PI * 1.3, 18, Color("7ceeff"), 4.0)
			c.draw_circle(pos, r * 0.55, Color("090612"))
			c.draw_arc(pos, r * 0.55, 0.0, TAU, 18, Color.WHITE, 2.6)
		"frost_beam":
			var fv: Vector2 = p["vel"]
			var fdir := fv.normalized() if fv.length() > 1.0 else Vector2.RIGHT
			c.draw_line(pos - fdir * 32.0, pos + fdir * 14.0, Color(0.45, 0.94, 1.0, 0.52), 14.0)
			c.draw_line(pos - fdir * 26.0, pos + fdir * 12.0, Color("7ceeff"), 6.5)
			c.draw_line(pos - fdir * 18.0, pos + fdir * 10.0, Color.WHITE, 2.8)
		"sonic_wave":
			c.draw_circle(pos, r, Color(0.45, 0.95, 1.0, 0.16))
			c.draw_arc(pos, r, 0.0, TAU, 24, Color("ffe866"), 5.2)
			c.draw_arc(pos, r * 0.72, 0.0, TAU, 20, Color("72f2ff"), 3.0)
		"turret_drone":
			var td_a := float(p.get("life", 0.0)) * 9.0
			c.draw_circle(pos, r + 4.0, Color(col.r, col.g, col.b, 0.30))
			c.draw_circle(pos, r + 2.0, Color("121520"))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos, r * 0.45, Color.WHITE)
			for di_t in 3:
				var da_t := td_a + float(di_t) * TAU / 3.0
				c.draw_circle(pos + Vector2(cos(da_t), sin(da_t)) * (r + 7.0), 4.0, Color("ffe866"))
		"banana_trap":
			var arm: bool = bool(p.get("armed", false))
			c.draw_arc(pos + Vector2(0.0, 2.0), r * 0.82, 0.15, PI - 0.15, 12, Color("121520"), 8.5)
			c.draw_arc(pos + Vector2(0.0, 2.0), r * 0.82, 0.15, PI - 0.15, 12, Color("ffe126"), 5.2)
			if arm:
				c.draw_arc(pos, r * 1.15, 0.0, TAU, 14, Color(1.0, 0.92, 0.28, 0.42), 2.0)
		"knife_fan":
			var kv_f: Vector2 = p["vel"]
			var kd_f := kv_f.normalized() if kv_f.length() > 1.0 else Vector2.RIGHT
			var kp_f := Vector2(-kd_f.y, kd_f.x)
			c.draw_colored_polygon(PackedVector2Array([
				pos + kd_f * 16.0, pos - kd_f * 12.0 + kp_f * 6.0, pos - kd_f * 8.0, pos - kd_f * 12.0 - kp_f * 6.0,
			]), Color("121520"))
			c.draw_colored_polygon(PackedVector2Array([
				pos + kd_f * 14.0, pos - kd_f * 10.0 + kp_f * 4.2, pos - kd_f * 6.0, pos - kd_f * 10.0 - kp_f * 4.2,
			]), col)
			c.draw_line(pos - kd_f * 6.0, pos + kd_f * 11.0, Color.WHITE, 2.0)
		"moon_drop":
			# Menacing Colossal Descending Moon / Sky-Drop!
			c.draw_circle(pos, r * 1.28, Color(1.0, 0.42, 0.18, 0.28))
			c.draw_circle(pos, r + 4.5, Color("121520"))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos + Vector2(-r * 0.25, -r * 0.25), r * 0.45, col.lightened(0.24))
			# Iconic grumpy Moon face craters & glowing eyes!
			c.draw_circle(pos + Vector2(-r * 0.26, -r * 0.06), r * 0.14, Color("141828"))
			c.draw_circle(pos + Vector2(r * 0.26, -r * 0.06), r * 0.14, Color("141828"))
			c.draw_circle(pos + Vector2(-r * 0.26, -r * 0.06), r * 0.07, Color("ff4428"))
			c.draw_circle(pos + Vector2(r * 0.26, -r * 0.06), r * 0.07, Color("ff4428"))
			c.draw_line(pos + Vector2(-r * 0.34, r * 0.28), pos + Vector2(r * 0.34, r * 0.28), Color("141828"), 5.5)
		"helix_wave":
			c.draw_circle(pos, r * 1.38, Color(col.r, col.g, col.b, 0.36))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos, r * 0.55, Color.WHITE)
		"chaos_meteor":
			c.draw_line(pos - Vector2(0.0, 88.0), pos, Color(1.0, 0.46, 0.14, 0.48), r * 1.4)
			c.draw_circle(pos, r + 4.0, Color("121520"))
			c.draw_circle(pos, r, Color("ff7a24"))
			c.draw_circle(pos, r * 0.62, Color("ffe866"))
			c.draw_circle(pos, r * 0.32, Color.WHITE)
		"boomerang":
			var b_ang := float(p.get("life", 0.0)) * 22.0
			var b_d := Vector2(cos(b_ang), sin(b_ang))
			var b_p := Vector2(-b_d.y, b_d.x)
			c.draw_polyline(PackedVector2Array([pos - b_d * 20.0, pos + b_p * 14.0, pos + b_d * 20.0]), Color("121520"), 10.0, true)
			c.draw_polyline(PackedVector2Array([pos - b_d * 18.0, pos + b_p * 12.0, pos + b_d * 18.0]), Color("ffe45c"), 6.2, true)
		"thrown_crate":
			var tr_c := Rect2(pos + Vector2(-18.0, -18.0), Vector2(36.0, 36.0))
			c.draw_rect(tr_c.grow(2.2), Color("121520"), true)
			c.draw_rect(tr_c, Color("b8783a"), true)
			c.draw_line(tr_c.position, tr_c.end, Color("e0a458"), 4.0)
		"thrown_bomb":
			c.draw_circle(pos, 15.0, Color("121520"))
			c.draw_circle(pos, 12.5, Color("ff3238"))
			c.draw_circle(pos + Vector2(0.0, -13.0), 4.5, Color("ffe866"))
		"thrown_ray", "thrown_flower", "thrown_mini":
			c.draw_circle(pos, 14.0, Color("121520"))
			c.draw_circle(pos, 11.2, col)
			c.draw_circle(pos, 5.2, Color.WHITE)
		# ---- WACKY THEMATIC STAGE OBJECTS & DANGEROUS PROJECTILES! ----
		"boulder", "snowball", "trebuchet":
			var spin_b := float(p.get("life", 0.0)) * 7.5
			if kind == "trebuchet":
				var tv_b: Vector2 = p["vel"]
				var tdir_b := -tv_b.normalized() if tv_b.length() > 10.0 else Vector2(-1.0, -0.4).normalized()
				var tperp_b := Vector2(-tdir_b.y, tdir_b.x)
				# Blazing siege comet tail behind flaming trebuchet boulder!
				c.draw_colored_polygon(PackedVector2Array([
					pos + tperp_b * (r * 0.95), pos + tdir_b * (r * 3.4), pos - tperp_b * (r * 0.95),
				]), Color(1.0, 0.36, 0.08, 0.56))
				c.draw_colored_polygon(PackedVector2Array([
					pos + tperp_b * (r * 0.52), pos + tdir_b * (r * 2.2), pos - tperp_b * (r * 0.52),
				]), Color(1.0, 0.88, 0.32, 0.78))
				c.draw_circle(pos, r * 1.42, Color(1.0, 0.42, 0.12, 0.34))
			c.draw_circle(pos, r + 3.0, Color("121520"))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos + Vector2(-r * 0.25, -r * 0.25), r * 0.45, col.lightened(0.28))
			for ci_b in 3:
				var ca := spin_b + float(ci_b) * TAU / 3.0
				var dp := pos + Vector2(cos(ca), sin(ca)) * (r * 0.52)
				c.draw_circle(dp, r * 0.20, col.darkened(0.32) if kind != "trebuchet" else Color("ffe866"))
		"tornado":
			var t_tw := float(p.get("life", 0.0)) * 12.0
			# Tapered Hyrule Castle 64 Gale Funnel Cone + Swirling Vortex Rings + Flying Leaves!
			var cone_pts := PackedVector2Array([
				Vector2(pos.x - 16.0, pos.y + 42.0), Vector2(pos.x + 16.0, pos.y + 42.0),
				Vector2(pos.x + 62.0 + sin(t_tw) * 10.0, pos.y - 102.0), Vector2(pos.x - 62.0 + sin(t_tw) * 10.0, pos.y - 102.0),
			])
			c.draw_colored_polygon(cone_pts, Color(col.r, col.g, col.b, 0.24))
			c.draw_colored_polygon(_ellipse_pts(Vector2(pos.x, pos.y + 40.0), 34.0, 10.0, 14), Color(1.0, 1.0, 1.0, 0.42))
			for ring_i in 7:
				var u := float(ring_i) / 6.0
				var ry_t := pos.y + 38.0 - u * 138.0
				var rw := lerpf(16.0, 58.0, u)
				var rx_off := sin(t_tw + float(ring_i) * 1.1) * (6.0 + u * 12.0)
				c.draw_colored_polygon(_ellipse_pts(Vector2(pos.x + rx_off, ry_t), rw, 10.0, 14), Color(col.r, col.g, col.b, 0.30))
				c.draw_polyline(_ellipse_pts(Vector2(pos.x + rx_off, ry_t), rw, 10.0, 14, true), Color(1.0, 1.0, 1.0, 0.72), 2.5)
			for li_t in 5:
				var lu := float(li_t) / 4.0
				var la := t_tw * 1.4 + float(li_t) * 1.7
				var lp := Vector2(pos.x + cos(la) * lerpf(24.0, 66.0, lu), pos.y + 24.0 - lu * 122.0)
				c.draw_circle(lp, 4.5, col.lightened(0.35))
		"racer":
			var rv_k: Vector2 = p["vel"]
			var rd := 1.0 if rv_k.x >= 0.0 else -1.0
			# Speeding Go-Kart / Screaming Podracer with turbo exhaust trail!
			c.draw_line(pos + Vector2(-rd * 28.0, 0.0), pos + Vector2(-rd * 104.0, 0.0), Color(col.r, col.g, col.b, 0.55), 14.0, true)
			c.draw_line(pos + Vector2(-rd * 26.0, 0.0), pos + Vector2(-rd * 80.0, 0.0), Color("ffe866", 0.85), 6.0, true)
			var body_k := PackedVector2Array([
				pos + Vector2(-rd * 30.0, -10.0), pos + Vector2(rd * 18.0, -14.0),
				pos + Vector2(rd * 36.0, 4.0), pos + Vector2(rd * 30.0, 14.0), pos + Vector2(-rd * 30.0, 14.0),
			])
			c.draw_colored_polygon(body_k, col)
			c.draw_polyline(PackedVector2Array([body_k[0], body_k[1], body_k[2], body_k[3], body_k[4], body_k[0]]), Color("121520"), 2.6)
			c.draw_circle(pos + Vector2(rd * 2.0, -16.0), 10.0, Color.WHITE)
			c.draw_circle(pos + Vector2(rd * 5.0, -16.0), 5.0, Color("182038"))
			c.draw_circle(pos + Vector2(-rd * 18.0, 15.0), 9.0, Color("141824"))
			c.draw_circle(pos + Vector2(rd * 18.0, 15.0), 9.0, Color("141824"))
			c.draw_circle(pos + Vector2(-rd * 18.0, 15.0), 4.0, Color("ffe45c"))
			c.draw_circle(pos + Vector2(rd * 18.0, 15.0), 4.0, Color("ffe45c"))
		"beachball":
			var bb_a := float(p.get("life", 0.0)) * 5.0
			c.draw_circle(pos, r + 2.8, Color("121520"))
			c.draw_circle(pos, r, Color.WHITE)
			var bcols := [Color("ff4454"), Color("ffd838"), Color("38c8ff"), Color("58e268")]
			for bi_b in 4:
				var a0 := bb_a + float(bi_b) * PI * 0.5
				var a1 := a0 + PI * 0.34
				c.draw_colored_polygon(PackedVector2Array([pos, pos + Vector2(cos(a0), sin(a0)) * r, pos + Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * r, pos + Vector2(cos(a1), sin(a1)) * r]), bcols[bi_b])
			c.draw_circle(pos, r * 0.22, Color.WHITE)
			c.draw_arc(pos, r, 0.0, TAU, 20, Color("121520"), 2.4)
		"koi":
			var kv: Vector2 = p["vel"]
			var kdir := kv.normalized() if kv.length() > 1.0 else Vector2.RIGHT
			var kperp := Vector2(-kdir.y, kdir.x)
			c.draw_colored_polygon(PackedVector2Array([
				pos + kdir * 32.0, pos + kperp * 15.0, pos - kdir * 26.0, pos - kperp * 15.0,
			]), Color("ff6c28"))
			c.draw_colored_polygon(PackedVector2Array([
				pos - kdir * 22.0, pos - kdir * 42.0 + kperp * 14.0, pos - kdir * 42.0 - kperp * 14.0,
			]), Color("fff2e2"))
			c.draw_circle(pos + kdir * 6.0, 9.0, Color.WHITE)
			c.draw_circle(pos + kdir * 18.0 + kperp * 4.0, 3.6, Color("121520"))
		"daruma":
			var da := float(p.get("life", 0.0)) * 6.0
			var f_off := Vector2(cos(da) * 2.5, sin(da) * 2.5)
			c.draw_circle(pos, r + 2.8, Color("121520"))
			c.draw_circle(pos, r, Color("e62c38"))
			c.draw_arc(pos, r * 0.85, 0.0, TAU, 18, Color("ffd94a"), 2.4)
			c.draw_colored_polygon(_ellipse_pts(pos + f_off + Vector2(0.0, -3.0), r * 0.62, r * 0.44, 14), Color("ffe8c2"))
			# Classic fierce painted Japanese Daruma eyebrows, eyes & mustache!
			c.draw_circle(pos + f_off + Vector2(-7.0, -3.0), 4.6, Color.WHITE)
			c.draw_circle(pos + f_off + Vector2(7.0, -3.0), 4.6, Color.WHITE)
			c.draw_circle(pos + f_off + Vector2(-7.0, -3.0), 2.6, Color("121520"))
			c.draw_circle(pos + f_off + Vector2(7.0, -3.0), 2.6, Color("121520"))
			c.draw_line(pos + f_off + Vector2(-13.0, -10.0), pos + f_off + Vector2(-3.0, -7.5), Color("121520"), 3.2)
			c.draw_line(pos + f_off + Vector2(13.0, -10.0), pos + f_off + Vector2(3.0, -7.5), Color("121520"), 3.2)
			c.draw_line(pos + f_off + Vector2(-11.0, 4.0), pos + f_off + Vector2(0.0, 2.0), Color("121520"), 2.8)
			c.draw_line(pos + f_off + Vector2(11.0, 4.0), pos + f_off + Vector2(0.0, 2.0), Color("121520"), 2.8)
			c.draw_rect(Rect2(pos.x - 5.0, pos.y + 11.0, 10.0, 5.0), Color("ffd94a"), true)
		"cannonball":
			c.draw_circle(pos, r + 3.0, Color("121520"))
			c.draw_circle(pos, r, Color("2e344a"))
			c.draw_circle(pos + Vector2(-r * 0.3, -r * 0.3), r * 0.32, Color("7e88a6"))
			c.draw_circle(pos + Vector2(r * 0.45, -r * 0.55), 6.0, col)
		"detonator":
			var blink_d := int(float(p.get("life", 0.0)) * 14.0) % 2 == 0
			c.draw_circle(pos, r + 2.5, Color("121520"))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos, r * 0.42, Color("ff3238") if blink_d else Color("ffe866"))
			c.draw_arc(pos, r + 6.0, 0.0, TAU, 16, Color(1.0, 0.36, 0.24, 0.72 if blink_d else 0.22), 2.4)
		"icicle":
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-10.0, -26.0), pos + Vector2(10.0, -26.0), pos + Vector2(0.0, 22.0),
			]), Color("84f4ff"))
			c.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(-4.0, -24.0), pos + Vector2(4.0, -24.0), pos + Vector2(0.0, 14.0),
			]), Color.WHITE)
		"rune_disc":
			var ra := float(p.get("life", 0.0)) * 16.0
			c.draw_circle(pos, r + 4.0, Color(col.r, col.g, col.b, 0.32))
			c.draw_circle(pos, r, col)
			for ti_r in 8:
				var a_r := ra + float(ti_r) * TAU / 8.0
				c.draw_line(pos + Vector2(cos(a_r), sin(a_r)) * (r * 0.7), pos + Vector2(cos(a_r), sin(a_r)) * (r + 9.0), Color.WHITE, 3.2)
			c.draw_circle(pos, r * 0.42, Color("141828"))
		"wisp":
			var wp := sin(float(p.get("life", 0.0)) * 14.0) * 4.0
			c.draw_circle(pos, r * 1.45 + wp, Color(col.r, col.g, col.b, 0.30))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos, r * 0.50, Color.WHITE)
		_:
			c.draw_circle(pos, r + 3.5, Color(col.r, col.g, col.b, 0.38))
			c.draw_circle(pos, r, col)
			c.draw_circle(pos, r * 0.52, Color.WHITE)


static func draw_vfx(c: CanvasItem, v: Dictionary) -> void:
	var kind: String = str(v["kind"])
	var pos: Vector2 = v["pos"]
	var t: float = float(v["t"])
	var dur: float = maxf(0.01, float(v["dur"]))
	var prog := clampf(t / dur, 0.0, 1.0)
	var col: Color = v.get("col", Color.WHITE)
	var inv := 1.0 - prog
	match kind:
		"hit":
			var r: float = float(v.get("rad", 28.0)) * (0.45 + prog * 1.15)
			c.draw_arc(pos, r, 0.0, TAU, 16, Color(col.r, col.g, col.b, inv), 4.2 * inv + 1.0)
			for i in 7:
				var a := float(i) * TAU / 7.0 + float(v.get("seed", 0.0))
				c.draw_line(pos + Vector2(cos(a), sin(a)) * (r * 0.32), pos + Vector2(cos(a), sin(a)) * (r * 1.42), Color(1.0, 0.95, 0.72, inv), 3.4 * inv + 0.8)
		"killspark":
			var kr: float = 95.0 * (0.4 + prog * 1.45)
			c.draw_circle(pos, kr * 0.45, Color(1.0, 0.14, 0.16, inv * 0.55))
			for i in 8:
				var a := float(i) * TAU / 8.0 + float(v.get("seed", 0.0))
				var dv := Vector2(cos(a), sin(a))
				var pv := Vector2(-dv.y, dv.x)
				var p1 := pos + dv * (kr * 0.45) + pv * (18.0 if i % 2 == 0 else -18.0)
				var p2 := pos + dv * (kr * 1.65)
				c.draw_line(pos, p1, Color(1.0, 0.18, 0.22, inv), 7.0 * inv + 1.5)
				c.draw_line(p1, p2, Color(1.0, 0.18, 0.22, inv), 4.5 * inv + 1.0)
				c.draw_line(pos, p1, Color(1.0, 1.0, 1.0, inv), 2.5 * inv)
		"star_ko":
			if prog < 0.78:
				var k := prog / 0.78
				var sp := pos.lerp(pos + Vector2(0.0, 150.0), k)
				var sr := lerpf(24.0, 3.0, k)
				c.draw_circle(sp, sr, col)
				c.draw_circle(sp, sr * 0.5, Color.WHITE)
			else:
				var k2 := (prog - 0.78) / 0.22
				var sp := pos + Vector2(0.0, 150.0)
				var rr := 44.0 * sin(k2 * PI)
				c.draw_line(sp - Vector2(rr, 0.0), sp + Vector2(rr, 0.0), Color.WHITE, 4.0)
				c.draw_line(sp - Vector2(0.0, rr), sp + Vector2(0.0, rr), Color.WHITE, 4.0)
				c.draw_circle(sp, rr * 0.35, Color(1.0, 0.94, 0.55, 1.0 - k2))
		"smoke":
			var sr: float = float(v.get("rad", 10.0)) * (0.6 + prog * 0.95)
			c.draw_circle(pos, sr, Color(col.r, col.g, col.b, inv * 0.55))
		"ko":
			var dir: Vector2 = v.get("dir", Vector2.UP)
			var perp := Vector2(-dir.y, dir.x)
			var len_b := 510.0 * (0.35 + prog * 0.9)
			var w := 120.0 * inv
			c.draw_colored_polygon(PackedVector2Array([
				pos - perp * w * 0.4, pos + perp * w * 0.4,
				pos + dir * len_b + perp * w * 1.45, pos + dir * len_b - perp * w * 1.45,
			]), Color(col.r, col.g, col.b, inv * 0.58))
			c.draw_colored_polygon(PackedVector2Array([
				pos - perp * w * 0.2, pos + perp * w * 0.2,
				pos + dir * len_b * 0.85 + perp * w * 0.65, pos + dir * len_b * 0.85 - perp * w * 0.65,
			]), Color(1.0, 1.0, 1.0, inv * 0.88))
			c.draw_circle(pos, 90.0 * (0.3 + prog), Color(col.r, col.g, col.b, inv * 0.72))
		"ring":
			var rr: float = float(v.get("rad", 24.0)) * (0.5 + prog * 1.35)
			c.draw_arc(pos, rr, 0.0, TAU, 18, Color(col.r, col.g, col.b, inv * 0.88), 3.2 * inv + 1.0)
		"text":
			var fnt := UI.font_title()
			var txt: String = str(v.get("txt", ""))
			var pop := 1.0 + maxf(0.0, 0.18 - prog) * 1.35
			var fs := int(round(17.0 * pop))
			var tw := clampf(fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0, 56.0, 290.0)
			var center_x := pos.x + 44.0
			var base_y := pos.y - 38.0 * prog
			var bg_r := Rect2(center_x - tw * 0.5, base_y - float(fs) - 2.0, tw, float(fs) + 10.0)
			UI.draw_rr(c, bg_r, Color(0.05, 0.07, 0.15, inv * 0.78), 8.0)
			UI.draw_text(c, fnt, Vector2(bg_r.position.x, base_y + 1.0), txt, fs, Color(col.r, col.g, col.b, inv), 5, HORIZONTAL_ALIGNMENT_CENTER, tw)


static func draw_master_hand(c: CanvasItem, b: Dictionary, t: float) -> void:
	if not bool(b.get("alive", false)):
		return
	var pos: Vector2 = b["pos"]
	var st: String = str(b.get("state", "hover"))
	var phase: int = int(b.get("phase", 1))
	var flash: float = float(b.get("hit_flash", 0.0))
	var fdir: float = float(b.get("facing", -1.0))
	var ink := INK_BASE
	var glove := Color("ff6e68") if flash > 0.0 else (Color("fff0f5") if phase == 2 else Color("f4f6fc"))
	var shade := Color("e64c4c") if flash > 0.0 else (Color("d4b8dc") if phase == 2 else Color("c8d0e4"))
	var cuff := Color("841c3c") if phase == 2 else Color("3c2478")

	if phase == 2:
		var pulse := 1.0 + sin(t * 9.0) * 0.1
		c.draw_circle(pos, 96.0 * pulse, Color(0.95, 0.14, 0.28, 0.18))
		c.draw_arc(pos, 88.0 * pulse, 0.0, TAU, 26, Color(1.0, 0.28, 0.42, 0.65), 4.0)
		for li in 6:
			var la := t * 2.8 + float(li) * TAU / 6.0
			var lp1 := pos + Vector2(cos(la), sin(la)) * 72.0
			var lp2 := pos + Vector2(cos(la + 0.18), sin(la + 0.18)) * 102.0
			c.draw_line(lp1, lp2, Color("ff5470"), 3.0)
	else:
		c.draw_circle(pos, 84.0, Color(0.55, 0.42, 1.0, 0.12))

	var cuff_c := pos + Vector2(-fdir * 52.0, -28.0)
	c.draw_colored_polygon(_ellipse_pts(cuff_c, 26.0, 36.0, 14), ink)
	c.draw_colored_polygon(_ellipse_pts(cuff_c, 22.0, 32.0, 14), cuff)
	c.draw_arc(cuff_c, 22.0, 0.0, TAU, 14, Color("ffd43b"), 3.2)
	c.draw_circle(cuff_c + Vector2(fdir * 4.0, 0.0), 8.0, Color("ff4468") if phase == 2 else Color("68e8ff"))

	if st == "slam":
		c.draw_colored_polygon(_ellipse_pts(pos, 66.0, 62.0, 18), ink)
		c.draw_colored_polygon(_ellipse_pts(pos, 61.0, 57.0, 18), glove)
		for ki in 4:
			var kx := pos.x - 36.0 + float(ki) * 24.0
			c.draw_circle(Vector2(kx, pos.y + 42.0), 17.0, ink)
			c.draw_circle(Vector2(kx, pos.y + 42.0), 13.5, glove)
			c.draw_circle(Vector2(kx, pos.y + 48.0), 6.0, Color("ff9238"))
		c.draw_line(pos + Vector2(-38.0 * fdir, 14.0), pos + Vector2(18.0 * fdir, 26.0), ink, 26.0)
		c.draw_line(pos + Vector2(-38.0 * fdir, 14.0), pos + Vector2(18.0 * fdir, 26.0), shade, 19.0)
	elif st == "laser":
		c.draw_colored_polygon(_ellipse_pts(pos, 52.0, 46.0, 16), ink)
		c.draw_colored_polygon(_ellipse_pts(pos, 47.0, 41.0, 16), glove)
		var tip1 := pos + Vector2(fdir * 102.0, -10.0)
		var tip2 := pos + Vector2(fdir * 96.0, 10.0)
		c.draw_line(pos + Vector2(fdir * 20.0, -12.0), tip1, ink, 24.0)
		c.draw_line(pos + Vector2(fdir * 20.0, -12.0), tip1, glove, 17.0)
		c.draw_line(pos + Vector2(fdir * 18.0, 10.0), tip2, ink, 22.0)
		c.draw_line(pos + Vector2(fdir * 18.0, 10.0), tip2, shade, 15.0)
		var th_tip := pos + Vector2(fdir * 12.0, -64.0)
		c.draw_line(pos + Vector2(0.0, -24.0), th_tip, ink, 22.0)
		c.draw_line(pos + Vector2(0.0, -24.0), th_tip, glove, 15.0)
		var orb_p := (tip1 + tip2) * 0.5 + Vector2(fdir * 14.0, 0.0)
		var orad := 16.0 + sin(t * 26.0) * 5.0
		c.draw_circle(orb_p, orad * 1.45, Color(1.0, 0.25, 0.45, 0.48))
		c.draw_circle(orb_p, orad, Color("ff5c8a") if phase == 2 else Color("64e8ff"))
		c.draw_circle(orb_p, orad * 0.48, Color.WHITE)
	else:
		var spread := 1.25 if st == "slap" else 1.0
		c.draw_colored_polygon(_ellipse_pts(pos, 56.0, 48.0, 16), ink)
		c.draw_colored_polygon(_ellipse_pts(pos, 51.0, 43.0, 16), glove)
		for fi in 4:
			var sway := sin(t * 4.2 + float(fi) * 0.9) * 8.0
			var bx := pos.x + (-30.0 + float(fi) * 20.0) * spread
			var base_p := Vector2(bx, pos.y + 24.0)
			var mid_p := base_p + Vector2(fdir * 10.0 + sway * 0.5, 34.0)
			var tip_p := mid_p + Vector2(fdir * 16.0 + sway, 30.0 if fi in [1, 2] else 22.0)
			c.draw_line(base_p, mid_p, ink, 21.0)
			c.draw_line(mid_p, tip_p, ink, 19.0)
			c.draw_line(base_p, mid_p, glove, 14.5)
			c.draw_line(mid_p, tip_p, glove, 12.5)
			c.draw_circle(tip_p, 7.0, glove)
		var t_base := pos + Vector2(fdir * 38.0, 4.0)
		var t_tip := t_base + Vector2(fdir * 34.0, 26.0 + sin(t * 3.8) * 6.0)
		c.draw_line(t_base, t_tip, ink, 22.0)
		c.draw_line(t_base, t_tip, glove, 15.0)
		c.draw_circle(t_tip, 7.5, glove)
		if st == "slap":
			for si in 3:
				var sy := pos.y - 24.0 + float(si) * 24.0
				c.draw_line(pos + Vector2(-fdir * 75.0, sy - pos.y), pos + Vector2(-fdir * 145.0, sy - pos.y), Color(1.0, 0.9, 0.5, 0.65), 4.0)

	for gi in 3:
		var gx := pos.x - 16.0 + float(gi) * 16.0
		c.draw_line(Vector2(gx, pos.y - 22.0), Vector2(gx + (float(gi) - 1.0) * 5.0, pos.y + 8.0), shade.darkened(0.28), 3.2)


static func _ellipse_pts(center: Vector2, rx: float, ry: float, segs: int, close: bool = false) -> PackedVector2Array:
	var unit: PackedVector2Array
	if _ellipse_unit_cache.has(segs):
		unit = _ellipse_unit_cache[segs]
	else:
		unit = PackedVector2Array()
		unit.resize(segs)
		for i in segs:
			var a := float(i) * TAU / float(segs)
			unit[i] = Vector2(cos(a), sin(a))
		_ellipse_unit_cache[segs] = unit
	var n := segs + (1 if close else 0)
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in segs:
		var u := unit[i]
		pts[i] = Vector2(center.x + u.x * rx, center.y + u.y * ry)
	if close:
		pts[segs] = pts[0]
	return pts


static func _draw_gaster_blaster(c: CanvasItem, pos: Vector2, dir: Vector2, rad: float) -> void:
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
	var perp := Vector2(-d.y, d.x)
	var ink := Color("121520")
	# Classic grinning dragon-skull blaster firing cyan beam!
	var skull := PackedVector2Array([
		pos - d * (rad * 1.15) - perp * (rad * 0.65),
		pos + d * (rad * 0.25) - perp * (rad * 0.92),
		pos + d * (rad * 1.05) - perp * (rad * 0.55),
		pos + d * (rad * 0.72) - perp * (rad * 0.12),
		pos + d * (rad * 0.72) + perp * (rad * 0.12),
		pos + d * (rad * 1.05) + perp * (rad * 0.55),
		pos + d * (rad * 0.25) + perp * (rad * 0.92),
		pos - d * (rad * 1.15) + perp * (rad * 0.65),
	])
	c.draw_colored_polygon(skull, Color("f4f8ff"))
	c.draw_polyline(skull, ink, 2.8)
	# Glowing Sanz cyan eye + dark eye socket!
	c.draw_circle(pos + d * (rad * 0.05) - perp * (rad * 0.38), rad * 0.25, ink)
	c.draw_circle(pos + d * (rad * 0.05) + perp * (rad * 0.38), rad * 0.25, ink)
	c.draw_circle(pos + d * (rad * 0.08) - perp * (rad * 0.38), rad * 0.13, Color("48e8ff"))
	c.draw_circle(pos + d * (rad * 0.08) + perp * (rad * 0.38), rad * 0.13, Color("48e8ff"))
	# Mouth plasma core
	c.draw_circle(pos + d * (rad * 0.75), rad * 0.34, Color("4cf2ff"))
	c.draw_circle(pos + d * (rad * 0.75), rad * 0.18, Color.WHITE)


static func _draw_bespoke_projectile(c: CanvasItem, style: String, p: Dictionary) -> bool:
	var pos: Vector2 = p["pos"]
	var vel: Vector2 = p.get("vel", Vector2.RIGHT)
	var r: float = maxf(10.0, float(p["rad"]))
	var col: Color = p["col"]
	var t_life: float = float(p.get("life", 0.0))
	var dir := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
	var perp := Vector2(-dir.y, dir.x)
	var spin := t_life * 16.0
	var sd := Vector2(cos(spin), sin(spin))
	var sp := Vector2(-sd.y, sd.x)
	var ink := Color("121520")

	match style:
		"toast":
			# Golden buttered sourdough toast flying with spinning crust & melty butter pat!
			var cr_pts := PackedVector2Array([
				pos + sd * (r * 0.95) - sp * (r * 0.85), pos + sd * (r * 0.95) + sp * (r * 0.85),
				pos - sd * (r * 0.95) + sp * (r * 0.75), pos - sd * (r * 0.95) - sp * (r * 0.75),
			])
			c.draw_colored_polygon(cr_pts, Color("8a4d1e"))
			c.draw_polyline(PackedVector2Array([cr_pts[0], cr_pts[1], cr_pts[2], cr_pts[3], cr_pts[0]]), ink, 2.8)
			var in_pts := PackedVector2Array([
				pos + sd * (r * 0.72) - sp * (r * 0.62), pos + sd * (r * 0.72) + sp * (r * 0.62),
				pos - sd * (r * 0.72) + sp * (r * 0.56), pos - sd * (r * 0.72) - sp * (r * 0.56),
			])
			c.draw_colored_polygon(in_pts, Color("f0be6a"))
			var bt_pts := PackedVector2Array([
				pos + sd * (r * 0.34) - sp * (r * 0.28), pos + sd * (r * 0.34) + sp * (r * 0.28),
				pos - sd * (r * 0.34) + sp * (r * 0.28), pos - sd * (r * 0.34) - sp * (r * 0.28),
			])
			c.draw_colored_polygon(bt_pts, Color("fff068"))
			return true
		"gaster":
			# Gaster Blaster skull firing bright cyan beam bolt!
			c.draw_line(pos - dir * (r * 2.2), pos + dir * (r * 2.6), Color(0.28, 0.92, 1.0, 0.45), r * 1.15)
			c.draw_line(pos - dir * (r * 1.6), pos + dir * (r * 2.4), Color.WHITE, r * 0.48)
			_draw_gaster_blaster(c, pos - dir * (r * 0.55), dir, r * 0.95)
			return true
		"bone":
			# Spinning cartoon skeleton bone with cyan glow!
			c.draw_line(pos - sd * (r * 0.95), pos + sd * (r * 0.95), Color(0.32, 0.88, 1.0, 0.38), r * 0.95)
			c.draw_line(pos - sd * (r * 0.95), pos + sd * (r * 0.95), ink, r * 0.55 + 4.0)
			for sgn in [-1.0, 1.0]:
				var ep := pos + sd * (r * 0.95 * float(sgn))
				c.draw_circle(ep + sp * (r * 0.28), r * 0.34 + 2.0, ink)
				c.draw_circle(ep - sp * (r * 0.28), r * 0.34 + 2.0, ink)
			c.draw_line(pos - sd * (r * 0.95), pos + sd * (r * 0.95), Color("f4f8ff"), r * 0.45)
			for sgn2 in [-1.0, 1.0]:
				var ep2 := pos + sd * (r * 0.95 * float(sgn2))
				c.draw_circle(ep2 + sp * (r * 0.28), r * 0.30, Color("f4f8ff"))
				c.draw_circle(ep2 - sp * (r * 0.28), r * 0.30, Color("f4f8ff"))
			return true
		"bell":
			# Goose's stolen gleaming brass village bell + red ribbon!
			var bell_pts := PackedVector2Array([
				pos + Vector2(-r * 0.42, -r * 0.85), pos + Vector2(r * 0.42, -r * 0.85),
				pos + Vector2(r * 0.95, r * 0.58), pos + Vector2(-r * 0.95, r * 0.58),
			])
			c.draw_colored_polygon(bell_pts, Color("f4c430"))
			c.draw_polyline(PackedVector2Array([bell_pts[0], bell_pts[1], bell_pts[2], bell_pts[3], bell_pts[0]]), ink, 2.8)
			c.draw_circle(pos + Vector2(0.0, r * 0.66), r * 0.28, Color("9a6a12"))
			c.draw_line(pos + Vector2(-r * 0.5, -r * 0.88), pos + Vector2(r * 0.5, -r * 0.88), Color("ff3248"), 4.2)
			c.draw_line(pos + Vector2(-r * 0.35, -r * 0.55), pos + Vector2(-r * 0.52, r * 0.28), Color("fff6a8"), 3.2)
			return true
		"lasagna":
			# Garf's steaming layered pasta/marinara/cheese lasagna brick!
			var lr := Rect2(pos - Vector2(r * 1.0, r * 0.72), Vector2(r * 2.0, r * 1.44))
			c.draw_rect(lr.grow(2.5), ink, true)
			c.draw_rect(lr, Color("f6c252"), true)
			c.draw_rect(Rect2(lr.position.x, lr.position.y + lr.size.y * 0.26, lr.size.x, lr.size.y * 0.22), Color("d63222"), true)
			c.draw_rect(Rect2(lr.position.x, lr.position.y + lr.size.y * 0.62, lr.size.x, lr.size.y * 0.20), Color("d63222"), true)
			c.draw_rect(Rect2(lr.position.x, lr.position.y, lr.size.x, lr.size.y * 0.22), Color("ffe680"), true)
			c.draw_line(pos + Vector2(-r * 0.4, -r * 0.95), pos + Vector2(-r * 0.25, -r * 1.5), Color(1.0, 1.0, 1.0, 0.75), 2.4)
			c.draw_line(pos + Vector2(r * 0.3, -r * 0.95), pos + Vector2(r * 0.45, -r * 1.55), Color(1.0, 1.0, 1.0, 0.75), 2.4)
			return true
		"pickaxe":
			# Spinning pixelated cyan diamond pickaxe!
			c.draw_line(pos - sd * (r * 1.15), pos + sd * (r * 0.95), ink, 8.0)
			c.draw_line(pos - sd * (r * 1.10), pos + sd * (r * 0.90), Color("8c5428"), 4.6)
			var head_c := pos + sd * (r * 0.72)
			var pick_pts := PackedVector2Array([
				head_c - sp * (r * 1.05) - sd * (r * 0.35),
				head_c - sp * (r * 0.55) + sd * (r * 0.35),
				head_c + sp * (r * 0.55) + sd * (r * 0.35),
				head_c + sp * (r * 1.05) - sd * (r * 0.35),
				head_c + sp * (r * 0.45) - sd * (r * 0.08),
				head_c - sp * (r * 0.45) - sd * (r * 0.08),
			])
			c.draw_colored_polygon(pick_pts, Color("48f0ff"))
			c.draw_polyline(pick_pts, ink, 2.4)
			return true
		"music_note":
			# Bold bouncing cel-shaded eighth-note projectile!
			c.draw_circle(pos + Vector2(-r * 0.28, r * 0.45), r * 0.56 + 2.5, ink)
			c.draw_circle(pos + Vector2(-r * 0.28, r * 0.45), r * 0.50, col.lightened(0.2))
			c.draw_line(pos + Vector2(r * 0.16, r * 0.38), pos + Vector2(r * 0.16, -r * 1.05), ink, 7.2)
			c.draw_line(pos + Vector2(r * 0.16, r * 0.38), pos + Vector2(r * 0.16, -r * 1.05), Color("ffe866"), 4.0)
			c.draw_line(pos + Vector2(r * 0.16, -r * 1.02), pos + Vector2(r * 0.92, -r * 0.62), ink, 7.4)
			c.draw_line(pos + Vector2(r * 0.16, -r * 1.02), pos + Vector2(r * 0.92, -r * 0.62), Color("ffe866"), 4.2)
			return true
		"turnip":
			# Adorable smiling Peach-style turnip!
			c.draw_colored_polygon(PackedVector2Array([pos + Vector2(0.0, -r * 0.72), pos + Vector2(-r * 0.58, -r * 1.38), pos + Vector2(-r * 0.10, -r * 1.02)]), Color("3cd658"))
			c.draw_colored_polygon(PackedVector2Array([pos + Vector2(0.0, -r * 0.72), pos + Vector2(r * 0.58, -r * 1.38), pos + Vector2(r * 0.10, -r * 1.02)]), Color("3cd658"))
			c.draw_circle(pos, r * 0.92 + 2.4, ink)
			c.draw_circle(pos, r * 0.88, Color("fff8f0"))
			c.draw_circle(pos + Vector2(-r * 0.28, -r * 0.10), r * 0.13, ink)
			c.draw_circle(pos + Vector2(r * 0.28, -r * 0.10), r * 0.13, ink)
			c.draw_arc(pos + Vector2(0.0, r * 0.08), r * 0.26, 0.2, PI - 0.2, 8, ink, 2.2)
			return true
		"egg":
			# Spotted white-and-green dino egg!
			c.draw_colored_polygon(_ellipse_pts(pos, r * 0.88 + 2.5, r * 1.08 + 2.5, 14), ink)
			c.draw_colored_polygon(_ellipse_pts(pos, r * 0.84, r * 1.04, 14), Color("fffef8"))
			c.draw_circle(pos + Vector2(-r * 0.30, -r * 0.28), r * 0.28, Color("48d858"))
			c.draw_circle(pos + Vector2(r * 0.28, r * 0.22), r * 0.32, Color("48d858"))
			c.draw_circle(pos + Vector2(-r * 0.18, r * 0.50), r * 0.20, Color("48d858"))
			return true
		"card":
			# Spinning Balatro casino playing card with red diamond & gold foil edge!
			var cp := PackedVector2Array([
				pos + sd * (r * 0.98) - sp * (r * 0.68), pos + sd * (r * 0.98) + sp * (r * 0.68),
				pos - sd * (r * 0.98) + sp * (r * 0.68), pos - sd * (r * 0.98) - sp * (r * 0.68),
			])
			c.draw_colored_polygon(cp, Color("fffdf8"))
			c.draw_polyline(PackedVector2Array([cp[0], cp[1], cp[2], cp[3], cp[0]]), Color("ffd43b"), 3.2)
			var dm := PackedVector2Array([
				pos + sd * (r * 0.45), pos + sp * (r * 0.34), pos - sd * (r * 0.45), pos - sp * (r * 0.34),
			])
			c.draw_colored_polygon(dm, Color("e82438"))
			return true
		"coin":
			# Gleaming spinning V1/Wario gold coin!
			var cw := maxf(0.24, absf(cos(spin * 0.7)))
			c.draw_colored_polygon(_ellipse_pts(pos, r * cw + 2.5, r + 2.5, 14), ink)
			c.draw_colored_polygon(_ellipse_pts(pos, r * cw, r, 14), Color("ffd43b"))
			c.draw_colored_polygon(_ellipse_pts(pos, r * cw * 0.55, r * 0.65, 10), Color("fff49c"))
			return true
		"mjolnir":
			# Spinning silver Uru hammer trailing cyan lightning!
			c.draw_line(pos - dir * (r * 2.2), pos, Color(0.45, 0.92, 1.0, 0.52), 7.0)
			c.draw_line(pos - sd * (r * 1.15), pos + sd * (r * 0.35), ink, 7.5)
			c.draw_line(pos - sd * (r * 1.10), pos + sd * (r * 0.35), Color("7c4a24"), 4.2)
			var hc := pos + sd * (r * 0.55)
			var hp := PackedVector2Array([
				hc + sd * (r * 0.52) - sp * (r * 0.82), hc + sd * (r * 0.52) + sp * (r * 0.82),
				hc - sd * (r * 0.52) + sp * (r * 0.82), hc - sd * (r * 0.52) - sp * (r * 0.82),
			])
			c.draw_colored_polygon(hp, Color("b8c6dc"))
			c.draw_polyline(PackedVector2Array([hp[0], hp[1], hp[2], hp[3], hp[0]]), ink, 2.6)
			c.draw_circle(hc, r * 0.24, Color("7ceeff"))
			return true
		"batarang":
			# Spinning jet-black jagged bat-wing boomerang!
			var bp := PackedVector2Array([
				pos + sd * (r * 1.25), pos + sp * (r * 0.45) + sd * (r * 0.35),
				pos + sp * (r * 0.22), pos + sp * (r * 0.45) - sd * (r * 0.35),
				pos - sd * (r * 1.25), pos - sp * (r * 0.42),
			])
			c.draw_colored_polygon(bp, Color("141824"))
			c.draw_polyline(PackedVector2Array([bp[0], bp[1], bp[2], bp[3], bp[4], bp[5], bp[0]]), Color("ffe24a"), 2.0)
			return true
		"saber_spin":
			# Spinning glowing lightsaber blade!
			var sb_col := Color("ff3248") if col.r > col.b else Color("4cf2ff")
			c.draw_line(pos - sd * (r * 1.65), pos + sd * (r * 1.65), Color(sb_col.r, sb_col.g, sb_col.b, 0.46), 14.0)
			c.draw_line(pos - sd * (r * 1.55), pos + sd * (r * 1.55), sb_col, 7.2)
			c.draw_line(pos - sd * (r * 1.45), pos + sd * (r * 1.45), Color.WHITE, 3.0)
			c.draw_line(pos - sd * (r * 0.35), pos + sd * (r * 0.35), Color("303848"), 8.5)
			return true
		"frost_axe":
			# Spinning Leviathan frost-rune battle axe!
			c.draw_line(pos - sd * (r * 1.15), pos + sd * (r * 0.95), ink, 7.5)
			c.draw_line(pos - sd * (r * 1.10), pos + sd * (r * 0.90), Color("7a502c"), 4.2)
			var ax := PackedVector2Array([
				pos + sd * (r * 0.35), pos + sd * (r * 0.95) + sp * (r * 0.95),
				pos + sd * (r * 0.10) + sp * (r * 1.05), pos + sd * (r * 0.20) + sp * (r * 0.25),
			])
			c.draw_colored_polygon(ax, Color("7ceeff"))
			c.draw_polyline(ax, ink, 2.4)
			return true
		"taco_pepper":
			# Flaming red chili pepper projectile!
			c.draw_circle(pos, r * 1.15, Color(1.0, 0.32, 0.10, 0.34))
			c.draw_colored_polygon(PackedVector2Array([
				pos + dir * (r * 1.15), pos - dir * (r * 0.75) + perp * (r * 0.65), pos - dir * (r * 0.95) - perp * (r * 0.45),
			]), Color("e82428"))
			c.draw_line(pos - dir * (r * 0.85), pos - dir * (r * 1.25) - perp * (r * 0.35), Color("38c848"), 4.2)
			return true
		"tennis":
			# Waluigoid's spinning fluorescent-green tennis ball!
			c.draw_circle(pos, r + 2.4, ink)
			c.draw_circle(pos, r, Color("c4ff38"))
			c.draw_arc(pos + sd * (r * 0.55), r * 0.72, spin + 2.2, spin + 4.1, 10, Color.WHITE, 2.6)
			c.draw_arc(pos - sd * (r * 0.55), r * 0.72, spin - 0.9, spin + 0.9, 10, Color.WHITE, 2.6)
			return true
		"peanut":
			# Cartoon golden peanut popgun shot!
			c.draw_circle(pos - dir * (r * 0.42), r * 0.62 + 2.2, ink)
			c.draw_circle(pos + dir * (r * 0.42), r * 0.62 + 2.2, ink)
			c.draw_circle(pos - dir * (r * 0.42), r * 0.58, Color("d9a252"))
			c.draw_circle(pos + dir * (r * 0.42), r * 0.58, Color("e6b668"))
			return true
		"web_ball":
			# Spidey's white criss-cross web glob!
			c.draw_circle(pos, r + 2.2, Color("5a74a8"))
			c.draw_circle(pos, r, Color("f6faff"))
			for wi in 4:
				var wa := float(wi) * PI * 0.25 + spin * 0.25
				c.draw_line(pos - Vector2(cos(wa), sin(wa)) * r, pos + Vector2(cos(wa), sin(wa)) * r, Color("9cb4d8"), 1.8)
			c.draw_arc(pos, r * 0.55, 0.0, TAU, 12, Color("9cb4d8"), 1.6)
			return true
		"biplane_rocket":
			# Vintage crimson-and-cream striped biplane rocket!
			c.draw_circle(pos - dir * (r * 1.25), r * 0.58, Color(1.0, 0.68, 0.20, 0.75))
			var rk := PackedVector2Array([
				pos + dir * (r * 1.45), pos - dir * (r * 0.85) + perp * (r * 0.68), pos - dir * (r * 0.85) - perp * (r * 0.68),
			])
			c.draw_colored_polygon(rk, Color("e02c38"))
			c.draw_polyline(PackedVector2Array([rk[0], rk[1], rk[2], rk[0]]), ink, 2.4)
			c.draw_line(pos + perp * (r * 0.36), pos - perp * (r * 0.36), Color("fff6e0"), 4.5)
			return true
		"fireball_green":
			# Greenigio's neon-emerald spinning plasma fireball!
			c.draw_circle(pos, r * 1.32, Color(0.22, 1.0, 0.42, 0.38))
			c.draw_circle(pos, r, Color("28e658"))
			c.draw_circle(pos + sd * (r * 0.28), r * 0.52, Color("d4ff96"))
			c.draw_circle(pos - sd * (r * 0.28), r * 0.32, Color.WHITE)
			return true
		"fireball_red":
			# Plumbero's classic bouncy Mario red-gold fireball!
			c.draw_circle(pos, r * 1.32, Color(1.0, 0.36, 0.08, 0.42))
			c.draw_circle(pos, r, Color("ff4818"))
			c.draw_circle(pos + sd * (r * 0.28), r * 0.55, Color("ffe848"))
			c.draw_circle(pos - sd * (r * 0.22), r * 0.32, Color.WHITE)
			return true
		"kame_beam":
			# Electric-blue / golden Super-Saiyan Ki blast orb!
			c.draw_line(pos - dir * (r * 2.5), pos, Color(0.30, 0.86, 1.0, 0.45), r * 1.4)
			c.draw_circle(pos, r * 1.35, Color(0.28, 0.86, 1.0, 0.48))
			c.draw_circle(pos, r, Color("4cf2ff"))
			c.draw_circle(pos, r * 0.58, Color.WHITE)
			return true
		"atomic_fire":
			# Roaring Godzilla/Bowsy atomic plasma breath!
			c.draw_line(pos - dir * (r * 2.1), pos, Color(0.32, 0.88, 1.0, 0.42), r * 1.65)
			c.draw_circle(pos, r * 1.30, Color(0.28, 0.72, 1.0, 0.48))
			c.draw_circle(pos, r * 0.92, Color("66e8ff"))
			c.draw_circle(pos, r * 0.46, Color.WHITE)
			return true
		"boomerang":
			# Lonk's spinning blue-and-gold hero boomerang!
			c.draw_polyline(PackedVector2Array([pos - sd * (r * 1.35), pos + sp * (r * 0.92), pos + sd * (r * 1.35)]), ink, 10.5, true)
			c.draw_polyline(PackedVector2Array([pos - sd * (r * 1.25), pos + sp * (r * 0.84), pos + sd * (r * 1.25)]), Color("3898ff"), 6.4, true)
			c.draw_circle(pos + sp * (r * 0.82), 4.2, Color("ffe45c"))
			return true
		"poptart":
			# Nyan Cat's rainbow-trailing strawberry sprinkle pop-tart!
			var rb_cols := [Color("ff3848"), Color("ffa828"), Color("ffe848"), Color("48e868"), Color("48a8ff"), Color("b858ff")]
			for ri in rb_cols.size():
				var off_y := (float(ri) - 2.5) * 3.8
				c.draw_line(pos - dir * (r * 2.8) + perp * off_y, pos + perp * off_y, rb_cols[ri], 3.8)
			var pr_t := Rect2(pos - Vector2(r * 0.95, r * 0.75), Vector2(r * 1.9, r * 1.5))
			c.draw_rect(pr_t.grow(2.2), ink, true)
			c.draw_rect(pr_t, Color("f0be78"), true)
			c.draw_rect(pr_t.grow(-3.0), Color("ff8ce0"), true)
			c.draw_circle(pos + Vector2(-4.0, -2.0), 2.2, Color("ff2468"))
			c.draw_circle(pos + Vector2(4.0, 2.5), 2.2, Color("ff2468"))
			return true
	return false
