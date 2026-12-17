extends RefCounted
## BIOSLOP sound effects, round 3: the party round (static, thread-safe; bs_sfx.gd plays them).
## Pillow Brawl, end-of-run awards, dare cards, the ghost heckler, hats & skins.
## Loop ids are built seamless (play them with sfx.start_loop). Jingle ids render through
## the music synth (bs_audio_sfx2._jingle).

const D = preload("res://scripts/bs_audio_dsp.gd")
const Voice = preload("res://scripts/bs_audio_voice.gd")
const Sfx2 = preload("res://scripts/bs_audio_sfx2.gd")
const SR := 22050

const IDS := [
	# Pillow Brawl (ARENA)
	"pillow_poof", "bonk_point", "horn_start", "horn_end", "sudden_death",
	# awards (AWARDS)
	"drumroll", "trophy_ding", "crowd_ooh", "crowd_aww",
	# dares (DARES)
	"dare_offer", "dare_accept", "dare_fail", "dare_win",
	# ghost heckler (GHOST)
	"ghost_boo", "ghost_bonk", "ghost_drift", "ghost_poke",
	# hats & skins (HATS)
	"hat_pop", "skin_swap",
]
## loop-built ids (use sfx.start_loop; play() gives one pass)
const LOOPS := ["ghost_drift"]
## rendered through the music synth (no edge fades: they carry their own envelopes)
const JINGLES := ["sudden_death", "dare_offer", "dare_fail", "dare_win"]

## id -> [max voices, min seconds between starts, pitch jitter, base dB]
const LIM := {
	"pillow_poof": [4, 0.04, 0.1, -3.0], "bonk_point": [4, 0.04, 0.05, -4.0], "horn_start": [1, 0.5, 0.0, -3.0],
	"horn_end": [1, 0.5, 0.0, -3.0], "sudden_death": [1, 1.0, 0.0, -2.0],
	"drumroll": [1, 1.0, 0.0, -4.0], "trophy_ding": [2, 0.15, 0.0, -4.0], "crowd_ooh": [1, 0.6, 0.04, -5.0],
	"crowd_aww": [1, 0.6, 0.04, -5.0],
	"dare_offer": [1, 0.6, 0.0, -3.0], "dare_accept": [1, 0.2, 0.0, -4.0], "dare_fail": [1, 1.0, 0.0, -3.0],
	"dare_win": [1, 1.0, 0.0, -3.0],
	"ghost_boo": [2, 0.4, 0.1, -5.0], "ghost_bonk": [3, 0.05, 0.1, -7.0], "ghost_drift": [4, 0.2, 0.0, -16.0],
	"ghost_poke": [3, 0.08, 0.1, -6.0],
	"hat_pop": [2, 0.08, 0.08, -5.0], "skin_swap": [2, 0.1, 0.05, -5.0],
}


