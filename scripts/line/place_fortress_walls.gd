extends RefCounted
## The fortress's walls and gates (level 13), drawn piece by piece. The two weak places are built, crack and fall like the ones in
## Gorilla Country (place_gorilla_walls.gd does that), only of black stone: dark(). Everything here is looks and solid boxes in
## world metres; the nodes that move are made by place_fortress.gd.

const Kit := preload("res://scripts/line/town_kit.gd")
const Old := preload("res://scripts/line/place_gorilla_walls.gd")
const Stone := preload("res://scripts/line/place_fortress_look.gd")

const MASON := Color(0.265, 0.258, 0.262, 1 / 255.0)       # black field stone, mortared
const BLOCK := Color(0.300, 0.292, 0.292, 21 / 255.0)
const CAST := Stone.CAST
const CAST_DARK := Stone.CAST_DARK
const PLATE := Stone.PLATE
const PLATE_DARK := Stone.PLATE_DARK
const HAZARD := Stone.HAZARD
const STEEL := Color(0.20, 0.21, 0.225, 7 / 255.0)
const RUSTY := Color(0.33, 0.20, 0.13, 7 / 255.0)
const BLACK := Color(0.012, 0.012, 0.014, 16 / 255.0)
const LIT := Color(1.0, 0.60, 0.26, 13 / 255.0)
const RED := Color(1.0, 0.10, 0.045, 13 / 255.0)
const GREEN := Color(0.12, 1.0, 0.30, 13 / 255.0)
const PALE := Color(0.86, 0.94, 1.0, 13 / 255.0)
const BRASS := Color(0.62, 0.43, 0.13, 7 / 255.0)
const CRIMSON := Color(0.40, 0.035, 0.045, 19 / 255.0)


## Black stone instead of mossy: what place_gorilla_walls.gd built, in the colours of this island.
static func dark(m: Kit.Geo) -> Kit.Geo:
	for k in m.c.size():
		var c := m.c[k]
		var g := (c.r + c.g + c.b) / 3.0
		if g > 0.10:
			m.c[k] = Color(g * 0.62 + 0.012, g * 0.60 + 0.010, g * 0.61 + 0.014, c.a)
	return m


## A slab from corner to corner that needn't run along x or z: `a` to `b` on the ground, t thick, from h0 to h1 above them.
static func slab(m: Kit.Geo, a: Vector3, b: Vector3, t: float, h0: float, h1: float, col: Color, skip: int = 0) -> void:
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var bs := Basis(Vector3.UP, atan2(d.x, d.z))
	m.obox(Transform3D(bs, (a + b) * 0.5 + Vector3(0, (h0 + h1) * 0.5, 0)), Vector3(t, h1 - h0, d.length()), col, skip)


## The sign of the Black Meridian: a black circle and one line through it. xf: its middle, looking along +z.
static func meridian(m: Kit.Geo, xf: Transform3D, r: float, disc: Color, ring: Color, line: Color) -> void:
	var o := xf.origin
	var n := xf.basis.z.normalized()
	m.tube(o, o + n * 0.03, r, r, 36, ring, false, true)
	m.tube(o + n * 0.03, o + n * 0.045, r * 0.90, r * 0.90, 36, disc, false, true)
	m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), -0.42), Vector3(0, 0, 0.055)), Vector3(r * 0.13, r * 2.5, 0.03), line, 0)


