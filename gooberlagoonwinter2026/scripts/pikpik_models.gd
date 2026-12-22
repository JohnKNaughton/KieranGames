extends RefCounted
## Pikpik Island looks: Pikpiks, sprouts, Pods, cursors, sounds. CORE (agent P).
## Everything is baked vertex-colour meshes (gfx_mesh / char_models kit); units
## are drawn by MultiMesh (pikpik_squad.gd): one body mesh per type, one shared
## face, one sprout mesh per type, one shared ground disc.
## Each type has its own silhouette: Toasty a flame tuft, Soggy a wide lily-pad
## hat, Zippy a tall coiled fern.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")

const TYPES := ["toasty", "soggy", "zippy"]
const COLORS := {"toasty": Color("ff6f4e"), "soggy": Color("1fb8a8"), "zippy": Color("9a5cf0")}
const NAMES := {"toasty": "Toasty", "soggy": "Soggy", "zippy": "Zippy"}
const PLURALS := {"toasty": "Toasties", "soggy": "Soggies", "zippy": "Zippies"}
## Body proportions (the shared face is scaled along with them).
const SHAPE := {"toasty": Vector3(1.0, 1.0, 1.0), "soggy": Vector3(1.14, 0.9, 1.14), "zippy": Vector3(0.88, 1.14, 0.88)}
const CREAM := Color("fff3dc")
const HEAD := Vector3(0, 0.5, 0)      # the turnip: centre of its round top half
const HEAD_R := 0.37

static var _cache := {}
static var _sounds := {}


# ------------------------------------------------------------------ Pikpiks

static func body_mesh(type: String) -> ArrayMesh:
	var key := "body_" + type
	if _cache.has(key):
		return _cache[key]
	var b := GM.begin()
	var c: Color = COLORS[type]
	# turnip: cream below, colour on top, a little root at the back
	CM.ball(b, HEAD_R * 0.97, CREAM, Vector3(0, 0.4, 0), Vector3(1.0, 0.88, 1.0), Vector3.ZERO, 12)
	CM.ball(b, HEAD_R, c, HEAD, Vector3(1.0, 0.86, 1.0), Vector3.ZERO, 14)
	CM.cyl(b, 0.005, 0.08, 0.26, CREAM.darkened(0.1), Vector3(0, 0.22, -0.34), Vector3(-115, 0, 0), 6)
	# stubby legs and mitts
	for s in [-1.0, 1.0]:
		CM.ball(b, 0.12, c.darkened(0.35), Vector3(0.16 * s, 0.09, 0.05), Vector3(1.0, 0.8, 1.35), Vector3.ZERO, 8)
		CM.ball(b, 0.085, c.lightened(0.1), Vector3(0.38 * s, 0.4, 0.1), Vector3.ONE, Vector3.ZERO, 8)
	_topper(b, type, 0.8)
	var m := GM.commit(b)
	_cache[key] = m
	return m


## The type's headgear, from height y up (also what pokes out of the ground).
static func _topper(b: Dictionary, type: String, y: float) -> void:
	match type:
		"toasty":
			# a flame tuft: one big tongue, two small, warm yellow core
			CM.cyl(b, 0.0, 0.2, 0.5, Color("ff9b2e"), Vector3(0, y + 0.2, -0.02), Vector3(-8, 0, 0), 8)
			CM.cyl(b, 0.0, 0.13, 0.34, Color("e8402a"), Vector3(0.17, y + 0.08, 0), Vector3(0, 0, -32), 7)
			CM.cyl(b, 0.0, 0.13, 0.34, Color("e8402a"), Vector3(-0.17, y + 0.08, 0), Vector3(0, 0, 32), 7)
			CM.cyl(b, 0.0, 0.1, 0.3, Color("ffe06a"), Vector3(0, y + 0.12, 0.1), Vector3(6, 0, 0), 7)
		"soggy":
			# a wide lily-pad hat with a notch, and a pink bud
			# one pad (one ink line round it), its light top a flat fan with no
			# ink of its own, and the notch at the back
			var g := Color("35d6b4")
			CM.cyl(b, 0.38, 0.33, 0.1, g.darkened(0.25), Vector3(0, y + 0.03, 0), Vector3(-6, 0, 0), 16)
			var tb := Basis.from_euler(Vector3(deg_to_rad(-6.0), 0, 0))
			var ctr := Vector3(0, y + 0.03, 0) + tb * Vector3(0, 0.052, 0)
			var up := tb * Vector3.UP
			for i in 16:
				if i == 7 or i == 8:
					continue
				var a0 := TAU * i / 16.0
				var a1 := TAU * (i + 1) / 16.0
				GM.tri(b, ctr, ctr + tb * Vector3(sin(a1) * 0.31, 0, cos(a1) * 0.31), ctr + tb * Vector3(sin(a0) * 0.31, 0, cos(a0) * 0.31), g.lightened(0.2), up)
			CM.ball(b, 0.12, Color("ff9ec4"), Vector3(0, y + 0.12, 0), Vector3(1, 1.25, 1), Vector3.ZERO, 8)
		_:
			# a springy fern: three shrinking coils and a curled tip
			var v := Color("6fcf57")
			CM.torus(b, 0.1, 0.17, v.darkened(0.15), Vector3(0, y + 0.02, 0), Vector3(10, 0, 0))
			CM.torus(b, 0.075, 0.14, v, Vector3(0, y + 0.15, 0.01), Vector3(-10, 0, 0))
			CM.cyl(b, 0.03, 0.055, 0.5, v, Vector3(0, y + 0.36, 0), Vector3(-8, 0, 0), 6)
			CM.ball(b, 0.11, Color("ffe94d"), Vector3(0, y + 0.63, 0.02), Vector3.ONE, Vector3.ZERO, 8)
			for s in [-1.0, 1.0]:
				CM.ball(b, 0.15, v.lightened(0.15), Vector3(0.18 * s, y + 0.44, 0), Vector3(1.3, 0.3, 0.6), Vector3(0, 0, 35.0 * s), 8)


