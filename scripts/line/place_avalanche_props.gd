extends "res://scripts/line/site_props.gd"
## What stands about out of doors at Avalanche Station: both cable car platforms with their cables, snow walls ploughed up
## beside the lanes, lamp posts with little lights between them, fences, snowmobiles, sledges, a snow groomer, the kennels, the
## cliff with the tunnel's portal, the forest, the peaks all round, and the radar dish (dish_node: the place makes it turn).
## More kinds for the plan's "things": fir, heap, snowmobile, groomer, sledge, sledge_broken, barrier, bigcrates, log, rock (with a
## size instead of degrees). More keys: "fences": [[[x, y], ...], ...], "rims": [{"h": [from, to], "pts": [...]}] edges that don't
## go all the way down (there are rooms under the plateau).

const Snow := preload("res://scripts/line/place_avalanche_look.gd")
const CONC := Color(0.46, 0.46, 0.455, 5 / 255.0)
const STEEL := Color(0.22, 0.24, 0.25, 7 / 255.0)
const RED := Color(0.55, 0.075, 0.055, 7 / 255.0)
const YELLOW := Color(0.72, 0.50, 0.05, 7 / 255.0)
const TIMBER := Color(0.30, 0.205, 0.135, 2 / 255.0)
const BLACK := Color(0.045, 0.045, 0.05, 16 / 255.0)
const SHADE := Vector2(0.62, 0.0)
const CABLE := 5.0                      # the cable is this high above a cabin's floor

class Under:                            # the light under a roof that is open at the sides: day from the edges, lamps
	var g: Ground
	var r: Array                         # [x0, y0, x1, y1] of the roof
	var shut := ""                       # a side with a wall: no day from there
	var lamps := PackedVector3Array()
	var warm := 0.62

	func light_at(p: Vector3) -> Vector2:
		var x := g.px(p.x)
		var y := g.py(p.z)
		var d := 99.0
		if shut != "n":
			d = float(r[3]) - y
		d = minf(d, minf(minf(x - float(r[0]), float(r[2]) - x), y - float(r[1])))
		var a := 0.40 + 0.52 * exp(-maxf(d, 0.0) / 4.2)
		var w := 0.0
		for l in lamps:
			w += warm / (1.0 + p.distance_squared_to(l) * 0.13)
		return Vector2(minf(a, 0.94), minf(w, 1.2))

var peaks := Kit.Geo.new()


func parts() -> Array:
	return [_platform, _upper_platform, _portal, sandbag_walls, _kennel, things, _snow_walls, _strings, _fences, _ridge_side, _rim_banks, _cables, _forest, _peaks, edges]


func edges() -> void:
	super.edges()
	for e: Dictionary in plan.get("rims", []):
		var p: Array = e["pts"]
		for k in range(1, p.size()):
			edge(p[k - 1][0], p[k - 1][1], p[k][0], p[k][1], e["h"][0], e["h"][1])
	var r: Dictionary = g._ridge                                   # both sides of the ridge path, a little way down and up only
	var hw := float(r["w"]) * 0.5 + 0.1
	var n := roundi(float(r["len"]) / 6.0)
	for s: float in [-1.0, 1.0]:
		var ends: Array = plan["ridge_ends"][0 if s < 0.0 else 1]    # where it meets the plateau's rim and the platform's
		var last := Vector2(ends[0][0], ends[0][1])
		for k in n + 1:
			var q := float(r["len"]) * k / n
			var c := g.path_at(r, q)
			var d := (g.path_at(r, minf(q + 0.6, float(r["len"]))) - g.path_at(r, maxf(q - 0.6, 0.0))).normalized()
			var p := c + Vector2(-d.y, d.x) * hw * s
			var h := g.path_h(r, q)
			edge(last.x, last.y, p.x, p.y, h - 2.6, h + 12.0)
			last = p
		edge(last.x, last.y, ends[1][0], ends[1][1], 39.0, 56.0)


# ================================================================ small helpers
func B3(yaw: float) -> Basis:
	return Basis(Vector3.UP, yaw)


## A box of a thing standing at c, turned by bs.
func tb(m: Kit.Geo, c: Vector3, bs: Basis, x0: float, y0: float, z0_: float, x1: float, y1: float, z1: float, col: Color, skip: int = 1) -> void:
	m.obox(Transform3D(bs, c + bs * Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0_ + z1) * 0.5)), Vector3(x1 - x0, y1 - y0, z1 - z0_), col, skip)


## How the ground leans at a spot, as a basis with -Z along `yaw`.
func lean(x: float, y: float, yaw: float, half_: float = 1.2) -> Basis:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	var up := func(v: Vector3) -> float: return g.ground(x + v.x * half_, y - v.z * half_)
	var ff := (f * half_ * 2.0 + Vector3(0, up.call(f) - up.call(-f), 0)).normalized()
	var rr := (r * half_ * 2.0 + Vector3(0, up.call(r) - up.call(-r), 0)).normalized()
	var u := rr.cross(ff).normalized()
	return Basis(ff.cross(u).normalized(), u, -ff)


func thing(kind: String, x: float, y: float, yaw: float) -> void:
	match kind:
		"fir": _fir(x, y)
		"heap": _pile(x, y)
		"snowmobile": _snowmobile(x, y, yaw)
		"groomer": _groomer(x, y, yaw)
		"sledge": _sledge(x, y, yaw, false)
		"sledge_broken": _sledge(x, y, yaw, true)
		"barrier": _barrier(x, y, yaw)
		"bigcrates": _bigcrates(x, y)
		"log": _log(x, y, yaw)
		"rock":
			var s := rad_to_deg(yaw)
			_rock(x, y, g.ground(x, y) + s * 0.10, s, true)
			take(x, y, s * 0.55)
		_: super.thing(kind, x, y, yaw)


## Is this spot at least `more` metres beside every lane?
func off_lanes(x: float, y: float, more: float) -> bool:
	for p: Dictionary in g.paths:
		if g.on_path(p, Vector2(x, y)).x < float(p["w"]) * 0.5 + more:
			return false
	return true


## The kit's trees have a dark tip: put a hat of snow on it.
func _tree(kind: String, x: float, y: float, h: float, s: float) -> void:
	super._tree(kind, x, y, h, s)
	if not kind in ["spruce_snow", "fir_snow"]:
		return
	var xf: Transform3D = trees[kind][-1]
	var tall := 15.0 if kind == "spruce_snow" else 12.0
	var tip := xf * Vector3(0, tall + 0.42, 0)
	geo(x, y).tube(xf * Vector3(0, tall - 1.15, 0), tip, 0.36 * s, 0.03, 7, Snow.WHITE, true, false)


func _fir(x: float, y: float) -> void:
	if not clear_of(x, y, 0.35) or not off_lanes(x, y, 1.3):
		return
	var s := rng.randf_range(0.62, 0.92)
	_tree("spruce_snow" if rng.randf() < 0.55 else "fir_snow", x, y, g.ground(x, y) - 0.1, s)
	var h := g.ground(x, y)
	solid(x - 0.2, y - 0.2, h - 0.3, x + 0.2, y + 0.2, h + 2.6, "wood")
	take(x, y, 0.55)
	cover(x, y, h, Vector3(0.75, 1.7, 0.75), 0.0)
	_mound(x, y, 1.0, 0.24)


## A little snow against the foot of something.
func _mound(x: float, y: float, r: float, h: float) -> void:
	geo(x, y, true).dome(W(x, y, g.ground(x, y) - 0.06), Vector3(r, h, r), 10, 3, Snow.WHITE)


func _pile(x: float, y: float) -> void:
	if not clear_of(x, y, 1.5) or not off_lanes(x, y, 1.6):
		return
	take(x, y, 1.6)
	var a := rng.randf() * PI
	var d := Vector3(cos(a), 0, sin(a))
	var c := W(x, y, 0)
	var pts := PackedVector3Array()
	for t: float in [-1.7, -1.1, -0.35, 0.4, 1.1, 1.7]:
		var p := c + d * t
		p.y = g.ground(g.px(p.x), g.py(p.z))
		pts.append(p)
	Snow.heap(geo(x, y), pts, 1.9, 1.35, rng)
	c.y = g.ground(x, y)
	sol.cbox(c + Vector3(0, 0.5, 0), Vector3(2.5, 1.2, 1.25), -a, "snow")
	cover_boxes.append([c, Vector3(2.5, 1.1, 1.35), -a, place])