# ================================================================ the first wall
## Ring 1 along x, from x0 to x1 (world), its outer face at z1 (south), its inner at z0: old black stone with a new concrete top.
static func old_wall(m: Kit.Geo, near: Kit.Geo, sol: Kit.Sol, x0: float, x1: float, z0: float, z1: float, foot: float, top: float, r: RandomNumberGenerator, ends: Vector2 = Vector2.ZERO) -> void:
	var mid := foot + (top - foot) * 0.70
	m.face(Vector3(x0, mid, z1), Vector3(x1, mid, z1), Vector3(x1, foot - 0.6, z1 + 0.42), Vector3(x0, foot - 0.6, z1 + 0.42), MASON, Vector3(0, 0, 1))
	m.face(Vector3(x0, mid, z0), Vector3(x1, mid, z0), Vector3(x1, foot - 0.6, z0), Vector3(x0, foot - 0.6, z0), MASON, Vector3(0, 0, -1))
	for e: Array in [[x0, -1.0, ends.x], [x1, 1.0, ends.y]]:        # its ends, where there's a gap beside it
		if float(e[2]) > 0.0:
			m.face(Vector3(e[0], mid, z1), Vector3(e[0], mid, z0), Vector3(e[0], foot - 0.6, z0), Vector3(e[0], foot - 0.6, z1 + 0.42), MASON, Vector3(e[1], 0, 0))
	m.box(x0, mid, z0 - 0.12, x1, mid + 0.22, z1 + 0.14, CAST, 0)
	m.box(x0, mid + 0.22, z0 + 0.05, x1, top, z1 - 0.10, CAST_DARK, 1)
	m.box(x0, top, z0 - 0.05, x1, top + 0.16, z1 + 0.05, CAST, 0)
	sol.box(x0, foot - 0.6, z0, x1, top + 0.16, z1, "stone")
	var ln := x1 - x0
	var n := maxi(1, roundi(ln / 5.6))
	for k in n:                                                     # buttresses, and rusty steel straps between them
		var x := lerpf(x0, x1, (k + 0.5) / n)
		var w := 0.55
		m.face(Vector3(x - w, mid - 0.2, z1 + 0.10), Vector3(x + w, mid - 0.2, z1 + 0.10), Vector3(x + w, foot - 0.6, z1 + 1.15), Vector3(x - w, foot - 0.6, z1 + 1.15), BLOCK, Vector3(0, 0.3, 1))
		for s: float in [-1.0, 1.0]:
			m.face(Vector3(x + s * w, mid - 0.2, z1), Vector3(x + s * w, mid - 0.2, z1 + 0.10), Vector3(x + s * w, foot - 0.6, z1 + 1.15), Vector3(x + s * w, foot - 0.6, z1), BLOCK, Vector3(s, 0, 0))
		sol.hull(PackedVector3Array([Vector3(x - w, mid - 0.2, z1), Vector3(x + w, mid - 0.2, z1), Vector3(x - w, foot - 0.6, z1 + 1.15), Vector3(x + w, foot - 0.6, z1 + 1.15), Vector3(x - w, foot - 0.6, z1), Vector3(x + w, foot - 0.6, z1)]), "stone")
	var bays := maxi(1, roundi(ln / 2.8))
	for k in bays:
		var x := lerpf(x0, x1, (k + 0.5) / bays)
		if r.randf() < 0.42:                                         # iron rings, stains of rust, patches of new concrete
			var hh := foot + r.randf_range(1.2, 2.8)
			near.obox(Transform3D(Basis(Vector3(0, 0, 1), r.randf_range(-0.1, 0.1)), Vector3(x, hh, z1 + 0.33 - (hh - foot) * 0.06)), Vector3(r.randf_range(0.7, 1.5), r.randf_range(0.5, 1.1), 0.10), CAST if r.randf() < 0.6 else RUSTY, 0)
	coil(near, Vector3(x0, top + 0.16, (z0 + z1) * 0.5), Vector3(x1, top + 0.16, (z0 + z1) * 0.5), 0.36, r)


## Barbed wire in a long loose coil from a to b (looks only).
static func coil(m: Kit.Geo, a: Vector3, b: Vector3, rad: float, r: RandomNumberGenerator) -> void:
	var ln := a.distance_to(b)
	var dir := (b - a) / maxf(ln, 0.01)
	var side := dir.cross(Vector3.UP).normalized()
	var steps := maxi(8, int(ln / 0.42) * 7)
	var turn := ln / 0.42 * TAU
	var last := Vector3.INF
	for k in steps + 1:
		var t := float(k) / steps
		var an := t * turn
		var p := a + dir * (t * ln) + side * cos(an) * rad + Vector3(0, rad * 0.92 + sin(an) * rad * 0.92 + 0.03 * sin(t * 40.0), 0)
		if last != Vector3.INF:
			m.tube(last, p, 0.010, 0.010, 3, STEEL, false, false)
			if k % 4 == 1 and r.randf() < 0.8:
				m.obox(Transform3D(Basis(Vector3(r.randf(), 1, r.randf()).normalized(), r.randf() * TAU), p), Vector3(0.09, 0.008, 0.008), STEEL, 0)
		last = p


