extends "res://scripts/line/place_avalanche_props.gd"
## What stands about out of doors in the snow village of level 11: the station's platform, the railway and its tunnel, the hot
## spring, paper lamps along the streets, the forest, the mountains. Snow walls, fences, trees and sledges come from level 3's props.
## More kinds for the plan's "things": snowman, handcart (the luggage trolley of a station).

const Mats := preload("res://scripts/line/place_train_look.gd")
const INK := Color(0.055, 0.05, 0.05, 16 / 255.0)
const PAPER := Color(0.84, 0.79, 0.66, 16 / 255.0)
const BEAM := Color(0.155, 0.105, 0.072, 2 / 255.0)
const RAIL := Color(0.30, 0.27, 0.25, 7 / 255.0)
const STONE := Color(0.40, 0.395, 0.39, 21 / 255.0)
const TRACK := 166.0                    # where the railway runs (x), and its level
const BED := 2.0
const TOP := 3.1                        # the platform
const PLAT := [151.6, 32.0, 164.2, 70.0]
const MOUTH := 15.9                     # the front of the tunnel (y), half its width, where the arch begins and how high it goes
const HALF := 2.9
const SPRINGS := 6.0
const CROWN := 8.6
const POOL := [36.4, 127.6, 45.8, 135.2]

class Deep:                             # daylight that ends a few metres into a tunnel
	var z := 0.0
	var lamps := PackedVector3Array()
	func light_at(p: Vector3) -> Vector2:
		var w := 0.0
		for l in lamps:
			w += 0.5 / (1.0 + p.distance_squared_to(l) * 0.16)
		return Vector2(0.10 + 0.72 * exp(-maxf(p.z - z, 0.0) / 3.4), w)

var pool := Kit.Geo.new()               # the water of the hot spring (its own material)
var lamp_spots: Array = []              # where a real light helps the painted ones


func parts() -> Array:
	return [_platform, _railway, _tunnel, _spring, sandbag_walls, things, _snow_walls, _strings, _fences, _forest, _peaks, edges]


func edges() -> void:
	var hh: Array = [-3.0, 48.0]
	for e: Array in plan.get("edges", []):
		for k in range(1, e.size()):
			edge(e[k - 1][0], e[k - 1][1], e[k][0], e[k][1], float(hh[0]) - 3.0, float(hh[1]))
	edge(TRACK - HALF - 0.3, 2.2, TRACK + HALF + 0.3, 2.2, 0.0, 9.0)     # nobody goes deeper into the mountain than this


func thing(kind: String, x: float, y: float, yaw: float) -> void:
	match kind:
		"snowman": _snowman(x, y)
		"handcart": _handcart(x, y, yaw)
		_: super.thing(kind, x, y, yaw)


# ================================================================ the platform
func _platform() -> void:
	place = "the platform"
	var x0: float = PLAT[0]
	var y0: float = PLAT[1]
	var x1: float = PLAT[2]
	var y1: float = PLAT[3]
	var m := geo(158.0, 50.0)
	bx(x0, y0, BED - 1.0, x1, y1, TOP, Kit.C(Kit.ASHLAR, 0.42, 0.41, 0.40), "stone", Kit.SKIP_BOTTOM | Kit.SKIP_TOP)
	var li := Under.new()
	li.g = g
	li.r = [150.4, 38.6, 156.4, 61.4]
	li.shut = ""
	for y: float in [42.0, 47.4, 52.8, 58.2]:
		li.lamps.append(W(153.8, y, TOP + 3.0))
	var nx := 8
	var ny := 19
	for i in nx:                                                   # trodden snow in the open, stone under the roof
		for j in ny:
			var a := lerpf(x0, x1, float(i) / nx)
			var b := lerpf(x0, x1, float(i + 1) / nx)
			var c := lerpf(y0, y1, float(j) / ny)
			var d := lerpf(y0, y1, float(j + 1) / ny)
			var dry := b < 156.5 and c > 38.0 and d < 62.1
			m.lit = li if dry else null
			m.day = Vector2(1, 0)
			m.quad(W(a, d, TOP), W(b, d, TOP), W(b, c, TOP), W(a, c, TOP), Vector3.UP, Kit.C(Kit.PAVING, 0.42, 0.41, 0.40) if dry else Color(0.72, 0.10, 0.0, SNOWY))
	m.lit = null
	m.day = Snow.CLEAR
	bx(x1 - 0.34, y0, TOP - 0.02, x1 + 0.06, y1, TOP + 0.03, Kit.C(Kit.CONCRETE, 0.52, 0.51, 0.49))
	bx(x1 - 0.95, y0 + 0.2, TOP, x1 - 0.72, y1 - 0.2, TOP + 0.008, Kit.C(Kit.PLAIN, 0.74, 0.54, 0.09), "", 1)          # stand behind the yellow line
	for e: float in [y0, y1]:
		bx(x0, e - 0.03, TOP - 0.02, 158.4, e + 0.03, TOP + 0.02, Kit.C(Kit.CONCRETE, 0.52, 0.51, 0.49))
	m.day = Vector2(1, 0)
	_canopy(li)
	for y: float in [36.4, 65.6]:                                  # lamps at both ends, and signs that say nothing in any language
		_lamp_tall_at(160.6, y, TOP)
	for y: float in [40.4, 60.6]:
		_name_board(161.4, y)
	for e: Array in [[153.2, 44.0], [153.2, 55.6], [152.6, 36.0]]:
		_bench(e[0], e[1], PI * 0.5)
	_bell(156.1, 50.5)
	place = ""


## Level 3's snow (its colour channels: how trodden, how icy, how bare).
const SNOWY := 40 / 255.0


