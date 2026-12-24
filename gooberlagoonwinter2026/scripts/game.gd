extends Node
## Global game state, input bindings and small shared helpers (autoload "Game").

signal stats_changed
signal objective_changed(text: String)

const CELL := 320.0          # size of one map square
const GRID_ROWS := 10        # chart rows: 1-5 the first 5x5 sea grid, 6-10 the one straight south of it
const SOUTH := CELL * 5.0    # how much further south (+z) the sea runs than the first grid
const WATER_Y := 0.0

var player
var hud
var rig
var boat
var main

# --- stats ---
var max_gems := 5
var health := 10             # counted in half gems
var stamina := 100.0
var max_stamina := 100.0
var exhausted := false
var glass := 0               # currency (internal name kept for saves/tests; players see CURRENCY_NAME)
## What the player calls the money. All currency text uses the tokens {cur} /
## {Cur} (resolved by fmt(); dialog, choices and toasts run through it), so
## renaming the currency is this one line.
const CURRENCY_NAME := "rubies"
const CURRENCY_ONE := "ruby"
var arrows := 0
var max_arrows := 30
var bombs := 0
var max_bombs := 20
var items: Array[String] = []
var slot_item := ""
var sail_level := 0

# --- wind (simulated by eng_wind.gd; read by the boat, HUD and effects) ---
var wind_dir := Vector2(1, 0)    # unit vector on the XZ plane: where the wind blows TO
var wind_strength := 0.5         # 0..1 (0.5 = normal breeze, storms push towards 1)


## Wind as a world-space vector (XZ), length = wind_strength.
func wind_vec3() -> Vector3:
	return Vector3(wind_dir.x, 0.0, wind_dir.y) * wind_strength


signal wind_called(dir: Vector2)   # FX hook: the player summoned the wind


## Call the wind (late-game item): swings to `dir` over ~1.5 s at normal
## strength and holds there ~3.5 min, until the next natural shift.
func call_wind(dir: Vector2) -> void:
	if dir.length() < 0.01:
		return
	var w = main.get_node_or_null("EngWind") if main else null
	if w:
		w.call_wind(dir.normalized())
	else:
		wind_dir = dir.normalized()
	wind_called.emit(dir.normalized())

# --- story / world ---
var flags := {}
var objective := ""
var visited := {}            # Vector2i -> true
var island_names := {}       # Vector2i -> String
var island_kinds := {}       # Vector2i -> "home" | "hub" | "keep" | "small"
var island_spots := {}       # island name -> [centre Vector3, radius]: where its name card shows (main.gd)
var horses := {}             # horse id -> horse.gd save_state() (pos, yaw, cell, ridden, aboard)
var horse_with := ""         # id of the horse travelling with Wren ("" = none)

# --- control ---
var lock_count := 0
var unlock_time := 0.0
var using_pad := false
var pad_name := ""
var pad_known := true

# --- input buffer: action -> msec of the last unconsumed press ---
const BUFFERED := ["jump", "roll", "attack", "interact", "item", "fire", "lock_on", "recenter",
	"confirm", "cancel", "menu", "map", "nav_up", "nav_down", "nav_left", "nav_right", "tab_prev", "tab_next", "item_prev", "item_next"]
var _press_ms := {}
var _press_frame := {}           # physics frame of the press, so a long hitch can't expire it
var _held := {}

# --- settings (user://settings.cfg) ---
const SETTINGS_PATH := "user://settings.cfg"
var settings := {
	"mouse_sens": 1.0, "invert_y": false, "pad_cam_speed": 1.0,
	"master_vol": 1.0, "sfx_vol": 1.0, "music_vol": 0.8, "fullscreen": true, "settings_ver": 2, "glyphs": "auto", "rumble": true,
	"ambience_vol": 1.0, "voice_vol": 1.0, "invert_x": false, "text_speed": "normal", "text_size": "normal", "gfx": "high", "vsync": true, "show_fps": false, "ui_scale": 1.0, "dyn_res": true, "tips": true, "tips_seen": "",
}

# --- save (user://save.json) ---
var SAVE_PATH := "user://save.json"   # var so tests can redirect it
var save_enabled := true      # tests / screenshot tours turn this off
var started := false          # true once the player starts from the title
var pending_continue := false # set before reloading the scene to resume a save
var _save_data := {}
var _save_dirty := false
var _save_cd := 0.0
var _autosave_t := 0.0
var _calm := {}         # the last calm moment's save (see _mid_beat)
var _calm_t := 0.0
var _music_applied := false

