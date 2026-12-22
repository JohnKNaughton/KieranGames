extends Node3D
## BIOSLOP effects (CORE). Pooled CPU particles drawn by two MultiMeshes (blobs and
## confetti chips) plus a small pool of floating Label3D texts. No real lights.
##   main.fx.explosion(at: Vector3, radius: float = 2.0)
##   main.fx.goo(at, n = 12, col = slime green)    # goo burst (enemy pops)
##   main.fx.confetti(at, n = 16)
##   main.fx.spark(at, col)                         # bullet impact
##   main.fx.muzzle(at, dir: Vector3, col)
##   main.fx.puff(at, col = grey, n = 4)            # dust / smoke
##   main.fx.splash(at)                             # water entry
##   main.fx.text(at, text, col = white, size = 1.0)  # floating "+100", "1UP"
##   main.fx.blob(at, vel, size, life, col, g = 0.0, size_end = 0.0, drag = 0.0)  # raw
##   main.fx.chip(at, vel, size, life, col, g = 9.0)                              # raw

const CAP_BLOB := 700
const CAP_CHIP := 500
const CAP_RING := 48
const CAP_TEXT := 20

const SH_BLOB := """
shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_opaque;
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb * mix(0.55, 1.18, smoothstep(0.0, 0.8, f));
	ALPHA = COLOR.a * mix(0.7, 1.0, f);   // ART (QA7 V-1): booms carry alpha; soft edges
}
"""
const SH_CHIP := """
shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""
const SH_RING := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb * mix(0.9, 1.55, f);
	ALPHA = COLOR.a;
}
"""
const CONFETTI := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f"), Color("ff7ad9"), Color("ffffff")]

var main: Node
var blobs: Array = []
var chips: Array = []
var rings: Array = []
var mm_b: MultiMesh
var mm_c: MultiMesh
var mm_r: MultiMesh
var texts: Array = []
var _ti := 0
var _amb_cd := 0.0
var _rng := RandomNumberGenerator.new()


func _mm(mesh: Mesh, code: String) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-100000, -100000, -50), Vector3(200000, 200000, 100))
	add_child(mi)
	return mm


func _ready() -> void:
	_rng.randomize()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mm_b = _mm(sm, SH_BLOB)
	mm_b.instance_count = CAP_BLOB
	mm_b.visible_instance_count = 0
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 0.15)
	mm_c = _mm(bm, SH_CHIP)
	mm_c.instance_count = CAP_CHIP
	mm_c.visible_instance_count = 0
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 6
	mm_r = _mm(tm, SH_RING)
	mm_r.instance_count = CAP_RING
	mm_r.visible_instance_count = 0
	for i in CAP_TEXT:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = false
		l.pixel_size = 0.012
		l.font_size = 64
		l.outline_size = 18
		l.outline_modulate = Color(0.1, 0.07, 0.13)
		l.visible = false
		l.render_priority = 10
		l.outline_render_priority = 9
		add_child(l)
		texts.append({"l": l, "age": 0.0, "life": 0.0})


func clear() -> void:
	blobs.clear()
	chips.clear()
	rings.clear()
	for t in texts:
		(t["l"] as Label3D).visible = false
		t["life"] = 0.0
	mm_b.visible_instance_count = 0
	mm_c.visible_instance_count = 0
	if mm_r != null:
		mm_r.visible_instance_count = 0


func _rv(spd: float) -> Vector3:
	var a := _rng.randf() * TAU
	return Vector3(cos(a), sin(a), 0.0) * spd * _rng.randf_range(0.4, 1.0)


func blob(at: Vector3, vel: Vector3, size: float, life: float, col: Color, g: float = 0.0, size_end: float = 0.0, drag: float = 0.0) -> void:
	if blobs.size() >= CAP_BLOB:
		blobs.pop_front()
	blobs.append({"p": at, "v": vel, "s0": size, "s1": size_end, "life": life, "age": 0.0, "c": col, "g": g, "drag": drag})


func chip(at: Vector3, vel: Vector3, size: float, life: float, col: Color, g: float = 9.0) -> void:
	if chips.size() >= CAP_CHIP:
		chips.pop_front()
	chips.append({"p": at, "v": vel, "s": size, "life": life, "age": 0.0, "c": col, "g": g,
		"rot": Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0), "spin": Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-4, 4))})


