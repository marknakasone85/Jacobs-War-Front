extends "res://scripts/line/site_ground.gd"
## The rock of level 6, Canyon Road. Everything open (the gorge, the village, the terrace, the wadi) is drawn into one map of
## "how many metres into the rock is this spot" (one number a metre); where it's 0 a wall stands, 20 to 40 m high, that
## bulges, overhangs and winds. The sand between the walls is a net of 1 m; the village's terraces are site_ground.gd's areas.
##   plan "canyon": {
##     "ways": [{"name", "road": true, "pts": [[x, y, h, half its width], ...]}]      winding corridors
##     "open": [[x, y, w, d, h, round, rough, hard, bank], ...]     level places: round corners, how ragged (m), hard = 0 sand .. 1
##                rock; bank = over how many metres the ground outside comes to its height (4; 0.9 = a ledge you can't climb)
##     "lower": [[x, y, r, top], ...]     the rock is only that high round there      "top": how high it is elsewhere
##     "calm":  [[x0, y0, x1, y1], ...]   no bulges near these      "cuts": [[x0, y0, x1, y1, h0, h1], ...] no wall is drawn there
##     "sunk": [[x0, y0, x1, y1, h], ...]     the sand lies no higher than that (under the floors of rooms)
##     "arches": [[x0, y0, h0, x1, y1, h1, thick, rise], ...]     rock that bridges the gorge high overhead
##     "buttes": [[x, y, r, h], ...] }    far out in the desert
## A house that reaches into the rock stands in a notch of its own, cut straight along its walls.
##   nature() = the sand, ground() = what's really there: areas, and the top of the rock where there's rock

const Crew := preload("res://scripts/crew.gd")
const X0 := -44.0
const Y0 := -52.0
const NX := 386
const NY := 314
const COARSE := 4.0
const SOLID := 0.45                    # this far behind the line it's rock for good
const STEP := 0.8                       # metres from one column of a wall to the next
const ROWS := 40
const ROCK := 44                        # surface kinds only this place's material knows (place_canyon_look.gd)
const CARVED := 45
const SAND := 46
const OWN_KINDS := {"strata": ROCK, "carved": CARVED, "desert": SAND}
const TILE := 48.0

var rock := PackedFloat32Array()        # metres into the rock, below 0 = in the open
var line := PackedFloat32Array()        # the same with the houses' notches: the walls follow its 0
var base := PackedFloat32Array()        # how high the sand lies
var lane := PackedFloat32Array()        # metres beside the middle of the road (100 = no road)
var hard := PackedFloat32Array()        # 0 sand .. 1 bare rock
var deep := PackedFloat32Array()        # coarse: metres to the open
var wide := PackedFloat32Array()        # coarse: how much room there is round here
var loops: Array = []                   # {p, n: points and which way the open side is, lo, hi: the floor there, top, calm, back, mid: half the rock's thickness}
var pieces: Array = []                  # [loop, first column, last, step, rows, solid]
var walls: Array = []                   # per piece: Geo
var walls_solid: Array = []             # per piece: PackedVector3Array
var walls_low: Array = []               # the same, only the lowest rows
var tiles := {}                         # Vector2i -> Geo: the sand
var crown := Kit.Geo.new()              # what lies on top of the rock
var job := -1                           # the walls are being made (place_canyon.gd waits for it)
var bulge: FastNoiseLite

var _c: Dictionary = {}
var _notch: Array = []
var _sx := PackedFloat32Array()
var _sy := PackedFloat32Array()
var _sh := PackedFloat32Array()
var _sr := PackedFloat32Array()
var _dx := PackedFloat32Array()
var _dy := PackedFloat32Array()
var _rd := PackedByteArray()
var _rows: Array = []
var _segs: Array = []
var _cx := 0
var _cy := 0


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	_c = p["canyon"]
	bulge = FastNoiseLite.new()
	bulge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bulge.seed = 12
	bulge.frequency = 1.0 / 19.0
	bulge.fractal_octaves = 2
	bulge.fractal_gain = 0.42
	noise.frequency = 1.0 / 17.0
	for e: Dictionary in _c["ways"]:
		_sample(e)
	for b: Array in p["buildings"]:
		_notch.append([float(b[1]), float(b[2]), float(b[1]) + float(b[3]), float(b[2]) + float(b[4])])
	_rows.resize(NY)
	var j1 := Crew.start(_row, NY, "the rock")
	WorkerThreadPool.wait_for_group_task_completion(j1)
	for r: Array in _rows:
		rock.append_array(r[0])
		line.append_array(r[1])
		base.append_array(r[2])
		lane.append_array(r[3])
		hard.append_array(r[4])
	_rows.clear()
	_coarse_maps()
	_segs.resize(NY - 1)
	var j2 := Crew.start(_march, NY - 1, "the walls' line")
	WorkerThreadPool.wait_for_group_task_completion(j2)
	_chain()
	_split()
	walls.resize(pieces.size())
	walls_solid.resize(pieces.size())
	walls_low.resize(pieces.size())
	job = Crew.start(_wall, pieces.size(), "the walls")


func surface(nm: String) -> Array:
	var s: Array = _own_surfaces.get(nm, [])
	if s and OWN_KINDS.has(s[3]):
		return [Color(s[0], s[1], s[2], float(OWN_KINDS[s[3]]) / 255.0), s[4]]
	return super.surface(nm)


