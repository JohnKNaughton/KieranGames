extends Node3D
## Shard of Eternity root (res://scenes/shard_of_eternity.tscn).
## Self-contained 4th playable game in Goober Lagoon's title roster.
## Supports seamless multi-chapter travel between Chapter I (The Vale of Solmere)
## and Chapter II (The Blighted Marshes), returning cleanly to Goober Lagoon on exit.

const StateScr := preload("res://scripts/soe_state.gd")
const AudioScr := preload("res://scripts/soe_audio.gd")
const ValeScr := preload("res://scripts/soe_vale.gd")
const MarshScr := preload("res://scripts/soe_marsh.gd")
const ForgeScr := preload("res://scripts/soe_forge.gd")
const FrostScr := preload("res://scripts/soe_frost.gd")
const SancScr := preload("res://scripts/soe_sanctuary.gd")
const PlayerScr := preload("res://scripts/soe_player.gd")
const HudScr := preload("res://scripts/soe_hud.gd")
const Tex := preload("res://scripts/soe_textures.gd")

var state: Node
var audio: Node
var _realm_holder: Node3D
var _realm: Node3D
var _player: CharacterBody3D
var _hud: CanvasLayer
var _title_cam_angle: float = 0.0


func _ready() -> void:
	add_to_group("soe_main")
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	audio = AudioScr.new()
	audio.name = "SoeAudio"
	add_child(audio)

	state = StateScr.new()
	state.name = "SoeState"
	state.audio = audio
	add_child(state)
	state.chapter_change_requested.connect(_on_chapter_change)

	_realm_holder = Node3D.new()
	_realm_holder.name = "RealmHolder"
	add_child(_realm_holder)

	_hud = HudScr.new()
	_hud.name = "SoeHud"
	_hud.set("state", state)
	add_child(_hud)
	_hud.start_game_requested.connect(_on_start_game)
	_hud.continue_game_requested.connect(_on_continue_game)
	_hud.restart_game_requested.connect(_on_restart_game)
	_hud.quit_to_goober_requested.connect(quit_to_goober)
	_hud.finale_closed.connect(_on_finale_closed)

	_spawn_world(1)
	audio.start_music()


func _spawn_world(chapter: int = 1) -> void:
	for ch in _realm_holder.get_children():
		ch.set_process(false)
		ch.set_physics_process(false)
		_realm_holder.remove_child(ch)
		ch.queue_free()

	if chapter == 2:
		_realm = MarshScr.new()
		_realm.name = "BlightedMarshes"
	elif chapter == 3:
		_realm = ForgeScr.new()
		_realm.name = "EmberForges"
	elif chapter == 4:
		_realm = FrostScr.new()
		_realm.name = "FrozenSpire"
	elif chapter == 5:
		_realm = SancScr.new()
		_realm.name = "HighCastleSanctuary"
	else:
		_realm = ValeScr.new()
		_realm.name = "ValeOfSolmere"
	_realm.set("state", state)
	_realm_holder.add_child(_realm)

	_player = PlayerScr.new()
	_player.name = "Rowan"
	_player.set("state", state)
	_realm_holder.add_child(_player)
	var spawn := Vector3(0.0, 0.25, 41.0) if chapter == 1 else Vector3(0.0, 0.25, 68.0)
	if state != null and bool(state.has_loaded_pos):
		spawn = state.loaded_player_pos
		state.has_loaded_pos = false
	_player.set_spawn_point(spawn)
	_player.target_changed.connect(_hud.set_target_prompt)


func _on_continue_game() -> void:
	if state.load_progress():
		_on_chapter_change(state.current_chapter)
	else:
		_on_start_game()


func _on_finale_closed() -> void:
	if state != null and state.is_victory_party():
		# Refresh the High Castle Sanctuary into full Royal Coronation Festival Mode!
		_on_chapter_change(int(state.current_chapter))


