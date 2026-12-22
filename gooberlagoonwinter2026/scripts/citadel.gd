extends Node3D
## The Gloam Citadel: hidden under the open sea at world (160, 0, 160) until all
## three Wind Sigils are held ("citadel_risen"). Before that only a slow,
## bubbling whirlpool marks the spot. Sail close afterwards and it rises.
##   Gate Court   - shoot two Gloam eyes (bow) to open the gate
##   Storm Arena  - THE GLOAM: 3 phases stolen from Wren's memories
##   Rook's cocoon, then ending.gd (homecoming + credits)
## Flags: citadel_up, cit_gate, cit_boss1, cit_boss2, gloam_beaten, rook_rescued, ending_done

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const GK = preload("res://scripts/keep_galecrag.gd")
const Fx = preload("res://scripts/fx.gd")
const Ending = preload("res://scripts/ending.gd")
const Cine = preload("res://scripts/cine.gd")   # cine agent: shared cutscene camera kit

const CENTER := Vector3(160, 0, 160)
const ROCK := Color("3a3150")
const STONE := Color("5b5070")
const GLOAM := Color("6a3fb0")
const ICE_IDS := ["icerod", "ice_rod"]

var whirl: Node3D
var fort: Node3D
var beacon: Node3D
var eyes: Array = []
var gate_door
var boss
var cocoon: Node3D
var rising := false
var barrels_cleared := false
var post_checked := false
var ending_resumed := false
var t := 0.0


func _init() -> void:
	name = "Citadel"
	position = CENTER


func _ready() -> void:
	# a save made mid-fight must not leave the boss flags stuck on
	Game.set_flag("final_boss_active", false)
	if Game.flag("citadel_up"):
		Game.set_flag("boss_active", false)
		if Music.force_track == "boss":
			Music.force_track = ""
	_whirlpool()
	if Game.flag("citadel_up"):
		_build()
		whirl.visible = false


func dock_point() -> Vector3:
	return CENTER + Vector3(-1, 0, -1).normalized() * 64.0


func gate_point() -> Vector3:
	return to_global(Vector3(-24, 3.4, -24))


func arena_point() -> Vector3:
	return to_global(Vector3(0, 3.4, 8))


# ====================================================================== secret

func _whirlpool() -> void:
	whirl = Node3D.new()
	add_child(whirl)
	for i in 4:
		var r := Toon.add_mesh(whirl, Toon.torus_mesh(2.0 + i * 3.0, 2.6 + i * 3.0), Color("2f5f86").lerp(GLOAM, 0.2 * i), Vector3(0, 0.05 - i * 0.02, 0), Vector3.ZERO, false)
		r.scale = Vector3(1, 0.05, 1)
		r.transparency = 0.35 + i * 0.12
	for i in 8:
		var b := Toon.ball(whirl, 0.25, Color("dff4ff"), Vector3(randf_range(-3, 3), 0.1, randf_range(-3, 3)), Vector3.ONE, false)
		b.set_meta("bubble", randf() * 3.0)
	var sp := Toon.ball(whirl, 0.3, Color("fff3a0"), Vector3(0, 0.8, 0), Vector3.ONE, false)
	sp.material_override = Toon.mat(Color("fff3a0"), false, 3.0)
	sp.set_meta("sparkle", true)
	beacon = Node3D.new()
	add_child(beacon)
	for i in 5:
		var c := Toon.ball(beacon, 26.0 - i * 3.0, Color("2b2238").lerp(GLOAM, i * 0.1), Vector3(sin(i) * 6.0, 70.0 + i * 12.0, cos(i) * 6.0), Vector3(1.4, 0.45, 1.4), false)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.visible = Game.flag("citadel_risen")


func _process(delta: float) -> void:
	t += delta
	if not barrels_cleared and Game.main:
		barrels_cleared = true
		for n in Game.main.get_children():
			if n is Area3D and "got" in n and Vector2(n.global_position.x - CENTER.x, n.global_position.z - CENTER.z).length() < 85.0:
				n.queue_free()
	if not post_checked and Game.main and Game.main.home:
		post_checked = true
		if Game.flag("ending_done"):
			Ending.postgame()
	# Rook was freed but the game closed before the credits: play the homecoming
	if not ending_resumed and Game.started and Game.flag("rook_rescued") and not Game.flag("ending_done") and Game.can_act() and Game.player and Game.player.state == "normal":
		ending_resumed = true
		Ending.run()
	beacon.visible = Game.flag("citadel_risen")
	beacon.rotation.y += delta * 0.1
	if whirl.visible:
		whirl.rotation.y -= delta * 0.8
		for c in whirl.get_children():
			if c.has_meta("bubble"):
				var k := fmod(t + float(c.get_meta("bubble")), 3.0) / 3.0
				c.position.y = k * 0.8
				c.scale = Vector3.ONE * (1.0 - k)
			elif c.has_meta("sparkle"):
				c.visible = int(t * 2.0) % 3 == 0
	var p = Game.player
	if p == null:
		return
	var d := Vector2(p.global_position.x - CENTER.x, p.global_position.z - CENTER.z).length()
	if not Game.flag("citadel_risen") and p.in_boat and d < 22.0 and not Game.flag("cit_whirl_hint") and Game.lock_count == 0:
		Game.set_flag("cit_whirl_hint")
		Game.hud.toast("Old Rudder: Brr. The water's spinning here... and something down there is LOOKING at me." + ("\nSquall: Bubbles. Great. The sea is burping. Very ominous." if Game.flag("squall_joined") else ""), 6.0)
	if Game.flag("citadel_risen") and not Game.flag("citadel_up") and not rising and p.in_boat and d < 170.0 and Game.can_act():
		rise()
	# Wren left the fight (sailed off, warped away): reset the Gloam so the
	# boss music and flags don't follow her round the world; it restarts
	# from the top when she steps back into the arena.
	if boss and is_instance_valid(boss) and boss.phase >= 1 and boss.phase <= 3 and not boss.busy and d > 90.0:
		boss.set_phase(0)
		boss.phase = 0
		Game.set_flag("boss_active", false)
		Game.set_flag("final_boss_active", false)
		if Music.force_track == "boss":
			Music.force_track = ""