const ITEMS := {
	"sword": ["Driftwood Blade", "Old Marlo's practice sword. Bonks crates, crabs and dummies alike."],
	"bow": ["Rook's Bow", "Your brother's old bow, restrung. Mostly. Hold aim, then fire."],
	"telescope": ["Grandpa's Telescope", "\"It can see all the way to tomorrow.\" Put it in your item slot to use it."],
	"pebble": ["Premium Pebble", "Hand-picked by Pim. It's... a pebble. A good one, though."],
	"receipt": ["Toll Receipt", "Proof you legally stood on Tollbooth Isle. Laminated."],
	"portrait": ["Portrait of Wren", "Ines painted you in eleven seconds. Your nose is... ambitious."],
	"grapple": ["Claw Glove", "A clanky mechanical claw on a cable, strapped to your wrist. Put it in your item slot, aim with the crosshair ({aim}) and press {item}: zip to golden rings, or yank switches, blocks and critters toward you."],
	"squall": ["Squall", "A scruffy, sarcastic seagull. He rides on your shoulder now, whether you like it or not. Put him in your item slot and press {item} for (rude) hints."],
	"bombs": ["Bomb Bag", "A bag of round, cheerful, extremely explosive bombs. Put it in your item slot: {item} pulls one out (lit!), {item} or {interact} throws it. Blasts brambles, cracked rocks and rude plants. Works from the boat too!"],
	"compass": ["Grandpa's Compass", "Rook found it in Thornwood and left it for you. Grandpa's initials are scratched on the back. The needle never points north... Put it in your item slot and press {item}."],
	"icerod": ["Rime Rod", "A frosty rod forged by the old wind-smiths of Embermaw. Put it in your item slot and press {item} to fire a frost bolt (hold {aim} for the crosshair). Freezes lava into ice platforms, freezes enemies solid, and turns the sea into wobbly ice floes."],
	"conch": ["Gale Conch", "Grandpa Alder's spiral shell, tuned by Old Moonbeam. Put it in your item slot and press {item}: the wind turns to blow the way you're looking. Sail with it at your back!"],   # side_conch.gd (content agent)
	"tidelantern": ["Tide Lantern", "A brass lantern from the Moonwell Orrery with a tiny captured moon sloshing inside. Put it in your item slot and press {item}: a ring of moonlight raises or lowers the tide in moon-marked basins, lights up hidden star-paths, and sends starlight beams up over secrets nearby (unopened chests, dig spots, cracked rocks). Glows at night."],   # dungeon_orrery.gd (dungeon2 agent)
	"spout": ["Spout", "Pell the tinkerer's nervous little robot water tank. Put him in your item slot and he rides on your back: hold {spout} to use a nozzle, {nozzle} to switch (Spray, Hover, Rocket, Turbo). Wade or swim in the sea to refill him."],
	"sky_whistle": ["Barnaby's Sky Whistle", "A shiny brass aviator's whistle. Put it in your item slot and press {item} outdoors to call Captain Barnaby's WW1 biplane swooping down from the clouds!"],
	# --- ship upgrades (Naval Yard, Windmere; ship_upgrades.gd). Shown under SHIP in the Items tab.
	"ship": ["— SHIP: Old Rudder —", "Upgrades fitted at Windmere's Naval Yard by Bo Barnacle the shipwright. They're bolted on, so they're always on."],
	"ship_cannon": ["Bow Cannon", "A stubby brass cannon on Old Rudder's bow. While sailing (not aiming), press {attack} / {fire}: cannonballs smash rocks, crates, barrels and mines, and bonk sea enemies."],
	"ship_harpoon": ["Harpoon Reel", "A rope-and-hook launcher on the rail. While sailing press {roll}: it hooks the nearest loot ahead (like floating barrels) and reels it in."],
	"ship_broadside": ["Broadside Battery", "Two side cannons. While sailing press {sprint}: three cannonballs out of EACH side. Very rude. Very effective."],
	"ship_sails": ["Swift Canvas", "A lighter, tighter sail and a cheeky little jib. Old Rudder sails 25% faster."],
	"ship_hull": ["Ironbound Hull", "Iron bands and brass rivets. You take less damage while aboard Old Rudder."],
	"ship_lantern": ["Lighthouse Lantern", "A polished reflector on the stern lantern. Nights at sea are much brighter."],
	"ship_nest": ["Crow's Nest", "A lookout barrel on the mast. Unopened treasure chests show on the Sea Chart {map}."],
	"ship_horn": ["Foghorn Figurehead", "A brass horn under Old Rudder's chin. When sea enemies get close, he honks and they scatter."],
}
const SLOTTABLE := ["telescope", "pebble", "receipt", "portrait", "grapple", "squall", "bombs", "compass", "icerod", "spout", "conch", "tidelantern", "sky_whistle"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	Input.joy_connection_changed.connect(_on_joy_changed)
	var run_cert := false
	var boot_shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			save_enabled = false
		elif a == "--run-cert-test":
			save_enabled = false
			run_cert = true
		elif a.begins_with("--boot-shot="):
			save_enabled = false
			boot_shot = a.substr(12)
	load_settings()
	_detect_pad()
	if run_cert:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/itch_cert_test.tscn")
	elif boot_shot != "":
		call_deferred("_capture_boot_shot", boot_shot)


func _capture_boot_shot(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and img.save_png(path) == OK:
		print("BOOT_SHOT_OK: " + path)
		get_tree().quit(0)
	else:
		print("BOOT_SHOT_FAIL: " + path)
		get_tree().quit(1)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		using_pad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false
	# Buffer presses from real events, so a press+release inside one frame is
	# never lost. Stick/trigger motion is edge-detected by the poll instead.
	if event is InputEventJoypadMotion or event.is_echo():
		return
	for a in BUFFERED:
		if event.is_action_pressed(a):
			if not _held.get(a, false):
				_press_ms[a] = Time.get_ticks_msec()
				_press_frame[a] = Engine.get_physics_frames()
			_held[a] = true
		elif event.is_action_released(a):
			_held[a] = false


func _poll_buffer() -> void:
	# Catches presses that don't come through _input (sticks, triggers,
	# Input.action_press from tests).
	for a in BUFFERED:
		var down := Input.is_action_pressed(a)
		if down and not _held.get(a, false):
			_press_ms[a] = Time.get_ticks_msec()
			_press_frame[a] = Engine.get_physics_frames()
		_held[a] = down


## True if `action` was pressed within the last `window` seconds and that
## press hasn't been used yet. Consumes the press. Use instead of
## Input.is_action_just_pressed for gameplay/menu buttons.
func pressed(action: String, window: float = 0.15) -> bool:
	if peek(action, window):
		_press_ms.erase(action)
		_press_frame.erase(action)
		return true
	return false


## Like pressed() but does not consume. A press stays live for `window`
## seconds, and always for at least 2 physics frames (frame hitches, e.g.
## while music renders at startup, would otherwise expire it unseen).
func peek(action: String, window: float = 0.15) -> bool:
	if not _press_ms.has(action):
		return false
	var t: int = _press_ms[action]
	if Time.get_ticks_msec() - t <= int(window * 1000.0):
		return true
	var f: int = _press_frame.get(action, -100000)
	return Engine.get_physics_frames() - f <= 2


func clear_buffer() -> void:
	_press_ms.clear()
	_press_frame.clear()


func _process(delta: float) -> void:
	_poll_buffer()
	_tick_save(delta)
	_tick_calm(delta)
	if not _music_applied and AudioServer.get_bus_index("Music") != -1:
		_music_applied = true
		apply_settings()


func _physics_process(_delta: float) -> void:
	_poll_buffer()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func _detect_pad() -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		pad_name = ""
		return
	pad_name = Input.get_joy_name(pads[0])
	pad_known = Input.is_joy_known(pads[0])


func _on_joy_changed(device: int, connected: bool) -> void:
	_detect_pad()
	if hud == null:
		return
	if connected:
		var n := Input.get_joy_name(device)
		if Input.is_joy_known(device):
			hud.toast("Controller connected: " + n)
		else:
			hud.toast("Controller connected: " + n + " (generic layout - glyphs can be changed in Menu > Settings)", 6.0)
	else:
		hud.toast("Controller disconnected" + ("" if pad_name == "" else " (still have: " + pad_name + ")"))
		if hud.has_method("on_pad_lost"):
			hud.on_pad_lost()


# ------------------------------------------------------------------ helpers

func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func can_act() -> bool:
	return lock_count == 0 and now() >= unlock_time


func lock() -> void:
	lock_count += 1


func unlock() -> void:
	lock_count = maxi(0, lock_count - 1)
	unlock_time = now() + 0.2


func has(id: String) -> bool:
	return id in items


func flag(n: String) -> bool:
	return flags.get(n, false)


func set_flag(n: String, v: bool = true) -> void:
	flags[n] = v
	request_save()


func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x + CELL * 2.5) / CELL)), int(floor((p.z + CELL * 2.5) / CELL)))


