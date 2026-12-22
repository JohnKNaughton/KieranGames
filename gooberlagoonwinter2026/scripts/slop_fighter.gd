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
var vel: Vector2 = Vector2.ZERO
var facing: float = 1.0
var on_ground: bool = false
var on_soft_plat: bool = false
var drop_thru_t: float = 0.0
var jumps_left: int = 2
var max_jumps: int = 2
var fast_falling: bool = false
var scale_vis: float = 1.0
var dash_t: float = 0.0        # Initial dash-dance burst window
var wavedash_t: float = 0.0    # Low-friction Melee wavedash/waveland slide window
var wall_side: float = 0.0     # Stage wall-jump normal (+1 kicks right, -1 kicks left)
var wall_coyote: float = 0.0
var wall_jumped: bool = false
var in_meteor_hitstun: bool = false
var meteor_cancel_t: float = 0.0
var squat_wavedash: bool = false
var squat_wd_dir: Vector2 = Vector2.ZERO
# 6-frame (0.10s) Action Input Buffer!
var buf_act: String = ""
var buf_t: float = 0.0
var buf_mx: float = 0.0
var buf_my: float = 0.0

# Archetype tuning
var weight: float = 98.0
var run_spd: float = 400.0
var air_spd: float = 310.0
var jump_v: float = 585.0
var grav: float = 1480.0
var fall_max: float = 570.0
var dmg_mul: float = 1.0
var kb_mul: float = 1.0
var arch: String = "plumber"

# Combat state machine
var state: String = "idle"
var anim_t: float = 0.0
var hitstop_t: float = 0.0
var hitstun_t: float = 0.0
var hit_flash: float = 0.0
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
var star_t: float = 0.0
var star_hit_cds: Dictionary = {}
var hammer_t: float = 0.0
var hammer_hit_cds: Dictionary = {}
var taunt_t: float = 0.0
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
	wall_coyote = 0.0
	wall_jumped = false
	ledge_grabs = 0
	boost_cd = 0.0
	buf_act = ""
	buf_t = 0.0
	pummel_cd = 0.0
	dance_step = 0
	judge_num = 0
	judge_t = 0.0

	arch = str(data.get("arch", "plumber"))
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

	pos = spawn_pos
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
	star_t = 0.0
	star_hit_cds.clear()
	hammer_t = 0.0
	hammer_hit_cds.clear()
	taunt_t = 0.0
	final_ready = false
	stored_charge = 0.0
	hitbox_active = false


func respawn(spawn_pos: Vector2) -> void:
	pos = spawn_pos + Vector2(0.0, -90.0)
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
	star_t = 0.0
	star_hit_cds.clear()
	hammer_t = 0.0
	hammer_hit_cds.clear()
	taunt_t = 0.0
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
	wall_coyote = 0.0
	wall_jumped = false
	ledge_grabs = 0
	boost_cd = 0.0
	buf_act = ""
	buf_t = 0.0
	pummel_cd = 0.0
	dance_step = 0
	judge_t = 0.0