## A roof on wooden posts along the station's side of the platform, snow on it, lamps under it.
func _canopy(li: Under) -> void:
	var m := geo(154.0, 50.0)
	var y0 := 38.6
	var y1 := 61.4
	var lo := TOP + 3.05
	var hi := TOP + 3.75
	var a := W(156.6, y0, lo)
	var b := W(156.6, y1, lo)
	var c := W(151.1, y1, hi)
	var d := W(151.1, y0, hi)
	m.lit = li
	for i in 14:
		for j in 3:
			var p0 := a.lerp(b, i / 14.0).lerp(d.lerp(c, i / 14.0), j / 3.0)
			var p1 := a.lerp(b, (i + 1) / 14.0).lerp(d.lerp(c, (i + 1) / 14.0), j / 3.0)
			var p2 := a.lerp(b, (i + 1) / 14.0).lerp(d.lerp(c, (i + 1) / 14.0), (j + 1) / 3.0)
			var p3 := a.lerp(b, i / 14.0).lerp(d.lerp(c, i / 14.0), (j + 1) / 3.0)
			m.face(p0, p1, p2, p3, Kit.C(Kit.BOARDS, 0.36, 0.26, 0.17), Vector3.DOWN)
	for y: float in [39.2, 44.8, 50.4, 56.0, 60.8]:
		bx(155.62, y - 0.11, TOP, 155.84, y + 0.11, lo + 0.05, BEAM, "wood", 3)
		bx(155.52, y - 0.21, TOP, 155.94, y + 0.21, TOP + 0.35, Kit.C(Kit.ASHLAR, 0.42, 0.41, 0.40), "stone", 1)
		var p := W(155.73, y, lo - 0.75)
		m.tube(p, W(154.7, y, lo + 0.12), 0.055, 0.055, 6, BEAM, false, false)
		m.tube(p, W(156.4, y, lo - 0.02), 0.055, 0.055, 6, BEAM, false, false)
		m.obox(_slope(156.5, y, lo - 0.10, 151.2, y, hi - 0.10), Vector3(0.16, 0.20, 5.4), BEAM, 0)
		take(155.73, y, 0.3)
	bx(155.64, y0 + 0.1, lo - 0.02, 155.82, y1 - 0.1, lo + 0.18, BEAM)
	for q in 4:
		_paper_lamp(m, W(153.8, 42.0 + q * 5.4, TOP + 2.55), 0.16, 0.46, q % 2 == 0)
		m.tube(W(153.8, 42.0 + q * 5.4, TOP + 2.85), W(153.8, 42.0 + q * 5.4, TOP + 3.45), 0.008, 0.008, 3, IRON, false, false)
	m.lit = null
	lamp_spots.append(W(153.8, 47.4, TOP + 2.4))
	lamp_spots.append(W(153.8, 58.2, TOP + 2.4))
	m.day = Snow.CLEAR
	var up := Vector3(0, 0.12, 0)
	m.face(a, b, b + up, a + up, BEAM, Vector3(1, 0, 0))
	m.face(a, d, d + up, a + up, BEAM, Vector3(0, 0, 1))
	m.face(b, c, c + up, b + up, BEAM, Vector3(0, 0, -1))
	m.day = Vector2(1, 0)
	_roof_blanket(m, a + up, b + up, c + up, d + up, 0.34)
	Snow.icicles(m, a + Vector3(0.03, 0, 0), b + Vector3(0.03, 0, 0), rng, 1.1)
	sol.hull(PackedVector3Array([a, b, c, d, a + up * 3.4, b + up * 3.4, c + up * 3.4, d + up * 3.4]), "snow")


func _paper_lamp(m: Kit.Geo, p: Vector3, r: float, h: float, red: bool) -> void:
	var mid := Kit.C(Kit.GLOW, 0.58, 0.13, 0.055) if red else Kit.C(Kit.GLOW, 0.64, 0.35, 0.15)
	var end := Color(mid.r * 0.7, mid.g * 0.7, mid.b * 0.7, mid.a)
	m.tube(p - Vector3(0, h * 0.5, 0), p - Vector3(0, h * 0.28, 0), r * 0.72, r, 10, end, false, false)
	m.tube(p - Vector3(0, h * 0.28, 0), p + Vector3(0, h * 0.28, 0), r, r, 10, mid, false, false)
	m.tube(p + Vector3(0, h * 0.28, 0), p + Vector3(0, h * 0.5, 0), r, r * 0.72, 10, end, false, false)
	for s: float in [-0.5, 0.5]:
		m.tube(p + Vector3(0, h * s - 0.02, 0), p + Vector3(0, h * s + 0.02, 0), r * 0.76, r * 0.76, 10, INK, true, true)


## A lamp post with a paper lamp hanging from its arm.
func _lamp_tall_at(x: float, y: float, h: float, dir := Vector2(1, 0)) -> void:
	var c := W(x, y, h)
	var m := geo(x, y)
	var arm := Vector3(dir.x, 0, -dir.y)
	m.box(c.x - 0.06, c.y - 0.3, c.z - 0.06, c.x + 0.06, c.y + 3.3, c.z + 0.06, BEAM, 1)
	m.tube(c + Vector3(0, 3.05, 0) - arm * 0.15, c + Vector3(0, 3.05, 0) + arm * 0.72, 0.035, 0.035, 5, BEAM, true, true)
	m.tube(c + Vector3(0, 2.55, 0), c + Vector3(0, 3.02, 0) + arm * 0.42, 0.028, 0.028, 5, BEAM, false, false)
	m.dome(c + Vector3(0, 3.29, 0), Vector3(0.12, 0.13, 0.12), 7, 3, Snow.WHITE)
	_paper_lamp(m, c + Vector3(0, 2.62, 0) + arm * 0.62, 0.17, 0.50, (roundi(x) + roundi(y)) % 3 == 0)
	m.tube(c + Vector3(0, 2.87, 0) + arm * 0.62, c + Vector3(0, 3.04, 0) + arm * 0.62, 0.006, 0.006, 3, IRON, false, false)
	solid(x - 0.08, y - 0.08, h - 0.2, x + 0.08, y + 0.08, h + 3.2, "wood")
	take(x, y, 0.15)