func ring(at: Vector3, r0: float, r1: float, life: float, col: Color) -> void:
	if rings.size() >= CAP_RING:
		rings.pop_front()
	at.z = minf(at.z, -0.75)   # keep shockwave rings crisply behind hero silhouettes!
	rings.append({"p": at, "r0": r0, "r1": r1, "life": maxf(0.05, life), "age": 0.0, "c": col})


func explosion(at: Vector3, radius: float = 2.0) -> void:
	# ART (QA7 V-1): booms sit just BEHIND the heroes' plane (heroes draw in front), are partly
	# see-through and use a pale white-yellow / cream palette, never enemy-bullet orange
	at.z = minf(at.z, -0.9)
	ring(at, radius * 0.25, radius * 1.48, 0.26, Color(1.48, 1.38, 0.98, 0.64))
	if radius >= 2.7:
		ring(at + Vector3(0, 0, -0.1), radius * 0.35, radius * 1.82, 0.34, Color(0.92, 1.38, 1.48, 0.42))
	blob(at, Vector3.ZERO, radius * 0.36, 0.15, Color(1.6, 1.52, 1.18, 0.78), 0.0, radius * 0.85)
	var n := int(clampf(radius * 5.2, 7.0, 22.0))
	for i in n:
		var v := _rv(radius * 6.2)
		var c := Color(1.48, 1.38, 0.94, 0.64).lerp(Color(1.26, 1.02, 0.64, 0.56), _rng.randf())
		blob(at + v * 0.03, v, radius * _rng.randf_range(0.19, 0.34), _rng.randf_range(0.3, 0.56), c, -2.2, 0.0, 3.0)
	for i in int(n * 0.55):
		var v2 := _rv(radius * 2.2) + Vector3(0, 2.8, 0)
		blob(at + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.3, 0.5), -0.35) * radius, v2, radius * _rng.randf_range(0.26, 0.42), _rng.randf_range(0.6, 1.05), Color(0.42, 0.38, 0.46, 0.58), -1.6, radius * 0.12, 1.5)
	# Bright sparkling ember chips & festive confetti!
	for i in int(clampf(radius * 3.0, 4.0, 10.0)):
		var ev := _rv(radius * 5.0) + Vector3(0, 3.5, 0)
		chip(at, ev, _rng.randf_range(0.09, 0.16), _rng.randf_range(0.45, 0.85), Color(1.5, 1.35, 0.72), 13.0)
	if radius >= 2.2:
		# Classic Metal Slug sideways ground-skimming blast dust waves!
		for sd in [-1.0, 1.0]:
			blob(at + Vector3(sd * radius * 0.35, -radius * 0.22, -0.15), Vector3(sd * radius * 2.5, 0.7, 0.0), radius * 0.24, 0.42, Color(0.95, 0.90, 0.80, 0.52), 0.0, radius * 0.05, 3.2)
	confetti(at, int(n * 0.6))


func goo(at: Vector3, n: int = 12, col: Color = Color(0.45, 0.95, 0.3)) -> void:
	for i in n:
		var v := _rv(9.0) + Vector3(0, 5.0, 0)
		blob(at, v, _rng.randf_range(0.16, 0.34), _rng.randf_range(0.5, 0.9), col.lerp(Color.WHITE, _rng.randf() * 0.2), 22.0, 0.04)
	blob(at, Vector3.ZERO, 0.5, 0.18, col.lerp(Color.WHITE, 0.5), 0.0, 1.0)
	if n >= 16:
		ring(at, 0.24, 1.55, 0.22, Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 0.62))


func confetti(at: Vector3, n: int = 16) -> void:
	for i in n:
		var v := _rv(8.0) + Vector3(0, 6.0, _rng.randf_range(-1.0, 1.5))
		chip(at, v, _rng.randf_range(0.12, 0.22), _rng.randf_range(0.9, 1.5), CONFETTI[_rng.randi() % CONFETTI.size()], 11.0)


func spark(at: Vector3, col: Color) -> void:
	blob(at, Vector3.ZERO, 0.18, 0.08, col.lerp(Color(1.5, 1.5, 1.4), 0.5), 0.0, 0.42)
	for i in 3:
		blob(at, _rv(7.0), 0.07, 0.15, col, 10.0, 0.0)


