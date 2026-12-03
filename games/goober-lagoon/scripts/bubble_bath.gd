extends Node3D
## "Bubble Bath" at Giant's Bathtub (bubble bath agent). Talk to The Duck: for
## 50 seconds soap bubbles drift up round the tub. Pop them by jumping into
## them or with any attack (sword, arrow, spin, Spout...). Golden ones are worth
## three. Everyone playing shares one score. Nothing here hurts.
##
## Built by world_islands._duck() through
##   load("res://scripts/bubble_bath.gd").new().setup(n, g, talker)
## Flags: bb_won (first win paid), bb_best (best score). Checks: bubble_bath_steps.gd.
## Cheap: one MultiMesh, pooled hit areas, and nothing runs between games.

const Fx = preload("res://scripts/fx.gd")
const MG = preload("res://scripts/minigame_ui.gd")
const Acts = preload("res://scripts/activities.gd")

const TITLE := "Bubble Bath"
const ISLAND := "Giant's Bathtub"
const TIME := 50.0
const GOAL := 15
const GOLD_PTS := 3
const GOLD_EVERY := 6
const REWARD := 30
const POOL := 24                 # most bubbles ever in the air
const R_IN := 6.0                # bubbles stay in a ring round The Duck
const R_OUT := 11.5
const RISE := 1.1
const HOVER := 8.0               # seconds at jump height before it floats away
const LEAVE_DIST := 45.0
const TINTS := [Color(0.25, 0.66, 1.0, 0.5), Color(1.0, 0.36, 0.72, 0.5), Color(0.3, 0.88, 0.6, 0.5)]
const GOLD := Color(1.0, 0.74, 0.06, 0.92)

var phase := ""                  # "" / "on" / "end"
var score := 0
var left := 0.0
var bubbles: Array = []          # POOL slots: {live, gold, pos, r, top, age, seed, tint, hit}
var made := 0
var spawn_t := 0.0
var away_t := 0.0
var t := 0.0
var g := 2.0
var base_talk := Callable()
var mmi: MultiMeshInstance3D


func setup(isle: Node3D, ground: float, talker) -> void:
	name = "BubbleBath"
	g = ground
	base_talk = talker.on_talk
	talker.on_talk = talk
	isle.add_child(self)
	Acts.register(ISLAND, TITLE, "bb_won", "The Duck")


func _ready() -> void:
	if phase == "":
		set_physics_process(false)


# ------------------------------------------------------------------ The Duck

## The Duck's own quacks (and gift) first, then the offer to play.
func talk() -> void:
	await base_talk.call()
	while Game.hud.dialog_active:
		await get_tree().process_frame
	if phase != "":
		return
	var r: int = await Game.ask("The Duck", "QUACK?  (A bar of soap. A hopeful look. Bubble Bath?)", ["Pop bubbles!", "Not now"])
	if r == 0:
		start()


func best() -> int:
	return int(Game.flags.get("bb_best", 0))


# ------------------------------------------------------------------ the game

func start() -> void:
	if phase == "on":
		return
	_build()
	phase = "on"
	score = 0
	made = 0
	left = TIME
	away_t = 0.0
	spawn_t = 0.0
	for i in POOL:
		_free_slot(i)
	for k in 5:
		_spawn()
	set_physics_process(true)
	MG.start(TITLE, "Pop %d bubbles! Golden ones count as %d." % [GOAL, GOLD_PTS], [["move", "Move"], ["jump", "Jump and pop"]])
	Sfx.npc_greet("The Duck")
	_hud()


func _hud() -> void:
	if score < GOAL:
		MG.score("Bubbles %d / %d   %ds" % [score, GOAL, ceili(left)])
	else:
		MG.score("Bubbles %d  ✓   %ds" % [score, ceili(left)])


## Everyone who can pop: Wren and any couch co-op helpers who are playing.
func bodies() -> Array:
	var out: Array = []
	if Game.player != null and is_instance_valid(Game.player):
		out.append(Game.player)
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and str(h.get("mode")) == "play":
			out.append(h)
	return out


