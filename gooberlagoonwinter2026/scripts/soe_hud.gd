extends CanvasLayer
## Shard of Eternity: dark-brass Sierra HUD, Narrator box, Live Parchment Valley Map & Chronicle Journal,
## Title, Pause & Finale overlays, with optional "Back to Goober Lagoon" button.

signal start_game_requested
signal continue_game_requested
signal restart_game_requested
signal quit_to_goober_requested
signal finale_closed

const Tex := preload("res://scripts/soe_textures.gd")
const DungeonsScr := preload("res://scripts/soe_dungeons.gd")

const COL_BG := Color(0.06, 0.07, 0.11, 0.86)
const COL_BORDER := Color(0.76, 0.60, 0.30, 0.85)
const COL_GOLD := Color(0.96, 0.82, 0.48)
const COL_TEXT := Color(0.92, 0.88, 0.80)
const COL_MUTED := Color(0.68, 0.66, 0.76)

var state: Node = null
var show_goober_back: bool = true

var _hud_root: Control
var _title_panel: Control
var _pause_panel: Control
var _journal_panel: Control
var _finale_panel: Control

var _realm_lbl: Label
var _pip_hdr_lbl: Label
var _obj_label: Label
var _weapon_label: Label
var _coins_label: Label
var _blessing_label: Label
var _rune_pips: Array[ColorRect] = []
var _input_badge: Label
var _mute_btn: Button
var _aim_reticle: Panel
var _journal_hdr: Label
var _journal_tab: int = 0
var _journal_tab_map_btn: Button
var _journal_tab_gear_btn: Button
var _journal_map_page: Control
var _journal_gear_page: Control
var _gear_stats_lbl: Label
var _gear_relics_lbl: Label
var _guard_badge_panel: PanelContainer
var _guard_badge_lbl: Label
var _hovered_item_id: String = ""
var _continue_btn: Button
var _pause_ft_btns: Array[Button] = []
var _pause_action_btns: Array[Button] = []
var _pause_focus_idx: int = 0
var _narrate_pos_inited: bool = false
var _prompt_pos_inited: bool = false

var _hp_fill: ColorRect
var _hp_text: Label
var _hp_gloss: Control
var _mp_fill: ColorRect
var _mp_gloss: Control
var _shard_btn: Button

var _prompt_panel: PanelContainer
var _prompt_label: Label
var _narrator_panel: PanelContainer
var _portrait_rect: TextureRect
var _speaker_label: Label
var _narrator_label: Label
var _dialogue_opts_box: VBoxContainer
var _dialogue_opt_btns: Array[Button] = []
var _dialogue_options_data: Array = []
var _dialogue_speaker_name: String = ""
var _dialogue_focus_idx: int = 0
var _dialogue_menu_active: bool = false
var _narrator_timer: float = 0.0

var _inv_bar: HBoxContainer
var _inv_hint_label: Label
var _selected_banner_panel: PanelContainer
var _selected_banner: Label
var _finale_stats_label: Label
var _journal_checklist: Label
var _map_canvas: Control
var _compass_ribbon: Control
var _zone_banner: PanelContainer
var _zone_title_lbl: Label
var _zone_sub_lbl: Label
var _zone_banner_timer: float = 0.0
var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_bar_fill: ColorRect
var _feedback_flash: ColorRect
var _feedback_alpha: float = 0.0
var _feedback_col: Color = Color(0.85, 0.14, 0.14)

var _last_prompt: String = ""
var _last_is_enemy: bool = false
var _title_guard: float = 0.28


class _GlassOrbOverlay extends Control:
	var fill_ratio: float = 1.0
	var liquid_hi: Color = Color(1.0, 0.48, 0.50, 0.55)
	var rim_col: Color = Color(0.86, 0.68, 0.34, 0.92)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.5
		# Soft lower inner hemisphere shadow for authentic 3D glass sphere depth
		draw_arc(c + Vector2(0, 2.0), r - 5.5, 0.25, PI - 0.25, 24, Color(0.02, 0.02, 0.06, 0.40), 7.0, true)
		# Glowing liquid meniscus shimmer line right at current fill surface!
		if fill_ratio > 0.06 and fill_ratio < 0.96:
			var ly := size.y * (1.0 - fill_ratio)
			var dy := ly - c.y
			var hw := sqrt(maxf(0.0, r * r - dy * dy)) - 3.0
			if hw > 4.0:
				draw_line(Vector2(c.x - hw, ly), Vector2(c.x + hw, ly), liquid_hi, 2.5, true)
		# Crisp upper-left medieval crystal glass specular crescent & sparkle!
		draw_arc(c + Vector2(-1.5, -1.5), r - 9.0, PI * 1.12, PI * 1.52, 16, Color(1.0, 1.0, 1.0, 0.26), 4.5, true)
		draw_circle(c + Vector2(-r * 0.42, -r * 0.42), 5.0, Color(1.0, 1.0, 1.0, 0.30))
		draw_circle(c + Vector2(-r * 0.28, -r * 0.54), 2.2, Color(1.0, 1.0, 1.0, 0.44))
		# Refined double antique-gold bezel ring!
		draw_arc(c, r, 0.0, TAU, 36, rim_col, 2.4, true)
		draw_arc(c, r - 3.2, 0.0, TAU, 32, Color(0.10, 0.08, 0.14, 0.65), 1.4, true)


class _CompassRibbon extends Control:
	var state_ref: Node = null

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.05, 0.06, 0.10, 0.78))
		draw_rect(r, Color(0.76, 0.60, 0.30, 0.72), false, 1.5)
		var cx := size.x * 0.5
		draw_line(Vector2(cx, 0), Vector2(cx, 6), Color(1.0, 0.86, 0.44), 2.0)

		var player := get_tree().get_first_node_in_group("soe_player") as Node3D
		if player == null or not is_instance_valid(player):
			return
		var cam_yaw := float(player.get("_cam_yaw"))
		var font := ThemeDB.fallback_font

		# Cardinals: in Godot -Z is North (cam_yaw = 0 looks -Z)
		var dirs := [
			[0.0, "N", Color(1.0, 0.84, 0.38)],
			[-PI * 0.25, "NE", Color(0.75, 0.76, 0.84)],
			[-PI * 0.5, "E", Color(0.92, 0.88, 0.78)],
			[-PI * 0.75, "SE", Color(0.75, 0.76, 0.84)],
			[PI, "S", Color(0.92, 0.88, 0.78)],
			[PI * 0.75, "SW", Color(0.75, 0.76, 0.84)],
			[PI * 0.5, "W", Color(0.92, 0.88, 0.78)],
			[PI * 0.25, "NW", Color(0.75, 0.76, 0.84)],
		]
		for d in dirs:
			var diff := wrapf(float(d[0]) - cam_yaw, -PI, PI)
			if absf(diff) < 1.38:
				var px := cx - (diff / 1.38) * (size.x * 0.46)
				draw_line(Vector2(px, size.y - 5), Vector2(px, size.y - 1), Color(0.76, 0.60, 0.30, 0.55), 1.0)
				draw_string(font, Vector2(px - 14.0, 17.0), String(d[1]), HORIZONTAL_ALIGNMENT_CENTER, 28.0, 12, d[2])

		# Subtle landmark pips on compass ribbon across all 5 4x-Expanded Realms!
		var ppos := player.global_position
		var ch := int(state_ref.current_chapter) if state_ref != null else 1
		var pois: Array = []
		if ch == 2:
			pois = [
				[Vector3(-36.0, 0.0, 8.0), Color(0.32, 0.94, 0.86)],   # Moon-Mirror Pool
				[Vector3(38.0, 0.0, -8.0), Color(0.95, 0.78, 0.34)],   # Flooded Crypt
				[Vector3(-28.0, 0.0, 42.0), Color(0.24, 1.0, 0.56)],   # Hydra-Maw Bayou
				[Vector3(0.0, 0.0, -64.0), Color(0.28, 0.96, 0.72)],   # Drowned Altar
			]
		elif ch == 3:
			pois = [
				[Vector3(0.0, 0.0, 4.0), Color(1.0, 0.82, 0.30)],      # Great Sun-Anvil
				[Vector3(-42.0, 0.0, 8.0), Color(1.0, 0.68, 0.24)],    # Crystal Vein & Pyroclast
				[Vector3(42.0, 0.0, 8.0), Color(1.0, 0.42, 0.14)],     # Smelter Alcove
				[Vector3(-40.0, 0.0, -28.0), Color(0.55, 0.94, 1.0)],  # Hall of Elements
				[Vector3(0.0, 0.0, -64.0), Color(1.0, 0.36, 0.12)],    # Molten Sanctum
			]
		elif ch == 4:
			pois = [
				[Vector3(0.0, 0.0, 26.0), Color(1.0, 0.84, 0.38)],     # Star-Clock
				[Vector3(-40.0, 0.0, 4.0), Color(0.54, 0.96, 1.0)],    # Ice Chime Organ
				[Vector3(40.0, 0.0, -4.0), Color(0.70, 0.84, 1.0)],    # Glacier Basin & Skadi-Fang
				[Vector3(0.0, 0.0, -64.0), Color(0.38, 0.90, 1.0)],    # Boreas Summit
			]
		elif ch == 5:
			pois = [
				[Vector3(0.0, 0.0, 22.0), Color(1.0, 0.86, 0.36)],     # Hall of Shards
				[Vector3(-42.0, 0.0, -8.0), Color(0.76, 0.42, 1.0)],   # West Seal
				[Vector3(42.0, 0.0, -8.0), Color(0.76, 0.42, 1.0)],    # East Seal
				[Vector3(0.0, 0.0, -64.0), Color(1.0, 0.80, 0.28)],    # Altar of Eternity
			]
		else:
			pois = [
				[Vector3(0.0, 0.0, -72.0), Color(1.0, 0.86, 0.34)],    # Sunstone Gate
				[Vector3(-44.0, 0.0, 6.0), Color(0.76, 0.54, 1.0)],    # Wizard Aldric
				[Vector3(-38.0, 0.0, -46.0), Color(0.96, 0.34, 0.36)], # Watchtower Ruins
				[Vector3(56.0, 0.0, -18.0), Color(0.45, 0.90, 1.0)],   # Singing Stones
			]
		if state_ref != null and bool(state_ref.in_dungeon):
			pois = [
				[Vector3(160.0, 0.0, -44.0), Color(1.0, 0.78, 0.24)],  # Dungeon Relic Vault
				[Vector3(160.0, 0.0, 9.6), Color(0.46, 0.92, 1.0)],    # Dungeon Exit
			]
		else:
			var dcfg: Dictionary = DungeonsScr.get_chapter_config(ch)
			pois.append([dcfg["dungeon_pos"], Color(0.96, 0.44, 1.0)])   # Side-Quest Dungeon
			pois.append([dcfg["upgrade_pos"], Color(1.0, 0.88, 0.34)])   # Map Upgrade Shrine
		for poi in pois:
			var delta_v: Vector3 = (poi[0] as Vector3) - ppos
			if Vector2(delta_v.x, delta_v.z).length() < 6.5:
				continue
			var ang := atan2(-delta_v.x, -delta_v.z)
			var diff := wrapf(ang - cam_yaw, -PI, PI)
			if absf(diff) < 1.34:
				var px := cx - (diff / 1.38) * (size.x * 0.46)
				draw_circle(Vector2(px, size.y - 7.0), 3.4, poi[1])


