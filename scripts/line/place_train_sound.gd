extends RefCounted
## The sounds of the train, worked out here (no recordings): the rumble with the rails' joints going by, the engine's breath, its
## whistle. clack() and chuff() are loops made for 19 metres a second: play them slower when the train is slower.

const RATE := 22050


static func _wav(v: PackedFloat32Array, loop: bool, fade := 0) -> AudioStreamWAV:
	var n := v.size() - fade
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		var y := v[i]
		if i < fade:                                                   # the end runs into the beginning
			y = lerpf(v[n + i], v[i], float(i) / fade)
		d.encode_s16(i * 2, int(clampf(y, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = d
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s


## Two rails of 25 m: at every joint two pairs of wheels, da-dum ... da-dum, and the wagon behind a little softer.
static func clack() -> AudioStreamWAV:
	var ln := 2.0 * 25.0 / 19.0
	var fade := 3000
	var n := int(ln * RATE)
	var v := PackedFloat32Array()
	v.resize(n + fade)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var a := 0.0
	var b := 0.0
	for i in n + fade:                                                 # the rumble
		var x := r.randf_range(-1.0, 1.0)
		a += 0.020 * (x - a)
		b += 0.11 * (x - b)
		var t := float(i) / RATE
		v[i] = a * (1.9 + 0.5 * sin(t * TAU * 3.0 / ln)) + (b - a) * 0.16
	for q in 2:
		for e: Array in [[0.0, 1.0], [0.10, 0.85], [0.46, 0.95], [0.56, 0.75], [0.79, 0.34], [0.89, 0.28]]:
			var at := int((q * 0.5 * ln + float(e[0])) * RATE)
			var loud := float(e[1]) * (1.0 if q == 0 else 0.86)
			var pitch := 92.0 if q == 0 else 84.0
			var low := 0.0
			for i in 4200:
				var t := float(i) / RATE
				low += 0.35 * (r.randf_range(-1.0, 1.0) - low)
				var y := (sin(TAU * pitch * t * (1.0 - t * 0.9)) * exp(-t * 34.0) * 0.55 + low * exp(-t * 75.0) * 0.55 + sin(TAU * 640.0 * t) * exp(-t * 60.0) * 0.07) * loud
				v[(at + i) % n] += y
	for i in fade:
		v[n + i] = lerpf(v[n + i], v[i], 0.0)
	return _wav(v, true, fade)


## Four breaths of steam, the first one the strongest.
static func chuff() -> AudioStreamWAV:
	var n := int(0.76 * RATE)
	var v := PackedFloat32Array()
	v.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for q in 4:
		var at := n * q / 4
		var low := 0.0
		var high := 0.0
		var loud: float = [1.0, 0.72, 0.86, 0.70][q]
		for i in n:
			var t := float(i) / RATE
			if t > 0.42:
				break
			var x := r.randf_range(-1.0, 1.0)
			low += 0.10 * (x - low)
			high += 0.42 * (x - high)
			var env := (1.0 - exp(-t * 190.0)) * exp(-t * 15.0)
			v[(at + i) % n] += (low * 2.1 + (high - low) * 0.42) * env * loud * 0.8
	return _wav(v, true)


## Three notes that slide up a little at the start, with steam in them.
static func whistle() -> AudioStreamWAV:
	var n := int(2.3 * RATE)
	var v := PackedFloat32Array()
	v.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 2
	var hiss := 0.0
	var ph := [0.0, 0.0, 0.0]
	for i in n:
		var t := float(i) / RATE
		var env := (1.0 - exp(-t * 14.0)) * (1.0 if t < 1.5 else exp(-(t - 1.5) * 6.0))
		if t > 0.42 and t < 0.56:                                      # toot - toooot
			env *= 0.12
		var bend := 1.0 - 0.055 * exp(-t * 11.0) + 0.004 * sin(t * 33.0)
		var y := 0.0
		for q in 3:
			var f: float = [392.0, 466.2, 587.3][q]
			ph[q] = fmod(float(ph[q]) + f * bend / RATE, 1.0)
			y += sin(float(ph[q]) * TAU) * 0.24 + sin(float(ph[q]) * TAU * 2.0) * 0.07
		hiss += 0.5 * (r.randf_range(-1.0, 1.0) - hiss)
		v[i] = (y + hiss * 0.10) * env * 0.75
	return _wav(v, false)


## Iron on iron: the brakes.
static func squeal(secs := 3.6) -> AudioStreamWAV:
	var n := int(secs * RATE)
	var v := PackedFloat32Array()
	v.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 6
	var a := 0.0
	var b := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / secs
		low += 0.3 * (r.randf_range(-1.0, 1.0) - low)
		a = fmod(a + (1560.0 - 420.0 * u + 26.0 * sin(t * 19.0) + low * 60.0) / RATE, 1.0)
		b = fmod(b + (2210.0 - 700.0 * u + 18.0 * sin(t * 27.0)) / RATE, 1.0)
		var env := minf(t * 5.0, 1.0) * (1.0 - smoothstep(0.72, 1.0, u)) * (0.75 + 0.25 * sin(t * 11.0))
		v[i] = (sin(a * TAU) * 0.20 + sin(b * TAU) * 0.10 + low * 0.10) * env
	return _wav(v, false)