func live_count() -> int:
	var n := 0
	for b in bubbles:
		if b["live"]:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if phase != "on":
		return
	if Game.lock_count > 0:
		return   # somebody is talking: the clock waits too
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	t += delta
	# left the island (walked off, sailed off): it just stops
	var far: bool = p.global_position.distance_to(global_position) > LEAVE_DIST
	away_t = away_t + delta if far or p.in_boat else 0.0
	if away_t > 1.0:
		cancel()
		return
	var before := ceili(left)
	left -= delta
	if left <= 0.0:
		finish()
		return
	if ceili(left) != before:
		_hud()
	var who := bodies()
	spawn_t -= delta
	if spawn_t <= 0.0:
		var ok: bool = live_count() < mini(10 + 2 * (who.size() - 1), POOL) and _spawn()
		spawn_t = 1.1 / (1.0 + 0.35 * (who.size() - 1)) if ok else 0.2
	for i in POOL:
		var b: Dictionary = bubbles[i]
		if not b["live"]:
			continue
		_move(b, delta)
		var c: Vector3 = to_global(b["pos"])
		var popped := false
		for w in who:
			if _touches(w, c, float(b["r"])):
				popped = true
				break
		if popped:
			pop(i)
		elif (b["pos"] as Vector3).y > float(b["top"]) + 6.0:
			_free_slot(i)   # floated away
	_draw_all()


func _move(b: Dictionary, delta: float) -> void:
	b["age"] = float(b["age"]) + delta
	var pos: Vector3 = b["pos"]
	if float(b["age"]) > HOVER + 2.0:
		pos.y += 1.6 * delta
	else:
		pos.y = minf(pos.y + RISE * delta, float(b["top"]))
	var s: float = b["seed"]
	pos.x += sin(t * 0.9 + s) * 0.25 * delta
	pos.z += cos(t * 0.8 + s * 1.7) * 0.25 * delta
	b["pos"] = pos
	(b["hit"] as Area3D).position = pos


## A body is a 1.6 m tall capsule standing on its origin.
func _touches(w: Node3D, c: Vector3, r: float) -> bool:
	var f := w.global_position
	var y := clampf(c.y, f.y + 0.4, f.y + 1.3)
	return c.distance_to(Vector3(f.x, y, f.z)) < r + 0.4


## A fresh bubble near one of the players, on open ground round the tub.
func _spawn() -> bool:
	var slot := -1
	for i in POOL:
		if not bubbles[i]["live"]:
			slot = i
			break
	var who := bodies()
	if slot < 0 or who.is_empty():
		return false
	var space := get_world_3d().direct_space_state
	for k in 8:
		var near: Vector3 = to_local((who.pick_random() as Node3D).global_position)
		var a := atan2(near.z, near.x) + randf_range(-1.2, 1.2)
		var rad := randf_range(R_IN, R_OUT)
		var at := Vector3(cos(a) * rad, g, sin(a) * rad)
		var free := true
		for b in bubbles:
			if b["live"] and _flat(b["pos"], at) < 2.2:
				free = false
		for w in who:
			if _flat(to_local((w as Node3D).global_position), at) < 2.6:
				free = false
		if not free:
			continue
		var wp := to_global(at)
		var ray := PhysicsRayQueryParameters3D.create(wp + Vector3(0, 6.0, 0), wp + Vector3(0, -2.0, 0), 1)
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.8 or absf((hit.position as Vector3).y - wp.y) > 0.6:
			continue
		place(slot, to_local(hit.position), made % GOLD_EVERY == GOLD_EVERY - 1)
		return true
	return false


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Puts bubble `i` on the ground at island-local `ground` (tests use this too).
func place(i: int, ground: Vector3, gold: bool) -> void:
	var b: Dictionary = bubbles[i]
	b["live"] = true
	b["gold"] = gold
	b["r"] = 1.0 if gold else 0.8
	b["top"] = ground.y + (3.0 if gold else 2.75)
	b["pos"] = ground + Vector3(0, 0.9, 0)
	b["age"] = 0.0
	b["seed"] = randf() * TAU
	b["tint"] = GOLD if gold else TINTS[made % TINTS.size()]
	made += 1
	var hb: Area3D = b["hit"]
	hb.position = b["pos"]
	((hb.get_child(0) as CollisionShape3D).shape as SphereShape3D).radius = float(b["r"])
	hb.collision_layer = 4


func pop(i: int) -> void:
	var b: Dictionary = bubbles[i]
	if phase != "on" or not b["live"]:
		return
	var gold: bool = b["gold"]
	var at: Vector3 = to_global(b["pos"])
	_free_slot(i)
	var was := score
	score += GOLD_PTS if gold else 1
	Sfx.play("pop", 0.15)
	Fx.dust(at, 4, Color("e9f7ff"), 0.4)
	if gold:
		Sfx.play("score_ding")
		Fx.sparks(at, Color("ffd23f"), 4)
	if was < GOAL and score >= GOAL:
		Sfx.npc_greet("The Duck")
	_hud()


