extends Node3D
## HAWK'S BAY SKATEPARK (Cell 2,5 / Chart C6) — Tony Hawk's Pro Skater 2 Knockoff!
## Full trick-combo arcade skateboarding with ollies, kickflips, grabs, 900 spins,
## magnetic rail grinding with live balance meter, manuals to chain infinite combos,
## vert half-pipe air boosts, floating S-K-A-T-E letters, Secret Tape, 2000s props
## (CRT monitors, indestructible Nokya 3310 brick phone, 56K modem tower, CD-R awning),
## frosted-tips seagull host Tony Squawk, and 176 BPM ska-punk music!

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const NPCScript = preload("res://scripts/npc.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")

const CONCRETE := Color("d6d1c7")
const CONCRETE_DK := Color("9f9b94")
const ASPHALT := Color("444954")
const TEAL := Color("24d4c8")
const ORANGE := Color("ff7a29")
const NEON_YEL := Color("ffe347")
const PURPLE := Color("7d4eff")
const RED := Color("e63946")
const STEEL := Color("c4d0db")
const SAND := Color("f0da9a")

const FLIP_TRICKS := [
	["KICKFLIP", 500], ["HEELFLIP", 550], ["360 POP SHUVIT", 700],
	["IMPOSSIBLE", 900], ["HARDFLIP", 850], ["VARIAL KICKFLIP", 750], ["BENIHANA", 950],
]
const GRAB_TRICKS := [
	["INDY GRAB", 600], ["MELON GRAB", 650], ["STALEFISH", 700],
	["METHOD AIR", 850], ["CHRIST AIR", 1200], ["SQUAWK 900!", 2500],
]
const GRIND_NAMES := ["50-50 GRIND", "BOARDSLIDE", "NOSEGRIND", "CROOKED GRIND", "DARKSLIDE", "FEEBLE GRIND"]

var _world
var tony_npc
var active := false
var hides_hud := false

# Skate state
var sk_pos := Vector3.ZERO
var sk_vel := Vector3.ZERO
var sk_yaw := 0.0
var sk_ground := true
var sk_board: Node3D
var sk_spin_x := 0.0
var sk_spin_y := 0.0
var sk_spin_z := 0.0
var sk_air_spin := 0.0
var sk_ollie_charge := 0.0
var sk_manual := false
var sk_manual_bal := 0.0
var sk_grind_idx := -1
var sk_grind_t := 0.0
var sk_grind_dir := 1.0
var sk_grind_bal := 0.0
var sk_grind_cd := 0.0
var sk_trick_cd := 0.0
var sk_special := 0.0            # 0..100 SPECIAL meter
var sk_bail_t := 0.0

# Score & combo engine
var total_score := 0
var best_combo := 0
var combo_pts := 0
var combo_mult := 0
var combo_chain: Array = []
var combo_flash_t := 0.0
var combo_flash_txt := ""
var combo_flash_col := NEON_YEL
var t := 0.0

# Interactive park elements
var rails: Array = []            # [{a: Vector3 local, b: Vector3 local}]
var vert_boosts: Array = []      # [{pos: Vector3 local, r: float, dir: Vector3}]
var skate_letters: Array = []    # [{node, pos, ch, got}]
var secret_tape_node: Node3D
var secret_tape_pos := Vector3(0, 14.5, -42.0)
var secret_tape_got := false

# HUD & Audio
var _hud: CanvasLayer
var _hud_ctrl: Control
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}


func build_steps(w) -> Array:
	_world = w
	name = "HawksBaySkatepark"
	return [_b_island, _b_park_features, _b_y2k_props_and_life]


func build(w) -> void:
	for c in build_steps(w):
		(c as Callable).call()


func _b_island() -> void:
	Music.register_theme("skater", song(), "skater", 155.0, true)
	# Wide sunny beach base + huge concrete Venice-Beach skate plaza (radius 86m!)
	Toon.land(self, 92.0, 88.0, -5.0, 1.0, SAND)
	Toon.land(self, 78.0, 74.0, 1.0, 2.2, CONCRETE)

	# North arrival dock (+Z = South, -Z = North; keep a clear dock at +Z like other islands!)
	var dock := Node3D.new()
	dock.name = "SkateDock"
	dock.position = Vector3(0, 1.1, 86.0)
	add_child(dock)
	Toon.solid_box(dock, Vector3(7.0, 0.5, 22.0), Color("8a5e36"), Vector3(0, 0.0, 6.0))
	for pz in [-2.0, 5.0, 12.0, 16.0]:
		for sx in [-3.1, 3.1]:
			Toon.cyl(dock, 0.24, 0.28, 5.0, Color("5a381d"), Vector3(sx, -1.7, pz))
	# Entry skate ramp connecting dock straight onto the concrete plaza!
	Toon.ramp(self, Vector3(0, 1.2, 84.0), Vector3(0, 2.2, 71.0), 6.8, CONCRETE_DK)

	# Iconic 2000s "DROP IN!" chainlink skatepark arch right at z = +66
	var arch := Node3D.new()
	arch.position = Vector3(0, 2.2, 66.0)
	add_child(arch)
	for sx in [-4.5, 4.5]:
		Toon.cyl(arch, 0.25, 0.25, 7.2, STEEL, Vector3(sx, 3.6, 0))
	Toon.box(arch, Vector3(10.0, 1.4, 0.45), ORANGE, Vector3(0, 6.6, 0))
	Toon.sign_label(arch, "HAWK'S BAY SKATEPARK • DROP IN!", Vector3(0, 6.7, 0.35), 42, NEON_YEL)


