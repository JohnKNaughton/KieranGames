extends RefCounted
## POWER SNACKS tests (UPGRADES): catalog, pool/fusions, mods apply + un-apply, effects in the
## sandbox, the draft vote (1p, 4p tie wheel, double, reroll), screenshots.
## Run: bs_test.tscn -- --steps=snacks   (shots: -- --bsshot=<dir> --only=snacks)

const Snacks = preload("res://scripts/bs_snacks.gd")
const DRAFT := "res://scripts/bs_draft.gd"

const EFF_KEYS := ["arcade_life", "bombs_now", "puddle", "boomerang", "orbit", "chain", "crit", "disco", "shield",
	"buddy_revive", "dodge", "veh_armour", "veh_regen", "kill_heal", "huddle", "highfive", "tether", "rage",
	"sling_ring", "potluck", "jump_ring", "confetti_bomb", "boss_rain", "stomp", "cluster", "bomb_bounce",
	"bomb_regen", "exit_boom", "ride_heal", "captive_gift", "captive_cheer", "drone", "wobble", "mystery",
	"draft_cards", "draft_rerolls", "regen", "golden", "mirror", "kill_peas", "nuke", "bounce_split",
	"hug_boom", "huddle_range", "tether_chain", "land_ring", "puddle_big", "bomb_puddle", "cluster_gen",
	"shield_boom", "orbit_big", "revive_ring"]
const MOD_KEYS := ["dmg", "fire_rate", "bullet_speed", "bullet_size", "bullet_life", "move_speed", "jump",
	"gravity", "invuln", "respawn_time", "ammo", "grenade_r", "grenade_dmg", "cam_zoom", "hero_scale",
	"head_scale", "game_speed", "max_hp", "bombs", "bomb_max", "extra_shots", "pierce", "bounce", "split",
	"homing", "explode_r", "revive"]


static func run(t) -> void:
	await _catalog(t)
	await _icon_sheet(t)
	await _pool(t)
	await _apply(t)
	await _effects(t)
	await _draft(t)
	await _late_fight(t)
	Snacks.reset(t.main)


static func _catalog(t) -> void:
	var ids := {}
	var by_r := {"common": 0, "rare": 0, "sloppy": 0}
	var fusions := 0
	var bad := []
	for s in Snacks.ALL:
		var id := String(s["id"])
		if ids.has(id):
			bad.append("dup " + id)
		ids[id] = true
		if not by_r.has(String(s["rarity"])):
			bad.append("rarity " + id)
		else:
			by_r[String(s["rarity"])] += 1
		for k in (s.get("mods", {}) as Dictionary):
			if not MOD_KEYS.has(k):
				bad.append("mod key %s in %s" % [k, id])
		for k in (s.get("eff", {}) as Dictionary):
			if not EFF_KEYS.has(k):
				bad.append("eff key %s in %s" % [k, id])
		for r in s.get("requires", []):
			if not Snacks.exists(String(r)):
				bad.append("requires %s in %s" % [r, id])
		if Snacks.is_fusion(id):
			fusions += 1
		for f in ["name", "joke", "fx", "food", "tags"]:
			if not s.has(f):
				bad.append("field %s in %s" % [f, id])
		var u := String(s.get("unlock", ""))
		if u != "" and u != id:
			bad.append("unlock id %s" % id)
	print("  snacks: %d (common %d, rare %d, sloppy %d, fusions %d, unlockable %d)" % [Snacks.ALL.size(), by_r["common"], by_r["rare"], by_r["sloppy"], fusions, Snacks.unlockables().size()])
	t.ok(Snacks.ALL.size() >= 55, "catalog has 55+ snacks (%d)" % Snacks.ALL.size())
	t.ok(fusions >= 8, "8+ fusions (%d)" % fusions)
	t.ok(bad.is_empty(), "catalog fields/keys valid %s" % str(bad))
	var tex := Snacks.icon("hot_wings")
	t.ok(tex != null and tex.get_width() == 64, "icon() gives a 64 px texture")
	var all_ok := true
	for s in Snacks.ALL:
		if Snacks.icon(String(s["id"])) == null:
			all_ok = false
	t.ok(all_ok, "every snack has an icon")


