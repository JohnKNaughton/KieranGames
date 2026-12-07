extends Node3D
## Veggie rescue on Veggie Survival Island (veggie rescue agent): the
## homecoming at the Root Tribe village (island-local coordinates; a child of
## veggie_island.gd, so it culls with the island).
##   - the Homecoming Post by Granny Allium: a "WELCOME HOME!" arch where
##     followers are dropped off (talk to it or to Granny)
##   - a little tent per rescued group on the village's north side, with its
##     veggies living there (veggie_folk.gd villagers: talkable, wandering)
##   - THE PARTY (all ten home): a cine.gd cutscene (hold to skip). Folk from
##     every island arrive by sea and hop into the village: monkeys, zoo
##     animals, Windmere villagers, cats, otters, frogs, goober crabs and the
##     Disco Dolphins. Dancing (MultiMesh crowds, a few draw calls), lanterns,
##     a bonfire, fireworks (northfront_fx.gd pool, no lights) and an original
##     party tune (Music.register_theme "veggie_party").
##   - afterwards a gentle party stays on: lanterns, the bonfire and a small
##     crowd dancing near the fire (animated only when Wren is close), and
##     Granny can throw the whole party again.

const Data = preload("res://scripts/veggie_rescue_data.gd")
const Folk = preload("res://scripts/veggie_folk.gd")
const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")
const Cine = preload("res://scripts/cine.gd")
const FxPool = preload("res://scripts/northfront_fx.gd")
const Band = preload("res://scripts/beegee_band.gd")
const PropsScript = preload("res://scripts/props.gd")

const ROOT_V := Vector2(-58, 20)          # = veggie_island.gd ROOT_V (the Root Tribe village)
const POST := Vector2(-58.0, 9.0)         # the Homecoming Post (north of the feast table)
const HOME_R := 17.0
const HOME_A0 := 3.62                     # tents on the north arc (radians round ROOT_V)
const HOME_A1 := 6.02
const BONFIRE := Vector2(-49.5, 13.5)
const RAINBOW := [Color(3.0, 1.0, 1.0), Color(3.0, 2.2, 0.6), Color(1.2, 3.0, 1.0), Color(0.9, 1.6, 3.0), Color(2.6, 1.0, 3.0)]
const HOME_LINES := [
	"Home sweet home! It smells of soup and volcano. PERFECT.",
	"I'm never leaving this island again. Unless there's a party somewhere. Then maybe.",
	"Granny Allium cried when she saw us. Granny Allium cries when she sees a spoon. Still lovely.",
	"I told everyone about your boat. The seal one. The GRUMPY seal one.",
	"Our new tent has a door! And a window! The window is a hole. Still counts.",
	"I'm going to sleep for a week. Then eat for a week. Then tell the story for the rest of my life.",
]

var mgr                       # veggie_rescue.gd
var isle                      # veggie_island.gd (parent)
var post: Node3D
var homes := {}               # group id -> {"tent": Node3D, "folk": [Folk]}
var party_on := false         # the cutscene is running
var crowd: Node3D             # MultiMesh dancers (party / after-party)
var crowd_parts: Array = []   # [MultiMesh, Transform3D part_xf, proto index]
var dancers: Array = []       # [{"proto", "home", "from", "delay", "ph", "spin"}]
var band: Array = []          # the Disco Dolphins (nodes)
var lanterns: MultiMeshInstance3D
var bonfire: Node3D
var fx: Node3D
var t := 0.0
var arrive_t := 999.0         # seconds since the guests set off (party)
var _shell_cd := 0.0
var fireworks := 0            # tests: shells burst
var parties := 0              # tests: times the party ran


func _ready() -> void:
	isle = get_parent()
	_build_post()
	for g in mgr.groups:
		if int(g["st"]) == 2:
			_add_home(g, false)
	Music.register_theme("veggie_party", song())
	if Game.flag("vr_party_done"):
		_after_party(true)


func _v3(x: float, z: float) -> Vector3:
	return Vector3(x, isle.gh(x, z), z)


## Remove every home (a test regenerating the run).
func reset_homes() -> void:
	for id in homes:
		var h: Dictionary = homes[id]
		if is_instance_valid(h["tent"]):
			h["tent"].queue_free()
		for f in h["folk"]:
			if is_instance_valid(f):
				isle.folk.erase(f)
				f.queue_free()
	homes.clear()


# ====================================================================== the post

