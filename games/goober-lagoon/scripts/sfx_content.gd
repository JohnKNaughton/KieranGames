extends RefCounted
## Sound recipes for the late-added content (built on the Sfx synth worker, called
## from sfx.gd _build_world_loops via SfxContent.build(self)). Uses the Sfx synth
## helpers (_start/_tone/_noise/_pluck/_lowpass/_store/_store_loop), plus a little
## nasal "voice" oscillator for honks and battle cries.
##
## Puddlewick Zoo:   ray_squeak, ray_squeak_b, ray_flutter, seal_honk, walrus_snore_loop
##                   (group "audio_walrus"), carousel_tune, shop_bell, aquarium_loop
##                   (group "audio_aquarium"), jelly_loop (group "audio_jelly")
## Fort Turtlebury:  cannon_far, flare_whistle, turtle_cry, goose_chant
## Brain Sprouts:    quiz_jingle, quiz_buzz, quiz_right, quiz_wrong, gong
## Naval / ship:     cannon_boom, broadside, harpoon_whizz, reel_click, foghorn,
##                   hammer_loop (group "audio_hammer")
## Waves:            hull_slap, hull_slap_b, wave_spray (+ the "swell" storm bed in ambience_world)
## Bombs:            bulb_pick, keg_lift, fuse_light
## Whistle:          whistle (boat_whistle.gd)
## Sea giants:       giant_song, spout_whoosh, fin_slap (sea_giants.gd)

const NAMES := ["ray_squeak", "ray_squeak_b", "ray_flutter", "seal_honk", "walrus_snore_loop", "carousel_tune",
	"shop_bell", "aquarium_loop", "jelly_loop", "cannon_far", "flare_whistle", "turtle_cry", "goose_chant",
	"quiz_jingle", "quiz_buzz", "quiz_right", "quiz_wrong", "gong", "cannon_boom", "broadside", "harpoon_whizz",
	"reel_click", "foghorn", "hammer_loop", "hull_slap", "hull_slap_b", "wave_spray", "bulb_pick", "keg_lift",
	"fuse_light", "whistle", "giant_song", "spout_whoosh", "fin_slap", "rook_scream"]

const SR := 22050


static func build(s) -> void:
	_zoo(s)
	_battle(s)
	_quiz(s)
	_naval(s)
	_waves_bombs(s)
	_giants(s)
	_rook_scream(s)


## rook_scream: Rook's long, wobbly "AAAAAAHHHHHH!" as the Gloamwing carries him
## off (home_island.gd fades it out as he shrinks into the sky).
static func _rook_scream(s) -> void:
	s._start(5.6)
	# the main yell: a quick scoop up into a high, shaky wail that slowly sags
	_voice(s, 0.0, 0.35, 380.0, 610.0, 0.9, 0.02, 0.05, 0.02, 0.0, 2.6)
	_voice(s, 0.3, 5.2, 610.0, 470.0, 1.0, 0.05, 0.9, 0.045, 0.0, 2.6)
	# a squeaky voice-crack partway through
	_voice(s, 2.1, 0.35, 900.0, 1050.0, 0.45, 0.03, 0.12, 0.03, 0.0, 2.0)
	# screechy upper edge and breath
	_voice(s, 0.3, 5.2, 1220.0, 940.0, 0.22, 0.08, 0.9, 0.045, 0.0, 1.5)
	s._noise(0.0, 5.5, 0.22, 2400.0, 1700.0, 0.05, 0.9, 700.0)
	s._lowpass(3400.0)
	s._store("rook_scream", 0.8)


## Nasal buzzy voice (honks, barks, chants): a clipped pulse with a few
## harmonics, pitch gliding f0 -> f1 with vibrato and a gravelly flutter.
static func _voice(s, start: float, dur: float, f0: float, f1: float, amp: float, att: float, rel: float, vib: float = 0.0, fry: float = 0.0, drive: float = 3.0) -> void:
	var b: PackedFloat32Array = s._b
	var rng: RandomNumberGenerator = s._rng
	var i0 := int(start * SR)
	var n := int(dur * SR)
	var ph := 0.0
	var jit := 0.0
	for k in n:
		var i := i0 + k
		if i >= b.size():
			break
		var t := float(k) / SR
		var u := t / dur
		var f := f0 + (f1 - f0) * u
		f *= 1.0 + vib * sin(TAU * 6.5 * t)
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.05
		ph += f * (1.0 + jit * 0.02) / SR
		var x := tanh(drive * sin(TAU * ph)) * 0.7 + 0.35 * sin(TAU * ph * 2.0) + 0.18 * sin(TAU * ph * 3.0)
		if fry > 0.0:
			x *= 1.0 - fry + fry * absf(sin(TAU * 34.0 * t))
		var e := minf(1.0, t / maxf(att, 0.001)) * minf(1.0, (dur - t) / maxf(rel, 0.001))
		b[i] += x * amp * e
	s._b = b