## every icon on one sheet (screenshot only)
static func _icon_sheet(t) -> void:
	if not t.shooting:
		return
	var cl := CanvasLayer.new()
	cl.layer = 40
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(c)
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.get_viewport_rect().size), Color(0.1, 0.09, 0.2))
		var i := 0
		for s in Snacks.ALL:
			var pos := Vector2(40 + (i % 14) * 88, 40 + (i / 14) * 98)
			c.draw_circle(pos, 34, Snacks.RARITY_COL[String(s["rarity"])].darkened(0.4))
			Snacks.draw_icon(c, String(s["id"]), pos, 28)
			c.draw_string(ThemeDB.fallback_font, pos + Vector2(-40, 50), String(s["id"]).left(13), HORIZONTAL_ALIGNMENT_CENTER, 80, 10)
			i += 1)
	t.main.add_child(cl)
	await t.wait_phys(3)
	await t.shot("snacks_icons")
	cl.queue_free()


static func _pool(t) -> void:
	var p0 := Snacks.pool([], [], 1)
	t.ok(not p0.has("pinball_pierogi"), "fusion hidden without ingredients")
	t.ok(not p0.has("huddle_hotpot"), "co-op snack hidden solo")
	t.ok(not p0.has("golden_gobstopper"), "META-locked snack hidden by default")
	t.ok(Snacks.pool([], ["golden_gobstopper"], 1).has("golden_gobstopper"), "unlocked snack joins the pool")
	t.ok(Snacks.pool([], [], 2).has("huddle_hotpot"), "co-op snack offered with 2 heroes")
	t.ok(not Snacks.pool(["bouncy_beans"], [], 1).has("pinball_pierogi"), "fusion needs BOTH ingredients")
	t.ok(Snacks.pool(["bouncy_beans", "split_pea"], [], 1).has("pinball_pierogi"), "fusion appears with its ingredients")
	t.ok(not Snacks.pool(["boomerang_bagel"], [], 1).has("boomerang_bagel"), "stack 1 snack leaves the pool once owned")
	t.ok(Snacks.pool(["hot_wings", "hot_wings"], [], 1).has("hot_wings"), "stackable snack stays until max")
	if ResourceLoader.exists("res://scripts/bs_meta.gd"):
		var M = load("res://scripts/bs_meta.gd")
		if M != null and M.has_method("pack_map"):
			var pm: Dictionary = M.pack_map()
			var n := 0
			var empty := 0
			for k in pm.keys():
				n += (pm[k] as Array).size()
				if (pm[k] as Array).is_empty():
					empty += 1
			t.ok(n == Snacks.unlockables().size(), "META pack_map holds every locked snack (%d/%d)" % [n, Snacks.unlockables().size()])
			t.ok(empty == 0, "every Slop Lab snack pack has snacks (%d empty)" % empty)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var h: Array = Snacks.roll(3, [], [], 1, rng, 1)
	t.ok(h.size() == 3 and h[0] != h[1] and h[1] != h[2] and h[0] != h[2], "roll gives 3 distinct cards")
	# fusions are favoured once ready
	var fus := 0
	for i in 40:
		if Snacks.roll(3, ["bouncy_beans", "split_pea"], [], 1, rng, 3).has("pinball_pierogi"):
			fus += 1
	t.ok(fus >= 15, "a ready fusion shows up often (%d/40)" % fus)