func _b_park_features() -> void:
	var g := 2.2
	# --- 1) GIANT MEGA HALF-PIPE (North Plaza, z = -42) ---
	var hp := Node3D.new()
	hp.position = Vector3(0, g, -42.0)
	add_child(hp)
	# Flat bottom + twin angled vert decks (left & right walls!)
	Toon.solid_box(hp, Vector3(18.0, 0.3, 24.0), ASPHALT, Vector3(0, 0.15, 0))
	for sx in [-1.0, 1.0]:
		# Lower transition ramp + steep upper vert + top platform deck
		Toon.ramp(hp, Vector3(sx * 9.0, 0.2, 0.0), Vector3(sx * 16.0, 4.2, 0.0), 23.0, CONCRETE_DK)
		Toon.ramp(hp, Vector3(sx * 15.2, 3.8, 0.0), Vector3(sx * 19.5, 9.2, 0.0), 23.0, TEAL)
		Toon.solid_box(hp, Vector3(4.5, 9.2, 23.5), CONCRETE_DK, Vector3(sx * 21.5, 4.6, 0.0))
		# Gleaming steel coping rail along the top lip of the half-pipe!
		Toon.cyl(hp, 0.18, 0.18, 23.5, STEEL, Vector3(sx * 19.3, 9.3, 0.0), Vector3(90, 0, 0), false, 8)
		rails.append({"a": Vector3(sx * 19.3, g + 9.3, -42.0 - 11.4), "b": Vector3(sx * 19.3, g + 9.3, -42.0 + 11.4)})
		vert_boosts.append({"pos": Vector3(sx * 16.5, g + 5.5, -42.0), "r": 12.0, "dir": Vector3(-sx * 0.25, 1.0, 0.0).normalized()})

	# --- 2) CENTRAL PYRAMID FUNBOX & KICKER RAMPS (0, g, 4) ---
	Toon.solid_box(self, Vector3(14.0, 2.8, 14.0), CONCRETE_DK, Vector3(0, g + 1.4, 4.0))
	Toon.box(self, Vector3(14.2, 0.18, 14.2), ORANGE, Vector3(0, g + 2.85, 4.0), Vector3.ZERO, false)
	Toon.ramp(self, Vector3(0, g, 19.0), Vector3(0, g + 2.85, 11.0), 12.0, CONCRETE)
	Toon.ramp(self, Vector3(0, g, -11.0), Vector3(0, g + 2.85, -3.0), 12.0, CONCRETE)
	Toon.ramp(self, Vector3(-15.0, g, 4.0), Vector3(-7.0, g + 2.85, 4.0), 12.0, CONCRETE)
	Toon.ramp(self, Vector3(15.0, g, 4.0), Vector3(7.0, g + 2.85, 4.0), 12.0, CONCRETE)
	# Diagonal centerpiece rainbow grind rail spanning over the pyramid!
	_add_rail(Vector3(-12.0, g + 3.6, -4.0), Vector3(12.0, g + 3.6, 12.0), NEON_YEL)

	# --- 3) 4 PERIMETER QUARTER-PIPES + STREET GRIND LINES ---
	var qps := [
		[Vector3(-48, g, 12), Vector3(-56, g + 5.5, 12), Vector3(0.3, 1, 0), 22.0, ORANGE],
		[Vector3(48, g, 12), Vector3(56, g + 5.5, 12), Vector3(-0.3, 1, 0), 22.0, TEAL],
		[Vector3(-34, g, -26), Vector3(-42, g + 5.5, -32), Vector3(0.3, 1, 0.3), 18.0, PURPLE],
		[Vector3(34, g, -26), Vector3(42, g + 5.5, -32), Vector3(-0.3, 1, 0.3), 18.0, RED],
	]
	for q in qps:
		Toon.ramp(self, q[0], q[1], float(q[3]), q[4])
		vert_boosts.append({"pos": (q[0] + q[1]) * 0.5, "r": 10.5, "dir": (q[2] as Vector3).normalized()})

	# 7 long juicy steel street rails (flat, angled, kinked, and elevated!)
	_add_rail(Vector3(-24, g + 1.05, 34), Vector3(-24, g + 1.05, 6), TEAL)
	_add_rail(Vector3(24, g + 1.05, 34), Vector3(24, g + 1.05, 6), ORANGE)
	_add_rail(Vector3(-34, g + 1.15, -2), Vector3(-16, g + 2.6, -20), NEON_YEL)
	_add_rail(Vector3(34, g + 1.15, -2), Vector3(16, g + 2.6, -20), PURPLE)
	_add_rail(Vector3(-16, g + 1.1, 46), Vector3(16, g + 1.1, 46), RED)
	_add_rail(Vector3(-38, g + 1.2, 26), Vector3(-38, g + 3.4, -10), STEEL)
	_add_rail(Vector3(38, g + 1.2, 26), Vector3(38, g + 3.4, -10), STEEL)

	# --- 4) FLOATING S-K-A-T-E GOLDEN LETTERS + SECRET TAPE! ---
	var letter_spots := [
		["S", Vector3(0, g + 5.6, 4.0)],       # above center pyramid
		["K", Vector3(-24, g + 3.2, 20.0)],    # above west street rail
		["A", Vector3(24, g + 3.2, 20.0)],     # above east street rail
		["T", Vector3(-48, g + 8.0, 12.0)],    # launch off west quarter-pipe
		["E", Vector3(48, g + 8.0, 12.0)],     # launch off east quarter-pipe
	]
	for ls in letter_spots:
		var ln := Node3D.new()
		ln.position = ls[1]
		add_child(ln)
		var ring := Toon.add_mesh(ln, Toon.torus_mesh(1.15, 1.45), NEON_YEL, Vector3.ZERO, Vector3(90, 0, 0), false)
		ring.material_override = Toon.mat(NEON_YEL, false, 2.2)
		Toon.sign_label(ln, str(ls[0]), Vector3(0, 0.2, 0), 86, NEON_YEL)
		skate_letters.append({"node": ln, "pos": ls[1], "ch": str(ls[0]), "got": false})

	# Holographic Spinning VHS SECRET TAPE high above the Mega Half-Pipe!
	secret_tape_node = Node3D.new()
	secret_tape_node.position = secret_tape_pos
	add_child(secret_tape_node)
	var tb := Toon.box(secret_tape_node, Vector3(2.4, 1.35, 0.55), Color("222638"), Vector3.ZERO, Vector3.ZERO, false)
	tb.material_override = Toon.mat(Color("222638"), false, 0.4)
	Toon.box(secret_tape_node, Vector3(1.6, 0.55, 0.62), NEON_YEL, Vector3(0, 0.15, 0), Vector3.ZERO, false)
	for sx in [-0.55, 0.55]:
		var reel := Toon.cyl(secret_tape_node, 0.28, 0.28, 0.64, TEAL, Vector3(sx, -0.18, 0), Vector3(90, 0, 0), false, 10)
		reel.material_override = Toon.mat(TEAL, false, 2.4)
	Toon.sign_label(secret_tape_node, "★ SECRET TAPE ★", Vector3(0, 1.4, 0), 42, TEAL)


