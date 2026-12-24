extends RefCounted
## SUPER SLOP BROS — Pass 2 Competitive Melee Fighter Simulation!
## Includes: 3-Hit Jab Combo, Dash Attack, Powershield Parry, Melee Ground Tech & Tech-Roll,
## L-Cancel landing, Crimson Kill-Spark Lightning, Star-KOs, True Combo Counter,
## 4 Costume Palettes, Optional Smash Items (Home-Run Bat, Starman, Tomato, Bomb), & Lv 1-9 AI!

const STAGES := preload("res://scripts/slop_stages.gd")
const ART := preload("res://scripts/slop_art.gd")

var slot: int = 0
var data: Dictionary = {}
var is_cpu: bool = false
var cpu_level: int = 5
var team: int = 0
var alt_idx: int = 0

# Live match & award stats
var stocks: int = 3
var percent: float = 0.0
var hp: float = 150.0
var max_hp: float = 150.0
var kos: int = 0
var falls: int = 0
var dmg_dealt: float = 0.0
var spikes_landed: int = 0
var parries_landed: int = 0
var techs_landed: int = 0
var lcancels_landed: int = 0
var wavedashes_landed: int = 0
var max_combo: int = 0
var last_hit_by: int = -1
var last_hit_t: float = 0.0
var combo_victim_hits: int = 0 # How many uninterrupted hits this fighter took in current hitstun
var active_combo_n: int = 0    # Attacker's live combo HUD display
var active_combo_dmg: float = 0.0
var active_combo_t: float = 0.0
var stale_q: Array = []        # 6-move stale-move queue (rewards creative combos!)
var last_move_info: Dictionary = {} # Live frame data for Training Lab!

# Physics & kinematics
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: float = 1.0
var on_ground: bool = false
var on_soft_plat: bool = false
var coyote_t: float = 0.0
var drop_thru_t: float = 0.0
var jumps_left: int = 2
var max_jumps: int = 2
var fast_falling: bool = false
var scale_vis: float = 1.0
var size_mul: float = 1.0        # Dynamic Giant/Mini Mushroom & Giga-Slop scale!
var size_t: float = 0.0
var giga_t: float = 0.0
var sky_blessing_t: float = 0.0  # Aurelia Sky-Citadel Wind-Chime Ring speed/jump buff
var warp_cd: float = 0.0         # Sunken Sanctuary Ancient Warp Pad cooldown
var land_squash_t: float = 0.0   # Expressive Nintendo landing squash timer
var skid_t: float = 0.0          # Turnaround skid-brake animation timer
var jump_spin_t: float = 0.0     # Double-jump somersault spin timer
var carry_vel: Vector2 = Vector2.ZERO
var dash_t: float = 0.0        # Initial dash-dance burst window
var wavedash_t: float = 0.0    # Low-friction Melee wavedash/waveland slide window
var wall_side: float = 0.0     # Stage wall-jump normal (+1 kicks right, -1 kicks left)
var wall_coyote: float = 0.0
var wall_jumped: bool = false
var in_meteor_hitstun: bool = false
var meteor_cancel_t: float = 0.0
var squat_wavedash: bool = false
var squat_wd_dir: Vector2 = Vector2.ZERO
var squat_air_act: String = ""
var squat_air_x: float = 0.0
var squat_air_y: float = 0.0
# 8-frame (0.135s) Hitstop-Safe Action Input Buffer (incl. C-Stick & Shield!)
var buf_act: String = ""
var buf_t: float = 0.0
var buf_mx: float = 0.0
var buf_my: float = 0.0
var buf_cx: float = 0.0
var buf_cy: float = 0.0

# Archetype & Unique 240-Fighter Kit Tuning
var weight: float = 98.0
var run_spd: float = 400.0
var air_spd: float = 310.0
var jump_v: float = 585.0
var grav: float = 1480.0
var fall_max: float = 570.0
var dmg_mul: float = 1.0
var kb_mul: float = 1.0
var arch: String = "plumber"
var kit_n: String = "fireball"
var kit_s: String = "cape_flip"
var kit_u: String = "coin_rise"
var kit_d: String = "anvil_slam"
var kit_f: String = "helix"
var quirk: String = "bounce_king"
var turbo_aura_t: float = 0.0
var freeze_t: float = 0.0
var active_spc_id: String = ""

# Combat state machine
var state: String = "idle"
var anim_t: float = 0.0
var hitstop_t: float = 0.0
var hitstun_t: float = 0.0
var hit_flash: float = 0.0
var ko_flash_t: float = 0.0
var invuln: float = 0.0
var respawn_t: float = 0.0
var ko_timer: float = 0.0
var ledge_cd: float = 0.0
var ledge_grabs: int = 0
var ledge_side: float = 1.0
var ledge_pos: Vector2 = Vector2.ZERO
var boost_cd: float = 0.0

# Shield / Powershield / Tech / L-Cancel / Dodge / Reflect / Grab / Items
var shield_hp: float = 100.0
var shield_age: float = 99.0
var tech_buf_t: float = 0.0
var lcancel_buf_t: float = 0.0
var dodge_t: float = 0.0
var dodge_vel: Vector2 = Vector2.ZERO
var reflect_t: float = 0.0
var counter_t: float = 0.0
var armored: bool = false
var grab_victim: RefCounted = null
var grab_holder: RefCounted = null
var grab_t: float = 0.0
var pummel_cd: float = 0.0
var dance_step: int = 0        # Swordie 3-hit Dancing Blade chain
var judge_num: int = 0         # Wildcard Judge (1..9) floating number!
var judge_t: float = 0.0
var held_item: String = ""
var ray_ammo: int = 0
var fire_fuel: float = 0.0
var fire_tick_cd: float = 0.0
var warp_star_t: float = 0.0
var warp_star_phase: String = "" # "rise" | "aim" | "dive"
var warp_star_x: float = 0.0
var firefox_t: float = 0.0
var firefox_dir: Vector2 = Vector2.UP
var omni_t: float = 0.0
var omni_hits: int = 0
var omni_victim: RefCounted = null
var star_t: float = 0.0
var star_hit_cds: Dictionary = {}
var hammer_t: float = 0.0
var hammer_hit_cds: Dictionary = {}
var taunt_t: float = 0.0
var taunt_dir: String = "side" # "up" | "side" | "down"
var stock_hits_taken: int = 0
var last_killer_slot: int = -1
var streak_kos: int = 0
var last_ko_time: float = -99.0
var final_ready: bool = false
var stored_charge: float = 0.0
var jab_step: int = 0
var jab_win_t: float = 0.0

# Active attack data
var move_name: String = ""
var move_dir: String = "fwd"
var move_t: float = 0.0
var move_dur: float = 0.0
var move_start: float = 0.0
var move_end: float = 0.0
var move_dmg: float = 8.0
var move_bkb: float = 180.0
var move_kbg: float = 1.0
var move_angle: float = 42.0
var move_hit_ids: Array = []
var hitbox_active: bool = false
var hitbox_off: Vector2 = Vector2.ZERO
var hitbox_rad: float = 28.0
var hitbox_meteor: bool = false
var hitbox_sweet: bool = false
var hitbox_homerun: bool = false
var hitbox_elec: bool = false
var hitbox_shield_mul: float = 1.0
var hitbox_cape: bool = false
var hitbox_pull: bool = false
var hitbox_suplex: bool = false
var hitbox_coin: bool = false
var hitbox_skygrab: bool = false
var hitbox_multihit: bool = false
var multi_tick_cd: float = 0.0
var charge_t: float = 0.0
var charge_kind: String = ""
var charge_dir: Vector2 = Vector2.RIGHT
var special_cd: float = 0.0
var smoke_cd: float = 0.0
var landing_lag_t: float = 0.0

# Jump squat buffer
var squat_t: float = 0.0
var squat_hold: bool = false

# CPU AI state
var ai_think_t: float = 0.0
var ai_strife: float = 1.0
var ai_want_shield: float = 0.0
var ai_prev_jump: bool = false


func setup(p_slot: int, fighter_data: Dictionary, spawn_pos: Vector2, p_stocks: int, p_is_cpu: bool, p_cpu_lvl: int, p_team: int, p_alt: int = 0, p_stamina: float = 150.0) -> void:
	slot = p_slot
	data = fighter_data
	is_cpu = p_is_cpu
	cpu_level = clampi(p_cpu_lvl, 1, 9)
	team = p_team
	alt_idx = posmod(p_alt, 4)
	stocks = p_stocks
	percent = 0.0
	max_hp = maxf(50.0, p_stamina)
	hp = max_hp
	kos = 0
	falls = 0
	dmg_dealt = 0.0
	spikes_landed = 0
	parries_landed = 0
	techs_landed = 0
	lcancels_landed = 0
	wavedashes_landed = 0
	max_combo = 0
	last_hit_by = -1
	last_hit_t = 0.0
	combo_victim_hits = 0
	active_combo_n = 0
	active_combo_dmg = 0.0
	active_combo_t = 0.0
	stale_q.clear()
	last_move_info = {}
	dash_t = 0.0
	wavedash_t = 0.0
	in_meteor_hitstun = false
	meteor_cancel_t = 0.0
	squat_wavedash = false
	squat_wd_dir = Vector2.ZERO
	squat_air_act = ""
	coyote_t = 0.0
	wall_coyote = 0.0
	wall_jumped = false
	ledge_grabs = 0
	boost_cd = 0.0
	buf_act = ""
	buf_t = 0.0
	buf_cx = 0.0
	buf_cy = 0.0
	pummel_cd = 0.0
	dance_step = 0
	judge_num = 0
	judge_t = 0.0

	arch = str(data.get("arch", "plumber"))
	kit_n = str(data.get("kit_n", "fireball"))
	kit_s = str(data.get("kit_s", "cape_flip"))
	kit_u = str(data.get("kit_u", "coin_rise"))
	kit_d = str(data.get("kit_d", "anvil_slam"))
	kit_f = str(data.get("kit_f", "helix"))
	quirk = str(data.get("quirk", "bounce_king"))
	turbo_aura_t = 0.0
	freeze_t = 0.0
	active_spc_id = ""
	weight = float(data.get("weight", 98.0))
	run_spd = float(data.get("run", 400.0))
	air_spd = float(data.get("air", 310.0))
	jump_v = float(data.get("jump", 585.0))
	max_jumps = int(data.get("jumps", 2))
	grav = float(data.get("grav", 1480.0))
	fall_max = float(data.get("fall", 570.0))
	dmg_mul = float(data.get("dmg", 1.0))
	kb_mul = float(data.get("kb", 1.0))
	var sh := str(data.get("shape", "std"))
	scale_vis = 1.16 if sh == "wide" else (0.94 if sh == "round" else 1.0)
	if quirk == "tiny_menace":
		scale_vis *= 0.84
	elif quirk == "giant_boss":
		scale_vis *= 1.22

	pos = spawn_pos
	prev_pos = spawn_pos
	vel = Vector2.ZERO
	facing = 1.0 if spawn_pos.x <= 0.0 else -1.0
	jumps_left = max_jumps
	on_ground = false
	state = "air"
	invuln = 1.0
	respawn_t = 0.0
	shield_hp = 100.0
	shield_age = 99.0
	held_item = ""
	size_mul = 1.0
	size_t = 0.0
	giga_t = 0.0
	turbo_aura_t = 0.0
	freeze_t = 0.0
	active_spc_id = ""
	sky_blessing_t = 0.0
	warp_cd = 0.0
	land_squash_t = 0.0
	skid_t = 0.0
	jump_spin_t = 0.0
	carry_vel = Vector2.ZERO
	ray_ammo = 0
	fire_fuel = 0.0
	fire_tick_cd = 0.0
	warp_star_t = 0.0
	warp_star_phase = ""
	firefox_t = 0.0
	omni_t = 0.0
	omni_hits = 0
	omni_victim = null
	star_t = 0.0
	star_hit_cds.clear()
	hammer_t = 0.0
	hammer_hit_cds.clear()
	taunt_t = 0.0
	taunt_dir = "side"
	stock_hits_taken = 0
	last_killer_slot = -1
	streak_kos = 0
	last_ko_time = -99.0
	final_ready = false
	stored_charge = 0.0
	hitbox_active = false


func respawn(spawn_pos: Vector2) -> void:
	pos = spawn_pos + Vector2(0.0, -90.0)
	prev_pos = pos
	vel = Vector2.ZERO
	facing = 1.0 if spawn_pos.x <= 0.0 else -1.0
	percent = 0.0
	hp = max_hp
	jumps_left = max_jumps
	on_ground = false
	on_soft_plat = false
	fast_falling = false
	state = "idle"
	invuln = 2.2
	respawn_t = 1.4
	shield_hp = 100.0
	shield_age = 99.0
	hitstun_t = 0.0
	hitstop_t = 0.0
	dodge_t = 0.0
	reflect_t = 0.0
	counter_t = 0.0
	armored = false
	hitbox_active = false
	charge_t = 0.0
	held_item = ""
	size_mul = 1.0
	size_t = 0.0
	giga_t = 0.0
	turbo_aura_t = 0.0
	freeze_t = 0.0
	active_spc_id = ""
	sky_blessing_t = 0.0
	warp_cd = 0.0
	land_squash_t = 0.0
	skid_t = 0.0
	jump_spin_t = 0.0
	carry_vel = Vector2.ZERO
	ray_ammo = 0
	fire_fuel = 0.0
	fire_tick_cd = 0.0
	warp_star_t = 0.0
	warp_star_phase = ""
	firefox_t = 0.0
	omni_t = 0.0
	omni_hits = 0
	omni_victim = null
	star_t = 0.0
	star_hit_cds.clear()
	hammer_t = 0.0
	hammer_hit_cds.clear()
	taunt_t = 0.0
	taunt_dir = "side"
	stock_hits_taken = 0
	streak_kos = 0
	final_ready = false
	stored_charge = 0.0
	jab_step = 0
	grab_victim = null
	grab_holder = null
	last_hit_by = -1
	combo_victim_hits = 0
	dash_t = 0.0
	wavedash_t = 0.0
	in_meteor_hitstun = false
	meteor_cancel_t = 0.0
	squat_wavedash = false
	squat_wd_dir = Vector2.ZERO
	squat_air_act = ""
	coyote_t = 0.0
	wall_coyote = 0.0
	wall_jumped = false
	ledge_grabs = 0
	boost_cd = 0.0
	buf_act = ""
	buf_t = 0.0
	buf_cx = 0.0
	buf_cy = 0.0
	pummel_cd = 0.0
	dance_step = 0
	judge_t = 0.0


func eff_scale() -> float:
	return scale_vis * size_mul


