extends RefCounted
## BIOSLOP's soundtrack: every theme as data for bs_audio_song.gd. All melodies original.
##
## Song format:
##   bpm, swing (0..1 of a 16th, delays the off-8ths), loop (default true), tail (s, non-loop)
##   chords: "Em C:2 D:2 ..."  one bar each unless ":beats"; qualities m 7 m7 maj7 5 sus2 sus4
##           dim aug 6 m6 add9 9 m9 7b9 dim7 m7b5. The song length is the sum of the chords.
##   passes: play the chord loop N times (parts with "pass": [1] only play in the 2nd pass,
##   so a longer loop gets variations; "bars" ranges count within one pass)
##   parts (each may have vol, pan, bars [[from, to), ...] in bars, swing, pass):
##     {"drums": {"k": "x...", "s": ..}, "fill": {...}, "fill_every": 8}  16th steps, x hit, X accent,
##         g ghost, "." rest. Voices: k kick, s snare, h hat, o open hat, c crash, r ride,
##         t / T toms, x clap, m timpani. A pattern repeats; it may span several bars.
##     {"inst": "gtr", "pat": "p..p..", "low": 40}  chord-following, one char per 16th:
##         digit = chord tone index upward from the first root at/above "low", p power chord,
##         P root+5th, c whole chord, o root octave, "." hold, "-" rest. "double": wide L/R.
##     {"inst": "lead", "notes": "E5:4 G5:2 -:2 C5+E5:4"}  durations in 16ths (carry over),
##         "-" rest; repeats to fill the song ("once": true plays it once). "oct" shifts,
##         "echo": [steps, gain, pan] adds a delayed copy.
##   Instruments: gtr mute lead saw sq brass trumpet bone bass sub pad choir pluck organ surf bell stab

const THEMES := ["title", "lobby", "m1", "m2", "m3", "m4", "m5", "m6", "boss", "finale", "clear", "gameover",
	"true_boss", "m7", "lab", "draft", "friends", "brawl", "dune", "citadel"]


static func has_song(name: String) -> bool:
	return name in THEMES


static func get_song(name: String) -> Dictionary:
	match name:
		"title": return _title()
		"lobby": return _lobby()
		"m1": return _m1()
		"m2": return _m2()
		"m3": return _m3()
		"m4": return _m4()
		"m5": return _m5()
		"m6": return _m6()
		"boss": return _boss()
		"finale": return _finale()
		"clear": return _clear()
		"gameover": return _gameover()
		"true_boss": return _true_boss()
		"m7": return _m7()
		"lab": return _lab()
		"draft": return _draft()
		"friends": return _friends()
		"brawl": return _brawl()
		"dune": return _dune()
		"citadel": return _citadel()
	return {}


## "X" then dots, `bars` bars long (a crash at the top of every `bars` bars).
static func _every(bars: int, ch: String = "X") -> String:
	return ch + ".".repeat(16 * bars - 1)


const ROCK := {"k": "x.......x.x.....", "s": "....X.......X...", "h": "x.x.x.x.x.x.x.x."}
const ROCK_FILL := {"k": "x.......x.......", "s": "....X...x.xxXXXX", "t": "........x.......", "T": "..........x.....", "h": "x.x.x.x........."}

const TITLE_MEL := "E5:4 G5:2 A5:2 B5:6 A5:2 | G5:2 F#5:2 E5:4 B4:4 E5:4 | C5:2 E5:2 G5:4 C6:6 B5:2 | A5:4 F#5:4 D5:4 A5:4 | " \
	+ "B5:4 G5:2 A5:2 B5:4 E6:4 | D6:4 B5:4 G5:4 E5:4 | C6:4 B5:2 A5:2 G5:4 E5:4 | F#5:4 D#5:4 B4:4 F#5:4 | " \
	+ "A5:6 C6:2 B5:4 A5:4 | G5:6 E5:2 G5:4 C6:4 | B5:8 G5:4 E5:4 | F#5:4 A5:4 D6:8 | " \
	+ "E6:6 D6:2 C6:4 A5:4 | G5:4 C6:4 E6:8 | D#6:8 B5:4 F#5:4 | A5:4 F#5:4 D#5:4 B4:4"
const TITLE_CHORDS := "Em Em C D Em Em C B | Am C Em D Am C B B7"


static func _title() -> Dictionary:
	return {"bpm": 152.0, "passes": 2, "chords": TITLE_CHORDS, "parts": [
		{"drums": ROCK, "fill": ROCK_FILL, "fill_every": 8, "vol": 0.62},
		{"drums": {"c": _every(4)}, "vol": 0.45},
		{"inst": "bass", "pat": "0.0.0.0.0.0.0.0.", "low": 33, "vol": 0.55},
		{"inst": "gtr", "pat": "p.......p..p.p..", "low": 40, "double": true, "vol": 0.42},
		{"inst": "saw", "notes": TITLE_MEL, "vol": 0.42, "pan": 0.1},
		{"inst": "brass", "notes": TITLE_MEL, "oct": -1, "vol": 0.3, "pan": -0.15, "bars": [[8, 16]]},
		{"inst": "brass", "notes": TITLE_MEL, "oct": -1, "vol": 0.3, "pan": -0.15, "bars": [[0, 8]], "pass": [1]},
		{"inst": "bell", "notes": TITLE_MEL, "oct": 1, "vol": 0.1, "pan": 0.4, "pass": [1]},
		{"drums": {"o": "..x...x...x...x."}, "vol": 0.35, "pass": [1]},
	]}