func step(dt: float, inp: Dictionary, ctx: Dictionary) -> void:
	anim_t += dt
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - dt)
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - dt)
	if ledge_cd > 0.0:
		ledge_cd = maxf(0.0, ledge_cd - dt)
	if boost_cd > 0.0:
		boost_cd = maxf(0.0, boost_cd - dt)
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

	# Record Tech / L-Cancel input buffers even during hitstun or aerials!
	if bool(inp.get("shd_p", false)):
		if state == "hitstun":
			tech_buf_t = 0.19
		elif not on_ground and state == "attack" and move_name.begins_with("air_"):
			lcancel_buf_t = 0.17

	# Hitstop freeze frames (with Directional Influence!)
	if hitstop_t > 0.0:
		hitstop_t -= dt
		if hitstop_t <= 0.0 and state == "hitstun":
			var di_in := Vector2(float(inp.get("mx", 0.0)), float(inp.get("my", 0.0)))
			if di_in.length() > 0.25 and vel.length() > 140.0:
				var vdir := vel.normalized()
				var cross := vdir.x * di_in.y - vdir.y * di_in.x
				var bend := clampf(cross * 0.32, -0.32, 0.32)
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
		shield_hp = minf(100.0, shield_hp + dt * 15.0)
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

	# 6-Frame (0.10s) Action Input Buffer while busy in attack/lag/hitstun/dodge!
	var busy := (landing_lag_t > 0.0) or (state in ["attack", "hitstun", "dodge", "dizzy"])
	if busy:
		if jump_p:
			buf_act = "jump"; buf_t = 0.10; buf_mx = mx; buf_my = my
		elif atk_p:
			buf_act = "atk"; buf_t = 0.10; buf_mx = mx; buf_my = my
		elif spc_p:
			buf_act = "spc"; buf_t = 0.10; buf_mx = mx; buf_my = my
		elif grb_p:
			buf_act = "grb"; buf_t = 0.10; buf_mx = mx; buf_my = my
	elif buf_t > 0.0 and buf_act != "" and state in ["idle", "run", "crouch", "air"]:
		match buf_act:
			"jump":
				jump_p = true; jump_h = true
			"atk":
				atk_p = true; mx = buf_mx; my = buf_my
			"spc":
				spc_p = true; mx = buf_mx; my = buf_my
			"grb":
				grb_p = true
		buf_act = ""
		buf_t = 0.0

	# Jumpsquat short-hop vs full-hop window (plus Melee Frame-1 Wavedash air-dodge!)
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
		if squat_t <= 0.0:
			if squat_wavedash:
				squat_wavedash = false
				pos.y -= 3.0
				on_ground = false
				on_soft_plat = false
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
			vel.x = lerpf(vel.x, mx * air_spd, 0.45)
			on_ground = false
			on_soft_plat = false
			fast_falling = false
			jumps_left = maxi(0, max_jumps - 1)
			state = "air"
			_sfx(ctx, "jump", -7.0, 1.05 if not squat_hold else 0.96)
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.22, Color.WHITE, 11.0)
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
					_sfx(ctx, "hit_light", -4.5, randf_range(0.95, 1.15))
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
				squat_t = 0.055
				squat_hold = true
				state = "idle"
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
					taunt_t = 1.15
					vel.x *= 0.2
					_sfx(ctx, "taunt", -4.5, randf_range(0.95, 1.12))
					_vfx(ctx, "ring", pos, 0.35, Color("ffe866"), 36.0)
				elif spc_p and special_cd <= 0.0:
					_start_special(mx, my, ctx)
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
					squat_t = 0.058
					squat_hold = true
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
					var st_m := STAGES.stadium_mode(ctx["stage"], float(ctx["time"]), bool(ctx.get("hazards", true)))
					var ice_k := 0.26 if st_m == "ice" else (0.34 if wavedash_t > 0.0 else 1.0)
					if absf(mx) > 0.16:
						var new_f := 1.0 if mx > 0.0 else -1.0
						if state == "idle" or (dash_t > 0.0 and new_f != facing):
							# Crisp Melee Dash-Dance snap!
							dash_t = 0.16
							vel.x = new_f * run_spd * 0.92
							_vfx(ctx, "smoke", pos + Vector2(-new_f * 10.0, 20.0), 0.16, Color("8cecff") if st_m == "ice" else Color.WHITE, 9.0)
						facing = new_f
						var target_vx := mx * run_spd * (1.14 if dash_t > 0.0 else 1.0)
						var accel := (3100.0 if (vel.x * mx >= 0.0) else 4200.0) * ice_k
						vel.x = move_toward(vel.x, target_vx, accel * dt)
						state = "run"
					else:
						vel.x = move_toward(vel.x, 0.0, 2100.0 * ice_k * dt)
						state = "idle"
					# Rainbow Road-Slop Turbo Boost Pads!
					if bool(ctx.get("hazards", true)) and str((ctx["stage"] as Dictionary).get("id", "")) == "rainbow_road" and boost_cd <= 0.0 and absf(pos.x) >= 165.0 and absf(pos.x) <= 270.0:
						var bdir := 1.0 if pos.x < 0.0 else -1.0
						if absf(vel.x) > 80.0:
							bdir = signf(vel.x)
						boost_cd = 0.65
						dash_t = 0.36
						facing = bdir
						vel.x = bdir * run_spd * 1.48
						_sfx(ctx, "dodge", -5.0, 1.38)
						_vfx(ctx, "ring", pos, 0.26, Color("ff66e8"), 30.0)
						_vfx(ctx, "text", pos + Vector2(-38.0, -34.0), 0.5, Color("64e8ff"), 14.0, Vector2.UP, "BOOST!")
			else:
				if wall_coyote > 0.0 and not wall_jumped and (jump_p or (mx * wall_side > 0.58)):
					# Clutch Stage Wall-Jump!
					wall_jumped = true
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
					dodge_t = 0.22
					invuln = maxf(invuln, 0.17)
					dodge_vel = ddir * 520.0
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
				elif jump_p and jumps_left > 0:
					jumps_left -= 1
					fast_falling = false
					vel.y = -jump_v * (0.92 if arch != "puff" else 0.84)
					if absf(mx) > 0.2:
						vel.x = mx * air_spd
						facing = 1.0 if mx > 0.0 else -1.0
					_sfx(ctx, "djump", -7.0, 1.0 + float(max_jumps - jumps_left) * 0.06)
					_vfx(ctx, "ring", pos + Vector2(0.0, 20.0), 0.22, Color.WHITE, 18.0)
				else:
					var target_ax := mx * air_spd
					vel.x = move_toward(vel.x, target_ax, 1550.0 * dt)
					if my > 0.68 and vel.y > 0.0 and not fast_falling:
						fast_falling = true
						_vfx(ctx, "ring", pos + Vector2(0.0, -18.0), 0.14, Color("ffe866"), 10.0)
					if my > 0.68:
						drop_thru_t = maxf(drop_thru_t, 0.1)

	# Gravity + Wind + Stage Hazard Physics + Collisions
	var stage: Dictionary = ctx["stage"]
	var stage_t: float = float(ctx["time"])
	var haz_on: bool = bool(ctx.get("hazards", true))
	var st_mode := STAGES.stadium_mode(stage, stage_t, haz_on)
	var g_scale := 0.82 if str(stage.get("id", "")) == "asteroid" else (0.72 if st_mode == "sky" else 1.0)
	if state != "dodge":
		var f_max := fall_max * (1.45 if fast_falling else 1.0)
		var g_eff := grav * g_scale * (1.35 if fast_falling else 1.0)
		if state == "hitstun":
			g_eff *= 0.72
			f_max = maxf(f_max, 900.0)
		vel.y = minf(vel.y + g_eff * dt, f_max)
	if st_mode == "volcano" and absf(pos.x) < 115.0 and pos.y > -20.0 and state != "ledge":
		vel.y -= 920.0 * dt # Rising thermal magma vent updraft!
	var wf := STAGES.wind_force(stage, stage_t, haz_on)
	if absf(wf) > 1.0 and state != "ledge":
		vel.x += wf * dt

	var prev_pos := pos
	pos += vel * dt
	if star_t > 0.0:
		_check_starman_ram(ctx)
	if hammer_t > 0.0:
		_check_hammer_swing(ctx)
	_resolve_stage_collisions(prev_pos, stage, stage_t, mx, my, jump_h, ctx)
	_check_blast_zones(stage, ctx)


func _check_hammer_swing(ctx: Dictionary) -> void:
	var team_mode: bool = bool(ctx.get("team_mode", false))
	var hpos := pos + Vector2(facing * 32.0, -4.0)
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if hammer_hit_cds.has(other.slot):
			continue
		if hpos.distance_to(other.pos) < 52.0:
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
		if pos.distance_to(other.pos) < 42.0:
			star_hit_cds[other.slot] = 0.45
			var dx := signf(other.pos.x - pos.x) if absf(other.pos.x - pos.x) > 4.0 else facing
			other.apply_hit(self, 15.0, 260.0, 1.35, 52.0, dx, false, true, ctx)


