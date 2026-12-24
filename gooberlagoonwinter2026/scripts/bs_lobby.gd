extends Control
## BIOSLOP lobby (SHELL). Up to 4 players: any pad's ✕ (keyboard Enter) claims the
## lowest free slot; left/right cycles heroes from bs_roster.gd; ✕ readies up; ○ un-readies,
## then leaves. P1 (slot 0, or the lowest joined slot) picks EASY / ARCADE with up/down.
## When every joined player is ready a short countdown starts the run.
## Two players MAY pick the same hero: models and panels are tinted by slot colour.
## Signals: done(party: Array, difficulty: String), back()
## party entries match the contract: {slot, device, hero, color}.

signal done(party: Array, difficulty: String)
signal back

const UI := preload("res://scripts/ui_kit.gd")
const SAVE := preload("res://scripts/bs_save.gd")
const FALLBACK_ROSTER := [
	{"id": "blip", "name": "Blip", "blurb": "Placeholder hero. Very brave. Mostly."},
	{"id": "gunk", "name": "Gunk", "blurb": "Placeholder hero. Smells faintly of pudding."},
	{"id": "zazz", "name": "Zazz", "blurb": "Placeholder hero. Has never lost a staring contest."},
	{"id": "mop", "name": "Mop", "blurb": "Placeholder hero. Cleans up slop for a living."},
]
const COUNTDOWN := 1.6
const LOST_GRACE := 4.0   # s an unplugged pad keeps its slot (its pad, or any new pad, can reclaim it) before it's dropped

var pads                      # bs_pause.gd Pads (set by the flow)
var flow                      # bs_title.gd (for sounds), may be null
var roster: Array = []
var slots: Array = []         # 4 x {device, hero_i, ready, vp, model, spin} or null
var difficulty := "easy"
var start_t := -1.0           # countdown while everyone is ready
var _t := 0.0
var _heroes = null            # bs_heroes.gd script, or null
var _cards: Array = []        # per-slot SubViewportContainer
var _hats_s = null            # bs_hats.gd (HATS), or null
const PICK_ROWS := ["hat", "skin", "hero"]   # card rows, top to bottom (▲ ▼ moves, ◀ ▶ changes)
## CORE: the HOW TO PLAY card. △ / H (any device: main.menu_devices) opens and closes it, ○ / Esc
## closes it. It never joins, readies or blocks: the lobby keeps working under it and the run
## starts whether it's open or not. Every line is a placeholder (WRITING_NEEDED.md).
## Rows: [what, pad, keyboard].
const HELP_ROWS := [
	["MOVE + AIM", "stick / d-pad", "WASD / arrows"],
	["AIM IN PLACE", "hold L1", "hold Shift"],
	["FIRE", "□  (or R1 / R2)", "J"],
	["JUMP", "✕", "K / Space"],
	["DOUBLE JUMP", "✕ in the air", "K in the air"],
	["BACKFLIP", "hold back + ✕ in the air", "hold back + K in the air"],
	["TRIPLE JUMP", "✕ again right at the top", "K again right at the top"],
	["GOO GRENADE", "○", "L"],
	["HOP IN / OUT OF RIDES", "△", "I"],
	["FUN WEAPONS", "grab a crate, □ to use", "grab a crate, J to use"],
	["TOSS A FUN WEAPON", "double-tap △", "double-tap I"],
]
var help_open := false


