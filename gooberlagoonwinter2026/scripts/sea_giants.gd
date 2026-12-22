extends Node3D
## Gentle giants of the open sea: five big, friendly, talkable creatures that
## cruise long ambient loops between the islands. Added once by main.gd.
##
##   Hummock   humpback whale (loops Mushroom Atoll): knobbly head, long white flippers, spouts,
##             slaps a fin, does slow tail-fluke dives. Old, slow and wise.
##   Bluebell  blue whale: enormous, sleek, mottled blue-grey, tiny dorsal.
##             Shy and very sorry about how big she is.
##   Mossback  giant sea turtle with a tiny island garden on his shell. A proud,
##             slightly deaf gardener.
##   Flapjack  manta ray gliding at the surface. Convinced he is a bird.
##   Lolly     ocean sunfish lolling on her side. Asleep. Mostly.
##
## Routes: closed Catmull-Rom loops through open water (ROUTES), checked
## against the island colliders by seacreature_steps.gd. Creatures ride the
## swell (Ocean.height_at), leave a little foam, and are only animated near
## the camera (ANIM_DIST); farther away just the root moves, and past HIDE_DIST
## they are hidden.
##
## Talking: each giant has a "Talk" point that sits on its body axis at the
## spot nearest Wren. It is in the "interactable" group (swimming Wren) and
## the "boat_talk" group (player.gd checks that one while sailing Old Rudder).
## Dialog + the "Friends of the Deep" side quest (id "deep") live here too.
##
## Dev tool: `-- --seamap=<png>` renders the land mask, naval zones and the
## routes to a PNG and prints route clearances, then quits.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Fx = preload("res://scripts/fx.gd")
const Story = preload("res://scripts/story.gd")

const ANIM_DIST := 400.0
const HIDE_DIST := 470.0
const TALK_R := 14.0
const QUEST := "deep"
const REWARD_RUBIES := 60
const HAT := "spout_cap"

## id -> [name, voice, speed m/s, half body length, start fraction, route]
## Route control points are (x, z) world metres; the loop is closed. Each loop
## circles one island ~50-60 m off its shore (fitted to the land mask from
## --seamap, clear of naval_encounters ZONES; seacreature_steps checks it).
const DEFS := {
	"humpback": ["Hummock", "whale_deep", 4.2, 8.5, 0.0, [   # around Mushroom Atoll (east, clear of cell 4,2)
		Vector2(725, 394), Vector2(662, 444), Vector2(576, 416), Vector2(538, 372), Vector2(531, 308), Vector2(570, 270), Vector2(662, 226), Vector2(724, 276)]],
	"blue": ["Bluebell", "whale_blue", 5.2, 12.5, 0.35, [   # around Puddlewick Zoo (north-west)
		Vector2(-219, -246), Vector2(-263, -184), Vector2(-366, -204), Vector2(-445, -223), Vector2(-456, -307), Vector2(-499, -418), Vector2(-395, -504), Vector2(-310, -460), Vector2(-255, -441), Vector2(-160, -357)]],
	"turtle": ["Mossback", "turtle_old", 3.0, 5.5, 0.6, [   # around Gullhaven (south-west)
		Vector2(-483, 621), Vector2(-532, 721), Vector2(-706, 729), Vector2(-735, 663), Vector2(-709, 507), Vector2(-558, 515), Vector2(-510, 525), Vector2(-481, 561)]],
	"manta": ["Flapjack", "manta", 6.0, 3.5, 0.2, [   # around Tollbooth Isle (south-east of Windmere)
		Vector2(400, 405), Vector2(317, 432), Vector2(240, 353), Vector2(204, 298), Vector2(232, 237), Vector2(345, 190), Vector2(440, 274)]],
	"sunfish": ["Lolly", "sunfish", 1.8, 2.5, 0.5, [   # round Bellbuoy Rock (east of Windmere)
		Vector2(477, -17), Vector2(403, 66), Vector2(284, 35), Vector2(249, -73), Vector2(329, -156), Vector2(436, -131)]],
}
const ORDER := ["humpback", "blue", "turtle", "manta", "sunfish"]

var giants: Array = []          # Giant nodes, in ORDER
var talking: Node3D = null      # the giant in a conversation right now
var _song_t := 25.0
var frozen := false             # screenshots: hold every giant still


# ====================================================================== giant

## One creature. The root rides the route; "Body" (pitch/roll/sink) holds the
## baked mesh and the moving parts (named pivots in `parts`).
class Giant extends Node3D:
	var id := ""
	var display := ""
	var mgr: Node3D
	var pts := PackedVector2Array()     # sampled closed route
	var cum := PackedFloat32Array()     # arc length at each sample
	var total := 1.0
	var s := 0.0                        # arc position (m)
	var speed := 4.0
	var half_len := 6.0
	var speed_k := 1.0                  # eases down while talking / diving
	var body: Node3D
	var parts := {}                     # name -> Node3D pivot
	var talk_pt: Node3D
	var t := 0.0
	var act := ""                       # "", "spout", "slap", "dive", "leap", "roll"
	var act_t := 0.0
	var next_act := 10.0
	var sink := 0.0                     # extra depth (m), dives
	var ride := 0.0                     # rest height above the default waterline (Bluebell rides higher)
	var pitch := 0.0
	var roll := 0.0
	var look := 0.0                     # -1..1: turning an eye toward the listener
	var foam_t := 0.0
	var near := false
	var far_t := 0.0

	func tangent_at(a: float) -> Vector2:
		var p0 := pos_at(a - 3.0)
		var p1 := pos_at(a + 3.0)
		var d := p1 - p0
		return d.normalized() if d.length() > 0.001 else Vector2(0, 1)

	func pos_at(a: float) -> Vector2:
		var x := fposmod(a, total)
		var lo := 0
		var hi := cum.size() - 1
		while hi - lo > 1:
			var mid := (lo + hi) >> 1
			if cum[mid] <= x:
				lo = mid
			else:
				hi = mid
		var seg := cum[hi] - cum[lo]
		var f := (x - cum[lo]) / seg if seg > 0.0001 else 0.0
		return pts[lo].lerp(pts[hi], f)

	func can_talk() -> bool:
		return act != "dive" and act != "leap" and sink > -1.5

	## Advance along the route (also used by the tests with big dt steps).
	func advance(dt: float) -> void:
		s = fposmod(s + speed * speed_k * dt, total)

	func place_root(full: bool, delta: float) -> void:
		var p := pos_at(s)
		var tg := tangent_at(s)
		var y := Ocean.height_at(p.x, p.y) if full else Game.WATER_Y
		global_position = Vector3(p.x, y, p.y)
		var want := atan2(tg.x, tg.y)
		rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-1.5 * delta)) if full else want


## The Talk point: interactable for swimming Wren, and boat_talk for Old Rudder.
class TalkPoint extends Node3D:
	var giant: Node3D
	var interact_radius := 14.0

	func _ready() -> void:
		add_to_group("interactable")
		add_to_group("boat_talk")

	func get_prompt() -> String:
		return "Talk: " + str(giant.display)

	func can_interact() -> bool:
		return giant.near and giant.can_talk() and giant.mgr.talking == null and Game.can_act()

	func interact() -> void:
		if can_interact():
			giant.mgr.talk(giant)


# ====================================================================== setup

