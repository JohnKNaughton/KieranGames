extends RefCounted
## BIOSLOP audio: shared DSP helpers (all static, no shared state, so they are safe to
## call from worker threads). Used by bs_sfx.gd, bs_audio_voice.gd and bs_audio_song.gd.
## Buffers are mono PackedFloat32Array at SR; "start" / "dur" arguments are seconds.

const SR := 22050


static func buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(maxi(1, int(sec * SR)))
	return b


static func midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


## Adds a pitched sweep into b. wave: "sin", "sq", "saw", "tri", "pulse" (duty 0.25).
## f0 -> f1 is an exponential glide; the envelope is a short attack then (1-u)^curve.
static func osc(b: PackedFloat32Array, start: float, dur: float, f0: float, f1: float, amp: float,
		wave: String = "sin", atk: float = 0.003, curve: float = 1.0, vib: float = 0.0, vrate: float = 6.0) -> void:
	var i0 := int(start * SR)
	var n := int(dur * SR)
	if n <= 0:
		return
	var f := f0
	var r := pow(maxf(f1, 1.0) / maxf(f0, 1.0), 1.0 / n)
	var ph := 0.0
	var an := maxf(1.0, atk * SR)
	var w := 0
	match wave:
		"sq": w = 1
		"saw": w = 2
		"tri": w = 3
		"pulse": w = 4
	for k in n:
		var i := i0 + k
		if i >= b.size():
			break
		var u := float(k) / n
		var ff := f
		if vib > 0.0:
			ff *= 1.0 + vib * sin(TAU * vrate * k / SR)
		ph += ff / SR
		ph -= floorf(ph)
		var x := 0.0
		match w:
			0: x = sin(TAU * ph)
			1: x = 1.0 if ph < 0.5 else -1.0
			2: x = 2.0 * ph - 1.0
			3: x = 4.0 * absf(ph - 0.5) - 1.0
			4: x = 1.0 if ph < 0.25 else -0.45
		var env := minf(1.0, k / an) * pow(1.0 - u, curve)
		b[i] += x * amp * env
		f *= r


## Adds filtered noise: a low-pass sweeping lp0 -> lp1 Hz, an optional high-pass (hp Hz),
## envelope = attack then (1-u)^curve.
static func noise(b: PackedFloat32Array, start: float, dur: float, amp: float, lp0: float, lp1: float,
		rng: RandomNumberGenerator, hp: float = 0.0, curve: float = 1.0, atk: float = 0.002) -> void:
	var i0 := int(start * SR)
	var n := int(dur * SR)
	if n <= 0:
		return
	var lo := 0.0
	var lo2 := 0.0
	var hl := 0.0
	var a := 0.5
	var ah := 0.0
	if hp > 0.0:
		ah = 1.0 - exp(-TAU * hp / SR)
	var an := maxf(1.0, atk * SR)
	for k in n:
		var i := i0 + k
		if i >= b.size():
			break
		var u := float(k) / n
		if k % 16 == 0:
			var fc := lp0 * pow(lp1 / lp0, u)
			a = 1.0 - exp(-TAU * minf(fc, SR * 0.45) / SR)
		var x := rng.randf_range(-1.0, 1.0)
		lo += (x - lo) * a
		lo2 += (lo - lo2) * a
		var y := lo2
		if hp > 0.0:
			hl += (y - hl) * ah
			y -= hl
		b[i] += y * amp * minf(1.0, k / an) * pow(1.0 - u, curve)


## Sprinkles n short crackles (debris, fizz) over [start, start + dur].
static func crackle(b: PackedFloat32Array, start: float, dur: float, n: int, amp: float, rng: RandomNumberGenerator) -> void:
	for j in n:
		var t := start + rng.randf() * dur
		var fall := 1.0 - (t - start) / dur
		noise(b, t, rng.randf_range(0.008, 0.03), amp * fall * rng.randf_range(0.4, 1.0), 6000.0, 2500.0, rng, 800.0, 1.5)


static func lp(b: PackedFloat32Array, fc: float) -> void:
	var a := 1.0 - exp(-TAU * fc / SR)
	var y := 0.0
	for i in b.size():
		y += (b[i] - y) * a
		b[i] = y


static func hp(b: PackedFloat32Array, fc: float) -> void:
	var a := 1.0 - exp(-TAU * fc / SR)
	var y := 0.0
	for i in b.size():
		y += (b[i] - y) * a
		b[i] -= y


