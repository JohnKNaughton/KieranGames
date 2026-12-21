extends Node3D
## BATTLE ZONE CARRIER FLOTILLA: A cartoon Honking Armada flotilla of 3 giant
## Enemy Aircraft Carriers + 2 armored Escort Blimps north-east of Fort Turtlebury
## (cell 2,0). Fly in with Barnaby's WW1 Biplane and blast all 11 glowing aerial
## targets (radar towers, flak batteries, engine stacks & blimps) while dodging
## colorful cartoon flak puffs! Defeated carriers pop giant fireworks & raise
## white surrender flags!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Story = preload("res://scripts/story.gd")
const UI = preload("res://scripts/ui_kit.gd")

const PLUM := Color("6d2c7a")
const STEEL := Color("4d5669")
const DECK := Color("333947")
const GOLD := Color("ffd23f")
const RED := Color("ff4747")
const CREAM := Color("faf2df")

var carriers: Array = []          # [{root, name, targets, flag, cleared, base_pos, phase}]
var blimps: Array = []            # [{root, target, center, radius, height, spd, phase}]
var all_targets: Array = []       # FlotillaTarget nodes (11 total)
var flaks: Array = []             # [{node, vel, life}]
var flak_cd := 1.4
var raid_active := false
var raid_cleared := false
var t := 0.0

var _hud_layer: CanvasLayer
var _hud_lbl: Label


class FlotillaTarget extends Node3D:
	var target_name := "Flak Turret"
	var hp := 3
	var max_hp := 3
	var hit_radius := 5.2
	var destroyed := false
	var ring_mesh: MeshInstance3D
	var body_node: Node3D
	var owner_flotilla: Node = null
	var carrier_idx := -1
	var _flash_t := 0.0

	func _ready() -> void:
		add_to_group("sky_target")

	func on_biplane_hit(hit_pos: Vector3, dmg: int = 1) -> void:
		if destroyed:
			return
		hp -= dmg
		_flash_t = 0.16
		Sfx.play("hit", 0.12, -2.0)
		Fx.sparks(hit_pos, Color("ffe054"), 8)
		if hp <= 0:
			destroyed = true
			if ring_mesh:
				ring_mesh.visible = false
			if body_node:
				body_node.scale = Vector3(1.0, 0.25, 1.0)
			Fx.explosion(global_position, 5.5)
			Fx.light_burst(global_position, Color("ff9f3b"))
			Fx.dust(global_position, 14, Color("383c48"), 0.85)
			Sfx.play("boom", 0.08, 0.0)
			Game.rumble(0.55, 0.45, 0.22)
			if owner_flotilla and owner_flotilla.has_method("_on_target_down"):
				owner_flotilla.call("_on_target_down", self)

	func reset_target() -> void:
		destroyed = false
		hp = max_hp
		if ring_mesh:
			ring_mesh.visible = true
		if body_node:
			body_node.scale = Vector3.ONE

	func _process(delta: float) -> void:
		if ring_mesh and ring_mesh.visible:
			ring_mesh.rotation.y += delta * 2.4
			var s := 1.0 + sin(Game.now() * 5.0) * 0.09
			ring_mesh.scale = Vector3.ONE * s
		if _flash_t > 0.0:
			_flash_t -= delta


func _ready() -> void:
	name = "SkyCarrierFlotilla"
	# Positioned in open Battle Zone waters NE of Fort Turtlebury (clear of the sail-through lane!)
	var base := Game.cell_center(2, 0) + Vector3(185.0, 0.0, -145.0)
	position = base
	add_to_group("chart_marker")
	set_meta("sky_landmark", true)

	_build_carriers()
	_build_blimps()
	_build_hud()


func _exit_tree() -> void:
	if _hud_layer and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()


func chart_markers() -> Array:
	var left := _remaining_count()
	if left <= 0:
		return []
	return [{"pos": global_position, "kind": "star", "color": RED, "label": "Enemy Carrier Flotilla (%d)" % left}]