## One face for everybody (flat, no ink): two big eyes, blush, a tiny smile.
static func face_mesh() -> ArrayMesh:
	if _cache.has("face"):
		return _cache["face"]
	var b := GM.begin()
	var hs := Vector3(1.0, 0.86, 1.0)
	for s in [-1.0, 1.0]:
		var e: Array = CM.surf(HEAD, HEAD_R, hs, 0.4 * s, 0.06)
		_spot(b, e[0], e[1], 0.135, 0.175, CM.INK, 0.012)
		_spot(b, e[0], e[1], 0.118, 0.158, CM.WHITE, 0.016)
		_spot(b, e[0], e[1], 0.082, 0.118, Color("33202a"), 0.02, Vector2(-0.018 * s, -0.012))
		_spot(b, e[0], e[1], 0.034, 0.04, CM.WHITE, 0.024, Vector2(0.018, 0.045))
		var bl: Array = CM.surf(HEAD, HEAD_R, hs, 0.8 * s, -0.36)
		_spot(b, bl[0], bl[1], 0.06, 0.04, Color("ff9aa5"), 0.032)
	var m: Array = CM.surf(HEAD, HEAD_R, hs, 0.0, -0.3)
	_spot(b, m[0], m[1], 0.065, 0.06, Color("6b2d35"), 0.034, Vector2(0, 0.02), true)
	var am := GM.commit(b)
	_cache["face"] = am
	return am


## A flat 12-sided sticker at p facing n (half sizes w/h). Cheap: 12 triangles.
static func _spot(b: Dictionary, p: Vector3, n: Vector3, w: float, h: float, c: Color, lift: float, off := Vector2.ZERO, half := false) -> void:
	var x := Vector3.UP.cross(n).normalized()
	var y := n.cross(x).normalized()
	var o := p + n * lift + x * off.x + y * off.y
	for i in range(6 if half else 0, 12):      # half: a smile
		var a0 := TAU * float(i) / 12.0
		var a1 := TAU * float(i + 1) / 12.0
		GM.tri(b, o, o + x * cos(a1) * w + y * sin(a1) * h, o + x * cos(a0) * w + y * sin(a0) * h, c, n)


## A sprout: the topper peeking out of a little earth mound with two leaves.
static func sprout_mesh(type: String) -> ArrayMesh:
	var key := "sprout_" + type
	if _cache.has(key):
		return _cache[key]
	var b := GM.begin()
	CM.ball(b, 0.34, Color("8a5f3c"), Vector3(0, 0.0, 0), Vector3(1, 0.35, 1), Vector3.ZERO, 10)
	for s in [-1.0, 1.0]:
		CM.ball(b, 0.2, Color("7ed957"), Vector3(0.24 * s, 0.22, 0), Vector3(1.2, 0.25, 0.6), Vector3(0, 0, 32.0 * s), 8)
	_topper(b, type, 0.16)
	var m := GM.commit(b)
	_cache[key] = m
	return m


