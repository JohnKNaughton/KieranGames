extends Node3D
## WREN'S HOUSE (photo agent): a walk-in cosy interior for Wren's house on
## Gullhaven, plus a Decorate mode and a mail-order furniture catalogue.
##
## Built by home_island.gd as a child (island-local coordinates). The outside
## house stays the Toon.house shell; its front door warps Wren into the room,
## which floats high above the house (ROOM_Y; y > 120 also mutes weather), like
## the Keep interiors.
##
## Grid: GW x GD cells of CELL m covering the room minus the entry strip by
## the door. A placement is [id, gx, gz, rot] (gx, gz = footprint min corner,
## rot = quarter turns). Owned decor = furniture you start with, furniture
## bought from the catalogue (flags decor_own_<id>) and trophies unlocked by
## story / side flags (see DECOR "flag"). Layout persists in
## Game.flags["decor_layout"] (JSON-safe array of arrays; read defensively).
##
## Decorate controls (keyboard / pad):
##   move cursor   WASD / arrows   | left stick / d-pad
##   pick / place  Space / Enter / E | A
##   rotate        R               | RB / LB
##   put away      X / Delete      | Y
##   storage       F / Tab         | X
##   done          Esc / Backspace | B
##
## API (tests): place(id, gx, gz, rot), move(id, gx, gz, rot), remove(id),
##   at(gx, gz), layout(), owned(id), storage(), buy(id), save_layout(),
##   load_layout(), rebuild(), enter(), leave(), decorate(on), door_pos().

const Toon = preload("res://scripts/toon.gd")
const Story = preload("res://scripts/story.gd")

const G := 2.2
const HOUSE := Vector3(-13, G, 25)          # outside: Toon.house in home_island._village()
const ROOM := Vector3(-13, 128.0, 25)       # inside: floor centre
const RW := 6.0                             # half width (x)
const RD := 6.0                             # half depth (z); door on +Z
const RH := 5.0
const CELL := 1.0
const GW := 10                              # x cells: -5..5
const GD := 8                               # z cells: -6..2 (z 2..6 = entry strip)

const WOOD := Color("a8743f")
const DARK := Color("6b4423")
const CREAM := Color("f7efdc")
const TEAL := Color("2aa198")
const GOLD := Color("ffd23f")

## id -> {name, w, d, price (0 = starter), flag (trophy unlock; "" = furniture), h (collision height), desc}
const DECOR := {
	"bed": {"name": "Wren's Bed", "w": 2, "d": 3, "price": 0, "h": 0.7, "desc": "Teal quilt, lumpy pillow. Perfect."},
	"table": {"name": "Round Table", "w": 2, "d": 2, "price": 0, "h": 0.8, "desc": "Grandma's tea table."},
	"stool": {"name": "Stool", "w": 1, "d": 1, "price": 0, "h": 0.5, "desc": "Wobbles a bit."},
	"rug": {"name": "Woven Rug", "w": 3, "d": 2, "price": 0, "h": 0.0, "desc": "Red with gold stripes."},
	"shelves": {"name": "Shelves", "w": 2, "d": 1, "price": 0, "h": 1.6, "desc": "Books, jars and a shell."},
	"nightstand": {"name": "Nightstand Lamp", "w": 1, "d": 1, "price": 0, "h": 0.6, "desc": "Glows warm at night."},
	"chest": {"name": "Toy Chest", "w": 1, "d": 1, "price": 0, "h": 0.6, "desc": "Full of driftwood swords."},
	# --- catalogue
	"armchair": {"name": "Comfy Armchair", "w": 1, "d": 1, "price": 45, "h": 0.6, "desc": "Mustard yellow. Squashy."},
	"bookcase": {"name": "Tall Bookcase", "w": 2, "d": 1, "price": 40, "h": 2.0, "desc": "For all the sea charts."},
	"fern": {"name": "Potted Fern", "w": 1, "d": 1, "price": 15, "h": 0.4, "desc": "Very green. Very fern."},
	"sunflowers": {"name": "Sunflower Pot", "w": 1, "d": 1, "price": 20, "h": 0.4, "desc": "They follow the lamp."},
	"round_rug": {"name": "Round Rug", "w": 2, "d": 2, "price": 30, "h": 0.0, "desc": "Sea-blue rings."},
	"floor_lamp": {"name": "Floor Lamp", "w": 1, "d": 1, "price": 30, "h": 0.4, "desc": "Tall and glowy."},
	"toy_boat": {"name": "Model Old Rudder", "w": 1, "d": 1, "price": 35, "h": 0.8, "desc": "A tiny grumpy boat."},
	"fishbowl": {"name": "Fishbowl", "w": 1, "d": 1, "price": 40, "h": 0.8, "desc": "Bubbles the goldfish."},
	"globe": {"name": "Sea Globe", "w": 1, "d": 1, "price": 50, "h": 0.8, "desc": "Mostly blue."},
	"wardrobe": {"name": "Wardrobe", "w": 2, "d": 1, "price": 55, "h": 2.0, "desc": "Smells like cedar."},
	"gull_plush": {"name": "Gull Plush", "w": 1, "d": 1, "price": 25, "h": 0.0, "desc": "Squall pretends to hate it."},
	"piano": {"name": "Little Piano", "w": 2, "d": 1, "price": 120, "h": 1.2, "desc": "Two keys are stuck."},
	"barrel": {"name": "Pickle Barrel", "w": 1, "d": 1, "price": 10, "h": 0.9, "desc": "No pickles. Yet."},
	# --- trophies (earned)
	"trophy_galecrag": {"name": "Galecrag Gale Trophy", "w": 1, "d": 1, "flag": "sigil_galecrag", "h": 0.9, "desc": "Swirly. Slightly breezy."},
	"trophy_thornwood": {"name": "Thornwood Bloom Trophy", "w": 1, "d": 1, "flag": "sigil_thornwood", "h": 0.9, "desc": "Don't touch the thorns."},
	"trophy_embermaw": {"name": "Embermaw Ember Trophy", "w": 1, "d": 1, "flag": "sigil_embermaw", "h": 0.9, "desc": "Still warm."},
	"gloam_feather": {"name": "Gloamwing Feather Case", "w": 1, "d": 1, "flag": "gloam_beaten", "h": 1.0, "desc": "That horrible bird. Framed."},
	"pearl_case": {"name": "Disco Pearl Case", "w": 1, "d": 1, "flag": "@pearls", "h": 0.9, "desc": "Shows every Disco Pearl you've found."},
	"zoo_passport": {"name": "Framed Zoo Passport", "w": 1, "d": 1, "flag": "shard_zoo", "h": 0.4, "desc": "Every stamp collected!"},
	"sandcastle_cup": {"name": "Sandcastle Cup", "w": 1, "d": 1, "flag": "if_castle_won", "h": 0.9, "desc": "Cactus Key champion."},
	"hat_rack": {"name": "Hat Rack", "w": 1, "d": 1, "flag": "@hats", "h": 0.0, "desc": "Every hat you've won."},
	"photo_frame": {"name": "Photo Frame", "w": 1, "d": 1, "flag": "@photo", "h": 0.4, "desc": "Shows your latest photo (or the one you pick in the Photos tab)."},
	"ship_bottle": {"name": "Galleon in a Bottle", "w": 1, "d": 1, "flag": "naval_galleon_sunk", "h": 0.9, "desc": "It looked bigger at sea."},
	"race_ribbon": {"name": "Race Ribbon", "w": 1, "d": 1, "flag": "race_won", "h": 0.4, "desc": "Beat Gus round Gullhaven!"},
	"rook_portrait": {"name": "Portrait of Rook", "w": 1, "d": 1, "flag": "rook_rescued", "h": 0.4, "desc": "Home safe. Still mysterious."},
	"trivia_trophy": {"name": "Brain Sprouts Trophy", "w": 1, "d": 1, "flag": "sq_trivia_done", "h": 0.9, "desc": "Big brain, little sprout."},
	# islandcontent agent: trophies from the custom islands' extras (models: isle_extras_trophies.gd)
	"xt_trophy_stunt": {"name": "Stunt Show Rosette", "w": 1, "d": 1, "flag": "xt_trophy_stunt", "h": 0.4, "desc": "Gold at Trixie's Stunt Show!"},
	"xt_trophy_dance": {"name": "Lucky Dancing Shoes", "w": 1, "d": 1, "flag": "xt_trophy_dance", "h": 0.4, "desc": "Out-funked Funky Fernando."},
	"xt_trophy_dig": {"name": "Beachcomber's Treasure Chest", "w": 1, "d": 1, "flag": "xt_trophy_dig", "h": 0.6, "desc": "Six treasures and one old boot."},
	"xt_trophy_zoo": {"name": "Escape Artists Poster", "w": 1, "d": 1, "flag": "xt_trophy_zoo", "h": 0.4, "desc": "Signed by all five. Pickles ate a corner."},
	"xt_trophy_sheep": {"name": "Sheep Plush", "w": 1, "d": 1, "flag": "xt_trophy_sheep", "h": 0.0, "desc": "Very soft. Smells of sleep."},
	"xt_trophy_talent": {"name": "Golden Banana Award", "w": 1, "d": 1, "flag": "xt_trophy_talent", "h": 0.9, "desc": "For judging so judgily."},
	"xt_trophy_cannon": {"name": "Golden Glitter Ball", "w": 1, "d": 1, "flag": "xt_trophy_cannon", "h": 0.9, "desc": "Five decoys, five hits."},
	"xt_trophy_race": {"name": "Banana Boat Cup", "w": 1, "d": 1, "flag": "xt_trophy_race", "h": 0.9, "desc": "Round Monkeyshine under par."},
	"xt_trophy_cook": {"name": "Golden Ladle", "w": 1, "d": 1, "flag": "xt_trophy_cook", "h": 0.9, "desc": "The vegetables agreed, for once."},
	"vr_totem": {"name": "Homecoming Totem", "w": 1, "d": 1, "flag": "vr_keepsake", "h": 1.0, "desc": "Carved by thirty grateful veggies. The carrots did the eyes."},   # veggie rescue agent (model: veggie_rescue_keepsake.gd)
}
const CATALOGUE := ["fern", "barrel", "sunflowers", "gull_plush", "round_rug", "floor_lamp", "toy_boat", "bookcase", "fishbowl", "armchair", "globe", "wardrobe", "piano"]
const DEFAULT_LAYOUT := [["bed", 0, 0, 0], ["nightstand", 2, 0, 0], ["shelves", 4, 0, 0], ["chest", 9, 0, 0],
	["rug", 3, 4, 0], ["table", 7, 3, 0], ["stool", 6, 3, 0], ["stool2", 9, 4, 0]]

