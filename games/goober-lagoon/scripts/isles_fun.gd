extends Node3D
## A small activity or secret for every generic small island (isles agent).
## One instance per island, a child named "Fun" of the island node, built by
## world_islands._small() through
##   IslesFun.new().setup(self, n, d, g, r, id, blockers)
## Everything here is doable without tools; tools only make it easier.
## Flags are prefixed "if_". Checks: isles_steps.gd.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Side = preload("res://scripts/side_content.gd")
const Story = preload("res://scripts/story.gd")
const Fx = preload("res://scripts/fx.gd")
const CM = preload("res://scripts/char_models.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame start / results cards

## Bottle Post: the chain of message bottles, in order (island names).
const BOTTLE_CHAIN := ["Bottle Beach", "Lonely Palm", "Lantern Rock", "Giant's Bathtub"]
const SKIP_RECORD := 7          # Mo's record (beat it for the prize)
const SKIP_HAT := 10            # this many skips wins the Skimmer Bandana
const RIVAL_CASTLE := 26        # Sandy's sandcastle score to beat (3 crab judges x 10)
const SONG := [0, 2, 0, 3, 2]   # Mushroom Atoll's toadstool song (pad indices)
const PAD_COLS := [Color("e0453a"), Color("ff8fd0"), Color("4f9bff"), Color("ffd23f")]
const PAD_NAMES := ["red", "pink", "blue", "gold"]
const FLAG_COLS := [Color("e0453a"), Color("ffd23f"), Color("3f6fd9"), Color("4fb848")]
const FLAG_NAMES := ["red", "yellow", "blue", "green"]
const CROW_GOAL := 8
const CROW_TIME := 40.0
const LANTERN_TIME := 30.0
## Sandcastle parts: [category, question, [[part, {"P": tall, "S": pretty, "C": sturdy}], ...]]
const CASTLE := [
	["base", "First, the base. What kind of castle?", [["Square keep", {"C": 3}], ["Round tower", {"P": 3}], ["Pyramid", {"P": 2, "C": 1}], ["Wobbly heap", {}]]],
	["top", "Now the towers.", [["One tall spire", {"P": 4}], ["Four little turrets", {"P": 2, "C": 2}], ["No towers", {"C": -1}]]],
	["trim", "Decorate the walls with...", [["Seashells", {"S": 4}], ["Cactus spikes", {"C": 3, "S": -1}], ["Nothing, it's minimalist", {"S": -2}]]],
	["round", "And round the outside?", [["A moat", {"C": 3, "S": 1}], ["A seaweed garden", {"S": 3}], ["Just sand", {}]]],
	["flag", "Finally, the very top.", [["A flag", {"P": 2}], ["A tiny crab statue", {"P": 1, "S": 2, "C": 1}], ["A coconut", {"S": 1, "C": -1}]]],
]
const JUDGES := [["Judge Pinchley", "P", Color("e0453a")], ["Judge Snippa", "S", Color("ff8f6b")], ["Judge Clawdette", "C", Color("c0553a")]]

var w                         # world_islands.gd
var isle: Node3D
var nm := ""
var g := 2.0
var r := 22.0
var id := ""
var blk: Array = []
var a0 := 0.0                 # land_isles.gd's main landmark bearing (things go opposite)
var t := 0.0
var spots := {}               # key -> Side.Spot (tests poke these)
var npcs := {}                # key -> NPC
var bits := {}                # key -> Node3D (animated parts)
var st := {}                  # per-activity runtime state


func setup(world, n: Node3D, d: Dictionary, ground: float, radius: float, isle_id: String, blockers: Array) -> void:
	w = world
	isle = n
	nm = str(d["name"])
	g = ground
	r = radius
	id = isle_id
	blk = blockers
	name = "Fun"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(nm)
	a0 = -PI * 0.5 + rng.randf_range(1.1, TAU - 1.1)
	n.add_child(self)
	match nm:
		"Pebble Pile": _skip_build()
		"Twin Teeth": _tide_build()
		"Snapjack Shoal": _hermit_build()
		"Lonely Palm": _palm_build()
		"Bottle Beach": pass
		"Tollbooth Isle": _permit_build()
		"Mushroom Atoll": _choir_build()
		"Kelpie Cove": _potion_build()
		"Bellbuoy Rock": _fish_build()
		"Lantern Rock": _lantern_build()
		"Old Watchtower": _signal_build()
		"Whale Bones": _ghost_build()
		"Cactus Key": _castle_build()
		"Painter's Perch": _pose_build()
		"Giant's Bathtub": _duck_build()
		"Scarecrow Isle": _crow_build()
		"Mizzen's Market": _cups_build()
		"Stormwatch Spire": _statue_build()
		"Frostbite Islet": _yeti_build()
	if nm in BOTTLE_CHAIN:
		_bottle_build()
	if not npcs.is_empty():
		_late_snap()


func _late_snap() -> void:
	var tree := get_tree()   # the scene may be reloaded between the two waits
	await tree.physics_frame
	await tree.physics_frame
	if is_inside_tree() and not st.has("snapped"):
		_snap_npcs()


func activity() -> String:
	return str(st.get("activity", ""))


func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	if not st.has("snapped") and t > 0.3:
		_snap_npcs()
	if bits.has("bottle"):
		_bottle_tick()
	match nm:
		"Pebble Pile": _skip_tick(delta)
		"Twin Teeth": _tide_tick()
		"Snapjack Shoal": _hermit_tick()
		"Mushroom Atoll": _choir_tick()
		"Bellbuoy Rock": _fish_tick(delta)
		"Lantern Rock": _lantern_tick(delta)
		"Old Watchtower": _signal_tick(delta)
		"Whale Bones": _ghost_tick()
		"Painter's Perch": _pose_tick(delta)
		"Giant's Bathtub": _duck_tick(delta)
		"Scarecrow Isle": _crow_tick(delta)
		"Frostbite Islet": _yeti_tick()


# ====================================================================== helpers

## Once physics is up: stand every activity NPC exactly on the ground below it.
func _snap_npcs() -> void:
	st["snapped"] = true
	var space := get_world_3d().direct_space_state
	for k in npcs:
		var n: Node3D = npcs[k]
		if not n.visible:
			continue
		var p := n.global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -10, 0), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			n.global_position.y = float(hit.position.y)
	if npcs.has("yolanda"):
		bits["home"] = (npcs["yolanda"] as Node3D).position
	if npcs.has("marrow"):
		bits["ghost_y"] = (npcs["marrow"] as Node3D).position.y


func _clear(p: Vector3, m: float) -> bool:
	if Vector2(p.x, p.z).length() < 6.8:
		return false   # centre: NPC / chest / climbing pillar
	for bl in blk:
		var b3: Vector3 = bl
		if Vector2(p.x - b3.x, p.z - b3.y).length() < b3.z + m:
			return false
	for k in bits:
		if str(k).begins_with("_pl") and (bits[k] as Vector3).distance_to(p) < m + 1.5:
			return false
	return true


## A free spot on the grass near bearing `a` at distance `rad` (island-local).
func _free(a: float, rad: float, m: float = 2.0) -> Vector3:
	var p := Vector3(cos(a) * rad, g, sin(a) * rad)
	for k in 16:
		var aa := a + float((k + 1) / 2) * 0.32 * (1.0 if k % 2 == 0 else -1.0)
		var rr := rad - float(k / 6) * 1.5
		var q := Vector3(cos(aa) * rr, g, sin(aa) * rr)
		if _clear(q, m):
			p = q
			break
	bits["_pl%d" % bits.size()] = p
	return p


## The beach (sand, y ~1) at bearing `a`.
func _shore(a: float, inset: float = 1.2) -> Vector3:
	var j := Toon.coast(absi(hash(nm)) % 100000, a)
	return Vector3(cos(a) * (r * j - inset), 1.0, sin(a) * (r * j - inset))


func _spot(key: String, pos: Vector3, prompt: String, use: Callable, can: Callable = Callable(), radius: float = 2.2):
	var s = Side.Spot.new()
	s.prompt = prompt
	s.on_use = use
	s.can = can
	s.interact_radius = radius
	s.position = pos
	add_child(s)
	spots[key] = s
	return s


func _npc(key: String, who: String, look: Dictionary, pos: Vector3, talk: Callable):
	var n = w._npc(self, who, look, pos, talk)
	npcs[key] = n
	return n


func _sign(pos: Vector3, title: String, lines: Array, rot: float = 0.0) -> void:
	PropsScript.signpost(self, pos, title, lines, rot)


func _face(pos: Vector3, to: Vector3) -> float:
	var d := to - pos
	return rad_to_deg(atan2(d.x, d.z))


func _ploc() -> Vector3:
	return isle.to_local(Game.player.global_position)


func _near(pos: Vector3, d: float) -> bool:
	var q := _ploc()
	return Vector2(q.x - pos.x, q.z - pos.z).length() < d and absf(q.y - pos.y) < 3.0


func _glow(c: Color, e: float = 1.6) -> StandardMaterial3D:
	return Toon.mat(c, false, e)


func _seethru(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _pay(n: int, key: String) -> void:
	Game.add_glass(n)
	Sfx.play("glass")
	Game.hud.toast("+" + Game.cur(n))
	if key != "":
		Game.set_flag(key)
	Game.request_save()


## A note (for the toadstool choir): one of Sfx's dings, re-pitched.
func _note(k: int) -> void:
	var s = Sfx._streams.get("score_ding") if "_streams" in Sfx else null
	if s == null:
		Sfx.play("pop")
		return
	var a := AudioStreamPlayer.new()
	a.stream = s
	a.bus = "SFX"
	a.pitch_scale = [1.0, 1.26, 1.5, 1.68][clampi(k, 0, 3)]
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)


func _bird(parent: Node3D, c: Color, s: float = 1.0) -> Node3D:
	var b := Node3D.new()
	parent.add_child(b)
	Toon.ball(b, 0.32 * s, c, Vector3(0, 0.32 * s, 0), Vector3(1.0, 0.85, 1.25))
	Toon.ball(b, 0.2 * s, c, Vector3(0, 0.62 * s, 0.22 * s))
	Toon.cyl(b, 0.0, 0.07 * s, 0.2 * s, Color("f2a93b"), Vector3(0, 0.6 * s, 0.45 * s), Vector3(90, 0, 0), false)
	for sx in [-1.0, 1.0]:
		Toon.ball(b, 0.04 * s, Color("161018"), Vector3(0.1 * sx * s, 0.68 * s, 0.36 * s), Vector3.ONE, false)
		Toon.box(b, Vector3(0.06, 0.2, 0.42) * s, c.darkened(0.15), Vector3(0.3 * sx * s, 0.36 * s, -0.02), Vector3(0, 0, -10 * sx))
	return b


# ====================================================================== Pebble Pile: stone skipping
# Mo's cove. Aim (an arrow sweeps across the skipping lane between two buoys)
# then time the throw (a power meter): lane accuracy x timing = skips.

func _skip_build() -> void:
	st["activity"] = "skip"
	var a := a0 + PI
	var p := _shore(a, 0.8)
	var out := Vector3(cos(a), 0, sin(a))
	st["skip_pos"] = p
	st["skip_dir"] = out
	st["phase"] = ""
	var side := out.cross(Vector3.UP)
	for sx in [-1.0, 1.0]:
		var b: Vector3 = p + out * 11.0 + side * 2.4 * sx
		Toon.cyl(isle, 0.45, 0.55, 1.0, Color("f7f3ea"), Vector3(b.x, 0.2, b.z))
		Toon.cyl(isle, 0.47, 0.47, 0.3, Color("e0453a"), Vector3(b.x, 0.45, b.z), Vector3.ZERO, false)
		Toon.ball(isle, 0.18, Color("ffd23f"), Vector3(b.x, 0.85, b.z))
	# a little pile of flat stones and Mo's record board
	for k in 5:
		Toon.ball(isle, 0.28, Color("9a96a8").lightened(0.06 * k), p - out * 1.4 + side * (1.6 + k * 0.25) + Vector3(0, 0.12 + k * 0.1, 0), Vector3(1.2, 0.35, 1.0))
	_sign(p - out * 2.0 - side * 2.2 + Vector3(0, 0.2, 0), "Mo's Skipping Record", ["MO'S SKIPPING RECORD: %d SKIPS.\n(Kevin also did %d. Kevin is a rock. I threw him.)" % [SKIP_RECORD, SKIP_RECORD], "Aim down the lane between the buoys, then throw at the top of your swing. Flat stones only. No crying."], _face(p, p + out))
	_spot("skip", p, "Play: Stone Skipping", _skip_start)
	var best := Toon.sign_label(self, "", p - out * 2.0 - side * 2.2 + Vector3(0, 2.9, 0), 40, Color("fff2a8"))
	bits["best"] = best
	_skip_best_label()
	var arrow := Node3D.new()
	arrow.visible = false
	add_child(arrow)
	var sh := Toon.box(arrow, Vector3(0.18, 0.05, 3.2), Color("fff2a8"), Vector3(0, 0, 2.2), Vector3.ZERO, false)
	sh.material_override = _glow(Color("fff2a8"), 1.2)
	var tip := Toon.add_mesh(arrow, Toon.prism_mesh(Vector3(0.7, 0.7, 0.05)), Color("fff2a8"), Vector3(0, 0, 4.0), Vector3(90, 0, 0), false)
	tip.material_override = _glow(Color("fff2a8"), 1.2)
	bits["arrow"] = arrow
	var meter := Toon.sign_label(self, "", p + Vector3(0, 3.2, 0), 64, Color("fff2a8"))
	meter.visible = false
	bits["meter"] = meter


func _skip_start() -> void:
	if str(st["phase"]) != "":
		return
	var p: Vector3 = st["skip_pos"]
	var out: Vector3 = st["skip_dir"]
	Game.player.global_position = isle.to_global(p + Vector3(0, 0.6, 0))
	Game.player.velocity = Vector3.ZERO
	if "model" in Game.player and Game.player.model:
		Game.player.model.rotation.y = atan2(out.x, out.z)
	Game.lock()
	st["phase"] = "aim"
	st["pt"] = 0.0
	(bits["arrow"] as Node3D).visible = true
	(bits["arrow"] as Node3D).position = p + Vector3(0, 0.3, 0)
	MG.start("Stone Skipping", "Aim down the lane between the buoys, then throw at the top of the swing! Beat %d skips." % SKIP_RECORD, [["interact", "Aim / Throw"], ["cancel", "Stop"]])


func _skip_tick(delta: float) -> void:
	var ph := str(st["phase"])
	if ph == "" or ph == "fly":
		return
	st["pt"] = float(st["pt"]) + delta
	var pt: float = st["pt"]
	var out: Vector3 = st["skip_dir"]
	var base := atan2(out.x, out.z)
	if ph == "aim":
		st["aim"] = sin(pt * 2.1) * 0.95
		(bits["arrow"] as Node3D).rotation.y = base + float(st["aim"])
	elif ph == "power":
		st["pow"] = pingpong(pt * 1.4, 1.0)
		var n := int(round(float(st["pow"]) * 12.0))
		(bits["meter"] as Label3D).text = "POWER\n[" + "#".repeat(n) + "-".repeat(12 - n) + "]\n" + " ".repeat(10) + "^"
	if Game.pressed("cancel"):
		_skip_end()
		return
	if Game.pressed("interact") or Game.pressed("attack") or Game.pressed("confirm"):
		skip_press()