func _build_post() -> void:
	post = Node3D.new()
	post.name = "HomecomingPost"
	post.position = _v3(POST.x, POST.y)
	add_child(post)
	var wood := Color("a8743f")
	var b := GM.begin()
	for sx in [-1.0, 1.0]:
		GM.add(b, Toon.cyl_mesh(0.16, 0.2, 4.2, 8), GM.xf(Vector3(sx * 2.3, 2.1, 0)), wood)
		GM.add(b, Toon.sphere_mesh(0.42, -1.0, 10, 6), GM.xf(Vector3(sx * 2.3, 4.45, 0)), Color("e8402e") if sx < 0 else Color("f28a1e"))
		GM.add(b, Toon.sphere_mesh(0.18, 0.4, 6, 3), GM.xf(Vector3(sx * 2.3, 4.9, 0)), Color("4fa83d"))
	GM.add(b, Toon.box_mesh(Vector3(5.2, 0.9, 0.12)), GM.xf(Vector3(0, 3.6, 0)), Color("fbf0d0"))
	GM.add(b, Toon.box_mesh(Vector3(5.4, 0.14, 0.18)), GM.xf(Vector3(0, 4.1, 0)), Color("6cc04a"))
	GM.add(b, Toon.box_mesh(Vector3(5.4, 0.14, 0.18)), GM.xf(Vector3(0, 3.1, 0)), Color("6cc04a"))
	# bunting
	for k in 9:
		GM.add(b, Toon.prism_mesh(Vector3(0.36, 0.42, 0.03)), GM.xf(Vector3(-2.0 + k * 0.5, 2.75, 0.02), Vector3(180, 0, 0)), Data.ACC_COLS[k % Data.ACC_COLS.size()])
	GM.place(post, GM.commit(b), Vector3.ZERO, 0.0, true, 220.0)
	var l := Label3D.new()
	l.text = "WELCOME HOME!"
	l.font_size = 64
	l.pixel_size = 0.0068
	l.double_sided = false
	l.modulate = Color("b8342a")
	l.outline_size = 0
	l.position = Vector3(0, 3.62, 0.08)
	l.visibility_range_end = 90.0
	post.add_child(l)
	var l2 := l.duplicate() as Label3D
	l2.position = Vector3(0, 3.62, -0.08)
	l2.rotation.y = PI
	post.add_child(l2)
	# face the village centre
	var c := _v3(ROOT_V.x, ROOT_V.y)
	post.rotation.y = atan2(c.x - post.position.x, c.z - post.position.z)
	var hit := PostTalk.new()
	hit.name = "Talk"
	hit.mgr = mgr
	hit.position = Vector3(0, 1.0, 0)
	post.add_child(hit)


## Talk to the arch with veggies in tow: the same drop-off as Granny.
class PostTalk extends Node3D:
	var mgr
	var interact_radius := 4.5
	var npc_name := "Homecoming Post"

	func _ready() -> void:
		add_to_group("interactable")

	func get_prompt() -> String:
		return "Bring the veggies home"

	func can_interact() -> bool:
		return mgr != null and mgr.carried_count() > 0 and Game.can_act()

	func interact() -> void:
		if mgr != null and mgr.carried_count() > 0 and Game.lock_count == 0:
			mgr.talk_elder()


func drop_spot() -> Vector3:
	return post.global_position


# ====================================================================== homes

func home_spot(id: int) -> Vector3:
	var a := lerpf(HOME_A0, HOME_A1, float(id) / float(maxi(1, Data.GROUPS - 1)))
	return _v3(ROOT_V.x + cos(a) * HOME_R, ROOT_V.y + sin(a) * HOME_R)


