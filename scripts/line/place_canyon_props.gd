extends "res://scripts/line/place_airfield_props.gd"
## What stands about on Canyon Road: the village's well, awnings, jars, rugs in the sun, a goat pen, palms, boulders that came
## down from the walls; the roadblock; the drone base's crates, lights, dishes and cables; and the cliff's carved front.
##   plan "things": [[kind, x, y, degrees, ...more], ...]    kinds of its own, with what comes after the degrees:
##        well   awning (width, depth, height, colour 0-4)   rug   washing_rug (length)   jars   tea   spice_table   carts as before
##        pen (width, depth)   tether   bales   ladder (from h, to h)   floodlight   dish (size, height it stands at)   solar
##        drone_crates   cooler   netting (width, depth)   pole_gate (length)   block   palm (size)   shrub (size)   boulder (size)
##   plan "boulders": [[x, y, size], ...]      "shrubs": [[x, y, r, how many], ...]      "cables": [[[x, y, h], [x, y, h], sag], ...]
## openings: the holes in the cliff's front, from the rooms (place_canyon.gd fills it in before make())

const Gear := preload("res://scripts/line/place_canyon_gear.gd")
const Look := preload("res://scripts/line/place_canyon_look.gd")
const Front := preload("res://scripts/line/place_canyon_front.gd")

const CLOTHS := [Color(0.50, 0.11, 0.07), Color(0.10, 0.27, 0.36), Color(0.62, 0.38, 0.09), Color(0.36, 0.30, 0.20), Color(0.15, 0.33, 0.25)]

const STONE_WALL := Color(0.64, 0.45, 0.32, 1 / 255.0)

var openings: Array = []
var goats: Array = []                   # [position, yaw]


func parts() -> Array:
	return [_front, sandbag_walls, low_walls, things, _boulders, _shrubs, _cables, edges]


func _front() -> void:
	if plan.has("front"):
		place = "the cliff"
		Front.new().make(self, plan["front"], openings)


func things() -> void:
	for e: Array in plan.get("things", []):
		var x := float(e[1])
		var y := float(e[2])
		var yaw := deg_to_rad(float(e[3])) if e.size() > 3 else 0.0
		place = g.place_at(x, y)
		if not _own(e, x, y, yaw):
			put_thing(str(e[0]), x, y, yaw)


func _own(e: Array, x: float, y: float, yaw: float) -> bool:
	var n := func(k: int, or_else: float) -> float: return float(e[k]) if e.size() > k else or_else
	match str(e[0]):
		"well": _well(x, y)
		"awning": _awning(x, y, yaw, n.call(4, 4.0), n.call(5, 3.0), n.call(6, 2.6), int(n.call(7, 0)))
		"rug": Gear.rug(geo(x, y, true), _xf(x, y, yaw, 0.01), 1.7, 2.6, int(x * 7.0 + y))
		"washing_rug": _washing_rug(x, y, yaw, n.call(4, 4.0))
		"jars": _jars(x, y)
		"tea": _tea(x, y, yaw)
		"spice_table": _spices(x, y, yaw)
		"pen": _pen(x, y, n.call(4, 7.0), n.call(5, 6.0))
		"tether": _tether(x, y, yaw)
		"bales": _bales(x, y, yaw)
		"ladder": _ladder(x, y, yaw, n.call(4, 3.0), n.call(5, 6.0))
		"floodlight": _floodlight(x, y, yaw)
		"dish": _dish(x, y, yaw, n.call(4, 1.2), n.call(5, -99.0))
		"solar": _solar(x, y, yaw)
		"drone_crates": _drone_crates(x, y, yaw)
		"cooler": _cooler(x, y, yaw, n.call(4, -99.0))
		"netting": _netting(x, y, yaw, n.call(4, 8.0), n.call(5, 6.0))
		"pole_gate": _pole_gate(x, y, yaw, n.call(4, 5.5))
		"block": _block(x, y, yaw)
		"palm": _palm(x, y, n.call(4, 1.0))
		"shrub": _shrub(x, y, n.call(4, 1.0))
		"boulder": _stone(x, y, n.call(4, 1.6))
		_: return false
	return true