# ================================================================ machines and sledges
func _snowmobile(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.5)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := lean(x, y, -yaw)
	var paint: Color = [RED, Kit.C(Kit.METAL, 0.72, 0.48, 0.05), Kit.C(Kit.METAL, 0.09, 0.22, 0.40), Kit.C(Kit.METAL, 0.20, 0.22, 0.20)][rng.randi() % 4]
	tb(m, c, bs, -0.24, 0.05, -0.10, 0.24, 0.40, 1.35, BLACK, 0)                      # the track
	for q in 9:
		tb(m, c, bs, -0.25, 0.02, -0.06 + q * 0.16, 0.25, 0.055, 0.0 + q * 0.16, STEEL)
	tb(m, c, bs, -0.33, 0.36, -0.95, 0.33, 0.62, 0.25, paint, 0)                      # the bonnet: three slanting pieces
	m.obox(Transform3D(bs * Basis(Vector3.RIGHT, 0.42), c + bs * Vector3(0, 0.66, -0.50)), Vector3(0.62, 0.20, 0.86), paint, 0)
	m.obox(Transform3D(bs * Basis(Vector3.RIGHT, -0.9), c + bs * Vector3(0, 0.98, -0.18)), Vector3(0.52, 0.03, 0.46), Kit.C(Kit.PLAIN, 0.16, 0.20, 0.23), 0)
	tb(m, c, bs, -0.19, 0.42, 0.10, 0.19, 0.66, 1.25, BLACK, 0)                        # the seat
	m.obox(Transform3D(bs * Basis(Vector3.RIGHT, -0.25), c + bs * Vector3(0, 0.74, 1.12)), Vector3(0.34, 0.16, 0.30), BLACK, 0)
	tb(m, c, bs, -0.22, 0.40, 1.25, 0.22, 0.52, 1.55, STEEL, 0)
	m.tube(c + bs * Vector3(-0.36, 0.99, 0.0), c + bs * Vector3(0.36, 0.99, 0.0), 0.02, 0.02, 6, BLACK, true, true)
	m.tube(c + bs * Vector3(0, 0.6, -0.1), c + bs * Vector3(0, 0.99, 0.0), 0.02, 0.02, 5, BLACK)
	for s: float in [-1.0, 1.0]:                                                     # two skis in front
		tb(m, c, bs, s * 0.42 - 0.07, 0.03, -1.30, s * 0.42 + 0.07, 0.06, -0.25, paint, 0)
		m.obox(Transform3D(bs * Basis(Vector3.RIGHT, 0.6), c + bs * Vector3(s * 0.42, 0.12, -1.38)), Vector3(0.14, 0.03, 0.26), paint, 0)
		m.tube(c + bs * Vector3(s * 0.42, 0.06, -0.72), c + bs * Vector3(s * 0.20, 0.42, -0.55), 0.025, 0.025, 5, STEEL)
		m.dome(c + bs * Vector3(s * 0.18, 0.62, -0.96), Vector3(0.09, 0.07, 0.05), 7, 3, Kit.C(Kit.PLAIN, 0.80, 0.80, 0.74), -PI * 0.5)
	sol.cbox(c + Vector3(0, 0.44, 0) + B3(-yaw) * Vector3(0, 0, 0.1), Vector3(0.75, 0.88, 2.5), -yaw, "metal")
	cover_boxes.append([c, Vector3(0.8, 0.90, 2.5), -yaw, place])


## The machine that presses the lanes flat: broad tracks, a cab with windows all round, a blade in front.
func _groomer(x: float, y: float, yaw: float) -> void:
	take(x, y, 3.0)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := lean(x, y, -yaw, 2.0)
	for s: float in [-1.0, 1.0]:
		tb(m, c, bs, s * 1.35 - 0.55, 0.0, -2.2, s * 1.35 + 0.55, 0.78, 2.2, BLACK, 0)
		for q in 15:
			tb(m, c, bs, s * 1.35 - 0.60, -0.02, -2.15 + q * 0.3, s * 1.35 + 0.60, 0.82, -2.07 + q * 0.3, STEEL)
	tb(m, c, bs, -0.9, 0.35, -2.3, 0.9, 1.25, 2.4, RED, 0)
	tb(m, c, bs, -1.75, 0.82, -1.0, 1.75, 1.02, 2.3, RED, 0)
	tb(m, c, bs, -0.95, 1.25, -1.9, 0.95, 1.65, 0.1, RED, 1)
	tb(m, c, bs, -0.92, 1.65, -1.85, 0.92, 2.55, 0.05, Kit.C(Kit.PLAIN, 0.09, 0.12, 0.14), 3)
	for e: Vector2 in [Vector2(-0.95, -1.9), Vector2(0.87, -1.9), Vector2(-0.95, 0.02), Vector2(0.87, 0.02)]:
		tb(m, c, bs, e.x, 1.6, e.y, e.x + 0.08, 2.6, e.y + 0.08, RED, 3)
	tb(m, c, bs, -1.05, 2.55, -2.05, 1.05, 2.68, 0.2, RED, 0)
	for s: float in [-0.8, -0.3, 0.3, 0.8]:
		tb(m, c, bs, s - 0.1, 2.68, -2.0, s + 0.1, 2.84, -1.9, Kit.C(Kit.PLAIN, 0.82, 0.80, 0.70), 0)
	m.obox(Transform3D(bs * Basis(Vector3.RIGHT, 0.18), c + bs * Vector3(0, 0.55, -3.0)), Vector3(4.0, 1.05, 0.10), Kit.C(Kit.METAL, 0.70, 0.47, 0.05), 0)
	for s: float in [-0.7, 0.7]:
		m.tube(c + bs * Vector3(s, 0.6, -2.2), c + bs * Vector3(s, 0.5, -2.95), 0.07, 0.07, 6, STEEL)
	tb(m, c, bs, -1.8, 0.10, 2.6, 1.8, 0.45, 3.1, STEEL, 0)
	sol.cbox(c + Vector3(0, 0.6, 0), Vector3(3.8, 1.3, 4.6), -yaw, "metal")
	sol.cbox(c + B3(-yaw) * Vector3(0, 1.9, -0.9), Vector3(1.9, 1.6, 2.0), -yaw, "metal")
	sol.cbox(c + B3(-yaw) * Vector3(0, 0.55, -3.0), Vector3(4.0, 1.1, 0.4), -yaw, "metal")
	sol.cbox(c + B3(-yaw) * Vector3(0, 0.4, 2.75), Vector3(3.6, 0.9, 0.8), -yaw, "metal")
	cover_boxes.append([c, Vector3(3.8, 1.25, 6.4), -yaw, place])


func _sledge(x: float, y: float, yaw: float, broken: bool) -> void:
	if not broken and not clear_of(x, y, 0.55):
		return
	take(x, y, 0.8)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y, not broken)
	var bs := lean(x, y, -yaw, 0.6)
	if broken:                                                     # a long one for goods, on its side across the way
		bs = bs * Basis(Vector3(0, 0, 1), 1.25)
		c.y += 0.32
	var k := 1.6 if broken else 1.0
	for s: float in [-0.24, 0.24]:
		tb(m, c, bs, s * k - 0.02, 0.02, -0.5 * k, s * k + 0.02, 0.05, 0.62 * k, STEEL, 0)
		m.tube(c + bs * Vector3(s * k, 0.035, -0.5 * k), c + bs * Vector3(s * k, 0.32 * k, -0.74 * k), 0.018, 0.018, 5, PINE, true, true)
		for z: float in [-0.35, 0.10, 0.52]:
			m.tube(c + bs * Vector3(s * k, 0.04, z * k), c + bs * Vector3(s * k * 0.92, 0.27 * k, z * k), 0.018, 0.018, 5, PINE)
	for q in 5:
		tb(m, c, bs, (-0.24 + q * 0.105) * k, 0.27 * k, -0.55 * k, (-0.175 + q * 0.105) * k, 0.295 * k, 0.60 * k, PINE if q % 2 else OAK, 0)
	if broken:
		sol.cbox(W(x, y, g.ground(x, y) + 0.28), Vector3(0.9, 0.56, 1.9), -yaw, "wood")


## A concrete block, painted yellow and black at the ends: what the Regent's people brought up here.
func _barrier(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.8):
		return
	take(x, y, 1.2)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := B3(-yaw)
	var rows := [[0.32, 0.0], [0.32, 0.10], [0.16, 0.42], [0.10, 1.0]]
	for q in 3:
		for s: float in [-1.0, 1.0]:
			var a: Array = rows[q]
			var b: Array = rows[q + 1]
			m.face(c + bs * Vector3(-1.1, b[1], s * float(b[0])), c + bs * Vector3(1.1, b[1], s * float(b[0])), c + bs * Vector3(1.1, a[1], s * float(a[0])), c + bs * Vector3(-1.1, a[1], s * float(a[0])), CONC, bs * Vector3(0, 0.2, s))
			m.face(c + bs * Vector3(s * 1.1, b[1], -float(b[0])), c + bs * Vector3(s * 1.1, b[1], b[0]), c + bs * Vector3(s * 1.1, a[1], a[0]), c + bs * Vector3(s * 1.1, a[1], -float(a[0])), YELLOW, bs * Vector3(s, 0, 0))
	tb(m, c, bs, -1.1, 0.98, -0.10, 1.1, 1.0, 0.10, CONC)
	sol.cbox(c + Vector3(0, 0.5, 0), Vector3(2.2, 1.0, 0.5), -yaw, "concrete")
	cover_boxes.append([c, Vector3(2.2, 1.0, 0.55), -yaw, place])


func _bigcrates(x: float, y: float) -> void:
	if not clear_of(x, y, 1.3):
		return
	take(x, y, 1.6)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var yaw := rng.randf_range(-0.3, 0.3)
	var bs := B3(yaw)
	var army := Kit.C(Kit.WOOD, 0.27, 0.30, 0.17)
	for e: Array in [[-0.72, 0.62, 0.0, 1.24, army], [0.62, 0.58, 0.05, 1.16, PINE], [-0.2, 1.72, 0.0, 0.92, army]]:
		_crate(m, Transform3D(bs * B3(rng.randf_range(-0.07, 0.07)), c + bs * Vector3(e[0], e[1], e[2])), e[3], e[4])
	sol.cbox(c + Vector3(0, 0.6, 0), Vector3(2.6, 1.22, 1.26), yaw, "wood")
	sol.cbox(c + bs * Vector3(-0.2, 1.7, 0), Vector3(0.95, 0.95, 0.95), yaw, "wood")
	cover_boxes.append([c, Vector3(2.6, 1.22, 1.3), yaw, place])