static func _lobby() -> Dictionary:
	var mel := "A5:2 -:2 G5:2 A5:2 C6:4 A5:4 | -:4 G5:2 F5:2 D5:4 -:4 | B5:2 -:2 A5:2 B5:2 D6:4 B5:4 | -:4 A5:2 G5:2 F5:4 E5:4 | " \
		+ "A5:2 -:2 G5:2 A5:2 C6:4 A5:4 | -:4 G5:2 F5:2 D5:4 -:4 | D6:4 C6:4 A5:4 F5:4 | E5:4 G5:4 C#6:4 E6:4"
	return {"bpm": 118.0, "swing": 0.25, "passes": 2, "chords": "Dm7 Dm7 G7 G7 Dm7 Dm7 Bbmaj7 A7", "parts": [
		{"drums": {"k": "x..x..x...x.....", "s": "....x.......x...", "h": "x.xgx.x.x.xgx.x."}, "vol": 0.5},
		{"inst": "bass", "pat": "0.-0.0-30.-0.2.1", "low": 33, "vol": 0.55},
		{"inst": "organ", "pat": "-.c.-.c.-.c.-.c.", "low": 57, "vol": 0.26, "pan": -0.3},
		{"inst": "pluck", "pat": "0.1.2.3.2.1.0.1.", "low": 62, "vol": 0.22, "pan": 0.35, "bars": [[4, 8]]},
		{"inst": "sq", "notes": mel, "vol": 0.3, "echo": [3, 0.35, 0.5]},
		{"inst": "lead", "notes": mel, "oct": -1, "vol": 0.14, "pan": -0.3, "pass": [1]},
		{"inst": "bell", "pat": "0...2...1...3...", "low": 74, "vol": 0.1, "pan": 0.4, "pass": [1]},
	]}


static func _m1() -> Dictionary:
	var surf := "E5:2 E5:2 A5:4 G5:2 E5:2 C5:4 | D5:2 C5:2 A4:4 E4:4 A4:4 | F5:4 E5:2 C5:2 A4:4 C5:4 | D5:4 B4:2 G4:2 B4:4 D5:4 | " \
		+ "E5:2 E5:2 A5:4 C6:4 A5:4 | G5:2 A5:2 G5:2 E5:2 C5:8 | A5:4 G5:2 F5:2 E5:4 C5:4 | B4:4 G#4:4 E4:4 B4:4"
	var swing := "D5:3 F5:1 A5:4 -:2 A5:2 G#5:2 A5:2 | F5:4 D5:4 -:8 | C5:3 E5:1 A5:4 -:2 A5:2 B5:2 C6:2 | A5:4 E5:4 -:8 | " \
		+ "D6:4 C6:2 A5:2 F5:4 D5:4 | E5:2 G#5:2 B5:2 D6:2 -:4 B5:4 | C6:4 A5:4 E5:4 C5:4 | B4:4 D5:4 G#5:4 B5:4"
	return {"bpm": 166.0, "passes": 2, "chords": "Am Am F G Am Am F E | Dm Dm Am Am Dm E7 Am E7", "parts": [
		{"drums": {"k": "x.......x.x.....", "s": "....X.......X...", "h": "x.x.x.x.x.x.x.x.", "T": "..............x."}, "vol": 0.55, "bars": [[0, 8]]},
		{"drums": {"k": "x.......x.......", "s": "....x.......x...", "r": "x...x.x.x...x.x.", "h": "....x.......x..."}, "vol": 0.55, "bars": [[8, 16]], "swing": 0.33},
		{"drums": {"c": _every(8)}, "vol": 0.45},
		{"inst": "bass", "pat": "0.0.2.3.0.0.2.3.", "low": 33, "vol": 0.5, "bars": [[0, 8]]},
		{"inst": "bass", "pat": "0...1...2...3...", "low": 33, "vol": 0.55, "bars": [[8, 16]], "swing": 0.33},
		{"inst": "mute", "pat": "p.p.p.p.p.p.p.p.", "low": 40, "double": true, "vol": 0.3, "bars": [[0, 8]]},
		{"inst": "surf", "notes": surf, "vol": 0.42, "pan": 0.15, "bars": [[0, 8]], "echo": [3, 0.3, -0.5]},
		{"inst": "brass", "pat": "c..-c.-.-.c.c.-.", "low": 55, "vol": 0.3, "pan": -0.3, "bars": [[8, 16]], "swing": 0.33},
		{"inst": "trumpet", "notes": "-:128 " + swing, "vol": 0.42, "pan": 0.2, "bars": [[8, 16]], "swing": 0.33},
		{"inst": "trumpet", "notes": surf, "oct": 1, "vol": 0.16, "pan": -0.3, "bars": [[4, 8]], "pass": [1]},
		{"inst": "organ", "pat": "-.c.-.c.-.c.-.c.", "low": 57, "vol": 0.2, "pan": 0.35, "bars": [[8, 16]], "pass": [1], "swing": 0.33},
	]}