## Wooden hammer knock (for the shipwright loop).
static func _knock(s, at: float, amp: float, f: float) -> void:
	s._tone(at, 0.09, f, f * 0.7, amp, 0.001, 0.025, 0)
	s._tone(at, 0.05, f * 2.6, f * 2.2, amp * 0.4, 0.001, 0.012, 3)
	s._noise(at, 0.03, amp * 0.6, 3500.0, 1500.0, 0.0005, 0.008, 400.0)


# ------------------------------------------------------------------ Puddlewick Zoo

static func _zoo(s) -> void:
	# ray_squeak: a happy rubbery "squee" (two flavours)
	s._start(0.26)
	s._tone(0.0, 0.24, 950.0, 1750.0, 1.0, 0.01, 0.1, 0)
	s._tone(0.0, 0.24, 1900.0, 3500.0, 0.18, 0.01, 0.08, 0)
	s._tone(0.12, 0.12, 1700.0, 1450.0, 0.35, 0.005, 0.05, 1)
	s._store("ray_squeak", 0.45)
	s._start(0.32)
	s._tone(0.0, 0.12, 1200.0, 1500.0, 0.9, 0.006, 0.05, 0)
	s._tone(0.13, 0.18, 1300.0, 2000.0, 1.0, 0.006, 0.08, 0)
	s._store("ray_squeak_b", 0.45)
	# ray_flutter: wet wing-flaps on the water
	s._start(0.6)
	for j in 7:
		var at: float = j * 0.075 + s._rng.randf() * 0.01
		s._noise(at, 0.07, 1.0 - j * 0.09, 2600.0, 700.0, 0.002, 0.02, 250.0)
		s._tone(at, 0.04, 260.0, 180.0, 0.25, 0.001, 0.015, 0)
	s._store("ray_flutter", 0.42)
	# seal_honk: "ARF-ARF-ARF!"
	s._start(0.75)
	for j in 3:
		var at := j * 0.22
		_voice(s, at, 0.16, 520.0 - j * 20.0, 330.0, 1.0, 0.01, 0.05, 0.0, 0.25, 4.0)
		s._noise(at, 0.06, 0.25, 1800.0, 800.0, 0.002, 0.02, 300.0)
	s._lowpass(2400.0)
	s._store("seal_honk", 0.55)
	# walrus_snore_loop: two slow, rattly snores with a whistling exhale (6 s)
	s._start(6.0)
	for j in 2:
		var at := 0.2 + j * 3.0
		s._noise(at, 1.3, 1.0, 380.0, 520.0, 0.5, 0.6, 40.0, 26.0)
		_voice(s, at + 0.15, 1.1, 62.0, 70.0, 0.3, 0.4, 0.3, 0.0, 0.8, 2.0)
		s._noise(at + 1.55, 1.0, 0.45, 1400.0, 900.0, 0.08, 0.35, 500.0)
		s._tone(at + 1.6, 0.7, 880.0, 700.0, 0.06, 0.1, 0.3, 0)
	s._lowpass(1800.0)
	s._store_loop("walrus_snore_loop", 0.42)
	# carousel_tune: a little music-box waltz phrase (C major)
	s._start(3.0)
	var mb := [[0.0, 1046.5], [0.25, 1318.5], [0.5, 1568.0], [0.75, 1318.5], [1.0, 1396.9], [1.25, 1760.0],
		[1.5, 1568.0], [1.75, 1318.5], [2.0, 1174.7], [2.25, 1568.0], [2.5, 2093.0]]
	for m in mb:
		var f: float = m[1]
		s._tone(float(m[0]), 0.5, f, f, 0.8, 0.002, 0.22, 3)
		s._tone(float(m[0]), 0.3, f * 3.0, f * 3.0, 0.08, 0.002, 0.06, 0)
	for j in 4:
		var fr: float = [261.6, 349.2, 392.0, 261.6][j]
		s._tone(j * 0.75, 0.6, fr, fr, 0.35, 0.004, 0.25, 3)
	s._store("carousel_tune", 0.42)
	# shop_bell: the gift shop's door bell (a little jingle of two bells)
	s._start(1.0)
	for j in 4:
		var at := j * 0.07
		s._tone(at, 0.7, 2349.0 + j * 40.0, 2349.0 + j * 40.0, 0.7, 0.001, 0.2, 3)
		s._tone(at + 0.03, 0.6, 3136.0, 3136.0, 0.4, 0.001, 0.15, 3)
	s._store("shop_bell", 0.36)
	# aquarium_loop: muffled tank hum, slow water swell, bubbles (6 s)
	s._start(6.0)
	s._noise(0.0, 6.0, 0.8, 260.0, 260.0, 0.0, 99.0, 30.0, 0.33)
	s._tone(0.0, 6.0, 60.0, 60.0, 0.22, 0.0, 99.0, 4)
	for j in 36:
		var f2: float = s._rng.randf_range(280.0, 700.0)
		var at2: float = s._rng.randf_range(0.0, 5.8)
		s._tone(at2, 0.07, f2, f2 * 1.9, s._rng.randf_range(0.12, 0.3), 0.004, 0.025, 0)
	for j in 2:   # a bubbler stream now and then
		var st: float = 0.5 + j * 2.8
		for q in 14:
			var f3: float = s._rng.randf_range(450.0, 900.0)
			s._tone(st + q * 0.05, 0.05, f3, f3 * 1.6, 0.18, 0.003, 0.018, 0)
	s._lowpass(1500.0)
	s._store_loop("aquarium_loop", 0.36)
	# jelly_loop: a soft dark drone with slow shimmer (6 s)
	s._start(6.0)
	for f4 in [110.0, 164.8, 220.0, 277.2]:
		s._tone(0.0, 6.0, f4, f4, 0.3, 0.0, 99.0, 4)
	for j in 4:
		var at3 := 0.4 + j * 1.4
		var f5: float = [1318.5, 1661.2, 1760.0, 2217.5][j % 4]
		s._tone(at3, 1.6, f5, f5, 0.08, 0.3, 0.6, 3)
	s._lowpass(2200.0)
	s._store_loop("jelly_loop", 0.3)