## A fallen spruce across the ridge: low enough to jump, and there's room to go round its end.
func _log(x: float, y: float, yaw: float) -> void:
	var a := Vector3(cos(yaw), 0, sin(yaw))
	var c := W(x, y, 0)
	var p := c - a * 1.9
	var q := c + a * 2.3
	p.y = g.ground(g.px(p.x), g.py(p.z)) + 0.20
	q.y = g.ground(g.px(q.x), g.py(q.z)) + 0.24
	var m := geo(x, y)
	m.tube(p, q, 0.21, 0.26, 10, OAK, true, true)
	for k in 6:
		var o := p.lerp(q, 0.1 + k * 0.14)
		var ang := k * 2.3
		m.tube(o, o + Vector3(sin(ang) * a.z, absf(cos(ang)) * 0.8 + 0.1, -sin(ang) * a.x) * rng.randf_range(0.35, 0.7), 0.035, 0.012, 5, OAK)
	Snow.heap(m, PackedVector3Array([p + Vector3(0, 0.12, 0), p.lerp(q, 0.2) + Vector3(0, 0.13, 0), p.lerp(q, 0.6) + Vector3(0, 0.14, 0), p.lerp(q, 0.92) + Vector3(0, 0.15, 0)]), 0.30, 0.16, rng)
	sol.cbox((p + q) * 0.5, Vector3(p.distance_to(q), 0.5, 0.46), atan2(-a.z, a.x), "wood")
	take(x, y, 1.6)


# ================================================================ snow walls and lights along the lanes
func _snow_walls() -> void:
	for p: Dictionary in g.paths:
		if p.get("steps", false) or p == g._ridge:
			continue
		var hw := float(p["w"]) * 0.5
		var s := 3.2
		while s < float(p["len"]) - 3.2:
			for side: float in [-1.0, 1.0]:
				if rng.randf() < 0.80:
					_snow_wall(p, s, side * (hw + 0.62), 3.3 + rng.randf() * 0.5)
			s += 5.1


func _snow_wall(p: Dictionary, s: float, off: float, ln: float) -> void:
	var pts := PackedVector3Array()
	for t: float in [-0.5, -0.36, 0.0, 0.36, 0.5]:
		var q := clampf(s + t * ln, 0.2, float(p["len"]) - 0.2)
		var c := g.path_at(p, q)
		var d := (g.path_at(p, q + 0.2) - g.path_at(p, q - 0.2)).normalized()
		var v := c + Vector2(-d.y, d.x) * off
		if absf(t) != 0.36 and not clear_of(v.x, v.y, 0.62):
			return
		for o: Dictionary in g.paths:
			if o != p and g.on_path(o, v).x < float(o["w"]) * 0.5 + 0.75:
				return
		pts.append(W(v.x, v.y, g.ground(v.x, v.y)))
	var m := pts[2]
	var x := g.px(m.x)
	var y := g.py(m.z)
	if absf(pts[0].y - pts[4].y) > 1.5:
		return
	place = g.place_at(x, y)
	var h := rng.randf_range(1.0, 1.3)
	Snow.heap(geo(x, y), pts, 1.25, h, rng)
	var a := pts[0].lerp(pts[4], 0.06)
	var b := pts[0].lerp(pts[4], 0.94)
	var flat := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var sd := Vector3(-flat.z, 0, flat.x) * 0.40
	var top := Vector3(0, h * 0.90, 0)
	var low := Vector3(0, -0.35, 0)
	sol.hull(PackedVector3Array([a + sd + low, a - sd + low, b + sd + low, b - sd + low, a + sd * 0.7 + top, a - sd * 0.7 + top, b + sd * 0.7 + top, b - sd * 0.7 + top]), "snow")
	cover_boxes.append([m, Vector3(a.distance_to(b), h * 0.92, 0.80), atan2(-flat.z, flat.x), place])
	for k in 3:
		take(g.px(pts[k * 2].x), g.py(pts[k * 2].z), 0.45)


## Lamp posts along the terraces with a string of little lights from one to the next.
func _strings() -> void:
	for p: Dictionary in g.paths:
		if not p["name"] in ["Lower Lane", "Middle Lane", "Upper Lane"]:
			continue
		var last := Vector3.INF
		var s := 4.0
		while s < float(p["len"]) - 3.0:
			var c := g.path_at(p, s)
			var d := (g.path_at(p, s + 0.3) - g.path_at(p, s - 0.3)).normalized()
			var v := c + Vector2(-d.y, d.x) * (float(p["w"]) * 0.5 + 0.35) * -1.0
			if clear_of(v.x, v.y, 0.12):
				var foot := W(v.x, v.y, g.ground(v.x, v.y))
				_lamp_tall(v.x, v.y)
				var tip := foot + Vector3(0, 3.95, 0)
				if last != Vector3.INF and last.distance_to(tip) < 21.0:
					_string(last, tip)
				last = tip
				s += 12.5
			else:
				s += 1.1
	for e: Array in [[[62.0, 47.0], [76.0, 47.4], [90.0, 48.0]], [[124.0, 48.4], [138.0, 47.4], [151.0, 47.0]]]:      # and round the station square
		var last := Vector3.INF
		for v: Array in e:
			if clear_of(v[0], v[1], 0.12):
				_lamp_tall(v[0], v[1])
				var tip := W(v[0], v[1], g.ground(v[0], v[1]) + 3.95)
				if last != Vector3.INF:
					_string(last, tip)
				last = tip


func _lamp_tall(x: float, y: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.box(c.x - 0.07, c.y - 0.2, c.z - 0.07, c.x + 0.07, c.y + 4.0, c.z + 0.07, TIMBER, 1)
	m.box(c.x - 0.15, c.y + 3.30, c.z - 0.15, c.x + 0.15, c.y + 3.66, c.z + 0.15, Kit.C(Kit.GLOW, 1.0, 0.62, 0.28))
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.box(c.x + e.x * 0.16 - 0.02, c.y + 3.26, c.z + e.y * 0.16 - 0.02, c.x + e.x * 0.16 + 0.02, c.y + 3.70, c.z + e.y * 0.16 + 0.02, IRON, 3)
	m.box(c.x - 0.22, c.y + 3.68, c.z - 0.22, c.x + 0.22, c.y + 3.75, c.z + 0.22, IRON)
	m.dome(c + Vector3(0, 3.74, 0), Vector3(0.25, 0.18, 0.25), 8, 3, Snow.WHITE)
	solid(x - 0.09, y - 0.09, c.y - 0.2, x + 0.09, y + 0.09, c.y + 3.9, "wood")
	_mound(x, y, 0.5, 0.2)
	take(x, y, 0.15)


func _string(a: Vector3, b: Vector3) -> void:
	var ln := a.distance_to(b)
	var n := maxi(3, roundi(ln / 0.72))
	var m := geo(g.px((a.x + b.x) * 0.5), g.py((a.z + b.z) * 0.5), true)
	var last := a
	for q in range(1, n + 1):
		var t := float(q) / n
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * ln * 0.055, 0)
		m.tube(last, p, 0.007, 0.007, 3, IRON, false, false)
		if q < n:
			m.dome(p - Vector3(0, 0.055, 0), Vector3(0.034, 0.046, 0.034), 5, 3, Kit.C(Kit.GLOW, 1.0, 0.60, 0.22), -PI * 0.5)
		last = p


func _fences() -> void:
	for e: Array in plan.get("fences", []):
		for k in range(1, e.size()):
			_fence(Vector2(e[k - 1][0], e[k - 1][1]), Vector2(e[k][0], e[k][1]))


## Two rails on posts, snow on the rails. You see and shoot through it, and walk round it.
func _fence(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 2.3))
	for q in n:
		var p := a.lerp(b, float(q) / n)
		var r := a.lerp(b, float(q + 1) / n)
		var pa := W(p.x, p.y, g.ground(p.x, p.y))
		var pb := W(r.x, r.y, g.ground(r.x, r.y))
		var m := geo(p.x, p.y)
		var from := mark()
		for v: Vector3 in ([pa, pb] if q == n - 1 else [pa]):
			m.box(v.x - 0.055, v.y - 0.2, v.z - 0.055, v.x + 0.055, v.y + 1.12, v.z + 0.055, TIMBER, 1)
			m.dome(v + Vector3(0, 1.10, 0), Vector3(0.10, 0.10, 0.10), 6, 2, Snow.WHITE)
		var d := (pb - pa).normalized()
		var x := Vector3.UP.cross(-d).normalized()
		var bs := Basis(x, (-d).cross(x), -d)
		for h: float in [0.45, 0.88]:
			var mid := (pa + pb) * 0.5 + Vector3(0, h, 0)
			m.obox(Transform3D(bs, mid), Vector3(0.05, 0.12, pa.distance_to(pb)), TIMBER, 0)
			m.obox(Transform3D(bs, mid + Vector3(0, 0.085, 0)), Vector3(0.10, 0.06, pa.distance_to(pb) - 0.1), Snow.WHITE, 0)
		walls.append([(pa + pb) * 0.5 + Vector3(0, 0.7, 0), Vector3(0.14, 1.5, pa.distance_to(pb)), atan2(pb.x - pa.x, pb.z - pa.z)])
		breakable(from, "fence")
		take(p.x, p.y, 0.3)
		take((p.x + r.x) * 0.5, (p.y + r.y) * 0.5, 0.3)


