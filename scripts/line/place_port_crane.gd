extends RefCounted
## The two giant quay cranes of the container port: 55 m high, their arms over the ship. One leg is a stair tower: ten flights
## up to a cabin 28 m over the quay with a lever in it. What hangs from them is a node of its own (place_port.gd): it falls.
## Built into the props (`p` = place_port_props.gd); (cx, cy) = the middle between the legs, in the plan.

const Kit := preload("res://scripts/line/town_kit.gd")
const Paint := preload("res://scripts/line/place_port_look.gd")
const House := preload("res://scripts/line/town_house.gd")

const Q := 3.0
const UP := 28.0                          # the cabin's floor over the quay
const RISE := 2.8                         # one flight
const RUN := 3.85                         # (steeper than 0.74 and the walking map loses it)
const LAND := 1.5                         # a landing's depth
const TW := 1.70                          # half the tower's inside, across
const TL := RUN + LAND * 2.0              # and its length
const TX := 9.0                           # the tower's middle, east of cx
const TY := -10.4                         # its south end, north of cy
const LOAD_X := -2.5                      # what hangs, east of cx
const COLOURS := [Color(0.90, 0.20, 0.05), Color(0.98, 0.70, 0.05)]
const PALE := Color(0.90, 0.89, 0.84, 16 / 255.0)
const DARK := Color(0.09, 0.10, 0.11, 16 / 255.0)
const STEEL := Color(0.40, 0.42, 0.42, 7 / 255.0)
const CAB := [-6.35, -1.6, -0.16, 4.6]     # the cabin: x0, y0, x1, y1 from the tower's west side and its south end


static func build(p) -> void:
	for i in (p.plan["cranes"] as Array).size():
		_crane(p, float(p.plan["cranes"][i][0]), float(p.plan["cranes"][i][1]), i)


## Where the lever is.
static func lever(c: Array) -> Array:
	return [float(c[0]) + TX - TW + float(CAB[0]) * 0.5 - 0.2, float(c[1]) + TY + 1.5, Q + UP]


static func _beam(p, a: Vector3, b: Vector3, w: float, h: float, col: Color) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.99 else Vector3.RIGHT
	var up := side.cross(d)
	p.geo(p.g.px((a.x + b.x) * 0.5), p.g.py((a.z + b.z) * 0.5)).obox(Transform3D(Basis(side, up, -d), (a + b) * 0.5), Vector3(w, h, a.distance_to(b)), col, 0)