# ================================================================ big plain walls get something to look at
## A terrace's front from x0 to x1 (world), looking south, z = its face, from h0 up to h1. style: 2 the barracks' ring (concrete and
## lit slits), 3 the machines' ring (steel, pipes, hatches), 4 Scorn's own (polished fins, lines of light).
static func front(m: Kit.Geo, near: Kit.Geo, x0: float, x1: float, z: float, h0: float, h1: float, style: int, r: RandomNumberGenerator, gaps: Array = []) -> void:
	var step: float = {2: 8.0, 3: 7.0, 4: 5.5}.get(style, 8.0)
	var n := maxi(1, roundi((x1 - x0) / step))
	var clear := func(a: float, b: float) -> bool:
		for g: Array in gaps:
			if b > float(g[0]) and a < float(g[1]):
				return false
		return true
	for k in n + 1:
		var x := lerpf(x0, x1, float(k) / n)
		x = clampf(x, x0 + 0.6, x1 - 0.6)
		if not clear.call(x - 0.8, x + 0.8):
			continue
		match style:
			2:                                                      # sloping buttresses with a steel shoe
				buttress(m, x, z, h0, h1 - 0.7, 1.15, 0.95, CAST)
				m.box(x - 0.62, h0 - 0.1, z + 0.80, x + 0.62, h0 + 0.35, z + 1.10, HAZARD, 1)
			3:                                                      # steel columns, a lamp on every second one
				m.box(x - 0.34, h0 - 0.2, z, x + 0.34, h1 + 0.05, z + 0.26, PLATE_DARK, 1)
				m.box(x - 0.20, h0 - 0.2, z + 0.26, x + 0.20, h1 - 0.25, z + 0.40, STEEL, 1)
				if k % 2 == 0:
					m.box(x - 0.16, h1 - 1.35, z + 0.40, x + 0.16, h1 - 0.95, z + 0.52, RED if k % 4 == 0 else LIT, 0)
			_:                                                      # a fin of polished stone with a line of light in it
				m.box(x - 0.42, h0 - 0.2, z, x + 0.42, h1 + 0.55, z + 0.85, Stone.SLAB, 1)
				m.box(x - 0.05, h0 + 0.4, z + 0.85, x + 0.05, h1 + 0.2, z + 0.87, LIT, 1)
				m.box(x - 0.46, h1 + 0.55, z - 0.05, x + 0.46, h1 + 0.68, z + 0.90, BRASS, 0)
	for k in n:
		var a := lerpf(x0, x1, float(k) / n) + 0.9
		var b := lerpf(x0, x1, float(k + 1) / n) - 0.9
		if not clear.call(a - 0.3, b + 0.3):
			continue
		match style:
			2:
				if k % 2 == 0 and h1 - h0 > 5.0:                    # slits with light behind them: there are rooms in there
					for q in 3:
						var x := lerpf(a, b, (q + 0.5) / 3.0)
						m.box(x - 0.30, h0 + 4.6, z, x + 0.30, h0 + 6.2, z + 0.10, CAST, 0)
						m.box(x - 0.13, h0 + 4.8, z + 0.10, x + 0.13, h0 + 6.0, z + 0.115, LIT, 0)
				elif k % 4 == 1:
					m.box((a + b) * 0.5 - 1.1, h0 + 1.7, z, (a + b) * 0.5 + 1.1, h0 + 3.1, z + 0.16, PLATE_DARK, 0)      # a vent
					for q in 6:
						m.obox(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3((a + b) * 0.5, h0 + 1.9 + q * 0.21, z + 0.18)), Vector3(2.0, 0.03, 0.16), STEEL, 0)
			3:
				if k % 3 == 0:
					hatch(m, Vector3((a + b) * 0.5, h0, z), 1.5, 2.2)
				elif k % 3 == 1:
					var x := lerpf(a, b, r.randf_range(0.3, 0.7))
					for q in 3:                                    # pipes that come out of the rock and go down again
						m.tube(Vector3(x + q * 0.34, h0 - 0.1, z + 0.22), Vector3(x + q * 0.34, h1 - 0.8 - q * 0.4, z + 0.22), 0.11, 0.11, 8, RUSTY if q == 1 else STEEL, false, true)
						for e: float in [0.6, 3.4, 6.2]:
							if h0 + e < h1 - 1.4:
								m.box(x + q * 0.34 - 0.15, h0 + e, z, x + q * 0.34 + 0.15, h0 + e + 0.10, z + 0.36, STEEL, 0)
			_:
				m.box(a - 0.2, h0 + (h1 - h0) * 0.62, z, b + 0.2, h0 + (h1 - h0) * 0.62 + 0.12, z + 0.10, BRASS, 0)
	# a ledge under the top, all along
	var from := x0
	for g: Array in gaps + [[x1, x1]]:
		if float(g[0]) > from + 0.1:
			match style:
				2: m.box(from, h1 - 0.55, z, g[0], h1 - 0.15, z + 0.30, CAST, 0)
				3: m.box(from, h1 - 0.40, z, g[0], h1 - 0.10, z + 0.34, HAZARD, 0)
				_: m.box(from, h1 - 0.30, z, g[0], h1 - 0.05, z + 0.42, Stone.SLAB, 0)
		from = maxf(from, float(g[1]))


