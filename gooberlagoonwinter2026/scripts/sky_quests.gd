extends Node3D
## Cloudperch Sky Quests:
##   1. AVIAN AIR TAXI (Admiral Duckworth): Pick up eccentric pop-culture bird passengers
##      who ride behind Wren in Barnaby's Biplane! Fly through the glowing golden drop-off
##      ring (or land gently) at their destination island and watch them parachute down!
##   2. SIR FALCO'S SKY RING STUNT COURSE: 12 giant glowing golden 3D aerial rings weaving
##      around Cloudperch and Windmere's cathedral spire, with Barrel Roll & Loop bonuses!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Story = preload("res://scripts/story.gd")
const Biplane = preload("res://scripts/sky_biplane.gd")
const UI = preload("res://scripts/ui_kit.gd")

const GOLD := Color("ffd23f")
const CYAN := Color("68e6ff")
const CRIMSON := Color("e0453a")

var sky_island: Node3D = null

# --- Air Taxi state ---
const TAXI_FARES := [
	{"name": "Barnaby's Cousin Beagle-Gull", "dest": "Windmere", "cell": Vector2i(2, 2), "alt": 42.0, "pay": 30, "col": Color("ffffff"), "line": "Drop me right above Windmere's cathedral spire! I love the fish pie smell!"},
	{"name": "Disco Toucan Tony", "dest": "Dolphin Disco Isle", "cell": Vector2i(2, 3), "alt": 38.0, "pay": 35, "col": Color("ff5cc8"), "line": "Groovy wings, baby! Take me straight to Dolphin Disco Isle!"},
	{"name": "Pegasus Pigeon", "dest": "Hoofbeat Isle", "cell": Vector2i(3, 4), "alt": 36.0, "pay": 35, "col": Color("88b8ff"), "line": "I promised the horses I'd race 'em! Drop me over Hoofbeat Isle!"},
	{"name": "Sleepy Owl Barnie", "dest": "Lullaby Island", "cell": Vector2i(4, 2), "alt": 38.0, "pay": 40, "col": Color("b896ff"), "line": "*Yawn*... Lullaby Island, please... wake me when we hit the clouds..."},
	{"name": "Penguin Tourist Percy", "dest": "Puddlewick Zoo", "cell": Vector2i(1, 1), "alt": 38.0, "pay": 40, "col": Color("2a3245"), "line": "Visiting my cousins at Puddlewick Zoo! Tally-ho, pilot!"},
]
var taxi_active := false
var taxi_fare := {}
var taxi_dest_pos := Vector3.ZERO
var taxi_beacon: Node3D = null
var taxi_rider: Node3D = null
var chute_riders: Array = []      # [{node, vy, life}]

# --- Sky Ring Stunt Course state ---
var race_active := false
var race_idx := 0
var race_t := 0.0
var race_bonus := 0.0
var race_rings: Array = []        # [Node3D, Vector3 world_pos]

var _hud_layer: CanvasLayer
var _hud_lbl: Label


func _ready() -> void:
	name = "SkyQuests"
	add_to_group("chart_marker")
	_build_hud()


func _exit_tree() -> void:
	if _hud_layer and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()


func chart_markers() -> Array:
	if taxi_active:
		return [{"pos": taxi_dest_pos, "kind": "star", "color": GOLD, "label": "Air Taxi Drop-off: %s" % str(taxi_fare.get("dest", ""))}]
	return []


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 9
	_hud_layer.visible = false
	add_child(_hud_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)
	var pan := PanelContainer.new()
	pan.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.10, 0.22, 0.86), GOLD, 16, 3, 12))
	pan.anchor_left = 0.5
	pan.anchor_right = 0.5
	pan.anchor_top = 0.0
	pan.anchor_bottom = 0.0
	pan.offset_left = -260
	pan.offset_top = 20
	pan.offset_right = 260
	pan.offset_bottom = 70
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pan)
	_hud_lbl = UI.label("", 19, GOLD, 5, UI.font_title())
	_hud_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pan.add_child(_hud_lbl)


# =================================================================== AVIAN AIR TAXI

