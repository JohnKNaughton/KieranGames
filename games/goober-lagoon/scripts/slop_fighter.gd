extends RefCounted
## SUPER SLOP BROS — 60 Hz Super Smash Bros. Melee Fighter Simulation, Combat & Smart CPU AI!

const STAGES := preload("res://scripts/slop_stages.gd")
const ART := preload("res://scripts/slop_art.gd")

var slot: int = 0
var data: Dictionary = {}
var is_cpu: bool = false
var cpu_level: int = 5
var team: int = 0

# Live match stats
var stocks: int = 3
var percent: float = 0.0
var kos: int = 0
var falls: int = 0
var dmg_dealt: float = 0.0
var last_hit_by: int = -1
var last_hit_t: float = 0.0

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

# Fighter archetype parameters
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
# "idle" | "run" | "crouch" | "air" | "freefall" | "ledge" | "shield" | "dodge" |
# "attack" | "charge" | "grab" | "held" | "hitstun" | "dizzy" | "ko"
var state: String = "idle"
var anim_t: float = 0.0
var hitstop_t: float = 0.0
var hitstun_t: float = 0.0
var hit_flash: float = 0.0
var invuln: float = 0.0
var respawn_t: float = 0.0
var ko_timer: float = 0.0
var ledge_cd: float = 0.0
var ledge_side: float = 1.0
var ledge_pos: Vector2 = Vector2.ZERO

# Shield / dodge / reflect / grab
var shield_hp: float = 100.0
var dodge_t: float = 0.0
var dodge_vel: Vector2 = Vector2.ZERO
var reflect_t: float = 0.0
var counter_t: float = 0.0
var armored: bool = false
var grab_victim: RefCounted = null
var grab_holder: RefCounted = null
var grab_t: float = 0.0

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
var charge_t: float = 0.0
var charge_kind: String = ""
var charge_dir: Vector2 = Vector2.RIGHT
var special_cd: float = 0.0
var smoke_cd: float = 0.0

# Jump squat buffer for crisp short-hop vs full-hop
var squat_t: float = 0.0
var squat_hold: bool = false

# CPU AI timers
var ai_think_t: float = 0.0
var ai_strife: float = 1.0
var ai_want_shield: float = 0.0
var ai_prev_jump: bool = false


func setup(p_slot: int, fighter_data: Dictionary, spawn_pos: Vector2, p_stocks: int, p_is_cpu: bool, p_cpu_lvl: int, p_team: int) -> void:
	slot = p_slot
	data = fighter_data
	is_cpu = p_is_cpu
	cpu_level = clampi(p_cpu_lvl, 1, 9)
	team = p_team
	stocks = p_stocks
	percent = 0.0
	kos = 0
	falls = 0
	dmg_dealt = 0.0
	last_hit_by = -1
	last_hit_t = 0.0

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
	hitbox_active = false


func respawn(spawn_pos: Vector2) -> void:
	pos = spawn_pos + Vector2(0.0, -90.0)
	vel = Vector2.ZERO
	facing = 1.0 if spawn_pos.x <= 0.0 else -1.0
	percent = 0.0
	jumps_left = max_jumps
	on_ground = false
	on_soft_plat = false
	fast_falling = false
	state = "idle"
	invuln = 2.2
	respawn_t = 1.4
	shield_hp = 100.0
	hitstun_t = 0.0
	hitstop_t = 0.0
	dodge_t = 0.0
	reflect_t = 0.0
	counter_t = 0.0
	armored = false
	hitbox_active = false
	charge_t = 0.0
	grab_victim = null
	grab_holder = null
	last_hit_by = -1


