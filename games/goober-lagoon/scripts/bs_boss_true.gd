extends "res://scripts/bs_boss.gd"
## TRUE FINALE boss (Mission 7): MADAME MUNCH, THE COSMIC LUNCH LADY.
## The big reveal: the Slop was never a monster. It's LEFTOVERS. It crawled out
## of Madame Munch's soup pot (she cooks lunch for the whole galaxy) and took
## over a planet. Now she's here to collect it... and the heroes look like a
## fine second helping. The Slop Itself sits in a bowl on her counter (it calls
## her "MOM", mortified); the Slop Baron is stuck in her teacup, demanding to
## speak to the manager (she IS the manager).
##
## Same API as every boss: setup(arena: Rect2), signal defeated.
## She stands behind a lunch counter at the right end of the arena; heroes fight
## from the left. HP scales with the party (base class).
## Weak point: her FACE (x1.25; x2.25 while she leans in for a SNIFF, low and
## close: the damage window). Rubber-glove hands x0.6 and the ladle x0.4 hurt
## to touch; her body is armour (x0.35) and hurts to touch.
##
## Phases (hp fractions 0.75 / 0.5 / 0.25), each opening with a short cutscene
## where she can't be hurt:
##  0 LUNCH IS SERVED  ladle slam, pea spit, meatball rain, sniff, minion "specials"
##  1 TODAY'S SPECIALS three lunch-tray platforms slide in (arena change); she
##                     serves a callback "special" for every earlier boss/biome:
##                     Bathysphere Bisque (mortar), Gulper Gumbo (bubble waves),
##                     Crane-o-Tron Crumble (low glove sweep: jump it), Eye-Scream
##                     Sundae (laser sweep), Moon Noodles (floor bursts), Slop
##                     Surprise (drip rain)
##  2 WHO WANTS SECONDS the stove lights up, trays bob, double slams, sneezes,
##                     GOLDEN NUGGETS (elite minions)
##  3 LAST CALL        THE BIG SPOON (half the floor, huge telegraph: switch
##                     halves or hop on a tray), THE BIG STIR (bullet spiral)
## Death: a 5 s celebration, she floats off to the stars, GOLD STARS FOR EVERYONE.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const SKIN := Color("5a63e0")
const STAR := Color("fff7c8")
const DRESS := Color("8fe3c4")
const APRON := Color("fbf6ec")
const HAIR := Color("9a5ae8")
const NET := Color("ff8ac8")
const GLOVE := Color("ffd23a")
const STEEL := Color("9fabbd")
const INK := Color(0.10, 0.07, 0.13)
const WHITE := Color(1, 1, 1)
const PINK := Color("ff6fa8")
const SLOPC := Color("9be33c")
const SOUP := Color("ffae3a")

const MENU := ["bisque", "gumbo", "crumble", "eyescream", "noodles", "surprise"]
const MENU_NAMES := {
	"bisque": "BATHYSPHERE BISQUE", "gumbo": "GULPER GUMBO", "crumble": "CRANE-O-TRON CRUMBLE",
	"eyescream": "EYE-SCREAM SUNDAE", "noodles": "MOON NOODLES", "surprise": "SLOP SURPRISE"}
const SNIFFS := ["Sniff sniff... smells like HEROES!", "Is that... cinnamon?", "Mmm. Sneaky little snacks.", "Who wants a gold star? Come closer, dearie!"]

const HEAD_UP := Vector3(0, 11.5, -1.4)
const HEAD_LEAN := Vector3(-3.4, 6.6, 0.3)
const HA_REST := Vector3(-6.2, 8.2, 0.6)
const HB_REST := Vector3(4.2, 4.8, 0.8)
const SH_A := Vector3(-3.3, 9.6, -1.2)
const SH_B := Vector3(3.3, 9.6, -1.2)
const LADLE_DROP := 4.4

var gnd := 0.0
var span_l := -25.0   # local x of the playfield's left end
var span_r := -5.0    # local x where her counter begins
var rig: Node3D
var head: Node3D
var jaw: Node3D
var pupils_n: Node3D
var neck: Node3D
var hand_a: Node3D
var hand_b: Node3D
var arm_a: Node3D
var arm_b: Node3D
var spoon: Node3D
var kid: Node3D       # the Slop Itself, in a bowl
var baron: Node3D     # the Slop Baron, in a teacup
var glow: OmniLight3D
var red_zone: MeshInstance3D
var p_body: Node3D
var p_face: Node3D
var p_hand_a: Node3D
var p_hand_b: Node3D
var p_ladle: Node3D
var p_spoon: Node3D
var mouth := 0.0
var lean := 0.0
var lean_goal := 0.0
var ha_goal := HA_REST
var hb_goal := HB_REST
var ha_rate := 5.0
var hb_rate := 5.0
var plan: Array = []
var menu_i := 0
var volley := 0
var did := false
var tx := 0.0
var dests: Array = []
var trays: Array = []
var _lines: Array = []
var _cut := 0.0
var half_x0 := 0.0
var half_x1 := 0.0
var spoon_y := 18.0
var _react := [0.0, 0.0]
var _stir_a := 0.0
var _gone := false
var _whoosh := false            # AUDIO: big spoon whoosh played this drop
var _ouch_t := -100.0           # AUDIO: last "munch_hurt" (t)
var _tags := {}                 # attack label -> Tag (the "shooter" of her shots, for last_hit_by)
var _bombs: Array = []          # her live bombs: {"d": bullet dict, "tag": Tag, "ring": floor ring}
var _bomb_n := 0
var _bwin_t := -100.0           # blast cap window: at most all-but-one heroes per 2 s of blasts
var _bwin_alive := 0
var _bwin_n := 0
var _ladle_mark: MeshInstance3D

const BLAST_WIN := 2.0


## The named "shooter" of one kind of attack: bs_player reads its `kind` for last_hit_by.
class Tag extends Node3D:
	var kind := ""


func _init() -> void:
	# only the strike itself hurts, after its tell ("slam" = the rise, a bump; "slam_hit" = the
	# downstroke + splash; "slam_back" = the ladle lying in the soup, a bump)
	harm_states = {"glove_a": ["slam_hit"], "ladle": ["slam_hit"], "glove_b": ["crumble_hit"], "spoon": ["spoon"]}
	boss_name = "MADAME MUNCH"
	name = "MADAME MUNCH"     # hits report a real name (bs_player._hit_name), not "@Node3D@..."
	base_hp = 570.0   # QA3: 4 heroes took 86 s at 620, now ~57 s (solo 60 s)
	solo_k = 0.81     # solo keeps QA2's ~340 HP on easy
	phase_at = [0.75, 0.5, 0.25]
	intro_time = 7.4


## QA4: arcade with 1-2 heroes was the longest fight in the game (86-106 s): 15% less HP there.
## Easy and 3-4 hero numbers are unchanged.
func _start() -> void:
	super._start()
	if main != null and not easy() and main.has_method("living_players") and (main.living_players() as Array).size() <= 2:
		max_hp *= 0.85
		hp = max_hp


# ======================================================================= build

