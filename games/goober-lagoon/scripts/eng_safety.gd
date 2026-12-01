extends Node
## Soft-lock guard for dungeons. Keep interiors float high above the sea
## (y > 60) and the Citadel sits at (160, 0, 160). Puzzles there need arrows
## and bombs, so if Wren runs dry inside one, drop a small refill at her feet
## (like a Zelda pot that always has what you need). Throttled.

const PropsScript = preload("res://scripts/props.gd")
const CITADEL := Vector3(160, 0, 160)

var t := 3.0
var cool := {"arrows": 0.0, "bombs": 0.0}


func _init() -> void:
	name = "EngSafety"


func _process(delta: float) -> void:
	for k in cool:
		cool[k] = maxf(0.0, cool[k] - delta)
	t -= delta
	if t > 0.0:
		return
	t = 2.0
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat or not Game.can_act():
		return
	var gp: Vector3 = p.global_position
	var in_keep := gp.y > 60.0
	var in_cit := Game.flag("citadel_up") and Vector2(gp.x - CITADEL.x, gp.z - CITADEL.z).length() < 45.0
	if not (in_keep or in_cit) or not p.is_on_floor():
		return
	var f: Vector3 = p._facing() if p.has_method("_facing") else Vector3.FORWARD
	if Game.has("bow") and Game.arrows <= 0 and cool["arrows"] <= 0.0:
		cool["arrows"] = 25.0
		PropsScript.drop(gp + f * 1.5 + Vector3(0, 0.4, 0), "arrows")
		PropsScript.drop(gp + f * 1.5 + Vector3(0.6, 0.4, 0), "arrows")
		Game.hud.toast("A bundle of arrows clatters out of a crack in the wall.", 2.5)
	if Game.has("bombs") and Game.bombs <= 0 and cool["bombs"] <= 0.0:
		cool["bombs"] = 25.0
		PropsScript.drop(gp + f * 1.5 + Vector3(-0.6, 0.4, 0), "bombs")
		Game.hud.toast("A bomb rolls out from behind a loose stone.", 2.5)


## Quitting: drop the static mesh/material caches (Toon, Fx, Grass ...) while
## the rendering server is still alive. Freeing them after shutdown is what
## made the game crash on exit. Skipped on Continue (the scene reloads).
func _exit_tree() -> void:
	if Game.pending_continue:
		return
	# background work first: sound / music renders and LOD jobs still running
	# on worker threads would touch the caches freed below (crash on quit)
	for a in ["Sfx", "Music"]:
		var al = get_tree().root.get_node_or_null(a) if is_inside_tree() else null
		if al and al.has_method("_exit_tree"):
			al._exit_tree()   # sets _quitting and waits for its tasks (safe to run twice)
	clear_static_caches()


static func clear_static_caches() -> int:
	load("res://scripts/gfx_mesh.gd").wait_lods()
	var n := 0
	var dir := DirAccess.open("res://scripts")
	if dir == null:
		return 0
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var path := "res://scripts/" + f
		if not ResourceLoader.has_cached(path):
			continue
		var sc: GDScript = load(path)
		if sc == null:
			continue
		for line in sc.source_code.split("\n"):
			if not line.begins_with("static var "):
				continue
			var nm := line.substr(11).split(" ")[0].split(":")[0].strip_edges()
			var v = sc.get(nm)
			if v is Dictionary:
				sc.set(nm, {})
				n += 1
			elif v is Array:
				sc.set(nm, [])
				n += 1
			elif v is Object:
				sc.set(nm, null)
				n += 1
	return n