class _ValleyMapCanvas extends Control:
	var state_ref: Node = null

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.10, 0.09, 0.14, 0.98))
		# Subtle fantasy cartography grid lines
		for gx in range(1, 6):
			var lx := size.x * float(gx) / 6.0
			draw_line(Vector2(lx, 4), Vector2(lx, size.y - 4), Color(0.45, 0.38, 0.28, 0.12), 1.0)
		for gy in range(1, 6):
			var ly := size.y * float(gy) / 6.0
			draw_line(Vector2(4, ly), Vector2(size.x - 4, ly), Color(0.45, 0.38, 0.28, 0.12), 1.0)
		draw_rect(r, Color(0.78, 0.62, 0.32, 0.90), false, 2.0)
		draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(0.55, 0.44, 0.24, 0.40), false, 1.0)

		# Map expanded 4x world (-86..86 X, -88..88 Z) -> canvas coordinates with breathing room!
		var to_px := func(wx: float, wz: float) -> Vector2:
			var nx := clampf((wx + 86.0) / 172.0, 0.07, 0.93)
			var ny := clampf((wz + 88.0) / 176.0, 0.07, 0.93)
			return Vector2(nx * size.x, ny * size.y)

		var ch := int(state_ref.current_chapter) if state_ref != null else 1
		var fl: Dictionary = state_ref.flags if state_ref != null else {}
		var marks: Array = []

		if ch == 2:
			draw_circle(to_px.call(-36.0, 8.0), 30.0, Color(0.10, 0.38, 0.34, 0.58))
			draw_circle(to_px.call(38.0, -8.0), 26.0, Color(0.10, 0.36, 0.32, 0.52))
			draw_circle(to_px.call(0.0, -64.0), 34.0, Color(0.24, 0.14, 0.36, 0.62))
			draw_line(to_px.call(0.0, 72.0), to_px.call(0.0, -64.0), Color(0.56, 0.46, 0.34, 0.65), 4.5)
			draw_line(to_px.call(0.0, 10.0), to_px.call(-36.0, 8.0), Color(0.56, 0.46, 0.34, 0.60), 4.0)
			draw_line(to_px.call(0.0, -8.0), to_px.call(38.0, -8.0), Color(0.56, 0.46, 0.34, 0.60), 4.0)
			draw_line(to_px.call(0.0, 42.0), to_px.call(-28.0, 42.0), Color(0.56, 0.46, 0.34, 0.50), 3.5)
			draw_line(to_px.call(0.0, 42.0), to_px.call(36.0, 42.0), Color(0.56, 0.46, 0.34, 0.50), 3.5)
			marks = [
				[4.5, 62.0, "Corvus", Color(0.96, 0.80, 0.42), Vector2(20, 14), bool(fl.get("corvus_met", false))],
				[-28.0, 42.0, "Hydra-Maw", Color(0.24, 1.0, 0.56), Vector2(0, -12), bool(fl.get("hydra_defeated", false))],
				[36.0, 42.0, "Briar Crypt", Color(1.0, 0.52, 0.20), Vector2(-6, -12), bool(fl.get("ember_vial_found", false))],
				[-36.0, 8.0, "Moon-Mirrors", Color(0.32, 0.96, 0.88), Vector2(8, -12), bool(fl.get("mirrors_solved", false))],
				[38.0, -8.0, "Flooded Crypt", Color(0.95, 0.74, 0.32), Vector2(-10, -12), bool(fl.get("sun_shield_found", false))],
				[0.0, -64.0, "Drowned Altar", Color(0.28, 0.96, 0.72), Vector2(0, 17), bool(fl.get("morgrim_defeated", false))],
			]
		elif ch == 3:
			draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), Color(0.32, 0.10, 0.05, 0.32))
			draw_circle(to_px.call(0.0, -64.0), 34.0, Color(0.62, 0.22, 0.08, 0.55))
			draw_line(to_px.call(0.0, 72.0), to_px.call(0.0, -64.0), Color(0.42, 0.38, 0.40, 0.78), 5.5)
			draw_line(to_px.call(-42.0, 8.0), to_px.call(42.0, 8.0), Color(0.42, 0.38, 0.40, 0.72), 4.5)
			draw_line(to_px.call(-42.0, 8.0), to_px.call(-40.0, -28.0), Color(0.42, 0.38, 0.40, 0.72), 4.5)
			draw_line(to_px.call(42.0, 8.0), to_px.call(42.0, 44.0), Color(0.42, 0.38, 0.40, 0.65), 4.0)
			marks = [
				[4.5, 62.0, "Borin & Valves", Color(1.0, 0.72, 0.28), Vector2(18, 15), bool(fl.get("sluice_solved", false))],
				[0.0, 4.0, "Great Sun-Anvil", Color(1.0, 0.84, 0.34), Vector2(0, 16), bool(fl.get("solaris_forged", false))],
				[-42.0, 8.0, "Pyroclast & Ore", Color(1.0, 0.66, 0.22), Vector2(14, -12), bool(fl.get("star_ore_taken", false))],
				[42.0, 8.0, "Smelter Coal", Color(1.0, 0.42, 0.14), Vector2(-14, -12), bool(fl.get("coal_taken", false))],
				[42.0, 44.0, "Magma-Glass Vault", Color(0.55, 0.94, 1.0), Vector2(-18, 16), bool(fl.get("frostfire_edge_found", false))],
				[-40.0, -28.0, "Elemental Hall", Color(0.55, 0.94, 1.0), Vector2(14, -12), bool(fl.get("forge_riddle_solved", false))],
				[0.0, -64.0, "Molten Sanctum", Color(1.0, 0.36, 0.12), Vector2(0, 17), bool(fl.get("ignis_defeated", false))],
			]
		elif ch == 4:
			draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), Color(0.18, 0.34, 0.48, 0.36))
			draw_circle(to_px.call(0.0, 26.0), 28.0, Color(0.42, 0.72, 0.92, 0.40))
			draw_circle(to_px.call(0.0, -64.0), 34.0, Color(0.32, 0.62, 0.88, 0.52))
			draw_line(to_px.call(0.0, 72.0), to_px.call(0.0, -64.0), Color(0.76, 0.86, 0.96, 0.72), 5.0)
			draw_line(to_px.call(0.0, 4.0), to_px.call(-40.0, 4.0), Color(0.76, 0.86, 0.96, 0.68), 4.5)
			draw_line(to_px.call(0.0, -4.0), to_px.call(40.0, -4.0), Color(0.76, 0.86, 0.96, 0.68), 4.5)
			marks = [
				[4.5, 62.0, "Astronomer Lyra", Color(0.68, 0.92, 1.0), Vector2(20, 15), bool(fl.get("lyra_met", false))],
				[0.0, 26.0, "Star-Clock Plaza", Color(1.0, 0.86, 0.42), Vector2(0, -13), bool(fl.get("star_clock_solved", false))],
				[-40.0, 4.0, "Ice Chime Organ", Color(0.52, 0.96, 1.0), Vector2(14, -12), bool(fl.get("chime_organ_solved", false))],
				[40.0, -4.0, "Skadi-Fang Basin", Color(0.76, 0.88, 1.0), Vector2(-14, -12), bool(fl.get("skadi_defeated", false))],
				[0.0, -64.0, "Boreas Summit", Color(0.42, 0.92, 1.0), Vector2(0, 17), bool(fl.get("valkor_defeated", false))],
			]
		elif ch == 5:
			draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), Color(0.22, 0.14, 0.34, 0.40))
			draw_circle(to_px.call(0.0, -64.0), 36.0, Color(0.88, 0.68, 0.24, 0.48))
			draw_line(to_px.call(0.0, 72.0), to_px.call(0.0, -66.0), Color(0.92, 0.82, 0.56, 0.78), 6.0)
			draw_line(to_px.call(-42.0, -8.0), to_px.call(42.0, -8.0), Color(0.92, 0.82, 0.56, 0.72), 5.0)
			marks = [
				[4.5, 62.0, "Wizard Aldric", Color(0.80, 0.62, 1.0), Vector2(18, 15), true],
				[-22.0, 44.0, "Seraph-Umbra", Color(1.0, 0.84, 0.32), Vector2(4, -12), bool(fl.get("seraph_defeated", false))],
				[0.0, 20.0, "Hall of 4 Shards", Color(1.0, 0.86, 0.36), Vector2(0, -12), int(fl.get("sanctuary_shards_placed", 0)) >= 4],
				[-42.0, -8.0, "West Eclipse Seal", Color(0.78, 0.44, 1.0), Vector2(16, -12), bool(fl.get("eclipse_seal_0", false))],
				[42.0, -8.0, "East Eclipse Seal", Color(0.78, 0.44, 1.0), Vector2(-16, -12), bool(fl.get("eclipse_seal_1", false))],
				[0.0, -64.0, "Altar of Eternity", Color(1.0, 0.84, 0.32), Vector2(0, 17), bool(fl.get("mask_reforged", false))],
			]
		else:
			# Winding Eastern Misty Brook (4x Expanded Vale of Solmere!)
			var brook_pts := PackedVector2Array([
				to_px.call(21.0, -60.0), to_px.call(22.5, -20.0),
				to_px.call(21.5, 12.0), to_px.call(22.5, 44.0), to_px.call(21.0, 74.0)
			])
			draw_polyline(brook_pts, Color(0.20, 0.58, 0.78, 0.72), 6.5, true)
			draw_line(to_px.call(0.0, -42.0), to_px.call(0.0, 42.0), Color(0.58, 0.54, 0.48, 0.55), 4.2)
			draw_line(to_px.call(-56.0, 18.0), to_px.call(32.0, 18.0), Color(0.58, 0.54, 0.48, 0.55), 4.2)
			draw_line(to_px.call(-54.0, 18.0), to_px.call(-54.0, 54.0), Color(0.58, 0.54, 0.48, 0.48), 3.6)
			draw_line(to_px.call(0.0, -40.0), to_px.call(54.0, -54.0), Color(0.58, 0.54, 0.48, 0.46), 3.6)
			marks = [
				[0.0, 34.0, "Shard Crater", Color(1.0, 0.84, 0.34), Vector2(0, 16), state_ref != null and bool(state_ref.has_shard)],
				[-54.0, 54.0, "Moon-Grotto", Color(0.32, 0.96, 0.88), Vector2(12, 15), bool(fl.get("tide_cloak_found", false))],
				[-56.0, 24.0, "Aurelion", Color(0.84, 0.96, 0.52), Vector2(12, -11), bool(fl.get("aurelion_defeated", false))],
				[0.0, 12.0, "Village Square", Color(0.45, 0.86, 1.0), Vector2(0, -12), bool(fl.get("sundial_solved", false))],
				[-26.5, 5.5, "Aldric", Color(0.76, 0.56, 1.0), Vector2(-12, -11), bool(fl.get("aldric_restored", false))],
				[31.0, 15.2, "Watermill", Color(0.58, 0.84, 0.95), Vector2(14, 16), bool(fl.get("kieran_blade_found", false))],
				[31.2, -9.5, "Singing Stones", Color(0.45, 0.94, 0.88), Vector2(14, -11), bool(fl.get("standing_stones_solved", false))],
				[54.0, -54.0, "Obsidian Vault", Color(1.0, 0.56, 0.22), Vector2(-16, -11), bool(fl.get("crown_crest_found", false))],
				[-21.5, -25.0, "Watchtower", Color(0.95, 0.38, 0.34), Vector2(-10, -12), bool(fl.get("iron_rune_taken", false))],
				[0.0, -40.5, "Sunstone Gate", Color(1.0, 0.86, 0.44), Vector2(0, -14), bool(fl.get("portal_open", false))],
			]
		# Plot every realm's Side-Quest Dungeon & Per-Map Upgrade Shrine on the Parchment Map!
		var dcfg_m: Dictionary = DungeonsScr.get_chapter_config(ch)
		var dp: Vector3 = dcfg_m["dungeon_pos"]
		var up: Vector3 = dcfg_m["upgrade_pos"]
		var up_off := Vector2(-34, -13) if ch == 1 else Vector2(-46, 15)
		marks.append([dp.x, dp.z, String(dcfg_m["dungeon_short"]), Color(0.96, 0.46, 1.0), Vector2(0, -13), bool(fl.get("dungeon_cleared_%d" % ch, false))])
		marks.append([up.x, up.z, String(dcfg_m["upgrade_short"]), Color(1.0, 0.88, 0.34), up_off, DungeonsScr.are_map_upgrades_complete(state_ref, ch)])
		var font := ThemeDB.fallback_font
		for m in marks:
			var pt: Vector2 = to_px.call(float(m[0]), float(m[1]))
			var col: Color = m[3]
			var off: Vector2 = m[4]
			var done: bool = bool(m[5])
			var txt := String(m[2])
			draw_circle(pt, 7.5, Color(col.r, col.g, col.b, 0.25))
			draw_circle(pt, 5.0, col)
			if done:
				draw_arc(pt, 8.2, 0.0, TAU, 18, Color(0.42, 0.98, 0.62, 0.95), 1.8)
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x
			var lx := clampf(pt.x + off.x - tw * 0.5, 8.0, size.x - tw - 8.0)
			var ly := clampf(pt.y + off.y, 16.0, size.y - 8.0)
			draw_rect(Rect2(lx - 4.0, ly - 11.0, tw + 8.0, 14.0), Color(0.06, 0.06, 0.10, 0.78))
			draw_string(font, Vector2(lx, ly), txt, HORIZONTAL_ALIGNMENT_LEFT, tw + 12.0, 11, Color(0.95, 0.91, 0.80))

		# 4-Point Golden Compass Rose in top-right
		var cc := Vector2(size.x - 28.0, 28.0)
		draw_circle(cc, 13.0, Color(0.08, 0.08, 0.13, 0.85))
		draw_arc(cc, 13.0, 0.0, TAU, 20, Color(0.84, 0.66, 0.32, 0.85), 1.5)
		draw_line(cc + Vector2(0, -11), cc + Vector2(0, 11), Color(0.96, 0.82, 0.48, 0.85), 1.5)
		draw_line(cc + Vector2(-9, 0), cc + Vector2(9, 0), Color(0.76, 0.64, 0.42, 0.70), 1.2)
		draw_string(font, cc + Vector2(-4, -14), "N", HORIZONTAL_ALIGNMENT_CENTER, 12, 11, Color(1.0, 0.86, 0.48))

		# Live pulsing Rowan tracker dot!
		var player := get_tree().get_first_node_in_group("soe_player") as Node3D
		if player == null:
			player = get_tree().get_first_node_in_group("player") as Node3D
		if player != null and is_instance_valid(player):
			var in_d := state_ref != null and bool(state_ref.in_dungeon)
			var pwx: float = dp.x if in_d else player.global_position.x
			var pwz: float = dp.z if in_d else player.global_position.z
			var pp: Vector2 = to_px.call(pwx, pwz)
			var pulse := 8.5 + 2.5 * sin(Time.get_ticks_msec() * 0.008)
			draw_circle(pp, pulse, Color(1.0, 0.94, 0.52, 0.38))
			draw_circle(pp, 4.8, Color(1.0, 0.98, 0.88))
			var plbl := "In Dungeon" if in_d else "Rowan"
			var pw := 64.0 if in_d else 42.0
			draw_rect(Rect2(pp.x - pw * 0.5, pp.y + 8.0, pw, 13.0), Color(0.14, 0.11, 0.05, 0.88))
			draw_string(font, pp + Vector2(-pw * 0.44, 18), plbl, HORIZONTAL_ALIGNMENT_LEFT, pw + 6.0, 10, Color(1.0, 0.94, 0.64))


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_build_hud()
	_build_title_overlay()
	_build_pause_overlay()
	_build_journal_overlay()
	_build_finale_overlay()

	if state != null:
		state.state_changed.connect(_refresh_hud)
		state.inventory_changed.connect(_rebuild_inventory)
		state.selected_item_changed.connect(func(_id: String) -> void: _rebuild_inventory())
		state.input_mode_changed.connect(func(_m: String) -> void: _refresh_hud())
		state.narrate_requested.connect(_show_narration)
		state.dialogue_opened.connect(_open_dialogue_menu)
		state.dialogue_closed.connect(_on_dialogue_closed)
		state.finale_triggered.connect(_show_finale)
		state.zone_entered.connect(_show_zone_banner)
		state.boss_status_changed.connect(_on_boss_status_changed)
		state.hit_feedback_requested.connect(_on_hit_feedback)

	_refresh_hud()
	_rebuild_inventory()


