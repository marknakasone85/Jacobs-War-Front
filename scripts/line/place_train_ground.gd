extends "res://scripts/line/place_avalanche_ground.gd"
## The valley of level 11: one smooth skin of snow, drawn and walked on the way level 3 does it (lanes, yards, pads, ice, holes are
## explained there). Its own: the shape of the valley, a railway cut through it, and more keys in design/train.json:
##   "land": {"px": [[x, h], ...] the village from west to east, "py": [[y, more], ...] and from south to north,
##            "cliff": [y, x0, x1] the wall of rock with the railway tunnel in it (the mountain is south of it)}
##   "ridge"   the forest road the sledge comes down        "ramps": [[x0, y0, x1, y1, h0, h1], ...] slopes up onto the platform

const OUT := 171.5                     # east of the railway the forest begins


func setup(p: Dictionary) -> void:
	super.setup(p)
	_ridge["name"] = "the forest road"
	_ridge["pack"] = 0.75
	_ridge["bare"] = 0.0
	_ridge["soft"] = 8.5


## How far outside the village a spot is, and how steeply it climbs from there.
static func rise(d: float, k: float) -> float:
	return d * d / (d + 9.0) * k if d > 0.0 else 0.0


const NORTH := [[-60.0, 150.0], [0.0, 146.0], [30.0, 145.0], [56.0, 146.0], [77.0, 141.0], [82.0, 125.0], [94.0, 117.0], [123.0, 95.0], [139.0, 92.0], [147.0, 103.0], [148.0, 124.0], [160.0, 126.0]]
const SOUTH := [[-60.0, 96.0], [23.0, 88.0], [37.0, 64.0], [48.0, 49.0], [58.0, 30.0], [76.0, 30.0], [81.0, 21.0], [101.0, 20.0], [111.0, 14.5], [160.0, 14.5]]


func raw(x: float, y: float) -> float:
	var n := noise.get_noise_2d(x, y)
	var far := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	var h := ease_along(_land["px"], x) + ease_along(_land["py"], y) * (1.0 - smooth(95.0, 125.0, x))
	var up := rise(21.5 + n * 2.0 - x, 0.62) + rise(y - along(NORTH, x), 0.46) * (1.0 - smooth(150.0, 164.0, x)) + rise(along(SOUTH, x) - y, 0.23) * (1.0 - smooth(118.0, 150.0, x))
	up += rise(x - OUT, 0.55)
	if x > 150.0:                                                  # both sides of the railway, north of the village
		up += rise(y - 124.0, 0.30) * smooth(160.0, 200.0, x)
	h += up / (1.0 + up * 0.0125)                                  # steep at first, then the slope lies back: the mountains behind look over it
	h += n * (0.22 + minf(up * 0.035, 2.2))
	if far > 0.0 or up > 14.0:
		h += _noise2.get_noise_2d(x, y) * minf(maxf(far, up - 14.0), 500.0) * 0.16
	# the mountain with the tunnel in it
	var lone := float(_cliff[0]) - y
	if lone > -16.0:
		var m := 11.5 + lone * 0.42 / (1.0 + maxf(lone, 0.0) * 0.016) + n * 1.5 + minf(maxf(absf(x - 166.0) - 9.0, 0.0) * 0.10, 6.0)
		var off := maxf(maxf(float(_cliff[1]) - x, x - float(_cliff[2])), 0.0)
		var w := minf(0.5 + off * 0.55, 15.0)
		m = lerpf(m, maxf(h, minf(m, h + 6.0)), smooth(8.0, 60.0, float(_cliff[1]) - x))
		h = lerpf(h, maxf(h, m), smooth(-w, w, lone))
	if y > float(_cliff[0]) - 0.1:                                 # the railway runs on level ground
		var side := absf(x - 166.0)
		h = lerpf(2.0, h, smooth(4.6, 12.0 + clampf(y - 120.0, 0.0, 60.0) * 0.55, side))
	return maxf(h, 1.4)


func _make_net() -> void:
	super._make_net()
	for r: Array in plan.get("ramps", []):                         # [x0, y0, x1, y1, h at y0, h at y1]
		var x0 := float(r[0])
		var x1 := float(r[2])
		_each(x0 - 1.4, float(r[1]) - 0.01, x1 + 0.7, float(r[3]) + 0.01, func(k: int, x: float, y: float) -> void:
			var d := maxf(maxf(x0 - x, x - x1), 0.0)
			_hs[k] = lerpf(lerpf(r[4], r[5], clampf((y - float(r[1])) / (float(r[3]) - float(r[1])), 0.0, 1.0)), _hs[k], smooth(0.0, 1.4, d))
			_pack[k] = maxf(_pack[k], 0.6))


func _net_lines(size: float, fixed: Array) -> PackedFloat32Array:
	if absf(size - half.x * 2.0) < 0.1:                            # nothing is drawn finely east of the railway: nobody goes there
		var all := super._net_lines(size, fixed + [171.5])
		var out := PackedFloat32Array()
		var last := -99999.0
		for v in all:
			if v > 178.0 and v - last < minf(3.0 + (v - 178.0) * 0.12, 42.0):
				continue
			out.append(v)
			last = v
		return out
	return super._net_lines(size, fixed)


## The way through the mountain and the train have floors of their own (the plan's "decks").
func place_at(x: float, y: float) -> String:
	if x > 163.0 and x < 169.2 and y < 16.4:
		return "the railway tunnel"
	if x > 151.5 and x < 164.3 and y > 31.9 and y < 70.1:
		return "the platform"
	return super.place_at(x, y)