var root: Node3D             # interior root (at ROOM)
var items_root: Node3D
var nodes := {}              # id -> Node3D
var placed: Array = []       # [[id, gx, gz, rot], ...]
var decorating := false
var cursor := Vector2i(4, 3)
var held := ""               # id being moved
var held_from: Array = []    # its placement before pick-up ([] = came from storage)
var held_rot := 0
var cursor_mesh: MeshInstance3D
var cursor_mat: StandardMaterial3D
var info: Label3D
var _ev := {}
var _repeat := {}
var _busy := false
var _vis_t := 0.0
var _cutaway: Array = []     # ceiling / front wall: hidden in Decorate mode (dollhouse view)


func _init() -> void:
	name = "WrenHouse"


func _ready() -> void:
	process_priority = -90
	_door_outside()
	root = Node3D.new()
	root.name = "Interior"
	root.position = ROOM
	add_child(root)
	_shell()
	items_root = Node3D.new()
	items_root.name = "Decor"
	root.add_child(items_root)
	_cursor()
	load_layout()
	rebuild()


# ====================================================================== static data helpers

static func def(id: String) -> Dictionary:
	return DECOR.get(_base(id), {})


## "stool2" -> "stool": a few starter pieces come in pairs.
static func _base(id: String) -> String:
	if id.ends_with("2") and DECOR.has(id.substr(0, id.length() - 1)):
		return id.substr(0, id.length() - 1)
	return id


static func is_trophy(id: String) -> bool:
	return str(def(id).get("flag", "")) != ""


func owned(id: String) -> bool:
	var d := def(id)
	if d.is_empty():
		return false
	var fl := str(d.get("flag", ""))
	if fl == "":
		if int(d.get("price", 0)) == 0:
			return true
		return Game.flag("decor_own_" + _base(id))
	match fl:
		"@pearls":
			return Story.pearl_count() > 0
		"@hats":
			return not Story.cosmetics_owned().is_empty()
		"@photo":
			return int(Game.flags.get("photos_taken", 0)) > 0 or str(Game.flags.get("photo_frame", "")) != ""
	return Game.flag(fl)


## Every owned id (starter pairs included).
func all_owned() -> Array:
	var out: Array = []
	for id in DECOR:
		if owned(id):
			out.append(id)
			if id == "stool":
				out.append("stool2")
	return out


## Owned but not placed.
func storage() -> Array:
	var out: Array = []
	for id in all_owned():
		if _index(id) < 0 and id != held:
			out.append(id)
	return out


func layout() -> Array:
	return placed.duplicate(true)


# ====================================================================== layout

func _footprint(id: String, rot: int) -> Vector2i:
	var d := def(id)
	var w := int(d.get("w", 1))
	var dd := int(d.get("d", 1))
	return Vector2i(dd, w) if rot % 2 == 1 else Vector2i(w, dd)


func _index(id: String) -> int:
	for i in placed.size():
		if str(placed[i][0]) == id:
			return i
	return -1


func fits(id: String, gx: int, gz: int, rot: int, ignore: String = "") -> bool:
	var fp := _footprint(id, rot)
	if gx < 0 or gz < 0 or gx + fp.x > GW or gz + fp.y > GD:
		return false
	var flat := _base(id) == "rug" or _base(id) == "round_rug"
	for pl in placed:
		var oid := str(pl[0])
		if oid == id or oid == ignore:
			continue
		# rugs sit under furniture: they only clash with other rugs
		var orug := _base(oid) == "rug" or _base(oid) == "round_rug"
		if flat != orug:
			continue
		var ofp := _footprint(oid, int(pl[3]))
		var a := Rect2i(gx, gz, fp.x, fp.y)
		var b := Rect2i(int(pl[1]), int(pl[2]), ofp.x, ofp.y)
		if a.intersects(b):
			return false
	return true


## Id of the (non-rug first) item covering cell (gx, gz), or "".
func at(gx: int, gz: int) -> String:
	var rug := ""
	for pl in placed:
		var fp := _footprint(str(pl[0]), int(pl[3]))
		if Rect2i(int(pl[1]), int(pl[2]), fp.x, fp.y).has_point(Vector2i(gx, gz)):
			var b := _base(str(pl[0]))
			if b == "rug" or b == "round_rug":
				rug = str(pl[0])
			else:
				return str(pl[0])
	return rug


func place(id: String, gx: int, gz: int, rot: int = 0) -> bool:
	if not owned(id) or _index(id) >= 0 or not fits(id, gx, gz, posmod(rot, 4)):
		return false
	placed.append([id, gx, gz, posmod(rot, 4)])
	_build_item(id)
	save_layout()
	return true


func move(id: String, gx: int, gz: int, rot: int = -1) -> bool:
	var i := _index(id)
	if i < 0:
		return false
	var r: int = int(placed[i][3]) if rot < 0 else posmod(rot, 4)
	if not fits(id, gx, gz, r):
		return false
	placed[i] = [id, gx, gz, r]
	_pose_item(id)
	save_layout()
	return true


func remove(id: String) -> bool:
	var i := _index(id)
	if i < 0:
		return false
	placed.remove_at(i)
	if nodes.has(id):
		(nodes[id] as Node).queue_free()
		nodes.erase(id)
	save_layout()
	return true


func save_layout() -> void:
	var arr: Array = []
	for pl in placed:
		arr.append([str(pl[0]), int(pl[1]), int(pl[2]), int(pl[3])])
	Game.flags["decor_layout"] = arr
	Game.request_save()
	if decorating:
		Game.checkpoint()   # decorating holds the lock: keep each placement even if the window closes mid-session


## Read Game.flags["decor_layout"] (missing = starter room). Anything odd in
## there (old saves, hand edits, JSON floats) is skipped, never fatal.
func load_layout() -> void:
	placed.clear()
	var src = Game.flags.get("decor_layout", null)
	if not (src is Array):
		src = DEFAULT_LAYOUT
	for e in src:
		if not (e is Array) or (e as Array).size() < 4:
			continue
		var id := str(e[0])
		if def(id).is_empty() or _index(id) >= 0 or not owned(id):
			continue
		var gx := int(e[1]) if (e[1] is float or e[1] is int) else -1
		var gz := int(e[2]) if (e[2] is float or e[2] is int) else -1
		var r := posmod(int(e[3]) if (e[3] is float or e[3] is int) else 0, 4)
		if fits(id, gx, gz, r):
			placed.append([id, gx, gz, r])


func rebuild() -> void:
	for c in items_root.get_children():
		items_root.remove_child(c)
		c.queue_free()
	nodes.clear()
	for pl in placed:
		_build_item(str(pl[0]))


func _cell_center(gx: int, gz: int, fp: Vector2i) -> Vector3:
	return Vector3(-RW + 1.0 + (gx + fp.x * 0.5) * CELL, 0.0, -RD + (gz + fp.y * 0.5) * CELL)


func _build_item(id: String) -> void:
	if nodes.has(id):
		(nodes[id] as Node).queue_free()
	var n := Node3D.new()
	n.name = "D_" + id
	items_root.add_child(n)
	_model(n, _base(id))
	var h := float(def(id).get("h", 0.0))
	if h > 0.0:
		var fp := _footprint(id, 0)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(fp.x * CELL * 0.86, h, fp.y * CELL * 0.86)
		cs.shape = bs
		cs.position.y = h * 0.5
		body.add_child(cs)
		n.add_child(body)
	nodes[id] = n
	_pose_item(id)


