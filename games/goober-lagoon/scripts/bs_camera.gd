extends Camera3D
## BIOSLOP shared camera (CORE). One screen for everyone, forward-only.
##   cam.reset(at: Vector3)                 # jump to a spot (mission start)
##   cam.set_mode(mode, speed = 0.0)        # "x" (follow, never back) | "y_up" (climb, never down)
##                                          # | "auto_x" / "auto_y" (scrolls at speed m/s)
##   cam.lock(x0, x1)  / cam.unlock()       # arena: the view holds x0..x1 (zooms to fit)
##   cam.locked -> bool
##   cam.shake(amount)                      # 0.1 small .. 1.0 huge (decays)
##   cam.screen_rect() -> Rect2             # visible gameplay plane (z = 0) in world XY
##   cam.left_edge(), cam.right_edge(), cam.top_edge(), cam.bottom_edge()
##   cam.cx, cam.cy, cam.dist               # where it is looking (plane point) and how far
## Zooms out a little as players spread (BASE_DIST .. MAX_DIST).
## ZOOM (1 = default, 1.5 = 50% wider view; always smooth):
##   cam.zoom = 1.3                         # mission-wide extra zoom (cam event "zoom" w/o x0/x1)
##   zoom zones: nodes in group "bs_cam_zone" with meta "rect" (Rect2) + "zoom" (float);
##       Kit.cam_zone(m, rect, zoom) makes one. The players' centre picks the biggest zone zoom.
## OCCLUDER FADE: anything in group "bs_cam_fade" (Kit.prop does it; others call
##   Kit.fade_tag(node)) whose box sits between the camera and a living hero fades to
##   FADE_TO transparency (smooth), and back when clear. All GeometryInstance3D under the
##   tagged node fade together. Boxes are re-read every 0.5 s (moving toys are fine).
## FOCUS (GROTTO rooms, set pieces):
##   var id := cam.add_focus(rect: Rect2, weight := 1.0)   cam.remove_focus(id)
##   While any hero is inside rect grown by FOCUS_NEAR m, the framing leans toward the union
##   of the heroes and rect (weight 1 = fully frame it, 0.5 = halfway) and zooms out to fit
##   it (up to MAX_ZOOM). Forward-only scrolling still holds (x mode never scrolls back).
##   reset() clears all focuses.
##   automatic: y_up/auto_y modes zoom to at least AUTO_Y_ZOOM; players spread vertically
##   zoom out so everyone (with margins) stays in view.

const FOV := 35.0
# (big-TV pass 2026-12-17: default ~15% wider, spread zoom-out goes further; was 20.5 / 29.0)
const BASE_DIST := 23.5      # ~26 m of the plane across at 16:9 (a hero is ~1/9 of the height)
const MAX_DIST := 35.0       # ~39 m across when co-op players spread out
## Hero-size floor: however far the camera pulls back (spread, zones, focus, locks), a hero
## (HERO_H m tall) stays at least MIN_HERO_PX tall on a REF_H_PX-high frame (1080p TV).
const HERO_H := 1.6
const MIN_HERO_PX := 64.0
const REF_H_PX := 1080.0
const FOCUS_PAD := 5.0       # metres of air around a focus rect (bosses); was 3.0
const PITCH := -4.0          # degrees, looks slightly down so ground tops read
const Y_ABOVE := 4.5         # the camera centre sits this far above the players' footing (at
                             # BASE_DIST; it grows with the view, see y_above()). Framing pass
                             # (LEVELS-A, 2026-12-17): was 3.7 / pitch -5, which left the ground
                             # (front wall + deck top) at ~30% of the screen; now it's ~22% and
                             # the heroes stand in the lower third with sky room for flyers.