## A smooth line through a way's points, one sample a metre.
func _sample(e: Dictionary) -> void:
	var pts: Array = e["pts"]
	var n := pts.size()
	var v := func(k: int) -> Vector4:
		var q: Array = pts[clampi(k, 0, n - 1)]
		return Vector4(q[0], q[1], q[2], q[3])
	var road := 1 if e.get("road", false) else 0
	for k in n - 1:
		var a: Vector4 = v.call(k)
		var b: Vector4 = v.call(k + 1)
		var pre: Vector4 = v.call(k - 1)
		var post: Vector4 = v.call(k + 2)
		var m := maxi(1, roundi(Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y))))
		for q in m:
			var t := float(q) / m
			var c := a.cubic_interpolate(b, pre, post, t)
			var c2 := a.cubic_interpolate(b, pre, post, t + 0.02)
			var d := Vector2(c2.x - c.x, c2.y - c.y).normalized()
			_sx.append(c.x)
			_sy.append(c.y)
			_sh.append(lerpf(a.z, b.z, t))
			_sr.append(lerpf(a.w, b.w, t))
			_dx.append(d.x)
			_dy.append(d.y)
			_rd.append(road)


static func _box_d(x: float, y: float, x0: float, y0: float, x1: float, y1: float, r: float) -> float:
	var qx := absf(x - (x0 + x1) * 0.5) - (x1 - x0) * 0.5 + r
	var qy := absf(y - (y0 + y1) * 0.5) - (y1 - y0) * 0.5 + r
	if qx > 0.0 and qy > 0.0:
		return sqrt(qx * qx + qy * qy) - r
	return maxf(qx, qy) - r


func _row(j: int) -> void:
	var y := Y0 + j
	var d := PackedFloat32Array()
	d.resize(NX)
	d.fill(60.0)
	var ws := PackedFloat32Array()
	ws.resize(NX)
	var hs := PackedFloat32Array()
	hs.resize(NX)
	var la := PackedFloat32Array()
	la.resize(NX)
	la.fill(100.0)
	var ha := PackedFloat32Array()
	ha.resize(NX)
	for k in _sx.size():
		var dy := y - _sy[k]
		var r := _sr[k]
		var reach := r + 8.0
		if absf(dy) >= reach:
			continue
		var hx := sqrt(reach * reach - dy * dy)
		var sx := _sx[k]
		var h := _sh[k]
		var ux := _dx[k]
		var uy := _dy[k]
		var road := _rd[k] == 1
		for i in range(maxi(0, ceili(sx - hx - X0)), mini(NX - 1, floori(sx + hx - X0)) + 1):
			var dx := X0 + i - sx
			var q := sqrt(dx * dx + dy * dy)
			if q - r < d[i]:
				d[i] = q - r
				la[i] = dx * uy - dy * ux if road else 100.0
			var w := 1.0 - q / reach
			w *= w
			w *= w
			ws[i] += w
			hs[i] += w * h
	for i in NX:
		if d[i] < 10.0:
			var x := X0 + i
			var on := maxf(0.0, 1.0 - absf(la[i]) / 3.0)
			d[i] += noise.get_noise_2d(x * 1.1, y * 1.1) * 1.5 + noise.get_noise_2d(x * 3.4 + 40.0, y * 3.4) * 0.7
			hs[i] = hs[i] / ws[i] if ws[i] > 0.0 else 0.0
			hs[i] += 0.34 * smooth(-2.4, 0.7, d[i]) + noise.get_noise_2d(x * 2.3, y * 2.3 + 90.0) * 0.16 * (1.0 - on)
	for e: Array in _c["open"]:
		var x0: float = e[0]
		var y0: float = e[1]
		var x1: float = x0 + float(e[2])
		var y1: float = y0 + float(e[3])
		if y < y0 - 7.0 or y > y1 + 7.0:
			continue
		var h: float = e[4]
		var r: float = e[5]
		var rough: float = e[6]
		var bank: float = e[8] if e.size() > 8 else 4.0
		for i in range(maxi(0, floori(x0 - 7.0 - X0)), mini(NX - 1, ceili(x1 + 7.0 - X0)) + 1):
			var x := X0 + i
			var q := _box_d(x, y, x0, y0, x1, y1, r)
			var t := smooth(0.0, bank, q)
			hs[i] = lerpf(h, hs[i], t)
			ha[i] = maxf(ha[i], float(e[7]) * (1.0 - t))
			if rough > 0.0:
				q += (noise.get_noise_2d(x * 1.1, y * 1.1) * 1.5 + noise.get_noise_2d(x * 3.4 + 40.0, y * 3.4) * 0.6) * rough
				hs[i] += (1.0 - t) * noise.get_noise_2d(x * 1.7, y * 1.7 + 70.0) * 0.22 * rough * (1.0 - float(e[7]))
			if q < d[i]:
				d[i] = q
				if q < -6.0:
					la[i] = 100.0 if absf(la[i]) > 6.0 else la[i]
	for e: Array in _c.get("sunk", []):                              # under the floors of the rooms in the rock
		if y > float(e[1]) and y < float(e[3]):
			for i in range(maxi(0, ceili(float(e[0]) - X0)), mini(NX - 1, floori(float(e[2]) - X0)) + 1):
				hs[i] = minf(hs[i], e[4])
	var l := d.duplicate()
	for e: Array in _notch:
		if y < float(e[1]) - 3.0 or y > float(e[3]) + 3.0:
			continue
		for i in range(maxi(0, floori(float(e[0]) - 3.0 - X0)), mini(NX - 1, ceili(float(e[2]) + 3.0 - X0)) + 1):
			l[i] = minf(l[i], _box_d(X0 + i, y, float(e[0]) - 0.45, float(e[1]) - 0.45, float(e[2]) + 0.45, float(e[3]) + 0.45, 0.0))
	if j == 0 or j == NY - 1:
		l.fill(5.0)
	l[0] = 5.0
	l[NX - 1] = 5.0
	_rows[j] = [d, l, hs, la, ha]


