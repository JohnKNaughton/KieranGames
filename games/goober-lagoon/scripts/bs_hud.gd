extends CanvasLayer
## BIOSLOP in-game HUD (SHELL). CORE creates it:
##   hud = load("res://scripts/bs_hud.gd").new(); add_child(hud); hud.setup(self)
## It reads the players straight off bs_main.players (contract fields) every frame.
## Public:
##   boss_bar(name, frac)            frac <= 0 hides it
##   say(text, who)                  a short radio bark (portrait box, typed text, queued)
##   pop_score(world_pos, pts, color) a floating "+100"
##   flash(text, color)              a big centre word ("1UP!", "BOSS!") for ~1.2 s
##   mission_card(idx, title, sub)   (CORE calls it) -> the shell's "MISSION N START!" card
##   on_score(slot, pts)             (CORE calls it) the panel's score bumps
##   go_arrow()                      (CORE calls it on unlock) flash "GO ->" for 2.5 s
##   deaths() -> int                 the squad's death count shown top-centre (skull + number)
## The HUD hides itself until mission_started, and the shell hides it on its own screens.
## Layout: P1 top-left, P2 top-right, P3 and P4 next to them (the bottom stays clear
## for the ground). Boss bar bottom-centre, radio barks top-centre (under the panels
## when P3/P4 are in), GO arrow mid-right.

const UI := preload("res://scripts/ui_kit.gd")
const SAVE := preload("res://scripts/bs_save.gd")
const CARDS := preload("res://scripts/bs_cards.gd")
const PANEL := Vector2(370, 118)
const WEAPON_FALLBACK := {"heavy": ["H", Color("ffb03a")], "flame": ["F", Color("ff6a2a")], "laser": ["L", Color("5af0ff")],
	"rocket": ["R", Color("ff4fb0")], "spread": ["S", Color("ff5a5a")]}

var main: Node = null
var root: Control
var boss_name := ""
var boss_frac := 0.0
var boss_lag := 0.0
var boss_t := 0.0
var pops: Array = []         # {pos: Vector2, text, color, t}
var barks: Array = []        # queue of {text, who}
var bark := {}               # the one showing: {text, who, t}
var flashes: Array = []      # {text, color, t}
var go_t := 0.0              # how long the camera has stood still while it could scroll
var go_force := 0.0          # go_arrow() timer
var bump := [0.0, 0.0, 0.0, 0.0]
var _cam_x := -1.0e9
var _t := 0.0
var _roster := {}
var _weapons = null
var _heroes = null
var _first_hero := ""


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(_draw_all)
	add_child(root)
	for h in load("res://scripts/bs_lobby.gd").load_roster():
		_roster[str(h.get("id", ""))] = h
		if _first_hero == "":
			_first_hero = str(h.get("id", ""))
	if ResourceLoader.exists("res://scripts/bs_weapons.gd"):
		_weapons = load("res://scripts/bs_weapons.gd")
	if ResourceLoader.exists("res://scripts/bs_heroes.gd"):
		var hs = load("res://scripts/bs_heroes.gd")
		if hs != null and hs.has_method("icon"):
			_heroes = hs


func setup(m: Node) -> void:
	main = m
	visible = false
	if main != null and main.has_signal("mission_started") and not main.is_connected("mission_started", _on_mission_started):
		main.connect("mission_started", _on_mission_started)


func _on_mission_started(_idx = 0) -> void:
	reset()
	visible = true


## Clears bars, barks and pops (new mission / back to the title).
func reset() -> void:
	boss_name = ""
	boss_frac = 0.0
	boss_lag = 0.0
	pops.clear()
	barks.clear()
	bark = {}
	flashes.clear()
	go_t = 0.0
	_cam_x = -1.0e9


func boss_bar(nm: String, frac: float) -> void:
	if frac <= 0.0:
		boss_frac = 0.0
		boss_name = ""
		return
	if boss_name == "":
		boss_t = 0.0
		boss_lag = frac
	boss_name = nm
	boss_frac = clampf(frac, 0.0, 1.0)


func boss_visible() -> bool:
	return boss_name != "" and boss_frac > 0.0


func say(text: String, who: String = "") -> void:
	if barks.size() >= 4:
		barks.pop_front()
	barks.append({"text": text, "who": who})


func flash(text: String, color: Color = Color("ffd23f")) -> void:
	flashes.append({"text": text, "color": color, "t": 0.0})


