extends RefCounted
## BIOSLOP music renderer: a small synth + 16th-note sequencer (static, thread-safe).
## Songs are Dictionaries (see bs_audio_songs.gd for the format and every theme).
## Renders to a 22 kHz stereo AudioStreamWAV (looping unless song.loop == false).
##
## Worker-thread jobs (main thread calls request / poll; results are cached for the session):
##   Song.request("m1")      start rendering on WorkerThreadPool (no-op if done or running)
##   Song.poll("m1")         -> AudioStreamWAV or null while still rendering
##   Song.finish_all()       abort + wait (call when leaving, so no job outlives the scene)

const D = preload("res://scripts/bs_audio_dsp.gd")
const Songs = preload("res://scripts/bs_audio_songs.gd")
const SR := 22050
const PC := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
const QUAL := {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11],
	"5": [0, 7], "sus4": [0, 5, 7], "sus2": [0, 2, 7], "dim": [0, 3, 6], "aug": [0, 4, 8], "6": [0, 4, 7, 9],
	"m6": [0, 3, 7, 9], "add9": [0, 4, 7, 14], "9": [0, 4, 7, 10, 14], "m9": [0, 3, 7, 10, 14], "7b9": [0, 4, 7, 10, 13],
	"dim7": [0, 3, 6, 9], "m7b5": [0, 3, 6, 10]}

