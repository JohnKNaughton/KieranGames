extends Node3D
## Fall Dudes' silly weapons: foam mallet, pool noodle, plunger popper and the
## boing glove. They wait on racks; walk into one to pick it up. Attack swings
## / fires it, grab throws it. Only ever knockback: nobody takes damage. A
## thrown or dropped one goes back to its rack by itself.

const Map = preload("res://scripts/falldudes_map.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")
const Snd = preload("res://scripts/falldudes_sfx.gd")

const KINDS := {
	"mallet": {"cd": 0.55, "name": "Foam Mallet"},
	"noodle": {"cd": 0.45, "name": "Pool Noodle"},
	"plunger": {"cd": 0.9, "name": "Plunger Popper"},
	"glove": {"cd": 1.0, "name": "Boing Glove"},
}
const PICK_R := 1.4
const BACK_T := 5.0                 # s on the floor before it pops back to its rack

class Item:
	var kind := ""
	var rack := Vector3.ZERO
	var state := "rack"             # rack | held | fly | down
	var holder = null               # the Who holding it
	var thrower = null
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var t := 0.0
	var spin := 0.0
	var swing := 0.0                # 0..1 animation after a use
	var node: Node3D = null

class Shot:
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var from = null
	var t := 0.0
	var node: Node3D = null


var isle                            # falldudes_island.gd
var items: Array = []
var shots: Array = []
var hits := 0                       # (tests) anyone knocked by a weapon
var _meshes := {}
var _cd := {}                       # Who -> s until they can use again


func setup(island) -> void:
	isle = island
	name = "Weapons"
	for r in isle.map.racks:
		var it := Item.new()
		it.kind = r["kind"]
		it.rack = (r["p"] as Vector3) + Vector3(0, 1.05, 0)
		it.p = it.rack
		it.node = Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(it.kind)
		mi.material_override = GM.vmat(true)
		it.node.add_child(mi)
		add_child(it.node)
		it.node.position = it.p
		items.append(it)
		# the rack itself: a little stand
		var st := GM.begin()
		GM.add(st, Toon.cyl_mesh(0.5, 0.65, 0.3, 14), GM.xf(Vector3(0, 0.15, 0)), Color("4a4e69"))
		GM.add(st, Toon.cyl_mesh(0.08, 0.08, 0.7, 8), GM.xf(Vector3(0, 0.6, 0)), Color("fff6e0"))
		GM.place(self, GM.commit(st), r["p"], 0.0, true, 90.0)


## Somebody's done with it (left the island, recovered from the sea): home.
func drop_of(w) -> void:
	for it in items:
		if it.holder == w:
			_home(it)


func held_by(w):
	for it in items:
		if it.holder == w:
			return it
	return null


func _home(it) -> void:
	if it.holder != null:
		it.holder.d.weapon = null
	it.holder = null
	it.thrower = null
	it.state = "rack"
	it.p = it.rack
	it.v = Vector3.ZERO


func tick(dt: float) -> void:
	for w in _cd.keys():
		_cd[w] = maxf(0.0, float(_cd[w]) - dt)
	for it in items:
		it.swing = maxf(0.0, it.swing - dt * 3.0)
		match it.state:
			"rack":
				for w in isle.whos:
					var d = w.d
					if d.weapon == null and d.state == "run" and w.kind != "resident" and d.p.distance_to(it.rack - Vector3(0, 1.05, 0)) < PICK_R:
						it.state = "held"
						it.holder = w
						d.weapon = it
						Snd.play("pop", -9.0)
						isle.say(w, KINDS[it.kind]["name"] + "!")
						break
				# residents take one now and then
				for w in isle.whos:
					if w.kind == "resident" and w.d.weapon == null and w.d.state == "run" and w.d.p.distance_to(it.rack - Vector3(0, 1.05, 0)) < PICK_R and randf() < 0.01:
						it.state = "held"
						it.holder = w
						w.d.weapon = it
			"held":
				if it.holder == null or not is_instance_valid(it.holder.node) or it.holder.d.weapon != it:
					_home(it)
			"fly":
				it.t += dt
				it.v.y -= 22.0 * dt
				it.p += it.v * dt
				it.spin += dt * 14.0
				for w in isle.whos:
					if w == it.thrower and it.t < 0.4:
						continue
					if w.d.p.distance_to(it.p - Vector3(0, 0.8, 0)) < 1.1:
						_knock(w, it.v.normalized() * 8.0 + Vector3(0, 5.0, 0), it.thrower, "thwop")
						it.v = -it.v * 0.3
						it.state = "down"
						it.t = 0.0
						break
				if it.p.y < Map.ground(it.p.x, it.p.z) + 0.3 or it.t > 3.0 or isle.map.floor_at(it.p.x, it.p.z, it.p.y, it.p.y - 0.4)[0] > -INF:
					it.state = "down"
					it.t = 0.0
			"down":
				it.t += dt
				if it.t > BACK_T:
					_home(it)
					Snd.play("puff", -14.0)
	for s in shots.duplicate():
		s.t += dt
		s.v.y -= 6.0 * dt
		s.p += s.v * dt
		var done: bool = s.t > 1.0
		for w in isle.whos:
			if w == s.from:
				continue
			if w.d.p.distance_to(s.p - Vector3(0, 0.9, 0)) < 1.2:
				# the plunger sticks and yanks them toward whoever fired it
				var back: Vector3 = (s.from.d.p - w.d.p)
				back.y = 0.0
				_knock(w, back.normalized() * 12.0 + Vector3(0, 6.0, 0), s.from, "thwop")
				done = true
				break
		if done or isle.map.floor_at(s.p.x, s.p.z, s.p.y, s.p.y - 0.3)[0] > -INF:
			shots.erase(s)
			if is_instance_valid(s.node):
				s.node.queue_free()


