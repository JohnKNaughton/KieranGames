extends RefCounted
## BIOSLOP hero models (HEROES agent). Chunky, cute, couch-readable at side view.
##
## API (stable):
##   var Heroes = load("res://scripts/bs_heroes.gd")
##   Heroes.build(hero_id: String, color: Color) -> Node3D
##       Faces +Z, feet at y = 0, ~1.4-1.85 m tall (bs_roster "height").
##       Unknown ids fall back to the first roster hero. `color` = slot colour,
##       shown on a big obvious part (see bs_roster "tint") + a stripe on the gun.
##       The returned node has:
##         pose(state: String, t: float, aim: Vector2) -> void
##             states: idle run jump fall crouch shoot throw hurt die win ride swim float
##             (anything else = idle). t = any running clock in seconds (state
##             time is tracked inside; a clock that jumps backwards just restarts
##             the current state). aim = side-plane aim in MODEL space: x > 0 is
##             forward (the way the model faces), y up. The blaster's barrel
##             points along the true aim: all 12 directions (every 30 deg; the
##             facing follows the stick, so |aim.x| is used, never backwards).
##             Zero aim = straight ahead. Steep aims lift/reach the blaster and
##             tilt it toward the camera (+Z) so it clears head and body; the
##             screen-XY direction stays exact. Standing down-diagonals brace legs.
##             "ride": the node's origin is the SEAT point (the hero sits on it).
##             "die": cartoon spin-out then flop on the back (lies there).
##             Platforming toys (origin stays at the feet; hand_top() gives the
##             global grip point so you can hang the hero from a bar):
##             "swing" both hands up on a bar, body swings as a pendulum under
##             the hands (with t); "zip" left hand up on a zip handle, legs
##             tucked, blaster aims along aim; "climb" hand-over-hand on a
##             chain (with t), blaster stowed; "tumble" slingshot ragdoll
##             somersault + flailing, dizzy face; "bounce" spring launch,
##             stretched tall, arms up, happy face. Blaster is hidden (stowed) in
##             swing/climb/tumble/bounce; muzzle() still returns a point.
##         muzzle() -> Vector3   global barrel-tip position (works out of tree too)
##         hand_top() -> Vector3 global grip point of the raised hand(s)
##   Round 3 states: "wallslide" (back to the wall, hand scraping, knees up,
##     sweat drops), "walljump" (kick-off, ~0.3 s), "cheer" (bouncy happy loop +
##     per-hero flair, FLAIR), "revive" (sparkle-ring pop, ~0.6 s). Idle for
##     4+ s plays the hero's fidget (FIDGET) every 6 s. "hurt" flashes white
##     (material_overlay) and spins dizzy stars over the head (also die/tumble).
##         set_head_scale(f: float), head_scale() -> float   Big Head mutator: scales
##             head + face around the neck (1.0 normal, clamped 0.3..3)
##   Secret ids (bs_meta_heroes.gd: rudder, golden_intern, slop_baron, slopling)
##   build and icon() through that script; other unknown ids fall back to brassie.
##         aim_origin() -> Vector3  blaster swing point: muzzle - aim_origin ~ aim (<5 deg)
##         body_centre() -> Vector3 shoulder centre on the body (<22 deg from aim)
##         hero_id: String, height: float
##   Heroes.icon(hero_id, color, size := 64) -> Texture2D   cheap 2D portrait
##       (ImageTexture, cached) for HUD / lobby: hero face on a slot-colour disc.
##
## Draw calls: ~10 per hero (body+ink, face, eyes, gun+ink, 2 legs+ink, glass).
## Meshes are baked once per (hero, colour) and shared.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")
const Roster = preload("res://scripts/bs_roster.gd")

const INK := Color(0.10, 0.07, 0.13)
const CELEB_DROP := 0.14   # win / cheer blaster drop (m), keeps it off the face
const CELEB_FWD := 0.12    # ... and push out front
const CELEB_DROP_X := {"sprout": 0.12}   # faces painted low on the body: drop further
const STATES := ["idle", "run", "jump", "fall", "crouch", "shoot", "throw", "hurt", "die", "win", "ride", "swim", "float", "swing", "zip", "climb", "tumble", "bounce", "wallslide", "walljump", "cheer", "revive"]
## States where the blaster is stowed and both free arms show.
const ARMS_FREE := ["swing", "climb", "tumble", "bounce"]
const FREE_ARM_LEN := 0.5
## Each hero's goofy idle fidget (after ~4 s standing still) and cheer flair.
const FIDGET := {"brassie": "scratch", "granny": "spin_gun", "zip": "hop", "nines": "look", "blorb": "wobble",
	"moonpie": "tap", "sprout": "headshake", "broc": "stretch", "wren": "look", "momo": "scratch", "pip": "tap"}
const FLAIR := {"brassie": "bonk", "granny": "zap", "zip": "lift", "nines": "bow", "blorb": "jiggle",
	"moonpie": "salute", "sprout": "spin", "broc": "pump", "wren": "twirl", "momo": "banana", "pip": "flap"}
const FIDGET_AFTER := 4.0
static var _fx := {}
static var _flash: StandardMaterial3D

static var _cache := {}
static var _cylc := {}
static var _icons := {}
static var _glass: StandardMaterial3D


# ================================================================ public

const META_PATH := "res://scripts/bs_meta_heroes.gd"


## The secret-hero script (bs_meta_heroes.gd, META) if `id` is one of its heroes.
static func _meta_for(id: String):
	if Roster.ids().find(id) >= 0 or not ResourceLoader.exists(META_PATH):
		return null
	var m = load(META_PATH)
	if m != null and m.has_method("has") and m.has(id):
		return m
	return null


static func build(hero_id: String, color: Color) -> Node3D:
	var id := hero_id
	if Roster.ids().find(id) < 0:
		var meta = _meta_for(id)
		if meta != null:
			return _wear_pick(meta.build(id, color), id, color)
		id = str(Roster.ROSTER[0]["id"])
	var key := "%s|%s" % [id, color.to_html()]
	var k: Dictionary
	if _cache.has(key):
		k = _cache[key]
	else:
		k = _bake(id, color)
		_cache[key] = k
	return _wear_pick(_assemble(id, k), id, color)


## HATS (bs_hats.gd): every built hero wears its saved hat + skin pick (none/classic = untouched).
const HATS_PATH := "res://scripts/bs_hats.gd"
static func _wear_pick(rig: Node3D, id: String, color: Color) -> Node3D:
	if rig != null and ResourceLoader.exists(HATS_PATH):
		var hs = load(HATS_PATH)
		if hs != null:
			hs.apply(rig, id, color)
	return rig


static func icon(hero_id: String, color: Color, size: int = 64) -> Texture2D:
	var key := "%s|%s|%d" % [hero_id, color.to_html(), size]
	if _icons.has(key):
		return _icons[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var shapes: Array = [[0.0, 0.0, 0.98, 0.98, INK], [0.0, 0.0, 0.9, 0.9, color]]
	var meta = _meta_for(hero_id)
	if meta != null and meta.has_method("portrait"):
		shapes.append_array(meta.portrait(hero_id, color))
	else:
		shapes.append_array(_portrait(hero_id, color))
	for y in size:
		for x in size:
			var u := (x + 0.5) / size * 2.0 - 1.0
			var v := 1.0 - (y + 0.5) / size * 2.0
			var col := Color(0, 0, 0, 0)
			for s in shapes:
				var dx: float = (u - float(s[0])) / float(s[2])
				var dy: float = (v - float(s[1])) / float(s[3])
				if dx * dx + dy * dy <= 1.0:
					col = s[4]
			if u * u + v * v > 0.96:
				col = Color(0, 0, 0, 0)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_icons[key] = tex
	return tex


## Portrait recipe: ellipses [cx, cy, rx, ry, colour] in -1..1 (y up), drawn in order.
static func _portrait(id: String, slot: Color) -> Array:
	var skin := Color("f7cfa8")
	var eyes := [[-0.2, 0.0, 0.1, 0.14, INK], [0.2, 0.0, 0.1, 0.14, INK], [-0.17, 0.05, 0.04, 0.04, Color.WHITE], [0.23, 0.05, 0.04, 0.04, Color.WHITE]]
	var out: Array = []
	match id:
		"brassie":
			out = [[0, 0, 0.78, 0.78, Color("d9a441")], [0, -0.02, 0.5, 0.5, Color("a87420")], [0, -0.02, 0.42, 0.42, skin]]
		"granny":
			out = [[0, 0.62, 0.3, 0.24, Color("d8d8e0")], [0, 0, 0.62, 0.62, Color("d8d8e0")], [0, -0.08, 0.52, 0.52, skin], [-0.22, 0.34, 0.16, 0.12, Color("4a4f5a")], [0.22, 0.34, 0.16, 0.12, Color("4a4f5a")], [-0.22, 0.34, 0.1, 0.07, Color("8fe8ff")], [0.22, 0.34, 0.1, 0.07, Color("8fe8ff")]]
		"zip":
			out = [[0, 0.55, 0.62, 0.3, Color("9aa4b4")], [0, 0.88, 0.5, 0.08, Color("ffd23f")], [0, -0.08, 0.58, 0.55, skin]]
		"nines":
			out = [[0, 0.62, 0.6, 0.1, Color("c8d2dc")], [0, 0, 0.66, 0.6, Color("c8d2dc")], [0, -0.02, 0.5, 0.42, Color("1d2230")]]
			eyes = [[-0.2, 0.0, 0.1, 0.12, Color("5ee0ff")], [0.2, 0.0, 0.1, 0.12, Color("5ee0ff")], [0.2, 0.0, 0.17, 0.17, Color("e8c23a")], [0.2, 0.0, 0.11, 0.12, Color("5ee0ff")]]
		"blorb":
			out = [[0, 0, 0.78, 0.78, Color("cfefff")], [0, -0.12, 0.58, 0.55, Color("7ed957")], [0.3, -0.35, 0.1, 0.1, Color("b48ce8")]]
		"moonpie":
			out = [[0, 0, 0.8, 0.8, Color("dff4ff")], [0, 0.3, 0.45, 0.25, Color("6b3f22")], [0, -0.05, 0.48, 0.5, skin]]
		"sprout":
			out = [[0, 0.75, 0.12, 0.25, Color("4fa83d")], [0, -0.05, 0.56, 0.72, Color("f2862a")], [0, 0.42, 0.56, 0.1, slot.lightened(0.25)]]
		"broc":
			out = [[-0.35, 0.45, 0.35, 0.3, Color("3f8f3a")], [0.35, 0.45, 0.35, 0.3, Color("3f8f3a")], [0, 0.55, 0.4, 0.3, Color("3f8f3a")], [0, -0.2, 0.55, 0.58, Color("a6d46e")], [0, 0.75, 0.45, 0.18, slot.darkened(0.15)]]
		"wren":
			out = [[0, 0.05, 0.72, 0.72, Color("9a3f1c")], [0, -0.1, 0.56, 0.56, skin], [0, 0.32, 0.55, 0.22, Color("9a3f1c")]]
		"momo":
			out = [[-0.62, 0.05, 0.22, 0.25, Color("a8774a")], [0.62, 0.05, 0.22, 0.25, Color("a8774a")], [0, 0, 0.62, 0.6, Color("a8774a")], [0, -0.12, 0.48, 0.42, Color("fbe8cc")], [0, 0.66, 0.2, 0.16, slot.darkened(0.25)]]
		"pip":
			out = [[0, 0, 0.7, 0.7, Color("2b2f45")], [0, 0.42, 0.62, 0.36, slot.darkened(0.2)], [0, 0.82, 0.13, 0.13, Color.WHITE], [0, -0.12, 0.48, 0.48, Color("fff6e6")], [0, -0.35, 0.14, 0.09, Color("ffa53a")]]
		_:
			out = [[0, 0, 0.6, 0.6, skin]]
	out.append_array(eyes)
	return out


# ================================================================ bake helpers

static func _cylm(top: float, bot: float, h: float, seg: int = 12) -> CylinderMesh:
	var key := "%.3f|%.3f|%.3f|%d" % [top, bot, h, seg]
	if not _cylc.has(key):
		_cylc[key] = Toon.cyl_mesh(top, bot, h, seg)
	return _cylc[key]


## Tapered cylinder from a (radius r0) to e (radius r1).
static func _seg(b: Dictionary, a: Vector3, e: Vector3, r0: float, r1: float, c: Color, seg: int = 12) -> void:
	var d := e - a
	var h := d.length()
	if h < 0.001:
		return
	var y := d / h
	var x := y.cross(Vector3.BACK) if absf(y.z) < 0.9 else y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	GM.add(b, _cylm(snappedf(r1, 0.005), snappedf(r0, 0.005), snappedf(h, 0.005), seg), Transform3D(Basis(x, y, z), (a + e) * 0.5), c)


static func glass_mat() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.78, 0.93, 1.0, 0.2)
		_glass.rim_enabled = true
		_glass.rim = 0.9
		_glass.rim_tint = 0.2
		_glass.metallic_specular = 0.9
		_glass.roughness = 0.1
		_glass.cull_mode = BaseMaterial3D.CULL_BACK
	return _glass


