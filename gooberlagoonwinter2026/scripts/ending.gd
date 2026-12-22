extends RefCounted
## The homecoming: sail home with Rook, a lantern-lit Gullhaven celebration,
## a scrolling credits roll, then free play with Rook at the lighthouse.
## Flags: "ending_done" (whole thing finished; world shows the post-game).

const Toon = preload("res://scripts/toon.gd")
const NPCScript = preload("res://scripts/npc.gd")
const PropsScript = preload("res://scripts/props.gd")
const Cine = preload("res://scripts/cine.gd")   # cine agent: shared cutscene camera kit

const ROOK_LOOK := {"skin": Color("f5c9a0"), "shirt": Color("3a6fd9"), "pants": Color("e0c08a"), "hair": Color("8a3b1c"), "hair_style": "spiky", "scale": 1.12}
const GUESTS := [
	["Grandma Oona", {"skin": Color("e8b896"), "shirt": Color("8e5bb5"), "pants": Color("5a4a6b"), "hair": Color("ecebf2"), "hair_style": "bun", "glasses": true, "apron": Color("f4efe2"), "scale": 0.9, "wide": 1.1}, "You kept my lamp lit both ways, you two. Now come here and let me squeeze you till you squeak."],
	["Old Marlo", {"skin": Color("c98b5e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("bbbbbb"), "beard": Color("e0e0e0"), "eyepatch": true, "hat": "captain", "hat_color": Color("2b2f45"), "scale": 1.1, "wide": 1.2}, "Terror of the Southern Shoals? Pah. That title belongs to YOU now, Wren. ...I'm keeping the hat."],
	["Gus", {"skin": Color("f2c6a0"), "shirt": Color("e0742a"), "pants": Color("3b5f8a"), "hair": Color("6b4423"), "hat": "fisher", "hat_color": Color("f2c230"), "beard": Color("8a5a2b"), "wide": 1.3}, "I stacked the party crates myself! Nobody touch them. Nobody BREATHE on them."],
	["Pim", {"skin": Color("8d5a3b"), "shirt": Color("3fb34f"), "pants": Color("6b4e3d"), "hair": Color("1d140e"), "hair_style": "spiky", "scale": 0.7}, "Celebration pebbles! Half price! ...Okay, they're free. Just for heroes."],
	["Nettie the Courier", {"skin": Color("f5d0b0"), "shirt": Color("d94848"), "pants": Color("2b3a5a"), "hair": Color("f2c230"), "hair_style": "long", "hat": "bandana", "hat_color": Color("4a7fd9"), "scale": 0.95}, "I ran the news to every house in four minutes flat. A new record. You're welcome, Gullhaven."],
	["Harbormaster Dulcie", {"skin": Color("7a4a2e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("1d140e"), "hair_style": "long", "hat": "captain", "hat_color": Color("f7f3ea"), "scale": 1.15}, "Fifty years nobody opened a Keep. You opened three and sank a castle. I sailed all night to say: well done, kid."],
	["Mama Kettle", {"skin": Color("f2c6a0"), "shirt": Color("e0453a"), "pants": Color("5a4a6b"), "hair": Color("c9c3d6"), "hair_style": "bun", "apron": Color("ffffff"), "wide": 1.35}, "Fish pie for everyone! Rook, you get two slices. You look like you've been eating shadows."],
	["Felix the Bard", {"skin": Color("f5d0b0"), "shirt": Color("4fa83d"), "pants": Color("8a5a2b"), "hair": Color("f2c230"), "hair_style": "short", "hat": "straw"}, "♪ The Ballad of Wren and the Very Bad Cloud ♪ ...I'm still working on the rhymes. Nothing rhymes with 'Gloam'. Except 'home'. Oh. OH."],
	["Madame Zola", {"skin": Color("c98b5e"), "shirt": Color("5b3a7a"), "pants": Color("2b1d3a"), "hair": Color("161018"), "hair_style": "long", "hat": "wizard", "hat_color": Color("8e5bb5"), "glasses": true}, "I foresaw this exact party. I also foresaw the seagull stealing that pie. Look."],
	["Toby", {"skin": Color("8d5a3b"), "shirt": Color("f28a1e"), "pants": Color("3b5f8a"), "hair": Color("1d140e"), "hair_style": "short", "scale": 0.72}, "You beat a STORM?! With a SWORD?! When I grow up I'm gonna beat a drizzle!"],
	["Clementine", {"skin": Color("f5d0b0"), "shirt": Color("e86a9a"), "pants": Color("3b5f8a"), "hair": Color("d97a3b"), "hair_style": "long", "hat": "straw", "apron": Color("fbf6ea")}, "The horses wanted to come too, but Old Rudder said 'over my dead planks'."],
]
const CREDITS := """GOOBER LAGOON

~ The End ~



A story about a girl, her brother,
a grumpy boat and a rude seagull



Created by
Kieran and family!


Ideas, playtesting and big dreams
Kieran and family!


Built entirely out of code
(no asset files were harmed)



Starring

Wren .......... the bravest thirteen-year-old on the sea
Rook .......... the brother who never stopped believing
Old Rudder ..... a vessel of DISTINCTION
Squall ........ adult supervision (allegedly)
Grandma Oona .. keeper of the lighthouse lamp



The Gloam was played by
every fear you ever had,
and it lost.



Thank you for playing!
"""


static func _tree() -> SceneTree:
	return Game.main.get_tree()


static func _wait(sec: float) -> void:
	await _tree().create_timer(sec).timeout


## The whole ending. Called by citadel.gd after Rook is freed.
static func run() -> void:
	Game.lock()
	Cine.begin()
	var home = Game.main.home
	await Game.hud.fade(1.0, 1.2)
	Game.set_flag("boss_active", false)
	Game.set_flag("final_boss_active", false)
	Music.force_track = "sailing"
	# --- a quiet sail home
	var p = Game.player
	if p.in_boat:
		Game.boat.occupied = false
		p.exit_boat(home.to_global(Vector3(-4, 2.5, 6)))
	p.global_position = home.to_global(Vector3(-4, 2.5, 6))
	p.velocity = Vector3.ZERO
	p.state = "cutscene"
	Game.boat.global_position = home.boat_point()
	Game.boat.rotation.y = PI * 0.5
	if "time_of_day" in Game.main:
		Game.main.time_of_day = 18.2   # cine agent: golden hour for the sail home ("calm and gold")
	# cine agent: a slow golden-hour track alongside Old Rudder at the dock
	# (the sail home), fading up from black
	var bt: Vector3 = Game.boat.global_position
	var bx: Vector3 = Game.boat.global_basis.x
	var bz: Vector3 = Game.boat.global_basis.z
	Cine.dolly(bt + bx * 16.0 + bz * 10.0 + Vector3(0, 2.2, 0), bt + bx * 14.0 - bz * 6.0 + Vector3(0, 3.2, 0), bt + Vector3(0, 2.0, 0), bt + Vector3(0, 2.4, 0), 24.0, 46.0, 42.0)
	Cine.grade(Color("ffb36a"), 0.12, 1.0)
	Game.hud.fade(0.0, 1.6)
	Game.hud.banner("Homeward")
	await Game.say([
		["★", "Old Rudder sails home slowly, for once. The sea is calm and gold. Nobody says much for a long while."],
		["Rook", "...Hey, Wren. Thanks for coming to get me."],
		["Wren", "You told Squall to tell me not to quit. So I didn't."],
		["Old Rudder", "I'm not crying. It's sea spray. I am a BOAT. Everything about me is spray."],
		["Squall", "He's crying."],
	])
	await Game.hud.fade(1.0, 1.0)
	# --- the celebration
	var party := _build_party(home)
	Music.force_track = "gullhaven"
	# cine agent: crane down over the lanterns, then a slow orbit of the
	# party while the guests talk, close-ups for Wren and Rook, and a big
	# "HOORAY!" with everyone laughing
	if "time_of_day" in Game.main:
		Game.main.time_of_day = 19.6   # lanterns after dusk (was 19.4 for the whole ending)
	var pc: Vector3 = home.to_global(Vector3(-4, 2.2, -6))
	var wren_at: Vector3 = home.to_global(Vector3(-6.0, 2.2, -3.0))
	p.global_position = wren_at + Vector3(0, 0.3, 0)
	var rk: Node3D = null
	for ch in party.get_children():
		if ch.get("npc_name") == "Rook":
			rk = ch
	Cine.dolly(home.to_global(Vector3(-4, 16.0, 20)), home.to_global(Vector3(-4, 7.5, 14)), home.to_global(Vector3(-4, 6.0, -6)), home.to_global(Vector3(-4, 3.0, -6)), 7.0, 50.0, 55.0)
	Cine.grade(Color("ffb36a"), 0.1, 1.0)
	await Game.hud.fade(0.0, 1.2)
	Sfx.play("glass", 0.05, 2.0)
	await Game.say([["★", "Lanterns everywhere. The whole of Gullhaven is waiting at the foot of the lighthouse, and half of Windmere sailed over too."]])
	var a0: float = atan2(home.global_basis.z.x, home.global_basis.z.z)
	Cine.orbit(pc, 15.5, 7.0, a0 - 0.5, a0 + 0.9, 60.0, 50.0, 1.0)
	var lines: Array = []
	for g in GUESTS:
		lines.append([g[0], g[2]])
	lines.append_array([
		["Squall", "That was MY pie. I called it. In my head. Loudly."],
	])
	await Game.say(lines)
	if rk != null and p != null:
		Cine.turn(p.model, rk.global_position)
		Cine.turn(rk.model, p.global_position)
	if rk != null:
		Cine.face(rk.model, 2.8, 1.3, 0.5)
	await Game.say([["Rook", "Grandma... Grandpa's telescope really can see all the way to tomorrow. I saw Wren coming before she even got there."]])
	Cine.orbit(pc, 9.0, 3.0, a0 + 0.9, a0 + 1.2, 8.0, 48.0, 1.0)
	await Game.say([["Grandma Oona", "Of course it can, dear. Alder never lied about the important things."]])
	Cine.face(p.model, 2.4, 1.15, -0.45, "sad")
	await Game.say([["Wren", "I was scared the whole time, you know. Every single Keep."]])
	if rk != null:
		Cine.face(rk.model, 2.8, 1.3, 0.5, "laugh")
	await Game.say([["Rook", "Yeah. That's what makes it brave, dummy."]])
	Cine.dolly(home.to_global(Vector3(-4, 6.0, 12)), home.to_global(Vector3(-4, 5.0, 9)), pc + Vector3(0, 1.5, 0), pc + Vector3(0, 1.5, 0), 6.0, 55.0, 52.0)
	await Game.say([["Old Rudder (from the dock)", "Three cheers for Captain Wren! Hip hip... somebody else say it, I don't have lungs."]])
	Cine.sting("victory")
	Cine.shake(0.25, 0.5)
	Cine.flash(Color(1, 0.9, 0.6), 0.35, 0.6)
	Cine.emote(p.model, "laugh", 2.5)
	for ch in party.get_children():
		if ch.get("model") != null:
			Cine.emote(ch.model, "laugh", 2.5)
	await Game.say([["Everyone", "HOORAY!"]])
	# --- credits
	await Game.hud.fade(1.0, 1.0)
	Game.rig.end_cine()
	await roll_credits()
	Cine.end()
	# --- back to free play
	party.queue_free()
	Game.set_flag("ending_done")
	postgame()
	Music.force_track = ""
	if "time_of_day" in Game.main:
		Game.main.time_of_day = 9.0
	p.global_position = home.to_global(Vector3(6, 11.8, -38))
	p.last_safe = p.global_position
	p.state = "normal"
	Game.rig.snap()
	Game.set_objective("Thanks for playing! The sea is yours. (Rook is waiting at the lighthouse.)")
	await Game.hud.fade(0.0, 1.0)
	Game.unlock()
	Game.request_save()
	Game.save_game(true)   # a checkpoint: the ending is done (calm, though it was locked a moment ago)
	var pick: int = await Game.ask("★", "Thanks for playing!", ["Continue exploring", "Return to title"])
	if pick == 1 and Game.hud.has_method("quit_to_title"):
		Game.hud.quit_to_title()
		return
	Game.hud.toast("Thanks for playing GOOBER LAGOON!", 8.0)


static func _build_party(home: Node3D) -> Node3D:
	var party := Node3D.new()
	party.name = "Homecoming"
	home.add_child(party)
	var c := Vector3(-4, 2.2, -6)
	# bonfire and lantern ring
	Toon.cyl(party, 1.4, 1.6, 0.4, Color("8d8a99"), c + Vector3(0, 0.2, 0))
	var fire := Toon.ball(party, 0.9, Color("ffb347"), c + Vector3(0, 1.0, 0), Vector3(1, 1.5, 1), false)
	fire.material_override = Toon.mat(Color("ffb347"), false, 3.0)
	var fl := OmniLight3D.new()
	fl.light_color = Color("ffb347")
	fl.omni_range = 18.0
	fl.light_energy = 2.0
	fl.position = c + Vector3(0, 2.0, 0)
	party.add_child(fl)
	# visual-clarity pass: 6 short posts with small warm paper lanterns (was 12
	# tall 3 m poles topped with big bright multicoloured globes: clutter)
	var cols := [Color("ffd890"), Color("ffc27a"), Color("ffe3a8")]
	for i in 6:
		var a := i * TAU / 6.0 + PI / 6.0
		var lp := c + Vector3(cos(a) * 10.0, 0, sin(a) * 10.0)
		Toon.cyl(party, 0.06, 0.07, 1.7, Color("6b4423"), lp + Vector3(0, 0.85, 0))
		Toon.cyl(party, 0.12, 0.12, 0.05, Color("3b3b4a"), lp + Vector3(0, 2.15, 0), Vector3.ZERO, false, 8)
		var lan := Toon.ball(party, 0.18, cols[i % cols.size()], lp + Vector3(0, 1.95, 0), Vector3(1, 1.25, 1), false)
		lan.material_override = Toon.mat(cols[i % cols.size()], false, 1.6)
	Toon.sign_label(party, "WELCOME HOME WREN & ROOK!", c + Vector3(0, 6.0, -4), 90, Color("ffd23f"))
	# guests in a ring, Rook in the middle with Wren
	for i in GUESTS.size():
		var g: Array = GUESTS[i]
		var a := PI * 0.15 + i * (PI * 1.7) / float(GUESTS.size() - 1) + PI
		var n = NPCScript.new()
		n.npc_name = g[0]
		n.look = g[1]
		n.face_player = false
		n.position = c + Vector3(cos(a) * 6.5, 0, sin(a) * 6.5)
		n.rotation.y = atan2(-cos(a), -sin(a))
		party.add_child(n)
	var r = NPCScript.new()
	r.npc_name = "Rook"
	r.look = ROOK_LOOK
	r.face_player = false
	r.position = c + Vector3(2.0, 0, 3.0)
	r.rotation.y = PI
	party.add_child(r)
	return party


## Scrolling credits on their own layer.
static func roll_credits(speed: float = 70.0) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	Game.main.add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("120c1c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var lbl := Label.new()
	lbl.text = CREDITS
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 34)
	lbl.add_theme_color_override("font_color", Color("fff3d6"))
	lbl.add_theme_color_override("font_outline_color", Color("2b1d3a"))
	lbl.add_theme_constant_override("outline_size", 8)
	layer.add_child(lbl)
	var vs: Vector2 = Game.main.get_viewport().get_visible_rect().size
	lbl.size = Vector2(vs.x, 10.0)
	lbl.position = Vector2(0, vs.y)
	Music.force_track = "credits" if Music.is_ready("credits") else "title"
	await Game.hud.fade(0.0, 0.6)
	var h: float = lbl.get_minimum_size().y
	var dur: float = (vs.y + h) / speed
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", -h, dur)
	await tw.finished
	await Game.hud.fade(1.0, 0.6)
	layer.queue_free()


## Post-game world: Rook at the lighthouse and a thank-you note. Idempotent.
static func postgame() -> void:
	var home = Game.main.home
	if home == null or home.has_node("PostgameRook"):
		return
	var r = NPCScript.new()
	r.name = "PostgameRook"
	r.npc_name = "Rook"
	r.look = ROOK_LOOK
	r.position = Vector3(6, 11.5, -41)
	r.on_talk = func() -> void:
		Game.say([["Rook", [
			"Best view on the island. I can see Windmere from here. And Old Rudder sulking at the dock.",
			"Next time the sea needs saving, I'm coming with you. Deal? ...Deal.",
			"Grandpa would've loved you, Wren. He'd have said you steer with your elbows, though.",
			"Squall keeps stealing my lunch. I think that means he likes me.",
		].pick_random()]])
	home.add_child(r)
	PropsScript.signpost(home, Vector3(3.5, 11.5, -39), "A note from the makers", [
		"THANKS FOR PLAYING!",
		"Made by Kieran and family!",
		"The sea is still full of secrets. Go find the rest!",
	], 180)
