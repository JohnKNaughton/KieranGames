extends RefCounted
## Shared minigame flow (UX agent), so every island's games feel like one game:
##
##   MG.start("Glow Tiles", "Stomp the glowing tiles before they fade!", [["move", "Move"], ["jump", "Stomp"]])
##       start card: title, one-line goal, control glyphs. Not blocking; fades by itself.
##   MG.score("Hits 3 / 10")   HUD score/timer widget (top centre); MG.score("") hides it
##   var again: bool = await MG.results("Glow Tiles", {"score": "7 hits", "best": "9 hits",
##       "new_best": false, "reward": "Gem Shard", "won": true}, true)
##       results card, then the same "Play again / Leave" choice everywhere.
##
## Rules stay in each minigame; this only draws. Test runs set `allow_retry`
## false (no extra choice to answer), the card still shows.

const UI := preload("res://scripts/ui_kit.gd")
const W := preload("res://scripts/ui_widgets.gd")

const CHOICES := ["Play again", "Leave"]

static var allow_retry := true
static var last_card := ""        # "start" / "results" (tests read this)
static var last_title := ""
static var last_lines: Array = []


static func _card() -> Card:
	var hud = Game.hud
	if hud == null:
		return null
	var c = hud.root.get_node_or_null("MinigameCard")
	if c == null:
		c = Card.new()
		c.name = "MinigameCard"
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.anchor(c, 0.5, 0.5, -460, -20, 920, 220)   # below the title card + a pushed-down toast
		hud.root.add_child(c)
		# above the gameplay HUD, under the dialog box / menus
		hud.root.move_child(c, hud.hud_layer.get_index() + 1)
	return c


## Start banner. `controls`: [[action, label], ...] drawn as button glyphs.
static func start(title: String, goal: String, controls: Array = [], dur: float = 3.2) -> void:
	last_card = "start"
	last_title = title
	last_lines = [goal]
	var c := _card()
	if c == null:
		return
	# start card sits low (Wren stays visible mid-screen while she plays)
	UI.anchor(c, 0.5, 1.0, -460, -340, 920, 184)
	c.show_card(title, [goal], controls, dur, false)
	UI.play_ui("open")


## The HUD score / timer widget (top centre, under the objective).
static func score(text: String) -> void:
	if Game.hud != null:
		Game.hud.set_timer(text)


static func clear() -> void:
	score("")
	var c := _card()
	if c != null:
		c.hide_card()


## Results card. info keys (all optional): score, best, new_best (bool), reward, won (bool), note.
## Returns true when the player picks "Play again" (only asked when `retry`).
static func results(title: String, info: Dictionary, retry: bool = true) -> bool:
	score("")
	var lines: Array = []
	if info.has("score"):
		lines.append("Score:  " + str(info["score"]))
	if info.has("best") and str(info["best"]) != "":
		lines.append(("NEW BEST!  " if bool(info.get("new_best", false)) else "Best:  ") + str(info["best"]))
	if info.has("reward") and str(info["reward"]) != "":
		lines.append("Reward:  " + str(info["reward"]))
	if info.has("note") and str(info["note"]) != "":
		lines.append(str(info["note"]))
	for i in lines.size():
		lines[i] = Game.fmt(str(lines[i]))   # "{cur}" and button names
	last_card = "results"
	last_title = title
	last_lines = lines
	var won := bool(info.get("won", true))
	var c := _card()
	if c != null:
		UI.anchor(c, 0.5, 0.5, -460, -20, 920, 220)   # results: centre, below the title card + toast
		c.show_card(title + ("  -  Well done!" if won else "  -  Nice try!"), lines, [], 0.0 if retry and allow_retry else 3.5, true)
	if not retry or not allow_retry or Game.hud == null:
		return false
	var r: int = await Game.ask(title, "Play again?", CHOICES)
	if c != null and is_instance_valid(c):
		c.hide_card()
	return r == 0


## The card itself: a navy panel with a gold rim (same look as the pause menu).
class Card extends Control:
	var title := ""
	var lines: Array = []
	var glyphs: Array = []
	var life := 0.0
	var is_result := false
	var tw: Tween

	func show_card(t: String, l: Array, g: Array, dur: float, res: bool) -> void:
		title = t
		lines = l
		glyphs = g
		is_result = res
		life = dur
		visible = true
		if tw != null and tw.is_valid():
			tw.kill()
		modulate.a = 0.0
		scale = Vector2(0.94, 0.94)
		pivot_offset = size * 0.5
		tw = create_tween().set_parallel(true)
		tw.tween_property(self, "modulate:a", 1.0, 0.25)
		tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		queue_redraw()

	func hide_card() -> void:
		life = 0.0
		if not visible:
			return
		if tw != null and tw.is_valid():
			tw.kill()
		tw = create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.3)
		tw.tween_callback(func() -> void:
			visible = false
			if Game.hud != null:
				Game.hud.prompt_pill.modulate.a = 1.0)

	func _process(delta: float) -> void:
		if not visible:
			return
		# never over the pause menu / title screen
		var h = Game.hud
		if h != null and (h.menu_open or h.title_open):
			modulate.a = 0.0
		# the card owns the lower middle while it shows: the prompt pill steps aside
		if h != null:
			h.prompt_pill.modulate.a = 0.0
		if life > 0.0:
			life -= delta
			if life <= 0.0:
				hide_card()

	func _draw() -> void:
		var f := UI.font()
		var ft := UI.font_title()
		var lh := 37.0   # TV pass: bigger lines
		var h := 92.0 + lines.size() * lh + (52.0 if not glyphs.is_empty() else 0.0)
		var r := Rect2(Vector2(0, 0), Vector2(size.x, h))
		UI.draw_rr(self, r.grow(5), UI.GOLD if is_result else UI.CREAM, 22.0)
		UI.draw_rr(self, r, UI.NAVY_SOLID, 18.0)
		UI.draw_text(self, f, Vector2(0, 24), "RESULTS" if is_result else "MINIGAME", 20, UI.SKY, 6, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var tfs := 48
		while tfs > 28 and ft.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x > size.x - 40:
			tfs -= 2
		UI.draw_text(self, ft, Vector2(0, 70), title, tfs, Color("fff7e0"), 11, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var y := 70.0 + lh + 2.0
		for ln in lines:
			var s := str(ln)
			var fs := 30
			while fs > 20 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 40:
				fs -= 1
			var col := UI.GOLD if s.begins_with("NEW BEST") or s.begins_with("Reward") else Color.WHITE
			UI.draw_text(self, f, Vector2(0, y), s, fs, col, 8, HORIZONTAL_ALIGNMENT_CENTER, size.x)
			y += lh
		if not glyphs.is_empty():
			var gh := 36.0
			var gfs := 25
			var total := 0.0
			for it in glyphs:
				total += UI.glyph_width(str(it[0]), gh) + 8.0 + f.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, gfs).x + 26.0
			total -= 26.0
			var x := (size.x - total) * 0.5
			var cy := y + 6.0
			for it in glyphs:
				x += UI.draw_glyph(self, str(it[0]), Vector2(x, cy), gh) + 8.0
				UI.draw_text(self, f, Vector2(x, cy + f.get_ascent(gfs) * 0.5 - 3.0), str(it[1]), gfs, Color.WHITE, 7)
				x += f.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, gfs).x + 26.0
