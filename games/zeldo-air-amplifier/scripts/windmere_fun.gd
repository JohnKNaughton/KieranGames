extends Node3D
## Windmere's exhibits and shenanigans (the spiral city, windmere_city.gd).
## windmere.gd adds this as "WindmereFun" and calls setup(wm, city) before
## city.finish(), so the static bits here are baked with the rest of the city.
##   Cathedral    organ + choir moment, bells that swing on the hour (and on
##                demand), bell-rope lift to the belfry, rose window glows at night
##   Zip line     belfry -> the harbour quay (lands on a haystack)
##   Cannon       Lantern Ward: launches Wren over the walls into the harbour
##   Museum       trophies of the bosses beaten (story flags), Curator Quill
##   Gull Square  wishing well, Juggling Jules, the pie-eating contest
##   Hen run      Henrietta's five escaped hens to catch
##   Lost & Found Mr. Fumble's three lost things (roof run, back alley, summit)
##   Secrets      the back-alley chest, the rooftop-run chest, Kick Alley chest
## Only things near the camera animate (hens, juggler, choir).

const Toon = preload("res://scripts/toon.gd")
const SideScript = preload("res://scripts/side_content.gd")
const PropsScript = preload("res://scripts/props.gd")

var wm: Node3D
var city
var world
var bells: Node3D
var bell_parts: Array = []
var bell_swing := 0.0
var last_hour := -1
var glass_mat: StandardMaterial3D
var glow := 1.0
var lights: Array = []
var choir: Array = []
var choir_t := 0.0
var t := 0.0
# rides (lift, zip line, cannon): Wren is moved along a path while "cutscene"
var ride_fn: Callable
var ride_t := -1.0
var ride_dur := 1.0
var ride_end: Callable
var rides := 0
var zip_a := Vector3.ZERO     # global
var zip_b := Vector3.ZERO
var cannon_from := Vector3.ZERO
var cannon_to := Vector3.ZERO
var trolley: Node3D
# spots (for tests)
var lift_up
var lift_down
var zip_spot
var cannon_spot
var organ_spot
var ring_spot
var well_spot
# museum
var trophies: Array = []      # [flag, Node3D, Label3D, title]
var curator
# hens
var hens: Array = []          # [Node3D, home Vector3 (local), caught bool, phase]
var henrietta
var hen_area_c := Vector3.ZERO
# lost & found
var fumble
var lost_spots: Array = []
# pie contest + juggler
var crumble
var barnaby
var jules
var juggle_balls: Array = []
var juggle_speed := 1.0
var well_coins := 0


func setup(w: Node3D, c) -> void:
	wm = w
	city = c
	world = w.world
	name = "WindmereFun"
	bells = c.bells
	bell_parts = c.bell_parts
	glass_mat = c.glass_mat
	_cathedral_bits()
	_zip_line()
	_cannon()
	_museum()
	_library_observatory()
	_well()
	_juggler()
	_pie_contest()
	_hen_run()
	_lost_and_found()
	_secrets()


func sp(key: String) -> Vector3:
	return city.spots[key]


func _spot(pos: Vector3, prompt: String, use: Callable, can: Callable = Callable(), radius: float = 2.4):
	var s = SideScript.Spot.new()
	s.prompt = prompt
	s.position = pos
	s.interact_radius = radius
	s.on_use = use
	if can.is_valid():
		s.can = can
	wm.add_child(s)
	return s


func _chest(pos: Vector3, id: String, glass: int, yaw: float = 0.0):
	var ch = SideScript.SideChest.new()
	ch.id = id
	ch.position = pos
	ch.rotation.y = yaw
	ch.on_open = func() -> void:
		Game.add_glass(glass)
		Game.hud.toast("A secret stash! +%d {cur}" % glass)
	wm.add_child(ch)
	return ch


func _npc(n: String, look: Dictionary, pos: Vector3, talk: Callable, face: Vector3 = Vector3.INF):
	var npc = world._npc(wm, n, look, pos, talk)
	if face != Vector3.INF:
		npc.rotation.y = atan2(face.x - pos.x, face.z - pos.z)
	return npc


func _sign(text: String, pos: Vector3, size: int = 40, col: Color = Color("fff7e0")) -> Label3D:
	return Toon.sign_label(wm, text, pos, size, col)


func _light(pos: Vector3, rng: float, energy: float, col: Color = Color("ffc864")) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.omni_range = rng
	l.light_energy = energy
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	wm.add_child(l)
	return l


# ====================================================================== cathedral

func _cathedral_bits() -> void:
	var K: Vector3 = city.pol(0, 0, city.top_y(3))
	_sign("Saint Zephyr's Cathedral", K + Vector3(-11.5, 17.5, 0), 70, Color("ffd23f"))
	# warm candle light inside, and chandeliers
	lights.append(_light(K + Vector3(-3.0, 7.5, 0), 13.0, 1.3))
	lights.append(_light(K + Vector3(6.0, 6.0, 0), 10.0, 1.1))
	for cx in [-6.0, 1.0]:
		city.cy(1.1, 1.1, 0.12, K + Vector3(cx, 8.0, 0), Color("c9a23a"), 12, Vector3.ZERO, true, false, 20.0)
		city.cy(0.03, 0.03, 2.8, K + Vector3(cx, 9.5, 0), Color("3b3b4a"), 4, Vector3.ZERO, false, false, 20.0)
		for i in 6:
			var a := i * TAU / 6.0
			var c := Toon.ball(wm, 0.09, Color("ffd890"), K + Vector3(cx + cos(a) * 1.0, 8.25, sin(a) * 1.0), Vector3.ONE, false)
			c.material_override = Toon.mat(Color("ffd890"), false, 2.5)
	for sz in [-1.2, 1.2]:
		var cd := Toon.ball(wm, 0.08, Color("ffd890"), K + Vector3(6.2, 1.5, sz), Vector3.ONE, false)
		cd.material_override = Toon.mat(Color("ffd890"), false, 3.0)
		city.cy(0.06, 0.06, 0.3, K + Vector3(6.2, 1.3, sz), Color("fbf6ea"), 6, Vector3.ZERO, false, false, 10.0)
	# the choir: three small choristers in white with red collars
	for i in 3:
		var ch := Node3D.new()
		ch.position = K + Vector3(8.6, 0, -1.6 + i * 1.6)
		ch.rotation.y = -PI * 0.5
		wm.add_child(ch)
		Toon.cyl(ch, 0.28, 0.42, 1.1, Color("fbf6ea"), Vector3(0, 0.55, 0), Vector3.ZERO, true, 10)
		Toon.cyl(ch, 0.3, 0.3, 0.1, Color("e0453a"), Vector3(0, 1.1, 0), Vector3.ZERO, false, 10)
		Toon.ball(ch, 0.27, [Color("f2c6a0"), Color("8d5a3b"), Color("e8b896")][i], Vector3(0, 1.42, 0))
		Toon.ball(ch, 0.06, Color("2b1d16"), Vector3(0, 1.36, 0.25), Vector3(1.4, 0.8, 0.5), false)
		choir.append(ch)
	organ_spot = _spot(sp("organ"), "Play the organ", _play_organ)
	# bells + the bell-rope lift
	lift_up = _spot(sp("lift_bottom"), "Ride the bell-rope lift", _lift_up)
	lift_down = _spot(sp("belfry") + Vector3(1.6, 0, 1.6), "Ride the lift down", _lift_down)
	ring_spot = _spot(sp("belfry") + Vector3(1.6, 0, -1.6), "Ring the bells", _ring_bells)
	_sign("Bell-rope lift  (pull gently. Mostly.)", sp("lift_bottom") + Vector3(0, 3.4, -0.6), 34)
	PropsScript.signpost(wm, sp("cathedral_door") + Vector3(0, 0, 3.2), "Notice", [
		"SAINT ZEPHYR'S CATHEDRAL. Patron saint of a good breeze.",
		"The bells ring the hours from 7 to 8. The organ plays whenever someone sits down at it.",
		"The bell tower has a lift (rope-powered) and a zip line (gravity-powered). Choir practice is always.",
	], 90)


