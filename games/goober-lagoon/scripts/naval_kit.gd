extends RefCounted
## Shared bits for the naval encounters (naval_encounters.gd):
##   SeaLoot - floating loot (rubies, arrows, bombs, hearts) in the "ship_loot"
##             group, so the Harpoon Reel (ship_upgrades.gd) can reel it in.
##             Sail over it (or wade into it) to collect.
##   Lob     - an enemy shell / cartoon bomb on a parabola, with a red ring
##             on the water where it'll land (the telegraph). Hurts Wren
##             through Game.damage (so the Ironbound Hull softens it).
##   poof()  - cartoon sinking puffs.

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const PropsScript = preload("res://scripts/props.gd")
const Ocean = preload("res://scripts/ocean.gd")


## Scatter a handful of loot around pos. kinds: Array of loot kinds
## ("ruby1" "ruby5" "ruby20" "arrows" "bombs" "heart").
static func scatter(pos: Vector3, kinds: Array, spread: float = 3.0) -> Array:
	var out: Array = []
	var i := 0
	for k in kinds:
		var a := float(i) / maxf(1.0, float(kinds.size())) * TAU + randf() * 0.6
		var l := SeaLoot.new()
		l.kind = str(k)
		Game.main.add_child(l)
		l.global_position = Vector3(pos.x, Ocean.height_at(pos.x, pos.z) + 0.3, pos.z)
		l.pop_vel = Vector3(cos(a) * spread, 5.5 + randf() * 2.0, sin(a) * spread)
		out.append(l)
		i += 1
	return out


## Random everyday loot for a small foe: some rubies, maybe ammo or a heart.
static func small_drop() -> Array:
	var ks: Array = ["ruby5", "ruby1", "ruby1"]
	if randf() < 0.5:
		ks.append("ruby5")
	if Game.has("bow") and Game.arrows < Game.max_arrows and randf() < 0.6:
		ks.append("arrows")
	if Game.has("bombs") and Game.bombs < Game.max_bombs and randf() < 0.4:
		ks.append("bombs")
	if Game.health < Game.max_gems * 2 and randf() < 0.6:
		ks.append("heart")
	return ks


static func poof(pos: Vector3, n: int = 6, size: float = 0.9) -> void:
	Fx.dust(pos, n, Color("f4efe6"), size)
	PropsScript.fx_burst(pos + Vector3(0, 0.5, 0), Color("fff7e0"), n + 2)


static func lob(from: Vector3, to: Vector3, flight: float, dmg: int, radius: float, look: String = "bomb") -> Node3D:
	var b := Lob.new()
	b.p0 = from
	b.p1 = Vector3(to.x, Game.WATER_Y, to.z)
	b.flight = flight
	b.dmg = dmg
	b.radius = radius
	b.look = look
	Game.main.add_child(b)
	b.global_position = from
	return b


## A red warning ring flat on the water (used by Lob and the galleon).
static func ring(r: float, c: Color = Color("ff3b4a")) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.82
	tm.outer_radius = r
	tm.rings = 24
	tm.ring_segments = 4
	m.mesh = tm
	var mat: StandardMaterial3D = Toon.flat(c).duplicate()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(c.r, c.g, c.b, 0.85)
	mat.no_depth_test = false
	m.material_override = mat
	m.scale = Vector3(1, 0.15, 1)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Is the player sailing (or swimming) close to p? Used for splash damage.
static func wren_near(p: Vector3, r: float) -> bool:
	var w = Game.player
	if w == null or not is_instance_valid(w):
		return false
	var wp: Vector3 = w.global_position
	if w.in_boat and Game.boat:
		wp = Game.boat.global_position
		r += 1.2   # Old Rudder is a big target
	return Vector2(wp.x - p.x, wp.z - p.z).length() < r and absf(wp.y - p.y) < 6.0


# ------------------------------------------------------------------ loot

