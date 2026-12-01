extends Node3D
## World soundscape + automatic movement sounds (child of the Sfx autoload).
## Everything here is polled from game state, so other scripts need no hooks:
##   - looping beds on the "Ambience" bus: ocean, wind, rain, night crickets,
##     Windmere town hubbub, Spike Sands crowd, keep drone, boat water rush
##   - scattered one-shots placed around the listener in 3D: gulls, songbirds,
##     night wind chimes, keep drips, crowd cheers, Monkeyshine chatter, boat creaks
##   - Wren: surface footsteps (grass/sand/wood/stone/shallows), climbing grip and
##     scrape, exhausted panting
## Synthesis runs on a WorkerThreadPool task at boot; beds fade in once ready.

const SR := 22050
const AMB_SR := 11025

var sfx: Node                    # the Sfx autoload (synth helpers live there)
var _job_done := false           # set by _build_job (runs on the Sfx synth worker)
var _mutex := Mutex.new()
var _ready_loops := {}           # filled by the worker
var _ready_shots := {}
var _beds := {}                  # name -> AudioStreamPlayer
var _bed_target := {}            # name -> linear gain target
var _bed_gain := {}              # name -> current linear gain
var _shots := {}                 # name -> Array[AudioStreamWAV]
var _p3d: Array[AudioStreamPlayer3D] = []
var _p3d_next := 0
var _g3d: Array[AudioStreamPlayer3D] = []   # gameplay 3D players (SFX bus)
var _g3d_next := 0
var _built := false
var _timers := {}
var _rng := RandomNumberGenerator.new()
# player movement state
var _step_phase := 0.0
var _step_foot := 0
var _climb_t := 0.0
var _pant_t := 0.0
var _pant_in := false
var _surf_cache := {}
var _was_air := false
var _ctx := {}
var _boss_was := false
var _duck_db := 0.0
var _heart_t := 0.0
var _emit_scan := 0.0
var _emit_list: Array = []
var _last_hour := -1
var _spout_p: AudioStreamPlayer
var _spout_loop := ""
var _spout_water := 100.0
var _spout_noz := ""
var _spout_charging := false
var _spout_squeaked := false
var _along_prev := 0.0
var _sail_slack := false
var _last_state := ""
var _climb_hop := false

