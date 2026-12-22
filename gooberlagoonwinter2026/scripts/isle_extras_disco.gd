extends "res://scripts/isle_extras.gd"
## Dolphin Disco Isle extra: FERNANDO'S DANCE-OFF. Arrow prompts land on the
## beat of the disco song (Music.playback_position(), or a steady 106 BPM
## clock when the music is off). Press the matching direction ({nav}) as the
## arrow hits the beat: PERFECT / GOOD / MISS. 16 steps.
## Flags: xt_dance_best, xt_dance_ok (first pass), xt_dance_won.

const BPM := 106.0
const STEPS := 16
const BEATS_PER_STEP := 2
const LEAD_BEATS := 4
const PERFECT := 0.13
const GOOD := 0.27
const WIN := 1200
const PASS := 800
const ARROWS := {"nav_left": "◀", "nav_right": "▶", "nav_up": "▲", "nav_down": "▼"}
const DIRS := ["nav_left", "nav_up", "nav_right", "nav_down"]
const RING := Vector3(20, 0, 24)


func build() -> void:
	var p := RING + Vector3(0, G, 0)
	# a round light-up dance circle with a sparkly rim
	Toon.cyl(self, 3.4, 3.5, 0.14, Color("2a1f4a"), p + Vector3(0, 0.07, 0))
	var cols := [Color("ff4fb8"), Color("3ff0ff"), Color("ffd23f"), Color("b45cff")]
	for k in 4:
		var q := Toon.cyl(self, 1.2, 1.2, 0.04, cols[k], p + Vector3(cos(k * PI * 0.5) * 1.7, 0.16, sin(k * PI * 0.5) * 1.7), Vector3.ZERO, false)
		q.material_override = _glow(cols[k], 1.3)
		bits["pad%d" % k] = q
	for k in 16:
		var a := TAU * k / 16.0
		var b := Toon.ball(self, 0.16, Color("fbf8f2"), p + Vector3(cos(a) * 3.45, 0.2, sin(a) * 3.45))
		b.material_override = _glow(cols[k % 4], 1.6)
	_npc("fernando", "Funky Fernando", {"species": "frog", "shirt": Color("ff4fb8"), "pants": Color("fbf8f2"), "hat": "none"}, p + Vector3(0, 0, -4.6), _talk_fernando)
	_sign(p + Vector3(4.6, 0, -3.0), "Dance-Off!", ["FUNKY FERNANDO'S DANCE-OFF. Step on the circle. Feel the beat. Press the arrow ON the beat.", "Beat Fernando's 1200 points and he'll give you his lucky dancing shoes. He has other shoes. Probably."], -30.0)
	var best := Toon.sign_label(self, "", p + Vector3(4.6, 2.9, -3.0), 40, Color("fff2a8"))
	bits["best"] = best
	_best_label()
	_label("arrow", p + Vector3(0, 4.4, 0), 220, Color("fbf8f2"))
	_label("next", p + Vector3(0, 6.0, 0), 90, Color("b8a8ff"))
	_label("judge", p + Vector3(0, 3.0, 0), 80, Color("ffd23f"))


func _best_label() -> void:
	var b := int(Game.flags.get("xt_dance_best", 0))
	(bits["best"] as Label3D).text = ("Your best: %d" % b) if b > 0 else ""


func _talk_fernando() -> void:
	if busy():
		return
	await Game.say([["Funky Fernando", "Ribbit-ribbit-BOOGIE! I am Funky Fernando, undefeated dance champion of this specific circle."]])
	var c := await Game.ask("Funky Fernando", "Dance-off? Sixteen steps. On the BEAT, baby.", ["Let's dance!", "How does it work?", "My feet are tired"])
	if c == 1:
		await Game.say([["Funky Fernando", Game.fmt("An arrow pops up. Count with the music: one, two... and on the beat, press that direction! {nav} or {move}.")], ["Funky Fernando", "Right on the beat is PERFECT. Close is GOOD. Wrong way is a MISS and I do a little sad hop."]])
		return
	if c != 0:
		await Game.say([["Funky Fernando", "Tired feet are just dancing feet that haven't heard the right song yet."]])
		return
	start_dance()


func beat_len() -> float:
	return 60.0 / BPM


## When step k must be pressed (seconds since start).
func step_time(k: int) -> float:
	return float(st.get("t0", 0.0)) + float(LEAD_BEATS + k * BEATS_PER_STEP) * beat_len()


func start_dance(seed_v: int = -1) -> void:
	var p := RING + Vector3(0, G, 0)
	Game.player.global_position = isle.to_global(p + Vector3(0, 0.6, 0))
	Game.player.velocity = Vector3.ZERO
	_begin("dance", true)
	var rng := RandomNumberGenerator.new()
	if seed_v >= 0:
		rng.seed = seed_v
	else:
		rng.randomize()
	var seq: Array = []
	for k in STEPS:
		seq.append(DIRS[rng.randi() % 4])
	st["seq"] = seq
	st["k"] = 0
	st["score"] = 0
	st["hits"] = [0, 0, 0]   # perfect, good, miss
	# line the steps up with the song's beat if the disco theme is playing
	var off := 0.0
	var mp: float = Music.playback_position() if str(Music.track) == "disco" else -1.0
	if mp >= 0.0:
		off = beat_len() - fmod(mp, beat_len())
	st["t0"] = off
	for k2 in ["arrow", "next", "judge"]:
		(bits[k2] as Label3D).visible = true
	(bits["judge"] as Label3D).text = "READY..."
	Game.hud.toast(Game.fmt("Press the arrow ON the beat! ({cancel} to stop)"), 3.0)


