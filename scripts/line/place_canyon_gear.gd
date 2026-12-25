extends RefCounted
## Shapes that Canyon Road needs in more than one place (houses, rooms in the rock, out of doors): rugs, jars, cushions, cloth
## on poles, cables, small drones, and the things that change during the mission: aerials, racks full of drones, the steel door.
## All static; they draw into a town_kit.gd Geo or give back a node.

const Kit := preload("res://scripts/line/town_kit.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")

const STEEL := Color(0.25, 0.27, 0.28, 7 / 255.0)
const DARK := Color(0.09, 0.095, 0.10, 7 / 255.0)
const PALE := Color(0.50, 0.51, 0.49, 7 / 255.0)
const TAN := Color(0.52, 0.44, 0.31, 7 / 255.0)
const YELLOW := Color(0.70, 0.49, 0.06, 7 / 255.0)
const POLE := Color(0.36, 0.26, 0.16, 2 / 255.0)
const CLAY := Color(0.56, 0.29, 0.17, 16 / 255.0)
const RUGS := [[Color(0.40, 0.055, 0.05), Color(0.66, 0.50, 0.30), Color(0.07, 0.12, 0.24)], [Color(0.09, 0.16, 0.30), Color(0.62, 0.22, 0.10), Color(0.70, 0.58, 0.38)],
	[Color(0.50, 0.20, 0.07), Color(0.12, 0.24, 0.24), Color(0.74, 0.60, 0.40)], [Color(0.24, 0.05, 0.10), Color(0.64, 0.36, 0.11), Color(0.68, 0.56, 0.42)], [Color(0.12, 0.26, 0.25), Color(0.58, 0.12, 0.08), Color(0.72, 0.62, 0.44)]]
const SPICES := [Color(0.72, 0.42, 0.04), Color(0.55, 0.10, 0.04), Color(0.66, 0.27, 0.05), Color(0.30, 0.34, 0.10), Color(0.33, 0.18, 0.08), Color(0.72, 0.60, 0.32)]


static func _p(c: Color, kind: int = Kit.PLAIN) -> Color:
	return Color(c.r, c.g, c.b, kind / 255.0)


# ================================================================ cloth, clay, tea
## A woven rug lying in xf's own x-z plane, looking up its y. both = it's hanging: seen from behind too.
static func rug(m: Kit.Geo, xf: Transform3D, w: float, l: float, k: int, both: bool = false) -> void:
	var c: Array = RUGS[k % RUGS.size()]
	var up := xf.basis.y.normalized()
	var flat := func(x0: float, z0: float, x1: float, z1: float, col: Color, side: float, y: float) -> void:
		m.face(xf * Vector3(x0, y * side, z0), xf * Vector3(x1, y * side, z0), xf * Vector3(x1, y * side, z1), xf * Vector3(x0, y * side, z1), _p(col), up * side)
	for side: float in ([1.0, -1.0] if both else [1.0]):
		var y := 0.006
		var hw := w * 0.5
		var hl := l * 0.5
		for e: Array in [[0.0, c[0]], [0.10, c[1]], [0.15, c[2]], [0.21, c[0]]]:
			var i: float = float(e[0]) * minf(w, 1.4)
			flat.call(-hw + i, -hl + i, hw - i, hl - i, e[1], side, y)
			y += 0.0025
		var n := maxi(1, roundi((l - 0.5) / 0.62))                     # diamonds down the middle, one in another
		var r := minf(w * 0.5 - 0.27, 0.30)
		if r > 0.06:
			for q in n:
				var z := ((q + 0.5) / n - 0.5) * (l - 0.55)
				var k3 := 0
				for e: Array in [[1.0, c[1]], [0.66, c[2]], [0.34, c[0]]]:
					var s: float = r * float(e[0])
					var h := (y + k3 * 0.0022) * side
					m.face(xf * Vector3(-s, h, z), xf * Vector3(0, h, z - s), xf * Vector3(s, h, z), xf * Vector3(0, h, z + s), _p(e[1]), up * side)
					k3 += 1
		for s: float in [-1.0, 1.0]:                                   # fringes
			flat.call(-hw + 0.02, minf(s * hl, s * (hl + 0.05)), hw - 0.02, maxf(s * hl, s * (hl + 0.05)), Color(0.70, 0.62, 0.48), side, 0.004)