## tanh saturation, gain-compensated so a full-scale input stays near full scale.
static func drive(b: PackedFloat32Array, amt: float) -> void:
	var g := 1.0 / tanh(amt)
	for i in b.size():
		b[i] = tanh(b[i] * amt) * g


static func scale(b: PackedFloat32Array, g: float) -> void:
	for i in b.size():
		b[i] *= g


static func peak(b: PackedFloat32Array) -> float:
	var p := 0.0
	for v in b:
		p = maxf(p, absf(v))
	return p


## Short fade-in / fade-out so nothing clicks.
static func edges(b: PackedFloat32Array, fin: float = 0.002, fout: float = 0.02) -> void:
	var a := int(fin * SR)
	var z := int(fout * SR)
	var n := b.size()
	for i in mini(a, n):
		b[i] *= float(i) / a
	for i in mini(z, n):
		b[n - 1 - i] *= float(i) / z


## A small Schroeder reverb (4 combs + 2 all-passes), returns a longer buffer.
## size ~ 1.0 is a big hall; wet 0..1.
static func reverb(b: PackedFloat32Array, wet: float, size: float = 1.0, tail: float = 1.2, damp: float = 0.35) -> PackedFloat32Array:
	var n := b.size() + int(tail * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var wetb := PackedFloat32Array()
	wetb.resize(n)
	var fb := clampf(0.72 + 0.12 * size, 0.5, 0.9)
	for d0 in [1116, 1188, 1277, 1356]:
		var d := int(d0 * 0.5 * size) + 7
		var line := PackedFloat32Array()
		line.resize(d)
		var p := 0
		var f := 0.0
		for i in n:
			var x := b[i] if i < b.size() else 0.0
			var y := line[p]
			f = y * (1.0 - damp) + f * damp
			line[p] = x + f * fb
			p = (p + 1) % d
			wetb[i] += y * 0.25
	for d0 in [225, 556]:
		var d := int(d0 * 0.5 * size) + 3
		var line := PackedFloat32Array()
		line.resize(d)
		var p := 0
		for i in n:
			var x := wetb[i]
			var y := line[p]
			line[p] = x + y * 0.5
			wetb[i] = y - x * 0.5
			p = (p + 1) % d
	for i in n:
		var dry := b[i] if i < b.size() else 0.0
		out[i] = dry + wetb[i] * wet
	return out


## Normalises to `pk` and packs 16-bit mono. loop = a forward loop over the whole buffer.
static func to_wav(b: PackedFloat32Array, pk: float = 0.85, loop: bool = false) -> AudioStreamWAV:
	var bad := 0
	for k in b.size():
		if is_nan(b[k]) or is_inf(b[k]):
			b[k] = 0.0
			bad += 1
	var m := maxf(peak(b), 0.0001)
	var g := pk / m
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for k in b.size():
		bytes.encode_s16(k * 2, int(clampf(b[k] * g, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.set_meta("nan", bad)
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = b.size()
	return w


## Stereo pack (already-mastered l / r, values in -1..1).
static func to_wav2(l: PackedFloat32Array, r: PackedFloat32Array, loop_end: int = -1) -> AudioStreamWAV:
	var n := mini(l.size(), r.size())
	var bytes := PackedByteArray()
	bytes.resize(n * 4)
	for k in n:
		bytes.encode_s16(k * 4, int(clampf(l[k], -1.0, 1.0) * 32767.0))
		bytes.encode_s16(k * 4 + 2, int(clampf(r[k], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = true
	w.data = bytes
	if loop_end > 0:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = loop_end
	return w


## {peak, rms, len, nan, clip} of a 16-bit AudioStreamWAV (clip = fraction of samples >= 0.999).
static func stats(w: AudioStreamWAV) -> Dictionary:
	var d := w.data
	var ch := 2 if w.stereo else 1
	var n := d.size() / 2
	var pk := 0.0
	var sum := 0.0
	var clip := 0
	for k in n:
		var v := absf(d.decode_s16(k * 2) / 32767.0)
		pk = maxf(pk, v)
		sum += v * v
		if v >= 0.999:
			clip += 1
	return {"peak": pk, "rms": sqrt(sum / maxf(1.0, n)), "len": float(n / ch) / w.mix_rate,
		"clip": float(clip) / maxf(1.0, n), "samples": n}


## True if any value is NaN or infinite.
static func has_nan(b: PackedFloat32Array) -> bool:
	for v in b:
		if is_nan(v) or is_inf(v):
			return true
	return false