## Hero spec dict `k` (coords relative to the hips):
##   b fb eb (builders), hc hr hs fo (face), hip, leg{sep r pants boot boot_sc knee},
##   arm{y sw r sleeve hand}, gun{style body trim}, glass [c, r], prop Vector3
static func _new_k() -> Dictionary:
	return {"b": GM.begin(), "fb": GM.begin(), "eb": GM.begin(), "hip": 0.5,
		"hc": Vector3(0, 0.95, 0), "hr": 0.36, "hs": Vector3.ONE, "fo": {},
		"leg": {"sep": 0.13, "r": 0.085, "pants": Color("40465a"), "boot": Color("3a2a22"), "boot_sc": Vector3(1.0, 0.6, 1.35)},
		"arm": {"y": 0.42, "sw": 0.26, "r": 0.075, "sleeve": Color("40465a"), "hand": Color("f7cfa8")},
		"gun": {"style": "blaster", "body": Color("5a6272"), "trim": Color("ffd23f")}}


static func _bake(id: String, col: Color) -> Dictionary:
	var k := _new_k()
	k["col"] = col
	match id:
		"brassie": _brassie(k, col)
		"granny": _granny(k, col)
		"zip": _zip(k, col)
		"nines": _nines(k, col)
		"blorb": _blorb(k, col)
		"moonpie": _moonpie(k, col)
		"sprout": _sprout(k, col)
		"broc": _broc(k, col)
		"wren": _wren(k, col)
		"momo": _momo(k, col)
		"pip": _pip(k, col)
	# face + hurt "> <" + happy "^ ^"
	var hc: Vector3 = k["hc"]
	var hr: float = k["hr"]
	var hs: Vector3 = k["hs"]
	var fo: Dictionary = k["fo"]
	var eo := hc + Vector3(0, 0, hr * hs.z * 0.85)
	CM.face(k["fb"], k["eb"], eo, hc, hr, hs, fo)
	var eu: float = fo.get("eu", 0.37)
	var ev: float = fo.get("ev", -0.05)
	var hb := GM.begin()
	var jb := GM.begin()
	for sx in [-1.0, 1.0]:
		var cx: float = eu * sx
		CM.stroke(hb, hc, hr, hs, [Vector2(cx + 0.1 * sx, ev + 0.07), Vector2(cx - 0.07 * sx, ev), Vector2(cx + 0.1 * sx, ev - 0.07)], hr * 0.05, INK, 0.014)
		CM.stroke(jb, hc, hr, hs, [Vector2(cx - 0.11, ev - 0.05), Vector2(cx, ev + 0.05), Vector2(cx + 0.11, ev - 0.05)], hr * 0.045, INK, 0.014)
	k["eo"] = eo
	k["m_body"] = GM.commit(k["b"])
	k["m_face"] = GM.commit(k["fb"])
	k["m_eyes"] = GM.commit(k["eb"])
	k["m_hurt"] = GM.commit(hb)
	k["m_happy"] = GM.commit(jb)
	_bake_legs(k)
	_bake_gun(k, col)
	if k.has("glass"):
		var gb := GM.begin()
		var g: Array = k["glass"]
		CM.ball(gb, g[1], Color.WHITE, g[0], Vector3.ONE, Vector3.ZERO, 24)
		k["m_glass"] = GM.commit(gb)
	if k.has("prop_b"):
		k["m_prop"] = GM.commit(k["prop_b"])
	for kk in ["b", "fb", "eb", "prop_b"]:
		k.erase(kk)
	return k


static func _bake_legs(k: Dictionary) -> void:
	var lg: Dictionary = k["leg"]
	var hip: float = k["hip"]
	var r: float = lg["r"]
	var b := GM.begin()
	var boot: Color = lg["boot"]
	var bsc: Vector3 = lg["boot_sc"]
	var br: float = r * 1.55
	_seg(b, Vector3(0, 0.02, 0), Vector3(0, -hip + br * bsc.y * 0.9, 0), r * 1.1, r, lg["pants"])
	if lg.has("cuff"):
		CM.cyl(b, r * 1.25, r * 1.25, 0.08, lg["cuff"], Vector3(0, -hip + br * bsc.y + 0.06, 0))
	CM.ball(b, br, boot, Vector3(0, -hip + br * bsc.y, br * 0.35), bsc)
	k["m_leg"] = GM.commit(b)


static func _bake_gun(k: Dictionary, col: Color) -> void:
	var am: Dictionary = k["arm"]
	var gn: Dictionary = k["gun"]
	var sw: float = am["sw"]
	var r: float = am["r"]
	var b := GM.begin()
	var grip := Vector3(0.05, -0.16, 0.3)
	var fore := Vector3(0.05, -0.08, 0.48)
	# arms: shoulders -> hands (the pivot sits on the shoulder line, so arms stay put)
	_seg(b, Vector3(sw, 0, 0), grip + Vector3(0.04, 0.0, -0.02), r * 1.1, r * 0.9, am["sleeve"])
	var bl := GM.begin()          # the fore (left) arm + hand: hidden in "zip"
	_seg(bl, Vector3(-sw, 0, 0), fore + Vector3(-0.07, 0.0, -0.02), r * 1.1, r * 0.9, am["sleeve"])
	if am.has("cuff"):
		CM.ball(b, r * 1.25, am["cuff"], grip + Vector3(0.05, 0.01, -0.07), Vector3(1, 1, 0.8))
		CM.ball(bl, r * 1.25, am["cuff"], fore + Vector3(-0.08, 0.01, -0.07), Vector3(1, 1, 0.8))
	var body: Color = gn["body"]
	var trim: Color = gn["trim"]
	var mz := 0.8
	match str(gn["style"]):
		"tesla":
			# cane-blaster: brass rod, copper coils, a crackling ball
			_seg(b, Vector3(0.05, -0.12, 0.05), Vector3(0.05, -0.08, 0.86), 0.035, 0.035, Color("b8892e"))
			CM.ball(b, 0.06, Color("6b3f22"), Vector3(0.05, -0.12, 0.05))
			for i in 4:
				CM.torus(b, 0.035, 0.075, Color("c96a2a"), Vector3(0.05, -0.1, 0.5 + i * 0.07), Vector3(90, 0, 0))
			CM.torus(b, 0.05, 0.09, col, Vector3(0.05, -0.1, 0.4), Vector3(90, 0, 0))
			CM.ball(b, 0.11, Color("9ff2ff"), Vector3(0.05, -0.08, 0.92))
			CM.ball(b, 0.06, Color.WHITE, Vector3(0.05, -0.08, 0.95))
			mz = 1.0
		"raygun":
			CM.ball(b, 0.13, body, Vector3(0.05, -0.06, 0.38), Vector3(0.9, 0.9, 1.25))
			for i in 3:
				CM.torus(b, 0.07, 0.12 - i * 0.012, trim if i != 1 else col, Vector3(0.05, -0.06, 0.52 + i * 0.07), Vector3(90, 0, 0))
			_seg(b, Vector3(0.05, -0.06, 0.5), Vector3(0.05, -0.06, 0.78), 0.06, 0.025, body)
			CM.ball(b, 0.045, Color("ff6a5a"), Vector3(0.05, -0.06, 0.79))
			_seg(b, Vector3(0.05, -0.12, 0.34), Vector3(0.05, -0.27, 0.28), 0.04, 0.045, trim)
			for sx in [-1.0, 1.0]:
				CM.box(b, Vector3(0.02, 0.12, 0.12), trim, Vector3(0.05 + sx * 0.1, 0.0, 0.32), Vector3(0, 0, -sx * 20))
			mz = 0.84
		_:
			# the chunky blaster: box body, fat barrel, slot stripe, glowing tip
			CM.box(b, Vector3(0.16, 0.2, 0.36), body, Vector3(0.05, -0.06, 0.36))
			CM.box(b, Vector3(0.17, 0.07, 0.3), col, Vector3(0.05, 0.0, 0.36))
			CM.box(b, Vector3(0.09, 0.2, 0.1), body.darkened(0.3), Vector3(0.05, -0.2, 0.28), Vector3(-15, 0, 0))
			_seg(b, Vector3(0.05, -0.05, 0.5), Vector3(0.05, -0.05, 0.76), 0.065, 0.065, body.darkened(0.15))
			CM.torus(b, 0.045, 0.085, trim, Vector3(0.05, -0.05, 0.76), Vector3(90, 0, 0))
			CM.box(b, Vector3(0.06, 0.06, 0.14), body.lightened(0.2), Vector3(0.05, 0.08, 0.3))
			mz = 0.8
	CM.ball(b, r * 1.45, am["hand"], grip, Vector3(1, 1, 1.1))
	CM.ball(bl, r * 1.45, am["hand"], fore, Vector3(1, 1, 1.1))
	k["m_gun"] = GM.commit(b)
	k["m_gun_l"] = GM.commit(bl)
	# one free arm (shoulder pivot at the origin, hanging down -Y), used twice
	var fa := GM.begin()
	_seg(fa, Vector3.ZERO, Vector3(0, -FREE_ARM_LEN, 0), r * 1.1, r * 0.9, am["sleeve"])
	if am.has("cuff"):
		CM.ball(fa, r * 1.25, am["cuff"], Vector3(0, -FREE_ARM_LEN + 0.02, 0))
	CM.ball(fa, r * 1.45, am["hand"], Vector3(0, -FREE_ARM_LEN - 0.04, 0), Vector3(1, 1.1, 1))
	k["m_arm"] = GM.commit(fa)
	k["mz"] = Vector3(0.05, -0.06, mz)


# ================================================================ heroes

