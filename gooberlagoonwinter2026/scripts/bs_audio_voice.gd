extends RefCounted
## BIOSLOP: a tiny formant "speech" synth (static, thread-safe). It reads a rough phonetic
## spelling, one syllable per space-separated token, and renders a voiced glottal buzz
## through three formant resonators plus noise for consonants. It isn't real speech, but
## the syllable rhythm, vowels and consonant hiss/pops make lines recognisable.
##
##   speak("HEH vee SLOP per!", {"f0": 82.0})
## Spelling: UPPER CASE = stressed syllable, "!" = extra punch, "?" = rising end,
## "|" = a short dramatic pause. Vowels: a e i o u, ee oo ay ai ie ow ou oy oi ar er ir ur or aw oh.
## Consonants: b d g p t k c q f v s z h l r w y m n j x, plus sh ch th ng.
## opts: f0 (Hz, default 85), form (formant scale, 1 = adult male), speed, rev (wet), size,
##   sub (sub-octave boom), bend (pitch-contour scale), vib, drive, breath.

const D = preload("res://scripts/bs_audio_dsp.gd")
const SR := 22050

const V := {
	"iy": [270.0, 2290.0, 3010.0], "ih": [390.0, 1990.0, 2550.0], "eh": [530.0, 1840.0, 2480.0],
	"ae": [660.0, 1720.0, 2410.0], "ah": [730.0, 1090.0, 2440.0], "aw": [570.0, 840.0, 2410.0],
	"ow": [500.0, 900.0, 2400.0], "uh": [640.0, 1190.0, 2390.0], "uw": [300.0, 870.0, 2240.0],
	"er": [490.0, 1350.0, 1690.0],
}
const NUC := {
	"a": ["ae"], "e": ["eh"], "i": ["ih"], "o": ["ah"], "u": ["uh"], "y": ["iy"],
	"ee": ["iy"], "ea": ["iy"], "oo": ["uw"], "ay": ["eh", "iy"], "ai": ["ah", "iy"], "ie": ["ah", "iy"],
	"ey": ["eh", "iy"], "ow": ["ah", "uw"], "ou": ["ah", "uw"], "oy": ["ow", "iy"], "oi": ["ow", "iy"],
	"ar": ["ah"], "er": ["er"], "ir": ["er"], "ur": ["er"], "or": ["ow"], "aw": ["aw"], "oa": ["ow", "uw"],
	"oh": ["ow", "uw"], "ah": ["ah"], "eh": ["eh"], "uh": ["uh"], "ih": ["ih"], "ue": ["uw"], "ui": ["uw"],
}
## open syllables (no coda) lengthen their vowel
const OPEN := {"a": ["ah"], "e": ["iy"], "i": ["iy"], "o": ["ow", "uw"], "u": ["uw"]}
## approximants / nasals: formants, duration, amp
const APPROX := {
	"l": [[360.0, 1100.0, 2600.0], 0.06, 0.8], "r": [[420.0, 1250.0, 1600.0], 0.07, 0.85],
	"w": [[300.0, 650.0, 2200.0], 0.06, 0.8], "y": [[280.0, 2250.0, 2900.0], 0.05, 0.8],
	"m": [[260.0, 1050.0, 2300.0], 0.075, 0.45], "n": [[260.0, 1600.0, 2600.0], 0.07, 0.45],
	"ng": [[260.0, 2000.0, 2700.0], 0.07, 0.45],
}
## fricatives: noise centre, bandwidth, duration, amp, voiced amount
const FRIC := {
	"s": [5600.0, 3000.0, 0.10, 0.55, 0.0], "z": [5200.0, 3000.0, 0.08, 0.4, 0.45],
	"sh": [2700.0, 1800.0, 0.11, 0.6, 0.0], "zh": [2600.0, 1800.0, 0.08, 0.45, 0.45],
	"f": [4200.0, 6000.0, 0.08, 0.28, 0.0], "v": [4000.0, 6000.0, 0.06, 0.18, 0.5],
	"th": [4800.0, 6000.0, 0.08, 0.22, 0.0],
}
## plosives: burst centre, bandwidth, burst amp, voiced
const PLOS := {
	"p": [900.0, 1600.0, 0.55, false], "t": [4300.0, 3000.0, 0.6, false], "k": [1900.0, 1400.0, 0.65, false],
	"b": [700.0, 1200.0, 0.4, true], "d": [3300.0, 2500.0, 0.4, true], "g": [1700.0, 1300.0, 0.45, true],
}


