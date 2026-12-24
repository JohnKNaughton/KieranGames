extends Node
## Shard of Eternity: scene-owned game state & isolated InputMap registration
## (lives under scenes/shard_of_eternity.tscn; never touches Goober Lagoon's Game autoload).

signal state_changed
signal inventory_changed
signal selected_item_changed(item_id: String)
signal narrate_requested(speaker: String, text: String, duration: float)
signal narrate_anchor_updated(world_pos: Vector3, has_anchor: bool)
signal input_mode_changed(mode: String)
signal sun_sight_triggered(origin: Vector3)
signal camera_shake_requested(intensity: float)
signal rune_placed(count: int)
signal portal_opened
signal chapter_change_requested(target_chapter: int)
signal finale_triggered
signal player_died
signal game_reset
signal zone_entered(zone_title: String, zone_sub: String)
signal boss_status_changed(active: bool, bname: String, bhp: float, bmax: float)
signal hit_feedback_requested(kind: String)
signal dialogue_opened(speaker: String, text: String, options: Array, world_pos: Vector3)
signal dialogue_closed

const MAX_HEALTH := 100.0
const MAX_MAGIC := 100.0
const SUN_SIGHT_COST := 24.0
const SUN_SIGHT_DURATION := 8.0

const ITEMS := {
	"hearth_bread": {
		"name": "Hearth Bread",
		"short": "Bread",
		"glyph": "B",
		"color": Color(0.84, 0.65, 0.36),
		"consumable": true,
		"desc": "A crusty loaf spared from the stone curse. Restores 35 Health.",
	},
	"hearth_tonic": {
		"name": "Hearth Tonic",
		"short": "Tonic",
		"glyph": "T",
		"color": Color(0.86, 0.32, 0.38),
		"consumable": true,
		"desc": "Warm crimson alchemy brewed by Aldric. Restores 65 Health and 50 Magic.",
	},
	"whetstone": {
		"name": "Runed Whetstone",
		"short": "Whetstone",
		"glyph": "W",
		"color": Color(0.68, 0.82, 0.94),
		"consumable": true,
		"desc": "Blacksmith Torin's silver honing stone. Use to permanently sharpen your blade (+8 Damage).",
	},
	"bronze_gnomon": {
		"name": "Bronze Sun-Pointer",
		"short": "Pointer",
		"glyph": "P",
		"color": Color(0.82, 0.62, 0.28),
		"consumable": false,
		"desc": "The missing bronze gnomon from Solmere's ancient Sun-Dial.",
	},
	"mooncap": {
		"name": "Mooncap Mushroom",
		"short": "Mooncap",
		"glyph": "M",
		"color": Color(0.46, 0.56, 0.96),
		"consumable": false,
		"desc": "A luminescent indigo toadstool gathered beside the misty brook.",
	},
	"sun_herb": {
		"name": "Golden Sun-Herb",
		"short": "Sun-Herb",
		"glyph": "H",
		"color": Color(0.95, 0.80, 0.28),
		"consumable": false,
		"desc": "A rare golden sprig humming with lingering warmth of the Sun Mask.",
	},
	"sun_dew_elixir": {
		"name": "Sun-Dew Elixir",
		"short": "Elixir",
		"glyph": "E",
		"color": Color(0.98, 0.86, 0.42),
		"consumable": false,
		"desc": "Radiant golden draught capable of shattering the Petrification Curse.",
	},
	"rune_dawn": {
		"name": "Rune of Dawn",
		"short": "Dawn",
		"glyph": "I",
		"color": Color(0.96, 0.74, 0.32),
		"consumable": false,
		"desc": "First Resonant Rune, recovered from Solmere's ancient Sun-Dial.",
	},
	"rune_iron": {
		"name": "Rune of Iron",
		"short": "Iron",
		"glyph": "II",
		"color": Color(0.66, 0.78, 0.94),
		"consumable": false,
		"desc": "Second Resonant Rune, claimed from the Haunted Watchtower.",
	},
	"rune_light": {
		"name": "Rune of Light",
		"short": "Light",
		"glyph": "III",
		"color": Color(0.82, 0.62, 1.0),
		"consumable": false,
		"desc": "Third Resonant Rune, gifted by Aldric the Un-Petrified Wizard.",
	},
	"tide_crystal": {
		"name": "Crystal of Tides",
		"short": "Tide Gem",
		"glyph": "C",
		"color": Color(0.32, 0.94, 0.86),
		"consumable": false,
		"desc": "Recovered from the Moon-Mirror Pool of the Blighted Marshes.",
	},
	"tide_shard": {
		"name": "Tide-Shard of Eternity",
		"short": "Tide-Shard",
		"glyph": "S2",
		"color": Color(0.45, 0.96, 1.0),
		"consumable": false,
		"desc": "Second fallen fragment of the celestial Mask, reclaimed from Morgrim the Dredge King!",
	},
	"star_ore": {
		"name": "Raw Star-Ore",
		"short": "Star-Ore",
		"glyph": "O",
		"color": Color(1.0, 0.72, 0.28),
		"consumable": false,
		"desc": "Glowing meteoric iron mined in Khaz-Durn's western crystal vein.",
	},
	"bellows_coal": {
		"name": "Ember-Heart Coal",
		"short": "Coal",
		"glyph": "K",
		"color": Color(0.98, 0.40, 0.16),
		"consumable": false,
		"desc": "White-hot volcanic coal capable of firing the Great Sun-Anvil.",
	},
	"ember_key": {
		"name": "Runed Ember Key",
		"short": "Ember Key",
		"glyph": "EK",
		"color": Color(1.0, 0.58, 0.20),
		"consumable": false,
		"desc": "Freshly forged key that unseals the Obsidian Sanctum Gate of Khaz-Durn.",
	},
	"ember_shard": {
		"name": "Ember-Shard of Eternity",
		"short": "Ember-Shard",
		"glyph": "S3",
		"color": Color(1.0, 0.56, 0.18),
		"consumable": false,
		"desc": "Third fragment of the celestial Mask, wrested from Ignis-Vex the Molten Warden!",
	},
	"frost_prism": {
		"name": "Sun-Prism Crystal",
		"short": "Sun-Prism",
		"glyph": "PR",
		"color": Color(0.60, 0.94, 1.0),
		"consumable": false,
		"desc": "A thawed solar lens tuned to shatter the Glacier Gate atop Boreas Spire.",
	},
	"frost_shard": {
		"name": "Frost-Shard of Eternity",
		"short": "Frost-Shard",
		"glyph": "S4",
		"color": Color(0.66, 0.90, 1.0),
		"consumable": false,
		"desc": "Fourth fragment of the celestial Mask, claimed from Valkor the Frost Sovereign!",
	},
	"bog_mirror_key": {
		"name": "Bog-Witch's Silver Key",
		"short": "Silver Key",
		"glyph": "SK",
		"color": Color(0.42, 0.96, 0.86),
		"consumable": false,
		"desc": "Dropped by Hydra-Maw. Unseals the Flooded Crypt's Sun-Forged Shield reliquary.",
	},
	"wyrm_core": {
		"name": "Pyroclast's Core Crystal",
		"short": "Wyrm Core",
		"glyph": "WC",
		"color": Color(1.0, 0.50, 0.16),
		"consumable": false,
		"desc": "Dropped by Pyroclast the Magma Wyrm. Cracks open the Meteoric Star-Ore Vein.",
	},
	"tuning_fork": {
		"name": "Frozen Tuning Fork",
		"short": "Tuning Fork",
		"glyph": "TF",
		"color": Color(0.66, 0.96, 1.0),
		"consumable": false,
		"desc": "Dropped by Skadi-Fang the Glacier Chimera. Rings the Wind Echo Stone at the Ice Organ.",
	},
	"solaris_prism": {
		"name": "Solaris Prism Key",
		"short": "Solaris Key",
		"glyph": "SP",
		"color": Color(1.0, 0.86, 0.36),
		"consumable": false,
		"desc": "Dropped by Seraph-Umbra the Eclipse Griffin. Empowers Sun-Sight across the High Castle.",
	},
}

