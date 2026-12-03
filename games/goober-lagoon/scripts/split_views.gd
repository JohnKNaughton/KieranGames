extends Node
## Split screen for 1..8 players, shared by the islands that use it
## (Monkeysphere Island; Fall Dudes). Add one as a child of the mode's node:
##
##   var sv = preload("res://scripts/split_views.gd").new()
##   sv.home = island                 # never hidden; far islands are, from 2 views up
##   add_child(sv)
##   sv.set_overlay(my_hud_control)   # optional, drawn over the views, under the menus
##   sv.set_players([{"player": wren, "col": c, "target": node}, ...])   # again on join / leave
##   ... every frame write view.xf (world) and view.fov of each sv.views ...
##   sv.close()                       # everything back as it was
##
## With one player there is no SubViewport: the ordinary screen and the camera
## rig stay (place rig.cam from views[0].xf yourself, e.g. in cam_overlay). With
## two or more, the main 3D picture is off and each view has its own camera.
## Photo mode, cutscene cameras and the title get the whole screen meanwhile.
## Closes itself when it leaves the tree. Only one may be open at a time.

## How sharp each view is drawn (1 = native), by number of views.
const SHARP := [1.0, 1.0, 1.0, 0.9, 0.85, 0.8, 0.8, 0.75, 0.75]
const KEEP_R := 190.0                # m: islands nearer to home stay visible


## One player's window. Subclass it (see `make_view`) for a mode's own camera state.
class View:
	var player                       # who it belongs to
	var target                       # what it follows (the caller's business)
	var num := 1
	var name := ""
	var col := Color.WHITE
	var rect := Rect2()              # on the HUD canvas
	var vp: SubViewport = null       # null with one player
	var tex: TextureRect = null
	var cam: Camera3D = null         # null with one player
	var xf := Transform3D.IDENTITY   # the caller puts the camera here (world)
	var fov := 70.0


var home: Node3D = null
var far_full := 1600.0               # camera far, one and two views
var far_small := 700.0               # ... three or more
var make_view := Callable()          # -> View (or a subclass); unset = View.new()
var views: Array = []                # View, in player order
var split := 0                       # how many SubViewports are up (0 = the ordinary screen)
var hidden_isles: Array = []         # far islands switched off for the small views
var layer: CanvasLayer = null        # null while closed

var _overlay: Control = null
var _sun_shadow = null
var _glow = null
var _disabled_root := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # the views stay up behind the pause menu


func _exit_tree() -> void:
	close()


## Who is playing, in view order: {"player", "col", "target", "num"?, "name"?}.
## Somebody who already has a View keeps it (and its camera state).
func set_players(list: Array) -> void:
	var old := views.duplicate()
	for w in old:
		_drop_vp(w)
	views.clear()
	if list.is_empty():
		close()
		return
	_open_layer()
	split = list.size() if list.size() > 1 else 0
	for e in list:
		var w = null
		for o in old:
			if is_instance_valid(o.player) and o.player == e["player"]:
				w = o
		if w == null:
			w = make_view.call() if make_view.is_valid() else View.new()
		w.player = e["player"]
		w.target = e.get("target")
		w.col = e.get("col", Color.WHITE)
		w.num = int(e.get("num", views.size() + 1))
		w.name = str(e.get("name", ""))
		views.append(w)
		if split > 0:
			_make_vp(w)
	if _overlay != null and is_instance_valid(_overlay):
		layer.move_child(_overlay, -1)
	_graphics(maxi(1, split))
	_fit()
	_show()


## A Control drawn over the views (full rect). Freed by close().
func set_overlay(c: Control) -> void:
	_open_layer()
	_overlay = c
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(c)


func view_of(player):
	for w in views:
		if is_instance_valid(w.player) and w.player == player:
			return w
	return null


## Everything as it was. Safe to call twice, and while the world is going away.
func close() -> void:
	for w in views:
		_drop_vp(w)
	views.clear()
	split = 0
	_root_3d(true)
	_graphics(1)
	if layer != null and is_instance_valid(layer):
		layer.queue_free()
	layer = null
	_overlay = null


## Something else has the screen (photo mode, a cutscene, the title)?
func blocked() -> bool:
	return _photo_on() or (Game.hud != null and is_instance_valid(Game.hud) and Game.hud.title_open) or (Game.rig != null and is_instance_valid(Game.rig) and Game.rig.cine_cam.current)


func _open_layer() -> void:
	if layer != null and is_instance_valid(layer):
		return
	layer = CanvasLayer.new()
	layer.layer = 5                  # over the world, under the HUD's messages and menus (10)
	layer.name = "SplitViews"
	add_child(layer)


func _make_vp(w) -> void:
	w.vp = SubViewport.new()
	w.vp.handle_input_locally = false
	w.vp.gui_disable_input = true
	w.vp.positional_shadow_atlas_size = 0
	w.vp.msaa_3d = get_viewport().msaa_3d if split <= 2 else Viewport.MSAA_DISABLED
	w.vp.mesh_lod_threshold = 1.0 if split <= 2 else (2.5 if split <= 4 else 5.0)
	w.vp.audio_listener_enable_3d = false
	w.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	w.cam = Camera3D.new()
	w.cam.far = far_full if split <= 2 else far_small
	w.vp.add_child(w.cam)
	layer.add_child(w.vp)
	w.cam.current = true
	w.cam.global_transform = w.xf
	w.cam.fov = w.fov
	w.tex = TextureRect.new()
	w.tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	w.tex.stretch_mode = TextureRect.STRETCH_SCALE
	w.tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.tex.texture = w.vp.get_texture()
	layer.add_child(w.tex)


