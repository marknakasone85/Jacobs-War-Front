extends "res://scripts/line/site_ground.gd"
## Scorn's island (level 13): a black volcano in the sea, and on a spur of it the hill with the fortress. The fortress's terraces are
## ordinary "areas" of site_ground.gd; the open country round them is worked out here, from the plan's "island":
##   "pad": [x, y, w, d]              the landing pad: the hill falls away from it on all sides
##   "hill": [[d, h], ...]            how high the rock is, d metres away from the pad
##   "coast": [[x, y], ...]           the shore, all the way round (black cliffs); "beach": [x0, x1, y the water's edge lies at, slope, top]
##   "volcano": [x, y, radius, height]   "front": y of the old lava flow's edge, a wall of rock 13 m high right across the island
##   "heads": [[x, y, r, h], ...]     rocks at both ends of the beach      "flats": [[x, y, w, d, h], ...]   level ground on the beach
##   "road": [[s, h], ...]            how high a road is, s metres before the pad
##   "roads": [{"name", "pts": [[x, y], ...]}, ...]   the five roads up the mountain: each comes out of a tunnel (the first DOOR metres)
##                                    and ends at the pad
## and "lamps" (place_fortress_props.gd draws them): their light is worked out once and painted onto the ground and the walls.
##
## Heights are worked out once, on a grid of 2 m (wider outside the map); ground() reads them off exactly as the triangles lie.

const Stone := preload("res://scripts/line/place_fortress_look.gd")
const Crew := preload("res://scripts/crew.gd")

const STEP := 2.0
const GX0 := -20.0
const GY0 := -20.0
const GX1 := 340.0
const GY1 := 300.0
const TILE := 64.0
const HALF := 4.0                 # half a road's width
const FREE := 4.5                 # this far beside its middle people can go
const DOOR := 9.0                 # the tunnels' doors: metres from where a road begins
const DEEP := -7.0

## The light of the lamps, for whatever is drawn (Kit.Geo.lit).
class Lamps:
	var cells := {}

	func add(p: Vector3, power: float, reach: float) -> void:
		for gx in range(floori((p.x - reach) / 8.0), floori((p.x + reach) / 8.0) + 1):
			for gz in range(floori((p.z - reach) / 8.0), floori((p.z + reach) / 8.0) + 1):
				var key := Vector2i(gx, gz)
				if not cells.has(key):
					cells[key] = []
				(cells[key] as Array).append([p, power, reach])

	func at(p: Vector3) -> float:
		var w := 0.0
		var key := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
		if not cells.has(key):
			return 0.0
		for e: Array in cells[key]:
			var o: Vector3 = e[0]
			var r: float = e[2]
			var d2 := p.distance_squared_to(o)
			if d2 < r * r:
				var k := 1.0 - d2 / (r * r)
				w += float(e[1]) * k * k / (1.0 + d2 * 0.05)
		return minf(w, 1.8)

	## The same on a wall that looks along n: what's behind it gives it no light.
	func on(p: Vector3, n: Vector3) -> float:
		var w := 0.0
		var key := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
		if not cells.has(key):
			return 0.0
		for e: Array in cells[key]:
			var to := (e[0] as Vector3) - p
			var r: float = e[2]
			var d2 := to.length_squared()
			if d2 < r * r:
				var k := 1.0 - d2 / (r * r)
				var face := clampf(0.30 + 0.85 * n.dot(to) / maxf(sqrt(d2), 0.05), 0.0, 1.0)
				w += float(e[1]) * k * k * face / (1.0 + d2 * 0.05)
		return minf(w, 1.8)

	func light_at(p: Vector3) -> Vector2:
		return Vector2(1.0, at(p))