func step(dt: float, inp: Dictionary, ctx: Dictionary) -> void:
	anim_t += dt
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - dt)
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - dt)
	if ledge_cd > 0.0:
		ledge_cd = maxf(0.0, ledge_cd - dt)
	if drop_thru_t > 0.0:
		drop_thru_t = maxf(0.0, drop_thru_t - dt)
	if special_cd > 0.0:
		special_cd = maxf(0.0, special_cd - dt)
	if reflect_t > 0.0:
		reflect_t = maxf(0.0, reflect_t - dt)
	if counter_t > 0.0:
		counter_t = maxf(0.0, counter_t - dt)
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

	# Hitstop freeze frames (with Directional Influence!)
	if hitstop_t > 0.0:
		hitstop_t -= dt
		if hitstop_t <= 0.0 and state == "hitstun":
			var di_in := Vector2(float(inp.get("mx", 0.0)), float(inp.get("my", 0.0)))
			if di_in.length() > 0.25 and vel.length() > 140.0:
				var vdir := vel.normalized()
				var cross := vdir.x * di_in.y - vdir.y * di_in.x
				var bend := clampf(cross * 0.31, -0.31, 0.31) # +/- ~18 deg authentic Melee DI!
				vel = vel.rotated(bend)
		return

	# Respawn floating platform hold (drop immediately if player moves/attacks)
	if respawn_t > 0.0:
		respawn_t -= dt
		var mx_r: float = float(inp.get("mx", 0.0))
		var my_r: float = float(inp.get("my", 0.0))
		if absf(mx_r) > 0.35 or my_r > 0.45 or bool(inp.get("jump_p", false)) or bool(inp.get("atk_p", false)) or bool(inp.get("spc_p", false)):
			respawn_t = 0.0
		else:
			vel = Vector2.ZERO
			return

	# Held by another fighter's grab
	if state == "held":
		if grab_holder == null or grab_holder.state != "grab" or grab_holder.grab_victim != self:
			state = "air"
			grab_holder = null
		else:
			pos = grab_holder.pos + Vector2(26.0 * grab_holder.facing, -2.0)
			vel = Vector2.ZERO
		return

	# Shield regen when not shielding
	if state != "shield":
		shield_hp = minf(100.0, shield_hp + dt * 15.0)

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

	# Jumpsquat short-hop vs full-hop window!
	if squat_t > 0.0:
		squat_t -= dt
		if not jump_h:
			squat_hold = false
		if squat_t <= 0.0:
			var jmul := 1.0 if squat_hold else 0.72
			vel.y = -jump_v * jmul
			vel.x = lerpf(vel.x, mx * air_spd, 0.45)
			on_ground = false
			on_soft_plat = false
			fast_falling = false
			jumps_left = max(0, max_jumps - 1)
			state = "air"
			_sfx(ctx, "jump", -7.0, 1.05 if not squat_hold else 0.96)
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.22, Color.WHITE, 11.0)
		return

	# State handlers
	match state:
		"dizzy":
			hitstun_t -= dt
			vel.x = move_toward(vel.x, 0.0, 900.0 * dt)
			if hitstun_t <= 0.0:
				state = "idle" if on_ground else "air"
				shield_hp = 55.0
		"hitstun":
			hitstun_t -= dt
			# Launch smoke trail when flying fast!
			if vel.length() > 360.0:
				smoke_cd -= dt
				if smoke_cd <= 0.0:
					smoke_cd = 0.045
					_vfx(ctx, "smoke", pos, 0.34, Color("e6eef8"), 12.0 if percent < 90.0 else 16.0)
			if hitstun_t <= 0.0:
				state = "idle" if on_ground else "air"
			# Tech / jump out right as hitstun ends
		"ledge":
			vel = Vector2.ZERO
			pos = ledge_pos + Vector2(ledge_side * 16.0, 22.0)
			facing = -ledge_side
			if jump_p or my < -0.55:
				vel = Vector2(-ledge_side * 170.0, -jump_v * 1.02)
				state = "air"
				jumps_left = max(1, max_jumps - 1)
				ledge_cd = 0.45
				_sfx(ctx, "jump", -6.0, 1.05)
			elif my > 0.65:
				state = "air"
				vel = Vector2(ledge_side * 65.0, 80.0)
				ledge_cd = 0.48
			elif atk_p or spc_p or shd_p or (mx * (-ledge_side) > 0.55):
				# Crisp ledge getup climb onto stage!
				pos = ledge_pos + Vector2(-ledge_side * 24.0, -24.0)
				vel = Vector2(-ledge_side * 160.0, 0.0)
				on_ground = true
				invuln = maxf(invuln, 0.25)
				state = "idle"
				ledge_cd = 0.45
				if atk_p:
					_start_normal_attack(mx, my, ctx)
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
				if grab_t <= 0.0 or absf(mx) > 0.55 or absf(my) > 0.55 or atk_p:
					_execute_throw(mx, my, ctx)
			elif grab_t <= 0.0:
				state = "idle" if on_ground else "air"
		"charge":
			charge_t += dt
			vel.x = move_toward(vel.x, 0.0, 1400.0 * dt)
			if not atk_h or charge_t >= 0.85:
				_release_smash(ctx)
		"attack":
			_step_attack(dt, mx, my, jump_p, ctx)
		"shield":
			vel.x = move_toward(vel.x, 0.0, 1500.0 * dt)
			shield_hp -= dt * 11.5
			if shield_hp <= 0.0:
				_trigger_shield_break(ctx)
			elif not shd_h or not on_ground:
				state = "idle" if on_ground else "air"
			elif absf(mx) > 0.62:
				# Fast Melee Roll Dodge!
				facing = -signf(mx)
				state = "dodge"
				dodge_t = 0.24
				invuln = maxf(invuln, 0.18)
				dodge_vel = Vector2(signf(mx) * 520.0, 0.0)
				_sfx(ctx, "dodge", -7.0, 1.08)
			elif my > 0.65:
				# Spot Dodge!
				state = "dodge"
				dodge_t = 0.20
				invuln = maxf(invuln, 0.16)
				dodge_vel = Vector2.ZERO
				_sfx(ctx, "dodge", -7.0, 1.25)
			elif jump_p:
				# Jump out of shield!
				squat_t = 0.055
				squat_hold = true
				state = "idle"
			elif grb_p or atk_p:
				# Shield-Grab!
				_start_grab(ctx)
		"freefall":
			# Can drift horizontally after Up-B, grab ledges, fast-fall, but cannot jump/attack until landing
			vel.x = move_toward(vel.x, mx * air_spd * 0.85, 1300.0 * dt)
			if my > 0.65 and vel.y > 0.0:
				fast_falling = true
		_:
			# Neutral controllable ground / air movement!
			if on_ground:
				fast_falling = false
				jumps_left = max_jumps
				if shd_h:
					state = "shield"
				elif grb_p:
					_start_grab(ctx)
				elif spc_p and special_cd <= 0.0:
					_start_special(mx, my, ctx)
				elif atk_p:
					_start_normal_attack(mx, my, ctx)
				elif jump_p:
					squat_t = 0.058
					squat_hold = true
				elif my > 0.62 and on_soft_plat:
					# Drop through one-way platform!
					drop_thru_t = 0.22
					on_ground = false
					on_soft_plat = false
					pos.y += 6.0
					vel.y = 140.0
					state = "air"
				elif my > 0.62:
					state = "crouch"
					vel.x = move_toward(vel.x, 0.0, 1800.0 * dt)
				else:
					if absf(mx) > 0.16:
						facing = 1.0 if mx > 0.0 else -1.0
						var target_vx := mx * run_spd
						var accel := 2600.0 if (vel.x * mx >= 0.0) else 3600.0
						vel.x = move_toward(vel.x, target_vx, accel * dt)
						state = "run"
					else:
						vel.x = move_toward(vel.x, 0.0, 1950.0 * dt)
						state = "idle"
			else:
				# Airborne control!
				if shd_p and dodge_t <= 0.0:
					# Directional Air-Dodge (and Wavedash if aimed diagonally into ground!)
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
				elif spc_p and special_cd <= 0.0:
					_start_special(mx, my, ctx)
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

	# Gravity + Stage wind + Integration + Collisions!
	var stage: Dictionary = ctx["stage"]
	var stage_t: float = float(ctx["time"])
	var g_scale := 1.0
	if str(stage.get("id", "")) == "asteroid":
		g_scale = 0.82
	if state != "dodge":
		var f_max := fall_max * (1.45 if fast_falling else 1.0)
		var g_eff := grav * g_scale * (1.35 if fast_falling else 1.0)
		if state == "hitstun":
			g_eff *= 0.72
			f_max = maxf(f_max, 900.0)
		vel.y = minf(vel.y + g_eff * dt, f_max)
	# Gentle Goober Dreamland breeze
	var wf := STAGES.wind_force(stage, stage_t)
	if absf(wf) > 1.0 and state != "ledge":
		vel.x += wf * dt

	var prev_pos := pos
	pos += vel * dt
	_resolve_stage_collisions(prev_pos, stage, stage_t, ctx)
	_check_blast_zones(stage, ctx)