var main: Node
var mode := "x"
var speed := 0.0
var cx := 0.0
var cy := 4.0
var dist := BASE_DIST
var locked := false
var lock_x0 := 0.0
var lock_x1 := 0.0
var zoom := 1.0              # mission-wide zoom multiplier (1 = default)
const AUTO_Y_ZOOM := 1.2
const MAX_ZOOM := 2.2
## HUD-safe framing: the hero panels cover the top of the screen and the boss bar the bottom,
## so heroes (and the rides they're in, by their box) are kept inside the band between.
const SAFE_TOP := 0.19       # share of the screen height under the hero panels (+ ride bars) / skull pill
const SAFE_BOT := 0.15       # share at the bottom (boss bar: its top edge sits ~0.13 up, plus margin)
var zoom_cap := MAX_ZOOM     # missions may cap the zoom-out (M3 gantry); reset() restores
var zoom_now := 1.0
const FOCUS_NEAR := 4.0
var _focus := {}             # id -> [Rect2, weight]
var _focus_id := 0
var focus_active := -1
const FADE_GROUP := "bs_cam_fade"
const FADE_TO := 0.75
const FADE_PLAT := 0.3       # ART (QA7 V-14): walkable platforms only thin a little, so they still read as solid
var _fade_list: Array = []   # [AABB, [GeometryInstance3D]]
var _fade_scan := 0.0
var _fading := {}            # instance id -> GeometryInstance3D
var _fade_geo := {}          # instance id -> GeometryInstance3D (this frame's wanted ones)
var faded_count := 0         # how many geometries are fading/faded now (tests)       # id of the focus framing the view now (-1 = none; tests)          # effective zoom wanted this frame (read-only, for tests)
var floor_y := -1.0e9
var ceil_y := 1.0e9          # camera centre never goes above this (missions: cam_ceil / cam event "ceil")        # camera centre never goes below this (missions may set)
var trauma := 0.0
var _rng := RandomNumberGenerator.new()
var _rect := Rect2(-15, -4, 30, 17)


func _ready() -> void:
	fov = FOV
	keep_aspect = Camera3D.KEEP_HEIGHT
	near = 0.5
	far = 400.0
	current = true
	process_priority = 50
	process_physics_priority = 50
	_rng.randomize()
	_apply(0.0)


func reset(at: Vector3) -> void:
	cx = at.x
	cy = at.y + Y_ABOVE
	dist = BASE_DIST
	_focus.clear()
	focus_active = -1
	ceil_y = 1.0e9
	zoom = 1.0
	zoom_now = 1.0
	zoom_cap = MAX_ZOOM
	locked = false
	mode = "x"
	speed = 0.0
	trauma = 0.0
	_apply(0.0)


func add_focus(rect: Rect2, weight: float = 1.0) -> int:
	_focus_id += 1
	_focus[_focus_id] = [rect.abs(), clampf(weight, 0.0, 1.0)]
	return _focus_id


## softlock guard: a hero whooped back to safe ground below the view brings the camera
## down to it (the only time y_up/auto_y scroll down). x stays (forward-only).
func recover_to(p: Vector3) -> void:
	var want := p.y + Y_ABOVE
	if want < cy - half_h() + 1.5:
		cy = maxf(want, floor_y)
		_apply(0.0)


func remove_focus(id: int) -> void:
	_focus.erase(id)


func set_mode(m: String, spd: float = 0.0) -> void:
	mode = m
	speed = spd


func lock(x0: float, x1: float) -> void:
	locked = true
	lock_x0 = x0
	lock_x1 = x1


## Lock to x0..x1 and jump there now (no glide): the whole span fits the screen at once.
func snap_lock(x0: float, x1: float) -> void:
	lock(x0, x1)
	cx = (x0 + x1) * 0.5
	var need_hh := ((x1 - x0) * 0.5) / aspect()
	dist = minf(maxf(BASE_DIST * zoom_now, need_hh / tan(deg_to_rad(FOV * 0.5))), max_dist())
	_apply(0.0)


func unlock() -> void:
	locked = false


func shake(amount: float) -> void:
	trauma = clampf(maxf(trauma, amount), 0.0, 1.2)


## how far above the heroes' footing the view centre sits for a view of half-height hh:
## scales with the zoom so the ground strip stays the same share of the screen
func y_above(hh: float = -1.0) -> float:
	if hh < 0.0:
		hh = half_h()
	return Y_ABOVE * hh / half_h(BASE_DIST)


## the farthest the camera may sit (the hero-size floor above)
func max_dist() -> float:
	return (HERO_H * REF_H_PX / MIN_HERO_PX) * 0.5 / tan(deg_to_rad(FOV * 0.5))