static func _m2() -> Dictionary:
	var bell := "D5:8 F5:4 E5:4 | D5:8 A4:8 | Bb4:4 D5:4 F5:4 A5:4 | A5:8 C#5:8 | D5:8 F5:4 G5:4 | A5:8 F5:8 | G5:4 Bb5:4 D6:4 Bb5:4 | A5:12 -:4"
	var low := "F5:4 E5:4 D5:4 F5:4 | D6:8 C6:8 | Bb5:4 A5:4 G5:4 Bb5:4 | D6:16 | A5:4 F5:4 D5:4 F5:4 | A5:8 D6:8 | C6:4 Bb5:4 A5:4 F5:4 | E5:8 C#5:8"
	return {"bpm": 132.0, "passes": 2, "chords": "Dm Dm Bb A Dm Dm Gm A | Bb Bb Gm Gm Dm Dm Bb A7", "parts": [
		{"drums": {"k": "x..x..x...x..x..", "s": "....x.......x...", "h": "gxgxgxgxgxgxgxgx", "T": "..............T."}, "vol": 0.5},
		{"drums": {"c": _every(8), "m": _every(4, "x")}, "vol": 0.4},
		{"inst": "bass", "pat": "0.0.3.0.0.0.3.0.", "low": 33, "vol": 0.6},
		{"inst": "pad", "pat": "c...............", "low": 50, "vol": 0.3},
		{"inst": "bell", "notes": bell, "vol": 0.4, "pan": 0.2, "bars": [[0, 8]], "echo": [6, 0.4, -0.6]},
		{"inst": "gtr", "pat": "p...............", "low": 38, "double": true, "vol": 0.3, "bars": [[8, 16]]},
		{"inst": "saw", "notes": "-:128 " + low, "oct": -1, "vol": 0.4, "bars": [[8, 16]]},
		{"inst": "gtr", "pat": "p.......p.......", "low": 38, "double": true, "vol": 0.26, "bars": [[0, 8]], "pass": [1]},
		{"inst": "choir", "pat": "c...............", "low": 50, "vol": 0.2, "pass": [1]},
	]}


static func _m3() -> Dictionary:
	var fan := "G4:3 G4:1 G4:4 D5:8 | C5:2 Bb4:2 A4:2 Bb4:2 G4:8 | G4:3 G4:1 Bb4:4 Eb5:8 | F5:4 Eb5:2 D5:2 C5:8 | " \
		+ "G5:3 G5:1 G5:4 D5:8 | Bb5:4 A5:4 G5:8 | Eb5:3 F5:1 G5:4 Bb5:8 | A5:4 F#5:4 D5:8 | " \
		+ "C5:4 Eb5:4 G5:8 | F5:4 Eb5:4 D5:4 C5:4 | D5:4 G5:4 Bb5:8 | A5:4 G5:4 F5:4 D5:4 | " \
		+ "Eb5:3 Eb5:1 G5:4 Bb5:4 Eb6:4 | D6:4 C6:4 A5:8 | F#5:3 F#5:1 A5:4 D6:8 | C6:4 A5:4 F#5:4 D5:4"
	return {"bpm": 140.0, "passes": 2, "chords": "Gm Gm Eb F Gm Gm Eb D | Cm Cm Gm Gm Eb F D D7", "parts": [
		{"drums": {"k": "x.......x.......", "s": "x.gxx.g.x.gxX.g.", "h": "x.x.x.x.x.x.x.x."}, "fill": ROCK_FILL, "fill_every": 8, "vol": 0.55},
		{"drums": {"c": _every(4), "m": _every(2, "x")}, "vol": 0.45},
		{"inst": "bass", "pat": "0.0.0.0.0.0.0.0.", "low": 31, "vol": 0.55},
		{"inst": "mute", "pat": "p.p.p.p.p.p.p.p.", "low": 43, "double": true, "vol": 0.3},
		{"inst": "gtr", "pat": "p...............", "low": 43, "vol": 0.3, "pan": 0.0},
		{"inst": "brass", "notes": fan, "vol": 0.48},
		{"inst": "trumpet", "notes": fan, "oct": 1, "vol": 0.22, "pan": 0.3, "bars": [[8, 16]]},
		{"inst": "trumpet", "notes": fan, "oct": 1, "vol": 0.18, "pan": 0.3, "bars": [[0, 8]], "pass": [1]},
		{"inst": "pluck", "pat": "0.2.1.2.0.2.1.2.", "low": 55, "vol": 0.14, "pan": -0.4, "pass": [1]},
	]}


static func _m4() -> Dictionary:
	var mel := "C#6:6 B5:2 A5:4 F#5:4 | E5:4 F#5:4 A5:8 | F#5:6 A5:2 D6:4 C#6:4 | B5:8 G#5:8 | " \
		+ "C#6:4 E6:4 F#6:6 E6:2 | C#6:8 A5:8 | B5:4 D6:4 F#6:4 D6:4 | F6:8 C#6:8 | " \
		+ "A5:4 F#5:4 D6:8 | B5:4 G#5:4 E6:8 | G#5:4 E5:4 C#6:8 | A5:4 C#6:4 F#6:8 | " \
		+ "F#6:6 E6:2 D6:4 A5:4 | G#5:6 B5:2 E6:8 | F6:8 G#6:8 | F6:4 C#6:4 B5:4 G#5:4"
	return {"bpm": 128.0, "passes": 2, "chords": "F#m F#m D E F#m F#m Bm C# | D E C#m F#m D E C# C#7", "parts": [
		{"drums": {"k": "x...x...x...x...", "x": "....x.......x...", "o": "..x...x...x...x.", "h": "x.x.x.x.x.x.x.x."}, "vol": 0.5},
		{"drums": {"c": _every(8)}, "vol": 0.4},
		{"inst": "sub", "pat": "0.0.-.0.0.0.-.0.", "low": 30, "vol": 0.55},
		{"inst": "pluck", "pat": "0123432101234321", "low": 54, "vol": 0.22, "pan": -0.35},
		{"inst": "pad", "pat": "c...............", "low": 54, "vol": 0.25},
		{"inst": "saw", "notes": mel, "vol": 0.38, "pan": 0.1, "echo": [3, 0.3, 0.6]},
		{"inst": "bell", "notes": "-:12 C#7:4 | -:12 A6:4", "vol": 0.15, "pan": 0.5},
		{"inst": "sq", "notes": mel, "oct": -1, "vol": 0.13, "pan": -0.3, "pass": [1]},
		{"inst": "bell", "pat": "0.2.4.2.1.3.5.3.", "low": 66, "vol": 0.1, "pan": 0.45, "pass": [1]},
	]}


