extends RefCounted
## BIOSLOP sound effects, round 2 (static, thread-safe; bs_sfx.gd plays them).
## Playground toys, aerial foes, Madame Munch, draft / Lab / meta UI. Loop ids are built
## seamless (play them with sfx.start_loop). Jingle ids render through the music synth.

const D = preload("res://scripts/bs_audio_dsp.gd")
const Voice = preload("res://scripts/bs_audio_voice.gd")
const Song = preload("res://scripts/bs_audio_song.gd")
const SR := 22050

const IDS := [
	# playground toys
	"spring_boing", "spring_super", "goo_squelch", "mush_bonk", "crumble_crack", "crumble_fall", "tipper_creak",
	"mover_hum", "conveyor_loop", "swing_creak", "swing_fling", "zip_loop", "zip_clack", "chain_rattle",
	"wind_loop", "updraft", "walljump_kick", "wall_slide", "sling_twang", "sling_wheee",
	# aerial foes
	"squad_incoming", "squad_wiped", "balloon_pop", "goon_yell", "prop_buzz", "chute_fwump",
	"airship_loop", "airship_horn", "airship_crash",
	# Madame Munch
	"ladle_slam", "order_bell", "sizzle", "spoon_whoosh",
	# draft / Lab / meta
	"card_flip", "vote_lock", "wheel_tick", "wheel_ding", "chomp", "jar_glug",
	"unlock_fanfare", "feat_trumpet", "milestone", "cooking_sting",
]
## loop-built ids (use sfx.start_loop; play() gives one pass)
const LOOPS := ["mover_hum", "conveyor_loop", "zip_loop", "wind_loop", "prop_buzz", "airship_loop"]

## id -> [max voices, min seconds between starts, pitch jitter, base dB]
const LIM := {
	"spring_boing": [3, 0.05, 0.06, -4.0], "spring_super": [2, 0.1, 0.03, -2.0], "goo_squelch": [3, 0.06, 0.12, -5.0],
	"mush_bonk": [3, 0.05, 0.08, -4.0], "crumble_crack": [3, 0.06, 0.1, -5.0], "crumble_fall": [2, 0.1, 0.08, -4.0],
	"tipper_creak": [2, 0.3, 0.1, -9.0], "mover_hum": [2, 0.2, 0.0, -16.0], "conveyor_loop": [2, 0.2, 0.0, -14.0],
	"swing_creak": [2, 0.25, 0.1, -9.0], "swing_fling": [3, 0.08, 0.06, -5.0], "zip_loop": [4, 0.1, 0.0, -10.0],
	"zip_clack": [3, 0.06, 0.08, -6.0], "chain_rattle": [3, 0.07, 0.15, -9.0], "wind_loop": [2, 0.3, 0.0, -14.0],
	"updraft": [2, 0.2, 0.06, -7.0], "walljump_kick": [4, 0.05, 0.08, -6.0], "wall_slide": [4, 0.2, 0.08, -12.0],
	"sling_twang": [2, 0.1, 0.04, -3.0], "sling_wheee": [2, 0.4, 0.12, -3.0],
	"squad_incoming": [1, 0.6, 0.0, -5.0], "squad_wiped": [1, 0.5, 0.0, -4.0], "balloon_pop": [4, 0.03, 0.12, -4.0],
	"goon_yell": [2, 0.2, 0.15, -5.0], "prop_buzz": [4, 0.2, 0.0, -14.0], "chute_fwump": [3, 0.08, 0.1, -6.0],
	"airship_loop": [2, 0.5, 0.0, -10.0], "airship_horn": [1, 1.0, 0.0, -3.0], "airship_crash": [1, 0.5, 0.0, 0.0],
	"ladle_slam": [2, 0.15, 0.04, 0.0], "order_bell": [1, 0.3, 0.0, -3.0], "sizzle": [2, 0.4, 0.05, -9.0],
	"spoon_whoosh": [2, 0.2, 0.04, -2.0],
	"card_flip": [4, 0.03, 0.1, -6.0], "vote_lock": [4, 0.04, 0.0, -5.0], "wheel_tick": [2, 0.02, 0.04, -9.0],
	"wheel_ding": [1, 0.3, 0.0, -3.0], "chomp": [2, 0.1, 0.08, -4.0], "jar_glug": [2, 0.2, 0.05, -5.0],
	"unlock_fanfare": [1, 0.5, 0.0, -3.0], "feat_trumpet": [1, 0.4, 0.0, -3.0], "milestone": [1, 1.0, 0.0, -2.0],
	"cooking_sting": [1, 1.0, 0.0, -2.0],
}