var lamps := Lamps.new()
var roads: Array = []             # {name, pts: PackedVector2Array, hs, at: PackedFloat32Array, len, box: Rect2}
var tiles := {}                   # square -> Geo: the land inside the map
var far := Kit.Geo.new()          # and outside it
var walk := Kit.Sol.new()         # the ground people can get to, for the walking map
var _isle: Dictionary = {}
var _pad := Rect2()
var _shore := PackedVector2Array()
var _beach: Array = []
var _hill: Array = []
var _vol: Array = []
var _front := 280.0
var _bumps: FastNoiseLite
var _xs := PackedFloat32Array()
var _ys := PackedFloat32Array()
var _i0 := 0                      # where the even part of the grid begins
var _j0 := 0
var _ni := 0
var _nj := 0
var _rows: Array = []
var _hs := PackedFloat32Array()


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	_isle = p["island"]
	var r: Array = _isle["pad"]
	_pad = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	_hill = _isle["hill"]
	_vol = _isle["volcano"]
	_beach = _isle["beach"]
	_front = float(_isle["front"])
	for q: Array in _isle["coast"]:
		_shore.append(Vector2(float(q[0]), float(q[1])))
	_bumps = FastNoiseLite.new()
	_bumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bumps.seed = 1313
	_bumps.frequency = 1.0 / 23.0
	_bumps.fractal_octaves = 3
	_bumps.fractal_gain = 0.45
	for e: Dictionary in _isle["roads"]:
		_read_road(e)
	_grid()
	_rows.resize(_ys.size())
	Crew.all(_row, _ys.size(), "the island")
	for a: PackedFloat32Array in _rows:
		_hs.append_array(a)
	_rows.clear()
	for e: Array in p.get("lamps", []):                         # [kind, x, y, degrees, how high, how bright, how far]
		if str(e[0]) == "red":
			continue
		var h := ground(float(e[1]), float(e[2])) + float(e[4])
		lamps.add(W(float(e[1]), float(e[2]), h), float(e[5]), float(e[6]))


func _read_road(e: Dictionary) -> void:
	var pts := PackedVector2Array()
	var at := PackedFloat32Array()
	var hs := PackedFloat32Array()
	var ln := 0.0
	for q: Array in e["pts"]:
		var v := Vector2(float(q[0]), float(q[1]))
		if pts.size() > 0:
			ln += v.distance_to(pts[-1])
		pts.append(v)
		at.append(ln)
	# in short pieces, so the height between two points follows the profile too
	var fine := PackedVector2Array()
	var fat := PackedFloat32Array()
	for k in range(1, pts.size()):
		var n := maxi(1, roundi((at[k] - at[k - 1]) / 6.0))
		for q in n:
			fine.append(pts[k - 1].lerp(pts[k], float(q) / n))
			fat.append(lerpf(at[k - 1], at[k], float(q) / n))
	fine.append(pts[-1])
	fat.append(ln)
	var low := along(_isle["road"], ln - DOOR)
	var box := Rect2(fine[0], Vector2.ZERO)
	for k in fine.size():
		hs.append(minf(along(_isle["road"], ln - fat[k]), 1.0e6) if fat[k] > DOOR else low)
		box = box.expand(fine[k])
	roads.append({"name": str(e["name"]), "pts": fine, "hs": hs, "at": fat, "len": ln, "box": box.grow(12.0), "w": HALF * 2.0})


## Colours and walls by name: this place has kinds of its own (place_fortress_look.gd).
func surface(nm: String) -> Array:
	var s: Array = _own_surfaces.get(nm, [])
	if not s.is_empty() and Stone.KINDS.has(str(s[3])):
		return [Color(float(s[0]), float(s[1]), float(s[2]), float(Stone.KINDS[str(s[3])]) / 255.0), str(s[4])]
	return super.surface(nm)


# ================================================================ heights
## [how far from the road's middle, its height there, metres from where it begins, which side: -1 / 1]
func on_road(r: Dictionary, q: Vector2) -> Array:
	var pts: PackedVector2Array = r["pts"]
	var hs: PackedFloat32Array = r["hs"]
	var at: PackedFloat32Array = r["at"]
	var best := 1.0e9
	var bk := 1
	var bt := 0.0
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var ab := pts[k] - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := (a + ab * t).distance_squared_to(q)
		if d < best:
			best = d
			bk = k
			bt = t
	var dir := pts[bk] - pts[bk - 1]
	return [sqrt(best), lerpf(hs[bk - 1], hs[bk], bt), lerpf(at[bk - 1], at[bk], bt), 1.0 if dir.cross(q - pts[bk - 1]) > 0.0 else -1.0]


## The road nearest to a spot and on_road() for it: [index, distance, height, s, side], [] when none is near.
func nearest_road(q: Vector2, reach: float = 12.0) -> Array:
	var out := []
	var best := reach
	for k in roads.size():
		var r: Dictionary = roads[k]
		if not (r["box"] as Rect2).has_point(q):
			continue
		var e := on_road(r, q)
		if float(e[0]) < best:
			best = float(e[0])
			out = [k, e[0], e[1], e[2], e[3]]
	return out


