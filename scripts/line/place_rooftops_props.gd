extends "res://scripts/line/site_props.gd"
## What only the Rooftops city has: a yellow tram on its rails, the tram stop, a kiosk, barricades of furniture, the wire,
## washing across the alleys, the ends of the streets, and the rest of the city on the hills around (you only look at it).

const TRAM_Y := 94.2
const RED_WHITE := Color(0.56, 0.06, 0.05, 8 / 255.0)          # Kit.STRIPES
const GREEN_IRON := Color(0.05, 0.17, 0.12, 7 / 255.0)
const WALLS := [Color(0.80, 0.77, 0.70), Color(0.78, 0.60, 0.34), Color(0.74, 0.50, 0.42), Color(0.60, 0.68, 0.72), Color(0.82, 0.80, 0.75), Color(0.70, 0.60, 0.50), Color(0.80, 0.70, 0.48), Color(0.62, 0.70, 0.60)]


func parts() -> Array:
	return [_wire, sandbag_walls, low_walls, blocks, roof_ways, _rails, things, _street_ends, _alleys, _quay, _river, _city, edges]


func thing(kind: String, x: float, y: float, yaw: float) -> void:
	match kind:
		"tram": _tram(x, y)
		"kiosk": _kiosk(x, y)
		"shelter": _shelter(x, y)
		"barricade": _barricade(x, y, yaw)
		"crane": _crane(x, y)
		"parasol": _parasol(x, y)
		_: super.thing(kind, x, y, yaw)


# ---------------------------------------------------------------- the wire
## From the last roof down to the viewpoint, with a post at each end. The mission does the sliding.
func _wire() -> void:
	var w: Array = plan["spots"]["wire"]
	var a := W(w[0][0], w[0][1], w[0][2])
	var b := W(w[1][0], w[1][1], w[1][2])
	var along := (b - a).normalized()
	var flat := Vector3(along.x, 0, along.z).normalized()
	var m := geo(w[0][0], w[0][1])
	var steel := Kit.C(Kit.METAL, 0.13, 0.13, 0.14)
	var pa := a - along * 1.9                                   # it starts a little behind where you take hold of it
	var pb := b + along * 1.5
	m.tube(pa, a.lerp(b, 0.5), 0.022, 0.022, 5, steel)
	geo(w[1][0], w[1][1]).tube(a.lerp(b, 0.5), pb, 0.022, 0.022, 5, steel)
	var side := flat.cross(Vector3.UP)
	for s: float in [-1.0, 1.0]:                                # an A-frame on the roof
		m.tube(pa + side * s * 0.75 - Vector3(0, pa.y - (a.y - 2.2), 0), pa + Vector3(0, 0.12, 0), 0.06, 0.05, 7, OAK, false, true)
	m.obox(Transform3D(Basis(side, Vector3.UP, side.cross(Vector3.UP)), pa - Vector3(0, 1.3, 0)), Vector3(0.95, 0.09, 0.09), OAK)
	m.tube(pa + Vector3(0, 0.1, 0), pa - flat * 1.6 - Vector3(0, pa.y - (a.y - 2.2) - 0.05, 0), 0.02, 0.02, 4, steel)
	var foot := g.ground(g.px(pb.x), g.py(pb.z))                # and a post in the square, with straw to land on
	var n := geo(w[1][0], w[1][1])
	n.tube(Vector3(pb.x, foot, pb.z), pb + Vector3(0, 0.25, 0), 0.11, 0.09, 10, OAK, false, true)
	n.tube(Vector3(pb.x, foot, pb.z), Vector3(pb.x, foot + 0.3, pb.z), 0.26, 0.2, 10, Kit.C(Kit.CONCRETE, 0.60, 0.56, 0.50), false, true)
	sol.cbox(Vector3(pb.x, foot + 1.2, pb.z), Vector3(0.24, 2.4, 0.24), 0.0, "wood")
	take(g.px(pb.x), g.py(pb.z), 0.4)
	for q in 9:
		var p := b.lerp(a, q * 0.045)
		take(g.px(p.x), g.py(p.z), 1.0)


# ---------------------------------------------------------------- the tram
func _rails() -> void:
	var steel := Kit.C(Kit.METAL, 0.34, 0.34, 0.34)
	var x := -70.0
	while x < 290.0:
		for s: float in [-0.72, 0.72]:
			bx(x, TRAM_Y + s - 0.035, 15.48, x + 60.0, TRAM_Y + s + 0.035, 15.515, steel, "", 1)
			var gr := TRAM_Y + s - signf(s) * 0.06             # the groove beside it
			bx(x, gr - 0.025, 15.48, x + 60.0, gr + 0.025, 15.504, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.05), "", 1)
		# the wire the tram runs on, hung between the houses
		geo(x + 30.0, TRAM_Y).tube(W(x, TRAM_Y, 21.1), W(x + 60.0, TRAM_Y, 21.1), 0.012, 0.012, 4, IRON)
		x += 60.0
	for e: Array in [[88.0, 87.5, 98.0], [112.0, 87.5, 98.0], [133.5, 87.5, 98.0]]:
		geo(e[0], TRAM_Y).tube(W(e[0], e[1], 21.6), W(e[0], TRAM_Y, 21.12), 0.01, 0.01, 4, IRON)
		geo(e[0], TRAM_Y).tube(W(e[0], e[2], 21.6), W(e[0], TRAM_Y, 21.12), 0.01, 0.01, 4, IRON)