static func _m5() -> Dictionary:
	var mel := "E5:2 G5:2 C6:2 G5:2 E5:2 G5:2 C6:4 | D6:2 C6:2 B5:2 G5:2 E5:8 | F5:2 A5:2 C6:2 A5:2 F5:2 A5:2 C6:4 | D6:4 B5:4 G5:4 -:4 | " \
		+ "G5:2 G5:2 E6:4 D6:2 C6:2 G5:4 | A5:2 C6:2 E6:4 D6:4 C6:4 | A5:4 F5:4 C6:4 A5:4 | B5:2 C6:2 D6:4 G5:8 | " \
		+ "A5:4 G5:2 F5:2 A5:4 C6:4 | B5:4 A5:2 G5:2 B5:4 D6:4 | G5:4 B5:4 E6:8 | C6:4 E6:4 A6:8 | " \
		+ "F6:2 E6:2 D6:2 C6:2 A5:4 C6:4 | D6:2 C6:2 B5:2 A5:2 G5:4 B5:4 | C6:4 E6:4 G6:4 E6:4 | C6:8 -:8"
	return {"bpm": 144.0, "passes": 2, "chords": "C C F G C Am F G | F G Em Am F G C C", "parts": [
		{"drums": {"k": "x.....x...x.....", "s": "....x.......x...", "h": "x.xxx.xxx.xxx.xx"}, "fill": {"s": "....x...x.x.xxxx", "k": "x.......x......."}, "fill_every": 8, "vol": 0.5},
		{"inst": "bass", "pat": "0.o.0.o.0.o.0.o.", "low": 36, "vol": 0.5},
		{"inst": "pluck", "pat": "0.2.1.2.0.2.1.2.", "low": 60, "vol": 0.2, "pan": -0.4},
		{"inst": "sq", "notes": mel, "vol": 0.36, "pan": 0.1},
		{"inst": "sq", "notes": mel, "oct": -1, "vol": 0.14, "pan": -0.3, "bars": [[8, 16]]},
		{"inst": "bell", "notes": mel, "oct": 1, "vol": 0.1, "pan": 0.4, "pass": [1]},
		{"drums": {"x": "....x.......x..."}, "vol": 0.35, "pass": [1]},
	]}


static func _m6() -> Dictionary:
	var mel := "C5:4 Eb5:4 G5:6 F5:2 | Eb5:4 D5:4 C5:4 G4:4 | Ab4:4 C5:4 Eb5:4 Ab5:4 | G5:4 F5:4 D5:8 | " \
		+ "C6:4 Bb5:4 G5:6 Eb5:2 | F5:4 G5:4 Eb5:8 | C6:4 Eb6:4 Ab5:8 | B5:8 D6:8 | " \
		+ "C6:6 Ab5:2 F5:8 | Ab5:4 Bb5:4 C6:8 | Eb6:6 D6:2 C6:4 G5:4 | Eb5:4 G5:4 C6:8 | " \
		+ "Eb6:4 C6:4 Ab5:4 C6:4 | D6:4 F6:4 Bb5:8 | B5:4 D6:4 G6:8 | F6:4 D6:4 B5:4 G5:4"
	return {"bpm": 156.0, "passes": 2, "chords": "Cm Cm Ab Bb Cm Cm Ab G | Fm Fm Cm Cm Ab Bb G G7", "parts": [
		{"drums": ROCK, "fill": ROCK_FILL, "fill_every": 8, "vol": 0.6, "bars": [[0, 8]]},
		{"drums": {"k": "xgxgxgxgxgxgxgxg", "s": "....X.......X...", "h": "x.x.x.x.x.x.x.x."}, "vol": 0.55, "bars": [[8, 16]]},
		{"drums": {"c": _every(4), "m": _every(4, "x")}, "vol": 0.45},
		{"inst": "bass", "pat": "0.0.0.0.0.0.0.0.", "low": 31, "vol": 0.55},
		{"inst": "gtr", "pat": "p..p..p.p..p.p.p", "low": 40, "double": true, "vol": 0.38},
		{"inst": "choir", "pat": "c...............", "low": 55, "vol": 0.25},
		{"inst": "pluck", "pat": "0123012301230123", "low": 60, "vol": 0.14, "pan": 0.4, "bars": [[8, 16]]},
		{"inst": "brass", "notes": mel, "vol": 0.45},
		{"inst": "saw", "notes": mel, "oct": 1, "vol": 0.22, "pan": 0.25, "bars": [[8, 16]]},
		{"inst": "trumpet", "notes": mel, "oct": 1, "vol": 0.16, "pan": 0.25, "bars": [[0, 8]], "pass": [1]},
	]}