## Instrument presets (see _synth): wave, det (cents), atk, dec, sus, rel, lp0 -> lp1 over lpt,
## drive, post (post-drive low-pass), vib/vrate/vdel, sub, oct2, trem, amp.
const INST := {
	"gtr": {"wave": "saw", "det": [-8.0, 7.0], "atk": 0.003, "dec": 0.9, "sus": 0.7, "rel": 0.06, "lp0": 3200.0, "lp1": 2300.0, "lpt": 0.2, "drive": 7.0, "post": 3000.0, "amp": 0.5},
	"mute": {"wave": "saw", "det": [-6.0, 6.0], "atk": 0.002, "dec": 0.08, "sus": 0.0, "rel": 0.03, "lp0": 1900.0, "lp1": 600.0, "lpt": 0.05, "drive": 6.0, "post": 2200.0, "amp": 0.55},
	"lead": {"wave": "pulse", "det": [-5.0, 5.0], "atk": 0.006, "dec": 0.3, "sus": 0.85, "rel": 0.1, "lp0": 5200.0, "lp1": 3600.0, "lpt": 0.15, "vib": 0.006, "vrate": 5.5, "vdel": 0.18, "drive": 1.3, "amp": 0.5},
	"saw": {"wave": "saw", "det": [-12.0, 0.0, 12.0], "atk": 0.01, "dec": 0.4, "sus": 0.85, "rel": 0.15, "lp0": 4800.0, "lp1": 3400.0, "lpt": 0.2, "vib": 0.005, "vrate": 5.5, "vdel": 0.2, "amp": 0.4},
	"sq": {"wave": "sq", "det": [0.0], "atk": 0.002, "dec": 0.2, "sus": 0.7, "rel": 0.06, "lp0": 6000.0, "lp1": 4500.0, "lpt": 0.1, "vib": 0.008, "vrate": 6.0, "vdel": 0.12, "amp": 0.4},
	"brass": {"wave": "saw", "det": [-7.0, 7.0], "atk": 0.03, "dec": 0.5, "sus": 0.8, "rel": 0.1, "lp0": 450.0, "lp1": 2400.0, "lpt": 0.06, "vib": 0.004, "vrate": 5.5, "vdel": 0.25, "drive": 1.4, "amp": 0.5},
	"trumpet": {"wave": "saw", "det": [-3.0, 3.0], "atk": 0.025, "dec": 0.4, "sus": 0.85, "rel": 0.08, "lp0": 600.0, "lp1": 3300.0, "lpt": 0.05, "vib": 0.007, "vrate": 5.8, "vdel": 0.2, "drive": 1.3, "amp": 0.45},
	"bone": {"wave": "saw", "det": [-4.0, 4.0], "atk": 0.05, "dec": 0.5, "sus": 0.85, "rel": 0.12, "lp0": 300.0, "lp1": 1300.0, "lpt": 0.08, "vib": 0.022, "vrate": 4.8, "vdel": 0.22, "amp": 0.55},
	"bass": {"wave": "saw", "det": [0.0], "atk": 0.002, "dec": 0.25, "sus": 0.6, "rel": 0.05, "lp0": 2000.0, "lp1": 550.0, "lpt": 0.07, "drive": 1.8, "sub": 0.6, "amp": 0.6},
	"sub": {"wave": "sin", "det": [0.0], "atk": 0.003, "dec": 0.3, "sus": 0.9, "rel": 0.05, "lp0": 3000.0, "lp1": 3000.0, "lpt": 0.1, "oct2": 0.3, "drive": 1.3, "amp": 0.7},
	"pad": {"wave": "saw", "det": [-14.0, -4.0, 6.0, 15.0], "atk": 0.3, "dec": 1.0, "sus": 0.9, "rel": 0.5, "lp0": 1100.0, "lp1": 1500.0, "lpt": 0.5, "amp": 0.25},
	"choir": {"wave": "tri", "det": [-10.0, 0.0, 10.0], "atk": 0.25, "dec": 1.0, "sus": 0.9, "rel": 0.5, "lp0": 1800.0, "lp1": 1800.0, "lpt": 0.3, "vib": 0.008, "vrate": 5.0, "vdel": 0.1, "oct2": 0.25, "amp": 0.3},
	"pluck": {"wave": "sq", "det": [-4.0, 4.0], "atk": 0.001, "dec": 0.15, "sus": 0.0, "rel": 0.05, "lp0": 5000.0, "lp1": 700.0, "lpt": 0.08, "amp": 0.45},
	"rink": {"wave": "organ", "det": [-4.0, 4.0], "atk": 0.008, "dec": 0.4, "sus": 0.9, "rel": 0.08, "lp0": 5200.0, "lp1": 4200.0, "lpt": 0.2, "vib": 0.014, "vrate": 6.8, "vdel": 0.0, "amp": 0.4},
	"organ": {"wave": "organ", "det": [0.0], "atk": 0.01, "dec": 0.5, "sus": 1.0, "rel": 0.06, "lp0": 5000.0, "lp1": 4000.0, "lpt": 0.2, "vib": 0.004, "vrate": 6.5, "vdel": 0.0, "amp": 0.35},
	"surf": {"wave": "saw", "det": [-3.0, 3.0], "atk": 0.002, "dec": 0.6, "sus": 0.7, "rel": 0.06, "lp0": 3800.0, "lp1": 1900.0, "lpt": 0.05, "drive": 1.6, "trem": 14.0, "amp": 0.5},
	"bell": {"wave": "fm", "det": [0.0], "atk": 0.001, "dec": 0.9, "sus": 0.0, "rel": 0.3, "lp0": 7000.0, "lp1": 7000.0, "lpt": 0.1, "amp": 0.4},
	"stab": {"wave": "saw", "det": [-10.0, 10.0], "atk": 0.004, "dec": 0.12, "sus": 0.25, "rel": 0.06, "lp0": 3500.0, "lp1": 900.0, "lpt": 0.08, "drive": 1.4, "amp": 0.45},
}

static var _mx := Mutex.new()
static var _done := {}         # theme -> AudioStreamWAV
static var _tasks := {}        # theme -> task id (main thread only)
static var abort := false


## high = the theme is wanted right now (jumps ahead of low-priority work such as
## Goober's own boot-time renders); prefetches stay low priority.
static func request(name: String, high: bool = false) -> void:
	_mx.lock()
	var have := _done.has(name)
	_mx.unlock()
	if have or _tasks.has(name) or not Songs.has_song(name):
		return
	abort = false
	var scr: Script = load("res://scripts/bs_audio_song.gd")
	_tasks[name] = WorkerThreadPool.add_task(Callable(scr, "_job").bind(name), high, "bs music " + name)


static func poll(name: String) -> AudioStreamWAV:
	if _tasks.has(name) and WorkerThreadPool.is_task_completed(_tasks[name]):
		WorkerThreadPool.wait_for_task_completion(_tasks[name])
		_tasks.erase(name)
	_mx.lock()
	var w: AudioStreamWAV = _done.get(name)
	_mx.unlock()
	return w


## Hands over an already-rendered theme (tests render on the main thread).
static func put(name: String, w: AudioStreamWAV) -> void:
	if w == null:
		return
	_mx.lock()
	if not _done.has(name):
		_done[name] = w
	_mx.unlock()


