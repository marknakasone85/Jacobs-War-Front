extends "res://scripts/line/site_props.gd"
## What stands about on the savanna airfield: the chain-link fence with its gates and the hole in it, the gun rings, the
## bridge, runway lights, containers you can walk through, an old bush plane and what's left of another, the rangers' things,
## acacias, termite mounds and boulders. (The fuel tanks are nodes of their own: tank_node().)
##   plan "fence": {"rect": [x, y, w, d], "gates": [["W", from, to], ...], "hole": ["W", at]}
##   plan "bund": [[x0, y0, x1, y1], ...]      low concrete walls, chest high
##   plan "kerbs": [[x0, y0, x1, y1], ...]     a concrete edge along a cutting, a foot high
##   plan "wild": how many acacias far out     and everything in "things" (see thing())

const Airfield := preload("res://scripts/line/place_airfield_house.gd")
const TIN := Airfield.TIN
const STEEL := Airfield.STEEL
const DARK := Airfield.DARK
const OLIVE := Airfield.OLIVE
const RED := Airfield.RED
const YELLOW := Airfield.YELLOW
const RUBBER := Airfield.RUBBER
const POLE := Airfield.POLE
const GALV := Color(0.44, 0.45, 0.44, 7 / 255.0)
const WALK := 1.35                     # the control tower's walkway

var wire := Kit.Geo.new()              # the fence's netting (UV = metres along and up)
var labels: Array = []                 # [text, position, normal, size, colour]


func parts() -> Array:
	return [_fence, _gun_rings, _bridge, _tower_rail, _bunds, sandbag_walls, things, _pipes, _runway_lights, _mine_signs, _wild, edges]


func thing(kind: String, x: float, y: float, yaw: float) -> void:
	match kind:
		"acacia", "acacia_tall": _acacia(kind, x, y)
		"dead": _dead(x, y)
		"container": _container(x, y, yaw, false)
		"container_open": _container(x, y, yaw, true)
		"barrier": _barrier(x, y, yaw)
		"drumstack": _drumstack(x, y)
		"old_truck": _old_truck(x, y, yaw)
		"water_tank": _water_tank(x, y)
		"campfire": _campfire(x, y)
		"mound": _termites(x, y)
		"rock": _boulder(x, y, 1.5)
		"rocks": _boulder(x, y, 2.6)
		"windsock": _windsock(x, y)
		"mast": _mast(x, y)
		"tyres": _tyres(x, y)
		"fuelcart": _fuelcart(x, y, yaw)
		"plane": _plane(x, y, yaw)
		"hulk": _hulk(x, y, yaw)
		"crates_big": _crates_big(x, y, yaw)
		"steps": _air_steps(x, y, yaw)
		_: super.thing(kind, x, y, yaw)


func _xf(x: float, y: float, yaw: float, h: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), W(x, y, g.ground(x, y) + h))


## Boxes given in the thing's own metres: corner to corner.
func _b(m: Kit.Geo, xf: Transform3D, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, col: Color, skip: int = 0) -> void:
	m.obox(xf * Transform3D(Basis(), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)), Vector3(x1 - x0, y1 - y0, z1 - z0), col, skip)


func _s(xf: Transform3D, yaw: float, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, surf: String) -> void:
	sol.cbox(xf * Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), yaw, surf)


# ================================================================ the fence
func _net(a: Vector3, b: Vector3, h0: float, h1: float, lean: Vector3 = Vector3.ZERO, u0: float = 0.0, h0b: float = -1.0, h1b: float = -1.0) -> void:
	var ln := a.distance_to(b)
	var k := wire.v.size()
	var hb0 := h0 if h0b < 0.0 else h0b
	var hb1 := h1 if h1b < 0.0 else h1b
	var n := (b - a).cross(Vector3.UP).normalized()
	wire.quad(a + Vector3(0, h1, 0) + lean, b + Vector3(0, hb1, 0) + lean, b + Vector3(0, hb0, 0), a + Vector3(0, h0, 0), n, Color.WHITE)
	wire.t[k] = Vector2(u0, h1)
	wire.t[k + 1] = Vector2(u0 + ln, hb1)
	wire.t[k + 2] = Vector2(u0 + ln, hb0)
	wire.t[k + 3] = Vector2(u0, h0)


func _fence_post(x: float, y: float, out: Vector3, thick: float = 0.034) -> void:
	var c := W(x, y, g.ground(x, y) - 0.3)
	var m := geo(x, y)
	var top := c + Vector3(0, 2.75, 0)
	m.tube(c, top, thick, thick, 6, GALV, false, true)
	m.tube(top, top + out * 0.34 + Vector3(0, 0.36, 0), 0.02, 0.02, 4, GALV, false, true)


func _barrier_wall(a: Vector3, b: Vector3, up: float = 3.4) -> void:
	var d := b - a
	walls.append([(a + b) * 0.5 + Vector3(0, up * 0.5 - 0.5, 0), Vector3(0.16, up + 1.0 + absf(d.y), Vector2(d.x, d.z).length() + 0.12), atan2(d.x, d.z)])


func _fence() -> void:
	var fc: Dictionary = plan["fence"]
	var r: Array = fc["rect"]
	var x0 := float(r[0])
	var y0 := float(r[1])
	var x1 := x0 + float(r[2])
	var y1 := y0 + float(r[3])
	var hole: Array = fc["hole"]
	for side: String in ["W", "E", "S", "N"]:
		var along: bool = side in ["W", "E"]
		var fixed: float = {"W": x0, "E": x1, "S": y0, "N": y1}[side]
		var out: Vector3 = {"W": Vector3(-1, 0, 0), "E": Vector3(1, 0, 0), "S": Vector3(0, 0, 1), "N": Vector3(0, 0, -1)}[side]
		var spans := [[y0, y1]] if along else [[x0, x1]]
		var cuts := []
		for e: Array in fc["gates"]:
			if e[0] == side:
				cuts.append([float(e[1]), float(e[2])])
		if hole[0] == side:
			cuts.append([float(hole[1]) - 0.85, float(hole[1]) + 0.85])
		for c: Array in cuts:
			var left := []
			for s: Array in spans:
				if float(s[0]) < float(c[0]) and float(s[1]) > float(c[1]):
					left.append_array([[s[0], c[0]], [c[1], s[1]]])
				else:
					left.append(s)
			spans = left
		for s: Array in spans:
			var ln := float(s[1]) - float(s[0])
			var n := maxi(1, roundi(ln / 3.0))
			for q in n:
				var a := lerpf(s[0], s[1], float(q) / n)
				var b := lerpf(s[0], s[1], float(q + 1) / n)
				var pa := W(fixed, a, 0) if along else W(a, fixed, 0)
				var pb := W(fixed, b, 0) if along else W(b, fixed, 0)
				pa.y = g.ground(g.px(pa.x), g.py(pa.z))
				pb.y = g.ground(g.px(pb.x), g.py(pb.z))
				_fence_post(g.px(pa.x), g.py(pa.z), out)
				if q == n - 1:
					_fence_post(g.px(pb.x), g.py(pb.z), out)
				_net(pa, pb, -0.05, 2.42, Vector3.ZERO, a)
				_net(pa + Vector3(0, 2.42, 0), pb + Vector3(0, 2.42, 0), 0.0, 0.36, out * 0.34, a)
				for i in range(wire.t.size() - 4, wire.t.size()):        # the three strands of barbed wire
					wire.t[i] = wire.t[i] + Vector2(0, 10.0)
				geo((g.px(pa.x) + g.px(pb.x)) * 0.5, (g.py(pa.z) + g.py(pb.z)) * 0.5).tube(pa + Vector3(0, 2.40, 0), pb + Vector3(0, 2.40, 0), 0.018, 0.018, 4, GALV, false, false)
				_barrier_wall(pa, pb)
				take((g.px(pa.x) + g.px(pb.x)) * 0.5, (g.py(pa.z) + g.py(pb.z)) * 0.5, 0.4)
	# the hole: somebody cut the netting and bent it back
	var hy := float(hole[1])
	var hx: float = x0 if hole[0] == "W" else x1
	var a := W(hx, hy - 0.85, g.ground(hx, hy))
	var b := W(hx, hy + 0.85, g.ground(hx, hy))
	_net(a, a.lerp(b, 0.5), 1.72, 2.42, Vector3.ZERO, 0.0, 2.02, 2.42)
	_net(a.lerp(b, 0.5), b, 2.02, 2.42, Vector3.ZERO, 0.85, 1.80, 2.42)
	_net(a, a + Vector3(0.62, 0, -0.06), 0.0, 1.62, Vector3(0.05, 0, 0), 0.0, 0.12, 1.0)
	_net(b, b + Vector3(0.66, 0, 0.10), 0.0, 1.70, Vector3(0.05, 0, 0), 0.0, 0.05, 0.85)
	geo(hx, hy).tube(a + Vector3(0, 2.40, 0), b + Vector3(0, 2.40, 0), 0.018, 0.018, 4, GALV, false, false)
	# the gates: two leaves each, standing open to the inside
	for e: Array in fc["gates"]:
		var gx: float = x0 if e[0] == "W" else x1
		var into := 1.0 if e[0] == "W" else -1.0
		for s in 2:
			var gy := float(e[1 + s])
			var hinge := W(gx, gy, 10.0)
			var tip := W(gx + into * 2.95, gy + (-0.25 if s == 0 else 0.25), 10.0)
			var m := geo(gx, gy)
			m.tube(hinge - Vector3(0, 0.4, 0), hinge + Vector3(0, 2.9, 0), 0.09, 0.09, 8, YELLOW, false, true)
			sol.cbox(hinge + Vector3(0, 1.3, 0), Vector3(0.2, 3.0, 0.2), 0.0, "metal")
			for hh: float in [0.12, 1.25, 2.35]:
				m.tube(hinge + Vector3(0, hh, 0), tip + Vector3(0, hh, 0), 0.03, 0.03, 6, GALV, true, true)
			m.tube(tip + Vector3(0, 0.06, 0), tip + Vector3(0, 2.38, 0), 0.03, 0.03, 6, GALV, true, true)
			m.tube(hinge + Vector3(0, 0.12, 0), tip + Vector3(0, 2.35, 0), 0.018, 0.018, 4, GALV, false, false)
			_net(hinge, tip, 0.12, 2.35)
			_barrier_wall(hinge, tip, 2.4)
			for q in 3:
				take(gx + into * (0.6 + q), gy, 0.5)
		var sx := gx + into * -0.1
		var sy := float(e[2]) + 1.7
		_board(sx, sy, "STOP", Vector3(-into, 0, 0), RED, 0.42, 1.55)


