extends RefCounted
## Steel to climb on: stairs, gratings, railings, lattice. Everything in world coordinates; it draws into `m`, puts what carries
## you into `sol` and what only stops people (railings: bullets and eyes go through) into `walls` as [centre, size, yaw].

const Kit := preload("res://scripts/line/town_kit.gd")

const GRATE := Color(0.30, 0.29, 0.27, 7 / 255.0)
const YELLOW := Color(0.70, 0.45, 0.06, 7 / 255.0)
const DARK := Color(0.12, 0.12, 0.125, 7 / 255.0)
const RAIL := 1.06
const WIDE := 4.0            # a stair tower
const DEEP := 5.8

var m: Kit.Geo
var sol: Kit.Sol
var walls: Array
var beam := DARK
var bars := YELLOW


func _init(geo: Kit.Geo, solid: Kit.Sol, edges: Array) -> void:
	m = geo
	sol = solid
	walls = edges


## A railing between two spots of the floor; it may climb.
func rail(a: Vector3, b: Vector3, stop: bool = true) -> void:
	var up := Vector3.UP
	for hh: float in [0.55, RAIL]:
		m.tube(a + up * hh, b + up * hh, 0.024, 0.024, 5, bars, true, true)
	m.tube(a + up * 0.06, b + up * 0.06, 0.035, 0.035, 4, bars, true, true)
	var n := maxi(1, roundi(a.distance_to(b) / 1.4))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		m.tube(p, p + up * RAIL, 0.026, 0.026, 5, bars, false, true)
	if not stop:
		return
	var parts := maxi(1, ceili(absf(b.y - a.y) / 1.7))              # (as few boxes as possible: nobody catches on where two meet)
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	for k in parts:
		var p := a.lerp(b, float(k) / parts)
		var q := a.lerp(b, float(k + 1) / parts)
		var lo := minf(p.y, q.y) + minf(0.4, absf(q.y - p.y) * 0.5)
		var hi := maxf(p.y, q.y) + 1.22
		walls.append([Vector3((p.x + q.x) * 0.5, (lo + hi) * 0.5, (p.z + q.z) * 0.5), Vector3(0.1, hi - lo, flat.length() / parts + 0.02), atan2(flat.x, flat.z)])


## A grating from corner to corner (the walking height is c0.y). open: sides without a railing: ["N"] all of it, or ["N", from, to] in
## metres from its west (or south) end. Sides: "N" = -Z.
func deck(c0: Vector3, c1: Vector3, open: Array = [], col: Color = GRATE) -> void:
	var x0 := minf(c0.x, c1.x)
	var x1 := maxf(c0.x, c1.x)
	var z0 := minf(c0.z, c1.z)
	var z1 := maxf(c0.z, c1.z)
	var y := c0.y
	m.box(x0, y - 0.06, z0, x1, y, z1, col)
	for e: Array in [[x0, z0, x1, z0 + 0.09], [x0, z1 - 0.09, x1, z1], [x0, z0, x0 + 0.09, z1], [x1 - 0.09, z0, x1, z1]]:
		m.box(e[0], y - 0.24, e[1], e[2], y - 0.02, e[3], beam)
	sol.box(x0, y - 0.18, z0, x1, y, z1, "metal")
	for side: String in ["N", "S", "W", "E"]:
		var ln := x1 - x0 if side in ["N", "S"] else z1 - z0
		var spans := [[0.0, ln]]
		for e: Array in open:
			if e[0] != side:
				continue
			if e.size() < 3:
				spans = []
				continue
			var left := []
			for s: Array in spans:
				if float(e[1]) > float(s[0]) + 0.02:
					left.append([s[0], minf(float(e[1]), s[1])])
				if float(e[2]) < float(s[1]) - 0.02:
					left.append([maxf(float(e[2]), s[0]), s[1]])
			spans = left
		for s: Array in spans:
			if float(s[1]) - float(s[0]) < 0.12:
				continue
			var i := 0.05
			match side:
				"N": rail(Vector3(x0 + float(s[0]), y, z0 + i), Vector3(x0 + float(s[1]), y, z0 + i))
				"S": rail(Vector3(x0 + float(s[0]), y, z1 - i), Vector3(x0 + float(s[1]), y, z1 - i))
				"W": rail(Vector3(x0 + i, y, z1 - float(s[0])), Vector3(x0 + i, y, z1 - float(s[1])))
				_: rail(Vector3(x1 - i, y, z1 - float(s[0])), Vector3(x1 - i, y, z1 - float(s[1])))


