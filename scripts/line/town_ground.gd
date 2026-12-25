extends RefCounted
## The ground of the harbour town: heights, streets, terraces, steps, the beach, the hills, the sea bed.
## Everything here speaks in PLAN coordinates (x = east, y = north, metres); wx() / wz() turn them into the world.
##
## The town climbs in terraces. A house stands on its street's level and its first floor is level with the terrace
## behind it, so the back door upstairs opens onto the next street: "in at the front, out at the top".

const Kit := preload("res://scripts/line/town_kit.gd")

# what a spot belongs to
const NATURE := 0
const WEST := 1
const EAST := 2
const MAIN := 3
const QUAY := 4
const PLAZA := 5
const GRAND := 6           # the wide steps at the top of the square
const TERRACE := 7
const FORT := 8
const GATE := 9            # the steps up to the main gate
const PORCH := 20          # 20 + index

## Height against y for the west half, the east half and Main Street
const PW := [[0, 2], [69, 2], [79, 4], [91, 4], [99, 7], [118, 7], [127, 10], [133, 10], [143.5, 11], [154, 11], [163, 14], [165.3, 14], [167.5, 15], [999, 15]]
const PE := [[0, 2], [69, 2], [79, 4], [95, 4], [104, 7], [122, 7], [131, 10], [135, 10], [143.5, 11], [154, 11], [163, 14], [165.3, 14], [167.5, 15], [999, 15]]
const PM := PE

const X0 := 18.0           # the town's west and east walls
const X1 := 240.0
const Y0 := 62.0           # where the quay meets the houses
const Y1 := 172.5          # the north side of Fort Road
const QX0 := 56.0
const QX1 := 232.0

var plan: Dictionary
var porches: Array = []    # {r: [x0, y0, x1, y1], h0, h1, ax}: ax 0 flat, 1 climbs with x (h0 at x0, h1 at x1), 2 with y
var houses: Array = []     # [x0, y0, x1, y1] footprints (no ground is drawn there)
var streets: Array = []    # {name, r: [x0, y0, x1, y1], steps, h}
var paths: Array = []      # {name, pts: PackedVector2Array, w, len, h0, h1, s0, s1}
var noise: FastNoiseLite


static func wx(x: float) -> float:
	return x - 130.0


static func wz(y: float) -> float:
	return 116.0 - y


static func W(x: float, y: float, h: float) -> Vector3:
	return Vector3(x - 130.0, h, 116.0 - y)


static func along(p: Array, y: float) -> float:
	for k in range(1, p.size()):
		if y <= float(p[k][0]):
			var a: Array = p[k - 1]
			var b: Array = p[k]
			return lerpf(float(a[1]), float(b[1]), (y - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001))
	return float(p[-1][1])


func setup(p: Dictionary) -> void:
	plan = p
	noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 7
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	for s: Dictionary in p["streets"]:
		var pts: Array = s["pts"]
		var w := float(s["w"])
		if s["name"] in ["Donkey Steps", "Radar Path"]:
			var q := PackedVector2Array()
			for a: Array in pts:
				q.append(Vector2(a[0], a[1]))
			var ln := 0.0
			for k in range(1, q.size()):
				ln += q[k].distance_to(q[k - 1])
			var top := 22.0 if s["name"] == "Donkey Steps" else 26.0
			var lead := q[0].distance_to(q[1]) * (Y1 - q[0].y) / (q[1].y - q[0].y)   # where the path leaves Fort Road
			paths.append({"name": s["name"], "pts": q, "w": w, "len": ln, "h0": 15.0, "h1": top, "s0": lead, "s1": ln - (5.0 if top < 25.0 else 0.5)})
			continue
		for k in range(1, pts.size()):
			var a: Array = pts[k - 1]
			var b: Array = pts[k]
			var x0 := minf(a[0], b[0])
			var x1 := maxf(a[0], b[0])
			var y0 := minf(a[1], b[1])
			var y1 := maxf(a[1], b[1])
			if y1 - y0 > x1 - x0:          # runs north: as wide as it says, joints stay square
				streets.append({"name": s["name"], "r": [x0 - w * 0.5, y0 - (w * 0.5 if k > 1 else 0.0), x1 + w * 0.5, y1 + (w * 0.5 if k < pts.size() - 1 else 0.0)], "steps": s.get("steps", false), "h": s.get("h", -1.0)})
			else:
				streets.append({"name": s["name"], "r": [x0 - (w * 0.5 if k > 1 else 0.0), y0 - w * 0.5, x1 + (w * 0.5 if k < pts.size() - 1 else 0.0), y1 + w * 0.5], "steps": s.get("steps", false), "h": s.get("h", -1.0)})


