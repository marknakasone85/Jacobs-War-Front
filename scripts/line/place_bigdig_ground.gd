extends "res://scripts/line/site_ground.gd"
## The Big Dig's ground: terraces of a giant open pit that wind along it, each 9 m lower than the one before, going down towards
## the west (the evening sun shines on every wall). It has none of site_ground.gd's areas; the plan's "pit" shapes it:
##   "levels": [49, 40, 31, 22, 13, 4, -5]     the height of the rim, the five terraces, and the first one nobody walks on
##   "rims": [{...}, ...]     rims[k] = the edge between levels[k] and levels[k + 1]: one line from south to north
##        "pts": [[x, y], ...]   where it runs, y going up. It's rounded and roughened a little by itself
##        "still": [[y0, y1]]    exactly as drawn there (a building stands against it)
##        "sheer": [[y0, y1]]    a wall straight down; otherwise a steep face with loose rock at its foot (you slide down it)
##        "clean": [[y0, y1]]    no loose rock at its foot      "open": [[y0, y1]]    no bank of rubble along its top
##   "pinch": [[k, y0, y1]]   rims[k] runs right below rims[k - 1] there: one wall, two terraces high
##   "ramps": [{"name", "rim": k, "low": y, "high": y, "land": y, "w": 9.5}]     the haul road goes down along rims[k], from "high" to "low";
##                            from "high" to "land" it lies level with the terrace above and is joined to it
##   "rim_floor": [x0, y0, x1, y1]     the part of the rim people can stand on
## and "roads": [[width, [[x, y], ...]], ...]    where the trucks have driven.
## Everything along the way is kept in tables with a step of 25 cm, so asking for a height is quick.

const Stone := preload("res://scripts/line/place_bigdig_look.gd")

const Y0 := -70.0
const STEP := 0.25
const NT := 1601
const FACE := 2.4          # how far a wall leans back over its height
const SCREE := 2.6         # the loose rock at its foot: how wide, how high (too steep to stand on)
const SCREE_H := 3.2
const BERM := 1.55         # the bank of rubble along every edge: wide, high (nobody can jump over it)
const BERM_H := 1.08
const SOUTH := -60.0       # the terraces are drawn in detail from here to there; place_bigdig_far.gd goes on
const NORTH := 320.0
const EAST := 300.0

var levels: Array = []
var rims: Array = []       # {x, face, scree, berm: PackedFloat32Array}
var ramps: Array = []      # {name, k, y0, y1, y2, lo, hi, w, s}: from the low end y0 up to y1, then level to y2; s = +1 if that's north
var roads: Array = []      # [half width, PackedVector2Array]
var rows := PackedFloat32Array()
var nav := Kit.Sol.new()   # the floors people can get to, for the walking map
var _rough_n: FastNoiseLite
var _heaps: Array = []


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	_rough_n = FastNoiseLite.new()
	_rough_n.seed = 31
	_rough_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_rough_n.frequency = 1.0
	_rough_n.fractal_octaves = 2
	var pit: Dictionary = p["pit"]
	levels = pit["levels"]
	_heaps = p.get("heaps", [])
	for r: Dictionary in pit["rims"]:
		_read_rim(r)
	for e: Array in pit.get("pinch", []):
		_pinch(int(e[0]), float(e[1]), float(e[2]))
	for e: Dictionary in pit.get("ramps", []):
		var k := int(e["rim"])
		ramps.append({"name": e["name"], "k": k, "y0": float(e["low"]), "y1": float(e["high"]), "y2": float(e["land"]), "lo": float(levels[k + 1]), "hi": float(levels[k]), "w": float(e.get("w", 9.5)) + BERM, "s": signf(float(e["high"]) - float(e["low"]))})
	for e: Array in p.get("roads", []):
		var l := PackedVector2Array()
		for q: Array in e[1]:
			l.append(Vector2(q[0], q[1]))
		roads.append([float(e[0]) * 0.5, l])
	var at_ := []
	var y := SOUTH
	while y <= NORTH + 0.01:
		at_.append(y)
		y += 2.0 if y >= -10.0 and y < 268.0 else 6.0 if y < -10.0 or y < 314.0 else NORTH - y if y < NORTH else 1.0
	for r: Dictionary in ramps:
		at_.append_array([r["y0"], float(r["y0"]) + 0.7 * float(r["s"]), r["y1"], r["y2"]])
	for r: Dictionary in pit["rims"]:
		for e: Array in r.get("still", []):
			at_.append_array([float(e[0]) - STEP, float(e[0]), float(e[1]), float(e[1]) + STEP])
		for i in range(1, (r["pts"] as Array).size()):               # where it jumps sideways
			if float(r["pts"][i][1]) - float(r["pts"][i - 1][1]) < 0.6:
				at_.append_array([float(r["pts"][i - 1][1]), float(r["pts"][i][1])])
		for e: Array in r.get("open", []):
			at_.append_array([float(e[0]) - 0.3, float(e[0]), float(e[1]), float(e[1]) + 0.3])
	for e: Array in pit.get("pinch", []):
		at_.append_array([float(e[2]) - STEP, float(e[2])])
	rows = _lines(at_, SOUTH, NORTH)


