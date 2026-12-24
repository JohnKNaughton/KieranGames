extends Node
## "Cats of various sizes" interactive playground (attached as child of cats_island.gd):
##   * Nearby Cat Names HUD panel + pooled 3D floating nameplate (shows cats Wren is CLOSE TO,
##     replacing the old spammy sight-toast queue!).
##   * Single O(1) CatInteractProxy allowing Wren to interact with ANY of the 120 residents
##     from moment one, with 13 distinct size/personality reactions:
##       - Small cats: jump onto Wren's shoulder, hop into Wren's arms, ankle zoomies, gift drop
##       - Medium cats: sprint to bother & play-wrestle a nearby cat, leapfrog Wren, biscuit knead, dizzy tail-chase
##       - Large/Huge/Colossal cats: scoop & toss Wren onto their back for a scenic ride,
##         mega purr-quake, gentle affectionate boop, colossal yoga stretch
##       - Skunk in disguise (#104 Monsieur Pepe de la Stripe): guilty freeze, cardboard-ear
##         squeak, cartoon lime-green stink puff cloud scattering nearby cats!
##   * 4 Fish-Biscuit Snack Troughs that cats visit autonomously and Wren can refill + ring
##     the brass dinner bell to summon every nearby cat running for a snack party!
##   * 4 Giant Kickable Yarn Balls that roll across the island while small/medium cats chase them!

const Data = preload("res://scripts/cats_data.gd")
const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")

var isle   # cats_island.gd

## Snack troughs: Array of {pos Vector3 (island-local), yaw float, kibble MeshInstance3D, full float, bell_t float, name String, node Node3D}
var troughs: Array = []
## Kickable yarn balls: Array of {node Node3D, pos Vector3, vel Vector3, r float, col Color}
var yarns: Array = []

## Active special play states:
var _toss_cat = null           # Big cat currently tossing Wren onto its back
var _toss_t := 0.0
var _toss_dur := 0.68
var _toss_from := Vector3.ZERO
var _toss_target_off := Vector3.ZERO
var _stink_t := 0.0            # Goofy cartoon stink-sparkles on Wren after Monsieur Pepe!
var _stink_emit := 0.0
var _charmed_id := -1          # Recently interacted cat (after 100 seen, 2nd tap offers adoption!)
var _charmed_t := 0.0
var _shoulder_id := -1         # Small cat currently riding Wren's shoulder/arms

## Nearby names HUD + pooled 3D nameplate
var near_panel: PanelContainer
var near_rows: Array = []      # Array[HBoxContainer]
var near_cats: Array = []      # Current nearby cat IDs sorted by distance (tests read this!)
var _near_k := 0.0
var _near_t := 0.0
var _name3d: Label3D
var _proxy: Node3D             # Single CatInteractProxy in group "interactable"
var _proxy_cat := -1
var _last_milestone := 0

## Stats for tests & feedback
var interactions := 0
var last_react := ""
var feeds := 0
var yarn_kicks := 0


class CatInteractProxy extends Node3D:
	var play
	var interact_radius := 5.0

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "talk")
		set_meta("cue_h", 1.1)

	func get_prompt() -> String:
		return play.proxy_prompt() if play != null else ""

	func can_interact() -> bool:
		return play != null and play.proxy_can_interact()

	func interact() -> void:
		if play != null:
			play.interact_current()


class SnackTroughNode extends Node3D:
	var play
	var tid := 0
	var interact_radius := 3.6

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "use")
		set_meta("cue_h", 2.0)

	func get_prompt() -> String:
		return play.trough_prompt(tid) if play != null else "Feed cats"

	func can_interact() -> bool:
		return play != null and Game.can_act()

	func interact() -> void:
		if play != null:
			play.feed_trough(tid)


func _ready() -> void:
	name = "CatsPlay"
	set_physics_process(true)
	_build_troughs()
	_build_yarns()
	_proxy = CatInteractProxy.new()
	_proxy.name = "CatInteractProxy"
	_proxy.play = self
	_proxy.visible = false
	isle.add_child(_proxy)
	_name3d = Label3D.new()
	_name3d.name = "NearCatTag"
	_name3d.font = UI.font_title()
	_name3d.font_size = 54
	_name3d.outline_size = 14
	_name3d.modulate = Color("fff3b0")
	_name3d.outline_modulate = Color(0.1, 0.07, 0.13)
	_name3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name3d.no_depth_test = true
	_name3d.fixed_size = true
	_name3d.pixel_size = 0.00105
	_name3d.visible = false
	isle.add_child(_name3d)


func _exit_tree() -> void:
	if near_panel != null and is_instance_valid(near_panel):
		near_panel.queue_free()


# ====================================================================== snack troughs & yarn balls

func _trough_spots() -> Array:
	var out: Array = []
	# 0: Jungle Dock Bistro (opposite side of landing from the Adoption Booth)
	if isle.landings.size() >= 1:
		var lp0: Vector3 = isle.landings[0][0]
		var a0: float = isle.landings[0][1]
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var s0 := Vector3(-d0.z, 0, d0.x)
		var p0 := lp0 + s0 * 5.8 - d0 * 3.8
		p0.y = isle.height(p0.x, p0.z)
		out.append(["Jungle Bistro Trough", p0, atan2(d0.x, d0.z)])
	# 1: Desert Dock Cafe (opposite side of desert landing from Adoption Booth)
	if isle.landings.size() >= 2:
		var lp1: Vector3 = isle.landings[1][0]
		var a1: float = isle.landings[1][1]
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var s1 := Vector3(-d1.z, 0, d1.x)
		var p1 := lp1 + s1 * 5.8 - d1 * 3.8
		p1.y = isle.height(p1.x, p1.z)
		out.append(["Desert Oasis Trough", p1, atan2(d1.x, d1.z)])
	# 2: Jungle Temple Terrace (north side of temple clearing, right off main path)
	var p2 := Vector3(-50.0, isle.height(-50.0, -14.0), -14.0)
	out.append(["Temple Terrace Trough", p2, 0.55])
	# 3: Riverbank Picnic Trough (lush oasis edge where jungle meets desert!)
	var p3 := Vector3(-7.0, isle.height(-7.0, 68.0), 68.0)
	out.append(["Oasis Picnic Trough", p3, -0.9])
	return out