# ====================================================================== rising

func rise() -> void:
	if rising or Game.flag("citadel_up"):
		return
	rising = true
	Game.lock()
	var p = Game.player
	p.state = "cutscene"
	var b = Game.boat
	b.speed = 0.0
	b.sail_up = false
	b.global_position = dock_point()
	b.look_at(CENTER, Vector3.UP)
	b.rotate_y(PI)
	# cine agent: behind Old Rudder, pushing in on the whirlpool; then a low
	# tilt-up as the Citadel rises, lightning and shakes; then a slow orbit
	Cine.begin(self)
	var bpos: Vector3 = b.global_position
	var to_c := Vector3(CENTER.x - bpos.x, 0, CENTER.z - bpos.z).normalized()
	Cine.grade(Color("2a1450"), 0.18, 2.0)
	Cine.dolly(bpos - to_c * 16.0 + Vector3(0, 7, 0), bpos - to_c * 11.0 + Vector3(0, 5, 0), CENTER + Vector3(0, 2, 0), CENTER + Vector3(0, 4, 0), 7.0, 55.0, 46.0)
	await Game.say([["Old Rudder", "The Sigils... they're pulling us right to that whirlpool. Hold on, Wren. Something BIG is coming up."]])
	_build()
	fort.position.y = -45.0
	Sfx.play("thunder")
	Cine.sting("danger")
	Cine.flash(Color("d8c8ff"), 0.5, 0.6)
	Cine.grade(Color("2a1450"), 0.3, 3.0)
	var low: Vector3 = CENTER - to_c * 95.0 + to_c.cross(Vector3.UP) * 25.0 + Vector3(0, 3, 0)
	Cine.dolly(low, low + to_c * 12.0 + Vector3(0, 2, 0), CENTER + Vector3(0, 2, 0), CENTER + Vector3(0, 22, 0), 6.0, 58.0, 50.0)
	var tw := create_tween()
	tw.tween_property(fort, "position:y", 0.0, 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for i in 12:
		Cine.shake(0.45 if i < 9 else 0.25, 0.5)
		if i % 4 == 1:
			Cine.flash(Color("d8c8ff"), 0.3, 0.35)
		var a := randf() * TAU
		var sp := CENTER + Vector3(cos(a) * 45.0, 0.2, sin(a) * 45.0)
		Fx.splash(sp, true)
		if Game.main.has_method("add_ring"):
			Game.main.add_ring(sp, 6.0)
		if i % 3 == 0:
			Sfx.play("explosion", 0.1, -8.0)
		await get_tree().create_timer(0.5).timeout
	if tw.is_running():
		await tw.finished
	fort.position.y = 0.0
	whirl.visible = false
	Game.set_flag("citadel_up")
	# the reveal: a slow, wide orbit around the risen fortress
	var a0 := atan2(-to_c.x, -to_c.z)
	Cine.orbit(CENTER, 100.0, 24.0, a0 - 0.35, a0 + 0.35, 14.0, 52.0, 14.0)
	await Game.say([
		["★", "Water pours off black towers in roaring waterfalls. The Gloam Citadel looms over the sea, crackling with purple lightning."],
		["Squall", "Okay. OKAY. I take back everything I said about the scary castle. This one's scarier."],
	])
	# Wren's resolve, then Old Rudder sends her off
	Cine.turn(p.model, CENTER)
	Cine.face(p.model, 2.6, 1.35, 1.1)
	await Game.say([["Wren", "Rook's in there. I can feel it."]])
	Cine.grade(Color("2a1450"), 0.12, 1.5)
	Cine.dolly(bpos - to_c * 9.0 + Vector3(0, 3.5, 0), bpos - to_c * 7.0 + Vector3(0, 3.0, 0), CENTER + Vector3(0, 12, 0), CENTER + Vector3(0, 14, 0), 5.0, 50.0)
	await Game.say([["Old Rudder", "Then go get him, Captain. I'll keep the sail warm."]])
	Cine.end()
	p.state = "normal"
	rising = false
	Game.unlock()
	Game.set_objective("Storm the Gloam Citadel and bring Rook home!")


# ====================================================================== build

func _build() -> void:
	if fort != null:
		return
	fort = Node3D.new()
	fort.set_meta("no_climb", true)   # no climbing over the gate wall
	add_child(fort)
	Toon.land(fort, 56, 48, -5.0, 1.0, Color("7a6f8a"))
	Toon.land(fort, 44, 40, 1.0, 3.0, ROCK)
	# outer towers
	for i in 8:
		var a := i * TAU / 8.0 + 0.2
		var r := 37.0
		Toon.solid(fort, Toon.cyl_mesh(3.0, 3.8, 26.0, 8), STONE.darkened(0.2), Vector3(cos(a) * r, 16.0, sin(a) * r))
		var cap := Toon.cyl(fort, 0.0, 4.2, 7.0, GLOAM, Vector3(cos(a) * r, 32.5, sin(a) * r))
		cap.material_override = Toon.mat(GLOAM.lightened(0.15), true, 1.4)
	# central spire behind the arena
	Toon.solid(fort, Toon.cyl_mesh(5.0, 8.0, 40.0, 10), STONE.darkened(0.35), Vector3(0, 23.0, -2))
	var orb := Toon.ball(fort, 4.0, GLOAM, Vector3(0, 46.0, -2))
	orb.material_override = Toon.mat(GLOAM.lightened(0.3), false, 2.2)
	# gate court (NW, facing Windmere): an inner wall ring with one gate
	var wall_r := 26.0
	for i in 20:
		var a := i * TAU / 20.0
		var dir := Vector3(cos(a), 0, sin(a))
		if dir.dot(Vector3(-1, 0, -1).normalized()) > 0.985:
			continue
		var w := Toon.solid_box(fort, Vector3(8.6, 9.0, 2.0), STONE, dir * wall_r + Vector3(0, 7.5, 0))
		w.rotation.y = atan2(dir.x, dir.z)
	var g := Node3D.new()
	g.position = Vector3(-1, 0, -1).normalized() * wall_r + Vector3(0, 3.0, 0)
	g.rotation.y = atan2(-1.0, -1.0)
	fort.add_child(g)
	for sx in [-1.0, 1.0]:
		Toon.solid_box(g, Vector3(2.0, 12, 2.4), STONE.darkened(0.3), Vector3(sx * 3.2, 6, 0))
	Toon.solid_box(g, Vector3(8.4, 2.0, 2.4), STONE.darkened(0.3), Vector3(0, 11, 0))
	gate_door = GK.Door.new()
	gate_door.id = "cit_gate"
	gate_door.size_scale = Vector3(1.1, 1.6, 1.0)
	g.add_child(gate_door)
	Toon.sign_label(g, "The Gloam Citadel", Vector3(0, 15, 2), 90, Color("c9b0ff"))
	PropsScript.signpost(g, Vector3(5.0, 0, 6.0), "Carved warning", [
		"TWO EYES WATCH THE STORM'S DOOR. BLIND THEM, AND THE DOOR FORGETS TO STAY SHUT.",
		"(Hold {aim} to aim the bow, {fire} to shoot.)",
	], 225)
	# the eyes on the gate towers
	for sx in [-1.0, 1.0]:
		var e = GK.EyeSwitch.new()
		e.position = Vector3(sx * 3.2, 13.6, 1.4)
		e.callback = _on_eye
		g.add_child(e)
		if Game.flag("cit_gate"):
			e.set_on(false)
		eyes.append(e)
	for pp in [Vector3(-30, 3, -24), Vector3(-24, 3, -31), Vector3(-33, 3, -30)]:
		PropsScript.crate(fort, pp, "random", true)
	# arena floor and Rook's cocoon
	var arena := Toon.solid(fort, Toon.cyl_mesh(20, 21, 0.8, 28), Color("4a405f"), Vector3(0, 3.4, 4))
	arena.name = "ArenaFloor"
	for i in 10:
		var a := i * TAU / 10.0
		var gl := Toon.cyl(fort, 0.5, 0.5, 0.1, GLOAM, Vector3(cos(a) * 17.0, 3.85, 4 + sin(a) * 17.0), Vector3.ZERO, false)
		gl.material_override = Toon.mat(GLOAM.lightened(0.3), false, 1.8)
	for pp in [Vector3(-14, 3.8, 14), Vector3(14, 3.8, 14), Vector3(-15, 3.8, -4), Vector3(15, 3.8, -4)]:
		PropsScript.crate(fort, pp, "arrows", true)
	PropsScript.crate(fort, Vector3(0, 3.8, 18), "heart", true)
	cocoon = Node3D.new()
	cocoon.position = Vector3(0, 14.0, 4)
	fort.add_child(cocoon)
	Toon.ball(cocoon, 1.6, Color("2b2238"), Vector3.ZERO, Vector3(1, 1.6, 1))
	for i in 6:
		var s := Toon.cyl(cocoon, 0.12, 0.12, 4.0, GLOAM, Vector3(0, 0, 0), Vector3(randf_range(-40, 40), i * 30, randf_range(-40, 40)), false)
		s.material_override = Toon.mat(GLOAM.lightened(0.2), false, 1.5)
	Toon.cyl(cocoon, 0.08, 0.08, 20.0, Color("161018"), Vector3(0, 11, 0), Vector3.ZERO, false)
	cocoon.visible = not Game.flag("rook_rescued")
	if not Game.flag("gloam_beaten"):
		boss = GloamBoss.new()
		boss.cit = self
		boss.position = Vector3(0, 3.8, 4)
		fort.add_child(boss)
		var trig := Area3D.new()
		trig.collision_layer = 0
		trig.collision_mask = 2
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 12.0
		sh.height = 6.0
		cs.shape = sh
		trig.add_child(cs)
		trig.position = Vector3(0, 4.5, 6)
		fort.add_child(trig)
		trig.body_entered.connect(_on_arena)
	elif not Game.flag("rook_rescued"):
		_cocoon_down()


func _on_eye() -> void:
	for e in eyes:
		if not e.lit:
			return
	if gate_door and not gate_door.opened:
		gate_door.open()
		Game.hud.toast("Both eyes squeeze shut. The Citadel's gate grinds open!")
		Game.set_objective("Enter the heart of the Gloam Citadel")


func _on_arena(b: Node) -> void:
	if b == Game.player and boss and is_instance_valid(boss) and boss.phase == 0:
		start_boss()


# ====================================================================== the Gloam

func start_boss() -> void:
	if boss == null or boss.phase != 0:
		return
	boss.phase = -1
	Game.set_flag("boss_active", true)
	Game.set_flag("final_boss_active", true)
	Music.force_track = "boss"
	# cine agent: the cocoon, the Gloam's voice, the reveal, Squall's call to arms
	Cine.begin(self)
	var ac := _arena_c()
	var wp: Vector3 = Game.player.global_position
	var away := Vector3(wp.x - ac.x, 0, wp.z - ac.z).normalized()
	if away.length() < 0.1:
		away = Vector3.BACK
	var cc: Vector3 = cocoon.global_position if cocoon else ac + Vector3(0, 10, 0)
	Cine.dolly(wp + away * 4.0 + Vector3(0, 1.5, 0), wp + away * 2.5 + Vector3(0, 1.3, 0), cc, cc + Vector3(0, -0.5, 0), 6.0, 52.0, 40.0)
	await Game.say([["Rook (in the cocoon)", "W-Wren?! Get out of here! It's not a monster, it's... it's EVERYTHING you're scared of!"]])
	Cine.grade(Color("2a1450"), 0.28, 2.0)
	Cine.dolly(ac + away * 18.0 + Vector3(0, 2.0, 0), ac + away * 14.0 + Vector3(0, 3.0, 0), ac + Vector3(0, 3, 0), ac + Vector3(0, 6, 0), 6.0, 60.0, 50.0)
	await Game.say([["The Gloam", "Little sister. Little Wren. Always one step behind him. Let me show you what you remember..."]])
	await _reveal(1, ac, away)
	await Game.say([["★", "The shadows twist into wings. Into a beak. Into the thing that took Rook from the lighthouse."]])
	Cine.turn(Game.player.model, ac)
	Cine.face(Game.player.model, 2.4, 1.15, 0.45)
	await Game.say([["Squall", "Oh, come ON. It's the bird AGAIN?! Shoot it down, kid! Arrows or the claw, then bonk it!"]])
	Cine.end()
	if boss and is_instance_valid(boss):
		boss.set_phase(1)
	Game.set_objective("Defeat the Gloam!")


## cine agent: the arena's middle (where the Gloam takes shape).
func _arena_c() -> Vector3:
	return fort.to_global(Vector3(0, 3.8, 4)) if fort else to_global(Vector3(0, 3.8, 4))


## cine agent: a low wide shot as the Gloam takes its next shape (visual only:
## set_phase() still owns the real visibility once the dialog is done).
func _reveal(n: int, ac: Vector3, away: Vector3) -> void:
	Sfx.play("thunder")
	Cine.sting("danger")
	Cine.flash(Color("d8c8ff"), 0.6, 0.6)
	Cine.shake(0.5, 0.8)
	if boss and is_instance_valid(boss):
		boss.wing.visible = n == 1
		boss.crank.visible = n == 2
		boss.storm.visible = n == 3
	var side := away.cross(Vector3.UP)
	var h := 10.0 if n == 3 else 6.0
	Cine.dolly(ac + away * 24.0 + side * 8.0 + Vector3(0, 1.0, 0), ac + away * 20.0 + side * 5.0 + Vector3(0, 1.6, 0), ac + Vector3(0, 3, 0), ac + Vector3(0, h, 0), 3.5, 64.0, 58.0)
	await Cine.hold(0.6)


func on_phase(n: int) -> void:
	Music.set_boss_phase(n)
	Cine.begin(self)
	var ac := _arena_c()
	var wp: Vector3 = Game.player.global_position
	var away := Vector3(wp.x - ac.x, 0, wp.z - ac.z).normalized()
	if away.length() < 0.1:
		away = Vector3.BACK
	Cine.slowmo(0.3, 0.5)
	Cine.grade(Color("2a1450"), 0.3, 1.0)
	Cine.dolly(ac + away * 16.0 + Vector3(0, 6, 0), ac + away * 12.0 + Vector3(0, 5, 0), ac + Vector3(0, 3, 0), ac + Vector3(0, 4, 0), 5.0, 55.0, 48.0)
	match n:
		2:
			Game.set_flag("cit_boss1")
			await Game.say([["The Gloam", "You lost him once on that lighthouse. You'll sink the next one too. Just like your grandfather did."]])
			await _reveal(2, ac, away)
			await Game.say([["★", "The shadows rise up into a giant, rotten Old Rudder, jaws creaking open."]])
			Cine.turn(Game.player.model, ac)
			Cine.dolly(wp + away * 3.5 + Vector3(0, 1.8, 0), wp + away * 4.5 + Vector3(0, 2.2, 0), ac + Vector3(0, 4, 0), ac + Vector3(0, 4, 0), 6.0, 50.0)
			await Game.say(Ending_cast([
				["Old Rudder (from the shore)", "THAT IS NOT MY FACE. My face is HANDSOME."],
				["Squall", "Big mouth, kid. You know what goes in big mouths. Bombs. Bombs go in big mouths."],
			]))
		3:
			Game.set_flag("cit_boss2")
			await Game.say([["The Gloam", "ENOUGH. You are small. You are ALONE."]])
			await _reveal(3, ac, away)
			await Game.say([["★", "The Gloam tears upward into a towering storm with a burning heart, wrapped in four shadow seals."]])
			# Wren's answer: the big Wind Waker zoom, and the colour comes back
			Cine.turn(Game.player.model, ac)
			Cine.grade(Color("ffd890"), 0.1, 1.2)
			Cine.face(Game.player.model, 2.4, 1.15, -0.45)
			await Game.say([["Wren", "I'm not small. And I'm NOT alone. ...Squall, Old Rudder, Rook. Let's finish this."]])
			await Game.say(Ending_cast([["Squall", "Hit every seal with something different, kid! Arrow, claw, bomb, ice! Then go for the heart!"]]))
	Cine.end()


static func Ending_cast(lines: Array) -> Array:
	var out: Array = []
	for l in lines:
		if Game.flag("squall_joined") or not str(l[0]).begins_with("Squall"):
			out.append(l)
	return out


func on_boss_beaten() -> void:
	Game.set_flag("gloam_beaten")
	Game.set_flag("boss_active", false)
	Game.set_flag("final_boss_active", false)
	Music.force_track = ""
	# cine agent: the finishing blow plays out wide in slow motion, then the
	# Gloam's last words, Wren's answer, and the sun breaking through
	Cine.begin(self)
	var ac := _arena_c()
	var wp: Vector3 = Game.player.global_position
	var away := Vector3(wp.x - ac.x, 0, wp.z - ac.z).normalized()
	if away.length() < 0.1:
		away = Vector3.BACK
	var side := away.cross(Vector3.UP)
	Cine.dolly(ac + away * 20.0 + side * 8.0 + Vector3(0, 1.5, 0), ac + away * 24.0 + side * 10.0 + Vector3(0, 3.0, 0), ac + Vector3(0, 8, 0), ac + Vector3(0, 10, 0), 4.0, 60.0, 64.0)
	Cine.slowmo(0.35, 1.2)
	Cine.sting("victory")
	for i in 5:
		Fx.explosion(to_global(Vector3(randf_range(-6, 6), randf_range(6, 16), randf_range(-8, 2))), 5.0)
		Cine.shake(0.35, 0.4)
		if i % 2 == 0:
			Cine.flash(Color(1, 0.95, 0.85), 0.35, 0.3)
		await get_tree().create_timer(0.25).timeout
	beacon.visible = false
	Cine.grade(Color("2a1450"), 0.2, 0.6)
	Cine.dolly(ac + away * 12.0 + Vector3(0, 5, 0), ac + away * 10.0 + Vector3(0, 4.5, 0), ac + Vector3(0, 4, 0), ac + Vector3(0, 4, 0), 5.0, 50.0, 44.0)
	await Game.say([["The Gloam", "...but... you were... afraid..."]])
	Cine.turn(Game.player.model, ac)
	Cine.face(Game.player.model, 2.4, 1.15, 0.45)
	await Game.say([["Wren", "I was. I still am. I came anyway."]])
	# sunlight: the grade swings from purple to warm gold, the camera tilts up
	Cine.grade(Color("ffd890"), 0.16, 2.5)
	Cine.flash(Color(1, 0.95, 0.8), 0.5, 1.6)
	var cc: Vector3 = cocoon.global_position if cocoon else ac + Vector3(0, 10, 0)
	Cine.dolly(wp + away * 5.0 + side * 2.0 + Vector3(0, 1.2, 0), wp + away * 7.0 + side * 3.0 + Vector3(0, 1.8, 0), ac + Vector3(0, 4, 0), cc + Vector3(0, 8, 0), 8.0, 55.0, 60.0)
	await Game.say([["★", "The storm breaks apart like a sigh. Sunlight falls on the Citadel for the first time in fifty years, and the cocoon drifts down."]])
	_cocoon_down()
	if cocoon:
		Cine.dolly(wp + away * 6.0 + Vector3(0, 2.0, 0), wp + away * 5.0 + Vector3(0, 1.8, 0), cc, fort.to_global(Vector3(0, 5.6, 9.5)), 2.0, 52.0, 46.0)
		await Cine.hold(2.0)
	Cine.end()


func _cocoon_down() -> void:
	if cocoon == null:
		return
	var tw := create_tween()
	# cine agent: drift down in FRONT of the central tower (z=4 sat inside its base)
	tw.tween_property(cocoon, "position", Vector3(0, 5.6, 9.5), 2.0).set_trans(Tween.TRANS_SINE)
	var it := CocoonSpot.new()
	it.cit = self
	it.position = Vector3(0, 3.8, 6.5)
	fort.add_child(it)
	Game.set_objective("Free Rook from the Gloam cocoon!")


func free_rook() -> void:
	if Game.flag("rook_rescued"):
		return
	ending_resumed = true
	Game.set_flag("rook_rescued")
	Sfx.play("break")
	PropsScript.fx_burst(cocoon.global_position, GLOAM.lightened(0.3), 24)
	cocoon.visible = false
	var r = preload("res://scripts/npc.gd").new()
	r.npc_name = "Rook"
	r.look = Ending.ROOK_LOOK
	r.position = Vector3(0, 3.8, 9.5)   # cine agent: out of the tower's base, where the cocoon landed
	fort.add_child(r)
	Music.stinger("item_get")
	# cine agent: the reunion, framed close, with reaction zooms and a warm grade
	Cine.begin(self)
	var wp: Vector3 = Game.player.global_position
	var rp: Vector3 = r.global_position
	var mid := (wp + rp) * 0.5
	var side := (rp - wp).cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
	Cine.flash(Color(1, 0.95, 0.85), 0.6, 0.8)
	Cine.grade(Color("ffd890"), 0.14, 1.0)
	Cine.dolly(mid + side * 6.5 + Vector3(0, 1.8, 0), mid + side * 5.0 + Vector3(0, 1.6, 0), mid + Vector3(0, 1.1, 0), mid + Vector3(0, 1.2, 0), 8.0, 50.0, 46.0)
	await get_tree().process_frame
	if is_instance_valid(r) and r.model:
		r.face_player = false
		Cine.turn(r.model, wp)
		Cine.turn(Game.player.model, rp)
		Cine.emote(r.model, "surprise", 0.8)
	await Game.say([["★", "You tear the cocoon open. Rook tumbles out, blinking, covered in shadow goo."]])
	if is_instance_valid(r) and r.model:
		Cine.face(r.model, 2.6, 1.3, 0.45)
	await Game.say([["Rook", "...Wren? You came all this way. By yourself?"]])
	Cine.face(Game.player.model, 2.4, 1.15, -0.45, "laugh")
	await Game.say(Ending_cast([
		["Wren", "Not by myself. I had a grumpy boat and a rude seagull."],
		["Squall", "ADULT seagull."],
	]))
	Cine.dolly(mid + side * -5.5 + Vector3(0, 1.5, 0), mid + side * -4.5 + Vector3(0, 1.4, 0), mid + Vector3(0, 1.2, 0), mid + Vector3(0, 1.2, 0), 10.0, 46.0, 42.0)
	await Game.say([["Rook", "I heard everything it said to you. About being small. About being behind me."]])
	if is_instance_valid(r) and r.model:
		Cine.face(r.model, 2.6, 1.3, 0.45)
	await Game.say([["Rook", "It was wrong. You're the bravest person I know. Grandpa's compass always pointed to you, you know. Not north. You."]])
	Cine.emote(Game.player.model, "sad", 2.4)
	Cine.face(Game.player.model, 2.4, 1.15, -0.45)
	await Game.say([["Wren", "...Don't you EVER get kidnapped by a bird again."]])
	if is_instance_valid(r) and r.model:
		Cine.emote(r.model, "laugh", 1.4)
	Cine.dolly(mid + side * 5.0 + Vector3(0, 1.6, 0), mid + side * 7.5 + Vector3(0, 3.5, 0), mid + Vector3(0, 1.1, 0), mid + Vector3(0, 1.4, 0), 9.0, 46.0, 52.0)
	await Game.say([["Rook", "Deal. Hug?"]])
	Cine.emote(Game.player.model, "laugh", 2.0)
	await Game.say(Ending_cast([["★", "It's a very long hug. Squall pretends to look at the clouds."]]))
	Cine.shake(0.2, 0.4)
	await Game.say([["Old Rudder (from the shore)", "Are we DONE? Some of us are SOAKING over here! Let's go HOME!"]])
	Cine.end(true)   # ending.gd fades out from this shot and stages the homecoming
	await Ending.run()
	# Rook went home with Wren: he waits at the lighthouse now, not in the arena
	if is_instance_valid(r):
		r.queue_free()


func debug_views() -> Array:
	# the tour shows the risen Citadel and the homecoming party (saving is off)
	_build()
	whirl.visible = false
	if Game.main and Game.main.home and not Game.main.home.has_node("Homecoming"):
		Ending._build_party(Game.main.home)
	var hm: Node3D = Game.main.home
	return [
		{"name": "61_citadel_risen", "boat": true, "pos": dock_point() + Vector3(-30, 0, -30), "yaw": PI * 1.25, "pitch": -0.05},
		{"name": "62_citadel_gate", "pos": gate_point() + Vector3(-6, 0, -6), "yaw": PI * 1.25, "pitch": -0.2},
		{"name": "63_citadel_arena", "pos": arena_point() + Vector3(0, 0, 10), "yaw": 0.0, "pitch": -0.1},
		{"name": "64_homecoming", "pos": hm.to_global(Vector3(-4, 2.6, 8)), "yaw": 0.0, "pitch": -0.15, "time": 19.4},
	]


## Interact spot under the lowered cocoon.
class CocoonSpot extends Node3D:
	var cit
	var interact_radius := 4.0

	func _ready() -> void:
		add_to_group("interactable")

	func can_interact() -> bool:
		return not Game.flag("rook_rescued")

	func get_prompt() -> String:
		return "Free Rook!"

	func interact() -> void:
		cit.free_rook()


## THE GLOAM. phase 1: shadow Gloamwing (bow/claw knock down, sword x3);
## phase 2: giant shadow Old Rudder (feed it 2 bombs); phase 3: storm heart
## (break its seals with different tools, then strike the heart x3).
class GloamBoss extends Area3D:
	var cit
	var phase := 0          # 0 waiting, -1 intro, 1 wing, 2 crank, 3 storm, 4 beaten
	var state := "idle"     # fly | down | idle
	var t := 0.0
	var ang := 0.0
	var hits := 0
	var hit_cd := 0.0
	var tools := {}
	var model: Node3D
	var wing: Node3D
	var crank: Node3D
	var storm: Node3D
	var mouth: Node3D
	var mouth_open := false
	var lock_height := 2.0
	var busy := false
	var cs: CollisionShape3D
	var supply_t := 0.0
	var bolt_t := 3.0
	var bolts: Array = []      # [marker MeshInstance3D, time left]
	var warned := false

	func _ready() -> void:
		add_to_group("grapple_target")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		cs = CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 2.8
		cs.shape = sh
		cs.position.y = 2.0
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		var dark := Color("1d1228")
		# phase 1 body: a shadow Gloamwing
		wing = Node3D.new()
		model.add_child(wing)
		var gw := Node3D.new()      # shadow Gloamwing look: char_models.gd (model agent)
		gw.position = Vector3(0, 2, 0)
		gw.scale = Vector3.ONE * 1.6
		wing.add_child(gw)
		preload("res://scripts/char_models.gd").gloamwing(gw)
		# phase 2 body: a giant shadow Old Rudder head
		crank = Node3D.new()
		crank.visible = false
		model.add_child(crank)
		var ck := Node3D.new()      # shadow Old Rudder look: char_models.gd (model agent)
		ck.position = Vector3(0, 4, 0)
		ck.scale = Vector3.ONE * 6.8
		crank.add_child(ck)
		preload("res://scripts/char_models.gd").crankshaw_face(ck, true)
		mouth = Node3D.new()
		mouth.position = Vector3(0, 2.6, 2.6)
		crank.add_child(mouth)
		var jaw := Toon.box(mouth, Vector3(3.0, 0.6, 1.2), Color("ff7a3a"), Vector3.ZERO)
		jaw.material_override = Toon.mat(Color("ff7a3a"), false, 1.5)
		# phase 3: the storm with a heart
		storm = Node3D.new()
		storm.visible = false
		model.add_child(storm)
		for i in 7:
			Toon.ball(storm, 3.5 + i * 0.6, Color("2b2238").lerp(Color("5b3a7a"), i / 7.0), Vector3(sin(i * 1.7) * 3.0, 6.0 + i * 2.2, cos(i * 1.7) * 3.0), Vector3(1.3, 0.6, 1.3), false)
		var heart := Toon.ball(storm, 1.4, Color("ffd23f"), Vector3(0, 2.0, 0))
		heart.material_override = Toon.mat(Color("ffd23f"), true, 3.0)

	func set_phase(n: int) -> void:
		phase = n
		hits = 0
		t = 0.0
		tools.clear()
		wing.visible = n == 1
		crank.visible = n == 2
		storm.visible = n == 3
		state = "fly" if n == 1 else "idle"
		position = Vector3(0, 3.8, 4)
		model.position = Vector3.ZERO
		if n == 2:
			add_to_group("bomb_eater")
		else:
			remove_from_group("bomb_eater")
		if n >= 1 and n <= 3:
			add_to_group("enemy")
			_resupply(true)
		else:
			remove_from_group("enemy")
		for b in bolts:
			if is_instance_valid(b[0]):
				b[0].queue_free()
		bolts.clear()
		bolt_t = 3.0

	## Never soft-lock: each phase needs arrows/claw, bombs or ice. Drop
	## ammo in the arena whenever Wren is running low.
	func _resupply(force: bool = false) -> void:
		supply_t = 14.0
		var c: Vector3 = cit.to_global(Vector3(0, 4.6, 4))
		if Game.has("bow") and Game.arrows < 6:
			PropsScript.drop(c + Vector3(randf_range(-9, 9), 0, 10), "arrows")
			PropsScript.drop(c + Vector3(randf_range(-9, 9), 0, 11), "arrows")
		if Game.has("bombs") and Game.bombs < 2 and (phase == 2 or phase == 3):
			PropsScript.drop(c + Vector3(randf_range(-8, 8), 0, 12), "bombs")
		if force and Game.health <= 4:
			PropsScript.drop(c + Vector3(randf_range(-8, 8), 0, 13), "heart")

	func _bolt_tick(delta: float, p) -> void:
		# phase 3: lightning picks Wren's spot, marks it, then strikes (sidestep it!)
		bolt_t -= delta
		if bolt_t <= 0.0 and p and Game.can_act():
			bolt_t = randf_range(2.2, 3.2)
			var m := Toon.cyl(cit.fort, 2.4, 2.4, 0.06, Color("ff4ad8"), cit.fort.to_local(p.global_position) + Vector3(0, 0.08, 0), Vector3.ZERO, false)
			m.material_override = Toon.mat(Color("ff4ad8"), false, 2.2)
			m.transparency = 0.4
			bolts.append([m, 1.1])
			Sfx.play("menu", 0.05, -2.0)
		for i in range(bolts.size() - 1, -1, -1):
			var b: Array = bolts[i]
			var m: MeshInstance3D = b[0]
			b[1] -= delta
			if is_instance_valid(m):
				m.scale = Vector3.ONE * (0.6 + 0.4 * (1.0 - b[1] / 1.1))
			if b[1] <= 0.0:
				if is_instance_valid(m):
					var at := m.global_position
					Fx.explosion(at, 2.4)
					Sfx.play("thunder", 0.1, -4.0)
					if p and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < 2.6 and absf(p.global_position.y - at.y) < 3.0:
						Game.damage(3, at)
					m.queue_free()
				bolts.remove_at(i)

	func _process(delta: float) -> void:
		t += delta
		hit_cd -= delta
		var p = Game.target_near(global_position)
		if phase >= 1 and phase <= 3 and not busy:
			supply_t -= delta
			if supply_t <= 0.0:
				_resupply()
		match phase:
			1:
				if state == "fly":
					ang += delta * 0.8
					var ph := fmod(t, 5.0)
					model.position = Vector3(sin(ang) * 9.0, 7.0 + sin(t * 2.0), cos(ang) * 9.0)
					model.rotation.y = ang + PI * 0.5
					if ph > 3.2 and ph <= 4.0:
						# the tell: it hovers, shudders and screeches before diving
						model.position += Vector3(randf_range(-0.15, 0.15), 1.2, randf_range(-0.15, 0.15))
						if not warned:
							warned = true
							Sfx.play("thunder", 0.2, -10.0)
					elif ph > 4.0 and p:
						warned = false
						var to: Vector3 = (p.global_position - model.global_position)
						model.global_position += to * minf(1.0, delta * 3.0)
						if to.length() < 3.0 and hit_cd <= 0.0 and Game.can_act():
							hit_cd = 1.2
							Game.damage_body(p, 3, model.global_position)
				elif state == "down":
					model.position = model.position.lerp(Vector3(model.position.x, 0.0, model.position.z), delta * 6.0)
					if t > 5.0:
						state = "fly"
				position = Vector3(0, 3.8, 4)
			2:
				var ph2 := fmod(t, 6.0)
				mouth_open = ph2 > 3.0
				mouth.position.y = 1.8 if mouth_open else 2.6
				model.position.y = sin(t * 1.3) * 0.5
				if ph2 > 5.2:
					# the tell: it rears up before slamming the floor (jump over the wave!)
					model.position.y = 1.6 * (ph2 - 5.2) / 0.8
					if not warned:
						warned = true
						Sfx.play("thunder", 0.2, -8.0)
				if ph2 < 0.1 and warned and p and Game.can_act():
					warned = false
					Fx.splash(p.global_position, true)
					if Game.rig.has_method("shake"):
						Game.rig.shake(0.5)
					if p.is_on_floor() and p.global_position.distance_to(global_position) < 24.0:
						Game.damage_body(p, 2, global_position)
			3:
				storm.rotation.y += delta * 0.6
				model.position.y = 0.0
				if not busy:
					_bolt_tick(delta, p)
		cs.position = model.position + Vector3(0, 2.0, 0)

	func _knock() -> void:
		if phase == 1 and state == "fly":
			state = "down"
			t = 0.0
			Sfx.play("target", 0.0)
			Game.hud.toast("It crashes down! Strike it with your sword!", 2.5)

	func on_grapple(_from: Vector3) -> void:
		if phase == 1:
			_knock()
		elif phase == 3:
			_seal("claw")

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		if busy:
			return
		match phase:
			1:
				if how == "arrow":
					_knock()
				elif how == "sword" and state == "down":
					_hurt()
					if hits >= 3:
						_next(2)
			2:
				if how != "bomb":
					Game.hud.toast("Squall: It's a MOUTH, kid. Feed it a BOMB when it opens!", 2.5)
			3:
				if how == "arrow" or how == "bomb" or how.contains("ice") or how == "freeze":
					_seal("ice" if how.contains("ice") or how == "freeze" else how)
				elif how == "sword" and tools.size() >= _needed():
					_hurt()
					if hits >= 3:
						_beaten()

	func on_freeze() -> void:
		on_hit(2, Vector3.ZERO, "ice")

	## The Rime Rod's frost bolt calls on_frost (icerod.gd). Without this the
	## ice seal in phase 3 could never break: a soft-lock with the rod in hand.
	func on_frost(_p: Vector3, _d: Vector3) -> void:
		if phase == 1:
			_knock()   # a frozen wing drops it too
		else:
			on_hit(2, Vector3.ZERO, "ice")

	func _needed() -> int:
		var n := 3
		for id in ICE_IDS:
			if Game.has(id):
				n = 4
		return n

	func _seal(kind: String) -> void:
		if tools.has(kind):
			Game.hud.toast("That seal's already broken! Try a different tool.", 2.0)
			return
		tools[kind] = true
		Sfx.play("glass", 0.0, 2.0)
		PropsScript.fx_burst(global_position + model.position + Vector3(0, 3, 0), Color("c9b0ff"), 16)
		var left := _needed() - tools.size()
		if left > 0:
			Game.hud.toast("A shadow seal shatters! %d left. (Use a different tool!)" % left, 3.0)
		else:
			Game.hud.toast("The heart sinks low and glows! STRIKE IT!", 3.0)

	func _hurt() -> void:
		if hit_cd > 0.0:
			return
		hit_cd = 0.35
		hits += 1
		Sfx.play("hit")
		Fx.hitstop(0.08)
		PropsScript.fx_burst(global_position + model.position + Vector3(0, 2, 0), Color("ff4ad8"), 10)

	func try_swallow(b) -> bool:
		if phase != 2 or not mouth_open or busy:
			return false
		if b.global_position.distance_to(mouth.global_position) > 4.0:
			return false
		hits += 1
		Fx.explosion(mouth.global_position, 3.5)
		Sfx.play("explosion")
		Game.hud.toast("GULP... BOOM! (%d/2)" % hits, 2.5)
		if hits >= 2:
			_next(3)
		return true

	func _next(n: int) -> void:
		busy = true
		Fx.explosion(global_position + model.position + Vector3(0, 3, 0), 5.0)
		set_phase(0)
		phase = -1
		await cit.on_phase(n)
		busy = false
		set_phase(n)

	func _beaten() -> void:
		preload("res://scripts/combat_fx.gd").finisher(global_position + Vector3(0, 2, 0), Color("fff4d0"))   # combat agent: finishing blow
		busy = true
		set_phase(4)
		visible = false
		cit.on_boss_beaten()

	## Tests: finish the current phase at once.
	func debug_clear_phase() -> void:
		match phase:
			1:
				_next(2)
			2:
				_next(3)
			3:
				_beaten()
