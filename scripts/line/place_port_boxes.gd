extends RefCounted
## Shipping containers for the container port: 12.2 or 6.1 m long, 2.44 m wide, 2.6 m high. Only the faces somebody can see are
## drawn. Many carry the name and the picture of a company nobody has ever heard of. Everything goes into meshes with the
## material of place_port_look.gd boxes(). Safe on a worker thread.
##   box(m, mn, xf, ln, who, age, hide, named)  one closed box: xf = the middle of its floor, x along it, its doors at +x
##   tube(m, mn, sol, xf, ln, who, age, ends)   one you can walk into or through
## m gets the steel, mn the paint and the locking bars: two meshes, because the second needs no shadow.

const Kit := preload("res://scripts/line/town_kit.gd")
const Paint := preload("res://scripts/line/place_port_look.gd")

const H := 2.6
const W := 2.44
const PZ := 1              # faces that aren't drawn
const NZ := 2
const PX := 4
const NX := 8
const TOP := 16
const UNDER := 32

const CREAM := Color(0.92, 0.90, 0.84)
## [name, paint, letters, picture, the picture's colour]. "" = no name.
const FIRMS := [
	["KOALA KARGO", Color(0.07, 0.38, 0.20), CREAM, "koala", CREAM],
	["WOBBLY LINE", Color(0.04, 0.22, 0.54), CREAM, "wave", Color(0.45, 0.78, 0.92)],
	["BENDY BANANA CO.", Color(0.95, 0.68, 0.06), Color(0.10, 0.28, 0.15), "banana", Color(0.10, 0.28, 0.15)],
	["GRUMPY WOMBAT", Color(0.60, 0.17, 0.07), Color(0.95, 0.80, 0.55), "star", Color(0.95, 0.80, 0.55)],
	["SLEEPY CROC", Color(0.03, 0.44, 0.44), Color(0.96, 0.82, 0.25), "croc", Color(0.96, 0.82, 0.25)],
	["MOONBEAM", Color(0.07, 0.10, 0.28), Color(0.96, 0.90, 0.62), "moon", Color(0.96, 0.90, 0.62)],
	["THUD & SONS", Color(0.76, 0.07, 0.05), CREAM, "arrow", CREAM],
	["POLKA DOT", Color(0.90, 0.89, 0.85), Color(0.82, 0.12, 0.36), "dots", Color(0.82, 0.12, 0.36)],
	["UPSIDE DOWN FREIGHT", Color(0.93, 0.36, 0.03), CREAM, "arrow", CREAM],
	["PELICAN POST", Color(0.20, 0.58, 0.82), CREAM, "gull", CREAM],
	["BIG FISH", Color(0.89, 0.89, 0.86), Color(0.05, 0.26, 0.58), "fish", Color(0.90, 0.36, 0.08)],
	["SUNNY SIDE UP", Color(0.90, 0.89, 0.84), Color(0.90, 0.40, 0.04), "sun", Color(0.95, 0.66, 0.05)],
	["JELLY DIAMOND", Color(0.36, 0.13, 0.42), Color(0.92, 0.86, 0.95), "diamond", Color(0.92, 0.86, 0.95)],
	["", Color(0.62, 0.20, 0.08), CREAM, "", CREAM],
	["", Color(0.05, 0.30, 0.50), CREAM, "", CREAM],
	["", Color(0.12, 0.42, 0.24), CREAM, "", CREAM],
	["", Color(0.94, 0.42, 0.05), CREAM, "", CREAM],
	["", Color(0.80, 0.10, 0.07), CREAM, "", CREAM],
	["", Color(0.40, 0.44, 0.46), CREAM, "", CREAM],
	["FRAGILE", Color(0.96, 0.82, 0.10), Color(0.70, 0.06, 0.05), "glass", Color(0.70, 0.06, 0.05)],        # what hangs from the cranes
]
const FRAGILE := 19


static func _k(c: Color, kind: int) -> Color:
	return Color(c.r, c.g, c.b, kind / 255.0)


## A flat piece in the box's own space; `out` = where it looks.
static func _q(m: Kit.Geo, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, col: Color) -> void:
	m.face(xf * a, xf * b, xf * c, xf * d, col, xf.basis * out)