## A spot s metres along road k: its place in the plan, and the way it goes there.
func road_at(k: int, s: float) -> Array:
	var r: Dictionary = roads[k]
	var pts: PackedVector2Array = r["pts"]
	var at: PackedFloat32Array = r["at"]
	var hs: PackedFloat32Array = r["hs"]
	for q in range(1, pts.size()):
		if s <= at[q] or q == pts.size() - 1:
			var t := clampf((s - at[q - 1]) / maxf(at[q] - at[q - 1], 0.001), 0.0, 1.0)
			return [pts[q - 1].lerp(pts[q], t), (pts[q] - pts[q - 1]).normalized(), lerpf(hs[q - 1], hs[q], t)]
	return [pts[0], Vector2(0, 1), hs[0]]


## The edge of the old lava flow: where the wall of rock across the north begins.
func front_y(x: float) -> float:
	return _front + 4.0 * sin(x * 0.045) + 2.5 * sin(x * 0.11 + 1.0)


func raw(x: float, y: float) -> float:
	var q := Vector2(x, y)
	var dx := maxf(maxf(_pad.position.x - x, 0.0), x - _pad.end.x)
	var dy := maxf(maxf(_pad.position.y - y, 0.0), y - _pad.end.y)
	var h := along(_hill, sqrt(dx * dx + dy * dy)) * (0.30 + 0.70 * smooth(64.0, 124.0, y))
	var r := q.distance_to(Vector2(float(_vol[0]), float(_vol[1])))
	var big := float(_vol[2])
	var tall := float(_vol[3])
	var v := 0.0
	if r < big:
		v = tall * pow(1.0 - r / big, 1.7)
		if r < 34.0:                                                # the crater
			v = minf(v, tall * pow(1.0 - 34.0 / big, 1.7) - (34.0 - r) * 0.9)
		var turn := atan2(y - float(_vol[1]), x - float(_vol[0]))       # gullies down its sides
		v -= smooth(20.0, 90.0, v) * smooth(20.0, 60.0, r) * (2.6 + 0.018 * r) * (0.5 + 0.5 * sin(turn * 17.0 + 2.2 * sin(r * 0.021)) * sin(turn * 7.0 + 1.0))
	h = maxf(h, v) + minf(h, v) * 0.25 * smooth(0.0, 20.0, minf(h, v))
	h += 13.0 * smooth(0.0, 6.5, y - front_y(x))
	for e: Array in _isle.get("heads", []):
		var d := q.distance_to(Vector2(float(e[0]), float(e[1]))) / float(e[2])
		if d < 1.0:
			h += float(e[3]) * (1.0 - d * d) * (1.0 - d * d)
	var rough := _bumps.get_noise_2d(x, y)
	h += rough * 2.6 + absf(_bumps.get_noise_2d(x * 3.1 + 70.0, y * 3.1)) * 1.3
	for e: Dictionary in roads:                                      # solid rock behind and over every tunnel
		if not (e["box"] as Rect2).grow(30.0).has_point(q):
			continue
		var pts: PackedVector2Array = e["pts"]
		var u := (pts[1] - pts[0]).normalized()
		var o := pts[0] + u * DOOR
		var back := -(q - o).dot(u)
		var side := absf((q - o).cross(u))
		if back > -1.0 and back < 34.0 and side < 20.0:
			var k := smooth(-0.5, 2.5, back) * (1.0 - smooth(20.0, 34.0, back)) * (1.0 - smooth(9.0, 20.0, side))
			h = maxf(h, lerpf(h, float((e["hs"] as PackedFloat32Array)[0]) + 10.5 + rough * 1.5, k))
	# the sea
	var best := 1.0e9
	for k in _shore.size():
		var c := Geometry2D.get_closest_point_to_segment(q, _shore[k], _shore[(k + 1) % _shore.size()])
		best = minf(best, c.distance_squared_to(q))
	var sd := sqrt(best) * (1.0 if Geometry2D.is_point_in_polygon(q, _shore) else -1.0)
	var top := float(_beach[4])
	if x > float(_beach[0]) - 7.0 and x < float(_beach[1]) + 7.0 and y < 57.0:
		var b := minf(top, (y - float(_beach[2])) * float(_beach[3]))
		if b < -0.9:                                                # further out it gets deep quickly
			b = maxf(-0.9 + (b + 0.9) * 3.2, DEEP)
		b += rough * 0.22 * smooth(0.3, 1.5, b) * (1.0 - smooth(top - 0.9, top - 0.2, b))
		for e: Array in _isle.get("flats", []):
			var fx := maxf(maxf(float(e[0]) - x, 0.0), x - float(e[0]) - float(e[2]))
			var fy := maxf(maxf(float(e[1]) - y, 0.0), y - float(e[1]) - float(e[3]))
			b = lerpf(float(e[4]), b, smooth(0.6, 4.0, sqrt(fx * fx + fy * fy)))
		var k := smooth(float(_beach[0]) - 7.0, float(_beach[0]), x) * (1.0 - smooth(float(_beach[1]), float(_beach[1]) + 7.0, x))
		h = lerpf(minf(h, 0.4 + sd * 1.6) if sd > 0.0 else maxf(sd * 0.35, DEEP), b, k)
	else:
		h = minf(h, 0.4 + sd * 1.7 + rough) if sd > 0.0 else maxf(sd * 0.45, DEEP)
	for e: Dictionary in roads:                                      # the roads are cut into it, or lie on a bank
		if not (e["box"] as Rect2).has_point(q):
			continue
		var c := on_road(e, q)
		if float(c[0]) < 10.5:
			h = lerpf(float(c[1]), h, smooth(5.2, 10.5, float(c[0])))
	return h