static func load_roster() -> Array:
	var out: Array = FALLBACK_ROSTER
	if ResourceLoader.exists("res://scripts/bs_roster.gd"):
		var s = load("res://scripts/bs_roster.gd")
		if s != null:
			var r = s.get("ROSTER")
			if r is Array and not (r as Array).is_empty():
				out = r
	# META's secret heroes (bought in THE SLOP LAB), after the regular cast
	var mh_path := "res://scripts/bs_meta_heroes.gd"
	var meta_path := "res://scripts/bs_meta.gd"
	if ResourceLoader.exists(mh_path) and ResourceLoader.exists(meta_path):
		var mh = load(mh_path)
		var meta = load(meta_path)
		var extra = mh.get("ROSTER") if mh != null else null
		if extra is Array and meta != null:
			var all: Array = out.duplicate()
			for e in extra:
				if e is Dictionary and bool(meta.hero_visible(str(e.get("id", "")))):
					all.append(e)
			out = all
	return out


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	roster = load_roster()
	if ResourceLoader.exists("res://scripts/bs_heroes.gd"):
		_heroes = load("res://scripts/bs_heroes.gd")
	if ResourceLoader.exists("res://scripts/bs_hats.gd"):
		_hats_s = load("res://scripts/bs_hats.gd")
	slots = [null, null, null, null]
	for i in 4:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.visible = false
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = Vector2i(300, 330)
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		vp.msaa_3d = Viewport.MSAA_2X
		box.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 30.0
		var cp := Vector3(0, 1.25, 5.6)   # HATS: a little more headroom so tall hats fit
		cam.transform = Transform3D(Basis.looking_at(Vector3(0, 1.05, 0) - cp), cp)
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
		_cards.append(box)


func open() -> void:
	roster = load_roster()   # secret heroes may have been bought since
	visible = true
	start_t = -1.0
	_t = 0.0
	for i in 4:
		_drop(i)
	difficulty = SAVE.last_diff()
	help_open = false
	if not resized.is_connected(_layout):
		resized.connect(_layout)
	_layout()
	queue_redraw()


func close() -> void:
	visible = false
	help_open = false
	for i in 4:
		_drop(i)


func joined() -> Array:
	var out: Array = []
	for i in 4:
		if slots[i] != null:
			out.append(i)
	return out


## P1 duties (difficulty, ...): the first joined slot whose pad is still here.
func lead_slot() -> int:
	var j := joined()
	for i in j:
		if not _is_lost(int(i)):
			return int(i)
	return -1 if j.is_empty() else int(j[0])


## The slot's pad is unplugged right now.
func _is_lost(i: int) -> bool:
	return slots[i] != null and pads != null and not pads.connected(int(slots[i]["device"]))


## Unplugged pads: a grace period, then the slot is dropped, so nobody can block the lobby
## (start or back) with a dead pad.
func _check_lost(delta: float) -> void:
	var dropped := false
	for i in 4:
		if slots[i] == null:
			continue
		if _is_lost(i):
			slots[i]["lost"] = float(slots[i].get("lost", 0.0)) + delta
			if float(slots[i]["lost"]) > LOST_GRACE:
				_drop(i)
				dropped = true
		else:
			slots[i]["lost"] = 0.0
	if dropped:
		_layout()
		start_t = COUNTDOWN if _all_ready() else -1.0


func party() -> Array:
	var out: Array = []
	for i in 4:
		if slots[i] != null:
			out.append({"slot": i, "device": int(slots[i]["device"]), "hero": hero_id(i), "color": SAVE.SLOT_COLORS[i]})
	return out


func hero_id(i: int) -> String:
	if slots[i] == null:
		return ""
	return str(roster[int(slots[i]["hero_i"]) % roster.size()].get("id", "hero"))


func hero_entry(i: int) -> Dictionary:
	return roster[int(slots[i]["hero_i"]) % roster.size()]


func slot_of_device(d: int) -> int:
	for i in 4:
		if slots[i] != null and int(slots[i]["device"]) == d:
			return i
	return -1


## Claim the lowest free slot for device d. Returns the slot or -1.
func join(d: int) -> int:
	if slot_of_device(d) != -1:
		return slot_of_device(d)
	start_t = -1.0   # a new player mid-countdown: let them pick and ready first
	# a pad that came back under a new id (or any pad) reclaims an unplugged slot first
	for i in 4:
		if slots[i] != null and _is_lost(i):
			slots[i]["device"] = d
			slots[i]["lost"] = 0.0
			slots[i]["ready"] = false
			_say("ui_ok")
			return i
	for i in 4:
		if slots[i] == null:
			var hi := 0
			var last := SAVE.last_hero(i)
			for k in roster.size():
				if str(roster[k].get("id", "")) == last:
					hi = k
			slots[i] = {"device": d, "hero_i": hi, "ready": false, "model": null, "spin": 0.0, "row": "hero"}
			_build_model(i)
			_layout()
			_say("ui_ok")
			return i
	return -1