static func speak(text: String, opts: Dictionary = {}) -> PackedFloat32Array:
	var segs := phrase(text, opts)
	var out := render(segs, opts)
	var wet := float(opts.get("rev", 0.3))
	if wet > 0.0:
		out = D.reverb(out, wet, float(opts.get("size", 1.0)), float(opts.get("tail", 1.4)))
	var dr := float(opts.get("drive", 0.0))
	if dr > 0.0:
		D.scale(out, 1.0 / maxf(D.peak(out), 0.0001))
		D.drive(out, dr)
	D.edges(out, 0.002, 0.08)
	return out


## Text -> segment list. Each segment: {dur, fa, fb (formants), voice, asp, nz, nc, nbw, p0, p1}
static func phrase(text: String, opts: Dictionary) -> Array:
	var speed := float(opts.get("speed", 1.0))
	var bend := float(opts.get("bend", 1.0))
	var form := float(opts.get("form", 1.0))
	var toks := text.split(" ", false)
	var syls: Array = []
	for t in toks:
		if t == "|":
			syls.append({"pause": true})
			continue
		syls.append({"txt": t})
	var last := -1
	for i in syls.size():
		if not syls[i].has("pause"):
			last = i
	var segs: Array = []
	for i in syls.size():
		var sy: Dictionary = syls[i]
		if sy.has("pause"):
			segs.append(_sil(0.13 / speed))
			continue
		var raw: String = sy["txt"]
		var stressed := raw != raw.to_lower()
		var excl := raw.ends_with("!")
		var ques := raw.ends_with("?")
		var s := raw.to_lower().replace("!", "").replace("?", "").replace(",", "").replace("-", "")
		var parts := _split(s)
		var onset: Array = parts[0]
		var nuc: String = parts[1]
		var coda: Array = parts[2]
		var vt: Array = []
		if coda.is_empty() and OPEN.has(nuc):
			vt = OPEN[nuc]
		elif coda.size() == 1 and coda[0] == "h" and NUC.has(nuc + "h"):
			vt = NUC[nuc + "h"]
			coda = []
		else:
			vt = NUC.get(nuc, ["ah"])
		if coda.size() > 0 and coda[0] == "h":
			coda.remove_at(0)
		var fin := i == last
		var p0 := 0.0
		var p1 := -1.0
		var vd := 0.13
		if stressed:
			p0 = 3.0
			p1 = 1.5
			vd = 0.25
		if excl:
			p0 += 3.0
			p1 += 2.0
			vd *= 1.15
		if fin:
			vd *= 1.7
			if ques:
				p1 = p0 + 6.0
			else:
				p1 = p0 - 7.0
		if not coda.is_empty() and vt.size() == 1:
			vd *= 0.85
		p0 *= bend
		p1 *= bend
		vd /= speed
		var vf: Array = _vf(vt[0], form)
		var vf_end: Array = _vf(vt[vt.size() - 1], form)
		# onset consonants (glide into the vowel)
		for c in onset:
			_cons(segs, c, vf, p0, speed, form, true)
		if vt.size() == 1:
			segs.append(_voiced(vd, vf, vf, p0, p1, 1.0))
		else:
			segs.append(_voiced(vd * 0.55, vf, vf, p0, lerpf(p0, p1, 0.55), 1.0))
			segs.append(_voiced(vd * 0.45, vf, vf_end, lerpf(p0, p1, 0.55), p1, 1.0))
		for c in coda:
			_cons(segs, c, vf_end, p1, speed, form, false)
		if fin:
			segs.append(_sil(0.05))
		elif not stressed:
			segs.append(_sil(0.012 / speed))
	return segs