func _add_home(g: Dictionary, cheer: bool) -> void:
	var id := int(g["id"])
	if homes.has(id):
		return
	var at := home_spot(id)
	var tent := Node3D.new()
	tent.name = "VeggieTent%d" % id
	tent.position = at
	tent.rotation.y = atan2(ROOT_V.x - at.x, ROOT_V.y - at.z)
	add_child(tent)
	var col: Color = Data.ACC_COLS[id % Data.ACC_COLS.size()]
	var b := GM.begin()
	GM.add(b, Toon.prism_mesh(Vector3(2.2, 1.7, 2.0)), GM.xf(Vector3(0, 0.85, -1.4)), col)
	GM.add(b, Toon.box_mesh(Vector3(0.7, 1.0, 0.05)), GM.xf(Vector3(0, 0.5, -0.38)), col.darkened(0.45))
	GM.add(b, Toon.cyl_mesh(0.04, 0.04, 2.3, 5), GM.xf(Vector3(0.7, 1.15, -0.2)), Color("6b4423"))
	GM.add(b, Toon.box_mesh(Vector3(0.04, 0.4, 0.6)), GM.xf(Vector3(0.7, 2.05, 0.1)), Color("fff2a8"))
	GM.place(tent, GM.commit(b), Vector3.ZERO, 0.0, true, 160.0)
	var folk: Array = []
	var veg: Array = g["veg"]
	for k in veg.size():
		var v: Array = veg[k]
		var f = Folk.new()
		f.kind = str(v[0])
		f.npc_name = str(v[1])
		f.acc = str(v[2])
		f.acc_col = Color(str(v[3]))
		f.role = "wander"
		f.isle = isle
		f.rad = 2.2
		f.mood = "grin"
		var off := Vector3(-0.9 + 0.6 * k, 0, 0.6 + 0.3 * (k % 2)).rotated(Vector3.UP, tent.rotation.y)
		f.position = Vector3(at.x + off.x, isle.gh(at.x + off.x, at.z + off.z), at.z + off.z)
		f.lines = [HOME_LINES[(id + k) % HOME_LINES.size()], HOME_LINES[(id + k + 3) % HOME_LINES.size()]]
		add_child(f)
		isle.folk.append(f)
		folk.append(f)
		if cheer:
			f.cheer()
	homes[id] = {"tent": tent, "folk": folk}