func _grid() -> void:
	_xs = _axis(GX0, GX1, -430.0, 640.0)
	_ys = _axis(GY0, GY1, GY0, 1120.0)
	for k in _xs.size():
		if absf(_xs[k] - GX0) < 0.01:
			_i0 = k
	for k in _ys.size():
		if absf(_ys[k] - GY0) < 0.01:
			_j0 = k
	_ni = roundi((GX1 - GX0) / STEP)
	_nj = roundi((GY1 - GY0) / STEP)


static func _axis(a: float, b: float, lo: float, hi: float) -> PackedFloat32Array:
	var out := []
	var n := roundi((b - a) / STEP)
	for k in n + 1:
		out.append(a + k * STEP)
	var s := STEP
	var v := a
	while v > lo + 0.5:
		s = minf(s * 1.3, 17.0)
		v = maxf(v - s, lo)
		out.append(v)
	s = STEP
	v = b
	while v < hi - 0.5:
		s = minf(s * 1.3, 17.0)
		v = minf(v + s, hi)
		out.append(v)
	return _lines(out, lo, hi)


func _row(j: int) -> void:
	var a := PackedFloat32Array()
	a.resize(_xs.size())
	for i in _xs.size():
		a[i] = raw(_xs[i], _ys[j])
	_rows[j] = a


## The open country's height, exactly as its triangles lie.
func nature(x: float, y: float) -> float:
	if _hs.is_empty() or x <= GX0 or x >= GX1 or y <= GY0 or y >= GY1:
		return raw(x, y)
	var fx := (x - GX0) / STEP
	var fy := (y - GY0) / STEP
	var i := mini(int(fx), _ni - 1)
	var j := mini(int(fy), _nj - 1)
	var u := fx - i
	var v := fy - j
	var k := (_j0 + j) * _xs.size() + _i0 + i
	var n := _xs.size()
	if u + v <= 1.0:
		var d := _hs[k]
		return d + u * (_hs[k + 1] - d) + v * (_hs[k + n] - d)
	var b := _hs[k + n + 1]
	return b + (1.0 - u) * (_hs[k + n] - b) + (1.0 - v) * (_hs[k + 1] - b)


## How much of the beach this is (0..1).
func sandy(x: float, y: float) -> float:
	return smooth(float(_beach[0]) - 4.0, float(_beach[0]) + 1.0, x) * (1.0 - smooth(float(_beach[1]) - 1.0, float(_beach[1]) + 4.0, x)) * (1.0 - smooth(54.0, 57.0, y))


