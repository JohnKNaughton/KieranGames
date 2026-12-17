extends CanvasLayer
## BIOSLOP "FRIENDS" gallery (GROTTO). A title-menu screen of every grotto friend.
##   var gal = load("res://scripts/bs_grotto_gallery.gd").new()
##   add_child(gal)                 # it reads every pad + keyboard itself (BsInput)
##   gal.closed.connect(func(): ...) # ○ / Esc / Backspace closes it (it frees itself)
## Left: a 5 x 3 grid of badges (found = the friend's colour + name, else "???").
## Right: the selected friend turning on a little stage (a silhouette until found),
## its name, where it lives and a one-line blurb. Runs while the tree is paused.

signal closed

const Grotto = preload("res://scripts/bs_grotto.gd")
const NPCS = preload("res://scripts/bs_grotto_npcs.gd")
const BsInput = preload("res://scripts/bs_input.gd")
var UI = null   # ui_kit.gd, loaded at runtime (it needs the Sfx autoload)

const MISSION_NAMES := {1: "Slop Beach / Sogsworth", 2: "The Abyss Trench", 3: "Launchpad Panic",
	4: "Orbital Slop Station", 5: "Moon Colony", 6: "The Slop Core", 7: "The Cosmic Cafeteria",
	8: "The Dune Sea", 9: "Spice Citadel"}   # D1/D2 working titles (WRITING_NEEDED)

var sel := 0
var root: Control
var canvas: Control
var vp: SubViewport
var stage: Node3D
var model: Node3D
var ids: Array = []
var found: Array = []
var t := 0.0
var _armed := 0


func _ready() -> void:
	UI = load("res://scripts/ui_kit.gd")
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	ids = Grotto.ids()
	found = Grotto.found_ids()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.05, 0.13, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	# the 3D stage
	vp = SubViewport.new()
	vp.size = Vector2i(560, 560)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.25, 6.2)
	cam.rotation_degrees = Vector3(-4, 0, 0)
	stage.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	stage.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.8, 1.0)
	env.ambient_light_energy = 0.6
	we.environment = env
	stage.add_child(we)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.3
	cm.bottom_radius = 1.4
	cm.height = 0.2
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("6a4a8a")
	disc.material_override = dm
	disc.position = Vector3(0, -0.1, 0)
	stage.add_child(disc)
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_draw_all)
	root.add_child(canvas)
	_pick(0)


func _pick(i: int) -> void:
	sel = (i + ids.size()) % ids.size()
	if model != null and is_instance_valid(model):
		model.queue_free()
	var id: String = ids[sel]
	model = NPCS.build(id)
	stage.add_child(model)
	var h: float = float(model.get("height"))
	var s := clampf(1.9 / maxf(h, 1.0), 0.8, 1.25)
	model.scale = Vector3.ONE * s
	if model.get("lift") != null:
		model.set("lift", minf(float(model.get("lift")), 0.4))
	if not found.has(id):
		NPCS.silhouette(model)


func _process(delta: float) -> void:
	t += delta
	if model != null and is_instance_valid(model):
		model.rotation.y = sin(t * 0.8) * 0.5
	_armed += 1
	if _armed > 2:
		var dx := 0
		var dy := 0
		var close := false
		for dev in [-1, 0, 1, 2, 3, 4, 5, 6, 7, 100, 101, 102, 103]:
			var inp: Dictionary = BsInput.read(dev)
			if inp.get("left_p", false):
				dx -= 1
			if inp.get("right_p", false):
				dx += 1
			if inp.get("up_p", false):
				dy -= 1
			if inp.get("down_p", false):
				dy += 1
			if inp.get("back_p", false):
				close = true
		if close:
			UI.play_ui("back")
			closed.emit()
			queue_free()
			return
		if dx != 0 or dy != 0:
			var col := sel % 5 + dx
			var row := sel / 5 + dy
			col = (col + 5) % 5
			var nrows := ceili(ids.size() / 5.0)
			row = (row + nrows) % nrows
			_pick(mini(row * 5 + col, ids.size() - 1))
			UI.play_ui("move")
	canvas.queue_redraw()


