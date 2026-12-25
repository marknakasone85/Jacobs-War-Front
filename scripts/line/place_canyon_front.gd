extends RefCounted
## The carved front of the cliff: half columns, mouldings, rows of steps and waves cut out of the living rock, with the doors,
## windows and balconies of the rooms behind it. Made up from start to finish: it copies no real place and means nothing.
##   plan "front": {"x": [x0, x1], "y": the plane it lies in (it looks south), "h": [bottom, top], "floors": [h, h, h],
##        "bay": [x0, x1]   the great bay round the door: tall columns, a second storey on them
##        "wings": [[x, from h, to h], ...]   flat columns between the windows of the wings}
## make(out) draws into the props' big pieces; openings come from the rooms: [x0, x1, h0, h1, kind, [balcony width, depth]].

const Kit := preload("res://scripts/line/town_kit.gd")
const Ground := preload("res://scripts/line/place_ground.gd")
const Look := preload("res://scripts/line/place_canyon_look.gd")
const Gear := preload("res://scripts/line/place_canyon_gear.gd")

const THICK := 0.5

var g: Ground
var out                                 # the place's props: geo(x, y), sol, posts, vis
var y := 147.7
var x0 := 160.0
var x1 := 232.0
var h0 := 9.4
var h1 := 33.0
var holes: Array = []
var stone := Look.CARVED
var pale := Look.PALE
var deep := Look.DEEP


func make(props, front: Dictionary, openings: Array) -> void:
	out = props
	g = props.g
	y = float(front["y"])
	x0 = float(front["x"][0])
	x1 = float(front["x"][1])
	h0 = float(front["h"][0])
	h1 = float(front["h"][1])
	holes = openings
	_wall()
	_wings(front)
	_great_bay(front)
	for e: Array in holes:
		_surround(e)
		if e.size() > 5 and e[5]:
			_balcony(e)


func _m(x: float) -> Kit.Geo:
	return out.geo(clampf(x, x0 + 0.1, x1 - 0.1), y - 1.0)


## A box on the front: `t` metres out from it.
func _b(a: float, b: float, lo: float, hi: float, t: float, col: Color, skip: int = 0, t0: float = 0.0) -> void:
	_m((a + b) * 0.5).box(g.wx(a), lo, g.wz(y - t0), g.wx(b), hi, g.wz(y - t), col, skip | Kit.SKIP_NZ)


# ================================================================ the wall itself
func _wall() -> void:
	var xl := [x0, x1]
	var hl := [h0 - 0.5, h1]
	for e: Array in holes:
		xl.append_array([e[0], e[1]])
		hl.append_array([e[2], e[3]])
	var x := x0
	while x < x1:                                                    # not too wide: the layers are drawn per pixel, but light per corner
		xl.append(x)
		x += 9.0
	var xs := Ground._lines(xl, x0, x1)
	var hs := Ground._lines(hl, h0 - 0.5, h1)
	for j in hs.size() - 1:
		var i := 0
		while i < xs.size() - 1:
			if _open((xs[i] + xs[i + 1]) * 0.5, (hs[j] + hs[j + 1]) * 0.5):
				i += 1
				continue
			_m(xs[i]).quad(g.W(xs[i], y, hs[j + 1]), g.W(xs[i + 1], y, hs[j + 1]), g.W(xs[i + 1], y, hs[j]), g.W(xs[i], y, hs[j]), Vector3(0, 0, 1), stone)
			i += 1
		i = 0
		while i < xs.size() - 1:                                      # what stops people and bullets, joined up
			if _open((xs[i] + xs[i + 1]) * 0.5, (hs[j] + hs[j + 1]) * 0.5):
				i += 1
				continue
			var k := i + 1
			while k < xs.size() - 1 and not _open((xs[k] + xs[k + 1]) * 0.5, (hs[j] + hs[j + 1]) * 0.5):
				k += 1
			out.sol.box(g.wx(xs[i]), hs[j], g.wz(y + THICK), g.wx(xs[k]), hs[j + 1], g.wz(y), "stone")
			i = k
	# its rim: the rock round it stands a little further out
	for e: Array in [[x0, h0 - 0.5, x0, h1, Vector3(1, 0, 0)], [x1, h0 - 0.5, x1, h1, Vector3(-1, 0, 0)]]:
		_m(e[0]).face(g.W(e[0], y - 1.3, e[1]), g.W(e[2], y - 1.3, e[3]), g.W(e[2], y + 0.2, e[3]), g.W(e[0], y + 0.2, e[1]), deep, e[4])


	for e: Array in [[x0 - 0.9, x0 + 0.3], [x1 - 0.3, x1 + 0.9]]:              # a corner pier at each end reaches back into the rock
		_m(e[0]).box(g.wx(e[0]), h0 - 0.5, g.wz(y + 5.0), g.wx(e[1]), h1, g.wz(y - 0.32), stone, Kit.SKIP_NZ)
		out.sol.box(g.wx(e[0]), h0 - 0.5, g.wz(y + 5.0), g.wx(e[1]), h1, g.wz(y - 0.32), "stone")
	_m(x0).quad(g.W(x0, y + 4.0, h1), g.W((x0 + x1) * 0.5, y + 4.0, h1), g.W((x0 + x1) * 0.5, y, h1), g.W(x0, y, h1), Vector3.UP, deep)
	_m(x1).quad(g.W((x0 + x1) * 0.5, y + 4.0, h1), g.W(x1, y + 4.0, h1), g.W(x1, y, h1), g.W((x0 + x1) * 0.5, y, h1), Vector3.UP, deep)