func _ready() -> void:
	name = "SeaGiants"
	for id in ORDER:
		var d: Array = DEFS[id]
		var g := Giant.new()
		g.name = "Giant_" + id
		g.id = id
		g.display = d[0]
		g.mgr = self
		g.speed = d[2]
		g.half_len = d[3]
		_route(g, d[5])
		g.s = float(d[4]) * g.total
		g.next_act = randf_range(6.0, 20.0)
		add_child(g)
		g.body = Node3D.new()
		g.body.name = "Body"
		g.add_child(g.body)
		match id:
			"humpback":
				_build_humpback(g)
			"blue":
				_build_blue(g)
			"turtle":
				_build_turtle(g)
			"manta":
				_build_manta(g)
			"sunfish":
				_build_sunfish(g)
		var tp := TalkPoint.new()
		tp.name = "Talk"
		tp.giant = g
		tp.interact_radius = TALK_R
		tp.top_level = true
		g.add_child(tp)
		g.talk_pt = tp
		g.place_root(false, 1.0)
		tp.global_position = g.global_position
		giants.append(g)
		if Sfx.has_method("register_voice"):
			Sfx.register_voice(g.display, str(d[1]))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seamap="):
			_seamap.call_deferred(a.substr(9))


func giant(id: String) -> Node3D:
	for g in giants:
		if g.id == id:
			return g
	return null


## Screenshot helper (main.gd --only=W): freeze the giants and park Old Rudder
## `dist` m off the giant's right side, the camera looking past the boat at it.
func shot_view(id: String, dist: float) -> Dictionary:
	frozen = true
	var g: Giant = giant(id)
	g.act = ""
	g.next_act = 999.0
	g.sink = 0.0
	g.pitch = 0.0
	g.place_root(false, 1.0)
	var right := g.global_transform.basis.x
	var fwd := g.global_transform.basis.z
	var pos: Vector3 = g.global_position + right * dist + fwd * g.half_len * 0.3
	pos.y = 0.0
	var to := (g.global_position - pos).normalized()
	return {"pos": pos, "heading": atan2(fwd.x, fwd.z), "yaw": atan2(-to.x, -to.z) + 0.25}


