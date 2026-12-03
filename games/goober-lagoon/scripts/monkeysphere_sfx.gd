extends RefCounted
## Monkeysphere Island's own little sounds, synthesized once each.

const SR := 22050
const NAMES := ["munch", "bunch", "zoom", "boing", "bonk", "fwump", "roll_in", "pop_out", "check", "spring", "wheel"]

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
		"munch": return _mix([[0.0, 0.06, 620.0, 880.0, 0.6], [0.06, 0.09, 1180.0, 1320.0, 0.4]], 0.17)
		"bunch": return _mix([[0.0, 0.08, 620.0, 880.0, 0.6], [0.08, 0.08, 880.0, 1050.0, 0.5], [0.16, 0.2, 1320.0, 1400.0, 0.5]], 0.4)
		"zoom": return _mix([[0.0, 0.42, 160.0, 520.0, 0.35]], 0.45, 0.5)
		"boing": return _mix([[0.0, 0.3, 300.0, 170.0, 0.6], [0.0, 0.2, 610.0, 330.0, 0.3], [0.1, 0.2, 260.0, 300.0, 0.25]], 0.34)
		"bonk": return _mix([[0.0, 0.1, 330.0, 190.0, 0.8], [0.0, 0.05, 900.0, 600.0, 0.3]], 0.14, 0.15)
		"fwump": return _mix([[0.0, 0.3, 150.0, 50.0, 0.9]], 0.4, 0.5)
		"roll_in": return _mix([[0.0, 0.12, 300.0, 700.0, 0.5], [0.1, 0.22, 520.0, 1100.0, 0.5]], 0.36)
		"pop_out": return _mix([[0.0, 0.07, 900.0, 300.0, 0.8], [0.08, 0.1, 500.0, 240.0, 0.4]], 0.2, 0.2)
		"check": return _mix([[0.0, 0.14, 660.0, 665.0, 0.35], [0.1, 0.26, 990.0, 995.0, 0.35]], 0.4)
		"spring": return _mix([[0.0, 0.34, 220.0, 900.0, 0.55], [0.04, 0.3, 440.0, 1750.0, 0.2]], 0.4)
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
	rng.seed = 7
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