# ================================================================ drawing it
func build_nature(_geo: Kit.Geo, sol: Kit.Sol) -> void:
	var nx := _xs.size()
	var ny := _ys.size()
	var used := {}
	var mine_far := {}
	var sand := PackedVector3Array()
	var grit := PackedVector3Array()
	var rock := PackedVector3Array()
	var foot := PackedVector3Array()
	for j in ny - 1:
		var yc := (_ys[j] + _ys[j + 1]) * 0.5
		for i in nx - 1:
			var k := j * nx + i
			if _hs[k] < DEEP + 0.1 and _hs[k + 1] < DEEP + 0.1 and _hs[k + nx] < DEEP + 0.1 and _hs[k + nx + 1] < DEEP + 0.1:
				continue
			var xc := (_xs[i] + _xs[i + 1]) * 0.5
			if _under(xc, yc) >= 0:
				continue
			var inside := xc > GX0 and xc < GX1 and yc > GY0 and yc < GY1
			var m: Kit.Geo = far
			var mine: Dictionary = mine_far
			if inside:
				var key := Vector2i(floori(xc / TILE), floori(yc / TILE))
				if not tiles.has(key):
					tiles[key] = Kit.Geo.new()
					used[key] = {}
				m = tiles[key]
				mine = used[key]
			var c := PackedInt32Array()
			for q: int in [k + nx, k + nx + 1, k + 1, k]:
				var at: int = mine.get(q, -1)
				if at < 0:
					at = m.v.size()
					mine[q] = at
					_corner(m, q)
				c.append(at)
			m.i.append_array(PackedInt32Array([c[0], c[1], c[2], c[0], c[2], c[3]]))
			if not inside:
				continue
			var f := PackedVector3Array([m.v[c[0]], m.v[c[1]], m.v[c[2]], m.v[c[0]], m.v[c[2]], m.v[c[3]]])
			var rd := nearest_road(Vector2(xc, yc), 6.5)
			if sandy(xc, yc) > 0.5:
				sand.append_array(f)
				if m.v[c[0]].y > -0.5 or m.v[c[3]].y > -0.5:
					foot.append_array(f)
			elif not rd.is_empty():
				grit.append_array(f)
				if float(rd[3]) > DOOR - 3.0:
					foot.append_array(f)
			else:
				rock.append_array(f)
	sol.add_faces("sand", sand)
	sol.add_faces("gravel", grit)
	sol.add_faces("stone", rock)
	walk.add_faces("stone", foot)


func _corner(m: Kit.Geo, q: int) -> void:
	var nx := _xs.size()
	var i := q % nx
	var j := q / nx
	var i0 := maxi(i - 1, 0)
	var i1 := mini(i + 1, nx - 1)
	var j0 := maxi(j - 1, 0)
	var j1 := mini(j + 1, _ys.size() - 1)
	var x := _xs[i]
	var y := _ys[j]
	var sx := (_hs[j * nx + i1] - _hs[j * nx + i0]) / maxf(_xs[i1] - _xs[i0], 0.1)
	var sy := (_hs[j1 * nx + i] - _hs[j0 * nx + i]) / maxf(_ys[j1] - _ys[j0], 0.1)
	var road := 0.0
	var side := 0.5
	var sky := 1.0
	var rd := nearest_road(Vector2(x, y), 11.0)
	if not rd.is_empty():
		road = 1.0
		side = clampf(0.5 + float(rd[1]) * float(rd[4]) / 16.0, 0.0, 1.0)
		if float(rd[1]) < 5.5:
			sky = lerpf(0.12, 1.0, smooth(DOOR - 5.0, DOOR + 1.0, float(rd[3])))
	var p := W(x, y, _hs[q])
	m.v.append(p)
	m.n.append(Vector3(-sx, 1.0, sy).normalized())
	m.c.append(Color(road, side, sandy(x, y), Stone.ASH / 255.0))
	m.t.append(Vector2(sky, lamps.at(p + Vector3(0, 0.4, 0))))


func build_town(geo: Kit.Geo, sol: Kit.Sol) -> void:
	geo.lit = lamps
	super.build_town(geo, sol)
	geo.lit = null


