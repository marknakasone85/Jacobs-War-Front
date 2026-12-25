extends RefCounted
## The fortress's three walls (level 5). Ring 1: a palisade of pointed logs. Ring 2: a low old wall with logs and tin on top.
## Ring 3: the old round fort, thick stone with a walk on top. A ring is a closed line of points; along it lie openings (gates
## and weak places) and between them the wall is built in pieces of about 3 m.
## Weak places are made of single stones or logs, so they can crack, hang out and fall: pieces() lists them, draw_pieces() draws
## them in a stage (0 whole but plainly weak, 1 cracked, 2 about to go).
## In here everything is in world metres; a wall's yaw turns +Z along it (like site_props.gd edge()).

const Kit := preload("res://scripts/line/town_kit.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")

const HIGH := {1: 4.7, 2: 4.3, 3: 5.0}               # how high each wall is, from the ground at its foot (3: the walk)
const THICK := {1: 0.42, 2: 0.85, 3: 2.6}
const STEP_H := 3.35                                  # the firing steps behind rings 1 and 2: how high, how deep
const STEP_D := 1.7
const WEAK_H := {"logs": 4.4, "mixed": 4.2, "stone": 4.4}
const LOG := Color(0.38, 0.29, 0.20, 2 / 255.0)
const LOG2 := Color(0.30, 0.235, 0.17, 2 / 255.0)
const ROPE := Color(0.68, 0.57, 0.36, 12 / 255.0)
const OLD := Color(0.455, 0.445, 0.385, 1 / 255.0)       # masonry
const BLOCK := Color(0.475, 0.46, 0.395, 21 / 255.0)
const PALE := Color(0.66, 0.60, 0.48, 23 / 255.0)     # fresh breaks
const DARK := Color(0.05, 0.045, 0.035, 16 / 255.0)
const TIN := Color(0.44, 0.31, 0.22, 7 / 255.0)
const PLANK := Color(0.42, 0.33, 0.23, 22 / 255.0)


# ================================================================ rings
## Points about 3 m apart, counter-clockwise from the east, in plan metres.
static func loop(ring: int, fort: Dictionary) -> PackedVector2Array:
	var c := Vector2(fort["at"][0], fort["at"][1])
	var out := PackedVector2Array()
	if ring > 1:
		var r := float(fort["rings"][ring - 2]) - float(THICK[ring]) * 0.5
		var n := roundi(TAU * r / 3.0)
		for k in n:
			out.append(c + Vector2.from_angle(TAU * k / n) * r)
		return out
	var h := Vector2(fort["half"][0], fort["half"][1])
	var cr := float(fort["corner"])
	var arcs := [[c + Vector2(h.x - cr, h.y - cr), 0.0], [c + Vector2(-h.x + cr, h.y - cr), PI * 0.5], [c + Vector2(-h.x + cr, -h.y + cr), PI], [c + Vector2(h.x - cr, -h.y + cr), PI * 1.5]]
	for q in 4:
		var n := roundi(cr * PI * 0.5 / 3.0)
		for k in n + 1:
			out.append((arcs[q][0] as Vector2) + Vector2.from_angle(float(arcs[q][1]) + PI * 0.5 * k / n) * cr)
		var a := out[-1]
		var b: Vector2 = (arcs[(q + 1) % 4][0] as Vector2) + Vector2.from_angle(arcs[(q + 1) % 4][1]) * cr
		var m := maxi(1, roundi(a.distance_to(b) / 3.0))
		for k in range(1, m):
			out.append(a.lerp(b, float(k) / m))
	return out


static func length(l: PackedVector2Array) -> float:
	var s := 0.0
	for k in l.size():
		s += l[k].distance_to(l[(k + 1) % l.size()])
	return s


## The spot s metres along, going round and round.
static func at_s(l: PackedVector2Array, s: float) -> Vector2:
	s = fposmod(s, length(l))
	for k in l.size():
		var b := l[(k + 1) % l.size()]
		var d := l[k].distance_to(b)
		if s <= d:
			return l[k].lerp(b, s / maxf(d, 0.001))
		s -= d
	return l[0]


