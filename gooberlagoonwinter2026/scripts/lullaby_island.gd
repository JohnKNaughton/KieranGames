extends Node3D
## Lullaby Island (cell 4,2; Scarecrow Isle moved to 4,1). Cozy and sleepy:
## rolling hills, bouncy sleepy sheep (one counts the others over a stile),
## low drifting clouds, a lazy-river current ring just off the shore that
## carries a swimming Wren round the island, a dozing cat pile, bunnies, a
## puffy owl, a local sun-shower with a rainbow, dandelion fluff by day and
## soft snow-sparkles at night, and a music-box lullaby (Music theme "lullaby").
## Built by world_islands.gd (_custom, script "lullaby"). Fluff, rain and
## grass are MultiMeshes; everything animates only within ANIM_DIST.

const Toon = preload("res://scripts/toon.gd")
const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const G := 2.0
const R := 60.0
const ANIM_DIST := 150.0
const RIVER_IN := 70.0            # lazy-river current ring (world xz distance from centre)
const RIVER_OUT := 84.0
const RIVER_SPEED := 2.6          # m/s along the channel
const FLUFF_N := 220
const FLOW_N := 150
const FLOATY_N := 8
const GRASS_N := 1400
const RAIN_N := 160
const SHOWER_C := Vector3(22, 0, -20)
const SHEEP_N := 12
const STILE := Vector3(-14, 0, 14)

var world
var sheep: Array = []             # [Node3D, phase, home Vector3, speed]
var counter_sheep: Node3D
var count_label: Label3D
var sheep_count := 0
var _hop_prev := 0.0
var bunnies: Array = []
var clouds: Array = []            # [Node3D, angle, radius, speed]
var owl: Node3D
var cats: Array = []
var npcs: Array = []
var fluff_mm: MultiMesh
var rain_mm: MultiMesh
var grass_mm: MultiMesh
var fluff_seed: Array = []        # [Vector3 base, phase]
var rain_seed: Array = []
var river_pushes := 0             # tests: frames the river pushed Wren
var flow_mm: MultiMesh            # drifting foam streaks along the lazy river
var flow_seed: Array = []         # [angle, radius, speed, length]
var flow_ticks := 0               # tests: streak updates (headless multimeshes don't keep transforms)
var floaties: Array = []          # [Node3D, angle, radius, speed, phase] inflatable rings in the river
var rainbow: MeshInstance3D
var owl_hoot: Node3D              # night-only owl emitter (audio_owl)
var chimes: Node3D                # Nana's wind chimes (audio_chimes)
var _chime_rods: Array = []
var _night_k := -1.0
var zzz: Array = []              # [Label3D, base Vector3, phase, when ("any"|"day"|"night")]
var t := 0.0
var _vc: StandardMaterial3D


func build(w) -> void:
	world = w
	name = "LullabyIsland"
	Toon.land(self, R + 8.0, R, -5.0, 1.0, Color("f6e7c4"))
	Toon.land(self, R - 4.0, R - 8.0, 1.0, G, Color("8fd07a"))
	# soft rolling hills (walkable mounds)
	for h in [[Vector3(18, 0, -18), 20.0, 4.5], [Vector3(-22, 0, -14), 16.0, 3.2], [Vector3(6, 0, 26), 14.0, 2.4], [Vector3(-30, 0, 22), 11.0, 2.0]]:
		var hp: Vector3 = h[0]
		var hr: float = h[1]
		var hh: float = h[2]
		Toon.land(self, hr, hr * 0.55, G - 0.2, G + hh * 0.6, Color("9edc86"), hp.x, hp.z)
		Toon.land(self, hr * 0.6, hr * 0.25, G + hh * 0.6 - 0.1, G + hh, Color("ade592"), hp.x, hp.z)
	Music.register_theme("lullaby", song(), "lullaby", 110.0, true)
	_grass()
	_river()
	_sheep()
	_critters()
	_clouds()
	_weather()
	_folk()
	Toon.sign_label(self, "LULLABY ISLAND", Vector3(0, G + 3.6, R - 9.0), 100, Color("fff2b0"))
	# dock (south) so Old Rudder can pull in
	Toon.solid_box(self, Vector3(5, 0.4, 16), Color("c79a64"), Vector3(0, 0.8, R + 4.0))
	Toon.box(self, Vector3(0.3, 1.4, 0.3), Color("7a5232"), Vector3(2.4, 0.4, R + 11.0))
	Toon.box(self, Vector3(0.3, 1.4, 0.3), Color("7a5232"), Vector3(-2.4, 0.4, R + 11.0))