static func _boss() -> Dictionary:
	var mel := "B5:2 C6:2 B5:2 F#5:2 B5:4 D6:4 | C#6:2 D6:2 C#6:2 B5:2 F#5:8 | C6:2 D6:2 C6:2 G5:2 C6:4 E6:4 | D6:2 E6:2 D6:2 C6:2 G5:8 | " \
		+ "F#6:4 D6:4 B5:4 F#5:4 | G5:4 F#5:4 D5:4 B4:4 | D6:4 B5:4 G5:4 B5:4 | A#5:4 C#6:4 F#6:8 | " \
		+ "E5:4 G5:4 B5:4 E6:4 | D6:2 E6:2 D6:2 B5:2 G5:8 | C6:4 E6:4 G6:8 | F#6:2 G6:2 F#6:2 E6:2 C6:8 | " \
		+ "B5:4 D6:4 F#6:8 | E6:2 D6:2 C#6:2 B5:2 F#5:8 | G5:4 C6:4 E6:4 G6:4 | F#6:4 E6:4 C#6:4 A#5:4"
	return {"bpm": 172.0, "passes": 2, "chords": "Bm Bm C C Bm Bm G F# | Em Em C C Bm Bm C F#7", "parts": [
		{"drums": {"k": "XgxgXgxgXgxgXgxg", "s": "....X.......X...", "h": "x.x.x.x.x.x.x.x."}, "vol": 0.55},
		{"drums": {"c": _every(2)}, "vol": 0.42},
		{"inst": "bass", "pat": "0.0.0.0.0.0.0.0.", "low": 35, "vol": 0.55},
		{"inst": "mute", "pat": "p.pp.pp.p.pp.ppp", "low": 40, "double": true, "vol": 0.3},
		{"inst": "stab", "pat": "c.......c.c.....", "low": 59, "vol": 0.25, "pan": -0.2},
		{"inst": "saw", "notes": mel, "vol": 0.4, "pan": 0.1},
		{"inst": "brass", "notes": mel, "oct": -1, "vol": 0.25, "pan": -0.1, "bars": [[8, 16]]},
		{"inst": "brass", "notes": mel, "oct": -1, "vol": 0.25, "pan": -0.1, "bars": [[0, 8]], "pass": [1]},
		{"inst": "organ", "pat": "c...............", "low": 59, "vol": 0.14, "pan": 0.3, "pass": [1]},
	]}


static func _finale() -> Dictionary:
	return {"bpm": 146.0, "chords": TITLE_CHORDS, "parts": [
		{"drums": {"k": "x.x.....x.x.x...", "s": "....X.......X...", "h": "x.x.x.x.x.x.x.x."}, "fill": ROCK_FILL, "fill_every": 4, "vol": 0.6},
		{"drums": {"c": _every(2), "m": _every(1, "x")}, "vol": 0.45},
		{"inst": "bass", "pat": "0.0.0.0.0.0.0.0.", "low": 33, "vol": 0.55},
		{"inst": "gtr", "pat": "p...............", "low": 40, "double": true, "vol": 0.38},
		{"inst": "choir", "pat": "c...............", "low": 55, "vol": 0.3},
		{"inst": "trumpet", "notes": TITLE_MEL, "vol": 0.42},
		{"inst": "saw", "notes": TITLE_MEL, "oct": -1, "vol": 0.25, "pan": -0.25},
		{"inst": "bell", "notes": TITLE_MEL, "oct": 1, "vol": 0.12, "pan": 0.4, "bars": [[8, 16]]},
	]}


static func _clear() -> Dictionary:
	var mel := "G4:1 C5:1 E5:1 G5:1 C6:4 G5:2 C6:6 | Ab5:4 C6:4 Bb5:4 D6:4 | C6:20"
	return {"bpm": 150.0, "loop": false, "tail": 2.4, "chords": "C Ab:2 Bb:2 C", "parts": [
		{"drums": {"k": "x...x...x...x...x...x...x...x...x...............", "s": "................x.x.x.x.xxxxXXXXX...............",
			"c": "X...............................X..............."}, "vol": 0.55},
		{"drums": {"m": "x.......x.......x.......x.......x..............."}, "vol": 0.45},
		{"inst": "trumpet", "notes": mel, "vol": 0.5, "once": true},
		{"inst": "brass", "notes": mel, "oct": -1, "vol": 0.3, "once": true},
		{"inst": "brass", "pat": "c...............c.......c.......c...............", "low": 52, "vol": 0.3},
		{"inst": "choir", "pat": "--------------------------------c...............", "low": 55, "vol": 0.25},
		{"inst": "bass", "pat": "0...............0.......0.......0...............", "low": 36, "vol": 0.5},
	]}


static func _gameover() -> Dictionary:
	return {"bpm": 96.0, "loop": false, "tail": 2.2, "chords": "G:2 F#:2 F:2 E:6", "parts": [
		{"inst": "bone", "notes": "D4:6 -:2 C#4:6 -:2 C4:6 -:2 B3:24", "vol": 0.6, "once": true},
		{"inst": "pad", "pat": "c.......c.......c.......c.......................", "low": 52, "vol": 0.25},
		{"drums": {"m": "x...............................................", "T": "................................X..............."}, "vol": 0.5},
	]}


