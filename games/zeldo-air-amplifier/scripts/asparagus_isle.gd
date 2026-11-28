extends Node3D
## The asparagus islet off Veggie Survival Island (same cell, 0,2): a tiny,
## manicured, frightfully posh lawn. Stuck-up asparagus people (who do NOT
## hop: they glide, noses in the air), their prim children copying them a
## beat late, a tea table, a croquet lawn whose ball never goes through the
## hoop, topiary and a butler who'll pour Wren a restoring cup of tea.
## Added by veggie_island.gd as its own world root (so perf_cull treats it
## as a separate island).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const PropsScript = preload("res://scripts/props.gd")
const Folk = preload("res://scripts/veggie_folk.gd")

## PLACEHOLDER NAME (logged in WRITING_NEEDED.md)
const ISLET_NAME := "Spearington Isle"
const G := 2.0
const R := 26.0
const LAWN := Color("6cbf4a")
const HEDGE := Color("3f8f3a")

var world
var folk: Array = []
var butler
var seen := -100.0


func gh(x: float, z: float) -> float:
	return G if Vector2(x, z).length() < R - 3.0 else G * clampf((R + 4.0 - Vector2(x, z).length()) / 7.0, 0.0, 1.0)


func build(w) -> void:
	world = w
	Toon.lumpy_land(self, R + 7.0, R, -5.0, 1.0, Color("f2dc9b"), 5150)
	Toon.lumpy_land(self, R - 2.0, R - 4.0, 1.0, G, LAWN, 5150)
	# striped lawn (very important to them)
	for k in 5:
		Toon.box(self, Vector3(3.2, 0.04, 26.0 - absf(k - 2) * 5.0), LAWN.lightened(0.1), Vector3(-8.0 + k * 6.4, G + 0.02, 0), Vector3.ZERO, false)
	# the manor (small. They call it "the cottage". It is not a cottage.)
	Toon.house(self, Vector3(0, G, -13.0), 9.0, 6.0, 5.0, Color("f4ecdc"), Color("6a5a8e"), 0.0)
	_solid(Vector3(0, G + 2.5, -13.0), Vector3(9.2, 5.0, 6.2))
	for sx in [-1.0, 1.0]:
		Toon.cyl(self, 0.25, 0.25, 4.0, Color("fbf7ee"), Vector3(3.0 * sx, G + 2.0, -9.6))
	# topiary: balls and spirals of hedge
	for p in [Vector3(-14, 0, -8), Vector3(14, 0, -8), Vector3(-17, 0, 6), Vector3(17, 0, 6), Vector3(-8, 0, 16), Vector3(8, 0, 16)]:
		Toon.cyl(self, 0.18, 0.2, 1.2, Color("7a5432"), p + Vector3(0, G + 0.6, 0))
		_ball(self, 1.2, HEDGE, p + Vector3(0, G + 1.9, 0))
		_ball(self, 0.7, HEDGE, p + Vector3(0, G + 3.3, 0))
		_solid(p + Vector3(0, G + 1.5, 0), Vector3(1.6, 3.0, 1.6))
	# tea table + parasol
	var tc := Vector3(-7, G, 2)
	Toon.cyl(self, 1.3, 1.3, 0.08, Color("fbf7ee"), tc + Vector3(0, 1.0, 0))
	Toon.cyl(self, 0.08, 0.12, 1.0, Color("e8e0d0"), tc + Vector3(0, 0.5, 0))
	Toon.cyl(self, 0.05, 0.05, 2.8, Color("e8e0d0"), tc + Vector3(0, 1.4, 0))
	Toon.cyl(self, 0.0, 2.2, 0.7, Color("ff9ec4"), tc + Vector3(0, 2.9, 0))
	Toon.cyl(self, 0.2, 0.15, 0.25, Color("fbf7ee"), tc + Vector3(0.3, 1.17, 0.2), Vector3.ZERO, true, 10)
	Toon.cyl(self, 0.35, 0.32, 0.12, Color("f2c6d0"), tc + Vector3(-0.4, 1.1, -0.3), Vector3.ZERO, true, 12)
	_solid(tc + Vector3(0, 0.55, 0), Vector3(2.4, 1.1, 2.4))
	# kettle stand by the manor (the butler's base)
	Toon.box(self, Vector3(1.2, 1.0, 0.8), Color("8a5a2b"), Vector3(4.5, G + 0.5, -8.6))
	_ball(self, 0.32, Color("c9c3d6"), Vector3(4.5, G + 1.25, -8.6), Vector3(1, 0.8, 1))
	# croquet lawn hoops
	var hoops := [Vector3(6, 0, 4), Vector3(12, 0, 9), Vector3(5, 0, 12), Vector3(10, 0, -1)]
	for h in hoops:
		for sx in [-1.0, 1.0]:
			Toon.cyl(self, 0.03, 0.03, 0.6, Color("f4efe2"), h + Vector3(0.25 * sx, G + 0.3, 0), Vector3.ZERO, false, 4)
		Toon.box(self, Vector3(0.56, 0.05, 0.05), Color("f4efe2"), h + Vector3(0, G + 0.6, 0), Vector3.ZERO, false)
	Toon.cyl(self, 0.05, 0.05, 1.0, Color("e0453a"), Vector3(8, G + 0.5, 6.5), Vector3.ZERO, true, 6)
	# little pier
	for k in 5:
		Toon.box(self, Vector3(2.4, 0.22, 1.4), Color("b98a52") if k % 2 == 0 else Color("a8743f"), Vector3(18.0 + k * 1.45, 1.3, 14.0), Vector3(0, -40, 0))
	_solid(Vector3(21.0, 1.2, 11.7), Vector3(2.4, 0.3, 7.5), -40.0)
	PropsScript.signpost(self, Vector3(14, G, 14), "Very Posh Sign", ["SPEARINGTON ISLE. Private. Exclusive. Asparagus only.", "(Smaller, underneath:) Commoners may look. Briefly. From a distance. With their mouths closed."], 220)
	GM.bake(self)
	_folk(hoops, tc)