func _drop(i: int) -> void:
	if slots[i] != null and slots[i]["model"] != null and is_instance_valid(slots[i]["model"]):
		slots[i]["model"].queue_free()
	slots[i] = null
	if i < _cards.size():
		_cards[i].visible = false


func _build_model(i: int) -> void:
	var s: Dictionary = slots[i]
	if s["model"] != null and is_instance_valid(s["model"]):
		s["model"].queue_free()
	var vp: SubViewport = _cards[i].get_child(0)
	var m: Node3D = null
	if _heroes != null and _heroes.has_method("build"):
		var got = _heroes.build(hero_id(i), SAVE.SLOT_COLORS[i])
		if got is Node3D:
			m = got
	if m == null:
		m = _placeholder_model(SAVE.SLOT_COLORS[i])
	vp.add_child(m)
	s["model"] = m
	_cards[i].visible = visible


func _placeholder_model(col: Color) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.4
	cap.height = 1.5
	body.mesh = cap
	body.position.y = 0.75
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	body.material_override = mat
	root.add_child(body)
	for sx in [-0.15, 0.15]:
		var eye := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.09
		sp.height = 0.18
		eye.mesh = sp
		eye.position = Vector3(sx, 1.2, 0.36)
		var em := StandardMaterial3D.new()
		em.albedo_color = Color.WHITE
		eye.material_override = em
		root.add_child(eye)
	return root


func _layout() -> void:
	var vs := size
	if vs.x < 10:
		vs = get_viewport_rect().size
	var w := minf(360.0, (vs.x - 100.0) / 4.0)
	var gap := (vs.x - w * 4.0) / 5.0
	for i in 4:
		var x := gap + i * (w + gap)
		_cards[i].position = Vector2(x + (w - 300.0) * 0.5, 190)
		_cards[i].size = Vector2(300, 330)


func card_rect(i: int) -> Rect2:
	var vs := size
	var w := minf(360.0, (vs.x - 100.0) / 4.0)
	var gap := (vs.x - w * 4.0) / 5.0
	return Rect2(gap + i * (w + gap), 140, w, 560)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for i in 4:
		if slots[i] != null:
			var s: Dictionary = slots[i]
			s["spin"] = float(s["spin"]) + delta * (2.4 if s["ready"] else 0.9)
			var m = s["model"]
			if m != null and is_instance_valid(m):
				m.rotation.y = float(s["spin"])
				if m.has_method("pose"):
					m.pose("win" if s["ready"] else "idle", _t, Vector2.RIGHT)
	if pads != null:
		_check_lost(delta)
		_input_tick()
	if start_t >= 0.0:
		start_t -= delta
		if start_t < 0.0:
			_finish()
	queue_redraw()


## Nobody joined, or every joined pad is unplugged: any device may back out.
func _all_lost() -> bool:
	for i in joined():
		if not _is_lost(int(i)):
			return false
	return true


func _all_ready() -> bool:
	var j := joined()
	if j.is_empty():
		return false
	for i in j:
		if not slots[i]["ready"]:
			return false
	return true


## CORE: who may open / close HOW TO PLAY: every present device (main.menu_devices).
func _help_devices() -> Array:
	var devs: Array = pads.all_devices()
	var m = flow.get("main") if flow != null and is_instance_valid(flow) else null
	if m != null and is_instance_valid(m) and m.has_method("menu_devices"):
		return m.menu_devices(devs)
	return devs


