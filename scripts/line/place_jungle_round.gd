extends "res://scripts/line/place_jungle_house.gd"
## The big round hut in the middle of the village (level 7): where everybody eats, talks and dances. A wall of cane with four
## doorways and windows all round, eight painted posts, a tall pointed roof of leaves with light coming in at the top, a long table
## with the map on it, benches round the wall, lanterns, a carved fish.

const R := 5.05                          # to the middle of the wall
const TALL := 2.55
const EAVE := 7.0
const EAVE_H := 2.42
const TOP := 8.6
const SIDES := 16
const POSTS_R := 3.3


func plan_openings() -> void:
	for side: String in ["S", "N", "W", "E"]:
		openings[0].append({"side": side, "bay": 0, "at": w * 0.5, "kind": "door", "w": 1.7})


func _dir(a: float) -> Vector3:
	return Vector3(cos(a), 0, -sin(a))


func make() -> void:
	var map := PackedInt32Array()
	map.resize(nu * nv)
	room_at.append(map)
	_add_room(0, 0, 0, nu, nv)
	var l := Light.new()
	l.base = 0.46
	for q in 4:
		l.win.append(P(w * 0.5, d * 0.5, 1.3) + _dir(q * PI * 0.5) * (R - 0.3))
		l.pow.append(0.8)
		l.win.append(P(w * 0.5, d * 0.5, 1.5) + _dir(q * PI * 0.5 + PI * 0.25) * (R - 0.2))
		l.pow.append(0.5)
	l.win.append(P(w * 0.5, d * 0.5, 5.6))
	l.pow.append(1.2)
	for q in 4:
		l.lamps.append(P(w * 0.5, d * 0.5, 2.5) + _dir(q * PI * 0.5 + PI * 0.25) * 2.4)
		l.warm.append(0.45)
	rooms[0][0]["light"] = l
	rooms[0][0]["role"] = "big hut"
	var c := P(w * 0.5, d * 0.5, 0.0)
	var cane: Color = cfg["wall"]
	var sw := 2.0 * R * tan(PI / SIDES)
	for q in SIDES:
		var a := q * TAU / SIDES
		var out := _dir(a)
		var yaw := atan2(out.x, out.z)
		var bs := Basis(Vector3.UP, yaw)
		var parts := [[-sw * 0.5 - 0.02, sw * 0.5 + 0.02, 0.0, TALL]]
		var open := []
		if q % 4 == 0:
			open = [0.86, 0.0, 2.30]
		elif q % 2 == 0:
			open = [0.72, 0.95, 2.05]
		if open:
			var hw := float(open[0])
			parts = [[-sw * 0.5 - 0.02, -hw, 0.0, TALL], [hw, sw * 0.5 + 0.02, 0.0, TALL], [-hw, hw, open[2], TALL]]
			if float(open[1]) > 0.0:
				parts.append([-hw, hw, 0.0, open[1]])
				posts.append({"pos": c + out * (R - 0.66), "look": out, "place": nm, "floor": 0, "kind": "window"})
				shell.obox(Transform3D(bs, c + out * R + Vector3(0, float(open[1]) + 0.02, 0)), Vector3(hw * 2.0 + 0.2, 0.06, 0.34), POST, 0)
			else:
				posts.append({"pos": c + out * (R - 0.95), "look": out, "place": nm, "floor": 0, "kind": "door"})
				for s: float in [-1.0, 1.0]:                       # painted door posts
					var col: Color = BRIGHT[(q / 4 + (0 if s < 0.0 else 2)) % 5]
					for e in 6:
						shell.obox(Transform3D(bs, c + out * R + bs.x * s * (hw + 0.06) + Vector3(0, 0.20 + e * 0.40, 0)), Vector3(0.17, 0.40, 0.34), Kit.CK(Kit.PAINT, col if e % 2 == 0 else BRIGHT[5]), 0)
				shell.obox(Transform3D(bs, c + out * R + Vector3(0, 2.38, 0)), Vector3(hw * 2.0 + 0.5, 0.16, 0.36), POST, 0)
		for p: Array in parts:
			var m := (float(p[0]) + float(p[1])) * 0.5
			var size := Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), 0.09)
			if size.x < 0.02:
				continue
			var hm := (float(p[2]) + float(p[3])) * 0.5
			shell.obox(Transform3D(bs, c + out * (R + 0.045) + bs.x * m + Vector3(0, hm, 0)), size, cane, 1)
			inn.lit = l
			inn.obox(Transform3D(bs, c + out * (R - 0.045) + bs.x * m + Vector3(0, hm, 0)), size, shade(cane, 1.12), 1)
			inn.lit = null
			sol.cbox(c + out * R + bs.x * m + Vector3(0, hm, 0), Vector3(size.x, size.y, 0.20), yaw, "wood")
			if float(p[2]) < 0.1:                                 # a woven band round the foot: two colours
				var np := maxi(1, roundi(size.x / 0.20))
				for e in np:
					var x0 := float(p[0]) + size.x * e / np
					var x1 := float(p[0]) + size.x * (e + 1) / np
					var base := c + out * (R + 0.094)
					shell.tri(base + bs.x * x0 + Vector3(0, 0.12, 0), base + bs.x * x1 + Vector3(0, 0.12, 0), base + bs.x * (x0 + x1) * 0.5 + Vector3(0, 0.40, 0), out, Kit.CK(Kit.PAINT, BRIGHT[0]))
					shell.tri(base + bs.x * x0 + Vector3(0, 0.44, 0), base + bs.x * x1 + Vector3(0, 0.44, 0), base + bs.x * (x0 + x1) * 0.5 + Vector3(0, 0.20, 0), out, Kit.CK(Kit.PAINT, BRIGHT[1]))
	# the floor: boards, a painted ring
	inn.lit = l
	inn.tube(c - Vector3(0, 0.02, 0), c + Vector3(0, 0.02, 0), R + 0.08, R + 0.08, 32, BOARD, false, true)
	for q in 24:
		var a0 := q * TAU / 24.0
		var a1 := (q + 1) * TAU / 24.0
		var up := Vector3(0, 0.026, 0)
		inn.face(c + _dir(a0) * 2.9 + up, c + _dir(a1) * 2.9 + up, c + _dir(a1) * 2.55 + up, c + _dir(a0) * 2.55 + up, Kit.CK(Kit.PAINT, BRIGHT[[0, 1, 2][q % 3]]), Vector3.UP)
	inn.lit = null
	sol.box(o.x, z0 - 0.3, o.z - d, o.x + w, z0 + 0.02, o.z, "wood")
	_tall_roof(c, l)
	var keep_mesh := inn
	inn = things
	inn.lit = l
	_table_with_map(c)
	_round_the_wall(c)
	inn.lit = null
	inn = keep_mesh
	_keep_dry(inn)
	_keep_dry(things)