static func _apply(t) -> void:
	var m = t.main
	await t.start(2, "easy", 0)
	Snacks.reset(m)
	m.mods["dmg"] = 1.5          # someone else's (META) share must survive
	m.mods["bombs"] = 2
	var base: Dictionary = m.mods.duplicate()
	var bad := []
	for s in Snacks.ALL:
		var id := String(s["id"])
		Snacks.give(m, id)
		if not Snacks.owned(m).has(id) and String(id) != "mystery_meat":
			bad.append("not owned " + id)
		for k in (s.get("mods", {}) as Dictionary):
			if String(id) == "mystery_meat":
				continue
			var exp := float(base.get(k, 1.0 if Snacks.MULT.has(k) else 0.0))
			exp = exp * float(s["mods"][k]) if Snacks.MULT.has(k) else exp + float(s["mods"][k])
			if absf(float(m.mod(k, 1.0 if Snacks.MULT.has(k) else 0.0)) - exp) > 0.001:
				bad.append("%s %s=%s want %s" % [id, k, m.mods.get(k), exp])
		Snacks.reset(m)
		if m.mods.size() != base.size() or absf(float(m.mods.get("dmg", 0)) - 1.5) > 0.001 or int(m.mods.get("bombs", 0)) != 2:
			bad.append("reset leaves %s after %s" % [str(m.mods), id])
			m.mods = base.duplicate()
	t.ok(bad.is_empty(), "every snack applies and un-applies its mods cleanly %s" % str(bad.slice(0, 4)))
	# stacking everything at once, then a reset, also restores
	for s in Snacks.ALL:
		Snacks.give(m, String(s["id"]))
	t.ok(Snacks.owned(m).size() > 50, "eat the whole menu (%d)" % Snacks.owned(m).size())
	t.ok(Snacks.describe_owned(m).size() > 40, "describe_owned lists them")
	await t.wait_phys(20)
	Snacks.reset(m)
	t.ok(m.mods.size() == base.size() and absf(float(m.mods.get("dmg", 0)) - 1.5) < 0.001, "full-menu reset restores mods")
	m.mods.erase("dmg")
	m.mods.erase("bombs")
	# a reset_mods() mid-run is noticed at the next mission start
	Snacks.give(m, "hot_wings")
	m.reset_mods()
	m.emit_hook("mission_start", {"idx": 0})
	t.ok(absf(float(m.mod("dmg", 1.0)) - 1.25) < 0.001, "share re-written after someone's reset_mods()")
	Snacks.reset(m)
	t.ok(m.mods.is_empty(), "mods empty after reset (%s)" % str(m.mods))


static func _foe(t, at: Vector3, kind: String = "airlock_blob") -> Node:
	var e = t.main.spawn_enemy(kind, at)
	if e != null:
		e.set("touch_dmg", 0)
	return e