func tick(delta: float) -> void:
	var p := RING + Vector3(0, G, 0)
	var f = npcs.get("fernando")
	if f != null:
		var d := 1.0 if busy() else 0.35
		(f as Node3D).rotation.y = sin(t * 3.7) * 0.5 * d
		f.body.position.y = absf(sin(t * PI * BPM / 60.0)) * 0.25 * d
	for k in 4:
		(bits["pad%d" % k] as Node3D).position.y = p.y + 0.16 + (0.05 if int(t * BPM / 60.0) % 4 == k else 0.0)
	if str(st["phase"]) != "dance":
		return
	st["pt"] = float(st["pt"]) + delta
	var now: float = st["pt"]
	var k: int = st["k"]
	if k >= STEPS:
		if now > step_time(STEPS - 1) + 1.0:
			end_dance()
		return
	var seq: Array = st["seq"]
	var due := step_time(k)
	# arrow shows a beat early; shrinks onto the beat
	var lead := due - now
	var al := bits["arrow"] as Label3D
	al.text = ARROWS[seq[k]] if lead < beat_len() * 2.0 else ""
	al.scale = Vector3.ONE * clampf(1.0 + lead * 0.8, 1.0, 2.4)
	(bits["next"] as Label3D).text = ("next " + ARROWS[seq[k + 1]]) if k + 1 < STEPS else ""
	_set_timer("DANCE-OFF  %d   step %d/%d" % [int(st["score"]), k + 1, STEPS])
	if Game.pressed("cancel"):
		end_dance(true)
		return
	for a in DIRS:
		if Game.pressed(a, 0.06):
			press(a, now)
			return
	if now > due + GOOD:
		_judge(2)


## A direction pressed at time `at` (tests call this with exact times).
func press(action: String, at: float) -> int:
	if str(st["phase"]) != "dance" or int(st["k"]) >= STEPS:
		return -1
	var k: int = st["k"]
	var off := absf(at - step_time(k))
	if off > GOOD * 1.6:
		return -1   # too early: ignore (no penalty for nervous feet)
	var grade := 2
	if action == str((st["seq"] as Array)[k]):
		grade = 0 if off <= PERFECT else (1 if off <= GOOD else 2)
	_judge(grade)
	return grade


func _judge(grade: int) -> void:
	var hits: Array = st["hits"]
	hits[grade] = int(hits[grade]) + 1
	st["score"] = int(st["score"]) + [100, 50, 0][grade]
	st["k"] = int(st["k"]) + 1
	(bits["judge"] as Label3D).text = ["PERFECT!", "GOOD", "miss..."][grade]
	(bits["judge"] as Label3D).modulate = [Color("ffd23f"), Color("3ff0ff"), Color("b8a8ff")][grade]
	if grade < 2:
		_note([4, 2, 5, 0, 7, 4, 2, 5][int(st["k"]) % 8])
		var m = Game.player.get("model")
		if m != null and m is Node3D:
			var tw := create_tween()
			tw.tween_property(m, "rotation:y", (m as Node3D).rotation.y + (TAU if grade == 0 else PI * 0.5), 0.3)
	else:
		Sfx.play("ui_error", 0.0, -6.0)


func end_dance(quit: bool = false) -> void:
	if str(st["phase"]) != "dance":
		return
	var score := int(st["score"])
	var hits: Array = st["hits"]
	_finish()
	for k2 in ["arrow", "next", "judge"]:
		(bits[k2] as Label3D).visible = false
	if quit:
		await Game.say([["Funky Fernando", "Leaving the floor mid-song? Bold. Mysterious. Come back when your feet are ready."]])
		return
	await show_result(score, int(hits[0]), int(hits[1]))


func show_result(score: int, perfect: int, good: int) -> void:
	if score > int(Game.flags.get("xt_dance_best", 0)):
		Game.flags["xt_dance_best"] = score
		_best_label()
	var line := "%d points! %d perfect, %d good." % [score, perfect, good]
	if score >= WIN:
		if not Game.flag("xt_dance_won"):
			await Game.say([["Funky Fernando", line + " I... I have been OUT-FUNKED. By a child. On my own circle."], ["Funky Fernando", "Take my lucky dancing shoes. And some rubies. I need to sit on a lily pad and think about my life."]])
			_pay(50, "xt_dance_won")
			await _trophy("xt_trophy_dance", "Lucky Dancing Shoes")
		else:
			await Game.say([["Funky Fernando", line + " Still the champ. Still hurts. Ribbit."]])
	elif score >= PASS:
		if not Game.flag("xt_dance_ok"):
			await Game.say([["Funky Fernando", line + " Groovy! Not Fernando-groovy, but groovy. Here, rubies for your feet."]])
			_pay(20, "xt_dance_ok")
		else:
			await Game.say([["Funky Fernando", line + " So close to %d! Listen for the thump of the drum." % WIN]])
	else:
		await Game.say([["Funky Fernando", line + " Don't rush! Wait for the arrow to land, then press. Like catching a fly. Mmm. Flies."]])
