extends Node3D
## Character model lineup (model agent). Standalone: no world, no Game state.
##   godot --path <dev> res://scenes/model_lineup.tscn -- --lshot=<dir> [--set=people]
## Sets: hero (Wren, Squall, Old Rudder), people, animals, enemies, all.

const CM = preload("res://scripts/char_models.gd")
const Toon = preload("res://scripts/toon.gd")
const SpoutLook = preload("res://scripts/waterpack_model.gd")   # Spout's current look (waterpack.gd mounts the same)

var cam: Camera3D
var row: Node3D


func _ready() -> void:
	var dir := "user://lineup"
	var which := "all"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lshot="):
			dir = a.substr(8)
		elif a.begins_with("--set="):
			which = a.substr(6)
	DirAccess.make_dir_recursive_absolute(dir)
	_stage()
	var sets := ["hero", "people", "animals", "enemies"] if which == "all" else [which]
	# --talk=<Name>: fake an open dialog box typing a line from <Name>
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--talk="):
			var fs := GDScript.new()
			fs.source_code = "extends Node
var speaker := \"\"
var dialog_active := true
var text_label := Label.new()
"
			fs.reload()
			var fh := Node.new()
			fh.set_script(fs)
			add_child(fh)
			fh.set("speaker", a.substr(7))
			var tl: Label = fh.get("text_label")
			tl.text = "Hahaha, you should see your face, Wren!"
			tl.visible_characters = 4
			get_node("/root/Game").set("hud", fh)
	for s in sets:
		_build(s)
		await _wait(6)
		for v in [["front", 0.0], ["q34", 0.6], ["close", 0.35]]:
			_frame(str(v[0]), float(v[1]))
			await _wait(3)
			await RenderingServer.frame_post_draw
			var path: String = dir + "/" + s + "_" + str(v[0]) + ".png"
			get_viewport().get_texture().get_image().save_png(path)
			print("shot ", path)
		if "--each" in OS.get_cmdline_user_args():
			for i in row.get_child_count():
				var it: Node3D = row.get_child(i)
				var h := 1.0
				var lk := it.position + Vector3(0, h, 0)
				cam.position = lk + Vector3(0.9, 0.35, 3.2)
				cam.look_at(lk, Vector3.UP)
				await _wait(2)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(dir + "/" + s + "_each%02d.png" % i)
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fd3f4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8d8f0")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	g.mesh = pm
	g.material_override = Toon.mat(Color("9cc76a"), false)
	add_child(g)
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.current = true


var span := 10.0


func _build(s: String) -> void:
	if row:
		row.queue_free()
	row = Node3D.new()
	add_child(row)
	var items: Array = []
	match s:
		"hero":
			var w := Node3D.new()
			var rig: Dictionary = CM.wren(w)
			items.append(w)
			# hurt expression check: an owner with a live `invuln` timer
			var hs := GDScript.new()
			hs.source_code = "extends Node3D
