extends Node3D
## INTERACT CUES (world-readability agent): the ONE cue language for "you can
## use this". A small, chunky, bobbing billboard icon floats over interactables
## near Wren, and only near her:
##   talk  : white speech bubble with three dots    (any NPC: npc.gd, veggie_folk.gd ...)
##   quest : gold speech bubble with a "!"          (NPC with `important == true`)
##   play  : white speech bubble with a gold star   (activity host not yet beaten, "Play:" spots)
##   use   : white round badge with a "!"           (chests, signs, shops)
## It replaces the old floating "!" (npc.gd / veggie_folk.gd) and the activity
## "★" marker (activities.gd add_marker is now a no-op).
##
## Nothing has to opt in: one manager (added by world_islands.gd) scans the
## "interactable" group near Wren 5x a second and parks a pooled icon over the
## nearest few. Anything in that group with `npc_name` gets the talk / quest /
## play bubble automatically; others are picked by their prompt (Open / Read /
## Play / Shop / Buy). To hide the cue on a node: node.set_meta("no_cue", true).
## To force one: node.set_meta("cue", "talk" | "quest" | "play" | "use").
## Optional node.set_meta("cue_h", metres above the node's origin).
##
## Cost: POOL quads (unshaded, alpha-scissor, billboard, no shadows), 4 shared
## materials, one small texture per icon drawn once at startup. No lights.

const POOL := 8
const NEAR_D := 12.0          # talk / use cues show from here in
const FAR_D := 18.0           # quest / play cues reach a little further
const SIZE := 1.05            # metres (couch-readable)
const TEX := 96
const ACTS := preload("res://scripts/activities.gd")
const SKIP_SCRIPTS := ["boat", "horse", "bomb", "coop", "sea_giants", "glider", "grapple", "whistle"]

static var _mats := {}

var icons: Array = []
var kinds: Array = []         # kind currently shown by each icon
var targets: Array = []       # [node, kind, height, show_d]
var base_kind := {}           # instance id -> "npc" | "use" | "play" | "-"
var scan_t := 0.0
var t := 0.0


func _ready() -> void:
	name = "InteractCues"
	top_level = true
	var q := QuadMesh.new()
	q.size = Vector2(SIZE, SIZE)
	for i in POOL:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.material_override = material("talk")
		add_child(mi)
		icons.append(mi)
		kinds.append("talk")


func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	if p == null or not is_instance_valid(p):
		_hide_all()
		return
	var busy: bool = Game.hud != null and (Game.hud.dialog_active or Game.hud.title_open or not Game.can_act())
	if busy:
		_hide_all()
		return
	scan_t -= delta
	if scan_t <= 0.0:
		scan_t = 0.2
		_scan(p.global_position)
	var pp: Vector3 = p.global_position
	for i in POOL:
		var mi: MeshInstance3D = icons[i]
		if i >= targets.size():
			mi.visible = false
			continue
		var e: Array = targets[i]
		var n = e[0]
		if not is_instance_valid(n) or not (n as Node3D).is_inside_tree():
			mi.visible = false
			continue
		var gp: Vector3 = (n as Node3D).global_position
		var d := gp.distance_to(pp)
		var k := clampf((float(e[3]) - d) / 2.0, 0.0, 1.0)
		if k <= 0.02:
			mi.visible = false
			continue
		if kinds[i] != e[1]:
			kinds[i] = e[1]
			mi.material_override = material(str(e[1]))
		# a chunky pop-in (slight overshoot), then a gentle bob
		var pop := k * (1.0 + 0.18 * sin(k * PI))
		pop *= lerpf(0.72, 1.0, clampf((d - 2.5) / 4.5, 0.0, 1.0))   # smaller right up close (the prompt takes over)
		mi.scale = Vector3.ONE * pop
		mi.global_position = gp + Vector3(0, float(e[2]) + sin(t * 3.0 + float(i) * 1.7) * 0.09, 0)
		mi.visible = true


func _hide_all() -> void:
	for mi in icons:
		(mi as MeshInstance3D).visible = false


func _scan(pp: Vector3) -> void:
	var cand: Array = []
	for n in get_tree().get_nodes_in_group("interactable"):
		var nd := n as Node3D
		if nd == null:
			continue
		var gp := nd.global_position
		if absf(gp.x - pp.x) > FAR_D or absf(gp.z - pp.z) > FAR_D or absf(gp.y - pp.y) > 8.0:
			continue
		var kind := _kind(nd)
		if kind == "":
			continue
		var show_d := FAR_D if kind == "quest" or kind == "play" else NEAR_D
		var d := gp.distance_to(pp)
		if d > show_d or not nd.is_visible_in_tree():
			continue
		cand.append([d, nd, kind, show_d])
	cand.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	targets.clear()
	for c in cand:
		if targets.size() >= POOL:
			break
		targets.append([c[1], c[2], _height(c[1], str(c[2])), c[3]])


