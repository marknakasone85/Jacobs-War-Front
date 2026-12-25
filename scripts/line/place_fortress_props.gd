extends "res://scripts/line/place_airfield_props.gd"
## What stands about in the Fortress: the first wall, parapets, the dressing of the big walls, tunnels in the mountain, rails along the
## roads, pipes and steam, lamps, tank traps and basalt on the beach, and the invisible edges. The plan's own keys:
##   "ramparts": [[x0, x1, foot, top, left end free, right end free], ...]     pieces of the first wall, from west to east at "wall_y": [y0, y1]
##   "side_walls": [[x0, y0, x1, y1, h0, h1], ...]     plain thick walls (black stone)
##   "fronts": [[x0, x1, y, h0, h1, style, [[from, to], ...]], ...]    terraces' fronts that look south (place_fortress_walls.gd front())
##   "parapets": [[x0, y0, x1, y1, h], ...]            chest-high concrete along x or y; h = the ground it stands on
##   "stringers": [[x, y0, h0, y1, h1], ...]           low walls along a ramp or a flight of steps that climbs north: h0 at y0, h1 at y1
##   "steel": [["deck", x0, y0, x1, y1, h, [open sides]], ["flight", x0, y0, h0, x1, y1, h1, w], ["rail", x0, y0, h0, x1, y1, h1]]
##   "pipes3": [[radius, colour, [x, y, h], ...], ...]  colour: 0 steel, 1 rusty, 2 lagged in white, 3 green
##   "steam": [[x, y, h, size, light], ...]            where steam comes out (place_fortress.gd)
##   "lamps": [[kind, x, y, degrees, how high, how bright, how far], ...]    kinds: flood (a mast), post, wall, strip, red (a warning lamp)
##   "rocks": [[x, y, r, h], ...]                      basalt columns in a cluster, with cover     "things": see thing()

const Black := preload("res://scripts/line/place_fortress_look.gd")
const Gates := preload("res://scripts/line/place_fortress_walls.gd")
const Steel := preload("res://scripts/line/place_bigdig_steel.gd")
const Boats := preload("res://scripts/line/place_fortress_boats.gd")
const TW := 8.0                         # a tunnel's mouth: how wide, how high
const TH := 6.4
const DOOR := 9.0
const SKY := 70.0                       # so high the invisible edges along the roads go (nobody flies over one of them from further up)

var reds: Array = []                    # warning lamps: [position, energy, reach]
var real: Array = []                    # lamps that really shine: [position, energy, reach]
var mouths: Array = []                  # the tunnels' mouths: Transform3D, +z = out


func parts() -> Array:
	return [_first_wall, _fronts, _parapets, _stringers, _tunnels, _gate_houses, _steelwork, _road_rails, _lamps, _tubes, _gun_rings, sandbag_walls, _beach_boats, things, _basalt, _far_rocks, edges]


func _reserve() -> void:
	super._reserve()
	for e: Array in plan.get("mounts", []):
		take(float(e[0]), float(e[1]), 1.4)
	for e: Array in plan.get("lamps", []):
		if str(e[0]) in ["flood", "post"]:
			take(float(e[1]), float(e[2]), 0.4)
	for r: Array in plan.get("keep_free", []):
		take(float(r[0]), float(r[1]), float(r[2]))


## Everything drawn at a spot gets the light of the lamps there.
func geo(x: float, y: float, near: bool = false) -> Kit.Geo:
	var m := super.geo(x, y, near)
	var lamps: Object = g.get("lamps")
	m.day = Vector2(1.0, float(lamps.call("at", W(x, y, g.ground(x, y) + 1.2)))) if lamps else Vector2(1.0, 0.0)
	return m


# ================================================================ walls
func _first_wall() -> void:
	var wy: Array = plan["wall_y"]
	var z0 := g.wz(float(wy[1]))
	var z1 := g.wz(float(wy[0]))
	for e: Array in plan["ramparts"]:
		var x0 := float(e[0])
		var x1 := float(e[1])
		var n := maxi(1, roundi((x1 - x0) / 16.0))                    # in pieces, so they get their own light
		for k in n:
			var a := lerpf(x0, x1, float(k) / n)
			var b := lerpf(x0, x1, float(k + 1) / n)
			var m := geo((a + b) * 0.5, float(wy[0]) - 1.0)
			Gates.old_wall(m, geo((a + b) * 0.5, float(wy[0]) - 1.0, true), sol, g.wx(a), g.wx(b), z0, z1, float(e[2]), float(e[3]), rng, Vector2(float(e[4]) if k == 0 else 0.0, float(e[5]) if k == n - 1 else 0.0))
	for e: Array in plan.get("side_walls", []):
		var m := geo((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5)
		bx(e[0], e[1], e[4], e[2], e[3], e[5], Gates.MASON, "stone", 1)
		m.box(g.wx(float(e[0])) - 0.12, float(e[5]), g.wz(float(e[3])) - 0.12, g.wx(float(e[2])) + 0.12, float(e[5]) + 0.22, g.wz(float(e[1])) + 0.12, Black.CAST, 0)
		var along_x := absf(float(e[2]) - float(e[0])) > absf(float(e[3]) - float(e[1]))
		var ln := absf(float(e[2]) - float(e[0])) if along_x else absf(float(e[3]) - float(e[1]))
		for k in maxi(1, roundi(ln / 6.0)):
			var t := (k + 0.5) / maxi(1, roundi(ln / 6.0))
			var c := Vector2(lerpf(e[0], e[2], t), lerpf(e[1], e[3], t)) if along_x else Vector2((float(e[0]) + float(e[2])) * 0.5, lerpf(e[1], e[3], t))
			var hw := Vector2(0.5, absf(float(e[3]) - float(e[1])) * 0.5 + 0.35) if along_x else Vector2(absf(float(e[2]) - float(e[0])) * 0.5 + 0.35, 0.5)
			m.box(g.wx(c.x) - hw.x, float(e[4]), g.wz(c.y) - hw.y, g.wx(c.x) + hw.x, float(e[5]) - 0.8, g.wz(c.y) + hw.y, Gates.BLOCK, 1)
			sol.box(g.wx(c.x) - hw.x, float(e[4]), g.wz(c.y) - hw.y, g.wx(c.x) + hw.x, float(e[5]) - 0.8, g.wz(c.y) + hw.y, "stone")


func _fronts() -> void:
	for e: Array in plan["fronts"]:
		var x0 := float(e[0])
		var x1 := float(e[1])
		var y := float(e[2])
		var gaps := []
		for q: Array in (e[6] if e.size() > 6 else []):
			gaps.append([g.wx(float(q[0])), g.wx(float(q[1]))])
		var n := maxi(1, roundi((x1 - x0) / 30.0))
		for k in n:
			var a := lerpf(x0, x1, float(k) / n)
			var b := lerpf(x0, x1, float(k + 1) / n)
			var m := geo((a + b) * 0.5, y - 2.0)
			var mine := gaps.filter(func(q: Array) -> bool: return float(q[1]) > g.wx(a) and float(q[0]) < g.wx(b))
			Gates.front(m, geo((a + b) * 0.5, y - 2.0, true), g.wx(a), g.wx(b), g.wz(y), float(e[3]), float(e[4]), int(e[5]), rng, mine)
	for e: Array in plan.get("buttress_solids", []):                  # [x, y, w, deep, h0, h1]: where people walk along them
		solid(float(e[0]) - float(e[2]) * 0.5, float(e[1]) - float(e[3]), e[4], float(e[0]) + float(e[2]) * 0.5, e[1], e[5], "stone")


## Chest-high concrete with a steel cap: you can kneel behind it anywhere.
func _parapets() -> void:
	for e: Array in plan["parapets"]:
		var x0 := float(e[0])
		var y0 := float(e[1])
		var x1 := float(e[2])
		var y1 := float(e[3])
		var h := float(e[4])
		var up := float(e[5]) if e.size() > 5 else 1.0
		var ln := maxf(absf(x1 - x0), absf(y1 - y0))
		var east := absf(x1 - x0) > absf(y1 - y0)
		var n := maxi(1, roundi(ln / 6.0))
		var t := 0.20
		for k in n:
			var a := Vector2(lerpf(x0, x1, float(k) / n), lerpf(y0, y1, float(k) / n))
			var b := Vector2(lerpf(x0, x1, float(k + 1) / n), lerpf(y0, y1, float(k + 1) / n))
			var r := [minf(a.x, b.x), minf(a.y, b.y) - t, maxf(a.x, b.x), maxf(a.y, b.y) + t] if east else [minf(a.x, b.x) - t, minf(a.y, b.y), maxf(a.x, b.x) + t, maxf(a.y, b.y)]
			var mid := (a + b) * 0.5
			place = g.place_at(mid.x + (0.0 if east else 0.6), mid.y + (0.6 if east else 0.0))
			var m := geo(mid.x, mid.y)
			m.day.y = maxf(m.day.y, float((g.get("lamps") as Object).call("at", W(mid.x, mid.y, h + 0.8))))
			bx(r[0], r[1], h - 0.25, r[2], r[3], h + up - 0.09, Black.CAST, "", 1)
			bx(float(r[0]) - 0.05, float(r[1]) - 0.05, h + up - 0.09, float(r[2]) + 0.05, float(r[3]) + 0.05, h + up, Gates.PLATE_DARK, "", 0)
			if k % 2 == 0:                                           # a small lamp at its foot
				var c := W(mid.x, mid.y, h + 0.42)
				var s := Vector3(0.22, 0.05, t + 0.02) if east else Vector3(t + 0.02, 0.05, 0.22)
				m.box(c.x - s.x, c.y - s.y, c.z - s.z, c.x + s.x, c.y + s.y, c.z + s.z, Gates.LIT, 0)
		solid(minf(x0, x1) - (0.0 if east else t), minf(y0, y1) - (t if east else 0.0), h - 0.3, maxf(x0, x1) + (0.0 if east else t), maxf(y0, y1) + (t if east else 0.0), h + up, "concrete")
		var c := Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5)
		cover(c.x, c.y, h, Vector3(absf(x1 - x0) if east else t * 2.0, up, t * 2.0 if east else absf(y1 - y0)), 0.0)


