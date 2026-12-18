extends Node3D
## CORE: P-tag layout, run after the heroes moved (bs_main adds one as "Tags" under the world).
##  - Heroes standing close together: their P-tags fan out sideways (ordered by hero x, so the
##    leftmost tag is the leftmost hero) instead of printing on top of each other ("P243").
##  - Rides: heroes inside hide their own tag, so the ride gets a row of rider tags ("P1 P3")
##    over its roof, one label per rider in that rider's colour. Co-op only, like the P-tags.

const GAP := 0.9           # m between a ride's rider tags (then fanned with everything else)
const TAG_H := 1.0         # a tag label's box height ("P1 / ▼"), metres
const PAD := 0.16          # space between fanned tags
const TAG_Y := 2.55        # = bs_player tag height

var main: Node = null
var _pool: Array = []      # Label3D rider tags
var fanned := 0            # tags moved this frame (tests)
var ride_tags := 0         # rider tags shown this frame (tests)
var flipped := 0           # tags moved under their heroes (HUD band in the way) this frame


func _ready() -> void:
	process_priority = 1000   # after the heroes' own _process


func _process(_dt: float) -> void:
	fanned = 0
	ride_tags = 0
	if main == null or not is_instance_valid(main):
		return
	# every tag on screen this frame: [Label3D, want x, want y, z]
	var items: Array = []
	for p in main.players:
		if not is_instance_valid(p):
			continue
		var tg = p.get("tag")
		if tg is Label3D:
			(tg as Label3D).position = Vector3(0, TAG_Y, 0)
			if (tg as Label3D).visible and (p as Node3D).is_visible_in_tree():
				var g: Vector3 = (p as Node3D).global_position
				items.append([tg, g.x, g.y + TAG_Y, g.z, g.y, _w(tg as Label3D), false])
	_rides(items)
	_fan(items)


## Overlapping tags (heroes AND ride rows together: 4 subs side by side) spread into one row.
## Each label is a box (its own width: "P1" is narrow, "BOT 2" wide, x TAG_H); clusters keep
## merging (against ALL clusters, laid out) until no two boxes overlap.
## Item: [Label3D, want x, want y, z, feet y, width, is rider tag]
func _fan(items: Array) -> void:
	if items.is_empty():
		return
	items.sort_custom(func(a, b): return float(a[1]) < float(b[1]))
	var clusters: Array = []
	for it in items:
		clusters.append([it])
	for _pass in 12:
		var lay: Array = []   # per cluster: [left, right, y, xs]
		for c in clusters:
			lay.append(_row(c))
		var merged := false
		for i in clusters.size():
			for j in range(i + 1, clusters.size()):
				var a: Array = lay[i]
				var b: Array = lay[j]
				if float(a[0]) < float(b[1]) - 0.01 and float(b[0]) < float(a[1]) - 0.01 and absf(float(a[2]) - float(b[2])) < TAG_H:
					(clusters[i] as Array).append_array(clusters[j])
					clusters.remove_at(j)
					merged = true
					break
			if merged:
				break
		if not merged:
			break
	var band := _band_y()
	flipped = 0
	for c in clusters:
		var n: int = (c as Array).size()
		(c as Array).sort_custom(func(a, b): return float(a[1]) < float(b[1]))
		var r: Array = _row(c)
		var y := float(r[2])
		var riders := false
		for q in c:
			riders = riders or bool(q[6])
		var flip := false
		if y + TAG_H * 0.5 > band:
			if riders:
				y = band - TAG_H * 0.5   # a ride's row stays over the ride, just under the HUD band
			else:
				flip = true
				var low := 1e9
				for q in c:
					low = minf(low, float(q[4]))
				y = low - 0.75   # the HUD covers the space above them: the row goes under their feet
		var xs: Array = r[3]
		for i in n:
			var q: Array = c[i]
			var lb: Label3D = q[0]
			_flip_text(lb, flip)
			if n > 1 or y != float(q[2]):
				lb.global_position = Vector3(float(xs[i]), y, float(q[3]))
				fanned += 1 if n > 1 else 0
			if flip:
				flipped += 1


## A cluster laid out as one row, centred on the mean x, at the top y:
## [left edge, right edge, y, centre x of each label].
func _row(c: Array) -> Array:
	var n := c.size()
	var mx := 0.0
	var top := -1e9
	var tw := 0.0
	for q in c:
		mx += float(q[1])
		top = maxf(top, float(q[2]))
		tw += float(q[5])
	mx /= float(n)
	tw += PAD * float(n - 1)
	var x := mx - tw * 0.5
	var xs: Array = []
	for q in c:
		xs.append(x + float(q[5]) * 0.5)
		x += float(q[5]) + PAD
	return [mx - tw * 0.5, mx + tw * 0.5, top, xs]