func _open(x: float, h: float) -> bool:
	for e: Array in holes:
		if x > float(e[0]) and x < float(e[1]) and h > float(e[2]) and h < float(e[3]):
			return true
	return false


## Is this stretch free of openings at these heights?
func _free(a: float, b: float, lo: float, hi: float) -> bool:
	for e: Array in holes:
		if b > float(e[0]) - 0.35 and a < float(e[1]) + 0.35 and hi > float(e[2]) - 0.2 and lo < float(e[3]) + 0.45:
			return false
	return true


# ================================================================ mouldings
## A moulding along the front, `size` high, in three steps; it breaks off where a window is in the way.
func _moulding(a: float, b: float, h: float, size: float) -> void:
	for s: Array in _runs(a, b, h - 0.1, h + size):
		_b(s[0], s[1], h, h + size * 0.34, size * 0.35, stone)
		_b(s[0], s[1], h + size * 0.34, h + size * 0.62, size * 0.62, stone)
		_b(s[0], s[1], h + size * 0.62, h + size, size * 0.95, pale)


func _runs(a: float, b: float, lo: float, hi: float) -> Array:
	var spans := [[a, b]]
	for e: Array in holes:
		if hi < float(e[2]) - 0.05 or lo > float(e[3]) + 0.05:
			continue
		var c0 := float(e[0]) - 0.45
		var c1 := float(e[1]) + 0.45
		var left := []
		for s: Array in spans:
			if c1 < float(s[0]) or c0 > float(s[1]):
				left.append(s)
				continue
			if c0 > float(s[0]) + 0.3:
				left.append([s[0], c0])
			if c1 < float(s[1]) - 0.3:
				left.append([c1, s[1]])
		spans = left
	return spans


## Little pyramids of steps in a row, each `w` wide.
func _steps_row(a: float, b: float, h: float, w: float, up: bool = true) -> void:
	for s: Array in _runs(a, b, h, h + w * 0.6):
		var n := int((float(s[1]) - float(s[0])) / w)
		for q in n:
			var c := lerpf(s[0], s[1], (q + 0.5) / n)
			for k in 4:
				var hw := w * (0.46 - k * 0.11)
				var kk := k if up else 3 - k
				_b(c - hw, c + hw, h + kk * w * 0.14, h + (kk + 1) * w * 0.14, 0.11, pale if q % 2 == 0 else stone)


## A wave running along: half rounds, one after the other.
func _wave(a: float, b: float, h: float, r: float) -> void:
	for s: Array in _runs(a, b, h, h + r):
		var n := int((float(s[1]) - float(s[0])) / (r * 2.2))
		for q in n:
			var c := lerpf(s[0], s[1], (q + 0.5) / n)
			var last := Vector2(c - r, h)
			for k in range(1, 7):
				var an := PI - PI * k / 6.0
				var p := Vector2(c + cos(an) * r, h + sin(an) * r * 0.85)
				var mid := (last + p) * 0.5
				var d := p - last
				_m(c).obox(Transform3D(Basis(Vector3(0, 0, 1), atan2(d.y, d.x)), g.W(mid.x, y - 0.05, mid.y)), Vector3(d.length() + 0.03, 0.10, 0.14), pale, Kit.SKIP_NZ)
				last = p