func _process(delta: float) -> void:
	if _title_guard > 0.0:
		_title_guard = maxf(0.0, _title_guard - delta)
	if _narrator_timer > 0.0 and not _dialogue_menu_active:
		_narrator_timer -= delta
		if _narrator_timer <= 0.0 and _narrator_panel:
			_narrator_panel.visible = false
	if _narrator_panel and _narrator_panel.visible and _speaker_label and state != null:
		var base_sp := _dialogue_speaker_name if _dialogue_speaker_name != "" else _speaker_label.text.split("  •")[0]
		if state.has_method("is_voice_playing") and bool(state.call("is_voice_playing")):
			_speaker_label.text = base_sp + "  •  SPEAKING"
		else:
			_speaker_label.text = base_sp
	if _journal_panel and _journal_panel.visible and _map_canvas:
		_map_canvas.queue_redraw()
	if _compass_ribbon and _hud_root and _hud_root.visible:
		_compass_ribbon.queue_redraw()
	if _zone_banner and _zone_banner_timer > 0.0:
		_zone_banner_timer = maxf(0.0, _zone_banner_timer - delta)
		var z_alpha := 1.0
		if _zone_banner_timer > 3.2:
			z_alpha = clampf((3.8 - _zone_banner_timer) / 0.6, 0.0, 1.0)
		elif _zone_banner_timer < 0.8:
			z_alpha = clampf(_zone_banner_timer / 0.8, 0.0, 1.0)
		_zone_banner.modulate.a = z_alpha
		if _zone_banner_timer <= 0.0:
			_zone_banner.visible = false
	if _feedback_flash and _feedback_alpha > 0.002:
		_feedback_alpha = maxf(0.0, _feedback_alpha - delta * 2.2)
		_feedback_flash.color = Color(_feedback_col.r, _feedback_col.g, _feedback_col.b, _feedback_alpha)
		_feedback_flash.visible = _feedback_alpha > 0.004
	if _aim_reticle and _hud_root and _hud_root.visible:
		_aim_reticle.visible = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and state != null and not state.is_paused and not state.in_title_screen
	if _guard_badge_panel != null and _hud_root != null and _hud_root.visible and state != null:
		var pl := get_tree().get_first_node_in_group("soe_player") as Node3D
		if pl != null and is_instance_valid(pl) and bool(pl.get("_is_blocking")) and not state.is_paused and not state.in_title_screen:
			var held_t: float = float(pl.get("_block_held_time"))
			var pwin: float = float(state.call("get_parry_window_total"))
			var in_parry: bool = held_t <= pwin
			_guard_badge_panel.visible = true
			if in_parry:
				_guard_badge_lbl.text = "SUN-PARRY READY!"
				_guard_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.54))
				_guard_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.24, 0.18, 0.05, 0.94), Color(1.0, 0.86, 0.30, 0.96), 8, 2))
			else:
				_guard_badge_lbl.text = "SHIELD GUARD"
				_guard_badge_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
				_guard_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.20, 0.90), Color(0.48, 0.68, 0.96, 0.86), 8, 2))
		else:
			_guard_badge_panel.visible = false
	_position_eye_level_panels(delta)


func _position_eye_level_panels(delta: float) -> void:
	if _hud_root == null or not _hud_root.visible:
		return
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	var cam: Camera3D = player.call("get_camera") if (player != null and is_instance_valid(player) and player.has_method("get_camera")) else get_viewport().get_camera_3d()

	# 1. Side-Docked Eye-Level Dialogue / Pickup Box (cleanly out of center view!)
	if _narrator_panel and _narrator_panel.visible:
		var cw := maxf(_narrator_panel.size.x, 388.0)
		var ch := maxf(_narrator_panel.size.y, 92.0)
		var side_x := vp.x - cw - 20.0
		var max_y := maxf(vp.y * 0.16, vp.y - ch - 116.0)
		var goal := Vector2(side_x, clampf(vp.y * 0.22, vp.y * 0.14, max_y))
		if cam != null and state != null and bool(state.has_narrate_anchor):
			var wpos: Vector3 = state.last_narrate_world_pos
			if not cam.is_position_behind(wpos):
				var sp := cam.unproject_position(wpos)
				# Stay off to the RIGHT side out of center view (or LEFT edge if object sits on far right!)
				var tx := 20.0 if sp.x > vp.x * 0.72 else (vp.x - cw - 20.0)
				var ty := clampf(sp.y - ch * 0.5, vp.y * 0.14, minf(vp.y * 0.46, max_y))
				goal = Vector2(tx, ty)
		if not _narrate_pos_inited:
			_narrator_panel.position = goal
			_narrate_pos_inited = true
		else:
			_narrator_panel.position = _narrator_panel.position.lerp(goal, clampf(delta * 9.0, 0.0, 1.0))

	# 2. Compact Interaction Prompt Pill (offset cleanly near object without overlapping side dialogue or blocking center parry sightline!)
	if _prompt_panel and _prompt_panel.visible:
		if (_journal_panel != null and _journal_panel.visible) or (_pause_panel != null and _pause_panel.visible):
			_prompt_panel.visible = false
			return
		var pw := maxf(_prompt_panel.size.x, 220.0)
		var ph := maxf(_prompt_panel.size.y, 36.0)
		var pgoal := Vector2((vp.x - pw) * 0.5, vp.y * 0.78)
		if cam != null and player != null and is_instance_valid(player) and bool(player.get("has_target_pos")):
			var tpos: Vector3 = player.get("current_target_pos")
			if not cam.is_position_behind(tpos):
				var tsp := cam.unproject_position(tpos)
				var narr_on_right := _narrator_panel != null and _narrator_panel.visible and _narrator_panel.position.x > vp.x * 0.45
				var ptx := 0.0
				if narr_on_right:
					ptx = clampf(tsp.x - pw - 26.0, 24.0, maxf(24.0, _narrator_panel.position.x - pw - 18.0))
				else:
					ptx = clampf(tsp.x + 28.0 if tsp.x < vp.x * 0.56 else tsp.x - pw - 28.0, 24.0, vp.x - pw - 24.0)
				var pty := clampf(tsp.y - ph - 18.0, vp.y * 0.18, vp.y * 0.74)
				pgoal = Vector2(ptx, pty)
		# Guarantee zero overlap with visible side-docked dialogue box!
		if _narrator_panel != null and _narrator_panel.visible:
			var nrect := Rect2(_narrator_panel.position, Vector2(maxf(_narrator_panel.size.x, 388.0), maxf(_narrator_panel.size.y, 92.0))).grow(14.0)
			var prect := Rect2(pgoal, Vector2(pw, ph))
			if prect.intersects(nrect):
				if _narrator_panel.position.x > vp.x * 0.45:
					pgoal.x = maxf(20.0, _narrator_panel.position.x - pw - 18.0)
				else:
					pgoal.x = minf(vp.x - pw - 20.0, _narrator_panel.position.x + nrect.size.x + 18.0)
		if not _prompt_pos_inited:
			_prompt_panel.position = pgoal
			_prompt_pos_inited = true
		else:
			_prompt_panel.position = _prompt_panel.position.lerp(pgoal, clampf(delta * 14.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if state == null:
		return
	if _title_panel and _title_panel.visible:
		if _title_guard > 0.0:
			return
		if event.is_action_pressed("soe_interact") or (event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_SPACE]):
			if _continue_btn != null and _continue_btn.visible:
				_continue_btn.pressed.emit()
			else:
				_on_start_pressed()
			get_viewport().set_input_as_handled()
		elif show_goober_back and (event.is_action_pressed("soe_pause") or event.is_action_pressed("soe_hop")):
			quit_to_goober_requested.emit()
			get_viewport().set_input_as_handled()
		return

	if _finale_panel and _finale_panel.visible:
		if event.is_action_pressed("soe_hop") or event.is_action_pressed("soe_pause"):
			_close_finale()
			get_viewport().set_input_as_handled()
		return

	if _journal_panel and _journal_panel.visible:
		if event.is_action_pressed("soe_gear"):
			if _journal_tab == 1:
				_toggle_journal()
			else:
				_set_journal_tab(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("soe_journal"):
			if _journal_tab == 0:
				_toggle_journal()
			else:
				_set_journal_tab(0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("soe_pause") or event.is_action_pressed("soe_hop"):
			_toggle_journal()
			get_viewport().set_input_as_handled()
		return

	# Interactive Side-Docked Spoken NPC Dialogue Options Controls (1-5 keys, D-Pad/Arrows, Enter/Cross, Esc/Circle!)
	if _dialogue_menu_active:
		if event is InputEventKey and (event as InputEventKey).pressed:
			var ke := event as InputEventKey
			if ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
				var idx := ke.keycode - KEY_1
				if idx < _dialogue_options_data.size():
					_choose_dialogue_option(idx)
					get_viewport().set_input_as_handled()
					return
			elif ke.keycode in [KEY_UP, KEY_W]:
				_move_dialogue_focus(-1)
				get_viewport().set_input_as_handled()
				return
			elif ke.keycode in [KEY_DOWN, KEY_S]:
				_move_dialogue_focus(1)
				get_viewport().set_input_as_handled()
				return
			elif ke.keycode in [KEY_ENTER, KEY_SPACE]:
				_choose_dialogue_option(_dialogue_focus_idx)
				get_viewport().set_input_as_handled()
				return
			elif ke.keycode == KEY_ESCAPE:
				_close_dialogue_with_bye()
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var jb := event as InputEventJoypadButton
			if jb.button_index == JOY_BUTTON_DPAD_UP:
				_move_dialogue_focus(-1)
				get_viewport().set_input_as_handled()
				return
			elif jb.button_index == JOY_BUTTON_DPAD_DOWN:
				_move_dialogue_focus(1)
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("soe_interact"):
			_choose_dialogue_option(_dialogue_focus_idx)
			get_viewport().set_input_as_handled()
			return
		elif event.is_action_pressed("soe_hop") or event.is_action_pressed("soe_pause"):
			_close_dialogue_with_bye()
			get_viewport().set_input_as_handled()
			return
		return

	if event.is_action_pressed("soe_journal") and not state.is_paused:
		_open_journal_tab(0)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("soe_gear") and not state.is_paused:
		_open_journal_tab(1)
		get_viewport().set_input_as_handled()
		return

	if _pause_panel and _pause_panel.visible:
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var jb_p := event as InputEventJoypadButton
			if jb_p.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP]:
				_move_pause_focus(-1)
				get_viewport().set_input_as_handled()
				return
			elif jb_p.button_index in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN]:
				_move_pause_focus(1)
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventKey and (event as InputEventKey).pressed:
			var ke_p := event as InputEventKey
			if ke_p.keycode in [KEY_LEFT, KEY_A, KEY_UP, KEY_W]:
				_move_pause_focus(-1)
				get_viewport().set_input_as_handled()
				return
			elif ke_p.keycode in [KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S]:
				_move_pause_focus(1)
				get_viewport().set_input_as_handled()
				return
			elif ke_p.keycode in [KEY_ENTER, KEY_SPACE]:
				_activate_pause_focus()
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("soe_interact"):
			_activate_pause_focus()
			get_viewport().set_input_as_handled()
			return
		elif event.is_action_pressed("soe_pause") or event.is_action_pressed("soe_hop"):
			_toggle_pause()
			get_viewport().set_input_as_handled()
			return
		return

	if event.is_action_pressed("soe_pause"):
		_toggle_pause()
		get_viewport().set_input_as_handled()


func set_target_prompt(_target_name: String, prompt_text: String, is_enemy: bool) -> void:
	_last_prompt = prompt_text
	_last_is_enemy = is_enemy
	_refresh_prompt()


func _refresh_prompt() -> void:
	if _prompt_panel == null or state == null:
		return
	if _last_prompt == "" or state.in_title_screen or state.is_paused or _dialogue_menu_active:
		_prompt_panel.visible = false
		return
	_prompt_panel.visible = true
	var prefix := ""
	if _last_is_enemy:
		prefix = ("[%s] " % String(state.call("pad_btn", "attack"))) if state.input_mode == "gamepad" else "[Left-Click / F] "
		_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.48))
	else:
		prefix = ("[%s] " % String(state.call("pad_btn", "interact"))) if state.input_mode == "gamepad" else "[Click / E] "
		_prompt_label.add_theme_color_override("font_color", COL_GOLD)
	var new_txt := prefix + _last_prompt
	if _prompt_label.text != new_txt:
		_prompt_label.text = new_txt
		_prompt_panel.reset_size()


func _pick_portrait_kind(speaker: String, text: String) -> String:
	var sp := speaker.to_lower()
	var tx := text.to_lower()
	if "aldric" in sp:
		return "aldric_living"
	if "corvus" in sp or "corvus" in tx or "ferryman" in tx:
		return "corvus"
	if "borin" in sp or "borin" in tx or "forgemaster" in tx:
		return "borin"
	if "lyra" in sp or "lyra" in tx or "astronomer" in tx:
		return "lyra"
	if "morgrim" in sp or "morgrim" in tx or "dredge" in tx or "hydra" in sp or "vane" in sp:
		return "morgrim"
	if "ignis" in sp or "ignis" in tx or "molten warden" in tx or "pyroclast" in sp or "krag" in sp:
		return "ignis"
	if "valkor" in sp or "valkor" in tx or "frost sovereign" in tx or "skadi" in sp or "soren" in sp:
		return "valkor"
	if "malakor" in sp or "malakor" in tx or "eclipse usurper" in tx or "seraph" in sp or "solarius" in sp:
		return "malakor"
	if "hollow warden" in sp or "aurelion" in sp or "kaelen" in sp:
		return "spriggan"
	if "wishing well" in sp:
		return "wishing_well"
	if "garrick" in sp or "garrick" in tx:
		return "garrick"
	if "bram" in sp or "bram" in tx:
		return "bram"
	if "torin" in sp or "torin" in tx:
		return "torin"
	if "mouser" in sp or "mouser" in tx or "village cat" in tx:
		return "cat"
	if "aldric" in tx:
		return "aldric_living" if (state != null and bool(state.flags.get("aldric_restored", false))) else "aldric_stone"
	if "kieran" in sp or "kieran" in tx or "starlight" in tx:
		return "kieran"
	if "spriggan" in sp or "spriggan" in tx or "stalker" in sp or "stalker" in tx:
		return "spriggan"
	if "rowan" in sp or "rowan" in tx:
		return "rowan"
	return "narrator"