## The followers hop over to their new tents, then move in.
func welcome(ids: Array, movers: Array) -> void:
	var tw: Tween = null
	for b in movers:
		if not is_instance_valid(b):
			continue
		var gid: int = int(b.group_id)
		b.mode = "camp"
		b.waver = true
		var dst: Vector3 = isle.to_global(home_spot(gid))
		if tw == null:
			tw = create_tween().set_parallel(true)
		tw.tween_property(b, "global_position", dst, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if tw != null:
		await tw.finished
	for id in ids:
		_add_home(mgr.groups[id], true)


# ====================================================================== the party

## The finale cutscene (hold to skip). replay = Granny throwing it again.
func party(replay: bool = false) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	parties += 1
	party_on = true
	Game.lock()
	p.state = "cutscene"
	var centre: Vector3 = isle.to_global(_v3(ROOT_V.x, ROOT_V.y))
	var postg: Vector3 = post.global_position
	# Wren stands by the post, facing the fire
	p.global_position = postg + (centre - postg).normalized() * 2.5 + Vector3(0, 0.2, 0)
	p.velocity = Vector3.ZERO
	_build_party(true)
	var prev_track: String = Music.force_track
	if Music.is_ready("veggie_party"):
		Music.force_track = "veggie_party"
	Cine.begin(self)
	var out: Vector3 = (postg - centre).normalized()
	var side: Vector3 = out.cross(Vector3.UP)
	Cine.dolly(centre + out * 26.0 + Vector3(0, 9, 0) + side * 6.0, centre + out * 20.0 + Vector3(0, 6, 0) - side * 4.0, centre + Vector3(0, 1.5, 0), centre + Vector3(0, 2.0, 0), 7.0, 55.0, 50.0)
	await Game.say([[Data.ELDER, "Every single sprout, home! Ten groups! Oh, I need to sit down. No, I need to DANCE. Somebody fetch my dancing shoes!" if not replay else "PARTY! Again! My knees said no. I said YES."],
		["Chief Tuberius", "ROOTS! LEAFIES! PODS! Light the bonfire! Tell EVERYONE!"]])
	# word gets round: boats full of guests from every island
	arrive_t = 0.0
	var sea_dir: Vector3 = _sea_dir()
	var beach: Vector3 = centre + sea_dir * 38.0
	Cine.dolly(centre + side * 20.0 + sea_dir * 6.0 + Vector3(0, 8, 0), centre + side * 16.0 - sea_dir * 2.0 + Vector3(0, 6, 0), beach + Vector3(0, 1.0, 0), centre + sea_dir * 8.0 + Vector3(0, 1.0, 0), 6.5, 58.0, 55.0)
	await Game.say([["★", "Word travels fast across the sea. Boats, rafts, turtles, one very confused duck: everyone is coming!"]])
	await Cine.hold(2.0)
	# the bonfire, the band, the lanterns
	Cine.shot(centre + side * 16.0 + Vector3(0, 4.0, 0) - out * 4.0, _bonfire_g() + Vector3(0, 2.0, 0), 50.0)
	_flare_bonfire()
	Cine.sting("victory")
	await Game.say([["Splash", "One, two, one-two-three-FOUR! This one's for the veggies, baby!"]])
	# fireworks over the volcano
	Cine.dolly(centre - sea_dir * 26.0 + Vector3(0, 7.0, 0), centre - sea_dir * 30.0 + Vector3(0, 8.0, 0), centre + Vector3(0, 9, 0), centre + Vector3(0, 13, 0), 7.0, 62.0, 64.0)
	for k in 8:
		_launch_shell()
		await Cine.hold(0.45)
	await Game.say([["Old Rudder", "(from the beach) Is that... a PARTY? With FIREWORKS? And nobody invited the BOAT?"],
		["Old Rudder", "...Fine. I'll just bob here. Festively. *bobs*"]])
	# a slow orbit over everyone dancing
	Cine.orbit(centre, 22.0, 10.0, atan2(out.x, out.z) - 0.6, atan2(out.x, out.z) + 0.9, 9.0, 55.0, 1.5)
	for k in 6:
		_launch_shell()
		await Cine.hold(0.6)
	await Game.say([[Data.ELDER, "Look at them all. Monkeys, dolphins, cats, crabs, people from the city... all here for our little sprouts. Thank you, dear. Truly."],
		["Wren", "Best. Party. EVER."]])
	Cine.end()
	Music.force_track = prev_track
	p.state = "normal"
	Game.unlock()
	party_on = false
	_after_party(false)


func _sea_dir() -> Vector3:
	# from the village towards the nearest open water (the west shore)
	var c := _v3(ROOT_V.x, ROOT_V.y)
	var best := Vector3(-1, 0, 0)
	var br := 1e9
	for k in 16:
		var a := k * TAU / 16.0
		var r: float = isle.shore_r(a)
		var sp := Vector3(cos(a) * r, 0, sin(a) * r)
		var d := Vector2(sp.x - c.x, sp.z - c.z).length()
		if d < br:
			br = d
			best = Vector3(sp.x - c.x, 0, sp.z - c.z).normalized()
	return best


func _bonfire_g() -> Vector3:
	return isle.to_global(_v3(BONFIRE.x, BONFIRE.y))


## Crowd, band, bonfire, lanterns and the fireworks pool. full = the whole
## archipelago (the party); otherwise the small after-party crowd.
func _build_party(full: bool) -> void:
	_clear_crowd()
	if bonfire == null:
		bonfire = Node3D.new()
		bonfire.name = "PartyBonfire"
		bonfire.position = _v3(BONFIRE.x, BONFIRE.y)
		add_child(bonfire)
		for k in 8:
			var a := k * TAU / 8.0
			Toon.ball(bonfire, 0.38, Color("8d8a99"), Vector3(cos(a) * 1.4, 0.12, sin(a) * 1.4), Vector3(1.0, 0.7, 1.0))
		for k in 4:
			Toon.cyl(bonfire, 0.13, 0.13, 2.0, Color("6b4423"), Vector3(0, 0.25, 0), Vector3(90, k * 45, 0))
		var o := Toon.cyl(bonfire, 0.0, 0.85, 2.2, Color("ff8a2a"), Vector3(0, 1.1, 0), Vector3.ZERO, false, 8)
		o.material_override = Toon.mat(Color("ff8a2a"), false, 2.4)
		var i := Toon.cyl(bonfire, 0.0, 0.5, 1.4, Color("ffe04a"), Vector3(0, 0.75, 0.05), Vector3.ZERO, false, 8)
		i.material_override = Toon.mat(Color("ffe04a"), false, 2.8)
		o.name = "Flame"
		i.name = "Core"
	if lanterns == null:
		_build_lanterns()
	if fx == null:
		fx = FxPool.new()
		fx.name = "PartyFx"
		add_child(fx)
		fx.position = _v3(ROOT_V.x, ROOT_V.y)
		fx.setup(16, 360, 40, 0)
		fx.on_impact = _on_shell
	if band.is_empty():
		for k in 3:
			var d: Node3D = Band.brother(k)
			var a := 0.4 + k * 0.5
			d.position = bonfire.position + Vector3(cos(a) * 4.2, 0, sin(a) * 4.2)
			d.position.y = isle.gh(d.position.x, d.position.z)
			d.rotation.y = atan2(bonfire.position.x - d.position.x, bonfire.position.z - d.position.z)
			add_child(d)
			band.append(d)
	_build_crowd(full)


func _clear_crowd() -> void:
	if crowd != null and is_instance_valid(crowd):
		crowd.queue_free()
	crowd = null
	crowd_parts.clear()
	dancers.clear()


func _build_lanterns() -> void:
	# poles round the village with strings of glowing lanterns between them
	var poles: Array = []
	for k in 7:
		var a := 3.3 + k * 0.5
		poles.append(_v3(ROOT_V.x + cos(a) * 21.5, ROOT_V.y + sin(a) * 21.5))
	var b := GM.begin()
	var xfs: Array = []
	var cols: Array = []
	var pal := [Color("ffd23f"), Color("ff8fd0"), Color("7fe0ff"), Color("9cff6a"), Color("ff9a3c")]
	for k in poles.size():
		var p: Vector3 = poles[k]
		GM.add(b, Toon.cyl_mesh(0.09, 0.12, 4.4, 6), GM.xf(p + Vector3(0, 2.2, 0)), Color("6b4423"))
		if k == 0:
			continue
		var q: Vector3 = poles[k - 1]
		var a3 := q + Vector3(0, 4.2, 0)
		var b3 := p + Vector3(0, 4.2, 0)
		for s in 7:
			var u := (s + 0.5) / 7.0
			var pt := a3.lerp(b3, u) - Vector3(0, sin(u * PI) * 1.1, 0)
			xfs.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.28), pt - Vector3(0, 0.3, 0)))
			cols.append(pal[(k * 7 + s) % pal.size()])
			var seg := a3.lerp(b3, u - 0.07) - Vector3(0, sin((u - 0.07) * PI) * 1.1, 0)
			var dv := pt - seg
			GM.add(b, Toon.cyl_mesh(0.02, 0.02, dv.length() * 2.0, 4), Transform3D(Basis(Quaternion(Vector3.UP, dv.normalized())), pt), Color("4a4458"))
	GM.place(self, GM.commit(b), Vector3.ZERO, 0.0, false, 200.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Toon.sphere_mesh(1.0, 1.3, 8, 5)
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
		mm.set_instance_color(k, cols[k])
	lanterns = MultiMeshInstance3D.new()
	lanterns.name = "Lanterns"
	lanterns.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.25, 1.2, 1.1)
	lanterns.material_override = m
	lanterns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lanterns.visibility_range_end = 220.0
	add_child(lanterns)