## A painted board with a word on it, wired to the fence.
func _board(x: float, y: float, text: String, look: Vector3, col: Color, size: float, up: float) -> void:
	var c := W(x, y, g.ground(x, y) + up) + look * 0.05
	var hw := 0.34 * size * text.length() + 0.12
	var bs := Basis(Vector3.UP, atan2(look.x, look.z))
	geo(x, y).obox(Transform3D(bs, c), Vector3(hw * 2.0, size * 1.5, 0.03), Kit.CK(Kit.PAINT, col), 0)
	labels.append([text, c + look * 0.022, look, size, Color(0.86, 0.82, 0.70)])


func _mine_signs() -> void:
	for e: Array in plan.get("mine_signs", []):
		var x := float(e[0])
		var y := float(e[1])
		var look := Vector3(sin(deg_to_rad(float(e[2]))), 0, -cos(deg_to_rad(float(e[2]))))
		var c := W(x, y, g.ground(x, y))
		var m := geo(x, y)
		m.tube(c - Vector3(0, 0.3, 0), c + Vector3(0, 1.15, 0), 0.035, 0.03, 6, POLE, false, true)
		var bs := Basis(Vector3.UP, atan2(look.x, look.z)) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.10, 0.10))
		m.obox(Transform3D(bs, c + Vector3(0, 0.98, 0) + look * 0.05), Vector3(0.95, 0.42, 0.03), Kit.C(Kit.PAINT, 0.50, 0.10, 0.06), 0)
		labels.append(["MINES", c + Vector3(0, 0.98, 0) + look * 0.075, look, 0.25, Color(0.88, 0.84, 0.72)])
		take(x, y, 0.2)


# ================================================================ defences
func _gun_rings() -> void:
	for e: Array in plan.get("aa", []):
		var x := float(e[0])
		var y := float(e[1])
		place = g.place_at(x, y)
		var back := deg_to_rad(float(e[2]) + 180.0)                # the way in, behind the gunner (compass)
		for q in 8:
			var a := back + (q + 0.5) * TAU / 8.0
			if q in [0, 7] or q == 3:
				continue
			sandbag_wall(x + sin(a) * 3.0, y + cos(a) * 3.0, g.ground(x, y), 2.35, a)       # (its long side across the way out)
		take(x, y, 3.3)


func _barrier(x: float, y: float, yaw: float) -> void:            # a concrete road barrier
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var c := Kit.C(Kit.CONCRETE, 0.62, 0.58, 0.50)
	for z: float in [-1.0, 1.0]:
		m.face(xf * Vector3(-1.5, -0.1, z * 0.30), xf * Vector3(1.5, -0.1, z * 0.30), xf * Vector3(1.5, 0.28, z * 0.24), xf * Vector3(-1.5, 0.28, z * 0.24), c, xf.basis * Vector3(0, 0.1, z))
		m.face(xf * Vector3(-1.5, 0.28, z * 0.24), xf * Vector3(1.5, 0.28, z * 0.24), xf * Vector3(1.5, 0.92, z * 0.10), xf * Vector3(-1.5, 0.92, z * 0.10), c, xf.basis * Vector3(0, 0.2, z))
	for s: float in [-1.0, 1.0]:
		m.face(xf * Vector3(s * 1.5, -0.1, -0.30), xf * Vector3(s * 1.5, -0.1, 0.30), xf * Vector3(s * 1.5, 0.92, 0.10), xf * Vector3(s * 1.5, 0.92, -0.10), c, xf.basis * Vector3(s, 0, 0))
	m.face(xf * Vector3(-1.5, 0.92, -0.1), xf * Vector3(1.5, 0.92, -0.1), xf * Vector3(1.5, 0.92, 0.1), xf * Vector3(-1.5, 0.92, 0.1), c, Vector3.UP)
	for q in 4:                                               # what's left of its stripes
		_b(m, xf, -1.3 + q * 0.75, 0.62, 0.155, -1.0 + q * 0.75, 0.80, 0.175, RED)
	sol.cbox(xf * Vector3(0, 0.44, 0), Vector3(3.0, 0.98, 0.42), yaw, "concrete")
	cover(x, y, g.ground(x, y), Vector3(3.0, 0.94, 0.42), yaw)
	take(x, y, 1.5)