static func _in(list: Array, y: float, fade: float) -> float:        # 1 inside one of the stretches, 0 further than `fade` outside
	var m := 0.0
	for e: Array in list:
		m = maxf(m, 1.0 - clampf(maxf(float(e[0]) - y, y - float(e[1])) / fade, 0.0, 1.0))
	return m


func _read_rim(r: Dictionary) -> void:
	var pts: Array = r["pts"]
	var raw := PackedFloat32Array()
	raw.resize(NT)
	var k := 1
	for i in NT:
		var y := Y0 + i * STEP
		while k < pts.size() - 1 and y > float(pts[k][1]):
			k += 1
		var a: Array = pts[k - 1]
		var b: Array = pts[k]
		raw[i] = lerpf(float(a[0]), float(b[0]), clampf((y - float(a[1])) / maxf(float(b[1]) - float(a[1]), 0.001), 0.0, 1.0))
	var x := PackedFloat32Array()
	var face := PackedFloat32Array()
	var scree := PackedFloat32Array()
	var berm := PackedFloat32Array()
	var seed_ := rims.size() * 37.0
	for i in NT:
		var y := Y0 + i * STEP
		var still := _in(r.get("still", []), y, 4.0)
		var exact := _in(r.get("still", []), y, STEP * 0.5) > 0.0
		var v := raw[i]
		if not exact:
			var soft := 0.0
			for q in 9:
				soft += raw[clampi(i + (q - 4) * 4, 0, NT - 1)]
			v = soft / 9.0 + (_rough_n.get_noise_2d(y / 21.0, seed_) * 1.7 + _rough_n.get_noise_2d(y / 6.0, seed_ + 9.0) * 0.55) * (1.0 - still)
		var sheer := _in(r.get("sheer", []), y, 2.0)
		x.append(v)
		face.append(lerpf(FACE, 0.1, sheer))
		scree.append(SCREE * (1.0 - maxf(sheer, _in(r.get("clean", []), y, 3.0))))
		berm.append(1.0 - _in(r.get("open", []), y, 0.3))
	rims.append({"x": x, "face": face, "scree": scree, "berm": berm})


func _pinch(k: int, y0: float, y1: float) -> void:
	var up: Dictionary = rims[k - 1]
	var me: Dictionary = rims[k]
	for i in NT:
		var y := Y0 + i * STEP
		if y >= y0 - 0.01 and y < y1 - 0.01:
			up["scree"][i] = 0.0
			me["x"][i] = up["x"][i] - up["face"][i] - 0.02
			me["face"][i] = up["face"][i]
			me["berm"][i] = 0.0
			if up["face"][i] < 1.0:
				me["scree"][i] = 0.0


# ================================================================ heights
static func tab(a: PackedFloat32Array, y: float) -> float:
	var f := clampf((y - Y0) / STEP, 0.0, NT - 1.001)
	var i := int(f)
	return lerpf(a[i], a[i + 1], f - i)


func edge(k: int, y: float) -> float:
	return tab(rims[k]["x"], y)


static func bank(e: float, full: float) -> float:                    # the bank of rubble, e metres in from the edge
	if e < 0.0 or e > BERM or full <= 0.0:
		return 0.0
	var h := 0.0
	if e < 0.45:
		h = lerpf(0.45, 1.0, e / 0.45)
	elif e < 0.95:
		h = 1.0
	else:
		h = 1.0 - (e - 0.95) / (BERM - 0.95)
	return h * BERM_H * full