const BED_DB := {   # balanced from measured loop RMS (see audio_test MIX lines)
	"ocean": -10.0, "wind": -12.0, "rain": -12.0, "crickets": -12.0, "town": -11.0,
	"crowd": -9.0, "drone": -16.0, "rush": -13.0, "jungle": -13.0, "swell": -13.0,
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in 6:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Ambience"
		p.unit_size = 12.0
		p.max_distance = 90.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_p3d.append(p)
	_spout_p = AudioStreamPlayer.new()
	_spout_p.bus = "SFX"
	add_child(_spout_p)
	if Game.has_signal("wind_called"):
		Game.wind_called.connect(func(_d) -> void: Sfx.play("wind_call", 0.0, 0.0))
	for i in 8:
		var g := AudioStreamPlayer3D.new()
		g.bus = "SFX"
		g.unit_size = 9.0
		g.max_distance = 70.0
		g.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(g)
		_g3d.append(g)


## Gameplay one-shot at a world position (Sfx.play_at uses this).
func play3d(s: AudioStream, pos: Vector3, db: float, jit: float) -> void:
	var p := _g3d[_g3d_next]
	for i in _g3d.size():
		var q := _g3d[(_g3d_next + i) % _g3d.size()]
		if not q.playing:
			p = q
			break
	_g3d_next = (_g3d.find(p) + 1) % _g3d.size()
	p.stream = s
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = maxf(0.1, 1.0 + randf_range(-jit, jit))
	p.play()


func _collect() -> void:
	if _built:
		return
	_mutex.lock()
	var done := _job_done
	_mutex.unlock()
	if not done:
		return
	_built = true
	_mutex.lock()
	var loops := _ready_loops.duplicate()
	var shots := _ready_shots.duplicate()
	_mutex.unlock()
	for n in loops:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		p.stream = loops[n]
		p.volume_db = -80.0
		add_child(p)
		p.play(_rng.randf() * 4.0)
		_beds[n] = p
		_bed_gain[n] = 0.0
		_bed_target[n] = 0.0
	_shots = shots


# ------------------------------------------------------------------ runtime

func _process(delta: float) -> void:
	_collect()
	if not _built:
		return
	_ctx = _context()
	_update_beds(delta)
	sfx.set_dungeon_echo(bool(_ctx.get("keep", false)) or (Game.flag("citadel_up") and Vector2(float(_ctx["pos"].x) - 160.0, float(_ctx["pos"].z) - 160.0).length() < 40.0 and not _ctx.get("boat", false)))
	var boss := Game.flag("boss_active")
	if boss and not _boss_was:
		_boss_roar()
	_boss_was = boss
	if not get_tree().paused:
		_scatter(delta)
		_player_sounds(delta)
		_spout_sounds(delta)
		_wind_sounds(delta)
		_emitters(delta)
	elif _spout_p.playing:
		_spout_p.stop()
		_spout_loop = ""


## Snapshot of where we are / what the weather is like.
func _context() -> Dictionary:
	var c := {"sea": true, "kind": "", "night": 0.0, "rain": 0.0, "storm": 0.0, "keep": false,
		"boat": false, "speed": 0.0, "pos": Vector3.ZERO, "dcenter": 9999.0, "title": false, "paused": get_tree().paused}
	var hud = Game.hud
	if is_instance_valid(hud) and hud.get("title_open"):
		c["title"] = true
	var m = Game.main
	if is_instance_valid(m):
		var tod := float(m.get("time_of_day")) if "time_of_day" in m else 12.0
		# 0 by day, 1 by night, smooth across dusk / dawn
		var nf := 0.0
		if tod >= 20.0 or tod < 4.8:
			nf = 1.0
		elif tod >= 18.3:
			nf = (tod - 18.3) / 1.7
		elif tod < 6.4:
			nf = 1.0 - (tod - 4.8) / 1.6
		c["night"] = clampf(nf, 0.0, 1.0)
		var wa := float(m.get("weather_amt")) if "weather_amt" in m else 0.0
		c["storm"] = float(m.get("storm_amt")) if "storm_amt" in m else 0.0
		c["rain"] = clampf(wa / 0.55, 0.0, 1.0)
	var pl = Game.player
	if is_instance_valid(pl) and pl.is_inside_tree():
		var pos: Vector3 = pl.global_position
		c["pos"] = pos
		c["boat"] = bool(pl.get("in_boat"))
		var cell: Vector2i = Game.cell_of(pos)
		var kind := str(Game.island_kinds.get(cell, ""))
		var cc: Vector3 = Game.cell_center(cell.x, cell.y)
		var d := Vector2(pos.x - cc.x, pos.z - cc.z).length()
		c["dcenter"] = d
		var r := 60.0
		match kind:
			"hub": r = 135.0
			"horse": r = 90.0
			"small": r = 48.0
			"keep": r = 70.0 if cell != Vector2i(0, 0) else 95.0
			"home": r = 110.0
			"veggie": r = 150.0
			"": r = 0.0
		c["kind"] = kind
		c["r"] = r
		c["sea"] = c["boat"] or d > r or bool(pl.get("swimming"))
		c["keep"] = kind == "keep" and d < r and not c["boat"]
		var b = Game.boat
		if c["boat"] and is_instance_valid(b):
			c["speed"] = absf(float(b.get("speed")))
	return c


func _set_bed(n: String, g: float) -> void:
	_bed_target[n] = clampf(g, 0.0, 1.5)


func _update_beds(delta: float) -> void:
	var c := _ctx
	var land: bool = not c["sea"]
	var night: float = c["night"]
	var rain: float = c["rain"]
	var storm: float = c["storm"]
	var keep: bool = c["keep"]
	var kind: String = c["kind"]
	var dc: float = c["dcenter"]
	if c["title"]:
		_set_bed("ocean", 0.55)
		_set_bed("wind", 0.3)
		for n in ["rain", "crickets", "town", "crowd", "drone", "rush", "jungle", "swell"]:
			_set_bed(n, 0.0)
	else:
		# on land the surf grows as Wren nears the shoreline
		var shore := clampf(dc / maxf(float(c.get("r", 60.0)), 1.0), 0.0, 1.0)
		_set_bed("ocean", (1.0 if c["sea"] else 0.2 + 0.5 * shore * shore) * (0.25 if keep else 1.0) + storm * 0.35)
		var wsb := clampf(float(Game.get("wind_strength")) if Game.get("wind_strength") != null else 0.5, 0.0, 1.0)
		_set_bed("wind", ((0.55 if c["sea"] else 0.25) * (0.4 + wsb * 1.2) + storm * 0.9 + rain * 0.15 + minf(float(c["speed"]) / 30.0, 0.4)) * (0.3 if keep else 1.0))
		_set_bed("rain", rain * (0.5 if keep else 1.0))
		_set_bed("crickets", night * (1.0 if land and not keep else 0.15) * (1.0 - rain * 0.7))
		_set_bed("jungle", (1.0 - night) * (1.0 if land and (kind == "monkey" or kind == "veggie") else 0.0))
		_set_bed("town", (1.0 - night * 0.7) * (1.0 if kind == "hub" and dc < 140.0 and not c["boat"] else 0.0) * (1.0 - rain * 0.5))
		_set_bed("crowd", (1.0 - night * 0.8) * clampf(1.4 - dc / 70.0, 0.0, 1.0) * (1.0 if kind == "volley" else 0.0))
		_set_bed("drone", 1.0 if keep else 0.0)
		_set_bed("rush", clampf(float(c["speed"]) / 20.0, 0.0, 1.0) if c["boat"] else 0.0)
		# storms at sea: a deep rolling swell under the wind
		_set_bed("swell", clampf((storm - 0.25) / 0.6, 0.0, 1.0) * (1.0 if c["sea"] else 0.35) * (0.0 if keep else 1.0))
	var pause_db := -8.0 if c["paused"] else 0.0
	# make room for voices and jingles
	if is_instance_valid(Game.hud) and Game.hud.get("dialog_active"):
		pause_db -= 4.0
	if Music._sting.playing:
		pause_db -= 3.0
	_duck_db = move_toward(_duck_db, pause_db, delta * 12.0)
	for n in _beds:
		var g: float = move_toward(_bed_gain[n], _bed_target.get(n, 0.0), delta * 0.5)
		_bed_gain[n] = g
		var p: AudioStreamPlayer = _beds[n]
		p.volume_db = -80.0 if g < 0.002 else float(BED_DB.get(n, -12.0)) + linear_to_db(g) + _duck_db


## Random-interval one-shots around the listener.
func _every(key: String, delta: float, lo: float, hi: float) -> bool:
	var t: float = _timers.get(key, _rng.randf_range(lo, hi)) - delta
	if t <= 0.0:
		_timers[key] = _rng.randf_range(lo, hi)
		return true
	_timers[key] = t
	return false


func _scatter(delta: float) -> void:
	var c := _ctx
	if c["title"]:
		# title flyover over the sea: distant gulls and the odd creak of rigging
		if _every("title_gull", delta, 5.0, 12.0):
			shot("gull", _around(15.0, 35.0, 12.0), -12.0, 0.1)
		return
	var land: bool = not c["sea"]
	var night: float = c["night"]
	var kind: String = c["kind"]
	var rainy := float(c["rain"]) > 0.5
	if c["keep"]:
		if _every("drip", delta, 1.2, 4.0):
			shot("drip", _around(4.0, 14.0, 1.0), -4.0, 0.15)
		if _every("keep_creak", delta, 9.0, 20.0):
			shot("stone_groan", _around(10.0, 25.0, 0.0), -8.0, 0.1)
		return
	if land and night < 0.5 and not rainy:
		if _every("songbird", delta, 3.0, 9.0):
			shot("songbird", _around(6.0, 20.0, 4.0), -7.0, 0.12)
	if night < 0.6 and not rainy and (c["sea"] or float(c["dcenter"]) > 30.0):
		if _every("gull", delta, 6.0, 16.0):
			shot("gull", _around(12.0, 30.0, 10.0), -9.0, 0.1)
	if night > 0.6 and land:
		if _every("chime", delta, 5.0, 12.0):
			shot("chime", _around(5.0, 14.0, 2.5), -12.0, 0.03)
		if _every("owl", delta, 18.0, 40.0):
			shot("owl", _around(15.0, 30.0, 6.0), -12.0, 0.05)
	if kind == "monkey" and land and night < 0.7:
		if _every("monkey", delta, 1.5, 5.0):
			_monkey_chatter(_around(6.0, 22.0, 3.0))
	if kind == "volley" and land and float(c["dcenter"]) < 90.0 and night < 0.8:
		if _every("cheer", delta, 6.0, 14.0):
			shot("cheer", _around(8.0, 18.0, 1.0), -6.0, 0.08)
	if kind == "hub" and land and not c["boat"] and night < 0.7 and float(c["dcenter"]) < 140.0:
		if _every("town_voice", delta, 1.8, 4.5):
			var names := ["Gus", "Dulcie", "Mama Kettle", "Toby", "Fern", "Marlo", "Clementine", "Farmer Oats"]
			_far_babble(str(names[_rng.randi() % names.size()]), _around(8.0, 20.0, 1.5))
	if kind == "horse" and land and night < 0.8:
		if _every("horse_idle", delta, 4.0, 10.0):
			shot("snort" if _rng.randf() < 0.6 else "nicker", _around(6.0, 20.0, 0.5), -8.0, 0.1)
	if c["sea"] and _every("far_whale", delta, 50.0, 110.0):
		shot("whale", _around(40.0, 60.0, 0.0), 2.0, 0.08)        # a distant whale song
	if c["sea"] and float(c["storm"]) > 0.5 and _every("storm_wave", delta, 3.0, 7.0):
		shot("slap", _around(4.0, 10.0, 0.0), -2.0, 0.2)         # waves breaking over the bow
	# Windmere's bell rings the hour (7:00 to 20:00, game time)
	var m = Game.main
	if is_instance_valid(m) and "time_of_day" in m:
		var hr := int(floor(float(m.get("time_of_day"))))
		if _last_hour >= 0 and hr != _last_hour and hr >= 7 and hr <= 20 and kind == "hub" and float(c["dcenter"]) < 220.0:
			var nrings := hr % 12 if hr % 12 != 0 else 12
			var bell_at: Vector3 = Game.cell_center(2, 2) + Vector3(0, 25, 0)
			var wmn = Game.main.world.get("windmere") if Game.main and Game.main.get("world") else null
			if wmn != null and wmn.has_method("bell_pos"):
				bell_at = wmn.bell_pos()   # the cathedral bell tower (windmere_city.gd)
			for i in mini(nrings, 8):
				get_tree().create_timer(i * 1.6, false).timeout.connect(func() -> void: shot("bell", bell_at, 4.0, 0.0))
		_last_hour = hr
	if c["boat"]:
		var spd: float = c["speed"]
		if _every("boat_creak", delta, 1.8 - float(c["storm"]) * 0.8, 5.0 - float(c["storm"]) * 2.0) and (spd > 2.0 or float(c["storm"]) > 0.3):
			shot("creak", _at_boat(), -10.0 + float(c["storm"]) * 4.0, 0.15)
		var b = Game.boat
		if is_instance_valid(b) and b.get("sail_up") and spd > 4.0 and _every("luff", delta, 4.0, 11.0):
			shot("luff", _at_boat() + Vector3(0, 3, 0), -12.0 + float(c["storm"]) * 5.0, 0.1)
		if spd > 6.0 and _every("slap", delta, 0.9, 2.6):
			shot("slap", _at_boat(), -11.0 + minf(spd / 4.0, 4.0), 0.15)


func _listener() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam:
		return cam.global_position
	return _ctx.get("pos", Vector3.ZERO)


func _around(rmin: float, rmax: float, up: float) -> Vector3:
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(rmin, rmax)
	return _listener() + Vector3(cos(a) * r, _rng.randf_range(0.0, up), sin(a) * r)


func _at_boat() -> Vector3:
	var b = Game.boat
	if is_instance_valid(b):
		return b.global_position + Vector3(_rng.randf_range(-1.5, 1.5), 0.5, _rng.randf_range(-1.5, 1.5))
	return _listener()


## Play a synthesized ambience one-shot at a world position (variants picked at random).
func shot(n: String, pos: Vector3, db: float = 0.0, jit: float = 0.08) -> void:
	var arr: Array = _shots.get(n, [])
	if arr.is_empty():
		var one = sfx._streams.get(n)    # fall back to a named Sfx sound
		if one == null:
			return
		arr = [one]
	var p := _p3d[_p3d_next]
	for i in _p3d.size():
		var q := _p3d[(_p3d_next + i) % _p3d.size()]
		if not q.playing:
			p = q
			break
	_p3d_next = (_p3d.find(p) + 1) % _p3d.size()
	p.stream = arr[_rng.randi() % arr.size()]
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = 1.0 + _rng.randf_range(-jit, jit)
	p.play()


func _monkey_chatter(pos: Vector3) -> void:
	var b: Dictionary = sfx._bank_for("monkey")
	if b.is_empty():
		return
	var n := _rng.randi_range(2, 5)
	var base := _rng.randf_range(0.9, 1.25)
	for i in n:
		get_tree().create_timer(i * _rng.randf_range(0.09, 0.14), false).timeout.connect(func() -> void:
			var syl: Array = b["syl"]
			var p := _p3d[_p3d_next]
			_p3d_next = (_p3d_next + 1) % _p3d.size()
			p.stream = syl[_rng.randi() % syl.size()]
			p.global_position = pos
			p.volume_db = -6.0
			p.pitch_scale = base * (1.0 + i * 0.06)
			p.play())


## Distant townsfolk chatter: a short burst of babble from somewhere nearby.
func _far_babble(speaker: String, pos: Vector3) -> void:
	var b: Dictionary = sfx._bank_for(speaker)
	if b.is_empty():
		return
	var n := _rng.randi_range(3, 7)
	var gap := float(b["p"]["len"])
	var p := _p3d[_p3d_next]
	_p3d_next = (_p3d_next + 1) % _p3d.size()
	for i in n:
		get_tree().create_timer(i * gap * 1.05, false).timeout.connect(func() -> void:
			var syl: Array = b["syl"]
			p.stream = syl[_rng.randi() % syl.size()]
			p.global_position = pos
			p.volume_db = -14.0
			p.pitch_scale = _rng.randf_range(0.9, 1.12)
			p.play())


## Positional loops for content that opts in by group (no code hook needed):
##   add a Node3D to group "audio_pool"  -> resort pool lapping/splashes
##   add a Node3D to group "audio_tiki"  -> tiki-bar ukulele + steel drum loop
## Each gets its own looping AudioStreamPlayer3D (Ambience bus), audible within ~35 m.
##   "audio_waterfall", "audio_brook", "audio_fire", "audio_lava", "audio_spring" likewise.
const EMIT_GROUPS := {"audio_pool": ["pool_loop", -6.0, 30.0], "audio_tiki": ["tiki_loop", -8.0, 38.0],
	"audio_waterfall": ["waterfall_loop", -2.0, 70.0], "audio_brook": ["brook_loop", -8.0, 25.0],
	"audio_fire": ["fire_loop", -6.0, 22.0], "audio_lava": ["lava_loop", -2.0, 60.0],
	"audio_spring": ["spring_loop", -8.0, 20.0],
	"audio_walrus": ["walrus_snore_loop", -8.0, 22.0], "audio_aquarium": ["aquarium_loop", -8.0, 22.0],
	"audio_jelly": ["jelly_loop", -9.0, 16.0], "audio_hammer": ["hammer_loop", -4.0, 32.0],
	"audio_sheep": ["sheep_loop", -9.0, 26.0], "audio_purr": ["purr_loop", -6.0, 12.0],
	"audio_owl": ["owl_loop", -8.0, 40.0], "audio_chimes": ["chime_loop", -12.0, 22.0],
	"audio_bees": ["bee_loop", -14.0, 9.0]}

func _emitters(delta: float) -> void:
	_emit_scan -= delta
	if _emit_scan > 0.0:
		return
	_emit_scan = 2.0
	# emitters follow their node's visibility (e.g. the feast fire before it's relit)
	for i in range(_emit_list.size() - 1, -1, -1):
		var raw = _emit_list[i]          # untyped: the target may have been freed (scene reload)
		if not is_instance_valid(raw) or (raw as Node).is_queued_for_deletion():
			_emit_list.remove_at(i)
			continue
		var ep := raw as AudioStreamPlayer3D
		var par := ep.get_parent() as Node3D
		var vis := par != null and ep.is_inside_tree() and par.is_visible_in_tree()   # pooled critters sit outside the tree
		if vis and not ep.playing:
			ep.play()
		elif not vis and ep.playing:
			ep.stop()
	for g in EMIT_GROUPS:
		for n in get_tree().get_nodes_in_group(g):
			if not is_instance_valid(n) or not (n is Node3D) or n.is_queued_for_deletion() or n.has_meta("audio_emitter"):
				continue
			var spec: Array = EMIT_GROUPS[g]
			var st = sfx._streams.get(spec[0])
			if st == null:
				continue
			# one emitter per spot: skip near-duplicates of the same loop (stacked falls etc.)
			var dup := false
			for q in _emit_list:
				if is_instance_valid(q) and (q as Node).is_inside_tree() and (q as AudioStreamPlayer3D).stream == st and (q as Node3D).global_position.distance_to((n as Node3D).global_position) < 12.0:
					dup = true
					break
			n.set_meta("audio_emitter", true)
			if dup:
				continue
			var p := AudioStreamPlayer3D.new()
			p.bus = "Ambience"
			p.stream = st
			p.volume_db = float(spec[1])
			p.unit_size = 8.0
			p.max_distance = float(spec[2])
			p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
			p.autoplay = true
			(n as Node3D).add_child(p)
			n.set_meta("audio_emitter", true)
			_emit_list.append(p)


## Spout the water pack: nozzle loops, rocket charge whine + "he squeaks" cue.
func _spout_sounds(delta: float) -> void:
	var pl = Game.player
	var pk = pl.get("pack") if is_instance_valid(pl) else null
	var act := ""
	if pk != null and is_instance_valid(pk):
		act = str(pk.get("active"))
		var noz := str(pk.get("nozzle"))
		if noz != _spout_noz:
			if _spout_noz != "":
				Sfx.play("spout_nozzle", 0.0, -2.0)
			_spout_noz = noz
		var wv := float(pk.get("water"))
		if wv > _spout_water + 0.5 and bool(pk.get("worn")) and _every("glug", delta, 0.35, 0.5):
			Sfx.play("spout_glug", 0.12, -6.0)
		_spout_water = wv
		var ch := float(pk.get("charge"))
		if act == "rocket" and ch > 0.0:
			if not _spout_charging:
				_spout_charging = true
				_spout_squeaked = false
				Sfx.play("spout_charge", 0.0, -4.0)
			if ch >= 0.72 and not _spout_squeaked:
				_spout_squeaked = true
				Sfx.play("spout_squeak", 0.04, -2.0)
		elif ch <= 0.0:
			_spout_charging = false
	var want := ""
	if act in ["spray", "hover", "turbo"]:
		want = "spout_" + act
	if want != _spout_loop:
		_spout_loop = want
		if want == "":
			_spout_p.stop()
		else:
			var st = sfx._streams.get(want)
			if st != null:
				_spout_p.stream = st
				_spout_p.volume_db = -8.0
				_spout_p.pitch_scale = 1.0
				_spout_p.play()
	if _spout_p.playing and want == "spout_turbo":
		var v: Vector3 = pl.velocity
		_spout_p.pitch_scale = clampf(0.85 + v.length() / 40.0, 0.8, 1.3)


## Wind: gusts that grow with Game.wind_strength; the sail snapping full as
## Old Rudder swings downwind.
func _wind_sounds(delta: float) -> void:
	var c := _ctx
	if c.get("title", false) or c.get("keep", false):
		return
	var ws := clampf(float(Game.get("wind_strength")) if Game.get("wind_strength") != null else 0.5, 0.0, 1.0)
	if ws > 0.35 and _every("gust", delta, lerpf(16.0, 3.0, ws), lerpf(28.0, 7.0, ws)):
		shot("gust_%d" % _rng.randi_range(0, 2), _around(6.0, 14.0, 3.0), -18.0 + ws * 14.0 + float(c["storm"]) * 3.0, 0.1)
	var b = Game.boat
	if c.get("boat", false) and is_instance_valid(b) and b.get("sail_up"):
		var w3 := Vector3(Game.wind_dir.x, 0.0, Game.wind_dir.y)
		var wl: Vector3 = (b as Node3D).global_basis.inverse() * w3
		var along := wl.z
		if along < -0.35:
			_sail_slack = true
		elif along > -0.15 and _sail_slack:
			_sail_slack = false
			Sfx.play("sail_snap", 0.06, -6.0 + ws * 6.0)
		_along_prev = along
	else:
		_sail_slack = false


## A boss fight just started: a roar that suits whoever it is.
func _boss_roar() -> void:
	var cell: Vector2i = Game.cell_of(_ctx.get("pos", Vector3.ZERO))
	var r := "roar_gloam"
	if Game.flag("final_boss_active"):
		r = "roar_gloam"
	elif cell == Vector2i(4, 0):
		r = "roar_chick"
	elif cell == Vector2i(0, 0):
		r = "roar_plant"
	elif cell == Vector2i(4, 4):
		r = "roar_crab"
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void: Sfx.play(r, 0.03, 0.0))


