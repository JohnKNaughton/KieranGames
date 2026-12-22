extends Node3D
## Shard of Eternity: 5 Handcrafted Side-Quest Dungeons & Per-Map Upgrade Shrines!
## Each of the 5 realms gets:
##   1) An overworld Map Upgrade Shrine where Gold Coins forge permanent gear upgrades + Hearth Tonics.
##   2) An enterable 3-room subterranean Side-Quest Dungeon (Entry Hall -> Environmental Puzzle -> Guardian Vault)
##      built at DUNGEON_ORIGIN (160, 0, 0) with vaulted stone ceilings, fire sconces, Gold chests,
##      a parryable Dungeon Guardian (turns into a happy pettable animal in Festival Mode!),
##      and a permanent Side-Quest Relic Upgrade!

const Tex := preload("res://scripts/soe_textures.gd")
const Sculpt := preload("res://scripts/soe_sculptor.gd")
const Shaders := preload("res://scripts/soe_shaders.gd")
const Assets := preload("res://scripts/soe_assets.gd")
const InterScr := preload("res://scripts/soe_interactable.gd")
const SprigganScr := preload("res://scripts/soe_spriggan.gd")

const DUNGEON_ORIGIN := Vector3(160.0, 0.0, 0.0)

var state: Node = null
var chapter: int = 1
var _env: Environment = null
var _saved_fog_begin: float = 16.0
var _saved_fog_end: float = 54.0
var _saved_fog_col: Color = Color(0.2, 0.2, 0.3)
var _saved_amb_col: Color = Color(0.2, 0.2, 0.3)
var _saved_amb_en: float = 0.6
var _saved_vol_fog: float = 0.02

var _cfg: Dictionary = {}
var _puzzle_solved: bool = false
var _puzzle_step: int = 0
var _mirror_steps: Array[int] = [1, 2, 3]
var _mirror_nodes: Array[Node3D] = []
var _mirror_beams: Array[MeshInstance3D] = []
var _brazier_beacons: Array[Node3D] = []
var _pedestal_orbs: Array[MeshInstance3D] = []
var _portcullis_vis: Node3D = null
var _portcullis_body: StaticBody3D = null
var _portcullis_open_t: float = 0.0
var _relic_mesh: Node3D = null
var _relic_inter: Node3D = null
var _floating_nodes: Array = []
var _time: float = 0.0


