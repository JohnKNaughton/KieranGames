extends RefCounted
## Fall Dudes' own little sounds, synthesized once each (original).

const SR := 22050
const NAMES := ["boing", "bonk", "squeak", "whoosh", "splat", "pop", "ding", "thwop", "punch", "hop", "flump", "cheer", "puff", "zip"]

static var _sounds := {}


## Makes one missing sound (call once per tick, well before landing).
static func warm() -> bool:
	for n in NAMES:
		if not _sounds.has(n):
			_sounds[n] = _make(n)
			return true
	return false


static func play(n: String, db := -6.0, jitter := 0.08) -> void:
	if not _sounds.has(n):
		_sounds[n] = _make(n)
	Sfx.play_ex(_sounds[n], "SFX", jitter, db)


static func _make(n: String) -> AudioStreamWAV:
	match n:
		"boing": return _mix([[0.0, 0.34, 180.0, 520.0, 0.6], [0.04, 0.3, 360.0, 1040.0, 0.2]], 0.4)
		"bonk": return _mix([[0.0, 0.12, 300.0, 160.0, 0.9], [0.0, 0.05, 1100.0, 700.0, 0.35]], 0.16, 0.2)
		"squeak": return _mix([[0.0, 0.08, 1400.0, 2200.0, 0.4], [0.08, 0.1, 2100.0, 1500.0, 0.35]], 0.2, 0.05)
		"whoosh": return _mix([[0.0, 0.3, 200.0, 90.0, 0.08]], 0.34, 1.6)
		"splat": return _mix([[0.0, 0.25, 140.0, 60.0, 0.9], [0.0, 0.08, 500.0, 200.0, 0.3]], 0.3, 0.8)
		"pop": return _mix([[0.0, 0.06, 700.0, 1300.0, 0.7]], 0.1, 0.1)
		"ding": return _mix([[0.0, 1.6, 880.0, 878.0, 0.5], [0.0, 1.3, 1760.0, 1757.0, 0.22], [0.0, 0.9, 2637.0, 2633.0, 0.12], [0.0, 1.6, 440.0, 440.0, 0.25]], 1.7)
		"thwop": return _mix([[0.0, 0.12, 260.0, 120.0, 0.7], [0.1, 0.12, 900.0, 300.0, 0.3]], 0.26, 0.2)
		"punch": return _mix([[0.0, 0.05, 900.0, 300.0, 0.4], [0.03, 0.14, 180.0, 70.0, 0.9]], 0.2, 0.6)
		"hop": return _mix([[0.0, 0.12, 320.0, 620.0, 0.4]], 0.14)
		"flump": return _mix([[0.0, 0.2, 110.0, 60.0, 0.9]], 0.26, 0.4)
		"cheer": return _mix([[0.0, 0.18, 523.0, 523.0, 0.35], [0.16, 0.18, 659.0, 659.0, 0.35], [0.32, 0.18, 784.0, 784.0, 0.35], [0.48, 0.5, 1047.0, 1047.0, 0.4]], 1.0)
		"puff": return _mix([[0.0, 0.2, 240.0, 700.0, 0.3]], 0.24, 0.9)
		"zip": return _mix([[0.0, 0.2, 300.0, 1600.0, 0.35]], 0.22, 0.1)
	return _mix([[0.0, 0.1, 400.0, 300.0, 0.4]], 0.14)


## parts: [start, dur, f0, f1, amp]; noise = how breathy
static func _mix(parts: Array, dur: float, noise := 0.02) -> AudioStreamWAV:
	var total := int(SR * dur)
	var f := PackedFloat32Array()
	f.resize(total)
	for p in parts:
		var i0 := int(float(p[0]) * SR)
		var cnt := int(float(p[1]) * SR)
		var ph := 0.0
		for k in cnt:
			if i0 + k >= total:
				break
			var t := float(k) / cnt
			ph += lerpf(float(p[2]), float(p[3]), t) / SR
			f[i0 + k] += (sin(TAU * ph) + 0.25 * sin(TAU * ph * 2.0)) * float(p[4]) * minf(1.0, t * 14.0) * pow(1.0 - t, 1.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var low := 0.0
	var d := PackedByteArray()
	d.resize(total * 2)
	for k in total:
		var t := float(k) / total
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.3)
		var x := f[k] + low * noise * sin(PI * minf(1.0, t * 1.3 + 0.2)) * (1.0 - t)
		d.encode_s16(k * 2, int(clampf(x * 0.6, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = d
	return w
