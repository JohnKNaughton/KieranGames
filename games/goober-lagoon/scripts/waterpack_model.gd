extends RefCounted
## Spout's look: Pell's home-made water-pump backpack. A chubby teal barrel
## with brass hoops, a porthole on the back where you can SEE the water level
## (and two nervous eyes peeking out above it), a pressure dial, a pump
## plunger on top, a hose curling over Wren's right shoulder to the spray
## head, and two swivelling jet pods underneath.
##
## Node contract (waterpack.gd animates these; all optional):
##   SpoutModel          origin = tank centre; back/face on -Z, straps on +Z
##     Eyes              blink via scale.y
##     Bulb              little warning lamp (blinks when low)
##     Nozzle            spray head; its origin = the tip, pointing +Z
##       Tip             coloured nozzle cap (material_override per nozzle)
##     Water             porthole water; set_fill(model, 0..1)
##     Dial/Needle       pressure needle, rotation.y 0.15*PI (empty) .. 0.85*PI
##     Plunger           pump handle, position.y bobs while pumping
##     JetL / JetR       jet pods (tip at local (0, -0.13, 0) pointing -Y);
##                       rotation.x = PI/2 swings them to point backwards

const CM = preload("res://scripts/char_models.gd")
const Toon = preload("res://scripts/toon.gd")

const TEAL := Color("3fb8b0")
const TEAL_D := Color("2a7f86")
const BRASS := Color("d9a84a")
const BRASS_D := Color("a8792c")
const STRAP := Color("6b4423")
const GLASS := Color("1b2a44")
const WATER := Color("5fd3ff")
const RED := Color("e0453a")
const CREAM := Color("f4efe2")

## Nozzle colours (the HUD chip uses the same ones).
const TIP_COLORS := {"spray": Color("5fd3ff"), "hover": Color("7be07b"), "rocket": Color("ff7a4a"), "turbo": Color("ffd23f")}

## Where the water comes out (pack space): the spray head's tip, and the jet
## pods' pivots (+-JET_X, JET_Y) with their tips JET_TIP further down.
const NOZZLE_AT := Vector3(0.17, 0.33, 0.3)
const JET_X := 0.11
const JET_Y := -0.2
const JET_TIP := 0.13