func _drop_vp(w) -> void:
	if w.vp != null and is_instance_valid(w.vp):
		w.vp.queue_free()
	if w.tex != null and is_instance_valid(w.tex):
		w.tex.queue_free()
	w.vp = null
	w.tex = null
	w.cam = null


## View rectangles for n players on a canvas of this size.
static func rects(n: int, size: Vector2) -> Array:
	var rows: Array = [[1], [2], [1, 2], [2, 2], [2, 3], [3, 3], [3, 4], [4, 4]][clampi(n, 1, 8) - 1]
	var out: Array = []
	var gap := 4.0
	var hh: float = size.y / rows.size()
	for y in rows.size():
		var k: int = rows[y]
		for x in k:
			var ww: float = size.x / k
			out.append(Rect2(x * ww + (gap * 0.5 if x > 0 else 0.0), y * hh + (gap * 0.5 if y > 0 else 0.0),
				ww - (gap * 0.5 if x > 0 else 0.0) - (gap * 0.5 if x < k - 1 else 0.0),
				hh - (gap * 0.5 if y > 0 else 0.0) - (gap * 0.5 if y < rows.size() - 1 else 0.0)))
	return out


func _fit() -> void:
	if views.is_empty() or layer == null:
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var win := Vector2(get_window().size)
	var k := clampf(win.y / maxf(1.0, size.y), 0.25, 4.0)
	var rs := rects(views.size(), size)
	var sharp: float = SHARP[clampi(views.size(), 0, 8)]
	if str(Game.settings.get("quality", "")) == "low" or get_viewport().scaling_3d_scale < 0.8:
		sharp *= 0.8
	for i in mini(views.size(), rs.size()):
		var w = views[i]
		w.rect = rs[i]
		if w.vp != null:
			w.tex.position = w.rect.position
			w.tex.size = w.rect.size
			var want := Vector2i((w.rect.size * k * sharp).round()).max(Vector2i(64, 64))
			if w.vp.size != want:
				w.vp.size = want


## The shared sky and sun get cheaper as the views multiply; 1 = as it was.
func _graphics(n: int) -> void:
	for e in hidden_isles:
		if is_instance_valid(e):
			e.visible = true
	hidden_isles.clear()
	var m = Game.main
	if m == null or not is_instance_valid(m):
		return
	var sun = m.get("sun")
	var env = m.get("env")
	if n >= 3 and sun != null and is_instance_valid(sun):
		if _sun_shadow == null:
			_sun_shadow = sun.shadow_enabled
		sun.shadow_enabled = false
	elif _sun_shadow != null:
		if sun != null and is_instance_valid(sun):
			sun.shadow_enabled = _sun_shadow
		_sun_shadow = null
	if n >= 3 and env != null:
		if _glow == null:
			_glow = env.glow_enabled
		env.glow_enabled = false
	elif _glow != null:
		if env != null:
			env.glow_enabled = _glow
		_glow = null
	if n < 2 or home == null or not is_instance_valid(home):
		return
	var pc = m.get_node_or_null("PerfCull")
	if pc == null:
		return
	for e in pc.roots:
		var o = e[0]
		if not is_instance_valid(o) or o == home or not o.visible:
			continue
		var c: Vector2 = e[1]
		if c.distance_to(Vector2(home.global_position.x, home.global_position.z)) > KEEP_R and not o.is_ancestor_of(home) and not (Game.boat != null and o.is_ancestor_of(Game.boat)):
			o.visible = false
			hidden_isles.append(o)


func _root_3d(on: bool) -> void:
	var root := get_tree().root if is_inside_tree() else null
	if root == null:
		return
	if on and _disabled_root:
		_disabled_root = false
		root.disable_3d = false
	elif not on and not _disabled_root:
		_disabled_root = true
		root.disable_3d = true


func _photo_on() -> bool:
	var h = Game.hud
	if h == null or not is_instance_valid(h):
		return false
	var ph = preload("res://scripts/photo_mode.gd").inst()
	return ph != null and is_instance_valid(ph) and bool(ph.active)


func _show() -> void:
	if layer == null or not is_instance_valid(layer):
		return
	var other := blocked()
	layer.visible = not other
	var full := split > 0 and not other
	for w in views:
		if w.vp != null:
			w.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if full else SubViewport.UPDATE_DISABLED
	_root_3d(not full)


## Runs after the caller's own _process (a child comes after its parent).
func _process(_delta: float) -> void:
	if layer == null:
		return
	_show()
	_fit()
	for w in views:
		if w.cam != null and is_instance_valid(w.cam):
			w.cam.global_transform = w.xf
			w.cam.fov = w.fov
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.visible = not (Game.hud != null and is_instance_valid(Game.hud) and (Game.hud.menu_open or Game.hud.map_open))
		_overlay.queue_redraw()