func _build() -> void:
	gnd = arena.position.y
	global_position = Vector3(arena.end.x - 5.0, gnd, 0)
	span_l = arena.position.x - global_position.x + 0.5
	span_r = -5.2
	rig = node(self)
	# --- torso behind the counter: mint dress, white apron, a planet print
	var b := GM.begin()
	CM.ball(b, 3.9, DRESS, Vector3(0, 6.6, -1.8), Vector3(1.12, 1.25, 0.75))
	CM.ball(b, 1.5, DRESS, Vector3(-3.3, 9.4, -1.6), Vector3(1.1, 0.9, 0.9))   # puffy shoulders
	CM.ball(b, 1.5, DRESS, Vector3(3.3, 9.4, -1.6), Vector3(1.1, 0.9, 0.9))
	CM.box(b, Vector3(5.0, 6.4, 0.3), APRON, Vector3(0, 6.2, 1.0))
	CM.box(b, Vector3(3.2, 0.4, 0.32), APRON.darkened(0.08), Vector3(0, 9.3, 1.0))
	CM.ball(b, 0.9, Color("ffa34a"), Vector3(0.4, 6.6, 1.2), Vector3(1, 1, 0.3))          # planet print
	CM.torus(b, 1.0, 1.3, Color("ff6fa8"), Vector3(0.4, 6.6, 1.25), Vector3(70, 0, 20), Vector3(1, 1, 1))
	CM.box(b, Vector3(1.6, 0.6, 0.1), Color("ffffff"), Vector3(-1.4, 8.4, 1.2))               # name tag
	# --- the lunch counter (steel) with food wells
	CM.box(b, Vector3(10.0, 3.3, 2.6), STEEL, Vector3(-0.4, 1.65, 1.1))
	CM.box(b, Vector3(10.2, 0.25, 2.8), STEEL.lightened(0.25), Vector3(-0.4, 3.35, 1.1))
	var wells := [Color("7ddc3a"), Color("a0522d"), Color("ff6fa8"), Color("ffe066")]
	for i in wells.size():
		CM.box(b, Vector3(1.8, 0.2, 1.2), wells[i], Vector3(-3.6 + i * 2.3, 3.45, 1.1))
	for i in 6:
		CM.ball(b, 0.18, Color("a0522d").lightened(0.1), Vector3(-1.6 + (i % 3) * 0.35, 3.6, 0.8 + (i / 3) * 0.4))
	CM.box(b, Vector3(10.0, 0.18, 0.18), STEEL.darkened(0.2), Vector3(-0.4, 0.9, 2.45))
	bake(rig, b)
	var tag := Label3D.new()
	tag.text = "MUNCH"
	tag.font_size = 44
	tag.pixel_size = 0.01
	tag.modulate = Color("d0203a")
	tag.outline_size = 0
	tag.position = Vector3(-1.4, 8.4, 1.3)
	rig.add_child(tag)
	# --- neck + head (galaxy-blue skin, star freckles, cat-eye glasses, beehive in a hairnet)
	neck = _limb(self, 0.9, SKIN)
	head = node(self, HEAD_UP)
	var hb := GM.begin()
	CM.ball(hb, 2.3, SKIN, Vector3.ZERO, Vector3(1.0, 1.05, 0.9))
	CM.ball(hb, 0.55, Color("ff9ac8"), Vector3(-1.45, -0.55, 1.45), Vector3(1, 0.7, 0.4))  # rosy cheeks
	CM.ball(hb, 0.55, Color("ff9ac8"), Vector3(1.45, -0.55, 1.45), Vector3(1, 0.7, 0.4))
	for i in 7:
		var a := float(i) * 1.7
		CM.ball(hb, 0.09, STAR, Vector3(cos(a) * 1.5, -0.3 + sin(a * 1.3) * 0.5, 1.75), Vector3(1, 1, 0.5))
	CM.ball(hb, 0.45, SKIN.lightened(0.1), Vector3(0, -0.1, 2.05), Vector3(1.0, 0.8, 0.9))   # nose
	# the beehive (a swirly nebula) + pink hairnet + paper lunch-lady cap
	CM.ball(hb, 2.2, HAIR, Vector3(0, 2.0, -0.4), Vector3(1.15, 0.8, 1.0))
	CM.ball(hb, 1.8, HAIR.lightened(0.08), Vector3(0, 3.4, -0.5), Vector3(1.0, 0.95, 0.95))
	for i in 9:
		var a2 := float(i) * 2.3
		CM.ball(hb, 0.11, STAR, Vector3(cos(a2) * 1.6, 2.4 + float(i) * 0.25, 1.0 + sin(a2) * 0.3), Vector3(1, 1, 0.6))
	for i in 3:
		CM.torus(hb, 1.55 - i * 0.12, 1.62 - i * 0.12, NET, Vector3(0, 2.4 + i * 0.9, -0.45), Vector3(0, 0, 0), Vector3(1.25 - i * 0.12, 1, 1.15 - i * 0.12))
	CM.box(hb, Vector3(2.2, 0.8, 0.9), APRON, Vector3(0, 4.3, 0.6), Vector3(-25, 0, 0))     # paper cap, perched on top
	CM.box(hb, Vector3(2.3, 0.14, 0.95), Color("e0393f"), Vector3(0, 3.95, 0.75), Vector3(-25, 0, 0))
	# planet earrings
	for sx in [-1.0, 1.0]:
		CM.ball(hb, 0.35, Color("ffa34a"), Vector3(sx * 2.3, -1.4, 0.4))
		CM.torus(hb, 0.42, 0.52, Color("ff6fa8"), Vector3(sx * 2.3, -1.4, 0.4), Vector3(70, 0, 20))
	bake(head, hb)
	# glasses + googly eyes
	var gb := GM.begin()
	for sx in [-1.0, 1.0]:
		CM.ball(gb, 0.78, WHITE, Vector3(sx * 0.95, 0.55, 1.85), Vector3(1, 1, 0.5), Vector3.ZERO, 18)
		CM.torus(gb, 0.78, 0.98, PINK, Vector3(sx * 0.95, 0.55, 2.0), Vector3(90, 0, 0), Vector3(1.05, 1, 0.9))
		CM.cyl(gb, 0.0, 0.25, 0.7, PINK, Vector3(sx * 1.9, 1.15, 1.9), Vector3(0, 0, -sx * 55.0), 6)   # cat-eye wings
	CM.box(gb, Vector3(0.4, 0.12, 0.12), PINK, Vector3(0, 0.6, 2.15))
	bake(head, gb)
	pupils_n = node(head, Vector3(0, 0.5, 2.25))
	pupils_n.name = "Pupils"
	var pb := GM.begin()
	for sx in [-1.0, 1.0]:
		CM.ball(pb, 0.38, INK, Vector3(sx * 0.95, 0, 0), Vector3(1, 1, 0.35))
		CM.ball(pb, 0.11, WHITE, Vector3(sx * 0.95 + 0.12, 0.13, 0.1), Vector3(1, 1, 0.4))
	bake(pupils_n, pb, "flat")
	jaw = node(head, Vector3(0, -1.2, 1.75))
	var jb := GM.begin()
	CM.ball(jb, 0.85, Color("5a1438"), Vector3.ZERO, Vector3(1.3, 0.7, 0.3))
	CM.ball(jb, 0.5, Color("ff7fa0"), Vector3(0, -0.3, 0.12), Vector3(1.2, 0.45, 0.25))
	CM.box(jb, Vector3(0.5, 0.25, 0.1), WHITE, Vector3(-0.3, 0.42, 0.2))   # two big front teeth
	CM.box(jb, Vector3(0.5, 0.25, 0.1), WHITE, Vector3(0.3, 0.42, 0.2))
	bake(jaw, jb, "noline")
	# --- noodle arms + yellow rubber gloves; the ladle hand and the open hand
	arm_a = _limb(self, 0.75, DRESS.lightened(0.05))
	arm_b = _limb(self, 0.75, DRESS.lightened(0.05))
	hand_a = node(self, HA_REST)
	_glove(hand_a, -1.0)
	var lb := GM.begin()
	CM.cyl(lb, 0.22, 0.22, LADLE_DROP, STEEL, Vector3(0, -LADLE_DROP * 0.5, 0), Vector3.ZERO, 10)
	CM.ball(lb, 1.3, STEEL, Vector3(0, -LADLE_DROP, 0), Vector3(1.0, 0.6, 1.0), Vector3.ZERO, 18)
	CM.ball(lb, 1.0, SOUP, Vector3(0, -LADLE_DROP + 0.35, 0), Vector3(1.0, 0.25, 1.0))
	bake(hand_a, lb)
	hand_b = node(self, HB_REST)
	_glove(hand_b, 1.0)
	# --- the Slop Itself in a bowl (wearing the Baron's top hat, as ever)
	kid = node(rig, Vector3(-3.6, 3.5, 1.6))
	var kb := GM.begin()
	CM.ball(kb, 0.9, Color("f4f0e8"), Vector3(0, 0.3, 0), Vector3(1.2, 0.55, 1.0))
	CM.ball(kb, 0.75, SLOPC, Vector3(0, 0.85, 0), Vector3(1.1, 0.9, 1.0))
	for sx in [-1.0, 1.0]:
		CM.ball(kb, 0.24, WHITE, Vector3(sx * 0.28, 1.15, 0.6))
		CM.ball(kb, 0.12, INK, Vector3(sx * 0.28, 1.12, 0.8), Vector3(1, 1, 0.5))
	CM.cyl(kb, 0.35, 0.35, 0.5, INK.lightened(0.1), Vector3(0.1, 1.85, 0), Vector3(0, 0, -10), 12)
	CM.cyl(kb, 0.55, 0.55, 0.07, INK.lightened(0.1), Vector3(0.05, 1.6, 0), Vector3(0, 0, -10), 12)
	bake(kid, kb)
	# --- the Slop Baron, stuck in a teacup
	baron = node(rig, Vector3(2.8, 3.5, 1.6))
	var bb := GM.begin()
	CM.cyl(bb, 0.8, 0.55, 0.9, WHITE, Vector3(0, 0.45, 0), Vector3.ZERO, 16)
	CM.torus(bb, 0.25, 0.38, WHITE, Vector3(0.85, 0.5, 0), Vector3(90, 0, 0))
	CM.ball(bb, 0.45, Color("f7b8a0"), Vector3(0, 1.25, 0.1))
	CM.ball(bb, 0.26, Color("f4f0e8"), Vector3(-0.16, 1.12, 0.45), Vector3(1.1, 0.35, 0.4), Vector3(0, 0, 18))
	CM.ball(bb, 0.26, Color("f4f0e8"), Vector3(0.16, 1.12, 0.45), Vector3(1.1, 0.35, 0.4), Vector3(0, 0, -18))
	CM.ball(bb, 0.1, INK, Vector3(-0.15, 1.38, 0.47))
	CM.ball(bb, 0.1, INK, Vector3(0.15, 1.38, 0.47))
	CM.torus(bb, 0.12, 0.16, Color("e8b64a"), Vector3(0.15, 1.38, 0.5), Vector3(90, 0, 0))    # monocle
	CM.cyl(bb, 0.08, 0.08, 0.7, Color("3d3550"), Vector3(-0.55, 1.5, 0), Vector3(0, 0, 30), 8) # shaking fist
	CM.ball(bb, 0.14, WHITE, Vector3(-0.72, 1.82, 0))
	bake(baron, bb)
	# --- THE BIG SPOON (phase 3), hidden up top
	spoon = node(self, Vector3(-10, 20, 1.0))
	var sb := GM.begin()
	CM.ball(sb, 2.0, STEEL.lightened(0.15), Vector3.ZERO, Vector3(2.0, 0.55, 1.0), Vector3.ZERO, 22)
	CM.cyl(sb, 0.35, 0.45, 9.0, STEEL, Vector3(1.2, 4.8, 0), Vector3(0, 0, -12), 10)
	CM.ball(sb, 0.55, Color("e0393f"), Vector3(2.15, 9.2, 0))
	bake(spoon, sb)
	spoon.visible = false
	# red danger zone for the spoon
	red_zone = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 2.6)
	red_zone.mesh = bm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1.0, 0.15, 0.25, 0.3)
	rm.no_depth_test = true
	red_zone.material_override = rm
	red_zone.visible = false
	add_child(red_zone)
	# stove glow (phase 2+)
	glow = OmniLight3D.new()
	glow.position = Vector3(-6, 5, 4)
	glow.omni_range = 26.0
	glow.light_color = Color(1.0, 0.55, 0.2)
	glow.light_energy = 0.0
	add_child(glow)
	# --- hit parts (body first: base _center()/damage() use parts[0])
	p_body = add_part("body", Rect2(-3.6, 0.0, 7.2, 9.6), Vector3.ZERO, 0.35, -1.0, true)
	p_face = add_part("face", Rect2(-2.3, -2.4, 4.6, 4.6), HEAD_UP, 1.25, -1.0, false)
	p_hand_a = add_part("glove_a", Rect2(-1.3, -1.3, 2.6, 2.6), HA_REST, 0.6, -1.0, true)
	p_ladle = add_part("ladle", Rect2(-1.4, -0.75, 2.8, 1.5), HA_REST + Vector3(0, -LADLE_DROP, 0), 0.4, -1.0, true)
	p_hand_b = add_part("glove_b", Rect2(-1.3, -0.7, 2.6, 1.4), HB_REST, 0.6, -1.0, true)
	p_spoon = add_part("spoon", Rect2(0, 0, 1, 1), Vector3.ZERO, 0.3, -1.0, true)
	p_spoon.enabled = false
	# QA7 V-2: heroes climbing around her bright gloves, arms and mint dress get lost: those fade
	# when a hero merely overlaps them (bs_boss fade_overlap), unless they're mid-attack
	fade_overlap = [hand_a, hand_b, arm_a, arm_b, rig]
	# rise from below during the intro
	position.y = gnd - 17.0
	_talk(0.2, "THE SLOP", "hee hee... uh oh. hee. I know that rumble...")
	_talk(2.3, "MADAME MUNCH", "THERE you are, Leftovers! Out of my soup pot and all over the GALAXY?!")
	_talk(4.5, "SLOP BARON", "Madam! I demand to speak to the manager!")
	_talk(6.0, "MADAME MUNCH", "Sweetie, I AM the manager. Now... who wants SECONDS?")


