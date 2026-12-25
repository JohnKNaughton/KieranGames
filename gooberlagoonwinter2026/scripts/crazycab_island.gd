extends Node3D
## CRAZY CABBY ISLE (Cell 2,6 / Chart C7) — SEGA's Crazy Taxi Surprise Knockoff!
## Sun-drenched San Francisco arcade hill-city island with steep jump hills, coastal
## boardwalk, rooftop ramp shortcuts, iconic destination landmarks (The Giant Donut Shop,
## Goober Pizza, Cable Car Depot, Bayside Stadium, Sunset Ferris Pier, Skyline Hotel),
## bright yellow convertible GOOBER CAB #1, a GIANT FLOATING 3D NEON-GREEN DIRECTIONAL
## ARROW hovering over the hood, Crazy Dash, Crazy Drift, Crazy Air bonuses, screaming
## passengers in glowing fare zones, and relentless 184 BPM punk-rock surf energy!

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const NPCScript = preload("res://scripts/npc.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")

const TAXI_YEL := Color("ffd60a")
const ASPHALT := Color("3b404e")
const SIDEWALK := Color("e4dccb")
const GREEN_ARROW := Color("24ff5a")
const RED_SIGN := Color("f0323c")
const PINK_FROST := Color("ff74c6")
const CYAN_GLASS := Color("56d8ff")
const SAND := Color("f4dd9e")

var _world
var bd_npc
var active := false
var hides_hud := false

# Cab physics state
var cab_node: Node3D
var cab_arrow: Node3D           # Iconic GIANT floating neon-green 3D arrow!
var cab_passenger_vis: Node3D
var cab_pos := Vector3(0, 2.35, 52.0)
var cab_vel := Vector3.ZERO
var cab_yaw := PI               # facing North (-Z into downtown!)
var cab_speed := 0.0
var cab_ground := true
var cab_air_t := 0.0
var cab_drift := 0.0
var cab_dash_t := 0.0
var cab_wheel_spin := 0.0

# Crazy Taxi Fare Loop
var destinations: Array = []    # [{name, pos: Vector3 local, col: Color}]
var passengers: Array = []      # [{node, ring, pos, tier_col, dest_idx, fare, active}]
var cur_pax := -1               # index in passengers (-1 = cruising for fare!)
var cur_dest := -1
var dest_beacon: Node3D
var clock_left := 60.0
var cash_total := 0
var fares_done := 0
var combo_cash := 0
var banner_txt := ""
var banner_col := GREEN_ARROW
var banner_t := 0.0
var t := 0.0

# HUD & Audio
var _hud: CanvasLayer
var _hud_ctrl: Control
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}


class CabInteract extends Node3D:
	var prompt_text := "Drive Goober Cab #1!"
	var interact_radius := 5.8
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Drive")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.pik == null and p.get("plane_ref") == null and p.get("vehicle_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()


func build_steps(w) -> Array:
	_world = w
	name = "CrazyCabbyIsle"
	return [_b_city_base, _b_landmarks_and_hills, _b_cab_and_fares]


func build(w) -> void:
	for c in build_steps(w):
		(c as Callable).call()


func _b_city_base() -> void:
	Music.register_theme("crazycab", song(), "crazycab", 155.0, true)
	# Wide sunny SF coastal city island + harbor dock (+Z)
	Toon.land(self, 96.0, 92.0, -5.0, 1.0, SAND)
	Toon.land(self, 84.0, 80.0, 1.0, 2.2, SIDEWALK)
	# Wide coastal loop highway & downtown cross streets!
	Toon.box(self, Vector3(144.0, 0.14, 18.0), ASPHALT, Vector3(0, 2.26, 46.0), Vector3.ZERO, false)
	Toon.box(self, Vector3(144.0, 0.14, 18.0), ASPHALT, Vector3(0, 2.26, -46.0), Vector3.ZERO, false)
	Toon.box(self, Vector3(18.0, 0.14, 144.0), ASPHALT, Vector3(-52.0, 2.26, 0.0), Vector3.ZERO, false)
	Toon.box(self, Vector3(18.0, 0.14, 144.0), ASPHALT, Vector3(52.0, 2.26, 0.0), Vector3.ZERO, false)
	Toon.box(self, Vector3(16.0, 0.14, 112.0), ASPHALT, Vector3(0.0, 2.26, 0.0), Vector3.ZERO, false)
	Toon.box(self, Vector3(112.0, 0.14, 16.0), ASPHALT, Vector3(0.0, 2.26, 0.0), Vector3.ZERO, false)

	var dock := Node3D.new()
	dock.position = Vector3(0, 1.1, 88.0)
	add_child(dock)
	Toon.solid_box(dock, Vector3(7.5, 0.5, 22.0), Color("8c5e34"), Vector3(0, 0.0, 6.0))
	Toon.ramp(self, Vector3(0, 1.2, 86.0), Vector3(0, 2.2, 74.0), 7.2, SIDEWALK)

	# Iconic Crazy Taxi Welcome Arch!
	var arch := Node3D.new()
	arch.position = Vector3(0, 2.2, 66.0)
	add_child(arch)
	for sx in [-5.2, 5.2]:
		Toon.cyl(arch, 0.35, 0.35, 7.6, TAXI_YEL, Vector3(sx, 3.8, 0))
	Toon.box(arch, Vector3(11.6, 1.5, 0.6), Color("181d2b"), Vector3(0, 6.8, 0))
	Toon.sign_label(arch, "CRAZY CABBY ISLE • MAKE CRAZY MONEY!", Vector3(0, 6.8, 0.4), 38, TAXI_YEL)