static func box(m: Kit.Geo, mn: Kit.Geo, xf: Transform3D, ln: float, who: int, age: float, hide: int = 0, named: bool = true, plain: bool = false) -> void:
	var f: Array = FIRMS[who]
	var c: Color = f[1]
	c = Color(c.r * (0.90 + 0.16 * age), c.g * (0.90 + 0.16 * age), c.b * (0.90 + 0.16 * age))
	m.day = Vector2(1.0, age)
	mn.day = m.day
	var x := ln * 0.5
	var z := W * 0.5
	var lx := absf(xf.basis.x.x) > 0.5
	if not hide & TOP:
		_q(m, xf, Vector3(-x, H, -z), Vector3(x, H, -z), Vector3(x, H, z), Vector3(-x, H, z), Vector3.UP, _k(c, Paint.TOP_X if lx else Paint.TOP_Y))
	if not hide & UNDER:
		_q(m, xf, Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, -z), Vector3.DOWN, _k(c * 0.6, Paint.FLAT))
	for s: float in [1.0, -1.0]:
		if hide & (PZ if s > 0.0 else NZ):
			continue
		var tr := xf * Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0, 0, z * s))
		_face(m, tr, x, c, true, plain)
		if named and not plain:
			_name(mn, tr * Transform3D(Basis(), Vector3(0, 0, -0.028)), f, ln)
	for s: float in [1.0, -1.0]:
		if hide & (PX if s > 0.0 else NX):
			continue
		var tr := xf * Transform3D(Basis(Vector3.UP, PI * 0.5 * s), Vector3(x * s, 0, 0))
		if s < 0.0:
			_face(m, tr, z, c, true, plain)
		else:
			_face(m, tr, z, c, false, plain)
			if not plain:
				_doors(mn, tr, c, age)
	m.day = Vector2(1.0, 0.0)
	mn.day = m.day


## One side: frame, inset panel, cast corners. tr: x along it, y up, z out; x0 = half its length.
static func _face(m: Kit.Geo, tr: Transform3D, x0: float, c: Color, ribbed: bool, plain: bool) -> void:
	var z := Vector3(0, 0, 1)
	var fl := _k(Color(c.r * 0.86, c.g * 0.86, c.b * 0.86), Paint.FLAT)
	if plain:
		_q(m, tr, Vector3(-x0, H, 0), Vector3(x0, H, 0), Vector3(x0, 0, 0), Vector3(-x0, 0, 0), z, _k(c, Paint.SIDE))
		return
	var i := -0.036
	var a := x0 - 0.15
	var b0 := 0.16
	var b1 := H - 0.11
	_q(m, tr, Vector3(-a, b1, i), Vector3(a, b1, i), Vector3(a, b0, i), Vector3(-a, b0, i), z, _k(c, Paint.SIDE if ribbed else Paint.FLAT))
	_q(m, tr, Vector3(-x0, H, 0), Vector3(x0, H, 0), Vector3(x0, b1, 0), Vector3(-x0, b1, 0), z, fl)
	_q(m, tr, Vector3(-x0, b0, 0), Vector3(x0, b0, 0), Vector3(x0, 0, 0), Vector3(-x0, 0, 0), z, fl)
	_q(m, tr, Vector3(-x0, b1, 0), Vector3(-a, b1, 0), Vector3(-a, b0, 0), Vector3(-x0, b0, 0), z, fl)
	_q(m, tr, Vector3(a, b1, 0), Vector3(x0, b1, 0), Vector3(x0, b0, 0), Vector3(a, b0, 0), z, fl)
	var d := m.day
	m.day = Vector2(0.62, d.y)
	_q(m, tr, Vector3(-a, b1, i), Vector3(-a, b1, 0), Vector3(a, b1, 0), Vector3(a, b1, i), Vector3.DOWN, fl)
	_q(m, tr, Vector3(-a, b0, 0), Vector3(-a, b0, i), Vector3(a, b0, i), Vector3(a, b0, 0), Vector3.UP, fl)
	_q(m, tr, Vector3(-a, b1, i), Vector3(-a, b1, 0), Vector3(-a, b0, 0), Vector3(-a, b0, i), Vector3.RIGHT, fl)
	_q(m, tr, Vector3(a, b1, 0), Vector3(a, b1, i), Vector3(a, b0, i), Vector3(a, b0, 0), Vector3.LEFT, fl)
	m.day = d
	var dk := _k(Color(c.r * 0.5, c.g * 0.5, c.b * 0.5), Paint.FLAT)
	for sx: float in [-1.0, 1.0]:
		for hh: float in [0.0, H - 0.12]:
			var u := sx * (x0 - 0.09)
			_q(m, tr, Vector3(u - 0.09, hh + 0.12, 0.006), Vector3(u + 0.09, hh + 0.12, 0.006), Vector3(u + 0.09, hh, 0.006), Vector3(u - 0.09, hh, 0.006), z, dk)


