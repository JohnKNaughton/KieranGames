extends Node3D
## Windmere's rooftop life (runtime side of windmere_parkour.gd):
##   * springy awnings + washing lines: drop onto one and BOING (ground pound
##     onto it for an extra-high one). Works for co-op helpers too.
##   * rooftop rubies: one MultiMesh per colour, spun only near the camera
##   * the rooftop folk: Pidge (pigeon loft), Marguerite (water tower),
##     Soot (the sweep's roof), Kip (kite flyer, top of the Gullwing Tower)
##   * secret chests, little rooftop windmills, the kite
## windmere.gd adds this as "Rooftops" and calls setup(wm, parkour).

const Toon = preload("res://scripts/toon.gd")
const SideScript = preload("res://scripts/side_content.gd")
const FxScript = preload("res://scripts/fx.gd")
const City = preload("res://scripts/windmere_city.gd")

const POUND_BOOST := 1.25
const RUBY_REACH := 1.5

var wm: Node3D
var pk                         # windmere_parkour.gd
var t := 0.0
var bounces := 0               # for tests
var prev_y := {}               # body instance id -> last local y
var ruby_mm: Array = []        # [MultiMesh green, MultiMesh blue]
var ruby_list: Array = []      # [Vector3 local, value, mm index, instance index, taken]
var ruby_got := 0
var blades: Array = []         # live windmill rotors
var kite: Node3D
var kite_line: MeshInstance3D
var folk := {}                 # who -> npc
var chests: Array = []


func setup(w: Node3D, parkour) -> void:
	wm = w
	pk = parkour
	name = "Rooftops"
	_rubies()
	_folk()
	_chests()
	_windmills()
	_kite()
	_zips()
	_vents()
	_thermals()
	_pigeons()
	_caps()
	for lp in pk.lanterns:
		var holder := Node3D.new()
		holder.position = lp
		add_child(holder)
		var gl := Toon.ball(holder, 0.75, Color("ffe9a8"), Vector3.ZERO, Vector3.ONE, false)
		gl.material_override = Toon.mat(Color("ffe9a8"), false, 2.6)


func _ready() -> void:
	_thermals()


var _th_done := false


## glider thermals over the updraft vents (world positions: needs the tree)
func _thermals() -> void:
	if _th_done or pk == null or not is_inside_tree():
		return
	_th_done = true
	var G = load("res://scripts/glider.gd")
	for v in pk.vents:
		var gp: Vector3 = wm.to_global(v)
		G.add_thermal(Vector2(gp.x, gp.z), 4.8, 7.5, wm.global_position.y + 52.0)


# ====================================================================== fading caps

## Belvedere and lantern-room caps: separate small meshes in the camera's
## "cam_fade" group, so the view never gets stuck under one (no collision:
## the camera's spring arm passes straight through them).
func _caps() -> void:
	for cp in pk.fade_caps:
		var holder := Node3D.new()
		holder.position = cp["pos"]
		holder.rotation.y = cp["yaw"]
		add_child(holder)
		var sz: Vector2 = cp["size"]
		var rr: float = cp["rr"]
		var seg: int = cp["seg"]
		var slab := Toon.box(holder, Vector3(sz.x, 0.3, sz.y), Color("fbf0dc"), Vector3(0, 0.15, 0))
		var cone := Toon.cyl(holder, 0.0, rr, rr * 0.9, cp["col"], Vector3(0, 0.3 + rr * 0.45, 0), Vector3(0, 45.0 if seg == 4 else 22.5, 0), true, seg)
		for g in [slab, cone]:
			(g as GeometryInstance3D).add_to_group("cam_fade")
			(g as GeometryInstance3D).visibility_range_end = 220.0


# ====================================================================== Pidge's pigeons

var flock: Node3D


## Five pigeons wheeling round above the loft (one baked mesh, one rotation).
func _pigeons() -> void:
	var at: Vector3 = pk.spots.get("loft", Vector3.ZERO)
	if at == Vector3.ZERO:
		return
	flock = Node3D.new()
	flock.name = "Pigeons"
	flock.position = at + Vector3(0, 4.0, 0)
	add_child(flock)
	for i in 5:
		var ang := i * TAU / 5.0
		var b := Node3D.new()
		b.position = Vector3(cos(ang) * 4.5, sin(i * 1.7) * 0.8, sin(ang) * 4.5)
		b.rotation.y = -ang
		flock.add_child(b)
		Toon.ball(b, 0.22, Color("9aa3b5") if i % 2 == 0 else Color("e8e8f0"), Vector3.ZERO, Vector3(0.9, 0.8, 1.3), true)
		Toon.ball(b, 0.12, Color("6b7a99"), Vector3(0, 0.12, 0.25), Vector3.ONE, false)
		for s in [-1.0, 1.0]:
			Toon.box(b, Vector3(0.5, 0.04, 0.22), Color("c9cfdc"), Vector3(s * 0.32, 0.05, 0), Vector3(0, 0, s * 15.0), false)
	preload("res://scripts/gfx_mesh.gd").bake(flock)