## Closed Catmull-Rom through the control points, sampled ~every 3 m.
static func spline(ctrl: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ctrl.size()
	for i in n:
		var p0: Vector2 = ctrl[(i - 1 + n) % n]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[(i + 1) % n]
		var p3: Vector2 = ctrl[(i + 2) % n]
		var steps := maxi(4, int(p1.distance_to(p2) / 3.0))
		for k in steps:
			var t := float(k) / float(steps)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(out[0])
	return out


func _route(g: Giant, ctrl: Array) -> void:
	g.pts = spline(ctrl)
	g.cum = PackedFloat32Array()
	g.cum.resize(g.pts.size())
	var acc := 0.0
	g.cum[0] = 0.0
	for i in range(1, g.pts.size()):
		acc += g.pts[i].distance_to(g.pts[i - 1])
		g.cum[i] = acc
	g.total = maxf(acc, 1.0)


# ====================================================================== tick

func _cam_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam:
		return cam.global_position
	if Game.player and is_instance_valid(Game.player):
		return Game.player.global_position
	return Vector3.ZERO


func _process(delta: float) -> void:
	var cam := _cam_pos()
	var pl: Vector3 = Game.player.global_position if Game.player and is_instance_valid(Game.player) else cam
	for g in giants:
		_tick(g, delta, cam, pl)
	# a whale song drifts over the water now and then from whichever whale is near
	_song_t -= delta
	if _song_t <= 0.0:
		_song_t = randf_range(38.0, 75.0)
		for g in giants:
			if (g.id == "humpback" or g.id == "blue") and g.global_position.distance_to(cam) < 320.0:
				Sfx.play_far("giant_song", g.global_position, -4.0 if g.id == "humpback" else -7.0, 340.0, 0.03)
				break


func _tick(g: Giant, delta: float, cam: Vector3, pl: Vector3) -> void:
	var d := g.global_position.distance_to(cam)
	var talk_now: bool = talking == g
	var want_k := 0.18 if talk_now else 1.0
	g.speed_k = move_toward(g.speed_k, want_k, delta * 0.6)
	if not frozen:
		g.advance(delta)
	if d > HIDE_DIST:
		g.visible = false
		g.near = false
		g.far_t -= delta
		if g.far_t <= 0.0:
			g.far_t = 0.5
			g.place_root(false, 1.0)
		return
	g.visible = true
	if d > ANIM_DIST:
		g.near = false
		g.place_root(false, 1.0)
		return
	g.near = true
	g.t += delta
	g.place_root(true, delta)
	_talk_point(g, pl)
	# turn an eye toward the listener while talking
	var want_look := 0.0
	if talk_now:
		var to := pl - g.global_position
		var right := g.global_transform.basis.x
		want_look = clampf(to.normalized().dot(right) * 2.0, -1.0, 1.0)
	g.look = move_toward(g.look, want_look, delta * 0.8)
	_behave(g, delta, d, talk_now)
	# ride the swell: pitch/roll from the surface normal, plus the act's own pose
	var n := Ocean.normal_at(g.global_position.x, g.global_position.z)
	var lb := g.global_transform.basis
	var sw_p := -asin(clampf(n.dot(lb.z), -1.0, 1.0)) * 0.6
	var sw_r := asin(clampf(n.dot(lb.x), -1.0, 1.0)) * 0.6
	g.body.rotation = Vector3(sw_p + g.pitch, g.look * 0.22, sw_r + g.roll - g.look * 0.18)
	g.body.position.y = g.sink + g.ride + sin(g.t * 0.5) * 0.12
	# foam at the bow
	if d < 140.0 and g.sink > -1.0 and g.id != "sunfish":
		g.foam_t -= delta
		if g.foam_t <= 0.0:
			g.foam_t = 0.32
			var fwd := g.global_transform.basis.z
			var at: Vector3 = g.global_position + fwd * g.half_len * 0.8 + g.global_transform.basis.x * randf_range(-1.5, 1.5)
			_foam(at, 0.9 + g.half_len * 0.05)


func _talk_point(g: Giant, pl: Vector3) -> void:
	var fwd := g.global_transform.basis.z
	var a: Vector3 = g.global_position - fwd * g.half_len * 0.8
	var b: Vector3 = g.global_position + fwd * g.half_len * 0.8
	var ab := b - a
	var k := clampf((pl - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	var p := a + ab * k
	g.talk_pt.global_position = Vector3(p.x, pl.y, p.z)


func _foam(at: Vector3, size: float) -> void:
	var pf = Fx.Puff.new()
	Game.main.add_child(pf)
	pf.global_position = Vector3(at.x, Ocean.height_at(at.x, at.z) + 0.05, at.z)
	pf.vel = Vector3(randf_range(-0.4, 0.4), 0.2, randf_range(-0.4, 0.4))
	pf.setup(Fx.puff_mesh(), Color(0.96, 0.98, 1.0), size, 1.6)
	pf.scale.y *= 0.35


func _spout(g: Giant, height: float, wide: float) -> void:
	var fwd := g.global_transform.basis.z
	var at: Vector3 = g.global_position + fwd * g.half_len * 0.45 + Vector3(0, 1.0, 0)
	for i in 14:
		var pf = Fx.Puff.new()
		Game.main.add_child(pf)
		pf.global_position = at + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.6), randf_range(-0.3, 0.3))
		pf.vel = Vector3(randf_range(-wide, wide), height * randf_range(0.8, 1.15), randf_range(-wide, wide))
		pf.gravity = 7.0
		pf.grow = true
		pf.setup(Fx.puff_mesh(), Color(0.97, 0.99, 1.0), randf_range(0.8, 1.4), randf_range(1.4, 2.0))
	Sfx.play_at("spout_whoosh", at, 0.06, 0.0)


# ====================================================================== behaviour

func _behave(g: Giant, delta: float, d: float, talk_now: bool) -> void:
	var fin_l: Node3D = g.parts.get("fin_l")
	var fin_r: Node3D = g.parts.get("fin_r")
	var tail: Node3D = g.parts.get("tail")
	if g.act == "":
		g.next_act -= delta
		g.pitch = lerpf(g.pitch, 0.0, 1.0 - exp(-1.0 * delta))
		g.roll = lerpf(g.roll, 0.0, 1.0 - exp(-1.0 * delta))
		g.sink = lerpf(g.sink, 0.0, 1.0 - exp(-0.8 * delta))
		if g.next_act <= 0.0 and not talk_now:
			_pick_act(g)
	else:
		g.act_t += delta
	match g.id:
		"humpback":
			if tail:
				tail.rotation.x = sin(g.t * 0.7) * 0.18
			if fin_l and g.act != "slap":
				# resting: the long flippers droop outward under the surface, a slow scull
				fin_l.rotation.z = 0.2 - sin(g.t * 0.45) * 0.1
				fin_r.rotation.z = -0.2 + sin(g.t * 0.45 + 0.6) * 0.1
			match g.act:
				"spout":
					if g.act_t > 0.6 and g.act_t - delta <= 0.6:
						_spout(g, 11.0, 1.0)
					if g.act_t > 3.0:
						_end_act(g, 14.0, 30.0)
				"slap":   # roll onto a side, lift the long white flipper, SLAP
					var k := clampf(g.act_t / 1.6, 0.0, 1.0)
					g.roll = lerpf(g.roll, -0.5, 1.0 - exp(-2.0 * delta)) if g.act_t < 3.4 else lerpf(g.roll, 0.0, 1.0 - exp(-2.0 * delta))
					if fin_l:
						fin_l.rotation.z = lerpf(0.2, -1.4, k) if g.act_t < 2.2 else lerpf(-1.4, 0.15, clampf((g.act_t - 2.2) / 0.25, 0.0, 1.0))
					if g.act_t > 2.45 and g.act_t - delta <= 2.45:
						var tip: Vector3 = g.global_position - g.global_transform.basis.x * 6.0
						Fx.splash(Vector3(tip.x, Game.WATER_Y, tip.z), true)
						Sfx.play_at("fin_slap", tip, 0.05, 0.0)
					if g.act_t > 4.6:
						_end_act(g, 18.0, 34.0)
				"dive":   # arch, sink, flukes up out of the water, gone ... and back up
					_dive(g, delta, tail, 6.0)
		"blue":
			if tail:
				tail.rotation.x = sin(g.t * 0.6) * 0.14
			if fin_l:
				fin_l.rotation.z = -0.1 - sin(g.t * 0.5) * 0.08
				fin_r.rotation.z = 0.1 + sin(g.t * 0.5) * 0.08
			match g.act:
				"spout":   # tall, straight column
					if g.act_t > 0.5 and g.act_t - delta <= 0.5:
						_spout(g, 15.0, 0.5)
					if g.act_t > 3.0:
						_end_act(g, 16.0, 30.0)
				"dive":
					_dive(g, delta, tail, 5.0)
		"turtle":
			var paddle := sin(g.t * 1.3)
			if fin_l:
				fin_l.rotation.y = 0.35 + paddle * 0.45
				fin_r.rotation.y = -0.35 - paddle * 0.45
			var head: Node3D = g.parts.get("head")
			if head:
				head.rotation.x = sin(g.t * 0.8) * 0.08 - (0.15 if talk_now else 0.0)
				head.rotation.y = sin(g.t * 0.3) * 0.25
			if g.act == "spout":   # a happy bubble burp
				if g.act_t > 0.2 and g.act_t - delta <= 0.2:
					var hp: Vector3 = g.global_position + g.global_transform.basis.z * 6.2
					Fx.splash(Vector3(hp.x, Game.WATER_Y, hp.z), false)
					Sfx.play_at("splash_small", hp, 0.1, -2.0)
				if g.act_t > 2.0:
					_end_act(g, 16.0, 30.0)
		"manta":
			var flap := sin(g.t * 1.6)
			if fin_l:
				fin_l.rotation.z = flap * 0.38
				fin_r.rotation.z = -flap * 0.38
			if tail:
				tail.rotation.y = sin(g.t * 1.2) * 0.25
			g.body.position.y += flap * 0.12
			if g.act == "leap":   # a joyful leap and a belly-flop
				var dur := 2.0
				var k := g.act_t / dur
				if k < 1.0:
					g.sink = 4.0 * 4.5 * k * (1.0 - k) * 0.5
					g.pitch = lerpf(-0.45, 0.4, k)
					if fin_l:
						fin_l.rotation.z = sin(g.t * 9.0) * 0.6
						fin_r.rotation.z = -sin(g.t * 9.0) * 0.6
				else:
					if g.act_t - delta < dur:
						Fx.splash(Vector3(g.global_position.x, Game.WATER_Y, g.global_position.z), true)
						Sfx.play_at("fin_slap", g.global_position, 0.05, 2.0)
					g.sink = 0.0
					_end_act(g, 22.0, 45.0)
		"sunfish":
			var fl: Node3D = g.parts.get("fin_top")
			if fl:
				fl.rotation.x = sin(g.t * 0.9) * 0.45
			var fb: Node3D = g.parts.get("fin_bot")
			if fb:
				fb.rotation.x = -sin(g.t * 0.9) * 0.3
			# she lolls on her side; when talked to, she sits up (mostly)
			var lie := 1.15 if not talk_now else 0.35
			if g.act == "roll":   # a slow, sleepy roll the other way and back
				lie = 1.15 - 0.8 * sin(clampf(g.act_t / 5.0, 0.0, 1.0) * PI)
				if g.act_t > 5.0:
					_end_act(g, 20.0, 40.0)
			g.roll = lerpf(g.roll, lie, 1.0 - exp(-0.8 * delta))


func _pick_act(g: Giant) -> void:
	var choices: Array = []
	match g.id:
		"humpback":
			choices = ["spout", "spout", "slap", "dive"]
		"blue":
			choices = ["spout", "spout", "dive"]
		"turtle":
			choices = ["spout"]
		"manta":
			choices = ["leap"]
		"sunfish":
			choices = ["roll"]
	g.act = str(choices.pick_random())
	g.act_t = 0.0


func _end_act(g: Giant, lo: float, hi: float) -> void:
	g.act = ""
	g.act_t = 0.0
	g.next_act = randf_range(lo, hi)


## Fluke dive: tip the head down and sink while the tail lifts clear out of the
## water, hold under for a while, then rise with a spout.
func _dive(g: Giant, delta: float, tail: Node3D, depth: float) -> void:
	var a := g.act_t
	if a < 4.0:          # arch and go
		var k := a / 4.0
		g.pitch = lerpf(0.0, 0.42, k)
		g.sink = lerpf(0.0, -depth, k * k)
		if tail:
			tail.rotation.x = lerpf(0.0, 1.05, smoothstep(0.3, 0.7, k))
		if a > 3.1 and a - delta <= 3.1:
			var tp: Vector3 = g.global_position - g.global_transform.basis.z * g.half_len
			Fx.splash(Vector3(tp.x, Game.WATER_Y, tp.z), false)
			Sfx.play_at("splash", tp, 0.1, -6.0)
	elif a < 12.0:       # under
		g.pitch = lerpf(g.pitch, 0.0, 1.0 - exp(-1.0 * delta))
		g.sink = lerpf(g.sink, -depth * 1.6, 1.0 - exp(-1.0 * delta))
		if tail:
			tail.rotation.x = lerpf(tail.rotation.x, 0.0, 1.0 - exp(-1.5 * delta))
	elif a < 16.0:       # rise
		var k2 := (a - 12.0) / 4.0
		g.sink = lerpf(-depth * 1.6, 0.0, smoothstep(0.0, 1.0, k2))
		g.pitch = -0.12 * sin(k2 * PI)
	else:
		g.sink = 0.0
		g.act = "spout"
		g.act_t = 0.0


# ====================================================================== talking

func met(id: String) -> bool:
	return Game.flag("deep_met_" + id)


func met_count() -> int:
	var n := 0
	for id in ORDER:
		if met(id):
			n += 1
	return n


func talk(g: Giant) -> void:
	if talking != null:
		return
	talking = g
	Sfx.npc_greet(g.display)
	if g.id == "humpback" or g.id == "blue":
		Sfx.play_at("whale", g.global_position, 0.04, -4.0)
	var first := not met(g.id)
	var lines: Array = _lines(g.id, first)
	if first:
		var cr: Array = CRANK.get(g.id, [])
		if not cr.is_empty():
			lines.append(cr)
	await Game.say(lines)
	if first:
		Game.set_flag("deep_met_" + g.id)
		if not Game.flag("sq_" + QUEST):
			Story.start_quest("deep")
		elif not Game.flag("sq_%s_done" % QUEST) and met_count() < ORDER.size() and Game.hud:
			Game.hud.toast("Friends of the Deep: %d/%d giants met." % [met_count(), ORDER.size()], 3.5)
		if met_count() == ORDER.size() and g.id != "humpback" and not Game.flag("sq_%s_done" % QUEST) and Game.hud:
			Game.hud.toast("Friends of the Deep: all %d met! Sail back to Hummock." % ORDER.size(), 4.0)
	if g.id == "humpback" and met_count() == ORDER.size() and not Game.flag("sq_%s_done" % QUEST):
		await _reward(g)
	talking = null


func _reward(g: Giant) -> void:
	await Game.say([
		["Hummock", "Mmmm. The whole sea is talking about you, little sailor. Bluebell. Mossback. Flapjack. Even Lolly, and she was ASLEEP."],
		["Hummock", "Friends of the deep are rare. Here. I have been keeping this on my nose for forty years. It has been waiting for the right head."],
	])
	Sfx.play_at("giant_song", g.global_position, 0.0, -2.0)
	Game.add_glass(60)
	Story.finish_quest("deep")
	await Story.give_cosmetic(HAT)
	await Game.say([["★ " + Game.cur(REWARD_RUBIES) + "!", "Hummock also coughs up %s he found in a shipwreck. 'Pearls are for oysters,' he says. 'These are just shiny.'" % Game.cur(REWARD_RUBIES)]])


## Old Rudder's first reaction to each giant.
const CRANK := {
	"humpback": ["Old Rudder", "That... is the biggest thing I have ever been politely spoken to by. My planks are SHIVERING, Wren. Respectfully."],
	"blue": ["Old Rudder", "She's the size of WINDMERE. And she apologised to ME. Nobody ever apologises to me. I like her."],
	"turtle": ["Old Rudder", "A turtle with a GARDEN on his back. And I can't even keep a barnacle alive. Show-off."],
	"manta": ["Old Rudder", "He is not a bird. I've met birds. Squall is a bird. Don't tell him, it'd break his heart."],
	"sunfish": ["Old Rudder", "Was she... talking in her sleep? To US? ...I've done that. Don't tell anyone."],
}


func _night() -> bool:
	var tod: float = Game.main.time_of_day if Game.main and "time_of_day" in Game.main else 12.0
	return tod > 19.5 or tod < 5.5


## Progress stage: 0 = before the Keeps, 1 = some Sigils, 2 = all three / Citadel, 3 = Rook home.
func _stage() -> int:
	if Game.flag("ending_done") or Game.flag("rook_rescued"):
		return 3
	var n := Story.sigils()
	if n >= 3:
		return 2
	return 1 if n > 0 else 0


func _lines(id: String, first: bool) -> Array:
	var nm: String = DEFS[id][0]
	var out: Array = []
	if first:
		for l in FIRST[id]:
			out.append([nm, l])
		return out
	var pool: Array = []
	pool.append_array(CHAT[id])
	if _night():
		pool.append_array(NIGHT[id])
	var st := _stage()
	var prog: Array = PROG[id]
	pool.append(prog[st])
	pool.append(prog[st])   # progress lines come up a bit more often
	if id == "humpback" and not Game.flag("sq_%s_done" % QUEST):
		var left: Array = []
		for k in ORDER:
			if not met(k):
				left.append(DEFS[k][0])
		if not left.is_empty():
			return [[nm, "Mmm. You still have friends to meet. %s. They wander the long loops between the islands. Listen for them." % ", ".join(left)]]
	var pick = pool.pick_random()
	if pick is Array:
		for l in pick:
			out.append([nm, l])
	else:
		out.append([nm, str(pick)])
	return out


const FIRST := {
	"humpback": [
		"Mmmmmm. Hello, little boat. Hello, little sailor.",
		"I am Hummock. I have been swimming in circles round these islands for... oh... a hundred and twelve years. They are very good circles.",
		"There are five of us big ones out here. Gentle, all of us. Lonely, some of us. Say hello to the others for me? Then come back and hum with me.",
	],
	"blue": [
		"Oh! Oh no. Sorry! Sorry. Was I in your way? I'm always in everyone's way. I'm Bluebell.",
		"I'm the biggest animal that has ever lived, which is VERY embarrassing at parties.",
		"You're so small and perfect. Like a little crumb with a sail. Please don't tell Hummock I said crumb.",
	],
	"turtle": [
		"EH? What's that? Speak up, I've got a pumpkin in my ear!",
		"Mossback's the name. Gardening's the game. Two hundred years, and this is my best crop of radishes yet!",
		"Don't step on the petunias. Don't step on anything, actually. You're in a boat. Carry on.",
	],
	"manta": [
		"SKRAWK! Caw caw! Hello, fellow bird!",
		"Flapjack. Flapjack the seabird. You've probably heard of me. I'm the one who flies UNDER the water. Very rare. Very advanced.",
		"Your boat has a wing too, I see! The tall one with the cloth. We are both birds, you and I.",
	],
	"sunfish": [
		"Zzzz... mm? Oh. Is it Tuesday? It feels like a Tuesday.",
		"I'm Lolly. I lie on my side and float and think about the sun. It's a very important job. Nobody else wants it.",
		"...Zzzz.",
	],
}

const CHAT := {
	"humpback": [
		"The sea is wide, little sailor. But the water always comes back round. Mmm. So do friends.",
		["My song goes all the way to the edge of the world and back.", "Sometimes it comes back with a reply. Usually it's Bluebell saying sorry."],
		"Barnacles are just friends who never leave. I have four hundred. They pay no rent.",
		"Slow is a speed, too. Mmm. It is MY speed.",
	],
	"blue": [
		"I eat four tonnes of tiny shrimp a day. I always say thank you to every one. It takes ages.",
		"Sorry about the wave just now. That was me. I breathed.",
		["Mossback says I should stand up straight.", "I don't know what 'stand' means but I'm trying."],
		"My heart is the size of a little cart! Hummock says that just means there's more room in it. Isn't that nice?",
	],
	"turtle": [
		"WHAT? No, I said the CARROTS are coming up lovely! Want a carrot? You can't reach. Never mind!",
		"Seagulls keep nicking my strawberries. I've put up a scarecrow. It's a crab in a hat. Works a treat.",
		"Slow and steady grows the turnip, that's what my granny said. She was a rock. Lovely rock.",
		["The secret to a good garden is SALT WATER.", "...No, that's terrible advice. I'm just used to it."],
	],
	"manta": [
		"Watch this! I'm going to fly! ...Under. I'm going to fly under. It counts.",
		"Squawk! That's bird for 'nice day.' I learned it from a gull. He wouldn't stop screaming.",
		["Some say I'm a fish.", "Some say a lot of things. I say SKRAWK."],
		"Bird tip: always flap with your whole heart. And both your wings. Mostly the wings.",
	],
	"sunfish": [
		"I dreamed I was a pancake. It was the happiest I've ever been.",
		"Mmm... five more minutes... or five more years...",
		["Do you ever wonder why the sea is wet?", "...Me neither. Zzz."],
		"I'm not lazy. I'm saving energy for something big. I don't know what yet.",
	],
}

const NIGHT := {
	"humpback": ["The stars are just the sea's freckles, seen from underneath. Mmmm. Sing with me? ...Mmmmmmmmmm."],
	"blue": ["At night I hum very quietly so I don't wake the islands. Sorry if I woke you. Did I wake you? Sorry."],
	"turtle": ["Moonflowers! They only open at night. Look at 'em! ...Well, you can't, you're too low. Trust me. Gorgeous."],
	"manta": ["Night flying! The hardest kind. I can't see a thing. Exactly like a real bird. An owl! I'm an owl now."],
	"sunfish": ["Oh good, night time. Now I can sleep properly instead of sleeping by accident."],
}

## By story stage: before the Keeps, some Sigils, all three Sigils, Rook home.
const PROG := {
	"humpback": [
		"Your brother... the dark took him? Mmm. The Keeps hold the Wind Sigils, little sailor. Three corners of the sea. Brave the first, and the wind will follow you.",
		"I felt a Sigil wake, far off. The wind is singing in a new key. Keep going. Mmm.",
		"All three Sigils sing together now. Southeast, where the water goes dark... that is where your brother waits.",
		"Your brother is home. I heard it in the water. Mmmm. The whole sea hummed with you that day.",
	],
	"blue": [
		"There's a horrible gloomy thing over the Keeps. I'd go look but I'm worried I'd sit on it. By accident. Sorry.",
		"You got a Sigil! I clapped my flippers so hard I made a tidal wave. Sorry, Windmere.",
		"Three Sigils! Oh, I'm so proud I could cry. I AM crying. It's fine, nobody can tell, I'm in the sea.",
		"You brought Rook home! I baked you a cake. It was mostly shrimp. And sea. I ate it. Sorry.",
	],
	"turtle": [
		"EH? Your brother? Taken by WHAT? Gloam? Gloom? Groom? Well, whoever it was, they had no manners!",
		"A Sigil, you say? Good, good. That's the wind back for my windmill. I haven't GOT a windmill. Yet.",
		"All three! Now go and wallop that gloomy thing, and mind my petunias on the way!",
		"Your brother's back? Bring him round! I'll give him a radish. A BIG one.",
	],
	"manta": [
		"Your brother was taken by a dark bird thing? Not a real bird. Real birds are nice. Like me.",
		"The wind's picking up! A Sigil, is it? Great for flying. Under. Great for flying under.",
		"Three Sigils! That's like three birds! In a row! Go get your brother, fellow bird!",
		"Your brother's home! Two birds in one nest! SKRAWK!",
	],
	"sunfish": [
		"Something gloomy went by in my dream. It took a boy... Oh. That wasn't a dream? ...Sorry. Go get him.",
		"I dreamed a Sigil woke up. Then I woke up. Was it real? It felt real.",
		"Three Sigils... my dreams are so loud now... zzz... go on, dear, you're nearly there.",
		"Your brother's home? That's lovely. I'll dream about it. Right... now... zzz.",
	],
}


# ====================================================================== sea chart

## Sea Chart icons (ship_upgrades.draw_chart): a little coloured creature
## blob with a spout or a tail; met ones get a tiny heart.
static func draw_chart(ci: CanvasItem, o: Vector2, cell: float) -> void:
	if Game.main == null:
		return
	var mgr = Game.main.get_node_or_null("SeaGiants")
	if mgr == null:
		return
	var cols := {"humpback": Color("3b4a63"), "blue": Color("6f8fb0"), "turtle": Color("6b8a3c"), "manta": Color("2d3550"), "sunfish": Color("b8c2c9")}
	var ink := Color("1d2540")
	for g in mgr.giants:
		var w: Vector3 = (g as Node3D).global_position
		if ci.has_method("on_sheet") and not ci.call("on_sheet", w):
			continue   # the other sheet of the chart (MapView)
		var mp := o + Vector2((w.x + Game.CELL * 2.5) / Game.CELL, (w.z + Game.CELL * 2.5) / Game.CELL) * cell
		var c: Color = cols.get(g.id, Color.WHITE)
		var fwd := Vector2(sin(g.rotation.y), cos(g.rotation.y))
		var tail := mp - fwd * 7.0
		var side := Vector2(fwd.y, -fwd.x)
		ci.draw_colored_polygon(PackedVector2Array([tail + side * 4.0, tail - side * 4.0, mp - fwd * 3.0]), ink)
		ci.draw_circle(mp, 6.0, ink)
		ci.draw_circle(mp, 4.6, c)
		ci.draw_circle(mp + fwd * 2.0 + side * 1.6, 1.1, Color.WHITE)
		if g.id == "humpback" or g.id == "blue":
			ci.draw_line(mp + Vector2(0, -5), mp + Vector2(0, -10), Color("bfe6ff"), 1.5)
			ci.draw_circle(mp + Vector2(-2, -11), 1.4, Color("bfe6ff"))
			ci.draw_circle(mp + Vector2(2, -11), 1.4, Color("bfe6ff"))
		if mgr.met(g.id):
			ci.draw_circle(mp + Vector2(5, -5), 2.0, Color("ff6b8a"))


# ====================================================================== models
# Each creature faces +Z, waterline at y = 0. One baked mesh for the body and
# one per moving part (pivots), plus the face (flat stickers) and eyes.

func _commit(parent: Node3D, b: Dictionary, nm: String) -> MeshInstance3D:
	var mi := CM.commit(parent, b, "body", nm)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _pivot(g: Giant, key: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = key
	p.position = pos
	g.body.add_child(p)
	g.parts[key] = p
	return p


func _eyes(g: Giant, c: Vector3, hs: Vector3, u: float, v: float, w: float, iris: Color, sleepy: bool = false) -> void:
	for sx in [-1.0, 1.0]:
		var sp := CM.surf(c, 1.0, hs, u * sx, v)
		var e := CM.boss_eye(g.body, sp[0], sp[1], w, w * 1.15, iris, sx, Vector2(0.4 * sx, 0.1), Color(0, 0, 0, 0))
		if sleepy:
			var lb := GM.begin()
			CM.dot(lb, Vector3.ZERO, (sp[1] as Vector3).normalized(), w * 1.25, w * 0.62, Color("8f9aa6"), 0.04, 0, w * 0.55)
			CM.dot(lb, Vector3.ZERO, (sp[1] as Vector3).normalized(), w * 1.2, w * 0.1, CM.INK, 0.045, 0, w * 0.0)
			CM.commit(e, lb, "flat", "", 80.0)


func _smile(fb: Dictionary, c: Vector3, hs: Vector3, pts: Array, thick: float) -> void:
	CM.stroke(fb, c, 1.0, hs, pts, thick, CM.INK, 0.01)
	var mir: Array = []
	for p in pts:
		mir.append(Vector2(-(p as Vector2).x, (p as Vector2).y))
	CM.stroke(fb, c, 1.0, hs, mir, thick, CM.INK, 0.01)


func _build_humpback(g: Giant) -> void:
	var dark := Color("3b4a63")
	var knob := Color("2f3b52")
	var pale := Color("dfe5ee")
	var b := GM.begin()
	var c := Vector3(0, -0.85, 0)
	var hs := Vector3(2.7, 2.1, 7.8)
	CM.ball(b, 1.0, dark, c, hs, Vector3.ZERO, 20)
	CM.ball(b, 1.0, pale, Vector3(0, -2.0, 1.5), Vector3(2.3, 1.3, 5.6))           # pleated belly
	CM.ball(b, 1.0, dark, Vector3(0, -0.05, 4.2), Vector3(2.3, 1.5, 4.0))           # broad head
	CM.ball(b, 1.0, dark, Vector3(0, 0.9, -3.3), Vector3(0.75, 0.55, 1.6))           # the hump
	CM.cyl(b, 0.05, 0.55, 0.9, dark, Vector3(0, 1.45, -3.7), Vector3(-35, 0, 0))     # little dorsal
	# knobbly head: rows of tubercles
	for row in 5:
		for sx in [-1.0, 0.0, 1.0]:
			if sx == 0.0 and row % 2 == 1:
				continue
			var z := 4.6 + row * 0.85
			var y := 0.9 - row * 0.12 - absf(sx) * 0.18
			CM.ball(b, 0.26, knob, Vector3(sx * (0.7 - row * 0.06), y, z), Vector3(1, 0.8, 1), Vector3.ZERO, 8)
	# barnacles on the chin and nose
	for k in 6:
		var a := k * 1.1
		CM.ball(b, 0.16 + (k % 2) * 0.06, Color("e8e2d4"), Vector3(sin(a) * 1.3, -0.3 - (k % 3) * 0.2, 7.0 + cos(a) * 0.3), Vector3.ONE, Vector3.ZERO, 8)
	_commit(g.body, b, "Mesh")
	# face: a long gentle smile up toward the eyes
	var fb := GM.begin()
	var hc := Vector3(0, -0.05, 4.2)
	var hh := Vector3(2.3, 1.5, 4.0)
	_smile(fb, hc, hh, [Vector2(0.05, 0.02), Vector2(0.35, 0.04), Vector2(0.6, 0.14), Vector2(0.74, 0.3)], 0.1)
	for sx in [-1.0, 1.0]:
		var bl := CM.surf(hc, 1.0, hh, 0.66 * sx, 0.3)
		CM.dot(fb, bl[0], bl[1], 0.42, 0.24, Color("e9a0b4"), 0.006)
	CM.commit(g.body, fb, "flat", "Face", 80.0)
	_eyes(g, hc, hh, 0.62, 0.55, 0.38, Color("3a2a1f"))
	# long white flippers (pivots at the shoulders; +X outward for the right)
	for sx in [-1.0, 1.0]:
		var key := "fin_r" if sx > 0.0 else "fin_l"
		var p := _pivot(g, key, Vector3(2.2 * sx, -0.9, 2.6))
		var fbld := GM.begin()
		CM.ball(fbld, 1.0, pale, Vector3(2.9 * sx, 0, -0.9), Vector3(3.2, 0.22, 0.62), Vector3(0, 18 * sx, 0))
		for k in 5:   # scalloped knobbly front edge
			CM.ball(fbld, 0.2, pale, Vector3((0.9 + k * 1.05) * sx, 0.02, -0.4 - k * 0.32 + 0.45), Vector3(1, 0.7, 1), Vector3.ZERO, 8)
		_commit(p, fbld, "Fin")
	# tail stock + flukes
	var tp := _pivot(g, "tail", Vector3(0, -1.0, -6.8))
	var tb := GM.begin()
	CM.ball(tb, 1.0, dark, Vector3(0, 0, -1.6), Vector3(0.95, 0.85, 2.4))
	for sx in [-1.0, 1.0]:
		CM.ball(tb, 1.0, dark, Vector3(1.75 * sx, 0, -3.6), Vector3(2.1, 0.17, 0.95), Vector3(0, -24 * sx, 0))
		CM.ball(tb, 1.0, pale, Vector3(1.75 * sx, -0.06, -3.62), Vector3(1.9, 0.12, 0.8), Vector3(0, -24 * sx, 0))
	_commit(tp, tb, "Tail")
	_talker(g, "Hummock")


func _build_blue(g: Giant) -> void:
	# slate blue a shade darker than the sea so her long back reads above it
	g.ride = 0.8
	var blue := Color("57728f")
	var mot := Color("a9c0d8")
	var pale := Color("c9d6e3")
	var b := GM.begin()
	var c := Vector3(0, -0.7, 0)
	var hs := Vector3(2.4, 1.6, 12.5)
	CM.ball(b, 1.0, blue, c, hs, Vector3.ZERO, 24)
	CM.ball(b, 1.0, pale, Vector3(0, -1.75, 2.5), Vector3(2.1, 0.9, 9.0))
	CM.ball(b, 1.0, blue, Vector3(0, -0.05, 8.5), Vector3(2.35, 1.05, 4.4))          # broad flat U-shaped head
	CM.ball(b, 1.0, blue, Vector3(0, 0.55, 6.2), Vector3(0.6, 0.35, 1.0))           # splash guard
	CM.cyl(b, 0.04, 0.32, 0.55, blue, Vector3(0, 0.55, -8.3), Vector3(-40, 0, 0))   # tiny dorsal
	_commit(g.body, b, "Mesh")
	var fb := GM.begin()
	# mottling on the back
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411
	for k in 34:
		var u := rng.randf_range(-0.55, 0.55)
		var v := rng.randf_range(0.35, 0.85)
		var back := rng.randf() < 0.5
		var sp := CM.surf(c, 1.0, hs, u, v)
		var p: Vector3 = sp[0]
		var n: Vector3 = sp[1]
		if back:
			p.z = -p.z
			n.z = -n.z
		CM.dot(fb, p, n, rng.randf_range(0.18, 0.4), rng.randf_range(0.14, 0.3), mot, 0.004)
	var hc := Vector3(0, -0.05, 8.5)
	var hh := Vector3(2.35, 1.05, 4.4)
	_smile(fb, hc, hh, [Vector2(0.08, 0.05), Vector2(0.45, 0.08), Vector2(0.72, 0.25)], 0.08)
	for sx in [-1.0, 1.0]:
		var bl := CM.surf(hc, 1.0, hh, 0.66 * sx, 0.3)
		CM.dot(fb, bl[0], bl[1], 0.36, 0.2, Color("f0a6c0"), 0.006)
	CM.commit(g.body, fb, "flat", "Face", 80.0)
	_eyes(g, hc, hh, 0.6, 0.55, 0.3, Color("2a3a5a"))
	for sx in [-1.0, 1.0]:
		var key := "fin_r" if sx > 0.0 else "fin_l"
		var p2 := _pivot(g, key, Vector3(2.0 * sx, -1.3, 4.5))
		var fbld := GM.begin()
		CM.ball(fbld, 1.0, blue, Vector3(1.3 * sx, 0, -0.5), Vector3(1.5, 0.16, 0.45), Vector3(0, 25 * sx, 0))
		_commit(p2, fbld, "Fin")
	var tp := _pivot(g, "tail", Vector3(0, -0.9, -11.5))
	var tb := GM.begin()
	CM.ball(tb, 1.0, blue, Vector3(0, 0, -1.4), Vector3(0.75, 0.6, 2.4))
	for sx in [-1.0, 1.0]:
		CM.ball(tb, 1.0, blue, Vector3(1.9 * sx, 0, -3.4), Vector3(2.2, 0.15, 0.8), Vector3(0, -20 * sx, 0))
	_commit(tp, tb, "Tail")
	_talker(g, "Bluebell")


func _build_turtle(g: Giant) -> void:
	var shell := Color("7a6a3a")
	var plate := Color("9a8548")
	var skin := Color("8fae5a")
	var grass := Color("5fb348")
	var b := GM.begin()
	CM.ball(b, 1.0, shell, Vector3(0, -0.2, 0), Vector3(4.6, 1.8, 5.2), Vector3.ZERO, 20)
	CM.ball(b, 1.0, Color("e4d39a"), Vector3(0, -1.3, 0.2), Vector3(4.2, 0.6, 4.8))   # plastron rim
	# a ring of shell plates around the garden
	for k in 10:
		var a := k * TAU / 10.0
		CM.ball(b, 1.0, plate, Vector3(sin(a) * 3.6, 0.55, cos(a) * 4.1), Vector3(1.0, 0.35, 1.0), Vector3(0, rad_to_deg(a), 0), 10)
	# the garden: a grassy mound, a palm, flowers, a veg patch, a scarecrow crab
	CM.ball(b, 1.0, grass, Vector3(0, 1.25, 0), Vector3(3.2, 0.55, 3.7))
	CM.cyl(b, 0.14, 0.22, 3.0, Color("8a5a2b"), Vector3(-1.0, 2.9, -1.0), Vector3(0, 0, 12))
	for k in 5:
		var a2 := k * TAU / 5.0
		CM.ball(b, 1.0, Color("3f9a3a"), Vector3(-1.3 + cos(a2) * 0.9, 4.35, -1.0 + sin(a2) * 0.9), Vector3(1.0, 0.18, 0.4), Vector3(0, -rad_to_deg(a2), -12))
	for k in 3:
		CM.ball(b, 0.2, Color("8a5a2b"), Vector3(-1.2 + k * 0.15, 4.15, -0.9), Vector3.ONE, Vector3.ZERO, 8)
	var flow := [Color("ff7aa8"), Color("ffd23f"), Color("ffffff"), Color("b48cff"), Color("ff8a3d")]
	for k in 9:
		var a3 := k * 2.3 + 0.4
		var r3 := 1.5 + (k % 3) * 0.55
		CM.ball(b, 0.26, flow[k % flow.size()], Vector3(cos(a3) * r3, 1.75, sin(a3) * r3 + 0.6), Vector3.ONE, Vector3.ZERO, 8)
	for k in 4:   # veg row: carrot tops + a pumpkin
		CM.ball(b, 0.22, Color("4fb848"), Vector3(1.2 + k * 0.35, 1.85, -1.6), Vector3(0.6, 1.4, 0.6), Vector3.ZERO, 8)
	CM.ball(b, 0.45, Color("f08a24"), Vector3(1.8, 1.85, 0.2), Vector3(1.1, 0.8, 1.1), Vector3.ZERO, 10)
	CM.cyl(b, 0.05, 0.05, 1.4, Color("8a5a2b"), Vector3(0.6, 2.3, 1.9))             # scarecrow post
	CM.ball(b, 0.4, Color("e0453a"), Vector3(0.6, 3.05, 1.9), Vector3(1.3, 0.8, 1.0), Vector3.ZERO, 10)   # crab "head"
	CM.cyl(b, 0.42, 0.42, 0.08, Color("2b2b3a"), Vector3(0.6, 3.4, 1.9))           # its hat
	CM.cyl(b, 0.25, 0.25, 0.35, Color("2b2b3a"), Vector3(0.6, 3.6, 1.9))
	_commit(g.body, b, "Mesh")
	# head (pivot) with the face
	var hp := _pivot(g, "head", Vector3(0, 0.35, 5.0))
	var hb := GM.begin()
	CM.ball(hb, 1.0, skin, Vector3(0, 0.2, 0.9), Vector3(1.35, 1.15, 1.6))
	CM.ball(hb, 1.0, skin, Vector3(0, -0.2, -0.2), Vector3(1.0, 0.8, 1.2))
	_commit(hp, hb, "Head")
	var fb := GM.begin()
	var hc := Vector3(0, 0.2, 0.9)
	var hh := Vector3(1.35, 1.15, 1.6)
	_smile(fb, hc, hh, [Vector2(0.0, -0.3), Vector2(0.3, -0.24), Vector2(0.48, -0.08)], 0.07)
	for sx in [-1.0, 1.0]:
		CM.stroke(fb, hc, 1.0, hh, [Vector2(0.25 * sx, 0.72), Vector2(0.55 * sx, 0.62)], 0.07, Color("e8e8e8"), 0.012)   # bushy white brows
		var bl := CM.surf(hc, 1.0, hh, 0.5 * sx, -0.05)
		CM.dot(fb, bl[0], bl[1], 0.22, 0.13, Color("e9a0b4"), 0.006)
	CM.commit(hp, fb, "flat", "Face", 80.0)
	for sx in [-1.0, 1.0]:
		var sp := CM.surf(hc, 1.0, hh, 0.36 * sx, 0.3)
		CM.boss_eye(hp, sp[0], sp[1], 0.26, 0.3, Color("3a2a1f"), sx, Vector2(0.2 * sx, 0), Color("6f8a45"))
	# front flippers
	for sx in [-1.0, 1.0]:
		var key := "fin_r" if sx > 0.0 else "fin_l"
		var p := _pivot(g, key, Vector3(3.6 * sx, -0.7, 2.6))
		var fbld := GM.begin()
		CM.ball(fbld, 1.0, skin, Vector3(1.8 * sx, 0, -0.4), Vector3(2.2, 0.2, 0.75), Vector3(0, 25 * sx, 0))
		_commit(p, fbld, "Fin")
	var rb := GM.begin()
	for sx in [-1.0, 1.0]:
		CM.ball(rb, 1.0, skin, Vector3(3.2 * sx, -0.8, -4.0), Vector3(1.2, 0.2, 0.6), Vector3(0, -30 * sx, 0))
	_commit(g.body, rb, "RearFins")
	var life = hp.get_node_or_null("Life")
	if life:
		CM.talker(hp, ["Mossback"], hp)


func _build_manta(g: Giant) -> void:
	var top := Color("2d3550")
	var belly := Color("eef0f4")
	var b := GM.begin()
	CM.ball(b, 1.0, top, Vector3(0, 0.0, 0.3), Vector3(2.4, 0.55, 3.0), Vector3.ZERO, 18)
	CM.ball(b, 1.0, belly, Vector3(0, -0.18, 0.3), Vector3(2.3, 0.42, 2.9))
	for sx in [-1.0, 1.0]:   # curly cephalic lobes
		CM.ball(b, 1.0, top, Vector3(0.95 * sx, -0.05, 3.2), Vector3(0.28, 0.32, 0.9), Vector3(20, 0, 0), 10)
		CM.ball(b, 0.45, belly, Vector3(1.0 * sx, 0.3, 1.6), Vector3(1.4, 0.3, 1.0), Vector3.ZERO, 8)   # shoulder patch
	_commit(g.body, b, "Mesh")
	var fb := GM.begin()
	var hc := Vector3(0, 0.0, 0.3)
	var hh := Vector3(2.4, 0.55, 3.0)
	_smile(fb, hc, hh, [Vector2(0.0, -0.55), Vector2(0.28, -0.5)], 0.08)
	CM.commit(g.body, fb, "flat", "Face", 80.0)
	_eyes(g, hc, hh, 0.42, 0.55, 0.3, Color("2a2a3a"))
	for sx in [-1.0, 1.0]:
		var key := "fin_r" if sx > 0.0 else "fin_l"
		var p := _pivot(g, key, Vector3(2.0 * sx, 0.0, 0.2))
		var wb := GM.begin()
		CM.ball(wb, 1.0, top, Vector3(2.4 * sx, 0, -0.5), Vector3(2.8, 0.22, 1.9), Vector3(0, 28 * sx, 0))
		CM.ball(wb, 1.0, belly, Vector3(2.3 * sx, -0.08, -0.5), Vector3(2.6, 0.16, 1.75), Vector3(0, 28 * sx, 0))
		_commit(p, wb, "Wing")
	var tp := _pivot(g, "tail", Vector3(0, 0.0, -2.6))
	var tb := GM.begin()
	CM.cyl(tb, 0.03, 0.14, 4.0, top, Vector3(0, 0, -2.0), Vector3(-90, 0, 0), 8)
	_commit(tp, tb, "Tail")
	_talker(g, "Flapjack")


func _build_sunfish(g: Giant) -> void:
	var silver := Color("b8c2c9")
	var dark := Color("8f9aa6")
	var b := GM.begin()
	var c := Vector3(0, 0, 0)
	var hs := Vector3(0.75, 2.2, 2.4)
	CM.ball(b, 1.0, silver, c, hs, Vector3.ZERO, 20)
	for k in 7:   # the frilly clavus at the back
		var a := -0.9 + k * 0.3
		CM.ball(b, 0.5, dark, Vector3(0, sin(a) * 1.8, -2.25 - cos(a) * 0.2), Vector3(0.5, 0.9, 0.7), Vector3.ZERO, 8)
	_commit(g.body, b, "Mesh")
	var fb := GM.begin()
	var mo := CM.surf(c, 1.0, hs, 0.0, -0.05)
	CM.dot(fb, mo[0], mo[1], 0.16, 0.2, CM.INK, 0.006)          # little "o" mouth
	CM.dot(fb, mo[0], mo[1], 0.09, 0.12, Color("e86a7a"), 0.01)
	for sx in [-1.0, 1.0]:
		var bl := CM.surf(c, 1.0, hs, 0.55 * sx, -0.1)
		CM.dot(fb, bl[0], bl[1], 0.12, 0.2, Color("f0a6c0"), 0.006)
	CM.commit(g.body, fb, "flat", "Face", 80.0)
	_eyes(g, c, hs, 0.72, 0.2, 0.3, Color("2a3a5a"), true)
	var ft := _pivot(g, "fin_top", Vector3(0, 1.8, -1.2))
	var tb := GM.begin()
	CM.ball(tb, 1.0, dark, Vector3(0, 1.3, -0.3), Vector3(0.18, 1.6, 0.55), Vector3(-15, 0, 0))
	_commit(ft, tb, "Fin")
	var fbot := _pivot(g, "fin_bot", Vector3(0, -1.8, -1.2))
	var bb := GM.begin()
	CM.ball(bb, 1.0, dark, Vector3(0, -1.3, -0.3), Vector3(0.18, 1.6, 0.55), Vector3(15, 0, 0))
	_commit(fbot, bb, "Fin")
	g.body.position.y = 0.0
	_talker(g, "Lolly")


func _talker(g: Giant, nm: String) -> void:
	var life = g.body.get_node_or_null("Life")
	if life:
		CM.talker(g.body, [nm], null, null, false)


# ====================================================================== dev map

## --seamap=<png>: land mask (raycasts, 4 m/px) + naval zones + routes.
func _seamap(path: String) -> void:
	for i in 30:
		await get_tree().process_frame
	var half := 820.0
	var res := 410
	var px := half * 2.0 / res
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	img.fill(Color("2a5a8a"))
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	for j in res:
		for i in res:
			var x := -half + (i + 0.5) * px
			var z := -half + (j + 0.5) * px
			q.from = Vector3(x, 120.0, z)
			q.to = Vector3(x, -12.0, z)
			var hit := space.intersect_ray(q)
			if hit:
				var y := float(hit.position.y)
				img.set_pixel(i, j, Color("f2dc9b") if y > -0.5 else (Color("6a9ac0") if y > -6.0 else Color("3a6a9a")))
	var NE = load("res://scripts/naval_encounters.gd")
	for z in NE.ZONES:
		var cz: Vector2 = z[0]
		var r: float = z[2]
		for k in 90:
			var a := k * TAU / 90.0
			for rr: float in [r, r + 40.0]:
				var pp: Vector2 = cz + Vector2(cos(a), sin(a)) * rr
				var ii := int((pp.x + half) / px)
				var jj := int((pp.y + half) / px)
				if ii >= 0 and jj >= 0 and ii < res and jj < res:
					img.set_pixel(ii, jj, Color("e0453a"))
	var cols := [Color("ffffff"), Color("80e0ff"), Color("7fff6a"), Color("ff80ff"), Color("ffd23f")]
	var gi := 0
	for g in giants:
		for p in g.pts:
			var ii := int((p.x + half) / px)
			var jj := int((p.y + half) / px)
			if ii >= 0 and jj >= 0 and ii < res and jj < res:
				img.set_pixel(ii, jj, cols[gi % cols.size()])
		gi += 1
	img.save_png(path)
	for g in giants:
		print("SEAMAP %s len %.0f m, loop %.0f s, min land clearance %.1f m, min zone clearance %.1f m" % [g.id, g.total, g.total / g.speed, route_land_clearance(g, 60.0), route_zone_clearance(g)])
	get_tree().quit()


## Smallest distance (m, capped at `cap`) from the route to land (raycast hits
## above -4 m), sampled every ~6 m along the loop and in rings around it.
func route_land_clearance(g: Giant, cap: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var best := cap
	var step := maxi(1, int(6.0 / 3.0))
	for i in range(0, g.pts.size(), step):
		var p: Vector2 = g.pts[i]
		for rr: float in [0.0, 8.0, 16.0, 24.0, 32.0, 44.0, 60.0]:
			if rr >= best:
				break
			var n := 1 if rr == 0.0 else 12
			for k in n:
				var a := k * TAU / n
				var x: float = p.x + cos(a) * rr
				var z: float = p.y + sin(a) * rr
				q.from = Vector3(x, 120.0, z)
				q.to = Vector3(x, -12.0, z)
				var hit := space.intersect_ray(q)
				if hit and float(hit.position.y) > -4.0:
					best = minf(best, rr)
					break
	return best


## Smallest distance from the route to a naval zone's leash circle.
func route_zone_clearance(g: Giant) -> float:
	var NE = load("res://scripts/naval_encounters.gd")
	var best := 1e9
	for z in NE.ZONES:
		var cz: Vector2 = z[0]
		var r: float = z[2]
		for p in g.pts:
			best = minf(best, (p as Vector2).distance_to(cz) - r)
	return best