func _glove(h: Node3D, side: float) -> void:
	var b := GM.begin()
	CM.ball(b, 1.15, GLOVE, Vector3.ZERO, Vector3(1.0, 1.1, 0.8))
	for i in 4:
		CM.ball(b, 0.36, GLOVE, Vector3(-0.75 + i * 0.5, -1.05, 0.25), Vector3(0.9, 1.5, 0.9))
	CM.ball(b, 0.38, GLOVE, Vector3(side * 1.05, 0.2, 0.35), Vector3(1.4, 0.9, 0.9))     # thumb
	CM.torus(b, 0.9, 1.25, GLOVE.darkened(0.12), Vector3(0, 0.95, 0), Vector3(0, 0, 0), Vector3(1, 1.6, 1))
	bake(h, b)


## A unit cylinder (pivot at its base, +Y up) that _stretch() points at a target.
func _limb(parent: Node3D, r: float, c: Color) -> Node3D:
	var n := node(parent)
	var b := GM.begin()
	CM.cyl(b, r, r, 1.0, c, Vector3(0, 0.5, 0), Vector3.ZERO, 12)
	bake(n, b)
	return n


func _stretch(limb: Node3D, a: Vector3, b2: Vector3) -> void:
	var d := b2 - a
	var l := maxf(0.1, Vector2(d.x, d.y).length())
	limb.position = a
	limb.rotation = Vector3(0, 0, atan2(-d.x, d.y))
	limb.scale = Vector3(1, l, 1)


# ======================================================================= talk

func _talk(delay: float, who: String, s: String) -> void:
	_lines.append([t + delay, who, s])