## A buttress on a wall that looks south.
static func buttress(m: Kit.Geo, x: float, z: float, h0: float, h1: float, w: float, deep: float, col: Color) -> void:
	var a := w * 0.5
	m.face(Vector3(x - a, h1, z + deep * 0.22), Vector3(x + a, h1, z + deep * 0.22), Vector3(x + a, h0 - 0.3, z + deep), Vector3(x - a, h0 - 0.3, z + deep), col, Vector3(0, 0.1, 1))
	m.face(Vector3(x - a, h1 + 0.4, z), Vector3(x + a, h1 + 0.4, z), Vector3(x + a, h1, z + deep * 0.22), Vector3(x - a, h1, z + deep * 0.22), col, Vector3(0, 1, 0.4))
	for s: float in [-1.0, 1.0]:
		m.face(Vector3(x + s * a, h1 + 0.4, z), Vector3(x + s * a, h1, z + deep * 0.22), Vector3(x + s * a, h0 - 0.3, z + deep), Vector3(x + s * a, h0 - 0.3, z), col, Vector3(s, 0, 0))


## A steel door that has been shut for years. p = the middle of its threshold, on a wall that looks south.
static func hatch(m: Kit.Geo, p: Vector3, w: float, h: float) -> void:
	m.box(p.x - w * 0.5 - 0.18, p.y, p.z, p.x + w * 0.5 + 0.18, p.y + h + 0.18, p.z + 0.18, HAZARD, 1)
	m.box(p.x - w * 0.5, p.y, p.z + 0.18, p.x + w * 0.5, p.y + h, p.z + 0.24, PLATE_DARK, 1)
	m.tube(Vector3(p.x, p.y + h * 0.52, p.z + 0.24), Vector3(p.x, p.y + h * 0.52, p.z + 0.34), 0.30, 0.30, 18, STEEL, false, true)
	for q in 3:
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), q * PI / 3.0), Vector3(p.x, p.y + h * 0.52, p.z + 0.36)), Vector3(0.05, 0.56, 0.04), RUSTY, 0)


# ================================================================ gates
## A steel leaf w wide and h high, its foot in the middle of its own lower edge, looking along +z.
static func leaf(m: Kit.Geo, w: float, h: float, t: float, side: float) -> void:
	m.box(-w * 0.5, 0.0, -t * 0.5, w * 0.5, h, t * 0.5, PLATE, 0)
	for s: float in [-1.0, 1.0]:
		var z := s * (t * 0.5 + 0.05)
		for e: Array in [[-w * 0.5, 0.0, w * 0.5, 0.35], [-w * 0.5, h - 0.35, w * 0.5, h], [-w * 0.5, h * 0.5 - 0.17, w * 0.5, h * 0.5 + 0.17], [-w * 0.5, 0.35, -w * 0.5 + 0.35, h - 0.35], [w * 0.5 - 0.35, 0.35, w * 0.5, h - 0.35]]:
			m.box(e[0], e[1], z - 0.05, e[2], e[3], z + 0.05, PLATE_DARK, 0)
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), side * atan2(w - 0.7, h * 0.5 - 0.5)), Vector3(0, h * 0.26, z)), Vector3(0.22, (h * 0.5 - 0.4) * 1.45, 0.08), PLATE_DARK, 0)
		m.box(-w * 0.5, 0.36, z + 0.05 * s - 0.01, w * 0.5, 0.80, z + 0.05 * s + 0.01, HAZARD, 0)
		for q in 5:                                               # rivets as big as fists
			for e: float in [0.17, h - 0.17]:
				m.dome(Vector3(lerpf(-w * 0.5 + 0.25, w * 0.5 - 0.25, q / 4.0), e, z + s * 0.05), Vector3(0.07, 0.07, 0.04), 7, 4, STEEL, -PI * 0.5)


