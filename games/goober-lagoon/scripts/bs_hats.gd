extends RefCounted
## BIOSLOP HATS & SKINS (HATS agent): silly hats + colour swaps per hero, unlocks, the saved picks,
## dressing a hero rig, and the Slop Lab "HATS" page.
##   const Hats = preload("res://scripts/bs_hats.gd")   (or load() at runtime; everything is static)
##
## CATALOG
##   Hats.HATS   [{id, name, how: {...}, blurb}]   "none" first. how:
##       {}                  free from the start
##       {"jars": n}         buy in the Slop Lab (HATS page) with Goo Jars
##       {"clears": n} {"runs": n} {"true_clears": n}   Meta stats (runs won / played / true finale)
##       {"feat": id}        a bs_feats feat done
##       {"friend": id} {"friends": n}   grotto friends found (bs_grotto.gd)
##   Hats.SKINS  [{id, name, how, hue, sat, val}]   "classic" first (the hero's own colours)
##   Hats.hat_ids(), skin_ids(), hat(id), skin(id), hat_name(id), skin_name(id)
##   Hats.is_unlocked(id) (hat or skin),  how_text(id) -> "Beat the game" / "40 JARS" ...
##   Hats.unlocked_hats(), unlocked_skins(),  cost(id),  can_buy(id),  buy(id) -> bool (spends jars)
## PICKS (saved per PLAYER SLOT 0..3 in user://bioslop_hats.json, kill-safe .tmp/.bak; the user's
## Q56 answer): P1's hat + skin follow P1 to any hero, and two players on the same hero can
## wear different hats. Campaign and brawl both dress heroes through apply().
##   Hats.pick(slot) -> {hat, skin}  (locked picks read back as none/classic; bad slot = none)
##   Hats.set_pick(slot, hat, skin),  cycle(slot, "hat"|"skin", dir) -> String (the new id)
##   Hats.slot_of(color) -> int   the slot whose SLOT_COLORS entry this is (-1: none)
##   Hats.save_path (static; tests point it elsewhere),  reload_save(), reset_save(), erase_save()
##   MIGRATION (save version 1 -> 2): v1 saved picks per hero. Each slot starts from the old pick
##   of the hero that slot last played (bs_save.last_hero); slots with no history fall back to
##   P1's. "owned" (bought hats) is untouched; the old "picks" stay in the file, unused.
## DRESSING
##   Hats.apply(rig, hero_id, color)   wear the pick of the slot that owns `color` (every player
##                                     rig is built with its slot colour; bs_heroes.build calls it)
##   Hats.dress(rig, hat_id, skin_id, color)   any hat/skin; "none"/"classic" undo
##   Hats.anchor(rig) -> {pos, scale}  the hat spot on the rig's Head node (head-local)
##   The hat is a child "Hat" of the rig's Head (so Big Head / hurt / spin-outs carry it). Skins
##   recolour the body meshes (slot-colour parts and skin tones stay), cached per hero+skin+slot.
## SLOP LAB page: bs_lab.gd shows PAGES[3] "HATS": Hats.lab_input(lab), Hats.lab_draw(lab).

const HM = preload("res://scripts/bs_hats_models.gd")
const SAVE_VERSION := 2
const SLOT_COLORS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]   # = bs_main.SLOT_COLORS

