extends "res://scripts/line/site_ground.gd"
## The mountain of level 3: one smooth skin of snow instead of site_ground.gd's flat areas with walls between them. Its shape
## comes from design/avalanche.json:
##   "land": {"profile": [[y, h], ...] village and road, "bend": [[x, metres north], ...] so the terraces follow the hillside,
##            "massif": [[y, h], ...] the mountain behind the cliff, "cliff": [y, x0, x1], "east": [[y, x], ...] where it falls away}
##   "lanes":  [{"name", "w", "pts": [[x, y, h], ...], "steps": true, "pack": 0..1}]    trodden ways, pressed into the snow
##   "ridge":  [[x, y, h], ...]                        the way down along the ridge ("ridge_w": how wide)
##   "yards":  [{"name", "kind", "rect": [x, y, w, d], "h", "soft": metres, "hard": "n", "pack", "bare", "dig": metres}]
##   "ice":    [[x, y, r], ...]                        "holes": [[x0, y0, x1, y1], ...] no ground is drawn there
## Heights are worked out once, on a net of lines that also runs along every house wall; nature() reads that net, so what
## people stand on, what is drawn and what ground_at() says are the same to the millimetre.

const Crew := preload("res://scripts/crew.gd")
const STEP := 1.5
const NEAR0 := -15.0                   # the fine net reaches this far outside the map
const TILE := 52.0
const SNOW := 40                       # surface kinds only this place's materials know (place_avalanche_look.gd)
const FULL := 0.985

var tiles := {}                        # Vector2i -> Geo: the snow you can stand on, in squares
var _xs := PackedFloat32Array()
var _ys := PackedFloat32Array()
var _hs := PackedFloat32Array()
var _pack := PackedFloat32Array()      # how trodden the snow is
var _ice := PackedFloat32Array()
var _bare := PackedFloat32Array()      # how much rock the wind has left showing
var _skip := PackedByteArray()
var _bin_x := PackedInt32Array()       # quarter metres -> the line before it
var _bin_y := PackedInt32Array()
var _ridge: Dictionary = {}
var _noise2: FastNoiseLite
var _cliff: Array = [174.4, 86.0, 152.0]


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	_noise2 = FastNoiseLite.new()
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise2.seed = 21
	_noise2.frequency = 0.0035
	_noise2.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise2.fractal_octaves = 5
	noise.frequency = 1.0 / 17.0
	_cliff = _land.get("cliff", _cliff)
	for s: Dictionary in p.get("lanes", []):
		var e := s.duplicate()
		e["pts"] = _curved(s["pts"]) if not s.get("steps", false) else s["pts"]
		if s.get("steps", false):
			e["surface"] = "treads"
		_footpath(e)
		paths[-1]["pack"] = float(s.get("pack", 0.8))
		paths[-1]["soft"] = float(s.get("soft", 4.0))
	_ridge = _track({"name": "", "pts": _curved(p["ridge"]), "w": float(p.get("ridge_w", 6.0))})
	paths.append(_ridge)
	_ridge["name"] = "the ridge path"
	_ridge["steps"] = false
	_ridge["solid"] = "snow"
	_ridge["pack"] = 0.45
	_ridge["soft"] = 3.6
	_ridge["bare"] = 0.35


## A line through all the points without corners.
static func _curved(pts: Array) -> Array:
	var out := []
	var n := pts.size()
	var v := func(k: int) -> Vector3:
		var e: Array = pts[clampi(k, 0, n - 1)]
		return Vector3(e[0], e[1], e[2])
	for k in n - 1:
		var a: Vector3 = v.call(k)
		var b: Vector3 = v.call(k + 1)
		var m := maxi(1, roundi(a.distance_to(b) / 3.0))
		for q in m:
			var t := float(q) / m
			var c := a.cubic_interpolate(b, v.call(k - 1), v.call(k + 2), t)
			out.append([c.x, c.y, lerpf(a.z, b.z, t)])
	out.append(pts[-1])
	return out


# ================================================================ the shape of the mountain
static func ease_along(p: Array, x: float) -> float:
	if x <= float(p[0][0]):
		return float(p[0][1])
	for k in range(1, p.size()):
		if x <= float(p[k][0]):
			return lerpf(float(p[k - 1][1]), float(p[k][1]), smooth(float(p[k - 1][0]), float(p[k][0]), x))
	return float(p[-1][1])