func bell_pos() -> Vector3:
	return wm.to_global(sp("bell_at"))


func ring(n: int = 3) -> void:
	bell_swing = 6.0 + n
	if is_inside_tree():
		var amb = Sfx.get("ambience")
		if amb != null and is_instance_valid(amb) and amb.has_method("shot"):
			for i in mini(n, 4):
				get_tree().create_timer(i * 1.4, false).timeout.connect(func() -> void: amb.shot("bell", bell_pos(), 4.0, 0.0))


func _ring_bells() -> void:
	ring(3)
	Game.set_flag("wm_rang_bells")
	Game.hud.toast("BONG! BONG! BONG! (The whole city now knows you're here.)", 3.0)


var organ_stream: AudioStreamWAV
var organ_player: AudioStreamPlayer3D


func _organ_wav() -> AudioStreamWAV:
	if organ_stream:
		return organ_stream
	var rate := 16000
	var dur := 3.2
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# a warm C major chord with a little organ "chiff" and a slow swell
	var notes := [261.63, 329.63, 392.0, 523.25]
	for i in n:
		var tt := float(i) / rate
		var env := minf(1.0, tt * 3.0) * clampf((dur - tt) / 0.6, 0.0, 1.0)
		var s := 0.0
		for f in notes:
			s += sin(TAU * f * tt) * 0.5 + sin(TAU * f * 2.0 * tt) * 0.22 + sin(TAU * f * 3.0 * tt) * 0.1
		s *= 0.17 * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	organ_stream = AudioStreamWAV.new()
	organ_stream.format = AudioStreamWAV.FORMAT_16_BITS
	organ_stream.mix_rate = rate
	organ_stream.data = data
	return organ_stream


func _play_organ() -> void:
	if organ_player == null:
		organ_player = AudioStreamPlayer3D.new()
		organ_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		organ_player.position = sp("organ") + Vector3(1.5, 3.0, 0)
		organ_player.unit_size = 12.0
		wm.add_child(organ_player)
	organ_player.stream = _organ_wav()
	organ_player.play()
	choir_t = 5.0
	Game.set_flag("wm_organ")
	await Game.say([["★", "You press every key you can reach. The pipes BLOOM. The choir, who were absolutely not asleep, sing along at once."], ["Choir", "Aaaaaaa-LELUUU-ahhh! (They're not sure of the words either.)"]])


func _lift_up() -> void:
	var a: Vector3 = wm.to_global(sp("lift_bottom"))
	var b: Vector3 = wm.to_global(sp("belfry") + Vector3(-1.0, 0.3, 1.0))
	Sfx.play("swish", 0.05)
	start_ride(func(k: float) -> Vector3: return a.lerp(b, smoothstep(0.0, 1.0, k)) + Vector3(0, sin(k * PI) * 0.3, 0), 3.0, Callable())


func _lift_down() -> void:
	var a: Vector3 = Game.player.global_position
	var b: Vector3 = wm.to_global(sp("lift_bottom") + Vector3(0, 0.2, 0.6))
	Sfx.play("swish", 0.05)
	start_ride(func(k: float) -> Vector3: return a.lerp(b, smoothstep(0.0, 1.0, k)), 2.5, Callable())


# ====================================================================== rides

func is_riding() -> bool:
	return ride_t >= 0.0


func start_ride(fn: Callable, dur: float, done: Callable) -> void:
	var p = Game.player
	if p == null or p.in_boat or ride_t >= 0.0:
		return
	if p.riding != null:
		Game.hud.toast("Hop off the horse first! (Horses and zip lines: a bad mix.)", 3.0)
		return
	p.state = "cutscene"
	p.velocity = Vector3.ZERO
	ride_fn = fn
	ride_dur = dur
	ride_end = done
	ride_t = 0.0
	rides += 1


func _physics_process(delta: float) -> void:
	if ride_t < 0.0:
		return
	var p = Game.player
	if p == null:
		ride_t = -1.0
		return
	ride_t += delta
	var k := clampf(ride_t / ride_dur, 0.0, 1.0)
	p.global_position = ride_fn.call(k)
	p.velocity = Vector3.ZERO
	if trolley and trolley.visible:
		trolley.global_position = p.global_position + Vector3(0, 2.15, 0)
	if k >= 1.0:
		ride_t = -1.0
		if p.state == "cutscene":
			p.state = "normal"
		if trolley:
			trolley.visible = false
		if ride_end.is_valid():
			ride_end.call()