static func busy() -> bool:
	return not _tasks.is_empty()


static func finish_all() -> void:
	abort = true
	for n in _tasks.keys():
		WorkerThreadPool.wait_for_task_completion(_tasks[n])
	_tasks.clear()
	abort = false


static func _job(name: String) -> void:
	var song := Songs.get_song(name)
	var key := "%d_%d_%d" % [hash(str(song)), hash(str(INST)), CACHE_VER]
	var w := _cache_load(name, key)
	if w == null:
		w = render(song)
		if w == null:
			return
		_cache_store(name, key, w)
	_mx.lock()
	_done[name] = w
	_mx.unlock()


## Disk cache (user://cache/bs_music): keyed by the song data, the instrument table and
## CACHE_VER (bump it when the synth code changes), so later launches load in ms.
const CACHE_VER := 3
const CACHE_DIR := "user://cache/bs_music"


static func _cache_load(name: String, key: String) -> AudioStreamWAV:
	if "--no-audio-cache" in OS.get_cmdline_user_args():
		return null
	var f := FileAccess.open(CACHE_DIR.path_join(name + ".pcm"), FileAccess.READ)
	if f == null:
		return null
	var meta = f.get_var()
	if not (meta is Dictionary) or str(meta.get("key", "")) != key:
		return null
	var data := f.get_buffer(int(meta.get("bytes", 0)))
	if data.is_empty() or data.size() != int(meta.get("bytes", -1)):
		return null
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.stereo = true
	w.mix_rate = SR
	w.data = data
	if int(meta.get("loop_end", -1)) > 0:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(meta["loop_end"])
	w.set_meta("nan", 0)
	return w


static func _cache_store(name: String, key: String, w: AudioStreamWAV) -> void:
	if abort or "--no-audio-cache" in OS.get_cmdline_user_args():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	var path := CACHE_DIR.path_join(name + ".pcm")
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	var data := w.data
	f.store_var({"key": key, "bytes": data.size(), "loop_end": w.loop_end if w.loop_mode == AudioStreamWAV.LOOP_FORWARD else -1})
	f.store_buffer(data)
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))
	_mx.lock()
	_done[name] = w
	_mx.unlock()


# ------------------------------------------------------------------ rendering

static func render(song: Dictionary) -> AudioStreamWAV:
	if song.is_empty():
		return null
	var bpm := float(song.get("bpm", 140.0))
	var st := 60.0 / bpm / 4.0
	var swing := float(song.get("swing", 0.0))
	var passes := maxi(1, int(song.get("passes", 1)))
	var one := _chords(str(song["chords"]))
	var pass_steps := 0
	for c in one:
		pass_steps += int(c[1])
	var chords: Array = []
	for k in passes:
		for c in one:
			chords.append([int(c[0]) + k * pass_steps, c[1], c[2], c[3]])
	var total := pass_steps * passes
	var loop := bool(song.get("loop", true))
	var n_loop := int(round(total * st * SR))
	var n := n_loop if loop else n_loop + int(float(song.get("tail", 2.5)) * SR)
	var L := PackedFloat32Array()
	L.resize(n)
	var R := PackedFloat32Array()
	R.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(song.get("chords", "")))
	var cache := {}
	var ctx := {"st": st, "swing": swing, "total": total, "n_loop": n_loop, "loop": loop, "chords": chords, "pass_steps": pass_steps}
	for part in song["parts"]:
		if abort:
			return null
		var p: Dictionary = part
		if p.has("drums"):
			_drums(L, R, p, ctx, cache, rng)
		elif p.has("notes"):
			_melody(L, R, p, ctx, cache, rng)
		elif p.has("pat"):
			_chordpart(L, R, p, ctx, cache, rng)
	if not loop:
		# one-shot jingles get a hall tail so the last chord rings out instead of stopping
		var wet := float(song.get("reverb", 0.3))
		L = D.reverb(L, wet, 1.1, 0.0, 0.3)
		R = D.reverb(R, wet, 1.15, 0.0, 0.3)
		D.edges(L, 0.0, 0.3)
		D.edges(R, 0.0, 0.3)
	return _master(L, R, n_loop if loop else -1, float(song.get("gain", 1.0)))