# ------------------------------------------------------------------ Wren

func _player_sounds(delta: float) -> void:
	var pl = Game.player
	if not is_instance_valid(pl) or not pl.is_inside_tree() or _ctx.get("title", false):
		return
	if pl.get("in_boat") or pl.get("riding") != null:
		_step_phase = 0.0
		return
	var v: Vector3 = pl.velocity
	var hs := Vector2(v.x, v.z).length()
	var climbing := bool(pl.get("is_climbing"))
	var swimming := bool(pl.get("swimming"))
	var on_floor: bool = pl.is_on_floor()
	var st := str(pl.get("state"))
	if st != _last_state:
		if st == "mantle":
			Sfx.wren_effort("hup")
		_last_state = st
	if climbing and v.y > 6.0 and not _climb_hop:
		Sfx.wren_effort("hup")       # climbing leap
	_climb_hop = climbing and v.y > 6.0
	if climbing:
		var cs := v.length()
		_climb_t -= delta * clampf(cs / 2.5, 0.0, 2.0)
		if cs > 0.3 and _climb_t <= 0.0:
			_climb_t = 1.0
			Sfx.play_ex(_pick("grip"), "SFX", 0.1, -6.0)
			if _rng.randf() < 0.35:
				Sfx.play_ex(_pick("scrape"), "SFX", 0.12, -10.0)
	elif on_floor and not swimming and hs > 1.2 and st in ["normal", "attack"]:
		_step_phase += delta * hs / 2.05
		if _step_phase >= 1.0:
			_step_phase -= 1.0
			_step_foot = 1 - _step_foot
			var surf := _surface(pl)
			var db := -10.0 + clampf((hs - 6.5) * 0.6, -3.0, 3.0)
			Sfx.play_ex(_pick("step_" + surf), "SFX", 0.07, db + (0.8 if _step_foot == 0 else 0.0))
	elif swimming and hs > 1.0:
		_step_phase += delta * hs / 2.6
		if _step_phase >= 1.0:
			_step_phase -= 1.0
			Sfx.play_ex(_pick("stroke"), "SFX", 0.1, -12.0)
	# low health: a soft heartbeat (gentle, not a nagging beep)
	if int(Game.get("health")) <= 2 and int(Game.get("health")) > 0 and is_instance_valid(Game.hud) and not Game.hud.get("dialog_active"):
		_heart_t -= delta
		if _heart_t <= 0.0:
			_heart_t = 1.1
			Sfx.play_ex(_pick("heartbeat"), "SFX", 0.0, -10.0)
	# exhausted panting (Wren's breath on the Voice bus)
	var maxs := float(Game.get("max_stamina")) if Game.get("max_stamina") != null else 100.0
	var tired: bool = bool(Game.get("exhausted")) or float(Game.get("stamina")) < maxs * 0.18
	if tired and not swimming:
		_pant_t -= delta
		if _pant_t <= 0.0:
			_pant_in = not _pant_in
			_pant_t = 0.32 if _pant_in else 0.42
			Sfx.play_ex(_pick("pant_in" if _pant_in else "pant_out"), "Voice", 0.05, -9.0)
	else:
		_pant_t = 0.0