func _zip_line() -> void:
	var a: Vector3 = sp("zip_a")
	var b := Vector3(-104, 11.0, -20)
	zip_a = wm.to_global(a)
	zip_b = wm.to_global(b)
	var d := b - a
	var bs := Basis.looking_at(d.normalized(), Vector3.UP)
	city.bxb(Vector3(0.07, 0.07, d.length()), (a + b) * 0.5, bs, Color("3b3b4a"), false, false, 999.0)
	# the landing mast + a big soft haystack under it
	city.cy(0.25, 0.3, b.y - city.G + 0.6, Vector3(b.x - 1.2, (b.y + city.G) * 0.5, b.z), Color("6b4423"), 8, Vector3.ZERO, true, true, 999.0)
	city.bx(Vector3(1.8, 0.25, 0.3), Vector3(b.x - 0.4, b.y + 0.2, b.z), Color("6b4423"), Vector3.ZERO, true, false, 40.0)
	city.cy(1.6, 3.4, 2.0, Vector3(b.x, city.G + 1.0, b.z), Color("e8c45a"), 12, Vector3.ZERO, true, true, 90.0)
	_sign("Zip Line Landing\n(from the bell tower. Wheee!)", Vector3(b.x + 2.5, city.G + 3.2, b.z + 2.5), 34)
	zip_spot = _spot(a + Vector3(0.6, -3.0, 0), "Ride the zip line", _zip)
	trolley = Node3D.new()
	trolley.visible = false
	wm.add_child(trolley)
	Toon.box(trolley, Vector3(0.3, 0.3, 0.6), Color("e0453a"), Vector3.ZERO)
	Toon.cyl(trolley, 0.03, 0.03, 1.4, Color("3b3b4a"), Vector3(0, -0.75, 0), Vector3.ZERO, false, 4)
	Toon.box(trolley, Vector3(0.8, 0.1, 0.1), Color("ffd23f"), Vector3(0, -1.45, 0), Vector3.ZERO, false)


func _zip() -> void:
	var a := zip_a
	var b := zip_b
	Sfx.play("glide_whoosh", 0.05, -2.0)
	if trolley:
		trolley.visible = true
	start_ride(func(k: float) -> Vector3: return a.lerp(b, k * (0.55 + 0.45 * k)) - Vector3(0, 2.15, 0), a.distance_to(b) / 17.0, func() -> void:
		Game.set_flag("wm_zipped")
		Game.hud.toast("WHEEEE! ...and down onto the haystack. Hay in your hair. Worth it.", 3.0))


# ====================================================================== cannon

func _cannon() -> void:
	var c: Vector3 = sp("cannon")
	var out := Vector3(c.x - city.CC.x, 0, c.z - city.CC.z).normalized()
	var yaw := atan2(out.x, out.z)
	var bs := Basis(Vector3.UP, yaw)
	# carriage, wheels and a fat barrel tilted up and out over the walls
	city.bxb(Vector3(2.0, 0.8, 2.6), c + Vector3(0, 0.4, 0), bs, Color("8a5a2b"), true, true, 60.0)
	for s in [-1.0, 1.0]:
		city.cy(0.65, 0.65, 0.25, c + Vector3(0, 0.65, 0) + bs.x * (s * 1.1), Color("6b4423"), 10, Vector3(0, rad_to_deg(yaw), 90), true, false, 40.0)
	var barrel := bs * Basis(Vector3.RIGHT, deg_to_rad(55.0))
	city._piece("C|%.3f|%.3f|%d" % [0.55 / 0.8, 1.0, 12], Transform3D(barrel * Basis.from_scale(Vector3(0.8, 3.6, 0.8)), c + Vector3(0, 1.9, 0) + bs.z * 0.7), Color("3b3b4a"), true, 80.0)
	city._piece("C|%.3f|%.3f|%d" % [1.0, 1.0, 12], Transform3D(barrel * Basis.from_scale(Vector3(0.68, 0.3, 0.68)), c + Vector3(0, 1.9, 0) + bs.z * 0.7 + barrel.y * 1.75), Color("ffd23f"), false, 40.0)
	_sign("THE HUMAN CANNON\n(lands in the harbour. Probably.)", c + Vector3(0, 4.6, 0) - out * 1.5, 36, Color("ffd23f"))
	cannon_from = wm.to_global(c + Vector3(0, 2.4, 0) + out * 1.6)
	cannon_to = wm.to_global(Vector3(-142, -0.4, -40))
	cannon_spot = _spot(c - out * 1.8, "Climb into the cannon", _fire_cannon)


func _fire_cannon() -> void:
	var a := cannon_from
	var b := cannon_to
	Sfx.play("explosion", 0.05, -4.0)
	Game.rumble(0.8, 0.8, 0.3)
	var apex := 28.0
	start_ride(func(k: float) -> Vector3: return a.lerp(b, k) + Vector3(0, 4.0 * apex * k * (1.0 - k), 0), 3.4, func() -> void:
		Game.set_flag("wm_cannon")
		Sfx.play("splash", 0.05)
		var p = Game.player
		if p:
			p.velocity = Vector3(0, -6.0, 0)
		Game.hud.toast("SPLOOSH! A perfect ten from the gulls. (They hold up fish.)", 3.0))


# ====================================================================== museum

const TROPHIES := [
	["galecrag_done", "Thundertum's Tail Feather", "Galecrag Keep"],
	["tw_done", "Petunia's Prize Petal", "Thornwood Keep"],
	["em_done", "Lord Sizzleshell's Spare Claw", "Embermaw Keep"],
	["naval_galleon_sunk", "The Galleon's Figurehead", "the open sea"],
	["gloam_beaten", "A Gloamwing Feather (it still glows)", "the Citadel"],
]