func _add_rail(a: Vector3, b: Vector3, col: Color) -> void:
	rails.append({"a": a, "b": b})
	var mid := (a + b) * 0.5
	var d := b - a
	var length := d.length()
	var n := Node3D.new()
	n.position = mid
	add_child(n)
	if length > 0.1:
		n.look_at(to_global(b), Vector3.UP)
	Toon.cyl(n, 0.13, 0.13, length, col, Vector3.ZERO, Vector3(90, 0, 0), false, 8)
	# Support legs at both ends
	for end_p in [a, b]:
		var h := maxf(0.4, end_p.y - 2.2)
		Toon.cyl(self, 0.10, 0.12, h, STEEL, Vector3(end_p.x, 2.2 + h * 0.5, end_p.z), Vector3.ZERO, false, 6)


func _b_y2k_props_and_life() -> void:
	var g := 2.2
	# --- ICONIC 2000s REFERENCES BAKED INTO ONE GFXMESH! ---
	var b := GM.begin()
	# 1) Giant Indestructible "NOKYA 3310" Brick Phone Monument (NW corner)
	var np := Vector3(-56, g, -44)
	GM.add(b, Toon.box_mesh(Vector3(4.6, 10.5, 2.2)), GM.xf(np + Vector3(0, 5.25, 0), Vector3(0, 35, 0)), Color("2c3e6b"))
	GM.add(b, Toon.box_mesh(Vector3(3.6, 2.8, 2.35)), GM.xf(np + Vector3(0, 7.2, 0), Vector3(0, 35, 0)), Color("8fd67c"))
	GM.add(b, Toon.box_mesh(Vector3(3.4, 3.8, 2.35)), GM.xf(np + Vector3(0, 3.1, 0), Vector3(0, 35, 0)), Color("d6dde8"))
	# 2) Giant Beige Y2K CRT Monitor Booth (NE corner)
	var cp := Vector3(54, g, -44)
	GM.add(b, Toon.box_mesh(Vector3(7.5, 6.2, 6.2)), GM.xf(cp + Vector3(0, 3.8, 0), Vector3(0, -32, 0)), Color("ded8c5"))
	GM.add(b, Toon.box_mesh(Vector3(6.2, 4.6, 6.4)), GM.xf(cp + Vector3(0, 4.0, 0), Vector3(0, -32, 0)), Color("1b5299"))
	GM.add(b, Toon.box_mesh(Vector3(8.5, 1.2, 6.6)), GM.xf(cp + Vector3(0, 0.6, 0), Vector3(0, -32, 0)), Color("c5bfb0"))
	# 3) Giant Shiny Burned "MIX CD-R 700MB" Sun Canopy (West bleachers)
	var cd := Vector3(-58, g, 42)
	GM.add(b, Toon.cyl_mesh(0.4, 0.5, 8.5, 8), GM.xf(cd + Vector3(0, 4.25, 0)), STEEL)
	GM.add(b, Toon.cyl_mesh(6.8, 6.8, 0.25, 18), GM.xf(cd + Vector3(0, 8.5, 0), Vector3(8, 0, -6)), Color("c4f5ff"))
	GM.add(b, Toon.cyl_mesh(1.8, 1.8, 0.30, 14), GM.xf(cd + Vector3(0, 8.55, 0), Vector3(8, 0, -6)), ORANGE)
	# 4) 56K Dial-Up Boombox Speaker Stack (East corner)
	var sp := Vector3(56, g, 42)
	GM.add(b, Toon.box_mesh(Vector3(8.2, 4.8, 3.4)), GM.xf(sp + Vector3(0, 2.4, 0), Vector3(0, -40, 0)), Color("2c2f3b"))
	for sx in [-2.4, 2.4]:
		GM.add(b, Toon.cyl_mesh(1.5, 1.5, 3.6, 12), GM.xf(sp + Vector3(sx * 0.76, 2.4, -sx * 0.64), Vector3(90, -40, 0)), NEON_YEL)

	var pmi := MeshInstance3D.new()
	pmi.mesh = GM.commit(b)
	pmi.material_override = GM.vmat(true)
	add_child(pmi)

	Toon.sign_label(self, "NOKYA 3310", np + Vector3(0, 11.4, 0), 40, NEON_YEL)
	Toon.sign_label(self, "Y2K READY • 56K DIAL-UP", cp + Vector3(0, 7.8, 0), 36, TEAL)
	Toon.sign_label(self, "BURNED SKA MIX CD-R", cd + Vector3(0, 9.8, 0), 34, ORANGE)
	Toon.sign_label(self, "BOOMBOX 2000", sp + Vector3(0, 5.8, 0), 36, PURPLE)

	# Frosted-tips seagull host NPC: TONY SQUAWK!
	tony_npc = NPCScript.new()
	tony_npc.npc_name = "Tony Squawk"
	tony_npc.position = Vector3(9.5, g, 59.0)
	tony_npc.look = {"species": "seagull", "hat": "cap", "shirt": Color("ff7a29"), "pants": Color("3b5998")}
	tony_npc.on_talk = func() -> void:
		var sc_str := "High score: %s pts (Best combo: %s)" % [_fmt(total_score), _fmt(best_combo)]
		await Game.say([
			["Tony Squawk", "Yo yo yo! Welcome to Hawk's Bay! Step past the Drop-In Arch and shred like it's 2000!"],
			["Tony Squawk", "Hold {jump} to Ollie, {attack} for Kickflips, {roll} for Grabs, {interact} near any rail to Grind, and hold {sprint} on landing to MANUAL and chain mega combos!"],
			["Tony Squawk", "Spell S-K-A-T-E, grab the Secret Tape above the Mega Half-Pipe, and break 50,000 pts! " + sc_str],
		])
	add_child(tony_npc)

	_build_hud()
	_build_audio()


