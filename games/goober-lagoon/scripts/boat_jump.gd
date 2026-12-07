extends Node
## BOAT HOPS (boat jump agent). Old Rudder can JUMP. At the helm {jump} always
## hops (sail up or down); {roll} (Circle / Ctrl) raises and lowers the sail.
## Tap {jump} and he hops clean out of the water. Land and tap again in time
## (player.gd's triple-jump timing: CHAIN_WINDOW after touching down, plus the
## usual 0.15 s press buffer just before it) for a bigger second hop, then a
## HUGE third hop: a full front flip, end over end (like a triple jump's somersault),
## Wren flailing (but holding on) and a belly-flop splash.
##
## boat.gd owns this node ("BoatJump") and calls, every physics frame:
##   handle_input(delta)           {jump} -> hop
##   sail_pressed(delta) -> bool   {roll} -> toggle the sail
##   physics(delta)                after boat.gd has set heave / pitch / roll
## and reads `airborne`, `sail_flip` and `bump_speed()`. Riders (Wren, co-op
## helpers on deck, monkey followers) are re-seated in a late _process so they
## ride the hop and roll with him.
## Camera hint: boat.air_height (metres above the swell) for camera_rig.gd.
## Safety: no hop while locked / in a cutscene / in dialog / at the telescope /
## or with boat.hop_blocked set; a teleport mid-hop cancels it;
## a bump mid-air bounces him back off the land, and a landing that would end
## over land slides him back to his take-off spot. He never leaves the water
## in XZ (boat.gd's land probes keep running while he flies).

const Toon = preload("res://scripts/toon.gd")
const CM = preload("res://scripts/char_models.gd")

const HOP_V := [7.0, 9.5, 15.5]      # take-off speed per hop: ~0.9 m, ~1.7 m, ~4.6 m
const GRAV := 26.0
const CHAIN_WINDOW := 0.28           # = player.gd: seconds after landing to chain
const CHAIN_MIN_SPEED := 2.0         # must be under way to chain (a standing hop doesn't)
const TELEPORT := 6.0                # XZ jump in one frame that cancels a hop
const POOL := 80                     # pooled splash droplets + foam (one MultiMesh)

const QUIPS := [
	"Old Rudder: WHEEEEE- I mean. Ahem. Never do that again.",
	"Old Rudder: I am a BOAT. Not a FROG.",
	"Old Rudder: My barnacles just fell off. ALL of them.",
	"Old Rudder: Did I just... do a FRONT FLIP?!",
	"Old Rudder: Again! No. Wait. Don't. ...Okay, once more.",
]

var boat                        # boat.gd (untyped: we read its script vars)
var airborne := false
var chain := 0                  # 0 none, 1-3 = which hop of the triple hop
var chain_window := 0.0
var air_y := 0.0                # height above the swell
var air_vy := 0.0
var flight_t := 0.0
var flight_dur := 0.5
var roll := 0.0                 # extra roll (unused by the hops now; kept for riders' tilt)
var flip := 0.0                 # the third hop's end-over-end front flip (radians, nose down first)
var roll_dir := 1.0
var pitch_add := 0.0
var sail_flip := 0.0            # canvas spin over the yard (boat.gd adds it)
var sq := 0.0                   # squash (-) / stretch (+) spring
var sq_v := 0.0
var wob := 0.0                  # wobbly landing (extra roll spring)
var wob_v := 0.0
var _tele_t := 9.0              # seconds since the telescope was last up
var quip_cd := 0.0
var _whee := false
var _last_xz := Vector2(1e9, 1e9)
var _takeoff_xz := Vector2.ZERO
var _rolled: Array = []         # rider model nodes we tilted (reset after)
# test hooks
var hops := 0
var lands := 0
var last_chain := 0             # chain number of the last landing
var last_peak := 0.0            # highest air_y of the last hop
var peak := 0.0
var bounced := 0
var slid_back := 0
var seated_flip := 0.0          # the flip the riders were last re-seated with (late _process)
var seat_pf := -1               # Engine.get_physics_frames() when they were last re-seated

# pooled splash particles
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _pp := PackedVector3Array()
var _pv := PackedVector3Array()
var _pa := PackedFloat32Array()  # age, < 0 = free
var _pl := PackedFloat32Array()  # life
var _ps := PackedFloat32Array()  # size
var _pk := PackedInt32Array()    # 0 droplet (falls), 1 foam puff (swells)
var _next := 0
var _live := 0