# ---------------------------------------------------------------- the crowd

## Prototype characters from round the archipelago (built once, then drawn as
## MultiMesh crowds: one draw call per model part, however many dance).
func _protos() -> Array:
	var out: Array = []
	var furs := [Color("8a5a2b"), Color("e0913a"), Color("efe3c8")]
	var hats := [Color("e0453a"), Color("ff8fd0"), Color("3f6fd9")]
	for k in 3:
		var m := Node3D.new()
		CM.monkey(m, furs[k], hats[k], k, false)
		out.append(m)                                                       # Monkeyshine
	out.append(CM.animal("penguin", Color("2b2f45"), 0.6, Color("3f6fd9")))   # Puddlewick Zoo
	out.append(CM.animal("walrus", Color("a8743f"), 0.9, Color(0, 0, 0, 0)))
	out.append(CM.animal("flamingo", Color("ff9ec4"), 0.5, Color(0, 0, 0, 0), {"sunhat": Color("fbf0d0")}))
	out.append(CM.animal("turtle", Color("5aa05a"), 0.6, Color("e0453a")))    # Fort Turtlebury
	out.append(CM.animal("capybara", Color("a8794a"), 0.7, Color(0, 0, 0, 0), {"sunglasses": CM.INK, "swim_ring": Color("ff6b5a")}))
	out.append(CM.animal("goat", Color("f2e1c4"), 0.6, Color("ffd23f")))
	out.append(CM.person({"species": "cat", "fur": Color("f0a64a"), "shirt": Color("3f6fd9")}))       # cats
	out.append(CM.person({"species": "cat", "fur": Color("4a4458"), "shirt": Color("ff8fd0")}))
	out.append(CM.person({"species": "human", "skin": Color("f2c9a0"), "shirt": Color("e0453a"), "hat": "sunhat"}))   # Windmere folk
	out.append(CM.person({"species": "human", "skin": Color("a8704a"), "shirt": Color("54a83c"), "hat": "visor"}))
	out.append(CM.person({"species": "otter", "shirt": Color("ffd23f")}))
	out.append(CM.person({"species": "frog", "shirt": Color("ff8fd0")}))
	out.append(CM.person({"species": "rabbit", "shirt": Color("7fe0ff")}))
	out.append(CM.person({"species": "bird", "shirt": Color("f28a1e")}))
	var crab := Node3D.new()
	CM.enemy_crab(crab)
	out.append(crab)                                                        # friendly goober crabs
	return out