## A tag's width on the play plane (font 44 x pixel 0.01: ~0.22 m a character + outline).
func _w(lb: Label3D) -> float:
	var t := lb.text
	var first := t.get_slice("\n", 0)
	if first == "▲":
		first = t.get_slice("\n", 1)
	return 0.14 + 0.22 * float(first.length())


## World y of the HUD's top band bottom (bs_hud.top_band): tag rows stay under it.
func _band_y() -> float:
	var hud = main.get("hud")
	if hud == null or not is_instance_valid(hud) or not hud.has_method("top_band") or not main.has_method("screen_rect"):
		return 1e9
	var vp := get_viewport()
	if vp == null:
		return 1e9
	var vs := vp.get_visible_rect().size
	var root = hud.get("root")
	if root is Control and (root as Control).size.x > 0.0:
		vs = (root as Control).size
	var cm = main.get("cam")
	if cm != null and is_instance_valid(cm) and cm.has_method("aspect") and vs.x > 0.0:
		vs.y = vs.x / float(cm.aspect())   # map with the camera's own aspect (headless roots aren't 16:9)
	var wr: Rect2 = main.screen_rect()
	if vs.y <= 0.0 or wr.size.y <= 0.0:
		return 1e9
	return wr.end.y - float(hud.top_band(vs)) / vs.y * wr.size.y


## "P1 / ▼" over the head, or "▲ / P1" under the feet when the HUD band is in the way.
func _flip_text(lb: Label3D, flip: bool) -> void:
	if not lb.has_meta("tag_up"):
		lb.set_meta("tag_up", lb.text)
	var up: String = lb.get_meta("tag_up")
	if lb.text != up and not lb.text.begins_with("▲"):
		lb.set_meta("tag_up", lb.text)   # someone renamed it (BOT): that's the new upright text
		up = lb.text
	lb.text = ("▲\n" + up.get_slice("\n", 0)) if flip else up


## Rides: a row of rider tags over the roof (heroes inside hide their own tag).
func _rides(items: Array) -> void:
	var used := 0
	if main.players.size() > 1:
		for v in get_tree().get_nodes_in_group("bs_vehicle"):
			if not (v is Node3D) or not is_instance_valid(v):
				continue
			var occ = v.get("occupants")
			if not (occ is Array):
				continue
			var riders: Array = []
			for o in occ:
				if o != null and is_instance_valid(o) and o.get("tag") is Label3D and bool(o.get("alive")):
					riders.append(o)
			if riders.is_empty():
				continue
			riders.sort_custom(func(a, b): return int(a.slot) < int(b.slot))
			var vg: Vector3 = (v as Node3D).global_position
			var bs = v.get("box_size")
			var top: float = vg.y + (float((bs as Vector2).y) if bs is Vector2 else 2.0)
			# ART (QA7 V-6): riders (and tall hats) poke out above the box: clear the highest head
			for r1 in riders:
				top = maxf(top, (r1 as Node3D).global_position.y + 2.3)
			var x0: float = vg.x - GAP * float(riders.size() - 1) * 0.5
			# long multi-seat rides (Old Mouthy): each tag over its own seat, unless seats sit
			# closer than GAP (then the even spread above)
			var seat_x: Array = []
			if riders.size() > 1 and v.has_method("seat_world") and v.has_method("seat_of"):
				for r0 in riders:
					var si := int(v.seat_of(r0))
					if si < 0:
						seat_x.clear()
						break
					seat_x.append(float((v.seat_world(si) as Vector3).x))
				var sx: Array = seat_x.duplicate()
				sx.sort()
				for k in range(1, sx.size()):
					if float(sx[k]) - float(sx[k - 1]) < GAP:
						seat_x.clear()
						break
			for i in riders.size():
				var lb := _label(used)
				used += 1
				var r = riders[i]
				lb.text = "P%d\n▼" % (int(r.slot) + 1)
				lb.set_meta("tag_up", lb.text)
				lb.modulate = (r.color as Color).lightened(0.15)
				var at := Vector3(float(seat_x[i]) if seat_x.size() == riders.size() else x0 + GAP * float(i), top + 0.7, 0.0)
				lb.global_position = at
				lb.visible = true
				items.append([lb, at.x, at.y, 0.0, vg.y, _w(lb), true])
	ride_tags = used
	for j in range(used, _pool.size()):
		(_pool[j] as Label3D).visible = false


func _label(i: int) -> Label3D:
	while _pool.size() <= i:
		var lb := Label3D.new()
		lb.font_size = 44
		lb.pixel_size = 0.01
		lb.outline_size = 14
		lb.outline_modulate = Color(0.1, 0.07, 0.13)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.render_priority = 5
		lb.outline_render_priority = 4
		lb.line_spacing = -18.0
		lb.top_level = true
		lb.visible = false
		add_child(lb)
		_pool.append(lb)
	return _pool[i]
