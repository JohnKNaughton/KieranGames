extends Node
## "Cats of various sizes": adopting a cat (once all 100 are seen, c_cats).
##   * Right after the Gem Container, the Cat Adoption Office (a booth at each
##     dock) offers the picker; come back to a booth any time to choose again,
##     or talk to any cat on the island to adopt it.
##   * The picker lists all 100 by name with a size tag and a turning preview
##     of the cat beside a little Wren for scale (controller first: D-pad /
##     stick, LB / RB jump 10, confirm, back; the mouse works too).
##   * The adopted cat rides on Old Rudder's deck at its TRUE size (yes, even
##     the building-sized ones). It is a child of the boat, so it rides every
##     wave, hop, front flip and teleport; it has no collision at all (boat
##     physics, docking, the land probes and the camera never see it), and it
##     fades out when it would block the camera's view of Wren.
##   * Talk to it on the boat ("boat_talk", the interact cue) and choose "Send
##     home": it pops straight back to its spot on the island.
## One cat at a time. Saved as the flag catpet_<id>.

const Data = preload("res://scripts/cats_data.gd")
const Model = preload("res://scripts/cats_model.gd")
const BM = preload("res://scripts/boat_model.gd")
const Fx = preload("res://scripts/fx.gd")
const Toon = preload("res://scripts/toon.gd")

const OFFICE := "Cat Adoption Office"

var isle                          # cats_island.gd
var adopted := -1
var rider: Node3D                 # on the boat (true size!)
var rider_mi: MeshInstance3D
var talk_boat: Node3D
var follower: Node3D              # best friend trotting beside Wren on EVERY island! (parented to Game.main)
var follower_mi: MeshInstance3D
var talk_land: Node3D
var follow_on_land := true
var _f_pos := Vector3.ZERO
var _f_yaw := 0.0
var _f_ph := 0.0
var _f_walk := 0.0
var _f_loaf := 0.0
var _f_idle_t := 0.0
var _f_happy_t := 0.0
var _f_on_land := false
var picker: Control
var busy := false
var _sync_t := 0.0
var _talks := false
var _t := 0.0
var _hop := 0.0
var _lands := -1
var _blink_t := 2.0


## Someone to talk to: a cat on the island (once adoption is open).
class CatTalk extends Node3D:
	var who := -1
	var office
	var interact_radius := 3.0

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "talk")

	func get_prompt() -> String:
		return "Talk"

	func can_interact() -> bool:
		return office != null and office.can_talk_to(who)

	func interact() -> void:
		office.talk_to(who)


## The adopted cat on the deck.
class BoatTalk extends Node3D:
	var office
	var interact_radius := 9.0

	func _ready() -> void:
		add_to_group("interactable")
		add_to_group("boat_talk")
		set_meta("cue", "talk")
		set_meta("cue_h", 1.2)

	func get_prompt() -> String:
		return office.boat_prompt() if office != null else "Talk"

	func can_interact() -> bool:
		return office != null and office.adopted >= 0 and not office.busy and (office.rider != null and office.rider.visible)

	func interact() -> void:
		office.talk_aboard()


## Your adopted Best Friend trotting alongside you on ANY island!
class LandTalk extends Node3D:
	var office
	var interact_radius := 3.4

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "talk")
		set_meta("cue_h", 1.1)

	func get_prompt() -> String:
		return office.land_prompt() if office != null else "Pet Best Friend"

	func can_interact() -> bool:
		return office != null and office.adopted >= 0 and not office.busy and office.follower != null and office.follower.visible and Game.can_act()

	func interact() -> void:
		office.talk_on_land()


## The Cat Adoption Office booth at each dock.
class Booth extends Node3D:
	var isle
	var interact_radius := 3.2

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "use")
		set_meta("cue_h", 3.4)

	func get_prompt() -> String:
		return "Adopt a cat"

	func interact() -> void:
		if isle != null and isle.adopt != null:
			isle.adopt.booth()