static func near_s(l: PackedVector2Array, p: Vector2) -> float:
	var best := 1.0e9
	var at := 0.0
	var acc := 0.0
	for k in l.size():
		var b := l[(k + 1) % l.size()]
		var q := Geometry2D.get_closest_point_to_segment(p, l[k], b)
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			at = acc + q.distance_to(l[k])
		acc += l[k].distance_to(b)
	return at


## The stretches of a ring between its openings [[s, half width], ...]: [[from, to], ...]
static func stretches(l: PackedVector2Array, open: Array) -> Array:
	var ln := length(l)
	var o := open.duplicate()
	o.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	if o.is_empty():
		return [[0.0, ln]]
	var out := []
	for k in o.size():
		var a := float(o[k][0]) + float(o[k][1])
		var b := float(o[(k + 1) % o.size()][0]) - float(o[(k + 1) % o.size()][1])
		if k == o.size() - 1:
			b += ln
		if b > a + 0.05:
			out.append([a, b])
	return out


# ================================================================ pieces of wall
static func _shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


## A pointed log standing on p.
static func log_up(m: Kit.Geo, p: Vector3, h: float, r: float, lean: Vector3, col: Color, tip: float = 0.42) -> void:
	var top := p + Vector3(0, h - tip, 0) + lean * (h - tip)
	m.tube(p - Vector3(0, 0.4, 0), top, r * 1.06, r * 0.92, 7, col, false, tip <= 0.0)
	if tip > 0.0:
		m.tube(top, top + (Vector3.UP + lean) * tip, r * 0.92, 0.02, 7, _shade(col, 1.25), false, false)


## Ring 1 from a to b (feet on the ground). out = away from the fort.
static func palisade(m: Kit.Geo, near: Kit.Geo, a: Vector3, b: Vector3, out: Vector3, r: RandomNumberGenerator, base: float = 0.0, thin: bool = false) -> void:
	var ln := Vector2(b.x - a.x, b.z - a.z).length()
	var n := maxi(1, roundi(ln / (0.37 if not thin else 0.33)))
	var dir := (b - a) / ln
	var h: float = HIGH[1] if not thin else HIGH[2] - base
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n) + Vector3(0, base, 0) + out * r.randf_range(-0.04, 0.05)
		var rr := r.randf_range(0.165, 0.215) if not thin else r.randf_range(0.13, 0.175)
		log_up(m, p, h + r.randf_range(-0.22, 0.26), rr, dir * r.randf_range(-0.018, 0.018) + out * r.randf_range(-0.01, 0.015), _shade(LOG if r.randf() < 0.65 else LOG2, r.randf_range(0.82, 1.18)))
	for hh: float in ([1.15, 3.3] if not thin else [base + 0.7]):                   # rails and rope inside
		var o := -out * 0.24
		m.tube(a + o + Vector3(0, hh, 0) - dir * 0.15, b + o + Vector3(0, hh, 0) + dir * 0.15, 0.085, 0.085, 6, LOG2, true, true)
		for k in 2:
			var p := a.lerp(b, 0.25 + 0.5 * k)
			near.obox(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), p + Vector3(0, hh, 0)), Vector3(0.62, 0.17, 0.07), ROPE, 0)