func _museum() -> void:
	var m: Vector3 = sp("museum")
	var inw := Vector3(city.CC.x - m.x, 0, city.CC.z - m.z).normalized()
	var yaw := atan2(inw.x, inw.z)
	var bs := Basis(Vector3.UP, yaw)
	var wall := Color("f4ecd8")
	var trim := Color("c9b994")
	# open-fronted pavilion: floor, back + side walls, columns, roof, pediment
	city.bxb(Vector3(12.0, 0.3, 7.0), m + Vector3(0, 0.15, 0), bs, trim, true, true, 60.0)
	city.bxb(Vector3(12.0, 5.2, 0.6), m + Vector3(0, 2.9, 0) - bs.z * 3.2, bs, wall, true, true, 90.0)
	for s in [-1.0, 1.0]:
		city.bxb(Vector3(0.6, 5.2, 7.0), m + Vector3(0, 2.9, 0) + bs.x * (s * 5.7), bs, wall, true, true, 90.0)
	for i in 4:
		var cx := -4.5 + i * 3.0
		city.cy(0.32, 0.36, 5.0, m + Vector3(0, 2.8, 0) + bs.x * cx + bs.z * 3.0, wall, 10, Vector3.ZERO, true, true, 60.0)
	city.bxb(Vector3(12.8, 0.5, 7.8), m + Vector3(0, 5.55, 0), bs, trim, true, true, 90.0)
	city.pr(Vector3(12.8, 2.0, 7.8), m + Vector3(0, 6.8, 0), Color("8e5bb5"), Vector3(0, rad_to_deg(yaw), 0), true, true)
	_sign("Museum of the Grand Adventure", m + Vector3(0, 8.6, 0) + bs.z * 3.0, 56, Color("ffd23f"))
	for i in TROPHIES.size():
		var tr: Array = TROPHIES[i]
		var pp := m + bs.x * (-4.4 + i * 2.2) - bs.z * 1.8
		city.bxb(Vector3(1.3, 1.1, 1.3), pp + Vector3(0, 0.85, 0), bs, Color("e8dcc4"), true, true, 40.0)
		city.bxb(Vector3(1.45, 0.15, 1.45), pp + Vector3(0, 1.45, 0), bs, Color("c9a23a"), false, false, 20.0)
		var node := Node3D.new()
		node.name = "Trophy_" + str(tr[0])
		node.position = pp + Vector3(0, 1.5, 0)
		wm.add_child(node)
		_trophy_model(node, i)
		var lb := Toon.sign_label(wm, "?", pp + Vector3(0, 3.1, 0), 26, Color("fff7e0"))
		trophies.append([tr[0], node, lb, tr[1], tr[2]])
	curator = _npc("Curator Quill", {"skin": Color("e8b896"), "shirt": Color("5b3a7a"), "pants": Color("2b2f45"), "hair": Color("ecebf2"), "hair_style": "bun", "glasses": true, "scale": 0.95}, m + bs.z * 4.6 + bs.x * 3.5, talk_curator, m)
	refresh_trophies()


func _trophy_model(n: Node3D, i: int) -> void:
	match i:
		0:   # a huge yellow tail feather
			Toon.ball(n, 0.35, Color("ffd23f"), Vector3(0, 0.6, 0), Vector3(0.5, 1.8, 0.2))
			Toon.cyl(n, 0.03, 0.05, 1.3, Color("c9a23a"), Vector3(0, 0.55, 0), Vector3.ZERO, false, 6)
		1:   # a pink petal in a pot
			Toon.cyl(n, 0.3, 0.22, 0.4, Color("c8642a"), Vector3(0, 0.2, 0), Vector3.ZERO, true, 10)
			for k in 5:
				var a := k * TAU / 5.0
				Toon.ball(n, 0.2, Color("ff7fb0"), Vector3(cos(a) * 0.22, 0.75, sin(a) * 0.22), Vector3(1, 0.5, 1))
			Toon.ball(n, 0.12, Color("ffd23f"), Vector3(0, 0.8, 0))
		2:   # a red claw
			Toon.ball(n, 0.3, Color("e0453a"), Vector3(0, 0.45, 0), Vector3(1.2, 0.8, 0.8))
			Toon.ball(n, 0.2, Color("e0453a"), Vector3(0.22, 0.85, 0), Vector3(0.5, 1.2, 0.6))
			Toon.ball(n, 0.18, Color("e0453a"), Vector3(-0.15, 0.8, 0), Vector3(0.5, 1.0, 0.6))
		3:   # a ship in a bottle
			Toon.ball(n, 0.42, Color("bfe6f2"), Vector3(0, 0.45, 0), Vector3(1.4, 0.8, 0.8))
			Toon.box(n, Vector3(0.6, 0.15, 0.22), Color("8a5a2b"), Vector3(0, 0.38, 0))
			Toon.box(n, Vector3(0.04, 0.4, 0.3), Color("fbf6ea"), Vector3(0, 0.62, 0), Vector3.ZERO, false)
		4:   # a glowing violet feather
			var f := Toon.ball(n, 0.32, Color("8e5bb5"), Vector3(0, 0.6, 0), Vector3(0.5, 1.9, 0.2))
			f.material_override = Toon.mat(Color("b07ae0"), true, 1.4)


func trophies_shown() -> int:
	var n := 0
	for tr in trophies:
		if (tr[1] as Node3D).visible:
			n += 1
	return n


func refresh_trophies() -> void:
	for tr in trophies:
		var won: bool = Game.flag(str(tr[0]))
		(tr[1] as Node3D).visible = won
		(tr[2] as Label3D).text = str(tr[3]) if won else "?\n(an empty plinth)"


func talk_curator() -> void:
	refresh_trophies()
	var n := trophies_shown()
	if n == 0:
		await Game.say([["Curator Quill", "Welcome to the Museum of the Grand Adventure! It's... mostly plinths right now. Very nice plinths."], ["Curator Quill", "Beat something big out there and I'll put a trophy up. Gloam Keeps, monsters, rude galleons. I'm not fussy."]])
	elif n < TROPHIES.size():
		await Game.say([["Curator Quill", "%d of %d plinths filled! The school trips are coming back. One child cried. Happy tears. I think." % [n, TROPHIES.size()]], ["Curator Quill", "Still empty: " + ", ".join(trophies.filter(func(tr): return not (tr[1] as Node3D).visible).map(func(tr): return "something from " + str(tr[4])))]])
	else:
		await Game.say([["Curator Quill", "EVERY plinth! It's the finest museum on the sea. It's the ONLY museum on the sea. Still counts!"]])
	if n > 0 and not Game.flag("wm_museum_tip"):
		Game.set_flag("wm_museum_tip")
		Game.add_glass(10)
		Game.hud.toast("A donation box 'thank you'! +10 {cur}")


# ====================================================================== library + observatory