static func get_chapter_config(ch: int) -> Dictionary:
	if ch == 2:
		return {
			"dungeon_name": "Drowned Catacombs of Sunken Reed",
			"dungeon_short": "Drowned Catacombs",
			"dungeon_sub": "Side-Quest Dungeon — Match the Vault Gem Sequence!",
			"dungeon_pos": Vector3(-36.0, 0.10, -34.0),
			"return_pos": Vector3(-36.0, 0.25, -28.0),
			"connector_from": Vector3(0.0, 0.08, -34.0),
			"connector_tex": "bog_wood",
			"upgrade_name": "Corvus's Bog-Smith Pedestal",
			"upgrade_short": "Bog-Smith Upgrades",
			"upgrade_pos": Vector3(-5.2, 0.14, 61.5),
			"wall_tex": "marsh_stone",
			"floor_tex": "marsh_stone",
			"tint": Color(0.66, 0.86, 0.82),
			"accent": Color(0.28, 0.96, 0.84),
			"fire_tint": Color(0.24, 0.96, 0.72),
			"puzzle_kind": "color_gems",
			"guardian_name": "Drowned Executioner Vane",
			"guardian_theme": "marsh",
			"guardian_hp": 185.0,
			"guardian_dmg": 22.0,
			"relic_id": "dungeon_relic_2",
			"relic_name": "Bog-Walker's Heartstone",
			"relic_desc": "+35 Permanent Max HP & Passive Health Regeneration (+1.6 HP/s)!",
			"chest_gold": 14,
			"lore": "An inscription carved in mossy slate: 'Beneath the sunken reed lies the Heartstone of tireless blood. Read the three prism-gems crowning the iron vault arch from left to right.'",
			"upgrades": [
				{"id": "upg_ch2_parry", "cost": 24, "title": "Silver-Warded Buckler Trim", "short": "+0.16s Wider Sun-Parry Window", "desc": "+0.16s wider Sun-Parry window on every enemy strike!"},
				{"id": "upg_ch2_mana", "cost": 24, "title": "Marsh-Mist Mana Conduit", "short": "+25 Max Magic & Faster Regen", "desc": "+25 Max Magic and +4.5/s permanent Sun-Shard magic regeneration!"},
				{"id": "upg_ch2_dmg", "cost": 28, "title": "Viper-Bane Blade Coating", "short": "+10 Permanent Blade Damage", "desc": "+10 permanent Blade Damage across every weapon!"},
			],
		}
	if ch == 3:
		return {
			"dungeon_name": "Slag-Vault of the Deep Foundry",
			"dungeon_short": "Deep Slag-Vault",
			"dungeon_sub": "Side-Quest Dungeon — Pull Crucible Valves by Rising Height!",
			"dungeon_pos": Vector3(42.0, 0.10, -32.0),
			"return_pos": Vector3(42.0, 0.25, -26.0),
			"connector_from": Vector3(42.0, 0.09, 8.0),
			"connector_tex": "obsidian_brick",
			"upgrade_name": "Khaz-Durn Master Upgrade Anvil",
			"upgrade_short": "Forge Upgrades",
			"upgrade_pos": Vector3(-5.4, 0.16, 61.5),
			"wall_tex": "obsidian_brick",
			"floor_tex": "obsidian_brick",
			"tint": Color(0.82, 0.72, 0.68),
			"accent": Color(1.0, 0.54, 0.16),
			"fire_tint": Color(1.0, 0.44, 0.10),
			"puzzle_kind": "height_valves",
			"guardian_name": "Obsidian Colossus Krag",
			"guardian_theme": "forge",
			"guardian_hp": 220.0,
			"guardian_dmg": 26.0,
			"relic_id": "dungeon_relic_3",
			"relic_name": "Ring of the Iron Parrier",
			"relic_desc": "Every Successful Sun-Parry Deals 30 Counter-Damage & Heals +12 HP!",
			"chest_gold": 18,
			"lore": "Dwarven runes stamped in bronze: 'Here sleeps Krag beside the Ring of the Iron Parrier. Open the three Crucible Valves from shortest bronze stave to tallest.'",
			"upgrades": [
				{"id": "upg_ch3_armor", "cost": 32, "title": "Dwarven Runesteel Plating", "short": "+35 Max HP & -10% Damage Taken", "desc": "+35 permanent Max HP and -10% incoming damage!"},
				{"id": "upg_ch3_dmg", "cost": 35, "title": "Molten Cleave Tempering", "short": "+14 Permanent Blade Damage", "desc": "+14 permanent Blade Damage forged in volcanic fire!"},
				{"id": "upg_ch3_dodge", "cost": 28, "title": "Cinder-Step Dodge Spurs", "short": "Faster Dodge Roll & +10% Speed", "desc": "Faster dodge-roll recovery and +10% permanent movement speed!"},
			],
		}
	if ch == 4:
		return {
			"dungeon_name": "Glacial Crypt of the Star-Watchers",
			"dungeon_short": "Glacial Star-Crypt",
			"dungeon_sub": "Side-Quest Dungeon — Ring Star-Chimes I, II, III!",
			"dungeon_pos": Vector3(-40.0, 0.10, 42.0),
			"return_pos": Vector3(-34.0, 0.25, 42.0),
			"connector_from": Vector3(0.0, 0.08, 42.0),
			"connector_tex": "frost_marble",
			"upgrade_name": "Boreas Star-Artisan Shrine",
			"upgrade_short": "Boreas Upgrades",
			"upgrade_pos": Vector3(-5.2, 0.16, 61.5),
			"wall_tex": "frost_marble",
			"floor_tex": "glacier_ice",
			"tint": Color(0.84, 0.93, 1.0),
			"accent": Color(0.46, 0.92, 1.0),
			"fire_tint": Color(0.42, 0.84, 1.0),
			"puzzle_kind": "star_count",
			"guardian_name": "Frost-Warden Soren",
			"guardian_theme": "frost",
			"guardian_hp": 255.0,
			"guardian_dmg": 28.0,
			"relic_id": "dungeon_relic_4",
			"relic_name": "Mantle of the North Wind",
			"relic_desc": "+15% Permanent Move Speed, +30 Max HP & Swift Dodge Recovery!",
			"chest_gold": 22,
			"lore": "Etched into sapphire ice: 'The Star-Watchers sealed the Mantle of the North Wind beyond three crystal chimes. Count the orbiting stars above each plinth: 1, then 2, then 3.'",
			"upgrades": [
				{"id": "upg_ch4_armor", "cost": 40, "title": "Glacier-Ward Aegis Sigil", "short": "+40 Max HP & -10% Damage Taken", "desc": "+40 permanent Max HP and -10% additional damage reduction!"},
				{"id": "upg_ch4_sight", "cost": 36, "title": "Starlight Sun-Sight Lens", "short": "+4s Sun-Sight & Lower Magic Cost", "desc": "+4s longer Sun-Sight duration and -6 magic cost per pulse!"},
				{"id": "upg_ch4_dmg", "cost": 42, "title": "Aurora-Tempered Edge", "short": "+16 Permanent Blade Damage", "desc": "+16 permanent Blade Damage infused with polar aurora!"},
			],
		}
	if ch == 5:
		return {
			"dungeon_name": "Forgotten Sun-Catacombs",
			"dungeon_short": "Sun-Catacombs",
			"dungeon_sub": "Side-Quest Dungeon — Align All 3 Sun-Mirrors North!",
			"dungeon_pos": Vector3(26.0, 0.10, 44.0),
			"return_pos": Vector3(20.0, 0.25, 44.0),
			"connector_from": Vector3(0.0, 0.09, 44.0),
			"connector_tex": "gold_marble",
			"upgrade_name": "Royal Sun-Armory Altar",
			"upgrade_short": "Royal Upgrades",
			"upgrade_pos": Vector3(-5.4, 0.16, 61.5),
			"wall_tex": "gold_marble",
			"floor_tex": "gold_marble",
			"tint": Color(0.98, 0.92, 0.78),
			"accent": Color(1.0, 0.84, 0.30),
			"fire_tint": Color(1.0, 0.72, 0.22),
			"puzzle_kind": "sun_mirrors",
			"guardian_name": "Arch-Templar Solarius",
			"guardian_theme": "sanctuary",
			"guardian_hp": 290.0,
			"guardian_dmg": 32.0,
			"relic_id": "dungeon_relic_5",
			"relic_name": "Crown-Sigil of Eternity",
			"relic_desc": "+25 Blade Damage, +40 Max HP, +25 Max Magic & +30% Sun-Sight Duration!",
			"chest_gold": 28,
			"lore": "Gilded tablet of the High Castle: 'Beneath the Cathedral Nave rests the Crown-Sigil of Eternity. Turn all three solar mirrors until their golden beams run true along the northern floor channels.'",
			"upgrades": [
				{"id": "upg_ch5_dmg", "cost": 55, "title": "Solaris Sovereign Mastery", "short": "+22 Permanent Blade Damage", "desc": "+22 permanent Blade Damage blessed by the High Sun!"},
				{"id": "upg_ch5_hp", "cost": 50, "title": "Immortal Sun-Heart Blessing", "short": "+50 Permanent Max HP & Full Heal", "desc": "+50 permanent Max HP and full restoration!"},
				{"id": "upg_ch5_parry", "cost": 45, "title": "Parry of the Eternal Crown", "short": "+0.20s Sun-Parry & +12% Speed", "desc": "+0.20s wider Sun-Parry window and +12% permanent movement speed!"},
			],
		}
	# Default: Chapter I — The Vale of Solmere
	return {
		"dungeon_name": "Sunken Barrow of Old Solmere",
		"dungeon_short": "Sunken Barrow",
		"dungeon_sub": "Side-Quest Dungeon — Kindle Tomb Braziers I, II, III!",
		"dungeon_pos": Vector3(44.0, 0.0, 44.0),
		"return_pos": Vector3(40.0, 0.25, 39.0),
		"connector_from": Vector3(16.0, 0.04, 34.0),
		"connector_tex": "cobblestone",
		"upgrade_name": "Torin's Sun-Forge & Wayfarer Shrine",
		"upgrade_short": "Solmere Upgrades",
		"upgrade_pos": Vector3(-8.8, 0.0, 29.5),
		"wall_tex": "stone_wall",
		"floor_tex": "cobblestone",
		"tint": Color(0.84, 0.80, 0.74),
		"accent": Color(1.0, 0.76, 0.28),
		"fire_tint": Color(1.0, 0.50, 0.10),
		"puzzle_kind": "roman_braziers",
		"guardian_name": "Barrow-Lord Kaelen",
		"guardian_theme": "",
		"guardian_hp": 148.0,
		"guardian_dmg": 18.0,
		"relic_id": "dungeon_relic_1",
		"relic_name": "Crest of the Dawn-Breaker",
		"relic_desc": "+12 Permanent Blade Damage & Stronger 3rd-Hit Combo Cleave!",
		"chest_gold": 12,
		"lore": "Weathered barrow stone: 'Old Solmere's champions sealed the Dawn-Breaker Crest behind three tomb braziers. Read the golden bars above each alcove and kindle I, then II, then III.'",
		"upgrades": [
			{"id": "upg_ch1_dmg", "cost": 18, "title": "Tempered Solmere Edge", "short": "+8 Permanent Blade Damage", "desc": "+8 permanent Blade Damage honed on Torin's sun-anvil!"},
			{"id": "upg_ch1_hp", "cost": 22, "title": "Heartwood Vitality Draught", "short": "+25 Permanent Max HP & Heal", "desc": "+25 permanent Max HP and full vigor!"},
			{"id": "upg_ch1_speed", "cost": 20, "title": "Wayfarer's Swift Greaves", "short": "+12% Permanent Move Speed", "desc": "+12% permanent movement speed across all five realms!"},
		],
	}


static func are_map_upgrades_complete(st: Node, ch: int) -> bool:
	if st == null:
		return false
	var cfg: Dictionary = get_chapter_config(ch)
	var upgs: Array = cfg.get("upgrades", [])
	for u in upgs:
		if not bool(st.call("has_upgrade", String((u as Dictionary).get("id", "")))):
			return false
	return true


static func get_dungeon_guide_target(st: Node, ch: int) -> Vector3:
	if st == null:
		return DUNGEON_ORIGIN + Vector3(0.0, 2.0, -14.0)
	if not bool(st.flags.get("dungeon_puzzle_%d" % ch, false)):
		return DUNGEON_ORIGIN + Vector3(0.0, 2.2, -14.0)
	if not bool(st.flags.get("dungeon_cleared_%d" % ch, false)):
		return DUNGEON_ORIGIN + Vector3(0.0, 2.2, -44.0)
	return DUNGEON_ORIGIN + Vector3(0.0, 2.2, 9.6)


