extends RefCounted
## Living-world sounds (built on the Sfx synth worker; sfx.gd calls build(self)
## after polish_sfx).
##   bee_loop     group "audio_bees" (critters.gd Bees): a soft lazy buzz
##   aurora_loop  weather_moments.gd: a glassy shimmering pad under the aurora

const NAMES := ["bee_loop", "aurora_loop"]
const GROUPS := ["audio_bees"]


static func build(s) -> void:
	s._start(4.0)   # bees: overlapping buzzy hums drifting in pitch
	var k := 0.0
	while k < 3.6:
		var f: float = s._rng.randf_range(190.0, 260.0)
		s._tone(k, 0.8, f, f * s._rng.randf_range(0.92, 1.08), 0.35, 0.3, 0.3, 2)
		k += 0.4
	s._noise(0.0, 4.0, 0.08, 1800.0, 1800.0, 0.0, 99.0, 600.0, 6.0)
	s._lowpass(1400.0)
	s._store_loop("bee_loop", 0.3)
	s._start(8.0)   # aurora: slow glassy pentatonic swells over a breathy wash
	var notes := [660.0, 742.5, 880.0, 990.0, 1320.0, 1485.0]
	for i in 7:
		var n: float = notes[i % notes.size()]
		s._tone(i * 1.0, 2.6, n, n * 1.003, 0.16, 1.1, 1.3, 0)
		s._tone(i * 1.0 + 0.05, 2.6, n * 2.0, n * 2.006, 0.04, 1.1, 1.3, 0)
	s._noise(0.0, 8.0, 0.12, 2600.0, 2600.0, 0.0, 99.0, 900.0, 0.25)
	s._store_loop("aurora_loop", 0.28)