func muzzle(at: Vector3, dir: Vector3, col: Color) -> void:
	var bright := col.lerp(Color(1.65, 1.62, 1.42), 0.58)
	blob(at + dir * 0.12, dir * 2.4, 0.34, 0.065, bright, 0.0, 0.08)
	var perp := Vector3(-dir.y, dir.x, 0.0)
	for s in [-1.0, 1.0]:
		blob(at + dir * 0.16, (dir * 5.5 + perp * (s * _rng.randf_range(1.6, 3.2))), 0.10, 0.08, bright, 0.0, 0.01)


func puff(at: Vector3, col: Color = Color(0.85, 0.82, 0.8), n: int = 4) -> void:
	for i in n:
		blob(at + Vector3(_rng.randf_range(-0.3, 0.3), 0.05, 0.2), Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(0.4, 1.4), 0), _rng.randf_range(0.14, 0.24), _rng.randf_range(0.25, 0.45), col, 0.0, 0.02, 2.0)


func splash(at: Vector3) -> void:
	for i in 10:
		var v := Vector3(_rng.randf_range(-3, 3), _rng.randf_range(4, 9), 0)
		blob(at, v, _rng.randf_range(0.1, 0.22), _rng.randf_range(0.4, 0.7), Color(0.75, 0.92, 1.0), 20.0, 0.03)


func text(at: Vector3, s: String, col: Color = Color.WHITE, size: float = 1.0) -> void:
	# no pile-ups: the same word near the same spot within 0.5 s is skipped (4 heroes
	# bonking one boss = one BONK!), and "+N" score texts nearby merge into one "+sum"
	var is_pts := s.begins_with("+") and s.substr(1).is_valid_int()
	# ART (QA7 V-9): "+N WORD!" pops of the same kind (e.g. "+1000 SQUADRON!") also merge into one total
	var sp_i := s.find(" ")
	var is_kind := sp_i > 1 and s.begins_with("+") and s.substr(1, sp_i - 1).is_valid_int()
	for o in texts:
		if float(o["life"]) <= 0.0 or float(o["age"]) > 0.5:
			continue
		var ol: Label3D = o["l"]
		if Vector2(ol.position.x - at.x, float(o["y0"]) - at.y).length() > 2.0:
			continue
		if is_kind and float(o["age"]) <= 0.6:
			var oi := ol.text.find(" ")
			if oi > 1 and ol.text.begins_with("+") and ol.text.substr(1, oi - 1).is_valid_int() and ol.text.substr(oi) == s.substr(sp_i):
				ol.text = "+%d%s" % [int(ol.text.substr(1, oi - 1)) + int(s.substr(1, sp_i - 1)), s.substr(sp_i)]
				o["age"] = 0.0
				return
		if ol.text == s and not is_pts:
			return
		if is_pts and float(o["age"]) <= 0.3 and ol.text.begins_with("+") and ol.text.substr(1).is_valid_int():
			ol.text = "+%d" % (int(ol.text.substr(1)) + int(s.substr(1)))
			o["age"] = 0.0
			return
	var t: Dictionary = texts[_ti]
	_ti = (_ti + 1) % CAP_TEXT
	var l: Label3D = t["l"]
	l.visible = false   # (not its own obstacle while it's placed)
	t["life"] = 0.0
	var pos := _place_text(at, s, 0.012 * size)
	l.text = s
	l.modulate = col
	l.position = pos
	l.pixel_size = 0.012 * size
	l.visible = true
	t["age"] = 0.0
	t["life"] = 1.0
	t["y0"] = l.position.y
	t["lift"] = 0.0


## A popup's box (centre x/y, size) in metres: 64 px glyphs, ~0.7 em wide (bold caps, a bit nearer the camera).
static func _text_box(c: Vector3, s: String, px: float) -> Rect2:
	var h := 64.0 * px * 1.05
	var w := maxf(1.0, float(s.length())) * 64.0 * px * 0.7 + 0.3
	return Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)