func cell_center(c: int, r: int) -> Vector3:
	return Vector3((c - 2) * CELL, 0.0, (r - 2) * CELL)


## Detect controller brand ("playstation" | "xbox" | "nintendo") from device name or connected pad.
static func detect_pad_brand(dev_name: String = "") -> String:
	var nm := dev_name.strip_edges().to_lower()
	if nm == "":
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			nm = Input.get_joy_name(pads[0]).to_lower()
	if nm == "":
		return "playstation"
	if nm.contains("xbox") or nm.contains("xinput") or nm.contains("microsoft") or nm.contains("8bitdo"):
		return "xbox"
	if nm.contains("nintendo") or nm.contains("switch") or nm.contains("joy-con") or nm.contains("pro controller"):
		return "nintendo"
	if nm.contains("playstation") or nm.contains("dualsense") or nm.contains("dualshock") or nm.contains("sony") or nm.contains("ps5") or nm.contains("ps4") or nm.contains("ps3") or nm.contains("wireless controller"):
		return "playstation"
	return "xbox"


## Effective pad glyph brand respecting Settings ("auto" detects the plugged-in controller!).
func effective_pad_brand(device: int = -1) -> String:
	var gl := str(settings.get("glyphs", "auto"))
	if gl == "xbox":
		return "xbox"
	if gl == "nintendo":
		return "nintendo"
	if gl == "playstation" or gl == "ps5":
		return "playstation"
	var dn := Input.get_joy_name(device) if device >= 0 else pad_name
	return detect_pad_brand(dn)


## Text for a button, matching whatever the player last touched (and the real controller brand!).
func btn(action: String) -> String:
	var brand := effective_pad_brand()
	var pad := {
		"interact": "△", "jump": "✕", "roll": "○", "attack": "□", "item": "D-pad ↑ / R3",
		"aim": "L2", "fire": "R2", "sprint": "R1", "menu": "Options", "map": "Touchpad/Share",
		"recenter": "L1", "lock_on": "L1", "move": "Left stick", "camera": "Right stick", "confirm": "✕",
		"cancel": "○", "tab_prev": "L1", "tab_next": "R1", "nav": "D-pad", "skip": "○", "crouch": "R2", "nozzle": "D-pad ↓", "spout": "R1", "item_prev": "D-pad ←", "item_next": "D-pad →",
	}
	if brand == "xbox":
		pad = {
			"interact": "Y", "jump": "A", "roll": "B", "attack": "X", "item": "D-pad ↑ / RS",
			"aim": "LT", "fire": "RT", "sprint": "RB", "menu": "Menu", "map": "View",
			"recenter": "LB", "lock_on": "LB", "move": "Left stick", "camera": "Right stick", "confirm": "A",
			"cancel": "B", "tab_prev": "LB", "tab_next": "RB", "nav": "D-pad", "skip": "B", "crouch": "RT", "nozzle": "D-pad ↓", "spout": "RB", "item_prev": "D-pad ←", "item_next": "D-pad →",
		}
	elif brand == "nintendo":
		pad = {
			"interact": "X", "jump": "B", "roll": "A", "attack": "Y", "item": "D-pad ↑ / RS",
			"aim": "ZL", "fire": "ZR", "sprint": "R", "menu": "+", "map": "-",
			"recenter": "L", "lock_on": "L", "move": "Left stick", "camera": "Right stick", "confirm": "B",
			"cancel": "A", "tab_prev": "L", "tab_next": "R", "nav": "D-pad", "skip": "A", "crouch": "ZR", "nozzle": "D-pad ↓", "spout": "R", "item_prev": "D-pad ←", "item_next": "D-pad →",
		}
	var keys := {
		"interact": "E", "jump": "Space", "roll": "Ctrl", "attack": "Left Click", "item": "Q",
		"aim": "Right Click", "fire": "Left Click", "sprint": "Shift", "menu": "Tab", "map": "M",
		"recenter": "R", "lock_on": "R / Middle Click", "move": "WASD", "camera": "Mouse", "confirm": "Space",
		"cancel": "Esc / Backspace", "tab_prev": "Q", "tab_next": "E", "nav": "Arrows", "skip": "Backspace", "crouch": "C", "nozzle": "X", "spout": "Q", "item_prev": "1", "item_next": "3",
	}
	var gl: String = str(settings.get("glyphs", "auto"))
	var use_pad := using_pad
	if gl == "keyboard":
		use_pad = false
	elif gl == "ps5":
		use_pad = true
	var d: Dictionary = pad if use_pad else keys
	return "[" + str(d.get(action, action)) + "]"


## Replace {interact}, {jump}... in a string with button names.
func fmt(text: String) -> String:
	var out := text
	for a in ["interact", "jump", "roll", "attack", "item", "aim", "fire", "sprint", "menu", "map", "recenter", "lock_on", "move", "camera", "confirm", "cancel", "tab_prev", "tab_next", "nav", "skip", "crouch", "nozzle", "spout", "item_prev", "item_next"]:
		out = out.replace("{" + a + "}", btn(a))
	if out.contains("{"):
		out = out.replace("{cur}", CURRENCY_NAME).replace("{Cur}", CURRENCY_NAME.capitalize()).replace("{cur1}", CURRENCY_ONE)
	return out


## "30 rubies" / "1 ruby"
func cur(n: int) -> String:
	return "%d %s" % [n, CURRENCY_ONE if n == 1 else CURRENCY_NAME]


# ------------------------------------------------------------------ dialog

## lines: Array of [speaker, text]
func say(lines: Array) -> void:
	lock()
	await hud.run_dialog(lines)
	unlock()


func ask(speaker: String, question: String, options: Array) -> int:
	lock()
	var r: int = await hud.run_choice(speaker, fmt(question), options)
	unlock()
	return r


## Controller rumble: no-op unless playing on a pad with the "rumble" setting on.
func rumble(weak: float, strong: float, dur: float) -> void:
	if not using_pad or not bool(settings.get("rumble", true)):
		return
	for j in Input.get_connected_joypads():
		Input.start_joy_vibration(j, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), dur)


func give_item(id: String, announce: bool = true) -> void:
	if id in items:
		return
	items.append(id)
	if slot_item == "" and id in SLOTTABLE:
		slot_item = id
	if id == "bow":
		arrows = maxi(arrows, 20)
	if id == "bombs":
		bombs = maxi(bombs, 10)
	stats_changed.emit()
	request_save()
	if announce and hud:
		Music.stinger("item_get")
		rumble(0.5, 0.25, 0.35)
		await say([["★ New item!", "You got " + ITEMS[id][0] + "!\n" + fmt(ITEMS[id][1])]])