func _resolve_stage_collisions(prev_pos: Vector2, stage: Dictionary, stage_t: float, ctx: Dictionary) -> void:
	var half_w := 16.0 * scale_vis
	var foot_h := 22.0 * scale_vis
	var was_ground := on_ground
	on_ground = false
	on_soft_plat = false

	# Solid stage boxes
	for s in stage["solids"]:
		var r: Rect2 = s
		# Landing on top surface
		if pos.x + half_w > r.position.x and pos.x - half_w < r.end.x:
			if vel.y >= 0.0 and prev_pos.y + foot_h <= r.position.y + 16.0 and pos.y + foot_h >= r.position.y:
				pos.y = r.position.y - foot_h
				_on_land(false, ctx)
				continue
			# Bonking underside
			if vel.y < 0.0 and prev_pos.y - 20.0 >= r.end.y - 12.0 and pos.y - 20.0 <= r.end.y:
				pos.y = r.end.y + 20.0
				vel.y = absf(vel.y) * 0.35
				continue
		# Side walls
		if pos.y + foot_h > r.position.y + 8.0 and pos.y - 18.0 < r.end.y:
			if prev_pos.x + half_w <= r.position.x + 12.0 and pos.x + half_w > r.position.x:
				pos.x = r.position.x - half_w
				vel.x = minf(0.0, vel.x)
			elif prev_pos.x - half_w >= r.end.x - 12.0 and pos.x - half_w < r.end.x:
				pos.x = r.end.x + half_w
				vel.x = maxf(0.0, vel.x)

	# One-way drop-through platforms
	if not on_ground and drop_thru_t <= 0.0 and vel.y >= 0.0 and state != "hitstun":
		for pl in stage["plats"]:
			var pr := STAGES.platform_rect(pl, stage_t)
			if pos.x + half_w * 0.75 > pr.position.x and pos.x - half_w * 0.75 < pr.end.x:
				if prev_pos.y + foot_h <= pr.position.y + 14.0 and pos.y + foot_h >= pr.position.y:
					pos.y = pr.position.y - foot_h
					_on_land(true, ctx)
					break

	# Ledge grab detection when airborne and falling/recovering!
	if not on_ground and ledge_cd <= 0.0 and state in ["air", "freefall", "attack"] and vel.y > -120.0:
		for l in STAGES.ledges_for(stage):
			var lp: Vector2 = l["pos"]
			var lside: float = float(l["side"])
			if pos.distance_to(lp + Vector2(lside * 12.0, 14.0)) < 36.0:
				# Don't snap ledge if another fighter already holds this exact ledge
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
					invuln = maxf(invuln, 0.32) # 19-frame ledge invincibility!
					hitbox_active = false
					_sfx(ctx, "grab", -7.0, 1.25)
					_vfx(ctx, "ring", lp, 0.2, Color("ffe855"), 16.0)
					break

	if was_ground and not on_ground and state in ["idle", "run", "crouch"]:
		state = "air"