## One shared layout for world popups: steer clear of the live popups and the heroes'
## P-tags / rider tags (stack above them, then below), and keep the whole rise inside the
## HUD-safe play band (under the panels, over the boss bar, off the screen edges).
func _place_text(at: Vector3, s: String, px: float) -> Vector3:
	var base := at + Vector3(0, 0, 1.0)
	var obst: Array = _tag_boxes()
	_add_bark(obst)
	for o in texts:
		if float(o["life"]) > 0.0 and (o["l"] as Label3D).visible:
			var ol: Label3D = o["l"]
			obst.append(_text_box(ol.position, ol.text, ol.pixel_size))
	var bx := _text_box(base, s, px)
	var step := bx.size.y * 1.05
	var best := _clamp_text(base, bx)
	for k in 9:
		var dy := 0.0
		if k > 0:
			dy = step * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)   # up, down, 2 up, 2 down...
		var c := _clamp_text(base + Vector3(0, dy, 0), bx)
		var r := _text_box(c, s, px)
		var hit := false
		for ob in obst:
			if r.intersects(ob as Rect2):
				hit = true
				break
		if not hit:
			return c
		if k == 0:
			best = c
	return best


## World boxes no popup may cover: heroes' P-tags, rider tag rows (bs_tags) and the rides'
## "△ HOP IN" cues.
func _tag_boxes() -> Array:
	var out: Array = []
	if main == null:
		return out
	var ps = main.get("players")
	if ps is Array:
		for p in ps:
			if is_instance_valid(p):
				var tg = p.get("tag")
				if tg is Label3D and (tg as Label3D).is_visible_in_tree():
					var tp: Vector3 = (tg as Label3D).global_position
					out.append(Rect2(tp.x - 0.5, tp.y - 0.5, 1.0, 1.0))
	var tags = main.get("tags")
	if tags is Node:
		for tl in (tags as Node).get_children():
			if tl is Label3D and (tl as Label3D).visible:
				var rp: Vector3 = (tl as Label3D).global_position
				out.append(Rect2(rp.x - 0.45, rp.y - 0.5, 0.9, 1.0))
	if is_inside_tree():
		for v in get_tree().get_nodes_in_group("bs_vehicle"):
			var cue = (v as Node).get_node_or_null("HopCue")
			if cue is Label3D and (cue as Label3D).is_visible_in_tree():
				var cp: Vector3 = (cue as Label3D).global_position
				out.append(Rect2(cp.x - 1.3, cp.y - 0.35, 2.6, 0.7))
	return out


## Every frame: a live popup that drifted onto a tag or an older popup (heroes and tags move)
## lifts clear of it (never back down, so nothing jitters), staying under the HUD panels.
func _resolve_texts() -> void:
	var live: Array = []
	for t in texts:
		if float(t["life"]) > 0.0 and (t["l"] as Label3D).visible:
			live.append(t)
	if live.is_empty():
		return
	live.sort_custom(func(a, b): return float(a["age"]) > float(b["age"]))   # oldest keep their spot
	var obst: Array = _tag_boxes()
	_add_bark(obst)
	var top := INF
	var cam = main.get("cam") if main != null else null
	if cam != null and cam.has_method("screen_rect"):
		var sr: Rect2 = cam.screen_rect()
		if sr.size.x > 2.0:
			top = sr.end.y - sr.size.y * 0.24   # panels + the skull counter row under them
	for t in live:
		var l: Label3D = t["l"]
		var base_y := l.position.y - float(t.get("lift", 0.0))
		var need := 0.0
		for _it in 8:
			var r := _text_box(Vector3(l.position.x, base_y + need, 0), l.text, l.pixel_size)
			var hit := false
			for ob in obst:
				if r.intersects(ob as Rect2):
					need += (ob as Rect2).end.y - r.position.y + 0.05
					hit = true
					break
			if not hit:
				break
		var lift := maxf(float(t.get("lift", 0.0)), need)
		var r2 := _text_box(Vector3(l.position.x, base_y + lift, 0), l.text, l.pixel_size)
		if r2.end.y > top:
			# no room above (the HUD band): drop under whatever is in the way instead
			var dn := 0.0
			for _it2 in 8:
				var r3 := _text_box(Vector3(l.position.x, base_y + dn, 0), l.text, l.pixel_size)
				var hit2 := false
				for ob in obst:
					if r3.intersects(ob as Rect2):
						dn -= r3.end.y - (ob as Rect2).position.y + 0.05
						hit2 = true
						break
				if not hit2:
					break
			var r4 := _text_box(Vector3(l.position.x, base_y + dn, 0), l.text, l.pixel_size)
			lift = dn - maxf(0.0, r4.end.y - top)
		t["lift"] = lift
		l.position.y = base_y + lift
		obst.append(_text_box(l.position, l.text, l.pixel_size))