func _free_slot(i: int) -> void:
	var b: Dictionary = bubbles[i]
	b["live"] = false
	(b["hit"] as Area3D).collision_layer = 0


func _clear_all() -> void:
	for i in bubbles.size():
		_free_slot(i)
	if mmi != null:
		mmi.multimesh.visible_instance_count = 0
		mmi.visible = false
	set_physics_process(false)


## Wren left mid-game: no result, no reward, nothing lost.
func cancel() -> void:
	if phase != "on":
		return
	phase = ""
	_clear_all()
	MG.clear()
	Game.hud.toast("The bubbles drift away. The Duck will run another bath any time.")


func finish() -> void:
	if phase != "on":
		return
	phase = "end"
	_clear_all()
	MG.clear()
	var won := score >= GOAL
	var first := won and not Game.flag("bb_won")
	var best0 := best()
	if score > best0:
		Game.flags["bb_best"] = score
		Game.request_save()
	if first:
		Game.set_flag("bb_won")
		Game.add_glass(30)
		await Game.say([["The Duck", "QUACK!  QUACK QUACK!"], ["★", "The Duck is so clean it squeaks. It slides 30 {cur} across the suds to you."]])
	var again: bool = await MG.results(TITLE, {"score": "%d points" % score, "best": "%d points" % best(),
		"new_best": score > best0 and best0 > 0, "reward": Game.cur(REWARD) if first else "", "won": won,
		"note": "" if won else "Pop %d to win. The Duck believes in you." % GOAL})
	phase = ""
	if again and is_inside_tree():
		start()


# ------------------------------------------------------------------ pooled bits (made the first time it's played)

func _build() -> void:
	if mmi != null:
		return
	for i in POOL:
		var h := Hit.new()
		h.game = self
		h.idx = i
		h.collision_layer = 0
		h.collision_mask = 0
		h.monitoring = false
		var cs := CollisionShape3D.new()
		cs.shape = SphereShape3D.new()
		h.add_child(cs)
		add_child(h)
		bubbles.append({"live": false, "gold": false, "pos": Vector3.ZERO, "r": 0.8, "top": 0.0, "age": 0.0, "seed": 0.0, "tint": GOLD, "hit": h})
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = 2   # the sea is see-through too: bubbles draw over it
	sphere.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sphere
	mm.instance_count = POOL
	mm.visible_instance_count = 0
	mmi = MultiMeshInstance3D.new()
	mmi.name = "Bubbles"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-16, g - 2.0, -16), Vector3(32, 16, 32))
	add_child(mmi)


func _draw_all() -> void:
	var mm := mmi.multimesh
	var n := 0
	for b in bubbles:
		if not b["live"]:
			continue
		var s: float = float(b["r"]) * minf(0.25 + float(b["age"]) * 2.0, 1.0)
		mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * s), b["pos"]))
		mm.set_instance_color(n, b["tint"])
		n += 1
	mm.visible_instance_count = n
	mmi.visible = n > 0


## What swords, arrows, spins and the Spout hit: one per pool slot.
class Hit extends Area3D:
	var game
	var idx := 0

	func on_hit(_dmg: int, _from: Vector3, _how: String = "") -> void:
		game.pop(idx)


## Unshaded see-through soap: an ink rim and a fat white shine so it reads from
## the couch. Instance colour = tint, its alpha = how solid the middle is.
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
varying vec4 tint;
void vertex() {
	tint = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	float k = sin(TIME * 3.0 + float(INSTANCE_ID) * 1.7) * 0.05;
	VERTEX.xz *= 1.0 + k;
	VERTEX.y *= 1.0 - k;
}
void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.25, 0.65, f);
	float ink = smoothstep(0.54, 0.59, f);
	float shine = 1.0 - smoothstep(0.15, 0.2, distance(NORMAL.xy, vec2(-0.36, 0.42)));
	shine = max(shine, 1.0 - smoothstep(0.06, 0.1, distance(NORMAL.xy, vec2(0.4, -0.4))));
	vec3 col = mix(tint.rgb, vec3(1.0), rim * 0.2);
	col = mix(col, vec3(0.01, 0.015, 0.08), ink);
	col = mix(col, vec3(1.0), shine);
	ALBEDO = col;
	ALPHA = max(mix(mix(tint.a, 0.8, rim), 0.95, ink), shine);
}
"""