func _ready() -> void:
	process_priority = 100     # after the riders' own movement: they get re-seated last
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.instance_count = POOL
	_mm.mesh = Toon.sphere_mesh(0.5, -1.0, 8, 4)
	_mm.custom_aabb = AABB(Vector3(-6000, -50, -6000), Vector3(12000, 300, 12000))
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "HopSplash"
	_mmi.multimesh = _mm
	_mmi.material_override = Toon.mat(Color(1, 1, 1), false)
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.visible = false
	add_child(_mmi)            # a plain Node parent: transforms are world space
	_pp.resize(POOL)
	_pv.resize(POOL)
	_pa.resize(POOL)
	_pl.resize(POOL)
	_ps.resize(POOL)
	_pk.resize(POOL)
	var off := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for i in POOL:
		_pa[i] = -1.0
		_mm.set_instance_transform(i, off)


# ------------------------------------------------------------------ input

func can_hop() -> bool:
	if boat == null or not bool(boat.occupied) or bool(boat.hop_blocked):
		return false
	if not Game.can_act() or not boat.is_physics_processing():
		return false
	var p = Game.player
	if p == null or not is_instance_valid(p) or not p.in_boat or p.telescope or str(p.state) == "cutscene":
		return false
	if Game.hud != null and Game.hud.dialog_active:
		return false
	return true


## Called by boat.gd while Wren is at the helm and may act: {jump} hops, sail
## up or down (with the sail down it's a slow, silly hop on the spot).
func handle_input(_delta: float) -> void:
	if not can_hop() or airborne:
		return                 # a press mid-air waits in the buffer for the landing
	if Game.pressed("jump"):
		_takeoff()


## {roll} (Circle / Ctrl) raises and lowers the sail; true = toggle it now.
## While the telescope is up (and just after), Circle puts it away instead.
func sail_pressed(delta: float) -> bool:
	var p = Game.player
	if p != null and is_instance_valid(p) and p.telescope:
		_tele_t = 0.0
	else:
		_tele_t += delta
	if _tele_t < 0.3:
		Game.pressed("roll")
		return false
	return Game.pressed("roll")


# ------------------------------------------------------------------ flight

func _takeoff() -> void:
	var spd := absf(float(boat.speed))
	if chain_window > 0.0 and chain >= 1 and chain < 3 and spd > CHAIN_MIN_SPEED:
		chain += 1
	else:
		chain = 1
	chain_window = 0.0
	airborne = true
	air_y = maxf(air_y, 0.0)
	air_vy = float(HOP_V[chain - 1])
	flight_t = 0.0
	flight_dur = 2.0 * air_vy / GRAV
	peak = 0.0
	_whee = false
	var tr := float(boat.turn_rate)
	roll_dir = (-1.0 if tr > 0.0 else 1.0) if absf(tr) > 0.08 else -roll_dir
	_takeoff_xz = Vector2(boat.global_position.x, boat.global_position.z)
	sq = 0.16 + 0.06 * chain       # stretch up off the water
	sq_v = 0.0
	hops += 1
	# spray off the stern and both beams
	var b: Basis = boat.global_basis
	var gp: Vector3 = boat.global_position
	var fwd := Vector3(b.z.x, 0.0, b.z.z).normalized()
	var side := Vector3(b.x.x, 0.0, b.x.z).normalized()
	_burst(gp - fwd * 3.2, 4 + chain * 2, 2.2, 3.5 + chain, 0.2, 0)
	_burst(gp + side * 1.5, 2 + chain, 1.6, 3.0, 0.18, 0)
	_burst(gp - side * 1.5, 2 + chain, 1.6, 3.0, 0.18, 0)
	_ring(gp, 1.4 + 0.4 * chain)
	Sfx.play("jump", 0.1, -1.0)
	Sfx.play("splash_small", 0.1, -5.0)
	Game.rumble(0.2, 0.15 + 0.12 * chain, 0.1)
	var p = Game.player
	match chain:
		2:
			Sfx.wren_effort("hup")
			Sfx.play("sail_snap", 0.08, -6.0)
			CM.emote(boat.face, "surprise")
		3:
			Sfx.wren_effort("hyah")
			Sfx.play("mv_spin", 0.05, -2.0)
			Sfx.play("sail_snap", 0.08, -3.0)
			Sfx.babble("Old Rudder", 4)
			CM.emote(boat.face, "surprise", 1.0)
			if p != null and is_instance_valid(p):
				CM.emote(p.model, "surprise", 0.9)