func _bunds() -> void:
	for e: Array in plan.get("bund", []):
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[2], e[3])
		var h := g.ground((a.x + b.x) * 0.5, (a.y + b.y) * 0.5)
		var t := 0.16
		var r := [minf(a.x, b.x) - t, minf(a.y, b.y) - t, maxf(a.x, b.x) + t, maxf(a.y, b.y) + t]
		var c := Kit.C(Kit.CONCRETE, 0.58, 0.53, 0.45)
		place = g.place_at((a.x + b.x) * 0.5, (a.y + b.y) * 0.5)
		bx(r[0], r[1], h - 0.3, r[2], r[3], h + 1.0, c, "concrete", Kit.SKIP_BOTTOM)
		bx(float(r[0]) - 0.03, float(r[1]) - 0.03, h + 1.0, float(r[2]) + 0.03, float(r[3]) + 0.03, h + 1.06, YELLOW)
		cover((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, h, Vector3(float(r[2]) - float(r[0]), 1.05, float(r[3]) - float(r[1])), 0.0)
	for e: Array in plan.get("kerbs", []):
		bx(e[0], e[1], 8.0, e[2], e[3], 10.32, Kit.C(Kit.CONCRETE, 0.58, 0.53, 0.45), "concrete", Kit.SKIP_BOTTOM)


## The railing of the control tower's walkway: people stop at it, bullets and eyes don't.
func _tower_rail() -> void:
	for b: Array in plan["buildings"]:
		if b[0] != "Control Tower":
			continue
		var x0 := float(b[1]) - WALK
		var y0 := float(b[2]) - WALK
		var x1 := float(b[1]) + float(b[3]) + WALK
		var y1 := float(b[2]) + float(b[4]) + WALK
		var h := g.ground(float(b[1]) + 1.0, float(b[2]) - 0.5) + (int(b[5]) - 1) * float((b[7] as Dictionary).get("fh", 3.3))
		for e: Array in [[x0, y0, x1, y0], [x0, y1, x1, y1], [x0, y0, x0, y1], [x1, y0, x1, y1]]:
			var p := W(e[0], e[1], h)
			var q := W(e[2], e[3], h)
			walls.append([(p + q) * 0.5 + Vector3(0, 0.6, 0), Vector3(0.12, 1.2, p.distance_to(q) + 0.1), atan2(q.x - p.x, q.z - p.z)])


# ================================================================ the depot's pipes, the runway's lights, the bridge
func _pipe(pts: Array, r: float, col: Color) -> void:
	for k in range(1, pts.size()):
		var a: Vector3 = pts[k - 1]
		var b: Vector3 = pts[k]
		var m := geo(g.px((a.x + b.x) * 0.5), g.py((a.z + b.z) * 0.5))
		m.tube(a, b, r, r, 9, col, true, true)
		if k < pts.size() - 1:
			m.dome(b, Vector3.ONE * r * 1.35, 8, 6, col, -PI * 0.5)


func _pipes() -> void:
	for p: Array in plan.get("tanks", []):                      # (the tanks themselves are nodes)
		take(p[0], p[1], 4.4)
		place = g.place_at(p[0], p[1])
		for q in 4:
			cover_boxes.append([W(p[0], p[1], g.ground(p[0], p[1])), Vector3(6.6, 1.9, 2.76), q * PI * 0.25, place])
	var col := Kit.C(Kit.METAL, 0.46, 0.43, 0.36)
	for e: Dictionary in plan.get("pipes", []):
		var pts := []
		for p: Array in e["pts"]:
			pts.append(W(p[0], p[1], 10.0 + float(p[2])))
		_pipe(pts, float(e.get("r", 0.11)), col if not e.get("red", false) else RED)
		for k in range(1, pts.size()):                            # stands under the low ones, posts under the high ones
			var a: Vector3 = pts[k - 1]
			var b: Vector3 = pts[k]
			if absf(a.y - b.y) > 0.3:
				continue
			var n := int(a.distance_to(b) / 3.0)
			for q in n:
				var p := a.lerp(b, (q + 0.5) / n)
				geo(g.px(p.x), g.py(p.z)).box(p.x - 0.06, 9.9, p.z - 0.06, p.x + 0.06, p.y - 0.05, p.z + 0.06, STEEL, 1)
				if p.y > 11.5:
					sol.box(p.x - 0.07, 9.9, p.z - 0.07, p.x + 0.07, p.y, p.z + 0.07, "metal")
			if a.y < 11.5:
				var d := b - a
				sol.cbox((a + b) * 0.5 - Vector3(0, (a.y - 10.0) * 0.5, 0), Vector3(0.3, a.y - 9.8, Vector2(d.x, d.z).length()), atan2(d.x, d.z), "metal")


func _runway_lights() -> void:
	var r: Array = plan["slabs"][0]
	var x := float(r[0]) + 2.0
	while x < float(r[0]) + float(r[2]):
		for s: float in [float(r[1]) - 0.8, float(r[1]) + float(r[3]) + 0.8]:
			var c := W(x, s, g.ground(x, s))
			var m := geo(x, s, true)
			m.tube(c - Vector3(0, 0.1, 0), c + Vector3(0, 0.22, 0), 0.05, 0.04, 6, YELLOW, false, true)
			m.dome(c + Vector3(0, 0.22, 0), Vector3(0.10, 0.12, 0.10), 8, 3, Kit.C(Kit.PLAIN, 0.75, 0.80, 0.78) if rng.randf() < 0.75 else Kit.C(Kit.PLAIN, 0.2, 0.2, 0.2), 0.0)
			m.tube(c - Vector3(0, 0.1, 0), c + Vector3(0, 0.035, 0), 0.22, 0.20, 9, Kit.C(Kit.CONCRETE, 0.55, 0.51, 0.44), false, true)
		x += 20.0
	for e: float in [float(r[0]) - 1.2, float(r[0]) + float(r[2]) + 1.2]:      # a row across each end
		for q in 6:
			var y := float(r[1]) + 1.5 + q * 3.0
			var c := W(e, y, g.ground(e, y))
			geo(e, y, true).tube(c, c + Vector3(0, 0.24, 0), 0.06, 0.05, 6, YELLOW, false, true)
			geo(e, y, true).dome(c + Vector3(0, 0.24, 0), Vector3(0.10, 0.10, 0.10), 8, 3, Kit.C(Kit.PLAIN, 0.50, 0.12, 0.08), 0.0)


func _bridge() -> void:
	for d: Array in plan.get("decks", []):
		var x0 := float(d[0])
		var y0 := float(d[1])
		var x1 := x0 + float(d[2])
		var y1 := y0 + float(d[3])
		var h := float(d[4])
		var n := roundi((x1 - x0) / 0.26)
		for q in n:                                            # the planks lie across the road
			var a := lerpf(x0, x1, float(q) / n)
			bx(a + 0.008, y0 + rng.randf_range(-0.06, 0.06), h - 0.09, a + 0.25, y1 + rng.randf_range(-0.06, 0.06), h - rng.randf_range(0.0, 0.012), Kit.C(Kit.PLAIN, 0.36 + rng.randf() * 0.08, 0.29 + rng.randf() * 0.05, 0.21), "", 1)
		solid(x0, y0, h - 0.30, x1, y1, h, "wood")
		for y: float in [y0 + 0.5, (y0 + y1) * 0.5, y1 - 0.5]:
			bx(x0 - 0.3, y - 0.14, h - 0.42, x1 + 0.3, y + 0.14, h - 0.09, Kit.C(Kit.WOOD, 0.26, 0.20, 0.14))
		for x: float in [x0 + 0.4, lerpf(x0, x1, 0.34), lerpf(x0, x1, 0.66), x1 - 0.4]:
			bx(x - 0.22, y0 - 0.1, h - 2.4, x + 0.22, y1 + 0.1, h - 0.42, Kit.C(Kit.MASONRY, 0.52, 0.45, 0.36), "stone")
		for y: float in [y0 + 0.10, y1 - 0.10]:                # kerbs and a rail
			bx(x0, y - 0.09, h, x1, y + 0.09, h + 0.16, Kit.C(Kit.WOOD, 0.34, 0.26, 0.18), "wood")
			for q in 6:
				var x := lerpf(x0 + 0.2, x1 - 0.2, q / 5.0)
				bx(x - 0.05, y - 0.05, h, x + 0.05, y + 0.05, h + 0.95, Kit.C(Kit.WOOD, 0.34, 0.26, 0.18))
			geo(x0, y).tube(W(x0 + 0.1, y, h + 0.9), W(x1 - 0.1, y, h + 0.9), 0.045, 0.045, 6, POLE, true, true)
			walls.append([W((x0 + x1) * 0.5, y, h + 0.6), Vector3(x1 - x0, 1.2, 0.12), 0.0])


# ================================================================ containers, crates, drums
func _container(x: float, y: float, yaw: float, open: bool) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var col: Color = [Kit.C(Kit.METAL, 0.40, 0.15, 0.09), Kit.C(Kit.METAL, 0.13, 0.25, 0.32), Kit.C(Kit.METAL, 0.28, 0.32, 0.20), Kit.C(Kit.METAL, 0.50, 0.42, 0.28)][rng.randi() % 4]
	var L := 3.03                                               # half its length and width
	var B := 1.22
	var H := 2.55
	for s: float in [-1.0, 1.0]:                               # ribbed sides
		var n := 40
		for q in n:
			var z0 := lerpf(-L, L, float(q) / n)
			var z1 := lerpf(-L, L, float(q + 1) / n)
			var a := B - (0.0 if q % 4 in [0, 1] else 0.045) if q % 4 in [0, 1, 2, 3] else B
			var b := B - (0.0 if (q + 1) % 4 in [0, 1] else 0.045)
			m.face(xf * Vector3(s * a, 0.12, z0), xf * Vector3(s * b, 0.12, z1), xf * Vector3(s * b, H - 0.1, z1), xf * Vector3(s * a, H - 0.1, z0), col, xf.basis * Vector3(s, 0, 0))
			if open:
				m.day = Vector2(0.30, 0.0)
				m.face(xf * Vector3(s * (a - 0.02), 0.12, z0), xf * Vector3(s * (b - 0.02), 0.12, z1), xf * Vector3(s * (b - 0.02), H - 0.1, z1), xf * Vector3(s * (a - 0.02), H - 0.1, z0), col, xf.basis * Vector3(-s, 0, 0))
				m.day = Vector2(1.0, 0.0)
		_b(m, xf, s * B - 0.05, 0.0, -L, s * B + 0.02, 0.14, L, col)
		_b(m, xf, s * B - 0.05, H - 0.12, -L, s * B + 0.02, H, L, col)
		for z: float in [-L, L]:
			_b(m, xf, s * B - 0.09, 0.0, z - 0.07, s * B + 0.03, H, z + 0.07, col)
	m.face(xf * Vector3(-B, H - 0.02, -L), xf * Vector3(B, H - 0.02, -L), xf * Vector3(B, H - 0.02, L), xf * Vector3(-B, H - 0.02, L), col, Vector3.UP)
	for z: float in [-1.0, 1.0]:
		_b(m, xf, -B, H - 0.14, z * L - 0.06, B, H, z * L + 0.06, col)
		_b(m, xf, -B, 0.0, z * L - 0.06, B, 0.05, z * L + 0.06, col)
	if open:
		m.day = Vector2(0.26, 0.0)
		m.face(xf * Vector3(-B, H - 0.13, -L), xf * Vector3(B, H - 0.13, -L), xf * Vector3(B, H - 0.13, L), xf * Vector3(-B, H - 0.13, L), col, Vector3.DOWN)
		_b(m, xf, -B + 0.06, 0.0, -L, B - 0.06, 0.05, L, Kit.C(Kit.BOARDS, 0.34, 0.27, 0.20))
		m.day = Vector2(1.0, 0.0)
		for z: float in [-1.0, 1.0]:                          # its doors, folded right back along the sides
			for s: float in [-1.0, 1.0]:
				_b(m, xf, s * (B + 0.05) - 0.025, 0.12, z * (L - 0.60) - 0.60, s * (B + 0.05) + 0.025, H - 0.12, z * (L - 0.60) + 0.60, col)
				for q in 2:
					var zz := z * (L - 0.35 - q * 0.5)
					m.tube(xf * Vector3(s * (B + 0.10), 0.2, zz), xf * Vector3(s * (B + 0.10), H - 0.2, zz), 0.018, 0.018, 5, GALV, true, true)
		for s: float in [-1.0, 1.0]:
			_s(xf, yaw, s * B - 0.06, 0.0, -L, s * B + 0.06, H, L, "metal")
			cover_boxes.append([xf * Vector3(s * B, 0, 0), Vector3(0.14, H, L * 2.0), yaw, place])
		_s(xf, yaw, -B, H - 0.12, -L, B, H, L, "metal")
		posts.append({"pos": xf * Vector3(0, 0, L - 0.75), "look": xf.basis * Vector3(0, 0, 1), "place": place, "floor": 0, "kind": "door"})
		posts.append({"pos": xf * Vector3(0, 0, -L + 0.75), "look": xf.basis * Vector3(0, 0, -1), "place": place, "floor": 0, "kind": "door"})
	else:
		for z: float in [-1.0, 1.0]:
			m.face(xf * Vector3(-B, 0.05, z * L), xf * Vector3(B, 0.05, z * L), xf * Vector3(B, H - 0.1, z * L), xf * Vector3(-B, H - 0.1, z * L), col, xf.basis * Vector3(0, 0, z))
			for q in 4:
				var xx := -0.85 + q * 0.57
				m.tube(xf * Vector3(xx, 0.15, z * (L + 0.05)), xf * Vector3(xx, H - 0.15, z * (L + 0.05)), 0.02, 0.02, 5, GALV, true, true)
			_b(m, xf, -0.02, 0.05, z * (L + 0.01) - 0.01, 0.02, H - 0.1, z * (L + 0.01) + 0.01, DARK)
		_s(xf, yaw, -B, 0.0, -L, B, H, L, "metal")
		cover_boxes.append([xf.origin, Vector3(B * 2.0, H, L * 2.0), yaw, place])
	for q in 4:
		var p := xf * Vector3(0, 0, -2.4 + q * 1.6)
		take(g.px(p.x), g.py(p.z), 1.3)


func _crates_big(x: float, y: float, yaw: float) -> void:        # army crates in a stack two high
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var cols := [Kit.C(Kit.WOOD, 0.27, 0.30, 0.18), Kit.C(Kit.WOOD, 0.33, 0.33, 0.22), Kit.C(Kit.WOOD, 0.44, 0.35, 0.24)]
	for e: Array in [[-0.95, 0.0, 0.0], [0.62, 0.0, 0.05], [-0.35, 1.02, 0.0]]:
		var c: Color = cols[rng.randi() % 3]
		_b(m, xf, float(e[0]) - 0.75, e[1], -0.60, float(e[0]) + 0.75, float(e[1]) + 1.0, 0.60 + float(e[2]), c, 0)
		for hh: float in [0.0, 0.90]:
			_b(m, xf, float(e[0]) - 0.77, float(e[1]) + hh, -0.62, float(e[0]) + 0.77, float(e[1]) + hh + 0.10, 0.62 + float(e[2]), Rooms.DARKOAK, 0)
		for z: float in [-0.625, 0.605 + float(e[2])]:
			_b(m, xf, float(e[0]) - 0.32, float(e[1]) + 0.36, z, float(e[0]) + 0.32, float(e[1]) + 0.62, z + 0.02, Kit.C(Kit.PLAIN, 0.62, 0.55, 0.24), 0)
	_s(xf, yaw, -1.72, 0.0, -0.62, 1.39, 1.0, 0.64, "wood")
	_s(xf, yaw, -1.12, 1.0, -0.62, 0.42, 2.02, 0.62, "wood")
	cover_boxes.append([xf * Vector3(-0.16, 0, 0), Vector3(3.1, 1.0, 1.26), yaw, place])
	take(x, y, 1.7)


func _drum(m: Kit.Geo, p: Vector3, col: Color) -> void:
	m.tube(p, p + Vector3(0, 0.88, 0), 0.29, 0.29, 14, col, false, true)
	for e: float in [0.02, 0.30, 0.58, 0.84]:
		m.tube(p + Vector3(0, e, 0), p + Vector3(0, e + 0.035, 0), 0.305, 0.305, 14, col, false, true)


func _drumstack(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var cols := [Kit.C(Kit.METAL, 0.11, 0.22, 0.30), OLIVE, Kit.C(Kit.METAL, 0.40, 0.36, 0.28), Kit.C(Kit.METAL, 0.30, 0.17, 0.10)]
	for q in 6:
		if q == 5 and rng.randf() < 0.6:
			continue
		_drum(m, c + Vector3(-0.64 + (q % 3) * 0.64, 0, -0.32 + (q / 3) * 0.64), cols[rng.randi() % 4])
	if rng.randf() < 0.6:
		var p := c + Vector3(rng.randf_range(-0.3, 0.3), 0.88, 0.0)
		_drum(m, p, cols[rng.randi() % 4])
		sol.cbox(p + Vector3(0, 0.44, 0), Vector3(0.56, 0.88, 0.56), 0.0, "metal")
	sol.cbox(c + Vector3(0, 0.44, 0), Vector3(1.88, 0.9, 1.24), 0.0, "metal")
	cover(x, y, c.y, Vector3(1.88, 0.9, 1.24), 0.0)
	take(x, y, 1.1)


func _tyres(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	for e: Array in [[-0.45, 0.0, 4], [0.45, 0.1, 3], [0.0, 0.8, 2]]:
		for q in int(e[2]):
			var p := c + Vector3(float(e[0]) + rng.randf_range(-0.05, 0.05), q * 0.27, float(e[1]))
			m.tube(p, p + Vector3(0, 0.26, 0), 0.43, 0.43, 16, RUBBER, false, true)
			m.tube(p + Vector3(0, 0.255, 0), p + Vector3(0, 0.265, 0), 0.23, 0.23, 12, Kit.C(Kit.PLAIN, 0.015, 0.015, 0.015), false, true)
	sol.cbox(c + Vector3(0, 0.5, 0.05), Vector3(1.75, 1.0, 0.9), 0.0, "sand")
	cover(x, y, c.y, Vector3(1.75, 1.0, 0.9), 0.0)
	take(x, y, 1.1)


# ================================================================ things on wheels and wings
func _wheel(m: Kit.Geo, xf: Transform3D, p: Vector3, r: float, wd: float) -> void:
	m.tube(xf * (p - Vector3(wd * 0.5, 0, 0)), xf * (p + Vector3(wd * 0.5, 0, 0)), r, r, 16, RUBBER, true, true)
	for s: float in [-1.0, 1.0]:
		m.tube(xf * (p + Vector3(s * wd * 0.40, 0, 0)), xf * (p + Vector3(s * (wd * 0.5 + 0.02), 0, 0)), r * 0.52, r * 0.42, 12, Kit.C(Kit.METAL, 0.42, 0.40, 0.34), true, true)


## The rangers' old truck: a round-nosed cab, a slatted bed, a canvas roll. Its nose is at -Z.
func _old_truck(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var paint := Kit.C(Kit.METAL, 0.30, 0.38, 0.26)
	var cream := Kit.C(Kit.METAL, 0.66, 0.62, 0.50)
	var glass := Kit.C(Kit.PLAIN, 0.09, 0.12, 0.13)
	_b(m, xf, -0.42, 0.55, -2.9, 0.42, 0.75, 3.0, DARK)
	_b(m, xf, -0.55, 0.75, -2.95, 0.55, 1.28, -1.55, paint)                                    # bonnet
	m.tube(xf * Vector3(0, 1.22, -2.95), xf * Vector3(0, 1.26, -1.5), 0.50, 0.58, 14, paint, true, false)
	for q in 6:
		_b(m, xf, -0.36 + q * 0.13, 0.72, -3.0, -0.30 + q * 0.13, 1.35, -2.94, cream)
	for s: float in [-1.0, 1.0]:
		m.tube(xf * Vector3(s * 0.78, 0.92, -2.95), xf * Vector3(s * 0.78, 0.92, -2.75), 0.15, 0.13, 12, cream, true, true)
		m.tube(xf * Vector3(s * 0.78, 0.92, -2.97), xf * Vector3(s * 0.78, 0.92, -2.94), 0.12, 0.12, 12, Kit.C(Kit.PLAIN, 0.84, 0.82, 0.72), true, false)
		for q in 5:                                              # round mudguards
			var a0 := PI * q / 5.0
			var a1 := PI * (q + 1) / 5.0
			var c := Vector3(s * 0.88, 0.55, -2.1)
			m.face(xf * (c + Vector3(-0.17, sin(a0) * 0.62, cos(a0) * 0.62)), xf * (c + Vector3(0.17, sin(a0) * 0.62, cos(a0) * 0.62)), xf * (c + Vector3(0.17, sin(a1) * 0.62, cos(a1) * 0.62)), xf * (c + Vector3(-0.17, sin(a1) * 0.62, cos(a1) * 0.62)), paint, xf.basis * Vector3(0, sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5)))
		_wheel(m, xf, Vector3(s * 0.88, 0.45, -2.1), 0.45, 0.24)
		_wheel(m, xf, Vector3(s * 0.90, 0.45, 1.9), 0.45, 0.30)
		_b(m, xf, s * 0.95 - 0.12, 0.42, -1.5, s * 0.95 + 0.12, 0.50, -0.2, DARK)
	_b(m, xf, -0.86, 0.75, -1.55, 0.86, 1.50, -0.15, paint)                                    # the cab
	_b(m, xf, -0.82, 1.50, -1.45, 0.82, 2.08, -0.20, paint, 1)
	_b(m, xf, -0.70, 1.52, -1.47, 0.70, 1.98, -1.44, glass)
	for s: float in [-1.0, 1.0]:
		_b(m, xf, s * 0.825 - 0.01, 1.52, -1.25, s * 0.825 + 0.01, 1.96, -0.45, glass)
	_b(m, xf, -0.88, 2.08, -1.55, 0.88, 2.16, -0.12, cream)
	_b(m, xf, -1.05, 0.95, 0.0, 1.05, 1.05, 3.1, Kit.C(Kit.BOARDS, 0.42, 0.33, 0.23))           # the bed
	for s: float in [-1.0, 1.0]:
		for q in 3:
			_b(m, xf, s * 1.03 - 0.025, 1.12 + q * 0.24, 0.0, s * 1.03 + 0.025, 1.27 + q * 0.24, 3.1, Kit.C(Kit.WOOD, 0.44, 0.35, 0.24))
		for z: float in [0.05, 1.05, 2.05, 3.05]:
			_b(m, xf, s * 1.06 - 0.03, 0.95, z - 0.04, s * 1.06 + 0.03, 1.80, z + 0.04, POLE)
	for q in 3:
		_b(m, xf, -1.0, 1.12 + q * 0.24, 0.0, 1.0, 1.27 + q * 0.24, 0.05, Kit.C(Kit.WOOD, 0.44, 0.35, 0.24))
	Rooms.bag(m, xf * Transform3D(Basis(Vector3.UP, 1.5), Vector3(-0.5, 1.2, 0.7)), Vector3(0.9, 0.34, 0.6), Kit.C(Kit.BURLAP, 0.56, 0.48, 0.34))
	Rooms.bag(m, xf * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.4, 1.2, 0.6)), Vector3(0.9, 0.34, 0.6), Kit.C(Kit.BURLAP, 0.50, 0.42, 0.30))
	_crate(m, xf * Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.3, 1.42, 1.9)), 0.72, PINE)
	_drum(m, xf * Vector3(-0.55, 1.05, 2.5), Kit.C(Kit.METAL, 0.11, 0.22, 0.30))
	_s(xf, yaw, -1.05, 0.35, -2.95, 1.05, 1.50, 3.1, "metal")
	_s(xf, yaw, -0.86, 1.50, -1.5, 0.86, 2.16, -0.15, "metal")
	cover_boxes.append([xf.origin, Vector3(2.1, 1.4, 6.0), yaw, place])
	for q in 4:
		var p := xf * Vector3(0, 0, -2.2 + q * 1.5)
		take(g.px(p.x), g.py(p.z), 1.2)