func step(dt: float, inp: Dictionary, ctx: Dictionary) -> void:
	prev_pos = pos
	anim_t += dt
	if on_ground:
		coyote_t = 0.068
	elif coyote_t > 0.0:
		coyote_t = maxf(0.0, coyote_t - dt)
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - dt)
	if ko_flash_t > 0.0:
		ko_flash_t = maxf(0.0, ko_flash_t - dt)
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - dt)
	if ledge_cd > 0.0:
		ledge_cd = maxf(0.0, ledge_cd - dt)
	if boost_cd > 0.0:
		boost_cd = maxf(0.0, boost_cd - dt)
	if warp_cd > 0.0:
		warp_cd = maxf(0.0, warp_cd - dt)
	if sky_blessing_t > 0.0:
		sky_blessing_t = maxf(0.0, sky_blessing_t - dt)
	if turbo_aura_t > 0.0:
		turbo_aura_t = maxf(0.0, turbo_aura_t - dt)
	if freeze_t > 0.0:
		freeze_t = maxf(0.0, freeze_t - dt)
		# Chrono Time-Freeze & Frost Chill slows fighter smoothly!
		if freeze_t > 0.65:
			vel *= pow(0.35, dt * 8.0)
			return
		dt *= 0.45
	if land_squash_t > 0.0:
		land_squash_t = maxf(0.0, land_squash_t - dt)
	if skid_t > 0.0:
		skid_t = maxf(0.0, skid_t - dt)
	if jump_spin_t > 0.0:
		jump_spin_t = maxf(0.0, jump_spin_t - dt)
	if fire_tick_cd > 0.0:
		fire_tick_cd = maxf(0.0, fire_tick_cd - dt)
	# Dynamic Mushroom / Giga-Slop size timers!
	if giga_t > 0.0:
		giga_t = maxf(0.0, giga_t - dt)
		invuln = maxf(invuln, 0.12)
		size_mul = lerpf(size_mul, 2.05, clampf(dt * 8.0, 0.0, 1.0))
		if giga_t <= 0.0 and size_t <= 0.0:
			_vfx(ctx, "ring", pos, 0.35, Color("ffe866"), 64.0)
	elif size_t > 0.0:
		size_t = maxf(0.0, size_t - dt)
		if size_t <= 0.0:
			_vfx(ctx, "ring", pos, 0.28, Color.WHITE, 36.0)
	else:
		size_mul = lerpf(size_mul, 1.0, clampf(dt * 7.5, 0.0, 1.0))
	if drop_thru_t > 0.0:
		drop_thru_t = maxf(0.0, drop_thru_t - dt)
	if special_cd > 0.0:
		special_cd = maxf(0.0, special_cd - dt)
	if reflect_t > 0.0:
		reflect_t = maxf(0.0, reflect_t - dt)
	if counter_t > 0.0:
		counter_t = maxf(0.0, counter_t - dt)
	if tech_buf_t > 0.0:
		tech_buf_t = maxf(0.0, tech_buf_t - dt)
	if lcancel_buf_t > 0.0:
		lcancel_buf_t = maxf(0.0, lcancel_buf_t - dt)
	if jab_win_t > 0.0:
		jab_win_t = maxf(0.0, jab_win_t - dt)
		if jab_win_t <= 0.0:
			jab_step = 0
	if landing_lag_t > 0.0:
		landing_lag_t = maxf(0.0, landing_lag_t - dt)
	if star_t > 0.0:
		star_t = maxf(0.0, star_t - dt)
		invuln = maxf(invuln, 0.15)
	for k_cd in star_hit_cds.keys():
		var nv: float = float(star_hit_cds[k_cd]) - dt
		if nv <= 0.0:
			star_hit_cds.erase(k_cd)
		else:
			star_hit_cds[k_cd] = nv
	if hammer_t > 0.0:
		hammer_t = maxf(0.0, hammer_t - dt)
	for h_cd in hammer_hit_cds.keys():
		var hnv: float = float(hammer_hit_cds[h_cd]) - dt
		if hnv <= 0.0:
			hammer_hit_cds.erase(h_cd)
		else:
			hammer_hit_cds[h_cd] = hnv
	if taunt_t > 0.0:
		taunt_t = maxf(0.0, taunt_t - dt)
	if dash_t > 0.0:
		dash_t = maxf(0.0, dash_t - dt)
	if wavedash_t > 0.0:
		wavedash_t = maxf(0.0, wavedash_t - dt)
	if wall_coyote > 0.0:
		wall_coyote = maxf(0.0, wall_coyote - dt)
	if buf_t > 0.0:
		buf_t = maxf(0.0, buf_t - dt)
		if buf_t <= 0.0:
			buf_act = ""
	if pummel_cd > 0.0:
		pummel_cd = maxf(0.0, pummel_cd - dt)
	if judge_t > 0.0:
		judge_t = maxf(0.0, judge_t - dt)
	if active_combo_t > 0.0:
		active_combo_t = maxf(0.0, active_combo_t - dt)
		if active_combo_t <= 0.0:
			active_combo_n = 0
			active_combo_dmg = 0.0
	if last_hit_t > 0.0:
		last_hit_t = maxf(0.0, last_hit_t - dt)
		if last_hit_t <= 0.0:
			last_hit_by = -1

	if state == "ko":
		if stocks > 0:
			ko_timer -= dt
			if ko_timer <= 0.0:
				var stage: Dictionary = ctx["stage"]
				var spawns: Array = stage["spawns"]
				respawn(spawns[slot % spawns.size()])
		return

	# Record Tech / L-Cancel AND 8-Frame Action Input Buffer EVEN during hitstop!
	var r_mx: float = float(inp.get("mx", 0.0))
	var r_my: float = float(inp.get("my", 0.0))
	if bool(inp.get("shd_p", false)):
		if state == "hitstun":
			tech_buf_t = 0.21
		elif not on_ground and state == "attack" and move_name.begins_with("air_"):
			lcancel_buf_t = 0.19
	var is_busy_now := (hitstop_t > 0.0) or (landing_lag_t > 0.0) or (state in ["attack", "hitstun", "dodge", "dizzy"])
	if is_busy_now:
		if bool(inp.get("jump_p", false)):
			buf_act = "jump"; buf_t = 0.135; buf_mx = r_mx; buf_my = r_my
		elif bool(inp.get("c_atk", false)):
			buf_act = "c_atk"; buf_t = 0.135; buf_mx = r_mx; buf_my = r_my
			buf_cx = float(inp.get("cx", 0.0)); buf_cy = float(inp.get("cy", 0.0))
		elif bool(inp.get("atk_p", false)):
			buf_act = "atk"; buf_t = 0.135; buf_mx = r_mx; buf_my = r_my
		elif bool(inp.get("spc_p", false)):
			buf_act = "spc"; buf_t = 0.135; buf_mx = r_mx; buf_my = r_my
		elif bool(inp.get("grb_p", false)):
			buf_act = "grb"; buf_t = 0.135; buf_mx = r_mx; buf_my = r_my
		elif bool(inp.get("shd_p", false)) and state != "hitstun":
			buf_act = "shd"; buf_t = 0.12; buf_mx = r_mx; buf_my = r_my

	# Hitstop freeze frames (with Directional Influence!)
	if hitstop_t > 0.0:
		hitstop_t -= dt
		if hitstop_t <= 0.0 and state == "hitstun":
			var di_in := Vector2(r_mx, r_my)
			if di_in.length() > 0.22 and vel.length() > 140.0:
				var vdir := vel.normalized()
				var cross := vdir.x * di_in.y - vdir.y * di_in.x
				var bend := clampf(cross * 0.34, -0.34, 0.34)
				vel = vel.rotated(bend)
		return

	# Respawn floating platform hold
	if respawn_t > 0.0:
		respawn_t -= dt
		var mx_r: float = float(inp.get("mx", 0.0))
		var my_r: float = float(inp.get("my", 0.0))
		if absf(mx_r) > 0.35 or my_r > 0.45 or bool(inp.get("jump_p", false)) or bool(inp.get("atk_p", false)) or bool(inp.get("spc_p", false)):
			respawn_t = 0.0
		else:
			vel = Vector2.ZERO
			return

	# Warp Star Sky-Ride & Steerable Cataclysmic Meteor Drop!
	if warp_star_t > 0.0:
		_step_warp_star(dt, inp, ctx)
		return

	# Swordie / Brawler Critical Omnislash 5-Hit Anime Flurry!
	if omni_t > 0.0:
		_step_omnislash(dt, ctx)
		return

	# Spacie Fire-Fox Ignition directional aim charge!
	if firefox_t > 0.0:
		firefox_t -= dt
		vel *= 0.78
		var fmx: float = float(inp.get("mx", 0.0))
		var fmy: float = float(inp.get("my", 0.0))
		if Vector2(fmx, fmy).length() > 0.22:
			firefox_dir = Vector2(fmx, fmy).normalized()
			if absf(fmx) > 0.2:
				facing = 1.0 if fmx > 0.0 else -1.0
		if int(anim_t * 30.0) % 2 == 0:
			_vfx(ctx, "smoke", pos + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0)), 0.22, Color("ff7a24"), 16.0)
		if firefox_t <= 0.0:
			vel = firefox_dir * 740.0
			on_ground = false
			on_soft_plat = false
			_begin_move("up_b", "up", 0.36, 0.01, 0.30, 14.0, 235.0, 1.15, 76.0, firefox_dir * 18.0, 42.0, false, true, false)
			hitbox_multihit = true
			_sfx(ctx, "fire_stream", -1.5, 0.92)
			_vfx(ctx, "hit", pos, 0.32, Color("ff8a24"), 46.0)
		return

	# Held by another fighter's grab (mash buttons to escape sooner!)
	if state == "held":
		if grab_holder == null or grab_holder.state != "grab" or grab_holder.grab_victim != self:
			state = "air"
			grab_holder = null
		else:
			pos = grab_holder.pos + Vector2(26.0 * grab_holder.facing, -2.0)
			vel = Vector2.ZERO
			if bool(inp.get("jump_p", false)) or bool(inp.get("atk_p", false)) or bool(inp.get("spc_p", false)):
				grab_holder.grab_t -= 0.14
				_vfx(ctx, "ring", pos, 0.14, Color.WHITE, 14.0)
		return

	# Shield regen when not shielding
	if state != "shield":
		var s_reg := 20.5 if quirk == "heavy_armor" else 15.0
		shield_hp = minf(100.0, shield_hp + dt * s_reg)
		shield_age = 99.0

	var mx: float = float(inp.get("mx", 0.0))
	var my: float = float(inp.get("my", 0.0))
	var jump_p: bool = bool(inp.get("jump_p", false))
	var jump_h: bool = bool(inp.get("jump_h", false))
	var atk_p: bool = bool(inp.get("atk_p", false))
	var atk_h: bool = bool(inp.get("atk_h", false))
	var spc_p: bool = bool(inp.get("spc_p", false))
	var shd_p: bool = bool(inp.get("shd_p", false))
	var shd_h: bool = bool(inp.get("shd_h", false))
	var grb_p: bool = bool(inp.get("grb_p", false))
	var c_atk: bool = bool(inp.get("c_atk", false))
	var cx: float = float(inp.get("cx", 0.0))
	var cy: float = float(inp.get("cy", 0.0))

	# Consume 8-Frame Action Input Buffer on the VERY FIRST actionable frame!
	if not is_busy_now and squat_t <= 0.0 and buf_t > 0.0 and buf_act != "" and state in ["idle", "run", "crouch", "air"]:
		match buf_act:
			"jump":
				jump_p = true; jump_h = true
			"c_atk":
				c_atk = true; cx = buf_cx; cy = buf_cy
			"atk":
				atk_p = true; mx = buf_mx; my = buf_my
			"spc":
				spc_p = true; mx = buf_mx; my = buf_my
			"grb":
				grb_p = true
			"shd":
				shd_p = true; shd_h = true; mx = buf_mx; my = buf_my
		buf_act = ""
		buf_t = 0.0

	# Snappy 3-Frame Jumpsquat (short-hop vs full-hop, Frame-1 Wavedash & Short-Hop Aerial Macro!)
	if squat_t > 0.0:
		squat_t -= dt
		if not jump_h:
			squat_hold = false
		if shd_p and not squat_wavedash:
			var wd_v := Vector2(mx, my)
			if wd_v.y <= 0.05:
				wd_v.y = 0.55 # Gentle downward angle when pressing side + shield out of jumpsquat!
			if wd_v.length() > 0.15:
				squat_wavedash = true
				squat_wd_dir = wd_v.normalized()
		elif c_atk and squat_air_act == "":
			squat_hold = false # Auto Short-Hop C-Stick Aerial!
			squat_air_act = "c_atk"
			squat_air_x = cx
			squat_air_y = cy
		elif atk_p and squat_air_act == "":
			squat_hold = false # Auto Short-Hop Rising Aerial!
			squat_air_act = "atk"
			squat_air_x = mx
			squat_air_y = my
		if squat_t <= 0.0:
			if squat_wavedash:
				squat_wavedash = false
				squat_air_act = ""
				pos.y -= 3.0
				on_ground = false
				on_soft_plat = false
				coyote_t = 0.0
				fast_falling = false
				state = "dodge"
				dodge_t = 0.16
				invuln = maxf(invuln, 0.08)
				dodge_vel = Vector2(squat_wd_dir.x * 540.0, maxf(180.0, squat_wd_dir.y * 460.0))
				vel = dodge_vel
				_sfx(ctx, "dodge", -9.0, 1.25)
				return
			var jmul := 1.0 if squat_hold else 0.72
			vel.y = -jump_v * jmul
			vel.x = lerpf(vel.x, mx * air_spd, 0.48)
			on_ground = false
			on_soft_plat = false
			coyote_t = 0.0
			fast_falling = false
			jumps_left = maxi(0, max_jumps - 1)
			state = "air"
			_sfx(ctx, "jump", -7.0, 1.05 if not squat_hold else 0.96)
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.22, Color.WHITE, 11.0)
			if squat_air_act != "":
				var s_ax := squat_air_x
				var s_ay := squat_air_y
				squat_air_act = ""
				_start_aerial(s_ax, s_ay, ctx)
		return

	# Brief aerial landing lag (halved / cleared by L-Cancel; still conserves wavedash glide!)
	if landing_lag_t > 0.0:
		var ll_fric := 680.0 if wavedash_t > 0.0 else 1600.0
		vel.x = move_toward(vel.x, 0.0, ll_fric * dt)
		var stage_ll: Dictionary = ctx["stage"]
		var prev_ll := pos
		pos += vel * dt
		_resolve_stage_collisions(prev_ll, stage_ll, float(ctx["time"]), mx, my, jump_h, ctx)
		return

	match state:
		"dizzy":
			hitstun_t -= dt
			vel.x = move_toward(vel.x, 0.0, 900.0 * dt)
			if hitstun_t <= 0.0:
				state = "idle" if on_ground else "air"
				shield_hp = 55.0
		"hitstun":
			hitstun_t -= dt
			if in_meteor_hitstun:
				meteor_cancel_t += dt
				# MELEE METEOR CANCEL!! After 8 frames (0.13s) of spike hitstun, Jump or Up-B cancels plummet!
				if meteor_cancel_t >= 0.13 and not on_ground and vel.y > 180.0:
					if jump_p and jumps_left > 0:
						in_meteor_hitstun = false
						hitstun_t = 0.0
						combo_victim_hits = 0
						jumps_left -= 1
						fast_falling = false
						vel = Vector2(mx * air_spd * 0.85, -jump_v * 0.94)
						state = "air"
						_sfx(ctx, "tech", -3.0, 1.18)
						_crowd(ctx, "gasp")
						_vfx(ctx, "ring", pos, 0.30, Color("72f2ff"), 38.0)
						_vfx(ctx, "text", pos + Vector2(-62.0, -34.0), 0.68, Color("72f2ff"), 16.0, Vector2.UP, "METEOR CANCEL!")
						return
					elif spc_p and my < -0.40 and special_cd <= 0.0:
						in_meteor_hitstun = false
						hitstun_t = 0.0
						combo_victim_hits = 0
						_start_special(mx, -1.0, ctx)
						_crowd(ctx, "gasp")
						_vfx(ctx, "text", pos + Vector2(-62.0, -34.0), 0.68, Color("72f2ff"), 16.0, Vector2.UP, "METEOR CANCEL!")
						return
			var h_spd := vel.length()
			if h_spd > 340.0:
				smoke_cd -= dt
				if smoke_cd <= 0.0:
					smoke_cd = 0.036 if h_spd > 620.0 else 0.046
					var sm_col := Color("ff5828") if (h_spd > 640.0 and percent >= 75.0) else (Color("ffae42") if h_spd > 520.0 else Color("e6eef8"))
					_vfx(ctx, "smoke", pos, 0.36, sm_col, 18.0 if h_spd > 640.0 else 12.0)
			if hitstun_t <= 0.0:
				combo_victim_hits = 0
				in_meteor_hitstun = false
				state = "idle" if on_ground else "air"
		"ledge":
			vel = Vector2.ZERO
			pos = ledge_pos + Vector2(ledge_side * 16.0, 22.0)
			facing = -ledge_side
			if jump_p or my < -0.55:
				vel = Vector2(-ledge_side * 170.0, -jump_v * 1.02)
				state = "air"
				jumps_left = maxi(1, max_jumps - 1)
				ledge_cd = 0.45
				_sfx(ctx, "jump", -6.0, 1.05)
			elif my > 0.65:
				state = "air"
				vel = Vector2(ledge_side * 65.0, 80.0)
				ledge_cd = 0.48
			elif shd_p:
				# Invulnerable Melee Ledge Roll onto stage!
				pos = ledge_pos + Vector2(-ledge_side * 28.0, -24.0)
				state = "dodge"
				dodge_t = 0.28
				invuln = maxf(invuln, 0.24)
				dodge_vel = Vector2(-ledge_side * 420.0, 0.0)
				on_ground = true
				ledge_cd = 0.48
				_sfx(ctx, "dodge", -6.0, 1.1)
			elif atk_p or spc_p or (mx * (-ledge_side) > 0.55):
				pos = ledge_pos + Vector2(-ledge_side * 24.0, -24.0)
				vel = Vector2(-ledge_side * 160.0, 0.0)
				on_ground = true
				invuln = maxf(invuln, 0.26)
				state = "idle"
				ledge_cd = 0.45
				if atk_p:
					_begin_move("ledge_atk", "fwd", 0.28, 0.04, 0.16, 9.5, 200.0, 0.9, 44.0, Vector2(32.0 * facing, 0.0), 38.0, false, false, false)
					_sfx(ctx, "dodge", -8.0, 1.15)
			return
		"dodge":
			dodge_t -= dt
			vel = dodge_vel
			if on_ground:
				dodge_vel.x = move_toward(dodge_vel.x, 0.0, 1400.0 * dt)
			if dodge_t <= 0.0:
				state = "idle" if on_ground else "air"
		"grab":
			grab_t -= dt
			vel.x = move_toward(vel.x, 0.0, 1400.0 * dt)
			if grab_victim != null:
				if grab_t <= 0.0:
					# Victim mashed out of grab!
					grab_victim.state = "air"
					grab_victim.grab_holder = null
					grab_victim.vel = Vector2(facing * 240.0, -260.0)
					grab_victim = null
					vel.x = -facing * 180.0
					state = "idle" if on_ground else "air"
					_sfx(ctx, "dodge", -5.0, 1.3)
					_vfx(ctx, "ring", pos, 0.2, Color.WHITE, 26.0)
				elif absf(mx) > 0.55 or absf(my) > 0.55:
					_execute_throw(mx, my, ctx)
				elif atk_p and pummel_cd <= 0.0:
					# Grab Pummel! Quick damage before throwing!
					pummel_cd = 0.22
					var pdmg := 3.2 * dmg_mul
					grab_victim.percent = minf(999.0, grab_victim.percent + pdmg)
					if str(ctx.get("rule_mode", "stock")) == "stamina":
						grab_victim.hp = maxf(1.0, grab_victim.hp - pdmg)
					dmg_dealt += pdmg
					grab_victim.hit_flash = 0.10
					_sfx(ctx, "pummel", -4.0, randf_range(0.95, 1.15))
					_voice(ctx, "attack", -7.0)
					_vfx(ctx, "hit", grab_victim.pos, 0.18, Color("ffe866"), 20.0)
			elif grab_t <= 0.0:
				state = "idle" if on_ground else "air"
		"charge":
			charge_t += dt
			vel.x = move_toward(vel.x, 0.0, 1400.0 * dt)
			if not atk_h or charge_t >= 0.85:
				_release_smash(ctx)
		"attack":
			_step_attack(dt, mx, my, jump_p, spc_p, ctx)
		"shield":
			shield_age += dt
			vel.x = move_toward(vel.x, 0.0, 1500.0 * dt)
			shield_hp -= dt * 11.5
			if shield_hp <= 0.0:
				_trigger_shield_break(ctx)
			elif not shd_h or not on_ground:
				state = "idle" if on_ground else "air"
			elif absf(mx) > 0.62:
				facing = -signf(mx)
				state = "dodge"
				dodge_t = 0.24
				invuln = maxf(invuln, 0.18)
				dodge_vel = Vector2(signf(mx) * 520.0, 0.0)
				_sfx(ctx, "dodge", -7.0, 1.08)
			elif my > 0.62:
				if on_soft_plat:
					# MELEE SHIELD-DROP!! Instant drop through platform out of shield!
					drop_thru_t = 0.22
					on_ground = false
					on_soft_plat = false
					pos.y += 6.0
					vel.y = 140.0
					state = "air"
					_sfx(ctx, "dodge", -8.0, 1.35)
					_vfx(ctx, "ring", pos, 0.16, Color("84e8ff"), 20.0)
				else:
					state = "dodge"
					dodge_t = 0.20
					invuln = maxf(invuln, 0.16)
					dodge_vel = Vector2.ZERO
					_sfx(ctx, "dodge", -7.0, 1.25)
			elif jump_p:
				squat_t = 0.046
				squat_hold = true
				squat_air_act = ""
				state = "idle"
			elif spc_p and my < -0.40 and special_cd <= 0.0:
				# Classic Melee Up-B Out-of-Shield punish!
				state = "idle"
				_start_special(mx, -1.0, ctx)
			elif c_atk and cy < -0.50:
				# Classic Melee Up-Smash Out-of-Shield punish!
				state = "idle"
				charge_t = 0.0
				charge_kind = "usmash"
				_release_smash(ctx)
			elif grb_p or atk_p:
				_start_grab(ctx)
		"freefall":
			vel.x = move_toward(vel.x, mx * air_spd * 0.85, 1300.0 * dt)
			if my > 0.65 and vel.y > 0.0:
				fast_falling = true
		_:
			if on_ground:
				fast_falling = false
				jumps_left = max_jumps
				if shd_h:
					state = "shield"
					shield_age = 0.0 # Opens crisp 5-frame Powershield parry window!
				elif grb_p:
					_start_grab(ctx)
				elif bool(inp.get("taunt_p", false)) and taunt_t <= 0.0 and hammer_t <= 0.0:
					var td := "up" if my < -0.35 else ("down" if my > 0.35 else "side")
					trigger_taunt(td, ctx)
				elif spc_p and special_cd <= 0.0:
					_start_special(mx, my, ctx)
				elif jump_p and (atk_p or c_atk):
					# Same-Frame Short-Hop Aerial Macro!
					squat_t = 0.046
					squat_hold = false
					squat_air_act = "c_atk" if c_atk else "atk"
					squat_air_x = cx if c_atk else mx
					squat_air_y = cy if c_atk else my
				elif c_atk:
					# Instant C-Stick Smash on the ground!
					if absf(cx) > 0.35:
						facing = 1.0 if cx > 0.0 else -1.0
					charge_t = 0.0
					charge_kind = "usmash" if cy < -0.55 else ("dsmash" if cy > 0.55 else "fsmash")
					_release_smash(ctx)
				elif atk_p:
					_start_normal_attack(mx, my, ctx)
				elif jump_p:
					squat_t = 0.046
					squat_hold = true
					squat_air_act = ""
				elif my > 0.62 and on_soft_plat:
					drop_thru_t = 0.22
					on_ground = false
					on_soft_plat = false
					pos.y += 6.0
					vel.y = 140.0
					state = "air"
				elif my > 0.62:
					state = "crouch"
					vel.x = move_toward(vel.x, 0.0, (680.0 if wavedash_t > 0.0 else 1800.0) * dt)
				else:
					var haz_g: bool = bool(ctx.get("hazards", true))
					var st_m := STAGES.stadium_mode(ctx["stage"], float(ctx["time"]), haz_g)
					var fric_k := STAGES.friction_scale(ctx["stage"], float(ctx["time"]), haz_g)
					var ice_k := fric_k if fric_k < 0.95 else (0.34 if wavedash_t > 0.0 else 1.0)
					if quirk == "slippery_luigi":
						ice_k *= 0.52
					var spd_buff := (1.24 if sky_blessing_t > 0.0 else (1.14 if giga_t > 0.0 else 1.0)) * (1.22 if turbo_aura_t > 0.0 else 1.0)
					if absf(mx) > 0.16:
						var new_f := 1.0 if mx > 0.0 else -1.0
						if state == "run" and new_f != facing and absf(vel.x) > run_spd * 0.52 and dash_t <= 0.0:
							# Expressive Nintendo Turnaround Skid Brake!
							skid_t = 0.16
							_sfx(ctx, "skid", -12.0, randf_range(0.92, 1.08))
							_vfx(ctx, "smoke", pos + Vector2(facing * 12.0, 20.0 * eff_scale()), 0.20, Color("e6f2ff"), 11.0)
						if state == "idle" or (dash_t > 0.0 and new_f != facing):
							# Crisp Melee Dash-Dance snap!
							dash_t = 0.16
							vel.x = new_f * run_spd * spd_buff * 0.92
							_vfx(ctx, "smoke", pos + Vector2(-new_f * 10.0, 20.0 * eff_scale()), 0.16, Color("8cecff") if st_m == "ice" else Color.WHITE, 9.0)
						facing = new_f
						var target_vx := mx * run_spd * spd_buff * (1.14 if dash_t > 0.0 else 1.0)
						var accel := (3100.0 if (vel.x * mx >= 0.0) else 4200.0) * ice_k
						vel.x = move_toward(vel.x, target_vx, accel * dt)
						state = "run"
					else:
						vel.x = move_toward(vel.x, 0.0, 2100.0 * ice_k * dt)
						state = "idle"
					# Stadium Sky Mode Turbo Boost Pads!
					if haz_g and boost_cd <= 0.0:
						for bp_v in STAGES.boost_pads(ctx["stage"], float(ctx["time"]), haz_g):
							var bp: Dictionary = bp_v
							var bpr: Rect2 = bp["rect"]
							if pos.x >= bpr.position.x and pos.x <= bpr.end.x and absf((pos.y + 22.0 * eff_scale()) - bpr.end.y) < 28.0:
								var bdir: float = float(bp["dir"])
								if absf(vel.x) > 90.0:
									bdir = signf(vel.x)
								boost_cd = 0.65
								dash_t = 0.36
								facing = bdir
								vel.x = bdir * run_spd * 1.54
								_sfx(ctx, "dodge", -4.5, 1.42)
								_vfx(ctx, "ring", pos, 0.26, Color("58ffea"), 32.0)
								_vfx(ctx, "text", pos + Vector2(-38.0, -34.0), 0.5, Color("58ffea"), 14.0, Vector2.UP, "BOOST!")
								break
					# Thematic Stage Bounce Pads (Beach Umbrellas, Castle Awnings, Hyper-Springs, Aether Pads!)
					if haz_g and boost_cd <= 0.0:
						for sp_v in STAGES.bounce_pads(ctx["stage"], float(ctx["time"]), haz_g):
							var sp: Dictionary = sp_v
							var spr: Rect2 = sp["rect"]
							if pos.x >= spr.position.x - 8.0 and pos.x <= spr.end.x + 8.0 and absf((pos.y + 22.0 * eff_scale()) - spr.end.y) < 30.0:
								vel.y = float(sp.get("vy", -760.0))
								on_ground = false
								state = "air"
								jumps_left = max_jumps
								boost_cd = 0.45
								_sfx(ctx, "bumper", -2.5, 1.18)
								_vfx(ctx, "ring", pos, 0.30, sp["col"], 46.0)
								_vfx(ctx, "text", pos + Vector2(-42.0, -36.0), 0.55, sp["col"], 15.0, Vector2.UP, "BOING!!")
								break
					# Sunken Sanctuary Ancient Warp Pedestals (press Down on pad to warp!)
					if haz_g and warp_cd <= 0.0 and my > 0.45:
						for wp_v in STAGES.warp_pads(ctx["stage"], haz_g):
							var wp: Dictionary = wp_v
							var wpp: Vector2 = wp["pos"]
							if pos.distance_to(wpp + Vector2(0.0, -20.0)) < 46.0:
								warp_cd = 2.0
								_vfx(ctx, "ring", pos, 0.32, Color("ffe472"), 42.0)
								pos = (wp["dest"] as Vector2)
								prev_pos = pos
								vel = Vector2(vel.x * 0.4, -140.0)
								on_ground = false
								state = "air"
								invuln = maxf(invuln, 0.28)
								_sfx(ctx, "warp_pad", -3.0, 1.0)
								_vfx(ctx, "ring", pos, 0.34, Color("ffe472"), 46.0)
								_vfx(ctx, "text", pos + Vector2(-38.0, -36.0), 0.55, Color("ffe472"), 15.0, Vector2.UP, "WARP!")
								break
			else:
				if wall_coyote > 0.0 and (not wall_jumped or quirk == "wall_god") and (jump_p or (mx * wall_side > 0.58)):
					# Clutch Stage Wall-Jump (Wall-Climber quirk gets infinite wall-jumps!)
					wall_jumped = (quirk != "wall_god")
					wall_coyote = 0.0
					fast_falling = false
					facing = wall_side
					vel = Vector2(wall_side * maxf(air_spd * 0.95, 300.0), -jump_v * 0.96)
					state = "air"
					_sfx(ctx, "djump", -5.0, 1.24)
					_vfx(ctx, "ring", pos + Vector2(-wall_side * 14.0, 0.0), 0.24, Color("72f2ff"), 26.0)
					_vfx(ctx, "text", pos + Vector2(-45.0, -32.0), 0.55, Color("72f2ff"), 14.0, Vector2.UP, "WALL JUMP!")
				elif shd_p and dodge_t <= 0.0:
					var ddir := Vector2(mx, my)
					if ddir.length() > 0.22:
						ddir = ddir.normalized()
					else:
						ddir = Vector2.ZERO
					state = "dodge"
					dodge_t = 0.24 if quirk == "dodge_god" else 0.22
					invuln = maxf(invuln, 0.23 if quirk == "dodge_god" else 0.17)
					dodge_vel = ddir * (590.0 if quirk == "dodge_god" else 520.0)
					vel = dodge_vel
					_sfx(ctx, "dodge", -7.0, 1.15)
				elif grb_p and (held_item != "" or _try_catch_item(ctx)):
					if held_item != "":
						_throw_held_item(mx, my, ctx)
				elif spc_p and special_cd <= 0.0:
					_start_special(mx, my, ctx)
				elif c_atk:
					# True Melee C-Stick Aerial: attacks along cx/cy while keeping Left-Stick drift!
					_start_aerial(cx, cy, ctx)
				elif atk_p:
					_start_aerial(mx, my, ctx)
				elif jump_p and coyote_t > 0.0 and jumps_left == max_jumps:
					# Forgiving 4-Frame Edge Coyote Ground Jump (never wastes double-jump!)
					coyote_t = 0.0
					fast_falling = false
					vel.y = -jump_v * (1.0 if jump_h else 0.72)
					vel.x = lerpf(vel.x, mx * air_spd, 0.48)
					jumps_left = maxi(0, max_jumps - 1)
					_sfx(ctx, "jump", -7.0, 1.0)
					_voice(ctx, "jump", -6.5)
					_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.22, Color.WHITE, 11.0)
				elif jump_p and jumps_left > 0:
					jumps_left -= 1
					fast_falling = false
					jump_spin_t = 0.34
					var j_buff := 1.16 if sky_blessing_t > 0.0 else 1.0
					vel.y = -jump_v * j_buff * (0.92 if arch != "puff" else 0.84)
					if absf(mx) > 0.2:
						vel.x = mx * air_spd * (1.18 if sky_blessing_t > 0.0 else 1.0)
						facing = 1.0 if mx > 0.0 else -1.0
					_sfx(ctx, "djump", -7.0, 1.0 + float(max_jumps - jumps_left) * 0.06)
					_voice(ctx, "jump", -6.0)
					_vfx(ctx, "ring", pos + Vector2(0.0, 20.0 * eff_scale()), 0.22, Color("ffe866") if sky_blessing_t > 0.0 else Color.WHITE, 18.0)
				else:
					var air_boost := 1.22 if turbo_aura_t > 0.0 else 1.0
					var target_ax := mx * air_spd * air_boost
					vel.x = move_toward(vel.x, target_ax, 1650.0 * dt)
					if my > 0.58 and vel.y > 0.0 and not fast_falling:
						fast_falling = true
						_vfx(ctx, "ring", pos + Vector2(0.0, -18.0), 0.14, Color("ffe866"), 10.0)
					if my > 0.58:
						drop_thru_t = maxf(drop_thru_t, 0.1)

	# Gravity + Wind + Stage Hazard Physics + Collisions
	var stage: Dictionary = ctx["stage"]
	var stage_t: float = float(ctx["time"])
	var haz_on: bool = bool(ctx.get("hazards", true))
	var g_scale := STAGES.gravity_scale(stage, stage_t, haz_on)
	if state != "dodge":
		var f_max := fall_max * (1.45 if fast_falling else 1.0)
		var g_eff := grav * g_scale * (1.35 if fast_falling else 1.0)
		if state == "hitstun":
			g_eff *= 0.72
			f_max = maxf(f_max, 900.0)
		vel.y = minf(vel.y + g_eff * dt, f_max)
	# Updrafts (Grand Prix Volcano Thermal Vent, Moonlit Fountain Crystal Geyser, Gullhaven Biplane Slipstream!)
	var upd := STAGES.updraft_force(stage, pos, stage_t, haz_on)
	if upd < -1.0 and state != "ledge":
		vel.y = maxf(vel.y + upd * dt, -640.0)
		if str(stage.get("id", "")) == "fountain" and upd < -1100.0:
			jumps_left = maxi(jumps_left, max_jumps - 1)
	# Aurelia Sky-Citadel Golden Wind-Chime Sky-Ring Blessing!
	var sring := STAGES.sky_ring(stage, stage_t, haz_on)
	if not sring.is_empty() and sky_blessing_t <= 0.6:
		var srp: Vector2 = sring["pos"]
		if pos.distance_to(srp) <= float(sring["rad"]) + 24.0 * eff_scale():
			sky_blessing_t = 4.5
			jumps_left = max_jumps
			_sfx(ctx, "coin", -3.0, 1.12)
			_vfx(ctx, "ring", srp, 0.34, Color("ffd966"), 46.0)
			_vfx(ctx, "text", pos + Vector2(-54.0, -38.0), 0.75, Color("ffd966"), 15.0, Vector2.UP, "SKY BLESSING!")
	var wf := STAGES.wind_force(stage, stage_t, haz_on)
	if absf(wf) > 1.0 and state != "ledge":
		vel.x += wf * dt

	var prev_pos := pos
	pos += (vel + carry_vel) * dt
	carry_vel = Vector2.ZERO
	if star_t > 0.0:
		_check_starman_ram(ctx)
	if hammer_t > 0.0:
		_check_hammer_swing(ctx)
	if giga_t > 0.0:
		_check_giga_stomp(ctx)
	_resolve_stage_collisions(prev_pos, stage, stage_t, mx, my, jump_h, ctx)
	_check_blast_zones(stage, ctx)