func _b_landmarks_and_hills() -> void:
	var g := 2.2
	# --- ICONIC STEEP SAN FRANCISCO JUMP HILLS & SKY RAMPS! ---
	# Central SF Cable-Car Jump Hill (launch 30m over downtown!)
	Toon.ramp(self, Vector3(0, g, 24.0), Vector3(0, g + 7.5, 8.0), 13.5, ASPHALT)
	Toon.ramp(self, Vector3(0, g, -24.0), Vector3(0, g + 7.5, -8.0), 13.5, ASPHALT)
	Toon.solid_box(self, Vector3(13.5, 7.5, 16.5), SIDEWALK, Vector3(0, g + 3.75, 0.0))
	# Twin Coastal Kicker Ramps (East & West boulevards!)
	Toon.ramp(self, Vector3(-52.0, g, 16.0), Vector3(-52.0, g + 5.2, 4.0), 13.0, TAXI_YEL)
	Toon.ramp(self, Vector3(52.0, g, -16.0), Vector3(52.0, g + 5.2, -4.0), 13.0, TAXI_YEL)

	# --- 6 ICONIC CRAZY TAXI DESTINATION LANDMARKS! ---
	var b := GM.begin()
	# 1) THE GIANT DONUT SHOP (NW — colossal pink-frosted donut on the roof!)
	var d1 := Vector3(-30, g, -26)
	GM.add(b, Toon.box_mesh(Vector3(14, 7.5, 12)), GM.xf(d1 + Vector3(0, 3.75, 0)), Color("fff2e0"))
	GM.add(b, Toon.torus_mesh(3.2, 4.8), GM.xf(d1 + Vector3(0, 11.2, 0), Vector3(90, 0, 0)), PINK_FROST)
	destinations.append({"name": "THE GIANT DONUT SHOP", "pos": Vector3(-30, g, -14), "col": PINK_FROST})
	Toon.sign_label(self, "GIANT DONUT SHOP", d1 + Vector3(0, 16.8, 0), 42, PINK_FROST)

	# 2) GOOBER PIZZA PALACE (NE)
	var d2 := Vector3(30, g, -26)
	GM.add(b, Toon.box_mesh(Vector3(14, 8.0, 12)), GM.xf(d2 + Vector3(0, 4.0, 0)), Color("f6e4c8"))
	GM.add(b, Toon.cyl_mesh(0.6, 9.2, 3.8, 4), GM.xf(d2 + Vector3(0, 9.8, 0), Vector3(0, 45, 0)), RED_SIGN)
	destinations.append({"name": "GOOBER PIZZA PALACE", "pos": Vector3(30, g, -14), "col": RED_SIGN})
	Toon.sign_label(self, "GOOBER PIZZA!", d2 + Vector3(0, 13.4, 0), 42, RED_SIGN)

	# 3) BAYSIDE STADIUM (North Waterfront)
	var d3 := Vector3(0, g, -66)
	GM.add(b, Toon.cyl_mesh(13.0, 14.5, 9.5, 16), GM.xf(d3 + Vector3(0, 4.75, 0)), Color("dce6f2"))
	GM.add(b, Toon.torus_mesh(11.5, 13.5), GM.xf(d3 + Vector3(0, 9.6, 0)), CYAN_GLASS)
	destinations.append({"name": "BAYSIDE STADIUM", "pos": Vector3(0, g, -48), "col": CYAN_GLASS})
	Toon.sign_label(self, "BAYSIDE STADIUM", d3 + Vector3(0, 12.2, 0), 44, CYAN_GLASS)

	# 4) SUNSET FERRIS PIER (West Bay)
	var d4 := Vector3(-68, g, 26)
	GM.add(b, Toon.box_mesh(Vector3(10, 6.5, 14)), GM.xf(d4 + Vector3(0, 3.25, 0)), Color("ff9e52"))
	GM.add(b, Toon.torus_mesh(5.8, 6.8), GM.xf(d4 + Vector3(0, 12.5, 0), Vector3(90, 90, 0)), TAXI_YEL)
	destinations.append({"name": "SUNSET FERRIS PIER", "pos": Vector3(-52, g, 26), "col": TAXI_YEL})
	Toon.sign_label(self, "SUNSET FERRIS PIER", d4 + Vector3(0, 20.5, 0), 40, TAXI_YEL)

	# 5) SKYLINE HOTEL TOWER (East Downtown)
	var d5 := Vector3(68, g, 24)
	GM.add(b, Toon.box_mesh(Vector3(12, 22.0, 12)), GM.xf(d5 + Vector3(0, 11.0, 0)), CYAN_GLASS)
	GM.add(b, Toon.box_mesh(Vector3(12.5, 1.4, 12.5)), GM.xf(d5 + Vector3(0, 22.4, 0)), TAXI_YEL)
	destinations.append({"name": "SKYLINE HOTEL", "pos": Vector3(52, g, 24), "col": Color("80f0ff")})
	Toon.sign_label(self, "SKYLINE HOTEL", d5 + Vector3(0, 24.8, 0), 40, Color("80f0ff"))

	# 6) CABLE CAR DEPOT (SE Plaza)
	var d6 := Vector3(28, g, 26)
	GM.add(b, Toon.box_mesh(Vector3(14, 8.2, 12)), GM.xf(d6 + Vector3(0, 4.1, 0)), Color("c24538"))
	GM.add(b, Toon.box_mesh(Vector3(14.8, 1.2, 12.8)), GM.xf(d6 + Vector3(0, 8.6, 0)), TAXI_YEL)
	destinations.append({"name": "CABLE CAR DEPOT", "pos": Vector3(28, g, 42), "col": GREEN_ARROW})
	Toon.sign_label(self, "CABLE CAR DEPOT", d6 + Vector3(0, 10.6, 0), 40, GREEN_ARROW)

	var cmi := MeshInstance3D.new()
	cmi.mesh = GM.commit(b)
	cmi.material_override = GM.vmat(true)
	add_child(cmi)

	# Solid building colliders so the cab bounces cleanly off shops!
	var bbody := StaticBody3D.new()
	bbody.name = "CityBuildingColliders"
	add_child(bbody)
	for bc in [[d1, Vector3(14, 9, 12)], [d2, Vector3(14, 9, 12)], [d3, Vector3(24, 10, 24)], [d4, Vector3(10, 8, 14)], [d5, Vector3(12, 22, 12)], [d6, Vector3(14, 9, 12)]]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bc[1]
		cs.shape = sh
		cs.position = (bc[0] as Vector3) + Vector3(0, (bc[1] as Vector3).y * 0.5, 0)
		bbody.add_child(cs)