# ================================================================ the line between rock and air
func _march(j: int) -> void:
	var out := PackedInt32Array()                                 # pairs: from one crossed edge of the net to the next
	var k := j * NX
	var b0 := (1 if line[k] < 0.0 else 0) | (8 if line[k + NX] < 0.0 else 0)
	for i in NX - 1:
		var b1 := (2 if line[k + 1] < 0.0 else 0) | (4 if line[k + NX + 1] < 0.0 else 0)
		var c := b0 | b1
		if c != 0 and c != 15:
			var bottom := k * 2
			var left := k * 2 + 1
			var right := k * 2 + 3
			var top_ := (k + NX) * 2
			match c:                                                  # the open side is on the left
				1: out.append_array(PackedInt32Array([bottom, left]))
				2: out.append_array(PackedInt32Array([right, bottom]))
				4: out.append_array(PackedInt32Array([top_, right]))
				8: out.append_array(PackedInt32Array([left, top_]))
				3: out.append_array(PackedInt32Array([right, left]))
				6: out.append_array(PackedInt32Array([top_, bottom]))
				12: out.append_array(PackedInt32Array([left, right]))
				9: out.append_array(PackedInt32Array([bottom, top_]))
				7: out.append_array(PackedInt32Array([top_, left]))
				11: out.append_array(PackedInt32Array([right, top_]))
				13: out.append_array(PackedInt32Array([bottom, right]))
				14: out.append_array(PackedInt32Array([left, bottom]))
				5: out.append_array(PackedInt32Array([bottom, left, top_, right]))
				10: out.append_array(PackedInt32Array([right, bottom, left, top_]))
		b0 = (1 if b1 & 2 else 0) | (8 if b1 & 4 else 0)
		k += 1
	_segs[j] = out


func _crossing(e: int) -> Vector2:
	var k := e >> 1
	var i := k % NX
	var j := k / NX
	var a := line[k]
	if e & 1:
		return Vector2(X0 + i, Y0 + j + a / (a - line[k + NX]))
	return Vector2(X0 + i + a / (a - line[k + 1]), Y0 + j)


func _chain() -> void:
	var next := {}
	for s: PackedInt32Array in _segs:
		for q in range(0, s.size(), 2):
			next[s[q]] = s[q + 1]
	_segs.clear()
	while not next.is_empty():
		var start: int = next.keys()[0]
		var pts := PackedVector2Array()
		var e := start
		while next.has(e):
			pts.append(_crossing(e))
			var to: int = next[e]
			next.erase(e)
			e = to
		if pts.size() < 14:
			continue
		for pass_ in 2:                                               # take the net's squares out of it
			var s := pts.duplicate()
			var n := pts.size()
			for q in n:
				s[q] = pts[(q + n - 1) % n] * 0.25 + pts[q] * 0.5 + pts[(q + 1) % n] * 0.25
			pts = s
		loops.append(_columns(pts))


## The same line with a point every STEP metres, and what a wall needs to know at each.
func _columns(pts: PackedVector2Array) -> Dictionary:
	var n0 := pts.size()
	var ln := 0.0
	for q in n0:
		ln += pts[q].distance_to(pts[(q + 1) % n0])
	var n := maxi(8, roundi(ln / STEP))
	var p := PackedVector2Array()
	var at := 0
	var acc := 0.0
	var seg := pts[0].distance_to(pts[1])
	for q in n:
		var s := ln * q / n
		while acc + seg < s and at < n0 - 1:
			acc += seg
			at += 1
			seg = pts[at].distance_to(pts[(at + 1) % n0])
		p.append(pts[at].lerp(pts[(at + 1) % n0], clampf((s - acc) / maxf(seg, 0.0001), 0.0, 1.0)))
	var nn := PackedVector2Array()
	for q in n:
		var d := (p[(q + 1) % n] - p[(q + n - 1) % n]).normalized()
		nn.append(Vector2(-d.y, d.x))
	var fl := PackedFloat32Array()
	var tp := PackedFloat32Array()
	var ca := PackedFloat32Array()
	var th := PackedFloat32Array()                                  # how far back its shoulder may reach: half way through a thin rock
	for q in n:
		var c := p[q]
		var near := 99.0
		for e: Array in _notch:                                    # close to a house the rock lies against its wall
			var d := _box_d(c.x, c.y, e[0], e[1], e[2], e[3], 0.0)
			if d < near:
				near = d
			if d < 0.85 and in_rock(c - nn[q] * 1.2):
				var x := clampf(c.x, float(e[0]) - 0.02, float(e[2]) + 0.02)
				var y := clampf(c.y, float(e[1]) - 0.02, float(e[3]) + 0.02)
				if d < 0.0:
					var m := [c.x - float(e[0]), float(e[2]) - c.x, c.y - float(e[1]), float(e[3]) - c.y]
					match m.find(m.min()):
						0: x = float(e[0]) - 0.02
						1: x = float(e[2]) + 0.02
						2: y = float(e[1]) - 0.02
						_: y = float(e[3]) + 0.02
				p[q] = Vector2(x, y)
		for e: Array in _c.get("calm", []):
			near = minf(near, _box_d(c.x, c.y, e[0], e[1], e[2], e[3], 0.0))
		ca.append(smooth(0.8, 4.5, near))
		fl.append(open_floor(c.x + nn[q].x * 0.7, c.y + nn[q].y * 0.7))
		var back := 1.0
		var most := 0.0
		for b: float in [1.0, 2.0, 3.0, 4.5, 6.0, 8.0]:
			var d := _look_up(line, c.x - nn[q].x * b, c.y - nn[q].y * b)
			if d < most + 0.15:
				break
			most = d
			back = b
		th.append(back)
		tp.append(top(c.x - nn[q].x * minf(back, 2.0), c.y - nn[q].y * minf(back, 2.0)))
	var mid := _evened(th, 2, false)
	th = _evened(th, 4, true)                                       # no loose sheets where a thin rock gets thinner still
	tp = _evened(tp, 3, false)
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	for q in n:
		lo.append(minf(fl[q], minf(fl[(q + 1) % n], fl[(q + n - 1) % n])) - 1.0)
		hi.append(maxf(fl[q], maxf(fl[(q + 1) % n], fl[(q + n - 1) % n])))
	return {"p": p, "n": nn, "lo": lo, "hi": hi, "top": tp, "calm": ca, "back": th, "mid": mid}