## A sheet of rusty tin nailed over a gap.
static func sheet(m: Kit.Geo, p: Vector3, along: Vector3, out: Vector3, w: float, h: float, tilt: float, col: Color) -> void:
	var bs := Basis(along, Vector3.UP, out)
	if bs.determinant() < 0.0:
		bs = Basis(-along, Vector3.UP, out)
	bs = bs * Basis(Vector3(0, 0, 1), tilt)
	var n := roundi(w / 0.16)
	for k in n:
		var x0 := (float(k) / n - 0.5) * w
		var x1 := (float(k + 1) / n - 0.5) * w
		var z0 := 0.0 if k % 2 == 0 else 0.03
		var z1 := 0.03 if k % 2 == 0 else 0.0
		m.face(p + bs * Vector3(x0, h * 0.5, z0), p + bs * Vector3(x1, h * 0.5, z1), p + bs * Vector3(x1, -h * 0.5, z1), p + bs * Vector3(x0, -h * 0.5, z0), col, out + bs.x * (0.5 if k % 2 else -0.5))
		m.face(p + bs * Vector3(x0, h * 0.5, z0 - 0.01), p + bs * Vector3(x1, h * 0.5, z1 - 0.01), p + bs * Vector3(x1, -h * 0.5, z1 - 0.01), p + bs * Vector3(x0, -h * 0.5, z0 - 0.01), _shade(col, 0.7), -out)


## Ring 2: old stones to about 2 m, and what the Marshal's men put on top.
static func mended(m: Kit.Geo, near: Kit.Geo, a: Vector3, b: Vector3, out: Vector3, r: RandomNumberGenerator, k: int) -> void:
	var ln := Vector2(b.x - a.x, b.z - a.z).length()
	var dir := (b - a) / ln
	var t: float = THICK[2] * 0.5
	var stone: float = [2.0, 2.3, 1.8, 3.1, 2.1][k % 5]
	var col := _shade(OLD, r.randf_range(0.88, 1.08))
	block_wall(m, a, b, out, t, -0.6, stone, col)
	for q in 3:                                                    # loose stones on the edge
		var s := r.randf_range(0.28, 0.5)
		m.obox(Transform3D(Basis(Vector3.UP, r.randf() * TAU), a.lerp(b, r.randf_range(0.1, 0.9)) + Vector3(0, stone + s * 0.22, 0) + out * r.randf_range(-0.15, 0.2)), Vector3(s, s * 0.6, s * 0.8), _shade(OLD, r.randf_range(0.8, 1.15)), 1)
	palisade(m, near, a - out * 0.12, b - out * 0.12, out, r, stone - 0.2, true)
	if k % 3 == 1:
		sheet(m, (a + b) * 0.5 + Vector3(0, stone + 0.95, 0) + out * 0.13, dir, out, r.randf_range(1.5, 2.3), r.randf_range(1.2, 1.7), r.randf_range(-0.07, 0.07), _shade(TIN, r.randf_range(0.8, 1.2)))


## A straight stone wall: two faces and a top. t = half its thickness.
static func block_wall(m: Kit.Geo, a: Vector3, b: Vector3, out: Vector3, t: float, h0: float, h1: float, col: Color, inner: Color = Color(-1, 0, 0)) -> void:
	var up0 := Vector3(0, h0, 0)
	var up1 := Vector3(0, h1, 0)
	var o := out * t
	m.face(a + o + up1, b + o + up1, b + o * 1.12 + up0, a + o * 1.12 + up0, col, out)
	m.face(a - o + up1, b - o + up1, b - o + up0, a - o + up0, col if inner.r < 0.0 else inner, -out)
	m.face(a + o + up1, b + o + up1, b - o + up1, a - o + up1, _shade(col, 1.06), Vector3.UP)


## A round tower with flat sides, so the stones on it look like stones.
static func drum(m: Kit.Geo, c: Vector3, h0: float, h1: float, r0: float, r1: float, sides: int, col: Color, top: bool = false) -> void:
	for q in sides:
		var a := Vector3(cos(q * TAU / sides), 0, sin(q * TAU / sides))
		var b := Vector3(cos((q + 1) * TAU / sides), 0, sin((q + 1) * TAU / sides))
		m.face(c + a * r1 + Vector3(0, h1, 0), c + b * r1 + Vector3(0, h1, 0), c + b * r0 + Vector3(0, h0, 0), c + a * r0 + Vector3(0, h0, 0), col, a + b)
		if top:
			m.tri(c + a * r1 + Vector3(0, h1, 0), c + b * r1 + Vector3(0, h1, 0), c + Vector3(0, h1, 0), Vector3.UP, col)