# ================================================================ columns
## A half round column with a foot and a head.
func _column(x: float, lo: float, hi: float, r: float) -> void:
	var m := _m(x)
	for e: Array in [[1.42, 0.0, 0.30], [1.22, 0.30, 0.52]]:
		_b(x - r * float(e[0]), x + r * float(e[0]), lo + float(e[1]), lo + float(e[2]), r * float(e[0]) + 0.15, stone)
	var n := 9
	var h := lo + 0.52
	var top := hi - r * 1.15
	var parts := maxi(2, roundi((top - h) / 2.6))
	for k in parts:
		var a0 := lerpf(h, top, float(k) / parts)
		var a1 := lerpf(h, top, float(k + 1) / parts)
		var r0 := r * lerpf(1.0, 0.88, float(k) / parts)
		var r1 := r * lerpf(1.0, 0.88, float(k + 1) / parts)
		for q in n:
			var g0 := PI * q / n
			var g1 := PI * (q + 1) / n
			var p := func(an: float, rr: float, hh: float) -> Vector3: return g.W(x - cos(an) * rr, y - 0.12 - sin(an) * rr, hh)
			var i := m.v.size()
			for e: Array in [[g0, r0, a0], [g1, r0, a0], [g1, r1, a1], [g0, r1, a1]]:
				m.v.append(p.call(e[0], e[1], e[2]))
				m.n.append(Vector3(-cos(float(e[0])), 0, sin(float(e[0]))))
				m.c.append(stone)
				m.t.append(m.day)
			m.i.append_array(PackedInt32Array([i + 3, i + 2, i + 1, i + 3, i + 1, i]))
	# the head: two scrolls' worth of plain steps and a slab
	_b(x - r * 0.98, x + r * 0.98, top, top + r * 0.30, r * 1.02 + 0.12, pale)
	_b(x - r * 1.18, x + r * 1.18, top + r * 0.30, top + r * 0.72, r * 1.16 + 0.12, stone)
	for s: float in [-1.0, 1.0]:
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), s * 0.5), g.W(x + s * r * 1.16, y - r * 0.75, top + r * 0.60)), Vector3(r * 0.42, r * 0.62, r * 1.1), stone, 0)
	_b(x - r * 1.45, x + r * 1.45, top + r * 0.78, hi, r * 1.35 + 0.15, pale)
	out.sol.box(g.wx(x - r), lo, g.wz(y + 0.1), g.wx(x + r), minf(hi, lo + 5.0), g.wz(y - r * 0.92), "stone")


## A flat one.
func _pilaster(x: float, lo: float, hi: float, w: float) -> void:
	if not _free(x - w * 0.5, x + w * 0.5, lo, hi):
		return
	_b(x - w * 0.68, x + w * 0.68, lo, lo + 0.34, 0.34, stone)
	_b(x - w * 0.5, x + w * 0.5, lo + 0.34, hi - 0.62, 0.22, stone)
	_b(x - w * 0.60, x + w * 0.60, hi - 0.62, hi - 0.36, 0.30, pale)
	_b(x - w * 0.74, x + w * 0.74, hi - 0.36, hi, 0.40, stone)


# ================================================================ the wings
func _wings(front: Dictionary) -> void:
	var bay: Array = front["bay"]
	for side: Array in [[x0, float(bay[0])], [float(bay[1]), x1]]:
		if float(side[1]) - float(side[0]) < 2.0:
			continue
		var a: float = float(side[0]) + 0.1
		var b: float = float(side[1]) - 0.1
		var fl: Array = front["floors"]
		for k in range(1, fl.size()):
			_moulding(a, b, float(fl[k]) - 0.62, 0.52)
			_wave(a, b, float(fl[k]) - 1.12, 0.24)
		_moulding(a, b, float(front["wing_top"]) - 0.9, 0.9)
		_steps_row(a, b, float(front["wing_top"]) + 0.1, 1.9)
		_steps_row(a, b, float(front["wing_top"]) - 2.1, 0.9, false)
		_b(a, b, float(front["wing_top"]) + 1.42, float(front["wing_top"]) + 1.70, 0.24, stone)
		_steps_row(a, b, float(front["wing_top"]) + 1.80, 4.4)
	for e: Array in front.get("wings", []):
		_pilaster(e[0], e[1], e[2], e[3] if e.size() > 3 else 0.9)