## Low walls and the rings round trees are of the village's own stone here, not whitewashed.
func wall_line(kind: String, x0: float, y0: float, x1: float, y1: float) -> void:
	if kind != "parapet":
		super.wall_line(kind, x0, y0, x1, y1)
		return
	var ln := Vector2(x1 - x0, y1 - y0).length()
	var east := absf(x1 - x0) > absf(y1 - y0)
	var n := 1 if absf(_high(x0, y0) - _high(x1, y1)) < 0.05 else maxi(1, roundi(ln / 1.6))
	place = g.place_at((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	for q in n:
		var a := Vector2(x0, y0).lerp(Vector2(x1, y1), float(q) / n)
		var b := Vector2(x0, y0).lerp(Vector2(x1, y1), float(q + 1) / n)
		var hh := maxf(_high(a.x, a.y), _high(b.x, b.y))
		var lo := minf(_high(a.x, a.y), _high(b.x, b.y)) - 0.35
		var t := 0.17
		var r := [minf(a.x, b.x), minf(a.y, b.y) - t, maxf(a.x, b.x), maxf(a.y, b.y) + t] if east else [minf(a.x, b.x) - t, minf(a.y, b.y), maxf(a.x, b.x) + t, maxf(a.y, b.y)]
		bx(r[0], r[1], lo, r[2], r[3], hh + 0.88, STONE_WALL, "stone", Kit.SKIP_BOTTOM)
		bx(float(r[0]) - 0.04, float(r[1]) - 0.04, hh + 0.88, float(r[2]) + 0.04, float(r[3]) + 0.04, hh + 0.98, Look.PALE)
		cover((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, hh, Vector3(float(r[2]) - float(r[0]), 0.96, float(r[3]) - float(r[1])), 0.0)


func _tree_ring(x: float, y: float, kind: String = "olive") -> void:
	var hh := g.ground(x, y)
	bx(x - 0.95, y - 0.95, hh - 0.2, x + 0.95, y + 0.95, hh + 0.55, STONE_WALL, "stone", Kit.SKIP_BOTTOM)
	bx(x - 0.72, y - 0.72, hh + 0.55, x + 0.72, y + 0.72, hh + 0.56, Kit.C(Kit.DIRT, 0.36, 0.26, 0.18))
	_tree(kind, x, y, hh + 0.5, rng.randf_range(0.85, 1.05))
	solid(x - 0.18, y - 0.18, hh, x + 0.18, y + 0.18, hh + 2.4, "wood")
	take(x, y, 1.1)
	cover(x, y, hh, Vector3(1.9, 0.75, 1.9), 0.0)


func _in_rock(x: float, y: float) -> bool:
	return (g as Object).call("in_rock", x, y)


# ================================================================ rock
## A lump of the wall that has come down: the same red rock, with sand heaped round its foot.
func _stone(x: float, y: float, s: float) -> void:
	if s > 0.9:
		take(x, y, s * 0.5)
	_rock(x, y, float((g as Object).call("open_floor", x, y)) + s * 0.16, s, s > 0.9)      # (half of it may stick in the wall)


func _boulders() -> void:
	for e: Array in plan.get("boulders", []):
		place = g.place_at(e[0], e[1])
		_stone(e[0], e[1], e[2])
		for q in 3:                                                     # its crumbs
			var a := rng.randf() * TAU
			var r := float(e[2]) * rng.randf_range(0.7, 1.2)
			var x := float(e[0]) + cos(a) * r
			var y := float(e[1]) + sin(a) * r
			var s := rng.randf_range(0.18, 0.42)
			if not _in_rock(x, y):
				_rock(x, y, g.ground(x, y), s, false)
	# small ones along the foot of the walls
	for l: Dictionary in g.get("loops"):
		var p: PackedVector2Array = l["p"]
		var n: PackedVector2Array = l["n"]
		var k := 0
		while k < p.size():
			k += 3 + rng.randi() % 9
			var q := k % p.size()
			var c := p[q] + n[q] * rng.randf_range(0.0, 0.9)
			var s := rng.randf_range(0.16, 0.62)
			if c.x < 2.0 or c.x > 298.0 or c.y < 1.0 or c.y > 200.0 or float(l["calm"][q]) < 0.6 or not clear_of(c.x, c.y, 0.3):
				continue
			_rock(c.x, c.y, float((g as Object).call("open_floor", c.x, c.y)) + s * 0.1, s, false)


# ================================================================ what grows
func _palm(x: float, y: float, s: float) -> void:
	_tree("date_palm", x, y, g.ground(x, y) - 0.1, s)
	solid(x - 0.24, y - 0.24, g.ground(x, y) - 0.3, x + 0.24, y + 0.24, g.ground(x, y) + 3.0, "wood")
	take(x, y, 0.5)


func _shrub(x: float, y: float, s: float) -> void:
	_tree("scrub", x, y, g.ground(x, y) - 0.05, s)


func _shrubs() -> void:
	for e: Array in plan.get("shrubs", []):
		for q in int(e[3]):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * float(e[2])
			var x := float(e[0]) + cos(a) * r
			var y := float(e[1]) + sin(a) * r
			var s := rng.randf_range(0.45, 1.0)
			if not _in_rock(x, y) and clear_of(x, y, 0.2) and int((g as Object).call("_under", x, y)) < 0:
				_shrub(x, y, s)


# ================================================================ the village
func _well(x: float, y: float) -> void:
	var hh := g.ground(x, y)
	var c := W(x, y, hh)
	var m := geo(x, y)
	var stone := Color(0.64, 0.46, 0.33, Kit.MASONRY / 255.0)
	m.tube(c - Vector3(0, 0.2, 0), c + Vector3(0, 0.80, 0), 1.15, 1.10, 20, stone, false, false)
	m.tube(c + Vector3(0, 0.80, 0), c + Vector3(0, 0.92, 0), 1.24, 1.22, 20, Look.PALE, true, true)
	m.tube(c + Vector3(0, 0.921, 0), c + Vector3(0, 0.925, 0), 0.82, 0.82, 18, Kit.C(Kit.PLAIN, 0.02, 0.025, 0.03), false, true)
	for s: float in [-1.0, 1.0]:
		m.obox(Transform3D(Basis(), c + Vector3(s * 1.05, 1.55, 0)), Vector3(0.18, 1.4, 0.18), Gear.POLE, 0)
	m.tube(c + Vector3(-1.2, 2.22, 0), c + Vector3(1.2, 2.22, 0), 0.09, 0.09, 8, Gear.POLE, true, true)
	m.tube(c + Vector3(-0.3, 2.22, 0), c + Vector3(0.3, 2.22, 0), 0.15, 0.15, 10, Kit.C(Kit.BURLAP, 0.55, 0.46, 0.30), true, true)
	Gear.cable(m, c + Vector3(0.1, 2.1, 0), c + Vector3(0.12, 1.25, 0), 0.0, 0.015, 2, Kit.C(Kit.BURLAP, 0.55, 0.46, 0.30))
	m.tube(c + Vector3(0.12, 0.95, 0), c + Vector3(0.12, 1.25, 0), 0.13, 0.17, 10, Rooms.OAK, true, false)
	for q in 5:                                                       # jars waiting to be filled
		var a := 0.5 + q * 0.42
		Gear.jar(geo(x, y, true), c + Vector3(cos(a) * 1.65, 0.0, sin(a) * 1.65), vis.randf_range(0.8, 1.0), q % 2, Gear.jar_col(vis))
	for q in 2:
		sol.cbox(c + Vector3(0, 0.36, 0), Vector3(2.35, 1.12, 1.3), q * PI * 0.5 + 0.2, "stone")
	take(x, y, 2.0)
	cover(x, y, hh, Vector3(2.1, 0.92, 2.1), 0.0)


## Striped cloth on four poles, sagging.
func _awning(x: float, y: float, yaw: float, w: float, d: float, h: float, col: int) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var c: Color = CLOTHS[col % CLOTHS.size()]
	var top: Array[Vector3] = []
	for q in 4:
		var e := Vector3([-0.5, 0.5, 0.5, -0.5][q] * w, h if q < 2 else h - 0.45, [-0.5, -0.5, 0.5, 0.5][q] * d)
		var p := xf * Vector3(e.x, 0, e.z)
		p.y = g.ground(g.px(p.x), g.py(p.z))
		m.tube(p - Vector3(0, 0.2, 0), Vector3(p.x, xf.origin.y + e.y + 0.12, p.z), 0.05, 0.04, 6, Gear.POLE, false, true)
		sol.cbox(Vector3(p.x, xf.origin.y + 1.1, p.z), Vector3(0.12, 2.4, 0.12), yaw, "wood")
		top.append(xf * e)
		take(g.px(p.x), g.py(p.z), 0.12)
	Gear.canopy(m, top[0], top[1], top[2], top[3], 0.26, Color(c.r, c.g, c.b, Kit.STRIPES / 255.0), 8, 5)
	for q in 4:                                                       # ropes to pegs
		var out_ := top[q] - xf.origin
		out_.y = 0.0
		var peg := top[q] + out_.normalized() * 1.1
		if _in_rock(g.px(peg.x), g.py(peg.z)):
			continue
		peg.y = g.ground(g.px(peg.x), g.py(peg.z))
		if peg.y < top[q].y:
			geo(x, y, true).tube(top[q], peg, 0.012, 0.012, 4, Kit.C(Kit.BURLAP, 0.60, 0.50, 0.34), false, false)


func _washing_rug(x: float, y: float, yaw: float, ln: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for s: float in [-0.5, 0.5]:
		m.tube(xf * Vector3(s * ln, -0.2, 0), xf * Vector3(s * ln, 2.15, 0), 0.055, 0.045, 6, Gear.POLE, false, true)
		var p := xf * Vector3(s * ln, 1.0, 0)
		sol.cbox(p, Vector3(0.12, 2.2, 0.12), yaw, "wood")
		take(g.px(p.x), g.py(p.z), 0.15)
	Gear.cable(m, xf * Vector3(-0.5 * ln, 2.1, 0), xf * Vector3(0.5 * ln, 2.1, 0), 0.04, 0.012, 6, Kit.C(Kit.BURLAP, 0.60, 0.50, 0.34))
	var k := int(ln / 1.5)
	for q in k:
		var c := xf * Vector3(((q + 0.5) / k - 0.5) * (ln - 0.3), 1.28, 0.0)
		Gear.rug(m, Transform3D(Basis(xf.basis.x, xf.basis.z, Vector3.UP * -1.0), c), 1.25, 1.55, q + int(x), true)


func _jars(x: float, y: float) -> void:
	if not clear_of(x, y, 0.7):
		return
	var c := W(x, y, g.ground(x, y))
	for q in 5:
		Gear.jar(geo(x, y), c + Vector3(-0.55 + (q % 3) * 0.52, 0, -0.25 + (q / 3) * 0.55 + vis.randf_range(-0.05, 0.05)), vis.randf_range(0.85, 1.05), [3, 0, 3, 1, 0][q], Gear.jar_col(vis))
	sol.cbox(c + Vector3(0, 0.45, 0), Vector3(1.5, 0.96, 1.0), 0.0, "stone")
	cover_boxes.append([c, Vector3(1.5, 0.96, 1.0), 0.0, place])
	take(x, y, 0.8)


## Cushions on a rug round a tray, out of doors.
func _tea(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw, 0.01)
	var m := geo(x, y, true)
	Gear.rug(m, xf, 2.4, 3.0, int(x + y))
	for q in 6:
		var a := q * TAU / 6.0
		Gear.cushion(m, xf * Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 0.95, 0.12, sin(a) * 1.15)), Vector3(0.62, 0.22, 0.42), q + int(x))
	Gear.tea(m, xf.origin)
	sol.cbox(xf.origin + Vector3(0, 0.2, 0), Vector3(0.66, 0.42, 0.66), 0.0, "wood")
	take(x, y, 0.5)


func _spices(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -1.2, 0.0, -0.5, 1.2, 0.36, 0.5, Rooms.OAK, 1)
	for q in 8:
		Gear.spice(geo(x, y, true), xf * Vector3(-0.9 + (q % 4) * 0.6, 0.34 if q < 4 else 0.0, -0.18 if q < 4 else 0.85), q, vis)
	_s(xf, yaw, -1.25, 0.0, -0.55, 1.25, 0.80, 0.5, "wood")
	_s(xf, yaw, -1.2, 0.0, 0.5, 1.2, 0.5, 1.15, "sand")
	take(x, y, 1.4)
	cover(x, y, g.ground(x, y), Vector3(2.4, 0.85, 1.0), yaw)


## A pen of sticks and stones with goats in it, a trough and hay. Its way in is in the east.
func _pen(x: float, y: float, w: float, d: float) -> void:
	var stone := Color(0.60, 0.42, 0.30, Kit.MASONRY / 255.0)
	var gap := 1.7
	for e: Array in [[x - w * 0.5, y - d * 0.5, x + w * 0.5, y - d * 0.5], [x - w * 0.5, y + d * 0.5, x + w * 0.5, y + d * 0.5], [x - w * 0.5, y - d * 0.5, x - w * 0.5, y + d * 0.5],
			[x + w * 0.5, y - d * 0.5, x + w * 0.5, y - gap * 0.5], [x + w * 0.5, y + gap * 0.5, x + w * 0.5, y + d * 0.5]]:
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[2], e[3])
		var m := (a + b) * 0.5
		var hh := g.ground(m.x, m.y)
		var t := 0.2
		bx(minf(a.x, b.x) - t, minf(a.y, b.y) - t, hh - 0.3, maxf(a.x, b.x) + t, maxf(a.y, b.y) + t, hh + 0.86, stone, "stone", 1)
		var n := int(a.distance_to(b) / 0.5)
		for q in n:
			var c := a.lerp(b, (q + 0.5) / n)
			var o := W(c.x, c.y, hh + 0.8)
			geo(x, y, true).tube(o, o + Vector3(vis.randf_range(-0.12, 0.12), vis.randf_range(0.25, 0.5), vis.randf_range(-0.12, 0.12)), 0.022, 0.012, 4, Gear.POLE, false, true)
		cover(m.x, m.y, hh, Vector3(absf(b.x - a.x) + t * 2.0, 0.9, absf(b.y - a.y) + t * 2.0), 0.0)
		var steps := maxi(1, int(a.distance_to(b)))
		for q in steps + 1:
			var c := a.lerp(b, float(q) / steps)
			take(c.x, c.y, 0.3)
	_stack(x - w * 0.5 + 1.7, y + d * 0.5 - 0.9, "trough", false)
	_bales(x - w * 0.5 + 1.5, y - d * 0.5 + 0.8, 0.0)
	for q in 4:
		var p := Vector2(x + [0.6, 1.9, -0.6, 1.2][q], y + [1.2, -1.1, -0.4, 0.2][q])
		goats.append([W(p.x, p.y, g.ground(p.x, p.y)), q * 1.7 + 0.4])


func _bales(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	for q in 3:
		geo(x, y).obox(xf * Transform3D(Basis(Vector3.UP, 0.06 * (q - 1)), Vector3([-0.52, 0.52, 0.05][q], [0.23, 0.23, 0.69][q], 0)), Vector3(1.0, 0.44, 0.52), Rooms.STRAW, 1)
	_s(xf, yaw, -1.05, 0.0, -0.3, 1.05, 0.46, 0.3, "sand")
	_s(xf, yaw, -0.5, 0.46, -0.3, 0.6, 0.92, 0.3, "sand")
	take(x, y, 0.9)


## Where the camel waits: cloth over a rail, a trough, saddle rugs.
func _tether(x: float, y: float, yaw: float) -> void:
	_awning(x, y, yaw, 6.0, 4.6, 3.5, 0)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for s: float in [-1.3, 1.3]:
		m.tube(xf * Vector3(s, -0.2, -1.75), xf * Vector3(s, 1.15, -1.75), 0.07, 0.06, 7, Gear.POLE, false, true)
	m.tube(xf * Vector3(-1.6, 1.05, -1.75), xf * Vector3(1.6, 1.05, -1.75), 0.06, 0.06, 7, Gear.POLE, true, true)
	Gear.rug(m, Transform3D(Basis(xf.basis.x, xf.basis.z, -Vector3.UP), xf * Vector3(-0.6, 0.72, -1.68)), 1.0, 0.7, 2, true)
	_s(xf, yaw, -1.6, 0.0, -1.85, 1.6, 1.1, -1.65, "wood")
	_b(m, xf, 1.9, 0.0, -1.5, 2.7, 0.55, 0.3, Color(0.62, 0.44, 0.31, Kit.MASONRY / 255.0), 1)
	_b(m, xf, 2.05, 0.54, -1.35, 2.55, 0.56, 0.15, Kit.C(Kit.METAL, 0.06, 0.14, 0.15), 1)
	_s(xf, yaw, 1.9, 0.0, -1.5, 2.7, 0.56, 0.3, "stone")


func _ladder(x: float, y: float, yaw: float, h0: float, h1: float) -> void:
	var o := W(x, y, h0)
	var bs := Basis(Vector3.UP, yaw)
	var up := Vector3(0, h1 - h0, -(h1 - h0) * 0.2)
	var m := geo(x, y, true)
	for s: float in [-0.24, 0.24]:
		m.tube(o + bs * Vector3(s, 0, 0), o + bs * (Vector3(s, 0, 0) + up), 0.03, 0.027, 5, Gear.POLE, false, true)
	var n := int((h1 - h0) / 0.32)
	for q in n:
		var t := (q + 0.7) / n
		m.tube(o + bs * (Vector3(-0.26, 0, 0) + up * t), o + bs * (Vector3(0.26, 0, 0) + up * t), 0.018, 0.018, 5, Gear.POLE)


# ================================================================ the drone base's things
func _floodlight(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for q in 3:
		var a := q * TAU / 3.0
		m.tube(xf * Vector3(0, 1.0, 0), xf * Vector3(cos(a) * 0.7, 0.02, sin(a) * 0.7), 0.03, 0.03, 5, Gear.STEEL)
	m.tube(xf * Vector3(0, 0.8, 0), xf * Vector3(0, 4.3, 0), 0.05, 0.04, 6, Gear.STEEL, false, true)
	for s: float in [-0.34, 0.34]:
		m.obox(xf * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(s, 4.45, 0)), Vector3(0.58, 0.44, 0.18), Gear.DARK, 0)
		m.obox(xf * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(s, 4.41, -0.095)), Vector3(0.50, 0.36, 0.01), Kit.C(Kit.PLAIN, 0.80, 0.80, 0.74), 0)
	sol.cbox(xf * Vector3(0, 1.4, 0), Vector3(0.24, 2.8, 0.24), yaw, "metal")
	take(x, y, 0.5)


func _dish(x: float, y: float, yaw: float, s: float, h: float) -> void:
	var o := W(x, y, h if h > -90.0 else g.ground(x, y))
	var m := geo(x, y)
	var bs := Basis(Vector3.UP, yaw)
	m.tube(o, o + Vector3(0, s * 0.75, 0), 0.07 * s, 0.06 * s, 7, Gear.STEEL, false, true)
	var xf := Transform3D(bs * Basis(Vector3.RIGHT, -PI * 0.5 + 0.75), o + Vector3(0, s * 0.85, 0) + bs * Vector3(0, 0, -0.12 * s))
	Gear.lathe(m, xf.scaled_local(Vector3(s, s, s)), [[0.0, 0.0], [0.26, 0.04], [0.48, 0.13], [0.62, 0.25], [0.64, 0.24], [0.49, 0.10], [0.26, 0.01], [0.0, -0.03]], 18, Kit.C(Kit.PLAIN, 0.66, 0.64, 0.58))
	m.tube(xf * Vector3(0, 0, 0), xf * Vector3(0, 0.52 * s, 0), 0.012, 0.025, 5, Gear.STEEL)
	if h < -90.0:
		sol.cbox(o + Vector3(0, s * 0.6, 0), Vector3(0.7 * s, 1.2 * s, 0.7 * s), yaw, "metal")
		take(x, y, 0.5 * s)


func _solar(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for q in 2:
		var c := xf * Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3((q - 0.5) * 2.1, 0.85, 0))
		m.obox(c, Vector3(2.0, 0.05, 1.3), Kit.C(Kit.METAL, 0.05, 0.08, 0.16), 0)
		for k in 3:
			m.obox(c * Transform3D(Basis(), Vector3((k - 1) * 0.66, 0.028, 0)), Vector3(0.02, 0.01, 1.3), Gear.PALE, 0)
		m.obox(c * Transform3D(Basis(), Vector3(0, 0.028, 0)), Vector3(2.0, 0.01, 0.02), Gear.PALE, 0)
		for s: float in [-0.8, 0.8]:
			m.tube(xf * Vector3((q - 0.5) * 2.1 + s, 0, -0.35), xf * Vector3((q - 0.5) * 2.1 + s, 1.05, -0.45), 0.025, 0.025, 5, Gear.STEEL)
	_s(xf, yaw, -2.05, 0.0, -0.55, 2.05, 1.1, 0.5, "metal")
	take(x, y, 2.0)
	cover(x, y, g.ground(x, y), Vector3(4.1, 1.05, 1.0), yaw)


## Grey transport boxes in a stack.
func _drone_crates(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var grey := Kit.C(Kit.METAL, 0.50, 0.47, 0.37)
	for e: Array in [[-0.85, 0.0, 0.0, 1.6], [0.85, 0.0, 0.05, 1.6], [-0.5, 0.86, 0.02, 1.6]]:
		var c := xf * Transform3D(Basis(Vector3.UP, float(e[2])), Vector3(e[0], float(e[1]) + 0.42, 0))
		m.obox(c, Vector3(e[3], 0.84, 1.05), grey, 0)
		for s: float in [-1.0, 1.0]:
			m.obox(c * Transform3D(Basis(), Vector3(s * 0.55, 0, 0)), Vector3(0.09, 0.87, 1.09), Gear.DARK, 0)
			m.obox(c * Transform3D(Basis(), Vector3(0, 0.05, s * 0.53)), Vector3(0.42, 0.10, 0.01), Kit.C(Kit.PLAIN, 0.62, 0.46, 0.08), 0)
	_s(xf, yaw, -1.65, 0.0, -0.53, 1.65, 0.84, 0.53, "metal")
	_s(xf, yaw, -1.3, 0.84, -0.53, 0.3, 1.70, 0.53, "metal")
	take(x, y, 1.6)
	cover(x, y, g.ground(x, y), Vector3(3.3, 0.86, 1.06), yaw)


## The machine that keeps the computers cool: a grey box with a fan. On the ground, or hung on the rock at a height.
func _cooler(x: float, y: float, yaw: float, h: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), W(x, y, h if h > -90.0 else g.ground(x, y)))
	var m := geo(x, y)
	_b(m, xf, -0.6, 0.06, -0.3, 0.6, 1.0, 0.3, Kit.C(Kit.METAL, 0.58, 0.55, 0.47))
	for k in 6:
		_b(m, xf, -0.55, 0.16 + k * 0.12, 0.30, 0.1, 0.20 + k * 0.12, 0.315, Gear.STEEL)
	m.tube(xf * Vector3(0.32, 0.54, 0.29), xf * Vector3(0.32, 0.54, 0.33), 0.24, 0.24, 14, Gear.DARK, false, true)
	for q in 4:
		m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), q * PI * 0.25), Vector3(0.32, 0.54, 0.335)), Vector3(0.44, 0.03, 0.01), Gear.STEEL, 0)
	if h < -90.0:
		_s(xf, yaw, -0.6, 0.0, -0.3, 0.6, 1.0, 0.32, "metal")
		take(x, y, 0.7)
		cover(x, y, g.ground(x, y), Vector3(1.2, 1.0, 0.62), yaw)


