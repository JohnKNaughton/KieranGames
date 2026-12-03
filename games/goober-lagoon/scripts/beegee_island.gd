extends Node3D
## Dolphin Disco Isle (cell 2,3; Bottle Beach moved to share 2,4 with Twin Teeth).
## A glittering disco musical wonderland: The Disco Dolphins (beegee_band.gd)
## play an earnest original disco ballad (beegee_song.gd, Music theme "disco")
## on a big stage with speaker stacks under a "Shimmy on the Seafoam" marquee.
## Light-up dance floor + mirror ball, neon palms, glitter sand, a giant
## jukebox, a bandstand with an animal brass trio, musical stepping stones and
## dancing animal fans who cheer when Wren jumps on the floor.
## Side quest "disco" (Glitter Gus): Glow Tiles, step on the lit tile before it
## fades, 7 of 10 wins a Gem Shard.
## Perf: everything static is plain meshes (GfxMesh-friendly), the floor and
## glitter are MultiMeshes with shared unshaded materials, no real lights;
## animation only runs within ANIM_DIST of the camera.

const Toon = preload("res://scripts/toon.gd")
const Story = preload("res://scripts/story.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame start / score / results cards
const CM = preload("res://scripts/char_models.gd")
const Band = preload("res://scripts/beegee_band.gd")
const Song = preload("res://scripts/beegee_song.gd")
const Vox = preload("res://scripts/beegee_vox.gd")
const Pearls = preload("res://scripts/disco_pearls.gd")
## Within this many metres of the island centre (on foot OR in the boat) the
## band's set is forced on: it never stops while Wren is around.
const SET_RANGE := 110.0

const G := 2.0
const R := 58.0
const SAND := Color("f7e3b8")
const GRASS := Color("b48be0")
const ANIM_DIST := 150.0
const FLOOR_C := Vector3(0, 0, -12)
const FLOOR_N := 8
const TILE := 1.5
const STAGE_C := Vector3(0, 0, -32)
const STAGE_H := 1.2
const JUKE_POS := Vector3(15, 0, -6)
const STAND_POS := Vector3(-24, 0, 10)
const NEON := [Color("ff4fb8"), Color("3ff0ff"), Color("b45cff"), Color("ffe14a"), Color("5cff8a"), Color("ff8a3d")]
## Stepping-stone notes (E major, up the scale) as MIDI.
const STONE_NOTES := [64, 66, 68, 69, 71, 73, 75, 76]
const GT_ROUNDS := 10
const GT_NEED := 7

var world
var band: Array = []              # brother models
var fans: Array = []              # [Node3D, phase, base pos]
var trio: Array = []
var npcs: Array = []
var gus
var floor_mm: MultiMesh
var glitter_mm: MultiMesh
var bulbs_mm: MultiMesh
var ball: Node3D
var beams: Node3D
var beam_mats: Array = []
var speakers: Array = []
var stones: Array = []            # [MeshInstance3D, StandardMaterial3D, local pos]
var stone_flash: Array = []
var juke_mat: StandardMaterial3D
var pattern := 0
var t := 0.0
var song_t := 0.0                 # seconds since the disco theme (re)started
var _last_track := ""
var _stone_on := -1
var _note_streams: Array = []
var _note_player: AudioStreamPlayer3D
var _hooked := false
var floor_jumps := 0              # tests: jumps Wren made on the floor
var cheer := 0.0
var woo_labels: Array = []
var karaoke: Label
var karaoke_on := false
var _kl: CanvasLayer
# --- Glow Tiles
var gt_on := false
var gt_round := 0
var gt_hits := 0
var gt_lit := -1
var gt_left := 0.0
# --- falsetto vocals (beegee_vox.gd)
var vox_notes: Array = []
var vox_stream: AudioStreamWAV
var vox_player: AudioStreamPlayer
var _vox_task := -1
var _vox_result: Array = []
var forcing := false              # we set Music.force_track = "disco"
var sung: Array = []              # current note per band member (tests)
var pearls                        # disco_pearls.gd (the playground + Disco Pearls)


func build(w) -> void:
	for st in build_steps(w):
		(st as Callable).call()


## Boot time: build() in pieces, in order (a staged boot runs one per frame).
func build_steps(w) -> Array:
	return [_b_stage.bind(w), _b_floor, _b_folk, _b_tail]


func _b_stage(w) -> void:
	set_process(false)   # until every piece exists
	world = w
	name = "BeeGeeIsland"
	Toon.land(self, R + 8.0, R, -5.0, 1.0, SAND)
	Toon.land(self, R - 4.0, R - 8.0, 1.0, G, GRASS)
	Music.register_theme("disco", Song.song(), "beegee", 95.0, true)   # 95 m: stays clear of Glimmer Point
	_glitter()
	_neon_palms()
	_stage()


func _b_floor() -> void:
	_dance_floor()
	_mirror_ball()
	_jukebox()
	_bandstand()
	_stones()


func _b_folk() -> void:
	_fans()
	_folk()
	_karaoke()
	_vocals()


func _b_tail() -> void:
	pearls = Pearls.new()
	add_child(pearls)
	pearls.build(self)
	Toon.sign_label(self, "DOLPHIN DISCO ISLE", Vector3(0, G + 4.2, R - 10.0), 110, Color("ffe14a"))
	# dock toward Windmere's side lane (south) so Old Rudder can pull in
	Toon.solid_box(self, Vector3(5, 0.4, 16), Color("a8743f"), Vector3(0, 0.8, R + 4.0))
	Toon.box(self, Vector3(0.3, 1.4, 0.3), Color("6b4423"), Vector3(2.4, 0.4, R + 11.0))
	Toon.box(self, Vector3(0.3, 1.4, 0.3), Color("6b4423"), Vector3(-2.4, 0.4, R + 11.0))
	set_process(true)


# ------------------------------------------------------------------ materials

static var _mats := {}


static func glow_mat(c: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var key := c.to_html() + str(alpha)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
	_mats[key] = m
	return m


static func vc_mat() -> StandardMaterial3D:
	if _mats.has("vc"):
		return _mats["vc"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	_mats["vc"] = m
	return m


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


func _mm(mesh: Mesh, count: int, parent: Node = null) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = vc_mat()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mmi)
	return mm


# ------------------------------------------------------------------ scenery

## Glitter sand: tiny flat sparkles over the beach and lawn that twinkle.
func _glitter() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26)
	glitter_mm = _mm(q, 420)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7070
	for i in glitter_mm.instance_count:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * (R - 1.0)
		var y := G + 0.04
		if rr > R - 8.0:
			y = lerpf(G, 1.0, (rr - (R - 8.0)) / 7.0) + 0.04
		var bs := Basis(Vector3.RIGHT, -PI * 0.5).rotated(Vector3.UP, rng.randf() * TAU)
		glitter_mm.set_instance_transform(i, Transform3D(bs, Vector3(cos(a) * rr, y, sin(a) * rr)))
		glitter_mm.set_instance_color(i, NEON[i % NEON.size()].lightened(0.3))


func _neon_palms() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.42
	ring.rings = 12
	ring.ring_segments = 6
	for i in 12:
		var a := i * TAU / 12.0 + 0.15
		var p := Vector3(cos(a), 0, sin(a)) * (R - 11.0) + Vector3(0, G, 0)
		if p.z < -26.0 and absf(p.x) < 20.0:
			continue   # keep the stage backdrop clear
		Toon.palm(self, p, 6.5, 0.0)
		var c: Color = NEON[i % NEON.size()]
		for k in 2:
			_mesh(ring, glow_mat(c if k == 0 else NEON[(i + 2) % NEON.size()]), p + Vector3(0, 0.5 + k * 0.7, 0))
		# a glowing ring of light on the ground round the trunk
		var halo := TorusMesh.new()
		halo.inner_radius = 1.3
		halo.outer_radius = 1.5
		halo.rings = 20
		halo.ring_segments = 4
		_mesh(halo, glow_mat(c), p + Vector3(0, 0.05, 0), Vector3(0, 0, 0)).scale = Vector3(1, 0.2, 1)


func _stage() -> void:
	var s := STAGE_C + Vector3(0, G, 0)
	Toon.solid_box(self, Vector3(22, STAGE_H, 10), Color("2b2238"), s + Vector3(0, STAGE_H * 0.5, 0))
	Toon.box(self, Vector3(22.2, 0.12, 10.2), Color("ffe14a"), s + Vector3(0, STAGE_H + 0.02, 0), Vector3.ZERO, false)
	Toon.box(self, Vector3(21.6, 0.05, 9.6), Color("4a2f6e"), s + Vector3(0, STAGE_H + 0.1, 0), Vector3.ZERO, false)
	# steps up at the front
	Toon.solid_box(self, Vector3(4, 0.5, 1.2), Color("4a2f6e"), s + Vector3(0, 0.25, 5.6))
	# backdrop + marquee
	Toon.solid_box(self, Vector3(24, 9, 0.6), Color("1e1530"), s + Vector3(0, 4.5, -5.3))
	var sun := CylinderMesh.new()
	sun.top_radius = 3.6
	sun.bottom_radius = 3.6
	sun.height = 0.1
	sun.radial_segments = 32
	_mesh(sun, glow_mat(Color("ff8a3d")), s + Vector3(0, 5.2, -4.95), Vector3(90, 0, 0))
	for k in 4:
		var stripe := BoxMesh.new()
		stripe.size = Vector3(7.4, 0.25, 0.12)
		_mesh(stripe, glow_mat(Color("1e1530")), s + Vector3(0, 3.0 + k * 0.7, -4.9))
	var marquee := Toon.sign_label(self, "SHIMMY ON THE SEAFOAM", s + Vector3(0, 8.0, -4.8), 120, Color("ffe14a"))
	marquee.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	marquee.outline_modulate = Color("b4206e")
	var sub := Toon.sign_label(self, "~ live tonight: THE DISCO DOLPHINS ~", s + Vector3(0, 7.0, -4.8), 64, Color("3ff0ff"))
	sub.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# chase bulbs round the backdrop's top edge
	var bulb := SphereMesh.new()
	bulb.radius = 0.16
	bulb.height = 0.32
	bulb.radial_segments = 8
	bulb.rings = 4
	bulbs_mm = _mm(bulb, 40)
	for i in 40:
		var x := -11.5 + i * (23.0 / 39.0)
		bulbs_mm.set_instance_transform(i, Transform3D(Basis(), s + Vector3(x, 8.85, -4.9)))
		bulbs_mm.set_instance_color(i, Color("ffe14a"))
	# speaker stacks (cones pulse on the kick)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.55
	cone.bottom_radius = 0.2
	cone.height = 0.2
	cone.radial_segments = 16
	for sx in [-1.0, 1.0]:
		for k in 3:
			var c := s + Vector3(sx * 13.5, 1.1 + k * 2.2 - 1.1 + STAGE_H * 0.0, -1.0)
			c.y = G + 1.1 + k * 2.2
			Toon.solid_box(self, Vector3(2.4, 2.1, 1.8), Color("15111e"), c)
			for cy in [-0.45, 0.5]:
				var sp := _mesh(cone, Toon.mat(Color("4a4458"), false), c + Vector3(0, cy, 0.92), Vector3(90, 0, 0))
				speakers.append(sp)
	# the band
	for i in 3:
		var m := Band.brother(i)
		m.position = s + Vector3((i - 1) * 4.2, STAGE_H + 0.1, 0.5)
		add_child(m)
		band.append(m)
	# mic stands
	for i in 3:
		var p := s + Vector3((i - 1) * 4.2, STAGE_H, 1.6)
		Toon.cyl(self, 0.03, 0.03, 1.8, Color("b9b9c9"), p + Vector3(0, 0.9, 0), Vector3.ZERO, false, 6)
	# the band can be chatted to from the front of the stage
	var bt := Talk.new()
	bt.island = self
	bt.what = "band"
	bt.prompt_text = "Talk: The Disco Dolphins"
	bt.position = s + Vector3(0, 0.3, 6.6)
	bt.interact_radius = 3.0
	add_child(bt)


func _dance_floor() -> void:
	var base := FLOOR_C + Vector3(0, G, 0)
	var span := FLOOR_N * TILE
	Toon.box(self, Vector3(span + 0.6, 0.14, span + 0.6), Color("1e1530"), base + Vector3(0, 0.04, 0), Vector3.ZERO, false)
	var tile := BoxMesh.new()
	tile.size = Vector3(TILE * 0.92, 0.08, TILE * 0.92)
	floor_mm = _mm(tile, FLOOR_N * FLOOR_N)
	for i in FLOOR_N * FLOOR_N:
		floor_mm.set_instance_transform(i, Transform3D(Basis(), tile_pos(i) - global_position_safe()))
		floor_mm.set_instance_color(i, NEON[i % NEON.size()])


func global_position_safe() -> Vector3:
	return global_position if is_inside_tree() else position


## World-space centre of floor tile i (row-major, FLOOR_N per row).
func tile_pos(i: int) -> Vector3:
	var x := (i % FLOOR_N - (FLOOR_N - 1) * 0.5) * TILE
	var z := (i / FLOOR_N - (FLOOR_N - 1) * 0.5) * TILE
	return global_position_safe() + FLOOR_C + Vector3(x, G + 0.13, z)


## Floor tile under a world point, or -1.
func tile_at(p: Vector3) -> int:
	var l := p - global_position_safe() - FLOOR_C
	var half := FLOOR_N * TILE * 0.5
	if absf(l.x) >= half or absf(l.z) >= half or l.y > G + 4.0 or l.y < G - 1.0:
		return -1
	var cx := int(floor((l.x + half) / TILE))
	var cz := int(floor((l.z + half) / TILE))
	return cz * FLOOR_N + cx


func _mirror_ball() -> void:
	var top := FLOOR_C + Vector3(0, G + 10.0, 0)
	# a truss arch over the floor holds the ball
	for sx in [-1.0, 1.0]:
		Toon.cyl(self, 0.18, 0.18, 10.4, Color("b9b9c9"), FLOOR_C + Vector3(sx * 6.8, G + 5.2, 0), Vector3.ZERO, true, 8)
	Toon.box(self, Vector3(14, 0.35, 0.35), Color("b9b9c9"), top + Vector3(0, 0.5, 0))
	Toon.cyl(self, 0.03, 0.03, 1.5, Color("6f6a7d"), top + Vector3(0, -0.2, 0), Vector3.ZERO, false, 4)
	ball = Node3D.new()
	ball.position = top + Vector3(0, -2.0, 0)
	add_child(ball)
	var sm := SphereMesh.new()
	sm.radius = 1.1
	sm.height = 2.2
	sm.radial_segments = 16
	sm.rings = 8
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("c9cde0")
	bm.metallic = 1.0
	bm.roughness = 0.12
	_mesh(sm, bm, Vector3.ZERO, Vector3.ZERO, ball)
	# mirror facets: little white squares that twinkle as it spins
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	var fm := _mm(q, 72, ball)
	for i in 72:
		var y := 1.0 - 2.0 * (float(i) + 0.5) / 72.0
		var rr := sqrt(1.0 - y * y)
		var a := i * 2.399963
		var n := Vector3(cos(a) * rr, y, sin(a) * rr)
		var bs := Basis.looking_at(-n, Vector3.UP if absf(y) < 0.95 else Vector3.RIGHT)
		fm.set_instance_transform(i, Transform3D(bs, n * 1.12))
		fm.set_instance_color(i, Color(1, 1, 1) if i % 3 else Color("bfe8ff"))
	# light beams from the ball (additive, very cheap)
	beams = Node3D.new()
	beams.position = ball.position
	add_child(beams)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 1.3
	cone.height = 9.0
	cone.radial_segments = 10
	cone.cap_top = false
	cone.cap_bottom = false
	for i in 6:
		var piv := Node3D.new()
		piv.rotation = Vector3(0.0, i * TAU / 6.0, 0.55)
		beams.add_child(piv)
		var m := glow_mat(NEON[i], 0.13).duplicate() as StandardMaterial3D
		beam_mats.append(m)
		_mesh(cone, m, Vector3(0, -4.5, 0), Vector3.ZERO, piv)


func _jukebox() -> void:
	var p := JUKE_POS + Vector3(0, G, 0)
	Toon.solid_box(self, Vector3(2.6, 3.0, 1.4), Color("8a2a3a"), p + Vector3(0, 1.5, 0))
	Toon.cyl(self, 1.3, 1.3, 1.4, Color("8a2a3a"), p + Vector3(0, 3.0, 0), Vector3(90, 0, 0))
	juke_mat = glow_mat(Color("ffe14a")).duplicate() as StandardMaterial3D
	var arch := TorusMesh.new()
	arch.inner_radius = 1.05
	arch.outer_radius = 1.25
	arch.rings = 24
	arch.ring_segments = 6
	_mesh(arch, juke_mat, p + Vector3(0, 3.0, 0.72), Vector3(90, 0, 0))
	var win := BoxMesh.new()
	win.size = Vector3(1.6, 0.9, 0.1)
	_mesh(win, glow_mat(Color("3ff0ff")), p + Vector3(0, 2.5, 0.72))
	for k in 3:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.18, 1.6, 0.1)
		_mesh(bar, glow_mat(NEON[k * 2]), p + Vector3(-0.8 + k * 0.8, 1.0, 0.72))
	var lbl := Toon.sign_label(self, "JUKEBOX", p + Vector3(0, 4.7, 0), 56, Color("ff4fb8"))
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	var jt := Talk.new()
	jt.island = self
	jt.what = "jukebox"
	jt.prompt_text = "Play: Giant Jukebox"
	jt.position = p + Vector3(0, 0.3, 1.4)
	jt.interact_radius = 2.8
	add_child(jt)