const SAVE_PATH := "user://soe_save.json"

var audio: Node = null

var current_chapter: int = 1
var max_unlocked_chapter: int = 1
var max_health: float = MAX_HEALTH
var health: float = MAX_HEALTH
var max_magic: float = MAX_MAGIC
var magic: float = MAX_MAGIC
var coins: int = 0
var upgrades: Dictionary = {}
var in_dungeon: bool = false
var active_dungeon_name: String = ""
var dungeon_return_pos: Vector3 = Vector3.ZERO
var has_shard: bool = false
var weapon_tier: int = 0
var blade_sharpened: bool = false
var has_sun_amulet: bool = false
var has_sun_shield: bool = false
var has_golem_ring: bool = false
var has_frostfire_lantern: bool = false
var has_aegis_boreas: bool = false
var inventory: Array[String] = []
var selected_item_id: String = ""
var placed_runes: Array[String] = []
var flags: Dictionary = {}
var lore_seen: Dictionary = {}
var zones_seen: Dictionary = {}
var puzzles_solved: Dictionary = {}
var spriggans_defeated: int = 0
var wishes_made: int = 0
var crates_smashed: int = 0
var braziers_lit: int = 0
var marsh_braziers_lit: int = 0
var forge_braziers_lit: int = 0
var frost_beacons_lit: int = 0
var lore_scrolls_found: int = 0
var play_time_sec: float = 0.0
var boss_active: bool = false
var boss_name: String = ""
var boss_hp: float = 0.0
var boss_max_hp: float = 1.0
var last_narrate_world_pos: Vector3 = Vector3.ZERO
var has_narrate_anchor: bool = false
var _pending_anchor_pos: Vector3 = Vector3.ZERO
var _has_pending_anchor: bool = false

var sun_sight_timer: float = 0.0
var speed_blessing_timer: float = 0.0
var bell_stun_timer: float = 0.0
var input_mode: String = "kbm"
var controller_name: String = ""
var is_paused: bool = false
var dialogue_menu_open: bool = false
var in_title_screen: bool = true
var finale_shown: bool = false
var is_dead: bool = false
var current_objective: String = "Investigate the glowing crater ahead."
var loaded_player_pos: Vector3 = Vector3.ZERO
var has_loaded_pos: bool = false
var _prox_cooldowns: Dictionary = {}


func _ready() -> void:
	add_to_group("soe_state")
	ensure_input_actions()
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads := Input.get_connected_joypads()
	if pads.size() > 0:
		controller_name = Input.get_joy_name(pads[0])
	var g := get_node_or_null("/root/Game")
	if g != null and bool(g.get("using_pad")):
		input_mode = "gamepad"


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


static func ensure_input_actions() -> void:
	_bind_action("soe_forward", 0.18, [KEY_W, KEY_UP], [], [JOY_AXIS_LEFT_Y, -1.0])
	_bind_action("soe_back", 0.18, [KEY_S, KEY_DOWN], [], [JOY_AXIS_LEFT_Y, 1.0])
	_bind_action("soe_left", 0.18, [KEY_A, KEY_LEFT], [], [JOY_AXIS_LEFT_X, -1.0])
	_bind_action("soe_right", 0.18, [KEY_D, KEY_RIGHT], [], [JOY_AXIS_LEFT_X, 1.0])
	_bind_action("soe_interact", 0.2, [KEY_E], [JOY_BUTTON_A], [])
	_bind_action("soe_attack", 0.2, [KEY_F], [JOY_BUTTON_X], [])
	_bind_action("soe_block", 0.2, [KEY_SHIFT, KEY_B], [JOY_BUTTON_LEFT_SHOULDER], [JOY_AXIS_TRIGGER_LEFT, 1.0])
	_bind_action("soe_sun_sight", 0.2, [KEY_Q], [JOY_BUTTON_Y], [])
	_bind_action("soe_hop", 0.2, [KEY_SPACE], [JOY_BUTTON_B], [])
	_bind_action("soe_dodge", 0.2, [KEY_C], [], [])
	_bind_action("soe_lock", 0.2, [KEY_V], [JOY_BUTTON_LEFT_STICK], [])
	_bind_action("soe_inv_prev", 0.2, [], [JOY_BUTTON_DPAD_LEFT], [])
	_bind_action("soe_inv_next", 0.2, [], [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER], [])
	_bind_action("soe_inv_use", 0.2, [], [JOY_BUTTON_DPAD_UP], [])
	_bind_action("soe_recenter", 0.2, [KEY_R], [JOY_BUTTON_RIGHT_STICK], [])
	_bind_action("soe_journal", 0.2, [KEY_M], [JOY_BUTTON_BACK], [])
	_bind_action("soe_gear", 0.2, [KEY_G], [], [])
	_bind_action("soe_pause", 0.2, [KEY_ESCAPE], [JOY_BUTTON_START], [])


static func _bind_action(action: String, deadzone: float, keys: Array, buttons: Array, axis_pair: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, deadzone)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(k)
		InputMap.action_add_event(action, ev)
	for b in buttons:
		var evb := InputEventJoypadButton.new()
		evb.button_index = int(b)
		evb.pressed = true
		InputMap.action_add_event(action, evb)
	if axis_pair.size() == 2:
		var evm := InputEventJoypadMotion.new()
		evm.axis = int(axis_pair[0])
		evm.axis_value = float(axis_pair[1])
		InputMap.action_add_event(action, evm)


func _process(delta: float) -> void:
	if in_title_screen or is_paused or is_dead:
		return
	play_time_sec += delta
	if has_shard and magic < max_magic:
		magic = min(max_magic, magic + delta * get_magic_regen_rate())
		state_changed.emit()
	if bool(flags.get("dungeon_relic_2", false)) and health < max_health and health > 0.0:
		health = min(max_health, health + delta * 1.6)
		state_changed.emit()
	if sun_sight_timer > 0.0:
		sun_sight_timer = max(0.0, sun_sight_timer - delta)
		if sun_sight_timer == 0.0 and audio != null:
			audio.set_sun_sight_active(false)
	if speed_blessing_timer > 0.0:
		speed_blessing_timer = max(0.0, speed_blessing_timer - delta)
		if speed_blessing_timer == 0.0:
			state_changed.emit()
	if bell_stun_timer > 0.0:
		bell_stun_timer = max(0.0, bell_stun_timer - delta)
	if not _prox_cooldowns.is_empty():
		for k in _prox_cooldowns.keys():
			var rem: float = float(_prox_cooldowns[k]) - delta
			if rem <= 0.0:
				_prox_cooldowns.erase(k)
			else:
				_prox_cooldowns[k] = rem


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		controller_name = Input.get_joy_name(device)
	else:
		var pads := Input.get_connected_joypads()
		controller_name = Input.get_joy_name(pads[0]) if pads.size() > 0 else ""
	state_changed.emit()


