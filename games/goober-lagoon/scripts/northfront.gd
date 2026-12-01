extends Node3D
## THE NORTHERN FRONT (northfront agent): three SECRET squares in a new chart
## row north of row 0, above columns 1..3, cells (1,-1) (2,-1) (3,-1):
##   world x -480..480, z -1120..-800 (north is -Z).
##   (1,-1) Citadel Shellmont     the Shellguard's giant stone-turtle citadel
##   (2,-1) Sparklebash Fields    every cute medieval battle at once, walk + sail
##   (3,-1) Honkhaven             the Honking Armada's war-harbour + castle
## Hidden (and Grumbletide guards the old edge) until Wren first goes ashore
## at Fort Turtlebury: flag FLAG, a short cine reveal (Old Rudder spots smoke
## and flares on the northern horizon). leviathan_edge.gd then lets boats into
## the strip (NORTH_X / NORTH_Z) and still guards its outer edges.
## Perf: each square is its own perf_cull root, statics are baked, soldiers
## and effects are MultiMeshes, no lights; a square simulates only while the
## camera is within ACTIVE m. Checks: northfront_steps.gd (side_steps.gd).

const Cine = preload("res://scripts/cine.gd")
const CitadelScript = preload("res://scripts/northfront_citadel.gd")
const FieldScript = preload("res://scripts/northfront_field.gd")
const HarbourScript = preload("res://scripts/northfront_harbour.gd")

const FLAG := "north_front_open"
const ROW := -1
const CELLS := [Vector2i(1, -1), Vector2i(2, -1), Vector2i(3, -1)]
const NAMES := ["Citadel Shellmont", "Sparklebash Fields", "Honkhaven"]
const ACTIVE := 390.0          # a square simulates while the camera is this close
const CRANK_LINES := {
	Vector2i(1, -1): "Citadel Shellmont. The turtles built a castle shaped like a TURTLE. Inside a turtle. It's turtles all the way down, Wren.",
	Vector2i(2, -1): "Sparklebash Fields. Knights, kites, wizards, catapults... it's every battle at once! Stay in the channel and keep your head down. My head is my whole body.",
	Vector2i(3, -1): "Honkhaven. Home port of the Honking Armada. Smells like bread crusts and ambition.",
}

var world
var citadel     # northfront_citadel.gd
var field       # northfront_field.gd
var harbour     # northfront_harbour.gd
var cells: Array = []
var open := false
var reveal_busy := false
var reveal_t := 0.0             # > 0: keep the squares simulating (cine)
var _sil_store: Array = []
var _sil_done := false
var _chk := 0.0
var tour := false               # --perf / --shot: never auto-reveal
var _dwell := 0.0               # seconds Wren has stood ashore at Fort Turtlebury
var _last_cell := Vector2i(-9, -9)


static func is_open() -> bool:
	return Game.flag(FLAG)


## World rectangle of the new row (x, z): for the leviathan, map, tests.
static func strip_rect() -> Rect2:
	return Rect2(-Game.CELL * 1.5, -Game.CELL * 3.5, Game.CELL * 3.0, Game.CELL)


func build(w) -> void:
	for st in build_steps(w):
		(st as Callable).call()


## Boot time: build() in pieces, one square each (a staged boot runs one per frame).
func build_steps(w) -> Array:
	return [_build_head.bind(w), _build_square.bind(0), _build_square.bind(1), _build_square.bind(2), _build_tail]


func _build_head(w) -> void:
	world = w
	# perf / screenshot tours teleport Wren around: no reveal cutscene there
	var args := " ".join(OS.get_cmdline_user_args())
	tour = args.contains("--perf") or args.contains("--shot=")
	name = "NorthFront"
	set_meta("cull_root", true)
	visible = is_open()   # (staged boot: hidden and idle while the squares build)
	set_process(false)
	for i in 3:
		var c: Vector2i = CELLS[i]
		Game.island_names[c] = NAMES[i]
		Game.add_island_spot(NAMES[i], Game.cell_center(c.x, c.y), 170.0)
		Game.island_kinds[c] = "siege"


func _build_square(i: int) -> void:
	match i:
		0:
			citadel = CitadelScript.new()
			citadel.position = Game.cell_center(1, ROW)
			add_child(citadel)
			citadel.build(world, self)
		1:
			field = FieldScript.new()
			field.position = Game.cell_center(2, ROW)
			add_child(field)
			field.build(world, self)
		2:
			harbour = HarbourScript.new()
			harbour.position = Game.cell_center(3, ROW)
			add_child(harbour)
			harbour.build(world, self)


func _build_tail() -> void:
	cells = [citadel, field, harbour]
	open = is_open()
	visible = open
	set_process(true)


func _process(delta: float) -> void:
	if not _sil_done:
		_sil_done = true
		_hide_silhouettes()
	if not open:
		if is_open():
			_apply_open()
		else:
			_chk -= delta
			if _chk <= 0.0:
				_chk = 0.25
				# a short dwell: a real landing, not a test teleport passing through
				_dwell = _dwell + 0.25 if _landed_at_fort() else 0.0
				if _dwell >= 1.5 and not tour:
					reveal()
		return
	reveal_t = maxf(0.0, reveal_t - delta)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	for c in cells:
		var d := Vector2(cp.x - c.global_position.x, cp.z - c.global_position.z).length()
		var on: bool = (d < ACTIVE or reveal_t > 0.0) and c.is_visible_in_tree()
		if on:
			c.tick(minf(delta, 0.1), d)
		elif c.active:
			c.sleep()
	_crank_lines()