# =================================================================== Enter / Exit Skate Mode

func _process(delta: float) -> void:
	t += delta
	# Animate floating S-K-A-T-E letters & Secret Tape
	for i in skate_letters.size():
		var sl: Dictionary = skate_letters[i]
		if not bool(sl["got"]) and is_instance_valid(sl["node"]):
			var n: Node3D = sl["node"]
			n.rotation.y = t * 2.1 + float(i)
			n.position.y = (sl["pos"] as Vector3).y + sin(t * 3.0 + float(i)) * 0.45
	if not secret_tape_got and secret_tape_node and is_instance_valid(secret_tape_node):
		secret_tape_node.rotation.y = t * 2.4
		secret_tape_node.position.y = secret_tape_pos.y + sin(t * 2.6) * 0.55

	if not active:
		var p = Game.player
		if p == null or not is_instance_valid(p) or p.pik != null or p.in_boat or p.get("vehicle_ref") != null or p.get("plane_ref") != null:
			return
		if Game.hud and (Game.hud.title_open or Game.hud.dialog_active or Game.hud.menu_open or Game.hud.map_open):
			return
		var lp := to_local(p.global_position)
		if Vector2(lp.x, lp.z).length() < 74.0 and lp.z < 64.0 and lp.y > 0.5 and lp.y < 32.0:
			_enter_skate(p)


func _enter_skate(p) -> void:
	active = true
	hides_hud = true
	p.pik = self
	if Game.rig:
		Game.rig.pik = self
	p.shape.disabled = true
	p.velocity = Vector3.ZERO
	sk_pos = to_local(p.global_position)
	sk_pos.y = maxf(sk_pos.y, 2.3)
	sk_yaw = p.model.rotation.y
	sk_vel = Vector3(sin(sk_yaw), 0, cos(sk_yaw)) * 12.0
	sk_ground = true
	sk_grind_idx = -1
	sk_manual = false
	combo_pts = 0
	combo_mult = 0
	combo_chain.clear()

	# Spawn cool 2000s flame-deck skateboard right under Wren!
	if sk_board == null or not is_instance_valid(sk_board):
		sk_board = Node3D.new()
		sk_board.name = "Skateboard"
		add_child(sk_board)
		Toon.box(sk_board, Vector3(0.48, 0.08, 1.55), ORANGE, Vector3(0, 0.14, 0), Vector3.ZERO, false)
		Toon.box(sk_board, Vector3(0.42, 0.09, 0.95), TEAL, Vector3(0, 0.145, 0), Vector3.ZERO, false)
		for sz in [-0.46, 0.46]:
			Toon.cyl(sk_board, 0.03, 0.03, 0.42, STEEL, Vector3(0, 0.08, sz), Vector3(0, 0, 90), false, 6)
			for sx in [-0.20, 0.20]:
				Toon.cyl(sk_board, 0.075, 0.075, 0.06, NEON_YEL, Vector3(sx, 0.075, sz), Vector3(0, 0, 90), false, 8)
	sk_board.visible = true
	if _hud:
		_hud.visible = true
	if Game.hud:
		Game.hud.set_prompt("")
		Game.hud.toast("DROP IN! {jump} Ollie • {attack} Flip • {roll} Grab • {interact} Grind • {sprint} Manual!", 3.6)