## Slow 3/4 music-box lullaby in F major (original), harp rocking, soft pad.
static func song() -> Dictionary:
	var A := "C5:1 F5:1 A5:1 | G5:2 F5:1 | E5:1 G5:1 C6:1 | A5:3 | Bb5:1 A5:1 G5:1 | F5:1 D5:1 F5:1 | E5:1.5 F5:0.5 G5:1 | C5:3"
	var B := "A5:1 C6:1 A5:1 | G5:2 E5:1 | F5:1 A5:1 F5:1 | D5:3 | Bb4:1 D5:1 F5:1 | A5:1.5 G5:0.5 F5:1 | E5:1 C5:1 E5:1 | F5:3"
	return {
		"bpm": 66, "bpb": 3, "echo": 0.4, "gain": 0.8,
		"chords": "F C/E Am F | Bb F/A C7 F | F Am Dm Dm | Bb F C7 F",
		"parts": [
			{"inst": "musicbox", "vol": 0.48, "pan": 0.2, "notes": A + " " + B, "oct": 0},
			{"inst": "glock", "vol": 0.07, "pan": 0.5, "notes": "-:24 " + B, "oct": 1},
			{"inst": "flute", "vol": 0.14, "pan": -0.35, "attack": 0.3, "notes": "-:24 " + B, "oct": -1},
			{"inst": "harp", "vol": 0.24, "pan": -0.4, "seq": "0:1 1 2", "low": 50},
			{"inst": "pad", "vol": 0.16, "seq": "c*", "low": 53},
			{"inst": "bass", "vol": 0.22, "seq": "0:3", "low": 29, "rel": 0.6},
		],
	}


func _vmat() -> StandardMaterial3D:
	if _vc == null:
		_vc = StandardMaterial3D.new()
		_vc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vc.vertex_color_use_as_albedo = true
	return _vc


func _mm(mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 260.0
	add_child(mmi)
	return mm


## Ground height of the hills (matches the stacked land discs roughly).
func ground_y(x: float, z: float) -> float:
	return G


func _grass() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.09
	cone.height = 0.55
	cone.radial_segments = 3
	cone.rings = 1
	grass_mm = _mm(cone, GRASS_N, _vmat())
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in GRASS_N:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (R - 10.0)
		var p := Vector3(cos(a) * r, G + 0.2, sin(a) * r)
		var bs := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4))
		grass_mm.set_instance_transform(i, Transform3D(bs, p))
		grass_mm.set_instance_color(i, Color("5fb84a").lerp(Color("c6f0a0"), rng.randf()))