static func disc_mesh() -> Mesh:
	if not _cache.has("disc"):
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		_cache["disc"] = q
	return _cache["disc"]


## Soft round blob (shadow / squad colour), coloured per instance.
static func disc_mat() -> StandardMaterial3D:
	if not _cache.has("disc_mat"):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.62, 0.8, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = t
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.render_priority = -1
		_cache["disc_mat"] = m
	return _cache["disc_mat"]


# ------------------------------------------------------------------ Pods

## A Pod (the Pikpiks' home): a chubby striped gourd house on three root feet,
## with a round door and the type's own topper. About 4 m tall, feet at y 0,
## solid (layer 1, radius 1.3). The island puts it in `pods[type]`.
static func pod(parent: Node3D, type: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Pod_" + type
	n.position = at
	parent.add_child(n)
	var c: Color = COLORS[type]
	var b := GM.begin()
	for i in 3:
		var a := TAU * (float(i) + 0.5) / 3.0
		CM.cyl(b, 0.2, 0.34, 0.9, Color("9c7148"), Vector3(sin(a) * 0.85, 0.35, cos(a) * 0.85), Vector3(cos(a) * -22.0, 0, sin(a) * 22.0), 9)
	# ribbed gourd: eight plump segments
	for i in 8:
		var a := TAU * float(i) / 8.0
		CM.ball(b, 0.85, c if i % 2 == 0 else c.lerp(CREAM, 0.55), Vector3(sin(a) * 0.55, 1.75, cos(a) * 0.55), Vector3(0.95, 1.22, 0.95), Vector3.ZERO, 12)
	CM.cyl(b, 0.2, 0.3, 0.35, Color("6b8f3a"), Vector3(0, 2.85, 0), Vector3.ZERO, 10)
	# round door
	CM.cyl(b, 0.52, 0.52, 0.16, Color("9c7148"), Vector3(0, 1.35, 1.32), Vector3(90, 0, 0), 18)
	CM.cyl(b, 0.4, 0.4, 0.2, Color("3a2418"), Vector3(0, 1.35, 1.34), Vector3(90, 0, 0), 18)
	var tb := GM.begin()
	_topper(tb, type, 0.0)
	CM.commit(n, b)
	var top := CM.commit(n, tb, "body", "Topper")
	top.position = Vector3(0, 2.95, 0)
	top.scale = Vector3.ONE * 2.2
	top.material_override = _topper_mat()   # scaled up 2.2x: the ink would be too
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("no_climb", true)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.3
	sh.height = 3.0
	cs.shape = sh
	cs.position.y = 1.5
	body.add_child(cs)
	n.add_child(body)
	return n


## The body material with its ink hull thinned to match a 2.2x scale.
static func _topper_mat() -> StandardMaterial3D:
	if _cache.has("topper_mat"):
		return _cache["topper_mat"]
	var m := GM.vmat(true).duplicate() as StandardMaterial3D
	var o := (m.next_pass as StandardMaterial3D).duplicate() as StandardMaterial3D
	o.grow_amount = o.grow_amount / 2.2
	m.next_pass = o
	_cache["topper_mat"] = m
	return m


# ------------------------------------------------------------------ cursors

static func flat_mat(c: Color, over := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if over:
		m.no_depth_test = true
		m.render_priority = 8
	return m


## Flat ring, radius 1, lying on the ground (scale it), `w` = band width,
## `gaps` > 0 = dashed.
static func ring_mesh(w: float, gaps := 0) -> ArrayMesh:
	var key := "ring%.3f_%d" % [w, gaps]
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 64
	for i in seg:
		if gaps > 0 and (i * gaps * 2 / seg) % 2 == 1:
			continue
		var a0 := TAU * float(i) / seg
		var a1 := TAU * float(i + 1) / seg
		var o0 := Vector3(sin(a0), 0, cos(a0))
		var o1 := Vector3(sin(a1), 0, cos(a1))
		for v in [o0, o1, o1 * (1.0 - w), o0, o1 * (1.0 - w), o0 * (1.0 - w)]:
			st.add_vertex(v)
	var m := st.commit()
	_cache[key] = m
	return m


# ------------------------------------------------------------------ sounds

const SR := 22050
const SOUNDS := ["throw0", "throw1", "throw2", "yip", "pluck", "lose", "bash", "heave", "cheer", "whistle", "nope"]


## Synthesises one missing sound; false when all are ready (call once a frame).
static func warm_sound() -> bool:
	for n in SOUNDS:
		if not _sounds.has(n):
			_sounds[n] = _make(n)
			return true
	return false


static func sound(n: String) -> AudioStreamWAV:
	if not _sounds.has(n):
		_sounds[n] = _make(n)
	return _sounds[n]


static func play(n: String, db := -4.0, jitter := 0.1) -> void:
	Sfx.play_ex(sound(n), "SFX", jitter, db)


static func play_at(n: String, pos: Vector3, db := 0.0, jitter := 0.14) -> void:
	if Sfx.ambience != null:
		Sfx.ambience.play3d(sound(n), pos, db, jitter)
	else:
		play(n, db - 4.0, jitter)


static func _make(n: String) -> AudioStreamWAV:
	match n:
		"throw0": return _tones([[0.0, 0.15, 360.0, 640.0, 0.7], [0.03, 0.12, 720.0, 1250.0, 0.2]], 0.22)
		"throw1": return _tones([[0.0, 0.17, 300.0, 520.0, 0.7], [0.02, 0.14, 620.0, 1010.0, 0.2]], 0.24)
		"throw2": return _tones([[0.0, 0.13, 520.0, 980.0, 0.6], [0.04, 0.12, 1050.0, 1900.0, 0.2]], 0.22)
		"yip": return _tones([[0.0, 0.07, 780.0, 1080.0, 0.6], [0.08, 0.09, 1000.0, 1350.0, 0.5]], 0.2)
		"pluck": return _tones([[0.0, 0.06, 240.0, 900.0, 0.8], [0.07, 0.12, 760.0, 1180.0, 0.5]], 0.24, 0.12)
		"lose": return _tones([[0.0, 0.38, 900.0, 330.0, 0.5], [0.05, 0.36, 1360.0, 500.0, 0.2]], 0.5)
		"bash": return _tones([[0.0, 0.08, 210.0, 90.0, 0.8]], 0.12, 0.3)
		"heave": return _tones([[0.0, 0.1, 330.0, 420.0, 0.6], [0.14, 0.12, 440.0, 350.0, 0.6]], 0.3)
		"cheer": return _tones([[0.0, 0.12, 660.0, 700.0, 0.5], [0.1, 0.12, 830.0, 880.0, 0.5], [0.2, 0.26, 990.0, 1100.0, 0.5], [0.22, 0.24, 1320.0, 1400.0, 0.25]], 0.55)
		"nope": return _tones([[0.0, 0.09, 260.0, 240.0, 0.6], [0.11, 0.13, 200.0, 180.0, 0.6]], 0.28)
	# whistle: a loop, two wooden-flute notes warbling
	var n_s := int(SR * 0.36)
	var d := PackedByteArray()
	d.resize(n_s * 2)
	var ph := 0.0
	for i in n_s:
		var t := float(i) / SR
		var w := 0.5 + 0.5 * sin(TAU * t / 0.12)
		ph += lerpf(988.0, 1319.0, smoothstep(0.3, 0.7, w)) / SR
		var s := sin(TAU * ph) * 0.4 + sin(TAU * ph * 2.0) * 0.07 + sin(TAU * ph * 3.0) * 0.03
		d.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 24000.0))
	var wv := _wav(d)
	wv.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wv.loop_end = n_s
	return wv


## parts: [start, dur, f0, f1, amp]; noise = breath amount at the start
static func _tones(parts: Array, dur: float, noise := 0.03) -> AudioStreamWAV:
	var n_s := int(SR * dur)
	var f := PackedFloat32Array()
	f.resize(n_s)
	for p in parts:
		var i0 := int(float(p[0]) * SR)
		var n := int(float(p[1]) * SR)
		var ph := 0.0
		for k in n:
			if i0 + k >= n_s:
				break
			var u := float(k) / n
			ph += lerpf(float(p[2]), float(p[3]), u) / SR
			var e := minf(1.0, u * 12.0) * pow(1.0 - u, 0.8)
			f[i0 + k] += (sin(TAU * ph) + 0.35 * sin(TAU * ph * 2.0) + 0.16 * sin(TAU * ph * 3.0)) * float(p[4]) * e
	var d := PackedByteArray()
	d.resize(n_s * 2)
	for i in n_s:
		var s := f[i] + randf_range(-noise, noise) * exp(-float(i) / SR * 30.0)
		d.encode_s16(i * 2, int(clampf(s * 0.6, -1.0, 1.0) * 28000.0))
	return _wav(d)


static func _wav(d: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = d
	return w