func _pick(n: String) -> AudioStreamWAV:
	var arr: Array = _shots.get(n, [])
	if arr.is_empty():
		return null
	return arr[_rng.randi() % arr.size()]


## Surface under Wren: "grass" | "sand" | "wood" | "stone" | "water".
func _surface(pl: Node3D) -> String:
	var from := pl.global_position + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -1.6, 0))
	q.exclude = [pl.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "grass"
	if float(hit.position.y) < Game.WATER_Y + 0.25:
		return "water"
	var col: Object = hit.collider
	if col == null:
		return "grass"
	var id := col.get_instance_id()
	if _surf_cache.has(id):
		return _surf_cache[id]
	var s := _classify(col)
	if _ctx.get("keep", false) and s == "grass":
		s = "stone"
	_surf_cache[id] = s
	return s


func _classify(col: Object) -> String:
	if not (col is Node):
		return "grass"
	var n: Node = col
	if n.has_meta("surface"):
		return str(n.get_meta("surface"))
	var lname := str(n.name).to_lower()
	for w in ["dock", "plank", "wood", "bridge", "deck", "boat", "pier", "crate"]:
		if lname.contains(w):
			return "wood"
	var mesh: MeshInstance3D = null
	for ch in n.get_children():
		if ch is MeshInstance3D:
			mesh = ch
			break
	if mesh == null:
		return "grass"
	var mat := mesh.material_override
	if mat is ShaderMaterial:
		var k = (mat as ShaderMaterial).get_shader_parameter("kind")
		if k != null:
			return ["grass", "sand", "stone"][clampi(int(k), 0, 2)]
	var c := Color.WHITE
	if mat is BaseMaterial3D:
		c = (mat as BaseMaterial3D).albedo_color
	else:
		return "stone"
	return _color_surface(c)


static func _color_surface(c: Color) -> String:
	if c.s > 0.3 and c.h > 0.18 and c.h < 0.45:
		return "grass"
	if c.h > 0.07 and c.h < 0.18 and c.s > 0.2 and c.s < 0.62 and c.v > 0.78:
		return "sand"
	if c.h >= 0.0 and c.h < 0.12 and c.s > 0.3 and c.v < 0.78:
		return "wood"
	if c.s < 0.4:
		return "stone"
	return "grass"


# ------------------------------------------------------------------ synthesis (worker thread)

func _build_job() -> void:
	var loops := {}
	var makers := {"ocean": _loop_ocean, "wind": _loop_wind, "rain": _loop_rain, "crickets": _loop_crickets,
		"town": _loop_murmur.bind(0.55, 600.0, 5.0), "crowd": _loop_murmur.bind(1.0, 1400.0, 6.0),
		"drone": _loop_drone, "rush": _loop_rush, "jungle": _loop_jungle, "swell": _loop_swell}
	for k in makers:
		if sfx._quitting:
			return            # game is closing: don't make it wait on ambience
		loops[k] = (makers[k] as Callable).call()
	var shots := _build_shots()
	_mutex.lock()
	_ready_loops = loops
	_ready_shots = shots
	_job_done = true
	_mutex.unlock()


func _amb_buf(secs: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(secs * AMB_SR))
	return b


func _amb_wav(b: PackedFloat32Array, peak: float, rate: int = AMB_SR) -> AudioStreamWAV:
	var m := 0.0001
	for i in b.size():
		m = maxf(m, absf(b[i]))
	var g := peak / m
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i] * g, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = bytes
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = b.size()
	return s