# =================================================================== build flotilla

func _build_carriers() -> void:
	var specs := [
		["HMS Quacknought", Vector3(0.0, 0.0, 0.0), 18.0],
		["SS Honkprise", Vector3(-68.0, 0.0, -48.0), -14.0],
		["Iron Gander", Vector3(68.0, 0.0, -56.0), 34.0],
	]
	for idx in specs.size():
		var sp: Array = specs[idx]
		var cname: String = str(sp[0])
		var lpos: Vector3 = sp[1]
		var yaw_d: float = float(sp[2])

		var root := Node3D.new()
		root.name = cname.replace(" ", "_")
		root.position = lpos
		root.rotation.y = deg_to_rad(yaw_d)
		add_child(root)

		# Chunky Wind Waker cartoon aircraft carrier hull (38 m long x 15 m wide!)
		Toon.solid_box(root, Vector3(13.0, 6.2, 34.0), STEEL, Vector3(0, 2.2, 0))
		Toon.box(root, Vector3(13.4, 1.2, 34.4), PLUM, Vector3(0, 0.8, 0), Vector3.ZERO, false)
		# Overhanging flat flight deck with bold yellow runway markings
		Toon.solid_box(root, Vector3(16.2, 0.85, 39.0), DECK, Vector3(0, 5.7, 0))
		for k in 5:
			Toon.box(root, Vector3(0.55, 0.06, 3.6), GOLD, Vector3(-1.4, 6.18, -13.0 + k * 6.5), Vector3.ZERO, false)
		Toon.box(root, Vector3(14.0, 0.06, 0.8), CREAM, Vector3(0, 6.18, 17.5), Vector3.ZERO, false)
		# Starboard island superstructure + Honking Goose emblem banner
		Toon.solid_box(root, Vector3(3.8, 6.6, 11.0), STEEL, Vector3(5.6, 9.2, -1.5))
		Toon.box(root, Vector3(4.0, 1.6, 4.2), Color("7de0ff"), Vector3(5.6, 11.4, 1.2), Vector3.ZERO, false)
		Toon.box(root, Vector3(0.14, 3.2, 5.0), PLUM, Vector3(7.6, 9.2, -1.5), Vector3.ZERO, false)
		# Parked cartoon enemy mini-planes on deck
		for pz in [-12.0, -4.0, 8.0]:
			Toon.box(root, Vector3(3.8, 0.6, 2.2), PLUM, Vector3(-4.2, 6.5, pz), Vector3(0, 25, 0), false)
		Toon.sign_label(root, cname.to_upper(), Vector3(5.6, 14.2, -1.5), 40, GOLD)

		# White surrender flag pole (raises when all 3 targets on this carrier are popped!)
		var flag := Node3D.new()
		flag.position = Vector3(5.6, 12.6, -5.0)
		Toon.cyl(flag, 0.12, 0.14, 9.0, CREAM, Vector3(0, 4.5, 0), Vector3.ZERO, false)
		Toon.box(flag, Vector3(0.12, 2.8, 4.6), Color("ffffff"), Vector3(0, 7.4, -2.3), Vector3.ZERO, false)
		Toon.sign_label(flag, "WE SURRENDER!", Vector3(0, 10.2, 0), 36, Color("9effc4"))
		flag.visible = false
		root.add_child(flag)

		# 3 Destructible Aerial Targets per carrier (Radar Tower, Fore Flak, Aft Engine Stack)
		var c_targets: Array = []
		var t_specs := [
			["Radar Tower", Vector3(5.6, 13.8, 0.8), 3, 5.2, "radar"],
			["Fore Flak Battery", Vector3(-2.5, 7.6, 13.5), 3, 5.2, "flak"],
			["Aft Engine Stack", Vector3(4.8, 12.2, -5.2), 3, 5.2, "stack"],
		]
		for ts in t_specs:
			var tgt := _make_target(root, str(ts[0]), ts[1], int(ts[2]), float(ts[3]), str(ts[4]), idx)
			c_targets.append(tgt)
			all_targets.append(tgt)

		carriers.append({"root": root, "name": cname, "targets": c_targets, "flag": flag, "cleared": false, "base_pos": lpos, "phase": float(idx) * 2.1})