## The station's board: shapes instead of letters, a mountain, two dots for the stations before and after.
func _name_board(x: float, y: float) -> void:
	var c := W(x, y, TOP)
	var m := geo(x, y)
	for s: float in [-0.85, 0.85]:
		m.box(c.x - 0.05, c.y, c.z + s - 0.05, c.x + 0.05, c.y + 2.15, c.z + s + 0.05, BEAM, 1)
	m.box(c.x - 0.03, c.y + 1.20, c.z - 1.0, c.x + 0.03, c.y + 2.02, c.z + 1.0, Kit.C(Kit.PLAIN, 0.82, 0.80, 0.74), 0)
	for s: float in [-1.0, 1.0]:
		var X := c.x + s * 0.034
		var n := Vector3(s, 0, 0)
		m.box(X - 0.004, c.y + 1.30, c.z - 0.98, X + 0.004, c.y + 1.40, c.z + 0.98, Kit.C(Kit.PLAIN, 0.10, 0.28, 0.46), 0)
		m.tri(Vector3(X, c.y + 1.92, c.z), Vector3(X, c.y + 1.48, c.z - 0.34), Vector3(X, c.y + 1.48, c.z + 0.34), n, Kit.C(Kit.PLAIN, 0.16, 0.24, 0.34))
		m.tri(Vector3(X + s * 0.003, c.y + 1.92, c.z), Vector3(X + s * 0.003, c.y + 1.76, c.z - 0.124), Vector3(X + s * 0.003, c.y + 1.76, c.z + 0.124), n, Kit.C(Kit.PLAIN, 0.70, 0.10, 0.07))
		for e: float in [-0.75, 0.75]:
			m.tube(Vector3(X - s * 0.002, c.y + 1.35, c.z + e), Vector3(X + s * 0.006, c.y + 1.35, c.z + e), 0.07, 0.07, 10, PAPER, false, true)
	Snow.heap(m, PackedVector3Array([c + Vector3(0, 2.0, -1.0), c + Vector3(0, 2.02, -0.4), c + Vector3(0, 2.02, 0.4), c + Vector3(0, 2.0, 1.0)]), 0.14, 0.12, rng)
	sol.box(c.x - 0.05, c.y, c.z - 0.92, c.x + 0.05, c.y + 2.1, c.z + 0.92, "wood")
	cover(x, y, TOP, Vector3(0.12, 1.9, 1.8), 0.0)
	take(x, y, 1.0)


func _bench(x: float, y: float, yaw: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var bs := B3(yaw)
	var m := geo(x, y, true)
	for q in 3:
		tb(m, c, bs, -0.9, 0.42, -0.22 + q * 0.15, 0.9, 0.46, -0.10 + q * 0.15, OAK, 0)
	for q in 2:
		tb(m, c, bs, -0.9, 0.60 + q * 0.17, 0.24, 0.9, 0.72 + q * 0.17, 0.27, OAK, 0)
	for s: float in [-0.75, 0.75]:
		tb(m, c, bs, s - 0.03, 0.0, -0.2, s + 0.03, 0.42, 0.25, IRON)
		tb(m, c, bs, s - 0.03, 0.42, 0.22, s + 0.03, 0.92, 0.26, IRON)
	sol.cbox(c + Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 0.5), yaw, "wood")
	cover_boxes.append([c, Vector3(1.8, 0.9, 0.5), yaw, place])
	take(x, y, 0.9)


## The stationmaster's bell and a clock on a post: a quarter to eight.
func _bell(x: float, y: float) -> void:
	var c := W(x - 0.36, y, TOP)
	var m := geo(x, y)
	m.tube(c + Vector3(0.1, 2.05, 0), c + Vector3(0.1, 2.25, 0), 0.14, 0.06, 10, Kit.C(Kit.METAL, 0.62, 0.44, 0.16), false, true)
	for s: float in [-1.0, 1.0]:
		var p := c + Vector3(0, 2.62, 0)
		m.tube(p, p + Vector3(0, 0, s * 0.13), 0.30, 0.30, 18, INK, false, true)
		m.tube(p + Vector3(0, 0, s * 0.13), p + Vector3(0, 0, s * 0.14), 0.26, 0.26, 18, Kit.C(Kit.GLOW, 0.24, 0.22, 0.17), false, true)
		for e: Array in [[(7.75 / 12.0) * TAU, 0.13, 0.016], [0.75 * TAU, 0.20, 0.010]]:
			m.tube(p + Vector3(0, 0, s * 0.15), p + Vector3(sin(e[0]) * s, cos(e[0]), 0) * float(e[1]) + Vector3(0, 0, s * 0.15), e[2], e[2], 5, INK, true, true)