func _b_cab_and_fares() -> void:
	var g := 2.2
	# --- BRIGHT YELLOW CONVERTIBLE GOOBER CAB #1! ---
	cab_node = Node3D.new()
	cab_node.name = "GooberCab1"
	cab_node.position = cab_pos
	cab_node.rotation.y = cab_yaw
	add_child(cab_node)

	var cb := GM.begin()
	# Classic 1960s muscle-cab silhouette (facing +Z)
	GM.add(cb, Toon.box_mesh(Vector3(2.35, 0.85, 5.1)), GM.xf(Vector3(0, 0.72, 0)), TAXI_YEL)
	# Iconic black-and-white checkered taxi side stripes!
	for sx in [-1.19, 1.19]:
		for k in 5:
			var col := Color("141822") if k % 2 == 0 else Color.WHITE
			GM.add(cb, Toon.box_mesh(Vector3(0.06, 0.24, 0.65)), GM.xf(Vector3(sx, 0.84, -1.3 + float(k) * 0.65)), col)
	# Chrome bumpers, headlights, twin red tailfins, windshield & glowing TAXI roof bar!
	GM.add(cb, Toon.box_mesh(Vector3(2.45, 0.25, 0.35)), GM.xf(Vector3(0, 0.52, 2.60)), Color("dce6f2"))
	GM.add(cb, Toon.box_mesh(Vector3(2.45, 0.25, 0.35)), GM.xf(Vector3(0, 0.52, -2.60)), Color("dce6f2"))
	GM.add(cb, Toon.box_mesh(Vector3(2.05, 0.52, 0.14)), GM.xf(Vector3(0, 1.38, 0.92), Vector3(-24, 0, 0)), CYAN_GLASS)
	for sx in [-0.92, 0.92]:
		GM.add(cb, Toon.sphere_mesh(0.22, -1.0, 8, 6), GM.xf(Vector3(sx, 0.82, 2.55)), Color("fff9c4"))
		GM.add(cb, Toon.box_mesh(Vector3(0.22, 0.52, 1.25)), GM.xf(Vector3(sx * 1.1, 1.25, -1.95)), TAXI_YEL)
		GM.add(cb, Toon.sphere_mesh(0.18, -1.0, 6, 4), GM.xf(Vector3(sx, 0.84, -2.56)), RED_SIGN)
		# Chunky rubber tires with golden hubcaps!
		for sz in [-1.55, 1.55]:
			GM.add(cb, Toon.cyl_mesh(0.46, 0.46, 0.34, 12), GM.xf(Vector3(sx * 1.22, 0.46, sz), Vector3(0, 0, 90)), Color("1f222c"))
			GM.add(cb, Toon.cyl_mesh(0.24, 0.24, 0.38, 10), GM.xf(Vector3(sx * 1.22, 0.46, sz), Vector3(0, 0, 90)), TAXI_YEL)
	var cab_mi := MeshInstance3D.new()
	cab_mi.mesh = GM.commit(cb)
	cab_mi.material_override = GM.vmat(true)
	cab_node.add_child(cab_mi)

	# Excited bouncing backseat passenger figure (visible during active fares!)
	cab_passenger_vis = Node3D.new()
	cab_passenger_vis.position = Vector3(0, 1.25, -0.85)
	cab_passenger_vis.visible = false
	cab_node.add_child(cab_passenger_vis)
	Toon.ball(cab_passenger_vis, 0.36, PINK_FROST, Vector3(0, 0.55, 0), Vector3.ONE, false)
	Toon.cyl(cab_passenger_vis, 0.32, 0.38, 0.65, CYAN_GLASS, Vector3(0, 0.15, 0), Vector3.ZERO, false, 8)

	# ICONIC GIANT FLOATING NEON-GREEN 3D DIRECTIONAL ARROW hovering over Goober Cab #1!
	cab_arrow = Node3D.new()
	cab_arrow.position = Vector3(0, 4.4, 0)
	cab_arrow.visible = false
	cab_node.add_child(cab_arrow)
	var a_shaft := Toon.box(cab_arrow, Vector3(0.75, 0.38, 2.2), GREEN_ARROW, Vector3(0, 0, -0.6), Vector3.ZERO, false)
	a_shaft.material_override = Toon.mat(GREEN_ARROW, true, 1.8)
	var a_tip := Toon.cyl(cab_arrow, 0.02, 1.35, 1.85, GREEN_ARROW, Vector3(0, 0, 1.25), Vector3(90, 0, 0), false, 4)
	a_tip.material_override = Toon.mat(GREEN_ARROW, true, 1.8)

	var trig := CabInteract.new()
	trig.position = Vector3(0, 1.2, 0)
	trig.prompt_text = "Drive Goober Cab #1!"
	trig.interact_radius = 6.2
	trig.on_use = func() -> void:
		if not active and Game.player and is_instance_valid(Game.player):
			_enter_cab(Game.player)
	cab_node.add_child(trig)

	# Glowing Checkered Destination Drop-Zone Beacon!
	dest_beacon = Node3D.new()
	dest_beacon.visible = false
	add_child(dest_beacon)
	var dr := Toon.add_mesh(dest_beacon, Toon.torus_mesh(5.8, 6.4), GREEN_ARROW, Vector3(0, 0.35, 0), Vector3.ZERO, false)
	dr.material_override = Toon.mat(GREEN_ARROW, false, 2.5)
	var dcol := Toon.cyl(dest_beacon, 5.8, 5.8, 26.0, GREEN_ARROW, Vector3(0, 13.0, 0), Vector3.ZERO, false, 16)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.16, 1.0, 0.42, 0.24)
	dcol.material_override = dm

	# 6 Waving Passengers waiting in glowing GREEN / YELLOW / RED fare circles around town!
	var pax_spots := [
		[Vector3(-22, g, 42), GREEN_ARROW, 2, 550],
		[Vector3(24, g, 42), TAXI_YEL, 0, 420],
		[Vector3(-48, g, -18), GREEN_ARROW, 4, 620],
		[Vector3(48, g, -18), RED_SIGN, 5, 340],
		[Vector3(-18, g, -42), TAXI_YEL, 3, 480],
		[Vector3(18, g, -42), GREEN_ARROW, 1, 560],
	]
	for ps in pax_spots:
		var pn := Node3D.new()
		pn.position = ps[0]
		add_child(pn)
		var ring := Toon.add_mesh(pn, Toon.torus_mesh(3.6, 4.1), ps[1], Vector3(0, 0.22, 0), Vector3.ZERO, false)
		ring.material_override = Toon.mat(ps[1], false, 2.2)
		Toon.cyl(pn, 0.34, 0.38, 1.15, ps[1], Vector3(0, 0.6, 0), Vector3.ZERO, false, 8)
		Toon.ball(pn, 0.36, Color("ffe0bd"), Vector3(0, 1.5, 0), Vector3.ONE, false)
		Toon.sign_label(pn, "$%d FARE!" % int(ps[3]), Vector3(0, 2.7, 0), 34, ps[1])
		passengers.append({"node": pn, "ring": ring, "pos": ps[0], "col": ps[1], "dest": int(ps[2]), "fare": int(ps[3]), "active": true})

	bd_npc = NPCScript.new()
	bd_npc.npc_name = "B.D. Goober"
	bd_npc.position = Vector3(-10.0, g, 56.0)
	bd_npc.look = {"species": "human", "hat": "cap", "shirt": Color("ff6e42"), "pants": Color("2a4d8f")}
	bd_npc.on_talk = func() -> void:
		await Game.say([
			["B.D. Goober", "HEY HEY HEY! Come on over, have some fun with CRAZY CABBY!"],
			["B.D. Goober", "Hop into Goober Cab #1 ({interact})! Pull into any glowing GREEN/YELLOW/RED passenger ring, follow the GIANT GREEN ARROW, and slam the brakes in the drop-zone!"],
			["B.D. Goober", "Hold {sprint} for CRAZY DASH, {roll} for CRAZY DRIFT, and launch off the hills for CRAZY AIR bonuses! Deliver 3 fares or hit $2,500 for your Crazy License!"],
		])
	add_child(bd_npc)

	_build_hud()
	_build_audio()