# ================================================================ the great bay
func _great_bay(front: Dictionary) -> void:
	var a := float(front["bay"][0])
	var b := float(front["bay"][1])
	var c := (a + b) * 0.5
	var fl: Array = front["floors"]
	var first: float = float(fl[2]) - 1.75                             # the tall columns carry a beam under the top floor
	var door: Array = holes.filter(func(e: Array) -> bool: return str(e[4]) == "great")[0]
	var dw := (float(door[1]) - float(door[0])) * 0.5
	for s: float in [-1.0, 1.0]:
		for off: float in [dw + 1.75, (b - a) * 0.5 - 1.0]:
			_column(c + s * off, h0, first, 0.78)
	_moulding(a - 0.3, b + 0.3, first, 0.75)
	_b(a, b, first + 0.75, first + 1.30, 0.30, stone)
	_steps_row(a + 0.2, b - 0.2, first + 0.80, 0.78)
	_moulding(a - 0.4, b + 0.4, first + 1.32, 0.42)
	# round the door: a frame in four steps and a stepped gable
	for k in 3:
		var o := 0.28 + k * 0.30
		var t := 0.50 - k * 0.14
		_b(float(door[0]) - o, float(door[0]) - o + 0.30, h0, float(door[3]) + o, t, [pale, stone, stone][k])
		_b(float(door[1]) + o - 0.30, float(door[1]) + o, h0, float(door[3]) + o, t, [pale, stone, stone][k])
		_b(float(door[0]) - o + 0.30, float(door[1]) + o - 0.30, float(door[3]) + o - 0.30, float(door[3]) + o, t, [pale, stone, stone][k])
	var gh := float(door[3]) + 0.95
	for k in 5:
		var hw := (dw + 1.05) * (1.0 - k * 0.19)
		_b(c - hw, c + hw, gh + k * 0.30, gh + (k + 1) * 0.30, 0.42 - k * 0.04, pale if k % 2 == 0 else stone)
	_wheel(c, gh + 0.80, 0.42, 0.50)
	# the second storey: lower columns, a beam, a last row of big steps
	var lo: float = float(fl[2]) + 0.02
	var hi: float = lo + 5.0
	for s: float in [-1.0, 1.0]:
		for off: float in [(b - a) * 0.5 - 0.7]:
			_column(c + s * off, lo, hi, 0.52)
	_moulding(a - 0.2, b + 0.2, hi, 0.70)
	_wave(a, b, hi + 0.82, 0.34)
	_moulding(a - 0.4, b + 0.4, hi + 1.30, 0.62)
	for s: float in [-1.0, 1.0]:                                        # half a gable each side, a round stone between them
		for k in 6:
			var from := c + s * 3.0
			var to := c + s * ((b - a) * 0.5 + 0.3 - k * 1.25)
			if absf(to - c) < 3.4:
				continue
			_b(minf(from, to), maxf(from, to), hi + 1.95 + k * 0.42, hi + 1.95 + (k + 1) * 0.42, 0.50 - k * 0.03, pale if k % 2 == 0 else stone)
	_wheel(c, hi + 3.45, 1.5, 0.62)


## A disc with rings and spokes, like a cart's wheel.
func _wheel(x: float, h: float, r: float, t: float) -> void:
	var m := _m(x)
	var o := g.W(x, y, h)
	m.tube(o, o + Vector3(0, 0, t), r, r * 0.97, 36, stone, false, true)
	for e: Array in [[1.0, 0.86], [0.60, 0.50]]:
		for q in 28:
			var a := (q + 0.5) * TAU / 28.0
			var rr := r * (float(e[0]) + float(e[1])) * 0.5
			m.obox(Transform3D(Basis(Vector3(0, 0, 1), a), o + Vector3(cos(a) * rr, sin(a) * rr, t + 0.03)), Vector3(r * (float(e[0]) - float(e[1])), TAU * rr / 28.0 + 0.02, 0.10), pale, Kit.SKIP_NZ)
	for q in 12:
		var a := q * TAU / 12.0
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), a), o + Vector3(cos(a), sin(a), 0) * r * 0.73 + Vector3(0, 0, t + 0.02)), Vector3(r * 0.26, r * 0.07, 0.08), pale, Kit.SKIP_NZ)
	m.dome(o + Vector3(0, 0, t), Vector3(r * 0.22, r * 0.22, 0.16), 12, 4, pale, -PI * 0.5)