func _build_troughs() -> void:
	troughs.clear()
	var holder := Node3D.new()
	holder.name = "SnackTroughs"
	isle.add_child(holder)
	var spots := _trough_spots()
	for k in spots.size():
		var nm: String = spots[k][0]
		var p: Vector3 = spots[k][1]
		var yaw: float = spots[k][2]
		var root := Node3D.new()
		root.name = "Trough%d" % k
		root.position = p
		root.rotation.y = yaw
		holder.add_child(root)
		# Carved wooden feeding trough on legs
		var wood := Color("a86b3c")
		var wood_dk := Color("724523")
		var trim := Color("f2c96b")
		Toon.box(root, Vector3(2.4, 0.14, 0.92), wood_dk, Vector3(0, 0.36, 0))
		Toon.box(root, Vector3(2.5, 0.34, 0.12), wood, Vector3(0, 0.54, 0.44))
		Toon.box(root, Vector3(2.5, 0.34, 0.12), wood, Vector3(0, 0.54, -0.44))
		Toon.box(root, Vector3(0.14, 0.34, 0.86), wood, Vector3(-1.18, 0.54, 0))
		Toon.box(root, Vector3(0.14, 0.34, 0.86), wood, Vector3(1.18, 0.54, 0))
		for sx in [-1.0, 1.0]:
			for sz in [-0.34, 0.34]:
				Toon.cyl(root, 0.06, 0.07, 0.42, wood_dk, Vector3(sx, 0.2, sz))
		# Dynamic kibble & tuna-biscuit mound inside trough
		var kib := MeshInstance3D.new()
		kib.name = "Kibble"
		var km := SphereMesh.new()
		km.radius = 0.5
		km.height = 0.36
		km.radial_segments = 12
		km.rings = 6
		kib.mesh = km
		kib.material_override = Toon.mat(Color("e69f4c"), false)
		kib.position = Vector3(0, 0.55, 0)
		kib.scale = Vector3(2.1, 0.72, 0.72)
		root.add_child(kib)
		# Little decorative fish treats on top
		for fx in [-0.55, 0.0, 0.55]:
			Toon.ball(root, 0.1, Color("72c7e8"), Vector3(fx, 0.66, 0.05 * signf(fx)), Vector3(1.4, 0.45, 0.7), false)
		# Cute water bowl beside the trough
		Toon.cyl(root, 0.36, 0.3, 0.18, Color("ff7f9e"), Vector3(1.62, 0.09, 0.08))
		Toon.cyl(root, 0.3, 0.28, 0.06, Color("6bd6f2"), Vector3(1.62, 0.17, 0.08), Vector3.ZERO, false)
		# Brass dinner bell post on left side!
		Toon.cyl(root, 0.055, 0.065, 1.55, wood_dk, Vector3(-1.55, 0.77, -0.05))
		Toon.box(root, Vector3(0.45, 0.08, 0.08), wood_dk, Vector3(-1.35, 1.48, -0.05))
		var bell := Toon.cyl(root, 0.06, 0.17, 0.22, trim, Vector3(-1.2, 1.32, -0.05))
		bell.name = "Bell"
		# Fish-shaped wooden sign
		Toon.ball(root, 0.22, Color("ffbe4f"), Vector3(-1.55, 1.66, -0.05), Vector3(1.5, 0.75, 0.25))
		# Interactable trigger
		var it := SnackTroughNode.new()
		it.name = "FeedTrigger"
		it.play = self
		it.tid = k
		it.position = Vector3(0, 0.4, 0.7)
		root.add_child(it)
		# Register obstacle so roaming cats don't clip through the wood
		isle.obstacles.append([Vector2(p.x, p.z), 2.1])
		troughs.append({
			"name": nm,
			"pos": p,
			"yaw": yaw,
			"root": root,
			"kibble": kib,
			"bell": bell,
			"full": 0.75,
			"bell_t": 0.0,
		})


func _build_yarns() -> void:
	yarns.clear()
	var holder := Node3D.new()
	holder.name = "YarnBalls"
	isle.add_child(holder)
	var specs := [
		[Vector2(-56.0, -96.0), Color("ff6b9d")],   # Near Jungle Dock path
		[Vector2(-46.0, -6.0), Color("5bc8ff")],    # Jungle Temple lawn
		[Vector2(2.0, 58.0), Color("ffd147")],      # Oasis sunny bank
		[Vector2(56.0, -78.0), Color("a77bff")],    # Desert Dock plaza
	]
	for k in specs.size():
		var pt: Vector2 = specs[k][0]
		var col: Color = specs[k][1]
		var r := 0.58
		var p := Vector3(pt.x, isle.height(pt.x, pt.y) + r, pt.y)
		var root := Node3D.new()
		root.name = "Yarn%d" % k
		root.position = p
		holder.add_child(root)
		Toon.ball(root, r, col, Vector3.ZERO)
		# Wrapped yarn bands for unmistakable cozy look!
		for rot in [Vector3(0, 0, 25), Vector3(55, 40, 0), Vector3(-40, 80, 35)]:
			var ring := MeshInstance3D.new()
			ring.mesh = Toon.torus_mesh(r * 0.92, r * 1.03)
			ring.material_override = Toon.mat(col.darkened(0.16), false)
			ring.rotation_degrees = rot
			root.add_child(ring)
		yarns.append({
			"node": root,
			"pos": p,
			"vel": Vector3.ZERO,
			"r": r,
			"col": col,
			"home": p,
			"kick_cd": 0.0,
		})