func talk_duckworth() -> void:
	if taxi_active:
		var ans: int = await Game.ask("Admiral Duckworth", "QUACK! %s is STILL waiting in your back seat to reach %s! Fly through the golden parachute ring above that island!" % [str(taxi_fare["name"]), str(taxi_fare["dest"])], ["Got it, flying now!", "Cancel this fare"])
		if ans == 1:
			_clear_taxi()
			Game.hud.toast("Air Taxi fare cancelled.", 2.2)
		return
	var done_n := int(Game.flags.get("sky_taxi_done", 0))
	var next_fare: Dictionary = TAXI_FARES[done_n % TAXI_FARES.size()]
	Story.start_quest("sky_taxi")
	await Game.say([
		["Admiral Duckworth", "QUACK-BLABBER! Do I LOOK like I want to flap my own wings all the way down to %s?!" % str(next_fare["dest"])],
		["Admiral Duckworth", "We've got a paying VIP bird passenger: %s! Reward: %d {cur}!" % [str(next_fare["name"]), int(next_fare["pay"])]],
	])
	var pick: int = await Game.ask("Avian Air Taxi", "Accept this Air Taxi fare to %s? (Completed: %d)" % [str(next_fare["dest"]), done_n], ["Hop aboard! (Start Air Taxi)", "Maybe later"])
	if pick == 0:
		_start_taxi(next_fare)


func _start_taxi(fare: Dictionary) -> void:
	_clear_taxi()
	taxi_active = true
	taxi_fare = fare
	var c: Vector2i = fare["cell"]
	taxi_dest_pos = Game.cell_center(c.x, c.y) + Vector3(0.0, float(fare["alt"]), 0.0)

	# Build glowing golden drop-off parachute ring & tall sky-beacon column above destination!
	taxi_beacon = Node3D.new()
	taxi_beacon.name = "AirTaxiDropRing"
	taxi_beacon.position = taxi_dest_pos
	Game.main.add_child(taxi_beacon)
	var ring := Toon.add_mesh(taxi_beacon, Toon.torus_mesh(11.0, 12.2), GOLD, Vector3.ZERO, Vector3(90, 0, 0), false)
	ring.material_override = Toon.mat(GOLD, false, 2.0)
	var beam := Toon.cyl(taxi_beacon, 1.4, 2.6, 180.0, GOLD, Vector3(0, 75.0, 0), Vector3.ZERO, false, 12)
	var bm := Toon.mat(GOLD, false, 1.4).duplicate() as StandardMaterial3D
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.86, 0.25, 0.28)
	beam.material_override = bm
	var lbl := Toon.sign_label(taxi_beacon, "DROP-OFF: " + str(fare["dest"]).to_upper(), Vector3(0, 15.0, 0), 54, GOLD)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	# Seat cute goggles-wearing bird passenger in the rear seat of Barnaby's Biplane!
	var pl = Biplane.active_plane()
	if pl != null and is_instance_valid(pl) and pl.get("passenger_slot") != null:
		taxi_rider = _make_passenger_bird(fare["col"])
		(pl.get("passenger_slot") as Node3D).add_child(taxi_rider)
		# Bring plane to Cloudperch Airstrip if it's far away!
		if pl.global_position.distance_to(Game.player.global_position) > 160.0:
			pl.call("summon_to_player", Game.player)
	Game.hud.toast("%s: \"%s\" (Hop in Barnaby's Biplane & fly to the golden ring!)" % [str(fare["name"]), str(fare["line"])], 5.5)


func _make_passenger_bird(col: Color) -> Node3D:
	var n := Node3D.new()
	Toon.ball(n, 0.30, col, Vector3(0, 0.22, 0), Vector3(0.95, 1.05, 0.95))
	Toon.ball(n, 0.22, col, Vector3(0, 0.56, 0.04))
	Toon.cyl(n, 0.0, 0.09, 0.24, Color("ff9f24"), Vector3(0, 0.54, 0.26), Vector3(90, 0, 0), false, 6)
	for sx in [-0.09, 0.09]:
		Toon.cyl(n, 0.06, 0.06, 0.04, GOLD, Vector3(sx, 0.62, 0.21), Vector3(80, 0, 0), false, 8)
		Toon.cyl(n, 0.042, 0.042, 0.045, CYAN, Vector3(sx, 0.62, 0.215), Vector3(80, 0, 0), false, 8)
	return n


func _clear_taxi() -> void:
	taxi_active = false
	if taxi_beacon and is_instance_valid(taxi_beacon):
		taxi_beacon.queue_free()
	taxi_beacon = null
	if taxi_rider and is_instance_valid(taxi_rider):
		taxi_rider.queue_free()
	taxi_rider = null