func leave() -> void:
	if not active:
		return
	active = false
	hides_hud = false
	var p = Game.player
	if p and is_instance_valid(p):
		if p.pik == self:
			p.pik = null
		p.shape.disabled = false
		p.model.rotation = Vector3(0, sk_yaw, 0)
		p.global_position = to_global(Vector3(0, 2.35, 72.0))
		p.velocity = Vector3.ZERO
	if Game.rig and Game.rig.pik == self:
		Game.rig.pik = null
	if sk_board and is_instance_valid(sk_board):
		sk_board.visible = false
	if _hud:
		_hud.visible = false
	_bank_combo()


func mouse_reach(_dy: float) -> void:
	pass


func hint_items() -> Array:
	return []


# =================================================================== THPS2 Arcade Skate Physics

func drive(p, delta: float) -> void:
	if not active:
		return
	if Game.hud and (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active):
		return

	# Leave park cleanly via Back/Cancel or rolling back out past the Drop-In Arch!
	if Game.pressed("cancel") or (sk_pos.z > 67.5 and absf(sk_pos.x) < 8.5):
		leave()
		return

	sk_grind_cd = maxf(0.0, sk_grind_cd - delta)
	sk_trick_cd = maxf(0.0, sk_trick_cd - delta)
	combo_flash_t = maxf(0.0, combo_flash_t - delta)
	sk_bail_t = maxf(0.0, sk_bail_t - delta)

	var steer := Input.get_axis("move_right", "move_left")
	var fwd_in := -Input.get_axis("move_forward", "move_back")
	var holding_jump := Input.is_action_pressed("jump")
	var holding_manual := Input.is_action_pressed("sprint")

	# --- 1) RAIL GRINDING! ---
	if sk_grind_idx >= 0:
		var r: Dictionary = rails[sk_grind_idx]
		var ra: Vector3 = r["a"]
		var rb: Vector3 = r["b"]
		var rvec := rb - ra
		var rlen := maxf(0.5, rvec.length())
		var rdir := rvec / rlen
		sk_grind_t += (sk_grind_dir * 21.0 / rlen) * delta
		# Balance wobble (steer to stay centered!)
		sk_grind_bal += (sin(t * 5.2) * 0.9 - steer * 2.6) * delta
		sk_grind_bal = clampf(sk_grind_bal, -1.15, 1.15)
		sk_pos = ra.lerp(rb, clampf(sk_grind_t, 0.0, 1.0)) + Vector3(0, 0.12, 0)
		sk_yaw = atan2(rdir.x * sk_grind_dir, rdir.z * sk_grind_dir)
		sk_vel = rdir * sk_grind_dir * 21.0
		combo_pts += int(delta * 420.0)
		sk_special = minf(100.0, sk_special + delta * 14.0)
		if randf() < 0.35:
			Fx.sparks(to_global(sk_pos), NEON_YEL, 2)

		# Switch grind trick mid-rail for +1x combo multiplier!
		if sk_trick_cd <= 0.0 and (Game.pressed("attack") or Game.pressed("roll")):
			sk_trick_cd = 0.36
			var gn: String = GRIND_NAMES[randi() % GRIND_NAMES.size()]
			_add_trick(gn, 450)
			_play_sfx("trick")

		# Ollie off rail OR reached rail end OR lost balance!
		if Game.pressed("jump"):
			sk_grind_idx = -1
			sk_grind_cd = 0.28
			sk_ground = false
			sk_vel.y = 14.5
			_play_sfx("ollie")
		elif sk_grind_t < 0.0 or sk_grind_t > 1.0:
			sk_grind_idx = -1
			sk_grind_cd = 0.25
			sk_ground = false
			sk_vel.y = 6.0
		elif absf(sk_grind_bal) >= 1.12:
			_bail()
	else:
		# --- 2) GROUND SKATING, MANUALS & BIG AIR TRICKS ---
		if sk_ground:
			sk_yaw = wrapf(sk_yaw + steer * (2.6 if sk_manual else 2.2) * delta, -PI, PI)
			var fwd := Vector3(sin(sk_yaw), 0, cos(sk_yaw))
			var spd := Vector2(sk_vel.x, sk_vel.z).length()
			var want_spd := (25.0 if sk_special >= 99.0 else 21.0) if fwd_in >= -0.1 else 6.0
			spd = lerpf(spd, want_spd, 1.0 - exp(-3.5 * delta))
			sk_vel.x = fwd.x * spd
			sk_vel.z = fwd.z * spd

			# Manual balancing!
			if sk_manual:
				combo_pts += int(delta * 260.0)
				sk_manual_bal += (sin(t * 6.0) * 0.75 + fwd_in * 0.4 - steer * 1.4) * delta
				if not holding_manual:
					sk_manual = false
					_bank_combo()
				elif absf(sk_manual_bal) > 1.15:
					_bail()
			elif combo_mult > 0:
				_bank_combo()

			# Charge & pop Ollie!
			if holding_jump:
				sk_ollie_charge = minf(1.0, sk_ollie_charge + delta * 2.8)
			elif sk_ollie_charge > 0.0:
				var boost := 1.0
				for vb in vert_boosts:
					if sk_pos.distance_to(vb["pos"]) < float(vb["r"]):
						boost = 1.62
						sk_vel += (vb["dir"] as Vector3) * 8.0
						break
				sk_vel.y = (12.8 + sk_ollie_charge * 5.2) * boost
				sk_ollie_charge = 0.0
				sk_ground = false
				sk_manual = false
				sk_air_spin = 0.0
				_play_sfx("ollie")
		else:
			# IN AIR! Spin, Flip, Grab, or Snap onto a Rail!
			sk_yaw = wrapf(sk_yaw + steer * 5.6 * delta, -PI, PI)
			sk_air_spin += absf(steer * 5.6 * delta)
			sk_vel.y -= 28.0 * delta
			sk_spin_x = move_toward(sk_spin_x, 0.0, delta * 9.0)
			sk_spin_z = move_toward(sk_spin_z, 0.0, delta * 9.0)

			if sk_trick_cd <= 0.0:
				if Game.pressed("attack"):
					sk_trick_cd = 0.30
					var ft: Array = FLIP_TRICKS[randi() % FLIP_TRICKS.size()]
					_add_trick(str(ft[0]), int(ft[1]))
					sk_spin_z = TAU
					_play_sfx("trick")
				elif Game.pressed("roll"):
					sk_trick_cd = 0.30
					var idx := randi() % (GRAB_TRICKS.size() if sk_special >= 99.0 else GRAB_TRICKS.size() - 1)
					var gt: Array = GRAB_TRICKS[idx]
					_add_trick(str(gt[0]), int(gt[1]))
					sk_spin_x = PI * 0.7
					_play_sfx("trick")

			# Magnetic Rail Snap! (Press interact OR fall gently onto any rail!)
			if sk_grind_cd <= 0.0 and (Input.is_action_pressed("interact") or sk_vel.y < 1.5):
				_try_snap_rail()

		# Integrate & raycast concrete terrain/ramps smoothly!
		var next_p := sk_pos + sk_vel * delta
		# Keep inside the skatepark concrete perimeter (bounce off outer rim!)
		var horiz := Vector2(next_p.x, next_p.z)
		if horiz.length() > 75.5:
			var n2 := -horiz.normalized()
			horiz = horiz.normalized() * 75.0
			next_p.x = horiz.x
			next_p.z = horiz.y
			var rvel := Vector2(sk_vel.x, sk_vel.z).bounce(n2)
			sk_vel.x = rvel.x
			sk_vel.z = rvel.y
			sk_yaw = atan2(rvel.x, rvel.y)

		var floor_y := _sample_floor_y(next_p)
		if next_p.y <= floor_y + 0.12 and sk_vel.y <= 0.0:
			var was_air := not sk_ground
			next_p.y = floor_y
			sk_vel.y = 0.0
			sk_ground = true
			if was_air:
				# Bonus spin degrees!
				var degs := int(round(rad_to_deg(sk_air_spin) / 180.0)) * 180
				if degs >= 360:
					_add_trick("%d° SPIN" % degs, degs * 2)
				sk_air_spin = 0.0
				sk_spin_x = 0.0
				sk_spin_z = 0.0
				if holding_manual and combo_mult > 0:
					sk_manual = true
					sk_manual_bal = 0.0
					_add_trick("MANUAL", 300)
					_play_sfx("trick")
				else:
					_bank_combo()
		elif sk_ground and next_p.y > floor_y + 1.1:
			# Launched cleanly off a ramp/pyramid lip into the air!
			sk_ground = false
			sk_vel.y = maxf(sk_vel.y, 9.5)
		elif sk_ground:
			# Smoothly ride up ramps & transitions!
			var dy := floor_y - sk_pos.y
			next_p.y = floor_y
			if dy > 0.16 and Vector2(sk_vel.x, sk_vel.z).length() > 13.0:
				# Launch skyward off steep quarter-pipes & half-pipe walls!
				sk_vel.y = clampf(dy / maxf(0.01, delta) * 1.12, 8.0, 22.5)
				if floor_y > 6.2:
					sk_ground = false
					sk_vel.y = maxf(sk_vel.y, 17.5)
					_play_sfx("ollie")
		sk_pos = next_p

	# Collect S-K-A-T-E letters & Secret Tape!
	_check_collectibles()

	# Position Wren & Skateboard in world space!
	var wp := to_global(sk_pos)
	p.global_position = wp + Vector3(0, 0.22, 0)
	p.model.rotation = Vector3(sk_spin_x * 0.25 + (-0.24 if sk_manual else 0.0), sk_yaw, 0.0)
	sk_board.position = sk_pos
	sk_board.rotation = Vector3(-0.28 if sk_manual else sk_spin_x, sk_yaw, sk_spin_z)
	if _hud_ctrl:
		_hud_ctrl.queue_redraw()


