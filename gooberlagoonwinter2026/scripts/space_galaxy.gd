extends Node3D
## TATOO-HOTH-ENDOR PRIME ("The Stitched-Together Star Wars Galaxy Planet"):
##   A coherent 5-biome sci-fi adventure world floating in the Goober Solar System
##   beneath Twin Glowing Suns, built around the bustling Central Mos Goober Cantina!
##     * CENTER: Mos Goober Cantina (Modal Bith-Goober Band, original Cantina Swing
##       Jazz, Wuher-Bot's Blue Milk, Ham Solo & Chew-Barker, Greed-O, Capt. Pik-Card
##       & Cmdr. Spork, Master Yogurts, Daft Vader, R2-Goober & C-3P-Oh-No!)
##     * SOUTH:  Tatooine Desert (X-Wing Landing Pad, Homestead, Landspeeder, Burping Sarlacc!)
##     * WEST:   Hoth Ice Trench (28 m Striding AT-AT Walker, Shield Generators, Ice Chest!)
##     * NORTH:  Dagobah Swamp (Sunken X-Wing + Mud Hut) & Endor Redwood Ewok Treehouses!
##     * EAST:   Mustafar Lava Ridge (Floating Catwalks climbing to "THE HIGH GROUND"!)

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const PropsScript = preload("res://scripts/props.gd")
const Story = preload("res://scripts/story.gd")

const GALAXY_CENTER := Vector3(285.0, 2610.0, -260.0)
const PLANET_R := 116.0

const SAND := Color("e8c484")
const ADOBE := Color("ead8b5")
const SNOW := Color("eef7ff")
const ICE := Color("7ad8ff")
const SWAMP := Color("3b7a48")
const REDWOOD := Color("6e3e22")
const LEAF := Color("3b8c3e")
const BASALT := Color("2e2a33")
const LAVA := Color("ff5c1c")
const GOLD := Color("ffd23f")
const CYAN := Color("66eeff")
const CRIMSON := Color("e03630")
const CREAM := Color("faf2df")
const DARK := Color("1a1c26")

var xwing_mgr: Node = null
var on_planet := false
var parked_xwing: Node3D
var band_members: Array = []        # [Node3D, phase]
var atat_legs: Array = []           # [Node3D, phase]
var sarlacc_tents: Array = []       # [Node3D, phase]
var sarlacc_pos := Vector3.ZERO
var high_ground_pos := Vector3.ZERO
var high_ground_claimed := false
var burp_cd := 0.0
var t := 0.0


func _ready() -> void:
	name = "GalaxyPlanet"
	set_meta("no_cull", true)
	position = GALAXY_CENTER

	_build_planetary_base_and_suns()
	_build_central_cantina()
	_build_south_tatooine()
	_build_west_hoth()
	_build_north_dagobah_endor()
	_build_east_mustafar()
	_register_cantina_music()


# =================================================================== base & Twin Suns

func _build_planetary_base_and_suns() -> void:
	# Massive circular stitched planet plateau + rocky space-asteroid underside!
	Toon.land(self, PLANET_R + 8.0, PLANET_R + 2.0, -14.0, 0.0, Color("6c5d4c"))
	Toon.land(self, PLANET_R, PLANET_R - 2.0, 0.0, 1.0, SAND)
	Toon.cyl(self, PLANET_R * 0.25, PLANET_R * 0.96, 42.0, Color("5a4e43"), Vector3(0, -34.0, 0), Vector3.ZERO, false, 16)
	# Distinct quadrant biome ground overlays cleanly stitched together around Central Plaza!
	# West = Hoth Snowfield
	var hoth_pad := Toon.cyl(self, 44.0, 46.0, 0.3, SNOW, Vector3(-62.0, 1.08, 0.0), Vector3.ZERO, false, 18)
	hoth_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# North-West = Dagobah Emerald Swamp + North-East = Endor Mossy Forest
	Toon.cyl(self, 34.0, 36.0, 0.3, SWAMP, Vector3(-28.0, 1.08, -62.0), Vector3.ZERO, false, 16)
	Toon.cyl(self, 36.0, 38.0, 0.3, LEAF, Vector3(26.0, 1.08, -62.0), Vector3.ZERO, false, 16)
	# East = Mustafar Basalt & Glowing Lava Basin
	Toon.cyl(self, 44.0, 46.0, 0.3, BASALT, Vector3(62.0, 1.08, 0.0), Vector3.ZERO, false, 18)
	var lava_pool := Toon.cyl(self, 32.0, 32.0, 0.38, LAVA, Vector3(64.0, 1.12, 0.0), Vector3.ZERO, false, 16)
	lava_pool.material_override = Toon.mat(LAVA, false, 1.9)
	# Center = Mos Goober Sandstone Spaceport Plaza
	Toon.cyl(self, 34.0, 35.0, 0.32, Color("d8c59e"), Vector3(0.0, 1.12, 0.0), Vector3.ZERO, false, 20)

	# ICONIC TWIN SUNS glowing warmly over the southern desert horizon!
	var sun1 := Toon.ball(self, 18.0, Color("ffe066"), Vector3(-42.0, 118.0, 190.0), Vector3.ONE, false)
	sun1.material_override = Toon.mat(Color("ffe675"), false, 2.8)
	var sun2 := Toon.ball(self, 13.0, Color("ff8844"), Vector3(22.0, 96.0, 205.0), Vector3.ONE, false)
	sun2.material_override = Toon.mat(Color("ff9248"), false, 2.6)

	# Orbital Landing Ring & Space Banner so pilots spot the Star Wars Planet from Orbit!
	var ring := Toon.add_mesh(self, Toon.torus_mesh(PLANET_R + 12.0, PLANET_R + 15.0), CYAN, Vector3(0, 6.0, 0), Vector3(12, 0, -8), false)
	ring.material_override = Toon.mat(CYAN, false, 1.4)
	Toon.sign_label(self, "TATOO-HOTH-ENDOR PRIME", Vector3(0, 56.0, 0), 82, GOLD)