## The table: rounded ends, legs like tree trunks, the map of the camp spread out on it, held down with fruit and a lamp.
func _table_with_map(c: Vector3) -> void:
	inn.obox(Transform3D(Basis(), c + Vector3(0, 0.77, 0)), Vector3(2.0, 0.07, 1.35), BOARD, 0)
	for s: float in [-1.0, 1.0]:
		inn.tube(c + Vector3(s * 1.0, 0.735, 0), c + Vector3(s * 1.0, 0.805, 0), 0.675, 0.675, 18, BOARD, true, true)
		inn.tube(c + Vector3(s * 0.75, 0, 0), c + Vector3(s * 0.75, 0.74, 0), 0.20, 0.15, 9, shade(POST, 0.85), false, false)
	sol.cbox(c + Vector3(0, 0.40, 0), Vector3(3.0, 0.82, 1.3), 0.0, "wood")
	cover_boxes.append([c, Vector3(3.0, 0.82, 1.3), 0.0, nm])
	var h := c + Vector3(-0.25, 0.808, 0.02)
	var turn := Basis(Vector3.UP, 0.12)
	inn.obox(Transform3D(turn, h), Vector3(1.30, 0.005, 0.86), Kit.C(Kit.PLAIN, 0.90, 0.84, 0.66), 1)
	var line := func(x0: float, y0_: float, x1: float, y1: float, wd: float, col: Color) -> void:
		var a := Vector3(x0, 0.005, -y0_)
		var b := Vector3(x1, 0.005, -y1)
		var f := (b - a).normalized()
		inn.obox(Transform3D(turn, h) * Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), (a + b) * 0.5), Vector3(wd, 0.004, a.distance_to(b)), Kit.CK(Kit.PLAIN, col), 1)
	for e: Array in [[-0.05, 0.40, -0.02, 0.10], [-0.02, 0.10, 0.02, -0.20], [0.02, -0.20, 0.25, -0.33], [0.25, -0.33, 0.62, -0.33]]:      # the river
		line.call(e[0], e[1], e[2], e[3], 0.075, Color(0.26, 0.54, 0.66))
	for e: Array in [[-0.36, 0.02, -0.24, 0.02], [-0.24, 0.02, -0.24, 0.15], [-0.24, 0.15, 0.14, 0.15], [-0.24, 0.02, -0.24, -0.12], [-0.24, -0.12, 0.14, -0.12], [0.14, 0.15, 0.14, -0.12], [0.14, 0.02, 0.30, 0.02]]:      # the tunnels
		line.call(e[0], e[1], e[2], e[3], 0.014, Color(0.80, 0.14, 0.08))
	inn.tube(h + turn * Vector3(0.36, 0.003, -0.02), h + turn * Vector3(0.36, 0.010, -0.02), 0.075, 0.075, 14, Kit.C(Kit.PLAIN, 0.80, 0.14, 0.08), false, true)
	inn.tube(h + turn * Vector3(0.36, 0.010, -0.02), h + turn * Vector3(0.36, 0.012, -0.02), 0.055, 0.055, 14, Kit.C(Kit.PLAIN, 0.90, 0.84, 0.66), false, true)
	for e: Vector2 in [Vector2(-0.58, 0.34), Vector2(0.58, -0.32), Vector2(-0.58, -0.34)]:
		inn.dome(h + turn * Vector3(e.x, 0.03, e.y), Vector3(0.05, 0.05, 0.05), 8, 5, Kit.CK(Kit.PLAIN, BRIGHT[1] if e.x > 0.0 else BRIGHT[0]), -1.2)
	var lp := c + Vector3(1.05, 0.805, -0.30)
	inn.tube(lp, lp + Vector3(0, 0.06, 0), 0.10, 0.08, 10, DARK, false, true)
	inn.dome(lp + Vector3(0, 0.15, 0), Vector3(0.06, 0.09, 0.06), 9, 6, Kit.C(Kit.GLOW, 1.0, 0.72, 0.34), -PI * 0.5)
	inn.tube(lp + Vector3(0, 0.24, 0), lp + Vector3(0, 0.30, 0), 0.075, 0.03, 9, DARK, true, true)
	for e: Array in [[0.0, 1.02], [1.2, 0.98], [-0.6, -1.02], [0.7, -1.02], [1.96, 0.1]]:      # stools
		var s := c + Vector3(e[0], 0, e[1])
		inn.tube(s, s + Vector3(0, 0.42, 0), 0.15, 0.19, 10, shade(POST, 0.9), false, false)
		inn.tube(s + Vector3(0, 0.42, 0), s + Vector3(0, 0.46, 0), 0.20, 0.20, 10, Kit.CK(Kit.PAINT, BRIGHT[int(absf(float(e[0])) * 7.0) % 7]), true, true)


