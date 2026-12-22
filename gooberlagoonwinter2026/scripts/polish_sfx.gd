extends RefCounted
## Polish-round sounds (built on the Sfx synth worker; sfx.gd calls build(self)
## after glider_sfx). Lullaby Island ambience loops (EMIT_GROUPS in
## ambience_world.gd) and the Fort Turtlebury horns (battle_island.gd _horn).
##   sheep_loop   group "audio_sheep"   two or three sleepy baas over ~11 s
##   purr_loop    group "audio_purr"    a cat pile purring in and out
##   owl_loop     group "audio_owl"     "hoo... hoo-hoo" (the emitter node is night-only)
##   chime_loop   group "audio_chimes"  soft pentatonic wind chimes
##   (lazy-river trickle reuses brook_loop via group "audio_brook")
##   conch_horn   the ceasefire conch: a warm breathy swell
##   goose_horn   the goose war-honk horn: a brassy "HONK-HOOONK!"

const SfxContent = preload("res://scripts/sfx_content.gd")
const NAMES := ["sheep_loop", "purr_loop", "owl_loop", "chime_loop", "conch_horn", "goose_horn"]
const GROUPS := ["audio_sheep", "audio_purr", "audio_owl", "audio_chimes"]
const SR := 22050


## A wobbly bleat: nasal buzz with a fast 9 Hz tremolo + pitch wobble.
static func _baa(s, start: float, dur: float, f0: float, amp: float) -> void:
	var b: PackedFloat32Array = s._b
	var i0 := int(start * SR)
	var n := int(dur * SR)
	var ph := 0.0
	for k in n:
		var i := i0 + k
		if i >= b.size():
			break
		var t := float(k) / SR
		var u := t / dur
		var f := f0 * (1.0 + 0.12 * (1.0 - u) * (1.0 - u)) * (1.0 + 0.035 * sin(TAU * 9.0 * t))
		ph += f / SR
		var x := tanh(2.2 * sin(TAU * ph)) * 0.6 + 0.3 * sin(TAU * ph * 2.0) + 0.22 * sin(TAU * ph * 3.0) + 0.1 * sin(TAU * ph * 5.0)
		var trem := 0.65 + 0.35 * sin(TAU * 9.0 * t)
		var e := minf(1.0, t / 0.05) * minf(1.0, (dur - t) / (dur * 0.45))
		b[i] += x * amp * e * trem
	s._b = b


static func _purr(s, dur: float) -> void:
	var b: PackedFloat32Array = s._b
	var rng: RandomNumberGenerator = s._rng
	var l1 := 0.0
	var l2 := 0.0
	var n := mini(int(dur * SR), b.size())
	for k in n:
		var t := float(k) / SR
		l1 += 0.04 * (rng.randf_range(-1.0, 1.0) - l1)
		l2 += 0.04 * (l1 - l2)
		var cyc := fmod(t, 2.0) / 2.0           # breath in (louder) / out
		var breath := 0.45 + 0.55 * sin(PI * cyc) if cyc < 0.55 else 0.25 + 0.3 * sin(PI * cyc)
		var buzz := pow(absf(sin(PI * 26.0 * t)), 3.0)
		b[k] += (l2 * 3.0 + 0.25 * sin(TAU * 52.0 * t)) * buzz * breath
	s._b = b


static func build(s) -> void:
	# sheep: a mama, a lamb, a sleepy old ram, spaced over 11 s
	s._start(11.0)
	_baa(s, 0.6, 0.75, 330.0, 0.7)
	_baa(s, 3.9, 0.5, 520.0, 0.5)
	_baa(s, 4.6, 0.45, 540.0, 0.4)
	_baa(s, 8.2, 1.0, 230.0, 0.6)
	s._lowpass(2600.0)
	s._store_loop("sheep_loop", 0.42)
	# purring cat pile
	s._start(6.0)
	_purr(s, 6.0)
	s._lowpass(700.0)
	s._store_loop("purr_loop", 0.36)
	# owl: "hoo ... hoo-hoo-hoooo" then a long hush
	s._start(12.0)
	for h in [[0.5, 0.45, 1.0], [1.6, 0.2, 0.7], [1.9, 0.2, 0.7], [2.2, 0.7, 0.9], [7.4, 0.5, 0.6]]:
		var at: float = h[0]
		var d: float = h[1]
		var a: float = h[2]
		s._tone(at, d, 392.0, 360.0, a * 0.8, d * 0.3, d * 0.5, 0)
		s._noise(at, d, a * 0.12, 700.0, 500.0, d * 0.3, d * 0.5, 200.0)
	s._lowpass(1200.0)
	s._store_loop("owl_loop", 0.4)
	# wind chimes: a lazy breeze-driven tinkle (C major pentatonic, high)
	s._start(9.0)
	var notes := [1046.5, 1174.7, 1318.5, 1568.0, 1760.0, 2093.0]
	var at2 := 0.2
	while at2 < 8.4:
		var f: float = notes[s._rng.randi() % notes.size()]
		s._tone(at2, 1.6, f, f, s._rng.randf_range(0.15, 0.4), 0.002, 0.5, 3)
		at2 += s._rng.randf_range(0.15, 0.9) if s._rng.randf() < 0.7 else s._rng.randf_range(1.2, 2.0)
	s._noise(0.0, 9.0, 0.03, 1500.0, 1500.0, 0.0, 99.0, 300.0, 0.2)
	s._store_loop("chime_loop", 0.3)
	# ceasefire conch: breathy low swell rising a touch, a softer second call
	s._start(3.4)
	for c in [[0.0, 1.9, 1.0], [2.0, 1.3, 0.6]]:
		var ct: float = c[0]
		var cd: float = c[1]
		var ca: float = c[2]
		s._tone(ct, cd, 196.0, 208.0, ca * 0.8, cd * 0.35, cd * 0.4, 4)
		s._tone(ct, cd, 392.0, 415.0, ca * 0.22, cd * 0.4, cd * 0.35, 0)
		s._tone(ct, cd, 588.0, 624.0, ca * 0.08, cd * 0.45, cd * 0.3, 0)
		s._noise(ct, cd, ca * 0.18, 900.0, 700.0, cd * 0.3, cd * 0.4, 150.0, 4.0)
	s._lowpass(1600.0)
	s._store("conch_horn", 0.55)
	# goose war-honk horn: two brassy nasal blasts, the second long with a crack
	s._start(2.6)
	for v in 3:
		var df: float = 1.0 + 0.012 * float(v - 1)
		SfxContent._voice(s, 0.0, 0.38, 300.0 * df, 290.0 * df, 0.3, 0.02, 0.06, 0.0, 0.0, 6.0)
		SfxContent._voice(s, 0.5, 1.5, 290.0 * df, 305.0 * df, 0.3, 0.06, 0.25, 0.012, 0.0, 6.0)
		SfxContent._voice(s, 1.95, 0.3, 420.0 * df, 330.0 * df, 0.22, 0.01, 0.12, 0.0, 0.3, 5.0)
	s._tone(0.0, 2.3, 145.0, 150.0, 0.25, 0.08, 1.2, 4)
	s._lowpass(3000.0)
	s._store("goose_horn", 0.6)
