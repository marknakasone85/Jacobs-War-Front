extends RefCounted
## What every place's ground has in common. The one spot where plan coordinates (x = east, y = north, metres, (0, 0) = the
## bottom left corner) become the world: the plan's `size` [W, H] is centred, so X = x - W/2, Z = H/2 - y (north = -Z).
##
## town_ground.gd (the harbour, shaped by hand) and site_ground.gd (any other place, shaped by its plan) extend this. Houses,
## props and place_base.gd only ever ask for what's in here:
##   W(x, y, h), wx(x), wz(y), px(X), py(Z)      plan <-> world
##   ground(x, y) -> height                      the outdoor ground: streets, yards, quays, decks; not roofs
##   region(x, y) -> int                         what a spot belongs to; 0 = open country (nature)
##   floor_height(...) -> height                 where a house's ground floor lies
##   place_at(x, y) -> name, street_at(x, y)     "Baker Street", "" = nowhere in particular
##   build_town / build_nature / build_paths     the meshes and the solid shapes (safe on worker threads)

const Kit := preload("res://scripts/line/town_kit.gd")

const NATURE := 0
const PORCH := 1000        # region PORCH + index: a landing or a flight of steps at somebody's door

var plan: Dictionary
var half := Vector2(130.0, 116.0)      # half the plan's size
var porches: Array = []    # {r: [x0, y0, x1, y1], h0, h1, ax}: ax 0 flat, 1 climbs with x (h0 at x0, h1 at x1), 2 with y
var houses: Array = []     # [x0, y0, x1, y1] footprints (no ground is drawn there)
var streets: Array = []    # {name, r: [x0, y0, x1, y1], steps, h}
var paths: Array = []      # {name, pts: PackedVector2Array, w, len, h0, h1, s0, s1}: they needn't run along x or y
var noise: FastNoiseLite
var plinths := false       # carry a house's walls down where the ground outside is lower than its floor
var tops: Array = []       # how high each house's roof is (same order as `houses`), if windows may look out over the neighbours


# ================================================================ plan <-> world
func wx(x: float) -> float:
	return x - half.x


func wz(y: float) -> float:
	return half.y - y


func px(x: float) -> float:
	return x + half.x


func py(z: float) -> float:
	return half.y - z


func W(x: float, y: float, h: float) -> Vector3:
	return Vector3(x - half.x, h, half.y - y)


# ================================================================ what a place fills in
func setup(p: Dictionary) -> void:
	plan = p
	var s: Array = p["size"]
	half = Vector2(float(s[0]), float(s[1])) * 0.5
	noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 7
	noise.frequency = 0.045
	noise.fractal_octaves = 3


## Every house has been planned: from now on several threads ask at once.
func closed() -> void:
	pass


func region(_x: float, _y: float) -> int:
	return NATURE


func ground(_x: float, _y: float) -> float:
	return 0.0


## The open country at a spot, whatever has been built on it.
func nature(_x: float, _y: float) -> float:
	return 0.0


## Where the ground floor of a house lies: level with the ground in front of it (its south side).
func floor_height(_nm: String, x: float, y: float, w: float, _d: float, cfg: Dictionary, _fort: bool) -> float:
	return float(cfg["z0"]) if cfg.has("z0") else ground(x + w * 0.5, y - 0.4)


func place_at(_x: float, _y: float) -> String:
	return ""


func build_town(_geo: Kit.Geo, _sol: Kit.Sol) -> void:
	pass


func build_nature(_geo: Kit.Geo, _sol: Kit.Sol) -> void:
	pass


# ================================================================ sums
static func along(p: Array, y: float) -> float:
	for k in range(1, p.size()):
		if y <= float(p[k][0]):
			var a: Array = p[k - 1]
			var b: Array = p[k]
			return lerpf(float(a[1]), float(b[1]), (y - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001))
	return float(p[-1][1])