## The mean over `r` columns on both sides (of the least of them, with `least`), round the loop.
static func _evened(a: PackedFloat32Array, r: int, least: bool) -> PackedFloat32Array:
	var n := a.size()
	var b := a
	if least:
		b = PackedFloat32Array()
		for q in n:
			var m := a[q]
			for k in range(-r, r + 1):
				m = minf(m, a[(q + k + n) % n])
			b.append(m)
	var out := PackedFloat32Array()
	for q in n:
		var s := 0.0
		for k in range(-r, r + 1):
			s += b[(q + k + n) % n]
		out.append(s / (r * 2 + 1))
	return out


func _split() -> void:
	for k in loops.size():
		var p: PackedVector2Array = loops[k]["p"]
		var n := p.size()
		var m := maxi(1, roundi(n / 48.0))
		for q in m:
			var a := n * q / m
			var b := n * (q + 1) / m
			var inside := false
			var gone := true
			for c in range(a, b + 1):
				var e := p[c % n]
				inside = inside or (e.x > -9.0 and e.x < half.x * 2.0 + 9.0 and e.y > -7.0 and e.y < half.y * 2.0 + 9.0)
				gone = gone and e.y < Y0 + 3.0
			if not gone:
				pieces.append([k, a, b, 1 if inside else 3, ROWS if inside else 14, inside])


