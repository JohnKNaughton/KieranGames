extends RefCounted
## HATS tests (`-- --steps=hats`). Uses TEST save files (never the player's hats, profile or friends).
##   - the catalog: ~20 hats + 4 skins; every hat builds; free / earned / Lab-bought rules
##   - every hero (roster + secret) wears a hat on its Head: centred on the head top, sensible
##     scale, follows Big Head; every skin recolours every hero but keeps the slot colour
##   - unlocks: feats, friends found, runs won, true finale; buying spends Goo Jars once
##   - picks are saved per hero (reload from disk), locked picks read back as none/classic,
##     bs_heroes.build wears the pick (so in-game / lineup / podium / brawl all show it)
##   - the lobby: ▲ to the HAT / SKIN rows, ◀ ▶ changes + saves, ▼▼ back, ▼ = P1 difficulty
##   - the Slop Lab HATS page: ✕ buys a hat with jars
## Shots (--bsshot): hats_lobby, hats_lab.

const TEST_HATS := "user://bioslop_hats_TEST.json"
const TEST_META := "user://bioslop_meta_HATSTEST.json"
const TEST_FRIENDS := "user://bioslop_friends_HATSTEST.json"


class Poller extends Node:
	var pads

	func _process(delta: float) -> void:
		if pads != null:
			pads.poll(minf(delta, 0.1))


static func _tap(t, pads, key: String, dev: int = -1) -> void:
	pads.press(dev, key, 1)
	var n := 0
	while n < 60 and ((pads.fake.get(dev, {}) as Dictionary).has(key)):
		await t.main.get_tree().process_frame
		n += 1
	await t.main.get_tree().process_frame
	await t.main.get_tree().process_frame