func _show_narration(speaker: String, text: String, duration: float) -> void:
	if _narrator_panel == null:
		return
	_dialogue_speaker_name = speaker.to_upper()
	_speaker_label.text = _dialogue_speaker_name
	_narrator_label.text = text
	if _portrait_rect != null:
		_portrait_rect.texture = Tex.get_portrait(_pick_portrait_kind(speaker, text))
	if _dialogue_opts_box != null and not _dialogue_menu_active:
		_dialogue_opts_box.visible = false
		_narrator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narrate_pos_inited = false
	_narrator_panel.visible = true
	_narrator_timer = duration
	_position_eye_level_panels(1.0)


func _open_dialogue_menu(speaker: String, text: String, options: Array, _world_pos: Vector3) -> void:
	if _narrator_panel == null or _dialogue_opts_box == null:
		return
	_dialogue_menu_active = true
	_dialogue_options_data = options
	_dialogue_focus_idx = 0
	_dialogue_speaker_name = speaker.to_upper()
	_speaker_label.text = _dialogue_speaker_name
	_narrator_label.text = text
	if _portrait_rect != null:
		_portrait_rect.texture = Tex.get_portrait(_pick_portrait_kind(speaker, text))

	for c in _dialogue_opts_box.get_children():
		c.queue_free()
	_dialogue_opt_btns.clear()

	for i in options.size():
		var opt: Dictionary = options[i]
		var btn := Button.new()
		btn.text = "[%d] %s" % [i + 1, String(opt.get("label", "..."))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(352, 30)
		btn.add_theme_font_size_override("font_size", 13)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.focus_mode = Control.FOCUS_NONE
		var cap_i := i
		btn.pressed.connect(func() -> void: _choose_dialogue_option(cap_i))
		_dialogue_opts_box.add_child(btn)
		_dialogue_opt_btns.append(btn)

	_refresh_dialogue_btn_styles()
	_dialogue_opts_box.visible = true
	_narrator_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_narrator_panel.visible = true
	_narrator_timer = 999.0
	_narrate_pos_inited = false
	_sync_mouse_capture_for_ui(true)
	_refresh_prompt()
	_position_eye_level_panels(1.0)


func _refresh_dialogue_btn_styles() -> void:
	for i in _dialogue_opt_btns.size():
		var b := _dialogue_opt_btns[i]
		var sel := (i == _dialogue_focus_idx)
		var bg := Color(0.24, 0.18, 0.10, 0.96) if sel else Color(0.10, 0.11, 0.17, 0.94)
		var brd := Color(1.0, 0.88, 0.48) if sel else Color(0.56, 0.46, 0.28, 0.80)
		b.add_theme_stylebox_override("normal", _make_button_style(bg, brd))
		b.add_theme_stylebox_override("hover", _make_button_style(Color(0.28, 0.21, 0.12, 0.98), Color(1.0, 0.92, 0.62)))
		b.add_theme_stylebox_override("pressed", _make_button_style(bg, Color.WHITE))
		b.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78) if sel else COL_TEXT)


func _move_dialogue_focus(step: int) -> void:
	if _dialogue_opt_btns.is_empty():
		return
	_dialogue_focus_idx = posmod(_dialogue_focus_idx + step, _dialogue_opt_btns.size())
	if state != null:
		state.play_sfx("ui_click", 0.55)
	_refresh_dialogue_btn_styles()


func _choose_dialogue_option(idx: int) -> void:
	if idx < 0 or idx >= _dialogue_options_data.size() or state == null:
		return
	_dialogue_focus_idx = idx
	_refresh_dialogue_btn_styles()
	var opt: Dictionary = _dialogue_options_data[idx]
	state.play_sfx("ui_click", 0.65)
	var kind := String(opt.get("kind", "reply"))
	if kind == "hint":
		var pair: Dictionary = state.get_opt_in_hint_pair()
		_narrator_label.text = String(pair.get("text", ""))
		state.play_voice(String(pair.get("voice", "")), 1.14)
	elif kind == "callback":
		var cb = opt.get("cb")
		if cb is Callable and (cb as Callable).is_valid():
			(cb as Callable).call()
	elif kind == "bye" or kind == "close":
		var bye_txt := String(opt.get("reply", ""))
		var bye_v := String(opt.get("voice", ""))
		var sp_name := _dialogue_speaker_name
		state.close_npc_dialogue()
		if bye_txt != "":
			if bye_v != "":
				state.speak(bye_txt, sp_name, bye_v, 4.5)
			else:
				state.narrate(bye_txt, sp_name, 4.0)
	else:
		var reply_txt := String(opt.get("reply", ""))
		var reply_v := String(opt.get("voice", ""))
		if reply_txt != "":
			_narrator_label.text = reply_txt
		if reply_v != "":
			state.play_voice(reply_v, 1.14)


func _close_dialogue_with_bye() -> void:
	for i in _dialogue_options_data.size():
		if String((_dialogue_options_data[i] as Dictionary).get("kind", "")) == "bye":
			_choose_dialogue_option(i)
			return
	if state != null:
		state.close_npc_dialogue()


func _on_dialogue_closed() -> void:
	_dialogue_menu_active = false
	_dialogue_options_data.clear()
	_dialogue_opt_btns.clear()
	if _dialogue_opts_box != null:
		_dialogue_opts_box.visible = false
	if _narrator_panel != null:
		_narrator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_narrator_panel.visible = false
		_narrator_panel.reset_size()
		_narrator_timer = 0.0
	if state != null and not state.in_title_screen and not state.is_paused:
		_sync_mouse_capture_for_ui(false)
	_refresh_prompt()


func _show_zone_banner(title: String, subtitle: String) -> void:
	if _zone_banner == null:
		return
	if _boss_panel != null and _boss_panel.visible:
		return
	_zone_title_lbl.text = title
	_zone_sub_lbl.text = subtitle
	_zone_banner.modulate.a = 0.0
	_zone_banner.visible = true
	_zone_banner_timer = 3.8


func _on_boss_status_changed(active: bool, bname: String, bhp: float, bmax: float) -> void:
	if _boss_panel == null:
		return
	_boss_panel.visible = active and bhp > 0.0
	if active and _zone_banner:
		_zone_banner.visible = false
		_zone_banner_timer = 0.0
	if active:
		var bn := bname.to_lower()
		var subtitle := "CURSED KEEPER OF IRON"
		var bar_col := Color(0.84, 0.16, 0.42, 0.96)
		var border_col := Color(0.92, 0.36, 0.94, 0.85)
		if "morgrim" in bn:
			subtitle = "LORD OF THE BLIGHTED MARSH"
			bar_col = Color(0.18, 0.84, 0.62, 0.96)
			border_col = Color(0.28, 0.94, 0.74, 0.88)
		elif "aurelion" in bn:
			subtitle = "MYSTICAL STAG-WRAITH OF SOLMERE"
			bar_col = Color(0.76, 0.92, 0.36, 0.96)
			border_col = Color(0.90, 1.0, 0.54, 0.90)
		elif "hydra" in bn:
			subtitle = "MYSTICAL BOG LEVIATHAN"
			bar_col = Color(0.20, 0.90, 0.50, 0.96)
			border_col = Color(0.38, 1.0, 0.66, 0.90)
		elif "pyroclast" in bn:
			subtitle = "MYSTICAL MAGMA WYRM"
			bar_col = Color(1.0, 0.48, 0.10, 0.96)
			border_col = Color(1.0, 0.72, 0.24, 0.90)
		elif "skadi" in bn:
			subtitle = "MYSTICAL GLACIER CHIMERA"
			bar_col = Color(0.42, 0.88, 1.0, 0.96)
			border_col = Color(0.68, 0.96, 1.0, 0.90)
		elif "seraph" in bn:
			subtitle = "MYSTICAL WINGED ECLIPSE GRIFFIN"
			bar_col = Color(0.92, 0.66, 0.26, 0.96)
			border_col = Color(1.0, 0.82, 0.42, 0.92)
		elif "ignis" in bn:
			subtitle = "MOLTEN WARDEN OF KHAZ-DURN"
			bar_col = Color(0.96, 0.42, 0.12, 0.96)
			border_col = Color(1.0, 0.62, 0.22, 0.90)
		elif "valkor" in bn:
			subtitle = "SOVEREIGN OF THE FROZEN SPIRE"
			bar_col = Color(0.28, 0.82, 0.98, 0.96)
			border_col = Color(0.56, 0.94, 1.0, 0.90)
		elif "malakor" in bn:
			subtitle = "USURPER OF THE ETERNAL MASK"
			bar_col = Color(0.96, 0.76, 0.24, 0.96)
			border_col = Color(1.0, 0.84, 0.36, 0.92)
		elif "kaelen" in bn or "vane" in bn or "krag" in bn or "soren" in bn or "solarius" in bn:
			subtitle = "SIDE-QUEST DUNGEON GUARDIAN"
			bar_col = Color(0.76, 0.34, 0.96, 0.96)
			border_col = Color(1.0, 0.82, 0.36, 0.92)
		_boss_name_lbl.text = "%s  —  %s" % [bname.to_upper(), subtitle]
		_boss_bar_fill.color = bar_col
		_boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.92), border_col, 8, 2))
		var frac := clampf(bhp / maxf(1.0, bmax), 0.0, 1.0)
		_boss_bar_fill.anchor_right = frac


func _on_hit_feedback(kind: String) -> void:
	if _feedback_flash == null:
		return
	if kind == "hurt":
		_feedback_col = Color(0.86, 0.12, 0.14)
		_feedback_alpha = 0.28
	elif kind == "parry":
		_feedback_col = Color(1.0, 0.86, 0.34)
		_feedback_alpha = 0.26
	elif kind == "sun_sight":
		_feedback_col = Color(0.50, 0.86, 1.0)
		_feedback_alpha = 0.18
	else:
		_feedback_col = Color(0.32, 0.92, 0.64)
		_feedback_alpha = 0.16
	_feedback_flash.visible = true


func _make_panel_style(bg: Color = COL_BG, border: Color = COL_BORDER, radius: int = 8, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _make_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := _make_panel_style(bg, border, 6, 2)
	sb.content_margin_left = 13
	sb.content_margin_right = 13
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _style_button(btn: Button, accent: bool = false) -> void:
	var n_bg := Color(0.24, 0.17, 0.09, 0.94) if accent else Color(0.10, 0.11, 0.17, 0.90)
	var h_bg := Color(0.36, 0.25, 0.12, 0.98) if accent else Color(0.18, 0.19, 0.28, 0.96)
	var brd := COL_GOLD if accent else COL_BORDER
	btn.add_theme_stylebox_override("normal", _make_button_style(n_bg, brd))
	btn.add_theme_stylebox_override("hover", _make_button_style(h_bg, Color(1.0, 0.90, 0.62)))
	btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.14, 0.11, 0.08, 0.98), COL_GOLD))
	btn.add_theme_stylebox_override("focus", _make_button_style(h_bg, Color(1.0, 0.90, 0.62)))
	btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78) if accent else COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_NONE