## How high the wall under rims[k] still is, `d` metres out from its edge.
func rise(k: int, y: float, d: float) -> float:
	var all := float(levels[k]) - float(levels[k + 1])
	var f := tab(rims[k]["face"], y)
	var s := tab(rims[k]["scree"], y)
	var sh := SCREE_H * s / SCREE
	if d < f:
		return lerpf(all, sh, d / f)
	if d < f + s:
		return sh * (1.0 - (d - f) / s)
	return 0.0


## The west side of a ramp at y.
func ramp_edge(r: Dictionary, y: float) -> float:
	return edge(int(r["k"]), y) - tab(rims[int(r["k"])]["face"], y) - float(r["w"])


func ramp_top(r: Dictionary, y: float) -> float:
	return lerpf(r["lo"], r["hi"], clampf((y - float(r["y0"])) / (float(r["y1"]) - float(r["y0"])), 0.0, 1.0))


func ramp_h(r: Dictionary, x: float, y: float) -> float:
	var s := float(r["s"])
	if (y - float(r["y0"])) * s < 0.0 or (float(r["y2"]) - y) * s < -1.1:
		return -999.0
	var x1 := edge(int(r["k"]), y)
	var x0 := x1 - tab(rims[int(r["k"])]["face"], y) - float(r["w"])
	if x > x1:
		return -999.0
	var h := ramp_top(r, y)
	var past := (y - float(r["y2"])) * s
	if past > 0.0:
		return h - past * 9.0 if x > x0 else -999.0
	if x < x0:
		return h - (x0 - x) * 8.5
	return h + maxf(bank(x - x0, clampf((h - float(r["lo"])) / 0.12, 0.0, 1.0)), bank(-past, 1.0))


## How many edges lie east of here = which of the levels this is.
func level_at(x: float, y: float) -> int:
	var k := 0
	while k < rims.size() and x < edge(k, y):
		k += 1
	return k


func ground(x: float, y: float) -> float:
	var k := level_at(x, y)
	var h := float(levels[k])
	if k < rims.size():
		h += bank(x - edge(k, y), tab(rims[k]["berm"], y))
	if k > 0:
		h = maxf(h, float(levels[k]) + rise(k - 1, y, edge(k - 1, y) - x))
	for r: Dictionary in ramps:
		if int(r["k"]) == k - 1:
			h = maxf(h, ramp_h(r, x, y))
	return h + heap_h(x, y)


## The heaps of ore (the plan's "heaps": [x, y, rx, ry, h]) lie on top of it: round cones you can run up.
func heap_h(x: float, y: float) -> float:
	var h := 0.0
	for e: Array in _heaps:
		var d := Vector2((x - float(e[0])) / float(e[2]), (y - float(e[1])) / float(e[3])).length()
		if d < 1.0:
			var t := 1.0 - d
			h = maxf(h, float(e[4]) * (t if t < 0.86 else 0.86 + (t - 0.86) * 0.5) * (1.0 + 0.10 * _rough_n.get_noise_2d(x / 5.0, y / 5.0) * minf(t * 4.0, 1.0)))
	return h


func nature(x: float, y: float) -> float:
	return ground(x, y)


func region(_x: float, _y: float) -> int:
	return NATURE


func floor_height(_nm: String, x: float, y: float, w: float, d: float, cfg: Dictionary, _fort: bool) -> float:
	return float(cfg["z0"]) if cfg.has("z0") else float(levels[level_at(x + w * 0.5, y + d * 0.5)]) + 0.03


# ================================================================ the floors and the ramps
func _road(x: float, y: float) -> Vector2:                         # how much of a road this is (0..1), how far beside its middle
	var best := 1.0e9
	var side := 0.0
	var hw := 1.0
	var q := Vector2(x, y)
	for e: Array in roads:
		var l: PackedVector2Array = e[1]
		for k in range(1, l.size()):
			var c := Geometry2D.get_closest_point_to_segment(q, l[k - 1], l[k])
			var d := c.distance_to(q)
			if d - float(e[0]) < best - hw:
				best = d
				hw = float(e[0])
				side = d * signf((l[k] - l[k - 1]).cross(q - l[k - 1]))
	return Vector2(1.0 - smooth(hw - 0.6, hw + 1.6, best), clampf(side, -7.5, 7.5))