func _bandstand() -> void:
	var p := STAND_POS + Vector3(0, G, 0)
	Toon.land(self, 4.6, 4.4, G - 0.5, G + 0.6, Color("fbf8f2"), STAND_POS.x, STAND_POS.z, 20)
	for i in 6:
		var a := i * TAU / 6.0
		Toon.cyl(self, 0.14, 0.14, 3.2, Color("fbf8f2"), p + Vector3(cos(a) * 3.9, 2.2, sin(a) * 3.9), Vector3.ZERO, true, 8)
	# solid canopy: the camera boom stops at it instead of clipping into the outline hull
	Toon.solid(self, Toon.cyl_mesh(0.25, 5.0, 1.8, 12), Color("ff4fb8"), p + Vector3(0, 4.7, 0))
	Toon.ball(self, 0.4, Color("ffe14a"), p + Vector3(0, 5.8, 0))
	var bt := Toon.sign_label(self, "BANDSTAND", p + Vector3(0, 6.8, 0), 52, Color("fbf8f2"))
	bt.modulate = Color("ffe14a")
	var kinds := [["pig", Color("ffb3c4"), 0.65], ["goat", Color("f2e1c4"), 0.6], ["penguin", Color("2b2f45"), 0.6]]
	for i in 3:
		var a := PI * 0.3 + i * 0.7
		var k: Array = kinds[i]
		var an: Node3D = CM.animal(str(k[0]), k[1], float(k[2]), NEON[i * 2], {})
		an.position = p + Vector3(cos(a) * 1.8, 0.6, sin(a) * 1.8)
		an.rotation.y = atan2(cos(a), sin(a)) + PI * 0.3
		add_child(an)
		# a shiny brass horn each
		Toon.cyl(an, 0.03, 0.14, 0.45, Color("ffcf3a"), Vector3(0.0, 0.7, 0.35), Vector3(70, 0, 0), true, 8)
		trio.append([an, i * 0.7, an.position])