## AUDIO: Madame Munch's booming voice (bs_announcer "munch_*" ids), guarded.
func _munch(id: String) -> void:
	var a = main.get("announcer") if main else null
	if a != null and a.has_method("say"):
		a.say(id)


func _banner(s: String, col: Color = Color("ffe066"), size: float = 1.6) -> void:
	var fx = main.get("fx") if main else null
	var at := Vector3(arena.get_center().x - 3.0, gnd + minf(arena.size.y, 17.0) * 0.62, 2.0)
	if fx != null and fx.has_method("text"):
		fx.text(at, s, col, size)
	else:
		FoeFx.bark(get_parent(), at, s)


# ======================================================================= think

func _think(dt: float) -> void:
	_bomb_tick()
	match state:
		"intro":
			if st > 1.0:
				position.y = lerpf(position.y, gnd, 3.0 * dt)
			if st > 2.0 and st - dt <= 2.0:
				_banner("MADAME MUNCH\nTHE COSMIC LUNCH LADY", Color("ffb3e0"), 1.8)
				_shake(0.7)
				_sfx("boss_roar")
				_munch("munch_intro")
			if st > 6.9:
				position.y = gnd
			mouth = 0.4 + sin(st * 9.0) * 0.35 if fmod(st, 2.0) < 1.2 else 0.0
		"cut":
			_cutscene(dt)
		"fight":
			if st > _pace(0.55):
				_next()
		"slam", "slam_hit", "slam_back":
			_slam(dt)
		"peas":
			_peas()
		"meatballs":
			_meatballs()
		"specials":
			_specials()
		"sniff":
			_sniff()
		"menu":
			_menu()
		"bisque":
			_bisque()
		"gumbo":
			_gumbo()
		"crumble", "crumble_hit":
			_crumble()
		"eyescream":
			_eyescream()
		"noodles":
			_noodles()
		"surprise":
			_surprise()
		"nuggets":
			_nuggets()
		"spoon":
			_spoon(dt)
		"stir":
			_stir()
	_animate(dt)


func _pace(s: float) -> float:
	var k: float = [1.0, 0.92, 0.84, 0.76][mini(phase, 3)]
	return s * k * (1.2 if easy() else 1.0)


func _next() -> void:
	if plan.is_empty():
		match phase:
			0:
				plan = ["slam", "peas", "sniff", "meatballs", "specials", "slam", "peas", "sniff"]
			1:
				plan = ["menu", "slam", "menu", "sniff", "menu", "peas", "menu", "sniff"]
			2:
				plan = ["slam2", "menu", "peas", "nuggets", "sniff", "meatballs", "menu", "sniff"]
			_:
				plan = ["spoon", "stir", "sniff", "menu", "spoon", "slam2", "sniff", "stir", "nuggets"]
	volley = 0
	did = false
	var nx: String = plan.pop_front()
	if (nx == "specials" or nx == "nuggets") and live_minions() >= 4:
		nx = "sniff"
	if nx == "slam2":
		volley = -1    # two slams in a row
		nx = "slam"
	go(nx)


func go(s: String) -> void:
	super.go(s)
	if s != "slam":
		did = false
	# every new move starts clean (no leftover lean, spoon or stray hands)
	if s != "sniff":
		lean_goal = 0.0
	if s != "spoon" and p_spoon != null:
		p_spoon.enabled = false
		red_zone.visible = false
		spoon.visible = false
	if s != "slam":
		ha_goal = HA_REST
		if _ladle_mark != null:
			_ladle_mark.visible = false
	hb_goal = HB_REST


# ----------------------------------------------------------------- attacks

func _floor_x(x_local: float) -> float:
	return clampf(x_local, span_l + 1.0, span_r - 0.8)


func _target_lx() -> float:
	return tpos().x - global_position.x


func _slam(dt: float) -> void:
	# THE LADLE: rises over a hero ("!" on the floor), slams, splash wave both ways
	var up := _pace(1.0)
	if st < 0.02:
		tx = _floor_x(_target_lx())
		warn(global_position + Vector3(tx, 1.6, 1.0), up, 1.3)
		did = false
		if _ladle_mark == null:
			_ladle_mark = _ring(1.5, Color(1.0, 0.55, 0.15, 0.55))
			add_child(_ladle_mark)
		_ladle_mark.position = Vector3(tx, 0.04, 0.4)
		_ladle_mark.visible = true
	if st < up:
		ha_goal = Vector3(tx, 10.2, 0.6)
		ha_rate = 6.0
		_ladle_mark.scale = Vector3.ONE * (1.0 + 0.12 * sin(st * 18.0))
		return
	# the downstroke + splash is the only part that hurts; lying in the soup after is a bump
	if state == "slam":
		# one slam never downs the whole squad: if everyone is under it, one gets shoved clear
		_spare_one(Rect2(global_position.x + tx - 1.8, global_position.y - 0.5, 3.6, 14.0), 0.45)
	state = "slam_hit" if st < up + 0.32 else "slam_back"
	if state == "slam_back":
		_ladle_mark.visible = false
	if st < up + 0.18:
		ha_goal = Vector3(tx, LADLE_DROP + 0.85, 0.6)
		ha_rate = 24.0
		return
	if not did:
		did = true
		hand_a.position = Vector3(tx, LADLE_DROP + 0.85, 0.6)
		_shake(0.6)
		_sfx("ladle_slam")
		var at := global_position + Vector3(tx, 0.45, 0)
		for sx in [-1.0, 1.0]:
			shot(at + Vector3(sx * 1.5, 0, 0), Vector3(sx * 7.0, 0, 0), "enemy", {"life": 2.6})
		var fx = main.get("fx") if main else null
		if fx != null and fx.has_method("goo"):
			fx.goo(at + Vector3(0, 0.6, 0), 12, SOUP)
		if phase >= 2:
			for sx in [-1.0, 1.0]:
				lob_at(at + Vector3(0, 1.2, 0), at + Vector3(sx * randf_range(3.0, 5.0), 0.2, 0))
	if st > up + 0.18 + _pace(0.7):
		ha_goal = HA_REST
		ha_rate = 4.0
		if volley < 0:
			volley = 0
			go("slam")
			return
		go("fight")


func _peas() -> void:
	# she spits peas: wind-up "!" at her mouth, then fan volleys
	if st < 0.02:
		warn(_mouth_pos() + Vector3(-1.5, 1.8, 1.5), 0.6, 1.0)
	if st < 0.6:
		mouth = st / 0.6
		return
	mouth = 0.9
	var reps := 3 + mini(phase, 2)
	if volley < reps and st > 0.6 + volley * _pace(0.5):
		fan(_mouth_pos(), 8.5, 5 + (1 if phase >= 2 else 0), 46.0 + 6.0 * (volley % 2))
		volley += 1
		_sfx("enemy_shot")
	if volley >= reps and st > 0.6 + reps * _pace(0.5) + 0.3:
		go("fight")


func _meatballs() -> void:
	# a rain of meatballs flicked from the ladle; every landing spot gets a "!"
	var n := 5 + phase
	if st < 0.02:
		dests.clear()
		for i in n:
			var x := _floor_x(randf_range(span_l, span_r)) if i > 0 else _floor_x(_target_lx())
			dests.append(x)
			warn(global_position + Vector3(x, 1.2, 1.0), 0.7 + i * _pace(0.28), 0.8)
		ha_goal = Vector3(-7.0, 11.0, 0.6)
	if volley < n and st > 0.45 + volley * _pace(0.28):
		var from := hand_a.global_position + Vector3(0, -LADLE_DROP + 1.0, 0)
		lob_at(from, global_position + Vector3(float(dests[volley]), 0.3, 0))
		volley += 1
	if volley >= n and st > 0.45 + n * _pace(0.28) + 0.4:
		ha_goal = HA_REST
		go("fight")