## Camouflage: strips of cloth on a net over poles.
func _netting(x: float, y: float, yaw: float, w: float, d: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var top: Array[Vector3] = []
	for q in 4:
		var e := Vector3([-0.5, 0.5, 0.5, -0.5][q] * w, 3.5, [-0.5, -0.5, 0.5, 0.5][q] * d)
		var p := xf * Vector3(e.x, 0, e.z)
		p.y = g.ground(g.px(p.x), g.py(p.z))
		m.tube(p - Vector3(0, 0.2, 0), Vector3(p.x, xf.origin.y + 3.6, p.z), 0.05, 0.04, 6, Gear.STEEL, false, true)
		sol.cbox(Vector3(p.x, xf.origin.y + 1.6, p.z), Vector3(0.13, 3.4, 0.13), yaw, "metal")
		take(g.px(p.x), g.py(p.z), 0.12)
		top.append(xf * e)
	for q in int(w * d * [4.0, 7.0, 9.0][quality]):
		var u := vis.randf()
		var v := vis.randf()
		var p := top[0].lerp(top[1], u).lerp(top[3].lerp(top[2], u), v)
		p.y -= 0.5 * (1.0 - pow(u * 2.0 - 1.0, 2.0)) * (1.0 - pow(v * 2.0 - 1.0, 2.0)) - vis.randf() * 0.08
		var a := vis.randf() * TAU
		var r := vis.randf_range(0.16, 0.36)
		var s1 := Vector3(cos(a), vis.randf_range(-0.25, 0.25), sin(a)) * r
		var s2 := Vector3(-sin(a), vis.randf_range(-0.25, 0.25), cos(a)) * r * 0.55
		var c: Color = [Color(0.50, 0.36, 0.22), Color(0.40, 0.25, 0.15), Color(0.58, 0.45, 0.30), Color(0.33, 0.28, 0.17)][vis.randi() % 4]
		var col := Color(c.r, c.g, c.b, Kit.BURLAP / 255.0)
		m.face(p - s1, p + s2, p + s1, p - s2, col, Vector3.UP)
		m.face(p - s1, p + s2, p + s1, p - s2, col, Vector3.DOWN)


## A barrier pole, standing open, with its counterweight.
func _pole_gate(x: float, y: float, yaw: float, ln: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -0.22, 0.0, -0.22, 0.22, 1.05, 0.22, Kit.C(Kit.CONCRETE, 0.60, 0.50, 0.42))
	var up := Basis(Vector3(0, 0, 1), deg_to_rad(66.0))
	var n := 6
	for q in n:
		m.obox(xf * Transform3D(up, Vector3(0, 1.0, 0) + up * Vector3((q + 0.5) * ln / n - 0.9, 0, 0)), Vector3(ln / n, 0.11, 0.11), Kit.C(Kit.PAINT, 0.58, 0.10, 0.06) if q % 2 == 0 else Kit.C(Kit.PAINT, 0.76, 0.73, 0.67), 0)
	m.obox(xf * Transform3D(up, Vector3(0, 1.0, 0) + up * Vector3(-1.05, 0, 0)), Vector3(0.4, 0.4, 0.4), Gear.DARK, 0)
	_s(xf, yaw, -0.45, 0.0, -0.25, 0.25, 1.1, 0.25, "stone")
	take(x, y, 0.6)


## A cube of concrete with a yellow top.
func _block(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -0.55, -0.1, -0.55, 0.55, 0.92, 0.55, Kit.C(Kit.CONCRETE, 0.60, 0.51, 0.43), 1)
	_b(m, xf, -0.56, 0.74, -0.56, 0.56, 0.93, 0.56, Kit.C(Kit.CONCRETE, 0.66, 0.48, 0.12), 1)
	_s(xf, yaw, -0.55, -0.1, -0.55, 0.55, 0.93, 0.55, "concrete")
	take(x, y, 0.8)
	cover(x, y, g.ground(x, y), Vector3(1.1, 0.93, 1.1), yaw)


func _cables() -> void:
	for e: Array in plan.get("cables", []):
		var a: Array = e[0]
		var b: Array = e[1]
		var pa := W(a[0], a[1], a[2])
		var pb := W(b[0], b[1], b[2])
		var m := (pa + pb) * 0.5
		Gear.cable(geo(g.px(m.x), g.py(m.z)), pa, pb, float(e[2]), 0.028, maxi(4, int(pa.distance_to(pb) / 2.5)))