# ------------------------------------------------------------------ Fort Turtlebury

static func _battle(s) -> void:
	# cannon_far: a dull far-off boom that rolls on
	s._start(1.8)
	s._tone(0.0, 0.7, 70.0, 34.0, 1.0, 0.006, 0.25, 0)
	s._noise(0.0, 1.7, 0.9, 600.0, 120.0, 0.01, 0.5, 25.0)
	s._noise(0.25, 1.4, 0.35, 300.0, 90.0, 0.2, 0.5, 20.0)
	s._lowpass(900.0)
	s._store("cannon_far", 0.7)
	# flare_whistle: a falling whistle, sparkle-pop at the end
	s._start(1.5)
	s._tone(0.0, 1.3, 2600.0, 900.0, 0.8, 0.15, 0.9, 0)
	s._noise(0.0, 1.3, 0.25, 3200.0, 1500.0, 0.2, 0.8, 900.0)
	s._tone(1.28, 0.2, 1568.0, 1568.0, 0.3, 0.002, 0.07, 3)
	s._tone(1.32, 0.18, 2349.0, 2349.0, 0.25, 0.002, 0.06, 3)
	s._store("flare_whistle", 0.4)
	# turtle_cry: a deep "HUP! HUP! HOO-RAAH!" from a dozen shells
	s._start(1.7)
	var sy := [[0.0, 0.2, 150.0, 140.0], [0.32, 0.2, 150.0, 140.0], [0.66, 0.24, 140.0, 165.0], [0.95, 0.6, 170.0, 150.0]]
	for v in 5:
		var dt: float = s._rng.randf_range(-0.03, 0.03)
		var df: float = s._rng.randf_range(0.92, 1.08)
		for y in sy:
			_voice(s, float(y[0]) + dt + 0.03, float(y[1]), float(y[2]) * df, float(y[3]) * df, 0.35, 0.02, 0.08, 0.01, 0.15, 2.0)
	s._noise(0.0, 1.6, 0.15, 900.0, 600.0, 0.2, 0.6, 200.0)
	s._lowpass(1100.0)
	s._store("turtle_cry", 0.5)
	# goose_chant: "HONK! HONK! HONK-HONK!" from a goose block
	s._start(1.6)
	var hk := [0.0, 0.34, 0.68, 0.86]
	for v in 4:
		var dt2: float = s._rng.randf_range(-0.025, 0.025)
		var df2: float = s._rng.randf_range(0.9, 1.1)
		for j in hk.size():
			var at: float = float(hk[j]) + dt2
			_voice(s, maxf(0.0, at), 0.15, 470.0 * df2, 400.0 * df2, 0.3, 0.008, 0.04, 0.0, 0.4, 5.0)
	s._lowpass(2600.0)
	s._store("goose_chant", 0.5)