func _pose_item(id: String) -> void:
	var i := _index(id)
	if not nodes.has(id):
		return
	var n: Node3D = nodes[id]
	if i < 0:
		return
	var pl: Array = placed[i]
	var r := int(pl[3])
	n.position = _cell_center(int(pl[1]), int(pl[2]), _footprint(id, r))
	n.rotation.y = -r * PI * 0.5


# ====================================================================== door / warp

func door_pos() -> Vector3:
	return to_global(HOUSE + Vector3(0, 0, 3.6))


func inside_pos() -> Vector3:
	return to_global(ROOM + Vector3(0, 0.3, RD - 3.0))


func is_inside(p: Vector3) -> bool:
	var l := to_local(p) - ROOM
	return absf(l.x) < RW + 1.0 and absf(l.z) < RD + 1.0 and l.y > -2.0 and l.y < RH + 2.0


func _door_outside() -> void:
	var spot = load("res://scripts/side_content.gd").Spot.new()
	spot.prompt = "Go inside"
	spot.interact_radius = 2.0
	spot.on_use = enter
	spot.position = HOUSE + Vector3(0, 0, 3.4)
	add_child(spot)


func enter() -> void:
	refresh_live()
	root.visible = true
	await _warp(inside_pos(), 0.0, PI)
	if not Game.flag("house_visited"):
		Game.set_flag("house_visited")
		await Game.say([["Wren", "Home sweet home. It's a bit bare..."], ["Wren", "Grandma's catalogue is by the door. And my decorating notebook! I could make this place really cosy."]])


func leave() -> void:
	await _warp(to_global(HOUSE + Vector3(0, 0.3, 4.6)), 0.0, 0.0)