## The picker: 100 rows, a preview, controller navigation.
class Picker extends Control:
	const UI = preload("res://scripts/ui_kit.gd")
	const W = preload("res://scripts/ui_widgets.gd")
	const Model = preload("res://scripts/cats_model.gd")
	const Toon = preload("res://scripts/toon.gd")
	signal done(idx: int)
	var rows: Array = []
	var idx := 0
	var info: Array = []          # [name, h, mesh, g1, g2, len]
	var current := -1
	var sc: ScrollContainer
	var vp: SubViewport
	var pv_mi: MeshInstance3D
	var pv_cam: Camera3D
	var pv_wren: Node3D
	var pv_tag: Label3D
	var name_l: Label
	var size_l: Label
	var _hold := {}
	var _t := 0.0
	var _closing := false

	func setup(cat_info: Array, cur: int) -> void:
		info = cat_info
		current = cur
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var vs := get_viewport_rect().size
		var dim := ColorRect.new()
		dim.color = Color(0.03, 0.02, 0.08, 0.62)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UI.panel())
		panel.position = vs * 0.06
		panel.size = vs * 0.88
		add_child(panel)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 28)
		panel.add_child(hb)
		var left := VBoxContainer.new()
		left.custom_minimum_size = Vector2(vs.x * 0.47, 0)
		left.add_theme_constant_override("separation", 10)
		hb.add_child(left)
		left.add_child(UI.label("Adopt a Best Friend!", 46, UI.GOLD, 10, UI.font_title()))
		left.add_child(UI.label("Sails with you on Old Rudder AND trots beside you on every island!", 24, UI.CREAM, 6))
		sc = ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.add_child(sc)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 2)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(list)
		for i in info.size():
			var row := W.ListRow.new()
			row.text = str(info[i][0])
			row.fs = 26
			row.tag = "★ Best Friend!" if i == current else size_class(float(info[i][1]))
			row.custom_minimum_size = Vector2(vs.x * 0.45, 48)
			var k := i
			row.hovered.connect(func() -> void:
				if k != idx:
					select(k, false))
			row.clicked.connect(func() -> void:
				select(k, false)
				confirm())
			list.add_child(row)
			rows.append(row)
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_theme_constant_override("separation", 12)
		hb.add_child(right)
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.custom_minimum_size = Vector2(vs.x * 0.34, vs.x * 0.34 * 0.8)
		svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right.add_child(svc)
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = Vector2i(int(vs.x * 0.34), int(vs.x * 0.34 * 0.8))
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		svc.add_child(vp)
		_stage()
		name_l = UI.label("", 34, UI.GOLD, 8)
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_l.custom_minimum_size = Vector2(vs.x * 0.34, 0)
		right.add_child(name_l)
		size_l = UI.label("", 28, UI.CREAM, 6)
		size_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		size_l.custom_minimum_size = Vector2(vs.x * 0.34, 0)
		right.add_child(size_l)
		var hint := UI.label(Game.fmt("{confirm} Adopt     {cancel} Back     {tab_prev} {tab_next} Jump 10"), 24, UI.DIM, 6)
		right.add_child(hint)
		select(maxi(0, current), true)

	static func size_class(h: float) -> String:
		if h < 1.0:
			return "House cat"
		if h < 3.0:
			return "Pony-sized"
		if h < 8.0:
			return "Barn-sized"
		if h < 20.0:
			return "Tower-sized"
		return "Building-sized"

	func _stage() -> void:
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.85, 0.82, 0.95)
		e.ambient_light_energy = 0.75
		env.environment = e
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 35, 0)
		sun.light_energy = 1.1
		vp.add_child(sun)
		var ground := MeshInstance3D.new()
		ground.mesh = Toon.cyl_mesh(1.0, 1.0, 0.05, 32)
		ground.material_override = Toon.mat(Color("f3d59c"), false)
		ground.name = "Ground"
		vp.add_child(ground)
		pv_mi = MeshInstance3D.new()
		pv_mi.material_override = Model.material()
		vp.add_child(pv_mi)
		pv_wren = Node3D.new()
		vp.add_child(pv_wren)
		Toon.capsule(pv_wren, 0.22, 0.95, Color("3fa9c9"), Vector3(0, 0.5, 0))
		Toon.ball(pv_wren, 0.21, Color("f2c9a0"), Vector3(0, 1.17, 0))
		Toon.ball(pv_wren, 0.23, Color("7a4a2a"), Vector3(0, 1.26, -0.04), Vector3(1.0, 0.8, 1.0))
		pv_tag = Label3D.new()
		pv_tag.text = "Wren"
		pv_tag.font = UI.font()
		pv_tag.font_size = 42
		pv_tag.outline_size = 12
		pv_tag.modulate = UI.GOLD
		pv_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		pv_tag.no_depth_test = true
		pv_tag.fixed_size = true
		pv_tag.pixel_size = 0.0012
		pv_tag.position = Vector3(0, 1.75, 0)
		pv_wren.add_child(pv_tag)
		pv_cam = Camera3D.new()
		pv_cam.fov = 40.0
		pv_cam.current = true
		vp.add_child(pv_cam)

	func select(i: int, snap: bool) -> void:
		idx = clampi(i, 0, rows.size() - 1)
		for k in rows.size():
			(rows[k] as Control).set("selected", k == idx)
			(rows[k] as Control).queue_redraw()
		var e: Array = info[idx]
		var h: float = e[1]
		name_l.text = str(e[0])
		var wrens := h / 1.35
		if h < 1.0:
			size_l.text = "%s   %.2f m tall\nLap-sized. Probably sleeps on your feet." % [size_class(h), h]
		elif wrens < 1.5:
			size_l.text = "%s   %.1f m tall\nAbout as tall as Wren." % [size_class(h), h]
		else:
			size_l.text = "%s   %.1f m tall\nAs tall as %d Wrens stacked up!" % [size_class(h), h, int(round(wrens))]
		if idx == Data.SKUNK_ID and Game.flag("cats_found_skunk"):
			size_l.text += "\n(100% certified French longhair cat. Do not mention the cardboard ears.)"
		elif h > 3.2:
			size_l.text += "\n(Travel-sized beside you on islands; FULL size on Old Rudder!)"
		if idx == current:
			size_l.text += "\n(Already your Best Friend!)"
		pv_mi.mesh = e[2]
		pv_mi.scale = Vector3.ONE * h
		pv_mi.set_instance_shader_parameter("g1", e[3])
		pv_mi.set_instance_shader_parameter("g2", e[4])
		var L: float = e[5]
		pv_wren.position = Vector3(-(L * 0.35 + 0.9), 0, L * 0.25)
		var ground := vp.get_node("Ground") as MeshInstance3D
		var gr := maxf(L * 0.9, 2.2)
		ground.scale = Vector3(gr, 1.0, gr)
		ground.position = Vector3(-0.2 * gr, -0.03, 0)
		var H := maxf(h, 1.4)
		var span := maxf(L + 2.0, 2.4)
		var d := maxf(H * 1.15, span * 1.05) / tan(deg_to_rad(pv_cam.fov) * 0.5) * 0.62
		pv_cam.position = Vector3(span * 0.18, H * 0.62, d)
		pv_cam.look_at(Vector3(-0.15 * span, H * 0.42, 0), Vector3.UP)
		_scroll_to(idx)
		if not snap:
			UI.play_ui("move")

	func _scroll_to(i: int) -> void:
		var row := rows[i] as Control
		var top := row.position.y
		var bot := top + row.size.y
		if row.size.y <= 0.0:
			top = i * 50.0
			bot = top + 48.0
		var h := sc.size.y if sc.size.y > 0.0 else 600.0
		if top < sc.scroll_vertical:
			sc.scroll_vertical = int(top)
		elif bot > sc.scroll_vertical + h:
			sc.scroll_vertical = int(bot - h)

	func confirm() -> void:
		if _closing:
			return
		_closing = true
		UI.play_ui("confirm")
		done.emit(idx)

	func cancel() -> void:
		if _closing:
			return
		_closing = true
		UI.play_ui("back")
		done.emit(-1)

	func _navp(a: String) -> bool:
		if Game.pressed(a):
			_hold[a] = -0.38
			return true
		if not Input.is_action_pressed(a):
			_hold.erase(a)
			return false
		if not _hold.has(a):
			return false
		_hold[a] = float(_hold[a]) + get_process_delta_time()
		if float(_hold[a]) >= 0.0:
			_hold[a] = -0.07
			return true
		return false

	func _process(delta: float) -> void:
		_t += delta
		if _closing:
			return
		if _navp("nav_up"):
			select((idx - 1 + rows.size()) % rows.size(), false)
		elif _navp("nav_down"):
			select((idx + 1) % rows.size(), false)
		elif _navp("tab_prev"):
			select(maxi(0, idx - 10), false)
		elif _navp("tab_next"):
			select(mini(rows.size() - 1, idx + 10), false)
		elif Game.pressed("confirm"):
			confirm()
		elif Game.pressed("cancel"):
			cancel()
		# the preview cat turns and blinks, Wren stands by
		pv_mi.rotation.y = 0.55 + sin(_t * 0.6) * 0.45
		var bl := 1.0 if fmod(_t, 3.1) < 0.14 else 0.0
		pv_mi.set_instance_shader_parameter("a2", Vector4(0.0, sin(_t * 0.9) * 0.3, 0.0, bl))
		pv_mi.set_instance_shader_parameter("a3", Vector4(0.6, 2.2, 0.0, 1.0))