# ================================================================ the weak places
## Everything a weak place is made of, in its own metres: x along the wall, y up from the ground, z outwards.
## [transform, size (or [radius, length] for a log), colour, is it a log]
static func pieces(make: String, wide: float, thick: float, seed_: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var out := []
	var h: float = WEAK_H[make]
	if make == "stone" or make == "mixed":
		var rows := 5 if make == "stone" else 2
		var top := h if make == "stone" else 1.9
		var y := -0.12
		for j in rows:
			var rh := top / rows * r.randf_range(0.92, 1.06)
			var x := -wide * 0.5
			var first := true
			while x < wide * 0.5 - 0.25:
				var w := r.randf_range(0.80, 1.25)
				if first and j % 2 == 1:
					w *= 0.55
				first = false
				if wide * 0.5 - (x + w) < 0.5:
					w = wide * 0.5 - x
				var out_z := r.randf_range(-0.10, 0.16) if thick < 1.5 else r.randf_range(-0.2, 0.14)
				var tilt := r.randf_range(-0.05, 0.05)
				var col := _shade(OLD if r.randf() < 0.6 else BLOCK, r.randf_range(0.78, 1.16))
				out.append([Transform3D(Basis(Vector3(0, 0, 1), tilt) * Basis(Vector3.UP, r.randf_range(-0.06, 0.06)), Vector3(x + w * 0.5, y + rh * 0.5, out_z)), Vector3(w - 0.05, rh - 0.05, minf(thick, 1.25)), col, false])
				x += w
			y += rh
	if make == "logs" or make == "mixed":
		var y0 := 0.0 if make == "logs" else 1.75
		var n := roundi(wide / 0.40)
		for k in n:
			var x := (float(k) + 0.5) / n * wide - wide * 0.5 + r.randf_range(-0.05, 0.05)
			var ln := h - y0 + r.randf_range(-0.55, 0.35)
			var lean := r.randf_range(-0.10, 0.10) * (1.0 if k > 0 and k < n - 1 else 0.3)
			var fall := r.randf_range(-0.05, 0.09)
			out.append([Transform3D(Basis(Vector3(0, 0, 1), lean) * Basis(Vector3(1, 0, 0), fall), Vector3(x - lean * ln * 0.5, y0 + ln * 0.5 - 0.15, r.randf_range(-0.05, 0.07))), Vector3(r.randf_range(0.165, 0.235), ln, 0), _shade(LOG if r.randf() < 0.5 else LOG2, r.randf_range(0.85, 1.35)), true])
	return out


static func _piece(m: Kit.Geo, xf: Transform3D, e: Array) -> void:
	var s: Vector3 = e[1]
	if e[3]:
		var a := xf * Vector3(0, -s.y * 0.5, 0)
		var b := xf * Vector3(0, s.y * 0.5 - 0.38, 0)
		m.tube(a, b, s.x * 1.05, s.x * 0.92, 7, e[2], true, false)
		m.tube(b, xf * Vector3(0, s.y * 0.5, 0), s.x * 0.92, 0.02, 7, _shade(e[2], 1.2), false, false)
	else:
		chunk(m, xf, s, e[2])


## A stone with its corners knocked off.
static func chunk(m: Kit.Geo, xf: Transform3D, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var c := minf(minf(h.x, h.y), h.z) * 0.24
	var pt := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x, y, z)
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			var q := []
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]
				p[u] = e.x * (h[u] - c)
				p[v] = e.y * (h[v] - c)
				q.append(xf * p)
			var n := Vector3.ZERO
			n[ax] = sg
			m.face(q[0], q[1], q[2], q[3], col, xf.basis * n)
			for sv: float in [-1.0, 1.0]:                            # the bevel towards v
				var a := Vector3.ZERO
				var b := Vector3.ZERO
				a[ax] = sg * h[ax]
				a[v] = sv * (h[v] - c)
				b[ax] = sg * (h[ax] - c)
				b[v] = sv * h[v]
				var a2 := a
				var b2 := b
				a[u] = -h[u] + c
				b[u] = -h[u] + c
				a2[u] = h[u] - c
				b2[u] = h[u] - c
				var nn := Vector3.ZERO
				nn[ax] = sg
				nn[v] = sv
				m.face(pt.call(a.x, a.y, a.z), pt.call(a2.x, a2.y, a2.z), pt.call(b2.x, b2.y, b2.z), pt.call(b.x, b.y, b.z), _shade(col, 1.12), xf.basis * nn)
	for k in 8:
		var s3 := Vector3(-1 if k & 1 else 1, -1 if k & 2 else 1, -1 if k & 4 else 1)
		m.tri(xf * (s3 * Vector3(h.x, h.y - c, h.z - c)), xf * (s3 * Vector3(h.x - c, h.y, h.z - c)), xf * (s3 * Vector3(h.x - c, h.y - c, h.z)), (xf.basis * s3).normalized(), _shade(col, 1.12))


