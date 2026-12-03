extends Node3D
## Old Rudder, the grumpy talking boat. Sail up/down, steer, bump into land,
## go ashore wherever there's a beach.

const Toon = preload("res://scripts/toon.gd")
const Model = preload("res://scripts/boat_model.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Fx = preload("res://scripts/fx.gd")

var speed := 0.0
var sail_up := false
var occupied := false
var unlocked := false
var interact_radius := 7.5
var on_talk: Callable
var sail_node: Node3D
var seat: Node3D
var face: Node3D
var t := 0.0
var shore_point = null
var shore_check := 0.0
var grumble_cd := 0.0
var wake_t := 0.0
var turn_rate := 0.0
var straight_t := 0.0
var boost := 0.0
var horse: Node3D = null        # a horse standing on the deck (horse.gd)
## Sailing vs the wind (Game.wind_dir): x1.30 running with it, x1.15 on a
## crosswind, x1.00 beating straight into it. Smooth in between.
var wind_mult := 1.0
# model parts (boat_model.gd) and the smoothed sail shape fed to its shader
var sail_mat: ShaderMaterial
var rudder: Node3D
var thwart: Node3D
var canvas: Node3D
var lantern_mat: StandardMaterial3D
var lantern_light: OmniLight3D
var pennant_mat: ShaderMaterial
var sail_belly := 0.0
var sail_luff := 0.0
var sail_side := 0.0
var sail_furl := 1.0
# riding the swell (_ride_waves): smoothed heave / pitch / roll and their rates
var wave_y := 0.0
var wave_vy := 0.0
var wave_pitch := 0.0
var wave_pitch_v := 0.0
var wave_roll := 0.0
var wave_roll_v := 0.0
var heel := 0.0                 # lean into turns
var slam_cd := 0.0
var _wave_last := Vector2(1e9, 1e9)
# boat jump agent: hops (boat_jump.gd). air_height = metres above the swell (camera hint)
var hop: Node
var air_height := 0.0
var hop_blocked := false        # set true to forbid hops (anything that needs a flat boat)

const BUMP_LINES := [
	"Old Rudder: OW. That's LAND, Wren. Boats go on WATER.",
	"Old Rudder: My paint! My beautiful paint!",
	"Old Rudder: Do you steer with your elbows?",
	"Old Rudder: I've had barnacles with better aim.",
]
const EDGE_LINES := [
	"Old Rudder: Nope. Nothing out there but fog and regret. And something BIG. Turn around.",
	"Old Rudder: The edge of the chart! Here be... a very large grumpy something. Go back.",
]


func _ready() -> void:
	add_to_group("interactable")
	_build()
	Game.boat = self
	hop = preload("res://scripts/boat_jump.gd").new()
	hop.name = "BoatJump"
	hop.boat = self
	add_child(hop)
	var whistle: Node3D = preload("res://scripts/boat_whistle.gd").new()
	whistle.name = "BoatWhistle"
	whistle.boat = self
	add_child.call_deferred(whistle)   # top_level, so it follows Wren, not the boat
	var autoboard: Node = preload("res://scripts/boat_autoboard.gd").new()
	autoboard.name = "BoatAutoBoard"
	autoboard.boat = self
	add_child.call_deferred(autoboard)  # jumping onto the hull boards Old Rudder
	_attach_ship_upgrades()



# ------------------------------------------------------------------ ship upgrades (naval yard agent)
## Naval Yard upgrades (ship_upgrades.gd): bolt-on parts + gadgets as a child node.
func _attach_ship_upgrades() -> void:
	(func() -> void: preload("res://scripts/ship_upgrades.gd").ensure(self)).call_deferred()


## Swift Canvas speed bonus (1.0 without it).
func upgrade_speed_mult() -> float:
	return preload("res://scripts/ship_upgrades.gd").speed_mult()


## The deluxe model lives in boat_model.gd (lofted hull, shader sail, rigging,
## figurehead, lantern, rudder). We keep handles on the parts that move.
func _build() -> void:
	var parts: Dictionary = Model.build(self)
	sail_node = parts["sail_node"]
	sail_mat = parts["sail_mat"]
	face = parts["face"]
	seat = parts["seat"]
	rudder = parts["rudder"]
	thwart = parts["thwart"]
	canvas = parts["canvas"]
	lantern_mat = parts["lantern_mat"]
	lantern_light = parts["lantern_light"]
	pennant_mat = parts["pennant_mat"]


## Rudder follows the helm, the aft thwart makes room for a horse, the stern
## lantern glows after dusk.
func _model_tick(delta: float) -> void:
	rudder.rotation.y = lerpf(rudder.rotation.y, clampf(-turn_rate * 0.55, -0.6, 0.6), 1.0 - exp(-8.0 * delta))
	thwart.visible = horse == null
	pennant_mat.set_shader_parameter("wind", Vector3(Game.wind_dir.x, Game.wind_dir.y, Game.wind_strength))
	var hr := 12.0
	if Game.main and "time_of_day" in Game.main:
		hr = float(Game.main.time_of_day)
	var nk := 0.0
	if hr > 12.0:
		nk = clampf((hr - 18.6) / 1.0, 0.0, 1.0)
	else:
		nk = clampf((6.2 - hr) / 1.0, 0.0, 1.0)
	lantern_mat.emission_energy_multiplier = 3.5 * nk
	lantern_mat.albedo_color = Color("6a5a40").lerp(Color("ffe2a0"), nk)
	lantern_light.visible = nk > 0.02
	lantern_light.light_energy = 2.4 * nk * (0.92 + 0.08 * sin(t * 11.0) * sin(t * 7.3))


func get_prompt() -> String:
	return "Board Old Rudder" if unlocked else "Talk"


func can_interact() -> bool:
	return not occupied


func interact() -> void:
	if unlocked:
		board()
	elif on_talk.is_valid():
		Sfx.npc_greet("Old Rudder")
		on_talk.call()


func board() -> void:
	occupied = true
	Game.player.enter_boat(self)
	if not Game.flag("boat_hint"):
		Game.set_flag("boat_hint")
		Game.set_flag("boat_hop_hint")
		Game.hud.toast(Game.fmt("{roll} sail up/down   {jump} hop!   {move} steer   {aim} aim the bow   {interact} go ashore"), 6.0)
	elif not Game.flag("boat_hop_hint"):
		# older saves: the sail moved off {jump}, so say so once
		Game.set_flag("boat_hop_hint")
		Game.hud.toast(Game.fmt("New! {roll} raises and lowers the sail. {jump} makes Old Rudder HOP: tap again as he lands for a triple hop!"), 6.0)


func disembark() -> void:
	if shore_point == null:
		return
	var p: Vector3 = shore_point
	hop.cancel()
	occupied = false
	sail_up = false
	Game.player.exit_boat(p + Vector3(0, 0.4, 0))
	# the first-boarding sailing hint is moot once ashore: don't leave it hanging
	if Game.hud != null and str(Game.hud.toast_label.text).contains("go ashore"):
		Game.hud.toast("", 0.0)
	if horse != null and is_instance_valid(horse):
		var h := horse
		horse = null
		h.go_ashore(p, Game.player)
	horse = null


const HORSE_LINES := [
	"Old Rudder: Hooves. On my varnish. AGAIN.",
	"Old Rudder: If that horse sneezes on my sail I'm turning this trip around.",
	"Old Rudder: I can feel it standing there. Judging me.",
	"Old Rudder: Mind the mast, horse. MIND THE MAST.",
]


## Wren rides a horse up onto the deck (horse.gd calls this for "Ride aboard").
func board_horse(h: Node3D, silent: bool = false) -> void:
	h.go_aboard(self)
	horse = h
	if not occupied:
		board()
	if silent:
		return
	if not Game.flag("horse_boat_grumble"):
		Game.set_flag("horse_boat_grumble")
		Game.say([
			["Old Rudder", "WHOA. Whoa whoa WHOA. What is THAT clomping onto my deck?!"],
			["Old Rudder", "A HORSE?! Wren, I am a BOAT. Not a barn! Not a ferry! My planks are CREAKING!"],
			["Old Rudder", "Fine. FINE. But we're going slower, and I am NOT cleaning up after it."],
		])
	else:
		Game.hud.toast(HORSE_LINES.pick_random())


func _physics_process(delta: float) -> void:
	t += delta
	grumble_cd -= delta
	_ride_waves(delta)
	var steer := 0.0
	var throttle := 0.0
	if occupied and Game.can_act():
		# {jump} hops (boat_jump.gd); {roll} (Circle / Ctrl) raises and lowers the sail
		hop.handle_input(delta)
		if hop.sail_pressed(delta):
			sail_up = not sail_up
			Sfx.play("sail", 0.08, 0.0 if sail_up else -4.0)
		if not Game.player.aiming and not Game.player.telescope:
			steer = Input.get_axis("move_right", "move_left")
			throttle = Input.get_axis("move_back", "move_forward")
	var max_spd := (16.0 + Game.sail_level * 5.0) * upgrade_speed_mult()
	if horse != null:
		max_spd *= 0.85   # carrying a horse
	# tailwind: holding a straight course under sail builds up a speed boost
	if sail_up and absf(steer) < 0.25 and throttle > -0.5 and speed > max_spd * 0.8:
		straight_t += delta
	else:
		straight_t = maxf(0.0, straight_t - delta * (3.0 if absf(steer) > 0.6 else 1.5))
	var was_boost := boost > 0.5
	boost = clampf((straight_t - 1.5) / 2.5, 0.0, 1.0)
	if boost > 0.5 and not was_boost and occupied:
		Sfx.play("sail", 0.05, -6.0)
	var hd := Vector2(sin(rotation.y), cos(rotation.y))
	wind_mult = wind_factor(hd)
	var target := 0.0
	if occupied:
		target = max_spd * wind_mult * (1.0 + 0.35 * boost) if sail_up else throttle * 5.0
	if sail_up and throttle < -0.5:
		target = max_spd * 0.5 * wind_mult
	speed = move_toward(speed, target, (5.0 if target > speed else 9.0) * delta)
	# smoothed steering: rudder eases in/out instead of snapping
	var want_turn := steer * (1.7 - minf(absf(speed), 24.0) / 40.0)
	turn_rate = lerpf(turn_rate, want_turn, 1.0 - exp(-5.0 * delta))
	rotation.y += turn_rate * delta
	var calm := 1.0 - clampf(Ocean.amp * Ocean.ready_k / 0.4, 0.0, 0.7)   # the swell takes over the idle rock
	heel = lerpf(heel, -turn_rate * 0.09 * clampf(speed / 10.0, 0.0, 1.0) + sin(t * 1.1) * 0.035 * calm, 1.0 - exp(-4.0 * delta))
	rotation.z = heel + wave_roll
	rotation.x = sin(t * 0.9) * 0.025 * calm - clampf(speed / max_spd, 0.0, 1.0) * 0.04 + wave_pitch
	hop.physics(delta)   # boat_jump.gd: hop height, flips, squash & stretch on top of the swell
	var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
	if absf(speed) > 0.01:
		var np := position + fwd * speed * delta
		if _land_at(np + fwd * (4.6 if speed > 0.0 else -3.6)) or _land_at(np + fwd * signf(speed) * 2.2 + fwd.cross(Vector3.UP) * 1.55) or _land_at(np + fwd * signf(speed) * 2.2 - fwd.cross(Vector3.UP) * 1.55):
			if occupied and absf(speed) > 2.0:
				Game.rumble(0.6, clampf(absf(speed) / 14.0, 0.2, 0.9), 0.22)
			if absf(speed) > 6.0 and grumble_cd <= 0.0 and occupied:
				Game.hud.toast(BUMP_LINES.pick_random())
				grumble_cd = 6.0
			speed = hop.bump_speed(speed)   # 0, or a boing back off the land mid-hop
			straight_t = 0.0
		else:
			position.x = np.x
			position.z = np.z
	# No invisible wall at the chart's edge any more: past it, Grumbletide
	# (leviathan_edge.gd) tosses us back. This far clamp is only a failsafe.
	var lim := Game.CELL * 2.5 + 160.0
	# northfront agent: the secret northern row (x -480..480, z -1120..-800) once open
	var north := Game.flag("north_front_open") and absf(position.x) < Game.CELL * 1.5 + 160.0
	var zlo := -(Game.CELL * 3.5 + 160.0) if north else -lim
	var zhi := lim + Game.SOUTH   # the southern sea grid (chart rows 6-10)
	if absf(position.x) > lim or position.z > zhi or position.z < zlo:
		position.x = clampf(position.x, -lim, lim)
		position.z = clampf(position.z, zlo, zhi)
		speed *= 0.5
	var warn := Game.CELL * 2.5 - 12.0
	var edgy := absf(position.x) > warn or position.z < -warn or position.z > warn + Game.SOUTH
	if north and position.z < 0.0 and absf(position.x) < Game.CELL * 1.5:
		edgy = absf(position.x) > warn or absf(position.x) > Game.CELL * 1.5 - 12.0 and position.z < -Game.CELL * 2.5 or position.z < -(Game.CELL * 3.5 - 12.0)
	if occupied and grumble_cd <= 0.0 and edgy:
		Game.hud.toast(EDGE_LINES.pick_random())
		grumble_cd = 9.0
	sail_furl = lerpf(sail_furl, 0.0 if sail_up else 1.0, 1.0 - exp(-5.0 * delta))
	canvas.scale.y = lerpf(1.0, 0.16, sail_furl)
	_sail_wind(delta)
	canvas.rotation.x += hop.sail_flip   # third hop: the sail flips right over the yard
	_model_tick(delta)
	face.rotation.z = sin(t * 2.0) * 0.05 if occupied else 0.0
	if occupied:
		shore_check -= delta
		if shore_check <= 0.0:
			shore_check = 0.25
			shore_point = _find_shore() if absf(speed) < 9.0 and not hop.airborne else null
	if horse != null and is_instance_valid(horse):
		horse.on_deck_tick(delta)


## Speed multiplier for a heading (unit XZ vector) under the current wind.
static func wind_factor(heading: Vector2) -> float:
	var c := clampf(heading.normalized().dot(Game.wind_dir.normalized()), -1.0, 1.0)
	return 1.0 + 0.15 * (1.0 + c)


## The sail swings its yard round to catch the wind, bellies out downwind and
## goes slack (flapping) when Old Rudder points into it.
func _sail_wind(delta: float) -> void:
	var w3 := Vector3(Game.wind_dir.x, 0.0, Game.wind_dir.y)
	var wl: Vector3 = global_basis.inverse() * w3
	wl.y = 0.0
	var st := clampf(Game.wind_strength, 0.0, 1.0)
	var k := 1.0 - exp(-3.0 * delta)
	if not sail_up:
		sail_node.rotation.y = lerpf(sail_node.rotation.y, 0.0, k)
		sail_node.rotation.x = lerpf(sail_node.rotation.x, 0.0, k)
		_sail_shape(0.0, 0.0, 0.0, st, delta)
		return
	var along := wl.z          # +1 wind from astern, -1 head-on
	var yaw := clampf(atan2(wl.x, absf(along) + 0.05), -0.9, 0.9)
	# canvas shape for the shader: full and drawing, or slack and flogging
	var ws: Vector3 = Basis(Vector3.UP, sail_node.rotation.y).inverse() * wl
	var full := clampf((0.5 + 0.35 * maxf(along, 0.0) + 0.2 * absf(wl.x)) * (0.55 + 0.6 * st), 0.0, 1.0)
	var lf := clampf((-along - 0.3) / 0.35, 0.0, 1.0)
	_sail_shape(full * (1.0 - lf), lf, clampf(ws.x * 2.0, -1.0, 1.0), st, delta)
	var rx := 0.0
	if along > -0.3:
		# full sail: the bottom bellies forward (downwind)
		rx = -(0.12 + 0.3 * maxf(along, 0.0) + 0.12 * absf(wl.x)) * (0.4 + st)
	else:
		# into the wind: slack canvas flapping back against the mast
		yaw *= 0.3
		rx = 0.12 + sin(t * 9.0) * 0.07 * (-along) * (0.5 + st)
	rx += sin(t * (2.0 + 6.0 * st)) * 0.02 * st
	sail_node.rotation.y = lerp_angle(sail_node.rotation.y, yaw, k)
	sail_node.rotation.x = lerpf(sail_node.rotation.x, rx, 1.0 - exp(-6.0 * delta))


func _sail_shape(full: float, lf: float, side: float, st: float, delta: float) -> void:
	var k := 1.0 - exp(-2.5 * delta)
	sail_belly = lerpf(sail_belly, full, k)
	sail_luff = lerpf(sail_luff, lf, k)
	sail_side = lerpf(sail_side, side, k)
	sail_mat.set_shader_parameter("belly", sail_belly)
	sail_mat.set_shader_parameter("luff", sail_luff)
	sail_mat.set_shader_parameter("side", sail_side)
	sail_mat.set_shader_parameter("strength", st)
	sail_mat.set_shader_parameter("furl", sail_furl)
	# the yard's swing (sail_node.rotation, read by the engine tests) states the
	# trim; the canvas hangs straighter since the shader draws the real belly
	canvas.rotation.x = -sail_node.rotation.x * 0.6


func _land_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80.0, p.z), Vector3(p.x, -8.0, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit and hit.position.y > -0.7


func _find_shore():
	var best = null
	var bd := 1e9
	var space := get_world_3d().direct_space_state
	for i in 16:
		var a := i * TAU / 16.0
		var dir := Vector3(sin(a), 0, cos(a))
		for dist in [3.0, 4.5, 6.0, 8.0, 9.5, 11.0]:   # UX agent: 11 m covers a gentle beach slope
			var p: Vector3 = global_position + dir * dist
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 60.0, p.z), Vector3(p.x, -6.0, p.z), 1)
			var hit := space.intersect_ray(q)
			if hit and hit.position.y > 0.3 and hit.normal.y > 0.6:
				if dist < bd:
					bd = dist
					best = hit.position
				break
	return best


