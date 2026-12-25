extends RefCounted
## Flash's two sounds, made here: the slide whistle while the arm goes up, and the giant slap. Taken in by bank.gd as
## "sloth/up" and "sloth/slap", and "sloth/stars" for whoever got it.

const Ape := preload("res://scripts/line/ape_sounds.gd")
const RATE := 22050


static func all() -> Dictionary:
	return {"sloth/up": [_up()], "sloth/slap": [_slap(1), _slap(2)], "sloth/stars": [_stars()]}


## A slide whistle, higher and higher, wobbling more the longer it takes.
static func _up() -> AudioStreamWAV:
	var v := PackedFloat32Array()
	v.resize(int(1.75 * RATE))
	var ph := 0.0
	for i in v.size():
		var u := float(i) / v.size()
		ph += TAU * (330.0 + 760.0 * u * u) * (1.0 + 0.022 * u * sin(u * 78.0)) / RATE
		v[i] = (sin(ph) + 0.16 * sin(ph * 2.0) + 0.05 * sin(ph * 3.0)) * smoothstep(0.0, 0.06, u) * smoothstep(1.0, 0.96, u)
	return Ape._wav(v, 0.55)


## A hand the size of a door: a crack on top, a fat wet smack under it.
static func _slap(sd: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + sd
	var v := PackedFloat32Array()
	v.resize(int(0.42 * RATE))
	var low := 0.0
	var band := 0.0
	var ph := 0.0
	for i in v.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1.0, 1.0)
		low += 0.22 * band
		band += 0.22 * (x - low - 0.8 * band)
		ph += TAU * (120.0 + 210.0 * exp(-t * 60.0)) / RATE
		v[i] = x * exp(-t * 170.0) * 0.9 + band * exp(-t * 26.0) * 1.5 + sin(ph) * exp(-t * 20.0) * 0.8
	return Ape._wav(v, 0.95)


## Little bells going round.
static func _stars() -> AudioStreamWAV:
	var v := PackedFloat32Array()
	v.resize(int(1.9 * RATE))
	var notes := [1568.0, 1976.0, 2349.0, 1976.0, 2637.0, 2349.0, 1976.0, 1568.0, 1760.0]
	for n in notes.size():
		var at := int(n * 0.17 * RATE)
		for i in mini(int(0.45 * RATE), v.size() - at):
			var t := float(i) / RATE
			v[at + i] += (sin(TAU * float(notes[n]) * t) + 0.35 * sin(TAU * float(notes[n]) * 2.76 * t)) * exp(-t * 9.0) * (1.0 - 0.08 * n)
	return Ape._wav(v, 0.5)