func _river() -> void:
	# pale foam ring marking the lazy current, plus floating lily pads
	var tm := TorusMesh.new()
	tm.inner_radius = RIVER_IN
	tm.outer_radius = RIVER_OUT
	tm.rings = 64
	tm.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.95, 1.0, 0.28)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = mat
	mi.scale = Vector3(1, 0.02, 1)
	mi.position = Vector3(0, 0.12, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# lily pads line the banks (not mid-channel, where the floaties drift)
	for i in 14:
		var a := i * TAU / 14.0 + 0.1
		var rr := RIVER_IN + 0.8 if i % 2 == 0 else RIVER_OUT - 0.8
		var pad := Toon.cyl(self, 1.1, 1.1, 0.08, Color("6cc46a"), Vector3(cos(a) * rr, 0.15, sin(a) * rr), Vector3.ZERO, false)
		pad.name = "LilyPad%d" % i
		if i % 3 != 1:
			Toon.ball(pad, 0.3, Color("ffc0dc"), Vector3(0.3, 0.2, 0.1), Vector3(1, 0.6, 1), false)
	# channel banks: two soft brighter rims so the lane reads from the boat
	for rb in [RIVER_IN, RIVER_OUT]:
		var rim := TorusMesh.new()
		rim.inner_radius = float(rb) - 0.35
		rim.outer_radius = float(rb) + 0.35
		rim.rings = 96
		rim.ring_segments = 4
		var rmi := MeshInstance3D.new()
		rmi.mesh = rim
		var rm2 := StandardMaterial3D.new()
		rm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm2.albedo_color = Color(1.0, 1.0, 1.0, 0.45)
		rm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmi.material_override = rm2
		rmi.scale = Vector3(1, 0.02, 1)
		rmi.position = Vector3(0, 0.14, 0)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rmi)
	# flow lines: thin foam streaks gliding counter-clockwise with the current
	var sm := BoxMesh.new()
	sm.size = Vector3(0.4, 0.02, 1.0)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.vertex_color_use_as_albedo = true
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flow_mm = _mm(sm, FLOW_N, fmat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for i in FLOW_N:
		flow_seed.append([rng.randf() * TAU, rng.randf_range(RIVER_IN + 1.5, RIVER_OUT - 1.5), rng.randf_range(0.8, 1.2), rng.randf_range(2.5, 5.0)])
		flow_mm.set_instance_color(i, Color(1, 1, 1, rng.randf_range(0.6, 0.95)))
	_flow_place()
	# inflatable rings drifting round the lazy river (one carries a dozing sheep)
	var cols := [Color("ff8fb8"), Color("ffd25a"), Color("8fe0c0"), Color("a8b8ff"), Color("ffab6a"), Color("e0a0ff"), Color("ff8fb8"), Color("8fe0c0")]
	# white candy stripes: baked once into one mesh shared by every ring (perf: 1 draw, not 4)
	var stb := GM.begin()
	for k in 4:
		var sa := k * TAU / 4.0
		GM.add(stb, Toon.box_mesh(Vector3(0.66, 0.82, 0.18)), GM.xf(Vector3(cos(sa) * 0.85, 0, sin(sa) * 0.85), Vector3(0, -rad_to_deg(sa), 0)), Color("fffaf2"))
	var stripes := GM.commit(stb)
	for i in FLOATY_N:
		var f := Node3D.new()
		f.name = "Floaty%d" % i
		add_child(f)
		var ring := Toon.add_mesh(f, Toon.torus_mesh(0.55, 1.15), cols[i], Vector3.ZERO, Vector3.ZERO, true)
		ring.scale = Vector3(1, 1.3, 1)
		GM.place(f, stripes, Vector3.ZERO, 0.0, false, 160.0)
		if i == 0:
			var snoozer := _make_sheep(Vector3(0, -0.55, 0), 0.0)
			remove_child(snoozer)
			f.add_child(snoozer)
			snoozer.scale = Vector3.ONE * 0.62
		elif i == 3:
			_sleepy_ball(f, Color("f0a64a"), 0.4, Vector3(0, -0.05, 0), "cat")
		floaties.append([f, i * TAU / FLOATY_N + 0.3, (RIVER_IN + RIVER_OUT) * 0.5 + (i % 3 - 1) * 2.5, rng.randf_range(0.85, 1.1), rng.randf() * TAU])
	_floaty_place()
	# the lazy river trickles (brook loop, ambience_world "audio_brook")
	for i in 6:
		var a2 := i * TAU / 6.0
		var tn := Node3D.new()
		tn.name = "RiverTrickle%d" % i
		tn.position = Vector3(cos(a2), 0, sin(a2)) * ((RIVER_IN + RIVER_OUT) * 0.5) + Vector3(0, 0.3, 0)
		add_child(tn)
		tn.add_to_group("audio_brook")


func _flow_place() -> void:
	flow_ticks += 1
	for i in FLOW_N:
		var fs: Array = flow_seed[i]
		var a: float = float(fs[0]) + t * RIVER_SPEED * float(fs[2]) / float(fs[1])
		var r: float = fs[1]
		var p := Vector3(cos(a) * r, 0.24, sin(a) * r)
		# tangent (ccw from above, matching river_flow): (-sin, 0, cos)
		var bs := Basis(Vector3.UP, -a).scaled(Vector3(1, 1, float(fs[3])))
		flow_mm.set_instance_transform(i, Transform3D(bs, p))


func _floaty_place() -> void:
	for fl in floaties:
		var a: float = float(fl[1]) + t * RIVER_SPEED * 0.8 * float(fl[3]) / float(fl[2])
		var r: float = fl[2]
		var f: Node3D = fl[0]
		var ph: float = fl[4]
		f.position = Vector3(cos(a) * r, 0.35 + sin(t * 1.4 + ph) * 0.12, sin(a) * r)
		f.rotation = Vector3(sin(t * 1.1 + ph) * 0.08, -a + t * 0.25 + ph, cos(t * 0.9 + ph) * 0.08)


## River tangent (counter-clockwise from above) at a world position, or ZERO
## outside the channel.
func river_flow(p: Vector3) -> Vector3:
	var d := p - global_position
	d.y = 0.0
	var r := d.length()
	if r < RIVER_IN or r > RIVER_OUT:
		return Vector3.ZERO
	var tang := Vector3(-d.z, 0, d.x) / maxf(r, 0.01)
	return tang * RIVER_SPEED


# ------------------------------------------------------------------ sheep

static var _sheep_meshes: Array = []


static func _bake_sheep() -> Array:
	if not _sheep_meshes.is_empty():
		return _sheep_meshes
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var wool := Color("fbf8f0")
	# fluffy body: cluster of puffs
	for p in [Vector3(0, 0.75, 0), Vector3(0.32, 0.8, 0.1), Vector3(-0.32, 0.8, 0.1), Vector3(0, 0.95, -0.25), Vector3(0, 0.85, 0.3), Vector3(0.25, 0.7, -0.3), Vector3(-0.25, 0.7, -0.3)]:
		CM.ball(b, 0.38, wool, p)
	for sx in [-0.22, 0.22]:
		for sz in [-0.25, 0.25]:
			CM.cyl(b, 0.07, 0.08, 0.5, Color("4a3c44"), Vector3(sx, 0.25, sz))
	var hc := Vector3(0, 0.95, 0.6)
	var hr := 0.26
	CM.ball(b, hr, Color("5a4a52"), hc, Vector3(1, 1.05, 0.95))
	CM.ball(b, 0.16, wool, hc + Vector3(0, 0.22, -0.02))
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.1, Color("5a4a52"), hc + Vector3(sx * 0.27, 0.04, -0.04), Vector3(1.6, 0.6, 0.9))
	var eo := hc
	CM.face(fb, eb, eo, hc, hr, Vector3(1, 1.05, 0.95), {"mood": "sleepy", "blush": Color("ff9fb8"), "mouth_col": Color("f0c8d0")})
	_sheep_meshes = [GM.commit(b), GM.commit(fb), GM.commit(eb), eo]
	return _sheep_meshes