var invuln := 99.0
"
			hs.reload()
			var wh := Node3D.new()
			wh.set_script(hs)
			CM.wren(wh)
			items.append(wh)
			var w2 := Node3D.new()
			var rig2: Dictionary = CM.wren(w2)
			var perch := Node3D.new()
			perch.position = Vector3(-0.46, 0.36, -0.1)
			perch.scale = Vector3.ONE * 0.45
			(rig2["body_pivot"] as Node3D).add_child(perch)
			CM.squall(perch)
			(rig2["model"] as Node3D).rotation.y = 0.5
			items.append(w2)
			# Wren from behind wearing Spout (as waterpack.gd mounts him)
			var w3 := Node3D.new()
			var rig3: Dictionary = CM.wren(w3)
			var sock: Node3D = (rig3["body_pivot"] as Node3D).find_child("BackSocket", true, false)
			var worn := Node3D.new()
			worn.position = Vector3(0, 0, -0.3)
			sock.add_child(worn)
			SpoutLook.build(worn)
			(rig3["model"] as Node3D).rotation.y = PI * 0.8
			items.append(w3)
			var sp := Node3D.new()
			var spi := Node3D.new()
			spi.position.y = 0.45
			spi.rotation.y = PI
			spi.scale = Vector3.ONE * 2.0
			sp.add_child(spi)
			SpoutLook.build(spi)
			items.append(sp)
			var pell: Node3D = CM.npc_model("Pell", {"skin": Color("e8b896"), "shirt": Color("3fb8b0"), "pants": Color("5a4a6b"), "hair": Color("f0f0f0"), "hair_style": "spiky", "glasses": true, "apron": Color("8a5a30"), "scale": 0.85, "wide": 1.1})
			items.append(pell)
			items.append(CM.npc_model("Rook", {"skin": Color("f5c9a0"), "shirt": Color("3a6fd9"), "pants": Color("e0c08a"), "hair": Color("8a3b1c"), "hair_style": "spiky", "scale": 1.12}))
			items.append(CM.npc_model("Grandma Oona", {"skin": Color("e8b896"), "shirt": Color("8e5bb5"), "pants": Color("5a4a6b"), "hair": Color("ecebf2"), "hair_style": "bun", "glasses": true, "apron": Color("f4efe2"), "scale": 0.9, "wide": 1.1}))
			items.append(CM.npc_model("Old Marlo", {"skin": Color("c98b5e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("bbbbbb"), "beard": Color("e0e0e0"), "eyepatch": true, "hat": "captain", "hat_color": Color("2b2f45"), "scale": 1.1, "wide": 1.2}))
			var sq := Node3D.new()
			CM.squall(sq)
			sq.scale = Vector3.ONE * 0.8
			items.append(sq)
			var ckh := Node3D.new()
			var ck := Node3D.new()
			ck.position.y = 0.9
			ckh.add_child(ck)
			CM.crankshaw_face(ck)
			items.append(ckh)
		"people":
			var looks := [
				{"skin": Color("e8b896"), "shirt": Color("8e5bb5"), "pants": Color("5a4a6b"), "hair": Color("ecebf2"), "hair_style": "bun", "glasses": true, "apron": Color("f4efe2"), "scale": 0.9, "wide": 1.1},
				{"skin": Color("c98b5e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("bbbbbb"), "beard": Color("e0e0e0"), "eyepatch": true, "hat": "captain", "hat_color": Color("2b2f45"), "scale": 1.1, "wide": 1.2},
				{"species": "cat", "shirt": Color("e0742a"), "pants": Color("3b5f8a"), "hat": "fisher", "hat_color": Color("f2c230"), "wide": 1.3},
				{"species": "frog", "shirt": Color("3fb34f"), "pants": Color("6b4e3d"), "scale": 0.7},
				{"species": "bird", "fur": Color("9aa8c8"), "shirt": Color("d94848"), "pants": Color("2b3a5a"), "hat": "bandana", "hat_color": Color("4a7fd9"), "scale": 0.95},
				{"skin": Color("f5c9a0"), "shirt": Color("3a6fd9"), "pants": Color("e0c08a"), "hair": Color("8a3b1c"), "hair_style": "spiky", "scale": 1.12},
				{"species": "otter", "shirt": Color("e0453a"), "pants": Color("5a4a6b"), "apron": Color("ffffff"), "wide": 1.35},
				{"skin": Color("c98b5e"), "shirt": Color("5b3a7a"), "pants": Color("2b1d3a"), "hair": Color("161018"), "hair_style": "long", "hat": "wizard", "hat_color": Color("8e5bb5"), "glasses": true},
				{"species": "rabbit", "shirt": Color("f2a0b8"), "pants": Color("4a6b3a"), "hat": "straw", "body": "tall"},
				{"species": "monkey", "shirt": Color("8a3ab8"), "pants": Color("6b4423"), "hat": "captain", "hat_color": Color("ffd23f")},
				{"skin": Color("7a4a2e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("1d140e"), "hair_style": "ponytail", "body": "chunky", "scarf": Color("ffd23f")},
				{"skin": Color("f5d0b0"), "shirt": Color("f2c230"), "pants": Color("3b5f8a"), "hair": Color("6b4423"), "hair_style": "pigtails", "body": "tiny", "hat": "souwester", "hat_color": Color("ffd23f")},
				{"species": "otter", "shirt": Color("2b4a8a"), "pants": Color("6b4e3d"), "hat": "beanie", "hat_color": Color("e0453a"), "body": "tall", "scarf": Color("f4efe2")},
			]
			for lk in looks:
				items.append(CM.person(lk))
			# emote check: surprise / laugh / sad on three of them
			CM.emote(items[1], "surprise", 99.0)
			CM.emote(items[5], "laugh", 99.0)
			CM.emote(items[7], "sad", 99.0)
		"animals":
			items.append_array(CM.lineup_animals())
		"enemies":
			items.append_array(CM.lineup_enemies())
			var En = load("res://scripts/enemies.gd")
			for k in ["snapbulb", "puffcap"]:
				var holder := Node3D.new()
				add_child(holder)
				var e: Node3D = En.call(k, holder, Vector3.ZERO)
				e.process_mode = Node.PROCESS_MODE_DISABLED
				if "model" in e and e.model:
					e.model.visible = true
					e.model.scale = Vector3.ONE
				remove_child(holder)
				items.append(holder)
			for k in ["bulwark", "blobbit", "twanglet"]:   # combat agent's new enemies
				var h2 := Node3D.new()
				add_child(h2)
				var e2: Node3D = load("res://scripts/enemy_gloam.gd").call(k, h2, Vector3.ZERO)
				e2.process_mode = Node.PROCESS_MODE_DISABLED
				remove_child(h2)
				items.append(h2)
		"shed":
			var holder := Node3D.new()
			add_child(holder)
			load("res://scripts/waterpack.gd").build(holder, Vector3(0, 0, -2), 0.0)
			remove_child(holder)
			items.append(holder)
		"resort":
			var looks2 := [
				{"species": "capybara", "shirt": Color("ff8fb1"), "pants": Color("3f6fd9"), "sunglasses": Color("1d1418"), "swim_ring": Color("ffd23f")},
				{"species": "penguin", "shirt": Color("f4efe2"), "pants": Color("2b2f45"), "bowtie": Color("e0453a"), "apron": Color("2b2f45")},
				{"species": "flamingo", "shirt": Color("4fc1c9"), "pants": Color("ff9ec4"), "hat": "sunhat", "hat_color": Color("fbf0d0"), "towel": Color("ffffff")},
				{"species": "turtle", "shirt": Color("ffd23f"), "pants": Color("3b5f8a"), "hat": "visor", "hat_color": Color("e0453a"), "paddle": Color("3f6fd9")},
				{"skin": Color("c98b5e"), "shirt": Color("e0453a"), "pants": Color("f4efe2"), "hair": Color("1d140e"), "hair_style": "ponytail", "sweatband": Color("ffffff"), "paddle": Color("ffd23f"), "body": "tall"},
				{"skin": Color("f5d0b0"), "shirt": Color("8fd3f4"), "pants": Color("f2c230"), "hair": Color("f2c230"), "hair_style": "bob", "sunglasses": Color("e0453a"), "hat": "sunhat", "hat_color": Color("ff8fb1")},
			]
			for lk in looks2:
				items.append(CM.person(lk))
		"horses":
			var HS = load("res://scripts/horse.gd")
			var names: Array = HS.preset_names()
			for i in mini(4, names.size()):
				var holder := Node3D.new()
				add_child(holder)
				var h: Node3D = HS.spawn(holder, Vector3.ZERO, HS.preset(names[i]), str(names[i]))
				h.process_mode = Node.PROCESS_MODE_DISABLED
				h.rotation.y = 0.9
				holder.position.y = -0.6
				remove_child(holder)
				items.append(holder)
			items.append(CM.npc_model("Colonel Canter", {"skin": Color("f2c6a0"), "shirt": Color("c8402f"), "pants": Color("f4efe2"), "hair": Color("e8e2d0"), "hair_style": "bald", "beard": Color("e8e2d0"), "hat": "captain", "hat_color": Color("2b2f45"), "wide": 1.3, "scale": 1.05}))
		"critters":
			var Cr = load("res://scripts/critters.gd")
			for k in ["Crab", "Frog", "Chicken", "Sheep", "Gull", "Turtle", "Dog", "Cat"]:
				var holder := Node3D.new()
				var c: Node3D = Cr.get(k).new()
				c.process_mode = Node.PROCESS_MODE_DISABLED
				holder.add_child(c)
				holder.scale = Vector3.ONE * 1.6
				items.append(holder)
		"bosses":
			var gh := Node3D.new()
			var gi := Node3D.new()
			gi.position.y = 1.6
			gi.scale = Vector3.ONE * 0.9
			gi.rotation.y = 0.35
			gh.add_child(gi)
			CM.gloamwing(gi)
			items.append(gh)
			var sh := Node3D.new()
			var si := Node3D.new()
			si.position.y = 1.1
			si.scale = Vector3.ONE * 2.0
			sh.add_child(si)
			CM.crankshaw_face(si, true)
			items.append(sh)
			for path_cls in [["res://scripts/keep_galecrag.gd", "Thundertum", 0.35], ["res://scripts/keep_embermaw.gd", "Sizzleshell", 0.45], ["res://scripts/keep_thornwood.gd", "Petunia", 0.3]]:
				var holder := Node3D.new()
				var scr = load(str(path_cls[0]))
				var bo: Node3D = scr.get(str(path_cls[1])).new()
				bo.process_mode = Node.PROCESS_MODE_DISABLED
				holder.add_child(bo)
				holder.scale = Vector3.ONE * float(path_cls[2])
				items.append(holder)
	var n := items.size()
	var gap := 2.6 if s == "bosses" else 1.7
	span = maxf(4.0, n * gap)
	for i in n:
		var it: Node3D = items[i]
		row.add_child(it)
		it.position = Vector3((i - (n - 1) * 0.5) * gap, 0, 0)


func _frame(kind: String, yaw: float) -> void:
	var dist := span * 0.95 + 2.0
	var look := Vector3(0, 1.0, 0)
	if kind == "close":
		dist = 4.2
		look = Vector3(-span * 0.5 + 2.0, 1.2, 0)
	cam.position = look + Vector3(sin(yaw), 0.18, cos(yaw)).normalized() * dist
	cam.look_at(look, Vector3.UP)
