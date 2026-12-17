extends RefCounted
## BIOSLOP sound effects, round 4: the desert chapters D1 "THE DUNE SEA" / D2 "SPICE CITADEL"
## (static, thread-safe; bs_sfx.gd plays them). Loop ids are built seamless: play them with
## sfx.start_loop(id, key, db, owner, pos) + sfx.loop_at(key, pos) + sfx.stop_loop(key).

const D = preload("res://scripts/bs_audio_dsp.gd")
const Sfx2 = preload("res://scripts/bs_audio_sfx2.gd")
const SR := 22050

const IDS := [
	"worm_rumble", "worm_chomp", "worm_surface", "thumper_thump", "thumper",
	"shield_ping", "shield_break", "flapcopter_loop", "spice_blow",
]
## loop-built ids (use sfx.start_loop; play() gives one pass)
const LOOPS := ["worm_rumble", "flapcopter_loop"]

## id -> [max voices, min seconds between starts, pitch jitter, base dB]
const LIM := {
	"worm_rumble": [2, 0.3, 0.0, -6.0], "worm_chomp": [2, 0.2, 0.06, 0.0], "worm_surface": [2, 0.4, 0.05, -2.0],
	"thumper_thump": [3, 0.12, 0.03, -3.0], "thumper": [2, 0.5, 0.0, -3.0], "shield_ping": [5, 0.04, 0.12, -7.0], "shield_break": [3, 0.1, 0.06, -3.0],
	"flapcopter_loop": [3, 0.2, 0.0, -10.0], "spice_blow": [2, 0.3, 0.05, -2.0],
}