## How far north the terraces lie at x.
func bend(x: float) -> float:
	return ease_along(_land["bend"], x)


static func smax(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (a - b) / k, 0.0, 1.0)
	return lerpf(b, a, h) + k * h * (1.0 - h)


func raw(x: float, y: float) -> float:
	var v := y - bend(x) * (1.0 - smooth(111.0, 126.0, y))
	var pr: Array = _land["profile"]
	var h := (along(pr, v - 1.3) + along(pr, v) * 2.0 + along(pr, v + 1.3)) * 0.25
	var far := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	var n := noise.get_noise_2d(x, y)
	if y < 18.0 and y > -40.0:                                     # the edge of the drop isn't drawn with a ruler
		h += minf(noise.get_noise_2d(x * 0.8, 7.0) * 5.0, 0.0) * smooth(17.0, 8.0, y)
	var lone := y - float(_cliff[0])
	if lone > -16.0:                                               # the mountain itself, behind a cliff
		var m := along(_land["massif"], y - maxf(76.0 - x, 0.0) * 0.55 + (n * 9.0 + _noise2.get_noise_2d(x * 2.0, y * 2.0) * 16.0) * smooth(252.0, 285.0, y))
		if x < 84.0:
			var t := 84.0 - x
			m += minf(t * t / (t + 5.0) * 1.15, 30.0) * smooth(178.0, 200.0, y) + minf(t * 0.2, 8.0)
		m += n * 1.6 * (1.0 - smooth(203.0, 208.0, y))
		var off := maxf(maxf(float(_cliff[1]) - x, x - float(_cliff[2])), 0.0)
		var w := minf(0.5 + off * 0.45, 15.0)
		h = lerpf(h, m, smooth(-w, w, lone))
	if x < 42.0:                                                   # the forest slope in the west
		h += 72.0 * (1.0 - exp(-pow((42.0 - x) / 80.0, 1.45))) + noise.get_noise_2d(x * 0.4, y * 0.4 + 50.0) * minf((42.0 - x) * 0.30, 16.0)
	var over := x - along(_land["east"], y)
	if over > 0.0:
		h -= over * over / (over + 6.0) * 0.86 + noise.get_noise_2d(x * 0.55, y * 0.55 + 80.0) * minf(over * 0.42, 15.0)
	if x > 118.0 and y > 40.0 and y < 236.0:                       # the ridge that comes down from the plateau
		var c := on_path(_ridge, Vector2(x, y))
		var q := path_at(_ridge, c.z)
		var d := path_at(_ridge, minf(c.z + 1.0, float(_ridge["len"]))) - path_at(_ridge, maxf(c.z - 1.0, 0.0))
		var east := (Vector2(x, y) - q).dot(Vector2(-d.y, d.x)) > 0.0
		var wide := maxf(0.0, c.x - float(_ridge["w"]) * 0.5 - 0.3)
		h = smax(h, c.y - wide * (1.22 if east else 0.80) + n * minf(wide * 0.12, 1.2), 1.4)
	h += n * (0.32 + 0.9 * smooth(0.0, 40.0, far))
	var deep := -139.0
	if far > 0.0:                                                  # other valleys, other slopes; the lake is in the south
		var up := smooth(-160.0, 200.0, y) * smooth(40.0, 420.0, far)
		deep = lerpf(-139.0, -96.0, up)
		h += _noise2.get_noise_2d(x, y) * minf(far, 700.0) * 0.12 * smooth(0.0, 120.0, far) * lerpf(0.35, 1.0, up)
	return maxf(h, deep + 3.0 * n + (absf(_noise2.get_noise_2d(y, x)) * 46.0 * smooth(60.0, 500.0, far) * smooth(-160.0, 200.0, y) if far > 60.0 else 0.0))