## MADAME MUNCH: goofy-epic cafeteria organ meets arcade rock (oom-pah organ, choir, timpani).
static func _true_boss() -> Dictionary:
	var mel := "D5:2 F5:2 A5:2 D6:2 C#6:2 D6:2 A5:4 | Bb5:2 A5:2 G5:2 F5:2 E5:4 D5:4 | F5:2 Bb5:2 D6:4 C6:2 Bb5:2 A5:4 | G5:2 C6:2 E6:4 D6:2 C6:2 Bb5:4 | " \
		+ "A5:4 D6:4 F6:6 E6:2 | D6:2 C6:2 A5:2 F5:2 D5:8 | G5:2 Bb5:2 D6:4 Bb5:2 G5:2 D5:4 | E5:2 G5:2 C#6:4 E6:4 A5:4 | " \
		+ "D6:4 F6:4 Bb6:8 | G6:4 E6:4 C6:8 | A5:2 C6:2 E6:4 A6:8 | F6:4 D6:4 A5:8 | " \
		+ "Bb5:2 A5:2 G5:2 Bb5:2 D6:8 | C#6:2 D6:2 E6:2 G6:2 A6:8 | F6:4 E6:4 D6:4 A5:4 | G5:2 E5:2 C#5:2 E5:2 A5:8"
	return {"bpm": 160.0, "passes": 2, "chords": "Dm Dm Bb C Dm Dm Gm A7 | Bb C Am Dm Gm A7 Dm A7", "parts": [
		{"drums": ROCK, "fill": ROCK_FILL, "fill_every": 8, "vol": 0.6, "pass": [0]},
		{"drums": {"k": "xgxgxgxgxgxgxgxg", "s": "....X.......X...", "h": "x.x.x.x.x.x.x.x."}, "fill": ROCK_FILL, "fill_every": 8, "vol": 0.58, "pass": [1]},
		{"drums": {"c": _every(2), "m": _every(1, "x")}, "vol": 0.45},
		{"inst": "bass", "pat": "0...2...0...2...", "low": 33, "vol": 0.6},
		{"inst": "rink", "pat": "--c---c---c---c-", "low": 57, "vol": 0.25, "pan": -0.35},
		{"inst": "gtr", "pat": "p..p..p.p..p.p.p", "low": 38, "double": true, "vol": 0.36},
		{"inst": "rink", "notes": mel, "vol": 0.42, "pan": 0.15},
		{"inst": "brass", "notes": mel, "oct": -1, "vol": 0.3, "bars": [[8, 16]]},
		{"inst": "brass", "notes": mel, "oct": -1, "vol": 0.3, "pass": [1]},
		{"inst": "choir", "pat": "c...............", "low": 55, "vol": 0.28, "pass": [1]},
		{"inst": "saw", "notes": mel, "oct": 1, "vol": 0.14, "pan": 0.35, "pass": [1], "bars": [[8, 16]]},
	]}


## Mission 7, the Cosmic Cafeteria: spacey-goofy synth with a lunch-room organ.
static func _m7() -> Dictionary:
	var mel := "C6:4 A5:2 C6:2 F6:4 C6:4 | D6:2 C6:2 A5:2 F5:2 G5:8 | A5:4 F5:2 A5:2 D6:4 A5:4 | C6:2 A5:2 F5:2 D5:2 E5:8 | " \
		+ "D6:4 Bb5:2 D6:2 F6:4 D6:4 | E6:2 D6:2 C6:2 Bb5:2 G5:8 | A5:2 C6:2 F6:4 E6:2 F6:2 G6:4 | E6:8 C6:8 | " \
		+ "Bb5:4 D6:4 G6:8 | F6:2 D6:2 Bb5:4 G5:8 | D6:4 F6:4 Bb6:8 | G6:2 F6:2 E6:4 C6:8 | " \
		+ "F6:4 E6:4 D6:4 A5:4 | Bb5:4 D6:4 F6:4 D6:4 | E6:4 G6:4 C7:8 | Bb6:4 G6:4 E6:4 C6:4"
	return {"bpm": 148.0, "passes": 2, "chords": "F F Dm Dm Bb C F C | Gm Gm Bb C Dm Bb C C7", "parts": [
		{"drums": {"k": "x...x...x...x...", "s": "....X.......X...", "o": "..x...x...x...x.", "h": "x.x.x.x.x.x.x.x."}, "fill": ROCK_FILL, "fill_every": 8, "vol": 0.55},
		{"drums": {"c": _every(4)}, "vol": 0.4},
		{"inst": "sub", "pat": "0.0.-.0.0.0.-.0.", "low": 29, "vol": 0.55},
		{"inst": "pluck", "pat": "0123432101234321", "low": 53, "vol": 0.2, "pan": -0.35},
		{"inst": "rink", "pat": "--c---c---c---c-", "low": 57, "vol": 0.2, "pan": 0.35},
		{"inst": "saw", "notes": mel, "vol": 0.38, "pan": 0.1, "echo": [3, 0.3, -0.6]},
		{"inst": "gtr", "pat": "p.......p.......", "low": 41, "double": true, "vol": 0.28, "pass": [1]},
		{"inst": "bell", "notes": mel, "oct": 1, "vol": 0.1, "pan": 0.45, "pass": [1]},
	]}