## ART (QA7 V-9): the radio bark box is an obstacle too (popups used to pile up under it).
func _add_bark(obst: Array) -> void:
	var h = main.get("hud") if main != null else null
	if h != null and is_instance_valid(h) and h.has_method("bark_world"):
		var br: Rect2 = h.bark_world()
		if br.size.x > 0.0:
			obst.append(br)


## Screen rects (pixels) of the live popups and the tags: bs_hud's score pops keep off them.
func screen_boxes(cam: Camera3D) -> Array:
	var out: Array = []
	if cam == null:
		return out
	var world: Array = _tag_boxes()
	for t in texts:
		if float(t["life"]) > 0.0 and (t["l"] as Label3D).visible:
			var l: Label3D = t["l"]
			world.append(_text_box(l.position, l.text, l.pixel_size))
	for r in world:
		var rr: Rect2 = r
		var a := Vector3(rr.position.x, rr.position.y, 0.5)
		var b := Vector3(rr.end.x, rr.end.y, 0.5)
		if cam.is_position_behind(a) or cam.is_position_behind(b):
			continue
		var pa := cam.unproject_position(a)
		var pb := cam.unproject_position(b)
		out.append(Rect2(Vector2(minf(pa.x, pb.x), minf(pa.y, pb.y)), (pb - pa).abs()))
	return out


func _clamp_text(c: Vector3, bx: Rect2) -> Vector3:
	var cam = main.get("cam") if main != null else null
	if cam == null or not cam.has_method("screen_rect"):
		return c
	var sr: Rect2 = cam.screen_rect()
	if sr.size.x < 2.0:
		return c
	var sx := 40.0 / 1600.0 * sr.size.x   # ~40 px from the edges
	var x0 := sr.position.x + sx + bx.size.x * 0.5
	var x1 := sr.end.x - sx - bx.size.x * 0.5
	var top := sr.end.y - sr.size.y * 0.24 - bx.size.y * 0.5 - 1.6   # under the panels after its 1.6 m rise
	var bot := sr.position.y + sr.size.y * 0.15 + bx.size.y * 0.5
	var out := c
	out.x = clampf(c.x, x0, x1) if x0 <= x1 else sr.get_center().x
	out.y = clampf(c.y, bot, top) if bot <= top else c.y
	return out


func _physics_process(delta: float) -> void:
	if main != null and main.get("paused"):
		return
	_step_ambient(delta)
	_step_blobs(delta)
	_step_chips(delta)
	_step_rings(delta)
	for t in texts:
		if float(t["life"]) <= 0.0:
			continue
		t["age"] = float(t["age"]) + delta
		var l: Label3D = t["l"]
		var k := float(t["age"]) / float(t["life"])
		if k >= 1.0:
			l.visible = false
			t["life"] = 0.0
			continue
		l.position.y = float(t["y0"]) + 1.6 * (1.0 - pow(1.0 - k, 3.0)) + float(t.get("lift", 0.0))
		l.modulate.a = 1.0 - clampf((k - 0.7) / 0.3, 0.0, 1.0)
	_resolve_texts()


func _step_blobs(delta: float) -> void:
	var keep: Array = []
	for d in blobs:
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) >= float(d["life"]):
			continue
		var v: Vector3 = d["v"]
		v.y -= float(d["g"]) * delta
		if float(d["drag"]) > 0.0:
			v *= maxf(0.0, 1.0 - float(d["drag"]) * delta)
		d["v"] = v
		d["p"] = (d["p"] as Vector3) + v * delta
		keep.append(d)
	blobs = keep
	var n := blobs.size()
	mm_b.visible_instance_count = n
	for i in n:
		var d: Dictionary = blobs[i]
		var k := float(d["age"]) / float(d["life"])
		var s := lerpf(float(d["s0"]), float(d["s1"]), k)
		mm_b.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), d["p"]))
		mm_b.set_instance_color(i, d["c"])


func _step_chips(delta: float) -> void:
	var keep: Array = []
	for d in chips:
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) >= float(d["life"]):
			continue
		var v: Vector3 = d["v"]
		v.y -= float(d["g"]) * delta
		v *= maxf(0.0, 1.0 - 1.6 * delta)
		d["v"] = v
		d["p"] = (d["p"] as Vector3) + v * delta
		d["rot"] = (d["rot"] as Vector3) + (d["spin"] as Vector3) * delta
		keep.append(d)
	chips = keep
	var n := chips.size()
	mm_c.visible_instance_count = n
	for i in n:
		var d: Dictionary = chips[i]
		var s: float = d["s"]
		var k := float(d["age"]) / float(d["life"])
		if k > 0.75:
			s *= 1.0 - (k - 0.75) / 0.25
		var bs := Basis.from_euler(d["rot"]).scaled(Vector3(s, s, s))
		mm_c.set_instance_transform(i, Transform3D(bs, d["p"]))
		mm_c.set_instance_color(i, d["c"])


