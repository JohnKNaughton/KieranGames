extends RefCounted
## "Cats of various sizes": the first-sighting meows, synthesized with the
## game's babble-voice synth (audio_voice.gd), pitched and formant-shifted by
## size: tiny cats squeak "mew!", colossal ones give a deep, guttural troll
## growl. Six size buckets are rendered once on a worker thread (the synth is
## thread-safe); each cat plays its bucket with its own small pitch offset.

const VoiceSynth = preload("res://scripts/audio_voice.gd")

## [max height m, profile, segments [vowel, seconds, pitch from, pitch to]]
const BUCKETS := [
	[0.7, {"f0": 920.0, "wave": "tri", "form": 1.62, "breath": 0.05, "cons": 0.2},
		[["i", 0.05, 1.0, 1.28], ["a", 0.08, 1.28, 1.12], ["u", 0.06, 1.1, 0.82]]],
	[1.3, {"f0": 640.0, "wave": "tri", "form": 1.42, "breath": 0.07, "vib": 0.02, "vrate": 7.0, "cons": 0.3},
		[["i", 0.07, 0.95, 1.2], ["a", 0.16, 1.2, 1.05], ["o", 0.08, 1.02, 0.86], ["u", 0.07, 0.86, 0.74]]],
	[3.2, {"f0": 360.0, "wave": "saw", "form": 1.15, "breath": 0.1, "vib": 0.03, "vrate": 5.5, "cons": 0.35},
		[["m", 0.06, 0.92, 1.0], ["e", 0.1, 1.0, 1.18], ["a", 0.24, 1.18, 1.02], ["o", 0.12, 1.0, 0.82], ["u", 0.09, 0.82, 0.7]]],
	[8.0, {"f0": 190.0, "wave": "saw", "form": 0.95, "breath": 0.16, "sub": 0.3, "creak": 0.12, "vib": 0.03, "vrate": 4.5, "cons": 0.4},
		[["m", 0.08, 0.9, 1.0], ["e", 0.12, 1.0, 1.12], ["a", 0.32, 1.12, 0.96], ["o", 0.16, 0.96, 0.78], ["u", 0.12, 0.78, 0.66]]],
	[19.0, {"f0": 104.0, "wave": "saw", "form": 0.8, "breath": 0.22, "sub": 0.5, "creak": 0.35, "squawk": 0.3, "vib": 0.04, "vrate": 3.5, "cons": 0.5},
		[["m", 0.1, 0.85, 0.95], ["a", 0.18, 0.95, 1.08], ["a", 0.36, 1.08, 0.9], ["o", 0.24, 0.9, 0.72], ["u", 0.18, 0.72, 0.6]]],
	[999.0, {"f0": 56.0, "wave": "saw", "form": 0.66, "breath": 0.28, "sub": 0.75, "creak": 0.6, "squawk": 0.55, "vib": 0.05, "vrate": 2.6, "cons": 0.6},
		[["u", 0.14, 0.8, 0.92], ["o", 0.22, 0.92, 1.05], ["a", 0.45, 1.05, 0.9], ["o", 0.32, 0.9, 0.7], ["u", 0.3, 0.7, 0.55]]],
]

var streams: Array = []          # AudioStreamWAV per bucket (filled by the worker)
var _task := -1
var _mutex := Mutex.new()
var _pending: Array = []


func start() -> void:
	if _task != -1:
		return
	_task = WorkerThreadPool.add_task(_render, false, "cat meows")


func _render() -> void:
	var out: Array = []
	for i in BUCKETS.size():
		var bk: Array = BUCKETS[i]
		var p := VoiceSynth._base(bk[1])
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242 + i * 17
		out.append(VoiceSynth._wav(VoiceSynth._voice(p, bk[2], "h" if i >= 3 else "m", rng), 0.8))
	_mutex.lock()
	_pending = out
	_mutex.unlock()


## True once the meows are ready (call from the main thread).
func ready_now() -> bool:
	if streams.is_empty() and _task != -1 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_mutex.lock()
		streams = _pending
		_mutex.unlock()
	return not streams.is_empty()


func finish() -> void:
	if _task != -1 and streams.is_empty():
		WorkerThreadPool.wait_for_task_completion(_task)
		_mutex.lock()
		streams = _pending
		_mutex.unlock()
	_task = -1


static func bucket(h: float) -> int:
	for i in BUCKETS.size():
		if h <= float(BUCKETS[i][0]):
			return i
	return BUCKETS.size() - 1


## Big meow for cat `d` (cats_data.gd entry), seen from `dist` m away.
func meow(d: Dictionary, dist: float) -> void:
	if not ready_now():
		return
	var h: float = d["h"]
	var k := bucket(h)
	var s: AudioStreamWAV = streams[k]
	var off := fposmod(float(d["id"]) * 0.137, 1.0) - 0.5     # each cat its own little pitch
	var db := lerpf(-4.0, 3.0, clampf(float(k) / 5.0, 0.0, 1.0)) - clampf(dist / 60.0, 0.0, 6.0)
	Sfx.play_ex(s, "Voice", 0.0, db)
	var p: AudioStreamPlayer = Sfx._pool[(Sfx._next - 1 + Sfx.POOL) % Sfx.POOL]
	if p != null and p.stream == s:
		p.pitch_scale = maxf(0.3, 1.0 + off * 0.14)