## Turned on a wheel: profile = [[radius, height], ...] from the foot up.
static func lathe(m: Kit.Geo, at: Transform3D, profile: Array, sides: int, col: Color) -> void:
	var l: Vector2 = m.day if m.lit == null else m.lit.light_at(at.origin + at.basis.y * float(profile[profile.size() / 2][1]))
	var way := func(k: int) -> Vector2:                                # which way the piece from ring k to the next one looks
		var p0: Array = profile[k]
		var p1: Array = profile[k + 1]
		return Vector2(float(p1[1]) - float(p0[1]), float(p0[0]) - float(p1[0])).normalized()
	for k in profile.size() - 1:
		var n: Vector2 = way.call(k)
		var n0 := n
		var n1 := n
		if k > 0:
			var o: Vector2 = way.call(k - 1)
			if o.dot(n) > 0.25:                                        # smooth, unless it's a sharp rim
				n0 = (o + n).normalized()
		if k < profile.size() - 2:
			var o: Vector2 = way.call(k + 1)
			if o.dot(n) > 0.25:
				n1 = (o + n).normalized()
		var b := m.v.size()
		for e in 2:
			var r: float = profile[k + e][0]
			var h: float = profile[k + e][1]
			var nn := n0 if e == 0 else n1
			for q in sides + 1:
				var a := (q % sides) * TAU / sides
				var d := Vector3(cos(a), 0, sin(a))
				m.v.append(at * (d * r + Vector3(0, h, 0)))
				m.n.append((at.basis * (d * nn.x + Vector3(0, nn.y, 0))).normalized())
				m.c.append(col)
				m.t.append(l)
		for q in sides:
			var a := b + q
			m.i.append_array(PackedInt32Array([a, a + sides + 2, a + sides + 1, a, a + 1, a + sides + 2]))


## kind 0 a tall jar with a neck, 1 a round pot, 2 a bowl, 3 a big store jar.
static func jar(m: Kit.Geo, p: Vector3, s: float, kind: int, col: Color = CLAY) -> void:
	var pr: Array = [
		[[0.10, 0.0], [0.19, 0.16], [0.235, 0.36], [0.20, 0.54], [0.09, 0.68], [0.085, 0.77], [0.125, 0.82], [0.10, 0.80]],
		[[0.11, 0.0], [0.22, 0.10], [0.27, 0.22], [0.23, 0.36], [0.15, 0.43], [0.18, 0.47], [0.14, 0.45]],
		[[0.08, 0.0], [0.16, 0.05], [0.24, 0.15], [0.225, 0.15], [0.10, 0.05]],
		[[0.17, 0.0], [0.30, 0.22], [0.36, 0.52], [0.31, 0.82], [0.20, 0.97], [0.22, 1.05], [0.27, 1.08], [0.20, 1.04]]][kind]
	lathe(m, Transform3D(Basis().scaled(Vector3(s, s, s)), p), pr, 12, col)
	if kind != 2:
		var top: Array = pr[-1]
		m.tube(p + Vector3(0, float(top[1]) * s - 0.02, 0), p + Vector3(0, float(top[1]) * s - 0.01, 0), float(top[0]) * s, float(top[0]) * s, 10, _p(Color(0.05, 0.035, 0.03)), false, true)


static func jar_col(g: RandomNumberGenerator) -> Color:
	var k := g.randf_range(0.80, 1.18)
	var c: Color = [CLAY, Color(0.63, 0.42, 0.27), Color(0.47, 0.20, 0.12), Color(0.68, 0.53, 0.38)][g.randi() % 4]
	return _p(Color(c.r * k, c.g * k, c.b * k))


static func cushion(m: Kit.Geo, xf: Transform3D, size: Vector3, k: int) -> void:
	var c: Array = RUGS[k % RUGS.size()]
	Rooms.bag(m, xf, size, _p(c[0]))
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0, 0)), Vector3(size.x * 0.16, size.y * 0.97, size.z * 0.98), _p(c[1]), 0)


