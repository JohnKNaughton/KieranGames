extends Node3D
## BIOSLOP pickup (CORE). Made by main.spawn_pickup(kind, at).
## Kinds: heavy, flame, laser, rocket, spread (letter guns), goo (+5 grenades),
## heart (+2 hp, or +1 life in arcade), life (1UP), gem (+500 points).
## Pops up, falls to the ground (ray on layers 1+2), then bobs and spins with a
## big letter. Any living player overlapping it collects it. Despawns once it
## scrolls off the left edge. Group "bs_pickup".

const W = preload("res://scripts/bs_weapons.gd")
const Toon = preload("res://scripts/toon.gd")

const LOOK := {
	"heavy": ["H", Color("ffb03a")], "flame": ["F", Color("ff6a2a")], "laser": ["L", Color("5af0ff")],
	"rocket": ["R", Color("ff4fb0")], "spread": ["S", Color("ff5a5a")], "goo": ["G", Color("7dff4f")],
	"heart": ["♥", Color("ff4f6a")], "life": ["1UP", Color("ffd23f")], "gem": ["$", Color("b98aff")],
}

var main: Node
var kind := "heavy"
var vel := Vector3.ZERO
var landed := false
var t := 0.0
var taken := false
var vis: Node3D
var _ray := PhysicsRayQueryParameters3D.new()


func setup(m: Node, k: String, pop: bool = true) -> void:
	main = m
	kind = k
	if pop:
		vel = Vector3(randf_range(-1.5, 1.5), 7.0, 0)


func _ready() -> void:
	add_to_group("bs_pickup")
	var lk: Array = LOOK.get(kind, ["?", Color.WHITE])
	var c: Color = lk[1]
	vis = Node3D.new()
	add_child(vis)
	# a chunky glowing capsule-badge with the letter on both faces
	var badge := Toon.cyl(vis, 0.55, 0.55, 0.3, c, Vector3(0, 0, 0), Vector3(90, 0, 0), true, 20)
	badge.material_override = Toon.mat(c, true, 0.6)
	var rim := Toon.cyl(vis, 0.62, 0.62, 0.22, Color(1, 1, 1), Vector3(0, 0, -0.02), Vector3(90, 0, 0), true, 20)
	rim.material_override = Toon.mat(Color(1, 1, 1), true, 0.3)
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = String(lk[0])
		l.font_size = 96 if String(lk[0]).length() == 1 else 56
		l.pixel_size = 0.0085
		l.outline_size = 22
		l.modulate = Color.WHITE
		l.outline_modulate = Color(0.1, 0.07, 0.13)
		l.position = Vector3(0, 0.02, 0.17 * side)
		if side < 0.0:
			l.rotation.y = PI
		l.double_sided = false
		vis.add_child(l)
	_ray.collision_mask = 1 | 2


func bs_box() -> Rect2:
	var p := global_position
	return Rect2(p.x - 0.6, p.y - 0.2, 1.2, 1.4)


func _physics_process(delta: float) -> void:
	if taken:
		return
	t += delta
	if not landed:
		vel.y -= 26.0 * delta
		var p0 := global_position
		var p1 := p0 + vel * delta
		_ray.from = p0 + Vector3(0, 0.4, 0)
		_ray.to = p1 + Vector3(0, -0.05, 0)
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray) if vel.y < 0.0 else {}
		if not hit.is_empty():
			global_position = (hit["position"] as Vector3) + Vector3(0, 0.05, 0)
			landed = true
			vel = Vector3.ZERO
		else:
			global_position = p1
	vis.position.y = 0.75 + sin(t * 3.0) * 0.15
	vis.rotation.y = sin(t * 2.0) * 0.6
	if main == null:
		return
	var r: Rect2 = main.screen_rect()
	# QA3 (LEVELS-C): a pickup popping up stops short of the HUD band (it'd hide under the panels)
	if not landed and r.size.x > 0.0 and global_position.y + 1.6 > r.end.y - r.size.y * 0.19 and vel.y > 0.0:
		vel.y = 0.0
	if global_position.x < r.position.x - 3.0 or global_position.y < r.position.y - 6.0:
		queue_free()
		return
	var box := Rect2(global_position.x - 0.6, global_position.y, 1.2, 1.6)
	for p in main.living_players():
		if p.in_vehicle != null:
			continue
		if (p.bs_box() as Rect2).intersects(box):
			collect(p)
			return


func collect(p: Node) -> void:
	if taken:
		return
	taken = true
	var at := global_position + Vector3(0, 1.0, 0)
	match kind:
		"goo":
			p.give_bombs(5)
		"heart":
			if main.difficulty == "arcade":
				p.lives += 1
			else:
				p.heal(2)
		"life":
			p.lives += 1
			main.play_sfx("oneup", at)
		"gem":
			main.add_score(p.slot, 500, at)
		_:
			p.give_weapon(kind)
	main.add_score(p.slot, 100, null)
	main.play_sfx("pickup", at)
	if main.announcer != null and main.announcer.has_method("say") and (W.is_weapon(kind) or kind == "goo"):
		main.announcer.say(kind)
	if main.fx != null:
		var lk: Array = LOOK.get(kind, ["?", Color.WHITE])
		main.fx.text(at + Vector3(0, 0.6, 0), String(W.get_w(kind)["name"]) if W.is_weapon(kind) else String(lk[0]), lk[1], 0.9)
		main.fx.spark(at, lk[1])
		main.fx.confetti(at, 12)
	main.on_pickup(p, kind)
	queue_free()
