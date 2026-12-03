extends Node3D
## Puddlewick Zoo & Aquarium (placeholder name, see WRITING_NEEDED.md), cell
## 1,1 (Cactus Key moved to share 2,1 with Whale Bones). A seaside marine zoo:
##   Stingray Touch Pool (zoo_rays.gd): pet the rays; Keeper Marnie's Ray
##     Wrangle mini-game (herd five rays into the pen in 75 s, {cur} reward).
##   Tidepools (east shore): wade in. Anemones close when poked, starfish
##     cartwheel, the urchin is offended, two hermit crabs swap shells.
##   Odd exhibits: the Otter Tower (otters stacked on a penguin), the Crab
##     Conga, the Juggling Seal (the pufferfish puffs), the Octopus of Many
##     Talents (eight arms, eight hobbies), the Walrus Pile (one is awake and
##     judging you), the Seahorse Carousel, the Very Small Exhibit (magnifier).
##   Puddlewick Aquarium (aquarium_hall.gd): reef boids, kelp forest, the
##     walk-under tunnel with Big Gulliver the whale shark, the Jelly Room.
##   Zoo Passport: every exhibit stamps it on first use (flags zoo_st_<id>);
##     a full passport -> Tour Guide Tilly gives the Gem Shard "zoo".
## Everything is open from the start: no tools needed anywhere.
## Perf: static decor is baked (GfxMesh) under `deco`; fish/jellies are
## MultiMeshes; no lights; animation only within ANIM_DIST of the camera.