func _warp(to: Vector3, yaw: float, face: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or _busy:
		return
	_busy = true
	Game.lock()
	if Game.hud:
		await Game.hud.fade(1.0, 0.3)
	p.global_position = to
	p.velocity = Vector3.ZERO
	p.last_safe = to
	if p.model:
		p.model.rotation.y = face
	if Game.rig:
		Game.rig.yaw = yaw
		Game.rig.pitch = -0.45
		Game.rig.snap()
	await get_tree().create_timer(0.15).timeout
	if Game.hud:
		await Game.hud.fade(0.0, 0.3)
	Game.unlock()
	_busy = false


# ====================================================================== the room

func _shell() -> void:
	var r := root
	# floor: warm planks
	Toon.solid_box(r, Vector3(RW * 2, 0.4, RD * 2), WOOD, Vector3(0, -0.2, 0), Vector3.ZERO, false)
	for i in 12:
		var x := -RW + 0.5 + i
		Toon.box(r, Vector3(0.96, 0.02, RD * 2 - 0.04), WOOD.lightened(0.06) if i % 2 == 0 else WOOD.darkened(0.06), Vector3(x, 0.01, 0), Vector3.ZERO, false)
	# walls (solid so the camera stays inside), wainscot, skirting
	var wall := CREAM
	Toon.solid_box(r, Vector3(RW * 2 + 0.6, RH, 0.3), wall, Vector3(0, RH * 0.5, -RD - 0.15), Vector3.ZERO, false)
	Toon.solid_box(r, Vector3(0.3, RH, RD * 2), wall, Vector3(-RW - 0.15, RH * 0.5, 0), Vector3.ZERO, false)
	Toon.solid_box(r, Vector3(0.3, RH, RD * 2), wall, Vector3(RW + 0.15, RH * 0.5, 0), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:   # front wall either side of the door
		_cutaway.append(Toon.solid_box(r, Vector3(RW - 0.7, RH, 0.3), wall, Vector3(sx * (RW + 0.7) * 0.5, RH * 0.5, RD + 0.15), Vector3.ZERO, false))
	_cutaway.append(Toon.solid_box(r, Vector3(1.4, RH - 2.3, 0.3), wall, Vector3(0, 2.3 + (RH - 2.3) * 0.5, RD + 0.15), Vector3.ZERO, false))
	var wains := Color("8fb8c9")
	Toon.box(r, Vector3(RW * 2, 1.0, 0.04), wains, Vector3(0, 0.5, -RD + 0.02), Vector3.ZERO, false)
	Toon.box(r, Vector3(0.04, 1.0, RD * 2), wains, Vector3(-RW + 0.02, 0.5, 0), Vector3.ZERO, false)
	Toon.box(r, Vector3(0.04, 1.0, RD * 2), wains, Vector3(RW - 0.02, 0.5, 0), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		_cutaway.append(Toon.box(r, Vector3(RW - 0.7, 1.0, 0.04), wains, Vector3(sx * (RW + 0.7) * 0.5, 0.5, RD - 0.02), Vector3.ZERO, false))
	Toon.box(r, Vector3(RW * 2, 0.08, 0.08), DARK, Vector3(0, 1.02, -RD + 0.05), Vector3.ZERO, false)
	Toon.box(r, Vector3(0.08, 0.08, RD * 2), DARK, Vector3(-RW + 0.05, 1.02, 0), Vector3.ZERO, false)
	Toon.box(r, Vector3(0.08, 0.08, RD * 2), DARK, Vector3(RW - 0.05, 1.02, 0), Vector3.ZERO, false)
	# ceiling + beams
	_cutaway.append(Toon.solid_box(r, Vector3(RW * 2 + 0.6, 0.3, RD * 2 + 0.6), Color("e8dcc0"), Vector3(0, RH + 0.15, 0), Vector3.ZERO, false))
	for i in 5:
		_cutaway.append(Toon.box(r, Vector3(RW * 2, 0.26, 0.3), DARK, Vector3(0, RH - 0.13, -RD + 1.2 + i * 2.4)))
	# windows: back wall x2, side walls x1 each (glow at night with the village)
	for wx in [-3.0, 3.0]:
		_window(Vector3(wx, 2.3, -RD + 0.03), 0.0)
	_window(Vector3(-RW + 0.03, 2.3, 0.5), 90.0)
	_window(Vector3(RW - 0.03, 2.3, 0.5), -90.0)
	# door (inside face) + exit spot
	_cutaway.append(Toon.box(r, Vector3(1.3, 2.2, 0.1), Color("5b3a22"), Vector3(0, 1.1, RD - 0.05)))
	_cutaway.append(Toon.ball(r, 0.07, GOLD, Vector3(0.45, 1.05, RD - 0.13), Vector3.ONE, false))
	Toon.box(r, Vector3(1.5, 0.03, 0.9), Color("c0603a"), Vector3(0, 0.02, RD - 0.7), Vector3.ZERO, false)   # doormat
	var ex = load("res://scripts/side_content.gd").Spot.new()
	ex.prompt = "Go outside"
	ex.interact_radius = 1.6
	ex.on_use = leave
	ex.position = Vector3(0, 0, RD - 0.6)
	r.add_child(ex)
	# catalogue lectern (left of the door)
	var lec := Node3D.new()
	lec.position = Vector3(-4.4, 0, RD - 0.9)
	r.add_child(lec)
	Toon.cyl(lec, 0.1, 0.14, 1.0, DARK, Vector3(0, 0.5, 0))
	Toon.cyl(lec, 0.3, 0.34, 0.06, DARK, Vector3(0, 0.03, 0))
	Toon.box(lec, Vector3(0.7, 0.06, 0.5), WOOD, Vector3(0, 1.05, 0), Vector3(-20, 0, 0))
	Toon.box(lec, Vector3(0.56, 0.05, 0.4), Color("e0453a"), Vector3(0, 1.1, 0.0), Vector3(-20, 0, 0), false)
	Toon.box(lec, Vector3(0.02, 0.06, 0.4), Color("fff3a0"), Vector3(0, 1.12, 0.0), Vector3(-20, 0, 0), false)
	Toon.sign_label(lec, "Seagull Post\nCatalogue", Vector3(0, 1.5, 0), 26, GOLD)
	var cat = load("res://scripts/side_content.gd").Spot.new()
	cat.prompt = "Browse the catalogue"
	cat.interact_radius = 1.7
	cat.on_use = shop
	lec.add_child(cat)
	# decorating notebook on a little desk (right of the door)
	var desk := Node3D.new()
	desk.position = Vector3(4.4, 0, RD - 0.9)
	r.add_child(desk)
	Toon.box(desk, Vector3(1.0, 0.08, 0.6), WOOD, Vector3(0, 0.78, 0))
	for lx in [-0.42, 0.42]:
		for lz in [-0.24, 0.24]:
			Toon.box(desk, Vector3(0.07, 0.76, 0.07), DARK, Vector3(lx, 0.38, lz), Vector3.ZERO, false)
	Toon.box(desk, Vector3(0.42, 0.05, 0.32), TEAL, Vector3(-0.1, 0.84, 0), Vector3(0, 12, 0))
	Toon.box(desk, Vector3(0.03, 0.02, 0.26), Color("f4efe2"), Vector3(0.12, 0.85, 0.02), Vector3(0, 12, 0), false)
	Toon.cyl(desk, 0.015, 0.015, 0.3, Color("ffd23f"), Vector3(0.28, 0.84, 0.05), Vector3(0, 0, 80), false)
	Toon.sign_label(desk, "Decorate", Vector3(0, 1.3, 0), 30, GOLD)
	var nb = load("res://scripts/side_content.gd").Spot.new()
	nb.prompt = "Decorate the house"
	nb.interact_radius = 1.7
	nb.on_use = func() -> void: decorate(true)
	desk.add_child(nb)
	# warm lamplight
	var lamp := Node3D.new()
	lamp.position = Vector3(0, RH - 0.3, 0)
	r.add_child(lamp)
	_cutaway.append(lamp)
	Toon.cyl(lamp, 0.01, 0.01, 0.6, Color("3a2a1a"), Vector3(0, 0.0, 0), Vector3.ZERO, false)
	var shade := Toon.cyl(lamp, 0.16, 0.36, 0.3, Color("ffcf73"), Vector3(0, -0.4, 0))
	shade.material_override = Toon.mat(Color("ffcf73"), true, 1.3)
	var ol := OmniLight3D.new()
	ol.light_color = Color("ffd8a0")
	ol.light_energy = 1.6
	ol.omni_range = 11.0
	ol.omni_attenuation = 0.7
	ol.position = Vector3(0, -0.8, 0)
	lamp.add_child(ol)
	var fill := OmniLight3D.new()
	fill.light_color = Color("ffe8c8")
	fill.light_energy = 0.7
	fill.omni_range = 9.0
	fill.position = Vector3(0, 2.0, 3.0)
	r.add_child(fill)


func _window(pos: Vector3, rot_y: float) -> void:
	var w := Node3D.new()
	w.position = pos
	w.rotation_degrees.y = rot_y
	root.add_child(w)
	var g := Toon.box(w, Vector3(1.3, 1.1, 0.04), Color("9ad7f5"), Vector3(0, 0, 0.0), Vector3.ZERO, false)
	g.material_override = Toon.window_mat()
	Toon.box(w, Vector3(1.5, 0.1, 0.1), Color("fbf6ea"), Vector3(0, 0.6, 0.04), Vector3.ZERO, false)
	Toon.box(w, Vector3(1.5, 0.1, 0.18), Color("fbf6ea"), Vector3(0, -0.6, 0.08), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		Toon.box(w, Vector3(0.1, 1.3, 0.1), Color("fbf6ea"), Vector3(sx * 0.7, 0, 0.04), Vector3.ZERO, false)
	Toon.box(w, Vector3(0.05, 1.1, 0.06), Color("fbf6ea"), Vector3(0, 0, 0.05), Vector3.ZERO, false)
	Toon.box(w, Vector3(1.3, 0.05, 0.06), Color("fbf6ea"), Vector3(0, 0, 0.05), Vector3.ZERO, false)
	# curtains + rod
	Toon.cyl(w, 0.025, 0.025, 2.0, DARK, Vector3(0, 0.78, 0.14), Vector3(0, 0, 90), false)
	for sx in [-1.0, 1.0]:
		Toon.box(w, Vector3(0.36, 1.4, 0.06), Color("e0453a"), Vector3(sx * 0.86, 0.1, 0.16))
		Toon.box(w, Vector3(0.38, 0.08, 0.08), GOLD, Vector3(sx * 0.86, -0.05, 0.18), Vector3.ZERO, false)
	# flower pot on the sill
	Toon.cyl(w, 0.09, 0.07, 0.14, Color("c8643a"), Vector3(0.35, -0.5, 0.12), Vector3.ZERO, false)
	Toon.ball(w, 0.08, Color("ff8fb1"), Vector3(0.35, -0.38, 0.12), Vector3.ONE, false)


func _cursor() -> void:
	cursor_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 0.05, 1)
	cursor_mesh.mesh = bm
	cursor_mat = StandardMaterial3D.new()
	cursor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cursor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cursor_mat.albedo_color = Color(0.4, 1.0, 0.6, 0.45)
	cursor_mat.no_depth_test = true
	cursor_mesh.material_override = cursor_mat
	cursor_mesh.visible = false
	root.add_child(cursor_mesh)
	info = Label3D.new()
	info.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	info.font_size = 44
	info.outline_size = 12
	info.no_depth_test = true
	info.modulate = Color("fff3a0")
	info.visible = false
	root.add_child(info)


# ====================================================================== shop

## The Seagull Post catalogue: buy furniture for rubies (delivered to storage).
func shop() -> void:
	var page := 0
	while true:
		var avail: Array = []
		for id in CATALOGUE:
			if not owned(id):
				avail.append(id)
		if avail.is_empty():
			await Game.say([["Catalogue", "\"SOLD OUT! You have one of everything. Thank you for shopping with Seagull Post!\""]])
			return
		var per := 5
		var pages := int(ceil(avail.size() / float(per)))
		page = clampi(page, 0, pages - 1)
		var opts: Array = []
		var ids: Array = []
		for i in range(page * per, mini(avail.size(), page * per + per)):
			var d := def(str(avail[i]))
			opts.append("%s  (%s)" % [d["name"], Game.cur(int(d["price"]))])
			ids.append(avail[i])
		if pages > 1:
			opts.append("More...")
		opts.append("Close")
		var r: int = await Game.ask("Catalogue", "Seagull Post delivers! You have %s." % Game.cur(Game.glass), opts)
		if r >= 0 and r < ids.size():
			var id := str(ids[r])
			if buy(id):
				await Game.say([["Catalogue", "%s ordered! A gull drops it through the window. Put it out with the Decorate notebook." % def(id)["name"]]])
			else:
				await Game.say([["Catalogue", "Not enough %s for the %s. (%s)" % [Game.CURRENCY_NAME, def(id)["name"], Game.cur(int(def(id)["price"]))]]])
			continue
		if pages > 1 and r == ids.size():
			page = (page + 1) % pages
			continue
		return


func buy(id: String) -> bool:
	var d := def(id)
	if d.is_empty() or owned(id) or not (id in CATALOGUE):
		return false
	var price := int(d.get("price", 0))
	if Game.glass < price:
		return false
	Game.add_glass(-price)
	Game.set_flag("decor_own_" + id)
	Game.request_save()
	return true


# ====================================================================== decorate mode

func decorate(on: bool) -> void:
	if on == decorating:
		return
	decorating = on
	if on:
		Game.lock()
		held = ""
		held_from = []
		cursor = Vector2i(4, 3)
		for c in _cutaway:
			(c as Node3D).visible = false
		var cam_at := to_global(ROOM + Vector3(0, 11.5, RD + 6.5))
		if Game.rig:
			Game.rig.cine(cam_at, to_global(ROOM + Vector3(0, 0, -1.0)))
		cursor_mesh.visible = true
		info.visible = true
		_refresh_cursor()
		_show_hint(true)
		Game.clear_buffer()
	else:
		if held != "":
			_drop_back()
		cursor_mesh.visible = false
		info.visible = false
		_show_hint(false)
		for c in _cutaway:
			(c as Node3D).visible = true
		if Game.rig:
			Game.rig.end_cine()
			Game.rig.snap()
		Game.clear_buffer()
		Game.unlock_time = Game.now() + 0.3
		Game.unlock()


var _hint: CanvasLayer


func _show_hint(on: bool) -> void:
	if _hint == null:
		var UI = load("res://scripts/ui_kit.gd")
		_hint = CanvasLayer.new()
		_hint.layer = 12
		add_child(_hint)
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UI.panel(Color(0.05, 0.07, 0.18, 0.85), UI.GOLD, 14, 3, 14))
		UI.anchor(pc, 0.5, 1, -520, -150, 1040, 0)
		_hint.add_child(pc)
		var l = UI.label("", 20, Color.WHITE, 5)
		l.name = "L"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pc.add_child(l)
	_hint.visible = on
	if on:
		var l: Label = _hint.get_child(0).get_node("L")
		var pad_t := "DECORATE   Left stick / d-pad move · A pick up / place · RB rotate\nY put away · X storage (place new things) · B done"
		var key_t := "DECORATE   WASD / arrows move · Space pick up / place · R rotate\nX put away · F storage (place new things) · Esc done"
		l.text = pad_t if Game.using_pad else key_t


func _input(event: InputEvent) -> void:
	if not decorating:
		return
	if event is InputEventKey and event.pressed:
		var k: int = event.physical_keycode
		if event.echo and not (k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]):
			return
		match k:
			KEY_W, KEY_UP:
				_ev["up"] = true
			KEY_S, KEY_DOWN:
				_ev["down"] = true
			KEY_A, KEY_LEFT:
				_ev["left"] = true
			KEY_D, KEY_RIGHT:
				_ev["right"] = true
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E:
				_ev["ok"] = true
			KEY_R:
				_ev["rot"] = true
			KEY_X, KEY_DELETE:
				_ev["away"] = true
			KEY_F, KEY_TAB:
				_ev["store"] = true
			KEY_ESCAPE, KEY_BACKSPACE:
				_ev["done"] = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_ev["ok"] = true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP:
				_ev["up"] = true
			JOY_BUTTON_DPAD_DOWN:
				_ev["down"] = true
			JOY_BUTTON_DPAD_LEFT:
				_ev["left"] = true
			JOY_BUTTON_DPAD_RIGHT:
				_ev["right"] = true
			JOY_BUTTON_A:
				_ev["ok"] = true
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER:
				_ev["rot"] = true
			JOY_BUTTON_Y:
				_ev["away"] = true
			JOY_BUTTON_X:
				_ev["store"] = true
			JOY_BUTTON_B, JOY_BUTTON_START:
				_ev["done"] = true


func _stick_repeat(delta: float) -> void:
	var v := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var s := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if s.length() > v.length():
			v = s
	var dirs := {"left": v.x < -0.5, "right": v.x > 0.5, "up": v.y < -0.5, "down": v.y > 0.5}
	for k in dirs:
		if dirs[k]:
			var t: float = _repeat.get(k, -1.0)
			if t < 0.0:
				_ev[k] = true
				_repeat[k] = 0.3
			else:
				t -= delta
				if t <= 0.0:
					_ev[k] = true
					t = 0.12
				_repeat[k] = t
		else:
			_repeat[k] = -1.0


func _process(delta: float) -> void:
	_vis_t -= delta
	if _vis_t <= 0.0:
		_vis_t = 0.25
		var p = Game.player
		# the room floats high over the house: only draw it while Wren (or the camera) is in it
		var cam := get_viewport().get_camera_3d()
		root.visible = decorating or (p != null and is_instance_valid(p) and is_inside(p.global_position)) or (cam != null and is_inside(cam.global_position))
	if not decorating:
		return
	if Game.hud and Game.hud.dialog_active:
		_ev.clear()
		return
	_stick_repeat(delta)
	var ev := _ev.duplicate()
	_ev.clear()
	Game.clear_buffer()   # keep Esc / Tab away from the pause menu while decorating
	var step := Vector2i.ZERO
	if ev.get("up", false):
		step.y -= 1
	if ev.get("down", false):
		step.y += 1
	if ev.get("left", false):
		step.x -= 1
	if ev.get("right", false):
		step.x += 1
	if step != Vector2i.ZERO:
		var fp := _footprint(held, held_rot) if held != "" else Vector2i.ONE
		cursor = Vector2i(clampi(cursor.x + step.x, 0, GW - fp.x), clampi(cursor.y + step.y, 0, GD - fp.y))
		_refresh_cursor()
	if ev.get("done", false):
		decorate(false)
		return
	if ev.get("ok", false):
		action_ok()
	elif ev.get("rot", false):
		action_rotate()
	elif ev.get("away", false):
		action_away()
	elif ev.get("store", false):
		await action_storage()
	if info.visible:
		var t := Game.now()
		info.position.y = 2.2 + sin(t * 3.0) * 0.05


func action_ok() -> void:
	var UI = load("res://scripts/ui_kit.gd")
	if held == "":
		var id := at(cursor.x, cursor.y)
		if id == "":
			UI.play_ui("error")
			return
		var i := _index(id)
		held = id
		held_from = (placed[i] as Array).duplicate()
		held_rot = int(placed[i][3])
		cursor = Vector2i(int(placed[i][1]), int(placed[i][2]))
		placed.remove_at(i)
		UI.play_ui("confirm")
	else:
		if fits(held, cursor.x, cursor.y, held_rot):
			placed.append([held, cursor.x, cursor.y, held_rot])
			_pose_item(held)
			held = ""
			held_from = []
			save_layout()
			UI.play_ui("confirm")
		else:
			UI.play_ui("error")
	_refresh_cursor()


func action_rotate() -> void:
	if held == "":
		var id := at(cursor.x, cursor.y)
		if id == "":
			return
		var i := _index(id)
		var nr := (int(placed[i][3]) + 1) % 4
		if not move(id, int(placed[i][1]), int(placed[i][2]), nr):
			load("res://scripts/ui_kit.gd").play_ui("error")
	else:
		held_rot = (held_rot + 1) % 4
		var fp := _footprint(held, held_rot)
		cursor = Vector2i(clampi(cursor.x, 0, GW - fp.x), clampi(cursor.y, 0, GD - fp.y))
	_refresh_cursor()


func action_away() -> void:
	var id := held if held != "" else at(cursor.x, cursor.y)
	if id == "":
		return
	if id == held:
		held = ""
		held_from = []
		if nodes.has(id):
			(nodes[id] as Node).queue_free()
			nodes.erase(id)
		save_layout()
	else:
		remove(id)
	load("res://scripts/ui_kit.gd").play_ui("back")
	if Game.hud:
		Game.hud.toast("%s put in storage." % def(id).get("name", id), 2.0)
	_refresh_cursor()


func action_storage() -> void:
	if held != "":
		return
	var st := storage()
	if st.is_empty():
		if Game.hud:
			Game.hud.toast("Storage is empty. Buy things from the catalogue, or earn trophies out at sea!", 3.0)
		return
	var page := 0
	var per := 5
	while true:
		var pages := int(ceil(st.size() / float(per)))
		var opts: Array = []
		var ids: Array = []
		for i in range(page * per, mini(st.size(), page * per + per)):
			var id := str(st[i])
			opts.append(("★ " if is_trophy(id) else "") + str(def(id)["name"]))
			ids.append(id)
		if pages > 1:
			opts.append("More...")
		opts.append("Cancel")
		var r: int = await Game.ask("Storage", "Put out what?", opts)
		if r >= 0 and r < ids.size():
			var id := str(ids[r])
			held = id
			held_from = []
			held_rot = 0
			var fp := _footprint(id, 0)
			cursor = Vector2i(clampi(cursor.x, 0, GW - fp.x), clampi(cursor.y, 0, GD - fp.y))
			if not nodes.has(id):
				placed.append([id, cursor.x, cursor.y, 0])   # temp, so _build_item poses it
				_build_item(id)
				placed.pop_back()
			break
		if pages > 1 and r == ids.size():
			page = (page + 1) % pages
			continue
		break
	Game.clear_buffer()
	_refresh_cursor()


func _drop_back() -> void:
	if held_from.is_empty():
		if nodes.has(held):
			(nodes[held] as Node).queue_free()
			nodes.erase(held)
	else:
		placed.append(held_from)
		_pose_item(held)
	held = ""
	held_from = []
	save_layout()


func _refresh_cursor() -> void:
	var fp := _footprint(held, held_rot) if held != "" else Vector2i.ONE
	var hover := at(cursor.x, cursor.y) if held == "" else ""
	if hover != "":
		var i := _index(hover)
		fp = _footprint(hover, int(placed[i][3]))
		var c0 := _cell_center(int(placed[i][1]), int(placed[i][2]), fp)
		cursor_mesh.position = c0 + Vector3(0, 0.04, 0)
	else:
		cursor_mesh.position = _cell_center(cursor.x, cursor.y, fp) + Vector3(0, 0.04, 0)
	cursor_mesh.scale = Vector3(fp.x * CELL * 0.98, 1, fp.y * CELL * 0.98)
	var ok := true
	if held != "":
		ok = fits(held, cursor.x, cursor.y, held_rot)
		if nodes.has(held):
			var n: Node3D = nodes[held]
			n.position = _cell_center(cursor.x, cursor.y, fp) + Vector3(0, 0.35, 0)
			n.rotation.y = -held_rot * PI * 0.5
	cursor_mat.albedo_color = Color(0.4, 1.0, 0.6, 0.45) if ok else Color(1.0, 0.35, 0.35, 0.5)
	info.position = Vector3(cursor_mesh.position.x, 2.2, cursor_mesh.position.z)
	if held != "":
		info.text = "%s%s" % [def(held).get("name", held), "" if ok else "\n(won't fit here)"]
	elif hover != "":
		info.text = str(def(hover).get("name", hover))
	else:
		info.text = ""


# ====================================================================== models (all face +Z, centred, base y 0)

func _model(n: Node3D, id: String) -> void:
	match id:
		"bed":
			Toon.box(n, Vector3(1.8, 0.4, 2.8), WOOD, Vector3(0, 0.25, 0))
			Toon.box(n, Vector3(1.66, 0.24, 2.6), CREAM, Vector3(0, 0.56, 0.04))
			Toon.box(n, Vector3(1.72, 0.14, 1.7), TEAL, Vector3(0, 0.7, 0.48))
			Toon.box(n, Vector3(1.74, 0.06, 0.2), Color("f6edd6"), Vector3(0, 0.78, -0.32), Vector3.ZERO, false)
			Toon.ball(n, 0.36, Color("fbf6ea"), Vector3(0, 0.78, -0.95), Vector3(1.6, 0.45, 0.8))
			Toon.box(n, Vector3(1.96, 1.2, 0.16), DARK, Vector3(0, 0.6, -1.42))
			for sx in [-0.85, 0.85]:
				Toon.ball(n, 0.1, GOLD, Vector3(sx, 1.25, -1.42), Vector3.ONE, false)
			for k in 3:
				Toon.box(n, Vector3(0.3, 0.02, 0.3), Color("ffd23f") if k % 2 == 0 else Color("ff8fb1"), Vector3(-0.5 + k * 0.5, 0.78, 0.5 + (k % 2) * 0.4), Vector3(0, 45, 0), false)
		"table":
			Toon.cyl(n, 0.85, 0.85, 0.1, WOOD, Vector3(0, 0.78, 0))
			Toon.cyl(n, 0.86, 0.86, 0.04, Color("f6edd6"), Vector3(0, 0.84, 0), Vector3.ZERO, false)
			Toon.cyl(n, 0.09, 0.12, 0.74, DARK, Vector3(0, 0.38, 0))
			Toon.cyl(n, 0.4, 0.45, 0.06, DARK, Vector3(0, 0.03, 0))
			Toon.ball(n, 0.14, Color("e0453a"), Vector3(0.1, 0.98, 0), Vector3(1, 0.85, 1))
			Toon.cyl(n, 0.03, 0.04, 0.14, Color("e0453a"), Vector3(0.28, 1.0, 0), Vector3(0, 0, -50), false)
			Toon.ball(n, 0.05, Color("fbf6ea"), Vector3(0.1, 1.12, 0), Vector3.ONE, false)
			for k in 2:
				Toon.cyl(n, 0.06, 0.05, 0.09, Color("fbf6ea"), Vector3(-0.35 + k * 0.2, 0.9, 0.3 - k * 0.55))
		"stool":
			Toon.cyl(n, 0.3, 0.3, 0.08, WOOD, Vector3(0, 0.48, 0))
			for k in 3:
				var a := k * TAU / 3.0
				Toon.cyl(n, 0.03, 0.04, 0.46, DARK, Vector3(cos(a) * 0.18, 0.23, sin(a) * 0.18), Vector3(sin(a) * 8.0, 0, -cos(a) * 8.0), false)
			Toon.cyl(n, 0.27, 0.27, 0.04, Color("e0453a"), Vector3(0, 0.54, 0), Vector3.ZERO, false)
		"rug":
			Toon.box(n, Vector3(2.8, 0.03, 1.8), GOLD, Vector3(0, 0.02, 0), Vector3.ZERO, false)
			Toon.box(n, Vector3(2.6, 0.04, 1.6), Color("c8403a"), Vector3(0, 0.03, 0), Vector3.ZERO, false)
			for k in 4:
				Toon.box(n, Vector3(0.12, 0.045, 1.5), Color("ffd23f") if k % 2 == 0 else Color("2f7fc8"), Vector3(-0.9 + k * 0.6, 0.035, 0), Vector3.ZERO, false)
		"round_rug":
			for k in 4:
				var c: Color = [Color("2f7fc8"), Color("9ad7f5"), Color("2f7fc8"), Color("f4efe2")][k]
				Toon.cyl(n, 0.95 - k * 0.22, 0.95 - k * 0.22, 0.03 + k * 0.005, c, Vector3(0, 0.02 + k * 0.003, 0), Vector3.ZERO, false, 28)
		"shelves":
			for sx in [-0.85, 0.85]:
				Toon.box(n, Vector3(0.08, 1.6, 0.5), WOOD, Vector3(sx, 0.8, -0.2))
			for k in 3:
				Toon.box(n, Vector3(1.78, 0.06, 0.5), WOOD, Vector3(0, 0.3 + k * 0.6, -0.2))
			_books(n, Vector3(-0.6, 0.33, -0.2), 7)
			_books(n, Vector3(0.1, 0.93, -0.2), 5)
			Toon.cyl(n, 0.1, 0.1, 0.24, Color("9ad7f5"), Vector3(0.55, 0.45, -0.2))
			Toon.ball(n, 0.12, Color("ff8fb1"), Vector3(-0.45, 1.6, -0.2), Vector3(1.2, 0.6, 1.0))
			Toon.cyl(n, 0.08, 0.06, 0.16, Color("c8643a"), Vector3(0.55, 1.62, -0.2))
			Toon.ball(n, 0.1, Color("54a83c"), Vector3(0.55, 1.76, -0.2))
		"bookcase":
			Toon.box(n, Vector3(1.8, 2.1, 0.55), DARK, Vector3(0, 1.05, -0.2))
			Toon.box(n, Vector3(1.62, 1.9, 0.1), DARK.darkened(0.3), Vector3(0, 1.05, -0.43), Vector3.ZERO, false)
			for k in 4:
				Toon.box(n, Vector3(1.64, 0.05, 0.5), WOOD, Vector3(0, 0.2 + k * 0.5, -0.17), Vector3.ZERO, false)
				_books(n, Vector3(-0.7, 0.23 + k * 0.5, -0.15), 8 - k)
		"nightstand":
			Toon.box(n, Vector3(0.6, 0.55, 0.5), WOOD, Vector3(0, 0.28, -0.1))
			Toon.box(n, Vector3(0.5, 0.18, 0.04), DARK, Vector3(0, 0.3, 0.16), Vector3.ZERO, false)
			Toon.ball(n, 0.03, GOLD, Vector3(0, 0.3, 0.19), Vector3.ONE, false)
			Toon.cyl(n, 0.08, 0.1, 0.22, Color("f4efe2"), Vector3(0, 0.66, -0.1))
			var sh := Toon.cyl(n, 0.12, 0.2, 0.2, Color("ffcf73"), Vector3(0, 0.86, -0.1))
			sh.material_override = Toon.mat(Color("ffcf73"), true, 1.2)
		"chest":
			Toon.box(n, Vector3(0.84, 0.5, 0.6), Color("c08a4a"), Vector3(0, 0.25, 0))
			Toon.box(n, Vector3(0.88, 0.12, 0.64), Color("8a5a30"), Vector3(0, 0.55, 0))
			for sx in [-0.3, 0.3]:
				Toon.box(n, Vector3(0.06, 0.62, 0.66), GOLD, Vector3(sx, 0.31, 0), Vector3.ZERO, false)
			Toon.box(n, Vector3(0.08, 0.5, 0.06), Color("c49a63"), Vector3(0.2, 0.75, 0.0), Vector3(0, 0, 20))
		"armchair":
			var mc := Color("e0a830")
			Toon.box(n, Vector3(0.84, 0.36, 0.76), mc, Vector3(0, 0.26, 0.02))
			Toon.box(n, Vector3(0.84, 0.78, 0.2), mc, Vector3(0, 0.6, -0.34))
			for sx in [-0.38, 0.38]:
				Toon.box(n, Vector3(0.14, 0.5, 0.74), mc.darkened(0.12), Vector3(sx, 0.4, 0.0))
			Toon.box(n, Vector3(0.6, 0.12, 0.56), Color("fff3a0"), Vector3(0, 0.48, 0.06))
			Toon.ball(n, 0.16, Color("2aa198"), Vector3(0.2, 0.62, -0.18), Vector3(1.1, 1.0, 0.5))
		"fern":
			Toon.cyl(n, 0.22, 0.16, 0.34, Color("c8643a"), Vector3(0, 0.17, 0))
			for k in 7:
				var a := k * TAU / 7.0
				Toon.ball(n, 0.16, Color("46963a") if k % 2 == 0 else Color("54a83c"), Vector3(cos(a) * 0.18, 0.5 + (k % 3) * 0.07, sin(a) * 0.18), Vector3(0.7, 1.6, 0.7))
		"sunflowers":
			Toon.cyl(n, 0.2, 0.15, 0.3, Color("2f7fc8"), Vector3(0, 0.15, 0))
			for k in 3:
				var off := Vector3(-0.12 + k * 0.12, 0, (k % 2) * 0.08)
				var hgt := 0.7 + k * 0.12
				Toon.cyl(n, 0.02, 0.02, hgt, Color("46963a"), off + Vector3(0, 0.3 + hgt * 0.5, 0), Vector3.ZERO, false)
				Toon.cyl(n, 0.14, 0.14, 0.04, Color("ffd23f"), off + Vector3(0, 0.3 + hgt, 0.02), Vector3(80, 0, 0))
				Toon.cyl(n, 0.07, 0.07, 0.05, Color("6b4423"), off + Vector3(0, 0.3 + hgt, 0.04), Vector3(80, 0, 0), false)
		"floor_lamp":
			Toon.cyl(n, 0.22, 0.24, 0.05, DARK, Vector3(0, 0.03, 0))
			Toon.cyl(n, 0.03, 0.03, 1.5, DARK, Vector3(0, 0.78, 0), Vector3.ZERO, false)
			var fl := Toon.cyl(n, 0.18, 0.32, 0.34, Color("ffcf73"), Vector3(0, 1.6, 0))
			fl.material_override = Toon.mat(Color("ffcf73"), true, 1.4)
		"toy_boat":
			_plinth(n, 0.5, Color("8fb8c9"))
			Toon.box(n, Vector3(0.22, 0.12, 0.55), Color("e0453a"), Vector3(0, 0.62, 0))
			Toon.box(n, Vector3(0.2, 0.05, 0.5), Color("f4efe2"), Vector3(0, 0.7, 0), Vector3.ZERO, false)
			Toon.cyl(n, 0.012, 0.012, 0.42, DARK, Vector3(0, 0.92, 0), Vector3.ZERO, false)
			Toon.add_mesh(n, Toon.prism_mesh(Vector3(0.02, 0.34, 0.28)), Color("fbf6ea"), Vector3(0, 0.93, 0.08))
		"fishbowl":
			_plinth(n, 0.55, WOOD)
			var gb := Toon.ball(n, 0.24, Color(0.7, 0.9, 1.0), Vector3(0, 0.8, 0), Vector3(1, 0.9, 1), false)
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color(0.7, 0.92, 1.0, 0.35)
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gm.roughness = 0.1
			gb.material_override = gm
			Toon.ball(n, 0.06, Color("ff8a2a"), Vector3(0.04, 0.78, 0.02), Vector3(1.4, 1, 0.6), false)
			Toon.ball(n, 0.035, Color("ff8a2a"), Vector3(-0.06, 0.78, 0.02), Vector3(0.6, 1.2, 0.3), false)
			Toon.cyl(n, 0.12, 0.12, 0.03, Color("ffd23f"), Vector3(0, 0.6, 0), Vector3.ZERO, false)
		"globe":
			Toon.cyl(n, 0.2, 0.24, 0.05, DARK, Vector3(0, 0.03, 0))
			Toon.cyl(n, 0.03, 0.03, 0.5, DARK, Vector3(0, 0.3, 0), Vector3.ZERO, false)
			Toon.ball(n, 0.28, Color("2f7fc8"), Vector3(0, 0.84, 0))
			for k in 4:
				var a := k * 1.7
				Toon.ball(n, 0.09, Color("54a83c"), Vector3(cos(a) * 0.22, 0.84 + sin(k * 2.3) * 0.12, sin(a) * 0.22), Vector3(1.0, 0.6, 1.0), false)
			Toon.add_mesh(n, Toon.torus_mesh(0.3, 0.33), GOLD, Vector3(0, 0.84, 0), Vector3(90, 0, 20))
		"wardrobe":
			Toon.box(n, Vector3(1.7, 2.1, 0.7), Color("c08a4a"), Vector3(0, 1.08, -0.1))
			Toon.box(n, Vector3(1.8, 0.12, 0.78), Color("8a5a30"), Vector3(0, 2.18, -0.1))
			Toon.box(n, Vector3(0.03, 1.8, 0.02), DARK, Vector3(0, 1.05, 0.26), Vector3.ZERO, false)
			for sx in [-0.12, 0.12]:
				Toon.ball(n, 0.04, GOLD, Vector3(sx, 1.1, 0.28), Vector3.ONE, false)
			for sx in [-0.42, 0.42]:
				Toon.box(n, Vector3(0.5, 0.6, 0.02), Color("d8a868"), Vector3(sx, 1.5, 0.26), Vector3.ZERO, false)
		"gull_plush":
			Toon.ball(n, 0.24, Color("fbf6ea"), Vector3(0, 0.22, 0), Vector3(1.0, 0.9, 1.2))
			Toon.ball(n, 0.15, Color("fbf6ea"), Vector3(0, 0.48, 0.12))
			Toon.ball(n, 0.06, Color("f28a1e"), Vector3(0, 0.46, 0.27), Vector3(0.8, 0.6, 1.4), false)
			for sx in [-0.06, 0.06]:
				Toon.ball(n, 0.022, Color("1d2540"), Vector3(sx, 0.52, 0.24), Vector3.ONE, false)
			for sx in [-1.0, 1.0]:
				Toon.ball(n, 0.12, Color("9aa4b0"), Vector3(sx * 0.22, 0.26, -0.02), Vector3(0.35, 0.8, 1.3))
		"piano":
			Toon.box(n, Vector3(1.6, 1.2, 0.5), Color("3a2a3a"), Vector3(0, 0.6, -0.15))
			Toon.box(n, Vector3(1.5, 0.08, 0.32), Color("fbf6ea"), Vector3(0, 0.78, 0.22), Vector3.ZERO, false)
			for k in 10:
				if k % 7 != 2 and k % 7 != 6:
					Toon.box(n, Vector3(0.05, 0.05, 0.16), Color("1d1622"), Vector3(-0.66 + k * 0.145, 0.84, 0.16), Vector3.ZERO, false)
			Toon.box(n, Vector3(1.5, 0.06, 0.4), Color("3a2a3a"), Vector3(0, 0.72, 0.2))
			Toon.box(n, Vector3(0.5, 0.36, 0.04), Color("fbf6ea"), Vector3(0, 1.36, 0.08), Vector3(-12, 0, 0), false)
			Toon.ball(n, 0.06, Color("ffd23f"), Vector3(0.55, 1.26, -0.1), Vector3.ONE, false)
		"barrel":
			Toon.cyl(n, 0.32, 0.32, 0.86, Color("a8743f"), Vector3(0, 0.43, 0))
			for y in [0.15, 0.71]:
				Toon.cyl(n, 0.335, 0.335, 0.06, Color("5a5a66"), Vector3(0, y, 0), Vector3.ZERO, false)
			Toon.cyl(n, 0.3, 0.3, 0.03, Color("8a5a30"), Vector3(0, 0.87, 0), Vector3.ZERO, false)
		# ------------------------------------------------ trophies
		"trophy_galecrag":
			_plinth(n, 0.55, Color("dfe8ee"))
			for k in 3:
				Toon.add_mesh(n, Toon.torus_mesh(0.06 + k * 0.06, 0.1 + k * 0.06), Color("bfe9ff"), Vector3(0, 0.7 + k * 0.14, 0), Vector3(0, k * 30, 0))
			var g := Toon.ball(n, 0.08, Color("f4fbff"), Vector3(0, 1.1, 0), Vector3.ONE, false)
			g.material_override = Toon.mat(Color("f4fbff"), false, 1.5)
			_plaque(n, "GALECRAG")
		"trophy_thornwood":
			_plinth(n, 0.55, Color("dfe8ee"))
			Toon.cyl(n, 0.03, 0.03, 0.4, Color("46963a"), Vector3(0, 0.75, 0), Vector3.ZERO, false)
			for k in 5:
				var a := k * TAU / 5.0
				Toon.ball(n, 0.1, Color("ff5a8a"), Vector3(cos(a) * 0.12, 1.0, sin(a) * 0.12), Vector3(1, 0.5, 1))
			var c := Toon.ball(n, 0.07, Color("ffd23f"), Vector3(0, 1.03, 0), Vector3.ONE, false)
			c.material_override = Toon.mat(Color("ffd23f"), false, 1.0)
			_plaque(n, "THORNWOOD")
		"trophy_embermaw":
			_plinth(n, 0.55, Color("dfe8ee"))
			var e := Toon.add_mesh(n, Toon.sphere_mesh(0.16, 0.42, 6, 3), Color("ff7a2a"), Vector3(0, 0.82, 0))
			e.material_override = Toon.mat(Color("ff7a2a"), true, 1.6)
			_plaque(n, "EMBERMAW")
		"gloam_feather":
			_plinth(n, 0.4, DARK)
			var case_m := StandardMaterial3D.new()
			case_m.albedo_color = Color(0.8, 0.9, 1.0, 0.22)
			case_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var cb := Toon.box(n, Vector3(0.5, 0.7, 0.5), Color.WHITE, Vector3(0, 0.75, 0), Vector3.ZERO, false)
			cb.material_override = case_m
			Toon.ball(n, 0.1, Color("3a1f5a"), Vector3(0, 0.75, 0), Vector3(0.6, 3.0, 0.25))
			var fe := Toon.ball(n, 0.04, Color("b45cff"), Vector3(0, 0.95, 0.02), Vector3(1, 2.0, 0.5), false)
			fe.material_override = Toon.mat(Color("b45cff"), false, 1.2)
		"pearl_case":
			_plinth(n, 0.5, Color("3a2a5a"))
			Toon.box(n, Vector3(0.7, 0.1, 0.5), Color("5a2a7a"), Vector3(0, 0.56, 0))
			var got := 0
			for k in Story.DISCO_PEARLS.size():
				var on := Game.flag("dp_" + str(Story.DISCO_PEARLS[k]))
				var px := -0.24 + (k % 4) * 0.16
				var pz := -0.08 + (k / 4) * 0.16
				if on:
					got += 1
					var pb := Toon.ball(n, 0.06, Color("f4f0ff"), Vector3(px, 0.66, pz), Vector3.ONE, false)
					pb.material_override = Toon.mat(Color("f4f0ff"), false, 0.8)
				else:
					Toon.cyl(n, 0.05, 0.05, 0.02, Color("2a1a3a"), Vector3(px, 0.62, pz), Vector3.ZERO, false)
			_plaque(n, "DISCO %d/%d" % [got, Story.DISCO_PEARLS.size()])
		"zoo_passport":
			_easel(n)
			Toon.box(n, Vector3(0.46, 0.56, 0.04), Color("54a83c"), Vector3(0, 0.9, 0.02), Vector3(-12, 0, 0))
			for k in 4:
				Toon.cyl(n, 0.05, 0.05, 0.02, [Color("e0453a"), Color("2f7fc8"), Color("ffd23f"), Color("b45cff")][k], Vector3(-0.1 + (k % 2) * 0.2, 0.98 - (k / 2) * 0.18, 0.06), Vector3(78, 0, 0), false)
			Toon.sign_label(n, "ZOO", Vector3(0, 1.2, 0.08), 22, Color.WHITE)
		"sandcastle_cup":
			_plinth(n, 0.45, Color("f2dc9b"))
			Toon.cyl(n, 0.2, 0.08, 0.3, GOLD, Vector3(0, 0.62, 0))
			Toon.cyl(n, 0.05, 0.05, 0.1, GOLD, Vector3(0, 0.5, 0), Vector3.ZERO, false)
			for sx in [-1.0, 1.0]:
				Toon.add_mesh(n, Toon.torus_mesh(0.05, 0.08), GOLD, Vector3(sx * 0.2, 0.66, 0), Vector3(90, 0, 0))
			Toon.cyl(n, 0.08, 0.06, 0.12, Color("e0453a"), Vector3(0, 0.84, 0))
			_plaque(n, "SANDCASTLE CUP")
		"hat_rack":
			Toon.cyl(n, 0.05, 0.06, 1.7, DARK, Vector3(0, 0.85, 0))
			Toon.cyl(n, 0.3, 0.34, 0.06, DARK, Vector3(0, 0.03, 0))
			var hats: Array = Story.cosmetics_owned()
			for k in mini(hats.size(), 6):
				var a := k * TAU / 6.0
				var h := Node3D.new()
				h.position = Vector3(cos(a) * 0.24, 1.0 + (k % 3) * 0.3, sin(a) * 0.24)
				h.scale = Vector3.ONE * 0.6
				n.add_child(h)
				load("res://scripts/side_cosmetics.gd").build(h, str(hats[k]))
		"photo_frame":
			_easel(n)
			Toon.box(n, Vector3(0.66, 0.46, 0.05), Color("c49a63"), Vector3(0, 0.9, 0.0), Vector3(-12, 0, 0))
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.56, 0.36)
			q.mesh = qm
			q.position = Vector3(0, 0.9, 0.035)
			q.rotation_degrees = Vector3(-12, 0, 0)
			var pmat := StandardMaterial3D.new()
			pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pmat.albedo_color = Color("f4efe2")
			var tex := _photo_tex()
			if tex != null:
				pmat.albedo_texture = tex
				pmat.albedo_color = Color.WHITE
			q.material_override = pmat
			n.add_child(q)
		"ship_bottle":
			_plinth(n, 0.45, WOOD)
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.6, 0.9, 0.75, 0.3)
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var bt := Toon.add_mesh(n, Toon.capsule_mesh(0.14, 0.6), Color.WHITE, Vector3(0, 0.62, 0), Vector3(90, 0, 0), false)
			bt.material_override = bm
			Toon.box(n, Vector3(0.1, 0.05, 0.3), DARK, Vector3(0, 0.56, 0), Vector3.ZERO, false)
			Toon.add_mesh(n, Toon.prism_mesh(Vector3(0.01, 0.14, 0.12)), Color("fbf6ea"), Vector3(0, 0.66, 0.0))
			Toon.cyl(n, 0.05, 0.05, 0.06, Color("c49a63"), Vector3(0, 0.62, 0.34), Vector3(90, 0, 0), false)
		"race_ribbon":
			_easel(n)
			Toon.box(n, Vector3(0.5, 0.5, 0.04), Color("fbf6ea"), Vector3(0, 0.9, 0.0), Vector3(-12, 0, 0))
			Toon.cyl(n, 0.13, 0.13, 0.03, Color("2f7fc8"), Vector3(0, 0.95, 0.04), Vector3(78, 0, 0), false)
			Toon.cyl(n, 0.07, 0.07, 0.035, GOLD, Vector3(0, 0.95, 0.05), Vector3(78, 0, 0), false)
			for sx in [-0.05, 0.05]:
				Toon.box(n, Vector3(0.06, 0.2, 0.01), Color("2f7fc8"), Vector3(sx, 0.78, 0.07), Vector3(-12, 0, sx * 200.0), false)
		"rook_portrait":
			_easel(n)
			Toon.box(n, Vector3(0.5, 0.6, 0.04), GOLD, Vector3(0, 0.92, 0.0), Vector3(-12, 0, 0))
			Toon.box(n, Vector3(0.42, 0.52, 0.02), Color("8fc4ff"), Vector3(0, 0.92, 0.03), Vector3(-12, 0, 0), false)
			Toon.cyl(n, 0.11, 0.11, 0.02, Color("f7cfa8"), Vector3(0, 0.96, 0.05), Vector3(78, 0, 0), false)
			Toon.cyl(n, 0.12, 0.12, 0.02, Color("9a3f1c"), Vector3(0, 1.04, 0.045), Vector3(78, 0, 0), false)
			Toon.box(n, Vector3(0.3, 0.14, 0.02), Color("2b4a8a"), Vector3(0, 0.78, 0.045), Vector3(-12, 0, 0), false)
		"trivia_trophy":
			_plinth(n, 0.5, Color("dfe8ee"))
			Toon.cyl(n, 0.16, 0.08, 0.22, GOLD, Vector3(0, 0.62, 0))
			Toon.ball(n, 0.15, Color("ff8fb1"), Vector3(0, 0.86, 0), Vector3(1.1, 0.9, 1.0))
			Toon.cyl(n, 0.015, 0.015, 0.14, Color("46963a"), Vector3(0, 1.04, 0), Vector3.ZERO, false)
			Toon.ball(n, 0.05, Color("54a83c"), Vector3(0.04, 1.11, 0), Vector3(1.4, 0.5, 0.8), false)
			_plaque(n, "BRAIN SPROUTS")
		_:
			if id.begins_with("xt_trophy_"):
				preload("res://scripts/isle_extras_trophies.gd").model(n, id)   # islandcontent agent
			elif id.begins_with("vr_"):
				preload("res://scripts/veggie_rescue_keepsake.gd").model(n, id)   # veggie rescue agent