static func build(id: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bs3_" + id)
	var b := PackedFloat32Array()
	var pk := 0.8
	match id:
		# ---------------------------------------------------------- Pillow Brawl
		"pillow_poof":
			# a soft feathery WHUMP: muffled noise burst, low thump, then a flutter of feathers
			b = D.buf(0.8)
			D.noise(b, 0.0, 0.22, 1.0, 1400.0, 250.0, rng, 60.0, 1.6, 0.004)
			D.osc(b, 0.0, 0.16, 120.0, 55.0, 0.7, "sin", 0.002, 1.6)
			for j in 9:
				var st := 0.08 + j * 0.06 + rng.randf() * 0.03
				D.noise(b, st, 0.05, 0.12 * (1.0 - j / 10.0), 6000.0, 3500.0, rng, 2500.0, 1.4, 0.004)
			b = D.reverb(b, 0.12, 0.5, 0.4)
			pk = 0.8
		"bonk_point":
			# a cartoon BONK plus a happy little point "ding"
			b = D.buf(0.45)
			D.osc(b, 0.0, 0.09, 720.0, 380.0, 0.8, "sin", 0.001, 2.2)
			D.osc(b, 0.0, 0.05, 1440.0, 760.0, 0.25, "tri", 0.001, 2.5)
			D.noise(b, 0.0, 0.012, 0.5, 6000.0, 3000.0, rng, 800.0, 1.0)
			D.osc(b, 0.08, 0.3, 1568.0, 1568.0, 0.25, "sin", 0.002, 2.0)
			D.osc(b, 0.12, 0.3, 2093.0, 2093.0, 0.22, "sin", 0.002, 2.0)
			pk = 0.75
		"horn_start":
			# a party air horn: two short toots then a long blast
			b = D.buf(1.45)
			for seg in [[0.0, 0.16], [0.22, 0.16], [0.46, 0.8]]:
				var s0: float = seg[0]
				var du: float = seg[1]
				for f in [415.0, 523.0, 622.0]:
					D.osc(b, s0, du, f * 0.985, f, 0.3, "saw", 0.012, 0.25, 0.003, 7.0)
			D.lp(b, 3200.0)
			D.drive(b, 1.5)
			b = D.reverb(b, 0.15, 0.8, 0.6)
			pk = 0.8
		"horn_end":
			# a referee's long, falling "that's time!" horn
			b = D.buf(1.9)
			for f in [330.0, 392.0, 494.0]:
				D.osc(b, 0.0, 1.4, f, f * 0.82, 0.32, "saw", 0.03, 0.35, 0.004, 6.0)
			D.lp(b, 2600.0)
			D.drive(b, 1.5)
			b = D.reverb(b, 0.2, 0.9, 0.8)
			pk = 0.8
		"sudden_death":
			b = Sfx2._jingle({"bpm": 120.0, "loop": false, "tail": 1.4, "chords": "Cm:2 G7:2", "parts": [
				{"drums": {"T": "X.......X.......", "m": "x.......x.......", "s": "....xxXX........"}, "vol": 0.55},
				{"inst": "organ", "pat": "c.......c.......", "low": 55, "vol": 0.35},
				{"inst": "brass", "notes": "C5:2 C5:2 Eb5:2 D5:2 B4:8", "vol": 0.42, "once": true},
				{"inst": "choir", "pat": "c.......c.......", "low": 60, "vol": 0.2},
				{"inst": "bass", "pat": "0.......0.......", "low": 31, "vol": 0.5},
			]})
		# ---------------------------------------------------------- awards
		"drumroll":
			# a 2.2 s snare roll swelling up, then a cymbal hit
			b = D.buf(3.2)
			var n_hits := 64
			for j in n_hits:
				var st := j * (2.2 / n_hits)
				var a := 0.15 + 0.6 * pow(float(j) / n_hits, 1.6)
				D.noise(b, st, 0.05, a, 5000.0, 2500.0, rng, 700.0, 2.0)
				D.osc(b, st, 0.03, 190.0, 160.0, a * 0.3, "tri", 0.001, 2.0)
			D.noise(b, 2.2, 0.9, 0.9, 9000.0, 4000.0, rng, 2500.0, 1.0)
			D.osc(b, 2.2, 0.2, 90.0, 50.0, 0.8, "sin", 0.002, 2.0)
			b = D.reverb(b, 0.15, 0.8, 0.8)
			pk = 0.8
		"trophy_ding":
			# a bright trophy ding with a sparkle on top
			b = D.buf(1.4)
			for f in [1047.0, 1319.0, 1568.0, 2093.0]:
				D.osc(b, 0.0, 1.2, f, f, 0.22, "sin", 0.001, 2.2)
				D.osc(b, 0.0, 0.5, f * 2.76, f * 2.76, 0.05, "sin", 0.001, 3.0)
			for j in 6:
				var f2: float = [2637.0, 3136.0, 3520.0, 4186.0, 3520.0, 4186.0][j]
				D.osc(b, 0.12 + j * 0.06, 0.25, f2, f2, 0.07, "sin", 0.001, 2.5)
			b = D.reverb(b, 0.2, 0.8, 1.0)
			pk = 0.7
		"crowd_ooh":
			b = _crowd("OOOH?", [120.0, 150.0, 175.0, 210.0, 240.0, 270.0], 1.15, rng)
			pk = 0.7
		"crowd_aww":
			b = _crowd("AAAW", [115.0, 140.0, 170.0, 205.0, 235.0, 265.0], 0.85, rng)
			pk = 0.7
		# ---------------------------------------------------------- dares
		"dare_offer":
			b = Sfx2._jingle({"bpm": 132.0, "loop": false, "tail": 1.2, "chords": "Dm:2 A7:2", "parts": [
				{"inst": "pluck", "notes": "D5:1 F5:1 A5:1 D6:1 Bb5:2 A5:2 C#6:8", "vol": 0.4, "once": true},
				{"inst": "bell", "notes": "-:4 F6:2 E6:2 A6:8", "vol": 0.18, "once": true},
				{"drums": {"T": "x...x...X.......", "c": "........X......."}, "vol": 0.45},
				{"inst": "bass", "pat": "0...0...0.......", "low": 38, "vol": 0.4},
			]})
		"dare_accept":
			# a rubber STAMP and a "ching"
			b = D.buf(0.6)
			D.osc(b, 0.0, 0.12, 160.0, 70.0, 0.8, "sin", 0.001, 2.0)
			D.noise(b, 0.0, 0.05, 0.6, 2500.0, 600.0, rng, 100.0, 2.0)
			D.osc(b, 0.08, 0.45, 1760.0, 1760.0, 0.25, "sin", 0.001, 2.2)
			D.osc(b, 0.08, 0.45, 2637.0, 2637.0, 0.18, "sin", 0.001, 2.2)
			pk = 0.75
		"dare_fail":
			# the sad trombone: wah, wah, wah, waaaaah
			b = Sfx2._jingle({"bpm": 84.0, "loop": false, "tail": 1.0, "chords": "C:4", "parts": [
				{"inst": "bone", "notes": "G4:3 -:1 F#4:3 -:1 F4:3 -:1 E4:12", "vol": 0.6, "once": true},
			]})
		"dare_win":
			b = Sfx2._jingle({"bpm": 156.0, "loop": false, "tail": 1.2, "chords": "D:2 G:2 A:2 D:2", "parts": [
				{"inst": "trumpet", "notes": "A4:1 D5:1 F#5:1 A5:3 F#5:2 A5:2 | B5:2 D6:2 C#6:2 E6:2 D6:8", "vol": 0.5, "once": true},
				{"inst": "trumpet", "notes": "-:6 D5:2 F#5:2 | G5:2 B5:2 A5:2 C#6:2 A5:8", "vol": 0.28, "pan": 0.3, "once": true},
				{"inst": "brass", "pat": "c.......c.......c...............", "low": 50, "vol": 0.28},
				{"inst": "bass", "pat": "0.......0.......0...............", "low": 38, "vol": 0.45},
				{"drums": {"k": "x...x...x...x...x...............", "s": "....x.......x.x.xxXX", "c": "................X..............."}, "vol": 0.5},
			]})
		# ---------------------------------------------------------- ghost heckler
		"ghost_boo":
			# a wobbly little "BOOO!" with a theremin swoop under it
			b = Voice.speak("BOOO!", {"f0": 290.0, "form": 1.25, "speed": 0.65, "rev": 0.35, "size": 0.9, "tail": 1.0,
				"vib": 0.09, "breath": 0.25, "bend": 1.6})
			var th := D.buf(float(b.size()) / SR)
			D.osc(th, 0.0, minf(0.9, float(b.size()) / SR), 520.0, 780.0, 0.18, "sin", 0.06, 0.6, 0.03, 6.0)
			for k in mini(b.size(), th.size()):
				b[k] += th[k]
			pk = 0.7
		"ghost_bonk":
			# a soft, glassy little tap (chip damage)
			b = D.buf(0.28)
			D.osc(b, 0.0, 0.12, 1180.0, 820.0, 0.6, "sin", 0.001, 2.0)
			D.osc(b, 0.0, 0.08, 2950.0, 2400.0, 0.15, "sin", 0.001, 2.5)
			D.noise(b, 0.0, 0.01, 0.2, 7000.0, 4000.0, rng, 1500.0, 1.0)
			b = D.reverb(b, 0.2, 0.4, 0.4)
			pk = 0.6
		"ghost_drift":
			# a quiet, airy whoosh with a faint theremin hum (seamless loop)
			var hum := Sfx2._periodic_hum(2.0, [440.0, 660.0], [0.3, 0.12], 0.5, 0.5, "sin")
			var air := _air(rng)
			b = PackedFloat32Array()
			b.resize(mini(hum.size(), air.size()))
			for k in b.size():
				b[k] = hum[k] * 0.5 + air[k]
			pk = 0.5
		"ghost_poke":
			# a tiny springy boing (a teammate gets a little bounce)
			b = D.buf(0.32)
			D.osc(b, 0.0, 0.28, 330.0, 700.0, 0.7, "sin", 0.002, 1.4, 0.1, 18.0)
			D.osc(b, 0.0, 0.2, 660.0, 1400.0, 0.12, "tri", 0.002, 1.6, 0.1, 18.0)
			pk = 0.7
		# ---------------------------------------------------------- hats & skins
		"hat_pop":
			# a cork POP and a sparkle
			b = D.buf(0.5)
			D.noise(b, 0.0, 0.015, 1.0, 5000.0, 2500.0, rng, 400.0, 1.0)
			D.osc(b, 0.0, 0.06, 900.0, 320.0, 0.6, "sin", 0.001, 2.0)
			for j in 4:
				var f: float = [2093.0, 2637.0, 3136.0, 4186.0][j]
				D.osc(b, 0.06 + j * 0.05, 0.2, f, f, 0.12, "sin", 0.001, 2.5)
			pk = 0.7
		"skin_swap":
			# a magic swish: a rising glide over a quick sparkly arpeggio
			b = D.buf(0.7)
			D.noise(b, 0.0, 0.4, 0.4, 1200.0, 6000.0, rng, 400.0, 0.8, 0.1)
			D.osc(b, 0.0, 0.45, 300.0, 1200.0, 0.3, "tri", 0.05, 0.8)
			for j in 5:
				var f: float = [784.0, 988.0, 1175.0, 1568.0, 1976.0][j]
				D.osc(b, 0.1 + j * 0.06, 0.25, f, f, 0.13, "sin", 0.002, 2.0)
			b = D.reverb(b, 0.2, 0.6, 0.6)
			pk = 0.7
		_:
			b = D.buf(0.1)
			D.osc(b, 0.0, 0.08, 600.0, 400.0, 0.4, "sq")
	if b.is_empty():
		return null
	if not (id in LOOPS) and not (id in JINGLES):
		D.edges(b, 0.001, 0.015)
	return D.to_wav(b, pk, false)


## A small studio crowd: several formant voices on one word, staggered and spread in pitch,
## with a soft murmur under them. `bend` < 1 sags (aww), > 1 lifts (ooh).
static func _crowd(word: String, f0s: Array, bend: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := D.buf(1.6)
	for i in f0s.size():
		var v := Voice.speak(word, {"f0": float(f0s[i]) * rng.randf_range(0.96, 1.04), "form": 0.95 + 0.06 * i,
			"speed": 0.55 + rng.randf() * 0.1, "rev": 0.0, "bend": bend, "vib": 0.03, "breath": 0.15})
		var off := int(rng.randf_range(0.0, 0.09) * SR)
		var g := 0.5 / sqrt(float(f0s.size()))
		for k in v.size():
			if off + k < out.size():
				out[off + k] += v[k] * g
	D.noise(out, 0.0, 1.2, 0.05, 900.0, 600.0, rng, 150.0, 0.8, 0.15)
	return D.reverb(out, 0.3, 1.0, 0.9)


## Two seconds of soft breathy air (cutoff drifts once per loop), crossfaded seamless.
static func _air(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.2 * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var hl := 0.0
	var ah := 1.0 - exp(-TAU * 300.0 / SR)
	var a := 0.1
	for k in n:
		var t := float(k) / SR
		if k % 16 == 0:
			var fc := 900.0 + 700.0 * (0.5 + 0.5 * sin(TAU * t / 2.0))
			a = 1.0 - exp(-TAU * fc / SR)
		lo += (rng.randf_range(-1.0, 1.0) - lo) * a
		lo2 += (lo - lo2) * a
		hl += (lo2 - hl) * ah
		b[k] = (lo2 - hl) * 0.8
	return Sfx2._loopify(b, int(0.2 * SR))
