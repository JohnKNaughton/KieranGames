extends RefCounted
## BIOSLOP PLAYGROUND tests (PLAYGROUND): every toy on the playground course.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path <proj> res://scenes/bs_test.tscn -- --steps=play
## Screenshots (window): add -- --bsshot=<dir> --only=play_

const Course = preload("res://scripts/bs_play_course.gd")
const BsInput = preload("res://scripts/bs_input.gd")


static func _begin(t, n: int) -> Node:
	BsInput.clear_fake()
	var party: Array = []
	for i in n:
		party.append({"slot": i, "device": 100 + i, "hero": "", "color": t.main.SLOT_COLORS[i]})
	var c: Node = Course.start(t.main, party, "easy")
	await t.wait_until(func(): return t.main.state == "playing", 1500)
	t.main.hitstop_enabled = false
	t.main.god = true
	await t.wait_phys(2)
	return c


static func _put(t, slot: int, pos: Vector3, vel: Vector3 = Vector3.ZERO) -> void:
	var p: Node = t.player(slot)
	if p.get("held_by") != null:
		p.release(Vector3.ZERO)
	t.main.cam.reset(Vector3(pos.x, maxf(0.0, pos.y - 3.0), 0))
	p.global_position = pos
	p.velocity = vel
	p.plat = null


## highest feet y over n frames
static func _peak(t, p: Node3D, n: int) -> float:
	var hi := p.global_position.y
	for i in n:
		await t.wait_phys(1)
		hi = maxf(hi, p.global_position.y)
	return hi