# ================================================================ a wall
func _wall(k: int) -> void:
	var e: Array = pieces[k]
	var l: Dictionary = loops[e[0]]
	var ps: PackedVector2Array = l["p"]
	var ns: PackedVector2Array = l["n"]
	var los: PackedFloat32Array = l["lo"]
	var his: PackedFloat32Array = l["hi"]
	var tps: PackedFloat32Array = l["top"]
	var cas: PackedFloat32Array = l["calm"]
	var bks: PackedFloat32Array = l["back"]
	var mids: PackedFloat32Array = l["mid"]
	var fr: Dictionary = plan.get("front", {})
	var n := ps.size()
	var cols := PackedInt32Array()
	var c0: int = e[1]
	while c0 < int(e[2]):
		cols.append(c0)
		c0 += int(e[3])
	cols.append(e[2])
	var nr: int = e[4]
	var all := nr + 4                                               # and three rows over the shoulder
	var nc := cols.size()
	var pos := PackedVector3Array()
	pos.resize(nc * all)
	var geo := Kit.Geo.new()
	var low := PackedVector2Array()                                # light at the foot, bounce
	for ci in nc:
		var c := cols[ci] % n
		var q := ps[c]
		var o := ns[c]
		var lo := los[c]
		var hi := his[c]
		var tp := maxf(tps[c], hi + 4.0)
		var calm := cas[c]
		var room := coarse(wide, q.x + o.x * 5.0, q.y + o.y * 5.0)
		var most := minf(2.7, room * 0.50)
		var swirl := noise.get_noise_2d(q.x * 0.45, q.y * 0.45) * 3.4
		var back := bks[c]
		var fronted := not fr.is_empty() and q.x > float(fr["x"][0]) - 1.0 and q.x < float(fr["x"][1]) + 1.0 and absf(q.y - float(fr["y"])) < 1.6
		low.append(Vector2(lerpf(0.42, 0.86, smooth(4.0, 13.0, room)), lerpf(0.34, 0.12, smooth(5.0, 15.0, room))))
		for r in nr + 1:
			var t := pow(float(r) / nr, 1.15)
			var h := lerpf(lo, tp, t)
			var up := h - hi
			var a := smooth(2.4, 7.5, up) * calm
			var d := 0.0
			if a > 0.0:
				d = a * (bulge.get_noise_3d(q.x, h * 1.25, q.y) * 6.2 - 0.3 + bulge.get_noise_3d(q.x * 3.3, h * 4.2, q.y * 3.3 + 200.0) * 1.7)
			var s := h * 0.44 + swirl
			var f := s - floorf(s)
			var big := fposmod(sin(floorf(s) * 12.9898) * 43758.5, 1.0)
			d += (smooth(0.0, 0.22, f) * (1.0 - smooth(0.55, 1.0, f)) - 0.5) * (0.20 + 1.05 * a * big)      # harder layers stick out
			d -= maxf(up - 2.0, 0.0) * (0.03 + 0.08 * calm)
			if fronted and h > float(fr["h"][1]):                        # the rock hangs out over the carved front
				d += smooth(float(fr["h"][1]), float(fr["h"][1]) + 5.0, h) * (2.6 + swirl * 0.35)
			d = clampf(d, -back * 0.8, most)
			pos[ci * all + r] = W(q.x + o.x * d, q.y + o.y * d, h)
		var end: Vector3 = pos[ci * all + nr]
		for r in 3:
			var b := maxf([1.3, 3.6, 7.5][r] as float, 0.1)
			b = minf(b, mids[c] + 0.9)                                  # (both sides reach past the middle: no gap between them)
			var x := q.x - o.x * b
			var y := q.y - o.y * b
			pos[ci * all + nr + 1 + r] = W(x, y, top(x, y) + [0.45, 0.6, 0.35][r]) if b > (q - Vector2(px(end.x), py(end.z))).dot(o) + 0.2 else end + Vector3(0, 0.05 * (r + 1), 0)
	for ci in nc:
		var c := cols[ci] % n
		var lt := low[ci]
		var a0 := maxi(ci - 1, 0) * all
		var a1 := mini(ci + 1, nc - 1) * all
		for r in all:
			var across := pos[a1 + r] - pos[a0 + r]
			var up := pos[ci * all + mini(r + 1, all - 1)] - pos[ci * all + maxi(r - 1, 0)]
			var nm := across.cross(up).normalized()
			var h := clampf(float(r) / nr, 0.0, 1.0)
			geo.v.append(pos[ci * all + r])
			geo.n.append(nm if nm.length_squared() > 0.5 else Vector3.UP)
			geo.c.append(Color(0.5, 0.5, 0.5, ROCK / 255.0))
			geo.t.append(Vector2(lerpf(lt.x, 1.0, h * sqrt(h)), lt.y * (1.0 - h * 0.55)))
	# which way round: the drawn side looks into the open
	var o0 := ns[cols[0] % n]
	var turned := geo.n[1].dot(Vector3(o0.x, 0, -o0.y)) < 0.0
	if turned:
		for i in geo.n.size():
			geo.n[i] = -geo.n[i]
	var cuts: Array = _c.get("cuts", [])
	var near_cut := cuts.filter(func(b: Array) -> bool:
		for ci in cols:
			var q := ps[ci % n]
			if q.x > float(b[0]) - 1.0 and q.x < float(b[2]) + 1.0 and q.y > float(b[1]) - 1.0 and q.y < float(b[3]) + 1.0:
				return true
		return false)
	for ci in nc - 1:
		for r in all - 1:
			var a := ci * all + r
			if near_cut and _cut(near_cut, pos[a], pos[a + all + 1]):
				continue
			if turned:
				geo.i.append_array(PackedInt32Array([a, a + all + 1, a + 1, a, a + all, a + all + 1]))
			else:
				geo.i.append_array(PackedInt32Array([a, a + 1, a + all + 1, a, a + all + 1, a + all]))
	walls[k] = geo
	var f := PackedVector3Array()
	var lowest := PackedVector3Array()
	if e[5]:
		var rs := []
		var r := 0
		while r < nr:
			rs.append(r)
			r += 1 if r < 15 else 3
		rs.append_array([nr, nr + 3])
		for ci in nc - 1:
			for q in rs.size() - 1:
				var a := pos[ci * all + int(rs[q])]
				var b := pos[(ci + 1) * all + int(rs[q])]
				var c := pos[(ci + 1) * all + int(rs[q + 1])]
				var d := pos[ci * all + int(rs[q + 1])]
				if near_cut and _cut(near_cut, a, c):
					continue
				var two := PackedVector3Array([a, d, c, a, c, b]) if not turned else PackedVector3Array([a, c, d, a, b, c])
				f.append_array(two)
				if int(rs[q]) < 13:
					lowest.append_array(two)
	walls_solid[k] = f
	walls_low[k] = lowest


func _cut(cuts: Array, a: Vector3, b: Vector3) -> bool:
	var m := (a + b) * 0.5
	var x := px(m.x)
	var y := py(m.z)
	for c: Array in cuts:
		if x > float(c[0]) and x < float(c[2]) and y > float(c[1]) and y < float(c[3]) and m.y > float(c[4]) and m.y < float(c[5]):
			return true
	return false


# ================================================================ heights
func _coarse_maps() -> void:
	_cx = int((NX - 1) / COARSE) + 1
	_cy = int((NY - 1) / COARSE) + 1
	deep.resize(_cx * _cy)
	wide.resize(_cx * _cy)
	for j in _cy:
		for i in _cx:
			var d := rock[mini(j * int(COARSE), NY - 1) * NX + mini(i * int(COARSE), NX - 1)]
			deep[j * _cx + i] = 0.0 if d <= 0.0 else (d if d < 6.0 else 999.0)
			wide[j * _cx + i] = maxf(-d, 0.0)
	for turn in 2:
		for jj in _cy:
			var j := jj if turn == 0 else _cy - 1 - jj
			for ii in _cx:
				var i := ii if turn == 0 else _cx - 1 - ii
				var s := -1 if turn == 0 else 1
				var k := j * _cx + i
				var i2 := i + s
				var j2 := j + s
				if i2 >= 0 and i2 < _cx:
					deep[k] = minf(deep[k], deep[k + s] + COARSE)
					wide[k] = maxf(wide[k], wide[k + s] - 1.6)
				if j2 >= 0 and j2 < _cy:
					deep[k] = minf(deep[k], deep[k + s * _cx] + COARSE)
					wide[k] = maxf(wide[k], wide[k + s * _cx] - 1.6)
					if i2 >= 0 and i2 < _cx:
						deep[k] = minf(deep[k], deep[k + s * _cx + s] + COARSE * 1.41)
						wide[k] = maxf(wide[k], wide[k + s * _cx + s] - 2.3)
					if i - s >= 0 and i - s < _cx:
						deep[k] = minf(deep[k], deep[k + s * _cx - s] + COARSE * 1.41)
						wide[k] = maxf(wide[k], wide[k + s * _cx - s] - 2.3)


