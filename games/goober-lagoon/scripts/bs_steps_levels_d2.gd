extends RefCounted
## LEVELS-C tests for Dune chapter D2 (id 9, bs_m9.gd "SPICE CITADEL") and its boss BEEFO.
## Run: bs_test.tscn -- --steps=levels_d2      (shots: add --bsshot=<dir>)
## The same checks as levels_c (build, event sanity, every weapon, checkpoints, lock waves in
## their arenas, a god-mode run start -> end with the robot camel ride and the boss), plus:
## the campaign order puts D2 between M2 and M3, the desert placeholders map to real foes,
## and Beefo's scoop sweep is the only thing that hurts to touch.

const LC = preload("res://scripts/bs_steps_levels_c.gd")


static func run(t) -> void:
	LC.used = 0
	LC.budget = 9000
	var S = load("res://scripts/bs_save.gd")
	if S != null and "ORDER" in S:
		var order: Array = S.ORDER
		var i9 := order.find(9)
		t.ok(i9 > 0 and order[i9 - 1] == 2 and i9 + 1 < order.size() and order[i9 + 1] == 3, "d2: campaign order M2 -> D2 -> M3 (%s)" % str(order))
	var M = load("res://scripts/bs_m9.gd")
	var E = load("res://scripts/bs_enemies.gd")
	var kinds: Dictionary = E.all_kinds()
	var bad := ""
	for k in M.FOE_ALIAS.keys():
		if not kinds.has(k) and not kinds.has(M.FOE_ALIAS[k]):
			bad += " " + str(k)
	t.ok(bad == "", "d2: every desert foe is real or has a real placeholder%s" % bad)
	# DUNEFOES' roster has landed: D2 must use the real desert foes, not placeholders
	var miss := ""
	for k in ["shield_goon", "shield_trooper", "sand_trout", "spice_cultist", "harvester_drone", "thopter_goon"]:
		if not kinds.has(k):
			miss += " " + k
	t.ok(miss == "", "d2: the real desert foes are in the catalog%s" % miss)
	await LC._mission(t, 9)
	await _boss_rules(t)


static func _boss_rules(t) -> void:
	var main = t.main
	await t.start(1, "easy", 9)
	main.god = true
	var B = load("res://scripts/bs_boss_beefo.gd")
	var b = B.new()
	b.setup(Rect2(700.0, 0.0, 38.0, 18.0))
	await t.wait_phys(5)
	var harm := []
	for st in ["fight", "sweep", "sweep_hit", "sweep_back", "dizzy", "spice", "spray"]:
		b.state = st
		var n := 0
		for p in b.parts:
			if b.is_harmful(p):
				n += 1
		harm.append("%s:%d" % [st, n])
	t.ok(str(harm) == str(["fight:0", "sweep:0", "sweep_hit:1", "sweep_back:0", "dizzy:0", "spice:0", "spray:0"]), "d2: only the scoop sweep hurts to touch %s" % str(harm))
	var front := 0
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if bb.end.z > 0.05:
			front += 1
	t.ok(front == 0, "d2: Beefo's harvester draws behind the play plane (%d meshes in front)" % front)
	b.queue_free()
	main.god = false
	await t.wait_phys(5)