## An old yellow tram: open platforms at both ends, benches along the sides. You can walk through it.
func _tram(x: float, y: float) -> void:
	var c := W(x, y, 15.5)
	var m := geo(x, y)
	var n := geo(x, y, true)
	var yellow := Kit.C(Kit.METAL, 0.80, 0.52, 0.04)
	var cream := Kit.C(Kit.METAL, 0.80, 0.75, 0.62)
	var dark := Kit.C(Kit.METAL, 0.09, 0.09, 0.095)
	var wood := Kit.C(Kit.BOARDS, 0.40, 0.27, 0.16)
	var L := 4.7                                                # half its length, half its width
	var B := 1.14
	var fl := 0.42
	var box := func(x0: float, y0: float, h0: float, x1: float, y1: float, h1: float, col: Color, surf: String = "", skip: int = 0) -> void:
		m.box(c.x + x0, c.y + h0, c.z - y1, c.x + x1, c.y + h1, c.z - y0, col, skip)
		if surf != "":
			sol.box(c.x + x0, c.y + h0, c.z - y1, c.x + x1, c.y + h1, c.z - y0, surf)
	box.call(-L + 0.5, -0.92, 0.16, L - 0.5, 0.92, fl - 0.06, dark)
	box.call(-L, -B, fl - 0.08, L, B, fl, wood, "wood")
	for sx: float in [-1.0, 1.0]:                               # wheels, bumpers, lamps, the curved fronts
		for sy: float in [-0.72, 0.72]:
			for q: float in [1.1, 2.1]:
				m.tube(c + Vector3(sx * q, 0.30, -sy - 0.06), c + Vector3(sx * q, 0.30, -sy + 0.06), 0.30, 0.30, 16, dark, true, true)
		box.call(minf(sx * L, sx * (L + 0.16)), -0.9, 0.26, maxf(sx * L, sx * (L + 0.16)), 0.9, 0.42, dark)
		for e: Array in [[-B, -0.62, 0.14], [-0.62, 0.62, 0.0], [0.62, B, 0.14]]:      # three flat pieces make a round nose
			var x0 := sx * (L - float(e[2]) - 0.07)
			var x1 := sx * (L - float(e[2]))
			box.call(minf(x0, x1), e[0], fl, maxf(x0, x1), e[1], fl + 0.78, yellow, "metal")
			box.call(minf(x0, x1), e[0], fl + 0.78, maxf(x0, x1), e[1], fl + 0.86, cream)
			for yy: float in [e[0], float(e[1]) - 0.06]:
				box.call(minf(x0, x1), yy, fl + 0.86, maxf(x0, x1), yy + 0.06, 2.28, cream)
			box.call(minf(x0, x1), e[0], 2.20, maxf(x0, x1), e[1], 2.56, cream)
		m.tube(c + Vector3(sx * L, 0.92, 0), c + Vector3(sx * (L + 0.11), 0.92, 0), 0.15, 0.17, 14, dark, false, false)
		m.tube(c + Vector3(sx * (L + 0.07), 0.92, 0), c + Vector3(sx * (L + 0.09), 0.92, 0), 0.14, 0.14, 14, Kit.C(Kit.PLAIN, 0.86, 0.84, 0.74), true, true)
		box.call(minf(sx * 3.05, sx * 3.11), -B + 0.07, fl, maxf(sx * 3.05, sx * 3.11), -0.62, 2.3, cream, "metal")      # between the platform and the car
		box.call(minf(sx * 3.05, sx * 3.11), 0.62, fl, maxf(sx * 3.05, sx * 3.11), B - 0.07, 2.3, cream, "metal")
		m.tube(c + Vector3(sx * (L - 0.42), fl, -0.30), c + Vector3(sx * (L - 0.42), fl + 0.95, -0.30), 0.10, 0.08, 10, dark, false, true)      # the driver's handle
		m.obox(Transform3D(Basis(Vector3.UP, 0.5), c + Vector3(sx * (L - 0.42), fl + 1.0, -0.30)), Vector3(0.34, 0.035, 0.04), Kit.C(Kit.METAL, 0.62, 0.48, 0.20))
	for sy: float in [-1.0, 1.0]:                               # the long sides, between the platforms
		var y0 := minf(sy * B, sy * (B - 0.07))
		var y1 := maxf(sy * B, sy * (B - 0.07))
		box.call(-3.08, y0, fl, 3.08, y1, fl + 0.62, yellow, "metal")
		box.call(-3.08, y0 - 0.012, fl + 0.62, 3.08, y1 + 0.012, fl + 0.72, cream, "metal")
		for q in 7:
			var px_ := -3.08 + q * 1.0167
			box.call(px_, y0, fl + 0.72, px_ + 0.07, y1, 2.28, cream)
		box.call(-L + 0.1, y0, 2.20, L - 0.1, y1, 2.56, cream, "metal")
		box.call(-3.0, minf(sy * (B - 0.07), sy * (B - 0.5)), fl + 0.36, 3.0, maxf(sy * (B - 0.07), sy * (B - 0.5)), fl + 0.42, wood)      # benches
		box.call(-3.0, minf(sy * (B - 0.44), sy * (B - 0.5)), fl, 3.0, maxf(sy * (B - 0.44), sy * (B - 0.5)), fl + 0.36, Kit.C(Kit.BOARDS, 0.28, 0.19, 0.11))
		sol.box(c.x - 3.0, c.y + fl, c.z - maxf(sy * (B - 0.07), sy * (B - 0.5)), c.x + 3.0, c.y + fl + 0.42, c.z - minf(sy * (B - 0.07), sy * (B - 0.5)), "wood")
		for q in 9:                                             # straps to hold on to
			n.box(c.x - 2.7 + q * 0.675, c.y + 1.92, c.z + sy * 0.42 - 0.012, c.x - 2.67 + q * 0.675, c.y + 2.24, c.z + sy * 0.42 + 0.012, dark, 3)
		for sx: float in [-1.0, 1.0]:                           # a step up at each corner
			var a0 := sx * 3.2
			var a1 := sx * (L - 0.24)
			box.call(minf(a0, a1), minf(sy * B, sy * (B + 0.30)), 0.17, maxf(a0, a1), maxf(sy * B, sy * (B + 0.30)), 0.22, dark)
			var pts := PackedVector3Array()
			for xx: float in [a0, a1]:
				pts.append(c + Vector3(xx, 0.0, -sy * (B + 0.72)))
				pts.append(c + Vector3(xx, fl, -sy * B))
				pts.append(c + Vector3(xx, 0.0, -sy * B))
			sol.hull(pts, "wood")
			m.tube(c + Vector3(sx * 3.14, fl + 0.1, -sy * (B - 0.02)), c + Vector3(sx * 3.14, 2.2, -sy * (B - 0.02)), 0.018, 0.018, 6, Kit.C(Kit.METAL, 0.62, 0.48, 0.20))
	# the roof: a low rounded one with a raised middle
	box.call(-L - 0.02, -B - 0.06, 2.56, L + 0.02, B + 0.06, 2.66, cream, "metal")
	box.call(-L + 0.25, -0.86, 2.66, L - 0.25, 0.86, 2.76, Kit.C(Kit.METAL, 0.50, 0.49, 0.45))
	box.call(-2.9, -0.50, 2.76, 2.9, 0.50, 3.0, cream)
	box.call(-3.0, -0.58, 3.0, 3.0, 0.58, 3.05, Kit.C(Kit.METAL, 0.50, 0.49, 0.45))
	m.tube(c + Vector3(0.4, 3.05, 0), c + Vector3(-2.6, 5.57, 0), 0.03, 0.02, 6, dark)       # its arm up to the wire
	m.box(c.x + 0.1, c.y + 3.05, c.z - 0.2, c.x + 0.7, c.y + 3.2, c.z + 0.2, dark)
	for sy: float in [-1.0, 1.0]:
		cover_boxes.append([c + Vector3(0, 0, -sy * (B - 0.03)), Vector3(6.1, 1.1, 0.12), 0.0, place])
	for q in 6:
		take(x - L + 0.8 + q * 1.6, y, 1.5)


