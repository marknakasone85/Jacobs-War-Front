extends RefCounted
## The gorillas' voices, made here (no recordings): chest drumming, grunts, hoots, munching, a heavy landing.
## bank.gd takes them in as "ape/drum", "ape/grunt", "ape/hoot", "ape/munch", "ape/slam".

const RATE := 22050


static func all() -> Dictionary:
	return {"ape/drum": [_drum(9, 1), _drum(11, 2)], "ape/grunt": [_grunt(0.42, 96.0, 1), _grunt(0.34, 118.0, 2), _grunt(0.55, 84.0, 3)],
		"ape/hoot": [_hoot(4, 1), _hoot(5, 2)], "ape/munch": [_munch(1), _munch(2)], "ape/slam": [_slam(1), _slam(2)]}


static func _wav(v: PackedFloat32Array, top := 0.92) -> AudioStreamWAV:
	var m := 0.001
	for x in v:
		m = maxf(m, absf(x))
	var d := PackedByteArray()
	d.resize(v.size() * 2)
	for i in v.size():
		d.encode_s16(i * 2, int(v[i] / m * top * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = d
	return s


## Cupped hands on a big chest: hollow, quick, falling a little in pitch, left and right not quite the same.
static func _drum(beats: int, sd: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7
	var v := PackedFloat32Array()
	v.resize(int((beats * 0.105 + 0.4) * RATE))
	for b in beats:
		var at := int((b * 0.104 + rng.randf_range(-0.006, 0.006)) * RATE)
		var f := (205.0 if b % 2 == 0 else 176.0) * (1.0 - 0.012 * b)
		var loud := (0.55 + 0.45 * sin(PI * (b + 1.0) / (beats + 1.0))) * rng.randf_range(0.85, 1.0)
		var ph := 0.0
		for i in mini(int(0.2 * RATE), v.size() - at):
			var t := float(i) / RATE
			ph += TAU * f * (1.0 + 0.5 * exp(-t * 90.0)) / RATE
			v[at + i] += loud * (sin(ph) * exp(-t * 26.0) + 0.42 * sin(ph * 2.31) * exp(-t * 48.0) + rng.randf_range(-0.32, 0.32) * exp(-t * 260.0))
	return _wav(v)


## A deep, rough "hrumm": pulses from the throat through two resonances.
static func _grunt(secs: float, f0: float, sd: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 31
	var n := int(secs * RATE)
	var v := PackedFloat32Array()
	v.resize(n)
	var ph := 0.0
	var a := [0.0, 0.0, 0.0, 0.0]
	for i in n:
		var u := float(i) / n
		var f := f0 * (1.12 - 0.35 * u) * (1.0 + 0.03 * sin(u * 60.0))
		ph += f / RATE
		if ph > 1.0:
			ph -= 1.0 + rng.randf_range(-0.05, 0.05)
		var src := (1.0 - ph) * (1.0 - ph) - 0.33 + rng.randf_range(-0.25, 0.25) * (0.35 + 0.5 * u)
		a[0] += 0.13 * a[1]
		a[1] += 0.13 * (src - a[0] - 0.35 * a[1])
		a[2] += 0.27 * a[3]
		a[3] += 0.27 * (src - a[2] - 0.45 * a[3])
		v[i] = (a[1] + 0.35 * a[3]) * sin(PI * pow(u, 0.6))
	return _wav(v, 0.85)


## "Hoo, hoo, hoo-hoo": each one higher and louder than the last.
static func _hoot(times: int, sd: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 13
	var v := PackedFloat32Array()
	v.resize(int((times * 0.27 + 0.35) * RATE))
	for b in times:
		var at := int(b * 0.26 * RATE)
		var ph := 0.0
		var low := 0.0
		var len := 0.21 + 0.02 * b
		for i in int(len * RATE):
			var u := float(i) / (len * RATE)
			ph += TAU * (225.0 + 34.0 * b) * (0.82 + 0.3 * sin(PI * u)) / RATE
			low += 0.16 * (rng.randf_range(-1.0, 1.0) - low)
			v[at + i] += (0.45 + 0.14 * b) * sin(PI * pow(u, 0.7)) * (sin(ph) + 0.28 * sin(2.0 * ph) + 0.10 * sin(3.0 * ph) + 0.9 * low)
	return _wav(v, 0.9)


static func _munch(sd: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 17
	var v := PackedFloat32Array()
	v.resize(int(1.5 * RATE))
	for b in 5:
		var at := int((b * 0.27 + rng.randf_range(0.0, 0.03)) * RATE)
		var low := 0.0
		var band := 0.0
		for i in int(0.17 * RATE):
			var u := float(i) / (0.17 * RATE)
			var f := 0.12 + 0.10 * sin(PI * u)
			low += f * band
			band += f * (rng.randf_range(-1.0, 1.0) - low - 0.7 * band)
			v[at + i] += band * sin(PI * pow(u, 0.5)) * (0.7 + 0.3 * float(b % 2))
	return _wav(v, 0.6)


## Two fists and two hundred kilos coming down.
static func _slam(sd: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 23
	var v := PackedFloat32Array()
	v.resize(int(0.7 * RATE))
	var ph := 0.0
	var low := 0.0
	for i in v.size():
		var t := float(i) / RATE
		ph += TAU * (42.0 + 62.0 * exp(-t * 22.0)) / RATE
		low += 0.09 * (rng.randf_range(-1.0, 1.0) - low)
		v[i] = sin(ph) * exp(-t * 8.0) + low * 2.2 * exp(-t * 11.0) + rng.randf_range(-0.5, 0.5) * exp(-t * 120.0)
	return _wav(v)