func _library_observatory() -> void:
	var lp: Vector3 = sp("library")
	city.house(lp, city.yaw_to_cc(lp), 9.0, 5.0, 6.2, 0, Color("f2e1c4"), Color("2b6b8a"))
	_sign("The Athenaeum (library)", lp + Vector3(0, 10.4, 0), 44, Color("9ad7f5"))
	var inw := Vector3(city.CC.x - lp.x, 0, city.CC.z - lp.z).normalized()
	PropsScript.signpost(wm, lp + inw * 4.2 + Vector3(inw.z, 0, -inw.x) * 3.5, "New books", [
		"THIS WEEK AT THE ATHENAEUM:",
		"'Knots and How to Lose Them' by Netmender Hob. 'Fish: An Apology' by Brill.",
		"'One Hundred Sheep I Have Counted' by Pip (forty-three chapters).",
		"'Horses Are Geniuses: Volume Nine' by Clementine. Shelved under FICTION. She doesn't know.",
	], rad_to_deg(atan2(inw.x, inw.z)))
	var op: Vector3 = sp("observatory")
	city.cy(2.6, 2.9, 7.0, op + Vector3(0, 3.5, 0), Color("e8dcc4"), 14, Vector3.ZERO, true, true, 999.0)
	city.ball(2.75, op + Vector3(0, 7.0, 0), Color("9ad7f5"), Vector3(1, 0.85, 1), true, 14)
	city.cy(0.35, 0.5, 3.6, op + Vector3(1.0, 8.4, 0.6), Color("c9a23a"), 10, Vector3(0, 30, -50), true, false, 80.0)
	_sign("Observatory", op + Vector3(0, 11.2, 0), 40, Color("fff7e0"))
	PropsScript.signpost(wm, op + Vector3(0, 0, 0) + (city.CC - op).normalized() * 3.6, "Star chart", [
		"OBSERVATORY. Tonight's sky (probably):",
		"The Big Ladle. The Little Ladle. The Crankshaw (a grumpy cluster).",
		"A comet called Gerald is due back in 400 years. Gerald is always late.",
	], 0)


# ====================================================================== Gull Square

func _well() -> void:
	var c: Vector3 = sp("square")
	city.cy(1.6, 1.7, 1.0, c + Vector3(0, 0.5, 0), Color("b5a89a"), 14, Vector3.ZERO, true, true, 60.0)
	city.cy(1.3, 1.3, 0.08, c + Vector3(0, 1.0, 0), Color("4aa8d8"), 14, Vector3.ZERO, false, false, 40.0)
	for s in [-1.0, 1.0]:
		city.bx(Vector3(0.2, 2.6, 0.2), c + Vector3(s * 1.45, 2.2, 0), Color("6b4423"), Vector3.ZERO, true, false, 40.0)
	city.pr(Vector3(3.6, 1.0, 2.0), c + Vector3(0, 3.9, 0), Color("e0453a"), Vector3.ZERO, true, false)
	city.bx(Vector3(3.0, 0.12, 0.12), c + Vector3(0, 3.1, 0), Color("6b4423"), Vector3.ZERO, false, false, 30.0)
	city.cy(0.25, 0.3, 0.4, c + Vector3(0.3, 2.2, 0), Color("8a5a2b"), 8, Vector3.ZERO, true, false, 20.0)
	_sign("Wishing Well", c + Vector3(0, 5.0, 0), 40, Color("9ad7f5"))
	well_spot = _spot(c + Vector3(0, 0, 0), "Toss a coin in the well", _toss_coin, func(): return Game.glass >= 1, 2.9)


const WISHES := [
	"Plink... The well whispers: 'A fish will compliment you today.'",
	"Plink... The well whispers: 'Gerald is behind you.' (He isn't. Probably.)",
	"Plink... The well whispers: 'Your hat looks fantastic.'",
	"Plink... The well whispers: 'Rook is thinking about you right now.'",
	"Plink... The well hiccups. It's had a lot of coins today.",
	"Plink... The well whispers: 'Buy low, sell high, eat pie.'",
]


func _toss_coin() -> void:
	Game.add_glass(-1)
	well_coins += 1
	Sfx.play("splash_small", 0.1)
	if well_coins % 5 == 0:
		Game.add_glass(6)
		await Game.say([["★", "The well burps and spits a little shower of coins back at you! (+6 {cur}) It does that sometimes. Nobody knows why."]])
	else:
		await Game.say([["★", WISHES[well_coins % WISHES.size()]]])
	Game.set_flag("wm_wished")


func _juggler() -> void:
	var c: Vector3 = sp("juggler")
	jules = _npc("Juggling Jules", {"skin": Color("c98b5e"), "shirt": Color("e0453a"), "pants": Color("ffd23f"), "hair": Color("1d140e"), "hair_style": "spiky", "hat": "bandana", "hat_color": Color("3f6fd9")}, c, talk_jules, city.CC)
	city.cy(1.6, 1.7, 0.25, c + Vector3(0, 0.12, 0), Color("8e5bb5"), 12, Vector3.ZERO, true, true, 30.0)
	jules.position.y += 0.25
	city.cy(0.35, 0.3, 0.4, c + Vector3(1.4, 0.45, 1.0), Color("8a5a2b"), 8, Vector3.ZERO, true, false, 20.0)
	var holder := Node3D.new()
	holder.name = "JuggleBalls"
	wm.add_child(holder)
	for i in 3:
		var b := Toon.ball(holder, 0.14, [Color("ffd23f"), Color("3f6fd9"), Color("4fa83d")][i], c, Vector3.ONE, true)
		juggle_balls.append(b)


func talk_jules() -> void:
	var r: int = await Game.ask("Juggling Jules", ["Roll up! Roll up! Three balls, two hands, ONE dream!", "I can juggle anything. Except responsibilities.", "Watch closely. No, closer. Not THAT close."].pick_random(), ["Juggle faster!", "Tip a coin (1)", "Bye!"])
	match r:
		0:
			juggle_speed = 2.6
			await Game.say([["Juggling Jules", "FASTER? FASTER! Oh no. Oh nooo. Oh-- I'm FINE. Everything is FINE."]])
			juggle_speed = 1.0
			Game.set_flag("wm_juggle_fast")
		1:
			if Game.glass >= 1:
				Game.add_glass(-1)
				Game.set_flag("wm_jules_tip")
				await Game.say([["Juggling Jules", ["A patron of the arts! Here's a joke: why did the seagull sit on the bell? It wanted to be a bell-gull. ...I'm a juggler, not a comedian.", "Thank you! I'll spend it on a fourth ball. Dreams cost money."].pick_random()]])
			else:
				await Game.say([["Juggling Jules", "No coins? No worries. Applause is free! ...You're not clapping."]])
		_:
			await Game.say([["Juggling Jules", "Tell your friends! Tell your enemies! Tell the gulls, they love a show."]])