func trough_prompt(tid: int) -> String:
	if tid < 0 or tid >= troughs.size():
		return "Feed cats"
	var tr: Dictionary = troughs[tid]
	return "Fill %s (Ring Bell!)" % str(tr["name"]) if float(tr["full"]) < 0.95 else "Ring Dinner Bell at %s" % str(tr["name"])


func feed_trough(tid: int) -> void:
	if tid < 0 or tid >= troughs.size():
		return
	var tr: Dictionary = troughs[tid]
	tr["full"] = 1.0
	tr["bell_t"] = 1.35
	feeds += 1
	var gp: Vector3 = isle.to_global(tr["pos"] as Vector3)
	Fx.sparks(gp + Vector3(0, 1.1, 0), Color("ffd859"), 16)
	_ring(gp + Vector3(0, 0.55, 0), Color("ffe37a"), 0.8, 5.5, 0.65)
	Sfx.play("chime", 0.08, -1.0)
	Sfx.play("pop", 0.12, -3.0)
	Game.rumble(0.18, 0.25, 0.15)
	# Summon nearby roaming cats within 38 m to run over for a snack party!
	var tp: Vector3 = tr["pos"]
	var called := 0
	for cc in isle.cats:
		var c = cc
		if c.away or c.perch or c.indoor or bool(c.d["climb"]):
			continue
		if c.state in ["shoulder", "cuddle", "play_buddy"]:
			continue
		var d2 := Vector2(c.pos.x - tp.x, c.pos.z - tp.z).length()
		if d2 < 38.0 and called < 12:
			var ang := atan2(c.pos.z - tp.z, c.pos.x - tp.x) + float(called % 5 - 2) * 0.34
			var spot: Vector3 = tp + Vector3(cos(ang), 0, sin(ang)) * (2.25 + float(c.len) * 0.45)
			if isle._walk_ok(c, c.pos, spot):
				spot.y = isle._floor_y(c, spot)
				c.target = spot
				c.trough_idx = tid
				isle._set_state(c, "seek_trough", 14.0)
				Fx.sparks(c.node.global_position + Vector3(0, c.h * 0.9 + 0.3, 0), Color("ffe67a"), 4)
				called += 1
	if Game.hud != null:
		if called > 0:
			Game.hud.toast("Ding-ding! Filled %s — %d nearby cats came trotting for fish biscuits!" % [str(tr["name"]), called], 3.4)
		else:
			Game.hud.toast("Filled %s with fresh tuna crunchies! Cats will stop by soon." % str(tr["name"]), 2.8)


## Pick a nearby snack trough for autonomous cat visits (-1 if none in reach).
func nearest_trough_for(c) -> int:
	if c.perch or c.indoor or bool(c.d["climb"]) or c.away:
		return -1
	var best := -1
	var bd := 24.0
	for k in troughs.size():
		var tp: Vector3 = troughs[k]["pos"]
		var d := Vector2(c.pos.x - tp.x, c.pos.z - tp.z).length()
		if d < bd and float(troughs[k]["full"]) > 0.15:
			bd = d
			best = k
	return best


# ====================================================================== tick

func _physics_process(delta: float) -> void:
	if isle == null or isle.cats.size() < Data.COUNT or not isle.visible:
		_hide_near_hud(delta)
		return
	var p = Game.player
	var pv: bool = p != null and is_instance_valid(p)
	var on_isle: bool = pv and isle.on_island(p.global_position, 28.0)
	if not on_isle:
		_proxy.visible = false
		_proxy_cat = -1
		_name3d.visible = false
		_drop_shoulder_cat(false)
		_hide_near_hud(delta)
		return
	var pl: Vector3 = isle.to_local(p.global_position)
	_tick_troughs(delta)
	_tick_yarns(delta, pl, p)
	_tick_toss(delta, p)
	_tick_stink(delta, p)
	_tick_shoulder_cat(delta, p)
	if _charmed_t > 0.0:
		_charmed_t = maxf(0.0, _charmed_t - delta)
		if _charmed_t <= 0.0:
			_charmed_id = -1
	_near_t -= delta
	if _near_t <= 0.0:
		_near_t = 0.14
		_update_nearby(pl, p)
	_tick_near_hud(delta, not Game.hud.dialog_active if Game.hud != null else true)
	_check_milestones()


func _tick_troughs(delta: float) -> void:
	for k in troughs.size():
		var tr: Dictionary = troughs[k]
		tr["full"] = maxf(0.18, float(tr["full"]) - delta * 0.002)
		var kib: MeshInstance3D = tr["kibble"]
		var f: float = float(tr["full"])
		kib.scale = Vector3(2.1, 0.25 + 0.65 * f, 0.72)
		kib.position.y = 0.44 + 0.16 * f
		if float(tr["bell_t"]) > 0.0:
			tr["bell_t"] = maxf(0.0, float(tr["bell_t"]) - delta)
			var bell: Node3D = tr["bell"]
			bell.rotation.z = sin(float(tr["bell_t"]) * 28.0) * 0.55 * minf(1.0, float(tr["bell_t"]))
		else:
			(tr["bell"] as Node3D).rotation.z = 0.0