# ================================================================ the railway
func _railway() -> void:
	var y := 1.0
	var m := geo(TRACK, 50.0)
	while y < 330.0:                                               # sleepers looking out of the snow
		if fmod(y, 32.0) < 0.63:
			m = geo(TRACK, y + 1.0)
		m.day = Snow.CLEAR if roundi(y * 1.6) % 3 else Vector2(1, 0)
		m.box(g.wx(TRACK - 1.18), BED - 0.1, g.wz(y + 0.12), g.wx(TRACK + 1.18), BED + 0.075, g.wz(y - 0.12), Kit.C(Kit.WOOD, 0.20, 0.155, 0.12), 1)
		m.day = Vector2(1, 0)
		y += 0.62
	for s: float in [-0.72, 0.72]:
		for q in 6:
			var a := q * 55.0
			geo(TRACK, a + 20.0).day = Snow.CLEAR
			bx(TRACK + s - 0.035, a, BED + 0.07, TRACK + s + 0.035, a + 55.0, BED + 0.25, RAIL, "", 1)
			geo(TRACK, a + 20.0).day = Vector2(1, 0)
	# poles with wires on the forest side
	var last := Vector3.INF
	for q in 12:
		var py_ := 21.0 + q * 24.0
		var c := W(171.6, py_, g.ground(171.6, py_) - 0.3)
		var pm := geo(171.6, py_)
		pm.tube(c, c + Vector3(0, 7.3, 0), 0.13, 0.09, 7, BEAM, false, true)
		pm.box(c.x - 0.75, c.y + 6.45, c.z - 0.05, c.x + 0.75, c.y + 6.57, c.z + 0.05, BEAM, 0)
		pm.dome(c + Vector3(0, 7.28, 0), Vector3(0.14, 0.12, 0.14), 7, 3, Snow.WHITE)
		for e: float in [-0.62, 0.0, 0.62]:
			pm.tube(c + Vector3(e, 6.57, 0), c + Vector3(e, 6.74, 0), 0.04, 0.03, 6, Kit.C(Kit.PLAIN, 0.60, 0.66, 0.64))
			if last != Vector3.INF:
				var p := last + Vector3(e, 6.74, 0)
				var r := c + Vector3(e, 6.74, 0)
				for t in 5:
					var t0 := t / 5.0
					var t1 := (t + 1) / 5.0
					geo(171.6, py_ - 12.0, true).tube(p.lerp(r, t0) - Vector3(0, sin(t0 * PI) * 0.6, 0), p.lerp(r, t1) - Vector3(0, sin(t1 * PI) * 0.6, 0), 0.012, 0.012, 3, INK, false, false)
		last = c
	# the signal at the end of the platform: its red arm is up
	var s0 := W(162.9, 76.6, g.ground(162.9, 76.6))
	var sm := geo(162.9, 76.6)
	sm.tube(s0 - Vector3(0, 0.3, 0), s0 + Vector3(0, 6.2, 0), 0.09, 0.07, 8, Kit.C(Kit.METAL, 0.62, 0.62, 0.60), false, true)
	sm.obox(Transform3D(Basis(), s0 + Vector3(-0.62, 5.7, 0.12)), Vector3(1.25, 0.22, 0.03), Kit.C(Kit.PLAIN, 0.70, 0.07, 0.05), 0)
	sm.obox(Transform3D(Basis(), s0 + Vector3(-1.0, 5.7, 0.137)), Vector3(0.12, 0.22, 0.01), PAPER, 0)
	sm.box(s0.x - 0.14, s0.y + 5.0, s0.z + 0.05, s0.x + 0.14, s0.y + 5.4, s0.z + 0.25, INK, 0)
	sm.tube(s0 + Vector3(0, 5.2, 0.25), s0 + Vector3(0, 5.2, 0.27), 0.09, 0.09, 10, Kit.C(Kit.GLOW, 1.0, 0.08, 0.05), false, true)
	for q in 9:
		sm.tube(s0 + Vector3(-0.16, 0.6 + q * 0.5, -0.12), s0 + Vector3(0.16, 0.6 + q * 0.5, -0.12), 0.012, 0.012, 4, STEEL)
	solid(162.8, 76.5, s0.y - 0.2, 163.0, 76.7, s0.y + 4.0, "metal")
	take(162.9, 76.6, 0.3)


# ================================================================ the tunnel
static func arch(u: float) -> float:                               # how high the opening is, u metres beside its middle
	return SPRINGS + (CROWN - SPRINGS) * sqrt(maxf(0.0, 1.0 - (u / HALF) * (u / HALF)))