func _on_land(soft: bool, ctx: Dictionary) -> void:
	var was_air := not on_ground
	on_ground = true
	on_soft_plat = soft
	fast_falling = false
	jumps_left = max_jumps
	if state == "hitstun" and vel.y > 260.0:
		# Dramatic ground bounce when spiked into stage!
		vel.y = -vel.y * 0.42
		on_ground = false
		_sfx(ctx, "hit_med", -6.0, 0.85)
		_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.25, Color.WHITE, 16.0)
		return
	vel.y = 0.0
	if state == "dodge":
		# WAVEDASH!! Air-dodging into the ground preserves slick horizontal slide!
		vel.x = dodge_vel.x * 1.12
		dodge_t = 0.0
		state = "idle"
		_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.2, Color("b8f0ff"), 14.0)
	elif state == "freefall" or (state == "attack" and move_name.begins_with("air_")):
		# Crisp landing cancel!
		hitbox_active = false
		armored = false
		state = "idle"
		if was_air:
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.16, Color.WHITE, 10.0)
	elif state == "air":
		state = "idle"
		if was_air:
			_vfx(ctx, "smoke", pos + Vector2(0.0, 20.0), 0.16, Color.WHITE, 9.0)


func _check_blast_zones(stage: Dictionary, ctx: Dictionary) -> void:
	var br: Rect2 = stage["blast"]
	if br.has_point(pos):
		return
	# BLAST ZONE KO!!
	var ko_dir := (Vector2.ZERO - pos).normalized()
	var clamp_p := Vector2(clampf(pos.x, br.position.x + 25.0, br.end.x - 25.0), clampf(pos.y, br.position.y + 25.0, br.end.y - 25.0))
	var pcol := ART.slot_color(slot, bool(ctx.get("team_mode", false)), team)
	_vfx(ctx, "ko", clamp_p, 0.72, pcol, 90.0, ko_dir)
	_sfx(ctx, "ko", -1.5, randf_range(0.92, 1.08))
	ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 18.0)

	falls += 1
	stocks = max(0, stocks - 1)
	if last_hit_by >= 0 and last_hit_by != slot:
		for other in ctx["fighters"]:
			if other.slot == last_hit_by:
				other.kos += 1
				break
	state = "ko"
	hitbox_active = false
	grab_victim = null
	grab_holder = null
	ko_timer = 1.15


# ========================== ATTACKS & SPECIALS ==========================

func _start_normal_attack(mx: float, my: float, ctx: Dictionary) -> void:
	if absf(mx) > 0.25:
		facing = 1.0 if mx > 0.0 else -1.0
	# Hold-chargeable Smashes when pressing a strong direction!
	if absf(mx) > 0.65:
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

	# Fast Tilts & Jab!
	var rng_reach := 38.0 if arch == "swordie" else 30.0
	if my < -0.35:
		_begin_move("utilt", "up", 0.26, 0.05, 0.16, 8.0, 195.0, 0.92, 82.0, Vector2(10.0 * facing, -30.0), rng_reach, false, false)
	elif my > 0.35:
		_begin_move("dtilt", "down", 0.24, 0.05, 0.15, 7.5, 165.0, 0.85, 34.0, Vector2(26.0 * facing, 14.0), rng_reach * 0.92, false, false)
	else:
		_begin_move("jab", "fwd", 0.20, 0.04, 0.12, 5.5, 115.0, 0.62, 48.0, Vector2(28.0 * facing, 0.0), rng_reach * 0.88, false, false)
	_sfx(ctx, "dodge", -11.0, 1.35)


func _release_smash(ctx: Dictionary) -> void:
	var c_bonus := 1.0 + clampf(charge_t, 0.0, 0.85) * 0.45
	var reach := 46.0 if arch == "swordie" else (42.0 if arch == "heavy" else 36.0)
	match charge_kind:
		"usmash":
			_begin_move("usmash", "up", 0.40, 0.07, 0.20, 15.0 * c_bonus, 235.0, 1.18 * c_bonus, 84.0, Vector2(8.0 * facing, -34.0), reach, false, c_bonus > 1.12)
		"dsmash":
			_begin_move("dsmash", "down", 0.38, 0.06, 0.20, 13.5 * c_bonus, 215.0, 1.12 * c_bonus, 28.0, Vector2(0.0, 12.0), reach * 1.22, false, c_bonus > 1.12)
		_:
			_begin_move("fsmash", "fwd", 0.42, 0.08, 0.22, 16.5 * c_bonus, 245.0, 1.24 * c_bonus, 38.0, Vector2(36.0 * facing, -2.0), reach, false, c_bonus > 1.12)
	charge_t = 0.0
	_sfx(ctx, "dodge", -8.0, 0.85)