# ================================================================ the net
func nature(x: float, y: float) -> float:
	if _hs.is_empty():
		_make_net()
	var qx := int((x - NEAR0) * 4.0)
	var qy := int((y - NEAR0) * 4.0)
	if x < NEAR0 or y < NEAR0 or qx >= _bin_x.size() or qy >= _bin_y.size():
		return raw(x, y)
	var i := _bin_x[qx]
	while _xs[i + 1] < x:
		i += 1
	var j := _bin_y[qy]
	while _ys[j + 1] < y:
		j += 1
	var u := (x - _xs[i]) / (_xs[i + 1] - _xs[i])
	var v := (y - _ys[j]) / (_ys[j + 1] - _ys[j])
	var nx := _xs.size()
	var k := j * nx + i
	if u + v >= 1.0:
		var b := _hs[k + nx + 1]
		return b + (1.0 - u) * (_hs[k + nx] - b) + (1.0 - v) * (_hs[k + 1] - b)
	var d := _hs[k]
	return d + u * (_hs[k + 1] - d) + v * (_hs[k + nx] - d)


## Lines every 1.5 m, moved a little so that some run exactly along the walls of the houses.
func _net_lines(size: float, fixed: Array) -> PackedFloat32Array:
	var out := []
	var must := _lines(fixed, NEAR0 + 0.5, size - NEAR0 - 0.5)
	var a := NEAR0
	var end := size - NEAR0
	var k := 0
	while a < end - 0.001:
		var b := must[k] if k < must.size() else end
		var n := maxi(1, roundi((b - a) / STEP))
		for q in n:
			out.append(a + (b - a) * q / n)
		a = b
		k += 1
	out.append(end)
	var o := 0.0
	var step := STEP
	var reach := float(_land.get("reach", 800.0))
	while o < reach:
		step = minf(step * 1.4, 42.0)
		o += step
		out.append_array([NEAR0 - o, end + o])
	return _lines(out, -99999.0, 99999.0)