func _tick_yarns(delta: float, pl: Vector3, p) -> void:
	for y in yarns:
		y["kick_cd"] = maxf(0.0, float(y["kick_cd"]) - delta)
		var yp: Vector3 = y["pos"]
		var r: float = float(y["r"])
		var dp := Vector2(yp.x - pl.x, yp.z - pl.z)
		var d := dp.length()
		var kicked := false
		if d < r + 0.9 and absf(yp.y - pl.y) < 1.8 and float(y["kick_cd"]) <= 0.0 and not p.in_boat:
			var push_dir := Vector3(dp.x, 0, dp.y).normalized() if d > 0.05 else Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
			var spd := 12.5 if p.state == "attack" else maxf(6.5, Vector2(p.velocity.x, p.velocity.z).length() * 1.45)
			y["vel"] = push_dir * spd
			y["kick_cd"] = 0.25
			kicked = true
			yarn_kicks += 1
			Sfx.play("pop", 0.14, -4.0)
			Fx.dust(isle.to_global(yp), 5, y["col"], 0.4)
		var vel: Vector3 = y["vel"]
		if vel.length_squared() > 0.04:
			var np := yp + vel * delta
			# Keep yarn ball cleanly on land and out of water/pyramid
			if isle.inland(np.x, np.z) < 0.25 or isle.water_d(np.x, np.z) < 1.4 or isle.Desert.in_pyramid(Vector2(np.x, np.z), 1.8) or isle._blocked(Vector2(np.x, np.z), r + 0.2):
				vel = -vel * 0.55
				np = yp + vel * delta
			np.y = isle.height(np.x, np.z) + r
			var moved := np - yp
			yp = np
			vel = vel.lerp(Vector3.ZERO, clampf(delta * 2.1, 0.0, 1.0))
			var nd: Node3D = y["node"]
			nd.position = yp
			if moved.length() > 0.002:
				var axis := Vector3.UP.cross(moved.normalized())
				if axis.length() > 0.01:
					nd.rotate(axis.normalized(), moved.length() / r)
			y["pos"] = yp
			y["vel"] = vel
		if kicked:
			_alert_yarn_cats(yp)


func _alert_yarn_cats(yp: Vector3) -> void:
	var n := 0
	for cc in isle.cats:
		var c = cc
		if c.away or c.perch or c.indoor or c.h >= 2.9:
			continue
		if c.state in ["shoulder", "cuddle", "play_buddy"]:
			continue
		if Vector2(c.pos.x - yp.x, c.pos.z - yp.z).length() < 16.0 and n < 3:
			var ang := atan2(c.pos.z - yp.z, c.pos.x - yp.x)
			var spot: Vector3 = yp + Vector3(cos(ang), 0, sin(ang)) * (0.9 + float(c.len) * 0.4)
			if isle._walk_ok(c, c.pos, spot):
				spot.y = isle._floor_y(c, spot)
				c.target = spot
				isle._set_state(c, "dart", 4.0)
				Fx.sparks(c.node.global_position + Vector3(0, c.h + 0.2, 0), Color("ff9fd2"), 4)
				n += 1


# ====================================================================== nearby names & interaction proxy

func _update_nearby(pl: Vector3, p) -> void:
	var list: Array = []   # [dist_score, real_dist, id]
	var face := Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y))
	var best_i := -1
	var best_sc := 1e9
	for cc in isle.cats:
		var c = cc
		if c.away:
			continue
		var dv := Vector3(c.pos.x - pl.x, (c.pos.y - pl.y) * 0.7, c.pos.z - pl.z)
		var d := dv.length()
		var near_r := clampf(7.5 + c.len * 1.15, 7.5, 38.0)
		if d <= near_r:
			list.append([d, c.id])
		# Interact reach scales generously with cat size so you can pet tiny & skyscraper cats alike!
		var ir := clampf(2.9 + c.len * 0.58, 2.9, 14.5)
		if d <= ir and absf(c.pos.y - pl.y) < 3.0 + c.h * 0.9:
			var flat := Vector3(c.pos.x - pl.x, 0, c.pos.z - pl.z)
			var dot := face.dot(flat.normalized()) if flat.length() > 0.05 else 1.0
			var sc := d * (1.15 - 0.3 * dot)
			if sc < best_sc:
				best_sc = sc
				best_i = c.id
	list.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	near_cats.clear()
	for k in mini(4, list.size()):
		near_cats.append(int(list[k][1]))
	# Move single CatInteractProxy & floating 3D nameplate to closest cat
	_proxy_cat = best_i
	if best_i >= 0 and not p.in_boat:
		var c = isle.cats[best_i]
		_proxy.position = c.pos + Vector3(0, clampf(c.h * 0.35, 0.35, 2.2), 0)
		_proxy.interact_radius = clampf(3.2 + c.len * 0.62, 3.2, 15.0)
		_proxy.set_meta("cue_h", clampf(c.h * 0.92 + 0.35, 0.85, 3.6))
		_proxy.visible = true
	else:
		_proxy.visible = false
	# Floating 3D nameplate over the single closest nearby cat!
	if not near_cats.is_empty():
		var c0 = isle.cats[near_cats[0]]
		var top_y := minf(c0.h * 1.12 + 0.55, 11.5)
		_name3d.text = _display_name(c0.id)
		_name3d.modulate = Color("a6ff96") if bool(c0.d.get("is_skunk", false)) and Game.flag("cats_found_skunk") else Color("fff4b8")
		_name3d.position = c0.pos + Vector3(0, top_y, 0)
		_name3d.visible = true
	else:
		_name3d.visible = false


func _display_name(id: int) -> String:
	var nm := str(isle.cats[id].d["name"])
	if id == Data.SKUNK_ID and Game.flag("cats_found_skunk"):
		return nm + " (Skunk!)"
	return nm


