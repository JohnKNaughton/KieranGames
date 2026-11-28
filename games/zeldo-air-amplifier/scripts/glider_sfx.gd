extends RefCounted
## Hang glider sounds (built on the Sfx synth worker; sfx.gd calls build(self)
## right after SfxContent.build). glider.gd / glider_flock.gd play them.
##   glide_wind_loop  airy rush, looped (glider.gd scales volume + pitch by speed)
##   glide_flap       a quick fluttery sail snap
##   glide_whoosh     launch off the ramp
##   veg_wheee        a happy little veggie "wheee!"

const SfxContent = preload("res://scripts/sfx_content.gd")
const NAMES := ["glide_wind_loop", "glide_flap", "glide_whoosh", "veg_wheee"]


static func build(s) -> void:
	s._start(5.0)   # wind rush: two bands of breathy noise with a slow swirl
	s._noise(0.0, 5.0, 0.8, 900.0, 900.0, 0.0, 99.0, 180.0, 0.37)
	s._noise(0.0, 5.0, 0.35, 3200.0, 3200.0, 0.0, 99.0, 900.0, 0.9)
	s._store_loop("glide_wind_loop", 0.42)
	s._start(0.36)  # sail flap: a few fast fabric snaps
	for k in 4:
		s._noise(k * 0.06, 0.07, 0.9 - k * 0.15, 2600.0, 1200.0, 0.002, 0.025, 300.0)
	s._store("glide_flap", 0.6)
	s._start(1.1)   # launch whoosh: a noise sweep rushing up and past
	s._noise(0.0, 1.1, 0.9, 400.0, 3400.0, 0.35, 0.3, 120.0)
	s._noise(0.25, 0.7, 0.4, 1800.0, 700.0, 0.12, 0.25, 300.0)
	s._store("glide_whoosh", 0.62)
	s._start(0.95)  # "wheee!": a rising sing-song squeal
	SfxContent._voice(s, 0.0, 0.9, 520.0, 980.0, 0.7, 0.05, 0.25, 6.0, 0.0, 2.2)
	s._tone(0.0, 0.9, 1040.0, 1960.0, 0.12, 0.05, 0.4, 0)
	s._store("veg_wheee", 0.55)