func _loop_ocean() -> AudioStreamWAV:
	var n := int(10.0 * AMB_SR)
	var surf: PackedFloat32Array = sfx._loop_noise(n, 320.0, 0.0)
	var wash: PackedFloat32Array = sfx._loop_noise(n, 1000.0, 300.0)
	var hiss: PackedFloat32Array = sfx._loop_noise(n, 2600.0, 1200.0)
	var b := _amb_buf(10.0)
	for i in n:
		var u := float(i) / n
		var swell := 0.55 + 0.45 * sin(TAU * u * 2.0 - 1.2)
		var lap := 0.5 + 0.5 * sin(TAU * u * 5.0 + 0.7)
		var brk := pow(maxf(0.0, sin(TAU * u * 2.0 - 0.6)), 6.0)
		b[i] = surf[i] * swell + wash[i] * lap * lap * 0.5 + hiss[i] * brk * 0.35
	return _amb_wav(b, 0.55)


## Storm swell: very low rolling surges (heard under the storm wind at sea).
func _loop_swell() -> AudioStreamWAV:
	var n := int(12.0 * AMB_SR)
	var deep: PackedFloat32Array = sfx._loop_noise(n, 110.0, 18.0)
	var body: PackedFloat32Array = sfx._loop_noise(n, 320.0, 60.0)
	var b := _amb_buf(12.0)
	for i in n:
		var u := float(i) / n
		var surge := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(TAU * u * 3.0 - 0.4), 2.0)
		var roll := pow(maxf(0.0, sin(TAU * u * 3.0 + 1.1)), 4.0)
		b[i] = deep[i] * surge + body[i] * roll * 0.4
	return _amb_wav(b, 0.6)