# ====================================================================== the booths (built with the island)

static func booths(isle) -> void:
	for k in isle.landings.size():
		var lp: Vector3 = isle.landings[k][0]
		var a: float = isle.landings[k][1]
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var p := lp - side * 5.5 - dir * 3.0
		p.y = isle.height(p.x, p.z)
		var yaw := atan2(dir.x, dir.z)
		var bs := Basis(Vector3.UP, yaw)
		# a little striped kiosk with a cat-ear roof
		isle._rbox(Vector3(2.6, 1.2, 1.4), p + bs * Vector3(0, 0.6, 0), yaw, Color("c89b62"))
		Toon.box(isle, Vector3(2.8, 0.15, 1.6), Color("f4efe2"), p + bs * Vector3(0, 1.27, 0), Vector3(0, rad_to_deg(yaw), 0))
		for sx in [-1.2, 1.2]:
			Toon.cyl(isle, 0.07, 0.07, 1.6, Color("7a4a24"), p + bs * Vector3(sx, 2.1, -0.55))
		for j in 5:
			Toon.box(isle, Vector3(0.56, 0.12, 1.7), Color("ff6b8b") if j % 2 == 0 else Color("fff3e0"), p + bs * Vector3(-1.12 + j * 0.56, 2.95, -0.1), Vector3(-12, rad_to_deg(yaw), 0))
		for sx in [-1.0, 1.0]:
			Toon.cyl(isle, 0.0, 0.32, 0.55, Color("ff6b8b"), p + bs * Vector3(0.8 * sx, 3.3, -0.1), Vector3(0, rad_to_deg(yaw), -18.0 * sx), true, 4)
		var lb := Label3D.new()
		lb.text = "Cat Adoption Office"
		lb.font = preload("res://scripts/ui_kit.gd").font()
		lb.font_size = 64
		lb.outline_size = 14
		lb.modulate = Color("fff3a0")
		lb.outline_modulate = Color(0.1, 0.07, 0.13)
		lb.pixel_size = 0.006
		lb.position = p + bs * Vector3(0, 4.7, 0.2)   # above the interact bubble
		lb.rotation.y = yaw
		isle.add_child(lb)
		var bt := Booth.new()
		bt.name = "AdoptionBooth%d" % k
		bt.isle = isle
		bt.position = p + bs * Vector3(0, 0, 0.9)
		isle.add_child(bt)
		isle.obstacles.append([Vector2(p.x, p.z), 2.0])