# ====================================================================== zip lines + vents

var zip_spots: Array = []
var zipped := 0


func _zips() -> void:
	for z in pk.zips:
		var sp = SideScript.Spot.new()
		sp.prompt = "Ride the zip line"
		sp.position = z["start"]
		sp.interact_radius = 2.4
		sp.on_use = _zip.bind(z)
		wm.add_child(sp)
		zip_spots.append(sp)


func _zip(z: Dictionary) -> void:
	var fun = wm.get("fun")
	if fun == null:
		return
	var a: Vector3 = wm.to_global(z["a"])
	var b: Vector3 = wm.to_global(z["b"])
	Sfx.play("glide_whoosh", 0.05, -2.0)
	if fun.trolley:
		fun.trolley.visible = true
	var path := func(k: float) -> Vector3: return a.lerp(b, k * (0.5 + 0.5 * k)) - Vector3(0, 2.15, 0)
	var done := func() -> void:
		zipped += 1
		Game.hud.toast("ZZZWHEEE! ...and down into the hay. Soft!", 2.5)
	fun.start_ride(path, maxf(1.6, a.distance_to(b) / 15.0), done)


func _vents() -> void:
	for v in pk.vents:
		var pt := CPUParticles3D.new()
		pt.position = v + Vector3(0, 0.4, 0)
		pt.amount = 14
		pt.lifetime = 2.2
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pt.emission_sphere_radius = 1.3
		pt.direction = Vector3.UP
		pt.spread = 6.0
		pt.gravity = Vector3.ZERO
		pt.initial_velocity_min = 4.0
		pt.initial_velocity_max = 6.0
		pt.scale_amount_min = 0.5
		pt.scale_amount_max = 0.9
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.7, 0.06)
		pt.mesh = bm
		pt.material_override = Toon.mat(Color(1, 1, 1, 0.9), false, 0.4)
		pt.visibility_range_end = 110.0
		pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pt)


# ====================================================================== rubies

func _rubies() -> void:
	var cols := [Color("4fe0b0"), Color("4f9bff")]
	for i in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Toon.prism_mesh(Vector3(0.36, 0.6, 0.18) * (1.0 if i == 0 else 1.3))
		var n := 0
		for r in pk.rubies:
			if (int(r[1]) >= 5) == (i == 1):
				n += 1
		mm.instance_count = n
		var mi := MultiMeshInstance3D.new()
		mi.name = "RoofRubies%d" % i
		mi.multimesh = mm
		mi.material_override = Toon.mat(cols[i], false, 0.7)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 160.0
		add_child(mi)
		ruby_mm.append(mm)
	var idx := [0, 0]
	for r in pk.rubies:
		var m := 1 if int(r[1]) >= 5 else 0
		ruby_list.append([r[0], int(r[1]), m, idx[m], false])
		(ruby_mm[m] as MultiMesh).set_instance_transform(idx[m], Transform3D(Basis(), r[0]))
		idx[m] += 1


func rubies_left() -> int:
	var n := 0
	for r in ruby_list:
		if not r[4]:
			n += 1
	return n


func _take_ruby(r: Array) -> void:
	r[4] = true
	ruby_got += 1
	(ruby_mm[int(r[2])] as MultiMesh).set_instance_transform(int(r[3]), Transform3D(Basis.from_scale(Vector3.ONE * 0.001), r[0]))
	var gp := wm.to_global(r[0])
	FxScript.sparks(gp, Color("bff7e6") if int(r[1]) < 5 else Color("cfe0ff"), 5)
	Game.add_glass(int(r[1]))
	Sfx.play("glass", 0.03, 0.0 if int(r[1]) < 5 else 2.0)


# ====================================================================== rooftop folk