static func _crane(p, cx: float, cy: float, i: int) -> void:
	var col := Kit.CK(Kit.PLAIN, COLOURS[i])
	var dim := Kit.CK(Kit.PLAIN, COLOURS[i] * 0.78)
	p.place = p.g.place_at(cx, cy)
	var W := func(x: float, y: float, h: float) -> Vector3: return p.W(cx + x, cy + y, Q + h)
	# ---- legs on wheels
	for l: Array in [[-9.0, -8.0], [-9.0, 8.0], [9.0, 8.0]]:
		_beam(p, W.call(l[0], l[1], 2.0), W.call(l[0], l[1], 34.0), 1.5, 1.3, col)
		p.solid(cx + l[0] - 0.75, cy + l[1] - 0.75, Q, cx + l[0] + 0.75, cy + l[1] + 0.75, Q + 34.0, "metal")
		p.take(cx + l[0], cy + l[1], 2.6)
		for y: float in [-2.6, 2.6]:
			p.take(cx + l[0], cy + l[1] + y, 1.1)
		_bogie(p, cx + l[0], cy + l[1], col)
	_bogie(p, cx + 9.0, cy + TY - 2.1, col, 1.6)
	for s: Array in [[-9.0, -8.0, -9.0, 8.0, 13.0], [-9.0, -8.0, -9.0, 8.0, 33.0], [9.0, TY + TL, 9.0, 8.0, 13.0], [9.0, TY + TL, 9.0, 8.0, 33.0], [-9.0, 8.0, 9.0, 8.0, 14.5], [-9.0, -8.0, 9.0 - TW, -8.0, 14.5], [-9.0, 8.0, 9.0, 8.0, 33.5], [-9.0, -8.0, 9.0 - TW, -8.0, 33.5]]:
		_beam(p, W.call(s[0], s[1], s[4]), W.call(s[2], s[3], s[4]), 1.1, 1.5, col)
	for s: float in [1.0, -1.0]:                                        # slanting braces between the sea legs and the land side
		_beam(p, W.call(-9.0, 8.0 * s, 15.0), W.call(0.0, 8.0 * s, 33.0), 0.6, 0.6, dim)
		if s > 0.0:
			_beam(p, W.call(9.0, 8.0, 15.0), W.call(0.0, 8.0, 33.0), 0.6, 0.6, dim)
	_beam(p, W.call(-9.0, -8.0, 14.0), W.call(-9.0, 0.0, 32.5), 0.6, 0.6, dim)
	_beam(p, W.call(-9.0, 8.0, 14.0), W.call(-9.0, 0.0, 32.5), 0.6, 0.6, dim)
	# ---- the arm over the ship, its tail over the boxes
	for s: float in [-2.7, 2.7]:
		for e: Array in [[-68.0, -62.0, true], [-62.0, 31.0, false]]:
			_beam(p, W.call(e[0], s, 36.0), W.call(e[1], s, 36.0), 1.0, 2.0, PALE if e[2] else col)
		p.geo(cx, cy).tube(W.call(-67.0, s * 1.25, 38.0), W.call(30.0, s * 1.25, 38.0), 0.05, 0.05, 5, PALE, false, false)
	for k in 13:
		_beam(p, W.call(-66.0 + k * 8.0, -2.7, 36.4), W.call(-66.0 + k * 8.0, 2.7, 36.4), 0.5, 0.8, dim)
		if k < 12:
			_beam(p, W.call(-66.0 + k * 8.0, -2.7, 36.9), W.call(-58.0 + k * 8.0, 2.7, 36.9), 0.25, 0.25, dim)
	# ---- the mast and the stays
	for s: float in [-1.0, 1.0]:
		_beam(p, W.call(-9.0, 8.0 * s, 33.5), W.call(-6.0, 1.7 * s, 54.0), 1.1, 1.1, col)
		_beam(p, W.call(9.0, 7.0 * s, 33.5), W.call(-5.6, 1.7 * s, 53.0), 0.8, 0.8, col)
		for e: Array in [[-60.0, 37.0], [-36.0, 37.0], [29.0, 37.0]]:
			_beam(p, W.call(-6.0, 1.7 * s, 53.6), W.call(e[0], 2.7 * s, e[1]), 0.24, 0.24, dim)
	_beam(p, W.call(-6.0, -2.6, 54.2), W.call(-6.0, 2.6, 54.2), 1.3, 1.3, PALE)
	p.geo(cx, cy).dome(W.call(-6.0, 0.0, 55.0), Vector3(0.35, 0.5, 0.35), 10, 5, Kit.C(Kit.GLOW, 0.95, 0.12, 0.05))
	# ---- the engine house, with the crane's number on it
	var a: Vector3 = W.call(17.0, 3.0, 37.2)
	var b: Vector3 = W.call(29.0, -3.0, 41.6)
	var m: Kit.Geo = p.geo(cx + 23.0, cy)
	m.box(a.x, a.y, a.z, b.x, b.y, b.z, PALE)
	m.box(a.x - 0.2, b.y, a.z - 0.2, b.x + 0.2, b.y + 0.3, b.z + 0.2, col)
	for s: float in [1.0, -1.0]:
		var n := Vector3(0, 0, s)
		var at := Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5 + s * 3.02)
		Paint.text(m, Paint.on_wall(at, n), "CRANE %d" % (i + 1), 2.2, col, 1.05)
	Paint.text(m, Paint.on_wall(Vector3(b.x + 0.02, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5), Vector3(1, 0, 0)), str(i + 1), 3.4, col, 1.2)
	# ---- the trolley what hangs hangs from
	m = p.geo(cx + LOAD_X, cy)
	a = W.call(LOAD_X - 2.2, 3.4, 34.2)
	b = W.call(LOAD_X + 2.2, -3.4, 35.0)
	m.box(a.x, a.y, a.z, b.x, b.y, b.z, DARK)
	_tower(p, cx + TX, cy + TY, i, col, dim)
	_cabin(p, cx + TX - TW, cy + TY, i, col)