func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	add_child(_hud_root)

	# Full-screen subtle damage / Sun-Parry / Sun-Sight atmospheric flash overlay
	_feedback_flash = ColorRect.new()
	_feedback_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feedback_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_flash.visible = false
	_hud_root.add_child(_feedback_flash)

	# Top-Center AAA Brass Compass Ribbon!
	var comp_wrap := CenterContainer.new()
	comp_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	comp_wrap.offset_top = 14
	comp_wrap.offset_bottom = 44
	comp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(comp_wrap)
	var cr := _CompassRibbon.new()
	cr.state_ref = state
	cr.custom_minimum_size = Vector2(360, 28)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comp_wrap.add_child(cr)
	_compass_ribbon = cr

	# Upper-Center Gilded Zone Discovery Title Banner!
	var zb_center := CenterContainer.new()
	zb_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	zb_center.offset_top = 66
	zb_center.offset_bottom = 144
	zb_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(zb_center)
	_zone_banner = PanelContainer.new()
	_zone_banner.custom_minimum_size = Vector2(460, 0)
	_zone_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.05, 0.09, 0.84), COL_GOLD, 10, 2))
	_zone_banner.visible = false
	_zone_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zb_center.add_child(_zone_banner)
	var zb_vb := VBoxContainer.new()
	zb_vb.add_theme_constant_override("separation", 2)
	zb_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_banner.add_child(zb_vb)
	_zone_title_lbl = Label.new()
	_zone_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_title_lbl.add_theme_font_size_override("font_size", 20)
	_zone_title_lbl.add_theme_color_override("font_color", COL_GOLD)
	zb_vb.add_child(_zone_title_lbl)
	_zone_sub_lbl = Label.new()
	_zone_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_sub_lbl.add_theme_font_size_override("font_size", 12)
	_zone_sub_lbl.add_theme_color_override("font_color", COL_MUTED)
	zb_vb.add_child(_zone_sub_lbl)

	# Upper-Center AAA Mini-Boss Health Bar (Hollow Warden of Solmere!)
	var boss_center := CenterContainer.new()
	boss_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_center.offset_top = 60
	boss_center.offset_bottom = 118
	boss_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(boss_center)
	_boss_panel = PanelContainer.new()
	_boss_panel.custom_minimum_size = Vector2(540, 0)
	_boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.05, 0.11, 0.90), Color(0.92, 0.36, 0.94, 0.85), 8, 2))
	_boss_panel.visible = false
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_center.add_child(_boss_panel)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 5)
	_boss_panel.add_child(bvb)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 13)
	_boss_name_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.56))
	bvb.add_child(_boss_name_lbl)
	var bar_bg := Panel.new()
	bar_bg.custom_minimum_size = Vector2(500, 14)
	bar_bg.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.06, 0.12, 0.96), COL_GOLD, 4, 1))
	bvb.add_child(bar_bg)
	_boss_bar_fill = ColorRect.new()
	_boss_bar_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_bar_fill.color = Color(0.84, 0.16, 0.42, 0.96)
	bar_bg.add_child(_boss_bar_fill)
	var boss_gloss := ColorRect.new()
	boss_gloss.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_gloss.offset_bottom = 5
	boss_gloss.color = Color(1.0, 1.0, 1.0, 0.24)
	boss_gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_fill.add_child(boss_gloss)

	var tl := PanelContainer.new()
	tl.position = Vector2(16, 16)
	tl.custom_minimum_size = Vector2(380, 0)
	tl.add_theme_stylebox_override("panel", _make_panel_style())
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tl)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 5)
	tl.add_child(tl_vb)

	var title_row := HBoxContainer.new()
	tl_vb.add_child(title_row)
	_realm_lbl = Label.new()
	_realm_lbl.text = "THE VALE OF SOLMERE (CH. I)"
	_realm_lbl.add_theme_font_size_override("font_size", 13)
	_realm_lbl.add_theme_color_override("font_color", COL_GOLD)
	title_row.add_child(_realm_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(spacer)

	_pip_hdr_lbl = Label.new()
	_pip_hdr_lbl.text = "SHARDS "
	_pip_hdr_lbl.add_theme_font_size_override("font_size", 11)
	_pip_hdr_lbl.add_theme_color_override("font_color", COL_MUTED)
	title_row.add_child(_pip_hdr_lbl)

	for i in range(4):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(13, 13)
		pip.color = Color(0.20, 0.22, 0.30)
		title_row.add_child(pip)
		_rune_pips.append(pip)

	_obj_label = Label.new()
	_obj_label.text = "Investigate the glowing crater ahead."
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.add_theme_font_size_override("font_size", 14)
	_obj_label.add_theme_color_override("font_color", COL_TEXT)
	tl_vb.add_child(_obj_label)

	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 12)
	tl_vb.add_child(gear_row)
	_weapon_label = Label.new()
	_weapon_label.add_theme_font_size_override("font_size", 12)
	_weapon_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.96))
	gear_row.add_child(_weapon_label)
	_coins_label = Label.new()
	_coins_label.add_theme_font_size_override("font_size", 12)
	_coins_label.add_theme_color_override("font_color", COL_GOLD)
	gear_row.add_child(_coins_label)
	_blessing_label = Label.new()
	_blessing_label.text = "WIND-STEP!"
	_blessing_label.add_theme_font_size_override("font_size", 12)
	_blessing_label.add_theme_color_override("font_color", Color(0.45, 0.96, 0.74))
	_blessing_label.visible = false
	gear_row.add_child(_blessing_label)

	var tr := HBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -580
	tr.offset_top = 16
	tr.offset_right = -16
	tr.offset_bottom = 54
	tr.alignment = BoxContainer.ALIGNMENT_END
	tr.add_theme_constant_override("separation", 6)
	_hud_root.add_child(tr)

	var badge_panel := PanelContainer.new()
	badge_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.10, 0.16, 0.82), Color(0.45, 0.56, 0.82, 0.65), 6, 1))
	tr.add_child(badge_panel)
	_input_badge = Label.new()
	_input_badge.text = "Mouse & Keyboard"
	_input_badge.add_theme_font_size_override("font_size", 12)
	_input_badge.add_theme_color_override("font_color", Color(0.76, 0.86, 1.0))
	badge_panel.add_child(_input_badge)

	var map_btn := Button.new()
	map_btn.text = "Map [M]"
	map_btn.add_theme_font_size_override("font_size", 12)
	_style_button(map_btn, true)
	map_btn.pressed.connect(func() -> void: _open_journal_tab(0))
	tr.add_child(map_btn)

	var gear_btn := Button.new()
	gear_btn.text = "Relics [G]"
	gear_btn.add_theme_font_size_override("font_size", 12)
	_style_button(gear_btn)
	gear_btn.pressed.connect(func() -> void: _open_journal_tab(1))
	tr.add_child(gear_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "Audio: On"
	_mute_btn.add_theme_font_size_override("font_size", 12)
	_style_button(_mute_btn)
	_mute_btn.pressed.connect(func() -> void:
		if state != null and state.audio != null:
			var muted: bool = state.audio.toggle_mute()
			_mute_btn.text = "Audio: Muted" if muted else "Audio: On"
	)
	tr.add_child(_mute_btn)

	var help_btn := Button.new()
	help_btn.text = "Menu"
	help_btn.add_theme_font_size_override("font_size", 12)
	_style_button(help_btn)
	help_btn.pressed.connect(_toggle_pause)
	tr.add_child(help_btn)

	var bl := HBoxContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 18
	bl.offset_top = -114
	bl.offset_right = 248
	bl.offset_bottom = -16
	bl.add_theme_constant_override("separation", 12)
	_hud_root.add_child(bl)

	var hp_orb := Panel.new()
	hp_orb.custom_minimum_size = Vector2(94, 94)
	hp_orb.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	hp_orb.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.04, 0.06, 0.94), COL_BORDER, 47, 3))
	bl.add_child(hp_orb)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.72, 0.11, 0.16, 0.95)
	_hp_fill.size = Vector2(94, 94)
	hp_orb.add_child(_hp_fill)

	var hpg := _GlassOrbOverlay.new()
	hpg.set_anchors_preset(Control.PRESET_FULL_RECT)
	hpg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hpg.liquid_hi = Color(1.0, 0.56, 0.56, 0.70)
	hpg.rim_col = Color(0.84, 0.66, 0.34, 0.94)
	hp_orb.add_child(hpg)
	_hp_gloss = hpg

	_hp_text = Label.new()
	_hp_text.text = "HP\n100"
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_text.add_theme_font_size_override("font_size", 14)
	_hp_text.add_theme_color_override("font_color", Color.WHITE)
	_hp_text.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	_hp_text.add_theme_constant_override("shadow_offset_x", 1)
	_hp_text.add_theme_constant_override("shadow_offset_y", 1)
	hp_orb.add_child(_hp_text)

	var mp_orb := Panel.new()
	mp_orb.custom_minimum_size = Vector2(94, 94)
	mp_orb.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	mp_orb.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.16, 0.94), COL_GOLD, 47, 3))
	bl.add_child(mp_orb)

	_mp_fill = ColorRect.new()
	_mp_fill.color = Color(0.46, 0.28, 0.88, 0.94)
	_mp_fill.size = Vector2(94, 94)
	mp_orb.add_child(_mp_fill)

	var mpg := _GlassOrbOverlay.new()
	mpg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mpg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mpg.liquid_hi = Color(0.82, 0.70, 1.0, 0.72)
	mpg.rim_col = COL_GOLD
	mp_orb.add_child(mpg)
	_mp_gloss = mpg

	_shard_btn = Button.new()
	_shard_btn.flat = true
	_shard_btn.text = "SHARD\n[Q]"
	_shard_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shard_btn.add_theme_font_size_override("font_size", 12)
	_shard_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	_shard_btn.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	_shard_btn.add_theme_constant_override("shadow_offset_x", 1)
	_shard_btn.add_theme_constant_override("shadow_offset_y", 1)
	_shard_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_shard_btn.pressed.connect(func() -> void:
		var p := get_tree().get_first_node_in_group("soe_player") as Node3D
		if p and state != null:
			state.trigger_sun_sight(p.global_position)
	)
	mp_orb.add_child(_shard_btn)

	# Live Skill-Based Sun-Parry / Shield Guard Indicator Pill right above HP & Sun-Sight orbs!
	_guard_badge_panel = PanelContainer.new()
	_guard_badge_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_guard_badge_panel.offset_left = 22
	_guard_badge_panel.offset_top = -152
	_guard_badge_panel.offset_right = 216
	_guard_badge_panel.offset_bottom = -120
	_guard_badge_panel.visible = false
	_guard_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guard_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.24, 0.18, 0.05, 0.94), COL_GOLD, 8, 2))
	_hud_root.add_child(_guard_badge_panel)
	_guard_badge_lbl = Label.new()
	_guard_badge_lbl.text = "SUN-PARRY READY!"
	_guard_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guard_badge_lbl.add_theme_font_size_override("font_size", 12)
	_guard_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.54))
	_guard_badge_panel.add_child(_guard_badge_lbl)

	# Subtle Center Aiming Dot for Modern Trackpad / Mouse-Look!
	var aim_center := CenterContainer.new()
	aim_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	aim_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(aim_center)
	_aim_reticle = Panel.new()
	_aim_reticle.custom_minimum_size = Vector2(8, 8)
	_aim_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim_reticle.add_theme_stylebox_override("panel", _make_panel_style(Color(1.0, 0.94, 0.72, 0.65), Color(0.10, 0.08, 0.14, 0.85), 4, 1))
	_aim_reticle.visible = false
	aim_center.add_child(_aim_reticle)

	# Eye-Level Floating Interaction Prompt (freely positioned near the 3D object!)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.13, 0.92), COL_GOLD, 18, 2))
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.add_theme_color_override("font_color", COL_GOLD)
	_prompt_panel.add_child(_prompt_label)

	# Off-Center Side-Docked Dialogue / Pickup Box (stays out of center screen view!)
	_narrator_panel = PanelContainer.new()
	_narrator_panel.custom_minimum_size = Vector2(388, 0)
	_narrator_panel.size = Vector2(396, 92)
	_narrator_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.06, 0.11, 0.93), COL_GOLD, 10, 2))
	_narrator_panel.visible = false
	_narrator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_narrator_panel)

	var nar_outer := VBoxContainer.new()
	nar_outer.add_theme_constant_override("separation", 8)
	nar_outer.mouse_filter = Control.MOUSE_FILTER_PASS
	_narrator_panel.add_child(nar_outer)

	var nar_hb := HBoxContainer.new()
	nar_hb.add_theme_constant_override("separation", 10)
	nar_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nar_outer.add_child(nar_hb)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(58, 58)
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.texture = Tex.get_portrait("narrator")
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nar_hb.add_child(_portrait_rect)

	var nar_vb := VBoxContainer.new()
	nar_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nar_vb.add_theme_constant_override("separation", 3)
	nar_hb.add_child(nar_vb)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 11)
	_speaker_label.add_theme_color_override("font_color", COL_GOLD)
	nar_vb.add_child(_speaker_label)

	_narrator_label = Label.new()
	_narrator_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narrator_label.custom_minimum_size = Vector2(292, 0)
	_narrator_label.add_theme_font_size_override("font_size", 14)
	_narrator_label.add_theme_color_override("font_color", COL_TEXT)
	nar_vb.add_child(_narrator_label)

	_dialogue_opts_box = VBoxContainer.new()
	_dialogue_opts_box.add_theme_constant_override("separation", 5)
	_dialogue_opts_box.visible = false
	nar_outer.add_child(_dialogue_opts_box)

	# Clean Compact Bottom Satchel Bar (uncluttered!)
	var bc := VBoxContainer.new()
	bc.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bc.offset_left = 240
	bc.offset_right = -240
	bc.offset_top = -100
	bc.offset_bottom = -14
	bc.alignment = BoxContainer.ALIGNMENT_END
	bc.add_theme_constant_override("separation", 6)
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bc)

	_selected_banner_panel = PanelContainer.new()
	_selected_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.11, 0.90), Color(0.84, 0.68, 0.34, 0.78), 8, 1))
	_selected_banner_panel.visible = false
	_selected_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc.add_child(_selected_banner_panel)

	_selected_banner = Label.new()
	_selected_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selected_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_selected_banner.add_theme_font_size_override("font_size", 12)
	_selected_banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64))
	_selected_banner_panel.add_child(_selected_banner)

	var inv_panel := PanelContainer.new()
	inv_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.11, 0.88), COL_BORDER, 8, 2))
	bc.add_child(inv_panel)

	var inv_outer := HBoxContainer.new()
	inv_outer.alignment = BoxContainer.ALIGNMENT_CENTER
	inv_outer.add_theme_constant_override("separation", 8)
	inv_panel.add_child(inv_outer)

	_inv_hint_label = Label.new()
	_inv_hint_label.text = "SATCHEL:"
	_inv_hint_label.add_theme_font_size_override("font_size", 12)
	_inv_hint_label.add_theme_color_override("font_color", COL_MUTED)
	inv_outer.add_child(_inv_hint_label)

	_inv_bar = HBoxContainer.new()
	_inv_bar.add_theme_constant_override("separation", 6)
	inv_outer.add_child(_inv_bar)


func _rebuild_inventory() -> void:
	if _inv_bar == null or state == null:
		return
	for ch in _inv_bar.get_children():
		ch.queue_free()

	if state.inventory.is_empty():
		var empty_lbl := Label.new()
		var i_btn: String = String(state.call("pad_btn", "interact")) if state.has_method("pad_btn") else "✕ / A"
		empty_lbl.text = "(Empty — press %s near items to gather them)" % i_btn if state.input_mode == "gamepad" else "(Empty — click or press E near items to gather them)"
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", COL_MUTED)
		_inv_bar.add_child(empty_lbl)
	else:
		for idx in state.inventory.size():
			var item_id: String = state.inventory[idx]
			var info: Dictionary = state.get_item_def(item_id)
			var selected: bool = (item_id == state.selected_item_id)
			var btn := Button.new()
			var key_lbl := str(idx + 1) if idx < 9 else String(info.get("glyph", "?"))
			btn.text = "[%s] %s" % [key_lbl, String(info.get("short", item_id))]
			btn.tooltip_text = "Key [%s]: %s — %s" % [key_lbl, String(info.get("name", item_id)), String(info.get("desc", ""))]
			btn.add_theme_font_size_override("font_size", 12)
			var col: Color = info.get("color", COL_GOLD)
			var bg := Color(0.26, 0.20, 0.11, 0.98) if selected else Color(0.11, 0.12, 0.18, 0.94)
			var brd := Color(1.0, 0.90, 0.55) if selected else col.darkened(0.25)
			btn.add_theme_stylebox_override("normal", _make_button_style(bg, brd))
			btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.22, 0.20, 0.28, 0.98), Color(1.0, 0.92, 0.65)))
			btn.add_theme_stylebox_override("pressed", _make_button_style(bg, Color.WHITE))
			btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82) if selected else col.lightened(0.32))
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.focus_mode = Control.FOCUS_NONE
			btn.pressed.connect(func() -> void:
				state.play_sfx("ui_click")
				if bool(info.get("consumable", false)) and state.selected_item_id == item_id:
					state.use_item_on_self(item_id)
				else:
					state.select_item(item_id)
			)
			var cap_iid := item_id
			btn.mouse_entered.connect(func() -> void:
				_hovered_item_id = cap_iid
				_refresh_selected_banner()
			)
			btn.mouse_exited.connect(func() -> void:
				if _hovered_item_id == cap_iid:
					_hovered_item_id = ""
					_refresh_selected_banner()
			)
			_inv_bar.add_child(btn)

	_refresh_selected_banner()
	_refresh_prompt()