## The sliding gate: one block of steel, 0.5 m thick, looking along +z; its foot in the middle.
static func block(m: Kit.Geo, w: float, h: float) -> void:
	m.box(-w * 0.5, 0.0, -0.25, w * 0.5, h, 0.25, PLATE_DARK, 0)
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var hh := 0.35 + k * (h - 0.7) / 4.0
			m.box(-w * 0.5, hh - 0.14, s * 0.32 - 0.07, w * 0.5, hh + 0.14, s * 0.32 + 0.07, PLATE, 0)
		for k in 6:
			var x := lerpf(-w * 0.5 + 0.2, w * 0.5 - 0.2, k / 5.0)
			m.box(x - 0.12, 0.0, s * 0.30 - 0.06, x + 0.12, h, s * 0.30 + 0.06, STEEL, 0)
		m.box(-w * 0.5, 0.02, s * 0.40 - 0.01, w * 0.5, 0.46, s * 0.40 + 0.01, HAZARD, 0)
	meridian(m, Transform3D(Basis(), Vector3(0, h * 0.56, 0.40)), 1.35, BLACK, BRASS, BRASS)


## One half of a tunnel's door: it slides sideways.
static func half_door(m: Kit.Geo, w: float, h: float, side: float) -> void:
	m.box(-w * 0.5, 0.0, -0.18, w * 0.5, h, 0.18, PLATE_DARK, 0)
	for k in 4:
		m.box(-w * 0.5, 0.5 + k * (h - 1.0) / 3.0 - 0.10, 0.18, w * 0.5, 0.5 + k * (h - 1.0) / 3.0 + 0.10, 0.28, PLATE, 0)
	m.box(-side * w * 0.5 - 0.30, 0.0, 0.18, -side * w * 0.5 + 0.30, h, 0.24, HAZARD, 0)
	m.box(-w * 0.5, 0.0, -0.20, w * 0.5, 0.4, 0.21, HAZARD, 0)


## The mouth of a tunnel in the mountain. xf: the middle of its threshold, +z = out along the road. deep: how far it goes in.
static func tunnel(m: Kit.Geo, sol: Kit.Sol, xf: Transform3D, w: float, h: float, deep: float) -> void:
	var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	var put := func(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, c: Color, hard: bool) -> void:
		m.obox(xf * Transform3D(Basis(), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)), Vector3(x1 - x0, y1 - y0, z1 - z0), c, 0)
		if hard:
			sol.cbox(xf * Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), yaw, "concrete")
	for s: float in [-1.0, 1.0]:
		var a := s * w * 0.5
		var b := s * (w * 0.5 + 2.6)
		put.call(minf(a, b), -0.8, -deep, maxf(a, b), h + 1.9, 1.3, CAST, true)
		for q in 6:                                                # yellow and black round the mouth
			m.obox(xf * Transform3D(Basis(), Vector3(s * (w * 0.5 + 0.35), 0.55 + q * (h - 0.2) / 6.0, 1.31)), Vector3(0.70, h / 6.0 - 0.02, 0.03), HAZARD, 0)
		m.obox(xf * Transform3D(Basis(), Vector3(s * (w * 0.5 + 1.75), h * 0.52, 1.35)), Vector3(0.36, 1.7, 0.10), RED, 0)
		m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), s * -0.34), Vector3(s * (w * 0.5 + 3.1), h * 0.42, 0.7)), Vector3(1.6, h + 3.6, 1.6), CAST_DARK, 0)
		for q in 4:                                                # red strips of light going in
			m.obox(xf * Transform3D(Basis(), Vector3(s * (w * 0.5 - 0.04), h * 0.62, -1.2 - q * (deep - 1.6) / 4.0)), Vector3(0.06, 0.12, 1.1), RED, 0)
	put.call(-w * 0.5, h, -deep, w * 0.5, h + 1.9, 1.3, CAST, true)
	m.obox(xf * Transform3D(Basis(), Vector3(0, h + 0.55, 1.31)), Vector3(w, 0.62, 0.03), HAZARD, 0)
	meridian(m, xf * Transform3D(Basis(), Vector3(0, h + 1.9, 1.32)), 1.25, BLACK, PLATE, RED)
	m.obox(xf * Transform3D(Basis(), Vector3(0, h + 1.9, 0.7)), Vector3(3.6, 3.0, 1.2), CAST, 1)
	put.call(-w * 0.5, 0.0, -deep - 0.4, w * 0.5, h, -deep, BLACK, true)