func _solid(pos: Vector3, size: Vector3, rot_y_deg: float = 0.0) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	b.position = pos
	b.rotation_degrees.y = rot_y_deg
	add_child(b)


func _spawn(nm: String, role: String, pos: Vector3, o: Dictionary = {}):
	var f = Folk.new()
	f.kind = "asparagus"
	f.npc_name = nm
	f.role = role
	f.isle = self
	f.position = Vector3(pos.x, G, pos.z)
	f.pts = o.get("pts", [])
	f.acc = o.get("acc", "")
	f.acc_col = o.get("acc_col", Color("6a5a8e"))
	f.lines = o.get("lines", [])
	f.mood = o.get("mood", "flat")
	f.yaw0 = o.get("yaw", 0.0)
	f.scale_k = o.get("scale", 1.0)
	if o.has("leader"):
		f.leader = o["leader"]
	if o.has("tint"):
		f.tint = o["tint"]
	add_child(f)
	folk.append(f)
	return f


func _folk(hoops: Array, tc: Vector3) -> void:
	var lord = _spawn("Lord Fitzsprig", "promenade", Vector3(-12, 0, 10), {"acc": "monocle", "pts": [Vector3(-12, 0, 10), Vector3(-2, 0, 16), Vector3(12, 0, 16), Vector3(16, 0, 0), Vector3(-4, 0, -6), Vector3(-16, 0, -2)], "lines": [
		"Ah. A visitor. From the... *sniff* ...MAIN island. How quaint.",
		"We don't HOP here. Hopping is for root vegetables.",
		"Those tribes over there 'survive'. We THRIVE. The difference is mostly doilies.",
		"Spearington Isle has been in the family for generations. Seven of them. We grow quickly.",
	]})
	_spawn("Little Lord Nib", "mimic", Vector3(-11, 0, 9), {"leader": lord, "acc": "monocle", "scale": 0.62, "lines": [
		"Ah. A visitor. How... quaint. *sniff* (He peeks at his father to check he did it right.)",
		"We don't HOP. Hopping is for... um. Father, what IS hopping for?",
		"When I grow up I shall be EVEN TALLER and even more disappointed in everyone.",
	]})
	var lady = _spawn("Lady Tippington", "tea", tc + Vector3(-1.9, 0, 0.6), {"acc": "tophat", "acc_col": Color("ff9ec4"), "yaw": PI * 0.5 - 0.3, "lines": [
		"Tea? It's Earl Grey. The Earl is a personal friend.",
		"One lump or two? Of SUGAR, darling. We're not savages.",
		"The Pod Tribe once sent us an invitation to their 'feast'. We framed it. As a warning.",
	]})
	_spawn("Miss Tippet", "mimic", tc + Vector3(-2.2, 0, 1.8), {"leader": lady, "acc": "tophat", "acc_col": Color("ff9ec4"), "scale": 0.6, "lines": [
		"Tea, darling? It's Earl... Earl... it's tea.",
		"*sip* ...Ow, hot. I mean: DELIGHTFUL.",
		"Mummy says I'm not allowed to play with the peas. Peas are too round.",
	]})
	_spawn("Duchess Spearmint", "tea", tc + Vector3(1.7, 0, -0.9), {"acc": "headband", "acc_col": Color("f7f3ea"), "yaw": -PI * 0.5 - 0.4, "lines": [
		"Terribly sorry, are you lost? The commoners' island is THAT way. All of it.",
		"I adore the volcano. From here. Through a telescope. With the curtains half drawn.",
		"They eat with their FACES over there. We do too, of course. But POLITELY.",
	]})
	var knight = _spawn("Sir Stalkworth", "croquet", Vector3(7, 0, 2), {"acc": "tophat", "acc_col": Color("3f6fd9"), "pts": hoops, "lines": [
		"Croquet! The only sport one can win without perspiring.",
		"I have never once got the ball through a hoop. That's how you know it's a gentleman's game.",
		"Care for a round? No. You'd hop. I can tell you're a hopper.",
	]})
	_spawn("Master Sprigley", "mimic", Vector3(8, 0, 3), {"leader": knight, "acc": "tophat", "acc_col": Color("3f6fd9"), "scale": 0.62, "lines": [
		"I'm practising croquet like Papa. I've never got it through a hoop either. FAMILY TRADITION.",
		"Swing, sniff, sigh. Swing, sniff, sigh. That's the technique.",
	]})
	butler = _spawn("Spindleton", "serve", Vector3(4.5, 0, -7.2), {"pts": [Vector3(4.5, 0, -7.2), tc + Vector3(0.2, 0, 1.8)], "tint": Color("5e9a38"), "mood": "smile"})
	butler.on_talk = _talk_butler