# ====================================================================== state

func _ready() -> void:
	name = "CatAdoption"
	set_physics_process(true)
	set_process(true)


func _exit_tree() -> void:
	if follower != null and is_instance_valid(follower):
		follower.queue_free()
	if rider != null and is_instance_valid(rider):
		rider.queue_free()


func unlocked() -> bool:
	return Game.flag("c_cats") or (isle != null and isle.seen_count() >= Data.GOAL)


func cat_name(i: int) -> String:
	return str(isle.cats[i].d["name"])


func short_name(i: int) -> String:
	var parts := cat_name(i).split(" ")
	if parts.size() >= 3 and parts[0] in ["The", "Her", "His", "Old", "Little", "Ancient", "Head", "Pastry", "Lighthouse", "Orchestra", "Chief"]:
		return " ".join(parts.slice(0, mini(3, parts.size())))
	return " ".join(parts.slice(0, mini(2, parts.size())))


## Which cat the save says is aboard (-1 none).
static func saved_pet() -> int:
	for i in Data.COUNT:
		if Game.flags.get("catpet_%d" % i, false):
			return i
	return -1


func _set_pet_flag(i: int) -> void:
	for k in Data.COUNT:
		Game.flags.erase("catpet_%d" % k)
	if i >= 0:
		Game.set_flag("catpet_%d" % i)
	else:
		Game.request_save()


func _physics_process(delta: float) -> void:
	_sync_t -= delta
	if _sync_t > 0.0:
		return
	_sync_t = 0.5
	if isle == null or isle.cats.size() < Data.COUNT:
		return
	# follow the save (loads, new games, tests)
	var want := saved_pet()
	if want != adopted:
		if adopted >= 0:
			_go_home(adopted, false, false)
		if want >= 0:
			_take(want, false)
	elif adopted >= 0 and (rider == null or not is_instance_valid(rider)):
		_board()
	if unlocked() and not _talks:
		_talks = true


func can_talk_to(i: int) -> bool:
	return unlocked() and i != adopted and not busy and Game.can_act()


func boat_prompt() -> String:
	return "Talk to " + short_name(adopted) + " ♥" if adopted >= 0 else "Talk"


func land_prompt() -> String:
	return "Pet " + short_name(adopted) + " ♥" if adopted >= 0 else "Pet Best Friend"


# ====================================================================== talking

## After the Gem Container: the first offer.
func offer() -> void:
	if not unlocked() or busy:
		return
	busy = true
	var r: int = await Game.ask(OFFICE, "You spotted 100 cats! Want to adopt one as your forever Best Friend? They'll sail with you on Old Rudder AND trot beside you on every island! (Swap anytime at the Cat Adoption Office.)", ["Pick a Best Friend!", "Maybe later"])
	busy = false
	if r == 0:
		await choose()


func booth() -> void:
	if busy:
		return
	if not unlocked():
		var have: int = isle.seen_count() if isle != null else 0
		Game.say([[OFFICE, "Closed! A note in the window says: Spot at least %d of the %d cats first (you've spotted %d so far!). Tip: Ring a Snack Trough bell to call shy cats out! (Signed, the cats.)" % [Data.GOAL, Data.COUNT, have]]])
		return
	await choose()