# ---------------------------------------------------------------- the stop, the kiosk
func _shelter(x: float, y: float) -> void:
	var h := g.ground(x, y)
	var c := W(x, y, h)
	var m := geo(x, y)
	for q in 4:
		for s: float in [-0.7, 0.7]:
			var p := c + Vector3(-2.85 + q * 1.9, 0, s)
			m.tube(p, p + Vector3(0, 0.35, 0), 0.10, 0.07, 8, GREEN_IRON, false, true)
			m.tube(p + Vector3(0, 0.35, 0), p + Vector3(0, 2.5, 0), 0.045, 0.045, 8, GREEN_IRON, false, true)
			sol.cbox(p + Vector3(0, 1.25, 0), Vector3(0.12, 2.5, 0.12), 0.0, "metal")
	var roof := Kit.C(Kit.METAL, 0.09, 0.24, 0.17)
	for s: float in [-1.0, 1.0]:
		var a := c + Vector3(-3.3, 2.78, 0)
		var b := c + Vector3(3.3, 2.78, 0)
		var e := Vector3(0, -0.30, s * 1.2)
		m.face(a, b, b + e, a + e, roof, Vector3(0, 1, s * 0.2))
		m.day = Vector2(0.7, 0)
		m.face(a, b, b + e, a + e, Kit.C(Kit.BOARDS, 0.42, 0.36, 0.27), Vector3(0, -1, 0))
		m.day = Vector2(1, 0)
		m.box(c.x - 3.3, c.y + 2.36, c.z + s * 1.2 - 0.02, c.x + 3.3, c.y + 2.50, c.z + s * 1.2 + 0.02, GREEN_IRON)
	sol.cbox(c + Vector3(0, 2.62, 0), Vector3(6.6, 0.2, 2.4), 0.0, "metal")
	# a bench along the back, a low iron panel behind it
	m.box(c.x - 2.7, c.y + 0.42, c.z - 0.68, c.x + 2.7, c.y + 0.48, c.z - 0.26, Kit.C(Kit.BOARDS, 0.46, 0.30, 0.17))
	for q in 4:
		m.box(c.x - 2.5 + q * 1.62, c.y, c.z - 0.62, c.x - 2.42 + q * 1.62, c.y + 0.42, c.z - 0.30, GREEN_IRON)
	m.box(c.x - 2.85, c.y + 0.12, c.z - 0.74, c.x + 2.85, c.y + 1.02, c.z - 0.68, GREEN_IRON)
	sol.cbox(c + Vector3(0, 0.51, -0.6), Vector3(5.7, 1.02, 0.3), 0.0, "metal")
	cover_boxes.append([c + Vector3(0, 0, -0.6), Vector3(5.7, 1.02, 0.3), 0.0, place])
	# a round blank sign on a pole: people know where the tram stops
	var p := c + Vector3(3.9, 0, 0.9)
	m.tube(p, p + Vector3(0, 2.9, 0), 0.035, 0.035, 8, Kit.C(Kit.METAL, 0.60, 0.60, 0.58))
	m.tube(p + Vector3(0, 2.6, 0.03), p + Vector3(0, 2.6, 0.06), 0.27, 0.27, 20, Kit.C(Kit.PLAIN, 0.80, 0.55, 0.06), true, true)
	m.tube(p + Vector3(0, 2.6, 0.06), p + Vector3(0, 2.6, 0.075), 0.17, 0.17, 20, Kit.C(Kit.PLAIN, 0.05, 0.10, 0.16), false, true)
	for q in 4:
		take(x - 2.4 + q * 1.6, y, 1.2)


