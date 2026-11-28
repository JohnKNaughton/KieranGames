extends RefCounted
## Wren's house + Decorate mode checks (photo agent). Driven by side_steps.gd:
##   await preload("res://scripts/decor_steps.gd").run(T)
## Door warp, starter room, place / move / rotate / remove, Decorate-mode
## pick-up, save/load persistence, junk-data safety, catalogue purchases.


static func run(T) -> void:
	var h = Game.main.home.get_node_or_null("WrenHouse") if Game.main and Game.main.home else null
	T.check("decor: Wren's house interior built", h != null and h.root != null)
	if h == null:
		return
	var p = Game.player
	var flags0: Dictionary = Game.flags.duplicate(true)
	var glass0: int = Game.glass
	T.tp(h.door_pos() + Vector3(0, 0.3, 0.6))
	await T.frames(3)
	h.enter()
	await T.wait(1.3)
	await T.idle()
	await T.wait(0.4)
	T.check("decor: front door takes Wren inside", h.is_inside(p.global_position) and p.is_on_floor(), str(p.global_position))
	T.check("decor: starter room (bed, table, rug, shelves)", h.at(0, 0) == "bed" and h._index("table") >= 0 and h._index("rug") >= 0 and h._index("shelves") >= 0)
	Game.set_flag("sigil_galecrag")
	T.check("decor: earned trophy shows in storage", h.owned("trophy_galecrag") and "trophy_galecrag" in h.storage())
	var okp: bool = h.place("trophy_galecrag", 0, 6, 0)
	T.check("decor: place a trophy on the grid", okp and h.at(0, 6) == "trophy_galecrag" and h.nodes.has("trophy_galecrag"))
	T.check("decor: can't stack on the bed", not h.move("trophy_galecrag", 0, 0))
	var okm: bool = h.move("trophy_galecrag", 2, 6, 1)
	T.check("decor: move + rotate", okm and h.at(2, 6) == "trophy_galecrag" and h.at(0, 6) == "" and int(h.layout()[h._index("trophy_galecrag")][3]) == 1)
	h.decorate(true)
	await T.frames(2)
	h.cursor = Vector2i(2, 6)
	h.action_ok()
	var held_ok: bool = h.held == "trophy_galecrag"
	h.cursor = Vector2i(4, 6)
	h.action_rotate()
	h.action_ok()
	h.decorate(false)
	await T.frames(2)
	T.check("decor: Decorate mode picks up, rotates and places", held_ok and h.held == "" and h.at(4, 6) == "trophy_galecrag" and Game.lock_count == 0)
	# --- persistence through a real save file + reload of the flags
	var sp: String = Game.SAVE_PATH
	var se: bool = Game.save_enabled
	var st: bool = Game.started
	Game.SAVE_PATH = "user://decor_test_save.json"
	Game.save_enabled = true
	Game.started = true
	Game.save_game()
	var d: Dictionary = Game._read_save()
	Game.SAVE_PATH = sp
	Game.save_enabled = se
	Game.started = st
	var before: Array = h.layout()
	h.remove("trophy_galecrag")
	Game.flags = Game._sv_dict(d, "flags")
	h.load_layout()
	h.rebuild()
	T.check("decor: layout persists through save/load", h.layout() == before and h.at(4, 6) == "trophy_galecrag" and h.nodes.size() == before.size(), "%s vs %s" % [h.layout(), before])
	T.check("decor: remove puts it back in storage", h.remove("trophy_galecrag") and h.at(4, 6) == "" and "trophy_galecrag" in h.storage())
	Game.flags["decor_layout"] = [[1, 2], ["nope", 0, 0, 0], ["bed", "x", 0, 0], ["table", 99, 99, 0], ["fern", 5, 5, 0], "junk"]
	h.load_layout()
	h.rebuild()
	T.check("decor: junk layout data is skipped safely", h.layout().is_empty())
	Game.flags["decor_layout"] = "garbage"
	h.load_layout()
	T.check("decor: unreadable layout falls back to the starter room", h.at(0, 0) == "bed")
	h.rebuild()
	# --- the catalogue
	Game.glass = 100
	var okb: bool = h.buy("fern")
	T.check("decor: catalogue buys decor for rubies", okb and Game.glass == 85 and h.owned("fern") and "fern" in h.storage())
	Game.glass = 5
	T.check("decor: no sale without the rubies", not h.buy("piano") and Game.glass == 5 and not h.owned("piano"))
	Game.glass = 50
	T.answers = [0, 6]   # first item (Pickle Barrel, 10), then Close
	h.shop()
	await T.idle()
	T.answers.clear()
	T.check("decor: catalogue dialog sells the first item", h.owned("barrel") and Game.glass == 40, str(Game.glass))
	h.leave()
	await T.wait(1.0)
	await T.idle()
	T.check("decor: door takes Wren back outside", not h.is_inside(p.global_position))
	Game.flags = flags0
	Game.glass = glass0
	h.load_layout()
	h.rebuild()
	for ext in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://decor_test_save.json" + ext))