func _fuelcart(x: float, y: float, yaw: float) -> void:           # a little tanker you push to a plane
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	m.tube(xf * Vector3(0, 0.98, -1.25), xf * Vector3(0, 0.98, 1.25), 0.56, 0.56, 18, Kit.C(Kit.METAL, 0.62, 0.55, 0.36), true, true)
	for z: float in [-1.0, 0.0, 1.0]:
		m.tube(xf * Vector3(0, 0.98, z - 0.03), xf * Vector3(0, 0.98, z + 0.03), 0.58, 0.58, 18, RED, true, true)
	_b(m, xf, -0.5, 0.35, -1.35, 0.5, 0.47, 1.35, STEEL)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.85, 0.85]:
			_wheel(m, xf, Vector3(s * 0.62, 0.32, z), 0.32, 0.18)
	m.tube(xf * Vector3(0, 0.42, -1.3), xf * Vector3(0, 0.62, -2.3), 0.035, 0.035, 6, STEEL, true, true)
	m.tube(xf * Vector3(0, 1.5, 0.2), xf * Vector3(0, 1.66, 0.2), 0.16, 0.16, 12, STEEL, false, true)
	_b(m, xf, -0.35, 0.55, 1.28, 0.35, 1.25, 1.55, RED)
	_s(xf, yaw, -0.66, 0.0, -1.3, 0.66, 1.52, 1.55, "metal")
	cover_boxes.append([xf.origin, Vector3(1.35, 1.5, 2.9), yaw, place])
	take(x, y, 1.6)