func physics(delta: float) -> void:
	var gp: Vector3 = boat.global_position
	var xz := Vector2(gp.x, gp.z)
	if (airborne or chain > 0) and xz.distance_to(_last_xz) > TELEPORT:
		cancel()               # placed / teleported / tossed mid-hop: just stop
	_last_xz = xz
	quip_cd -= delta
	if airborne:
		air_vy -= GRAV * delta
		air_y += air_vy * delta
		flight_t += delta
		peak = maxf(peak, air_y)
		if chain == 3 and not _whee and air_vy < 1.0:
			_whee = true
			if Sfx.has_sound("veg_wheee"):
				Sfx.play("veg_wheee", 0.05, -6.0)
		if air_y <= 0.0 and air_vy < 0.0:
			_land()
	elif chain_window > 0.0:
		chain_window -= delta
		if chain_window <= 0.0:
			chain = 0
	# the flourish for each hop
	roll = 0.0
	flip = 0.0
	pitch_add = 0.0
	sail_flip = 0.0
	if airborne:
		var k := clampf(flight_t / maxf(flight_dur, 0.1), 0.0, 1.0)
		match chain:
			1:
				pitch_add = clampf(-air_vy * 0.025, -0.18, 0.18)          # bow up, then bow down
			2:
				pitch_add = lerpf(-0.4, 0.32, smoothstep(0.15, 0.95, k))   # a big wheelie into a nose-dive
			3:
				flip = smoothstep(0.06, 0.84, k) * TAU                      # a full front flip, end over end
				pitch_add = flip
	# springs: squash & stretch and the wobbly landing
	var dt := minf(delta, 0.05)
	sq_v += (-sq * 230.0 - sq_v * 10.0) * dt
	sq += sq_v * dt
	wob_v += (-wob * 55.0 - wob_v * 4.2) * dt
	wob += wob_v * dt
	boat.position.y += air_y
	boat.rotation.x += pitch_add
	boat.rotation.z += roll + wob
	var s := clampf(sq, -0.35, 0.35)
	if absf(s) > 0.0005:
		boat.scale = Vector3(1.0 - s * 0.45, 1.0 + s, 1.0 - s * 0.3)
	elif boat.scale != Vector3.ONE:
		boat.scale = Vector3.ONE
	boat.air_height = air_y


func _land() -> void:
	var v := -air_vy
	airborne = false
	air_y = 0.0
	air_vy = 0.0
	last_chain = chain
	last_peak = peak
	lands += 1
	if chain >= 1 and chain < 3:
		chain_window = CHAIN_WINDOW
	else:
		chain = 0
		chain_window = 0.0
	# never stranded: if this spot is somehow land, slide back to where he took off
	if boat.has_method("_land_at") and boat._land_at(boat.global_position):
		boat.global_position = Vector3(_takeoff_xz.x, boat.global_position.y, _takeoff_xz.y)
		boat.speed = 0.0
		slid_back += 1
	var big := last_chain
	sq = -(0.1 + 0.07 * big)       # squash flat on the water
	sq_v = 0.0
	wob_v = roll_dir * (0.6 + 0.5 * big)
	boat.wave_vy -= v * (0.12 + 0.05 * big)   # sink in a little and bob back up
	var gp: Vector3 = boat.global_position
	var b: Basis = boat.global_basis
	var fwd := Vector3(b.z.x, 0.0, b.z.z).normalized()
	var side := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var n := 3 + big * 3
	for z in [-2.8, 0.0, 2.8]:
		_burst(gp + fwd * float(z) + side * 1.7, n, 1.6 + 0.6 * big, 3.0 + 1.6 * big, 0.17 + 0.03 * big, 0)
		_burst(gp + fwd * float(z) - side * 1.7, n, 1.6 + 0.6 * big, 3.0 + 1.6 * big, 0.17 + 0.03 * big, 0)
	_burst(gp, 2 + big * 2, 3.5, 0.6, 0.55 + 0.15 * big, 1)
	_ring(gp + fwd * 2.0, 1.6 + 0.6 * big)
	_ring(gp - fwd * 2.0, 1.6 + 0.6 * big)
	Game.rumble(0.25 + 0.15 * big, 0.2 + 0.2 * big, 0.14 + 0.05 * big)
	match big:
		1:
			Sfx.play("splash", 0.1, -4.0)
		2:
			Sfx.play("splash_b", 0.1, -2.0)
			Sfx.play("hull_slap", 0.1, -5.0)
		_:
			Sfx.play("splash_b", 0.06, 1.0)
			Sfx.play("wave_spray", 0.1, -3.0)
			Sfx.play(["hull_slap", "hull_slap_b"][randi() % 2], 0.1, -2.0)
			_crew_cheer()
			var cam = Game.rig.get("cam") if Game.rig != null else null
			if cam is Camera3D:
				preload("res://scripts/fx.gd")._shake(cam, 0.14, 0.3)
	if big >= 2:
		var p = Game.player
		if p != null and is_instance_valid(p) and p.in_boat:
			CM.emote(p.model, "laugh", 1.0 + 0.3 * big)