func _make_sheep(pos: Vector3, yaw: float) -> Node3D:
	var m: Array = _bake_sheep()
	var n := Node3D.new()
	n.name = "Sheep"
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	CM.place(body, m[0], "body", "", 140.0)   # perf: a 1 m sheep is a speck past 140 m
	CM.place(body, m[1], "flat", "Face", CM.FACE_VIS)
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = m[3]
	body.add_child(en)
	CM.place(en, m[2], "flat", "", CM.FACE_VIS)
	return n


func _sheep() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in SHEEP_N:
		var a := rng.randf() * TAU
		var r := rng.randf_range(10.0, R - 16.0)
		var p := Vector3(cos(a) * r, G, sin(a) * r)
		var s := _make_sheep(p, rng.randf() * TAU)
		sheep.append([s, rng.randf() * TAU, p, rng.randf_range(1.6, 2.6)])
	# the stile: one sheep hops it, another counts out loud
	Toon.box(self, Vector3(3.0, 0.12, 0.12), Color("b0805a"), STILE + Vector3(0, G + 0.7, 0))
	Toon.box(self, Vector3(3.0, 0.12, 0.12), Color("b0805a"), STILE + Vector3(0, G + 0.35, 0))
	for sx in [-1.4, 1.4]:
		Toon.box(self, Vector3(0.16, 1.0, 0.16), Color("8a6040"), STILE + Vector3(sx, G + 0.5, 0))
	counter_sheep = _make_sheep(STILE + Vector3(0, G, -2.0), 0.0)
	# sleepy baas (ambience_world "audio_sheep"): one at the stile, one with the far flock
	counter_sheep.add_to_group("audio_sheep")
	var far_s: Node3D = sheep[0][0]
	for s2 in sheep:
		if ((s2[0] as Node3D).position - STILE).length() > ((far_s.position - STILE).length()):
			far_s = s2[0]
	far_s.add_to_group("audio_sheep")
	var teller := _make_sheep(STILE + Vector3(3.2, G, 0.5), -PI * 0.5)
	teller.rotation.y = -PI * 0.5
	count_label = Toon.sign_label(self, "1...", STILE + Vector3(3.2, G + 2.2, 0.5), 56, Color("fff6d8"))


# ------------------------------------------------------------------ critters

func _sleepy_ball(parent: Node3D, c: Color, r: float, pos: Vector3, ears: String) -> Node3D:
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var hc := Vector3(0, r, 0)
	CM.ball(b, r, c, hc, Vector3(1.1, 0.95, 1))
	match ears:
		"cat":
			for sx in [-1.0, 1.0]:
				CM.cyl(b, 0.0, r * 0.3, r * 0.45, c, hc + Vector3(sx * r * 0.5, r * 0.85, 0), Vector3(0, 0, -sx * 20), 6)
		"bunny":
			for sx in [-1.0, 1.0]:
				CM.ball(b, r * 0.22, c, hc + Vector3(sx * r * 0.3, r * 1.25, -r * 0.1), Vector3(0.7, 2.2, 0.6), Vector3(0, 0, -sx * 12))
		"owl":
			for sx in [-1.0, 1.0]:
				CM.cyl(b, 0.0, r * 0.18, r * 0.35, c.darkened(0.2), hc + Vector3(sx * r * 0.45, r * 0.95, 0), Vector3(0, 0, -sx * 15), 6)
			CM.ball(b, r * 0.7, c.lightened(0.45), hc + Vector3(0, -r * 0.3, r * 0.4), Vector3(1, 1, 0.5))
			CM.cyl(b, 0.0, r * 0.1, r * 0.2, Color("ffb040"), hc + Vector3(0, 0, r * 1.0), Vector3(90, 0, 0), 6)
	CM.face(fb, eb, hc, hc, r, Vector3(1.1, 0.95, 1), {"mood": "sleepy", "blush": Color("ff9fb8"), "skip_mouth": ears == "owl"})
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	CM.commit(n, b, "body", "", 120.0)   # perf: small critters cull past 120 m
	CM.commit(n, fb, "flat", "", CM.FACE_VIS)
	CM.commit(n, eb, "flat", "", CM.FACE_VIS)
	return n


