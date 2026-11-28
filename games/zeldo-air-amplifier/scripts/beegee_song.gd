extends RefCounted
## Dolphin Disco Isle's show-stopper ("Shimmy on the Seafoam"): an ORIGINAL, earnest late-70s disco ballad
## (four-on-the-floor kick, octave bass, funky guitar chops, lush strings and
## a high falsetto-ish lead). Registered with Music.register_theme("disco",
## ...) by beegee_island.gd; plays on the island and crossfades with the rest.
## The melody is new writing that only evokes the era; it is not any real song.
##
## E major, 106 bpm, 32 bars: verse 0-7, lift 8-11, chorus 12-19,
## bridge 20-23, last chorus 24-31.

const BPM := 106.0
const BARS := 32
const BPB := 4

## ===================== LYRICS (WRITING NEEDED) =====================
## Karaoke subtitles shown while the band plays. One row per line:
##   [start bar (0-based, 4 beats per bar), "text"]
## A line shows from its bar until the next row's bar (the song loops).
## These are placeholders. Type your own lyrics over them (see WRITING_NEEDED.md).
const LYRICS := [
	[0, "~ ~ ~"],
	[4, "~ ~ ~"],
	[8, "~ ~ ~"],
	[12, "~ ~ ~"],
	[16, "~ ~ ~"],
	[20, "~ ~ ~"],
	[24, "~ ~ ~"],
	[28, "~ ~ ~"],
]
## ===================================================================


static func loop_seconds() -> float:
	return float(BARS * BPB) * 60.0 / BPM


## The lyric line for a time (seconds since the song started).
static func lyric_at(t: float) -> String:
	if LYRICS.is_empty():
		return ""
	var bar := fmod(t, loop_seconds()) / (60.0 / BPM * BPB)
	var line := ""
	for row in LYRICS:
		if float(row[0]) <= bar:
			line = str(row[1])
	return line


## The lead melody (the falsetto vocals in beegee_vox.gd sing this too).
static func lead() -> String:
	var verse := "B4:1 E5:0.5 F#5:0.5 G#5:1 -:1 | G#5:0.5 F#5:0.5 D#5:1 B4:2 | C#5:0.5 E5:0.5 G#5:1 B5:1 G#5:1 | A5:1.5 G#5:0.5 F#5:2 | B4:1 E5:0.5 F#5:0.5 G#5:1 B5:1 | D#6:1 C#6:0.5 B5:0.5 G#5:2 | A5:0.5 G#5:0.5 F#5:0.5 E5:0.5 C#5:1 E5:1 | F#5:3 -:1"
	var lift := "A5:1 G#5:0.5 F#5:0.5 E5:1 F#5:1 | B5:1 A5:0.5 G#5:0.5 F#5:1 G#5:1 | C#6:1 B5:0.5 A5:0.5 G#5:1 A5:1 | B5:2 D#5:1 F#5:1"
	var chorus := "G#5:1.5 F#5:0.5 E5:1 B5:1 | B5:1.5 G#5:0.5 E5:1 C#5:1 | C#5:0.5 E5:0.5 A5:1 G#5:0.5 F#5:0.5 E5:1 | F#5:2 D#5:1 B4:1 | G#5:1.5 F#5:0.5 E5:1 B5:1 | C#6:1.5 B5:0.5 G#5:1 E5:1 | A5:1 G#5:1 F#5:1 E5:0.5 F#5:0.5 | E5:3 -:1"
	var bridge := "-:1 C#5:0.5 E5:0.5 G#5:1 A5:1 | B5:2 F#5:1 D#5:1 | -:1 A4:0.5 C#5:0.5 E5:1 F#5:1 | A5:2 F#5:1 B5:1"
	var last := "G#5:1.5 F#5:0.5 E5:1 B5:1 | B5:1.5 G#5:0.5 E5:1 C#5:1 | C#5:0.5 E5:0.5 A5:1 G#5:0.5 F#5:0.5 E5:1 | F#5:2 G#5:1 A5:1 | B5:1.5 G#5:0.5 E5:1 B5:1 | D#6:1.5 C#6:0.5 B5:1 G#5:1 | A5:1 C#6:1 B5:1 A5:0.5 F#5:0.5 | E5:3 -:1"
	return verse + " " + lift + " " + chorus + " " + bridge + " " + last


static func song() -> Dictionary:
	var lead_notes := lead()
	return {
		"bpm": BPM, "bpb": BPB, "echo": 0.2,
		"chords": "E G#m C#m7 A | E G#m A B7 | F#m7 G#m7 A B | E C#m A B | E C#m F#m7 B7 | Amaj7 G#m7 F#m7 B7sus4 | E C#m A B | E G#m A:2 B7:2 E",
		"parts": [
			{"inst": "flute", "vol": 0.4, "notes": lead_notes},
			{"inst": "strings", "vol": 0.17, "oct": 1, "pan": 0.2, "notes": lead_notes, "bars": [[12, 20], [24, 32]]},
			{"inst": "strings", "vol": 0.11, "seq": "c*", "low": 60, "pan": -0.2},
			{"inst": "pad", "vol": 0.06, "seq": "c*", "low": 52},
			{"inst": "guitar", "vol": 0.2, "pan": -0.45, "seq": "-:0.25 c:0.25 -:0.25 c:0.25", "low": 59},
			{"inst": "guitar", "vol": 0.12, "pan": 0.45, "seq": "2:0.25 -:0.25 3:0.25 -:0.25", "low": 64, "bars": [[8, 32]]},
			{"inst": "bass", "vol": 0.5, "seq": "0:0.5 3:0.5", "low": 28},
			{"inst": "glock", "vol": 0.1, "pan": 0.35, "seq": "4:0.5 -:1.5", "low": 64, "bars": [[12, 20], [24, 32]]},
			{"inst": "brass", "vol": 0.16, "pan": -0.3, "seq": "-:3 c:0.5! -:0.5", "low": 60, "bars": [[12, 20], [24, 32]]},
			{"kit": "k...k...k...k...", "step": 0.25, "vol": 0.42},
			{"kit": "....x.......x...", "step": 0.25, "vol": 0.3},
			{"kit": "..h...h...h...h.", "step": 0.25, "vol": 0.22},
			{"kit": "hhhhhhhhhhhhhhhh", "step": 0.25, "vol": 0.07},
			{"kit": "....t.......t...", "step": 0.25, "vol": 0.14},
			{"kit": "c...............", "step": 0.25, "vol": 0.3, "bars": [[0, 1], [12, 13], [24, 25]]},
			{"kit": "............z...", "step": 0.25, "vol": 0.2, "bars": [[11, 12], [23, 24]]},
		],
	}