static func _bogie(p, x: float, y: float, col: Color, half: float = 3.1) -> void:
	var m: Kit.Geo = p.geo(x, y)
	var o: Vector3 = p.W(x, y, Q)
	m.box(o.x - 0.55, o.y + 1.0, o.z - half, o.x + 0.55, o.y + 2.1, o.z + half, col)
	var n := roundi(half / 0.75)
	for k in n:
		var z := o.z + lerpf(-half + 0.5, half - 0.5, float(k) / maxf(n - 1, 1))
		m.tube(Vector3(o.x - 0.2, o.y + 0.5, z), Vector3(o.x + 0.2, o.y + 0.5, z), 0.48, 0.48, 14, STEEL, true, true)
	m.box(o.x - 0.32, o.y + 0.5, o.z - half + 0.1, o.x + 0.32, o.y + 1.05, o.z + half - 0.1, DARK)
	p.solid(x - 0.55, y - half, Q, x + 0.55, y + half, Q + 2.1, "metal")
	p.cover(x, y, Q, Vector3(1.1, 2.1, half * 2.0), 0.0)


# ================================================================ stairs inside a leg
static func _tower(p, tx: float, ty: float, i: int, col: Color, dim: Color) -> void:
	var m: Kit.Geo = p.geo(tx, ty)
	var flights := roundi(UP / RISE)
	var o := func(u: float, v: float, h: float) -> Vector3: return p.W(tx + u, ty + v, Q + h)      # u across, v north from the south end
	p.take(tx, ty + 1.5, 2.4)
	p.take(tx, ty + 4.6, 2.4)
	p.take(tx + 2.6, ty + 0.8, 1.0)
	for k in flights:
		var even := k % 2 == 0
		var u := -0.87 if even else 0.87
		var h := k * RISE
		var foot: Vector3 = o.call(u, LAND if even else LAND + RUN, h)
		var top: Vector3 = o.call(u, LAND + RUN if even else LAND, h + RISE)
		p.flight(top, foot, 1.64, PALE, false, true)
		# the landing at the top of it
		var v0 := LAND + RUN if even else 0.0
		p.bx(tx - TW, ty + v0, Q + h + RISE - 0.10, tx + TW, ty + v0 + LAND, Q + h + RISE, STEEL, "metal")
	var tall := UP + 2.7
	# posts, rings, slanting braces, a plate round every landing
	for e: Vector2 in [Vector2(-TW - 0.15, -0.15), Vector2(TW + 0.15, -0.15), Vector2(TW + 0.15, TL + 0.15), Vector2(-TW - 0.15, TL + 0.15)]:
		p.bx(tx + e.x - 0.2, ty + e.y - 0.2, Q, tx + e.x + 0.2, ty + e.y + 0.2, Q + 34.0, col, "metal", 1)
	for k in range(1, flights + 2):
		var h := Q + k * RISE
		if k == flights + 1:
			h = Q + tall
		for r: Array in [[-TW - 0.2, -0.27, TW + 0.2, -0.05], [-TW - 0.2, TL + 0.05, TW + 0.2, TL + 0.27], [-TW - 0.27, -0.2, -TW - 0.05, TL + 0.2], [TW + 0.05, -0.2, TW + 0.27, TL + 0.2]]:
			if k == flights and float(r[2]) < 0.0:
				p.bx(tx + r[0], ty + LAND + 0.1, h - 0.3, tx + r[2], ty + TL, h + 0.1, col, "", 0)
				continue
			p.bx(tx + r[0], ty + r[1], h - 0.3, tx + r[2], ty + r[3], h + 0.12, col, "", 0)
		var g0 := h - RISE + 0.1
		for s: float in [-1.0, 1.0]:                                      # looks only
			var x := s * (TW + 0.16)
			if k <= flights and not (k == 1 and s > 0.0):
				var up := k % 2 == 0
				m.tube(p.W(tx + x, ty if up else ty + TL, g0), p.W(tx + x, ty + TL if up else ty, h - 0.3), 0.07, 0.07, 5, dim, false, false)
		for v: float in [-0.16, TL + 0.16]:
			if k <= flights:
				m.tube(p.W(tx - TW, ty + v, g0 if k % 2 else h - 0.3), p.W(tx + TW, ty + v, h - 0.3 if k % 2 else g0), 0.07, 0.07, 5, dim, false, false)
	p.bx(tx - TW - 0.35, ty - 0.35, Q + tall, tx + TW + 0.35, ty + TL + 0.35, Q + tall + 0.12, col, "metal")
	# nobody falls out, all the way up (bullets and eyes go through)
	var w := func(x0: float, y0: float, x1: float, y1: float, h0: float, h1: float) -> void:
		p.walls.append([p.W(tx + (x0 + x1) * 0.5, ty + (y0 + y1) * 0.5, Q + (h0 + h1) * 0.5), Vector3(maxf(x1 - x0, 0.12), h1 - h0, maxf(y1 - y0, 0.12)), 0.0])
	w.call(-TW - 0.1, -0.1, TW + 0.1, -0.1, 0.0, tall)
	w.call(-TW - 0.1, TL + 0.1, TW + 0.1, TL + 0.1, 0.0, tall)
	w.call(TW + 0.1, LAND, TW + 0.1, TL + 0.1, 0.0, tall)                  # the way in is on the east side, at the south end
	w.call(TW + 0.1, -0.1, TW + 0.1, LAND, 2.45, tall)
	w.call(-TW - 0.1, -0.1, -TW - 0.1, TL + 0.1, 0.0, UP)
	w.call(-TW - 0.1, LAND, -TW - 0.1, TL + 0.1, UP, tall)
	w.call(0.0, LAND + 0.05, 0.0, LAND + RUN - 0.05, 0.0, tall)            # between the flights
	w.call(-TW, LAND, -0.02, LAND, UP, tall)                              # and at the top, where the last-but-one goes down
	for hh: float in [0.55, 1.04]:
		m.tube(p.W(tx - TW, ty + LAND, Q + UP + hh), p.W(tx, ty + LAND, Q + UP + hh), 0.024, 0.024, 6, PALE, true, true)
	for k in flights:                                                    # handrails between the flights
		var h := Q + k * RISE
		var up := k % 2 == 0
		m.tube(p.W(tx, ty + (LAND if up else LAND + RUN), h + 1.0), p.W(tx, ty + (LAND + RUN if up else LAND), h + RISE + 1.0), 0.026, 0.026, 6, PALE, true, true)
	# the number, high up on it, and a sign at the way in
	for e: Array in [[Vector3(1, 0, 0), TW + 0.30, TL * 0.5], [Vector3(0, 0, 1), 0.0, -0.30]]:
		for h: float in [21.0]:
			var at: Vector3 = p.W(tx + (float(e[1]) if e[0].x > 0.5 else 0.0), ty + float(e[2]), Q + h)
			var xf := Paint.on_wall(at, e[0])
			var s := 1.0 if e[0].x > 0.5 else 0.62
			m.obox(xf * Transform3D(Basis(), Vector3(0, 0, -0.03)), Vector3(4.6 * s, 4.6 * s, 0.05), PALE, 0)
			Paint.text(m, xf * Transform3D(Basis(), Vector3(0, 0, 0.01)), str(i + 1), 3.6 * s, col, 1.15)
	var sx := Paint.on_wall(p.W(tx + TW + 0.30, ty + 0.72, Q + 2.86), Vector3(1, 0, 0))
	m.obox(sx * Transform3D(Basis(), Vector3(0, 0, -0.03)), Vector3(1.9, 0.5, 0.05), DARK, 0)
	Paint.text(m, sx * Transform3D(Basis(), Vector3(0, 0, 0.005)), "UP HERE", 0.27, Kit.C(Kit.PLAIN, 0.98, 0.74, 0.10), 1.05)