func get_pad_brand() -> String:
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("effective_pad_brand"):
		return str(g.call("effective_pad_brand"))
	var nm := controller_name.to_lower()
	if nm == "":
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			nm = Input.get_joy_name(pads[0]).to_lower()
	if nm.contains("xbox") or nm.contains("xinput") or nm.contains("microsoft"):
		return "xbox"
	if nm.contains("nintendo") or nm.contains("switch") or nm.contains("pro controller"):
		return "nintendo"
	if nm == "" or nm.contains("playstation") or nm.contains("dualsense") or nm.contains("dualshock") or nm.contains("sony") or nm.contains("ps5") or nm.contains("ps4") or nm.contains("wireless controller"):
		return "playstation"
	return "xbox"


func get_pad_label() -> String:
	var b := get_pad_brand()
	return "Xbox Controller" if b == "xbox" else ("Nintendo Controller" if b == "nintendo" else "PlayStation Controller")


func pad_btn(action: String) -> String:
	var b := get_pad_brand()
	if b == "xbox":
		return {"interact": "A", "attack": "X", "block": "LB / LT", "sun_sight": "Y", "dodge": "B", "cancel": "B", "use": "D-Pad ↑", "map": "View"}.get(action, action)
	if b == "nintendo":
		return {"interact": "B", "attack": "Y", "block": "L / ZL", "sun_sight": "X", "dodge": "A", "cancel": "A", "use": "D-Pad ↑", "map": "-"}.get(action, action)
	return {"interact": "✕ Cross", "attack": "□ Square", "block": "L1 / L2", "sun_sight": "△ Triangle", "dodge": "○ Circle", "cancel": "○ Circle", "use": "D-Pad ↑", "map": "Share"}.get(action, action)


func set_input_mode(mode: String) -> void:
	if mode != input_mode:
		input_mode = mode
		input_mode_changed.emit(mode)
		state_changed.emit()


func is_gamepad_connected() -> bool:
	return Input.get_connected_joypads().size() > 0


func play_sfx(nm: String, vol: float = 0.90, jitter: float = 0.04) -> void:
	if audio != null:
		audio.play_sfx(nm, vol, jitter)


func play_voice(clip_id: String, vol: float = 1.12, pitch: float = 1.0) -> bool:
	if audio != null and audio.has_method("play_voice"):
		return bool(audio.call("play_voice", clip_id, vol, pitch))
	return false


func play_bark(clip_id: String, vol: float = 0.88, pitch: float = 1.0, jitter: float = 0.05) -> bool:
	if audio != null and audio.has_method("play_bark"):
		return bool(audio.call("play_bark", clip_id, vol, pitch, jitter))
	return false


func play_bark_random(clip_ids: Array, vol: float = 0.88, pitch: float = 1.0, jitter: float = 0.06) -> bool:
	if audio != null and audio.has_method("play_bark_random"):
		return bool(audio.call("play_bark_random", clip_ids, vol, pitch, jitter))
	return false


func stop_voice() -> void:
	if audio != null and audio.has_method("stop_voice"):
		audio.call("stop_voice")


func is_voice_playing() -> bool:
	if audio != null and audio.has_method("is_voice_playing"):
		return bool(audio.call("is_voice_playing"))
	return false


## Speak an era-accented NPC or Boss voice line out loud & show side-docked subtitle!
func speak(text: String, speaker: String, voice_id: String, duration: float = 8.0, world_pos: Vector3 = Vector3(99999.0, 99999.0, 99999.0), pitch: float = 1.0) -> void:
	if voice_id != "":
		play_voice(voice_id, 1.18 if voice_id.begins_with("boss_") else 1.12, pitch)
	narrate(text, speaker, duration, world_pos)


## Automatically hail the player out loud when they walk near a major NPC!
func try_proximity_greeting(npc_id: String, npc_pos: Vector3, player_pos: Vector3, radius: float, speaker: String, line: String, voice_id: String, cooldown: float = 42.0) -> bool:
	if in_title_screen or is_paused or is_dead or dialogue_menu_open or boss_active:
		return false
	if _prox_cooldowns.has(npc_id) or is_voice_playing():
		return false
	var dist := Vector2(player_pos.x - npc_pos.x, player_pos.z - npc_pos.z).length()
	if dist > radius:
		return false
	_prox_cooldowns[npc_id] = cooldown
	speak(line, speaker, voice_id, 7.2, npc_pos + Vector3(0.0, 1.9, 0.0))
	return true


## Open side-docked interactive RPG dialogue options with spoken voice lines for a major NPC!
func open_npc_dialogue(speaker: String, opening_text: String, opening_voice_id: String, options: Array, world_pos: Vector3) -> void:
	dialogue_menu_open = true
	last_narrate_world_pos = world_pos
	has_narrate_anchor = true
	narrate_anchor_updated.emit(last_narrate_world_pos, true)
	if opening_voice_id != "":
		play_voice(opening_voice_id, 1.14)
	dialogue_opened.emit(speaker, opening_text, options, world_pos)


func close_npc_dialogue() -> void:
	if not dialogue_menu_open:
		return
	dialogue_menu_open = false
	dialogue_closed.emit()


func shake_camera(intensity: float = 0.25) -> void:
	camera_shake_requested.emit(intensity)


func rumble(weak: float = 0.25, strong: float = 0.45, duration: float = 0.16) -> void:
	for dev in Input.get_connected_joypads():
		Input.start_joy_vibration(dev, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)


func set_next_narrate_anchor(world_pos: Vector3) -> void:
	_pending_anchor_pos = world_pos
	_has_pending_anchor = true


func narrate(text: String, speaker: String = "Narrator", duration: float = 6.5, world_pos: Vector3 = Vector3(99999.0, 99999.0, 99999.0)) -> void:
	if world_pos.x < 90000.0:
		last_narrate_world_pos = world_pos
		has_narrate_anchor = true
	elif _has_pending_anchor:
		last_narrate_world_pos = _pending_anchor_pos
		has_narrate_anchor = true
	else:
		has_narrate_anchor = false
	_has_pending_anchor = false
	narrate_anchor_updated.emit(last_narrate_world_pos, has_narrate_anchor)
	narrate_requested.emit(speaker, text, duration)


func is_victory_party() -> bool:
	return bool(flags.get("mask_reforged", false))


func activate_victory_party() -> void:
	flags["mask_reforged"] = true
	max_unlocked_chapter = 5
	if audio != null and audio.has_method("set_victory_party"):
		audio.call("set_victory_party", true)
	refresh_objective()
	save_progress()
	state_changed.emit()


func is_chapter_unlocked(ch: int) -> bool:
	return ch <= max_unlocked_chapter


func request_chapter_travel(target_chapter: int, via_portal: bool = false) -> void:
	var dest := clampi(target_chapter, 1, 5)
	if via_portal:
		max_unlocked_chapter = maxi(max_unlocked_chapter, dest)
	elif dest > max_unlocked_chapter:
		play_sfx("shield_block", 0.72)
		narrate("That Realm is still sealed! Journey through the earlier Realm's Gate to unlock Chapter %d." % dest, "Narrator", 5.0)
		return
	current_chapter = dest
	in_dungeon = false
	active_dungeon_name = ""
	has_loaded_pos = false
	dialogue_menu_open = false
	dialogue_closed.emit()
	_prox_cooldowns.clear()
	boss_active = false
	boss_status_changed.emit(false, "", 0.0, 1.0)
	if current_chapter >= 2:
		if not has_shard:
			has_shard = true
		if weapon_tier < 1:
			weapon_tier = 1
	refresh_objective()
	save_progress()
	chapter_change_requested.emit(current_chapter)
	state_changed.emit()