const HATS := [
	{"id": "none", "name": "No Hat", "how": {}, "blurb": "Just you. Lovely."},
	{"id": "propeller", "name": "Propeller Beanie", "how": {}, "blurb": "Spins when you run. Also when you don't."},
	{"id": "cone", "name": "Traffic Cone", "how": {}, "blurb": "Found it on the beach. Nobody has asked for it back."},
	{"id": "chef", "name": "Tiny Chef Hat", "how": {}, "blurb": "For cooking up trouble. Mostly trouble."},
	{"id": "party", "name": "Party Hat", "how": {}, "blurb": "Every run is a party if you're brave enough."},
	{"id": "crown", "name": "Slop Champ Crown", "how": {"clears": 1}, "blurb": "For heroes who beat the game. Heavy is the head."},
	{"id": "cake", "name": "Birthday Cake", "how": {"runs": 5}, "blurb": "Five runs! Make a wish. Don't sneeze on the candle."},
	{"id": "viking", "name": "Viking Horns", "how": {"feat": "popcorn"}, "blurb": "Pop 500 foes and you've earned some horns."},
	{"id": "fish", "name": "A Fish", "how": {"feat": "friend_deep"}, "blurb": "A gift from the deep. It seems happy up there."},
	{"id": "pip", "name": "Pip Countdown", "how": {"friend": "pip"}, "blurb": "A grotto friend who wanted a better view. T-minus forever."},
	{"id": "halo", "name": "Golden Halo", "how": {"feat": "untouchable"}, "blurb": "Not a single spin-out. Practically an angel."},
	{"id": "stack", "name": "Hat Stack", "how": {"feat": "hat_trick"}, "blurb": "A HAT TRICK. Three hats. Obviously."},
	{"id": "bucket", "name": "Slop Bucket", "how": {"true_clears": 1}, "blurb": "Madame Munch's spare bucket. Still a bit drippy."},
	{"id": "pot", "name": "Cooking Pot", "how": {"jars": 30}, "blurb": "Comes with a spoon. Do not stir the hero."},
	{"id": "duck", "name": "Rubber Duck", "how": {"jars": 40}, "blurb": "Squeak squeak. Your new best friend."},
	{"id": "bunny", "name": "Bunny Ears", "how": {"jars": 50}, "blurb": "Hop to it!"},
	{"id": "tophat", "name": "Fancy Top Hat", "how": {"jars": 60}, "blurb": "Splendid. Absolutely splendid."},
	{"id": "pineapple", "name": "Pineapple", "how": {"jars": 60}, "blurb": "Tropical, spiky, slightly sticky."},
	{"id": "cowboy", "name": "Cowpoke Hat", "how": {"jars": 70}, "blurb": "Yee-haw, slop-pardner."},
	{"id": "pirate", "name": "Pirate Hat", "how": {"jars": 80}, "blurb": "Arr. The skull is friendly. It's smiling."},
	{"id": "unicorn", "name": "Unicorn Horn", "how": {"jars": 90}, "blurb": "Sparkly. Pointy. Magical (probably)."},
	{"id": "wizard", "name": "Wizard Hat", "how": {"jars": 100}, "blurb": "Grants no magic at all. Looks VERY magic."},
]

## hue: where the hero's main colour turns to (the rest of the outfit keeps its offsets).
const SKINS := [
	{"id": "classic", "name": "Classic", "how": {}, "hue": -1.0, "sat": 1.0, "val": 1.0},
	{"id": "berry", "name": "Berry", "how": {}, "hue": 0.92, "sat": 1.05, "val": 1.0},
	{"id": "mint", "name": "Minty", "how": {"friends": 3}, "hue": 0.45, "sat": 0.85, "val": 1.05},
	{"id": "midnight", "name": "Midnight", "how": {"jars": 50}, "hue": 0.68, "sat": 1.0, "val": 0.68},
]

static var save_path := "user://bioslop_hats.json"
static var _data = null
static var _skin_cache := {}


# ------------------------------------------------------------------ catalog

static func hat_ids() -> Array:
	var out: Array = []
	for h in HATS:
		out.append(str(h["id"]))
	return out


static func skin_ids() -> Array:
	var out: Array = []
	for s in SKINS:
		out.append(str(s["id"]))
	return out


static func hat(id: String) -> Dictionary:
	for h in HATS:
		if str(h["id"]) == id:
			return h
	return {}


static func skin(id: String) -> Dictionary:
	for s in SKINS:
		if str(s["id"]) == id:
			return s
	return {}


static func item(id: String) -> Dictionary:
	var h := hat(id)
	return h if not h.is_empty() else skin(id)


static func is_hat(id: String) -> bool:
	return not hat(id).is_empty()