func _specials() -> void:
	if st < 0.02:
		var pick: Array = [["slop_crab", "CRAB CAKES"], ["slophead", "SLOPHEAD SOUP"], ["slop_blob", "GOO GOULASH"], ["moon_hopper", "MOON MUFFINS"]][randi() % 4]
		_banner("TODAY'S SPECIAL:\n%s!" % str(pick[1]), Color("ffe066"), 1.3)
		dests = [pick[0]]
		hb_goal = Vector3(span_r - 0.5, 4.2, 0.8)
		_sfx("order_bell")
		_munch("munch_specials")
	if volley == 0 and st > 0.6:
		volley = 1
		for i in 2:
			var at := global_position + Vector3(span_r - 0.6, 3.8 + i * 0.8, 0)
			var e := minion(str(dests[0]), at)
			if e and e.has_method("launch"):
				e.launch(Vector3(-randf_range(3.5, 6.5), 6.0, 0))
	if st > 1.3:
		hb_goal = HB_REST
		go("fight")


func _sniff() -> void:
	# THE DAMAGE WINDOW: she leans right in, face low and big (x2.25)
	var hold := _pace(2.6) + (0.4 if easy() else 0.0)
	if st < 0.02:
		say(str(SNIFFS[randi() % SNIFFS.size()]), "MADAME MUNCH")
		_munch("munch_sniff")
		_react[0] = 1.0
	if st < hold:
		lean_goal = 1.0
		mouth = 0.15 + absf(sin(st * 5.0)) * 0.15
		return
	lean_goal = 0.0
	# from phase 2 she sneezes on the way back up (pepper!): "!" then a slow fan
	if phase >= 2:
		if st < hold + 0.02:
			warn(_mouth_pos() + Vector3(-1.5, 1.8, 1.5), 0.5, 1.1)
		if st > hold + 0.5 and not did:
			did = true
			_banner("ACHOO!", Color("fff6c8"), 1.2)
			mouth = 1.0
			for i in 9:
				var a := deg_to_rad(120.0 + i * 15.0)
				shot(_mouth_pos(), Vector3(cos(a), sin(a), 0) * 5.5, "enemy_big", {"life": 4.0})
	if st > hold + 1.0:
		go("fight")


func _menu() -> void:
	if st < 0.02:
		var m: String = MENU[menu_i % MENU.size()]
		menu_i += 1
		dests = [m]
		_banner("TODAY'S SPECIAL:\n%s!" % str(MENU_NAMES[m]), Color("ffe066"), 1.3)
		_sfx("order_bell")
		_munch("munch_order")
		_react[1] = 1.0
	ha_goal = HA_REST + Vector3(sin(st * 14.0) * 0.6, absf(sin(st * 14.0)) * 0.8, 0)   # tap tap tap
	if st > 1.0:
		ha_goal = HA_REST
		go(str(dests[0]))


func _bisque() -> void:
	# Bathysphere callback: mortar shells from the ladle
	var n := 6 + (2 if phase >= 3 else 0)
	ha_goal = Vector3(-6.5, 11.5, 0.6)
	if volley < n and st > 0.4 + volley * _pace(0.32):
		var from := hand_a.global_position + Vector3(0, -LADLE_DROP + 1.0, 0)
		var x := _floor_x(_target_lx() + randf_range(-3.5, 3.5))
		warn(global_position + Vector3(x, 1.2, 1.0), 0.7, 0.8)
		lob_at(from, global_position + Vector3(x, 0.3, 0))
		volley += 1
	if volley >= n and st > 0.4 + n * _pace(0.32) + 0.6:
		ha_goal = HA_REST
		go("fight")


func _gumbo() -> void:
	# Grand Gulper callback: waves of big bubbles, LOW (jump them) or HIGH (stay down)
	var waves := 4 + (1 if phase >= 2 else 0)
	if st < 0.02:
		warn(global_position + Vector3(span_r - 0.5, 3.5, 1.0), 0.6, 1.0)
	if volley < waves and st > 0.6 + volley * _pace(1.15):
		var x := global_position.x + span_r + 0.2
		var low := volley % 2 == 0
		var rows: Array = [0.85] if low else [2.75, 6.7]
		for y in rows:
			shot(Vector3(x, gnd + float(y), 0), Vector3(-5.2, 0, 0), "enemy_big", {"life": 9.0})
		volley += 1
	if volley >= waves and st > 0.6 + waves * _pace(1.15) + 0.5:
		go("fight")


func _crumble() -> void:
	# Crane-o-Tron callback: the open glove sweeps the floor, right to left. Jump it
	# (its top is ~1.45 m up) or stand on a tray.
	var y := 0.75
	var ready := _pace(1.0)
	var dur := 2.2 if not easy() else 2.7
	if st < 0.02:
		for i in 3:
			warn(global_position + Vector3(span_r - 2.0 - i * 6.0, 1.0, 1.0), ready, 0.9)
	if st < ready:
		hb_goal = Vector3(span_r - 0.3, y, 0.8)
		hb_rate = 6.0
		return
	if st < ready + dur:
		state = "crumble_hit"     # only the sweep hurts; the wind-up and the trip home are bumps
		var k := (st - ready) / dur
		hb_goal = Vector3(lerpf(span_r - 0.3, span_l + 0.5, k), y, 0.8)
		hb_rate = 30.0
		return
	state = "crumble"
	hb_goal = HB_REST
	hb_rate = 4.0
	if st > ready + dur + 0.9:
		go("fight")


func _eyescream() -> void:
	# Station Eye callback: her glasses glint, then a laser sweep from her eyes
	if st < 0.02:
		warn(head.global_position + Vector3(-1.0, 2.6, 2.5), 0.8, 1.2)
	if st < 0.8:
		return
	var passes := 1 if phase < 3 else 2
	var stp := 0.12 if not easy() else 0.16
	var per := int((262.0 - 186.0) / 7.0) + 1
	if volley < per * passes:
		if st > 0.8 + volley * stp:
			var i := volley % per
			var a := deg_to_rad(186.0 + i * 7.0) if (volley / per) % 2 == 0 else deg_to_rad(262.0 - i * 7.0)
			var eye := head.global_position + Vector3(-0.95, 0.55, 0)
			shot(eye, Vector3(cos(a), sin(a), 0) * 15.0, "enemy_laser")
			volley += 1
	elif st > 0.8 + volley * stp + 0.6:
		go("fight")


func _noodles() -> void:
	# Big Moonie callback: noodles burst out of the floor and spray up-and-over
	var n := 3 + (1 if phase >= 3 else 0)
	var tell := _pace(0.9)
	if st < 0.02:
		dests.clear()
		for i in n:
			var x := _floor_x(_target_lx()) if i == 0 else _floor_x(randf_range(span_l, span_r))
			dests.append(x)
			warn(global_position + Vector3(x, 1.0, 1.0), tell, 1.0)
	if st > tell and not did:
		did = true
		_shake(0.4)
		for x in dests:
			var at := global_position + Vector3(float(x), 0.4, 0)
			_noodle(at)
			for i in 5:
				var a := deg_to_rad(60.0 + i * 15.0)
				shot(at + Vector3(0, 0.6, 0), Vector3(cos(a), sin(a), 0) * 10.5, "enemy", {"gravity": 16.0, "life": 3.0})
	if st > tell + 1.4:
		go("fight")