func _refresh_selected_banner() -> void:
	if _selected_banner == null or state == null:
		return
	var show_id := _hovered_item_id if _hovered_item_id != "" else String(state.selected_item_id)
	if show_id != "":
		var sinfo: Dictionary = state.get_item_def(show_id)
		var nm := String(sinfo.get("name", show_id))
		var desc := String(sinfo.get("desc", ""))
		var is_cons := bool(sinfo.get("consumable", false))
		var cue := ""
		if state.input_mode == "gamepad":
			var ib := String(state.call("pad_btn", "interact")) if state.has_method("pad_btn") else "✕ / A"
			cue = "[Press D-Pad ↑ to Use]" if is_cons else ("[Key Relic — Press %s on World Object]" % ib)
		else:
			cue = "[Press X / Click Twice to Use]" if is_cons else "[Key Relic — Press E on World Object]"
		_selected_banner.text = "%s %s — %s" % [nm, cue, desc]
		if _selected_banner_panel:
			_selected_banner_panel.visible = true
	else:
		if _selected_banner_panel:
			_selected_banner_panel.visible = false


func _refresh_hud() -> void:
	if _obj_label == null or state == null:
		return
	if _realm_lbl != null:
		var ch := int(state.current_chapter)
		var rnames := {
			1: "THE VALE OF SOLMERE (CH. I)",
			2: "THE BLIGHTED MARSHES (CH. II)",
			3: "EMBER FORGES OF KHAZ-DURN (CH. III)",
			4: "FROZEN SPIRE OF BOREAS (CH. IV)",
			5: "HIGH CASTLE SANCTUARY (CH. V)",
		}
		if bool(state.in_dungeon) and String(state.active_dungeon_name) != "":
			_realm_lbl.text = "DUNGEON: " + String(state.active_dungeon_name).to_upper()
		else:
			_realm_lbl.text = String(rnames.get(ch, "THE VALE OF SOLMERE"))
	_obj_label.text = state.current_objective
	var dmg_now: int = int(round(float(state.get_weapon_damage())))
	_weapon_label.text = "Blade: %s (%d Dmg)" % [state.get_weapon_name(), dmg_now]
	_weapon_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.36) if state.weapon_tier >= 3 else (Color(0.62, 0.90, 1.0) if state.weapon_tier == 2 else Color(0.76, 0.84, 0.96)))
	var upg_n: int = int(state.call("get_upgrade_count"))
	_coins_label.text = ("Gold: %d  ·  Upgrades: %d" % [state.coins, upg_n]) if upg_n > 0 else ("Gold: %d" % state.coins)
	_blessing_label.visible = state.speed_blessing_timer > 0.0

	if int(state.current_chapter) == 1 and not bool(state.flags.get("portal_open", false)):
		if _pip_hdr_lbl:
			_pip_hdr_lbl.text = "RUNES "
		var pip_colors := [Color(1.0, 0.78, 0.28), Color(0.58, 0.82, 1.0), Color(0.84, 0.58, 1.0)]
		for i in range(4):
			_rune_pips[i].visible = i < 3
			if i < 3:
				if i < state.placed_runes.size():
					_rune_pips[i].color = pip_colors[i]
				elif i < state.placed_runes.size() + state.count_runes_in_inventory():
					_rune_pips[i].color = pip_colors[i].darkened(0.45)
				else:
					_rune_pips[i].color = Color(0.20, 0.22, 0.30)
	else:
		if _pip_hdr_lbl:
			_pip_hdr_lbl.text = "SHARDS "
		var shard_cols := [Color(1.0, 0.84, 0.32), Color(0.32, 0.96, 0.88), Color(1.0, 0.54, 0.16), Color(0.56, 0.92, 1.0)]
		var got := [
			bool(state.has_shard),
			bool(state.flags.get("tide_shard_claimed", false)) or state.has_item("tide_shard"),
			bool(state.flags.get("ember_shard_claimed", false)) or state.has_item("ember_shard"),
			bool(state.flags.get("frost_shard_claimed", false)) or state.has_item("frost_shard"),
		]
		for i in range(4):
			_rune_pips[i].visible = true
			_rune_pips[i].color = shard_cols[i] if got[i] else Color(0.20, 0.22, 0.30)

	var hp_ratio := clampf(state.health / maxf(1.0, float(state.max_health)), 0.0, 1.0)
	_hp_fill.position.y = 94.0 * (1.0 - hp_ratio)
	_hp_fill.size.y = 94.0 * hp_ratio
	if _hp_gloss != null:
		_hp_gloss.set("fill_ratio", hp_ratio)
		_hp_gloss.queue_redraw()
	_hp_text.text = "HP\n%d/%d" % [int(round(state.health)), int(round(float(state.max_health)))]

	var mp_ratio := clampf(state.magic / maxf(1.0, float(state.max_magic)), 0.0, 1.0) if state.has_shard else 0.0
	_mp_fill.position.y = 94.0 * (1.0 - mp_ratio)
	_mp_fill.size.y = 94.0 * mp_ratio
	if _mp_gloss != null:
		_mp_gloss.set("fill_ratio", mp_ratio)
		_mp_gloss.queue_redraw()
	var ss_key := ("[%s]" % String(state.call("pad_btn", "sun_sight"))) if state.input_mode == "gamepad" else "[Q]"
	_shard_btn.text = ("SUN-SIGHT\n" + ss_key) if state.has_shard else "NO SHARD\nYET"

	var plbl: String = String(state.call("get_pad_label")) if state.has_method("get_pad_label") else "Controller"
	if state.input_mode == "gamepad":
		_input_badge.text = plbl
		_inv_hint_label.text = "SATCHEL [D-Pad ◄/► · ↑ Use]:"
	elif state.is_gamepad_connected():
		_input_badge.text = "Mouse/KB (%s Ready)" % plbl.split(" ")[0]
		_inv_hint_label.text = "SATCHEL [1-9 · X Use]:"
	else:
		_input_badge.text = "Mouse & Keyboard"
		_inv_hint_label.text = "SATCHEL [1-9 · X Use]:"
	_refresh_selected_banner()
	_refresh_prompt()


func _build_journal_overlay() -> void:
	_journal_panel = Control.new()
	_journal_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_panel.visible = false
	add_child(_journal_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.74)
	_journal_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 500)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.07, 0.12, 0.96), COL_GOLD, 12, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_journal_hdr = Label.new()
	_journal_hdr.text = "CHRONICLE & MAP OF SOLMERE"
	_journal_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_journal_hdr.add_theme_font_size_override("font_size", 21)
	_journal_hdr.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(_journal_hdr)

	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 10)
	vb.add_child(tab_row)

	_journal_tab_map_btn = Button.new()
	_journal_tab_map_btn.text = "Map & Quest Chronicle  [M]"
	_journal_tab_map_btn.custom_minimum_size = Vector2(240, 32)
	_style_button(_journal_tab_map_btn, true)
	_journal_tab_map_btn.pressed.connect(func() -> void: _set_journal_tab(0))
	tab_row.add_child(_journal_tab_map_btn)

	_journal_tab_gear_btn = Button.new()
	_journal_tab_gear_btn.text = "Gear, Relics & Live Stats  [G]"
	_journal_tab_gear_btn.custom_minimum_size = Vector2(250, 32)
	_style_button(_journal_tab_gear_btn, false)
	_journal_tab_gear_btn.pressed.connect(func() -> void: _set_journal_tab(1))
	tab_row.add_child(_journal_tab_gear_btn)

	# TAB 1: MAP & QUEST CHRONICLE
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 16)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(split)
	_journal_map_page = split

	var mc := _ValleyMapCanvas.new()
	mc.state_ref = state
	mc.custom_minimum_size = Vector2(360, 340)
	split.add_child(mc)
	_map_canvas = mc

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(right_scroll)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 8)
	right_scroll.add_child(right_vb)

	_journal_checklist = Label.new()
	_journal_checklist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_checklist.add_theme_font_size_override("font_size", 13)
	_journal_checklist.add_theme_color_override("font_color", COL_TEXT)
	right_vb.add_child(_journal_checklist)

	# TAB 2: GEAR, RELICS, UPGRADES & EXACT LIVE STATS
	var gsplit := HBoxContainer.new()
	gsplit.add_theme_constant_override("separation", 16)
	gsplit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gsplit.visible = false
	vb.add_child(gsplit)
	_journal_gear_page = gsplit

	var stats_panel := PanelContainer.new()
	stats_panel.custom_minimum_size = Vector2(335, 340)
	stats_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.09, 0.15, 0.94), Color(0.62, 0.52, 0.30, 0.72), 8, 1))
	gsplit.add_child(stats_panel)

	_gear_stats_lbl = Label.new()
	_gear_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear_stats_lbl.add_theme_font_size_override("font_size", 13)
	_gear_stats_lbl.add_theme_color_override("font_color", COL_TEXT)
	stats_panel.add_child(_gear_stats_lbl)

	var relics_scroll := ScrollContainer.new()
	relics_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relics_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gsplit.add_child(relics_scroll)

	var relics_panel := PanelContainer.new()
	relics_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relics_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.09, 0.15, 0.94), Color(0.62, 0.52, 0.30, 0.72), 8, 1))
	relics_scroll.add_child(relics_panel)

	_gear_relics_lbl = Label.new()
	_gear_relics_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear_relics_lbl.add_theme_font_size_override("font_size", 13)
	_gear_relics_lbl.add_theme_color_override("font_color", COL_TEXT)
	relics_panel.add_child(_gear_relics_lbl)

	var close_row := HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_CENTER
	close_row.add_theme_constant_override("separation", 12)
	vb.add_child(close_row)

	var hint_btn := Button.new()
	hint_btn.text = "Stuck? Ask Lumina for a Hint"
	_style_button(hint_btn)
	hint_btn.pressed.connect(func() -> void:
		_toggle_journal()
		if state != null:
			state.play_sfx("wisp_chime", 0.85)
			state.speak_opt_in_hint("Lumina")
	)
	close_row.add_child(hint_btn)

	var close_btn := Button.new()
	close_btn.text = "Close   [M / G / Esc / ○ / B]"
	_style_button(close_btn, true)
	close_btn.pressed.connect(_toggle_journal)
	close_row.add_child(close_btn)


func _open_journal_tab(tab_idx: int) -> void:
	if state == null or state.in_title_screen:
		return
	if _journal_panel.visible and _journal_tab == tab_idx:
		_toggle_journal()
		return
	_journal_tab = tab_idx
	if not _journal_panel.visible:
		_journal_panel.visible = true
		state.is_paused = true
		_sync_mouse_capture_for_ui(true)
	_set_journal_tab(tab_idx)
	_refresh_prompt()


func _set_journal_tab(tab_idx: int) -> void:
	_journal_tab = tab_idx
	if _journal_map_page:
		_journal_map_page.visible = (tab_idx == 0)
	if _journal_gear_page:
		_journal_gear_page.visible = (tab_idx == 1)
	if _journal_tab_map_btn:
		_style_button(_journal_tab_map_btn, tab_idx == 0)
	if _journal_tab_gear_btn:
		_style_button(_journal_tab_gear_btn, tab_idx == 1)
	if tab_idx == 0:
		_refresh_journal()
	else:
		_refresh_gear_sheet()