# =================================================================== Enter / Exit & Crazy Taxi Arcade Driving

func _process(delta: float) -> void:
	t += delta
	banner_t = maxf(0.0, banner_t - delta)
	# Waving animation on waiting passengers!
	for i in passengers.size():
		var px: Dictionary = passengers[i]
		if bool(px["active"]) and is_instance_valid(px["node"]):
			(px["node"] as Node3D).position.y = (px["pos"] as Vector3).y + absf(sin(t * 5.2 + float(i))) * 0.45
	if dest_beacon and dest_beacon.visible:
		dest_beacon.rotation.y = t * 1.8


func _enter_cab(p) -> void:
	active = true
	hides_hud = true
	p.pik = self
	if Game.rig:
		Game.rig.pik = self
	p.shape.disabled = true
	p.velocity = Vector3.ZERO
	cab_arrow.visible = true
	clock_left = 65.0
	cash_total = 0
	fares_done = 0
	combo_cash = 0
	cur_pax = -1
	cur_dest = -1
	dest_beacon.visible = false
	for px in passengers:
		px["active"] = true
		if is_instance_valid(px["node"]):
			px["node"].visible = true
	banner_txt = "HEY HEY HEY! TIME TO MAKE SOME CRAZY MONEY!"
	banner_col = TAXI_YEL
	banner_t = 3.0
	_play_sfx("horn")
	if _hud:
		_hud.visible = true
	if Game.hud:
		Game.hud.set_prompt("")