func talk_to(i: int) -> void:
	if busy or not can_talk_to(i):
		return
	busy = true
	var c = isle.cats[i]
	var line := "Mrrp? (%s wants to be your forever Best Friend across every island!)" % short_name(i)
	if i == Data.SKUNK_ID:
		line = "M-meow! (%s adjusts his cardboard ears hopefully. He promises to only puff on bad guys.)" % short_name(i)
	elif c.h > 8.0:
		line = "MRRRROOOWWW? (The ground shakes happily. %s promises to shrink to travel-size in town and go FULL SIZE on Old Rudder!)" % short_name(i)
	elif c.h < 1.0:
		line = "Mew! (%s purrs against your boots and wants to adventure with you forever!)" % short_name(i)
	var r: int = await Game.ask(cat_name(i), line, ["Adopt as Best Friend!", "Not now"])
	busy = false
	if r == 0:
		adopt(i, true)


func talk_aboard() -> void:
	if busy or adopted < 0:
		return
	busy = true
	var i := adopted
	var c = isle.cats[i]
	var line := "Mrrrp! (%s is beaming with joy on Old Rudder's deck.)" % short_name(i)
	if c.h > 8.0:
		line = "MRRRP! (%s is VERY happy on the deck. Old Rudder is being extraordinarily brave about it.)" % short_name(i)
	var choices: Array = ["Pet & stay aboard ♥", "Send home"] if follow_on_land else ["Pet & stay aboard ♥", "Follow me ashore again ♥", "Send home"]
	var r: int = await Game.ask(cat_name(i), line, choices)
	busy = false
	if r == 0:
		if isle.sfx:
			isle.sfx.purr(c.h)
		if rider != null and is_instance_valid(rider):
			Fx.sparks(rider.global_position + Vector3(0, minf(c.h, 3.0) + 0.5, 0), Color("ff8ac4"), 10)
		_hop = 1.0
	elif not follow_on_land and r == 1:
		follow_on_land = true
		_sync_companion_mode(true)
		if Game.hud != null:
			Game.hud.toast("%s will trot beside you whenever you step ashore!" % short_name(i), 2.8)
	elif r == choices.size() - 1 and adopted == i:
		send_home()


func talk_on_land() -> void:
	if busy or adopted < 0:
		return
	busy = true
	var i := adopted
	var c = isle.cats[i]
	_f_happy_t = 2.6
	if isle.sfx:
		isle.sfx.meow(c.d, 2.0)
		isle.sfx.purr(c.h)
	if follower != null and is_instance_valid(follower):
		Fx.sparks(follower.global_position + Vector3(0, minf(c.h, 1.85) + 0.4, 0), Color("ff8ac4"), 10)
	var line := "Mrrp~ ♥ (%s rubs happily against your leg, thrilled to be adventuring together!)" % short_name(i)
	if i == Data.SKUNK_ID:
		line = "M-mrrp~ ♥ (%s taps his cardboard cat ears proudly — Best Friend forever!)" % short_name(i)
	var r: int = await Game.ask(cat_name(i), line, ["Give treats & cuddles ♥", "Wait on Old Rudder", "Send home to Cat Island"])
	busy = false
	if r == 0:
		Game.heal(2)
		_f_happy_t = 3.2
		if Game.hud != null:
			Game.hud.toast("%s purrs blissfully! (+1 heart)" % short_name(i), 2.4)
	elif r == 1 and adopted == i:
		follow_on_land = false
		_sync_companion_mode(true)
		if Game.hud != null:
			Game.hud.toast("%s hopped back to keep watch on Old Rudder!" % short_name(i), 2.8)
	elif r == 2 and adopted == i:
		send_home()


## Open the picker; adopts the chosen cat. Returns the chosen id (-1 = none).
func choose() -> int:
	if busy or Game.hud == null:
		return -1
	busy = true
	var data: Array = []
	for c in isle.cats:
		data.append([str(c.d["name"]), c.h, c.mi.mesh, c.geo["g1"], c.geo["g2"], c.len])
	picker = Picker.new()
	picker.name = "CatPicker"
	Game.hud.root.add_child(picker)
	picker.setup(data, adopted)
	Game.lock()
	var mm := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var r: int = await picker.done
	Input.mouse_mode = mm
	picker.queue_free()
	picker = null
	Game.unlock()
	Game.clear_buffer()
	busy = false
	if r >= 0:
		adopt(r, true)
	return r


# ====================================================================== adopt / send home