# ================================================================ heights
func region(x: float, y: float) -> int:
	for k in porches.size():
		var r: Array = porches[k]["r"]
		if x > r[0] and x < r[2] and y > r[1] and y < r[3]:
			return PORCH + k
	if y < Y0:
		return QUAY if x > QX0 and x < QX1 and y > 50.0 else NATURE
	if x < X0 or x > X1:
		return NATURE
	if y > Y1:
		if x > 80.0 and x < 200.0 and y > 184.0 and y < 226.0:
			return FORT
		if x > 126.0 and x < 136.0 and y < 185.0:
			return GATE
		return NATURE
	if y > 112.5 and y < 143.5 and x > 96.0 and x < 155.0:
		if y < 124.0 or (y < 132.0 and x > 106.0):
			return PLAZA
		if x > 106.0:
			if y < 138.0 and x > 112.0 and x < 151.0:
				return GRAND
			return TERRACE
	if (y < 112.5 and x > 126.0 and x < 137.0) or (y > 148.5 and x > 120.0 and x < 138.0):
		return MAIN
	return WEST if x < 131.0 else EAST


func height_in(rg: int, x: float, y: float) -> float:
	match rg:
		NATURE: return nature(x, y)
		WEST: return along(PW, y)
		EAST: return along(PE, y)
		MAIN: return along(PM, y)
		QUAY: return 2.0
		PLAZA: return 7.0
		GRAND: return 7.0 + 3.0 * clampf((y - 132.0) / 6.0, 0.0, 1.0)
		TERRACE: return 10.0 + clampf((y - 141.5) / 2.0, 0.0, 1.0)
		FORT: return 22.0
		GATE: return 15.0 + 7.0 * clampf((y - 172.5) / 11.0, 0.0, 1.0)
	if rg >= PORCH:
		var p: Dictionary = porches[rg - PORCH]
		var r: Array = p["r"]
		match int(p["ax"]):
			0: return float(p["h0"])
			1: return lerpf(p["h0"], p["h1"], clampf((x - float(r[0])) / (float(r[2]) - float(r[0])), 0.0, 1.0))
			2: return lerpf(p["h0"], p["h1"], clampf((y - float(r[1])) / (float(r[3]) - float(r[1])), 0.0, 1.0))
	return 0.0


## The outdoor ground at a plan position (piers and the breakwater too).
func ground(x: float, y: float) -> float:
	if y < 50.0:
		var d := deck(x, y)
		if d > 0.0:
			return d
	return height_in(region(x, y), x, y)


## Piers, the breakwater and its head: 0 when there's nothing.
func deck(x: float, y: float) -> float:
	for p: Array in plan["piers"]:
		if x >= float(p[0]) and x <= float(p[0]) + float(p[2]) and y >= float(p[1]) and y <= 50.0:
			return 2.0
	if x > 222.0 and x < 230.0 and y > 44.0 and y <= 50.0:
		return 2.0
	var bw: Array = plan["breakwater"]
	for k in range(1, bw.size()):
		var a := Vector2(bw[k - 1][0], bw[k - 1][1])
		var b := Vector2(bw[k][0], bw[k][1])
		if Geometry2D.get_closest_point_to_segment(Vector2(x, y), a, b).distance_to(Vector2(x, y)) < 2.5:
			return 2.0
	var lh: Array = plan["lighthouse"]
	if Vector2(x - float(lh[0]), y - float(lh[1])).length() < 5.5:
		return 2.0
	return 0.0