## Every MeshInstance3D under a prototype: [mesh, material, xform from its root].
static func _parts(root: Node3D) -> Array:
	var out: Array = []
	_walk(root, Transform3D.IDENTITY, out, true)
	return out


static func _walk(n: Node, xf: Transform3D, out: Array, is_root: bool) -> void:
	var here := xf
	if n is Node3D and not is_root:
		here = xf * (n as Node3D).transform
	if n is MeshInstance3D and str(n.name) != "FarNoInk":
		var mi := n as MeshInstance3D
		if mi.mesh != null and mi.visible:
			var mat: Material = mi.material_override
			if mat == null and mi.mesh.get_surface_count() > 0:
				mat = mi.mesh.surface_get_material(0)
			out.append([mi.mesh, mat, here])
	for c in n.get_children():
		_walk(c, here, out, false)


func _build_crowd(full: bool) -> void:
	crowd = Node3D.new()
	crowd.name = "PartyCrowd"
	add_child(crowd)
	var protos := _protos()
	var spots := _dance_spots(full)
	var sea := _sea_dir()
	var centre := _v3(ROOT_V.x, ROOT_V.y)
	var per: Array = []
	for k in protos.size():
		per.append([])
	for i in spots.size():
		var pk := i % protos.size()
		var sp: Vector3 = spots[i]
		# arrivals come up from the beach, in a staggered stream
		var from := centre + sea * (36.0 + randf() * 10.0) + sea.cross(Vector3.UP) * randf_range(-14.0, 14.0)
		from.y = isle.gh(from.x, from.z)
		dancers.append({"proto": pk, "home": sp, "from": from if full else sp, "delay": randf() * 6.0 if full else 0.0, "ph": randf() * TAU, "spin": randf_range(-1.0, 1.0), "slot": (per[pk] as Array).size()})
		(per[pk] as Array).append(i)
	for k in protos.size():
		var n: int = (per[k] as Array).size()
		if n == 0:
			continue
		for part in _parts(protos[k]):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = n
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = part[1]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 160.0
			crowd.add_child(mmi)
			crowd_parts.append([mm, part[2], k])
	for pr in protos:
		(pr as Node).free()
	_tick_crowd(0.0, true)


## Dance-floor spots round the village (clear of huts, the table, the post,
## the tents and the bonfire), full = ~110, else ~22 round the bonfire.
func _dance_spots(full: bool) -> Array:
	var out: Array = []
	var avoid: Array = []
	for k in 5:
		var a := k * TAU / 5.0 + 0.3
		avoid.append([Vector2(ROOT_V.x + cos(a) * 12.0, ROOT_V.y + sin(a) * 12.0), 3.4])
	avoid.append([ROOT_V + Vector2(0, -6), 3.6])            # feast table
	avoid.append([ROOT_V, 2.2])                            # feast fire
	avoid.append([POST, 3.2])
	avoid.append([BONFIRE, 3.4])
	avoid.append([ROOT_V + Vector2(-3, -7), 1.6])          # Granny's patch
	for id in Data.GROUPS:
		var hs := home_spot(id)
		avoid.append([Vector2(hs.x, hs.z) + Vector2(0, 0), 2.6])
	var rings: Array = [[5.5, 10], [8.0, 14], [14.5, 20], [21.0, 26], [24.5, 30], [27.5, 34]] if full else [[4.5, 9], [6.5, 12], [8.5, 15]]
	for rg in rings:
		var r: float = rg[0]
		var n: int = rg[1]
		for k in n:
			var a := k * TAU / n + r * 0.37
			var c2 := (ROOT_V if full or r > 7.0 else BONFIRE) + Vector2(cos(a), sin(a)) * r
			if not full:
				c2 = BONFIRE + Vector2(cos(a), sin(a)) * (r - 1.0)
			var ok := true
			for av in avoid:
				if c2.distance_to(av[0]) < float(av[1]):
					ok = false
					break
			if not ok:
				continue
			var h: float = isle.gh(c2.x, c2.y)
			if h < 0.6 or absf(h - isle.gh(ROOT_V.x, ROOT_V.y)) > 4.0:
				continue
			out.append(Vector3(c2.x, h, c2.y))
	return out