func _sample_floor_y(lp: Vector3) -> float:
	var w3 := get_world_3d()
	if w3 == null:
		return 2.2
	var wp := to_global(lp)
	var q := PhysicsRayQueryParameters3D.create(wp + Vector3(0, 5.5, 0), wp + Vector3(0, -16.0, 0), 1)
	var h := w3.direct_space_state.intersect_ray(q)
	if h.is_empty():
		return 2.2
	return maxf(2.2, to_local(h["position"]).y)


func _try_snap_rail() -> void:
	var best_i := -1
	var best_d := 2.4
	var best_t := 0.5
	for i in rails.size():
		var ra: Vector3 = rails[i]["a"]
		var rb: Vector3 = rails[i]["b"]
		var ab := rb - ra
		var denom := maxf(0.01, ab.length_squared())
		var tt := clampf((sk_pos - ra).dot(ab) / denom, 0.05, 0.95)
		var closest := ra + ab * tt
		var d := sk_pos.distance_to(closest)
		if d < best_d:
			best_d = d
			best_i = i
			best_t = tt
	if best_i >= 0:
		sk_grind_idx = best_i
		sk_grind_t = best_t
		var ab: Vector3 = (rails[best_i]["b"] as Vector3) - (rails[best_i]["a"] as Vector3)
		sk_grind_dir = 1.0 if sk_vel.dot(ab) >= 0.0 else -1.0
		sk_grind_bal = 0.0
		sk_ground = false
		_add_trick(GRIND_NAMES[randi() % GRIND_NAMES.size()], 500)
		_play_sfx("grind")