func _loop_wind() -> AudioStreamWAV:
	var n := int(12.0 * AMB_SR)
	var raw: PackedFloat32Array = sfx._loop_noise(n, 2400.0, 150.0)
	var b := _amb_buf(12.0)
	# a resonant band whose centre slowly wanders gives the "howl"
	var y1 := 0.0
	var y2 := 0.0
	for k in 2:   # two passes so the loop seam carries filter state
		for i in n:
			var u := float(i) / n
			var fc := 380.0 + 260.0 * sin(TAU * u * 2.0) + 120.0 * sin(TAU * u * 5.0 + 1.0)
			var r := 0.985
			var a1 := 2.0 * r * cos(TAU * fc / AMB_SR)
			var y := (1.0 - r) * raw[i] * 6.0 + a1 * y1 - r * r * y2
			y2 = y1
			y1 = y
			var gust := 0.45 + 0.55 * pow(0.5 + 0.5 * sin(TAU * u * 3.0 + 0.4), 2.0)
			if k == 1:
				b[i] = y * gust + raw[i] * 0.12 * gust
	return _amb_wav(b, 0.5)


func _loop_rain() -> AudioStreamWAV:
	var n := int(6.0 * AMB_SR)
	var hiss: PackedFloat32Array = sfx._loop_noise(n, 3500.0, 900.0)
	var b := _amb_buf(6.0)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in n:
		b[i] = hiss[i] * 0.55
	# patter: thousands of tiny droplet ticks
	for d in 1400:
		var at := r.randi() % n
		var amp := r.randf_range(0.2, 1.0)
		var f := r.randf_range(1800.0, 4200.0)
		for j in 60:
			var x := sin(TAU * f * j / AMB_SR) * exp(-j / 9.0) * amp
			b[(at + j) % n] += x * 0.5
	return _amb_wav(b, 0.45)


func _loop_crickets() -> AudioStreamWAV:
	var secs := 8.0
	var n := int(secs * AMB_SR)
	var b := _amb_buf(secs)
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	# several crickets, each with its own carrier pitch, chirp rate and rhythm
	for c in 5:
		var f := r.randf_range(3600.0, 4900.0)
		var rate := r.randf_range(1.0, 2.2)          # chirps per second (loop-whole)
		rate = roundf(rate * secs) / secs
		var pulses := r.randi_range(3, 5)
		var amp := r.randf_range(0.4, 1.0) * (0.5 if c > 2 else 1.0)
		var off := r.randf()
		for i in n:
			var t := float(i) / AMB_SR
			var cyc := fposmod(t * rate + off, 1.0)
			var pl := cyc * 30.0                        # pulse slots
			if pl < pulses:
				var e := sin(PI * fposmod(pl, 1.0))
				b[i] += sin(TAU * f * t) * e * e * amp
	# a soft frog / insect drone underneath
	var bed: PackedFloat32Array = sfx._loop_noise(n, 900.0, 300.0)
	for i in n:
		b[i] = b[i] * 0.5 + bed[i] * 0.04
	return _amb_wav(b, 0.4)