static func build(id: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bs2_" + id)
	var b := PackedFloat32Array()
	var pk := 0.85
	match id:
		# ---------------------------------------------------------- playground
		"spring_boing":
			b = D.buf(0.55)
			D.osc(b, 0.0, 0.5, 170.0, 430.0, 0.8, "sin", 0.002, 1.3, 0.12, 14.0)
			D.osc(b, 0.0, 0.4, 340.0, 860.0, 0.18, "tri", 0.002, 1.5, 0.12, 14.0)
			D.noise(b, 0.0, 0.02, 0.4, 4000.0, 1500.0, rng, 0.0, 2.0)
			pk = 0.75
		"spring_super":
			b = D.buf(1.0)
			D.osc(b, 0.0, 0.9, 130.0, 720.0, 0.8, "sin", 0.002, 1.1, 0.15, 11.0)
			D.osc(b, 0.0, 0.7, 260.0, 1440.0, 0.16, "sq", 0.002, 1.4, 0.15, 11.0)
			D.osc(b, 0.0, 0.2, 90.0, 40.0, 0.7, "sin", 0.001, 2.0)
			D.osc(b, 0.3, 0.5, 2000.0, 3100.0, 0.08, "sin", 0.02, 1.5)
			D.lp(b, 5000.0)
			pk = 0.8
		"goo_squelch":
			b = D.buf(0.38)
			D.noise(b, 0.0, 0.26, 0.8, 1300.0, 280.0, rng, 0.0, 1.5)
			D.osc(b, 0.0, 0.22, 300.0, 120.0, 0.5, "sin", 0.003, 1.0, 0.2, 30.0)
			D.osc(b, 0.18, 0.06, 480.0, 1100.0, 0.3, "sin", 0.002, 1.0)
			pk = 0.75
		"mush_bonk":
			b = D.buf(0.32)
			D.osc(b, 0.0, 0.18, 520.0, 260.0, 0.8, "sin", 0.001, 2.0)
			D.osc(b, 0.0, 0.1, 1040.0, 520.0, 0.3, "tri", 0.001, 2.0)
			D.noise(b, 0.0, 0.02, 0.35, 5000.0, 2000.0, rng, 0.0, 2.0)
			D.osc(b, 0.08, 0.18, 260.0, 390.0, 0.3, "sin", 0.003, 1.2, 0.1, 18.0)
			pk = 0.75
		"crumble_crack":
			b = D.buf(0.3)
			for j in 3:
				D.noise(b, j * 0.025 + rng.randf() * 0.01, 0.03, 0.8, 7000.0, 3000.0, rng, 1500.0, 2.0)
			D.osc(b, 0.0, 0.06, 900.0, 400.0, 0.3, "tri", 0.001, 2.0)
			D.osc(b, 0.0, 0.08, 160.0, 80.0, 0.4, "sin", 0.001, 2.0)
		"crumble_fall":
			b = D.buf(0.95)
			D.noise(b, 0.0, 0.85, 0.6, 2500.0, 300.0, rng, 0.0, 1.0, 0.05)
			D.crackle(b, 0.0, 0.8, 26, 0.35, rng)
			D.osc(b, 0.5, 0.25, 120.0, 50.0, 0.5, "sin", 0.002, 2.0)
			pk = 0.75
		"tipper_creak", "swing_creak":
			var f0 := 85.0 if id == "tipper_creak" else 140.0
			b = D.buf(0.6)
			D.osc(b, 0.0, 0.55, f0, f0 * 0.8, 0.5, "saw", 0.04, 0.8, 0.3, 9.0)
			D.osc(b, 0.0, 0.55, f0 * 3.1, f0 * 2.6, 0.15, "saw", 0.04, 0.8, 0.25, 11.0)
			D.hp(b, 380.0)
			D.lp(b, 2200.0)
			pk = 0.6
		"mover_hum":
			b = _periodic_hum(1.0, [110.0, 220.0, 330.0], [0.6, 0.3, 0.1], 4.0, 0.25)
			pk = 0.55
		"conveyor_loop":
			b = D.buf(1.1)
			D.noise(b, 0.0, 1.1, 0.5, 300.0, 300.0, rng, 40.0, 0.0, 0.001)
			for j in 9:
				D.noise(b, j * 0.125, 0.03, 0.5, 4000.0, 2000.0, rng, 1500.0, 2.0)
				D.osc(b, j * 0.125, 0.04, 220.0, 160.0, 0.25, "tri", 0.001, 2.0)
			D.osc(b, 0.0, 1.1, 60.0, 60.0, 0.25, "saw", 0.001, 0.0)
			D.lp(b, 2500.0)
			b = _loopify(b, int(0.1 * SR))
			pk = 0.55
		"swing_fling":
			b = D.buf(0.55)
			D.noise(b, 0.0, 0.5, 0.8, 700.0, 3200.0, rng, 400.0, 1.0, 0.15)
			D.osc(b, 0.0, 0.4, 300.0, 720.0, 0.14, "sin", 0.1, 1.0)
			pk = 0.7
		"zip_loop":
			b = D.buf(1.1)
			D.noise(b, 0.0, 1.1, 0.35, 4200.0, 4200.0, rng, 1500.0, 0.0, 0.001)
			D.osc(b, 0.0, 1.1, 340.0, 340.0, 0.3, "saw", 0.001, 0.0, 0.02, 7.0)
			D.osc(b, 0.0, 1.1, 680.0, 680.0, 0.15, "sin", 0.001, 0.0, 0.02, 7.0)
			D.lp(b, 4500.0)
			b = _loopify(b, int(0.1 * SR))
			pk = 0.5
		"zip_clack":
			b = D.buf(0.2)
			D.osc(b, 0.0, 0.05, 1800.0, 1600.0, 0.3, "sq", 0.001, 2.0)
			D.osc(b, 0.0, 0.1, 2600.0, 2600.0, 0.25, "tri", 0.001, 2.5)
			D.noise(b, 0.0, 0.02, 0.5, 9000.0, 4000.0, rng, 3000.0, 2.0)
			D.osc(b, 0.0, 0.06, 240.0, 140.0, 0.4, "sin", 0.001, 2.0)
			D.lp(b, 7000.0)
			pk = 0.7
		"chain_rattle":
			b = D.buf(0.28)
			for j in 5:
				var t := j * 0.04 + rng.randf() * 0.015
				var f := rng.randf_range(2500.0, 4000.0)
				D.osc(b, t, 0.04, f, f * 0.97, 0.25, "tri", 0.001, 3.0)
				D.noise(b, t, 0.012, 0.3, 9000.0, 6000.0, rng, 4000.0, 2.0)
			D.lp(b, 7500.0)
			pk = 0.6
		"wind_loop":
			b = _wind(rng)
			pk = 0.5
		"updraft":
			b = D.buf(0.85)
			D.noise(b, 0.0, 0.8, 0.8, 400.0, 3000.0, rng, 200.0, 0.8, 0.3)
			D.osc(b, 0.0, 0.7, 200.0, 620.0, 0.1, "sin", 0.2, 1.0)
			pk = 0.65
		"walljump_kick":
			b = D.buf(0.16)
			D.osc(b, 0.0, 0.08, 190.0, 80.0, 0.8, "sin", 0.001, 2.0)
			D.noise(b, 0.0, 0.03, 0.5, 3200.0, 1200.0, rng, 0.0, 2.0)
			D.noise(b, 0.03, 0.1, 0.3, 3000.0, 1500.0, rng, 1000.0, 1.0, 0.02)
			pk = 0.7
		"wall_slide":
			b = D.buf(0.42)
			D.noise(b, 0.0, 0.4, 0.4, 1800.0, 1500.0, rng, 500.0, 0.5, 0.03)
			D.crackle(b, 0.0, 0.38, 30, 0.18, rng)
			D.lp(b, 4000.0)
			pk = 0.5
		"sling_twang":
			b = D.buf(0.65)
			D.noise(b, 0.0, 0.015, 0.6, 8000.0, 4000.0, rng, 1000.0, 1.0)
			D.osc(b, 0.0, 0.55, 112.0, 94.0, 0.6, "saw", 0.001, 1.5, 0.06, 22.0)
			D.osc(b, 0.0, 0.5, 224.0, 188.0, 0.3, "sin", 0.001, 1.5, 0.06, 22.0)
			D.lp(b, 1700.0)
			D.drive(b, 1.5)
			pk = 0.8
		"sling_wheee":
			b = Voice.speak("wee WHEE?", {"f0": 300.0, "form": 1.3, "speed": 0.75, "rev": 0.1, "size": 0.5, "tail": 0.4,
				"bend": 1.8, "vib": 0.04, "breath": 0.05})
			pk = 0.8
		# ---------------------------------------------------------- aerial foes
		"squad_incoming":
			b = D.buf(1.0)
			D.noise(b, 0.0, 0.6, 0.5, 500.0, 4200.0, rng, 300.0, 0.3, 0.5)
			D.osc(b, 0.55, 0.35, 659.0, 659.0, 0.22, "sq", 0.003, 1.2)
			D.osc(b, 0.55, 0.35, 932.0, 932.0, 0.22, "sq", 0.003, 1.2)
			D.osc(b, 0.55, 0.35, 330.0, 330.0, 0.25, "saw", 0.003, 1.2)
			D.lp(b, 5000.0)
			pk = 0.7
		"squad_wiped":
			b = _jingle({"bpm": 170.0, "loop": false, "tail": 1.0, "reverb": 0.22, "chords": "G:2 C:2", "parts": [
				{"inst": "sq", "notes": "D6:1 D6:1 G6:6 | B6:8", "vol": 0.45, "once": true},
				{"inst": "pluck", "notes": "G5+B5:2 G5+B5:2 D6+G6:4 | E6+G6:8", "vol": 0.3, "once": true},
				{"drums": {"x": "....x.......x...", "c": "........X......."}, "vol": 0.4},
			]})
		"balloon_pop":
			b = D.buf(0.25)
			D.noise(b, 0.0, 0.015, 1.0, 10000.0, 7000.0, rng, 1000.0, 1.0)
			D.osc(b, 0.0, 0.05, 900.0, 300.0, 0.3, "sin", 0.001, 2.0)
			D.noise(b, 0.01, 0.15, 0.2, 1500.0, 400.0, rng, 0.0, 2.0)
			pk = 0.8
		"goon_yell":
			b = Voice.speak("WAAAH!", {"f0": 240.0, "form": 1.1, "speed": 0.7, "rev": 0.1, "size": 0.5, "tail": 0.4,
				"bend": 2.0, "vib": 0.07, "breath": 0.06})
			pk = 0.75
		"prop_buzz":
			b = _periodic_hum(1.0, [120.0, 240.0, 360.0, 480.0], [0.5, 0.3, 0.2, 0.12], 30.0, 0.6, "saw")
			D.lp(b, 2000.0)
			pk = 0.5
		"chute_fwump":
			b = D.buf(0.42)
			D.noise(b, 0.0, 0.3, 0.8, 900.0, 200.0, rng, 0.0, 1.5, 0.02)
			D.osc(b, 0.0, 0.2, 140.0, 70.0, 0.5, "sin", 0.005, 1.5)
			pk = 0.7
		"airship_loop":
			b = _airship_drone()
			pk = 0.6
		"airship_horn":
			b = D.buf(1.7)
			D.osc(b, 0.0, 1.5, 98.0, 92.0, 0.5, "saw", 0.1, 0.4, 0.006, 5.0)
			D.osc(b, 0.0, 1.5, 99.0, 93.0, 0.4, "saw", 0.1, 0.4, 0.006, 5.0)
			D.osc(b, 0.0, 1.5, 147.0, 138.0, 0.3, "saw", 0.12, 0.4, 0.006, 5.0)
			D.lp(b, 900.0)
			D.drive(b, 1.6)
			b = D.reverb(b, 0.25, 1.0, 0.6)
			pk = 0.8
		"airship_crash":
			b = D.buf(2.6)
			D.noise(b, 0.0, 0.04, 1.0, 11000.0, 4000.0, rng, 0.0, 1.5)
			D.noise(b, 0.0, 1.6, 1.0, 3200.0, 180.0, rng, 0.0, 1.6, 0.003)
			D.noise(b, 0.0, 2.4, 0.7, 600.0, 60.0, rng, 0.0, 1.2, 0.01)
			D.osc(b, 0.0, 1.8, 60.0, 22.0, 1.2, "sin", 0.002, 1.5)
			D.osc(b, 0.1, 2.0, 130.0, 40.0, 0.35, "saw", 0.05, 1.0, 0.05, 6.0)
			for j in 5:
				var f := rng.randf_range(300.0, 700.0)
				D.osc(b, rng.randf_range(0.2, 1.6), 0.2, f, f * 0.9, 0.2, "tri", 0.001, 2.5)
			D.crackle(b, 0.1, 2.0, 18, 0.3, rng)
			D.drive(b, 2.2)
			b = D.reverb(b, 0.2, 0.8, 0.6)
			pk = 0.88
		# ---------------------------------------------------------- Madame Munch
		"ladle_slam":
			b = D.buf(1.0)
			for pr in [[220.0, 0.5], [563.0, 0.35], [941.0, 0.25], [1430.0, 0.15], [2210.0, 0.08]]:
				D.osc(b, 0.0, 0.9, pr[0], pr[0] * 0.995, pr[1], "sin", 0.001, 2.5)
			D.noise(b, 0.0, 0.04, 0.9, 9000.0, 3000.0, rng, 0.0, 1.5)
			D.osc(b, 0.0, 0.35, 75.0, 35.0, 1.0, "sin", 0.001, 1.6)
			D.drive(b, 1.8)
			b = D.reverb(b, 0.2, 0.8, 0.4)
			pk = 0.88
		"order_bell":
			b = D.buf(1.3)
			for st in [0.0, 0.17]:
				D.osc(b, st, 1.1, 2093.0, 2093.0, 0.45, "sin", 0.001, 3.0)
				D.osc(b, st, 0.8, 5777.0, 5777.0, 0.18, "sin", 0.001, 4.0)
				D.osc(b, st, 0.5, 4186.0, 4186.0, 0.12, "sin", 0.001, 4.0)
				D.noise(b, st, 0.008, 0.3, 9000.0, 7000.0, rng, 4000.0, 1.0)
			pk = 0.65
		"sizzle":
			b = D.buf(1.5)
			D.noise(b, 0.0, 1.45, 0.4, 8000.0, 7000.0, rng, 3000.0, 0.7, 0.05)
			D.crackle(b, 0.0, 1.4, 50, 0.35, rng)
			pk = 0.55
		"spoon_whoosh":
			b = D.buf(0.85)
			D.noise(b, 0.0, 0.8, 0.9, 300.0, 2200.0, rng, 150.0, 1.2, 0.25)
			D.osc(b, 0.0, 0.7, 80.0, 50.0, 0.3, "sin", 0.15, 1.0)
			pk = 0.8
		# ---------------------------------------------------------- draft / Lab / meta
		"card_flip":
			b = D.buf(0.15)
			D.noise(b, 0.0, 0.06, 0.6, 7000.0, 4000.0, rng, 2000.0, 2.0)
			D.noise(b, 0.05, 0.05, 0.35, 6000.0, 3000.0, rng, 2000.0, 2.0)
			D.osc(b, 0.0, 0.03, 1200.0, 1500.0, 0.15, "tri", 0.001, 2.0)
			pk = 0.55
		"vote_lock":
			b = D.buf(0.3)
			D.noise(b, 0.0, 0.01, 0.5, 6000.0, 3000.0, rng, 1000.0, 1.0)
			D.osc(b, 0.0, 0.06, 660.0, 660.0, 0.3, "sq", 0.001, 1.0)
			D.osc(b, 0.05, 0.2, 990.0, 990.0, 0.3, "sq", 0.001, 1.6)
			D.osc(b, 0.0, 0.06, 150.0, 90.0, 0.4, "sin", 0.001, 2.0)
			D.lp(b, 5000.0)
			pk = 0.6
		"wheel_tick":
			b = D.buf(0.045)
			D.osc(b, 0.0, 0.025, 2400.0, 2200.0, 0.4, "tri", 0.001, 2.0)
			D.noise(b, 0.0, 0.008, 0.4, 8000.0, 5000.0, rng, 3000.0, 1.0)
			pk = 0.5
		"wheel_ding":
			b = D.buf(1.3)
			D.osc(b, 0.0, 1.2, 1568.0, 1568.0, 0.4, "sin", 0.001, 2.5)
			D.osc(b, 0.0, 0.9, 4327.0, 4327.0, 0.12, "sin", 0.001, 3.0)
			for j in 3:
				var f: float = [1047.0, 1319.0, 1568.0][j]
				D.osc(b, 0.05 + j * 0.05, 0.6, f, f, 0.15, "sq", 0.002, 1.6)
			D.lp(b, 7000.0)
			pk = 0.7
		"chomp":
			b = D.buf(0.42)
			for st in [0.0, 0.14]:
				D.noise(b, st, 0.06, 0.8, 2600.0, 900.0, rng, 300.0, 1.5)
				D.osc(b, st, 0.07, 210.0, 120.0, 0.5, "sin", 0.001, 2.0)
			D.osc(b, 0.27, 0.12, 320.0, 150.0, 0.4, "sin", 0.003, 1.0)
			pk = 0.75
		"jar_glug":
			b = D.buf(0.95)
			for j in 4:
				var base := 200.0 - j * 22.0
				D.osc(b, j * 0.2, 0.1, base, base * 2.3, 0.6, "sin", 0.003, 0.8)
				D.noise(b, j * 0.2, 0.05, 0.25, 900.0, 400.0, rng, 0.0, 2.0)
			pk = 0.7
		"unlock_fanfare":
			b = _jingle({"bpm": 150.0, "loop": false, "tail": 1.6, "chords": "C:2 F:2 G:2 C:4", "parts": [
				{"inst": "trumpet", "notes": "C5:2 E5:2 G5:2 A5:2 | B5:2 D6:2 | C6:16", "vol": 0.5, "once": true},
				{"inst": "brass", "pat": "c.......c.......c...............", "low": 52, "vol": 0.3},
				{"inst": "bass", "pat": "0.......0.......0...............", "low": 36, "vol": 0.45},
				{"drums": {"m": "x.......x.......x...............", "s": "............xxXX", "c": "........................X......."}, "vol": 0.5},
			]})
		"feat_trumpet":
			b = _jingle({"bpm": 140.0, "loop": false, "tail": 1.2, "chords": "C:2", "parts": [
				{"inst": "trumpet", "notes": "G5:1 G5:1 C6:6", "vol": 0.55, "once": true},
				{"inst": "trumpet", "notes": "E5:1 E5:1 G5:6", "vol": 0.3, "pan": 0.3, "once": true},
				{"drums": {"s": "gx..............", "m": "..x............."}, "vol": 0.45},
			]})
		"milestone":
			b = _jingle({"bpm": 132.0, "loop": false, "tail": 2.2, "chords": "C F G C", "parts": [
				{"inst": "trumpet", "notes": "G4:2 C5:2 E5:2 G5:2 C6:4 G5:4 | A5:2 C6:2 F6:4 E6:4 D6:4 | B5:2 D6:2 G6:4 F6:4 D6:4 | E6:16", "vol": 0.5, "once": true},
				{"inst": "brass", "pat": "c...c...c...c...", "low": 52, "vol": 0.28},
				{"inst": "choir", "pat": "c...............", "low": 55, "vol": 0.25},
				{"inst": "bass", "pat": "0...0...0...0...", "low": 36, "vol": 0.45},
				{"drums": {"k": "x...x...x...x...", "s": "....x.......x.x.", "c": "X..............................................X................"}, "vol": 0.5},
				{"inst": "bell", "notes": "-:48 C7:4 G6:4 E6:4 C6:4", "vol": 0.15, "once": true},
			]})
		"cooking_sting":
			b = _jingle({"bpm": 90.0, "loop": false, "tail": 2.0, "chords": "Cdim7:2 Cm:4", "parts": [
				{"inst": "organ", "pat": "c.......c...............", "low": 55, "vol": 0.4},
				{"inst": "bone", "notes": "G4:4 Gb4:4 F4:8 Eb4:8", "vol": 0.45, "once": true},
				{"drums": {"m": "x.......x...x...........", "T": "................X......."}, "vol": 0.5},
				{"inst": "bell", "notes": "-:8 C7:2 B6:2 C7:4", "vol": 0.12, "once": true},
			]})
		_:
			b = D.buf(0.1)
			D.osc(b, 0.0, 0.08, 600.0, 400.0, 0.4, "sq")
	if b.is_empty():
		return null
	if not (id in LOOPS) and not (id in ["squad_wiped", "unlock_fanfare", "feat_trumpet", "milestone", "cooking_sting"]):
		D.edges(b, 0.001, 0.015)
	return D.to_wav(b, pk, false)


## Renders a short jingle through the music synth and folds it to mono for the SFX pool.
static func _jingle(song: Dictionary) -> PackedFloat32Array:
	var w := Song.render(song)
	if w == null:
		return PackedFloat32Array()
	var d := w.data
	var n := d.size() / 4
	var b := PackedFloat32Array()
	b.resize(n)
	for k in n:
		b[k] = (d.decode_s16(k * 4) + d.decode_s16(k * 4 + 2)) / 65534.0
	return b


## Crossfades the tail into the head so the buffer loops seamlessly (returns n - xf samples).
static func _loopify(b: PackedFloat32Array, xf: int) -> PackedFloat32Array:
	var n := b.size() - xf
	var out := b.slice(0, n)
	for k in xf:
		var u := float(k) / xf
		out[k] = b[k] * sqrt(u) + b[n + k] * sqrt(1.0 - u)
	return out


## A strictly periodic hum over `sec` (all partials and the AM rate are whole cycles).
static func _periodic_hum(sec: float, freqs: Array, amps: Array, am_rate: float, am_depth: float, wave: String = "sin") -> PackedFloat32Array:
	var n := int(sec * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	for k in n:
		var t := float(k) / SR
		var x := 0.0
		for j in freqs.size():
			var ph := fmod(float(freqs[j]) * t, 1.0)
			x += (sin(TAU * ph) if wave == "sin" else 2.0 * ph - 1.0) * float(amps[j])
		b[k] = x * (1.0 - am_depth * 0.5 + am_depth * 0.5 * sin(TAU * am_rate * t))
	return b


## A two-second gusting wind (cutoff swells twice), crossfaded into a seamless loop.
static func _wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(2.2 * SR)
	var b := PackedFloat32Array()
	b.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var hl := 0.0
	var ah := 1.0 - exp(-TAU * 150.0 / SR)
	var a := 0.1
	for k in n:
		var t := float(k) / SR
		if k % 16 == 0:
			var fc := 500.0 + 900.0 * (0.5 + 0.5 * sin(TAU * t / 1.1))
			a = 1.0 - exp(-TAU * fc / SR)
		lo += (rng.randf_range(-1.0, 1.0) - lo) * a
		lo2 += (lo - lo2) * a
		hl += (lo2 - hl) * ah
		b[k] = (lo2 - hl) * (0.6 + 0.4 * sin(TAU * t / 1.1 - 0.6))
	return _loopify(b, int(0.2 * SR))


## A two-second airship drone: two beating saws (0.5 Hz), a 9 Hz propeller chug.
static func _airship_drone() -> PackedFloat32Array:
	var n := 2 * SR
	var two := PackedFloat32Array()
	two.resize(2 * n)
	for k in 2 * n:
		var t := float(k % n) / SR
		var x := (2.0 * fmod(55.0 * t, 1.0) - 1.0) * 0.5 + (2.0 * fmod(55.5 * t, 1.0) - 1.0) * 0.5 + sin(TAU * 27.5 * t) * 0.4
		var chug := 0.7 + 0.3 * sin(TAU * 9.0 * t)
		two[k] = x * chug
	D.lp(two, 650.0)
	return two.slice(n, 2 * n)