func _air_steps(x: float, y: float, yaw: float) -> void:          # steps on wheels for getting into a plane
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for q in 8:
		_b(m, xf, -0.5, 0.22 + q * 0.2, -1.0 + q * 0.24, 0.5, 0.26 + q * 0.2, -0.74 + q * 0.24, Kit.C(Kit.METAL, 0.52, 0.52, 0.48))
	for s: float in [-0.52, 0.52]:
		m.tube(xf * Vector3(s, 0.2, -1.05), xf * Vector3(s, 1.75, 0.95), 0.04, 0.04, 5, YELLOW, true, true)
		m.tube(xf * Vector3(s, 1.1, -1.05), xf * Vector3(s, 2.65, 0.95), 0.025, 0.025, 5, YELLOW, true, true)
		for z: float in [-1.0, 0.0, 0.92]:
			var hh := 0.2 + (z + 1.05) * 0.775
			m.tube(xf * Vector3(s, 0.1, z), xf * Vector3(s, hh + 0.9, z), 0.025, 0.025, 5, YELLOW, true, true)
		_wheel(m, xf, Vector3(s, 0.13, -0.8), 0.13, 0.07)
		_wheel(m, xf, Vector3(s, 0.13, 0.8), 0.13, 0.07)
	_s(xf, yaw, -0.55, 0.0, -1.0, 0.55, 1.7, 1.0, "metal")
	cover_boxes.append([xf.origin, Vector3(1.1, 1.65, 2.0), yaw, place])
	take(x, y, 1.2)


## A round body from rings: [z, half width, half height, middle height].
func _body(m: Kit.Geo, xf: Transform3D, rings: Array, col: Color, sides: int = 14, from: float = 0.0, to: float = 1.0, inside: bool = false) -> void:
	for k in range(1, rings.size()):
		var a: Array = rings[k - 1]
		var b: Array = rings[k]
		for q in sides:
			var t0 := lerpf(from, to, float(q) / sides)
			var t1 := lerpf(from, to, float(q + 1) / sides)
			var pt := func(r: Array, t: float) -> Vector3:
				var an := t * TAU - PI * 0.5
				return Vector3(cos(an) * float(r[1]), float(r[3]) + sin(an) * float(r[2]), r[0])
			var am := (t0 + t1) * 0.5 * TAU - PI * 0.5
			m.face(xf * (pt.call(a, t0) as Vector3), xf * (pt.call(a, t1) as Vector3), xf * (pt.call(b, t1) as Vector3), xf * (pt.call(b, t0) as Vector3), col, xf.basis * Vector3(cos(am), sin(am), 0) * (-1.0 if inside else 1.0))


## A small high-winged bush plane on fat tyres, nose at -Z.
func _plane(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var white := Kit.C(Kit.METAL, 0.74, 0.71, 0.62)
	var stripe := Kit.C(Kit.METAL, 0.62, 0.30, 0.06)
	var glass := Kit.C(Kit.PLAIN, 0.08, 0.11, 0.12)
	_body(m, xf, [[-3.1, 0.30, 0.30, 1.35], [-2.9, 0.46, 0.46, 1.36], [-1.9, 0.52, 0.55, 1.40], [-1.3, 0.56, 0.66, 1.46], [0.6, 0.56, 0.66, 1.46], [1.6, 0.40, 0.46, 1.42], [4.2, 0.12, 0.16, 1.48]], white, 16)
	_body(m, xf, [[-2.92, 0.475, 0.12, 1.30], [-1.3, 0.575, 0.12, 1.30], [0.6, 0.575, 0.12, 1.30], [4.0, 0.15, 0.06, 1.44]], stripe, 10)
	_b(m, xf, -0.50, 1.62, -1.45, 0.50, 2.02, 0.35, glass)
	_b(m, xf, -0.54, 2.0, -1.35, 0.54, 2.10, 0.6, white)
	for s: float in [-1.0, 1.0]:
		_b(m, xf, minf(s * 0.3, s * 5.6), 2.06, -1.25, maxf(s * 0.3, s * 5.6), 2.20, 0.25, white)
		_b(m, xf, minf(s * 4.7, s * 5.62), 2.05, -1.27, maxf(s * 4.7, s * 5.62), 2.21, 0.27, stripe)
		m.tube(xf * Vector3(s * 0.5, 1.0, -0.6), xf * Vector3(s * 2.9, 2.06, -0.55), 0.045, 0.045, 5, white)
		m.tube(xf * Vector3(s * 0.4, 1.0, -1.2), xf * Vector3(s * 0.95, 0.42, -1.2), 0.05, 0.05, 6, white)
		_wheel(m, xf, Vector3(s * 1.0, 0.38, -1.2), 0.38, 0.26)
		_b(m, xf, minf(0.0, s * 1.6), 1.50, 3.55, maxf(0.0, s * 1.6), 1.56, 4.2, white)
	m.face(xf * Vector3(0.03, 1.55, 3.3), xf * Vector3(0.03, 1.55, 4.3), xf * Vector3(0.03, 2.75, 4.35), xf * Vector3(0.03, 2.75, 3.95), stripe, xf.basis * Vector3(1, 0, 0))
	m.face(xf * Vector3(-0.03, 1.55, 3.3), xf * Vector3(-0.03, 1.55, 4.3), xf * Vector3(-0.03, 2.75, 4.35), xf * Vector3(-0.03, 2.75, 3.95), stripe, xf.basis * Vector3(-1, 0, 0))
	_wheel(m, xf, Vector3(0, 0.16, 3.9), 0.16, 0.10)
	m.tube(xf * Vector3(0, 0.2, 3.9), xf * Vector3(0, 1.4, 3.7), 0.03, 0.03, 5, white)
	m.tube(xf * Vector3(0, 1.35, -3.1), xf * Vector3(0, 1.35, -3.42), 0.14, 0.04, 10, stripe, false, true)
	m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), 0.7), Vector3(0, 1.35, -3.22)), Vector3(0.13, 2.1, 0.03), DARK)
	_s(xf, yaw, -0.6, 0.85, -3.1, 0.6, 2.1, 1.8, "metal")
	_s(xf, yaw, -5.6, 2.04, -1.25, 5.6, 2.22, 0.25, "metal")
	_s(xf, yaw, -0.25, 1.2, 1.8, 0.25, 1.7, 4.3, "metal")
	for s: float in [-1.0, 1.0]:
		_s(xf, yaw, s * 1.0 - 0.15, 0.0, -1.55, s * 1.0 + 0.15, 0.78, -0.85, "metal")
	cover_boxes.append([xf * Vector3(0, 0, -0.7), Vector3(1.3, 1.9, 4.6), yaw, place])
	for e: Vector2 in [Vector2(0, -2.2), Vector2(0, 0), Vector2(0, 2.2), Vector2(0, 4), Vector2(2.4, -0.5), Vector2(-2.4, -0.5), Vector2(4.6, -0.5), Vector2(-4.6, -0.5)]:
		var p := xf * Vector3(e.x, 0, e.y)
		take(g.px(p.x), g.py(p.z), 1.2)