## An eight-sided kiosk with a little dome: drinks and newspapers.
func _kiosk(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var paint := Kit.C(Kit.PAINT, 0.06, 0.22, 0.15)
	var r := 1.55
	for q in 8:
		var a0 := (q + 0.5) * TAU / 8.0
		var a1 := (q + 1.5) * TAU / 8.0
		var am := (a0 + a1) * 0.5
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var out := Vector3(cos(am), 0, sin(am))
		var up := Vector3.UP
		m.face(c + p0, c + p1, c + p1 + up * 1.02, c + p0 + up * 1.02, paint, out)
		m.face(c + p0 * 1.07 + up * 1.02, c + p1 * 1.07 + up * 1.02, c + p1 * 1.07 + up * 1.09, c + p0 * 1.07 + up * 1.09, Kit.C(Kit.CONCRETE, 0.72, 0.69, 0.62), out)
		m.tri(c + p0 * 1.07 + up * 1.09, c + p1 * 1.07 + up * 1.09, c + up * 1.09, Vector3.UP, Kit.C(Kit.CONCRETE, 0.72, 0.69, 0.62))
		m.tube(c + p0 * 0.97 + up * 1.05, c + p0 * 0.97 + up * 2.45, 0.05, 0.05, 7, GREEN_IRON)
		m.face(c + p0 + up * 2.10, c + p1 + up * 2.10, c + p1 + up * 2.45, c + p0 + up * 2.45, paint, out)      # a carved board under the roof
		var e0 := p0 * 1.28
		var e1 := p1 * 1.28
		m.face(c + e0 + up * 2.42, c + e1 + up * 2.42, c + p1 * 0.62 + up * 2.86, c + p0 * 0.62 + up * 2.86, Kit.C(Kit.METAL, 0.11, 0.30, 0.22), out + up)
		m.day = Vector2(0.6, 0)
		m.face(c + e0 + up * 2.42, c + e1 + up * 2.42, c + up * 2.46, c + up * 2.46, Kit.C(Kit.BOARDS, 0.46, 0.38, 0.28), -up)
		m.day = Vector2(1, 0)
	m.dome(c + Vector3(0, 2.84, 0), Vector3(0.98, 0.74, 0.98), 16, 6, Kit.C(Kit.METAL, 0.11, 0.30, 0.22))
	m.tube(c + Vector3(0, 3.55, 0), c + Vector3(0, 3.95, 0), 0.06, 0.02, 8, Kit.C(Kit.METAL, 0.62, 0.48, 0.20))
	m.box(c.x - 0.42, c.y + 1.09, c.z - 0.42, c.x + 0.42, c.y + 2.05, c.z + 0.42, Kit.C(Kit.GOODS, 0.5, 0.5, 0.5))
	for q in 4:
		sol.cbox(c + Vector3(0, 0.54, 0), Vector3(3.0, 1.08, 1.24), q * PI * 0.25, "wood")
	sol.cbox(c + Vector3(0, 1.6, 0), Vector3(0.84, 1.0, 0.84), 0.0, "wood")
	sol.cbox(c + Vector3(0, 2.8, 0), Vector3(2.9, 0.7, 2.9), 0.0, "metal")
	cover_boxes.append([c, Vector3(2.95, 1.05, 2.95), 0.0, place])
	take(x, y, 1.6)


## A table under a striped parasol.
func _parasol(x: float, y: float) -> void:
	if not clear_of(x, y, 0.8):
		return
	_cafe_table(x, y)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c, c + Vector3(0, 2.6, 0), 0.03, 0.025, 6, OAK, false, true)
	var col := Kit.CK(Kit.STRIPES, [Color(0.46, 0.09, 0.08), Color(0.08, 0.26, 0.42), Color(0.10, 0.32, 0.18)][rng.randi() % 3])
	for q in 8:
		var a0 := q * TAU / 8.0
		var a1 := (q + 1) * TAU / 8.0
		var p0 := c + Vector3(cos(a0) * 1.35, 2.12, sin(a0) * 1.35)
		var p1 := c + Vector3(cos(a1) * 1.35, 2.12, sin(a1) * 1.35)
		var top := c + Vector3(0, 2.62, 0)
		var out := (p0 + p1) * 0.5 - c
		m.tri(p0, p1, top, (p1 - p0).cross(top - p0).normalized() * (1.0 if (p1 - p0).cross(top - p0).y > 0.0 else -1.0), col)
		m.day = Vector2(0.6, 0)
		m.tri(p0, p1, top, (p1 - p0).cross(top - p0).normalized() * (-1.0 if (p1 - p0).cross(top - p0).y > 0.0 else 1.0), col)
		m.day = Vector2(1, 0)
		m.face(p0, p1, p1 - Vector3(0, 0.16, 0), p0 - Vector3(0, 0.16, 0), col, Vector3(out.x, 0, out.z))