static func smooth(a: float, b: float, v: float) -> float:
	var k := clampf((v - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


static func _lines(list: Array, lo: float, hi: float) -> PackedFloat32Array:
	list.sort()
	var out := PackedFloat32Array()
	for v: float in list:
		if v < lo - 0.001 or v > hi + 0.001:
			continue
		if out.is_empty() or v - out[-1] > 0.02:
			out.append(v)
	return out


func street_at(x: float, y: float) -> Dictionary:
	for s in streets:
		var r: Array = s["r"]
		if x > r[0] and x < r[2] and y > r[1] and y < r[3]:
			return s
	return {}


func porch_height(k: int, x: float, y: float) -> float:
	var p: Dictionary = porches[k]
	var r: Array = p["r"]
	match int(p["ax"]):
		1: return lerpf(p["h0"], p["h1"], clampf((x - float(r[0])) / (float(r[2]) - float(r[0])), 0.0, 1.0))
		2: return lerpf(p["h0"], p["h1"], clampf((y - float(r[1])) / (float(r[3]) - float(r[1])), 0.0, 1.0))
	return float(p["h0"])


# ================================================================ footpaths
## Distance from a path and the path's height at the nearest spot; z = metres along it.
func on_path(p: Dictionary, q: Vector2) -> Vector3:
	var pts: PackedVector2Array = p["pts"]
	var best := 1.0e9
	var at := 0.0
	var acc := 0.0
	for k in range(1, pts.size()):
		var c := Geometry2D.get_closest_point_to_segment(q, pts[k - 1], pts[k])
		var d := c.distance_to(q)
		if d < best:
			best = d
			at = acc + c.distance_to(pts[k - 1])
		acc += pts[k].distance_to(pts[k - 1])
	return Vector3(best, path_h(p, at), at)


func path_h(p: Dictionary, s: float) -> float:
	return lerpf(p["h0"], p["h1"], clampf((s - float(p["s0"])) / (float(p["s1"]) - float(p["s0"])), 0.0, 1.0))


func path_at(p: Dictionary, s: float) -> Vector2:
	var pts: PackedVector2Array = p["pts"]
	var acc := 0.0
	for k in range(1, pts.size()):
		var l := pts[k].distance_to(pts[k - 1])
		if s <= acc + l or k == pts.size() - 1:
			return pts[k - 1].lerp(pts[k], clampf((s - acc) / l, 0.0, 1.0))
		acc += l
	return pts[-1]


## The footpaths: broad old steps laid along the carved slope.
func build_paths(geo: Kit.Geo) -> void:
	for p in paths:
		var ln := float(p["len"])
		var climb := float(p["h1"]) - float(p["h0"])
		var n := maxi(8, roundi(climb / 0.15))
		var s0 := float(p["s0"])
		var s1 := float(p["s1"])
		var w := float(p["w"])
		for k in n + 3:
			var a := lerpf(s0, s1, float(k) / n)
			var b := minf(lerpf(s0, s1, float(k + 1) / n), ln)
			if a >= ln - 0.05:
				break
			var pa := path_at(p, a)
			var pb := path_at(p, b)
			var m := (pa + pb) * 0.5
			var dir := (pb - pa)
			if dir.length() < 0.05:
				continue
			var hh := path_h(p, (a + b) * 0.5) + 0.015
			var yaw := atan2(-dir.x, dir.y)
			var xf := Transform3D(Basis(Vector3.UP, yaw), W(m.x, m.y, hh - 0.2))
			geo.obox(xf, Vector3(w, 0.4, dir.length() + 0.5), p.get("col", Color(0.53, 0.50, 0.46, 4 / 255.0)), 1)
			var ea := pa.lerp(pb, 0.04)
			geo.obox(Transform3D(xf.basis, W(ea.x, ea.y, hh - 0.18) + xf.basis.z * 0.2), Vector3(w, 0.37, 0.12), p.get("lip", Kit.C(Kit.PLASTER, 0.68, 0.65, 0.59)), 1)


# ================================================================ steps
## Real-looking steps over a sloping four-cornered patch (you walk on the smooth slope under them).
static func draw_steps(geo: Kit.Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, rise: float = 0.165, lip = null, skirt: float = 0.02) -> void:
	# lo0-lo1 = the low edge, hi0-hi1 = the high edge
	var lo0 := d
	var lo1 := c
	var hi0 := a
	var hi1 := b
	if absf(a.y - b.y) > absf(a.y - d.y):
		if b.y > a.y:
			lo0 = a
			lo1 = d
			hi0 = b
			hi1 = c
		else:
			lo0 = c
			lo1 = b
			hi0 = d
			hi1 = a
	elif d.y > a.y:
		lo0 = b
		lo1 = a
		hi0 = c
		hi1 = d
	var h := hi0.y - lo0.y
	var n := maxi(1, roundi(h / rise))
	var fwd := Vector3(hi0.x - lo0.x, 0, hi0.z - lo0.z).normalized()
	var edge: Color = lip if lip != null else Kit.CK(Kit.PLASTER, Color(0.74, 0.72, 0.67))
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var y0 := lo0.y + h * (t0 + t1) * 0.5
		var yb := lo0.y + h * maxf(0.0, (t0 * 2.0 - 1.0 / n) * 0.5) if k > 0 else lo0.y - skirt
		var p0 := lo0.lerp(hi0, t0)
		var p1 := lo1.lerp(hi1, t0)
		var q0 := lo0.lerp(hi0, t1)
		var q1 := lo1.lerp(hi1, t1)
		p0.y = y0
		p1.y = y0
		q0.y = y0
		q1.y = y0
		var lip0 := p0 + fwd * 0.07
		var lip1 := p1 + fwd * 0.07
		geo.face(lip0, lip1, q1, q0, col, Vector3.UP)
		geo.face(p0, p1, lip1, lip0, edge, Vector3.UP)      # the edge of every step (whitewashed on the island)
		geo.face(p0, p1, Vector3(p1.x, yb, p1.z), Vector3(p0.x, yb, p0.z), col, -fwd)