func _draw_all() -> void:
	var vs := canvas.size
	var f: Font = UI.font()
	var k := vs.y / 720.0
	# title
	var title := "FRIENDS FOUND  %d / %d" % [found.size(), Grotto.total()]
	canvas.draw_string_outline(f, Vector2(48, 78) * k, title, HORIZONTAL_ALIGNMENT_LEFT, -1, int(46 * k), int(10 * k), UI.INK)
	canvas.draw_string(f, Vector2(48, 78) * k, title, HORIZONTAL_ALIGNMENT_LEFT, -1, int(46 * k), UI.GOLD)
	# badge grid
	var cw := 104.0 * k
	var o := Vector2(56, 112) * k
	for i in ids.size():
		var id: String = ids[i]
		var fr: Dictionary = Grotto.FRIENDS[id]
		var c := o + Vector2((i % 5) * cw, (i / 5) * cw * 1.3)
		var ctr := c + Vector2(cw * 0.45, cw * 0.45)
		var got := found.has(id)
		var col: Color = fr["color"] if got else Color(0.22, 0.18, 0.3)
		if i == sel:
			canvas.draw_circle(ctr, cw * 0.47 + sin(t * 6.0) * 2.0 * k, UI.GOLD)
		canvas.draw_circle(ctr, cw * 0.42, UI.INK)
		canvas.draw_circle(ctr, cw * 0.38, col)
		var star := "★" if got else "?"
		var fs := int(40 * k)
		var sw: float = f.get_string_size(star, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		canvas.draw_string_outline(f, ctr + Vector2(-sw * 0.5, fs * 0.35), star, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(8 * k), UI.INK)
		canvas.draw_string(f, ctr + Vector2(-sw * 0.5, fs * 0.35), star, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if got else UI.DIM)
		var nm := str(fr["name"]).trim_prefix("The ") if got else "???"
		var nfs := int(15 * k)
		var nw: float = f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
		canvas.draw_string(f, Vector2(ctr.x - minf(nw, cw) * 0.5, c.y + cw * 1.05), nm, HORIZONTAL_ALIGNMENT_LEFT, cw, nfs, UI.CREAM if got else UI.DIM)
	# the stage + card on the right
	var id2: String = ids[sel]
	var fr2: Dictionary = Grotto.FRIENDS[id2]
	var got2 := found.has(id2)
	var sr := Rect2(Vector2(720, 70) * k, Vector2(500, 430) * k)
	canvas.draw_rect(sr, Color(1, 1, 1, 0.06))
	canvas.draw_texture_rect(vp.get_texture(), Rect2(sr.position + Vector2((sr.size.x - sr.size.y) * 0.5, 0), Vector2(sr.size.y, sr.size.y)), false)
	var nm2 := str(fr2["name"]).to_upper() if got2 else "? ? ?"
	canvas.draw_string_outline(f, Vector2(720, 548) * k, nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(38 * k), int(9 * k), UI.INK)
	canvas.draw_string(f, Vector2(720, 548) * k, nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(38 * k), (fr2["color"] as Color).lightened(0.3) if got2 else UI.DIM)
	var mid := int(fr2["mission"])
	# D1/D2 (ids 8/9) sit between other chapters, so they go by name, not number
	var where := ("Hides somewhere in Mission %d: %s" % [load("res://scripts/bs_save.gd").pos_of(mid), MISSION_NAMES.get(mid, "")]) if mid <= 7 else ("Hides somewhere in the desert: %s" % MISSION_NAMES.get(mid, ""))
	canvas.draw_string(f, Vector2(720, 584) * k, where, HORIZONTAL_ALIGNMENT_LEFT, 520 * k, int(18 * k), UI.SKY)
	var blurb := str(fr2["blurb"]) if got2 else "Not found yet. Look for cracked walls, slop waterfalls, glowing shafts and tricky jumps!"
	canvas.draw_multiline_string(f, Vector2(720, 616) * k, blurb, HORIZONTAL_ALIGNMENT_LEFT, 520 * k, int(19 * k), 3, UI.CREAM)
	var hint := "◀ ▶ ▲ ▼ choose      ○ back"
	canvas.draw_string(f, Vector2(48, 690) * k, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * k), UI.DIM)
