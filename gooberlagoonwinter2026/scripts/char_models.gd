extends RefCounted
## CHARACTER MODELS (model agent). Chibi Wind-Waker / Ghibli style builders:
## big heads, flat anime eyes (ink rim, white, iris, pupil, two highlights,
## thick upper lash), simple brows, tiny mouths, blush.
##
## Every static part of a character is BAKED into one vertex-colour mesh
## (GfxMesh) so a villager is ~3 draw calls instead of ~60:
##   body (toon + ink outline), face (flat, no outline), eyes (flat, blinks).
## A tiny `Life` node blinks the eyes and (optionally) breathes a node.
##
## PUBLIC KIT (stable; other scripts such as veggie_folk.gd build on it):
##   bake:   GM.begin() -> ball / cyl / box / torus(b, ...) -> commit(parent, b,
##           "body"|"flat"|"noline", name, vis_range) or place(parent, mesh, ...)
##   faces:  surf(c, r, hs, u, v) -> [point, normal]; dot(); stroke();
##           eye() anime eye; bead_eye() critter eye; face() full face;
##           eyes_node(parent, eb, eo) blinkable Eyes node; mouth_node()
##   life:   life(parent, eyes, breathe, wiggle) blink/breathe/wiggle;
##           talker(model, names, body, mouth) flaps the mouth + nods while
##           the HUD types a line from one of `names`;
##           emote(model, "surprise"|"laugh"|"sad")
##   cast:   person(look) / npc_model(name, look) villagers (species, body,
##           hats, accessories: sunglasses swim_ring towel bowtie paddle
##           sweatband, hats sunhat visor ...); animal(kind, col, s, team,
##           extras); monkey(); horse_eye(); boss_eye(); critter_eye()
##   consts: INK (outline/ink colour), WHITE, FACE_VIS (face cull distance)
## Rule of thumb (user direction): few big shapes, 2-4 colours, face first.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const INK := Color(0.10, 0.07, 0.13)
const WHITE := Color(1, 1, 1)
const FACE_VIS := 45.0        # face/eyes hidden beyond this (crowds)

static var _sph := {}
static var _cyl := {}
static var _box := {}
static var _tor := {}
static var _fmat: StandardMaterial3D
static var _person_cache := {}


# ================================================================ bake kit

static func _sphere(seg: int) -> SphereMesh:
	if not _sph.has(seg):
		_sph[seg] = Toon.sphere_mesh(1.0, -1.0, seg, maxi(3, seg / 2))
	return _sph[seg]


static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> Transform3D:
	var bs := Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(sc)
	return Transform3D(bs, pos)


static func ball(b: Dictionary, r: float, c: Color, pos: Vector3, sc: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, seg: int = 0) -> void:
	var s := seg
	if s == 0:
		s = 16 if r * maxf(sc.x, maxf(sc.y, sc.z)) > 0.14 else 10
	GM.add(b, _sphere(s), _x(pos, rot, sc * r), c)


static func cyl(b: Dictionary, top: float, bot: float, h: float, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, seg: int = 14, sc: Vector3 = Vector3.ONE) -> void:
	var key := "%.3f|%.3f|%.3f|%d" % [top, bot, h, seg]
	if not _cyl.has(key):
		_cyl[key] = Toon.cyl_mesh(top, bot, h, seg)
	GM.add(b, _cyl[key], _x(pos, rot, sc), c)