func pop_score(world_pos, pts: int, color: Color = Color.WHITE) -> void:
	var sp := Vector2(-1, -1)
	if world_pos is Vector3:
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.is_position_behind(world_pos):
			return
		sp = cam.unproject_position(world_pos)
	elif world_pos is Vector2:
		sp = world_pos
	else:
		return
	if pops.size() >= 40:
		pops.pop_front()
	pops.append({"pos": sp, "text": "+%d" % pts, "color": color, "t": 0.0})


func go_showing() -> bool:
	return go_t > 3.0 or go_force > 0.0


func go_arrow() -> void:
	go_force = 2.5


func on_score(slot: int, _pts: int) -> void:
	if slot >= 0 and slot < 4:
		bump[slot] = 0.25


func mission_card(idx: int, title: String, sub: String) -> void:
	reset()
	var fl := get_tree().get_first_node_in_group("bs_flow") if is_inside_tree() else null
	if fl != null and fl.has_method("show_mission_card"):
		fl.show_mission_card(idx, title, sub)


func _process(delta: float) -> void:
	if not visible:
		return
	var paused: bool = get_tree().paused or (main != null and is_instance_valid(main) and main.get("paused") == true)
	if not paused:
		_t += delta
		for p in pops:
			p["t"] = float(p["t"]) + delta
		pops = pops.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 1.0)
		for fl in flashes:
			fl["t"] = float(fl["t"]) + delta
		flashes = flashes.filter(func(fl: Dictionary) -> bool: return float(fl["t"]) < 1.3)
		boss_t += delta
		boss_lag = move_toward(boss_lag, boss_frac, delta * 0.35) if boss_lag > boss_frac else boss_frac
		_tick_bark(delta)
		_tick_go(delta)
		go_force = maxf(0.0, go_force - delta)
		for i in 4:
			bump[i] = maxf(0.0, float(bump[i]) - delta)
	root.queue_redraw()


func _tick_bark(delta: float) -> void:
	if bark.is_empty():
		if barks.is_empty():
			return
		bark = barks.pop_front()
		bark["t"] = 0.0
	bark["t"] = float(bark["t"]) + delta
	var typed := float(bark["t"]) * 42.0
	var n := str(bark["text"]).length()
	# hold 2.2 s after it's typed (shorter if more are waiting)
	if typed > n + (2.2 if barks.is_empty() else 1.0) * 42.0:
		bark = {}


func _tick_go(delta: float) -> void:
	if main == null or not is_instance_valid(main) or main.get("mission") == null or boss_visible() \
			or (main.get("state") != null and str(main.get("state")) != "playing"):
		go_t = 0.0
		go_force = 0.0
		return
	var cam = main.get("cam")
	if cam == null or not is_instance_valid(cam) or not (cam is Node3D):
		go_t = 0.0
		return
	if cam.get("locked") == true:
		go_t = 0.0
		_cam_x = (cam as Node3D).global_position.x
		return
	var x: float = (cam as Node3D).global_position.x
	if x > _cam_x + 0.05:
		go_t = 0.0
	else:
		go_t += delta
	_cam_x = maxf(_cam_x, x)


# ------------------------------------------------------------------ drawing

func _players() -> Array:
	if main == null or not is_instance_valid(main):
		return []
	var ps = main.get("players")
	return ps if ps is Array else []


