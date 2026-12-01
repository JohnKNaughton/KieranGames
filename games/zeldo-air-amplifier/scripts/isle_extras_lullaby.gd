extends "res://scripts/isle_extras.gd"
## Lullaby Island extra: COUNTING SHEEP. Dozy Doreen can't get to sleep. Count
## the sheep hopping her fence (careful: a goat, and the odd cloud, sneak in)
## and tell her the number. Three rounds, each quicker and longer. Get all
## three right and she nods off. Flags: xt_sheep_won.

const LS = preload("res://scripts/lullaby_island.gd")
const FENCE := Vector3(24, 0, 4)
const ROUNDS := [[5, 1, 1.1], [8, 2, 0.85], [11, 3, 0.62]]   # sheep, decoys, seconds between hops


func build() -> void:
	var p := FENCE + Vector3(0, G, 0)
	# a little wooden fence for hopping over
	for z in [-1.6, 0.0, 1.6]:
		Toon.box(self, Vector3(0.18, 1.0, 0.18), Color("8a6040"), p + Vector3(0, 0.5, z))
	for y in [0.4, 0.8]:
		Toon.box(self, Vector3(0.1, 0.12, 3.4), Color("b0805a"), p + Vector3(0, y, 0))
	_npc("doreen", "Dozy Doreen", {"species": "rabbit", "fur": Color("f2efe8"), "shirt": Color("b8a8ff"), "pants": Color("8f7fe0"), "hat": "beanie", "hat_color": Color("8f7fe0")}, p + Vector3(-2.6, 0, 4.2), _talk_doreen)
	Toon.box(self, Vector3(1.2, 0.45, 2.2), Color("f7efdc"), p + Vector3(-4.2, 0.22, 4.4))
	Toon.box(self, Vector3(0.9, 0.2, 0.5), Color("fbf8f2"), p + Vector3(-4.2, 0.52, 3.6))
	_sign(p + Vector3(3.0, 0, 3.6), "Please Count Quietly", ["DOREEN'S SHEEP. For counting. Sheep only.", "The goat is NOT a sheep. He knows what he did."], 180.0)
	_label("zz", p + Vector3(-2.6, 3.0, 4.2), 64, Color("d8d0ff"))
	(bits["zz"] as Label3D).text = "z z Z"
	(bits["zz"] as Label3D).visible = Game.flag("xt_sheep_won")


## Tests speed the hopping up (st["fast"]).
func _speed() -> float:
	return 0.1 if bool(st.get("fast", false)) else 1.0