## What's left of a cargo plane that didn't get off the ground thirty years ago: its body, lying in the grass. Both ends are
## open, so you can walk (or shoot) through it.
func _hulk(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var skin := Kit.C(Kit.METAL, 0.50, 0.50, 0.47)
	var ins := Kit.C(Kit.METAL, 0.33, 0.35, 0.30)
	var rings := [[-6.2, 1.36, 1.36, 1.02], [-3.0, 1.38, 1.38, 1.02], [1.0, 1.38, 1.38, 1.02], [4.4, 1.30, 1.30, 1.06], [6.4, 1.10, 1.16, 1.16]]
	_body(m, xf, rings, skin, 22, 0.10, 0.90)
	for e: Array in [[-6.2, 1.36, 1.02], [6.4, 1.13, 1.16]]:        # both ends torn: the skin runs out unevenly, bent a little
		var last := []
		for q in 27:
			var a := lerpf(0.10, 0.90, q / 26.0) * TAU - PI * 0.5
			var c := Vector3(cos(a), sin(a), 0)
			var ln := signf(e[0]) * (0.05 + 0.42 * pow(vis.randf(), 2.0))
			var now := [Vector3(0, e[2], e[0]) + c * float(e[1]), Vector3(0, e[2], float(e[0]) + ln) + c * (float(e[1]) + vis.randf_range(-0.10, 0.05))]
			if last:
				m.face(xf * (last[0] as Vector3), xf * (now[0] as Vector3), xf * (now[1] as Vector3), xf * (last[1] as Vector3), skin, xf.basis * c)
				m.face(xf * (last[0] as Vector3), xf * (now[0] as Vector3), xf * (now[1] as Vector3), xf * (last[1] as Vector3), ins, xf.basis * -c)
			last = now
	m.day = Vector2(0.34, 0.0)
	var in_ := rings.map(func(r: Array) -> Array: return [r[0], float(r[1]) - 0.05, float(r[2]) - 0.05, r[3]])
	_body(m, xf, in_, ins, 22, 0.10, 0.90, true)
	for q in 9:                                                  # its ribs
		var z := -5.8 + q * 1.45
		var r0 := 1.30 if z < 3.0 else 1.18
		_body(m, xf, [[z, r0, r0, 1.02], [z + 0.09, r0, r0, 1.02]], Kit.C(Kit.METAL, 0.24, 0.26, 0.22), 14, 0.10, 0.90, true)
	m.day = Vector2(1.0, 0.0)
	_b(m, xf, -0.95, 0.0, -6.2, 0.95, 0.05, 6.3, Kit.C(Kit.METAL, 0.30, 0.29, 0.26))
	for q in 6:                                                  # windows, a faded stripe
		for s: float in [-1.0, 1.0]:
			m.tube(xf * Vector3(s * 1.33, 1.45, -4.6 + q * 1.5), xf * Vector3(s * 1.345, 1.45, -4.6 + q * 1.5), 0.20, 0.20, 12, Kit.C(Kit.PLAIN, 0.03, 0.035, 0.035), true, true)
	for s: float in [-1.0, 1.0]:
		m.face(xf * Vector3(s * 1.39, 0.92, -6.1), xf * Vector3(s * 1.39, 0.92, 3.0), xf * Vector3(s * 1.385, 1.10, 3.0), xf * Vector3(s * 1.385, 1.10, -6.1), Kit.C(Kit.METAL, 0.36, 0.17, 0.09), xf.basis * Vector3(s, 0, 0))
		_b(m, xf, minf(s * 1.3, s * 3.4), 0.72, -1.7, maxf(s * 1.3, s * 3.4), 0.95, 0.5, skin)            # a stump of each wing
		_s(xf, yaw, minf(s * 1.25, s * 3.4), 0.0, -1.7, maxf(s * 1.25, s * 3.4), 0.95, 0.5, "metal")
		_s(xf, yaw, s * 1.28 - 0.10, 0.0, -6.2, s * 1.28 + 0.10, 2.0, 4.6, "metal")
		_s(xf, yaw, s * 1.10 - 0.10, 0.0, 4.6, s * 1.10 + 0.10, 2.0, 6.4, "metal")
		cover_boxes.append([xf * Vector3(s * 1.28, 0, -0.6), Vector3(0.3, 1.9, 11.0), yaw, place])
		cover_boxes.append([xf * Vector3(s * 2.4, 0, -0.6), Vector3(2.0, 0.95, 2.2), yaw, place])
	_s(xf, yaw, -1.0, 2.14, -6.2, 1.0, 2.38, 6.4, "metal")
	posts.append({"pos": xf * Vector3(0, 0, -5.4), "look": xf.basis * Vector3(0, 0, -1), "place": place, "floor": 0, "kind": "door"})
	posts.append({"pos": xf * Vector3(0, 0, 5.4), "look": xf.basis * Vector3(0, 0, 1), "place": place, "floor": 0, "kind": "door"})
	for q in 9:
		var p := xf * Vector3(0, 0, -6.4 + q * 1.6)
		take(g.px(p.x), g.py(p.z), 1.6)
	for s: float in [-2.4, 2.4]:
		var p := xf * Vector3(s, 0, -0.6)
		take(g.px(p.x), g.py(p.z), 1.4)


# ================================================================ the rangers' camp
func _water_tank(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	for q in 4:
		var e := Vector2(-1.0 + (q % 2) * 2.0, -1.0 + (q / 2) * 2.0)
		m.tube(c + Vector3(e.x * 1.25, -0.3, e.y * 1.25), c + Vector3(e.x * 0.95, 4.0, e.y * 0.95), 0.09, 0.08, 7, POLE)
		sol.cbox(c + Vector3(e.x * 1.15, 1.6, e.y * 1.15), Vector3(0.24, 3.8, 0.24), 0.0, "wood")
	for q in 4:
		var a := Basis(Vector3.UP, q * PI * 0.5)
		if q != 2:
			m.tube(c + a * Vector3(-1.22, 0.4, 1.22), c + a * Vector3(1.05, 2.4, 1.05), 0.04, 0.04, 5, POLE)
		m.tube(c + a * Vector3(-1.05, 2.4, 1.05), c + a * Vector3(1.05, 2.4, 1.05), 0.05, 0.05, 5, POLE)
	m.box(c.x - 1.35, c.y + 4.0, c.z - 1.35, c.x + 1.35, c.y + 4.12, c.z + 1.35, Kit.C(Kit.BOARDS, 0.40, 0.32, 0.23))
	m.tube(c + Vector3(0, 4.12, 0), c + Vector3(0, 6.1, 0), 1.2, 1.2, 22, Kit.C(Kit.METAL, 0.42, 0.45, 0.42), false, false)
	for q in 5:
		m.tube(c + Vector3(0, 4.2 + q * 0.42, 0), c + Vector3(0, 4.26 + q * 0.42, 0), 1.225, 1.225, 22, STEEL, false, false)
	m.tube(c + Vector3(0, 6.1, 0), c + Vector3(0, 6.62, 0), 1.3, 0.12, 22, Kit.C(Kit.METAL, 0.40, 0.33, 0.26), false, true)
	m.tube(c + Vector3(0.9, 4.1, 0.9), c + Vector3(0.9, 0.95, 0.9), 0.035, 0.035, 6, GALV)
	m.tube(c + Vector3(0.9, 1.0, 0.9), c + Vector3(0.9, 1.0, 1.35), 0.035, 0.035, 6, GALV)
	m.tube(c + Vector3(0.9, 0.0, 1.4), c + Vector3(0.9, 0.42, 1.4), 0.20, 0.24, 10, GALV, false, false)
	m.tube(c + Vector3(0.9, 0.30, 1.4), c + Vector3(0.9, 0.32, 1.4), 0.22, 0.22, 10, Kit.C(Kit.PLAIN, 0.08, 0.13, 0.14), false, true)
	sol.cbox(c + Vector3(0, 5.2, 0), Vector3(2.4, 2.4, 2.4), 0.0, "metal")
	take(x, y, 1.9)


func _campfire(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	for q in 9:
		var a := q * TAU / 9.0
		m.dome(c + Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62), Vector3(0.17, 0.15, 0.15), 7, 3, Kit.C(Kit.ROCK, 0.50, 0.46, 0.42), -0.4)
	m.tube(c + Vector3(0, -0.05, 0), c + Vector3(0, 0.02, 0), 0.55, 0.5, 12, Kit.C(Kit.PLAIN, 0.06, 0.055, 0.05), false, true)
	for q in 5:
		var a := q * TAU / 5.0 + 0.3
		m.tube(c + Vector3(cos(a) * 0.52, 0.05, sin(a) * 0.52), c + Vector3(cos(a + 2.7) * 0.10, 0.30, sin(a + 2.7) * 0.10), 0.055, 0.04, 6, Kit.C(Kit.WOOD, 0.12, 0.09, 0.07), true, true)
	for q in 5:
		m.dome(c + Vector3(vis.randf_range(-0.2, 0.2), 0.03, vis.randf_range(-0.2, 0.2)), Vector3(0.10, 0.06, 0.10), 6, 3, Kit.C(Kit.GLOW, 1.0, 0.30, 0.05))
	m.tube(c + Vector3(-0.7, 0, 0), c + Vector3(-0.35, 0.95, 0), 0.025, 0.02, 5, POLE)
	m.tube(c + Vector3(0.7, 0, 0), c + Vector3(0.35, 0.95, 0), 0.025, 0.02, 5, POLE)
	m.tube(c + Vector3(-0.45, 0.88, 0), c + Vector3(0.45, 0.88, 0), 0.02, 0.02, 5, POLE)
	m.tube(c + Vector3(0, 0.42, 0), c + Vector3(0, 0.62, 0), 0.13, 0.15, 10, DARK, true, false)
	for q in 3:                                                  # logs to sit on
		var a := q * TAU / 3.0 + 0.8
		var p := c + Vector3(cos(a) * 1.9, 0.20, sin(a) * 1.9)
		var d := Vector3(-sin(a), 0, cos(a)) * 0.8
		m.tube(p - d, p + d, 0.21, 0.19, 9, Kit.C(Kit.WOOD, 0.36, 0.28, 0.20), true, true)
		sol.cbox(p, Vector3(0.40, 0.42, 1.6), -a, "wood")
	take(x, y, 2.3)


# ================================================================ masts, the windsock
func _mast(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c - Vector3(0, 0.2, 0), c + Vector3(0, 0.45, 0), 0.32, 0.26, 10, Kit.C(Kit.CONCRETE, 0.55, 0.51, 0.44), false, true)
	m.tube(c + Vector3(0, 0.4, 0), c + Vector3(0, 11.0, 0), 0.12, 0.07, 9, GALV, false, true)
	m.box(c.x - 1.1, c.y + 10.8, c.z - 0.05, c.x + 1.1, c.y + 10.92, c.z + 0.05, STEEL)
	for q in 4:
		var p := c + Vector3(-0.95 + q * 0.63, 11.05, 0.12)
		m.obox(Transform3D(Basis(Vector3.RIGHT, 0.7), p), Vector3(0.44, 0.34, 0.16), STEEL)
		m.obox(Transform3D(Basis(Vector3.RIGHT, 0.7), p + Vector3(0, -0.055, 0.065)), Vector3(0.38, 0.28, 0.02), Kit.C(Kit.PLAIN, 0.70, 0.70, 0.62))
	sol.cbox(c + Vector3(0, 5.4, 0), Vector3(0.26, 11.0, 0.26), 0.0, "metal")
	take(x, y, 0.4)


func _windsock(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c - Vector3(0, 0.2, 0), c + Vector3(0, 6.4, 0), 0.06, 0.045, 8, Kit.C(Kit.METAL, 0.66, 0.63, 0.55), false, true)
	for q in 3:
		var a := q * TAU / 3.0
		m.tube(c + Vector3(0, 3.6, 0), c + Vector3(cos(a) * 2.0, 0, sin(a) * 2.0), 0.012, 0.012, 4, STEEL)
	var p := c + Vector3(0.1, 6.25, 0)
	var d := Vector3(1.0, -0.10, 0.28).normalized()                # the wind comes from the west-north-west
	for q in 5:
		var r0 := lerpf(0.42, 0.20, q / 5.0)
		var r1 := lerpf(0.42, 0.20, (q + 1) / 5.0)
		var e := p + d * 0.62 + Vector3(0, -0.05 * q, 0)
		var col := Kit.C(Kit.CLOTH, 0.80, 0.33, 0.07) if q % 2 == 0 else Kit.C(Kit.CLOTH, 0.82, 0.79, 0.70)
		m.tube(p, e, r0, r1, 14, col, false, false)
		m.day = Vector2(0.45, 0.0)
		for s in 7:                                              # its inside
			var a0 := s * TAU / 7.0
			var a1 := (s + 1) * TAU / 7.0
			var pq := d.cross(Vector3.UP).normalized()
			var pu := pq.cross(d)
			var off := func(a: float) -> Vector3: return pq * cos(a) + pu * sin(a)
			m.face(p + (off.call(a0) as Vector3) * r0 * 0.97, p + (off.call(a1) as Vector3) * r0 * 0.97, e + (off.call(a1) as Vector3) * r1 * 0.97, e + (off.call(a0) as Vector3) * r1 * 0.97, col, -((off.call(a0) as Vector3) + (off.call(a1) as Vector3)))
		m.day = Vector2(1.0, 0.0)
		p = e
	sol.cbox(c + Vector3(0, 3.2, 0), Vector3(0.14, 6.4, 0.14), 0.0, "metal")
	take(x, y, 0.4)


# ================================================================ what grows, and what the termites built
func _acacia(kind: String, x: float, y: float) -> void:
	var h := g.ground(x, y)
	_tree(kind, x, y, h - 0.05, rng.randf_range(0.85, 1.15))
	solid(x - 0.27, y - 0.27, h - 0.3, x + 0.27, y + 0.27, h + 2.3, "wood")
	cover(x, y, h, Vector3(0.75, 1.9, 0.75), 0.0)
	take(x, y, 0.8)


func _dead(x: float, y: float) -> void:
	var h := g.ground(x, y)
	_tree("dead", x, y, h - 0.05, rng.randf_range(0.8, 1.1))
	solid(x - 0.22, y - 0.22, h - 0.3, x + 0.22, y + 0.22, h + 2.3, "wood")
	take(x, y, 0.6)


## A termite mound: a chimney of baked red earth with smaller ones leaning on it.
func _termites(x: float, y: float) -> void:
	var h := g.ground(x, y)
	var c := W(x, y, h - 0.15)
	var m := geo(x, y)
	var tall := rng.randf_range(1.7, 2.9)
	var sd := rng.randf() * 60.0
	for e: Array in [[Vector3.ZERO, tall, 0.72], [Vector3(0.52, 0, 0.18), tall * 0.62, 0.46], [Vector3(-0.42, 0, 0.36), tall * 0.45, 0.44], [Vector3(-0.1, 0, -0.5), tall * 0.55, 0.42]]:
		var o: Vector3 = c + (e[0] as Vector3)
		var base := m.v.size()
		var sides := 9
		var rings := 7
		for k in rings + 1:
			var t := float(k) / rings
			for q in sides + 1:
				var a := float(q % sides) / sides * TAU
				var lump := 1.0 + 0.20 * sin(a * 3.0 + sd + t * 5.0) + 0.14 * sin(a * 5.0 - sd * 1.7 + t * 9.0)
				var r := float(e[2]) * pow(1.0 - t, 0.62) * lump + 0.02
				m.v.append(o + Vector3(cos(a) * r + sin(t * 3.0 + sd) * 0.10, t * float(e[1]), sin(a) * r))
				m.n.append(Vector3(cos(a), 0.45, sin(a)).normalized())
				var pale := 0.86 + 0.2 * t
				m.c.append(Kit.C(Kit.PLASTER, 0.56 * pale, 0.34 * pale, 0.21 * pale))
				m.t.append(Vector2(1, 0))
		for k in rings:
			for q in sides:
				var a := base + k * (sides + 1) + q
				var b := a + sides + 1
				m.i.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1]))
	sol.cbox(c + Vector3(0, tall * 0.36, 0), Vector3(1.15, tall * 0.72, 1.05), 0.0, "sand")
	cover(x, y, h, Vector3(1.2, clampf(tall * 0.75, 0.9, 1.9), 1.1), 0.0)
	take(x, y, 0.9)