func _input_tick() -> void:
	var hd: int = pads.any_p("help", _help_devices())
	if hd != -99:
		help_open = not help_open
		_say("ui_ok" if help_open else "ui_back")
	elif help_open:
		var bd: int = pads.any_p("back", _help_devices())   # ○ closes the card (never leaves the lobby)
		if bd != -99:
			help_open = false
			_say("ui_back")
	for d in pads.all_devices():
		var di := int(d)
		var si := slot_of_device(di)
		if si == -1:
			if pads.p(di, "ok"):
				pads.eat(di, "ok")
				join(di)
			elif pads.p(di, "back") and _all_lost():
				pads.eat(di, "back")
				_say("ui_back")
				back.emit()
				return
			continue
		var s: Dictionary = slots[si]
		if pads.p(di, "back"):
			pads.eat(di, "back")
			_say("ui_back")
			if s["ready"]:
				s["ready"] = false
				start_t = -1.0
			else:
				_drop(si)
				start_t = -1.0
				_layout()
			continue
		if not s["ready"]:
			var row := str(s.get("row", "hero"))
			if pads.p(di, "left") or pads.p(di, "right"):
				var dir := -1 if pads.p(di, "left") else 1
				if row == "hero" or _hats_s == null:
					s["hero_i"] = (int(s["hero_i"]) + dir + roster.size()) % roster.size()
				else:
					_hats_s.cycle(si, row, dir)   # HATS: saved per player slot (Q56)
				_build_model(si)
				_say("hat_pop" if row == "hat" and _hats_s != null else ("skin_swap" if row == "skin" and _hats_s != null else "ui_move"))
			elif _hats_s != null and (pads.p(di, "up") or (pads.p(di, "down") and row != "hero")):
				# HATS: ▲ ▼ walk the card rows (hat / skin / hero); ▼ on the hero row is P1's difficulty
				var ri := PICK_ROWS.find(row) + (-1 if pads.p(di, "up") else 1)
				s["row"] = PICK_ROWS[clampi(ri, 0, PICK_ROWS.size() - 1)]
				pads.eat(di, "up")
				pads.eat(di, "down")
				_say("ui_move")
			elif pads.p(di, "ok"):
				pads.eat(di, "ok")
				s["ready"] = true
				_say("ui_ok")
				_announce("hero_" + hero_id(si))
				if _all_ready():
					start_t = COUNTDOWN
		if si == lead_slot() and (pads.p(di, "up") or pads.p(di, "down")):
			difficulty = "arcade" if difficulty == "easy" else "easy"
			_say("ui_move")


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	var mp := mb.position
	var vs := size
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if help_open:
			help_open = false
			_say("ui_back")
			get_viewport().set_input_as_handled()
		elif joined().is_empty():
			_say("ui_back")
			back.emit()
			get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if help_open:
		help_open = false
		_say("ui_back")
		get_viewport().set_input_as_handled()
		return
	# Click HOW TO PLAY footer
	if start_t < 0.0 and mp.y >= vs.y - 108.0 and mp.y <= vs.y - 46.0:
		help_open = true
		_say("ui_ok")
		get_viewport().set_input_as_handled()
		return
	# Click EASY / ARCADE difficulty box
	var dr := Rect2(vs.x * 0.5 - 450.0, 720.0, 900.0, 112.0)
	if dr.has_point(mp):
		difficulty = "arcade" if difficulty == "easy" else "easy"
		_say("ui_move")
		get_viewport().set_input_as_handled()
		return
	# Click any of the 4 hero cards
	for i in 4:
		var r := card_rect(i)
		if not r.has_point(mp):
			continue
		var s = slots[i]
		if s == null:
			join(-1)
			get_viewport().set_input_as_handled()
			return
		var br := Rect2(r.position.x + 24.0, r.end.y - 58.0, r.size.x - 48.0, 46.0)
		if br.has_point(mp) or bool(s["ready"]):
			s["ready"] = not bool(s["ready"])
			if bool(s["ready"]):
				_say("ui_ok")
				_announce("hero_" + hero_id(i))
				if _all_ready():
					start_t = COUNTDOWN
			else:
				start_t = -1.0
				_say("ui_back")
			get_viewport().set_input_as_handled()
			return
		var row := str(s.get("row", "hero"))
		if mp.x < r.position.x + r.size.x * 0.35 or mp.x > r.position.x + r.size.x * 0.65:
			var dir := -1 if mp.x < r.get_center().x else 1
			if row == "hero" or _hats_s == null:
				s["hero_i"] = (int(s["hero_i"]) + dir + roster.size()) % roster.size()
			else:
				_hats_s.cycle(i, row, dir)
			_build_model(i)
			_say("hat_pop" if row == "hat" and _hats_s != null else ("skin_swap" if row == "skin" and _hats_s != null else "ui_move"))
		elif _hats_s != null:
			var ri := (PICK_ROWS.find(row) + 1) % PICK_ROWS.size()
			s["row"] = PICK_ROWS[ri]
			_say("ui_move")
		get_viewport().set_input_as_handled()
		return