func _build_blimps() -> void:
	var bspecs := [
		["Honk-Blimp Alpha", Vector3(0.0, 0.0, -25.0), 82.0, 68.0, 0.28, 0.0],
		["Honk-Blimp Bravo", Vector3(0.0, 0.0, -25.0), 96.0, 96.0, -0.22, 3.1],
	]
	for bs in bspecs:
		var root := Node3D.new()
		root.name = str(bs[0]).replace(" ", "_")
		add_child(root)
		var tgt := _make_target(root, str(bs[0]), Vector3.ZERO, 4, 8.5, "blimp", -1)
		all_targets.append(tgt)
		blimps.append({"root": root, "target": tgt, "center": bs[1], "radius": float(bs[2]), "height": float(bs[3]), "spd": float(bs[4]), "phase": float(bs[5])})


func _make_target(parent: Node3D, tname: String, at: Vector3, hp_val: int, hrad: float, kind: String, c_idx: int) -> FlotillaTarget:
	var tgt := FlotillaTarget.new()
	tgt.target_name = tname
	tgt.hp = hp_val
	tgt.max_hp = hp_val
	tgt.hit_radius = hrad
	tgt.owner_flotilla = self
	tgt.carrier_idx = c_idx
	tgt.position = at
	parent.add_child(tgt)

	var body := Node3D.new()
	tgt.body_node = body
	tgt.add_child(body)
	match kind:
		"radar":
			Toon.cyl(body, 0.3, 0.4, 2.2, GOLD, Vector3(0, 0.6, 0), Vector3.ZERO, false)
			Toon.box(body, Vector3(4.2, 1.4, 0.4), RED, Vector3(0, 1.9, 0))
		"flak":
			Toon.cyl(body, 1.8, 2.1, 1.4, PLUM, Vector3(0, 0.4, 0))
			for sx in [-0.55, 0.55]:
				Toon.cyl(body, 0.22, 0.28, 2.8, GUN_COL(), Vector3(sx, 1.5, 0.8), Vector3(55, 0, 0), false)
		"stack":
			Toon.cyl(body, 1.3, 1.6, 3.4, Color("3c3f4a"), Vector3(0, 1.2, 0))
			Toon.cyl(body, 1.5, 1.5, 0.7, RED, Vector3(0, 2.7, 0), Vector3.ZERO, false)
		"blimp":
			Toon.ball(body, 7.2, PLUM, Vector3.ZERO, Vector3(1.0, 0.85, 2.25))
			Toon.add_mesh(body, Toon.torus_mesh(6.4, 7.1), GOLD, Vector3.ZERO, Vector3(90, 0, 0), false)
			Toon.box(body, Vector3(2.8, 2.0, 6.2), STEEL, Vector3(0, -7.2, 0))
			for sx in [-1.0, 1.0]:
				Toon.box(body, Vector3(4.5, 0.25, 4.0), RED, Vector3(sx * 4.5, 0.0, -11.0), Vector3.ZERO, false)

	# Glowing red/gold target reticle ring hovering around every active target!
	var r_rad := 8.8 if kind == "blimp" else 3.2
	var ring := Toon.add_mesh(tgt, Toon.torus_mesh(r_rad - 0.35, r_rad), RED, Vector3(0, 1.2 if kind != "blimp" else 0.0, 0), Vector3(90, 0, 0), false)
	ring.material_override = Toon.mat(RED, false, 2.2)
	tgt.ring_mesh = ring
	return tgt