func _resolve_stage_collisions(prev_pos: Vector2, stage: Dictionary, stage_t: float, mx: float, my: float, jump_h: bool, ctx: Dictionary) -> void:
	var half_w := 16.0 * scale_vis
	var foot_h := 22.0 * scale_vis
	var was_ground := on_ground
	on_ground = false
	on_soft_plat = false

	for s in stage["solids"]:
		var r: Rect2 = s
		if pos.x + half_w > r.position.x and pos.x - half_w < r.end.x:
			if vel.y >= 0.0 and prev_pos.y + foot_h <= r.position.y + 16.0 and pos.y + foot_h >= r.position.y:
				pos.y = r.position.y - foot_h
				_on_land(false, mx, ctx)
				continue
			if vel.y < 0.0 and prev_pos.y - 20.0 >= r.end.y - 12.0 and pos.y - 20.0 <= r.end.y:
				pos.y = r.end.y + 20.0
				vel.y = absf(vel.y) * 0.35
				continue
		if pos.y + foot_h > r.position.y + 8.0 and pos.y - 18.0 < r.end.y:
			var hit_w_norm := 0.0
			if prev_pos.x + half_w <= r.position.x + 12.0 and pos.x + half_w > r.position.x:
				pos.x = r.position.x - half_w
				hit_w_norm = -1.0
			elif prev_pos.x - half_w >= r.end.x - 12.0 and pos.x - half_w < r.end.x:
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
		var haz_p: bool = bool(ctx.get("hazards", true))
		for pl in stage["plats"]:
			var pr := STAGES.platform_rect(pl, stage_t, haz_p)
			if pos.x + half_w * 0.75 > pr.position.x and pos.x - half_w * 0.75 < pr.end.x:
				if prev_pos.y + foot_h <= pr.position.y + 14.0 and pos.y + foot_h >= pr.position.y:
					pos.y = pr.position.y - foot_h
					_on_land(true, mx, ctx)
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
					_sfx(ctx, "grab", -7.0, 1.25)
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


func _on_land(soft: bool, mx: float, ctx: Dictionary) -> void:
	var was_air := not on_ground
	var land_vy := vel.y
	var was_ff := fast_falling
	on_ground = true
	on_soft_plat = soft
	fast_falling = false
	jumps_left = max_jumps
	wall_jumped = false
	wall_coyote = 0.0
	ledge_grabs = 0
	# Poke-Slop Floats Bouncy Balloon Platforms!
	if soft and was_ff and land_vy > 320.0 and bool(ctx.get("hazards", true)) and str((ctx["stage"] as Dictionary).get("id", "")) == "poke_floats" and state != "hitstun":
		on_ground = false
		on_soft_plat = false
		vel.y = -jump_v * 0.80
		state = "air"
		_sfx(ctx, "jump", -5.0, 1.28)
		_vfx(ctx, "ring", pos + Vector2(0.0, 20.0), 0.24, Color("ff80c4"), 26.0)
		_vfx(ctx, "text", pos + Vector2(-36.0, -32.0), 0.48, Color("ff80c4"), 14.0, Vector2.UP, "BOING!")
		return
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
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 14.0)
	else:
		var ko_dir := (Vector2.ZERO - pos).normalized()
		var clamp_p := Vector2(clampf(pos.x, br.position.x + 25.0, br.end.x - 25.0), clampf(pos.y, br.position.y + 25.0, br.end.y - 25.0))
		_vfx(ctx, "ko", clamp_p, 0.72, pcol, 90.0, ko_dir)
		_sfx(ctx, "ko", -1.5, randf_range(0.92, 1.08))
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 18.0)

	falls += 1
	if str(ctx.get("rule_mode", "stock")) != "time":
		stocks = maxi(0, stocks - 1)
	if last_hit_by >= 0 and last_hit_by != slot:
		for other in ctx["fighters"]:
			if other.slot == last_hit_by:
				other.kos += 1
				ctx["last_ko_msg"] = "%s KO'd %s!" % [str(other.data["name"]).to_upper(), str(data["name"]).to_upper()]
				break
	state = "ko"
	hitbox_active = false
	grab_victim = null
	grab_holder = null
	ko_timer = 1.15


# ========================== ATTACKS & SPECIALS ==========================