func _tick_crowd(delta: float, _force: bool = false) -> void:
	if crowd == null:
		return
	arrive_t += delta
	var xfs: Array = []
	var centre: Vector3 = bonfire.position if bonfire != null else _v3(ROOT_V.x, ROOT_V.y)
	for d in dancers:
		var home: Vector3 = d["home"]
		var u := clampf((arrive_t - float(d["delay"])) / 5.0, 0.0, 1.0)
		var pos: Vector3 = (d["from"] as Vector3).lerp(home, u)
		var moving := u > 0.0 and u < 1.0
		pos.y = isle.gh(pos.x, pos.z)
		var ph: float = float(d["ph"])
		var bounce := absf(sin(t * (6.0 if moving else 4.4) + ph)) * (0.45 if moving else 0.32)
		var yaw: float
		if moving:
			yaw = atan2(home.x - pos.x, home.z - pos.z)
		else:
			yaw = atan2(centre.x - pos.x, centre.z - pos.z) + sin(t * 1.7 + ph) * 0.6 * float(d["spin"]) + (t * 2.2 if float(d["spin"]) > 0.85 else 0.0)
		var sway := sin(t * 4.4 + ph) * 0.12
		var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, sway)
		var sq := 1.0 + sin(t * 8.8 + ph) * 0.05
		bs = bs.scaled(Vector3(2.0 - sq, sq, 2.0 - sq))
		if u <= 0.0:
			bs = bs.scaled(Vector3.ONE * 0.0001)   # not set off yet
		xfs.append(Transform3D(bs, pos + Vector3(0, bounce, 0)))
	for cp in crowd_parts:
		var mm: MultiMesh = cp[0]
		var pxf: Transform3D = cp[1]
		var pk: int = cp[2]
		var slot := 0
		for i in dancers.size():
			if int(dancers[i]["proto"]) == pk:
				mm.set_instance_transform(slot, xfs[i] * pxf)
				slot += 1