func half_h(d: float = -1.0) -> float:
	if d < 0.0:
		d = dist
	return d * tan(deg_to_rad(FOV * 0.5))


func aspect() -> float:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return 16.0 / 9.0   # headless viewports are 1x1: pretend it's the TV
	var vs := get_viewport().get_visible_rect().size
	if vs.y < 10.0:
		return 16.0 / 9.0
	return vs.x / vs.y


func screen_rect() -> Rect2:
	return _rect


func left_edge() -> float:
	return _rect.position.x


func right_edge() -> float:
	return _rect.end.x


func top_edge() -> float:
	return _rect.end.y


func bottom_edge() -> float:
	return _rect.position.y


func _physics_process(delta: float) -> void:
	if main == null or main.get("paused"):
		return
	var ps: Array = main.living_players()
	var asp := aspect()
	var target_dist := BASE_DIST
	if not ps.is_empty():
		var mnx := 1e9
		var mxx := -1e9
		var mny := 1e9
		var mxy := -1e9
		var sy := 0.0
		var top := -1e9          # highest hero head / ride top
		var bot := 1e9           # lowest hero feet / ride bottom
		for p in ps:
			var pp: Vector3 = (p as Node3D).global_position
			var cyv = p.get("cam_y")
			sy += (float(cyv) if cyv != null else pp.y) - pp.y
			mnx = minf(mnx, pp.x)
			mxx = maxf(mxx, pp.x)
			mny = minf(mny, pp.y)
			mxy = maxf(mxy, pp.y)
			sy += pp.y
			var b := _body(p, pp)
			top = maxf(top, b.end.y)
			bot = minf(bot, b.position.y)
			mnx = minf(mnx, b.position.x + 0.6)
			mxx = maxf(mxx, b.end.x - 0.6)
		var avg_y := sy / ps.size()
		# focus rect: lean the framing toward heroes + rect
		var fw := 0.0
		var frect := Rect2()
		focus_active = -1
		for fid in _focus.keys():
			var fr: Rect2 = _focus[fid][0]
			var near := fr.grow(FOCUS_NEAR)
			for p in ps:
				var pp2: Vector3 = (p as Node3D).global_position
				if near.has_point(Vector2(pp2.x, pp2.y + 0.9)):
					if float(_focus[fid][1]) > fw:
						fw = float(_focus[fid][1])
						frect = fr
						focus_active = fid
					break
		var spread := maxf(mxx - mnx, (mxy - mny) * asp)
		target_dist = lerpf(BASE_DIST, MAX_DIST, clampf((spread - 10.0) / 16.0, 0.0, 1.0))
		# zoom: mission value, zones under the players' centre, vertical rooms, vertical spread
		var z := zoom * float(main.mod("cam_zoom", 1.0)) if main.has_method("mod") else zoom
		var ctr := Vector2((mnx + mxx) * 0.5, (mny + mxy) * 0.5)
		for zn in get_tree().get_nodes_in_group("bs_cam_zone"):
			var zr = zn.get_meta("rect", null)
			if zr is Rect2 and (zr as Rect2).has_point(ctr):
				z = maxf(z, float(zn.get_meta("zoom", 1.0)))
		if mode == "y_up" or mode == "auto_y":
			z = maxf(z, AUTO_Y_ZOOM)
		var need_h := (mxy - mny) + 6.5
		z = maxf(z, (need_h * 0.5) / half_h(BASE_DIST))
		# everybody (rides included) must fit the HUD-safe band
		var band := 1.0 - SAFE_TOP - SAFE_BOT
		z = maxf(z, ((top - bot) + 1.6) * 0.5 / band / half_h(BASE_DIST))
		var u := Rect2()
		if fw > 0.0:
			u = frect.merge(Rect2(mnx, mny, mxx - mnx, mxy - mny + 1.8))
			var hb := half_h(BASE_DIST)
			var zf := maxf((u.size.x + FOCUS_PAD) * 0.5 / (hb * asp), (u.size.y + FOCUS_PAD) * 0.5 / hb)
			z = maxf(z, lerpf(1.0, zf, fw))
		zoom_now = clampf(z, 0.5, minf(minf(MAX_ZOOM, zoom_cap), max_dist() / BASE_DIST))
		target_dist = maxf(target_dist, BASE_DIST * zoom_now)
		if locked:
			# the arena's fit-the-span distance, known before the y framing below uses it
			target_dist = maxf(target_dist, _lock_dist(asp))
		match mode:
			"x":
				var want := (mnx + mxx) * 0.5 + 2.5
				want = maxf(want, mxx - half_h(dist) * asp * 0.35)
				if fw > 0.0:
					want = lerpf(want, u.get_center().x, fw)
				if want > cx and not locked:
					cx = lerpf(cx, want, clampf(delta * 6.0, 0.0, 1.0))
				# frame the players' footing (jumps don't drag the view), but keep
				# everyone inside a comfy margin
				var hh := half_h(target_dist)
				var wy := avg_y + y_above(hh)
				if fw > 0.0:
					wy = lerpf(wy, u.get_center().y, fw)
				wy = minf(wy, _y_for_bot(bot, hh))
				var tneed := _y_for_top(top, hh)
				wy = maxf(wy, tneed)   # the HUD band wins: nobody under the panels
				wy = maxf(wy, floor_y)
				# catch up quicker when someone is heading under the panels
				cy = lerpf(cy, wy, clampf(delta * (9.0 if cy < tneed else 3.0), 0.0, 1.0))
			"y_up":
				# climb with the heroes' FOOTING (cam_y), so a falling or respawning hero never
				# drags the view up; never past ceil_y
				var fmn := 1e9
				var fmx := -1e9
				for p in ps:
					var fcy = p.get("cam_y")
					var fy: float = float(fcy) if fcy != null else (p as Node3D).global_position.y
					fmn = minf(fmn, fy)
					fmx = maxf(fmx, fy)
				var tneed2 := _y_for_top(top, half_h(target_dist))
				var wy2 := minf(maxf((fmn + fmx) * 0.5 + 2.0, tneed2), ceil_y)
				if wy2 > cy:
					cy = lerpf(cy, wy2, clampf(delta * (10.0 if cy < tneed2 else 5.0), 0.0, 1.0))
				var wx := (mnx + mxx) * 0.5
				if not locked:
					cx = lerpf(cx, wx, clampf(delta * 1.5, 0.0, 1.0))
			"auto_x":
				if not locked:
					cx += speed * delta
					# the scroll is a minimum: a squad that outruns it is followed like in "x"
					# mode (a bit left of centre, room ahead) instead of piling up on the right edge
					var want3 := maxf((mnx + mxx) * 0.5 + 2.5, mxx - half_h(dist) * asp * 0.35)
					if want3 > cx:
						cx = lerpf(cx, want3, clampf(delta * 3.0, 0.0, 1.0))
				var hh3 := half_h(target_dist)
				var wy3 := minf(avg_y + y_above(hh3), _y_for_bot(bot, hh3))
				wy3 = maxf(wy3, _y_for_top(top, hh3))
				cy = lerpf(cy, maxf(wy3, floor_y), clampf(delta * 3.0, 0.0, 1.0))
			"auto_y":
				cy = minf(cy + speed * delta, maxf(ceil_y, cy))
	if locked:
		var w := lock_x1 - lock_x0
		target_dist = maxf(maxf(BASE_DIST * zoom_now, BASE_DIST), _lock_dist(asp))
		var mid := (lock_x0 + lock_x1) * 0.5
		cx = lerpf(cx, mid, clampf(delta * 4.0, 0.0, 1.0))
		# never let the view slide past the arena walls (heroes pushing the edge can't drag it)
		var hw := half_h(dist) * asp
		if hw * 2.0 <= w:
			cx = clampf(cx, lock_x0 + hw, lock_x1 - hw)
	target_dist = minf(target_dist, max_dist())   # the hero-size floor always wins
	dist = lerpf(dist, target_dist, clampf(delta * 1.5, 0.0, 1.0))
	trauma = maxf(0.0, trauma - delta * 1.8)
	_apply(delta)
	_fade_occluders(delta, ps)


