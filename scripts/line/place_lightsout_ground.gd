extends "res://scripts/line/site_ground.gd"
## The ground of level 12: a frozen fjord (height 0) round a flat piece of shore (LAND high) under mountains, all one skin of snow. Its
## shape comes from design/lightsout.json:
##   "land": {"north": [[x, y], ...] and "west": [[y, x], ...]  where the shore is, "reach": how far it goes on}
##   "lanes": [{"name", "w", "pack": 0..1, "pts": [[x, y], ...], "banks": true}]     trodden ways (they change nothing but the look)
##   "yards": [{"name", "kind", "rect": [x, y, w, d], "h", "soft": metres, "pack"}]   level places
##   "holes": [[x0, y0, x1, y1], ...]   no ground is drawn there     "ice_hole": [x, y, r]   open water (its rim: the props)
## Every house gets level snow round it by itself. ground() also knows the floors of the houses (they stand on stilts: whoever walks
## by ground_at(), like the bear, walks on them and not under them), the covered ways between them and the steps at their doors.
## Heights are worked out once, on a net of lines that also runs along every house wall (the same way as Avalanche Station's), so
## what people stand on, what is drawn and what ground_at() says are the same to the millimetre.

const Crew := preload("res://scripts/crew.gd")
const LAND := 2.4
const DEEP := -7.0
const STEP := 1.5
const NEAR0 := -15.0                   # the fine net reaches this far outside the map
const TILE := 52.0
const SNOW := 40                       # a surface kind only the snow's materials know (place_avalanche_look.gd)

var tiles := {}                        # Vector2i -> Geo: the snow near the map, in squares
var _xs := PackedFloat32Array()
var _ys := PackedFloat32Array()
var _hs := PackedFloat32Array()
var _pack := PackedFloat32Array()      # how trodden the snow is
var _icy := PackedFloat32Array()       # bare blue ice
var _skip := PackedByteArray()
var _bin_x := PackedInt32Array()       # quarter metres -> the line before it
var _bin_y := PackedInt32Array()
var _noise2: FastNoiseLite
var _floors: Array = []                # [x0, y0, x1, y1, height]: houses and covered ways
var _near_floor := {}
var _hole := Vector3(-999, -999, 0)


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	noise.frequency = 1.0 / 19.0
	_noise2 = FastNoiseLite.new()
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise2.seed = 33
	_noise2.frequency = 0.0042
	_noise2.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise2.fractal_octaves = 4
	for s: Dictionary in p.get("lanes", []):
		var t := _track(s)
		t.merge({"steps": false, "col": Color.WHITE, "lip": Color.WHITE, "solid": "snow", "pack": float(s.get("pack", 0.8)), "banks": s.get("banks", false)})
		paths.append(t)
	for b: Array in p["buildings"]:
		_floor(float(b[1]), float(b[2]), float(b[1]) + float(b[3]), float(b[2]) + float(b[4]), float((b[7] as Dictionary)["z0"]))
	for w: Array in p.get("halls", []):
		_floor(w[0], w[1], w[2], w[3], w[4])
	var e: Array = p["ice_hole"]
	_hole = Vector3(e[0], e[1], e[2])


func _floor(x0: float, y0: float, x1: float, y1: float, h: float) -> void:
	_floors.append([x0, y0, x1, y1, h])
	_note(_near_floor, _floors[-1], _floors.size() - 1)


# ================================================================ the shape of the land
## Metres from the shore: more than 0 on land, less out on the ice.
func inland(x: float, y: float) -> float:
	var a := along(_land["north"], x) - y
	var b := x - along(_land["west"], y)
	var h := clampf(0.5 + 0.5 * (b - a) / 16.0, 0.0, 1.0)
	return lerpf(b, a, h) - 16.0 * h * (1.0 - h)