static func _effects(t) -> void:
	var m = t.main
	await t.start(2, "easy", 0)
	Snacks.reset(m)
	var fx: Node = Snacks.fx(m)
	var p0 = t.player(0)
	var p1 = t.player(1)
	var gy: float = m.mission.ground_y(p0.global_position.x)
	var base_x: float = p0.global_position.x
	# --- bounce: a hero shot fired into the floor comes back up
	Snacks.give(m, "bouncy_beans")
	m.bullets.spawn(Vector3(base_x + 2.0, gy + 2.0, 0), Vector3(0, -30, 0), "pea", 0, p0)
	var bd: Dictionary = m.bullets.b.back()
	var up: bool = await t.wait_until(func(): return (bd["v"] as Vector3).y > 0.0, 30)
	t.ok(up, "bouncy beans: shots bounce off the floor")
	Snacks.reset(m)
	# --- huddle: buddy near = harder shots
	Snacks.give(m, "huddle_hotpot")
	t.put(0, Vector3(base_x, gy + 0.1, 0))
	t.put(1, Vector3(base_x - 1.5, gy + 0.1, 0))
	await t.wait_phys(2)
	m.bullets.spawn(Vector3(base_x, gy + 1.0, 0), Vector3(30, 0, 0), "pea", 0, p0)
	var hd: Dictionary = m.bullets.b.back()
	await t.wait_phys(1)
	t.ok(float(hd["dmg"]) > 1.3, "huddle hotpot boosts damage near a buddy (%.2f)" % float(hd["dmg"]))
	t.put(1, Vector3(base_x - 12.0, gy + 0.1, 0))
	await t.wait_phys(1)
	m.bullets.spawn(Vector3(base_x, gy + 1.0, 0), Vector3(30, 0, 0), "pea", 0, p0)
	var hd2: Dictionary = m.bullets.b.back()
	await t.wait_phys(1)
	t.ok(float(hd2["dmg"]) < 1.05, "no huddle boost when apart (%.2f)" % float(hd2["dmg"]))
	Snacks.reset(m)
	# --- high five heals
	Snacks.give(m, "high_five_fries")
	p0.hp = 2
	p1.hp = 2
	t.put(0, Vector3(base_x, gy + 0.1, 0))
	t.put(1, Vector3(base_x + 0.3, gy + 0.1, 0))
	var hf: bool = await t.wait_until(func(): return int(p0.hp) == 3 and int(p1.hp) == 3, 30)
	t.ok(hf, "high-five fries: bumping heals both")
	Snacks.reset(m)
	# --- revive (second helping)
	Snacks.give(m, "second_helping")
	m.revives_used = 0
	for i in 8:
		if int(m.revives_used) >= 1:
			break
		p0.invuln = 0.0
		p0.bs_hit(1.0, p0.global_position, "test", null)
	t.ok(bool(p0.alive) and int(m.revives_used) == 1, "second helping: a hero who'd go down is revived")
	Snacks.reset(m)
	await t.wait_until(func(): return bool(p0.alive) and bool(p1.alive), 300)
	await t.wait_phys(5)
	# --- bubble shield blocks one enemy shot
	Snacks.give(m, "bubble_tea")
	t.put(0, Vector3(base_x, gy + 0.1, 0))
	p0.invuln = 0.0
	p0.hp = p0.max_hp
	await t.wait_phys(2)
	var hp0 := int(p0.hp)
	m.bullets.spawn(Vector3(base_x + 3.0, gy + 1.0, 0), Vector3(-12, 0, 0), "enemy", 1, null)
	await t.wait_phys(30)
	t.ok(int(p0.hp) == hp0 and int(fx.stats["shield_pops"]) >= 1, "bubble tea: the shield pops instead of a heart")
	Snacks.reset(m)
	# --- jump ring
	Snacks.give(m, "jumping_jellybeans")
	var n0: int = m.bullets.count()
	m.emit_hook("jump", {"player": p0, "pos": p0.global_position})
	t.ok(m.bullets.count() >= n0 + 8, "jumping jellybeans: a jump fires a ring")
	Snacks.reset(m)
	# --- tether zaps a foe between two heroes
	m.god = true
	m.bullets.clear()
	Snacks.give(m, "tether_taffy")
	t.put(0, Vector3(base_x, gy + 0.1, 0))
	t.put(1, Vector3(base_x + 8.0, gy + 0.1, 0))
	var foe := _foe(t, Vector3(base_x + 4.0, gy + 0.1, 0))
	await t.wait_phys(2)
	var fhp := float(foe.hp) if foe != null else 0.0
	var zapped: bool = await t.wait_until(func(): return int(fx.stats["tether_zaps"]) > 0 and (not is_instance_valid(foe) or float(foe.hp) < fhp), 120)
	t.ok(foe != null and zapped and int(fx.stats["tether_zaps"]) > 0, "tether taffy zaps a foe between buddies")
	Snacks.reset(m)
	# --- goo puddle hurts a foe standing in it
	Snacks.give(m, "goo_gravy")
	var foe2 := _foe(t, Vector3(base_x + 20.0, gy + 0.1, 0))
	await t.wait_phys(3)
	if foe2 != null and is_instance_valid(foe2):
		var h2 := float(foe2.hp)
		fx._puddle(Vector3(foe2.global_position.x, gy + 0.2, 0))
		var hurt2: bool = await t.wait_until(func(): return not is_instance_valid(foe2) or float(foe2.hp) < h2, 60)
		t.ok(hurt2, "goo gravy puddle hurts a foe in it")
	else:
		t.ok(false, "goo gravy: test foe spawned")
	Snacks.reset(m)
	# --- orbiters show up (2 per hero) and bonk
	Snacks.give(m, "orbit_olives")
	await t.wait_phys(3)
	t.ok(fx._orb_mm != null and fx._orb_mm.multimesh.visible_instance_count == 4, "orbiting olives: 2 per hero")
	Snacks.reset(m)
	await t.wait_phys(2)
	t.ok(fx._orb_mm == null or fx._orb_mm.multimesh.visible_instance_count == 0, "orbiters gone after reset")
	# --- popcorn grenades cluster
	Snacks.give(m, "popcorn_grenades")
	m.bullets.spawn(Vector3(base_x + 6.0, gy + 3.0, 0), Vector3(2, 4, 0), "goo", 0, p0, 8.0)
	var cl: bool = await t.wait_until(func(): return int(fx.stats["clusters"]) >= 1, 200)
	t.ok(cl, "popcorn grenades burst into minis")
	Snacks.reset(m)
	# --- boomerang turns around
	Snacks.give(m, "boomerang_bagel")
	m.bullets.spawn(Vector3(base_x, gy + 6.0, 0), Vector3(30, 0, 0), "pea", 0, p0)
	var bm: Dictionary = m.bullets.b.back()
	var turned: bool = await t.wait_until(func(): return bm.has("snk_turned"), 120)
	t.ok(turned and (bm["v"] as Vector3).x < 0.0, "boomerang bagel: shots swing back")
	Snacks.reset(m)
	# --- buddy soup: going down near a buddy = quick pop back
	m.god = false
	Snacks.give(m, "buddy_soup")
	t.put(0, Vector3(base_x, gy + 0.1, 0))
	t.put(1, Vector3(base_x + 1.5, gy + 0.1, 0))
	await t.wait_phys(2)
	p1.invuln = 0.0
	p1.hp = 1
	p1.bs_hit(1.0, p1.global_position, "test", null)
	var back: bool = await t.wait_until(func(): return bool(p1.alive), 60)
	t.ok(back and int(fx.stats["buddy_revives"]) >= 1, "buddy soup: back in under a second")
	Snacks.reset(m)
	# --- crit + chain on hits
	m.god = true
	Snacks.give(m, "crit_crackers")
	Snacks.give(m, "crit_crackers")
	Snacks.give(m, "crit_crackers")
	Snacks.give(m, "chain_chili")
	var fa := _foe(t, Vector3(base_x + 9.0, gy + 0.1, 0))
	var fb := _foe(t, Vector3(base_x + 11.0, gy + 0.1, 0))
	await t.wait_phys(2)
	for i in 30:
		if fa != null and is_instance_valid(fa):
			m.bullets.spawn(Vector3(base_x + 6.0, fa.global_position.y + 1.0, 0), Vector3(30, 0, 0), "pea", 0, p0)
		await t.wait_phys(2)
	t.ok(int(fx.stats["chains"]) > 0, "chain chili zaps a nearby foe (%d)" % int(fx.stats["chains"]))
	t.ok(int(fx.stats["crits"]) > 0, "crit crackers crit (%d)" % int(fx.stats["crits"]))
	Snacks.reset(m)
	m.god = false