func get_shard_count() -> int:
	var c := 0
	if has_shard:
		c += 1
	if bool(flags.get("tide_shard_claimed", false)) or has_item("tide_shard"):
		c += 1
	if bool(flags.get("ember_shard_claimed", false)) or has_item("ember_shard"):
		c += 1
	if bool(flags.get("frost_shard_claimed", false)) or has_item("frost_shard"):
		c += 1
	return c


func record_puzzle_solved(puzzle_id: String) -> void:
	if puzzles_solved.has(puzzle_id):
		return
	puzzles_solved[puzzle_id] = true
	save_progress()
	state_changed.emit()


func _recalc_max_health() -> void:
	var upg_hp := 0.0
	if has_upgrade("upg_ch1_hp"):
		upg_hp += 25.0
	if has_upgrade("upg_ch3_armor"):
		upg_hp += 35.0
	if has_upgrade("upg_ch4_armor"):
		upg_hp += 40.0
	if has_upgrade("upg_ch5_hp"):
		upg_hp += 50.0
	if bool(flags.get("dungeon_relic_2", false)):
		upg_hp += 35.0
	if bool(flags.get("dungeon_relic_4", false)):
		upg_hp += 30.0
	if bool(flags.get("dungeon_relic_5", false)):
		upg_hp += 40.0
	max_health = MAX_HEALTH + (25.0 if has_sun_amulet else 0.0) + (35.0 if has_golem_ring else 0.0) + (30.0 if bool(flags.get("crown_crest_found", false)) else 0.0) + upg_hp
	max_magic = MAX_MAGIC + (25.0 if has_upgrade("upg_ch2_mana") else 0.0) + (25.0 if bool(flags.get("dungeon_relic_5", false)) else 0.0)


func has_upgrade(uid: String) -> bool:
	return bool(upgrades.get(uid, false))


func get_upgrade_count() -> int:
	var c := 0
	for k in upgrades.keys():
		if bool(upgrades[k]):
			c += 1
	return c


func get_dungeons_cleared_count() -> int:
	var c := 0
	for ch in range(1, 6):
		if bool(flags.get("dungeon_cleared_%d" % ch, false)):
			c += 1
	return c


func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	state_changed.emit()
	return true


func purchase_upgrade(uid: String, cost: int, title: String, desc: String) -> bool:
	if has_upgrade(uid):
		narrate("%s is already forged into Rowan's gear!" % title, "Narrator", 4.0)
		return false
	if not spend_coins(cost):
		narrate("Not enough Gold! %s requires %d Gold (you carry %d Gold). Smash crates, slay foes, or plunder Side-Quest Dungeons!" % [title, cost, coins], "Narrator", 5.2)
		play_sfx("ui_click", 0.7)
		return false
	upgrades[uid] = true
	_recalc_max_health()
	if uid in ["upg_ch1_hp", "upg_ch3_armor", "upg_ch4_armor", "upg_ch5_hp"]:
		health = max_health
	if uid == "upg_ch2_mana":
		magic = max_magic
	play_sfx("anvil_strike", 0.92)
	play_sfx("unpetrify", 0.72)
	shake_camera(0.24)
	hit_feedback_requested.emit("heal")
	save_progress()
	state_changed.emit()
	narrate("UPGRADE FORGED: %s! %s" % [title, desc], "Narrator", 7.0)
	return true


func grant_dungeon_relic(ch: int, relic_id: String, title: String, desc: String) -> void:
	flags["dungeon_cleared_%d" % ch] = true
	flags[relic_id] = true
	_recalc_max_health()
	health = max_health
	magic = max_magic
	play_sfx("unpetrify", 0.96)
	play_sfx("portal_open", 0.76)
	shake_camera(0.36)
	rumble(0.48, 0.76, 0.36)
	hit_feedback_requested.emit("parry")
	save_progress()
	state_changed.emit()
	narrate("SIDE-QUEST DUNGEON CLEARED! Claimed %s — %s" % [title, desc], "Narrator", 8.5)


func get_damage_reduction_mult() -> float:
	var m := 0.75 if has_aegis_boreas else 1.0
	if has_upgrade("upg_ch3_armor"):
		m *= 0.90
	if has_upgrade("upg_ch4_armor"):
		m *= 0.90
	return m


func get_move_speed_mult() -> float:
	var m := 1.20 if bool(flags.get("tide_cloak_found", false)) else 1.0
	if has_upgrade("upg_ch1_speed"):
		m *= 1.12
	if has_upgrade("upg_ch3_dodge"):
		m *= 1.10
	if has_upgrade("upg_ch5_parry"):
		m *= 1.12
	if bool(flags.get("dungeon_relic_4", false)):
		m *= 1.15
	return minf(m, 1.65)


func get_parry_window_bonus() -> float:
	var b := 0.0
	if has_upgrade("upg_ch2_parry"):
		b += 0.16
	if has_upgrade("upg_ch5_parry"):
		b += 0.20
	return b


func get_parry_window_total() -> float:
	return 0.34 + (0.10 if has_sun_shield else 0.0) + (0.08 if bool(flags.get("woodland_charm_found", false)) else 0.0) + get_parry_window_bonus()


func get_magic_regen_rate() -> float:
	return 5.6 + (3.2 if has_sun_amulet else 0.0) + (3.5 if bool(flags.get("ember_vial_found", false)) else 0.0) + (4.5 if has_upgrade("upg_ch2_mana") else 0.0)


func notify_causality(title: String, detail: String) -> void:
	zone_entered.emit(title, detail)


func get_dodge_cooldown() -> float:
	var cd := 0.40 if bool(has_golem_ring) else 0.62
	if has_upgrade("upg_ch3_dodge"):
		cd -= 0.14
	if bool(flags.get("dungeon_relic_4", false)):
		cd -= 0.10
	return maxf(0.18, cd)


func get_sun_sight_cost() -> float:
	var c := SUN_SIGHT_COST - (6.0 if has_upgrade("upg_ch4_sight") else 0.0)
	return maxf(12.0, c)


func get_sun_sight_duration() -> float:
	var d := SUN_SIGHT_DURATION + (4.0 if bool(flags.get("ember_vial_found", false)) else 0.0) + (4.0 if has_upgrade("upg_ch4_sight") else 0.0)
	if bool(flags.get("dungeon_relic_5", false)):
		d *= 1.30
	return d


func get_combo_finisher_mult() -> float:
	return 1.50 if bool(flags.get("dungeon_relic_1", false)) else 1.35


func get_parry_counter_damage() -> float:
	return 30.0 if bool(flags.get("dungeon_relic_3", false)) else 0.0


func grant_crown_crest() -> void:
	if bool(flags.get("crown_crest_found", false)):
		return
	flags["crown_crest_found"] = true
	_recalc_max_health()
	health = max_health
	hit_feedback_requested.emit("heal")
	save_progress()
	state_changed.emit()


func grant_tide_cloak() -> void:
	if bool(flags.get("tide_cloak_found", false)):
		return
	flags["tide_cloak_found"] = true
	hit_feedback_requested.emit("heal")
	save_progress()
	state_changed.emit()


func grant_ember_vial() -> void:
	if bool(flags.get("ember_vial_found", false)):
		return
	flags["ember_vial_found"] = true
	magic = MAX_MAGIC
	hit_feedback_requested.emit("sun_sight")
	save_progress()
	state_changed.emit()