## A low wall that climbs with the steps beside it.
func _stringers() -> void:
	var t := 0.17
	var up := 0.62
	for e: Array in plan.get("stringers", []):
		var x := float(e[0])
		var y0 := float(e[1])
		var h0 := float(e[2])
		var y1 := float(e[3])
		var h1 := float(e[4])
		var m := geo(x, (y0 + y1) * 0.5)
		var pts := PackedVector3Array()
		for s: float in [-1.0, 1.0]:
			var a := W(x + s * t, y0 - 0.25, h0 - 0.2)
			var b := W(x + s * t, y0 - 0.25, h0 + up)
			var c := W(x + s * t, y1 + 0.02, h1 + up)
			var d := W(x + s * t, y1 + 0.02, h0 - 0.2)
			m.face(b, c, d, a, Black.CAST, Vector3(s, 0, 0))
			pts.append_array(PackedVector3Array([a, b, c, d]))
		m.face(pts[1], pts[5], pts[6], pts[2], Gates.PLATE_DARK, Vector3.UP)
		m.face(pts[1], pts[5], pts[4], pts[0], Black.CAST, Vector3(0, 0, 1))
		m.face(pts[2], pts[6], pts[7], pts[3], Black.CAST, Vector3(0, 0, -1))
		sol.hull(pts, "concrete")
	var gs: Array = plan["gate3_at"]                                  # the rock behind the top step of the grand stair is solid
	walls.append([W(float(gs[0]), float(gs[8]) + 0.4, (float(gs[4]) + float(gs[5])) * 0.5 - 0.3), Vector3(float(gs[6]) + 0.6, float(gs[5]) - float(gs[4]) - 0.4, 0.3), 0.0])


# ================================================================ the mountain's own doors, and the roads
func _tunnels() -> void:
	var roads: Array = g.get("roads")
	for k in roads.size():
		var at: Array = g.call("road_at", k, DOOR)
		var p: Vector2 = at[0]
		var u: Vector2 = at[1]
		var h := float(at[2])
		var out := Vector3(u.x, 0, -u.y)
		var side := Vector3.UP.cross(out)
		var xf := Transform3D(Basis(side, Vector3.UP, out), W(p.x, p.y, h))
		mouths.append(xf)
		var m := geo(p.x + u.x * 4.0, p.y + u.y * 4.0)
		m.day = Vector2(1.0, 0.55)
		Gates.tunnel(m, sol, xf, TW, TH, DOOR + 0.4)
		reds.append([xf * Vector3(-TW * 0.5 - 1.75, TH * 0.52, 2.0), 1.3, 11.0])
		reds.append([xf * Vector3(TW * 0.5 + 1.75, TH * 0.52, 2.0), 1.3, 11.0])
		for q in 13:                                                    # rock lies over it
			var o := xf * Vector3(rng.randf_range(-5.6, 5.6), TH + 2.1, -rng.randf_range(0.8, DOOR + 1.5))
			_lump(g.px(o.x), g.py(o.z), o.y + rng.randf_range(-0.3, 0.6), rng.randf_range(1.6, 3.4), false)


## A crash rail on both sides of every road, and the edge people stop at. At the pad they end at the corners of the gap in its parapet
## (the plan's "mouths").
func _road_rails() -> void:
	var roads: Array = g.get("roads")
	var pad: Array = plan["island"]["pad"]
	var inside := Rect2(float(pad[0]), float(pad[1]), float(pad[2]), float(pad[3])).grow(0.45)
	for k in roads.size():
		var ln := float((roads[k] as Dictionary)["len"])
		var n := maxi(1, roundi((ln - DOOR - 0.5) / 3.6))
		for s: float in [-1.0, 1.0]:
			var last := Vector3.INF
			var last2 := Vector3.INF
			for q in n + 1:
				var at: Array = g.call("road_at", k, lerpf(DOOR + 0.4, ln - 0.15, float(q) / n))
				var p: Vector2 = at[0]
				var u: Vector2 = at[1]
				var o := Vector2(-u.y, u.x) * s
				if inside.has_point(p + o * 4.55):
					break
				var a := W(p.x + o.x * 4.32, p.y + o.y * 4.32, 0.0)
				a.y = g.ground(p.x + o.x * 4.0, p.y + o.y * 4.0)
				var b := W(p.x + o.x * 4.55, p.y + o.y * 4.55, a.y)
				_rail_post(a, q + k)
				if last != Vector3.INF:
					_rail_piece(last, a, last2, b, q + k)
				last = a
				last2 = b
			var best := Vector2(g.px(last2.x), g.py(last2.z))
			var bd := 9.0
			for c: Array in plan["mouths"]:
				var d := Vector2(float(c[0]), float(c[1])).distance_to(Vector2(g.px(last2.x), g.py(last2.z)))
				if d < bd:
					bd = d
					best = Vector2(float(c[0]), float(c[1]))
			if bd > 0.1 and bd < 9.0:
				var e := W(best.x, best.y, float(plan["island"]["road"][0][1]))
				_rail_piece(last, e, last2, e, k)