func adopt(i: int, announce: bool = true) -> bool:
	if not unlocked() or i < 0 or i >= isle.cats.size():
		return false
	if adopted == i:
		return true
	if adopted >= 0:
		_go_home(adopted, false, true)
	_take(i, true)
	_set_pet_flag(i)
	if announce and Game.hud != null:
		var c = isle.cats[i]
		var msg := "%s is now your forever Best Friend! (Follows you on land & sails on Old Rudder!)" % cat_name(i)
		if c.h > 8.0:
			msg = "%s is now your Best Friend — travel-sized in town, FULL %.0f m size on Old Rudder!" % [cat_name(i), c.h]
		Game.hud.toast(msg, 4.0)
	return true


func send_home() -> void:
	if adopted < 0:
		return
	var i := adopted
	_go_home(i, true, true)
	_set_pet_flag(-1)


func _take(i: int, puff: bool) -> void:
	var c = isle.cats[i]
	if puff:
		_puff(c.node.global_position, c.h)
	c.away = true
	c.node.visible = false
	if c.node is CollisionObject3D:
		(c.node as CollisionObject3D).collision_layer = 0
	adopted = i
	follow_on_land = true
	_board()
	_spawn_follower()
	_sync_companion_mode(false)


func _go_home(i: int, announce: bool, puff: bool) -> void:
	var c = isle.cats[i]
	if rider != null and is_instance_valid(rider):
		if puff and rider.visible:
			_puff(rider.global_position, c.h)
		rider.queue_free()
	rider = null
	rider_mi = null
	talk_boat = null
	if follower != null and is_instance_valid(follower):
		if puff and follower.visible:
			_puff(follower.global_position, minf(c.h, 1.85))
		follower.queue_free()
	follower = null
	follower_mi = null
	talk_land = null
	_f_on_land = false
	c.away = false
	c.pos = c.home
	c.target = c.home
	c.state = "idle"
	c.st_t = 1.5
	c.last_xf = Transform3D.IDENTITY
	isle._place(c)
	c.node.visible = true
	if c.node is CollisionObject3D:
		(c.node as CollisionObject3D).collision_layer = 1
	if puff:
		_puff(c.node.global_position, c.h)
	adopted = -1
	if announce and Game.hud != null:
		Game.hud.toast("%s zipped home to %s!" % [cat_name(i), isle.ISLAND_NAME], 3.5)


func _puff(at: Vector3, h: float) -> void:
	var s := clampf(h * 0.35, 0.35, 9.0)
	Fx.dust(at + Vector3(0, h * 0.4, 0), 10, Color(1, 1, 1), s)
	Fx.sparks(at + Vector3(0, h * 0.8 + 0.4, 0), Color("fff2a8"), 8)
	Sfx.play("pop", 0.1, -2.0)


## Where the cat sits on the deck (boat-local feet position).
func seat(c) -> Vector3:
	var tor: Array = c.geo["torso"]
	var tc: Vector3 = tor[0]
	var tr: Vector3 = tor[1]
	var h: float = c.h
	var rear: float = (tc.z - tr.z) * h
	if c.len <= 1.3:
		var z: float = 3.85 - tc.z * h
		return Vector3(0.0, BM.sheer_y(BM.u_of(3.85)) - 0.08, z)
	if c.len <= 3.4:
		return Vector3(-0.3, BM.FLOOR, 1.75 - rear)
	return Vector3(0.0, BM.FLOOR, 1.75 - rear)


func _board() -> void:
	if adopted < 0 or Game.boat == null or not is_instance_valid(Game.boat):
		return
	if rider != null and is_instance_valid(rider):
		rider.queue_free()
	var c = isle.cats[adopted]
	rider = Node3D.new()
	rider.name = "CatPassenger"
	Game.boat.add_child(rider)
	rider.position = seat(c)
	rider_mi = MeshInstance3D.new()
	rider_mi.name = "Cat"
	rider_mi.mesh = c.mi.mesh
	rider_mi.material_override = Model.material()
	rider_mi.scale = Vector3.ONE * c.h
	rider_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if c.h < 3.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rider.add_child(rider_mi)
	rider_mi.set_instance_shader_parameter("g1", c.geo["g1"])
	rider_mi.set_instance_shader_parameter("g2", c.geo["g2"])
	rider_mi.set_instance_shader_parameter("a1", Vector4(0.0, 0.0, 1.0, 0.0))
	rider_mi.set_instance_shader_parameter("a3", Vector4(0.25, 1.4, 0.0, float(c.id) * 1.7))
	if c.shade != null:
		var sh := MeshInstance3D.new()
		sh.mesh = c.shade.mesh
		sh.material_override = Model.plain_material()
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sh.scale = rider_mi.scale
		rider.add_child(sh)
		sh.set_instance_shader_parameter("g1", c.geo["g1"])
		sh.set_instance_shader_parameter("g2", c.geo["g2"])
		sh.set_instance_shader_parameter("a1", Vector4(0.0, 0.0, 1.0, 0.0))
	talk_boat = BoatTalk.new()
	talk_boat.name = "Talk"
	talk_boat.office = self
	rider.add_child(talk_boat)
	talk_boat.position = Vector3(-0.3, BM.FLOOR + 1.0, 2.3) - rider.position
	_lands = int(Game.boat.hop.lands) if Game.boat.get("hop") != null else -1