func _step_rings(delta: float) -> void:
	if mm_r == null:
		return
	var keep: Array = []
	for d in rings:
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) >= float(d["life"]):
			continue
		keep.append(d)
	rings = keep
	var n := rings.size()
	mm_r.visible_instance_count = n
	var rot_xy := Basis(Vector3(1, 0, 0), PI * 0.5)
	for i in n:
		var d: Dictionary = rings[i]
		var k := clampf(float(d["age"]) / float(d["life"]), 0.0, 1.0)
		var ease_k := 1.0 - pow(1.0 - k, 2.4)
		var r := lerpf(float(d["r0"]), float(d["r1"]), ease_k)
		var thick := lerpf(1.0, 0.32, k)
		var c: Color = d["c"]
		c.a *= (1.0 - k) * (1.0 - k * 0.35)
		mm_r.set_instance_transform(i, Transform3D(rot_xy.scaled(Vector3(r, r, thick)), d["p"]))
		mm_r.set_instance_color(i, c)


func _step_ambient(delta: float) -> void:
	if main == null or str(main.get("state")) != "playing" or blobs.size() > 380:
		return
	_amb_cd -= delta
	if _amb_cd > 0.0:
		return
	_amb_cd = 0.24
	var ms = main.get("mission")
	var cam = main.get("cam")
	if ms == null or cam == null or not cam.has_method("screen_rect"):
		return
	var sr: Rect2 = cam.screen_rect()
	if sr.size.x < 4.0:
		return
	var biome: String = str(ms.get("biome")) if "biome" in ms else "beach"
	var px := _rng.randf_range(sr.position.x, sr.end.x)
	var py := _rng.randf_range(sr.position.y, sr.end.y)
	var pz := _rng.randf_range(-4.6, -2.4)
	match biome:
		"city":
			var col := Color(0.55, 1.35, 1.45, 0.55) if _rng.randf() < 0.55 else Color(1.45, 1.18, 0.55, 0.55)
			blob(Vector3(px, sr.end.y + 0.5, pz), Vector3(-1.4, _rng.randf_range(-4.5, -2.8), 0.0), _rng.randf_range(0.08, 0.15), 2.4, col, 0.0, 0.03)
		"trench":
			blob(Vector3(px, sr.position.y - 0.5, pz), Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(1.6, 3.2), 0.0), _rng.randf_range(0.11, 0.22), 2.8, Color(0.42, 1.45, 1.25, 0.52), -0.4, 0.05)
		"core":
			var c_core := Color(0.75, 1.55, 0.35, 0.62) if _rng.randf() < 0.6 else Color(1.5, 0.42, 0.85, 0.58)
			blob(Vector3(px, sr.position.y - 0.5, pz), Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(2.2, 4.4), 0.0), _rng.randf_range(0.10, 0.20), 2.2, c_core, -0.8, 0.02)
		"station", "moon":
			var c_st := Color(0.65, 1.35, 1.55, 0.60) if _rng.randf() < 0.5 else Color(1.45, 1.38, 0.72, 0.55)
			blob(Vector3(px, py, pz), Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.5, 0.5), 0.0), _rng.randf_range(0.08, 0.16), 2.6, c_st, 0.0, 0.02)
		"desert":
			blob(Vector3(sr.end.x + 0.5, py, pz), Vector3(_rng.randf_range(-5.5, -3.2), _rng.randf_range(-0.6, 0.6), 0.0), _rng.randf_range(0.09, 0.17), 2.2, Color(1.38, 1.12, 0.66, 0.48), 0.0, 0.03)
		_:
			blob(Vector3(px, py, pz), Vector3(_rng.randf_range(-1.1, 0.8), _rng.randf_range(0.4, 1.3), 0.0), _rng.randf_range(0.08, 0.16), 2.4, Color(1.45, 1.40, 1.05, 0.52), 0.0, 0.02)