## How a weak place looks: stage 0 whole (but anybody can see it won't hold), 1 cracked, 2 hanging by a thread.
static func draw_pieces(list: Array, stage: int, make: String, wide: float, thick: float, seed_: int) -> Kit.Geo:
	var m := Kit.Geo.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_ + 5
	var h: float = WEAK_H[make]
	var stone := make != "logs"
	if stone:                                                      # dark behind the joints
		m.obox(Transform3D(Basis(), Vector3(0, (h if make == "stone" else 1.9) * 0.5 - 0.1, 0)), Vector3(wide - 0.06, (h if make == "stone" else 1.9) - 0.12, minf(thick, 1.2) * 0.62), DARK, 1)
	for k in list.size():
		var e: Array = list[k]
		var xf: Transform3D = e[0]
		var dice := r.randf()
		var turn := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))
		var mid := 1.0 - absf(xf.origin.x) / (wide * 0.5)            # the middle goes first
		if stage > 0:
			var far := (0.05 if stage == 1 else 0.13) * (0.4 + mid)
			xf.origin += Vector3(turn.x * far, -absf(turn.y) * far * 0.35, turn.z * far)
			xf.basis = Basis(turn.normalized(), far * 0.9) * xf.basis
			if dice < (0.16 if stage == 1 else 0.34) * (0.5 + mid) and xf.origin.y > 0.6:      # pushed right out of the wall
				if e[3]:
					xf.basis = Basis(Vector3(1, 0, 0), (0.20 if stage == 1 else 0.42) * (1.0 if turn.z > -0.3 else -1.0)) * xf.basis
					xf.origin.z += 0.20 * stage
				else:
					xf.origin.z += (0.26 if stage == 1 else 0.44) * (1.0 if turn.z > -0.4 else -1.0)
					xf.basis = Basis(Vector3(1, 0, 0), 0.16 * stage) * xf.basis
		_piece(m, xf, e)
	var face := minf(thick, 1.25) * 0.5 + 0.19
	if stone:                                                      # cracks: dark zigzags over the stones, both sides
		for c in [3, 5, 8][stage]:
			for side: float in [-1.0, 1.0]:
				var p := Vector2(r.randf_range(-0.42, 0.42) * wide, h * r.randf_range(0.75, 1.0) if make == "stone" else 1.9)
				var w: float = [0.045, 0.075, 0.12][stage]
				for q in [6, 8, 9][stage]:
					var p2 := p + Vector2(r.randf_range(-0.34, 0.34), -r.randf_range(0.25, 0.5))
					if p2.y < 0.05 or absf(p2.x) > wide * 0.48:
						break
					m.face(Vector3(p.x - w, p.y, side * face), Vector3(p.x + w, p.y, side * face), Vector3(p2.x + w * 0.8, p2.y, side * face), Vector3(p2.x - w * 0.8, p2.y, side * face), DARK, Vector3(0, 0, side))
					p = p2
					w *= 0.9
	if make != "stone":                                            # held together with rope, and leaned on by props
		var y0 := 0.0 if make == "logs" else 1.9
		var q0 := y0 + 0.25
		var nb := 0
		while q0 < h - 1.0:                                        # old boards nailed across inside, where the logs don't meet
			if not (stage == 2 and nb % 3 == 1):
				m.obox(Transform3D(Basis(Vector3(0, 0, 1), r.randf_range(-0.05, 0.05) * (1.0 + stage)), Vector3(r.randf_range(-0.1, 0.1), q0, -0.25)), Vector3(wide - 0.1, 0.40, 0.05), _shade(LOG2, r.randf_range(0.55, 0.85)), 0)
			q0 += 0.43
			nb += 1
		for hh: float in [y0 + 0.75, h - 1.25]:
			var last := Vector3(-wide * 0.5 - 0.15, hh, 0.27)
			var n := 9
			for q in range(1, n + 1):
				var t := float(q) / n
				var sag: float = sin(t * PI) * [0.16, 0.34, 0.62][stage]
				var p := Vector3((t - 0.5) * (wide + 0.3), hh - sag + r.randf_range(-0.03, 0.03), 0.27 + 0.04 * sin(q * 2.0))
				if not (stage == 2 and q == 5):                     # one has snapped
					m.tube(last, p, 0.052, 0.052, 7, ROPE, true, true)
					if q % 2 == 0:
						m.obox(Transform3D(Basis(Vector3(0, 0, 1), 0.7 if q % 4 == 0 else -0.7), p - Vector3(0, 0, 0.02)), Vector3(0.11, 0.66, 0.12), ROPE, 0)
				last = p
		for s: float in [-1.0, 1.0]:                                # a cross of poles nailed on
			m.tube(Vector3(-s * wide * 0.42, y0 + 0.35, 0.33), Vector3(s * wide * 0.40, h - 0.9 - 0.2 * stage, 0.30), 0.075, 0.065, 6, _shade(LOG, 1.3), true, true)
	for q in [5, 11, 20][stage]:                                    # what has come off already
		var s := r.randf_range(0.10, 0.26) * (1.0 + 0.25 * stage)
		var p := Vector3(r.randf_range(-0.5, 0.5) * wide, s * 0.25, (face + r.randf_range(0.1, 0.9 + 0.35 * stage)) * (1.0 if r.randf() < 0.75 else -1.0))
		if stone:
			chunk(m, Transform3D(Basis(Vector3(r.randf(), 1, r.randf()).normalized(), r.randf() * TAU), p), Vector3(s, s * 0.7, s * 0.85), _shade(PALE, r.randf_range(0.8, 1.1)))
		else:
			m.obox(Transform3D(Basis(Vector3.UP, r.randf() * TAU), p), Vector3(s * 2.2, 0.05, 0.10), _shade(LOG, r.randf_range(1.1, 1.5)), 1)
	return m