static func attach_to_realm(realm: Node3D, st: Node, ch: int, env_ref: Environment = null) -> Node3D:
	var scr: GDScript = load("res://scripts/soe_dungeons.gd") as GDScript
	var inst: Node3D = scr.new() as Node3D
	inst.name = "SoeSideDungeon_Ch%d" % ch
	inst.set("state", st)
	inst.set("chapter", ch)
	inst.set("_env", env_ref)
	realm.add_child(inst)
	return inst


func _ready() -> void:
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_cfg = get_chapter_config(chapter)
	_puzzle_solved = state != null and bool(state.flags.get("dungeon_puzzle_%d" % chapter, false))
	_build_overworld_upgrade_shrine()
	_build_overworld_dungeon_entrance()
	_build_subterranean_dungeon()


func _process(delta: float) -> void:
	_time += delta
	for fd in _floating_nodes:
		var d: Dictionary = fd
		var n: Node3D = d["node"]
		if is_instance_valid(n):
			n.position.y = float(d["base_y"]) + sin(_time * 2.2 + float(d["phase"])) * 0.14
			n.rotation.y += delta * float(d["spin"])
	if _puzzle_solved and _portcullis_vis != null and _portcullis_open_t < 1.0:
		_portcullis_open_t = minf(1.0, _portcullis_open_t + delta * 1.15)
		_portcullis_vis.position.y = lerpf(0.0, 4.6, _portcullis_open_t)


func _new_inter() -> Node3D:
	var n: Node3D = InterScr.new()
	n.set("state", state)
	return n


func _make_box_mesh(sz: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	return Sculpt._box(sz, pos, mat, rot_deg)


func _make_static_box(sz: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	m.mesh = bm
	m.material_override = mat
	sb.add_child(m)
	return sb


# ============================================================================
# 1. PER-MAP UPGRADE SHRINE / MASTER ARTISAN FORGE
# ============================================================================
func _build_overworld_upgrade_shrine() -> void:
	var upos: Vector3 = _cfg["upgrade_pos"]
	var wall_m := Tex.make_material(String(_cfg["wall_tex"]), _cfg["tint"], 0.78)
	var iron_m := Sculpt._flat_mat(Color(0.24, 0.25, 0.30), 0.38, 0.84)
	var gold_m := Sculpt._flat_mat(Color(1.0, 0.82, 0.30), 0.24, 0.88, Color(1.0, 0.72, 0.18), 0.45)
	var acc: Color = _cfg["accent"]
	var gem_m := Sculpt._flat_mat(acc.lightened(0.18), 0.16, 0.35, acc, 0.78)

	var shrine := _new_inter()
	shrine.position = upos
	shrine.display_name = String(_cfg["upgrade_name"])
	shrine.action_verb = "Upgrade Gear at"
	shrine.interact_range = 4.2
	shrine.setup_collider(Vector3(3.0, 3.4, 3.0), Vector3(0, 1.5, 0))
	add_child(shrine)

	# Authentic sculpted Blender Horned Blacksmith Anvil, Banded Oak Stump, Hammer & Octagonal Dais!
	var anvil_glb := Assets.instantiate("upgrade_anvil", null, {
		"PrimaryStone": wall_m,
		"AccentGold": {"albedo": Color(0.95, 0.78, 0.28).lerp(acc, 0.25), "emit": acc, "emit_pow": 0.45},
	})
	if anvil_glb != null:
		shrine.add_child(anvil_glb)
	else:
		shrine.add_child(Sculpt._cyl(1.45, 1.70, 0.24, Vector3(0, 0.12, 0), wall_m, 8))
		shrine.add_child(_make_box_mesh(Vector3(1.18, 0.28, 0.56), Vector3(0, 1.12, 0), iron_m))
	# Refined floating crystal diamond above the anvil (crisp faceted accent without bloom blowout!)
	var crystal := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.24, 0.40, 0.24)
	crystal.mesh = pm
	crystal.position = Vector3(0, 2.28, 0)
	crystal.material_override = gem_m
	shrine.add_child(crystal)
	_floating_nodes.append({"node": crystal, "base_y": 2.25, "phase": 0.6, "spin": 1.8})

	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.84, 0.44).lerp(acc, 0.35)
	lt.light_energy = 1.65
	lt.omni_range = 10.5
	lt.position = Vector3(0, 2.3, 0.4)
	shrine.add_child(lt)

	shrine.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.play_bark("shrine_greet_1", 0.88, 1.0, 0.03)
		_open_upgrade_menu(upos + Vector3(0, 2.0, 0))
	)


func _open_upgrade_menu(world_pos: Vector3) -> void:
	if state == null:
		return
	var upgs: Array = _cfg.get("upgrades", [])
	var opts: Array = []
	for u_raw in upgs:
		var u: Dictionary = u_raw
		var uid := String(u["id"])
		var cost := int(u["cost"])
		var title := String(u["title"])
		var short_d := String(u["short"])
		var full_d := String(u["desc"])
		var owned: bool = bool(state.call("has_upgrade", uid))
		var lbl := ("[OWNED] %s — %s" % [title, short_d]) if owned else ("%s (%d Gold) — %s" % [title, cost, short_d])
		var cap_id := uid
		var cap_cost := cost
		var cap_title := title
		var cap_desc := full_d
		opts.append({
			"label": lbl,
			"kind": "callback",
			"cb": func() -> void:
				if bool(state.call("purchase_upgrade", cap_id, cap_cost, cap_title, cap_desc)):
					state.play_bark_random(["shrine_forge_1", "shrine_forge_2"], 0.94, 1.0, 0.04)
				_open_upgrade_menu(world_pos)
		})
	opts.append({
		"label": "Brew Hearth Tonic (10 Gold) — +65 HP & +50 Magic",
		"kind": "callback",
		"cb": func() -> void:
			if bool(state.call("spend_coins", 10)):
				state.add_item("hearth_tonic")
				state.play_sfx("fountain", 0.86)
				state.save_progress()
				state.narrate("A warm crimson Hearth Tonic clinks into your satchel!", "Narrator", 4.0)
			else:
				state.narrate("A Hearth Tonic costs 10 Gold (you have %d Gold)." % int(state.coins), "Narrator", 4.0)
			_open_upgrade_menu(world_pos)
	})
	opts.append({
		"label": "Step Away from the Shrine",
		"kind": "close",
		"reply": "May forged steel and starlight guard thy road, Rowan.",
	})
	var intro := "YOUR GOLD: %d   |   BLADE DMG: %d   |   MAX HP: %d\nSelect a permanent realm upgrade below (keys 1-5 or Click):" % [
		int(state.coins),
		int(round(float(state.call("get_weapon_damage")))),
		int(round(float(state.max_health))),
	]
	state.open_npc_dialogue(String(_cfg["upgrade_name"]), intro, "", opts, world_pos)