## A brass tray on a low stand with a teapot and glasses.
static func tea(m: Kit.Geo, p: Vector3) -> void:
	var brass := Kit.C(Kit.METAL, 0.62, 0.44, 0.16)
	m.tube(p, p + Vector3(0, 0.26, 0), 0.20, 0.15, 8, Rooms.DARKOAK, false, false)
	m.tube(p + Vector3(0, 0.26, 0), p + Vector3(0, 0.285, 0), 0.36, 0.37, 18, brass, true, true)
	lathe(m, Transform3D(Basis(), p + Vector3(0.05, 0.285, 0)), [[0.05, 0.0], [0.085, 0.05], [0.075, 0.12], [0.035, 0.17], [0.045, 0.19], [0.012, 0.23]], 10, Kit.C(Kit.METAL, 0.66, 0.64, 0.60))
	m.tube(p + Vector3(0.12, 0.35, 0), p + Vector3(0.22, 0.45, 0), 0.016, 0.009, 5, Kit.C(Kit.METAL, 0.66, 0.64, 0.60))
	for q in 4:
		var a := q * 1.1 + 2.0
		var c := p + Vector3(cos(a) * 0.24, 0.285, sin(a) * 0.24)
		m.tube(c, c + Vector3(0, 0.075, 0), 0.022, 0.028, 7, _p(Color(0.46, 0.18, 0.05)), false, true)


## A sack with its top rolled down and a heap in it.
static func spice(m: Kit.Geo, p: Vector3, k: int, g: RandomNumberGenerator) -> void:
	lathe(m, Transform3D(Basis(Vector3.UP, g.randf() * TAU), p), [[0.24, 0.0], [0.29, 0.10], [0.28, 0.34], [0.31, 0.42], [0.33, 0.45], [0.30, 0.49], [0.25, 0.46]], 11, Kit.C(Kit.BURLAP, 0.58, 0.48, 0.33))
	m.tube(p + Vector3(0, 0.43, 0), p + Vector3(0, 0.63, 0), 0.26, 0.015, 11, _p(SPICES[k % SPICES.size()]), false, false)


## Cloth between four points (in order round it), sagging in the middle; seen from both sides.
static func canopy(m: Kit.Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, sag: float, col: Color, nu: int = 6, nv: int = 4) -> void:
	var pt := func(i: int, j: int) -> Vector3:
		var u := float(i) / nu
		var v := float(j) / nv
		var p := a.lerp(b, u).lerp(d.lerp(c, u), v)
		p.y -= sag * (1.0 - pow(absf(u * 2.0 - 1.0), 2.0)) * (0.35 + 0.65 * (1.0 - pow(absf(v * 2.0 - 1.0), 2.0))) + sag * 0.12 * sin(u * 19.0 + v * 7.0)
		return p
	var keep := m.day
	for i in nu:
		for j in nv:
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			m.day = keep
			m.face(q[0], q[1], q[2], q[3], col, Vector3.UP)
			m.day = Vector2(0.62, 0.0) if m.lit == null else keep
			m.face(q[0], q[1], q[2], q[3], col, Vector3.DOWN)
	m.day = keep


static func cable(m: Kit.Geo, a: Vector3, b: Vector3, sag: float, r: float = 0.022, n: int = 8, col: Color = Color(0.03, 0.03, 0.035, 16 / 255.0)) -> void:
	var last := a
	for q in range(1, n + 1):
		var t := float(q) / n
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		m.tube(last, p, r, r, 5, col, false, false)
		last = p