func _round_the_wall(c: Vector3) -> void:
	for q in 8:                                                    # carved and painted posts
		var a := q * TAU / 8.0 + PI / 8.0
		var p := c + _dir(a) * POSTS_R
		inn.tube(p, p + Vector3(0, 4.9, 0), 0.15, 0.11, 9, shade(POST, 0.92), false, false)
		for e in 5:
			inn.tube(p + Vector3(0, 0.75 + e * 0.26, 0), p + Vector3(0, 0.88 + e * 0.26, 0), 0.158 - e * 0.004, 0.156 - e * 0.004, 9, Kit.CK(Kit.PAINT, BRIGHT[(q + e * 2) % 7]), true, true)
		sol.box(p.x - 0.14, p.y, p.z - 0.14, p.x + 0.14, p.y + 3.0, p.z + 0.14, "wood")
	for q in SIDES:                                                # benches where there's no way through
		if q % 2 == 0:
			continue
		var out := _dir(q * TAU / SIDES)
		var yaw := atan2(out.x, out.z)
		var bs := Basis(Vector3.UP, yaw)
		var p := c + out * (R - 0.36)
		inn.obox(Transform3D(bs, p + Vector3(0, 0.42, 0)), Vector3(1.62, 0.06, 0.40), BOARD, 0)
		for s: float in [-0.62, 0.62]:
			inn.obox(Transform3D(bs, p + bs.x * s + Vector3(0, 0.20, 0)), Vector3(0.10, 0.40, 0.32), POST, 1)
		inn.obox(Transform3D(bs, p + Vector3(0, 0.46, 0)), Vector3(1.2, 0.03, 0.36), Kit.CK(Kit.PLAIN, BRIGHT[(q * 3) % 7]), 1)
		sol.cbox(p + Vector3(0, 0.23, 0), Vector3(1.62, 0.46, 0.40), yaw, "wood")
		var m := c + out * (R - 0.12) + Vector3(0, 1.65, 0)         # and something on the wall over each
		match q % 8:
			1:                                                     # a carved fish
				inn.obox(Transform3D(bs, m), Vector3(0.70, 0.26, 0.05), Kit.CK(Kit.PAINT, BRIGHT[2]), 0)
				inn.tri(m + bs.x * 0.33 - out * 0.03, m + bs.x * 0.58 + Vector3(0, 0.20, 0) - out * 0.03, m + bs.x * 0.58 - Vector3(0, 0.20, 0) - out * 0.03, -out, Kit.CK(Kit.PAINT, BRIGHT[2]))
				inn.tube(m - bs.x * 0.22 + Vector3(0, 0.04, 0) - out * 0.02, m - bs.x * 0.22 + Vector3(0, 0.04, 0) - out * 0.035, 0.035, 0.035, 9, Kit.C(Kit.PLAIN, 0.95, 0.93, 0.86), false, true)
			3:                                                     # paddles, crossed
				for s: float in [-1.0, 1.0]:
					var tb := bs * Basis(Vector3(0, 0, 1), s * 0.7)
					inn.obox(Transform3D(tb, m), Vector3(0.035, 1.15, 0.03), POST, 0)
					inn.obox(Transform3D(tb, m - tb.y * 0.46), Vector3(0.15, 0.40, 0.03), Kit.CK(Kit.PAINT, BRIGHT[0 if s < 0.0 else 4]), 0)
			5:                                                     # a painted cloth
				for e in 6:
					inn.obox(Transform3D(bs, m + bs.x * (e - 2.5) * 0.20), Vector3(0.20, 0.72, 0.02), Kit.CK(Kit.PLAIN, BRIGHT[(e * 2 + q) % 7]), 0)
			_:                                                     # round baskets, painted
				for e in 3:
					var s := m + bs.x * (e - 1) * 0.46 + Vector3(0, 0.08 * (e % 2), 0)
					inn.tube(s, s - out * 0.03, 0.20, 0.20, 14, STRAW_, true, true)
					inn.tube(s - out * 0.03, s - out * 0.04, 0.12, 0.12, 12, Kit.CK(Kit.PAINT, BRIGHT[(e + q) % 5]), false, true)
	for q in 4:                                                    # lanterns
		var p := c + _dir(q * PI * 0.5 + PI * 0.25) * 2.3 + Vector3(0, 2.55, 0)
		inn.tube(p + Vector3(0, 0.15, 0), p + Vector3(0, 2.2, 0), 0.008, 0.008, 3, DARK, false, false)
		inn.dome(p, Vector3(0.15, 0.17, 0.15), 10, 6, Kit.C(Kit.GLOW, 0.95, 0.62, 0.28), -PI * 0.5)
		inn.tube(p + Vector3(0, 0.15, 0), p + Vector3(0, 0.18, 0), 0.09, 0.05, 9, DARK, true, true)
	lamps_real.append([c + Vector3(0, 2.5, 0), 0.8, 8.0, Color(1.0, 0.72, 0.42)])