## The quay's old crane: four legs people can walk between, a cabin, an arm over the water with a crate on the hook.
func _crane(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var paint := Kit.C(Kit.METAL, 0.14, 0.25, 0.30)
	var dark := Kit.C(Kit.METAL, 0.10, 0.10, 0.11)
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.tube(c + Vector3(e.x * 2.1, 0.35, e.y * 2.1), c + Vector3(e.x * 1.0, 6.2, e.y * 1.0), 0.15, 0.13, 8, paint)
		m.box(c.x + e.x * 2.1 - 0.35, c.y, c.z + e.y * 2.1 - 0.55, c.x + e.x * 2.1 + 0.35, c.y + 0.75, c.z + e.y * 2.1 + 0.55, dark, 1)
		sol.cbox(c + Vector3(e.x * 2.1, 0.6, e.y * 2.1), Vector3(0.7, 1.2, 1.1), 0.0, "metal")
		cover_boxes.append([c + Vector3(e.x * 2.1, 0, e.y * 2.1), Vector3(0.75, 1.2, 1.15), 0.0, place])
		take(x + e.x * 2.1, y - e.y * 2.1, 0.7)
	for k in 3:                                                 # braces
		var h0 := 1.5 + k * 1.5
		var r0 := lerpf(2.1, 1.0, (h0 - 0.35) / 5.85)
		var r1 := lerpf(2.1, 1.0, (h0 + 1.15) / 5.85)
		for q in 4:
			var a := Basis(Vector3.UP, q * PI * 0.5)
			if k > 0:
				m.tube(c + a * Vector3(-r0, h0, r0), c + a * Vector3(r1, h0 + 1.5, r1), 0.045, 0.045, 5, paint)
			m.tube(c + a * Vector3(-r1, h0 + 1.5, r1), c + a * Vector3(r1, h0 + 1.5, r1), 0.06, 0.06, 5, paint)
	m.box(c.x - 1.5, c.y + 6.1, c.z - 1.5, c.x + 1.5, c.y + 6.35, c.z + 1.5, dark)
	m.box(c.x - 1.2, c.y + 6.35, c.z - 1.6, c.x + 1.2, c.y + 8.5, c.z + 1.0, paint)
	m.box(c.x - 1.22, c.y + 7.3, c.z - 0.3, c.x + 1.22, c.y + 8.1, c.z + 1.02, Kit.C(Kit.PLAIN, 0.07, 0.10, 0.12))
	m.box(c.x - 1.35, c.y + 8.5, c.z - 1.75, c.x + 1.35, c.y + 8.65, c.z + 1.15, dark)
	m.box(c.x - 0.9, c.y + 6.5, c.z - 2.9, c.x + 0.9, c.y + 7.7, c.z - 1.6, Kit.C(Kit.CONCRETE, 0.45, 0.43, 0.40))
	var tip := c + Vector3(0, 13.2, 10.5)
	for s: float in [-0.45, 0.45]:
		m.tube(c + Vector3(s, 7.2, 1.0), tip + Vector3(s * 0.35, 0, 0), 0.07, 0.05, 6, paint)
		m.tube(c + Vector3(s, 8.3, 1.0), tip + Vector3(s * 0.35, 0.35, 0), 0.05, 0.04, 6, paint)
	for q in 11:
		var t0 := (q + 0.2) / 11.0
		var t1 := (q + 1.0) / 11.0
		var lo := (c + Vector3(-0.45, 7.2, 1.0)).lerp(tip, t0)
		var hi := (c + Vector3(0.45, 8.3, 1.0)).lerp(tip + Vector3(0, 0.35, 0), t1)
		m.tube(lo, hi, 0.03, 0.03, 4, paint)
	m.tube(c + Vector3(0, 10.6, -1.2), tip + Vector3(0, 0.3, 0), 0.02, 0.02, 4, dark)
	m.tube(c + Vector3(0, 8.6, -1.0), c + Vector3(0, 10.7, -1.2), 0.08, 0.06, 6, paint)
	m.tube(tip, tip - Vector3(0, 6.4, 0), 0.018, 0.018, 4, dark)
	_crate(m, Transform3D(Basis(Vector3.UP, 0.4), tip - Vector3(0, 7.6, 0)), 1.3, PINE)
	for q in 4:
		var a := q * PI * 0.5 + 0.4 + PI * 0.25
		m.tube(tip - Vector3(0, 6.3, 0), tip + Vector3(cos(a) * 0.85, -6.95, sin(a) * 0.85), 0.012, 0.012, 4, dark)


# ---------------------------------------------------------------- barricades
## Whatever people had in the house, thrown together across the street: 3.4 m long, chest high.
func _barricade(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.7)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var n := geo(x, y, true)
	var bs := Basis(Vector3.UP, yaw + rng.randf_range(-0.06, 0.06))
	var at := func(px_: float, h: float, pz: float) -> Vector3:
		return c + bs * Vector3(px_, h, pz)
	var tilt := func(ax: Vector3, a: float) -> Basis:
		return bs * Basis(ax, a)
	var kind := rng.randi() % 3
	# a wardrobe on its back, a table on its side, a mattress, chairs on top
	m.obox(Transform3D(tilt.call(Vector3.UP, 0.05), at.call(-1.0, 0.36, 0.0)), Vector3(1.35, 0.72, 0.95), OAK, 1)
	m.obox(Transform3D(tilt.call(Vector3.UP, 0.05), at.call(-1.0, 0.74, 0.0)), Vector3(1.28, 0.05, 0.88), Rooms.DARKOAK, 1)
	m.obox(Transform3D(tilt.call(Vector3(1, 0, 0), 0.12), at.call(0.45, 0.52, 0.38)), Vector3(1.45, 1.02, 0.07), PINE, 0)
	for q in 2:
		m.obox(Transform3D(tilt.call(Vector3(1, 0, 0), 0.12), at.call(-0.12 + q * 1.15, 0.55, 0.02)), Vector3(0.07, 0.07, 0.72), OAK)
	m.obox(Transform3D(tilt.call(Vector3(0, 0, 1), -0.10), at.call(0.55, 0.34, -0.22)), Vector3(1.3, 0.62, 0.55), PINE if kind else OAK, 1)
	m.obox(Transform3D(tilt.call(Vector3(0, 0, 1), 0.07), at.call(-0.75, 0.90, 0.05)), Vector3(1.7, 0.24, 0.85), Kit.CK(Kit.STRIPES, [Color(0.18, 0.30, 0.46), Color(0.42, 0.16, 0.14), Color(0.28, 0.36, 0.26)][kind]), 0)
	for q in 2:
		var s := Transform3D(tilt.call(Vector3(0.3, 0.2, 1).normalized(), 1.1 + q * 1.4), at.call(0.35 + q * 0.75, 1.02 - q * 0.10, -0.1 + q * 0.2))
		m.obox(s, Vector3(0.42, 0.045, 0.42), PINE)
		m.obox(s * Transform3D(Basis(), Vector3(0, 0.24, -0.2)), Vector3(0.42, 0.44, 0.035), PINE)
		for e in 4:
			n.obox(s * Transform3D(Basis(), Vector3(-0.17 + (e % 2) * 0.34, -0.21, -0.17 + (e / 2) * 0.34)), Vector3(0.035, 0.40, 0.035), OAK)
	var p: Vector3 = at.call(1.42, 0.0, 0.05)                      # a barrel at the end, tyres at the other
	m.tube(p, p + Vector3(0, 0.45, 0), 0.26, 0.32, 12, OAK, false, false)
	m.tube(p + Vector3(0, 0.45, 0), p + Vector3(0, 0.90, 0), 0.32, 0.26, 12, OAK, false, true)
	for q in 3:
		var t: Vector3 = at.call(-1.78, q * 0.21, 0.1 + 0.05 * q)
		m.tube(t, t + Vector3(0, 0.20, 0), 0.33, 0.33, 14, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.05), false, true)
	Rooms.bag(m, Transform3D(tilt.call(Vector3.UP, 0.3), at.call(1.0, 0.86, -0.15)), Vector3(0.62, 0.28, 0.42), Kit.C(Kit.BURLAP, 0.56, 0.50, 0.38))
	sol.cbox(c + Vector3(0, 0.50, 0), Vector3(3.5, 1.02, 0.98), yaw, "wood")
	cover_boxes.append([c, Vector3(3.5, 1.02, 0.98), yaw, place])