## The Slop Lab: bubbly mad science (spooky-playful square lead, bubbling bell arps).
static func _lab() -> Dictionary:
	var mel := "A4:2 C5:2 E5:2 A5:2 G#5:4 E5:4 | F5:2 E5:2 D#5:2 E5:2 C5:8 | B4:2 D5:2 G#5:2 B5:2 D6:4 B5:4 | C6:2 B5:2 A#5:2 B5:2 G#5:8 | " \
		+ "A5:2 E5:2 C5:2 E5:2 A5:4 C6:4 | B5:2 A5:2 G#5:2 A5:2 E5:8 | D5:2 F5:2 A5:2 D6:2 C6:4 A5:4 | G#5:4 B5:4 E6:8"
	return {"bpm": 124.0, "swing": 0.2, "passes": 2, "gain": 0.85, "chords": "Am Am E7 E7 Am Am Dm E7", "parts": [
		{"drums": {"k": "x.....x...x.....", "s": "....x.......x...", "h": "x.xgx.x.x.xgx.xg"}, "vol": 0.45},
		{"inst": "bass", "pat": "0...2...0...2...", "low": 33, "vol": 0.5},
		{"inst": "bell", "pat": "--4---6--5---7--", "low": 69, "vol": 0.14, "pan": 0.45},
		{"inst": "pluck", "pat": "0.2.1.2.0.2.1.2.", "low": 57, "vol": 0.16, "pan": -0.4},
		{"inst": "sq", "notes": mel, "vol": 0.34, "echo": [3, 0.3, 0.5]},
		{"inst": "rink", "notes": mel, "oct": -1, "vol": 0.2, "pan": -0.25, "pass": [1]},
		{"inst": "pad", "pat": "c...............", "low": 52, "vol": 0.18, "pass": [1]},
	]}


## D1 THE DUNE SEA: sweeping desert, goofy-epic. A low D drone, hand drums, a plucked
## ostinato and a Hijaz-flavoured (D Eb F# G A Bb C) original melody on choir, with a
## trombone doubling it on the second pass for the goofy side.
static func _dune() -> Dictionary:
	var mel := "D5:4 Eb5:2 F#5:2 G5:4 F#5:4 | Eb5:2 D5:2 Eb5:4 D5:8 | A5:4 Bb5:2 A5:2 G5:4 F#5:4 | G5:2 F#5:2 Eb5:4 D5:8 | " \
		+ "D6:4 C6:2 Bb5:2 A5:4 G5:4 | F#5:2 G5:2 A5:4 F#5:8 | G5:2 A5:2 Bb5:2 A5:2 G5:2 F#5:2 Eb5:4 | D5:16"
	return {"bpm": 96.0, "passes": 2, "gain": 0.85, "chords": "D Eb Gm D Gm D Cm D", "parts": [
		{"drums": {"k": "x.....x...x.....", "T": "....x.......x.x.", "t": "..........x....x", "h": "..x...x...x...x."}, "vol": 0.42},
		{"drums": {"m": "x..............."}, "vol": 0.4},
		{"inst": "sub", "pat": "0...............", "low": 26, "vol": 0.5},
		{"inst": "pad", "pat": "c...............", "low": 50, "vol": 0.2},
		{"inst": "pluck", "pat": "0.1.2.1.0.1.2.1.", "low": 62, "vol": 0.17, "pan": -0.35},
		{"inst": "choir", "notes": mel, "vol": 0.34, "pan": 0.1, "echo": [3, 0.3, 0.5]},
		{"inst": "bone", "notes": mel, "oct": -1, "vol": 0.24, "pan": -0.2, "pass": [1]},
		{"inst": "bell", "pat": "--4-----6-------", "low": 74, "vol": 0.08, "pan": 0.45, "pass": [1]},
	]}


## D2 SPICE CITADEL: an industrial refinery march (C minor). Marching snare, timpani booms,
## muted chugs, an anvil "clank" and an original brass tune; the choir and power chords
## join on the second pass.
static func _citadel() -> Dictionary:
	var mel := "C5:4 C5:2 Eb5:2 G5:4 F5:2 Eb5:2 | D5:4 Eb5:2 F5:2 G5:8 | Ab5:4 G5:2 F5:2 Eb5:4 D5:4 | C5:2 D5:2 Eb5:2 F5:2 G5:8 | " \
		+ "C6:4 Bb5:2 Ab5:2 G5:4 Eb5:4 | F5:4 G5:2 Ab5:2 G5:8 | Ab5:2 G5:2 F5:2 Eb5:2 D5:4 B4:4 | C5:16"
	return {"bpm": 112.0, "passes": 2, "gain": 0.85, "chords": "Cm G Ab Eb Cm Fm G Cm", "parts": [
		{"drums": {"k": "x...x...x...x...", "s": "..x.x.xx..x.x.xg", "h": "x.x.x.x.x.x.x.x."}, "vol": 0.48},
		{"drums": {"m": "x.......x.......", "c": _every(4)}, "vol": 0.38},
		{"inst": "bass", "pat": "0.0.0.0.0.0.0.0.", "low": 36, "vol": 0.45},
		{"inst": "mute", "pat": "0.00.00.0.00.00.", "low": 48, "vol": 0.22, "pan": -0.35},
		{"inst": "stab", "pat": "c...c...c...c...", "low": 55, "vol": 0.18, "pan": 0.3},
		{"inst": "bell", "pat": "....4.......4...", "low": 72, "vol": 0.08, "pan": 0.45},
		{"inst": "brass", "notes": mel, "vol": 0.36, "pan": 0.05},
		{"inst": "choir", "pat": "c...............", "low": 55, "vol": 0.18, "pass": [1]},
		{"inst": "gtr", "pat": "p.......p.......", "low": 36, "double": true, "vol": 0.22, "pass": [1]},
	]}