## What lies in the gap afterwards: a low heap people walk over, broken edges, bits. Its shape for feet: ramp().
static func rubble(make: String, wide: float, thick: float, seed_: int, ends: Array) -> Kit.Geo:
	var m := Kit.Geo.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_ + 9
	var stone := make != "logs"
	var deep := thick * 0.5 + 1.5
	var earth := Color(0.42, 0.36, 0.27, 10 / 255.0) if not stone else Color(0.52, 0.47, 0.37, 23 / 255.0)
	var nx := 9
	var nz := 9
	var pt := func(i: int, j: int) -> Vector3:
		var x := (float(i) / nx - 0.5) * (wide + 1.8)
		var z := (float(j) / nz - 0.5) * deep * 2.0
		var y := ramp_h(x, z, wide, thick, ends) + sin(i * 2.1 + j * 1.7) * 0.025 - (0.06 if j == 0 or j == nz else 0.0)
		return Vector3(x, y, z)
	for i in nx:
		for j in nz:
			m.face(pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1), _shade(earth, 0.9 + 0.2 * fposmod(sin(i * 7.7 + j * 3.1) * 9.7, 1.0)), Vector3.UP)
	for q in 46:
		var x := r.randf_range(-0.55, 0.55) * wide
		var z := r.randf_range(-1.0, 1.0) * (deep + 0.5)
		var s := r.randf_range(0.12, 0.34) if absf(x) < wide * 0.38 else r.randf_range(0.28, 0.72)
		var p := Vector3(x, ramp_h(x, z, wide, thick, ends) + s * 0.12, z)
		var bs := Basis(Vector3(r.randf(), r.randf() * 2.0, r.randf()).normalized(), r.randf() * TAU)
		if stone:
			chunk(m, Transform3D(bs, p), Vector3(s, s * 0.62, s * 0.8), _shade(OLD if q % 3 else PALE, r.randf_range(0.8, 1.15)))
		else:
			var a := r.randf() * TAU
			var d := Vector3(cos(a), r.randf_range(-0.05, 0.12), sin(a)) * s * 1.7
			m.tube(p - d, p + d, r.randf_range(0.04, 0.10), r.randf_range(0.04, 0.09), 6, _shade(LOG if q % 3 else LOG2, r.randf_range(0.9, 1.5)), true, true)
	for s: float in [-1.0, 1.0]:                                    # what still stands at both sides, broken off
		if stone:
			var y := 0.0
			var k := 0
			while y < float(WEAK_H[make]) - 0.3 and (make == "stone" or y < 1.7):
				var hh := r.randf_range(0.6, 0.85)
				var w := r.randf_range(0.18, 0.62)
				chunk(m, Transform3D(Basis(Vector3(0, 0, 1), r.randf_range(-0.06, 0.06)), Vector3(s * (wide * 0.5 - w * 0.5 + 0.12), y + hh * 0.5, r.randf_range(-0.05, 0.05))), Vector3(w + 0.1, hh, minf(thick, 1.2) * 0.96), _shade(OLD if k % 2 else PALE, r.randf_range(0.85, 1.1)))
				y += hh
				k += 1
		if make != "stone":
			for q in 2:
				var y0 := 0.0 if make == "logs" else 1.6
				log_up(m, Vector3(s * (wide * 0.5 - 0.12 - q * 0.36), y0, 0), r.randf_range(0.5, 1.5) if q else r.randf_range(1.6, 3.2), 0.17, Vector3(-s * 0.10 * q, 0, 0), _shade(LOG, 1.1), 0.0)
				if make == "mixed":
					break
	return m


const RAMP := 0.30

## ends: the ground's height at its outer and its inner end.
static func ramp_h(x: float, z: float, wide: float, thick: float, ends: Array) -> float:
	var t := thick * 0.5
	var k := minf(1.0 - (absf(z) - t * 0.6) / (1.5 + t * 0.4), (wide * 0.5 + 0.9 - absf(x)) / 1.9)
	return lerpf(float(ends[0 if z > 0.0 else 1]), RAMP, clampf(k, 0.0, 1.0))


## The heap as people feel it (points of a convex shape).
static func ramp(wide: float, thick: float, ends: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var t := thick * 0.5
	for sx: float in [-1.0, 1.0]:                                   # low on all four sides: people also come along the wall
		for s: float in [-1.0, 1.0]:
			pts.append(Vector3(sx * (wide * 0.5 - 1.0), RAMP, s * t * 0.6))
			var y := float(ends[0 if s > 0.0 else 1])
			pts.append(Vector3(sx * (wide * 0.5 + 0.9), y - 0.05, s * (t + 1.5)))
			pts.append(Vector3(sx * (wide * 0.5 + 0.9), y - 0.5, s * (t + 1.5)))
	return pts
