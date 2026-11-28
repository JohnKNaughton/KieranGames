extends RefCounted
## Wordless pseudo-falsetto "ooh / aah / hoo" vocals for The Disco Dolphins.
## Three voices (one per brother) sing the ORIGINAL lead line of
## beegee_song.gd in close diatonic harmony (melody, a third below, a fifth
## below), with formant-shaped wavetables, breath and a little vibrato.
## Rendered once on a worker thread into a loop exactly as long as the disco
## theme; beegee_island.gd plays it in sync via Music.playback_position().

const Song = preload("res://scripts/beegee_song.gd")

const SR := 16000
const TAB := 1024
## E major scale pitch classes (for the diatonic harmony shift).
const SCALE := [4, 6, 8, 9, 11, 1, 3]
const PC := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
## vowel -> formants [freq, gain, bandwidth]
const VOWELS := {
	"ooh": [[340.0, 1.0, 90.0], [820.0, 0.3, 110.0], [2700.0, 0.06, 160.0]],
	"aah": [[780.0, 1.0, 100.0], [1240.0, 0.6, 120.0], [2800.0, 0.12, 170.0]],
	"hoo": [[460.0, 1.0, 90.0], [880.0, 0.4, 110.0], [2750.0, 0.08, 160.0]],
}
## per voice: [diatonic shift, gain, vibrato phase, detune]
const VOICES := [[0, 0.5, 0.0, 1.0], [-2, 0.32, 1.7, 1.0012], [-4, 0.27, 3.1, 0.9989]]


static func _midi(s: String) -> int:
	var pc: int = PC[s[0]]
	var used := 1
	if s.length() > 1 and (s[1] == "#" or s[1] == "b"):
		pc += 1 if s[1] == "#" else -1
		used = 2
	return 12 * (int(s.substr(used)) + 1) + pc


## The sung notes: [start beat, beats, midi, vowel] from the lead melody.
static func notes() -> Array:
	var out: Array = []
	var t := 0.0
	var dur := 1.0
	for tok in Song.lead().replace("|", " ").split(" ", false):
		var nm := tok.replace("!", "")
		if ":" in nm:
			dur = float(nm.get_slice(":", 1))
			nm = nm.get_slice(":", 0)
		if nm != "-":
			out.append([t, dur, _midi(nm), ""])
		t += dur
	# vowels: long notes open to "aah", phrase ends breathe "hoo", the rest "ooh"
	for i in out.size():
		var e: Array = out[i]
		var gap: float = (float(out[i + 1][0]) - (float(e[0]) + float(e[1]))) if i + 1 < out.size() else 1.0
		if float(e[1]) >= 1.5:
			e[3] = "aah"
		elif gap >= 0.5 or i % 7 == 6:
			e[3] = "hoo"
		else:
			e[3] = "ooh"
	return out


## Shift a melody note by `steps` scale degrees (E major); chromatic notes
## fall back to a minor/major third.
static func _shift(m: int, steps: int) -> int:
	if steps == 0:
		return m
	var pc := m % 12
	var deg := SCALE.find(pc)
	if deg < 0:
		return m + (-3 if steps == -2 else -7)
	var nd := deg + steps
	var oct := 0
	while nd < 0:
		nd += 7
		oct -= 1
	var target: int = SCALE[nd % 7]
	var base := m - pc + target + 12 * oct
	while base > m + 0:
		base -= 12
	while base < m - 12:
		base += 12
	return base


static func _table(f0: float, vowel: String) -> PackedFloat32Array:
	var forms: Array = VOWELS[vowel]
	var amps: Array = []
	var k := 1
	while k * f0 < 5200.0 and k <= 24:
		var f := k * f0
		var g := 0.12
		for fm in forms:
			var d := (f - float(fm[0])) / float(fm[2])
			g += float(fm[1]) * exp(-d * d)
		amps.append(g / pow(k, 1.1))   # falsetto: soft, few strong partials
		k += 1
	var tab := PackedFloat32Array()
	tab.resize(TAB + 1)
	var peak := 0.0001
	for i in TAB:
		var ph := TAU * i / TAB
		var v := 0.0
		for h in amps.size():
			v += float(amps[h]) * sin(ph * (h + 1))
		tab[i] = v
		peak = maxf(peak, absf(v))
	for i in TAB:
		tab[i] /= peak
	tab[TAB] = tab[0]
	return tab


## Render the full vocal loop (mono, SR Hz, looping) to match the disco theme.
static func render() -> AudioStreamWAV:
	var spb := 60.0 / Song.BPM
	var n := int(round(Song.loop_seconds() * SR))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1958
	var tabs := {}
	for e in notes():
		for v in VOICES:
			var m: int = _shift(int(e[2]), int(v[0]))
			var f0: float = 440.0 * pow(2.0, (m - 69) / 12.0) * float(v[3])
			var key := "%d|%s" % [m, e[3]]
			if not tabs.has(key):
				tabs[key] = _table(f0, str(e[3]))
			var tab: PackedFloat32Array = tabs[key]
			var start := int(float(e[0]) * spb * SR)
			var len_s := float(e[1]) * spb
			var cnt := int((len_s + 0.12) * SR)
			var ph := rng.randf()
			var gain: float = v[1]
			var vph: float = v[2]
			var breath := 0.0
			var hoo: bool = e[3] == "hoo"
			for i in cnt:
				var tt := float(i) / SR
				var env := minf(1.0, tt / 0.07)
				if tt > len_s:
					env *= maxf(0.0, 1.0 - (tt - len_s) / 0.12)
				elif tt > len_s - 0.05:
					env *= 1.0 - 0.25 * (tt - (len_s - 0.05)) / 0.05
				var vib := 1.0 + 0.011 * minf(1.0, maxf(0.0, tt - 0.18) / 0.3) * sin(TAU * 5.6 * tt + vph)
				ph += f0 * vib / SR
				ph -= floor(ph)
				var x := ph * TAB
				var xi := int(x)
				var s := tab[xi] + (tab[xi + 1] - tab[xi]) * (x - xi)
				# airy breath (falsetto), a puff of "h" on "hoo"
				breath = breath * 0.85 + rng.randf_range(-1.0, 1.0) * 0.15
				var air := 0.07 + (0.35 * maxf(0.0, 1.0 - tt / 0.09) if hoo else 0.0)
				var idx := (start + i) % n
				buf[idx] += (s + breath * air * 2.0) * env * gain
	var peak := 0.0001
	for i in n:
		peak = maxf(peak, absf(buf[i]))
	var data := PackedByteArray()
	data.resize(n * 2)
	var g := 0.85 / peak
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i] * g, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


## Karaoke text for a beat: the syllables of the current 4-bar phrase, the
## one being sung in capitals ("ooh~ AAH~ hoo~").
static func syllables_at(beat: float, evs: Array) -> String:
	var loop_b := float(Song.BARS * Song.BPB)
	var b := fmod(beat, loop_b)
	var ph0: float = floor(b / 16.0) * 16.0
	var words: Array = []
	for e in evs:
		var s: float = e[0]
		if s >= ph0 and s < ph0 + 16.0:
			var w := str(e[3]) + "~"
			if b >= s and b < s + float(e[1]):
				w = w.to_upper()
			words.append(w)
	return " ".join(words)


## The note sung at a beat, or [] in a rest.
static func note_at(beat: float, evs: Array) -> Array:
	var b := fmod(beat, float(Song.BARS * Song.BPB))
	for e in evs:
		if b >= float(e[0]) and b < float(e[0]) + float(e[1]):
			return e
	return []