## PILLOW BRAWL: a fast, silly party-punk romp (surf guitar, rink organ stabs, boing bass).
static func _brawl() -> Dictionary:
	var mel := "G5:2 B5:2 D6:2 B5:2 G5:2 A5:2 B5:4 | E5:2 G5:2 B5:2 G5:2 E6:4 D6:4 | C6:2 B5:2 A5:2 G5:2 A5:2 C6:2 E6:4 | D6:2 C6:2 B5:2 A5:2 D6:8 | " \
		+ "G6:2 F#6:2 E6:2 D6:2 B5:4 G5:4 | E6:2 D6:2 B5:2 G5:2 E5:8 | C6:2 E6:2 G6:2 E6:2 C6:4 A5:4 | D6:4 F#6:4 A6:4 D7:4"
	return {"bpm": 168.0, "passes": 2, "gain": 0.85, "chords": "G Em C D G Em C D7", "parts": [
		{"drums": {"k": "x.x...x.x.x...x.", "s": "....X.......X..X", "h": "x.x.x.x.x.x.x.x."}, "fill": ROCK_FILL, "fill_every": 8, "vol": 0.52},
		{"drums": {"c": _every(4)}, "vol": 0.38},
		{"inst": "bass", "pat": "0.0.4.0.0.0.4.7.", "low": 31, "vol": 0.5},
		{"inst": "surf", "pat": "0.2.4.2.0.2.4.2.", "low": 55, "vol": 0.22, "pan": -0.35},
		{"inst": "rink", "pat": "--c.--c.--c.--c.", "low": 60, "vol": 0.2, "pan": 0.35},
		{"inst": "lead", "notes": mel, "vol": 0.34, "pan": 0.1, "echo": [3, 0.25, -0.5]},
		{"inst": "gtr", "pat": "p...p...p...p...", "low": 43, "double": true, "vol": 0.24, "pass": [1]},
		{"inst": "bell", "notes": mel, "vol": 0.1, "pan": 0.45, "pass": [1]},
	]}


## PICK A SNACK!: a bouncy game-show thinking loop.
static func _draft() -> Dictionary:
	var mel := "E5:2 G5:2 C6:2 G5:2 E5:4 G5:4 | A5:2 C6:2 E6:2 C6:2 A5:8 | F5:2 A5:2 C6:2 A5:2 F5:4 A5:4 | G5:2 B5:2 D6:4 B5:4 G5:4 | " \
		+ "C6:2 E6:2 G6:4 E6:2 C6:2 G5:4 | A5:2 C6:2 E6:4 D6:2 C6:2 A5:4 | D6:2 F6:2 A6:4 F6:4 D6:4 | B5:2 D6:2 F6:2 D6:2 G6:8"
	return {"bpm": 132.0, "swing": 0.15, "gain": 0.8, "chords": "C Am F G C Am Dm G7", "parts": [
		{"drums": {"k": "x...x...x...x...", "x": "....x.......x...", "h": "xxx.xxx.xxx.xxx."}, "vol": 0.42},
		{"inst": "bass", "pat": "0.4.0.4.0.4.0.4.", "low": 36, "vol": 0.45},
		{"inst": "rink", "pat": "-.c.-.c.-.c.-.c.", "low": 60, "vol": 0.22, "pan": -0.3},
		{"inst": "sq", "notes": mel, "vol": 0.3, "pan": 0.15},
		{"inst": "bell", "notes": "-:12 G6:4", "vol": 0.1, "pan": 0.45},
	]}


## Grotto friends / gallery: cozy, gentle, warm.
static func _friends() -> Dictionary:
	var mel := "A5:4 C6:4 E6:6 C6:2 | B5:4 G5:4 E5:8 | F5:4 A5:4 C6:4 D6:4 | E6:12 -:4 | " \
		+ "C6:4 A5:2 C6:2 F6:4 E6:4 | D6:4 B5:4 G5:8 | A5:4 C6:2 D6:2 F6:4 E6:4 | D6:8 B5:8"
	return {"bpm": 92.0, "swing": 0.3, "passes": 2, "gain": 0.62, "chords": "Fmaj7 Em7 Dm7 Cmaj7 Fmaj7 Em7 Dm7 G7", "parts": [
		{"drums": {"k": "x.......x.......", "h": "g.g.g.gxg.g.g.gx"}, "vol": 0.3},
		{"inst": "sub", "pat": "0.......2.......", "low": 29, "vol": 0.45},
		{"inst": "pad", "pat": "c...............", "low": 53, "vol": 0.2},
		{"inst": "pluck", "pat": "0.2.1.3.2.1.0.2.", "low": 57, "vol": 0.16, "pan": -0.35},
		{"inst": "bell", "notes": mel, "vol": 0.34, "pan": 0.15, "echo": [3, 0.3, -0.5]},
		{"inst": "organ", "notes": mel, "oct": -1, "vol": 0.12, "pan": -0.2, "pass": [1]},
	]}