func leave() -> void:
	if not active:
		return
	active = false
	hides_hud = false
	cab_arrow.visible = false
	dest_beacon.visible = false
	cab_passenger_vis.visible = false
	var p = Game.player
	if p and is_instance_valid(p):
		if p.pik == self:
			p.pik = null
		p.shape.disabled = false
		p.global_position = to_global(cab_pos + Vector3(-3.5, 0.8, 0))
		p.velocity = Vector3.ZERO
	if Game.rig and Game.rig.pik == self:
		Game.rig.pik = null
	if _hud:
		_hud.visible = false


func mouse_reach(_dy: float) -> void:
	pass


func hint_items() -> Array:
	return []


func drive(p, delta: float) -> void:
	if not active:
		return
	if Game.hud and (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active):
		return

	if Game.pressed("cancel"):
		leave()
		return

	# Countdown clock!
	clock_left = maxf(0.0, clock_left - delta)
	if clock_left <= 0.0:
		var cls := "CRAZY LICENSE!" if cash_total >= 2500 else ("CLASS A" if cash_total >= 1500 else "CLASS B")
		if Game.hud:
			Game.hud.toast("TIME'S UP! Earned $%d (%s) across %d fares!" % [cash_total, cls, fares_done], 4.5)
		leave()
		return

	var steer := Input.get_axis("move_right", "move_left")
	var gas := -Input.get_axis("move_forward", "move_back")
	var dashing := Input.is_action_pressed("sprint")
	var drifting := Input.is_action_pressed("roll")

	if dashing and cab_dash_t <= 0.0 and gas > 0.1:
		cab_dash_t = 0.75
		_play_sfx("dash")
		Fx.sparks(to_global(cab_pos), Color("ff922b"), 8)
	cab_dash_t = maxf(0.0, cab_dash_t - delta)

	var max_spd := 42.0 if (dashing or cab_dash_t > 0.0) else 29.5
	if gas > 0.08:
		cab_speed = move_toward(cab_speed, max_spd * gas, delta * (48.0 if dashing else 28.0))
	elif gas < -0.08:
		cab_speed = move_toward(cab_speed, -14.0, delta * 36.0)
	else:
		cab_speed = move_toward(cab_speed, 0.0, delta * 18.0)

	var turn_k := (3.1 if drifting else 2.2) * (1.0 if cab_speed >= -0.5 else -1.0)
	if absf(cab_speed) > 1.2:
		cab_yaw = wrapf(cab_yaw + steer * turn_k * delta, -PI, PI)
	cab_drift = lerpf(cab_drift, steer * (0.34 if drifting else 0.0), 1.0 - exp(-9.0 * delta))

	var fwd := Vector3(sin(cab_yaw), 0.0, cos(cab_yaw))
	var want_h := fwd * cab_speed
	cab_vel.x = lerpf(cab_vel.x, want_h.x, 1.0 - exp(-(4.2 if drifting else 10.5) * delta))
	cab_vel.z = lerpf(cab_vel.z, want_h.z, 1.0 - exp(-(4.2 if drifting else 10.5) * delta))

	# Crazy Hop!
	if cab_ground and Game.pressed("jump"):
		cab_vel.y = 11.5
		cab_ground = false
		_play_sfx("horn")
	if not cab_ground:
		cab_vel.y -= 28.0 * delta
		cab_air_t += delta

	var next_p := cab_pos + cab_vel * delta
	# Keep inside the coastal highway perimeter (elastic guardrail bounce!)
	var h2 := Vector2(next_p.x, next_p.z)
	if h2.length() > 78.0:
		var n2 := -h2.normalized()
		h2 = h2.normalized() * 77.5
		next_p.x = h2.x
		next_p.z = h2.y
		var rv := Vector2(cab_vel.x, cab_vel.z).bounce(n2) * 0.72
		cab_vel.x = rv.x
		cab_vel.z = rv.y
		cab_speed *= 0.65

	# Raycast road/ramp elevation for MASSIVE SF HILL JUMPS!
	var fy := _sample_road_y(next_p)
	if next_p.y <= fy + 0.14 and cab_vel.y <= 0.0:
		if not cab_ground and cab_air_t >= 0.65:
			var air_bonus := int(cab_air_t * 140.0)
			cash_total += air_bonus
			combo_cash += air_bonus
			banner_txt = "CRAZY AIR! +$%d!" % air_bonus
			banner_col = CYAN_GLASS
			banner_t = 1.6
			_play_sfx("cash")
		next_p.y = fy
		cab_vel.y = 0.0
		cab_ground = true
		cab_air_t = 0.0
	elif cab_ground and fy - cab_pos.y > 0.14 and cab_speed > 18.0:
		# Launch off steep SF ramp crests!
		next_p.y = fy
		if fy > 6.8:
			cab_ground = false
			cab_vel.y = clampf(cab_speed * 0.44, 11.0, 19.5)
	elif cab_ground and next_p.y > fy + 1.2:
		cab_ground = false
	elif cab_ground:
		next_p.y = fy
	cab_pos = next_p

	# Position cab, Wren in driver's seat, and swivel the GIANT GREEN 3D ARROW!
	cab_node.position = cab_pos
	cab_node.rotation = Vector3(-clampf(cab_vel.y * 0.03, -0.35, 0.35), cab_yaw + cab_drift, -steer * 0.09)
	p.global_position = cab_node.to_global(Vector3(0.38, 0.54, -0.05))
	p.model.rotation = Vector3(0, cab_yaw, 0)
	if drifting and cab_ground and absf(cab_speed) > 12.0 and randf() < 0.4:
		Fx.dust(to_global(cab_pos), 1, Color("eef2f8"), 0.55)

	_update_fares_and_arrow()
	if _hud_ctrl:
		_hud_ctrl.queue_redraw()


