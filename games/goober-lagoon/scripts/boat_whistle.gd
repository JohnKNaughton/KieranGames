extends Node3D
## "Whistle" prompt: when Wren stands at the water's edge (or swims) and
## Old Rudder is far away, {interact} summons him into the shallows beside her.
## Spawned by boat.gd; registers itself as an interactable that floats just
## above Wren, so any real NPC/sign/chest within ~3 m still wins the prompt.

const FxScript = preload("res://scripts/fx.gd")

const FAR := 22.0          # boat farther than this -> whistle is offered
const CHECK_HZ := 5.0

var boat: Node3D
var interact_radius := 3.05
var _ok := false
var _spot := Vector3.ZERO
var _heading := 0.0
var _check_t := 0.0
var _cd := 0.0
var _player_snd: AudioStreamPlayer
var _whistle_wav: AudioStreamWAV


func _ready() -> void:
	add_to_group("interactable")
	top_level = true
	_player_snd = AudioStreamPlayer.new()
	_player_snd.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_player_snd.volume_db = -6.0
	add_child(_player_snd)
	_whistle_wav = _make_whistle()


func get_prompt() -> String:
	return "Whistle"


func can_interact() -> bool:
	return _ok and _cd <= 0.0


func _physics_process(delta: float) -> void:
	_cd -= delta
	var p = Game.player
	if p == null or not is_instance_valid(p) or boat == null or not is_instance_valid(boat):
		_ok = false
		return
	global_position = p.global_position + Vector3(0, 3.0, 0)
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 1.0 / CHECK_HZ
	_ok = _evaluate(p)


func _evaluate(p) -> bool:
	if not boat.unlocked or boat.occupied:
		return false
	if p.in_boat or p.riding != null or p.is_climbing:
		return false
	var gp: Vector3 = p.global_position
	if gp.y > 30.0:                       # inside a Keep (they sit high above the sea)
		return false
	if boat.global_position.distance_to(gp) < FAR:
		return false
	if not (p.is_on_floor() or p.swimming):
		return false
	return _find_spot(gp)


## Water directly below this XZ point? (same rule as boat.gd's _land_at)
func _is_water(space: PhysicsDirectSpaceState3D, x: float, z: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 80.0, z), Vector3(x, -8.0, z), 1)
	var hit := space.intersect_ray(q)
	return hit.is_empty() or float(hit.position.y) <= -0.7


## Find open water 5-12 m from Wren with room for the whole hull (~8.4 x 3.3 m),
## bow pointing out to sea. Only offered when such water is close by, i.e. Wren
## is at the water's edge or already swimming.
func _find_spot(gp: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var best_d := 1e9
	var found := false
	for i in 16:
		var a := i * TAU / 16.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		for dist in [5.0, 7.0, 9.0, 12.0]:
			if dist >= best_d:
				break
			var c: Vector3 = gp + dir * dist
			if not _is_water(space, c.x, c.z):
				continue
			var side := Vector3(dir.z, 0.0, -dir.x)
			var clear := true
			for o in [dir * 4.6, -dir * 4.4, side * 2.0, -side * 2.0, dir * 2.2 + side * 1.7, dir * 2.2 - side * 1.7]:
				var q: Vector3 = c + o
				if not _is_water(space, q.x, q.z):
					clear = false
					break
			if clear:
				best_d = dist
				_spot = c
				_heading = atan2(dir.x, dir.z)
				found = true
				break
	return found


func interact() -> void:
	if not can_interact():
		return
	_cd = 2.0
	_ok = false
	if Sfx.has_method("has_sound") and Sfx.has_sound("whistle"):
		Sfx.play("whistle", 0.02, -3.0)   # synthesised with the rest of the Sfx set
	else:
		_player_snd.stream = _whistle_wav
		_player_snd.play()
	# Old Rudder arrives a beat after the whistle, with a splash.
	await get_tree().create_timer(0.55).timeout
	if not is_instance_valid(boat) or boat.occupied:
		return
	boat.global_position = Vector3(_spot.x, boat.global_position.y, _spot.z)
	boat.rotation.y = _heading
	boat.speed = 0.0
	boat.sail_up = false
	if "straight_t" in boat:
		boat.straight_t = 0.0
	FxScript.splash(_spot, true)
	if Sfx.has_method("play_at"):
		Sfx.play_at("splash", _spot, 0.1, 0.0)
	else:
		Sfx.play("splash", 0.1)
	var lines := [
		"Old Rudder: You WHISTLED for me? Like a DOG? ...Fine. I'm here.",
		"Old Rudder: Coming, coming. My keel isn't what it used to be.",
		"Old Rudder: Next time, send a letter.",
		"Old Rudder: I was having a lovely nap out there.",
	]
	Game.hud.toast(lines.pick_random())


## Two-note sailor's whistle, synthesised once (no asset files).
func _make_whistle() -> AudioStreamWAV:
	var rate := 22050
	var notes := [[1568.0, 0.16], [0.0, 0.05], [2093.0, 0.30]]   # G6 . C7 (rising)
	var data := PackedByteArray()
	var ph := 0.0
	for n in notes:
		var f: float = n[0]
		var count := int(rate * float(n[1]))
		for i in count:
			var t := float(i) / float(count)
			var env := minf(1.0, t * 12.0) * minf(1.0, (1.0 - t) * 6.0)
			var s := 0.0
			if f > 0.0:
				var ff := f * (1.0 + 0.012 * sin(TAU * 6.0 * float(i) / rate))   # slight vibrato
				ph += TAU * ff / rate
				s = sin(ph) * 0.45 + sin(ph * 2.0) * 0.06
				s += (randf() - 0.5) * 0.05                                    # breathy
			var v := clampi(int(s * env * 32767.0), -32768, 32767)
			data.append(v & 0xff)
			data.append((v >> 8) & 0xff)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