func _step_warp_star(dt: float, inp: Dictionary, ctx: Dictionary) -> void:
	warp_star_t -= dt
	invuln = maxf(invuln, 0.25)
	var stage: Dictionary = ctx["stage"]
	var main_r: Rect2 = stage["solids"][0]
	var floor_y := main_r.position.y
	if warp_star_phase == "rise":
		vel = Vector2(0.0, -1180.0)
		pos += vel * dt
		if int(anim_t * 30.0) % 2 == 0:
			_vfx(ctx, "ring", pos, 0.24, Color("ffe855"), 26.0)
		if pos.y < -480.0 or warp_star_t <= 1.55:
			warp_star_phase = "aim"
			warp_star_x = clampf(pos.x, main_r.position.x + 25.0, main_r.end.x - 25.0)
			vel = Vector2.ZERO
	elif warp_star_phase == "aim":
		var mx_w: float = float(inp.get("mx", 0.0))
		if is_cpu:
			# CPU steers Warp Star toward nearest rival!
			for cand in ctx["fighters"]:
				if cand != self and cand.state != "ko":
					mx_w = clampf((cand.pos.x - warp_star_x) / 90.0, -1.0, 1.0)
					break
		warp_star_x = clampf(warp_star_x + mx_w * 520.0 * dt, main_r.position.x - 40.0, main_r.end.x + 40.0)
		pos = Vector2(warp_star_x, -460.0)
		if warp_star_t <= 0.42:
			warp_star_phase = "dive"
			_sfx(ctx, "hit_spike", -2.0, 1.1)
	else:
		vel = Vector2(0.0, 1650.0)
		pos += vel * dt
		if int(anim_t * 40.0) % 2 == 0:
			_vfx(ctx, "smoke", pos, 0.24, Color("ffe855"), 22.0)
		if pos.y >= floor_y - 24.0 * eff_scale() or warp_star_t <= 0.0:
			pos.y = minf(pos.y, floor_y - 22.0 * eff_scale())
			vel = Vector2(0.0, -260.0)
			warp_star_t = 0.0
			warp_star_phase = ""
			state = "air"
			on_ground = false
			_sfx(ctx, "warp_boom", -0.5, 0.92)
			_crowd(ctx, "cheer")
			ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 24.0)
			ctx["kill_flash"] = 0.20
			_vfx(ctx, "killspark", pos, 0.48, Color("ffe855"), 115.0)
			_vfx(ctx, "ring", pos, 0.42, Color("ff9238"), 135.0)
			_vfx(ctx, "text", pos + Vector2(-72.0, -52.0), 0.95, Color("ffe855"), 20.0, Vector2.UP, "WARP STAR CRASH!!")
			var team_mode: bool = bool(ctx.get("team_mode", false))
			for other in ctx["fighters"]:
				if other == self or other.state in ["ko", "dodge", "held"] or other.invuln > 0.0:
					continue
				if team_mode and other.team == team:
					continue
				if other.pos.distance_to(pos) <= 165.0:
					var dx := signf(other.pos.x - pos.x) if absf(other.pos.x - pos.x) > 4.0 else facing
					other.apply_hit(self, 29.0, 340.0, 1.65, 58.0, dx, false, true, ctx, true)


func _step_omnislash(dt: float, ctx: Dictionary) -> void:
	omni_t -= dt
	invuln = maxf(invuln, 0.25)
	if omni_victim == null or omni_victim.state == "ko":
		# Dash forward searching for target if we haven't caught one yet!
		pos.x += facing * 1050.0 * dt
		if int(anim_t * 36.0) % 2 == 0:
			_vfx(ctx, "ring", pos, 0.18, Color("ffe855"), 32.0)
		var team_mode: bool = bool(ctx.get("team_mode", false))
		for other in ctx["fighters"]:
			if other == self or other.state in ["ko", "held"] or other.invuln > 0.5:
				continue
			if team_mode and other.team == team:
				continue
			if other.pos.distance_to(pos) <= 95.0:
				omni_victim = other
				omni_hits = 0
				omni_t = 0.88
				other.vel = Vector2.ZERO
				other.hitstun_t = 0.95
				other.state = "hitstun"
				_sfx(ctx, "tipper", -1.5, 1.18)
				_vfx(ctx, "killspark", other.pos, 0.35, Color("ffe855"), 78.0)
				break
		if omni_t <= 0.0:
			vel = Vector2(facing * 180.0, -180.0)
			state = "air"
		return
	# Rapid 5-hit anime cross-slash barrage around trapped victim!
	var vp: Vector2 = omni_victim.pos
	omni_victim.vel = Vector2.ZERO
	omni_victim.hitstun_t = maxf(omni_victim.hitstun_t, 0.30)
	var expected_hits := int(floorf((0.88 - omni_t) / 0.14)) + 1
	if expected_hits > omni_hits and omni_hits < 5:
		omni_hits += 1
		var ang_s := float(omni_hits) * 1.28
		pos = vp + Vector2(cos(ang_s) * 44.0, sin(ang_s) * 28.0)
		facing = signf(vp.x - pos.x) if absf(vp.x - pos.x) > 2.0 else 1.0
		var sdmg := 6.5 * dmg_mul
		omni_victim.percent = minf(999.0, omni_victim.percent + sdmg)
		if str(ctx.get("rule_mode", "stock")) == "stamina":
			omni_victim.hp = maxf(1.0, omni_victim.hp - sdmg)
		dmg_dealt += sdmg
		omni_victim.hit_flash = 0.12
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 11.0)
		_sfx(ctx, "tipper", -2.0, 0.95 + float(omni_hits) * 0.09)
		_vfx(ctx, "hit", vp + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0)), 0.24, Color("7ceeff") if omni_hits % 2 == 0 else Color("ffe855"), 54.0)
	if omni_t <= 0.0:
		var fin_v: RefCounted = omni_victim
		omni_victim = null
		state = "air"
		vel = Vector2(-facing * 140.0, -240.0)
		if fin_v != null and fin_v.state != "ko":
			fin_v.apply_hit(self, 22.0 * dmg_mul, 380.0, 1.95, 36.0, facing, false, true, ctx, true)


func _check_giga_stomp(ctx: Dictionary) -> void:
	var team_mode: bool = bool(ctx.get("team_mode", false))
	var r_hit := 58.0 * eff_scale()
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if star_hit_cds.has(other.slot):
			continue
		if pos.distance_to(other.pos) < r_hit:
			star_hit_cds[other.slot] = 0.52
			var dx := signf(other.pos.x - pos.x) if absf(other.pos.x - pos.x) > 4.0 else facing
			other.apply_hit(self, 22.0, 300.0, 1.48, 48.0, dx, false, true, ctx)


func _check_hammer_swing(ctx: Dictionary) -> void:
	var team_mode: bool = bool(ctx.get("team_mode", false))
	var hpos := pos + Vector2(facing * 32.0 * eff_scale(), -4.0)
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if hammer_hit_cds.has(other.slot):
			continue
		if hpos.distance_to(other.pos) < 52.0 * eff_scale():
			hammer_hit_cds[other.slot] = 0.42
			var dx := signf(other.pos.x - pos.x) if absf(other.pos.x - pos.x) > 4.0 else facing
			_sfx(ctx, "hammer", -1.5, randf_range(0.92, 1.08))
			_vfx(ctx, "hit", other.pos, 0.36, Color("ffd43b"), 52.0)
			other.apply_hit(self, 21.0, 315.0, 1.50, 44.0, dx, false, true, ctx)


func _check_starman_ram(ctx: Dictionary) -> void:
	var team_mode: bool = bool(ctx.get("team_mode", false))
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if star_hit_cds.has(other.slot):
			continue
		if pos.distance_to(other.pos) < 42.0 * eff_scale():
			star_hit_cds[other.slot] = 0.45
			var dx := signf(other.pos.x - pos.x) if absf(other.pos.x - pos.x) > 4.0 else facing
			other.apply_hit(self, 15.0, 260.0, 1.35, 52.0, dx, false, true, ctx)


func _resolve_stage_collisions(prev_pos: Vector2, stage: Dictionary, stage_t: float, mx: float, my: float, jump_h: bool, ctx: Dictionary) -> void:
	var sc := eff_scale()
	var half_w := 16.0 * sc
	var foot_h := 22.0 * sc
	var was_ground := on_ground
	var was_soft_plat := on_soft_plat
	var haz_p: bool = bool(ctx.get("hazards", true))
	on_ground = false
	on_soft_plat = false

	for s in STAGES.all_solids(stage, stage_t, haz_p):
		var r: Rect2 = s
		if pos.x + half_w > r.position.x and pos.x - half_w < r.end.x:
			if vel.y >= 0.0 and prev_pos.y + foot_h <= r.position.y + 18.0 and pos.y + foot_h >= r.position.y:
				pos.y = r.position.y - foot_h
				_on_land(false, mx, ctx, was_ground)
				continue
			if vel.y < 0.0 and prev_pos.y - 20.0 * sc >= r.end.y - 12.0 and pos.y - 20.0 * sc <= r.end.y:
				pos.y = r.end.y + 20.0 * sc
				vel.y = absf(vel.y) * 0.35
				continue
		if pos.y + foot_h > r.position.y + 8.0 and pos.y - 18.0 * sc < r.end.y:
			var hit_w_norm := 0.0
			if prev_pos.x + half_w <= r.position.x + 14.0 and pos.x + half_w > r.position.x:
				pos.x = r.position.x - half_w
				hit_w_norm = -1.0
			elif prev_pos.x - half_w >= r.end.x - 14.0 and pos.x - half_w < r.end.x:
				pos.x = r.end.x + half_w
				hit_w_norm = 1.0
			if hit_w_norm != 0.0:
				if state == "hitstun" and absf(vel.x) > 220.0:
					# MELEE WALL-TECH & WALL-TECH JUMP!!
					if tech_buf_t > 0.0:
						tech_buf_t = 0.0
						hitstun_t = 0.0
						in_meteor_hitstun = false
						combo_victim_hits = 0
						techs_landed += 1
						invuln = maxf(invuln, 0.24)
						wall_jumped = false
						state = "air"
						facing = hit_w_norm
						if jump_h or my < -0.45:
							vel = Vector2(hit_w_norm * 240.0, -jump_v * 0.96)
							_crowd(ctx, "cheer")
							_vfx(ctx, "text", pos + Vector2(-58.0, -34.0), 0.65, Color("72f2ff"), 16.0, Vector2.UP, "WALL TECH JUMP!")
						else:
							vel = Vector2(hit_w_norm * 85.0, -140.0)
							_vfx(ctx, "text", pos + Vector2(-48.0, -34.0), 0.60, Color("72f2ff"), 16.0, Vector2.UP, "WALL TECH!")
						_sfx(ctx, "tech", -3.5, 1.08)
						_vfx(ctx, "ring", pos, 0.28, Color("72f2ff"), 38.0)
					else:
						vel.x = -vel.x * 0.65
						_sfx(ctx, "hit_med", -5.0, 0.85)
						_vfx(ctx, "hit", pos, 0.22, Color.WHITE, 26.0)
				else:
					vel.x = minf(0.0, vel.x) if hit_w_norm < 0.0 else maxf(0.0, vel.x)
					if not on_ground:
						wall_side = hit_w_norm
						wall_coyote = 0.14

	if not on_ground and drop_thru_t <= 0.0 and vel.y >= 0.0 and state != "hitstun":
		var snap_up := 26.0 if (was_ground and was_soft_plat) else 18.0
		var snap_dn := 12.0 if (was_ground and was_soft_plat) else 2.0
		for pd_v in STAGES.all_platforms(stage, stage_t, haz_p):
			var pd: Dictionary = pd_v
			var pr: Rect2 = pd["rect"]
			if pos.x + half_w * 0.75 > pr.position.x and pos.x - half_w * 0.75 < pr.end.x:
				if prev_pos.y + foot_h <= pr.position.y + snap_up and pos.y + foot_h >= pr.position.y - snap_dn:
					pos.y = pr.position.y - foot_h
					carry_vel = pd["vel"] as Vector2
					_on_land(true, mx, ctx, was_ground)
					break

	if not on_ground and ledge_cd <= 0.0 and state in ["air", "freefall", "attack"] and vel.y > -120.0:
		for l in STAGES.ledges_for(stage):
			var lp: Vector2 = l["pos"]
			var lside: float = float(l["side"])
			if pos.distance_to(lp + Vector2(lside * 12.0, 14.0)) < 36.0:
				var taken := false
				for other in ctx["fighters"]:
					if other != self and other.state == "ledge" and other.ledge_pos.distance_to(lp) < 8.0:
						taken = true
						break
				if not taken:
					state = "ledge"
					ledge_pos = lp
					ledge_side = lside
					vel = Vector2.ZERO
					jumps_left = max_jumps
					wall_jumped = false
					ledge_grabs += 1
					if ledge_grabs == 1:
						invuln = maxf(invuln, 0.38)
						_vfx(ctx, "ring", lp, 0.2, Color("ffe855"), 16.0)
					else:
						# Anti-stall Melee ledge regrab decay (no free invuln on repeat regrabs!)
						_vfx(ctx, "ring", lp, 0.22, Color("ff4448"), 18.0)
					hitbox_active = false
					_sfx(ctx, "ledge_grab", -6.0, 1.12)
					break

	if was_ground and not on_ground:
		if landing_lag_t > 0.0 or (state == "attack" and move_t > move_end and move_name != "up_b"):
			# MELEE EDGE-CANCEL!! Sliding off a platform/ledge clears landing & attack endlag!
			landing_lag_t = 0.0
			hitbox_active = false
			armored = false
			state = "air"
			_sfx(ctx, "lcancel", -7.0, 1.25)
			_vfx(ctx, "ring", pos + Vector2(0.0, 16.0), 0.20, Color("84f4ff"), 22.0)
			_vfx(ctx, "text", pos + Vector2(-50.0, -32.0), 0.52, Color("84f4ff"), 14.0, Vector2.UP, "EDGE CANCEL!")
		elif state in ["idle", "run", "crouch"]:
			state = "air"


func _on_land(soft: bool, mx: float, ctx: Dictionary, was_ground_before: bool = false) -> void:
	var was_air := not was_ground_before
	var land_vy := vel.y
	on_ground = true
	on_soft_plat = soft
	fast_falling = false
	jumps_left = max_jumps
	wall_jumped = false
	wall_coyote = 0.0
	ledge_grabs = 0
	jump_spin_t = 0.0
	if was_air and land_vy > 120.0:
		land_squash_t = 0.14
		if size_mul >= 1.45:
			ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 6.5)
			_sfx(ctx, "land_heavy", -4.5, 0.72)
		elif land_vy > 210.0:
			var is_hvy := weight >= 115.0 or size_mul >= 1.2
			_sfx(ctx, "land_heavy" if is_hvy else "land_light", -8.0 if is_hvy else -11.0, randf_range(0.92, 1.08))
	if state == "hitstun" and vel.y > 220.0:
		# MELEE GROUND TECH / TECH-ROLL!!
		if tech_buf_t > 0.0:
			tech_buf_t = 0.0
			hitstun_t = 0.0
			in_meteor_hitstun = false
			combo_victim_hits = 0
			techs_landed += 1
			invuln = maxf(invuln, 0.24)
			vel.y = 0.0
			if absf(mx) > 0.35:
				state = "dodge"
				dodge_t = 0.22
				dodge_vel = Vector2(signf(mx) * 460.0, 0.0)
			else:
				state = "idle"
				vel.x = 0.0
			_sfx(ctx, "tech", -4.0, 1.0)
			_vfx(ctx, "ring", pos, 0.28, Color("72f2ff"), 34.0)
			_vfx(ctx, "text", pos + Vector2(-42.0, -34.0), 0.55, Color("72f2ff"), 16.0, Vector2.UP, "TECH!")
			return
		# Missed tech: dramatic bounce!
		vel.y = -vel.y * 0.42
		on_ground = false
		_sfx(ctx, "hit_med", -6.0, 0.85)
		_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.25, Color.WHITE, 16.0)
		return
	vel.y = 0.0
	if state == "dodge":
		# TRUE MELEE WAVEDASH & PLATFORM WAVELAND!!
		var wd_vx := dodge_vel.x * 1.42
		vel.x = wd_vx
		dodge_t = 0.0
		state = "idle"
		if absf(wd_vx) > 95.0:
			wavedash_t = 0.16
			landing_lag_t = 0.06
			wavedashes_landed += 1
			_sfx(ctx, "wavedash", -5.5, 1.06 if soft else 0.96)
			_vfx(ctx, "smoke", pos + Vector2(-signf(wd_vx) * 8.0, 20.0), 0.24, Color("a8f0ff"), 16.0)
			_vfx(ctx, "ring", pos + Vector2(0.0, 18.0), 0.18, Color("84f4ff"), 20.0)
			if soft:
				_vfx(ctx, "text", pos + Vector2(-46.0, -30.0), 0.48, Color("84f4ff"), 13.0, Vector2.UP, "WAVELAND!")
			elif absf(wd_vx) > 360.0:
				_vfx(ctx, "text", pos + Vector2(-48.0, -30.0), 0.45, Color("a8f0ff"), 12.0, Vector2.UP, "WAVEDASH!")
		else:
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.2, Color("b8f0ff"), 14.0)
	elif state == "attack" and move_name.begins_with("air_"):
		hitbox_active = false
		armored = false
		state = "idle"
		if lcancel_buf_t > 0.0:
			# MELEE L-CANCEL!! Zero landing lag + crisp white flash + audio tick!
			lcancel_buf_t = 0.0
			landing_lag_t = 0.0
			lcancels_landed += 1
			hit_flash = 0.08
			_sfx(ctx, "lcancel", -5.5, 1.1)
			_vfx(ctx, "ring", pos + Vector2(0.0, 18.0), 0.18, Color.WHITE, 24.0)
		else:
			landing_lag_t = 0.085
			if was_air:
				_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.16, Color.WHITE, 10.0)
	elif state == "freefall":
		hitbox_active = false
		armored = false
		landing_lag_t = 0.14
		state = "idle"
		if was_air:
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.18, Color.WHITE, 12.0)
	elif state == "air":
		state = "idle"
		if was_air:
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.16, Color.WHITE, 9.0)