# ============================================================================
# 2. OVERWORLD SIDE-QUEST DUNGEON ENTRANCE ARCHWAY & CONNECTOR WALKWAY
# ============================================================================
func _build_overworld_dungeon_entrance() -> void:
	var dpos: Vector3 = _cfg["dungeon_pos"]
	var cfrom: Vector3 = _cfg["connector_from"]
	var wall_m := Tex.make_material(String(_cfg["wall_tex"]), _cfg["tint"], 0.84)
	var iron_m := Sculpt._flat_mat(Color(0.22, 0.23, 0.28), 0.42, 0.82)
	var acc: Color = _cfg["accent"]
	var path_m := Tex.make_material(String(_cfg["connector_tex"]), Color(0.90, 0.88, 0.84), 0.86, 0.0, Vector3(2.4, 12.0, 1.0))

	# Dedicated walkway spur connecting the main road cleanly to the Dungeon Pavilion!
	var diff := dpos - cfrom
	var flat_len := Vector2(diff.x, diff.z).length()
	if flat_len > 2.0:
		var mid := (cfrom + dpos) * 0.5
		mid.y = maxf(cfrom.y, dpos.y)
		var yaw := atan2(diff.x, diff.z)
		var spur := _make_box_mesh(Vector3(4.2, 0.18, flat_len + 2.0), mid, path_m)
		spur.rotation.y = yaw
		add_child(spur)
	# Broad circular paved courtyard in front of the dungeon doorway!
	add_child(Sculpt._cyl(8.2, 8.8, 0.22, Vector3(dpos.x, dpos.y + 0.02, dpos.z), wall_m, 16))

	# Monumental carved Dungeon Entrance Gate facing the return spot!
	var rpos: Vector3 = _cfg["return_pos"]
	var face_vec := Vector2(rpos.x - dpos.x, rpos.z - dpos.z)
	var gate_yaw := atan2(face_vec.x, face_vec.y)

	var gate_inter := _new_inter()
	gate_inter.position = dpos
	gate_inter.rotation.y = gate_yaw
	gate_inter.display_name = "Side-Quest Dungeon: " + String(_cfg["dungeon_name"])
	gate_inter.action_verb = "Enter"
	gate_inter.interact_range = 4.8
	gate_inter.setup_collider(Vector3(5.4, 5.2, 3.2), Vector3(0, 2.5, 0))
	add_child(gate_inter)

	# Monumental sculpted Blender Gothic Stone Dungeon Archway + deep stone backing alcove!
	var d_arch := Assets.instantiate("realm_gate_arch", null, {"PrimaryStone": wall_m})
	if d_arch != null:
		d_arch.scale = Vector3(0.95, 0.96, 1.0)
		gate_inter.add_child(d_arch)
	else:
		gate_inter.add_child(_make_static_box(Vector3(1.5, 5.4, 1.8), Vector3(-2.4, 2.7, 0), wall_m))
		gate_inter.add_child(_make_static_box(Vector3(1.5, 5.4, 1.8), Vector3(2.4, 2.7, 0), wall_m))
		gate_inter.add_child(_make_static_box(Vector3(6.8, 1.35, 2.1), Vector3(0, 5.6, 0), wall_m))
	# Stone backing alcove behind doorway so it looks like a deep carved cavern entrance
	gate_inter.add_child(_make_static_box(Vector3(6.2, 5.4, 1.4), Vector3(0, 2.7, -1.5), wall_m))

	var pmesh := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(3.4, 4.6)
	pmesh.mesh = pq
	pmesh.position = Vector3(0, 2.4, 0.15)
	var pmat := Shaders.make_portal_material()
	pmat.set_shader_parameter("color_outer", acc.darkened(0.42))
	pmat.set_shader_parameter("color_inner", acc.lightened(0.32))
	pmesh.material_override = pmat
	gate_inter.add_child(pmesh)

	# Twin blazing Fire Beacons flanking the Dungeon Entrance so players spot it from afar!
	for sx in [-3.8, 3.8]:
		var fb := Sculpt.build_fire_beacon(wall_m, iron_m, true, 0.82, _cfg["fire_tint"], 13.0)
		fb.position = Vector3(sx, 0.05, 1.8)
		gate_inter.add_child(fb)

	var glt := OmniLight3D.new()
	glt.light_color = acc
	glt.light_energy = 2.6
	glt.omni_range = 16.0
	glt.position = Vector3(0, 3.2, 1.8)
	gate_inter.add_child(glt)

	gate_inter.set_callbacks(func(_si: Node3D, p: Node3D, _sel: String) -> void:
		_enter_dungeon(p)
	)


func _enter_dungeon(player: Node3D) -> void:
	if state == null or player == null:
		return
	state.in_dungeon = true
	state.active_dungeon_name = String(_cfg["dungeon_name"])
	state.dungeon_return_pos = _cfg["return_pos"]
	if _env != null:
		_saved_fog_begin = _env.fog_depth_begin
		_saved_fog_end = _env.fog_depth_end
		_saved_fog_col = _env.fog_light_color
		_saved_amb_col = _env.ambient_light_color
		_saved_amb_en = _env.ambient_light_energy
		_saved_vol_fog = _env.volumetric_fog_density
		_env.fog_depth_begin = 14.0
		_env.fog_depth_end = 56.0
		_env.fog_light_color = (_cfg["accent"] as Color).darkened(0.68)
		_env.ambient_light_color = (_cfg["tint"] as Color).darkened(0.45)
		_env.ambient_light_energy = 0.72
		_env.volumetric_fog_density = 0.012
	player.global_position = DUNGEON_ORIGIN + Vector3(0.0, 0.25, 6.2)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player.set("_cam_yaw", 0.0)
	player.set("_cam_pitch", -0.22)
	player.set("_cam_dist", 5.8)
	state.play_sfx("portal_open", 0.80)
	state.shake_camera(0.18)
	state.refresh_objective()
	state.enter_zone("dungeon_enter_%d" % chapter, String(_cfg["dungeon_name"]).to_upper(), String(_cfg["dungeon_sub"]))
	state.state_changed.emit()


func _exit_dungeon(player: Node3D) -> void:
	if state == null or player == null:
		return
	state.in_dungeon = false
	state.active_dungeon_name = ""
	if _env != null:
		_env.fog_depth_begin = _saved_fog_begin
		_env.fog_depth_end = _saved_fog_end
		_env.fog_light_color = _saved_fog_col
		_env.ambient_light_color = _saved_amb_col
		_env.ambient_light_energy = _saved_amb_en
		_env.volumetric_fog_density = _saved_vol_fog
	var rpos: Vector3 = _cfg["return_pos"]
	player.global_position = rpos
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player.set("_cam_dist", 7.6)
	state.play_sfx("portal_open", 0.72)
	state.refresh_objective()
	state.save_progress()
	state.state_changed.emit()
	state.narrate("Fresh air greets Rowan as you emerge back onto the realm trail.", "Narrator", 4.0)