## The first time Old Rudder sails into each new square.
func _crank_lines() -> void:
	var p = Game.player
	if p == null or not p.in_boat or Game.lock_count > 0:
		return
	var cell := Game.cell_of(p.global_position)
	if cell == _last_cell:
		return
	_last_cell = cell
	var key := "ck_nf_%d" % cell.x
	if cell.y == ROW and CRANK_LINES.has(cell) and not Game.flag(key) and Game.hud:
		Game.set_flag(key)
		Game.hud.toast("Old Rudder: " + str(CRANK_LINES[cell]), 6.0)


# ================================================================== unlock

## Wren standing on Fort Turtlebury's island (not in the boat, not swimming).
func _landed_at_fort() -> bool:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat or bool(p.get("swimming")):
		return false
	if Game.lock_count > 0 or Game.hud == null or Game.hud.dialog_active or bool(Game.hud.get("title_open")):
		return false
	var bi = world.get("battle_isle") if world != null else null
	if bi == null or not is_instance_valid(bi):
		return false
	var l: Vector3 = bi.to_local(p.global_position)
	return Vector2(l.x - bi.ISLE_C.x, l.z - bi.ISLE_C.z).length() < bi.ISLE_R and l.y > 0.6 and p.is_on_floor()


func _apply_open() -> void:
	open = true
	visible = true
	for e in _sil_store:
		if Game.main and "silhouettes" in Game.main:
			Game.main.silhouettes.append(e)
	_sil_store.clear()
	var pc = Game.main.get_node_or_null("PerfCull") if Game.main else null
	if pc:
		pc.recheck = 0.0
		pc.sig = -1


func _hide_silhouettes() -> void:
	if open or Game.main == null or not ("silhouettes" in Game.main):
		return
	var keep: Array = []
	for e in Game.main.silhouettes:
		var c: Vector3 = e[1]
		if c.z < -Game.CELL * 2.5:
			(e[0] as Node3D).visible = false
			_sil_store.append(e)
		else:
			keep.append(e)
	Game.main.silhouettes = keep


## Tests: back to the locked state (as before the first landing).
func debug_lock() -> void:
	Game.flags.erase(FLAG)
	open = false
	visible = false
	_dwell = 0.0
	for c in cells:
		if c.active:
			c.sleep()


## Unlock + the reveal beat: smoke and flares on the northern horizon.
func reveal(skip_cine: bool = false) -> void:
	if reveal_busy or open:
		return
	reveal_busy = true
	Game.set_flag(FLAG)
	_apply_open()
	if skip_cine:
		reveal_busy = false
		return
	Game.lock()
	reveal_t = 16.0
	var fort: Vector3 = Game.cell_center(2, 0)
	var fc: Vector3 = field.global_position
	Cine.begin(self)
	Cine.dolly(fort + Vector3(-36, 26, -48), fort + Vector3(-20, 30, -110), fc + Vector3(0, 18, 0), fc + Vector3(0, 30, -40), 7.0, 52.0, 34.0)
	field.reveal_salvo()
	await Cine.hold(1.6)
	await Game.say([
		["Old Rudder", "(from the harbour) Wren! WREN! Look NORTH! Smoke on the horizon! And flares! Hundreds of them!"],
		["Old Rudder", "That's past the edge of the chart. Past HIM. The big grumpy noodle never lets anyone up there..."],
	])
	Cine.orbit(fc, 250.0, 70.0, -0.15, 0.15, 5.0, 46.0, 10.0)
	citadel.reveal_salvo()
	harbour.reveal_salvo()
	await Cine.hold(2.4)
	await Game.say([
		["Grumbletide", "(far away, a rumble) Hrrrm. Turtles. Geese. Glitter. ...FINE. The north waters are open. Mind the edges, little sailor."],
		["Old Rudder", "Did the sea serpent just GIVE US PERMISSION? I've never felt so seen. And so scared."],
	])
	Cine.end()
	Game.unlock()
	reveal_busy = false
	if Game.hud:
		Game.hud.toast("New waters! The NORTHERN FRONT is on your chart, north of Fort Turtlebury.", 6.0)


# ================================================================== views

func debug_views() -> Array:
	if "--shot=" in " ".join(OS.get_cmdline_user_args()) and not is_open():
		Game.set_flag(FLAG)
		_apply_open()
	var out: Array = []
	out.append_array(citadel.debug_views())
	out.append_array(field.debug_views())
	out.append_array(harbour.debug_views())
	return out


## --perf views: [name, pos, yaw, pitch, boat]
func perf_views() -> Array:
	return [
		["nf_field_sea", field.global_position + Vector3(0, 0, 150), 0.0, -0.1, true],
		["nf_field_foot", field.foot_point(), PI * 0.5, -0.15, false],
		["nf_field_night", field.global_position + Vector3(0, 0, 60), 0.0, -0.05, true],
		["nf_citadel", citadel.global_position + Vector3(150, 0, 30), PI * 0.5 - 0.2, -0.08, true],
		["nf_harbour", harbour.global_position + Vector3(-150, 0, 20), -PI * 0.5 + 0.2, -0.08, true],
	]