static func _vf(v: String, form: float) -> Array:
	var f: Array = V.get(v, V["ah"])
	return [f[0] * form, f[1] * form, f[2] * form]


static func _split(s: String) -> Array:
	var vow := "aeiou"
	var onset: Array = []
	var i := 0
	# onset: consonant tokens; a leading "y" or "w" before a vowel is a glide
	while i < s.length() and not (s[i] in vow) and not (s[i] == "y" and i > 0 and (i + 1 >= s.length() or not (s[i + 1] in vow))):
		var two := s.substr(i, 2)
		if two in ["sh", "ch", "th", "ng", "zh"]:
			onset.append(two)
			i += 2
		else:
			onset.append(s[i])
			i += 1
	var nuc := ""
	while i < s.length() and (s[i] in vow or (nuc != "" and s[i] in "yw" and nuc.length() == 1)):
		nuc += s[i]
		i += 1
		if nuc.length() >= 2:
			break
	if nuc == "" and i < s.length() and s[i] == "y":
		nuc = "y"
		i += 1
	if nuc.length() == 1 and i < s.length() and s[i] == "r" and NUC.has(nuc + "r"):
		nuc += "r"
		i += 1
	var coda: Array = []
	while i < s.length():
		var two := s.substr(i, 2)
		if two in ["sh", "ch", "th", "ng", "zh"]:
			coda.append(two)
			i += 2
		else:
			coda.append(s[i])
			i += 1
	if nuc == "":
		nuc = "uh"
	return [onset, nuc, coda]


static func _sil(d: float) -> Dictionary:
	return {"dur": d, "fa": [500.0, 1500.0, 2500.0], "fb": [500.0, 1500.0, 2500.0], "voice": 0.0, "asp": 0.0, "nz": 0.0, "nc": 3000.0, "nbw": 2000.0, "p0": 0.0, "p1": 0.0}


static func _voiced(d: float, fa: Array, fb: Array, p0: float, p1: float, amp: float) -> Dictionary:
	return {"dur": d, "fa": fa, "fb": fb, "voice": amp, "asp": 0.0, "nz": 0.0, "nc": 3000.0, "nbw": 2000.0, "p0": p0, "p1": p1}


static func _cons(segs: Array, c: String, vf: Array, p: float, speed: float, form: float, onset: bool) -> void:
	match c:
		"c", "q":
			c = "k"
		"x":
			_cons(segs, "k", vf, p, speed, form, onset)
			c = "s"
		"j":
			_cons(segs, "d", vf, p, speed, form, onset)
			c = "zh"
		"ch":
			_cons(segs, "t", vf, p, speed, form, onset)
			c = "sh"
	if APPROX.has(c):
		var a: Array = APPROX[c]
		var f: Array = [a[0][0] * form, a[0][1] * form, a[0][2] * form]
		var sg := _voiced(float(a[1]) / speed, f, f, p, p, float(a[2]))
		segs.append(sg)
	elif FRIC.has(c):
		var fr: Array = FRIC[c]
		var sg := _sil(float(fr[2]) / speed)
		sg["nz"] = fr[3]
		sg["nc"] = fr[0]
		sg["nbw"] = fr[1]
		sg["voice"] = fr[4] * 0.6
		sg["fa"] = vf
		sg["fb"] = vf
		sg["p0"] = p
		sg["p1"] = p
		segs.append(sg)
	elif PLOS.has(c):
		var pl: Array = PLOS[c]
		var clo := _sil((0.04 if onset else 0.03) / speed)
		if pl[3]:
			clo["voice"] = 0.12
			clo["fa"] = [220.0, 700.0, 2000.0]
			clo["fb"] = clo["fa"]
			clo["p0"] = p
			clo["p1"] = p
		segs.append(clo)
		var bu := _sil(0.022 / speed)
		bu["nz"] = pl[2]
		bu["nc"] = pl[0]
		bu["nbw"] = pl[1]
		bu["p0"] = p
		bu["p1"] = p
		if pl[3]:
			bu["voice"] = 0.3
			bu["fa"] = vf
			bu["fb"] = vf
		segs.append(bu)
		if not pl[3] and onset:
			var asp := _sil(0.035 / speed)
			asp["asp"] = 0.7
			asp["fa"] = vf
			asp["fb"] = vf
			asp["p0"] = p
			asp["p1"] = p
			segs.append(asp)
	elif c == "h":
		var sg := _sil(0.065 / speed)
		sg["asp"] = 1.0
		sg["fa"] = vf
		sg["fb"] = vf
		sg["p0"] = p
		sg["p1"] = p
		segs.append(sg)
	# anything else: ignored


