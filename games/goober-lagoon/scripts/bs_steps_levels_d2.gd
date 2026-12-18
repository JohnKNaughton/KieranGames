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
	await _munch_fade(t)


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
	# QA6 C-5: the dizzy window is shown on screen
	if main.mission != null:
		main.mission.started = false    # freeze D2's own events; we only want Beefo's arena
	main.cam.snap_lock(700.0, 738.0)
	main.players[0].global_position = Vector3(712.0, 0.5, 0.0)
	if t.shooting:
		await t.wait_phys(300)    # let the mission banner clear for the shots
	b.state = "fight"
	b.go("dizzy")
	await t.wait_phys(40)
	await t.shot("d2_dizzy_sign")
	t.ok(b.hit_sign.visible and b.p_cab.mul > 1.0 and b.p_hull.mul >= 1.0, "d2: dizzy Beefo shows HIT HIM NOW! (cab x%.1f, hull x%.1f)" % [b.p_cab.mul, b.p_hull.mul])
	# QA6 F-4: the sweep leaves a safe pocket at the left wall
	b.go("sweep")
	await t.wait_phys(3)
	await t.shot("d2_sweep_safe")
	var reach: float = b.global_position.x + b.sweep_to - 2.2
	t.ok(reach >= 704.5 and b.safe_sign.visible, "d2: the scoop sweep stops short of the wall (reaches x %.1f; SAFE! shown %s)" % [reach, b.safe_sign.visible])
	# QA6 L-2: a hero behind the harvester gets out again
	b.state = "fight"
	b.plan = ["spice", "spice", "spice", "spice"]
	var pl = main.players[0]
	pl.global_position = Vector3(737.0, 0.5, 0.0)
	pl.velocity = Vector3.ZERO
	for i in 6 * 60:
		t.hold(0, "right", i % 40 < 30)    # a stubborn kid even holds RIGHT
		await t.wait_phys(1)
	t.hold(0, "right", false)
	var px: float = pl.global_position.x
	t.ok(px < b.global_position.x + 4.6 and px > 700.0, "d2: a hero behind Beefo is shoved back out (x %.1f, hull right edge %.1f)" % [px, b.global_position.x + 5.5])
	main.cam.unlock()
	# QA6 C-1: the Baron's escape fires only after the boss lock lifts
	var M = load("res://scripts/bs_m9.gd")
	var re := RegEx.create_from_string("\"x\": ARENA\\.end\\.x \\+ ([0-9.]+), \"type\": \"call\", \"fn\": _baron_escape")
	var hit := re.search(FileAccess.get_file_as_string("res://scripts/bs_m9.gd"))
	var esc: float = M.ARENA.end.x + (float(hit.get_string(1)) if hit != null else 0.0)
	t.ok(esc > M.ARENA.end.x + 0.5, "d2: the Baron escapes after Beefo, not during his intro (event x %.1f)" % esc)
	b.queue_free()
	main.god = false
	await t.wait_phys(5)


## QA7 V-2 (M7): a hero overlapping Madame Munch's bright glove makes it fade (fade_overlap).
static func _munch_fade(t) -> void:
	var main = t.main
	await t.start(1, "easy", 7)
	main.god = true
	if main.mission != null:
		main.mission.started = false
	var A := Rect2(842.0, 0.0, 36.0, 18.0)
	main.cam.snap_lock(A.position.x, A.end.x)
	var b = load("res://scripts/bs_boss_true.gd").new()
	b.setup(A)
	await t.wait_phys(60 * 9)    # her rise and intro talk
	b.position.y = 0.0
	var pl = main.players[0]
	var hb: Vector3 = b.hand_b.global_position
	pl.global_position = Vector3(hb.x, hb.y - 0.9, 0.0)    # her open glove, about mid-body on the hero
	pl.velocity = Vector3.ZERO
	var faded := 0
	for i in 30:
		pl.global_position = Vector3(hb.x, hb.y - 0.9, 0.0)
		await t.wait_phys(1)
		faded = maxi(faded, b.view_faded())
	t.ok(b.fade_overlap.size() > 0 and faded > 0, "m7: a hero on Munch's glove fades her bright parts (%d meshes)" % faded)
	b.queue_free()
	main.cam.unlock()
	main.god = false
	await t.wait_phys(5)