const Toon = preload("res://scripts/toon.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame results card
const Story = preload("res://scripts/story.gd")
const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const ZM = preload("res://scripts/zoo_models.gd")
const Spot = preload("res://scripts/zoo_spot.gd")
const RayPool = preload("res://scripts/zoo_rays.gd")
const Aquarium = preload("res://scripts/aquarium_hall.gd")
const PropsScript = preload("res://scripts/props.gd")

const ISLAND_NAME := "Puddlewick Zoo"
const G := 2.0
const R := 68.0
const Songs = preload("res://scripts/content_songs.gd")
const SAND := Color("f4e2b0")
const GRASS := Color("7cc85a")
const PATH := Color("efe0c0")
const ANIM_DIST := 150.0

const GATE := Vector3(0, 0, 46)
const POOL_C := Vector3(-30, 0, 6)
const CAROUSEL := Vector3(0, 0, 14)
const OTTERS := Vector3(-14, 0, 30)
const CONGA := Vector3(17, 0, 30)
const SEAL := Vector3(24, 0, 8)
const OCTO := Vector3(-30, 0, -16)
const WALRUS := Vector3(27, 0, -16)
const TINY := Vector3(8, 0, 30)
const AQUA := Vector3(0, 0, -12)
const SHOP := Vector3(-18, 0, 44)
## Tidepools: [centre, radius]
const TIDE := [[Vector3(42, 0, 30), 3.6], [Vector3(50, 0, 16), 3.0], [Vector3(46, 0, 2), 4.0], [Vector3(54, 0, -10), 2.8]]

const STAMPS := [
	["rays", "Stingray Touch Pool"], ["tidepools", "The Tidepools"], ["otters", "The Otter Tower"],
	["conga", "The Crab Conga"], ["seal", "The Juggling Seal"], ["octopus", "The Octopus of Many Talents"],
	["walrus", "The Walrus Pile"], ["carousel", "The Seahorse Carousel"], ["tiny", "The Very Small Exhibit"],
	["reef", "Sunlit Reef (Aquarium)"], ["kelp", "Kelp Forest (Aquarium)"], ["tunnel", "The Big Blue Tunnel (Aquarium)"],
	["jellies", "The Jelly Room (Aquarium)"],
]
const WRANGLE_FIRST := 60
const WRANGLE_AGAIN := 15

var world
var deco: Node3D
var _lawn
var rays
var aquarium
var npcs: Array = []
var tilly
var marnie
var gordo
var spots := {}               # exhibit id -> first Spot for it
var t := 0.0
# --- exhibit state
var otter_stack: Array = []   # [penguin, otter1, otter2, otter3]
var otter_wobble := 0.0
var crabs: Array = []
var conga_t := 0.0
var conga_boost := 0.0
var seal: Node3D
var puffer: Node3D
var puff := 0.0
var octo: Node3D
var octo_busy := 0.0
var walruses: Array = []
var judge: Node3D
var judge_line := 0
var zzz: Array = []
var carousel: Node3D
var horses: Array = []
var carousel_spin := 0.0
var carousel_boost := 0.0
var shrimp_big: Node3D
var shrimp_small: Node3D
var peek := 0.0
var anemones: Array = []      # [node, closed timer]
var stars: Array = []         # [node, spin timer]
var urchin: Node3D
var urchin_t := 0.0
var hermits: Array = []       # [crab node, shell node]
var swap_t := 0.0
var swapped := false
var pool_fish: MultiMesh
var pool_fish_n := 0
var hearts_pool: Array = []   # [MeshInstance3D, life]
var anim_frames := 0
var path_segs: Array = []     # [a, b, half width] (lawn tufts are cleared off them)


func build(w) -> void:
	for st in build_steps(w):
		(st as Callable).call()


## Boot time: build() in pieces, in order (a staged boot runs one per frame).
func build_steps(w) -> Array:
	return [_b_grounds.bind(w), _b_pools, _b_exhibits, _b_aquarium, _b_tail]


func _b_grounds(w) -> void:
	set_process(false)   # until every piece exists
	world = w
	name = "PuddlewickZoo"
	deco = Node3D.new()
	deco.name = "Static"
	add_child(deco)
	Toon.land(self, R + 8.0, R, -5.0, 1.0, SAND)
	_lawn = Toon.land(self, R - 4.0, R - 8.0, 1.0, G, GRASS)
	_paths()
	_gate()
	_dock()
	_scenery()


func _b_pools() -> void:
	rays = RayPool.new()
	rays.position = POOL_C + Vector3(0, G, 0)
	add_child(rays)
	rays.build(self)
	_tidepools()


func _b_exhibits() -> void:
	_otter_tower()
	_crab_conga()
	_seal()
	_octopus()
	_walrus_pile()
	_carousel()
	_tiny_exhibit()
	_gift_shop()


func _b_aquarium() -> void:
	aquarium = Aquarium.new()
	aquarium.position = AQUA + Vector3(0, G, 0)
	add_child(aquarium)
	aquarium.build(self)


func _b_tail() -> void:
	_folk()
	_hearts_init()
	Toon.sign_label(self, "PUDDLEWICK ZOO", Vector3(0, G + 6.6, GATE.z + 0.6), 130, Color("ffe14a"))
	_clear_scatter(_lawn)
	GM.bake(deco)
	Music.register_theme("zoo", Songs.zoo(), "zoo", R + 12.0, false)
	var snore := Node3D.new()   # the walrus pile snores (ambience_world EMIT_GROUPS)
	snore.position = WALRUS + Vector3(0, G + 0.8, 0)
	snore.add_to_group("audio_walrus")
	add_child(snore)
	set_process(true)


# ------------------------------------------------------------------ helpers

func _spot(id: String, prompt: String, pos: Vector3, cb: Callable, radius: float = 2.6):
	var s = Spot.new()
	s.prompt_text = prompt
	s.exhibit = id
	s.on_use = cb
	s.interact_radius = radius
	s.position = pos
	add_child(s)
	if not spots.has(id):
		spots[id] = s
	return s


func _plaque(pos: Vector3, title: String, rot_y: float = 0.0) -> void:
	Toon.box(deco, Vector3(0.12, 1.0, 0.12), Color("6b4423"), pos + Vector3(0, G + 0.5, 0))
	Toon.box(deco, Vector3(1.5, 0.6, 0.1), Color("2f6fb0"), pos + Vector3(0, G + 1.2, 0), Vector3(0, rot_y, 0))
	var l := Toon.sign_label(self, title, pos + Vector3(0, G + 1.9, 0), 40, Color("ffffff"))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_modulate = Color("1d3a6a")


func _animal(kind: String, col: Color, s: float, pos: Vector3, rot_y: float = 0.0, extras: Dictionary = {}) -> Node3D:
	var a := CM.animal(kind, col, s, Color(0, 0, 0, 0), extras)
	a.position = pos
	a.rotation.y = rot_y
	add_child(a)
	return a


func _path_strip(a: Vector3, b: Vector3, w: float) -> void:
	var d := b - a
	var l := Vector2(d.x, d.z).length()
	path_segs.append([Vector2(a.x, a.z), Vector2(b.x, b.z), w * 0.5 + 0.4])
	var mi := Toon.box(self, Vector3(w, 0.06, l), PATH, (a + b) * 0.5 + Vector3(0, G + 0.03, 0), Vector3.ZERO, false)
	mi.rotation.y = atan2(d.x, d.z)


# ------------------------------------------------------------------ layout

func _paths() -> void:
	# a sandy loop path joining every exhibit, plus the gate avenue
	var loop := [GATE + Vector3(0, 0, -2), CAROUSEL + Vector3(0, 0, 9), Vector3(-16, 0, 20), Vector3(-18, 0, 4), Vector3(-16, 0, -8), AQUA + Vector3(0, 0, 3), Vector3(16, 0, -8), Vector3(14, 0, 6), Vector3(16, 0, 20), CAROUSEL + Vector3(0, 0, 9)]
	for i in loop.size() - 1:
		_path_strip(loop[i], loop[i + 1], 3.2)
	_path_strip(Vector3(14, 0, 6), Vector3(38, 0, 12), 2.4)   # to the tidepools
	_path_strip(Vector3(-16, 0, -8), OCTO + Vector3(4, 0, 2), 2.4)
	_path_strip(Vector3(16, 0, -8), WALRUS + Vector3(-4, 0, 2), 2.4)
	_path_strip(GATE + Vector3(0, 0, -2), GATE + Vector3(0, 0, 18), 3.6)
	Toon.land(self, 3.6, 3.4, G - 0.2, G + 0.05, PATH, CAROUSEL.x, CAROUSEL.z, 24)


func _gate() -> void:
	var p := GATE + Vector3(0, G, 0)
	for sx in [-1.0, 1.0]:
		Toon.solid_box(deco, Vector3(1.0, 5.4, 1.0), Color("2f6fb0"), p + Vector3(sx * 3.4, 2.7, 0))
		Toon.ball(deco, 0.8, Color("ffd23f"), p + Vector3(sx * 3.4, 5.8, 0))
		# a fence running off each side of the gate
		for k in 6:
			Toon.box(deco, Vector3(2.2, 0.15, 0.15), Color("fbf6ea"), p + Vector3(sx * (5.2 + k * 2.3), 0.9, 0))
			Toon.box(deco, Vector3(0.18, 1.2, 0.18), Color("fbf6ea"), p + Vector3(sx * (4.1 + k * 2.3), 0.6, 0))
	Toon.box(deco, Vector3(8.0, 1.2, 0.6), Color("ff9ec4"), p + Vector3(0, 5.2, 0))
	# a wave-shaped crest of three fish over the arch
	for k in 3:
		var f := ZM.puffer([Color("ffd23f"), Color("7fd0ff"), Color("ff9ec4")][k], 2.4)
		f.position = p + Vector3(-2.4 + k * 2.4, 6.6 + (0.4 if k == 1 else 0.0), 0.2)
		add_child(f)
	PropsScript.signpost(self, p + Vector3(4.6, 0, 3.0), "Zoo Map", [
		"PUDDLEWICK ZOO & AQUARIUM. Admission: free! (Donations of fish welcome.)",
		"WEST: Stingray Touch Pool, the Otter Tower, the Octopus. EAST: the Tidepools, the Juggling Seal, the Walrus Pile, the Crab Conga.",
		"NORTH: the Aquarium. MIDDLE: the Seahorse Carousel. Collect a stamp at every exhibit for your Zoo Passport!",
	], 0)


func _dock() -> void:
	Toon.solid_box(deco, Vector3(5, 0.4, 16), Color("a8743f"), Vector3(0, 0.8, R + 4.0))
	for sx in [-1.0, 1.0]:
		Toon.box(deco, Vector3(0.3, 1.4, 0.3), Color("6b4423"), Vector3(sx * 2.4, 0.4, R + 11.0))
	Toon.ramp(deco, Vector3(0, 1.0, R - 3.0), Vector3(0, G, R - 9.0), 4.0, Color("a8743f"))


func _scenery() -> void:
	seed(4242)
	for k in 14:
		var a := k * TAU / 14.0 + 0.2
		var p := Vector3(cos(a), 0, sin(a)) * (R - 12.0)
		if p.z > 40.0 and absf(p.x) < 14.0:
			continue   # keep the gate + dock clear
		if p.x > 34.0 and p.z > -16.0 and p.z < 36.0:
			continue   # tidepool shore
		Toon.palm(deco, p + Vector3(0, G, 0), randf_range(5.0, 7.0))
	for k in 18:
		var a := randf() * TAU
		Toon.rock(deco, Vector3(cos(a) * (R + 1.0), 0.6, sin(a) * (R + 1.0)), randf_range(1.0, 2.2), Color("9a96a8"))
	# flower beds + benches + lamp posts with glowing globes
	var glow := Toon.mat(Color("fff2a8"), false, 1.0)
	for p in [Vector3(-8, 0, 36), Vector3(8, 0, 38), Vector3(-6, 0, -1), Vector3(6, 0, -1), Vector3(-20, 0, 26), Vector3(20, 0, 18)]:
		Toon.land(deco, 1.6, 1.4, G - 0.1, G + 0.3, Color("8a5a3a"), p.x, p.z, 14)
		for j in 6:
			Toon.ball(deco, 0.22, [Color("ff7a8a"), Color("ffd23f"), Color("b45cff")][j % 3], p + Vector3(cos(j) * 0.8, G + 0.45, sin(j) * 0.8))
	for p in [Vector3(-5, 0, 24), Vector3(5, 0, 24), Vector3(-12, 0, -4), Vector3(12, 0, -4)]:
		Toon.solid_box(deco, Vector3(2.0, 0.4, 0.6), Color("a8743f"), p + Vector3(0, G + 0.35, 0))
	for p in [Vector3(-3, 0, 40), Vector3(3, 0, 40), Vector3(-14, 0, 12), Vector3(14, 0, 12), Vector3(0, 0, -3)]:
		Toon.cyl(deco, 0.08, 0.1, 3.2, Color("2f3550"), p + Vector3(0, G + 1.6, 0))
		var gl := Toon.ball(self, 0.32, Color("fff2a8"), p + Vector3(0, G + 3.35, 0), Vector3.ONE, false)
		gl.material_override = glow
	randomize()


# ------------------------------------------------------------------ tidepools

func _tidepools() -> void:
	var water_m := Toon.mat(Color("6fd6e6"), false, 0.2).duplicate() as StandardMaterial3D
	water_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_m.albedo_color.a = 0.42
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.04
	disc.radial_segments = 24
	pool_fish_n = TIDE.size() * 4
	pool_fish = _mm(ZM.fish_mesh(), pool_fish_n)
	var cols := [Color("ffd23f"), Color("ff7a8a"), Color("7fd0ff"), Color("b8f07a")]
	for i in pool_fish_n:
		pool_fish.set_instance_color(i, cols[i % cols.size()])
	for pi in TIDE.size():
		var c: Vector3 = TIDE[pi][0]
		var r: float = TIDE[pi][1]
		var base := c + Vector3(0, G, 0)
		# rocky rim with a wide gap facing the island centre (wade in there)
		var inward := atan2(-c.z, -c.x)
		var n := int(r * 3.2)
		for k in n:
			var a := k * TAU / n
			if absf(angle_difference(a, inward)) < 0.6:
				continue
			Toon.rock(deco, base + Vector3(cos(a) * (r + 0.3), 0.15, sin(a) * (r + 0.3)), 0.55 + fmod(k * 0.37, 1.0) * 0.35, Color("8d8a99"), 0.6)
		var fl := MeshInstance3D.new()
		fl.mesh = disc
		fl.scale = Vector3(r, 1, r)
		fl.position = base + Vector3(0, 0.03, 0)
		fl.material_override = Toon.mat(Color("c9b48a"), false)
		add_child(fl)
		var wm := MeshInstance3D.new()
		wm.mesh = disc
		wm.scale = Vector3(r, 1, r)
		wm.position = base + Vector3(0, 0.32, 0)
		wm.material_override = water_m
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if pi == 0:
			wm.add_to_group("audio_pool")
		add_child(wm)
		# pebbles + weed
		for k in 6:
			var a := k * 1.9 + pi
			Toon.ball(deco, 0.12, [Color("e8d8b8"), Color("7aa04a"), Color("f2a3a3")][k % 3], base + Vector3(cos(a) * r * 0.6, 0.07, sin(a) * r * 0.6), Vector3(1, 0.5, 1), false)
		# residents
		var acol := [Color("ff6fa8"), Color("ffa04a"), Color("b45cff"), Color("5ae0b0")]
		for k in 2:
			var a := pi * 1.3 + k * 2.6
			var an := ZM.anemone(acol[(pi + k) % 4], 1.8)
			an.position = base + Vector3(cos(a) * r * 0.5, 0.0, sin(a) * r * 0.5)
			an.rotation.y = inward + PI * 0.5 + randf_range(-0.5, 0.5)
			add_child(an)
			anemones.append([an, 0.0])
			_spot("tidepools", "Poke the anemone", an.position + Vector3(0, 0.3, 0), _poke_anemone.bind(anemones.size() - 1), 1.6)
			var sa := a + 1.4
			var st := ZM.starfish([Color("ff8a5a"), Color("ffd23f"), Color("ff5d8f"), Color("b45cff")][(pi + k * 2) % 4], 2.0)
			st.position = base + Vector3(cos(sa) * r * 0.62, 0.04, sin(sa) * r * 0.62)
			st.rotation.y = randf() * TAU
			add_child(st)
			stars.append([st, 0.0])
			_spot("tidepools", "Say hi to the starfish", st.position + Vector3(0, 0.3, 0), _poke_star.bind(stars.size() - 1), 1.5)
		if pi == 1:
			urchin = ZM.urchin(Color("6a3a9a"), 2.0)
			urchin.position = base + Vector3(0, 0.02, -r * 0.2)
			urchin.rotation.y = inward
			add_child(urchin)
			_spot("tidepools", "Poke the urchin (gently)", urchin.position + Vector3(0, 0.3, 0), _poke_urchin, 1.6)
		if pi == 2:
			for k in 2:
				var hc := ZM.hermit(Color("ff8a5a") if k == 0 else Color("f2c58a"), 2.0)
				hc.position = base + Vector3(-0.9 + k * 1.8, 0.0, 0.6)
				hc.rotation.y = inward + (0.6 if k == 0 else -0.6)
				add_child(hc)
				var sh := ZM.hermit_shell(Color("e8d8f8") if k == 0 else Color("ffd0a0"), 2.0, k == 1)
				sh.position = hc.position
				sh.rotation.y = hc.rotation.y
				add_child(sh)
				hermits.append([hc, sh])
			_spot("tidepools", "Swap shells with the crabs", base + Vector3(0, 0.3, 0.6), _swap_shells, 1.9)
	_plaque(Vector3(38, 0, 14), "TIDEPOOLS", 90.0)


## Toon.land scatters grass tufts + flowers over the whole lawn: squash the
## ones that would poke through paths, pools, the aquarium and exhibit pads.
func _clear_scatter(lawn: Node) -> void:
	var circles := [[CAROUSEL, 4.2], [CONGA, 4.8], [SEAL, 3.6], [OCTO, 3.8], [WALRUS, 5.8], [OTTERS, 3.0], [TINY, 1.8], [GATE, 2.0]]
	for tp in TIDE:
		circles.append([tp[0], float(tp[1]) + 1.2])
	for ch in lawn.get_children():
		if not (ch is MultiMeshInstance3D):
			continue
		var mm: MultiMesh = (ch as MultiMeshInstance3D).multimesh
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			var p := Vector2(xf.origin.x, xf.origin.z)
			if _blocked(p, circles):
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), xf.origin - Vector3(0, 1, 0)))