func _critters() -> void:
	# dozing cat pile
	var cp := Vector3(-8, G, -30)
	cats.append(_sleepy_ball(self, Color("f0a64a"), 0.55, cp + Vector3(0, 0, 0), "cat"))
	cats.append(_sleepy_ball(self, Color("c8c0d8"), 0.5, cp + Vector3(0.9, 0, 0.3), "cat"))
	cats.append(_sleepy_ball(self, Color("4a4048"), 0.45, cp + Vector3(0.45, 0.85, 0.15), "cat"))
	Toon.cyl(self, 1.6, 1.7, 0.15, Color("e8a0b8"), cp + Vector3(0.4, 0.05, 0.1), Vector3.ZERO, false)   # their blanket
	# bunnies
	for i in 4:
		var a := 1.0 + i * 0.7
		bunnies.append([_sleepy_ball(self, [Color("f3ece2"), Color("d8b89a"), Color("ffffff"), Color("b8a898")][i], 0.32, Vector3(cos(a) * 30.0, G, sin(a) * 30.0), "bunny"), randf() * TAU, Vector3(cos(a) * 30.0, G, sin(a) * 30.0)])
	# puffy owl on a post
	var op := Vector3(30, G, 10)
	Toon.box(self, Vector3(0.35, 3.0, 0.35), Color("7a5232"), op + Vector3(0, 1.5, 0))
	owl = _sleepy_ball(self, Color("a8845a"), 0.6, op + Vector3(0, 3.0, 0), "owl")
	# ambience (ambience_world EMIT_GROUPS): the cat pile purrs, the owl hoots at night only
	cats[0].add_to_group("audio_purr")
	owl_hoot = Node3D.new()
	owl_hoot.name = "OwlHoot"
	owl_hoot.position = op + Vector3(0, 3.6, 0)
	owl_hoot.visible = false
	add_child(owl_hoot)
	owl_hoot.add_to_group("audio_owl")
	# Nana's wind chimes on a little shepherd's-crook post by her spot
	chimes = Node3D.new()
	chimes.name = "WindChimes"
	chimes.position = Vector3(-9.5, G, 38.5)
	add_child(chimes)
	Toon.box(chimes, Vector3(0.18, 3.2, 0.18), Color("8a6040"), Vector3(0, 1.6, 0))
	Toon.box(chimes, Vector3(1.2, 0.14, 0.14), Color("8a6040"), Vector3(0.5, 3.15, 0))
	var hang := Node3D.new()
	hang.name = "Hang"
	hang.position = Vector3(1.0, 3.1, 0)
	chimes.add_child(hang)
	Toon.cyl(hang, 0.35, 0.35, 0.08, Color("ffd6e8"), Vector3(0, -0.15, 0))
	var tube_c := [Color("bfe6ff"), Color("ffe7a8"), Color("d8c8ff"), Color("c8f0c8"), Color("ffc8d8")]
	for k in 5:
		var ka := k * TAU / 5.0
		var rod := Toon.cyl(hang, 0.045, 0.045, 0.55 + k * 0.12, tube_c[k], Vector3(cos(ka) * 0.25, -0.5 - k * 0.06, sin(ka) * 0.25), Vector3.ZERO, false, 8)
		_chime_rods.append(rod)
	Toon.ball(hang, 0.1, Color("fff2b0"), Vector3(0, -1.05, 0), Vector3(1, 1, 0.3), false)   # a little star wind-catcher
	chimes.add_to_group("audio_chimes")
	# drowsy "z"s: the cats always, the owl by day (owls sleep days), sheep by night
	_add_zzz(cp + Vector3(0.4, 1.5, 0.1), "any")
	_add_zzz(cp + Vector3(0.9, 1.0, 0.3), "any")
	_add_zzz(op + Vector3(0.3, 4.2, 0), "day")
	for k in 4:
		var sh: Array = sheep[k * 3]
		_add_zzz((sh[2] as Vector3) + Vector3(0, 1.6, 0), "night")


func _add_zzz(pos: Vector3, when: String) -> void:
	var l := Label3D.new()
	l.text = "z"
	l.font_size = 72
	l.outline_size = 12
	l.modulate = Color("fff6d8")
	l.outline_modulate = Color("5a4a7a")
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.visibility_range_end = 45.0
	l.position = pos
	add_child(l)
	zzz.append([l, pos, randf() * 3.0, when])