class SeaLoot extends Node3D:
	var kind := "ruby1"
	var t := 0.0
	var life := 75.0
	var pop_vel := Vector3.ZERO
	var model: Node3D
	var got := false

	func _ready() -> void:
		add_to_group("ship_loot")
		model = Node3D.new()
		add_child(model)
		t = randf() * 4.0
		# a little cork float so it reads as "bobbing loot"
		Toon.cyl(model, 0.32, 0.36, 0.18, Color("e8d6a8"), Vector3(0, 0.05, 0), Vector3.ZERO, true, 10)
		match kind:
			"ruby1", "ruby5", "ruby20":
				var c := Color("4fe0b0") if kind == "ruby1" else (Color("4f9bff") if kind == "ruby5" else Color("ff4f6a"))
				var s := 0.55 if kind == "ruby20" else 0.42
				var m := Toon.add_mesh(model, Toon.prism_mesh(Vector3(s * 0.6, s, s * 0.3)), c, Vector3(0, 0.6, 0))
				m.material_override = Toon.mat(c, true, 0.7)
			"heart":
				for sx in [-1.0, 1.0]:
					Toon.ball(model, 0.2, Color("ff3b5c"), Vector3(0.13 * sx, 0.7, 0))
				Toon.add_mesh(model, Toon.cyl_mesh(0.3, 0.0, 0.4, 8), Color("ff3b5c"), Vector3(0, 0.48, 0))
			"bombs":
				for i in 2:
					Toon.ball(model, 0.2, Color("2b2f45"), Vector3(-0.15 + i * 0.3, 0.42, 0))
			"arrows":
				for i in 3:
					Toon.box(model, Vector3(0.05, 0.05, 0.8), Color("c49a63"), Vector3(-0.1 + i * 0.1, 0.5, 0))
				Toon.box(model, Vector3(0.36, 0.1, 0.1), Color("f28a1e"), Vector3(0, 0.5, 0.25))

	func _process(delta: float) -> void:
		t += delta
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		var gp := global_position
		var wy := Ocean.height_at(gp.x, gp.z) + 0.15
		if pop_vel.length() > 0.01:
			pop_vel.y -= 16.0 * delta
			gp += pop_vel * delta
			if gp.y <= wy and pop_vel.y < 0.0:
				gp.y = wy
				pop_vel = Vector3.ZERO
				Fx.splash(Vector3(gp.x, wy, gp.z))
			global_position = gp
		else:
			global_position.y = lerpf(gp.y, wy, 1.0 - exp(-8.0 * delta))
		model.rotation.y += delta * 1.8
		model.position.y = sin(t * 2.4) * 0.08
		if life < 8.0:
			model.visible = int(life * 6.0) % 2 == 0
		var p = Game.player
		if got or p == null or not is_instance_valid(p):
			return
		var r := 4.6 if p.in_boat else 1.6
		var at: Vector3 = Game.boat.global_position if p.in_boat and Game.boat else p.global_position
		if Vector2(at.x - gp.x, at.z - gp.z).length() < r and absf(at.y - gp.y) < 5.0:
			collect()

	## Harpoon / blast / sailing over it.
	func on_hit(_d: int, _f: Vector3, _h: String) -> void:
		collect()

	func collect() -> void:
		if got:
			return
		got = true
		match kind:
			"ruby1":
				Game.add_glass(1)
			"ruby5":
				Game.add_glass(5)
			"ruby20":
				Game.add_glass(20)
			"heart":
				Game.heal(2)
				Sfx.play("chest", 0.05, -8.0)
			"arrows":
				Game.add_arrows(5)
			"bombs":
				Game.bombs = mini(Game.max_bombs, Game.bombs + 3)
				Game.stats_changed.emit()
		Sfx.play("glass", 0.08, -2.0)
		PropsScript.fx_burst(global_position + Vector3(0, 0.6, 0), Color("fff2a8"), 6)
		queue_free()


# ------------------------------------------------------------------ enemy shells

class Lob extends Node3D:
	var p0 := Vector3.ZERO
	var p1 := Vector3.ZERO
	var flight := 1.5
	var dmg := 1
	var radius := 3.0
	var look := "bomb"
	var t := 0.0
	var mark: MeshInstance3D
	var model: Node3D
	var spark: MeshInstance3D

	func _ready() -> void:
		top_level = true
		model = Node3D.new()
		add_child(model)
		if look == "shell":
			Toon.ball(model, 0.34, Color("2b2f45"))
			Toon.ball(model, 0.1, Color.WHITE, Vector3(-0.12, 0.16, 0.14), Vector3.ONE, false)
		else:
			# a round purple Gloam bomb with a grinning fuse
			Toon.ball(model, 0.36, Color("5b3f86"))
			Toon.ball(model, 0.1, Color.WHITE, Vector3(-0.14, 0.16, 0.17), Vector3.ONE, false)
			Toon.cyl(model, 0.03, 0.03, 0.25, Color("c49a63"), Vector3(0, 0.45, 0), Vector3.ZERO, false)
			spark = Toon.ball(model, 0.11, Color("ffd23f"), Vector3(0, 0.6, 0), Vector3.ONE, false)
			spark.material_override = Toon.mat(Color("ffd23f"), false, 3.0)
		mark = load("res://scripts/naval_kit.gd").ring(radius)
		Game.main.add_child(mark)
		mark.top_level = true
		mark.global_position = p1 + Vector3(0, 0.25, 0)

	func _exit_tree() -> void:
		if mark and is_instance_valid(mark):
			mark.queue_free()

	func _process(delta: float) -> void:
		t += delta
		var k := clampf(t / flight, 0.0, 1.0)
		var h := 7.0 + p0.distance_to(p1) * 0.18
		var pos := p0.lerp(p1, k) + Vector3(0, sin(k * PI) * h, 0)
		pos.y = maxf(pos.y, p1.y)
		global_position = pos
		model.rotation.x += delta * 8.0
		if spark:
			spark.visible = int(t * 18.0) % 2 == 0
		if mark and is_instance_valid(mark):
			var wy := Ocean.height_at(p1.x, p1.z)
			mark.global_position = Vector3(p1.x, wy + 0.25, p1.z)
			var pulse := 1.0 + 0.12 * sin(t * 14.0)
			mark.scale = Vector3(pulse, 0.15, pulse)
		if k >= 1.0:
			_land()

	func _land() -> void:
		var at := Vector3(p1.x, Ocean.height_at(p1.x, p1.z), p1.z)
		Fx.splash(at, true)
		Fx.explosion(at + Vector3(0, 0.3, 0), radius * 0.7)
		Sfx.play_at("explosion", at, 0.1, -6.0)
		if load("res://scripts/naval_kit.gd").wren_near(at, radius) and Game.can_act():
			Game.damage(dmg, at)
			Game.rumble(0.5, 0.7, 0.25)
		queue_free()
