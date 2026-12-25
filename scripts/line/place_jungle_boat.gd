extends "res://scripts/line/place_jungle_house.gd"
## The Colonel's houseboat (level 7): two decks of white boards and green frames on a fat wooden hull, a red tin roof, a funnel, a
## walkway with a rail all round (the plan's decks; place_jungle_props.gd draws its boards). Five rooms: a saloon and a galley
## below, his office with the safe and a cabin above, and the stairs between them.

const HULL := Color(0.12, 0.34, 0.30, 6 / 255.0)
const LINE := Color(0.80, 0.24, 0.14, 6 / 255.0)
const SIDE := 1.45                       # from the house's wall to the hull's rim


func _plinth() -> void:
	var x0 := -SIDE
	var x1 := w + SIDE
	var y0_ := -SIDE
	var y1 := d + SIDE
	# the hull: straight sides, a rounded bow to the west and a flat stern, down into the water
	var top := []
	var low := []
	var n := 7
	for q in n + 1:                                                  # the bow, from the south side round to the north side
		var a := lerpf(-PI * 0.5, -PI * 1.5, float(q) / n)
		top.append(Vector2(x0 + cos(a) * 2.3, d * 0.5 + sin(a) * (y1 - y0_) * 0.5))
		low.append(Vector2(x0 + 0.5 + cos(a) * 1.5, d * 0.5 + sin(a) * (y1 - y0_) * 0.42))
	top.append(Vector2(x1, y1))
	low.append(Vector2(x1 - 0.3, y1 - 0.5))
	top.append(Vector2(x1, y0_))
	low.append(Vector2(x1 - 0.3, y0_ + 0.5))
	for q in top.size():
		var r := (q + 1) % top.size()
		var a: Vector2 = top[q]
		var b: Vector2 = top[r]
		var c: Vector2 = low[r]
		var e: Vector2 = low[q]
		var out := P((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0) - P(w * 0.5, d * 0.5, 0)
		var at_ := func(p: Vector2, s: Vector2, h: float) -> Vector3:      # from the rim (h 0) to the keel (h 1)
			var m := p.lerp(s, h)
			return P(m.x, m.y, lerpf(-0.05, -1.75, h))
		for band: Array in [[0.0, 0.12, HULL], [0.12, 0.22, LINE], [0.22, 0.62, HULL], [0.62, 1.0, Kit.C(Kit.PAINT, 0.30, 0.12, 0.09)]]:
			shell.face(at_.call(a, e, band[0]), at_.call(b, c, band[0]), at_.call(b, c, band[1]), at_.call(a, e, band[1]), band[2], out)
		shell.tube(P(a.x, a.y, -0.02), P(b.x, b.y, -0.02), 0.07, 0.07, 6, LINE, true, true)
		if q < n:                                                   # the bow deck, and a rail round it
			shell.tri(P(a.x, a.y, -0.02), P(b.x, b.y, -0.02), P(x0, d * 0.5, -0.02), Vector3.UP, shade(BOARD, 0.95))
			det.tube(P(a.x, a.y, 0.95), P(b.x, b.y, 0.95), 0.03, 0.03, 6, cfg["trim"], true, true)
			det.tube(P(a.x, a.y, 0.0), P(a.x, a.y, 0.95), 0.025, 0.025, 5, cfg["trim"])
	sol.box(o.x + x0, z0 - 1.5, o.z - y1, o.x + x1, z0 - 0.02, o.z - y0_, "wood")
	# (nobody gets onto the bow: the walkway's rail ends in front of it)
	sol.box(o.x + x0 - 2.0, z0 - 1.5, o.z - y1 + 1.6, o.x + x0, z0 - 0.02, o.z - y0_ - 1.6, "wood")
	for q in 5:                                                    # tyres along both sides
		for v: float in [y0_ - 0.10, y1 + 0.10]:
			_ring(P(lerpf(1.0, w - 1.0, q / 4.0), v, -0.38), 0.27, 0.085, [RUBBER])
	for v: float in [-0.08, d + 0.08]:                              # lifebelts
		for u: float in [w * 0.50, w * 0.70]:
			_ring(P(u, v, 1.6), 0.27, 0.06, [Kit.C(Kit.PLAIN, 0.92, 0.90, 0.84), Kit.C(Kit.PLAIN, 0.92, 0.90, 0.84), Kit.C(Kit.PLAIN, 0.88, 0.40, 0.12)])


## The end you see first, coming down the river. The stairs run behind it, so its big windows are shut: painted shutters, a round
## window under the roof, a striped awning over the bow and the boat's name.
func _west_front() -> void:
	var f := _frame("W")
	var trim: Color = cfg["trim"]
	var cream := Kit.C(Kit.PAINT, 0.95, 0.91, 0.80)
	var teal := Kit.C(Kit.PAINT, 0.16, 0.44, 0.42)
	for e: Array in [[bh * 0.5, fh + 0.95], [bh * 1.5, 0.85]]:      # [middle, sill]: where the stairs have no slit
		var c: float = e[0]
		var h0: float = e[1]
		var h1 := h0 + 1.35
		fbox(det, f, c - 0.72, c + 0.72, h0 - 0.10, h0, -0.12, 0.0, cream)
		fbox(det, f, c - 0.72, c + 0.72, h1, h1 + 0.11, -0.08, 0.0, cream)
		for s: float in [-1.0, 1.0]:
			fbox(det, f, minf(c + s * 0.62, c + s * 0.72), maxf(c + s * 0.62, c + s * 0.72), h0, h1, -0.06, 0.0, cream)
			var a0 := minf(c + s * 0.015, c + s * 0.61)
			var a1 := maxf(c + s * 0.015, c + s * 0.61)
			fbox(det, f, a0, a1, h0 + 0.01, h1 - 0.01, -0.030, 0.0, shade(trim, 0.82))
			for q in 9:                                               # slats
				var h := lerpf(h0 + 0.10, h1 - 0.16, q / 8.0)
				fbox(det, f, a0 + 0.07, a1 - 0.07, h, h + 0.085, -0.052, -0.028, trim)
			for a: float in [a0, a1 - 0.07]:
				fbox(det, f, a, a + 0.07, h0 + 0.01, h1 - 0.01, -0.056, 0.0, trim)
	# corner boards and a band between the two floors
	for a: float in [0.0, d - 0.16]:
		fbox(det, f, a, a + 0.16, 0.0, floors * fh, -0.035, 0.0, cream)
	fbox(det, f, 0.0, d, floors * fh - 0.10, floors * fh + 0.08, -0.05, 0.0, trim)
	# the round window
	var m := fp(f, d * 0.5, floors * fh + 0.78, -0.02)
	var A: Vector3 = f["A"]
	for q in 14:
		var a := q * TAU / 14.0
		var b := (q + 1) * TAU / 14.0
		var p0 := m + (A * cos(a) + Vector3.UP * sin(a)) * 0.40
		var p1 := m + (A * cos(b) + Vector3.UP * sin(b)) * 0.40
		det.tri(m, p0, p1, f["N"], Kit.C(Kit.PLAIN, 0.13, 0.24, 0.27))
		det.tube(p0, p1, 0.055, 0.055, 6, trim, false, false)
	for v: Vector3 in [A, Vector3.UP]:
		det.tube(m - v * 0.38, m + v * 0.38, 0.022, 0.022, 5, cream, false, false)
	# the name
	fbox(det, f, d * 0.5 - 2.35, d * 0.5 + 2.35, 2.74, 3.36, -0.07, 0.0, teal)
	for h: float in [2.70, 3.34]:
		fbox(det, f, d * 0.5 - 2.40, d * 0.5 + 2.40, h, h + 0.06, -0.09, 0.0, Kit.C(Kit.PAINT, 0.93, 0.72, 0.24))
	labels.append([str(cfg["sign"]), fp(f, d * 0.5, 3.05, -0.09), f["N"], 0.56])
	# the awning: stripes, with a scalloped edge
	var n := 14
	for q in n:
		var a := lerpf(0.25, d - 0.25, float(q) / n)
		var b := lerpf(0.25, d - 0.25, float(q + 1) / n)
		var col := Kit.CK(Kit.CLOTH, trim) if q % 2 == 0 else Kit.C(Kit.CLOTH, 0.95, 0.91, 0.80)
		var p0 := fp(f, a, 2.62, -0.01)
		var p1 := fp(f, b, 2.62, -0.01)
		var p2 := fp(f, b, 2.26, -1.30)
		var p3 := fp(f, a, 2.26, -1.30)
		for up: Vector3 in [Vector3.UP, Vector3.DOWN]:
			det.face(p0, p1, p2, p3, col, up)
		var low := (p2 + p3) * 0.5 - Vector3(0, 0.22, 0)
		for s: float in [1.0, -1.0]:
			det.tri(p2, p3, low, (f["N"] as Vector3) * s, col)
	for a: float in [0.3, d * 0.5, d - 0.3]:
		det.tube(fp(f, a, 1.75, -0.02), fp(f, a, 2.25, -1.28), 0.02, 0.02, 5, DARK, true, true)
	for e: Array in [[bh * 0.5, fh + 0.85], [bh * 1.5, 0.75]]:        # flowers under both sills
		fbox(det, f, float(e[0]) - 0.60, float(e[0]) + 0.60, float(e[1]) - 0.22, e[1], -0.30, -0.06, teal, 0)
		for q in 30:
			var p := fp(f, float(e[0]) + vis.randf_range(-0.56, 0.56), float(e[1]) + vis.randf_range(-0.04, 0.17), -0.18 - vis.randf_range(-0.10, 0.12))
			leaf(det, vis, p, vis.randf_range(0.05, 0.10), BRIGHT[[0, 1, 3][vis.randi() % 3]] if q % 3 == 0 else Color(0.18, 0.36, 0.09))


func _ring(p: Vector3, r: float, thick: float, cols: Array) -> void:
	for e in 9:
		var a := e * TAU / 9.0
		var b := (e + 1) * TAU / 9.0
		det.tube(p + Vector3(cos(a), sin(a), 0) * r, p + Vector3(cos(b), sin(b), 0) * r, thick, thick, 6, cols[e % cols.size()], false, false)


## The tin roof with a funnel, a lamp mast and a string of flags.
func _gable_roof() -> void:
	super._gable_roof()
	_west_front()
	var h := floors * fh + d * 0.5 * float(cfg.get("pitch", 0.46))
	var p := P(w * 0.80, d * 0.5, h - 0.8)
	shell.tube(p, p + Vector3(0, 2.6, 0), 0.34, 0.30, 14, HULL, false, true)
	shell.tube(p + Vector3(0, 1.8, 0), p + Vector3(0, 2.2, 0), 0.345, 0.335, 14, LINE, false, false)
	shell.tube(p + Vector3(0, 2.6, 0), p + Vector3(0, 2.68, 0), 0.36, 0.36, 14, DARK, true, true)
	var m := P(w * 0.12, d * 0.5, h - 0.2)
	shell.tube(m, m + Vector3(0, 3.0, 0), 0.05, 0.035, 7, POST)
	shell.dome(m + Vector3(0, 3.05, 0), Vector3(0.11, 0.12, 0.11), 9, 6, Kit.C(Kit.PLAIN, 0.92, 0.90, 0.74), -1.2)
	var a := m + Vector3(0, 2.8, 0)
	var b := p + Vector3(0, 2.5, 0)
	var s := func(t: float) -> Vector3: return a.lerp(b, t) - Vector3(0, 3.0 * t * (1.0 - t), 0)
	for q in 18:
		var t0: Vector3 = s.call(q / 18.0)
		var t1: Vector3 = s.call((q + 1) / 18.0)
		det.tube(t0, t1, 0.008, 0.008, 3, DARK, false, false)
		var f := t0.lerp(t1, 0.5)
		for sd: float in [1.0, -1.0]:
			det.tri(f - Vector3(0.12, 0, 0), f + Vector3(0.12, 0, 0), f - Vector3(0, 0.30, 0), Vector3(0, 0, sd), Kit.CK(Kit.CLOTH, BRIGHT[q % 7]))