# ================================================================ drones
## A small one, about `s` metres across, facing -Z.
static func drone(m: Kit.Geo, xf: Transform3D, s: float, burnt: bool = false) -> void:
	var body := Kit.C(Kit.PLAIN, 0.10, 0.11, 0.12) if not burnt else Kit.C(Kit.PLAIN, 0.025, 0.022, 0.02)
	var arm := Kit.C(Kit.PLAIN, 0.17, 0.18, 0.18) if not burnt else body
	var b := func(c: Vector3, z: Vector3, col: Color, skip: int) -> void: m.obox(xf * Transform3D(Basis(), c * s), z * s, col, skip)
	b.call(Vector3(0, 0.12, 0), Vector3(0.22, 0.10, 0.36), body, 0)
	b.call(Vector3(0, 0.18, 0.03), Vector3(0.15, 0.05, 0.22), arm, 0)
	b.call(Vector3(0, 0.07, -0.17), Vector3(0.10, 0.08, 0.08), Kit.C(Kit.PLAIN, 0.02, 0.02, 0.025), 0)
	if not burnt:
		b.call(Vector3(0, 0.07, -0.215), Vector3(0.045, 0.045, 0.012), Kit.C(Kit.GLOW, 0.65, 0.06, 0.03), 0)
	for q in 4:
		var sx := -1.0 if q % 2 == 0 else 1.0
		var sz := -1.0 if q < 2 else 1.0
		var e := xf * (Vector3(sx * 0.36, 0.15, sz * 0.34) * s)
		m.tube(xf * (Vector3(sx * 0.08, 0.13, sz * 0.10) * s), e, 0.022 * s, 0.018 * s, 5, arm, false, false)
		m.tube(e - xf.basis.y * 0.03 * s, e + xf.basis.y * 0.05 * s, 0.04 * s, 0.034 * s, 7, body, true, true)
		if not burnt or q == 1:
			m.obox(Transform3D(xf.basis * Basis(Vector3.UP, 0.6 + q * 1.3), e + xf.basis.y * 0.06 * s), Vector3(0.40, 0.008, 0.035) * s, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.055), 0)
		b.call(Vector3(sx * 0.10, 0.03, sz * 0.12), Vector3(0.02, 0.09, 0.02), arm, 3)


## Four shelves of them, 5.2 m long, 1.3 m deep: "Mesh" as it stands, "Wreck" after the bang. Its long side looks to +Z and -Z.
static func rack_node(k: int) -> Node3D:
	var n := Node3D.new()
	for w in 2:
		var burnt := w == 1
		var m := Kit.Geo.new()
		var post := YELLOW if not burnt else DARK
		var g := RandomNumberGenerator.new()
		g.seed = 40 + k
		var tilt := func(h: float) -> float: return 0.0 if not burnt else h * h * 0.035
		for x: float in [-2.55, 0.0, 2.55]:
			for z: float in [-0.6, 0.6]:
				m.tube(Vector3(x, 0, z), Vector3(x + tilt.call(2.7), 2.7 if not burnt or x < 1.0 else 1.5, z), 0.045, 0.045, 5, post, false, true)
		for s in 4:
			var h := 0.32 + s * 0.72
			var bs := Basis(Vector3(0, 0, 1), 0.0 if not burnt else [0.02, -0.10, 0.16, -0.22][s])
			if burnt and s == 3:
				h = 1.35
			m.obox(Transform3D(bs, Vector3(tilt.call(h), h, 0)), Vector3(5.2, 0.05, 1.25), STEEL if not burnt else DARK, 0)
			for q in 6:
				var x := -2.15 + q * 0.86
				if not burnt:
					if s == 3 and q == k % 6:
						continue
					drone(m, Transform3D(Basis(Vector3.UP, g.randf_range(-0.12, 0.12) + (0.0 if k % 2 == 0 else PI)), Vector3(x, h + 0.03, g.randf_range(-0.05, 0.05))), 0.92)
				elif g.randf() < 0.55:
					drone(m, Transform3D(Basis(Vector3(g.randf() - 0.5, 0.6, g.randf() - 0.5).normalized(), g.randf() * TAU), Vector3(x + tilt.call(h), h + 0.12 + x * bs.x.y, g.randf_range(-0.3, 0.3))), 0.85, true)
		if burnt:
			for q in 9:                                                 # and some on the floor
				drone(m, Transform3D(Basis(Vector3(g.randf() - 0.5, 0.4, g.randf() - 0.5).normalized(), g.randf() * TAU), Vector3(g.randf_range(-3.0, 3.0), 0.08, g.randf_range(-1.5, 1.5))), 0.8, true)
			for e: Array in [[2.7, 0.30, 0.25, 0.21], [2.0, 0.20, 0.165, 0.14], [1.2, 0.10, 0.085, 0.075]]:      # soot, ragged at the edge
				var n_ := 26
				var last := Vector3.ZERO
				var first := Vector3.ZERO
				for q in n_ + 1:
					var a := q * TAU / n_
					var r := float(e[0]) * g.randf_range(0.72, 1.08)
					var p := Vector3(cos(a) * r * 1.15, 0.004 + (2.7 - float(e[0])) * 0.002, sin(a) * r * 0.78)
					if q == 0:
						first = p
					elif q == n_:
						p = first
					if q > 0:
						m.tri(Vector3(0, p.y, 0), last, p, Vector3.UP, Kit.C(Kit.CONCRETE, e[1], e[2], e[3]))
					last = p
		else:
			for x: float in [-1.3, 1.3]:                                # a charging lead and a green light for each half
				m.obox(Transform3D(Basis(), Vector3(x, 2.72, 0)), Vector3(1.1, 0.10, 0.22), DARK, 0)
				m.obox(Transform3D(Basis(), Vector3(x, 2.66, 0.12)), Vector3(0.7, 0.03, 0.02), Kit.C(Kit.GLOW, 0.05, 0.75, 0.25), 0)
		var mi := MeshInstance3D.new()
		mi.name = "Wreck" if burnt else "Mesh"
		mi.mesh = m.mesh(Kit.material())
		mi.visible = not burnt
		n.add_child(mi)
	return n