static func build(root: Node3D) -> Node3D:
	var m := Node3D.new()
	m.name = "SpoutModel"
	root.add_child(m)
	var b := CM.GM.begin()
	# --- barrel: chubby cylinder with domed lid and a darker belly
	CM.cyl(b, 0.2, 0.215, 0.32, TEAL, Vector3.ZERO, Vector3.ZERO, 16)
	CM.ball(b, 0.2, TEAL, Vector3(0, 0.16, 0), Vector3(1, 0.5, 1))
	CM.ball(b, 0.215, TEAL_D, Vector3(0, -0.16, 0), Vector3(1, 0.38, 1))
	for y in [-0.115, 0.125]:
		CM.torus(b, 0.2, 0.238, BRASS, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 0.55, 1))
	# rivets on the hoops (tinkerer charm)
	for k in 6:
		var a := -PI * 0.5 + (k - 2.5) * 0.42
		CM.ball(b, 0.016, BRASS_D, Vector3(cos(a) * 0.232, 0.125, sin(a) * 0.232), Vector3.ONE, Vector3.ZERO, 6)
	# --- back porthole: brass ring round a dark window (water shows inside)
	var fc := Vector3(0, -0.035, -0.2)
	CM.torus(b, 0.085, 0.115, BRASS, fc + Vector3(0, 0, -0.012), Vector3(90, 0, 0), Vector3(1, 0.7, 1))
	# --- shoulder straps + a little buckle (towards Wren, +Z)
	for sx in [-1.0, 1.0]:
		CM.box(b, Vector3(0.055, 0.38, 0.03), STRAP, Vector3(0.115 * sx, 0.02, 0.215))
		CM.box(b, Vector3(0.07, 0.05, 0.035), BRASS, Vector3(0.115 * sx, -0.08, 0.23))
	# --- valve wheel on the left side
	CM.torus(b, 0.035, 0.055, RED, Vector3(-0.235, 0.02, 0), Vector3(0, 0, 90))
	CM.cyl(b, 0.012, 0.012, 0.05, BRASS, Vector3(-0.22, 0.02, 0), Vector3(0, 0, 90), 6)
	# --- pressure dial housing on the upper left of the back
	var dc := Vector3(-0.11, 0.16, -0.13)
	CM.cyl(b, 0.06, 0.06, 0.035, BRASS, dc, Vector3(-60, 0, 0), 14)
	# --- pump barrel on top (the plunger slides in it)
	CM.cyl(b, 0.035, 0.04, 0.09, BRASS, Vector3(0.06, 0.25, 0.02), Vector3.ZERO, 10)
	# --- hose: a fat curl from the right hip up over the shoulder
	var hose := [Vector3(0.2, -0.02, -0.02), Vector3(0.25, 0.1, 0.0), Vector3(0.24, 0.22, 0.03), Vector3(0.19, 0.31, 0.06)]
	for i in hose.size() - 1:
		var a0: Vector3 = hose[i]
		var a1: Vector3 = hose[i + 1]
		var mid := (a0 + a1) * 0.5
		var d := a1 - a0
		var bs := Basis.looking_at(d.normalized(), Vector3.FORWARD if absf(d.normalized().y) > 0.9 else Vector3.UP)
		var rot := (bs * Basis(Vector3.RIGHT, PI * 0.5)).get_euler() * (180.0 / PI)
		CM.cyl(b, 0.03, 0.03, d.length() + 0.03, Color("2d3a6a"), mid, rot, 8)
	for hp in hose:
		CM.ball(b, 0.034, Color("2d3a6a"), hp, Vector3.ONE, Vector3.ZERO, 8)
	# jet pod mounts
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.05, BRASS_D, Vector3(0.11 * sx, -0.2, 0), Vector3(1, 0.7, 1), Vector3.ZERO, 8)
	CM.commit(m, b)

	# --- flat details: window glass, dial face, face
	var fb := CM.GM.begin()
	var nz := Vector3(0, 0, -1)
	CM.dot(fb, fc, nz, 0.09, 0.09, GLASS, 0.0)
	var dn := Basis.from_euler(Vector3(deg_to_rad(-60), 0, 0)) * Vector3(0, 1, 0)
	CM.dot(fb, dc, dn, 0.048, 0.048, CREAM, 0.016)
	for k in 5:
		var a := PI * (0.15 + k * 0.175)
		var tick := Vector3(cos(a) * 0.036, 0, -sin(a) * 0.036)
		CM.dot(fb, dc + Basis.from_euler(Vector3(deg_to_rad(-60), 0, 0)) * Vector3(tick.x, 0, tick.z), dn, 0.006, 0.006, RED if k == 4 else CM.INK, 0.02)
	CM.commit(m, fb, "flat")

	# water inside the porthole: a disc whose shader cuts it off flat at the
	# fill level (with a little slosh), so you can see how full Spout is
	var wmi := MeshInstance3D.new()
	wmi.name = "Water"
	wmi.mesh = Toon.cyl_mesh(0.086, 0.086, 0.004, 18)
	wmi.rotation_degrees.x = 90
	wmi.position = fc + Vector3(0, 0, 0.002)
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wmi.material_override = water_mat()
	m.add_child(wmi)

	# eyes peeking out of the porthole's top half
	var en := Node3D.new()
	en.name = "Eyes"
	en.position = fc + Vector3(0, 0.035, -0.008)
	m.add_child(en)
	var eb := CM.GM.begin()
	for sx in [-1.0, 1.0]:
		CM.eye(eb, Vector3(sx * 0.036, 0, 0), nz, 0.024, 0.03, Color("37c8f0"), -sx, false, Vector2(0, 0.3))
	var emi := CM.commit(en, eb, "flat")
	emi.translate(Vector3(0, 0, -0.004))

	# pressure needle: sweeps the dial (rotation.y: 0.15*PI empty .. 0.85*PI full)
	var dial := Node3D.new()
	dial.name = "Dial"
	dial.position = dc + dn * 0.03
	dial.basis = Basis.from_euler(Vector3(deg_to_rad(-60), 0, 0))
	m.add_child(dial)
	var nd := Node3D.new()
	nd.name = "Needle"
	nd.rotation.y = PI * 0.85
	dial.add_child(nd)
	var ndb := CM.GM.begin()
	CM.box(ndb, Vector3(0.04, 0.004, 0.007), RED, Vector3(0.018, 0, 0))
	CM.commit(nd, ndb, "flat")

	# warning lamp on the dial
	var bulb := MeshInstance3D.new()
	bulb.name = "Bulb"
	bulb.mesh = Toon.sphere_mesh(0.022, -1.0, 8, 4)
	bulb.material_override = Toon.mat(RED, false, 1.4)
	bulb.position = dc + Vector3(0, 0.05, 0.02)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(bulb)

	# pump plunger: rod + T-handle with red grips
	var pl := Node3D.new()
	pl.name = "Plunger"
	pl.position = Vector3(0.06, 0.29, 0.02)
	m.add_child(pl)
	var pb := CM.GM.begin()
	CM.cyl(pb, 0.012, 0.012, 0.1, BRASS_D, Vector3(0, 0.04, 0), Vector3.ZERO, 6)
	CM.cyl(pb, 0.016, 0.016, 0.13, RED, Vector3(0, 0.09, 0), Vector3(0, 0, 90), 8)
	CM.commit(pl, pb)

	# spray head over the right shoulder (origin = tip, pointing +Z)
	var noz := Node3D.new()
	noz.name = "Nozzle"
	noz.position = NOZZLE_AT
	m.add_child(noz)
	var nb := CM.GM.begin()
	CM.cyl(nb, 0.032, 0.045, 0.2, BRASS, Vector3(0, 0, -0.14), Vector3(90, 0, 0), 10)
	CM.torus(nb, 0.03, 0.05, BRASS_D, Vector3(0, 0, -0.22), Vector3(90, 0, 0))
	CM.commit(noz, nb)
	var tip := MeshInstance3D.new()
	tip.name = "Tip"
	tip.mesh = Toon.cyl_mesh(0.026, 0.036, 0.06, 10)
	tip.rotation_degrees.x = 90
	tip.position = Vector3(0, 0, -0.02)
	tip.material_override = Toon.mat(TIP_COLORS["spray"], false)
	noz.add_child(tip)

	# swivelling jet pods
	for sx in [-1.0, 1.0]:
		var j := Node3D.new()
		j.name = "JetL" if sx < 0.0 else "JetR"
		j.position = Vector3(JET_X * sx, JET_Y, 0)
		m.add_child(j)
		var jb := CM.GM.begin()
		CM.cyl(jb, 0.034, 0.05, 0.1, BRASS, Vector3(0, -0.06, 0), Vector3.ZERO, 10)
		CM.torus(jb, 0.045, 0.062, TEAL_D, Vector3(0, -0.11, 0))
		CM.commit(j, jb)
	return m