func _spawn_follower() -> void:
	if adopted < 0 or Game.main == null or not is_instance_valid(Game.main):
		return
	if follower != null and is_instance_valid(follower):
		follower.queue_free()
	var c = isle.cats[adopted]
	var fh: float = minf(c.h, 1.85)
	follower = Node3D.new()
	follower.name = "CatBestFriend"
	Game.main.add_child(follower)
	follower_mi = MeshInstance3D.new()
	follower_mi.name = "Cat"
	follower_mi.mesh = c.mi.mesh
	follower_mi.material_override = Model.material()
	follower_mi.scale = Vector3.ONE * fh
	follower_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	follower.add_child(follower_mi)
	follower_mi.set_instance_shader_parameter("g1", c.geo["g1"])
	follower_mi.set_instance_shader_parameter("g2", c.geo["g2"])
	follower_mi.set_instance_shader_parameter("a3", Vector4(0.55, 2.2, 0.0, float(c.id) * 1.7))
	talk_land = LandTalk.new()
	talk_land.name = "Talk"
	talk_land.office = self
	talk_land.position = Vector3(0, clampf(fh * 0.45, 0.4, 1.2), 0)
	talk_land.set_meta("cue_h", clampf(fh * 0.95 + 0.3, 0.85, 2.2))
	follower.add_child(talk_land)
	_place_follower_by_player()


func _place_follower_by_player() -> void:
	var p = Game.player
	if follower == null or p == null or not is_instance_valid(p):
		return
	var fy: float = p.model.rotation.y
	var side := Vector3(cos(fy), 0, -sin(fy))
	_f_pos = p.global_position + side * 1.65 - Vector3(sin(fy), 0, cos(fy)) * 0.9
	_f_pos.y = _ground_y_at(_f_pos, p.global_position.y)
	_f_yaw = fy
	follower.global_transform = Transform3D(Basis(Vector3.UP, _f_yaw), _f_pos)


func _ground_y_at(pos: Vector3, fallback_y: float) -> float:
	if Game.main == null or not is_instance_valid(Game.main):
		return fallback_y
	var w3: World3D = Game.main.get_world_3d()
	if w3 == null:
		return fallback_y
	var excl: Array[RID] = []
	if Game.player != null and is_instance_valid(Game.player) and Game.player is CollisionObject3D:
		excl.append((Game.player as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, fallback_y + 3.5, pos.z), Vector3(pos.x, fallback_y - 4.0, pos.z), 1, excl)
	var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else fallback_y


func _want_land_follow() -> bool:
	var p = Game.player
	if adopted < 0 or not follow_on_land or p == null or not is_instance_valid(p):
		return false
	if p.in_boat or p.get("in_plane") == true or p.get("swimming") == true:
		return false
	return true


func _sync_companion_mode(puff: bool) -> void:
	var want_land := _want_land_follow()
	if rider != null and is_instance_valid(rider):
		rider.visible = not want_land
	if follower != null and is_instance_valid(follower):
		if want_land and not _f_on_land:
			_place_follower_by_player()
			if puff:
				_puff(_f_pos, 1.0)
		follower.visible = want_land
	_f_on_land = want_land


# ====================================================================== on the deck & on land

func _process(delta: float) -> void:
	if adopted < 0:
		return
	if rider == null or not is_instance_valid(rider) or rider_mi == null:
		return
	_t += delta
	var c = isle.cats[adopted]
	if follower == null or not is_instance_valid(follower):
		_spawn_follower()
	var want_land := _want_land_follow()
	if want_land != _f_on_land:
		_sync_companion_mode(true)
	# blink timer shared cleanly
	_blink_t -= delta
	if _blink_t <= -0.14:
		_blink_t = randf_range(2.0, 4.5)
	var bl := 1.0 if _blink_t < 0.0 else 0.0
	if _f_on_land and follower != null and follower.visible and follower_mi != null:
		_tick_follower(delta, c, bl)
		return
	# riding Old Rudder's deck at FULL true size!
	rider_mi.set_instance_shader_parameter("a2", Vector4(0.0, sin(_t * 0.45 + c.id) * 0.35, 0.05 * sin(_t * 0.3), bl))
	var b = Game.boat
	if b != null and b.get("hop") != null:
		var ln := int(b.hop.lands)
		if _lands >= 0 and ln != _lands:
			_hop = 1.0
		_lands = ln
	_hop = move_toward(_hop, 0.0, delta * 2.2)
	var bump := sin(_hop * PI) * minf(0.35, 0.06 + c.h * 0.01) if _hop > 0.0 else 0.0
	rider_mi.position.y = bump
	rider_mi.scale = Vector3(c.h * (1.0 + 0.06 * _hop), c.h * (1.0 - 0.08 * _hop), c.h * (1.0 + 0.06 * _hop))
	_fade_tick(delta, c)