func _sample_road_y(lp: Vector3) -> float:
	var w3 := get_world_3d()
	if w3 == null:
		return 2.2
	var wp := to_global(lp)
	var q := PhysicsRayQueryParameters3D.create(wp + Vector3(0, 6.0, 0), wp + Vector3(0, -14.0, 0), 1)
	var h := w3.direct_space_state.intersect_ray(q)
	if h.is_empty():
		return 2.2
	return maxf(2.2, to_local(h["position"]).y)


func _update_fares_and_arrow() -> void:
	var target_p := Vector3.ZERO
	if cur_pax < 0:
		# Find nearest waiting passenger and point GIANT GREEN ARROW at them!
		var best_d := INF
		for i in passengers.size():
			var px: Dictionary = passengers[i]
			if not bool(px["active"]):
				continue
			var d := cab_pos.distance_to(px["pos"])
			if d < best_d:
				best_d = d
				target_p = px["pos"]
			# Pick up passenger when rolling into their glowing circle!
			if d < 5.6 and absf(cab_speed) < 22.0:
				cur_pax = i
				cur_dest = int(px["dest"])
				px["active"] = false
				if is_instance_valid(px["node"]):
					px["node"].visible = false
				cab_passenger_vis.visible = true
				var dest: Dictionary = destinations[cur_dest]
				dest_beacon.position = dest["pos"]
				dest_beacon.visible = true
				banner_txt = "TAKE ME TO %s!" % str(dest["name"])
				banner_col = GREEN_ARROW
				banner_t = 2.6
				_play_sfx("pickup")
				break
	else:
		var dest: Dictionary = destinations[cur_dest]
		target_p = dest["pos"]
		if cab_pos.distance_to(target_p) < 7.8 and absf(cab_speed) < 20.0:
			# FARE DELIVERED!!
			var px: Dictionary = passengers[cur_pax]
			var earned := int(px["fare"]) + int(clock_left * 4.0)
			cash_total += earned
			fares_done += 1
			clock_left = minf(85.0, clock_left + 14.0)
			banner_txt = "FARE DELIVERED! +$%d (+14s!)" % earned
			banner_col = TAXI_YEL
			banner_t = 2.6
			_play_sfx("cash")
			Fx.sparks(to_global(target_p + Vector3(0, 2.0, 0)), TAXI_YEL, 18)
			# Respawn a random passenger so the Crazy Taxi hustle never stops!
			px["active"] = true
			px["dest"] = (cur_dest + 1 + randi() % (destinations.size() - 1)) % destinations.size()
			if is_instance_valid(px["node"]):
				px["node"].visible = true
			cur_pax = -1
			cur_dest = -1
			dest_beacon.visible = false
			cab_passenger_vis.visible = false
			if fares_done >= 3 and not Game.flag("ct_3fares"):
				Game.set_flag("ct_3fares")
				Game.add_glass(60)
				if Game.hud:
					Game.hud.toast("3 CRAZY FARES DELIVERED! (+60 rubies!)", 3.8)
			if cash_total >= 2500 and not Game.flag("ct_license"):
				Game.set_flag("ct_license")
				Game.add_glass(90)
				if Game.hud:
					Game.hud.toast("CRAZY LICENSE EARNED ($%d)! (+90 rubies!)" % cash_total, 4.2)

	# Swivel the GIANT FLOATING GREEN 3D ARROW straight toward the active target!
	var to_t := target_p - cab_pos
	to_t.y = 0.0
	if to_t.length_squared() > 0.25:
		var world_ang := atan2(to_t.x, to_t.z)
		cab_arrow.rotation.y = wrapf(world_ang - cab_node.rotation.y, -PI, PI)
	cab_arrow.position.y = 4.4 + sin(t * 6.0) * 0.35


