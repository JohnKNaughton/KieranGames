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
##   go_way(x) -> Vector2            the way on (UP on y_up/auto_y climbs, mission `go_dirs`, else RIGHT)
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
var bark_a := 1.0            # bark box opacity: fades to BARK_FADE while anything is under it
const BARK_FADE := 0.25
var flashes: Array = []      # {text, color, t}
var go_t := 0.0              # how long the camera has stood still while it could scroll
var go_force := 0.0          # go_arrow() timer
var bump := [0.0, 0.0, 0.0, 0.0]
var _cam_x := -1.0e9
var _cam_y := 0.0
var go_dir := Vector2.RIGHT  # CORE: the way the GO arrow points (RIGHT / UP / DOWN; see go_way)
var _t := 0.0
var _roster := {}
var _weapons = null
var _funw = null   # FUNWEAPONS: bs_funweapons.gd script (static badge())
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
	if ResourceLoader.exists("res://scripts/bs_funweapons.gd"):
		_funw = load("res://scripts/bs_funweapons.gd")   # FUNWEAPONS: badge(id) for the weapon box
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
	_cam_y = 0.0
	go_dir = Vector2.RIGHT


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
	if flashes.size() >= 3:
		flashes.remove_at(1)   # a long queue: drop the older waiting ones, keep the showing one
	flashes.append({"text": text, "color": color, "t": 0.0})


## [lines, font size] so a centre flash fits width w: 96 px if it fits, shrinking to 64,
## else split near the middle (at " + " or a space) onto two lines (shrinking again if needed).
static func flash_fit(text: String, w: float) -> Array:
	var f := UI.font_title()
	for fs in [96, 84, 72, 64]:
		if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
			return [[text], fs]
	var cut := -1
	var best := 1.0e9
	var sep := "+" if text.contains(" + ") else " "   # prefer breaking between mutators
	for i in text.length():
		if text[i] == sep and absf(i - text.length() * 0.5) < best:
			best = absf(i - text.length() * 0.5)
			cut = i
	var parts: Array = [text]
	if cut > 0:
		parts = [text.substr(0, cut).strip_edges(), text.substr(cut).strip_edges()]
	for fs in [84, 72, 64, 56, 48, 40]:
		var ok := true
		for ln in parts:
			if f.get_string_size(str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
				ok = false
		if ok:
			return [parts, fs]
	return [parts, 36]


## True while a full-screen card (MISSION START, COMPLETE, ...) or a snack draft / dare vote is up:
## the big centre words wait their turn.
func flash_held() -> bool:
	var fl := get_tree().get_first_node_in_group("bs_flow") if is_inside_tree() else null
	if fl == null:
		return false
	var cd = fl.get("cards")
	if cd != null and is_instance_valid(cd) and (cd as CanvasItem).visible and str(cd.get("kind")) != "":
		return true
	return str(fl.get("state")) == "draft"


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
	# merge: score pops close together on screen within 0.3 s add up into one "+sum"
	for o in pops:
		if float(o["t"]) < 0.3 and (o["pos"] as Vector2).distance_to(sp) < 90.0:
			o["pts"] = int(o.get("pts", 0)) + pts
			o["text"] = "+%d" % int(o["pts"])
			o["t"] = minf(float(o["t"]), 0.1)
			return
	# QA3 (LEVELS-C): a new pop steps sideways off world popups (BONK!, barks) and P-tags
	var fxn = main.get("fx") if main != null else null
	if fxn != null and fxn.has_method("screen_boxes"):
		var boxes: Array = fxn.screen_boxes(get_viewport().get_camera_3d())
		var sp0 := sp
		for k in 7:
			var c := sp0 + Vector2(90.0 * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0), 0.0)
			var me := Rect2(c - Vector2(45, 20), Vector2(90, 40))
			var hit := false
			for bx in boxes:
				if me.intersects(bx as Rect2):
					hit = true
					break
			if not hit:
				sp = c
				break
	if pops.size() >= 40:
		pops.pop_front()
	pops.append({"pos": sp, "text": "+%d" % pts, "pts": pts, "color": color, "t": 0.0})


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
		# big words queue one at a time and wait while a card / draft / dare is up (QA: "DARE FAILED"
		# used to print under "MISSION 1 START!")
		if not flashes.is_empty() and not flash_held():
			flashes[0]["t"] = float(flashes[0]["t"]) + delta
		flashes = flashes.filter(func(fl: Dictionary) -> bool: return float(fl["t"]) < 1.3)
		boss_t += delta
		boss_lag = move_toward(boss_lag, boss_frac, delta * 0.35) if boss_lag > boss_frac else boss_frac
		_tick_bark(delta)
		bark_a = move_toward(bark_a, BARK_FADE if bark_blocked() else 1.0, delta * 4.0)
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
	var y := float(cam.get("cy")) if cam.get("cy") != null else (cam as Node3D).global_position.y
	# CORE (QA4 X2): which way is "on"? Up on climbs (y_up / auto_y camera), or what the
	# mission says for this stretch (`go_dirs`, e.g. M2's Drop goes down), else right.
	var d := go_way(x)
	if d != go_dir:
		go_dir = d
		go_t = 0.0
		_cam_x = x
		_cam_y = y
	var moved := x > _cam_x + 0.05
	if go_dir == Vector2.UP:
		moved = y > _cam_y + 0.05
	elif go_dir == Vector2.DOWN:
		moved = moved or y < _cam_y - 0.05
	if moved:
		go_t = 0.0
	else:
		go_t += delta
	_cam_x = maxf(_cam_x, x)
	_cam_y = maxf(_cam_y, y) if go_dir == Vector2.UP else (minf(_cam_y, y) if go_dir == Vector2.DOWN else y)