func grant_frostfire_edge() -> void:
	if bool(flags.get("frostfire_edge_found", false)):
		return
	flags["frostfire_edge_found"] = true
	hit_feedback_requested.emit("parry")
	save_progress()
	state_changed.emit()


func get_opt_in_hint_pair() -> Dictionary:
	if current_chapter == 1:
		if not bool(flags.get("sundial_solved", false)):
			return {"voice": "hint_ch1_sundial", "text": "Lumina whispers: 'Look near the southern courtyard stones for a gleaming bronze pointer missing from the Village Sun-Dial.'"}
		if not bool(flags.get("aldric_restored", false)):
			return {"voice": "hint_ch1_aldric", "text": "Lumina whispers: 'Wizard Aldric's cauldron awaits two living ingredients: a glowing blue Mooncap by the eastern brook and a Golden Sun-Herb near the western grove.'"}
		if not bool(flags.get("iron_rune_taken", false)):
			return {"voice": "hint_ch1_watch", "text": "Lumina whispers: 'The Haunted Watchtower lies far to the northwest. Watch for the Hollow Warden's bright flash and Sun-Parry [Shift] to break its armor!'"}
		if not bool(flags.get("standing_stones_solved", false)):
			return {"voice": "hint_ch1_stones", "text": "Lumina whispers: 'Inspect the carved bands on the three Singing Standing Stones in the east—strike them from fewest rings (shortest) to most rings (tallest).'"}
		return {"voice": "hint_ch1_gate", "text": "Lumina whispers: 'Slot all three Resonant Runes into the northern Sunstone Gate—or return later with relics from distant realms to open Solmere's sealed Moon-Grotto and Obsidian Vault!'"}
	if current_chapter == 2:
		if not bool(flags.get("hydra_defeated", false)):
			return {"voice": "hint_ch2_hydra", "text": "Lumina whispers: 'A giant Bog Leviathan prowls the southern bayou—parry its lunges to claim the Silver Key for the eastern Flooded Crypt!'"}
		if not bool(flags.get("mirrors_solved", false)):
			return {"voice": "hint_ch2_mirrors", "text": "Lumina whispers: 'At the western Moon-Mirror Pool, rotate each obelisk until its silver beam runs straight down the etched floor channel into the central prism.'"}
		if not bool(flags.get("morgrim_defeated", false)):
			return {"voice": "hint_ch2_morgrim", "text": "Lumina whispers: 'Morgrim guards the northern Drowned Altar. Wait for the bright glint before his strike, press [Shift] to Sun-Parry, then unleash your combo!'"}
		return {"voice": "hint_ch2_gate", "text": "Lumina whispers: 'Claim the Tide-Shard and enter the Sunken Deep-Gate—and remember to bring the Ember-Shard back later to burn open the southeastern Briar Crypt!'"}
	if current_chapter == 3:
		if not bool(flags.get("sluice_solved", false)):
			return {"voice": "hint_ch3_sluice", "text": "Lumina whispers: 'Count the carved notches and molten bars on the three Foundry Sluice pillars: I (Iron, West) -> II (Copper, East) -> III (Gold, North).'"}
		if not bool(flags.get("pyroclast_defeated", false)):
			return {"voice": "hint_ch3_pyroclast", "text": "Lumina whispers: 'Pyroclast the Magma Wyrm guards the western crystal cavern—defeat it to shatter the shell around the Meteoric Star-Ore!'"}
		if not bool(flags.get("solaris_forged", false)):
			return {"voice": "hint_ch3_anvil", "text": "Lumina whispers: 'Bring both Raw Star-Ore (West) and Ember-Heart Coal (East) to the Great Sun-Anvil in the center to forge the Solaris Runeblade & Ember Key!'"}
		if not bool(flags.get("forge_riddle_solved", false)):
			return {"voice": "hint_ch3_riddle", "text": "Lumina whispers: 'In the northwestern Hall of Elements, read the 4 rising relief plinths from shortest to tallest: Stone -> Tide -> Ember -> Gale.'"}
		return {"voice": "hint_ch3_gate", "text": "Lumina whispers: 'Unlock the northern Obsidian Vault Gate with the Ember Key—and return later with Chapter IV's Frostfire Lantern to cool the southeastern Magma-Glass Vault!'"}
	if current_chapter == 4:
		if not bool(flags.get("star_clock_solved", false)):
			return {"voice": "hint_ch4_clock", "text": "Lumina whispers: 'Look up at the three glowing Celestial Arch Beacons around the Observatory rim—rotate each Star-Clock pillar until its orb points straight at its matching symbol (Sol=Dawn, Luna=Midnight, Stella=Dusk)!'"}
		if not bool(flags.get("skadi_defeated", false)):
			return {"voice": "hint_ch4_skadi", "text": "Lumina whispers: 'Skadi-Fang the Glacier Chimera prowls the eastern ice basin—vanquish it to claim the Frozen Tuning Fork for the western Ice Organ!'"}
		if not bool(flags.get("chime_organ_solved", false)):
			return {"voice": "hint_ch4_organ", "text": "Lumina whispers: 'Follow the stepped crystal melody heights on the canyon wall (or ring the Wind Echo Stone): Pipe I (tallest) -> Pipe IV (shortest) -> Pipe III -> Pipe II!'"}
		return {"voice": "hint_ch4_gate", "text": "Lumina whispers: 'Focus your Sun-Prism Crystal on the northern Glacier Gate, parry Valkor atop the Spire, and ascend to the High Castle!'"}
	if not bool(flags.get("seraph_defeated", false)):
		return {"voice": "hint_ch5_seraph", "text": "Lumina whispers: 'Seraph-Umbra, the Winged Eclipse Griffin, patrols the outer courtyard—defeat it to claim the Solaris Prism Key!'"}
	if int(state_shards_placed_safe()) < 4:
		return {"voice": "hint_ch5_shards", "text": "Lumina whispers: 'Follow the glowing golden floor conduits in the Celestial Nave to set all 4 Mask Shards onto their elemental pedestals!'"}
	if not bool(flags.get("eclipse_barrier_broken", false)):
		return {"voice": "hint_ch5_seals", "text": "Lumina whispers: 'In the West & East Transepts, pulse Sun-Sight [Q] whenever you stand before a violet Eclipse Mirror Seal to reveal and shatter it!'"}
	return {"voice": "hint_ch5_malakor", "text": "Lumina whispers: 'Wait for Malakor's bright flash, Sun-Parry [Shift] to break his eclipse armor, then strike true and Reforge the Mask!'"}


func get_opt_in_hint() -> String:
	return String(get_opt_in_hint_pair().get("text", ""))


func speak_opt_in_hint(speaker: String = "Lumina") -> void:
	var pair: Dictionary = get_opt_in_hint_pair()
	speak(String(pair.get("text", "")), speaker, String(pair.get("voice", "")), 9.5)


func state_shards_placed_safe() -> int:
	return int(flags.get("sanctuary_shards_placed", 0))


func grant_sun_shield() -> void:
	if has_sun_shield:
		return
	has_sun_shield = true
	flags["sun_shield_found"] = true
	hit_feedback_requested.emit("heal")
	save_progress()
	state_changed.emit()


func grant_golem_ring() -> void:
	if has_golem_ring:
		return
	has_golem_ring = true
	flags["golem_ring_found"] = true
	_recalc_max_health()
	health = max_health
	hit_feedback_requested.emit("heal")
	save_progress()
	state_changed.emit()