func _draw_all() -> void:
	var vs := root.size
	for p in _players():
		if p != null and is_instance_valid(p):
			_draw_panel(p, vs)
	if not (main != null and is_instance_valid(main) and bool(main.get("brawl"))):
		_draw_deaths(vs)   # (ARENA: no skull counter in PILLOW BRAWL)
	_draw_pops()
	if boss_visible():
		_draw_boss(vs)
	if not bark.is_empty():
		_draw_bark(vs)
	if go_showing():
		_draw_go(vs)
	for fl in flashes:
		var k := float(fl["t"])
		var sc := 1.0 + maxf(0.0, 0.4 - k) * 2.0
		var a := clampf((1.3 - k) * 3.0, 0.0, 1.0)
		root.draw_set_transform(Vector2(vs.x * 0.5, vs.y * 0.4) * (1.0 - sc), 0.0, Vector2(sc, sc))
		UI.draw_text(root, UI.font_title(), Vector2(0, vs.y * 0.4), str(fl["text"]), 96, Color(fl["color"], a), 16, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func panel_rect(slot: int, vs: Vector2) -> Rect2:
	var m := 14.0
	if _crowded():   # 3-4 players: P1 P2 P3 P4 left to right
		var gap := maxf((vs.x - 2.0 * m - 4.0 * PANEL.x) / 3.0, 0.0)
		return Rect2(m + slot * (PANEL.x + gap), m, PANEL.x, PANEL.y)
	match slot:
		0:
			return Rect2(m, m, PANEL.x, PANEL.y)
		1:
			return Rect2(vs.x - m - PANEL.x, m, PANEL.x, PANEL.y)
		2:
			return Rect2(m * 2.0 + PANEL.x, m, PANEL.x, PANEL.y)
		_:
			return Rect2(vs.x - m * 2.0 - PANEL.x * 2.0, m, PANEL.x, PANEL.y)


func _draw_panel(p: Node, vs: Vector2) -> void:
	var slot := int(p.get("slot"))
	var col: Color = SAVE.SLOT_COLORS[slot % 4]
	var r := panel_rect(slot, vs)
	var alive := bool(p.get("alive"))
	var arcade: bool = str(main.get("difficulty")) == "arcade"
	var lives := int(p.get("lives"))
	var out: bool = p.get("out") == true if p.get("out") != null else (arcade and not alive and lives <= 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.12, 0.82)
	sb.border_color = col if not out else Color(col, 0.4)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(20)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 5
	root.draw_style_box(sb, r)
	# face icon: the hero's colours, a slot-colour ring, two big eyes
	var hid := str(p.get("hero_id"))
	if not _roster.has(hid) and not _roster.is_empty():
		hid = _first_hero   # bs_heroes.build falls back to the roster's first hero too
	var h: Dictionary = _roster.get(hid, {})
	var fc := r.position + Vector2(52, 59)
	var mc: Color = h.get("main", col)
	var ac: Color = h.get("accent", col.darkened(0.4))
	var ico := _icon(hid, col)
	if ico != null:
		root.draw_texture_rect(ico, Rect2(fc - Vector2(42, 42), Vector2(84, 84)), false)
	else:
		root.draw_circle(fc, 41, UI.INK)
		root.draw_circle(fc, 37, col)
		root.draw_circle(fc, 31, mc)
		root.draw_circle(fc + Vector2(0, 20), 18, ac)
	var blink := fmod(_t + slot * 0.7, 3.4) < 0.12
	for sx in ([] if ico != null else [-11.0, 11.0]):
		if blink:
			root.draw_line(fc + Vector2(sx - 6, -6), fc + Vector2(sx + 6, -6), UI.INK, 3.0)
		else:
			root.draw_circle(fc + Vector2(sx, -6), 8, Color.WHITE)
			root.draw_circle(fc + Vector2(sx + 2, -5), 4, UI.INK)
	UI.draw_text(root, UI.font_title(), fc + Vector2(-40, 44), "P%d" % (slot + 1), 22, col, 6)
	# name + score
	var nm := str(h.get("name", hid)).to_upper()
	var tx := r.position.x + 104
	var nfs := 20
	while nfs > 13 and UI.font().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > r.end.x - 82 - tx - 8:
		nfs -= 1
	UI.draw_text(root, UI.font(), Vector2(tx, r.position.y + 30), nm, nfs, Color(1, 1, 1, 0.85), 5)
	var bs := 40 + int(float(bump[slot % 4]) * 40.0)
	UI.draw_text(root, UI.font_title(), Vector2(tx, r.position.y + 70), "%d" % int(p.get("score")), bs, Color("ffd23f").lerp(Color.WHITE, float(bump[slot % 4]) * 3.0), 10)
	if out:
		UI.draw_text(root, UI.font_title(), Vector2(tx, r.position.y + 106), "OUT!", 30, Color("ff5a5a"), 8)
		return
	# hearts (easy) or lives (arcade)
	var y := r.position.y + 96
	if arcade:
		for i in mini(lives, 5):
			_head(Vector2(tx + 12 + i * 28, y), col)
		if lives > 5:
			UI.draw_text(root, UI.font_title(), Vector2(tx + 150, y + 10), "x%d" % lives, 24, Color.WHITE, 6)
	else:
		var hp := int(ceil(float(p.get("hp"))))
		var mx := maxi(int(p.get("max_hp")), 1)
		for i in mini(mx, 6):
			_heart(Vector2(tx + 12 + i * 28, y), 11.0, i < hp)
	if not alive:
		UI.draw_text(root, UI.font(), Vector2(tx + 175, y + 8), "BRB!", 20, Color(1, 1, 1, 0.7 + 0.3 * sin(_t * 8.0)), 5)
	# weapon letter + ammo, bombs (right column)
	var rx := r.end.x - 78
	var wid := str(p.get("weapon"))
	var letter := ""
	var wc := Color(1, 1, 1, 0.8)
	if _weapons != null:
		var w: Dictionary = _weapons.get_w(wid)
		letter = str(w.get("letter", ""))
		wc = w.get("color", wc)
	elif WEAPON_FALLBACK.has(wid):
		letter = WEAPON_FALLBACK[wid][0]
		wc = WEAPON_FALLBACK[wid][1]
	var wr := Rect2(rx, r.position.y + 12, 64, 52)
	UI.draw_rr(root, wr.grow(3), UI.INK, 12)
	UI.draw_rr(root, wr, wc if letter != "" else Color(0.35, 0.35, 0.45), 10)
	UI.draw_text(root, UI.font_title(), Vector2(wr.position.x, wr.position.y + 42), letter if letter != "" else "PEA", 40 if letter != "" else 22, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, wr.size.x)
	var ammo := int(p.get("ammo"))
	var at := "∞" if (letter == "" or ammo < 0) else str(ammo)
	UI.draw_text(root, UI.font_title(), Vector2(rx - 70, r.position.y + 50), at, 28, Color.WHITE, 7, HORIZONTAL_ALIGNMENT_RIGHT, 64)
	# goo bombs
	var bc := Vector2(rx + 14, r.position.y + 92)
	root.draw_circle(bc, 13, UI.INK)
	root.draw_circle(bc, 10, Color("7dff4f"))
	root.draw_circle(bc + Vector2(-3, -3), 3.5, Color(1, 1, 1, 0.7))
	root.draw_line(bc + Vector2(4, -9), bc + Vector2(9, -16), Color("ffd23f"), 3.0)
	UI.draw_text(root, UI.font_title(), Vector2(bc.x + 16, bc.y + 10), "x%d" % int(p.get("bombs")), 26, Color.WHITE, 7)
	# a laptop-keyboard player: their keys under the panel (pads need no reminder)
	var kh := key_hint(p)
	var v = p.get("in_vehicle")
	if kh != "":
		var ky := r.end.y + (36.0 if v != null and is_instance_valid(v) else 6.0)
		var kr := Rect2(r.position.x + 6, ky, r.size.x - 12, 24)
		UI.draw_rr(root, kr, Color(0.05, 0.04, 0.12, 0.7), 8)
		UI.draw_text(root, UI.font(), Vector2(kr.position.x, kr.position.y + 18), kh, 15, Color(1, 1, 1, 0.85), 4, HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
	# vehicle bar under the panel
	if v != null and is_instance_valid(v):
		var vmx := maxf(float(v.get("max_hp")) if v.get("max_hp") != null else 1.0, 1.0)
		var vf := clampf(float(v.get("hp")) / vmx if v.get("hp") != null else 1.0, 0.0, 1.0)
		var br := Rect2(r.position.x + 10, r.end.y + 6, r.size.x - 20, 22)
		UI.draw_rr(root, br.grow(3), UI.INK, 10)
		UI.draw_rr(root, br, Color(0.2, 0.2, 0.25), 8)
		var fcol := Color("5ed46a") if vf > 0.5 else (Color("ffd23f") if vf > 0.25 else Color("ff5a5a"))
		if vf <= 0.25 and fmod(_t, 0.4) < 0.2:
			fcol = Color.WHITE
		if vf > 0.0:
			UI.draw_rr(root, Rect2(br.position, Vector2(br.size.x * vf, br.size.y)), fcol, 8)
		var vn := str(v.get("veh_name")) if v.get("veh_name") != null else "RIDE"
		UI.draw_text(root, UI.font_title(), Vector2(br.position.x + 10, br.position.y + 19), vn.to_upper(), 18, Color.WHITE, 5)


## Key glyphs for a keyboard player (device -1), "" for pads.
func key_hint(p: Node) -> String:
	if p == null or p.get("device") == null or int(p.get("device")) != -1:
		return ""
	return "J fire  K jump  L goo  I ride  Shift aim  P pause"


func _heart(c: Vector2, s: float, full: bool) -> void:
	var col := Color("ff4f6a") if full else Color(0.25, 0.22, 0.3)
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		# classic heart curve
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(c + Vector2(x, y) * (s / 16.0))
	var big := PackedVector2Array()
	for q in pts:
		big.append(c + (q - c) * 1.25)
	root.draw_colored_polygon(big, UI.INK)
	root.draw_colored_polygon(pts, col)
	if full:
		root.draw_circle(c + Vector2(-s * 0.4, -s * 0.35), s * 0.22, Color(1, 1, 1, 0.6))


func _head(c: Vector2, col: Color) -> void:
	root.draw_circle(c, 12, UI.INK)
	root.draw_circle(c, 9.5, col)
	root.draw_circle(c + Vector2(-3, -2), 2.5, UI.INK)
	root.draw_circle(c + Vector2(3, -2), 2.5, UI.INK)


func _draw_pops() -> void:
	for p in pops:
		var k := float(p["t"])
		var pos: Vector2 = p["pos"] + Vector2(0, -70.0 * k)
		var sc := 1.0 + maxf(0.0, 0.15 - k) * 4.0
		var a := clampf((1.0 - k) * 3.0, 0.0, 1.0)
		root.draw_set_transform(pos * (1.0 - sc), 0.0, Vector2(sc, sc))
		UI.draw_text(root, UI.font_title(), pos + Vector2(-80, 0), str(p["text"]), 34, Color(p["color"], a), 8, HORIZONTAL_ALIGNMENT_CENTER, 160)
		root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_boss(vs: Vector2) -> void:
	var w := minf(980.0, vs.x - 200.0)
	var slide := clampf(boss_t * 3.0, 0.0, 1.0)
	var r := Rect2(vs.x * 0.5 - w * 0.5, vs.y - 64 + (1.0 - slide) * 120.0, w, 34)
	UI.draw_backing(root, Rect2(r.position - Vector2(16, 52), r.size + Vector2(32, 64)))
	UI.draw_text(root, UI.font_title(), Vector2(r.position.x, r.position.y - 12), boss_name.to_upper(), 34, Color("ff5a5a"), 8, HORIZONTAL_ALIGNMENT_CENTER, w)
	UI.draw_rr(root, r, Color(0.18, 0.08, 0.12), 14)
	if boss_lag > boss_frac:
		UI.draw_rr(root, Rect2(r.position, Vector2(w * boss_lag, r.size.y)), Color(1, 1, 1, 0.85), 14)
	UI.draw_rr(root, Rect2(r.position, Vector2(maxf(w * boss_frac, 14.0), r.size.y)), Color("ff4fb0") if boss_frac > 0.3 else Color("ff5a5a"), 14)
	UI.draw_rr(root, Rect2(r.position + Vector2(10, 5), Vector2(maxf(w * boss_frac - 20.0, 0.0), 7)), Color(1, 1, 1, 0.35), 4)


func _draw_bark(vs: Vector2) -> void:
	var text := str(bark["text"])
	var who := str(bark.get("who", ""))
	var k := float(bark["t"])
	var shown := text.substr(0, int(k * 42.0))
	var r := bark_rect(vs)
	var slide := clampf(k * 6.0, 0.0, 1.0)
	r.position.y -= (1.0 - slide) * (r.end.y + 10.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.17, 0.72)
	sb.border_color = Color(UI.INK, 0.85)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	root.draw_style_box(sb, r)
	# portrait: the hero's icon, or a radio blob face tinted by speaker
	var h: Dictionary = _roster.get(who, {})
	var pc: Color = h.get("main", Color.from_hsv(fmod(float(abs(who.hash() % 1000)) / 1000.0, 1.0), 0.55, 0.95))
	var c := r.position + Vector2(44, r.size.y * 0.5)
	UI.draw_rr(root, Rect2(c - Vector2(34, 34), Vector2(68, 68)), UI.INK, 14)
	UI.draw_rr(root, Rect2(c - Vector2(31, 31), Vector2(62, 62)), Color(0.15, 0.3, 0.25), 12)
	var talk := absf(sin(k * 22.0)) * 6.0 if shown.length() < text.length() else 1.0
	var ico := _icon(who, pc) if not h.is_empty() else null
	if ico != null:
		root.draw_texture_rect(ico, Rect2(c - Vector2(28, 28 + talk * 0.5), Vector2(56, 56)), false)
	else:
		root.draw_set_transform(c * (1.0 - 0.75), 0.0, Vector2(0.75, 0.75))
		_blob_face(c, pc, talk)
		root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 3:   # scanlines
		var yy := -24.0 + i * 20.0 + fmod(k * 30.0, 20.0)
		root.draw_line(c + Vector2(-31, yy), c + Vector2(31, yy), Color(1, 1, 1, 0.06), 2.0)
	var label := str(h.get("name", who)).to_upper() if who != "" else "RADIO"
	var tx := r.position.x + 90
	UI.draw_text(root, UI.font_title(), Vector2(tx, r.position.y + 26), label, 19, Color("9bff3a"), 5)
	_wrap(shown, Vector2(tx, r.position.y + 52), r.size.x - 104, 21, 2)


## True when P3 or P4 is in the run (the panel row fills the top).
func _crowded() -> bool:
	for p in _players():
		if p != null and is_instance_valid(p) and int(p.get("slot")) >= 2:
			return true
	return false


func deaths() -> int:
	if main != null and is_instance_valid(main) and main.get("total_deaths") != null:
		return int(main.get("total_deaths"))
	var fl := get_tree().get_first_node_in_group("bs_flow") if is_inside_tree() else null
	if fl != null and fl.has_method("total_deaths"):
		return int(fl.total_deaths())
	return 0


## The small death counter: top centre (under the panel row when P3/P4 are in).
func deaths_rect(vs: Vector2) -> Rect2:
	var y := 14.0 + PANEL.y + 8.0 if _crowded() else 14.0
	return Rect2(vs.x * 0.5 - 60.0, y, 120.0, 34.0)


func _draw_deaths(vs: Vector2) -> void:
	var r := deaths_rect(vs)
	UI.draw_rr(root, r, Color(0.05, 0.06, 0.17, 0.6), 17)
	CARDS.draw_skull(root, r.position + Vector2(30, 15), 11.0)
	UI.draw_text(root, UI.font_title(), r.position + Vector2(52, 28), str(deaths()), 26, Color(1, 1, 1, 0.9), 6)


## Radio barks sit at the top centre, clear of the playfield: between the P1 and P2 panels
## when only they're up, under the panel row when P3/P4 crowd the top.
func bark_rect(vs: Vector2) -> Rect2:
	var w := 560.0
	var hgt := 92.0
	var crowded := _crowded()
	var gap := vs.x - 2.0 * (14.0 + PANEL.x) - 24.0
	if gap < w:
		crowded = true
	var y := 14.0 + PANEL.y + 50.0 if crowded else 56.0   # just under the death counter
	return Rect2(vs.x * 0.5 - w * 0.5, y, w, hgt)


## A cached hero portrait from bs_heroes.icon (null if HEROES' script is missing).
func _icon(hid: String, col: Color) -> Texture2D:
	if _heroes == null or hid == "" or not _roster.has(hid):
		return null
	return _heroes.icon(hid, col, 96)


func _blob_face(c: Vector2, pc: Color, talk: float) -> void:
	root.draw_circle(c + Vector2(0, 6), 32, pc)
	root.draw_circle(c + Vector2(-11, -2), 7, Color.WHITE)
	root.draw_circle(c + Vector2(11, -2), 7, Color.WHITE)
	root.draw_circle(c + Vector2(-10, -1), 3.5, UI.INK)
	root.draw_circle(c + Vector2(12, -1), 3.5, UI.INK)
	root.draw_rect(Rect2(c + Vector2(-9, 16 - talk * 0.5), Vector2(18, 3 + talk)), UI.INK)


func _wrap(text: String, at: Vector2, width: float, fs: int, max_lines: int = 99) -> void:
	var f := UI.font()
	var lines: Array = []
	var line := ""
	for w in text.split(" "):
		var tryl := (line + " " + w).strip_edges()
		if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
			lines.append(line)
			line = w
		else:
			line = tryl
	if line != "":
		lines.append(line)
	if lines.size() > max_lines:
		lines = lines.slice(0, max_lines)
		lines[max_lines - 1] = str(lines[max_lines - 1]) + "..."
	for i in lines.size():
		UI.draw_text(root, f, Vector2(at.x, at.y + i * (fs + 5)), str(lines[i]), fs, Color.WHITE, 5)


func _draw_go(vs: Vector2) -> void:
	if fmod(_t, 0.7) > 0.45:
		return
	var nudge := sin(_t * 9.0) * 10.0
	var c := Vector2(vs.x - 190 + nudge, vs.y * 0.42)
	UI.draw_text(root, UI.font_title(), c + Vector2(-60, 0), "GO", 80, Color("ffd23f"), 16)
	var pts := PackedVector2Array([c + Vector2(66, -58), c + Vector2(130, -28), c + Vector2(66, 2)])
	var big := PackedVector2Array([c + Vector2(58, -70), c + Vector2(144, -28), c + Vector2(58, 14)])
	root.draw_colored_polygon(big, UI.INK)
	root.draw_colored_polygon(pts, Color("ffd23f"))