func _flare_bonfire() -> void:
	if bonfire == null:
		return
	var tw := create_tween()
	tw.tween_property(bonfire, "scale", Vector3.ONE * 2.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(bonfire, "scale", Vector3.ONE * 1.3, 1.2)
	for f in isle.folk:
		if is_instance_valid(f) and f.position.distance_to(bonfire.position) < 30.0:
			f.cheer()


func _launch_shell() -> void:
	if fx == null:
		return
	var from := Vector3(randf_range(-6, 6), 1.0, randf_range(-6, 6))
	var to := from + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
	fx.launch(from, to, RAINBOW[randi() % RAINBOW.size()], 1.4, randf_range(22.0, 32.0), 0.7, "shell")
	Sfx.play_at("explosion", fx.global_position, 0.2, -18.0)


func _on_shell(p: Vector3, c: Color, _size: float, kind: String) -> void:
	if kind != "shell":
		return
	fireworks += 1
	for k in 34:
		var a := k * TAU / 34.0
		var v := Vector3(cos(a), randf_range(-0.6, 0.8), sin(a)).normalized() * randf_range(8.0, 13.0)
		fx.spark(p, v, RAINBOW[(k + fireworks) % RAINBOW.size()] if k % 3 == 0 else c, 1.0, randf_range(1.1, 1.7), 3.0)
	fx.flash(p, Color(3.0, 3.0, 2.6), 11.0, 0.5)
	fx.ring(p, c, 10.0, 0.9)


## After the party: the gentle version stays on.
func _after_party(at_load: bool) -> void:
	_build_party(false)
	if at_load:
		arrive_t = 999.0


func _process(delta: float) -> void:
	t += delta
	_soft_music(delta)
	if bonfire == null and crowd == null:
		return
	var p = Game.player
	var near := party_on
	if not near and p != null and is_instance_valid(p):
		near = (p as Node3D).global_position.distance_to(post.global_position) < 140.0
	if not near:
		return
	if bonfire != null:
		var k := 1.0 + 0.09 * sin(t * 12.0) + 0.05 * sin(t * 19.0)
		var fl := bonfire.get_node_or_null("Flame") as Node3D
		if fl:
			fl.scale = Vector3(2.0 - k, k, 2.0 - k)
	_tick_crowd(delta)
	for k in band.size():
		var d: Node3D = band[k]
		var bd := d.get_node_or_null("Body") as Node3D
		if bd:
			bd.rotation.z = sin(t * 4.4 + k) * 0.18
			bd.position.y = absf(sin(t * 4.4 + k * 0.7)) * 0.18
	if fx != null:
		if party_on:
			fx.step(delta)
		elif fx.active_count() > 0 or fireworks > 0:
			fx.step(delta)
		_shell_cd -= delta
		if party_on and _shell_cd <= 0.0 and arrive_t > 4.0:
			_shell_cd = randf_range(0.8, 1.6)
			_launch_shell()


# ====================================================================== music

## After the finale, "Sprouts Come Home" plays softly as the village's own
## music (a gentler mix, "veggie_party_soft") while Wren is on foot in the
## village. It uses Music.force_track only when nothing else is forcing one,
## and lets go when she leaves (or a party / the title takes over).
const SOFT := "veggie_party_soft"
const SOFT_IN := 42.0           # metres from the village centre
const SOFT_OUT := 56.0
var soft_on := false            # (tests) the village tune is the forced track
var _soft_reg := false
var _soft_cd := 0.0


func _soft_music(delta: float) -> void:
	_soft_cd -= delta
	if _soft_cd > 0.0 or party_on:   # (the party forces its own tune and puts ours back after)
		return
	_soft_cd = 0.5
	var want := false
	if Game.flag("vr_party_done"):
		if not _soft_reg:
			_soft_reg = true
			Music.register_theme(SOFT, soft_song())
		var p = Game.player
		var h = Game.hud
		if p != null and is_instance_valid(p) and not bool(p.get("in_boat")) and not (h != null and is_instance_valid(h) and bool(h.get("title_open"))):
			var c: Vector3 = isle.to_global(_v3(ROOT_V.x, ROOT_V.y))
			var gp: Vector3 = (p as Node3D).global_position
			want = Vector2(gp.x - c.x, gp.z - c.z).length() < (SOFT_OUT if soft_on else SOFT_IN) and absf(gp.y - c.y) < 30.0
	if want and not soft_on and Music.force_track == "" and Music.is_ready(SOFT):
		Music.force_track = SOFT
		soft_on = true
	elif not want and soft_on:
		if Music.force_track == SOFT:
			Music.force_track = ""
		soft_on = false


func _exit_tree() -> void:
	if soft_on and Music.force_track == SOFT:
		Music.force_track = ""
	soft_on = false


## The village's everyday mix of the party tune: glock, a soft strum, bass and
## a light shaker, slower and quieter (no flute, no kick).
static func soft_song() -> Dictionary:
	var sg: Dictionary = song()
	var parts: Array = sg["parts"]
	return {
		"bpm": 112, "bpb": 4, "echo": 0.18, "gain": 0.55,
		"chords": sg["chords"],
		"parts": [
			{"inst": "glock", "vol": 0.24, "pan": 0.2, "notes": (parts[0] as Dictionary)["notes"]},
			{"inst": "guitar", "vol": 0.16, "pan": -0.4, "seq": "-:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5", "low": 55},
			{"inst": "bass", "vol": 0.34, "seq": "0:2 2:1 1:1", "low": 36},
			{"kit": "t.t.t.t.t.t.t.t.", "step": 0.25, "vol": 0.08},
		],
	}


## "Sprouts Come Home": an original bouncy island party tune (marimba-ish
## glock, steel-drum flute, a strutting bass and a hand-drum groove).
static func song() -> Dictionary:
	var A := "C6:0.5 E6:0.5 G6:0.5 E6:0.5 A6:1 G6:1 | F6:0.5 A6:0.5 G6:0.5 E6:0.5 D6:1 C6:1 | E6:0.5 G6:0.5 C7:0.5 B6:0.5 A6:0.5 G6:0.5 E6:1 | F6:0.5 E6:0.5 D6:0.5 E6:0.5 C6:2"
	var B := "A5:1 C6:0.5 E6:0.5 D6:1 C6:1 | G5:1 B5:0.5 D6:0.5 C6:1 B5:1 | A5:0.5 B5:0.5 C6:0.5 D6:0.5 E6:1 G6:1 | F6:0.5 E6:0.5 D6:0.5 B5:0.5 C6:2"
	return {
		"bpm": 128, "bpb": 4, "echo": 0.1, "gain": 0.9,
		"chords": "C F G C | F C G C | Am F G C | F G C C",
		"parts": [
			{"inst": "glock", "vol": 0.3, "pan": 0.2, "notes": A + " " + B},
			{"inst": "flute", "vol": 0.26, "pan": -0.2, "notes": "-:16 " + A + " -:16", "oct": -1},
			{"inst": "guitar", "vol": 0.22, "pan": -0.4, "seq": "-:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5", "low": 55},
			{"inst": "bass", "vol": 0.5, "seq": "0:1 2:0.5 0:0.5 1:1 2:1", "low": 36},
			{"kit": "k...k.k.k...k.k.", "step": 0.25, "vol": 0.32},
			{"kit": "....x.......x...", "step": 0.25, "vol": 0.24},
			{"kit": "t.tt.t.tt.t.t.tt", "step": 0.25, "vol": 0.14},
		],
	}