## Attack with whatever w holds. True if it did something.
func use(w) -> bool:
	var it = held_by(w)
	if it == null or float(_cd.get(w, 0.0)) > 0.0:
		return false
	_cd[w] = KINDS[it.kind]["cd"]
	it.swing = 1.0
	var d = w.d
	var f: Vector3 = d.face
	match it.kind:
		"mallet":
			Snd.play("squeak", -6.0)
			_arc(w, 2.6, 0.35, f * 11.0 + Vector3(0, 6.5, 0), "bonk")
		"noodle":
			Snd.play("whoosh", -6.0)
			_arc(w, 3.5, -0.4, f * 8.0 + Vector3(0, 4.5, 0), "squeak")
		"glove":
			Snd.play("zip", -6.0)
			for o in isle.whos:
				if o == w:
					continue
				var q: Vector3 = o.d.p - d.p
				var along := q.dot(f)
				if along > 0.0 and along < 4.8 and (q - f * along).length() < 1.3 and absf(q.y) < 1.6:
					_knock(o, f * 16.0 + Vector3(0, 7.5, 0), w, "punch")
		"plunger":
			Snd.play("thwop", -7.0)
			var s := Shot.new()
			s.p = d.p + Vector3(0, 1.1, 0) + f * 0.9
			s.v = f * 30.0 + Vector3(0, 2.0, 0)
			s.from = w
			s.node = Node3D.new()
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh("dart")
			mi.material_override = GM.vmat(true)
			s.node.add_child(mi)
			add_child(s.node)
			s.node.position = s.p
			shots.append(s)
	return true


## Throw it (grab button while holding one).
func throw(w) -> bool:
	var it = held_by(w)
	if it == null:
		return false
	var d = w.d
	d.weapon = null
	it.holder = null
	it.thrower = w
	it.state = "fly"
	it.t = 0.0
	it.p = d.p + Vector3(0, 1.3, 0) + d.face * 0.6
	it.v = d.face * 17.0 + Vector3(0, 5.0, 0) + Vector3(d.v.x, 0, d.v.z) * 0.5
	Snd.play("whoosh", -8.0)
	return true


## Everyone within `reach` in front (cos > min_dot) gets knocked.
func _arc(w, reach: float, min_dot: float, k: Vector3, snd: String) -> void:
	var d = w.d
	for o in isle.whos:
		if o == w:
			continue
		var q: Vector3 = o.d.p - d.p
		if absf(q.y) > 1.8:
			continue
		q.y = 0.0
		if q.length() < reach and (q.length() < 0.4 or q.normalized().dot(d.face) > min_dot):
			var dir: Vector3 = q.normalized() if q.length() > 0.3 else d.face
			_knock(o, dir * Vector2(k.x, k.z).length() + Vector3(0, k.y, 0), w, snd)


func _knock(o, k: Vector3, by, snd: String) -> void:
	hits += 1
	o.d.immune = 0.0 if o.d.state == "run" else o.d.immune
	o.d.flop(k, 0.6)
	isle.bonked(o, by)
	Snd.play(snd, -7.0)


# ====================================================================== drawing