## Crowd/town murmur: many overlapping band-limited "voices" with syllable-rate wobble.
func _loop_murmur(density: float, bright: float, voices: float) -> AudioStreamWAV:
	var secs := 8.0
	var n := int(secs * AMB_SR)
	var b := _amb_buf(secs)
	var r := RandomNumberGenerator.new()
	r.seed = int(bright)
	var nv := int(voices)
	for v in nv:
		var src: PackedFloat32Array = sfx._loop_noise(n, r.randf_range(bright * 0.6, bright * 1.2), r.randf_range(180.0, 400.0))
		var srate := roundf(r.randf_range(3.0, 6.0) * secs) / secs
		var prate := roundf(r.randf_range(0.2, 0.6) * secs) / secs
		var ph := r.randf()
		var amp := r.randf_range(0.5, 1.0)
		for i in n:
			var t := float(i) / AMB_SR
			var syl := maxf(0.0, sin(TAU * (t * srate + ph)))
			var phrase := clampf(0.3 + sin(TAU * (t * prate + ph * 2.0)), 0.0, 1.0)
			b[i] += src[i] * syl * phrase * amp
	if density > 0.8:
		var roar: PackedFloat32Array = sfx._loop_noise(n, 1800.0, 250.0)
		for i in n:
			var u := float(i) / n
			b[i] += roar[i] * (0.6 + 0.4 * sin(TAU * u * 2.0)) * 0.8
	return _amb_wav(b, 0.4)


func _loop_drone() -> AudioStreamWAV:
	var secs := 8.0
	var n := int(secs * AMB_SR)
	var b := _amb_buf(secs)
	var rumble: PackedFloat32Array = sfx._loop_noise(n, 140.0, 0.0)
	# loop-whole frequencies so the drone wraps cleanly
	var fs := [55.0, 82.5, 110.25, 164.875]
	for i in n:
		var t := float(i) / AMB_SR
		var u := float(i) / n
		var x := 0.0
		for k in fs.size():
			var f: float = roundf(float(fs[k]) * secs) / secs
			x += sin(TAU * f * t) * (0.5 / (k + 1)) * (0.6 + 0.4 * sin(TAU * u * (k + 1) + k))
		b[i] = x + rumble[i] * 0.6 * (0.6 + 0.4 * sin(TAU * u * 3.0))
	return _amb_wav(b, 0.45)


func _loop_rush() -> AudioStreamWAV:
	var n := int(5.0 * AMB_SR)
	var low: PackedFloat32Array = sfx._loop_noise(n, 700.0, 120.0)
	var hi: PackedFloat32Array = sfx._loop_noise(n, 3000.0, 1200.0)
	var b := _amb_buf(5.0)
	for i in n:
		var u := float(i) / n
		b[i] = low[i] * (0.7 + 0.3 * sin(TAU * u * 7.0)) + hi[i] * 0.3 * (0.5 + 0.5 * sin(TAU * u * 11.0 + 1.0))
	return _amb_wav(b, 0.45)


## Daytime tropical bed for Monkeyshine: insect buzz + distant birds.
func _loop_jungle() -> AudioStreamWAV:
	var secs := 8.0
	var n := int(secs * AMB_SR)
	var b := _amb_buf(secs)
	var r := RandomNumberGenerator.new()
	r.seed = 909
	for i in n:
		var t := float(i) / AMB_SR
		var u := float(i) / n
		b[i] = sin(TAU * 2000.0 * t) * (0.5 + 0.5 * sin(TAU * 40.0 * t)) * 0.08 * (0.5 + 0.5 * sin(TAU * u * 2.0))
	for k in 10:
		var at := r.randi() % n
		var f0 := r.randf_range(1500.0, 2600.0)
		var len := int(r.randf_range(0.15, 0.4) * AMB_SR)
		var ph := 0.0
		for j in len:
			var u2 := float(j) / len
			ph += f0 * (1.0 + 0.5 * sin(PI * u2) + 0.08 * sin(TAU * 25.0 * j / AMB_SR)) / AMB_SR
			b[(at + j) % n] += sin(TAU * ph) * sin(PI * u2) * 0.35
	return _amb_wav(b, 0.35)