func raw(x: float, y: float) -> float:
	var n := noise.get_noise_2d(x, y)
	var d := inland(x, y) + noise.get_noise_2d(x * 0.6 + 200.0, y * 0.6) * 4.0
	var h := LAND * smooth(0.0, 15.0, d) + n * lerpf(0.05, 0.16, smooth(2.0, 14.0, d))
	var south := maxf(13.0 - y, 0.0)                               # the mountains behind the base
	var east := maxf(x - 229.0, 0.0) * (1.0 - smooth(125.0, 180.0, y))
	var up := sqrt(south * south + east * east)
	if up > 0.0:
		var r := _noise2.get_noise_2d(x, y)
		h += (up * up / (up + 40.0) * 0.56 + r * minf(up * 0.26, 52.0) + n * minf(up * 0.08, 2.5)) * smooth(0.0, 150.0, d)
	if d < 2.0:                                                    # further out there's open water
		var wild := noise.get_noise_2d(x * 1.7, y * 1.7 + 90.0) * 6.0
		var out := maxf(y - 247.0 - wild, -8.0 - x - wild)
		h = lerpf(h, DEEP, smooth(0.0, 1.4, out))
	return h


# ================================================================ heights
func ground(x: float, y: float) -> float:
	if absf(x - _hole.x) < _hole.z and Vector2(x - _hole.x, y - _hole.y).length() < _hole.z:
		return DEEP
	var rg := region(x, y)
	if rg >= PORCH:
		return porch_height(rg - PORCH, x, y)
	for k: int in _near_floor.get(Vector2i(floori(x / CELL), floori(y / CELL)), PackedInt32Array()):
		var r: Array = _floors[k]
		if x > float(r[0]) and x < float(r[2]) and y > float(r[1]) and y < float(r[3]):
			return r[4]
	return nature(x, y)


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


# ================================================================ the net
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
		step = minf(step * 1.35, 30.0)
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
	var fy := []
	var free: Array = houses + (plan.get("holes", []) as Array)
	for r: Array in free:
		fx.append_array([float(r[0]), float(r[2])])
		fy.append_array([float(r[1]), float(r[3])])
	_xs = _net_lines(half.x * 2.0, fx)
	_ys = _net_lines(half.y * 2.0, fy)
	_bin_x = _bins(_xs, half.x * 2.0)
	_bin_y = _bins(_ys, half.y * 2.0)
	var nx := _xs.size()
	var ny := _ys.size()
	var rows := []                                                # every row is worked out by itself, on all the cores there are
	rows.resize(ny)
	var job := Crew.start(func(j: int) -> void:
		var row := PackedFloat32Array()
		row.resize(nx)
		for i in nx:
			row[i] = raw(_xs[i], _ys[j])
		rows[j] = row, ny, "the fjord")
	WorkerThreadPool.wait_for_group_task_completion(job)
	var hs := PackedFloat32Array()
	for r: PackedFloat32Array in rows:
		hs.append_array(r)
	_hs = hs
	_pack.resize(nx * ny)
	_icy.resize(nx * ny)
	_skip.resize(nx * ny)
	for j in ny:
		for i in nx:
			var d := inland(_xs[i], _ys[j])
			if d < 0.0 and _hs[j * nx + i] > -1.0:                 # the wind has swept the ice bare here and there
				_icy[j * nx + i] = smooth(0.02, 0.34, noise.get_noise_2d(_xs[i] * 0.55 + 70.0, _ys[j] * 0.55)) * 0.85 * smooth(0.0, 7.0, -d)
	for p: Dictionary in paths:
		_press(p)
	for f: Array in _floors:                                      # level snow round every house: doorsteps and corners fit
		var on_ice := inland((float(f[0]) + float(f[2])) * 0.5, (float(f[1]) + float(f[3])) * 0.5) < 0.0
		_level_off({"rect": [float(f[0]) - 2.3, float(f[1]) - 2.3, float(f[2]) - float(f[0]) + 4.6, float(f[3]) - float(f[1]) + 4.6], "h": 0.0 if on_ice else LAND, "soft": 3.0, "pack": 0.45})
	for a: Dictionary in plan.get("yards", []):
		_level_off(a)
	for r: Array in free:
		_no_ground(r[0], r[1], r[2], r[3])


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
	var pack := float(p["pack"])
	var lo := Vector2(1.0e9, 1.0e9)
	var hi := -lo
	for q: Vector2 in p["pts"]:
		lo = lo.min(q)
		hi = hi.max(q)
	var g := hw + 1.6
	_each(lo.x - g, lo.y - g, hi.x + g, hi.y + g, func(k: int, x: float, y: float) -> void:
		var c := on_path(p, Vector2(x, y))
		_pack[k] = maxf(_pack[k], pack * (1.0 - smooth(hw - 0.6, hw + 1.4, c.x))))


