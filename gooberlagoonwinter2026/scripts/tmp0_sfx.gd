extends RefCounted
## Trivia Murder Party 0: procedural sounds (no assets), built the first time
## each is needed. The host's voice is a set of short formant "syllables".
##   var sfx = preload("res://scripts/tmp0_sfx.gd").new()
##   sfx.play("pop")   /   sfx.blip()

const SR := 22050
const VOWELS := [[730.0, 1090.0], [570.0, 840.0], [300.0, 870.0], [530.0, 1840.0], [660.0, 1700.0], [440.0, 1020.0]]

var _cache := {}
var _blip_i := 0


func play(id: String, vol: float = 0.0) -> void:
	Sfx.play_ex(_stream(id), "SFX", 0.04, vol)


## One syllable of Sir Gravesby's voice (a deep, wobbly, theatrical warble).
func blip() -> void:
	_blip_i = (_blip_i + 1 + randi() % (VOWELS.size() - 1)) % VOWELS.size()
	Sfx.play_ex(_stream("v%d" % _blip_i), "Voice", 0.12, -3.0)


## Builds one not-yet-built sound per call (call once a frame while idle, so
## nothing hitches the first time it plays). Returns false when all are built.
func warm() -> bool:
	for id in ["v0", "v1", "v2", "v3", "v4", "v5", "tick", "type", "pop", "poof", "nope", "organ", "sad"]:
		if not _cache.has(id):
			_stream(id)
			return true
	return false


func _stream(id: String) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = _build(id)
	return _cache[id]


func _build(id: String) -> AudioStreamWAV:
	if id.begins_with("v"):
		return _syllable(int(id.substr(1)))
	var dur: float = {"tick": 0.05, "pop": 0.22, "poof": 0.4, "nope": 0.3, "organ": 1.6, "sad": 1.3, "type": 0.04}.get(id, 0.2)
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var ph := 0.0
	var lp := 0.0
	for k in n:
		var t := float(k) / SR
		var u := t / dur
		var x := 0.0
		match id:
			"tick":   # letter-wheel click
				x = sin(TAU * 1900.0 * t) * exp(-t * 120.0) + rng.randf_range(-0.3, 0.3) * exp(-t * 300.0)
			"type":   # a keyboard letter: a softer, higher click
				x = sin(TAU * 2600.0 * t) * exp(-t * 150.0) * 0.8
			"pop":    # a player joins: bubbly rising pop
				ph += (320.0 + 900.0 * u * u) / SR
				x = sin(TAU * ph) * (1.0 - u) + sin(TAU * ph * 2.0) * 0.25 * (1.0 - u)
			"poof":   # a player leaves: a puff of smoke and a falling whistle
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
				ph += (700.0 - 500.0 * u) / SR
				x = lp * 1.6 * exp(-t * 7.0) + sin(TAU * ph) * 0.35 * (1.0 - u)
			"nope":   # taken / not allowed: two low buzzes
				var on := 1.0 if (u < 0.4 or (u > 0.55 and u < 0.95)) else 0.0
				ph += (150.0 if u < 0.5 else 120.0) / SR
				x = tanh(4.0 * sin(TAU * ph)) * 0.6 * on
			"organ":  # Start: a spooky organ chord that swells and trembles
				var trem := 1.0 + 0.25 * sin(TAU * 6.0 * t) * u
				for f: float in [110.0, 220.0, 261.63, 329.63, 415.3]:
					x += (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 4.0 * t)) * 0.16
				x *= trem * minf(1.0, t / 0.25)
			"sad":    # the gag: a wobbly sliding theremin, down and down
				ph += (620.0 * pow(0.35, u) * (1.0 + 0.03 * sin(TAU * 6.5 * t))) / SR
				x = sin(TAU * ph) * 0.7
		var env := minf(1.0, t / 0.004) * minf(1.0, (dur - t) / 0.05)
		out[k] = x * env
	return _wav(out, 0.5)


## A sung-ish syllable: harmonics of a falling, vibrato-laden fundamental,
## shaped by two vowel formants.
func _syllable(i: int) -> AudioStreamWAV:
	var dur := 0.11 + 0.02 * (i % 3)
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var f1: float = VOWELS[i][0]
	var f2: float = VOWELS[i][1]
	var base := 118.0 + 14.0 * (i % 4)
	var amps := PackedFloat32Array()
	for h in range(1, 25):
		var f := base * h
		var a := exp(-pow((f - f1) / 140.0, 2.0)) + 0.7 * exp(-pow((f - f2) / 200.0, 2.0)) + 0.25 / h
		amps.append(a)
	var ph := 0.0
	for k in n:
		var t := float(k) / SR
		var u := t / dur
		var f0 := base * (1.12 - 0.18 * u) * (1.0 + 0.045 * sin(TAU * 7.5 * t))
		ph += f0 / SR
		var x := 0.0
		for h in amps.size():
			if base * (h + 1) > 4200.0:
				break
			x += sin(TAU * ph * (h + 1)) * amps[h]
		var env := minf(1.0, t / 0.012) * minf(1.0, (dur - t) / 0.04)
		out[k] = x * env * 0.32
	return _wav(out, 0.9)


func _wav(out: PackedFloat32Array, gain: float) -> AudioStreamWAV:
	var peak := 0.001
	for v in out:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(out.size() * 2)
	for k in out.size():
		bytes.encode_s16(k * 2, int(clampf(out[k] / peak * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = bytes
	return w