# ====================================================================== pie contest

func _pie_contest() -> void:
	var c: Vector3 = sp("tavern")
	var inw := Vector3(city.CC.x - c.x, 0, city.CC.z - c.z).normalized()
	var tg := Vector3(inw.z, 0, -inw.x)
	var tp := c + inw * 7.0 + tg * 4.5
	var bs := Basis(Vector3.UP, atan2(tg.x, tg.z))
	city.bxb(Vector3(0.9, 0.9, 3.6), tp + Vector3(0, 0.45, 0), bs, Color("a8743f"), true, true, 30.0)
	for i in 5:
		city.cy(0.3, 0.26, 0.14, tp + Vector3(0, 0.97, 0) + tg * (-1.4 + i * 0.7), Color("e8a84a"), 10, Vector3.ZERO, false, false, 20.0)
		city.cy(0.24, 0.24, 0.05, tp + Vector3(0, 1.05, 0) + tg * (-1.4 + i * 0.7), Color("b3372e"), 10, Vector3.ZERO, false, false, 20.0)
	_sign("PIE-EATING CONTEST\n(today's champion: Big Barnaby, again)", tp + Vector3(0, 3.2, 0), 32, Color("ffd23f"))
	crumble = _npc("Pie Marshal Crumble", {"skin": Color("f2c6a0"), "shirt": Color("fbf6ea"), "pants": Color("3b5f8a"), "hair": Color("d97a3b"), "hat": "straw", "apron": Color("ffd9e6"), "wide": 1.1}, tp + inw * 1.6 + tg * 2.6, talk_crumble, tp)
	barnaby = _npc("Big Barnaby", {"skin": Color("e8b896"), "shirt": Color("4fa83d"), "pants": Color("6b4e3d"), "hair": Color("8a5a2b"), "beard": Color("8a5a2b"), "wide": 1.45, "scale": 1.12}, tp - inw * 1.3 - tg * 0.4, talk_barnaby, tp)


func talk_barnaby() -> void:
	await Game.say([["Big Barnaby", ["Mmf. Pie. Mmmf.", "I've won forty contests. I've lost one. To a goat. We don't talk about the goat.", "The secret? Never panic-gobble the last round. That's how you get the hiccups."].pick_random()]])


## Three rounds vs Big Barnaby (7 pies). Gobble = 3 pies, Steady = 2, Water =
## 0 but settles the tummy. A full tummy (6) gives you hiccups: that round's
## pies don't count. Gobble, Gobble, Steady wins 8-7.
func talk_crumble() -> void:
	var r0: int = await Game.ask("Pie Marshal Crumble", "Fancy taking on Big Barnaby? Three rounds. Most pies wins. Mind your tummy!", ["Let's eat!", "Rules?", "Not today."])
	if r0 == 1:
		await Game.say([["Pie Marshal Crumble", "Each round pick GOBBLE (3 pies), STEADY (2 pies) or a SIP of water (no pies, settles the tummy). Fill your tummy too fast and you get the hiccups: that round's pies don't count!"]])
		return
	if r0 != 0:
		return
	var mine := 0
	var tummy := 0
	var his := [2, 3, 2]
	for rd in 3:
		var c: int = await Game.ask("Pie Marshal Crumble", "Round %d! Barnaby wolfs down %d pies. Your move, %s!" % [rd + 1, his[rd], ["champ", "sweet pea", "brave one"][rd]], ["GOBBLE!", "Steady chomp", "Sip of water"])
		var add := 0
		match c:
			0:
				add = 3
				tummy += 2
			1:
				add = 2
				tummy += 1
			_:
				tummy = maxi(0, tummy - 2)
		if tummy >= 6:
			add = 0
			tummy = 4
			await Game.say([["★", "*HIC!* Hiccups! Those pies don't count. Barnaby looks very smug, with his mouth full."]])
		mine += add
	var total := 7
	if mine > total:
		var first := not Game.flag("wm_pie_champ")
		Game.set_flag("wm_pie_champ")
		await Game.say([["Pie Marshal Crumble", "%d pies to %d! A NEW CHAMPION! Barnaby is weeping into a pie. He's still eating it." % [mine, total]]])
		if first:
			Game.add_glass(25)
			Game.hud.toast("Pie Champion of Windmere! +25 {cur}")
	else:
		await Game.say([["Pie Marshal Crumble", "%d pies to %d. Barnaby keeps his crown! Have a rest, have a sip, have another go." % [mine, total]]])
	Game.set_flag("wm_pie_tried")


# ====================================================================== hen run

func _hen_run() -> void:
	var c: Vector3 = sp("coop")
	var inw := Vector3(city.CC.x - c.x, 0, city.CC.z - c.z).normalized()
	var bs := Basis(Vector3.UP, atan2(inw.x, inw.z))
	city.bxb(Vector3(3.2, 2.2, 2.4), c + Vector3(0, 1.1, 0) - bs.z * 1.6, bs, Color("c8402f"), true, true, 60.0)
	city.pr(Vector3(3.8, 1.2, 2.9), c + Vector3(0, 2.8, 0) - bs.z * 1.6, Color("fbf6ea"), Vector3(0, rad_to_deg(atan2(inw.x, inw.z)), 0), true, true)
	city.bxb(Vector3(0.8, 0.9, 0.1), c + Vector3(0, 0.45, 0) - bs.z * 0.38, bs, Color("3b2a1a"), false, false, 20.0)
	# a low fence round the run (gate toward the road)
	for s in [-1.0, 1.0]:
		city.bxb(Vector3(0.12, 0.8, 4.0), c + Vector3(0, 0.4, 0) + bs.x * (s * 2.4) + bs.z * 0.6, bs, Color("f4efe2"), true, true, 20.0)
	_sign("Henrietta's Hen Run", c + Vector3(0, 4.4, 0) - bs.z * 1.6, 38)
	henrietta = _npc("Henrietta", {"skin": Color("8d5a3b"), "shirt": Color("f28a1e"), "pants": Color("5a4a6b"), "hair": Color("1d140e"), "hair_style": "bun", "hat": "straw", "apron": Color("fbf6ea")}, c + bs.z * 3.4 + bs.x * 1.5, talk_henrietta, c + bs.z * 8.0)
	henrietta.important = not Game.flag("wm_hens_done")
	hen_area_c = city.pol(70.0, 128.0, city.top_y(0))
	var homes := []
	for i in 5:
		homes.append(c + bs.x * (-1.6 + i * 0.8) + bs.z * 0.9)
	var wild := [city.pol(68.0, 100.0, city.top_y(0)), city.pol(72.0, 136.0, city.top_y(0)), city.pol(66.0, 112.0, city.top_y(0)), city.pol(69.0, 145.0, city.top_y(0)), city.pol(75.0, 92.0, city.top_y(0))]
	for i in 5:
		var h := Node3D.new()
		h.name = "Hen%d" % i
		wm.add_child(h)
		Toon.ball(h, 0.28, Color("fbf6ea") if i % 2 == 0 else Color("c8642a"), Vector3(0, 0.32, 0), Vector3(1.0, 0.9, 1.25))
		Toon.ball(h, 0.16, Color("fbf6ea") if i % 2 == 0 else Color("c8642a"), Vector3(0, 0.62, 0.22))
		Toon.box(h, Vector3(0.05, 0.12, 0.14), Color("e0453a"), Vector3(0, 0.8, 0.22), Vector3.ZERO, false)
		Toon.box(h, Vector3(0.06, 0.05, 0.1), Color("ffb02e"), Vector3(0, 0.6, 0.4), Vector3.ZERO, false)
		var caught: bool = Game.flag("wm_hens_done")
		h.position = homes[i] if caught else wild[i]
		hens.append([h, homes[i], caught, randf() * TAU, wild[i]])