func coarse(m: PackedFloat32Array, x: float, y: float) -> float:
	var u := clampf((x - X0) / COARSE, 0.0, _cx - 1.001)
	var v := clampf((y - Y0) / COARSE, 0.0, _cy - 1.001)
	var i := int(u)
	var j := int(v)
	u -= i
	v -= j
	var k := j * _cx + i
	return lerpf(lerpf(m[k], m[k + 1], u), lerpf(m[k + _cx], m[k + _cx + 1], u), v)


## How high the rock stands at a spot.
func top(x: float, y: float) -> float:
	var n := noise.get_noise_2d(x * 0.26, y * 0.26 + 300.0)
	var h := float(_c.get("top", 34.0)) + n * 11.0 + noise.get_noise_2d(x, y + 500.0) * 3.0
	h += 20.0 * (1.0 - exp(-coarse(deep, x, y) / 26.0)) * (0.75 + n * 1.3)
	var rim := minf(minf(x - X0, X0 + NX - 1 - x), minf(y - Y0, Y0 + NY - 1 - y))
	if rim < 40.0:                                                  # it joins what lies outside the net
		h = lerpf(maxf(far_h(x, y), 12.0), h, smooth(1.0, 40.0, rim))
	for e: Array in _c.get("lower", []):
		var d := Vector2(x - float(e[0]), y - float(e[1])).length() / float(e[2])
		if d < 1.0:
			h = lerpf(h, float(e[3]) + noise.get_noise_2d(x * 1.3, y * 1.3 + 500.0) * 4.0, 1.0 - smooth(0.45, 1.0, d))
	return h


func _look_up(m: PackedFloat32Array, x: float, y: float) -> float:
	var u := x - X0
	var v := y - Y0
	var i := int(u)
	var j := int(v)
	if u < 0.0 or v < 0.0 or i >= NX - 1 or j >= NY - 1:
		return 99.0
	u -= i
	v -= j
	var k := j * NX + i
	return lerpf(lerpf(m[k], m[k + 1], u), lerpf(m[k + NX], m[k + NX + 1], u), v)


func in_rock(x: Variant, y: float = 0.0) -> bool:
	if x is Vector2:
		return _look_up(rock, x.x, x.y) > SOLID
	return _look_up(rock, x, y) > SOLID


## The sand (the same two triangles in every square as the ones that are drawn).
func nature(x: float, y: float) -> float:
	var u := x - X0
	var v := y - Y0
	var i := int(u)
	var j := int(v)
	if u < 0.0 or v < 0.0 or i >= NX - 1 or j >= NY - 1:
		return far_h(x, y)
	u -= i
	v -= j
	var k := j * NX + i
	if u + v >= 1.0:
		var b := base[k + NX + 1]
		return b + (base[k + NX] - b) * (1.0 - u) + (base[k + 1] - b) * (1.0 - v)
	var d := base[k]
	return d + (base[k + 1] - d) * u + (base[k + NX] - d) * v


func ground(x: float, y: float) -> float:
	if in_rock(x, y):
		return top(x, y)
	return open_floor(x, y)


## What you'd stand on, whether there's rock over it or not.
func open_floor(x: float, y: float) -> float:
	return height_in(region(x, y), x, y)


## Past the net: more of the same rock in the north and west, the open desert in the south-east.
func far_h(x: float, y: float) -> float:
	var n := noise.get_noise_2d(x * 0.11, y * 0.11 + 40.0)
	var south := (-46.0 if x > 188.0 else -170.0) - maxf(x - 340.0, 0.0) * 0.16 + n * 60.0 * smooth(10.0, 90.0, absf(x - 264.0) - 70.0)
	var r := smooth(-14.0, 22.0, y - south)
	var h := 1.7 + noise.get_noise_2d(x * 0.35, y * 0.35) * 1.1 + smooth(300.0, 1500.0, Vector2(x - 150.0, y - 110.0).length()) * 7.0
	if r > 0.0:
		h = lerpf(h, float(_c.get("top", 34.0)) + 16.0 + n * 34.0 + noise.get_noise_2d(x * 0.6, y * 0.6) * 9.0, r)
	return h