const LOOKS := {
	"pigeon": ["Pidge the Pigeon Keeper", {"skin": Color("f2c6a0"), "shirt": Color("8a8f99"), "pants": Color("3b5f8a"), "hair": Color("d97a3b"), "hair_style": "short", "hat": "fisher", "hat_color": Color("4fa83d"), "scale": 0.9}],
	"sunbather": ["Marguerite", {"skin": Color("c98b5e"), "shirt": Color("ff7fb0"), "pants": Color("ffd23f"), "hair": Color("1d140e"), "hair_style": "long", "hat": "straw", "glasses": true}],
	"sweep": ["Soot the Sweep", {"skin": Color("e8b896"), "shirt": Color("2b2f45"), "pants": Color("3b3b4a"), "hair": Color("1d140e"), "hair_style": "spiky", "hat": "captain", "hat_color": Color("2b2228"), "scale": 0.85}],
	"kite": ["Kip the Kite Flyer", {"skin": Color("8d5a3b"), "shirt": Color("ffd23f"), "pants": Color("e0453a"), "hair": Color("1d140e"), "hair_style": "bun", "hat": "bandana", "hat_color": Color("3f6fd9"), "scale": 0.8}],
}


func _folk() -> void:
	var world = wm.get("world")
	if world == null:
		return
	for f in pk.folk:
		var who: String = f["who"]
		var lk: Array = LOOKS[who]
		var npc = world._npc(wm, str(lk[0]), lk[1], f["pos"], _talk.bind(who))
		var face: Vector3 = f["face"]
		npc.rotation.y = atan2(face.x - npc.position.x, face.z - npc.position.z)
		folk[who] = npc
		_cull.call_deferred(npc, 110.0)
	# Pidge's pigeons strut about the loft (live, cheap: 3 little birds)


func _talk(who: String) -> void:
	var first := not Game.flag("wm_roof_" + who)
	var nm: String = LOOKS[who][0]
	var lines: Array
	match who:
		"pigeon":
			if first:
				lines = [[nm, "Oh! A visitor! Nobody visits the roof. Well. Pigeons do. Pigeons are ALL visitors."], [nm, "That one's Duke. That one's Duchess. That one's ALSO Duke. They sorted it out between themselves."], [nm, "Here, the pigeons found this. They find all sorts. Mostly bread. Sometimes {cur}."]]
			else:
				lines = [[nm, ["See the striped awnings? Drop onto one from above and BOING! Pound down on it and it's a BIGGER boing. The pigeons invented that. Don't tell them I told you.", "Somebody built a garden on a roof with walls all round it. West of here, by the Gullwing Tower. You can only get in from above. Very rude to pigeons.", "The wooden sky bridges go all the way up to the cathedral. Roof to roof to roof. You never have to touch the street!"].pick_random()]]
		"sunbather":
			if first:
				lines = [[nm, "Mmm? Oh, hello, sweetie. Highest sunbathing spot in the Hearth Ward. Nobody climbs up here, so I get ALL the sun."], [nm, "You climbed up? Well. Share the sun, then. And take this. I found it in my towel. Don't ask whose."]]
			else:
				lines = [[nm, ["Wake me up when it's summer. ...It's always summer. Never wake me up.", "From up here you can see a big hollow chimney in the Lantern Ward. Soot keeps peeking into it and giggling.", "Kip flies a kite off the Gullwing Tower. Every day. The kite has never once landed. I think it lives up there now."].pick_random()]]
		"sweep":
			if first:
				lines = [[nm, "Chim-chim-- no. No singing. Sweeps don't sing. We SWEEP."], [nm, "I've swept every chimney in Windmere. Except the big one. Something shiny's at the bottom and I'm scared of shiny."], [nm, "Here's my tips jar. Tips are what folk give you for sweeping. I give them to you for LISTENING."]]
			else:
				lines = [[nm, ["The big chimney? Hop up on the rim and drop in. It's not lit. Probably. Mostly.", "Sweep tip: if you fall off a roof, aim for an awning. Awnings are basically roof-pillows.", "From the summit bridges you can see every roof in town. Count them! I did. I got bored at forty."].pick_random()]]
		"kite":
			if first:
				lines = [[nm, "You made it to the top of the Gullwing Tower! Two laps of ledges! I counted you. Thirty-four hops. Very good hops."], [nm, "My kite's called Wendell. Wendell has been up there for nine years. Wendell is very happy."], [nm, "Here. A tower-top prize. Now jump off! Not really. Well. There's awnings down there. Your choice!"]]
			else:
				lines = [[nm, ["Got a glider? From up here you could glide over the whole Market Ward. Wendell does it every day.", "The best way down is the fast way down. Aim for a striped awning, then BOING onto the next roof.", "The cathedral bell tower is taller than my tower. I'm not jealous. Wendell's a bit jealous."].pick_random()]]
	await Game.say(lines)
	if first:
		Game.set_flag("wm_roof_" + who)
		Game.add_glass(10)
		Game.hud.toast("+10 {cur}  (a rooftop friend!)")


