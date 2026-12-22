## Offline synthesis of every sound in the prototype. Runs once at load and
## produces AudioStreamWAV buffers, so there are no audio files to license.
extends RefCounted

const RATE := 22050

static var rng := RandomNumberGenerator.new()


static func to_wav(s: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var peak := 0.0001
	for v in s:
		peak = maxf(peak, absf(v))
	var gain := minf(0.9 / peak, 4.0)
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(clampf(s[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


## Crossfades the tail into the head so the buffer loops without a click.
static func seamless(s: PackedFloat32Array, fade_s: float = 0.4) -> PackedFloat32Array:
	var f := int(fade_s * RATE)
	var n := s.size() - f
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = s[i]
	for i in f:
		var t := float(i) / f
		out[i] = s[i] * t + s[n + i] * (1.0 - t)
	return out


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


static func city_bed(seconds: float) -> PackedFloat32Array:
	rng.seed = 1
	var out := _buf(seconds)
	var brown := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var env := 0.5
	var env_t := 0.5
	for i in out.size():
		var w := rng.randf() * 2.0 - 1.0
		brown = (brown + 0.02 * w) / 1.02
		lp1 += (w - lp1) * 0.12
		lp2 += (lp1 - lp2) * 0.03
		if i % 1800 == 0:
			env_t = rng.randf_range(0.15, 1.0)
		env += (env_t - env) * 0.0006
		out[i] = brown * 2.2 + (lp1 - lp2) * env * 0.35
	# Two distant scooters passing.
	for k in 2:
		var start := int((1.0 + k * 4.0) * RATE)
		var dur := int(2.6 * RATE)
		var ph := 0.0
		var lp := 0.0
		for i in dur:
			if start + i >= out.size():
				break
			var t := float(i) / dur
			var f := 80.0 + 50.0 * sin(t * PI) + 10.0 * t
			ph += f / RATE
			var saw := fmod(ph, 1.0) * 2.0 - 1.0
			lp += (saw - lp) * 0.06
			out[start + i] += lp * sin(t * PI) * sin(t * PI) * 0.12
	return seamless(out)


static func ancient_bed(seconds: float) -> PackedFloat32Array:
	rng.seed = 2
	var out := _buf(seconds)
	var a := 0.0
	var b := 0.0
	var hp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var w := rng.randf() * 2.0 - 1.0
		var cut := 0.012 + 0.03 * (0.5 + 0.5 * sin(TAU * 0.13 * t))
		a += (w - a) * cut
		b += (a - b) * cut
		hp += (w - hp) * 0.55
		var high := w - hp
		var am := pow(0.5 + 0.5 * sin(TAU * 41.0 * t), 4.0)
		var swell := 0.4 + 0.6 * pow(0.5 + 0.5 * sin(TAU * t / seconds), 2.0)
		out[i] = b * 3.0 + high * am * swell * 0.22
	# Faint chisel taps from somewhere across the Agora.
	var tt := 0.3
	while tt < seconds - 0.5:
		var s0 := int(tt * RATE)
		for i in int(0.05 * RATE):
			var x := float(i) / RATE
			out[s0 + i] += sin(TAU * 2300.0 * x) * exp(-x * 90.0) * 0.08
		tt += rng.randf_range(0.5, 1.4)
	return seamless(out)


static func chisel_loop(seconds: float) -> PackedFloat32Array:
	rng.seed = 3
	var out := _buf(seconds)
	var tt := 0.2
	while tt < seconds - 0.4:
		var s0 := int(tt * RATE)
		var f := rng.randf_range(1900.0, 2600.0)
		for i in int(0.12 * RATE):
			var x := float(i) / RATE
			out[s0 + i] += (sin(TAU * f * x) * 0.6 + (rng.randf() - 0.5) * 0.8) * exp(-x * 45.0)
		tt += rng.randf_range(0.35, 0.9) if rng.randf() < 0.8 else rng.randf_range(1.5, 2.4)
	return seamless(out, 0.1)


static func pluck_into(out: PackedFloat32Array, start: int, freq: float, amp: float, decay: float, soft: float, dur: float) -> void:
	var n := maxi(2, int(RATE / freq))
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in n:
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * (1.0 - soft)
		buf[i] = lp
	var idx := 0
	var length := mini(int(dur * RATE), out.size() - start)
	for i in length:
		var cur := buf[idx]
		var nxt := buf[(idx + 1) % n]
		buf[idx] = decay * 0.5 * (cur + nxt)
		out[start + i] += cur * amp
		idx = (idx + 1) % n


## Present day: a bouzouki-like line in a Hijaz-flavoured mode on D.
static func bouzouki_phrase() -> PackedFloat32Array:
	rng.seed = 4
	var seconds := 14.0
	var out := _buf(seconds)
	var D4 := 293.66
	var scale := [D4, 311.13, 369.99, 392.0, 440.0, 466.16, 523.25, 587.33]
	var line := [4, 5, 4, 3, 2, 3, 4, -1, 4, 5, 6, 5, 4, 3, 2, 1, 0, -1, 2, 3, 4, 3, 2, 1, 2, 1, 0, -1, -1]
	var beat := 0.42
	var t := 0.2
	for i in line.size():
		var deg: int = line[i]
		if deg >= 0:
			var f: float = scale[deg]
			var long: bool = i + 1 < line.size() and line[i + 1] == -1
			if long:
				for r in 6:  # tremolo picking on held notes
					pluck_into(out, int((t + r * beat / 6.0) * RATE), f, 0.5 if r == 0 else 0.32, 0.996, 0.1, 0.5)
				pluck_into(out, int(t * RATE), f * 2.0, 0.12, 0.995, 0.2, 1.0)
			else:
				pluck_into(out, int(t * RATE), f, 0.55, 0.996, 0.1, 1.0)
				pluck_into(out, int(t * RATE), f * 1.003, 0.25, 0.996, 0.1, 0.9)
		t += beat
	var bt := 0.2
	while bt < seconds - 1.0:
		pluck_into(out, int(bt * RATE), D4 * 0.5, 0.35, 0.997, 0.3, 1.4)
		bt += beat * 4.0
	return seamless(out, 0.5)


## 430 BCE: slow kithara figures in a descending Dorian tetrachord on E.
static func lyre_phrase() -> PackedFloat32Array:
	rng.seed = 5
	var seconds := 14.0
	var out := _buf(seconds)
	var scale := [164.81, 174.61, 196.0, 220.0, 246.94, 261.63, 293.66, 329.63]
	var line := [7, 6, 5, 4, -1, 7, 5, 4, 3, -1, 4, 3, 2, 1, 0, -1, 0, 3, 4, 7, -1, -1]
	var beat := 0.62
	var t := 0.3
	for deg in line:
		if deg >= 0:
			var f: float = scale[deg]
			pluck_into(out, int(t * RATE), f, 0.6, 0.994, 0.55, 2.2)
			if deg == 0 or deg == 7:
				pluck_into(out, int((t + 0.02) * RATE), scale[0] if deg == 7 else scale[4], 0.3, 0.994, 0.6, 2.2)
		t += beat
	return seamless(out, 0.5)


static func shutter() -> PackedFloat32Array:
	rng.seed = 6
	var out := _buf(0.25)
	for c in [0.0, 0.07]:
		var s0 := int(c * RATE)
		var hp := 0.0
		for i in int(0.03 * RATE):
			var x := float(i) / RATE
			var w := rng.randf() * 2.0 - 1.0
			hp += (w - hp) * 0.4
			out[s0 + i] += (w - hp) * exp(-x * 220.0) + sin(TAU * 1500.0 * x) * exp(-x * 300.0) * 0.5
	for i in int(0.06 * RATE):
		var x := float(i) / RATE
		out[int(0.01 * RATE) + i] += (rng.randf() - 0.5) * 0.25 * sin(x / 0.06 * PI)
	return out


static func wind_up() -> PackedFloat32Array:
	rng.seed = 7
	var out := _buf(0.7)
	var t := 0.0
	var gap := 0.07
	while t < 0.62:
		var s0 := int(t * RATE)
		var f := rng.randf_range(3000.0, 3600.0)
		for i in int(0.02 * RATE):
			var x := float(i) / RATE
			out[s0 + i] += sin(TAU * f * x) * exp(-x * 260.0) * 0.6
		t += gap
		gap = maxf(0.022, gap * 0.86)
	var lp := 0.0
	for i in out.size():
		var x := float(i) / out.size()
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * (0.02 + 0.2 * x)
		out[i] += lp * x * 0.5
	return out


## The transition itself: a deep breath of air, a low swell and bells.
static func sweep(up: bool) -> PackedFloat32Array:
	rng.seed = 8 if up else 9
	var seconds := 4.6
	var out := _buf(seconds)
	var a := 0.0
	var b := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var x := t / seconds
		var env := sin(clampf(x * 1.1, 0.0, 1.0) * PI)
		var cut := 0.008 + 0.16 * pow(sin(x * PI), 2.0)
		var w := rng.randf() * 2.0 - 1.0
		a += (w - a) * cut
		b += (a - b) * cut
		out[i] = b * env * 1.6 + sin(TAU * 55.0 * t) * env * 0.35 + sin(TAU * 82.4 * t) * env * 0.15
	var base := 659.25 if up else 523.25
	var bt := 0.25
	while bt < seconds - 1.6:
		var mults := [1.0, 1.5, 2.0, 1.25]
		var f: float = base * float(mults[rng.randi() % 4])
		var s0 := int(bt * RATE)
		for i in int(1.5 * RATE):
			var x := float(i) / RATE
			var e := exp(-x * 2.6)
			out[s0 + i] += (sin(TAU * f * x) + sin(TAU * f * 2.76 * x) * 0.35 + sin(TAU * f * 5.4 * x) * 0.12) * e * 0.12
		bt += rng.randf_range(0.18, 0.45)
	return out


static func chime() -> PackedFloat32Array:
	var out := _buf(3.0)
	var f := 523.25
	var parts := [[1.0, 1.0, 1.6], [2.01, 0.5, 2.2], [2.76, 0.4, 2.8], [4.1, 0.25, 3.6], [5.4, 0.2, 4.4]]
	for i in out.size():
		var x := float(i) / RATE
		var v := 0.0
		for p in parts:
			v += sin(TAU * f * p[0] * x) * p[1] * exp(-x * p[2])
		out[i] = v * minf(1.0, x * 200.0)
	return out


static func step(stone: bool) -> PackedFloat32Array:
	rng.seed = 10 if stone else 11
	var out := _buf(0.12)
	var lp := 0.0
	for i in out.size():
		var x := float(i) / RATE
		var w := rng.randf() * 2.0 - 1.0
		if stone:
			lp += (w - lp) * 0.5
			out[i] = (w - lp) * exp(-x * 90.0) * 0.7 + sin(TAU * 180.0 * x) * exp(-x * 60.0) * 0.5
		else:
			lp += (w - lp) * 0.08
			var grit := (w if rng.randf() < 0.06 else 0.0) * 0.4
			out[i] = lp * exp(-x * 40.0) * 2.0 + grit * exp(-x * 25.0) + sin(TAU * 90.0 * x) * exp(-x * 45.0) * 0.6
	return out


## Swifts: their screaming flights fill Athenian evenings in both eras.
static func swift_call() -> PackedFloat32Array:
	rng.seed = 12
	var out := _buf(0.5)
	var ph := 0.0
	for i in out.size():
		var x := float(i) / RATE
		var u := x / 0.5
		var f := 4200.0 + 900.0 * sin(TAU * 38.0 * x) - 600.0 * u
		ph += f / RATE
		var env := sin(u * PI) * (0.6 + 0.4 * sin(TAU * 13.0 * x))
		out[i] = sin(TAU * ph) * env * 0.5
	return out