# ================================================================ drawing the sand, the tops, the desert
func build_nature(geo: Kit.Geo, sol: Kit.Sol) -> void:
	var used := {}
	var soft := PackedVector3Array()
	var firm := PackedVector3Array()
	for j in NY - 1:
		var y := Y0 + j + 0.5
		for i in NX - 1:
			var k := j * NX + i
			if line[k] > 1.7 and line[k + 1] > 1.7 and line[k + NX] > 1.7 and line[k + NX + 1] > 1.7:
				continue
			var x := X0 + i + 0.5
			if _under(x, y) >= 0 and _under(x - 0.48, y - 0.48) >= 0 and _under(x + 0.48, y - 0.48) >= 0 and _under(x + 0.48, y + 0.48) >= 0 and _under(x - 0.48, y + 0.48) >= 0:
				continue                                            # (only what's covered from edge to edge: no holes beside a flight of steps)
			var key := Vector2i(floori(x / TILE), floori(y / TILE))
			if not tiles.has(key):
				tiles[key] = Kit.Geo.new()
				used[key] = {}
			var m: Kit.Geo = tiles[key]
			var mine: Dictionary = used[key]
			var c := PackedInt32Array()
			for q: int in [k + NX, k + NX + 1, k + 1, k]:
				var at: int = mine.get(q, -1)
				if at < 0:
					at = m.v.size()
					mine[q] = at
					_corner(m, q)
				c.append(at)
			m.i.append_array(PackedInt32Array([c[0], c[1], c[2], c[0], c[2], c[3]]))
			if x > -14.0 and x < half.x * 2.0 + 10.0 and y > -12.0 and y < half.y * 2.0 + 10.0:
				var f := PackedVector3Array([m.v[c[0]], m.v[c[1]], m.v[c[2]], m.v[c[0]], m.v[c[2]], m.v[c[3]]])
				if hard[k] > 0.5:
					firm.append_array(f)
				else:
					soft.append_array(f)
	sol.add_faces("sand", soft)
	sol.add_faces("stone", firm)
	_crown()
	for e: Array in _c.get("arches", []):
		_arch(e, sol)
	_far(geo)


func _corner(m: Kit.Geo, q: int) -> void:
	var i := q % NX
	var j := q / NX
	var i0 := maxi(i - 1, 0)
	var i1 := mini(i + 1, NX - 1)
	var j0 := maxi(j - 1, 0)
	var j1 := mini(j + 1, NY - 1)
	var x := X0 + i
	var y := Y0 + j
	m.v.append(W(x, y, base[q]))
	m.n.append(Vector3(-(base[j * NX + i1] - base[j * NX + i0]) / (i1 - i0), 1.0, (base[j1 * NX + i] - base[j0 * NX + i]) / (j1 - j0)).normalized())
	var room := coarse(wide, x, y)
	m.c.append(Color(hard[q], clampf(0.5 + lane[q] / 16.0, 0.0, 1.0), smooth(-2.6, 0.4, line[q]), SAND / 255.0))
	m.t.append(Vector2(lerpf(0.50, 1.0, smooth(3.5, 12.0, room)) * lerpf(1.0, 0.72, smooth(-1.6, 0.6, line[q])), lerpf(0.26, 0.04, smooth(4.5, 14.0, room))))


## The top of the massif: you see its domes behind the walls, and it keeps the sun out of the gorge.
func _crown() -> void:
	for j in _cy:
		for i in _cx:
			var x := X0 + i * COARSE
			var y := Y0 + j * COARSE
			crown.v.append(W(x, y, top(x, y) - 0.5))
			crown.c.append(Color(0.5, 0.5, 0.5, ROCK / 255.0))
			crown.t.append(Vector2(1, 0.02))
	for j in _cy:
		for i in _cx:
			var k := j * _cx + i
			var a := crown.v[j * _cx + mini(i + 1, _cx - 1)] - crown.v[j * _cx + maxi(i - 1, 0)]
			var b := crown.v[maxi(j - 1, 0) * _cx + i] - crown.v[mini(j + 1, _cy - 1) * _cx + i]
			var n := b.cross(a).normalized()
			crown.n.append(n if n.y > 0.0 else -n)
			if i < _cx - 1 and j < _cy - 1 and minf(minf(deep[k], deep[k + 1]), minf(deep[k + _cx], deep[k + _cx + 1])) > 3.4:
				crown.i.append_array(PackedInt32Array([k + _cx, k + _cx + 1, k + 1, k + _cx, k + 1, k]))


func _far(geo: Kit.Geo) -> void:
	var x1 := X0 + NX - 1
	var y1 := Y0 + NY - 1
	var lx := [X0 + 1.0, x1 - 1.0]
	var ly := [Y0 + 1.0, y1 - 1.0]
	for k in range(1, 18):
		lx.append(lerpf(lx[0], lx[1], k / 18.0))
		ly.append(lerpf(ly[0], ly[1], k / 18.0))
	var o := 0.0
	var step := 9.0
	while o < float(_land.get("reach", 1500.0)):
		o += step
		step = minf(step * 1.18, 120.0)
		lx.append_array([X0 - o, x1 + o])
		ly.append_array([Y0 - o, y1 + o])
	var xs := _lines(lx, -9999.0, 9999.0)
	var ys := _lines(ly, -9999.0, 9999.0)
	var nx := xs.size()
	for y in ys:
		for x in xs:
			var h := far_h(x, y)
			var q := Vector2(clampf(x, X0 + 1.0, x1 - 1.0), clampf(y, Y0 + 1.0, y1 - 1.0))
			var off := q.distance_to(Vector2(x, y))
			if off < 40.0 and _look_up(line, q.x, q.y) < 2.0:            # the desert goes on where the sand of the map ends, without a step
				h = lerpf(nature(q.x, q.y), h, smooth(0.0, 40.0, off))
			var e := 5.0
			var n := Vector3(far_h(x - e, y) - far_h(x + e, y), e * 2.0, far_h(x, y + e) - far_h(x, y - e)).normalized()
			geo.v.append(W(x, y, h - 0.25))
			geo.n.append(n)
			geo.c.append(Color(0.0, 0.0, 0.0, SAND / 255.0) if h < 12.0 else Color(0.5, 0.5, 0.5, ROCK / 255.0))
			geo.t.append(Vector2(1, 0))
	for j in ys.size() - 1:
		for i in nx - 1:
			var cx := (xs[i] + xs[i + 1]) * 0.5
			var cy := (ys[j] + ys[j + 1]) * 0.5
			if cx > X0 + 1.0 and cx < x1 - 1.0 and cy > Y0 + 1.0 and cy < y1 - 1.0:
				continue
			var d := j * nx + i
			geo.i.append_array(PackedInt32Array([d + nx, d + nx + 1, d + 1, d + nx, d + 1, d]))
	for e: Array in _c.get("buttes", []):
		_butte(geo, e[0], e[1], e[2], e[3])