func _check_blast_zones(stage: Dictionary, ctx: Dictionary) -> void:
	var br: Rect2 = stage["blast"]
	if br.has_point(pos):
		return
	var pcol := ART.slot_color(slot, bool(ctx.get("team_mode", false)), team)
	# TOP BLAST ZONE = CLASSIC SMASH STAR-KO!!
	if pos.y < br.position.y:
		var sx := clampf(pos.x, br.position.x + 120.0, br.end.x - 120.0)
		_vfx(ctx, "star_ko", Vector2(sx, br.position.y + 80.0), 0.95, pcol, 30.0)
		_sfx(ctx, "star_ko", -2.5, randf_range(0.95, 1.08))
		_voice(ctx, "ko", -1.2)
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 14.0)
	else:
		var ko_dir := (Vector2.ZERO - pos).normalized()
		var clamp_p := Vector2(clampf(pos.x, br.position.x + 25.0, br.end.x - 25.0), clampf(pos.y, br.position.y + 25.0, br.end.y - 25.0))
		_vfx(ctx, "ko", clamp_p, 0.72, pcol, 90.0, ko_dir)
		_sfx(ctx, "ko", -1.5, randf_range(0.92, 1.08))
		_sfx(ctx, "blast_boom", -3.0, randf_range(0.94, 1.06))
		_voice(ctx, "ko", -1.5)
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 18.0)

	falls += 1
	if str(ctx.get("rule_mode", "stock")) != "time":
		stocks = maxi(0, stocks - 1)
	if last_hit_by >= 0 and last_hit_by != slot:
		for other in ctx["fighters"]:
			if other.slot == last_hit_by:
				other.kos += 1
				other.streak_kos += 1
				last_killer_slot = other.slot
				if other.quirk == "vampire_drain":
					other.percent = maxf(0.0, other.percent - 22.0)
					other.hp = minf(other.max_hp, other.hp + 22.0)
					_vfx(ctx, "ring", other.pos, 0.36, Color("ff4478"), 44.0)
					_vfx(ctx, "text", other.pos + Vector2(-50.0, -38.0), 0.78, Color("ff6288"), 15.0, Vector2.UP, "-22% DRAIN!")
				ctx["last_ko_msg"] = "%s KO'd %s!" % [str(other.data["name"]).to_upper(), str(data["name"]).to_upper()]
				_record_ko_hype(other, ctx, not on_ground and absf(pos.x) > 380.0)
				# Stylish CPU micro-taunt after scoring a clean KO when safe!
				if other.is_cpu and other.on_ground and other.state == "idle" and other.taunt_t <= 0.0:
					var safe_t := true
					for foe in ctx["fighters"]:
						if foe != other and foe != self and foe.state != "ko" and (foe.pos as Vector2).distance_to(other.pos) < 235.0:
							safe_t = false
							break
					if safe_t:
						var cpu_dirs := ["up", "side", "down"]
						other.taunt_dir = str(cpu_dirs[other.kos % 3])
						other.taunt_t = 0.68
						_sfx(ctx, "taunt", -8.0, 1.05)
				break
	state = "ko"
	ko_flash_t = 0.75
	hitbox_active = false
	grab_victim = null
	grab_holder = null
	ko_timer = 1.15


# ========================== ATTACKS & SPECIALS ==========================

func _try_use_held_weapon(mx: float, my: float, ctx: Dictionary) -> bool:
	if held_item == "ray_gun":
		if ray_ammo > 0:
			ray_ammo -= 1
			_spawn_proj(ctx, "ray_bolt", pos + Vector2(facing * 28.0 * eff_scale(), -4.0), Vector2(facing * 980.0, 0.0), 8.5, 130.0, 0.65, 34.0, 12.0, 0.95, Color("64ff88"))
			_sfx(ctx, "laser", -3.5, 1.38)
			_vfx(ctx, "ring", pos + Vector2(facing * 26.0 * eff_scale(), -4.0), 0.16, Color("64ff88"), 18.0)
			_begin_move("ray_shot", "fwd", 0.17, 0.99, 0.99, 0.0, 0.0, 0.0, 34.0, Vector2.ZERO, 0.0, false, false, false)
			if ray_ammo <= 0:
				_vfx(ctx, "text", pos + Vector2(-42.0, -36.0), 0.55, Color("ff9258"), 13.0, Vector2.UP, "EMPTY! [GRAB] THROW")
		else:
			_throw_held_item(mx, my, ctx)
		return true
	elif held_item == "fire_flower":
		if fire_fuel > 0.0:
			fire_fuel = maxf(0.0, fire_fuel - 0.34)
			for fi in 3:
				var fvx := facing * (340.0 + float(fi) * 95.0)
				var fvy := randf_range(-55.0, 55.0)
				_spawn_proj(ctx, "fire_puff", pos + Vector2(facing * (24.0 + float(fi) * 14.0), -2.0), Vector2(fvx, fvy), 4.2, 65.0, 0.28, 52.0, 16.0, 0.34, Color("ff6c24"))
			_sfx(ctx, "fire_stream", -4.0, randf_range(0.95, 1.15))
			_begin_move("fire_spray", "fwd", 0.20, 0.99, 0.99, 0.0, 0.0, 0.0, 48.0, Vector2.ZERO, 0.0, false, false, false)
			if fire_fuel <= 0.0:
				held_item = ""
		else:
			held_item = ""
		return true
	elif held_item in ["bumper", "crate", "bomb", "mushroom_mini"]:
		_throw_held_item(mx, my, ctx)
		return true
	return false


func _start_normal_attack(mx: float, my: float, ctx: Dictionary) -> void:
	var is_pivot := dash_t > 0.0 and absf(mx) > 0.25 and signf(mx) != facing
	if absf(mx) > 0.25:
		facing = 1.0 if mx > 0.0 else -1.0
	if _try_use_held_weapon(mx, my, ctx):
		return
	# Sliding Dash Attack when sprinting fast forward (pivoting cancels into crisp F-Tilt/F-Smash!)
	var wpn := str(data.get("weapon", "none"))
	if not is_pivot and state == "run" and absf(vel.x) > run_spd * 0.72 and absf(my) < 0.45 and held_item != "bat":
		if arch in ["puff", "creature"]:
			# Bouncy Belly-Flop Dash Attack!
			vel = Vector2(facing * (run_spd * 1.12), -145.0)
			on_ground = false
			_begin_move("dash_atk", "fwd", 0.34, 0.05, 0.22, 10.5, 215.0, 1.02, 50.0, Vector2(26.0 * facing, 4.0), 38.0, false, true, false)
		elif arch == "swordie" or wpn in ["sword", "saber"]:
			vel.x = facing * (run_spd * 1.22)
			_begin_move("dash_atk", "fwd", 0.32, 0.05, 0.18, 10.5, 205.0, 0.98, 44.0, Vector2(38.0 * facing, 0.0), 42.0, false, false, false)
		else:
			vel.x = facing * (run_spd * 1.15)
			_begin_move("dash_atk", "fwd", 0.32, 0.05, 0.19, 9.5, 200.0, 0.96, 46.0, Vector2(30.0 * facing, 2.0), 34.0, false, false, false)
		_swing_sfx(ctx, false)
		_voice(ctx, "attack", -5.8)
		return
	# Chargeable Smashes (crisp analog Tilt 0.18..0.76 vs full-flick Smash > 0.76!)
	if absf(mx) > 0.76 or held_item == "bat":
		state = "charge"
		charge_t = 0.0
		charge_kind = "fsmash"
		charge_dir = Vector2(facing, 0.0)
		return
	elif my < -0.76:
		state = "charge"
		charge_t = 0.0
		charge_kind = "usmash"
		charge_dir = Vector2(0.0, -1.0)
		return
	elif my > 0.76:
		state = "charge"
		charge_t = 0.0
		charge_kind = "dsmash"
		charge_dir = Vector2(0.0, 1.0)
		return

	var rng_reach := 41.0 if (arch == "swordie" or wpn in ["sword", "saber"]) else (35.0 if wpn in ["hammer", "club", "wand"] else 31.0)
	if my < -0.28:
		# Rising launcher Up-Tilt (extra snappy on brawlers/spacies!)
		var ut_ang := 86.0 if arch in ["brawler", "spacie"] else 82.0
		_begin_move("utilt", "up", 0.25 if arch in ["brawler", "spacie"] else 0.26, 0.04, 0.16, 8.5 if arch == "brawler" else 8.0, 200.0, 0.92, ut_ang, Vector2(10.0 * facing, -32.0), rng_reach, false, false, false)
		_voice(ctx, "attack", -6.5)
	elif my > 0.28:
		_begin_move("dtilt", "down", 0.24, 0.05, 0.15, 7.5, 165.0, 0.85, 34.0, Vector2(26.0 * facing, 14.0), rng_reach * 0.94, false, false, false)
	elif absf(mx) > 0.18:
		# Crisp Forward-Tilt (spacers & Pivot F-Tilt!)
		_begin_move("ftilt", "fwd", 0.25, 0.05, 0.15, 9.2, 188.0, 0.92, 38.0, Vector2(36.0 * facing, 0.0), rng_reach * 1.08, false, is_pivot, false)
		_voice(ctx, "attack", -6.5)
	else:
		# 3-Hit Jab Combo!
		jab_step = (jab_step % 3) + 1
		jab_win_t = 0.42
		if jab_step == 1:
			_begin_move("jab1", "fwd", 0.16, 0.03, 0.10, 4.0, 85.0, 0.35, 55.0, Vector2(27.0 * facing, 0.0), rng_reach * 0.85, false, false, false)
		elif jab_step == 2:
			_begin_move("jab2", "fwd", 0.17, 0.04, 0.11, 4.6, 95.0, 0.42, 52.0, Vector2(29.0 * facing, -2.0), rng_reach * 0.88, false, false, false)
		else:
			_begin_move("jab3", "fwd", 0.26, 0.05, 0.14, 8.0, 200.0, 0.98, 40.0, Vector2(34.0 * facing, 0.0), rng_reach * 1.02, false, true, false)
			_voice(ctx, "attack", -5.2)
			jab_step = 0
	_swing_sfx(ctx, false)


func _release_smash(ctx: Dictionary) -> void:
	var c_bonus := 1.0 + clampf(charge_t, 0.0, 0.85) * 0.45
	var wpn := str(data.get("weapon", "none"))
	var is_blade := (arch == "swordie" or wpn in ["sword", "saber"])
	var is_arcane := (arch in ["mage", "zoner"] or wpn in ["wand", "blaster"])
	var is_bonk := (wpn in ["pan", "guitar", "wrench"])
	var reach := 50.0 if (is_blade or is_arcane) else (45.0 if (arch == "heavy" or wpn in ["hammer", "club"]) else 38.0)
	if held_item == "bat" and charge_kind == "fsmash":
		held_item = ""
		_begin_move("homerun", "fwd", 0.48, 0.09, 0.22, 32.0, 460.0, 2.35, 36.0, Vector2(40.0 * facing, -2.0), 48.0, false, true, true)
		charge_t = 0.0
		_sfx(ctx, "swing_heavy", -4.0, 0.78)
		_voice(ctx, "special", -1.5)
		return
	var bs_bonus := 1.0
	if held_item == "beam_sword":
		reach = 78.0
		bs_bonus = 1.25
		_sfx(ctx, "laser", -4.0, 1.35)
	if quirk == "one_punch":
		bs_bonus *= 1.42
	if arch == "heavy" or quirk == "heavy_armor":
		armored = true # Super-Armor on Heavy & Titan Armor Smashes!
	var op_kb := 1.22 if quirk == "one_punch" else 1.0
	match charge_kind:
		"usmash":
			_begin_move("usmash", "up", 0.40, 0.07, 0.20, 15.0 * c_bonus * bs_bonus, 235.0, 1.18 * c_bonus * op_kb, 84.0, Vector2(8.0 * facing, -36.0), reach, false, c_bonus > 1.12 or bs_bonus > 1.0, false)
		"dsmash":
			_begin_move("dsmash", "down", 0.38, 0.06, 0.20, 14.0 * c_bonus * bs_bonus, 220.0, 1.14 * c_bonus * op_kb, 28.0, Vector2(0.0, 12.0), reach * 1.25, false, c_bonus > 1.12 or bs_bonus > 1.0, false)
			if arch == "heavy" or wpn in ["hammer", "club"]:
				_vfx(ctx, "smoke", pos + Vector2(-24.0, 16.0), 0.24, Color("ffe88a"), 16.0)
				_vfx(ctx, "smoke", pos + Vector2(24.0, 16.0), 0.24, Color("ffe88a"), 16.0)
				ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 6.0)
		_:
			_begin_move("fsmash", "fwd", 0.42, 0.08, 0.22, 16.8 * c_bonus * bs_bonus, 248.0, 1.26 * c_bonus * op_kb, 38.0, Vector2(38.0 * facing, -2.0), reach, false, c_bonus > 1.12 or bs_bonus > 1.0 or is_bonk, false)
			if is_arcane:
				_vfx(ctx, "ring", pos + Vector2(facing * 36.0, -2.0), 0.24, data.get("col2", Color("64e8ff")), 38.0)
			elif is_bonk:
				_sfx(ctx, "honk" if wpn == "guitar" else "hammer", -5.5, 1.28)
	if quirk == "electric_body" or is_arcane:
		hitbox_elec = (quirk == "electric_body" or arch == "trickster")
	charge_t = 0.0
	_swing_sfx(ctx, true)
	_voice(ctx, "special", -3.0)


func _start_aerial(mx: float, my: float, ctx: Dictionary) -> void:
	if _try_use_held_weapon(mx, my, ctx):
		return
	var wpn := str(data.get("weapon", "none"))
	var is_blade := (arch == "swordie" or wpn in ["sword", "saber"])
	var reach := 45.0 if is_blade else (38.0 if wpn in ["hammer", "club", "wand"] else 34.0)
	if my > 0.52:
		if arch == "spacie":
			# Iconic Melee Spacie Spinning Multi-Hit Drill Spike!!
			_begin_move("air_dair", "down", 0.38, 0.05, 0.26, 4.2, 155.0, 0.92, -84.0, Vector2(2.0 * facing, 30.0), 34.0, true, true, false)
			hitbox_multihit = true
		elif arch in ["puff", "creature"]:
			# Tumbling Multi-Hit Drill D-Air!
			_begin_move("air_dair", "down", 0.36, 0.06, 0.24, 3.8, 145.0, 0.82, -76.0, Vector2(2.0 * facing, 28.0), 36.0, true, false, false)
			hitbox_multihit = true
		else:
			_begin_move("air_dair", "down", 0.36, 0.07, 0.20, 13.5, 198.0, 1.16, -82.0, Vector2(4.0 * facing, 32.0), reach, true, true, false)
	elif my < -0.52:
		var u_reach := reach * (1.12 if is_blade or arch == "mage" else 1.0)
		_begin_move("air_uair", "up", 0.30, 0.05, 0.17, 11.0, 204.0, 1.06, 86.0, Vector2(4.0 * facing, -34.0), u_reach, false, is_blade, false)
	elif absf(mx) > 0.38 and signf(mx) != facing:
		var is_wop := arch in ["puff", "creature"]
		var b_kb := 1.26 if is_wop else 1.14
		_begin_move("air_bair", "back", 0.32, 0.06, 0.18, 13.0 if is_wop else 12.5, 228.0, b_kb, 34.0, Vector2((-38.0 if is_wop else -34.0) * facing, 0.0), reach * (1.14 if is_wop else 1.0), false, true, false)
	elif absf(mx) > 0.38:
		if arch == "speedster":
			# THE ELECTRIC KNEE!! Devastating early sweetspot!
			_begin_move("air_fair", "fwd", 0.34, 0.06, 0.19, 17.5, 255.0, 1.42, 34.0, Vector2(34.0 * facing, 2.0), 34.0, false, true, false)
			hitbox_elec = true
		elif arch in ["plumber", "heavy"] or wpn in ["hammer", "club"]:
			# Iconic Mario/DK Meteor Spike Forward-Air DUNK!!
			_begin_move("air_fair", "fwd", 0.36, 0.08, 0.20, 14.2, 210.0, 1.22, -76.0, Vector2(36.0 * facing, 6.0), reach, true, true, false)
		else:
			var sweet := is_blade or arch in ["brawler", "mage"]
			_begin_move("air_fair", "fwd", 0.32, 0.06, 0.18, 13.8 if sweet else 10.8, 225.0 if sweet else 190.0, 1.18 if sweet else 0.98, 38.0, Vector2(35.0 * facing, 2.0), reach, false, sweet, false)
	else:
		if arch in ["trickster", "mage"]:
			# Sparkling Electric Multi-Hit N-Air!
			_begin_move("air_nair", "fwd", 0.30, 0.04, 0.22, 3.6, 135.0, 0.72, 52.0, Vector2.ZERO, reach * 1.16, false, false, false)
			hitbox_multihit = true
			hitbox_elec = true
		elif arch in ["spacie", "speedster"]:
			# Iconic Long-Lasting Melee Sex-Kick N-Air!
			_begin_move("air_nair", "fwd", 0.29, 0.03, 0.25, 9.5, 175.0, 0.92, 42.0, Vector2(4.0 * facing, 2.0), reach * 1.12, false, false, false)
		else:
			_begin_move("air_nair", "fwd", 0.28, 0.04, 0.22, 9.2, 165.0, 0.88, 46.0, Vector2(0.0, 2.0), reach * 1.12, false, false, false)
	if quirk == "electric_body":
		hitbox_elec = true
	_swing_sfx(ctx, false)
	_voice(ctx, "attack", -5.8)


func _try_catch_item(ctx: Dictionary) -> bool:
	if held_item != "":
		return false
	# First check flying thrown item projectiles to catch mid-air!
	if ctx.has("projs"):
		for p in ctx["projs"]:
			var pk: String = str(p.get("kind", ""))
			if pk not in ["thrown_bat", "thrown_sword", "thrown_ray", "thrown_flower", "thrown_bomb", "thrown_crate", "thrown_mini"]:
				continue
			if float(p.get("life", 0.0)) <= 0.0:
				continue
			if (p["pos"] as Vector2).distance_to(pos) <= 66.0:
				p["life"] = 0.0
				match pk:
					"thrown_bat": held_item = "bat"
					"thrown_sword": held_item = "beam_sword"
					"thrown_ray": held_item = "ray_gun"; ray_ammo = maxi(2, int(p.get("ammo", 4)))
					"thrown_flower": held_item = "fire_flower"; fire_fuel = 1.6
					"thrown_bomb": held_item = "bomb"
					"thrown_crate": held_item = "crate"
					"thrown_mini": held_item = "mushroom_mini"
				_sfx(ctx, "item_get", -2.5, 1.25)
				_vfx(ctx, "ring", pos, 0.28, Color("ffe855"), 36.0)
				_vfx(ctx, "text", pos + Vector2(-42.0, -38.0), 0.65, Color("ffe855"), 17.0, Vector2.UP, "CATCH!")
				return true
	# Also allow Grab to pick up nearby Crates, Bumpers, Bob-Slops, or Poison Mushrooms on the ground!
	if ctx.has("items"):
		for it in ctx["items"]:
			var ik: String = str(it.get("kind", ""))
			if ik not in ["crate", "bumper", "bomb", "mushroom_mini", "ray_gun", "fire_flower", "bat", "beam_sword"]:
				continue
			if float(it.get("life", 0.0)) <= 0.0 or bool(it.get("deployed", false)):
				continue
			if (it["pos"] as Vector2).distance_to(pos) <= 58.0:
				it["life"] = 0.0
				held_item = ik
				if ik == "ray_gun":
					ray_ammo = 8
				elif ik == "fire_flower":
					fire_fuel = 2.8
				_sfx(ctx, "item_get", -3.5, 1.1)
				_vfx(ctx, "ring", pos, 0.22, Color("ffe866"), 28.0)
				return true
	return false


func _throw_held_item(mx: float, my: float, ctx: Dictionary) -> void:
	var item_k := held_item
	held_item = ""
	var tdir := Vector2(mx, my)
	if tdir.length() < 0.25:
		tdir = Vector2(facing, -0.15)
	tdir = tdir.normalized()
	if item_k == "bumper" and ctx.has("items"):
		# Deploy a floating spinning Smash Bumper right in front of you!
		(ctx["items"] as Array).append({
			"kind": "bumper", "pos": pos + tdir * 52.0, "vel": tdir * 380.0,
			"life": 9.5, "seed": randf() * TAU, "deployed": true, "deploy_t": 0.22, "owner": slot,
		})
		_sfx(ctx, "bumper", -3.0, 1.15)
		_vfx(ctx, "ring", pos + tdir * 40.0, 0.25, Color("ff58a8"), 30.0)
		return
	var pk := "thrown_bat"
	var dmg_t := 16.0
	var kb_t := 1.25
	var spd_t := 760.0
	var col_t := Color("ffe066")
	match item_k:
		"bat":
			pk = "thrown_bat"; dmg_t = 22.0; kb_t = 1.48; col_t = Color("ffe066")
		"beam_sword":
			pk = "thrown_sword"; dmg_t = 16.0; kb_t = 1.18; col_t = Color("7ceeff")
		"ray_gun":
			pk = "thrown_ray"; dmg_t = 13.0; kb_t = 1.04; col_t = Color("64ff88")
		"fire_flower":
			pk = "thrown_flower"; dmg_t = 14.0; kb_t = 1.08; col_t = Color("ff7a28")
		"bomb":
			pk = "thrown_bomb"; dmg_t = 24.0; kb_t = 1.48; spd_t = 580.0; col_t = Color("ff5824")
		"crate":
			pk = "thrown_crate"; dmg_t = 20.0; kb_t = 1.38; spd_t = 540.0; col_t = Color("c8843e")
		"mushroom_mini":
			pk = "thrown_mini"; dmg_t = 6.0; kb_t = 0.65; spd_t = 640.0; col_t = Color("b24aff")
	_spawn_proj(ctx, pk, pos + tdir * 28.0, tdir * spd_t, dmg_t, 240.0, kb_t, 42.0, 22.0, 1.35, col_t)
	_sfx(ctx, "dodge", -4.0, 0.88)
	_vfx(ctx, "smoke", pos + tdir * 18.0, 0.18, Color.WHITE, 12.0)


func _start_grab(ctx: Dictionary) -> void:
	if held_item != "":
		_throw_held_item(facing, -0.12, ctx)
		return
	if _try_catch_item(ctx):
		return
	var is_dash_grab := (state == "run" and absf(vel.x) > run_spd * 0.68)
	state = "grab"
	grab_t = 0.28 if is_dash_grab else 0.24
	if is_dash_grab:
		vel.x = facing * run_spd * 1.08
	grab_victim = null
	_sfx(ctx, "dodge", -10.0, 1.4)
	var reach := (74.0 if (quirk == "long_grab" or str(data.get("name", "")).begins_with("Marf")) else 48.0) + (12.0 if is_dash_grab else 0.0)
	var gpos := pos + Vector2(facing * (reach * 0.55), 0.0)
	var team_mode: bool = bool(ctx.get("team_mode", false))
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "ledge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if other.pos.distance_to(gpos) < reach:
			grab_victim = other
			grab_t = clampf(0.58 + other.percent * 0.008, 0.58, 1.55)
			pummel_cd = 0.14
			other.state = "held"
			other.grab_holder = self
			other.hitbox_active = false
			_sfx(ctx, "grab", -5.0, 1.0)
			_vfx(ctx, "ring", other.pos, 0.2, Color("ffe866"), 22.0)
			break


func _execute_throw(mx: float, my: float, ctx: Dictionary) -> void:
	var v: RefCounted = grab_victim
	grab_victim = null
	state = "idle" if on_ground else "air"
	if v == null or v.state != "held":
		return
	var ang := 40.0
	var dir_x := facing
	var bkb := 230.0
	var kbg := 0.96
	if my < -0.45:
		ang = 88.0
		bkb = 235.0
		kbg = 1.02
	elif my > 0.45:
		# Down-Throw: true low-knockback combo starter!
		ang = 78.0
		bkb = 175.0
		kbg = 0.55
	elif mx * facing < -0.45:
		# Back-Throw: lethal edge kill-throw!
		dir_x = -facing
		facing = dir_x
		ang = 36.0
		bkb = 260.0
		kbg = 1.28
	v.grab_holder = null
	_sfx(ctx, "throw", -4.5, randf_range(0.92, 1.08))
	_voice(ctx, "attack", -4.5)
	v.apply_hit(self, 9.0 * dmg_mul, bkb, kbg, ang, dir_x, false, false, ctx)