## Perf: rooftop props far from the camera don't draw (they're small up there).
func _cull(n: Node, dist: float) -> void:
	if not is_instance_valid(n):
		return
	for ch in n.get_children():
		if ch is GeometryInstance3D and (ch as GeometryInstance3D).visibility_range_end == 0.0:
			(ch as GeometryInstance3D).visibility_range_end = dist
		_cull(ch, dist)


# ====================================================================== chests

func _chests() -> void:
	for ch in pk.chests:
		var c = SideScript.SideChest.new()
		c.id = ch["id"]
		c.position = ch["pos"]
		c.rotation.y = ch["yaw"]
		var gl: int = ch["glass"]
		c.on_open = func() -> void:
			Game.add_glass(gl)
			Game.hud.toast("A rooftop secret! +%d {cur}" % gl)
		c.name = "RoofChest_" + str(ch["id"])
		wm.add_child(c)
		chests.append(c)
		_cull(c, 80.0)


# ====================================================================== windmills + kite

func _windmills() -> void:
	for wmd in pk.windmills:
		var rot := Node3D.new()
		rot.position = wmd["pos"]
		rot.rotation.y = wmd["yaw"]
		add_child(rot)
		var hub := Node3D.new()
		rot.add_child(hub)
		Toon.cyl(hub, 0.22, 0.22, 0.4, Color("6b4423"), Vector3.ZERO, Vector3(90, 0, 0), true, 8)
		for i in 4:
			var arm := Node3D.new()
			arm.rotation.z = i * PI * 0.5
			hub.add_child(arm)
			Toon.box(arm, Vector3(0.16, 2.6, 0.08), Color("6b4423"), Vector3(0, 1.3, 0.1), Vector3.ZERO, false)
			Toon.box(arm, Vector3(0.7, 1.9, 0.04), Color("fbf6ea"), Vector3(0.38, 1.6, 0.12), Vector3.ZERO, true)
		preload("res://scripts/gfx_mesh.gd").bake(hub)   # one rotor = 1-2 draw calls
		blades.append(hub)


func _kite() -> void:
	if pk.kite_at == Vector3.ZERO:
		return
	kite = Node3D.new()
	kite.name = "Kite"
	kite.position = pk.kite_at
	add_child(kite)
	var body := Toon.box(kite, Vector3(1.6, 2.0, 0.08), Color("e0453a"), Vector3.ZERO, Vector3(0, 0, 45), true)
	body.scale = Vector3(1.0, 1.0, 1.0)
	Toon.box(kite, Vector3(0.1, 2.8, 0.1), Color("ffd23f"), Vector3(0, 0, 0.06), Vector3.ZERO, false)
	Toon.box(kite, Vector3(2.8, 0.1, 0.1), Color("ffd23f"), Vector3(0, 0, 0.06), Vector3.ZERO, false)
	for i in 4:
		Toon.box(kite, Vector3(0.35, 0.2, 0.05), [Color("3f6fd9"), Color("ffd23f"), Color("4fa83d"), Color("ff7fb0")][i], Vector3(0, -1.6 - i * 0.55, 0), Vector3(0, 0, 25.0 * (1 if i % 2 == 0 else -1)), false)
	preload("res://scripts/gfx_mesh.gd").bake(kite)
	kite_line = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, 1.0)
	kite_line.mesh = bm
	kite_line.material_override = Toon.mat(Color("fbf6ea"), false)
	add_child(kite_line)


# ====================================================================== per frame