func _blocked(p: Vector2, circles: Array) -> bool:
	for c in circles:
		var cc: Vector3 = c[0]
		if p.distance_to(Vector2(cc.x, cc.z)) < float(c[1]):
			return true
	var pr := p - Vector2(POOL_C.x, POOL_C.z)
	if (pr.x * pr.x) / 144.0 + (pr.y * pr.y) / 81.0 < 1.0:
		return true
	if absf(p.x - AQUA.x) < 14.5 and p.y < AQUA.z + 1.5 and p.y > AQUA.z - 43.5:
		return true
	if absf(p.x - SHOP.x) < 4.2 and absf(p.y - SHOP.z) < 4.2:
		return true
	if absf(p.x) < 3.0 and p.y > R - 12.0:
		return true
	for sg in path_segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var ab := b - a
		var k := clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
		if p.distance_to(a + ab * k) < float(sg[2]):
			return true
	return false


func _mm(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = GM.vmat(false)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


# ------------------------------------------------------------------ exhibits

func _otter_tower() -> void:
	var p := OTTERS + Vector3(0, G, 0)
	Toon.land(deco, 2.6, 2.3, G - 0.2, G + 0.4, Color("eef6ff"), OTTERS.x, OTTERS.z, 18)
	var pg := CM.animal("penguin", Color("2b2f45"), 0.8, Color(0, 0, 0, 0))
	pg.position = p + Vector3(0, 0.4, 0)
	add_child(pg)
	otter_stack.append(pg)
	var prev: Node3D = pg
	var hy := 2.2
	for k in 3:
		var o := CM.animal("otter", [Color("9a6a43"), Color("7a5230"), Color("b07a4a")][k], 0.55, Color(0, 0, 0, 0), {"sunhat": Color("ff9ec4")} if k == 2 else {})
		o.position = Vector3(0, hy, 0)
		prev.add_child(o)
		otter_stack.append(o)
		prev = o
		hy = 1.5
	_plaque(OTTERS + Vector3(3.2, 0, 1.8), "THE OTTER TOWER", -20.0)
	_spot("otters", "Cheer for the Otter Tower", p + Vector3(0, 0.3, 2.4), _cheer_otters, 2.8)


func _crab_conga() -> void:
	Toon.land(deco, 4.4, 4.2, G - 0.2, G + 0.06, Color("f7e8c0"), CONGA.x, CONGA.z, 24)
	for k in 7:
		var ex := {"sunhat": Color("ffd23f")} if k == 0 else {}
		var c := _animal("crab", [Color("e8553a"), Color("ff7a5a")][k % 2], 0.42, CONGA + Vector3(0, G, 0), 0.0, ex)
		crabs.append(c)
	# a tiny bongo drum in the middle
	Toon.cyl(deco, 0.35, 0.3, 0.6, Color("c9a24a"), CONGA + Vector3(0, G + 0.3, 0))
	Toon.cyl(deco, 0.36, 0.36, 0.04, Color("fbf6ea"), CONGA + Vector3(0, G + 0.62, 0))
	_plaque(CONGA + Vector3(-4.6, 0, 2.6), "THE CRAB CONGA", 20.0)
	_spot("conga", "Play the bongo", CONGA + Vector3(0, G + 0.3, 0), _bongo, 2.4)


func _seal() -> void:
	var p := SEAL + Vector3(0, G, 0)
	Toon.land(deco, 3.2, 3.0, G - 0.2, G + 0.05, Color("6fd6e6"), SEAL.x, SEAL.z, 20)
	Toon.rock(deco, p + Vector3(0, 0.2, 0), 1.2, Color("9a96a8"), 0.55)
	seal = _animal("seal", Color("8d8a99"), 0.85, p + Vector3(0, 0.55, 0), -PI * 0.5)
	puffer = ZM.puffer(Color("ffd23f"), 1.5)
	add_child(puffer)
	_plaque(SEAL + Vector3(-3.4, 0, 2.4), "THE JUGGLING SEAL", 10.0)
	_spot("seal", "Applaud the seal", p + Vector3(-2.6, 0.3, 0), _clap_seal, 2.6)


func _octopus() -> void:
	var p := OCTO + Vector3(0, G, 0)
	Toon.land(deco, 3.4, 3.2, G - 0.2, G + 0.05, Color("6fc8e6"), OCTO.x, OCTO.z, 20)
	Toon.rock(deco, p + Vector3(0, 0.1, 0), 1.5, Color("8a7a9a"), 0.4)
	octo = ZM.octopus(Color("ff7a6a"), 1.5)
	octo.position = p + Vector3(0, 0.25, 0)
	octo.rotation.y = 0.6
	add_child(octo)
	_plaque(OCTO + Vector3(3.8, 0, 2.0), "THE OCTOPUS OF MANY TALENTS", -30.0)
	_spot("octopus", "Ask the octopus", p + Vector3(2.4, 0.3, 1.6), _ask_octo, 2.8)


func _walrus_pile() -> void:
	var p := WALRUS + Vector3(0, G, 0)
	Toon.land(deco, 5.4, 5.0, G - 0.2, G + 0.35, Color("9a96a8"), WALRUS.x, WALRUS.z, 20)
	var lay := [[Vector3(-2.0, 0.35, 0.3), 0.4], [Vector3(1.9, 0.35, -0.4), -0.5], [Vector3(0.0, 0.35, -2.3), 1.6], [Vector3(-0.4, 1.7, -0.6), 2.6]]
	for k in lay.size():
		var wz := ZM.walrus_lying([Color("a8743f"), Color("b8845a"), Color("98643a"), Color("c09060")][k], false, 1.15)
		wz.position = p + (lay[k][0] as Vector3)
		wz.rotation = Vector3(0, float(lay[k][1]), 0.12 * (1 if k % 2 == 0 else -1))
		add_child(wz)
		walruses.append(wz)
		var zl := Toon.sign_label(self, "z", wz.position + Vector3(0, 1.6, 0), 60, Color("dfe9ff"))
		zl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		zzz.append([zl, k * 1.3, wz.position + Vector3(0, 1.6, 0)])
	judge = ZM.walrus_lying(Color("8a5a3a"), true, 1.2)
	judge.position = p + Vector3(1.3, 1.8, 1.2)
	add_child(judge)
	walruses.append(judge)
	Sfx.register_voice("Sir Reginald (awake)", "walrus")
	_plaque(WALRUS + Vector3(-4.0, 0, 2.6), "THE WALRUS PILE", 20.0)
	_spot("walrus", "Tiptoe to the walruses", p + Vector3(-2.6, 0.3, 2.6), _judge_me, 3.0)


func _carousel() -> void:
	carousel = Node3D.new()
	carousel.name = "Carousel"
	carousel.position = CAROUSEL + Vector3(0, G + 0.05, 0)
	add_child(carousel)
	Toon.add_mesh(carousel, Toon.cyl_mesh(3.4, 3.5, 0.3, 24), Color("fbf6ea"), Vector3(0, 0.15, 0))
	Toon.add_mesh(carousel, Toon.cyl_mesh(0.22, 0.22, 4.4, 12), Color("ffd23f"), Vector3(0, 2.3, 0))
	Toon.add_mesh(carousel, Toon.cyl_mesh(0.2, 3.8, 1.2, 12), Color("ff9ec4"), Vector3(0, 4.9, 0))
	# static (non-spinning) collider for the canopy so the camera boom stops under it
	var canopy := StaticBody3D.new()
	canopy.position = carousel.position + Vector3(0, 4.9, 0)
	var ccs := CollisionShape3D.new()
	ccs.shape = Toon.cyl_mesh(0.2, 3.8, 1.2, 12).create_convex_shape(true, false)
	canopy.add_child(ccs)
	add_child(canopy)
	Toon.add_mesh(carousel, Toon.sphere_mesh(0.35), Color("ffd23f"), Vector3(0, 5.6, 0))
	for k in 12:
		var a := k * TAU / 12.0
		Toon.add_mesh(carousel, Toon.sphere_mesh(0.14), [Color("fbf6ea"), Color("7fd0ff")][k % 2], Vector3(cos(a) * 3.7, 4.3, sin(a) * 3.7))
	var cols := [Color("7fd0ff"), Color("ff9ec4"), Color("ffd23f"), Color("b8f07a"), Color("c9a8e8"), Color("ffa04a")]
	for k in 6:
		var a := k * TAU / 6.0
		var pole := Node3D.new()
		pole.position = Vector3(cos(a) * 2.5, 0, sin(a) * 2.5)
		carousel.add_child(pole)
		Toon.add_mesh(pole, Toon.cyl_mesh(0.05, 0.05, 4.3, 8), Color("c9a24a"), Vector3(0, 2.3, 0))
		var hs := ZM.seahorse(cols[k], 1.1)
		hs.rotation.y = -a   # facing along the ride direction
		pole.add_child(hs)
		horses.append([hs, k * 1.05])
	_plaque(CAROUSEL + Vector3(4.6, 0, 3.6), "THE SEAHORSE CAROUSEL", -30.0)
	_spot("carousel", "Give the carousel a spin", CAROUSEL + Vector3(0, G + 0.3, 4.4), _spin_carousel, 2.6)


func _tiny_exhibit() -> void:
	var p := TINY + Vector3(0, G, 0)
	Toon.solid_box(deco, Vector3(0.9, 1.0, 0.9), Color("fbf6ea"), p + Vector3(0, 0.5, 0))
	Toon.box(deco, Vector3(0.95, 0.08, 0.95), Color("c9a24a"), p + Vector3(0, 1.04, 0))
	var cube := MeshInstance3D.new()
	cube.mesh = Toon.box_mesh(Vector3(0.36, 0.3, 0.36))
	cube.material_override = Aquarium.glass_mat()
	cube.position = p + Vector3(0, 1.23, 0)
	add_child(cube)
	shrimp_small = ZM.shrimp(Color("ff8aa0"), 0.35)
	shrimp_small.position = p + Vector3(0, 1.1, 0)
	add_child(shrimp_small)
	# a big brass magnifying glass on a stand, between you and the shrimp
	var mg := p + Vector3(0, 1.35, 1.1)
	Toon.cyl(deco, 0.05, 0.07, 1.35, Color("c9a24a"), mg - Vector3(0, 0.68, 0))
	Toon.add_mesh(deco, Toon.torus_mesh(0.42, 0.52), Color("c9a24a"), mg + Vector3(0, 0.45, 0), Vector3(90, 0, 0))
	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.43
	lm.bottom_radius = 0.43
	lm.height = 0.03
	lens.mesh = lm
	lens.material_override = Aquarium.glass_mat()
	lens.position = mg + Vector3(0, 0.45, 0)
	lens.rotation_degrees = Vector3(90, 0, 0)
	add_child(lens)
	shrimp_big = ZM.shrimp(Color("ff8aa0"), 2.2)
	shrimp_big.position = mg + Vector3(0, 0.05, -0.15)
	shrimp_big.visible = false
	add_child(shrimp_big)
	_plaque(TINY + Vector3(-1.8, 0, 0.4), "THE VERY SMALL EXHIBIT", 0.0)
	_spot("tiny", "Peek through the magnifier", p + Vector3(0, 0.3, 1.8), _peek_tiny, 2.0)


func _gift_shop() -> void:
	var p := SHOP + Vector3(0, G, 0)
	Toon.solid_box(deco, Vector3(6.0, 3.0, 3.0), Color("ffe6f0"), p + Vector3(0, 1.5, -2.0))
	Toon.add_mesh(deco, Toon.prism_mesh(Vector3(6.8, 1.6, 4.8)), Color("ff7a9a"), p + Vector3(0, 3.8, -1.4))
	Toon.solid_box(deco, Vector3(4.0, 1.0, 0.8), Color("a8743f"), p + Vector3(0, 0.5, 1.6))
	# plush goods on the counter
	var gul := ZM.whale_shark(0.12)
	gul.position = p + Vector3(-1.2, 1.25, 1.6)
	gul.rotation.y = 0.5
	add_child(gul)
	var pr := ZM.stingray(Color("ff9ec4"), 0.5)
	pr.position = p + Vector3(0.2, 1.05, 1.6)
	add_child(pr)
	var pf := ZM.puffer(Color("7fd0ff"), 0.7)
	pf.position = p + Vector3(1.3, 1.2, 1.6)
	add_child(pf)
	var l := Toon.sign_label(self, "GIFT SHOP", p + Vector3(0, 3.6, 1.6), 60, Color("ffffff"))
	l.outline_modulate = Color("c2185b")


func _folk() -> void:
	tilly = world._npc(self, "Tour Guide Tilly", {"species": "bird", "shirt": Color("3f9fd9"), "pants": Color("fbf6ea"), "hat": "visor"}, GATE + Vector3(-3.0, G, -3.0), _talk_tilly)
	tilly.important = not Game.flag("sq_zoo_done")
	npcs.append(tilly)
	marnie = world._npc(self, "Keeper Marnie", {"species": "otter", "shirt": Color("8a9a5a"), "pants": Color("6b4e3d"), "hat": "straw"}, POOL_C + Vector3(4.0, G, 7.6), _talk_marnie)
	marnie.important = not Game.flag("zoo_wrangled")
	npcs.append(marnie)
	gordo = world._npc(self, "Gift Shop Gordo", {"species": "frog", "shirt": Color("ff9ec4"), "pants": Color("3f6fd9")}, SHOP + Vector3(0, G, 0.4), _talk_gordo)
	npcs.append(gordo)
	var guests := [
		["Pip-Squeak", {"species": "rabbit", "shirt": Color("ffd23f"), "body": "tiny"}, WALRUS + Vector3(-4.5, 0, 4.5), ["Is that walrus judging me? I think it's judging me. I'm going to stand up straighter.", "I waved at the walrus. It did NOT wave back. Rude. Brilliant."]],
		["Professor Kipper", {"species": "cat", "shirt": Color("7a5a3a"), "glasses": true}, TINY + Vector3(1.8, 0, 1.6), ["Thirty years I've studied the Very Small Exhibit. I've only just found the shrimp.", "Remarkable specimen. Look at him. LOOK at him. He's waving!"]],
		["Grandma Barnacle", {"skin": Color("e8b48a"), "hair": Color("eeeeee"), "hair_style": "bun", "shirt": Color("c9a8e8")}, CAROUSEL + Vector3(-5.0, 0, 3.0), ["I rode this carousel when I was your age. The seahorses were smaller then. So was I.", "Don't tell anyone, but the pink seahorse is the fastest."]],
		["Dad With A Map", {"skin": Color("d8a07a"), "shirt": Color("e0453a"), "hat": "fisher"}, Vector3(-10, 0, 2), ["We've been looking for the Very Small Exhibit for an hour. Have you seen it? It's very small.", "The map says we're HERE. The map is upside down. The map is a menu."]],
		["Sunny the Tourist", {"species": "frog", "shirt": Color("ffa04a"), "hat": "sunhat"}, Vector3(36, 0, 20), ["Wade in! The tidepools are warm. The anemones are shy. Poke gently!", "The hermit crabs keep swapping shells. I swapped hats with my husband. It is not the same."]],
		["Coach Gill", {"species": "otter", "shirt": Color("3f6fd9"), "hat": "visor"}, OTTERS + Vector3(-3.0, 0, 3.0), ["Five years of training, that tower. The penguin does all the work. The penguin gets NO credit.", "Hold... hold... HOLD! ...They always hold. I just like yelling."]],
	]
	for gst in guests:
		var lines: Array = gst[3]
		var who: String = gst[0]
		var n = world._npc(self, who, gst[1], (gst[2] as Vector3) + Vector3(0, G, 0), func(): Game.say([[who, str(lines.pick_random())]]))
		npcs.append(n)


# ------------------------------------------------------------------ passport

func stamps() -> int:
	var n := 0
	for s in STAMPS:
		if Game.flag("zoo_st_" + str(s[0])):
			n += 1
	return n


func stamp_title(id: String) -> String:
	for s in STAMPS:
		if s[0] == id:
			return str(s[1])
	return id


func missing() -> Array:
	var out: Array = []
	for s in STAMPS:
		if not Game.flag("zoo_st_" + str(s[0])):
			out.append(str(s[1]))
	return out


## Stamp the Zoo Passport for an exhibit (once each).
func stamp(id: String) -> void:
	var key := "zoo_st_" + id
	if Game.flag(key):
		return
	Game.set_flag(key)
	Story.start_quest("zoo")
	var n := stamps()
	Sfx.play("score_ding", 0.0, -3.0)
	if n >= STAMPS.size():
		Game.hud.toast("Zoo Passport FULL! (%d/%d) Show it to Tour Guide Tilly at the gate!" % [n, STAMPS.size()], 4.5)
		tilly.important = true
	else:
		Game.hud.toast("Zoo Passport stamp: %s!  (%d/%d)" % [stamp_title(id), n, STAMPS.size()], 3.0)
	Game.request_save()


# ------------------------------------------------------------------ talk

func _talk_tilly() -> void:
	var n := stamps()
	if Game.flag("sq_zoo_done"):
		await Game.say([["Tour Guide Tilly", "Our most decorated visitor! Every exhibit loves you. Even the walrus. ESPECIALLY the walrus. He won't admit it."]])
		return
	if n >= STAMPS.size():
		await Game.say([
			["Tour Guide Tilly", "A FULL passport?! Every stamp! Even the Very Small Exhibit! Nobody finds the Very Small Exhibit!"],
			["Tour Guide Tilly", "That makes you an Honorary Puddlewick Keeper. Here, this washed up in the Touch Pool. The rays wanted you to have it."],
		])
		Story.finish_quest("zoo")
		tilly.important = false
		await Story.give_shard("zoo")
		return
	Story.start_quest("zoo")
	if n == 0:
		await Game.say([
			["Tour Guide Tilly", "Welcome to Puddlewick Zoo! I'm Tilly, your tour guide. Here's your Zoo Passport!"],
			["Tour Guide Tilly", "Visit every exhibit, give it a poke, a wave or a cheer, and it stamps your passport. Thirteen stamps, and you get a prize!"],
			["Tour Guide Tilly", "The Aquarium is up north. The rays are west. Mind the walrus. He's... a critic."],
		])
	else:
		var left := missing()
		await Game.say([["Tour Guide Tilly", "%d of %d stamps! Still to visit: %s." % [n, STAMPS.size(), ", ".join(PackedStringArray(left))]]])


func _talk_marnie() -> void:
	if rays.game_on:
		await Game.say([["Keeper Marnie", "Shoo them in! Get BEHIND them! Rays swim away from you!"]])
		return
	var first := not Game.flag("zoo_wrangled")
	var intro := "Fancy a go at Ray Wrangling? Wade in and herd all five into the pen before the time's up. They swim AWAY from you, so get behind them!" if first else "Another Ray Wrangle? The rays are up for it. Zoomies is ALWAYS up for it."
	await Game.say([["Keeper Marnie", "Hello hello! I'm Marnie, I keep the rays. Pet them any time: they love a pat. Zoomies loves it the most. Zoomies loves everything."] if first else ["Keeper Marnie", "Back for more?"], ["Keeper Marnie", intro]])
	var c: int = await Game.ask("Keeper Marnie", "Ready to wrangle?", ["Let's wrangle!", "Maybe later"])
	if c == 0:
		rays.start_wrangle()


func on_wrangle_won(first: bool) -> void:
	CM.emote(marnie.model, "laugh")
	if first:
		Game.set_flag("zoo_wrangled")
		marnie.important = false
		await Game.say([["Keeper Marnie", "ALL FIVE! In the pen! Even Zoomies! You're a natural ray wrangler!"], ["Keeper Marnie", "Here's your wrangler's wage. Don't spend it all on fish."]])
		Game.add_glass(WRANGLE_FIRST)
		Game.hud.toast("+" + Game.cur(WRANGLE_FIRST), 2.5)
	else:
		await Game.say([["Keeper Marnie", "Wrangled again! Here's a little something."]])
		Game.add_glass(WRANGLE_AGAIN)
		Game.hud.toast("+" + Game.cur(WRANGLE_AGAIN), 2.5)
	if await MG.results("Ray Wrangle", {"score": "5 / 5 rays penned", "reward": "+" + Game.cur(WRANGLE_FIRST if first else WRANGLE_AGAIN), "won": true}):
		rays.start_wrangle()


func on_wrangle_lost(penned: int) -> void:
	await Game.say([["Keeper Marnie", "%d of 5! Time's up, but the rays had a lovely time. Talk to me to try again!" % penned]])
	if await MG.results("Ray Wrangle", {"score": "%d / 5 rays penned" % penned, "won": false}):
		rays.start_wrangle()


func _talk_gordo() -> void:
	var c: int = await Game.ask("Gift Shop Gordo", "Welcome to the gift shop! Everything's squishy. Plush Gulliver, 10 %s?" % Game.CURRENCY_NAME, ["Buy a plush", "Just looking"])
	if c != 0:
		await Game.say([["Gift Shop Gordo", "Take your time. The plush rays have been waiting years. They're very patient. They're plush."]])
		return
	if Game.glass < 10:
		await Game.say([["Gift Shop Gordo", "Ah. Not quite enough %s. The plush understands. The plush always understands." % Game.CURRENCY_NAME]])
		return
	Game.add_glass(-10)
	Game.flags["zoo_plush"] = int(Game.flags.get("zoo_plush", 0)) + 1
	await Game.say([["Gift Shop Gordo", "One Plush Gulliver! Squeeze him and he goes 'hmmm'. That's all he says. He's a whale shark."]])


# ------------------------------------------------------------------ reactions

func _cheer_otters() -> void:
	otter_wobble = 3.0
	for o in otter_stack:
		CM.emote(o, "surprise")
	Sfx.play_at("chirp", otter_stack[3].global_position)
	Game.hud.toast("The Otter Tower wobbles... wobbles... and HOLDS! The penguin looks exhausted but proud.", 3.0)
	stamp("otters")


func _bongo() -> void:
	conga_boost = 4.0
	Sfx.play_at("pok", global_position + CONGA, 0.2)
	Game.hud.toast("Bom-bom-bom! The Crab Conga speeds up and turns around. Click-clack-click-clack!", 3.0)
	stamp("conga")


func _clap_seal() -> void:
	puff = 2.6
	CM.emote(seal, "laugh")
	Sfx.play_at("pop", puffer.global_position, 0.1)
	Sfx.play_at("seal_honk", seal.global_position, 0.06, -3.0)
	Sfx.applause(seal.global_position, -10.0)
	Game.hud.toast("The crowd claps! The pufferfish gets so excited it PUFFS UP mid-air. The seal keeps juggling. Professional.", 3.2)
	stamp("seal")


const OCTO_LINES := [
	"Reading, painting, sipping tea, holding an umbrella, squeezing a duck, shaking a maraca, spotting ships AND knitting. All at once. It hasn't finished a single thing.",
	"The octopus waves at you with all eight arms. The tea goes everywhere. It doesn't mind. It's an octopus.",
	"It's knitting a scarf. For which arm? All of them. It's a very long scarf.",
]


func _ask_octo() -> void:
	octo_busy = 3.0
	CM.emote(octo, "laugh")
	Sfx.play_at("pok", octo.global_position, 0.3)
	Game.hud.toast(str(OCTO_LINES.pick_random()), 4.0)
	stamp("octopus")


const JUDGE_LINES := [
	"...Hrmph. Your boots are muddy.",
	"I've seen better waving. From a starfish.",
	"Six out of ten. Points off for the scarf.",
	"Shhh. They're sleeping. I am not sleeping. I am WATCHING.",
	"...Fine. You may visit. Quietly.",
]


func _judge_me() -> void:
	var line: String = JUDGE_LINES[judge_line % JUDGE_LINES.size()]
	judge_line += 1
	for k in walruses.size() - 1:
		CM.emote(walruses[k], "surprise")
	Sfx.play_at("snort", judge.global_position, 0.1)
	stamp("walrus")
	await Game.say([["Sir Reginald (awake)", line]])


func _spin_carousel() -> void:
	carousel_boost = 5.0
	Sfx.play_at("carousel_tune", carousel.global_position + Vector3(0, 2, 0), 0.0, -2.0)
	Game.hud.toast("Wheee! The seahorses bob up and down a bit too enthusiastically.", 3.0)
	stamp("carousel")


func _peek_tiny() -> void:
	peek = 3.5
	Game.hud.toast("Through the glass: a very small shrimp named Lorenzo. He's waving. He's been waving the whole time.", 4.0)
	stamp("tiny")


func _poke_anemone(i: int) -> void:
	anemones[i][1] = 2.6
	Sfx.play_at("splash_small", (anemones[i][0] as Node3D).global_position, 0.2, -6.0)
	Game.hud.toast("Fwoomp! The anemone closes up, shy. It'll peek out again in a moment.", 2.5)
	stamp("tidepools")


func _poke_star(i: int) -> void:
	stars[i][1] = 1.4
	CM.emote(stars[i][0], "laugh")
	Game.hud.toast("The starfish does a slow, proud cartwheel.", 2.2)
	stamp("tidepools")


func _poke_urchin() -> void:
	urchin_t = 1.6
	CM.emote(urchin, "surprise")
	Game.hud.toast("The urchin wiggles all its spines at you. It's offended, but in a cute way.", 2.5)
	stamp("tidepools")


func _swap_shells() -> void:
	if swap_t > 0.0:
		return
	swap_t = 1.6
	for h in hermits:
		CM.emote(h[0], "surprise")
	Sfx.play_at("pok", (hermits[0][0] as Node3D).global_position, 0.2)
	Game.hud.toast("The two hermit crabs pop out, swap shells, and pop back in. Both look delighted with the trade.", 3.0)
	stamp("tidepools")


# ------------------------------------------------------------------ hearts

func _hearts_init() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	for i in 12:
		var mi := MeshInstance3D.new()
		mi.mesh = ZM.heart_mesh()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		hearts_pool.append([mi, 0.0, Vector3.ZERO])


## Pop `n` little hearts at a global position (pooled).
func hearts(at: Vector3, n: int = 4) -> void:
	var made := 0
	for h in hearts_pool:
		if made >= n:
			break
		if float(h[1]) > 0.0:
			continue
		var mi: MeshInstance3D = h[0]
		h[1] = 1.2
		h[2] = to_local(at) + Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.3), randf_range(-0.4, 0.4))
		mi.position = h[2]
		mi.visible = true
		made += 1