# ================================================================ round the openings
func _surround(e: Array) -> void:
	var a := float(e[0])
	var b := float(e[1])
	var lo := float(e[2])
	var hi := float(e[3])
	match str(e[4]):
		"great":
			return
		"window":
			_b(a - 0.34, a, lo - 0.05, hi, 0.16, stone, 1)
			_b(b, b + 0.34, lo - 0.05, hi, 0.16, stone, 1)
			_b(a - 0.44, b + 0.44, lo - 0.32, lo - 0.05, 0.34, pale)
			_b(a - 0.44, b + 0.44, hi, hi + 0.22, 0.26, pale)
			_b(a - 0.24, b + 0.24, hi + 0.22, hi + 0.36, 0.18, stone)
		_:
			_b(a - 0.36, a, lo, hi, 0.20, stone, 1)
			_b(b, b + 0.36, lo, hi, 0.20, stone, 1)
			_b(a - 0.5, b + 0.5, hi, hi + 0.26, 0.32, pale)
			_b(a - 0.3, b + 0.3, hi + 0.26, hi + 0.46, 0.22, stone)


## A slab on brackets with a row of little pillars round it, chest high.
func _balcony(e: Array) -> void:
	var c := (float(e[0]) + float(e[1])) * 0.5
	var wide := float(e[5][0])
	var dp := float(e[5][1])
	var h := float(e[2])
	var a := c - wide * 0.5
	var b := c + wide * 0.5
	_b(a, b, h - 0.30, h, dp, stone)
	_b(a - 0.06, b + 0.06, h - 0.16, h - 0.04, dp + 0.08, pale)
	_m(c).quad(g.W(a, y, h + 0.004), g.W(b, y, h + 0.004), g.W(b, y - dp, h + 0.004), g.W(a, y - dp, h + 0.004), Vector3.UP, pale)
	out.sol.box(g.wx(a), h - 0.30, g.wz(y + 0.05), g.wx(b), h, g.wz(y - dp), "stone")
	var n := maxi(2, roundi(wide / 2.6))
	for q in n + 1:
		var x := lerpf(a + 0.25, b - 0.25, float(q) / n)
		for k in 3:
			_b(x - 0.18, x + 0.18, h - 0.55 - k * 0.24, h - 0.30 - k * 0.24, dp * (0.86 - k * 0.27), stone)
	var rail := func(p: Vector2, q: Vector2) -> void:
		var ln := p.distance_to(q)
		var east := absf(q.x - p.x) > absf(q.y - p.y)
		var r := [minf(p.x, q.x) - (0.0 if east else 0.11), minf(p.y, q.y) - (0.11 if east else 0.0), maxf(p.x, q.x) + (0.0 if east else 0.11), maxf(p.y, q.y) + (0.11 if east else 0.0)]
		var m := _m(c)
		m.box(g.wx(r[0]), h + 0.86, g.wz(r[3]), g.wx(r[2]), h + 1.02, g.wz(r[1]), pale)
		m.box(g.wx(r[0]), h, g.wz(r[3]), g.wx(r[2]), h + 0.12, g.wz(r[1]), stone)
		var k := maxi(2, roundi(ln / 0.34))
		for i in k:
			var s := p.lerp(q, (i + 0.5) / k)
			m.tube(g.W(s.x, s.y, h + 0.12), g.W(s.x, s.y, h + 0.50), 0.055, 0.095, 6, stone, false, false)
			m.tube(g.W(s.x, s.y, h + 0.50), g.W(s.x, s.y, h + 0.87), 0.095, 0.055, 6, stone, false, false)
		out.sol.box(g.wx(r[0]), h, g.wz(r[3]), g.wx(r[2]), h + 1.02, g.wz(r[1]), "stone")
	rail.call(Vector2(a, y - dp + 0.12), Vector2(b, y - dp + 0.12))
	rail.call(Vector2(a + 0.12, y - 0.02), Vector2(a + 0.12, y - dp + 0.23))
	rail.call(Vector2(b - 0.12, y - 0.02), Vector2(b - 0.12, y - dp + 0.23))
	for q in maxi(2, int(wide / 2.2)):
		var x := lerpf(a + 0.8, b - 0.8, (q + 0.5) / maxi(2, int(wide / 2.2)))
		out.posts.append({"pos": g.W(x, y - dp + 0.78, h), "look": Vector3(0, 0, 1), "place": str(e[6]) if e.size() > 6 else "", "floor": 0, "kind": "window"})