func _refresh_gear_sheet() -> void:
	if state == null or _gear_stats_lbl == null or _gear_relics_lbl == null:
		return
	if _journal_hdr:
		_journal_hdr.text = "ROWAN'S GEAR, RELICS & LIVE STATS"
	var base_dmg: float = float(state.get_weapon_damage())
	var cleave_dmg: int = int(round(base_dmg * float(state.call("get_combo_finisher_mult"))))
	var parry_mult := 2.55 * (1.12 if bool(state.flags.get("crown_crest_found", false)) else 1.0)
	var parry_crit: int = int(round(base_dmg * parry_mult))
	var dmg_red_pct: int = int(round((1.0 - float(state.call("get_damage_reduction_mult"))) * 100.0))
	var spd_pct: int = int(round(float(state.call("get_move_speed_mult")) * 100.0))
	var parry_win: float = float(state.call("get_parry_window_total"))
	var parry_counter: int = int(round(float(state.call("get_parry_counter_damage"))))
	var dodge_cd: float = float(state.call("get_dodge_cooldown"))
	var m_regen: float = float(state.call("get_magic_regen_rate"))
	var ss_cost: int = int(round(float(state.call("get_sun_sight_cost"))))
	var ss_dur: float = float(state.call("get_sun_sight_duration"))
	var hp_regen := "+1.6 HP/s" if bool(state.flags.get("dungeon_relic_2", false)) else "None"
	var sight_txt := "+10m Fog & Blizzard Sight" if bool(state.has_frostfire_lantern) else "Base Fog Sight"

	var s_lines: Array[String] = [
		"COMBAT & ATTRIBUTES:",
		"  Blade: %s" % state.get_weapon_name(),
		"  Strike: %d Dmg   |   3rd Cleave: %d Dmg" % [int(round(base_dmg)), cleave_dmg],
		"  Parry-Break Crit: %d Dmg" % parry_crit,
		"",
		"DEFENSE & PARRY:",
		"  Health: %d / %d HP   (Regen: %s)" % [int(round(state.health)), int(round(state.max_health)), hp_regen],
		"  Armor Reduction: -%d%% Incoming Damage" % dmg_red_pct,
		"  Sun-Parry Window: %.2fs  (Counter: %s)" % [parry_win, ("%d Dmg + 12 HP" % parry_counter) if parry_counter > 0 else "Stagger"],
		"",
		"MAGIC & MOBILITY:",
		"  Sun-Shard Magic: %d Max  (Regen: %.1f/s)" % [int(round(state.max_magic)), m_regen],
		"  Sun-Sight [Q]: %d Cost  ·  %.1fs Duration" % [ss_cost, ss_dur],
		"  Move Speed: %d%%   |   Dodge Cooldown: %.2fs" % [spd_pct, dodge_cd],
		"  Visibility: %s" % sight_txt,
		"",
		"CAMPAIGN PROGRESS:",
		"  Gold: %d   |   Mask Shards: %d / 4" % [int(state.coins), int(state.get_shard_count())],
		"  Dungeons Cleared: %d / 5   |   Upgrades: %d / 15" % [int(state.call("get_dungeons_cleared_count")), int(state.call("get_upgrade_count"))],
	]
	_gear_stats_lbl.text = "\n".join(s_lines)

	var mk := func(has_it: bool, nm: String, eff: String) -> String:
		return ("  [OWNED]  %s — %s" % [nm, eff]) if has_it else ("  [     ]  %s" % nm)
	var fl: Dictionary = state.flags
	var r_lines: Array[String] = [
		"REALM & CROSS-REALM RELICS:",
		mk.call(bool(state.has_sun_amulet), "Sun-Amulet of Solmere", "+25 Max HP & +3.2/s Magic Regen"),
		mk.call(bool(fl.get("woodland_charm_found", false)), "Woodland Sun-Bell Charm", "+0.08s Sun-Parry Window"),
		mk.call(bool(fl.get("tide_cloak_found", false)), "Tide-Woven Cloak", "+20% Permanent Move Speed"),
		mk.call(bool(fl.get("crown_crest_found", false)), "King Solmere's Crown-Crest", "+30 Max HP & +12% Parry Crit"),
		mk.call(bool(state.has_sun_shield), "Sun-Forged Shield", "+0.10s Parry Window & 84% Block"),
		mk.call(bool(fl.get("ember_vial_found", false)), "Ember-Heart Vial", "+4s Sun-Sight & +3.5/s Magic Regen"),
		mk.call(bool(state.has_golem_ring), "Golem-Heart Ring", "+35 Max HP & Faster Dodge Roll"),
		mk.call(bool(fl.get("frostfire_edge_found", false)), "Frostfire Edge Infusion", "+14 Blade Damage & Frostfire Arc"),
		mk.call(bool(state.has_frostfire_lantern), "Frostfire Lantern", "+10m Fog Sight & Cools Magma Vault"),
		mk.call(bool(state.has_aegis_boreas), "Aegis of Boreas", "-25% All Incoming Damage"),
		"",
		"SIDE-QUEST DUNGEON RELICS (5):",
	]
	for ch_i in range(1, 6):
		var dcfg_g: Dictionary = DungeonsScr.get_chapter_config(ch_i)
		var rid := String(dcfg_g["relic_id"])
		var got_r := bool(fl.get(rid, false))
		r_lines.append(mk.call(got_r, "Ch.%d %s" % [ch_i, String(dcfg_g["relic_name"])], String(dcfg_g["relic_desc"])))

	r_lines.append("")
	r_lines.append("FORGED MAP UPGRADES (%d/15):" % int(state.call("get_upgrade_count")))
	var any_u := false
	for ch_i in range(1, 6):
		var dcfg_u: Dictionary = DungeonsScr.get_chapter_config(ch_i)
		for u_raw in (dcfg_u.get("upgrades", []) as Array):
			var u: Dictionary = u_raw
			if bool(state.call("has_upgrade", String(u["id"]))):
				any_u = true
				r_lines.append("  [FORGED] Ch.%d %s — %s" % [ch_i, String(u["title"]), String(u["short"])])
	if not any_u:
		r_lines.append("  Visit any Map's Upgrade Shrine (gold pin on Map) to spend Gold!")
	_gear_relics_lbl.text = "\n".join(r_lines)


func _sync_mouse_capture_for_ui(ui_open: bool) -> void:
	var player := get_tree().get_first_node_in_group("soe_player")
	if ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif player != null and is_instance_valid(player) and player.has_method("capture_mouse_look"):
		player.call("capture_mouse_look", true)


func _toggle_journal() -> void:
	if state == null or state.in_title_screen:
		return
	var open_now := not _journal_panel.visible
	_journal_panel.visible = open_now
	state.is_paused = open_now
	_sync_mouse_capture_for_ui(open_now)
	if open_now:
		_refresh_journal()
	_refresh_prompt()


func _refresh_journal() -> void:
	if _journal_checklist == null or state == null:
		return
	var mk := func(done: bool, txt: String) -> String:
		return ("  [DONE]  " if done else "  [    ]  ") + txt
	var lines: Array[String] = []
	var ch := int(state.current_chapter)
	if ch == 2:
		if _journal_hdr:
			_journal_hdr.text = "CHRONICLE & MAP — THE BLIGHTED MARSHES (CH. II)"
		lines = [
			"CHAPTER II — THE BLIGHTED MARSHES:",
			mk.call(bool(state.flags.get("corvus_met", false)), "Meet Ferryman Corvus at the Arrival Pier"),
			mk.call(bool(state.flags.get("hydra_defeated", false)), "Slay Mystical Beast: Hydra-Maw (Southern Bayou)"),
			mk.call(int(state.marsh_braziers_lit) >= 3, "Ignite Marsh Fire Beacons (%d/3)" % int(state.marsh_braziers_lit)),
			mk.call(bool(state.flags.get("mirrors_solved", false)), "Solve the Western Moon-Mirror Pool"),
			mk.call(bool(state.flags.get("morgrim_defeated", false)), "Vanquish Morgrim, the Dredge King"),
			mk.call(bool(state.flags.get("tide_shard_claimed", false)), "Claim Tide-Shard & Enter Sunken Deep-Gate"),
			"",
			"SECRETS & CROSS-REALM WONDERS:",
			mk.call(bool(state.has_sun_shield), "Flooded Crypt: Claim the Sun-Forged Shield"),
			mk.call(bool(state.flags.get("ember_vial_found", false)), "Sealed Briar Crypt (Marked with an Ember Glyph...)"),
		]
	elif ch == 3:
		if _journal_hdr:
			_journal_hdr.text = "CHRONICLE & MAP — EMBER FORGES OF KHAZ-DURN (CH. III)"
		lines = [
			"CHAPTER III — THE EMBER FORGES:",
			mk.call(bool(state.flags.get("borin_met", false)), "Speak with Master Forgemaster Borin"),
			mk.call(bool(state.flags.get("sluice_solved", false)), "Solve the 3 Magma Sluice Valves (Read the Pipes!)"),
			mk.call(bool(state.flags.get("pyroclast_defeated", false)), "Slay Mystical Beast: Pyroclast, the Magma Wyrm"),
			mk.call(bool(state.flags.get("solaris_forged", false)), "Forge Solaris Runeblade & Ember Key at Sun-Anvil"),
			mk.call(bool(state.flags.get("forge_vault_open", false)), "Unlock the Obsidian Sanctum Vault Gate"),
			mk.call(bool(state.flags.get("ignis_defeated", false)), "Vanquish Ignis-Vex, the Molten Warden"),
			mk.call(bool(state.flags.get("ember_shard_claimed", false)), "Claim Ember-Shard & Enter Glacier Gate"),
			"",
			"SECRETS & CROSS-REALM WONDERS:",
			mk.call(bool(state.has_golem_ring), "Hall of Four Elements (Read the Rising Reliefs!)"),
			mk.call(bool(state.flags.get("frostfire_edge_found", false)), "Superheated Magma-Glass Vault (Frost Glyph...)"),
			mk.call(int(state.forge_braziers_lit) >= 3, "Kindle Forge Fire Beacons (%d/3)" % int(state.forge_braziers_lit)),
		]
	elif ch == 4:
		if _journal_hdr:
			_journal_hdr.text = "CHRONICLE & MAP — FROZEN SPIRE OF BOREAS (CH. IV)"
		lines = [
			"CHAPTER IV — THE FROZEN SPIRE:",
			mk.call(bool(state.flags.get("lyra_met", false)), "Meet Astronomer Lyra beside her Campfire"),
			mk.call(bool(state.flags.get("star_clock_solved", false)), "Align the Star-Clock to the Sky Arch Symbols"),
			mk.call(bool(state.has_frostfire_lantern), "Claim Frostfire Lantern (+10m Fog Sight Everywhere!)"),
			mk.call(bool(state.flags.get("skadi_defeated", false)), "Slay Mystical Beast: Skadi-Fang, Glacier Chimera"),
			mk.call(bool(state.flags.get("chime_organ_solved", false)), "Solve the Singing Ice Chime Organ"),
			mk.call(bool(state.flags.get("glacier_gate_open", false)), "Shatter the Northern Glacier Gate"),
			mk.call(bool(state.flags.get("valkor_defeated", false)), "Vanquish Valkor, the Frost Sovereign"),
			mk.call(bool(state.flags.get("frost_shard_claimed", false)), "Claim Frost-Shard & Ascend to the High Castle"),
			"",
			"SECRETS OF BOREAS:",
			mk.call(bool(state.has_aegis_boreas), "Claim Aegis of Boreas (-25% Incoming Damage)"),
			mk.call(int(state.frost_beacons_lit) >= 3, "Kindle Frozen Hearth Fire Beacons (%d/3)" % int(state.frost_beacons_lit)),
		]
	elif ch == 5:
		if _journal_hdr:
			_journal_hdr.text = "CHRONICLE & MAP — HIGH CASTLE SANCTUARY (CH. V)"
		lines = [
			"CHAPTER V — THE SANCTUARY OF THE SUN:",
			mk.call(bool(state.flags.get("seraph_defeated", false)), "Slay Mystical Beast: Seraph-Umbra, Eclipse Griffin"),
			mk.call(int(state.flags.get("sanctuary_shards_placed", 0)) >= 4, "Place 4 Mask Shards in the Celestial Nave (%d/4)" % int(state.flags.get("sanctuary_shards_placed", 0))),
			mk.call(bool(state.flags.get("eclipse_seal_0", false)), "Break the West Transept Eclipse Seal"),
			mk.call(bool(state.flags.get("eclipse_seal_1", false)), "Break the East Transept Eclipse Seal"),
			mk.call(bool(state.flags.get("malakor_defeated", false)), "Vanquish Malakor, the Eclipse Usurper"),
			mk.call(bool(state.flags.get("mask_reforged", false)), "Reforge the Mask of Eternity at the Altar!"),
			"",
			"CAMPAIGN PROGRESS:",
			"  Mask Shards: %d / 4   |   Puzzles: %d   |   Max HP: %d" % [state.get_shard_count(), state.puzzles_solved.size(), int(round(state.max_health))],
		]
	else:
		if _journal_hdr:
			_journal_hdr.text = "CHRONICLE & MAP — THE VALE OF SOLMERE (CH. I)"
		lines = [
			"MAIN QUEST — THE SUNSTONE GATE:",
			mk.call(state.has_shard, "Claim the fallen Sun-Shard"),
			mk.call(bool(state.flags.get("sundial_solved", false)), "Rune of Dawn (Repair Village Sun-Dial)"),
			mk.call(bool(state.flags.get("iron_rune_taken", false)), "Rune of Iron (Haunted Watchtower)"),
			mk.call(bool(state.flags.get("aldric_restored", false)), "Rune of Light (Un-Petrify Wizard Aldric)"),
			mk.call(bool(state.flags.get("portal_open", false)), "Unlock Sunstone Gate -> Chapter II (%d/3)" % state.placed_runes.size()),
			"",
			"MYSTICAL BEAST & CROSS-REALM WONDERS:",
			mk.call(bool(state.flags.get("aurelion_defeated", false)), "Slay Mystical Beast: Aurelion (Western Woods)"),
			mk.call(bool(state.flags.get("standing_stones_solved", false)), "Singing Standing Stones (Read the Ring Bands!)"),
			mk.call(bool(state.flags.get("kieran_blade_found", false)), "Secret: Kieran's Starlight Blade (Watermill)"),
			mk.call(bool(state.flags.get("tide_cloak_found", false)), "Sealed Moon-Grotto (Bears a Tidal Crystal socket...)"),
			mk.call(bool(state.flags.get("crown_crest_found", false)), "Sealed Obsidian Vault (Bears a Solar Anvil glyph...)"),
		]
	# Append Side-Quest Dungeon & Per-Map Upgrade Shrine status to every chapter's Chronicle!
	var dcfg_j: Dictionary = DungeonsScr.get_chapter_config(ch)
	var u_owned := 0
	for u_raw in (dcfg_j.get("upgrades", []) as Array):
		if bool(state.call("has_upgrade", String((u_raw as Dictionary).get("id", "")))):
			u_owned += 1
	lines.append("")
	lines.append("SIDE-QUEST DUNGEON & MAP UPGRADES:")
	lines.append(mk.call(bool(state.flags.get("dungeon_cleared_%d" % ch, false)), "Dungeon: %s (%s)" % [String(dcfg_j["dungeon_name"]), String(dcfg_j["relic_name"])]))
	lines.append(mk.call(u_owned >= 3, "%s (%d/3 Upgrades Forged)" % [String(dcfg_j["upgrade_name"]), u_owned]))
	_journal_checklist.text = "\n".join(lines)
	if _map_canvas:
		_map_canvas.queue_redraw()