# ================================================================ the cabin
static func _cabin(p, wx: float, ty: float, i: int, col: Color) -> void:
	var x0 := wx + float(CAB[0])
	var x1 := wx + float(CAB[2])
	var y0 := ty + float(CAB[1])
	var y1 := ty + float(CAB[3])
	var f := Q + UP
	var top := f + 2.75
	# the floor: steel where you walk in, glass in front of the lever, so you see what falls (all of it holds you)
	var gx := wx - 2.4
	var gy := ty + 1.85
	var steel_ := Kit.C(Kit.METAL, 0.34, 0.37, 0.38)
	p.solid(x0, y0, f - 0.22, wx, y1, f, "metal")
	p.bx(x0, y0, f - 0.22, wx, gy, f, steel_)
	p.bx(gx, gy, f - 0.22, wx, y1, f, steel_)
	for k in 4:
		var gb := lerpf(x0 + 0.04, gx, k / 3.0)
		p.bx(gb - 0.04, gy, f - 0.22, gb + 0.04, y1, f, col)
	for k in 3:
		var gb := lerpf(gy, y1 - 0.04, k / 2.0)
		p.bx(x0, gb - 0.04, f - 0.22, gx, gb + 0.04, f, col)
	var pane := func(a: Vector3, b: Vector3, d: Vector3, e: Vector3, n: Vector3) -> void: p.glass.face(a, b, d, e, Color.WHITE, n)
	pane.call(p.W(x0, y1, f - 0.02), p.W(gx, y1, f - 0.02), p.W(gx, gy, f - 0.02), p.W(x0, gy, f - 0.02), Vector3.UP)
	pane.call(p.W(x0, y1 - 0.05, f + 2.35), p.W(gx, y1 - 0.05, f + 2.35), p.W(gx, y1 - 0.05, f), p.W(x0, y1 - 0.05, f), Vector3(0, 0, -1))
	pane.call(p.W(x0 + 0.05, gy, f + 2.35), p.W(x0 + 0.05, y1, f + 2.35), p.W(x0 + 0.05, y1, f), p.W(x0 + 0.05, gy, f), Vector3(-1, 0, 0))
	p.bx(x0 - 0.25, y0 - 0.25, top, wx + 0.05, y1 + 0.25, top + 0.2, col, "metal")
	p.bx(x0, y0, top - 0.02, wx, y1, top, PALE, "", 2)
	for y: float in [y0 + 0.6, y1 - 0.6]:                                # what it hangs on
		_beam(p, p.W(x0 + 0.5, y, top + 0.1), p.W(x0 + 0.5, y, Q + 35.2), 0.3, 0.3, col)
		_beam(p, p.W(wx - 0.4, y, top + 0.1), p.W(wx - 0.4, y, Q + 35.2), 0.3, 0.3, col)
	var th := 0.10
	var sides := [[x0, y0, x1 + 0.16, y0 + th], [x0, y1 - th, x1 + 0.16, y1], [x0, y0, x0 + th, y1]]
	for r: Array in sides:
		var low: Array = r.duplicate()                                   # the plate under the windows, but not round the glass corner
		if float(r[1]) > gy:
			low[0] = gx
		elif float(r[2]) - float(r[0]) < 1.0:
			low[3] = gy
		p.bx(low[0], low[1], f, low[2], low[3], f + 0.92, PALE, "metal", 0)
		p.bx(r[0], r[1], f + 2.35, r[2], r[3], top, PALE, "", 0)
		p.walls.append([p.W((float(r[0]) + float(r[2])) * 0.5, (float(r[1]) + float(r[3])) * 0.5, f + 1.375), Vector3(float(r[2]) - float(r[0]), 2.75, float(r[3]) - float(r[1])), 0.0])
		var east := float(r[2]) - float(r[0]) > 1.0
		var ln := float(r[2]) - float(r[0]) if east else float(r[3]) - float(r[1])
		var n := roundi(ln / 1.55)
		for k in n + 1:
			var a := clampf(ln * k / n, 0.06, ln - 0.06)
			var c := Vector2(float(r[0]) + a, (float(r[1]) + float(r[3])) * 0.5) if east else Vector2((float(r[0]) + float(r[2])) * 0.5, float(r[1]) + a)
			p.bx(c.x - 0.05, c.y - 0.05, f, c.x + 0.05, c.y + 0.05, f + 2.35, col, "", 3)
		p.bx(float(r[0]) - 0.04, float(r[1]) - 0.04, f + 0.90, float(r[2]) + 0.04, float(r[3]) + 0.04, f + 0.96, col, "", 0)
	# its fourth side, beside the stairs
	for r: Array in [[wx - 0.12, y0, wx, ty], [wx - 0.12, ty + 1.45, wx, y1]]:
		p.bx(r[0], r[1], f, r[2], r[3], top, PALE, "metal", 0)
	p.bx(wx - 0.12, ty, f + 2.3, wx, ty + 1.45, top, PALE, "metal", 0)
	# windows down to the floor in front of the seat: you see what hangs under you
	var m: Kit.Geo = p.geo((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var red := Kit.C(Kit.PLAIN, 0.86, 0.08, 0.05)
	var l: Array = lever([wx + TW - TX, ty - TY])
	var o: Vector3 = p.W(l[0], l[1], f)
	# the big red lever on its stand
	m.box(o.x - 0.95, o.y, o.z + 0.30, o.x - 0.45, o.y + 0.86, o.z + 0.90, Kit.C(Kit.METAL, 0.28, 0.34, 0.36), 1)
	p.sol.cbox(o + Vector3(-0.70, 0.43, 0.60), Vector3(0.5, 0.86, 0.6), 0.0, "metal")
	m.box(o.x - 0.90, o.y + 0.86, o.z + 0.35, o.x - 0.50, o.y + 0.90, o.z + 0.85, Kit.C(Kit.PLAIN, 0.90, 0.64, 0.07), 1)
	m.tube(o + Vector3(-0.70, 0.88, 0.60), o + Vector3(-0.52, 1.36, 0.60), 0.03, 0.03, 8, STEEL)
	m.dome(o + Vector3(-0.51, 1.40, 0.60), Vector3(0.09, 0.09, 0.09), 12, 7, red, -PI * 0.5)
	# seat, screens, a mug, a map of the port on the wall
	var s: Vector3 = p.W(x0 + 1.5, y0 + 1.0, f)
	m.box(s.x - 0.32, s.y + 0.44, s.z - 0.32, s.x + 0.32, s.y + 0.56, s.z + 0.32, DARK)
	m.box(s.x + 0.26, s.y + 0.50, s.z - 0.32, s.x + 0.38, s.y + 1.30, s.z + 0.32, DARK)
	m.tube(s, s + Vector3(0, 0.44, 0), 0.09, 0.09, 8, STEEL)
	p.sol.cbox(s + Vector3(0, 0.6, 0), Vector3(0.76, 1.2, 0.66), 0.0, "wood")
	for q in 2:
		var z := s.z - 0.45 + q * 0.9
		m.box(s.x - 0.35, s.y + 0.66, z - 0.12, s.x + 0.15, s.y + 0.74, z + 0.12, STEEL)
		m.box(s.x - 0.30, s.y + 0.74, z - 0.05, s.x - 0.22, s.y + 0.92, z + 0.05, red if q else Kit.C(Kit.PLAIN, 0.1, 0.6, 0.3))
	m.box(s.x - 1.05, s.y + 0.96, s.z - 0.5, s.x - 0.98, s.y + 1.36, s.z + 0.1, DARK)
	m.box(s.x - 0.978, s.y + 1.0, s.z - 0.46, s.x - 0.97, s.y + 1.32, s.z + 0.06, Kit.C(Kit.GLOW, 0.10, 0.34, 0.42))
	var t: Vector3 = p.W(wx - 0.55, y1 - 0.75, f)
	m.box(t.x - 0.35, t.y, t.z - 0.5, t.x + 0.35, t.y + 0.80, t.z + 0.5, Kit.C(Kit.WOOD, 0.52, 0.38, 0.22), 1)
	m.tube(t + Vector3(0, 0.80, 0.1), t + Vector3(0, 0.92, 0.1), 0.05, 0.05, 10, red)
	p.sol.cbox(t + Vector3(0, 0.4, 0), Vector3(0.7, 0.8, 1.0), 0.0, "wood")
	var mp: Vector3 = p.W(wx - 0.125, y1 - 1.5, f + 1.65)
	m.box(mp.x - 0.01, mp.y - 0.45, mp.z - 0.65, mp.x, mp.y + 0.45, mp.z + 0.65, Kit.C(Kit.PLAIN, 0.24, 0.54, 0.70))
	m.box(mp.x - 0.015, mp.y - 0.40, mp.z - 0.55, mp.x, mp.y + 0.38, mp.z + 0.20, Kit.C(Kit.PLAIN, 0.84, 0.80, 0.66))
	for e: Array in [[Vector3(-1, 0, 0), x0 + th + 0.55, gy + 1.2], [Vector3(0, 0, 1), (x0 + x1) * 0.5 + 1.2, y0 + th + 0.55], [Vector3(0, 0, -1), (x0 + x1) * 0.5 - 0.2, y1 - th - 0.55]]:
		p.posts.append({"pos": p.W(e[1], e[2], f), "look": e[0], "place": "crane %d" % (i + 1), "floor": 9, "kind": "window"})