## a hero's on-screen body: their own ~1.8 m, or the box of the ride they're in
func _body(p: Node, pp: Vector3) -> Rect2:
	var v = p.get("in_vehicle")
	if v != null and is_instance_valid(v) and v is Node3D:
		var bs = v.get("box_size")
		if bs is Vector2 or bs is Vector3:
			var vp: Vector3 = (v as Node3D).global_position
			var r := Rect2(vp.x - float(bs.x) * 0.5, vp.y, float(bs.x), float(bs.y))
			return r.merge(Rect2(pp.x - 0.4, pp.y, 0.8, 1.8))
	return Rect2(pp.x - 0.4, pp.y, 0.8, 1.8)


## the lowest view centre that keeps `top` (+0.6 m) below the HUD band
func _y_for_top(top: float, hh: float) -> float:
	return top + 0.6 - hh * (1.0 - 2.0 * SAFE_TOP)


## the highest view centre that keeps `bot` (-0.3 m) above the bottom band
func _y_for_bot(bot: float, hh: float) -> float:
	return bot - 0.3 + hh * (1.0 - 2.0 * SAFE_BOT)


func _lock_dist(asp: float) -> float:
	return ((lock_x1 - lock_x0) * 0.5 / asp) / tan(deg_to_rad(FOV * 0.5))