func _rail_post(a: Vector3, q: int) -> void:
	var m := geo(g.px(a.x), g.py(a.z))
	m.tube(a - Vector3(0, 0.3, 0), a + Vector3(0, 0.86, 0), 0.055, 0.055, 6, Gates.STEEL, false, true)
	m.box(a.x - 0.05, a.y + 0.86, a.z - 0.05, a.x + 0.05, a.y + 0.96, a.z + 0.05, Gates.LIT if q % 2 else Gates.RED, 0)


## A piece of rail from a to b, and the edge from a2 to b2 (a little further out).
func _rail_piece(a: Vector3, b: Vector3, a2: Vector3, b2: Vector3, q: int) -> void:
	var m := geo(g.px((a.x + b.x) * 0.5), g.py((a.z + b.z) * 0.5))
	for hh: float in [0.46, 0.68]:
		_beam(m, a + Vector3(0, hh, 0), b + Vector3(0, hh, 0), 0.05, 0.16, Gates.RUSTY if q % 5 == 0 else Gates.PLATE)
	var d := b2 - a2
	var lo := minf(a2.y, b2.y) - 0.9
	walls.append([Vector3((a2.x + b2.x) * 0.5, (lo + SKY) * 0.5, (a2.z + b2.z) * 0.5), Vector3(0.14, SKY - lo, Vector2(d.x, d.z).length() + 0.12), atan2(d.x, d.z)])


## A flat bar from a to b that may climb.
func _beam(m: Kit.Geo, a: Vector3, b: Vector3, t: float, h: float, col: Color) -> void:
	var fwd := (b - a).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	m.obox(Transform3D(Basis(side, side.cross(fwd), -fwd), (a + b) * 0.5), Vector3(t, h, a.distance_to(b)), col, 0)


# ================================================================ round the gates
## The second gate: two towers and a beam over it, with a walk on top. The third: a block of steel and stone in Scorn's wall.
func _gate_houses() -> void:
	var e: Array = plan["gate2_at"]                                    # [x, y of the wall's face, wide, high, ground, top]
	var x := float(e[0])
	var y := float(e[1])
	var w := float(e[2]) * 0.5
	var lo := float(e[4])
	var hi := float(e[5])
	var m := geo(x, y - 1.0)
	for s: float in [-1.0, 1.0]:
		var a := x + s * w
		var b := x + s * (w + 3.4)
		bx(minf(a, b), y - 1.5, lo - 0.3, maxf(a, b), y, hi + 2.3, Black.CAST_DARK, "stone", 1)
		bx(minf(a, b) - 0.25, y - 1.8, hi + 2.3, maxf(a, b) + 0.25, y + 0.3, hi + 2.75, Black.CAST, "", 0)
		bx(minf(a, b) - 0.02, y - 1.53, lo - 0.1, maxf(a, b) + 0.02, y - 1.5, lo + 1.1, Black.HAZARD)
		var c := (a + b) * 0.5
		bx(c - 0.16, y - 1.62, lo + 2.2, c + 0.16, y - 1.5, lo + 7.2, Gates.LIT)
		m.dome(W(c, y - 0.4, hi + 2.75), Vector3(0.24, 0.30, 0.24), 12, 5, Gates.RED, 0.0)
		reds.append([W(c, y - 0.4, hi + 3.2), 1.4, 14.0])
	bx(x - w, y - 1.0, lo + float(e[3]), x + w, y + 1.6, hi, Black.CAST_DARK, "stone", 0)
	bx(x - w, y - 1.05, lo + float(e[3]), x + w, y - 1.0, lo + float(e[3]) + 0.8, Black.HAZARD)
	Gates.meridian(m, Transform3D(Basis(), W(x, y - 1.02, lo + float(e[3]) + 2.1)), 1.2, Gates.BLACK, Gates.PLATE, Gates.RED)
	walls.append([W(x, y - 0.95, hi + 1.7), Vector3(w * 2.0, 3.4, 0.14), 0.0])      # nobody falls off the walk over the gate
	walls.append([W(x, y + 1.55, hi + 1.7), Vector3(w * 2.0, 3.4, 0.14), 0.0])
	for yy: float in [y - 0.9, y + 1.5]:
		var st := Steel.new(m, sol, [])
		st.bars = Gates.STEEL
		st.rail(W(x - w, yy, hi), W(x + w, yy, hi), false)
	# the third
	e = plan["gate3_at"]
	x = float(e[0])
	y = float(e[1])
	w = float(e[2]) * 0.5
	lo = float(e[4])
	hi = float(e[5])
	var wide := float(e[6]) * 0.5                                      # half the cutting the stairs lie in
	m = geo(x, y - 1.0)
	for s: float in [-1.0, 1.0]:
		var a := x + s * w
		var b := x + s * (wide + 2.6)
		bx(minf(a, b), y - 1.3, lo - 0.3, maxf(a, b), y, hi + 1.7, Black.SLAB, "stone", 1)
		bx(minf(a, x + s * wide), y, lo - 0.3, maxf(a, x + s * wide), y + 3.0, hi + 1.7, Black.SLAB, "stone", 1)
		bx(minf(a, b) - 0.12, y - 1.42, hi + 1.7, maxf(a, b) + 0.12, y + 3.1, hi + 1.95, Gates.BRASS)
		for q in 3:
			var c := lerpf(a, b, 0.2 + q * 0.3)
			bx(c - 0.05, y - 1.33, lo + 0.5, c + 0.05, y - 1.3, hi + 1.2, Gates.LIT)
		m.dome(W((a + b) * 0.5, y - 0.6, hi + 1.95), Vector3(0.22, 0.28, 0.22), 12, 5, Gates.RED, 0.0)
		reds.append([W((a + b) * 0.5, y - 0.8, hi + 2.4), 1.2, 12.0])
	bx(x - w, y - 1.3, lo + float(e[3]), x + w, y + 3.0, hi + 1.2, Black.SLAB, "stone", 0)
	bx(x - w - 0.1, y - 1.4, hi + 1.2, x + w + 0.1, y + 3.1, hi + 1.42, Gates.BRASS)
	bx(x - w, y - 1.36, lo + float(e[3]), x + w, y - 1.3, lo + float(e[3]) + 0.36, Black.HAZARD)
	# lamps along both sides of the grand stair, and balls of black stone on posts
	var s0 := float(e[7])
	var s1 := float(e[8])
	for q in 7:
		var yy := lerpf(s0, s1, (q + 0.5) / 7.0)
		var h := g.ground(x, yy)
		for s: float in [-1.0, 1.0]:
			var c := x + s * (wide - 0.02)
			var mm := geo(c, yy)
			mm.box(g.wx(c) - 0.05, h + 1.1, g.wz(yy) - 0.45, g.wx(c) + 0.05, h + 1.25, g.wz(yy) + 0.45, Gates.LIT, 0)
	for s: float in [-1.0, 1.0]:
		var c := x + s * (wide + 1.3)
		var o := W(c, s1 + 1.6, hi)
		var mm := geo(c, s1 + 1.6)
		mm.box(o.x - 0.6, o.y - 0.1, o.z - 0.6, o.x + 0.6, o.y + 1.3, o.z + 0.6, Black.SLAB, 1)
		mm.box(o.x - 0.66, o.y + 1.3, o.z - 0.66, o.x + 0.66, o.y + 1.4, o.z + 0.66, Gates.BRASS, 0)
		mm.dome(o + Vector3(0, 2.05, 0), Vector3(0.66, 0.66, 0.66), 20, 12, Black.SLAB, -PI * 0.5)
		sol.box(o.x - 0.6, o.y - 0.1, o.z - 0.6, o.x + 0.6, o.y + 2.5, o.z + 0.6, "stone")
		cover(c, s1 + 1.6, hi, Vector3(1.2, 2.4, 1.2), 0.0)
		take(c, s1 + 1.6, 1.0)