## A flight from its foot a up to b (the middle of its first and last edge), w wide. left, right: a railing there?
## turn: that much of the left one is missing at both ends (0..0.4): room to go round into the next flight.
func flight(a: Vector3, b: Vector3, w: float, left: bool = true, right: bool = true, turn: float = 0.0) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var dir := flat.normalized()
	var side := dir.cross(Vector3.UP)
	var rise := b.y - a.y
	var n := maxi(2, roundi(rise / 0.19))
	var bs := Basis(side, Vector3.UP, -dir)
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		p.y = a.y + rise * (k + 0.72) / n
		m.obox(Transform3D(bs, p - Vector3(0, 0.02, 0)), Vector3(w - 0.08, 0.04, flat.length() / n + 0.03), GRATE, 0)
	var fwd := (b - a).normalized()
	var up := side.cross(fwd)
	var tilt := Basis(side, up, -fwd)
	for s: float in [-1.0, 1.0]:
		m.obox(Transform3D(tilt, (a + b) * 0.5 + side * s * (w * 0.5 - 0.03) - up * 0.07), Vector3(0.06, 0.26, a.distance_to(b)), beam, 0)
	if right:
		rail(a + side * (w * 0.5 - 0.05), b + side * (w * 0.5 - 0.05))
	if left:
		rail(a.lerp(b, turn) - side * (w * 0.5 - 0.05), b.lerp(a, turn) - side * (w * 0.5 - 0.05))
	var pts := PackedVector3Array()
	for p: Vector3 in [a, b]:
		for s: float in [-0.5, 0.5]:
			pts.append(p + side * w * s)
			pts.append(p + side * w * s - Vector3(0, 0.16, 0))
	sol.hull(pts, "metal")


## A square steel beam from a to b.
func strut(a: Vector3, b: Vector3, s: float, col: Color, hard: bool = false) -> void:
	var fwd := (b - a).normalized()
	var ref := Vector3.UP if absf(fwd.y) < 0.95 else Vector3(0, 0, 1)
	var side := fwd.cross(ref).normalized()
	m.obox(Transform3D(Basis(side, side.cross(fwd), -fwd), (a + b) * 0.5), Vector3(s, s, a.distance_to(b)), col, 0)
	if hard:
		beam_solid(a, b, s)


func beam_solid(a: Vector3, b: Vector3, s: float) -> void:
	if absf(a.x - b.x) < 0.01 and absf(a.z - b.z) < 0.01:
		sol.cbox((a + b) * 0.5, Vector3(s, absf(b.y - a.y), s), 0.0, "metal")
		return
	var fwd := (b - a).normalized()
	var ref := Vector3.UP if absf(fwd.y) < 0.95 else Vector3(0, 0, 1)
	var side := fwd.cross(ref).normalized() * s * 0.5
	var up := side.normalized().cross(fwd) * s * 0.5
	var pts := PackedVector3Array()
	for p: Vector3 in [a, b]:
		pts.append_array(PackedVector3Array([p + side + up, p + side - up, p - side + up, p - side - up]))
	sol.hull(pts, "metal")


## A lattice girder: four long bars with zigzags between them, from a to b, w wide and h high (a and b: the middle of its underside).
func girder(a: Vector3, b: Vector3, w: float, h: float, col: Color, step: float = 2.4, th: float = 0.12) -> void:
	var fwd := (b - a).normalized()
	var side := fwd.cross(Vector3.UP).normalized() * w * 0.5
	var up := side.normalized().cross(fwd) * h
	if up.y < 0.0:
		up = -up
	for s: float in [-1.0, 1.0]:
		strut(a + side * s, b + side * s, th * 1.3, col)
		strut(a + side * s + up, b + side * s + up, th * 1.3, col)
	var n := maxi(2, roundi(a.distance_to(b) / step))
	for k in n:
		var p := a.lerp(b, float(k) / n)
		var q := a.lerp(b, float(k + 1) / n)
		for s: float in [-1.0, 1.0]:
			if k % 2 == 0:
				strut(p + side * s, q + side * s + up, th * 0.8, col)
			else:
				strut(p + side * s + up, q + side * s, th * 0.8, col)
			strut(p + side * s, p + side * s + up, th * 0.8, col)
		strut(p + side, p - side, th * 0.8, col)
		strut(p + side + up, p - side + up, th * 0.8, col)
		strut(p + side, q - side, th * 0.6, col)