func add_glass(n: int) -> void:
	glass = maxi(0, glass + n)
	stats_changed.emit()


func add_arrows(n: int) -> void:
	arrows = clampi(arrows + n, 0, max_arrows)
	stats_changed.emit()


func add_bombs(n: int) -> void:
	bombs = clampi(bombs + n, 0, max_bombs)
	stats_changed.emit()


func add_container() -> void:
	max_gems += 1
	health = max_gems * 2
	stats_changed.emit()


func heal(halves: int) -> void:
	health = mini(max_gems * 2, health + halves)
	stats_changed.emit()


func damage(halves: int, from: Vector3 = Vector3.INF) -> void:
	if player == null or player.invuln > 0.0 or player.iframe > 0.0 or health <= 0:
		return
	halves = load("res://scripts/ship_upgrades.gd").hull_reduce(halves)   # Ironbound Hull
	if halves <= 0:
		return
	health = maxi(0, health - halves)
	player.on_damaged(from)
	stats_changed.emit()
	if health <= 0:
		_faint()


## Couch co-op (coop agent): the player body an enemy at `pos` goes for:
## P1 or the nearest playing helper (coop_helper.gd, group "coop_helper").
## Solo (nobody joined) this is always `player`, so nothing changes.
func target_near(pos: Vector3):
	if player == null:
		return player
	var hs: Array = get_tree().get_nodes_in_group("coop_helper")
	if hs.is_empty():
		return player
	var best = player
	var bd: float = player.global_position.distance_squared_to(pos)
	for h in hs:
		if not is_instance_valid(h) or str(h.get("mode")) != "play":
			continue
		var d: float = (h as Node3D).global_position.distance_squared_to(pos)
		if d < bd:
			bd = d
			best = h
	return best


## Hurt whichever body `who` is: P1 -> damage(), a co-op helper -> its hurt().
func damage_body(who, halves: int, from: Vector3 = Vector3.INF) -> void:
	if who != null and who != player and is_instance_valid(who) and who.has_method("hurt"):
		who.hurt(halves, from)
	else:
		damage(halves, from)


# ---------------------------------------------------------- gentle overworld
# No fall, drowning or hazard damage in the overworld (a "Whoops!" respawn
# instead); the dungeons (Thornwood / Galecrag / Embermaw Keeps, the Moonwell
# Orrery, the Gloam Citadel and their boss arenas) keep their Classic rules.

const _KEEP_BOX_MIN := Vector3(-75.0, -22.0, -275.0)   # a dungeon's interior, in its local space
const _KEEP_BOX_MAX := Vector3(75.0, 110.0, 45.0)
const _CITADEL_R := 42.0       # the risen Gloam Citadel: courts + Storm Arena


## True when `pos` (default: Wren) is inside a dungeon. The Keeps and the Orrery
## float high above the sea, so a box around each interior is exact enough.
func in_dungeon(pos: Vector3 = Vector3.INF) -> bool:
	if not pos.is_finite():
		if player == null or not is_instance_valid(player):
			return false
		pos = (player as Node3D).global_position
	if main == null or not is_instance_valid(main):
		return false
	var w = main.get("world")
	if w == null or not is_instance_valid(w) or not (w is Node):
		return false
	var ds: Array = [w.get("thornwood"), w.get("galecrag"), w.get("embermaw"), (w as Node).get_node_or_null("Orrery")]
	for d in ds:
		if d == null or not is_instance_valid(d) or not (d is Node3D) or not (d as Node3D).is_inside_tree():
			continue
		var lp: Vector3 = (d as Node3D).to_local(pos)
		if lp.x > _KEEP_BOX_MIN.x and lp.x < _KEEP_BOX_MAX.x and lp.y > _KEEP_BOX_MIN.y and lp.y < _KEEP_BOX_MAX.y and lp.z > _KEEP_BOX_MIN.z and lp.z < _KEEP_BOX_MAX.z:
			return true
	if flag("citadel_up"):
		var c = (w as Node).get_node_or_null("Citadel")
		if c is Node3D and (c as Node3D).is_inside_tree():
			var cp: Vector3 = (c as Node3D).global_position
			if Vector2(pos.x - cp.x, pos.z - cp.z).length() < _CITADEL_R and pos.y > -6.0:
				return true
	return false


## A world hazard (lava, a nasty fall) touched Wren. In a dungeon it hurts as
## before; in the overworld it never hurts: a "Whoops!" poof back to safety.
## Returns true when it did the Whoops (the caller should then stop).
func hazard(halves: int, from: Vector3 = Vector3.INF) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if in_dungeon():
		damage(halves, from)
		return false
	if player.has_method("whoops"):
		player.whoops()
		return true
	return false


func _faint() -> void:
	if preload("res://scripts/combat_fx.gd").try_fairy():   # combat agent: a carried fairy revives her
		return
	if player.in_boat:
		health = max_gems * 2
		stats_changed.emit()
		hud.toast("Old Rudder: OI! No fainting on my deck! ...Here, have a biscuit.")
		return
	lock()
	Music.stinger("faint")
	await hud.fade(1.0, 0.6)
	player.respawn()
	health = max_gems * 2
	stamina = max_stamina
	stats_changed.emit()
	await hud.fade(0.0, 0.6)
	hud.toast("You fainted... but you're back on your feet.")
	unlock()


## Fixed order for cycling the item slot (tools first, then keepsakes).
const CYCLE_ORDER := ["telescope", "grapple", "bombs", "icerod", "spout", "conch", "tidelantern", "compass", "squall", "pebble", "receipt", "portrait"]


## Owned, slottable items in cycle order.
func cycle_items() -> Array:
	var out: Array = []
	for id in CYCLE_ORDER:
		if id in items and id in SLOTTABLE:
			out.append(id)
	for id in SLOTTABLE:
		if id in items and not id in out:
			out.append(id)
	return out


## Why cycling is blocked right now ("" = free to cycle).
func cycle_blocked() -> String:
	if lock_count > 0 or player == null or not is_instance_valid(player):
		return "busy"
	if player.aiming or player.telescope:
		return "aiming"
	var tree := get_tree()
	if not tree.get_nodes_in_group("held_bomb").is_empty() or not tree.get_nodes_in_group("grapple_shot").is_empty():
		return "in use"
	if Input.is_action_pressed("item"):
		return "in use"
	return ""


