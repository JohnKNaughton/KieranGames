extends CanvasLayer
## POWER SNACKS draft screen (UPGRADES): "PICK A SNACK!"
##   var d = load("res://scripts/bs_draft.gd").new(); main.add_child(d)
##   d.open(main, kind, opts)          kind: "start" (run start: resets the run's snacks) | "clear"
##   var picked: Array = await d.done  (the snack ids eaten; the draft applies them itself)
## opts (all optional): pads (bs_pause Pads; else the draft polls its own), cards (3), rerolls (0),
##   unlocked ([] META unlock ids), double (true/false; default: after M3 and M5, else 25% on
##   "clear" rounds; double_first makes the "start" draft double), luck_rare / luck_sloppy (weight
##   bonuses), mission (int, default main.mission_idx), apply (true), seed (int),
##   start_snacks ([] ids given free before the vote, e.g. a META perk).
## META: if res://scripts/bs_meta.gd has `static func draft_opts() -> Dictionary` with
##   unlocked_snacks / cards / rerolls / start_snacks, they are merged in (opts win).
## Voting: every party device gets a cursor in its slot colour. ◀▶ move, ✕ (ok) locks your
##   vote, ○ (back) unlocks. A REROLL tile shows while rerolls remain. When everyone has locked
##   (or 20 s after the first lock) the votes are counted: most votes wins, a tie spins the wheel.
## Tests: d.pads.press(device, "ok"), d.vote(device, idx), d.state, d.hand, d.votes, d.tally().

signal done(picked: Array)

const Snacks = preload("res://scripts/bs_snacks.gd")
const UI = preload("res://scripts/ui_kit.gd")
const PAUSE = preload("res://scripts/bs_pause.gd")
const SLOT_COLORS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]
const CARD := Vector2(290, 450)   # TV-readable text (QA3): wider + taller cards
const AUTO_LOCK := 20.0
const IDLE_TIMEOUT := 30.0   # nobody pressed anything: everyone's current pick locks in (like the dare card's TIMEOUT)
const TAG_COL := {"bullet": Color("ffb03a"), "defence": Color("6ad0ff"), "coop": Color("ff7ad9"), "chaos": Color("b07aff"),
	"grenade": Color("7dff4f"), "vehicle": Color("c0c0d0"), "move": Color("5ed4c0"), "captive": Color("ffd23f"),
	"spicy": Color("ff3b3b"), "draft": Color("f4efe2"), "fusion": Color("ffd23f")}

var main: Node = null
var pads = null
var _own_pads := false
var kind := "clear"
var state := "idle"          # idle | intro | vote | wheel | reveal | outro | closed
var hand: Array = []         # snack ids on the table
var voters: Array = []       # [{device, slot, color, cur, locked}]
var picks_left := 1
var double := false
var rerolls := 0
var picked: Array = []
var unlocked: Array = []
var mission := 1
var apply := true
var rng := RandomNumberGenerator.new()
var winner := -1             # index into hand (or hand.size() = reroll)
var wheel_opts: Array = []   # tied indices
var _wheel_t := 0.0
var _wheel_land := 0.0
var _t := 0.0
var _st := 0.0               # time in state
var _lock_t := -1.0
var _ctl: Control
var _pop := {}               # index -> bounce amount
var _round := 0


func _init() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_STOP
	_ctl.draw.connect(_draw_all)
	add_child(_ctl)