## Two doors: the gap between them, four locking bars with their handles, a plate of numbers.
static func _doors(m: Kit.Geo, tr: Transform3D, c: Color, age: float) -> void:
	var steel := _k(Color(0.62, 0.62, 0.58), Paint.FLAT)
	var z := Vector3(0, 0, 1)
	_q(m, tr, Vector3(-0.012, H - 0.12, -0.030), Vector3(0.012, H - 0.12, -0.030), Vector3(0.012, 0.16, -0.030), Vector3(-0.012, 0.16, -0.030), z, _k(c * 0.25, Paint.RUBBER))
	for x: float in [-0.86, -0.34, 0.34, 0.86]:
		m.obox(tr * Transform3D(Basis(), Vector3(x, H * 0.5, 0.0)), Vector3(0.036, H - 0.10, 0.045), steel, 3 | 32)
		m.obox(tr * Transform3D(Basis(), Vector3(x + (0.13 if x < 0.0 else -0.13), 1.02, 0.022)), Vector3(0.30, 0.035, 0.02), steel, 32)
	var ink := _k(CREAM, Paint.FLAT)
	Paint.text(m, tr * Transform3D(Basis(), Vector3(0.60, 2.20, -0.030)), "PORT", 0.105, ink, 1.0, 0.0, m.day)
	Paint.text(m, tr * Transform3D(Basis(), Vector3(0.60, 2.05, -0.030)), "%03d %d" % [int(age * 900.0) + 80, int(age * 77.0) % 10], 0.105, ink, 1.0, 0.0, m.day)


static func _name(m: Kit.Geo, tr: Transform3D, f: Array, ln: float) -> void:
	var nm: String = f[0]
	if nm == "":
		return
	var ink := _k(f[2], Paint.PRINT)
	var pic := _k(f[4], Paint.PRINT)
	if nm.begins_with("UPSIDE"):
		tr = tr * Transform3D(Basis(Vector3(0, 0, 1), PI), Vector3(0, H, 0))
	var mid := H * 0.5 + 0.02
	if ln > 9.0:
		var size := 0.98
		var wd := Paint.width(nm, size, 1.12)
		var st := 1.12 * minf(1.0, 8.4 / wd)
		wd = Paint.width(nm, size, st)
		var x := -(wd + 2.1) * 0.5
		Paint.picture(m, tr * Transform3D(Basis(), Vector3(x + 0.85, mid, 0)), str(f[3]), 1.75, 1.75, pic, m.day)
		if f[3] == "koala":
			Paint.picture(m, tr * Transform3D(Basis(), Vector3(x + 0.85, mid, 0.004)), "koala_face", 1.75, 1.75, _k(f[1], Paint.PRINT), m.day)
		Paint.text(m, tr * Transform3D(Basis(), Vector3(x + 2.1 + wd * 0.5, mid, 0)), nm, size, ink, st, 0.0 if hash(nm) % 3 else 0.18, m.day)
	else:
		var words := nm.split(" ")
		var a := " ".join(words.slice(0, maxi(1, words.size() - 1)))
		var b := words[words.size() - 1] if words.size() > 1 else ""
		Paint.picture(m, tr * Transform3D(Basis(), Vector3(-1.95, mid, 0)), str(f[3]), 1.45, 1.45, pic, m.day)
		if f[3] == "koala":
			Paint.picture(m, tr * Transform3D(Basis(), Vector3(-1.95, mid, 0.004)), "koala_face", 1.45, 1.45, _k(f[1], Paint.PRINT), m.day)
		for e: Array in ([[a, 0.36], [b, -0.36]] if b != "" else [[a, 0.0]]):
			var size := 0.56 if b != "" else 0.66
			var st := minf(1.1, 3.5 / maxf(Paint.width(e[0], size), 0.1))
			Paint.text(m, tr * Transform3D(Basis(), Vector3(0.85, mid + float(e[1]), 0)), e[0], size, ink, st, 0.0, m.day)


