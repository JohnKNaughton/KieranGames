extends RefCounted
## Area themes for the late-added content, in music.gd's song format (see the
## HOW TO EDIT THE SONGS header there). Registered at build time:
##   zoo_island.gd:    Music.register_theme("zoo", Songs.zoo(), "zoo", 80.0, false)
##   battle_island.gd: Music.register_theme("siege", Songs.siege())  - forced at sea
##                     near Fort Turtlebury (the on-land "battle" theme stays).


## Puddlewick Zoo: a bouncy, cheeky xylophone stroll with tuba and woodblock (F major).
static func zoo() -> Dictionary:
	var A := "C5:0.5 F5:0.5 A5:0.5 F5:0.5 C6:1 A5:1 | Bb5:0.5 A5:0.5 G5:0.5 F5:0.5 G5:2 | A4:0.5 C5:0.5 F5:0.5 A5:0.5 G5:1 E5:1 | F5:1.5 -:0.5 C5:0.5 D5:0.5 E5:1 | F5:0.5 A5:0.5 C6:0.5 A5:0.5 D6:1 C6:1 | Bb5:0.5 G5:0.5 E5:0.5 G5:0.5 C6:2 | A5:0.5 F5:0.5 G5:0.5 E5:0.5 F5:0.5 D5:0.5 E5:0.5 C5:0.5 | F5:2 -:2"
	var B := "D5:1 F5:1 Bb5:2 | A5:1 F5:1 C5:2 | Bb4:0.5 D5:0.5 G5:1 Bb5:1 A5:1 | G5:3 -:1 | F5:1 D5:1 Bb4:1 D5:1 | C5:1 F5:1 A5:2 | G5:1 E5:1 Bb5:1 G5:1 | F5:3 -:1"
	return {
		"bpm": 116, "bpb": 4, "echo": 0.16,
		"chords": "F C F C | F C7 F:2 C7:2 F | Bb F Gm C | Bb F C7 F",
		"parts": [
			{"inst": "xylo", "vol": 0.5, "pan": 0.25, "notes": A + " " + B},
			{"inst": "glock", "vol": 0.18, "pan": -0.3, "notes": "-:32 " + B, "oct": 1},
			{"inst": "bassoon", "vol": 0.26, "pan": -0.35, "notes": "-:32 " + B, "oct": -1, "bars": [[12, 16]]},
			{"inst": "pizz", "vol": 0.3, "pan": 0.45, "seq": "-:0.5 1:0.5 2:0.5 1:0.5", "low": 53},
			{"inst": "accordion", "vol": 0.16, "pan": -0.5, "seq": "-:1 c:0.5 -:0.5 -:1 c:0.5 -:0.5", "low": 60},
			{"inst": "tuba", "vol": 0.5, "seq": "0:1 -:1 2:1 -:1", "low": 29},
			{"kit": "k.w.k.w.", "step": 0.5, "vol": 0.28},
			{"kit": "..h...h.", "step": 0.5, "vol": 0.12},
			{"kit": "..............b.", "step": 0.25, "vol": 0.25, "bars": [[7, 8], [15, 16]]},
		],
	}


## Fort Turtlebury at sea: a stirring siege march, brass and snare (D minor).
static func siege() -> Dictionary:
	var A := "D5:1.5 A4:0.5 D5:1 F5:1 | Bb5:1.5 A5:0.5 G5:1 F5:1 | A5:1.5 F5:0.5 C5:1 F5:1 | E5:3 -:1 | D5:0.5 E5:0.5 F5:1 A5:1 D6:1 | D6:1.5 C6:0.5 Bb5:1 G5:1 | A5:1 C#6:1 E6:1 G5:1 | F5:2 D5:2"
	var B := "F5:1 Bb5:2 A5:1 | A5:1 F5:2 C5:1 | Bb5:1.5 A5:0.5 G5:1 Bb5:1 | A5:3 -:1 | F5:1 G5:1 Bb5:1 D6:1 | E6:1.5 D6:0.5 C6:1 G5:1 | A5:1.5 E5:0.5 C#6:2 | A5:2 -:2"
	return {
		"bpm": 108, "bpb": 4, "echo": 0.2, "gain": 0.9,
		"chords": "Dm Bb F A | Dm Gm A7 Dm | Bb F Gm Dm | Bb C A A7",
		"parts": [
			{"inst": "brass", "vol": 0.42, "pan": -0.2, "notes": A + " " + B},
			{"inst": "strings", "vol": 0.3, "pan": 0.3, "attack": 0.03, "notes": A + " " + B, "oct": -1},
			{"inst": "flute", "vol": 0.2, "pan": 0.4, "notes": "-:32 " + B, "oct": 1, "bars": [[12, 16]]},
			{"inst": "lowstr", "vol": 0.34, "pan": -0.4, "seq": "0:0.5 2 1 2", "low": 38},
			{"inst": "bass", "vol": 0.42, "seq": "0:1 0:1 2:1 0:1", "low": 26},
			{"inst": "timp", "vol": 0.5, "seq": "0:1 -:1 0:0.5 0:0.5 -:1", "low": 38},
			{"kit": "k.k.", "step": 1.0, "vol": 0.34},
			{"kit": "S..sS.ssS..sSsss", "step": 0.25, "vol": 0.22},
			{"kit": "c...............", "step": 0.25, "vol": 0.3, "bars": [[0, 1], [8, 9]]},
			{"kit": "............z...", "step": 0.25, "vol": 0.35, "bars": [[7, 8], [15, 16]]},
		],
	}