# ============================================================================
# 3. ENCLOSED 3-ROOM SUBTERRANEAN SIDE-QUEST DUNGEON AT DUNGEON_ORIGIN
# ============================================================================
func _build_subterranean_dungeon() -> void:
	var root := Node3D.new()
	root.name = "DungeonInterior"
	root.position = DUNGEON_ORIGIN
	add_child(root)

	var wall_m := Tex.make_material(String(_cfg["wall_tex"]), _cfg["tint"], 0.86, 0.06, Vector3(4.0, 2.2, 1.0))
	var floor_m := Tex.make_material(String(_cfg["floor_tex"]), (_cfg["tint"] as Color).darkened(0.08), 0.82, 0.05, Vector3(8.0, 14.0, 1.0))
	var ceil_m := Tex.make_material(String(_cfg["wall_tex"]), (_cfg["tint"] as Color).darkened(0.28), 0.92, 0.0, Vector3(6.0, 12.0, 1.0))
	var iron_m := Sculpt._flat_mat(Color(0.22, 0.24, 0.29), 0.40, 0.84)
	var gold_m := Sculpt._flat_mat(Color(1.0, 0.82, 0.30), 0.22, 0.88, Color(1.0, 0.70, 0.16), 1.4)
	var acc: Color = _cfg["accent"]
	var ftint: Color = _cfg["fire_tint"]

	# Solid dungeon floor slab (x: -16..+16, z: -50..+12) & vaulted ceiling at y = 7.4!
	root.add_child(_make_static_box(Vector3(34.0, 0.6, 64.0), Vector3(0.0, -0.3, -19.0), floor_m))
	root.add_child(_make_box_mesh(Vector3(34.0, 0.6, 64.0), Vector3(0.0, 7.6, -19.0), ceil_m))

	# Outer perimeter walls enclosing all 3 chambers (solid colliders, height = 7.4m)
	# Chamber 1 (Vestibule): x in [-8..+8], z in [-4..+11]
	root.add_child(_make_static_box(Vector3(18.0, 7.6, 1.4), Vector3(0.0, 3.7, 11.2), wall_m))   # South wall
	root.add_child(_make_static_box(Vector3(1.4, 7.6, 16.0), Vector3(-8.5, 3.7, 3.5), wall_m))  # West C1
	root.add_child(_make_static_box(Vector3(1.4, 7.6, 16.0), Vector3(8.5, 3.7, 3.5), wall_m))   # East C1
	# Partition between C1 & C2 at z = -4 (6.6m open arch in middle!)
	root.add_child(_make_static_box(Vector3(9.2, 7.6, 1.4), Vector3(-7.9, 3.7, -4.0), wall_m))
	root.add_child(_make_static_box(Vector3(9.2, 7.6, 1.4), Vector3(7.9, 3.7, -4.0), wall_m))
	root.add_child(_make_box_mesh(Vector3(7.0, 2.0, 1.6), Vector3(0.0, 6.4, -4.0), wall_m))

	# Chamber 2 (Puzzle Hall): x in [-12..+12], z in [-24..-4]
	root.add_child(_make_static_box(Vector3(1.4, 7.6, 21.0), Vector3(-12.2, 3.7, -14.0), wall_m))
	root.add_child(_make_static_box(Vector3(1.4, 7.6, 21.0), Vector3(12.2, 3.7, -14.0), wall_m))
	# Partition between C2 & C3 at z = -24 (sealed by the rising Portcullis until puzzle solved!)
	root.add_child(_make_static_box(Vector3(11.4, 7.6, 1.4), Vector3(-9.2, 3.7, -24.0), wall_m))
	root.add_child(_make_static_box(Vector3(11.4, 7.6, 1.4), Vector3(9.2, 3.7, -24.0), wall_m))
	root.add_child(_make_box_mesh(Vector3(7.4, 2.2, 1.6), Vector3(0.0, 6.4, -24.0), wall_m))

	# Chamber 3 (Guardian Vault & Relic Sanctum): x in [-14..+14], z in [-48..-24]
	root.add_child(_make_static_box(Vector3(1.4, 7.6, 25.0), Vector3(-14.2, 3.7, -36.0), wall_m))
	root.add_child(_make_static_box(Vector3(1.4, 7.6, 25.0), Vector3(14.2, 3.7, -36.0), wall_m))
	root.add_child(_make_static_box(Vector3(30.0, 7.6, 1.4), Vector3(0.0, 3.7, -48.2), wall_m))

	# Heavy vaulted ceiling arch ribs & glowing torchlight down the entire dungeon spine!
	for rz in [6.0, -4.0, -14.0, -24.0, -34.0, -44.0]:
		var span := 17.0 if rz > -3.0 else (24.0 if rz > -23.0 else 28.0)
		root.add_child(_make_box_mesh(Vector3(span, 0.72, 0.85), Vector3(0.0, 7.05, rz), wall_m))
		var pl := OmniLight3D.new()
		pl.light_color = Color(1.0, 0.82, 0.56).lerp(acc, 0.25)
		pl.light_energy = 2.0
		pl.omni_range = 18.0
		pl.position = Vector3(0.0, 5.4, rz)
		root.add_child(pl)

	# Fluted Gothic Blender Stone Columns lining all 3 subterranean dungeon halls!
	for ppos in [
		Vector3(-7.4, 0.0, 5.5), Vector3(7.4, 0.0, 5.5),
		Vector3(-11.0, 0.0, -9.0), Vector3(11.0, 0.0, -9.0),
		Vector3(-11.0, 0.0, -19.0), Vector3(11.0, 0.0, -19.0),
		Vector3(-12.8, 0.0, -30.0), Vector3(12.8, 0.0, -30.0),
		Vector3(-12.8, 0.0, -42.0), Vector3(12.8, 0.0, -42.0),
	]:
		var pil := Assets.instantiate("dungeon_pillar", null, {"PrimaryStone": wall_m})
		if pil != null:
			pil.position = ppos
			root.add_child(pil)

	# Fire Beacons & Stone Columns lining all 3 chambers!
	for bpos in [
		Vector3(-5.8, 0.0, 5.5), Vector3(5.8, 0.0, 5.5),
		Vector3(-9.6, 0.0, -8.0), Vector3(9.6, 0.0, -8.0),
		Vector3(-9.6, 0.0, -20.0), Vector3(9.6, 0.0, -20.0),
		Vector3(-11.2, 0.0, -30.0), Vector3(11.2, 0.0, -30.0),
		Vector3(-11.2, 0.0, -43.0), Vector3(11.2, 0.0, -43.0),
	]:
		var fb := Sculpt.build_fire_beacon(wall_m, iron_m, true, 0.78, ftint, 14.0)
		fb.position = bpos
		root.add_child(fb)

	# --- CHAMBER 1: EXIT ARCHWAY BACK TO OVERWORLD & LORE TABLET ---
	var exit_inter := _new_inter()
	exit_inter.position = Vector3(0.0, 0.0, 9.6)
	exit_inter.display_name = "Exit Dungeon to Overworld"
	exit_inter.action_verb = "Return via"
	exit_inter.interact_range = 4.2
	exit_inter.setup_collider(Vector3(4.2, 4.6, 2.2), Vector3(0, 2.2, 0))
	root.add_child(exit_inter)
	exit_inter.add_child(_make_box_mesh(Vector3(0.85, 4.6, 1.0), Vector3(-2.0, 2.3, 0.2), wall_m))
	exit_inter.add_child(_make_box_mesh(Vector3(0.85, 4.6, 1.0), Vector3(2.0, 2.3, 0.2), wall_m))
	exit_inter.add_child(_make_box_mesh(Vector3(5.0, 0.85, 1.1), Vector3(0, 4.75, 0.2), wall_m))
	var ex_q := MeshInstance3D.new()
	var ex_qm := QuadMesh.new()
	ex_qm.size = Vector2(3.1, 4.2)
	ex_q.mesh = ex_qm
	ex_q.position = Vector3(0, 2.2, 0.1)
	var ex_pm := Shaders.make_portal_material()
	ex_pm.set_shader_parameter("color_outer", Color(0.24, 0.62, 0.88))
	ex_pm.set_shader_parameter("color_inner", Color(0.95, 0.96, 0.84))
	ex_q.material_override = ex_pm
	exit_inter.add_child(ex_q)
	exit_inter.set_callbacks(func(_si: Node3D, p: Node3D, _sel: String) -> void:
		_exit_dungeon(p)
	)

	var tablet := _new_inter()
	tablet.position = Vector3(-4.4, 0.0, 1.5)
	tablet.display_name = "Dungeon Inscription Tablet"
	tablet.action_verb = "Read"
	tablet.interact_range = 3.6
	tablet.setup_collider(Vector3(1.8, 2.4, 1.4), Vector3(0, 1.1, 0))
	root.add_child(tablet)
	tablet.add_child(_make_box_mesh(Vector3(1.15, 2.0, 0.34), Vector3(0, 1.0, 0), wall_m))
	tablet.add_child(_make_box_mesh(Vector3(0.88, 1.4, 0.38), Vector3(0, 1.05, 0), gold_m))
	tablet.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.play_sfx("ui_click", 0.72)
		state.narrate(String(_cfg["lore"]), "Ancient Tablet", 8.5, DUNGEON_ORIGIN + Vector3(-4.4, 1.6, 1.5))
	)

	# --- PORTCULLIS GATE AT z = -24 ---
	_portcullis_vis = Node3D.new()
	_portcullis_vis.position = Vector3(0.0, 4.6 if _puzzle_solved else 0.0, -24.0)
	root.add_child(_portcullis_vis)
	for bx in [-2.6, -1.7, -0.85, 0.0, 0.85, 1.7, 2.6]:
		_portcullis_vis.add_child(Sculpt._cyl(0.08, 0.08, 5.2, Vector3(bx, 2.6, 0.0), iron_m, 8))
	_portcullis_vis.add_child(_make_box_mesh(Vector3(6.8, 0.24, 0.24), Vector3(0, 1.2, 0), iron_m))
	_portcullis_vis.add_child(_make_box_mesh(Vector3(6.8, 0.24, 0.24), Vector3(0, 3.6, 0), iron_m))

	_portcullis_body = _make_static_box(Vector3(7.2, 5.6, 1.2), Vector3(0.0, 2.8, -24.0), Sculpt._flat_mat(Color(0, 0, 0, 0)))
	for c in _portcullis_body.get_children():
		if c is MeshInstance3D:
			c.visible = false
	if _puzzle_solved:
		_portcullis_body.collision_layer = 0
		_portcullis_open_t = 1.0
	root.add_child(_portcullis_body)

	# --- CHAMBER 2: BESPOKE ENVIRONMENTAL PUZZLE ---
	_build_chamber2_puzzle(root, wall_m, iron_m, gold_m, acc)

	# --- CHAMBER 3: GUARDIAN MINI-BOSS, GOLD CHESTS & LEGENDARY RELIC PEDESTAL ---
	_build_chamber3_vault(root, wall_m, iron_m, gold_m, acc)