func _start_normal_attack(mx: float, my: float, ctx: Dictionary) -> void:
	var is_pivot := dash_t > 0.0 and absf(mx) > 0.25 and signf(mx) != facing
	if absf(mx) > 0.25:
		facing = 1.0 if mx > 0.0 else -1.0
	# Sliding Dash Attack when sprinting fast forward (pivoting cancels into crisp F-Tilt/F-Smash!)
	if not is_pivot and state == "run" and absf(vel.x) > run_spd * 0.72 and absf(my) < 0.45 and held_item != "bat":
		vel.x = facing * (run_spd * 1.15)
		_begin_move("dash_atk", "fwd", 0.32, 0.05, 0.19, 9.5, 200.0, 0.96, 46.0, Vector2(30.0 * facing, 2.0), 34.0, false, false, false)
		_sfx(ctx, "dodge", -9.0, 1.15)
		return
	# Chargeable Smashes!
	if absf(mx) > 0.65 or held_item == "bat":
		state = "charge"
		charge_t = 0.0
		charge_kind = "fsmash"
		charge_dir = Vector2(facing, 0.0)
		return
	elif my < -0.65:
		state = "charge"
		charge_t = 0.0
		charge_kind = "usmash"
		charge_dir = Vector2(0.0, -1.0)
		return
	elif my > 0.65:
		state = "charge"
		charge_t = 0.0
		charge_kind = "dsmash"
		charge_dir = Vector2(0.0, 1.0)
		return

	var rng_reach := 39.0 if arch == "swordie" else 31.0
	if my < -0.35:
		_begin_move("utilt", "up", 0.26, 0.05, 0.16, 8.0, 195.0, 0.92, 82.0, Vector2(10.0 * facing, -30.0), rng_reach, false, false, false)
	elif my > 0.35:
		_begin_move("dtilt", "down", 0.24, 0.05, 0.15, 7.5, 165.0, 0.85, 34.0, Vector2(26.0 * facing, 14.0), rng_reach * 0.92, false, false, false)
	elif absf(mx) > 0.22:
		# Crisp Forward-Tilt (spacers & Pivot F-Tilt!)
		_begin_move("ftilt", "fwd", 0.25, 0.05, 0.15, 9.0, 185.0, 0.90, 38.0, Vector2(34.0 * facing, 0.0), rng_reach * 1.05, false, is_pivot, false)
	else:
		# 3-Hit Jab Combo!
		jab_step = (jab_step % 3) + 1
		jab_win_t = 0.42
		if jab_step == 1:
			_begin_move("jab1", "fwd", 0.17, 0.03, 0.10, 4.0, 85.0, 0.35, 55.0, Vector2(27.0 * facing, 0.0), rng_reach * 0.85, false, false, false)
		elif jab_step == 2:
			_begin_move("jab2", "fwd", 0.18, 0.04, 0.11, 4.5, 95.0, 0.42, 52.0, Vector2(29.0 * facing, -2.0), rng_reach * 0.88, false, false, false)
		else:
			_begin_move("jab3", "fwd", 0.26, 0.05, 0.14, 7.5, 195.0, 0.96, 40.0, Vector2(33.0 * facing, 0.0), rng_reach * 0.98, false, true, false)
			jab_step = 0
	_sfx(ctx, "dodge", -11.0, 1.35)


func _release_smash(ctx: Dictionary) -> void:
	var c_bonus := 1.0 + clampf(charge_t, 0.0, 0.85) * 0.45
	var reach := 47.0 if arch == "swordie" else (43.0 if arch == "heavy" else 37.0)
	if held_item == "bat" and charge_kind == "fsmash":
		held_item = ""
		_begin_move("homerun", "fwd", 0.48, 0.09, 0.22, 32.0, 460.0, 2.35, 36.0, Vector2(40.0 * facing, -2.0), 48.0, false, true, true)
		charge_t = 0.0
		_sfx(ctx, "dodge", -6.0, 0.72)
		return
	var bs_bonus := 1.0
	if held_item == "beam_sword":
		reach = 78.0
		bs_bonus = 1.25
		_sfx(ctx, "laser", -4.0, 1.35)
	if arch == "heavy":
		armored = true # Super-Armor on Heavy Smashes!
	match charge_kind:
		"usmash":
			_begin_move("usmash", "up", 0.40, 0.07, 0.20, 15.0 * c_bonus * bs_bonus, 235.0, 1.18 * c_bonus, 84.0, Vector2(8.0 * facing, -34.0), reach, false, c_bonus > 1.12 or bs_bonus > 1.0, false)
		"dsmash":
			_begin_move("dsmash", "down", 0.38, 0.06, 0.20, 13.5 * c_bonus * bs_bonus, 215.0, 1.12 * c_bonus, 28.0, Vector2(0.0, 12.0), reach * 1.22, false, c_bonus > 1.12 or bs_bonus > 1.0, false)
		_:
			_begin_move("fsmash", "fwd", 0.42, 0.08, 0.22, 16.5 * c_bonus * bs_bonus, 245.0, 1.24 * c_bonus, 38.0, Vector2(36.0 * facing, -2.0), reach, false, c_bonus > 1.12 or bs_bonus > 1.0, false)
	charge_t = 0.0
	_sfx(ctx, "dodge", -8.0, 0.85)


func _start_aerial(mx: float, my: float, ctx: Dictionary) -> void:
	var reach := 43.0 if arch == "swordie" else 34.0
	if my > 0.52:
		_begin_move("air_dair", "down", 0.36, 0.07, 0.20, 13.0, 195.0, 1.14, -82.0, Vector2(4.0 * facing, 32.0), reach, true, true, false)
	elif my < -0.52:
		_begin_move("air_uair", "up", 0.30, 0.05, 0.17, 10.5, 200.0, 1.04, 86.0, Vector2(4.0 * facing, -32.0), reach, false, false, false)
	elif absf(mx) > 0.38 and signf(mx) != facing:
		var b_kb := 1.24 if arch == "puff" else 1.12
		_begin_move("air_bair", "back", 0.32, 0.06, 0.18, 12.5, 225.0, b_kb, 34.0, Vector2(-34.0 * facing, 0.0), reach, false, true, false)
	elif absf(mx) > 0.38:
		if arch == "speedster":
			# THE ELECTRIC KNEE!! Devastating early sweetspot!
			_begin_move("air_fair", "fwd", 0.34, 0.06, 0.19, 17.5, 255.0, 1.42, 34.0, Vector2(34.0 * facing, 2.0), 34.0, false, true, false)
			hitbox_elec = true
		else:
			var sweet := arch in ["swordie", "brawler"]
			_begin_move("air_fair", "fwd", 0.32, 0.06, 0.18, 13.5 if sweet else 10.5, 225.0 if sweet else 190.0, 1.18 if sweet else 0.98, 38.0, Vector2(34.0 * facing, 2.0), reach, false, sweet, false)
	else:
		_begin_move("air_nair", "fwd", 0.28, 0.04, 0.22, 9.0, 165.0, 0.88, 46.0, Vector2(0.0, 2.0), reach * 1.12, false, false, false)
	_sfx(ctx, "dodge", -10.0, 1.2)