static func _t(step: float, ctx: Dictionary, sw: float) -> int:
	var st: float = ctx["st"]
	var sec := step * st
	if int(step) % 4 == 2:
		sec += sw * st
	return int(sec * SR)


## "bars" ranges count within one pass; "pass": [0, 1] limits a part to some passes.
static func _in_bars(p: Dictionary, step: int, ctx: Dictionary) -> bool:
	var ps: int = ctx["pass_steps"]
	if p.has("pass") and not (step / ps in p["pass"]):
		return false
	if not p.has("bars"):
		return true
	var bar := (step % ps) / 16
	for r in p["bars"]:
		if bar >= int(r[0]) and bar < int(r[1]):
			return true
	return false


static func _put(L: PackedFloat32Array, R: PackedFloat32Array, s: PackedFloat32Array, at: int, vol: float, pan: float, ctx: Dictionary) -> void:
	var a := (clampf(pan, -1.0, 1.0) + 1.0) * PI * 0.25
	var gl := vol * cos(a) * 1.41
	var gr := vol * sin(a) * 1.41
	var n := L.size()
	var nl: int = ctx["n_loop"]
	var loop: bool = ctx["loop"]
	for k in s.size():
		var i := at + k
		if i >= n:
			if not loop:
				break
			i -= nl
			if i >= n:
				break
		L[i] += s[k] * gl
		R[i] += s[k] * gr


static func _chords(s: String) -> Array:
	var out: Array = []
	var at := 0
	for tok in s.replace("|", " ").split(" ", false):
		var beats := 4.0
		var name := tok
		if ":" in tok:
			name = tok.get_slice(":", 0)
			beats = float(tok.get_slice(":", 1))
		var root: int = PC.get(name.substr(0, 1), 0)
		var i := 1
		if name.length() > 1 and name[1] == "#":
			root += 1
			i = 2
		elif name.length() > 1 and name[1] == "b":
			root -= 1
			i = 2
		var q := name.substr(i)
		var ivs: Array = QUAL.get(q, [0, 4, 7])
		var len := int(beats * 4)
		out.append([at, len, posmod(root, 12), ivs])
		at += len
	return out


static func _chord_at(ctx: Dictionary, step: int) -> Array:
	var cs: Array = ctx["chords"]
	var s := step % int(ctx["total"])
	for c in cs:
		if s >= int(c[0]) and s < int(c[0]) + int(c[1]):
			return c
	return cs[0]


static func _tones(c: Array, low: int, ch: String) -> Array:
	var root := low + posmod(int(c[2]) - low, 12)
	var ivs: Array = c[3]
	match ch:
		"p":
			return [root, root + 7, root + 12]
		"P":
			return [root, root + 7]
		"c":
			var v: Array = []
			for iv in ivs:
				v.append(root + int(iv))
			return v
		"o":
			return [root + 12]
	var idx := int(ch)
	var all: Array = []
	for o in 4:
		for iv in ivs:
			all.append(root + int(iv) % 12 + 12 * o)
	all.sort()
	return [all[clampi(idx, 0, all.size() - 1)]]


static func _chordpart(L: PackedFloat32Array, R: PackedFloat32Array, p: Dictionary, ctx: Dictionary, cache: Dictionary, rng: RandomNumberGenerator) -> void:
	var pat := str(p["pat"]).replace(" ", "").replace("|", "")
	var pl := pat.length()
	if pl == 0:
		return
	var total: int = ctx["total"]
	var low := int(p.get("low", 40))
	var inst := str(p.get("inst", "gtr"))
	var vol := float(p.get("vol", 0.5))
	var pan := float(p.get("pan", 0.0))
	var dbl := bool(p.get("double", false))
	for step in total:
		var ch := pat[step % pl]
		if ch == "." or ch == "-" or not _in_bars(p, step, ctx):
			continue
		var j := step + 1
		while j < total and pat[j % pl] == ".":
			j += 1
		var c := _chord_at(ctx, step)
		var midis := _tones(c, low, ch)
		var dur := (j - step) * float(ctx["st"])
		var s := _note(inst, midis, dur, cache, rng)
		var at := _t(step, ctx, float(p.get("swing", ctx["swing"])))
		if dbl:
			_put(L, R, s, at, vol * 0.75, -0.8, ctx)
			_put(L, R, s, at + int(0.013 * SR), vol * 0.75, 0.8, ctx)
		else:
			_put(L, R, s, at, vol, pan, ctx)