static func run(t) -> void:
	var c: Node = await _begin(t, 1)
	t.ok(c != null and t.main.mission == c and t.main.state == "playing", "play: course starts and plays")
	var toys: Dictionary = c.toys
	for k in ["spring", "goo", "mushroom", "slider", "riser", "tipper", "crumbler", "conveyor", "updraft", "swing", "bar", "zip", "chain"]:
		t.ok(toys.has(k) and is_instance_valid(toys[k]), "play: toy %s built" % k)
	var p: Node3D = t.player(0)

	# --- normal jump height (flat ground at x 5)
	_put(t, 0, Vector3(5.0, 0.05, 0))
	await t.wait_phys(10)
	var y0 := p.global_position.y
	t.hold(0, "jump", true)
	var jump_h := (await _peak(t, p, 50)) - y0
	t.hold(0, "jump", false)
	await t.wait_phys(30)
	t.ok(jump_h > 1.8 and jump_h < 4.0, "play: normal jump height %.2f m" % jump_h)

	# --- spring
	var sp: Node3D = toys["spring"]
	_put(t, 0, Vector3(sp.global_position.x, 2.5, 0), Vector3(0, -2, 0))
	var spring_h := (await _peak(t, p, 70)) - 0.8
	t.ok(int(sp.launches) >= 1, "play: spring launched the hero")
	t.ok(spring_h > jump_h * 1.8, "play: spring launches higher than a jump (%.2f vs %.2f)" % [spring_h, jump_h])
	await t.wait_until(func(): return bool(p.get("on_ground")), 200)
	# super bounce (jump held on contact)
	_put(t, 0, Vector3(sp.global_position.x, 2.5, 0), Vector3(0, -2, 0))
	t.hold(0, "jump", true)
	var super_h := (await _peak(t, p, 80)) - 0.8
	t.hold(0, "jump", false)
	t.ok(int(sp.supers) >= 1 and super_h > spring_h + 1.5, "play: ✕ on contact = super spring (%.2f vs %.2f)" % [super_h, spring_h])
	await t.shot("play_spring")

	# --- bounce goo: keeps bouncing
	var goo: Node3D = toys["goo"]
	var gl0 := int(goo.launches)
	_put(t, 0, Vector3(goo.global_position.x - 2.0, 2.5, 0), Vector3(0, -2, 0))
	var goo_h := (await _peak(t, p, 150)) - 0.35
	t.ok(int(goo.launches) - gl0 >= 2, "play: bounce goo bounces again and again (%d)" % (int(goo.launches) - gl0))
	t.ok(goo_h > jump_h, "play: goo bounce %.2f m > jump" % goo_h)
	# hold down = stick the landing
	t.hold(0, "down", true)
	await t.wait_until(func(): return p.get("plat") == goo, 200)
	await t.wait_phys(20)
	t.ok(p.get("plat") == goo, "play: holding down sticks the landing on goo")
	t.hold(0, "down", false)

	# --- mushroom
	var mu: Node3D = toys["mushroom"]
	_put(t, 0, Vector3(mu.global_position.x, 4.0, 0), Vector3(0, -2, 0))
	var mu_h := (await _peak(t, p, 70)) - 1.8
	t.ok(mu_h > jump_h * 1.6, "play: mushroom launches high (%.2f)" % mu_h)

	# --- mover carries a standing hero
	var sl: Node3D = toys["slider"]
	_put(t, 0, sl.global_position + Vector3(1.7, 0.4, 0))
	await t.wait_until(func(): return p.get("plat") == sl, 60)
	var px0 := p.global_position.x
	var sx0 := sl.global_position.x
	await t.wait_phys(50)
	var dpx := p.global_position.x - px0
	var dsx := sl.global_position.x - sx0
	t.ok(p.get("plat") == sl and absf(dsx) > 0.5 and absf(dpx - dsx) < 0.3, "play: slider carries the hero (%.2f vs %.2f)" % [dpx, dsx])
	var rs: Node3D = toys["riser"]
	_put(t, 0, rs.global_position + Vector3(1.5, 0.4, 0))
	await t.wait_until(func(): return p.get("plat") == rs, 60)
	var ry0 := p.global_position.y
	var rmax := ry0
	var rmin := ry0
	for i in 240:
		await t.wait_phys(1)
		rmax = maxf(rmax, p.global_position.y)
		rmin = minf(rmin, p.global_position.y)
	t.ok(rmax - rmin > 2.5 and p.get("plat") == rs, "play: riser lifts the hero %.2f m" % (rmax - rmin))

	# --- tipper tips and dumps
	var tp: Node3D = toys["tipper"]
	_put(t, 0, tp.global_position + Vector3(4.2, 1.0, 0), Vector3(0, -2, 0))
	var tipped: bool = await t.wait_until(func(): return float(tp.tip) < -0.3, 180)
	t.ok(tipped, "play: tipper tilts under the hero (%.2f rad)" % float(tp.tip))
	var dumped: bool = await t.wait_until(func(): return p.get("plat") != tp, 300)
	t.ok(dumped, "play: tipper dumps the hero off")
	await t.wait_until(func(): return String(tp.state) == "solid" and absf(float(tp.tip)) < 0.25, 400)
	t.ok(String(tp.state) == "solid", "play: tipper rights itself")

	# --- crumbler: shake, fall, come back
	var cr: Node3D = toys["crumbler"]
	_put(t, 0, cr.global_position + Vector3(1.3, 0.4, 0))
	await t.wait_until(func(): return p.get("plat") == cr, 60)
	var f0: int = Engine.get_physics_frames()
	var fell: bool = await t.wait_until(func(): return String(cr.state) == "fall", 200)
	var took := float(Engine.get_physics_frames() - f0) / 60.0
	t.ok(fell and took > 0.7 and took < 1.6, "play: crumbler falls %.2f s after standing" % took)
	await t.wait_phys(10)
	t.ok(p.get("plat") != cr, "play: hero drops with the crumbler")
	await t.shot("play_crumble")
	var back: bool = await t.wait_until(func(): return String(cr.state) == "solid", 500)
	t.ok(back, "play: crumbler respawns")

	# --- conveyor pushes
	var cv: Node3D = toys["conveyor"]
	_put(t, 0, cv.global_position + Vector3(0.8, 0.4, 0))
	await t.wait_until(func(): return p.get("plat") == cv, 60)
	var cx0 := p.global_position.x
	await t.wait_phys(60)
	t.ok(p.global_position.x - cx0 > 2.5, "play: conveyor pushes a standing hero %.2f m" % (p.global_position.x - cx0))

	# --- updraft lifts
	var ud: Node3D = toys["updraft"]
	_put(t, 0, Vector3((ud.rect as Rect2).get_center().x, 0.1, 0))
	var up_h := await _peak(t, p, 120)
	t.ok(up_h > 6.0, "play: updraft lifts the hero to %.2f m" % up_h)
	await t.wait_until(func(): return bool(p.get("on_ground")), 300)

	# --- swing bar: grab, pump, fling
	var sw: Node3D = toys["swing"]
	var bp: Vector3 = sw.bar_pos()
	_put(t, 0, bp + Vector3(-0.3, -1.9, 0), Vector3(5, 0, 0))
	await t.wait_phys(3)
	t.ok(p.get("held_by") == sw, "play: swing bar grabs a hero who jumps into it")
	t.ok(String(p.get("state")) == "swing", "play: pose is swing (%s)" % String(p.get("state")))
	var mdl = p.get("model")
	if mdl != null and mdl.has_method("hand_top"):
		var hd: Vector3 = mdl.hand_top()
		var bp2: Vector3 = sw.bar_pos()
		t.ok(Vector2(hd.x - bp2.x, hd.y - bp2.y).length() < 0.45, "play: hands sit on the bar (%.2f m off)" % Vector2(hd.x - bp2.x, hd.y - bp2.y).length())
	BsInput.stick(100, Vector2(1, 0))
	var amp := 0.0
	for i in 150:
		await t.wait_phys(1)
		amp = maxf(amp, absf(float(sw.theta)))
	BsInput.stick(100, Vector2.ZERO)
	t.ok(amp > 0.5, "play: pumping builds the swing (%.2f rad)" % amp)
	await t.wait_until(func(): return float(sw.theta) > 0.15 and float(sw.omega) > 0.5, 200)
	await t.shot("play_swing")
	t.press(0, "jump", 2)
	await t.wait_phys(3)
	var rv: Vector3 = p.velocity
	t.ok(p.get("held_by") == null and rv.x > 3.0 and rv.y > 4.0, "play: ✕ flings off the swing with momentum (%.1f, %.1f)" % [rv.x, rv.y])
	await t.wait_until(func(): return bool(p.get("on_ground")), 300)

	# --- chain: climb up, hop off the top; climb down
	var ch: Node3D = toys["chain"]
	_put(t, 0, Vector3(ch.global_position.x, 3.0, 0), Vector3(0, 2, 0))
	await t.wait_phys(3)
	t.ok(p.get("held_by") == ch, "play: chain grabs a hero")
	t.ok(String(p.get("state")) == "climb", "play: pose is climb")
	var cy0 := p.global_position.y
	BsInput.stick(100, Vector2(0, 1))
	await t.wait_phys(40)
	t.ok(p.global_position.y > cy0 + 2.0, "play: climbing up (%.2f m)" % (p.global_position.y - cy0))
	var topped: bool = await t.wait_until(func(): return int(ch.tops) >= 1, 300)
	BsInput.stick(100, Vector2.ZERO)
	await t.wait_until(func(): return bool(p.get("on_ground")), 200)
	t.ok(topped and p.global_position.y > 11.5, "play: hop off the top onto the tower cap (y %.2f)" % p.global_position.y)
	_put(t, 0, Vector3(ch.global_position.x, 6.0, 0), Vector3(0, 1, 0))
	await t.wait_phys(3)
	var dy0 := p.global_position.y
	BsInput.stick(100, Vector2(0, -1))
	await t.wait_phys(40)
	t.ok(p.get("held_by") == ch and p.global_position.y < dy0 - 2.0, "play: climbing down")
	await t.wait_until(func(): return p.get("held_by") == null, 200)
	BsInput.stick(100, Vector2.ZERO)
	t.ok(p.get("held_by") == null, "play: pushing down at the bottom lets go")

	# --- zip line: top to bottom, let go at the end
	var zp: Node3D = toys["zip"]
	var z0: Vector3 = zp.point(1.0)
	_put(t, 0, z0 + Vector3(0, -1.9, 0), Vector3(3, 0, 0))
	await t.wait_phys(3)
	t.ok(p.get("held_by") == zp, "play: zip line grabs a hero")
	t.ok(String(p.get("state")) == "zip", "play: pose is zip")
	var shots0 := int(p.get("shots_fired"))
	t.hold(0, "fire", true)
	var ended: bool = await t.wait_until(func(): return p.get("held_by") == null, 600)
	t.hold(0, "fire", false)
	var zb: Vector2 = zp.b
	t.ok(ended and int(zp.finished) >= 1 and p.global_position.x > zb.x - 2.5, "play: zip carries to the bottom and lets go (x %.1f)" % p.global_position.x)
	t.ok(int(p.get("shots_fired")) - shots0 >= 3, "play: shooting while zipping")

	# --- main path with plain inputs: run + jump into swing 1, fling when swinging forward,
	# catch swing 2 / the fixed bar, land past the pit (x > 143)
	_put(t, 0, Vector3(117.0, 0.1, 0))
	await t.wait_phys(5)
	var crossed := false
	var max_x := 0.0
	var bars := {}
	BsInput.stick(100, Vector2(1, 0))
	for f in 1500:
		await t.wait_phys(1)
		var hb = p.get("held_by")
		if hb != null:
			bars[hb.get_instance_id()] = true
		max_x = maxf(max_x, p.global_position.x)
		if hb == null and bool(p.get("on_ground")) and p.global_position.x > 121.2 and p.global_position.x < 122.5:
			t.press(0, "jump", 12)
		elif hb != null and hb.get("theta") != null and float(hb.theta) > 0.35 and float(hb.omega) > 0.3:
			t.press(0, "jump", 2)
		if f % 20 == 0 and OS.get_cmdline_user_args().has("--pg_trace"):
			print("    f%d x%.1f y%.1f held %s" % [f, p.global_position.x, p.global_position.y, str(hb)])
		if p.global_position.x > 143.5 and bool(p.get("on_ground")) and p.global_position.y > -0.5:
			crossed = true
			break
	BsInput.stick(100, Vector2.ZERO)
	t.ok(crossed and bars.size() >= 2, "play: swing pit crossable with run + timed ✕ (max x %.1f, bars used %d)" % [max_x, bars.size()])

	# --- co-op: 4 heroes on one swing and one zip line
	c = await _begin(t, 4)
	toys = c.toys
	sw = toys["swing"]
	bp = sw.bar_pos()
	for i in 4:
		_put(t, i, bp + Vector3(-0.3 + i * 0.2, -1.9, 0), Vector3(3, 0, 0))
	await t.wait_phys(3)
	t.ok((sw.riders as Array).size() == 4, "play: co-op: 4 heroes share a swing bar (%d)" % (sw.riders as Array).size())
	await t.wait_phys(40)
	await t.shot("play_coop_swing")
	for i in 4:
		t.press(i, "jump", 2)
	await t.wait_phys(3)
	t.ok((sw.riders as Array).is_empty(), "play: co-op: all 4 fling off")
	zp = toys["zip"]
	for i in 4:
		_put(t, i, zp.point(1.0 + i * 1.5) + Vector3(0, -1.9, 0), Vector3(2, 0, 0))
	await t.wait_phys(3)
	t.ok((zp.riders as Dictionary).size() == 4, "play: co-op: 4 heroes ride one zip line")
	await t.wait_phys(30)
	await t.shot("play_coop_zip")
	await t.wait_until(func(): return (zp.riders as Dictionary).is_empty(), 700)
	t.ok(int(zp.finished) >= 4, "play: co-op: all 4 reach the end (%d)" % int(zp.finished))
	BsInput.clear_fake()
