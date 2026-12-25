extends RefCounted
## The voices of the guns from the armoury, made here (no recordings): a .45, a 5.7 mm, a .500 revolver, the 40 mm launcher, a
## shot through a suppressor, and what your hands do while they reload the last two. bank.gd takes them in like the gorillas':
##   start(["p45", "quiet"])   begins to make them on spare cores (only what's needed: every one costs some 50 ms)
##   take() -> {"guns/p45_near": [..], "guns/p45_far": [..], ...}   waits for them. Made once, kept for every level after.
## A shot is a hard blow of air with a falling thump in it, the same blow coming back off the walls, a rumble that dies away,
## and the gun's own steel. From far off: only the echoes, duller.

const Crew := preload("res://scripts/crew.gd")
const RATE := 32000
## name -> how it's made: [kind, seed or variant]
const LIST := {
	"p45": {"guns/p45_near": [1, 2], "guns/p45_far": [1, 2]},
	"p57": {"guns/p57_near": [1, 2], "guns/p57_far": [1, 2]},
	"wheel": {"guns/wheel_near": [1, 2], "guns/wheel_far": [1, 2], "reload/wheel": [1]},
	"gl40": {"guns/gl40_near": [1, 2], "guns/gl40_far": [1], "reload/gl40": [1]},
	"quiet": {"guns/quiet_near": [1, 2, 3], "guns/quiet_far": [1]},
}
## low: where the thump begins and ends (Hz), boom: how long it swings, how loud; crack: how bright and how short the blow is;
## body: its middle; tail: seconds until the rumble is gone, how loud; steel: when the slide hits its ends (0: it has none).
const SHOTS := {
	"p45": {"low": [430.0, 150.0], "boom": [0.013, 0.75], "crack": [1.00, 0.0060], "body": [0.150, 0.0110, 1.15], "tail": [0.90, 0.100], "steel": [0.030, 0.088], "secs": 1.15},
	"p57": {"low": [640.0, 250.0], "boom": [0.0065, 0.55], "crack": [1.55, 0.0044], "body": [0.240, 0.0065, 1.10], "tail": [0.75, 0.080], "steel": [0.023, 0.062], "secs": 0.95},
	"wheel": {"low": [320.0, 80.0], "boom": [0.036, 1.00], "crack": [1.35, 0.0070], "body": [0.108, 0.0260, 1.35], "tail": [1.70, 0.260], "steel": [], "secs": 2.0},
}

static var _made := {}
static var _jobs := []
static var _group := -1
static var _lock := Mutex.new()


static func start(names: Array) -> void:
	take()
	_jobs.clear()
	for n in names:
		for key: String in LIST.get(str(n), {}):
			if not _made.has(key):
				_made[key] = []
				(_made[key] as Array).resize((LIST[n][key] as Array).size())
				for i in (LIST[n][key] as Array).size():
					_jobs.append([key, i, int(LIST[n][key][i])])
	if _jobs.is_empty():
		return
	# (which kind each one is: the first of a kind goes alone, see crew.gd)
	var kinds := PackedInt32Array()
	for j: Array in _jobs:
		kinds.append(_kind(j[0]))
	_group = Crew.start(func(i: int) -> void:
		var j: Array = _jobs[i]
		var w := _one(j[0], j[2])
		_lock.lock()
		_made[j[0]][j[1]] = w
		_lock.unlock(), _jobs.size(), "gun sounds", false, kinds)


static func ready() -> bool:
	return _group < 0 or WorkerThreadPool.is_group_task_completed(_group)


static func take() -> Dictionary:
	if _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1
	return _made.duplicate()


static func all() -> Dictionary:
	start(LIST.keys())
	return take()


static func _kind(key: String) -> int:
	if key.begins_with("reload"):
		return 0 if key.ends_with("wheel") else 1
	if key.contains("gl40"):
		return 2 if key.ends_with("near") else 3
	if key.contains("quiet"):
		return 4 if key.ends_with("near") else 5
	return 6 if key.ends_with("near") else 7


static func _one(key: String, sd: int) -> AudioStreamWAV:
	match _kind(key):
		0:
			return _wheel_hands()
		1:
			return _tube_hands()
		2:
			return _thump(sd)
		3:
			return _thump_far(sd)
		4:
			return _cough(sd)
		5:
			return _cough_far(sd)
		6:
			return _shot(key.get_slice("/", 1).trim_suffix("_near"), sd)
	return _shot_far(key.get_slice("/", 1).trim_suffix("_far"), sd)


static func _wav(v: PackedFloat32Array, top := 0.92) -> AudioStreamWAV:
	var m := 0.001
	for x in v:
		m = maxf(m, absf(x))
	var d := PackedByteArray()
	d.resize(v.size() * 2)
	var k := top / m * 32000.0
	var n := v.size()
	for i in n:
		d.encode_s16(i * 2, int(v[i] * k * minf(1.0, (n - i) / 900.0)))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = d
	return s