# ------------------------------------------------------------------ runtime

func _process(delta: float) -> void:
	t += delta
	# hearts always finish (cheap)
	for h in hearts_pool:
		if float(h[1]) <= 0.0:
			continue
		h[1] = float(h[1]) - delta
		var mi: MeshInstance3D = h[0]
		var k: float = 1.0 - float(h[1]) / 1.2
		mi.position = (h[2] as Vector3) + Vector3(sin(k * 9.0) * 0.1, k * 1.4, 0)
		mi.scale = Vector3.ONE * (1.4 * sin(k * PI) + 0.2)
		var cam0 := get_viewport().get_camera_3d()
		if cam0:
			mi.look_at(cam0.global_position, Vector3.UP, true)
		if float(h[1]) <= 0.0:
			mi.visible = false
	_shop_bell()
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > ANIM_DIST + R:
		return
	animate(delta)


var _at_shop := false
## The gift shop's door bell jingles as Wren walks up to the counter.
func _shop_bell() -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl):
		return
	var sp := to_global(SHOP + Vector3(0, G, 2.6))
	var near: bool = pl.global_position.distance_to(sp) < 3.6
	if near and not _at_shop:
		Sfx.play_at("shop_bell", sp + Vector3(0, 2.4, -1.0), 0.03, -2.0)
	_at_shop = near