func _clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 6:
		var c := Node3D.new()
		c.name = "Cloud%d" % i
		add_child(c)
		var cb := GM.begin()   # five puffs baked into one mesh (perf: 1 draw per cloud)
		for k in 5:
			var pr := rng.randf_range(1.6, 2.6)
			var pp := Vector3(k * 1.6 - 3.2, rng.randf_range(-0.3, 0.5), rng.randf_range(-0.8, 0.8))
			GM.add(cb, Toon.sphere_mesh(pr, -1.0, 16, 8), GM.xf(pp, Vector3.ZERO, Vector3(1, 0.7, 1)), Color("fdfbff"))
		GM.place(c, GM.commit(cb), Vector3.ZERO, 0.0, false)
		clouds.append([c, rng.randf() * TAU, rng.randf_range(20.0, 48.0), rng.randf_range(0.02, 0.05)])
		c.position = Vector3(0, G + rng.randf_range(7.0, 10.0), 0)


func _weather() -> void:
	# dandelion fluff (day) / snow-sparkles (night)
	var fm := SphereMesh.new()
	fm.radius = 0.09
	fm.height = 0.18
	fm.radial_segments = 6
	fm.rings = 3
	fluff_mm = _mm(fm, FLUFF_N, _vmat())
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in FLUFF_N:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (R - 4.0)
		fluff_seed.append([Vector3(cos(a) * r, G + rng.randf_range(0.5, 6.0), sin(a) * r), rng.randf() * TAU])
		fluff_mm.set_instance_transform(i, Transform3D(Basis(), fluff_seed[i][0]))
		fluff_mm.set_instance_color(i, Color(1, 1, 0.95))
	# sun-shower over the big hill
	var rm := BoxMesh.new()
	rm.size = Vector3(0.04, 0.7, 0.04)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.vertex_color_use_as_albedo = true
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mm = _mm(rm, RAIN_N, rmat)
	for i in RAIN_N:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 9.0
		rain_seed.append([SHOWER_C + Vector3(cos(a) * r, 0, sin(a) * r), rng.randf() * 10.0])
		rain_mm.set_instance_color(i, Color(0.8, 0.92, 1.0, 0.55))
	var rc := Node3D.new()
	rc.name = "ShowerCloud"
	rc.position = SHOWER_C + Vector3(0, G + 14.0, 0)
	add_child(rc)
	var scb := GM.begin()
	for k in 5:
		GM.add(scb, Toon.sphere_mesh(2.6, -1.0, 16, 8), GM.xf(Vector3(k * 2.0 - 4.0, 0, (k % 2) * 1.2), Vector3.ZERO, Vector3(1, 0.6, 1)), Color("eef0fa"))
	GM.place(rc, GM.commit(scb), Vector3.ZERO, 0.0, false)
	clouds.append([rc, 0.0, 0.0, 0.0])
	# rainbow next to the shower: one half-annulus ribbon whose feet meet the grass
	rainbow = MeshInstance3D.new()
	rainbow.name = "Rainbow"
	rainbow.mesh = rainbow_mesh(18.0, 4.2, G - 0.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	rainbow.material_override = m
	rainbow.position = SHOWER_C + Vector3(2, 0, 0)
	rainbow.rotation.y = deg_to_rad(-60.0)
	rainbow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rainbow)
	# a little sparkle-mist puff where each foot touches down
	for sx in [-1.0, 1.0]:
		var foot := rainbow.position + Basis(Vector3.UP, rainbow.rotation.y) * Vector3(sx * 20.1, 0, 0)
		for k in 3:
			Toon.ball(self, 1.0 - k * 0.2, Color(1, 1, 1), Vector3(foot.x + k * 0.7 - 0.7, G + 0.3 + k * 0.15, foot.z + (k % 2) * 0.6), Vector3(1.3, 0.6, 1.0), false)


## A rainbow ribbon: a flat half-annulus in the local XY plane (inner radius r,
## six bands over `w` metres), centred so both feet sit at local y = 0 and the
## top reaches r + w + base. Vertex-coloured with soft alpha edges; the feet fade.
static func rainbow_mesh(r: float, w: float, base: float) -> ArrayMesh:
	var bands := [Color("c8a0ff"), Color("8ad0ff"), Color("9ae89a"), Color("fff08a"), Color("ffc47a"), Color("ff8a8a")]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 64
	var nb := bands.size()
	# start the arc where it crosses the ground plane (y = 0 locally)
	var a0 := asin(clampf(-base / (r + w * 0.5), -1.0, 1.0)) if base < 0.0 else 0.0
	for bi in nb:
		var r0 := r + w * float(bi) / nb
		var r1 := r + w * float(bi + 1) / nb
		var c: Color = bands[bi]
		for k in segs:
			var u0 := float(k) / segs
			var u1 := float(k + 1) / segs
			var t0 := lerpf(a0, PI - a0, u0)
			var t1 := lerpf(a0, PI - a0, u1)
			var f0 := clampf(minf(u0, 1.0 - u0) * 9.0, 0.25, 1.0)
			var f1 := clampf(minf(u1, 1.0 - u1) * 9.0, 0.25, 1.0)
			var al := 0.68
			var q := [Vector3(cos(t0) * r0, sin(t0) * r0 + base, 0), Vector3(cos(t0) * r1, sin(t0) * r1 + base, 0),
				Vector3(cos(t1) * r1, sin(t1) * r1 + base, 0), Vector3(cos(t1) * r0, sin(t1) * r0 + base, 0)]
			var cs := [Color(c.r, c.g, c.b, al * f0), Color(c.r, c.g, c.b, al * f0), Color(c.r, c.g, c.b, al * f1), Color(c.r, c.g, c.b, al * f1)]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(cs[idx])
				st.add_vertex(q[idx])
	return st.commit()