func _noodle(at: Vector3) -> void:
	var n := node(get_parent())
	n.global_position = Vector3(at.x, gnd - 0.2, 0.4)
	var b := GM.begin()
	CM.cyl(b, 0.35, 0.45, 3.2, Color("ffe066"), Vector3(0, 1.6, 0), Vector3(0, 0, 8), 10)
	CM.ball(b, 0.22, WHITE, Vector3(-0.15, 3.0, 0.35))
	CM.ball(b, 0.22, WHITE, Vector3(0.22, 3.0, 0.35))
	CM.ball(b, 0.1, INK, Vector3(-0.12, 3.0, 0.52))
	CM.ball(b, 0.1, INK, Vector3(0.24, 3.0, 0.52))
	bake(n, b)
	n.scale = Vector3(1, 0.05, 1)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3(1, 1.1, 1), 0.15)
	tw.tween_property(n, "scale", Vector3(1, 0.9, 1), 0.2)
	tw.tween_interval(0.4)
	tw.tween_property(n, "scale", Vector3(1, 0.02, 1), 0.3)
	tw.tween_callback(n.queue_free)


func _surprise() -> void:
	# Slop Itself callback: goo drips from the sky, each with a "!" a beat before
	var n := 8 + phase * 2
	mouth = 0.6
	if volley < n and st > 0.2 + volley * _pace(0.32):
		var x := _floor_x(randf_range(span_l, span_r))
		if volley % 3 == 0:
			x = _floor_x(_target_lx())
		var top := gnd + minf(arena.size.y, 17.0) - 0.5
		warn(global_position + Vector3(x, top - gnd - 1.0, 1.0), 0.5, 0.7)
		shot(Vector3(global_position.x + x, top, 0), Vector3(0, -3.0, 0), "enemy_bomb", {"life": 5.0})
		volley += 1
	if volley >= n and st > 0.2 + n * _pace(0.32) + 0.8:
		go("fight")


func _nuggets() -> void:
	if st < 0.02:
		_banner("GOLDEN NUGGETS!", Color("ffcf3a"), 1.4)
		hb_goal = Vector3(span_r - 0.5, 4.5, 0.8)
	if volley == 0 and st > 0.6:
		volley = 1
		for i in 2:
			var e := minion("slop_blob", global_position + Vector3(span_r - 0.6, 4.0 + i * 0.6, 0), {"elite": true})
			if e and e.has_method("launch"):
				e.launch(Vector3(-randf_range(4.0, 7.0), 6.5, 0))
	if st > 1.3:
		hb_goal = HB_REST
		go("fight")


func _spoon(dt: float) -> void:
	# THE BIG SPOON: half the floor glows red, the spoon hovers... and SPLAT.
	# Escape to the other half, or hop up onto a tray (the spoon stops at 3 m).
	var tell := 1.9 if not easy() else 2.3
	if st < 0.02:
		var mid := (span_l + span_r) * 0.5
		var left := _target_lx() < mid
		half_x0 = span_l - 0.5 if left else mid
		half_x1 = mid if left else span_r + 0.3
		red_zone.visible = true
		red_zone.position = Vector3((half_x0 + half_x1) * 0.5, 1.5, 0)
		red_zone.scale = Vector3(half_x1 - half_x0, 3.0, 1)
		spoon.visible = true
		spoon_y = 20.0
		spoon.scale = Vector3((half_x1 - half_x0) / 8.0, 1.0, 1.0)
		_banner("THE BIG SPOON!", Color("ff5a7a"), 1.6)
		_sfx("boss_roar")
		did = false
		_whoosh = false
	var cx := (half_x0 + half_x1) * 0.5
	if st < tell:
		spoon_y = lerpf(spoon_y, 8.5, 4.0 * dt)
		red_zone.visible = fmod(st, 0.3) < 0.2
		mouth = 0.5
	elif st < tell + 0.16:
		if not _whoosh:
			_whoosh = true
			_sfx("spoon_whoosh")
		spoon_y = lerpf(spoon_y, 1.1, 30.0 * dt)
		red_zone.visible = true
	elif not did:
		did = true
		spoon_y = 1.1
		red_zone.visible = false
		p_spoon.box = Rect2(half_x0, 0.0, half_x1 - half_x0, 3.0)
		p_spoon.enabled = true
		_spare_one(p_spoon.bs_box(), 0.75)
		_shake(1.0)
		if main and main.has_method("hitstop"):
			main.hitstop(0.08)
		_sfx("boom_l")
		var fx = main.get("fx") if main else null
		for i in 5:
			var at := global_position + Vector3(lerpf(half_x0, half_x1, (float(i) + 0.5) / 5.0), 0.5, 0.5)
			if fx != null and fx.has_method("goo"):
				fx.goo(at, 6, SOUP)
	elif st > tell + 0.55:
		p_spoon.enabled = false
		spoon_y = lerpf(spoon_y, 22.0, 3.0 * dt)
		if st > tell + 1.6:
			spoon.visible = false
			go("fight")
	spoon.position = Vector3(cx, spoon_y, 1.0)


func _stir() -> void:
	# THE BIG STIR: the ladle whirls, then a two-armed bullet spiral from her mouth
	if st < 0.02:
		warn(_mouth_pos() + Vector3(-1.5, 1.8, 1.5), 0.8, 1.2)
		_banner("THE BIG STIR!", Color("ffb3e0"), 1.3)
		_stir_a = deg_to_rad(100.0)
	ha_goal = HA_REST + Vector3(cos(st * 9.0) * 1.6, sin(st * 9.0) * 1.2, 0)
	ha_rate = 12.0
	if st < 0.8:
		mouth = st / 0.8
		return
	mouth = 1.0
	var dur := 3.2
	var stp := 0.11 if not easy() else 0.15
	if st < 0.8 + dur:
		if st > 0.8 + volley * stp:
			volley += 1
			_stir_a += deg_to_rad(13.0)
			for arm in 2:
				var a := _stir_a + PI * float(arm)
				var d := Vector3(cos(a), sin(a), 0)
				if d.x < 0.15:   # only toward the heroes
					shot(_mouth_pos(), d * 6.5, "enemy", {"life": 5.0})
		return
	ha_goal = HA_REST
	ha_rate = 4.0
	if st > 0.8 + dur + 0.6:
		go("fight")


func _mouth_pos() -> Vector3:
	return jaw.global_position + Vector3(-0.3, 0, 0)


# ======================================================================= phases

func part_hit(p: Node3D, dmg: float, at: Vector3, k: String, from: Node) -> void:
	if state == "cut":
		return
	super.part_hit(p, dmg, at, k, from)


func damage(dmg: float) -> void:
	if state == "cut":
		go("fight")
	if t - _ouch_t > 9.0 and state != "sniff":
		_ouch_t = t
		_munch("munch_hurt")
	super.damage(dmg)


func _on_phase(i: int) -> void:
	plan.clear()
	lean_goal = 0.0
	ha_goal = HA_REST
	hb_goal = HB_REST
	p_spoon.enabled = false
	red_zone.visible = false
	spoon.visible = false
	go("cut")
	_cut = 3.0
	_shake(0.6)
	_boom(_mouth_pos(), 2.5, "m")
	if i >= 1 and trays.is_empty():
		_trays()
	match i:
		1:
			_munch("munch_laugh")
			_banner("TODAY'S SPECIALS", Color("ffe066"), 1.6)
			_talk(0.1, "MADAME MUNCH", "Trays out, kiddos! Time for TODAY'S SPECIALS!")
			_talk(1.6, "THE SLOP", "hee hee! I'm on the MENU!")
		2:
			_cut = 3.8
			_munch("munch_seconds")
			_sfx("sizzle")
			_banner("WHO WANTS SECONDS?!", Color("ff9a4a"), 1.6)
			_talk(0.1, "THE SLOP", "MOM! You're embarrassing me in front of the heroes!")
			_talk(1.3, "MADAME MUNCH", "Don't you 'mom' me! You crawled out of the pot and took over a GALAXY!")
			_talk(2.8, "SLOP BARON", "I've been working for... SOUP?!")
			_bob_trays()
		_:
			_cut = 3.4
			_munch("munch_lastcall")
			_banner("LAST CALL!", Color("ff5a7a"), 2.0)
			_talk(0.1, "MADAME MUNCH", "LAST CALL! Kitchen closes in five... four...")
			_talk(1.6, "SLOP BARON", "She's getting the BIG spoon! Everybody hide!")
			_talk(2.7, "THE SLOP", "hee... eep.")
			_bob_trays()
	_react = [1.0, 1.0]
	if main != null and main.has_method("spawn_pickup"):   # QA4: a heart off her tray each course
		main.spawn_pickup("heart", Vector3(global_position.x + (span_l + span_r) * 0.5, gnd + 7.0, 0))