func cam_overlay(rig, delta: float) -> void:
	if not active:
		return
	var target_yaw := cab_yaw + PI
	rig.yaw = lerp_angle(rig.yaw, target_yaw, 1.0 - exp(-6.5 * delta))
	var wp := to_global(cab_pos)
	var behind := Vector3(sin(rig.yaw), 0, cos(rig.yaw))
	var want := wp + behind * (10.5 + clampf(absf(cab_speed) * 0.08, 0.0, 3.0)) + Vector3(0, 4.5, 0)
	rig.cam.global_position = rig.cam.global_position.lerp(want, 1.0 - exp(-11.0 * delta))
	rig.cam.look_at(wp + Vector3(0, 2.2, 0), Vector3.UP)
	rig.cam.fov = lerpf(rig.cam.fov, 86.0 if cab_dash_t > 0.0 else 76.0, 1.0 - exp(-7.0 * delta))


# =================================================================== Crazy Taxi Arcade HUD & 184 BPM Punk Surf Music

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 19
	_hud.visible = false
	add_child(_hud)
	_hud_ctrl = Control.new()
	_hud_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_ctrl.draw.connect(_draw_hud)
	_hud.add_child(_hud_ctrl)


func _draw_hud() -> void:
	var c := _hud_ctrl
	var sz := c.size
	var f := UI.font_title()
	var fb := UI.font()

	# Top-center GIANT ARCADE TIMER!
	var tcol := RED_SIGN if clock_left < 12.0 else TAXI_YEL
	UI.draw_text(c, f, Vector2(0, 58), "%02d" % int(ceil(clock_left)), 54, tcol, 8, HORIZONTAL_ALIGNMENT_CENTER, sz.x)

	# Top-left EARNINGS & LICENSE PROGRESS!
	UI.draw_rr(c, Rect2(22, 18, 290, 96), Color(0.08, 0.10, 0.18, 0.88), 12.0)
	UI.draw_text(c, f, Vector2(38, 56), "$%d" % cash_total, 36, GREEN_ARROW, 5)
	UI.draw_text(c, fb, Vector2(38, 92), "Fares: %d   •   Goal: $2,500" % fares_done, 18, TAXI_YEL, 3)

	# Top-right ACTIVE DESTINATION CARD
	if cur_dest >= 0:
		var dnm := str(destinations[cur_dest]["name"])
		UI.draw_rr(c, Rect2(sz.x - 350, 18, 328, 72), Color(0.08, 0.10, 0.18, 0.88), 12.0)
		UI.draw_text(c, fb, Vector2(sz.x - 334, 46), "DESTINATION:", 15, GREEN_ARROW, 3)
		UI.draw_text(c, f, Vector2(sz.x - 334, 76), dnm, 22, Color.WHITE, 4)

	# Big Arcade Callout Banner!
	if banner_t > 0.0 and banner_txt != "":
		UI.draw_text(c, f, Vector2(0, 128), banner_txt, 34, banner_col, 7, HORIZONTAL_ALIGNMENT_CENTER, sz.x)

	var hint := Game.fmt("Drive: WASD/Stick  •  {sprint}: CRAZY DASH!  •  {roll}: CRAZY DRIFT!  •  {jump}: Hop  •  {cancel}: Exit Cab")
	UI.draw_text(c, fb, Vector2(0, sz.y - 24), hint, 16, Color.WHITE, 4, HORIZONTAL_ALIGNMENT_CENTER, sz.x)