func hens_caught() -> int:
	var n := 0
	for hh in hens:
		if hh[2]:
			n += 1
	return n


func talk_henrietta() -> void:
	if Game.flag("wm_hens_done"):
		await Game.say([["Henrietta", ["My girls are home and laying like champions. Well. Laying like hens.", "Doris has a new hobby: staring at the cathedral. She thinks it's a very big hen.", "Thank you again, pet. The eggs taste of gratitude. And egg."].pick_random()]])
		return
	if not Game.flag("wm_hens_asked"):
		await Game.say([["Henrietta", "Oh, help! Somebody left the gate open and my five hens have scarpered all over the Market Ward!"], ["Henrietta", "Doris, Mavis, Beryl, Pearl and Kevin. Kevin's a hen. Long story. Just run up to each one and she'll toddle home."]])
		Game.set_flag("wm_hens_asked")
		return
	var n := hens_caught()
	if n >= hens.size():
		await Game.say([["Henrietta", "ALL FIVE! Even Kevin! Here, take this, and an egg. No, the egg's for me. Take this."]])
		Game.add_glass(25)
		Game.hud.toast("+25 {cur}")
		Game.set_flag("wm_hens_done")
		henrietta.important = false
		return
	await Game.say([["Henrietta", "%d of 5 home. They'll be pecking about the Market Ward, near the road. Kevin likes the fountain. There is no fountain. Kevin doesn't know." % n]])


func _hen_tick(delta: float, p, near: bool) -> void:
	var active := Game.flag("wm_hens_asked") and not Game.flag("wm_hens_done")
	for hh in hens:
		var h: Node3D = hh[0]
		if hh[2]:
			if near:
				h.position.y = (hh[1] as Vector3).y + absf(sin(t * 5.0 + float(hh[3]))) * 0.06
			continue
		if not active:
			continue
		if p and h.global_position.distance_to(p.global_position) < 1.8:
			hh[2] = true
			h.position = hh[1]
			Sfx.play_at("cluck", h.global_position, 0.1)
			var n := hens_caught()
			Game.hud.toast("Got one! The hen toddles home. (%d/5)" % n, 2.0)
			continue
		if near:
			hh[3] = float(hh[3]) + delta * 0.6
			var base: Vector3 = hh[4]
			var ph: float = hh[3]
			h.position = base + Vector3(cos(ph) * 2.2, 0, sin(ph * 1.3) * 1.6)
			h.position.y = base.y + absf(sin(t * 7.0 + ph)) * 0.18
			h.rotation.y = ph + PI * 0.5


# ====================================================================== lost & found

const LOST := [
	["wm_lf_sock", "Pick up the stripy sock", "roof_sock"],
	["wm_lf_teddy", "Pick up the teddy bear", "teddy"],
	["wm_lf_specs", "Pick up the spectacles", "specs"],
]


func _lost_and_found() -> void:
	var c: Vector3 = sp("lostfound")
	var out := Vector3(c.x - city.CC.x, 0, c.z - city.CC.z).normalized()
	var bs := Basis(Vector3.UP, atan2(out.x, out.z))
	city.bxb(Vector3(3.0, 1.1, 1.2), c + Vector3(0, 0.55, 0) - bs.z * 0.5, bs, Color("a8743f"), true, true, 30.0)
	city.bxb(Vector3(3.4, 0.12, 1.6), c + Vector3(0, 2.6, 0) - bs.z * 0.5, bs, Color("3f6fd9"), false, false, 30.0)
	for s in [-1.0, 1.0]:
		city.bx(Vector3(0.12, 2.6, 0.12), c + Vector3(0, 1.3, 0) + bs.x * (s * 1.5) - bs.z * 1.0, Color("6b4423"), Vector3.ZERO, false, false, 20.0)
	_sign("LOST & FOUND\n(mostly lost)", c + Vector3(0, 3.4, 0) - bs.z * 0.5, 34)
	fumble = _npc("Mr. Fumble", {"skin": Color("f2c6a0"), "shirt": Color("8a8f99"), "pants": Color("3b3b4a"), "hair": Color("c9c3d6"), "hat": "fisher", "hat_color": Color("3f6fd9"), "scale": 0.92}, c - bs.z * 1.6, talk_fumble, c + out * 3.0)
	fumble.important = not Game.flag("wm_lf_done")
	city.spots["teddy"] = city.pol(82.0, 246.0, city.top_y(0))
	city.spots["specs"] = city.pol(17.0, 138.0, city.top_y(3))
	for it in LOST:
		var pos: Vector3 = sp(str(it[2]))
		var holder := Node3D.new()
		holder.position = pos
		wm.add_child(holder)
		match str(it[2]):
			"roof_sock":
				Toon.box(holder, Vector3(0.25, 0.55, 0.2), Color("e0453a"), Vector3(0, 0.3, 0))
				Toon.box(holder, Vector3(0.26, 0.12, 0.21), Color("fbf6ea"), Vector3(0, 0.42, 0), Vector3.ZERO, false)
				Toon.box(holder, Vector3(0.25, 0.18, 0.4), Color("e0453a"), Vector3(0, 0.08, 0.12))
			"teddy":
				Toon.ball(holder, 0.25, Color("c8842a"), Vector3(0, 0.3, 0))
				Toon.ball(holder, 0.18, Color("c8842a"), Vector3(0, 0.68, 0))
				for s in [-1.0, 1.0]:
					Toon.ball(holder, 0.07, Color("8a5a2b"), Vector3(s * 0.13, 0.84, 0))
			_:
				for s in [-1.0, 1.0]:
					Toon.cyl(holder, 0.12, 0.12, 0.04, Color("3b3b4a"), Vector3(s * 0.15, 0.1, 0), Vector3(90, 0, 0), true, 10)
				Toon.box(holder, Vector3(0.12, 0.03, 0.03), Color("3b3b4a"), Vector3(0, 0.12, 0), Vector3.ZERO, false)
		var fl: String = it[0]
		holder.visible = not Game.flag(fl) and not Game.flag("wm_lf_done")
		var s2 = _spot(pos, str(it[1]), func() -> void:
			Game.set_flag(fl)
			holder.visible = false
			Sfx.play("item_get", 0.05, -6.0)
			Game.hud.toast("Found something lost! Mr. Fumble's Lost & Found is in the Market Ward.", 3.0), func(): return not Game.flag(fl) and not Game.flag("wm_lf_done"), 2.2)
		lost_spots.append(s2)