func _unlock_portcullis() -> void:
	if _puzzle_solved:
		return
	_puzzle_solved = true
	if state != null:
		state.flags["dungeon_puzzle_%d" % chapter] = true
		state.record_puzzle_solved("dungeon_puzzle_%d" % chapter)
		state.refresh_objective()
		state.play_sfx("bridge_lower", 0.96)
		state.play_sfx("portal_open", 0.72)
		state.shake_camera(0.40)
		state.rumble(0.45, 0.75, 0.40)
		state.notify_causality("IRON PORTCULLIS RAISED!", "The Guardian Vault ahead stands open!")
		state.narrate("CLANG! GRINDING CHAINS LIFT THE IRON PORTCULLIS! The Guardian Vault ahead stands open!", "Narrator", 7.0, DUNGEON_ORIGIN + Vector3(0, 2.6, -24.0))
	if _portcullis_body != null:
		_portcullis_body.collision_layer = 0


func _build_chamber2_puzzle(root: Node3D, wall_m: Material, iron_m: Material, gold_m: Material, acc: Color) -> void:
	var kind := String(_cfg["puzzle_kind"])
	var positions := [Vector3(-5.8, 0.0, -14.0), Vector3(0.0, 0.0, -14.0), Vector3(5.8, 0.0, -14.0)]

	if kind == "sun_mirrors":
		# Ch. V: 3 Rotatable Golden Sun-Mirrors! Align all 3 straight North (-Z) down the golden floor channels!
		if _puzzle_solved:
			_mirror_steps.assign([0, 0, 0])
		else:
			_mirror_steps.assign([1, 2, 3])
		_mirror_nodes.clear()
		_mirror_beams.clear()
		for i in range(3):
			var p: Vector3 = positions[i]
			# Glowing etched golden floor channel showing target North alignment!
			root.add_child(_make_box_mesh(Vector3(0.32, 0.05, 9.4), Vector3(p.x, 0.04, -19.0), gold_m))
			var mi := _new_inter()
			mi.position = p
			mi.display_name = "Sun-Catacomb Mirror %d" % (i + 1)
			mi.action_verb = "Rotate"
			mi.interact_range = 3.8
			mi.setup_collider(Vector3(2.2, 2.6, 2.2), Vector3(0, 1.2, 0))
			root.add_child(mi)
			var m_ped := Assets.instantiate("shard_pedestal", null, {"PrimaryStone": wall_m})
			if m_ped != null:
				m_ped.scale = Vector3(0.95, 0.96, 0.95)
				mi.add_child(m_ped)
			else:
				mi.add_child(Sculpt._cyl(0.65, 0.85, 1.15, Vector3(0, 0.58, 0), wall_m, 10))
			var pivot := Node3D.new()
			pivot.position = Vector3(0, 1.80, 0)
			pivot.rotation.y = float(_mirror_steps[i]) * (PI * 0.5)
			mi.add_child(pivot)
			var dm_glb := Assets.instantiate("moon_mirror", null, {
				"PrimaryStone": wall_m,
				"MirrorSilver": {"albedo": Color(1.0, 0.92, 0.52), "emit": Color(1.0, 0.82, 0.28), "emit_pow": 1.35},
			})
			if dm_glb != null:
				pivot.add_child(dm_glb)
			else:
				pivot.add_child(_make_box_mesh(Vector3(1.15, 1.05, 0.16), Vector3(0, 0, 0), gold_m))
			var bmat := Sculpt._flat_mat(Color(1.0, 0.90, 0.42), 0.1, 0.0, Color(1.0, 0.82, 0.25), 3.4)
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var beam := _make_box_mesh(Vector3(0.18, 0.18, 8.6), Vector3(0, 0.0, -4.5), bmat)
			pivot.add_child(beam)
			_mirror_nodes.append(pivot)
			_mirror_beams.append(beam)
			var cap_i := i
			mi.set_callbacks(func(_si: Node3D, _pl: Node3D, _sel: String) -> void:
				if _puzzle_solved:
					state.narrate("The golden sun-beam is already locked into the northern seal!", "Narrator", 3.5)
					return
				_mirror_steps[cap_i] = (_mirror_steps[cap_i] + 1) % 4
				_mirror_nodes[cap_i].rotation.y = float(_mirror_steps[cap_i]) * (PI * 0.5)
				state.play_sfx("mirror_turn", 0.88)
				var aligned := (_mirror_steps[0] == 0 and _mirror_steps[1] == 0 and _mirror_steps[2] == 0)
				if aligned:
					_unlock_portcullis()
				elif _mirror_steps[cap_i] == 0:
					state.narrate("CHIME! Mirror %d locks straight down the golden northern channel!" % (cap_i + 1), "Narrator", 3.8)
				else:
					state.narrate("Mirror %d turns with a stone grind." % (cap_i + 1), "Narrator", 2.8)
			)
		return

	# Chapters I-IV: 3-step visual sequence puzzles!
	# target_order holds the exact index order [first, second, third] matching visible environmental clues!
	var order: Array[int] = [2, 0, 1]
	var clue_hint := "Watch the environmental markings above each plinth!"
	if kind == "roman_braziers":
		order = [2, 0, 1] # East=I, West=II, Center=III
		clue_hint = "Count the carved golden bars (I, II, III) mounted behind each brazier!"
	elif kind == "color_gems":
		order = [2, 0, 1] # Overhead arch gems left->right: Violet (idx 2), Teal (idx 0), Gold (idx 1)
		clue_hint = "Match the three glowing crystal gems mounted left-to-right above the iron vault arch!"
		var arch_cols := [Color(0.76, 0.36, 1.0), Color(0.24, 0.96, 0.86), Color(1.0, 0.84, 0.24)]
		for gi in range(3):
			var gc: Color = arch_cols[gi]
			var gm := Sculpt._flat_mat(gc.lightened(0.2), 0.1, 0.0, gc, 3.8)
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			root.add_child(Sculpt._sphere(0.38, Vector3((float(gi) - 1.0) * 1.8, 5.7, -23.1), gm, Vector3.ONE, 12, 8))
	elif kind == "height_valves":
		order = [1, 2, 0] # Center=Short, East=Medium, West=Tall
		clue_hint = "Compare the heights of the three bronze forge-staves behind the valves (shortest to tallest)!"
	elif kind == "star_count":
		order = [1, 0, 2] # Center=1 Star, West=2 Stars, East=3 Stars
		clue_hint = "Count the glowing stars hovering above each ice chime pedestal (1 -> 2 -> 3)!"

	_brazier_beacons.clear()
	_pedestal_orbs.clear()

	for i in range(3):
		var p: Vector3 = positions[i]
		var rank := order.find(i) + 1  # 1, 2, or 3
		var inter := _new_inter()
		inter.position = p
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(2.2, 2.8, 2.2), Vector3(0, 1.3, 0))
		root.add_child(inter)

		if kind == "roman_braziers":
			inter.display_name = "Barrow Brazier (%s)" % (["West", "Center", "East"][i])
			inter.action_verb = "Kindle"
			var fb := Sculpt.build_fire_beacon(wall_m, iron_m, _puzzle_solved, 0.72, Color(1.0, 0.50, 0.12), 10.0)
			inter.add_child(fb)
			_brazier_beacons.append(fb)
			# Visual clue: carved stone tablet behind brazier with `rank` golden bars (I, II, or III)!
			inter.add_child(_make_box_mesh(Vector3(1.5, 1.6, 0.24), Vector3(0, 2.35, -1.65), wall_m))
			for bi in range(rank):
				var bx := (float(bi) - float(rank - 1) * 0.5) * 0.36
				inter.add_child(_make_box_mesh(Vector3(0.14, 1.05, 0.30), Vector3(bx, 2.35, -1.62), gold_m))
		elif kind == "color_gems":
			var cnames := ["Teal", "Gold", "Violet"]
			var pcols := [Color(0.24, 0.96, 0.86), Color(1.0, 0.84, 0.24), Color(0.76, 0.36, 1.0)]
			inter.display_name = "%s Tide-Rune Pedestal" % cnames[i]
			inter.action_verb = "Touch"
			inter.add_child(Sculpt._cyl(0.62, 0.82, 1.28, Vector3(0, 0.64, 0), wall_m, 8))
			var pc: Color = pcols[i]
			var om := Sculpt._flat_mat(pc, 0.15, 0.1, pc, 2.6 if _puzzle_solved else 0.9)
			var orb := Sculpt._sphere(0.42, Vector3(0, 1.65, 0), om, Vector3.ONE, 14, 10)
			inter.add_child(orb)
			_pedestal_orbs.append(orb)
		elif kind == "height_valves":
			inter.display_name = "Crucible Valve (%s)" % (["West", "Center", "East"][i])
			inter.action_verb = "Turn"
			inter.add_child(Sculpt._cyl(0.55, 0.72, 1.05, Vector3(0, 0.52, 0), iron_m, 8))
			var vm := Sculpt._flat_mat(Color(1.0, 0.54, 0.16), 0.28, 0.75, Color(1.0, 0.38, 0.08), 1.4 if _puzzle_solved else 0.45)
			var wheel := Sculpt._cyl(0.56, 0.56, 0.14, Vector3(0, 1.15, 0), vm, 12)
			var fv_d := Assets.instantiate("forge_valve", null, {"ValveMetal": vm})
			if fv_d != null:
				wheel.mesh = null
				fv_d.position = Vector3.ZERO
				wheel.add_child(fv_d)
			inter.add_child(wheel)
			_pedestal_orbs.append(wheel)
			# Visual clue: bronze forge-stave column rising behind each valve to height proportional to rank!
			var sh := 1.4 + float(rank) * 1.15
			inter.add_child(Sculpt._cyl(0.24, 0.28, sh, Vector3(0, sh * 0.5, -1.65), gold_m, 10))
		else:
			# Ch. IV: Star-Count Ice Chimes
			inter.display_name = "Star-Chime Pillar (%s)" % (["West", "Center", "East"][i])
			inter.action_verb = "Ring"
			inter.add_child(Sculpt._cyl(0.52, 0.72, 1.45, Vector3(0, 0.72, 0), wall_m, 8))
			var sm := Sculpt._flat_mat(acc, 0.14, 0.2, acc, 2.8 if _puzzle_solved else 0.8)
			var chime := Sculpt._cyl(0.18, 0.26, 1.1, Vector3(0, 1.95, 0), sm, 8)
			inter.add_child(chime)
			_pedestal_orbs.append(chime)
			# Visual clue: `rank` floating glowing stars above the pillar!
			for si in range(rank):
				var sx := (float(si) - float(rank - 1) * 0.5) * 0.56
				var st_m := Sculpt._flat_mat(Color(0.90, 0.98, 1.0), 0.1, 0.0, Color(0.54, 0.94, 1.0), 3.6)
				st_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				var star := Sculpt._sphere(0.18, Vector3(sx, 3.05, -0.35), st_m, Vector3(1.0, 1.35, 1.0), 8, 6)
				inter.add_child(star)
				_floating_nodes.append({"node": star, "base_y": 3.05, "phase": float(i + si), "spin": 2.2})

		var cap_i := i
		var cap_hint := clue_hint
		var cap_kind := kind
		inter.set_callbacks(func(_si: Node3D, _pl: Node3D, _sel: String) -> void:
			if _puzzle_solved:
				state.narrate("The puzzle seal is already unlocked—advance into the Guardian Vault!", "Narrator", 3.5)
				return
			if cap_i == order[_puzzle_step]:
				_puzzle_step += 1
				if cap_kind == "roman_braziers" and cap_i < _brazier_beacons.size():
					Sculpt.set_fire_beacon_lit(_brazier_beacons[cap_i], true)
				elif cap_i < _pedestal_orbs.size():
					var mat := _pedestal_orbs[cap_i].material_override as StandardMaterial3D
					if mat != null:
						mat.emission_energy_multiplier = 3.2
				state.play_sfx("stone_chime_%d" % clampi(_puzzle_step, 1, 3), 0.92, 0.02)
				if _puzzle_step >= 3:
					_unlock_portcullis()
				else:
					state.narrate("RESONANCE! Mechanism %d/3 locks into place!" % _puzzle_step, "Narrator", 3.8)
			else:
				_puzzle_step = 0
				for fb in _brazier_beacons:
					Sculpt.set_fire_beacon_lit(fb, false)
				for orb in _pedestal_orbs:
					var mat := orb.material_override as StandardMaterial3D
					if mat != null:
						mat.emission_energy_multiplier = 0.8
				state.play_sfx("steam_hiss", 0.86)
				state.shake_camera(0.16)
				state.narrate("The seal resets! " + cap_hint, "Narrator", 5.5)
		)