func _tick_follower(delta: float, c, bl: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var fh: float = minf(c.h, 1.85)
	var pp: Vector3 = p.global_position
	var flat := Vector3(pp.x - _f_pos.x, 0.0, pp.z - _f_pos.z)
	var dist := flat.length()
	# If Wren ziplined, teleported, or ran way ahead, pop right beside Wren!
	if dist > 26.0 or absf(pp.y - _f_pos.y) > 10.0:
		_place_follower_by_player()
		_puff(_f_pos, fh)
		return
	var moving := false
	var want_walk := 0.0
	var want_loaf := 0.0
	var want_stretch := 0.0
	_f_happy_t = maxf(0.0, _f_happy_t - delta)
	if dist > 2.35:
		_f_idle_t = 0.0
		var want_yaw := atan2(flat.x, flat.z)
		_f_yaw = lerp_angle(_f_yaw, want_yaw, clampf(8.5 * delta, 0.0, 1.0))
		var spd := clampf(4.2 + (dist - 2.35) * 1.15, 4.2, 13.5)
		var dir := flat.normalized()
		var np := _f_pos + dir * minf(dist - 1.75, spd * delta)
		np.y = lerpf(_f_pos.y, _ground_y_at(np, pp.y), clampf(delta * 14.0, 0.0, 1.0))
		_f_pos = np
		_f_ph += delta * spd / maxf(0.18, fh * 0.45) * 2.1
		moving = true
		want_walk = 1.15
	else:
		_f_idle_t += delta
		var look_yaw := atan2(flat.x, flat.z) if dist > 0.2 else _f_yaw
		_f_yaw = lerp_angle(_f_yaw, look_yaw, clampf(4.0 * delta, 0.0, 1.0))
		if _f_happy_t > 0.0:
			want_stretch = 0.7 * absf(sin(_t * 4.5))
		elif _f_idle_t > 3.2:
			want_loaf = 1.0
	_f_walk = move_toward(_f_walk, want_walk, delta * 5.0)
	_f_loaf = move_toward(_f_loaf, want_loaf, delta * 1.4)
	var happy_hop := absf(sin(_t * 8.0)) * 0.28 * minf(1.0, _f_happy_t) if _f_happy_t > 0.0 else 0.0
	follower.global_transform = Transform3D(Basis(Vector3.UP, _f_yaw), _f_pos + Vector3(0, happy_hop, 0))
	follower_mi.set_instance_shader_parameter("a1", Vector4(_f_ph, _f_walk, _f_loaf, want_stretch))
	follower_mi.set_instance_shader_parameter("a2", Vector4(0.0, sin(_t * 0.9) * 0.28, -0.1 if not moving else 0.0, bl))
	follower_mi.set_instance_shader_parameter("a3", Vector4(1.1 if _f_happy_t > 0.0 else 0.55, 5.5 if _f_happy_t > 0.0 else 2.2, 0.0, float(c.id) * 1.7))


## Fade the cat out while it would hide Wren or the camera sits inside it.
func _fade_tick(delta: float, c) -> void:
	var cam := get_viewport().get_camera_3d()
	var p = Game.player
	var want := 0.0
	if cam != null and p != null and is_instance_valid(p):
		var inv := rider_mi.global_transform.affine_inverse()
		var tor: Array = c.geo["torso"]
		var tc: Vector3 = tor[0]
		var tr: Vector3 = tor[1]
		var hd: Array = c.geo["head"]
		var hc: Vector3 = hd[0]
		var hr: float = hd[1]
		var drop: float = 0.85 * float(c.geo["hip"])
		tc.y -= drop
		hc.y -= drop
		var g2: Vector4 = c.geo["g2"]
		var t0 := Vector3(0, g2.x - drop * 0.6, g2.y)
		var t1 := t0 + Vector3(0, 0.42, -0.12)
		var a: Vector3 = cam.global_position
		var bpos: Vector3 = p.global_position + Vector3(0, 1.0, 0)
		for k in 7:
			var q: Vector3 = inv * a.lerp(bpos, float(k) / 6.0 * 0.92)
			var e := (q - tc) / (tr * 1.15)
			if e.length_squared() < 1.0 or q.distance_to(hc) < hr * 1.25 or Geometry3D.get_closest_point_to_segment(q, t0, t1).distance_to(q) < 0.09:
				want = 0.72
				break
	rider_mi.transparency = move_toward(rider_mi.transparency, want, delta * 3.0)