## A natural bridge: thick where it grows out of the walls, thin in the middle, lumpy all over.
func _arch(e: Array, sol: Kit.Sol) -> void:
	var a := W(e[0], e[1], e[2])
	var b := W(e[3], e[4], e[5])
	var thick: float = e[6]
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var up := side.cross(along).normalized()
	var n := 16
	var sides := 14
	var at := crown.v.size()
	for k in n + 1:
		var t := float(k) / n
		var ends := pow(absf(t * 2.0 - 1.0), 2.2)
		var c := a.lerp(b, t) + Vector3(0, float(e[7]) * (1.0 - pow(t * 2.0 - 1.0, 2.0)), 0)
		for q in sides + 1:
			var g := (q % sides) * TAU / sides
			var d := side * cos(g) * (1.25 + ends * 0.5) + up * sin(g) * (0.85 + ends * 1.5 * (1.0 if sin(g) < 0.0 else 0.4))
			var p := c + d * thick
			p += d.normalized() * (bulge.get_noise_3d(p.x * 2.2, p.y * 2.6, p.z * 2.2) * 1.5 + bulge.get_noise_3d(p.x * 6.0, p.y * 8.0, p.z * 6.0) * 0.45)
			crown.v.append(p)
			crown.c.append(Color(0.5, 0.5, 0.5, ROCK / 255.0))
			crown.t.append(Vector2(0.78 if sin(g) > -0.2 else 0.55, 0.16))
	var row := sides + 1
	for k in n + 1:
		for q in row:
			var x := crown.v[at + k * row + (q + 1) % sides] - crown.v[at + k * row + (q + sides - 1) % sides]
			var y := crown.v[at + mini(k + 1, n) * row + q] - crown.v[at + maxi(k - 1, 0) * row + q]
			var nn := y.cross(x).normalized()
			var c := a.lerp(b, float(k) / n) + Vector3(0, float(e[7]) * (1.0 - pow(float(k) / n * 2.0 - 1.0, 2.0)), 0)
			crown.n.append(nn if nn.dot(crown.v[at + k * row + q] - c) > 0.0 else -nn)
	var f := PackedVector3Array()
	for k in n:
		for q in sides:
			var i := at + k * row + q
			for tri: Array in [[i, i + row, i + row + 1], [i, i + row + 1, i + 1]]:
				var g := (crown.v[tri[2]] - crown.v[tri[0]]).cross(crown.v[tri[1]] - crown.v[tri[0]])
				if g.dot(crown.n[tri[0]] + crown.n[tri[1]] + crown.n[tri[2]]) < 0.0:
					tri = [tri[0], tri[2], tri[1]]
				crown.i.append_array(PackedInt32Array([tri[0], tri[1], tri[2]]))
				f.append_array(PackedVector3Array([crown.v[tri[0]], crown.v[tri[1]], crown.v[tri[2]]]))
	sol.add_faces("stone", f)


## A lone rock in the desert: a skirt of rubble, steep sides, a flat top.
func _butte(geo: Kit.Geo, x: float, y: float, r: float, h: float) -> void:
	var prof := [[1.75, -0.04], [1.35, 0.14], [1.08, 0.30], [0.98, 0.34], [0.95, 0.62], [0.99, 0.66], [0.90, 0.92], [0.80, 0.99], [0.0, 1.02]]
	var sides := 30
	var at := geo.v.size()
	for k in prof.size():
		for q in sides + 1:
			var a := (q % sides) * TAU / sides
			var c := Vector2(cos(a), sin(a))
			var rr := r * float(prof[k][0]) * (1.0 + noise.get_noise_2d(c.x * 26.0 + x, c.y * 26.0 + y) * 0.62 + noise.get_noise_3d(c.x * 70.0, k * 9.0, c.y * 70.0 + x) * 0.05)
			geo.v.append(W(x + c.x * rr, y + c.y * rr, 1.5 + h * float(prof[k][1]) * (1.0 + noise.get_noise_2d(x + c.x * 20.0, y + c.y * 20.0) * (0.12 if rr > 0.1 else 0.0))))
			geo.c.append(Color(0.5, 0.5, 0.5, ROCK / 255.0))
			geo.t.append(Vector2(1, 0.05))
	var row := sides + 1
	for k in prof.size():
		for q in row:
			var a := geo.v[at + k * row + (q + 1) % sides] - geo.v[at + k * row + (q + sides - 1) % sides]
			var b := geo.v[at + mini(k + 1, prof.size() - 1) * row + q] - geo.v[at + maxi(k - 1, 0) * row + q]
			var n := a.cross(b).normalized()
			var out := Vector3(cos((q % sides) * TAU / sides), 0.4, -sin((q % sides) * TAU / sides))
			geo.n.append(n if n.dot(out) > 0.0 else (-n if n.length_squared() > 0.1 else Vector3.UP))
	for k in prof.size() - 1:
		for q in sides:
			var a := at + k * row + q
			geo.i.append_array(PackedInt32Array([a, a + row + 1, a + 1, a, a + row, a + row + 1]))


# ================================================================ names
func place_at(x: float, y: float) -> String:
	if in_rock(x, y):
		return ""
	return super.place_at(x, y)