static func smooth(a: float, b: float, v: float) -> float:
	var k := clampf((v - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


const COAST := [[-900, 260], [-520, 150], [-330, 40], [-190, 2], [-90, 22], [0, 38], [40, 42], [56, 50], [225, 50], [234, 42], [260, 40],
	[340, 18], [430, 30], [560, 120], [760, 260], [1100, 420]]


## The natural ground: beach, rocky shore, hillsides, the hill behind.
func nature(x: float, y: float) -> float:
	var s := y - along(COAST, x)                       # metres inland (roughly)
	var rocky := smooth(224.0, 236.0, x) + smooth(-10.0, -40.0, x)
	if s < 0.0:
		var h := lerpf(s * 0.09, s * 0.30, rocky)
		if x > 52.0 and x < 236.0:
			h = lerpf(h, -2.6 + s * 0.05, smooth(52.0, 57.0, x) * smooth(236.0, 226.0, x))
		return maxf(h, -9.0)
	var n1 := noise.get_noise_2d(x, y)
	var h := 0.0
	if y <= 172.5:
		h = along(PW if x < 131.0 else PE, y)
		var shore := lerpf(2.0 * smooth(0.0, clampf(60.0 - (y - s), 8.0, 20.0), s) + maxf(0.0, s - 20.0) * 0.30, minf(s * 0.55, 3.0) + maxf(0.0, s - 6.0) * 0.22, clampf(rocky, 0.0, 1.0))
		h = minf(h, shore) if y > 62.0 or rocky > 0.01 else minf(2.0, shore)
		if x > 44.0 and x < 57.0 and y < 62.5:         # sand banked up against the quay: the way off the beach
			h = maxf(h, (2.0 - maxf(0.0, 54.0 - x) * 0.21) * smooth(49.0, 51.6, y))
		if y <= 62.0 and rocky < 0.01:
			h += n1 * 0.10 * smooth(2.0, 8.0, s) * smooth(62.0, 57.0, y) * smooth(48.0, 40.0, x)
	else:
		var t := y - 172.5
		var west := 15.0 + 7.0 * smooth(0.0, 34.0, t) + maxf(0.0, t - 34.0) * 0.10
		var mid := 15.0 + 3.6 * smooth(3.0, 11.5, t)
		var d := Vector2(x - 222.0, y - 204.0).length()
		var east := maxf(15.0 + t * 0.10, 26.0 - maxf(0.0, d - 7.5) * 0.44)
		if y > 184.0:
			mid = lerpf(west, east, smooth(80.0, 200.0, x))
		h = lerpf(west, mid, smooth(70.0, 81.0, x))
		h = lerpf(h, east, smooth(199.0, 210.0, x))
		var calm := smooth(0.0, 5.0, t) * smooth(6.0, 11.0, d)
		if x > 138.0 and x < 204.0 and y < 184.0:      # level ground beside Fort Road (the car comes from here)
			h = lerpf(h, 15.0 + 2.6 * smooth(7.5, 11.5, t), smooth(138.0, 146.0, x) * smooth(204.0, 199.0, x))
			calm *= 0.2
		h += n1 * 0.9 * calm
	# hills rise to the west, the east and behind
	var out := 0.0
	if x < X0 and s > 0.0:
		out = (X0 - x) * 0.34 * smooth(61.0, 76.0, y)
	elif x > X1:
		out = (x - X1) * 0.34 * smooth(58.0, 74.0, y)
	if y > 232.0:
		out += (y - 232.0) * 0.26
	if out > 0.0:
		var far := smooth(0.0, 60.0, out)
		var big := noise.get_noise_2d(x * 0.16, y * 0.16 + 300.0)
		out = out / (1.0 + out * 0.0085)
		h += out * (1.0 + big * 0.75) + n1 * minf(out * 0.14, 2.2) * (1.0 - far * 0.4)
		h = minf(h, 2.0 + s * 0.62) if s < 200.0 else h
	# the two footpaths are cut into the slope
	if y > 171.0 and y < 212.0:
		for p: Dictionary in paths:
			var c := on_path(p, Vector2(x, y))
			var half := float(p["w"]) * 0.5
			if c.x < half + 4.5:
				h = lerpf(c.y, h, smooth(half + 0.5, half + 4.5, c.x))
	return h


## Distance from a path and the path's height at the nearest spot; z = metres along it.
func on_path(p: Dictionary, q: Vector2) -> Vector3:
	var pts: PackedVector2Array = p["pts"]
	var best := 1.0e9
	var at := 0.0
	var acc := 0.0
	for k in range(1, pts.size()):
		var c := Geometry2D.get_closest_point_to_segment(q, pts[k - 1], pts[k])
		var d := c.distance_to(q)
		if d < best:
			best = d
			at = acc + c.distance_to(pts[k - 1])
		acc += pts[k].distance_to(pts[k - 1])
	return Vector3(best, path_h(p, at), at)


func path_h(p: Dictionary, s: float) -> float:
	return lerpf(p["h0"], p["h1"], clampf((s - float(p["s0"])) / (float(p["s1"]) - float(p["s0"])), 0.0, 1.0))


func path_at(p: Dictionary, s: float) -> Vector2:
	var pts: PackedVector2Array = p["pts"]
	var acc := 0.0
	for k in range(1, pts.size()):
		var l := pts[k].distance_to(pts[k - 1])
		if s <= acc + l or k == pts.size() - 1:
			return pts[k - 1].lerp(pts[k], clampf((s - acc) / l, 0.0, 1.0))
		acc += l
	return pts[-1]


# ================================================================ drawing the town's streets and yards
const STONE_STREET := Color(0.53, 0.50, 0.46, 4 / 255.0)      # Kit.PAVING
const STONE_MAIN := Color(0.58, 0.54, 0.49, 20 / 255.0)       # Kit.SETTS
const STONE_SQUARE := Color(0.67, 0.63, 0.57, 20 / 255.0)
const YARD := Color(0.53, 0.47, 0.38, 10 / 255.0)             # Kit.DIRT
const STONE_QUAY := Color(0.59, 0.57, 0.53, 20 / 255.0)
const STONE_WALL := Color(0.58, 0.53, 0.45, 1 / 255.0)        # Kit.MASONRY
const FORT_FLOOR := Color(0.55, 0.50, 0.42, 10 / 255.0)


func street_at(x: float, y: float) -> Dictionary:
	for s in streets:
		var r: Array = s["r"]
		if x > r[0] and x < r[2] and y > r[1] and y < r[3]:
			return s
	return {}


func _paint(rg: int, x: float, y: float) -> Array:            # [colour, surface, steps]
	match rg:
		QUAY: return [STONE_QUAY, "stone", false]
		PLAZA, TERRACE: return [STONE_SQUARE, "stone", false]
		GRAND: return [STONE_SQUARE, "stone", true]
		GATE: return [STONE_SQUARE, "stone", true]
		FORT: return [FORT_FLOOR, "gravel", false]
	if rg >= PORCH:
		return [STONE_SQUARE, "stone", int(porches[rg - PORCH]["ax"]) != 0]
	var s := street_at(x, y)
	if not s.is_empty():
		if s["name"] in ["Main Street", "High Street", "Fort Road"]:
			return [STONE_MAIN, "stone", false]
		return [STONE_STREET, "stone", s["steps"]]
	if y > 64.0 and y < 66.0 or y > 62.0 and y < 64.0:
		return [STONE_QUAY, "stone", false]
	if rg == MAIN:
		return [STONE_STREET, "stone", false]
	# the strip in front of the houses is paved, the yards behind are earth
	if (y > 86.0 and y < 88.0) or (y > 90.0 and y < 92.0 and x > 131.0) or (y > 112.5 and y < 115.0) or (y > 116.5 and y < 119.5 and x > 131.0) or (y > 148.5 and y < 151.0) or (y > 80.0 and y < 82.0):
		return [STONE_STREET, "stone", false]
	return [YARD, "gravel", false]


static func _lines(list: Array, lo: float, hi: float) -> PackedFloat32Array:
	list.sort()
	var out := PackedFloat32Array()
	for v: float in list:
		if v < lo - 0.001 or v > hi + 0.001:
			continue
		if out.is_empty() or v - out[-1] > 0.02:
			out.append(v)
	return out


func build_town(geo: Kit.Geo, sol: Kit.Sol) -> void:
	var lx := [X0, X1, QX0, QX1, 80.0, 200.0, 126.0, 137.0, 120.0, 138.0, 136.0, 96.0, 155.0, 106.0, 112.0, 151.0, 131.0]
	var ly := [50.0, 50.8, 51.6, 56.0, 60.0, Y0, Y1, 184.0, 226.0, 112.5, 143.5, 148.5, 124.0, 132.0, 138.0, 141.5, 64.0, 66.0, 80.0, 82.0, 86.0, 88.0, 90.0, 92.0, 115.0, 116.5, 119.5, 151.0, 183.5]
	for p: Array in [PW, PE, PM]:
		for k: Array in p:
			ly.append(float(k[0]))
	for h: Array in houses:
		lx.append_array([float(h[0]), float(h[2])])
		ly.append_array([float(h[1]), float(h[3])])
	for s in streets:
		lx.append_array([float(s["r"][0]), float(s["r"][2])])
		ly.append_array([float(s["r"][1]), float(s["r"][3])])
	for p in porches:
		lx.append_array([float(p["r"][0]), float(p["r"][2])])
		ly.append_array([float(p["r"][1]), float(p["r"][3])])
	var xs := _lines(lx, X0, X1)
	var ys := _lines(ly, 50.0, 226.0)
	var nx := xs.size() - 1
	var ny := ys.size() - 1
	var reg := PackedInt32Array()                      # -1 = a house stands here (or nothing to draw)
	reg.resize(nx * ny)
	var paint := []
	paint.resize(nx * ny)
	for j in ny:
		var cy := (ys[j] + ys[j + 1]) * 0.5
		var row := []
		for h: Array in houses:
			if cy > float(h[1]) and cy < float(h[3]):
				row.append(h)
		for i in nx:
			var cx := (xs[i] + xs[i + 1]) * 0.5
			var rg := region(cx, cy)
			for h: Array in row:
				if cx > float(h[0]) and cx < float(h[2]):
					rg = -1
					break
			reg[j * nx + i] = rg
			paint[j * nx + i] = null if rg <= 0 else _paint(rg, cx, cy)
	# the ground itself, joined up along x
	for j in ny:
		var y0 := ys[j]
		var y1 := ys[j + 1]
		var i := 0
		while i < nx:
			var rg := reg[j * nx + i]
			if rg <= 0:
				i += 1
				continue
			var pt: Array = paint[j * nx + i]
			var k := i + 1
			while k < nx and reg[j * nx + k] == rg and paint[j * nx + k] == pt:
				k += 1
			_patch(geo, sol, rg, xs[i], y0, xs[k], y1, pt)
			i = k
	# walls where the ground jumps
	for j in ny:
		for i in nx:
			var a := reg[j * nx + i]
			if i + 1 < nx:
				_jump(geo, sol, a, reg[j * nx + i + 1], Vector2(xs[i + 1], ys[j]), Vector2(xs[i + 1], ys[j + 1]), Vector2(1, 0))
			if j + 1 < ny:
				_jump(geo, sol, a, reg[(j + 1) * nx + i], Vector2(xs[i], ys[j + 1]), Vector2(xs[i + 1], ys[j + 1]), Vector2(0, 1))
	# the quay's front and west side stand in the water
	for i in nx:
		if reg[i] == QUAY:
			var a := W(xs[i], 50.0, 2.0)
			var b := W(xs[i + 1], 50.0, 2.0)
			geo.quad(a, b, b - Vector3(0, 6, 0), a - Vector3(0, 6, 0), Vector3(0, 0, 1), Kit.C(Kit.ASHLAR, 0.42, 0.38, 0.32))
	sol.box(wx(QX0), -4.0, wz(50.4), wx(QX1), 1.9, wz(50.0), "stone")


func _patch(geo: Kit.Geo, sol: Kit.Sol, rg: int, x0: float, y0: float, x1: float, y1: float, pt: Array) -> void:
	var a := W(x0, y1, height_in(rg, x0, y1))
	var b := W(x1, y1, height_in(rg, x1, y1))
	var c := W(x1, y0, height_in(rg, x1, y0))
	var d := W(x0, y0, height_in(rg, x0, y0))
	sol.tri_quad(a, b, c, d, pt[1])
	var rise := maxf(absf(a.y - d.y), absf(a.y - b.y))
	if pt[2] and rise > 0.05:
		draw_steps(geo, a, b, c, d, pt[0])
		return
	geo.face(a, b, c, d, pt[0], Vector3.UP)


## Real-looking steps over a sloping four-cornered patch (you walk on the smooth slope under them).
static func draw_steps(geo: Kit.Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, rise: float = 0.165) -> void:
	# lo0-lo1 = the low edge, hi0-hi1 = the high edge
	var lo0 := d
	var lo1 := c
	var hi0 := a
	var hi1 := b
	if absf(a.y - b.y) > absf(a.y - d.y):
		if b.y > a.y:
			lo0 = a
			lo1 = d
			hi0 = b
			hi1 = c
		else:
			lo0 = c
			lo1 = b
			hi0 = d
			hi1 = a
	elif d.y > a.y:
		lo0 = b
		lo1 = a
		hi0 = c
		hi1 = d
	var h := hi0.y - lo0.y
	var n := maxi(1, roundi(h / rise))
	var fwd := Vector3(hi0.x - lo0.x, 0, hi0.z - lo0.z).normalized()
	var edge := Kit.CK(Kit.PLASTER, Color(0.74, 0.72, 0.67))
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var y0 := lo0.y + h * (t0 + t1) * 0.5
		var yb := lo0.y + h * maxf(0.0, (t0 * 2.0 - 1.0 / n) * 0.5) if k > 0 else lo0.y - 0.02
		var p0 := lo0.lerp(hi0, t0)
		var p1 := lo1.lerp(hi1, t0)
		var q0 := lo0.lerp(hi0, t1)
		var q1 := lo1.lerp(hi1, t1)
		p0.y = y0
		p1.y = y0
		q0.y = y0
		q1.y = y0
		var lip0 := p0 + fwd * 0.07
		var lip1 := p1 + fwd * 0.07
		geo.face(lip0, lip1, q1, q0, col, Vector3.UP)
		geo.face(p0, p1, lip1, lip0, edge, Vector3.UP)      # the whitewashed edge of every step
		geo.face(p0, p1, Vector3(p1.x, yb, p1.z), Vector3(p0.x, yb, p0.z), col, -fwd)


func _jump(geo: Kit.Geo, sol: Kit.Sol, ra: int, rb: int, p: Vector2, q: Vector2, across: Vector2) -> void:
	if ra == rb or ra < 0 or rb < 0:
		return
	if (ra == NATURE or rb == NATURE) and ra != QUAY and rb != QUAY:      # the town's own walls stand on these seams
		return
	var a0 := height_in(ra, p.x, p.y)
	var a1 := height_in(ra, q.x, q.y)
	var b0 := height_in(rb, p.x, p.y)
	var b1 := height_in(rb, q.x, q.y)
	if absf(a0 - b0) < 0.03 and absf(a1 - b1) < 0.03:
		return
	var hi_a := a0 + a1 > b0 + b1
	var t0 := maxf(a0, b0)
	var t1 := maxf(a1, b1)
	var l0 := minf(a0, b0)
	var l1 := minf(a1, b1)
	var out := Vector3(across.x, 0, -across.y) * (1.0 if hi_a else -1.0)
	var va := W(p.x, p.y, t0)
	var vb := W(q.x, q.y, t1)
	var vc := W(q.x, q.y, l1 - 0.3)
	var vd := W(p.x, p.y, l0 - 0.3)
	geo.face(va, vb, vc, vd, STONE_WALL, out)
	sol.tri_quad(va, vb, vc, vd, "stone")


# ================================================================ the hills, the beach, the sea bed
func build_nature(geo: Kit.Geo, sol: Kit.Sol) -> void:
	var lx := [X0, X1, QX0, QX1, 80.0, 200.0, 126.0, 136.0, 55.0]
	var ly := [50.0, 51.6, 60.0, Y0, Y1, 184.0, 226.0]
	for p: Array in [PW, PE]:
		for k: Array in p:
			ly.append(float(k[0]))
	var v := -2.0
	while v <= 264.0:
		lx.append(v)
		v += 2.0
	v = 24.0
	while v <= 232.0:
		ly.append(v)
		v += 2.0
	for k in 7:                                        # wider and wider squares away from the town
		var o := 10.0 * (pow(1.62, k + 1) - 1.0) / 0.62
		lx.append_array([-2.0 - o, 264.0 + o])
		ly.append_array([24.0 - o, 232.0 + o])
	for k in 4:
		lx.append_array([-460.0 - k * 110.0, 726.0 + k * 110.0])
		ly.append(694.0 + k * 110.0)
	var xs := _lines(lx, -800.0, 1060.0)
	var ys := _lines(ly, -200.0, 1030.0)
	var nx := xs.size()
	var ny := ys.size()
	var hs := PackedFloat32Array()
	hs.resize(nx * ny)
	var used := PackedByteArray()                      # 1 = a corner of a drawn square
	used.resize(nx * ny)
	var cell := PackedByteArray()
	cell.resize(nx * ny)
	for j in ny - 1:
		var cy := (ys[j] + ys[j + 1]) * 0.5
		for i in nx - 1:
			var cx := (xs[i] + xs[i + 1]) * 0.5
			if cx > X0 and cx < X1 and cy > 50.0 and cy < 226.0:
				if cy > Y0 and cy < Y1:
					continue
				if cy > 184.0 and cx > 80.0 and cx < 200.0:
					continue
				if region(cx, cy) != NATURE:
					continue
			cell[j * nx + i] = 1
			used[j * nx + i] = 1
			used[j * nx + i + 1] = 1
			used[(j + 1) * nx + i] = 1
			used[(j + 1) * nx + i + 1] = 1
	for j in ny:
		for i in nx:
			if used[j * nx + i]:
				hs[j * nx + i] = nature(xs[i], ys[j])
	var idx := PackedInt32Array()
	idx.resize(nx * ny)
	var sand := Kit.C(Kit.SAND, 0.71, 0.60, 0.46)
	var hill := Kit.C(Kit.SCRUB, 0.50, 0.50, 0.50)
	var rock := Kit.C(Kit.ROCK, 0.50, 0.50, 0.50)
	for j in ny:
		for i in nx:
			var k := j * nx + i
			if not used[k]:
				continue
			var i0 := maxi(i - 1, 0) if i > 0 and used[k - 1] else i
			var i1 := mini(i + 1, nx - 1) if i < nx - 1 and used[k + 1] else i
			var j0 := maxi(j - 1, 0) if j > 0 and used[k - nx] else j
			var j1 := mini(j + 1, ny - 1) if j < ny - 1 and used[k + nx] else j
			var sx := (hs[j * nx + i1] - hs[j * nx + i0]) / maxf(xs[i1] - xs[i0], 0.1)
			var sy := (hs[j1 * nx + i] - hs[j0 * nx + i]) / maxf(ys[j1] - ys[j0], 0.1)
			idx[k] = geo.v.size()
			geo.v.append(W(xs[i], ys[j], hs[k]))
			geo.n.append(Vector3(-sx, 1.0, sy).normalized())
			var x := xs[i]
			var y := ys[j]
			geo.c.append(sand if (y < 63.0 and x > -30.0 and x < 230.0) or hs[k] < -1.0 else (rock if y < 58.0 and hs[k] < 2.5 else hill))
			geo.t.append(Vector2(1.0, 0.0))
	var f := PackedVector3Array()
	var g := PackedVector3Array()
	for j in ny - 1:
		for i in nx - 1:
			if not cell[j * nx + i]:
				continue
			var a := idx[(j + 1) * nx + i]
			var b := idx[(j + 1) * nx + i + 1]
			var c := idx[j * nx + i + 1]
			var d := idx[j * nx + i]
			geo.i.append_array(PackedInt32Array([a, b, c, a, c, d]))
			if xs[i] > -30.0 and xs[i] < 280.0 and ys[j] > -14.0 and ys[j] < 246.0:
				var tr := PackedVector3Array([geo.v[a], geo.v[b], geo.v[c], geo.v[a], geo.v[c], geo.v[d]])
				if ys[j] < 62.0:
					f.append_array(tr)
				else:
					g.append_array(tr)
	sol.add_faces("sand", f)
	sol.add_faces("grass", g)


## The footpaths: broad old steps laid along the carved slope.
func build_paths(geo: Kit.Geo) -> void:
	for p in paths:
		var ln := float(p["len"])
		var climb := float(p["h1"]) - float(p["h0"])
		var n := maxi(8, roundi(climb / 0.15))
		var s0 := float(p["s0"])
		var s1 := float(p["s1"])
		var w := float(p["w"])
		for k in n + 3:
			var a := lerpf(s0, s1, float(k) / n)
			var b := minf(lerpf(s0, s1, float(k + 1) / n), ln)
			if a >= ln - 0.05:
				break
			var pa := path_at(p, a)
			var pb := path_at(p, b)
			var m := (pa + pb) * 0.5
			var dir := (pb - pa)
			if dir.length() < 0.05:
				continue
			var hh := path_h(p, (a + b) * 0.5) + 0.015
			var yaw := atan2(-dir.x, dir.y)
			var xf := Transform3D(Basis(Vector3.UP, yaw), W(m.x, m.y, hh - 0.2))
			geo.obox(xf, Vector3(w, 0.4, dir.length() + 0.5), STONE_STREET, 1)
			var ea := pa.lerp(pb, 0.04)
			geo.obox(Transform3D(xf.basis, W(ea.x, ea.y, hh - 0.18) + xf.basis.z * 0.2), Vector3(w, 0.37, 0.12), Kit.C(Kit.PLASTER, 0.68, 0.65, 0.59), 1)


## The name of an outdoor spot, the way the radio says it ("" = nowhere in particular).
func place_at(x: float, y: float) -> String:
	if x > 76.0 and x < 204.0 and y > 180.0:
		return "the fort"
	if y > 172.5:
		if x > 126.0 and x < 136.0:
			return "Main Street"
		for p in paths:
			var c := on_path(p, Vector2(x, y))
			if c.x < 3.5:
				return p["name"]
		if x > 204.0:
			return "the radar hill"
		return "Donkey Steps" if x < 76.0 else "Fort Road"
	var lh: Array = plan["lighthouse"]
	if Vector2(x - float(lh[0]), y - float(lh[1])).length() < 9.0:
		return "the lighthouse"
	if y < 50.0:
		for p: Array in plan["piers"]:
			if x >= float(p[0]) - 1.0 and x <= float(p[0]) + float(p[2]) + 1.0:
				return "the pier"
		if x > 220.0:
			return "the breakwater"
		return "the beach" if x < 60.0 else ""
	if x > 106.0 and x < 155.0 and y > 112.5 and y < 143.5 or x > 96.0 and x < 107.0 and y > 112.5 and y < 124.0:
		return "the square"
	var s := street_at(x, y)
	if not s.is_empty():
		return s["name"]
	if y < 66.0:
		return "the beach" if x < 56.0 else "the quay"
	return ""