static func _brassie(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var fb: Dictionary = k["fb"]
	var suit := Color("6f8da0")
	var brass := Color("d9a441")
	var dark := brass.darkened(0.35)
	var skin := Color("f2c49a")
	k["hip"] = 0.5
	CM.ball(b, 0.37, suit, Vector3(0, 0.28, 0), Vector3(1.05, 1.0, 0.95))
	CM.torus(b, 0.3, 0.4, col, Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1.03, 1.3, 0.98))          # belt
	CM.ball(b, 0.06, brass, Vector3(0, 0.07, 0.39))
	CM.cyl(b, 0.3, 0.4, 0.14, brass, Vector3(0, 0.58, 0))                                            # collar plate
	CM.cyl(b, 0.405, 0.405, 0.06, col, Vector3(0, 0.5, 0))                                           # slot band
	for a in 6:
		var ang := a * TAU / 6.0 + 0.5
		CM.ball(b, 0.035, dark, Vector3(cos(ang) * 0.36, 0.6, sin(ang) * 0.36))
	# the big round helmet
	var hc := Vector3(0, 0.98, 0)
	CM.ball(b, 0.44, brass, hc, Vector3(1, 0.98, 1), Vector3.ZERO, 22)
	CM.cyl(b, 0.07, 0.09, 0.12, dark, hc + Vector3(0, 0.46, -0.05))                                  # air valve
	CM.ball(b, 0.07, brass, hc + Vector3(0, 0.53, -0.05))
	for sx in [-1.0, 1.0]:
		CM.torus(b, 0.1, 0.15, dark, hc + Vector3(sx * 0.4, 0.0, 0.0), Vector3(0, 0, 90))
		CM.ball(b, 0.11, Color("2a4a5c"), hc + Vector3(sx * 0.4, 0, 0), Vector3(0.4, 1, 1))
	CM.cyl(b, 0.05, 0.05, 0.4, dark, hc + Vector3(0, -0.05, -0.43), Vector3(0, 0, 0))                # hose stub
	# porthole: the face looks out of the front window
	var fc := hc + Vector3(0, -0.02, 0.33)
	var fs := Vector3(1.0, 1.0, 0.45)
	CM.ball(b, 0.27, skin, fc, fs, Vector3.ZERO, 20)
	CM.torus(b, 0.27, 0.35, dark, fc + Vector3(0, 0, 0.04), Vector3(90, 0, 0))
	for a in 8:
		var ang := a * TAU / 8.0
		CM.ball(b, 0.03, brass.lightened(0.3), fc + Vector3(cos(ang) * 0.31, sin(ang) * 0.31, 0.1))
	# mustache + glass glint
	for sx in [-1.0, 1.0]:
		var ms := CM.surf(fc, 0.27, fs, 0.13 * sx, -0.35)
		CM.dot(fb, ms[0], ms[1], 0.075, 0.035, Color("6b3a1e"), 0.012, 0, 0, -18 * sx)
	var gl := CM.surf(fc, 0.27, fs, -0.45, 0.5)
	CM.dot(fb, gl[0], gl[1], 0.06, 0.03, Color(1, 1, 1), 0.03, 0, 0, 35)
	k["hc"] = fc
	k["hr"] = 0.27
	k["hs"] = fs
	k["neck"] = 0.62
	k["fo"] = {"eu": 0.38, "ev": 0.1, "ew": 0.2, "eh": 0.27, "iris": Color("2f6a8a"), "mood": "grin", "mouth_v": -0.5, "blush": Color("f59a8a"), "brow": Color("6b3a1e")}
	k["leg"] = {"sep": 0.15, "r": 0.1, "pants": suit, "boot": Color("4a4f5a"), "boot_sc": Vector3(1.15, 0.65, 1.4), "cuff": brass}
	k["arm"] = {"y": 0.45, "sw": 0.33, "r": 0.09, "sleeve": suit, "hand": Color("6b4a32")}
	k["gun"] = {"style": "blaster", "body": Color("3d6d78"), "trim": brass}