func _steelwork() -> void:
	for e: Array in plan.get("steel", []):
		match str(e[0]):
			"deck":
				var st := Steel.new(geo((float(e[1]) + float(e[3])) * 0.5, (float(e[2]) + float(e[4])) * 0.5), sol, walls)
				st.bars = Gates.STEEL
				st.beam = Gates.PLATE_DARK
				st.deck(W(float(e[1]), float(e[2]), float(e[5])), W(float(e[3]), float(e[4]), float(e[5])), e[6], Black.TREAD)
			"flight":
				var st := Steel.new(geo(float(e[1]), float(e[2])), sol, walls)
				st.bars = Gates.STEEL
				st.beam = Gates.PLATE_DARK
				st.flight(W(float(e[1]), float(e[2]), float(e[3])), W(float(e[4]), float(e[5]), float(e[6])), float(e[7]))
			"rail":
				var st := Steel.new(geo(float(e[1]), float(e[2])), sol, walls)
				st.bars = Gates.BRASS if e.size() > 7 else Gates.STEEL
				st.rail(W(float(e[1]), float(e[2]), float(e[3])), W(float(e[4]), float(e[5]), float(e[6])))


# ================================================================ lamps, pipes
func _lamps() -> void:
	for e: Array in plan.get("lamps", []):
		var x := float(e[1])
		var y := float(e[2])
		var h := g.ground(x, y)
		var up := float(e[4])
		var a := deg_to_rad(float(e[3]))
		var to := Vector3(sin(a), 0, -cos(a))                         # compass degrees
		var c := W(x, y, h)
		var m := geo(x, y)
		match str(e[0]):
			"flood":                                                   # a lattice mast with two big lamps
				for q: Vector2 in [Vector2(-0.28, -0.28), Vector2(0.28, -0.28), Vector2(0.28, 0.28), Vector2(-0.28, 0.28)]:
					m.tube(c + Vector3(q.x, -0.2, q.y), c + Vector3(q.x * 0.55, up, q.y * 0.55), 0.035, 0.03, 5, Gates.STEEL, false, true)
				var n := int(up / 0.9)
				for q in n:
					var t0 := lerpf(1.0, 0.55, float(q) / n) * 0.28
					var t1 := lerpf(1.0, 0.55, float(q + 1) / n) * 0.28
					for r in 4:
						var bs := Basis(Vector3.UP, r * PI * 0.5)
						m.tube(c + bs * Vector3(-t0, q * 0.9, t0), c + bs * Vector3(t1, (q + 1) * 0.9, t1), 0.016, 0.016, 4, Gates.STEEL, false, false)
				m.box(c.x - 0.45, c.y - 0.2, c.z - 0.45, c.x + 0.45, c.y + 0.22, c.z + 0.45, Black.CAST, 1)
				var side := to.cross(Vector3.UP)
				for s: float in [-0.42, 0.42]:
					var o := c + Vector3(0, up + 0.12, 0) + side * s + to * 0.12
					var bs := Basis(side, Vector3.UP, -to) * Basis(Vector3.RIGHT, -0.5)
					m.obox(Transform3D(bs, o), Vector3(0.62, 0.52, 0.22), Gates.PLATE_DARK, 0)
					m.obox(Transform3D(bs, o - bs.z * 0.12), Vector3(0.54, 0.44, 0.02), Gates.PALE if e.size() > 7 else Gates.LIT, 0)
				sol.box(c.x - 0.32, c.y, c.z - 0.32, c.x + 0.32, c.y + up, c.z + 0.32, "metal")
			"post":
				m.tube(c - Vector3(0, 0.1, 0), c + Vector3(0, 0.4, 0), 0.14, 0.10, 9, Gates.PLATE_DARK, false, true)
				m.tube(c + Vector3(0, 0.4, 0), c + Vector3(0, up, 0), 0.05, 0.045, 7, Gates.STEEL, false, true)
				m.tube(c + Vector3(0, up, 0), c + Vector3(0, up, 0) + to * 0.7, 0.035, 0.035, 6, Gates.STEEL, true, true)
				m.tube(c + Vector3(0, up - 0.02, 0) + to * 0.7, c + Vector3(0, up + 0.12, 0) + to * 0.7, 0.24, 0.08, 12, Gates.PLATE_DARK, true, true)
				m.dome(c + Vector3(0, up - 0.03, 0) + to * 0.7, Vector3(0.13, 0.10, 0.13), 10, 5, Gates.LIT, -PI * 0.5)
				sol.box(c.x - 0.09, c.y, c.z - 0.09, c.x + 0.09, c.y + up, c.z + 0.09, "metal")
			"wall":                                                    # on a wall behind it: `to` = where it looks
				var o := c + Vector3(0, up, 0)
				m.tube(o - to * 0.35, o, 0.035, 0.035, 6, Gates.STEEL, true, true)
				m.tube(o - Vector3(0, 0.02, 0), o + Vector3(0, 0.16, 0), 0.26, 0.08, 12, Gates.PLATE_DARK, true, true)
				m.dome(o - Vector3(0, 0.03, 0), Vector3(0.14, 0.10, 0.14), 10, 5, Gates.LIT, -PI * 0.5)
			"red":
				m.tube(c, c + Vector3(0, up, 0), 0.05, 0.04, 6, Gates.STEEL, false, true)
				m.dome(c + Vector3(0, up, 0), Vector3(0.16, 0.22, 0.16), 10, 5, Gates.RED, 0.0)
				reds.append([c + Vector3(0, up + 0.3, 0), float(e[5]), float(e[6])])
		if str(e[0]) != "red" and float(e[5]) >= 0.9:
			real.append([c + Vector3(0, up - 0.15, 0) + to * 0.7, float(e[5]) * 0.75, float(e[6])])