static func run(t) -> void:
	var Hats = load("res://scripts/bs_hats.gd")
	var Meta = load("res://scripts/bs_meta.gd")
	var G = load("res://scripts/bs_grotto.gd")
	var H = load("res://scripts/bs_heroes.gd")
	var R = load("res://scripts/bs_roster.gd")
	var MH = load("res://scripts/bs_meta_heroes.gd") if ResourceLoader.exists("res://scripts/bs_meta_heroes.gd") else null
	var old_hats: String = Hats.save_path
	var old_meta: String = Meta.path
	var old_friends: String = G.save_path
	Hats.save_path = TEST_HATS
	Hats.reset_save()
	Meta.path = TEST_META
	Meta.reset()
	G.save_path = TEST_FRIENDS
	G.reset_save()
	await t.start(1, "easy", 0)

	# ---------------------------------------------------------- catalog
	var hats: Array = Hats.hat_ids()
	t.ok(hats[0] == "none" and hats.size() - 1 >= 18 and hats.size() - 1 <= 24, "hats: %d hats in the catalog (+ none)" % (hats.size() - 1))
	t.ok(Hats.skin_ids()[0] == "classic" and Hats.SKINS.size() >= 4 and Hats.SKINS.size() <= 5, "hats: classic + %d colour swaps" % (Hats.SKINS.size() - 1))
	var free := []
	var earned := []
	var bought := []
	for h in Hats.HATS:
		var how: Dictionary = h["how"]
		if how.is_empty():
			free.append(h["id"])
		elif how.has("jars"):
			bought.append(h["id"])
		else:
			earned.append(h["id"])
	t.ok(free.size() >= 4 and earned.size() >= 6 and bought.size() >= 6, "hats: %d free, %d earned, %d in the Lab" % [free.size(), earned.size(), bought.size()])
	var bad_build := []
	for id in hats:
		var hm: Node3D = Hats.HM.build(str(id))
		var meshes := 0
		var st: Array = [hm]
		while not st.is_empty():
			var n: Node = st.pop_back()
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				meshes += 1
			st.append_array(n.get_children())
		if (id != "none" and meshes == 0) or (id == "none" and meshes != 0):
			bad_build.append(id)
		hm.free()
	t.ok(bad_build.is_empty(), "hats: every hat builds a model %s" % str(bad_build))
	var no_how := []
	for id in hats + Hats.skin_ids():
		if Hats.how_text(str(id)) == "???":
			no_how.append(id)
	t.ok(no_how.is_empty(), "hats: every hat/skin says how to get it %s" % str(no_how))

	# ---------------------------------------------------------- fit on every hero
	var ids: Array = R.ids().duplicate()
	if MH != null:
		for e in MH.ROSTER:
			ids.append(str(e["id"]))
	var root := Node3D.new()
	t.main.add_child(root)
	var fit_bad := []
	var big_bad := []
	var skin_bad := []
	var slot_bad := []
	for i in ids.size():
		var id := str(ids[i])
		var col: Color = R.SLOT_COLORS[i % 4]
		var rig: Node3D = H.build(id, col)
		root.add_child(rig)
		rig.position = Vector3(i * 3.0, 0, 0)
		Hats.dress(rig, "crown", "classic", col)
		var head: Node3D = rig.get("head")
		var hat: Node3D = head.get_node_or_null("Hat") if head != null else null
		if hat == null:
			fit_bad.append(id + ":nohat")
			continue
		var a: Dictionary = Hats.anchor(rig)
		var hm := head.get_node_or_null("HeadMesh") as MeshInstance3D
		if hm != null:
			var bb: AABB = hm.transform * hm.mesh.get_aabb()
			var hp: Vector3 = hat.position
			if absf(hp.y - bb.end.y) > 0.2 or absf(hp.x - bb.get_center().x) > 0.2 or float(a["scale"]) < 0.55 or float(a["scale"]) > 1.35:
				fit_bad.append("%s y%.2f/top%.2f s%.2f" % [id, hp.y, bb.end.y, float(a["scale"])])
		# Big Head: the hat rides the head
		var g0: float = hat.global_transform.basis.get_scale().x
		rig.set_head_scale(2.0)
		var g1: float = hat.global_transform.basis.get_scale().x
		rig.set_head_scale(1.0)
		if absf(g1 / maxf(0.001, g0) - 2.0) > 0.05:
			big_bad.append(id)
		# skins: something changes, the slot colour stays
		for sid in ["berry", "mint", "midnight"]:
			Hats.dress(rig, "crown", sid, col)
			var changed := 0
			var slot_left := 0
			for mi in Hats._body_meshes(rig):
				var orig: Mesh = mi.get_meta("bs_skin_orig") if mi.has_meta("bs_skin_orig") else mi.mesh
				if not (orig is ArrayMesh) or not ((mi as MeshInstance3D).mesh is ArrayMesh):
					continue
				var c0: PackedColorArray = (orig as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
				var c1: PackedColorArray = ((mi as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
				for k in mini(c0.size(), c1.size()):
					if not c0[k].is_equal_approx(c1[k]):
						changed += 1
					elif c0[k].is_equal_approx(col):
						slot_left += 1
			if changed < 20:
				skin_bad.append("%s/%s:%d" % [id, sid, changed])
			if slot_left == 0 and sid == "berry":
				slot_bad.append(id)
		Hats.dress(rig, "none", "classic", col)
		if head.get_node_or_null("Hat") != null:
			fit_bad.append(id + ":hat stayed")
	t.ok(fit_bad.is_empty(), "hats: a hat sits on top of all %d heroes' heads %s" % [ids.size(), str(fit_bad)])
	t.ok(big_bad.is_empty(), "hats: hats grow with Big Head %s" % str(big_bad))
	t.ok(skin_bad.is_empty(), "hats: every skin recolours every hero %s" % str(skin_bad))
	t.ok(slot_bad.is_empty(), "hats: the slot colour survives a skin %s" % str(slot_bad))
	root.queue_free()

	# ---------------------------------------------------------- unlocks
	t.ok(Hats.is_unlocked("propeller") and Hats.is_unlocked("none") and not Hats.is_unlocked("crown") and not Hats.is_unlocked("duck"), "hats: a fresh profile has only the free hats")
	t.ok(Hats.unlocked_skins() == ["classic", "berry"], "hats: free skins %s" % str(Hats.unlocked_skins()))
	Meta.load_profile()["stats"]["clears"] = 1
	Meta.load_profile()["stats"]["runs"] = 5
	t.ok(Hats.is_unlocked("crown") and Hats.is_unlocked("cake") and not Hats.is_unlocked("bucket"), "hats: runs won / played unlock the crown + cake")
	Meta.load_profile()["stats"]["true_clears"] = 1
	Meta.load_profile()["feats"]["popcorn"] = true
	Meta.load_profile()["feats"]["hat_trick"] = true
	t.ok(Hats.is_unlocked("bucket") and Hats.is_unlocked("viking") and Hats.is_unlocked("stack") and not Hats.is_unlocked("halo"), "hats: the true finale + feats unlock theirs")
	G.mark_found("pip")
	t.ok(Hats.is_unlocked("pip") and not Hats.is_unlocked("mint"), "hats: finding Pip's grotto unlocks the Pip hat")
	G.mark_found("purl")
	G.mark_found("sock")
	t.ok(Hats.is_unlocked("mint"), "hats: 3 grotto friends unlock the Minty skin")
	t.ok(not Hats.can_buy("duck") and not Hats.buy("duck"), "hats: no jars, no duck")
	Meta.add_jars(100)
	var ok_buy: bool = Hats.buy("duck")
	t.ok(ok_buy and Hats.is_unlocked("duck") and int(Meta.jars()) == 60, "hats: buying the duck spends 40 jars (%d left)" % int(Meta.jars()))
	t.ok(not Hats.buy("duck") and int(Meta.jars()) == 60, "hats: you can't buy it twice")
	t.ok(not Hats.buy("crown"), "hats: earned hats aren't for sale")

	# ---------------------------------------------------------- picks PER PLAYER SLOT (Q56) + bs_heroes.build
	Hats.set_pick(1, "crown", "berry")
	Hats.set_pick(2, "wizard", "midnight")   # both locked: read back as none / classic
	Hats.set_pick(7, "duck", "berry")        # no such slot: ignored
	Hats.reload_save()
	var pz: Dictionary = Hats.pick(1)
	t.ok(pz["hat"] == "crown" and pz["skin"] == "berry", "hats: P2's pick survives a reload from disk %s" % str(pz))
	var pg: Dictionary = Hats.pick(2)
	t.ok(pg["hat"] == "none" and pg["skin"] == "classic", "hats: a locked pick reads back as none/classic %s" % str(pg))
	t.ok(Hats.pick(7) == {"hat": "none", "skin": "classic"} and Hats.pick(-1) == {"hat": "none", "skin": "classic"} and Hats.pick(0) == {"hat": "none", "skin": "classic"}, "hats: bad slots and unset slots are plain")
	var f := FileAccess.open(TEST_HATS, FileAccess.READ)
	var j = JSON.parse_string(f.get_as_text()) if f != null else null
	if f != null:
		f.close()   # (an open handle would block the next atomic save on Windows)
	t.ok(j is Dictionary and int(j.get("version", 0)) == 2 and (j["slots"] as Dictionary).has("1") and (j["owned"] as Dictionary).has("duck") and not FileAccess.file_exists(TEST_HATS + ".tmp"), "hats: the save is valid JSON (v2, per slot), no temp left over")
	await _kill_states(t, Hats, TEST_HATS, func(): return Hats.pick(1) == {"hat": "crown", "skin": "berry"} and Hats.is_unlocked("duck"), "hats save")
	# the pick follows the PLAYER (slot colour) to any hero; two players on one hero differ
	t.ok(Hats.slot_of(R.SLOT_COLORS[1]) == 1 and Hats.slot_of(Color.WHITE) == -1, "hats: slot_of maps slot colours (and nothing else)")
	Hats.set_pick(0, "duck", "classic")
	var zr: Node3D = H.build("zip", R.SLOT_COLORS[1])
	var zh = zr.get("head")
	t.ok(zh != null and (zh as Node3D).get_node_or_null("Hat") != null and str(zr.get_meta("bs_skin", "")) == "berry", "hats: P2 on Zip wears P2's crown + berry")
	var zr0: Node3D = H.build("zip", R.SLOT_COLORS[0])
	t.ok((zr0.get("head") as Node3D).get_node_or_null("Hat") != null and str(zr0.get_meta("bs_hat", "")) == "duck" and str(zr0.get_meta("bs_skin", "classic")) == "classic", "hats: P1 on Zip too wears P1's own duck, classic skin (same hero, different hats)")
	zr0.free()
	var br2: Node3D = H.build("brassie", R.SLOT_COLORS[1])
	t.ok((br2.get("head") as Node3D).get_node_or_null("Hat") != null and str(br2.get_meta("bs_skin", "")) == "berry", "hats: P2's pick follows P2 to Brassie")
	br2.free()
	zr.free()
	var br: Node3D = H.build("brassie", R.SLOT_COLORS[3])
	t.ok((br.get("head") as Node3D).get_node_or_null("Hat") == null and not br.has_meta("bs_skin"), "hats: a slot with no pick = the hero as HEROES made them")
	br.free()
	var wr: Node3D = H.build("brassie", Color.WHITE)
	t.ok((wr.get("head") as Node3D).get_node_or_null("Hat") == null, "hats: a non-slot colour (showcase) stays plain")
	wr.free()
	if MH != null:
		Hats.set_pick(2, "duck", "berry")
		var sr: Node3D = H.build("slopling", R.SLOT_COLORS[2])
		t.ok((sr.get("head") as Node3D).get_node_or_null("Hat") != null, "hats: secret heroes wear hats too")
		sr.free()

	# ---------------------------------------------------------- v1 (per hero) -> v2 (per slot) migration
	await _migration(t, Hats)

	# ---------------------------------------------------------- in-game: the player's model
	Hats.set_pick(0, "propeller", "mint")
	await t.start(1, "easy", 0)
	var p: Node3D = t.player(0)
	var rig_id := ""
	var found_hat := false
	var stk: Array = [p]
	while not stk.is_empty():
		var nn: Node = stk.pop_back()
		if nn.get("head") is Node3D and nn.get("hero_id") != null:
			rig_id = str(nn.get("hero_id"))
			found_hat = (nn.get("head") as Node3D).get_node_or_null("Hat") != null and str(nn.get_meta("bs_skin", "")) == "mint"
		stk.append_array(nn.get_children())
	t.ok(found_hat, "hats: P1's hero (%s) wears P1's hat + skin in a run" % rig_id)
	for sl in 4:
		Hats.set_pick(sl, "none", "classic")

	# ---------------------------------------------------------- the lobby
	var Pause = load("res://scripts/bs_pause.gd")
	var pads = Pause.Pads.new()
	pads.sim_connected = []
	var layer := CanvasLayer.new()
	layer.layer = 60
	t.main.add_child(layer)
	var poll := Poller.new()
	poll.pads = pads
	poll.process_priority = -100
	layer.add_child(poll)
	var lb: Control = load("res://scripts/bs_lobby.gd").new()
	lb.pads = pads
	layer.add_child(lb)
	lb.open()
	await t.wait_phys(3)
	await _tap(t, pads, "ok")
	t.ok(lb.joined() == [0], "hats lobby: keyboard joins")
	var before: Dictionary = Hats.pick(0)
	await _tap(t, pads, "up")
	t.ok(str(lb.slots[0]["row"]) == "skin", "hats lobby: ▲ goes to the SKIN row")
	await _tap(t, pads, "up")
	t.ok(str(lb.slots[0]["row"]) == "hat", "hats lobby: ▲ again goes to the HAT row")
	await _tap(t, pads, "right")
	var after: Dictionary = Hats.pick(0)
	t.ok(after["hat"] != before["hat"], "hats lobby: ▶ changes P1's hat (%s -> %s)" % [before["hat"], after["hat"]])
	Hats.reload_save()
	t.ok(str(Hats.pick(0)["hat"]) == str(after["hat"]), "hats lobby: the pick is saved for slot P1 (%s)" % str(Hats.pick(0)))
	var mdl = lb.slots[0]["model"]
	var mh = mdl.get("head") if mdl != null else null
	t.ok(mh != null and ((mh as Node3D).get_node_or_null("Hat") != null) == (str(after["hat"]) != "none"), "hats lobby: the preview model wears it")
	await _tap(t, pads, "down")
	await _tap(t, pads, "right")
	t.ok(Hats.pick(0)["skin"] != before["skin"], "hats lobby: ▼ + ▶ changes the skin (%s)" % str(Hats.pick(0)["skin"]))
	if t.shooting:
		await t.wait_phys(20)
		await t.shot("hats_lobby")
	var d0: String = lb.difficulty
	await _tap(t, pads, "down")
	t.ok(str(lb.slots[0]["row"]) == "hero" and lb.difficulty == d0, "hats lobby: ▼ back to the hero row (difficulty unchanged)")
	await _tap(t, pads, "down")
	t.ok(lb.difficulty != d0, "hats lobby: ▼ on the hero row still flips P1's difficulty")
	var h0: String = lb.hero_id(0)
	await _tap(t, pads, "right")
	t.ok(lb.hero_id(0) != h0, "hats lobby: ◀ ▶ on the hero row still picks the hero")
	var p1_hat := str(Hats.pick(0)["hat"])
	t.ok(str(Hats.pick(0)["hat"]) == p1_hat and p1_hat == str(after["hat"]), "hats lobby: P1's hat stays with P1 on a new hero (%s)" % p1_hat)
	# keyboard + a pad: the pad (P2) picks the SAME hero and a different hat
	pads.sim_connected = [0]
	await _tap(t, pads, "ok", 0)
	t.ok(lb.joined() == [0, 1], "hats lobby: a pad joins as P2 beside the keyboard")
	var guard := 0
	while lb.hero_id(1) != lb.hero_id(0) and guard < 40:
		await _tap(t, pads, "right", 0)
		guard += 1
	await _tap(t, pads, "up", 0)
	await _tap(t, pads, "up", 0)
	await _tap(t, pads, "right", 0)
	await _tap(t, pads, "right", 0)
	t.ok(str(lb.slots[1]["row"]) == "hat" and str(Hats.pick(1)["hat"]) != p1_hat and str(Hats.pick(0)["hat"]) == p1_hat, "hats lobby: P2 on the same hero (%s) wears a different hat (%s vs %s)" % [lb.hero_id(1), Hats.pick(1)["hat"], p1_hat])
	# the pad is lost while its hat picker is open: the keyboard can still ready and start
	pads.fake.erase(0)
	pads.sim_connected = []
	await t.wait_phys(5)
	t.ok(lb.lead_slot() == 0, "hats lobby: with P2's pad gone P1 still leads")
	await _tap(t, pads, "ok")
	t.ok(bool(lb.slots[0]["ready"]), "hats lobby: the keyboard readies with a lost pad on the hat row")
	var gone: bool = await t.wait_until(func(): return lb.slots[1] == null, int(60 * (lb.LOST_GRACE + 2.0)))
	t.ok(gone and lb.start_t >= 0.0, "hats lobby: the lost pad's slot drops after the grace and the countdown starts (no lockout)")
	# ... and a pad that comes back gets a slot with ITS saved hat
	pads.sim_connected = [0]
	await _tap(t, pads, "ok", 0)
	t.ok(lb.slot_of_device(0) == 1 and str(Hats.pick(1)["hat"]) != p1_hat, "hats lobby: the pad comes back as P2 and its P2 hat is still saved (%s)" % str(Hats.pick(1)["hat"]))
	pads.fake.erase(0)
	pads.sim_connected = null
	lb.close()
	lb.queue_free()

	# ---------------------------------------------------------- the Slop Lab HATS page
	var lab: Control = load("res://scripts/bs_lab.gd").new()
	layer.add_child(lab)
	lab.open()
	poll.pads = null   # the Lab polls its own pads
	await t.wait_phys(3)
	Meta.add_jars(100)
	lab.page = 3
	lab.on_tabs = false
	var items: Array = Hats.lab_items()
	lab.set_meta("hats_sel", items.find("bunny"))
	await t.wait_phys(4)
	var j0: int = int(Meta.jars())
	await _tap(t, lab.pads, "ok")
	t.ok(Hats.is_unlocked("bunny") and int(Meta.jars()) == j0 - 50, "hats lab: ✕ buys Bunny Ears (jars %d -> %d)" % [j0, int(Meta.jars())])
	await _tap(t, lab.pads, "right")
	t.ok(Hats.lab_sel(lab) == (items.find("bunny") + 1) % items.size(), "hats lab: ▶ moves the cursor")
	if t.shooting:
		await t.wait_phys(20)
		await t.shot("hats_lab")
	lab.set_meta("hats_sel", 0)
	await _tap(t, lab.pads, "up")
	t.ok(lab.on_tabs, "hats lab: ▲ on the top row goes back to the page tabs")
	lab.close()
	lab.queue_free()
	layer.queue_free()

	# clean up: test saves go, the real paths come back
	Hats.erase_save()
	G.erase_save()
	for pth in [TEST_META, TEST_META + ".tmp", TEST_META + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pth))
	Hats.save_path = old_hats
	Hats.reload_save()
	Meta.path = old_meta
	Meta.reload_profile()
	G.save_path = old_friends
	G.reload_save()


## QA5 N-1: the states a hard kill mid-save can leave. Each must still load the last save.
## `check` is a Callable that returns true when the reloaded save still has the data.
static func _kill_states(t, S, pth: String, check: Callable, tag: String) -> void:
	var gp := ProjectSettings.globalize_path(pth)
	S.call("_save")   # file + .bak of the previous one
	t.ok(FileAccess.file_exists(pth) and FileAccess.file_exists(pth + ".bak") and not FileAccess.file_exists(pth + ".tmp"), "%s: a save leaves the file + a .bak, no temp" % tag)
	# killed after the old file moved to .bak, before the temp moved in: only .tmp + .bak
	DirAccess.copy_absolute(gp, gp + ".tmp")
	DirAccess.remove_absolute(gp)
	S.call("reload_save")
	t.ok(check.call(), "%s: kill between the renames (only .tmp + .bak) still loads" % tag)
	# only the temp (the old remove-then-rename gap)
	DirAccess.remove_absolute(gp + ".bak")
	S.call("reload_save")
	t.ok(check.call(), "%s: only a .tmp left still loads" % tag)
	# only the backup
	DirAccess.rename_absolute(gp + ".tmp", gp + ".bak")
	S.call("reload_save")
	t.ok(check.call(), "%s: only a .bak left still loads" % tag)
	# a half-written file falls back to the backup
	var w := FileAccess.open(pth, FileAccess.WRITE)
	w.store_string("{ \"half")
	w.close()
	S.call("reload_save")
	t.ok(check.call(), "%s: a half-written file falls back to the .bak" % tag)
	S.call("_save")
	S.call("reload_save")
	t.ok(check.call() and not FileAccess.file_exists(pth + ".tmp"), "%s: the next save heals it" % tag)


## Q56: an old v1 save (picks per HERO) becomes per SLOT: each slot takes the old pick of the
## hero it last played (bs_save.last_hero); unlocks ("owned") are kept.
static func _migration(t, Hats) -> void:
	var SAVE = load("res://scripts/bs_save.gd")
	var old_sp: String = SAVE.path
	SAVE.path = "user://bioslop_HATSMIGRATE.json"
	SAVE.erase_files()
	SAVE.remember_party([{"slot": 0, "device": -1, "hero": "zip"}, {"slot": 1, "device": 0, "hero": "brassie"}], "easy")
	var v1 := {"version": 1, "owned": {"duck": true}, "picks": {"zip": {"hat": "duck", "skin": "berry"}, "brassie": {"hat": "propeller", "skin": "classic"}, "wren": {"hat": "cone", "skin": "classic"}}}
	Hats.erase_save()
	var w := FileAccess.open(Hats.save_path, FileAccess.WRITE)
	w.store_string(JSON.stringify(v1))
	w.close()
	Hats.reload_save()
	t.ok(Hats.pick(0) == {"hat": "duck", "skin": "berry"} and Hats.pick(1) == {"hat": "propeller", "skin": "classic"}, "hats migrate: P1 gets Zip's old pick, P2 gets Brassie's (%s / %s)" % [str(Hats.pick(0)), str(Hats.pick(1))])
	t.ok(Hats.pick(2) == Hats.pick(0) and Hats.pick(3) == Hats.pick(0), "hats migrate: slots with no history start from P1's")
	t.ok(Hats.is_unlocked("duck"), "hats migrate: bought hats are kept")
	Hats.reload_save()
	var f := FileAccess.open(Hats.save_path, FileAccess.READ)
	var j = JSON.parse_string(f.get_as_text())
	f.close()
	t.ok(j is Dictionary and int(j["version"]) == 2 and (j["slots"] as Dictionary).size() == 4 and (j["picks"] as Dictionary).has("wren"), "hats migrate: written back as v2 once (old picks kept in the file)")
	Hats.set_pick(0, "propeller", "classic")
	Hats.reload_save()
	t.ok(Hats.pick(0)["hat"] == "propeller", "hats migrate: no second migration over new picks")
	# no party history at all: P1 gets the first non-plain old pick
	SAVE.erase_files()
	Hats.erase_save()
	w = FileAccess.open(Hats.save_path, FileAccess.WRITE)
	w.store_string(JSON.stringify({"version": 1, "owned": {}, "picks": {"wren": {"hat": "none", "skin": "classic"}, "zip": {"hat": "cone", "skin": "classic"}}}))
	w.close()
	Hats.reload_save()
	t.ok(Hats.pick(0)["hat"] == "cone" and Hats.pick(3)["hat"] == "cone", "hats migrate: with no history every slot starts from an old pick")
	SAVE.erase_files()
	SAVE.path = old_sp
	Hats.reset_save()