## Step the item slot by +1 / -1 through cycle_items(). Returns true if it changed.
func cycle_slot(step: int) -> bool:
	var list := cycle_items()
	if list.size() < 2:
		return false
	var i := list.find(slot_item)
	if i < 0:
		i = 0 if step > 0 else 1
	slot_item = str(list[(i + step + list.size()) % list.size()])
	stats_changed.emit()
	request_save()
	return true


func use_item(id: String) -> void:
	match id:
		"telescope":
			player.toggle_telescope()
		"pebble":
			hud.toast("You admire the pebble. It's a good pebble.")
		"receipt":
			hud.toast("TOLL RECEIPT: 5 {cur}. Item: 'Standing'. Thank you for your patronage.")
		"portrait":
			hud.toast("You look at the portrait. The portrait looks back. Mostly at your nose.")
		"grapple":
			load("res://scripts/grapple.gd").fire()
		"squall":
			load("res://scripts/keep_galecrag.gd").squall_hint()
		"bombs":
			load("res://scripts/bomb.gd").use()
		"compass":
			load("res://scripts/keep_thornwood.gd").compass_hint()
		"icerod":
			load("res://scripts/icerod.gd").fire()
		"spout":
			pass   # waterpack.gd reads the held button itself
		"conch":
			load("res://scripts/side_conch.gd").use()
		"tidelantern":
			load("res://scripts/tide_lantern.gd").use()
		"sky_whistle":
			load("res://scripts/sky_biplane.gd").whistle_summon()
		_:
			hud.toast("Nothing in your item slot. Pick one in the menu " + btn("menu"))


# ------------------------------------------------------------------ input map