## A box without its doors: `ends` bit 1 = open at +x, bit 2 = open at -x. hide as in box().
static func tube(m: Kit.Geo, mn: Kit.Geo, sol: Kit.Sol, xf: Transform3D, ln: float, who: int, age: float, ends: int, hide: int = 0) -> void:
	box(m, mn, xf, ln, who, age, hide | (PX if ends & 1 else 0) | (NX if ends & 2 else 0), true)
	var c: Color = FIRMS[who][1]
	var x := ln * 0.5
	var z := W * 0.5
	var iz := z - 0.075
	var top := H - 0.13
	var fl := 0.06
	var n := 4                                                       # (in pieces, so the light can fall off inwards)
	var inside := _k(Color(c.r * 0.5 + 0.20, c.g * 0.5 + 0.20, c.b * 0.5 + 0.18), Paint.SIDE)
	for q in n:
		var a := lerpf(-x, x, float(q) / n)
		var b := lerpf(-x, x, float(q + 1) / n)
		var lit := func(p: float) -> float:
			var l := 0.10
			if ends & 1:
				l += 0.75 / (1.0 + pow((x - p) * 0.55, 2.0))
			if ends & 2:
				l += 0.75 / (1.0 + pow((x + p) * 0.55, 2.0))
			return minf(l, 0.95)
		var la := Vector2(lit.call(a), age)
		var lb := Vector2(lit.call(b), age)
		for e: Array in [
				[Vector3(a, top, -iz), Vector3(b, top, -iz), Vector3(b, fl, -iz), Vector3(a, fl, -iz), Vector3(0, 0, 1), inside, [la, lb, lb, la]],
				[Vector3(b, top, iz), Vector3(a, top, iz), Vector3(a, fl, iz), Vector3(b, fl, iz), Vector3(0, 0, -1), inside, [lb, la, la, lb]],
				[Vector3(a, fl, -iz), Vector3(b, fl, -iz), Vector3(b, fl, iz), Vector3(a, fl, iz), Vector3.UP, _k(Color(0.50, 0.38, 0.25), Paint.PLY), [la, lb, lb, la]],
				[Vector3(a, top, iz), Vector3(b, top, iz), Vector3(b, top, -iz), Vector3(a, top, -iz), Vector3.DOWN, _k(inside, Paint.FLAT), [la, lb, lb, la]]]:
			var k := m.v.size()
			m.quad(xf * (e[0] as Vector3), xf * (e[1] as Vector3), xf * (e[2] as Vector3), xf * (e[3] as Vector3), xf.basis * (e[4] as Vector3), e[5])
			for j in 4:
				m.t[k + j] = e[6][j]
	for s: float in [1.0, -1.0]:
		var end := x * s
		if ends & (1 if s > 0.0 else 2):                              # the frame round the open end
			var tr := xf * Transform3D(Basis(Vector3.UP, PI * 0.5 * s), Vector3(end, 0, 0))
			m.day = Vector2(0.95, age)
			var fc := _k(Color(c.r * 0.86, c.g * 0.86, c.b * 0.86), Paint.FLAT)
			for r: Array in [[-z, 0.0, -iz, H], [iz, 0.0, z, H], [-iz, top, iz, H], [-iz, 0.0, iz, fl]]:
				_q(m, tr, Vector3(r[0], r[3], 0), Vector3(r[2], r[3], 0), Vector3(r[2], r[1], 0), Vector3(r[0], r[1], 0), Vector3(0, 0, 1), fc)
			m.day = Vector2(1.0, 0.0)
		else:
			var tr := xf * Transform3D(Basis(Vector3.UP, -PI * 0.5 * s), Vector3(end - 0.08 * s, 0, 0))
			m.day = Vector2(0.14, age)
			_q(m, tr, Vector3(-iz, top, 0), Vector3(iz, top, 0), Vector3(iz, fl, 0), Vector3(-iz, fl, 0), Vector3(0, 0, 1), inside)
			m.day = Vector2(1.0, 0.0)
			_solid(sol, xf, Vector3(end - 0.05 * s, H * 0.5, 0), Vector3(0.10, H, W))
	for s: float in [1.0, -1.0]:
		_solid(sol, xf, Vector3(0, H * 0.5, s * (z - 0.0375)), Vector3(ln, H, 0.075))
	_solid(sol, xf, Vector3(0, H - 0.065, 0), Vector3(ln, 0.13, W))
	_solid(sol, xf, Vector3(0, fl - 0.05, 0), Vector3(ln, 0.10, W))


static func _solid(sol: Kit.Sol, xf: Transform3D, c: Vector3, size: Vector3) -> void:
	if absf(xf.basis.x.x) > 0.5:
		sol.cbox(xf * c, size, 0.0, "metal")
	else:
		sol.cbox(xf * c, Vector3(size.z, size.y, size.x), 0.0, "metal")