func _physics_process(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or wm == null:
		return
	var lp: Vector3 = wm.to_local(p.global_position)
	var cc: Vector3 = City.CC
	if Vector2(lp.x - cc.x, lp.z - cc.z).length() > 110.0:
		prev_y.clear()
		return
	_bounce_body(p, lp)
	var helpers: Array = get_tree().get_nodes_in_group("coop_helper") if get_tree().has_group("coop_helper") else []
	for h in helpers:
		if h is CharacterBody3D:
			_bounce_body(h, wm.to_local((h as Node3D).global_position))
	# rubies
	for r in ruby_list:
		if r[4]:
			continue
		var rp: Vector3 = r[0]
		if absf(rp.x - lp.x) < RUBY_REACH and absf(rp.z - lp.z) < RUBY_REACH and absf(rp.y - 0.6 - lp.y) < 1.6:
			if Vector3(rp.x - lp.x, (rp.y - 0.6 - lp.y) * 0.6, rp.z - lp.z).length() < RUBY_REACH:
				_take_ruby(r)
				continue
		for h in helpers:
			if h is Node3D and (h as Node3D).global_position.distance_to(wm.to_global(rp)) < RUBY_REACH + 0.3:
				_take_ruby(r)
				break


## Springy surfaces: falling through one from above launches the body back up.
func _bounce_body(b, lp: Vector3) -> void:
	var id: int = b.get_instance_id()
	var was: float = prev_y.get(id, lp.y)
	prev_y[id] = lp.y
	var vy: float = b.velocity.y
	if vy > -1.0:
		return
	if b == Game.player:
		var st: String = b.state
		if b.in_boat or b.riding != null or b.swimming or st == "glide" or st == "climb" or st == "mantle" or st == "cutscene":
			return
	for bo in pk.bouncers:
		var c: Vector3 = bo["c"]
		if vy > float(bo.get("fall", -1.0)):
			continue
		if was < c.y - 0.05 or lp.y > c.y + 0.35 or lp.y < c.y - 1.2:
			continue
		var d := lp - c
		var yaw: float = bo["yaw"]
		var ax := Vector3(cos(yaw), 0, -sin(yaw))
		var az := Vector3(sin(yaw), 0, cos(yaw))
		var hv: Vector2 = bo["half"]
		if absf(d.dot(ax)) > hv.x + 0.35 or absf(d.dot(az)) > hv.y + 0.35:
			continue
		var v: float = bo["v"]
		if b == Game.player:
			var st2: String = b.state
			if st2 == "pound" or st2 == "pound_land" or st2 == "dive" or st2 == "slide":
				v *= POUND_BOOST
				b.state = "normal"
			if "air_move" in b:
				b.air_move = "bounce"
			if "jump_chain" in b:
				b.jump_chain = 0
		var gp: Vector3 = wm.to_global(Vector3(lp.x, c.y + 0.12, lp.z))
		b.global_position = gp
		b.velocity.y = v
		prev_y[id] = c.y + 0.12
		bounces += 1
		Sfx.play_at("jump", gp, 0.05, 2.0)
		FxScript.dust(gp, 4, Color("fbf6ea"), 0.35)
		return


func _process(delta: float) -> void:
	t += delta
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or wm == null:
		return
	var eye: Vector3 = wm.to_local(cam.global_position)
	var cc: Vector3 = City.CC
	if Vector2(eye.x - cc.x, eye.z - cc.z).length() > 170.0:
		return
	for b in blades:
		(b as Node3D).rotation.z += delta * 1.3
	if flock:
		flock.rotation.y += delta * 0.7
		flock.position.y = pk.spots.get("loft", Vector3.ZERO).y + 4.0 + sin(t * 0.8) * 0.6
	# spin the rubies near the eye (cheap: <= ~200 instances)
	var sb := Basis(Vector3.UP, t * 2.2)
	for r in ruby_list:
		if r[4]:
			continue
		var rp: Vector3 = r[0]
		if absf(rp.x - eye.x) > 60.0 or absf(rp.z - eye.z) > 60.0:
			continue
		(ruby_mm[int(r[2])] as MultiMesh).set_instance_transform(int(r[3]), Transform3D(sb, rp + Vector3(0, sin(t * 3.0 + rp.x) * 0.12, 0)))
	if kite:
		var base: Vector3 = pk.kite_at
		kite.position = base + Vector3(sin(t * 0.7) * 2.5, sin(t * 1.3) * 1.2, cos(t * 0.5) * 1.5)
		kite.rotation = Vector3(sin(t * 1.1) * 0.15, sin(t * 0.4) * 0.3, sin(t * 0.9) * 0.25)
		var npc = folk.get("kite")
		if npc and is_instance_valid(npc) and kite_line:
			var hand: Vector3 = (npc as Node3D).position + Vector3(0, 1.3, 0)
			var tip: Vector3 = kite.position
			var dl := tip - hand
			kite_line.transform = Transform3D(Basis.looking_at(dl.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, dl.length())), (hand + tip) * 0.5)