func _tubes() -> void:
	for e: Array in plan.get("pipes3", []):
		var r := float(e[0])
		var col: Color = [Gates.STEEL, Gates.RUSTY, Kit.C(Kit.PLAIN, 0.46, 0.45, 0.42), Color(0.12, 0.33, 0.30, 47 / 255.0)][int(e[1])]
		var pts := []
		for q in range(2, e.size()):
			pts.append(W(float(e[q][0]), float(e[q][1]), float(e[q][2])))
		for k in range(1, pts.size()):
			var a: Vector3 = pts[k - 1]
			var b: Vector3 = pts[k]
			var ln := a.distance_to(b)
			var dir := (b - a) / maxf(ln, 0.01)
			var mid := (a + b) * 0.5
			var m := geo(g.px(mid.x), g.py(mid.z))
			m.tube(a, b, r, r, 14 if r > 0.25 else 9, col, true, true)
			if k < pts.size() - 1:
				m.dome(b, Vector3.ONE * r * 1.12, 12, 8, col, -PI * 0.5)
			for q in int(ln / 3.4):                                    # flanges, and feet under what lies level
				var p := a + dir * ((q + 0.5) * 3.4)
				m.tube(p - dir * 0.06, p + dir * 0.06, r * 1.28, r * 1.28, 14, Gates.STEEL, true, true)
				var hh := g.ground(g.px(p.x), g.py(p.z))
				if absf(dir.y) < 0.1 and p.y - r - hh > 0.2 and p.y - hh < 6.0:
					m.box(p.x - 0.10, hh - 0.1, p.z - 0.10, p.x + 0.10, p.y - r * 0.7, p.z + 0.10, Gates.PLATE_DARK, 1)
					if p.y - r - hh > 1.9:
						sol.box(p.x - 0.10, hh - 0.1, p.z - 0.10, p.x + 0.10, p.y - r, p.z + 0.10, "metal")
			var flat := Vector3(dir.x, 0, dir.z)
			var foot := g.ground(g.px(mid.x), g.py(mid.z))
			if flat.length() > 0.9:
				var low := minf(a.y, b.y) - r
				if low - foot < 1.9:                                      # nobody crawls under it
					sol.cbox(Vector3(mid.x, (mid.y + r + foot - 0.1) * 0.5, mid.z), Vector3(r * 2.0, mid.y + r - foot + 0.1, Vector2(b.x - a.x, b.z - a.z).length()), atan2(dir.x, dir.z), "metal")
					if mid.y + r - foot > 0.75 and mid.y + r - foot < 2.4:
						cover(g.px(mid.x), g.py(mid.z), foot, Vector3(r * 2.0, mid.y + r - foot, ln), atan2(dir.x, dir.z))
				else:
					sol.cbox(mid, Vector3(r * 1.8, r * 1.8, Vector2(b.x - a.x, b.z - a.z).length()), atan2(dir.x, dir.z), "metal")
			else:
				sol.cbox(mid, Vector3(r * 1.8, absf(b.y - a.y), r * 1.8), 0.0, "metal")


# ================================================================ things by name
func thing(kind: String, x: float, y: float, yaw: float) -> void:
	match kind:
		"hedgehog": _hedgehog(x, y, yaw)
		"teeth": _teeth(x, y, yaw)
		"wire": _wire_fence(x, y, yaw)
		"fan": _fan(x, y, yaw)
		"transformer": _transformer(x, y, yaw)
		"tank_round": _tank_round(x, y)
		"generator": _generator(x, y, yaw)
		"flatbed", "tractor", "forklift", "van": _wheels_on(kind, x, y, yaw)
		"speaker": _speaker(x, y, yaw)
		"flagpole": _banner_pole(x, y, yaw)
		"windsock": _windsock(x, y)
		"padlight": _padlight(x, y)
		"block": _block(x, y, yaw)
		"missiles": _missiles(x, y, yaw)
		"scope": _scope(x, y, yaw)
		"vent": _vent(x, y)
		"cable_drum": _cable_drum(x, y, yaw)
		_: super.thing(kind, x, y, yaw)


func _hedgehog(x: float, y: float, yaw: float) -> void:              # three beams of rusty steel, crossed
	var c := W(x, y, g.ground(x, y) + 0.52)
	var m := geo(x, y)
	var turn := Basis(Vector3.UP, yaw)
	for q in 3:
		var bs := turn * Basis(Vector3.UP, q * TAU / 3.0) * Basis(Vector3.RIGHT, 0.95)
		for s: float in [-0.07, 0.07]:
			m.obox(Transform3D(bs, c + bs.x * s), Vector3(0.025, 1.9, 0.15), Gates.RUSTY, 0)
		m.obox(Transform3D(bs, c), Vector3(0.14, 1.9, 0.025), Gates.RUSTY, 0)
	m.tube(c - Vector3(0, 0.12, 0), c + Vector3(0, 0.12, 0), 0.20, 0.20, 9, Gates.STEEL, true, true)
	sol.cbox(c + Vector3(0, -0.05, 0), Vector3(1.05, 1.1, 1.05), yaw, "metal")
	cover(x, y, g.ground(x, y), Vector3(1.05, 1.0, 1.05), yaw)
	take(x, y, 1.0)


func _teeth(x: float, y: float, yaw: float) -> void:                 # a row of concrete teeth
	for q in 4:
		var o := Vector2(x, y) + Vector2(cos(yaw), sin(yaw)) * (q - 1.5) * 1.55
		var h := g.ground(o.x, o.y)
		var c := W(o.x, o.y, h - 0.25)
		var m := geo(o.x, o.y)
		var a := 0.62
		var b := 0.20
		var up := 1.32
		for s in 4:
			var bs := Basis(Vector3.UP, yaw + s * PI * 0.5)
			m.face(c + bs * Vector3(-b, up, b), c + bs * Vector3(b, up, b), c + bs * Vector3(a, 0, a), c + bs * Vector3(-a, 0, a), Black.CAST, bs * Vector3(0, 0.3, 1))
		m.box(c.x - b, c.y + up - 0.02, c.z - b, c.x + b, c.y + up, c.z + b, Black.CAST, 1)
		sol.cbox(c + Vector3(0, 0.62, 0), Vector3(0.92, 1.3, 0.92), yaw, "concrete")
		cover(o.x, o.y, h, Vector3(0.92, 1.02, 0.92), yaw)
		take(o.x, o.y, 0.75)


func _wire_fence(x: float, y: float, yaw: float) -> void:            # a coil of barbed wire between posts, 6 m
	var d := Vector3(cos(yaw), 0, -sin(yaw))
	var c := W(x, y, g.ground(x, y))
	var a := c - d * 3.0
	var b := c + d * 3.0
	a.y = g.ground(g.px(a.x), g.py(a.z))
	b.y = g.ground(g.px(b.x), g.py(b.z))
	Gates.coil(geo(x, y, true), a, b, 0.44, rng)
	Gates.coil(geo(x, y, true), a + Vector3(0, 0.62, 0), b + Vector3(0, 0.62, 0), 0.34, rng)
	for q in 4:
		var p := a.lerp(b, q / 3.0)
		geo(x, y).tube(p - Vector3(0, 0.2, 0), p + Vector3(0, 1.35, 0), 0.035, 0.03, 5, Gates.RUSTY, false, true)
	walls.append([(a + b) * 0.5 + Vector3(0, 0.7, 0), Vector3(0.7, 2.0 + absf(a.y - b.y), 6.0), atan2(d.x, d.z)])
	for q in 5:
		take(g.px(a.lerp(b, q / 4.0).x), g.py(a.lerp(b, q / 4.0).z), 0.7)