static func hat_name(id: String) -> String:
	return str(hat(id).get("name", "No Hat"))


static func skin_name(id: String) -> String:
	return str(skin(id).get("name", "Classic"))


static func cost(id: String) -> int:
	return int((item(id).get("how", {}) as Dictionary).get("jars", 0))


# ------------------------------------------------------------------ unlocks

static func _meta():
	return load("res://scripts/bs_meta.gd") if ResourceLoader.exists("res://scripts/bs_meta.gd") else null


static func _grotto():
	return load("res://scripts/bs_grotto.gd") if ResourceLoader.exists("res://scripts/bs_grotto.gd") else null


static func is_unlocked(id: String) -> bool:
	var it := item(id)
	if it.is_empty():
		return false
	var how: Dictionary = it.get("how", {})
	if how.is_empty():
		return true
	if how.has("jars"):
		return (_load()["owned"] as Dictionary).has(id)
	var M = _meta()
	if how.has("clears") or how.has("runs") or how.has("true_clears"):
		if M == null:
			return false
		var st: Dictionary = M.stats()
		for key in ["clears", "runs", "true_clears"]:
			if how.has(key):
				return int(st.get(key, 0)) >= int(how[key])
	if how.has("feat"):
		return M != null and bool(M.is_feat_done(str(how["feat"])))
	var G = _grotto()
	if how.has("friend"):
		return G != null and bool(G.is_found(str(how["friend"])))
	if how.has("friends"):
		return G != null and int(G.found_count()) >= int(how["friends"])
	return false


## How to get it, short and couch-readable.
static func how_text(id: String) -> String:
	var how: Dictionary = item(id).get("how", {})
	if how.is_empty():
		return "Free!"
	if how.has("jars"):
		return "%d GOO JARS (Slop Lab)" % int(how["jars"])
	if how.has("clears"):
		return "Beat the game" if int(how["clears"]) == 1 else "Beat the game %d times" % int(how["clears"])
	if how.has("runs"):
		return "Play %d runs" % int(how["runs"])
	if how.has("true_clears"):
		return "Beat the TRUE FINALE"
	if how.has("feat"):
		var F = load("res://scripts/bs_feats.gd") if ResourceLoader.exists("res://scripts/bs_feats.gd") else null
		var f: Dictionary = F.get_feat(str(how["feat"])) if F != null else {}
		return "Feat: %s" % str(f.get("name", how["feat"]))
	if how.has("friend"):
		var G = _grotto()
		var nm := str(how["friend"])
		if G != null and (G.FRIENDS as Dictionary).has(nm):
			nm = str(G.FRIENDS[nm]["name"])
		return "Find %s's grotto" % nm
	if how.has("friends"):
		return "Meet %d grotto friends" % int(how["friends"])
	return "???"


static func unlocked_hats() -> Array:
	var out: Array = []
	for id in hat_ids():
		if is_unlocked(id):
			out.append(id)
	return out


static func unlocked_skins() -> Array:
	var out: Array = []
	for id in skin_ids():
		if is_unlocked(id):
			out.append(id)
	return out


static func can_buy(id: String) -> bool:
	var M = _meta()
	return cost(id) > 0 and not is_unlocked(id) and M != null and int(M.jars()) >= cost(id)


## Spend the jars and own it. False when it isn't for sale, owned already, or too pricey.
static func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	var M = _meta()
	M.add_jars(-cost(id))
	M.save_profile()
	(_load()["owned"] as Dictionary)[id] = true
	_save()
	return true


# ------------------------------------------------------------------ save (per-hero picks)