## A piece of a terrace's floor, in squares small enough for the lamps to show.
func _patch(geo: Kit.Geo, sol: Kit.Sol, rg: int, x0: float, y0: float, x1: float, y1: float) -> void:
	var pt := _paint(rg, (x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var h := [height_in(rg, x0, y1), height_in(rg, x1, y1), height_in(rg, x1, y0), height_in(rg, x0, y0)]
	var flat := absf(float(h[0]) - float(h[2])) < 0.02 and absf(float(h[1]) - float(h[3])) < 0.02 and absf(float(h[0]) - float(h[1])) < 0.02
	if not flat and pt[2]:
		super._patch(geo, sol, rg, x0, y0, x1, y1)
		return
	sol.tri_quad(W(x0, y1, h[0]), W(x1, y1, h[1]), W(x1, y0, h[2]), W(x0, y0, h[3]), pt[1])
	var nx := maxi(1, roundi((x1 - x0) / 2.8))
	var ny := maxi(1, roundi((y1 - y0) / 2.8))
	for i in nx:
		for j in ny:
			var xa := lerpf(x0, x1, float(i) / nx)
			var xb := lerpf(x0, x1, float(i + 1) / nx)
			var ya := lerpf(y0, y1, float(j) / ny)
			var yb := lerpf(y0, y1, float(j + 1) / ny)
			geo.face(W(xa, yb, height_in(rg, xa, yb)), W(xb, yb, height_in(rg, xb, yb)), W(xb, ya, height_in(rg, xb, ya)), W(xa, ya, height_in(rg, xa, ya)), pt[0], Vector3.UP)


## Where a terrace meets the open country the wall between them follows every bump of it.
func _jump(geo: Kit.Geo, sol: Kit.Sol, ra: int, rb: int, p: Vector2, q: Vector2, across: Vector2) -> void:
	var ln := p.distance_to(q)
	if ra == rb or ra < 0 or rb < 0 or ra > 0 and rb > 0 or ln < STEP + 0.01:
		super._jump(geo, sol, ra, rb, p, q, across)
		return
	var from := minf(p.x + p.y, q.x + q.y)                       # (one of x and y stays the same along it: cut where the land's squares end)
	var still := p.y if absf(p.y - q.y) < 0.01 else p.x
	var cuts := [0.0, ln]
	var v := ceilf((from - still) / STEP) * STEP
	while v < from - still + ln:
		cuts.append(v - (from - still))
		v += STEP
	var l := _lines(cuts, 0.0, ln)
	var a := p if p.x + p.y < q.x + q.y else q
	var b := q if p.x + p.y < q.x + q.y else p
	for k in range(1, l.size()):
		super._jump(geo, sol, ra, rb, a.lerp(b, l[k - 1] / ln), a.lerp(b, l[k] / ln), across)


## A wall between two terraces, in panels: darker at its foot, and with the lamps' light on it.
func _wall_between(geo: Kit.Geo, sol: Kit.Sol, ra: int, rb: int, p: Vector2, q: Vector2, across: Vector2) -> void:
	var a0 := height_in(ra, p.x, p.y)
	var a1 := height_in(ra, q.x, q.y)
	var b0 := height_in(rb, p.x, p.y)
	var b1 := height_in(rb, q.x, q.y)
	var hi_a := a0 + a1 > b0 + b1
	var out := Vector3(across.x, 0, -across.y) * (1.0 if hi_a else -1.0)
	var top := ra if hi_a else rb
	var wall: Array = _paint(top, (p.x + q.x) * 0.5, (p.y + q.y) * 0.5)[3] if top > 0 else surface("cliff")
	var va := W(p.x, p.y, maxf(a0, b0))
	var vb := W(q.x, q.y, maxf(a1, b1))
	var vc := W(q.x, q.y, minf(a1, b1) - 0.3)
	var vd := W(p.x, p.y, minf(a0, b0) - 0.3)
	sol.tri_quad(va, vb, vc, vd, wall[1])
	var n := maxi(1, roundi(p.distance_to(q) / 2.8))
	var tall := maxf(va.y - vd.y, vb.y - vc.y)
	var m := clampi(roundi(tall / 2.6), 1, 5)
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		for j in m:
			var s0 := float(j) / m
			var s1 := float(j + 1) / m
			var k := geo.v.size()
			geo.face(va.lerp(vb, t0).lerp(vd.lerp(vc, t0), s0), va.lerp(vb, t1).lerp(vd.lerp(vc, t1), s0), va.lerp(vb, t1).lerp(vd.lerp(vc, t1), s1), va.lerp(vb, t0).lerp(vd.lerp(vc, t0), s1), wall[0], out)
			for e in range(k, geo.v.size()):
				var up := geo.v[e].y - minf(vc.y, vd.y) - 0.3
				geo.t[e] = Vector2(lerpf(0.66, 1.0, clampf(up / 3.0, 0.0, 1.0)), geo.t[e].y)


## (There are no footpaths here.)
func build_paths(_geo: Kit.Geo) -> void:
	pass


# ================================================================ names
func place_at(x: float, y: float) -> String:
	var s := super.place_at(x, y)
	if s != "":
		return s
	var r := nearest_road(Vector2(x, y), 7.0)
	return str(roads[int(r[0])]["name"]) if not r.is_empty() else ""