func _fan(x: float, y: float, yaw: float) -> void:                   # a cooling tower with a fan on top
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -1.5, 0.0, -1.5, 1.5, 0.3, 1.5, Black.CAST, 1)
	_b(m, xf, -1.35, 0.3, -1.35, 1.35, 2.3, 1.35, Gates.PLATE)
	for q in 6:
		_b(m, xf, -1.2, 0.5 + q * 0.27, 1.35, 1.2, 0.56 + q * 0.27, 1.47, Gates.STEEL)
		_b(m, xf, -1.2, 0.5 + q * 0.27, -1.47, 1.2, 0.56 + q * 0.27, -1.35, Gates.STEEL)
	m.tube(xf * Vector3(0, 2.3, 0), xf * Vector3(0, 2.75, 0), 1.2, 1.12, 22, Gates.PLATE_DARK, false, false)
	m.tube(xf * Vector3(0, 2.4, 0), xf * Vector3(0, 2.42, 0), 1.1, 1.1, 22, Gates.BLACK, false, true)
	for q in 5:
		m.obox(xf * Transform3D(Basis(Vector3.UP, q * TAU / 5.0) * Basis(Vector3.RIGHT, 0.35), Vector3(0, 2.55, 0) + Basis(Vector3.UP, q * TAU / 5.0) * Vector3(0.55, 0, 0)), Vector3(0.95, 0.03, 0.30), Gates.STEEL, 0)
	_s(xf, yaw, -1.5, 0.0, -1.5, 1.5, 2.7, 1.5, "metal")
	cover_boxes.append([xf.origin, Vector3(3.0, 2.7, 3.0), yaw, place])
	take(x, y, 2.0)


func _transformer(x: float, y: float, yaw: float) -> void:           # ribs, three porcelain horns, a hum
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -1.3, 0.0, -0.95, 1.3, 0.2, 0.95, Black.CAST, 1)
	_b(m, xf, -1.05, 0.2, -0.6, 1.05, 1.75, 0.6, Color(0.20, 0.27, 0.25, 47 / 255.0))
	for q in 9:
		for s: float in [-1.0, 1.0]:
			_b(m, xf, -0.98 + q * 0.235, 0.35, s * 0.6 if s > 0.0 else -0.86, -0.92 + q * 0.235, 1.6, 0.86 if s > 0.0 else -0.6, Gates.PLATE_DARK)
	for q in 3:
		var o := xf * Vector3(-0.65 + q * 0.65, 1.75, 0)
		for e in 5:
			m.tube(o + Vector3(0, e * 0.13, 0), o + Vector3(0, e * 0.13 + 0.09, 0), 0.13 - e * 0.012, 0.09, 12, Kit.C(Kit.PLAIN, 0.42, 0.26, 0.17), false, true)
		m.tube(o + Vector3(0, 0.62, 0), o + Vector3(0, 0.82, 0), 0.03, 0.03, 6, Gates.BRASS, false, true)
	_b(m, xf, 0.55, 0.7, 0.87, 0.95, 1.1, 0.90, Color(0.70, 0.50, 0.05, 16 / 255.0))
	_s(xf, yaw, -1.3, 0.0, -0.95, 1.3, 1.85, 0.95, "metal")
	cover_boxes.append([xf.origin, Vector3(2.6, 1.85, 1.9), yaw, place])
	take(x, y, 1.6)


func _tank_round(x: float, y: float) -> void:                         # a boiler standing up, 6 m
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c, c + Vector3(0, 0.4, 0), 1.9, 1.9, 24, Black.CAST, false, true)
	m.tube(c + Vector3(0, 0.4, 0), c + Vector3(0, 5.2, 0), 1.65, 1.65, 26, Gates.PLATE, false, false)
	m.dome(c + Vector3(0, 5.2, 0), Vector3(1.65, 0.9, 1.65), 26, 6, Gates.PLATE, 0.0)
	for q in 4:
		m.tube(c + Vector3(0, 0.8 + q * 1.35, 0), c + Vector3(0, 0.92 + q * 1.35, 0), 1.70, 1.70, 26, Gates.STEEL, true, true)
	m.tube(c + Vector3(0, 6.0, 0), c + Vector3(0, 6.9, 0), 0.22, 0.22, 10, Gates.RUSTY, false, true)
	m.tube(c + Vector3(1.2, 2.2, 1.2), c + Vector3(1.36, 2.2, 1.36), 0.24, 0.24, 16, Kit.C(Kit.PLAIN, 0.62, 0.60, 0.54), false, true)
	for q in 2:
		sol.cbox(c + Vector3(0, 2.9, 0), Vector3(3.1, 5.8, 1.9), q * PI * 0.5, "metal")
		sol.cbox(c + Vector3(0, 2.9, 0), Vector3(3.1, 5.8, 1.9), q * PI * 0.5 + PI * 0.25, "metal")
	cover_boxes.append([c, Vector3(3.2, 3.0, 3.2), 0.0, place])
	take(x, y, 2.2)


func _generator(x: float, y: float, yaw: float) -> void:             # a generator in its housing
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -0.95, 0.0, -1.7, 0.95, 0.22, 1.7, Gates.PLATE_DARK, 1)
	_b(m, xf, -0.9, 0.22, -1.65, 0.9, 1.75, 1.65, Color(0.23, 0.27, 0.19, 47 / 255.0))
	_b(m, xf, -0.95, 1.75, -1.7, 0.95, 1.84, 1.7, Gates.PLATE_DARK)
	for q in 7:
		_b(m, xf, 0.9, 0.5 + q * 0.15, -1.3, 0.93, 0.57 + q * 0.15, -0.2, Gates.BLACK)
	_b(m, xf, 0.9, 0.6, 0.3, 0.93, 1.3, 1.2, Gates.PLATE)
	_b(m, xf, 0.93, 1.05, 0.5, 0.94, 1.15, 0.6, Gates.GREEN)
	m.tube(xf * Vector3(-0.4, 1.84, -1.1), xf * Vector3(-0.4, 2.6, -1.1), 0.08, 0.08, 8, Gates.RUSTY, false, true)
	_s(xf, yaw, -0.95, 0.0, -1.7, 0.95, 1.86, 1.7, "metal")
	cover_boxes.append([xf.origin, Vector3(1.9, 1.86, 3.4), yaw, place])
	take(x, y, 1.9)


const Vehicles := preload("res://scripts/line/place_port_props.gd")

func _wheels_on(kind: String, x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var from := m.c.size()
	for b: Array in Vehicles.vehicle(m, kind, xf):
		sol.cbox(xf * (b[0] as Vector3), b[1], yaw, "metal")
		if (b[0] as Vector3).y - (b[1] as Vector3).y * 0.5 < 0.5:
			cover_boxes.append([xf * Vector3((b[0] as Vector3).x, 0, (b[0] as Vector3).z), b[1], yaw, place])
	for k in range(from, m.c.size()):                                 # army grey instead of a harbour's bright colours
		var c := m.c[k]
		var v := (c.r + c.g + c.b) / 3.0
		if absf(c.a - 16.0 / 255.0) < 0.001 and (v > 0.42 or maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) > 0.12):
			m.c[k] = Color(0.13 + v * 0.14, 0.145 + v * 0.15, 0.135 + v * 0.12, c.a)
	for q in 5:
		var p := xf * Vector3(0, 0, -3.2 + q * 1.6)
		if kind == "flatbed" or absf(-3.2 + q * 1.6) < 2.6:
			take(g.px(p.x), g.py(p.z), 1.5)