# ================================================================ the aerials
const MAST := 13.0

## A lattice mast with panels and a dish, 13 m high: "Tip" turns about its foot when it falls. The base stays.
static func aerial_node(k: int) -> Node3D:
	var n := Node3D.new()
	var b := Kit.Geo.new()
	b.box(-0.75, 0.0, -0.75, 0.75, 0.16, 0.75, Kit.C(Kit.CONCRETE, 0.55, 0.47, 0.40))
	b.obox(Transform3D(Basis(), Vector3(1.15, 0.5, 0.2)), Vector3(0.6, 0.95, 0.45), TAN, 0)                 # its box
	b.obox(Transform3D(Basis(), Vector3(1.15, 0.62, 0.43)), Vector3(0.44, 0.5, 0.012), DARK, 0)
	b.obox(Transform3D(Basis(), Vector3(1.03, 0.78, 0.44)), Vector3(0.05, 0.05, 0.012), Kit.C(Kit.GLOW, 0.08, 0.8, 0.2), 0)
	cable(b, Vector3(0.9, 0.3, 0.2), Vector3(0.2, 0.2, 0.1), 0.05, 0.03, 4)
	var bm := MeshInstance3D.new()
	bm.name = "Base"
	bm.mesh = b.mesh(Kit.material())
	n.add_child(bm)
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position = Vector3(0, 0.16, 0)
	n.add_child(tip)
	var m := Kit.Geo.new()
	var r := 0.30
	var red := Kit.C(Kit.METAL, 0.56, 0.12, 0.07)
	var white := Kit.C(Kit.METAL, 0.72, 0.70, 0.66)
	var leg := func(q: int, y: float) -> Vector3:
		var a := q * TAU / 3.0 + 0.4
		var rr := lerpf(r, 0.17, y / MAST)
		return Vector3(cos(a) * rr, y, sin(a) * rr)
	for s in 13:
		var y0 := float(s) * MAST / 13.0
		var y1 := float(s + 1) * MAST / 13.0
		var c := red if (s / 2) % 2 == 0 else white
		for q in 3:
			m.tube(leg.call(q, y0), leg.call(q, y1), 0.032, 0.032, 5, c, false, false)
			m.tube(leg.call(q, y0), leg.call((q + 1) % 3, y1), 0.013, 0.013, 4, c, false, false)
			m.tube(leg.call(q, y1), leg.call((q + 1) % 3, y1), 0.013, 0.013, 4, c, false, false)
	for q in 3:                                                         # three flat panels round the top, a dish below them, a whip on it
		var a := q * TAU / 3.0 + 1.0
		var d := Vector3(cos(a), 0, sin(a))
		m.obox(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), Vector3(0, 11.5, 0) + d * 0.42), Vector3(0.30, 1.7, 0.12), Kit.C(Kit.PLAIN, 0.66, 0.66, 0.63), 0)
		m.tube(Vector3(0, 11.2, 0), Vector3(0, 11.2, 0) + d * 0.38, 0.02, 0.02, 4, STEEL)
	var look := Basis(Vector3.UP, 0.7 + k * 2.1)
	lathe(m, Transform3D(look * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 9.3, 0) + look * Vector3(0, 0, 0.35)), [[0.0, 0.0], [0.30, 0.05], [0.55, 0.16], [0.72, 0.31], [0.74, 0.31], [0.56, 0.13], [0.30, 0.02], [0.0, -0.03]], 18, Kit.C(Kit.PLAIN, 0.68, 0.67, 0.63))
	m.tube(Vector3(0, 9.3, 0) + look * Vector3(0, 0, 0.35), Vector3(0, 9.3, 0) + look * Vector3(0, 0, 0.92), 0.016, 0.03, 5, STEEL)
	m.tube(Vector3(0, MAST, 0), Vector3(0, MAST + 1.9, 0), 0.02, 0.008, 5, DARK)
	m.dome(Vector3(0, MAST + 0.06, 0), Vector3(0.09, 0.11, 0.09), 8, 4, Kit.C(Kit.GLOW, 0.95, 0.07, 0.03), -PI * 0.5)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Kit.material())
	tip.add_child(mi)
	return n