func _try_catch_item(ctx: Dictionary) -> bool:
	if held_item != "" or not ctx.has("projs"):
		return false
	for p in ctx["projs"]:
		var pk: String = str(p.get("kind", ""))
		if pk != "thrown_bat" and pk != "thrown_sword":
			continue
		if float(p.get("life", 0.0)) <= 0.0:
			continue
		if (p["pos"] as Vector2).distance_to(pos) <= 64.0:
			p["life"] = 0.0
			held_item = "bat" if pk == "thrown_bat" else "beam_sword"
			_sfx(ctx, "item_get", -2.5, 1.25)
			_vfx(ctx, "ring", pos, 0.28, Color("ffe855"), 36.0)
			_vfx(ctx, "text", pos + Vector2(-42.0, -38.0), 0.65, Color("ffe855"), 17.0, Vector2.UP, "CATCH!")
			return true
	return false


func _throw_held_item(mx: float, my: float, ctx: Dictionary) -> void:
	var item_k := held_item
	held_item = ""
	var tdir := Vector2(mx, my)
	if tdir.length() < 0.25:
		tdir = Vector2(facing, -0.15)
	tdir = tdir.normalized()
	var pk := "thrown_bat" if item_k == "bat" else "thrown_sword"
	var dmg_t := 22.0 if item_k == "bat" else 15.0
	var kb_t := 1.45 if item_k == "bat" else 1.15
	_spawn_proj(ctx, pk, pos + tdir * 28.0, tdir * 760.0, dmg_t, 260.0, kb_t, 42.0, 20.0, 1.25, Color("ffe066") if item_k == "bat" else Color("7ceeff"))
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
	var reach := (64.0 if str(data.get("name", "")).begins_with("Marf") else 48.0) + (12.0 if is_dash_grab else 0.0)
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
	v.apply_hit(self, 9.0 * dmg_mul, bkb, kbg, ang, dir_x, false, false, ctx)