func lost_found_count() -> int:
	var n := 0
	for it in LOST:
		if Game.flag(str(it[0])):
			n += 1
	return n


func talk_fumble() -> void:
	if Game.flag("wm_lf_done"):
		await Game.say([["Mr. Fumble", ["Nothing lost today! Except my glasses. No wait, they're on my head.", "Someone handed in a goat. I don't think it's lost. I think it's visiting."].pick_random()]])
		return
	var n := lost_found_count()
	if n >= LOST.size():
		await Game.say([["Mr. Fumble", "The sock! The teddy! Granny Pebble's spectacles! You found EVERYTHING. I'd lost hope. Then I found it. In a drawer."]])
		Game.add_glass(40)
		Game.hud.toast("+40 {cur}")
		Game.set_flag("wm_lf_done")
		fumble.important = false
		return
	await Game.say([["Mr. Fumble", "Lost & Found! Well. Lost. The Found bit is up to you, dear."], ["Mr. Fumble", "Missing: one stripy sock (blew onto the rooftops), a teddy bear (dropped down a back alley), and Granny Pebble's spectacles (somewhere up at the very top of the city)."], ["Mr. Fumble", "%d of 3 found so far. Bring them by when you've got them all!" % n]])


# ====================================================================== secrets

func _secrets() -> void:
	var al: Vector3 = city.pol(82.0, 239.0, city.top_y(0))
	_chest(al, "wm_alley_chest", 25, city.yaw_to_cc(al) + PI * 0.5)
	_sign("Gerald was here", city.pol(82.6, 242.0, city.top_y(0) + 1.6), 26, Color("ff9ec4"))
	var rc: Vector3 = sp("roof_chest")
	_chest(rc, "wm_roof_chest", 30, city.yaw_to_cc(rc) + PI * 0.5)
	var kt: Vector3 = sp("kick_top")
	_chest(kt, "wm_kick_chest", 20, city.yaw_to_cc(kt))
	_sign("KICK ALLEY\nbounce wall to wall!\n(or just climb. we won't tell)", sp("kick") + Vector3(0, 3.0, 0) + (city.CC - sp("kick")).normalized() * 3.4, 30, Color("ffd23f"))
	_sign("Rooftop Run ->", sp("roofrun") + Vector3(0, 2.0, 0) + (city.CC - sp("roofrun")).normalized() * 5.0, 30, Color("ffd23f"))


# ====================================================================== per frame

func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Vector3 = cam.global_position if cam else (p.global_position if p else global_position)
	var near := eye.distance_to(wm.to_global(city.CC)) < 160.0
	# bells: ring the hours, swing while ringing
	var m = Game.main
	if m and "time_of_day" in m:
		var hr := int(floor(float(m.get("time_of_day"))))
		if last_hour >= 0 and hr != last_hour and hr >= 7 and hr <= 20:
			bell_swing = 8.0
		last_hour = hr
		# rose window + stained glass glow at night
		var tod: float = m.get("time_of_day")
		var night := 1.0 if (tod < 5.5 or tod > 19.5) else (0.0 if (tod > 7.0 and tod < 18.0) else 0.5)
		glow = lerpf(glow, 1.0 + night * 1.6, 1.0 - exp(-delta * 1.5))
		if glass_mat:
			glass_mat.albedo_color = Color(glow, glow, glow)
	if bell_swing > 0.0:
		bell_swing = maxf(0.0, bell_swing - delta)
		var amp := minf(1.0, bell_swing / 3.0) * 0.55
		for i in bell_parts.size():
			if is_instance_valid(bell_parts[i]):
				(bell_parts[i] as Node3D).rotation.x = sin(t * 3.2 + i * 1.3) * amp
	if not near:
		return
	_hen_tick(delta, p, near)
	# juggler: three balls in a cascade
	if jules and is_instance_valid(jules):
		var hc: Vector3 = jules.position + Vector3(0, 1.9, 0)
		var sd := Vector3(cos(jules.rotation.y), 0, -sin(jules.rotation.y))
		juggle_balls = juggle_balls.filter(func(x): return is_instance_valid(x))
		for i in juggle_balls.size():
			var ph := t * 3.0 * juggle_speed + i * TAU / 3.0
			(juggle_balls[i] as Node3D).position = hc + sd * (cos(ph) * 0.45) + Vector3(0, absf(sin(ph)) * 0.9, 0) + Vector3(sin(jules.rotation.y), 0, cos(jules.rotation.y)) * 0.35
	# the choir bobs while the organ plays
	if choir_t > 0.0:
		choir_t -= delta
		for i in choir.size():
			(choir[i] as Node3D).scale = Vector3(1, 1.0 + absf(sin(t * 6.0 + i)) * 0.08, 1)
	elif choir.size() > 0 and (choir[0] as Node3D).scale.y != 1.0:
		for c in choir:
			(c as Node3D).scale = Vector3.ONE
