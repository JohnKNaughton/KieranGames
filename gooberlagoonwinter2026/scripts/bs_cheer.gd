extends Control
## SHELL: a row of up to 4 cheering hero models (HEROES' `pose("cheer")`), each in its own
## small SubViewport, laid over a card (MISSION COMPLETE, the ending, BEST RUN sign-in).
##   var c = load("res://scripts/bs_cheer.gd").new(); add_child(c)
##   c.show_lineup([{"slot": 0, "hero": "zip"}, ...], [Rect2(...), ...])   # one rect per hero
##   c.hide_lineup()
## Models are cached per slot + hero, so re-showing the same squad doesn't rebuild them.
## Viewports only render while visible (UPDATE_WHEN_VISIBLE); at most 4 exist.
## Tests: `c.count()` (heroes shown), `c.models` (slot -> Node3D), `c.posed` (last pose name).

const SAVE := preload("res://scripts/bs_save.gd")
const MAX := 4
const VP_SIZE := Vector2i(220, 250)

var boxes: Array = []        # SubViewportContainer x4
var models := {}             # slot -> Node3D
var _keys := {}              # slot -> "hero|slot"
var _shown := 0
var _t := 0.0
var posed := ""
var _heroes = null


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if ResourceLoader.exists("res://scripts/bs_heroes.gd"):
		_heroes = load("res://scripts/bs_heroes.gd")
	visible = false


func _ensure_boxes() -> void:
	if not boxes.is_empty():
		return
	for i in MAX:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.visible = false
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = VP_SIZE
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		vp.msaa_3d = Viewport.MSAA_2X
		box.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 30.0
		var cp := Vector3(0, 1.1, 4.8)
		cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0.95, 0) - cp), cp)
		vp.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, 30, 0)
		sun.light_energy = 1.2
		vp.add_child(sun)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.75, 0.75, 0.85)
		e.ambient_light_energy = 0.9
		env.environment = e
		vp.add_child(env)
		add_child(box)
		boxes.append(box)


## heroes: [{slot, hero}], rects: where each one stands (screen px). Extra heroes past 4 are skipped.
func show_lineup(heroes: Array, rects: Array) -> void:
	_ensure_boxes()
	_shown = mini(mini(heroes.size(), rects.size()), MAX)
	for i in MAX:
		var box: SubViewportContainer = boxes[i]
		if i >= _shown:
			box.visible = false
			continue
		var e: Dictionary = heroes[i]
		var slot := int(e.get("slot", i))
		var hid := str(e.get("hero", ""))
		_put_model(i, slot, hid)
		var r: Rect2 = rects[i]
		box.position = r.position
		box.size = r.size
		box.visible = true
	visible = _shown > 0
	_t = 0.0


func hide_lineup() -> void:
	visible = false
	_shown = 0
	for b in boxes:
		(b as Control).visible = false


func count() -> int:
	return _shown if visible else 0


func _put_model(i: int, slot: int, hid: String) -> void:
	var vp: SubViewport = (boxes[i] as Node).get_child(0)
	var key := "%s|%d|%d" % [hid, slot, i]
	if _keys.get(i, "") == key and models.has(i) and is_instance_valid(models[i]):
		return
	if models.has(i) and is_instance_valid(models[i]):
		(models[i] as Node).queue_free()
	var col: Color = SAVE.SLOT_COLORS[slot % 4]
	var m: Node3D = null
	if _heroes != null:
		var got = _heroes.build(hid, col)
		if got is Node3D:
			m = got
	if m == null:   # HEROES missing: a plain capsule in the slot colour
		m = Node3D.new()
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.4
		cap.height = 1.5
		body.mesh = cap
		body.position.y = 0.75
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		body.material_override = mat
		m.add_child(body)
	vp.add_child(m)
	models[i] = m
	_keys[i] = key


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta / maxf(Engine.time_scale, 0.01)
	for i in _shown:
		var m = models.get(i)
		if m == null or not is_instance_valid(m):
			continue
		var tt := _t + i * 0.37   # out of step, so the row ripples
		(m as Node3D).rotation.y = 0.8 + sin(tt * 1.3) * 0.2   # a 3/4 turn: the raised blaster swings clear of the face (QA)
		if m.has_method("pose"):
			m.pose("cheer", tt, Vector2.RIGHT)
			posed = "cheer"


## Move the shown heroes (cards slide in); models stay.
func place(rects: Array) -> void:
	for i in mini(_shown, rects.size()):
		var box: Control = boxes[i]
		var r: Rect2 = rects[i]
		box.position = r.position
		box.size = r.size