func _add_trick(nm: String, pts: int) -> void:
	combo_pts += pts
	combo_mult += 1
	sk_special = minf(100.0, sk_special + 16.0)
	combo_chain.append(nm)
	if combo_chain.size() > 6:
		combo_chain.pop_front()
	combo_flash_txt = "%s +%d" % [nm, pts]
	combo_flash_col = NEON_YEL if sk_special < 99.0 else Color("ff66e5")
	combo_flash_t = 1.1


func _bank_combo() -> void:
	if combo_mult <= 0 or combo_pts <= 0:
		combo_pts = 0
		combo_mult = 0
		combo_chain.clear()
		return
	var banked := combo_pts * combo_mult
	total_score += banked
	best_combo = maxi(best_combo, banked)
	combo_flash_txt = "LANDED! +%s PTS!" % _fmt(banked)
	combo_flash_col = Color("5ff288")
	combo_flash_t = 1.8
	_play_sfx("land")
	if total_score >= 50000 and not Game.flag("thps_50k"):
		Game.set_flag("thps_50k")
		Game.add_glass(50)
		if Game.hud:
			Game.hud.toast("PRO SKATER 50,000 PTS! (+50 rubies!)", 3.8)
	combo_pts = 0
	combo_mult = 0
	combo_chain.clear()


func _bail() -> void:
	sk_grind_idx = -1
	sk_manual = false
	sk_ground = true
	sk_bail_t = 0.9
	combo_pts = 0
	combo_mult = 0
	combo_chain.clear()
	sk_special = 0.0
	combo_flash_txt = "BAIL! LOST COMBO!"
	combo_flash_col = RED
	combo_flash_t = 1.5
	_play_sfx("bail")
	Fx.sparks(to_global(sk_pos), RED, 10)


func _check_collectibles() -> void:
	var got_n := 0
	for sl in skate_letters:
		if bool(sl["got"]):
			got_n += 1
			continue
		if sk_pos.distance_to(sl["pos"]) < 3.4:
			sl["got"] = true
			got_n += 1
			if is_instance_valid(sl["node"]):
				sl["node"].visible = false
			_add_trick("LETTER '" + str(sl["ch"]) + "'", 1500)
			_play_sfx("land")
			Fx.sparks(to_global(sl["pos"]), NEON_YEL, 14)
			if got_n >= 5 and not Game.flag("thps_skate"):
				Game.set_flag("thps_skate")
				Game.add_glass(60)
				if Game.hud:
					Game.hud.toast("SPELLED S-K-A-T-E! (+60 rubies!)", 3.8)
	if not secret_tape_got and sk_pos.distance_to(secret_tape_pos) < 4.2:
		secret_tape_got = true
		if secret_tape_node:
			secret_tape_node.visible = false
		_add_trick("SECRET TAPE!", 5000)
		_play_sfx("land")
		Fx.sparks(to_global(secret_tape_pos), TEAL, 20)
		if not Game.flag("thps_tape"):
			Game.set_flag("thps_tape")
			Game.add_glass(80)
			if Game.hud:
				Game.hud.toast("FOUND THE SECRET TAPE! (+80 rubies!)", 4.2)


func cam_overlay(rig, delta: float) -> void:
	if not active:
		return
	var target_yaw := sk_yaw + PI
	rig.yaw = lerp_angle(rig.yaw, target_yaw, 1.0 - exp(-5.0 * delta))
	rig.pitch = lerpf(rig.pitch, -0.22, 1.0 - exp(-6.0 * delta))
	var wp := to_global(sk_pos)
	var behind := Vector3(sin(rig.yaw), 0, cos(rig.yaw))
	var cam_p := wp + behind * 8.4 + Vector3(0, 3.6, 0)
	rig.cam.global_position = rig.cam.global_position.lerp(cam_p, 1.0 - exp(-12.0 * delta))
	rig.cam.look_at(wp + Vector3(0, 1.4, 0), Vector3.UP)
	rig.cam.fov = lerpf(rig.cam.fov, 82.0 if sk_special >= 99.0 else 74.0, 1.0 - exp(-6.0 * delta))


# =================================================================== Classic 2000s THPS2 HUD & Ska-Punk Music

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 19
	_hud.visible = false
	add_child(_hud)
	_hud_ctrl = Control.new()
	_hud_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_ctrl.draw.connect(_draw_hud)
	_hud.add_child(_hud_ctrl)


