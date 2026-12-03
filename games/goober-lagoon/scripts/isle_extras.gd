extends Node3D
## ISLAND EXTRAS (islandcontent agent): extra things to do on the hand-built
## islands. One node named "Extras" per island, a child of that island's node,
## added by world_islands.gd through
##   load("res://scripts/isle_extras.gd").attach_all(self)
## Each island's content lives in its own file (isle_extras_<island>.gd), which
## extends this one for the shared helpers. Everything is doable without
## tools. Flags are prefixed "xt_". Checks: island_extras_steps.gd.
## Perf: plain Toon meshes, no lights; _process returns early unless Wren is
## on that island (NEAR), and only an active mini-game ticks.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Side = preload("res://scripts/side_content.gd")
const Story = preload("res://scripts/story.gd")
const Fx = preload("res://scripts/fx.gd")
const CM = preload("res://scripts/char_models.gd")

const MODS := {
	"monkey": "res://scripts/isle_extras_monkey.gd",
	"sands": "res://scripts/isle_extras_sands.gd",
	"hoof": "res://scripts/isle_extras_hoof.gd",
	"disco": "res://scripts/isle_extras_disco.gd",
	"zoo": "res://scripts/isle_extras_zoo.gd",
	"lullaby": "res://scripts/isle_extras_lullaby.gd",
	"fort": "res://scripts/isle_extras_fort.gd",
	"veggie": "res://scripts/isle_extras_veggie.gd",
}
const G := 2.0
const NEAR := 140.0

var w                         # world_islands.gd
var isle: Node3D
var key := ""
var t := 0.0
var spots := {}               # key -> Side.Spot (tests poke these)
var npcs := {}                # key -> NPC
var bits := {}                # key -> Node3D
var st := {}                  # runtime state ("phase" = "" when idle)


## Builds every island's extras. Missing islands are skipped quietly.
static func attach_all(world) -> void:
	var isles := {
		"monkey": world.get("monkey_isle"), "sands": world.get("volley"), "hoof": world.get("hoofbeat"),
		"disco": world.get("beegee_isle"), "zoo": world.get("zoo_isle"), "lullaby": world.get("lullaby_isle"),
		"fort": world.get("battle_isle"), "veggie": world.get("veggie_isle"),
	}
	for k in MODS:
		var n = isles.get(k)
		if n == null or not is_instance_valid(n) or (n as Node).has_node("Extras"):
			continue   # staged boot: the islands near Gullhaven got theirs already
		var x = load(MODS[k]).new()
		x.name = "Extras"
		x.w = world
		x.isle = n
		x.key = k
		(n as Node3D).add_child(x)
		x.st["phase"] = ""
		x.build()
		x._late_snap()


## Tests / other scripts: this island's extras node (or null).
static func of(world, k: String):
	var n = world.get({"monkey": "monkey_isle", "sands": "volley", "hoof": "hoofbeat", "disco": "beegee_isle", "zoo": "zoo_isle", "lullaby": "lullaby_isle", "fort": "battle_isle", "veggie": "veggie_isle"}.get(k, ""))
	if n == null:
		return null
	return (n as Node).get_node_or_null("Extras")


## --only=XT : a screenshot of each island's extras (main._autoshot appends these).
## [key, focus (island-local), camera side offset (local)]
const VIEWS := [
	["XT1_hoof_stunts", "hoof", Vector3(-32, 2, 45), Vector3(2, 0, 8)],
	["XT2_disco_danceoff", "disco", Vector3(20, 2, 22), Vector3(-3, 0, 8)],
	["XT3_sands_clicky", "sands", Vector3(36, 2, 40), Vector3(-4, 0, 6)],
	["XT4_zoo_pim", "zoo", Vector3(8, 2, 53), Vector3(2, 0, 7)],
	["XT5_zoo_waddles", "zoo", Vector3(-50, 2, -30), Vector3(5, 0, 3)],
	["XT6_lullaby_sheep", "lullaby", Vector3(23, 2, 6), Vector3(2, 0, 9)],
	["XT7_monkey_stage", "monkey", Vector3(-34, 2, 20), Vector3(3, 0, 11)],
	["XT7b_monkey_race", "monkey", Vector3(0, 2, 92), Vector3(-1, 0, -21)],
	["XT8_fort_cannon", "fort", Vector3(-15, 2, 80), Vector3(-5, 0, -15)],
	["XT9_veggie_cookoff", "veggie", Vector3(-60, 2, 50), Vector3(-2, 0, 8)],
]


static func debug_views(main: Node3D) -> Array:
	var out: Array = []
	if main.world == null:
		return out
	for v in VIEWS:
		var x = of(main.world, str(v[1]))
		if x == null:
			continue
		var isl: Node3D = x.isle
		var to: Vector3 = isl.to_global(v[2])
		var from: Vector3 = isl.to_global(v[2] + v[3])
		var gy: float = x.ground_y(v[2] + v[3], 2.0)
		from.y = isl.to_global(Vector3(0, gy + 0.3, 0)).y
		to.y = isl.to_global(Vector3(0, x.ground_y(v[2], 2.0) + 1.0, 0)).y
		var look := to - from
		out.append({"name": v[0], "pos": from, "yaw": atan2(-look.x, -look.z), "pitch": -0.2, "face": atan2(look.x, look.z)})
	out.append_array(load("res://scripts/landmarks.gd").debug_views(main))   # --only=RD : readability views
	return out