func _speaker(x: float, y: float, yaw: float) -> void:               # loudspeakers on a pole
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c - Vector3(0, 0.1, 0), c + Vector3(0, 5.6, 0), 0.07, 0.05, 7, Gates.STEEL, false, true)
	for q in 3:
		var d := Vector3(sin(yaw + q * TAU / 3.0), -0.12, cos(yaw + q * TAU / 3.0)).normalized()
		var o := c + Vector3(0, 5.2, 0) + d * 0.12
		m.tube(o, o + d * 0.28, 0.07, 0.10, 9, Gates.PLATE_DARK, true, false)
		m.tube(o + d * 0.28, o + d * 0.62, 0.10, 0.30, 14, Gates.PLATE, false, false)
		m.tube(o + d * 0.60, o + d * 0.61, 0.27, 0.27, 14, Gates.BLACK, false, true)
	sol.box(c.x - 0.08, c.y, c.z - 0.08, c.x + 0.08, c.y + 5.4, c.z + 0.08, "metal")
	take(x, y, 0.4)


func _banner_pole(x: float, y: float, yaw: float) -> void:           # a pennant like a warning sign, amber and black: nobody's country
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c - Vector3(0, 0.1, 0), c + Vector3(0, 0.3, 0), 0.22, 0.18, 12, Gates.BRASS, false, true)
	m.tube(c + Vector3(0, 0.3, 0), c + Vector3(0, 7.4, 0), 0.06, 0.05, 8, Gates.STEEL, false, true)
	m.dome(c + Vector3(0, 7.46, 0), Vector3(0.12, 0.12, 0.12), 10, 6, Gates.BRASS, -PI * 0.5)
	var way := Basis(Vector3.UP, yaw).x
	var nn := way.cross(Vector3.UP)
	var o := c + Vector3(0, 6.62, 0) + way * 0.06
	for q in 6:                                                       # six strips from the pole to its tip
		var t0 := q / 6.0
		var t1 := (q + 1) / 6.0
		var ink := Vector3(0.50, 0.235, 0.03) if q % 2 == 0 else Vector3(0.016, 0.016, 0.018)
		var a := o + way * 2.5 * t0
		var b := o + way * 2.5 * t1
		var ha := Vector3(0, 0.60 * (1.0 - t0) + 0.01, 0)
		var hb := Vector3(0, 0.60 * (1.0 - t1) + 0.01, 0)
		for sd: float in [1.0, -1.0]:
			var k := m.c.size()
			m.face(a + ha, b + hb, b - hb, a - ha, Color(ink.x, ink.y, ink.z, Kit.HANG / 255.0), nn * sd)
			for z in range(k, m.c.size()):                             # the further out, the more it stirs
				var out := (m.v[z] - o).dot(way) / 2.5
				m.c[z] = Color(ink.x, ink.y, ink.z, (Kit.HANG + clampi(roundi(out * 3.0), 0, 3)) / 255.0)
	sol.box(c.x - 0.08, c.y, c.z - 0.08, c.x + 0.08, c.y + 7.4, c.z + 0.08, "metal")
	take(x, y, 0.4)


func _padlight(x: float, y: float) -> void:                           # a lamp in the ground, green
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c - Vector3(0, 0.05, 0), c + Vector3(0, 0.035, 0), 0.17, 0.15, 12, Gates.STEEL, false, true)
	m.dome(c + Vector3(0, 0.03, 0), Vector3(0.10, 0.06, 0.10), 10, 4, Gates.GREEN, 0.0)


func _block(x: float, y: float, yaw: float) -> void:                 # a big concrete block, 2.4 m long: cover
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -1.2, -0.1, -0.45, 1.2, 1.05, 0.45, Black.CAST, 1)
	_b(m, xf, -1.21, 0.62, -0.46, 1.21, 0.90, 0.46, Black.HAZARD, 3)
	for s: float in [-0.7, 0.7]:
		m.tube(xf * Vector3(s, 1.05, -0.12), xf * Vector3(s, 1.05, 0.12), 0.07, 0.07, 8, Gates.RUSTY, true, true)
	_s(xf, yaw, -1.2, -0.1, -0.45, 1.2, 1.06, 0.45, "concrete")
	cover_boxes.append([xf.origin, Vector3(2.4, 1.05, 0.9), yaw, place])
	take(x, y, 1.3)


func _missiles(x: float, y: float, yaw: float) -> void:              # four rockets on a trailer, tied down
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	_b(m, xf, -1.1, 0.55, -2.6, 1.1, 0.75, 2.6, Gates.PLATE_DARK)
	Vehicles._wheels(m, xf, 0.40, 0.92, 0.26, [-1.5, 1.5])
	for q in 4:
		var px := -0.6 + (q % 2) * 1.2
		var py := 1.02 + (q / 2) * 0.62
		m.tube(xf * Vector3(px, py, 2.3), xf * Vector3(px, py, -1.7), 0.25, 0.25, 14, Kit.C(Kit.PLAIN, 0.36, 0.38, 0.36), true, false)
		m.tube(xf * Vector3(px, py, -1.7), xf * Vector3(px, py, -2.6), 0.25, 0.02, 14, Kit.C(Kit.PLAIN, 0.60, 0.58, 0.52), false, false)
		m.tube(xf * Vector3(px, py, -1.35), xf * Vector3(px, py, -1.25), 0.256, 0.256, 14, Black.HAZARD, false, false)
		for e in 4:
			var bs := Basis(Vector3(0, 0, 1), e * PI * 0.5 + PI * 0.25)
			m.obox(xf * Transform3D(bs, Vector3(px, py, 2.0) + bs.y * 0.32), Vector3(0.03, 0.22, 0.5), Gates.PLATE_DARK, 0)
	for z: float in [-1.0, 1.2]:
		_b(m, xf, -1.12, 0.75, z - 0.04, 1.12, 2.0, z + 0.04, Color(0.45, 0.33, 0.08, 12 / 255.0), 1)
	_s(xf, yaw, -1.1, 0.0, -2.6, 1.1, 1.95, 2.6, "metal")
	cover_boxes.append([xf.origin, Vector3(2.2, 1.95, 5.2), yaw, place])
	for q in 3:
		var p := xf * Vector3(0, 0, -1.8 + q * 1.8)
		take(g.px(p.x), g.py(p.z), 1.4)


func _scope(x: float, y: float, yaw: float) -> void:                 # a big pair of glasses on a post, to look out to sea with
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	m.tube(xf * Vector3(0, -0.1, 0), xf * Vector3(0, 1.25, 0), 0.08, 0.06, 8, Gates.STEEL, false, true)
	for s: float in [-0.13, 0.13]:
		m.tube(xf * Vector3(s, 1.38, 0.32), xf * Vector3(s, 1.42, -0.42), 0.07, 0.11, 12, Gates.PLATE_DARK, true, true)
	_s(xf, yaw, -0.15, 0.0, -0.2, 0.15, 1.45, 0.2, "metal")
	take(x, y, 0.4)


func _vent(x: float, y: float) -> void:                              # a crack in the ground with a grating over it: steam (plan "steam")
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.box(c.x - 0.8, c.y - 0.05, c.z - 0.8, c.x + 0.8, c.y + 0.03, c.z + 0.8, Gates.BLACK, 1)
	for q in 9:
		m.box(c.x - 0.78 + q * 0.19, c.y + 0.03, c.z - 0.8, c.x - 0.72 + q * 0.19, c.y + 0.055, c.z + 0.8, Gates.STEEL, 1)