func _floor_point(geo: Kit.Geo, x: float, y: float, h: float, foot: float) -> int:
	var rd := _road(x, y)
	var near := exp(-maxf(0.0, foot - x) / 4.5)
	geo.v.append(W(x, y, h))
	geo.n.append(Vector3.UP)
	geo.c.append(Color(rd.x, 0.5 + rd.y / 16.0, near, Stone.DUST_KIND / 255.0))
	geo.t.append(Vector2(1.0 - 0.34 * near, 0.20 * near))
	return geo.v.size() - 1


## The east end of a terrace's floor: the foot of the wall behind it, or of the ramp that stands there.
func _foot(k: int, y: float, mid: float) -> float:
	if k == 0:
		return EAST
	var x := edge(k - 1, y) - tab(rims[k - 1]["face"], y) - tab(rims[k - 1]["scree"], y)
	for r: Dictionary in ramps:
		if int(r["k"]) == k - 1 and (mid - float(r["y0"])) * float(r["s"]) > 0.0 and (float(r["y2"]) - mid) * float(r["s"]) > 0.0:
			x = minf(x, ramp_edge(r, y) - (ramp_top(r, y) - float(r["lo"])) * 0.115)
	return x


func build_town(geo: Kit.Geo, sol: Kit.Sol) -> void:
	for k in range(0, levels.size() - 1):
		var h := float(levels[k])
		var solid := PackedVector3Array()
		var walked := PackedVector3Array()
		for j in rows.size() - 1:
			var ya := rows[j] + 0.004
			var yb := rows[j + 1] - 0.004
			var mid := (ya + yb) * 0.5
			var x0a := edge(k, ya) + BERM * tab(rims[k]["berm"], ya)
			var x0b := edge(k, yb) + BERM * tab(rims[k]["berm"], yb)
			var x1a := _foot(k, ya, mid)
			var x1b := _foot(k, yb, mid)
			if x1a - x0a < 0.02 and x1b - x0b < 0.02:
				continue
			x1a = maxf(x1a, x0a)
			x1b = maxf(x1b, x0b)
			var xs := []
			var lo := maxf(x0a, x0b) + 0.4
			var hi := minf(x1a, x1b) - 0.4
			var x := ceilf(lo / 3.0) * 3.0
			while x < hi:
				xs.append(x)
				x += 3.0 if x < 270.0 else 9.0
			var pa := [_floor_point(geo, x0a, rows[j], h, x1a)]
			var pb := [_floor_point(geo, x0b, rows[j + 1], h, x1b)]
			for q: float in xs:
				pa.append(_floor_point(geo, q, rows[j], h, x1a))
				pb.append(_floor_point(geo, q, rows[j + 1], h, x1b))
			pa.append(_floor_point(geo, x1a, rows[j], h, x1a))
			pb.append(_floor_point(geo, x1b, rows[j + 1], h, x1b))
			for q in pa.size() - 1:
				geo.i.append_array(PackedInt32Array([pb[q], pb[q + 1], pa[q + 1], pb[q], pa[q + 1], pa[q]]))
			if rows[j] > -36.0 and rows[j + 1] < 296.0:
				var f := [W(x0b, rows[j + 1], h), W(x1b, rows[j + 1], h), W(x1a, rows[j], h), W(x0a, rows[j], h)]
				var two := PackedVector3Array([f[0], f[1], f[2], f[0], f[2], f[3]])
				solid.append_array(two)
				if k > 0 and rows[j] > 1.0 and rows[j + 1] < 259.0:
					walked.append_array(two)
		sol.add_faces("gravel", solid)
		nav.add_faces("gravel", walked)
	var rf: Array = (plan["pit"] as Dictionary)["rim_floor"]
	nav.tri_quad(W(rf[0], rf[3], levels[0]), W(rf[2], rf[3], levels[0]), W(rf[2], rf[1], levels[0]), W(rf[0], rf[1], levels[0]), "gravel")
	for r: Dictionary in ramps:
		_ramp(geo, sol, r)