# ------------------------------------------------------------------ riding the swell

const BOW_Z := 3.6       # sample points (boat-local, m): bow / stern / beam
const STERN_Z := -3.4
const BEAM_X := 1.45
const FLOAT_Y := 0.08    # waterline offset of the hull origin


## Heave, pitch and roll from the ocean height under bow, stern and both
## beams (Ocean.height_at, the same swell the water shader draws). Springs
## with damping keep it comfortable: Old Rudder climbs a crest bow-up, noses
## down the back and throws spray when his bow slams into the next trough.
func _ride_waves(delta: float) -> void:
	var b := global_basis
	var yaw_f := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var yaw_r := Vector3(cos(rotation.y), 0.0, -sin(rotation.y))
	var gp := global_position
	var hb := Ocean.height_at(gp.x + yaw_f.x * BOW_Z, gp.z + yaw_f.z * BOW_Z)
	var hs := Ocean.height_at(gp.x + yaw_f.x * STERN_Z, gp.z + yaw_f.z * STERN_Z)
	var hr := Ocean.height_at(gp.x + yaw_r.x * BEAM_X, gp.z + yaw_r.z * BEAM_X)
	var hl := Ocean.height_at(gp.x - yaw_r.x * BEAM_X, gp.z - yaw_r.z * BEAM_X)
	var hc := Ocean.height_at(gp.x, gp.z)
	var want_y := (hb + hs + hr + hl) * 0.125 + hc * 0.5
	# a long hull bridges short chop: pitch/roll follow the slope, softened
	var want_p := clampf(-atan2(hb - hs, BOW_Z - STERN_Z) * 0.85, -0.2, 0.2)
	var want_r := clampf(atan2(hr - hl, BEAM_X * 2.0) * 0.7, -0.14, 0.14)
	var xz := Vector2(gp.x, gp.z)
	if xz.distance_to(_wave_last) > 25.0:
		# placed / teleported: settle straight onto the water
		wave_y = want_y
		wave_vy = 0.0
		wave_pitch = want_p
		wave_pitch_v = 0.0
		wave_roll = want_r
		wave_roll_v = 0.0
	_wave_last = xz
	var dt := minf(delta, 0.05)
	var prev_pv := wave_pitch_v
	# heave: stiff enough to follow a swell, damped so it never bounces
	wave_vy += ((want_y - wave_y) * 18.0 - wave_vy * 6.5) * dt
	wave_y += wave_vy * dt
	wave_pitch_v += ((want_p - wave_pitch) * 14.0 - wave_pitch_v * 5.5) * dt
	wave_pitch += wave_pitch_v * dt
	wave_roll_v += ((want_r - wave_roll) * 12.0 - wave_roll_v * 5.0) * dt
	wave_roll += wave_roll_v * dt
	position.y = wave_y + FLOAT_Y
	_wave_slam(delta, hb, prev_pv, b)