func grant_frostfire_lantern() -> void:
	if has_frostfire_lantern:
		return
	has_frostfire_lantern = true
	flags["frostfire_lantern_found"] = true
	hit_feedback_requested.emit("sun_sight")
	save_progress()
	state_changed.emit()


func grant_aegis_boreas() -> void:
	if has_aegis_boreas:
		return
	has_aegis_boreas = true
	flags["aegis_boreas_found"] = true
	health = max_health
	hit_feedback_requested.emit("heal")
	save_progress()
	state_changed.emit()


func set_objective(text: String) -> void:
	current_objective = text
	state_changed.emit()


func refresh_objective() -> void:
	if in_dungeon:
		if not bool(flags.get("dungeon_puzzle_%d" % current_chapter, false)):
			set_objective("Side-Quest Dungeon: Solve the chamber's environmental seal to raise the iron portcullis.")
		elif not is_victory_party() and not bool(flags.get("dungeon_boss_%d" % current_chapter, false)):
			set_objective("Side-Quest Dungeon: Defeat the Vault Guardian beyond the raised portcullis!")
		elif not bool(flags.get("dungeon_cleared_%d" % current_chapter, false)):
			set_objective("Side-Quest Dungeon: Claim the Relic Upgrade from the northern Vault Pedestal!")
		else:
			set_objective("Dungeon Cleared! Plunder any remaining chests and exit through the southern portal.")
		return
	if is_victory_party():
		if current_chapter == 1:
			set_objective("Festival of Solmere! Greet the living villagers, pet happy critters, or press [Esc] to visit any land.")
		elif current_chapter == 2:
			set_objective("Silver Bayou Lantern Festival! Pet restored marsh critters or press [Esc] to tour any land's party.")
		elif current_chapter == 3:
			set_objective("Khaz-Durn Grand Forge Feast! Toast with the dwarves, pet joyful critters, or press [Esc] to tour any land.")
		elif current_chapter == 4:
			set_objective("Boreas Starlight Carnival! Celebrate under clear skies, pet snow critters, or press [Esc] to tour any land.")
		else:
			set_objective("Coronation of the Eternal Sun! All 5 Realms rejoice — press [Esc] to visit any land's Festival!")
		return
	if current_chapter == 5:
		if bool(flags.get("mask_reforged", false)):
			set_objective("The Mask of Eternity is whole! Explore any Realm freely from the Menu.")
		elif bool(flags.get("malakor_defeated", false)):
			set_objective("Ascend to the Altar of Eternity and REFORGE THE MASK OF ETERNITY!")
		elif int(flags.get("sanctuary_shards_placed", 0)) < 4:
			set_objective("Place the 4 Mask Shards on the Sanctuary Pedestals (%d/4) & break the Eclipse Seals." % int(flags.get("sanctuary_shards_placed", 0)))
		elif not bool(flags.get("eclipse_barrier_broken", false)):
			set_objective("Use Sun-Sight [Q] to reveal & shatter both Eclipse Mirror Seals!")
		else:
			set_objective("Confront MALAKOR, THE ECLIPSE USURPER at the Altar of Eternity!")
		return
	if current_chapter == 4:
		if bool(flags.get("frost_shard_claimed", false)):
			set_objective("Ascend the radiant Golden Gate to Chapter V: The High Castle Sanctuary!")
		elif bool(flags.get("valkor_defeated", false)):
			set_objective("Claim the Frost-Shard of Eternity atop Boreas Spire!")
		elif bool(flags.get("glacier_gate_open", false)):
			set_objective("Confront Valkor, the Frost Sovereign atop Boreas Spire (North)!")
		else:
			set_objective("Align the Star-Clock, solve the Ice Chime Organ, and melt the Glacier Gate (%d/3 Beacons)." % frost_beacons_lit)
		return
	if current_chapter == 3:
		if bool(flags.get("ember_shard_claimed", false)):
			set_objective("Step through the Glacier Gate to Chapter IV: The Frozen Spire of Boreas!")
		elif bool(flags.get("ignis_defeated", false)):
			set_objective("Claim the Ember-Shard of Eternity in the Northern Foundry Sanctum!")
		elif bool(flags.get("forge_vault_open", false)):
			set_objective("Battle Ignis-Vex, the Molten Warden in the Northern Sanctum!")
		elif bool(flags.get("sluice_solved", false)):
			set_objective("Gather Star-Ore & Coal to forge the Runed Ember Key at the Great Sun-Anvil.")
		else:
			set_objective("Speak with Forgemaster Borin & solve the 3 Magma Sluice Valves to lower the bridge.")
		return
	if current_chapter == 2:
		if bool(flags.get("tide_shard_claimed", false)):
			set_objective("Step through the Sunken Deep-Gate to Chapter III: The Ember Forges!")
		elif bool(flags.get("morgrim_defeated", false)):
			set_objective("Claim the Tide-Shard of Eternity from the Drowned Altar!")
		elif bool(flags.get("mirrors_solved", false)):
			set_objective("Face Morgrim the Dredge King at the Drowned Altar (North)!")
		else:
			set_objective("Pierce the Blighted Marshes: align the Moon-Mirrors & kindle Marsh Braziers (%d/3)." % marsh_braziers_lit)
		return
	if flags.get("portal_open", false):
		set_objective("Step into the awakened Sunstone Portal to enter Chapter II!")
	elif placed_runes.size() >= 3:
		set_objective("Awaken the Sunstone Gate at the northern cliff.")
	elif not has_shard:
		set_objective("Examine the glowing Sun-Shard in the crater.")
	elif weapon_tier == 0:
		set_objective("Claim a blade near the homestead and explore Solmere.")
	else:
		var total_runes := placed_runes.size() + count_runes_in_inventory()
		if total_runes < 3:
			set_objective("Recover the 3 Resonant Runes (%d/3 found) and unlock the Sunstone Gate." % total_runes)
		else:
			set_objective("Bring all 3 Resonant Runes to the northern Sunstone Gate.")


func count_runes_in_inventory() -> int:
	var c := 0
	for id in ["rune_dawn", "rune_iron", "rune_light"]:
		if id in inventory:
			c += 1
	return c


func get_item_def(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})


func add_item(item_id: String) -> void:
	if not ITEMS.has(item_id):
		return
	inventory.append(item_id)
	inventory_changed.emit()
	refresh_objective()
	state_changed.emit()


func remove_item(item_id: String) -> bool:
	var idx := inventory.find(item_id)
	if idx == -1:
		return false
	inventory.remove_at(idx)
	if selected_item_id == item_id and not (item_id in inventory):
		selected_item_id = ""
		selected_item_changed.emit("")
	inventory_changed.emit()
	refresh_objective()
	state_changed.emit()
	return true


func has_item(item_id: String) -> bool:
	return item_id in inventory


func select_item(item_id: String) -> void:
	if item_id == selected_item_id:
		selected_item_id = ""
	elif item_id == "" or (item_id in inventory):
		selected_item_id = item_id
	selected_item_changed.emit(selected_item_id)
	state_changed.emit()


func cycle_inventory(step: int) -> void:
	if inventory.is_empty():
		select_item("")
		return
	play_sfx("ui_click")
	if selected_item_id == "":
		select_item(inventory[0] if step >= 0 else inventory[inventory.size() - 1])
		return
	var idx := inventory.find(selected_item_id)
	if idx == -1:
		select_item(inventory[0])
		return
	var next_idx := (idx + step) % inventory.size()
	if next_idx < 0:
		next_idx += inventory.size()
	selected_item_id = inventory[next_idx]
	selected_item_changed.emit(selected_item_id)
	state_changed.emit()