## Stairs in a square tower, up from the ground in half turns of 1.5 m: x0, z1 = its south-west corner. It takes WIDE x DEEP m; the
## landings where you can get off are at its north end, every 3 m. top_east: at the top a bridge goes that far east (world x).
## off: heights (above h0) where the north side is open. Returns how far north it reaches (world z).
func tower(x0: float, z1: float, h0: float, h1: float, off: Array, top_east: float) -> float:
	var za := z1 - 1.7                                             # the south landing's north edge
	var zb := z1 - 4.1                                             # the north landing's south edge
	var zc := z1 - DEEP
	var xa := x0 + WIDE * 0.25                                     # the two flights side by side
	var xb := x0 + WIDE * 0.75
	var n := roundi((h1 - h0) / 3.0)
	for k in n:
		var h := h0 + k * 3.0
		flight(Vector3(xa, h, zb), Vector3(xa, h + 1.5, za), 1.9, true, true, 0.16)
		flight(Vector3(xb, h + 1.5, za), Vector3(xb, h + 3.0, zb), 1.9, true, true, 0.16)
		deck(Vector3(x0, h + 1.5, z1), Vector3(x0 + WIDE, 0, za), [["N"]])
		var last := k == n - 1
		var open := [["S"]] if not last else [["S", WIDE * 0.5, WIDE], ["E"]]
		if off.any(func(o: Variant) -> bool: return absf(float(o) - (k + 1) * 3.0) < 0.2):
			open.append(["N"])
		deck(Vector3(x0, h + 3.0, zb), Vector3(x0 + WIDE, 0, zc), open)
	for e: Vector2 in [Vector2(x0 + 0.02, z1 - 0.02), Vector2(x0 + WIDE - 0.02, z1 - 0.02), Vector2(x0 + 0.02, zc + 0.02), Vector2(x0 + WIDE - 0.02, zc + 0.02), Vector2(x0 + 0.02, za), Vector2(x0 + WIDE - 0.02, za), Vector2(x0 + 0.02, zb), Vector2(x0 + WIDE - 0.02, zb)]:
		m.box(e.x - 0.07, h0 - 0.2, e.y - 0.07, e.x + 0.07, h1 + 1.1, e.y + 0.07, beam)
		sol.box(e.x - 0.07, h0 - 0.2, e.y - 0.07, e.x + 0.07, h1 + 1.1, e.y + 0.07, "metal")
	for k in n:                                                    # crosses on its west and south side
		var h := h0 + k * 3.0
		for e: Array in [[Vector3(x0, h, z1), Vector3(x0, h + 3.0, zc)], [Vector3(x0, h, zc), Vector3(x0, h + 3.0, z1)], [Vector3(x0, h, z1), Vector3(x0 + WIDE, h + 3.0, z1)]]:
			if k == 0 and (e[0] as Vector3).z != (e[1] as Vector3).z:
				continue
			m.tube(e[0], e[1], 0.025, 0.025, 4, beam, false, false)
	deck(Vector3(x0 + WIDE, h1, zb), Vector3(top_east, 0, zc), [["W"], ["E"]])
	return zc


## A round-ended crawler track along z: its middle c on the ground, w wide, ln long, h high.
func crawler(c: Vector3, w: float, ln: float, h: float, col: Color) -> void:
	var r := h * 0.5
	var pts := []                                                  # its outline from the side: [z, y]
	for q in 9:
		var a := PI * 0.5 + PI * q / 8.0
		pts.append(Vector2(-ln * 0.5 + r + cos(a) * r, r + sin(a) * r))
	for q in 9:
		var a := -PI * 0.5 + PI * q / 8.0
		pts.append(Vector2(ln * 0.5 - r + cos(a) * r, r + sin(a) * r))
	for k in pts.size():
		var p: Vector2 = pts[k]
		var q: Vector2 = pts[(k + 1) % pts.size()]
		var mid := (p + q) * 0.5 - Vector2(0, r)
		var out := Vector3(0, mid.y, mid.x - clampf(mid.x, r - ln * 0.5, ln * 0.5 - r))
		m.face(c + Vector3(-w * 0.5, p.y, p.x), c + Vector3(w * 0.5, p.y, p.x), c + Vector3(w * 0.5, q.y, q.x), c + Vector3(-w * 0.5, q.y, q.x), col, out)
	for s: float in [-1.0, 1.0]:                                    # its sides, a fan each
		var o := c + Vector3(s * w * 0.5, r, 0)
		for k in pts.size():
			var p: Vector2 = pts[k]
			var q: Vector2 = pts[(k + 1) % pts.size()]
			m.tri(o, c + Vector3(s * w * 0.5, p.y, p.x), c + Vector3(s * w * 0.5, q.y, q.x), Vector3(s, 0, 0), DARK)
		var n := maxi(3, roundi(ln / 1.5))
		for k in n:
			var z := lerpf(-ln * 0.5 + r, ln * 0.5 - r, float(k) / (n - 1))
			m.tube(c + Vector3(s * (w * 0.5), r * 0.72, z), c + Vector3(s * (w * 0.5 + 0.12), r * 0.72, z), r * 0.56, r * 0.50, 14, col, false, true)
			m.tube(c + Vector3(s * (w * 0.5 + 0.12), r * 0.72, z), c + Vector3(s * (w * 0.5 + 0.18), r * 0.72, z), r * 0.18, r * 0.16, 8, YELLOW, false, true)
	var ribs := roundi((ln - h) / 0.42)                             # the plates of the track
	for k in ribs:
		var z := lerpf(-ln * 0.5 + r, ln * 0.5 - r, (k + 0.5) / ribs)
		m.box(c.x - w * 0.5 - 0.04, c.y + h - 0.02, c.z + z - 0.13, c.x + w * 0.5 + 0.04, c.y + h + 0.06, c.z + z + 0.13, DARK, 1)
	for s: float in [-1.0, 1.0]:
		for q in 7:
			var a := -PI * 0.42 + PI * 0.84 * q / 6.0
			var o := c + Vector3(0, r + sin(a) * (r + 0.02), s * (ln * 0.5 - r + cos(a) * (r + 0.02)))
			m.obox(Transform3D(Basis(Vector3.RIGHT, -a * s), o), Vector3(w + 0.08, 0.24, 0.08), DARK, 0)
	sol.cbox(c + Vector3(0, r, 0), Vector3(w, h, ln - 0.5), 0.0, "metal")