func _complete_taxi() -> void:
	var pay := int(taxi_fare.get("pay", 30))
	var dest := str(taxi_fare.get("dest", ""))
	var col: Color = taxi_fare.get("col", GOLD)
	var pname := str(taxi_fare.get("name", "Passenger"))
	var drop_at := taxi_dest_pos
	_clear_taxi()

	# Spawn joyful parachuting bird descending with a striped umbrella chute!
	var ch := Node3D.new()
	ch.position = drop_at
	Game.main.add_child(ch)
	ch.add_child(_make_passenger_bird(col))
	Toon.ball(ch, 1.8, CRIMSON, Vector3(0, 2.6, 0), Vector3(1.1, 0.45, 1.1), false)
	Toon.cyl(ch, 0.03, 0.03, 2.0, Color("ffffff"), Vector3(0, 1.6, 0), Vector3.ZERO, false, 4)
	chute_riders.append({"node": ch, "vy": -4.8, "life": 7.5})

	Fx.light_burst(drop_at, GOLD)
	Music.stinger("small")
	Game.add_glass(pay)
	var done_n := int(Game.flags.get("sky_taxi_done", 0)) + 1
	Game.flags["sky_taxi_done"] = done_n
	Game.request_save()
	if done_n >= 3 and not Game.flag("sq_sky_taxi_done"):
		Game.set_flag("biplane_gold_prop")
		Story.finish_quest("sky_taxi")
		if not Game.flag("cos_sky_crown"):
			Game.set_flag("cos_sky_crown")
			Game.flags["cosmetic_worn"] = "sky_crown"
			Story.refresh_hat()
		Game.hud.toast("%s safely parachuted to %s! +%d rubies & CLOUDPERCH SKY CROWN unlocked!" % [pname, dest, pay], 5.5)
	else:
		Game.hud.toast("%s: \"WOOHOO! Five stars!\" Safely delivered to %s! (+%d rubies · %d/3 fares)" % [pname, dest, pay, done_n], 4.5)


# =================================================================== FALCO'S SKY RING COURSE

func talk_falco() -> void:
	if race_active:
		var ans: int = await Game.ask("Sir Falco McCloud", "Course is still live, ace! Want to abort the Sky Ring run?", ["Keep flying!", "End course"])
		if ans == 1:
			_clear_race()
		return
	Story.start_quest("sky_rings")
	var best_s := ""
	if Game.flags.has("sky_rings_best"):
		best_s = " (Best time: %.1f s)" % float(Game.flags["sky_rings_best"])
	await Game.say([
		["Sir Falco McCloud", "Hey Einstein! Think that red biplane can handle my 12-Ring Sky Stunt Course?%s" % best_s],
		["Sir Falco McCloud", "Weave around Cloudperch, dive past Windmere's spire, and DO A BARREL ROLL ({roll}) or LOOP ({jump}) through rings for -3s bonus time!"],
	])
	var pick: int = await Game.ask("Falco's Sky Ring Course", "Ready for aerial launch off Cloudperch Airstrip?", ["Let's fly! (Launch Course)", "Not right now"])
	if pick == 0:
		_start_race()


func _start_race() -> void:
	_clear_race()
	var pl = Biplane.active_plane()
	if pl == null or not is_instance_valid(pl):
		return
	var base := Game.cell_center(2, 2) + Vector3(0.0, 185.0, 0.0)
	# 12 Dramatic 3D Aerial Ring waypoints looping around Cloudperch -> Windmere -> Sky Arch!
	var pts: Array = [
		base + Vector3(-115, 6, 62),
		base + Vector3(-160, -18, -10),
		base + Vector3(-110, -45, -105),
		base + Vector3(0, -82, -135),
		base + Vector3(110, -110, -80),
		base + Vector3(135, -118, 35),
		base + Vector3(65, -95, 125),
		base + Vector3(-45, -62, 130),
		base + Vector3(-115, -22, 95),
		base + Vector3(-85, 22, -45),
		base + Vector3(15, 36, -65),
		base + Vector3(-44, 14, 24),
	]
	for i in pts.size():
		var rp: Vector3 = pts[i]
		var rn := Node3D.new()
		rn.name = "SkyRing_%d" % i
		rn.position = rp
		Game.main.add_child(rn)
		var ring := Toon.add_mesh(rn, Toon.torus_mesh(11.5, 13.0), GOLD if i == 0 else CYAN, Vector3.ZERO, Vector3(90, 0, 0), false)
		ring.material_override = Toon.mat(GOLD if i == 0 else CYAN, false, 2.0)
		var next_p: Vector3 = pts[(i + 1) % pts.size()]
		var dir := (next_p - rp)
		dir.y = 0.0
		if dir.length() > 0.1:
			rn.rotation.y = atan2(dir.x, dir.z)
		rn.visible = (i <= 2)
		race_rings.append([rn, rp, ring])

	race_active = true
	race_idx = 0
	race_t = 0.0
	race_bonus = 0.0

	# Launch player directly into the sky right off Cloudperch Airstrip facing Ring 1!
	var p = Game.player
	if p.get("plane_ref") != pl:
		pl.call("board", p)
	var start_pos := base + Vector3(-76.0, 12.0, 42.0)
	var to0: Vector3 = (pts[0] as Vector3) - start_pos
	pl.global_position = start_pos
	pl.set("heading", atan2(to0.x, to0.z))
	pl.rotation.y = atan2(to0.x, to0.z)
	pl.set("airborne", true)
	pl.set("speed", 42.0)
	pl.set("pitch_ang", 0.0)
	if Game.rig:
		Game.rig.yaw = atan2(to0.x, to0.z) + PI
		Game.rig.snap()
	Game.hud.toast("GO!! Fly through all 12 glowing Sky Rings! Barrel Roll ({roll}) for -3s bonus!", 4.0)