func _build_chamber3_vault(root: Node3D, wall_m: Material, iron_m: Material, gold_m: Material, acc: Color) -> void:
	# Central carved octagonal boss dais (triplanar masonry!)
	var d_dais := Assets.instantiate("arena_dais", null, {
		"PrimaryStone": Tex.make_material(String(_cfg["wall_tex"]), Color(0.86, 0.88, 0.92), 0.82, 0.06, Vector3(0.34, 0.34, 0.34), true, 0.82),
		"AccentRing": {"albedo": acc, "emit": acc, "emit_pow": 0.95},
	})
	if d_dais != null:
		d_dais.position = Vector3(0.0, 0.0, -35.0)
		d_dais.scale = Vector3(6.2, 1.0, 6.2)
		root.add_child(d_dais)
	else:
		root.add_child(Sculpt._cyl(5.8, 6.4, 0.22, Vector3(0.0, 0.11, -35.0), wall_m, 12))

	# 2 Gilded Dungeon Treasure Chests (Gold Coins + Hearth Tonic!)
	var chest_gold: int = int(_cfg["chest_gold"])
	for ci in range(2):
		var cpos := Vector3(-8.8 if ci == 0 else 8.8, 0.0, -40.5)
		var cflag := "dungeon_chest_%d_%d" % [chapter, ci]
		var opened: bool = state != null and bool(state.flags.get(cflag, false))
		var ch_inter := _new_inter()
		ch_inter.position = cpos
		ch_inter.display_name = "Dungeon Treasure Chest"
		ch_inter.action_verb = "Plunder"
		ch_inter.interact_range = 3.6
		ch_inter.is_active = not opened
		ch_inter.setup_collider(Vector3(2.2, 1.8, 1.8), Vector3(0, 0.8, 0))
		root.add_child(ch_inter)
		var chest_glb := Assets.instantiate("treasure_chest")
		var lid := Node3D.new()
		if chest_glb != null:
			chest_glb.scale = Vector3.ONE * 1.15
			chest_glb.rotation_degrees.y = 35.0 if ci == 0 else -35.0
			ch_inter.add_child(chest_glb)
			var glint := Sculpt._sphere(0.16, Vector3(0, 1.15, 0), Sculpt._flat_mat(Color(1.0, 0.88, 0.36), 0.15, 0.5, Color(1.0, 0.74, 0.20), 1.4), Vector3.ONE, 10, 8)
			lid.add_child(glint)
		else:
			var wood_m := Tex.make_material("dark_wood", Color(0.56, 0.36, 0.20), 0.80)
			ch_inter.add_child(_make_box_mesh(Vector3(1.5, 0.85, 0.95), Vector3(0, 0.42, 0), wood_m))
			lid.add_child(_make_box_mesh(Vector3(1.56, 0.26, 1.00), Vector3(0, 0.94, 0), gold_m))
		lid.visible = not opened
		ch_inter.add_child(lid)
		var cap_flag := cflag
		var cap_ci := ci
		ch_inter.set_callbacks(func(si: Node3D, _pl: Node3D, _sel: String) -> void:
			state.flags[cap_flag] = true
			lid.visible = false
			si.is_active = false
			si.set_targeted(false)
			state.add_coins(chest_gold)
			if cap_ci == 1:
				state.add_item("hearth_tonic")
				state.narrate("TREASURE! You claim %d Ancient Gold Coins and a Hearth Tonic from the dungeon chest!" % chest_gold, "Narrator", 5.5)
			else:
				state.narrate("TREASURE! You scoop %d Ancient Gold Coins from the gilded dungeon chest!" % chest_gold, "Narrator", 5.0)
			state.save_progress()
		)

	# Dungeon Relic Upgrade Pedestal at north end of Chamber 3 (z = -44.0)!
	var relic_id := String(_cfg["relic_id"])
	var relic_name := String(_cfg["relic_name"])
	var relic_desc := String(_cfg["relic_desc"])
	var boss_flag := "dungeon_boss_%d" % chapter
	var relic_claimed: bool = state != null and bool(state.flags.get(relic_id, false))

	_relic_inter = _new_inter()
	_relic_inter.position = Vector3(0.0, 0.0, -44.0)
	_relic_inter.display_name = "Relic Pedestal (" + relic_name + ")"
	_relic_inter.action_verb = "Claim"
	_relic_inter.interact_range = 4.2
	_relic_inter.is_active = not relic_claimed
	_relic_inter.setup_collider(Vector3(2.8, 3.0, 2.8), Vector3(0, 1.4, 0))
	root.add_child(_relic_inter)
	var r_ped := Assets.instantiate("shard_pedestal", null, {
		"PrimaryStone": wall_m,
		"AccentGlow": {"albedo": acc, "emit": acc, "emit_pow": 1.65},
	})
	if r_ped != null:
		r_ped.scale = Vector3(1.32, 1.12, 1.32)
		_relic_inter.add_child(r_ped)
	else:
		_relic_inter.add_child(Sculpt._cyl(1.1, 1.4, 1.25, Vector3(0, 0.62, 0), wall_m, 10))
		_relic_inter.add_child(Sculpt._cyl(1.18, 1.18, 0.14, Vector3(0, 1.28, 0), gold_m, 10))

	var r_mat := Sculpt._flat_mat(acc.lightened(0.28), 0.12, 0.4, acc, 3.6)
	_relic_mesh = Node3D.new()
	_relic_mesh.position = Vector3(0, 2.15, 0)
	_relic_mesh.visible = not relic_claimed
	_relic_mesh.add_child(Sculpt._sphere(0.38, Vector3.ZERO, r_mat, Vector3(0.9, 1.35, 0.9), 14, 10))
	var rtor := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.46
	tm.outer_radius = 0.56
	rtor.mesh = tm
	rtor.material_override = gold_m
	_relic_mesh.add_child(rtor)
	_relic_inter.add_child(_relic_mesh)
	_floating_nodes.append({"node": _relic_mesh, "base_y": 2.15, "phase": 0.0, "spin": 2.0})

	var rlt := OmniLight3D.new()
	rlt.light_color = acc
	rlt.light_energy = 2.8
	rlt.omni_range = 14.0
	rlt.position = Vector3(0, 2.4, 0)
	_relic_inter.add_child(rlt)

	_relic_inter.set_callbacks(func(si: Node3D, _pl: Node3D, _sel: String) -> void:
		if not state.is_victory_party() and not bool(state.flags.get(boss_flag, false)):
			state.narrate("An arcane ward seals the %s while %s still guards this chamber!" % [relic_name, String(_cfg["guardian_name"])], "Narrator", 5.5)
			return
		_relic_mesh.visible = false
		si.is_active = false
		si.set_targeted(false)
		state.call("grant_dungeon_relic", chapter, relic_id, relic_name, relic_desc)
		state.notify_causality("DUNGEON RELIC CLAIMED!", relic_name + " — " + relic_desc)
		state.refresh_objective()
	)

	# Spawn the Dungeon Guardian Mini-Boss (or a Happy Pettable Festival Animal after beating the game!)
	var boss_dead: bool = state != null and bool(state.flags.get(boss_flag, false))
	if not boss_dead or (state != null and state.is_victory_party()):
		var g: CharacterBody3D = SprigganScr.new()
		g.set("state", state)
		g.position = Vector3(0.0, 0.2, -35.0)
		g.set("display_name", String(_cfg["guardian_name"]))
		g.set("enemy_theme", String(_cfg["guardian_theme"]))
		g.set("is_elder", true)
		g.set("max_hp", float(_cfg["guardian_hp"]))
		g.set("attack_damage", float(_cfg["guardian_dmg"]))
		g.set("move_speed", 4.1)
		g.set("aggro_radius", 12.5)
		g.set("leash_radius", 16.0)
		g.defeated.connect(func(_epos: Vector3) -> void:
			state.flags[boss_flag] = true
			state.add_coins(12)
			state.play_sfx("unpetrify", 0.92)
			state.refresh_objective()
			state.save_progress()
			state.narrate("%s FALLS (+12 Gold)! The arcane ward shatters — claim the %s from the northern pedestal!" % [String(_cfg["guardian_name"]).to_upper(), relic_name], "Narrator", 8.0, DUNGEON_ORIGIN + Vector3(0, 2.2, -44.0))
		)
		root.add_child(g)

	# Post-Victory Festival flair inside the Dungeon Vault!
	if state != null and state.is_victory_party():
		root.add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.1, -35.0), 8.5, 8))