## "" = no cue right now.
func _kind(n: Node3D) -> String:
	if n.has_meta("no_cue"):
		return ""
	if n.has_method("can_interact") and not bool(n.call("can_interact")):
		return ""
	if n.has_meta("cue"):
		return str(n.get_meta("cue"))
	var id := n.get_instance_id()
	var bk: String = base_kind.get(id, "")
	if bk == "":
		bk = _classify(n)
		base_kind[id] = bk
	match bk:
		"npc":
			if n.has_method("is_asleep") and bool(n.call("is_asleep")):
				return ""   # the dozing "z z Z" is its own cue
			if n.get("important") == true:
				return "quest"
			if ACTS.host_pending(str(n.get("npc_name"))):
				return "play"
			return "talk"
		"-":
			return ""
	return bk


func _classify(n: Node3D) -> String:
	var sc = n.get_script()
	var path: String = (sc as Script).resource_path.get_file() if sc is Script else ""
	for s in SKIP_SCRIPTS:
		if path.contains(s):
			return "-"
	if "npc_name" in n and str(n.get("npc_name")) != "":
		return "npc"
	var pr := ""
	if n.has_method("get_prompt"):
		pr = str(n.call("get_prompt"))
	if pr.begins_with("Talk"):
		return "npc" if "npc_name" in n else "talk"
	if pr.begins_with("Play"):
		return "play"
	if pr == "Open" or pr == "Read" or pr.begins_with("Shop") or pr.begins_with("Buy"):
		return "use"
	return "-"


func _height(n: Node3D, kind: String) -> float:
	if n.has_meta("cue_h"):
		return float(n.get_meta("cue_h"))
	var tg = n.get("tag")
	if tg is Label3D:
		return (tg as Label3D).position.y + 0.75
	var pr := ""
	if n.has_method("get_prompt"):
		pr = str(n.call("get_prompt"))
	if pr == "Open":
		return 1.8
	if pr == "Read":
		return 2.55
	return 2.7 if kind == "play" else 2.4


# ====================================================================== icons

static func material(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_fog = true
	m.albedo_texture = ImageTexture.create_from_image(_draw(kind))
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mats[kind] = m
	return m


const INK := Color(0.10, 0.07, 0.16)
const GOLD := Color("ffd23f")
const PAPER := Color("fffaf0")


## Draws one icon (TEX x TEX, RGBA): a chunky outlined bubble / badge + glyph.
static func _draw(kind: String) -> Image:
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	var fill := GOLD if kind == "quest" else PAPER
	var bubble := kind != "use"
	var c := Vector2(48, 41)
	var rad := Vector2(40, 33) if bubble else Vector2(36, 36)
	if not bubble:
		c = Vector2(48, 48)
	var star_pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		var r := 22.0 if i % 2 == 0 else 10.0
		star_pts.append(c + Vector2(cos(a), sin(a)) * r + Vector2(0, 2))
	for y in TEX:
		for x in TEX:
			var p := Vector2(x + 0.5, y + 0.5)
			var col := Color(0, 0, 0, 0)
			var e := ((p - c) / rad).length()
			var in_out := e < 1.0 + 6.0 / rad.y
			var in_fill := e < 1.0
			if bubble:
				# little tail, bottom-left
				var ta := Vector2(34, 62)
				var tb := Vector2(56, 62)
				var tc := Vector2(30, 90)
				if _in_tri(p, ta + Vector2(-6, -4), tb + Vector2(7, -4), tc + Vector2(-3, 6)):
					in_out = true
				if _in_tri(p, ta + Vector2(0, -6), tb + Vector2(0, -6), tc):
					in_fill = true
			if in_out:
				col = INK
			if in_fill:
				col = fill
				match kind:
					"talk":
						for k in 3:
							if p.distance_to(c + Vector2(-17 + k * 17, 1)) < 6.5:
								col = INK
					"quest", "use":
						var bx := absf(p.x - c.x)
						if (bx < 5.5 and p.y > c.y - 22 and p.y < c.y + 6) or p.distance_to(c + Vector2(0, 16)) < 5.5:
							col = INK
					"play":
						if Geometry2D.is_point_in_polygon(p, star_pts):
							col = GOLD
						elif _near_poly(p, star_pts, 3.2):
							col = INK
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return img


static func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	return Geometry2D.point_is_inside_triangle(p, a, b, c)


static func _near_poly(p: Vector2, pts: PackedVector2Array, d: float) -> bool:
	for i in pts.size():
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])
		if q.distance_to(p) < d:
			return true
	return false