## CORE: the way on at camera x: Vector2.UP on climbs (camera "y_up" / "auto_y"), the
## mission's `go_dirs` ([[x0, x1, "up" | "down" | "right"], ...]) where it has one, else RIGHT.
func go_way(x: float) -> Vector2:
	var cam = main.get("cam") if main != null else null
	if cam != null and str(cam.get("mode")) in ["y_up", "auto_y"]:
		return Vector2.UP
	var ms = main.get("mission") if main != null else null
	var gd = ms.get("go_dirs") if ms != null and is_instance_valid(ms) else null
	if gd is Array:
		for e in gd:
			if e is Array and (e as Array).size() >= 3 and x >= float(e[0]) and x <= float(e[1]):
				match str(e[2]):
					"up":
						return Vector2.UP
					"down":
						return Vector2.DOWN
	return Vector2.RIGHT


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
		_draw_style_rank(vs)
	_draw_pops()
	if boss_visible():
		_draw_boss(vs)
	if not bark.is_empty():
		_draw_bark(vs)
	if go_showing():
		_draw_go(vs)
	for fl in (flashes.slice(0, 1) if not flash_held() else []):
		var k := float(fl["t"])
		var sc := 1.0 + maxf(0.0, 0.4 - k) * 2.0
		var a := clampf((1.3 - k) * 3.0, 0.0, 1.0)
		root.draw_set_transform(Vector2(vs.x * 0.5, vs.y * 0.4) * (1.0 - sc), 0.0, Vector2(sc, sc))
		# long flashes (stacked mutators) shrink, then break onto two lines: never off screen
		var fit := flash_fit(str(fl["text"]), vs.x - 80.0)
		var lines: Array = fit[0]
		var fs: int = fit[1]
		var y0 := vs.y * 0.4 - (lines.size() - 1) * fs * 0.55
		for li in lines.size():
			UI.draw_text(root, UI.font_title(), Vector2(0, y0 + li * fs * 1.1), str(lines[li]), fs, Color(fl["color"], a), 16 if fs >= 72 else 12, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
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
	var htag = p.get("tag")
	var ptag := "BOT %d" % (slot + 1) if htag is Label3D and str((htag as Label3D).text).contains("BOT") else "P%d" % (slot + 1)   # PILLOW BRAWL's BOT fills match their head tag
	UI.draw_text(root, UI.font_title(), fc + Vector2(-40, 44), ptag, 22 if ptag.length() < 4 else 17, col, 6)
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
	if not alive:
		# BRB! takes the hearts row while down (it used to sit on the bomb count)
		UI.draw_text(root, UI.font(), Vector2(tx + 4, y + 8), "BRB!", 22, Color(1, 1, 1, 0.7 + 0.3 * sin(_t * 8.0)), 5)
	elif arcade:
		for i in mini(lives, 5):
			_head(Vector2(tx + 12 + i * 28, y), col)
		if lives > 5:
			UI.draw_text(root, UI.font_title(), Vector2(tx + 150, y + 10), "x%d" % lives, 24, Color.WHITE, 6)
	else:
		var hp := int(ceil(float(p.get("hp"))))
		var mx := maxi(int(p.get("max_hp")), 1)
		for i in mini(mx, 6):
			var hs := 11.0
			if hp == 1 and i == 0:
				hs = 11.0 + sin(_t * 11.0) * 2.2
			_heart(Vector2(tx + 12 + i * 28, y), hs, i < hp)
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
	# FUNWEAPONS: a fun weapon in hand shows its badge and "x<uses>" here (bs_funweapons.gd)
	var fid := str(p.get("fun_id")) if p.get("fun_id") != null else ""
	if fid != "" and _funw != null:
		var fb: Array = _funw.badge(fid)
		letter = str(fb[0])
		wc = fb[1]
	var ammo := int(p.get("ammo"))
	var low_ammo := false
	if fid == "" and letter != "" and ammo > 0 and _weapons != null:
		var mx_a := int(_weapons.get_w(wid).get("ammo", 0))
		low_ammo = mx_a > 0 and ammo <= maxi(3, int(ceil(float(mx_a) * 0.18)))
	var wr := Rect2(rx, r.position.y + 12, 64, 52)
	var oc_t := float(p.get("overcharge_t")) if p.get("overcharge_t") != null else 0.0
	var border_col := UI.INK
	if oc_t > 0.0 and letter != "":
		border_col = Color("fff066") if fmod(_t, 0.28) < 0.14 else Color.WHITE
	elif fid != "" and fmod(_t, 0.5) < 0.25:
		border_col = Color.WHITE
	elif low_ammo and fmod(_t, 0.44) < 0.22:
		border_col = Color("ff9f1c")
	UI.draw_rr(root, wr.grow(3), border_col, 12)
	UI.draw_rr(root, wr, wc if letter != "" else Color(0.35, 0.35, 0.45), 10)
	if oc_t > 0.0 and letter != "":
		var oc_f := clampf(oc_t / 6.0, 0.0, 1.0)
		root.draw_rect(Rect2(wr.position.x + 5.0, wr.position.y + 3.0, (wr.size.x - 10.0) * oc_f, 4.0), Color("fff696"), true)
	UI.draw_text(root, UI.font_title(), Vector2(wr.position.x, wr.position.y + 42), letter if letter != "" else "PEA", (40 if letter.length() <= 1 else 22) if letter != "" else 22, Color.WHITE, 8, HORIZONTAL_ALIGNMENT_CENTER, wr.size.x)
	var at := "∞" if (letter == "" or ammo < 0) else str(ammo)
	if fid != "":
		at = "x%d" % int(p.get("fun_uses"))
	var acol := Color("ffb347") if low_ammo else Color.WHITE
	UI.draw_text(root, UI.font_title(), Vector2(rx - 70, r.position.y + 50), at, 28, acol, 7, HORIZONTAL_ALIGNMENT_RIGHT, 64)
	# rapid kill-streak badge with live shrinking decay bar!
	var st_cnt := int(p.get("streak")) if p.get("streak") != null else 0
	if st_cnt >= 3 and alive and not out:
		var sr := Rect2(r.position.x + 214, r.position.y + 56, 72, 26)
		var scol := Color("ff40d0") if st_cnt >= 15 else (Color("ff5a36") if st_cnt >= 8 else Color("ff9f1c"))
		UI.draw_rr(root, sr, Color(scol, 0.92), 8)
		var st_frac := clampf(float(p.get("streak_t")) / 3.6, 0.0, 1.0) if p.get("streak_t") != null else 0.0
		if st_frac > 0.02:
			root.draw_rect(Rect2(sr.position.x + 5.0, sr.end.y - 4.0, (sr.size.x - 10.0) * st_frac, 3.0), Color("fff6c4"), true)
		UI.draw_text(root, UI.font_title(), Vector2(sr.position.x, sr.position.y + 19), "%dx!" % st_cnt, 19, Color("fff6c4"), 5, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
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


## CORE: a score pop's start spot, clamped so its whole 70 px rise stays in the HUD-safe
## play band: under the panels / ride bars / death pill / bark, over the boss bar, and
## 40 px (+ half the text) off the edges. The same rule as bs_fx.text's world popups.
func pop_spot(p0: Vector2, text: String, vs: Vector2) -> Vector2:
	var top := top_band(vs) + 34.0 + 70.0   # its glyphs (~30 px over the baseline) clear the band at the top of the rise
	var bot := vs.y - (110.0 if boss_t > 0.0 and boss_name != "" else 30.0)
	var hw := 12.0 + 10.0 * float(text.length())
	var o := p0
	o.x = clampf(o.x, 40.0 + hw, vs.x - 40.0 - hw) if vs.x > 80.0 + hw * 2.0 else vs.x * 0.5
	o.y = clampf(o.y, top, bot) if top <= bot else o.y
	return o


func _draw_pops() -> void:
	var vs := root.size
	for p in pops:
		var k := float(p["t"])
		var pos: Vector2 = pop_spot(p["pos"], str(p["text"]), vs) + Vector2(0, -70.0 * k)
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
	if boss_frac <= 0.33 and fmod(_t, 0.45) < 0.22:
		UI.draw_rr(root, r.grow(4), Color(1.0, 0.32, 0.35, 0.85), 16)
	UI.draw_rr(root, r, Color(0.18, 0.08, 0.12), 14)
	if boss_lag > boss_frac:
		UI.draw_rr(root, Rect2(r.position, Vector2(w * boss_lag, r.size.y)), Color(1, 1, 1, 0.85), 14)
	UI.draw_rr(root, Rect2(r.position, Vector2(maxf(w * boss_frac, 14.0), r.size.y)), Color("ff4fb0") if boss_frac > 0.3 else Color("ff5a5a"), 14)
	UI.draw_rr(root, Rect2(r.position + Vector2(10, 5), Vector2(maxf(w * boss_frac - 20.0, 0.0), 7)), Color(1, 1, 1, 0.35), 4)
	# phase threshold ticks at 66% and 33%
	for pf in [0.33, 0.66]:
		var tx_p := r.position.x + w * float(pf)
		root.draw_line(Vector2(tx_p, r.position.y + 2), Vector2(tx_p, r.end.y - 2), Color(0.08, 0.03, 0.08, 0.78), 3.0)
		root.draw_line(Vector2(tx_p + 2, r.position.y + 4), Vector2(tx_p + 2, r.end.y - 4), Color(1.0, 0.9, 0.7, 0.35), 1.5)


func _draw_bark(vs: Vector2) -> void:
	var text := str(bark["text"])
	var who := str(bark.get("who", ""))
	var k := float(bark["t"])
	# fades in at its own spot under the panels , never sliding over them
	var slide := clampf(k * 6.0, 0.0, 1.0)
	var a := bark_a * slide
	var r := bark_rect(vs)
	r.position.y += (1.0 - slide) * 12.0   # rises 12 px into place from below
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.17, 0.72 * a)
	sb.border_color = Color(UI.INK, 0.85 * a)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	root.draw_style_box(sb, r)
	# portrait: the hero's icon, or a radio blob face tinted by speaker
	var h: Dictionary = _roster.get(who, {})
	var pc: Color = h.get("main", Color.from_hsv(fmod(float(abs(who.hash() % 1000)) / 1000.0, 1.0), 0.55, 0.95))
	var c := r.position + Vector2(34, r.size.y * 0.5)
	UI.draw_rr(root, Rect2(c - Vector2(26, 26), Vector2(52, 52)), Color(UI.INK, a), 11)
	UI.draw_rr(root, Rect2(c - Vector2(23, 23), Vector2(46, 46)), Color(0.15, 0.3, 0.25, a), 9)
	var lay: Array = _bark_layout(text, who)
	var fs: int = lay[0]
	var lines: Array = lay[1]
	var shown_n := int(k * 42.0)
	var talk := absf(sin(k * 22.0)) * 4.5 if shown_n < text.length() else 1.0
	var ico := _icon(who, pc) if not h.is_empty() else null
	if ico != null:
		root.draw_texture_rect(ico, Rect2(c - Vector2(21, 21 + talk * 0.5), Vector2(42, 42)), false, Color(1, 1, 1, a))
	else:
		root.draw_set_transform(c * (1.0 - 0.56), 0.0, Vector2(0.56, 0.56))
		_blob_face(c, pc, talk, a)
		root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 3:   # scanlines
		var yy := -18.0 + i * 15.0 + fmod(k * 24.0, 15.0)
		root.draw_line(c + Vector2(-23, yy), c + Vector2(23, yy), Color(1, 1, 1, 0.06 * a), 2.0)
	var label := str(h.get("name", who)).to_upper() if who != "" else "RADIO"
	var tx := r.position.x + 70
	UI.draw_text(root, UI.font_title(), Vector2(tx, r.position.y + 21), label, 16, Color(Color("9bff3a"), a), 4)
	# typed text over the final line breaks (no re-wrapping while it types)
	var left := shown_n
	var y := r.position.y + 25.0 + fs
	for ln in lines:
		if left <= 0:
			break
		var part := str(ln).substr(0, left)
		left -= str(ln).length() + 1
		UI.draw_text(root, UI.font(), Vector2(tx, y), part, fs, Color(1, 1, 1, a), 4)
		y += fs + 3


## The bark's font size and lines, fitted to the box once per bark: the biggest size that
## fits in 2 lines (19 -> 15), else 3 lines at 14; a word too wide is split. Never overflows.
func _bark_layout(text: String, who: String) -> Array:
	if bark.has("_lay") and str(bark.get("_lay_for", "")) == text + "|" + who:
		return bark["_lay"]
	var width := bark_rect(root.size).size.x - 70.0 - 12.0
	var out: Array = []
	for fs in [19, 17, 15]:
		var ls := _break_lines(text, width, fs)
		if ls.size() <= 2:
			out = [fs, ls]
			break
	if out.is_empty():
		var ls3 := _break_lines(text, width, 14)
		if ls3.size() > 3:
			ls3 = ls3.slice(0, 3)
			var last := str(ls3[2])
			var f := UI.font()
			while last.length() > 1 and f.get_string_size(last + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > width:
				last = last.substr(0, last.length() - 1)
			ls3[2] = last + "..."
		out = [14, ls3]
	bark["_lay"] = out
	bark["_lay_for"] = text + "|" + who
	return out


func _break_lines(text: String, width: float, fs: int) -> Array:
	var f := UI.font()
	var lines: Array = []
	var line := ""
	for w0 in text.split(" "):
		var w := str(w0)
		# a single word wider than the box gets split
		while f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and w.length() > 1:
			var n := w.length() - 1
			while n > 1 and f.get_string_size(w.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
				n -= 1
			if line != "":
				lines.append(line)
				line = ""
			lines.append(w.substr(0, n))
			w = w.substr(n)
		var tryl := (line + " " + w).strip_edges()
		if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
			lines.append(line)
			line = w
		else:
			line = tryl
	if line != "":
		lines.append(line)
	return lines


## True while any foe, foe bullet or hero is under the bark box on screen (it fades so
## flyers and their shots stay readable). Maps the camera's z = 0 rect to the HUD.
## ART (QA7 V-9): the bark box in world XY (empty when no bark is up), so world popups keep out of it.
func bark_world() -> Rect2:
	if bark.is_empty() or main == null or not is_instance_valid(main) or not main.has_method("screen_rect"):
		return Rect2()
	var vs := root.size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return Rect2()
	var cm = main.get("cam")
	if cm != null and is_instance_valid(cm) and cm.has_method("aspect"):
		vs.y = vs.x / float(cm.aspect())
	var wr: Rect2 = main.screen_rect()
	if wr.size.x <= 0.0 or wr.size.y <= 0.0:
		return Rect2()
	var br := bark_rect(vs).grow(10.0)
	var x0 := wr.position.x + br.position.x / vs.x * wr.size.x
	var x1 := wr.position.x + br.end.x / vs.x * wr.size.x
	var y1 := wr.end.y - br.position.y / vs.y * wr.size.y
	var y0 := wr.end.y - br.end.y / vs.y * wr.size.y
	return Rect2(x0, y0, x1 - x0, y1 - y0)


func bark_blocked() -> bool:
	if bark.is_empty() or main == null or not is_instance_valid(main) or not main.has_method("screen_rect"):
		return false
	var vs := root.size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return false
	var cm = main.get("cam")
	if cm != null and is_instance_valid(cm) and cm.has_method("aspect"):
		vs.y = vs.x / float(cm.aspect())   # the camera's own aspect (headless roots aren't 16:9)
	var wr: Rect2 = main.screen_rect()
	if wr.size.x <= 0.0 or wr.size.y <= 0.0:
		return false
	var br := bark_rect(vs).grow(10.0)
	# the box in world XY (y flips: screen top = world top)
	var x0 := wr.position.x + br.position.x / vs.x * wr.size.x
	var x1 := wr.position.x + br.end.x / vs.x * wr.size.x
	var y1 := wr.end.y - br.position.y / vs.y * wr.size.y
	var y0 := wr.end.y - br.end.y / vs.y * wr.size.y
	var wbox := Rect2(x0, y0, x1 - x0, y1 - y0)
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if not is_instance_valid(n) or not n.has_method("bs_box"):
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		var tm = n.get("team")
		if (n as Node).is_in_group("bs_vehicle"):
			pass   # a ride (any team; its bs_box is empty unless someone is aboard)
		elif tm == null or int(tm) == -1:
			continue
		elif int(tm) == 0 and n.get("hero_id") == null:
			continue   # heroes' side: only the heroes themselves (and their rides, above)
		if (n.bs_box() as Rect2).intersects(wbox):
			return true
	# P-tags and rider tags (CORE bs_tags): a 0.9 x 1.0 m label each
	var tl: Array = []
	for p in _players():
		if p != null and is_instance_valid(p) and p.get("tag") is Label3D:
			tl.append(p.get("tag"))
	var tg = main.get("tags")
	if tg != null and is_instance_valid(tg):
		for c in (tg as Node).get_children():
			if c is Label3D:
				tl.append(c)
	for l in tl:
		var lb := l as Label3D
		if lb.is_visible_in_tree():
			var lp := lb.global_position
			if Rect2(lp.x - 0.45, lp.y - 0.5, 0.9, 1.0).intersects(wbox):
				return true
	var bl = main.get("bullets")
	if bl != null and bl.get("b") is Array:
		for d in bl.b:
			if int(d["team"]) != 1:
				continue
			var p: Vector3 = d["p"]
			if wbox.grow(float(d["r"])).has_point(Vector2(p.x, p.y)):
				return true
	return false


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


## CORE (tags): the bottom (px) of the HUD's top band: the panel row + ride bars / key hints,
## the death pill and, while a bark shows, the bark box. Tag rows stay below it.
func top_band(vs: Vector2) -> float:
	var y := 14.0 + PANEL.y + _under_panel_h()
	if root == null or not root.visible:
		return 0.0
	y = maxf(y, deaths_rect(vs).end.y)
	if not bark.is_empty():
		y = maxf(y, bark_rect(vs).end.y)
	return y + 6.0


## The small death counter: top centre (under the panel row when P3/P4 are in).
func deaths_rect(vs: Vector2) -> Rect2:
	var y := 14.0 + PANEL.y + 8.0 + _under_panel_h() if _crowded() else 14.0
	return Rect2(vs.x * 0.5 - 60.0, y, 120.0, 34.0)


## How far the ride bars / keyboard hints hang under the panel row (the pill goes below them).
func _under_panel_h() -> float:
	var h := 0.0
	for p in _players():
		if p == null or not is_instance_valid(p):
			continue
		var e := 0.0
		var v = p.get("in_vehicle")
		if v != null and is_instance_valid(v):
			e += 32.0
		if key_hint(p) != "":
			e += 30.0
		h = maxf(h, e)
	return h


func _draw_deaths(vs: Vector2) -> void:
	var r := deaths_rect(vs)
	UI.draw_rr(root, r, Color(0.05, 0.06, 0.17, 0.6), 17)
	CARDS.draw_skull(root, r.position + Vector2(30, 15), 11.0)
	UI.draw_text(root, UI.font_title(), r.position + Vector2(52, 28), str(deaths()), 26, Color(1, 1, 1, 0.9), 6)


func _draw_style_rank(vs: Vector2) -> void:
	if main == null or not is_instance_valid(main) or not main.has_method("style_rank"):
		return
	var st: Dictionary = main.style_rank()
	var tier := int(st.get("tier", 0))
	if tier <= 0:
		return
	var dr := deaths_rect(vs)
	var r := Rect2(dr.end.x + 14.0, dr.position.y, 178.0, 34.0)
	var col: Color = st["col"]
	if tier >= 5:
		col = Color.from_hsv(fmod(_t * 0.9, 1.0), 0.78, 1.0)
	var bump_s := float(main.get("style_bump")) if main.get("style_bump") != null else 0.0
	var sc := 1.0 + bump_s * 0.14
	var piv := r.get_center()
	root.draw_set_transform(piv * (1.0 - sc), 0.0, Vector2(sc, sc))
	UI.draw_rr(root, r.grow(2.0), Color(col, 0.90), 17)
	UI.draw_rr(root, r, Color(0.06, 0.05, 0.16, 0.92), 16)
	# Sleek rounded style decay meter tucked inside the right half of the pill
	var frac := clampf(float(st.get("frac", 0.0)), 0.05, 1.0)
	var bar_r := Rect2(r.position.x + 42.0, r.end.y - 7.0, r.size.x - 54.0, 4.0)
	UI.draw_rr(root, bar_r, Color(1, 1, 1, 0.14), 2)
	UI.draw_rr(root, Rect2(bar_r.position, Vector2(bar_r.size.x * frac, bar_r.size.y)), col, 2)
	# Bold circular arcade rank stamp badge on the left end!
	var code := str(st.get("code", ""))
	var mult := float(st.get("mult", 1.0))
	var lbl := str(st.get("label", ""))
	var bc := Vector2(r.position.x + 18.0, r.get_center().y)
	root.draw_circle(bc, 20.5, UI.INK)
	root.draw_circle(bc, 18.0, col)
	root.draw_circle(bc, 14.5, Color(0.08, 0.06, 0.18, 0.88))
	var cfs := 22 if code.length() <= 1 else 13
	UI.draw_text(root, UI.font_title(), Vector2(bc.x - 20.0, bc.y + float(cfs) * 0.38), code, cfs, col.lightened(0.22), 5, HORIZONTAL_ALIGNMENT_CENTER, 40.0)
	UI.draw_text(root, UI.font_title(), Vector2(r.position.x + 42.0, r.position.y + 21.0), "%s  %.1fx" % [lbl, mult], 14, Color("fff8dc"), 4, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 50.0)
	root.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Radio barks sit at the top centre, clear of the playfield: between the P1 and P2 panels
## when only they're up, under the panel row when P3/P4 crowd the top.
func bark_rect(vs: Vector2) -> Rect2:
	var w := 470.0
	var hgt := 80.0
	var crowded := _crowded()
	var gap := vs.x - 2.0 * (14.0 + PANEL.x) - 24.0
	if gap < w:
		crowded = true
	var y := 14.0 + PANEL.y + 50.0 + (_under_panel_h() if _crowded() else 0.0) if crowded else 56.0   # just under the death counter
	return Rect2(vs.x * 0.5 - w * 0.5, y, w, hgt)


## A cached hero portrait from bs_heroes.icon (null if HEROES' script is missing).
func _icon(hid: String, col: Color) -> Texture2D:
	if _heroes == null or hid == "" or not _roster.has(hid):
		return null
	return _heroes.icon(hid, col, 96)


func _blob_face(c: Vector2, pc: Color, talk: float, a: float = 1.0) -> void:
	root.draw_circle(c + Vector2(0, 6), 32, Color(pc, a))
	root.draw_circle(c + Vector2(-11, -2), 7, Color(1, 1, 1, a))
	root.draw_circle(c + Vector2(11, -2), 7, Color(1, 1, 1, a))
	root.draw_circle(c + Vector2(-10, -1), 3.5, Color(UI.INK, a))
	root.draw_circle(c + Vector2(12, -1), 3.5, Color(UI.INK, a))
	root.draw_rect(Rect2(c + Vector2(-9, 16 - talk * 0.5), Vector2(18, 3 + talk)), Color(UI.INK, a))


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
	if go_dir != Vector2.RIGHT:
		# CORE (QA4 X2): climbs point up (top centre, under the HUD band), drops point down
		var up := go_dir == Vector2.UP
		var cc := Vector2(vs.x * 0.5, top_band(vs) + 110.0 - nudge) if up else Vector2(vs.x * 0.5, vs.y - 190.0 + nudge)
		UI.draw_text(root, UI.font_title(), cc + Vector2(-160, 0), "GO", 80, Color("ffd23f"), 16, HORIZONTAL_ALIGNMENT_RIGHT, 140)
		var s := -1.0 if up else 1.0   # the arrow's tip direction (screen y)
		var a := cc + Vector2(50, -28)
		var tri := PackedVector2Array([a + Vector2(-34, -32 * s), a + Vector2(34, -32 * s), a + Vector2(0, 34 * s)])
		var tri2 := PackedVector2Array([a + Vector2(-46, -40 * s), a + Vector2(46, -40 * s), a + Vector2(0, 48 * s)])
		root.draw_colored_polygon(tri2, UI.INK)
		root.draw_colored_polygon(tri, Color("ffd23f"))
		return
	var c := Vector2(vs.x - 190 + nudge, vs.y * 0.42)
	UI.draw_text(root, UI.font_title(), c + Vector2(-60, 0), "GO", 80, Color("ffd23f"), 16)
	var pts := PackedVector2Array([c + Vector2(66, -58), c + Vector2(130, -28), c + Vector2(66, 2)])
	var big := PackedVector2Array([c + Vector2(58, -70), c + Vector2(144, -28), c + Vector2(58, 14)])
	root.draw_colored_polygon(big, UI.INK)
	root.draw_colored_polygon(pts, Color("ffd23f"))