func _ramp(geo: Kit.Geo, sol: Kit.Sol, r: Dictionary) -> void:
	var k := int(r["k"])
	var a := minf(float(r["y0"]), float(r["y2"]))
	var b := maxf(float(r["y0"]), float(r["y2"]))
	var ys := _lines(Array(rows).filter(func(y: float) -> bool: return y > a - 0.01 and y < b + 0.01), a, b)
	var face := PackedVector3Array()
	var top := PackedVector3Array()
	var last := []
	for y in ys:
		var h := ramp_top(r, y)
		var x1 := edge(k, y)
		var xw := ramp_edge(r, y)
		var full := clampf((h - float(r["lo"])) / 0.12, 0.0, 1.0)
		var inner := x1                                             # (its last metre is inside the rock)
		var wob := 1.0 + 0.11 * _rough_n.get_noise_2d(y * 0.9, 77.0 + k)
		var row := []
		var out_ := (h - float(r["lo"])) * 0.115
		row.append([W(xw - out_, y, float(r["lo"]) - 0.2), Stone.ROCK, Vector2(0.8, 0.12)])
		row.append([W(xw - out_ * 0.45, y, lerpf(r["lo"], h, 0.55)), Stone.ROCK, Vector2(0.95, 0.06)])
		row.append([W(xw, y, h + BERM_H * 0.45 * full), Stone.ROCK, Vector2(1, 0)])
		row.append([W(xw + 0.45, y, h + BERM_H * full * wob), Stone.RUBBLE, Vector2(1, 0)])
		row.append([W(xw + 0.95, y, h + BERM_H * full * wob), Stone.RUBBLE, Vector2(1, 0)])
		row.append([W(xw + BERM, y, h), Stone.RUBBLE, Vector2(0.9, 0.05)])
		var wide := inner - xw - BERM
		for q in 5:
			var t := q / 4.0
			row.append([W(xw + BERM + wide * t, y, h), Color(1.0 - 0.75 * absf(t * 2.0 - 0.9), 0.5 + (t - 0.46) * wide / 16.0, exp(-(1.0 - t) * wide / 3.0), Stone.DUST_KIND / 255.0), Vector2(1.0 - 0.3 * exp(-(1.0 - t) * wide / 4.0), 0.12)])
		if last:
			for q in row.size() - 1:
				var p := [last[q][0], last[q + 1][0], row[q + 1][0], row[q][0]]
				if (p[0] as Vector3).distance_to(p[1]) < 0.01 and (p[2] as Vector3).distance_to(p[3]) < 0.01:
					continue
				var n := Vector3(-1, 0.115, 0) if q < 2 else Vector3.UP
				_quad(geo, [row[q], row[q + 1], last[q + 1], last[q]], n)
				var two := PackedVector3Array([p[3], p[2], p[1], p[3], p[1], p[0]])
				if q < 6 and q != 5:
					face.append_array(two)
				else:
					top.append_array(two)
		last = row
	# the end of the level piece: a bank across it, and the wall down
	var s := float(r["s"])
	var y2 := float(r["y2"])
	var xw := ramp_edge(r, y2)
	var x1 := edge(k, y2) + 0.3
	var hi := float(r["hi"])
	var cols := 7
	var prof := [[y2 + s * 1.04, float(r["lo"]) - 0.2, Stone.ROCK], [y2, hi + 0.45, Stone.ROCK], [y2 - s * 0.45, hi + BERM_H, Stone.RUBBLE], [y2 - s * 0.95, hi + BERM_H, Stone.RUBBLE], [y2 - s * BERM, hi, Stone.RUBBLE]]
	for i in cols:
		var xa := lerpf(xw - 0.2, x1, float(i) / cols)
		var xb := lerpf(xw - 0.2, x1, float(i + 1) / cols)
		for q in prof.size() - 1:
			var e: Array = prof[q]
			var f: Array = prof[q + 1]
			var pts := [W(xa, e[0], e[1]), W(xb, e[0], e[1]), W(xb, f[0], f[1]), W(xa, f[0], f[1])]
			var n := Vector3(0, 0.1, -s) if q == 0 else (Vector3(0, 0.6, -s) if q == 1 else (Vector3.UP if q == 2 else Vector3(0, 0.6, s)))
			var c: Color = f[2]
			geo.face(pts[0], pts[1], pts[2], pts[3], c, n)
			face.append_array(PackedVector3Array([pts[0], pts[1], pts[2], pts[0], pts[2], pts[3]]))
	sol.add_faces("gravel", top)
	sol.add_faces("stone", face)
	nav.add_faces("gravel", top)
	nav.add_faces("stone", face)