static func GUN_COL() -> Color:
	return Color("292e3b")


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
	pan.add_theme_stylebox_override("panel", UI.panel(Color(0.14, 0.05, 0.16, 0.86), RED, 16, 3, 12))
	pan.anchor_left = 0.5
	pan.anchor_right = 0.5
	pan.anchor_top = 0.0
	pan.anchor_bottom = 0.0
	pan.offset_left = -230
	pan.offset_top = 20
	pan.offset_right = 230
	pan.offset_bottom = 70
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pan)
	_hud_lbl = UI.label("CARRIER FLOTILLA  •  11 TARGETS LEFT", 20, GOLD, 5, UI.font_title())
	_hud_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pan.add_child(_hud_lbl)


# =================================================================== quest & combat

func talk_kazoo() -> void:
	if raid_cleared or Game.flag("sq_sky_flotilla_done"):
		var ans: int = await Game.ask("Commander Kazoo", "SQUAWK-HA! You sent that Honking Armada Carrier Flotilla packing in fireworks! Want to launch a fresh rematch raid?", ["Reset Flotilla for a Rematch!", "Maybe later"])
		if ans == 0:
			reset_flotilla()
			await Game.say([["Commander Kazoo", "ALL HANDS TO BATTLE STATIONS! Three freshly painted Aircraft Carriers and two Escort Blimps just sailed into the Battle Zone north of Fort Turtlebury! Go get 'em!"]])
		return
	Story.start_quest("sky_flotilla")
	raid_active = true
	await Game.say([
		["Commander Kazoo", "SQUAWK-HA! Pilot! Just the ace we needed!"],
		["Commander Kazoo", "Three giant Honking Armada Aircraft Carriers and two snooty Escort Blimps have parked out in the Battle Zone north-east of Fort Turtlebury!"],
		["Commander Kazoo", "Hop into Barnaby's Biplane, fly north to the red star on your chart, and blast all 11 glowing targets with your machine guns ({attack})!"],
	])


func reset_flotilla() -> void:
	raid_cleared = false
	raid_active = true
	for c in carriers:
		c["cleared"] = false
		(c["flag"] as Node3D).visible = false
	for b in blimps:
		(b["root"] as Node3D).visible = true
	for tgt in all_targets:
		if is_instance_valid(tgt):
			tgt.reset_target()


func _remaining_count() -> int:
	var n := 0
	for tgt in all_targets:
		if is_instance_valid(tgt) and not tgt.destroyed:
			n += 1
	return n


func _on_target_down(tgt: FlotillaTarget) -> void:
	if tgt.carrier_idx >= 0 and tgt.carrier_idx < carriers.size():
		var c: Dictionary = carriers[tgt.carrier_idx]
		var any_left := false
		for ct in c["targets"]:
			if not ct.destroyed:
				any_left = true
				break
		if not any_left and not bool(c["cleared"]):
			c["cleared"] = true
			(c["flag"] as Node3D).visible = true
			var cpos: Vector3 = (c["root"] as Node3D).global_position + Vector3(0, 14, 0)
			for k in 5:
				Fx.light_burst(cpos + Vector3(randf_range(-10, 10), randf_range(2, 12), randf_range(-10, 10)), GOLD if k % 2 == 0 else Color("68e6ff"))
			Game.hud.toast("%s SURRENDERED! (+25 rubies!)" % str(c["name"]), 3.2)
			Game.add_glass(25)
	elif tgt.carrier_idx < 0:
		# Escort blimp popped!
		var pnode := tgt.get_parent() as Node3D
		if pnode:
			pnode.visible = false
		Game.hud.toast("%s POPPED! (+20 rubies!)" % tgt.target_name, 2.8)
		Game.add_glass(20)

	var left := _remaining_count()
	if left == 0 and not raid_cleared:
		raid_cleared = true
		Music.stinger("fanfare")
		Game.add_glass(80)
		if not Game.flag("sq_sky_flotilla_done"):
			Story.finish_quest("sky_flotilla")
			if not Game.flag("cos_aviator_goggles"):
				Game.set_flag("cos_aviator_goggles")
				Game.flags["cosmetic_worn"] = "aviator_goggles"
				Story.refresh_hat()
				Game.hud.toast("FLOTILLA DEFEATED! +80 rubies & Ace Aviator Goggles unlocked!", 5.0)
			else:
				Game.hud.toast("FLOTILLA DEFEATED! +80 rubies! Commander Kazoo salutes you!", 4.5)
		else:
			Game.hud.toast("REMATCH VICTORY! Flotilla cleared! +80 rubies!", 4.5)