# ------------------------------------------------------------------ Brain Sprouts

static func _quiz(s) -> void:
	# quiz_jingle: "BA-DA-DA-DAAAA!" brassy game-show sting with a glock run
	s._start(2.2)
	var st := [[0.0, 0.12, [392.0, 493.9, 587.3]], [0.15, 0.12, [440.0, 554.4, 659.3]], [0.3, 0.12, [493.9, 622.3, 740.0]], [0.45, 1.3, [523.3, 659.3, 784.0, 1046.5]]]
	for c in st:
		for f in c[2]:
			_voice(s, float(c[0]), float(c[1]) + 0.1, float(f), float(f), 0.22, 0.01, 0.12 if float(c[1]) > 1.0 else 0.05, 0.006, 0.0, 2.5)
	for j in 8:
		var f6: float = [1046.5, 1174.7, 1318.5, 1396.9, 1568.0, 1760.0, 1975.5, 2093.0][j]
		s._tone(0.45 + j * 0.06, 0.6, f6, f6, 0.35, 0.002, 0.2, 3)
	s._noise(0.45, 1.4, 0.25, 7000.0, 5000.0, 0.01, 0.5, 3000.0)   # cymbal
	s._lowpass(5500.0)
	s._store("quiz_jingle", 0.6)
	# quiz_buzz: the podium buzzer, "BZZZT"
	s._start(0.4)
	s._tone(0.0, 0.38, 150.0, 146.0, 1.0, 0.004, 0.5, 2)
	s._tone(0.0, 0.38, 302.0, 296.0, 0.5, 0.004, 0.5, 2)
	s._tone(0.0, 0.38, 455.0, 450.0, 0.25, 0.004, 0.5, 1)
	s._lowpass(3500.0)
	s._store("quiz_buzz", 0.42)
	# quiz_right: "DING-DING!"
	s._start(0.9)
	s._tone(0.0, 0.7, 1318.5, 1318.5, 1.0, 0.002, 0.25, 3)
	s._tone(0.14, 0.75, 1975.5, 1975.5, 1.0, 0.002, 0.3, 3)
	s._tone(0.14, 0.5, 2637.0, 2637.0, 0.25, 0.002, 0.15, 0)
	s._store("quiz_right", 0.45)
	# quiz_wrong: the sad-trombone "wah-WAHHH" honk
	s._start(1.0)
	_voice(s, 0.0, 0.3, 233.1, 220.0, 0.8, 0.02, 0.06, 0.004, 0.0, 3.0)
	_voice(s, 0.32, 0.65, 207.7, 185.0, 0.9, 0.02, 0.25, 0.03, 0.0, 3.0)
	s._lowpass(1700.0)
	s._store("quiz_wrong", 0.5)
	# gong: big shimmering gong
	s._start(3.2)
	var gp := [[110.0, 1.0, 1.4], [167.0, 0.6, 1.0], [231.0, 0.5, 0.9], [302.0, 0.4, 0.7], [397.0, 0.3, 0.6], [521.0, 0.25, 0.45], [688.0, 0.15, 0.35]]
	for g in gp:
		var f7: float = g[0]
		s._tone(0.0, 3.1, f7, f7 * 0.995, float(g[1]), 0.01 + f7 * 0.00006, float(g[2]), 0)
	s._noise(0.0, 0.08, 0.5, 1800.0, 600.0, 0.001, 0.03)
	s._noise(0.05, 2.5, 0.12, 3000.0, 1500.0, 0.4, 0.8, 900.0, 5.0)
	s._store("gong", 0.62)


# ------------------------------------------------------------------ Naval Yard + ship