## Lock in the aim, then the power (also driven by tests).
func skip_press() -> void:
	if str(st["phase"]) == "aim":
		st["aim_q"] = clampf(1.0 - absf(float(st.get("aim", 0.0))) / 0.55, 0.0, 1.0)
		st["phase"] = "power"
		st["pt"] = 0.0
		(bits["meter"] as Label3D).visible = true
		Game.hud.toast(Game.fmt("POWER: press {interact} as the bar hits the ^ mark (near the top)."), 4.0)
	elif str(st["phase"]) == "power":
		st["time_q"] = clampf(1.0 - absf(float(st.get("pow", 0.0)) - 0.85) / 0.5, 0.0, 1.0)
		skip_throw(float(st["aim_q"]), float(st["time_q"]))


static func skip_count(aim_q: float, time_q: float) -> int:
	if aim_q <= 0.0:
		return 0
	return int(round(1.0 + 10.0 * pow(aim_q, 0.8) * pow(time_q, 1.2)))


func skip_throw(aim_q: float, time_q: float) -> void:
	st["phase"] = "fly"
	(bits["meter"] as Label3D).visible = false
	var n := skip_count(aim_q, time_q)
	st["last"] = n
	var p: Vector3 = st["skip_pos"]
	var out: Vector3 = st["skip_dir"]
	var dir := out.rotated(Vector3.UP, float(st.get("aim", 0.0)) if aim_q < 1.0 else 0.0)
	var stone := Toon.ball(self, 0.22, Color("9a96a8"), p + Vector3(0, 1.4, 0), Vector3(1.2, 0.35, 1.0))
	Sfx.play("swish")
	var at := p + dir * 3.0
	var tw := create_tween()
	tw.tween_property(stone, "position", Vector3(at.x, 0.1, at.z), 0.25)
	await tw.finished
	if n == 0:
		Fx.splash(isle.to_global(at))
		Sfx.play("splash_small")
	var hop := 3.4
	for k in n:
		Fx.splash(isle.to_global(stone.position))
		Sfx.play("splash_small", 0.15)
		var lab := Toon.sign_label(self, str(k + 1), stone.position + Vector3(0, 1.2, 0), 70, Color("fff2a8"))
		get_tree().create_timer(0.9, false).timeout.connect(lab.queue_free)
		var to := stone.position + dir * hop
		to.y = 0.1
		var from := stone.position
		var h := 0.25 + hop * 0.18
		var tw2 := create_tween()
		tw2.tween_method(func(k2: float) -> void: stone.position = from.lerp(to, k2) + Vector3(0, sin(k2 * PI) * h, 0), 0.0, 1.0, 0.1 + hop * 0.05)
		await tw2.finished
		hop *= 0.86
	stone.queue_free()
	_skip_end()
	await _skip_result(n)


func _skip_end() -> void:
	(bits["arrow"] as Node3D).visible = false
	(bits["meter"] as Label3D).visible = false
	if str(st["phase"]) != "":
		st["phase"] = ""
		Game.unlock()


func _skip_best_label() -> void:
	var b := int(Game.flags.get("if_skip_best", 0))
	(bits["best"] as Label3D).text = ("Your best: %d" % b) if b > 0 else ""


func _skip_result(n: int) -> void:
	var best := int(Game.flags.get("if_skip_best", 0))
	if n > best:
		Game.flags["if_skip_best"] = n
		_skip_best_label()
	if n == 0:
		await Game.say([["Mo", "That one hit a rock. Rock fact: rocks are the natural enemy of skipping. Aim down the lane!"]])
	elif n <= SKIP_RECORD:
		var lines := ["%d skips. Respectable. A pebble could do that. A confident pebble." % n, "%d! Not bad! Throw it flatter. Think FLAT thoughts." % n, "%d skips. Kevin is unimpressed. Kevin is always unimpressed." % n]
		await Game.say([["Mo", lines[n % 3] + ("\n(Aim straight down the lane, and throw right at the top of the power swing.)" if n <= 3 else "")]])
	else:
		if not Game.flag("if_skip_won"):
			await Game.say([["Mo", "%d SKIPS?! That's... that beats my record! That beats KEVIN'S record!" % n], ["Mo", "I've been training for nine years! Take my prize money. I'm going to go lie face down in the sand for a bit."]])
			_pay(40, "if_skip_won")
		else:
			await Game.say([["Mo", "%d! You're a natural. Have you considered a career in rocks?" % n]])
	var hat := n >= SKIP_HAT and not Game.flag("cos_skimmer")
	if hat:
		await Game.say([["Mo", "TEN?! Nobody does ten. Here. My lucky skimming bandana. It's been washed. Once."]])
		await Story.give_cosmetic("skimmer")
	if await MG.results("Stone Skipping", {"score": "%d skips" % n, "best": "%d skips" % maxi(best, n), "new_best": n > best and best > 0,
			"reward": "Skimmer Bandana" if hat else "", "won": n > SKIP_RECORD}):
		_skip_start()


# ====================================================================== Twin Teeth: the tide cave
# A sea cave in the rocks only opens at low tide (dawn and dusk). Old Tom will
# let you nap on his deckchair until the tide goes out.

static func low_tide(h: float) -> bool:
	return (h >= 5.0 and h < 8.5) or (h >= 17.0 and h < 20.5)


func _hour() -> float:
	return float(Game.main.time_of_day) if Game.main and "time_of_day" in Game.main else 10.0


func _tide_build() -> void:
	st["activity"] = "tide"
	var a := a0 + PI * 0.75
	var c := _free(a, r - 9.0, 4.0)
	var out := Vector3(c.x, 0, c.z).normalized()
	var cave := Node3D.new()
	cave.position = c
	cave.rotation.y = atan2(out.x, out.z)
	isle.add_child(cave)
	var rock := Color("8d8a99")
	for k in 7:
		var aa := PI * 0.08 + k * PI * 0.14
		Toon.rock(cave, Vector3(cos(aa) * 3.0, 0.8, -sin(aa) * 3.0), 1.9, rock, 1.1)
	Toon.rock(cave, Vector3(-3.1, 0.8, 1.0), 1.8, rock, 1.1)
	Toon.rock(cave, Vector3(3.1, 0.8, 1.0), 1.8, rock, 1.1)
	Toon.solid_box(cave, Vector3(8.0, 1.0, 7.4), rock.darkened(0.08), Vector3(0, 3.4, -0.2), Vector3(0, 0, 3))
	Toon.rock(cave, Vector3(0, 4.4, -0.8), 2.6, rock, 0.6)
	# barnacles + a shell sign
	for k in 6:
		Toon.ball(cave, 0.18, Color("efe3c8"), Vector3(-2.4 + k * 0.95, 2.9, 2.4), Vector3(1, 0.6, 1), false)
	var holder := Node3D.new()
	add_child(holder)
	holder.position = c
	holder.rotation.y = cave.rotation.y
	PropsScript.chest(holder, Vector3(0, 0, -0.6), "if_tide_chest", {"glass": 50})
	# the tide: a sheet of sea water filling the mouth, and a wall while it's in
	var water := MeshInstance3D.new()
	water.mesh = Toon.box_mesh(Vector3(5.2, 2.6, 0.6))
	water.material_override = _seethru(Color(0.35, 0.75, 0.9, 0.72))
	water.position = Vector3(0, 1.3, 2.3)
	holder.add_child(water)
	var foam := Toon.box(holder, Vector3(5.4, 0.25, 0.8), Color("f4fbff"), Vector3(0, 2.6, 2.3), Vector3.ZERO, false)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(5.2, 4.0, 0.8)
	cs.shape = bs
	cs.position = Vector3(0, 2.0, 2.3)
	wall.add_child(cs)
	holder.add_child(wall)
	bits["water"] = water
	bits["foam"] = foam
	bits["wall"] = cs
	st["open"] = null
	var sp := c + out * 5.5
	_sign(sp + out.cross(Vector3.UP) * 3.0, "Tide Cave", ["THE TIDE CAVE. Opens at LOW TIDE only:\nat dawn, and at dusk.", "(Signed, the Tide. The Tide is very busy.)"], _face(sp, c))
	var tom = _npc("tom", "Old Tom Tidesworth", {"skin": Color("e8b896"), "shirt": Color("f4efe2"), "pants": Color("3b5f8a"), "hair": Color("e8e8f0"), "beard": Color("e8e8f0"), "hat": "souwester", "hat_color": Color("ffd23f"), "body": "round"}, sp - out.cross(Vector3.UP) * 3.5, _talk_tom)
	tom.important = not Game.flag("if_tide_chest")
	Toon.box(self, Vector3(1.0, 0.5, 1.6), Color("e0453a"), sp - out.cross(Vector3.UP) * 5.0 + Vector3(0, 0.35, 0), Vector3(-15, 0, 0))


func _tide_tick() -> void:
	var lo := low_tide(_hour())
	if st["open"] != null and bool(st["open"]) == lo:
		return
	var first: bool = st["open"] == null
	st["open"] = lo
	(bits["wall"] as CollisionShape3D).disabled = lo
	var wtr: MeshInstance3D = bits["water"]
	var fo: MeshInstance3D = bits["foam"]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(wtr, "position:y", -1.6 if lo else 1.3, 2.0)
	tw.tween_property(fo, "position:y", -0.5 if lo else 2.6, 2.0)
	if lo and not first and Game.cell_of(Game.player.global_position) == Game.cell_of(isle.global_position):
		Game.hud.toast("The tide is going out... the Tide Cave is open!")


func _talk_tom() -> void:
	if Game.flag("if_tide_chest"):
		Game.say([["Old Tom Tidesworth", ["The tide goes out, the tide comes in. Sixty years I've watched it. Still haven't seen it cheat.", "I'm not lazy. I'm tide-adjacent."].pick_random()]])
		return
	if low_tide(_hour()):
		Game.say([["Old Tom Tidesworth", "Tide's out! Quick, the cave's open! Go on, before the sea remembers!"]])
		return
	var r2: int = await Game.ask("Old Tom Tidesworth", "There's a cave in them rocks. Treasure, they say. But the sea sits in its mouth till low tide: dawn and dusk. Fancy a nap in my spare deckchair till then?", ["Nap until low tide", "I'll come back later"])
	if r2 == 0:
		await Game.say([["Old Tom Tidesworth", "Lovely. Zzzz... you too. Zzzz..."]])
		skip_to_low_tide()
		await Game.say([["★", "You wake up with sand in your ears. The tide has gone out!"]])
	else:
		Game.say([["Old Tom Tidesworth", "Suit yourself. Dawn or dusk. The Tide doesn't do appointments."]])


func skip_to_low_tide() -> void:
	if Game.main and "time_of_day" in Game.main:
		var h := _hour()
		Game.main.time_of_day = 17.3 if h >= 8.5 and h < 17.0 else 5.3


# ====================================================================== Snapjack Shoal: hermit crab housing
# Three shivering hermit crabs need new shells: small, medium and large.
# The shells are lying about; carry one at a time and match the size.

const HERMIT_S := [0.22, 0.34, 0.48]
const HERMIT_NAMES := ["Pip", "Mortimer", "Big Sheila Jr."]


func _hermit_build() -> void:
	st["activity"] = "hermits"
	st["carry"] = -1
	var a := a0 + PI
	var shelly := _free(a, 9.0)
	_npc("shelly", "Shelly Shellworth, Realtor", {"skin": Color("ffb3a0"), "shirt": Color("e0453a"), "pants": Color("2b2f45"), "hair": Color("ffd23f"), "hair_style": "bob", "glasses": true}, shelly, _talk_shelly).important = not Game.flag("sq_hermits_done")
	_sign(shelly + Vector3(1.8, 0, 1.2), "Shellworth Realty", ["SHELLWORTH REALTY\nLuxury Living for Discerning Crustaceans", "\"Location, location, crustacean.\""], _face(shelly, Vector3.ZERO))
	var order := [2, 0, 1]   # shells lie away from their owners
	for k in 3:
		var hp := _free(a + 1.2 + k * 1.3, 12.0)
		var hn := Node3D.new()
		hn.position = hp
		hn.rotation.y = atan2(-hp.x, -hp.z)
		add_child(hn)
		var crab := CM.animal("crab", Color("ff9ec4"), HERMIT_S[k], Color(0, 0, 0, 0))
		hn.add_child(crab)
		var shell := _shell_mesh(hn, HERMIT_S[k] * 2.6, Vector3(0, HERMIT_S[k] * 1.7, -HERMIT_S[k] * 0.6))
		shell.visible = Game.flag("if_hermit_%d" % k)
		bits["hermit%d" % k] = hn
		bits["hshell%d" % k] = shell
		Toon.sign_label(hn, HERMIT_NAMES[k], Vector3(0, HERMIT_S[k] * 3.2 + 0.6, 0), 36)
		_spot("hermit%d" % k, hp, "Talk: " + HERMIT_NAMES[k], _talk_hermit.bind(k), Callable(), 2.0 + HERMIT_S[k])
		var sp := _shore(a + 0.8 + order[k] * 1.6 + 0.5, 2.0)
		var lying := Node3D.new()
		lying.position = sp
		add_child(lying)
		_shell_mesh(lying, HERMIT_S[k] * 2.6, Vector3(0, HERMIT_S[k] * 0.9, 0))
		lying.visible = not Game.flag("if_hermit_%d" % k)
		bits["shell%d" % k] = lying
		_spot("shell%d" % k, sp, "Pick up the %s shell" % ["small", "medium", "big"][k], take_shell.bind(k), func() -> bool: return lying.visible, 1.8)