func _tunnel() -> void:
	place = "the railway tunnel"
	var cl: Array = g._cliff
	var back: float = g._ys[g._line(g._ys, float(cl[0]) - 0.65)]       # the last row of ground up on the mountain
	var m := geo(TRACK, MOUTH)
	var xl := []
	for x: float in g._xs:
		if x > float(cl[1]) - 0.6 and x < float(cl[2]) + 0.6:
			xl.append(x)
	for q in 25:
		xl.append(TRACK - HALF + HALF * 2.0 * q / 24.0)
	xl.append_array([TRACK - HALF - 0.01, TRACK + HALF + 0.01])
	xl.sort()
	var xs: PackedFloat32Array = g._lines(xl, float(cl[1]) - 0.6, float(cl[2]) + 0.6)
	for q in xs.size() - 1:
		var a := xs[q]
		var b := xs[q + 1]
		var ta: float = g.nature(a, back) + 0.35
		var tb_: float = g.nature(b, back) + 0.35
		var open_ := (a + b) * 0.5 > TRACK - HALF and (a + b) * 0.5 < TRACK + HALF
		var la := arch(a - TRACK) if open_ else minf(g.nature(a, 16.1), g.nature(b, 16.1)) - 0.5
		var lb := arch(b - TRACK) if open_ else la
		m.face(W(a, MOUTH, ta), W(b, MOUTH, tb_), W(b, MOUTH, lb), W(a, MOUTH, la), STONE, Vector3(0, 0, -1))
		m.face(W(a, MOUTH, ta), W(b, MOUTH, tb_), W(b, back - 0.1, tb_), W(a, back - 0.1, ta), Snow.WHITE, Vector3.UP)
	for s: float in [-1.0, 1.0]:                                   # buttresses, the ends of the wall, a coping with snow
		var e := TRACK + s * (HALF + 0.9)
		bx(e - 0.45, MOUTH, BED - 0.6, e + 0.45, MOUTH + 0.45, 9.8, STONE, "stone")
		bx(e - 0.55, MOUTH, 9.8, e + 0.55, MOUTH + 0.55, 10.1, Kit.C(Kit.CONCRETE, 0.48, 0.47, 0.46))
		var x := float(cl[1]) if s < 0.0 else float(cl[2])
		m.face(W(x, MOUTH, g.nature(x, back) + 0.3), W(x, back - 0.1, g.nature(x, back) + 0.3), W(x, back - 0.1, 0.5), W(x, MOUTH, 0.5), STONE, Vector3(s, 0, 0))
	bx(TRACK - 4.4, MOUTH, 10.1, TRACK + 4.4, MOUTH + 0.35, 10.5, Kit.C(Kit.CONCRETE, 0.48, 0.47, 0.46))
	Snow.heap(m, PackedVector3Array([W(TRACK - 4.4, MOUTH + 0.1, 10.45), W(TRACK - 2.0, MOUTH + 0.1, 10.5), W(TRACK + 2.0, MOUTH + 0.1, 10.5), W(TRACK + 4.4, MOUTH + 0.1, 10.45)]), 0.5, 0.42, rng)
	var n := 17                                                    # the ring of stones round the opening
	for q in n:
		var t := PI * (q + 0.5) / n
		var p := Vector2(-cos(t) * (HALF + 0.24), SPRINGS + sin(t) * (CROWN - SPRINGS + 0.24))
		var turn := atan2(sin(t) * HALF, -cos(t) * (CROWN - SPRINGS)) - PI * 0.5
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), turn), W(TRACK + p.x, MOUTH + 0.04, p.y)), Vector3(0.52, 0.56, 0.22), Kit.C(Kit.CONCRETE, 0.44 + 0.05 * (q % 2), 0.43 + 0.05 * (q % 2), 0.42 + 0.05 * (q % 2)), 0)
	for q in 5:
		for s: float in [-1.0, 1.0]:
			bx(TRACK + s * (HALF + 0.24) - 0.26, MOUTH - 0.02, BED - 0.2 + q * 0.82, TRACK + s * (HALF + 0.24) + 0.26, MOUTH + 0.15, BED + 0.60 + q * 0.82, Kit.C(Kit.CONCRETE, 0.45 + 0.05 * (q % 2), 0.44 + 0.05 * (q % 2), 0.43 + 0.05 * (q % 2)))
	Snow.icicles(m, W(TRACK - 1.6, MOUTH + 0.1, arch(1.6) + 0.02), W(TRACK + 1.6, MOUTH + 0.1, arch(1.6) + 0.02), rng, 1.2)
	# inside: walls, a vault of bricks, a lamp, and then only the dark
	var li := Deep.new()
	li.z = g.wz(MOUTH)
	li.lamps.append(W(TRACK - HALF + 0.3, 9.0, 5.2))
	m.lit = li
	var brick := Kit.C(Kit.ASHLAR, 0.33, 0.30, 0.28)
	var ring := [Vector2(-HALF, BED - 0.1), Vector2(-HALF, 4.0)]
	for q in 13:
		var u := -HALF + HALF * 2.0 * q / 12.0
		ring.append(Vector2(u, arch(u)))
	ring.append_array([Vector2(HALF, 4.0), Vector2(HALF, BED - 0.1)])
	for j in 9:
		var ya := MOUTH - j * 2.0
		var yb := ya - 2.0
		for q in ring.size() - 1:
			var p: Vector2 = ring[q]
			var r: Vector2 = ring[q + 1]
			m.face(W(TRACK + p.x, ya, p.y), W(TRACK + r.x, ya, r.y), W(TRACK + r.x, yb, r.y), W(TRACK + p.x, yb, p.y), brick, Vector3(-(p.x + r.x), (SPRINGS - (p.y + r.y) * 0.5) * 2.0 if q > 1 and q < 14 else 0.0, 0))
		m.quad(W(TRACK - HALF, ya, BED), W(TRACK + HALF, ya, BED), W(TRACK + HALF, yb, BED), W(TRACK - HALF, yb, BED), Vector3.UP, Kit.C(Kit.PLAIN, 0.17, 0.165, 0.16))
	m.lit = null
	m.day = Vector2(0.0, 0.0)
	m.face(W(TRACK - HALF, 0.0, 9.0), W(TRACK + HALF, 0.0, 9.0), W(TRACK + HALF, 0.0, 1.0), W(TRACK - HALF, 0.0, 1.0), Color(0.0, 0.0, 0.0, Kit.PLAIN / 255.0), Vector3(0, 0, -1))
	m.day = Vector2(1, 0)
	var lp := W(TRACK - HALF + 0.12, 9.0, 5.2)
	m.box(lp.x - 0.1, lp.y - 0.12, lp.z - 0.12, lp.x + 0.12, lp.y + 0.16, lp.z + 0.12, Kit.C(Kit.GLOW, 1.0, 0.60, 0.28), 0)
	# what's solid
	var x0 := TRACK - HALF
	var x1 := TRACK + HALF
	solid(float(cl[1]) - 0.4, 14.9, 0.5, x0, MOUTH, 11.7, "stone")
	solid(x1, 14.9, 0.5, float(cl[2]) + 0.4, MOUTH, 11.7, "stone")
	solid(x0, 14.9, CROWN, x1, MOUTH, 11.7, "stone")
	solid(x0 - 0.5, -2.0, 0.5, x0, 15.0, 9.2, "stone")
	solid(x1, -2.0, 0.5, x1 + 0.5, 15.0, 9.2, "stone")
	solid(x0 - 0.5, -2.0, CROWN, x1 + 0.5, 15.0, 9.2, "stone")
	solid(x0, -2.0, 1.0, x1, 16.2, BED, "gravel")
	for s: float in [-1.0, 1.0]:                                   # snow has drifted in at both sides of the mouth
		m.dome(W(TRACK + s * 2.5, MOUTH - 0.4, BED - 0.05), Vector3(0.7, 0.30, 1.9), 10, 3, Snow.WHITE)
	place = ""