func open(m: Node, p_kind: String = "clear", opts: Dictionary = {}) -> void:
	main = m
	kind = p_kind
	var o := _meta_opts()
	o.merge(opts, true)
	if o.has("seed"):
		rng.seed = int(o["seed"])
	else:
		rng.randomize()
	pads = o.get("pads", null)
	if pads == null:
		pads = PAUSE.Pads.new()
		_own_pads = true
	unlocked = (o.get("unlocked", o.get("unlocked_snacks", [])) as Array).duplicate()
	mission = int(o.get("mission", main.mission_idx if main != null else 1))
	luck = {"luck_rare": float(o.get("luck_rare", 0.0)), "luck_sloppy": float(o.get("luck_sloppy", 0.0))}
	apply = bool(o.get("apply", true))
	if kind == "start" and apply and main != null:
		Snacks.reset(main)
	var fx := Snacks.fx(main) if main != null else null
	var extra_cards := int(fx.level("draft_cards")) if fx != null else 0
	var extra_rr := int(fx.level("draft_rerolls")) if fx != null else 0
	rerolls = int(o.get("rerolls", 0)) + extra_rr
	if o.has("double"):
		double = bool(o["double"])
	elif kind == "clear":
		double = mission == 3 or mission == 5 or rng.randf() < 0.25
	else:
		double = bool(o.get("double_first", false))   # META perk: the run-start draft picks two
	picks_left = 2 if double else 1
	if apply and main != null:
		for sid in o.get("start_snacks", []):
			if Snacks.exists(String(sid)) and not Snacks.owned(main).has(String(sid)):
				Snacks.give(main, String(sid))
	_ncards = clampi(int(o.get("cards", 3)) + extra_cards, 1, 5)
	# opened mid-play (e.g. on mission_begun)? freeze the world so ✕ votes don't make heroes jump
	if main != null and main.get("state") == "playing" and not bool(main.paused):
		main.paused = true
		_paused_world = true
	_make_voters()
	_deal()
	_set_state("intro")
	if main != null:
		main.play_sfx("coin")


var _ncards := 3
var _paused_world := false
var _wheel_tick := 0            # AUDIO: last tick notch of the tie wheel
var _dinged := false
var luck := {}


func _meta_opts() -> Dictionary:
	var path := "res://scripts/bs_meta.gd"
	if not ResourceLoader.exists(path):
		return {}
	var scr = load(path)
	if scr == null:
		return {}
	# static func draft_opts() on the script (no instance needed)
	if (scr as Script).get_script_method_list().any(func(md): return String(md["name"]) == "draft_opts"):
		var r = scr.call("draft_opts")
		if r is Dictionary:
			return (r as Dictionary).duplicate(true)
	return {}


func _make_voters() -> void:
	voters.clear()
	var party: Array = main.party if main != null and main.get("party") != null else []
	for e in party:
		var slot := int(e.get("slot", 0))
		voters.append({"device": int(e.get("device", -1)), "slot": slot, "color": e.get("color", SLOT_COLORS[slot % 4]), "cur": 0, "locked": false})
	if voters.is_empty():
		voters.append({"device": -1, "slot": 0, "color": SLOT_COLORS[0], "cur": 0, "locked": false})
	# spread starting cursors so everyone sees their own
	for i in voters.size():
		voters[i]["cur"] = i % maxi(1, _ncards)


func _owned() -> Array:
	var own: Array = Snacks.owned(main) if main != null else []
	own = own.duplicate()
	own.append_array(picked if not apply else [])
	return own


func _deal() -> void:
	var np: int = maxi(1, voters.size())
	var own := _owned()
	hand = Snacks.roll(_ncards, own, unlocked, np, rng, mission, luck)
	# a fresh fusion always gets a seat at the table
	_pop.clear()
	for i in hand.size():
		_pop[i] = 1.0
	for v in voters:
		v["locked"] = false
		v["cur"] = mini(int(v["cur"]), maxi(0, _tiles() - 1))
	_lock_t = -1.0
	winner = -1


func _tiles() -> int:
	return hand.size() + (1 if rerolls > 0 else 0)


func _set_state(s: String) -> void:
	state = s
	_st = 0.0
	_idle = 0.0


var _idle := 0.0   # s since any voter pressed anything (IDLE_TIMEOUT)


# ---------------------------------------------------------------- input / flow

func vote(device: int, idx: int, lock: bool = true) -> void:
	for v in voters:
		if int(v["device"]) == device:
			v["cur"] = clampi(idx, 0, maxi(0, _tiles() - 1))
			v["locked"] = lock