## One-shots: rendered with the Sfx synth helpers at 22 kHz (the main thread
## never touches those helpers after boot, so the worker owns them now).
func _build_shots() -> Dictionary:
	var out := {}
	var s = sfx
	# --- footsteps by surface (3 variants each) ---
	for v in 3:
		s._start(0.14)   # grass: soft brushy crunch
		s._noise(0.0, 0.1, 1.0, 2600.0 + v * 300.0, 1100.0, 0.004, 0.03, 600.0)
		s._tone(0.0, 0.05, 140.0 - v * 10.0, 90.0, 0.25, 0.002, 0.015, 0)
		_push(out, "step_grass", s, 0.35)
		s._start(0.16)   # sand: dry granular shhk
		s._noise(0.0, 0.13, 1.0, 4200.0, 2000.0 - v * 200.0, 0.012, 0.04, 1200.0, 60.0 + v * 15.0)
		_push(out, "step_sand", s, 0.3)
		s._start(0.14)   # wood: hollow knock
		s._tone(0.0, 0.1, 230.0 + v * 25.0, 180.0 + v * 20.0, 1.0, 0.001, 0.025, 3)
		s._tone(0.0, 0.06, 520.0 + v * 40.0, 430.0, 0.3, 0.001, 0.012, 0)
		s._noise(0.0, 0.02, 0.4, 3000.0, 1500.0, 0.0005, 0.005)
		_push(out, "step_wood", s, 0.38)
		s._start(0.12)   # stone: crisp tap
		s._noise(0.0, 0.04, 1.0, 6000.0, 3000.0, 0.0005, 0.008, 1500.0)
		s._tone(0.0, 0.05, 900.0 + v * 120.0, 700.0, 0.25, 0.0005, 0.01, 0)
		s._tone(0.0, 0.06, 120.0, 80.0, 0.4, 0.001, 0.015, 0)
		_push(out, "step_stone", s, 0.34)
		s._start(0.22)   # shallows: splashy step
		s._noise(0.0, 0.2, 1.0, 3200.0, 900.0, 0.004, 0.06, 300.0)
		s._tone(0.02 + v * 0.02, 0.05, 600.0, 1200.0, 0.2, 0.002, 0.02, 0)
		_push(out, "step_water", s, 0.36)
		s._start(0.4)    # swim stroke
		s._noise(0.0, 0.38, 1.0, 1400.0, 500.0, 0.06, 0.1, 150.0)
		_push(out, "stroke", s, 0.3)
	# --- climbing ---
	for v in 2:
		s._start(0.12)   # grip: hand slap on rock + cloth
		s._noise(0.0, 0.05, 1.0, 2400.0, 900.0, 0.001, 0.012, 300.0)
		s._tone(0.0, 0.06, 180.0 + v * 30.0, 120.0, 0.5, 0.001, 0.02, 0)
		_push(out, "grip", s, 0.36)
		s._start(0.35)   # scrape: gritty drag
		s._noise(0.0, 0.33, 1.0, 5000.0, 2500.0, 0.03, 0.12, 1500.0, 45.0 + v * 20.0)
		for j in 8:
			s._noise(s._rng.randf_range(0.0, 0.3), 0.01, 0.5, 6000.0, 4000.0, 0.0005, 0.003, 2000.0)
		_push(out, "scrape", s, 0.28)
	# --- Wren panting (breath in / out) ---
	for v in 2:
		s._start(0.3)
		s._noise(0.0, 0.26, 1.0, 2800.0 + v * 300.0, 2200.0, 0.08, 0.1, 700.0)
		s._tone(0.0, 0.2, 560.0, 640.0, 0.05, 0.05, 0.08, 0)
		_push(out, "pant_in", s, 0.24)
		s._start(0.36)
		s._noise(0.0, 0.32, 1.0, 1900.0 + v * 200.0, 1100.0, 0.02, 0.12, 400.0)
		s._tone(0.0, 0.18, 380.0 + v * 20.0, 300.0, 0.18, 0.01, 0.08, 4)
		_push(out, "pant_out", s, 0.28)
	# --- low-health heartbeat: lub-dub
	s._start(0.5)
	s._tone(0.0, 0.12, 70.0, 50.0, 1.0, 0.004, 0.04, 0)
	s._tone(0.18, 0.12, 62.0, 46.0, 0.7, 0.004, 0.04, 0)
	_push(out, "heartbeat", s, 0.5)
	# --- birds ---
	for v in 3:
		s._start(0.9)    # songbird trill phrase
		var st := 0.0
		var base: float = [2800.0, 3300.0, 2400.0][v]
		for k in 5 + v:
			var f: float = base * s._rng.randf_range(0.85, 1.3)
			s._tone(st, 0.07, f, f * s._rng.randf_range(0.8, 1.4), s._rng.randf_range(0.5, 1.0), 0.004, 0.03, 0)
			st += s._rng.randf_range(0.07, 0.12)
		_push(out, "songbird", s, 0.3)
	for v in 2:
		s._start(1.0)    # gull: "kyow kyow"
		for k in 2 + v:
			var t0 := k * 0.26
			s._tone(t0, 0.22, 1300.0, 820.0, 1.0, 0.02, 0.1, 2)
			s._noise(t0, 0.2, 0.3, 3000.0, 1500.0, 0.02, 0.08, 800.0)
		s._lowpass(3200.0)
		_push(out, "gull", s, 0.3)
	s._start(1.2)        # owl: hoo-hoo
	s._tone(0.0, 0.35, 380.0, 360.0, 1.0, 0.06, 0.15, 0)
	s._tone(0.5, 0.55, 380.0, 340.0, 1.0, 0.08, 0.25, 0)
	_push(out, "owl", s, 0.3)
	# --- night wind chimes: soft pentatonic bells ---
	var pent := [1046.5, 1174.7, 1318.5, 1568.0, 1760.0, 2093.0]
	for v in 4:
		s._start(2.4)
		var t1 := 0.0
		for k in 3 + v % 2:
			var f2: float = pent[s._rng.randi() % pent.size()]
			s._tone(t1, 2.0, f2, f2, s._rng.randf_range(0.5, 1.0), 0.002, 0.7, 3)
			t1 += s._rng.randf_range(0.12, 0.4)
		_push(out, "chime", s, 0.25)
	# --- Windmere town bell (rings the hours)
	s._start(3.0)
	for pr in [[1.0, 1.0, 1.2], [2.0, 0.6, 0.9], [2.4, 0.45, 0.7], [3.0, 0.3, 0.5], [4.2, 0.2, 0.35], [0.5, 0.5, 1.6]]:
		s._tone(0.0, 2.9, 392.0 * float(pr[0]), 392.0 * float(pr[0]), float(pr[1]), 0.002, float(pr[2]), 0)
	_push(out, "bell", s, 0.45)
	# --- keep: drips + stone groan ---
	for v in 3:
		s._start(0.5)
		var fd: float = [900.0, 1250.0, 1600.0][v]
		s._tone(0.0, 0.08, fd, fd * 2.2, 1.0, 0.001, 0.025, 0)
		s._tone(0.0, 0.4, fd * 1.5, fd * 1.5, 0.15, 0.001, 0.15, 3)
		_push(out, "drip", s, 0.32)
	s._start(2.0)
	s._creak(0.0, 1.6, 1.0)
	s._noise(0.0, 1.8, 0.5, 300.0, 120.0, 0.3, 0.6)
	s._lowpass(900.0)
	_push(out, "stone_groan", s, 0.3)
	# --- crowd cheer at Spike Sands ---
	for v in 2:
		s._start(2.2)
		s._noise(0.0, 2.1, 1.0, 1800.0, 2400.0, 0.25, 0.7, 300.0, 7.0 + v * 2.0)
		s._noise(0.05, 1.6, 0.5, 3500.0, 3000.0, 0.15, 0.5, 900.0, 11.0)
		for k in 6:
			var f3: float = s._rng.randf_range(500.0, 1200.0)
			s._tone(s._rng.randf_range(0.0, 0.6), 0.5, f3, f3 * 1.3, 0.12, 0.05, 0.2, 2)
		_push(out, "cheer", s, 0.4)
	# --- boat: hull creak, sail luff, bow slap ---
	for v in 3:
		s._start(0.7)
		s._creak(0.0, 0.5 + v * 0.08, 1.0)
		s._lowpass(1400.0 + v * 300.0)
		_push(out, "creak", s, 0.35)
	for v in 2:
		s._start(0.55)
		s._noise(0.0, 0.5, 1.0, 900.0, 1800.0, 0.02, 0.15, 150.0, 22.0 + v * 6.0)
		_push(out, "luff", s, 0.35)
	for v in 3:
		s._start(0.4)
		s._noise(0.0, 0.35, 1.0, 2200.0, 500.0, 0.003, 0.08, 120.0)
		s._tone(0.0, 0.08, 120.0, 70.0, 0.4, 0.002, 0.03, 0)
		_push(out, "slap", s, 0.35)
	return out


func _push(out: Dictionary, n: String, s: Object, peak: float) -> void:
	s._normalize(peak)
	if not out.has(n):
		out[n] = []
	out[n].append(s._wav(false, SR))