func _folk() -> void:
	Sfx.register_voice("Nana Nightcap", "Pip")
	Sfx.register_voice("Mister Yawnsworth", "Gerald")
	var a = world._npc(self, "Nana Nightcap", {"species": "rabbit", "shirt": Color("c8b0f0"), "pants": Color("fbf8f2"), "hat": "beanie", "mood": "sleepy"}, Vector3(-6, G, 40), _talk_nana)
	a.rotation.y = 0.3
	npcs.append(a)
	var b = world._npc(self, "Mister Yawnsworth", {"species": "cat", "shirt": Color("a0c8f0"), "pants": Color("4a5a8a"), "mood": "sleepy"}, STILE + Vector3(5.5, G, 3.0), _talk_yawn)
	b.rotation.y = -0.6
	npcs.append(b)


func _talk_nana() -> void:
	Game.say([
		["Nana Nightcap", "Shh, dear. The sheep are counting each other. It's very delicate work."],
		["Nana Nightcap", "If you swim round the island the current carries you. I do it every night. In my slippers."],
	])


func _talk_yawn() -> void:
	Game.say([
		["Mister Yawnsworth", "I'm not asleep. I'm resting my eyes. Both of them. At once."],
		["Mister Yawnsworth", "That sheep has counted to %d. Nobody's had the heart to tell him there are only twelve." % maxi(sheep_count, 1)],
	])


# ------------------------------------------------------------------ tick

func _night() -> bool:
	return Music.has_method("_is_night") and bool(Music.call("_is_night"))