func _start_aerial(mx: float, my: float, ctx: Dictionary) -> void:
	var reach := 42.0 if arch == "swordie" else 33.0
	if my > 0.52:
		# D-AIR METEOR SPIKE!!
		_begin_move("air_dair", "down", 0.36, 0.07, 0.20, 13.0, 195.0, 1.14, -82.0, Vector2(4.0 * facing, 32.0), reach, true, true)
	elif my < -0.52:
		# U-AIR Juggler!
		_begin_move("air_uair", "up", 0.30, 0.05, 0.17, 10.5, 200.0, 1.04, 86.0, Vector2(4.0 * facing, -32.0), reach, false, false)
	elif absf(mx) > 0.38 and signf(mx) != facing:
		# B-AIR Wall of Pain!
		var b_kb := 1.24 if arch == "puff" else 1.12
		_begin_move("air_bair", "back", 0.32, 0.06, 0.18, 12.5, 225.0, b_kb, 34.0, Vector2(-34.0 * facing, 0.0), reach, false, true)
	elif absf(mx) > 0.38:
		# F-AIR Knee / Sword Fair!
		var sweet := arch in ["speedster", "swordie", "brawler"]
		_begin_move("air_fair", "fwd", 0.32, 0.06, 0.18, 13.5 if sweet else 10.5, 225.0 if sweet else 190.0, 1.18 if sweet else 0.98, 38.0, Vector2(34.0 * facing, 2.0), reach, false, sweet)
	else:
		# N-AIR Fast Lingering Sex-Kick!
		_begin_move("air_nair", "fwd", 0.28, 0.04, 0.22, 9.0, 165.0, 0.88, 46.0, Vector2(0.0, 2.0), reach * 1.12, false, false)
	_sfx(ctx, "dodge", -10.0, 1.2)


func _start_grab(ctx: Dictionary) -> void:
	state = "grab"
	grab_t = 0.24
	grab_victim = null
	_sfx(ctx, "dodge", -10.0, 1.4)
	# Check immediate grab box in front!
	var reach := 64.0 if str(data.get("name", "")).begins_with("Marf") else 48.0
	var gpos := pos + Vector2(facing * (reach * 0.55), 0.0)
	var team_mode: bool = bool(ctx.get("team_mode", false))
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "ledge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if other.pos.distance_to(gpos) < reach:
			grab_victim = other
			grab_t = 0.34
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
		ang = 86.0
		bkb = 235.0
		kbg = 1.05
	elif my > 0.45:
		ang = 68.0
		bkb = 195.0
		kbg = 0.72 # Combo D-throw!
	elif mx * facing < -0.45:
		dir_x = -facing
		facing = dir_x
		ang = 36.0
		bkb = 255.0
		kbg = 1.18 # Kill Back-Throw!
	v.grab_holder = null
	v.apply_hit(self, 9.0 * dmg_mul, bkb, kbg, ang, dir_x, false, false, ctx)