static func box(b: Dictionary, s: Vector3, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var key := "%.3f|%.3f|%.3f" % [s.x, s.y, s.z]
	if not _box.has(key):
		_box[key] = Toon.box_mesh(s)
	GM.add(b, _box[key], _x(pos, rot), c)


static func torus(b: Dictionary, inner: float, outer: float, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> void:
	var key := "%.3f|%.3f" % [inner, outer]
	if not _tor.has(key):
		var t := TorusMesh.new()
		t.inner_radius = inner
		t.outer_radius = outer
		t.rings = 16
		t.ring_segments = 8
		_tor[key] = t
	GM.add(b, _tor[key], _x(pos, rot, sc), c)


## Flat unshaded vertex-colour material for faces.
static func fmat() -> StandardMaterial3D:
	if _fmat == null:
		_fmat = StandardMaterial3D.new()
		_fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fmat.vertex_color_use_as_albedo = true
		_fmat.vertex_color_is_srgb = true
	return _fmat


## Turn a builder into a MeshInstance3D under parent. kind: body|flat|noline
static func commit(parent: Node, b: Dictionary, kind: String = "body", nm: String = "", vis: float = 0.0) -> MeshInstance3D:
	return place(parent, GM.commit(b), kind, nm, vis)


static func place(parent: Node, mesh: Mesh, kind: String = "body", nm: String = "", vis: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if kind == "flat":
		mi.material_override = fmat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mi.material_override = GM.vmat(kind == "body")
	if nm != "":
		mi.name = nm
	if vis > 0.0:
		mi.visibility_range_end = vis
		mi.visibility_range_end_margin = vis * 0.1
	parent.add_child(mi)
	return mi


## Perf: past INK_VIS the ink hull (a second full pass) is swapped for a plain
## twin of the same mesh (a child, so it follows hides and animation).
const INK_VIS := 32.0


static func ink_lod(mi: MeshInstance3D) -> MeshInstance3D:
	if mi.visibility_range_end > 0.0 or mi.material_override != GM.vmat(true):
		return mi
	mi.visibility_range_end = INK_VIS
	mi.visibility_range_end_margin = 2.0
	var far := MeshInstance3D.new()
	far.name = "FarNoInk"
	far.mesh = mi.mesh
	far.material_override = GM.vmat(false)
	far.visibility_range_begin = INK_VIS
	far.visibility_range_begin_margin = 2.0
	mi.add_child(far)
	return mi


# ================================================================ faces

## Point + normal on an ellipsoid (centre c, radius r, per-axis scale hs) at
## the direction given by u (right) / v (up) fractions of the radius.
static func surf(c: Vector3, r: float, hs: Vector3, u: float, v: float) -> Array:
	var d := Vector3(u, v, sqrt(maxf(0.04, 1.0 - u * u - v * v))).normalized()
	var p := c + Vector3(d.x * r * hs.x, d.y * r * hs.y, d.z * r * hs.z)
	var n := Vector3(d.x / hs.x, d.y / hs.y, d.z / hs.z).normalized()
	return [p, n]


static func _frame(n: Vector3) -> Basis:
	var x := Vector3.UP.cross(n)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := n.cross(x).normalized()
	return Basis(x, y, n)


## A flat ellipse sticker at p facing n (local offset lx/ly, half-size w/h).
static func dot(b: Dictionary, p: Vector3, n: Vector3, w: float, h: float, c: Color, lift: float = 0.0, lx: float = 0.0, ly: float = 0.0, roll: float = 0.0) -> void:
	var f := _frame(n)
	var bs := f * Basis(Vector3.BACK, deg_to_rad(roll)) * Basis.from_scale(Vector3(w, h, 0.003))
	var o := p + f.x * lx + f.y * ly + n * (0.006 + lift)
	GM.add(b, _sphere(10), Transform3D(bs, o), c)


## A stroke (brow / mouth / closed eye) as overlapping dots along uv points.
static func stroke(b: Dictionary, c: Vector3, r: float, hs: Vector3, pts: Array, thick: float, col: Color, lift: float = 0.01) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var e: Vector2 = pts[i + 1]
		var seg_len := (e - a).length() * r
		var n := maxi(2, int(ceil(seg_len / (thick * 0.9))))
		for k in n + (1 if i == pts.size() - 2 else 0):
			var t := float(k) / float(n)
			var uv := a.lerp(e, t)
			var s := surf(c, r, hs, uv.x, uv.y)
			dot(b, s[0], s[1], thick, thick, col, lift)


## One anime eye at p/n. w,h = half sizes. side = -1 left / +1 right.
static func eye(b: Dictionary, p: Vector3, n: Vector3, w: float, h: float, iris: Color, side: float, lash: bool = true, look: Vector2 = Vector2.ZERO) -> void:
	dot(b, p, n, w * 1.13, h * 1.08, INK, 0.0)
	dot(b, p, n, w, h, WHITE, 0.004, 0, -h * 0.02)
	var ix := look.x * w * 0.25
	var iy := -h * 0.08 + look.y * h * 0.2
	dot(b, p, n, w * 0.8, h * 0.82, iris, 0.008, ix, iy)
	dot(b, p, n, w * 0.55, h * 0.3, iris.lightened(0.35), 0.011, ix, iy - h * 0.42)
	dot(b, p, n, w * 0.42, h * 0.5, iris.darkened(0.7).lerp(INK, 0.5), 0.014, ix, iy + h * 0.04)
	dot(b, p, n, w * 0.3, w * 0.3, WHITE, 0.019, ix + w * 0.22, iy + h * 0.3)
	dot(b, p, n, w * 0.14, w * 0.14, WHITE, 0.019, ix - w * 0.26, iy - h * 0.3)
	if lash:
		dot(b, p, n, w * 1.2, h * 0.24, INK, 0.022, 0, h * 0.86)
		dot(b, p, n, w * 0.34, h * 0.13, INK, 0.022, side * w * 1.08, h * 0.84, side * 28.0)


## Simple round "critter" eye: dark iris with highlights (no white).
static func bead_eye(b: Dictionary, p: Vector3, n: Vector3, r: float, iris: Color = Color("2a1d24")) -> void:
	dot(b, p, n, r * 1.12, r * 1.2, INK, 0.0)
	dot(b, p, n, r, r * 1.08, iris, 0.004)
	dot(b, p, n, r * 0.7, r * 0.4, iris.lightened(0.3), 0.007, 0, -r * 0.5)
	dot(b, p, n, r * 0.38, r * 0.38, WHITE, 0.011, r * 0.3, r * 0.38)
	dot(b, p, n, r * 0.17, r * 0.17, WHITE, 0.011, -r * 0.35, -r * 0.3)


## Standard face on a head ellipsoid. Builds eyes into `eb` (eyes origin
## `eo` is subtracted) and brows/mouth/blush into `fb`.
## o keys: eu, ev, ew, eh (fractions of r), iris, lash, mood, blush(Color),
## brow(Color), bead(bool), mouth_v, look(Vector2), skip_mouth
static func face(fb: Dictionary, eb: Dictionary, eo: Vector3, c: Vector3, r: float, hs: Vector3, o: Dictionary) -> void:
	var eu: float = o.get("eu", 0.37)
	var ev: float = o.get("ev", -0.05)
	var ew: float = o.get("ew", 0.18) * r
	var eh: float = o.get("eh", 0.24) * r
	var iris: Color = o.get("iris", Color("4a3020"))
	var mood := str(o.get("mood", "smile"))
	var lash: bool = o.get("lash", true)
	var look: Vector2 = o.get("look", Vector2.ZERO)
	for sx in [-1.0, 1.0]:
		var s := surf(c, r, hs, eu * sx, ev)
		var p: Vector3 = s[0] + (s[1] as Vector3) * float(o.get("eye_lift", 0.0))
		if o.get("bead", false):
			bead_eye(eb, p - eo, s[1], ew, iris)
		elif mood == "sleepy":
			stroke(eb, c - eo, r, hs, [Vector2(eu * sx - 0.14, ev), Vector2(eu * sx, ev - 0.05), Vector2(eu * sx + 0.14, ev)], r * 0.025, INK)
		else:
			eye(eb, p - eo, s[1], ew, eh, iris, sx, lash, look)
		if o.has("brow"):
			var bc: Color = o["brow"]
			var by := ev + eh / r + 0.13
			var tilt := 0.0
			match mood:
				"grump": tilt = -0.06
				"mean": tilt = -0.12
				"worry": tilt = 0.06
				_: tilt = 0.0
			stroke(fb, c, r, hs, [Vector2(sx * (eu - 0.11), by + tilt), Vector2(sx * eu, by + 0.025), Vector2(sx * (eu + 0.1), by - tilt * 0.5)], r * 0.032, bc)
		if o.has("blush"):
			var bs := surf(c, r, hs, sx * (eu + 0.12), ev - 0.27)
			dot(fb, bs[0], bs[1], r * 0.12, r * 0.07, o["blush"], 0.002)
	if o.get("skip_mouth", false):
		return
	var mv: float = o.get("mouth_v", -0.36)
	var mc: Color = o.get("mouth_col", Color("6a2a2a"))
	match mood:
		"grin":
			var ms := surf(c, r, hs, 0, mv)
			dot(fb, ms[0], ms[1], r * 0.12, r * 0.07, mc, 0.002, 0, -r * 0.02)
			dot(fb, ms[0], ms[1], r * 0.07, r * 0.035, Color("e86a6a"), 0.006, 0, -r * 0.05)
		"o":
			var ms2 := surf(c, r, hs, 0, mv)
			dot(fb, ms2[0], ms2[1], r * 0.05, r * 0.06, mc, 0.002)
		"grump", "flat", "mean":
			stroke(fb, c, r, hs, [Vector2(-0.09, mv + 0.01), Vector2(0, mv + 0.025), Vector2(0.09, mv)], r * 0.02, mc)
		_:
			stroke(fb, c, r, hs, [Vector2(-0.1, mv + 0.035), Vector2(-0.04, mv), Vector2(0.04, mv), Vector2(0.1, mv + 0.035)], r * 0.02, mc)


# ================================================================ life

## Blinks `eyes` (scales Y) and breathes `breathe` (optional). Shared by all
## characters; stops work when the eyes aren't on screen-ish (invisible).
class Life extends Node:
	var eyes: Array = []
	var breathe: Node3D
	var breathe_amt := 0.025
	var wiggle: Array = []        # nodes rocked gently on Z (ears, tails)
	var t := 0.0
	var next := 1.0
	var rate := 1.0
	# --- talking / emotes / walking (all optional)
	var talk_names: Array = []    # dialog speaker names this character answers to
	var talk_body: Node3D         # nodded while talking, swayed while walking
	var mouth: Node3D             # open-mouth sticker, flapped while talking
	var happy_eyes: Node3D        # "^ ^" shown while laughing
	var nod := true
	var emote := ""               # surprise | laugh | sad (see CharModels.emote)
	var emote_t := 0.0
	var _line := ""
	var _talking := false
	var _prev := Vector3.INF
	var _sway := 0.0

	func _ready() -> void:
		t = randf() * 3.0
		next = t + randf_range(0.5, 3.5)
		rate = randf_range(0.85, 1.15)

	func _process(delta: float) -> void:
		t += delta
		var vis := true
		if not eyes.is_empty() and is_instance_valid(eyes[0]):
			vis = (eyes[0] as Node3D).is_visible_in_tree()
		if not vis:
			return
		_talking = _talk_poll()
		var closed := t > next and t < next + 0.13
		if t > next + 0.13:
			next = t + randf_range(1.8, 4.6)
			if randf() < 0.2:
				next = t + 0.22   # double blink
		var laughing := emote == "laugh"
		if laughing and happy_eyes == null:
			closed = true      # no ^ ^ mesh: squeeze instead
		if happy_eyes and is_instance_valid(happy_eyes):
			happy_eyes.visible = laughing
		for e in eyes:
			if is_instance_valid(e):
				(e as Node3D).scale.y = 0.12 if closed else 1.0
				if happy_eyes:
					(e as Node3D).scale.y = 0.0 if laughing else (e as Node3D).scale.y
		if breathe and is_instance_valid(breathe):
			breathe.scale = Vector3(1.0 - sin(t * 2.3 * rate) * breathe_amt * 0.4, 1.0 + sin(t * 2.3 * rate) * breathe_amt, 1.0 - sin(t * 2.3 * rate) * breathe_amt * 0.4)
		for i in wiggle.size():
			var w = wiggle[i]
			if is_instance_valid(w):
				(w as Node3D).rotation.z = sin(t * 3.1 * rate + i * 1.7) * 0.12 * (1.0 if i % 2 == 0 else -1.0)
		if mouth and is_instance_valid(mouth):
			mouth.visible = (_talking and sin(t * 19.0) > -0.2) or emote == "laugh" or emote == "surprise"
		_body_anim(delta)

	## Nod while talking, waddle while walking, play emotes. Only touches the
	## model's own visual nodes.
	func _body_anim(delta: float) -> void:
		var host := get_parent() as Node3D
		var hop := 0.0
		var pitch := 0.0
		if emote != "":
			emote_t -= delta
			match emote:
				"surprise":
					var k := clampf(1.0 - emote_t / 0.55, 0.0, 1.0)
					hop = sin(k * PI) * 0.35
					pitch = -0.15 * sin(k * PI)
				"laugh":
					hop = absf(sin(t * 18.0)) * 0.06
					pitch = -0.08
				"sad":
					hop = -0.04
					pitch = 0.28
			if emote_t <= 0.0:
				emote = ""
				hop = 0.0
			if host and emote_t > -0.05:
				host.position.y = hop
		if talk_body == null or not is_instance_valid(talk_body):
			return
		if _talking and nod and emote == "":
			pitch += sin(t * 9.0) * 0.06
		# walking waddle: sway on Z when the character moves
		if host:
			var gp := host.global_position
			var spd := 0.0
			if _prev != Vector3.INF and delta > 0.0:
				spd = Vector2(gp.x - _prev.x, gp.z - _prev.z).length() / delta
			_prev = gp
			_sway = lerpf(_sway, clampf(spd / 3.0, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
		talk_body.rotation.z = sin(t * 11.0) * 0.08 * _sway
		talk_body.rotation.x = lerpf(talk_body.rotation.x, pitch, 1.0 - exp(-12.0 * delta))

	func _talk_poll() -> bool:
		if talk_names.is_empty():
			return false
		var g := get_node_or_null("/root/Game")
		if g == null or not ("hud" in g):
			return false
		var h = g.get("hud")
		if h == null or not ("speaker" in h) or not ("dialog_active" in h) or not h.dialog_active:
			_line = ""
			return false
		var spk := str(h.speaker)
		var hit := false
		for n in talk_names:
			var nn := str(n.call()) if n is Callable else str(n)
			if spk == nn or nn.begins_with(spk + " ") or nn.ends_with(" " + spk) or spk.begins_with(nn + " "):
				hit = true
				break
		if not hit:
			return false
		var tl = h.get("text_label")
		if tl == null:
			return false
		var line := str(tl.text)
		if line != _line:
			_line = line
			_auto_emote(line)
		var vc: int = tl.visible_characters
		return vc >= 0 and vc < int(tl.get_total_character_count())

	func _auto_emote(line: String) -> void:
		var lo := line.to_lower()
		if "haha" in lo or "ha!" in lo or "hehe" in lo or "*laugh" in lo or "*giggle" in lo:
			play("laugh", 1.2)
		elif "*sniff" in lo or "*sigh" in lo or "sob" in lo or "sorry" in lo or "miss him" in lo:
			play("sad", 2.2)
		elif "?!" in line or "!?" in line or lo.begins_with("what") or lo.begins_with("oh!") or lo.begins_with("whoa"):
			play("surprise", 0.55)

	func play(kind: String, dur: float) -> void:
		emote = kind
		emote_t = dur


## Wren's Life: blinking plus "> <" eyes while she is hurt (reads the
## player's `invuln` timer; never writes gameplay state).
class WrenLife extends Life:
	var hurt_eyes: Node3D
	var player: Node
	var socket: Node3D            # BackSocket: something worn there = backpack on
	var scarf: Node3D             # ScarfTail: slides to the shoulder so it clears the pack

	func _process(delta: float) -> void:
		super._process(delta)
		if scarf and socket:
			var packed := socket.get_child_count() > 0
			scarf.position = Vector3(0.26, 0.36, -0.12) if packed else Vector3(0.1, 0.36, -0.28)
		var hurt := false
		if player != null and is_instance_valid(player) and "invuln" in player:
			hurt = float(player.get("invuln")) > 0.6
		if hurt_eyes:
			hurt_eyes.visible = hurt
		for e in eyes:
			if is_instance_valid(e) and hurt:
				(e as Node3D).visible = false
			elif is_instance_valid(e):
				(e as Node3D).visible = true


static func life(parent: Node, eyes: Array, breathe: Node3D = null, wiggle: Array = [], amt: float = 0.025) -> Node:
	var l := Life.new()
	l.name = "Life"
	l.eyes = eyes
	l.breathe = breathe
	l.wiggle = wiggle
	l.breathe_amt = amt
	parent.add_child(l)
	return l


## Play an emote on any character built here: "surprise" (hop), "laugh"
## (bouncy, happy eyes) or "sad" (droop). `model` = the character root or
## any ancestor holding its "Life" node. Safe to call on anything.
static func emote(model: Node, kind: String, dur: float = -1.0) -> void:
	if model == null:
		return
	var l = model.get_node_or_null("Life")
	if l == null:
		l = model.find_child("Life", true, false)
	if l is Life:
		var d := dur
		if d < 0.0:
			d = {"surprise": 0.55, "laugh": 1.2, "sad": 2.2}.get(kind, 1.0)
		(l as Life).play(kind, d)


## Hook a character up to the dialog box: when the HUD types a line from one
## of `names`, its mouth flaps and `body` nods; lines trigger emotes.
static func talker(model: Node, names: Array, body: Node3D = null, mouth_node: Node3D = null, nod: bool = true) -> void:
	var l = model.get_node_or_null("Life") if model else null
	if l is Life:
		(l as Life).talk_names = names
		if body:
			(l as Life).talk_body = body
		if mouth_node:
			(l as Life).mouth = mouth_node
		(l as Life).nod = nod


## Open-mouth sticker node (hidden until talking) at surface point p/normal n.
static func mouth_node(parent: Node3D, p: Vector3, n: Vector3, w: float, h: float) -> Node3D:
	var mn := Node3D.new()
	mn.name = "Mouth"
	mn.position = p
	parent.add_child(mn)
	var mb := GM.begin()
	dot(mb, Vector3.ZERO, n, w, h, Color("5a1e2a"), 0.016)
	dot(mb, Vector3.ZERO, n, w * 0.6, h * 0.4, Color("e86a7a"), 0.02, 0, -h * 0.45)
	commit(mn, mb, "flat", "", FACE_VIS)
	mn.visible = false
	return mn


## Eyes node at origin eo under parent, built from eb.
static func eyes_node(parent: Node, eb: Dictionary, eo: Vector3, vis: float = FACE_VIS) -> Node3D:
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = eo
	parent.add_child(en)
	commit(en, eb, "flat", "", vis)
	return en


# ================================================================ WREN

## Wren: Ghibli heroine. Dress-tunic, puffy sleeves, satchel, big boots,
## bobbed auburn hair, orange scarf. Returns the rig nodes player.gd uses.
## Keeps the old contract: body_pivot at y 0.85, head centre y 0.64 r~0.38,
## arms pivots at (+-0.33, 0.28), legs at (+-0.14, -0.34), ScarfTail/Tip.
static func wren(owner: Node3D) -> Dictionary:
	var model := Node3D.new()
	model.name = "Model"
	owner.add_child(model)
	var bp := Node3D.new()
	bp.name = "BodyPivot"
	bp.position.y = 0.85
	model.add_child(bp)
	var skin := Color("f7cfa8")
	var dress := Color("2aa198")
	var blouse := Color("f6edd6")
	var hair := Color("9a3f1c")
	var scarf := Color("f28a1e")
	var leather := Color("a8703a")
	var b := GM.begin()
	# CLEAN read: teal dress, cream sleeves, auburn bob, orange scarf, brown
	# leather (belt, satchel, boots). Few big shapes, no fiddly bits.
	cyl(b, 0.25, 0.3, 0.32, dress, Vector3(0, 0.14, 0))
	cyl(b, 0.29, 0.48, 0.46, dress, Vector3(0, -0.22, 0))
	cyl(b, 0.305, 0.31, 0.08, leather.darkened(0.3), Vector3(0, -0.01, 0))      # belt
	ball(b, 0.16, leather, Vector3(-0.4, -0.2, 0.03), Vector3(0.6, 1.0, 0.95))     # satchel on the hip
	# head + bob (one helmet, one fringe)
	cyl(b, 0.08, 0.09, 0.12, skin, Vector3(0, 0.29, 0))
	var hc := Vector3(0, 0.64, 0)
	var hr := 0.38
	var hs := Vector3(1.0, 0.95, 0.96)
	ball(b, hr, skin, hc, hs)
	ball(b, 0.43, hair, Vector3(0, 0.71, -0.07), Vector3(1.05, 0.85, 1.0))
	ball(b, 0.42, hair, Vector3(0, 0.55, -0.11), Vector3(1.1, 0.62, 0.92))
	for sx in [-1.0, 1.0]:
		ball(b, 0.2, hair, Vector3(0.33 * sx, 0.5, 0.06), Vector3(0.55, 0.95, 0.95), Vector3(0, 0, 8 * sx))
	ball(b, 0.37, hair, Vector3(0, 0.83, 0.14), Vector3(1.04, 0.44, 0.62), Vector3(14, 0, 0))
	# scarf around the neck
	torus(b, 0.15, 0.27, scarf, Vector3(0, 0.36, 0), Vector3.ZERO, Vector3(1, 0.8, 1))
	commit(bp, b, "body", "Mesh")
	# face
	var fb := GM.begin()
	var eb := GM.begin()
	var eo := hc + Vector3(0, -0.03, 0.3)
	face(fb, eb, eo, hc, hr, hs, {"eu": 0.36, "ev": -0.07, "ew": 0.2, "eh": 0.27, "iris": Color("2f8a6a"), "brow": hair.darkened(0.3), "blush": Color("f59a9a"), "mood": "smile", "mouth_v": -0.42})
	commit(bp, fb, "flat", "Face")
	var eyes := eyes_node(bp, eb, eo, 0.0)
	# squeezed-shut "> <" eyes shown while Wren is hurt (WrenLife swaps them)
	var hb := GM.begin()
	for sx in [-1.0, 1.0]:
		var cx: float = 0.36 * sx
		stroke(hb, hc, hr, hs, [Vector2(cx + 0.1 * sx, 0.0), Vector2(cx - 0.06 * sx, -0.07), Vector2(cx + 0.1 * sx, -0.14)], 0.018, INK, 0.012)
	var hurt := commit(bp, hb, "flat", "EyesHurt")
	hurt.visible = false
	var jb := GM.begin()
	for sx in [-1.0, 1.0]:
		var jx: float = 0.36 * sx
		stroke(jb, hc, hr, hs, [Vector2(jx - 0.11, -0.12), Vector2(jx, -0.02), Vector2(jx + 0.11, -0.12)], 0.016, INK, 0.012)
	var happy := commit(bp, jb, "flat", "EyesHappy")
	happy.visible = false
	# scarf tail: two hinged segments (animated in player._animate)
	var tail := Node3D.new()
	tail.name = "ScarfTail"
	tail.position = Vector3(0.1, 0.36, -0.28)
	bp.add_child(tail)
	var tb := GM.begin()
	box(tb, Vector3(0.15, 0.32, 0.05), scarf, Vector3(0, -0.15, 0))
	commit(tail, tb)
	var tail2 := Node3D.new()
	tail2.name = "Tip"
	tail2.position = Vector3(0, -0.3, 0)
	tail.add_child(tail2)
	var tb2 := GM.begin()
	box(tb2, Vector3(0.14, 0.28, 0.05), scarf, Vector3(0, -0.13, 0))
	commit(tail2, tb2)
	# attach point for backpacks (Spout): centre of Wren's upper back surface
	var sock := Node3D.new()
	sock.name = "BackSocket"
	sock.position = Vector3(0, 0.16, -0.2)
	bp.add_child(sock)
	var arm_l := _wren_arm(bp, Vector3(-0.33, 0.28, 0), dress, blouse, skin)
	var arm_r := _wren_arm(bp, Vector3(0.33, 0.28, 0), dress, blouse, skin)
	var leg_l := _wren_leg(bp, Vector3(-0.14, -0.34, 0), skin)
	var leg_r := _wren_leg(bp, Vector3(0.14, -0.34, 0), skin)
	var wl := WrenLife.new()
	wl.name = "Life"
	wl.eyes = [eyes]
	wl.hurt_eyes = hurt
	wl.player = owner
	wl.socket = sock
	wl.happy_eyes = happy
	wl.scarf = tail
	model.add_child(wl)
	var ms := surf(hc, hr, hs, 0.0, -0.42)
	var mo := mouth_node(bp, ms[0], ms[1], 0.04, 0.032)
	talker(model, ["Wren"], null, mo, false)
	return {"model": model, "body_pivot": bp, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r}


static func _wren_arm(parent: Node3D, pos: Vector3, sleeve: Color, cuff: Color, skin: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	var b := GM.begin()
	ball(b, 0.13, cuff, Vector3(0, -0.07, 0))                                     # puffy sleeve
	cyl(b, 0.062, 0.056, 0.3, skin, Vector3(0, -0.28, 0))
	ball(b, 0.085, skin, Vector3(0, -0.45, 0.0), Vector3(0.9, 1.05, 0.95))
	commit(pivot, b)
	return pivot


static func _wren_leg(parent: Node3D, pos: Vector3, skin: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	var boot := Color("6b3f22")
	var b := GM.begin()
	cyl(b, 0.075, 0.065, 0.24, skin, Vector3(0, -0.1, 0))
	cyl(b, 0.13, 0.145, 0.24, boot, Vector3(0, -0.32, 0))                         # big boot
	ball(b, 0.17, boot, Vector3(0, -0.43, 0.07), Vector3(0.9, 0.5, 1.3))          # round toe
	commit(pivot, b)
	return pivot


# ================================================================ SQUALL

## Squall the sarcastic seagull, facing +Z, ~1.1 tall (callers scale).
## Chubby egg body, half-lidded unimpressed eyes, sailor neckerchief.
static func squall(holder: Node3D) -> void:
	var root := Node3D.new()      # own pivot: Life nods/hops this, never the caller's node
	root.name = "SquallBody"
	holder.add_child(root)
	var w := Color("f7f4ec")
	var grey := Color("9aa3b5")
	var beak := Color("f2a93b")
	var b := GM.begin()
	ball(b, 0.44, w, Vector3(0, 0.38, -0.02), Vector3(0.92, 0.85, 1.15))
	ball(b, 0.33, w, Vector3(0, 0.82, 0.2), Vector3(1.0, 0.95, 0.95))
	# CLEAN read: white body, grey wings+tail, orange beak/feet, navy neckerchief
	ball(b, 0.1, w, Vector3(0, 1.12, 0.12), Vector3(0.55, 1.2, 0.55), Vector3(-20, 0, 15))   # one scruffy tuft
	for sx in [-1.0, 1.0]:
		ball(b, 0.3, grey, Vector3(0.33 * sx, 0.44, -0.12), Vector3(0.35, 0.75, 1.1), Vector3(-10, 0, 10 * sx))
		ball(b, 0.09, beak, Vector3(0.13 * sx, -0.04, 0.07), Vector3(1.2, 0.45, 1.4))
	cyl(b, 0.18, 0.04, 0.28, grey, Vector3(0, 0.36, -0.55), Vector3(-70, 0, 0), 6, Vector3(1, 1, 0.35))
	cyl(b, 0.065, 0.12, 0.32, beak, Vector3(0, 0.74, 0.6), Vector3(90, 0, 0), 12, Vector3(1, 0.75, 1))
	torus(b, 0.2, 0.3, Color("2b4a8a"), Vector3(0, 0.6, 0.12), Vector3(-15, 0, 0), Vector3(1, 0.7, 1))
	commit(root, b)
	var hc := Vector3(0, 0.82, 0.2)
	var fb := GM.begin()
	var eb := GM.begin()
	var eo := hc + Vector3(0, 0.05, 0.25)
	for sx in [-1.0, 1.0]:
		var s := surf(hc, 0.33, Vector3(1, 0.95, 0.95), 0.42 * sx, 0.12)
		eye(eb, s[0] - eo, s[1], 0.085, 0.1, Color("3a3a5a"), sx, false, Vector2(-0.4 * sx, 0))
		# heavy half-lid: the sarcastic stare (eyelid colour = feathers)
		dot(eb, s[0] - eo, s[1], 0.1, 0.055, w.darkened(0.08), 0.026, 0, 0.062)
		dot(eb, s[0] - eo, s[1], 0.1, 0.014, INK, 0.028, 0, 0.012)
		# one raised brow, one flat
		var bs := surf(hc, 0.33, Vector3(1, 0.95, 0.95), 0.42 * sx, 0.38 + (0.06 if sx > 0 else 0.0))
		dot(fb, bs[0], bs[1], 0.07, 0.016, Color("4a4f66"), 0.006, 0, 0, -14.0 * sx if sx > 0 else 8.0)
	commit(root, fb, "flat")
	var en := eyes_node(root, eb, eo, 0.0)
	life(root, [en])
	talker(root, ["Squall"], root, null)


# ================================================================ PEOPLE

## Species picked for existing villagers by name (Wren's family stays human).
const SPECIES_BY_NAME := {
	"Gus": "cat", "Pim": "frog", "Nettie the Courier": "bird", "Mama Kettle": "otter",
	"Felix the Bard": "bird", "Hermit Brine": "otter", "Clementine": "cat",
	"Fern the Florist": "rabbit", "Coach Honk": "bird", "Farmer Oats": "rabbit",
	"Gerald": "frog", "Old Moonbeam": "cat", "Queen Cocoletta (Retired)": "monkey",
	"Bea the Beekeeper": "otter", "Pip the Shepherd": "rabbit", "Toby": "otter",
	"Pell": "otter", "Barnaby, Tollkeeper": "frog", "Colonel Canter": "pony", "Ines the Painter": "cat", "Mizzen the Mysterious": "cat",
}

## Signature touches for key story NPCs (only fill keys the look leaves
## unset). Wren's family share her green eyes; Rook wears a scarf that
## matches hers.
const KEY_EXTRAS := {
	"Rook": {"scarf": Color("f28a1e"), "mood": "grin", "eyes": Color("2f8a6a")},
	"Grandma Oona": {"body": "round", "scarf": Color("f4a6c0"), "eyes": Color("2f8a6a")},
	"Oona": {"body": "round", "scarf": Color("f4a6c0"), "eyes": Color("2f8a6a")},
	"Old Marlo": {"mood": "grump"},
	"Gus": {"mood": "sleepy"},
	"Pim": {"mood": "grin"},
	"Harbormaster Dulcie": {"scarf": Color("ffd23f")},
}

const FUR_BY_NAME := {
	"Mizzen the Mysterious": Color("3a3048"), "Old Moonbeam": Color("cfc8e0"), "Clementine": Color("f6f0e6"),
	"Coach Honk": Color("f4f1ea"), "Felix the Bard": Color("8fc8f0"), "Nettie the Courier": Color("9aa3b5"),
}

## Silhouette variety for named villagers (others: round if wide, else normal).
const BODY_BY_NAME := {
	"Felix the Bard": "tall", "Harbormaster Dulcie": "tall", "Maple the Mountaineer": "tall",
	"Madame Zola": "tall", "Colonel Canter": "chunky", "Old Marlo": "chunky", "Hermit Brine": "round",
	"Keeper Wick": "tall", "Farmer Oats": "chunky", "Rook": "normal",
}

const FUR := {
	"otter": Color("9a6a43"), "frog": Color("7cc456"), "bird": Color("f4efe4"),
	"cat": Color("f0a64a"), "rabbit": Color("f3ece2"), "monkey": Color("a8774a"),
	"penguin": Color("2b2f45"), "flamingo": Color("ff9ec4"), "turtle": Color("7cbf5a"),
	"capybara": Color("a8794a"), "pony": Color("b07040"),
}


## Model for an npc.gd character: adds a species from the name table when
## the look doesn't set one.
static func npc_model(npc_name: String, look: Dictionary) -> Node3D:
	var lk := look.duplicate()
	var extra: Dictionary = KEY_EXTRAS.get(npc_name, {})
	for k in extra:
		if not lk.has(k):
			lk[k] = extra[k]
	if not look.has("species") and SPECIES_BY_NAME.has(npc_name):
		lk["species"] = SPECIES_BY_NAME[npc_name]
		if FUR_BY_NAME.has(npc_name) and not look.has("fur"):
			lk["fur"] = FUR_BY_NAME[npc_name]
	if npc_name == "Pell" and not look.has("hat"):
		lk["hat"] = "goggles"        # the tinkerer's brass goggles
	if not look.has("body"):
		if BODY_BY_NAME.has(npc_name):
			lk["body"] = BODY_BY_NAME[npc_name]
		elif float(look.get("scale", 1.0)) < 0.8:
			lk["body"] = "tiny"
			lk["scale"] = float(look.get("scale", 1.0)) * 1.15
	var m := person(lk)
	talker(m, [npc_name])
	return m


## Chibi villager. Same keys as Toon.person plus:
## species (human|otter|frog|bird|cat|rabbit|monkey), fur (Color),
## extra hair_style: pigtails|bob; extra hat: souwester|beanie;
## body (normal|round|tall|tiny|chunky), mood (smile|grin|grump|sleepy|o).
## Returns root with child "Body" (npc.gd bobs it).
static func person(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var key := var_to_str(p)
	var meshes: Array
	if _person_cache.has(key):
		meshes = _person_cache[key]
	else:
		meshes = _person_bake(p)
		_person_cache[key] = meshes
	ink_lod(place(body, meshes[0], "body", "Mesh"))
	place(body, meshes[1], "flat", "Face", FACE_VIS)
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = meshes[3]
	body.add_child(en)
	place(en, meshes[2], "flat", "", FACE_VIS)
	var parts: Array = []
	for w in meshes[4]:
		var pv := Node3D.new()
		pv.position = w[1]
		body.add_child(pv)
		place(pv, w[0], "body")
		parts.append(pv)
	life(root, [en], null, parts)
	var mi: Array = meshes[5]
	if not mi.is_empty():
		var mo := mouth_node(body, mi[0], mi[1], mi[2], mi[3])
		(root.get_node("Life") as Life).mouth = mo
	(root.get_node("Life") as Life).talk_body = body
	var hm := place(body, meshes[6], "flat", "EyesHappy", FACE_VIS)
	hm.visible = false
	(root.get_node("Life") as Life).happy_eyes = hm
	var s: float = p.get("scale", 1.0)
	root.scale = Vector3.ONE * s
	return root


static func _person_bake(p: Dictionary) -> Array:
	var sp := str(p.get("species", "human"))
	var wig: Array = []          # [mesh, pivot] parts the Life node wiggles (ears, tails)
	var bird_like := sp == "bird" or sp == "penguin" or sp == "flamingo"
	var skin: Color = p.get("skin", Color("f2c6a0"))
	if sp != "human":
		skin = p.get("fur", FUR.get(sp, skin))
	var shirt: Color = p.get("shirt", Color("4a7fd9"))
	var pants: Color = p.get("pants", Color("6b4e3d"))
	var hair: Color = p.get("hair", Color("4a2f1d"))
	var wide: float = p.get("wide", 1.0)
	var sash: Color = p.get("sash", pants.darkened(0.25))
	var collar: Color = p.get("collar", shirt.lightened(0.45))
	var boot := Color("4a3226")
	var bt := str(p.get("body", "round" if wide >= 1.25 else "normal"))
	if sp == "frog" and not p.has("body"):
		bt = "round"
	# proportions
	var leg_h := 0.46
	var tor_h := 0.6
	var tw := 0.22
	var bw := 0.34
	var hr := 0.42
	match bt:
		"round":
			leg_h = 0.34; tor_h = 0.62; tw = 0.26; bw = 0.46; hr = 0.42
		"tall":
			leg_h = 0.64; tor_h = 0.7; tw = 0.2; bw = 0.27; hr = 0.38
		"tiny":
			leg_h = 0.26; tor_h = 0.42; tw = 0.17; bw = 0.25; hr = 0.4
		"chunky":
			leg_h = 0.4; tor_h = 0.62; tw = 0.38; bw = 0.33; hr = 0.38
	tw *= wide
	bw *= wide
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var feet_c := boot
	if sp == "frog" or bird_like or sp == "turtle":
		feet_c = Color("f2a93b") if bird_like else skin.darkened(0.1)
	# --- legs & shoes
	for sx in [-1.0, 1.0]:
		var lx: float = 0.11 * sx * clampf(wide, 1.0, 1.4)
		cyl(b, 0.095, 0.075, leg_h, pants, Vector3(lx, leg_h * 0.5 + 0.06, 0))
		if bird_like:
			ball(b, 0.11, feet_c, Vector3(lx, 0.05, 0.06), Vector3(1.0, 0.45, 1.5))
		else:
			ball(b, 0.11, feet_c, Vector3(lx, 0.06, 0.04), Vector3(0.95, 0.6, 1.4))
	var base := leg_h
	var top := base + tor_h
	var tc := base + tor_h * 0.5
	# --- torso
	if p.has("dress"):
		var dc: Color = p["dress"]
		cyl(b, tw + 0.04, bw + 0.16, tor_h * 0.9, dc, Vector3(0, base + tor_h * 0.25 - 0.05, 0))
	if bt == "round":
		ball(b, bw * 1.05, shirt, Vector3(0, tc - 0.02, 0), Vector3(1.0, tor_h / (bw * 2.0) * 1.05, 0.92))
		cyl(b, bw * 0.9, bw * 0.94, 0.07, sash, Vector3(0, base + tor_h * 0.3, 0))
	else:
		cyl(b, tw, bw, tor_h, shirt, Vector3(0, tc, 0))
		cyl(b, lerpf(bw, tw, 0.3) + 0.01, lerpf(bw, tw, 0.32) + 0.01, 0.07, sash, Vector3(0, base + tor_h * 0.3, 0))
	if p.has("scarf"):
		var scc: Color = p["scarf"]
		torus(b, 0.13, 0.29, scc, Vector3(0, top - 0.01, 0), Vector3.ZERO, Vector3(wide, 1.15, 1))
	if p.has("apron"):
		var ap: Color = p["apron"]
		var az: float = bw * 0.97 if bt == "round" else (tw + bw) * 0.5
		if bt == "round":
			# apron = the front cap of the belly, poking out of the shirt
			ball(b, bw * 0.9, ap, Vector3(0, tc - 0.06, 0.14), Vector3(0.8, tor_h / (bw * 2.0) * 1.0, 1.02))
		else:
			# a front panel hugging the tunic cone (only the front pokes out)
			var r0: float = lerpf(bw, tw, 0.75)
			cyl(b, r0, bw + 0.005, tor_h * 0.75, ap, Vector3(0, base + tor_h * 0.375, 0.045), Vector3.ZERO, 16, Vector3(0.72, 1, 1))
			cyl(b, tw * 0.9, r0 * 0.95, tor_h * 0.28, ap, Vector3(0, top - tor_h * 0.16, 0.04), Vector3.ZERO, 16, Vector3(0.55, 1, 1))
		if bt == "round":
			ball(b, 1.0, ap, Vector3(0, top - tor_h * 0.22, lerpf(az, tw, 0.55) * 0.97), Vector3(tw * 0.62, tor_h * 0.2, 0.025), Vector3(8, 0, 0))
	# --- arms (or wings) hanging
	var sh_x := tw + 0.06
	var arm_l := tor_h * 0.78
	var hand_r := Vector3.ZERO       # right hand (for held props like paddles)
	for sx in [-1.0, 1.0]:
		var ax: float = sh_x * sx
		if bt == "round":
			ax = (tw + 0.1) * sx
		if bird_like:
			ball(b, 0.22, skin.darkened(0.06), Vector3(ax, top - arm_l * 0.45, -0.02), Vector3(0.35, 1.1, 0.75), Vector3(0, 0, 12 * sx))
			ball(b, 0.1, shirt, Vector3(ax * 0.95, top - 0.06, 0), Vector3(1, 0.9, 1))
			if sx > 0.0:
				hand_r = Vector3(ax + 0.04, top - arm_l * 0.8, 0.02)
			continue
		var ang := deg_to_rad(30.0 if bt == "round" else 8.0)
		var sh := Vector3(ax, top - 0.06, 0)
		var dir := Vector3(sin(ang) * sx, -cos(ang), 0)
		ball(b, 0.1, shirt, sh)
		cyl(b, 0.078, 0.062, arm_l, shirt, sh + dir * arm_l * 0.5, Vector3(0, 0, rad_to_deg(ang) * sx))
		ball(b, 0.075, skin, sh + dir * (arm_l + 0.06), Vector3(0.9, 1.05, 0.95))
		if sx > 0.0:
			hand_r = sh + dir * (arm_l + 0.06)
	# --- head
	var hs := Vector3(1, 0.96, 0.95)
	if sp == "frog":
		hs = Vector3(1.22, 0.78, 1.0)
	elif sp == "otter":
		hs = Vector3(1.08, 0.94, 0.95)
	elif bird_like:
		hs = Vector3(1.0, 1.0, 1.0)
	elif sp == "capybara":
		hs = Vector3(1.12, 0.9, 1.18)
	var hc := Vector3(0, top + hr * (0.62 if sp == "frog" else 0.82), 0)
	cyl(b, 0.07, 0.08, 0.14, skin, Vector3(0, top + 0.02, 0))
	ball(b, hr, skin, hc, hs)
	var ht := hc.y + hr * hs.y          # top of skull
	var iris: Color = p.get("eyes", Color("3a2418"))
	var fo := {"iris": iris, "mood": p.get("mood", "smile"), "brow": hair.darkened(0.3), "blush": skin.lerp(Color("ff6f7f"), 0.45)}
	var eo := hc + Vector3(0, -0.02, hr * 0.8)
	if sp == "frog":
		eo = Vector3(0, hc.y + hr * 0.6, hr * 0.55)
	match sp:
		"human":
			pass
		"otter":
			fo["bead"] = true
			fo["ew"] = 0.13
			fo["eu"] = 0.34
			fo["ev"] = 0.02
			fo["brow"] = skin.darkened(0.45)
			fo["mouth_v"] = -0.5
			var mz := surf(hc, hr, hs, 0, -0.32)
			ball(b, hr * 0.42, Color("f2dcc0"), mz[0] + Vector3(0, 0.0, -0.08), Vector3(1.35, 0.85, 0.9))
			ball(b, 0.055, INK.lightened(0.15), mz[0] + Vector3(0, 0.07, 0.04), Vector3(1.3, 0.85, 0.9))
			for sx in [-1.0, 1.0]:
				ball(b, 0.09, skin.darkened(0.12), Vector3(hr * 0.78 * sx, hc.y + hr * 0.6, -0.05), Vector3(1, 0.85, 0.6))
			# thick otter tail
			var otb := GM.begin()
			cyl(otb, 0.12, 0.05, 0.6, skin.darkened(0.1), Vector3(0, 0.15, -0.26), Vector3(-60, 0, 0))
			wig.append([GM.commit(otb), Vector3(0, base - 0.1, -bw + 0.14)])
			fo["mouth_col"] = INK
		"frog":
			fo["skip_mouth"] = true
			fo.erase("brow")
			for sx in [-1.0, 1.0]:
				var dc: Vector3 = Vector3(hr * 0.55 * sx, hc.y + hr * 0.55, hr * 0.25)
				ball(b, hr * 0.42, skin, dc)
				var es := surf(dc, hr * 0.42, Vector3.ONE, 0.0, 0.05)
				eye(eb, es[0] - eo, es[1], hr * 0.22, hr * 0.27, Color("4a3020"), sx, true)
				var bs := surf(hc, hr, hs, 0.55 * sx, -0.25)
				dot(fb, bs[0], bs[1], hr * 0.14, hr * 0.08, Color("ff8fa0"), 0.002)
			ball(b, hr * 0.95, Color("e8f0b0"), hc + Vector3(0, -hr * 0.3, hr * 0.12), Vector3(1.15, 0.55, 0.85))
			stroke(fb, hc, hr, hs, [Vector2(-0.5, -0.12), Vector2(-0.25, -0.3), Vector2(0, -0.34), Vector2(0.25, -0.3), Vector2(0.5, -0.12)], hr * 0.035, INK)
		"bird":
			fo["eu"] = 0.4
			fo["ew"] = 0.17
			fo["eh"] = 0.22
			fo["skip_mouth"] = true
			fo["brow"] = skin.darkened(0.4)
			var bk := surf(hc, hr, hs, 0, -0.12)
			cyl(b, 0.0, hr * 0.26, hr * 0.55, Color("f2a93b"), bk[0] + Vector3(0, 0, hr * 0.2), Vector3(90, 0, 0), 10, Vector3(1.3, 1, 0.7))
			ball(b, 0.1, skin.darkened(0.08), Vector3(0, ht + 0.03, -0.06), Vector3(0.5, 1.3, 0.5), Vector3(-25, 0, 0))
			cyl(b, 0.2, 0.03, 0.3, skin.darkened(0.08), Vector3(0, base + 0.1, -bw - 0.06), Vector3(-65, 0, 0), 6, Vector3(1, 1, 0.3))
		"penguin", "flamingo":
			fo["eu"] = 0.4
			fo["ew"] = 0.17
			fo["eh"] = 0.22
			fo["skip_mouth"] = true
			fo["brow"] = skin.darkened(0.4) if sp == "flamingo" else Color("8a90a8")
			var pk := surf(hc, hr, hs, 0, -0.12)
			if sp == "penguin":
				# white face mask + orange beak + flipper tail
				ball(b, hr * 0.82, WHITE, hc + Vector3(0, -hr * 0.12, hr * 0.32), Vector3(1.0, 0.85, 0.72))
				cyl(b, 0.0, hr * 0.24, hr * 0.5, Color("f2a93b"), pk[0] + Vector3(0, 0, hr * 0.2), Vector3(90, 0, 0), 10, Vector3(1.3, 1, 0.7))
			else:
				# flamingo: pale bent beak with a dark tip, a little crest
				cyl(b, hr * 0.06, hr * 0.22, hr * 0.5, Color("fbf0f0"), pk[0] + Vector3(0, -hr * 0.05, hr * 0.2), Vector3(105, 0, 0), 10)
				cyl(b, 0.0, hr * 0.07, hr * 0.22, INK, pk[0] + Vector3(0, -hr * 0.2, hr * 0.47), Vector3(150, 0, 0), 8)
				ball(b, 0.1, skin.lightened(0.15), Vector3(0, ht + 0.03, -0.06), Vector3(0.5, 1.3, 0.5), Vector3(-25, 0, 0))
		"turtle":
			fo["bead"] = true
			fo["ew"] = 0.14
			fo["ev"] = 0.05
			fo["brow"] = skin.darkened(0.4)
			fo["mood"] = p.get("mood", "sleepy")
			# shell worn on the back, one lighter rim
			ball(b, bw * 1.25, Color("4f8f4a"), Vector3(0, tc + 0.02, -bw * 0.75), Vector3(1.1, 1.15, 0.7))
			torus(b, bw * 1.05, bw * 1.3, Color("c8d88a"), Vector3(0, tc + 0.02, -bw * 0.62), Vector3(90, 0, 0), Vector3(1.05, 1.0, 1.1))
		"pony":
			# horse-folk: long soft muzzle, perky ears, a mane in the hair colour
			fo["eu"] = 0.42
			fo["ev"] = 0.12
			fo["ew"] = 0.16
			fo["eh"] = 0.2
			fo["mouth_v"] = -0.62
			fo["brow"] = hair.darkened(0.2)
			var pz := surf(hc, hr, hs, 0, -0.35)
			var muz: Vector3 = (pz[0] as Vector3) + Vector3(0, -0.06, 0.06)
			ball(b, hr * 0.5, skin.lerp(Color("f3d6c0"), 0.4), muz, Vector3(0.85, 0.75, 1.25))
			for sx in [-1.0, 1.0]:
				dot(fb, muz + Vector3(0.06 * sx, 0.04, hr * 0.6), Vector3(0.2 * sx, 0.3, 1).normalized(), 0.018, 0.012, INK.lightened(0.2), 0.0)
				cyl(b, 0.0, 0.11, 0.28, skin, Vector3(hr * 1.08 * sx, ht - 0.06, -0.04), Vector3(-10, 0, -62 * sx), 6)
			ball(b, hr * 0.5, hair, hc + Vector3(0, hr * 0.75, -hr * 0.35), Vector3(0.45, 0.9, 1.2), Vector3(-20, 0, 0))
		"capybara":
			fo["bead"] = true
			fo["ew"] = 0.12
			fo["eu"] = 0.4
			fo["ev"] = 0.12
			fo["brow"] = skin.darkened(0.4)
			fo["mood"] = p.get("mood", "sleepy")
			fo["mouth_v"] = -0.55
			fo["mouth_col"] = INK
			# big blunt muzzle, tiny round ears
			var cm := surf(hc, hr, hs, 0, -0.25)
			ball(b, hr * 0.55, skin.darkened(0.08), cm[0] + Vector3(0, -0.02, -0.12), Vector3(1.15, 0.8, 0.9))
			ball(b, hr * 0.14, INK.lightened(0.2), cm[0] + Vector3(0, 0.05, hr * 0.32), Vector3(1.6, 0.7, 0.6))
			for sx in [-1.0, 1.0]:
				ball(b, 0.07, skin.darkened(0.2), Vector3(hr * 0.7 * sx, ht - 0.02, -0.1), Vector3(1, 0.8, 0.6))
		"cat":
			fo["iris"] = p.get("eyes", Color("3f8a4a"))
			fo["brow"] = skin.darkened(0.35)
			for sx in [-1.0, 1.0]:
				cyl(b, 0.0, 0.15, 0.26, skin, Vector3(hr * 0.6 * sx, ht - 0.02, 0.0), Vector3(0, 0, -22 * sx), 4)
			var cn := surf(hc, hr, hs, 0, -0.2)
			dot(fb, cn[0], cn[1], 0.03, 0.022, Color("e07a8a"), 0.003)
			ball(b, hr * 0.32, skin.lightened(0.45), surf(hc, hr, hs, 0, -0.33)[0] + Vector3(0, 0, -0.06), Vector3(1.4, 0.8, 0.8))
			# curly tail
			var ctb := GM.begin()
			for k in 3:
				ball(ctb, 0.085, skin, Vector3(0.06 * k, k * 0.12, -sin(k * 0.8) * 0.1))
			wig.append([GM.commit(ctb), Vector3(0, base + 0.1, -bw - 0.08)])
		"rabbit":
			fo["iris"] = p.get("eyes", Color("b0405a"))
			fo["brow"] = skin.darkened(0.3)
			for sx in [-1.0, 1.0]:
				var reb := GM.begin()
				ball(reb, 0.11, skin, Vector3(0, 0.26, 0), Vector3(0.75, 2.6, 0.5), Vector3(0, 0, -10 * sx))
				ball(reb, 0.06, Color("f7b9c4"), Vector3(0, 0.26, 0.04), Vector3(0.65, 3.2, 0.4), Vector3(0, 0, -10 * sx))
				wig.append([GM.commit(reb), Vector3(hr * 0.35 * sx, ht - 0.04, -0.04)])
			var rn := surf(hc, hr, hs, 0, -0.2)
			dot(fb, rn[0], rn[1], 0.03, 0.02, Color("e07a8a"), 0.003)
			ball(b, 0.11, WHITE, Vector3(0, base + 0.08, -bw - 0.02))
		"monkey":
			fo["brow"] = skin.darkened(0.4)
			var mz2 := surf(hc, hr, hs, 0, -0.2)
			ball(b, hr * 0.62, Color("f2d2a8"), mz2[0] + Vector3(0, 0.04, -0.2), Vector3(1.3, 1.15, 0.7))
			for sx in [-1.0, 1.0]:
				ball(b, 0.13, Color("f2d2a8"), Vector3(hr * 1.0 * sx, hc.y, 0), Vector3(0.5, 1, 0.8))
			fo["ev"] = 0.02
	if sp != "frog":
		face(fb, eb, eo, hc, hr, hs, fo)
	if p.get("eyepatch", false):
		var ep := surf(hc, hr, hs, 0.37, -0.03)
		dot(eb, ep[0] - eo, ep[1], 0.1, 0.09, INK, 0.035)
		stroke(fb, hc, hr, hs, [Vector2(-0.8, 0.3), Vector2(0, 0.25), Vector2(0.37, 0.05)], 0.012, INK)
	if p.get("glasses", false):
		# flat round rims drawn on the face (no outline noise)
		for sx in [-1.0, 1.0]:
			var ring: Array = []
			for k in 13:
				var a3 := k * TAU / 12.0
				ring.append(Vector2(0.37 * sx + cos(a3) * 0.2, -0.05 + sin(a3) * 0.22))
			stroke(fb, hc, hr, hs, ring, 0.014, Color("3a2a24"), 0.034)
	# --- hair (humans; others get a tuft/crest only via hats)
	var style := str(p.get("hair_style", "short"))
	if sp == "human" and style != "bald":
		ball(b, hr * 1.06, hair, hc + Vector3(0, hr * 0.2, -0.05), Vector3(1.0, 0.86, 1.0))
		for i in 3:
			var bx := -0.17 + i * 0.17
			ball(b, 0.15, hair, Vector3(bx, hc.y + hr * 0.62 - absf(bx) * 0.3, hr * 0.62 - absf(bx) * 0.25), Vector3(1.05, 0.72, 0.6), Vector3(12, 0, -bx * 40.0))
		for sx in [-1.0, 1.0]:
			ball(b, 0.09, hair, Vector3(hr * 0.9 * sx, hc.y + 0.02, 0.0), Vector3(0.55, 1.4, 0.9))
	elif sp == "human":
		for sx in [-1.0, 1.0]:
			ball(b, 0.1, hair, Vector3(hr * 0.92 * sx, hc.y + 0.05, -0.08), Vector3(0.6, 1.0, 1.0))
	if sp == "human":
		match style:
			"bun":
				ball(b, 0.18, hair, Vector3(0, ht + 0.06, -0.18))
			"long":
				ball(b, hr * 1.05, hair, hc + Vector3(0, -hr * 0.35, -0.12), Vector3(1.05, 1.1, 0.8))
				for sx in [-1.0, 1.0]:
					cyl(b, 0.08, 0.05, 0.42, hair, Vector3(hr * 0.88 * sx, hc.y - hr * 0.35, 0.08), Vector3(0, 0, -6 * sx))
			"spiky":
				for i in 5:
					var a := -50.0 + i * 25.0
					cyl(b, 0.0, 0.12, 0.32, hair, Vector3(sin(deg_to_rad(a)) * hr * 0.75, ht + cos(deg_to_rad(a)) * 0.04 - 0.02, -0.1), Vector3(-25, 0, -a * 1.1), 6)
			"pigtails":
				for sx in [-1.0, 1.0]:
					ball(b, 0.15, hair, Vector3(hr * 1.15 * sx, hc.y - hr * 0.1, -0.12), Vector3(0.8, 1.3, 0.8), Vector3(0, 0, 20 * sx))
			"bob":
				ball(b, hr * 1.08, hair, hc + Vector3(0, -hr * 0.2, -0.06), Vector3(1.08, 0.75, 0.92))
			"ponytail":
				cyl(b, 0.12, 0.04, 0.55, hair, Vector3(0, hc.y + 0.02, -hr * 1.1), Vector3(-18, 0, 0))
			_:
				pass
		if p.get("braids", false):
			for sx in [-1.0, 1.0]:
				for j in 3:
					ball(b, 0.075 - j * 0.01, hair, Vector3(hr * 0.85 * sx, hc.y - hr * 0.45 - j * 0.12, -0.02 + j * 0.03))
	if p.has("beard"):
		var bc: Color = p["beard"]
		var bz := surf(hc, hr, hs, 0, -0.55)
		ball(b, hr * 0.68, bc, bz[0] + Vector3(0, -0.06, -0.12), Vector3(1.15, 1.0, 0.7))
		for sx in [-1.0, 1.0]:
			var mz3 := surf(hc, hr, hs, 0.09 * sx, -0.3)
			ball(b, 0.075, bc, mz3[0] + Vector3(0.03 * sx, 0, 0), Vector3(1.5, 0.6, 0.6), Vector3(0, 0, -15 * sx))
		fo["skip_mouth"] = true
	# --- hats (sized to the head)
	var hcol: Color = p.get("hat_color", Color("f2c230"))
	var hk := hr / 0.36
	var hy := ht - 0.08 * hk
	match str(p.get("hat", "none")):
		"fisher":
			cyl(b, 0.3 * hk, 0.37 * hk, 0.22, hcol, Vector3(0, hy + 0.1, -0.02))
			cyl(b, 0.52 * hk, 0.55 * hk, 0.05, hcol, Vector3(0, hy - 0.02, -0.02), Vector3(-8, 0, 0))
		"captain":
			cyl(b, 0.37 * hk, 0.34 * hk, 0.22, hcol, Vector3(0, hy + 0.1, -0.02))
			cyl(b, 0.35 * hk, 0.35 * hk, 0.07, WHITE if hcol.v < 0.8 else Color("2b2f45"), Vector3(0, hy + 0.01, -0.02))
			box(b, Vector3(0.46 * hk, 0.05, 0.22), INK, Vector3(0, hy - 0.03, hr * 0.85), Vector3(12, 0, 0))
		"straw":
			var band: Color = hcol if p.has("hat_color") else Color("c0504d")
			cyl(b, 0.6 * hk, 0.62 * hk, 0.04, Color("e8cf7a"), Vector3(0, hy, -0.02), Vector3(-6, 0, 0))
			cyl(b, 0.26 * hk, 0.3 * hk, 0.24, Color("e8cf7a"), Vector3(0, hy + 0.13, -0.02))
			cyl(b, 0.305 * hk, 0.305 * hk, 0.06, band, Vector3(0, hy + 0.04, -0.02))
		"bandana":
			ball(b, hr * 1.08, hcol, hc + Vector3(0, hr * 0.32, -0.03), Vector3(1, 0.68, 1))
			box(b, Vector3(0.1, 0.24, 0.04), hcol, Vector3(0.08, hc.y + 0.05, -hr * 1.05), Vector3(20, 0, 15))
		"goggles":
			# two big brass-rimmed lenses pushed up on the forehead
			for sx in [-1.0, 1.0]:
				var gp := surf(hc, hr, hs, 0.3 * sx, 0.55)
				var gn: Vector3 = gp[1]
				ball(b, 0.12, Color("d9a84a"), (gp[0] as Vector3) + gn * 0.03, Vector3(1, 1, 0.5), Vector3(-30, 0, 0))
				ball(b, 0.085, Color("8fe3ff"), (gp[0] as Vector3) + gn * 0.075, Vector3(1, 1, 0.35), Vector3(-30, 0, 0))
		"sunhat":
			cyl(b, 0.66 * hk, 0.72 * hk, 0.05, hcol, Vector3(0, hy - 0.04, -0.02), Vector3(-8, 0, 0))
			ball(b, hr * 0.92, hcol, hc + Vector3(0, hr * 0.62, -0.02), Vector3(1.0, 0.72, 1.0))
		"visor":
			torus(b, hr * 0.95, hr * 1.06, hcol, Vector3(0, hc.y + hr * 0.42, 0), Vector3(-10, 0, 0), Vector3(hs.x, 1.6, hs.z))
			ball(b, 1.0, hcol, Vector3(0, hc.y + hr * 0.38, hr * 1.12), Vector3(hr * 0.62, 0.03, hr * 0.42), Vector3(-12, 0, 0))
		"souwester":
			ball(b, hr * 1.1, hcol, hc + Vector3(0, hr * 0.35, -0.03), Vector3(1, 0.7, 1))
			cyl(b, 0.5 * hk, 0.62 * hk, 0.06, hcol, Vector3(0, hy - 0.02, -0.12), Vector3(-14, 0, 0))
		"beanie":
			ball(b, hr * 1.08, hcol, hc + Vector3(0, hr * 0.36, -0.02), Vector3(1, 0.72, 1))
			torus(b, hr * 0.9, hr * 1.12, hcol.darkened(0.15), Vector3(0, hy - 0.02, -0.02), Vector3(-6, 0, 0), Vector3(1, 1.6, 1))
			ball(b, 0.08, WHITE, Vector3(0, ht + 0.1, -0.04))
		"wizard":
			cyl(b, 0.0, 0.42 * hk, 0.95, hcol, Vector3(0, hy + 0.46, -0.05), Vector3(-10, 0, 6))
			cyl(b, 0.62 * hk, 0.62 * hk, 0.04, hcol, Vector3(0, hy - 0.01, -0.02))
		_:
			pass
	# --- resort / sports accessories (one or two per guest keeps them clean)
	if p.has("sweatband"):
		torus(b, hr * 0.97, hr * 1.06, p["sweatband"], Vector3(0, hc.y + hr * 0.4, 0), Vector3(-8, 0, 0), Vector3(hs.x, 1.7, hs.z))
	if p.has("swim_ring"):
		var rc: Color = p["swim_ring"]
		var rr: float = (bw * 1.05 if bt == "round" else lerpf(bw, tw, 0.3)) + 0.06
		torus(b, rr, rr + 0.2, rc, Vector3(0, base + tor_h * 0.3, 0), Vector3(-6, 0, 0))
	if p.has("towel"):
		var tc2: Color = p["towel"]
		box(b, Vector3(0.2, 0.06, (tw + 0.1) * 2.2), tc2, Vector3(-(tw + 0.02), top - 0.02, 0), Vector3(0, 0, 18))
		box(b, Vector3(0.2, tor_h * 0.6, 0.05), tc2, Vector3(-(tw * 0.75), top - tor_h * 0.3, tw + 0.08), Vector3(-6, 0, 6))
	if p.has("bowtie"):
		var btc: Color = p["bowtie"]
		for sx in [-1.0, 1.0]:
			ball(b, 0.07, btc, Vector3(0.06 * sx, top - 0.06, tw + 0.03), Vector3(1.0, 0.75, 0.5))
	if p.has("paddle") and hand_r != Vector3.ZERO:
		var pc: Color = p["paddle"]
		cyl(b, 0.035, 0.035, 0.22, Color("3a2a24"), hand_r + Vector3(0, 0.1, 0.04), Vector3.ZERO, 8)
		ball(b, 1.0, pc, hand_r + Vector3(0, 0.36, 0.04), Vector3(0.17, 0.2, 0.035))
	if p.has("sunglasses"):
		var gc: Color = p["sunglasses"]
		var eu3: float = fo.get("eu", 0.37)
		var ev3: float = fo.get("ev", -0.05)
		for sx in [-1.0, 1.0]:
			var sg := surf(hc, hr, hs, eu3 * sx, ev3)
			dot(fb, sg[0], sg[1], hr * 0.2, hr * 0.15, gc, 0.045)
			dot(fb, sg[0], sg[1], hr * 0.07, hr * 0.04, gc.lightened(0.45), 0.05, hr * 0.06, hr * 0.05)
		stroke(fb, hc, hr, hs, [Vector2(-eu3 + 0.18, ev3 + 0.03), Vector2(eu3 - 0.18, ev3 + 0.03)], hr * 0.03, gc, 0.045)
	# talking mouth (where a face has one)
	var mouth_info: Array = []
	if not fo.get("skip_mouth", false) or sp == "frog":
		var mv2: float = -0.3 if sp == "frog" else float(fo.get("mouth_v", -0.36))
		var mps := surf(hc, hr, hs, 0.0, mv2)
		mouth_info = [mps[0], mps[1], hr * 0.11, hr * 0.085]
	# "^ ^" laughing eyes (hidden until an emote)
	var hb := GM.begin()
	if sp != "frog":
		var eu2: float = fo.get("eu", 0.37)
		var ev2: float = fo.get("ev", -0.05)
		for sx in [-1.0, 1.0]:
			var cx: float = eu2 * sx
			stroke(hb, hc, hr, hs, [Vector2(cx - 0.11, ev2 - 0.05), Vector2(cx, ev2 + 0.05), Vector2(cx + 0.11, ev2 - 0.05)], hr * 0.035, INK, 0.012)
	return [GM.commit(b), GM.commit(fb), GM.commit(eb), eo, wig, mouth_info, GM.commit(hb)]


# ================================================================ lineup hooks

## Old Rudder's figurehead: a round carved-and-painted SEAL in a little
## captain's cap, origin = head centre (r ~0.5), facing +Z. Big shiny eyes
## under a grumpy half-lid, two big bushy brows (live: see FigureBrows),
## cream whisker pads, button nose, a small frown, flippers hugging a carved
## wooden scroll collar. Nodes: FaceBody (nod pivot) > Eyes (> Lids),
## EyesHappy, BrowL, BrowR, Mouth, Life, Brows (the brow animator).
## shadow = the Gloam's dark copy (citadel phase 2): sooty palette, glowing
## magenta eyes, and no chin/mouth centre so its jaw stays visible.
## Expressions: emote(holder, "surprise" | "laugh" | "sad") also drives the
## brows and lids (surprise = brows shoot up, wide eyes).
static func crankshaw_face(holder: Node3D, shadow: bool = false) -> void:
	var root := Node3D.new()      # own pivot for nods/emotes (boat.gd rocks `holder`)
	root.name = "FaceBody"
	holder.add_child(root)
	var fur := Color("3a2a2a") if shadow else Color("a9b8cf")      # painted seal blue-grey
	var cream := Color("5b3a7a") if shadow else Color("fbf3e2")
	var wood := Color("2b1d24") if shadow else Color("b57a45")
	var gold := Color("5b3a7a") if shadow else Color("f2c23a")
	var navy := Color("1d1228") if shadow else Color("2b3456")
	var hc := Vector3.ZERO
	var hr := 0.5
	var hs := Vector3(1.0, 0.94, 0.95)
	var b := GM.begin()
	ball(b, hr, fur, hc, hs)
	# carved wooden scroll collar + gold trim: still reads as a figurehead
	torus(b, 0.2, 0.4, wood, Vector3(0, -0.42, -0.06), Vector3(-15, 0, 0), Vector3(1, 0.8, 1))
	torus(b, 0.3, 0.36, gold, Vector3(0, -0.34, -0.04), Vector3(-15, 0, 0), Vector3(1, 0.6, 1))
	var pad_x := 0.2 if shadow else 0.11
	for sx in [-1.0, 1.0]:
		# chubby whisker pads
		ball(b, 0.15, cream, Vector3(pad_x * sx, -0.17, 0.39), Vector3(1.0, 0.82, 0.78))
		# little flippers hugging the collar
		ball(b, 0.16, fur.darkened(0.08), Vector3(0.33 * sx, -0.38, 0.2), Vector3(0.42, 0.28, 1.0), Vector3(15, -28 * sx, -30 * sx))
	ball(b, 0.075, Color("1d1228") if shadow else Color("3b2a36"), Vector3(0, -0.06, 0.5), Vector3(1.3, 0.85, 0.8))   # button nose
	var chin_c := Vector3(0, -0.31, 0.32)
	var chin_r := 0.11
	var chin_s := Vector3(1.1, 0.72, 0.9)
	if not shadow:
		ball(b, chin_r, cream, chin_c, chin_s)
	# captain's cap, worn a touch back
	cyl(b, 0.29, 0.33, 0.2, navy, Vector3(0, 0.48, -0.08), Vector3(-12, 0, 0))
	cyl(b, 0.34, 0.34, 0.07, Color("3d2452") if shadow else WHITE, Vector3(0, 0.39, -0.06), Vector3(-12, 0, 0))
	box(b, Vector3(0.4, 0.035, 0.16), INK, Vector3(0, 0.37, 0.27), Vector3(10, 0, 0))
	ball(b, 0.05, gold, Vector3(0, 0.47, 0.25), Vector3(1.0, 1.0, 0.5))      # gold cap badge
	commit(root, b)
	# flat paint: spots, blush, whisker pores, nose shine, frown
	var fb := GM.begin()
	var spot := fur.darkened(0.16)
	for sp in [Vector2(-0.52, 0.3), Vector2(-0.6, 0.12), Vector2(0.56, 0.24)]:
		var ss := surf(hc, hr, hs, sp.x, sp.y)
		dot(fb, ss[0], ss[1], 0.045, 0.04, spot, 0.002)
	for sx in [-1.0, 1.0]:
		if not shadow:
			var cs := surf(hc, hr, hs, 0.47 * sx, -0.16)
			dot(fb, cs[0], cs[1], 0.07, 0.042, Color("f29aa0"), 0.002)
			var pc := Vector3(pad_x * sx, -0.17, 0.39)
			for wp in [Vector2(0.25, 0.2), Vector2(0.5, 0.05), Vector2(0.3, -0.15)]:
				var ws := surf(pc, 0.15, Vector3(1.0, 0.82, 0.78), wp.x * sx, wp.y)
				dot(fb, ws[0], ws[1], 0.013, 0.013, Color("7a6a78"), 0.0)
	dot(fb, Vector3(0.025, -0.03, 0.555), Vector3(0.2, 0.5, 1.0).normalized(), 0.022, 0.013, Color(1, 1, 1, 1) if not shadow else Color("5b3a7a"), 0.0)
	if not shadow:
		stroke(fb, chin_c, chin_r, chin_s, [Vector2(-0.4, -0.12), Vector2(0, 0.06), Vector2(0.4, -0.12)], 0.012, Color("5a2a2a"))
	commit(root, fb, "flat")
	# big cartoon eyes + a grumpy half-lid (Lids hide when he's surprised/laughing)
	var eb := GM.begin()
	var lb := GM.begin()
	var lib := GM.begin()         # the lids' ink edge
	var wb := GM.begin()          # wide-eyed lashes
	var hb := GM.begin()
	var eo := Vector3(0, 0.03, 0.42)
	var iris := Color("ff4ad8") if shadow else Color("5a3418")
	for sx in [-1.0, 1.0]:
		var s := surf(hc, hr, hs, 0.29 * sx, 0.05)
		var ep: Vector3 = (s[0] as Vector3) - eo
		eye(eb, ep, s[1], 0.11, 0.135, iris, sx, false, Vector2(0, -0.12))
		# eye()'s upper lash, on its own: it only shows when the lid is up
		dot(wb, ep, s[1], 0.132, 0.0324, INK, 0.022, 0, 0.1161)
		dot(wb, ep, s[1], 0.0374, 0.01755, INK, 0.022, sx * 0.1188, 0.1134, sx * 28.0)
		_rudder_lid(lb, lib, hc, hr, hs, s, eo, fur, sx)
		# "^ ^" for a laugh
		stroke(hb, hc - eo, hr, hs, [Vector2(0.29 * sx - 0.1, 0.0), Vector2(0.29 * sx, 0.1), Vector2(0.29 * sx + 0.1, 0.0)], 0.022, INK, 0.02)
	var en := eyes_node(root, eb, eo, 0.0)
	var lids := commit(en, lb, "noline", "Lids")      # lit like the head
	lids.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	commit(lids, lib, "flat")
	var lashes := commit(en, wb, "flat", "Lashes")
	lashes.visible = false
	var happy := Node3D.new()
	happy.name = "EyesHappy"
	happy.position = eo
	root.add_child(happy)
	commit(happy, hb, "flat")
	happy.visible = false
	# bushy brows: each its own little mesh so they can scowl, wiggle and pop
	var brow_nodes: Array = []
	var brow_rest: Array = []
	for sx in [-1.0, 1.0]:
		var bn := Node3D.new()
		bn.name = "BrowL" if sx < 0.0 else "BrowR"
		bn.position = Vector3(0.165 * sx, 0.235, 0.385)
		bn.rotation = Vector3(-0.35, 0.3 * sx, 0.0)
		root.add_child(bn)
		var bb := GM.begin()
		ball(bb, 0.075, cream, Vector3(-0.075 * sx, -0.005, 0.0), Vector3(1.0, 0.8, 0.75))
		ball(bb, 0.085, cream, Vector3(0.0, 0.015, 0.01), Vector3(1.0, 0.85, 0.8))
		ball(bb, 0.07, cream, Vector3(0.085 * sx, 0.0, -0.005), Vector3(1.05, 0.8, 0.75))
		ball(bb, 0.045, cream, Vector3(0.14 * sx, 0.03, -0.02), Vector3(1.0, 0.8, 0.75))   # wispy outer tuft
		commit(bn, bb)
		brow_nodes.append(bn)
		brow_rest.append(bn.position)
	var l := life(root, [en])
	(l as Life).happy_eyes = happy
	var fbw := FigureBrows.new()
	fbw.name = "Brows"
	fbw.life = l
	fbw.brows = brow_nodes
	fbw.rest = brow_rest
	fbw.lids = lids
	fbw.lashes = lashes
	root.add_child(fbw)
	if not shadow:
		var ms := surf(chin_c, chin_r, chin_s, 0.0, 0.0)
		var mo := mouth_node(root, (ms[0] as Vector3) + (ms[1] as Vector3) * 0.01, ms[1], 0.075, 0.06)
		talker(root, ["Old Rudder"], root, mo)


## One of Old Rudder's half-lids: a patch of the head itself, pushed out over
## the top of the eye. Its rim lies on the head and it keeps the head's own
## normals, so light and shadow carry straight on across it. `s` = the eye's
## surf() point; the grumpy lower edge dips 14 degrees towards the nose.
static func _rudder_lid(lb: Dictionary, lib: Dictionary, hc: Vector3, hr: float, hs: Vector3, s: Array, eo: Vector3, col: Color, sx: float) -> void:
	var f := _frame(s[1])
	var rad := hs * hr
	var eye_r := Vector2(0.127, 0.15)          # the eye's inked oval...
	var lid_r := eye_r * 1.18                  # ...and the lid, a rim wider
	var slope := tan(deg_to_rad(14.0)) * sx
	var edge := 0.07
	# where the tilted edge crosses the lid's oval
	var qa := lid_r.y * lid_r.y / (lid_r.x * lid_r.x) + slope * slope
	var qm := -edge * slope / qa
	var qh := sqrt(qm * qm - (edge * edge - lid_r.y * lid_r.y) / qa)
	var cols := 16
	var rows := 7
	var pv: Array = []           # rows of points, lower edge first
	var nv: Array = []
	for j in rows + 1:
		for i in cols + 1:
			var x := qm - cos(float(i) / cols * PI) * qh
			var lo := edge + slope * x
			var hi := maxf(lo, lid_r.y * sqrt(maxf(0.0, 1.0 - x * x / (lid_r.x * lid_r.x))))
			var y := lerpf(lo, hi, float(j) / rows)
			var flat_p: Vector3 = (s[0] as Vector3) + f.x * x + f.y * y
			var d := ((flat_p - hc) / rad).normalized()
			var head_p := hc + d * rad
			var n := (d / rad).normalized()
			# a little proud of the eye's layers, sinking into the head at the rim
			var k := smoothstep(1.0, 1.18, Vector2(x / eye_r.x, y / eye_r.y).length())
			pv.append(head_p + f.z * lerpf(0.036 - (head_p - flat_p).dot(f.z), -0.004, k) - eo)
			nv.append(n)
	var base: int = (lb["v"] as PackedVector3Array).size()
	var v: PackedVector3Array = lb["v"]
	var nn: PackedVector3Array = lb["n"]
	var c: PackedColorArray = lb["c"]
	var ii: PackedInt32Array = lb["i"]
	for k in pv.size():
		v.append(pv[k])
		nn.append(nv[k])
		c.append(col)
	for j in rows:
		for i in cols:
			var p0 := base + j * (cols + 1) + i
			var p1 := p0 + cols + 1
			ii.append_array(PackedInt32Array([p0, p1, p0 + 1, p0 + 1, p1, p1 + 1]))
	lb["v"] = v
	lb["n"] = nn
	lb["c"] = c
	lb["i"] = ii
	# one clean ink stroke along the lower edge
	dot(lib, (s[0] as Vector3) - eo, s[1], qh * 1.0, 0.015, INK, 0.034, qm, edge + slope * qm, 14.0 * sx)


## The figurehead's live brows (crankshaw_face): a grumpy V at rest with the
## odd one-brow "harrumph", a grumbling wiggle while he talks, shooting up on
## "surprise", relaxed on "laugh", worried on "sad". Reads its sibling Life
## (emote / talking) and only moves its own brow and lid nodes.
class FigureBrows extends Node:
	var life: Node
	var brows: Array = []         # [left, right]
	var rest: Array = []          # their rest positions
	var lids: Node3D
	var lashes: Node3D
	var t := 0.0
	var twitch_at := 2.5
	var twitch_side := 1
	var raise := 0.0
	var tilt := 1.0               # 1 = grumpy V, 0 = flat, -1 = worried
	var pop := 1.0

	func _process(delta: float) -> void:
		if brows.size() < 2 or not is_instance_valid(brows[0]) or not is_instance_valid(brows[1]):
			return
		if not (brows[0] as Node3D).is_visible_in_tree():
			return
		t += delta
		var emo := ""
		var talking := false
		if life != null and is_instance_valid(life):
			emo = str(life.get("emote"))
			talking = bool(life.get("_talking"))
		var want_raise := 0.0
		var want_tilt := 1.0
		var want_pop := 1.0
		if emo == "surprise":
			want_raise = 0.1
			want_tilt = -0.5
			want_pop = 1.15
		elif emo == "laugh":
			want_raise = 0.05
			want_tilt = 0.1
		elif emo == "sad":
			want_raise = 0.01
			want_tilt = -1.0
		elif talking:
			want_raise = 0.02 + sin(t * 7.0) * 0.025
			want_tilt = 1.0 + sin(t * 4.3) * 0.4
		var k := 1.0 - exp(-14.0 * delta)
		raise = lerpf(raise, want_raise, k)
		tilt = lerpf(tilt, want_tilt, k)
		pop = lerpf(pop, want_pop, k)
		# idle harrumph: one brow hops up now and then
		if t > twitch_at + 0.6:
			twitch_at = t + randf_range(3.0, 7.0)
			twitch_side = 0 if randf() < 0.5 else 1
		var tw := 0.0
		if t > twitch_at and emo == "" and not talking:
			tw = sin((t - twitch_at) / 0.6 * PI)
		for i in 2:
			var bn := brows[i] as Node3D
			var sx := -1.0 if i == 0 else 1.0
			var lift := tw if i == twitch_side else 0.0
			bn.position = (rest[i] as Vector3) + Vector3(0, raise + lift * 0.05, 0)
			bn.rotation.z = 0.45 * sx * tilt * (1.0 - lift * 0.8)
			bn.scale = Vector3.ONE * pop
		if lids and is_instance_valid(lids):
			var blink: bool = (lids.get_parent() as Node3D).scale.y < 0.5     # squashed shut: the lash is the line
			lids.visible = emo != "surprise" and emo != "laugh" and not blink
			lashes.visible = not lids.visible


static func lineup_animals() -> Array:
	var out: Array = []
	var kinds := ["crab", "penguin", "toucan", "hippo", "flamingo", "frog", "walrus", "seal", "pig", "goat", "otter", "turtle"]
	var sizes := {"crab": 0.55, "penguin": 0.6, "toucan": 0.5, "hippo": 0.95, "flamingo": 0.5, "frog": 0.55, "walrus": 1.0, "seal": 0.7, "pig": 0.65, "goat": 0.6, "otter": 0.55, "turtle": 0.6}
	var cols := {"crab": Color("e8553a"), "penguin": Color("2b2f45"), "toucan": Color("161018"), "hippo": Color("a99bc9"), "flamingo": Color("ff9ec4"), "frog": Color("6fcf4a"), "walrus": Color("a8743f"), "seal": Color("8d8a99"), "pig": Color("ffb3c4"), "goat": Color("f2e1c4"), "otter": Color("7a5230"), "turtle": Color("5aa05a")}
	for k in kinds:
		out.append(animal(k, cols[k], sizes[k], Color("3f6fd9")))
	out.append(animal("capybara", Color("a8794a"), 0.7, Color(0, 0, 0, 0), {"sunglasses": INK, "swim_ring": Color("ff6b5a")}))
	out.append(animal("penguin", Color("2b2f45"), 0.6, Color("3f6fd9"), {"visor": Color("ffd23f"), "paddle": Color("e0453a")}))
	out.append(animal("flamingo", Color("ff9ec4"), 0.5, Color(0, 0, 0, 0), {"sunhat": Color("fbf0d0")}))
	var furs := [Color("8a5a2b"), Color("e0913a"), Color("efe3c8")]
	var hats := [Color("e0453a"), Color("ff8fd0"), Color("3f6fd9")]
	for i in 3:
		var m := Node3D.new()
		monkey(m, furs[i], hats[i], i, false)
		out.append(m)
	var bd := Node3D.new()
	monkey(bd, Color("f2c230"), Color(), 1, true)
	out.append(bd)
	return out


static func lineup_enemies() -> Array:
	var out: Array = []
	var c := Node3D.new()
	enemy_crab(c)
	out.append(c)
	var g := Node3D.new()
	var gi := Node3D.new()
	gi.position.y = 1.2
	g.add_child(gi)
	enemy_gull(gi)
	out.append(g)
	var p := Node3D.new()
	var pi := Node3D.new()
	pi.position.y = 1.2
	p.add_child(pi)
	enemy_puffgust(pi)
	out.append(p)
	var s := Node3D.new()
	enemy_shellbrute(s)
	out.append(s)
	return out


# ================================================================ MONKEYS

## Monkeyshine monkey under `model` (origin at feet, facing +Z, ~1.6 tall,
## head centre y 1.15 so stolen hats at y 1.55 still sit on top).
## bandit = yellow thief with a domino mask and a sly grin (no hat).
static func monkey(model: Node3D, fur: Color, hat: Color, idx: int, bandit: bool = false) -> void:
	var key := "monkey|%s|%s|%d|%s" % [fur.to_html(), hat.to_html(), idx % 3, bandit]
	var meshes: Array
	if _person_cache.has(key):
		meshes = _person_cache[key]
	else:
		meshes = _monkey_bake(fur, hat, idx, bandit)
		_person_cache[key] = meshes
	var body := Node3D.new()
	body.name = "Body"
	model.add_child(body)
	ink_lod(place(body, meshes[0], "body"))
	place(body, meshes[1], "flat", "Face", FACE_VIS)
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = meshes[3]
	body.add_child(en)
	place(en, meshes[2], "flat", "", FACE_VIS)
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0, 0.32, -0.38)
	body.add_child(tail)
	place(tail, meshes[4], "body")
	life(model, [en], body, [tail], 0.03)
	# talking: monkeys answer to their (player-given) name, the thief to "Bandit"
	var hc := Vector3(0, 1.15, 0.05)
	var hr := 0.4 * (1.08 if bandit else 1.0)
	var ms := surf(hc, hr, Vector3(1.05, 0.95, 0.95), 0.0, -0.5)
	var mo := mouth_node(body, (ms[0] as Vector3) + (ms[1] as Vector3) * 0.06, ms[1], 0.045, 0.035)
	var who := model.get_parent()
	var names: Array = ["Bandit"] if bandit else []
	if who != null and who.has_method("monkey_name"):
		names.append(Callable(who, "monkey_name"))
	talker(model, names, body, mo)


static func _monkey_bake(fur: Color, hat: Color, idx: int, bandit: bool) -> Array:
	var cream := fur.lerp(Color("fbe8cc"), 0.7)
	if fur.v > 0.85:
		cream = Color("f7c9a8")
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var sc := 1.08 if bandit else 1.0
	# pear body + belly
	ball(b, 0.4 * sc, fur, Vector3(0, 0.5, 0), Vector3(1.0, 1.1, 0.92))
	ball(b, 0.28 * sc, cream, Vector3(0, 0.48, 0.23), Vector3(1.0, 1.15, 0.6))
	# feet + long dangly arms
	for sx in [-1.0, 1.0]:
		ball(b, 0.13, fur.darkened(0.1), Vector3(0.18 * sx, 0.07, 0.08), Vector3(1.0, 0.6, 1.4))
		cyl(b, 0.075, 0.06, 0.62, fur, Vector3(0.43 * sx, 0.56, 0.05), Vector3(0, 0, 20 * sx))
		ball(b, 0.1, cream, Vector3(0.54 * sx, 0.25, 0.07), Vector3(1.0, 1.1, 1.0))
	# curly tail (own mesh, wiggled by Life; pivot at the tail root)
	var tb := GM.begin()
	for k in 4:
		var a := k * 1.1 + idx * 0.4
		ball(tb, 0.085, fur, Vector3(sin(a) * 0.05 * k, k * 0.2, -cos(a * 0.6) * 0.1 - k * 0.05))
	# head: big, round, heart-shaped face mask, C ears
	var hc := Vector3(0, 1.15, 0.05)
	var hr := 0.4 * sc
	var hs := Vector3(1.05, 0.95, 0.95)
	ball(b, hr, fur, hc, hs)
	for sx in [-1.0, 1.0]:
		ball(b, hr * 0.48, cream, hc + Vector3(hr * 0.33 * sx, hr * 0.12, hr * 0.62), Vector3(1.0, 1.05, 0.55))
		ball(b, hr * 0.38, fur, hc + Vector3(hr * 1.05 * sx, hr * 0.1, 0), Vector3(0.55, 1.0, 0.9))
		ball(b, hr * 0.24, cream, hc + Vector3(hr * 1.13 * sx, hr * 0.1, 0.03), Vector3(0.45, 1.0, 0.8))
	ball(b, hr * 0.55, cream, hc + Vector3(0, -hr * 0.38, hr * 0.62), Vector3(1.25, 0.85, 0.7))
	var eo := hc + Vector3(0, 0.02, hr * 0.85)
	var o := {"eu": 0.33, "ev": 0.06, "ew": 0.2, "eh": 0.26, "iris": Color("5a3418"), "brow": fur.darkened(0.45), "blush": Color("ff8f9a"), "mouth_v": -0.5, "mood": "grin" if idx % 3 == 1 else "smile"}
	if bandit:
		o["mood"] = "grin"
		o["look"] = Vector2(0.4, 0)
		o["brow"] = INK
		stroke(fb, hc, hr, hs, [Vector2(-0.62, 0.1), Vector2(-0.3, 0.04), Vector2(0, 0.07), Vector2(0.3, 0.04), Vector2(0.62, 0.1)], hr * 0.17, INK.lightened(0.08), 0.02)
		o["eye_lift"] = 0.03
		for sx in [-1.0, 1.0]:
			var tie := surf(hc, hr, hs, 0.9 * sx, 0.1)
			ball(b, 0.06, INK, tie[0] + Vector3(0, 0, -0.08), Vector3(0.6, 1.4, 0.6), Vector3(0, 0, 30 * sx))
	face(fb, eb, eo, hc, hr, hs, o)
	if not bandit:
		cyl(b, 0.14, 0.19, 0.2, hat, hc + Vector3(0, hr * 0.92, -0.02), Vector3(-8, 0, 6))       # little fez
	return [GM.commit(b), GM.commit(fb), GM.commit(eb), eo, GM.commit(tb)]


# ================================================================ VOLLEY ANIMALS

## Beach-volleyball / resort animal. Origin at feet, facing +Z, height ~ s*2.9.
## kinds: crab penguin toucan hippo flamingo frog walrus seal pig goat otter
## turtle capybara. team = headband colour (Color(0,0,0,0) = no headband).
## extras (all optional, Colors): sunglasses, visor, sunhat, swim_ring,
## towel, paddle, sweatband (replaces the headband). Meshes cached per look.
static func animal(kind: String, col: Color, s: float, team: Color, extras: Dictionary = {}) -> Node3D:
	var key := "animal|%s|%s|%.2f|%s|%s" % [kind, col.to_html(), s, team.to_html(), var_to_str(extras)]
	var meshes: Array
	if _person_cache.has(key):
		meshes = _person_cache[key]
	else:
		meshes = _animal_bake(kind, col, s, team, extras)
		_person_cache[key] = meshes
	var n := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	ink_lod(place(body, meshes[0], "body"))
	place(body, meshes[1], "flat", "Face", FACE_VIS)
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = meshes[3]
	body.add_child(en)
	place(en, meshes[2], "flat", "", FACE_VIS)
	life(n, [en], body, [], 0.03)
	return n


static func _animal_bake(kind: String, c: Color, s: float, team: Color, ex: Dictionary = {}) -> Array:
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var light := c.lerp(Color("fff6e6"), 0.6)
	var by := s * 0.95
	var hr := s * 0.78
	var hc := Vector3(0, s * 2.05, s * 0.05)
	var hs := Vector3.ONE
	var o := {"iris": Color("3a2418"), "blush": Color("ff8f9a"), "mood": "smile", "ew": 0.17, "eh": 0.22}
	var feet := c.darkened(0.15)
	var legs_long := kind == "flamingo"
	if legs_long:
		by = s * 2.0
		hc = Vector3(0, s * 3.6, s * 0.35)
		hr = s * 0.6
	if kind == "crab":
		by = s * 0.75
		ball(b, s, c, Vector3(0, by, 0), Vector3(1.3, 0.75, 1.0))
		ball(b, s * 0.7, light, Vector3(0, by - s * 0.1, s * 0.45), Vector3(1.3, 0.6, 0.5))
		for sx in [-1.0, 1.0]:
			for k in 2:
				cyl(b, s * 0.09, s * 0.07, s * 0.7, c.darkened(0.1), Vector3(sx * s * 1.15, s * 0.3, s * (0.25 - k * 0.5)), Vector3(0, 0, 40 * sx))
			cyl(b, s * 0.1, s * 0.1, s * 0.6, c, Vector3(sx * s * 1.2, by + s * 0.25, s * 0.35), Vector3(0, 0, -50 * sx))
			ball(b, s * 0.38, c, Vector3(sx * s * 1.45, by + s * 0.65, s * 0.45), Vector3(1.0, 0.8, 1.1))
			cyl(b, s * 0.06, s * 0.07, s * 0.55, c, Vector3(sx * s * 0.32, by + s * 0.85, s * 0.35))
			ball(b, s * 0.28, Color.WHITE, Vector3(sx * s * 0.32, by + s * 1.2, s * 0.4))
		torus(b, s * 0.85, s * 1.02, team, Vector3(0, by + s * 0.1, 0), Vector3.ZERO, Vector3(1.28, 1.6, 0.98))
		var eo0 := Vector3(0, by + s * 1.2, s * 0.62)
		for sx in [-1.0, 1.0]:
			var ec := Vector3(sx * s * 0.32, by + s * 1.2, s * 0.4)
			bead_eye(eb, ec + Vector3(0, 0, s * 0.27) - eo0, Vector3.BACK, s * 0.17)
		stroke(fb, Vector3(0, by, 0), s, Vector3(1.3, 0.75, 1.0), [Vector2(-0.2, 0.0), Vector2(0, -0.12), Vector2(0.2, 0.0)], s * 0.04, INK)
		return [GM.commit(b), GM.commit(fb), GM.commit(eb), eo0]
	if kind == "turtle":
		var shc := Vector3(0, by + s * 0.1, -s * 0.35)
		ball(b, s * 1.15, Color("3f7a3f"), shc, Vector3(1.05, 0.95, 0.8))
		for k in 5:
			var a := k * TAU / 5.0
			var dn := Vector3(sin(a) * 0.45, cos(a) * 0.45, -1.0).normalized()
			dot(b, shc + Vector3(dn.x * s * 1.1, dn.y * s * 1.0, dn.z * s * 0.9), dn, s * 0.24, s * 0.24, Color("7ab85f"), 0.01)
	ball(b, s, c, Vector3(0, by, 0), Vector3(1.0, 1.05, 0.95))
	if kind != "flamingo":
		ball(b, s * 0.72, light if kind != "frog" else Color("e8f0b0"), Vector3(0, by - s * 0.05, s * 0.4), Vector3(1.0, 1.15, 0.6))
	if legs_long:
		for sx in [-1.0, 1.0]:
			cyl(b, s * 0.05, s * 0.05, s * 1.6, Color("f2a93b"), Vector3(sx * s * 0.25, s * 0.8, 0))
			ball(b, s * 0.12, Color("f2a93b"), Vector3(sx * s * 0.25, s * 0.82, 0))
			ball(b, s * 0.15, Color("f2a93b"), Vector3(sx * s * 0.25, s * 0.05, s * 0.1), Vector3(1, 0.4, 1.5))
		cyl(b, s * 0.12, s * 0.16, s * 1.1, c, Vector3(0, s * 2.95, s * 0.2), Vector3(12, 0, 0))
	else:
		var fcol := Color("f2a93b") if kind in ["penguin", "toucan"] else feet
		for sx in [-1.0, 1.0]:
			ball(b, s * 0.26, fcol, Vector3(sx * s * 0.4, s * 0.1, s * 0.2), Vector3(1.0, 0.55, 1.35))
	for sx in [-1.0, 1.0]:
		if kind in ["penguin", "toucan", "flamingo", "seal", "walrus"]:
			ball(b, s * 0.35, c.darkened(0.08), Vector3(sx * s * 0.95, by + s * 0.05, 0), Vector3(0.35, 1.0, 0.7), Vector3(0, 0, 18 * sx))
		else:
			ball(b, s * 0.24, c, Vector3(sx * s * 0.92, by + s * 0.05, s * 0.15), Vector3(0.8, 1.15, 0.8))
	if kind == "frog":
		hs = Vector3(1.25, 0.8, 1.0)
		hc.y = s * 1.85
	elif kind == "capybara":
		hs = Vector3(1.12, 0.9, 1.2)
	elif kind == "hippo" or kind == "walrus":
		hs = Vector3(1.1, 0.95, 1.0)
	ball(b, hr, c, hc, hs)
	var ht := hc.y + hr * hs.y
	var eo := hc + Vector3(0, 0, hr * 0.85)
	if kind == "frog":
		eo = hc + Vector3(0, hr * 0.6, hr * 0.55)
	match kind:
		"penguin":
			ball(b, hr * 0.8, Color.WHITE, hc + Vector3(0, -hr * 0.12, hr * 0.42), Vector3(1.0, 0.9, 0.7))
			cyl(b, 0.0, hr * 0.2, hr * 0.45, Color("ffa63a"), hc + Vector3(0, -hr * 0.18, hr * 1.1), Vector3(90, 0, 0), 8, Vector3(1.3, 1, 0.7))
			o["skip_mouth"] = true
		"toucan":
			ball(b, hr * 0.6, Color.WHITE, hc + Vector3(0, -hr * 0.3, hr * 0.5), Vector3(1.2, 0.8, 0.6))
			cyl(b, hr * 0.12, hr * 0.32, hr * 1.0, Color("ffa63a"), hc + Vector3(0, -hr * 0.15, hr * 1.35), Vector3(95, 0, 0), 10, Vector3(0.9, 1, 1.2))
			ball(b, hr * 0.14, Color("e0453a"), hc + Vector3(0, -hr * 0.22, hr * 1.85))
			o["skip_mouth"] = true
			o["eu"] = 0.42
		"flamingo":
			cyl(b, hr * 0.12, hr * 0.25, hr * 0.7, Color("fbf6ea"), hc + Vector3(0, -hr * 0.2, hr * 1.1), Vector3(110, 0, 0), 8)
			ball(b, hr * 0.13, INK, hc + Vector3(0, -hr * 0.42, hr * 1.42))
			o["skip_mouth"] = true
			o["eu"] = 0.42
			for k in 3:
				ball(b, hr * 0.15, c.lightened(0.15), hc + Vector3(0, hr * 0.95, -hr * 0.1 - k * hr * 0.2), Vector3(0.5, 1.3, 0.5), Vector3(-30 - k * 10, 0, 0))
		"hippo", "pig":
			var mz := surf(hc, hr, hs, 0, -0.35)
			var snout := c.lightened(0.18)
			var mp: Vector3 = mz[0]
			if kind == "hippo":
				ball(b, hr * 0.62, snout, mp + Vector3(0, -hr * 0.05, -hr * 0.2), Vector3(1.35, 0.85, 0.9))
			else:
				cyl(b, hr * 0.3, hr * 0.32, hr * 0.3, snout, mp + Vector3(0, hr * 0.05, -hr * 0.02), Vector3(90, 0, 0), 14, Vector3(1.15, 1, 0.85))
			for sx in [-1.0, 1.0]:
				ball(b, hr * 0.07, c.darkened(0.4), mp + Vector3(sx * hr * 0.12, hr * 0.06, hr * (0.36 if kind == "hippo" else 0.14)), Vector3(1, 1.3, 0.4))
				if kind == "pig":
					cyl(b, 0.0, hr * 0.28, hr * 0.42, c, hc + Vector3(sx * hr * 0.62, hr * 0.78, 0), Vector3(-20, 0, -30 * sx), 4)
				else:
					ball(b, hr * 0.17, c, hc + Vector3(sx * hr * 0.6, hr * 0.85, -hr * 0.1))
			o["ev"] = 0.15
			o["mouth_v"] = -0.62
		"frog":
			o["skip_mouth"] = true
			for sx in [-1.0, 1.0]:
				var dc: Vector3 = Vector3(hr * 0.55 * sx, hc.y + hr * 0.55, hr * 0.25)
				ball(b, hr * 0.42, c, dc)
				var es := surf(dc, hr * 0.42, Vector3.ONE, 0.0, 0.05)
				eye(eb, es[0] - eo, es[1], hr * 0.22, hr * 0.27, Color("4a3020"), sx, true)
			stroke(fb, hc, hr, hs, [Vector2(-0.5, -0.12), Vector2(-0.25, -0.3), Vector2(0, -0.34), Vector2(0.25, -0.3), Vector2(0.5, -0.12)], hr * 0.035, INK)
		"walrus", "seal", "otter":
			var mz2 := surf(hc, hr, hs, 0, -0.3)
			var mp2: Vector3 = mz2[0]
			var mc := light if kind != "seal" else c.lightened(0.25)
			for sx in [-1.0, 1.0]:
				ball(b, hr * 0.3, mc, mp2 + Vector3(sx * hr * 0.2, 0, -hr * 0.05), Vector3(1, 0.85, 0.8))
				if kind == "walrus":
					cyl(b, hr * 0.08, hr * 0.02, hr * 0.7, Color("fbf6ea"), mp2 + Vector3(sx * hr * 0.2, -hr * 0.45, hr * 0.12), Vector3(-10, 0, 0), 8)
				for k in 2:
					var ws := surf(hc, hr, hs, sx * 0.4, -0.3 - k * 0.08)
					dot(fb, ws[0], ws[1], hr * 0.16, hr * 0.018, INK, 0.03, sx * hr * 0.06, 0, -8.0 * sx + k * 14.0 * sx)
				if kind == "otter":
					ball(b, hr * 0.2, c.darkened(0.1), hc + Vector3(sx * hr * 0.75, hr * 0.6, -hr * 0.05), Vector3(1, 0.85, 0.6))
			ball(b, hr * 0.14, INK.lightened(0.15), mp2 + Vector3(0, hr * 0.17, hr * 0.12), Vector3(1.3, 0.85, 0.8))
			o["bead"] = true
			o["ew"] = 0.14
			o["ev"] = 0.08
			o["mouth_v"] = -0.55
		"goat":
			for sx in [-1.0, 1.0]:
				for k in 3:
					ball(b, hr * (0.2 - k * 0.035), Color("b8a07a"), hc + Vector3(sx * hr * (0.45 + k * 0.18), hr * (0.85 + k * 0.12 - k * k * 0.06), -hr * (0.1 + k * 0.22)))
				ball(b, hr * 0.22, c.darkened(0.06), hc + Vector3(sx * hr * 1.0, hr * 0.1, 0), Vector3(1.4, 0.55, 0.7), Vector3(0, 0, -20 * sx))
			ball(b, hr * 0.22, Color("fbf6ea"), hc + Vector3(0, -hr * 0.95, hr * 0.5), Vector3(0.7, 1.3, 0.7))
			o["iris"] = Color("8a6a2a")
		"turtle":
			o["mood"] = "sleepy"
		"capybara":
			o["bead"] = true
			o["ew"] = 0.12
			o["eu"] = 0.42
			o["ev"] = 0.14
			o["mood"] = "sleepy"
			o["mouth_v"] = -0.6
			var cz := surf(hc, hr, hs, 0, -0.25)
			ball(b, hr * 0.55, c.darkened(0.08), (cz[0] as Vector3) + Vector3(0, -0.02, -hr * 0.15), Vector3(1.15, 0.8, 0.9))
			ball(b, hr * 0.14, INK.lightened(0.2), (cz[0] as Vector3) + Vector3(0, hr * 0.08, hr * 0.38), Vector3(1.6, 0.7, 0.6))
			for sx in [-1.0, 1.0]:
				ball(b, hr * 0.15, c.darkened(0.2), hc + Vector3(sx * hr * 0.62, hr * 0.8, -hr * 0.1), Vector3(1, 0.8, 0.6))
	if kind != "frog":
		face(fb, eb, eo, hc, hr, hs, o)
	var band: Color = ex.get("sweatband", team)
	var hatted := ex.has("visor") or ex.has("sunhat")
	if not legs_long and kind != "frog" and band.a > 0.0 and not hatted:
		torus(b, hr * 0.9, hr * 1.04, band, Vector3(0, ht - hr * 0.5, hc.z), Vector3(-6, 0, 0), Vector3(hs.x, 1.4, hs.z))
	# --- resort / sports extras
	if ex.has("visor"):
		var vc: Color = ex["visor"]
		torus(b, hr * 0.9, hr * 1.04, vc, Vector3(0, ht - hr * 0.5, hc.z), Vector3(-6, 0, 0), Vector3(hs.x, 1.4, hs.z))
		ball(b, 1.0, vc, hc + Vector3(0, hr * 0.45, hr * 1.05), Vector3(hr * 0.6, 0.03, hr * 0.4), Vector3(-12, 0, 0))
	if ex.has("sunhat"):
		var shc: Color = ex["sunhat"]
		cyl(b, hr * 1.7, hr * 1.75, 0.04, shc, Vector3(0, ht - hr * 0.25, hc.z), Vector3(-6, 0, 0))
		ball(b, hr * 0.85, shc, Vector3(0, ht - hr * 0.2, hc.z), Vector3(1, 0.55, 1))
	if ex.has("swim_ring"):
		torus(b, s * 0.95, s * 1.3, ex["swim_ring"], Vector3(0, by - s * 0.1, 0), Vector3(-6, 0, 0))
	if ex.has("towel"):
		box(b, Vector3(s * 0.5, s * 0.12, s * 1.6), ex["towel"], Vector3(-s * 0.55, by + s * 0.75, 0), Vector3(0, 0, 25))
	if ex.has("paddle"):
		var hp := Vector3(s * 0.95, by - s * 0.1, s * 0.3)
		cyl(b, s * 0.05, s * 0.05, s * 0.35, Color("3a2a24"), hp + Vector3(0, s * 0.15, 0), Vector3.ZERO, 8)
		ball(b, 1.0, ex["paddle"], hp + Vector3(0, s * 0.55, 0), Vector3(s * 0.32, s * 0.38, s * 0.05))
	if ex.has("sunglasses") and kind != "crab":
		var gc: Color = ex["sunglasses"]
		var eu4: float = o.get("eu", 0.37)
		var ev4: float = o.get("ev", -0.05)
		for sx in [-1.0, 1.0]:
			var sg := surf(hc, hr, hs, eu4 * sx, ev4)
			dot(fb, sg[0], sg[1], hr * 0.2, hr * 0.15, gc, 0.045)
			dot(fb, sg[0], sg[1], hr * 0.07, hr * 0.04, gc.lightened(0.45), 0.05, hr * 0.06, hr * 0.05)
		stroke(fb, hc, hr, hs, [Vector2(-eu4 + 0.18, ev4 + 0.03), Vector2(eu4 - 0.18, ev4 + 0.03)], hr * 0.03, gc, 0.045)
	return [GM.commit(b), GM.commit(fb), GM.commit(eb), eo]


# ================================================================ ENEMIES
## Goofy-menacing baddies (Bokoblin energy): chunky, cross brows, pouty
## frowns, pirate bandanas. Readable as bad guys, never creepy.

const BANDANA := Color("5b2a7a")


## Stalk-eyed beach crab. Builds under `model` (origin at feet, +Z forward).
## Returns {"claw_l", "claw_r"} pivots at (+-0.6, 0.6, 0.55).
static func enemy_crab(model: Node3D) -> Dictionary:
	var red := Color("e0533a")
	var belly := Color("f7c8a0")
	var b := GM.begin()
	var fb := GM.begin()
	var eb := GM.begin()
	var bc := Vector3(0, 0.55, 0)
	var bs := Vector3(1.25, 0.7, 1.0)
	ball(b, 0.62, red, bc, bs)
	ball(b, 0.45, belly, bc + Vector3(0, -0.1, 0.3), Vector3(1.35, 0.55, 0.7))
	# pirate bandana knotted on the back of the shell
	ball(b, 0.6, BANDANA, bc + Vector3(0, 0.13, -0.08), Vector3(1.2, 0.55, 0.92))
	# legs
	for sx in [-1.0, 1.0]:
		for i in 2:
			cyl(b, 0.07, 0.05, 0.5, red.darkened(0.2), Vector3(0.68 * sx, 0.25, -0.22 + i * 0.36), Vector3(0, 0, 50 * sx), 8)
		# eye stalks + eyeballs
		cyl(b, 0.05, 0.06, 0.42, red, Vector3(0.2 * sx, 0.98, 0.32), Vector3(10, 0, 8 * sx), 8)
		ball(b, 0.17, Color.WHITE, Vector3(0.22 * sx, 1.24, 0.36))
	commit(model, b)
	var eo := Vector3(0, 1.24, 0.52)
	for sx in [-1.0, 1.0]:
		var ec := Vector3(0.22 * sx, 1.24, 0.36)
		var es := surf(ec, 0.17, Vector3.ONE, -0.12 * sx, -0.05)
		bead_eye(eb, es[0] - eo, es[1], 0.085)
		# grumpy slanted lid
		dot(eb, es[0] - eo, es[1], 0.13, 0.06, red, 0.03, 0, 0.085, 24.0 * sx)
		dot(eb, es[0] - eo, es[1], 0.13, 0.015, INK, 0.032, 0, 0.03, 24.0 * sx)
	stroke(fb, bc, 0.62, bs, [Vector2(-0.22, -0.1), Vector2(-0.1, -0.04), Vector2(0, -0.08), Vector2(0.1, -0.04), Vector2(0.22, -0.1)], 0.022, INK)
	for sx in [-1.0, 1.0]:
		var ch := surf(bc, 0.62, bs, 0.42 * sx, -0.08)
		dot(fb, ch[0], ch[1], 0.07, 0.04, Color("ff8f8f"), 0.002)
	commit(model, fb, "flat")
	var en := eyes_node(model, eb, eo, FACE_VIS)
	var claws := []
	for sx in [-1.0, 1.0]:
		var c := Node3D.new()
		c.position = Vector3(0.6 * sx, 0.6, 0.55)
		model.add_child(c)
		var cb := GM.begin()
		ball(cb, 0.3, red.lightened(0.08), Vector3(0, 0, 0.18), Vector3(1.0, 0.8, 1.2))
		ball(cb, 0.17, red.lightened(0.15), Vector3(0, 0.07, 0.48), Vector3(0.8, 0.6, 1.5), Vector3(-12, 0, 0))   # upper pincer
		ball(cb, 0.13, red, Vector3(0, -0.1, 0.42), Vector3(0.8, 0.55, 1.4), Vector3(14, 0, 0))                    # lower pincer
		commit(c, cb)
		claws.append(c)
	life(model, [en], null, [], 0.0)
	return {"claw_l": claws[0], "claw_r": claws[1]}


## Pirate seagull dive-bomber, body centred at origin, +Z forward.
## Returns {"wing_l", "wing_r"} pivots at (+-0.3, 0.1, 0).
static func enemy_gull(model: Node3D) -> Dictionary:
	var w := Color("ece7f4")
	var grey := Color("6d6488")
	var beak := Color("f2a93b")
	var b := GM.begin()
	ball(b, 0.45, w, Vector3(0, 0, -0.05), Vector3(0.85, 0.8, 1.3))
	var hc := Vector3(0, 0.3, 0.5)
	var hr := 0.34
	ball(b, hr, w, hc)
	# bandana + knot tails
	ball(b, hr * 1.04, BANDANA, hc + Vector3(0, hr * 0.32, -0.02), Vector3(1.0, 0.62, 1.0))
	# chunky hooked beak
	cyl(b, 0.06, 0.12, 0.34, beak, hc + Vector3(0, -0.06, hr + 0.12), Vector3(90, 0, 0), 10, Vector3(1, 0.75, 1))
	# tail + tucked feet
	cyl(b, 0.2, 0.04, 0.3, grey, Vector3(0, 0.05, -0.65), Vector3(-80, 0, 0), 6, Vector3(1, 1, 0.3))
	commit(model, b)
	var fb := GM.begin()
	var eb := GM.begin()
	var eo := hc + Vector3(0, 0.03, hr * 0.85)
	face(fb, eb, eo, hc, hr, Vector3.ONE, {"eu": 0.42, "ev": 0.05, "ew": 0.2, "eh": 0.24, "iris": Color("c21f5a"), "mood": "mean", "brow": INK, "skip_mouth": true, "lash": false})
	commit(model, fb, "flat")
	var en := eyes_node(model, eb, eo, FACE_VIS)
	var wings := []
	for sx in [-1.0, 1.0]:
		var wp := Node3D.new()
		wp.position = Vector3(0.3 * sx, 0.1, 0)
		model.add_child(wp)
		var wb := GM.begin()
		ball(wb, 0.7, grey, Vector3(0.62 * sx, 0, 0), Vector3(1.0, 0.09, 0.45))
		ball(wb, 0.3, grey.darkened(0.35), Vector3(1.15 * sx, 0, -0.06), Vector3(1.0, 0.1, 0.6))
		ball(wb, 0.3, w, Vector3(0.25 * sx, 0.02, 0.08), Vector3(1.0, 0.14, 0.8))
		commit(wp, wb)
		wings.append(wp)
	life(model, [en], null, [], 0.0)
	return {"wing_l": wings[0], "wing_r": wings[1]}


## Puffgust: a grumpy little storm cloud with puffed cheeks, origin centre.
static func enemy_puffgust(model: Node3D) -> void:
	var c := Color("8a7fc0")
	var b := GM.begin()
	ball(b, 0.6, c, Vector3.ZERO)
	ball(b, 0.42, c.lightened(0.1), Vector3(0.5, 0.15, -0.05))
	ball(b, 0.42, c.lightened(0.1), Vector3(-0.5, 0.1, -0.05))
	ball(b, 0.38, c.darkened(0.08), Vector3(0, 0.48, -0.1))
	for sx in [-1.0, 1.0]:
		ball(b, 0.2, c.lightened(0.2), Vector3(0.3 * sx, -0.15, 0.42), Vector3(1, 0.85, 0.7))   # puffed cheeks
	# little lightning-bolt tuft
	cyl(b, 0.0, 0.08, 0.3, Color("ffd23f"), Vector3(-0.1, 0.85, -0.1), Vector3(0, 0, 25), 4)
	commit(model, b)
	var fb := GM.begin()
	var eb := GM.begin()
	var eo := Vector3(0, 0.1, 0.55)
	face(fb, eb, eo, Vector3.ZERO, 0.6, Vector3.ONE, {"eu": 0.34, "ev": 0.12, "ew": 0.21, "eh": 0.26, "iris": Color("3a2a6a"), "mood": "mean", "brow": INK, "skip_mouth": true, "lash": false})
	var ms := surf(Vector3.ZERO, 0.6, Vector3.ONE, 0, -0.2)
	dot(fb, ms[0], ms[1], 0.07, 0.08, Color("3a1a2a"), 0.004)      # blowing "o"
	for sx in [-1.0, 1.0]:
		var bl := surf(Vector3.ZERO, 0.6, Vector3.ONE, 0.5 * sx, -0.18)
		dot(fb, bl[0], bl[1], 0.08, 0.045, Color("ff9ec4"), 0.004)
	commit(model, fb, "flat")
	var en := eyes_node(model, eb, eo, FACE_VIS)
	life(model, [en], null, [], 0.0)


## Shellbrute: big hermit-crab bruiser in a navy spiral shell. Origin at feet.
static func enemy_shellbrute(model: Node3D) -> void:
	var skin := Color("e8b070")
	var shell := Color("3d4a6b")
	var b := GM.begin()
	ball(b, 1.0, skin, Vector3(0, 0.6, 0), Vector3(1.0, 0.55, 1.1))
	ball(b, 1.05, shell, Vector3(0, 0.98, -0.1), Vector3(1.05, 0.8, 1.1))
	ball(b, 0.55, shell.lightened(0.22), Vector3(0, 1.62, -0.12), Vector3(1.1, 0.55, 1.1))
	cyl(b, 0.0, 0.16, 0.45, Color("f4efe2"), Vector3(0, 2.05, -0.1), Vector3(-10, 0, 0), 8)
	for sx in [-1.0, 1.0]:
		for i in 2:
			cyl(b, 0.1, 0.08, 0.7, skin.darkened(0.2), Vector3(0.9 * sx, 0.3, -0.3 + i * 0.6), Vector3(0, 0, 55 * sx), 8)
		ball(b, 0.3, skin.darkened(0.05), Vector3(0.62 * sx, 0.55, 0.95), Vector3(1.0, 0.8, 1.1))      # stubby fists
	# head poking out of the shell
	var hc := Vector3(0, 0.82, 0.95)
	var hr := 0.46
	ball(b, hr, skin, hc)
	ball(b, hr * 0.32, skin.darkened(0.1), hc + Vector3(0, -hr * 0.1, hr * 0.98), Vector3(1.2, 0.9, 0.8))   # big nose
	ball(b, hr * 0.9, BANDANA, hc + Vector3(0, hr * 0.42, -0.04), Vector3(1.12, 0.55, 1.08))
	commit(model, b)
	var fb := GM.begin()
	var eb := GM.begin()
	var eo := hc + Vector3(0, 0.08, hr * 0.85)
	face(fb, eb, eo, hc, hr, Vector3.ONE, {"eu": 0.4, "ev": 0.16, "ew": 0.23, "eh": 0.27, "iris": Color("c23a2a"), "mood": "mean", "brow": INK, "mouth_v": -0.48, "lash": false})
	commit(model, fb, "flat")
	var en := eyes_node(model, eb, eo, FACE_VIS)
	life(model, [en], null, [], 0.0)


# ================================================================ CRITTERS

## One cute bead eye stuck on a round head (centre hc, radius hr) at the
## direction of `at`. Blinks (eyes on the same parent share one Life).
static func critter_eye(parent: Node3D, at: Vector3, hc: Vector3, hr: float, er: float, iris: Color = Color("2a1d24")) -> Node3D:
	var n := (at - hc).normalized()
	var p := hc + n * hr
	var en := Node3D.new()
	en.name = "Eye"
	en.position = p
	parent.add_child(en)
	var eb := GM.begin()
	bead_eye(eb, Vector3.ZERO, n, er, iris)
	commit(en, eb, "flat", "", 40.0)
	var l := parent.get_node_or_null("Life")
	if l == null:
		life(parent, [en], null, [], 0.0)
	else:
		l.eyes.append(en)
	return en


## A single big anime eye for a boss/large creature, as its own blinking
## "Eye" node at pos facing n. lid > 0 adds a slanted grumpy lid (lid colour).
static func boss_eye(parent: Node3D, pos: Vector3, n: Vector3, w: float, h: float, iris: Color, sx: float, look: Vector2 = Vector2.ZERO, lid: Color = Color(0, 0, 0, 0)) -> Node3D:
	var nn := n.normalized()
	var en := Node3D.new()
	en.name = "Eye"
	en.position = pos + nn * w * 0.15     # clear the curvature of a big body
	parent.add_child(en)
	var eb := GM.begin()
	eye(eb, Vector3.ZERO, nn, w, h, iris, sx, true, look)
	if lid.a > 0.0:
		dot(eb, Vector3.ZERO, nn, w * 1.3, h * 0.55, lid, 0.03, 0, h * 0.75, 22.0 * sx)
		dot(eb, Vector3.ZERO, nn, w * 1.3, h * 0.12, INK, 0.032, 0, h * 0.28, 22.0 * sx)
	commit(en, eb, "flat", "", 80.0)
	var l := parent.get_node_or_null("Life")
	if l == null:
		life(parent, [en], null, [], 0.0)
	else:
		l.eyes.append(en)
	return en


# ================================================================ SPOUT

## Spout, Pell's cheerful-but-nervous robot water tank (worn on Wren's back).
## CONTRACT (waterpack.gd animates these): returns "SpoutModel" under root,
## origin = tank centre, face on -Z (looks back, away from Wren), children
## "Eyes" (blink by scale.y), "Bulb" (antenna light), "Nozzle" (spray tip
## at its origin, pointing +Z over the right shoulder).
static func spout(root: Node3D) -> Node3D:
	const TEAL := Color("3fb8b0")
	const BRASS := Color("d9a84a")
	var m := Node3D.new()
	m.name = "SpoutModel"
	root.add_child(m)
	var b := GM.begin()
	# chubby rounded tank
	cyl(b, 0.215, 0.225, 0.36, TEAL, Vector3.ZERO)
	ball(b, 0.215, TEAL, Vector3(0, 0.18, 0), Vector3(1, 0.62, 1))
	ball(b, 0.225, TEAL.darkened(0.2), Vector3(0, -0.18, 0), Vector3(1, 0.45, 1))
	for y in [-0.12, 0.12]:
		torus(b, 0.2, 0.245, BRASS, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	# water gauge window on the right side + rivets
	# little stubby arms with brass mitts
	for sx in [-1.0, 1.0]:
		ball(b, 0.06, TEAL.lightened(0.1), Vector3(0.24 * sx, -0.02, -0.04), Vector3(0.8, 1.2, 0.8), Vector3(0, 0, 25 * sx))
	# shoulder straps (towards Wren, +Z)
	for sx in [-1.0, 1.0]:
		box(b, Vector3(0.05, 0.36, 0.03), Color("6b4423"), Vector3(0.12 * sx, 0.04, 0.22))
	# hover jets below
	for x in [-0.09, 0.09]:
		cyl(b, 0.045, 0.06, 0.12, BRASS, Vector3(x, -0.3, 0), Vector3.ZERO, 10)
	# antenna stalk + porthole face rim
	cyl(b, 0.012, 0.012, 0.16, BRASS, Vector3(0.08, 0.36, 0), Vector3.ZERO, 6)
	torus(b, 0.12, 0.15, BRASS, Vector3(0, 0.01, -0.21), Vector3(90, 0, 0), Vector3(1, 0.6, 1))
	commit(m, b)
	# face screen (flat): dark glass, nervous brows, wobbly smile, sweat drop
	var fb := GM.begin()
	var fc := Vector3(0, 0.01, -0.222)
	var nz := Vector3(0, 0, -1)
	dot(fb, fc, nz, 0.122, 0.122, Color("1b2a44"), 0.0)
	for sx in [-1.0, 1.0]:
		# nz faces -Z so local +x is world -x: mirror with -sx
		dot(fb, fc, nz, 0.028, 0.007, Color("9ff0ff"), 0.006, -sx * 0.05, 0.065, 18.0 * sx)
	for k in 5:
		var u := -0.03 + k * 0.015
		dot(fb, fc, nz, 0.007, 0.007, Color("9ff0ff"), 0.006, u, -0.045 + (0.006 if k % 2 == 0 else 0.0))
	commit(m, fb, "flat")
	# big glowing eyes in their own node (waterpack.gd blinks it)
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = fc + Vector3(0, 0.015, 0)
	m.add_child(en)
	var eb := GM.begin()
	for sx in [-1.0, 1.0]:
		eye(eb, Vector3(sx * 0.048, 0, 0), nz, 0.034, 0.042, Color("37c8f0"), -sx, false, Vector2(0, 0.3))
	var emi := commit(en, eb, "flat")
	emi.translate(Vector3(0, 0, -0.004))
	var bulb := MeshInstance3D.new()
	bulb.name = "Bulb"
	bulb.mesh = Toon.sphere_mesh(0.035, -1.0, 10, 5)
	bulb.material_override = Toon.mat(Color("ff6b5a"), false, 1.4)
	bulb.position = Vector3(0.08, 0.46, 0)
	m.add_child(bulb)
	var noz := Node3D.new()
	noz.name = "Nozzle"
	noz.position = Vector3(0.14, 0.3, 0.05)
	m.add_child(noz)
	var nb := GM.begin()
	cyl(nb, 0.035, 0.05, 0.26, BRASS, Vector3(0, 0, 0.13), Vector3(90, 0, 0), 10)
	commit(noz, nb)
	return m


# ================================================================ GLOAMWING

## The Gloamwing (the big bad bird that steals Rook), body radius ~1 at the
## origin, facing +Z. Stormy purple, golden hooked beak, crimson crest,
## glowing magenta scowl. Returns [wing_l, wing_r] pivots at (+-0.7, 0.3, 0)
## whose feathers extend along +-X (flap them on Z).
static func gloamwing(m: Node3D) -> Array:
	var dark := Color("2a1838")
	var mid := Color("3d2452")
	var lite := Color("6b4a8a")
	var gold := Color("e0b040")
	var crest := Color("c21f5a")
	var b := GM.begin()
	ball(b, 1.0, dark, Vector3.ZERO, Vector3(0.9, 0.82, 1.45))
	ball(b, 0.72, lite, Vector3(0, -0.18, 0.72), Vector3(1.0, 0.95, 0.8))      # chest fluff
	var hc := Vector3(0, 0.55, 1.4)
	var hr := 0.62
	ball(b, hr, dark, hc)
	# crest: three swept crimson plumes
	for k in 3:
		cyl(b, 0.0, 0.13 - k * 0.02, 0.8 - k * 0.12, crest, hc + Vector3((k - 1) * 0.16, hr * 0.85, -0.25 - k * 0.05), Vector3(-55 + k * 6, 0, (k - 1) * -14), 8)
	# hooked golden beak
	cyl(b, 0.05, 0.26, 0.7, gold, hc + Vector3(0, -0.12, hr + 0.28), Vector3(100, 0, 0), 12, Vector3(1, 0.85, 1))
	cyl(b, 0.06, 0.0, 0.2, gold.darkened(0.15), hc + Vector3(0, -0.26, hr + 0.6), Vector3(-20, 0, 0), 8)
	# tail fan
	for k in 5:
		var a := -0.6 + k * 0.3
		ball(b, 0.55, mid if k % 2 == 0 else dark, Vector3(sin(a) * 0.6, 0.05, -1.5 - cos(a) * 0.5), Vector3(0.35, 0.08, 1.0), Vector3(0, rad_to_deg(a), 0))
	# talons
	for sx in [-1.0, 1.0]:
		cyl(b, 0.06, 0.07, 0.6, gold, Vector3(0.38 * sx, -0.95, 0.25), Vector3.ZERO, 8)
		ball(b, 0.16, gold, Vector3(0.38 * sx, -1.27, 0.33), Vector3(1.0, 0.45, 1.4))
	commit(m, b)
	var fb := GM.begin()
	var eb := GM.begin()
	var eo := hc + Vector3(0, 0.1, hr * 0.8)
	face(fb, eb, eo, hc, hr, Vector3.ONE, {"eu": 0.42, "ev": 0.16, "ew": 0.26, "eh": 0.29, "iris": Color("ff4ad8"), "mood": "mean", "brow": crest.darkened(0.3), "skip_mouth": true, "lash": false})
	for sx in [-1.0, 1.0]:
		var s := surf(hc, hr, Vector3.ONE, 0.42 * sx, 0.16)
		dot(eb, (s[0] as Vector3) - eo, s[1], hr * 0.32, hr * 0.14, dark.lightened(0.05), 0.03, 0, hr * 0.22, 22.0 * sx)
		dot(eb, (s[0] as Vector3) - eo, s[1], hr * 0.32, hr * 0.035, INK, 0.032, 0, hr * 0.09, 22.0 * sx)
	commit(m, fb, "flat")
	var en := eyes_node(m, eb, eo, 0.0)
	var wings: Array = []
	for sx in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(0.7 * sx, 0.3, 0)
		m.add_child(w)
		var wb := GM.begin()
		ball(wb, 1.0, mid, Vector3(1.2 * sx, 0, 0.1), Vector3(1.3, 0.14, 0.85))
		for k in 4:
			var x := 1.9 + k * 0.85
			ball(wb, 1.0, mid if k % 2 == 0 else dark, Vector3(x * sx, 0.02 * k, -0.35 - k * 0.12), Vector3(0.55, 0.1, 1.15 - k * 0.1), Vector3(0, -sx * (8 + k * 6), 0))
		ball(wb, 1.0, lite, Vector3(4.9 * sx, 0.06, -0.85), Vector3(0.45, 0.09, 0.8), Vector3(0, -sx * 30, 0))
		commit(w, wb)
		wings.append(w)
	life(m, [en], null, [], 0.0)
	return wings


# ================================================================ HORSES

## Flat anime eye for horse.gd, built into its existing blinking eye node `e`
## (side = -1 left / +1 right). Same kit as the rest of the cast.
static func horse_eye(e: Node3D, side: float, iris: Color = Color("5a3418")) -> void:
	var n := Vector3(0.8 * side, 0.25, 0.55).normalized()
	var eb := GM.begin()
	eye(eb, n * 0.035, n, 0.07, 0.085, iris, side, true, Vector2(0, 0.1))
	commit(e, eb, "flat", "", FACE_VIS)