func _bins(lines: PackedFloat32Array, size: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var i := 0
	for q in int((size - NEAR0 * 2.0) * 4.0):
		var v := NEAR0 + q * 0.25
		while i < lines.size() - 2 and lines[i + 1] <= v:
			i += 1
		out.append(i)
	return out


func _make_net() -> void:
	var fx := []
	var fy := [float(_cliff[0]) - 0.65, float(_cliff[0]) + 0.6]
	for r: Array in houses + (plan.get("holes", []) as Array):
		fx.append_array([float(r[0]), float(r[2])])
		fy.append_array([float(r[1]), float(r[3])])
	fx.append_array([float(_cliff[1]), float(_cliff[2])])
	_xs = _net_lines(half.x * 2.0, fx)
	_ys = _net_lines(half.y * 2.0, fy)
	_bin_x = _bins(_xs, half.x * 2.0)
	_bin_y = _bins(_ys, half.y * 2.0)
	var nx := _xs.size()
	var ny := _ys.size()
	var rows := []                                                # every row is worked out by itself, on all the threads there are
	rows.resize(ny)
	var job := Crew.start(func(j: int) -> void:
		var row := PackedFloat32Array()
		row.resize(nx)
		for i in nx:
			row[i] = raw(_xs[i], _ys[j])
		rows[j] = row, ny, "the mountain")
	WorkerThreadPool.wait_for_group_task_completion(job)
	var hs := PackedFloat32Array()
	for r: PackedFloat32Array in rows:
		hs.append_array(r)
	_hs = hs
	_pack.resize(nx * ny)
	_ice.resize(nx * ny)
	_bare.resize(nx * ny)
	_skip.resize(nx * ny)
	for p: Dictionary in paths:
		_press(p)
	for a: Dictionary in plan.get("yards", []):
		_level_off(a)
	for a: Array in plan.get("pads", []):                         # in front of doors: [x, y, w, d, h]
		_level_off({"rect": [a[0], a[1], a[2], a[3]], "h": a[4], "soft": 1.6, "pack": 0.55})
	for e: Array in plan.get("ice", []):
		_each(float(e[0]) - float(e[2]), float(e[1]) - float(e[2]), float(e[0]) + float(e[2]), float(e[1]) + float(e[2]), func(k: int, x: float, y: float) -> void:
			_ice[k] = maxf(_ice[k], 1.0 - smooth(float(e[2]) * 0.55, float(e[2]), Vector2(x - float(e[0]), y - float(e[1])).length())))
	for r: Array in houses + (plan.get("holes", []) as Array):
		_no_ground(r[0], r[1], r[2], r[3])
	_no_ground(_cliff[1], _ys[_line(_ys, float(_cliff[0]) - 0.65)], _cliff[2], _ys[_line(_ys, float(_cliff[0]) + 0.6)])


static func _line(l: PackedFloat32Array, v: float) -> int:
	var best := 0
	for k in l.size():
		if absf(l[k] - v) < absf(l[best] - v):
			best = k
	return best


func _each(x0: float, y0: float, x1: float, y1: float, f: Callable) -> void:
	var i0 := _xs.bsearch(x0)
	var i1 := _xs.bsearch(x1, false)
	var j0 := _ys.bsearch(y0)
	var j1 := _ys.bsearch(y1, false)
	for j in range(j0, j1):
		for i in range(i0, i1):
			f.call(j * _xs.size() + i, _xs[i], _ys[j])


func _press(p: Dictionary) -> void:
	var hw := float(p["w"]) * 0.5
	var soft: float = p.get("soft", 4.0)
	var pack: float = p.get("pack", 0.8)
	var bare: float = p.get("bare", 0.0)
	var lo := Vector2(1.0e9, 1.0e9)
	var hi := -lo
	for q: Vector2 in p["pts"]:
		lo = lo.min(q)
		hi = hi.max(q)
	var g := hw + soft + 1.0
	var steps: bool = p.get("steps", false)
	_each(lo.x - g, lo.y - g, hi.x + g, hi.y + g, func(k: int, x: float, y: float) -> void:
		var c := on_path(p, Vector2(x, y))
		if c.x > hw + soft:
			return
		_hs[k] = lerpf(c.y - (0.06 if steps else 0.0), _hs[k], smooth(hw + 0.4, hw + soft, c.x))
		_pack[k] = maxf(_pack[k], pack * (1.0 - smooth(hw - 0.5, hw + 1.3, c.x)))
		_bare[k] = maxf(_bare[k], bare * (1.0 - smooth(hw, hw + 4.0, c.x))))


func _level_off(a: Dictionary) -> void:
	var r: Array = a["rect"]
	var x0 := float(r[0])
	var y0 := float(r[1])
	var x1 := x0 + float(r[2])
	var y1 := y0 + float(r[3])
	var soft := float(a.get("soft", 3.0))
	var hard := str(a.get("hard", ""))
	var dig := float(a.get("dig", 0.0))
	var hh := float(a.get("h", 0.0))
	var pack := float(a.get("pack", 0.0))
	var bare := float(a.get("bare", 0.0))
	_each(x0 - (0.01 if "w" in hard else soft), y0 - (0.01 if "s" in hard else soft), x1 + (0.01 if "e" in hard else soft), y1 + (0.01 if "n" in hard else soft), func(k: int, x: float, y: float) -> void:
		var d := Vector2(maxf(maxf(x0 - x, x - x1), 0.0), maxf(maxf(y0 - y, y - y1), 0.0)).length()
		var s := smooth(0.0, soft, d)
		if dig > 0.0:
			_hs[k] -= dig * (1.0 - s)
		else:
			_hs[k] = lerpf(hh, _hs[k], s)
		_pack[k] = maxf(_pack[k], pack * (1.0 - s))
		_bare[k] = maxf(_bare[k], bare * (1.0 - s)))


func _no_ground(x0: float, y0: float, x1: float, y1: float) -> void:
	var nx := _xs.size()
	for j in range(_ys.bsearch(y0 - 0.01), _ys.bsearch(y1 - 0.01)):
		for i in range(_xs.bsearch(x0 - 0.01), _xs.bsearch(x1 - 0.01)):
			_skip[j * nx + i] = 1


# ================================================================ drawing it
func build_town(_geo: Kit.Geo, _sol: Kit.Sol) -> void:
	pass


func build_nature(geo: Kit.Geo, sol: Kit.Sol) -> void:
	var nx := _xs.size()
	var ny := _ys.size()
	var ns := PackedVector3Array()
	ns.resize(nx * ny)
	for j in ny:
		var j0 := maxi(j - 1, 0)
		var j1 := mini(j + 1, ny - 1)
		for i in nx:
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, nx - 1)
			var sx := (_hs[j * nx + i1] - _hs[j * nx + i0]) / (_xs[i1] - _xs[i0])
			var sy := (_hs[j1 * nx + i] - _hs[j0 * nx + i]) / (_ys[j1] - _ys[j0])
			ns[j * nx + i] = Vector3(-sx, 1.0, sy).normalized()
	var used := {}                                                # tile -> {corner -> its number in that tile's mesh}
	var soft := PackedVector3Array()                             # solid ground: snow, and rock where it's too steep for snow
	var hard := PackedVector3Array()
	for j in ny - 1:
		var ym := (_ys[j] + _ys[j + 1]) * 0.5
		var ty := floori(ym / TILE)
		for i in nx - 1:
			var k := j * nx + i
			if _skip[k]:
				continue
			var xm := (_xs[i] + _xs[i + 1]) * 0.5
			var inside := xm > NEAR0 and xm < half.x * 2.0 - NEAR0 and ym > NEAR0 and ym < half.y * 2.0 - NEAR0
			var key := Vector2i(floori(xm / TILE), ty) if inside else Vector2i(9999, 0)
			var m: Kit.Geo = geo
			if inside:
				if not tiles.has(key):
					tiles[key] = Kit.Geo.new()
				m = tiles[key]
			if not used.has(key):
				used[key] = {}
			var mine: Dictionary = used[key]
			var c := PackedInt32Array()
			for q: int in [k + nx, k + nx + 1, k + 1, k]:
				var at: int = mine.get(q, -1)
				if at < 0:
					at = m.v.size()
					mine[q] = at
					m.v.append(W(_xs[q % nx], _ys[q / nx], _hs[q]))
					m.n.append(ns[q])
					m.c.append(Color(_pack[q], _ice[q], _bare[q], SNOW / 255.0))
					m.t.append(Vector2(1.0, 0.0))
				c.append(at)
			m.i.append_array(PackedInt32Array([c[0], c[1], c[2], c[0], c[2], c[3]]))
			if xm > -10.0 and xm < half.x * 2.0 + 10.0 and ym > -10.0 and ym < half.y * 2.0 + 10.0:
				var f := PackedVector3Array([m.v[c[0]], m.v[c[1]], m.v[c[2]], m.v[c[0]], m.v[c[2]], m.v[c[3]]])
				if ns[k].y > 0.72 or ns[k + nx + 1].y > 0.72:
					soft.append_array(f)
				else:
					hard.append_array(f)
	sol.add_faces("snow", soft)
	sol.add_faces("stone", hard)