## Where the streets leave the part of the city you can walk in: trestles with red and white boards, and a gap for lorries.
func _street_ends() -> void:
	for e: Array in [[50.0, 89.4, 95.8, 91.0], [182.0, 89.4, 95.8, 91.0], [50.0, 52.0, 57.0, -1.0], [182.0, 52.0, 57.0, -1.0], [50.0, 126.8, 133.6, -1.0], [182.0, 126.8, 133.6, -1.0], [50.0, 162.8, 168.2, -1.0], [182.0, 162.8, 168.2, -1.0],
			[50.0, 71.3, 75.2, -1.0], [182.0, 71.3, 75.2, -1.0], [50.0, 110.3, 114.2, -1.0], [182.0, 110.3, 114.2, -1.0], [50.0, 146.3, 150.2, -1.0], [182.0, 146.3, 150.2, -1.0], [50.0, 23.5, 35.0, -1.0], [182.0, 23.5, 35.0, -1.0], [50.0, 14.8, 16.6, -1.0], [182.0, 14.8, 16.6, -1.0]]:
		var y := float(e[1]) + 0.95
		while y < float(e[2]) - 0.5:
			if float(e[3]) < 0.0 or absf(y - float(e[3])) > 2.5:
				var x: float = float(e[0]) + (-0.7 if float(e[0]) < 100.0 else 0.7)
				var h := g.ground(x, y)
				for hh: float in [0.55, 0.92]:
					bx(x - 0.03, y - 0.9, h + hh, x + 0.03, y + 0.9, h + hh + 0.2, RED_WHITE)
				for s: float in [-0.7, 0.7]:
					for t: float in [-0.28, 0.28]:
						geo(x, y).tube(W(x + t, y + s, h), W(x, y + s, h + 1.12), 0.03, 0.03, 5, PINE, false, true)
			y += 1.95