func _start_special(mx: float, my: float, ctx: Dictionary) -> void:
	if absf(mx) > 0.25:
		facing = 1.0 if mx > 0.0 else -1.0

	# UP-B RECOVERY (Every archetype recovers cleanly into freefall!)
	if my < -0.52:
		var up_v := -jump_v * 1.32
		var side_v := clampf(mx, -1.0, 1.0) * 340.0
		if arch == "mage" or arch == "trickster":
			# Snappy Blink / Quick-Zip Teleport!
			var dir := Vector2(mx, my).normalized() if Vector2(mx, my).length() > 0.2 else Vector2.UP
			_vfx(ctx, "ring", pos, 0.28, Color("84f0ff"), 28.0)
			pos += dir * 145.0
			vel = dir * 240.0
			_begin_move("up_b", "up", 0.30, 0.02, 0.16, 11.0, 210.0, 1.02, 76.0, Vector2.ZERO, 44.0, false, false)
		else:
			vel = Vector2(side_v, up_v)
			on_ground = false
			on_soft_plat = false
			_begin_move("up_b", "up", 0.36, 0.04, 0.28, 12.0, 215.0, 1.06, 78.0, Vector2(6.0 * facing, -16.0), 38.0, false, true)
		_sfx(ctx, "djump", -4.0, 1.18)
		_vfx(ctx, "hit", pos, 0.28, Color("ffbe42"), 30.0)
		return

	# DOWN-B SIGNATURE (Shine, Rest, Counter, Bomb, Thunder, Anvil!)
	if my > 0.52:
		match arch:
			"spacie":
				# FRAME-1 MELEE SHINE (Reflector + Spike/Semi-spike + Jump-Cancelable!!)
				reflect_t = 0.24
				vel *= 0.2
				_begin_move("down_b_shine", "down", 0.22, 0.01, 0.12, 6.5, 235.0, 0.45, -18.0, Vector2.ZERO, 36.0, false, true)
				_sfx(ctx, "shine", -4.0, 1.0)
				_vfx(ctx, "ring", pos, 0.24, Color("6cf2ff"), 36.0)
			"puff":
				# JIGGLYPUFF REST!! Tiny hitbox, nuclear kill power, long sleep!
				_begin_move("down_b_rest", "down", 1.15, 0.02, 0.10, 26.0, 320.0, 1.95, 76.0, Vector2.ZERO, 26.0, false, true)
				_sfx(ctx, "shine", -3.0, 0.68)
				_vfx(ctx, "ring", pos, 0.35, Color("ff8ce0"), 34.0)
			"swordie", "brawler", "mage":
				# Counter / Reflector Stance!
				counter_t = 0.38
				reflect_t = 0.38
				_begin_move("down_b_counter", "down", 0.44, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false)
				_sfx(ctx, "shine", -5.0, 1.25)
			"trickster":
				# SKY THUNDER BOLT!!
				_spawn_proj(ctx, "thunder", pos + Vector2(0.0, -24.0), Vector2.ZERO, 16.0, 240.0, 1.26, 78.0, 40.0, 0.24, Color("64e8ff"))
				_begin_move("down_b_thunder", "down", 0.42, 0.06, 0.20, 14.0, 220.0, 1.15, 75.0, Vector2(0.0, -10.0), 42.0, false, true)
				_sfx(ctx, "hit_spike", -5.0, 1.35)
			"zoner", "heavy":
				# Drop Explosive Power Bomb!
				_spawn_proj(ctx, "bomb", pos + Vector2(facing * 18.0, 6.0), Vector2(facing * 165.0, -180.0), 14.0, 225.0, 1.15, 65.0, 18.0, 1.45, Color("ff8c2e"))
				_begin_move("down_b_bomb", "down", 0.30, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false)
				_sfx(ctx, "grab", -5.0, 0.78)
			_:
				# Meteor Ground-Pound / Anvil / Belly-Flop Slam!
				vel = Vector2(facing * 45.0, 660.0)
				armored = (arch == "heavy" or arch == "wildcard")
				_begin_move("down_b_slam", "down", 0.44, 0.06, 0.36, 15.0, 240.0, 1.22, 62.0, Vector2(0.0, 22.0), 44.0, true, true)
				_sfx(ctx, "dodge", -5.0, 0.72)
		special_cd = 0.28
		return

	# SIDE-B BURST LUNGE / REFLECT CAPE / DASH!
	if absf(mx) > 0.45:
		var spd := 660.0 if arch in ["spacie", "speedster", "trickster"] else 510.0
		vel = Vector2(facing * spd, -75.0 if not on_ground else 0.0)
		armored = (arch == "heavy")
		if arch == "plumber":
			reflect_t = 0.24
		_begin_move("side_b", "fwd", 0.34, 0.05, 0.24, 12.5, 220.0, 1.08, 42.0, Vector2(22.0 * facing, 0.0), 38.0, false, arch == "speedster")
		_sfx(ctx, "dodge", -5.0, 0.95)
		_vfx(ctx, "smoke", pos, 0.24, Color.WHITE, 14.0)
		special_cd = 0.35
		return

	# NEUTRAL-B PROJECTILE!
	var col: Color = data.get("col2", Color("5ce8ff"))
	match arch:
		"spacie":
			_spawn_proj(ctx, "laser", pos + Vector2(facing * 26.0, -4.0), Vector2(facing * 920.0, 0.0), 3.8, 35.0, 0.15, 45.0, 10.0, 0.65, Color("ff4448"))
			_sfx(ctx, "laser", -6.0, 1.25)
			_begin_move("neu_b", "fwd", 0.18, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false)
		"swordie":
			_spawn_proj(ctx, "wave", pos + Vector2(facing * 30.0, 0.0), Vector2(facing * 620.0, 0.0), 9.5, 180.0, 0.85, 45.0, 22.0, 0.65, col.lightened(0.2))
			_sfx(ctx, "dodge", -5.0, 1.15)
			_begin_move("neu_b", "fwd", 0.30, 0.05, 0.16, 10.0, 195.0, 0.95, 44.0, Vector2(30.0 * facing, 0.0), 38.0, false, false)
		"zoner", "heavy":
			_spawn_proj(ctx, "orb", pos + Vector2(facing * 28.0, -2.0), Vector2(facing * 680.0, 0.0), 13.5, 225.0, 1.12, 40.0, 18.0, 1.1, Color("5ce8ff") if arch == "zoner" else Color("ff7828"))
			_sfx(ctx, "laser", -4.0, 0.72)
			_begin_move("neu_b", "fwd", 0.36, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false)
		"creature", "wildcard":
			_spawn_proj(ctx, "arc", pos + Vector2(facing * 22.0, -10.0), Vector2(facing * 420.0, -340.0), 10.5, 190.0, 0.95, 50.0, 15.0, 1.35, col)
			_sfx(ctx, "jump", -6.0, 1.35)
			_begin_move("neu_b", "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false)
		_:
			_spawn_proj(ctx, "orb", pos + Vector2(facing * 26.0, -2.0), Vector2(facing * 560.0, 0.0), 8.5, 165.0, 0.82, 46.0, 14.0, 1.05, col.lightened(0.15))
			_sfx(ctx, "laser", -6.0, 1.02)
			_begin_move("neu_b", "fwd", 0.28, 0.99, 0.99, 0.0, 0.0, 0.0, 45.0, Vector2.ZERO, 0.0, false, false)
	special_cd = 0.24


func _begin_move(mname: String, mdir: String, dur: float, st: float, en: float, dmg: float, bkb: float, kbg: float, ang: float, off: Vector2, rad: float, meteor: bool, sweet: bool) -> void:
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
	hitbox_active = false
	move_hit_ids.clear()


func _step_attack(dt: float, mx: float, _my: float, jump_p: bool, ctx: Dictionary) -> void:
	move_t += dt
	# Jump-cancelable Frame-1 Melee Shine!!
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

	# Air drift during aerials
	if not on_ground and move_name.begins_with("air_"):
		vel.x = move_toward(vel.x, mx * air_spd, 1200.0 * dt)
	elif on_ground and move_name != "side_b":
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
	var team_mode: bool = bool(ctx.get("team_mode", false))
	for other in ctx["fighters"]:
		if other == self or other.state in ["ko", "dodge", "held"] or other.invuln > 0.0:
			continue
		if team_mode and other.team == team:
			continue
		if move_hit_ids.has(other.slot):
			continue
		var dist := hb_pos.distance_to(other.pos)
		if dist <= hitbox_rad + 20.0 * other.scale_vis:
			move_hit_ids.append(other.slot)
			var dir_x := -facing if move_dir == "back" else facing
			if absf(other.pos.x - pos.x) > 6.0 and move_dir in ["up", "down"] and not hitbox_meteor:
				dir_x = signf(other.pos.x - pos.x)
			# Swordie tipper sweetspot bonus!
			var d_final := move_dmg
			var kb_final := move_kbg
			var sw := hitbox_sweet
			if arch == "swordie" and dist > hitbox_rad * 0.65:
				d_final *= 1.28
				kb_final *= 1.24
				sw = true
			other.apply_hit(self, d_final, move_bkb, kb_final, move_angle, dir_x, hitbox_meteor, sw, ctx)


func apply_hit(attacker: RefCounted, dmg: float, bkb: float, kbg: float, angle_deg: float, dir_x: float, meteor: bool, sweet: bool, ctx: Dictionary) -> void:
	# Counter stance triggers instant counter-slash!
	if counter_t > 0.0 and attacker != null and attacker != self:
		counter_t = 0.0
		invuln = maxf(invuln, 0.35)
		facing = signf(attacker.pos.x - pos.x) if absf(attacker.pos.x - pos.x) > 2.0 else -dir_x
		_vfx(ctx, "hit", pos, 0.35, Color("72f2ff"), 44.0)
		_vfx(ctx, "text", pos + Vector2(-45.0, -34.0), 0.65, Color("72f2ff"), 16.0, Vector2.UP, "COUNTER!")
		_sfx(ctx, "shine", -2.0, 1.15)
		attacker.apply_hit(self, clampf(dmg * 1.4, 12.0, 26.0), 255.0, 1.25, 42.0, facing, false, true, ctx)
		return

	# Shield block!
	if state == "shield" and shield_hp > 0.0:
		shield_hp -= dmg * 2.4 + 6.0
		vel.x += dir_x * (120.0 + dmg * 8.0)
		hitstop_t = 0.055
		_sfx(ctx, "shield_hit", -5.0, 1.0)
		_vfx(ctx, "ring", pos, 0.18, Color("84d8ff"), 32.0)
		if shield_hp <= 0.0:
			_trigger_shield_break(ctx)
		return

	# Super-armor takes damage but resists launch!
	if armored and dmg < 18.0:
		percent = minf(999.0, percent + dmg)
		hit_flash = 0.10
		if attacker != null:
			attacker.dmg_dealt += dmg
		_sfx(ctx, "hit_light", -5.0, 0.72)
		_vfx(ctx, "hit", pos, 0.20, Color("ffe866"), 22.0)
		return

	percent = minf(999.0, percent + dmg)
	if attacker != null:
		last_hit_by = attacker.slot
		last_hit_t = 5.5
		attacker.dmg_dealt += dmg

	# Authentic Super Smash Bros. nonlinear knockback!
	var kb_raw := (((percent + dmg) * (dmg + 4.0) / 14.5) + 1.4) * (200.0 / (weight + 100.0)) * kbg + bkb
	var kb_speed := clampf(kb_raw * 1.38, 120.0, 1480.0)
	var rad := deg_to_rad(angle_deg)
	var vx := cos(rad) * kb_speed * (1.0 if dir_x >= 0.0 else -1.0)
	var vy := -sin(rad) * kb_speed
	if meteor:
		vx = cos(deg_to_rad(78.0)) * kb_speed * 0.45 * (1.0 if dir_x >= 0.0 else -1.0)
		vy = absf(sin(deg_to_rad(78.0)) * kb_speed)

	vel = Vector2(vx, vy)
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

	var freeze := clampf(0.035 + dmg * 0.0045 + (0.045 if sweet or meteor else 0.0), 0.04, 0.16)
	hitstop_t = freeze
	if attacker != null:
		attacker.hitstop_t = maxf(attacker.hitstop_t, freeze * 0.75)
	hitstun_t = clampf(kb_speed * 0.00072, 0.14, 0.92)
	hit_flash = 0.14
	state = "hitstun"

	# Crisp hit audio, sparks & screen shake!
	if meteor:
		_sfx(ctx, "hit_spike", -2.5, 1.0)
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
		_sfx(ctx, "hit_light", -6.0, randf_range(0.95, 1.12))
		_vfx(ctx, "hit", pos, 0.18, Color.WHITE, 20.0)


func _trigger_shield_break(ctx: Dictionary) -> void:
	shield_hp = 0.0
	state = "dizzy"
	hitstun_t = 2.6
	vel = Vector2(0.0, -480.0)
	on_ground = false
	_sfx(ctx, "shield_break", -2.0, 1.0)
	_vfx(ctx, "hit", pos, 0.42, Color("72e8ff"), 48.0)
	_vfx(ctx, "text", pos + Vector2(-58.0, -34.0), 0.9, Color("ff5c5c"), 16.0, Vector2.UP, "SHIELD BREAK!")
	ctx["shake"] = maxf(float(ctx.get("shake", 0.0)), 12.0)


func _spawn_proj(ctx: Dictionary, kind: String, p_pos: Vector2, p_vel: Vector2, dmg: float, bkb: float, kbg: float, ang: float, rad: float, life: float, col: Color) -> void:
	var projs: Array = ctx["projs"]
	projs.append({
		"owner": slot,
		"team": team,
		"kind": kind,
		"pos": p_pos,
		"vel": p_vel,
		"dmg": dmg * dmg_mul,
		"bkb": bkb,
		"kbg": kbg * kb_mul,
		"ang": ang,
		"rad": rad,
		"life": life,
		"col": col,
	})


func _sfx(ctx: Dictionary, id: String, vol: float = -4.0, pitch: float = 1.0) -> void:
	var au = ctx.get("audio")
	if au != null and au.has_method("play_sfx"):
		au.play_sfx(id, vol, pitch)


func _vfx(ctx: Dictionary, kind: String, p: Vector2, dur: float, col: Color, rad: float = 24.0, dir: Vector2 = Vector2.UP, txt: String = "") -> void:
	var vfxs: Array = ctx["vfx"]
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

	# 1. PRIORITY ONE: Smart Melee Recovery whenever offstage or falling below main deck!
	var off_left := pos.x < main_r.position.x + 12.0
	var off_right := pos.x > main_r.end.x - 12.0
	if not on_ground and (off_left or off_right or pos.y > main_r.position.y + 20.0):
		var home_x := main_r.position.x + 40.0 if off_left else (main_r.end.x - 40.0 if off_right else 0.0)
		var dx_h := home_x - pos.x
		out["mx"] = clampf(dx_h / 70.0, -1.0, 1.0)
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

	# If hanging on ledge, climb or jump back in
	if state == "ledge":
		out["jump_p"] = randf() < 0.5
		out["atk_p"] = not bool(out["jump_p"])
		return out

	# 2. Pick nearest valid living opponent (respecting Team Mode!)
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

	# Release smash charge quickly when target is in range
	if state == "charge":
		out["atk_h"] = (charge_t < 0.24 and adx > 70.0)
		return out

	# Throw opponent if holding them!
	if state == "grab" and grab_victim != null:
		out["mx"] = 1.0 if pos.x > 0.0 else -1.0
		if target.percent < 55.0:
			out["my"] = -1.0
		return out

	# Shield defensive reflex when target swings close by
	if ai_want_shield > 0.0:
		ai_want_shield -= dt
		out["shd_h"] = true
		return out
	if on_ground and adx < 78.0 and ady < 48.0 and target.state == "attack" and randf() < aggro * 0.22:
		ai_want_shield = 0.22
		out["shd_h"] = true
		return out

	# Move toward target (with smart stage safety)
	if adx > 52.0:
		out["mx"] = signf(diff.x)
	elif adx < 28.0:
		out["mx"] = signf(diff.x) * ai_strife * 0.45

	# Jump up to reach target on higher platform or juggle
	if diff.y < -65.0 and adx < 220.0 and randf() < 0.14 * aggro + 0.04:
		out["jump_p"] = true
		out["jump_h"] = true
	# Drop down through soft platform if target is below
	elif on_soft_plat and diff.y > 68.0 and randf() < 0.18:
		out["my"] = 1.0

	# Combat decision!
	if adx < 82.0 and ady < 64.0:
		if randf() < aggro * 0.32 + 0.06:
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
				if target.percent > 80.0 and randf() < 0.55:
					# Go for Smash finisher!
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
		# Zoning projectile or burst side-B!
		if randf() < aggro * 0.06:
			out["mx"] = signf(diff.x) * (0.85 if randf() < 0.35 else 0.0)
			out["spc_p"] = true

	return out