func _short_name(id: int) -> String:
	var parts := str(isle.cats[id].d["name"]).split(" ")
	if parts.size() >= 3 and parts[0] in ["The", "Her", "His", "Old", "Little", "Ancient", "Head", "Pastry", "Lighthouse", "Orchestra", "Chief"]:
		return " ".join(parts.slice(0, 3))
	return " ".join(parts.slice(0, mini(2, parts.size())))


func proxy_can_interact() -> bool:
	return _proxy_cat >= 0 and _toss_cat == null and Game.can_act() and (isle.adopt == null or not isle.adopt.busy)


func proxy_prompt() -> String:
	if _proxy_cat < 0:
		return ""
	var c = isle.cats[_proxy_cat]
	if _shoulder_id == _proxy_cat:
		return "Set down " + _short_name(_proxy_cat)
	if isle.adopt != null and isle.adopt.unlocked() and _charmed_id == _proxy_cat and _charmed_t > 0.0:
		return "Adopt " + _short_name(_proxy_cat) + "!"
	var r := str(c.d.get("react", ""))
	match r:
		"skunk_puff":
			return "Inspect " + _short_name(_proxy_cat) if not Game.flag("cats_found_skunk") else "Greet " + _short_name(_proxy_cat)
		"toss_on_back":
			return "Play with " + _short_name(_proxy_cat) + " (Ride!)"
		"shoulder_hop", "arms_cuddle":
			return "Cuddle " + _short_name(_proxy_cat)
		"bother_friend":
			return "Play with " + _short_name(_proxy_cat)
		_:
			return "Pet " + _short_name(_proxy_cat)


# ====================================================================== adorable per-cat interactions!

func interact_current() -> void:
	if _proxy_cat < 0:
		return
	interact_cat(_proxy_cat)


func interact_cat(id: int) -> void:
	if id < 0 or id >= isle.cats.size():
		return
	var c = isle.cats[id]
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	# If this tiny cat is currently perched on Wren's shoulder, set it gently down!
	if _shoulder_id == id:
		_drop_shoulder_cat(true)
		return
	# Count as seen immediately when Wren walks up and pets it!
	if not isle.is_seen(id) and Game.flag("cats_landed"):
		isle.mark_seen(id, 2.0)
	# If adoption is unlocked and Wren interacts a 2nd time while freshly charmed, offer adoption!
	if isle.adopt != null and isle.adopt.unlocked() and _charmed_id == id and _charmed_t > 0.0:
		_charmed_id = -1
		_charmed_t = 0.0
		isle.adopt.talk_to(id)
		return
	interactions += 1
	Game.set_flag("cat_pet_%d" % id)
	_charmed_id = id
	_charmed_t = 7.5
	var react := str(c.d.get("react", "zoomies_circle"))
	last_react = react
	# Face Wren for the moment of connection
	var pl: Vector3 = isle.to_local(p.global_position)
	c.yaw = atan2(pl.x - c.pos.x, pl.z - c.pos.z)
	c.react_cd = 6.5
	c.bat_cd = 8.0
	var cp: Vector3 = c.node.global_position + Vector3(0, minf(c.h * 0.9, 4.0) + 0.35, 0)
	match react:
		"skunk_puff":
			_do_skunk_puff(c, p, cp)
		"shoulder_hop":
			_do_shoulder_hop(c, p, cp, false)
		"arms_cuddle":
			_do_shoulder_hop(c, p, cp, true)
		"zoomies_circle":
			_do_zoomies(c, pl, cp)
		"gift_drop":
			_do_gift_drop(c, cp)
		"bother_friend":
			_do_bother_friend(c, cp)
		"boop_leap":
			_do_boop_leap(c, pl, cp)
		"biscuit_knead":
			_do_biscuit_knead(c, cp)
		"chase_tail":
			_do_chase_tail(c, cp)
		"toss_on_back":
			_do_toss_on_back(c, p, cp)
		"purr_quake":
			_do_purr_quake(c, cp)
		"affectionate_nuzzle":
			_do_affectionate_nuzzle(c, p, cp)
		"royal_stretch":
			_do_royal_stretch(c, cp)
		_:
			_do_biscuit_knead(c, cp)


func _heart_burst(at: Vector3, count: int = 7, col: Color = Color("ff79b0")) -> void:
	Fx.sparks(at, col, count)
	var lb := Label3D.new()
	lb.text = "♥"
	lb.font = UI.font_title()
	lb.font_size = 92
	lb.outline_size = 16
	lb.modulate = col
	lb.outline_modulate = Color(0.15, 0.05, 0.12)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.fixed_size = true
	lb.pixel_size = 0.0008
	isle.add_child(lb)
	lb.global_position = at
	var tw := lb.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lb, "global_position", at + Vector3(0, 1.3, 0), 1.0)
	tw.tween_property(lb, "modulate:a", 0.0, 1.0).set_delay(0.35)
	tw.chain().tween_callback(lb.queue_free)