## Weathered granite, rounder and redder than the general builder's rocks.
func _rock(x: float, y: float, h: float, s: float, stop: bool) -> void:
	var m := geo(x, y)
	var n0 := m.v.size()
	super._rock(x, y, h, s, stop)
	for k in range(n0, m.v.size()):
		m.c[k] = Kit.C(Kit.ROCK, 0.475, 0.385, 0.315)


func _boulder(x: float, y: float, s: float) -> void:
	_rock(x, y, g.ground(x, y) + s * 0.12, s, true)
	if s > 2.0:                                                  # smaller ones round it
		for q in 3:
			var a := rng.randf() * TAU
			var e := Vector2(x + cos(a) * s * 0.75, y + sin(a) * s * 0.75)
			_rock(e.x, e.y, g.ground(e.x, e.y) + 0.05, rng.randf_range(0.5, 1.1), false)
	take(x, y, s * 0.7)


func _outside_fence(x: float, y: float) -> bool:
	var r: Array = plan["fence"]["rect"]
	return x < float(r[0]) - 5.0 or x > float(r[0]) + float(r[2]) + 5.0 or y < float(r[1]) - 4.0 or y > float(r[1]) + float(r[3]) + 4.0


## The country round it: acacias, bushes, mounds and boulders, thinner and simpler the further away.
func _wild() -> void:
	place = ""
	var river: Array = plan.get("river", [])
	var free := func(x: float, y: float, r: float) -> bool:
		if river and absf(x - Ground.along(river, y)) < 6.0 + r and y > -200.0 and y < 440.0:
			return false
		for t: Array in plan.get("tracks", []):
			for k in range(2, t.size()):
				if Geometry2D.get_closest_point_to_segment(Vector2(x, y), Vector2(t[k - 1][0], t[k - 1][1]), Vector2(t[k][0], t[k][1])).distance_to(Vector2(x, y)) < float(t[0]) * 0.5 + r + 0.6:
					return false
		return clear_of(x, y, r)
	var w := g.half.x * 2.0
	var d := g.half.y * 2.0
	for k in int(plan.get("wild", 300)):                          # trees
		var far := 40.0 + 560.0 * pow(float(k) / 300.0, 1.5)
		var x := rng.randf_range(-far, w + far)
		var y := rng.randf_range(-far, d + far)
		var on_map := x > 0.0 and x < w and y > 0.0 and y < d
		if not _outside_fence(x, y) or not free.call(x, y, 1.5):
			continue
		if on_map:
			if (x > 4.0 and x < 48.0 and y > 80.0 and y < 136.0) or (x > 58.0 and x < 82.0 and y > 60.0 and y < 150.0):
				continue                                        # the camp and the open strip keep what the plan gives them
			_acacia("acacia" if k % 3 else "acacia_tall", x, y)
		else:
			var out := maxf(maxf(-x, x - w), maxf(-y, y - d))
			_tree(("acacia" if k % 3 else "acacia_tall") if out < 130.0 else "acacia_far", x, y, g.ground(x, y) - 0.1, rng.randf_range(0.8, 1.5))
	for k in 260:                                                 # bushes and tufts
		var x := rng.randf_range(-70.0, w + 70.0)
		var y := rng.randf_range(-60.0, d + 60.0)
		if (_outside_fence(x, y) or k % 4 == 0) and free.call(x, y, 0.4) and g.region(x, y) == 0:
			_tree("scrub" if k % 3 == 0 else "tuft", x, y, g.ground(x, y) - 0.05, rng.randf_range(0.7, 1.4))
	for k in 34:
		var x := rng.randf_range(-60.0, w + 60.0)
		var y := rng.randf_range(-50.0, d + 50.0)
		if not _outside_fence(x, y) or not free.call(x, y, 1.6) or (x > 58.0 and x < 82.0) or (x > 4.0 and x < 48.0 and y > 80.0 and y < 136.0):
			continue
		if k % 3 == 0:
			_boulder(x, y, rng.randf_range(1.2, 3.0))
		else:
			_termites(x, y)