func _quad(geo: Kit.Geo, p: Array, toward: Vector3) -> void:        # four [position, colour, light]
	var a: Vector3 = p[0][0]
	var b: Vector3 = p[1][0]
	var c: Vector3 = p[2][0]
	var d: Vector3 = p[3][0]
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1.0e-9:
		n = (d - a).cross(c - a)
	n = n.normalized()
	var turn := n.dot(toward) < 0.0
	if turn:
		n = -n
	if (d - a).cross(c - a).dot(n) * (-1.0 if turn else 1.0) < 0.0:   # a twisted one: two triangles, each looking its own way
		geo.tri(a, b, c, n, p[0][1])
		var n2 := (d - a).cross(c - a).normalized()
		geo.tri(a, c, d, n2 if n2.dot(toward) > 0.0 else -n2, p[0][1])
		return
	var base := geo.v.size()
	for e: Array in p:
		geo.v.append(e[0])
		geo.n.append(n)
		geo.c.append(e[1])
		geo.t.append(e[2])
	geo.i.append_array(PackedInt32Array([base, base + 3, base + 2, base, base + 2, base + 1]) if turn else PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))


# ================================================================ the walls
func build_nature(geo: Kit.Geo, sol: Kit.Sol) -> void:
	for k in rims.size():
		_wall(geo, sol, k)


## For the walking map only: both ends of every gap in a bank reach a little further, so nobody cuts the corner too close.
func gap_posts(out: Kit.Sol) -> void:
	for k in rims.size():
		for e: Array in ((plan["pit"] as Dictionary)["rims"][k] as Dictionary).get("open", []):
			for s: float in [0.0, 1.0]:
				var y := float(e[int(s)]) + (0.12 if s == 0.0 else -0.12)
				out.cbox(W(edge(k, y) + BERM * 0.5, y, float(levels[k]) + 0.6), Vector3(BERM + 0.2, 1.2, 0.36), 0.0, "stone")


func _wall(geo: Kit.Geo, sol: Kit.Sol, k: int) -> void:
	var r: Dictionary = rims[k]
	var hi := float(levels[k])
	var lo := float(levels[k + 1])
	var nj := rows.size()
	var parts := 6                                                 # of the face, from the edge down
	var ni := 4 + parts + 2
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var lit := PackedVector2Array()
	for j in nj:
		var y := rows[j]
		var x := tab(r["x"], y)
		var f := tab(r["face"], y)
		var s := tab(r["scree"], y)
		var b := tab(r["berm"], y)
		var sh := SCREE_H * s / SCREE
		var wob := 1.0 + 0.13 * _rough_n.get_noise_2d(y * 0.8, 11.0 + k * 5.0)
		pos.append(W(x + BERM * b, y, hi))
		pos.append(W(x + 0.95 * b, y, hi + BERM_H * b * wob))
		pos.append(W(x + 0.45 * b, y, hi + BERM_H * b * maxf(wob, 0.98)))
		pos.append(W(x, y, hi + BERM_H * 0.45 * b))
		for q in 4:
			col.append(Stone.RUBBLE if b > 0.05 else Stone.ROCK)
			lit.append(Vector2(1.0, 0.0))
		var amp := clampf((f - 0.2) / 1.6, 0.0, 1.0)
		for q in range(1, parts + 1):
			var t := float(q) / parts
			var h := lerpf(hi, lo + sh - 0.15, t)
			var d := f * t
			if q < parts or s > 0.5:
				d += amp * (0.75 * _rough_n.get_noise_2d(y / 3.6 + k * 13.0, h / 2.6) - 0.35 * absf(_rough_n.get_noise_2d(y / 1.7, h / 1.3 + k * 7.0))) * (0.5 + 0.5 * sin(t * PI))
				d = maxf(d, 0.05)
			pos.append(W(x - d, y, h if q < parts else lo + sh))
			col.append(Stone.ROCK)
			lit.append(Vector2(lerpf(1.0, 0.82, t), 0.10 * t))
		var foot := f + s
		var hump := _rough_n.get_noise_2d(y / 2.8, 60.0 + k)
		pos.append(W(x - f - s * 0.5, y, lo + sh * clampf(0.52 + 0.16 * hump, 0.3, 0.75)))
		pos.append(W(x - foot, y, lo - 0.02))
		for q in 2:
			col.append(Stone.SCREE_COL if s > 0.05 else Stone.ROCK)
			lit.append(Vector2(0.80 if q == 0 else 0.72, 0.16))
	var base := geo.v.size()
	for j in nj:
		for i in ni:
			var c := j * ni + i
			var e := pos[j * ni + mini(i + 1, ni - 1)] - pos[j * ni + maxi(i - 1, 0)]
			var n := pos[mini(j + 1, nj - 1) * ni + i] - pos[maxi(j - 1, 0) * ni + i]
			var nn := n.cross(e)                                    # (north x (west and down) = west and up)
			geo.v.append(pos[c])
			geo.n.append(nn.normalized() if nn.length_squared() > 1.0e-10 else Vector3(-1, 0.2, 0).normalized())
			geo.c.append(col[c])
			geo.t.append(lit[c])
	var stone := PackedVector3Array()
	var loose := PackedVector3Array()
	for j in nj - 1:
		for i in ni - 1:
			var a := j * ni + i
			var q := [a, a + 1, a + ni + 1, a + ni]
			for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				if (pos[t[1]] - pos[t[0]]).cross(pos[t[2]] - pos[t[0]]).length() < 1.0e-4:
					continue
				geo.i.append_array(PackedInt32Array([base + t[0], base + t[1], base + t[2]]))
				if rows[j] > -36.0 and rows[j + 1] < 296.0:
					(loose if i < 3 or i >= ni - 3 else stone).append_array(PackedVector3Array([pos[t[0]], pos[t[1]], pos[t[2]]]))
	sol.add_faces("stone", stone)
	sol.add_faces("gravel", loose)
	var r2 := RandomNumberGenerator.new()                          # stones on the bank and at the foot: looks only
	r2.seed = 90 + k
	var y := -20.0
	while y < 280.0:
		y += r2.randf_range(0.7, 2.6)
		if tab(r["berm"], y) > 0.9:
			var e := r2.randf_range(0.1, 1.3)
			var s := r2.randf_range(0.22, 0.62)
			_lump(geo, W(tab(r["x"], y) + e, y, hi + bank(e, 1.0) + s * 0.05), s, r2)
		if tab(r["scree"], y) > 2.0 and k < 5:
			for q in 2:
				var s := r2.randf_range(0.18, 0.75)
				var d := r2.randf_range(-0.8, 2.0)
				_lump(geo, W(tab(r["x"], y) - FACE - SCREE + maxf(d, 0.0) - minf(d, 0.0) * -1.0, y, lo + maxf(d, 0.0) * SCREE_H / SCREE + s * 0.08), s if d > -0.3 else minf(s, 0.28), r2)