func _on_chapter_change(target_chapter: int) -> void:
	state.in_title_screen = false
	state.is_paused = false
	if audio != null:
		if audio.has_method("set_victory_party"):
			audio.call("set_victory_party", state.is_victory_party())
		if audio.has_method("set_chapter_mood"):
			audio.set_chapter_mood(target_chapter)
	_spawn_world(target_chapter)
	if is_instance_valid(_player):
		_player._cam_yaw = 0.0
		_player._cam_pitch = -0.30
		_player._cam_dist = 7.6
		_player.call("capture_mouse_look", true)
	if state.is_victory_party():
		state.play_sfx("firework_pop", 0.85)
		if target_chapter == 1:
			state.enter_zone("party_ch1", "FESTIVAL OF SOLMERE — VILLAGE ALIVE!", "Midsummer Jig, Living Townsfolk & Playful Woodland Critters!")
		elif target_chapter == 2:
			state.enter_zone("party_ch2", "SILVER BAYOU LANTERN FESTIVAL!", "Glowing Lanterns, Happy Animals & Celebratory Marsh Song!")
		elif target_chapter == 3:
			state.enter_zone("party_ch3", "KHAZ-DURN GRAND FORGE FEAST!", "Dwarven Brass Polka, Banquets & Playful Companions!")
		elif target_chapter == 4:
			state.enter_zone("party_ch4", "BOREAS AURORA STARLIGHT CARNIVAL!", "Sleigh-Bell Waltz, Clear Skies & Dancing Snow-Bunnies!")
		else:
			state.enter_zone("party_ch5", "CORONATION OF THE ETERNAL SUN!", "All Five Realms Rejoice — Press [Esc] to Visit Any Land's Party!")
		return
	if target_chapter == 2:
		state.play_sfx("portal_open", 0.78)
		state.enter_zone("marsh_arrival", "CHAPTER II — THE BLIGHTED MARSHES", "Sunken Causeways Beyond the Sunstone Gate")
		state.narrate(
			"Damp emerald mist swallows the Sunstone Arch beside Rowan. Crooked boardwalks vanish into thick marsh fog—Ferryman Corvus waits by the pier lantern.",
			"Narrator", 7.5, Vector3(4.5, 2.0, 62.0)
		)
	elif target_chapter == 3:
		state.play_sfx("portal_open", 0.80)
		state.enter_zone("forge_arrival", "CHAPTER III — THE EMBER FORGES OF KHAZ-DURN", "Subterranean Magma Foundries & Ancient Valves")
		state.narrate(
			"Volcanic heat and distant hammer-echoes greet Rowan beneath soaring iron arches. Master Forgemaster Borin stands ahead beside the basalt courtyard.",
			"Narrator", 7.5, Vector3(4.5, 2.0, 62.0)
		)
	elif target_chapter == 4:
		state.play_sfx("portal_open", 0.82)
		state.enter_zone("frost_arrival", "CHAPTER IV — THE FROZEN SPIRE OF BOREAS", "Blizzard-Swept Glacier & Celestial Observatory")
		state.narrate(
			"Howling alpine snow blurs everything past twenty paces. Ahead, Astronomer Lyra tends a roaring stone fire beacon in the whiteout.",
			"Narrator", 7.5, Vector3(4.5, 2.0, 62.0)
		)
	elif target_chapter == 5:
		state.play_sfx("portal_open", 0.88)
		state.enter_zone("sanc_arrival", "CHAPTER V — THE HIGH CASTLE SANCTUARY", "Cathedral of the Sun & Altar of Eternity")
		state.narrate(
			"At last Rowan stands within the High Castle! Soaring gold-marble colonnades rise into twilight clouds where Wizard Aldric awaits.",
			"Narrator", 7.5, Vector3(4.5, 2.0, 62.0)
		)
	else:
		state.play_sfx("portal_open", 0.70)
		state.enter_zone("vale_return", "CHAPTER I — THE VALE OF SOLMERE", "Return to the Twilight Valley")
		state.narrate(
			"Rowan steps back through the shimmering arch into the misty Vale of Solmere.",
			"Narrator", 5.0
		)


func _process(delta: float) -> void:
	if state != null and state.in_title_screen and is_instance_valid(_player):
		_title_cam_angle += delta * 0.14
		_player._cam_yaw = sin(_title_cam_angle) * 0.36
		_player._cam_pitch = -0.24
		_player._cam_dist = 10.2


func _on_start_game() -> void:
	if is_instance_valid(_player):
		_player._cam_yaw = 0.0
		_player._cam_pitch = -0.32
		_player._cam_dist = 7.8
		_player.call("capture_mouse_look", true)
	if state.current_chapter == 1:
		state.narrate(
			"Silence blankets the Vale of Solmere. Ahead in the smoking crater pulses a fallen Sun-Shard—its warmth the only reason Rowan did not turn to stone with the rest of the village.",
			"Narrator", 8.0, Vector3(0.0, 1.4, 34.0)
		)


func _on_restart_game() -> void:
	state.reset_game()
	state.in_title_screen = false
	if audio != null and audio.has_method("set_chapter_mood"):
		audio.set_chapter_mood(1)
	_spawn_world(1)
	_on_start_game()


func quit_to_goober() -> void:
	if state != null and not state.in_title_screen:
		state.save_progress()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	if ResourceLoader.exists("res://scenes/main.tscn"):
		get_tree().change_scene_to_file("res://scenes/main.tscn")


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Tex.clear_cache()