static func build(id: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bs4_" + id)
	var b := PackedFloat32Array()
	var pk := 0.8
	match id:
		"worm_rumble":
			# a deep, grinding underground rumble (seamless 2 s loop): sub hum + gritty low noise
			var hum := Sfx2._periodic_hum(2.0, [31.0, 46.5, 62.0], [0.6, 0.3, 0.2], 2.0, 0.5, "sin")
			var grit := _noise_loop(rng, 140.0, 380.0, 30.0)
			b = PackedFloat32Array()
			b.resize(mini(hum.size(), grit.size()))
			for k in b.size():
				b[k] = hum[k] * 0.7 + grit[k] * 1.1
			pk = 0.65
		"worm_chomp":
			# Old Mouthy bites: a rising sand roar, a huge low CHOMP, crunchy grit and a gulp
			b = D.buf(1.5)
			D.noise(b, 0.0, 0.35, 0.5, 300.0, 1500.0, rng, 40.0, 0.6, 0.25)
			D.osc(b, 0.33, 0.45, 70.0, 32.0, 1.0, "sin", 0.002, 1.4)
			D.osc(b, 0.33, 0.2, 140.0, 60.0, 0.4, "tri", 0.002, 2.0)
			D.noise(b, 0.33, 0.18, 0.9, 2500.0, 400.0, rng, 80.0, 1.8)
			D.crackle(b, 0.35, 0.5, 26, 0.5, rng)
			D.osc(b, 0.85, 0.25, 180.0, 90.0, 0.35, "sin", 0.01, 1.2, 0.1, 9.0)
			b = D.reverb(b, 0.18, 1.0, 0.8)
			pk = 0.85
		"worm_surface":
			# the worm bursts up out of the sand: a whooshing eruption + sand hiss raining down
			b = D.buf(1.6)
			D.noise(b, 0.0, 0.6, 0.8, 200.0, 2200.0, rng, 40.0, 0.5, 0.35)
			D.osc(b, 0.45, 0.4, 55.0, 38.0, 0.8, "sin", 0.01, 1.5)
			D.noise(b, 0.5, 1.0, 0.35, 6000.0, 2500.0, rng, 1500.0, 1.0, 0.05)
			b = D.reverb(b, 0.2, 1.0, 0.8)
			pk = 0.85
		"thumper_thump":
			# one THUMP of the thumper (call it on every beat): a deep knock with a metal ring
			b = D.buf(0.6)
			D.osc(b, 0.0, 0.22, 95.0, 48.0, 1.0, "sin", 0.001, 1.8)
			D.noise(b, 0.0, 0.03, 0.6, 1800.0, 500.0, rng, 60.0, 2.0)
			D.osc(b, 0.0, 0.4, 412.0, 410.0, 0.12, "sin", 0.001, 2.2)
			D.osc(b, 0.0, 0.3, 1033.0, 1030.0, 0.06, "sin", 0.001, 2.5)
			pk = 0.85
		"thumper":
			# the THUMPER post: thump-thump-THUMP (about 3 beats over 1.6 s)
			b = D.buf(1.9)
			for j in 3:
				var st := j * 0.55
				var a := 0.75 + 0.25 * float(j == 2)
				D.osc(b, st, 0.22, 95.0, 48.0, a, "sin", 0.001, 1.8)
				D.noise(b, st, 0.03, 0.5 * a, 1800.0, 500.0, rng, 60.0, 2.0)
				D.osc(b, st, 0.35, 412.0, 410.0, 0.1 * a, "sin", 0.001, 2.2)
			pk = 0.85
		"shield_ping":
			# a fast bullet glances off a shield belt: a bright, short shimmering ricochet
			b = D.buf(0.4)
			D.osc(b, 0.0, 0.3, 2900.0, 1700.0, 0.45, "sin", 0.001, 2.0, 0.02, 40.0)
			D.osc(b, 0.0, 0.2, 4300.0, 3100.0, 0.15, "sin", 0.001, 2.4)
			D.osc(b, 0.0, 0.25, 1450.0, 1300.0, 0.2, "tri", 0.001, 2.2, 0.03, 30.0)
			D.noise(b, 0.0, 0.01, 0.3, 9000.0, 6000.0, rng, 3000.0, 1.0)
			pk = 0.6
		"shield_break":
			# the shield gives way: a glassy shatter over a falling electric fizz
			b = D.buf(1.1)
			D.noise(b, 0.0, 0.05, 0.9, 9000.0, 5000.0, rng, 1500.0, 1.5)
			D.crackle(b, 0.02, 0.6, 30, 0.45, rng)
			D.osc(b, 0.0, 0.7, 1600.0, 180.0, 0.35, "sq", 0.001, 1.2, 0.05, 23.0)
			D.osc(b, 0.0, 0.5, 2400.0, 300.0, 0.15, "sin", 0.001, 1.4)
			D.lp(b, 7000.0)
			b = D.reverb(b, 0.18, 0.7, 0.6)
			pk = 0.75
		"flapcopter_loop":
			# dragonfly wings: a 24 Hz flutter on an airy buzz (seamless 1 s loop)
			var n := SR
			b = PackedFloat32Array()
			b.resize(n)
			var air := _noise_loop(rng, 1800.0, 2600.0, 500.0)
			for k in n:
				var t := float(k) / SR
				var flap := 0.5 + 0.5 * sin(TAU * 24.0 * t)
				flap = flap * flap
				var buzz := (2.0 * fmod(96.0 * t, 1.0) - 1.0) * 0.25 + sin(TAU * 48.0 * t) * 0.3
				b[k] = (air[k % air.size()] * 0.9 + buzz) * (0.35 + 0.65 * flap)
			pk = 0.55
		"spice_blow":
			# a spice geyser: a building hiss, then a huge whooshing BLOW
			b = D.buf(2.0)
			D.noise(b, 0.0, 0.5, 0.25, 500.0, 2500.0, rng, 200.0, 0.4, 0.45)
			D.osc(b, 0.5, 0.5, 60.0, 35.0, 0.9, "sin", 0.003, 1.6)
			D.noise(b, 0.5, 1.2, 1.0, 3500.0, 600.0, rng, 60.0, 1.0, 0.01)
			D.crackle(b, 0.55, 0.9, 20, 0.3, rng)
			b = D.reverb(b, 0.22, 1.1, 1.0)
			pk = 0.85
		_:
			b = D.buf(0.1)
			D.osc(b, 0.0, 0.08, 600.0, 400.0, 0.4, "sq")
	if b.is_empty():
		return null
	if not (id in LOOPS):
		D.edges(b, 0.001, 0.015)
	return D.to_wav(b, pk, false)


## About 2 s (0.2 s crossfade) of band-limited noise whose cutoff drifts between fc0 and fc1
## once per loop, with a high-pass at hpf. Seamless when looped.
static func _noise_loop(rng: RandomNumberGenerator, fc0: float, fc1: float, hpf: float) -> PackedFloat32Array:
	var n := int(2.2 * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var hl := 0.0
	var ah := 1.0 - exp(-TAU * hpf / SR)
	var a := 0.1
	for k in n:
		var t := float(k) / SR
		if k % 16 == 0:
			var fc := fc0 + (fc1 - fc0) * (0.5 + 0.5 * sin(TAU * t / 2.0))
			a = 1.0 - exp(-TAU * fc / SR)
		lo += (rng.randf_range(-1.0, 1.0) - lo) * a
		lo2 += (lo - lo2) * a
		hl += (lo2 - hl) * ah
		b[k] = (lo2 - hl) * 2.0
	return Sfx2._loopify(b, int(0.2 * SR))