func _ring(at: Vector3, col: Color, r0: float, r1: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Toon.torus_mesh(0.86, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isle.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3(r0, 0.25, r0)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(r1, 0.12, r1), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(mi.queue_free)


func _do_skunk_puff(c, p, cp: Vector3) -> void:
	var first := not Game.flag("cats_found_skunk")
	Game.set_flag("cats_found_skunk")
	isle._set_state(c, "skunk_freeze", 2.2)
	if isle.sfx:
		isle.sfx.skunk_puff()
	Fx.dust(cp, 18, Color("8ce858"), 1.35)
	Fx.dust(cp + Vector3(0, 0.4, 0), 12, Color("b97eff"), 1.05)
	_ring(c.node.global_position + Vector3(0, 0.35, 0), Color("94ff5c"), 0.5, 6.5, 0.7)
	Game.rumble(0.25, 0.35, 0.25)
	_stink_t = 6.0
	# Nearby cats comically hop back in alarm!
	for other in isle.cats:
		var oc = other
		if oc == c or oc.away or oc.perch or oc.indoor or bool(oc.d["climb"]):
			continue
		var dv := Vector2(oc.pos.x - c.pos.x, oc.pos.z - c.pos.z)
		if dv.length() < 12.0 and dv.length() > 0.1:
			var run: Vector3 = (oc.pos as Vector3) + Vector3(dv.x, 0, dv.y).normalized() * 5.0
			if isle._walk_ok(oc, oc.pos, run):
				run.y = isle._floor_y(oc, run)
				oc.target = run
				isle._set_state(oc, "dart", 2.5)
	if Game.hud != null:
		if first:
			Game.hud.toast("Wait a minute... %s is a SKUNK wearing cardboard cat ears!! (Still counts!)" % str(c.d["name"]), 4.8)
		else:
			Game.hud.toast("%s adjusts his taped cardboard ears and squeaks 'M-meow!' *pffft!*" % _short_name(c.id), 3.4)


func _do_shoulder_hop(c, _p, cp: Vector3, in_arms: bool) -> void:
	_drop_shoulder_cat(false)
	_shoulder_id = c.id
	c.home_before_ride = c.pos
	isle._set_state(c, "cuddle" if in_arms else "shoulder", 4.0 if in_arms else 7.5)
	if isle.sfx:
		isle.sfx.meow(c.d, 2.0)
		isle.sfx.purr(c.h)
	_heart_burst(cp, 8, Color("ff8ac4"))
	Sfx.play("pop", 0.12, -3.0)
	if Game.hud != null:
		var verb := "leaps right into your arms for a cozy cuddle!" if in_arms else "hops happily onto your shoulder for a ride!"
		Game.hud.toast("%s %s" % [_short_name(c.id), verb], 2.8)


func _tick_shoulder_cat(delta: float, p) -> void:
	if _shoulder_id < 0:
		return
	var c = isle.cats[_shoulder_id]
	if c.away or p.in_boat or p.state == "hurt" or (c.state != "shoulder" and c.state != "cuddle") or c.st_t <= 0.0:
		_drop_shoulder_cat(false)
		return
	var pl: Vector3 = isle.to_local(p.global_position)
	var fy: float = p.model.rotation.y
	var fwd := Vector3(sin(fy), 0, cos(fy))
	var right := Vector3(cos(fy), 0, -sin(fy))
	var want: Vector3
	if c.state == "cuddle":
		want = pl + fwd * 0.42 + Vector3(0, 0.72, 0)
		c.yaw = fy + PI * 0.5
	else:
		want = pl + right * 0.36 + Vector3(0, 1.18, 0)
		c.yaw = fy
	c.pos = c.pos.lerp(want, clampf(delta * 14.0, 0.0, 1.0))
	c.loaf = 0.75 if c.state == "shoulder" else 0.5
	isle._place(c)


func _drop_shoulder_cat(announce: bool) -> void:
	if _shoulder_id < 0:
		return
	var c = isle.cats[_shoulder_id]
	_shoulder_id = -1
	var p = Game.player
	var land_pos: Vector3 = c.home_before_ride if c.home_before_ride != Vector3.ZERO else c.home
	if p != null and is_instance_valid(p) and isle.on_island(p.global_position, -2.0):
		var pl: Vector3 = isle.to_local(p.global_position)
		var cand := pl + Vector3(sin(p.model.rotation.y), 0, cos(p.model.rotation.y)) * 1.15
		if isle._walk_ok(c, cand, cand):
			cand.y = isle._floor_y(c, cand)
			land_pos = cand
	c.pos = land_pos
	c.target = land_pos
	isle._set_state(c, "idle", 1.8)
	isle._place(c)
	Fx.dust(c.node.global_position + Vector3(0, 0.2, 0), 5, Color(1, 1, 1), 0.3)
	if announce and Game.hud != null:
		Game.hud.toast("%s hops lightly down with a happy purr!" % _short_name(c.id), 2.0)


func _do_zoomies(c, pl: Vector3, cp: Vector3) -> void:
	c.play_center = pl
	c.play_angle = atan2(c.pos.z - pl.z, c.pos.x - pl.x)
	isle._set_state(c, "zoomies", 2.8)
	if isle.sfx:
		isle.sfx.meow(c.d, 2.0)
	_heart_burst(cp, 8, Color("ffcf4d"))
	if Game.hud != null:
		Game.hud.toast("%s erupts into playful ankle zoomies!" % _short_name(c.id), 2.5)


func _do_gift_drop(c, cp: Vector3) -> void:
	isle._set_state(c, "stretch", 2.2)
	if isle.sfx:
		isle.sfx.meow(c.d, 2.0)
		isle.sfx.purr(c.h)
	_heart_burst(cp, 10, Color("7dffae"))
	Sfx.play("chime", 0.1, -2.0)
	var gift_key := "cat_gift_%d" % c.id
	if not Game.flag(gift_key):
		Game.set_flag(gift_key)
		Game.add_shells(3)
		if Game.hud != null:
			Game.hud.toast("%s proudly drops 3 shiny shells at your feet! ♥" % _short_name(c.id), 2.8)
	else:
		Game.heal(1)
		if Game.hud != null:
			Game.hud.toast("%s purrs lovingly and nuzzles your boots! (+1 heart)" % _short_name(c.id), 2.5)


func _do_bother_friend(c, cp: Vector3) -> void:
	# Find the closest non-colossal friend cat within 34 m!
	var buddy = null
	var bd := 34.0
	for other in isle.cats:
		var oc = other
		if oc == c or oc.away or oc.perch or oc.indoor or oc.h > 4.5:
			continue
		if oc.state in ["shoulder", "cuddle"]:
			continue
		var d := Vector2(oc.pos.x - c.pos.x, oc.pos.z - c.pos.z).length()
		if d < bd and d > 0.4:
			bd = d
			buddy = oc
	if isle.sfx:
		isle.sfx.meow(c.d, 3.0)
	_heart_burst(cp, 8, Color("72d8ff"))
	if buddy != null:
		c.buddy_id = buddy.id
		buddy.buddy_id = c.id
		var meet: Vector3 = buddy.pos + (c.pos - buddy.pos).normalized() * maxf(1.2, (c.len + buddy.len) * 0.42)
		meet.y = isle._floor_y(c, meet)
		c.target = meet
		isle._set_state(c, "seek_buddy", 6.0)
		if Game.hud != null:
			Game.hud.toast("%s sprints off to playfully pounce on %s!" % [_short_name(c.id), _short_name(buddy.id)], 3.0)
	else:
		_do_boop_leap(c, isle.to_local(Game.player.global_position), cp)


func _do_boop_leap(c, pl: Vector3, cp: Vector3) -> void:
	c.play_center = pl
	c.home_before_ride = c.pos
	isle._set_state(c, "leapfrog", 1.15)
	if isle.sfx:
		isle.sfx.meow(c.d, 2.0)
	Sfx.play("swish", 0.1, -3.0)
	_heart_burst(cp, 7, Color("ffa96b"))
	if Game.hud != null:
		Game.hud.toast("%s does a joyful leapfrog right over your head!" % _short_name(c.id), 2.5)


func _do_biscuit_knead(c, cp: Vector3) -> void:
	isle._set_state(c, "biscuits", 3.4)
	if isle.sfx:
		isle.sfx.purr(c.h)
		isle.sfx.meow(c.d, 2.0)
	_heart_burst(cp, 10, Color("ff93c4"))
	_ring(c.node.global_position + Vector3(0, 0.25, 0), Color("ffaad4"), 0.4, 3.2, 0.6)
	if Game.hud != null:
		Game.hud.toast("%s leans in for a cozy head-bonk and kneads happy biscuits!" % _short_name(c.id), 2.6)


func _do_chase_tail(c, cp: Vector3) -> void:
	isle._set_state(c, "spin_tail", 2.6)
	if isle.sfx:
		isle.sfx.meow(c.d, 2.0)
	_heart_burst(cp, 8, Color("ffe36e"))
	if Game.hud != null:
		Game.hud.toast("%s spots its own tail and enters turbo spin mode!" % _short_name(c.id), 2.5)


func _do_toss_on_back(c, p, cp: Vector3) -> void:
	# Giant/Large cat gently scoops Wren up and tosses Wren right onto its big fluffy back!
	if isle.sfx:
		isle.sfx.meow(c.d, 5.0)
		isle.sfx.purr(c.h)
	_heart_burst(cp, 12, Color("ffcf4d"))
	Sfx.play("swish", 0.08, -2.0)
	Game.rumble(0.28, 0.22, 0.22)
	c.loaf = 0.0
	isle._set_state(c, "glance", 1.1)
	_toss_cat = c
	_toss_t = 0.0
	_toss_dur = clampf(0.55 + c.h * 0.02, 0.58, 1.15)
	_toss_from = p.global_position
	var tor: Array = c.geo["torso"]
	var top_y: float = ((tor[0] as Vector3).y + (tor[1] as Vector3).y) * c.h + 0.55
	_toss_target_off = Vector3(0.0, top_y, (tor[0] as Vector3).z * c.h)
	p.velocity = Vector3.ZERO
	p.state = "normal"
	if Game.hud != null:
		Game.hud.toast("%s gently scoops you up and tosses you onto its giant fluffy back!" % _short_name(c.id), 3.4)


func _tick_toss(delta: float, p) -> void:
	if _toss_cat == null:
		return
	var c = _toss_cat
	if c.away or p.in_boat:
		_toss_cat = null
		return
	_toss_t += delta
	var u := clampf(_toss_t / _toss_dur, 0.0, 1.0)
	var dest: Vector3 = c.node.global_transform * _toss_target_off
	var arc_h := maxf(2.4, c.h * 0.28)
	var pos := _toss_from.lerp(dest, u)
	pos.y += sin(u * PI) * arc_h
	p.global_position = pos
	p.velocity = Vector3.ZERO
	if u >= 1.0:
		_toss_cat = null
		Fx.sparks(dest, Color("fff08a"), 12)
		Sfx.play("pop", 0.1, -3.0)
		# Big cat proudly starts strolling around its yard carrying Wren!
		if not isle.frozen and isle._pick_target(c):
			isle._set_state(c, "walk", 12.0)


func _do_purr_quake(c, cp: Vector3) -> void:
	isle._set_state(c, "nap", 4.5)
	if isle.sfx:
		isle.sfx.purr(c.h)
		isle.sfx.meow(c.d, 8.0)
	Game.rumble(0.55, 0.45, 0.55)
	Game.heal(2)
	_heart_burst(cp, 14, Color("ffd86b"))
	_ring(c.node.global_position + Vector3(0, 0.4, 0), Color("ffe680"), 1.5, clampf(float(c.len) * 1.4, 8.0, 24.0), 0.9)
	# Nearby little cats do a synchronized joyful bounce!
	for oc in isle.cats:
		if oc != c and not oc.away and not oc.perch and oc.h < 3.0 and Vector2(oc.pos.x - c.pos.x, oc.pos.z - c.pos.z).length() < 26.0:
			Fx.sparks(oc.node.global_position + Vector3(0, oc.h + 0.3, 0), Color("ff9ed2"), 4)
	if Game.hud != null:
		Game.hud.toast("%s lets out a tectonic RUMBLE-PURR! Every little cat nearby bounces in joy! (+1 heart)" % _short_name(c.id), 3.4)


func _do_affectionate_nuzzle(c, p, cp: Vector3) -> void:
	isle._set_state(c, "stretch", 2.4)
	if isle.sfx:
		isle.sfx.meow(c.d, 6.0)
		isle.sfx.purr(c.h)
	_heart_burst(cp, 12, Color("ff80b5"))
	var dp: Vector3 = (p.global_position as Vector3) - (c.node.global_position as Vector3)
	dp.y = 0.0
	var dir: Vector3 = dp.normalized() if dp.length() > 0.1 else Vector3(sin(float(c.yaw)), 0, cos(float(c.yaw)))
	p.knock = dir * 8.5
	p.velocity.y = 6.2
	Sfx.play("pop", 0.12, -2.0)
	Game.rumble(0.25, 0.2, 0.18)
	if Game.hud != null:
		Game.hud.toast("%s gives you a giant affectionate nose-boop! ♥" % _short_name(c.id), 2.8)


func _do_royal_stretch(c, cp: Vector3) -> void:
	isle._set_state(c, "stretch", 3.6)
	if isle.sfx:
		isle.sfx.meow(c.d, 10.0)
		isle.sfx.purr(c.h)
	_heart_burst(cp, 16, Color("ffe577"))
	Fx.sparks(c.node.global_position + Vector3(0, c.h * 0.65, 0), Color("fff6c4"), 18)
	if Game.hud != null:
		Game.hud.toast("%s strikes a magnificent royal yoga stretch!" % _short_name(c.id), 2.8)


func _tick_stink(delta: float, p) -> void:
	if _stink_t <= 0.0:
		return
	_stink_t = maxf(0.0, _stink_t - delta)
	_stink_emit -= delta
	if _stink_emit <= 0.0:
		_stink_emit = 0.28
		Fx.dust(p.global_position + Vector3(randf_range(-0.3, 0.3), 1.15, randf_range(-0.3, 0.3)), 2, Color("93f257"), 0.38)


# ====================================================================== nearby cat names HUD

func _make_near_hud() -> void:
	if Game.hud == null:
		return
	var layer: Control = Game.hud.hud_layer
	var p := PanelContainer.new()
	p.name = "CatsNearPanel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.08, 0.16, 0.78)
	sb.border_color = Color("ffd97d")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.name = "List"
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	var hdr := Label.new()
	hdr.name = "Hdr"
	hdr.text = "NEARBY CATS"
	hdr.add_theme_font_override("font", UI.font_title())
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color("ffd97d"))
	hdr.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.13))
	hdr.add_theme_constant_override("outline_size", 5)
	vb.add_child(hdr)
	near_rows.clear()
	for k in 4:
		var l := Label.new()
		l.add_theme_font_override("font", UI.font())
		l.add_theme_font_size_override("font_size", 21)
		l.add_theme_color_override("font_color", Color("fff6df"))
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
		l.add_theme_constant_override("outline_size", 5)
		l.visible = false
		vb.add_child(l)
		near_rows.append(l)
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.offset_left = -430
	p.offset_right = -24
	p.offset_top = 216
	p.offset_bottom = 260
	p.modulate.a = 0.0
	layer.add_child(p)
	near_panel = p