func _draw_hud() -> void:
	var c := _hud_ctrl
	var sz := c.size
	var f := UI.font_title()
	var fb := UI.font()
	# Top-left THPS2 Score + SPECIAL Bar + S-K-A-T-E progress
	UI.draw_rr(c, Rect2(20, 18, 340, 108), Color(0.08, 0.10, 0.18, 0.86), 14.0)
	UI.draw_text(c, f, Vector2(36, 56), _fmt(total_score) + " PTS", 32, NEON_YEL, 4)
	# SPECIAL Meter
	var sp_r := Rect2(36, 68, 220, 16)
	c.draw_rect(sp_r, Color(0.18, 0.20, 0.28))
	var sp_col := Color("ff5ce6") if sk_special >= 99.0 else (ORANGE if sk_special > 50.0 else TEAL)
	c.draw_rect(Rect2(sp_r.position, Vector2(sp_r.size.x * (sk_special / 100.0), sp_r.size.y)), sp_col)
	UI.draw_text(c, fb, Vector2(266, 82), "SPECIAL!" if sk_special >= 99.0 else "SPECIAL", 16, sp_col, 3)
	# S-K-A-T-E badges
	var sx := 36.0
	for sl in skate_letters:
		var got := bool(sl["got"])
		UI.draw_text(c, f, Vector2(sx, 114), str(sl["ch"]), 22, NEON_YEL if got else Color(1, 1, 1, 0.30), 3)
		sx += 28.0
	var tape_s := "★ TAPE" if secret_tape_got else "○ TAPE"
	UI.draw_text(c, fb, Vector2(206, 112), tape_s, 17, TEAL if secret_tape_got else Color(1, 1, 1, 0.45), 3)

	# Bottom-center LIVE COMBO CHAIN (iconic THPS2 yellow/orange ticker!)
	if combo_mult > 0:
		var chain_s := " + ".join(combo_chain)
		var mult_s := "%s × %d  =  %s" % [_fmt(combo_pts), combo_mult, _fmt(combo_pts * combo_mult)]
		UI.draw_text(c, f, Vector2(0, sz.y - 102), mult_s, 36, NEON_YEL, 6, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
		UI.draw_text(c, fb, Vector2(0, sz.y - 68), chain_s, 20, TEAL, 5, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	elif combo_flash_t > 0.0:
		UI.draw_text(c, f, Vector2(0, sz.y - 88), combo_flash_txt, 34, combo_flash_col, 6, HORIZONTAL_ALIGNMENT_CENTER, sz.x)

	# Live Grind / Manual Balance Meter!
	if sk_grind_idx >= 0 or sk_manual:
		var bal := sk_grind_bal if sk_grind_idx >= 0 else sk_manual_bal
		var bx := sz.x * 0.5
		var by := sz.y * 0.64
		c.draw_rect(Rect2(bx - 90, by - 6, 180, 12), Color(0.08, 0.1, 0.18, 0.85))
		c.draw_line(Vector2(bx - 84, by), Vector2(bx + 84, by), Color.WHITE, 3.0)
		var mx := bx + clampf(bal, -1.0, 1.0) * 80.0
		c.draw_circle(Vector2(mx, by), 10.0, RED if absf(bal) > 0.72 else NEON_YEL)

	# Controls strip
	var hint := Game.fmt("{jump} Ollie  •  {attack} Flip  •  {roll} Grab  •  {interact} Grind  •  {sprint} Manual  •  {cancel} Exit Skatepark")
	UI.draw_text(c, fb, Vector2(0, sz.y - 24), hint, 16, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER, sz.x)


static func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


func _build_audio() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_sfx.volume_db = -6.0
	add_child(_sfx)
	var mk := preload("res://scripts/ghibli_seaplane.gd")
	_wavs["ollie"] = mk._make_tone_sweep(0.14, 240.0, 560.0, 0.35, true)
	_wavs["trick"] = mk._make_tone_sweep(0.16, 640.0, 1180.0, 0.38, false)
	_wavs["grind"] = mk._make_tone_sweep(0.24, 920.0, 740.0, 0.28, true)
	_wavs["land"] = mk._make_tone_sweep(0.26, 520.0, 1040.0, 0.45, false)
	_wavs["bail"] = mk._make_tone_sweep(0.32, 220.0, 75.0, 0.5, true)


func _play_sfx(nm: String) -> void:
	if _sfx and _wavs.has(nm):
		_sfx.stream = _wavs[nm]
		_sfx.pitch_scale = randf_range(0.95, 1.08)
		_sfx.play()


## Upbeat 2000s Ska-Punk ("Superman" Goldfinger vibe!) — bright brass horn hook,
## off-beat ska upstroke guitar, bouncy punk walking bass, driving snare!
static func song() -> Dictionary:
	var H := "F5:0.5 A5:0.5 C6:1 A5:0.5 G5:0.5 F5:1 | D5:0.5 F5:0.5 A5:1 G5:0.5 F5:0.5 D5:1 | Bb5:0.5 A5:0.5 G5:0.5 F5:0.5 G5:1 A5:1 | C6:1.5 A5:0.5 G5:2 | F5:0.5 A5:0.5 C6:1 D6:0.5 C6:0.5 A5:1 | Bb5:0.5 A5:0.5 G5:1 F5:0.5 D5:0.5 C5:1 | G5:0.5 A5:0.5 Bb5:0.5 C6:0.5 D6:1 C6:1 | F5:2 -:2"
	return {
		"bpm": 176, "bpb": 4, "echo": 0.10,
		"chords": "F Dm Bb C | F Dm Bb C | Bb C F Dm | Bb C F C",
		"parts": [
			{"inst": "brass", "vol": 0.52, "pan": 0.25, "notes": H + " " + H},
			{"inst": "guitar", "vol": 0.36, "pan": -0.45, "seq": "-:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5", "low": 53},
			{"inst": "bass", "vol": 0.50, "seq": "0:0.5 2:0.5 3:0.5 2:0.5 0:0.5 1:0.5 2:0.5 3:0.5", "low": 36},
			{"kit": "k..xk.x.", "step": 0.5, "vol": 0.42},
			{"kit": "hhhhhhhh", "step": 0.5, "vol": 0.16},
			{"kit": "c...............", "step": 0.25, "vol": 0.30, "bars": [[0, 1], [8, 9]]},
		],
	}