static func _granny(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var fb: Dictionary = k["fb"]
	var coat := Color("f4f1ea")
	var skin := Color("f2c8a8")
	var hair := Color("dcdde6")
	k["hip"] = 0.42
	CM.cyl(b, 0.25, 0.38, 0.62, coat, Vector3(0, 0.22, 0))                                     # lab coat
	CM.box(b, Vector3(0.03, 0.5, 0.02), coat.darkened(0.15), Vector3(0, 0.2, 0.31), Vector3(-10, 0, 0))
	CM.box(b, Vector3(0.12, 0.08, 0.03), coat.darkened(0.12), Vector3(0.17, 0.12, 0.31), Vector3(-10, -20, 0))   # pocket
	CM.cyl(b, 0.01, 0.012, 0.12, Color("4fa3ff"), Vector3(0.17, 0.2, 0.32))                     # pen
	CM.torus(b, 0.17, 0.32, col, Vector3(0, 0.5, 0), Vector3.ZERO, Vector3(1, 1.6, 1))         # shawl
	CM.ball(b, 0.2, col, Vector3(0, 0.44, -0.2), Vector3(1.4, 0.8, 0.6))
	var hc := Vector3(0, 0.86, 0)
	var hr := 0.34
	CM.ball(b, hr, skin, hc)
	CM.ball(b, 0.37, hair, hc + Vector3(0, 0.07, -0.06), Vector3(1.04, 0.95, 0.95))
	CM.ball(b, 0.33, hair, hc + Vector3(0, 0.17, 0.1), Vector3(1.0, 0.5, 0.7), Vector3(18, 0, 0))
	CM.ball(b, 0.17, hair, hc + Vector3(0, 0.42, -0.08))                                        # bun
	CM.cyl(b, 0.012, 0.012, 0.3, Color("c96a2a"), hc + Vector3(0, 0.44, -0.08), Vector3(0, 0, 70))
	# goggles on the forehead
	var gy := hc + Vector3(0, 0.2, 0.0)
	CM.torus(b, 0.33, 0.37, INK, gy, Vector3(-12, 0, 0), Vector3(1, 0.6, 1))
	for sx in [-1.0, 1.0]:
		var gs := CM.surf(hc, hr, Vector3.ONE, 0.2 * sx, 0.55)
		CM.torus(b, 0.07, 0.11, Color("4a4f5a"), gs[0] + (gs[1] as Vector3) * 0.03, Vector3(70, 0, 0))
		CM.ball(b, 0.08, Color("8fe8ff"), gs[0] + (gs[1] as Vector3) * 0.04, Vector3(1, 1, 0.4), Vector3(-30, 0, 0))
	# round specs on the nose
	var hs := Vector3.ONE
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = hs
	k["neck"] = 0.62
	k["fo"] = {"eu": 0.33, "ev": -0.04, "ew": 0.16, "eh": 0.2, "iris": Color("5a3a8a"), "mood": "grin", "mouth_v": -0.42, "blush": Color("f59a9a"), "brow": hair.darkened(0.3)}
	for sx in [-1.0, 1.0]:
		var sp := CM.surf(hc, hr, hs, 0.33 * sx, -0.06)
		CM.dot(fb, sp[0], sp[1], 0.085, 0.085, INK, 0.0)
		CM.dot(fb, sp[0], sp[1], 0.07, 0.07, skin.lightened(0.15), 0.002)
	k["leg"] = {"sep": 0.12, "r": 0.06, "pants": Color("d9b8a0"), "boot": Color("6a3a8a"), "boot_sc": Vector3(1.1, 0.6, 1.4)}
	k["arm"] = {"y": 0.42, "sw": 0.26, "r": 0.075, "sleeve": coat, "hand": skin}
	k["gun"] = {"style": "tesla", "body": Color("b8892e"), "trim": Color("c96a2a")}


static func _zip(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var fb: Dictionary = k["fb"]
	var skin := Color("e8b48c")
	var metal := Color("9aa4b4")
	k["hip"] = 0.44
	CM.ball(b, 0.3, col, Vector3(0, 0.25, 0), Vector3(1.0, 1.05, 0.9))                       # jacket
	CM.box(b, Vector3(0.04, 0.4, 0.02), col.darkened(0.35), Vector3(0, 0.25, 0.27))           # zip!
	CM.torus(b, 0.11, 0.2, col.lightened(0.3), Vector3(0, 0.5, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	# jetpack
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.1, 0.1, 0.42, metal, Vector3(sx * 0.12, 0.3, -0.33))
		CM.ball(b, 0.1, metal, Vector3(sx * 0.12, 0.51, -0.33))
		CM.cyl(b, 0.06, 0.09, 0.1, Color("4a4f5a"), Vector3(sx * 0.12, 0.05, -0.33))
		CM.cyl(b, 0.07, 0.0, 0.18, Color("ffb23a"), Vector3(sx * 0.12, -0.08, -0.33), Vector3(180, 0, 0))
	CM.box(b, Vector3(0.36, 0.12, 0.08), Color("e0453a"), Vector3(0, 0.36, -0.27))
	var hc := Vector3(0, 0.84, 0.02)
	var hr := 0.37
	CM.ball(b, hr, skin, hc)
	CM.ball(b, 0.2, Color("6b3f22"), hc + Vector3(0.2, 0.1, 0.25), Vector3(0.9, 0.5, 0.5), Vector3(0, 0, -20))   # fringe tuft
	# bucket helmet + propeller hub
	CM.cyl(b, 0.33, 0.4, 0.3, metal, hc + Vector3(0, 0.3, -0.02), Vector3(-6, 0, 0))
	CM.cyl(b, 0.41, 0.41, 0.05, metal.darkened(0.25), hc + Vector3(0, 0.17, 0.0), Vector3(-6, 0, 0))
	CM.box(b, Vector3(0.1, 0.12, 0.05), Color("ffd23f"), hc + Vector3(0, 0.3, 0.37), Vector3(-6, 0, 0))
	CM.cyl(b, 0.03, 0.03, 0.14, Color("4a4f5a"), hc + Vector3(0, 0.5, -0.04))
	var pb := GM.begin()
	CM.ball(pb, 0.05, Color("e0453a"), Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		CM.ball(pb, 0.2, Color("ffd23f") if sx > 0 else Color("e0453a"), Vector3(sx * 0.2, 0, 0), Vector3(1, 0.12, 0.3), Vector3(0, 0, sx * 10))
	k["prop_b"] = pb
	k["prop"] = hc + Vector3(0, 0.58, -0.04)
	k["hc"] = hc
	k["hr"] = hr
	k["neck"] = 0.42
	k["fo"] = {"eu": 0.36, "ev": -0.06, "ew": 0.21, "eh": 0.28, "iris": Color("3a6ad0"), "mood": "grin", "mouth_v": -0.44, "blush": Color("f59a8a"), "brow": Color("6b3f22")}
	for p in [Vector2(-0.38, -0.3), Vector2(-0.3, -0.34), Vector2(0.3, -0.34), Vector2(0.38, -0.3)]:
		var fs := CM.surf(hc, hr, Vector3.ONE, p.x, p.y)
		CM.dot(fb, fs[0], fs[1], 0.016, 0.016, Color("b8703a"), 0.003)
	k["leg"] = {"sep": 0.12, "r": 0.075, "pants": Color("3b4f86"), "boot": Color("f4f1ea"), "boot_sc": Vector3(1.05, 0.6, 1.45), "cuff": Color("e0453a")}
	k["arm"] = {"y": 0.4, "sw": 0.25, "r": 0.07, "sleeve": col, "hand": skin}
	k["gun"] = {"style": "blaster", "body": Color("e0453a"), "trim": Color("ffd23f")}


static func _nines(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var fb: Dictionary = k["fb"]
	var tux := Color("2a2c3a")
	var silver := Color("c8d2dc")
	k["hip"] = 0.62
	CM.cyl(b, 0.31, 0.24, 0.6, tux, Vector3(0, 0.3, 0))
	CM.ball(b, 0.2, Color("f4f1ea"), Vector3(0, 0.38, 0.17), Vector3(0.85, 1.25, 0.6))         # shirt front
	for i in 3:
		CM.ball(b, 0.025, INK, Vector3(0, 0.22 + i * 0.1, 0.3))
	for sx in [-1.0, 1.0]:                                                                   # tails
		CM.box(b, Vector3(0.12, 0.42, 0.05), tux, Vector3(sx * 0.1, -0.08, -0.22), Vector3(10, 0, sx * 6))
		CM.ball(b, 0.09, col, Vector3(sx * 0.09, 0.62, 0.27), Vector3(1.0, 0.75, 0.5), Vector3(0, 0, sx * 15))   # bowtie
	CM.ball(b, 0.045, col.darkened(0.2), Vector3(0, 0.62, 0.3))
	CM.cyl(b, 0.08, 0.09, 0.12, silver.darkened(0.2), Vector3(0, 0.67, 0))
	var hc := Vector3(0, 0.97, 0)
	var hr := 0.32
	var hs := Vector3(1.12, 0.95, 1.0)
	CM.ball(b, hr, silver, hc, hs, Vector3.ZERO, 20)
	var sc := hc + Vector3(0, -0.01, 0.16)
	var ss := Vector3(1.0, 0.82, 0.55)
	CM.ball(b, 0.27, Color("1d2230"), sc, ss, Vector3.ZERO, 20)                              # screen face
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.07, 0.07, 0.06, silver.darkened(0.3), hc + Vector3(sx * 0.36, 0, 0), Vector3(0, 0, 90))
	# tray with a teacup balanced on the head
	CM.cyl(b, 0.34, 0.34, 0.03, silver.lightened(0.2), hc + Vector3(0, 0.33, 0), Vector3(0, 0, -6))
	CM.cyl(b, 0.07, 0.055, 0.1, Color.WHITE, hc + Vector3(-0.08, 0.41, 0.04))
	CM.torus(b, 0.025, 0.045, Color.WHITE, hc + Vector3(-0.16, 0.41, 0.04), Vector3(90, 0, 0))
	CM.ball(b, 0.06, Color("f2c86a"), hc + Vector3(0.14, 0.38, -0.03), Vector3(1.2, 0.5, 1.2))   # biscuit
	k["hc"] = sc
	k["hr"] = 0.27
	k["hs"] = ss
	k["neck"] = 0.69
	k["fo"] = {"eu": 0.38, "ev": 0.05, "ew": 0.17, "bead": true, "iris": Color("4fd8ff"), "mood": "smile", "mouth_v": -0.45, "mouth_col": Color("4fd8ff")}
	var mo := CM.surf(sc, 0.27, ss, 0.38, 0.05)
	var n: Vector3 = mo[1]
	CM.torus(b, 0.055, 0.075, Color("e8c23a"), (mo[0] as Vector3) + n * 0.03, Vector3(90, 18, 0))
	_seg(b, (mo[0] as Vector3) + Vector3(0.06, -0.05, 0.02), hc + Vector3(0.3, -0.25, 0.05), 0.008, 0.008, Color("e8c23a"), 6)
	var gl := CM.surf(sc, 0.27, ss, -0.5, 0.45)
	CM.dot(fb, gl[0], gl[1], 0.05, 0.02, Color(1, 1, 1, 1), 0.02, 0, 0, 30)
	k["leg"] = {"sep": 0.12, "r": 0.06, "pants": tux, "boot": Color("15161e"), "boot_sc": Vector3(1.0, 0.55, 1.6)}
	k["arm"] = {"y": 0.5, "sw": 0.3, "r": 0.06, "sleeve": tux, "hand": Color.WHITE, "cuff": col}
	k["gun"] = {"style": "blaster", "body": silver.darkened(0.15), "trim": Color("4fd8ff")}


static func _blorb(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var goo := Color("7ed957")
	var spot := Color("b48ce8")
	k["hip"] = 0.34
	CM.ball(b, 0.42, goo, Vector3(0, 0.26, 0), Vector3(1.08, 0.95, 1.0), Vector3.ZERO, 20)
	for p in [Vector3(0.3, -0.05, 0.22), Vector3(-0.32, 0.0, 0.18), Vector3(0.05, -0.1, 0.32), Vector3(-0.2, -0.08, -0.25)]:
		CM.ball(b, 0.12, goo, p, Vector3(0.8, 1.3, 0.8))
	for p in [Vector3(0.25, 0.3, 0.33), Vector3(-0.3, 0.42, 0.25), Vector3(0.0, 0.1, 0.4), Vector3(-0.15, 0.3, -0.38)]:
		CM.ball(b, 0.06, spot, p, Vector3(1, 1, 0.5))
	CM.cyl(b, 0.32, 0.36, 0.12, Color("8a98a8"), Vector3(0, 0.6, 0))                      # bowl base
	CM.torus(b, 0.3, 0.4, col, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1, 1.4, 1))       # slot collar
	var hc := Vector3(0, 0.98, 0.0)
	var hr := 0.3
	CM.ball(b, hr, goo, hc, Vector3(1.05, 1.0, 1.0))
	CM.ball(b, 0.16, goo, hc + Vector3(0, -0.24, 0), Vector3(1.4, 0.7, 1.2))
	CM.ball(b, 0.07, goo, hc + Vector3(0.05, 0.33, 0), Vector3(1, 1.4, 1))                 # little curl
	CM.ball(b, 0.05, spot, hc + Vector3(0.12, 0.42, 0))
	k["glass"] = [hc + Vector3(0, 0.02, 0), 0.44]
	k["neck"] = 0.7
	var gl := CM.surf(hc + Vector3(0, 0.02, 0), 0.44, Vector3.ONE, -0.45, 0.5)
	CM.dot(k["fb"], gl[0], gl[1], 0.1, 0.04, Color.WHITE, 0.0, 0, 0, 35)
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = Vector3(1.05, 1.0, 1.0)
	k["fo"] = {"eu": 0.36, "ev": 0.02, "ew": 0.24, "eh": 0.3, "iris": Color("6a3ab0"), "mood": "grin", "mouth_v": -0.42, "blush": Color("ff8fb0"), "lash": false}
	k["leg"] = {"sep": 0.16, "r": 0.1, "pants": goo.darkened(0.1), "boot": goo.darkened(0.2), "boot_sc": Vector3(1.2, 0.55, 1.4)}
	k["arm"] = {"y": 0.36, "sw": 0.36, "r": 0.08, "sleeve": goo, "hand": goo.lightened(0.15)}
	k["gun"] = {"style": "blaster", "body": spot.darkened(0.25), "trim": goo.lightened(0.3)}


static func _moonpie(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var suit := Color("f4f1ea")
	var skin := Color("f2c49a")
	var red := Color("e0453a")
	k["hip"] = 0.5
	CM.ball(b, 0.36, suit, Vector3(0, 0.3, 0), Vector3(1.05, 1.1, 0.95))
	CM.torus(b, 0.3, 0.39, col, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.05, 1.2, 1.0))           # belt stripe
	CM.box(b, Vector3(0.1, 0.5, 0.03), col, Vector3(0.0, 0.33, 0.33), Vector3(-6, 0, 0))              # chest stripe
	CM.box(b, Vector3(0.24, 0.16, 0.08), Color("9aa4b4"), Vector3(0, 0.32, 0.34))                     # chest box
	CM.ball(b, 0.03, red, Vector3(-0.06, 0.34, 0.39))
	CM.ball(b, 0.03, Color("ffd23f"), Vector3(0.03, 0.34, 0.39))
	CM.ball(b, 0.03, Color("5ed46a"), Vector3(0.1, 0.3, 0.39))
	# retro rocket pack with fins
	CM.cyl(b, 0.14, 0.14, 0.5, Color("c8d2dc"), Vector3(0, 0.34, -0.36))
	CM.cyl(b, 0.0, 0.14, 0.2, red, Vector3(0, 0.69, -0.36))
	for sx in [-1.0, 1.0]:
		CM.box(b, Vector3(0.03, 0.26, 0.16), red, Vector3(sx * 0.17, 0.12, -0.4), Vector3(0, 0, sx * 25))
	CM.cyl(b, 0.25, 0.3, 0.1, Color("c8d2dc"), Vector3(0, 0.63, 0))                                  # neck ring
	var hc := Vector3(0, 0.98, 0.02)
	var hr := 0.3
	var hs := Vector3(0.98, 1.05, 1.0)
	CM.ball(b, hr, skin, hc, hs)
	CM.ball(b, 0.27, Color("6b3f22"), hc + Vector3(0, 0.14, -0.04), Vector3(1.12, 0.75, 1.1))
	CM.ball(b, 0.15, Color("6b3f22"), hc + Vector3(0.05, 0.27, 0.16), Vector3(1.3, 0.7, 1.1), Vector3(-20, 0, -10))  # quiff
	CM.ball(b, 0.16, skin, hc + Vector3(0, -0.2, 0.1), Vector3(1.35, 0.6, 1.0))                          # square jaw
	k["glass"] = [hc + Vector3(0, 0.0, 0.0), 0.44]
	var gl := CM.surf(hc, 0.44, Vector3.ONE, -0.45, 0.5)
	CM.dot(k["fb"], gl[0], gl[1], 0.1, 0.04, Color.WHITE, 0.0, 0, 0, 35)
	CM.torus(b, 0.035, 0.06, Color("c8d2dc"), hc + Vector3(0, 0.46, 0))
	CM.ball(b, 0.05, red, hc + Vector3(0, 0.5, 0))
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = hs
	k["fo"] = {"eu": 0.36, "ev": 0.02, "ew": 0.19, "eh": 0.25, "iris": Color("2f6ad0"), "mood": "grin", "mouth_v": -0.5, "brow": Color("6b3f22"), "lash": false}
	k["leg"] = {"sep": 0.14, "r": 0.095, "pants": suit, "boot": Color("9aa4b4"), "boot_sc": Vector3(1.1, 0.65, 1.35), "cuff": col}
	k["arm"] = {"y": 0.46, "sw": 0.32, "r": 0.085, "sleeve": suit, "hand": Color("9aa4b4")}
	k["gun"] = {"style": "raygun", "body": Color("c8d2dc"), "trim": red}


static func _sprout(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var og := Color("f2862a")
	var leaf := Color("4fa83d")
	k["hip"] = 0.36
	CM.cyl(b, 0.38, 0.13, 1.0, og, Vector3(0, 0.45, 0), Vector3.ZERO, 16)
	CM.ball(b, 0.13, og, Vector3(0, -0.05, 0))
	CM.ball(b, 0.38, og, Vector3(0, 0.95, 0), Vector3(1, 0.32, 1))
	for i in 3:
		CM.ball(b, 0.09, leaf, Vector3((i - 1) * 0.11, 1.18, 0), Vector3(0.8, 2.3, 0.8), Vector3(0, 0, (i - 1) * -24))
	for y in [0.2, 0.42]:
		CM.cyl(b, 0.01, 0.01, 0.12, og.darkened(0.25), Vector3(0.18, y, 0.2), Vector3(0, 0, 90))
	CM.torus(b, 0.33, 0.41, col, Vector3(0, 0.88, 0), Vector3.ZERO, Vector3(1, 1.5, 1))        # headband
	CM.ball(b, 0.08, col, Vector3(-0.1, 0.86, -0.4), Vector3(1.4, 0.6, 0.6), Vector3(0, 0, 30))
	CM.ball(b, 0.08, col, Vector3(0.05, 0.82, -0.42), Vector3(1.4, 0.6, 0.6), Vector3(0, 0, -30))
	# bandolier
	CM.torus(b, 0.27, 0.33, Color("6b3f22"), Vector3(0, 0.38, 0), Vector3(0, 0, 38), Vector3(1, 1, 1.12))
	for i in 4:
		var a := -0.9 + i * 0.35
		CM.ball(b, 0.035, Color("e8c23a"), Vector3(sin(a) * 0.26, 0.38 + cos(a) * 0.2, 0.31), Vector3(0.8, 1.6, 0.8), Vector3(0, 0, 38))
	var hc := Vector3(0, 0.66, 0)
	var hr := 0.32
	k["hc"] = hc
	k["hr"] = hr
	k["fo"] = {"eu": 0.38, "ev": 0.0, "ew": 0.23, "eh": 0.29, "iris": Color("3a2416"), "mood": "grin", "mouth_v": -0.42, "blush": Color("ff8f6a"), "brow": Color("8a3a10"), "lash": false}
	k["leg"] = {"sep": 0.1, "r": 0.06, "pants": Color("5a6a3a"), "boot": Color("3a3a2a"), "boot_sc": Vector3(1.1, 0.6, 1.4)}
	k["arm"] = {"y": 0.42, "sw": 0.29, "r": 0.055, "sleeve": og, "hand": og.lightened(0.1)}
	k["gun"] = {"style": "blaster", "body": Color("5a6a3a"), "trim": Color("e8c23a")}


static func _broc(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var fb: Dictionary = k["fb"]
	var stalk := Color("a6d46e")
	var fl := Color("3f8f3a")
	k["hip"] = 0.42
	CM.cyl(b, 0.32, 0.36, 0.72, stalk, Vector3(0, 0.32, 0))
	CM.torus(b, 0.3, 0.38, Color("5a6a3a"), Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1, 1.2, 1))      # belt
	CM.ball(b, 0.06, Color("e8c23a"), Vector3(0, 0.0, 0.37))
	CM.ball(b, 0.36, fl, Vector3(0, 0.92, 0))
	for i in 6:
		var ang := i * TAU / 6.0 + 0.3
		CM.ball(b, 0.25, fl if i % 2 == 0 else fl.lightened(0.1), Vector3(cos(ang) * 0.32, 0.78, sin(ang) * 0.3))
	# the beret (slot colour) with a gold badge
	CM.ball(b, 0.34, col, Vector3(0.06, 1.18, 0), Vector3(1.12, 0.36, 1.05), Vector3(0, 0, -14))
	CM.ball(b, 0.05, col.darkened(0.3), Vector3(0.06, 1.3, 0.0))
	CM.ball(b, 0.065, Color("e8c23a"), Vector3(-0.12, 1.16, 0.3), Vector3(1, 1, 0.4), Vector3(-20, 0, 0))
	var hc := Vector3(0, 0.34, 0)
	var hr := 0.36
	k["hc"] = hc
	k["hr"] = hr
	k["fo"] = {"eu": 0.38, "ev": 0.12, "ew": 0.2, "eh": 0.26, "iris": Color("3a2416"), "mood": "grump", "mouth_v": -0.36, "brow": Color("1f4a1c"), "lash": false}
	for sx in [-1.0, 1.0]:
		var ms := CM.surf(hc, hr, Vector3.ONE, 0.12 * sx, -0.18)
		CM.dot(fb, ms[0], ms[1], 0.09, 0.04, Color("2f6a2a"), 0.012, 0, 0, -15 * sx)
	k["leg"] = {"sep": 0.13, "r": 0.075, "pants": Color("5a6a3a"), "boot": Color("2a2420"), "boot_sc": Vector3(1.1, 0.65, 1.4)}
	k["arm"] = {"y": 0.48, "sw": 0.33, "r": 0.065, "sleeve": stalk, "hand": stalk.lightened(0.15)}
	k["gun"] = {"style": "blaster", "body": Color("4a5a3a"), "trim": Color("e8c23a")}


static func _wren(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var skin := Color("f7cfa8")
	var dress := Color("2aa198")
	var hair := Color("9a3f1c")
	var leather := Color("a8703a")
	k["hip"] = 0.44
	CM.cyl(b, 0.25, 0.3, 0.32, dress, Vector3(0, 0.36, 0))
	CM.cyl(b, 0.29, 0.44, 0.42, dress, Vector3(0, 0.02, 0))
	CM.cyl(b, 0.3, 0.3, 0.07, leather.darkened(0.3), Vector3(0, 0.22, 0))
	CM.ball(b, 0.15, leather, Vector3(-0.36, 0.02, 0.03), Vector3(0.6, 1.0, 0.95))
	CM.cyl(b, 0.08, 0.09, 0.12, skin, Vector3(0, 0.55, 0))
	var hc := Vector3(0, 0.88, 0)
	var hr := 0.37
	var hs := Vector3(1.0, 0.95, 0.96)
	CM.ball(b, hr, skin, hc, hs)
	CM.ball(b, 0.42, hair, hc + Vector3(0, 0.07, -0.07), Vector3(1.05, 0.85, 1.0))
	CM.ball(b, 0.41, hair, hc + Vector3(0, -0.09, -0.11), Vector3(1.1, 0.62, 0.92))
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.19, hair, hc + Vector3(0.32 * sx, -0.14, 0.06), Vector3(0.55, 0.95, 0.95), Vector3(0, 0, 8 * sx))
	CM.ball(b, 0.36, hair, hc + Vector3(0, 0.19, 0.14), Vector3(1.04, 0.44, 0.62), Vector3(14, 0, 0))
	CM.torus(b, 0.14, 0.27, col, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1, 0.85, 1))        # scarf
	CM.box(b, Vector3(0.15, 0.36, 0.05), col, Vector3(0.12, 0.42, -0.27), Vector3(15, 0, 8))
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = hs
	k["fo"] = {"eu": 0.36, "ev": -0.07, "ew": 0.2, "eh": 0.27, "iris": Color("2f8a6a"), "brow": hair.darkened(0.3), "blush": Color("f59a9a"), "mood": "smile", "mouth_v": -0.42}
	k["leg"] = {"sep": 0.12, "r": 0.065, "pants": skin, "boot": Color("6b3f22"), "boot_sc": Vector3(1.0, 0.7, 1.35)}
	k["arm"] = {"y": 0.48, "sw": 0.3, "r": 0.065, "sleeve": Color("f6edd6"), "hand": skin}
	k["gun"] = {"style": "blaster", "body": Color("3a7a8a"), "trim": Color("f28a1e")}


static func _momo(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var fur := Color("a8774a")
	var cream := fur.lerp(Color("fbe8cc"), 0.7)
	k["hip"] = 0.34
	CM.ball(b, 0.33, fur, Vector3(0, 0.2, 0), Vector3(1.0, 1.1, 0.92))
	CM.ball(b, 0.23, cream, Vector3(0, 0.18, 0.2), Vector3(1.0, 1.15, 0.6))
	var tb := [Vector3(0, 0.0, -0.3), Vector3(0.0, -0.05, -0.5), Vector3(0.0, 0.15, -0.62), Vector3(0.0, 0.35, -0.6), Vector3(0.0, 0.42, -0.45)]
	for i in tb.size() - 1:
		_seg(b, tb[i], tb[i + 1], 0.06, 0.055, fur)
	var hc := Vector3(0, 0.78, 0.04)
	var hr := 0.4
	var hs := Vector3(1.05, 0.95, 0.95)
	CM.ball(b, hr, fur, hc, hs)
	for sx in [-1.0, 1.0]:
		CM.ball(b, hr * 0.48, cream, hc + Vector3(hr * 0.33 * sx, hr * 0.12, hr * 0.62), Vector3(1.0, 1.05, 0.55))
		CM.ball(b, hr * 0.38, fur, hc + Vector3(hr * 1.05 * sx, hr * 0.1, 0), Vector3(0.55, 1.0, 0.9))
		CM.ball(b, hr * 0.24, cream, hc + Vector3(hr * 1.13 * sx, hr * 0.1, 0.03), Vector3(0.45, 1.0, 0.8))
	CM.ball(b, hr * 0.55, cream, hc + Vector3(0, -hr * 0.38, hr * 0.62), Vector3(1.25, 0.85, 0.7))
	CM.cyl(b, 0.15, 0.2, 0.22, col, hc + Vector3(0, hr * 0.92, -0.02), Vector3(-8, 0, 6))          # fez
	CM.cyl(b, 0.01, 0.01, 0.16, Color("ffd23f"), hc + Vector3(0.1, hr * 0.92 + 0.05, -0.02), Vector3(0, 0, -60))
	CM.ball(b, 0.035, Color("ffd23f"), hc + Vector3(0.17, hr * 0.92 - 0.02, -0.02))
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = hs
	k["fo"] = {"eu": 0.33, "ev": 0.06, "ew": 0.2, "eh": 0.26, "iris": Color("5a3418"), "brow": fur.darkened(0.45), "blush": Color("ff8f9a"), "mouth_v": -0.5, "mood": "grin"}
	k["leg"] = {"sep": 0.15, "r": 0.07, "pants": fur, "boot": fur.darkened(0.1), "boot_sc": Vector3(1.0, 0.6, 1.4)}
	k["arm"] = {"y": 0.34, "sw": 0.3, "r": 0.065, "sleeve": fur, "hand": cream}
	k["gun"] = {"style": "blaster", "body": Color("e8c23a"), "trim": Color("6b3f22")}


static func _pip(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var fb: Dictionary = k["fb"]
	var navy := Color("2b2f45")
	var belly := Color("fff6e6")
	var orange := Color("ffa53a")
	k["hip"] = 0.24
	CM.ball(b, 0.38, navy, Vector3(0, 0.36, 0), Vector3(1.0, 1.18, 0.95), Vector3.ZERO, 20)
	CM.ball(b, 0.3, belly, Vector3(0, 0.3, 0.13), Vector3(1.0, 1.15, 0.85))
	CM.box(b, Vector3(0.08, 0.04, 0.22), navy, Vector3(0, 0.0, -0.36), Vector3(-30, 0, 0))     # tail
	var hc := Vector3(0, 0.84, 0.02)
	var hr := 0.32
	CM.ball(b, hr, navy, hc, Vector3(1.05, 0.98, 1.0))
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.16, belly, hc + Vector3(0.12 * sx, -0.04, 0.17), Vector3(1.0, 1.15, 0.8))
	CM.torus(b, 0.2, 0.3, col, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1.05, 1.5, 1))        # scarf
	CM.ball(b, 0.3, col, hc + Vector3(0, 0.16, -0.03), Vector3(1.1, 0.62, 1.05), Vector3(-12, 0, 0))   # beanie
	CM.torus(b, 0.27, 0.34, col.lightened(0.35), hc + Vector3(0, 0.13, 0.0), Vector3(-12, 0, 0), Vector3(1.05, 1.2, 1.0))
	CM.ball(b, 0.09, Color.WHITE, hc + Vector3(0, 0.38, -0.08))
	CM.box(b, Vector3(0.13, 0.3, 0.05), col, Vector3(-0.15, 0.45, -0.28), Vector3(20, 0, -15))
	var bk := CM.surf(hc, hr, Vector3(1.05, 0.98, 1.0), 0.0, -0.28)
	CM.cyl(b, 0.0, 0.07, 0.16, orange, (bk[0] as Vector3) + Vector3(0, 0, 0.05), Vector3(90, 0, 0))
	CM.ball(b, 0.035, Color("e0453a"), hc + Vector3(0, -0.12, 0.38))
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = Vector3(1.05, 0.98, 1.0)
	k["neck"] = 0.5
	k["fo"] = {"eu": 0.34, "ev": 0.08, "ew": 0.17, "eh": 0.23, "iris": Color("2a1d24"), "mood": "smile", "skip_mouth": true, "blush": Color("ff8fb0"), "brow": INK, "lash": false}
	k["leg"] = {"sep": 0.13, "r": 0.06, "pants": navy, "boot": orange, "boot_sc": Vector3(1.3, 0.45, 1.6)}
	k["arm"] = {"y": 0.44, "sw": 0.34, "r": 0.07, "sleeve": navy, "hand": navy.lightened(0.15)}
	k["gun"] = {"style": "blaster", "body": Color("4fa3ff").darkened(0.2), "trim": orange}


# ================================================================ assembly

static func _mi(parent: Node3D, mesh: Mesh, kind: String, nm: String) -> MeshInstance3D:
	var mi := CM.place(parent, mesh, kind, nm, 0.0)
	mi.lod_bias = 6.0
	if kind == "flat":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Shared effect meshes (not colour-specific): dizzy stars, sweat drops,
## revive sparkle ring, Momo's banana, Granny's zap.
static func fx_meshes() -> Dictionary:
	if not _fx.is_empty():
		return _fx
	var st := GM.begin()
	for i in 5:
		var a := i * TAU / 5.0
		var c := Vector3(cos(a) * 0.3, sin(a * 2.0) * 0.03, sin(a) * 0.3)
		CM.ball(st, 0.075, Color("ffe14a"), c, Vector3(1, 1, 0.45))
		for j in 5:
			var b := j * TAU / 5.0
			CM.ball(st, 0.035, Color("ffe14a"), c + Vector3(cos(b) * 0.07, sin(b) * 0.07, 0), Vector3(1.6, 0.6, 0.4), Vector3(0, 0, rad_to_deg(b) + 90))
	_fx["stars"] = GM.commit(st)
	var sw := GM.begin()
	for sx in [-1.0, 1.0]:
		CM.ball(sw, 0.06, Color("8fd8ff"), Vector3(sx * 0.0, 0, 0), Vector3(0.8, 1.0, 0.8))
		CM.cyl(sw, 0.0, 0.05, 0.08, Color("8fd8ff"), Vector3(0, 0.06, 0))
		CM.ball(sw, 0.018, Color.WHITE, Vector3(-0.02, 0.01, 0.04))
	_fx["sweat"] = GM.commit(sw)
	var sp := GM.begin()
	for i in 12:
		var a := i * TAU / 12.0
		var col := Color("fff6a0") if i % 2 == 0 else Color("ffffff")
		CM.ball(sp, 0.09 if i % 2 == 0 else 0.06, col, Vector3(cos(a) * 0.8, sin(a) * 0.8, 0), Vector3(1, 1, 0.5))
		if i % 3 == 0:
			CM.ball(sp, 0.05, Color("ff8fd0"), Vector3(cos(a + 0.26) * 0.55, sin(a + 0.26) * 0.55, 0.05))
	_fx["sparkle"] = GM.commit(sp)
	var bn := GM.begin()
	for i in 5:
		var a := -0.9 + i * 0.45
		CM.ball(bn, 0.07, Color("ffd84a"), Vector3(sin(a) * 0.18, -cos(a) * 0.18 + 0.18, 0), Vector3(1, 1, 1))
	CM.ball(bn, 0.03, Color("6b4a22"), Vector3(sin(-0.9) * 0.18 - 0.02, -cos(-0.9) * 0.18 + 0.2, 0))
	_fx["banana"] = GM.commit(bn)
	var zp := GM.begin()
	for i in 7:
		var a := i * 2.4
		CM.ball(zp, 0.05 + (i % 3) * 0.02, Color("bff8ff") if i % 2 == 0 else Color("6ae0ff"), Vector3(cos(a) * 0.18, sin(a * 1.3) * 0.18, sin(a) * 0.1))
	_fx["zap"] = GM.commit(zp)
	return _fx


static func flash_mat() -> StandardMaterial3D:
	if _flash == null:
		_flash = StandardMaterial3D.new()
		_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash.albedo_color = Color(1, 1, 1, 0.85)
	return _flash


static func _fx_node(parent: Node3D, mesh: Mesh, nm: String, pos: Vector3, ink: bool = true) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	var mi := CM.place(n, mesh, "body" if ink else "noline", "", 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	return n


## Splits the baked body into body + head (triangles whose centre is above the
## neck line) once per cached spec, so set_head_scale() can grow the head alone.
## Works for any spec with m_body / hc / hr / hs (bs_meta_heroes too).
static func _ensure_head(k: Dictionary) -> void:
	if k.has("m_head"):
		return
	var hc: Vector3 = k["hc"]
	var hr: float = k["hr"]
	var hs: Vector3 = k["hs"]
	var neck: float = float(k.get("neck", hc.y - hr * hs.y * 0.95))
	k["neck"] = neck
	var am: ArrayMesh = k["m_body"]
	if am == null or am.get_surface_count() == 0:
		k["m_head"] = null
		k["m_trunk"] = am
		return
	var arr := am.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var tv := PackedVector3Array()
	var tn := PackedVector3Array()
	var tc := PackedColorArray()
	var ti := PackedInt32Array()
	var hv := PackedVector3Array()
	var hn := PackedVector3Array()
	var hcol := PackedColorArray()
	var hi := PackedInt32Array()
	var tmap := PackedInt32Array()
	tmap.resize(v.size())
	tmap.fill(-1)
	var hmap := tmap.duplicate()
	var up := Vector3(0, neck, 0)
	var tri := 0
	while tri + 2 < idx.size():
		var a := idx[tri]
		var b2 := idx[tri + 1]
		var e := idx[tri + 2]
		var is_head := (v[a].y + v[b2].y + v[e].y) / 3.0 > neck
		for vi in [a, b2, e]:
			if is_head:
				if hmap[vi] < 0:
					hmap[vi] = hv.size()
					hv.append(v[vi] - up)
					hn.append(n[vi])
					hcol.append(c[vi])
				hi.append(hmap[vi])
			else:
				if tmap[vi] < 0:
					tmap[vi] = tv.size()
					tv.append(v[vi])
					tn.append(n[vi])
					tc.append(c[vi])
				ti.append(tmap[vi])
		tri += 3
	var outs := [{"v": tv, "n": tn, "c": tc, "i": ti}, {"v": hv, "n": hn, "c": hcol, "i": hi}]
	k["m_trunk"] = GM.commit(outs[0])
	k["m_head"] = GM.commit(outs[1])


static func _assemble(id: String, k: Dictionary) -> Node3D:
	var rig := HeroRig.new()
	rig.name = "Hero_" + id
	rig.hero_id = id
	rig.height = float(Roster.by_id(id).get("height", 1.7))
	var spin := Node3D.new()
	spin.name = "Spin"
	rig.add_child(spin)
	var hip: float = k["hip"]
	var hips := Node3D.new()
	hips.name = "Hips"
	hips.position.y = hip
	spin.add_child(hips)
	var torso := Node3D.new()
	torso.name = "Torso"
	hips.add_child(torso)
	_ensure_head(k)
	var nv := Vector3(0, float(k["neck"]), 0)
	_mi(torso, k["m_trunk"], "body", "Body")
	# the head pivots at the neck (set_head_scale grows it from there)
	var head := Node3D.new()
	head.name = "Head"
	head.position = nv
	torso.add_child(head)
	if k["m_head"] != null:
		_mi(head, k["m_head"], "body", "HeadMesh")
	var fm := _mi(head, k["m_face"], "flat", "Face")
	fm.position = -nv
	var eyes := Node3D.new()
	eyes.name = "Eyes"
	eyes.position = (k["eo"] as Vector3) - nv
	head.add_child(eyes)
	var em := _mi(eyes, k["m_eyes"], "flat", "")
	em.position = Vector3.ZERO
	var hurt := _mi(head, k["m_hurt"], "flat", "EyesHurt")
	hurt.position = -nv
	hurt.visible = false
	var happy := _mi(head, k["m_happy"], "flat", "EyesHappy")
	happy.position = -nv
	happy.visible = false
	rig.head = head
	if k.has("m_glass"):
		var gmi := MeshInstance3D.new()
		gmi.name = "Glass"
		gmi.mesh = k["m_glass"]
		gmi.material_override = glass_mat()
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gmi.position = -nv
		head.add_child(gmi)
	if k.has("m_prop"):
		var pr := Node3D.new()
		pr.name = "Prop"
		pr.position = (k["prop"] as Vector3) - nv
		head.add_child(pr)
		_mi(pr, k["m_prop"], "body", "")
		rig.prop = pr
	var lg: Dictionary = k["leg"]
	var legs: Array = []
	for sx in [-1.0, 1.0]:
		var lp := Node3D.new()
		lp.name = "LegL" if sx < 0 else "LegR"
		lp.position = Vector3(float(lg["sep"]) * sx, 0, 0)
		hips.add_child(lp)
		_mi(lp, k["m_leg"], "body", "")
		legs.append(lp)
	var am: Dictionary = k["arm"]
	var gun := Node3D.new()
	gun.name = "Gun"
	gun.position = Vector3(0, float(am["y"]), 0.02)
	torso.add_child(gun)
	_mi(gun, k["m_gun"], "body", "")
	var gl := _mi(gun, k["m_gun_l"], "body", "GunArmL")
	var free: Array = []
	for sx in [-1.0, 1.0]:
		var ap := Node3D.new()
		ap.name = "FreeArmL" if sx < 0 else "FreeArmR"
		ap.position = Vector3(float(am["sw"]) * sx, float(am["y"]), 0.0)
		torso.add_child(ap)
		_mi(ap, k["m_arm"], "body", "")
		var hand := Node3D.new()
		hand.name = "Hand"
		hand.position = Vector3(0, -FREE_ARM_LEN - 0.04, 0)
		ap.add_child(hand)
		ap.visible = false
		free.append(ap)
	rig.gun_arm_l = gl
	rig.arm_l = free[0]
	rig.arm_r = free[1]
	var mz := Node3D.new()
	mz.name = "Muzzle"
	mz.position = k["mz"]
	gun.add_child(mz)
	rig.spin = spin
	rig.hips = hips
	rig.torso = torso
	rig.gun = gun
	rig.leg_l = legs[0]
	rig.leg_r = legs[1]
	rig.eyes = eyes
	rig.hurt_eyes = hurt
	rig.happy_eyes = happy
	rig.muzzle_node = mz
	rig.hip_y = hip
	rig.gun_pos = gun.position
	rig.blobby = id == "blorb"
	# effects: dizzy stars over the head, sweat drops, revive sparkle, flair props
	var fx := fx_meshes()
	var hc: Vector3 = k["hc"]
	var hr: float = k["hr"]
	var hs: Vector3 = k["hs"]
	var top := Vector3(0, hc.y + hr * hs.y + 0.12, 0)
	if k.has("glass"):
		top.y = maxf(top.y, (k["glass"][0] as Vector3).y + float(k["glass"][1]) + 0.08)
	top.y = maxf(top.y, rig.height - hip - 0.05)
	rig.stars = _fx_node(head, fx["stars"], "Stars", top - nv)
	rig.sweat = _fx_node(head, fx["sweat"], "Sweat", hc + Vector3(-hr * hs.x * 0.95, hr * 0.55, hr * 0.25) - nv)
	var sw2 := CM.place(rig.sweat, fx["sweat"], "body", "", 0.0)
	sw2.position = Vector3(hr * hs.x * 1.9, 0, 0)
	rig.sparkle = _fx_node(rig, fx["sparkle"], "Sparkle", Vector3(0, rig.height * 0.5, 0.2), false)
	rig.banana = _fx_node(spin, fx["banana"], "Banana", Vector3(0, 1.4, 0.3))
	rig.zap = _fx_node(mz, fx["zap"], "Zap", Vector3(0, 0, 0.05), false)
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.material_override == GM.vmat(true) and not rig.is_ancestor_of_fx(m):
			rig.flashables.append(m)
	CM.life(rig, [eyes], null, [], 0.0)
	rig.pose("idle", 0.0, Vector2.RIGHT)
	return rig


## The posable hero node returned by build().
class HeroRig extends Node3D:
	const TURN := 0.42
	var hero_id := ""
	var height := 1.7
	var spin: Node3D
	var hips: Node3D
	var torso: Node3D
	var gun: Node3D
	var leg_l: Node3D
	var leg_r: Node3D
	var eyes: Node3D
	var hurt_eyes: Node3D
	var happy_eyes: Node3D
	var muzzle_node: Node3D
	var gun_arm_l: Node3D
	var head: Node3D              # pivots at the neck; set_head_scale() scales it
	var stars: Node3D
	var sweat: Node3D
	var sparkle: Node3D
	var banana: Node3D
	var zap: Node3D
	var flashables: Array = []
	var _flash_on := false
	var arm_l: Node3D             # free arms (swing / zip / climb / tumble / bounce)
	var arm_r: Node3D
	var prop: Node3D
	var hip_y := 0.5
	var gun_pos := Vector3.ZERO
	var blobby := false
	var state := ""
	var prev_state := ""
	var _t0 := 0.0
	var _last := -1.0e9
	var _land := 0.0

	## The rig's frame (global when in the tree, else its own transform chain).
	func _frame_of(n: Node3D) -> Transform3D:
		if is_inside_tree():
			return n.global_transform
		var xf := Transform3D.IDENTITY
		var c: Node = n
		while c != null and c is Node3D:
			xf = (c as Node3D).transform * xf
			if c == self:
				break
			c = c.get_parent()
		return xf

	## The blaster's swing point (shoulders, shifted by the up/down reach).
	## muzzle() - aim_origin() points along the aim (within a few degrees).
	func aim_origin() -> Vector3:
		return _frame_of(gun).origin

	## The hero's shoulder centre (fixed on the body, ignores the reach).
	func body_centre() -> Vector3:
		return _frame_of(torso) * gun_pos

	## Points the blaster along the true aim in the side plane. a = aim angle
	## (+up) relative to facing. Built in world space (sideways view): the barrel
	## stays exactly in the aim direction in screen XY; only its depth (toward the
	## camera, +Z) is tilted so steep up/down shots clear the head and body.
	func _aim_gun(a: float, aim_a: float) -> void:
		var rig := _frame_of(self)
		var bz := rig.basis.z.normalized()
		var fwd := Vector3(signf(bz.x), 0, 0)
		var side := Vector3(0, 0, 1)
		var depth := 0.15 + 0.2 * absf(sin(a))
		if absf(bz.x) < 0.3:
			# facing the camera (lobby): plain model-space aim, no depth tilt
			fwd = Vector3(bz.x, 0, bz.z).normalized()
			side = Vector3.UP.cross(fwd).normalized()
			depth = 0.0
		var sa := sin(a)
		var f := (fwd * cos(a) + Vector3.UP * sa).normalized()
		var fz := (f * cos(depth) + side * sin(depth)).normalized()
		var yh := (Vector3.UP * cos(a) - fwd * sa).normalized()
		var x := yh.cross(fz).normalized()
		var y := fz.cross(x).normalized()
		var want := Basis(x, y, fz)
		# shoulder offsets: lift a little when aiming down, push toward the camera
		var su := sin(aim_a)
		var off := fwd * (maxf(0.0, su) * 0.22 + maxf(0.0, -su) * 0.1) + Vector3.UP * maxf(0.0, -su) * 0.2 + side * absf(su) * 0.12
		var tf := _frame_of(torso)
		var tb := tf.basis
		gun.position = gun.position + tb.inverse() * off
		var b := tb.inverse() * want
		gun.basis = b

	## Win / cheer: the blaster sits lower and further out front, so in the 3/4 turn used by
	## the podium and the complete screen it never crosses the face.
	func _celebrate_gun() -> void:
		var bz := _frame_of(self).basis.z.normalized()
		var push := Vector3.DOWN * (CELEB_DROP + float(CELEB_DROP_X.get(hero_id, 0.0)))
		if absf(bz.x) >= 0.3:
			push += Vector3(signf(bz.x), 0, 0) * CELEB_FWD
		gun.position = gun.position + _frame_of(torso).basis.inverse() * push

	## Where the hands grip a bar / handle / chain (global; the top hand).
	## swing, climb: between both hands; zip: the raised left hand.
	func hand_top() -> Vector3:
		var a := _frame_of(arm_l.get_node("Hand") as Node3D).origin
		if arm_r.visible:
			var b := _frame_of(arm_r.get_node("Hand") as Node3D).origin
			return (a + b) * 0.5 if absf(a.y - b.y) < 0.15 else (a if a.y > b.y else b)
		return a

	var cheer_ang := 0.0
	var cheer_extra := 0.0
	var cheer_prop := 22.0
	var fidget_happy := false
	var fidget_prop := false

	## Mission-complete / draft cheer: a bouncy loop plus the hero's flair.
	func _cheer(s: float, t: float) -> void:
		var p := fmod(s, 1.4) / 1.4
		var hop := absf(sin(p * TAU)) * 0.25
		cheer_ang = 1.0
		cheer_extra = 0.0
		cheer_prop = 22.0
		spin.position.y = hop
		leg_l.rotation.x = -0.5 * hop * 4.0
		leg_r.rotation.x = 0.3 * hop * 4.0
		match flair_kind():
			"bonk":
				# hop + clonk the helmet with the blaster
				cheer_ang = 1.4 - absf(sin(t * 9.0)) * 0.5
				head.rotation.z = sin(t * 9.0) * 0.12
			"zap":
				# cane raised forward on a diagonal (clear of her face), lightning at the tip
				cheer_ang = 0.75
				zap.visible = sin(t * 40.0) > -0.3
				zap.rotation = Vector3(t * 13.0, t * 9.0, t * 17.0)
				zap.scale = Vector3.ONE * (0.8 + absf(sin(t * 31.0)) * 0.6)
				spin.position.y = absf(sin(p * TAU)) * 0.12
			"lift":
				# propeller lift-off: floats up, legs dangle
				spin.position.y = 0.25 + sin(p * TAU) * 0.12
				cheer_prop = 70.0
				leg_l.rotation.x = sin(t * 8.0) * 0.4
				leg_r.rotation.x = -sin(t * 8.0) * 0.4
			"bow":
				# a deep butler's bow, arm across the waist
				spin.position.y = 0.0
				leg_l.rotation.x = 0.0
				leg_r.rotation.x = 0.0
				gun.visible = false
				arm_l.visible = true
				arm_r.visible = true
				hips.rotation.x = 0.75 * sin(p * PI)
				arm_l.rotation = Vector3(-0.9, 0, 1.0)
				arm_r.rotation = Vector3(0.7, 0, 0.1)
			"jiggle":
				var j := sin(t * 16.0) * 0.18
				spin.scale = Vector3(1.0 + j, 1.0 - j, 1.0 + j)
				spin.position.y = 0.0
			"salute":
				spin.position.y = 0.0
				leg_l.rotation.x = 0.0
				leg_r.rotation.x = 0.0
				gun.visible = false
				arm_l.visible = true
				arm_r.visible = true
				# snap to a proud salute, chest puffed, little heel-bounce
				arm_r.rotation = Vector3(-2.0 + sin(t * 7.0) * 0.06, 0, -0.75)
				arm_l.rotation = Vector3(0, 0, -0.1)
				torso.rotation.x = -0.08
				torso.scale = Vector3(1.0 + absf(sin(p * TAU)) * 0.06, 1.0, 1.0 + absf(sin(p * TAU)) * 0.06)
				spin.position.y = absf(sin(p * TAU)) * 0.06
			"spin":
				spin.rotation.y = p * TAU
			"pump":
				gun.visible = false
				arm_l.visible = true
				arm_r.visible = true
				arm_r.rotation = Vector3(PI - 0.2 + sin(t * 12.0) * 0.35, 0, 0.25)
				arm_l.rotation = Vector3(0.4, 0, -0.7)
			"twirl":
				gun.visible = false
				arm_l.visible = true
				arm_r.visible = true
				spin.rotation.y = p * TAU
				arm_l.rotation = Vector3(0, 0, -1.4)
				arm_r.rotation = Vector3(0, 0, 1.4)
			"banana":
				# toss a banana up and catch it
				gun.visible = false
				arm_l.visible = true
				arm_r.visible = true
				arm_l.rotation = Vector3(PI - 0.4, 0, -0.3)
				arm_r.rotation = Vector3(PI - 0.4, 0, 0.3)
				banana.visible = true
				banana.position = Vector3(0, hip_y + 1.25 + sin(p * PI) * 1.1, 0.25)
				banana.rotation.z = p * TAU * 2.0
				spin.position.y = absf(sin(p * TAU)) * 0.1
			"flap":
				gun.visible = false
				arm_l.visible = true
				arm_r.visible = true
				var fl := 0.5 + absf(sin(t * 18.0)) * 0.9
				arm_l.rotation = Vector3(0, 0, -fl)
				arm_r.rotation = Vector3(0, 0, fl)
				spin.position.y = absf(sin(t * 9.0)) * 0.15

	## One goofy fidget, ~1.6 s every 6 s while idle. Returns extra gun pitch.
	func _fidget(q0: float, t: float) -> float:
		fidget_happy = false
		fidget_prop = false
		var q := fmod(q0, 6.0)
		if q > 1.6:
			return 0.0
		var fk := q / 1.6
		var amp := sin(fk * PI)
		match fidget_kind():
			"scratch":
				gun_arm_l.visible = false
				arm_l.visible = true
				arm_l.rotation = Vector3(PI - 0.5, 0, -0.55 + sin(t * 22.0) * 0.12) * amp
				head.rotation.z = 0.15 * amp
			"spin_gun":
				return fk * TAU
			"hop":
				spin.position.y = absf(sin(fk * TAU * 2.0)) * 0.22 * amp
				fidget_prop = true
			"look":
				head.rotation.y = sin(fk * TAU) * 0.65
			"wobble":
				var w := sin(t * 14.0) * 0.12 * amp
				torso.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)
			"tap":
				leg_r.rotation.x = -absf(sin(t * 14.0)) * 0.45 * amp
				head.rotation.z = sin(t * 7.0) * 0.08 * amp
			"headshake":
				head.rotation.z = sin(t * 18.0) * 0.28 * amp
			"stretch":
				gun.visible = false
				arm_l.visible = true
				arm_r.visible = true
				arm_l.rotation = Vector3(PI * amp, 0, -0.3 * amp)
				arm_r.rotation = Vector3(PI * amp, 0, 0.3 * amp)
				torso.scale = Vector3(1.0, 1.0 + 0.08 * amp, 1.0)
				fidget_happy = amp > 0.5
		return 0.0

	func is_ancestor_of_fx(n: Node) -> bool:
		for f in [stars, sweat, sparkle, banana, zap]:
			if f != null and (f == n or (f as Node).is_ancestor_of(n)):
				return true
		return false

	func _set_flash(on: bool) -> void:
		if on == _flash_on:
			return
		_flash_on = on
		var m: Material = load("res://scripts/bs_heroes.gd").flash_mat() if on else null
		for mi in flashables:
			if is_instance_valid(mi):
				(mi as MeshInstance3D).material_overlay = m

	## The hero's fidget / flair names (bs_heroes FIDGET / FLAIR; META heroes get defaults).
	func fidget_kind() -> String:
		return str(FIDGET.get(hero_id, "look"))

	func flair_kind() -> String:
		return str(FLAIR.get(hero_id, "pump"))

	## Big Head mutator: grows (or shrinks) the head + face around the neck.
	## 1.0 = normal; 1.6-2.0 reads well. Survives every pose.
	func set_head_scale(f: float) -> void:
		if head == null:
			return
		if _neck_y < -1.0e8:
			_neck_y = head.position.y
			# how far the head mesh hangs below the neck pivot (helmet rims, collars, chins)
			_head_below = 0.0
			for n in head.find_children("*", "MeshInstance3D", true, false):
				var m := n as MeshInstance3D
				if m.mesh != null:
					var lo := (m.transform * m.get_aabb()).position.y if m.get_parent() == head else 0.0
					_head_below = maxf(_head_below, -lo)
		var k := clampf(f, 0.3, 3.0)
		head.scale = Vector3.ONE * k
		# grow UP from the neck, not down over the body: lift by the extra overhang
		head.position.y = _neck_y + _head_below * maxf(0.0, k - 1.0)

	var _neck_y := -1.0e9
	var _head_below := 0.0

	func head_scale() -> float:
		return head.scale.x if head != null else 1.0

	func muzzle() -> Vector3:
		if muzzle_node == null:
			return global_position if is_inside_tree() else position
		if is_inside_tree():
			return muzzle_node.global_position
		var xf := Transform3D.IDENTITY
		var n: Node = muzzle_node
		while n != null and n is Node3D:
			xf = (n as Node3D).transform * xf
			if n == self:
				break
			n = n.get_parent()
		return xf.origin

	func pose(st: String, t: float, aim: Vector2) -> void:
		if spin == null:
			return
		if st != state:
			prev_state = state
			state = st
			_t0 = t
			if prev_state in ["jump", "fall"] and st in ["idle", "run", "crouch", "shoot", "throw"]:
				_land = 0.14
		if t < _last:
			_t0 = t
		var dt := clampf(t - _last, 0.0, 0.1)
		_last = t
		_land = maxf(0.0, _land - dt)
		var s := maxf(0.0, t - _t0)
		# defaults
		spin.position = Vector3.ZERO
		spin.rotation = Vector3.ZERO
		spin.scale = Vector3.ONE
		hips.position = Vector3(0, hip_y, 0)
		hips.rotation = Vector3.ZERO
		torso.rotation = Vector3.ZERO
		torso.scale = Vector3.ONE
		torso.position = Vector3.ZERO
		leg_l.rotation = Vector3.ZERO
		leg_r.rotation = Vector3.ZERO
		gun.position = gun_pos
		gun.visible = not (st in ARMS_FREE)
		gun_arm_l.visible = st != "zip"
		arm_l.visible = st in ARMS_FREE or st == "zip"
		arm_r.visible = st in ARMS_FREE
		arm_l.rotation = Vector3.ZERO
		arm_r.rotation = Vector3.ZERO
		head.rotation = Vector3.ZERO
		stars.visible = false
		sweat.visible = false
		sparkle.visible = false
		banana.visible = false
		zap.visible = false
		var flash := false
		var prop_spd := 22.0
		# turn the upper body toward the camera (+Z) so faces read at side view
		var turn := 0.0
		if is_inside_tree():
			var bz := global_transform.basis.z
			if absf(bz.x) > 0.3:
				turn = -signf(bz.x) * TURN * clampf(absf(bz.x), 0.0, 1.0)
		var face := ""
		var ang := 0.0
		if aim.length() > 0.01:
			ang = atan2(aim.y, absf(aim.x))
		ang = clampf(ang, -PI * 0.5, PI * 0.5)
		var extra := 0.0          # extra gun pitch on top of aim (throw, win)
		match st:
			"run":
				var ph := t * 13.0
				leg_l.rotation.x = sin(ph) * 0.8
				leg_r.rotation.x = -sin(ph) * 0.8
				hips.position.y = hip_y + absf(cos(ph)) * 0.07 - 0.02
				torso.rotation.x = 0.14
				torso.rotation.z = sin(ph) * 0.05
				gun.position.y += cos(ph * 2.0) * 0.015
			"jump":
				leg_l.rotation.x = -0.7
				leg_r.rotation.x = 0.35
				var k := clampf(s / 0.18, 0.0, 1.0)
				var st_y := 1.0 + 0.12 * (1.0 - k)
				spin.scale = Vector3(1.0 / sqrt(st_y), st_y, 1.0 / sqrt(st_y))
				torso.rotation.x = -0.08
			"fall":
				leg_l.rotation.x = -0.35 + sin(t * 16.0) * 0.25
				leg_r.rotation.x = 0.25 - sin(t * 16.0) * 0.25
				torso.rotation.x = 0.05
			"crouch":
				leg_l.rotation.x = -0.95
				leg_r.rotation.x = 0.75
				hips.position.y = hip_y * 0.68
				torso.scale = Vector3(1.06, 0.9, 1.06)
				torso.rotation.x = 0.12
			"shoot":
				var kick := maxf(0.0, sin(t * TAU * 8.0))
				gun.position.z -= kick * 0.06
				torso.rotation.x = -kick * 0.04
				hips.position.y = hip_y + sin(t * 2.2) * 0.008
			"throw":
				var p := fmod(s, 0.5) / 0.5
				extra = sin(p * PI) * 2.0 if p < 0.6 else 0.0
				torso.rotation.x = -0.25 * sin(p * PI) + (0.25 if p > 0.55 else 0.0)
				leg_l.rotation.x = -0.3
				leg_r.rotation.x = 0.3
			"hurt":
				face = "hurt"
				var hk := clampf(s / 0.4, 0.0, 1.0)
				spin.position.y = sin(hk * PI) * 0.25
				torso.rotation.x = -0.45 * (1.0 - hk * 0.5)
				torso.position.x = sin(t * 60.0) * 0.03
				leg_l.rotation.x = -0.5
				leg_r.rotation.x = 0.3
			"die":
				face = "hurt"
				var dk := clampf(s / 0.7, 0.0, 1.0)
				if s < 0.7:
					spin.rotation.y = dk * TAU * 2.0
					spin.position.y = sin(dk * PI) * 0.9
					leg_l.rotation.x = -0.6
					leg_r.rotation.x = 0.6
				else:
					var fk := clampf((s - 0.7) / 0.18, 0.0, 1.0)
					# flop on the back, rolled so the dizzy face looks at the camera
					spin.basis = Basis(Vector3.RIGHT, -PI * 0.5 * fk) * Basis(Vector3.UP, turn * 2.2 * fk)
					spin.position.y = 0.28 * fk + absf(sin(clampf((s - 0.88) / 0.3, 0.0, 1.0) * PI)) * 0.15
					leg_l.rotation.x = -0.3 + sin(s * 18.0) * 0.4 * maxf(0.0, 1.4 - s)
					leg_r.rotation.x = 0.3 - sin(s * 18.0) * 0.4 * maxf(0.0, 1.4 - s)
				ang = 0.0
			"win":
				face = "happy"
				var wp := fmod(s, 0.7) / 0.7
				spin.position.y = absf(sin(wp * PI)) * 0.35
				var sq := 1.0 + 0.08 * cos(wp * TAU)
				spin.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))
				ang = 0.55
				gun.position.y += absf(sin(wp * PI)) * 0.05
				leg_l.rotation.x = -0.4 * absf(sin(wp * PI))
				leg_r.rotation.x = 0.3 * absf(sin(wp * PI))
			"swing":
				# hanging from a bar: arms straight up, body is a pendulum under the hands
				arm_l.rotation = Vector3(PI, 0, -0.2)
				arm_r.rotation = Vector3(PI, 0, 0.2)
				var sw := sin(t * 3.2) * 0.38
				var hy := hip_y + arm_l.position.y + FREE_ARM_LEN + 0.04
				var hv := Vector3(0, hy, 0)
				spin.rotation.x = sw
				spin.position = hv - Basis(Vector3.RIGHT, sw) * hv
				leg_l.rotation.x = sin(t * 3.2 - 0.7) * 0.35 - 0.15
				leg_r.rotation.x = sin(t * 3.2 - 0.9) * 0.35 + 0.05
				ang = 0.0
			"zip":
				# one hand up on the zip-line handle, legs tucked, blaster free
				arm_l.rotation = Vector3(PI - 0.1, 0, -0.15)
				leg_l.rotation.x = -1.0 + sin(t * 5.0) * 0.08
				leg_r.rotation.x = -0.6 - sin(t * 5.0) * 0.08
				hips.position.y = hip_y + 0.05
				torso.rotation.z = sin(t * 2.0) * 0.04
			"climb":
				# hand over hand up a chain: arms + legs alternate with t
				var cp := t * 6.0
				arm_l.rotation = Vector3(PI - 0.45 + sin(cp) * 0.45, 0, -0.15)
				arm_r.rotation = Vector3(PI - 0.45 - sin(cp) * 0.45, 0, 0.15)
				leg_l.rotation.x = -0.55 - sin(cp) * 0.4
				leg_r.rotation.x = -0.55 + sin(cp) * 0.4
				hips.position.y = hip_y + absf(sin(cp)) * 0.04
				torso.rotation.x = 0.1
				ang = 0.0
			"tumble":
				# slingshot ragdoll: fast somersault around the belly, everything flails
				face = "hurt"
				var rot := -s * 13.0
				var cv := Vector3(0, hip_y + 0.35, 0)
				spin.rotation.x = rot
				spin.position = cv - Basis(Vector3.RIGHT, rot) * cv
				arm_l.rotation = Vector3(PI * 0.6 + sin(t * 23.0) * 0.9, 0, -0.6 + sin(t * 17.0) * 0.4)
				arm_r.rotation = Vector3(PI * 0.6 + sin(t * 19.0 + 1.0) * 0.9, 0, 0.6 - sin(t * 21.0) * 0.4)
				leg_l.rotation = Vector3(sin(t * 21.0) * 1.0, 0, -0.3)
				leg_r.rotation = Vector3(sin(t * 18.0 + 2.0) * 1.0, 0, 0.3)
				ang = 0.0
			"bounce":
				# spring launch: stretched tall, arms up, happy
				face = "happy"
				var bk := clampf(s / 0.5, 0.0, 1.0)
				var stretch := 1.28 - 0.2 * bk + sin(s * 30.0) * 0.04 * (1.0 - bk)
				spin.scale = Vector3(1.0 / sqrt(stretch), stretch, 1.0 / sqrt(stretch))
				arm_l.rotation = Vector3(PI, 0, -0.35)
				arm_r.rotation = Vector3(PI, 0, 0.35)
				leg_l.rotation.x = 0.1
				leg_r.rotation.x = -0.1
				ang = 0.0
			"ride":
				hips.position.y = 0.08
				leg_l.rotation.x = -1.35
				leg_r.rotation.x = -1.25
				torso.rotation.x = -0.05 + sin(t * 9.0) * 0.015
			"swim":
				hips.position.y = hip_y + 0.35
				hips.rotation.x = 1.05 + sin(t * 3.0) * 0.06
				leg_l.rotation.x = sin(t * 10.0) * 0.45
				leg_r.rotation.x = -sin(t * 10.0) * 0.45
			"float":
				hips.position.y = hip_y + 0.2 + sin(t * 1.6) * 0.06
				hips.rotation.x = sin(t * 0.9) * 0.22
				hips.rotation.z = sin(t * 0.7) * 0.08
				leg_l.rotation.x = -0.3 + sin(t * 1.3) * 0.2
				leg_r.rotation.x = 0.35 - sin(t * 1.1) * 0.2
				leg_l.rotation.z = -0.25
				leg_r.rotation.z = 0.25
			"wallslide":
				# back to the wall, one hand scraping behind, knees up, sweating
				gun_arm_l.visible = false
				arm_l.visible = true
				arm_l.rotation = Vector3(1.9 + sin(t * 30.0) * 0.05, 0, -0.35)
				leg_l.rotation.x = -0.85
				leg_r.rotation.x = -0.45
				hips.position.y = hip_y - 0.05
				torso.rotation.x = 0.18
				torso.position.x = sin(t * 47.0) * 0.012
				sweat.visible = true
				sweat.position.y += 0.0
			"walljump":
				# kick off the wall: legs shove back, body springs forward
				var wk := clampf(s / 0.3, 0.0, 1.0)
				leg_l.rotation.x = 1.0 * (1.0 - wk) - 0.5 * wk
				leg_r.rotation.x = 0.8 * (1.0 - wk) + 0.2 * wk
				spin.rotation.x = 0.35 * sin(wk * PI)
				var ws := 1.0 + 0.15 * (1.0 - wk)
				spin.scale = Vector3(1.0 / sqrt(ws), ws, 1.0 / sqrt(ws))
				torso.rotation.x = 0.1
			"cheer":
				face = "happy"
				_cheer(s, t)
				ang = cheer_ang
				extra = cheer_extra
				prop_spd = cheer_prop
			"revive":
				# big sparkly pop back in
				face = "happy"
				var rk := clampf(s / 0.6, 0.0, 1.0)
				var pop := 0.35 + 0.95 * sin(rk * PI * 0.5) + 0.18 * sin(rk * PI) * (1.0 - rk)
				if s > 0.6:
					pop = 1.0
				spin.scale = Vector3.ONE * pop
				spin.position.y = sin(rk * PI) * 0.3
				if s < 0.7:
					sparkle.visible = true
					var sc := 0.4 + s * 2.6
					sparkle.scale = Vector3.ONE * sc
					sparkle.rotation.z = s * 4.0
				leg_l.rotation.x = -0.3 * sin(rk * PI)
				leg_r.rotation.x = 0.3 * sin(rk * PI)
			_:
				hips.position.y = hip_y + sin(t * 2.4) * 0.012
				torso.scale = Vector3(1.0, 1.0 + sin(t * 2.4) * 0.015, 1.0)
				if st == "idle" and s > FIDGET_AFTER:
					var fd := _fidget(s - FIDGET_AFTER, t)
					extra = fd
					if face == "" and fidget_happy:
						face = "happy"
					if fidget_prop:
						prop_spd = 60.0
		# hurt: white flash flicker + dizzy stars; die and tumble keep the stars
		if st == "hurt":
			flash = s < 0.36 and sin(s * 55.0) > -0.2
			stars.visible = true
		elif st == "die" and s > 0.8:
			stars.visible = true
		elif st == "tumble":
			stars.visible = true
		if stars.visible:
			stars.rotation.y = t * 7.0
		_set_flash(flash)
		# landing squash
		if _land > 0.0:
			var q := _land / 0.14
			hips.position.y -= q * 0.08
			torso.scale *= Vector3(1.0 + q * 0.12, 1.0 - q * 0.14, 1.0 + q * 0.12)
		# Blorb is a jelly: extra wobble
		if blobby:
			var w := sin(t * 7.0) * 0.03
			torso.scale *= Vector3(1.0 + w, 1.0 - w, 1.0 + w)
		# aim: body leans a touch, the gun (arms) points along aim in model space
		if not (st in ["die", "swim", "throw", "swing", "climb", "tumble", "bounce"]):
			torso.rotation.x -= ang * 0.12
		if st == "die" or st == "swim":
			turn *= 0.4
		torso.rotation.y = turn
		# standing and aiming down-forward: brace the legs
		if ang < -0.3 and st in ["idle", "shoot", "run"]:
			var br := clampf((-ang - 0.3) / 0.8, 0.0, 1.0)
			if st != "run":
				leg_l.rotation.x = -0.35 * br
				leg_r.rotation.x = 0.3 * br
				hips.position.y -= 0.04 * br
		if st in ARMS_FREE:
			pass
		elif st == "die":
			gun.rotation = Vector3(-0.5, -turn * 0.75, 0.0)
		else:
			_aim_gun(ang + extra, ang)
			if st in ["win", "cheer"] and gun.visible and not (st == "cheer" and flair_kind() == "bonk"):
				_celebrate_gun()
		if prop:
			prop.rotation.y = t * prop_spd
		# faces
		var hurt_on := face == "hurt"
		var happy_on := face == "happy"
		hurt_eyes.visible = hurt_on
		happy_eyes.visible = happy_on
		eyes.visible = not (hurt_on or happy_on)