## One animation step for the outdoor exhibits (tests call it directly).
func animate(delta: float) -> void:
	anim_frames += 1
	var p = Game.player
	# Otter Tower: a nested wobble, much bigger after a cheer
	otter_wobble = maxf(0.0, otter_wobble - delta)
	var amp := 0.04 + otter_wobble * 0.06
	for k in otter_stack.size():
		var o: Node3D = otter_stack[k]
		o.rotation.z = sin(t * (2.1 + k * 0.4) + k) * amp * (0.4 if k == 0 else 1.0)
		o.rotation.x = cos(t * (1.7 + k * 0.3)) * amp * 0.6
	# Crab Conga: a wobbly loop, crabs scuttle sideways
	conga_boost = maxf(0.0, conga_boost - delta)
	conga_t += delta * (0.45 if conga_boost <= 0.0 else -1.3)
	for k in crabs.size():
		var c: Node3D = crabs[k]
		var a := conga_t - k * 0.42
		var rr := 3.0 + sin(a * 2.0) * 0.5
		c.position = CONGA + Vector3(cos(a) * rr, G + 0.06 + absf(sin(t * 9.0 + k)) * 0.08, sin(a) * rr)
		c.rotation.y = -a + (PI if conga_boost > 0.0 else 0.0)
		c.rotation.z = sin(t * 9.0 + k * 0.8) * 0.15
	# Juggling Seal: the puffer arcs nose-to-nose; it puffs when you clap
	puff = maxf(0.0, puff - delta)
	var jt := fmod(t * 0.9, 1.0)
	var hop := 4.0 * jt * (1.0 - jt)
	var nose := seal.global_position + seal.global_basis.z * 0.9 + Vector3(0, 2.2, 0)
	puffer.global_position = nose + Vector3(0, hop * 1.8 + 0.25, 0)
	puffer.rotation.x = t * 3.0
	var ps := 1.0 + (minf(1.0, puff * 2.0) * 1.3 if puff > 0.0 else 0.0)
	var _gn1 := puffer.get_node("Body") as Node3D
	_gn1.scale = puffer.get_node("Body").scale.lerp(Vector3.ONE * ps, 1.0 - exp(-10.0 * delta))
	var _gn2 := seal.get_node("Body") as Node3D
	_gn2.rotation.x = -0.25 + sin(jt * TAU) * 0.08
	# Octopus: eight arms, eight rhythms
	octo_busy = maxf(0.0, octo_busy - delta)
	var busy := 1.0 + octo_busy * 1.5
	for i in 8:
		var arm: Node3D = octo.get_node("Body/Arm%d" % i)
		arm.rotation.x = sin(t * (1.3 + i * 0.37) * busy + i) * 0.25 - 0.15
		arm.rotation.z = cos(t * (0.9 + i * 0.23) * busy + i * 2.0) * 0.2
	octo.rotation.y = 0.6 + (sin(t * 6.0) * 0.4 if octo_busy > 0.0 else sin(t * 0.4) * 0.15)
	# Walrus pile: slow snoring breaths; the awake one turns to judge Wren
	for k in walruses.size() - 1:
		var wz: Node3D = walruses[k]
		var _gn3 := wz.get_node("Body") as Node3D
		_gn3.scale = Vector3(1.0, 1.0 + sin(t * 1.1 + k * 1.7) * 0.04, 1.0)
	for z in zzz:
		var lbl: Label3D = z[0]
		var ph := fmod(t * 0.4 + float(z[1]), 1.0)
		lbl.position = (z[2] as Vector3) + Vector3(ph * 0.5, ph * 1.4, 0)
		lbl.modulate.a = 1.0 - ph
		lbl.text = "z" if ph < 0.33 else ("zZ" if ph < 0.66 else "zZz")
	if p and judge:
		var to: Vector3 = p.global_position - judge.global_position
		judge.rotation.y = lerp_angle(judge.rotation.y, atan2(to.x, to.z), 1.0 - exp(-3.0 * delta))
	# Seahorse carousel
	carousel_boost = maxf(0.0, carousel_boost - delta)
	carousel_spin += delta * (0.35 + carousel_boost * 0.25)
	carousel.rotation.y = -carousel_spin
	for h in horses:
		var hs: Node3D = h[0]
		hs.position.y = 0.6 + sin(carousel_spin * (4.0 + carousel_boost) + float(h[1])) * (0.3 + carousel_boost * 0.05)
	# Very Small Exhibit
	peek = maxf(0.0, peek - delta)
	shrimp_big.visible = peek > 0.0
	var _gn4 := shrimp_big.get_node("Body") as Node3D
	_gn4.rotation.z = sin(t * 8.0) * 0.25
	var _gn5 := shrimp_small.get_node("Body") as Node3D
	_gn5.rotation.z = sin(t * 8.0) * 0.25
	# tidepools
	for a in anemones:
		a[1] = maxf(0.0, float(a[1]) - delta)
		var closed: bool = float(a[1]) > 0.0
		var tn: Node3D = (a[0] as Node3D).get_node("Body/Tent")
		var target := Vector3(0.2, 0.15, 0.2) if closed else Vector3.ONE * (1.0 + sin(t * 2.0) * 0.05)
		tn.scale = tn.scale.lerp(target, 1.0 - exp(-(14.0 if closed else 3.0) * delta))
		var _gn6 := (a[0] as Node3D).get_node("Body") as Node3D
		_gn6.scale.y = lerpf((a[0] as Node3D).get_node("Body").scale.y, 0.75 if closed else 1.0, 1.0 - exp(-8.0 * delta))
	for s in stars:
		s[1] = maxf(0.0, float(s[1]) - delta)
		var sb: Node3D = (s[0] as Node3D).get_node("Body")
		if float(s[1]) > 0.0:
			var k := 1.0 - float(s[1]) / 1.4
			sb.rotation.x = k * TAU
			sb.position.y = sin(k * PI) * 0.35
		else:
			sb.rotation.x = 0.0
			sb.position.y = 0.0
			sb.rotation.y = sin(t * 0.5) * 0.2
	if urchin:
		urchin_t = maxf(0.0, urchin_t - delta)
		var _gn7 := urchin.get_node("Body") as Node3D
		_gn7.rotation.z = sin(t * 30.0) * 0.12 * urchin_t
	if swap_t > 0.0:
		swap_t = maxf(0.0, swap_t - delta)
		var k := 1.0 - swap_t / 1.6
		var a0: Vector3 = (hermits[0][0] as Node3D).position
		var a1: Vector3 = (hermits[1][0] as Node3D).position
		var s0: Node3D = hermits[0][1]
		var s1: Node3D = hermits[1][1]
		var lift := Vector3(0, sin(k * PI) * 0.6, 0)
		if not swapped:
			s0.position = a0.lerp(a1, k) + lift
			s1.position = a1.lerp(a0, k) + lift
		else:
			s0.position = a1.lerp(a0, k) + lift
			s1.position = a0.lerp(a1, k) + lift
		if swap_t <= 0.0:
			swapped = not swapped
	for i in pool_fish_n:
		var pi := i / 4
		var c: Vector3 = TIDE[pi][0]
		var r: float = TIDE[pi][1]
		var a := t * (0.6 + (i % 4) * 0.15) * (1.0 if i % 2 == 0 else -1.0) + i * 1.7
		var rr := r * (0.3 + (i % 4) * 0.12)
		var fp := c + Vector3(cos(a) * rr, G + 0.18, sin(a) * rr)
		var fw := Vector3(-sin(a), 0, cos(a)) * (1.0 if i % 2 == 0 else -1.0)
		pool_fish.set_instance_transform(i, Transform3D(Basis.looking_at(-fw, Vector3.UP).scaled(Vector3.ONE * 0.8), fp))


