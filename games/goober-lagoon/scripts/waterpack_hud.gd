extends Control
## Spout's little gauge, tucked under the item slot (top right): the current
## nozzle as a coloured chip (with the switch button), the tank level, and a
## thin hover-puff / rocket-pressure bar. Fades in while Spout is in use,
## draining, refilling or just switched, and fades away again like the rest
## of the HUD (hud.gd _fade: in 6/s, out 1.5/s). Lives on its own CanvasLayer
## (waterpack.gd makes it), so hud.gd needs no changes.

const UI = preload("res://scripts/ui_kit.gd")
const Model = preload("res://scripts/waterpack_model.gd")

const W := 236.0
const H := 62.0

var pack                       # waterpack.gd Pack
var k := 0.0                   # fade
var _shown := -1.0             # smoothed tank level
var _seen_water := -1.0
var _seen_noz := ""
var _busy_t := 0.0             # keep showing for this long after something happened
var _pop := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(W, H)


func _process(delta: float) -> void:
	if pack == null or not is_instance_valid(pack):
		return
	var h = Game.hud
	var blocked: bool = get_tree().paused or not pack.worn or not pack.driven()
	if h != null:
		blocked = blocked or h.title_open or h.menu_open or h.map_open or h.dialog_active
	var water: float = pack.water
	var noz: String = pack.nozzle
	if noz != _seen_noz:
		if _seen_noz != "":
			_busy_t = 2.5
			_pop = 1.0
		_seen_noz = noz
	if _seen_water >= 0.0 and absf(water - _seen_water) > 0.01:
		_busy_t = maxf(_busy_t, 1.6)
	_seen_water = water
	if pack.active != "" or pack.charge > 0.0 or (pack.hover_fuel < 0.999 and not pack.grounded):
		_busy_t = maxf(_busy_t, 1.2)
	if Input.is_action_pressed("item") and Game.slot_item == "spout":
		_busy_t = maxf(_busy_t, 1.0)
	_busy_t = maxf(0.0, _busy_t - delta)
	var want: bool = not blocked and (_busy_t > 0.0 or water <= pack.low_water)
	k = move_toward(k, 1.0 if want else 0.0, delta * (6.0 if want else 1.5))
	_pop = maxf(0.0, _pop - delta * 3.0)
	var vs := get_viewport().get_visible_rect().size
	position = Vector2(vs.x - 20.0 - W, 178.0)
	var a := k
	if h != null and h.get("hud_layer") != null:
		a *= float(h.hud_layer.modulate.a)      # cutscene letterbox fades the HUD
	modulate.a = a
	visible = a > 0.01
	if visible:
		queue_redraw()


func _draw() -> void:
	if pack == null:
		return
	var lvl: float = clampf(pack.water / pack.max_w, 0.0, 1.0)
	_shown = lvl if _shown < 0.0 else lerpf(_shown, lvl, 0.3)
	var low: bool = pack.water <= pack.low_water
	var sb := UI.panel(Color(0.05, 0.07, 0.18, 0.8), Color(UI.INK, 0.9), 28, 3, 0)
	sb.shadow_size = 0
	draw_style_box(sb, Rect2(Vector2.ZERO, Vector2(W, H)))
	# --- nozzle chip
	var noz: String = pack.nozzle
	var col: Color = Model.TIP_COLORS.get(noz, UI.SKY)
	var c := Vector2(31, H * 0.5)
	var r := 21.0 * (1.0 + 0.2 * sin(_pop * PI))
	draw_circle(c, r + 3.0, UI.INK)
	draw_circle(c, r, col)
	draw_arc(c, r - 2.5, PI * 1.1, PI * 1.9, 12, Color(1, 1, 1, 0.45), 2.5, true)
	_icon(noz, c, r * 0.62)
	# switch button, small, at the chip's lower right
	UI.draw_glyph(self, "nozzle", c + Vector2(r * 0.45, r * 0.75), 20.0)
	# --- name + tank bar
	var f := UI.font()
	var x0 := 66.0
	UI.draw_text(self, f, Vector2(x0, 23), str(pack.nozzle_labels.get(noz, noz)).to_upper(), 17, UI.CREAM, 5)
	var bw := W - x0 - 16.0
	var br := Rect2(Vector2(x0, 30), Vector2(bw, 13))
	draw_rect(br.grow(2.5), UI.INK)
	draw_rect(br, Color(0.12, 0.2, 0.3))
	var wc := Color("5fd3ff")
	if low:
		wc = Color("ff8a5a") if int(Game.now() * 4.0) % 2 == 0 else Color("ffb08a")
	draw_rect(Rect2(br.position, Vector2(bw * _shown, br.size.y)), wc)
	draw_rect(Rect2(br.position, Vector2(bw * _shown, br.size.y * 0.35)), Color(1, 1, 1, 0.3))
	for i in range(1, 4):
		var tx := br.position.x + bw * i / 4.0
		draw_line(Vector2(tx, br.position.y), Vector2(tx, br.end.y), Color(UI.INK, 0.55), 2.0)
	# --- hover puff (green) / rocket pressure (gold): thin bar underneath
	var thin := Rect2(Vector2(x0, br.end.y + 5.0), Vector2(bw, 5))
	var tk := -1.0
	var tc := UI.GOLD
	if pack.charge > 0.0:
		tk = clampf(pack.charge / pack.rocket_charge, 0.0, 1.0)
	elif noz == "hover" and (pack.hover_fuel < 0.999 or pack.active == "hover"):
		tk = pack.hover_fuel
		tc = Model.TIP_COLORS["hover"]
	if tk >= 0.0:
		draw_rect(thin.grow(1.5), Color(UI.INK, 0.9))
		draw_rect(Rect2(thin.position, Vector2(bw * tk, thin.size.y)), tc)


func _icon(noz: String, c: Vector2, s: float) -> void:
	var ink := UI.INK
	match noz:
		"spray":
			for i in 3:
				var y := (i - 1) * s * 0.55
				draw_line(c + Vector2(-s * 0.8, y), c + Vector2(s * 0.5 - absf(y) * 0.4, y), ink, 3.0, true)
			draw_circle(c + Vector2(s * 0.8, 0), s * 0.22, ink)
		"hover":
			for sx in [-1.0, 1.0]:
				var x: float = sx * s * 0.42
				draw_line(c + Vector2(x, -s * 0.7), c + Vector2(x, s * 0.4), ink, 3.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(x - s * 0.3, s * 0.3), c + Vector2(x + s * 0.3, s * 0.3), c + Vector2(x, s * 0.85)]), ink)
		"rocket":
			draw_line(c + Vector2(0, s * 0.8), c + Vector2(0, -s * 0.2), ink, 4.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.55, -s * 0.1), c + Vector2(s * 0.55, -s * 0.1), c + Vector2(0, -s * 0.9)]), ink)
		"turbo":
			for i in 2:
				var x := -s * 0.55 + i * s * 0.6
				draw_polyline(PackedVector2Array([c + Vector2(x, -s * 0.6), c + Vector2(x + s * 0.5, 0), c + Vector2(x, s * 0.6)]), ink, 3.5, true)