func _books(n: Node3D, start: Vector3, count: int) -> void:
	var cols := [Color("e0453a"), Color("2f7fc8"), Color("ffd23f"), Color("54a83c"), Color("b45cff"), Color("f28a1e")]
	var x := 0.0
	for k in count:
		var h := 0.34 + float((k * 7) % 5) * 0.03
		var w := 0.09 + float((k * 3) % 3) * 0.02
		Toon.box(n, Vector3(w, h, 0.3), cols[k % cols.size()], start + Vector3(x + w * 0.5, h * 0.5, 0), Vector3(0, 0, 6.0 if k == count - 1 else 0.0), false)
		x += w + 0.01


func _plinth(n: Node3D, h: float, c: Color) -> void:
	Toon.box(n, Vector3(0.52, h, 0.52), c, Vector3(0, h * 0.5, 0))
	Toon.box(n, Vector3(0.6, 0.06, 0.6), c.darkened(0.2), Vector3(0, h, 0), Vector3.ZERO, false)
	Toon.box(n, Vector3(0.6, 0.06, 0.6), c.darkened(0.2), Vector3(0, 0.03, 0), Vector3.ZERO, false)


func _plaque(n: Node3D, text: String) -> void:
	Toon.box(n, Vector3(0.34, 0.1, 0.02), GOLD, Vector3(0, 0.3, 0.27), Vector3.ZERO, false)
	var l := Label3D.new()
	l.text = text
	l.font_size = 18
	l.pixel_size = 0.0025
	l.modulate = Color("3a2a1a")
	l.outline_size = 0
	l.position = Vector3(0, 0.3, 0.285)
	n.add_child(l)


func _easel(n: Node3D) -> void:
	for sx in [-0.18, 0.18]:
		Toon.cyl(n, 0.025, 0.025, 1.2, DARK, Vector3(sx, 0.6, 0.05), Vector3(-8, 0, sx * -30.0), false)
	Toon.cyl(n, 0.025, 0.025, 1.1, DARK, Vector3(0, 0.55, -0.15), Vector3(16, 0, 0), false)
	Toon.box(n, Vector3(0.5, 0.04, 0.08), DARK, Vector3(0, 0.62, 0.06), Vector3.ZERO, false)


func _photo_tex() -> Texture2D:
	var path := str(Game.flags.get("photo_frame", ""))
	if path == "" or not FileAccess.file_exists(path):
		var pm = load("res://scripts/photo_mode.gd").inst()
		path = pm.latest_photo() if pm != null else ""
	if path == "" or not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.resize(384, maxi(1, int(384.0 * img.get_height() / maxf(1.0, img.get_width()))), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)


## Refresh trophies that show live progress (pearls, hats, photo) when Wren walks in.
func refresh_live() -> void:
	for id in ["pearl_case", "hat_rack", "photo_frame"]:
		if _index(id) >= 0:
			_build_item(id)