static func _dice(sd: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	return r


## Steel on steel at `at` seconds: a tick and a few notes that don't fit each other.
static func _clack(v: PackedFloat32Array, at: float, loud: float, notes: Array, die: float, rng: RandomNumberGenerator, dull := 0.6) -> void:
	var i0 := int(at * RATE)
	var n := mini(int(minf(die * 6.0, 0.3) * RATE), v.size() - i0)
	var low := 0.0
	var ph := PackedFloat32Array()
	ph.resize(notes.size())
	for i in n:
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		low += dull * (x - low)
		var y := low * exp(-t * 520.0) * 1.3 + low * exp(-t / die) * 0.10
		var env := exp(-t / die) * minf(1.0, i / 10.0)
		for q in notes.size():
			ph[q] += TAU * float(notes[q]) / RATE
			y += sin(ph[q]) * env * (0.42 / (1.0 + q * 0.6))
		v[i0 + i] += y * loud


## Something that slides: noise through a band, between two moments.
static func _slide(v: PackedFloat32Array, a: float, b: float, loud: float, band_: float, rng: RandomNumberGenerator) -> void:
	var i0 := int(a * RATE)
	var n := mini(int((b - a) * RATE), v.size() - i0)
	var low := 0.0
	var band := 0.0
	for i in n:
		var u := float(i) / n
		var f := band_ * (0.8 + 0.5 * u)
		low += f * band
		band += f * (rng.randf_range(-1.0, 1.0) - low - 0.7 * band)
		v[i0 + i] += band * loud * sin(PI * pow(u, 1.4)) * (0.6 + 0.4 * sin(u * 90.0))


## The blow itself: what comes out of the muzzle in the first few hundredths of a second.
static func _blow(s: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var lo: Array = s["low"]
	var bo: Array = s["boom"]
	var cr: Array = s["crack"]
	var bd: Array = s["body"]
	var v := PackedFloat32Array()
	var die := float(bo[0])
	v.resize(int(minf(die * 7.0, 0.42) * RATE))
	var ph := 0.0
	var l1 := 0.0
	var l2 := 0.0
	var h := 0.0
	var f := float(bd[0]) * 2.0
	for i in v.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		ph += TAU * (float(lo[1]) + (float(lo[0]) - float(lo[1])) * exp(-t * 55.0)) / RATE
		l1 += f * (x - l1)
		l2 += f * (l1 - l2)
		h += 0.42 * (x - h)
		var rise := minf(1.0, i / 14.0)
		v[i] = rise * (sin(ph) * exp(-t / die) * float(bo[1]) + l2 * 5.2 * exp(-t / float(bd[1])) * float(bd[2]) + (x * 0.5 + h * 0.7) * exp(-t / float(cr[1])) * float(cr[0]) * 1.5)
		v[i] = tanh(v[i] * 2.1)                  # it's far too loud for the air: the tops fold over
	return v


static func _shot(id: String, sd: int) -> AudioStreamWAV:
	var s: Dictionary = SHOTS[id]
	var rng := _dice(sd * 101 + id.hash() % 1000)
	var b := _blow(s, rng)
	var v := PackedFloat32Array()
	v.resize(int(float(s["secs"]) * RATE))
	for i in b.size():
		v[i] = b[i]
	# back from the ground, the walls, the end of the street: each time softer and duller
	var taps := [[0.0062, 0.30, 0.45], [0.0148, 0.20, 0.34], [0.0270, 0.15, 0.28], [0.0460, 0.12, 0.22], [0.0790, 0.085, 0.17], [0.1310, 0.060, 0.12], [0.2050, 0.045, 0.09], [0.3300, 0.028, 0.07]]
	for q: Array in taps:
		var at := int(float(q[0]) * rng.randf_range(0.86, 1.18) * RATE)
		var k := float(q[1]) * rng.randf_range(0.8, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)
		var f := float(q[2])
		var low := 0.0
		for i in mini(b.size(), v.size() - at):
			low += f * (b[i] - low)
			v[at + i] += low * k
	_rumble(v, s["tail"], rng, 0.17)
	var st: Array = s["steel"]
	if st.size() == 2:
		_clack(v, st[0], 0.075, [1430.0, 2210.0, 3680.0], 0.012, rng)
		_clack(v, st[1], 0.105, [1180.0, 1950.0, 3140.0, 4720.0], 0.016, rng)
	return _wav(v, 0.80)


## The air settling: noise that gets darker as it dies.
static func _rumble(v: PackedFloat32Array, tail: Array, rng: RandomNumberGenerator, bright: float) -> void:
	var l1 := 0.0
	var l2 := 0.0
	var die := float(tail[0]) * 0.30
	var loud := float(tail[1])
	for i in v.size():
		var t := float(i) / RATE
		var f := bright * (0.30 + 0.70 * exp(-t * 5.0))
		l1 += f * (rng.randf_range(-1.0, 1.0) - l1)
		l2 += f * (l1 - l2)
		v[i] += l2 * loud * 7.0 * exp(-t / die) * minf(1.0, t * 60.0) * (1.0 + 0.35 * sin(t * 23.0 + 1.0))


static func _shot_far(id: String, sd: int) -> AudioStreamWAV:
	var s: Dictionary = SHOTS[id]
	var rng := _dice(sd * 211 + id.hash() % 1000)
	var b := _blow(s, rng)
	var v := PackedFloat32Array()
	v.resize(int((float(s["secs"]) + 0.5) * RATE))
	for q: Array in [[0.0060, 0.9, 0.34], [0.0240, 0.42, 0.27], [0.0730, 0.32, 0.21], [0.1240, 0.27, 0.18], [0.1900, 0.23, 0.15], [0.2700, 0.18, 0.13], [0.3900, 0.13, 0.11], [0.5600, 0.08, 0.10]]:
		var at := int(float(q[0]) * rng.randf_range(0.88, 1.15) * RATE)
		var f := float(q[2])
		var low := 0.0
		var l2 := 0.0
		for i in mini(b.size(), v.size() - at):
			low += f * (b[i] - low)
			l2 += f * (low - l2)
			v[at + i] += l2 * float(q[1])
	_rumble(v, [float((s["tail"] as Array)[0]) * 1.35, float((s["tail"] as Array)[1]) * 1.3], rng, 0.16)
	return _wav(v, 0.72)


## Through a suppressor: a short hard cough, gas hissing out behind it, and the bolt you never heard before.
static func _cough(sd: int) -> AudioStreamWAV:
	var rng := _dice(sd * 17)
	var v := PackedFloat32Array()
	v.resize(int(0.42 * RATE))
	var low := 0.0
	var band := 0.0
	var l2 := 0.0
	var ph := 0.0
	for i in v.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		var f := 0.16 + 0.30 * exp(-t * 90.0)
		low += f * band
		band += f * (x - low - 0.9 * band)
		l2 += 0.09 * (x - l2)
		ph += TAU * (165.0 + 190.0 * exp(-t * 120.0)) / RATE
		v[i] = minf(1.0, i / 12.0) * (band * exp(-t / 0.0085) * 1.25 + band * exp(-t / 0.040) * 0.17 + sin(ph) * exp(-t / 0.014) * 0.50 + l2 * exp(-t / 0.055) * 0.35)
	_clack(v, 0.027 + 0.002 * sd, 0.34, [1720.0, 2640.0, 4180.0], 0.009, rng, 0.7)
	_clack(v, 0.068 + 0.003 * sd, 0.46, [1260.0, 2080.0, 3390.0, 5100.0], 0.013, rng, 0.7)
	return _wav(v, 0.75)


## From far off you'd take it for somebody dropping a book.
static func _cough_far(sd: int) -> AudioStreamWAV:
	var rng := _dice(sd * 19)
	var v := PackedFloat32Array()
	v.resize(int(0.5 * RATE))
	var l1 := 0.0
	var l2 := 0.0
	for i in v.size():
		var t := float(i) / RATE
		l1 += 0.13 * (rng.randf_range(-1.0, 1.0) - l1)
		l2 += 0.13 * (l1 - l2)
		v[i] = l2 * minf(1.0, i / 40.0) * (exp(-t / 0.014) + 0.13 * exp(-t / 0.09) + 0.35 * exp(-absf(t - 0.062) / 0.010))
	return _wav(v, 0.5)


## The launcher: a cork out of a big bottle. The tube sings one low note, a puff of air comes after it.
static func _thump(sd: int) -> AudioStreamWAV:
	var rng := _dice(sd * 29)
	var v := PackedFloat32Array()
	v.resize(int(0.85 * RATE))
	var ph := 0.0
	var ph2 := 0.0
	var low := 0.0
	var band := 0.0
	for i in v.size():
		var t := float(i) / RATE
		var f := 118.0 + (150.0 + 12.0 * sd) * exp(-t * 26.0)
		ph += TAU * f / RATE
		ph2 += TAU * f * 2.72 / RATE
		low += 0.075 * band
		band += 0.075 * (rng.randf_range(-1.0, 1.0) - low - 0.5 * band)
		v[i] = minf(1.0, i / 40.0) * (sin(ph) * exp(-t / 0.062) * 1.1 + sin(ph2) * exp(-t / 0.026) * 0.34 + band * (exp(-t / 0.030) * 0.75 + exp(-t / 0.16) * 0.16))
	_clack(v, 0.0, 0.22, [940.0, 1660.0, 2750.0], 0.010, rng)
	_rumble(v, [0.7, 0.05], rng, 0.08)
	return _wav(v, 0.80)


static func _thump_far(sd: int) -> AudioStreamWAV:
	var rng := _dice(sd * 31)
	var v := PackedFloat32Array()
	v.resize(int(1.0 * RATE))
	var ph := 0.0
	var low := 0.0
	for i in v.size():
		var t := float(i) / RATE
		ph += TAU * (112.0 + 95.0 * exp(-t * 24.0)) / RATE
		low += 0.05 * (rng.randf_range(-1.0, 1.0) - low)
		v[i] = minf(1.0, i / 90.0) * (sin(ph) * (exp(-t / 0.060) + 0.14 * exp(-t / 0.20)) + low * exp(-t / 0.12) * 0.8)
	return _wav(v, 0.7)


## Revolver, in step with viewmodel.gd _reload_wheel (2.9 seconds): the latch, the cylinder out, the rod, a loader full of brass
## going in, its knob, the cylinder home, the hammer back.
static func _wheel_hands() -> AudioStreamWAV:
	var rng := _dice(5)
	var v := PackedFloat32Array()
	v.resize(int(2.85 * RATE))
	_clack(v, 0.12, 0.28, [2350.0, 3900.0], 0.008, rng)
	_clack(v, 0.31, 0.42, [1520.0, 2710.0, 4100.0], 0.012, rng)
	_slide(v, 0.33, 0.50, 0.16, 0.30, rng)
	_clack(v, 0.505, 0.72, [880.0, 1490.0, 2630.0, 3870.0], 0.024, rng)
	_slide(v, 0.76, 0.87, 0.30, 0.42, rng)
	_clack(v, 0.870, 0.86, [1050.0, 1760.0, 2960.0], 0.018, rng)
	_clack(v, 0.985, 0.30, [1330.0, 2520.0], 0.012, rng)
	_slide(v, 1.20, 1.42, 0.10, 0.10, rng)                    # a hand in a pouch
	for i in 6:
		_clack(v, 1.655 + i * 0.021 + rng.randf_range(0.0, 0.008), rng.randf_range(0.16, 0.34), [2480.0 + i * 170.0, 3720.0 + i * 90.0, 5600.0], 0.010, rng, 0.8)
	_slide(v, 1.74, 1.87, 0.26, 0.34, rng)
	_clack(v, 1.870, 0.74, [760.0, 1340.0, 2290.0], 0.020, rng, 0.45)
	_clack(v, 1.925, 0.40, [2890.0, 4310.0], 0.008, rng)
	_clack(v, 2.010, 0.24, [1980.0, 3060.0], 0.012, rng)
	_slide(v, 2.26, 2.44, 0.14, 0.26, rng)
	_clack(v, 2.450, 1.0, [690.0, 1210.0, 2140.0, 3460.0], 0.026, rng, 0.5)
	_clack(v, 2.610, 0.34, [2240.0, 3580.0], 0.008, rng)
	_clack(v, 2.700, 0.62, [1670.0, 2820.0, 4390.0], 0.012, rng)
	return _wav(v, 0.80)


## Launcher, in step with _reload_40 (2.4 seconds): the catch, the tube forward, a shell pushed home, the tube shut.
static func _tube_hands() -> AudioStreamWAV:
	var rng := _dice(6)
	var v := PackedFloat32Array()
	v.resize(int(2.35 * RATE))
	_clack(v, 0.27, 0.40, [1850.0, 3020.0], 0.009, rng)
	_slide(v, 0.29, 0.475, 0.42, 0.20, rng)
	_clack(v, 0.480, 0.85, [520.0, 930.0, 1610.0, 2750.0], 0.030, rng, 0.4)
	_slide(v, 0.86, 1.06, 0.10, 0.10, rng)
	_clack(v, 1.350, 0.36, [830.0, 1480.0], 0.016, rng, 0.35)
	_slide(v, 1.38, 1.585, 0.34, 0.13, rng)
	_clack(v, 1.590, 0.80, [310.0, 640.0, 1130.0], 0.034, rng, 0.25)
	_slide(v, 1.80, 1.94, 0.44, 0.22, rng)
	_clack(v, 1.945, 1.0, [430.0, 790.0, 1390.0, 2480.0, 3700.0], 0.034, rng, 0.5)
	_clack(v, 2.010, 0.34, [2130.0, 3400.0], 0.009, rng)
	return _wav(v, 0.80)