## The wires that hold it up, from two thirds of its height to `feet`, and a cable to `lead` (in the aerial's own space). They
## go when it falls.
static func guys(feet: Array, lead := Vector3.INF, sag := 3.0) -> MeshInstance3D:
	var m := Kit.Geo.new()
	if lead != Vector3.INF:                                            # and its long cable across to the cliff
		cable(m, Vector3(0, 10.6, 0), lead, sag, 0.028, 18)
	for f: Vector3 in feet:
		m.tube(f, Vector3(0, 9.0, 0), 0.012, 0.012, 4, DARK, false, false)
		m.tube(f - Vector3(0, 0.15, 0), f + Vector3(0, 0.12, 0), 0.05, 0.04, 6, STEEL, false, true)
	var mi := MeshInstance3D.new()
	mi.name = "Guys"
	mi.mesh = m.mesh(Kit.material())
	return mi


# ================================================================ the steel door
## One plate of the hangar's door, w x h metres and 0.5 thick, its middle at the origin.
static func plate(m: Kit.Geo, xf: Transform3D, w: float, h: float, stripes: bool) -> void:
	m.obox(xf, Vector3(w - 0.03, h - 0.03, 0.42), Kit.C(Kit.METAL, 0.30, 0.31, 0.28), 0)
	for s: float in [-1.0, 1.0]:
		m.obox(xf * Transform3D(Basis(), Vector3(0, 0, s * 0.235)), Vector3(w - 0.40, h - 0.40, 0.05), Kit.C(Kit.METAL, 0.37, 0.37, 0.32), 0)
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			m.tube(xf * Vector3(e.x * (w * 0.5 - 0.12), e.y * (h * 0.5 - 0.12), s * 0.20), xf * Vector3(e.x * (w * 0.5 - 0.12), e.y * (h * 0.5 - 0.12), s * 0.255), 0.05, 0.05, 7, STEEL, true, true)
		if stripes:
			for q in 6:
				if q % 2 == 0:
					m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), 0.0), Vector3((q - 2.5) * w / 6.0, 0, s * 0.27)), Vector3(w / 6.0, 0.34, 0.02), YELLOW, 0)
				else:
					m.obox(xf * Transform3D(Basis(), Vector3((q - 2.5) * w / 6.0, 0, s * 0.27)), Vector3(w / 6.0, 0.34, 0.02), DARK, 0)
