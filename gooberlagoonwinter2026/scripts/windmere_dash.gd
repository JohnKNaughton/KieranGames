extends Node3D
## THE SKY ROAD DASH: a rooftop race from Gull Square to the cathedral summit.
## Glowing rings mark the way (current = gold, the next two = white); the route
## is worked out from the real rooftop graph (windmere_routes.gd, "easy" jumps
## only), so it always fits Wren's moves. Never touches the street again.
## windmere.gd adds this as "SkyRoadDash" and calls setup(wm, parkour, start).
## Rewards: first finish +30 rubies, beating par +50 (once). Best time kept.

const Toon = preload("res://scripts/toon.gd")
const SideScript = preload("res://scripts/side_content.gd")
const Routes = preload("res://scripts/windmere_routes.gd")
const MG = preload("res://scripts/minigame_ui.gd")
const TITLE := "Sky Road Dash"
const RING_R := 1.9

var wm: Node3D
var pk
var start_at := Vector3.ZERO     # local: the start spot (street)
var spot
var route: Array = []            # plat indices
var rings: Array = []            # Vector3 local ring centres
var ring_dirs: Array = []        # Vector3 travel direction at each ring
var par := 60.0
var running := false
var t := 0.0
var next := 0
var shown: Array = []            # 3 ring meshes
var finished := 0                # for tests


func setup(w: Node3D, parkour, at: Vector3) -> void:
	wm = w
	pk = parkour
	start_at = at
	name = "SkyRoadDash"
	spot = SideScript.Spot.new()
	spot.prompt = "Start the Sky Road Dash"
	spot.position = at
	spot.interact_radius = 2.4
	spot.on_use = start
	spot.can = func(): return not running
	wm.add_child(spot)
	# a starting line + a little arch with a sign
	var holder := Node3D.new()
	holder.position = at
	add_child(holder)
	for s in [-1.0, 1.0]:
		Toon.cyl(holder, 0.1, 0.12, 3.2, Color("fbf6ea"), Vector3(s * 1.6, 1.6, 0))
	Toon.box(holder, Vector3(3.6, 0.5, 0.15), Color("e0453a"), Vector3(0, 3.2, 0))
	for i in 6:
		Toon.box(holder, Vector3(0.5, 0.03, 0.5), Color("2b2f45") if i % 2 == 0 else Color("fbf6ea"), Vector3(-1.25 + i * 0.5, 0.03, 0), Vector3.ZERO, false)
	holder.rotation.y = atan2(wm.CC.x - at.x, wm.CC.z - at.z) + PI * 0.5
	preload("res://scripts/gfx_mesh.gd").bake(holder)
	Toon.sign_label(wm, "SKY ROAD DASH\n(rooftops to the cathedral!)", at + Vector3(0, 4.2, 0), 34, Color("ffd23f"))
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = Toon.torus_mesh(RING_R - 0.25, RING_R)
		m.material_override = Toon.mat(Color("ffd23f") if i == 0 else Color("fbf6ea"), false, 1.6 if i == 0 else 0.6)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		shown.append(m)
	load("res://scripts/activities.gd").register("Windmere", "Sky Road Dash", "wm_dash_done", "")
	load("res://scripts/activities.gd").register("Windmere", "Sky Road Dash: beat par", "wm_dash_par", "")


## Work the route out (once): rings every few hops + every bridge, the last on the summit.
func _plan() -> void:
	if not rings.is_empty():
		return
	route = Routes.summit_route(pk, start_at)
	var last := Vector3.INF
	var dist := 0.0
	var prev := start_at
	for n in route.size():
		var pl: Dictionary = pk.plats[route[n]]
		var top: Vector3 = pl["top"]
		dist += prev.distance_to(top)
		prev = top
		var want: bool = n == route.size() - 1 or (last == Vector3.INF and n >= 1) or (last != Vector3.INF and top.distance_to(last) > 11.0) or (pl["kind"] == "bridge" and last != Vector3.INF and top.distance_to(last) > 7.0)
		if want:
			rings.append(top + Vector3(0, 1.3, 0))
			last = top
	for i in rings.size():
		var a: Vector3 = rings[i - 1] if i > 0 else start_at
		var b: Vector3 = rings[i]
		var d := b - a
		d.y = 0
		ring_dirs.append(d.normalized() if d.length() > 0.1 else Vector3.FORWARD)
	par = snappedf(dist / 3.6 + 15.0, 5.0)


func start() -> void:
	_plan()
	if rings.is_empty() or running:
		return
	running = true
	t = 0.0
	next = 0
	MG.start(TITLE, "Follow the gold rings across the rooftops to the cathedral! Par: %d s" % int(par), [["move", "Run"], ["jump", "Jump"]])
	_show()


func _show() -> void:
	for i in 3:
		var m: MeshInstance3D = shown[i]
		var k := next + i
		m.visible = running and k < rings.size()
		if m.visible:
			var d: Vector3 = ring_dirs[k]
			m.position = rings[k]
			m.basis = Basis.looking_at(d, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)


func stop() -> void:
	running = false
	_show()
	MG.score("")


func _process(delta: float) -> void:
	if not running:
		return
	t += delta
	if t > maxf(par * 4.0, 240.0):
		stop()
		Game.hud.toast("The Sky Road Dash timed out. The pigeons got bored. Try again from Gull Square!", 3.0)
		return
	var p = Game.player
	if p == null:
		return
	var lp: Vector3 = wm.to_local(p.global_position) + Vector3(0, 0.9, 0)
	var rc: Vector3 = rings[next]
	if Vector2(lp.x - rc.x, lp.z - rc.z).length() < RING_R + 0.4 and absf(lp.y - rc.y) < 2.2:
		next += 1
		Sfx.play("glass", 0.02, 3.0 + next * 0.3)
		if next >= rings.size():
			_finish()
			return
		_show()
	(shown[0] as Node3D).rotate_object_local(Vector3.UP, delta * 2.0)
	MG.score("%s  %.1f s   ring %d / %d" % [TITLE, t, next, rings.size()])


func _finish() -> void:
	running = false
	_show()
	finished += 1
	var best: float = float(Game.flags.get("wm_dash_best", 0.0))
	var new_best := best <= 0.0 or t < best
	if new_best:
		Game.flags["wm_dash_best"] = t
	var reward := ""
	if not Game.flag("wm_dash_done"):
		Game.set_flag("wm_dash_done")
		Game.add_glass(30)
		reward = "30 {cur}"
	if t <= par and not Game.flag("wm_dash_par"):
		Game.set_flag("wm_dash_par")
		Game.add_glass(50)
		reward = (reward + " + " if reward != "" else "") + "50 {cur} (beat par!)"
	var again: bool = await MG.results(TITLE, {"score": "%.1f s  (par %d s)" % [t, int(par)], "best": "%.1f s" % minf(t, best if best > 0.0 else t), "new_best": new_best and best > 0.0, "reward": reward, "won": t <= par})
	if again:
		var p = Game.player
		if p:
			p.global_position = wm.to_global(start_at + Vector3(0, 0.4, 0))
			p.velocity = Vector3.ZERO
		start()