# ================================================================ the hot spring
func _spring() -> void:
	place = "the hot spring"
	var x0: float = POOL[0]
	var y0: float = POOL[1]
	var x1: float = POOL[2]
	var y1: float = POOL[3]
	var h: float = g.nature((x0 + x1) * 0.5, y0 - 0.2)
	var m := geo((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var wet := Kit.C(Kit.ROCK, 0.36, 0.35, 0.34)
	var deep := h - 0.62
	m.day = Snow.CLEAR
	m.quad(W(x0, y1, deep), W(x1 - 2.6, y1, deep), W(x1 - 2.6, y0, deep), W(x0, y0, deep), Vector3.UP, wet)
	m.face(W(x1 - 2.6, y1, deep), W(x1, y1, h - 0.02), W(x1, y0, h - 0.02), W(x1 - 2.6, y0, deep), wet, Vector3.UP)          # it slopes up on the east side: you can wade in and out
	for e: Array in [[x0, y0, x1, y0, Vector3(0, 0, -1)], [x1, y1, x0, y1, Vector3(0, 0, 1)], [x0, y1, x0, y0, Vector3(1, 0, 0)]]:
		m.face(W(e[0], e[1], h + 0.03), W(e[2], e[3], h + 0.03), W(e[2], e[3], deep - 0.1), W(e[0], e[1], deep - 0.1), wet, e[4])
	m.day = Vector2(1, 0)
	sol.tri_quad(W(x0, y1, deep), W(x1 - 2.6, y1, deep), W(x1 - 2.6, y0, deep), W(x0, y0, deep), "stone")
	sol.tri_quad(W(x1 - 2.6, y1, deep), W(x1, y1, h), W(x1, y0, h), W(x1 - 2.6, y0, deep), "stone")
	solid(x0 - 0.4, y0 - 0.4, deep - 0.6, x1, y0, h - 0.02, "stone")
	solid(x0 - 0.4, y1, deep - 0.6, x1, y1 + 0.4, h - 0.02, "stone")
	solid(x0 - 0.4, y0, deep - 0.6, x0, y1, h - 0.02, "stone")
	var top := h - 0.13
	pool.quad(W(x0, y1, top), W(x1, y1, top), W(x1, y0, top), W(x0, y0, top), Vector3.UP, Color.WHITE)
	# boulders all round, with snow on them, but not on the east side
	var c := Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var r := Vector2((x1 - x0) * 0.5 + 0.35, (y1 - y0) * 0.5 + 0.3)
	for q in 26:
		var t := q * TAU / 26.0
		var d := Vector2(cos(t), sin(t))
		var k := 1.0 / maxf(absf(d.x), absf(d.y))
		var p := c + Vector2(d.x * r.x, d.y * r.y) * lerpf(k, 1.0, 0.22)
		if p.x > x1 - 1.3 and absf(p.y - c.y) < 2.7:
			continue
		var s := rng.randf_range(0.75, 1.35)
		_rock(p.x, p.y, h + s * 0.06, s, true)
		take(p.x, p.y, s * 0.5)
	for e: Array in [[x0 - 0.7, y1 + 0.42, x1 - 1.2, y1 + 0.42], [x0 - 0.7, y0 - 0.42, x1 - 1.2, y0 - 0.42], [x0 - 0.42, y0 - 0.7, x0 - 0.42, y1 + 0.7]]:
		var a := W(e[0], e[1], h - 0.05)                                 # and snow between them: no gaps to get caught in
		var b := W(e[2], e[3], h - 0.05)
		var line := PackedVector3Array()
		for q in 7:
			line.append(a.lerp(b, q / 6.0))
		Snow.heap(m, line, 1.0, 0.72, rng)
		sol.cbox((a + b) * 0.5 + Vector3(0, 0.3, 0), Vector3(absf(b.x - a.x) + 0.5, 0.75, absf(b.z - a.z) + 0.5), 0.0, "snow")
		cover_boxes.append([(a + b) * 0.5 + Vector3(0, 0.05, 0), Vector3(absf(b.x - a.x) + 0.6, 0.85, absf(b.z - a.z) + 0.6), 0.0, place])
	for q in 4:                                                    # some stand in the water: a monkey likes a dry seat
		_rock(x0 + 1.7 + q * 1.5, y0 + 1.4 + fmod(q * 2.9, 4.6), deep + 0.18, 0.62 + 0.1 * (q % 2), true)
	# warm water comes out of a wooden pipe
	var p0 := W(x0 - 0.9, y1 - 1.9, h + 0.95)
	var p1 := W(x0 + 0.75, y1 - 1.9, h + 0.62)
	m.tube(p0, p1, 0.10, 0.10, 9, BEAM, true, false)
	m.box(p0.x + 0.2, p0.y - 1.3, p0.z - 0.07, p0.x + 0.34, p0.y - 0.10, p0.z + 0.07, BEAM, 1)
	for q in 5:
		pool.tube(p1 + Vector3(q * 0.045, -0.02 - q * q * 0.028, 0), p1 + Vector3((q + 1) * 0.045, -0.02 - (q + 1) * (q + 1) * 0.028, 0), 0.055, 0.06, 7, Color.WHITE, false, false)
	# a wooden step with buckets and towels beside it, a rail to hang things on
	var sx := x1 + 1.5
	bx(sx, y0 - 0.3, h - 0.1, sx + 1.1, y0 + 1.5, h + 0.16, Kit.C(Kit.BOARDS, 0.44, 0.32, 0.21), "wood", 1)
	for q in 3:
		var b := W(sx + 0.3 + (q % 2) * 0.45, y0 + 0.1 + q * 0.5, h + 0.16)
		m.tube(b, b + Vector3(0, 0.24, 0), 0.13, 0.16, 11, Kit.C(Kit.WOOD, 0.56, 0.41, 0.25), false, false)
		m.tube(b + Vector3(0, 0.04, 0), b + Vector3(0, 0.05, 0), 0.12, 0.12, 11, OAK, false, true)
		m.tube(b + Vector3(0, 0.15, 0), b + Vector3(0, 0.18, 0), 0.156, 0.160, 11, Kit.C(Kit.METAL, 0.62, 0.44, 0.16), false, false)
	sx -= 1.0                                                      # (the towels hang on the south side, out of the view)
	y0 -= 2.6
	for s: float in [0.0, 1.8]:
		var t := W(sx + 2.0, y0 + s, h)
		m.box(t.x - 0.04, t.y - 0.2, t.z - 0.04, t.x + 0.04, t.y + 1.5, t.z + 0.04, BEAM, 1)
	var ra := W(sx + 2.0, y0, h + 1.45)
	var rb := W(sx + 2.0, y0 + 1.8, h + 1.45)
	m.tube(ra, rb, 0.025, 0.025, 6, BEAM, true, true)
	for q in 2:
		var a := ra.lerp(rb, 0.12 + q * 0.44)
		m.hanging(a, ra.lerp(rb, 0.44 + q * 0.44), Vector3(0, -0.85, 0), [Kit.C(Kit.CLOTH, 0.78, 0.76, 0.70), Kit.C(Kit.CLOTH, 0.12, 0.24, 0.44)][q])
	sol.cbox((ra + rb) * 0.5 - Vector3(0, 0.7, 0), Vector3(0.1, 1.4, 1.9), 0.0, "wood")
	take(sx + 2.0, y0 + 0.9, 1.0)
	take(sx + 1.5, y0 + 3.2, 1.0)
	place = ""


# ================================================================ small things
func _snowman(x: float, y: float) -> void:
	if not clear_of(x, y, 0.5):
		return
	take(x, y, 0.6)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.dome(c + Vector3(0, 0.40, 0), Vector3(0.52, 0.48, 0.52), 14, 8, Snow.WHITE, -PI * 0.4)
	m.dome(c + Vector3(0, 1.05, 0), Vector3(0.37, 0.36, 0.37), 13, 8, Snow.WHITE, -PI * 0.5)
	m.dome(c + Vector3(0, 1.55, 0), Vector3(0.26, 0.26, 0.26), 12, 8, Snow.WHITE, -PI * 0.5)
	var a := rng.randf() * TAU
	var f := Vector3(sin(a), 0, cos(a))
	var s := Vector3(f.z, 0, -f.x)
	m.day = Snow.CLEAR
	m.tube(c + Vector3(0, 1.55, 0) + f * 0.22, c + Vector3(0, 1.52, 0) + f * 0.50, 0.045, 0.006, 7, Kit.C(Kit.PLAIN, 0.84, 0.34, 0.06), false, false)
	for e: float in [-1.0, 1.0]:
		m.dome(c + Vector3(0, 1.63, 0) + f * 0.225 + s * e * 0.10, Vector3(0.028, 0.028, 0.028), 6, 4, INK, -PI * 0.5)
		m.tube(c + Vector3(0, 1.10, 0) + s * e * 0.32, c + Vector3(0, 1.42, 0) + s * e * 0.82 + f * 0.1, 0.020, 0.010, 5, OAK)
	for q in 3:
		m.dome(c + Vector3(0, 0.90 + q * 0.14, 0) + f * (0.345 + 0.01 * q), Vector3(0.026, 0.026, 0.026), 6, 4, INK, -PI * 0.5)
	m.tube(c + Vector3(0, 1.31, 0), c + Vector3(0, 1.40, 0), 0.26, 0.24, 12, Kit.C(Kit.CLOTH, 0.62, 0.10, 0.08), false, false)          # a scarf and a bucket for a hat
	m.tube(c + Vector3(0, 1.74, 0), c + Vector3(0.03, 2.02, 0), 0.21, 0.16, 11, Kit.C(Kit.METAL, 0.14, 0.24, 0.36), true, true)
	m.day = Vector2(1, 0)
	sol.cbox(c + Vector3(0, 0.75, 0), Vector3(0.7, 1.5, 0.7), 0.0, "snow")
	cover_boxes.append([c, Vector3(0.9, 1.4, 0.9), 0.0, place])


## A station's luggage trolley with trunks on it.
func _handcart(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.9):
		return
	take(x, y, 1.2)
	var c := W(x, y, g.ground(x, y))
	var bs := B3(-yaw)
	var m := geo(x, y)
	m.day = Snow.CLEAR
	tb(m, c, bs, -0.55, 0.42, -0.95, 0.55, 0.50, 0.95, OAK, 0)
	for e: Vector2 in [Vector2(-0.58, -0.6), Vector2(0.58, -0.6), Vector2(-0.58, 0.6), Vector2(0.58, 0.6)]:
		var p := c + bs * Vector3(e.x, 0.22, e.y)
		var u := bs * Vector3(0.03, 0, 0)
		m.tube(p - u, p + u, 0.22, 0.22, 12, IRON, true, true)
	m.tube(c + bs * Vector3(-0.4, 0.5, 0.95), c + bs * Vector3(-0.4, 1.05, 1.25), 0.025, 0.025, 6, IRON)
	m.tube(c + bs * Vector3(0.4, 0.5, 0.95), c + bs * Vector3(0.4, 1.05, 1.25), 0.025, 0.025, 6, IRON)
	m.tube(c + bs * Vector3(-0.42, 1.05, 1.25), c + bs * Vector3(0.42, 1.05, 1.25), 0.025, 0.025, 6, OAK, true, true)
	var cols := [Kit.C(Kit.PLAIN, 0.34, 0.20, 0.11), Kit.C(Kit.PLAIN, 0.14, 0.26, 0.24), Kit.C(Kit.PLAIN, 0.44, 0.12, 0.09)]
	for e: Array in [[-0.48, 0.50, -0.85, 0.42, 0.86, 0.05, 0], [-0.40, 0.50, 0.12, 0.46, 0.92, 0.80, 1], [-0.34, 0.86, -0.70, 0.30, 1.10, -0.10, 2]]:
		tb(m, c, bs, e[0], e[1], e[2], e[3], e[4], e[5], cols[e[6]], 0)
		for s: float in [0.22, 0.78]:
			var z := lerpf(e[2], e[5], s)
			tb(m, c, bs, float(e[0]) - 0.01, float(e[1]) - 0.005, z - 0.03, float(e[3]) + 0.01, float(e[4]) + 0.01, z + 0.03, BEAM, 0)
	m.day = Vector2(1, 0)
	sol.cbox(c + Vector3(0, 0.5, 0), Vector3(1.15, 1.0, 1.9), -yaw, "wood")
	cover_boxes.append([c, Vector3(1.15, 1.0, 1.9), -yaw, place])


## Paper lamps along the streets, and strings of little lights over the station square.
func _strings() -> void:
	for p: Dictionary in g.paths:
		var gap: float = {"Lantern Street": 9.5, "Pond Lane": 15.0, "Inn Lane": 11.0}.get(p["name"], 0.0)
		if gap == 0.0:
			continue
		var s := 5.0
		var side := 1.0
		var n := 0
		while s < float(p["len"]) - 3.0:
			var c := g.path_at(p, s)
			var d := (g.path_at(p, s + 0.3) - g.path_at(p, s - 0.3)).normalized()
			var out := Vector2(-d.y, d.x) * side
			var v := c + out * (float(p["w"]) * 0.5 + 0.30)
			if clear_of(v.x, v.y, 0.12):
				_lamp_tall_at(v.x, v.y, g.ground(v.x, v.y), -out)
				_mound(v.x, v.y, 0.5, 0.2)
				if n % 3 == 1:
					lamp_spots.append(W(v.x - out.x * 0.6, v.y - out.y * 0.6, g.ground(v.x, v.y) + 2.3))
				n += 1
				side = -side
				s += gap
			else:
				s += 0.9
	for e: Array in [[[118.4, 41.4], [127.0, 41.0], [136.6, 41.4]], [[118.4, 64.8], [128.0, 65.4], [136.8, 64.6]]]:
		var last := Vector3.INF
		for v: Array in e:
			if clear_of(v[0], v[1], 0.12):
				_lamp_tall(v[0], v[1])
				var tip := W(v[0], v[1], g.ground(v[0], v[1]) + 3.95)
				if last != Vector3.INF:
					_string(last, tip)
				last = tip


# ================================================================ the forest, the mountains
## Spruces heavy with snow round the village (the real ones), and simpler ones up the slopes.
func _forest() -> void:
	var fields := []
	for l: Array in plan["walked"]:
		fields.append(PackedVector2Array(l.map(func(e: Array) -> Vector2: return Vector2(e[0], e[1]))))
	var inside := func(x: float, y: float) -> bool:
		for q: PackedVector2Array in fields:
			for e: Vector2 in [Vector2(0, 0), Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
				if Geometry2D.is_point_in_polygon(Vector2(x, y) + e, q):
					return true
		return false
	var near := 0
	var far := 0
	for k in 5600:
		var close := k < 2200
		var x := rng.randf_range(-14.0, 190.0) if close else rng.randf_range(-170.0, 330.0)
		var y := rng.randf_range(-12.0, 186.0) if close else rng.randf_range(-170.0, 350.0)
		if absf(x - TRACK) < 7.5 and y > 12.0 or absf(x - TRACK) < 5.0 and y > 8.0 or inside.call(x, y):
			continue
		if g.noise.get_noise_2d(x * 0.35, y * 0.35) < -0.18:         # clearings
			continue
		var h := g.ground(x, y)
		var sl := Vector2(g.ground(x + 1.2, y) - g.ground(x - 1.2, y), g.ground(x, y + 1.2) - g.ground(x, y - 1.2)).length() / 2.4
		if sl > 1.0 or h > 150.0 + rng.randf() * 20.0:
			continue
		if close:
			if near >= 190 or not clear_of(x, y, 0.5) or not off_lanes(x, y, 2.6):
				continue
			near += 1
			take(x, y, 1.0)
			_tree(["spruce_snow", "fir_snow"][rng.randi() % 2], x, y, h - 0.15, rng.randf_range(0.70, 1.12))
		elif far < 950 and off_lanes(x, y, 5.0) and (x < -12.0 or x > 192.0 or y < -12.0 or y > 184.0):
			far += 1
			_tree("fir_far", x, y, h - 0.3, rng.randf_range(0.75, 1.35))


## Mountains all the way round, on a wheel of points that gets coarser outwards; lower where the sun comes up.
func _peaks() -> void:
	make_ring(peaks, 12, 200)


static func make_ring(m: Kit.Geo, seed_: int, sides: int) -> void:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 4
	n.frequency = 1.0 / 900.0
	var rad := [620.0, 720.0, 820.0, 910.0, 1000.0, 1090.0, 1180.0, 1280.0, 1390.0, 1510.0, 1640.0, 1780.0, 1940.0, 2120.0, 2330.0, 2580.0]
	var sun := atan2(0.465, 0.865)
	var rows := []
	for r: float in rad:
		var row := PackedVector3Array()
		for k in sides + 1:
			var a := (k % sides) * TAU / sides
			var x := cos(a) * r
			var z := sin(a) * r
			var low := 1.0 - smoothstep(0.18, 0.75, absf(angle_difference(a, sun)))          # a gap for the sun
			var up := smoothstep(640.0, 1650.0, r)
			var h := -70.0 + up * (170.0 + 1150.0 * pow(n.get_noise_2d(x, z) * 0.5 + 0.5, 1.6)) * lerpf(1.0, 0.20, low) + minf(up * 4.0, 1.0) * n.get_noise_2d(x * 3.1, z * 3.1) * 52.0
			row.append(Vector3(x, h, z))
		rows.append(row)
	Snow.skin(m, rows, Color.WHITE, Vector3.UP)