func tally() -> Dictionary:
	var c := {}
	for v in voters:
		if bool(v["locked"]):
			c[int(v["cur"])] = int(c.get(int(v["cur"]), 0)) + 1
	return c


## the indices with the most votes
func leaders() -> Array:
	var c := tally()
	var best := 0
	for k in c.keys():
		best = maxi(best, int(c[k]))
	var out: Array = []
	for k in c.keys():
		if int(c[k]) == best and best > 0:
			out.append(int(k))
	out.sort()
	return out


func _process(delta: float) -> void:
	if state == "idle" or state == "closed":
		return
	_t += delta
	_st += delta
	if _own_pads:
		pads.poll(delta)
	for k in _pop.keys():
		_pop[k] = maxf(0.0, float(_pop[k]) - delta * 3.0)
	match state:
		"intro":
			# AUDIO: one card flip per card as they deal in
			var fk := int(_st / 0.12)
			if (_st - delta <= 0.0 or fk != int((_st - delta) / 0.12)) and fk < _tiles():
				_sfx("card_flip")
			if _st > 0.7:
				_set_state("vote")
		"vote":
			_step_vote(delta)
		"wheel":
			var notch := int(_wheel_angle() / (TAU / 12.0))
			if notch != _wheel_tick and _st < _wheel_land:
				_wheel_tick = notch
				_sfx("wheel_tick")
			if _st >= _wheel_land and not _dinged:
				_dinged = true
				_sfx("wheel_ding")
			if _st >= _wheel_land + 0.6:
				_resolve(winner)
		"reveal":
			if _st > 1.25:
				_after_reveal()
		"outro":
			if _st > 0.35:
				_close()
	_ctl.queue_redraw()


func _step_vote(delta: float) -> void:
	var n := _tiles()
	if n <= 0:
		_close()
		return
	_idle += delta
	for v in voters:
		for k in ["left", "right", "up", "down", "ok", "back"]:
			if pads.p(int(v["device"]), k) or (pads.has_method("held") and pads.held(int(v["device"]), k)):
				_idle = 0.0   # still browsing: the idle timer starts over
	for v in voters:
		var dv := int(v["device"])
		if pads.p(dv, "back") and bool(v["locked"]):
			v["locked"] = false
			_sfx("ui_back")
			continue
		if bool(v["locked"]):
			continue
		if pads.has_method("connected") and not pads.connected(dv):
			v["locked"] = true   # pad unplugged: their current pick counts, the vote can't stall
			if _lock_t < 0.0:
				_lock_t = 0.0
			continue
		if pads.p(dv, "left"):
			v["cur"] = (int(v["cur"]) - 1 + n) % n
			_pop[int(v["cur"])] = 0.5
			_sfx("ui_move")
		elif pads.p(dv, "right"):
			v["cur"] = (int(v["cur"]) + 1) % n
			_pop[int(v["cur"])] = 0.5
			_sfx("ui_move")
		elif pads.p(dv, "ok"):
			v["locked"] = true
			_pop[int(v["cur"])] = 1.0
			_sfx("vote_lock")
			if _lock_t < 0.0:
				_lock_t = 0.0
	if _lock_t >= 0.0:
		_lock_t += delta
		if _lock_t > AUTO_LOCK:
			for v in voters:
				v["locked"] = true
	elif _idle > IDLE_TIMEOUT:
		for v in voters:
			v["locked"] = true   # an idle couch: the highlighted snacks win, the run goes on
	var all := true
	for v in voters:
		if not bool(v["locked"]):
			all = false
	if all:
		_count()


func _count() -> void:
	var ls := leaders()
	if ls.is_empty():
		return
	if ls.size() == 1:
		_resolve(int(ls[0]))
		return
	wheel_opts = ls
	winner = int(ls[rng.randi() % ls.size()])
	# the wheel: 3-4 full turns, landing on the winner's wedge
	var wi := wheel_opts.find(winner)
	var wedge := TAU / float(wheel_opts.size())
	_wheel_land = 2.2
	_wheel_t = TAU * float(3 + rng.randi() % 2) + wedge * (float(wi) + 0.5)
	_wheel_tick = 0
	_dinged = false
	_set_state("wheel")
	_sfx("wheel_tick")