func _level_off(a: Dictionary) -> void:
	var r: Array = a["rect"]
	var x0 := float(r[0])
	var y0 := float(r[1])
	var x1 := x0 + float(r[2])
	var y1 := y0 + float(r[3])
	var soft := float(a.get("soft", 3.0))
	var hh := float(a.get("h", LAND))
	var pack := float(a.get("pack", 0.0))
	_each(x0 - soft, y0 - soft, x1 + soft, y1 + soft, func(k: int, x: float, y: float) -> void:
		var d := Vector2(maxf(maxf(x0 - x, x - x1), 0.0), maxf(maxf(y0 - y, y - y1), 0.0)).length()
		var s := smooth(0.0, soft, d)
		_hs[k] = lerpf(hh, _hs[k], s)
		_pack[k] = maxf(_pack[k], pack * (1.0 - s)))


func _no_ground(x0: float, y0: float, x1: float, y1: float) -> void:
	var nx := _xs.size()
	for j in range(_ys.bsearch(y0 - 0.01), _ys.bsearch(y1 - 0.01)):
		for i in range(_xs.bsearch(x0 - 0.01), _xs.bsearch(x1 - 0.01)):
			_skip[j * nx + i] = 1


# ================================================================ drawing it
func build_town(_geo: Kit.Geo, _sol: Kit.Sol) -> void:
	pass


func build_paths(_geo: Kit.Geo) -> void:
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
	var soft := PackedVector3Array()
	var hard := PackedVector3Array()
	for j in ny - 1:
		var ym := (_ys[j] + _ys[j + 1]) * 0.5
		var ty := floori(ym / TILE)
		for i in nx - 1:
			var k := j * nx + i
			if _skip[k] or maxf(maxf(_hs[k], _hs[k + 1]), maxf(_hs[k + nx], _hs[k + nx + 1])) < DEEP + 0.5:      # (nobody sees the bottom of the sea)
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
					m.c.append(Color(_pack[q], _icy[q], 0.0, SNOW / 255.0))
					m.t.append(Vector2(1.0, 0.0))
				c.append(at)
			m.i.append_array(PackedInt32Array([c[0], c[1], c[2], c[0], c[2], c[3]]))
			if xm > -10.0 and xm < half.x * 2.0 + 10.0 and ym > -10.0 and ym < half.y * 2.0 + 10.0:
				var f := PackedVector3Array([m.v[c[0]], m.v[c[1]], m.v[c[2]], m.v[c[0]], m.v[c[2]], m.v[c[3]]])
				if ns[k].y > 0.72 or ns[k + nx + 1].y > 0.72:
					soft.append_array(f)
				else:
					hard.append_array(f)
	if not soft.is_empty():
		sol.add_faces("snow", soft)
	if not hard.is_empty():
		sol.add_faces("stone", hard)


# ================================================================ names
func place_at(x: float, y: float) -> String:
	for a: Dictionary in plan.get("yards", []):
		var r: Array = a["rect"]
		if a.has("name") and x >= float(r[0]) and x <= float(r[0]) + float(r[2]) and y >= float(r[1]) and y <= float(r[1]) + float(r[3]):
			return a["name"]
	return super.place_at(x, y)