func _build_audio() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_sfx.volume_db = -6.0
	add_child(_sfx)
	var mk := preload("res://scripts/ghibli_seaplane.gd")
	_wavs["horn"] = mk._make_tone_sweep(0.22, 420.0, 440.0, 0.42, false)
	_wavs["dash"] = mk._make_tone_sweep(0.28, 220.0, 780.0, 0.45, true)
	_wavs["pickup"] = mk._make_tone_sweep(0.24, 520.0, 980.0, 0.42, false)
	_wavs["cash"] = mk._make_tone_sweep(0.32, 660.0, 1320.0, 0.48, false)


func _play_sfx(nm: String) -> void:
	if _sfx and _wavs.has(nm):
		_sfx.stream = _wavs[nm]
		_sfx.pitch_scale = randf_range(0.95, 1.07)
		_sfx.play()


## Relentless 184 BPM Skate-Punk Surf Rush ("All I Want" Offspring Crazy Taxi vibe!)
static func song() -> Dictionary:
	var R := "A5:0.5 A5:0.5 G5:0.5 A5:0.5 C6:1 A5:1 | G5:0.5 G5:0.5 F5:0.5 G5:0.5 A5:1 G5:1 | F5:0.5 F5:0.5 E5:0.5 F5:0.5 G5:1 F5:1 | E5:1.5 G5:0.5 A5:2"
	return {
		"bpm": 184, "bpb": 4, "echo": 0.08,
		"chords": "Am G F E | Am G F G",
		"parts": [
			{"inst": "guitar", "vol": 0.50, "pan": -0.35, "notes": R + " " + R},
			{"inst": "brass", "vol": 0.34, "pan": 0.35, "notes": "-:16 " + R},
			{"inst": "bass", "vol": 0.52, "seq": "0:0.5 0:0.5 0:0.5 0:0.5 0:0.5 0:0.5 2:0.5 3:0.5", "low": 33},
			{"kit": "k.x.kkx.", "step": 0.5, "vol": 0.46},
			{"kit": "cccccccc", "step": 0.5, "vol": 0.14},
		],
	}