func _cutscene(dt: float) -> void:
	mouth = 0.35 + sin(st * 10.0) * 0.3
	if phase >= 2:
		glow.light_energy = lerpf(glow.light_energy, 2.2 if phase == 2 else 2.8, 2.0 * dt)
		if phase >= 3:
			glow.light_color = Color(1.0, 0.3, 0.45)
	if st > _cut:
		go("fight")


func _trays() -> void:
	# the arena transformation: three lunch trays slide down as jump-through platforms
	var Kit = load("res://scripts/bs_kit.gd")
	var stl := {"plat": Color("b9c2d0"), "plat_top": Color("ff9ec4")}
	var u := span_r - span_l
	var spots := [[0.10, 3.3], [0.42, 6.0], [0.74, 3.3]]
	for s in spots:
		var x := global_position.x + span_l + u * float(s[0])
		var y := gnd + float(s[1])
		var pl: Node3D = Kit.platform(get_parent(), x, y + 12.0, 4.0, stl)
		pl.set_meta("rest_y", y)
		var tw := pl.create_tween()
		tw.tween_property(pl, "position:y", y, 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		trays.append(pl)


func _bob_trays() -> void:
	var Kit = load("res://scripts/bs_kit.gd")
	for i in trays.size():
		var pl: Node3D = trays[i]
		if is_instance_valid(pl) and not pl.has_meta("bs_mover"):
			pl.position.y = float(pl.get_meta("rest_y", pl.position.y))
			Kit.mover(pl, Vector3(0, 0.9 if i != 1 else 0.0, 0) if i != 1 else Vector3(2.2, 0, 0), 3.6 + i * 0.5, float(i) * 0.3)


func _exit_tree() -> void:
	for e in _bombs:
		if is_instance_valid(e["ring"]):
			(e["ring"] as Node).queue_free()
	_bombs.clear()
	for pl in trays:
		if is_instance_valid(pl):
			pl.queue_free()
	trays.clear()


# ======================================================================= animation

func _animate(dt: float) -> void:
	# queued radio lines
	while not _lines.is_empty() and t >= float(_lines[0][0]):
		var ln: Array = _lines.pop_front()
		say(str(ln[2]), str(ln[1]))
	lean = lerpf(lean, lean_goal, 4.0 * dt)
	var wob := sin(t * 2.0) * 0.12
	head.position = HEAD_UP.lerp(HEAD_LEAN, lean) + Vector3(0, wob, 0)
	head.rotation.z = 0.35 * lean + sin(t * 1.3) * 0.04
	_stretch(neck, Vector3(0, 9.6, -1.6), head.position + Vector3(0, -1.6, -0.3))
	if not dying and not (state in ["peas", "intro", "cut", "stir", "surprise"]):
		mouth = lerpf(mouth, 0.0, 3.0 * dt)
	jaw.scale = Vector3(1, 0.35 + mouth * 1.1, 1)
	# googly pupils roll toward the target
	var d := tpos() - pupils_n.global_position
	var dv := Vector2(d.x, d.y).normalized() * 0.16
	pupils_n.position = Vector3(dv.x, 0.5 + dv.y, 2.25)
	hand_a.position = hand_a.position.lerp(ha_goal, minf(1.0, ha_rate * dt))
	hand_b.position = hand_b.position.lerp(hb_goal, minf(1.0, hb_rate * dt))
	if not (state in ["slam", "slam_hit", "slam_back"]):
		ha_rate = lerpf(ha_rate, 5.0, dt)
	if not (state in ["crumble", "crumble_hit"]):
		hb_rate = lerpf(hb_rate, 5.0, dt)
	_stretch(arm_a, SH_A, hand_a.position + Vector3(0, 0.9, -0.8))
	_stretch(arm_b, SH_B, hand_b.position + Vector3(0, 0.9, -0.8))
	p_face.position = head.position
	p_face.mul = 1.25 + lean
	p_hand_a.position = hand_a.position
	p_ladle.position = hand_a.position + Vector3(0, -LADLE_DROP, 0)
	p_hand_b.position = hand_b.position
	# goofy sidekicks: the Slop wobbles in its bowl, the Baron shakes his fist
	_react[0] = maxf(0.0, _react[0] - dt * 1.5)
	_react[1] = maxf(0.0, _react[1] - dt * 1.5)
	var k0: float = _react[0]
	var k1: float = _react[1]
	kid.scale = Vector3(1.0 + sin(t * 18.0) * 0.12 * k0 + sin(t * 3.0) * 0.03, 1.0 - sin(t * 18.0) * 0.12 * k0, 1.0)
	kid.position.y = 3.5 + absf(sin(t * 9.0)) * 0.5 * k0
	baron.rotation.z = sin(t * 7.0) * (0.08 + 0.25 * k1)
	baron.position.y = 3.5 + absf(sin(t * 11.0)) * 0.4 * k1
	if phase >= 3 and not dying:
		glow.light_energy = 2.2 + sin(t * 8.0) * 0.8


# ======================================================================= fair play

func _attack_label() -> String:
	match state:
		"slam", "slam_hit", "slam_back":
			return "ladle_splash"
		"meatballs":
			return "meatball"
		"bisque":
			return "bisque_mortar"
		"surprise":
			return "goo_drip"
		"stir":
			return "big_stir"
		"peas":
			return "peas"
	return state


func _tag(label: String) -> Node3D:
	var tg = _tags.get(label)
	if tg != null and is_instance_valid(tg):
		return tg
	var n := Tag.new()
	n.kind = "%s/%s" % [boss_name, label]
	n.name = "Munch_" + label
	add_child(n)
	_tags[label] = n
	return n


## Same as the base shot, but each attack fires from its own named Tag (so a down reports
## e.g. "MADAME MUNCH/meatball"), and her bombs carry no damage of their own: Munch
## resolves each blast herself, with a floor ring showing its area and a squad cap.
func shot(at: Vector3, v: Vector3, kind: String = "enemy", opts: Dictionary = {}) -> void:
	if main == null:
		return
	if easy():
		v *= 0.85
	var tg := _tag(_attack_label())
	var bl = main.get("bullets")
	if bl != null and bl.has_method("spawn"):
		var o := opts.duplicate()
		if kind == "enemy_bomb":
			o["dmg"] = 0.0
		bl.spawn(Vector3(at.x, at.y, 0), v, kind, 1, tg, -1.0, o)
		if kind == "enemy_bomb" and bl.get("b") is Array and not (bl.b as Array).is_empty():
			_track_bomb(bl.b.back(), tg)
	elif main.has_method("fire"):
		main.fire(at, v.normalized(), kind, 1, tg)
	var fx = main.get("fx")
	if fx != null and fx.has_method("muzzle"):
		fx.muzzle(at, v.normalized(), Color(1.0, 0.6, 0.25))
	_sfx("enemy_shot", -2.0)


func _ring(r: float, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.22
	tm.outer_radius = r
	tm.rings = 24
	tm.ring_segments = 6
	m.mesh = tm
	m.scale = Vector3(1.0, 0.25, 1.0)
	m.material_override = load("res://scripts/toon.gd").flat(col)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _track_bomb(d: Dictionary, tg: Node3D) -> void:
	# where will it land? (ballistic, against her floor)
	var floor_y := global_position.y
	var p: Vector3 = d["p"]
	var v: Vector3 = d["v"]
	var g := float(d["g"])
	var step := 1.0 / 60.0
	var tt := 0.0
	while tt < float(d["life"]) and not (v.y < 0.0 and p.y <= floor_y + 0.35):
		v.y -= g * step
		p += v * step
		tt += step
	_bomb_n += 1
	d["munch"] = _bomb_n
	var r := float(d["boom"])
	var ring := _ring(r, Color(1.0, 0.3, 0.15, 0.6))
	get_parent().add_child(ring)
	ring.global_position = Vector3(p.x, floor_y + 0.05, 0.3)
	_bombs.append({"d": d, "tag": tg, "ring": ring})


func _bomb_tick() -> void:
	if _bombs.is_empty() or main == null:
		return
	var bl = main.get("bullets")
	var live := {}
	if bl != null and bl.get("b") is Array:
		for d in bl.b:
			if (d as Dictionary).has("munch"):
				live[int(d["munch"])] = true
	var keep: Array = []
	for e in _bombs:
		var d: Dictionary = e["d"]
		var ring = e["ring"]
		if live.has(int(d["munch"])):
			if is_instance_valid(ring):
				var k := 1.0 + 0.1 * sin(t * 20.0)
				(ring as Node3D).scale = Vector3(k, 0.25, k)
			keep.append(e)
			continue
		if is_instance_valid(ring):
			(ring as Node).queue_free()
		if not dying:
			_blast(d["p"], float(d["boom"]), e["tag"])
	_bombs = keep


## A blast from one of her bombs: hurts heroes in its radius (nearest first), but over any
## 2 s of blasts (a whole mortar volley) it never downs every living hero: the rest just get shoved.
func _blast(at: Vector3, r: float, tg: Node3D) -> void:
	if not main.has_method("living_players"):
		return
	var alive: Array = main.living_players()
	if t - _bwin_t > BLAST_WIN:
		_bwin_t = t
		_bwin_alive = alive.size()
		_bwin_n = 0
	var hits: Array = []
	for pl in alive:
		if not (pl is Node3D) or not pl.has_method("bs_box"):
			continue
		var iv = pl.get("invuln")
		if iv != null and float(iv) > 0.0:
			continue
		var bx: Rect2 = pl.bs_box()
		var cp := Vector2(clampf(at.x, bx.position.x, bx.end.x), clampf(at.y, bx.position.y, bx.end.y))
		var dd := cp.distance_to(Vector2(at.x, at.y))
		if dd <= r:
			hits.append([dd, pl])
	hits.sort_custom(func(a, b2): return float(a[0]) < float(b2[0]))
	var cap := maxi(1, _bwin_alive - 1) - _bwin_n
	for h in hits:
		var pl: Node3D = h[1]
		if cap > 0:
			cap -= 1
			_bwin_n += 1
			pl.bs_hit(1.0, at, "boom", tg if is_instance_valid(tg) else self)
		else:
			bump(pl, Rect2(at.x - 0.5, at.y - 0.5, 1.0, 1.0))


## A squad-wide hit (the big spoon): if it would catch every living hero, the one nearest
## its edge is spared (a shove + a short blink).
func _spare_one(box: Rect2, sec: float) -> void:
	if main == null or not main.has_method("living_players"):
		return
	var alive: Array = main.living_players()
	if alive.size() < 2:
		return
	var inside: Array = []
	for pl in alive:
		if pl is Node3D and pl.has_method("bs_box") and (pl.bs_box() as Rect2).intersects(box):
			inside.append(pl)
	if inside.size() < alive.size():
		return
	var best: Node3D = null
	var bd := 1e9
	for pl in inside:
		var x: float = (pl as Node3D).global_position.x
		var dd := minf(absf(x - box.position.x), absf(box.end.x - x))
		if dd < bd:
			bd = dd
			best = pl
	if best != null:
		bump(best, box)
		best.set("invuln", sec)


# ======================================================================= death

func _death_start() -> void:
	for e in _bombs:
		if is_instance_valid(e["ring"]):
			(e["ring"] as Node).queue_free()
	_bombs.clear()    # bombs still in the air pop harmlessly (their bullets carry no damage)
	if _ladle_mark != null:
		_ladle_mark.visible = false
	lean_goal = 0.3
	ha_goal = HA_REST
	hb_goal = HB_REST
	p_spoon.enabled = false
	red_zone.visible = false
	spoon.visible = false
	_lines.clear()
	_munch("munch_defeat")
	_talk(0.1, "MADAME MUNCH", "Oh my stars... you cleaned your plates. Every. Last. One.")
	_talk(2.0, "THE SLOP", "hee hee... is there DESSERT?")
	_talk(3.4, "SLOP BARON", "I'm retiring. To a SALAD bar.")
	_react = [1.0, 1.0]


func _dying(dt: float) -> void:
	# a long, happy celebration: pops and confetti, she floats off to the stars,
	# then one ENORMOUS dessert blast
	_animate(dt)
	var fx = main.get("fx") if main else null
	if st < 5.0:
		mouth = 0.5 + sin(st * 12.0) * 0.4
		if fmod(st, 0.2) < dt:
			_boom(_rand_point(), randf_range(1.2, 2.4), "s" if randf() < 0.5 else "m")
			_shake(0.3)
			if fx != null and fx.has_method("confetti") and randf() < 0.5:
				fx.confetti(_rand_point(), 10)
		_flash = 0.05 if fmod(st, 0.14) < 0.07 else 0.0
		glow.light_energy = 2.0 + sin(st * 20.0)
		glow.light_color = Color.from_hsv(fmod(st * 0.4, 1.0), 0.5, 1.0)
		if st > 3.6:
			# up, up and away (spinning, shrinking: a new star in the sky)
			var k := (st - 3.6) / 1.4
			position.y = gnd + k * k * 6.0
			rig.rotation.y = k * 3.0
			scale = Vector3.ONE * maxf(0.2, 1.0 - k * 0.7)
		else:
			position.x += sin(st * 50.0) * 0.03
		return
	if not _gone:
		_gone = true
		go("gone")
		var c2 := Vector3(arena.get_center().x, gnd + minf(arena.size.y, 17.0) * 0.55, 0.5)
		if main and main.has_method("hitstop"):
			main.hitstop(0.3)
		_shake(1.2)
		_boom(c2, 7.0, "l")
		if fx != null and fx.has_method("goo"):
			for i in 8:
				var a := TAU * float(i) / 8.0
				var at := c2 + Vector3(cos(a) * 6.0, sin(a) * 4.0, 0)
				if fx.has_method("explosion"):
					fx.explosion(at, 3.0)
				fx.goo(at, 12, [SLOPC, SOUP, PINK, GLOVE][i % 4])
			fx.confetti(c2, 90)
			fx.confetti(c2 + Vector3(-6, 2, 0), 50)
			fx.confetti(c2 + Vector3(6, 2, 0), 50)
		else:
			FoeFx.goo_pop(get_parent(), c2, Models.SLOP, 4.0)
		_banner("GOLD STARS FOR EVERYONE!", Color("ffd84a"), 2.2)
		_sfx("boom_l", 6.0)
		alive = false
		visible = false
		if main and main.has_method("add_score"):
			for pl in (main.get("players") if main.get("players") != null else []):
				if pl and pl.get("slot") != null:
					main.add_score(int(pl.slot), 10000, c2 if int(pl.slot) == 0 else null)
		defeated.emit()
		var tw := create_tween()
		tw.tween_interval(0.6)
		tw.tween_callback(queue_free)