static func _press_until(t, d, dev: int, key: String, cond: Callable, steps: int = 200) -> bool:
	for i in steps:
		if cond.call():
			return true
		if i % 6 == 0:
			d.pads.press(dev, key, 2)
		await t.wait_phys(1)
	return bool(cond.call())


static func _draft(t) -> void:
	var m = t.main
	if not ResourceLoader.exists(DRAFT):
		t.ok(false, "bs_draft.gd exists")
		return
	# --- solo: one voter presses ✕
	await t.start(1, "easy", 0)
	var d = load(DRAFT).new()
	m.add_child(d)
	d.open(m, "start", {"seed": 3, "double": false})
	t.ok(d.voters.size() == 1 and d.hand.size() == 3, "solo draft: 1 voter, 3 cards")
	await t.wait_until(func(): return d.state == "vote", 120)
	await t.shot("snacks_draft_1p")
	var res := [null]
	d.done.connect(func(pk): res[0] = pk)
	var dev: int = int(d.voters[0]["device"])
	await _press_until(t, d, dev, "right", func(): return int(d.voters[0]["cur"]) == 1, 30)
	await _press_until(t, d, dev, "ok", func(): return res[0] != null, 400)
	t.ok(res[0] != null and (res[0] as Array).size() == 1, "solo draft picks 1 snack")
	t.ok(res[0] != null and Snacks.owned(m).size() == 1 and Snacks.owned(m)[0] == res[0][0], "the pick is eaten")
	# --- 4 players: 2-2 tie spins the wheel
	await t.start(4, "easy", 0)
	Snacks.reset(m)
	d = load(DRAFT).new()
	m.add_child(d)
	d.open(m, "clear", {"seed": 11, "double": false, "mission": 2})
	t.ok(d.voters.size() == 4, "4p draft: 4 voters")
	await t.wait_until(func(): return d.state == "vote", 120)
	d.vote(int(d.voters[0]["device"]), 0, false)
	d.vote(int(d.voters[1]["device"]), 1, false)
	d.vote(int(d.voters[2]["device"]), 1, true)
	d.vote(int(d.voters[3]["device"]), 2, false)
	await t.wait_phys(3)
	await t.shot("snacks_draft_4p")
	var res2 := [null]
	d.done.connect(func(pk): res2[0] = pk)
	var h0: Array = d.hand.duplicate()
	d.vote(int(d.voters[0]["device"]), 0)
	d.vote(int(d.voters[1]["device"]), 1)
	d.vote(int(d.voters[2]["device"]), 1)
	d.vote(int(d.voters[3]["device"]), 0)
	var wheel: bool = await t.wait_until(func(): return d.state == "wheel", 30)
	t.ok(wheel, "a 2-2 tie spins the wheel")
	if wheel:
		await t.wait_phys(70)
		await t.shot("snacks_draft_wheel")
	await t.wait_until(func(): return res2[0] != null, 600)
	t.ok(res2[0] != null and (h0.slice(0, 2).has(res2[0][0])), "the wheel picks one of the tied cards")
	# majority beats the rest
	d = load(DRAFT).new()
	m.add_child(d)
	d.open(m, "clear", {"seed": 5, "double": false, "mission": 2})
	await t.wait_until(func(): return d.state == "vote", 120)
	var h1: Array = d.hand.duplicate()
	var res3 := [null]
	d.done.connect(func(pk): res3[0] = pk)
	d.vote(int(d.voters[0]["device"]), 2)
	d.vote(int(d.voters[1]["device"]), 2)
	d.vote(int(d.voters[2]["device"]), 2)
	d.vote(int(d.voters[3]["device"]), 0)
	await t.wait_until(func(): return res3[0] != null, 400)
	t.ok(res3[0] != null and res3[0][0] == h1[2], "most votes wins (3 vs 1)")
	# --- double snack round + reroll
	d = load(DRAFT).new()
	m.add_child(d)
	d.open(m, "clear", {"seed": 9, "double": true, "rerolls": 1, "mission": 3})
	await t.wait_until(func(): return d.state == "vote", 120)
	t.ok(d._tiles() == d.hand.size() + 1, "reroll tile shows while rerolls remain")
	var before: Array = d.hand.duplicate()
	for v in d.voters:
		d.vote(int(v["device"]), d.hand.size())
	await t.wait_until(func(): return d.state == "vote" and d.hand != before, 200)
	t.ok(d.rerolls == 0 and d.hand != before, "REROLL deals a fresh hand")
	var res4 := [null]
	d.done.connect(func(pk): res4[0] = pk)
	for r in 2:
		await t.wait_until(func(): return d.state == "vote", 300)
		for v in d.voters:
			d.vote(int(v["device"]), 0)
		await t.wait_until(func(): return d.state != "vote", 60)
	await t.wait_until(func(): return res4[0] != null, 600)
	t.ok(res4[0] != null and (res4[0] as Array).size() == 2, "DOUBLE SNACK round picks two")
	# auto double after M3 / M5
	var d5 = load(DRAFT).new()
	m.add_child(d5)
	d5.open(m, "clear", {"mission": 5, "apply": false})
	t.ok(d5.double, "after Mission 5 is a DOUBLE SNACK round")
	d5._close()
	var ds = load(DRAFT).new()
	m.add_child(ds)
	ds.open(m, "start", {"apply": false})
	t.ok(not ds.double, "the run-start draft is a single pick")
	ds._close()
	Snacks.reset(m)