## Everyone aboard reacts to the big belly-flop; Old Rudder has opinions.
func _crew_cheer() -> void:
	CM.emote(boat.face, "laugh", 1.2)
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and str(h.get("mode")) == "boat":
			CM.emote(h.get("model"), "laugh", 1.4)
	for m in _followers():
		CM.emote(m, "laugh", 1.4)
	var hr = boat.get("horse")
	if hr != null and is_instance_valid(hr):
		Sfx.play_at("neigh", (hr as Node3D).global_position, 0.1, -2.0)
	if quip_cd <= 0.0 and Game.hud != null and bool(boat.occupied):
		var first := not Game.flag("boat_triple_hop")
		if first or randf() < 0.4:
			Game.hud.toast(QUIPS[0] if first else QUIPS.pick_random(), 3.5)
			quip_cd = 25.0
		if first:
			Game.set_flag("boat_triple_hop")


## Stop any hop on the spot (teleports, cutscenes, going ashore).
func cancel() -> void:
	airborne = false
	air_y = 0.0
	air_vy = 0.0
	chain = 0
	chain_window = 0.0
	roll = 0.0
	pitch_add = 0.0
	sail_flip = 0.0
	sq = 0.0
	sq_v = 0.0
	wob = 0.0
	wob_v = 0.0
	if boat != null:
		boat.scale = Vector3.ONE
		boat.air_height = 0.0
	_reset_riders()


## A bump into land: mid-air he boings back off it instead of just stopping.
func bump_speed(spd: float) -> float:
	if not airborne:
		return 0.0
	bounced += 1
	Sfx.play("pok_bounce", 0.1, -2.0)
	_burst(boat.global_position + Vector3(sin(boat.rotation.y), 0, cos(boat.rotation.y)) * signf(spd) * 4.0, 6, 2.5, 3.0, 0.2, 0)
	return -signf(spd) * clampf(absf(spd) * 0.35, 2.0, 5.0)


# ------------------------------------------------------------------ riders (late)

func _process(delta: float) -> void:
	_pool_tick(delta)
	if boat == null:
		return
	if not boat.is_physics_processing():
		if airborne or chain > 0 or air_y != 0.0 or not _rolled.is_empty():
			cancel()           # e.g. Grumbletide has him: hand over cleanly
		return
	var active := airborne or absf(wob) > 0.003 or absf(sq) > 0.003
	if active:
		_seat_riders()
	elif not _rolled.is_empty():
		_reset_riders()


func _followers() -> Array:
	var p = Game.player
	if p == null or not is_instance_valid(p) or not p.in_boat:
		return []
	var SFs = load("res://scripts/side_followers.gd")
	var si = SFs.inst
	if si == null or not is_instance_valid(si):
		return []
	var out: Array = []
	for m in si.followers:
		if is_instance_valid(m):
			out.append(m)
	return out