func _start_special(mx: float, my: float, ctx: Dictionary) -> void:
	if absf(mx) > 0.25:
		facing = 1.0 if mx > 0.0 else -1.0

	# ALL 10 UNIQUE FINAL SMASHES + DRAMATIC NINTENDO CUT-IN SPLASH!!
	if final_ready:
		_exec_final_smash(ctx)
		return

	if my < -0.52:
		_exec_special_move(kit_u, "up", mx, my, ctx)
	elif my > 0.52:
		_exec_special_move(kit_d, "down", mx, my, ctx)
	elif absf(mx) > 0.45:
		_exec_special_move(kit_s, "side", mx, my, ctx)
	else:
		_exec_special_move(kit_n, "neu", mx, my, ctx)
	if quirk == "rapid_reload":
		special_cd *= 0.60


func _exec_final_smash(ctx: Dictionary) -> void:
	final_ready = false
	invuln = maxf(invuln, 1.15)
	vel = Vector2.ZERO
	var pcol := ART.slot_color(slot, bool(ctx.get("team_mode", false)), team)
	var fname: String = str(data.get("final_name", "SUPER SLOP SMASH!"))
	ctx["final_cutin"] = {
		"fighter": data, "alt": alt_idx, "slot": slot, "col": pcol,
		"title": fname, "t": 0.46, "dur": 0.46,
	}
	_sfx(ctx, "final_cutin", -0.5, 1.0)
	_sfx(ctx, "final_smash", -1.5, 1.0)
	_voice(ctx, "special", -0.8)
	_crowd(ctx, "cheer")
	_vfx(ctx, "killspark", pos, 0.55, Color("ffe855"), 100.0)
	_vfx(ctx, "text", pos + Vector2(-84.0, -56.0), 1.25, Color("ffe855"), 21.0, Vector2.UP, fname)
	ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 22.0)
	ctx["kill_flash"] = 0.24
	match kit_f:
		"omnislash":
			omni_t = 0.48
			omni_hits = 0
			omni_victim = null
			state = "attack"
			move_name = "final_smash"
		"giga":
			giga_t = 5.2
			size_mul = 2.05
			_sfx(ctx, "grow", -1.0, 0.72)
			_vfx(ctx, "ring", pos, 0.55, Color("ff7a28"), 120.0)
			_begin_move("final_smash", "fwd", 0.34, 0.02, 0.26, 22.0, 310.0, 1.55, 58.0, Vector2.ZERO, 92.0, false, true, false)
		"singularity":
			var vpos := Vector2(clampf(pos.x + facing * 130.0, -240.0, 240.0), -25.0)
			_spawn_proj(ctx, "black_hole", vpos, Vector2.ZERO, 34.0, 360.0, 1.85, 68.0, 68.0, 1.75, Color("a852ff"))
			_begin_move("final_smash", "fwd", 0.55, 0.99, 0.99, 0.0, 0.0, 0.0, 68.0, Vector2.ZERO, 0.0, false, true, false)
		"helix":
			for s_dir in [-1.0, 1.0]:
				_spawn_proj(ctx, "helix_wave", pos + Vector2(facing * 24.0, float(s_dir) * 28.0), Vector2(facing * 480.0, float(s_dir) * 260.0), 34.0, 355.0, 1.82, 42.0, 36.0, 1.45, Color("ff5824") if s_dir > 0.0 else Color("ffe855"))
			_begin_move("final_smash", "fwd", 0.58, 0.99, 0.99, 0.0, 0.0, 0.0, 42.0, Vector2.ZERO, 0.0, false, true, false)
		"meteor":
			var st_f: Dictionary = ctx["stage"]
			var mr_f: Rect2 = st_f["solids"][0]
			for mi in 8:
				var mx_m := lerpf(mr_f.position.x + 20.0, mr_f.end.x - 20.0, float(mi) / 7.0) + randf_range(-32.0, 32.0)
				_spawn_proj(ctx, "chaos_meteor", Vector2(mx_m, -420.0 - float(mi) * 95.0), Vector2(randf_range(-65.0, 65.0), 690.0), 26.0, 320.0, 1.65, 64.0, 30.0, 2.2, Color("ffe855"))
			_begin_move("final_smash", "up", 0.55, 0.99, 0.99, 0.0, 0.0, 0.0, 64.0, Vector2.ZERO, 0.0, false, true, false)
		"one_punch_ko":
			# SERIOUS ONE-PUNCH OBLITERATION!! Mega golden shockwave + hyper fist beam!
			_spawn_proj(ctx, "final_beam", pos + Vector2(facing * 28.0, -4.0), Vector2(facing * 14.0, 0.0), 42.0, 420.0, 2.15, 34.0, 56.0, 0.62, Color("ff5c24"))
			_vfx(ctx, "ring", pos + Vector2(facing * 50.0, 0.0), 0.48, Color("ffe855"), 155.0)
			_begin_move("final_smash", "fwd", 0.54, 0.02, 0.24, 38.0, 410.0, 2.10, 36.0, Vector2(56.0 * facing, 0.0), 120.0, false, true, true)
		"bullet_hell":
			# 16-SHOT SPIRALING BULLET-HELL DANMAKU BARRAGE!!
			var bh_col: Color = data.get("col2", Color("64e8ff"))
			for bi in 16:
				var ba := (float(bi) / 16.0) * TAU + (0.0 if facing > 0.0 else PI)
				var bdir := Vector2(cos(ba), sin(ba))
				var bspd := 640.0 if (bi % 2 == 0) else 470.0
				_spawn_proj(ctx, "knife_fan", pos + bdir * 30.0, bdir * bspd, 14.0, 240.0, 1.25, 42.0, 15.0, 1.45, bh_col if bi % 2 == 0 else Color("ffe855"))
			_sfx(ctx, "laser", -1.5, 1.28)
			_begin_move("final_smash", "fwd", 0.52, 0.99, 0.99, 0.0, 0.0, 0.0, 42.0, Vector2.ZERO, 0.0, false, true, false)
		"moon_drop":
			# COLOSSAL SKY DROP!! Giant descending Moon / Piano / Anvil slams center stage!
			var st_m: Dictionary = ctx["stage"]
			var mr_m: Rect2 = st_m["solids"][0]
			var drop_x := clampf(pos.x + facing * 80.0, mr_m.position.x + 80.0, mr_m.end.x - 80.0)
			_spawn_proj(ctx, "moon_drop", Vector2(drop_x, -440.0), Vector2(0.0, 240.0), 42.0, 400.0, 2.05, 62.0, 76.0, 2.8, data.get("col1", Color("d8d8e6")))
			_sfx(ctx, "boss_roar", -1.5, 0.72)
			_begin_move("final_smash", "up", 0.50, 0.99, 0.99, 0.0, 0.0, 0.0, 62.0, Vector2.ZERO, 0.0, false, true, false)
		"time_freeze":
			# CHRONO TIME FREEZE!! Freezes all rivals in slow-mo while caster enters Overdrive!
			var team_mode: bool = bool(ctx.get("team_mode", false))
			turbo_aura_t = 4.8
			_sfx(ctx, "freeze", -1.0, 0.85)
			_vfx(ctx, "ring", pos, 0.65, Color("64f2ff"), 260.0)
			for other in ctx["fighters"]:
				if other == self or other.state == "ko":
					continue
				if team_mode and other.team == team:
					continue
				other.freeze_t = 2.15
				other.vel *= 0.15
				_vfx(ctx, "ring", other.pos, 0.50, Color("7ceeff"), 56.0)
				_vfx(ctx, "text", other.pos + Vector2(-58.0, -44.0), 1.0, Color("7ceeff"), 17.0, Vector2.UP, "TIME FROZEN!!")
			_begin_move("final_smash", "fwd", 0.30, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, true, false)
		_:
			# HYPER PLASMA GRAND-BEAM ("beam")!
			_spawn_proj(ctx, "final_beam", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 12.0, 0.0), 38.0, 380.0, 1.95, 32.0, 48.0, 0.72, pcol)
			_begin_move("final_smash", "fwd", 0.68, 0.99, 0.99, 0.0, 0.0, 0.0, 32.0, Vector2.ZERO, 0.0, false, true, false)


