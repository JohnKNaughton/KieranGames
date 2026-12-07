extends Node3D
## One rescued veggie (veggie rescue agent). The Veggie Survival Island look
## (veggie_folk.gd build_model: baked body, flat face, blinking eyes) without
## the villager roles: veggie_rescue.gd moves it, this animates it.
## mode:
##   "camp"   stranded: bounce by the fire, the leader waves for help
##   "follow" hopping after Wren (target set by veggie_rescue.gd each frame)
##   "hold"   waiting (Wren went into a dungeon / an island mode); sits, waves
##   "seat"   sitting in Old Rudder's sidecar: bounces with the waves and hops
## No collision: followers never block a door, Wren or a co-op helper.

const Folk = preload("res://scripts/veggie_folk.gd")
const CM = preload("res://scripts/char_models.gd")

var kind := "tomato"
var npc_name := "Veggie"
var acc := ""
var acc_col := Color("e0453a")
var group_id := 0
var mode := "camp"
var waver := false             # camp: the one waving for help
var model: Node3D
var body: Node3D
var t := 0.0
var hop_t := 0.0
var moving := false
var target := Vector3.ZERO     # follow: where to be (world)
var face_yaw := 0.0
var phase := 0.0
var jump_y := 0.0              # seat: extra hop (spring) from waves / boat hops
var jump_v := 0.0
var cheer_t := 0.0
var seat_scale := 0.62


func _ready() -> void:
	t = randf() * 10.0
	phase = randf() * TAU
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	Folk.build_model(model, kind, acc, acc_col, "grin", Color(0, 0, 0, 0))
	body = model.get_node("Body")
	Sfx.register_voice(npc_name, kind)


## Seated in the sidecar: no shadow pass (they're tiny, and it saves draws).
func set_shadows(on: bool) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func height() -> float:
	return Folk.height_of(kind)


## A happy hop (and a cheer face).
func cheer() -> void:
	cheer_t = 0.6
	CM.emote(model, "laugh")


func kick(v: float) -> void:
	jump_v = maxf(jump_v, v)


func _process(delta: float) -> void:
	t += delta
	if cheer_t > 0.0:
		cheer_t -= delta
	match mode:
		"camp":
			_camp(delta)
		"follow":
			_follow(delta)
		"hold":
			_hold(delta)
		"seat":
			_seat(delta)


func _camp(_delta: float) -> void:
	var ph := fmod(t * 1.3 + phase, 1.0)
	if waver:
		# hop-hop-hop and sway: "over HERE!"
		body.position.y = absf(sin(t * 7.0)) * 0.32
		body.rotation.z = sin(t * 5.0) * 0.3
	else:
		body.position.y = maxf(0.0, sin(ph * TAU)) * 0.12
		body.rotation.z = sin(t * 1.7 + phase) * 0.06
	var sq := 1.0 + sin(t * 7.0) * 0.04
	body.scale = Vector3(2.0 - sq, sq, 2.0 - sq)


func _hold(_delta: float) -> void:
	# sit (squash) and wave now and then
	body.position.y = absf(sin(t * 3.0 + phase)) * 0.08
	body.rotation.z = sin(t * 2.4 + phase) * 0.18
	body.scale = body.scale.lerp(Vector3(1.12, 0.85, 1.12), 0.1)


func _follow(delta: float) -> void:
	var to := target - global_position
	var flat := Vector2(to.x, to.z)
	var d := flat.length()
	moving = d > 0.35
	if moving:
		var spd := clampf(d * 2.4, 2.0, 11.0)
		var step := minf(spd * delta, d)
		global_position.x += to.x / d * step
		global_position.z += to.z / d * step
		face_yaw = atan2(to.x, to.z)
		hop_t += delta * (2.6 + spd * 0.12)
	elif fmod(hop_t, 1.0) > 0.04:
		hop_t += delta * 2.6
	global_position.y = lerpf(global_position.y, target.y, 1.0 - exp(-14.0 * delta))
	rotation.y = lerp_angle(rotation.y, face_yaw, 1.0 - exp(-9.0 * delta))
	var ph := fmod(hop_t, 1.0)
	body.position.y = sin(ph * PI) * 0.42 + (0.25 if cheer_t > 0.0 else 0.0) * sin(cheer_t * 5.2)
	var land := maxf(0.0, 1.0 - ph * 6.0) if moving else 0.0
	var sq := 1.0 - 0.16 * land + 0.06 * sin(ph * PI) * (1.0 if moving else 0.0)
	body.scale = Vector3(1.0 + (1.0 - sq) * 0.7, sq, 1.0 + (1.0 - sq) * 0.7)
	body.rotation.z = lerpf(body.rotation.z, 0.0, 0.2)


func _seat(delta: float) -> void:
	# a springy hop on top of a happy idle bounce; veggie_rescue_sidecar.gd kicks it
	var dt := minf(delta, 0.05)
	jump_v -= 22.0 * dt
	jump_y += jump_v * dt
	if jump_y < 0.0:
		jump_y = 0.0
		jump_v = 0.0
	var idle := absf(sin(t * 4.2 + phase)) * 0.07
	body.position.y = idle + jump_y
	var st := clampf(jump_v * 0.04, -0.12, 0.18)
	body.scale = Vector3(1.0 - st * 0.5, 1.0 + st, 1.0 - st * 0.5)
	body.rotation.z = sin(t * 2.0 + phase) * 0.08