## A tall cone in thick courses, ragged at every edge, a little hat with a gap under it for the smoke and the light.
func _tall_roof(c: Vector3, l: Light) -> void:
	var rows := 9
	var r_top := 0.75
	var slope := (TOP - EAVE_H) / (EAVE - r_top)
	for r in rows:
		var r0 := lerpf(EAVE, r_top, float(r) / rows)
		var r1 := lerpf(EAVE, r_top, float(r + 1) / rows) - 0.06
		var h0 := EAVE_H + (EAVE - r0) * slope
		var h1 := EAVE_H + (EAVE - r1) * slope
		var many := maxi(12, int(34 * (0.35 + 0.65 * r0 / EAVE)))
		for q in many:
			var d0 := _dir((q + r * 0.5) * TAU / many)
			var d1 := _dir((q + 1 + r * 0.5) * TAU / many)
			var dm := (d0 + d1).normalized()
			var k := vis.randf_range(0.78, 1.14)
			var col := shade(LEAVES, k)
			if vis.randf() < 0.08:
				col = Color(0.42 * k, 0.46 * k, 0.20 * k, LEAVES.a)
			var nn := (dm * slope + Vector3.UP).normalized()
			var lip := vis.randf_range(0.0, 0.16)
			var o0 := c + d0 * (r0 + lip) + Vector3(0, h0 + 0.16 - lip * slope, 0)
			var o1 := c + d1 * (r0 + lip) + Vector3(0, h0 + 0.16 - lip * slope, 0)
			shell.face(o0, o1, c + d1 * r1 + Vector3(0, h1 + 0.03, 0), c + d0 * r1 + Vector3(0, h1 + 0.03, 0), col, nn)
			var dn := Vector3(0, -0.16 - vis.randf() * 0.06, 0) - dm * 0.05
			shell.face(o0, o1, o1 + dn, o0 + dn, shade(col, 0.62), dm)
			for e in (3 if r == 0 else 1):                          # loose straws
				var s := o0.lerp(o1, vis.randf()) + dn * 0.7
				var sd := (d1 - d0).normalized() * vis.randf_range(0.03, 0.07)
				shell.tri(s - sd, s + sd, s + Vector3(0, -vis.randf_range(0.14, 0.36), 0) + dm * 0.04, dm, shade(col, 0.82))
	for q in 14:                                                    # the hat
		var a := _dir(q * TAU / 14.0)
		var b := _dir((q + 1) * TAU / 14.0)
		shell.tri(c + a * 1.35 + Vector3(0, TOP + 0.10, 0), c + b * 1.35 + Vector3(0, TOP + 0.10, 0), c + Vector3(0, TOP + 1.55, 0), ((a + b) * 0.5 + Vector3.UP * 0.5).normalized(), shade(LEAVES, 0.70 + 0.1 * (q % 3)))
		shell.tri(c + a * 1.35 + Vector3(0, TOP + 0.10, 0), c + b * 1.35 + Vector3(0, TOP + 0.10, 0), c + Vector3(0, TOP + 0.9, 0), Vector3.DOWN, shade(LEAVES, 0.45))
	for q in 5:
		var a := _dir(q * TAU / 5.0)
		shell.tube(c + a * r_top + Vector3(0, TOP - 0.1, 0), c + a * (r_top + 0.05) + Vector3(0, TOP + 0.45, 0), 0.04, 0.04, 5, POST, false, false)
	shell.tube(c + Vector3(0, TOP + 1.4, 0), c + Vector3(0, TOP + 2.3, 0), 0.05, 0.02, 6, POST)
	var pk := Transform3D(Basis(Vector3.UP, 0.7), c + Vector3(0, TOP + 2.35, 0))      # a wooden parrot turns in the wind on top
	for e: Array in [[Vector3(0.30, 0.16, 0.05), Vector3(0, 0.06, 0), 0], [Vector3(0.15, 0.15, 0.05), Vector3(0.17, 0.20, 0), 1], [Vector3(0.34, 0.07, 0.04), Vector3(-0.28, -0.03, 0), 2]]:
		shell.obox(pk * Transform3D(Basis(), e[1]), e[0], Kit.CK(Kit.PAINT, BRIGHT[e[2]]), 0)
	inn.lit = l
	for q in 16:                                                   # rafters and the underside
		var a := q * TAU / 16.0
		var b := (q + 1) * TAU / 16.0
		inn.tube(c + _dir(a) * (EAVE - 0.15) + Vector3(0, EAVE_H + 0.03, 0), c + _dir(a) * r_top + Vector3(0, TOP - 0.10, 0), 0.055, 0.035, 5, POST, true, false)
		var p := func(an: float, t: float) -> Vector3: return c + _dir(an) * lerpf(EAVE, r_top, t) + Vector3(0, lerpf(EAVE_H, TOP, t) + 0.05, 0)
		for e in 3:
			var t0 := e / 3.0
			var t1 := (e + 1) / 3.0
			inn.face(p.call(a, t0), p.call(b, t0), p.call(b, t1), p.call(a, t1), Kit.C(Kit.BURLAP, 0.54, 0.44, 0.25), Vector3.DOWN - _dir((a + b) * 0.5) * 0.5)
	for e: Array in [[POSTS_R, 4.9], [1.7, 6.9]]:                  # two rings of poles hold them
		for q in 16:
			inn.tube(c + _dir(q * TAU / 16.0) * float(e[0]) + Vector3(0, e[1], 0), c + _dir((q + 1) * TAU / 16.0) * float(e[0]) + Vector3(0, e[1], 0), 0.06, 0.06, 5, shade(POST, 0.9), false, false)
	inn.lit = null
	for q in 8:                                                    # solid in eight slices, so nobody's stopped under the high middle
		var pts := PackedVector3Array()
		for a: float in [q * TAU / 8.0, (q + 1) * TAU / 8.0]:
			for e: Array in [[EAVE - 0.1, EAVE_H + 0.05], [r_top, TOP]]:
				pts.append(c + _dir(a) * float(e[0]) + Vector3(0, e[1], 0))
				pts.append(c + _dir(a) * float(e[0]) + Vector3(0, float(e[1]) + 0.16, 0))
		sol.hull(pts, "sand")