func _wheel_angle() -> float:
	var k := clampf(_st / _wheel_land, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	return _wheel_t * e


func _resolve(idx: int) -> void:
	winner = idx
	if idx >= hand.size():
		# REROLL won
		rerolls -= 1
		_sfx("ui_ok")
		_deal()
		_set_state("intro")
		return
	var id := String(hand[idx])
	picked.append(id)
	if apply and main != null:
		Snacks.give(main, id)
	_sfx("chomp")
	if main != null and main.get("shake") != null:
		pass
	_set_state("reveal")


func _after_reveal() -> void:
	picks_left -= 1
	if picks_left > 0:
		_round += 1
		_deal()
		if hand.is_empty():
			_set_state("outro")
			return
		_set_state("intro")
		return
	_set_state("outro")


func _close() -> void:
	if state == "closed":
		return
	state = "closed"
	if _paused_world and main != null and is_instance_valid(main):
		main.paused = false
	done.emit(picked.duplicate())
	queue_free()


func _sfx(id: String) -> void:
	if main != null and main.has_method("play_sfx"):
		main.play_sfx(id)


# ---------------------------------------------------------------- drawing

func _card_rect(i: int, n: int, vs: Vector2) -> Rect2:
	var sc := minf(1.0, (vs.x - 80.0) / (n * (CARD.x + 26.0)))
	var w := CARD.x * sc
	var h := CARD.y * sc
	var gap := 26.0 * sc
	var total := n * w + (n - 1) * gap
	var x := vs.x * 0.5 - total * 0.5 + i * (w + gap)
	return Rect2(x, vs.y * 0.5 - h * 0.5 + 44.0, w, h)


func _draw_all() -> void:
	var c := _ctl
	var vs := c.get_viewport_rect().size
	var f := UI.font_title()
	var fr := UI.font()
	var a := clampf(_st * 4.0, 0.0, 1.0) if state == "intro" and _round == 0 else 1.0
	if state == "outro":
		a = clampf(1.0 - _st * 3.0, 0.0, 1.0)
	# backdrop: dark goo with slow sunburst stripes
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.04, 0.03, 0.1, 0.9 * a))
	var ctr := vs * 0.5
	for i in 16:
		var ang := _t * 0.15 + TAU * float(i) / 16.0
		var pts := PackedVector2Array([ctr, ctr + Vector2(cos(ang), sin(ang)) * vs.x, ctr + Vector2(cos(ang + 0.12), sin(ang + 0.12)) * vs.x])
		c.draw_colored_polygon(pts, Color(0.6, 1.0, 0.3, 0.045 * a))
	# title
	var title := "DOUBLE SNACK!" if double else "PICK A SNACK!"
	if double:
		title += "  (%d/2)" % (2 - picks_left + 1)
	var bounce := 1.0 + maxf(0.0, 0.35 - _st) * 1.6 if state == "intro" else 1.0 + sin(_t * 3.0) * 0.02
	var ty := 160.0
	c.draw_set_transform(Vector2(vs.x * 0.5, ty) * (1.0 - bounce), sin(_t * 2.0) * 0.015, Vector2(bounce, bounce))
	UI.draw_text(c, f, Vector2(0, ty), title, 64, Color(Color("9bff3a"), a), 14, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sub := "Everyone votes!  ◀ ▶ choose   ✕ lock in   ○ change your mind" if voters.size() > 1 else "◀ ▶ choose   ✕ eat it!"
	UI.draw_text(c, fr, Vector2(0, ty + 36.0), sub, 24, Color(1, 1, 1, 0.8 * a), 5, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	var n := _tiles()
	for i in n:
		var r := _card_rect(i, n, vs)
		var lift := float(_pop.get(i, 0.0)) * 14.0
		var hot := false
		for v in voters:
			if int(v["cur"]) == i and state == "vote":
				hot = true
		if hot:
			lift += 10.0 + sin(_t * 6.0) * 3.0
		if state == "intro":
			var k := clampf((_st - 0.08 * i) / 0.4, 0.0, 1.0)
			lift -= (1.0 - (1.0 - pow(1.0 - k, 3.0))) * vs.y
		var dim := 1.0
		if state in ["reveal", "wheel"] and i != winner and not (state == "wheel" and wheel_opts.has(i)):
			dim = 0.35
		if state == "reveal" and i == winner:
			var s := 1.0 + minf(_st, 0.3) * 0.5
			r = Rect2(r.get_center() - r.size * s * 0.5, r.size * s)
			lift += 20.0
		r.position.y -= lift
		if i >= hand.size():
			_draw_reroll(r, dim * a)
		else:
			_draw_card(String(hand[i]), r, dim * a, hot)
		# voter cursors under the card
		_draw_cursors(i, r)
	if state == "wheel":
		_draw_wheel(vs)
	if state == "reveal" and winner >= 0 and winner < hand.size():
		var s2 := Snacks.get_s(String(hand[winner]))
		var k2 := clampf(_st * 3.0, 0.0, 1.0)
		UI.draw_text(c, f, Vector2(0, vs.y - 70.0), "NOM!  %s" % s2.get("name", ""), int(44 + 10 * k2), Color(Color("ffd23f"), k2), 10, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if state == "vote" and _lock_t >= 0.0 and voters.size() > 1:
		var left := int(ceil(AUTO_LOCK - _lock_t))
		if left <= 10:
			UI.draw_text(c, f, Vector2(0, vs.y - 40.0), "Hurry up! %d" % left, 30, Color(1, 0.6, 0.6), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _draw_card(id: String, r: Rect2, a: float, hot: bool) -> void:
	var c := _ctl
	var s := Snacks.get_s(id)
	var rar := String(s.get("rarity", "common"))
	var rc: Color = Snacks.RARITY_COL.get(rar, Color.WHITE)
	var fusion := Snacks.is_fusion(id)
	var sc := r.size.x / CARD.x
	# shadow + frame (+ a soft glow while someone's cursor is on it)
	UI.draw_rr(c, Rect2(r.position + Vector2(6, 10), r.size), Color(0, 0, 0, 0.45 * a), 22)
	if hot:
		UI.draw_rr(c, r.grow(12.0 + sin(_t * 6.0) * 2.0), Color(1, 1, 1, 0.35 * a), 30)
	UI.draw_rr(c, r.grow(4.0), Color(rc.darkened(0.5), a), 24)
	UI.draw_rr(c, r, Color(rc, a), 22)
	var inner := r.grow(-9.0 * sc)
	UI.draw_rr(c, inner, Color(Color("1a1630"), a), 16)
	if rar == "sloppy":
		# dripping gold goo along the top edge
		for k in 7:
			var x := r.position.x + r.size.x * (0.1 + 0.13 * k)
			var ln := (18.0 + 14.0 * sin(float(k) * 2.1 + _t * 1.5)) * sc
			c.draw_rect(Rect2(x - 5.0 * sc, r.position.y, 10.0 * sc, ln), Color(Color("ffd23f"), a))
			c.draw_circle(Vector2(x, r.position.y + ln), 7.0 * sc, Color(Color("ffd23f"), a))
			c.draw_circle(Vector2(x - 2.0 * sc, r.position.y + ln - 2.0 * sc), 2.5 * sc, Color(1, 1, 0.85, a))
	var f := UI.font_title()
	var fr := UI.font()
	# rarity ribbon
	var rib := "FUSION!" if fusion else rar.to_upper()
	UI.draw_text(c, f, Vector2(inner.position.x, inner.position.y + 26.0 * sc), rib, int(22 * sc), Color(rc.lightened(0.3), a), 5, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x)
	# icon on a plate
	var ic := Vector2(inner.get_center().x, inner.position.y + 104.0 * sc)
	var wob := sin(_t * 2.5 + r.position.x) * 3.0
	c.draw_circle(ic + Vector2(0, 6.0 * sc), 64.0 * sc, Color(0, 0, 0, 0.35 * a))
	c.draw_circle(ic, 62.0 * sc, Color(Color("f4efe2"), a))
	c.draw_circle(ic, 52.0 * sc, Color(Color("e0d8c8"), a))
	Snacks.draw_icon(c, id, ic + Vector2(0, wob), 44.0 * sc, a)
	# name
	var y := inner.position.y + 186.0 * sc
	y = _wrap(String(s.get("name", id)), Vector2(inner.position.x + 8.0, y), inner.size.x - 16.0, int(30 * sc), Color(1, 1, 1, a), f, 2, 6)
	# joke + effect
	y += 4.0 * sc
	y = _wrap(String(s.get("joke", "")), Vector2(inner.position.x + 10.0, y), inner.size.x - 20.0, int(21 * sc), Color(1, 0.85, 0.6, a), fr, 2, 3)
	y += 6.0 * sc
	_wrap(String(s.get("fx", "")), Vector2(inner.position.x + 10.0, y), inner.size.x - 20.0, int(22 * sc), Color(0.75, 1.0, 0.75, a), fr, 3, 3)
	# tag chips
	var tags: Array = s.get("tags", [])
	var tx := inner.position.x + 8.0
	var tyy := inner.end.y - 30.0 * sc
	for t in tags:
		var tw := fr.get_string_size(String(t), HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * sc)).x + 12.0
		if tx + tw > inner.end.x - 4.0:
			break
		var tc: Color = TAG_COL.get(String(t), Color.WHITE)
		UI.draw_rr(c, Rect2(tx, tyy, tw, 23.0 * sc), Color(tc, 0.85 * a), 8)
		c.draw_string(fr, Vector2(tx + 6.0, tyy + 17.5 * sc), String(t), HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * sc), Color(0.08, 0.05, 0.12, a))
		tx += tw + 5.0
	if bool(s.get("coop", false)):
		UI.draw_text(c, f, Vector2(inner.end.x - 72.0 * sc, inner.position.y + 26.0 * sc), "CO-OP", int(17 * sc), Color(Color("ff7ad9"), a), 4)
	# owned count
	var have := Snacks.count_of(_owned(), id)
	if have > 0:
		UI.draw_text(c, f, Vector2(inner.position.x + 10.0, inner.position.y + 26.0 * sc), "x%d" % (have + 1), int(21 * sc), Color(1, 1, 1, a), 4)


func _draw_reroll(r: Rect2, a: float) -> void:
	var c := _ctl
	var sc := r.size.x / CARD.x
	var rr := Rect2(r.position + Vector2(r.size.x * 0.15, r.size.y * 0.2), r.size * Vector2(0.7, 0.55))
	UI.draw_rr(c, rr, Color(Color("2a2448"), a), 20)
	c.draw_rect(rr, Color(1, 1, 1, 0.5 * a), false, 3.0)
	var ctr := rr.get_center() - Vector2(0, 20.0 * sc)
	for k in 3:
		var ang := _t * 2.0 + TAU * k / 3.0
		c.draw_arc(ctr, 34.0 * sc, ang, ang + 1.6, 12, Color(Color("9bff3a"), a), 7.0 * sc)
	UI.draw_text(c, UI.font_title(), Vector2(rr.position.x, rr.end.y - 46.0 * sc), "REROLL", int(26 * sc), Color(1, 1, 1, a), 6, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
	UI.draw_text(c, UI.font(), Vector2(rr.position.x, rr.end.y - 18.0 * sc), "%d left" % rerolls, int(20 * sc), Color(1, 1, 1, 0.8 * a), 4, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)


func _draw_cursors(i: int, r: Rect2) -> void:
	var c := _ctl
	var here: Array = []
	for v in voters:
		if int(v["cur"]) == i:
			here.append(v)
	if here.is_empty():
		return
	var f := UI.font_title()
	var w := 52.0
	var x0 := r.get_center().x - (here.size() * w + (here.size() - 1) * 6.0) * 0.5
	var y := r.end.y + 16.0
	for k in here.size():
		var v: Dictionary = here[k]
		var col: Color = v["color"]
		var lk := bool(v["locked"])
		var x := x0 + k * (w + 6.0)
		var bob := 0.0 if lk else sin(_t * 7.0 + k) * 3.0
		var tri := PackedVector2Array([Vector2(x + w * 0.5, y - 10.0 + bob), Vector2(x + w * 0.5 - 9.0, y + 2.0 + bob), Vector2(x + w * 0.5 + 9.0, y + 2.0 + bob)])
		c.draw_colored_polygon(tri, col)
		var br := Rect2(x, y + bob, w, 34.0)
		UI.draw_rr(c, br.grow(3.0), Color(0.08, 0.05, 0.12), 12)
		UI.draw_rr(c, br, col if lk else col.darkened(0.45), 10)
		UI.draw_text(c, f, Vector2(x, y + 25.0 + bob), ("✓P%d" if lk else "P%d") % (int(v["slot"]) + 1), 23, Color.WHITE, 5, HORIZONTAL_ALIGNMENT_CENTER, w)


func _draw_wheel(vs: Vector2) -> void:
	var c := _ctl
	var ctr := Vector2(vs.x * 0.5, vs.y * 0.5 + 10.0)
	var rad := minf(vs.y * 0.3, 210.0)
	c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.45))
	var n := wheel_opts.size()
	var wedge := TAU / float(n)
	var rot := -_wheel_angle()
	c.draw_circle(ctr + Vector2(0, 10), rad + 14.0, Color(0, 0, 0, 0.5))
	c.draw_circle(ctr, rad + 10.0, Color("ffd23f"))
	for k in n:
		var a0 := rot + wedge * k - PI * 0.5
		var pts := PackedVector2Array([ctr])
		for s in 17:
			var aa := a0 + wedge * float(s) / 16.0
			pts.append(ctr + Vector2(cos(aa), sin(aa)) * rad)
		var id := String(hand[int(wheel_opts[k])])
		var col: Color = Snacks.get_s(id).get("col", Color.WHITE)
		c.draw_colored_polygon(pts, col.lerp(Color(0.15, 0.1, 0.3), 0.35 if k % 2 == 0 else 0.15))
		var mid := a0 + wedge * 0.5
		Snacks.draw_icon(c, id, ctr + Vector2(cos(mid), sin(mid)) * rad * 0.62, rad * 0.2)
	c.draw_circle(ctr, 26.0, Color("1a1630"))
	UI.draw_text(c, UI.font_title(), ctr + Vector2(-40, 8), "TIE!", 22, Color.WHITE, 5, HORIZONTAL_ALIGNMENT_CENTER, 80)
	# the pointer at the top
	var tip := ctr + Vector2(0, -rad + 18.0)
	c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-20, -44), tip + Vector2(20, -44)]), Color("ff3b5c"))
	UI.draw_text(c, UI.font_title(), Vector2(0, ctr.y + rad + 60.0), "SPIN THE SNACK WHEEL!", 40, Color("ffd23f"), 10, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _wrap(text: String, at: Vector2, width: float, fs: int, col: Color, f: Font, max_lines: int, outline: int) -> float:
	var words := text.split(" ", false)
	var line := ""
	var y := at.y
	var lines := 0
	for wd in words:
		var tryl := wd if line == "" else line + " " + wd
		if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
			y += fs + 4.0
			UI.draw_text(_ctl, f, Vector2(at.x, y), line, fs, col, outline, HORIZONTAL_ALIGNMENT_CENTER, width)
			lines += 1
			line = wd
			if lines >= max_lines:
				return y
		else:
			line = tryl
	if line != "":
		y += fs + 4.0
		UI.draw_text(_ctl, f, Vector2(at.x, y), line, fs, col, outline, HORIZONTAL_ALIGNMENT_CENTER, width)
	return y