## Bow plunging into a trough at speed: a burst of spray off the stem and a
## light thump (pad rumble), plus a small kick back up so it feels heavy.
func _wave_slam(delta: float, hb: float, prev_pv: float, b: Basis) -> void:
	slam_cd -= delta
	var spd := absf(speed)
	if slam_cd > 0.0 or spd < 6.0 or Ocean.amp * Ocean.ready_k < 0.2:
		return
	# pitch rate swinging from bow-down to slowing hard = the bow just hit water
	var bow := global_position + b.z * 4.2
	var bow_low := bow.y - hb < 0.35
	if prev_pv > 0.06 and wave_pitch_v < prev_pv - 0.02 and bow_low:
		slam_cd = 0.9
		var hard := prev_pv > 0.14
		Fx.splash(Vector3(bow.x, hb, bow.z), hard)
		var side := b.x
		Fx.dust(bow + side * 0.8, 2, Color(1, 1, 1), 0.45)
		Fx.dust(bow - side * 0.8, 2, Color(1, 1, 1), 0.45)
		wave_pitch_v -= 0.08
		if occupied:
			Game.rumble(0.25, 0.35 if hard else 0.2, 0.12)
			# hull slap + a hiss of spray (louder for a hard slam / in a storm)
			var vol := (0.0 if hard else -5.0) + clampf((Ocean.amp - 1.0) * 2.0, 0.0, 3.0)
			Sfx.play(["hull_slap", "hull_slap_b"][randi() % 2], 0.1, vol - 3.0)
			if hard or spd > 14.0:
				Sfx.play("wave_spray", 0.1, vol - 6.0)