## a heavily stacked late-game fight, to LOOK at readability
static func _late_fight(t) -> void:
	var m = t.main
	await t.start(4, "easy", 0)
	Snacks.reset(m)
	m.god = true
	for id in ["hot_wings", "hot_wings", "turbo_taco", "turbo_taco", "bouncy_beans", "split_pea", "pinball_pierogi",
			"homing_hummus", "popcorn_rounds", "seeker_sausages", "orbit_olives", "tether_taffy", "huddle_hotpot",
			"goo_gravy", "disco_donut", "bubble_tea", "double_dip", "confetti_cake", "jumping_jellybeans", "kebab_skewer"]:
		Snacks.give(m, id)
	var p0 = t.player(0)
	var gy: float = m.mission.ground_y(p0.global_position.x)
	var x0: float = p0.global_position.x
	for i in 4:
		t.put(i, Vector3(x0 + i * 2.2, gy + 0.1, 0))
	await t.wait_phys(170)   # let the mission card clear
	for k in 6:
		_foe(t, Vector3(x0 + 10.0 + k * 1.5, gy + 0.1, 0), "goon_grunt")
	for k in 50:
		for i in 4:
			t.hold(i, "fire", true)
			if k % 10 == 0:
				t.press(i, "jump")
		if k % 6 == 0:
			for j in 3:
				m.bullets.spawn(Vector3(x0 + 14.0, gy + 1.0 + j, 0), Vector3(-9, 0, 0), "enemy", 1, null)
		await t.wait_phys(1)
	await t.shot("snacks_late_fight")
	for i in 4:
		t.hold(i, "fire", false)
	t.ok(m.bullets.count() <= 320, "bullet cap holds in a stacked fight (%d)" % m.bullets.count())
	m.god = false
	Snacks.reset(m)