static var _light := {}          # the pack merged into 3 shared meshes (build_light)

## The same pack for co-op helpers, merged so eight of them stay cheap: 3
## meshes shared by every helper (body, flat details, jet pods). The water
## window shows full (their tank is bottomless) and nothing animates except
## `Jets`, the pod pair: rotation.x = PI/2 swings both to point backwards.
static func build_light(root: Node3D) -> Node3D:
	if _light.is_empty():
		var src := Node3D.new()
		build(src)
		var bk := {"body": CM.GM.begin(), "flat": CM.GM.begin(), "jets": CM.GM.begin()}
		_merge(src, Transform3D.IDENTITY, "body", bk)
		src.free()
		for k in bk:
			_light[k] = CM.GM.commit(bk[k])
	var m := Node3D.new()
	m.name = "SpoutModel"
	root.add_child(m)
	CM.place(m, _light["body"], "body", "Body")
	CM.place(m, _light["flat"], "flat", "Flat")
	var jets := Node3D.new()
	jets.name = "Jets"
	jets.position = Vector3(0, JET_Y, 0)
	m.add_child(jets)
	CM.place(jets, _light["jets"], "body")
	return m


## Fold every mesh under `n` into the builders `bk` (pods relative to their pivot).
static func _merge(n: Node3D, xf: Transform3D, kind: String, bk: Dictionary) -> void:
	var mi := n as MeshInstance3D
	if mi != null:
		var k := kind
		if mi.material_override == CM.fmat() or mi.name == &"Water" or mi.name == &"Bulb":
			k = "flat"
		if mi.mesh is PrimitiveMesh:
			var col: Color = WATER if mi.name == &"Water" else (RED if mi.name == &"Bulb" else TIP_COLORS["spray"])
			CM.GM.add(bk[k], mi.mesh, xf, col)
		else:
			# a baked part: keep its vertex colours
			var arr: Array = CM.GM.arrays(mi.mesh)
			var v0: int = (bk[k]["v"] as PackedVector3Array).size()
			CM.GM.add(bk[k], mi.mesh, xf, Color.WHITE)
			var cols: PackedColorArray = bk[k]["c"]
			var own: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			for i in own.size():
				cols[v0 + i] = own[i]
			bk[k]["c"] = cols
	for ch in n.get_children():
		var c3 := ch as Node3D
		if c3 == null:
			continue
		if c3.name == &"JetL" or c3.name == &"JetR":
			_merge(c3, Transform3D(Basis(), c3.position - Vector3(0, JET_Y, 0)), "jets", bk)
		else:
			_merge(c3, xf * c3.transform, kind, bk)


## Paint the nozzle tip for the current nozzle.
static func set_tip(model: Node3D, nozzle: String) -> void:
	var t := model.get_node_or_null("SpoutModel/Nozzle/Tip") as MeshInstance3D
	if t == null:
		return
	t.material_override = Toon.mat(TIP_COLORS.get(nozzle, TIP_COLORS["spray"]), false)


static var _wmat: ShaderMaterial

## Shared water-window material (per-model fill goes through instance uniforms).
static func water_mat() -> ShaderMaterial:
	if _wmat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform float fill = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	// the disc lies in its local XZ plane; local -Z is up once it's turned to face back
	float h = -lp.z / 0.086;
	float lvl = mix(-1.05, 1.0, clamp(fill, 0.0, 1.0)) + sin(lp.x * 70.0 + TIME * 5.0) * 0.06 * step(0.02, fill);
	if (h > lvl) { discard; }
	vec3 c = vec3(0.37, 0.83, 1.0);
	if (h > lvl - 0.14) { c = vec3(0.8, 0.96, 1.0); }
	ALBEDO = c;
}
"""
		_wmat = ShaderMaterial.new()
		_wmat.shader = sh
	return _wmat


## Water window level 0..1 (cheap: an instance uniform, no material copies).
static func set_fill(model: Node3D, k: float) -> void:
	var w := model.get_node_or_null("SpoutModel/Water") as GeometryInstance3D
	if w != null:
		w.set_instance_shader_parameter("fill", k)