static func _naval(s) -> void:
	# cannon_boom: Old Rudder's bow cannon, punchy and round
	s._start(1.0)
	s._noise(0.0, 0.04, 0.9, 5000.0, 2000.0, 0.0005, 0.01)
	s._tone(0.0, 0.45, 120.0, 40.0, 1.0, 0.002, 0.12, 0)
	s._tone(0.0, 0.18, 240.0, 80.0, 0.35, 0.001, 0.05, 4)
	s._noise(0.0, 0.9, 0.8, 1800.0, 150.0, 0.003, 0.22, 30.0)
	s._lowpass(3600.0)
	s._store("cannon_boom", 0.85)
	# broadside: a rippling volley of six
	s._start(1.9)
	for j in 6:
		var at: float = j * 0.11 + s._rng.randf() * 0.03
		var a := 1.0 - j * 0.07
		s._noise(at, 0.03, 0.6 * a, 4500.0, 1800.0, 0.0005, 0.01)
		s._tone(at, 0.4, 115.0 - j * 4.0, 38.0, a, 0.002, 0.12, 0)
		s._noise(at, 0.8, 0.55 * a, 1500.0, 140.0, 0.003, 0.2, 30.0)
	s._lowpass(3000.0)
	s._store("broadside", 0.88)
	# harpoon_whizz: a whooshing throw and a singing rope
	s._start(0.6)
	s._noise(0.0, 0.5, 1.0, 2600.0, 800.0, 0.02, 0.15, 500.0)
	s._tone(0.02, 0.5, 1400.0, 650.0, 0.25, 0.01, 0.2, 1)
	s._tone(0.0, 0.08, 260.0, 160.0, 0.4, 0.001, 0.03, 0)
	s._store("harpoon_whizz", 0.5)
	# reel_click: the winch ratchet reeling in (1.1 s, slows at the end)
	s._start(1.1)
	var t := 0.0
	var k := 0
	while t < 1.05:
		s._noise(t, 0.012, 0.9, 6000.0, 4000.0, 0.0003, 0.003, 1500.0)
		s._tone(t, 0.02, 2200.0 + (k % 2) * 300.0, 1800.0, 0.3, 0.0003, 0.005, 0)
		t += 0.045 + t * 0.03
		k += 1
	s._store("reel_click", 0.36)
	# foghorn: BWAAAAMP, a big comic brass blast with a droopy end
	s._start(1.9)
	for f in [98.0, 146.8, 196.0]:
		_voice(s, 0.0, 1.35, f * 1.03, f, 0.5, 0.06, 0.2, 0.01, 0.0, 4.0)
		_voice(s, 1.25, 0.55, f, f * 0.84, 0.35, 0.02, 0.3, 0.02, 0.2, 4.0)
	s._noise(0.0, 0.15, 0.3, 1500.0, 500.0, 0.005, 0.05, 100.0)
	s._lowpass(1600.0)
	s._store("foghorn", 0.8)
	# hammer_loop: the shipwright at work: knocks, a saw rasp, more knocks (6 s)
	s._start(6.0)
	var pat := [0.2, 0.55, 0.9, 1.25, 2.6, 2.85, 3.1, 4.9, 5.3]
	for p in pat:
		_knock(s, float(p), s._rng.randf_range(0.7, 1.0), s._rng.randf_range(300.0, 420.0))
	for j in 6:   # saw strokes
		s._noise(1.6 + j * 0.16, 0.14, 0.35, 2800.0 + (j % 2) * 900.0, 2200.0, 0.03, 0.05, 900.0, 40.0)
	for j in 4:   # a few nails into the plank
		_knock(s, 3.8 + j * 0.18, 0.4, 900.0)
	s._store_loop("hammer_loop", 0.4)


# ------------------------------------------------------------------ waves, bombs, whistle