## Musical stepping stones: a rainbow path from the dock up to the dance floor.
func _stones() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.85
	disc.bottom_radius = 0.95
	disc.height = 0.24
	disc.radial_segments = 16
	for i in STONE_NOTES.size():
		var z := R - 16.0 - i * 2.4
		var x := sin(i * 0.8) * 3.0
		var lp := Vector3(x, G + 0.1, z)
		var m := glow_mat(NEON[i % NEON.size()]).duplicate() as StandardMaterial3D
		m.albedo_color = NEON[i % NEON.size()].darkened(0.35)
		var mi := _mesh(disc, m, lp)
		stones.append([mi, m, lp])
		stone_flash.append(0.0)
	var sl := Toon.sign_label(self, "~ step lightly ~", Vector3(5.0, G + 1.8, R - 14.0), 44, Color("3ff0ff"))
	sl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_note_player = AudioStreamPlayer3D.new()
	_note_player.bus = "SFX"
	_note_player.max_distance = 60.0
	_note_player.unit_size = 8.0
	add_child(_note_player)
	for m in STONE_NOTES:
		_note_streams.append(_bell_note(440.0 * pow(2.0, (m - 69) / 12.0)))


## A soft marimba-ish bell (sine + octave partial), 0.5 s.
static func _bell_note(f: float) -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.5)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var tt := float(i) / sr
		var env := minf(1.0, tt / 0.004) * exp(-tt * 7.0)
		var v := sin(TAU * f * tt) * 0.6 + sin(TAU * f * 2.0 * tt) * 0.25 * exp(-tt * 14.0) + sin(TAU * f * 3.01 * tt) * 0.1 * exp(-tt * 20.0)
		data.encode_s16(i * 2, int(clampf(v * env * 0.55, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.stereo = false
	w.data = data
	return w


func _fans() -> void:
	var kinds := [["frog", Color("6fcf4a"), 0.55], ["flamingo", Color("ff9ec4"), 0.5], ["hippo", Color("a99bc9"), 0.85], ["otter", Color("7a5230"), 0.55],
		["penguin", Color("2b2f45"), 0.6], ["capybara", Color("a8743f"), 0.7], ["pig", Color("ffb3c4"), 0.65], ["crab", Color("e8553a"), 0.55],
		["seal", Color("8d8a99"), 0.7], ["goat", Color("f2e1c4"), 0.6], ["turtle", Color("5aa05a"), 0.6], ["walrus", Color("a8743f"), 0.9]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var n := 0
	for i in 14:
		var k: Array = kinds[i % kinds.size()]
		var pos: Vector3
		if i < 6:
			# on the floor itself
			var tx := (i % 3 - 1) * 3.6 + rng.randf_range(-0.5, 0.5)
			var tz := (i / 3) * 4.0 - 2.0 + rng.randf_range(-0.5, 0.5)
			pos = FLOOR_C + Vector3(tx, G + 0.13, tz)
		else:
			# ring round the floor's edge
			var a := (i - 6) * TAU / 8.0 + 0.3
			pos = FLOOR_C + Vector3(cos(a) * 8.0, G, sin(a) * 8.0)
		var extras := {"sunglasses": NEON[i % NEON.size()]} if i % 3 == 0 else {}
		var an: Node3D = CM.animal(str(k[0]), k[1], float(k[2]), NEON[(i + 1) % NEON.size()], extras)
		an.position = pos
		an.rotation.y = atan2(STAGE_C.x - pos.x, STAGE_C.z - pos.z) + rng.randf_range(-0.4, 0.4)
		add_child(an)
		fans.append([an, rng.randf() * TAU, pos])
		n += 1
	for i in 3:
		var l := Toon.sign_label(self, "WOO!", Vector3.ZERO, 70, NEON[i])
		l.visible = false
		woo_labels.append(l)


func _folk() -> void:
	gus = world._npc(self, "Glitter Gus", {"species": "otter", "shirt": Color("ff4fb8"), "pants": Color("fbf8f2"), "hat": "none"}, FLOOR_C + Vector3(-7.8, G, 6.6), _talk_gus)
	gus.rotation.y = 0.6
	gus.important = not Game.flag("sq_disco_done")
	npcs.append(gus)
	npcs.append(world._npc(self, "Roxie Rollerhop", {"species": "rabbit", "shirt": Color("3ff0ff"), "pants": Color("b45cff")}, FLOOR_C + Vector3(9.5, G, 7.0), _talk_roxie))
	npcs.append(world._npc(self, "Duke Strutwell", {"species": "bird", "shirt": Color("fbf8f2"), "pants": Color("fbf8f2"), "hat": "none"}, JUKE_POS + Vector3(-3.0, G, 2.0), _talk_duke))
	npcs.append(world._npc(self, "Nana Boogie", {"skin": Color("e8b48a"), "hair": Color("eeeeee"), "hair_style": "bun", "shirt": Color("ffe14a"), "glasses": true}, STAND_POS + Vector3(6.0, G, 4.0), _talk_nana))


func _karaoke() -> void:
	_kl = CanvasLayer.new()
	_kl.layer = 5
	add_child(_kl)
	karaoke = KaraokeLabel.new()
	karaoke.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	karaoke.anchor_left = 0.0
	karaoke.anchor_right = 1.0
	karaoke.anchor_top = 0.78
	karaoke.anchor_bottom = 0.78
	karaoke.offset_top = -30
	karaoke.offset_bottom = 30
	karaoke.add_theme_font_size_override("font_size", 34)
	karaoke.add_theme_color_override("font_color", Color("ffe14a"))
	karaoke.add_theme_color_override("font_outline_color", Color("4a1050"))
	karaoke.add_theme_constant_override("outline_size", 10)
	karaoke.visible = false
	_kl.add_child(karaoke)


func _vocals() -> void:
	vox_notes = Vox.notes()
	vox_player = AudioStreamPlayer.new()
	vox_player.bus = "Music"
	vox_player.volume_db = -80.0
	add_child(vox_player)
	_vox_task = WorkerThreadPool.add_task(_vox_job, false, "beegee vocals")


func _vox_job() -> void:
	_vox_result = [Vox.render()]


func _exit_tree() -> void:
	if _vox_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_vox_task)
		_vox_task = -1
	if forcing and Music.force_track == "disco":
		Music.force_track = ""


## Keep the set going: force the disco while Wren is near (boat, night,
## dialog, minigame, anything), and lay the vocals over it in sync.
func _set_tick(delta: float, p) -> void:
	if _vox_task >= 0 and WorkerThreadPool.is_task_completed(_vox_task):
		WorkerThreadPool.wait_for_task_completion(_vox_task)
		_vox_task = -1
		if not _vox_result.is_empty():
			vox_stream = _vox_result[0]
			vox_player.stream = vox_stream
	var near: bool = p != null and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < SET_RANGE
	if near and Music.is_ready("disco"):
		if Music.force_track == "" or Music.force_track == "disco":
			Music.force_track = "disco"
			forcing = true
	elif forcing:
		if Music.force_track == "disco":
			Music.force_track = ""
		forcing = false
	# vocals ride on top of the disco, locked to its playback position
	var pos: float = Music.playback_position() if Music.track == "disco" else -1.0
	if vox_stream and pos >= 0.0:
		var lp := fmod(pos, vox_stream.get_length())
		if not vox_player.playing:
			vox_player.play(lp)
		elif absf(vox_player.get_playback_position() - lp) > 0.09 and absf(vox_player.get_playback_position() - lp) < vox_stream.get_length() - 0.09:
			vox_player.seek(lp)
		var d: float = p.global_position.distance_to(global_position + STAGE_C) if p else 999.0
		var want: float = Music.BASE_DB + 1.0 - clampf((d - 20.0) / 70.0, 0.0, 1.0) * 30.0
		vox_player.volume_db = move_toward(vox_player.volume_db, want, delta * 30.0)
	elif vox_player.playing:
		vox_player.volume_db = move_toward(vox_player.volume_db, -80.0, delta * 60.0)
		if vox_player.volume_db <= -79.0:
			vox_player.stop()


# ------------------------------------------------------------------ talk

func _talk_gus() -> void:
	if gt_on:
		await Game.say([["Glitter Gus", "Eyes on the floor, friend! Hit the GOLD tile!"]])
		return
	if Game.flag("sq_disco_done"):
		var c0: int = await Game.ask("Glitter Gus", "Back for an encore? Just for the glory this time!", ["Play Glow Tiles", "Maybe later"])
		if c0 == 0:
			start_glow_tiles()
		return
	await Game.say([
		["Glitter Gus", "Welcome to Dolphin Disco Isle, the shiniest rock in the sea! I'm Gus. I polish the glitter."],
		["Glitter Gus", "Fancy a go at Glow Tiles? A tile lights up GOLD. Step on it before it fades. Seven out of ten wins a prize!"],
	])
	Story.start_quest("disco")
	var c: int = await Game.ask("Glitter Gus", "Ready to boogie?", ["Let's dance!", "Maybe later"])
	if c == 0:
		start_glow_tiles()


func _talk_roxie() -> void:
	await Game.say([["Roxie Rollerhop", "I came for ONE song. That was four years ago. I live on the dance floor now. I have a little bed there."]])


func _talk_duke() -> void:
	await Game.say([["Duke Strutwell", "You can tell by the way I strut that I'm... a pigeon. Very proud pigeon. Watch the tail feathers."], ["Duke Strutwell", "Psst. Jump on the dance floor. The crowd LOVES a jumper."]])


func _talk_nana() -> void:
	await Game.say([["Nana Boogie", "Back in my day we danced till the tide came in. Then we danced IN the tide."], ["Nana Boogie", "Those stepping stones by the dock sing when you hop on them. Play me a tune, dearie!"]])


func _talk_band() -> void:
	await Game.say([
		["Splash", "Hey there, little sailor! Welcome to the show. We've been flipping on this stage since the sea was a puddle."],
		["Finn", "Every wave out there's got a rhythm. I just play it on the keytar. Beep boop, baby."],
		["Bubbles", "And I hold it all together with the bass. Nobody claps for the bass. ...You clapped! She clapped, fellas! Eee-eee!"],
		["Splash", "Get on that floor and shine, kid. Everyone shines here."],
	])
	for m in band:
		CM.emote(m, "laugh")


func _talk_jukebox() -> void:
	pattern = (pattern + 1) % 4
	var names := ["Rainbow Wave", "Checkerboard", "Starburst", "Sparkle Rain"]
	_play_note(STONE_NOTES.size() - 1, global_position + JUKE_POS)
	Game.hud.toast("Jukebox: dance floor set to \"%s\"!" % names[pattern], 2.5)
	cheer = 1.5


# ------------------------------------------------------------------ Glow Tiles

func start_glow_tiles() -> void:
	gt_on = true
	gt_round = 0
	gt_hits = 0
	_gt_next()
	MG.start("Glow Tiles", "Step on the GOLD tile before it fades! %d of %d to win." % [GT_NEED, GT_ROUNDS], [["move", "Dance"]])


func _gt_next() -> void:
	if gt_round >= GT_ROUNDS:
		_gt_end()
		return
	gt_round += 1
	var nl := randi() % (FLOOR_N * FLOOR_N)
	if nl == gt_lit:
		nl = (nl + 9) % (FLOOR_N * FLOOR_N)
	gt_lit = nl
	gt_left = lerpf(3.2, 1.9, float(gt_round) / GT_ROUNDS)
	MG.score("Glow Tiles  %d/%d   hits %d" % [gt_round, GT_ROUNDS, gt_hits])


func _gt_tick(delta: float) -> void:
	var p = Game.player
	if p and tile_at(p.global_position) == gt_lit:
		gt_hits += 1
		_play_note(gt_hits % STONE_NOTES.size(), p.global_position)
		cheer = 0.8
		_gt_next()
		return
	gt_left -= delta
	if gt_left <= 0.0:
		_gt_next()


func _gt_end() -> void:
	gt_on = false
	gt_lit = -1
	MG.score("")
	var best0 := int(Game.flags.get("gt_best", 0))
	if gt_hits > best0:
		Game.flags["gt_best"] = gt_hits
	var first_win := gt_hits >= GT_NEED and not Game.flag("sq_disco_done")
	if gt_hits >= GT_NEED:
		cheer = 3.0
		for m in band:
			CM.emote(m, "laugh")
		if not Game.flag("sq_disco_done"):
			await Game.say([["Glitter Gus", "%d out of %d! You're a DISCO DYNAMO! The whole island felt that!" % [gt_hits, GT_ROUNDS]], ["Glitter Gus", "Here, take this. Found it in the glitter. It's not glitter. It's better."]])
			Story.finish_quest("disco")
			gus.important = false
			await Story.give_shard("disco")
		else:
			await Game.say([["Glitter Gus", "%d out of %d! Still got it!" % [gt_hits, GT_ROUNDS]]])
	else:
		await Game.say([["Glitter Gus", "%d out of %d. So close! The floor believes in you. Talk to me to try again." % [gt_hits, GT_ROUNDS]]])
	if await MG.results("Glow Tiles", {"score": "%d / %d tiles" % [gt_hits, GT_ROUNDS], "best": "%d / %d" % [maxi(best0, gt_hits), GT_ROUNDS],
			"new_best": gt_hits > best0 and best0 > 0, "reward": "Gem Shard" if first_win else "", "won": gt_hits >= GT_NEED}):
		start_glow_tiles()


# ------------------------------------------------------------------ runtime

func _process(delta: float) -> void:
	t += delta
	if Music.track == "disco":
		if _last_track != "disco":
			song_t = 0.0
		song_t += delta
		var pp: float = Music.playback_position()
		if pp >= 0.0:
			song_t = pp
	_last_track = Music.track
	_set_tick(delta, Game.player)
	var p = Game.player
	if p != null and not _hooked and p.has_signal("move_performed"):
		_hooked = true
		p.move_performed.connect(_on_move)
	if gt_on:
		_gt_tick(delta)
	# karaoke subtitles while the band plays and Wren is near the stage
	var near_stage: bool = p != null and p.global_position.distance_to(global_position + STAGE_C) < 55.0
	var line := Song.lyric_at(song_t) if Music.track == "disco" else ""
	if Music.track == "disco" and (line == "" or line == "~ ~ ~"):
		# no lyrics written yet: show the wordless falsetto syllables in time
		line = Vox.syllables_at(song_t * Song.BPM / 60.0, vox_notes)
	karaoke_on = near_stage and line != "" and not (Game.hud and Game.hud.dialog_active)
	karaoke.visible = karaoke_on and not get_tree().paused
	if karaoke_on:
		karaoke.text = "♪  " + line + "  ♪"
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > ANIM_DIST + R:
		return
	_animate(delta, p)


func _beat() -> float:
	return (song_t if Music.track == "disco" else t) * Song.BPM / 60.0


func _animate(delta: float, p) -> void:
	var bt := _beat()
	var ph := fmod(bt, 1.0)
	var kick := pow(1.0 - ph, 3.0)
	cheer = maxf(0.0, cheer - delta)
	# --- floor
	var lit := gt_lit if gt_on else -1
	for i in FLOOR_N * FLOOR_N:
		var x := i % FLOOR_N
		var z := i / FLOOR_N
		var c: Color
		match pattern:
			0:
				c = NEON[int(floor(bt * 0.5 + x * 0.5 + z * 0.25)) % NEON.size()]
			1:
				c = NEON[(x + z + int(bt)) % 2 * 2 + int(bt / 4.0) % 2]
			2:
				var dd := Vector2(x - 3.5, z - 3.5).length()
				c = NEON[int(floor(dd - bt * 2.0 + 100.0)) % NEON.size()]
			_:
				c = NEON[(i * 7 + int(bt * 2.0)) % NEON.size()]
		var on := 0.78 + 0.22 * kick
		if lit >= 0:
			on = 0.25
			if i == lit:
				c = Color("ffd23f")
				on = 1.0 + 0.3 * sin(t * 20.0)
		elif cheer > 0.0:
			on = 1.0
		floor_mm.set_instance_color(i, Color(c.r * on, c.g * on, c.b * on))
	# --- glitter twinkle (a slice per frame)
	var gn := glitter_mm.instance_count
	var base := int(t * 60.0) * 23
	for k in 24:
		var gi := (base + k * 17) % gn
		var tw := 0.4 + 0.6 * absf(sin(t * 3.0 + gi))
		var gc: Color = NEON[gi % NEON.size()].lightened(0.3)
		glitter_mm.set_instance_color(gi, Color(gc.r * tw, gc.g * tw, gc.b * tw))
	# --- bulbs chase
	for i in bulbs_mm.instance_count:
		var onb := (i + int(bt * 4.0)) % 4 == 0
		bulbs_mm.set_instance_color(i, Color("fff6c0") if onb else Color("8a5a10"))
	# --- mirror ball + beams
	ball.rotation.y += delta * 0.6
	beams.rotation.y -= delta * 0.4
	for i in beam_mats.size():
		var bc: Color = NEON[(i + int(bt / 2.0)) % NEON.size()]
		(beam_mats[i] as StandardMaterial3D).albedo_color = Color(bc.r, bc.g, bc.b, 0.08 + 0.08 * kick)
	# --- speakers pulse
	for sp in speakers:
		(sp as Node3D).scale = Vector3.ONE * (1.0 + 0.12 * kick)
	# --- jukebox arch hue
	juke_mat.albedo_color = Color.from_hsv(fmod(t * 0.15, 1.0), 0.7, 1.0)
	# --- the band
	var playing := Music.track == "disco"
	for i in band.size():
		var m: Node3D = band[i]
		var body: Node3D = m.get_node("Body")
		var sw := sin(bt * PI + i * 0.6)
		body.rotation.z = sw * (0.09 if playing else 0.03)
		body.position.y = absf(sin(bt * PI)) * (0.05 if playing else 0.01)
		var arm: Node3D = body.get_node("ArmR")
		var point := playing and int(bt / 4.0 + i) % 4 == 0 and i != 2
		var target := -2.6 if point else (-1.25 if i != 2 else -0.6)
		arm.rotation.z = lerpf(arm.rotation.z, target if not point else 2.6, 1.0 - exp(-8.0 * delta))
		arm.rotation.x = lerpf(arm.rotation.x, 0.0 if point else -1.1, 1.0 - exp(-8.0 * delta))
		# singing: mouth open on each note, head (body) tips back on long notes
		var nt: Array = Vox.note_at(bt, vox_notes) if playing else []
		if sung.size() < band.size():
			sung.resize(band.size())
		sung[i] = nt
		var mo: Node3D = m.get_meta("mouth") if m.has_meta("mouth") else null
		if mo:
			var into: float = fmod(bt, float(Song.BARS * Song.BPB)) - (float(nt[0]) if not nt.is_empty() else 0.0)
			mo.visible = not nt.is_empty() and (float(nt[1]) >= 1.0 or into < float(nt[1]) * 0.8)
		var long_note: bool = not nt.is_empty() and float(nt[1]) >= 1.5
		body.rotation.x = lerpf(body.rotation.x, -0.2 if long_note else 0.0, 1.0 - exp(-5.0 * delta))
	# --- fans: bop on the beat, hop when cheering, face Wren when she's on the floor
	var wren_on := p != null and tile_at(p.global_position) >= 0
	for f in fans:
		var an: Node3D = f[0]
		var phs: float = f[1]
		var bp: Vector3 = f[2]
		var hop := absf(sin(bt * PI + phs * 0.3)) * 0.18
		if cheer > 0.0:
			hop = absf(sin(t * 9.0 + phs)) * 0.7
		an.position = bp + Vector3(0, hop, 0)
		an.rotation.z = sin(bt * PI + phs) * 0.12
		if wren_on and an.position.distance_to(p.global_position - global_position) < 9.0:
			var to: Vector3 = p.global_position - an.global_position
			an.rotation.y = lerp_angle(an.rotation.y, atan2(to.x, to.z), 1.0 - exp(-4.0 * delta))
	for tr in trio:
		var an2: Node3D = tr[0]
		an2.position = (tr[2] as Vector3) + Vector3(0, absf(sin(bt * PI + float(tr[1]))) * 0.1, 0)
		an2.rotation.x = sin(bt * PI * 0.5 + float(tr[1])) * 0.12
	for l in woo_labels:
		var lb: Label3D = l
		if lb.visible:
			lb.position.y += delta * 1.2
			lb.modulate.a -= delta * 0.8
			if lb.modulate.a <= 0.0:
				lb.visible = false
	# --- stepping stones
	_stone_tick(delta, p)


func _stone_tick(delta: float, p) -> void:
	var on := -1
	if p != null:
		var lp: Vector3 = p.global_position - global_position
		for i in stones.size():
			var sp: Vector3 = stones[i][2]
			if Vector2(lp.x - sp.x, lp.z - sp.z).length() < 0.95 and absf(lp.y - sp.y) < 0.8:
				on = i
				break
	if on != _stone_on and on >= 0:
		_play_note(on, p.global_position)
		stone_flash[on] = 1.0
	_stone_on = on
	for i in stones.size():
		stone_flash[i] = maxf(0.0, float(stone_flash[i]) - delta * 2.0)
		var m: StandardMaterial3D = stones[i][1]
		var c: Color = NEON[i % NEON.size()]
		m.albedo_color = c.darkened(0.35).lerp(Color.WHITE, float(stone_flash[i]) * 0.6)


func _play_note(i: int, at: Vector3) -> void:
	if _note_streams.is_empty():
		return
	_note_player.stream = _note_streams[clampi(i, 0, _note_streams.size() - 1)]
	_note_player.global_position = at
	_note_player.play()


func _on_move(move: String) -> void:
	var p = Game.player
	if p == null or tile_at(p.global_position) < 0:
		return
	if not (move.begins_with("jump") or move in ["backflip", "sideflip", "long_jump", "ground_pound", "spin"]):
		return
	floor_jumps += 1
	cheer = 1.6
	for m in band:
		if randf() < 0.5:
			CM.emote(m, "laugh")
	var near: Array = []
	for f in fans:
		if (f[0] as Node3D).global_position.distance_to(p.global_position) < 10.0:
			near.append(f[0])
	for k in mini(2, near.size()):
		CM.emote(near[k], "surprise")
	var lb: Label3D = woo_labels[floor_jumps % woo_labels.size()]
	var src: Node3D = near.pick_random() if not near.is_empty() else fans[0][0]
	lb.text = ["WOO!", "YEAH!", "GROOVY!", "SHINE ON!", "DISCO!"].pick_random()
	lb.position = src.position + Vector3(0, 2.0, 0)
	lb.modulate.a = 1.0
	lb.visible = true


func debug_views() -> Array:
	var c := global_position
	var out: Array = []
	var vs := [
		["60_beegee_stage", FLOOR_C + Vector3(2, G + 0.3, 8), STAGE_C + Vector3(0, G + 3.0, 0), 11.0],
		["61_beegee_band", STAGE_C + Vector3(0, G + 0.3, 9), STAGE_C + Vector3(0, G + 2.4, 0), 11.0],
		["68_beegee_closeup", STAGE_C + Vector3(-1.4, G + STAGE_H + 0.4, 4.2), STAGE_C + Vector3(-4.2, G + STAGE_H + 2.2, 0.5), 11.0],
		["69_beegee_closeup2", STAGE_C + Vector3(6.4, G + STAGE_H + 0.4, 4.0), STAGE_C + Vector3(2.6, G + STAGE_H + 2.2, 0.5), 11.0],
		["62_beegee_floor", FLOOR_C + Vector3(-9, G + 0.3, 10), FLOOR_C + Vector3(0, G, 0), 22.0],
		["63_beegee_jukebox", JUKE_POS + Vector3(-1.5, G + 0.3, 7), JUKE_POS + Vector3(0, G + 2, 0), 11.0],
		["64_beegee_stones", Vector3(-4, G + 0.3, R - 4.0), Vector3(0, G, R - 26.0), 11.0],
		["65_beegee_bandstand", STAND_POS + Vector3(6, G + 0.3, 9), STAND_POS + Vector3(0, G + 2, 0), 11.0],
		["66_beegee_night", FLOOR_C + Vector3(-9, G + 0.3, 10), FLOOR_C + Vector3(0, G, -8), 22.5],
	]
	for v in vs:
		var pos: Vector3 = c + (v[1] as Vector3)
		var look: Vector3 = c + (v[2] as Vector3) - pos
		out.append({"name": str(v[0]), "pos": pos, "yaw": atan2(-look.x, -look.z), "pitch": -0.15, "face": atan2(look.x, look.z), "time": float(v[3])})
	out.append_array(pearls.debug_views())
	out.append({"name": "67_beegee_sea", "boat": true, "pos": c + Vector3(60, 0, 95), "yaw": atan2(-60.0, -95.0), "pitch": -0.05})
	return out


## Karaoke line: hides itself while the game is paused (pause menu).
class KaraokeLabel extends Label:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_d: float) -> void:
		if get_tree().paused and visible:
			visible = false


## A talk/use spot that isn't a person (the band at the stage front, the jukebox).
class Talk extends Node3D:
	var island
	var what := ""
	var prompt_text := ""
	var interact_radius := 2.8

	func _ready() -> void:
		add_to_group("interactable")

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if what == "band":
			island._talk_band()
		else:
			island._talk_jukebox()