# =================================================================== CENTER: Mos Goober Cantina

func _build_central_cantina() -> void:
	# Open-arch Mos Goober Cantina dome right in the heart of the planet!
	var ct := Node3D.new()
	ct.name = "MosGooberCantina"
	ct.position = Vector3(0.0, 1.2, 0.0)
	add_child(ct)

	# Curved sandstone walls with 4 huge wide open entryways (N, S, E, W) so you walk straight in!
	for k in 4:
		var a := float(k) * PI * 0.5 + PI * 0.25
		var wp := Vector3(cos(a) * 18.0, 4.2, sin(a) * 18.0)
		Toon.solid_box(ct, Vector3(14.0, 8.4, 2.2), ADOBE, wp, Vector3(0, -rad_to_deg(a) + 90.0, 0))
	# Cantina dome ring roof hovering cleanly overhead (open sunlit oculus in the center!)
	Toon.add_mesh(ct, Toon.torus_mesh(13.5, 20.5), ADOBE, Vector3(0, 9.0, 0), Vector3.ZERO, false)
	# Glowing neon Cantina marquee above South entrance!
	var neon := Toon.box(ct, Vector3(13.0, 2.4, 0.5), Color("181428"), Vector3(0, 10.6, 19.2), Vector3.ZERO, false)
	neon.material_override = Toon.mat(Color("22183a"), false, 0.4)
	Toon.sign_label(ct, "MOS GOOBER CANTINA", Vector3(0, 10.8, 19.8), 54, CYAN)
	Toon.sign_label(ct, "(NO DROIDS... EXCEPT BEAGLES)", Vector3(0, 8.8, 19.8), 30, GOLD)

	# Circular Neon-Cyan Blue Milk Bar right in the middle of the Cantina!
	Toon.solid_box(ct, Vector3(9.5, 1.4, 3.4), Color("70523c"), Vector3(0, 0.7, -2.5))
	var strip := Toon.box(ct, Vector3(9.8, 0.22, 3.6), CYAN, Vector3(0, 1.45, -2.5), Vector3.ZERO, false)
	strip.material_override = Toon.mat(CYAN, false, 2.2)
	# Glowing Blue Milk mugs lined up on the counter!
	for mx in [-3.2, -1.6, 1.6, 3.2]:
		var mug := Toon.cyl(ct, 0.22, 0.20, 0.55, Color("56d8ff"), Vector3(mx, 1.85, -1.6), Vector3.ZERO, false, 8)
		mug.material_override = Toon.mat(Color("56d8ff"), false, 1.8)

	# Raised Stage on the North-East wall with the 4-Piece MODAL BITH-GOOBER BAND!!
	var stg := Vector3(10.0, 0.0, -10.0)
	Toon.solid_box(ct, Vector3(8.5, 1.0, 4.8), Color("46374f"), stg + Vector3(0, 0.5, 0), Vector3(0, -45, 0))
	band_members.clear()
	for k in 4:
		var bn := Node3D.new()
		var off := Vector3(-3.0 + float(k) * 2.0, 1.0, 0).rotated(Vector3.UP, deg_to_rad(-45.0))
		bn.position = stg + off
		bn.rotation.y = deg_to_rad(-45.0)
		ct.add_child(bn)
		Toon.cyl(bn, 0.24, 0.30, 0.9, DARK, Vector3(0, 0.65, 0), Vector3.ZERO, true, 8)
		# Classic bulbous Bith alien head + giant dark alien eyes + shiny brass kloo-horn!
		Toon.ball(bn, 0.34, Color("e6c8a8"), Vector3(0, 1.38, 0), Vector3(1.15, 1.05, 1.05))
		for sx in [-0.13, 0.13]:
			Toon.ball(bn, 0.085, DARK, Vector3(sx, 1.38, 0.30), Vector3.ONE, false)
		Toon.cyl(bn, 0.06, 0.22, 1.05, GOLD, Vector3(0, 1.15, 0.55), Vector3(68, 0, 0), false, 8)
		band_members.append([bn, float(k) * 1.4])
	Toon.sign_label(ct, "THE MODAL BITH-GOOBERS", stg + Vector3(0, 3.8, 0), 32, GOLD)

	# --- SCUM, VILLAINY & STAR WARS + STAR TREK GOOFY CAST! ---
	# 1. Bartender Wuher-Bot behind the Blue Milk Bar!
	_make_cantina_npc(ct, Vector3(0, 0, -4.8), 0.0, "Wuher-Bot", Color("a8b4c4"), Color("5c6878"), CYAN, "Order Blue Milk!", _talk_wuher)
	# 2. Ham Solo & Chew-Barker in the West Booth (with laser scorch mark!)
	Toon.solid_box(ct, Vector3(3.6, 1.0, 2.2), Color("70523c"), Vector3(-11.5, 0.5, 4.0))
	Toon.ball(ct, 0.45, Color("141216"), Vector3(-16.5, 2.2, 4.0), Vector3(0.2, 1.0, 1.0), false)
	_make_cantina_npc(ct, Vector3(-11.5, 0, 1.8), 0.0, "Ham Solo", CREAM, DARK, Color("f0c4a0"), "Talk to Ham Solo", _talk_ham)
	_make_cantina_npc(ct, Vector3(-13.8, 0, 2.2), 0.2, "Chew-Barker", Color("6b4022"), Color("4a2a14"), Color("6b4022"), "Hug Chew-Barker", _talk_chewie, 1.35)
	_make_cantina_npc(ct, Vector3(-11.5, 0, 6.2), PI, "Greed-O", Color("d8822b"), Color("2f6cb0"), Color("48b85a"), "Talk to Greed-O", _talk_greedo)
	# 3. Star Trek Booth (East!): Captain Jean-Luc Pik-Card & Cmdr. Spork!
	Toon.solid_box(ct, Vector3(3.6, 1.0, 2.2), Color("70523c"), Vector3(11.5, 0.5, 4.0))
	_make_cantina_npc(ct, Vector3(11.5, 0, 1.8), 0.0, "Capt. Pik-Card", CRIMSON, DARK, Color("f2ccb0"), "Talk to Capt. Pik-Card", _talk_pikcard)
	_make_cantina_npc(ct, Vector3(11.5, 0, 6.2), PI, "Cmdr. Spork", Color("2b7cd8"), DARK, Color("eed2b4"), "Talk to Cmdr. Spork", _talk_spork)
	# 4. Master Yogurts hovering on a green cushion near the North arch!
	_make_cantina_npc(ct, Vector3(-4.0, 0.45, -12.0), 0.1, "Master Yogurts", Color("c8b288"), Color("786444"), Color("5cc852"), "Talk to Master Yogurts", _talk_yogurts, 0.68)
	# 5. Daft Vader sipping a tiny pink umbrella smoothie by the SE arch!
	var dv := _make_cantina_npc(ct, Vector3(8.5, 0, 12.5), -0.6, "Daft Vader", DARK, DARK, DARK, "Talk to Daft Vader", _talk_vader, 1.28)
	var saber := Toon.cyl(dv, 0.06, 0.06, 1.65, CRIMSON, Vector3(0.55, 1.4, 0.35), Vector3(18, 0, -14), false, 8)
	saber.material_override = Toon.mat(CRIMSON, false, 2.8)
	# Tiny pink umbrella smoothie in his other hand!
	var cup := Toon.cyl(dv, 0.14, 0.10, 0.34, Color("ff6ea8"), Vector3(-0.48, 1.05, 0.32), Vector3.ZERO, false, 8)
	cup.material_override = Toon.mat(Color("ff6ea8"), false, 1.2)
	# 6. R2-Goober & C-3P-Oh-No greeting right by the South doorway!
	_make_cantina_npc(ct, Vector3(-6.2, 0, 14.2), 0.4, "C-3P-Oh-No", GOLD, GOLD, GOLD, "Talk to C-3P-Oh-No", _talk_3po, 1.05)
	var r2 := Node3D.new()
	r2.position = Vector3(-4.5, 0, 14.8)
	ct.add_child(r2)
	Toon.cyl(r2, 0.42, 0.42, 0.85, CREAM, Vector3(0, 0.55, 0), Vector3.ZERO, true, 12)
	Toon.ball(r2, 0.42, Color("2e6ad8"), Vector3(0, 0.98, 0), Vector3.ONE, true)
	var eye := Toon.ball(r2, 0.10, CRIMSON, Vector3(0, 1.08, 0.38), Vector3.ONE, false)
	eye.material_override = Toon.mat(CRIMSON, false, 2.0)