func _tick_near_hud(delta: float, allow: bool) -> void:
	if Game.hud == null:
		return
	var show := allow and not near_cats.is_empty()
	if near_panel == null or not is_instance_valid(near_panel):
		if not show:
			return
		_make_near_hud()
	if show:
		for k in near_rows.size():
			var l: Label = near_rows[k]
			if k < near_cats.size():
				var cid: int = near_cats[k]
				var seen: bool = isle.is_seen(cid)
				var petted: bool = Game.flag("cat_pet_%d" % cid)
				var mark := "♥ " if petted else ("✓ " if seen else "• ")
				l.text = mark + _display_name(cid)
				l.add_theme_color_override("font_color", Color("ffb3d9") if petted else (Color("fff6df") if seen else Color("ffe885")))
				l.visible = true
			else:
				l.visible = false
	_near_k = move_toward(_near_k, 1.0 if show else 0.0, delta * (6.0 if show else 3.0))
	near_panel.modulate.a = _near_k
	near_panel.visible = _near_k > 0.01


func _hide_near_hud(delta: float) -> void:
	if near_panel != null and is_instance_valid(near_panel):
		_near_k = move_toward(_near_k, 0.0, delta * 3.0)
		near_panel.modulate.a = _near_k
		near_panel.visible = _near_k > 0.01


func _check_milestones() -> void:
	var n: int = isle._seen_n
	if n < 0 or Game.hud == null or Game.hud.dialog_active:
		return
	for m in [25, 50, 75]:
		var fl := "cats_m_%d" % m
		if n >= m and not Game.flag(fl):
			Game.set_flag(fl)
			Game.hud.toast("★ %d cats spotted! Ring a Snack Trough bell to call shy ones out!" % m, 3.6)
			return
	if n >= Data.COUNT and not Game.flag("cats_all_120"):
		Game.set_flag("cats_all_120")
		Music.stinger("item_get")
		Game.hud.toast("★ ALL 120 RESIDENTS SPOTTED! Even the 'cat' with the suspicious white stripe!", 5.0)