static func _melody(L: PackedFloat32Array, R: PackedFloat32Array, p: Dictionary, ctx: Dictionary, cache: Dictionary, rng: RandomNumberGenerator) -> void:
	var evs: Array = []   # [step, len, midis]
	var at := 0
	var dur := 4
	for tok in str(p["notes"]).replace("|", " ").split(" ", false):
		var name := tok
		if ":" in tok:
			name = tok.get_slice(":", 0)
			dur = int(tok.get_slice(":", 1))
		if name != "-" and name != "r":
			var ms: Array = []
			for nn in name.split("+"):
				ms.append(_midi(nn) + 12 * int(p.get("oct", 0)))
			evs.append([at, dur, ms])
		at += dur
	var mlen := at
	if mlen <= 0:
		return
	var total: int = ctx["total"]
	var inst := str(p.get("inst", "lead"))
	var vol := float(p.get("vol", 0.5))
	var pan := float(p.get("pan", 0.0))
	var off := int(p.get("start", 0))
	var rep := off
	while rep < total:
		for e in evs:
			var step: int = rep + int(e[0])
			if step >= total:
				break
			if not _in_bars(p, step, ctx):
				continue
			var s := _note(inst, e[2], int(e[1]) * float(ctx["st"]), cache, rng)
			_put(L, R, s, _t(step, ctx, float(p.get("swing", ctx["swing"]))), vol, pan, ctx)
			if p.has("echo"):
				var ec: Array = p["echo"]   # [steps, gain, pan]
				_put(L, R, s, _t(step + float(ec[0]), ctx, float(p.get("swing", ctx["swing"]))), vol * float(ec[1]), float(ec[2]), ctx)
		rep += mlen
		if bool(p.get("once", false)):
			break


static func _midi(s: String) -> int:
	var pc: int = PC.get(s.substr(0, 1).to_upper(), 0)
	var i := 1
	if s.length() > 1 and s[1] == "#":
		pc += 1
		i = 2
	elif s.length() > 1 and s[1] == "b":
		pc -= 1
		i = 2
	var o := int(s.substr(i)) if s.length() > i else 4
	return 12 * (o + 1) + pc