func _make_cantina_npc(parent: Node3D, at: Vector3, yaw: float, cname: String, shirt: Color, trim: Color, head: Color, prompt: String, talk: Callable, sc: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3.ONE * sc
	parent.add_child(n)
	Toon.cyl(n, 0.26, 0.36, 0.95, shirt, Vector3(0, 0.65, 0), Vector3.ZERO, true, 10)
	Toon.cyl(n, 0.32, 0.34, 0.24, trim, Vector3(0, 0.25, 0), Vector3.ZERO, false, 10)
	Toon.ball(n, 0.28, head, Vector3(0, 1.38, 0))
	for sx in [-0.10, 0.10]:
		Toon.ball(n, 0.044, DARK if head != DARK else CRIMSON, Vector3(sx, 1.42, 0.24), Vector3.ONE, false)
	if cname == "Master Yogurts":
		for sx in [-0.36, 0.36]:
			Toon.cyl(n, 0.0, 0.12, 0.48, head, Vector3(sx, 1.42, 0), Vector3(0, 0, sx * 75.0), false, 6)
	elif cname == "Daft Vader":
		Toon.cyl(n, 0.30, 0.42, 0.38, DARK, Vector3(0, 1.54, -0.04), Vector3.ZERO, false, 10)
	var lbl := Toon.sign_label(n, cname, Vector3(0, 2.25, 0), 30, GOLD)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var trig := GalaxyInteract.new()
	trig.prompt_text = prompt
	trig.interact_radius = 4.2
	trig.on_use = talk
	n.add_child(trig)
	return n


# =================================================================== 4 Stitched Outer Star Wars Biomes!

func _build_south_tatooine() -> void:
	# Spaceport Landing Pad for your Parked Tiny X-Wing!
	var pad := Vector3(0.0, 1.2, 52.0)
	Toon.cyl(self, 9.5, 10.2, 0.45, Color("7f8d9c"), pad, Vector3.ZERO, true, 18)
	var pring := Toon.add_mesh(self, Toon.torus_mesh(8.2, 8.8), CYAN, pad + Vector3(0, 0.35, 0), Vector3.ZERO, false)
	pring.material_override = Toon.mat(CYAN, false, 1.8)
	Toon.sign_label(self, "MOS GOOBER LANDING PAD", pad + Vector3(0, 4.8, 0), 40, CYAN)
	parked_xwing = _make_parked_xwing()
	parked_xwing.position = pad + Vector3(0, 0.45, 0)
	add_child(parked_xwing)
	var ltrig := GalaxyInteract.new()
	ltrig.position = pad + Vector3(0, 1.5, 0)
	ltrig.prompt_text = "Launch back to Orbit!"
	ltrig.interact_radius = 6.5
	ltrig.on_use = _depart_planet
	add_child(ltrig)

	# Iconic White Domed Moisture Homestead + Moisture Vaporators + Red Landspeeder!
	var hm := Vector3(-30.0, 1.1, 68.0)
	Toon.ball(self, 6.2, CREAM, hm + Vector3(0, 1.0, 0), Vector3(1.1, 0.85, 1.1))
	Toon.solid_box(self, Vector3(3.2, 3.0, 3.0), ADOBE, hm + Vector3(0, 1.5, 5.4))
	Toon.cyl(self, 0.25, 0.38, 12.0, Color("adb6c2"), hm + Vector3(11.0, 6.0, -4.0), Vector3.ZERO, true, 8)
	Toon.box(self, Vector3(4.5, 0.9, 2.6), Color("c44b3b"), hm + Vector3(14.0, 1.2, 6.0), Vector3(0, 28, 0))
	Toon.sign_label(self, "TWIN-SUN MOISTURE FARM", hm + Vector3(0, 8.5, 0), 36, GOLD)

	# Comical Burping Sarlacc Sand-Pit (East-South Dune)!
	sarlacc_pos = Vector3(34.0, 1.1, 66.0)
	Toon.add_mesh(self, Toon.torus_mesh(4.2, 6.2), Color("c49658"), sarlacc_pos + Vector3(0, 0.6, 0), Vector3.ZERO, false)
	Toon.cyl(self, 4.1, 4.1, 0.4, Color("2e1818"), sarlacc_pos + Vector3(0, 0.1, 0), Vector3.ZERO, false, 14)
	Toon.ball(self, 1.4, Color("a63e4a"), sarlacc_pos + Vector3(0, 0.8, 0), Vector3(1.0, 0.8, 1.0), false)
	sarlacc_tents.clear()
	for k in 6:
		var a := float(k) * TAU / 6.0
		var tn := Node3D.new()
		tn.position = sarlacc_pos + Vector3(cos(a) * 2.4, 0.6, sin(a) * 2.4)
		tn.rotation.y = -a
		add_child(tn)
		Toon.cyl(tn, 0.14, 0.38, 4.8, Color("b84c58"), Vector3(0, 2.4, 0), Vector3(0, 0, -24), false, 6)
		sarlacc_tents.append([tn, float(k) * 1.1])
	Toon.sign_label(self, "SARLACC PIT (DON'T FALL IN!)", sarlacc_pos + Vector3(0, 6.0, 0), 34, CRIMSON)


func _build_west_hoth() -> void:
	# Hoth Rebel Shield Generator Domes + Frozen Crystal Chest!
	var hc := Vector3(-72.0, 1.2, 26.0)
	for k in 4:
		Toon.ball(self, 3.2, Color("d8e6f5"), hc + Vector3(0, 2.6, -9.0 + float(k) * 6.0), Vector3(0.85, 1.15, 0.85))
	Toon.sign_label(self, "HOTH SNOW TRENCH", Vector3(-68.0, 14.0, 0.0), 42, ICE)
	PropsScript.chest(self, Vector3(-84.0, 1.2, -16.0), "galaxy_hoth_chest", {"glass": 55}, 90)

	# TOWERING 28 m CARTOON AT-AT WALKER striding dramatically across the Hoth ice plain!
	var at := Node3D.new()
	at.name = "GiantATATWalker"
	at.position = Vector3(-64.0, 1.2, -8.0)
	at.rotation.y = deg_to_rad(75.0)
	add_child(at)
	var grey := Color("9aa6b8")
	var grey2 := Color("6e7b8e")
	# Giant armored torso high up at y = 17.5 m!
	Toon.solid_box(at, Vector3(8.5, 9.0, 18.0), grey, Vector3(0, 18.5, 0))
	Toon.box(at, Vector3(9.0, 2.5, 16.5), grey2, Vector3(0, 16.5, 0), Vector3.ZERO, false)
	# Articulated neck + armored head with glowing red laser-viewport!
	Toon.cyl(at, 1.8, 2.1, 4.2, grey2, Vector3(0, 17.8, 10.6), Vector3(90, 0, 0), false, 8)
	Toon.solid_box(at, Vector3(4.6, 4.4, 6.2), grey, Vector3(0, 17.6, 14.6))
	var visor := Toon.box(at, Vector3(3.2, 0.85, 0.3), CRIMSON, Vector3(0, 18.0, 17.8), Vector3.ZERO, false)
	visor.material_override = Toon.mat(CRIMSON, false, 2.6)
	for sx in [-1.5, 1.5]:
		Toon.cyl(at, 0.22, 0.25, 3.4, DARK, Vector3(sx, 16.0, 18.5), Vector3(90, 0, 0), false, 6)
	# 4 towering swinging armored legs!
	atat_legs.clear()
	var leg_pos := [Vector3(-3.4, 14.5, 6.2), Vector3(3.4, 14.5, 6.2), Vector3(-3.4, 14.5, -6.2), Vector3(3.4, 14.5, -6.2)]
	for idx in leg_pos.size():
		var lg := Node3D.new()
		lg.position = leg_pos[idx]
		at.add_child(lg)
		Toon.solid_box(lg, Vector3(1.8, 14.5, 2.2), grey, Vector3(0, -7.2, 0))
		Toon.cyl(lg, 1.8, 2.5, 1.6, grey2, Vector3(0, -13.8, 0), Vector3.ZERO, true, 8)
		atat_legs.append([lg, float(idx) * PI * 0.5])


func _build_north_dagobah_endor() -> void:
	# DAGOBAH SWAMP (NW): Glowing emerald pond, tilted Sunken X-Wing nose & Yogurts' Mud Hut!
	var dg := Vector3(-30.0, 1.2, -62.0)
	var pond := Toon.cyl(self, 15.0, 15.5, 0.22, Color("38b878"), dg + Vector3(0, 0.1, 0), Vector3.ZERO, false, 16)
	pond.material_override = Toon.mat(Color("38b878"), false, 0.7)
	# Tilted Sunken X-Wing poking out of the emerald swamp!
	var sunk := _make_parked_xwing()
	sunk.position = dg + Vector3(-2.0, -0.3, -2.0)
	sunk.rotation = Vector3(-0.62, 0.5, 0.45)
	add_child(sunk)
	# Master Yogurts' cozy mossy mud dome hut!
	Toon.ball(self, 4.6, Color("6e5d48"), dg + Vector3(14.0, 1.0, -10.0), Vector3(1.1, 0.8, 1.1))
	var glow := Toon.box(self, Vector3(1.4, 1.6, 0.3), GOLD, dg + Vector3(14.0, 1.6, -5.4), Vector3.ZERO, false)
	glow.material_override = Toon.mat(GOLD, false, 1.6)
	Toon.sign_label(self, "DAGOBAH SWAMP", dg + Vector3(0, 8.5, 0), 38, Color("68f08c"))

	# ENDOR REDWOOD EWOK TREEHOUSE VILLAGE (NE)!
	var en := Vector3(28.0, 1.2, -62.0)
	var trunks := [Vector3(-12, 0, -6), Vector3(12, 0, -8), Vector3(0, 0, 12)]
	for tr in trunks:
		var tp: Vector3 = en + tr
		Toon.solid(self, Toon.cyl_mesh(2.4, 3.2, 26.0, 10), REDWOOD, tp + Vector3(0, 13.0, 0))
		Toon.ball(self, 9.5, LEAF, tp + Vector3(0, 26.0, 0), Vector3(1.2, 0.75, 1.2))
		# Elevated Ewok treehouse platform wrapping the trunk!
		Toon.solid(self, Toon.cyl_mesh(5.4, 5.4, 0.7, 10), Color("9e6b3b"), tp + Vector3(0, 9.5, 0))
		Toon.cyl(self, 0.0, 4.6, 3.6, Color("8a5a2c"), tp + Vector3(0, 14.5, 0), Vector3.ZERO, true, 8)
	# Suspended wooden Ewok rope-bridges connecting the treetops + ramp up!
	Toon.solid_box(self, Vector3(24.0, 0.4, 2.8), Color("9e6b3b"), en + Vector3(0, 9.5, -7.0))
	Toon.ramp(self, en + Vector3(0, 0.0, 24.0), en + Vector3(0, 9.5, 14.0), 3.2, Color("9e6b3b"))
	# Cute Furry Hooded Ewok-Goober Chief cheering "YUB-NUB!"
	_make_cantina_npc(self, en + Vector3(0, 0.2, 0), 0.0, "Chief Wicket-Bob", Color("8a552a"), Color("d88c38"), Color("8a552a"), "Cheer with Ewoks!", _talk_ewok, 0.72)
	Toon.sign_label(self, "ENDOR EWOK VILLAGE", en + Vector3(0, 19.0, 0), 40, GOLD)


func _build_east_mustafar() -> void:
	# Floating dark-steel lava catwalks stepping steadily up to "THE HIGH GROUND" summit!
	var steps := [
		Vector3(36.0, 2.2, 0.0),
		Vector3(46.0, 4.4, 5.0),
		Vector3(56.0, 7.0, -4.0),
		Vector3(68.0, 9.8, 3.0),
		Vector3(80.0, 12.8, 0.0),
	]
	for st in steps:
		Toon.solid_box(self, Vector3(7.5, 0.7, 7.5), Color("3c4252"), st)
		var trim := Toon.box(self, Vector3(7.8, 0.2, 7.8), LAVA, st + Vector3(0, -0.35, 0), Vector3.ZERO, false)
		trim.material_override = Toon.mat(LAVA, false, 1.5)
	# Dramatic Volcanic Cliff Summit: "THE HIGH GROUND"!!
	high_ground_pos = Vector3(92.0, 16.0, 0.0)
	Toon.solid(self, Toon.cyl_mesh(9.5, 13.5, 15.5, 10), BASALT, Vector3(92.0, 8.2, 0.0))
	var hg_ring := Toon.add_mesh(self, Toon.torus_mesh(5.8, 6.4), GOLD, high_ground_pos + Vector3(0, 0.2, 0), Vector3.ZERO, false)
	hg_ring.material_override = Toon.mat(GOLD, false, 2.0)
	Toon.sign_label(self, "THE HIGH GROUND", high_ground_pos + Vector3(0, 5.5, 0), 54, GOLD)
	PropsScript.chest(self, high_ground_pos + Vector3(2.8, 0.0, 0.0), "galaxy_high_ground_chest", {"glass": 75}, -90)


func _make_parked_xwing() -> Node3D:
	var n := Node3D.new()
	Toon.box(n, Vector3(1.1, 0.85, 4.0), CREAM, Vector3(0, 0.9, 0))
	Toon.cyl(n, 0.14, 0.55, 2.0, CREAM, Vector3(0, 0.88, 2.9), Vector3(90, 0, 0), true, 8)
	Toon.box(n, Vector3(0.75, 0.52, 1.25), CYAN, Vector3(0, 1.45, 0.35), Vector3(-12, 0, 0), false)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var ang: float = float(sy) * float(sx) * 16.0
			Toon.box(n, Vector3(2.8, 0.14, 1.05), CREAM, Vector3(sx * 1.8, 0.95 + sy * 0.32, -0.6), Vector3(0, 0, ang))
			Toon.cyl(n, 0.07, 0.07, 1.7, CRIMSON, Vector3(sx * 3.2, 0.95 + sy * 0.58, 0.2), Vector3(90, 0, 0), false, 6)
	return n


# =================================================================== hilarious Cantina & biome dialogues

func _talk_wuher() -> void:
	Game.hp = Game.max_gems * 4
	Game.stats_changed.emit()
	Fx.sparks(to_global(Vector3(0, 2.6, -2.5)), CYAN, 12)
	await Game.say([
		["Wuher-Bot", "Hey! We don't serve their kind in— wait, you're with that adorable beagle pilot from Goober Lagoon!"],
		["Wuher-Bot", "Pouring you a frosty glass of Blue Milk on the house! Full Health Gems restored!"],
	])


func _talk_ham() -> void:
	await Game.say([
		["Ham Solo", "Look, before Greed-O tells you anything, I DEFINITELY pressed Interact first. See that scorch mark on the wall? Pure reflexes."],
		["Ham Solo", "Nice tiny X-Wing out on the pad, kid. She may not look like much, but she's got it where it counts!"],
	])


func _talk_chewie() -> void:
	await Game.say([
		["Chew-Barker", "RAAAWWRRRGHH!! *enthusiastic furry bear-hug*"],
		["Chew-Barker", "(He says he wants to arm-wrestle Captain Barnaby for the co-pilot seat.)"],
	])


func _talk_greedo() -> void:
	await Game.say([
		["Greed-O", "MACLUNKEY!! Going somewhere, sailor?"],
		["Greed-O", "Tell Ham Solo I'm STILL waiting on those 12 Rubies he owes me for bowling over my speeder!"],
	])


func _talk_pikcard() -> void:
	await Game.say([
		["Capt. Jean-Luc Pik-Card", "Tea. Earl Grey. Hot. ...Number One, are you quite certain this is Ten Forward? The jazz band seems unusually... amphibious."],
		["Capt. Jean-Luc Pik-Card", "No matter! A starship captain is always welcome at our booth. Make it Goober. Engage!"],
	])


func _talk_spork() -> void:
	await Game.say([
		["Cmdr. Spork", "*Raises one eyebrow.* Fascinating. You sailed here from a water planet in a miniature atmospheric biplane—no, an X-shaped spaceframe."],
		["Cmdr. Spork", "Highly illogical... yet remarkably entertaining. Live long and collect Rubies."],
	])


func _talk_yogurts() -> void:
	await Game.say([
		["Master Yogurts", "Hmm! Visit all five stitched biomes of Tatoo-Hoth-Endor Prime, you should!"],
		["Master Yogurts", "In the northern swamp, my tiny ship sits. In the west, a giant snow-camel walks. In the east, THE HIGH GROUND waits! Claim it, you must!"],
	])


func _talk_vader() -> void:
	await Game.say([
		["Daft Vader", "*KHHH-PAAAH...* I find your lack of Rubies disturbing. *sips tiny pink umbrella smoothie*"],
		["Daft Vader", "Do NOT climb the volcanic lava ridge east of here to claim THE HIGH GROUND. I hate sand, I hate lava, and I ESPECIALLY hate high ground!"],
	])


func _talk_3po() -> void:
	await Game.say([
		["C-3P-Oh-No", "Oh dear! Sir—er, Madam! The odds of successfully navigating the Goober Solar System without hitting a flying whale are approximately 3,720 to 1!"],
		["R2-Goober", "*BEEP-BOOP-WHEEEEOOO!!* (He says 'Never tell me the odds!')"],
	])


func _talk_ewok() -> void:
	if not Game.flag("ewok_yubnub_gift"):
		Game.set_flag("ewok_yubnub_gift")
		Game.glass += 45
		Game.stats_changed.emit()
		Music.stinger("small")
		await Game.say([
			["Chief Wicket-Bob", "YUB-NUB!! *bangs excitedly on empty stormtrooper helmets like bongos!*"],
			["Chief Wicket-Bob", "You are honorary Golden Tree-Captain! Take 45 shiny {cur}! YUB-NUB!!"],
		])
		Game.request_save()
	else:
		await Game.say([["Chief Wicket-Bob", "YUB-NUB!! Climb our redwood bridges anytime, Golden Tree-Captain!"]])


# =================================================================== Cantina Swing Jazz Music

func _register_cantina_music() -> void:
	# Original jaunty space-cantina swing jazz! (138 BPM, walking bass, brass stabs, accordion/flute swing!)
	if Music and Music.has_method("register_theme"):
		Music.register_theme("space_cantina", {
			"bpm": 138,
			"bpb": 4,
			"echo": 0.16,
			"chords": "Dm Dm Dm A7 | Gm Gm Dm A7 | Dm F Bb A7 | Dm A7 Dm Dm",
			"parts": [
				{"inst": "accordion", "vol": 0.48, "pan": -0.25, "notes": "A4:0.5 D5:0.5 F5:0.5 A5:0.5 G5:0.5 F5:0.5 E5:0.5 D5:0.5 | A4:0.5 D5:0.5 F5:0.5 A5:1.0 F5:0.5 E5:0.5 D5:0.5 | F5:0.5 E5:0.5 D5:0.5 C#5:0.5 D5:0.5 F5:0.5 A5:1.0 | G5:0.5 E5:0.5 C#5:0.5 A4:0.5 E5:1.0 A5:1.0 | G5:0.5 Bb5:0.5 D6:0.5 Bb5:0.5 A5:0.5 G5:0.5 F5:0.5 D5:0.5 | G5:0.5 Bb5:0.5 D6:1.0 C6:0.5 Bb5:0.5 A5:1.0 | A5:0.5 F5:0.5 D5:0.5 A4:0.5 D5:0.5 F5:0.5 A5:1.0 | G5:0.5 E5:0.5 C#5:0.5 E5:0.5 A5:1.5 -:0.5 | D5:0.5 F5:0.5 A5:0.5 D6:0.5 C6:0.5 A5:0.5 F5:0.5 D5:0.5 | C5:0.5 F5:0.5 A5:0.5 C6:0.5 A5:0.5 F5:0.5 C5:1.0 | Bb4:0.5 D5:0.5 F5:0.5 Bb5:0.5 A5:0.5 G5:0.5 F5:0.5 D5:0.5 | E5:0.5 G5:0.5 A5:0.5 C#6:0.5 A5:1.0 G5:1.0 | F5:0.5 D5:0.5 A4:0.5 D5:0.5 F5:0.5 A5:0.5 D6:1.0 | C#6:0.5 A5:0.5 G5:0.5 E5:0.5 A5:1.0 G5:1.0 | F5:0.5 D5:0.5 E5:0.5 C#5:0.5 D5:2.0 | D5:1.0 A4:1.0 D5:1.0 -:1.0"},
				{"inst": "flute", "vol": 0.34, "pan": 0.32, "notes": "-:32 D6:0.5 C6:0.5 A5:0.5 F5:0.5 A5:1.0 F5:1.0 | C6:0.5 A5:0.5 F5:0.5 C5:0.5 F5:1.0 A5:1.0 | Bb5:0.5 G5:0.5 F5:0.5 D5:0.5 F5:1.0 Bb5:1.0 | A5:0.5 G5:0.5 E5:0.5 C#5:0.5 A5:2.0 | D6:1.0 A5:1.0 F5:1.0 D5:1.0 | E5:1.0 G5:1.0 C#6:1.0 A5:1.0 | D6:1.5 A5:0.5 F5:2.0 | D6:1.0 -:3.0"},
				{"inst": "brass", "vol": 0.28, "pan": 0.40, "seq": "-:1 c:0.5 -:1.5 c:0.5 -:0.5", "low": 53},
				{"inst": "bass", "vol": 0.50, "seq": "0:1 1:1 2:1 1:1", "low": 38},
				{"kit": "k...s...k..ks...", "step": 0.25, "vol": 0.34},
				{"kit": "h.h.hh.hh.h.hh.h", "step": 0.25, "vol": 0.20, "pan": -0.35},
				{"kit": "..w...w...w..w..", "step": 0.25, "vol": 0.24, "pan": 0.38},
			],
		})


# =================================================================== enter / exit / process

func land_player(p: CharacterBody3D) -> void:
	on_planet = true
	p.vehicle_ref = null
	p.state = "normal"
	p.velocity = Vector3.ZERO
	p.global_transform.basis = Basis.IDENTITY
	p.global_position = to_global(Vector3(0.0, 2.2, 42.0))
	p.last_safe = p.global_position
	Story.start_quest("galaxy_planet")
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h is Node3D:
			(h as Node3D).global_position = to_global(Vector3(randf_range(-3.0, 3.0), 2.2, 42.0))
	if Music and Music.is_ready("space_cantina"):
		Music.force_track = "space_cantina"
	Game.hud.toast("Landed at Mos Goober Spaceport! Explore the Cantina & all 5 Star Wars zones!", 3.8)


func _depart_planet() -> void:
	on_planet = false
	if Music and Music.force_track == "space_cantina":
		Music.force_track = ""
	if xwing_mgr and xwing_mgr.has_method("launch_from_planet"):
		xwing_mgr.call("launch_from_planet", to_global(Vector3(0.0, 22.0, 52.0)))


func _process(delta: float) -> void:
	t += delta
	if not on_planet:
		return
	# Modal Bith-Goober Band grooving enthusiastically!
	for bm in band_members:
		var bn: Node3D = bm[0]
		var ph: float = float(bm[1])
		bn.rotation.z = sin(t * 7.2 + ph) * 0.16
		bn.position.y = 1.0 + absf(sin(t * 7.2 + ph)) * 0.18
	# Giant Hoth AT-AT Walker striding dramatically!
	for lg in atat_legs:
		(lg[0] as Node3D).rotation.x = sin(t * 1.4 + float(lg[1])) * 0.28
	# Sarlacc Pit tentacles waving & comical burp-launch if Wren steps in!
	for tn in sarlacc_tents:
		(tn[0] as Node3D).rotation.z = -0.4 + sin(t * 3.4 + float(tn[1])) * 0.35
	burp_cd = maxf(0.0, burp_cd - delta)
	var p = Game.player
	if p != null and is_instance_valid(p) and p.get("vehicle_ref") == null:
		var lp := to_local((p as Node3D).global_position)
		# Keep Wren from tumbling off the planet rim into the void!
		var horiz := Vector2(lp.x, lp.z)
		if horiz.length() > PLANET_R - 4.0:
			horiz = horiz.normalized() * (PLANET_R - 4.5)
			(p as Node3D).global_position = to_global(Vector3(horiz.x, maxf(lp.y, 2.0), horiz.y))
		# Burping Sarlacc comedy!
		if burp_cd <= 0.0 and lp.distance_to(sarlacc_pos) < 4.5:
			burp_cd = 2.0
			p.velocity = Vector3(-10.0, 22.0, -8.0)
			Fx.dust(to_global(sarlacc_pos + Vector3(0, 1.5, 0)), 14, SAND, 0.9)
			Game.hud.toast("BUUUURP!! The Sarlacc spat you right back out!", 2.5)
		# Mustafar Lava bounce cushion (never kills/softlocks — comical hop up!)
		if lp.y < 1.95 and Vector2(lp.x - 64.0, lp.z).length() < 31.0:
			p.velocity.y = 18.0
			Fx.sparks((p as Node3D).global_position, LAVA, 10)
			Game.hud.toast("HOT!! HOT!! HOT!! Hop onto the catwalks!", 1.8)
		# Claiming "THE HIGH GROUND" summit!
		if not high_ground_claimed and lp.distance_to(high_ground_pos) < 6.8:
			high_ground_claimed = true
			Story.start_quest("galaxy_planet")
			Story.finish_quest("galaxy_planet")
			Music.stinger("victory")
			Fx.sparks(to_global(high_ground_pos + Vector3(0, 2.5, 0)), GOLD, 24)
			Game.hud.toast("IT'S OVER!! YOU HAVE THE HIGH GROUND!! (Open the High Ground Chest!)", 4.6)
			Game.request_save()


class GalaxyInteract extends Node3D:
	var prompt_text := "Talk"
	var interact_radius := 4.4
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Talk")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()