func build() -> void:
	pass


func tick(_delta: float) -> void:
	pass


func busy() -> bool:
	return str(st.get("phase", "")) != ""


func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	if not busy() and isle.global_position.distance_to(p.global_position) > NEAR:
		return
	tick(delta)


# ====================================================================== helpers

func _late_snap() -> void:
	var tree := get_tree()   # the scene may be reloaded between the two waits
	await tree.physics_frame
	await tree.physics_frame
	if is_inside_tree():
		_snap_npcs()


## Stand every NPC (and anything in bits named "snap_*") on the ground below it.
func _snap_npcs() -> void:
	var space := get_world_3d().direct_space_state
	var all: Array = npcs.values()
	for k in bits:
		if str(k).begins_with("snap_"):
			all.append(bits[k])
	for n in all:
		var nd := n as Node3D
		if nd == null or not is_instance_valid(nd):
			continue
		var p := nd.global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p + Vector3(0, -12, 0), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			nd.global_position.y = float(hit.position.y)


## Ground height (island-local y) below a local point; `fallback` if nothing.
func ground_y(lp: Vector3, fallback: float = G) -> float:
	if not is_inside_tree():
		return fallback
	var gp := isle.to_global(lp)
	var q := PhysicsRayQueryParameters3D.create(Vector3(gp.x, 120.0, gp.z), Vector3(gp.x, -10.0, gp.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return isle.to_local(hit.position).y if not hit.is_empty() else fallback


func _spot(k: String, pos: Vector3, prompt: String, use: Callable, can: Callable = Callable(), radius: float = 2.2):
	var s = Side.Spot.new()
	s.prompt = prompt
	s.on_use = use
	s.can = can
	s.interact_radius = radius
	s.position = pos
	add_child(s)
	spots[k] = s
	return s


func _npc(k: String, who: String, look: Dictionary, pos: Vector3, talk: Callable):
	var n = w._npc(self, who, look, pos, talk)
	npcs[k] = n
	return n


func _sign(pos: Vector3, title: String, lines: Array, rot: float = 0.0) -> void:
	PropsScript.signpost(self, pos, title, lines, rot)


func _face(pos: Vector3, to: Vector3) -> float:
	var d := to - pos
	return rad_to_deg(atan2(d.x, d.z))


func _ploc() -> Vector3:
	return isle.to_local(Game.player.global_position)


func _near(pos: Vector3, d: float) -> bool:
	var q := _ploc()
	return Vector2(q.x - pos.x, q.z - pos.z).length() < d


func _glow(c: Color, e: float = 1.6) -> StandardMaterial3D:
	return Toon.mat(c, false, e)


func _pay(n: int, flag: String = "") -> void:
	Game.add_glass(n)
	Sfx.play("glass")
	if Game.hud:
		Game.hud.toast("+" + Game.cur(n))
	if flag != "":
		Game.set_flag(flag)
	Game.request_save()


## A trophy for Wren's house (house_decor.gd DECOR row whose "flag" is `flag`).
func _trophy(flag: String, title: String) -> void:
	if Game.flag(flag):
		return
	Game.set_flag(flag)
	Music.stinger("item_get")
	Game.request_save()
	await Game.say([["★ New trophy!", "You got the %s! It's waiting in your storage at home. (Decorate mode in Wren's house.)" % title]])


## Big label floating above the mini-game (hidden when idle).
func _label(k: String, pos: Vector3, size: int = 56, c: Color = Color("fff2a8")) -> Label3D:
	var l := Toon.sign_label(self, "", pos, size, c)
	l.visible = false
	bits[k] = l
	return l


func _set_timer(text: String) -> void:
	if Game.hud and Game.hud.has_method("set_timer"):
		Game.hud.set_timer(text)


func _begin(phase: String, lock: bool = false) -> void:
	st["phase"] = phase
	st["pt"] = 0.0
	st["locked"] = lock
	if lock:
		Game.lock()


func _finish() -> void:
	if bool(st.get("locked", false)):
		Game.unlock()
	st["locked"] = false
	st["phase"] = ""
	_set_timer("")


## Plays a pitched ding (0..7 = a major scale).
func _note(k: int) -> void:
	var s = Sfx._streams.get("score_ding") if "_streams" in Sfx else null
	if s == null:
		Sfx.play("pop")
		return
	var a := AudioStreamPlayer.new()
	a.stream = s
	a.bus = "SFX"
	a.pitch_scale = [1.0, 1.12, 1.26, 1.335, 1.5, 1.68, 1.89, 2.0][clampi(k, 0, 7)]
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)