# ---------------------------------------------------------------- washing, plants and lamps in the alleys
func _alleys() -> void:
	for a: Array in [[71.0, 75.5], [110.0, 114.5], [146.0, 150.5]]:
		var x := 53.0
		while x < 180.0:
			x += rng.randf_range(3.4, 7.0)
			var south := 0.0
			var north := 0.0
			for k in g.houses.size():
				var h: Array = g.houses[k]
				if x > float(h[0]) + 0.8 and x < float(h[2]) - 0.8:
					if absf(float(h[3]) - float(a[0])) < 0.1:
						south = float(g.tops[k])
					if absf(float(h[1]) - float(a[1])) < 0.1:
						north = float(g.tops[k])
			var h0 := g.ground(x, (float(a[0]) + float(a[1])) * 0.5)
			var top := minf(south, north) - 1.4
			var hh := h0 + 5.2 + 3.1 * (rng.randi() % 3)
			if hh > top:
				continue
			if quality > 0:
				Rooms.laundry(geo(x, a[0], true), W(x, a[0], hh - 1.0), W(x, a[1], hh - 1.0), 1.0, vis, false)


# ---------------------------------------------------------------- the quay and the river
func _quay() -> void:
	place = "the quay"
	var x := 53.5
	while x < 181.0:                                            # bollards, a rope between some of them, ladders
		var c := W(x, 14.75, 2.0)
		var m := geo(x, 14.75)
		m.tube(c, c + Vector3(0, 0.42, 0), 0.17, 0.13, 10, Kit.C(Kit.METAL, 0.09, 0.09, 0.09), false, true)
		m.tube(c + Vector3(0, 0.42, 0), c + Vector3(0, 0.53, 0), 0.25, 0.22, 10, Kit.C(Kit.METAL, 0.09, 0.09, 0.09), true, true)
		if absf(x - 99.0) > 2.0:
			solid(x - 0.15, 14.6, 2.0, x + 0.15, 14.9, 2.53, "metal")
			take(x, 14.75, 0.3)
		if roundi(x) % 3 == 0:
			for q in 7:
				bx(x + 2.5, 13.90, 1.8 - q * 0.32, x + 3.0, 13.97, 1.86 - q * 0.32, IRON)
		x += 7.0
	bx(-70.0, 13.86, 1.72, 290.0, 14.3, 2.02, Kit.C(Kit.ASHLAR, 0.66, 0.62, 0.54))


func _river() -> void:
	for e: Array in [[40.0, -70.0, 0.6, 0], [150.0, -120.0, 2.4, 1], [230.0, -60.0, 1.1, 2], [-40.0, -150.0, 0.2, 1], [96.0, -190.0, 2.0, 0], [300.0, -170.0, 0.9, 2]]:
		var xf := Transform3D(Basis(Vector3.UP, e[2]), W(e[0], e[1], -0.3))
		var m := geo(e[0], e[1])
		Rooms.hull(m, xf, 7.5, 2.4, 1.1, Kit.CK(Kit.PAINT, [Color(0.80, 0.77, 0.70), Color(0.10, 0.28, 0.44), Color(0.55, 0.12, 0.09)][e[3]]), Kit.C(Kit.BOARDS, 0.44, 0.33, 0.21), Kit.C(Kit.PAINT, 0.70, 0.66, 0.58))
		m.tube(xf * Vector3(0, 0.4, -0.6), xf * Vector3(0, 9.4, -0.6), 0.07, 0.04, 6, OAK)
		for s: float in [1.0, -1.0]:
			m.tri(xf * Vector3(0.02 * s, 9.0, -0.5), xf * Vector3(0.02 * s, 1.5, -0.5), xf * Vector3(0.7, 1.7, 3.3), xf.basis * Vector3(s, 0, 0), Kit.C(Kit.CLOTH, 0.84, 0.82, 0.76))
			m.tri(xf * Vector3(0.02 * s, 8.2, -0.7), xf * Vector3(0.02 * s, 1.5, -0.8), xf * Vector3(0.4, 1.3, -3.5), xf.basis * Vector3(s, 0, 0), Kit.C(Kit.CLOTH, 0.80, 0.50, 0.30) if e[3] == 1 else Kit.C(Kit.CLOTH, 0.84, 0.82, 0.76))