func _build_title_overlay() -> void:
	_title_panel = Control.new()
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_panel)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.03, 0.04, 0.08, 0.54)
	_title_panel.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(700, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.12, 0.90), COL_GOLD, 12, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 13)
	card.add_child(vb)

	var kicker := Label.new()
	kicker.text = "A 5-REALM DARK-FANTASY ADVENTURE INSPIRED BY KING'S QUEST: MASK OF ETERNITY"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 11)
	kicker.add_theme_color_override("font_color", Color(0.75, 0.66, 0.94))
	vb.add_child(kicker)

	var title := Label.new()
	title.text = "SHARD OF ETERNITY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Solmere  •  Blighted Marshes  •  Ember Forges  •  Frozen Spire  •  High Castle Sanctuary"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", COL_TEXT)
	vb.add_child(sub)

	var blurb := Label.new()
	blurb.text = "The celestial Mask of the Sun has shattered across five perilous realms! Solve ancient mechanical, celestial, and musical puzzles, forge legendary relics, vanquish five towering bosses, and reforge the Mask atop the High Castle!"
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.add_theme_font_size_override("font_size", 14)
	blurb.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(blurb)

	var ctrl_box := PanelContainer.new()
	ctrl_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.10, 0.16, 0.85), Color(0.42, 0.38, 0.54, 0.65), 8, 1))
	vb.add_child(ctrl_box)

	var ctrl_lbl := Label.new()
	ctrl_lbl.text = "TRACKPAD / MOUSE & KB:  WASD Move  |  Look: Move Mouse/Trackpad  |  L-Click / F Strike  |  Right-Click / Shift Sun-Parry  |  E Interact  |  C Dodge  |  Q Sun-Sight  |  M Map  |  G Relics  |  F11 Fullscreen\nCONTROLLER (PS / XBOX / SWITCH):  L-Stick Move  |  R-Stick Orbit  |  ✕/A Interact  |  □/X Strike  |  L1/LB or L2/LT Sun-Parry  |  ○/B Dodge/Hop  |  △/Y Sun-Sight  |  D-Pad Satchel (↑ Use)"
	ctrl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctrl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctrl_lbl.add_theme_font_size_override("font_size", 12)
	ctrl_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.94))
	ctrl_box.add_child(ctrl_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var saved_ch: int = int(state.get_saved_chapter()) if state != null else 0
	if saved_ch > 0:
		_continue_btn = Button.new()
		_continue_btn.text = "CONTINUE JOURNEY (CH. %d)" % saved_ch
		_continue_btn.custom_minimum_size = Vector2(246, 46)
		_continue_btn.add_theme_font_size_override("font_size", 15)
		_style_button(_continue_btn, true)
		_continue_btn.pressed.connect(func() -> void:
			if state != null and state.audio != null:
				state.audio.start_music()
				state.audio.play_sfx("sun_sight", 0.72)
			if state != null:
				state.in_title_screen = false
			_title_panel.visible = false
			_hud_root.visible = true
			continue_game_requested.emit()
		)
		btn_row.add_child(_continue_btn)

	var start_btn := Button.new()
	start_btn.text = "BEGIN NEW CAMPAIGN" if saved_ch > 0 else "BEGIN CAMPAIGN — CH. I"
	start_btn.custom_minimum_size = Vector2(246, 46)
	start_btn.add_theme_font_size_override("font_size", 15)
	_style_button(start_btn, saved_ch == 0)
	start_btn.pressed.connect(_on_start_pressed)
	btn_row.add_child(start_btn)

	if show_goober_back:
		var back_btn := Button.new()
		back_btn.text = "Back to Goober"
		back_btn.custom_minimum_size = Vector2(150, 46)
		back_btn.add_theme_font_size_override("font_size", 14)
		_style_button(back_btn)
		back_btn.pressed.connect(func() -> void: quit_to_goober_requested.emit())
		btn_row.add_child(back_btn)

	# Unlocked Realms Strip (Locked realms remain sealed until discovered in-game!)
	var max_unlk: int = int(state.get_saved_max_chapter()) if state != null else 1
	var ch_lbl := Label.new()
	ch_lbl.text = "UNLOCKED REALMS (Discover each Realm's Gate to unlock the next!):"
	ch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ch_lbl.add_theme_font_size_override("font_size", 11)
	ch_lbl.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(ch_lbl)

	var ch_row := HBoxContainer.new()
	ch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ch_row.add_theme_constant_override("separation", 7)
	vb.add_child(ch_row)
	for cd in [
		[1, "I. Solmere"],
		[2, "II. Marshes"],
		[3, "III. Forges"],
		[4, "IV. Boreas"],
		[5, "V. Sanctuary"],
	]:
		var cnum: int = int(cd[0])
		var unlk := cnum <= max_unlk
		var cb := Button.new()
		cb.text = String(cd[1]) if unlk else ("[Locked] " + String(cd[1]))
		cb.custom_minimum_size = Vector2(126, 34)
		cb.add_theme_font_size_override("font_size", 11)
		cb.disabled = not unlk
		cb.tooltip_text = "Travel to " + String(cd[1]) if unlk else "Locked — unlock by traveling through the preceding Realm's Gate!"
		_style_button(cb, unlk and cnum == 1)
		if not unlk:
			cb.add_theme_stylebox_override("disabled", _make_button_style(Color(0.09, 0.10, 0.15, 0.88), Color(0.38, 0.36, 0.44, 0.72)))
			cb.add_theme_color_override("font_disabled_color", Color(0.68, 0.70, 0.78, 0.92))
		cb.pressed.connect(func() -> void:
			if state != null and cnum > 1:
				state.load_progress()
			_on_start_pressed()
			if state != null and cnum != 1:
				state.request_chapter_travel(cnum, false)
		)
		ch_row.add_child(cb)


func _on_start_pressed() -> void:
	if state != null and state.audio != null:
		state.audio.start_music()
		state.audio.play_sfx("sun_sight", 0.72)
	if state != null:
		state.in_title_screen = false
	_title_panel.visible = false
	_hud_root.visible = true
	_refresh_hud()
	start_game_requested.emit()


func _build_pause_overlay() -> void:
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	add_child(_pause_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	_pause_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(650, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.08, 0.13, 0.96), COL_GOLD, 12, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var h := Label.new()
	h.text = "CONTROLS & MENU"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 24)
	h.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(h)

	var grid_txt := Label.new()
	grid_txt.text = (
		"TRACKPAD / MOUSE & KEYBOARD (Modern 3D Look — Zero Sticky-Keys!):\n"
		+ "  - WASD / Arrow Keys — Move Rowan   |   Slide Trackpad / Move Mouse — Free 360 Camera Look\n"
		+ "  - Two-Finger Scroll / Wheel — Zoom   |   F11 — Fullscreen   |   V / Mid-Click — Lock-On\n"
		+ "  - Left-Click / F — 3-Hit Combo   |   Right-Click / Shift / B — Block & Timed SUN-PARRY\n"
		+ "  - E / Click Object — Examine & Talk   |   C — Dodge   |   Q — Sun-Sight   |   M — Map   |   G — Gear & Relics   |   1-9 / X — Satchel\n\n"
		+ "CONTROLLER (PlayStation / Xbox / Switch Pro):\n"
		+ "  - Left Stick — Move   |   Right Stick — Orbit (R3 recenter, L3 Lock-On)\n"
		+ "  - ✕ / A — Examine & Interact   |   □ / X — 3-Hit Sword Combo\n"
		+ "  - Hold L1/LB or L2/LT — Block & Timed SUN-PARRY   |   △ / Y — Sun-Sight Magic\n"
		+ "  - ○ / B — Dodge-Roll (moving) / Hop / Cancel   |   D-Pad ◄/► Satchel · ↑ Use Item"
	)
	grid_txt.add_theme_font_size_override("font_size", 13)
	grid_txt.add_theme_color_override("font_color", COL_TEXT)
	vb.add_child(grid_txt)

	var ft_lbl := Label.new()
	ft_lbl.text = "FAST-TRAVEL TO UNLOCKED REALMS (Return to older maps with new relics!):"
	ft_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ft_lbl.add_theme_font_size_override("font_size", 12)
	ft_lbl.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(ft_lbl)

	var ft_row := HBoxContainer.new()
	ft_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ft_row.add_theme_constant_override("separation", 6)
	vb.add_child(ft_row)
	_pause_ft_btns.clear()
	for cd in [
		[1, "I. Solmere"],
		[2, "II. Marshes"],
		[3, "III. Forges"],
		[4, "IV. Boreas"],
		[5, "V. Sanctuary"],
	]:
		var cnum: int = int(cd[0])
		var cname: String = String(cd[1])
		var fb := Button.new()
		fb.text = cname
		fb.set_meta("ch_num", cnum)
		fb.set_meta("ch_name", cname)
		fb.add_theme_font_size_override("font_size", 11)
		_style_button(fb)
		fb.pressed.connect(func() -> void:
			_toggle_pause()
			if state != null:
				state.request_chapter_travel(cnum, false)
		)
		ft_row.add_child(fb)
		_pause_ft_btns.append(fb)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var resume := Button.new()
	resume.text = "Resume Journey"
	_style_button(resume, true)
	resume.pressed.connect(_toggle_pause)
	row.add_child(resume)

	var save_btn := Button.new()
	save_btn.text = "Save Now"
	_style_button(save_btn)
	save_btn.pressed.connect(func() -> void:
		if state != null:
			state.save_progress()
			state.play_sfx("wisp_chime", 0.85)
			save_btn.text = "Saved!"
	)
	row.add_child(save_btn)

	var restart := Button.new()
	restart.text = "Begin Anew"
	_style_button(restart)
	restart.pressed.connect(func() -> void:
		_toggle_pause()
		restart_game_requested.emit()
	)
	row.add_child(restart)

	_pause_action_btns = [resume, save_btn, restart]
	if show_goober_back:
		var back := Button.new()
		back.text = "Back to Goober"
		_style_button(back)
		back.pressed.connect(func() -> void: quit_to_goober_requested.emit())
		row.add_child(back)
		_pause_action_btns.append(back)


func _refresh_pause_focus() -> void:
	for i in _pause_action_btns.size():
		_style_button(_pause_action_btns[i], i == _pause_focus_idx)


func _move_pause_focus(step: int) -> void:
	if _pause_action_btns.is_empty():
		return
	_pause_focus_idx = posmod(_pause_focus_idx + step, _pause_action_btns.size())
	if state != null:
		state.play_sfx("ui_click", 0.55)
	_refresh_pause_focus()


func _activate_pause_focus() -> void:
	if _pause_focus_idx >= 0 and _pause_focus_idx < _pause_action_btns.size():
		_pause_action_btns[_pause_focus_idx].pressed.emit()


func _toggle_pause() -> void:
	if state == null or state.in_title_screen:
		return
	state.is_paused = not state.is_paused
	_pause_panel.visible = state.is_paused
	if state.is_paused:
		_pause_focus_idx = 0
		_refresh_pause_focus()
		state.save_progress()
		for fb in _pause_ft_btns:
			var cn: int = int(fb.get_meta("ch_num", 1))
			var nm: String = String(fb.get_meta("ch_name", ""))
			var unlk: bool = state.is_chapter_unlocked(cn)
			fb.disabled = not unlk
			fb.text = nm if unlk else ("[Locked] " + nm)
			fb.modulate = Color.WHITE if unlk else Color(0.55, 0.56, 0.64, 0.72)
	_sync_mouse_capture_for_ui(state.is_paused)
	_refresh_prompt()


func _build_finale_overlay() -> void:
	_finale_panel = Control.new()
	_finale_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finale_panel.visible = false
	add_child(_finale_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.03, 0.09, 0.80)
	_finale_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finale_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(660, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.14, 0.96), COL_GOLD, 14, 3))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var k := Label.new()
	k.text = "ALL FIVE REALMS CONQUERED — CAMPAIGN COMPLETE!"
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.add_theme_font_size_override("font_size", 12)
	k.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	vb.add_child(k)

	var t := Label.new()
	t.text = "THE MASK OF ETERNITY IS REBORN!"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(t)

	var story := Label.new()
	story.text = "Golden dawn floods from the High Castle across the Vale of Solmere, the Blighted Marshes, the Ember Forges of Khaz-Durn, and the Frozen Spire of Boreas! Every petrified villager wakes with a gasp as sunlight heals the kingdom once more."
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.add_theme_font_size_override("font_size", 15)
	story.add_theme_color_override("font_color", COL_TEXT)
	vb.add_child(story)

	_finale_stats_label = Label.new()
	_finale_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_finale_stats_label.add_theme_font_size_override("font_size", 14)
	_finale_stats_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.68))
	vb.add_child(_finale_stats_label)

	var next_lbl := Label.new()
	next_lbl.text = "FESTIVAL MODE UNLOCKED! Every earlier land is now throwing a celebration — living villages, happy animals & festive songs! Visit any Realm via Menu [Esc] or Realm Gates!"
	next_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_lbl.add_theme_font_size_override("font_size", 14)
	next_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	vb.add_child(next_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var keep := Button.new()
	keep.text = "Join the Festival Across All 5 Realms!"
	_style_button(keep, true)
	keep.pressed.connect(_close_finale)
	row.add_child(keep)

	var again := Button.new()
	again.text = "Play New Campaign"
	_style_button(again)
	again.pressed.connect(func() -> void:
		_close_finale()
		restart_game_requested.emit()
	)
	row.add_child(again)

	if show_goober_back:
		var back := Button.new()
		back.text = "Back to Goober Lagoon"
		_style_button(back)
		back.pressed.connect(func() -> void: quit_to_goober_requested.emit())
		row.add_child(back)


func _show_finale() -> void:
	if state == null:
		return
	state.is_paused = true
	_sync_mouse_capture_for_ui(true)
	var relics := 0
	for k in ["kieran_blade_found", "sun_amulet_found", "sun_shield_found", "golem_ring_found", "frostfire_lantern_found", "aegis_boreas_found", "solaris_forged"]:
		if state.flags.get(k, false):
			relics += 1
	var mins := int(state.play_time_sec / 60.0)
	var secs := int(state.play_time_sec) % 60
	_finale_stats_label.text = (
		"Journey Time: %02d:%02d   |   Mask Shards: %d / 4   |   Puzzles Solved: %d\n" % [mins, secs, state.get_shard_count(), state.puzzles_solved.size()]
		+ "Legendary Relics: %d / 7   |   Foes Vanquished: %d   |   Crates Smashed: %d\n" % [relics, state.spriggans_defeated, state.crates_smashed]
		+ "Final Weapon: %s   |   Max Health: %d HP" % [state.get_weapon_name(), int(round(state.max_health))]
	)
	_finale_panel.visible = true


func _close_finale() -> void:
	_finale_panel.visible = false
	if state != null:
		state.is_paused = false
	_sync_mouse_capture_for_ui(false)
	finale_closed.emit()