## A stone: a small lumpy ball with flat sides.
func _lump(m: Kit.Geo, o: Vector3, s: float, r: RandomNumberGenerator) -> void:
	var b := Basis(Vector3(r.randf() - 0.5, r.randf() - 0.5, r.randf() - 0.5).normalized(), r.randf() * TAU) * Basis.from_scale(Vector3(s * r.randf_range(0.8, 1.2), s * r.randf_range(0.6, 0.9), s))
	var tone := r.randf_range(0.40, 0.56)
	var c := Color(tone, tone, tone, 47 / 255.0)
	var p := []
	for e: Vector3 in [Vector3(-1, -0.6, -0.8), Vector3(0.9, -0.7, -0.9), Vector3(1.0, -0.6, 0.8), Vector3(-0.8, -0.7, 1.0), Vector3(-0.7, 0.6, -0.6), Vector3(0.6, 0.7, -0.7), Vector3(0.8, 0.5, 0.6), Vector3(-0.6, 0.7, 0.7)]:
		p.append(o + b * (e * r.randf_range(0.55, 0.75)))
	for q: Array in [[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [0, 1, 2, 3]]:
		var mid := ((p[q[0]] + p[q[1]] + p[q[2]] + p[q[3]]) as Vector3) * 0.25
		m.tri(p[q[0]], p[q[1]], p[q[2]], mid - o, c)
		m.tri(p[q[0]], p[q[2]], p[q[3]], mid - o, c)


func build_paths(_geo: Kit.Geo) -> void:
	pass


# ================================================================ names
const NAMES := ["the rim", "the top terrace", "the second terrace", "the third terrace", "the fourth terrace", "the pit floor", "the pit"]

func place_at(x: float, y: float) -> String:
	for z: Array in plan.get("zones", []):
		if x >= float(z[1]) and x <= float(z[1]) + float(z[3]) and y >= float(z[2]) and y <= float(z[2]) + float(z[4]):
			return z[0]
	var k := level_at(x, y)
	for r: Dictionary in ramps:
		if int(r["k"]) == k - 1 and ramp_h(r, x, y) > float(r["lo"]) + 0.2:
			return r["name"]
	return NAMES[k]