## Segments -> mono buffer (continuous phase, smoothed formants, pitch and amplitudes).
static func render(segs: Array, opts: Dictionary) -> PackedFloat32Array:
	var f0 := float(opts.get("f0", 85.0))
	var sub := float(opts.get("sub", 0.0))
	var vib := float(opts.get("vib", 0.012))
	var breath := float(opts.get("breath", 0.05))
	var total := 0.0
	for s in segs:
		total += float(s["dur"])
	var n := int((total + 0.05) * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(segs.size()) + str(f0))
	var ph := 0.0
	var ph2 := 0.0
	var src_lp := 0.0
	var y1 := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var y2 := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var cf := PackedFloat64Array([500.0, 1500.0, 2500.0, 3000.0])
	var c1 := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var c2 := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var gn := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var bws := PackedFloat64Array([90.0, 110.0, 160.0, 2000.0])
	var fgain := PackedFloat64Array([1.0, 0.9, 0.55, 1.0])
	var av := 0.0
	var aa := 0.0
	var an := 0.0
	var semi := 0.0
	var idx := 0
	var first := true
	var tt := 0.0
	for s in segs:
		var sn := int(float(s["dur"]) * SR)
		var fa: Array = s["fa"]
		var fb: Array = s["fb"]
		var tv := float(s["voice"])
		var ta := float(s["asp"])
		var tz := float(s["nz"])
		var p0 := float(s["p0"])
		var p1 := float(s["p1"])
		bws[3] = float(s["nbw"])
		for k in sn:
			if idx >= n:
				break
			var u := float(k) / maxf(1.0, sn)
			if k % 32 == 0:
				var sm := 1.0 if first else 0.2
				first = false
				for j in 3:
					cf[j] = lerpf(cf[j], lerpf(float(fa[j]), float(fb[j]), u), sm)
				cf[3] = float(s["nc"])
				for j in 4:
					var r := exp(-PI * bws[j] / SR)
					c1[j] = 2.0 * r * cos(TAU * minf(cf[j], SR * 0.45) / SR)
					c2[j] = -r * r
					gn[j] = (1.0 - r) * fgain[j]
			var tsemi := lerpf(p0, p1, u)
			semi += (tsemi - semi) * 0.003
			av += (tv - av) * 0.004
			aa += (ta - aa) * 0.01
			an += (tz - an) * 0.02
			tt += 1.0 / SR
			var f := f0 * pow(2.0, semi / 12.0) * (1.0 + vib * sin(TAU * 5.2 * tt) + 0.004 * rng.randf_range(-1.0, 1.0))
			ph += f / SR
			ph -= floorf(ph)
			ph2 += f * 0.5 / SR
			ph2 -= floorf(ph2)
			# glottal-ish source: a saw, slightly smoothed, plus breath
			var g := (2.0 * ph - 1.0)
			src_lp += (g - src_lp) * 0.8
			var nz := rng.randf_range(-1.0, 1.0)
			var x := src_lp * av + nz * (aa * 0.9 + breath * av)
			var y := 0.0
			for j in 3:
				var yy := gn[j] * x + c1[j] * y1[j] + c2[j] * y2[j]
				y2[j] = y1[j]
				y1[j] = yy
				y += yy
			# consonant noise band
			var yn := gn[3] * nz * an + c1[3] * y1[3] + c2[3] * y2[3]
			y2[3] = y1[3]
			y1[3] = yn
			y = y * 6.0 + yn * 2.2
			if sub > 0.0:
				y += sin(TAU * ph2) * sub * av * 0.6
			out[idx] = y
			idx += 1
	D.hp(out, 55.0)
	return out