func _talk_butler(_f) -> void:
	var r: int = await Game.ask("Spindleton", "A cup of tea for the young... visitor? It's restorative. And it's free. Don't tell the family.", ["Yes please", "No thanks"])
	if r != 0:
		Game.say([["Spindleton", "Very good. I shall pour it for myself and drink it in the pantry. Alone. As usual."]])
		return
	Game.heal(20)
	await Game.say([
		["★", "Spindleton pours a perfect cup of tea. You feel completely restored!"],
		["Spindleton", ["Thirty years I've served this family. They still call me 'You There'.", "There is always more tea. There is, frankly, a tea SITUATION.", "If you visit the tribes, tell the Root Tribe I said hello. Quietly. Very quietly."].pick_random()],
	])


## Title card when Wren comes close (called from veggie_island's tick).
func tick_banner() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or Game.hud == null or Game.lock_count > 0:
		return
	if Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() > R + 10.0:
		return
	if Game.now() - seen > 60.0:
		Game.hud.banner(ISLET_NAME, "Off Veggie Survival Island")
	seen = Game.now()


func debug_views() -> Array:
	var o := global_position
	return [
		{"name": "95_asparagus_sea", "boat": true, "pos": o + Vector3(40, 0, 50), "yaw": atan2(40.0, 50.0), "pitch": -0.06},
		{"name": "95_asparagus_tea", "pos": o + Vector3(-7, G + 0.5, 9), "yaw": 0.0, "pitch": -0.25},
		{"name": "96_asparagus_lady", "pos": o + Vector3(-9.6, G + 0.5, 5.4), "yaw": 0.0, "pitch": -0.1},
		{"name": "95_asparagus_croquet", "pos": o + Vector3(14, G + 0.5, 6), "yaw": atan2(1.0, 0.0) * 0.0 + PI * 0.5, "pitch": -0.25},
	]


## Toon.ball with fewer segments (scenery seen from far away).
func _ball(parent: Node, r: float, c: Color, pos: Vector3, sc: Vector3 = Vector3.ONE, outline: bool = true) -> MeshInstance3D:
	var m := Toon.add_mesh(parent, Toon.sphere_mesh(r, -1.0, 10, 5), c, pos, Vector3.ZERO, outline)
	m.scale = sc
	return m