static func _note(inst: String, midis: Array, dur: float, cache: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var key := "%s|%s|%d" % [inst, str(midis), int(dur * 1000.0)]
	if cache.has(key):
		return cache[key]
	var s := _synth(midis, dur, INST.get(inst, INST["lead"]), rng)
	cache[key] = s
	return s


## One note (or a chord, summed before the drive so power chords growl).
static func _synth(midis: Array, dur: float, o: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var rel := float(o.get("rel", 0.08))
	var n := int((dur + rel) * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var wave := str(o.get("wave", "saw"))
	var dets: Array = o.get("det", [0.0])
	var atk := maxf(0.001, float(o.get("atk", 0.005)))
	var dec := maxf(0.01, float(o.get("dec", 0.3)))
	var sus := float(o.get("sus", 0.8))
	var vib := float(o.get("vib", 0.0))
	var vrate := float(o.get("vrate", 5.5))
	var vdel := float(o.get("vdel", 0.2))
	var sub := float(o.get("sub", 0.0))
	var oct2 := float(o.get("oct2", 0.0))
	var trem := float(o.get("trem", 0.0))
	var lp0 := float(o.get("lp0", 4000.0))
	var lp1 := float(o.get("lp1", 3000.0))
	var lpt := maxf(0.005, float(o.get("lpt", 0.1)))
	var nv := midis.size() * dets.size()
	var freqs := PackedFloat64Array()
	var phs := PackedFloat64Array()
	for m in midis:
		for dc in dets:
			freqs.append(D.midi_hz(float(m)) * pow(2.0, float(dc) / 1200.0))
			phs.append(rng.randf())
	var f_root := D.midi_hz(float(midis[0]))
	var sph := 0.0
	var oph := 0.0
	var mph := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var a := 0.5
	var norm := 1.0 / sqrt(float(nv))
	var edec := 1.0
	var dk := exp(-1.0 / (dec * SR))
	var wi := ["saw", "sq", "pulse", "tri", "sin", "organ", "fm"].find(wave)
	for k in n:
		var t := float(k) / SR
		var env := 0.0
		if t < atk:
			env = t / atk
		else:
			env = sus + (1.0 - sus) * edec
			edec *= dk
		if t > dur:
			env *= maxf(0.0, 1.0 - (t - dur) / rel)
		if trem > 0.0:
			var tf := fmod(t * trem, 1.0)
			env *= 0.45 + 0.55 * (1.0 - tf) * (1.0 - tf)
		var vm := 1.0
		if vib > 0.0 and t > vdel:
			vm += vib * minf(1.0, (t - vdel) * 3.0) * sin(TAU * vrate * t)
		if k % 16 == 0:
			var fc := lp1 + (lp0 - lp1) * exp(-t / lpt)
			a = 1.0 - exp(-TAU * minf(fc, SR * 0.45) / SR)
		var x := 0.0
		for v in nv:
			var ph := phs[v] + freqs[v] * vm / SR
			ph -= floorf(ph)
			phs[v] = ph
			match wi:
				0:
					x += 2.0 * ph - 1.0
				1:
					x += 1.0 if ph < 0.5 else -1.0
				2:
					x += 1.0 if ph < 0.3 else -1.0
				3:
					x += 4.0 * absf(ph - 0.5) - 1.0
				4:
					x += sin(TAU * ph)
				5:
					x += sin(TAU * ph) + 0.55 * sin(TAU * 2.0 * ph) + 0.3 * sin(TAU * 3.0 * ph) + 0.18 * sin(TAU * 4.0 * ph)
				6:
					mph += freqs[v] * 3.5 / SR
					x += sin(TAU * ph + 2.2 * exp(-t * 6.0) * sin(TAU * mph))
		x *= norm
		if sub > 0.0:
			sph += f_root * 0.5 * vm / SR
			sph -= floorf(sph)
			x += sin(TAU * sph) * sub
		if oct2 > 0.0:
			oph += f_root * 2.0 * vm / SR
			oph -= floorf(oph)
			x += sin(TAU * oph) * oct2
		y1 += (x - y1) * a
		y2 += (y1 - y2) * a
		b[k] = y2 * env
	var dr := float(o.get("drive", 0.0))
	if dr > 0.0:
		D.drive(b, dr)
		# re-apply the envelope's tail so the drive doesn't make the release a hard stop
		var post := float(o.get("post", 0.0))
		if post > 0.0:
			D.lp(b, post)
			D.hp(b, 90.0)
	D.scale(b, float(o.get("amp", 0.5)))
	D.edges(b, 0.0015, minf(0.02, rel))
	return b


# ------------------------------------------------------------------ drums

static func _drums(L: PackedFloat32Array, R: PackedFloat32Array, p: Dictionary, ctx: Dictionary, cache: Dictionary, rng: RandomNumberGenerator) -> void:
	var total: int = ctx["total"]
	var kit: Dictionary = p["drums"]
	var fill: Dictionary = p.get("fill", {})
	var every := int(p.get("fill_every", 0))
	var vol := float(p.get("vol", 0.6))
	const PANS := {"k": 0.0, "s": 0.0, "h": 0.25, "o": 0.25, "c": -0.35, "r": 0.35, "t": -0.3, "T": 0.3, "x": 0.0, "m": 0.0}
	for step in total:
		if not _in_bars(p, step, ctx):
			continue
		var bar := step / 16
		var use := kit
		if every > 0 and not fill.is_empty() and (bar + 1) % every == 0:
			use = fill
		for voice in use:
			var pat := str(use[voice]).replace(" ", "").replace("|", "")
			if pat.is_empty():
				continue
			var ch := pat[(step if use == kit else step % 16) % pat.length()]
			var vel := 0.0
			match ch:
				"x": vel = 0.8
				"X": vel = 1.0
				"g": vel = 0.35
			if vel <= 0.0:
				continue
			var key := "drum_" + str(voice)
			if not cache.has(key):
				cache[key] = _drum(str(voice), rng)
			var jitter := rng.randf_range(-0.03, 0.03)
			_put(L, R, cache[key], _t(step, ctx, float(p.get("swing", ctx["swing"]))), vol * vel * (1.0 + jitter), float(PANS.get(voice, 0.0)), ctx)


static func _drum(v: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	match v:
		"k":   # kick: pitch-dropping thump + click
			b = D.buf(0.36)
			D.osc(b, 0.0, 0.32, 160.0, 42.0, 1.0, "sin", 0.001, 1.4)
			D.noise(b, 0.0, 0.006, 0.6, 9000.0, 4000.0, rng, 0.0, 1.0)
			D.drive(b, 1.6)
			D.scale(b, 0.95)
		"s":   # snare: body tone + bright noise, a little room
			b = D.buf(0.28)
			D.osc(b, 0.0, 0.09, 200.0, 165.0, 0.6, "tri", 0.001, 2.0)
			D.noise(b, 0.0, 0.22, 0.9, 8000.0, 3500.0, rng, 1100.0, 1.6)
			D.drive(b, 1.5)
			b = D.reverb(b, 0.22, 0.55, 0.35)
			D.scale(b, 0.8)
		"h":
			b = D.buf(0.06)
			D.noise(b, 0.0, 0.05, 0.5, 11000.0, 9000.0, rng, 7000.0, 2.0)
		"o":
			b = D.buf(0.32)
			D.noise(b, 0.0, 0.3, 0.45, 11000.0, 8000.0, rng, 6000.0, 1.3)
		"c":   # crash
			b = D.buf(1.7)
			D.noise(b, 0.0, 1.6, 0.6, 10000.0, 6000.0, rng, 3500.0, 1.5)
			for f in [3190.0, 4370.0, 5230.0]:
				D.osc(b, 0.0, 1.2, f, f * 0.98, 0.05, "sq", 0.001, 2.0)
			D.scale(b, 0.75)
		"r":   # ride
			b = D.buf(0.5)
			D.noise(b, 0.0, 0.45, 0.25, 11000.0, 9000.0, rng, 5000.0, 1.5)
			D.osc(b, 0.0, 0.4, 3180.0, 3180.0, 0.12, "tri", 0.001, 2.0)
		"t":
			b = D.buf(0.35)
			D.osc(b, 0.0, 0.32, 210.0, 140.0, 0.9, "sin", 0.001, 1.5)
			D.noise(b, 0.0, 0.05, 0.3, 3000.0, 1000.0, rng, 0.0, 2.0)
		"T":
			b = D.buf(0.45)
			D.osc(b, 0.0, 0.42, 125.0, 82.0, 1.0, "sin", 0.001, 1.5)
			D.noise(b, 0.0, 0.05, 0.3, 2500.0, 800.0, rng, 0.0, 2.0)
		"x":   # clap
			b = D.buf(0.3)
			for j in 3:
				D.noise(b, j * 0.011, 0.02, 0.7, 2800.0, 2000.0, rng, 800.0, 1.0)
			D.noise(b, 0.033, 0.22, 0.6, 2600.0, 1500.0, rng, 800.0, 2.0)
		"m":   # timpani-ish boom for marches and fanfares
			b = D.buf(0.9)
			D.osc(b, 0.0, 0.85, 98.0, 88.0, 1.0, "sin", 0.002, 1.2)
			D.osc(b, 0.0, 0.6, 196.0, 176.0, 0.3, "sin", 0.002, 1.5)
			D.noise(b, 0.0, 0.04, 0.4, 2000.0, 600.0, rng, 0.0, 2.0)
		_:
			b = D.buf(0.05)
	return b


# ------------------------------------------------------------------ master

## Normalise, gentle tanh glue, ~-1 dBFS peak.
## gain: a gentle theme (song "gain" < 1) sits quieter than the action themes.
static func _master(L: PackedFloat32Array, R: PackedFloat32Array, loop_end: int, gain: float = 1.0) -> AudioStreamWAV:
	var pk := maxf(D.peak(L), D.peak(R))
	var bad := 0
	for i in L.size():
		if is_nan(L[i]) or is_nan(R[i]):
			L[i] = 0.0
			R[i] = 0.0
			bad += 1
	var g := 1.0 / maxf(pk, 0.0001)
	var drv := 1.6
	var norm := 0.89 * clampf(gain, 0.1, 1.0) / tanh(drv)
	for i in L.size():
		L[i] = tanh(L[i] * g * drv) * norm
		R[i] = tanh(R[i] * g * drv) * norm
	var w := D.to_wav2(L, R, loop_end)
	w.set_meta("nan", bad)
	return w