# ================================================================ the kennels
func _kennel() -> void:
	place = "the kennel yard"
	var k: Array = plan["kennel"]
	for e: Array in [[float(k[0]), float(k[1]) + 0.35, 1.0], [float(k[0]) - 2.9, float(k[1]) + 0.35, 0.86], [float(k[0]) + 2.9, float(k[1]) + 0.35, 0.86]]:
		var x := float(e[0])
		var y := float(e[1])
		var s := float(e[2])
		var c := W(x, y, g.ground(x, y))
		var m := geo(x, y)
		var wall := Kit.C(Kit.BOARDS, 0.44, 0.24, 0.13)
		var w := 0.85 * s
		var d := 0.95 * s
		var h := 0.95 * s
		tb(m, c, Basis(), -w, 0.08, -d, w, h, d, wall, 1)
		tb(m, c, Basis(), -w - 0.05, 0.0, -d - 0.05, w + 0.05, 0.10, d + 0.12, OAK)
		m.tri(c + Vector3(-w, h, d), c + Vector3(w, h, d), c + Vector3(0, h + 0.55 * s, d), Vector3(0, 0, 1), wall)
		m.tri(c + Vector3(-w, h, -d), c + Vector3(w, h, -d), c + Vector3(0, h + 0.55 * s, -d), Vector3(0, 0, -1), wall)
		tb(m, c, Basis(), -0.30 * s, 0.10, d - 0.02, 0.30 * s, 0.66 * s, d + 0.012, Kit.C(Kit.PLAIN, 0.025, 0.02, 0.02), 0)
		m.tube(c + Vector3(0, 0.66 * s, d - 0.02), c + Vector3(0, 0.66 * s, d + 0.013), 0.30 * s, 0.30 * s, 14, Kit.C(Kit.PLAIN, 0.025, 0.02, 0.02), false, true)
		tb(m, c, Basis(), -0.34 * s, 0.06, d + 0.0, 0.34 * s, 0.13, d + 0.5, Rooms.STRAW)
		for t: float in [-1.0, 1.0]:
			var a := c + Vector3(0, h + 0.62 * s, -d - 0.12)
			var b := c + Vector3(0, h + 0.62 * s, d + 0.22)
			var o := Vector3(t * (w + 0.18), -0.68 * s, 0)
			m.face(a, b, b + o, a + o, OAK, Vector3(t, 1, 0))
			m.face(a, b, b + o, a + o, OAK, Vector3(-t, -1, 0))
			Snow.skin(m, [PackedVector3Array([a + o, a + o + Vector3(t * 0.05, 0.10, 0), a + o * 0.5 + Vector3(0, 0.22, 0), a + Vector3(0, 0.20, 0)]), PackedVector3Array([b + o, b + o + Vector3(t * 0.05, 0.10, 0), b + o * 0.5 + Vector3(0, 0.22, 0), b + Vector3(0, 0.20, 0)])], Snow.WHITE, Vector3(t * 0.3, 1, 0))
		var n := c + Vector3(0, h + 0.18 * s, d + 0.01)                              # a paw over the door
		var gold := Kit.C(Kit.PLAIN, 0.84, 0.60, 0.13)
		m.tube(n, n + Vector3(0, 0, 0.02), 0.075, 0.075, 10, gold, false, true)
		for q in 4:
			var p := n + Vector3(-0.105 + q * 0.07, 0.075 + (0.035 if q in [1, 2] else 0.0), 0)
			m.tube(p, p + Vector3(0, 0, 0.02), 0.030, 0.030, 8, gold, false, true)
		sol.cbox(c + Vector3(0, 0.62 * s, 0), Vector3(w * 2.0, 1.25 * s, d * 2.0), 0.0, "wood")
		cover_boxes.append([c, Vector3(w * 2.0, 1.25 * s, d * 2.0), 0.0, place])
		take(x, y, 1.1)
	for q in 3:                                                    # bowls
		var p := W(float(k[0]) - 1.5 + q * 1.5, float(k[1]) - 1.5, 9.0)
		geo(k[0], k[1], true).tube(p, p + Vector3(0, 0.10, 0), 0.17, 0.20, 12, STEEL, false, false)
		geo(k[0], k[1], true).tube(p, p + Vector3(0, 0.05, 0), 0.15, 0.15, 12, Kit.C(Kit.PLAIN, 0.34, 0.19, 0.10), false, true)


# ================================================================ the cable car
## The lower platform: a deck on concrete legs over the drop, a slot for the cabin, a timber roof with snow on it.
func _platform() -> void:
	place = "the platform"
	var h := 6.0
	var m := geo(107.0, 20.0)
	var li := Under.new()
	li.g = g
	li.r = [87.2, 10.6, 126.8, 32.0]
	li.shut = "n"
	for x: float in [92.9, 100.8, 113.2, 121.0]:
		for y: float in [16.5, 27.0]:
			li.lamps.append(W(x, y, h + 4.6))
	for d: Array in plan["decks"]:
		if float(d[4]) > 10.0:
			continue
		m.lit = null
		m.day = Vector2(0.8, 0.0)
		bx(d[0], d[1], h - 0.45, float(d[0]) + float(d[2]), float(d[1]) + float(d[3]), h, Kit.C(Kit.CONCRETE, 0.43, 0.43, 0.42), "concrete", Kit.SKIP_TOP)
		m.lit = li
		var nx := maxi(1, roundi(float(d[2]) / 1.5))
		var ny := maxi(1, roundi(float(d[3]) / 1.5))
		for i in nx:
			for j in ny:
				var x0 := float(d[0]) + float(d[2]) * i / nx
				var x1 := float(d[0]) + float(d[2]) * (i + 1) / nx
				var y0 := float(d[1]) + float(d[3]) * j / ny
				var y1 := float(d[1]) + float(d[3]) * (j + 1) / ny
				m.quad(W(x0, y1, h), W(x1, y1, h), W(x1, y0, h), W(x0, y0, h), Vector3.UP, Kit.C(Kit.CONCRETE, 0.50, 0.50, 0.49))
	m.lit = null
	m.day = Vector2(0.8, 0)
	for x: float in [88.4, 96.4, 104.9, 109.1, 117.4, 125.2]:      # legs down into the snow
		for y: float in [12.6, 21.0]:
			bx(x - 0.35, y, g.nature(x, y) - 1.0, x + 0.35, y + 0.7, h - 0.45, CONC, "concrete", 3)
	m.lit = li
	for e: Array in [[105.6, 12.0, 105.7, 17.6], [108.3, 12.0, 108.4, 17.6], [105.6, 17.6, 108.4, 17.7], [88.0, 12.0, 105.6, 12.1], [108.4, 12.0, 126.0, 12.1]]:      # a yellow line along every edge
		bx(float(e[0]) - 0.12, float(e[1]) - 0.02, h, float(e[2]) + 0.12, float(e[3]) + 0.10, h + 0.006, Kit.C(Kit.PLAIN, 0.60, 0.43, 0.06), "", 1)
	for e: Array in [[88.1, 12.15, 105.4, 12.15], [108.6, 12.15, 125.9, 12.15], [105.5, 12.2, 105.5, 13.0], [108.5, 12.2, 108.5, 13.0], [105.5, 16.8, 105.5, 17.8], [108.5, 16.8, 108.5, 17.8], [105.5, 17.8, 108.5, 17.8]]:
		_rail(e, h)
	# posts, beams and the roof
	var y0 := 10.6
	var y1 := 32.0
	var lo := h + 5.4
	var hi := h + 7.3
	var roof_h := func(y: float) -> float: return lerpf(lo, hi, (y - y0) / (y1 - y0))
	for x: float in [88.6, 97.2, 104.4, 109.6, 116.8, 125.4]:
		for y: float in [12.5, 22.5]:
			bx(x - 0.16, y - 0.16, h, x + 0.16, y + 0.16, roof_h.call(y) - 0.3, TIMBER, "wood", 3)
			bx(x - 0.26, y - 0.26, h, x + 0.26, y + 0.26, h + 0.5, CONC, "concrete", 1)
			for s: float in [-1.0, 1.0]:
				m.tube(W(x, y, roof_h.call(y) - 1.6), W(x + s * 1.3, y, roof_h.call(y) - 0.4), 0.07, 0.07, 6, TIMBER, false, false)
			take(x, y, 0.35)
		m.obox(_slope(x, y0, roof_h.call(y0) - 0.16, x, y1, roof_h.call(y1) - 0.16), Vector3(0.24, 0.32, W(0, y0, lo).distance_to(W(0, y1, hi))), TIMBER, 0)
	for y: float in [12.5, 22.5, 31.6]:
		bx(87.6, y - 0.12, roof_h.call(y) - 0.42, 126.4, y + 0.12, roof_h.call(y) - 0.14, TIMBER)
	var a := W(87.2, y0, lo)
	var b := W(126.8, y0, lo)
	var c := W(126.8, y1, hi)
	var e := W(87.2, y1, hi)
	for i in 20:                                                   # the ceiling, in pieces so that the light can vary
		for j in 8:
			var q0 := a.lerp(b, i / 20.0).lerp(e.lerp(c, i / 20.0), j / 8.0)
			var q1 := a.lerp(b, (i + 1) / 20.0).lerp(e.lerp(c, (i + 1) / 20.0), j / 8.0)
			var q2 := a.lerp(b, (i + 1) / 20.0).lerp(e.lerp(c, (i + 1) / 20.0), (j + 1) / 8.0)
			var q3 := a.lerp(b, i / 20.0).lerp(e.lerp(c, i / 20.0), (j + 1) / 8.0)
			m.face(q0, q1, q2, q3, Kit.C(Kit.BOARDS, 0.44, 0.32, 0.21), Vector3.DOWN)
	m.lit = null
	m.day = Snow.CLEAR
	var up := Vector3(0, 0.12, 0)
	m.face(a, b, b + up, a + up, TIMBER, Vector3(0, 0, 1))
	for s: Array in [[a, e, -1.0], [b, c, 1.0]]:
		m.face((s[0] as Vector3) - up, (s[1] as Vector3) - up, (s[1] as Vector3) + up, (s[0] as Vector3) + up, TIMBER, Vector3(s[2], 0, 0))
	m.day = Vector2(1, 0)
	_roof_blanket(m, a + up, b + up, c + up, e + up, 0.40)
	Snow.icicles(m, a, b, rng, 1.0)
	sol.hull(PackedVector3Array([a, b, c, e, a + up * 3.0, b + up * 3.0, c + up * 3.0, e + up * 3.0]), "snow")
	m.lit = li
	_wheel(m, W(107.0, 21.6, h + CABLE), 1.3, roof_h.call(21.6) - 0.3)
	for x: float in [92.9, 100.8, 113.2, 121.0]:                    # lamps under the roof
		for y: float in [16.5, 27.0]:
			var p := W(x, y, roof_h.call(y) - 0.75)
			m.box(p.x - 0.5, p.y - 0.05, p.z - 0.09, p.x + 0.5, p.y + 0.05, p.z + 0.09, STEEL)
			m.box(p.x - 0.45, p.y - 0.09, p.z - 0.06, p.x + 0.45, p.y - 0.05, p.z + 0.06, Kit.C(Kit.GLOW, 1.0, 0.80, 0.52))
			m.tube(p, p + Vector3(0, 0.6, 0), 0.01, 0.01, 4, STEEL, false, false)
	m.lit = null
	m.day = Vector2(1, 0)
	var sg := W(107.0, 12.42, h + 4.4)                               # the sign over the slot: a cabin on a cable
	m.box(sg.x - 1.5, sg.y - 0.45, sg.z - 0.05, sg.x + 1.5, sg.y + 0.45, sg.z + 0.05, Kit.C(Kit.PLAIN, 0.05, 0.12, 0.20))
	for s: float in [-1.0, 1.0]:
		var z := s * 0.06
		m.box(sg.x - 0.42, sg.y - 0.34, sg.z + z - 0.01, sg.x + 0.42, sg.y + 0.08, sg.z + z + 0.01, Kit.C(Kit.PLAIN, 0.84, 0.82, 0.74))
		m.box(sg.x - 0.32, sg.y - 0.12, sg.z + z * 1.2 - 0.01, sg.x + 0.32, sg.y + 0.02, sg.z + z * 1.2 + 0.01, Kit.C(Kit.PLAIN, 0.05, 0.12, 0.20))
		m.box(sg.x - 0.03, sg.y + 0.08, sg.z + z - 0.01, sg.x + 0.03, sg.y + 0.28, sg.z + z + 0.01, Kit.C(Kit.PLAIN, 0.84, 0.82, 0.74))
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), 0.10), sg + Vector3(0, 0.29, z)), Vector3(2.6, 0.035, 0.02), Kit.C(Kit.PLAIN, 0.84, 0.82, 0.74), 0)