func _process(_delta: float) -> void:
	if isle == null or not isle.awake:
		return
	for it in items:
		var n: Node3D = it.node
		match it.state:
			"rack":
				n.position = it.rack + Vector3(0, sin(Time.get_ticks_msec() * 0.003 + it.rack.x) * 0.12, 0)
				n.rotation = Vector3(0, Time.get_ticks_msec() * 0.0015, 0)
			"held":
				var hand = isle.hand_xf(it.holder)
				var sw: float = it.swing
				var ang := -1.9 * sin(sw * PI) if it.kind == "mallet" or it.kind == "noodle" else 0.0
				var ext := 1.0 + 1.6 * sin(sw * PI) if it.kind == "glove" else 1.0
				n.transform = hand * Transform3D(Basis(Vector3.RIGHT, ang - 0.4), Vector3.ZERO) * Transform3D(Basis.from_scale(Vector3(1, 1, ext)), Vector3.ZERO)
			_:
				n.position = it.p
				n.rotation = Vector3(it.spin, it.spin * 0.3, 0)
	for s in shots:
		if is_instance_valid(s.node):
			s.node.position = s.p
			s.node.look_at(s.p + s.v + Vector3(0, 0.001, 0), Vector3.UP, true)


## Each weapon points along +Z from the hand.
func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var b := GM.begin()
	match kind:
		"mallet":
			GM.add(b, Toon.cyl_mesh(0.06, 0.06, 1.1, 8), GM.xf(Vector3(0, 0, 0.5), Vector3(90, 0, 0)), Color("fff6e0"))
			GM.add(b, Toon.cyl_mesh(0.36, 0.36, 0.8, 14), GM.xf(Vector3(0, 0, 1.15)), Color("ff6b6b"))
			GM.add(b, Toon.cyl_mesh(0.38, 0.38, 0.12, 14), GM.xf(Vector3(0, 0.36, 1.15)), Color("ffd23f"))
			GM.add(b, Toon.cyl_mesh(0.38, 0.38, 0.12, 14), GM.xf(Vector3(0, -0.36, 1.15)), Color("ffd23f"))
		"noodle":
			GM.add(b, Toon.cyl_mesh(0.13, 0.13, 2.6, 10), GM.xf(Vector3(0, 0, 1.25), Vector3(90, 0, 0)), Color("2ec4b6"))
			for k in 5:
				GM.add(b, Toon.cyl_mesh(0.135, 0.135, 0.1, 10), GM.xf(Vector3(0, 0, 0.2 + k * 0.5), Vector3(90, 0, 0)), Color("fff6e0"))
		"plunger":
			GM.add(b, Toon.box_mesh(Vector3(0.22, 0.3, 0.7)), GM.xf(Vector3(0, 0, 0.3)), Color("9b5de5"))
			GM.add(b, Toon.cyl_mesh(0.12, 0.12, 0.5, 10), GM.xf(Vector3(0, 0.05, 0.85), Vector3(90, 0, 0)), Color("fff6e0"))
			GM.add(b, Toon.cyl_mesh(0.22, 0.08, 0.18, 12), GM.xf(Vector3(0, 0.05, 1.15), Vector3(90, 0, 0)), Color("ff3b5c"))
			GM.add(b, Toon.box_mesh(Vector3(0.1, 0.25, 0.12)), GM.xf(Vector3(0, -0.22, 0.15)), Color("4a4e69"))
		"glove":
			GM.add(b, Toon.cyl_mesh(0.1, 0.1, 0.6, 8), GM.xf(Vector3(0, 0, 0.3), Vector3(90, 0, 0)), Color("c0c4d6"))
			GM.add(b, Toon.sphere_mesh(0.34, 0.6, 14, 8), GM.xf(Vector3(0, 0, 0.85), Vector3.ZERO, Vector3(1, 0.95, 1.1)), Color("ff3b5c"))
			GM.add(b, Toon.sphere_mesh(0.14, 0.26, 10, 6), GM.xf(Vector3(0.3, 0.05, 0.72)), Color("ff3b5c"))
			GM.add(b, Toon.cyl_mesh(0.28, 0.28, 0.14, 12), GM.xf(Vector3(0, 0, 0.55), Vector3(90, 0, 0)), Color("fff6e0"))
		"dart":
			GM.add(b, Toon.cyl_mesh(0.05, 0.05, 0.6, 8), GM.xf(Vector3(0, 0, -0.3), Vector3(90, 0, 0)), Color("fff6e0"))
			GM.add(b, Toon.cyl_mesh(0.22, 0.08, 0.2, 12), GM.xf(Vector3(0, 0, 0.05), Vector3(90, 0, 0)), Color("ff3b5c"))
	_meshes[kind] = GM.commit(b)
	return _meshes[kind]