## Only the stairs need drawing: the lanes are pressed into the snow itself.
func build_paths(geo: Kit.Geo) -> void:
	for p: Dictionary in paths:
		if not p.get("steps", false):
			continue
		var n := maxi(1, roundi(float(p["len"]) / 3.0))
		var hw := float(p["w"]) * 0.5
		var last := []
		for k in n + 1:
			var s := float(p["len"]) * k / n
			var c := path_at(p, s)
			var d := (path_at(p, minf(s + 0.4, float(p["len"]))) - path_at(p, maxf(s - 0.4, 0.0))).normalized()
			var side := Vector2(-d.y, d.x) * hw
			var hh := path_h(p, s) + 0.02
			var now := [W(c.x + side.x, c.y + side.y, hh), W(c.x - side.x, c.y - side.y, hh)]
			if last:
				if absf((now[0] as Vector3).y - (last[0] as Vector3).y) > 0.05:
					draw_steps(geo, now[0], now[1], last[1], last[0], p["col"], 0.165, p["lip"])
				else:
					geo.face(last[0], now[0], now[1], last[1], p["col"], Vector3.UP)
			last = now


# ================================================================ names
func place_at(x: float, y: float) -> String:
	for a: Dictionary in plan.get("yards", []):
		var r: Array = a["rect"]
		if a.has("name") and x >= r[0] and x <= float(r[0]) + float(r[2]) and y >= r[1] and y <= float(r[1]) + float(r[3]):
			return a["name"]
	return super.place_at(x, y)