static func _waves_bombs(s) -> void:
	# hull_slap: the bow smacking into a wave (two variants)
	for v in 2:
		s._start(0.55)
		s._tone(0.0, 0.18, 95.0 + v * 15.0, 48.0, 1.0, 0.002, 0.06, 0)
		s._noise(0.0, 0.08, 0.8, 1800.0, 600.0, 0.001, 0.02, 80.0)
		s._noise(0.02, 0.5, 0.6, 3200.0, 900.0, 0.01, 0.15, 400.0)
		s._lowpass(4000.0)
		s._store("hull_slap" if v == 0 else "hull_slap_b", 0.6)
	# wave_spray: hissing curtain of spray
	s._start(0.8)
	s._noise(0.0, 0.75, 1.0, 6000.0, 3000.0, 0.02, 0.25, 1500.0)
	for j in 14:
		s._noise(s._rng.randf_range(0.05, 0.6), 0.03, s._rng.randf_range(0.3, 0.7), 7000.0, 4000.0, 0.001, 0.008, 2000.0)
	s._store("wave_spray", 0.38)
	# bulb_pick: the stem snaps and the bulb pops loose
	s._start(0.3)
	s._noise(0.0, 0.03, 0.8, 4500.0, 2500.0, 0.0005, 0.006, 900.0)
	s._tone(0.02, 0.1, 380.0, 900.0, 1.0, 0.002, 0.03, 0)
	s._tone(0.06, 0.12, 900.0, 700.0, 0.3, 0.002, 0.04, 1)
	s._noise(0.06, 0.2, 0.25, 1500.0, 700.0, 0.01, 0.06, 300.0, 18.0)
	s._store("bulb_pick", 0.45)
	# keg_lift: a heavy hollow barrel thunk and a slosh of powder
	s._start(0.5)
	s._tone(0.0, 0.2, 150.0, 90.0, 1.0, 0.002, 0.05, 4)
	s._tone(0.0, 0.1, 420.0, 340.0, 0.3, 0.001, 0.03, 1)
	s._noise(0.05, 0.4, 0.4, 1200.0, 500.0, 0.04, 0.1, 200.0, 9.0)
	s._lowpass(2600.0)
	s._store("keg_lift", 0.5)
	# fuse_light: match-strike flare into a fizz
	s._start(0.6)
	s._noise(0.0, 0.06, 0.9, 5000.0, 2500.0, 0.002, 0.02, 1200.0)
	s._noise(0.04, 0.55, 0.8, 7000.0, 5500.0, 0.01, 0.25, 2500.0, 23.0)
	s._tone(0.0, 0.05, 1800.0, 900.0, 0.2, 0.001, 0.015, 0)
	s._store("fuse_light", 0.34)
	# whistle: Wren's two-note sailor's whistle (G6 . C7, breathy)
	s._start(0.6)
	s._tone(0.0, 0.17, 1568.0, 1590.0, 1.0, 0.015, 0.4, 0)
	s._tone(0.22, 0.34, 2060.0, 2093.0, 1.0, 0.015, 0.4, 0)
	s._tone(0.22, 0.34, 4186.0, 4186.0, 0.06, 0.015, 0.2, 0)
	s._noise(0.0, 0.56, 0.12, 4000.0, 4000.0, 0.02, 0.4, 1500.0)
	s._store("whistle", 0.42)


## Sea giants (sea_giants.gd): a long, low, friendly whale song; a blowhole
## spout; a big flipper slap on the water.
static func _giants(s) -> void:
	# giant_song: three slow sliding calls, each answered a fifth higher, with a
	# warm sub-octave and a breathy, watery shimmer. Haunting but kind.
	s._start(6.2)
	var calls := [[0.0, 2.0, 98.0, 147.0], [1.7, 1.6, 147.0, 131.0], [3.2, 2.6, 110.0, 165.0]]
	for c in calls:
		var at: float = c[0]
		var dur: float = c[1]
		s._tone(at, dur, c[2], c[3], 0.8, dur * 0.35, dur * 0.5, 4)
		s._tone(at + 0.08, dur, c[2] * 1.5, c[3] * 1.5, 0.22, dur * 0.4, dur * 0.5, 0)
		s._tone(at, dur, c[2] * 0.5, c[3] * 0.5, 0.35, dur * 0.4, dur * 0.5, 0)
		s._noise(at, dur, 0.06, 900.0, 600.0, dur * 0.3, dur * 0.5, 200.0, 5.0)
	s._tone(5.3, 0.8, 330.0, 392.0, 0.12, 0.2, 0.5, 0)   # a little rising "whoop" at the end
	s._lowpass(1400.0)
	s._store("giant_song", 0.5)
	# spout_whoosh: a hissing PFFFHHH of mist with a low chesty push
	s._start(1.4)
	s._noise(0.0, 1.3, 1.0, 3200.0, 1400.0, 0.04, 0.8, 350.0, 7.0)
	s._noise(0.0, 0.35, 0.5, 700.0, 300.0, 0.02, 0.2, 60.0)
	s._tone(0.0, 0.4, 70.0, 52.0, 0.45, 0.02, 0.25, 0)
	s._lowpass(5200.0)
	s._store("spout_whoosh", 0.6)
	# fin_slap: a meaty smack on the water and the spray after it
	s._start(1.1)
	s._noise(0.0, 0.05, 1.0, 5000.0, 2500.0, 0.0005, 0.02)
	s._tone(0.0, 0.3, 110.0, 45.0, 0.9, 0.002, 0.12, 0)
	s._noise(0.02, 1.0, 0.6, 2600.0, 700.0, 0.01, 0.55, 250.0, 9.0)
	s._lowpass(4500.0)
	s._store("fin_slap", 0.8)