## UNIFIED 64-MOVE SPECIAL ENGINE — Any move ID works seamlessly on N-B, S-B, U-B, or D-B!
func _exec_special_move(mid: String, slot_tag: String, mx: float, my: float, ctx: Dictionary) -> void:
	active_spc_id = mid
	_voice(ctx, "special", -3.4)
	var col: Color = data.get("col2", Color("5ce8ff"))
	var c1_col: Color = data.get("col1", Color("ff8844"))
	var side_v := clampf(mx, -1.0, 1.0) * 340.0
	var is_up := (slot_tag == "up")
	var m_tag := "up_b" if is_up else ("side_b" if slot_tag == "side" else ("down_b" if slot_tag == "down" else "neu_b"))
	if is_up:
		on_ground = false
		on_soft_plat = false

	match mid:
		# ==================== 18 NEUTRAL-POOL SPECIALS ====================
		"fireball":
			_spawn_proj(ctx, "fireball", pos + Vector2(facing * 24.0, -4.0), Vector2(facing * 420.0, 140.0), 7.5, 145.0, 0.72, 48.0, 13.0, 1.55, Color("ff6c24"))
			_sfx(ctx, "fire_stream", -4.5, 1.25)
			_begin_move(m_tag, "fwd", 0.26, 0.99, 0.99, 0.0, 0.0, 0.0, 48.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.24
		"laser":
			_spawn_proj(ctx, "laser", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 920.0, 0.0), 3.8, 35.0, 0.15, 45.0, 10.0, 0.65, Color("ff4448"))
			_sfx(ctx, "laser", -6.0, 1.25)
			_begin_move(m_tag, "fwd", 0.18, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.20
		"charge_orb":
			if stored_charge < 0.95:
				stored_charge = minf(1.0, stored_charge + 0.52)
				_sfx(ctx, "charge", -5.0, 0.85 + stored_charge * 0.4)
				_vfx(ctx, "ring", pos + Vector2(facing * 20.0, 0.0), 0.22, Color("5ce8ff"), 22.0)
				_begin_move(m_tag, "fwd", 0.22, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			else:
				stored_charge = 0.0
				_spawn_proj(ctx, "orb", pos + Vector2(facing * 32.0, -2.0), Vector2(facing * 760.0, 0.0), 21.0, 270.0, 1.42, 38.0, 26.0, 1.25, Color("5ce8ff"))
				_sfx(ctx, "hit_heavy", -3.0, 1.2)
				_vfx(ctx, "hit", pos + Vector2(facing * 26.0, 0.0), 0.24, Color("5ce8ff"), 32.0)
				_begin_move(m_tag, "fwd", 0.36, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.24
		"blade_wave":
			_spawn_proj(ctx, "wave", pos + Vector2(facing * 30.0, 0.0), Vector2(facing * 620.0, 0.0), 9.5, 180.0, 0.85, 45.0, 22.0, 0.65, col.lightened(0.2))
			_sfx(ctx, "dodge", -5.0, 1.15)
			_begin_move(m_tag, "fwd", 0.30, 0.05, 0.16, 10.0, 195.0, 0.95, 44.0, Vector2(30.0 * facing, 0.0), 38.0, false, false, false)
			special_cd = 0.26
		"magma_orb":
			_spawn_proj(ctx, "orb", pos + Vector2(facing * 28.0, -2.0), Vector2(facing * 680.0, 0.0), 13.5, 225.0, 1.12, 40.0, 18.0, 1.1, Color("ff7828"))
			_sfx(ctx, "laser", -4.0, 0.72)
			_begin_move(m_tag, "fwd", 0.36, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.28
		"hadou":
			_spawn_proj(ctx, "hadou", pos + Vector2(facing * 28.0, -2.0), Vector2(facing * 590.0, 0.0), 10.5, 180.0, 0.90, 42.0, 18.0, 1.05, Color("4cf2ff"))
			_sfx(ctx, "laser", -4.0, 0.92)
			_begin_move(m_tag, "fwd", 0.26, 0.99, 0.99, 0.0, 0.0, 0.0, 42.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.24
		"tjolt":
			_spawn_proj(ctx, "tjolt", pos + Vector2(facing * 22.0, 2.0), Vector2(facing * 360.0, 180.0), 8.0, 150.0, 0.76, 54.0, 14.0, 1.65, Color("ffe855"))
			_sfx(ctx, "shine", -4.5, 1.38)
			_begin_move(m_tag, "fwd", 0.26, 0.99, 0.99, 0.0, 0.0, 0.0, 54.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.25
		"homing_nova":
			_spawn_proj(ctx, "missile", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 390.0, -40.0), 12.5, 205.0, 1.06, 52.0, 17.0, 1.65, Color("c47aff"))
			_sfx(ctx, "warp_pad", -4.5, 1.18)
			_begin_move(m_tag, "fwd", 0.30, 0.99, 0.99, 0.0, 0.0, 0.0, 52.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.28
		"star_vacuum":
			_spawn_proj(ctx, "star_shot", pos + Vector2(facing * 26.0, -2.0), Vector2(facing * 640.0, 0.0), 11.0, 200.0, 1.02, 44.0, 17.0, 0.95, Color("ffe855"))
			_begin_move(m_tag, "fwd", 0.28, 0.04, 0.16, 6.0, 130.0, 0.45, 70.0, Vector2(36.0 * facing, 0.0), 38.0, false, false, false)
			hitbox_pull = true
			_sfx(ctx, "item_get", -4.0, 1.28)
			special_cd = 0.26
		"falcon_punch":
			armored = true
			vel.x *= 0.25
			var fp_mul := 1.42 if quirk == "one_punch" else 1.0
			var fp_kb := 1.22 if quirk == "one_punch" else 1.0
			_begin_move("falcon_punch", "fwd", 0.64, 0.30, 0.42, 27.5 * fp_mul, 360.0, 1.88 * fp_kb, 36.0, Vector2(40.0 * facing, -2.0), 48.0, false, true, true)
			_sfx(ctx, "charge", -2.0, 0.78)
			_vfx(ctx, "ring", pos, 0.32, Color("ff6c24"), 46.0)
			_vfx(ctx, "text", pos + Vector2(-58.0, -42.0), 0.72, Color("ff8a28"), 17.0, Vector2.UP, "SERIOUS PUNCH!!" if quirk == "one_punch" else "SLOP PUNCH!!")
			special_cd = 0.36
		"snack_arc":
			_spawn_proj(ctx, "arc", pos + Vector2(facing * 22.0, -10.0), Vector2(facing * 420.0, -340.0), 10.5, 190.0, 0.95, 50.0, 15.0, 1.35, col)
			_sfx(ctx, "jump", -6.0, 1.35)
			_begin_move(m_tag, "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.25
		"mystery_toss":
			var roll := randi() % 3
			if roll == 0:
				_spawn_proj(ctx, "bomb", pos + Vector2(facing * 20.0, -6.0), Vector2(facing * 320.0, -280.0), 15.0, 240.0, 1.24, 52.0, 17.0, 1.4, Color("ff8c2e"))
			elif roll == 1:
				_spawn_proj(ctx, "arc", pos + Vector2(facing * 22.0, -10.0), Vector2(facing * 450.0, -340.0), 12.0, 210.0, 1.06, 48.0, 16.0, 1.35, col)
			else:
				_spawn_proj(ctx, "laser", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 860.0, 0.0), 9.0, 150.0, 0.85, 42.0, 13.0, 0.8, Color("ffd43b"))
			_sfx(ctx, "jump", -5.0, 1.25)
			_begin_move(m_tag, "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.25
		"boomerang":
			var bp := _spawn_proj(ctx, "boomerang", pos + Vector2(facing * 28.0, -4.0), Vector2(facing * 640.0, -24.0), 10.0, 185.0, 0.90, 48.0, 18.0, 1.35, Color("ffe45c"))
			bp["b_accel"] = -facing * 980.0
			bp["hit_cds"] = {}
			_sfx(ctx, "dodge", -4.5, 1.32)
			_begin_move(m_tag, "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.30
		"burst_shot":
			for bsi in 3:
				var bv := Vector2(facing * (840.0 - float(bsi) * 75.0), float(bsi - 1) * 85.0)
				_spawn_proj(ctx, "laser", pos + Vector2(facing * (24.0 + float(bsi) * 8.0), -4.0), bv, 4.4, 85.0, 0.42, 40.0, 10.0, 0.72, Color("ffe45c") if bsi == 1 else col)
			_sfx(ctx, "laser", -4.0, 1.15)
			_begin_move(m_tag, "fwd", 0.26, 0.99, 0.99, 0.0, 0.0, 0.0, 40.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.28
		"sonic_honk":
			reflect_t = 0.26
			var swp := _spawn_proj(ctx, "sonic_wave", pos, Vector2.ZERO, 10.5, 205.0, 0.96, 62.0, 26.0, 0.34, Color("72f2ff"))
			swp["hit_cds"] = {}
			_sfx(ctx, "honk", -2.5, randf_range(0.92, 1.18))
			_vfx(ctx, "ring", pos, 0.32, Color("ffe866"), 68.0)
			_vfx(ctx, "text", pos + Vector2(-46.0, -40.0), 0.55, Color("ffe866"), 15.0, Vector2.UP, "HONK!!")
			_begin_move(m_tag, "fwd", 0.30, 0.03, 0.16, 9.0, 190.0, 0.85, 62.0, Vector2.ZERO, 52.0, false, false, false)
			special_cd = 0.34
		"frost_beam":
			_spawn_proj(ctx, "frost_beam", pos + Vector2(facing * 28.0, -4.0), Vector2(facing * 790.0, 0.0), 9.0, 145.0, 0.72, 46.0, 14.0, 0.82, Color("7ceeff"))
			_sfx(ctx, "freeze", -4.0, 1.15)
			_vfx(ctx, "ring", pos + Vector2(facing * 24.0, -4.0), 0.20, Color("7ceeff"), 24.0)
			_begin_move(m_tag, "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 46.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.32
		"mega_boulder":
			var rbp := _spawn_proj(ctx, "boulder", pos + Vector2(facing * 32.0, -10.0), Vector2(facing * 340.0, -140.0), 15.5, 250.0, 1.22, 52.0, 24.0, 2.2, c1_col.lightened(0.12))
			rbp["hit_cds"] = {}
			_sfx(ctx, "hit_heavy", -4.0, 0.78)
			_begin_move(m_tag, "fwd", 0.38, 0.99, 0.99, 0.0, 0.0, 0.0, 52.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.55
		"snack_heal":
			percent = maxf(0.0, percent - 8.0)
			hp = minf(max_hp, hp + 8.0)
			_sfx(ctx, "eat_bite", -3.0, randf_range(0.94, 1.08))
			_sfx(ctx, "heal", -5.5, 1.12)
			_vfx(ctx, "ring", pos, 0.30, Color("7eff68"), 36.0)
			_vfx(ctx, "text", pos + Vector2(-46.0, -38.0), 0.65, Color("7eff68"), 15.0, Vector2.UP, "-8% SNACK!")
			_begin_move(m_tag, "fwd", 0.36, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 1.25

		# ==================== 18 SIDE-POOL SPECIALS ====================
		"illusion_dash":
			vel = Vector2(facing * 820.0, 0.0)
			_begin_move("side_b", "fwd", 0.28, 0.05, 0.20, 9.5, 195.0, 0.94, -75.0 if not on_ground else 54.0, Vector2(26.0 * facing, 0.0), 34.0, not on_ground, true, false)
			hitbox_elec = true
			_sfx(ctx, "laser", -4.0, 1.38)
			_vfx(ctx, "ring", pos, 0.24, Color("72f2ff"), 32.0)
			special_cd = 0.34
		"dancing_blade":
			dance_step = 1
			vel = Vector2(facing * 260.0, -55.0 if not on_ground else 0.0)
			_begin_move("side_b_1", "fwd", 0.30, 0.04, 0.16, 6.5, 145.0, 0.65, 58.0, Vector2(36.0 * facing, -2.0), 42.0, false, false, false)
			_sfx(ctx, "dodge", -5.0, 1.18)
			special_cd = 0.32
		"raptor_boost":
			vel = Vector2(facing * 690.0, -40.0 if not on_ground else 0.0)
			_begin_move("side_b", "fwd", 0.34, 0.06, 0.22, 11.5, 225.0, 0.88, -82.0 if not on_ground else 84.0, Vector2(28.0 * facing, 0.0), 38.0, not on_ground, true, false)
			_sfx(ctx, "dodge", -4.0, 0.92)
			_vfx(ctx, "smoke", pos, 0.24, Color("ff9238"), 15.0)
			special_cd = 0.34
		"suplex":
			vel = Vector2(facing * 540.0, -90.0)
			armored = true
			_begin_move("side_b", "fwd", 0.38, 0.06, 0.24, 18.0, 250.0, 1.24, 52.0, Vector2(28.0 * facing, 0.0), 40.0, false, true, false)
			hitbox_suplex = true
			_sfx(ctx, "grab", -4.0, 0.78)
			special_cd = 0.36
		"shield_pound":
			vel = Vector2(facing * 430.0, -110.0 if not on_ground else 0.0)
			_begin_move("side_b", "fwd", 0.34, 0.05, 0.24, 11.0, 195.0, 0.92, 52.0, Vector2(26.0 * facing, 0.0), 38.0, false, true, false)
			hitbox_shield_mul *= 2.6
			_sfx(ctx, "dodge", -5.0, 1.25)
			special_cd = 0.34
		"cape_flip":
			reflect_t = 0.28
			vel.x *= 0.4
			_begin_move("side_b", "fwd", 0.30, 0.05, 0.20, 7.5, 130.0, 0.45, 55.0, Vector2(30.0 * facing, 0.0), 42.0, false, false, false)
			hitbox_cape = true
			_sfx(ctx, "dodge", -5.0, 1.32)
			_vfx(ctx, "ring", pos + Vector2(facing * 24.0, 0.0), 0.24, Color("ffe055"), 32.0)
			special_cd = 0.32
		"homing_missile":
			_spawn_proj(ctx, "missile", pos + Vector2(facing * 28.0, -2.0), Vector2(facing * 460.0, 0.0), 11.5, 200.0, 1.02, 46.0, 14.0, 1.65, Color("ff7a2e"))
			_begin_move("side_b", "fwd", 0.32, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			_sfx(ctx, "laser", -4.0, 0.76)
			special_cd = 0.34
		"arc_flame":
			_spawn_proj(ctx, "arc_fire", pos + Vector2(facing * 24.0, -6.0), Vector2(facing * 440.0, 260.0), 6.0, 120.0, 0.45, 76.0, 14.0, 0.85, Color("ff6224"))
			_begin_move("side_b", "fwd", 0.34, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			_sfx(ctx, "laser", -5.0, 0.88)
			special_cd = 0.36
		"tornado_kick":
			vel = Vector2(facing * 560.0, -60.0 if not on_ground else 0.0)
			_begin_move("side_b", "fwd", 0.32, 0.04, 0.24, 12.0, 205.0, 1.02, 60.0, Vector2(20.0 * facing, 0.0), 42.0, false, true, false)
			_sfx(ctx, "dodge", -4.5, 1.15)
			_vfx(ctx, "ring", pos, 0.26, Color("ff9238"), 34.0)
			special_cd = 0.32
		"volt_zip":
			vel = Vector2(facing * 680.0, -145.0 if not on_ground else -40.0)
			_begin_move("side_b", "fwd", 0.30, 0.05, 0.22, 11.0, 205.0, 1.04, 48.0, Vector2(24.0 * facing, 0.0), 36.0, false, true, false)
			hitbox_elec = true
			_sfx(ctx, "shine", -4.5, 1.25)
			special_cd = 0.34
		"tongue_pull":
			vel.x = facing * 240.0
			_begin_move("side_b", "fwd", 0.32, 0.06, 0.20, 8.5, 165.0, 0.45, 74.0, Vector2(48.0 * facing, 0.0), 36.0, false, false, false)
			hitbox_pull = true
			_sfx(ctx, "grab", -5.0, 1.22)
			special_cd = 0.32
		"judge_hammer":
			judge_num = (randi() % 9) + 1
			judge_t = 0.95
			var j_dmg := 1.0
			var j_bkb := 90.0
			var j_kbg := 0.35
			var j_hr := false
			var j_elec := false
			match judge_num:
				1:
					percent = minf(999.0, percent + 8.0)
				2, 3, 4, 5:
					j_dmg = 4.0 + float(judge_num) * 2.2
					j_bkb = 165.0 + float(judge_num) * 14.0
					j_kbg = 0.72 + float(judge_num) * 0.08
				6:
					j_dmg = 14.0; j_bkb = 235.0; j_kbg = 1.12; j_elec = true
				7:
					j_dmg = 12.0; j_bkb = 210.0; j_kbg = 0.98
					if ctx.has("items"):
						(ctx["items"] as Array).append({"kind": "tomato", "pos": pos + Vector2(facing * 32.0, -34.0), "vel": Vector2(facing * 90.0, -200.0), "life": 12.0, "seed": randf() * TAU})
				8:
					j_dmg = 15.0; j_bkb = 240.0; j_kbg = 1.22; j_elec = true
				9:
					j_dmg = 32.0; j_bkb = 420.0; j_kbg = 2.15; j_hr = true; j_elec = true
			_begin_move("side_b", "fwd", 0.38, 0.07, 0.20, j_dmg, j_bkb, j_kbg, 40.0, Vector2(34.0 * facing, -2.0), 40.0, false, judge_num >= 6, j_hr)
			hitbox_elec = j_elec
			_sfx(ctx, "hammer" if judge_num >= 7 else "dodge", -3.0, 0.8 + float(judge_num) * 0.06)
			_vfx(ctx, "text", pos + Vector2(-38.0, -54.0), 0.85, Color("ff3248") if judge_num == 9 else Color("ffe855"), 20.0, Vector2.UP, "JUDGE #%d!" % judge_num)
			special_cd = 0.36
		"spin_wheel":
			vel = Vector2(facing * 640.0, -70.0 if not on_ground else 0.0)
			_begin_move("side_b", "fwd", 0.36, 0.03, 0.28, 4.6, 155.0, 0.74, 52.0, Vector2(10.0 * facing, 0.0), 40.0, false, true, false)
			hitbox_multihit = true
			_sfx(ctx, "dodge", -4.0, 1.38)
			_vfx(ctx, "ring", pos, 0.28, col, 38.0)
			special_cd = 0.32
		"blink_slash":
			_vfx(ctx, "smoke", pos, 0.22, Color("a852ff"), 24.0)
			pos.x += facing * 135.0
			vel = Vector2(facing * 120.0, -35.0 if not on_ground else 0.0)
			_begin_move("side_b", "fwd", 0.32, 0.02, 0.16, 14.0, 235.0, 1.18, 38.0, Vector2(26.0 * facing, 0.0), 44.0, false, true, false)
			_sfx(ctx, "tipper", -3.5, 1.25)
			_vfx(ctx, "ring", pos, 0.26, Color("c87aff"), 38.0)
			special_cd = 0.38
		"minecart_ram":
			armored = true
			vel = Vector2(facing * 620.0, -45.0 if not on_ground else 0.0)
			_begin_move("side_b", "fwd", 0.38, 0.04, 0.28, 15.5, 245.0, 1.18, 44.0, Vector2(24.0 * facing, 2.0), 44.0, false, true, false)
			_sfx(ctx, "hit_med", -4.0, 0.78)
			_vfx(ctx, "smoke", pos + Vector2(-facing * 18.0, 12.0), 0.28, Color("ffe866"), 18.0)
			special_cd = 0.38
		"knife_flurry":
			for ki in 4:
				var ka := (float(ki) - 1.5) * 0.17
				var kdir := Vector2(facing, 0.0).rotated(ka)
				_spawn_proj(ctx, "knife_fan", pos + Vector2(facing * 24.0, -2.0), kdir * 720.0, 4.8, 110.0, 0.56, 44.0, 11.0, 0.72, col.lightened(0.25))
			_sfx(ctx, "dodge", -4.5, 1.48)
			_begin_move(m_tag, "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 44.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.34
		"giant_slap":
			vel.x = facing * 260.0
			_begin_move("side_b", "fwd", 0.38, 0.08, 0.22, 17.5, 265.0, 1.32, 34.0, Vector2(44.0 * facing, -2.0), 56.0, false, true, false)
			_sfx(ctx, "hit_heavy", -4.5, 0.85)
			_vfx(ctx, "ring", pos + Vector2(facing * 38.0, 0.0), 0.26, col, 48.0)
			special_cd = 0.36
		"banana_slide":
			vel = Vector2(facing * 600.0, 0.0)
			var btr := _spawn_proj(ctx, "banana_trap", pos + Vector2(-facing * 18.0, 6.0), Vector2(-facing * 60.0, -140.0), 8.0, 230.0, 0.95, 76.0, 16.0, 6.0, Color("ffe126"))
			btr["armed"] = false
			_begin_move("side_b", "fwd", 0.30, 0.04, 0.20, 9.0, 185.0, 0.85, 64.0, Vector2(24.0 * facing, 8.0), 34.0, false, false, false)
			_sfx(ctx, "dodge", -5.0, 1.32)
			special_cd = 0.44

		# ==================== 14 UP-POOL RECOVERIES ====================
		"firefox":
			firefox_t = 0.18
			firefox_dir = Vector2(clampf(mx, -0.85, 0.85), -1.0).normalized()
			vel *= 0.15
			_sfx(ctx, "charge", -3.0, 1.15)
			_vfx(ctx, "ring", pos, 0.24, Color("ff7a24"), 38.0)
		"coin_rise":
			vel = Vector2(side_v * 0.78 + facing * 95.0, -jump_v * 1.32)
			_begin_move("up_b", "up", 0.36, 0.03, 0.26, 13.0, 220.0, 1.08, 80.0, Vector2(10.0 * facing, -22.0), 38.0, false, true, false)
			hitbox_coin = true
			_sfx(ctx, "coin", -3.0, 1.0)
			_vfx(ctx, "ring", pos, 0.26, Color("ffe448"), 34.0)
		"dolphin_slash":
			vel = Vector2(side_v * 0.65 + facing * 120.0, -jump_v * 1.36)
			_begin_move("up_b", "up", 0.35, 0.03, 0.22, 14.0, 235.0, 1.14, 82.0, Vector2(14.0 * facing, -24.0), 46.0, false, true, false)
			_sfx(ctx, "tipper", -3.5, 1.18)
			_vfx(ctx, "hit", pos, 0.26, Color("7ceeff"), 34.0)
		"whirl_fort":
			vel = Vector2(side_v * 1.05, -jump_v * 1.18)
			armored = true
			_begin_move("up_b", "up", 0.44, 0.04, 0.36, 4.8, 165.0, 0.72, 74.0, Vector2.ZERO, 46.0, false, true, false)
			hitbox_multihit = true
			_sfx(ctx, "dodge", -3.0, 0.72)
			_vfx(ctx, "ring", pos, 0.32, Color("ff8a28"), 46.0)
		"star_cutter":
			vel = Vector2(side_v * 0.85, -jump_v * 1.34)
			_begin_move("up_b", "up", 0.42, 0.04, 0.34, 12.5, 225.0, 1.10, -78.0, Vector2(12.0 * facing, -16.0), 40.0, true, true, false)
			_sfx(ctx, "djump", -3.5, 1.32)
			_vfx(ctx, "ring", pos, 0.28, Color("ff9ae8"), 38.0)
		"sky_grab":
			vel = Vector2(facing * 260.0 + side_v * 0.5, -jump_v * 1.32)
			_begin_move("up_b", "up", 0.38, 0.04, 0.28, 15.0, 250.0, 1.18, 66.0, Vector2(14.0 * facing, -18.0), 42.0, false, true, false)
			hitbox_skygrab = true
			_sfx(ctx, "djump", -3.5, 1.12)
			_vfx(ctx, "smoke", pos, 0.25, Color("ff7a28"), 20.0)
		"screw_attack":
			vel = Vector2(side_v * 0.80, -jump_v * 1.32)
			_begin_move("up_b", "up", 0.40, 0.03, 0.32, 4.5, 165.0, 0.74, 80.0, Vector2(0.0, -8.0), 44.0, false, true, false)
			hitbox_elec = true
			hitbox_multihit = true
			_sfx(ctx, "shine", -3.0, 1.32)
			_vfx(ctx, "ring", pos, 0.30, Color("64e8ff"), 44.0)
		"shoryuken":
			invuln = maxf(invuln, 0.14)
			vel = Vector2(facing * 155.0 + side_v * 0.45, -jump_v * 1.34)
			_begin_move("up_b", "up", 0.38, 0.03, 0.24, 16.0, 260.0, 1.28, 82.0, Vector2(12.0 * facing, -22.0), 40.0, false, true, false)
			_sfx(ctx, "fire_stream", -2.0, 1.12)
			_vfx(ctx, "hit", pos, 0.30, Color("ff6c24"), 42.0)
		"volt_warp":
			var dir_t := Vector2(mx, my).normalized() if Vector2(mx, my).length() > 0.2 else Vector2.UP
			_vfx(ctx, "ring", pos, 0.26, Color("ffe855"), 32.0)
			pos += dir_t * 155.0
			vel = dir_t * 280.0
			_begin_move("up_b", "up", 0.30, 0.01, 0.16, 11.5, 215.0, 1.05, 72.0, Vector2.ZERO, 44.0, false, true, false)
			hitbox_elec = true
			_sfx(ctx, "shine", -3.0, 1.48)
			_vfx(ctx, "hit", pos, 0.28, Color("ffe855"), 42.0)
		"arcane_blink":
			var dir_m := Vector2(mx, my).normalized() if Vector2(mx, my).length() > 0.2 else Vector2.UP
			_vfx(ctx, "ring", pos, 0.30, Color("b26eff"), 38.0)
			pos += dir_m * 165.0
			vel = dir_m * 220.0
			_begin_move("up_b", "up", 0.32, 0.01, 0.18, 13.5, 240.0, 1.15, 78.0, Vector2.ZERO, 52.0, false, true, false)
			_sfx(ctx, "warp_pad", -3.0, 1.15)
			_vfx(ctx, "hit", pos, 0.32, Color("c482ff"), 50.0)
		"egg_flutter":
			vel = Vector2(side_v * 0.92, -jump_v * 1.30)
			_spawn_proj(ctx, "arc", pos + Vector2(0.0, 16.0), Vector2(-facing * 95.0, 120.0), 11.0, 210.0, 1.04, 58.0, 16.0, 1.25, Color("7eff68"))
			_begin_move("up_b", "up", 0.34, 0.04, 0.24, 10.0, 200.0, 0.96, 78.0, Vector2(0.0, -14.0), 36.0, false, false, false)
			_sfx(ctx, "djump", -4.0, 1.28)
			_vfx(ctx, "ring", pos, 0.24, Color("7eff68"), 30.0)
		"spring_pad":
			if ctx.has("items"):
				(ctx["items"] as Array).append({
					"kind": "spring_pad", "pos": pos + Vector2(0.0, 18.0), "vel": Vector2.ZERO,
					"life": 3.5, "seed": randf() * TAU, "deployed": true, "owner": slot,
				})
			vel = Vector2(side_v * 0.95, -jump_v * 1.44)
			_begin_move("up_b", "up", 0.32, 0.04, 0.20, 10.5, 205.0, 1.0, 82.0, Vector2(0.0, -18.0), 36.0, false, true, false)
			_sfx(ctx, "spring", -2.5, 1.0)
			_vfx(ctx, "ring", pos + Vector2(0.0, 18.0), 0.30, Color("ff4858"), 42.0)
		"rocket_jet":
			armored = true
			vel = Vector2(side_v * 0.95, -jump_v * 1.48)
			_begin_move("up_b", "up", 0.42, 0.03, 0.32, 13.5, 230.0, 1.12, 82.0, Vector2(0.0, -18.0), 42.0, false, true, false)
			_sfx(ctx, "fire_stream", -2.5, 0.92)
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.32, Color("ff7a24"), 28.0)
			_vfx(ctx, "ring", pos + Vector2(0.0, 20.0), 0.28, Color("ffe866"), 40.0)
		"web_tether":
			var t_dir_x := clampf(mx, -1.0, 1.0) if absf(mx) > 0.2 else (-signf(pos.x) if absf(pos.x) > 30.0 else facing)
			vel = Vector2(t_dir_x * 460.0, -jump_v * 1.38)
			_begin_move("up_b", "up", 0.34, 0.03, 0.24, 11.5, 215.0, 1.04, 72.0, Vector2(t_dir_x * 26.0, -24.0), 42.0, false, true, false)
			_sfx(ctx, "grab", -4.0, 1.35)
			_vfx(ctx, "ring", pos + Vector2(t_dir_x * 65.0, -90.0), 0.26, Color("eef6ff"), 28.0)

		# ==================== 14 DOWN-POOL SPECIALS ====================
		"shine":
			reflect_t = 0.24
			vel *= 0.2
			_begin_move("down_b_shine", "down", 0.22, 0.01, 0.12, 6.5, 235.0, 0.45, -18.0, Vector2.ZERO, 36.0, false, true, false)
			_sfx(ctx, "shine", -4.0, 1.0)
			_vfx(ctx, "ring", pos, 0.24, Color("6cf2ff"), 36.0)
			special_cd = 0.26
		"rest":
			_begin_move("down_b_rest", "down", 1.15, 0.02, 0.10, 26.0, 320.0, 1.95, 76.0, Vector2.ZERO, 26.0, false, true, false)
			_sfx(ctx, "shine", -3.0, 0.68)
			_vfx(ctx, "ring", pos, 0.35, Color("ff8ce0"), 34.0)
			special_cd = 0.35
		"counter":
			counter_t = 0.38
			reflect_t = 0.38
			_begin_move("down_b_counter", "down", 0.44, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			_sfx(ctx, "shine", -5.0, 1.25)
			special_cd = 0.32
		"sky_thunder":
			_spawn_proj(ctx, "thunder", pos + Vector2(0.0, -24.0), Vector2.ZERO, 16.0, 240.0, 1.26, 78.0, 40.0, 0.24, Color("64e8ff"))
			_begin_move("down_b_thunder", "down", 0.42, 0.06, 0.20, 14.0, 220.0, 1.15, 75.0, Vector2(0.0, -10.0), 42.0, false, true, false)
			_sfx(ctx, "hit_spike", -5.0, 1.35)
			special_cd = 0.34
		"drop_bomb":
			_spawn_proj(ctx, "bomb", pos + Vector2(facing * 18.0, 6.0), Vector2(facing * 165.0, -180.0), 14.0, 225.0, 1.15, 65.0, 18.0, 1.45, Color("ff8c2e"))
			_begin_move(m_tag, "down", 0.30, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			_sfx(ctx, "grab", -5.0, 0.78)
			special_cd = 0.32
		"anvil_slam":
			vel = Vector2(facing * 45.0, 680.0)
			armored = true
			_begin_move("down_b_slam", "down", 0.44, 0.06, 0.36, 16.0, 245.0, 1.24, 62.0, Vector2(0.0, 22.0), 46.0, true, true, false)
			_sfx(ctx, "dodge", -5.0, 0.72)
			special_cd = 0.30
		"black_hole_mini":
			_spawn_proj(ctx, "mini_hole", pos + Vector2(facing * 75.0, -16.0), Vector2.ZERO, 13.0, 220.0, 1.10, 74.0, 38.0, 1.05, Color("b26eff"))
			_sfx(ctx, "warp_pad", -4.0, 1.18)
			_begin_move("down_b", "down", 0.34, 0.99, 0.99, 0.0, 0.0, 0.0, 74.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.55
		"self_nuke":
			armored = true
			percent = minf(999.0, percent + 5.0)
			_begin_move("down_b_nuke", "down", 0.48, 0.14, 0.28, 22.5, 305.0, 1.54, 64.0, Vector2.ZERO, 95.0, false, true, false)
			_sfx(ctx, "warp_boom", -2.5, 1.08)
			ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 14.0)
			_vfx(ctx, "killspark", pos, 0.38, Color("ff7a28"), 86.0)
			_vfx(ctx, "ring", pos, 0.36, Color("ffe866"), 102.0)
			_vfx(ctx, "text", pos + Vector2(-46.0, -44.0), 0.68, Color("ff7a28"), 17.0, Vector2.UP, "KABOOM!!")
			special_cd = 0.65
		"turbo_aura":
			turbo_aura_t = 5.0
			_sfx(ctx, "charge", -2.5, 1.35)
			_vfx(ctx, "ring", pos, 0.38, Color("ffe855"), 64.0)
			_vfx(ctx, "text", pos + Vector2(-54.0, -44.0), 0.72, Color("ffe855"), 16.0, Vector2.UP, "OVERDRIVE!!")
			_begin_move("down_b", "down", 0.28, 0.03, 0.14, 7.0, 195.0, 0.75, 72.0, Vector2.ZERO, 52.0, false, false, false)
			special_cd = 0.85
		"quake_stomp":
			for qdir in [-1.0, 1.0]:
				_spawn_proj(ctx, "wave", pos + Vector2(float(qdir) * 28.0, 10.0), Vector2(float(qdir) * 490.0, 0.0), 11.5, 215.0, 1.08, 66.0, 22.0, 0.80, Color("ff8c2e"))
			_sfx(ctx, "hit_heavy", -2.5, 0.72)
			ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 9.5)
			_vfx(ctx, "ring", pos + Vector2(0.0, 16.0), 0.30, Color("ff9238"), 62.0)
			_begin_move("down_b", "down", 0.36, 0.05, 0.18, 12.0, 220.0, 1.08, 72.0, Vector2(0.0, 12.0), 54.0, false, true, false)
			special_cd = 0.42
		"item_conjure":
			var c_roll := randi() % 4
			if c_roll == 0 and ctx.has("items"):
				(ctx["items"] as Array).append({"kind": "tomato", "pos": pos + Vector2(facing * 30.0, -24.0), "vel": Vector2(facing * 95.0, -220.0), "life": 10.0, "seed": randf() * TAU})
				_vfx(ctx, "text", pos + Vector2(-46.0, -40.0), 0.6, Color("7eff68"), 15.0, Vector2.UP, "CONJURED!")
			elif c_roll == 1:
				var bt2 := _spawn_proj(ctx, "banana_trap", pos + Vector2(facing * 24.0, 0.0), Vector2(facing * 120.0, -180.0), 8.5, 230.0, 0.96, 76.0, 16.0, 6.0, Color("ffe126"))
				bt2["armed"] = false
			elif c_roll == 2:
				_spawn_proj(ctx, "bomb", pos + Vector2(facing * 22.0, -6.0), Vector2(facing * 280.0, -260.0), 14.5, 235.0, 1.18, 56.0, 17.0, 1.4, Color("ff6224"))
			else:
				_spawn_proj(ctx, "star_shot", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 680.0, -30.0), 12.0, 210.0, 1.04, 42.0, 16.0, 1.05, Color("ffe855"))
			_sfx(ctx, "item_get", -3.5, 1.22)
			_vfx(ctx, "ring", pos + Vector2(facing * 22.0, -8.0), 0.24, Color("ffe866"), 28.0)
			_begin_move(m_tag, "down", 0.30, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.65
		"turret_drone":
			var drp := _spawn_proj(ctx, "turret_drone", pos + Vector2(facing * 42.0, -34.0), Vector2(facing * 65.0, 0.0), 7.5, 175.0, 0.85, 58.0, 16.0, 4.6, col)
			drp["pulse_cd"] = 0.35
			drp["hit_cds"] = {}
			_sfx(ctx, "shine", -4.0, 1.38)
			_vfx(ctx, "ring", pos + Vector2(facing * 42.0, -34.0), 0.26, col, 30.0)
			_begin_move(m_tag, "down", 0.30, 0.99, 0.99, 0.0, 0.0, 0.0, 58.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.72
		"banana_trap":
			var bt := _spawn_proj(ctx, "banana_trap", pos + Vector2(facing * 22.0, 6.0), Vector2(facing * 95.0, -140.0), 8.5, 235.0, 0.98, 76.0, 17.0, 6.5, Color("ffe126"))
			bt["armed"] = false
			_sfx(ctx, "grab", -5.0, 1.35)
			_begin_move(m_tag, "down", 0.26, 0.99, 0.99, 0.0, 0.0, 0.0, 76.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.50
		"glitch_swap":
			_vfx(ctx, "ring", pos, 0.28, Color("ff4878"), 38.0)
			var swapped := false
			var team_mode: bool = bool(ctx.get("team_mode", false))
			for other in ctx["fighters"]:
				if other == self or other.state in ["ko", "held"] or other.invuln > 0.0:
					continue
				if team_mode and other.team == team:
					continue
				if other.pos.distance_to(pos) <= 165.0:
					var old_p := pos
					pos = other.pos
					other.pos = old_p
					prev_pos = pos
					other.prev_pos = other.pos
					swapped = true
					_vfx(ctx, "text", pos + Vector2(-46.0, -40.0), 0.65, Color("ff5888"), 16.0, Vector2.UP, "404 SWAP!!")
					break
			if not swapped:
				pos += Vector2(-facing * 88.0, -32.0)
				prev_pos = pos
				_vfx(ctx, "text", pos + Vector2(-42.0, -38.0), 0.55, Color("7ceeff"), 15.0, Vector2.UP, "GLITCH!")
			invuln = maxf(invuln, 0.22)
			_sfx(ctx, "warp_pad", -3.0, 1.42)
			_vfx(ctx, "ring", pos, 0.28, Color("7ceeff"), 40.0)
			_begin_move(m_tag, "down", 0.28, 0.02, 0.14, 9.0, 195.0, 0.92, 68.0, Vector2.ZERO, 44.0, false, false, false)
			special_cd = 0.52
		_:
			_spawn_proj(ctx, "orb", pos + Vector2(facing * 26.0, -2.0), Vector2(facing * 560.0, 0.0), 8.5, 165.0, 0.82, 46.0, 14.0, 1.05, col.lightened(0.15))
			_sfx(ctx, "laser", -6.0, 1.02)
			_begin_move(m_tag, "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			special_cd = 0.26


func _begin_move(mname: String, mdir: String, dur: float, st: float, en: float, dmg: float, bkb: float, kbg: float, ang: float, off: Vector2, rad: float, meteor: bool, sweet: bool, homerun: bool) -> void:
	state = "attack"
	move_name = mname
	move_dir = mdir
	move_t = 0.0
	move_dur = dur
	move_start = st
	move_end = en
	var aura_k := (1.0 + clampf(percent / 160.0, 0.0, 0.45)) if quirk == "aura_rage" else 1.0
	var turbo_d := 1.20 if turbo_aura_t > 0.0 else 1.0
	var turbo_k := 1.12 if turbo_aura_t > 0.0 else 1.0
	move_dmg = dmg * dmg_mul * aura_k * turbo_d * (1.34 if size_mul >= 1.35 else (0.76 if size_mul <= 0.78 else 1.0))
	move_bkb = bkb
	move_kbg = kbg * kb_mul * lerpf(1.0, aura_k, 0.75) * turbo_k * (1.18 if size_mul >= 1.35 else 1.0)
	move_angle = ang
	hitbox_off = off * eff_scale()
	hitbox_rad = rad * eff_scale()
	hitbox_meteor = meteor
	hitbox_sweet = sweet
	hitbox_homerun = homerun
	hitbox_elec = false
	hitbox_shield_mul = 1.75 if quirk == "shield_shredder" else 1.0
	hitbox_cape = false
	hitbox_pull = false
	hitbox_suplex = false
	hitbox_coin = false
	hitbox_skygrab = false
	hitbox_multihit = false
	multi_tick_cd = 0.0
	hitbox_active = false
	move_hit_ids.clear()
	var st_f := maxi(1, int(round(st * 60.0)))
	var en_f := maxi(st_f, int(round(en * 60.0)))
	var tot_f := maxi(en_f, int(round(dur * 60.0)))
	last_move_info = {
		"name": mname.to_upper(),
		"startup": st_f,
		"active": maxi(1, en_f - st_f + 1),
		"endlag": maxi(0, tot_f - en_f),
		"total": tot_f,
		"dmg": move_dmg * _stale_mult(mname),
		"stale": _stale_mult(mname),
	}


func _stale_mult(mname: String) -> float:
	if mname in ["jab1", "jab2", "final_smash"]:
		return 1.0
	var cnt := 0
	for s_m in stale_q:
		if str(s_m) == mname:
			cnt += 1
	if cnt == 0:
		return 1.05 # Fresh move bonus!
	elif cnt == 1:
		return 0.92
	elif cnt == 2:
		return 0.85
	return 0.78


func _record_stale(mname: String) -> void:
	if mname in ["jab1", "jab2", "final_smash", ""]:
		return
	stale_q.append(mname)
	if stale_q.size() > 6:
		stale_q.pop_front()


func _step_attack(dt: float, mx: float, my: float, jump_p: bool, spc_p: bool, ctx: Dictionary) -> void:
	move_t += dt
	# 3-Hit Dancing Blade rhythm chain (for ANY fighter with dancing_blade!)
	if spc_p and move_t >= 0.11 and (move_name == "side_b_1" or move_name == "side_b_2"):
		if move_name == "side_b_1":
			dance_step = 2
			vel.x = facing * 240.0
			_begin_move("side_b_2", "up" if my < -0.35 else "fwd", 0.30, 0.04, 0.16, 7.5, 165.0, 0.78, 72.0 if my < -0.35 else 46.0, Vector2(38.0 * facing, -10.0 if my < -0.35 else 0.0), 44.0, false, false, false)
			_sfx(ctx, "dodge", -5.0, 1.28)
			return
		elif move_name == "side_b_2":
			dance_step = 3
			vel.x = facing * 290.0
			var fin_dir := "up" if my < -0.35 else ("down" if my > 0.35 else "fwd")
			var fin_ang := 82.0 if fin_dir == "up" else (28.0 if fin_dir == "down" else 38.0)
			_begin_move("side_b_3", fin_dir, 0.36, 0.05, 0.18, 12.5, 240.0, 1.24, fin_ang, Vector2(42.0 * facing, -12.0 if fin_dir == "up" else 2.0), 48.0, false, true, false)
			_sfx(ctx, "tipper", -4.0, 1.1)
			return
	# Brawler / Turbo-Cancel fighting-game Special-Cancel on hit!
	if (arch == "brawler" or quirk == "combo_cancel") and spc_p and not move_hit_ids.is_empty() and (not move_name.ends_with("_b") or move_name == "side_b"):
		hitbox_active = false
		_start_special(mx, my, ctx)
		return
	if move_name == "down_b_shine" and move_t >= 0.06 and jump_p:
		hitbox_active = false
		if on_ground:
			squat_t = 0.05
			squat_hold = true
			state = "idle"
		elif jumps_left > 0:
			jumps_left -= 1
			vel.y = -jump_v * 0.92
			state = "air"
		return

	if not on_ground and move_name.begins_with("air_"):
		vel.x = move_toward(vel.x, mx * air_spd, 1200.0 * dt)
	elif move_name == "up_b" and active_spc_id in ["whirl_fort", "screw_attack", "egg_flutter", "rocket_jet", "spring_pad"]:
		vel.x = move_toward(vel.x, mx * air_spd * 1.05, 1100.0 * dt)
	elif on_ground and move_name != "side_b" and move_name != "dash_atk":
		vel.x = move_toward(vel.x, 0.0, 1500.0 * dt)

	if move_name == "falcon_punch" and move_t < move_start and int(anim_t * 36.0) % 2 == 0:
		_vfx(ctx, "smoke", pos + Vector2(-facing * 18.0, 0.0), 0.18, Color("ff6c24"), 15.0)
	if hitbox_multihit:
		multi_tick_cd -= dt
		if multi_tick_cd <= 0.0:
			multi_tick_cd = 0.085
			move_hit_ids.clear()

	hitbox_active = (move_t >= move_start and move_t <= move_end and hitbox_rad > 1.0)
	if hitbox_active:
		_check_melee_hits(ctx)

	if move_t >= move_dur:
		hitbox_active = false
		armored = false
		if move_name == "up_b" and not on_ground:
			state = "freefall"
		else:
			state = "idle" if on_ground else "air"


func _check_melee_hits(ctx: Dictionary) -> void:
	var hb_pos := pos + hitbox_off
	var rule_mode: String = str(ctx.get("rule_mode", "stock"))
	var team_mode: bool = bool(ctx.get("team_mode", false))
	# Strike Wooden Crates, Crack the Smash Ball, or Bat Bob-Slops with melee attacks!
	if ctx.has("items"):
		var items_arr: Array = ctx["items"]
		for ii in items_arr.size():
			var it: Dictionary = items_arr[ii]
			if float(it.get("life", 0.0)) <= 0.0:
				continue
			var ik: String = str(it.get("kind", ""))
			if ik not in ["crate", "slopball", "bomb"]:
				continue
			var hit_key := -1000 - ii
			if move_hit_ids.has(hit_key):
				continue
			var ipos: Vector2 = it["pos"]
			if hb_pos.distance_to(ipos) <= hitbox_rad + (28.0 if ik == "crate" else 24.0):
				move_hit_ids.append(hit_key)
				if ik == "bomb":
					# Bat a live Bob-Slop flying across the stage!
					it["life"] = 0.0
					_spawn_proj(ctx, "thrown_bomb", ipos, Vector2(facing * 640.0, -180.0), 24.0, 290.0, 1.48, 48.0, 22.0, 1.35, Color("ff5824"))
					_sfx(ctx, "hit_med", -3.0, 1.15)
					_vfx(ctx, "hit", ipos, 0.22, Color("ff922e"), 30.0)
				else:
					var ihp: float = float(it.get("hp", 12.0)) - maxf(4.0, move_dmg)
					it["hp"] = ihp
					it["hit_flash"] = 0.14
					it["last_attacker"] = slot
					var push_d := signf(ipos.x - pos.x) if absf(ipos.x - pos.x) > 4.0 else facing
					it["vel"] = Vector2(push_d * 240.0, -180.0)
					hitstop_t = maxf(hitstop_t, 0.045)
					_sfx(ctx, "crate_break" if ik == "crate" else "parry", -3.0, 0.95 if ik == "crate" else 1.2)
					_vfx(ctx, "hit", ipos, 0.24, Color("ffe866") if ik == "slopball" else Color("d8a45c"), 32.0)
	# Hit Master Slop Hand in Boss Raid mode!
	if ctx.has("boss"):
		var boss_d: Dictionary = ctx["boss"]
		if bool(boss_d.get("alive", false)) and not move_hit_ids.has(-99):
			var bpos: Vector2 = boss_d["pos"]
			if hb_pos.distance_to(bpos) <= hitbox_rad + 76.0:
				move_hit_ids.append(-99)
				var bdmg := move_dmg * (1.25 if arch == "swordie" else 1.0)
				boss_d["hp"] = maxf(0.0, float(boss_d["hp"]) - bdmg)
				boss_d["hit_flash"] = 0.14
				dmg_dealt += bdmg
				hitstop_t = maxf(hitstop_t, 0.055)
				_sfx(ctx, "hit_heavy" if bdmg >= 12.0 else "hit_med", -3.0, randf_range(0.92, 1.08))
				_vfx(ctx, "hit", bpos.lerp(hb_pos, 0.42), 0.28, Color("ffe855"), 38.0)
				ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 8.5)
				if float(boss_d["hp"]) <= 0.0:
					kos += 1
					ctx["last_ko_msg"] = "%s DEFEATED MASTER SLOP HAND!" % str(data["name"]).to_upper()
	if rule_mode == "boss":
		return
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if move_hit_ids.has(other.slot):
			continue
		# MELEE ATTACK CLANK!! Matching active hitboxes collide in neutral!
		if other.state == "attack" and other.hitbox_active and not other.hitbox_suplex and not hitbox_suplex:
			var other_hb: Vector2 = other.pos + other.hitbox_off
			if hb_pos.distance_to(other_hb) <= hitbox_rad + other.hitbox_rad and absf(move_dmg - other.move_dmg) <= 4.5:
				move_hit_ids.append(other.slot)
				other.move_hit_ids.append(slot)
				hitbox_active = false
				other.hitbox_active = false
				var mid := hb_pos.lerp(other_hb, 0.5)
				var push_x := signf(pos.x - other.pos.x) if absf(pos.x - other.pos.x) > 2.0 else -facing
				vel.x = push_x * 260.0
				other.vel.x = -push_x * 260.0
				hitstop_t = maxf(hitstop_t, 0.09)
				other.hitstop_t = maxf(other.hitstop_t, 0.09)
				_sfx(ctx, "parry", -2.5, 1.15)
				_crowd(ctx, "gasp")
				_vfx(ctx, "ring", mid, 0.26, Color.WHITE, 44.0)
				_vfx(ctx, "hit", mid, 0.24, Color("ffe866"), 36.0)
				_vfx(ctx, "text", mid + Vector2(-42.0, -34.0), 0.55, Color.WHITE, 16.0, Vector2.UP, "CLANK!")
				continue
		var dist := hb_pos.distance_to(other.pos)
		if dist <= hitbox_rad + 20.0 * other.eff_scale():
			move_hit_ids.append(other.slot)
			var dir_x := -facing if move_dir == "back" else facing
			if absf(other.pos.x - pos.x) > 6.0 and move_dir in ["up", "down"] and not hitbox_meteor:
				dir_x = signf(other.pos.x - pos.x)
			if hitbox_pull:
				dir_x = -facing
			var smul := _stale_mult(move_name)
			var d_final := move_dmg * smul
			var kb_final := move_kbg * lerpf(1.0, smul, 0.6)
			var sw := hitbox_sweet
			var is_elec := hitbox_elec
			# Speedster Electric Knee sweetspot vs sourspot!
			if arch == "speedster" and move_name == "air_fair":
				if move_t > 0.115:
					d_final *= 0.45
					kb_final *= 0.55
					sw = false
					is_elec = false
				else:
					_crowd(ctx, "cheer")
					_vfx(ctx, "text", other.pos + Vector2(-42.0, -40.0), 0.65, Color("64e8ff"), 18.0, Vector2.UP, "KNEE!!")
			elif (arch == "swordie" or str(data.get("weapon", "")) in ["sword", "saber"]) and dist > hitbox_rad * 0.62:
				d_final *= 1.28
				kb_final *= 1.24
				sw = true
				_sfx(ctx, "tipper", -4.0, 1.05)
				_vfx(ctx, "text", other.pos + Vector2(-42.0, -38.0), 0.55, Color("ffe866"), 16.0, Vector2.UP, "TIPPER!")
			# Plumber Coin-Punch golden coin burst!
			if hitbox_coin:
				_sfx(ctx, "coin", -2.5, randf_range(1.02, 1.22))
				for ci_c in 3:
					_vfx(ctx, "ring", other.pos + Vector2(randf_range(-16.0, 16.0), -12.0 - float(ci_c) * 14.0), 0.34, Color("ffe838"), 14.0)
			# Speedster Sky-Dive Command Grab rebound + double-jump refresh!
			if hitbox_skygrab:
				vel = Vector2(-facing * 180.0, -jump_v * 0.92)
				jumps_left = maxi(1, jumps_left)
				_sfx(ctx, "fire_stream", -2.0, 0.95)
				_vfx(ctx, "hit", other.pos, 0.36, Color("ff7a28"), 52.0)
				_vfx(ctx, "text", other.pos + Vector2(-48.0, -44.0), 0.65, Color("ff9238"), 16.0, Vector2.UP, "SKY BLAST!")
			# Heavy Flying Slop Suplex bypasses shields completely!
			if hitbox_suplex and other.state == "shield":
				other.state = "idle"
				_vfx(ctx, "text", other.pos + Vector2(-48.0, -42.0), 0.72, Color("ff7a28"), 17.0, Vector2.UP, "SUPLEX!!")
			if hitbox_cape:
				other.facing = -other.facing
				other.vel.x = -other.vel.x * 0.85
				_vfx(ctx, "text", other.pos + Vector2(-48.0, -36.0), 0.6, Color("ffe055"), 15.0, Vector2.UP, "CAPE FLIP!")
			# Quirk: +4 MULT CRITS (18% chance for 1.55x explosive crit!)
			if quirk == "crit_gambler" and randf() < 0.18:
				d_final *= 1.55
				kb_final *= 1.32
				sw = true
				_sfx(ctx, "crit", -2.5, randf_range(0.96, 1.12))
				_vfx(ctx, "hit", other.pos, 0.34, Color("ffe855"), 48.0)
				_vfx(ctx, "text", other.pos + Vector2(-50.0, -44.0), 0.70, Color("ffe855"), 17.0, Vector2.UP, "CRIT! +4 MULT!")
			# Quirk: LIFE-STEAL drains a touch of % on melee hits!
			if quirk == "vampire_drain" and percent > 0.0:
				percent = maxf(0.0, percent - 1.6)
				hp = minf(max_hp, hp + 1.6)
			_record_stale(move_name)
			other.apply_hit(self, d_final, move_bkb, kb_final, move_angle, dir_x, hitbox_meteor, sw, ctx, hitbox_homerun, hitbox_shield_mul, is_elec)


func apply_hit(attacker: RefCounted, dmg: float, bkb: float, kbg: float, angle_deg: float, dir_x: float, meteor: bool, sweet: bool, ctx: Dictionary, homerun: bool = false, shield_mul: float = 1.0, elec: bool = false) -> void:
	if counter_t > 0.0 and attacker != null and attacker != self:
		counter_t = 0.0
		invuln = maxf(invuln, 0.35)
		facing = signf(attacker.pos.x - pos.x) if absf(attacker.pos.x - pos.x) > 2.0 else -dir_x
		_vfx(ctx, "hit", pos, 0.35, Color("72f2ff"), 44.0)
		_vfx(ctx, "text", pos + Vector2(-55.0, -36.0), 0.65, Color("72f2ff"), 16.0, Vector2.UP, "COUNTER!")
		_sfx(ctx, "counter_flash", -2.0, 1.08)
		_voice(ctx, "special", -2.2)
		attacker.apply_hit(self, clampf(dmg * 1.4, 12.0, 26.0), 255.0, 1.25, 42.0, facing, false, true, ctx)
		return

	# Shield Block + POWERSHIELD PARRY (first 0.095s) + MELEE SHIELD-POKE (< 28% HP)!
	var shield_poked := false
	if state == "shield" and shield_hp > 0.0:
		if shield_age <= 0.095:
			# PERFECT POWERSHIELD PARRY!! Zero shield drain + crisp clang!
			parries_landed += 1
			hitstop_t = 0.085
			invuln = maxf(invuln, 0.20)
			if attacker != null:
				attacker.hitstop_t = maxf(attacker.hitstop_t, 0.14)
			_sfx(ctx, "parry", -2.0, 1.0)
			_crowd(ctx, "gasp")
			_vfx(ctx, "ring", pos, 0.28, Color.WHITE, 42.0)
			_vfx(ctx, "text", pos + Vector2(-50.0, -36.0), 0.6, Color("ffe866"), 16.0, Vector2.UP, "PARRY!")
			return
		elif shield_hp < 28.0 and (sweet or dmg >= 11.0):
			# SHIELD POKE!! Tiny worn-down shield fails to protect extremities!
			shield_poked = true
			_crowd(ctx, "gasp")
			_vfx(ctx, "text", pos + Vector2(-52.0, -40.0), 0.68, Color("ff7855"), 15.0, Vector2.UP, "SHIELD POKE!")
		else:
			shield_hp -= (dmg * 2.4 + 6.0) * shield_mul
			vel.x += dir_x * (120.0 + dmg * 8.0)
			hitstop_t = 0.055
			_sfx(ctx, "shield_hit", -5.0, 1.0)
			_vfx(ctx, "ring", pos, 0.18, Color("84d8ff"), 32.0)
			if shield_hp <= 0.0:
				_trigger_shield_break(ctx)
			return

	if armored and dmg < 18.0 and not homerun:
		percent = minf(999.0, percent + dmg)
		hit_flash = 0.10
		if attacker != null:
			attacker.dmg_dealt += dmg
		_sfx(ctx, "hit_light", -5.0, 0.72)
		_vfx(ctx, "hit", pos, 0.20, Color("ffe866"), 22.0)
		return

	# Track true combos & update attacker's live HUD combo badge!
	if state == "hitstun" and attacker != null and last_hit_by == attacker.slot:
		combo_victim_hits += 1
	else:
		combo_victim_hits = 1
	if attacker != null:
		if combo_victim_hits > attacker.max_combo:
			attacker.max_combo = combo_victim_hits
		if combo_victim_hits >= 2:
			attacker.active_combo_n = combo_victim_hits
			attacker.active_combo_dmg = attacker.active_combo_dmg + dmg if combo_victim_hits > 2 else (dmg * 1.6)
			attacker.active_combo_t = 1.65
		else:
			attacker.active_combo_dmg = dmg
	if combo_victim_hits >= 3:
		_vfx(ctx, "text", pos + Vector2(-55.0, -48.0), 0.72, Color("ffe855"), 16.0, Vector2.UP, "%d HIT COMBO!" % combo_victim_hits)
		if combo_victim_hits >= 4:
			_crowd(ctx, "cheer")

	_voice(ctx, "hurt", -4.2 if dmg < 12.0 else -2.2)
	stock_hits_taken += 1
	percent = minf(999.0, percent + dmg)
	ledge_grabs = 0
	if attacker != null:
		last_hit_by = attacker.slot
		last_hit_t = 5.5
		attacker.dmg_dealt += dmg
		if meteor:
			attacker.spikes_landed += 1

	var rule_mode: String = str(ctx.get("rule_mode", "stock"))
	if rule_mode == "stamina":
		hp = maxf(0.0, hp - dmg)
		if hp <= 0.0:
			falls += 1
			stocks = maxi(0, stocks - 1)
			if attacker != null and attacker != self:
				attacker.kos += 1
				attacker.streak_kos += 1
				last_killer_slot = attacker.slot
				ctx["last_ko_msg"] = "%s KO'd %s!" % [str(attacker.data["name"]).to_upper(), str(data["name"]).to_upper()]
				_record_ko_hype(attacker, ctx, false)
			ctx["kill_flash"] = 0.24
			ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 22.0)
			_vfx(ctx, "killspark", pos, 0.46, Color("ff2430"), 95.0)
			_vfx(ctx, "text", pos + Vector2(-50.0, -40.0), 0.9, Color("ff4448"), 20.0, Vector2.UP, "STAMINA KO!")
			_sfx(ctx, "ko", -1.5, 1.05)
			_voice(ctx, "ko", -1.2)
			state = "ko"
			ko_flash_t = 0.75
			hitbox_active = false
			grab_victim = null
			grab_holder = null
			ko_timer = 1.15
			return

	var crouch_canceled := (on_ground and state == "crouch" and percent < 75.0 and not meteor and not homerun)
	var rage_k := 1.0 + clampf((attacker.percent - 100.0) / 50.0, 0.0, 1.0) * 0.12 if (attacker != null and attacker.percent >= 100.0) else 1.0
	var kb_pct := 28.0 if rule_mode == "stamina" else percent
	var eff_w := weight * (1.45 if size_mul >= 1.35 else (0.62 if size_mul <= 0.78 else 1.0))
	var kb_raw := (((kb_pct + dmg) * (dmg + 4.0) / 14.5) + 1.4) * (200.0 / (eff_w + 100.0)) * kbg * rage_k + bkb
	var kb_speed := clampf(kb_raw * 1.38, 120.0, 1520.0)
	if shield_poked:
		kb_speed *= 0.85
	if quirk == "zen_tank" and on_ground:
		kb_speed *= 0.82
		if kb_speed > 380.0:
			_vfx(ctx, "ring", pos, 0.24, Color("7effb8"), 34.0)
	if crouch_canceled:
		# MELEE CROUCH-CANCELING!! Cuts knockback & hitstun for instant counter-punish!
		kb_speed *= 0.62
		_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.22, Color("a8f0ff"), 14.0)
		_vfx(ctx, "text", pos + Vector2(-28.0, -34.0), 0.45, Color("7ceeff"), 14.0, Vector2.UP, "CC!")
	if ctx.has("last_launch"):
		ctx["last_launch"] = kb_speed
		ctx["last_combo"] = combo_victim_hits
		ctx["last_combo_dmg"] = float(ctx.get("last_combo_dmg", 0.0)) + dmg if combo_victim_hits > 1 else dmg
	var rad := deg_to_rad(angle_deg)
	var vx := cos(rad) * kb_speed * (1.0 if dir_x >= 0.0 else -1.0)
	var vy := -sin(rad) * kb_speed
	if meteor:
		vx = cos(deg_to_rad(78.0)) * kb_speed * 0.45 * (1.0 if dir_x >= 0.0 else -1.0)
		vy = absf(sin(deg_to_rad(78.0)) * kb_speed)

	vel = Vector2(vx, vy)
	if ctx.has("last_launch_v"):
		ctx["last_launch_v"] = vel
		ctx["last_launch_p"] = pos
	in_meteor_hitstun = meteor
	meteor_cancel_t = 0.0
	on_ground = false
	on_soft_plat = false
	fast_falling = false
	hitbox_active = false
	armored = false
	charge_t = 0.0
	if grab_victim != null:
		grab_victim.state = "air"
		grab_victim.grab_holder = null
		grab_victim = null

	# DRAMATIC KILL-SPARK LIGHTNING on lethal-speed hits!!
	var is_kill_spark := homerun or (kb_speed >= 760.0 and percent >= 88.0) or (meteor and not on_ground and percent >= 65.0)
	var freeze := clampf(0.035 + dmg * 0.0045 + (0.045 if sweet or meteor else 0.0), 0.04, 0.16)
	if is_kill_spark:
		freeze = 0.24 if stocks <= 1 else 0.20
		ctx["kill_flash"] = 0.28 if stocks <= 1 else 0.24
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 24.0)
		if stocks <= 1:
			ctx["ko_zoom_t"] = 0.34
			ctx["ko_zoom_pos"] = pos
		_vfx(ctx, "killspark", pos, 0.46, Color("64e8ff") if elec else Color("ff2430"), 96.0)
		_sfx(ctx, "homerun" if homerun else "killspark", -1.0, 1.0)
		_crowd(ctx, "cheer")
		if homerun:
			_vfx(ctx, "text", pos + Vector2(-60.0, -40.0), 0.85, Color("ffe855"), 18.0, Vector2.UP, "HOME RUN!!")
	elif elec:
		freeze = maxf(freeze, 0.12)
		_sfx(ctx, "shine", -2.0, 1.15)
		_vfx(ctx, "hit", pos, 0.34, Color("64e8ff"), 46.0)
		_vfx(ctx, "ring", pos, 0.26, Color("b8f6ff"), 38.0)
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 12.0)
	elif meteor:
		_sfx(ctx, "hit_spike", -2.5, 1.0)
		_crowd(ctx, "cheer")
		_vfx(ctx, "hit", pos, 0.34, Color("ff6622"), 42.0)
		_vfx(ctx, "text", pos + Vector2(-42.0, -30.0), 0.60, Color("ff8833"), 16.0, Vector2.UP, "SPIKE!")
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 13.0)
	elif kb_speed > 620.0 or sweet or dmg >= 14.0:
		_sfx(ctx, "hit_heavy", -2.5, randf_range(0.92, 1.08))
		_vfx(ctx, "hit", pos, 0.32, Color("ffe855"), 40.0)
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), clampf(kb_speed * 0.016, 6.0, 15.0))
	elif dmg >= 8.0:
		_sfx(ctx, "hit_med", -4.5, randf_range(0.94, 1.08))
		_vfx(ctx, "hit", pos, 0.24, Color("ffae42"), 28.0)
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 4.5)
	else:
		_sfx(ctx, "hit_light", -6.0, randf_range(0.95, 1.12) + float(mini(combo_victim_hits, 5)) * 0.05)
		_vfx(ctx, "hit", pos, 0.18, Color.WHITE, 20.0)

	hitstop_t = freeze
	if attacker != null:
		attacker.hitstop_t = maxf(attacker.hitstop_t, freeze * 0.78)
	hitstun_t = clampf(kb_speed * 0.00072 * (0.55 if crouch_canceled else 1.0), 0.10, 0.92)
	hit_flash = 0.14
	state = "hitstun"


func _trigger_shield_break(ctx: Dictionary) -> void:
	shield_hp = 0.0
	state = "dizzy"
	hitstun_t = 2.6
	vel = Vector2(0.0, -480.0)
	on_ground = false
	_sfx(ctx, "shield_break", -2.0, 1.0)
	_crowd(ctx, "gasp")
	_vfx(ctx, "hit", pos, 0.42, Color("72e8ff"), 48.0)
	_vfx(ctx, "text", pos + Vector2(-58.0, -34.0), 0.9, Color("ff5c5c"), 16.0, Vector2.UP, "SHIELD BREAK!")
	ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 12.0)


func _crowd(ctx: Dictionary, kind: String) -> void:
	if float(ctx.get("crowd_cd", 0.0)) > 0.0:
		return
	ctx["crowd_cd"] = 2.6
	_sfx(ctx, "crowd_cheer" if kind == "cheer" else "crowd_gasp", -5.5, randf_range(0.95, 1.06))


func trigger_taunt(dir_str: String, ctx: Dictionary) -> void:
	taunt_dir = dir_str if dir_str in ["up", "side", "down"] else "side"
	taunt_t = 1.15
	vel.x *= 0.2
	if taunt_dir == "up":
		_sfx(ctx, "taunt", -5.0, 1.18)
		_voice(ctx, "select", -1.8)
		_vfx(ctx, "ring", pos + Vector2(0.0, -18.0), 0.40, Color("64e8ff"), 44.0)
	elif taunt_dir == "down":
		_sfx(ctx, "taunt", -5.2, 0.88)
		_voice(ctx, "jump", -2.2)
		_vfx(ctx, "ring", pos + Vector2(0.0, 12.0), 0.34, Color("ff92d0"), 34.0)
	else:
		_sfx(ctx, "taunt", -5.5, randf_range(0.95, 1.12))
		_voice(ctx, "victory", -2.0)
		_vfx(ctx, "ring", pos, 0.35, Color("ffe866"), 36.0)


func _record_ko_hype(killer: RefCounted, ctx: Dictionary, was_edgeguard: bool) -> void:
	var now_t: float = float(ctx.get("time", 0.0))
	var k_nm: String = str(killer.data["name"]).to_upper()
	var v_nm: String = str(data["name"]).to_upper()
	var ev: Dictionary = {}
	if not bool(ctx.get("first_blood_done", false)):
		ctx["first_blood_done"] = true
		ev = {"title": "FIRST BLOOD!!", "sub": "%s DRAWS FIRST KO ON %s!" % [k_nm, v_nm], "col": Color("ff4c5c")}
	elif (now_t - float(killer.last_ko_time)) <= 3.5 and float(killer.last_ko_time) >= 0.0:
		ev = {"title": "DOUBLE KO!!", "sub": "%s IS TEARING UP THE STAGE!" % k_nm, "col": Color("ffe84a")}
	elif int(killer.last_killer_slot) == slot:
		killer.last_killer_slot = -1
		ev = {"title": "REVENGE KO!!", "sub": "%s SETTLES THE SCORE WITH %s!" % [k_nm, v_nm], "col": Color("ff8c38")}
	elif int(killer.stock_hits_taken) == 0 and percent >= 65.0:
		ev = {"title": "0-TO-DEATH!!", "sub": "%s UNTOUCHED FLAWLESS STOCK!" % k_nm, "col": Color("64f4ff")}
	elif int(killer.streak_kos) >= 3:
		ev = {"title": "UNSTOPPABLE!!", "sub": "%s — %d KO RAMPAGE!" % [k_nm, int(killer.streak_kos)], "col": Color("d678ff")}
	elif was_edgeguard:
		ev = {"title": "EDGEGUARD GOD!!", "sub": "%s DENIED %s'S RECOVERY!" % [k_nm, v_nm], "col": Color("7eff72")}
	killer.last_ko_time = now_t
	if not ev.is_empty():
		ctx["hype_event"] = ev


func _proj_style_for(kind: String) -> String:
	if kind in ["thrown_bat", "thrown_sword", "ray_bolt", "fire_puff", "thunder", "flame_pillar"]:
		return ""
	var low: String = str(data.get("name", "")).to_lower()
	if low.contains("toaster"):
		return "toast"
	if low.contains("sanz"):
		return "gaster" if kind in ["final_beam", "laser", "hadou", "missile"] else "bone"
	if low.contains("papy") or low.contains("skeleton"):
		return "bone"
	if low.contains("goose") or low.contains("honk"):
		return "bell"
	if low.contains("garf"):
		return "lasagna"
	if low.contains("steve") or low.contains("creeper"):
		return "pickaxe"
	if low.contains("piano") or low.contains("turntable") or low.contains("squid") or low.contains("chicken"):
		return "music_note"
	if low.contains("apricot") or low.contains("toadstool"):
		return "turnip"
	if low.contains("yosho") or low.contains("duck") or low.contains("chocobob"):
		return "egg"
	if low.contains("balatro") or low.contains("joker") or low.contains("pik-card"):
		return "card"
	if low.contains("v1-") or low.contains("wario"):
		return "coin"
	if low.contains("thor"):
		return "mjolnir"
	if low.contains("bat-dude"):
		return "batarang"
	if low.contains("daft vader") or low.contains("luke"):
		return "saber_spin"
	if low.contains("kratos"):
		return "frost_axe"
	if low.contains("taco") or low.contains("peppino"):
		return "taco_pepper"
	if low.contains("waluig"):
		return "tennis"
	if low.contains("diddy") or low.contains("donkey") or low.contains("banana"):
		return "peanut"
	if low.contains("spidey"):
		return "web_ball"
	if low.contains("barnaby") or low.contains("snoopy") or low.contains("falco") or low.contains("faux"):
		return "biplane_rocket"
	if low.contains("greenigio"):
		return "fireball_green"
	if low.contains("plumbero"):
		return "fireball_red"
	if low.contains("broku") or low.contains("veggie"):
		return "kame_beam"
	if low.contains("godzilla") or low.contains("bowsy") or low.contains("charizardo"):
		return "atomic_fire"
	if low.contains("lonk"):
		return "boomerang"
	if low.contains("nyan"):
		return "poptart"
	return ""


func _spawn_proj(ctx: Dictionary, kind: String, p_pos: Vector2, p_vel: Vector2, dmg: float, bkb: float, kbg: float, ang: float, rad: float, life: float, col: Color) -> Dictionary:
	var aura_k := (1.0 + clampf(percent / 160.0, 0.0, 0.45)) if quirk == "aura_rage" else 1.0
	var turbo_d := 1.20 if turbo_aura_t > 0.0 else 1.0
	var p := {
		"owner": slot, "team": team, "kind": kind, "style": _proj_style_for(kind),
		"pos": p_pos, "vel": p_vel,
		"dmg": dmg * dmg_mul * aura_k * turbo_d, "bkb": bkb, "kbg": kbg * kb_mul * lerpf(1.0, aura_k, 0.7),
		"ang": ang, "rad": rad, "life": life, "col": col,
	}
	(ctx["projs"] as Array).append(p)
	return p


func _sfx(ctx: Dictionary, id: String, vol: float = -4.0, pitch: float = 1.0) -> void:
	var au = ctx.get("audio")
	if au != null and au.has_method("play_sfx"):
		au.play_sfx(id, vol, pitch)


func _voice(ctx: Dictionary, cue: String, vol: float = -3.8) -> void:
	var au = ctx.get("audio")
	if au != null and au.has_method("play_voice"):
		au.play_voice(data, cue, slot, vol)


func _swing_sfx(ctx: Dictionary, heavy: bool) -> void:
	var wpn := str(data.get("weapon", "none"))
	if arch == "swordie" or wpn in ["sword", "saber"]:
		_sfx(ctx, "swing_blade", -5.5 if not heavy else -3.5, 0.86 if heavy else randf_range(1.0, 1.18))
	elif arch in ["mage", "trickster"] or wpn == "wand":
		_sfx(ctx, "swing_magic", -7.0 if not heavy else -4.5, 0.88 if heavy else randf_range(1.02, 1.16))
	elif heavy or arch == "heavy" or wpn in ["hammer", "club"]:
		_sfx(ctx, "swing_heavy", -6.5 if not heavy else -4.5, randf_range(0.9, 1.08))
	else:
		_sfx(ctx, "swing_light", -8.5, randf_range(0.95, 1.18))


func _vfx(ctx: Dictionary, kind: String, p: Vector2, dur: float, col: Color, rad: float = 24.0, dir: Vector2 = Vector2.UP, txt: String = "") -> void:
	var vfxs: Array = ctx["vfx"]
	if kind == "text":
		# Smart vertical stagger so rapid Melee tech popups never collide!
		for _step in 5:
			var clash := false
			for ex in vfxs:
				if str(ex.get("kind", "")) == "text":
					var ep: Vector2 = ex["pos"]
					if absf(ep.x - p.x) < 110.0 and absf(ep.y - p.y) < 28.0:
						p.y -= 28.0
						clash = true
						break
			if not clash:
				break
	vfxs.append({
		"kind": kind, "pos": p, "t": 0.0, "dur": dur,
		"col": col, "rad": rad, "dir": dir, "txt": txt, "seed": randf() * TAU,
	})


# ========================== SMART COMPETITIVE CPU AI ==========================

func compute_ai_input(dt: float, ctx: Dictionary) -> Dictionary:
	var out := {
		"mx": 0.0, "my": 0.0,
		"jump_p": false, "jump_h": false,
		"atk_p": false, "atk_h": false,
		"spc_p": false, "shd_p": false, "shd_h": false, "grb_p": false,
	}
	if state == "ko":
		return out

	var stage: Dictionary = ctx["stage"]
	var main_r: Rect2 = stage["solids"][0]
	var aggro := lerpf(0.28, 0.96, float(cpu_level - 1) / 8.0)

	# Smart Melee Tech & Meteor Cancel at high CPU levels!
	if state == "hitstun" and in_meteor_hitstun and meteor_cancel_t >= 0.15 and jumps_left > 0 and randf() < aggro * 0.18:
		out["jump_p"] = true
		out["jump_h"] = true
		return out
	if state == "hitstun" and vel.y > 220.0 and pos.y > main_r.position.y - 60.0 and randf() < aggro * 0.14:
		out["shd_p"] = true
		out["mx"] = -1.0 if pos.x > 0.0 else 1.0
		return out

	# Priority 1: Smart Multi-Island / Poké-Float Stage Recovery (checks ALL live solids & floats!)
	var stage_t_ai: float = float(ctx.get("time", 0.0))
	var haz_ai: bool = bool(ctx.get("hazards", true))
	var over_deck := false
	var nearest_deck := main_r
	var best_deck_d := 1e9
	for s_ai in STAGES.all_solids(stage, stage_t_ai, haz_ai):
		var sr_ai: Rect2 = s_ai
		if pos.x >= sr_ai.position.x + 10.0 and pos.x <= sr_ai.end.x - 10.0 and pos.y <= sr_ai.position.y + 16.0:
			over_deck = true
		var dd_s := pos.distance_to(Vector2(clampf(pos.x, sr_ai.position.x + 30.0, sr_ai.end.x - 30.0), sr_ai.position.y))
		if dd_s < best_deck_d:
			best_deck_d = dd_s
			nearest_deck = sr_ai
	for pd_ai_v in STAGES.all_platforms(stage, stage_t_ai, haz_ai):
		var pr_ai: Rect2 = (pd_ai_v as Dictionary)["rect"]
		if pos.x >= pr_ai.position.x + 8.0 and pos.x <= pr_ai.end.x - 8.0 and pos.y <= pr_ai.position.y + 10.0:
			over_deck = true
		var dd_p := pos.distance_to(Vector2(pr_ai.get_center().x, pr_ai.position.y))
		if dd_p < best_deck_d - 45.0:
			best_deck_d = dd_p
			nearest_deck = pr_ai
	if not on_ground and (not over_deck or pos.y > nearest_deck.position.y + 24.0):
		var home_x := clampf(pos.x, nearest_deck.position.x + 36.0, nearest_deck.end.x - 36.0)
		out["mx"] = clampf((home_x - pos.x) / 70.0, -1.0, 1.0)
		if pos.y > nearest_deck.position.y - 25.0 and vel.y > -40.0:
			if jumps_left > 0 and not ai_prev_jump:
				out["jump_p"] = true
				out["jump_h"] = true
				ai_prev_jump = true
			elif jumps_left == 0 and pos.y > nearest_deck.position.y + 15.0:
				out["my"] = -1.0
				out["spc_p"] = true
				ai_prev_jump = false
			else:
				ai_prev_jump = false
		else:
			ai_prev_jump = false
		return out
	ai_prev_jump = false

	if state == "ledge":
		out["jump_p"] = randf() < 0.5
		out["atk_p"] = not bool(out["jump_p"])
		return out

	# Priority 2: Unleash Final Smash deliberately when aligned with target!
	if final_ready and on_ground and randf() < aggro * 0.25 + 0.08:
		for f_t in ctx["fighters"]:
			if f_t == self or f_t.state == "ko":
				continue
			if bool(ctx.get("team_mode", false)) and f_t.team == team:
				continue
			if absf(f_t.pos.y - pos.y) < 120.0 or kit_f in ["time_freeze", "moon_drop", "meteor", "giga", "bullet_hell"]:
				out["mx"] = signf(f_t.pos.x - pos.x) * 0.35
				out["spc_p"] = true
				return out

	# Priority 3: Chase & crack the Smash Ball when one is floating onstage!
	if not final_ready and ctx.has("items") and randf() < aggro * 0.65 + 0.20:
		for it_ai in ctx["items"]:
			if str(it_ai.get("kind", "")) == "slopball" and float(it_ai.get("life", 0.0)) > 0.0:
				var sb_diff: Vector2 = (it_ai["pos"] as Vector2) - pos
				if sb_diff.length() < 420.0:
					out["mx"] = signf(sb_diff.x)
					if sb_diff.y < -36.0 and (on_ground or jumps_left > 0) and randf() < 0.22:
						out["jump_p"] = true
						out["jump_h"] = true
					if sb_diff.length() < 92.0 and randf() < 0.45:
						out["atk_p"] = true
					return out

	# Co-op Boss Raid AI: team up to take down Master Slop Hand!
	if str(ctx.get("rule_mode", "stock")) == "boss" and ctx.has("boss"):
		var boss_d: Dictionary = ctx["boss"]
		if bool(boss_d.get("alive", false)):
			var bpos: Vector2 = boss_d["pos"]
			var bdiff: Vector2 = bpos - pos
			if absf(bdiff.x) > 58.0:
				out["mx"] = signf(bdiff.x)
			if bdiff.y < -48.0 and absf(bdiff.x) < 190.0 and randf() < 0.16 * aggro + 0.05:
				out["jump_p"] = true
				out["jump_h"] = true
			if absf(bdiff.x) < 115.0 and absf(bdiff.y) < 115.0 and randf() < aggro * 0.35 + 0.08:
				out["mx"] = signf(bdiff.x) * 0.5
				if bdiff.y < -30.0:
					out["my"] = -0.85
				out["atk_p"] = true
			elif absf(bdiff.x) < 380.0 and special_cd <= 0.0 and randf() < aggro * 0.09:
				out["mx"] = signf(bdiff.x) * 0.8
				out["spc_p"] = true
			return out

	var target: RefCounted = null
	var best_d := 99999.0
	var team_mode: bool = bool(ctx.get("team_mode", false))
	for other in ctx["fighters"]:
		if other == self or other.state == "ko":
			continue
		if team_mode and other.team == team:
			continue
		var d := pos.distance_to(other.pos)
		if d < best_d:
			best_d = d
			target = other
	if target == null:
		return out

	ai_think_t -= dt
	if ai_think_t <= 0.0:
		ai_think_t = randf_range(0.08, 0.28 - aggro * 0.14)
		ai_strife = 1.0 if randf() < 0.72 else -1.0

	var diff: Vector2 = target.pos - pos
	var adx := absf(diff.x)
	var ady := absf(diff.y)

	if state == "charge":
		out["atk_h"] = (charge_t < 0.22 and adx > 70.0)
		return out

	if state == "grab" and grab_victim != null:
		# Smart CPU pummels 1-2 times at high %, then uses combo Down-Throw at low % or Kill Back-Throw near ledge!
		if target.percent >= 50.0 and pummel_cd <= 0.0 and grab_t > 0.35 and randf() < aggro * 0.45:
			out["atk_p"] = true
			return out
		if target.percent < 58.0:
			out["my"] = 1.0 # Down-Throw combo starter!
		elif absf(pos.x) > 140.0:
			out["mx"] = 1.0 if pos.x > 0.0 else -1.0 # Throw offstage!
		else:
			out["my"] = -1.0
		return out
	# Smart CPU chains Dancing Blade for ANY character who has it!
	if state == "attack" and move_name in ["side_b_1", "side_b_2"] and move_t >= 0.12 and randf() < aggro * 0.8:
		out["spc_p"] = true
		out["my"] = -0.6 if randf() < 0.4 else 0.0
		return out

	if ai_want_shield > 0.0:
		ai_want_shield -= dt
		out["shd_h"] = true
		return out
	if on_ground and adx < 78.0 and ady < 48.0 and target.state == "attack" and randf() < aggro * 0.22:
		ai_want_shield = 0.20
		out["shd_h"] = true
		return out

	if adx > 52.0:
		out["mx"] = signf(diff.x)
	elif adx < 28.0:
		out["mx"] = signf(diff.x) * ai_strife * 0.45

	if diff.y < -65.0 and adx < 220.0:
		# Check if a solid ceiling (e.g. Sunken Acropolis Upper Bridge) blocks jumping straight up!
		var roof_hit := false
		var roof_r := Rect2()
		for s_rf in STAGES.all_solids(stage, stage_t_ai, haz_ai):
			var r_rf: Rect2 = s_rf
			if pos.x >= r_rf.position.x - 10.0 and pos.x <= r_rf.end.x + 10.0 and r_rf.end.y < pos.y - 8.0 and r_rf.position.y > target.pos.y - 10.0:
				roof_hit = true
				roof_r = r_rf
				break
		if roof_hit:
			# Use the Ancient Warp Pedestal if nearby on Temple, otherwise steer cleanly around the ceiling edge!
			if str(stage.get("id", "")) == "temple" and haz_ai and warp_cd <= 0.0 and pos.y > 210.0 and absf(pos.x) < 165.0:
				if absf(pos.x) < 34.0:
					out["mx"] = 0.0
					out["my"] = 1.0
				else:
					out["mx"] = -signf(pos.x)
			else:
				var exit_l := absf(pos.x - (roof_r.position.x - 36.0))
				var exit_r := absf(pos.x - (roof_r.end.x + 36.0))
				out["mx"] = -1.0 if exit_l < exit_r else 1.0
		elif randf() < 0.14 * aggro + 0.04:
			out["jump_p"] = true
			out["jump_h"] = true
	elif on_soft_plat and diff.y > 68.0 and randf() < 0.18:
		out["my"] = 1.0

	if adx < 84.0 and ady < 64.0:
		if randf() < aggro * 0.34 + 0.06:
			if target.state == "shield" and on_ground and randf() < 0.55:
				out["grb_p"] = true
			elif not on_ground:
				if diff.y > 28.0:
					out["my"] = 1.0
				elif diff.y < -28.0:
					out["my"] = -1.0
				else:
					out["mx"] = signf(diff.x)
				out["atk_p"] = true
			else:
				if (target.percent > 78.0 or held_item == "bat") and randf() < 0.6:
					out["mx"] = signf(diff.x)
					out["atk_p"] = true
					out["atk_h"] = true
				elif diff.y < -24.0:
					out["my"] = -0.8
					out["atk_p"] = true
				else:
					out["mx"] = signf(diff.x) * (0.85 if randf() < 0.45 else 0.25)
					out["atk_p"] = true
	elif adx > 130.0 and adx < 460.0 and ady < 75.0:
		if held_item in ["ray_gun", "fire_flower"] and randf() < aggro * 0.16 + 0.04:
			out["mx"] = signf(diff.x) * 0.35
			out["atk_p"] = true
		elif special_cd <= 0.0 and randf() < aggro * 0.075:
			var sp_r := randf()
			if sp_r < 0.22 and kit_d in ["turbo_aura", "turret_drone", "banana_trap", "item_conjure", "quake_stomp", "drop_bomb", "black_hole_mini"]:
				out["my"] = 1.0
			elif sp_r < 0.56:
				out["mx"] = signf(diff.x) * 0.85
			else:
				out["mx"] = 0.0
			out["spc_p"] = true

	return out