func _start_special(mx: float, my: float, ctx: Dictionary) -> void:
	if absf(mx) > 0.25:
		facing = 1.0 if mx > 0.0 else -1.0

	# SUPER SLOP FINAL SMASH (when holding a smashed Slop Ball!!)!
	if final_ready:
		final_ready = false
		invuln = maxf(invuln, 1.0)
		vel = Vector2.ZERO
		var pcol := ART.slot_color(slot, bool(ctx.get("team_mode", false)), team)
		_spawn_proj(ctx, "final_beam", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 12.0, 0.0), 38.0, 380.0, 1.95, 32.0, 46.0, 0.65, pcol)
		_begin_move("final_smash", "fwd", 0.68, 0.99, 0.99, 0.0, 0.0, 0.0, 32.0, Vector2.ZERO, 0.0, false, true, false)
		_sfx(ctx, "final_smash", -1.0, 1.0)
		_vfx(ctx, "killspark", pos, 0.55, Color("ffe855"), 95.0)
		_vfx(ctx, "text", pos + Vector2(-75.0, -48.0), 1.1, Color("ffe855"), 20.0, Vector2.UP, "SUPER SLOP SMASH!!")
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 20.0)
		ctx["kill_flash"] = 0.24
		return

	if my < -0.52:
		var up_v := -jump_v * 1.32
		var side_v := clampf(mx, -1.0, 1.0) * 340.0
		if arch == "mage" or arch == "trickster":
			var dir := Vector2(mx, my).normalized() if Vector2(mx, my).length() > 0.2 else Vector2.UP
			_vfx(ctx, "ring", pos, 0.28, Color("84f0ff"), 28.0)
			pos += dir * 145.0
			vel = dir * 240.0
			_begin_move("up_b", "up", 0.30, 0.02, 0.16, 11.0, 210.0, 1.02, 76.0, Vector2.ZERO, 44.0, false, false, false)
		else:
			vel = Vector2(side_v, up_v)
			on_ground = false
			on_soft_plat = false
			_begin_move("up_b", "up", 0.36, 0.04, 0.28, 12.0, 215.0, 1.06, 78.0, Vector2(6.0 * facing, -16.0), 38.0, false, true, false)
		_sfx(ctx, "djump", -4.0, 1.18)
		_vfx(ctx, "hit", pos, 0.28, Color("ffbe42"), 30.0)
		return

	if my > 0.52:
		match arch:
			"spacie":
				reflect_t = 0.24
				vel *= 0.2
				_begin_move("down_b_shine", "down", 0.22, 0.01, 0.12, 6.5, 235.0, 0.45, -18.0, Vector2.ZERO, 36.0, false, true, false)
				_sfx(ctx, "shine", -4.0, 1.0)
				_vfx(ctx, "ring", pos, 0.24, Color("6cf2ff"), 36.0)
			"puff":
				_begin_move("down_b_rest", "down", 1.15, 0.02, 0.10, 26.0, 320.0, 1.95, 76.0, Vector2.ZERO, 26.0, false, true, false)
				_sfx(ctx, "shine", -3.0, 0.68)
				_vfx(ctx, "ring", pos, 0.35, Color("ff8ce0"), 34.0)
			"swordie", "brawler", "mage":
				counter_t = 0.38
				reflect_t = 0.38
				_begin_move("down_b_counter", "down", 0.44, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
				_sfx(ctx, "shine", -5.0, 1.25)
			"trickster":
				_spawn_proj(ctx, "thunder", pos + Vector2(0.0, -24.0), Vector2.ZERO, 16.0, 240.0, 1.26, 78.0, 40.0, 0.24, Color("64e8ff"))
				_begin_move("down_b_thunder", "down", 0.42, 0.06, 0.20, 14.0, 220.0, 1.15, 75.0, Vector2(0.0, -10.0), 42.0, false, true, false)
				_sfx(ctx, "hit_spike", -5.0, 1.35)
			"zoner", "heavy":
				_spawn_proj(ctx, "bomb", pos + Vector2(facing * 18.0, 6.0), Vector2(facing * 165.0, -180.0), 14.0, 225.0, 1.15, 65.0, 18.0, 1.45, Color("ff8c2e"))
				_begin_move("down_b_bomb", "down", 0.30, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
				_sfx(ctx, "grab", -5.0, 0.78)
			_:
				vel = Vector2(facing * 45.0, 660.0)
				armored = (arch == "heavy" or arch == "wildcard")
				_begin_move("down_b_slam", "down", 0.44, 0.06, 0.36, 15.0, 240.0, 1.22, 62.0, Vector2(0.0, 22.0), 44.0, true, true, false)
				_sfx(ctx, "dodge", -5.0, 0.72)
		special_cd = 0.28
		return

	if absf(mx) > 0.45:
		match arch:
			"spacie":
				# Illusion Flash Dash: blistering afterimage cross-up (spikes airborne tip!)
				vel = Vector2(facing * 820.0, 0.0)
				_begin_move("side_b", "fwd", 0.28, 0.05, 0.20, 9.5, 195.0, 0.94, -75.0 if not on_ground else 54.0, Vector2(26.0 * facing, 0.0), 34.0, not on_ground, true, false)
				hitbox_elec = true
				_sfx(ctx, "laser", -4.0, 1.38)
				_vfx(ctx, "ring", pos, 0.24, Color("72f2ff"), 32.0)
			"swordie":
				# 3-Hit Dancing Blade! Press Special again during swing to chain!
				dance_step = 1
				vel = Vector2(facing * 260.0, -55.0 if not on_ground else 0.0)
				_begin_move("side_b_1", "fwd", 0.30, 0.04, 0.16, 6.5, 145.0, 0.65, 58.0, Vector2(36.0 * facing, -2.0), 42.0, false, false, false)
				_sfx(ctx, "dodge", -5.0, 1.18)
			"speedster":
				# Raptor-Slop Boost: pops grounded foes vertically for true aerial combos, spikes airborne foes!
				vel = Vector2(facing * 690.0, -40.0 if not on_ground else 0.0)
				_begin_move("side_b", "fwd", 0.34, 0.06, 0.22, 11.5, 225.0, 0.88, -82.0 if not on_ground else 84.0, Vector2(28.0 * facing, 0.0), 38.0, not on_ground, true, false)
				_sfx(ctx, "dodge", -4.0, 0.92)
				_vfx(ctx, "smoke", pos, 0.24, Color("ff9238"), 15.0)
			"heavy":
				# Flying Slop Suplex: armored command-grab lunge that crushes right through shields!
				vel = Vector2(facing * 540.0, -90.0)
				armored = true
				_begin_move("side_b", "fwd", 0.38, 0.06, 0.24, 18.0, 250.0, 1.24, 52.0, Vector2(28.0 * facing, 0.0), 40.0, false, true, false)
				hitbox_suplex = true
				_sfx(ctx, "grab", -4.0, 0.78)
			"puff":
				# Lunge Pound: horizontal recovery stall + massive 2.6x shield damage!
				vel = Vector2(facing * 430.0, -110.0 if not on_ground else 0.0)
				_begin_move("side_b", "fwd", 0.34, 0.05, 0.24, 11.0, 195.0, 0.92, 52.0, Vector2(26.0 * facing, 0.0), 38.0, false, true, false)
				hitbox_shield_mul = 2.6
				_sfx(ctx, "dodge", -5.0, 1.25)
			"plumber":
				# Super Cape Flip: reflects projectiles & reverses opponent facing/momentum!
				reflect_t = 0.28
				vel.x *= 0.4
				_begin_move("side_b", "fwd", 0.30, 0.05, 0.20, 7.5, 130.0, 0.45, 55.0, Vector2(30.0 * facing, 0.0), 42.0, false, false, false)
				hitbox_cape = true
				_sfx(ctx, "dodge", -5.0, 1.32)
				_vfx(ctx, "ring", pos + Vector2(facing * 24.0, 0.0), 0.24, Color("ffe055"), 32.0)
			"zoner":
				# Homing Missile! Tracks nearest rival!
				_spawn_proj(ctx, "missile", pos + Vector2(facing * 28.0, -2.0), Vector2(facing * 460.0, 0.0), 11.5, 200.0, 1.02, 46.0, 14.0, 1.65, Color("ff7a2e"))
				_begin_move("side_b", "fwd", 0.32, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
				_sfx(ctx, "laser", -4.0, 0.76)
			"mage":
				# Arc-Slop Flame: diagonal firebolt that erupts into a lingering Flame Pillar!
				_spawn_proj(ctx, "arc_fire", pos + Vector2(facing * 24.0, -6.0), Vector2(facing * 440.0, 260.0), 6.0, 120.0, 0.45, 76.0, 14.0, 0.85, Color("ff6224"))
				_begin_move("side_b", "fwd", 0.34, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
				_sfx(ctx, "laser", -5.0, 0.88)
			"brawler":
				# Tornado Kick: advancing spin kick that chains straight into Special-Cancel Up-B!
				vel = Vector2(facing * 560.0, -60.0 if not on_ground else 0.0)
				_begin_move("side_b", "fwd", 0.32, 0.04, 0.24, 12.0, 205.0, 1.02, 60.0, Vector2(20.0 * facing, 0.0), 42.0, false, true, false)
				_sfx(ctx, "dodge", -4.5, 1.15)
				_vfx(ctx, "ring", pos, 0.26, Color("ff9238"), 34.0)
			"trickster":
				# Volt-Zip Dash: crackling horizontal-upward zip!
				vel = Vector2(facing * 680.0, -145.0 if not on_ground else -40.0)
				_begin_move("side_b", "fwd", 0.30, 0.05, 0.22, 11.0, 205.0, 1.04, 48.0, Vector2(24.0 * facing, 0.0), 36.0, false, true, false)
				hitbox_elec = true
				_sfx(ctx, "shine", -4.5, 1.25)
			"creature":
				# Tongue-Grapple Snap: long forward snap that yanks foes right into combo range!
				vel.x = facing * 240.0
				_begin_move("side_b", "fwd", 0.32, 0.06, 0.20, 8.5, 165.0, 0.45, 74.0, Vector2(46.0 * facing, 0.0), 34.0, false, false, false)
				hitbox_pull = true
				_sfx(ctx, "grab", -5.0, 1.22)
			"wildcard":
				# JUDGE HAMMER (1..9!!)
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
			_:
				vel = Vector2(facing * 510.0, -75.0 if not on_ground else 0.0)
				_begin_move("side_b", "fwd", 0.34, 0.05, 0.24, 12.5, 220.0, 1.08, 42.0, Vector2(22.0 * facing, 0.0), 38.0, false, false, false)
				_sfx(ctx, "dodge", -5.0, 0.95)
				_vfx(ctx, "smoke", pos, 0.24, Color.WHITE, 14.0)
		special_cd = 0.34
		return

	var col: Color = data.get("col2", Color("5ce8ff"))
	match arch:
		"spacie":
			_spawn_proj(ctx, "laser", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 920.0, 0.0), 3.8, 35.0, 0.15, 45.0, 10.0, 0.65, Color("ff4448"))
			_sfx(ctx, "laser", -6.0, 1.25)
			_begin_move("neu_b", "fwd", 0.18, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
		"swordie":
			_spawn_proj(ctx, "wave", pos + Vector2(facing * 30.0, 0.0), Vector2(facing * 620.0, 0.0), 9.5, 180.0, 0.85, 45.0, 22.0, 0.65, col.lightened(0.2))
			_sfx(ctx, "dodge", -5.0, 1.15)
			_begin_move("neu_b", "fwd", 0.30, 0.05, 0.16, 10.0, 195.0, 0.95, 44.0, Vector2(30.0 * facing, 0.0), 38.0, false, false, false)
		"zoner":
			# Storable Charge Shot! First press builds/stores charge; charged press fires MEGA ORB!
			if stored_charge < 0.95:
				stored_charge = minf(1.0, stored_charge + 0.52)
				_sfx(ctx, "charge", -5.0, 0.85 + stored_charge * 0.4)
				_vfx(ctx, "ring", pos + Vector2(facing * 20.0, 0.0), 0.22, Color("5ce8ff"), 22.0)
				_begin_move("neu_b", "fwd", 0.22, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
			else:
				stored_charge = 0.0
				_spawn_proj(ctx, "orb", pos + Vector2(facing * 32.0, -2.0), Vector2(facing * 760.0, 0.0), 21.0, 270.0, 1.42, 38.0, 26.0, 1.25, Color("5ce8ff"))
				_sfx(ctx, "hit_heavy", -3.0, 1.2)
				_vfx(ctx, "hit", pos + Vector2(facing * 26.0, 0.0), 0.24, Color("5ce8ff"), 32.0)
				_begin_move("neu_b", "fwd", 0.36, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
		"heavy":
			_spawn_proj(ctx, "orb", pos + Vector2(facing * 28.0, -2.0), Vector2(facing * 680.0, 0.0), 13.5, 225.0, 1.12, 40.0, 18.0, 1.1, Color("ff7828"))
			_sfx(ctx, "laser", -4.0, 0.72)
			_begin_move("neu_b", "fwd", 0.36, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
		"wildcard":
			# Wildcard Mystery Toss: random explosive bomb, heavy anvil-arc, or rapid bolt!
			var roll := randi() % 3
			if roll == 0:
				_spawn_proj(ctx, "bomb", pos + Vector2(facing * 20.0, -6.0), Vector2(facing * 320.0, -280.0), 15.0, 240.0, 1.24, 52.0, 17.0, 1.4, Color("ff8c2e"))
			elif roll == 1:
				_spawn_proj(ctx, "arc", pos + Vector2(facing * 22.0, -10.0), Vector2(facing * 450.0, -340.0), 12.0, 210.0, 1.06, 48.0, 16.0, 1.35, col)
			else:
				_spawn_proj(ctx, "laser", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 860.0, 0.0), 9.0, 150.0, 0.85, 42.0, 13.0, 0.8, Color("ffd43b"))
			_sfx(ctx, "jump", -5.0, 1.25)
			_begin_move("neu_b", "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
		"creature":
			_spawn_proj(ctx, "arc", pos + Vector2(facing * 22.0, -10.0), Vector2(facing * 420.0, -340.0), 10.5, 190.0, 0.95, 50.0, 15.0, 1.35, col)
			_sfx(ctx, "jump", -6.0, 1.35)
			_begin_move("neu_b", "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
		_:
			_spawn_proj(ctx, "orb", pos + Vector2(facing * 26.0, -2.0), Vector2(facing * 560.0, 0.0), 8.5, 165.0, 0.82, 46.0, 14.0, 1.05, col.lightened(0.15))
			_sfx(ctx, "laser", -6.0, 1.02)
			_begin_move("neu_b", "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false, false)
	special_cd = 0.24


func _begin_move(mname: String, mdir: String, dur: float, st: float, en: float, dmg: float, bkb: float, kbg: float, ang: float, off: Vector2, rad: float, meteor: bool, sweet: bool, homerun: bool) -> void:
	state = "attack"
	move_name = mname
	move_dir = mdir
	move_t = 0.0
	move_dur = dur
	move_start = st
	move_end = en
	move_dmg = dmg * dmg_mul
	move_bkb = bkb
	move_kbg = kbg * kb_mul
	move_angle = ang
	hitbox_off = off
	hitbox_rad = rad * scale_vis
	hitbox_meteor = meteor
	hitbox_sweet = sweet
	hitbox_homerun = homerun
	hitbox_elec = false
	hitbox_shield_mul = 1.0
	hitbox_cape = false
	hitbox_pull = false
	hitbox_suplex = false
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
	# Swordie 3-Hit Dancing Blade rhythm chain!
	if arch == "swordie" and spc_p and move_t >= 0.11:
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
	# Brawler fighting-game Special-Cancel on hit!
	if arch == "brawler" and spc_p and not move_hit_ids.is_empty() and (not move_name.ends_with("_b") or move_name == "side_b"):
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
	elif on_ground and move_name != "side_b" and move_name != "dash_atk":
		vel.x = move_toward(vel.x, 0.0, 1500.0 * dt)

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
		if dist <= hitbox_rad + 20.0 * other.scale_vis:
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
			elif arch == "swordie" and dist > hitbox_rad * 0.65:
				d_final *= 1.28
				kb_final *= 1.24
				sw = true
				_sfx(ctx, "tipper", -4.0, 1.05)
				_vfx(ctx, "text", other.pos + Vector2(-42.0, -38.0), 0.55, Color("ffe866"), 16.0, Vector2.UP, "TIPPER!")
			# Heavy Flying Slop Suplex bypasses shields completely!
			if hitbox_suplex and other.state == "shield":
				other.state = "idle"
				_vfx(ctx, "text", other.pos + Vector2(-48.0, -42.0), 0.72, Color("ff7a28"), 17.0, Vector2.UP, "SUPLEX!!")
			if hitbox_cape:
				other.facing = -other.facing
				other.vel.x = -other.vel.x * 0.85
				_vfx(ctx, "text", other.pos + Vector2(-48.0, -36.0), 0.6, Color("ffe055"), 15.0, Vector2.UP, "CAPE FLIP!")
			_record_stale(move_name)
			other.apply_hit(self, d_final, move_bkb, kb_final, move_angle, dir_x, hitbox_meteor, sw, ctx, hitbox_homerun, hitbox_shield_mul, is_elec)


func apply_hit(attacker: RefCounted, dmg: float, bkb: float, kbg: float, angle_deg: float, dir_x: float, meteor: bool, sweet: bool, ctx: Dictionary, homerun: bool = false, shield_mul: float = 1.0, elec: bool = false) -> void:
	if counter_t > 0.0 and attacker != null and attacker != self:
		counter_t = 0.0
		invuln = maxf(invuln, 0.35)
		facing = signf(attacker.pos.x - pos.x) if absf(attacker.pos.x - pos.x) > 2.0 else -dir_x
		_vfx(ctx, "hit", pos, 0.35, Color("72f2ff"), 44.0)
		_vfx(ctx, "text", pos + Vector2(-55.0, -36.0), 0.65, Color("72f2ff"), 16.0, Vector2.UP, "COUNTER!")
		_sfx(ctx, "shine", -2.0, 1.15)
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
				ctx["last_ko_msg"] = "%s KO'd %s!" % [str(attacker.data["name"]).to_upper(), str(data["name"]).to_upper()]
			ctx["kill_flash"] = 0.24
			ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 22.0)
			_vfx(ctx, "killspark", pos, 0.46, Color("ff2430"), 95.0)
			_vfx(ctx, "text", pos + Vector2(-50.0, -40.0), 0.9, Color("ff4448"), 20.0, Vector2.UP, "STAMINA KO!")
			_sfx(ctx, "ko", -1.5, 1.05)
			state = "ko"
			hitbox_active = false
			grab_victim = null
			grab_holder = null
			ko_timer = 1.15
			return

	var crouch_canceled := (on_ground and state == "crouch" and percent < 75.0 and not meteor and not homerun)
	var rage_k := 1.0 + clampf((attacker.percent - 100.0) / 50.0, 0.0, 1.0) * 0.12 if (attacker != null and attacker.percent >= 100.0) else 1.0
	var kb_pct := 28.0 if rule_mode == "stamina" else percent
	var kb_raw := (((kb_pct + dmg) * (dmg + 4.0) / 14.5) + 1.4) * (200.0 / (weight + 100.0)) * kbg * rage_k + bkb
	var kb_speed := clampf(kb_raw * 1.38, 120.0, 1520.0)
	if shield_poked:
		kb_speed *= 0.85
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
		freeze = 0.20
		ctx["kill_flash"] = 0.24
		ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 22.0)
		_vfx(ctx, "killspark", pos, 0.42, Color("64e8ff") if elec else Color("ff2430"), 85.0)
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


func _spawn_proj(ctx: Dictionary, kind: String, p_pos: Vector2, p_vel: Vector2, dmg: float, bkb: float, kbg: float, ang: float, rad: float, life: float, col: Color) -> void:
	var projs: Array = ctx["projs"]
	projs.append({
		"owner": slot, "team": team, "kind": kind,
		"pos": p_pos, "vel": p_vel,
		"dmg": dmg * dmg_mul, "bkb": bkb, "kbg": kbg * kb_mul,
		"ang": ang, "rad": rad, "life": life, "col": col,
	})


func _sfx(ctx: Dictionary, id: String, vol: float = -4.0, pitch: float = 1.0) -> void:
	var au = ctx.get("audio")
	if au != null and au.has_method("play_sfx"):
		au.play_sfx(id, vol, pitch)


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

	# Priority 1: Reliable stage recovery
	var off_left := pos.x < main_r.position.x + 12.0
	var off_right := pos.x > main_r.end.x - 12.0
	if not on_ground and (off_left or off_right or pos.y > main_r.position.y + 20.0):
		var home_x := main_r.position.x + 40.0 if off_left else (main_r.end.x - 40.0 if off_right else 0.0)
		out["mx"] = clampf((home_x - pos.x) / 70.0, -1.0, 1.0)
		if pos.y > main_r.position.y - 25.0 and vel.y > -40.0:
			if jumps_left > 0 and not ai_prev_jump:
				out["jump_p"] = true
				out["jump_h"] = true
				ai_prev_jump = true
			elif jumps_left == 0 and pos.y > main_r.position.y + 15.0:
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
	# Smart CPU chains Swordie Dancing Blade!
	if state == "attack" and arch == "swordie" and move_name in ["side_b_1", "side_b_2"] and move_t >= 0.12 and randf() < aggro * 0.8:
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

	if diff.y < -65.0 and adx < 220.0 and randf() < 0.14 * aggro + 0.04:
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
	elif adx > 130.0 and adx < 460.0 and ady < 75.0 and special_cd <= 0.0:
		if randf() < aggro * 0.06:
			out["mx"] = signf(diff.x) * (0.85 if randf() < 0.35 else 0.0)
			out["spc_p"] = true

	return out