# ================================================================ the fuel tanks (nodes: the mission blows them up)
## A round tank with bands, a ladder and a rail. Two meshes: "Mesh" as it stands, "Wreck" burst open and black.
static func tank_node(k: int) -> Node3D:
	var root := Node3D.new()
	var r := 3.3
	var h := 5.4
	for broken in 2:
		var m := Kit.Geo.new()
		var col := Kit.C(Kit.METAL, 0.66, 0.62, 0.52) if broken == 0 else Kit.C(Kit.METAL, 0.075, 0.065, 0.055)
		m.tube(Vector3(0, -0.2, 0), Vector3(0, 0.25, 0), r + 0.35, r + 0.35, 30, Kit.C(Kit.CONCRETE, 0.56, 0.52, 0.44), false, true)
		if broken == 0:
			m.tube(Vector3(0, 0.25, 0), Vector3(0, h, 0), r, r, 36, col, false, false)
			m.tube(Vector3(0, h, 0), Vector3(0, h + 0.55, 0), r + 0.04, 0.3, 36, Kit.C(Kit.METAL, 0.58, 0.54, 0.45), false, true)
			m.tube(Vector3(0, 2.5, 0), Vector3(0, 3.35, 0), r + 0.012, r + 0.012, 36, Kit.C(Kit.METAL, 0.46, 0.10, 0.06), false, false)
			for q in 4:
				m.tube(Vector3(0, 0.3 + q * 1.68, 0), Vector3(0, 0.38 + q * 1.68, 0), r + 0.045, r + 0.045, 36, STEEL, false, true)
			for q in 24:                                      # the rail on top
				var a := q * TAU / 24.0
				var a1 := (q + 1) * TAU / 24.0
				var p := Vector3(cos(a), 0, sin(a)) * (r - 0.1) + Vector3(0, h, 0)
				var p1 := Vector3(cos(a1), 0, sin(a1)) * (r - 0.1) + Vector3(0, h, 0)
				m.tube(p, p + Vector3(0, 0.95, 0), 0.018, 0.018, 4, YELLOW)
				m.tube(p + Vector3(0, 0.95, 0), p1 + Vector3(0, 0.95, 0), 0.02, 0.02, 4, YELLOW)
			var la := 0.9 + k * 1.3                              # the ladder, in its cage
			var o := Vector3(cos(la), 0, sin(la))
			var side := Vector3(-sin(la), 0, cos(la))
			for s: float in [-0.24, 0.24]:
				m.tube(o * (r + 0.18) + side * s + Vector3(0, 0.6, 0), o * (r + 0.18) + side * s + Vector3(0, h + 0.95, 0), 0.022, 0.022, 5, YELLOW)
			for q in 17:
				m.tube(o * (r + 0.18) - side * 0.24 + Vector3(0, 0.75 + q * 0.31, 0), o * (r + 0.18) + side * 0.24 + Vector3(0, 0.75 + q * 0.31, 0), 0.015, 0.015, 4, YELLOW)
			m.tube(Vector3(0, 0.7, r), Vector3(0, 0.7, r + 0.5), 0.12, 0.12, 9, STEEL, true, true)
			m.tube(Vector3(0, 0.7, r + 0.36), Vector3(0, 0.7, r + 0.42), 0.24, 0.24, 14, RED, true, true)
		else:
			var g_ := RandomNumberGenerator.new()
			g_.seed = 31 + k
			var n := 44
			var tops := []                                       # the wall that's left: split down to the ground on one side, peeled outwards
			for q in n:
				var a := q * TAU / n
				tops.append([maxf(0.35, 2.5 + 1.5 * sin(a + k * 2.1) + 0.7 * sin(a * 3.0 + k) + g_.randf_range(-0.35, 0.35)), maxf(0.0, 0.35 + 0.75 * sin(a * 2.0 + k * 1.3)) + g_.randf_range(0.0, 0.16)])
			for q in n:
				var a := q * TAU / n
				var a1 := (q + 1) * TAU / n
				var o := Vector3(cos(a), 0, sin(a))
				var o1 := Vector3(cos(a1), 0, sin(a1))
				var t: Array = tops[q]
				var t1: Array = tops[(q + 1) % n]
				for s: float in [1.0, -1.0]:
					m.face(o * r + Vector3(0, 0.2, 0), o1 * r + Vector3(0, 0.2, 0), o1 * (r + float(t1[1]) * 0.3) + Vector3(0, float(t1[0]) * 0.6, 0), o * (r + float(t[1]) * 0.3) + Vector3(0, float(t[0]) * 0.6, 0), col, o * s)
					m.face(o * (r + float(t[1]) * 0.3) + Vector3(0, float(t[0]) * 0.6, 0), o1 * (r + float(t1[1]) * 0.3) + Vector3(0, float(t1[0]) * 0.6, 0), o1 * (r + float(t1[1])) + Vector3(0, t1[0], 0), o * (r + float(t[1])) + Vector3(0, t[0], 0), col, o * s)
			m.tube(Vector3(0, 0.25, 0), Vector3(0, 0.3, 0), r - 0.1, r - 0.1, 24, Kit.C(Kit.PLAIN, 0.03, 0.028, 0.026), false, true)
			for q in 7:
				var a := g_.randf() * TAU
				var p := Vector3(cos(a), 0, sin(a)) * g_.randf_range(0.5, r + 1.2)
				m.obox(Transform3D(Basis(Vector3(g_.randf(), g_.randf(), g_.randf()).normalized(), g_.randf() * TAU), p + Vector3(0, 0.5, 0)), Vector3(1.4, 0.05, 0.9), col)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh" if broken == 0 else "Wreck"
		mi.mesh = m.mesh(Kit.material())
		mi.visible = broken == 0
		root.add_child(mi)
	var body := tank_solid()
	Kit.bodies(body, root, 1, {})
	return root


## Its solid shape, about its own middle.
static func tank_solid() -> Kit.Sol:
	var s := Kit.Sol.new()
	for q in 4:
		s.cbox(Vector3(0, 2.7, 0), Vector3(6.6, 5.6, 2.76), q * PI * 0.25, "metal")
	return s