func use_item_on_self(item_id: String = "") -> bool:
	var target_id := item_id if item_id != "" else selected_item_id
	if target_id == "":
		for candidate in ["whetstone", "hearth_tonic", "hearth_bread"]:
			if has_item(candidate):
				target_id = candidate
				break
	if target_id == "" or not has_item(target_id):
		narrate("You pat your satchel, but find no restorative rations ready.", "Narrator", 3.5)
		return false
	if target_id == "whetstone":
		if weapon_tier == 0:
			narrate("Claim a sword first before honing it with Torin's Whetstone!", "Narrator", 4.5)
			return false
		remove_item("whetstone")
		blade_sharpened = true
		flags["blade_sharpened"] = true
		play_sfx("whetstone", 0.95)
		narrate("Sparks sing off steel! Rowan hones his blade razor-sharp with Torin's Runed Whetstone (+8 permanent attack damage!).", "Narrator", 6.5)
		state_changed.emit()
		return true
	if target_id == "hearth_bread":
		if health >= max_health - 1.0:
			narrate("You are already hale; best save the hearth bread for darker trails.", "Narrator", 4.0)
			return false
		remove_item("hearth_bread")
		heal(35.0)
		play_sfx("pickup")
		narrate("The warm hearth bread steadies your breath and restores your vigor.", "Narrator", 4.0)
		return true
	if target_id == "hearth_tonic":
		remove_item("hearth_tonic")
		heal(65.0)
		magic = min(max_magic, magic + 50.0)
		play_sfx("fountain")
		narrate("Aldric's crimson tonic burns sweetly down your throat, mending wound and spirit.", "Narrator", 4.5)
		state_changed.emit()
		return true
	var info := get_item_def(target_id)
	narrate("%s: %s" % [info.get("name", target_id), info.get("desc", "")], "Narrator", 5.0)
	return false


func add_coins(amount: int) -> void:
	coins += amount
	play_sfx("coin")
	state_changed.emit()


func spend_coin() -> bool:
	if coins <= 0:
		return false
	coins -= 1
	state_changed.emit()
	return true


func heal(amount: float) -> void:
	health = min(max_health, health + amount)
	hit_feedback_requested.emit("heal")
	state_changed.emit()


func restore_all() -> void:
	health = max_health
	magic = max_magic
	hit_feedback_requested.emit("heal")
	state_changed.emit()


func grant_sun_amulet() -> void:
	if has_sun_amulet:
		return
	has_sun_amulet = true
	_recalc_max_health()
	health = max_health
	magic = max_magic
	flags["sun_amulet_found"] = true
	hit_feedback_requested.emit("heal")
	save_progress()
	state_changed.emit()


func enter_zone(zone_id: String, title: String, subtitle: String) -> void:
	if zones_seen.has(zone_id):
		return
	zones_seen[zone_id] = true
	play_sfx("discovery_swell", 0.72, 0.02)
	zone_entered.emit(title, subtitle)


func update_boss(active: bool, bname: String, bhp: float, bmax: float) -> void:
	boss_active = active
	boss_name = bname
	boss_hp = bhp
	boss_max_hp = maxf(1.0, bmax)
	if audio != null and audio.has_method("set_boss_active"):
		audio.set_boss_active(active)
	boss_status_changed.emit(active, bname, bhp, bmax)


func trigger_parry_success() -> void:
	magic = min(max_magic, magic + 18.0)
	if bool(flags.get("dungeon_relic_3", false)):
		health = min(max_health, health + 12.0)
	play_sfx("parry_clang", 0.96, 0.03)
	shake_camera(0.22)
	rumble(0.45, 0.70, 0.20)
	hit_feedback_requested.emit("parry")
	state_changed.emit()


func grant_speed_blessing(dur: float = 35.0) -> void:
	speed_blessing_timer = maxf(speed_blessing_timer, dur)
	state_changed.emit()


func take_damage(amount: float, blocked: bool = false) -> void:
	if is_dead or in_title_screen:
		return
	var block_mult := 0.16 if has_sun_shield else 0.38
	var dmg := amount * (block_mult if blocked else 1.0) * get_damage_reduction_mult()
	health = max(0.0, health - dmg)
	play_sfx("shield_block" if blocked else "player_hurt")
	shake_camera(0.14 if blocked else 0.34)
	rumble(0.20 if blocked else 0.45, 0.35 if blocked else 0.78, 0.14 if blocked else 0.24)
	if not blocked:
		hit_feedback_requested.emit("hurt")
		if randf() < 0.76:
			play_bark_random(["rowan_hurt_1", "rowan_hurt_2", "rowan_hurt_3"], 0.84, 1.0, 0.06)
	state_changed.emit()
	if health <= 0.0:
		is_dead = true
		player_died.emit()
		narrate("Darkness claims Rowan... Yet the Sun-Shard's ember pulls you safely back to the realm entrance!", "Narrator", 5.0)


func trigger_sun_sight(origin: Vector3) -> bool:
	if not has_shard:
		narrate("You have no relic to pierce the mist yet. Inspect the glowing crater first.", "Narrator", 4.5)
		return false
	var cost := get_sun_sight_cost()
	if magic < cost:
		narrate("The Sun-Shard's glow is too dim. Wait a moment, drink from the Healing Spring, or visit the Fairy Ring.", "Narrator", 4.5)
		return false
	magic = max(0.0, magic - cost)
	sun_sight_timer = get_sun_sight_duration()
	play_sfx("sun_sight")
	rumble(0.28, 0.18, 0.22)
	hit_feedback_requested.emit("sun_sight")
	if audio != null:
		audio.set_sun_sight_active(true)
	sun_sight_triggered.emit(origin)
	state_changed.emit()
	return true


func get_weapon_damage() -> float:
	var base := 8.0
	if weapon_tier >= 3:
		base = 52.0
	elif weapon_tier == 2:
		base = 38.0
	elif weapon_tier == 1:
		base = 18.0
	var edge_bonus := 14.0 if bool(flags.get("frostfire_edge_found", false)) else 0.0
	var upg_dmg := 0.0
	if has_upgrade("upg_ch1_dmg"):
		upg_dmg += 8.0
	if has_upgrade("upg_ch2_dmg"):
		upg_dmg += 10.0
	if has_upgrade("upg_ch3_dmg"):
		upg_dmg += 14.0
	if has_upgrade("upg_ch4_dmg"):
		upg_dmg += 16.0
	if has_upgrade("upg_ch5_dmg"):
		upg_dmg += 22.0
	if bool(flags.get("dungeon_relic_1", false)):
		upg_dmg += 12.0
	if bool(flags.get("dungeon_relic_5", false)):
		upg_dmg += 25.0
	return base + (8.0 if blade_sharpened else 0.0) + edge_bonus + upg_dmg


func get_weapon_name() -> String:
	var suffix := ""
	if bool(flags.get("frostfire_edge_found", false)):
		suffix = " (+Frostfire)"
	elif blade_sharpened:
		suffix = " (+Honed)"
	if weapon_tier >= 3:
		return "Solaris Runeblade" + suffix
	if weapon_tier == 2:
		return "Kieran's Starlight Blade" + suffix
	if weapon_tier == 1:
		return "Rusted Practice Blade" + suffix
	return "Unarmed"