func _finish() -> void:
	var p := party()
	if p.is_empty():
		return
	help_open = false
	SAVE.remember_party(p, difficulty)
	_say("coin")
	done.emit(p, difficulty)


func _say(id: String) -> void:
	if flow != null and flow.has_method("sfx"):
		flow.sfx(id)


func _announce(id: String) -> void:
	if flow != null and flow.has_method("announce"):
		flow.announce(id)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	var vs := size
	var f := UI.font_title()
	_draw_bg(vs)
	UI.draw_text(self, f, Vector2(0, 104 + sin(_t * 2.0) * 4.0), "PICK YOUR SLOPPER!", 72, Color("9bff3a"), 16, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	for i in 4:
		_draw_card(i, card_rect(i))
	# difficulty (P1 picks)
	var dy := 770.0
	var lead := lead_slot()
	var dcol: Color = SAVE.SLOT_COLORS[lead] if lead >= 0 else Color(1, 1, 1, 0.5)
	var dr := Rect2(vs.x * 0.5 - 450, dy - 50, 900, 112)   # wide enough that the P1 hint clears "< ARCADE >"
	UI.draw_backing(self, dr)
	var txt := "EASY" if difficulty == "easy" else "ARCADE"
	var tc := Color("5ed46a") if difficulty == "easy" else Color("ff5a5a")
	UI.draw_text(self, f, Vector2(dr.position.x, dy + 4), "< %s >" % txt, 50, tc, 12, HORIZONTAL_ALIGNMENT_CENTER, dr.size.x)
	var sub := "5 hearts each, pop back in forever" if difficulty == "easy" else "1 hit = out!  3 lives, then CONTINUE?"
	UI.draw_text(self, UI.font(), Vector2(dr.position.x, dy + 46), sub, 26, Color(1, 1, 1, 0.9), 6, HORIZONTAL_ALIGNMENT_CENTER, dr.size.x)
	if lead >= 0:
		# who changes the difficulty, and how (WRITING_NEEDED: the user may reword this)
		var hint := ("P%d: ▼ to change" if _hats_s != null else "P%d: ▲▼ to change") % (lead + 1)
		UI.draw_text(self, UI.font(), Vector2(dr.position.x + 18, dy - 16), hint, 24, dcol, 6)
	_draw_lobby_footer(vs)


func _pad_g() -> Dictionary:
	var g := get_node_or_null("/root/Game")
	var brand: String = str(g.call("effective_pad_brand")) if (g != null and g.has_method("effective_pad_brand")) else "playstation"
	if brand == "xbox":
		return {"ok": "A", "back": "B", "fire": "X", "act": "Y", "l1": "LB", "r1": "RB / RT"}
	if brand == "nintendo":
		return {"ok": "B", "back": "A", "fire": "Y", "act": "X", "l1": "L", "r1": "R / ZR"}
	return {"ok": "✕", "back": "○", "fire": "□", "act": "△", "l1": "L1", "r1": "R1 / R2"}


func _adapt_help(s: String, g: Dictionary) -> String:
	return s.replace("R1 / R2", str(g["r1"])).replace("L1", str(g["l1"])).replace("□", str(g["fire"])).replace("✕", str(g["ok"])).replace("○", str(g["back"])).replace("△", str(g["act"]))


func _draw_lobby_footer(vs: Vector2) -> void:
	var g := _pad_g()
	var foot := ("%s / Enter: join, ready    ◀ ▶: hero    ▲: hat & skin    %s / Esc: back" % [g["ok"], g["back"]]) if _hats_s != null else ("%s / Enter: join, ready    ◀ ▶: hero    %s / Esc: back" % [g["ok"], g["back"]])
	if start_t >= 0.0:
		foot = "EVERYBODY'S READY!  GO IN %d..." % int(ceil(start_t / COUNTDOWN * 3.0))
	UI.draw_text(self, UI.font(), Vector2(0, vs.y - 30), foot, 28 if start_t < 0.0 else 40, Color("ffd23f") if start_t >= 0.0 else Color(1, 1, 1, 0.85), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if help_open:
		_draw_help(vs)
	elif start_t < 0.0:
		UI.draw_text(self, UI.font(), Vector2(0, vs.y - 74), "%s / H: HOW TO PLAY" % str(g["act"]), 30, Color("9bff3a"), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


## CORE: the HOW TO PLAY card (big-TV sizes), over the middle of the lobby.
func _draw_help(vs: Vector2) -> void:
	# sized for 1920 x 1080; shrinks to fit a shorter / narrower window (k), never under the footer
	var full_h := 120.0 + HELP_ROWS.size() * 54.0 + 70.0
	var k := clampf(minf((vs.y - 230.0) / full_h, (vs.x - 60.0) / 1520.0), 0.5, 1.0)
	var r := Rect2(vs.x * 0.5 - 760.0 * k, 140.0 * k + 10.0, 1520.0 * k, full_h * k)
	UI.draw_rr(self, r, Color(0.05, 0.03, 0.1, 0.96), 30)
	UI.draw_rr(self, r.grow(-6), Color(0.13, 0.08, 0.24, 0.98), 26)
	var f := UI.font_title()
	var fr := UI.font()
	UI.draw_text(self, f, Vector2(r.position.x, r.position.y + 72 * k), "HOW TO PLAY", int(60 * k), Color("9bff3a"), 14, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var cx := [r.position.x + 40 * k, r.position.x + 600 * k, r.position.x + 1070 * k]
	var y := r.position.y + 122 * k
	UI.draw_text(self, fr, Vector2(cx[1], y), "CONTROLLER", int(28 * k), Color("ffd23f"), 6)
	UI.draw_text(self, fr, Vector2(cx[2], y), "KEYBOARD", int(28 * k), Color("ffd23f"), 6)
	y += 8 * k
	var g_h := _pad_g()
	for row in HELP_ROWS:
		y += 54 * k
		UI.draw_text(self, f, Vector2(cx[0], y), str(row[0]), int(34 * k), Color.WHITE, 8)
		UI.draw_text(self, fr, Vector2(cx[1], y), _adapt_help(str(row[1]), g_h), int(32 * k), Color("7fd8ff"), 6)
		UI.draw_text(self, fr, Vector2(cx[2], y), str(row[2]), int(32 * k), Color("ffb36b"), 6)
	UI.draw_text(self, fr, Vector2(r.position.x, r.end.y - 22 * k), "%s / H or %s / Esc: close   (you can still join and ready up)" % [g_h["act"], g_h["back"]], int(26 * k), Color(1, 1, 1, 0.75), 6, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_bg(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.09, 0.05, 0.16))
	for k in 18:
		var x := fmod(k * 197.0 + 40.0, vs.x)
		var y := vs.y - fmod(_t * (30.0 + k * 3.0) + k * 90.0, vs.y + 80.0)
		draw_circle(Vector2(x + sin(_t + k) * 14.0, y), 8.0 + (k % 5) * 5.0, Color(0.5, 1.0, 0.3, 0.07))


func _draw_card(i: int, r: Rect2) -> void:
	var col: Color = SAVE.SLOT_COLORS[i]
	var s = slots[i]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.9) if s != null else Color(0.1, 0.08, 0.16, 0.75)
	sb.border_color = col if s != null else Color(col, 0.45)
	sb.set_border_width_all(6 if s != null else 4)
	sb.set_corner_radius_all(24)
	draw_style_box(sb, r)
	var f := UI.font_title()
	UI.draw_text(self, f, Vector2(r.position.x, r.position.y + 50), "P%d" % (i + 1), 44, col, 10, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if s != null and _is_lost(i):
		var la := 0.6 + 0.4 * sin(_t * 6.0)
		UI.draw_text(self, f, Vector2(r.position.x, r.position.y + 92), "PAD LOST!", 30, Color(Color("ff5a5a"), la), 8, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var g_c := _pad_g()
	if s == null:
		var a := 0.55 + 0.45 * sin(_t * 5.0)   # all open slots pulse together (no uneven dimming)
		var join_lbl := "PRESS %s / ENTER" % str(g_c["ok"]) if (i == 0 and slot_of_device(-1) == -1) else ("PRESS " + str(g_c["ok"]))
		UI.draw_text(self, f, Vector2(r.position.x, r.position.y + 270), join_lbl, 30 if join_lbl.length() > 10 else 40, Color(1, 1, 1, a), 10, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		UI.draw_text(self, f, Vector2(r.position.x, r.position.y + 318), "TO JOIN", 40, Color(1, 1, 1, a), 10, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var h := hero_entry(i)
	var nm := str(h.get("name", hero_id(i))).to_upper()
	UI.draw_text(self, f, Vector2(r.position.x, r.position.y + 412), nm, 40 if nm.length() < 11 else 30, Color.WHITE, 10, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var row := str(s.get("row", "hero"))
	if not s["ready"] and row == "hero":
		var bob := sin(_t * 6.0) * 5.0
		UI.draw_text(self, f, Vector2(r.position.x + 14 - bob, r.position.y + 260), "<", 54, col, 10)
		UI.draw_text(self, f, Vector2(r.end.x - 44 + bob, r.position.y + 260), ">", 54, col, 10)
	if _hats_s != null and not s["ready"] and row != "hero":
		# HATS: the hat + skin rows take the blurb's spot while you're choosing them
		var pk: Dictionary = _hats_s.pick(i)   # HATS: per slot (Q56)
		_pick_row(r, 446, "HAT", _hats_s.hat_name(str(pk["hat"])), row == "hat", col)
		_pick_row(r, 482, "SKIN", _hats_s.skin_name(str(pk["skin"])), row == "skin", col)
	else:
		var blurb := str(h.get("blurb", ""))
		if int(s["device"]) == -1:
			blurb = key_hint()   # a laptop-keyboard player: show the keys instead
		_wrap(blurb, Rect2(r.position.x + 14, r.position.y + 430, r.size.x - 28, 76), 22)
	var br := Rect2(r.position.x + 24, r.end.y - 58, r.size.x - 48, 46)
	if s["ready"]:
		UI.draw_rr(self, br, col, 20)
		UI.draw_text(self, f, Vector2(br.position.x, br.position.y + 36), "READY!", 36, UI.INK, 0, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	else:
		UI.draw_text(self, UI.font(), Vector2(br.position.x, br.position.y + 32), "Enter when ready" if int(s["device"]) == -1 else ("%s when ready" % str(g_c["ok"])), 26, Color(1, 1, 1, 0.8), 6, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)


## The keyboard player's keys (BsInput device -1), shown on their lobby card.
static func key_hint() -> String:
	return "WASD move · J fire · K jump · L goo · I ride · Shift aim · Esc/P pause"


## HATS: one "< HAT: Party Hat >" row on a card (bright + arrows when it's the active row).
func _pick_row(r: Rect2, y: float, label: String, value: String, on: bool, col: Color) -> void:
	var fs := 22 if on else 19
	var txt := "%s: %s" % [label, value]
	if on:
		var bob := sin(_t * 6.0) * 3.0
		UI.draw_text(self, UI.font_title(), Vector2(r.position.x + 12 - bob, r.position.y + y), "<", 30, col, 8)
		UI.draw_text(self, UI.font_title(), Vector2(r.end.x - 30 + bob, r.position.y + y), ">", 30, col, 8)
	UI.draw_text(self, UI.font(), Vector2(r.position.x + 30, r.position.y + y), txt, fs, Color.WHITE if on else Color(1, 1, 1, 0.6), 6, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 60)


func _wrap(text: String, r: Rect2, fs: int) -> void:
	var f := UI.font_regular()
	# key lists ("J fire · K jump · ...") wrap between items, never inside one
	var sep := " · " if text.contains(" · ") else " "
	var words := text.split(sep)
	var line := ""
	var y := r.position.y + fs
	for w in words:
		var tryl := (line + sep + w) if line != "" else w
		if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x and line != "":
			UI.draw_text(self, f, Vector2(r.position.x, y), line, fs, Color(1, 1, 1, 0.85), 4, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			y += fs + 3
			line = w
		else:
			line = tryl
	if line != "":
		UI.draw_text(self, f, Vector2(r.position.x, y), line, fs, Color(1, 1, 1, 0.85), 4, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