func debug_views() -> Array:
	var c := global_position
	var out: Array = []
	var vs := [
		["80_zoo_gate", GATE + Vector3(4, G + 0.3, 12), GATE + Vector3(0, G + 3.0, 0), 11.0],
		["80b_zoo_plaza", CAROUSEL + Vector3(-6, G + 0.3, 12), CAROUSEL + Vector3(0, G + 2.0, 0), 11.0],
		["81_zoo_rays", POOL_C + Vector3(5, G + 0.3, 10), POOL_C + Vector3(0, G, -1), 11.0],
		["81b_zoo_rays_close", POOL_C + Vector3(1, G + 0.3, 5.5), POOL_C + Vector3(-1, G, 1), 11.0],
		["82_zoo_tidepools", Vector3(34, G + 0.3, 24), TIDE[0][0] + Vector3(4, G, -6), 11.0],
		["82b_zoo_tidepool_close", (TIDE[2][0] as Vector3) + Vector3(-4.2, G + 0.3, 1.5), (TIDE[2][0] as Vector3) + Vector3(0, G, 0), 11.0],
		["83_zoo_otters", OTTERS + Vector3(3, G + 0.3, 6), OTTERS + Vector3(0, G + 2.6, 0), 11.0],
		["83b_zoo_conga", CONGA + Vector3(-2, G + 0.3, 7.5), CONGA + Vector3(0, G, 0), 11.0],
		["83c_zoo_seal", SEAL + Vector3(-6, G + 0.3, 3), SEAL + Vector3(0, G + 1.6, 0), 11.0],
		["83d_zoo_octopus", OCTO + Vector3(5, G + 0.3, 4.5), OCTO + Vector3(0, G + 1.4, 0), 11.0],
		["83e_zoo_walrus", WALRUS + Vector3(-5, G + 0.3, 5), WALRUS + Vector3(0, G + 1.0, 0), 11.0],
		["83f_zoo_carousel", CAROUSEL + Vector3(5, G + 0.3, 7), CAROUSEL + Vector3(0, G + 2.0, 0), 11.0],
		["83g_zoo_tiny", TINY + Vector3(0.6, G + 0.3, 4.0), TINY + Vector3(0, G + 1.2, 0), 11.0],
		["83h_zoo_shop", SHOP + Vector3(3, G + 0.3, 7), SHOP + Vector3(0, G + 1.5, 0), 11.0],
		["83i_zoo_aquarium_out", AQUA + Vector3(8, G + 0.3, 16), AQUA + Vector3(0, G + 4.0, 0), 11.0],
	]
	for v in vs:
		var pos: Vector3 = c + (v[1] as Vector3)
		var look: Vector3 = c + (v[2] as Vector3) - pos
		out.append({"name": str(v[0]), "pos": pos, "yaw": atan2(-look.x, -look.z), "pitch": -0.15, "face": atan2(look.x, look.z), "time": float(v[3])})
	out.append({"name": "89_zoo_sea", "boat": true, "pos": c + Vector3(70, 0, 110), "yaw": atan2(-70.0, -110.0), "pitch": -0.05})
	if aquarium:
		out += aquarium.debug_views()
	return out