func _shell_mesh(parent: Node3D, s: float, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	Toon.cyl(n, 0.0, s * 0.5, s * 0.9, Color("f2c6a0"), Vector3(0, s * 0.2, -s * 0.1), Vector3(-60, 0, 0))
	Toon.ball(n, s * 0.42, Color("e8a27a"), Vector3(0, 0, s * 0.1), Vector3(1, 0.9, 1.1))
	Toon.add_mesh(n, Toon.torus_mesh(s * 0.2, s * 0.32), Color("c97a5a"), Vector3(0, s * 0.05, s * 0.1), Vector3(0, 0, 90), false)
	return n


func take_shell(k: int) -> void:
	var c: int = st["carry"]
	if c >= 0:
		(bits["shell%d" % c] as Node3D).visible = true
	st["carry"] = k
	(bits["shell%d" % k] as Node3D).visible = false
	Sfx.play("pop")
	Game.hud.toast("You picked up the %s shell.%s" % [["small", "medium", "big"][k], " (You put the other one back. Shells are heavy. Emotionally.)" if c >= 0 else ""])
	Story.start_quest("hermits")


func _talk_hermit(k: int) -> void:
	var who: String = HERMIT_NAMES[k]
	if Game.flag("if_hermit_%d" % k):
		Game.say([[who, ["I love my new home. I've already put up a tiny painting.", "Cosy! Snug! Mine! Please don't knock, I'm napping.", "The neighbours are crabs. Crabby crabs. But I don't mind."][k]]])
		return
	var c: int = st["carry"]
	if c < 0:
		var want := ["Brr! I'm SO small and SO cold. I need a teeny shell. The teeniest!", "I'm medium. Medium crab, medium dreams. Medium shell, please. Not fussy. A bit fussy.", "Do you see the size of me? I need the BIGGEST shell on the beach. I am big-boned!"]
		Story.start_quest("hermits")
		await Game.say([[who, want[k]], ["★", "(The empty shells are lying on the beach.)"]])
		return
	if c != k:
		await Game.say([[who, ("It's huge! I'd rattle around like a pea in a bucket!" if c > k else "I can't fit in that! My bottom would stick out! Everyone would SEE!")]])
		return
	st["carry"] = -1
	Game.set_flag("if_hermit_%d" % k)
	(bits["hshell%d" % k] as Node3D).visible = true
	Fx.sparks(isle.to_global((bits["hermit%d" % k] as Node3D).position + Vector3(0, 0.6, 0)))
	Sfx.play("chirp")
	await Game.say([[who, ["A home! A HOME! I'm going to cry little salty tears!", "Ooh. Medium. Perfect. I'll take it. No viewing needed.", "BIG! Room for a sofa! I don't own a sofa. I'll get a sofa."][k]]])
	if hermits_housed() == 3:
		Game.hud.toast("Every hermit crab has a home! Tell Shelly the realtor.")


func hermits_housed() -> int:
	var n := 0
	for k in 3:
		if Game.flag("if_hermit_%d" % k):
			n += 1
	return n


func _talk_shelly() -> void:
	if Game.flag("sq_hermits_done"):
		Game.say([["Shelly Shellworth, Realtor", ["Business is booming! Crustacean real estate never goes down. Except at high tide.", "If you hear of any empty shells, call me. I'm on every rock."].pick_random()]])
		return
	if hermits_housed() == 3:
		await Game.say([["Shelly Shellworth, Realtor", "All three housed! You're a natural! Sign here, here, and... here. Lovely."], ["Shelly Shellworth, Realtor", "Your commission, as promised. Never say Shellworth Realty doesn't pay. We pay. Eventually. Today!"]])
		Story.finish_quest("hermits")
		_pay(40, "")
		npcs["shelly"].important = false
		return
	Story.start_quest("hermits")
	await Game.say([["Shelly Shellworth, Realtor", "Darling! The housing market on this beach is a DISASTER. Three hermit crabs, no shells. Shivering! Bare-bottomed!"], ["Shelly Shellworth, Realtor", "The empty shells are lying about on the beach. Small, medium, big. Match each crab to the right size. I'll pay commission!"]])


func _hermit_tick() -> void:
	for k in 3:
		if not Game.flag("if_hermit_%d" % k):
			var hn: Node3D = bits["hermit%d" % k]
			hn.rotation.z = sin(t * 30.0 + k) * 0.05   # shivering


# ====================================================================== Lonely Palm: coconut friends
# The palm is lonely. Shake it for a coconut, plant it in a sandy mound; three
# new little palms make it very happy.

func _palm_build() -> void:
	st["activity"] = "palm"
	st["coco"] = false
	var a := a0 + PI + 0.7
	var pp := _free(a, 10.0, 3.0)
	Toon.palm(isle, pp, 7.0, 8)
	Toon.ball(isle, 0.5, Color("f28a1e"), pp + Vector3(0.5, 0.25, 0.9))
	_spot("palm", pp + Vector3(0, 0, 0.8), "Talk: Palm", _talk_palm, Callable(), 2.4)
	_spot("shake", pp + Vector3(0, 0, -0.8), "Shake the palm", _shake_palm, func() -> bool: return not bool(st["coco"]) and palms_planted() < 3, 2.0)
	bits["palm_at"] = pp
	for k in 3:
		var mp := _free(a + 1.4 + k * 1.2, 13.0, 2.0)
		var mound := Toon.ball(self, 0.9, Color("e8cf8a"), mp + Vector3(0, -0.25, 0), Vector3(1.2, 0.5, 1.2))
		bits["mound%d" % k] = mound
		var sap := Toon.palm(self, mp, 3.4, 18)
		sap.visible = Game.flag("if_palm_%d" % k)
		bits["sap%d" % k] = sap
		_spot("mound%d" % k, mp, "Plant the coconut", plant.bind(k), func() -> bool: return bool(st["coco"]) and not Game.flag("if_palm_%d" % k), 2.0)


func palms_planted() -> int:
	var n := 0
	for k in 3:
		if Game.flag("if_palm_%d" % k):
			n += 1
	return n


func _shake_palm() -> void:
	Sfx.play("swish")
	var pp: Vector3 = bits["palm_at"]
	var tw := create_tween()
	var nut := Toon.ball(self, 0.4, Color("8a5a2b"), pp + Vector3(0.6, 6.2, 0.4))
	tw.tween_property(nut, "position:y", g + 0.4, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	Sfx.play("hit")
	nut.queue_free()
	st["coco"] = true
	Game.hud.toast("BONK. A coconut! Plant it in one of the sandy mounds.")


func plant(k: int) -> void:
	st["coco"] = false
	Game.set_flag("if_palm_%d" % k)
	var sap: Node3D = bits["sap%d" % k]
	sap.visible = true
	sap.scale = Vector3.ONE * 0.05
	create_tween().tween_property(sap, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.sparks(isle.to_global(sap.position + Vector3(0, 1.0, 0)), Color("bff7a8"), 8)
	Sfx.play("pop")
	var n := palms_planted()
	Game.hud.toast("A little palm sprouts! (%d/3)%s" % [n, " The Lonely Palm is rustling at you..." if n == 3 else ""])


func _talk_palm() -> void:
	var n := palms_planted()
	if Game.flag("if_palm_done"):
		Game.say([["The Lonely Palm", ["We're a GROVE now. Grove life. Rustle rustle.", "The little ones keep asking where coconuts come from. I tell them: the sky."].pick_random()]])
	elif n == 3:
		await Game.say([["The Lonely Palm", "Friends? FRIENDS! Look at them! Little leafy babies! I'm not lonely! I'm the Moderately Social Palm now!"], ["The Lonely Palm", "Take this. Somebody buried it in my roots years ago. It tickled."]])
		_pay(30, "if_palm_done")
	else:
		await Game.say([["The Lonely Palm", "*rustle*... Oh. A visitor. Nobody visits. It's just me, the sand, and the crushing silence of the sea."], ["The Lonely Palm", "If only I had some friends... I DO have coconuts. Shake me. Plant them in those sandy mounds. (%d/3 planted)" % n]])


# ====================================================================== Bottle Post (Bottle Beach -> Lonely Palm -> Lantern Rock -> Giant's Bathtub -> Bottle Beach)

const BOTTLE_TEXT := [
	["\"Ahoy! Cap'n Corky here. I've buried me treasure, and I've hidden the way in bottles, as is TRADITION.\"", "\"Next bottle: where a palm stands all alone and sulks.\""],
	["\"Well done! Bottle two of four. Next: an island of lanterns, where the lights never sleep.\"", "\"P.S. Recycle yer bottles.\""],
	["\"Bottle three! Next: the biggest bird in the biggest bathtub. Don't make eye contact.\""],
	["\"Last one! Now go home to the beach where ye found me first bottle, and dig beside the driftwood X.\""],
]


func bottle_stage() -> int:
	return int(Game.flags.get("if_bottle", 0))


func _bottle_build() -> void:
	var k := BOTTLE_CHAIN.find(nm)
	st["bottle_k"] = k
	if nm == "Bottle Beach":
		st["activity"] = "bottles"
	var bp := _shore(a0 + PI + 0.9 + k * 0.4, 1.6)
	var b := Node3D.new()
	b.position = bp + Vector3(0, 0.15, 0)
	b.rotation = Vector3(0, k * 1.3, deg_to_rad(80))
	add_child(b)
	var gl := Toon.cyl(b, 0.16, 0.2, 0.55, Color("5fc08a"), Vector3.ZERO, Vector3.ZERO, false)
	gl.material_override = _seethru(Color(0.4, 0.85, 0.55, 0.8))
	Toon.cyl(b, 0.07, 0.08, 0.22, Color("5fc08a"), Vector3(0, 0.36, 0), Vector3.ZERO, false)
	Toon.cyl(b, 0.06, 0.06, 0.1, Color("8a5a2b"), Vector3(0, 0.5, 0))
	Toon.box(b, Vector3(0.14, 0.3, 0.02), Color("f4efe2"), Vector3(0, 0.0, 0), Vector3.ZERO, false)
	bits["bottle"] = b
	_spot("bottle", bp, "Read the bottle", read_bottle.bind(k), func() -> bool: return bottle_stage() == k, 2.0)
	if nm == "Bottle Beach":
		var xp := _shore(a0 + PI - 0.5, 3.5)
		var x := Node3D.new()
		x.position = xp + Vector3(0, 0.05, 0)
		add_child(x)
		for s in [-1.0, 1.0]:
			Toon.box(x, Vector3(0.25, 0.18, 2.2), Color("a08260"), Vector3.ZERO, Vector3(0, 45 * s, 0))
		bits["x"] = x
		_spot("dig", xp, "Dig beside the X", dig_corky, func() -> bool: return bottle_stage() == 4, 2.2)
		if Game.flag("if_bottle_dug"):
			PropsScript.chest(self, xp + Vector3(0, -0.1, 1.4), "if_corky_chest", {"glass": 80})


func _bottle_tick() -> void:
	var b: Node3D = bits["bottle"]
	b.visible = bottle_stage() == int(st["bottle_k"])
	if bits.has("x"):
		(bits["x"] as Node3D).visible = bottle_stage() == 4


func read_bottle(k: int) -> void:
	if bottle_stage() != k:
		return
	Game.flags["if_bottle"] = k + 1
	Game.request_save()
	Sfx.play("pop")
	if k == 0:
		Story.start_quest("bottlepost")
	var lines: Array = []
	for s in BOTTLE_TEXT[k]:
		lines.append(["Message in a bottle", s])
	lines.append(["★", "Bottle Post: %d of 4 bottles read." % (k + 1)])
	await Game.say(lines)
	(bits["bottle"] as Node3D).visible = false


func dig_corky() -> void:
	if bottle_stage() != 4 or Game.flag("if_bottle_dug"):
		return
	Game.set_flag("if_bottle_dug")
	Game.flags["if_bottle"] = 5
	Fx.dust(isle.to_global((bits["x"] as Node3D).position), 8)
	Sfx.play("break")
	var xp: Vector3 = (bits["x"] as Node3D).position
	var c := PropsScript.chest(self, xp + Vector3(0, -1.2, 1.4), "if_corky_chest", {"glass": 80})
	create_tween().tween_property(c, "position:y", xp.y - 0.1, 0.8)
	Story.finish_quest("bottlepost")
	await Game.say([["★", "You dig and dig... CLUNK! Cap'n Corky's treasure chest!"], ["Cap'n Corky (a note on the lid)", "\"Ye found it! Ye're a proper bottle-follower. Spend it on something silly.\""]])


# ====================================================================== Tollbooth Isle: the Permit Bureau
# "Sitting by permit only." Two clerks will only stamp the form after the other
# one has. The suggestion box breaks the loop. Then: the bench. The best sit.

func _permit_build() -> void:
	st["activity"] = "permit"
	var a := a0 + PI
	var bench := _free(a, 11.0, 2.5)
	var rot := _face(bench, Vector3.ZERO)
	var bn := Node3D.new()
	bn.position = bench
	bn.rotation_degrees.y = rot
	isle.add_child(bn)
	Toon.box(bn, Vector3(2.4, 0.15, 0.8), Color("8a5a2b"), Vector3(0, 0.55, 0))
	Toon.box(bn, Vector3(2.4, 0.6, 0.12), Color("8a5a2b"), Vector3(0, 0.95, -0.38))
	for sx in [-1.0, 1.0]:
		Toon.box(bn, Vector3(0.15, 0.55, 0.7), Color("5a3a1f"), Vector3(1.0 * sx, 0.27, 0))
	Toon.sign_label(self, "SITTING BY PERMIT ONLY", bench + Vector3(0, 2.0, 0), 34, Color("ffd23f"))
	_spot("bench", bench, "Sit on the bench", _use_bench, Callable(), 2.2)
	var d1 := _free(a + 1.3, 11.0, 2.5)
	var d2 := _free(a - 1.3, 11.0, 2.5)
	for dp in [d1, d2]:
		var dv: Vector3 = dp
		Toon.box(isle, Vector3(1.8, 1.0, 0.9), Color("d9483b"), dv - Vector3(dv.x, 0, dv.z).normalized() * 1.1 + Vector3(0, 0.5, 0), Vector3(0, _face(dv, Vector3.ZERO), 0))
	_npc("bertie", "Bertie, Stamp Clerk", {"skin": Color("a8c070"), "shirt": Color("f4efe2"), "pants": Color("3b3b3b"), "hair": Color("3b5f2b"), "glasses": true, "bowtie": Color("e0453a")}, d1, _talk_clerk.bind(1))
	_npc("brenda", "Brenda, Senior Stamp Clerk", {"skin": Color("a8c070"), "shirt": Color("8a5a2b"), "pants": Color("3b3b3b"), "hair": Color("6b4423"), "hair_style": "bun", "glasses": true}, d2, _talk_clerk.bind(2))
	var bx := _free(a + 2.3, 10.0, 2.0)
	Toon.box(isle, Vector3(0.7, 0.9, 0.7), Color("3f6fd9"), bx + Vector3(0, 0.45, 0))
	Toon.box(isle, Vector3(0.12, 1.2, 0.12), Color("5a3a1f"), bx + Vector3(0, -0.2, 0))
	Toon.box(isle, Vector3(0.4, 0.05, 0.1), Color("161018"), bx + Vector3(0, 0.85, 0.36), Vector3.ZERO, false)
	_spot("box", bx, "Use the suggestion box", _use_box, Callable(), 1.8)


func _talk_clerk(who: int) -> void:
	var nm2 := "Bertie, Stamp Clerk" if who == 1 else "Brenda, Senior Stamp Clerk"
	var other := "Brenda" if who == 1 else "Bertie"
	if Game.flag("sq_permit_done"):
		Game.say([[nm2, ["Next please! ...Oh, it's you. Enjoy your sitting.", "Have you considered a Permit to Lean? Very exclusive."].pick_random()]])
		return
	if Game.flag("if_permit_box"):
		if Game.flag("if_stamp_%d" % who):
			Game.say([[nm2, "Already stamped! Go and get %s's stamp. If %s dares." % [other, other]]])
			return
		Game.set_flag("if_stamp_%d" % who)
		Sfx.play("hit")
		await Game.say([[nm2, "A suggestion has been received. It says... 'one of you just go FIRST'. Hm. HMM. Radical."], [nm2, "*KA-CHUNK* There. Stamped. Don't tell anyone I went first."]])
		if Game.flag("if_stamp_1") and Game.flag("if_stamp_2"):
			Game.hud.toast("Both stamps! Your Permit to Sit is valid. Go and sit on the bench!")
		return
	Story.start_quest("permit")
	Game.set_flag("if_permit_ask_%d" % who)
	await Game.say([[nm2, "Form 27-B, Permission to Sit. Lovely form. I can stamp it right after %s has stamped it." % other], [nm2, "Rules are rules. I didn't make them. %s made them. Or I did. It's a long story." % other]])


func _use_box() -> void:
	if not (Game.flag("if_permit_ask_1") and Game.flag("if_permit_ask_2")):
		Game.say([["Suggestion box", "A box for SUGGESTIONS. It's empty. You don't have any suggestions yet. (Talk to the clerks first.)"]])
		return
	if Game.flag("if_permit_box"):
		Game.say([["Suggestion box", "Your suggestion is being considered. Loudly. By both clerks."]])
		return
	Game.set_flag("if_permit_box")
	await Game.say([["★", "You write a suggestion: \"Maybe ONE of you could go FIRST?\" and post it in the box."], ["Bertie, Stamp Clerk", "*gasp* Brenda! A suggestion!"], ["Brenda, Senior Stamp Clerk", "*gasp* Bertie! It's... it's genius!"]])


func _use_bench() -> void:
	if Game.flag("sq_permit_done"):
		Game.heal(4)
		Game.say([["★", ["Wren sits on the bench. It's very official. She feels rested.", "Sitting. Legally. Wonderful."].pick_random()]])
		return
	if Game.flag("if_stamp_1") and Game.flag("if_stamp_2"):
		Story.finish_quest("permit")
		Game.heal(20)
		await Game.say([["★", "You show your double-stamped Permit to Sit, and sit down on the bench."], ["★", "It is the best sit of your whole life. You feel completely rested."], ["Barnaby (from far away)", "I SAW THAT! ...It's all in order. Carry on. Here's your sitting bonus!"]])
		_pay(25, "")
		return
	Story.start_quest("permit")
	Game.say([["Bench", "A lovely bench. A sign says: SITTING BY PERMIT ONLY.\nPermits: see the Stamp Clerks (Bertie and Brenda)."]])


# ====================================================================== Mushroom Atoll: the toadstool choir
# Four big ringing toadstools. Grandma Chanterelle hums the old song; hop on
# them in the right order.

func _choir_build() -> void:
	st["activity"] = "choir"
	st["seq"] = []
	st["on"] = -1
	var a := a0 + PI
	var mid := _free(a, 12.0, 6.0)
	var side := Vector3(mid.x, 0, mid.z).normalized().cross(Vector3.UP)
	for k in 4:
		var pp := mid + side * (k - 1.5) * 2.9 + Vector3(mid.x, 0, mid.z).normalized() * (absf(k - 1.5) - 1.0) * -1.2
		var pad := Node3D.new()
		pad.position = pp
		add_child(pad)
		Toon.cyl(pad, 0.3, 0.35, 0.5, Color("f4efe2"), Vector3(0, 0.25, 0))
		var cap := Toon.solid(pad, Toon.cyl_mesh(0.9, 1.2, 0.45, 14), PAD_COLS[k], Vector3(0, 0.62, 0))
		for s in 3:
			Toon.ball(cap, 0.14, Color("f7f3ea"), Vector3(cos(s * 2.1) * 0.6, 0.22, sin(s * 2.1) * 0.6), Vector3(1, 0.4, 1), false)
		bits["pad%d" % k] = pad
	bits["mid"] = mid
	var gp := mid - Vector3(mid.x, 0, mid.z).normalized() * 3.5 + side * 4.5
	_npc("granny", "Grandma Chanterelle", {"skin": Color("f2e2c8"), "shirt": Color("e0453a"), "pants": Color("f4efe2"), "hair": Color("f4efe2"), "hair_style": "bun", "hat": "wizard", "hat_color": Color("e0453a"), "scale": 0.75, "glasses": true}, gp, _talk_granny).important = not Game.flag("if_choir_done")


func song_text() -> String:
	var parts: Array = []
	for k in SONG:
		parts.append(PAD_NAMES[k].to_upper())
	return ", ".join(parts)


func _talk_granny() -> void:
	if Game.flag("if_choir_done"):
		Game.say([["Grandma Chanterelle", ["My toadstools haven't sung like that in years. Spore-tacular.", "Hop on them any time, dear. They like the company."].pick_random()]])
		return
	await Game.say([["Grandma Chanterelle", "Hello, dearie. These are my singing toadstools. Hop on one and it sings!"], ["Grandma Chanterelle", "There's an old song they know. It goes... hmm hmm... %s. Hop it for me? My knees don't hop any more." % song_text()]])


func _choir_tick() -> void:
	var q := _ploc()
	var on := -1
	for k in 4:
		var pp: Vector3 = (bits["pad%d" % k] as Node3D).position
		if Vector2(q.x - pp.x, q.z - pp.z).length() < 1.25 and q.y > pp.y + 0.6 and q.y < pp.y + 1.8:
			on = k
	if on == int(st["on"]):
		return
	st["on"] = on
	if on >= 0:
		step_pad(on)


func step_pad(k: int) -> void:
	_note(k)
	var pad: Node3D = bits["pad%d" % k]
	var tw := create_tween()
	tw.tween_property(pad, "scale", Vector3(1.15, 0.8, 1.15), 0.08)
	tw.tween_property(pad, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	Fx.sparks(isle.to_global(pad.position + Vector3(0, 1.2, 0)), PAD_COLS[k], 4)
	var seq: Array = st["seq"]
	seq.append(k)
	while seq.size() > SONG.size():
		seq.pop_front()
	if seq == SONG and not Game.flag("if_choir_done"):
		seq.clear()
		_choir_win()


func _choir_win() -> void:
	for k in 4:
		var pad: Node3D = bits["pad%d" % k]
		var tw := create_tween()
		tw.tween_interval(k * 0.15)
		tw.tween_property(pad, "position:y", pad.position.y + 0.6, 0.2)
		tw.tween_property(pad, "position:y", pad.position.y, 0.3).set_trans(Tween.TRANS_BOUNCE)
	await get_tree().create_timer(0.8, false).timeout
	await Game.say([["Grandma Chanterelle", "That's it! That's the song! Oh, I haven't heard it since I was a sporeling!"], ["Grandma Chanterelle", "Here, I've been saving these in my hat. Don't ask why my hat."]])
	_pay(35, "if_choir_done")
	if npcs.has("granny"):
		npcs["granny"].important = false


# ====================================================================== Kelpie Cove: Sheila's potion
# Gather a glowing snail, a starfish and some kelp, then add them to the
# cauldron in the order of Sheila's rhyme.

const INGREDIENTS := ["glowing snail", "starfish", "kelp"]


func _potion_build() -> void:
	st["activity"] = "potion"
	st["got"] = [false, false, false]
	st["added"] = []
	_spot("cauldron", Vector3(2.0, g, 0.0), "Peek in the cauldron", _use_cauldron, Callable(), 1.7)
	var a := a0 + PI
	var pos := [_free(a + 0.9, 11.0), _free(a - 1.2, 12.0), _shore(a + 2.4, 1.6)]
	for k in 3:
		var n := Node3D.new()
		n.position = pos[k]
		add_child(n)
		match k:
			0:
				var sh := Toon.ball(n, 0.3, Color("8fe3ef"), Vector3(0, 0.3, 0), Vector3(1, 0.9, 1.2), false)
				sh.material_override = _glow(Color("8fe3ef"), 1.4)
				Toon.ball(n, 0.12, Color("bfe6ff"), Vector3(0, 0.15, 0.35), Vector3(1, 0.7, 1.6))
			1:
				for s in 5:
					Toon.box(n, Vector3(0.14, 0.08, 0.5), Color("ff7a4d"), Vector3(sin(s * TAU / 5) * 0.22, 0.08, cos(s * TAU / 5) * 0.22), Vector3(0, rad_to_deg(s * TAU / 5), 0))
			2:
				for s in 4:
					Toon.box(n, Vector3(0.12, 0.9, 0.05), Color("2f7a3f"), Vector3(-0.2 + s * 0.13, 0.45, 0), Vector3(0, s * 30, 10 - s * 7))
		bits["ing%d" % k] = n
		_spot("ing%d" % k, pos[k], "Pick up the " + INGREDIENTS[k], take_ingredient.bind(k), func() -> bool: return n.visible and Game.flag("sq_potion"), 1.8)


func take_ingredient(k: int) -> void:
	(st["got"] as Array)[k] = true
	(bits["ing%d" % k] as Node3D).visible = false
	Sfx.play("pop")
	var n := 0
	for b in st["got"]:
		if b:
			n += 1
	Game.hud.toast("Got the %s! (%d/3 ingredients)" % [INGREDIENTS[k], n])


func _reset_ingredients() -> void:
	st["got"] = [false, false, false]
	st["added"] = []
	for k in 3:
		(bits["ing%d" % k] as Node3D).visible = true


func _use_cauldron() -> void:
	if Game.flag("sq_potion_done"):
		Game.say([["Sheila", "Brewing soup now. Seaweed soup. It's still technically a potion. Everything is, if you believe."]])
		return
	if not Game.flag("sq_potion"):
		Story.start_quest("potion")
		await Game.say([["Sheila", "Ooh, nosy! I'm brewing a Potion of Mild Fizz. Haven't made one since I retired. I'm out of everything, mind."], ["Sheila", "Fetch me a glowing snail, a starfish and some kelp. They're all on this island somewhere. Then pop 'em in, in the right order:"], ["Sheila", "\"Snail to glow, star to shine, kelp goes last to make it brine!\""]])
		return
	var got: Array = st["got"]
	if not (got[0] and got[1] and got[2]):
		Game.say([["Sheila", "You'll need all three, dearie: snail, star and kelp. \"Snail to glow, star to shine, kelp goes last to make it brine!\""]])
		return
	var added: Array = st["added"]
	while added.size() < 3:
		var opts: Array = []
		var ids: Array = []
		for k in 3:
			if not k in added:
				opts.append("Add the " + INGREDIENTS[k])
				ids.append(k)
		var c: int = await Game.ask("Cauldron", "It bubbles. Which goes in next?", opts)
		var k2: int = ids[clampi(c, 0, ids.size() - 1)]
		if not add_ingredient(k2):
			await Game.say([["★", "FOOMPH! A cloud of purple smoke. Your eyebrows feel... surprised."], ["Sheila", "Hee hee! Wrong order, dearie. \"Snail to glow, star to shine, kelp goes last!\" The bits washed back where you found them. Try again!"]])
			return
	Story.finish_quest("potion")
	Game.heal(40)
	Fx.sparks(isle.to_global(Vector3(2.0, g + 1.2, 0)), Color("6be36b"), 12)
	await Game.say([["★", "The cauldron goes *bloop*... and glows a happy green. A Potion of Mild Fizz! You drink it. You feel fully healed, and also a bit hiccupy."], ["Sheila", "Lovely! Fizz-tastic. Here, a little something from my retirement fund. I'm not using it. I'm retired."]])
	_pay(40, "")


## Adds ingredient k; false (and a reset) if it's out of rhyme order.
func add_ingredient(k: int) -> bool:
	var added: Array = st["added"]
	if k != added.size():
		Sfx.play("explosion", 0.1, -10.0)
		Fx.dust(isle.to_global(Vector3(2.0, g + 1.0, 0)), 8, Color("b48be0"), 0.6)
		_reset_ingredients()
		return false
	added.append(k)
	Sfx.play("splash_small")
	return true


# ====================================================================== Bellbuoy Rock: the seagull fishing derby
# Fish off Captain Gully's jetty: when the float dips, press {interact} fast.
# First to three fish beats Squawkins the seagull, who fishes too.

const GULL_EVERY := 8.0


func _fish_build() -> void:
	st["activity"] = "fish"
	st["phase"] = ""
	var a := 0.92
	var b := _shore(a, 3.0)
	var out := Vector3(cos(a), 0, sin(a))
	var jet := Node3D.new()
	jet.position = b
	jet.rotation.y = atan2(out.x, out.z)
	isle.add_child(jet)
	Toon.solid_box(jet, Vector3(2.2, 0.3, 8.0), Color("a07a4f"), Vector3(0, 0.25, 4.5))
	for k in 4:
		for sx in [-1.0, 1.0]:
			Toon.cyl(jet, 0.14, 0.14, 2.6, Color("6b4423"), Vector3(1.0 * sx, -0.8, 1.2 + k * 2.3))
	var end := b + out * 8.0 + Vector3(0, 0.4, 0)
	st["end"] = end
	st["out"] = out
	_spot("fish", end, "Play: Fishing Derby", _fish_start, Callable(), 1.8)
	_npc("gully", "Captain Gully", {"species": "bird", "fur": Color("f4fbff"), "shirt": Color("2b4a8a"), "pants": Color("2b2f45"), "hat": "souwester", "hat_color": Color("2b4a8a")}, b + out * 2.0 + out.cross(Vector3.UP) * 0.55 + Vector3(0, 0.4, 0), _talk_gully).important = not Game.flag("if_fish_won")
	# Squawkins on a post by the jetty's end
	var post := end + out.cross(Vector3.UP) * 2.2 + out * 0.5
	Toon.cyl(isle, 0.2, 0.2, 2.4, Color("6b4423"), Vector3(post.x, 0.2, post.z))
	var gull := _bird(self, Color("f4fbff"), 1.1)
	gull.position = Vector3(post.x, 1.4, post.z)
	gull.rotation.y = atan2(out.x, out.z)
	bits["gull"] = gull
	bits["gull_home"] = gull.position
	Toon.sign_label(gull, "Squawkins", Vector3(0, 1.3, 0), 34)
	var bob := Node3D.new()
	add_child(bob)
	Toon.ball(bob, 0.18, Color("e0453a"), Vector3(0, 0.12, 0))
	Toon.ball(bob, 0.12, Color("f7f3ea"), Vector3(0, 0.28, 0))
	bob.visible = false
	bits["bob"] = bob
	var lab := Toon.sign_label(self, "", end + Vector3(0, 2.6, 0), 60, Color("fff2a8"))
	lab.visible = false
	bits["score"] = lab


func _talk_gully() -> void:
	if Game.flag("if_fish_won"):
		Game.say([["Captain Gully", ["Squawkins still won't talk to you. He's 'busy'. He's sulking.", "Fish are biting today! So are the gulls. Mostly at me."].pick_random()]])
		return
	await Game.say([["Captain Gully", "Welcome to the Bellbuoy Fishing Derby! Population: me, and HIM."], ["Squawkins", "SKRAAAW."], ["Captain Gully", "Squawkins has won forty years running. Fish off the end of my jetty. When your float dips, pull it in quick! First to three fish wins."]])


func _fish_start() -> void:
	if str(st["phase"]) != "":
		return
	var end: Vector3 = st["end"]
	var out: Vector3 = st["out"]
	Game.player.global_position = isle.to_global(end + Vector3(0, 0.3, 0))
	Game.player.velocity = Vector3.ZERO
	if "model" in Game.player and Game.player.model:
		Game.player.model.rotation.y = atan2(out.x, out.z)
	Game.lock()
	st["phase"] = "wait"
	st["me"] = 0
	st["gull_n"] = 0
	st["gull_t"] = GULL_EVERY
	_fish_new_bite()
	var bob: Node3D = bits["bob"]
	bob.visible = true
	bob.position = end + out * 4.0 - Vector3(0, end.y - 0.05, 0)
	(bits["score"] as Label3D).visible = true
	_fish_score()
	Sfx.play("swish")
	MG.start("Fishing Derby", "Watch the float! When it dips, reel in. Land 3 fish before Squawkins does!", [["interact", "Reel in"], ["cancel", "Stop"]])


func _fish_new_bite() -> void:
	st["bite_t"] = randf_range(1.6, 4.5)


func _fish_score() -> void:
	(bits["score"] as Label3D).text = "YOU %d  -  %d SQUAWKINS" % [int(st["me"]), int(st["gull_n"])]


func _fish_tick(delta: float) -> void:
	var ph := str(st["phase"])
	if ph == "":
		return
	var bob: Node3D = bits["bob"]
	st["gull_t"] = float(st["gull_t"]) - delta
	if float(st["gull_t"]) <= 0.0:
		st["gull_t"] = GULL_EVERY + randf_range(-1.0, 1.5)
		st["gull_n"] = int(st["gull_n"]) + 1
		_gull_dive()
		_fish_score()
		if int(st["gull_n"]) >= 3:
			_fish_end(false)
			return
	if ph == "wait":
		bob.position.y = 0.05 + sin(t * 3.0) * 0.04
		st["bite_t"] = float(st["bite_t"]) - delta
		if float(st["bite_t"]) <= 0.0:
			st["phase"] = "bite"
			st["win_t"] = 0.85
			Sfx.play("splash_small")
			Game.hud.toast("!! BITE !!", 0.8)
		elif Game.pressed("interact") or Game.pressed("attack"):
			Game.hud.toast("Too early! The fish swam off.", 1.2)
			_fish_new_bite()
			st["bite_t"] = float(st["bite_t"]) + 1.0
	elif ph == "bite":
		bob.position.y = -0.25 + sin(t * 40.0) * 0.08
		st["win_t"] = float(st["win_t"]) - delta
		if Game.pressed("interact") or Game.pressed("attack"):
			fish_hook()
			return
		if float(st["win_t"]) <= 0.0:
			Game.hud.toast("Too slow! It got away.", 1.2)
			st["phase"] = "wait"
			_fish_new_bite()
	if Game.pressed("cancel"):
		_fish_end(false, true)


## Reel in a fish (the player pressed during a bite; tests call it too).
func fish_hook() -> void:
	st["me"] = int(st["me"]) + 1
	st["phase"] = "wait"
	_fish_new_bite()
	_fish_score()
	Sfx.play("splash")
	var fish := Toon.ball(self, 0.3, Color("4f9bff"), (bits["bob"] as Node3D).position, Vector3(0.6, 0.8, 1.4))
	var tw := create_tween()
	tw.tween_property(fish, "position", (st["end"] as Vector3) + Vector3(0, 2.0, 0), 0.4)
	tw.tween_callback(fish.queue_free)
	Game.hud.toast(["A sardine!", "A mackerel!", "A very surprised cod!", "A fish wearing a tiny hat! (It falls off.)"].pick_random(), 1.4)
	if int(st["me"]) >= 3:
		_fish_end(true)


func _gull_dive() -> void:
	var gull: Node3D = bits["gull"]
	var home: Vector3 = bits["gull_home"]
	var dive: Vector3 = (st["end"] as Vector3) + (st["out"] as Vector3) * 6.0 + (st["out"] as Vector3).cross(Vector3.UP) * 3.0
	dive.y = 0.1
	Sfx.play("gull_screech", 0.1, -4.0)
	var tw := create_tween()
	tw.tween_property(gull, "position", dive, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(gull, "position", home, 0.7).set_trans(Tween.TRANS_QUAD)


func _fish_end(won: bool, quit: bool = false) -> void:
	st["phase"] = ""
	(bits["bob"] as Node3D).visible = false
	(bits["score"] as Label3D).visible = false
	Game.unlock()
	if quit:
		return
	var score := "You %d  -  %d Squawkins" % [int(st["me"]), int(st["gull_n"])]
	var first := won and not Game.flag("if_fish_won")
	if won:
		if not Game.flag("if_fish_won"):
			await Game.say([["Captain Gully", "THREE FISH! You beat Squawkins! Forty years! FORTY!"], ["Squawkins", "...skraw."], ["Captain Gully", "Here's the derby purse. Squawkins usually spends it on chips."]])
			_pay(40, "if_fish_won")
			if npcs.has("gully"):
				npcs["gully"].important = false
		else:
			await Game.say([["Captain Gully", "Another win! Here, a little something for the bucket."]])
			_pay(5, "")
	else:
		await Game.say([["Squawkins", "SKRAAAAW! SKRAW SKRAW!"], ["Captain Gully", "He says 'better luck next time'. He doesn't. He's laughing. Try again!"]])
	if await MG.results("Fishing Derby", {"score": score, "reward": ("+" + Game.cur(40 if first else 5)) if won else "", "won": won}):
		_fish_start()


# ====================================================================== Lantern Rock: the lantern relay
# Four old stone lanterns. Each burns for 30 seconds once lit: get all four
# burning at once and the lantern wisp comes out to say thank you.

func _lantern_build() -> void:
	st["activity"] = "lanterns"
	st["lit"] = [0.0, 0.0, 0.0, 0.0]
	var done := Game.flag("if_lantern_done")
	for k in 4:
		var lp := _free(a0 + PI * 0.25 + k * TAU / 4.0, r - 8.0, 2.0)
		var n := Node3D.new()
		n.position = lp
		add_child(n)
		Toon.solid_box(n, Vector3(0.7, 1.4, 0.7), Color("a59ea8"), Vector3(0, 0.7, 0))
		Toon.box(n, Vector3(1.1, 0.2, 1.1), Color("8d8a99"), Vector3(0, 1.5, 0))
		Toon.cyl(n, 0.0, 0.7, 0.5, Color("8d8a99"), Vector3(0, 2.2, 0))
		for s in 4:
			Toon.box(n, Vector3(0.12, 0.5, 0.12), Color("8d8a99"), Vector3(0.38 * (1 if s < 2 else -1), 1.8, 0.38 * (1 if s % 2 == 0 else -1)))
		var fl := Toon.ball(n, 0.2, Color("ffb347"), Vector3(0, 1.8, 0), Vector3(1, 1.4, 1), false)
		fl.material_override = _glow(Color("ffb347"), 2.2)
		var li := OmniLight3D.new()
		li.light_color = Color("ffb347")
		li.omni_range = 7.0
		li.light_energy = 1.4
		li.position.y = 1.8
		n.add_child(li)
		fl.visible = done
		li.visible = done
		bits["flame%d" % k] = fl
		bits["light%d" % k] = li
		_spot("lantern%d" % k, lp + Vector3(0, 0, 0), "Light the lantern", light_lantern.bind(k), func() -> bool: return not Game.flag("if_lantern_done") and float(st["lit"][k]) <= 0.0, 2.0)
	var sp := _free(a0 + PI, 9.0)
	_sign(sp, "Weathered plaque", ["\"Four lights to wake the lantern wisp,\nall burning bright together.\"", "(Each lantern only burns for %d seconds. Better hurry!)" % int(LANTERN_TIME)], _face(sp, Vector3.ZERO))


func light_lantern(k: int) -> void:
	(st["lit"] as Array)[k] = LANTERN_TIME
	(bits["flame%d" % k] as Node3D).visible = true
	(bits["light%d" % k] as OmniLight3D).visible = true
	Sfx.play("pop")
	var n := 0
	for v in st["lit"]:
		if float(v) > 0.0:
			n += 1
	Game.hud.toast("Lantern lit! (%d/4 burning)" % n, 1.5)
	if n == 4:
		_lantern_win()


func _lantern_tick(delta: float) -> void:
	if Game.flag("if_lantern_done"):
		for k in 4:
			(bits["flame%d" % k] as Node3D).scale = Vector3.ONE * (1.0 + sin(t * 9.0 + k) * 0.08)
		return
	var lit: Array = st["lit"]
	for k in 4:
		if float(lit[k]) <= 0.0:
			continue
		lit[k] = float(lit[k]) - delta
		var fl: Node3D = bits["flame%d" % k]
		fl.scale = Vector3.ONE * (1.0 + sin(t * 12.0 + k) * 0.1) * (1.0 if float(lit[k]) > 6.0 else (0.5 + 0.5 * absf(sin(t * 10.0))))
		if float(lit[k]) <= 0.0:
			fl.visible = false
			(bits["light%d" % k] as OmniLight3D).visible = false
			Sfx.play("swish", 0.1, -6.0)


func _lantern_win() -> void:
	Game.set_flag("if_lantern_done")
	var wisp := Node3D.new()
	add_child(wisp)
	var b := Toon.ball(wisp, 0.5, Color("fff2a8"), Vector3.ZERO, Vector3.ONE, false)
	b.material_override = _glow(Color("fff2a8"), 3.0)
	wisp.position = Vector3(0, g + 1.0, 0) + Vector3(cos(a0 + PI), 0, sin(a0 + PI)) * 8.0
	var tw := create_tween()
	tw.tween_property(wisp, "position:y", g + 4.0, 1.5)
	await tw.finished
	await Game.say([["Lantern Wisp", "Oooh... warm... All four at once! Nobody's done that since the old keeper."], ["Lantern Wisp", "Take these, they were rattling around in my lantern. I'll keep the lights burning now. Every night. Forever. No pressure."]])
	_pay(35, "")
	var tw2 := create_tween()
	tw2.tween_property(wisp, "scale", Vector3.ONE * 0.01, 1.0)
	tw2.tween_callback(wisp.queue_free)


# ====================================================================== Old Watchtower: signal flags
# A ship sails round the island flying three flags (short, middle, tall mast).
# Set the tower's three signal poles to the same colours and Lookout Lenny can
# finally say hello. (The telescope makes it easier; you can also just squint.)

func _signal_build() -> void:
	st["activity"] = "signal"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(nm + "flags")
	var want: Array = [rng.randi() % 4, rng.randi() % 4, rng.randi() % 4]
	if want == [0, 0, 0]:
		want[1] = 2
	st["want"] = want
	st["have"] = [int(Game.flags.get("if_sig_0", 3)), int(Game.flags.get("if_sig_1", 3)), int(Game.flags.get("if_sig_2", 3))]
	var a := a0 + PI
	var base := _free(a, 10.0, 4.0)
	var side := Vector3(base.x, 0, base.z).normalized().cross(Vector3.UP)
	for k in 3:
		var pp: Vector3 = base + side * (k - 1) * 2.4
		var h := 2.5 + k * 1.2
		Toon.cyl(self, 0.08, 0.1, h, Color("6b4423"), pp + Vector3(0, h * 0.5, 0))
		var fl := Toon.box(self, Vector3(0.05, 0.6, 0.9), FLAG_COLS[st["have"][k]], pp + Vector3(0, h - 0.4, 0.5))
		bits["pole%d" % k] = fl
		_spot("pole%d" % k, pp, "Change the %s flag" % ["short", "middle", "tall"][k], cycle_flag.bind(k), Callable(), 1.2)
	_npc("lenny", "Lookout Lenny", {"skin": Color("c98b5e"), "shirt": Color("4fb848"), "pants": Color("6b4423"), "hair": Color("161018"), "hat": "beanie", "hat_color": Color("e0453a")}, base - Vector3(base.x, 0, base.z).normalized() * 2.5 + side * 4.0, _talk_lenny).important = not Game.flag("if_signal_done")
	# the ship
	var ship := Node3D.new()
	add_child(ship)
	Toon.box(ship, Vector3(2.4, 1.2, 7.0), Color("8a5a2b"), Vector3(0, 0.3, 0))
	Toon.box(ship, Vector3(2.6, 0.3, 7.2), Color("f4efe2"), Vector3(0, 0.95, 0), Vector3.ZERO, false)
	for k in 3:
		var mh := 3.5 + k * 1.5
		var z := 2.4 - k * 2.4
		Toon.cyl(ship, 0.1, 0.12, mh, Color("6b4423"), Vector3(0, 0.9 + mh * 0.5, z))
		var sf := Toon.box(ship, Vector3(0.05, 1.0, 1.4), FLAG_COLS[want[k]], Vector3(0, 0.9 + mh - 0.6, z - 0.7), Vector3.ZERO, false)
		sf.material_override = _glow(FLAG_COLS[want[k]], 0.4)
	bits["ship"] = ship
	Toon.sign_label(ship, "The S.S. Pudding", Vector3(0, 8.5, 0), 48)


func cycle_flag(k: int) -> void:
	var have: Array = st["have"]
	have[k] = (int(have[k]) + 1) % 4
	Game.flags["if_sig_%d" % k] = have[k]
	var fl: MeshInstance3D = bits["pole%d" % k]
	fl.material_override = Toon.mat(FLAG_COLS[have[k]])
	Sfx.play("sail_snap", 0.1, -4.0)
	Game.hud.toast("The %s pole now flies a %s flag." % [["short", "middle", "tall"][k], FLAG_NAMES[have[k]]], 1.5)


func flags_match() -> bool:
	return st["have"] == st["want"]


func _signal_tick(_delta: float) -> void:
	var ship: Node3D = bits["ship"]
	var aa := t * 0.035 + 1.0
	var rr := r + 38.0
	ship.position = Vector3(cos(aa) * rr, 0.0, sin(aa) * rr)
	ship.rotation.y = -aa   # sails along the circle, short mast forward


func _talk_lenny() -> void:
	if Game.flag("if_signal_done"):
		Game.say([["Lookout Lenny", ["The S.S. Pudding waves every time it passes now. Best day of my life. Every day.", "Lookout's log: saw a cloud. It looked like a cloud."].pick_random()]])
		return
	if flags_match():
		await Game.say([["Lookout Lenny", "Our flags match theirs! In flag-talk that means 'HELLO, FRIEND'... Look! They're signalling back!"], ["Lookout Lenny", "They say... 'HELLO... WE HAVE... PUDDING.' They're throwing something over!"], ["★", "A pudding tin lands at your feet with a CLONK. It's full of {cur}!"]])
		_pay(35, "if_signal_done")
		npcs["lenny"].important = false
		return
	var want: Array = st["want"]
	await Game.say([["Lookout Lenny", "Twenty years in this tower and that ship has NEVER said hello. Because nobody knows the flag-talk!"], ["Lookout Lenny", "Look at its flags: short mast, middle mast, tall mast. Set our three poles to the same colours, short to tall. Then I'll talk to it!"]] + ([["Lookout Lenny", "Psst. From the top of the tower you can see it better. Or use a telescope. Or squint. I squint."]] if not Game.has("telescope") else []))


# ====================================================================== Whale Bones: the ghost's riddles
# Captain Marrow haunts the whale's ribs. Answer all three riddles and she
# shows you where she buried her treasure.

const RIDDLES := [
	["What has a bed but never sleeps, and a mouth but never eats?", ["A river", "A pirate", "A pillow"], 0],
	["The more ye take, the more ye leave behind. What are they?", ["Doubloons", "Footsteps", "Biscuits"], 1],
	["What be a pirate's favourite letter?", ["R, obviously", "X, it marks the spot", "C! Me first love be the C!"], 2],
]


func _ghost_build() -> void:
	st["activity"] = "ghost"
	var gp := _free(a0 + PI, 11.0, 2.5)
	var gh = _npc("marrow", "Captain Marrow", {"skin": Color("cdeeff"), "shirt": Color("9fd8ef"), "pants": Color("7fb8d0"), "hair": Color("e8f6ff"), "hair_style": "long", "hat": "bandana", "hat_color": Color("bfe6ff"), "mood": "grin"}, gp, _talk_marrow)
	gh.important = not Game.flag("if_marrow_solved")
	var li := OmniLight3D.new()
	li.light_color = Color("9fe8ff")
	li.omni_range = 5.0
	li.light_energy = 1.2
	li.position.y = 1.4
	gh.add_child(li)
	bits["ghost_y"] = gp.y
	var xp := _free(a0 + PI + 1.6, 13.0, 2.0)
	var x := Node3D.new()
	x.position = xp + Vector3(0, 0.05, 0)
	add_child(x)
	for s in [-1.0, 1.0]:
		Toon.box(x, Vector3(0.3, 0.06, 1.8), Color("6b4423"), Vector3.ZERO, Vector3(0, 45 * s, 0), false)
	x.visible = Game.flag("if_marrow_solved") and not Game.flag("if_marrow_dug")
	bits["x"] = x
	_spot("dig", xp, "Dig at the X", dig_marrow, func() -> bool: return Game.flag("if_marrow_solved") and not Game.flag("if_marrow_dug"), 2.0)
	if Game.flag("if_marrow_dug"):
		PropsScript.chest(self, xp, "if_marrow_chest", {"glass": 60})


func _ghost_tick() -> void:
	if npcs.has("marrow"):
		var gh = npcs["marrow"]
		if gh.model:
			gh.model.position.y = 0.35 + sin(t * 1.6) * 0.25   # the ghost floats; its feet marker stays put


func _talk_marrow() -> void:
	if Game.flag("if_marrow_solved"):
		Game.say([["Captain Marrow", "Dig at the X, matey! " if not Game.flag("if_marrow_dug") else ["Being a ghost is mostly floating. And sighing. I'm very good at sighing. Wooo.", "This old whale and I have been friends for a hundred years. He doesn't say much."].pick_random()]])
		return
	await Game.say([["Captain Marrow", "Wooooo! Fear me! I be the ghost of Captain Marrow, scourge of the... oh, ye're not scared. Nobody's scared any more."], ["Captain Marrow", "Fine. Answer me three riddles, and I'll tell ye where me treasure be buried. Get one wrong and it's back to the start!"]])
	for q in RIDDLES:
		var c: int = await Game.ask("Captain Marrow", q[0], q[1])
		if not answer_riddle(RIDDLES.find(q), c):
			Game.say([["Captain Marrow", "HAR! Wrong! Back to the start with ye. I've got all the time in the world. I'm dead."]])
			return
	Sfx.play("chest")
	await Game.say([["Captain Marrow", "Three for three! Shiver me... well, I'm always shivering. I'm a ghost."], ["Captain Marrow", "Me treasure be buried under the X, past the old whale's ribs. Dig it up! Spend it on something I'd like. Rum. Or a nice hat."]])


func answer_riddle(k: int, c: int) -> bool:
	if c != int(RIDDLES[k][2]):
		return false
	if k == RIDDLES.size() - 1:
		Game.set_flag("if_marrow_solved")
		(bits["x"] as Node3D).visible = true
		if npcs.has("marrow"):
			npcs["marrow"].important = false
	return true


func dig_marrow() -> void:
	if Game.flag("if_marrow_dug"):
		return
	Game.set_flag("if_marrow_dug")
	var x: Node3D = bits["x"]
	x.visible = false
	Fx.dust(isle.to_global(x.position), 8)
	Sfx.play("break")
	var c := PropsScript.chest(self, x.position + Vector3(0, -1.0, 0), "if_marrow_chest", {"glass": 60})
	create_tween().tween_property(c, "position:y", x.position.y - 0.05, 0.8)
	Game.hud.toast("Captain Marrow's treasure chest!")


# ====================================================================== Cactus Key: the sandcastle contest
# Build a sandcastle from five parts; three crab judges each score it out of
# ten by their own taste (tall / pretty / sturdy). Beat Sandy's 24.

func _castle_build() -> void:
	st["activity"] = "castle"
	var a := a0 + PI
	var plot := _free(a, 11.0, 3.0)
	bits["plot"] = plot
	var inward := -Vector3(plot.x, 0, plot.z).normalized()
	var side := inward.cross(Vector3.UP)
	# sandy plot + a bucket and spade
	Toon.cyl(isle, 2.2, 2.4, 0.1, Color("f2dc9b"), plot + Vector3(0, 0.02, 0), Vector3.ZERO, false)
	Toon.cyl(isle, 0.3, 0.22, 0.4, Color("e0453a"), plot + side * 2.6 + Vector3(0, 0.2, 0))
	Toon.box(isle, Vector3(0.12, 0.9, 0.04), Color("3f6fd9"), plot + side * 2.9 + Vector3(0.2, 0.45, 0), Vector3(0, 0, 20))
	var holder := Node3D.new()
	holder.position = plot
	add_child(holder)
	bits["castle"] = holder
	# the judges' table, facing the plot
	var tp := plot + inward * 5.0
	var tab := Node3D.new()
	tab.position = tp
	tab.rotation.y = atan2(-inward.x, -inward.z)
	isle.add_child(tab)
	Toon.box(tab, Vector3(4.6, 0.12, 1.0), Color("8a5a2b"), Vector3(0, 0.75, 0))
	Toon.box(tab, Vector3(4.6, 0.6, 0.06), Color("e0453a"), Vector3(0, 0.45, 0.48))
	for sx in [-1.0, 1.0]:
		Toon.box(tab, Vector3(0.12, 0.75, 0.12), Color("5a3a1f"), Vector3(2.1 * sx, 0.37, 0))
	for k in 3:
		var jn := Node3D.new()
		jn.position = tp + side * (k - 1) * 1.5 - inward * 0.9
		jn.rotation.y = atan2(-inward.x, -inward.z)
		add_child(jn)
		var crab := CM.animal("crab", JUDGES[k][2], 0.42, Color(0, 0, 0, 0), {})
		crab.position.y = 0.55
		jn.add_child(crab)
		# judge's wig / bow tie
		Toon.ball(jn, 0.25, Color("f4efe2"), Vector3(0, 1.45, 0), Vector3(1.3, 0.7, 1.0))
		var card := Toon.sign_label(jn, "", Vector3(0, 2.3, 0), 90, Color("ffd23f"))
		bits["card%d" % k] = card
		bits["judge%d" % k] = jn
		Toon.sign_label(jn, JUDGES[k][0], Vector3(0, 1.95, 0), 30)
		_spot("judge%d" % k, jn.position + inward * 0.0, "Talk: " + str(JUDGES[k][0]), _talk_judge.bind(k), Callable(), 2.2)
	_spot("build", plot, "Build a sandcastle", _build_castle, Callable(), 2.6)
	_sign(plot - side * 3.2, "Cactus Key Sandcastle Contest", ["CACTUS KEY SANDCASTLE CONTEST\nJudged by our three finest crabs.", "TODAY'S BEST: %d points, by Sandy.\n(Sandy says: 'Ask the judges what they like. Don't tell them I said that.')" % RIVAL_CASTLE], _face(plot - side * 3.2, plot))
	if Game.flags.has("if_castle_parts"):
		_castle_model(Game.flags["if_castle_parts"])


func _talk_judge(k: int) -> void:
	var lines := [
		["Judge Pinchley", "I like 'em TALL. Towers! Spires! Flags flapping in the wind! If I can't see it from the sea, what's the point?"],
		["Judge Snippa", "I'm all about BEAUTY, darling. Seashells. Gardens. And frankly anything that looks like a crab. We're very handsome."],
		["Judge Clawdette", "Sturdy. Square. Defended. Moats, spikes, proper walls. A castle is for KEEPING THINGS OUT. Like seagulls."],
	]
	Game.say([lines[k]])


## Score one judge (0..10) for parts (indices into CASTLE).
static func judge_score(k: int, parts: Array) -> int:
	var key: String = JUDGES[k][1]
	var s := 3
	for c in CASTLE.size():
		var opt: Array = CASTLE[c][2][clampi(int(parts[c]), 0, CASTLE[c][2].size() - 1)]
		s += int((opt[1] as Dictionary).get(key, 0))
	return clampi(s, 1, 10)


static func castle_total(parts: Array) -> int:
	var n := 0
	for k in 3:
		n += judge_score(k, parts)
	return n


func _build_castle() -> void:
	if Game.flags.has("if_castle_parts"):
		var r0: int = await Game.ask("Sandcastle", "Knock your sandcastle down and build a new one?", ["Build a new one", "Leave it"])
		if r0 != 0:
			return
	var parts: Array = []
	for c in CASTLE:
		var opts: Array = []
		for o in c[2]:
			opts.append(o[0])
		var pick: int = await Game.ask("Sandcastle", c[1], opts)
		parts.append(clampi(pick, 0, opts.size() - 1))
		_castle_model(parts)
		Sfx.play("land", 0.1, -6.0)
		Fx.dust(isle.to_global((bits["plot"] as Vector3) + Vector3(0, 0.5, 0)), 4, Color("f2dc9b"))
	await judge_castle(parts)


func judge_castle(parts: Array) -> void:
	Game.flags["if_castle_parts"] = parts.duplicate()
	_castle_model(parts)
	var comments := [
		[["Too short. I've seen taller pebbles.", "Hmm. It's... fine. It's a fine height.", "TALL! Majestic! I can see it from my house!"], 0],
		[["Ugh. Where are the SHELLS?", "Pretty-ish. Like a sunset on a Tuesday.", "Gorgeous! It looks like it has crab energy!"], 1],
		[["A gull would knock this over with a sneeze.", "Solid. Not SOLID solid. Solid.", "Impenetrable! Not even the tide would dare!"], 2],
	]
	var total := 0
	var lines: Array = [["★", "The crab judges scuttle over and inspect your sandcastle very, very closely..."]]
	for k in 3:
		var s := judge_score(k, parts)
		total += s
		(bits["card%d" % k] as Label3D).text = str(s)
		var jn: Node3D = bits["judge%d" % k]
		var jt := create_tween()
		jt.tween_interval(0.25 * k)
		if s >= 8:   # a happy hop
			jt.tween_property(jn, "position:y", jn.position.y + 0.6, 0.15)
			jt.tween_property(jn, "position:y", jn.position.y, 0.25).set_trans(Tween.TRANS_BOUNCE)
		else:   # a disappointed little wobble
			jt.tween_property(jn, "rotation:z", 0.2, 0.12)
			jt.tween_property(jn, "rotation:z", -0.2, 0.12)
			jt.tween_property(jn, "rotation:z", 0.0, 0.12)
		var cm: Array = comments[k][0]
		lines.append([JUDGES[k][0], "%s  ...%d out of 10!" % [cm[0 if s <= 4 else (1 if s <= 7 else 2)], s]])
	Sfx.play("score_ding")
	lines.append(["★", "TOTAL: %d points! (Sandy's best: %d)" % [total, RIVAL_CASTLE]])
	await Game.say(lines)
	Game.flags["if_castle_best"] = maxi(int(Game.flags.get("if_castle_best", 0)), total)
	if total > RIVAL_CASTLE:
		if not Game.flag("if_castle_won"):
			Sfx.applause(isle.to_global(bits["plot"] as Vector3))
			await Game.say([["Judge Pinchley", "A new champion! Snip snip hooray!"], ["Judge Snippa", "Your prize: the contest purse, and the champion's bucket. Wear it with pride. It's a bucket."]])
			_pay(35, "if_castle_won")
			await Story.give_cosmetic("bucket_hat")
		else:
			Game.say([["Judge Clawdette", "Champion again. We'll have to build a bigger trophy. Out of sand. It won't last."]])
	else:
		Game.say([["Judge Snippa", "Not quite enough to beat Sandy, darling. Ask each of us what we like, and build again!"]])


func _castle_model(parts: Array) -> void:
	var h: Node3D = bits["castle"]
	for c in h.get_children():
		h.remove_child(c)
		c.queue_free()
	var sand := Color("e8cf8a")
	var n := parts.size()
	var top := 1.4
	if n > 0:
		match int(parts[0]):
			0:
				Toon.box(h, Vector3(2.0, 1.4, 2.0), sand, Vector3(0, 0.7, 0))
			1:
				Toon.cyl(h, 0.9, 1.1, 1.8, sand, Vector3(0, 0.9, 0))
				top = 1.8
			2:
				Toon.cyl(h, 0.2, 1.5, 1.8, sand, Vector3(0, 0.9, 0), Vector3.ZERO, true, 4)
				top = 1.8
			_:
				Toon.ball(h, 1.1, sand, Vector3(0, 0.5, 0), Vector3(1.2, 0.7, 1.0))
				Toon.ball(h, 0.6, sand, Vector3(0.3, 1.1, 0.2))
				top = 1.5
	if n > 1:
		match int(parts[1]):
			0:
				Toon.cyl(h, 0.0, 0.5, 2.0, sand.darkened(0.05), Vector3(0, top + 1.0, 0))
				top += 2.0
			1:
				for k in 4:
					var aa := k * TAU / 4.0 + PI / 4.0
					Toon.cyl(h, 0.28, 0.32, 1.0, sand.darkened(0.05), Vector3(cos(aa) * 1.0, top * 0.6 + 0.5, sin(aa) * 1.0))
	if n > 2:
		match int(parts[2]):
			0:
				for k in 8:
					var aa := k * TAU / 8.0
					Toon.ball(h, 0.13, [Color("ff9ec4"), Color("f4efe2"), Color("ffd23f")][k % 3], Vector3(cos(aa) * 1.12, 0.6 + (k % 2) * 0.3, sin(aa) * 1.12), Vector3(1, 0.8, 0.5))
			1:
				for k in 8:
					var aa := k * TAU / 8.0
					Toon.cyl(h, 0.0, 0.08, 0.4, Color("4fa83d"), Vector3(cos(aa) * 1.15, 0.8, sin(aa) * 1.15), Vector3(0, 0, 90))
	if n > 3:
		match int(parts[3]):
			0:
				var moat := Toon.add_mesh(h, Toon.torus_mesh(1.6, 2.1), Color("5fd0d8"), Vector3(0, 0.05, 0), Vector3.ZERO, false)
				moat.scale.y = 0.15
			1:
				for k in 6:
					var aa := k * TAU / 6.0 + 0.3
					Toon.box(h, Vector3(0.1, 0.7, 0.05), Color("2f7a3f"), Vector3(cos(aa) * 1.9, 0.35, sin(aa) * 1.9), Vector3(0, k * 40, 12))
	if n > 4:
		match int(parts[4]):
			0:
				Toon.cyl(h, 0.03, 0.03, 0.9, Color("6b4423"), Vector3(0, top + 0.45, 0))
				Toon.box(h, Vector3(0.04, 0.35, 0.55), Color("e0453a"), Vector3(0, top + 0.7, 0.28))
			1:
				Toon.ball(h, 0.2, Color("e8cf8a").darkened(0.1), Vector3(0, top + 0.15, 0), Vector3(1.3, 0.7, 1))
				for sx in [-1.0, 1.0]:
					Toon.ball(h, 0.08, Color("e8cf8a").darkened(0.1), Vector3(0.28 * sx, top + 0.3, 0.05))
			2:
				Toon.ball(h, 0.3, Color("8a5a2b"), Vector3(0, top + 0.25, 0))


# ====================================================================== Painter's Perch: a proper portrait
# Ines wants to paint you properly this time: stand on the posing stone and
# hold perfectly still for eight seconds. A gull will try to ruin it.

const POSE_TIME := 8.0


func _pose_build() -> void:
	st["activity"] = "pose"
	st["phase"] = ""
	var sp := _free(a0 + PI + 0.6, 8.5, 2.0)
	Toon.solid(self, Toon.cyl_mesh(0.9, 1.0, 0.5, 12), Color("a59ea8"), sp + Vector3(0, 0.25, 0))
	bits["stone"] = sp
	_spot("pose", sp, "Pose for a portrait", _pose_start, func() -> bool: return str(st["phase"]) == "", 2.0)
	var lab := Toon.sign_label(self, "", sp + Vector3(0, 3.0, 0), 80, Color("fff2a8"))
	lab.visible = false
	bits["count"] = lab
	var gull := _bird(self, Color("f4fbff"), 0.9)
	gull.visible = false
	bits["gull"] = gull


func _pose_start() -> void:
	var sp: Vector3 = bits["stone"]
	if not Game.flag("if_pose_done"):
		await Game.say([["Ines", "Oh, you want a PROPER portrait? Not my eleven-second special? Ooh. Ooh! Yes!"], ["Ines", "Stand on the stone. Don't move. Not a twitch. Not a blink. Okay, you can blink. Eight seconds!"]])
	Game.player.global_position = isle.to_global(sp + Vector3(0, 0.7, 0))
	Game.player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	st["phase"] = "pose"
	st["pt"] = 0.0
	st["from"] = _ploc()
	st["gulled"] = false
	(bits["count"] as Label3D).visible = true


func _pose_tick(delta: float) -> void:
	if str(st["phase"]) != "pose":
		return
	st["pt"] = float(st["pt"]) + delta
	var pt: float = st["pt"]
	var lab: Label3D = bits["count"]
	lab.text = "Hold still... %d" % ceili(POSE_TIME - pt)
	var q := _ploc()
	var from: Vector3 = st["from"]
	if Vector2(q.x - from.x, q.z - from.z).length() > 0.45 or q.y - from.y > 0.4:
		_pose_end(false)
		return
	if pt > 3.5 and not bool(st["gulled"]):
		st["gulled"] = true
		var gull: Node3D = bits["gull"]
		gull.visible = true
		gull.position = from + Vector3(6, 6, 0)
		create_tween().tween_property(gull, "position", from + Vector3(1.0, -0.4, 0.4), 0.8)
		Sfx.play("gull_screech", 0.1, -6.0)
		Game.hud.toast("A seagull lands next to you and stares. Don't move!", 2.5)
	if pt >= POSE_TIME:
		_pose_end(true)


func _pose_end(ok: bool) -> void:
	st["phase"] = ""
	(bits["count"] as Label3D).visible = false
	var gull: Node3D = bits["gull"]
	if gull.visible:
		var tw := create_tween()
		tw.tween_property(gull, "position", gull.position + Vector3(-8, 10, 3), 1.0)
		tw.tween_callback(func() -> void: gull.visible = false)
	if not ok:
		Game.say([["Ines", ["You MOVED! Now you've got three arms. Again!", "Aaand you're a blur. A very nice blur. Again!"].pick_random()]])
		return
	if Game.flag("if_pose_done"):
		Game.say([["Ines", "Another one! I'll call it 'Wren, Still, Number Two'. Very avant-garde."]])
		_pay(5, "")
		return
	await Game.say([["Ines", "...DONE! Oh, it's wonderful. You, the sea, and a seagull who clearly thinks he's the star."], ["Ines", "Take this, artist to artist. A painter's beret. It makes everything you look at seem more meaningful."]])
	Game.set_flag("if_pose_done")
	_pay(20, "")
	await Story.give_cosmetic("beret")


# ====================================================================== Giant's Bathtub: the lost ducklings
# The Duck has lost four ducklings around the island (one is out at sea).
# Walk up to each to collect it; they follow you home in a little line.

func _duck_build() -> void:
	st["activity"] = "ducklings"
	st["follow"] = []
	var a := a0 + PI
	var pos := [_free(a + 1.0, 13.0, 1.5), _shore(a - 1.0, 1.5), _free(a + 2.6, r - 7.5, 1.5), Vector3(cos(a + 0.3) * (r + 9.0), 0.15, sin(a + 0.3) * (r + 9.0))]
	for k in 4:
		var dn := Node3D.new()
		add_child(dn)
		Toon.ball(dn, 0.26, Color("ffe14d"), Vector3(0, 0.26, 0), Vector3(1, 0.9, 1.2))
		Toon.ball(dn, 0.17, Color("ffe14d"), Vector3(0, 0.55, 0.15))
		Toon.ball(dn, 0.08, Color("f28a1e"), Vector3(0, 0.52, 0.32), Vector3(1.2, 0.5, 1.2))
		for sx in [-1.0, 1.0]:
			Toon.ball(dn, 0.03, Color("161018"), Vector3(0.07 * sx, 0.6, 0.27), Vector3.ONE, false)
		if k == 3:
			Toon.cyl(self, 0.8, 0.8, 0.15, Color("4fb848"), pos[k] - Vector3(0, 0.1, 0))   # a lily pad
		bits["duckling%d" % k] = dn
		if Game.flag("if_duckling_%d" % k):
			dn.position = _duck_home(k)
		else:
			dn.position = pos[k]
		_spot("duckling%d" % k, pos[k], "Pick up the duckling", take_duckling.bind(k), func() -> bool: return not Game.flag("if_duckling_%d" % k) and not (st["follow"] as Array).has(k) and _duckling_free(k), 2.0)
	var sp := _free(a, 9.0)
	_sign(sp, "MISSING!", ["MISSING: FOUR DUCKLINGS.\nAnswer to \"peep\". Very small. Very yellow.", "REWARD: QUACK.\n(One was last seen paddling out to sea on a lily pad.)"], _face(sp, Vector3.ZERO))


func _duckling_free(k: int) -> bool:
	return (bits["duckling%d" % k] as Node3D).visible


func _duck_home(k: int) -> Vector3:
	var aa := k * 0.5 - 0.75
	return Vector3(sin(aa) * 4.8, g, 4.8 + cos(aa) * 0.8)


func ducklings_home() -> int:
	var n := 0
	for k in 4:
		if Game.flag("if_duckling_%d" % k):
			n += 1
	return n


func take_duckling(k: int) -> void:
	var f: Array = st["follow"]
	if f.has(k) or Game.flag("if_duckling_%d" % k):
		return
	f.append(k)
	Story.start_quest("ducklings")
	Sfx.play("chirp")
	Game.hud.toast("Peep! The duckling follows you. Take it home to The Duck. (%d following)" % f.size())


func _duck_tick(delta: float) -> void:
	var f: Array = st["follow"]
	if f.is_empty():
		return
	var lead := _ploc()
	for k in f:
		var dn: Node3D = bits["duckling%d" % k]
		var to := lead - dn.position
		to.y = 0.0
		if to.length() > 1.1:
			dn.position += to.normalized() * minf(to.length() - 1.1, delta * 9.0)
		dn.position.y = lerpf(dn.position.y, lead.y - (0.9 if not Game.player.swimming else 0.3), 1.0 - exp(-delta * 8.0))
		if to.length() > 0.05:
			dn.rotation.y = atan2(to.x, to.z)
		dn.position.y += absf(sin(t * 10.0 + k)) * 0.03
		lead = dn.position
	if _near(Vector3(0, g, 0), 8.0):
		deliver_ducklings()


func deliver_ducklings() -> void:
	var f: Array = st["follow"]
	if f.is_empty():
		return
	for k in f:
		Game.set_flag("if_duckling_%d" % k)
		var dn: Node3D = bits["duckling%d" % k]
		create_tween().tween_property(dn, "position", _duck_home(k), 0.8)
	f.clear()
	Sfx.play("chirp")
	var n := ducklings_home()
	if n < 4:
		Game.hud.toast("QUACK! (%d/4 ducklings home)" % n)
		return
	Story.finish_quest("ducklings")
	await Game.say([["The Duck", "QUACK."], ["The Duck", "...QUACK QUACK."], ["★", "The Duck bows its enormous head and gently places something on yours."]])
	await Story.give_cosmetic("duck_hat")


# ====================================================================== Scarecrow Isle: real crows!
# Ring Crowley's crow bell: crows flap down all over the field. Run at them to
# scare them off. Eight in forty seconds.

func _crow_build() -> void:
	st["activity"] = "crows"
	st["phase"] = ""
	st["crows"] = []
	var bp := _free(a0 + PI, 8.0)
	Toon.cyl(isle, 0.08, 0.08, 2.6, Color("6b4423"), bp + Vector3(0, 1.3, 0))
	Toon.box(isle, Vector3(1.2, 0.1, 0.1), Color("6b4423"), bp + Vector3(0.3, 2.5, 0))
	var bell := Toon.cyl(self, 0.15, 0.32, 0.45, Color("ffd23f"), bp + Vector3(0.8, 2.15, 0))
	bits["bell"] = bell
	_spot("bell", bp, "Ring the crow bell", _crow_start, func() -> bool: return str(st["phase"]) == "", 2.0)
	var lab := Toon.sign_label(self, "", bp + Vector3(0, 3.6, 0), 60, Color("fff2a8"))
	lab.visible = false
	bits["count"] = lab


func _crow_start() -> void:
	if not Game.flag("if_crow_heard"):
		Game.set_flag("if_crow_heard")
		await Game.say([["Crowley", "Don't ring that! That's the crow bell! It's for... calling... crows... to prove I can scare them."], ["Crowley", "Actually, you do it. My legs are straw. Scare off %d crows in %d seconds and I'll pay you a crow-scarer's wage!" % [CROW_GOAL, int(CROW_TIME)]]])
	Sfx.play("score_ding")
	var bell: Node3D = bits["bell"]
	var tw := create_tween()
	for k in 3:
		tw.tween_property(bell, "rotation:z", 0.5, 0.1)
		tw.tween_property(bell, "rotation:z", -0.5, 0.1)
	tw.tween_property(bell, "rotation:z", 0.0, 0.1)
	st["phase"] = "on"
	st["left"] = CROW_TIME
	st["scared"] = 0
	st["spawn"] = 0.0
	(bits["count"] as Label3D).visible = true
	MG.start("Crow Scaring", "Run straight at the crows! Scare off %d in %d seconds." % [CROW_GOAL, int(CROW_TIME)], [["move", "Run"], ["sprint", "Dash"]])


func _crow_tick(delta: float) -> void:
	if str(st["phase"]) != "on":
		return
	st["left"] = float(st["left"]) - delta
	st["spawn"] = float(st["spawn"]) - delta
	var crows: Array = st["crows"]
	(bits["count"] as Label3D).text = "CROWS SCARED: %d/%d   %ds" % [int(st["scared"]), CROW_GOAL, ceili(float(st["left"]))]
	if float(st["spawn"]) <= 0.0 and crows.size() < 3:
		st["spawn"] = 1.4
		_crow_land()
	var q := _ploc()
	for c in crows.duplicate():
		var cn: Node3D = c
		cn.rotation.y += sin(t * 3.0 + cn.position.x) * delta
		if Vector2(q.x - cn.position.x, q.z - cn.position.z).length() < 2.8 and absf(q.y - cn.position.y) < 2.5:
			scare_crow(cn)
	if int(st["scared"]) >= CROW_GOAL:
		_crow_end(true)
	elif float(st["left"]) <= 0.0:
		_crow_end(false)


func _crow_land() -> void:
	var a := randf() * TAU
	var p := Vector3(cos(a) * randf_range(5.0, r - 7.5), g, sin(a) * randf_range(5.0, r - 7.5))
	for k in 6:
		if _clear(p, 1.0) and not _near(p, 4.0):
			break
		a = randf() * TAU
		p = Vector3(cos(a) * randf_range(7.0, r - 7.5), g, sin(a) * randf_range(7.0, r - 7.5))
	var cn := _bird(self, Color("2b2f45"), 0.8)
	cn.position = p + Vector3(0, 8, 0)
	create_tween().tween_property(cn, "position", p, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	(st["crows"] as Array).append(cn)


func scare_crow(cn: Node3D) -> void:
	(st["crows"] as Array).erase(cn)
	st["scared"] = int(st["scared"]) + 1
	Sfx.play("gull_screech", 0.2, -8.0)
	var tw := create_tween()
	tw.tween_property(cn, "position", cn.position + Vector3(randf_range(-6, 6), 12, randf_range(-6, 6)), 0.9)
	tw.tween_callback(cn.queue_free)


func _crow_end(won: bool) -> void:
	st["phase"] = ""
	(bits["count"] as Label3D).visible = false
	for c in st["crows"]:
		var cn: Node3D = c
		var tw := create_tween()
		tw.tween_property(cn, "position", cn.position + Vector3(0, 14, 0), 1.0)
		tw.tween_callback(cn.queue_free)
	(st["crows"] as Array).clear()
	var first := won and not Game.flag("if_crow_won")
	if won:
		if not Game.flag("if_crow_won"):
			await Game.say([["Crowley", "LOOK AT THEM GO! All %d! You're a natural crow-scarer!" % CROW_GOAL], ["Crowley", "I'm putting you in the union. Here's your first wage packet. Don't spend it on bird seed."]])
			_pay(30, "if_crow_won")
		else:
			await Game.say([["Crowley", "Brilliant! Overtime pay!"]])
			_pay(5, "")
	else:
		await Game.say([["Crowley", "%d crows. Not bad! They're cheeky, though. Run straight at them. Ring again to have another go." % int(st["scared"])]])
	if await MG.results("Crow Scaring", {"score": "%d / %d crows" % [mini(int(st["scared"]), CROW_GOAL), CROW_GOAL], "reward": ("+" + Game.cur(30 if first else 5)) if won else "", "won": won}):
		_crow_start()


# ====================================================================== Mizzen's Market: find the pearl
# Mizzen's three-cup shuffle. Watch the cup with the pearl; three wins in a
# row is the jackpot. (Mizzen insists it's a game of skill. It is.)

func _cups_build() -> void:
	st["activity"] = "cups"
	st["streak"] = 0
	var tp := _free(a0 + PI, 7.5, 2.0)
	var inward := -Vector3(tp.x, 0, tp.z).normalized()
	var side := inward.cross(Vector3.UP)
	Toon.box(isle, Vector3(3.2, 0.12, 1.2), Color("5b3a7a"), tp + Vector3(0, 0.85, 0), Vector3(0, rad_to_deg(atan2(-side.z, side.x)), 0))
	Toon.cyl(isle, 0.15, 0.2, 0.85, Color("2a1838"), tp + Vector3(0, 0.42, 0))
	bits["table"] = tp
	bits["side"] = side
	for k in 3:
		var cup := Node3D.new()
		cup.position = _cup_at(k)
		add_child(cup)
		Toon.cyl(cup, 0.22, 0.34, 0.55, Color("c9a0e8"), Vector3(0, 0.27, 0))
		Toon.ball(cup, 0.08, Color("ffd23f"), Vector3(0, 0.58, 0))
		bits["cup%d" % k] = cup
	var pearl := Toon.ball(self, 0.14, Color("f4fbff"), _cup_at(1) + Vector3(0, 0.14, 0))
	pearl.visible = false
	bits["pearl"] = pearl
	_spot("cups", tp + inward * -0.0, "Play: Find-the-Pearl", _cups_play, Callable(), 2.4)


func _cup_at(slot: int) -> Vector3:
	return (bits["table"] as Vector3) + (bits["side"] as Vector3) * (slot - 1) * 1.0 + Vector3(0, 0.91, 0)


func _cups_play() -> void:
	var rnd := int(st["streak"])
	if rnd == 0:
		var r0: int = await Game.ask("Mizzen", "Find-the-Pearl! Watch the pearl, follow the cup. Win three in a row for the jackpot. Free to play! Free! Suspicious, isn't it?", ["Play", "No thanks"])
		if r0 != 0:
			return
	Game.lock()
	var order := [0, 1, 2]   # order[slot] = cup index
	var pearl_cup := randi() % 3
	var pearl: Node3D = bits["pearl"]
	for k in 3:
		(bits["cup%d" % k] as Node3D).position = _cup_at(k)
	# show the pearl
	var pc: Node3D = bits["cup%d" % pearl_cup]
	pearl.position = _cup_at(pearl_cup) + Vector3(0, 0.14, 0)
	pearl.visible = true
	var tw := create_tween()
	tw.tween_property(pc, "position:y", pc.position.y + 0.8, 0.3)
	tw.tween_interval(0.8)
	tw.tween_property(pc, "position:y", pc.position.y, 0.3)
	await tw.finished
	pearl.visible = false
	var swaps := 4 + rnd * 3
	var dur := 0.45 - rnd * 0.1
	for s in swaps:
		var a := randi() % 3
		var b := (a + 1 + randi() % 2) % 3
		var ca: Node3D = bits["cup%d" % order[a]]
		var cb: Node3D = bits["cup%d" % order[b]]
		var pa := _cup_at(a)
		var pb := _cup_at(b)
		var out: Vector3 = -(bits["side"] as Vector3).cross(Vector3.UP) * 0.5
		var tw2 := create_tween().set_parallel(true)
		tw2.tween_method(func(k: float) -> void: ca.position = pa.lerp(pb, k) + out * sin(k * PI), 0.0, 1.0, dur)
		tw2.tween_method(func(k: float) -> void: cb.position = pb.lerp(pa, k) - out * sin(k * PI), 0.0, 1.0, dur)
		await tw2.finished
		Sfx.play("pok", 0.2, -8.0)
		var tmp: int = order[a]
		order[a] = order[b]
		order[b] = tmp
	Game.unlock()
	var slot := order.find(pearl_cup)
	var pick: int = await Game.ask("Mizzen", "Where's the pearl? Hmm? HMMM?", ["Left cup", "Middle cup", "Right cup"])
	await cups_guess(pick, slot)


func cups_guess(pick: int, slot: int) -> void:
	var pearl: Node3D = bits["pearl"]
	pearl.position = _cup_at(slot) + Vector3(0, 0.14, 0)
	pearl.visible = true
	if pick == slot:
		st["streak"] = int(st["streak"]) + 1
		Sfx.play("score_ding")
		if int(st["streak"]) >= 3:
			st["streak"] = 0
			if not Game.flag("if_cups_won"):
				await Game.say([["Mizzen", "Three in a row?! Nobody does three in a row! I didn't even cheat that much!"], ["Mizzen", "Fine. FINE. The jackpot. Take it before I change my mysterious mind."]])
				_pay(45, "if_cups_won")
			else:
				await Game.say([["Mizzen", "Again?! Here. A small mystery bonus. It's {cur}. The mystery is why I keep playing."]])
				_pay(5, "")
		else:
			await Game.say([["Mizzen", ["Lucky! Again! Faster this time...", "Hmph. Beginner's luck. Next round's FASTER."][int(st["streak"]) - 1]]])
	else:
		st["streak"] = 0
		await Game.say([["Mizzen", ["Ooh, so close! It was over here. Like it always is. Mysteriously.", "Wrong! The pearl moves in mysterious ways. Mostly sideways."].pick_random()]])
	pearl.visible = false


# ====================================================================== Stormwatch Spire: the turning statue
# A stone Stormwatcher on a plinth. Its plaque says it points the way home to
# Windmere. Turn it to face Windmere and the ground where it points shimmers.

func _statue_build() -> void:
	st["activity"] = "statue"
	var hub: Vector3 = isle.to_local(Game.cell_center(2, 2))
	var dir := Vector3(hub.x, 0, hub.z).normalized()
	var sp := _free(atan2(-dir.z, -dir.x), 12.0, 2.5)
	bits["sp"] = sp
	var want := wrapi(int(round(atan2(dir.x, dir.z) / (PI / 4.0))), 0, 8)
	st["want"] = want
	st["face"] = int(Game.flags.get("if_statue_face", (want + 3) % 8))
	Toon.solid_box(isle, Vector3(1.6, 1.0, 1.6), Color("a59ea8"), sp + Vector3(0, 0.5, 0))
	var stat := Node3D.new()
	stat.position = sp + Vector3(0, 1.0, 0)
	add_child(stat)
	var stone := Color("b8b2c2")
	Toon.cyl(stat, 0.45, 0.6, 1.6, stone, Vector3(0, 0.8, 0))
	Toon.ball(stat, 0.42, stone, Vector3(0, 1.9, 0))
	Toon.cyl(stat, 0.5, 0.5, 0.12, stone.darkened(0.1), Vector3(0, 2.2, 0))
	Toon.cyl(stat, 0.3, 0.4, 0.35, stone.darkened(0.1), Vector3(0, 2.4, 0))
	Toon.box(stat, Vector3(0.22, 0.22, 1.3), stone, Vector3(0.35, 1.5, 0.6))
	Toon.ball(stat, 0.14, stone, Vector3(0.35, 1.5, 1.3))
	stat.rotation.y = st["face"] * PI / 4.0
	bits["statue"] = stat
	_spot("turn", sp, "Turn the statue", turn_statue, Callable(), 2.2)
	_sign(sp + Vector3(1.6, 0, 1.6).rotated(Vector3.UP, 0.4), "Plaque", ["\"THE STORMWATCHER.\nI point the way home, to the windy town in the middle of the sea.\"", "(Someone has turned it the wrong way. Probably the wind.)"], _face(sp, Vector3.ZERO))
	var dp := sp + Vector3(sin(want * PI / 4.0), 0, cos(want * PI / 4.0)) * 5.0
	dp.y = g
	bits["dig"] = dp
	var glint := Node3D.new()
	glint.position = dp + Vector3(0, 0.3, 0)
	add_child(glint)
	var gb := Toon.ball(glint, 0.35, Color("fff2a8"), Vector3.ZERO, Vector3(1, 0.3, 1), false)
	gb.material_override = _glow(Color("fff2a8"), 2.0)
	glint.visible = statue_right() and not Game.flag("if_statue_dug")
	bits["glint"] = glint
	_spot("dig", dp, "Dig where the statue points", dig_statue, func() -> bool: return statue_right() and not Game.flag("if_statue_dug"), 2.0)
	if Game.flag("if_statue_dug"):
		PropsScript.chest(self, dp, "if_statue_chest", {"glass": 45})


func statue_right() -> bool:
	return int(st["face"]) == int(st["want"])


func turn_statue() -> void:
	if Game.flag("if_statue_dug"):
		Game.say([["★", "The Stormwatcher points home, to Windmere. It looks quietly pleased."]])
		return
	st["face"] = (int(st["face"]) + 1) % 8
	Game.flags["if_statue_face"] = st["face"]
	var stat: Node3D = bits["statue"]
	Sfx.play("break_b", 0.1, -8.0)
	var tw := create_tween()
	tw.tween_property(stat, "rotation:y", int(st["face"]) * PI / 4.0 + (TAU if int(st["face"]) == 0 else 0.0), 0.5).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	stat.rotation.y = int(st["face"]) * PI / 4.0
	if statue_right():
		(bits["glint"] as Node3D).visible = true
		Sfx.play("chest")
		Game.hud.toast("*grind*... The statue clicks into place, pointing at Windmere. Something glints in the grass where it points!")
	else:
		(bits["glint"] as Node3D).visible = false
		Game.hud.toast("*grind grind* The statue turns.", 1.2)


func dig_statue() -> void:
	if Game.flag("if_statue_dug") or not statue_right():
		return
	Game.set_flag("if_statue_dug")
	(bits["glint"] as Node3D).visible = false
	var dp: Vector3 = bits["dig"]
	Fx.dust(isle.to_global(dp), 8)
	Sfx.play("break")
	var c := PropsScript.chest(self, dp + Vector3(0, -1.0, 0), "if_statue_chest", {"glass": 45})
	create_tween().tween_property(c, "position:y", dp.y, 0.8)
	Game.hud.toast("The Stormwatcher's secret!")


# ====================================================================== Frostbite Islet: yeti hide-and-seek
# Yolanda, a very small yeti, hides in one of three snowdrifts. Her footprints
# in the snow lead to the right one. Find her three times.

func _yeti_build() -> void:
	st["activity"] = "yeti"
	st["round"] = 0
	st["hide"] = -1
	var a := a0 + PI
	var home := _free(a, 9.0, 2.0)
	bits["home"] = home
	var yo = _npc("yolanda", "Yolanda", {"skin": Color("f4fbff"), "shirt": Color("f4fbff"), "pants": Color("dfe9f2"), "hair": Color("f4fbff"), "hair_style": "spiky", "scale": 0.7, "mood": "grin"}, home, _talk_yolanda)
	yo.important = not Game.flag("if_yeti_done")
	for k in 3:
		var mp := _free(a + 1.3 + k * 1.25, 14.0, 2.5)
		var drift := Toon.ball(self, 1.3, Color("f4fbff"), mp + Vector3(0, -0.1, 0), Vector3(1.2, 0.85, 1.1))
		Toon.ball(drift, 0.7, Color("eef6ff"), Vector3(0.6, 0.5, 0.2))
		bits["drift%d" % k] = mp
		_spot("drift%d" % k, mp, "Peek in the snowdrift", peek_drift.bind(k), func() -> bool: return int(st["hide"]) >= 0, 2.4)
	var prints := Node3D.new()
	add_child(prints)
	bits["prints"] = prints


func _talk_yolanda() -> void:
	if Game.flag("if_yeti_done"):
		Game.say([["Yolanda", ["You're the best seeker EVER. Nobody else can even see me! Because I'm white! And it's snow!", "Gerald plays sometimes. He hides in rocks. It doesn't go well."].pick_random()]])
		return
	if int(st["hide"]) >= 0:
		return
	if int(st["round"]) == 0:
		await Game.say([["Yolanda", "Rawr! I'm a yeti! A big scary... okay, a medium... a very small yeti. Hi! Play hide-and-seek with me?"], ["Yolanda", "I'll hide in a snowdrift. Close your eyes and count to ten! No peeking!"]])
	else:
		await Game.say([["Yolanda", ["Again! Again! I'll hide better this time!", "Last round! You'll NEVER find me. I'm a master of disguise. My disguise is snow."][int(st["round"]) - 1]]])
	yeti_hide(randi() % 3)
	await Game.say([["★", "...eight, nine, TEN! Yolanda is gone. There are fresh little footprints in the snow..."]])


func yeti_hide(k: int) -> void:
	st["hide"] = k
	(npcs["yolanda"] as Node3D).visible = false
	var prints: Node3D = bits["prints"]
	for c in prints.get_children():
		c.queue_free()
	var from: Vector3 = bits["home"]
	var to: Vector3 = bits["drift%d" % k]
	var d := to - from
	d.y = 0.0
	var n := int(d.length() / 0.9)
	var side := d.normalized().cross(Vector3.UP)
	for i in range(1, n - 1):
		var p := from + d * (float(i) / n) + side * (0.22 if i % 2 == 0 else -0.22) + side * sin(i * 0.5) * 0.8
		var fp := Toon.box(prints, Vector3(0.22, 0.03, 0.34), Color("8fa8c8"), Vector3(p.x, g + 0.02, p.z), Vector3(0, rad_to_deg(atan2(d.x, d.z)), 0), false)
		fp.name = "Print%d" % i


func peek_drift(k: int) -> void:
	if int(st["hide"]) < 0:
		return
	if k != int(st["hide"]):
		Game.say([["★", ["Just snow. Very nice snow, though.", "A penguin! It looks at you. You look at it. It leaves.", "Nothing here but a frozen sock. Not Yolanda's. Hopefully."][k]]])
		return
	st["hide"] = -1
	st["round"] = int(st["round"]) + 1
	for c in (bits["prints"] as Node3D).get_children():
		c.queue_free()
	var yo: Node3D = npcs["yolanda"]
	yo.visible = true
	yo.position = bits["drift%d" % k] as Vector3
	Fx.dust(isle.to_global(yo.position + Vector3(0, 0.5, 0)), 6, Color("f4fbff"))
	Sfx.play("pop")
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(yo, "position", bits["home"] as Vector3, 1.2)
	if int(st["round"]) < 3:
		await Game.say([["Yolanda", ["EEEE! You found me! How?! ...Oh. Footprints. Hmm.", "WHAT?! Again?! Are you a wizard? Are you a footprint wizard?"][int(st["round"]) - 1]]])
		return
	await Game.say([["Yolanda", "Three times! You're the Hide-and-Seek Champion of the Whole Frozen World! It's a small world. It's this island."], ["Yolanda", "Here, I found these shiny things in the ice. Yetis don't need money. We need hugs. *hug*"]])
	_pay(30, "if_yeti_done")
	yo.important = false


func _yeti_tick() -> void:
	pass


# ====================================================================== screenshots (--only=5i)

const ANCHOR := {"skip": "skip", "bottles": "bottle", "signal": "pole1", "castle": "build", "permit": "bench", "potion": "cauldron", "palm": "palm", "lanterns": "lantern0", "fish": "fish", "pose": "pose", "ducklings": "duckling0", "crows": "bell", "cups": "cups", "statue": "turn"}
const ANCHOR_NPC := {"tide": "tom", "ghost": "marrow", "yeti": "yolanda", "hermits": "shelly"}


## The activity's focal point (island-local).
func anchor() -> Vector3:
	var a := activity()
	if ANCHOR.has(a) and spots.has(ANCHOR[a]):
		return (spots[ANCHOR[a]] as Node3D).position
	if ANCHOR_NPC.has(a) and npcs.has(ANCHOR_NPC[a]):
		return (npcs[ANCHOR_NPC[a]] as Node3D).position
	if bits.has("mid"):
		return bits["mid"]
	return Vector3(0, g, 0)


## One close view per island activity: stand inland of it, look at it.
static func views(world) -> Array:
	var out: Array = []
	for e in world.isle_nodes:
		var n: Node3D = e[1]
		var f = n.get_node_or_null("Fun")
		if f == null or f.activity() == "":
			continue
		var at: Vector3 = n.to_global(f.anchor())
		var d: Vector3 = (at - n.global_position) * Vector3(1, 0, 1)
		d = d.normalized() if d.length() > 0.1 else Vector3.FORWARD
		var pos: Vector3 = at - d * 3.0 + d.cross(Vector3.UP) * 6.5
		pos.y = maxf(at.y, 1.0) + 0.6
		var look: Vector3 = at - pos
		out.append({"name": "5i_%s_%s" % [f.activity(), str(e[0]).to_lower().replace(" ", "_").replace("'", "")], "pos": pos, "yaw": atan2(-look.x, -look.z), "pitch": -0.2, "face": atan2(look.x, look.z)})
	return out