func _clear_race() -> void:
	race_active = false
	for r in race_rings:
		if is_instance_valid(r[0]):
			(r[0] as Node3D).queue_free()
	race_rings.clear()


func _finish_race() -> void:
	var final_t := maxf(1.0, race_t - race_bonus)
	_clear_race()
	var prev_best := float(Game.flags.get("sky_rings_best", 9999.0))
	var is_pb := final_t < prev_best
	if is_pb:
		Game.flags["sky_rings_best"] = final_t
	Music.stinger("fanfare")
	Game.add_glass(50)
	if not Game.flag("sq_sky_rings_done"):
		Story.finish_quest("sky_rings")
	Game.request_save()
	Game.hud.toast("SKY RINGS COMPLETE! %.1fs%s (+50 rubies!)" % [final_t, " ★ NEW RECORD!" if is_pb else ""], 5.0)


# =================================================================== per-frame tick

func _process(delta: float) -> void:
	# Tick parachuting passengers!
	var keep_c: Array = []
	for ch in chute_riders:
		var n: Node3D = ch["node"]
		if not is_instance_valid(n):
			continue
		ch["life"] = float(ch["life"]) - delta
		n.global_position.y += float(ch["vy"]) * delta
		n.rotation.z = sin(Game.now() * 3.0) * 0.14
		if float(ch["life"]) <= 0.0 or n.global_position.y < 2.2:
			Fx.dust(n.global_position, 6, GOLD, 0.35)
			n.queue_free()
		else:
			keep_c.append(ch)
	chute_riders = keep_c

	var p = Game.player
	if p == null or not is_instance_valid(p):
		return

	# Air Taxi arrival check (generous 22 m ring capture OR gentle island landing!)
	if taxi_active:
		if taxi_beacon and is_instance_valid(taxi_beacon):
			taxi_beacon.rotation.y += delta * 1.4
		var d_xy: float = Vector2((p as Node3D).global_position.x - taxi_dest_pos.x, (p as Node3D).global_position.z - taxi_dest_pos.z).length()
		var d_3d: float = (p as Node3D).global_position.distance_to(taxi_dest_pos)
		if d_3d < 22.0 or (d_xy < 65.0 and (p as Node3D).global_position.y < 14.0):
			_complete_taxi()

	# Sky Ring Stunt Course progression check
	if race_active and race_idx < race_rings.size():
		race_t += delta
		var cur: Array = race_rings[race_idx]
		var rp: Vector3 = cur[1]
		(cur[0] as Node3D).rotation.z += delta * 1.6
		if (p as Node3D).global_position.distance_to(rp) < 17.5:
			var pl = p.get("plane_ref")
			var did_stunt: bool = pl != null and str(pl.get("stunt")) != ""
			if did_stunt:
				race_bonus += 3.0
				Game.hud.toast("DO A BARREL ROLL! -3.0s BONUS!", 1.8)
			Fx.light_burst(rp, GOLD)
			Sfx.play("glass", 0.06, 2.0)
			(cur[0] as Node3D).visible = false
			race_idx += 1
			if race_idx >= race_rings.size():
				_finish_race()
			else:
				for k in range(race_idx, mini(race_idx + 3, race_rings.size())):
					var rnode: Node3D = race_rings[k][0]
					var rmesh: MeshInstance3D = race_rings[k][2]
					rnode.visible = true
					rmesh.material_override = Toon.mat(GOLD if k == race_idx else CYAN, false, 2.0)

	# Update top HUD strip when Air Taxi or Sky Ring course is active
	if _hud_layer:
		var show_hud: bool = (taxi_active or race_active) and Game.hud != null and not Game.hud.title_open
		_hud_layer.visible = show_hud
		if show_hud:
			if race_active:
				var net_t := maxf(0.0, race_t - race_bonus)
				_hud_lbl.text = "SKY RINGS  %d / %d   •   %.1fs" % [race_idx, race_rings.size(), net_t]
			elif taxi_active:
				var dist_m := int(round(p.global_position.distance_to(taxi_dest_pos)))
				_hud_lbl.text = "AIR TAXI → %s   •   %d m" % [str(taxi_fare["dest"]).to_upper(), dist_m]