func _fade_occluders(delta: float, ps: Array) -> void:
	_fade_scan -= delta
	if _fade_scan <= 0.0:
		_fade_scan = 0.5
		_fade_list.clear()
		for n in get_tree().get_nodes_in_group(FADE_GROUP):
			if not (n is Node3D) or not (n as Node).is_inside_tree():
				continue
			var geoms: Array = []
			if n is GeometryInstance3D:
				geoms.append(n)
			for g in (n as Node).find_children("*", "GeometryInstance3D", true, false):
				geoms.append(g)
			var bb := AABB()
			var first := true
			for g in geoms:
				var gi := g as GeometryInstance3D
				if gi is MeshInstance3D and (gi as MeshInstance3D).mesh == null:
					continue
				var gb: AABB = gi.global_transform * gi.get_aabb()
				bb = gb if first else bb.merge(gb)
				first = false
			if first or bb.end.z < 0.3:
				continue   # behind the heroes: can't hide them
			_fade_list.append([bb, geoms, FADE_PLAT if String((n as Node).name).begins_with("Plat") else FADE_TO])
	var want := {}
	_fade_geo.clear()
	if not ps.is_empty() and not _fade_list.is_empty():
		var cp := global_position
		var view := _rect.grow(4.0)
		for e in _fade_list:
			var bb2: AABB = e[0]
			if bb2.end.x < view.position.x or bb2.position.x > view.end.x:
				continue
			var hit := false
			for p in ps:
				var hp: Vector3 = (p as Node3D).global_position
				if bb2.intersects_segment(cp, hp + Vector3(0, 0.6, 0)) or bb2.intersects_segment(cp, hp + Vector3(0, 1.4, 0)):
					hit = true
					break
			if hit:
				for g in e[1]:
					if is_instance_valid(g):
						want[(g as Object).get_instance_id()] = float(e[2])
						_fade_geo[(g as Object).get_instance_id()] = g
	for id in want.keys():
		_fading[id] = _fade_geo[id]
	for id in _fading.keys():
		var gi2 = _fading[id]
		if not is_instance_valid(gi2):
			_fading.erase(id)
			continue
		var goal: float = float(want[id]) if want.has(id) else 0.0
		(gi2 as GeometryInstance3D).transparency = move_toward((gi2 as GeometryInstance3D).transparency, goal, delta * 3.0)
		if goal == 0.0 and (gi2 as GeometryInstance3D).transparency <= 0.0:
			_fading.erase(id)
	faded_count = _fading.size()


func _apply(_delta: float) -> void:
	var hh := half_h()
	var asp := aspect()
	_rect = Rect2(cx - hh * asp, cy - hh, hh * asp * 2.0, hh * 2.0)
	var pitch := deg_to_rad(PITCH)
	var off := Vector3(0, -sin(pitch) * dist, cos(pitch) * dist)
	var sh := Vector3.ZERO
	if trauma > 0.0:
		var k := trauma * trauma
		sh = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * k * 0.9
	global_position = Vector3(cx, cy, 0) + off + sh
	rotation = Vector3(pitch, 0, sh.x * 0.01)
