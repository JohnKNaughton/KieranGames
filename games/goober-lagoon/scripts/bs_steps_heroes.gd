extends RefCounted
## BIOSLOP HEROES tests (bs_test harness: static func run(t)).
## Roster sanity, every hero builds + poses every state with a finite muzzle
## that follows the aim, icons, and Stuck Interns: hittable, freed by a hero
## shot, ignore slop-team shots, toss their item, then run off and free.
## Screenshots live in scenes/bs_lineup.tscn (-- --shot=<dir>).

const Roster = preload("res://scripts/bs_roster.gd")
const Heroes = preload("res://scripts/bs_heroes.gd")
const Captives = preload("res://scripts/bs_captives.gd")


const AIM_DEGS := [90, 60, 30, 0, -30, -60, -90]


class SlopShooter extends Node:
	var team := 1


static func _finite(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)


## Screen-plane (XY, camera looks down -Z) distance from point p to segment a-b.
static func _seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var k := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * k)


const FACE_R := 0.25  # face radius (m) around the head pivot + 0.25 up (Broc and Sprout wear faces lower)


## " st@yaw d" for every pose frame where the gun line sits in front of the face
static func _face_clear(h: Node3D, tt: float) -> String:
	var bad := ""
	var worst := 99.0
	for yaw in [0.8, 1.1, -0.8, -1.1]:
		h.rotation.y = yaw
		for st in ["cheer", "win"]:
			for k in 12:
				h.pose(st, tt + k * 0.13, Vector2.RIGHT)
				if not h.gun.visible:
					continue
				var hd: Vector3 = h.head.global_position + h.head.global_basis.y.normalized() * 0.25
				var a: Vector3 = h.gun.global_position
				var b: Vector3 = h.muzzle()
				var d := _seg_d(Vector2(hd.x, hd.y), Vector2(a.x, a.y), Vector2(b.x, b.y))
				worst = minf(worst, d)
				if d < FACE_R and maxf(a.z, b.z) > hd.z - 0.05 and bad.find(st) < 0:
					bad += " %s@%.1f d %.2f" % [st, yaw, d]
		tt += 2.0
	print("FACECHK %s worst %.2f%s" % [str(h.name), worst, bad])
	return bad