func _cable_drum(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for s: float in [-0.55, 0.55]:
		m.tube(xf * Vector3(s - 0.05, 0.85, 0), xf * Vector3(s + 0.05, 0.85, 0), 0.85, 0.85, 20, Rooms.OAK, true, true)
	m.tube(xf * Vector3(-0.5, 0.85, 0), xf * Vector3(0.5, 0.85, 0), 0.60, 0.60, 18, Gates.BLACK, false, false)
	_s(xf, yaw, -0.62, 0.0, -0.75, 0.62, 1.65, 0.75, "wood")
	cover_boxes.append([xf.origin, Vector3(1.24, 1.65, 1.5), yaw, place])
	take(x, y, 1.1)


# ================================================================ black rock
## A lump of lava: rough, black, with holes in it.
func _lump(x: float, y: float, h: float, s: float, stop: bool) -> void:
	var m := geo(x, y)
	var o := W(x, y, h)
	var sd := rng.randf() * 100.0
	var sc := Vector3(rng.randf_range(0.8, 1.3), rng.randf_range(0.6, 1.0), rng.randf_range(0.8, 1.3)) * s * 0.60
	var base := m.v.size()
	var sides := 9
	var rings := 5
	for k in rings + 1:
		var la := lerpf(-1.1, PI * 0.5, float(k) / rings)
		for q in sides + 1:
			var a := float(q % sides) / sides * TAU
			var d := Vector3(cos(la) * cos(a), sin(la), cos(la) * sin(a))
			var r := 1.0 + 0.26 * sin(d.x * 3.7 + sd) * cos(d.z * 3.1 + sd * 1.3) + 0.15 * sin(d.y * 6.1 + sd * 0.7 + d.x * 5.0)
			m.v.append(o + d * r * sc)
			m.n.append((d / sc).normalized().lerp(Vector3(sin(sd + q * 2.0), cos(sd + k * 3.0), sin(sd * 2.0 + q + k)), 0.22).normalized())
			m.c.append(Black.ROCK)
			m.t.append(m.day)
	for k in rings:
		for q in sides:
			var a := base + k * (sides + 1) + q
			var b := a + sides + 1
			m.i.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1]))
	if stop:
		sol.cbox(o + Vector3(0, sc.y * 0.1, 0), Vector3(sc.x * 1.5, sc.y * 1.7, sc.z * 1.5), 0.0, "stone")
		if s >= 1.5:
			cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(sc.x * 1.6, h - g.ground(x, y) + sc.y * 0.9, sc.z * 1.6), 0.0, place])


## Six-sided columns standing together like organ pipes, lower towards the outside.
func _pipes_of_rock(x: float, y: float, r: float, h: float, stop: bool, near: bool = false) -> void:
	var m := geo(x, y, near)
	var a := 0.46                                                    # how big one of them is
	var n := ceili(r / (a * 1.5)) + 1
	var tilt := Vector3(rng.randf_range(-0.07, 0.07), 1.0, rng.randf_range(-0.07, 0.07))
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var px := i * a * 1.5
			var py := (j + (0.5 if posmod(i, 2) == 1 else 0.0)) * a * sqrt(3.0)
			var d := Vector2(px, py).length() / r
			if d > 1.0:
				continue
			var hh := h * (1.0 - 0.72 * d * d) * rng.randf_range(0.78, 1.06)
			if hh < 0.25:
				continue
			var gx := x + px
			var gy := y + py
			var foot := g.ground(gx, gy) - 0.4
			var c := W(gx, gy, foot)
			var top := c + tilt * (hh + 0.4)
			var g_ := rng.randf_range(0.78, 1.22)
			var col := Color(0.50 * g_, 0.50 * g_, 0.50 * g_, 44 / 255.0)
			var last := Vector3(a, 0, 0)
			for q in range(1, 7):
				var an := q * PI / 3.0
				var now := Vector3(cos(an) * a, 0, sin(an) * a)
				var out := (last + now) * 0.5
				if d > 0.45 or q % 2 == 0:
					m.face(top + last * 0.99, top + now * 0.99, c + now, c + last, col, out)
				m.tri(top + last * 0.99, top + now * 0.99, top, Vector3.UP, col)
				last = now
	if stop:
		var c := W(x, y, g.ground(x, y))
		sol.cbox(c + Vector3(0, h * 0.42, 0), Vector3(r * 1.62, h * 0.84 + 0.4, r * 1.62), 0.0, "stone")
		sol.cbox(c + Vector3(0, h * 0.42, 0), Vector3(r * 1.62, h * 0.84 + 0.4, r * 1.62), PI * 0.25, "stone")
		cover_boxes.append([c, Vector3(r * 1.7, h * 0.84, r * 1.7), 0.0, place])
		take(x, y, r)


func _basalt() -> void:
	for e: Array in plan.get("rocks", []):
		place = g.place_at(float(e[0]), float(e[1]))
		_pipes_of_rock(float(e[0]), float(e[1]), float(e[2]), float(e[3]), true)


## Where nobody goes: columns along the cliffs, lumps of lava on the slopes between the roads.
func _far_rocks() -> void:
	for e: Array in plan.get("cliff_rocks", []):                       # [x, y, r, h]
		_pipes_of_rock(float(e[0]), float(e[1]), float(e[2]), float(e[3]), false)
	var got := 0
	var tries := 0
	while got < 190 and tries < 2600:
		tries += 1
		var x := rng.randf_range(4.0, 318.0)
		var y := rng.randf_range(100.0, 296.0)
		var h := g.ground(x, y)
		if h < 2.0 or int(g.call("_under", x, y)) >= 0:
			continue
		if not (g.call("nearest_road", Vector2(x, y), 6.6) as Array).is_empty():
			continue
		var by_road := not (g.call("nearest_road", Vector2(x, y), 11.0) as Array).is_empty()
		var s := rng.randf_range(0.7, 1.5) if by_road else rng.randf_range(1.0, 3.6)
		_lump(x, y, h + s * 0.12, s, false)
		got += 1


# ================================================================ boats on the beach
func _beach_boats() -> void:
	for e: Array in plan.get("beached", []):                            # [kind, x, y, degrees]
		var x := float(e[1])
		var y := float(e[2])
		var yaw := deg_to_rad(float(e[3]))
		var h := maxf(g.ground(x, y), -0.3)
		place = g.place_at(x, y)
		for b: Array in Boats.draw(geo(x, y), str(e[0]), Transform3D(Basis(Vector3.UP, yaw), W(x, y, h)), rng):
			var c: Vector3 = b[0]
			sol.cbox(Transform3D(Basis(Vector3.UP, yaw), W(x, y, h)) * c, b[1], yaw, "wood")
			cover_boxes.append([Transform3D(Basis(Vector3.UP, yaw), W(x, y, h)) * Vector3(c.x, 0, c.z), Vector3((b[1] as Vector3).x, minf((b[1] as Vector3).y, 1.5), (b[1] as Vector3).z), yaw, place])
		for q in 5:
			var p := Transform3D(Basis(Vector3.UP, yaw), W(x, y, h)) * Vector3(0, 0, -3.0 + q * 1.5)
			take(g.px(p.x), g.py(p.z), 1.4)


# ================================================================ edges
func edges() -> void:
	super.edges()
	for e: Array in plan.get("rims", []):                               # [x0, y0, x1, y1, h]: from the ground there up: you can't fall off
		edge(float(e[0]), float(e[1]), float(e[2]), float(e[3]), float(e[4]) - 0.3, float(e[4]) + 3.6)