func _process(delta: float) -> void:
	var p = Game.get("player")
	if p == null or not is_instance_valid(p):
		return
	var pp: Vector3 = p.global_position
	# lazy river: gently carry a swimming Wren round the channel
	if bool(p.get("swimming")):
		var f := river_flow(pp)
		if f != Vector3.ZERO:
			p.global_position += f * delta
			river_pushes += 1
	var lp := pp - global_position
	if Vector2(lp.x, lp.z).length() > ANIM_DIST:
		return
	t += delta
	_flow_place()
	_floaty_place()
	var night := _night()
	var nk := 1.0 if night else 0.0
	if nk != _night_k:
		_night_k = nk
		owl_hoot.visible = night
		# a pale moonbow at night, the full candy colours by day
		rainbow.transparency = 0.65 if night else 0.0
	for zi in zzz:
		var zl: Label3D = zi[0]
		var zw: String = zi[3]
		zl.visible = zw == "any" or (zw == "night") == night
		if not zl.visible:
			continue
		var u := fmod(t * 0.4 + float(zi[2]), 1.0)
		zl.position = (zi[1] as Vector3) + Vector3(sin(u * TAU) * 0.25 + u * 0.4, u * 1.4, 0)
		zl.text = "z" if u < 0.33 else ("zz" if u < 0.66 else "Zzz")
		zl.modulate.a = minf(1.0, u * 5.0) * (1.0 - u)
		zl.scale = Vector3.ONE * (0.6 + u * 0.8)
	for k in _chime_rods.size():
		var rod: MeshInstance3D = _chime_rods[k]
		rod.rotation = Vector3(sin(t * 1.7 + k * 1.3) * 0.12, 0, cos(t * 1.3 + k * 0.9) * 0.12)
	(chimes.get_node("Hang") as Node3D).rotation.z = sin(t * 0.8) * 0.06
	for s in sheep:
		var n: Node3D = s[0]
		var ph: float = float(s[1]) + t * float(s[3])
		var home: Vector3 = s[2]
		n.position = home + Vector3(sin(t * 0.2 + float(s[1])) * 1.5, absf(sin(ph)) * 0.35, cos(t * 0.17 + float(s[1])) * 1.5)
		n.scale = Vector3(1.0 + 0.05 * cos(ph * 2.0), 1.0 - 0.05 * cos(ph * 2.0), 1.0)
	# stile hopper: arc over the fence, back again; the teller counts each hop
	var hop := fmod(t * 0.35, 1.0)
	var z := lerpf(-2.0, 2.0, hop) if fmod(t * 0.35, 2.0) < 1.0 else lerpf(2.0, -2.0, hop)
	counter_sheep.position = STILE + Vector3(0, G + sin(hop * PI) * 1.6, z)
	counter_sheep.rotation.y = 0.0 if fmod(t * 0.35, 2.0) < 1.0 else PI
	if hop < _hop_prev:
		sheep_count += 1
		count_label.text = "%d..." % sheep_count if sheep_count % 5 != 0 else "%d... zzz" % sheep_count
	_hop_prev = hop
	for bn in bunnies:
		var bnode: Node3D = bn[0]
		var bp: float = float(bn[1]) + t * 3.0
		bnode.position = (bn[2] as Vector3) + Vector3(sin(t * 0.3 + float(bn[1])) * 2.0, absf(sin(bp)) * 0.4, 0)
	for i in cats.size():
		(cats[i] as Node3D).scale = Vector3.ONE * (1.0 + 0.04 * sin(t * 1.3 + i))
	owl.rotation.z = sin(t * 0.5) * 0.15
	owl.scale = Vector3.ONE * (1.0 + 0.05 * sin(t * 0.9))
	for c in clouds:
		if float(c[2]) <= 0.0:
			continue
		var a: float = float(c[1]) + t * float(c[3])
		var cn: Node3D = c[0]
		cn.position = Vector3(cos(a) * float(c[2]), cn.position.y, sin(a) * float(c[2]))
		cn.rotation.y = -a
	# fluff: drifting up & sideways by day; sparkly snow falling at night
	for i in FLUFF_N:
		var fs: Array = fluff_seed[i]
		var b0: Vector3 = fs[0]
		var ph2: float = fs[1]
		var y := 0.0
		if night:
			y = G + 7.0 - fmod(t * 0.6 + ph2 * 2.0, 7.0)
		else:
			y = b0.y + sin(t * 0.6 + ph2) * 0.8
		var q := Vector3(b0.x + sin(t * 0.25 + ph2) * 2.5, y, b0.z + cos(t * 0.21 + ph2) * 2.5)
		fluff_mm.set_instance_transform(i, Transform3D(Basis(), q))
		if night:
			fluff_mm.set_instance_color(i, Color(0.75, 0.88, 1.0).lerp(Color(1.4, 1.4, 1.6), 0.5 + 0.5 * sin(t * 4.0 + ph2 * 5.0)))
		elif i == 0 or fmod(t, 1.0) < delta:
			fluff_mm.set_instance_color(i, Color(1, 1, 0.95))
	for i in RAIN_N:
		var rs: Array = rain_seed[i]
		var y2: float = G + 13.0 - fmod(t * 9.0 + float(rs[1]), 12.0)
		rain_mm.set_instance_transform(i, Transform3D(Basis(), (rs[0] as Vector3) + Vector3(0, y2, 0)))


## --only=LL : Lullaby Island by day and night (main.gd collects these).
func debug_views() -> Array:
	var c := global_position
	var out: Array = []
	out.append(_view("LL1_lullaby_day", c + Vector3(-4, G + 0.3, 30), c + Vector3(18, G + 6, -16), 11.0))
	out.append(_view("LL2_lullaby_rainbow", c + Vector3(-12, G + 0.3, 6), c + Vector3(24, G + 9, -20), 10.0))
	out.append({"name": "LL3_lullaby_river", "boat": true, "pos": c + Vector3(14, 0, 78), "yaw": PI * 0.5 - 0.45, "pitch": -0.3, "heading": -PI * 0.5, "time": 11.0})
	out.append(_view("LL4_lullaby_night", c + Vector3(-4, G + 0.3, 30), c + Vector3(18, G + 6, -16), 22.5))
	out.append(_view("LL5_lullaby_stile", STILE + c + Vector3(4, G + 0.3, 10), STILE + c + Vector3(0, G + 1, 0), 16.0))
	out.append(_view("LL6_lullaby_owl_night", c + Vector3(22, G + 0.3, 18), c + Vector3(30, G + 3, 10), 23.0))
	out.append(_view("LL7_lullaby_chimes", c + Vector3(-4, G + 0.3, 46), c + Vector3(-8.5, G + 2.5, 38.5), 17.5))
	return out


func _view(n: String, from: Vector3, at: Vector3, hour: float) -> Dictionary:
	var d := at - from
	return {"name": n, "pos": from, "yaw": atan2(-d.x, -d.z) + 0.32, "pitch": atan2(d.y, Vector2(d.x, d.z).length()) * 0.6, "time": hour}