static func run(t) -> void:
	var main: Node = t.main
	var root: Node = main if main != null else (Engine.get_main_loop() as SceneTree).root
	# ---- roster
	var ids := Roster.ids()
	t.ok(ids.size() >= 11, "heroes: roster has %d heroes" % ids.size())
	var seen := {}
	var dup := false
	for e in Roster.ROSTER:
		if seen.has(e["id"]):
			dup = true
		seen[e["id"]] = true
		for key in ["id", "name", "blurb", "voice", "main", "group"]:
			if not (e as Dictionary).has(key):
				dup = true
	t.ok(not dup, "heroes: roster ids unique, entries complete")
	# ---- models
	for i in ids.size():
		var id: String = ids[i]
		var h = Heroes.build(id, Roster.SLOT_COLORS[i % 4])
		var shaped: bool = h is Node3D and h.has_method("pose") and h.has_method("muzzle")
		t.ok(shaped, "heroes: %s builds with pose() + muzzle()" % id)
		if not shaped:
			continue
		root.add_child(h)
		h.position = Vector3(-400.0 - i * 3.0, 60.0, 0.0)
		h.rotation.y = PI * 0.5 - 0.45
		var fine := true
		var tt := 0.0
		for st in Heroes.STATES:
			for k in 6:
				tt += 0.23
				h.pose(st, tt, Vector2(1, 0.4).normalized())
				if not _finite(h.muzzle()):
					fine = false
		t.ok(fine, "heroes: %s poses every state, muzzle finite" % id)
		h.pose("idle", tt + 1.0, Vector2(1, 0))
		var fw: Vector3 = h.muzzle()
		h.pose("idle", tt + 1.1, Vector2(0, 1))
		var up: Vector3 = h.muzzle()
		h.pose("idle", tt + 1.2, Vector2(-1, 0))
		var back: Vector3 = h.muzzle()
		var base: Vector3 = h.global_position
		t.ok(fw.x > base.x + 0.4 and up.y > fw.y + 0.3 and back.x > base.x + 0.3, "heroes: %s muzzle follows aim (fw %.2f up %.2f)" % [id, fw.x - base.x, up.y - fw.y])
		# round 3: wallslide / walljump / cheer / fidget / hurt flash / revive pop
		var r3 := ""
		h.pose("wallslide", tt + 10.0, Vector2.RIGHT)
		h.pose("wallslide", tt + 10.3, Vector2.RIGHT)
		if not h.sweat.visible or not h.arm_l.visible or h.gun_arm_l.visible:
			r3 += " wallslide"
		h.pose("walljump", tt + 11.0, Vector2.RIGHT)
		h.pose("walljump", tt + 11.1, Vector2.RIGHT)
		if h.spin.scale.y <= 1.01:
			r3 += " walljump"
		var sig_c := {}
		for k2 in 3:
			h.pose("cheer", tt + 12.0 + k2 * 0.37, Vector2.RIGHT)
			if not h.happy_eyes.visible:
				r3 += " cheer-face"
			sig_c[str(h.spin.transform) + str(h.arm_r.transform) + str(h.gun.transform) + str(h.head.transform) + str(h.banana.position)] = true
		if sig_c.size() < 2:
			r3 += " cheer-static"
		h.pose("jump", tt + 20.0, Vector2.RIGHT)
		h.pose("idle", tt + 21.0, Vector2.RIGHT)
		h.pose("idle", tt + 22.0, Vector2.RIGHT)
		var calm := str(h.head.transform) + str(h.arm_l.transform) + str(h.spin.transform) + str(h.gun.transform) + str(h.leg_r.transform) + str(h.torso.scale)
		var fid := false
		for k2 in 8:
			h.pose("idle", tt + 21.0 + 4.1 + k2 * 0.17, Vector2.RIGHT)
			var now := str(h.head.transform) + str(h.arm_l.transform) + str(h.spin.transform) + str(h.gun.transform) + str(h.leg_r.transform) + str(h.torso.scale)
			if now != calm:
				fid = true
		if not fid:
			r3 += " fidget"
		h.pose("hurt", tt + 30.0, Vector2.RIGHT)
		h.pose("hurt", tt + 30.05, Vector2.RIGHT)
		var flashed: bool = h._flash_on
		if not h.stars.visible or not flashed:
			r3 += " hurt-flash/stars"
		h.pose("hurt", tt + 30.9, Vector2.RIGHT)
		if h._flash_on:
			r3 += " flash-stuck"
		h.pose("revive", tt + 31.0, Vector2.RIGHT)
		h.pose("revive", tt + 31.2, Vector2.RIGHT)
		var sp_on: bool = h.sparkle.visible
		h.pose("revive", tt + 32.5, Vector2.RIGHT)
		if not sp_on or h.sparkle.visible or absf(h.spin.scale.y - 1.0) > 0.01:
			r3 += " revive"
		h.pose("idle", tt + 33.0, Vector2.RIGHT)
		if h.stars.visible or h.sweat.visible or h.sparkle.visible or h.banana.visible or h._flash_on:
			r3 += " fx-left-on"
		tt += 40.0
		t.ok(r3 == "", "heroes: %s wallslide/walljump/cheer(%s)/fidget(%s)/hurt flash/revive%s" % [id, h.flair_kind(), h.fidget_kind(), r3])
		# cheer / win at the podium + complete-screen yaws: the blaster / cane / prop never
		# crosses the face (screen-plane distance from the face to the hand->muzzle line)
		var face_bad := _face_clear(h, tt)
		tt += 20.0
		t.ok(face_bad == "", "heroes: %s cheer/win keep the face clear%s" % [id, face_bad])
		h.rotation.y = PI * 0.5 - 0.45
		# platforming toys
		var toys_bad := ""
		for st in ["swing", "zip", "climb"]:
			tt += 1.0
			h.pose(st, tt, Vector2(1, 0))
			tt += 0.4
			h.pose(st, tt, Vector2(1, 0))
			var hp: Vector3 = h.hand_top()
			var bcy: float = h.body_centre().y
			if not _finite(hp) or hp.y < bcy + 0.3:
				toys_bad += " %s hand_top low (%.2f over shoulders)" % [st, hp.y - bcy]
		h.pose("climb", tt + 2.0, Vector2(1, 0))
		var c1: Vector3 = h.arm_l.get_node("Hand").global_position
		var moved := 0.0
		for k in 4:
			h.pose("climb", tt + 2.13 + k * 0.13, Vector2(1, 0))
			moved = maxf(moved, c1.distance_to(h.arm_l.get_node("Hand").global_position))
		if moved < 0.05:
			toys_bad += " climb hands don't move"
		h.pose("tumble", tt + 3.0, Vector2(1, 0))
		h.pose("tumble", tt + 3.1, Vector2(1, 0))
		var r1: float = h.spin.rotation.x
		h.pose("tumble", tt + 3.2, Vector2(1, 0))
		if absf(r1 - h.spin.rotation.x) < 0.5 or not h.hurt_eyes.visible:
			toys_bad += " tumble doesn't spin / no dizzy face"
		h.pose("bounce", tt + 4.0, Vector2(1, 0))
		h.pose("bounce", tt + 4.02, Vector2(1, 0))
		if h.spin.scale.y < 1.1 or not h.happy_eyes.visible or h.gun.visible:
			toys_bad += " bounce not stretched/happy/stowed"
		h.pose("swing", tt + 5.0, Vector2(1, 0))
		if h.gun.visible or not h.arm_l.visible:
			toys_bad += " swing blaster not stowed"
		h.pose("zip", tt + 6.0, Vector2(1, 0))
		if not h.gun.visible or h.gun_arm_l.visible or not h.arm_l.visible:
			toys_bad += " zip arms wrong"
		tt += 7.0
		t.ok(toys_bad == "", "heroes: %s swing/zip/climb/tumble/bounce%s" % [id, toys_bad])
		# 12-direction aim: every side-plane angle, both facings, per state
		var aim_bad := ""
		var worst := 0.0
		var worst_b := 0.0
		for sx in [1.0, -1.0]:
			h.rotation.y = (PI * 0.5 - 0.45) * sx
			for st in ["idle", "run", "shoot", "crouch", "jump", "fall", "float", "swim", "zip"]:
				for deg in AIM_DEGS:
					if st in ["idle", "run", "shoot"] and deg == -90:
						continue      # on the ground, stick-down = crouch
					if st == "crouch" and deg < 0:
						continue
					var a := deg_to_rad(float(deg))
					var want := Vector2(sx * cos(a), sin(a))
					tt += 0.37
					h.pose(st, tt, want)
					var mz: Vector3 = h.muzzle()
					var bzv: Vector3 = h.gun.global_transform.basis.z
					var ao: Vector3 = h.aim_origin()
					var bc: Vector3 = h.body_centre()
					var e3 := absf(rad_to_deg(want.angle_to(Vector2(mz.x - bc.x, mz.y - bc.y))))
					worst_b = maxf(worst_b, e3)
					var e1 := absf(rad_to_deg(want.angle_to(Vector2(bzv.x, bzv.y))))
					var e2 := absf(rad_to_deg(want.angle_to(Vector2(mz.x - ao.x, mz.y - ao.y))))
					worst = maxf(worst, e2)
					if e1 > 3.0 or e2 > 8.0 or e3 > 25.0:
						aim_bad = "%s %s %d deg facing %d: barrel %.1f, from aim origin %.1f, from shoulders %.1f" % [id, st, deg, int(sx), e1, e2, e3]
					if st in ["idle", "run", "shoot", "crouch"] and mz.y < h.global_position.y + 0.08:
						aim_bad = "%s %s %d deg: muzzle in the floor" % [id, st, deg]
		t.ok(aim_bad == "", "heroes: %s aims all 12 directions (worst %.1f deg from aim origin, %.1f from shoulders) %s" % [id, worst, worst_b, aim_bad])
		h.queue_free()
	# ---- Big Head mutator: head + face scale around the neck, aim unaffected
	var bh = Heroes.build("wren", Color("ff5a5a"))
	root.add_child(bh)
	bh.position = Vector3(-600.0, 60.0, 0.0)
	bh.rotation.y = PI * 0.5 - 0.45
	bh.pose("idle", 1.0, Vector2.RIGHT)
	var eye0: Vector3 = bh.eyes.global_position
	var mz0: Vector3 = bh.muzzle()
	bh.set_head_scale(1.8)
	bh.pose("idle", 1.0, Vector2.RIGHT)
	var eye1: Vector3 = bh.eyes.global_position
	var big_ok: bool = absf(bh.head_scale() - 1.8) < 0.01 and eye1.y > eye0.y + 0.1 and bh.muzzle().distance_to(mz0) < 0.01
	var bt := 2.0
	for st in Heroes.STATES:
		bt += 0.3
		bh.pose(st, bt, Vector2(1, 0.5).normalized())
		if not _finite(bh.muzzle()) or absf(bh.head_scale() - 1.8) > 0.01:
			big_ok = false
	t.ok(big_ok, "heroes: set_head_scale grows the head (eyes up %.2f), muzzle unchanged, kept through poses" % (eye1.y - eye0.y))
	bh.queue_free()
	var all_heads := true
	for id in ids:
		var hh = Heroes.build(id, Color.WHITE)
		if hh.head == null or hh.head.get_node_or_null("HeadMesh") == null:
			all_heads = false
		hh.free()
	t.ok(all_heads, "heroes: every hero has a split-off head mesh")
	# ---- secret heroes (META) build + icon through bs_heroes
	if ResourceLoader.exists("res://scripts/bs_meta_heroes.gd"):
		var MH = load("res://scripts/bs_meta_heroes.gd")
		var sec_ok := true
		var sec_note := ""
		for e in MH.ROSTER:
			var sid := str(e["id"])
			var sh = Heroes.build(sid, Color("4fa3ff"))
			if sh == null or str(sh.get("hero_id")) != sid or not sh.has_method("set_head_scale"):
				sec_ok = false
				sec_note += " " + sid
			else:
				root.add_child(sh)
				sh.set_head_scale(1.7)
				sh.pose("run", 0.5, Vector2.RIGHT)
				if not _finite(sh.muzzle()):
					sec_ok = false
				sh.queue_free()
			var ic: Texture2D = Heroes.icon(sid, Color("4fa3ff"), 32)
			if ic == null:
				sec_ok = false
		t.ok(sec_ok, "heroes: secret heroes build + icon through bs_heroes%s" % sec_note)
	var odd = Heroes.build("nobody_at_all", Color.RED)
	t.ok(odd is Node3D and odd.has_method("pose"), "heroes: unknown id falls back to a real hero")
	if odd is Node:
		(odd as Node).free()
	var tex: Texture2D = Heroes.icon("brassie", Color("ff5a5a"), 48)
	t.ok(tex != null and tex.get_width() == 48, "heroes: icon() makes a portrait texture")
	# ---- Stuck Interns
	var c = Captives.spawn(Vector3(-500.0, 60.0, 0.0), "spread", "trench")
	if c.get_parent() == null:
		root.add_child(c)
	t.ok(c.is_in_group("bs_hittable") and int(c.team) == -1 and bool(c.alive), "captive: hittable, team -1, alive")
	var box: Rect2 = c.bs_box()
	t.ok(box.has_point(Vector2(-500.0, 61.0)), "captive: bs_box covers the intern")
	var slop := SlopShooter.new()
	c.bs_hit(1.0, Vector3(-500.0, 61.0, 0.0), "pistol", slop)
	slop.free()
	await t.wait_phys(5)
	t.ok(bool(c.alive) and not bool(c.freed), "captive: slop-team shots don't free it")
	c.bs_hit(1.0, Vector3(-500.0, 61.0, 0.0), "pistol", null)
	t.ok(not bool(c.alive) and bool(c.freed), "captive: a hero shot frees it")
	var cw: WeakRef = weakref(c)
	var given: bool = await t.wait_until(func() -> bool: return cw.get_ref() != null and bool(cw.get_ref().item_given), 300)
	t.ok(given, "captive: wriggles out, salutes and tosses its item")
	if main != null and main.has_method("spawn_pickup"):
		var d = c.dropped if is_instance_valid(c) else null
		t.ok(d != null and is_instance_valid(d), "captive: the item became a pickup")
		if d != null and is_instance_valid(d):
			(d as Node).queue_free()
	var wr: WeakRef = weakref(c)
	c = null
	var gone: bool = await t.wait_until(func() -> bool: return wr.get_ref() == null, 900)
	t.ok(gone, "captive: runs off and frees itself")
	# the 3 looks build
	var looks_ok := true
	for b in ["city", "trench", "moon"]:
		var c2 = Captives.spawn(Vector3(-520.0, 60.0, 0.0), "heavy", b)
		if c2 == null:
			looks_ok = false
			continue
		if (c2 as Node).get_parent() != null:
			(c2 as Node).get_parent().remove_child(c2)
		(c2 as Node).free()
	t.ok(looks_ok, "captive: lab / scuba / astro looks build")
	# ---- in a real run (bs_test harness): the player wears a hero, touching frees
	if main == null or not t.has_method("start"):
		return
	await t.start(2, "easy", 0)
	var p = t.player(0)
	var mdl = p.get("model") if p != null else null
	t.ok(mdl != null and mdl.has_method("muzzle") and mdl.has_method("pose"), "heroes: bs_player wears a bs_heroes model")
	if mdl != null and mdl.has_method("muzzle"):
		t.ok(_finite(mdl.muzzle()), "heroes: in-game muzzle() finite")
	if not main.has_method("spawn_captive"):
		return
	var at: Vector3 = p.global_position + Vector3(4.0, 0.0, 0.0)
	var c3 = main.spawn_captive("spread", at)
	t.ok(c3 != null and c3.has_method("bs_box") and c3.is_in_group("bs_captive"), "captive: bs_main.spawn_captive makes a Stuck Intern")
	if c3 == null or not c3.has_method("bs_box"):
		return
	await t.shot("heroes_captive")
	var c3w: WeakRef = weakref(c3)
	t.put(0, at)
	var touched: bool = await t.wait_until(func() -> bool: return c3w.get_ref() == null or bool(c3w.get_ref().freed), 120)
	t.ok(touched, "captive: touching it frees it")
	var tossed: bool = await t.wait_until(func() -> bool: return c3w.get_ref() == null or bool(c3w.get_ref().item_given), 300)
	t.ok(tossed, "captive: in-game item toss")
	await t.shot("heroes_captive_freed")