func _setup_input() -> void:
	_act("move_left", [_k(KEY_A), _ja(JOY_AXIS_LEFT_X, -1.0)])
	_act("move_right", [_k(KEY_D), _ja(JOY_AXIS_LEFT_X, 1.0)])
	_act("move_forward", [_k(KEY_W), _ja(JOY_AXIS_LEFT_Y, -1.0)])
	_act("move_back", [_k(KEY_S), _ja(JOY_AXIS_LEFT_Y, 1.0)])
	_act("cam_left", [_k(KEY_LEFT), _ja(JOY_AXIS_RIGHT_X, -1.0)])
	_act("cam_right", [_k(KEY_RIGHT), _ja(JOY_AXIS_RIGHT_X, 1.0)])
	_act("cam_up", [_k(KEY_UP), _ja(JOY_AXIS_RIGHT_Y, -1.0)])
	_act("cam_down", [_k(KEY_DOWN), _ja(JOY_AXIS_RIGHT_Y, 1.0)])
	_act("jump", [_k(KEY_SPACE), _jb(JOY_BUTTON_A)])
	_act("roll", [_k(KEY_CTRL), _jb(JOY_BUTTON_B)])
	# crouch (backflip / long jump / ground pound): C, mouse back button, R2 (R2 fires only while aiming or locked on)
	_act("crouch", [_k(KEY_C), _mb(MOUSE_BUTTON_XBUTTON1), _ja(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	_act("nozzle", [_k(KEY_X), _jb(JOY_BUTTON_DPAD_DOWN)])
	# hold to fire Spout's nozzle (only while Spout is the slotted item; R1 sprint moves to L3 then)
	_act("spout", [_k(KEY_Q), _k(KEY_F), _mb(MOUSE_BUTTON_XBUTTON2), _jb(JOY_BUTTON_RIGHT_SHOULDER)])
	_act("attack", [_mb(MOUSE_BUTTON_LEFT), _jb(JOY_BUTTON_X)])
	_act("interact", [_k(KEY_E), _jb(JOY_BUTTON_Y)])
	_act("sprint", [_k(KEY_SHIFT), _jb(JOY_BUTTON_RIGHT_SHOULDER), _jb(JOY_BUTTON_LEFT_STICK)])
	_act("aim", [_mb(MOUSE_BUTTON_RIGHT), _ja(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.3)
	_act("fire", [_ja(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	_act("item", [_k(KEY_Q), _k(KEY_F), _jb(JOY_BUTTON_DPAD_UP), _jb(JOY_BUTTON_RIGHT_STICK)])
	# lock-on (Z-target). With nothing to lock onto it recenters the camera.
	_act("lock_on", [_k(KEY_R), _mb(MOUSE_BUTTON_MIDDLE), _jb(JOY_BUTTON_LEFT_SHOULDER)])
	_act("recenter", [_k(KEY_R), _mb(MOUSE_BUTTON_MIDDLE), _jb(JOY_BUTTON_LEFT_SHOULDER)])
	_act("menu", [_k(KEY_TAB), _k(KEY_I), _k(KEY_ESCAPE), _jb(JOY_BUTTON_START)])
	_act("map", [_k(KEY_M), _jb(JOY_BUTTON_BACK), _jb(JOY_BUTTON_TOUCHPAD)])
	_act("confirm", [_k(KEY_SPACE), _k(KEY_ENTER), _k(KEY_E), _mb(MOUSE_BUTTON_LEFT), _jb(JOY_BUTTON_A)])
	_act("cancel", [_k(KEY_BACKSPACE), _jb(JOY_BUTTON_B)])
	_act("nav_up", [_k(KEY_W), _k(KEY_UP), _jb(JOY_BUTTON_DPAD_UP), _ja(JOY_AXIS_LEFT_Y, -1.0)], 0.5)
	_act("nav_down", [_k(KEY_S), _k(KEY_DOWN), _jb(JOY_BUTTON_DPAD_DOWN), _ja(JOY_AXIS_LEFT_Y, 1.0)], 0.5)
	_act("nav_left", [_k(KEY_A), _k(KEY_LEFT), _jb(JOY_BUTTON_DPAD_LEFT), _ja(JOY_AXIS_LEFT_X, -1.0)], 0.5)
	_act("nav_right", [_k(KEY_D), _k(KEY_RIGHT), _jb(JOY_BUTTON_DPAD_RIGHT), _ja(JOY_AXIS_LEFT_X, 1.0)], 0.5)
	# pause-menu tabs (Q / E, L1 / R1)
	_act("tab_prev", [_k(KEY_Q), _k(KEY_PAGEUP), _jb(JOY_BUTTON_LEFT_SHOULDER)])
	_act("tab_next", [_k(KEY_E), _k(KEY_PAGEDOWN), _jb(JOY_BUTTON_RIGHT_SHOULDER)])
	# cycle the item slot (d-pad left/right, 1 / 3, [ / ], mouse wheel)
	_act("item_prev", [_k(KEY_1), _k(KEY_BRACKETLEFT), _mb(MOUSE_BUTTON_WHEEL_UP), _jb(JOY_BUTTON_DPAD_LEFT)])
	_act("item_next", [_k(KEY_3), _k(KEY_BRACKETRIGHT), _mb(MOUSE_BUTTON_WHEEL_DOWN), _jb(JOY_BUTTON_DPAD_RIGHT)])


func _act(action: String, events: Array, deadzone: float = 0.25) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, deadzone)
	for e in events:
		InputMap.action_add_event(action, e)


func _k(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.device = -1
	return e


func _mb(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.device = -1
	return e


func _jb(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.device = -1
	return e


func _ja(axis: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	e.device = -1
	return e


# ------------------------------------------------------------------ settings

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var ver: int = int(cfg.get_value("settings", "settings_ver", 1))
		for k in settings.keys():
			settings[k] = cfg.get_value("settings", k, settings[k])
		if ver < 2:
			# settings from before fullscreen became the default: switch it on once
			settings["fullscreen"] = true
			settings["settings_ver"] = 2
		if not cfg.has_section_key("settings", "gfx"):
			settings["gfx"] = default_gfx()
	else:
		settings["gfx"] = default_gfx()
	apply_settings()


## High, or Medium on integrated graphics.
func default_gfx() -> String:
	var n := RenderingServer.get_video_adapter_name().to_lower()
	for k in ["intel", "uhd", "iris", "arc(tm) 1", "radeon(tm) graphics", "vega", "adreno", "mali"]:
		if n.contains(k):
			return "medium"
	return "high"


## Graphics preset + vsync. Safe to call any time; touches the world only once
## main.gd has built its sun / environment.
func apply_gfx() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var q := str(settings.get("gfx", "high"))
	var vp := get_tree().root
	vp.content_scale_factor = clampf(float(settings.get("ui_scale", 1.0)), 0.8, 1.2)
	vp.msaa_3d = Viewport.MSAA_DISABLED if q == "low" else Viewport.MSAA_2X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == "low" else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == "low" else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.75 if q == "low" else 1.0
	RenderingServer.directional_shadow_atlas_set_size(1024 if q == "low" else (2048 if q == "medium" else 4096), true)
	if not "--perf" in OS.get_cmdline_user_args():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(settings.get("vsync", true)) else DisplayServer.VSYNC_DISABLED)
	if main == null or not is_instance_valid(main):
		return
	var sun = main.get("sun")
	if sun is DirectionalLight3D:
		if not sun.has_meta("gfx_dist"):
			sun.set_meta("gfx_dist", sun.directional_shadow_max_distance)
		var d0: float = float(sun.get_meta("gfx_dist"))
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == "low" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 40.0 if q == "low" else d0
	var env = main.get("env")
	if env is Environment:
		env.glow_enabled = q != "low"


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	cfg.save(SETTINGS_PATH)


func apply_settings() -> void:
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "SFX")
		AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings["master_vol"]), 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(float(settings["sfx_vol"]), 0.0001)))
	var mi := AudioServer.get_bus_index("Music")
	if mi != -1:
		AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(float(settings["music_vol"]), 0.0001)))
	if DisplayServer.get_name() != "headless":
		var fs: bool = settings["fullscreen"]
		if OS.get_cmdline_user_args().size() > 0:
			fs = false   # screenshot tours / test runs stay windowed
		var mode := DisplayServer.window_get_mode()
		var is_fs := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if fs != is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
	apply_gfx()


# ------------------------------------------------------------------ save / load

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_PATH + ".bak")


# Runs: every new adventure saves to its own file next to the first one
# (save.json, save_<unix time>.json). Older runs are never deleted; the title's
# Load Runs screen lists the newest few. SAVE_PATH is the run being played.

## SAVE_PATH without its run number or extension, e.g. "save".
func _run_base() -> String:
	var b := SAVE_PATH.get_file().get_basename()
	var us := b.rfind("_")
	return b.substr(0, us) if us > 0 and b.substr(us + 1).is_valid_int() else b


## The most recent runs that still load, newest first: [{path, time, data}].
func recent_runs(limit: int = 3) -> Array:
	var dir := SAVE_PATH.get_base_dir()
	var base := _run_base()
	var times := {}
	for f in DirAccess.get_files_at(dir):
		var main_f := f.trim_suffix(".bak").trim_suffix(".tmp")
		if not main_f.ends_with(".json"):
			continue
		var nm := main_f.get_basename()
		if nm != base and not (nm.begins_with(base + "_") and nm.substr(base.length() + 1).is_valid_int()):
			continue
		var path := dir.path_join(main_f)
		times[path] = maxi(int(times.get(path, 0)), int(FileAccess.get_modified_time(dir.path_join(f))))
	var paths: Array = times.keys()
	paths.sort_custom(func(a: String, b: String) -> bool:
		return int(times[a]) > int(times[b]) or (int(times[a]) == int(times[b]) and a > b))
	var out: Array = []
	for path: String in paths:
		if out.size() >= limit:
			break
		var d := _read_save(path)
		if not d.is_empty():
			out.append({"path": path, "time": int(times[path]), "data": d})
	return out


## Point SAVE_PATH at an unused file, so a new adventure replaces nothing.
func start_fresh_run() -> void:
	var dir := SAVE_PATH.get_base_dir()
	var base := _run_base()
	SAVE_PATH = dir.path_join(base + ".json")
	var stamp := int(Time.get_unix_time_from_system())
	while has_save():
		SAVE_PATH = dir.path_join("%s_%d.json" % [base, stamp])
		stamp += 1


func request_save() -> void:
	_save_dirty = true


func _tick_save(delta: float) -> void:
	if not save_enabled or not started:
		return
	_save_cd -= delta
	_autosave_t += delta
	if _autosave_t > 45.0:
		_save_dirty = true
	# wait for a settled calm (see CALM_HOLD): saving sooner would write the
	# older calm moment and drop the dirty mark, losing what just happened
	if not _save_dirty or _save_cd > 0.0 or _mid_beat() or _calm_held < CALM_HOLD:
		return
	if player == null or not is_instance_valid(player):
		return
	save_game()


## A save never records half a story beat. Mid-beat (a cutscene, a dialog, a
## locked moment: Reset island, Quit or the window closing over one) it writes
## the last calm moment instead, so the beat replays from its start and flags,
## objective and world always agree. Otherwise it writes the live state.
## _calm only takes a moment once calm has lasted CALM_HOLD, and the autosave
## waits for the same, so neither keeps a short unlocked gap a beat might have
## between two of its parts. checkpoint = the caller vouches that this moment
## is complete (a beat's own end, e.g. the ending's save).
const CALM_HOLD := 1.0
var _calm_held := 0.0


func save_game(checkpoint: bool = false) -> void:
	if not save_enabled or not started or player == null or not is_instance_valid(player):
		return
	_save_dirty = false
	_save_cd = 2.0
	_autosave_t = 0.0
	var d: Dictionary
	var mid := _mid_beat()
	if checkpoint or _calm.is_empty() or not mid:
		d = _save_dict()
		if checkpoint or (not mid and _calm_held >= CALM_HOLD):
			_calm = d.duplicate(true)
	else:
		d = _calm.duplicate(true)
	_write_save_atomic(JSON.stringify(d, "\t"))


## An activity that holds the lock while the player plays (house decorating)
## vouches that this moment is complete: a later save, quit or window close
## keeps it even though the activity is still going.
func checkpoint() -> void:
	if save_enabled and started and not pending_continue and player != null and is_instance_valid(player):
		_calm = _save_dict().duplicate(true)


## True while a story beat is half done (its bookkeeping may not be finished).
func _mid_beat() -> bool:
	if lock_count > 0:
		return true
	if player != null and is_instance_valid(player) and str(player.state) == "cutscene":
		return true
	if hud != null and is_instance_valid(hud) and bool(hud.get("dialog_active")):
		return true
	return load("res://scripts/cine.gd").active()


## Keep _calm = the latest moment that has been calm for CALM_HOLD. Time in
## the pause menu counts too: a race won and then Menu > Quit straight away
## keeps the prize.
func _tick_calm(delta: float) -> void:
	if not save_enabled or not started or pending_continue or player == null or not is_instance_valid(player) or _mid_beat():
		_calm_held = 0.0
		return
	_calm_held += delta
	_calm_t -= delta
	if _calm_held < CALM_HOLD or _calm_t > 0.0:
		return
	_calm_t = 0.1
	_calm = _save_dict().duplicate(true)


func _save_dict() -> Dictionary:
	var vis: Array = []
	for k in visited.keys():
		vis.append("%d,%d" % [k.x, k.y])
	var in_boat: bool = player.in_boat
	var pos: Vector3 = player.last_safe
	# last_safe is only updated on foot; a save made while sailing from the start
	# would store (0,0,0) (inside Gullhaven's hill). Use somewhere sane instead.
	if not pos.is_finite() or pos == Vector3.ZERO:
		pos = player.global_position if player.global_position.is_finite() else Vector3.ZERO
	var d := {
		"version": 1,
		"flags": flags,
		"items": Array(items),
		"slot_item": slot_item,
		"max_gems": max_gems,
		"health": health,
		"glass": glass,
		"arrows": arrows,
		"max_arrows": max_arrows,
		"bombs": bombs,
		"max_bombs": max_bombs,
		"sail_level": sail_level,
		"objective": objective,
		"visited": vis,
		"pos": [pos.x, pos.y, pos.z],
		"in_boat": in_boat,
		"boat_unlocked": boat != null and is_instance_valid(boat) and boat.unlocked,
	}
	d["horses"] = load("res://scripts/horse.gd").save_all(get_tree())
	d["horse_with"] = horse_with
	var coop_d: Dictionary = load("res://scripts/coop.gd").save_data()   # couch co-op roster (coop agent)
	if not coop_d.is_empty():
		d["coop"] = coop_d
	if boat != null and is_instance_valid(boat):
		d["boat_pos"] = [boat.global_position.x, 0.0, boat.global_position.z]
		d["boat_yaw"] = boat.rotation.y
	return d


## Crash-safe save: write save.json.tmp, check it parses, keep the previous good
## save as save.json.bak, then swap the new file in. A power cut mid-write leaves
## either the old save or the .bak, never only a half-written save.json.
func _write_save_atomic(txt: String) -> bool:
	var tmp := SAVE_PATH + ".tmp"
	var bak := SAVE_PATH + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("save: can't open %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(txt)
	f.flush()
	f.close()
	if _parse_save_file(tmp).is_empty():
		push_warning("save: temp save didn't verify; keeping the old save")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	var g_main := ProjectSettings.globalize_path(SAVE_PATH)
	var g_bak := ProjectSettings.globalize_path(bak)
	if FileAccess.file_exists(SAVE_PATH):
		if not _parse_save_file(SAVE_PATH).is_empty():
			if FileAccess.file_exists(bak):
				DirAccess.remove_absolute(g_bak)
			DirAccess.rename_absolute(g_main, g_bak)
		else:
			DirAccess.remove_absolute(g_main)   # damaged: don't let it replace a good .bak
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), g_main)
	if err != OK:
		push_warning("save: rename failed (%s)" % error_string(err))
		return false
	return true


## {} if the file is missing, unreadable, not JSON, or not a save dictionary.
func _parse_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and (parsed as Dictionary).has("version"):
		return parsed
	return {}


## The newest save that parses: save.json, else the .bak backup, else a .tmp
## left by an interrupted save.
func _read_save(save_path: String = "") -> Dictionary:
	var main_path := save_path if save_path != "" else SAVE_PATH
	for path in [main_path, main_path + ".bak", main_path + ".tmp"]:
		var d := _parse_save_file(path)
		if not d.is_empty():
			if path != main_path:
				push_warning("save: %s was missing or damaged; loaded %s instead" % [main_path, path])
			return d
	return {}


## Delete the save and its backup/temp copies (tests, "new game" tools).
func delete_save() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# Typed reads for Continue: an old or hand-edited save may lack keys or hold the
# wrong types; fall back to the default rather than crash or soft-lock.
static func _sv_dict(d: Dictionary, k: String) -> Dictionary:
	var v = d.get(k, {})
	return v if v is Dictionary else {}


static func _sv_arr(d: Dictionary, k: String) -> Array:
	var v = d.get(k, [])
	return v if v is Array else []


static func _sv_int(d: Dictionary, k: String, def: int) -> int:
	var v = d.get(k, def)
	return int(v) if (v is int or v is float) else def


static func _sv_vec(v) -> Vector3:
	if v is Array and (v as Array).size() == 3:
		var a: Array = v
		if (a[0] is int or a[0] is float) and (a[1] is int or a[1] is float) and (a[2] is int or a[2] is float):
			var r := Vector3(float(a[0]), float(a[1]), float(a[2]))
			if r.is_finite() and absf(r.x) < 5000.0 and absf(r.z) < 5000.0 and r.y > -50.0 and r.y < 2000.0:
				return r
	return Vector3.INF


## Title screen "Continue": load the save into Game, then rebuild the world so
## everything built in _ready() sees the restored flags.
func continue_game() -> bool:
	var d := _read_save()
	if d.is_empty():
		return false
	flags = _sv_dict(d, "flags")
	items.clear()
	for it in _sv_arr(d, "items"):
		if not str(it) in items:
			items.append(str(it))
	slot_item = str(d.get("slot_item", ""))
	if slot_item != "" and not slot_item in items:
		slot_item = ""
	max_gems = clampi(_sv_int(d, "max_gems", 5), 1, 40)
	health = clampi(_sv_int(d, "health", max_gems * 2), 1, max_gems * 2)
	glass = maxi(0, _sv_int(d, "glass", 0))
	max_arrows = maxi(1, _sv_int(d, "max_arrows", 30))
	arrows = clampi(_sv_int(d, "arrows", 0), 0, max_arrows)
	max_bombs = maxi(1, _sv_int(d, "max_bombs", 20))
	bombs = clampi(_sv_int(d, "bombs", 0), 0, max_bombs)
	sail_level = maxi(0, _sv_int(d, "sail_level", 0))
	objective = str(d.get("objective", ""))
	visited.clear()
	for s in _sv_arr(d, "visited"):
		var parts := str(s).split(",")
		if parts.size() == 2:
			visited[Vector2i(int(parts[0]), int(parts[1]))] = true
	horses = _sv_dict(d, "horses")
	horse_with = str(d.get("horse_with", ""))
	stamina = max_stamina
	exhausted = false
	load("res://scripts/cine.gd").abort()   # a cutscene mid-way (e.g. Reset island from its dialog) ends with this world
	lock_count = 0
	_calm = {}
	_save_data = d
	pending_continue = true
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")
	return true


## Pause menu "Reset island" (island_reset.gd): save, then reload this run with
## Wren at Old Rudder's helm just off the nearest island. Before the boat is
## hers she wakes at the home spawn instead. False if there is nothing to save.
var resetting := false


func reset_island() -> bool:
	if not save_enabled or not started or player == null or not is_instance_valid(player):
		return false
	var p3 := player as Node3D
	var sp: Array = load("res://scripts/island_reset.gd").spot(p3.global_position, p3.get_world_3d().direct_space_state)
	save_game()
	var d := _read_save()
	if d.is_empty():
		return false
	var sail: bool = bool(d.get("boat_unlocked", false))
	d["in_boat"] = sail
	d["pos"] = [0.0, 0.0, 0.0]   # = the home spawn (finish_continue)
	if sail:
		var at: Vector3 = sp[0]
		d["boat_pos"] = [at.x, 0.0, at.z]
		d["boat_yaw"] = float(sp[1])
	if not _write_save_atomic(JSON.stringify(d, "\t")):
		return false
	Engine.time_scale = 1.0
	clear_buffer()
	resetting = continue_game()
	return resetting


## Called by the HUD (deferred) after the reloaded scene is built.
func finish_continue() -> void:
	pending_continue = false
	started = true
	var d := _save_data
	if boat and is_instance_valid(boat):
		boat.unlocked = bool(d.get("boat_unlocked", false))
	# world fix-ups for story beats that are built unconditionally
	if flag("rook_taken") and main and main.home:
		var h = main.home
		for n in ["rook", "bird"]:
			if n in h and h.get(n) != null and is_instance_valid(h.get(n)):
				h.get(n).queue_free()
				h.set(n, null)
		if "oona" in h and h.oona:
			h.oona.position = Vector3(55, 1.0, 8.5)
	set_objective(objective)
	var p := _sv_vec(d.get("pos"))
	var bp := _sv_vec(d.get("boat_pos"))
	var yaw_v = d.get("boat_yaw", 0.0)
	var yaw: float = float(yaw_v) if (yaw_v is float or yaw_v is int) else 0.0
	if not is_finite(yaw):
		yaw = 0.0
	if bool(d.get("in_boat", false)) and boat and bp.is_finite():
		boat.global_position = Vector3(bp.x, 0.0, bp.z)
		boat.rotation.y = wrapf(yaw, -PI, PI)
		boat.board()
		if resetting:
			player.last_safe = main.home.spawn_point()
	elif player:
		# no usable position (old save, or (0,0,0) from a save made while sailing) -> home spawn
		if not p.is_finite() or p == Vector3.ZERO:
			p = main.home.spawn_point() if main and main.home else player.global_position
		player.global_position = p + Vector3(0, 0.3, 0)
		player.last_safe = player.global_position
		if bp.is_finite() and boat:
			boat.global_position = Vector3(bp.x, 0.0, bp.z)
			boat.rotation.y = wrapf(yaw, -PI, PI)
	load("res://scripts/horse.gd").restore_all(get_tree())
	if rig:
		rig.snap()
	stats_changed.emit()
	unlock_time = now() + 0.3
	hud.toast("Island reset!" if resetting else "Welcome back, Wren!")
	_calm = _save_dict().duplicate(true)   # the loaded moment is calm (before any "keep co-op players?" ask)
	load("res://scripts/coop.gd").seed_from_save(d)   # couch co-op: the saved roster (coop agent)
	if has_meta("coop_carry"):   # couch co-op: "Keep your co-op players?"
		if resetting:
			load("res://scripts/coop.gd").restore_carry()   # same sitting: everyone stays
		else:
			load("res://scripts/coop.gd").offer_carry()
	resetting = false


func new_game() -> void:
	_calm = {}
	if save_enabled:
		start_fresh_run()
	started = true
	request_save()


## Pause menu "Quit to title" / post-credits "Return to title": put every
## game-state var back to its declared default (settings, save path and pad
## info are kept), then rebuild the world. hud._ready() opens the title.
const _KEEP_ON_RESET := ["settings", "SAVE_PATH", "save_enabled", "using_pad", "pad_name", "pad_known",
	"_music_applied", "_held", "_press_ms", "_press_frame"]


func reset_for_title() -> void:
	save_game()
	load("res://scripts/cine.gd").abort()   # no cutscene outlives the world
	var fresh: Node = get_script().new()
	for pr in get_script().get_script_property_list():
		var nm: String = pr["name"]
		if not (int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) or nm in _KEEP_ON_RESET:
			continue
		var cur = get(nm)
		var def = fresh.get(nm)
		if cur is Array and def is Array:
			cur.clear()
			cur.append_array(def)
		elif cur is Dictionary and def is Dictionary:
			cur.clear()
			cur.merge(def.duplicate(true))
		elif typeof(cur) == typeof(def) or def == null or cur == null:
			set(nm, def)
	fresh.free()
	clear_buffer()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")


## Register where an island sits so its name card pops up only when Wren is close.
func add_island_spot(island_name: String, pos: Vector3, radius: float) -> void:
	island_spots[island_name] = [Vector3(pos.x, 0.0, pos.z), radius]