## A motor launch: a wooden cabin boat. Its deck is level with the quay.
static func boat_node(k: int) -> Node3D:
	var root := Node3D.new()
	var m := Kit.Geo.new()
	var hull := Kit.CK(Kit.PAINT, [Color(0.80, 0.78, 0.72), Color(0.07, 0.20, 0.34)][k % 2])
	var rim := Kit.CK(Kit.PAINT, [Color(0.07, 0.20, 0.34), Color(0.78, 0.74, 0.64)][k % 2])
	Rooms.hull(m, Transform3D(Basis(), Vector3(0, -0.75, 0)), 9.4, 3.1, 1.9, hull, Kit.C(Kit.BOARDS, 0.44, 0.33, 0.21), rim)
	m.obox(Transform3D(Basis(), Vector3(0, 0.62, 0.5)), Vector3(2.7, 0.08, 6.6), DECK)
	m.obox(Transform3D(Basis(), Vector3(0, 1.45, -0.6)), Vector3(1.9, 1.6, 2.2), Kit.C(Kit.PAINT, 0.80, 0.77, 0.70), 1)
	m.obox(Transform3D(Basis(), Vector3(0, 1.75, -0.6)), Vector3(1.94, 0.55, 1.8), Kit.C(Kit.PLAIN, 0.06, 0.09, 0.11), 3 | 16 | 32)
	m.obox(Transform3D(Basis(), Vector3(0, 1.75, -0.6)), Vector3(1.55, 0.55, 2.24), Kit.C(Kit.PLAIN, 0.06, 0.09, 0.11), 3 | 4 | 8)
	m.obox(Transform3D(Basis(), Vector3(0, 2.31, -0.6)), Vector3(2.2, 0.10, 2.6), rim)
	m.tube(Vector3(0, 2.3, -0.9), Vector3(0, 4.4, -0.8), 0.05, 0.03, 7, OAK)
	for s: float in [-1.0, 1.0]:
		m.obox(Transform3D(Basis(), Vector3(s * 1.1, 0.95, 2.2)), Vector3(0.4, 0.55, 2.4), Kit.C(Kit.BOARDS, 0.50, 0.36, 0.22), 1)
		for q in 3:
			m.tube(Vector3(s * 1.52, 0.35, -1.0 + q * 1.5), Vector3(s * 1.72, 0.35, -1.0 + q * 1.5), 0.24, 0.24, 12, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.05), true, true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Kit.material())
	root.add_child(mi)
	var body := Kit.Sol.new()
	body.cbox(Vector3(0, 0.1, 0.3), Vector3(2.9, 1.1, 7.6), 0.0, "wood")
	body.cbox(Vector3(0, 1.45, -0.6), Vector3(1.9, 1.7, 2.2), 0.0, "wood")
	Kit.bodies(body, root, 1, {})
	return root


# ---------------------------------------------------------------- the rest of the city
## Closed houses in rows along the same streets, east and west of the part you can walk in, more of them up the hill behind
## and a few on the far bank. A wall, a painted-on window: a handful of triangles each.
func _city() -> void:
	var rows := [[36.0, 14.0], [59.0, 12.0], [75.5, 12.0], [98.0, 12.0], [114.5, 12.0], [134.0, 12.0], [150.5, 12.0], [168.5, 12.0]]
	for r: Array in rows:
		for side in 2:
			var x := 36.0 if side == 0 else 197.0
			var end := -190.0 if side == 0 else 400.0
			while (x > end) if side == 0 else (x < end):
				var w := rng.randf_range(8.0, 13.5)
				if side == 0:
					x -= w
				if rng.randf() < 0.94:
					var up := 2 if roundi(float(r[1])) == 12 and int(r[0]) in [75, 114, 150] else 0
					_far_house(x, r[0], w, r[1], 2 + up + rng.randi() % 3)
				if side == 1:
					x += w
				if rng.randf() < 0.14:                           # a lane between them
					x += -4.0 if side == 0 else 4.0
	var y := 192.0
	while y < 430.0:                                            # up the hill behind
		var x := -190.0 + rng.randf() * 8.0
		while x < 410.0:
			var w := rng.randf_range(8.0, 14.0)
			if rng.randf() < 0.80:
				_far_house(x, y + rng.randf_range(-1.0, 1.0), w, rng.randf_range(9.0, 12.0), 2 + rng.randi() % 4)
			x += w + (rng.randf_range(2.0, 7.0) if rng.randf() < 0.3 else 0.0)
		y += rng.randf_range(15.0, 19.0)
	for k in 170:                                               # the far bank
		var x := rng.randf_range(-420.0, 700.0)
		var yy := rng.randf_range(-520.0, -240.0)
		var hh := g.ground(x, yy)
		if hh > 1.5 and hh < 34.0:
			_far_house(x, yy, rng.randf_range(9.0, 18.0), rng.randf_range(9.0, 12.0), 1 + rng.randi() % 3)
	for k in 150:                                               # trees in the gardens of the far city
		var x := rng.randf_range(-180.0, 400.0)
		var yy := rng.randf_range(188.0, 420.0)
		_tree("cypress" if k % 3 == 0 else "olive", x, yy, g.ground(x, yy) - 0.2, rng.randf_range(1.0, 1.7))


func _far_house(x: float, y: float, w: float, d: float, floors: int) -> void:
	var c: Color = WALLS[rng.randi() % WALLS.size()] * rng.randf_range(0.92, 1.05)
	block(x, y, w, d, floors, "tile" if rng.randf() < 0.86 else "flat", Color(c.r, c.g, c.b), false)