func place_rune(rune_id: String) -> bool:
	if rune_id in placed_runes or not has_item(rune_id):
		return false
	remove_item(rune_id)
	placed_runes.append(rune_id)
	play_sfx("rune_slot")
	shake_camera(0.28)
	rumble(0.40, 0.65, 0.28)
	rune_placed.emit(placed_runes.size())
	if placed_runes.size() >= 3:
		flags["portal_open"] = true
		play_sfx("portal_open")
		shake_camera(0.55)
		rumble(0.65, 0.95, 0.60)
		portal_opened.emit()
	refresh_objective()
	state_changed.emit()
	return true


func record_lore(key: String) -> void:
	lore_seen[key] = true
	state_changed.emit()


func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_progress() -> void:
	if in_title_screen:
		return
	var p_pos_arr: Array = []
	if in_dungeon:
		p_pos_arr = [dungeon_return_pos.x, maxf(0.25, dungeon_return_pos.y), dungeon_return_pos.z]
	else:
		var pl := get_tree().get_first_node_in_group("soe_player") as Node3D
		if pl != null and is_instance_valid(pl):
			var gp := pl.global_position
			p_pos_arr = [gp.x, gp.y, gp.z]
	var payload := {
		"current_chapter": current_chapter,
		"max_unlocked_chapter": max_unlocked_chapter,
		"player_pos": p_pos_arr,
		"coins": coins,
		"upgrades": upgrades,
		"has_shard": has_shard,
		"weapon_tier": weapon_tier,
		"blade_sharpened": blade_sharpened,
		"has_sun_amulet": has_sun_amulet,
		"has_sun_shield": has_sun_shield,
		"has_golem_ring": has_golem_ring,
		"has_frostfire_lantern": has_frostfire_lantern,
		"has_aegis_boreas": has_aegis_boreas,
		"inventory": inventory,
		"placed_runes": placed_runes,
		"flags": flags,
		"lore_seen": lore_seen,
		"puzzles_solved": puzzles_solved,
		"spriggans_defeated": spriggans_defeated,
		"wishes_made": wishes_made,
		"crates_smashed": crates_smashed,
		"braziers_lit": braziers_lit,
		"marsh_braziers_lit": marsh_braziers_lit,
		"forge_braziers_lit": forge_braziers_lit,
		"frost_beacons_lit": frost_beacons_lit,
		"lore_scrolls_found": lore_scrolls_found,
		"play_time_sec": play_time_sec,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload))
		f.close()


func load_progress() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	current_chapter = clampi(int(d.get("current_chapter", 1)), 1, 5)
	max_unlocked_chapter = clampi(int(d.get("max_unlocked_chapter", current_chapter)), 1, 5)
	coins = int(d.get("coins", 0))
	upgrades = (d.get("upgrades", {}) as Dictionary).duplicate()
	in_dungeon = false
	active_dungeon_name = ""
	has_shard = bool(d.get("has_shard", false))
	weapon_tier = int(d.get("weapon_tier", 0))
	blade_sharpened = bool(d.get("blade_sharpened", false))
	has_sun_amulet = bool(d.get("has_sun_amulet", false))
	has_sun_shield = bool(d.get("has_sun_shield", false))
	has_golem_ring = bool(d.get("has_golem_ring", false))
	has_frostfire_lantern = bool(d.get("has_frostfire_lantern", false))
	has_aegis_boreas = bool(d.get("has_aegis_boreas", false))
	flags = (d.get("flags", {}) as Dictionary).duplicate()
	_recalc_max_health()
	health = max_health
	magic = max_magic
	inventory.clear()
	for it in d.get("inventory", []):
		var s := String(it)
		if ITEMS.has(s):
			inventory.append(s)
	placed_runes.clear()
	for rn in d.get("placed_runes", []):
		placed_runes.append(String(rn))
	lore_seen = (d.get("lore_seen", {}) as Dictionary).duplicate()
	puzzles_solved = (d.get("puzzles_solved", {}) as Dictionary).duplicate()
	spriggans_defeated = int(d.get("spriggans_defeated", 0))
	wishes_made = int(d.get("wishes_made", 0))
	crates_smashed = int(d.get("crates_smashed", 0))
	braziers_lit = int(d.get("braziers_lit", 0))
	marsh_braziers_lit = int(d.get("marsh_braziers_lit", 0))
	forge_braziers_lit = int(d.get("forge_braziers_lit", 0))
	frost_beacons_lit = int(d.get("frost_beacons_lit", 0))
	lore_scrolls_found = int(d.get("lore_scrolls_found", 0))
	play_time_sec = float(d.get("play_time_sec", 0.0))
	has_loaded_pos = false
	var pp = d.get("player_pos", [])
	if pp is Array and (pp as Array).size() == 3:
		var pa: Array = pp
		loaded_player_pos = Vector3(clampf(float(pa[0]), -94.0, 94.0), maxf(0.25, float(pa[1])), clampf(float(pa[2]), -94.0, 94.0))
		has_loaded_pos = true
	selected_item_id = ""
	is_dead = false
	is_paused = false
	refresh_objective()
	if audio != null and audio.has_method("set_victory_party"):
		audio.call("set_victory_party", is_victory_party())
	inventory_changed.emit()
	state_changed.emit()
	return true


func get_saved_chapter() -> int:
	if not FileAccess.file_exists(SAVE_PATH):
		return 0
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return 0
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return clampi(int((parsed as Dictionary).get("current_chapter", 1)), 1, 5)
	return 0


func get_saved_max_chapter() -> int:
	if not FileAccess.file_exists(SAVE_PATH):
		return 1
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return 1
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var dd: Dictionary = parsed
		return clampi(int(dd.get("max_unlocked_chapter", dd.get("current_chapter", 1))), 1, 5)
	return 1


func reset_game() -> void:
	current_chapter = 1
	max_unlocked_chapter = 1
	max_health = MAX_HEALTH
	health = MAX_HEALTH
	max_magic = MAX_MAGIC
	magic = MAX_MAGIC
	coins = 0
	upgrades.clear()
	in_dungeon = false
	active_dungeon_name = ""
	dungeon_return_pos = Vector3.ZERO
	has_shard = false
	weapon_tier = 0
	blade_sharpened = false
	has_sun_amulet = false
	has_sun_shield = false
	has_golem_ring = false
	has_frostfire_lantern = false
	has_aegis_boreas = false
	inventory.clear()
	selected_item_id = ""
	placed_runes.clear()
	flags.clear()
	lore_seen.clear()
	zones_seen.clear()
	puzzles_solved.clear()
	spriggans_defeated = 0
	wishes_made = 0
	crates_smashed = 0
	braziers_lit = 0
	marsh_braziers_lit = 0
	forge_braziers_lit = 0
	frost_beacons_lit = 0
	lore_scrolls_found = 0
	play_time_sec = 0.0
	boss_active = false
	has_narrate_anchor = false
	boss_status_changed.emit(false, "", 0.0, 1.0)
	sun_sight_timer = 0.0
	speed_blessing_timer = 0.0
	bell_stun_timer = 0.0
	is_paused = false
	dialogue_menu_open = false
	_prox_cooldowns.clear()
	finale_shown = false
	is_dead = false
	current_objective = "Investigate the glowing crater ahead."
	if audio != null:
		audio.reset_layers()
		if audio.has_method("set_victory_party"):
			audio.call("set_victory_party", false)
	inventory_changed.emit()
	selected_item_changed.emit("")
	state_changed.emit()
	game_reset.emit()