func _seat_riders() -> void:
	var tilt := roll + wob
	var yaw: float = boat.rotation.y
	var flipping := absf(flip) > 0.001
	seated_flip = flip
	seat_pf = Engine.get_physics_frames()
	var p = Game.player
	if p != null and is_instance_valid(p) and p.in_boat and p.boat_ref == boat:
		p.global_position = boat.seat.global_position
		var m: Node3D = p.model
		if flipping:
			m.rotation.y = yaw   # face the bow so she flips with the hull
		m.rotation.x = flip
		m.rotation.z = tilt
		_mark(m)
		if airborne and not p.aiming:
			var f := flight_t
			match chain:
				1:
					p.arm_r.rotation = Vector3(-3.0, 0, 0.1)          # one fist up
				2:
					p.arm_l.rotation = Vector3(-2.9, 0, -0.5)         # both arms up: wheee
					p.arm_r.rotation = Vector3(-2.9, 0, 0.5)
				3:
					p.arm_l.rotation = Vector3(-2.2 + sin(f * 19.0), 0, -1.0 + sin(f * 13.0) * 0.5)
					p.arm_r.rotation = Vector3(-2.2 + sin(f * 19.0 + 2.0), 0, 1.0 + sin(f * 13.0 + 1.0) * 0.5)
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if not is_instance_valid(h) or str(h.get("mode")) != "boat" or not h.has_method("deck_pos"):
			continue
		h.global_position = h.deck_pos()
		var hm = h.get("model")
		if hm is Node3D:
			if absf(roll) > 0.001 or flipping:
				(hm as Node3D).rotation.y = yaw   # face the bow so they roll / flip with the hull
			(hm as Node3D).rotation.x = flip
			(hm as Node3D).rotation.z = tilt
			_mark(hm)
	for m in _followers():
		var SFs = load("res://scripts/side_followers.gd")
		var tg: Dictionary = SFs.target_for(m)
		if tg.has("pos") and m is Node3D:
			(m as Node3D).global_position = tg["pos"]
			if absf(roll) > 0.001 or flipping:
				(m as Node3D).rotation.y = yaw
			(m as Node3D).rotation.x = flip
			(m as Node3D).rotation.z = tilt
			_mark(m)


func _mark(n: Node) -> void:
	if not _rolled.has(n):
		_rolled.append(n)


func _reset_riders() -> void:
	seated_flip = 0.0
	for n in _rolled:
		if is_instance_valid(n) and n is Node3D:
			(n as Node3D).rotation.x = 0.0
			(n as Node3D).rotation.z = 0.0
	_rolled.clear()


# ------------------------------------------------------------------ splash pool

func _ring(at: Vector3, size: float) -> void:
	if Game.main != null and Game.main.has_method("add_ring"):
		Game.main.add_ring(at, size)


## n particles at `at` (sea level): droplets fly out and up, foam puffs swell.
func _burst(at: Vector3, n: int, spread: float, up: float, size: float, kind: int) -> void:
	var wy := float(Game.WATER_Y)
	for i in n:
		var j := _next
		_next = (_next + 1) % POOL
		var a := randf() * TAU
		var d := Vector3(cos(a), 0.0, sin(a))
		if kind == 0:
			_pp[j] = Vector3(at.x, wy + 0.15, at.z) + d * 0.3
			_pv[j] = d * spread * randf_range(0.5, 1.2) + Vector3(0, up * randf_range(0.7, 1.25), 0)
			_pl[j] = randf_range(0.55, 0.85)
			_ps[j] = size * randf_range(0.8, 1.3)
		else:
			_pp[j] = Vector3(at.x, wy + 0.2, at.z) + d * randf_range(0.5, 2.2)
			_pv[j] = d * spread * 0.4 + Vector3(0, up, 0)
			_pl[j] = randf_range(0.6, 0.9)
			_ps[j] = size * randf_range(0.8, 1.2)
		_pa[j] = 0.0
		_pk[j] = kind
	_live = POOL
	_mmi.visible = true


func _pool_tick(delta: float) -> void:
	if _live == 0:
		return
	var wy := float(Game.WATER_Y)
	var live := 0
	var off := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for i in POOL:
		var a := _pa[i]
		if a < 0.0:
			continue
		a += delta
		var life := _pl[i]
		var pos := _pp[i]
		var vel := _pv[i]
		var sc := 0.0
		if _pk[i] == 0:
			vel.y -= 18.0 * delta
			pos += vel * delta
			var k := a / life
			sc = _ps[i] * (1.0 - k * k)
			if pos.y < wy - 0.2 and vel.y < 0.0:
				a = life
		else:
			pos += vel * delta
			vel *= 1.0 - 2.5 * delta
			var k2 := a / life
			sc = _ps[i] * (1.0 + k2 * 1.3) * (1.0 - k2 * k2)
		if a >= life:
			_pa[i] = -1.0
			_mm.set_instance_transform(i, off)
			continue
		live += 1
		_pa[i] = a
		_pp[i] = pos
		_pv[i] = vel
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(sc, 0.001)), pos))
	_live = live
	if live == 0:
		_mmi.visible = false