## The first readable save: the file, then a finished temp (a kill between the two renames),
## then the backup (same pattern as bs_save).
static func _read_raw():
	for p in [save_path, save_path + ".tmp", save_path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Dictionary:
			return raw
	return null


## Deletes the file, its temp and its backup (tests: removing only the file would let the
## loader fall back to the .bak). The cache is dropped too.
static func erase_save() -> void:
	for p in [save_path, save_path + ".tmp", save_path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_data = null


static func _load() -> Dictionary:
	if _data == null:
		_data = {"version": SAVE_VERSION, "owned": {}, "slots": {}, "picks": {}}
		var j = _read_raw()
		if j is Dictionary:
			if j.get("owned") is Dictionary:
				_data["owned"] = j["owned"]
			if j.get("picks") is Dictionary:
				_data["picks"] = j["picks"]
			if j.get("slots") is Dictionary:
				for k in (j["slots"] as Dictionary).keys():
					var v = (j["slots"] as Dictionary)[k]
					if v is Dictionary and str(k).is_valid_int() and int(str(k)) >= 0 and int(str(k)) < 4:
						_data["slots"][str(int(str(k)))] = {"hat": str(v.get("hat", "none")), "skin": str(v.get("skin", "classic"))}
			elif not (_data["picks"] as Dictionary).is_empty():
				_migrate(_data)
	return _data


## v1 -> v2: each slot takes the old pick of the hero it last played; the rest copy P1's.
static func _migrate(d: Dictionary) -> void:
	var old: Dictionary = d["picks"]
	var SAVE = load("res://scripts/bs_save.gd") if ResourceLoader.exists("res://scripts/bs_save.gd") else null
	var slots: Dictionary = d["slots"]
	for s in 4:
		var hid := str(SAVE.last_hero(s)) if SAVE != null else ""
		if old.get(hid) is Dictionary:
			var v: Dictionary = old[hid]
			slots[str(s)] = {"hat": str(v.get("hat", "none")), "skin": str(v.get("skin", "classic"))}
	if not slots.has("0"):
		# nobody has a history: P1 gets the first hero pick that isn't plain
		for hid in old.keys():
			var v2 = old[hid]
			if v2 is Dictionary and (str(v2.get("hat", "none")) != "none" or str(v2.get("skin", "classic")) != "classic"):
				slots["0"] = {"hat": str(v2.get("hat", "none")), "skin": str(v2.get("skin", "classic"))}
				break
	for s in range(1, 4):
		if not slots.has(str(s)) and slots.has("0"):
			slots[str(s)] = (slots["0"] as Dictionary).duplicate()
	d["version"] = SAVE_VERSION
	_save_raw(d)


## Kill-safe like bs_save: write the temp, move the old file to .bak, move the temp in.
static func _save() -> bool:
	return _save_raw(_load())


static func _save_raw(d: Dictionary) -> bool:
	var txt := JSON.stringify(d, "\t")
	var tmp := save_path + ".tmp"
	var bak := save_path + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()
		var dir := DirAccess.open(save_path.get_base_dir())
		if dir != null:
			var moved := true
			if FileAccess.file_exists(save_path):
				if FileAccess.file_exists(bak):
					dir.remove(bak.get_file())
				moved = dir.rename(save_path.get_file(), bak.get_file()) == OK
			if moved and dir.rename(tmp.get_file(), save_path.get_file()) == OK:
				return true
	# the swap failed (Windows: a file held open somewhere): write in place, no stray temp
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var w := FileAccess.open(save_path, FileAccess.WRITE)
	if w == null:
		return false
	w.store_string(txt)
	w.close()
	return true


static func reload_save() -> void:
	_data = null


static func reset_save() -> void:
	_data = {"version": SAVE_VERSION, "owned": {}, "slots": {}, "picks": {}}
	_save()


static func pick(slot: int) -> Dictionary:
	var p: Dictionary = (_load()["slots"] as Dictionary).get(str(slot), {})
	var h := str(p.get("hat", "none"))
	var s := str(p.get("skin", "classic"))
	if not is_hat(h) or not is_unlocked(h):
		h = "none"
	if skin(s).is_empty() or not is_unlocked(s):
		s = "classic"
	return {"hat": h, "skin": s}


static func set_pick(slot: int, hat_id: String, skin_id: String) -> void:
	if slot < 0 or slot > 3:
		return
	(_load()["slots"] as Dictionary)[str(slot)] = {"hat": hat_id, "skin": skin_id}
	_save()


static func slot_of(color: Color) -> int:
	for i in SLOT_COLORS.size():
		if (SLOT_COLORS[i] as Color).is_equal_approx(color):
			return i
	return -1


## Step the slot's hat or skin through what's unlocked; saves and returns the new id.
static func cycle(slot: int, what: String, dir: int) -> String:
	var p := pick(slot)
	var pool: Array = unlocked_hats() if what == "hat" else unlocked_skins()
	var cur := str(p["hat"] if what == "hat" else p["skin"])
	var i := pool.find(cur)
	i = (i + dir + pool.size()) % pool.size() if i >= 0 else 0
	var nxt := str(pool[i])
	if what == "hat":
		set_pick(slot, nxt, str(p["skin"]))
	else:
		set_pick(slot, str(p["hat"]), nxt)
	return nxt


# ------------------------------------------------------------------ dressing

## Wear the pick of the slot this colour belongs to. Safe on anything (no Head = no hat; a
## colour that isn't a slot colour, e.g. a boss or a showcase, stays plain).
static func apply(rig: Node3D, hero_id: String, color: Color) -> Node3D:
	if rig == null or rig.has_meta("bs_dressed"):
		return rig
	var p := pick(slot_of(color))
	if str(p["hat"]) != "none" or str(p["skin"]) != "classic":
		dress(rig, str(p["hat"]), str(p["skin"]), color)
	rig.set_meta("bs_dressed", true)
	return rig


static func dress(rig: Node3D, hat_id: String, skin_id: String, color: Color) -> void:
	if rig == null:
		return
	var head = rig.get("head")
	if not (head is Node3D):
		return
	var old := (head as Node3D).get_node_or_null("Hat")
	if old != null:
		(head as Node3D).remove_child(old)
		old.queue_free()
	if hat_id != "" and hat_id != "none":
		var a := anchor(rig)
		var h: Node3D = HM.build(hat_id)
		h.name = "Hat"
		h.position = a["pos"]
		h.scale = Vector3.ONE * float(a["scale"])
		(head as Node3D).add_child(h)
	_skin(rig, str(rig.get("hero_id")), skin_id, color)
	rig.set_meta("bs_hat", hat_id)
	rig.set_meta("bs_skin", skin_id)


## Per-hero nudges on top of the measured head top (head-local metres / scale multiplier).
const FIT := {
	"brassie": {"y": -0.06, "s": 1.0},
	"blorb": {"y": -0.04},
	"zip": {"y": -0.05},
	"slopling": {"y": -0.03},
}


## The hat spot on the Head node: the top of the head mesh (+ a glass dome), centred, sized to the
## head's width. Falls back to the rig height when a head has no mesh.
static func anchor(rig: Node3D) -> Dictionary:
	var head: Node3D = rig.get("head")
	var box := AABB()
	var got := false
	for nm in ["HeadMesh", "Glass"]:
		var mi := head.get_node_or_null(nm) as MeshInstance3D
		if mi != null and mi.mesh != null:
			var bb: AABB = mi.transform * mi.mesh.get_aabb()
			box = bb if not got else box.merge(bb)
			got = true
	var top := 0.4
	var w := 0.8
	var c := Vector3.ZERO
	if got:
		top = box.end.y
		w = clampf(minf(box.size.x, box.size.z * 1.25), 0.35, 1.3)
		c = box.get_center()
	else:
		var hy: float = head.position.y + float(rig.get("hip_y") if rig.get("hip_y") != null else 0.5)
		top = maxf(0.2, float(rig.get("height") if rig.get("height") != null else 1.7) - hy)
	var fit: Dictionary = FIT.get(str(rig.get("hero_id")), {})
	var s := clampf(w / 0.8, 0.55, 1.35) * float(fit.get("s", 1.0))
	return {"pos": Vector3(c.x, top - 0.05 * s + float(fit.get("y", 0.0)), c.z), "scale": s}


# ------------------------------------------------------------------ skins (vertex-colour swap)

## [hue reference (the main colour, or the accent when the main is grey/white/black), main colour]
static func _hero_main(hero_id: String) -> Array:
	var R = load("res://scripts/bs_roster.gd")
	var e: Dictionary = R.by_id(hero_id) if R.ids().has(hero_id) else {}
	if e.is_empty() and ResourceLoader.exists("res://scripts/bs_meta_heroes.gd"):
		e = load("res://scripts/bs_meta_heroes.gd").entry(hero_id)
	var m: Color = e.get("main", Color("c9973a"))
	var a: Color = e.get("accent", m)
	return [m.h if m.s >= 0.2 else a.h, m]


static func _skin(rig: Node3D, hero_id: String, skin_id: String, color: Color) -> void:
	var sk := skin(skin_id)
	var classic := sk.is_empty() or float(sk.get("hue", -1.0)) < 0.0
	for mi in _body_meshes(rig):
		if not mi.has_meta("bs_skin_orig"):
			if classic:
				continue
			mi.set_meta("bs_skin_orig", mi.mesh)
		var orig: Mesh = mi.get_meta("bs_skin_orig")
		if classic:
			mi.mesh = orig
			continue
		var key := "%d|%s|%s" % [orig.get_instance_id(), skin_id, color.to_html()]
		if not _skin_cache.has(key):
			_skin_cache[key] = _recolour(orig, sk, _hero_main(hero_id), color)
		mi.mesh = _skin_cache[key]


static func _body_meshes(rig: Node) -> Array:
	var out: Array = []
	var stack: Array = [rig]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var nm := str(n.name)
			if not (nm in ["Face", "EyesHurt", "EyesHappy", "Glass", "HatBody", "HatFace"]) and not str(n.get_parent().name) in ["Eyes"]:
				out.append(n)
		for ch in n.get_children():
			if str(ch.name) == "Hat":
				continue
			stack.append(ch)
	return out


static func _recolour(m: Mesh, sk: Dictionary, ref: Array, slot: Color) -> Mesh:
	if not (m is ArrayMesh):
		return m
	var am := m as ArrayMesh
	var out := ArrayMesh.new()
	for si in am.get_surface_count():
		var arr := am.surface_get_arrays(si)
		var cols = arr[Mesh.ARRAY_COLOR]
		if cols is PackedColorArray and (cols as PackedColorArray).size() > 0:
			var src: PackedColorArray = cols
			var nc := PackedColorArray()
			nc.resize(src.size())
			for i in src.size():
				nc[i] = skin_colour(src[i], sk, float(ref[0]), slot, ref[1])
			arr[Mesh.ARRAY_COLOR] = nc
		out.add_surface_from_arrays(am.surface_get_primitive_type(si), arr)
		out.surface_set_material(out.get_surface_count() - 1, am.surface_get_material(si))
	return out


## One vertex colour through a skin. Kept: greys/whites/ink, skin tones, the player's slot colour.
## A grey/white/black main colour (Granny's dress, Rudder's hide) gets tinted instead of rotated.
static func skin_colour(c: Color, sk: Dictionary, ref_h: float, slot: Color, main: Color = Color(0, 0, 0, 0)) -> Color:
	var hue := float(sk.get("hue", -1.0))
	if hue < 0.0:
		return c
	if main.a > 0.0 and main.s < 0.2 and c.s < 0.25 and Vector3(c.r - main.r, c.g - main.g, c.b - main.b).length() < 0.2:
		var tv := clampf(c.v * float(sk.get("val", 1.0)), 0.0, 1.0)
		return Color.from_hsv(hue, 0.42 * float(sk.get("sat", 1.0)) + (0.15 if c.v < 0.35 else 0.0), maxf(tv, 0.22), c.a)
	if c.s < 0.2 or c.v < 0.12:
		return c
	if c.h >= 0.02 and c.h <= 0.12 and c.s <= 0.66 and c.s >= 0.12:
		return c                                               # skin tones (and wood/brown hands)
	var dh := absf(c.h - slot.h)
	dh = minf(dh, 1.0 - dh)
	if dh < 0.035 and absf(c.s - slot.s) < 0.3:
		return c                                               # the player's colour stays theirs
	var nh := fposmod(c.h + (hue - ref_h), 1.0)
	return Color.from_hsv(nh, clampf(c.s * float(sk.get("sat", 1.0)), 0.0, 1.0), clampf(c.v * float(sk.get("val", 1.0)), 0.0, 1.0), c.a)


# ------------------------------------------------------------------ the Slop Lab HATS page

const LAB_COLS := 4
const LAB_CARD := Vector2(232, 70)
const LAB_X := 36.0
const LAB_Y := 214.0


static func lab_items() -> Array:
	var out: Array = []
	for id in hat_ids():
		if id != "none":
			out.append(id)
	for id in skin_ids():
		if id != "classic":
			out.append(id)
	return out


static func lab_sel(lab) -> int:
	return int(lab.get_meta("hats_sel", 0))


## Pad input while the HATS page is focused. ▲ on the top row goes back to the page tabs.
static func lab_input(lab) -> void:
	var items := lab_items()
	var sel := lab_sel(lab)
	var n := items.size()
	if lab._input_dir("up"):
		if sel < LAB_COLS:
			lab.on_tabs = true
		else:
			sel -= LAB_COLS
		lab._sfx("ui_move")
	elif lab._input_dir("down"):
		sel = mini(sel + LAB_COLS, n - 1)
		lab._sfx("ui_move")
	elif lab._input_dir("left"):
		sel = (sel - 1 + n) % n
		lab._sfx("ui_move")
	elif lab._input_dir("right"):
		sel = (sel + 1) % n
		lab._sfx("ui_move")
	elif lab._input_dir("ok"):
		var id := str(items[sel])
		if buy(id):
			lab._sfx("hat_pop" if is_hat(id) else "skin_swap")
			lab._burst(_lab_card(sel).get_center(), 40)
		else:
			lab._shake = 1.0
			lab._sfx("ui_back")
	lab.set_meta("hats_sel", sel)


static func _lab_card(i: int) -> Rect2:
	return Rect2(Vector2(LAB_X + (i % LAB_COLS) * (LAB_CARD.x + 12.0), LAB_Y + (i / LAB_COLS) * (LAB_CARD.y + 10.0)), LAB_CARD)


static func lab_draw(lab) -> void:
	var UI = load("res://scripts/ui_kit.gd")
	var f: Font = UI.font()
	var ft: Font = UI.font_title()
	var items := lab_items()
	var sel := lab_sel(lab)
	var M = _meta()
	var jars: int = int(M.jars()) if M != null else 0
	var t: float = float(lab.t)
	for i in items.size():
		var id := str(items[i])
		var r := _lab_card(i)
		var own := is_unlocked(id)
		var buyable := cost(id) > 0 and not own
		var bg := Color(0.09, 0.2, 0.07, 0.92) if own else (Color(0.16, 0.12, 0.02, 0.92) if buyable and jars >= cost(id) else Color(0, 0, 0, 0.55))
		UI.draw_rr(lab, r, bg, 16)
		if i == sel and not bool(lab.on_tabs):
			# same thick gold frame as the Slop Lab tiles (bs_lab), with its little bob
			lab.draw_rect(r.grow(4.5 + sin(t * 7.0)), Color("ffd23f"), false, 5)
		var tag := "HAT" if is_hat(id) else "SKIN"
		var nfs := 24
		while nfs > 18 and f.get_string_size(str(item(id)["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > r.size.x - 26:
			nfs -= 1
		UI.draw_text(lab, f, r.position + Vector2(14, 29), str(item(id)["name"]), nfs, Color.WHITE if own else Color(1, 1, 1, 0.7), 5)
		var sub := "OWNED" if own else (how_text(id) if cost(id) == 0 else "%d JARS" % cost(id))
		var sc := Color("9bff3a") if own else (Color("ffd23f") if buyable else Color(1, 1, 1, 0.55))
		var st := "%s · %s" % [tag, sub]
		var sfs := 20
		while sfs > 14 and f.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x > r.size.x - 26:
			sfs -= 1
		UI.draw_text(lab, f, r.position + Vector2(14, 57), st, sfs, sc, 4)
	# detail panel
	var id2 := str(items[clampi(sel, 0, items.size() - 1)])
	var pr := Rect2(1010, 214, 554, 604)
	UI.draw_rr(lab, pr, Color(0, 0, 0, 0.5), 22)
	var tex = _lab_preview(lab, id2)
	if tex != null:
		lab.draw_texture_rect(tex, Rect2(pr.position + Vector2(77, 8), Vector2(400, 400)), false)
	var own2 := is_unlocked(id2)
	UI.draw_text(lab, ft, Vector2(pr.position.x, pr.position.y + 452), str(item(id2)["name"]).to_upper(), 40, Color("ffd23f") if own2 else Color.WHITE, 9, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
	UI.draw_text(lab, f, Vector2(pr.position.x, pr.position.y + 490), str(item(id2).get("blurb", "Swap your hero's colours.")), 23, Color(1, 1, 1, 0.9), 5, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
	var line := "OWNED! Pick it in the lobby (▲ ▼ to the HAT / SKIN row)." if own2 else ("✕ buy for %d GOO JARS" % cost(id2) if cost(id2) > 0 else "How: " + how_text(id2))
	UI.draw_text(lab, f, Vector2(pr.position.x, pr.position.y + 542), line, 25, Color("9bff3a") if own2 or can_buy(id2) else Color(1, 1, 1, 0.75), 5, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
	UI.draw_text(lab, f, Vector2(36, 200), "HATS %d/%d   SKINS %d/%d" % [unlocked_hats().size() - 1, HATS.size() - 1, unlocked_skins().size(), SKINS.size()], 24, Color(1, 1, 1, 0.8), 5)


## A little 3D stage (lives under the lab) with a hero modelling the selected hat or skin.
static func _lab_preview(lab, id: String):
	var vp: SubViewport = lab.get_meta("hats_vp") if lab.has_meta("hats_vp") else null
	if vp == null or not is_instance_valid(vp):
		vp = SubViewport.new()
		vp.size = Vector2i(400, 400)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		lab.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 30.0
		var cp := Vector3(0, 1.45, 5.4)
		cam.transform = Transform3D(Basis.looking_at(Vector3(0, 1.2, 0) - cp), cp)
		vp.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, 30, 0)
		vp.add_child(sun)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.75, 0.75, 0.85)
		e.ambient_light_energy = 0.9
		env.environment = e
		vp.add_child(env)
		lab.set_meta("hats_vp", vp)
	var shown := str(lab.get_meta("hats_shown", ""))
	var model: Node3D = lab.get_meta("hats_model") if lab.has_meta("hats_model") else null
	if shown != id or model == null or not is_instance_valid(model):
		if model != null and is_instance_valid(model):
			model.queue_free()
		var H = load("res://scripts/bs_heroes.gd")
		var R = load("res://scripts/bs_roster.gd")
		var hero := "brassie"
		var SAVE = load("res://scripts/bs_save.gd") if ResourceLoader.exists("res://scripts/bs_save.gd") else null
		if SAVE != null and SAVE.has_method("last_hero") and str(SAVE.last_hero(0)) != "":
			hero = str(SAVE.last_hero(0))
		model = H.build(hero, R.SLOT_COLORS[0])
		model.set_meta("bs_dressed", true)
		vp.add_child(model)
		if is_hat(id):
			dress(model, id, "classic", R.SLOT_COLORS[0])
		else:
			dress(model, "none", id, R.SLOT_COLORS[0])
		lab.set_meta("hats_model", model)
		lab.set_meta("hats_shown", id)
	model.rotation.y = float(lab.t) * 0.9
	if model.has_method("pose"):
		model.pose("idle", float(lab.t), Vector2.RIGHT)
	return vp.get_texture()