func _process(delta: float) -> void:
	t += delta
	# Gentle ocean heave on carriers
	for c in carriers:
		var r: Node3D = c["root"]
		var bp: Vector3 = c["base_pos"]
		var ph: float = c["phase"]
		r.position.y = sin(t * 0.9 + ph) * 0.45
		r.rotation.z = sin(t * 0.7 + ph) * 0.025
	# Orbiting Escort Blimps
	for b in blimps:
		var r: Node3D = b["root"]
		if not r.visible:
			continue
		var ctr: Vector3 = b["center"]
		var rad: float = b["radius"]
		var hy: float = b["height"]
		var spd: float = b["spd"]
		var ph: float = b["phase"]
		var a := t * spd + ph
		r.position = ctr + Vector3(cos(a) * rad, hy + sin(t * 1.1 + ph) * 3.5, sin(a) * rad)
		r.rotation.y = atan2(-sin(a) * signf(spd), cos(a) * signf(spd))

	# Tick cartoon flak puffs
	var keep_f: Array = []
	for fl in flaks:
		var n: MeshInstance3D = fl["node"]
		if not is_instance_valid(n):
			continue
		fl["life"] = float(fl["life"]) - delta
		n.global_position += (fl["vel"] as Vector3) * delta
		if float(fl["life"]) <= 0.0:
			Fx.dust(n.global_position, 4, Color("ff9be8"), 0.5)
			n.queue_free()
		else:
			keep_f.append(fl)
	flaks = keep_f

	# Show live Flotilla HUD counter & fire playful cartoon flak puffs while flying near Battle Zone!
	var p = Game.player
	var in_zone: bool = p != null and is_instance_valid(p) and (p as Node3D).global_position.distance_to(global_position) < 340.0
	var left := _remaining_count()
	if _hud_layer:
		_hud_layer.visible = in_zone and left > 0 and Game.hud != null and not Game.hud.title_open
		if _hud_layer.visible:
			_hud_lbl.text = "CARRIER FLOTILLA  •  %d / %d TARGETS LEFT" % [left, all_targets.size()]
	if in_zone and left > 0 and p.get("plane_ref") != null:
		flak_cd -= delta
		if flak_cd <= 0.0:
			flak_cd = randf_range(0.95, 1.65)
			_fire_cartoon_flak(p.global_position)


func _fire_cartoon_flak(aim_at: Vector3) -> void:
	# Pick a random living carrier target to lob a colorful cartoon flak burst ahead of the player
	var shooters: Array = []
	for tgt in all_targets:
		if is_instance_valid(tgt) and not tgt.destroyed:
			shooters.append(tgt)
	if shooters.is_empty():
		return
	var src: Node3D = shooters[randi() % shooters.size()]
	var origin := src.global_position + Vector3(0, 2.0, 0)
	var lead := aim_at + Vector3(randf_range(-16, 16), randf_range(-6, 10), randf_range(-16, 16))
	var dir := (lead - origin).normalized()
	var puff := MeshInstance3D.new()
	puff.mesh = Toon.sphere_mesh(1.3, -1.0, 8, 5)
	puff.material_override = Toon.mat(Color("ff66c4"), false, 2.0)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.global_position = origin
	flaks.append({"node": puff, "vel": dir * 72.0, "life": 2.4})