## A box between two spots of the plan: its -Z looks from the first to the second.
func _slope(x0: float, y0: float, h0: float, x1: float, y1: float, h1: float) -> Transform3D:
	var a := W(x0, y0, h0)
	var b := W(x1, y1, h1)
	return Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), (a + b) * 0.5)


func _rail(e: Array, h: float) -> void:
	var m := geo((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5)
	var a := W(e[0], e[1], h)
	var b := W(e[2], e[3], h)
	for hh: float in [0.55, 1.05]:
		m.tube(a + Vector3(0, hh, 0), b + Vector3(0, hh, 0), 0.03, 0.03, 6, YELLOW, true, true)
	var n := maxi(1, roundi(a.distance_to(b) / 1.8))
	for q in n + 1:
		var p := a.lerp(b, float(q) / n)
		m.tube(p, p + Vector3(0, 1.05, 0), 0.028, 0.028, 6, YELLOW, false, true)


func _roof_blanket(m: Kit.Geo, a: Vector3, b: Vector3, c: Vector3, e: Vector3, thick: float) -> void:
	var rows := []
	var n := maxi(3, roundi(a.distance_to(b) / 1.6))
	for k in n + 1:
		var t := float(k) / n
		var p := a.lerp(b, t)
		var q := e.lerp(c, t)
		var out := (p - q).normalized()
		out.y = 0
		var f := thick * (0.35 if k == 0 or k == n else rng.randf_range(0.88, 1.12))
		rows.append(PackedVector3Array([p - Vector3(0, 0.05, 0), p + out * 0.12 + Vector3(0, f * 0.35, 0), p + out * 0.05 + Vector3(0, f * 0.85, 0), p.lerp(q, 0.05) + Vector3(0, f, 0), p.lerp(q, 0.35) + Vector3(0, f * 1.06, 0), p.lerp(q, 0.7) + Vector3(0, f * 1.02, 0), q + Vector3(0, f, 0)]))
	Snow.skin(m, rows, Snow.WHITE, Vector3.UP)
	for s in 2:
		var r: PackedVector3Array = rows[0] if s == 0 else rows[n]
		for q in range(1, r.size() - 1):
			m.face(r[q], r[q + 1], Vector3(r[q + 1].x, r[q + 1].y - thick * 0.4, r[q + 1].z), Vector3(r[q].x, r[q].y - thick * 0.4, r[q].z), Snow.WHITE, (a - b) if s == 0 else (b - a))


## The wheel the cable turns round, lying flat under the roof.
func _wheel(m: Kit.Geo, c: Vector3, r: float, roof_: float) -> void:
	m.tube(c + Vector3(0, -0.07, 0), c + Vector3(0, -0.02, 0), r, r, 26, YELLOW, true, true)
	m.tube(c + Vector3(0, -0.02, 0), c + Vector3(0, 0.05, 0), r - 0.09, r - 0.09, 26, STEEL, false, false)
	m.tube(c + Vector3(0, 0.05, 0), c + Vector3(0, 0.10, 0), r, r, 26, YELLOW, true, true)
	m.tube(c + Vector3(0, -0.2, 0), Vector3(c.x, roof_, c.z), 0.16, 0.16, 12, STEEL, true, false)
	for q in 4:
		var a := q * PI * 0.5
		m.tube(c + Vector3(0, 0.6, 0), Vector3(c.x + cos(a) * 1.4, roof_, c.z + sin(a) * 1.4), 0.05, 0.05, 6, STEEL, false, false)


## The upper platform at the end of the ridge: the same, small, and out over the edge.
func _upper_platform() -> void:
	place = "the upper cable car"
	var h := 42.0
	var m := geo(204.0, 99.0)
	m.day = SHADE
	for d: Array in plan["decks"]:
		if float(d[4]) < 10.0:
			continue
		bx(d[0], d[1], h - 0.4, float(d[0]) + float(d[2]), float(d[1]) + float(d[3]), h, Kit.C(Kit.BOARDS, 0.40, 0.33, 0.25), "wood")
	m.day = Vector2(0.8, 0)
	for x: float in [199.7, 202.2, 205.8, 208.2]:
		for y: float in [94.4, 100.4]:
			bx(x - 0.22, y - 0.22, g.nature(x, y) - 1.0, x + 0.22, y + 0.22, h - 0.4, CONC, "concrete", 3)
	m.day = SHADE
	for e: Array in [[199.5, 94.1, 202.5, 94.1], [205.5, 94.1, 208.5, 94.1], [199.5, 94.1, 199.5, 104.3], [208.5, 94.1, 208.5, 104.3], [202.5, 94.2, 202.5, 95.0], [205.5, 94.2, 205.5, 95.0]]:
		_rail(e, h)
	for e: Array in [[202.5, 94.0, 202.6, 99.4], [205.4, 94.0, 205.5, 99.4], [202.6, 99.4, 205.4, 99.5]]:
		bx(float(e[0]) - 0.12, float(e[1]) - 0.02, h, float(e[2]) + 0.12, float(e[3]) + 0.10, h + 0.006, Kit.C(Kit.PLAIN, 0.60, 0.43, 0.06), "", 1)
	var x0 := 198.8
	var x1 := 209.2
	var y0 := 93.0
	var y1 := 104.0
	var ridge := h + 6.9
	var eave := h + 5.3
	var xm := 204.0
	for x: float in [199.7, 208.3]:
		for y: float in [94.5, 103.4]:
			bx(x - 0.15, y - 0.15, h, x + 0.15, y + 0.15, eave, TIMBER, "wood", 3)
			take(x, y, 0.4)
	for y: float in [94.5, 99.0, 103.4]:
		bx(199.4, y - 0.12, eave - 0.05, 208.6, y + 0.12, eave + 0.22, TIMBER)
		m.tube(W(xm, y, eave + 0.2), W(xm, y, ridge - 0.1), 0.09, 0.09, 6, TIMBER, false, false)
	for s: float in [-1.0, 1.0]:
		var ex := x0 if s < 0.0 else x1
		var a := W(ex, y0, eave - 0.15)
		var b := W(ex, y1, eave - 0.15)
		var c := W(xm, y1, ridge)
		var e := W(xm, y0, ridge)
		m.day = SHADE
		m.face(a, b, c, e, Kit.C(Kit.BOARDS, 0.40, 0.29, 0.19), Vector3.DOWN)
		m.day = Snow.CLEAR
		var up := Vector3(0, 0.12, 0)
		m.face(a, b, b + up, a + up, TIMBER, Vector3(s, 0, 0))
		m.face(a - up, e - up, e + up, a + up, TIMBER, Vector3(0, 0, 1))
		m.face(b - up, c - up, c + up, b + up, TIMBER, Vector3(0, 0, -1))
		m.day = Vector2(1, 0)
		_roof_blanket(m, a + up, b + up, c + up, e + up, 0.36)
		Snow.icicles(m, a, b, rng, 0.8)
		sol.hull(PackedVector3Array([a, b, c, e, a + up * 3.0, b + up * 3.0, c + up * 3.0, e + up * 3.0]), "snow")
	m.day = SHADE
	_wheel(m, W(204.0, 101.6, h + CABLE), 1.0, ridge - 0.2)
	for y: float in [96.6, 101.6]:
		for x: float in [201.4, 206.6]:
			var p := W(x, y, eave - 0.3)
			m.box(p.x - 0.09, p.y - 0.05, p.z - 0.4, p.x + 0.09, p.y + 0.05, p.z + 0.4, Kit.C(Kit.GLOW, 1.0, 0.80, 0.52))
	m.day = Vector2(1, 0)
	bx(206.9, 98.4, h, 208.3, 100.6, h + 1.25, Kit.C(Kit.METAL, 0.12, 0.30, 0.24), "metal")      # the control desk
	bx(207.1, 98.6, h + 1.25, 207.9, 99.8, h + 1.30, STEEL)
	for q in 4:
		bx(207.2 + q * 0.18, 99.0, h + 1.30, 207.3 + q * 0.18, 99.1, h + 1.34, Kit.C(Kit.GLOW, 0.1, 0.7, 0.25) if q % 2 else Kit.C(Kit.GLOW, 0.9, 0.12, 0.05))
	cover(207.6, 99.5, h, Vector3(1.4, 1.25, 2.2), 0.0)
	take(207.6, 99.5, 1.2)
	for e: Array in [[198.2, 105.6], [209.6, 105.4]]:                # two flags of plain red cloth show where to run
		var p := W(e[0], e[1], g.ground(e[0], e[1]))
		m.tube(p - Vector3(0, 0.4, 0), p + Vector3(0, 4.6, 0), 0.05, 0.04, 7, TIMBER, false, true)
		var t0 := p + Vector3(0.05, 4.5, 0)
		m.face(t0, t0 + Vector3(1.5, -0.1, 0.35), t0 + Vector3(1.4, -0.9, 0.4), t0 + Vector3(0, -0.85, 0), Kit.C(Kit.CLOTH, 0.62, 0.06, 0.04), Vector3(0, 0, 1))
		m.face(t0, t0 + Vector3(1.5, -0.1, 0.35), t0 + Vector3(1.4, -0.9, 0.4), t0 + Vector3(0, -0.85, 0), Kit.C(Kit.CLOTH, 0.62, 0.06, 0.04), Vector3(0, 0, -1))


## The cables (5 m above the way a cabin's floor takes) and the towers that carry them.
func _cables() -> void:
	for key: String in ["cabin_way", "cabin_out"]:
		var w: Array = plan["spots"][key]
		var pts := []
		for p: Array in w:
			pts.append(W(p[0], p[1], float(p[2]) + CABLE))
		if key == "cabin_way":
			pts.append(W(107.0, 20.4, 6.0 + CABLE))
		else:
			pts.push_front(W(204.0, 100.7, 42.0 + CABLE))
		for k in range(1, pts.size()):
			var a: Vector3 = pts[k - 1]
			var b: Vector3 = pts[k]
			geo(g.px((a.x + b.x) * 0.5), g.py((a.z + b.z) * 0.5)).tube(a, b, 0.030, 0.030, 5, BLACK, false, false)
		for k in range(1, pts.size() - 1):
			var p: Vector3 = pts[k]
			var x := g.px(p.x)
			var y := g.py(p.z)
			var hh := g.ground(x, y)
			if p.y - hh < 9.0 or (y > 0.0 and y < 260.0):
				continue
			_tower(p, hh)


func _tower(tip: Vector3, foot: float) -> void:
	var m := geo(g.px(tip.x), g.py(tip.z))
	var h := tip.y - foot
	var r := 0.9 + h * 0.055
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.tube(Vector3(tip.x + e.x * r, foot - 1.0, tip.z + e.y * r), tip + Vector3(e.x * 0.45, -0.6, e.y * 0.45), 0.14, 0.10, 5, STEEL, false, false)
	var n := maxi(3, int(h / 4.0))
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var r0 := lerpf(r, 0.45, t0)
		var r1 := lerpf(r, 0.45, t1)
		for q in 4:
			var a := Basis(Vector3.UP, q * PI * 0.5)
			var o := Vector3(tip.x, foot, tip.z)
			m.tube(o + a * Vector3(-r0, h * t0, r0), o + a * Vector3(r1, h * t1 - 0.6, r1), 0.05, 0.05, 4, STEEL, false, false)
	m.box(tip.x - 1.6, tip.y - 0.75, tip.z - 0.4, tip.x + 1.6, tip.y - 0.15, tip.z + 0.4, STEEL)


# ================================================================ the cliff and the way in
func _portal() -> void:
	place = "the tunnel yard"
	var cl: Array = g._cliff
	var ys: float = g._ys[g._line(g._ys, float(cl[0]) - 0.65)]
	var yn: float = g._ys[g._line(g._ys, float(cl[0]) + 0.6)]
	var way: Array = plan["inside"]["doors"][0]
	var win: Array = plan["inside"]["windows"][0]
	var dx := float(way[2])
	var dw := float(way[3]) * 0.5
	var wx0 := float(win[2]) - float(win[3]) * 0.5
	var wx1 := float(win[2]) + float(win[3]) * 0.5
	var wh0 := 47.0 + float(win[4])
	var wh1 := 47.0 + float(win[5])
	var holes := [[dx - dw - 0.45, dx + dw + 0.45, 41.0, 42.0 + float(way[4]) + 0.55], [wx0 - 0.3, wx1 + 0.3, wh0 - 0.3, wh1 + 0.3]]
	var xl := []
	for x: float in g._xs:
		if x > float(cl[1]) - 0.01 and x < float(cl[2]) + 0.01:
			xl.append(x)
	for h: Array in holes:
		xl.append_array([h[0], h[1]])
	xl.sort()
	var some: PackedFloat32Array = g._lines(xl, float(cl[1]), float(cl[2]))
	var xs := PackedFloat32Array()                                 # twice as fine as the ground
	for k in some.size() - 1:
		xs.append_array([some[k], (some[k] + some[k + 1]) * 0.5])
	xs.append(some[-1])
	var hs := [36.0, 42.5, 43.1, 43.7, 44.3, 44.95, 45.6, 46.3, 47.0, wh0 - 0.3, wh0 + 0.4, wh1 - 0.3, wh1 + 0.3, 50.6, 51.3, 52.0, 52.7, 53.4, 54.2, 55.0, 56.0, 57.0, 60.0]
	var bump := FastNoiseLite.new()
	bump.seed = 5
	bump.frequency = 0.17
	bump.fractal_octaves = 3
	var grid := []
	for x: float in xs:
		var b := g.nature(x, ys)
		var t := g.nature(x, yn)
		var col := PackedVector3Array()
		for k in hs.size():
			var h := clampf(hs[k], b, t)
			if k == 0:
				h = b - 0.4
			elif k == hs.size() - 1:
				h = t
			var f := clampf((h - b) / maxf(t - b, 0.1), 0.0, 1.0)
			var n1 := bump.get_noise_3d(x * 0.55, h * 0.8 + x * 0.12, 0.0)
			var n2 := bump.get_noise_3d(x * 1.9, h * 3.2 + x * 0.45, 9.0)
			var out := (0.85 + 1.5 * n1 + 0.55 * n2) * minf(1.0, minf(f * 6.0, (1.0 - f) * 4.0)) * 1.35
			for q: Array in holes:
				var away := maxf(maxf(float(q[0]) - x, x - float(q[1])), maxf(float(q[2]) - h, h - float(q[3])))
				out = lerpf(-0.1, out, clampf(away / 1.6, 0.0, 1.0))
			if x < float(cl[1]) + 0.01 or x > float(cl[2]) - 0.01:
				out = 0.0
			col.append(W(x, lerpf(ys, yn, f) - out, h))
		grid.append(col)
	var rock := Color(0.0, 0.0, 0.0, Snow.GROUND / 255.0)
	var ns := []
	for i in xs.size():
		var line := PackedVector3Array()
		for k in hs.size():
			var a: Vector3 = grid[mini(i + 1, xs.size() - 1)][k] - grid[maxi(i - 1, 0)][k]
			var b: Vector3 = grid[i][mini(k + 1, hs.size() - 1)] - grid[i][maxi(k - 1, 0)]
			line.append((a.cross(b).normalized() if b.length() > 0.01 else Vector3(0, 0, 1)))
		ns.append(line)
	for i in xs.size() - 1:
		var xm := (xs[i] + xs[i + 1]) * 0.5
		var m := geo(xm, ys)
		for k in hs.size() - 1:
			var a: Vector3 = grid[i][k + 1]
			var b: Vector3 = grid[i + 1][k + 1]
			var c: Vector3 = grid[i + 1][k]
			var e: Vector3 = grid[i][k]
			var hm := (a.y + e.y) * 0.5
			if absf(a.y - e.y) < 0.01 and absf(b.y - c.y) < 0.01:
				continue
			if holes.any(func(q: Array) -> bool: return xm > float(q[0]) and xm < float(q[1]) and hm > float(q[2]) and hm < float(q[3])):
				continue
			var at := m.v.size()
			for q: Array in [[a, ns[i][k + 1]], [b, ns[i + 1][k + 1]], [c, ns[i + 1][k]], [e, ns[i][k]]]:
				m.v.append(q[0])
				m.n.append(q[1])
				m.c.append(rock)
				m.t.append(Vector2(1.0, 0.0))
			m.i.append_array(PackedInt32Array([at, at + 1, at + 2, at, at + 2, at + 3]))
			sol.tri_quad(a, b, c, e, "stone")
	# the concrete round the door: cheeks, a lintel with a snow cap, a red lamp on each side, stripes
	var m := geo(dx, ys)
	var top := 42.0 + float(way[4])
	var fy := ys - 0.75
	for s: float in [-1.0, 1.0]:
		var a := dx + s * dw
		var b := dx + s * (dw + 1.0)
		bx(minf(a, b), fy, 41.5, maxf(a, b), 175.6, top + 0.9, CONC, "concrete", 1)
		for q in 4:
			bx(minf(a, b) + 0.02, fy - 0.012, 42.05 + q * 0.6, maxf(a, b) - 0.02, fy, 42.35 + q * 0.6, Kit.C(Kit.PLAIN, 0.62, 0.44, 0.05))
		var l := W(dx + s * (dw + 0.5), fy - 0.12, top + 0.42)
		m.box(l.x - 0.14, l.y - 0.11, l.z - 0.12, l.x + 0.14, l.y + 0.11, l.z + 0.12, Kit.C(Kit.GLOW, 1.0, 0.14, 0.06))
	bx(dx - dw - 1.3, fy - 0.25, top + 0.9, dx + dw + 1.3, 175.4, top + 1.35, CONC, "concrete")
	bx(dx - dw, fy + 0.1, top, dx + dw, 175.6, top + 0.9, CONC, "concrete")
	bx(dx - dw, fy, 41.6, dx + dw, 175.7, 42.0, Kit.C(Kit.CONCRETE, 0.40, 0.40, 0.39), "concrete", 1)
	Snow.heap(m, PackedVector3Array([W(dx - dw - 1.35, 174.2, top + 1.3), W(dx - dw, 174.1, top + 1.3), W(dx, 174.1, top + 1.3), W(dx + dw, 174.1, top + 1.3), W(dx + dw + 1.35, 174.2, top + 1.3)]), 2.2, 0.5, rng)
	Snow.icicles(m, W(dx - dw - 1.2, fy - 0.22, top + 0.9), W(dx + dw + 1.2, fy - 0.22, top + 0.9), rng, 1.3)
	# and round the window high up
	var wm := geo(wx0, ys)
	for e: Array in [[wx0 - 0.5, wx1 + 0.5, wh0 - 0.45, wh0], [wx0 - 0.5, wx1 + 0.5, wh1, wh1 + 0.6]]:
		bx(e[0], ys - 0.55, e[2], e[1], 175.4, e[3], CONC, "concrete")
	for x: float in [wx0 - 0.5, wx1]:
		bx(x, ys - 0.45, wh0, x + 0.5, 175.4, wh1, CONC, "concrete", 3)
	Snow.heap(wm, PackedVector3Array([W(wx0 - 0.5, 174.2, wh1 + 0.55), W(wx0 + 0.6, 174.1, wh1 + 0.55), W((wx0 + wx1) * 0.5, 174.1, wh1 + 0.55), W(wx1 - 0.6, 174.1, wh1 + 0.55), W(wx1 + 0.5, 174.2, wh1 + 0.55)]), 1.8, 0.4, rng)
	Snow.icicles(wm, W(wx0 - 0.4, ys - 0.5, wh1), W(wx1 + 0.4, ys - 0.5, wh1), rng, 1.0)


# ================================================================ the ridge and the plateau's rim
## Red and white poles with a rope between them, and snow banks, on both sides of the way down.
func _ridge_side() -> void:
	place = "the ridge path"
	var r: Dictionary = g._ridge
	var hw := float(r["w"]) * 0.5
	var n := roundi(float(r["len"]) / 5.0)
	for s: float in [-1.0, 1.0]:
		var last := Vector3.INF
		for k in range(1, n):
			var q := float(r["len"]) * k / n
			var c := g.path_at(r, q)
			var d := (g.path_at(r, q + 0.6) - g.path_at(r, q - 0.6)).normalized()
			var v := c + Vector2(-d.y, d.x) * (hw + 0.35) * s
			var p := W(v.x, v.y, g.ground(v.x, v.y))
			var m := geo(v.x, v.y)
			for e in 4:
				m.tube(p + Vector3(0, -0.2 + e * 0.5, 0), p + Vector3(0, 0.3 + e * 0.5, 0), 0.04, 0.04, 6, Kit.C(Kit.PLAIN, 0.62, 0.05, 0.04) if e % 2 else Kit.C(Kit.PLAIN, 0.80, 0.80, 0.78), false, e == 3)
			var tip := p + Vector3(0, 1.35, 0)
			if last != Vector3.INF:
				var mid := (last + tip) * 0.5 - Vector3(0, 0.22, 0)
				m.tube(last, mid, 0.012, 0.012, 4, Kit.C(Kit.PLAIN, 0.60, 0.42, 0.06), false, false)
				m.tube(mid, tip, 0.012, 0.012, 4, Kit.C(Kit.PLAIN, 0.60, 0.42, 0.06), false, false)
			last = tip
			if rng.randf() < 0.72:                                   # a bank just outside the rope
				var pts := PackedVector3Array()
				for t: float in [-2.2, -1.4, 0.0, 1.4, 2.2]:
					var c2 := g.path_at(r, clampf(q + 2.4 + t, 0.2, float(r["len"]) - 0.2))
					var v2 := c2 + Vector2(-d.y, d.x) * (hw + 0.95) * s
					pts.append(W(v2.x, v2.y, g.ground(v2.x, v2.y) - 0.1))
				Snow.heap(m, pts, 1.3, rng.randf_range(0.55, 1.0), rng)


func _rim_banks() -> void:
	place = "the plateau"
	for e: Dictionary in plan.get("rims", []):
		if float(e["h"][0]) < 50.0:
			continue
		var p: Array = e["pts"]
		for k in range(1, p.size()):
			var a := Vector2(p[k - 1][0], p[k - 1][1])
			var b := Vector2(p[k][0], p[k][1])
			var ln := a.distance_to(b)
			var n := maxi(1, roundi(ln / 4.4))
			for q in n:
				if rng.randf() < 0.12:
					continue
				var pts := PackedVector3Array()
				for t: float in [0.02, 0.2, 0.5, 0.8, 0.98]:
					var v := a.lerp(b, (q + t) / n)
					pts.append(W(v.x, v.y, g.ground(v.x, v.y) - 0.1))
				Snow.heap(geo(pts[2].x + g.half.x, g.half.y - pts[2].z), pts, 1.7, rng.randf_range(0.75, 1.25), rng)
				if pts[0].distance_to(pts[4]) > 1.4:
					var f := (pts[4] - pts[0]).normalized()
					var yaw := atan2(-f.z, f.x)
					sol.cbox(pts[2] + Vector3(0, 0.35, 0), Vector3(pts[0].distance_to(pts[4]) * 0.9, 1.1, 0.9), yaw, "snow")
					cover_boxes.append([pts[2] + Vector3(0, 0.1, 0), Vector3(pts[0].distance_to(pts[4]) * 0.9, 0.9, 1.0), yaw, place])


# ================================================================ the forest, the peaks
## Spruces heavy with snow round the edges (the real ones) and cheap ones all over the slopes further away.
func _forest() -> void:
	var near := 0
	var far := 0
	for k in 5200:
		var x := rng.randf_range(-150.0, 400.0)
		var y := rng.randf_range(-190.0, 330.0)
		var out := maxf(maxf(41.0 - x, x - 178.0), 15.0 - y) if y < 122.0 else 0.0
		if y >= 122.0:                                               # north of the village: left and right of the road only
			out = maxf(52.0 + (y - 122.0) * 0.55 - x, minf(x - 160.0, 214.0 - absf(x - 206.0) - 190.0))
			if x > 140.0 and x < 215.0:
				out = 4.0 - g.on_path(g._ridge, Vector2(x, y)).x
				out = 0.0 if out > -6.0 or y > 172.0 else 6.0
			if y > 172.0:
				out = 40.0 - x if y < 200.0 else -1.0
		if out < 1.2:
			continue
		var h := g.ground(x, y)
		if h > 47.0 + rng.randf() * 8.0 or h < -126.0:
			continue
		var sl := Vector2(g.ground(x + 1.2, y) - g.ground(x - 1.2, y), g.ground(x, y + 1.2) - g.ground(x, y - 1.2)).length() / 2.4
		if sl > 0.95 or g.noise.get_noise_2d(x * 0.35, y * 0.35) < -0.16:
			continue
		if absf(x - 107.0) < 9.0 and y < 14.0 or absf(x - lerpf(204.0, 216.0, clampf((100.0 - y) / 260.0, 0.0, 1.0))) < 9.0 and y < 100.0:
			continue                                                 # the cabins need their way
		if out < 24.0 and x > -20.0 and x < 262.0 and y > -12.0:
			if near >= 150 or not clear_of(x, y, 0.4) or not off_lanes(x, y, 3.2):
				continue
			near += 1
			_tree(["spruce_snow", "fir_snow"][rng.randi() % 2], x, y, h - 0.15, rng.randf_range(0.72, 1.12))
		elif far < 900 and off_lanes(x, y, 16.0):
			far += 1
			_tree("fir_far", x, y, h - 0.3, rng.randf_range(0.75, 1.35))


## A spruce for far away: five skirts of dark needles, nearly covered with snow.
static func far_tree() -> Mesh:
	var m := Kit.Geo.new()
	var r_ := RandomNumberGenerator.new()
	r_.seed = 3
	for q in 5:
		var y := 1.0 + q * 2.15
		var r := 2.7 - q * 0.50
		var o := Vector3(r_.randf_range(-0.1, 0.1), 0, r_.randf_range(-0.1, 0.1))
		m.tube(o + Vector3(0, y, 0), o + Vector3(0, y + 3.6, 0), r, 0.04, 8, Kit.C(Kit.PLAIN, 0.20, 0.25, 0.25), false, false)
		m.tube(o + Vector3(0, y + 0.42, 0), o + Vector3(0, y + 3.7, 0), r * 0.93, 0.04, 8, Snow.WHITE, false, false)
	m.tube(Vector3(0, -1.0, 0), Vector3(0, 2.0, 0), 0.28, 0.24, 5, Kit.C(Kit.PLAIN, 0.17, 0.13, 0.10), false, false)
	return m.mesh(Snow.outdoor())


## Mountains all the way round, on a wheel of points that gets coarser outwards; lower in the south, where the lake is.
func _peaks() -> void:
	var n := FastNoiseLite.new()
	n.seed = 12
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 5
	n.frequency = 1.0 / 900.0
	var sides := 210
	var rad := [560.0, 640.0, 720.0, 800.0, 880.0, 965.0, 1050.0, 1140.0, 1230.0, 1330.0, 1440.0, 1560.0, 1690.0, 1840.0, 2010.0, 2200.0, 2420.0, 2680.0]
	var rows := []
	for r: float in rad:
		var row := PackedVector3Array()
		for k in sides + 1:
			var a := (k % sides) * TAU / sides
			var x := cos(a) * r
			var z := sin(a) * r
			var south := smooth_(0.45, 0.95, sin(a))                  # +Z is south
			var from := lerpf(640.0, 1500.0, south)
			var up := smooth_(from, from + lerpf(900.0, 800.0, south), r)
			var h := -150.0 + up * (330.0 + 470.0 * (n.get_noise_2d(x, z) * 0.5 + 0.5)) + minf(up * 4.0, 1.0) * n.get_noise_2d(x * 3.0, z * 3.0) * 60.0
			row.append(Vector3(x, h, z))
		rows.append(row)
	Snow.skin(peaks, rows, Kit.C(Kit.PLAIN, 0.8, 0.8, 0.8), Vector3.UP)


static func smooth_(a: float, b: float, v: float) -> float:
	return smoothstep(a, b, v)


# ================================================================ nodes the place moves or blows up
## The radar: a dish 14 m across on four steel legs. "Legs" stands, "Head" turns, everything hangs on "Tip", which falls over.
static func dish_node() -> Node3D:
	var root := Node3D.new()
	var foot := Kit.Geo.new()
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c := Vector3(e.x * 3.6, 0, e.y * 3.6)
		foot.box(c.x - 0.75, -0.8, c.z - 0.75, c.x + 0.75, 0.42, c.z + 0.75, Color(0.46, 0.46, 0.455, 5 / 255.0), 1)
		foot.tube(c + Vector3(0, 0.42, 0), c + Vector3(-e.x * 0.1, 0.95, -e.y * 0.1), 0.42, 0.34, 10, STEEL, false, true)
	_put(root, "Feet", foot)
	var tip := Node3D.new()                                        # its origin: the ground between the two southern legs
	tip.name = "Tip"
	tip.position = Vector3(0, 0.5, 3.6)
	root.add_child(tip)
	var m := Kit.Geo.new()
	var o := Vector3(0, -0.5, -3.6)
	var white := Kit.C(Kit.METAL, 0.62, 0.64, 0.64)
	var top := 7.4
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.tube(o + Vector3(e.x * 3.55, 0.7, e.y * 3.55), o + Vector3(e.x * 1.7, top, e.y * 1.7), 0.25, 0.20, 12, white, true, true)
	for k in 3:
		var y0 := 0.9 + k * 2.2
		var y1 := y0 + 2.2
		var r0 := lerpf(3.5, 1.7, (y0 - 0.7) / (top - 0.7))
		var r1 := lerpf(3.5, 1.7, (y1 - 0.7) / (top - 0.7))
		for q in 4:
			var a := Basis(Vector3.UP, q * PI * 0.5)
			if k > 0:
				m.tube(o + a * Vector3(-r0, y0, r0), o + a * Vector3(r1, y1, r1), 0.07, 0.07, 6, STEEL)
				m.tube(o + a * Vector3(r0, y0, r0), o + a * Vector3(-r1, y1, r1), 0.07, 0.07, 6, STEEL)
			m.tube(o + a * Vector3(-r1, y1, r1), o + a * Vector3(r1, y1, r1), 0.10, 0.10, 6, white)
	m.box(o.x - 2.2, o.y + top - 0.1, o.z - 2.2, o.x + 2.2, o.y + top + 0.12, o.z + 2.2, STEEL)
	for q in 4:                                                    # a railing round the deck, and a ladder
		var a := Basis(Vector3.UP, q * PI * 0.5)
		for h: float in [0.6, 1.1]:
			m.tube(o + a * Vector3(-2.15, top + h, 2.15), o + a * Vector3(2.15, top + h, 2.15), 0.03, 0.03, 5, YELLOW)
	for s: float in [-0.25, 0.25]:
		m.tube(o + Vector3(s, 0.2, 2.9), o + Vector3(s, top, 2.25), 0.035, 0.035, 5, YELLOW)
	for q in 18:
		var t := q / 18.0
		m.tube(o + Vector3(-0.25, 0.3 + t * top, lerpf(2.89, 2.25, t)), o + Vector3(0.25, 0.3 + t * top, lerpf(2.89, 2.25, t)), 0.018, 0.018, 4, YELLOW)
	m.box(o.x - 1.1, o.y + 0.2, o.z - 1.6, o.x + 1.1, o.y + 2.3, o.z - 0.2, Kit.C(Kit.METAL, 0.26, 0.30, 0.31), 1)
	m.box(o.x - 0.4, o.y + 0.3, o.z - 0.2, o.x + 0.4, o.y + 2.1, o.z - 0.17, Kit.C(Kit.METAL, 0.16, 0.19, 0.20), 1)
	_put(tip, "Legs", m)
	var head := Node3D.new()
	head.name = "Head"
	head.position = o + Vector3(0, top + 0.12, 0)
	tip.add_child(head)
	var d := Kit.Geo.new()
	d.tube(Vector3(0, 0, 0), Vector3(0, 1.0, 0), 1.5, 1.35, 24, white, false, true)
	for s: float in [-1.0, 1.0]:                                   # the fork
		d.obox(Transform3D(Basis(Vector3(0, 0, 1), s * -0.12), Vector3(s * 1.45, 2.9, 0.7)), Vector3(0.55, 4.2, 1.2), white, 0)
		d.tube(Vector3(s * 1.2, 4.9, 0.6), Vector3(s * 2.1, 4.9, 0.6), 0.55, 0.55, 14, STEEL, true, true)
	var tilt := Transform3D(Basis(Vector3.RIGHT, 0.50), Vector3(0, 4.9, 0.6))      # it looks up a little, towards -Z
	d.obox(tilt * Transform3D(Basis(), Vector3(0, 0, 0.8)), Vector3(2.2, 2.2, 1.6), white, 0)
	d.obox(tilt * Transform3D(Basis(), Vector3(0, -0.2, 2.3)), Vector3(1.5, 1.8, 1.5), Kit.C(Kit.METAL, 0.30, 0.31, 0.32), 0)
	var rings := 7
	var sides := 32
	var pt := func(i: int, k: int, back: float) -> Vector3:
		var r := 7.0 * i / rings
		var a := k * TAU / sides
		return tilt * Vector3(cos(a) * r, sin(a) * r, -0.3 - r * r * 0.052 + back)
	for side in 2:
		var back := 0.0 if side == 0 else 0.10
		var rows := []
		for i in rings + 1:
			var row := PackedVector3Array()
			for k in sides + 1:
				row.append(pt.call(maxf(i, 0.02), k % sides, back))
			rows.append(row)
		Snow.skin(d, rows, Kit.C(Kit.METAL, 0.66, 0.68, 0.68) if side == 0 else white, tilt.basis * Vector3(0, 0, -1.0 if side == 0 else 1.0))
	for k in sides:                                                # its rim, and ribs behind
		d.tube(pt.call(rings, k, 0.05), pt.call(rings, k + 1, 0.05), 0.13, 0.13, 6, white, false, false)
		if k % 2 == 0:
			d.tube(pt.call(1, k, 1.0), pt.call(4, k, 0.62), 0.07, 0.07, 5, STEEL, false, false)
			d.tube(pt.call(4, k, 0.62), pt.call(rings, k, 0.12), 0.07, 0.05, 5, STEEL, false, false)
	for i: int in [2, 4, 6]:
		for k in 16:
			d.tube(pt.call(i, k * 2, 0.34), pt.call(i, k * 2 + 2, 0.34), 0.045, 0.045, 4, STEEL, false, false)
	for k in 3:                                                    # what it listens with, on three arms
		var a := k * TAU / 3.0 + 0.5
		d.tube(tilt * Vector3(cos(a) * 4.6, sin(a) * 4.6, -1.4), tilt * Vector3(cos(a) * 0.3, sin(a) * 0.3, -5.6), 0.09, 0.07, 6, white)
	d.tube(tilt * Vector3(0, 0, -5.2), tilt * Vector3(0, 0, -6.2), 0.42, 0.30, 12, STEEL, true, true)
	d.dome(tilt * Vector3(0, 0, -5.2), Vector3(0.42, 0.42, 0.42), 10, 5, RED, -PI * 0.5)
	_put(head, "Dish", d)
	return root


static func _put(parent: Node3D, nm: String, m: Kit.Geo) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m.mesh(Snow.outdoor())
	parent.add_child(mi)
	return mi


## The steel door in the rock, two wings (origin: the middle of the threshold, seen from the south).
static func door_node(w: float, h: float) -> Node3D:
	var root := Node3D.new()
	var plate := Kit.C(Kit.METAL, 0.17, 0.235, 0.225)
	for s: float in [-1.0, 1.0]:
		var wing := Node3D.new()                                   # hung on its outer edge
		wing.name = "Left" if s < 0.0 else "Right"
		wing.position = Vector3(s * w * 0.5, 0, 0)
		root.add_child(wing)
		var m := Kit.Geo.new()
		m.day = Vector2(0.9, 0.0)
		var hw := w * 0.5 - 0.01
		var x0 := minf(0.0, -s * hw)
		var x1 := maxf(0.0, -s * hw)
		m.box(x0, 0.02, -0.09, x1, h - 0.02, 0.09, plate)
		for q in 3:
			m.box(x0 + 0.05, 0.25 + q * (h - 0.62) * 0.5, 0.09, x1 - 0.05, 0.42 + q * (h - 0.62) * 0.5, 0.15, STEEL)
		for q in 5:
			for e: float in [0.33, h - 0.29]:
				m.dome(Vector3(lerpf(x0 + 0.15, x1 - 0.15, q / 4.0), e, 0.15), Vector3(0.035, 0.035, 0.03), 6, 2, STEEL, -PI * 0.5)
		var c := Vector3(-s * hw * 0.72, h * 0.47, 0.15)
		m.tube(c, c + Vector3(0, 0, 0.09), 0.05, 0.05, 8, STEEL)
		m.tube(c + Vector3(0, 0, 0.07), c + Vector3(0, 0, 0.10), 0.20, 0.20, 16, YELLOW, true, true)
		m.tube(c + Vector3(0, 0, 0.101), c + Vector3(0, 0, 0.102), 0.15, 0.15, 16, plate, false, true)
		_put(wing, "Mesh", m)
	return root