## The plan for round k: [hoppers Array of "sheep"/"goat"/"cloud", answer options, correct index].
static func plan(k: int, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + k
	var n: int = ROUNDS[k][0]
	var seq: Array = []
	for i in n:
		seq.append("sheep")
	for i in int(ROUNDS[k][1]):
		seq.insert(rng.randi_range(1, seq.size()), "goat" if i % 2 == 0 else "cloud")
	var lo := n - rng.randi_range(0, 3)
	var opts: Array = []
	for i in 4:
		opts.append(str(lo + i))
	return [seq, opts, n - lo]


func _talk_doreen() -> void:
	if busy():
		return
	if Game.flag("xt_sheep_won"):
		await Game.say([["Dozy Doreen", "Zzz... eleven... zzz... the goat again... zzz..."]])
		return
	await Game.say([["Dozy Doreen", "*yaaawn* I can't sleep. I've tried warm milk. I've tried cold milk. I tried lukewarm milk, which was a mistake."], ["Dozy Doreen", "Will you count my sheep for me? Watch them hop the fence and tell me how many. Only SHEEP. Not goats. Not clouds."]])
	var c := await Game.ask("Dozy Doreen", "Ready to count?", ["Start counting", "Not now"])
	if c != 0:
		return
	if not st.has("seed"):
		st["seed"] = randi() % 1000
	await play()


## All three rounds (tests set st["seed"] first, then answer with plan()).
func play() -> void:
	var p := FENCE + Vector3(0, G, 0)
	_begin("count", true)
	Game.player.global_position = isle.to_global(p + Vector3(0, 0.6, 7.0))
	Game.player.velocity = Vector3.ZERO
	var m = Game.player.get("model")
	if m != null and m is Node3D:
		(m as Node3D).rotation.y = PI
	var seed_v: int = st.get("seed", 0)
	var k := 0
	var tries := 0
	while k < ROUNDS.size():
		var pl := plan(k, seed_v + tries * 7)
		Game.hud.toast("Round %d of 3: count the SHEEP!" % (k + 1), 2.0)
		await get_tree().create_timer(1.2 * _speed(), false).timeout
		for kind in pl[0]:
			_hop(str(kind), float(ROUNDS[k][2]))
			await get_tree().create_timer(float(ROUNDS[k][2]) * _speed(), false).timeout
		await get_tree().create_timer(1.4 * _speed(), false).timeout
		var a := await Game.ask("Dozy Doreen", "How many sheep was that?", pl[1])
		if a != int(pl[2]):
			tries += 1
			var c := await Game.ask("Dozy Doreen", "Hmm... I counted %s. Sheep are tricky. Want to watch that round again?" % str(pl[1][pl[2]]), ["Again, please", "Stop for now"])
			if c != 0:
				_finish()
				st.erase("seed")
				await Game.say([["Dozy Doreen", "Okay... *yawn* ...come back any time. The sheep aren't going anywhere. Except over the fence."]])
				return
			continue
		if k < ROUNDS.size() - 1:
			await Game.say([["Dozy Doreen", ["Yes... %s... *yawn* ...more please. Faster sheep.", "%s... that's right... my eyes are going all heavy..."][k] % str(pl[1][pl[2]])]])
		k += 1
	_finish()
	(bits["zz"] as Label3D).visible = true
	(bits["zz"] as Label3D).text = "z z Z"
	await Game.say([["Dozy Doreen", "Eleven... sheep... and one very naughty goat... zzzz..."], ["Lullaby Sheep", "Baaa. (She's asleep! She left this for you. It's a plush of us. We're very soft.)"]])
	_pay(30, "xt_sheep_won")
	await _trophy("xt_trophy_sheep", "Sheep Plush")


func _hop(kind: String, gap: float) -> void:
	var p := FENCE + Vector3(0, G, 0)
	var n: Node3D
	if kind == "sheep":
		var sm: Array = LS._bake_sheep()
		n = Node3D.new()
		var body := Node3D.new()
		n.add_child(body)
		CM.place(body, sm[0], "body", "", 140.0)
		CM.place(body, sm[1], "flat", "Face", CM.FACE_VIS)
		var en := Node3D.new()
		en.position = sm[3]
		body.add_child(en)
		CM.place(en, sm[2], "flat", "", CM.FACE_VIS)
		add_child(n)
	elif kind == "goat":
		n = CM.animal("goat", Color("f2e1c4"), 0.6, Color(0, 0, 0, 0), {})
		add_child(n)
	else:
		n = Node3D.new()
		add_child(n)
		for q in [Vector3(0, 0.9, 0), Vector3(0.35, 0.85, 0.1), Vector3(-0.35, 0.85, -0.1), Vector3(0, 1.15, 0)]:
			Toon.ball(n, 0.36, Color("f4f2ff"), q, Vector3.ONE, false)
	n.rotation.y = PI * 0.5
	var from := p + Vector3(-6.0, 0, 0)
	var to := p + Vector3(6.0, 0, 0)
	n.position = from
	var dur := maxf(1.2, gap * 2.2) * _speed()
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: n.position = from.lerp(to, k) + Vector3(0, sin(clampf((k - 0.35) / 0.3, 0.0, 1.0) * PI) * 1.5 + absf(sin(k * 18.0)) * 0.1, 0), 0.0, 1.0, dur)
	tw.tween_callback(n.queue_free)
	if kind == "sheep":
		Sfx.play("baa", 0.15, -10.0)
	elif kind == "goat":
		Sfx.play("baa", 0.0, -4.0)


func tick(_delta: float) -> void:
	var zz := bits["zz"] as Label3D
	if zz.visible:
		zz.position.y = FENCE.y + G + 3.0 + sin(t * 1.5) * 0.15
