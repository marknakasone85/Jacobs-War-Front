extends "res://scripts/line/place_jungle_props.gd"
## What stands about in the river town of level 10: porches and jetties, the market hall and its stalls under umbrellas, Lotus's
## stable, the school's playground, boats, lamps that are on, washing nobody took in, the walls and stairs at both ends of the
## bridge, palms, bamboo and banana plants. The bridge itself is made here too (place_bridge_span.gd), as pieces: `span.pieces`.
##   plan "market": [x, y, w, d]                 a big tin roof on posts; "stalls": [[kind, x, y, degrees], ...] stand under it or anywhere
##                                               (kinds: fruit fish cloth pots rice noodles flowers)
##   plan "stable": [x, y, w, d]                 open to the west, 4 m wide and 3.9 m high
##   plan "ledge_walls": [[x0, y0, x1, y1, low, high], ...]    walls of big stones
##   plan "hand_rails": [[x0, y0, x1, y1, "low"?], ...]        wooden rails along an edge
##   plan "flights": [[x0, y0, h0, x1, y1, h1, width], ...]    wooden stairs from up here to down there
##   plan "river_boats": [[x, y, degrees, kind, rope x, rope y], ...]  (long, sampan, raft)
##   plan "street_lamps": [[x, y], ...], "wires": [[x0, y0, h0, x1, y1, h1, what], ...]  what: lamps, flags, washing
##   plan "umbrellas": [[x, y], ...], "fences": [[[x, y], ...], ...]  low bamboo fences round gardens
##   plan "things": the jungle's kinds, and: jar swing slide seesaw goal bicycle bananas_pile haystack scarecrow logs ricecart netcatch
##   plan "mown": [[x, y, r], ...]               nothing grows there but the lawn
##   plan "wood": {"tall", "thin", "acai", "banana", "bamboo", "coco"}   how many grow by themselves; "trees": [[kind, x, y], ...]
## `drips` = more edges where rain runs off (place_bridge.gd), `floaters` = boats that move: {geo, at, yaw, kind}

const Span := preload("res://scripts/line/place_bridge_span.gd")
const BHouse := preload("res://scripts/line/place_bridge_house.gd")
const Green := preload("res://scripts/line/place_bridge_plants.gd")
const TIN_RUST := Color(0.40, 0.21, 0.14, 7 / 255.0)
const TIN_GREEN := Color(0.24, 0.35, 0.29, 7 / 255.0)
const DYES := BHouse.DYES

var span := Span.new()
var drips: Array = []
var floaters: Array = []
var lamps_out: Array = []                  # [position, energy, reach]


func parts() -> Array:
	return [_prepare, _keepouts, _bridge, _paving, _decks, _stairs, _ledges, sandbag_walls, _market, _stalls, _stable, _pavilion, _street_lamps, things, _boats, _wires, _umbrellas_out, _fences, _lotus_ponds, _trees, edges]


## The houses' porches count as decks and stairs of the plan.
func _prepare() -> void:
	plan = plan.duplicate()
	plan["decks"] = g.decks
	plan["stairs"] = g.stairs


func _keepouts() -> void:
	for t: Dictionary in g.roads:
		var pts: PackedVector2Array = t["pts"]
		var narrow := float(t["w"]) < 4.0
		for k in range(1, pts.size()):
			var a := pts[k - 1]
			var b := pts[k]
			for q in int(a.distance_to(b) / 1.5) + 1:
				var c := a.lerp(b, q * 1.5 / a.distance_to(b))
				if c.x > -30.0 and c.y > -30.0 and c.x < 290.0 and c.y < 230.0:
					take(c.x, c.y, 0.3 if narrow else 1.8)
	for e: Array in plan.get("builds", []):                          # where you may build something: nothing else stands there
		take(e[0], e[1], 1.6)
		keep_soft.append([e[0], e[1], 2.4])
	for e: Array in plan.get("clear_for", []):                       # [x, y, r]
		take(e[0], e[1], e[2])
	for e: Array in [plan.get("market", [0, 0, 0, 0]), plan.get("stable", [0, 0, 0, 0])]:      # nothing grows under these roofs
		var u := 0.5
		while u < float(e[2]):
			var v := 0.5
			while v < float(e[3]):
				keep_soft.append([float(e[0]) + u, float(e[1]) + v, 1.1])
				v += 1.4
			u += 1.4
	for e: Array in plan.get("mown", []):                            # [x, y, r]: nothing between you and the view
		keep_soft.append(e)
	for d: Array in plan["decks"]:
		for q in 4:
			take(float(d[0]) + float(d[2]) * (q % 2 + 0.5) * 0.5, float(d[1]) + float(d[3]) * (q / 2 + 0.5) * 0.5, minf(float(d[2]), float(d[3])) * 0.3)


func _bridge() -> void:
	span.make(self)


## The squares at both ends: old red bricks in the mud, a kerb round them (3 cm high: nothing to trip over).
func _paving() -> void:
	for e: Array in plan.get("paved", []):
		var x := float(e[0])
		var y := float(e[1])
		var w := float(e[2])
		var d := float(e[3])
		var nx := maxi(1, roundi(w / 3.0))
		var ny := maxi(1, roundi(d / 3.0))
		for i in nx:
			for j in ny:
				var xa := x + w * i / nx
				var xb := x + w * (i + 1) / nx
				var ya := y + d * j / ny
				var yb := y + d * (j + 1) / ny
				if (i in [0, nx - 1] or j in [0, ny - 1]) and vis.randf() < 0.22:      # here and there the mud has won
					continue
				var k := vis.randf_range(0.90, 1.08)
				geo(xa, ya).face(W(xa, yb, g.ground(xa, yb) + 0.03), W(xb, yb, g.ground(xb, yb) + 0.03), W(xb, ya, g.ground(xb, ya) + 0.03), W(xa, ya, g.ground(xa, ya) + 0.03), Kit.C(Kit.SETTS, 0.46 * k, 0.315 * k, 0.245 * k), Vector3.UP)


# ================================================================ at both ends of the bridge
func _ledges() -> void:
	for e: Array in plan.get("ledge_walls", []):
		var xa := float(e[0])
		var ya := float(e[1])
		var xb := float(e[2])
		var yb := float(e[3])
		bx(xa, ya, e[4], xb, yb, e[5], Span.STONE, "stone", 1)
		bx(xa - 0.10, ya - 0.10, float(e[5]) - 0.22, xb + 0.10, yb + 0.10, float(e[5]) + 0.02, shade(Span.STONE, 1.12), "", 0)
	for e: Array in plan.get("flights", []):
		var a := W(e[0], e[1], e[2])
		var b := W(e[3], e[4], e[5])
		_flight(a, b, e[6])
		for q in 5:
			var c := a.lerp(b, q / 4.0)
			take(g.px(c.x), g.py(c.z), float(e[6]) * 0.5)
	for e: Array in plan.get("hand_rails", []):                     # [x0, y0, x1, y1]: a wooden rail along an edge
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[2], e[3])
		var n := maxi(1, roundi(a.distance_to(b) / 3.4))
		for q in n:
			var p := a.lerp(b, float(q) / n)
			var s := a.lerp(b, float(q + 1) / n)
			if e.size() > 4:                                         # "low": a log at knee height, so nothing is between you and the view (you still can't fall)
				var pa := W(p.x, p.y, g.nature(p.x, p.y))
				var pb := W(s.x, s.y, g.nature(s.x, s.y))
				for v: Vector3 in [pa, pb]:
					_geo_at(v).tube(v - Vector3(0, 0.3, 0), v + Vector3(0, 0.52, 0), 0.11, 0.10, 8, shade(POST, 0.85), false, true)
				_geo_at(pa).tube(pa + Vector3(0, 0.42, 0), pb + Vector3(0, 0.42, 0), 0.10, 0.09, 8, shade(BARK, 1.25), true, true)
				_fence(pa, pb, 1.3)
				continue
			_rail(W(p.x, p.y, g.nature(p.x, p.y)), W(s.x, s.y, g.nature(s.x, s.y)), false)      # (not ground(): some of them pass under the bridge)


## (the jungle keeps its ladders' feet clear by asking the ground: here a flight may end on a jetty)
func _post_free(px: float, py: float) -> bool:
	for e: Array in plan.get("flights", []):
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[3], e[4])
		if Geometry2D.get_closest_point_to_segment(Vector2(px, py), a, b).distance_to(Vector2(px, py)) < float(e[6]) * 0.5 + 0.25:
			return false
	return super._post_free(px, py)


# ================================================================ the market
## Tin in waves from the ridge down to one side. a-b = along the edge, c-d = along the ridge.
func _tin(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, fall: bool) -> void:
	var ln := a.distance_to(b)
	var n := maxi(4, roundi(ln / 0.16))
	var up := Vector3(0, 0.05, 0)
	for q in n:
		var t0 := float(q) / n
		var t1 := float(q + 1) / n
		var u0 := up if q % 2 else Vector3.ZERO
		var u1 := Vector3.ZERO if q % 2 else up
		var p0 := a.lerp(b, t0) + u0
		var k := fposmod(sin(floorf(ln * t0 / 0.9) * 12.9 + a.x * 7.1) * 43758.5, 1.0)
		_geo_at(p0).face(p0, a.lerp(b, t1) + u1, d.lerp(c, t1) + u1, d.lerp(c, t0) + u0, shade(col, 0.80 + 0.34 * k), Vector3.UP)
	var m := _geo_at((a + b) * 0.5)
	m.day = Vector2(0.50, 0.0)
	m.face(a, b, c, d, Kit.C(Kit.BOARDS, 0.40, 0.31, 0.22), Vector3.DOWN)
	m.day = Vector2(1.0, 0.0)
	sol.hull(PackedVector3Array([a, b, c, d, a + up * 2.0, b + up * 2.0, c + up * 2.0, d + up * 2.0]), "metal")
	if fall:
		var lo: float = minf(g.ground(g.px(a.x), g.py(a.z)), g.ground(g.px(b.x), g.py(b.z)))
		drips.append([a - Vector3(0, 0.02, 0), b - Vector3(0, 0.02, 0), a.y - lo])


func _market() -> void:
	if not plan.has("market"):
		return
	var e: Array = plan["market"]
	var x := float(e[0])
	var y := float(e[1])
	var w := float(e[2])
	var d := float(e[3])
	var h: float = g.nature(x + w * 0.5, y + d * 0.5)
	place = "the market"
	var nx := maxi(2, roundi(w / 4.6))
	for half in 2:                                                  # two roofs side by side, a gutter between them
		var ya := y + d * 0.5 * half
		var yb := ya + d * 0.5
		var ym := (ya + yb) * 0.5
		var eave := h + 3.15
		var top := h + 4.75
		var col := TIN_RUST if half == 0 else TIN_GREEN
		_tin(W(x - 0.8, ya - (0.7 if half == 0 else 0.0), eave - (0.2 if half == 0 else 0.0)), W(x + w + 0.8, ya - (0.7 if half == 0 else 0.0), eave - (0.2 if half == 0 else 0.0)), W(x + w + 0.8, ym, top), W(x - 0.8, ym, top), col, half == 0)
		_tin(W(x - 0.8, yb + (0.7 if half == 1 else 0.0), eave - (0.2 if half == 1 else 0.0)), W(x + w + 0.8, yb + (0.7 if half == 1 else 0.0), eave - (0.2 if half == 1 else 0.0)), W(x + w + 0.8, ym, top), W(x - 0.8, ym, top), col, half == 1)
		for k in nx + 1:
			var px := x + w * k / nx
			for py: float in ([ya + 0.1, yb] if half == 0 else [yb - 0.1]):
				var m := geo(px, py)
				bx(px - 0.14, py - 0.14, h - 0.3, px + 0.14, py + 0.14, eave + 0.05, shade(Span.TEAK, 1.0), "wood", 1)
				bx(px - 0.24, py - 0.24, h - 0.3, px + 0.24, py + 0.24, h + 0.35, Span.STONE, "stone", 1)
				take(px, py, 0.25)
				for s: float in [-1.0, 1.0]:
					m.tube(W(px, py, eave - 0.8), W(px + s * 0.8, py, eave), 0.05, 0.05, 5, shade(Span.TEAK, 0.85), false, false)
			for s: float in [0.0, 1.0]:                              # rafters
				geo(px, ym).tube(W(px, lerpf(ya, yb, s), eave - 0.02), W(px, ym, top - 0.08), 0.07, 0.06, 5, shade(Span.TEAK, 0.8), false, false)
			bx(px - 0.07, ya, eave - 0.10, px + 0.07, yb, eave + 0.06, shade(Span.TEAK, 0.85), "", 0)
		for s in 2:                                                 # the open ends: a triangle of boards with a painted sun or a fish
			var gx := x - 0.55 if s == 0 else x + w + 0.55
			var out := Vector3(-1.0 if s == 0 else 1.0, 0, 0)
			for o: float in [1.0, -1.0]:
				geo(gx, ym).tri(W(gx, ya + 0.5, eave + 0.12), W(gx, yb - 0.5, eave + 0.12), W(gx, ym, top - 0.15), out * o, shade(Span.TEAK, 0.95))
		for k in nx:                                                # lamps down both aisles
			var c := W(x + w * (k + 0.5) / nx, ym, eave - 0.05)
			BHouse._paper_lamp(_geo_at(c), c, 0.35, 0.20, BHouse.PAPER[(k + half) % 4])
			if k % 2 == half:
				lamps_out.append([c - Vector3(0, 0.55, 0), 1.0, 8.5])
	for k in nx * 2:                                                # a spout at every second post
		if k % 2 == 0:
			var c := W(x + w * k / (nx * 2), y - 0.75, h + 2.85)
			drips.append([c - Vector3(0.09, 0, 0.02), c + Vector3(0.09, 0, -0.02), 2.8])
			drips.append([c - Vector3(0.02, 0, 0.09), c + Vector3(0.02, 0, 0.09), 2.8])


func _stalls() -> void:
	for e: Array in plan.get("stalls", []):
		place = g.place_at(e[1], e[2])
		var from := mark()
		_stall(str(e[0]), e[1], e[2], deg_to_rad(float(e[3])) if e.size() > 3 else 0.0)
		breakable(from, "stall")


## A table full of what's for sale. People stopped in the middle of it: the scales still swing.
func _stall(what: String, x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.55):
		push_warning("no room for the %s stall at %.1f, %.1f" % [what, x, y])
		return
	take(x, y, 1.25)
	keep_soft.append([x, y, 1.6])
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var n := geo(x, y, true)
	var c0: Color = DYES[int(absf(x * 3.0 + y)) % 7]
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.76, 0)), Vector3(2.4, 0.06, 1.05), BOARD, 0)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.40, 0)), Vector3(2.28, 0.68, 0.92), Kit.CK(Kit.PAINT, c0 * 0.8), 3)
	match what:
		"fruit", "flowers":
			for q in 8:
				var o := xf * Vector3(-0.9 + (q % 4) * 0.6, 0.79, -0.25 + (q / 4) * 0.5)
				if what == "fruit":
					_basket(m if q % 3 == 0 else n, o, 0.19, q)
				else:
					n.tube(o, o + Vector3(0, 0.26, 0), 0.12, 0.16, 9, JHouse.CLAY, false, true)
					for k in 26:
						House.leaf(n, vis, o + Vector3(vis.randf_range(-0.16, 0.16), 0.26 + vis.randf() * 0.34, vis.randf_range(-0.16, 0.16)), vis.randf_range(0.04, 0.09), DYES[[0, 1, 3, 5][q % 4]] if k % 2 else Color(0.20, 0.42, 0.10))
		"fish":
			for q in 3:
				m.obox(xf * Transform3D(Basis(), Vector3(-0.76 + q * 0.76, 0.83, 0)), Vector3(0.68, 0.10, 0.86), Kit.C(Kit.PLAIN, 0.72, 0.80, 0.84), 0)
				for k in 6:
					var o := xf * Vector3(-0.94 + q * 0.76 + (k % 3) * 0.18, 0.90, -0.2 + (k / 3) * 0.42)
					n.dome(o, Vector3(0.055, 0.035, 0.17), 7, 4, Kit.C(Kit.METAL, 0.50, 0.54, 0.56) if k % 2 else Kit.C(Kit.PLAIN, 0.66, 0.36, 0.26), -0.6)
		"cloth":
			for q in 10:
				m.obox(xf * Transform3D(Basis(), Vector3(-0.96 + (q % 5) * 0.48, 0.83 + (q % 3) * 0.05, -0.24 + (q / 5) * 0.48)), Vector3(0.42, 0.10 + (q % 3) * 0.10, 0.40), Kit.CK(Kit.CLOTH, DYES[(q * 3 + int(x)) % 7]), 1)
		"pots":
			for q in 7:
				var o := xf * Vector3(-0.96 + q * 0.32, 0.79, -0.16 + (q % 2) * 0.36)
				var s := vis.randf_range(0.75, 1.1)
				m.tube(o, o + Vector3(0, 0.16 * s, 0), 0.08 * s, 0.14 * s, 10, JHouse.CLAY, false, false)
				m.tube(o + Vector3(0, 0.16 * s, 0), o + Vector3(0, 0.30 * s, 0), 0.14 * s, 0.07 * s, 10, shade(JHouse.CLAY, 1.12), false, true)
		"rice":
			for q in 4:
				var o := xf * Vector3(-0.84 + q * 0.56, 0.79, 0.0)
				m.tube(o, o + Vector3(0, 0.24, 0), 0.20, 0.25, 11, STRAW_, false, false)
				m.dome(o + Vector3(0, 0.22, 0), Vector3(0.23, 0.12, 0.23), 11, 3, [Kit.C(Kit.PLAIN, 0.90, 0.86, 0.72), Kit.C(Kit.PLAIN, 0.42, 0.20, 0.14), Kit.C(Kit.PLAIN, 0.86, 0.74, 0.46), Kit.C(Kit.PLAIN, 0.22, 0.14, 0.12)][q])
		"noodles":
			for q in 2:
				var o := xf * Vector3(-0.7 + q * 0.75, 0.79, 0.05)
				m.tube(o, o + Vector3(0, 0.34, 0), 0.24, 0.27, 12, Kit.C(Kit.METAL, 0.50, 0.50, 0.48), false, false)
				m.tube(o + Vector3(0, 0.30, 0), o + Vector3(0, 0.31, 0), 0.26, 0.26, 12, Kit.C(Kit.PLAIN, 0.62, 0.45, 0.22), false, true)
			for q in 6:
				var o := xf * Vector3(0.55 + (q % 3) * 0.2, 0.79 + (q / 3) * 0.05, 0.2)
				n.tube(o, o + Vector3(0, 0.05, 0), 0.05, 0.085, 9, Kit.CK(Kit.PLAIN, DYES[(q * 2 + 5) % 7]), false, true)
	sol.cbox(xf * Vector3(0, 0.44, 0), Vector3(2.4, 0.88, 1.05), yaw, "wood")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(2.4, 0.90, 1.05), yaw, place])
	if place != "the market":                                       # out in the rain: it has a cloth over it
		var c1: Color = [DYES[0], DYES[2], DYES[4], DYES[1]][int(absf(x + y)) % 4]
		var pts := []
		for e: Vector2 in [Vector2(-1.5, -1.0), Vector2(1.5, -1.0), Vector2(1.5, 1.0), Vector2(-1.5, 1.0)]:
			var top := 2.10 if e.y < 0.0 else 2.50
			m.tube(xf * Vector3(e.x * 0.82, 0, e.y * 0.82), xf * Vector3(e.x * 0.82, top + 0.02, e.y * 0.82), 0.035, 0.03, 6, POST, false, true)
			pts.append(xf * Vector3(e.x, top, e.y))
		var nq := 5
		for q in nq:                                                # it sags between its poles
			for o: float in [1.0, -1.0]:
				var t0 := float(q) / nq
				var t1 := float(q + 1) / nq
				var s0 := Vector3(0, -0.16 * 4.0 * t0 * (1.0 - t0), 0)
				var s1 := Vector3(0, -0.16 * 4.0 * t1 * (1.0 - t1), 0)
				if o < 0.0:
					m.day = Vector2(0.6, 0.0)
				m.face((pts[0] as Vector3).lerp(pts[1], t0) + s0, (pts[0] as Vector3).lerp(pts[1], t1) + s1, (pts[3] as Vector3).lerp(pts[2], t1) + s1, (pts[3] as Vector3).lerp(pts[2], t0) + s0, Kit.CK(Kit.STRIPES, c1), Vector3.UP * o)
				m.day = Vector2(1.0, 0.0)
		drips.append([pts[0], pts[1], 2.05])
		BHouse._paper_lamp(m, xf * Vector3(0.9, 2.25, 0), 0.08, 0.14, BHouse.PAPER[int(absf(x)) % 4])


# ================================================================ Lotus lives here
func _stable() -> void:
	var e: Array = plan["stable"]
	var x := float(e[0])
	var y := float(e[1])
	var w := float(e[2])
	var d := float(e[3])
	var h: float = g.nature(x + w * 0.5, y + d * 0.5)
	place = "the stable"
	var wood := shade(Span.TEAK, 1.05)
	var eave := h + 3.95
	var top := h + 5.9
	# three walls of boards with gaps between them, the west side open
	for s: Array in [[x, y, x + w, y], [x, y + d, x + w, y + d], [x + w, y, x + w, y + d]]:
		var a := Vector2(s[0], s[1])
		var b := Vector2(s[2], s[3])
		var east := absf(b.x - a.x) > 0.1
		for q in 11:
			var hh := h + 0.10 + q * 0.27
			var c := shade(Span.TEAK_L, vis.randf_range(0.74, 1.05))
			if east:
				bx(a.x, a.y - 0.05, hh, b.x, a.y + 0.05, hh + 0.23, c)
			else:
				bx(a.x - 0.05, a.y, hh, a.x + 0.05, b.y, hh + 0.23, c)
		if east:
			solid(a.x, a.y - 0.09, h - 0.2, b.x, a.y + 0.09, h + 3.1, "wood")
		else:
			solid(a.x - 0.09, a.y, h - 0.2, a.x + 0.09, b.y, h + 3.1, "wood")
	for q in 3:
		for s: float in [y, y + d]:
			var px := x + w * q / 2.0
			bx(px - 0.16, s - 0.16, h - 0.4, px + 0.16, s + 0.16, eave + 0.05, wood, "wood", 1)
			take(px, s, 0.2)
	bx(x + w - 0.16, y + d * 0.5 - 0.16, h - 0.4, x + w + 0.16, y + d * 0.5 + 0.16, eave, wood, "wood", 1)
	for s: float in [y, y + d]:
		bx(x - 0.3, s - 0.12, eave - 0.14, x + w + 0.3, s + 0.12, eave + 0.12, shade(wood, 0.85))
	for q in 3:
		bx(x + w * q / 2.0 - 0.10, y, eave - 0.10, x + w * q / 2.0 + 0.10, y + d, eave + 0.10, shade(wood, 0.85))
	var ym := y + d * 0.5
	_tin(W(x - 1.0, y - 0.8, eave - 0.25), W(x + w + 0.5, y - 0.8, eave - 0.25), W(x + w + 0.5, ym, top), W(x - 1.0, ym, top), TIN_RUST, true)
	_tin(W(x - 1.0, y + d + 0.8, eave - 0.25), W(x + w + 0.5, y + d + 0.8, eave - 0.25), W(x + w + 0.5, ym, top), W(x - 1.0, ym, top), TIN_RUST, true)
	var gx := x - 0.6                                                # over the way in: boards, and her name
	for o: float in [1.0, -1.0]:
		geo(gx, ym).tri(W(gx, y + 0.3, eave + 0.15), W(gx, y + d - 0.3, eave + 0.15), W(gx, ym, top - 0.2), Vector3(-o, 0, 0), shade(Span.TEAK, 1.1))
	bx(gx - 0.10, ym - 1.35, eave + 0.32, gx - 0.02, ym + 1.35, eave + 0.94, Kit.CK(Kit.PAINT, DYES[2]))
	labels.append(["LOTUS", W(gx - 0.125, ym, eave + 0.63), Vector3(-1, 0, 0), 0.56, Color(1.0, 0.92, 0.70)])
	# hay, sugar cane, water, a very big brush, and a ball
	for q in 5:
		var o := W(x + w - 1.1 - (q % 2) * 0.2, y + 1.2 + q * 0.75, h)
		geo(x, y).dome(o, Vector3(0.85, 0.75 + 0.2 * sin(q * 2.0), 0.7), 10, 4, Kit.C(Kit.BURLAP, 0.66, 0.54, 0.26))
	solid(x + w - 1.9, y + 0.7, h, x + w - 0.3, y + 4.6, h + 0.7, "sand")
	cover(x + w - 1.1, y + 2.6, h, Vector3(1.6, 0.75, 3.9), 0.0)
	var t := W(x + 2.2, y + d - 0.75, h)                             # the trough
	var m := geo(x + 2.2, y + d)
	m.obox(Transform3D(Basis(), t + Vector3(0, 0.38, 0)), Vector3(2.6, 0.76, 0.95), Kit.C(Kit.MASONRY, 0.46, 0.43, 0.37), 1)
	m.obox(Transform3D(Basis(), t + Vector3(0, 0.765, 0)), Vector3(2.3, 0.01, 0.68), Kit.C(Kit.METAL, 0.10, 0.13, 0.13), 1)
	sol.cbox(t + Vector3(0, 0.38, 0), Vector3(2.6, 0.76, 0.95), 0.0, "stone")
	for q in 11:
		m.tube(t + Vector3(2.0 + (q % 4) * 0.13, 0.0, -0.1 + (q / 4) * 0.12), t + Vector3(2.2 + (q % 4) * 0.13, 2.3, 0.28 + (q / 4) * 0.05), 0.025, 0.018, 5, Kit.C(Kit.PLAIN, 0.42, 0.50, 0.20))
	m.dome(W(x + 1.0, y + 0.85, h + 0.42), Vector3(0.42, 0.42, 0.42), 14, 10, Kit.CK(Kit.STRIPES, DYES[0]), -PI * 0.5)
	sol.cbox(W(x + 1.0, y + 0.85, h + 0.4), Vector3(0.7, 0.8, 0.7), 0.0, "sand")
	var bl := W(x + 3.6, y + 0.12, h + 1.62)                         # her red blanket, over a pole
	m.tube(bl + Vector3(-1.1, 0.02, 0.1), bl + Vector3(1.1, 0.02, 0.1), 0.05, 0.05, 6, POST, true, true)
	m.hanging(bl + Vector3(-0.95, 0.05, 0.16), bl + Vector3(0.95, 0.05, 0.16), Vector3(0, -1.1, 0), Kit.CK(Kit.CLOTH, Color(0.72, 0.14, 0.12)), 4)
	for s: float in [-0.55, 0.55]:
		var c := W(x - 0.35, ym + s * d * 0.75, eave - 0.2)
		BHouse._paper_lamp(m, c, 0.12, 0.24, BHouse.PAPER[0])
	lamps_out.append([W(x + 1.6, ym, h + 3.3), 1.25, 10.0])


# ================================================================ the shelter on the hill
func _pavilion() -> void:
	for e: Array in plan.get("shelters", []):                       # [x, y, size]
		var x := float(e[0])
		var y := float(e[1])
		var s := float(e[2]) * 0.5
		var h: float = g.nature(x, y)
		place = g.place_at(x, y)
		for i: float in [-1.0, 1.0]:
			for j: float in [-1.0, 1.0]:
				bx(x + i * s - 0.09, y + j * s - 0.09, h - 0.3, x + i * s + 0.09, y + j * s + 0.09, h + 2.75, shade(Span.TEAK, 1.0), "wood", 1)
				take(x + i * s, y + j * s, 0.15)
		var o := 0.75
		for q in 4:                                                 # four sides of palm leaves
			var a := Basis(Vector3.UP, q * PI * 0.5)
			var c := W(x, y, h)
			var p0 := c + a * Vector3(-s - o, 2.42, s + o)
			var p1 := c + a * Vector3(s + o, 2.42, s + o)
			var t := c + Vector3(0, 4.3, 0)
			for r in 4:
				var k0 := r / 4.0
				var k1 := minf(1.0, (r + 1.25) / 4.0)
				var lift := Vector3(0, 0.05 * (3 - r), 0)
				var nn := 9 - r * 2
				for z in nn:
					var u0 := float(z) / nn
					var u1 := float(z + 1) / nn
					var lo0 := p0.lerp(t, k0).lerp(p1.lerp(t, k0), u0)
					var lo1 := p0.lerp(t, k0).lerp(p1.lerp(t, k0), u1)
					var hi0 := p0.lerp(t, k1).lerp(p1.lerp(t, k1), u0)
					var hi1 := p0.lerp(t, k1).lerp(p1.lerp(t, k1), u1)
					var col := shade(JHouse.LEAVES, vis.randf_range(0.7, 1.1))
					var sag := Vector3(0, -vis.randf_range(0.05, 0.22), 0)
					_geo_at(c).face(lo0 + lift + sag, lo1 + lift + sag, hi1 + lift, hi0 + lift, col, a * Vector3(0, 1, 1))
			var m := _geo_at(c)
			m.day = Vector2(0.5, 0.0)
			m.tri(p0, p1, t, Vector3.DOWN, Kit.C(Kit.BURLAP, 0.40, 0.33, 0.18))
			m.day = Vector2(1.0, 0.0)
			drips.append([p0, p1, 2.4])
			sol.hull(PackedVector3Array([p0, p1, t, p0 + Vector3(0, 0.1, 0), p1 + Vector3(0, 0.1, 0), t + Vector3(0, 0.1, 0)]), "grass")
			if q in [1, 3]:                                          # benches on two sides
				var b := c + a * Vector3(0, 0.42, s - 0.22)
				_geo_at(c).obox(Transform3D(a, b), Vector3(s * 1.7, 0.07, 0.42), BOARD, 0)
				for z: float in [-0.7, 0.7]:
					_geo_at(c).obox(Transform3D(a, b + a * Vector3(z * s, -0.22, 0)), Vector3(0.09, 0.40, 0.36), POST, 3)
				sol.cbox(b - Vector3(0, 0.19, 0), Vector3(s * 1.7, 0.46, 0.42), q * PI * 0.5, "wood")
		BHouse._paper_lamp(geo(x, y), W(x, y, h + 3.3), 0.5, 0.22, BHouse.PAPER[1])
		lamps_out.append([W(x, y, h + 2.4), 1.0, 7.5])


# ================================================================ lamps, wires, washing, umbrellas
func _street_lamps() -> void:
	for e: Array in plan.get("street_lamps", []):
		var x := float(e[0])
		var y := float(e[1])
		if not clear_of(x, y, 0.0):
			push_warning("no room for the lamp at %s" % str(e))
			continue
		var h: float = g.ground(x, y)
		var m := geo(x, y)
		m.tube(W(x, y, h - 0.3), W(x, y, h + 3.7), 0.085, 0.06, 7, shade(Span.TEAK, 0.95), false, true)
		var a := deg_to_rad(float(e[2]) if e.size() > 2 else 0.0)
		var d := Vector3(sin(a), 0, -cos(a))
		var t := W(x, y, h + 3.5)
		m.tube(t - Vector3(0, 0.5, 0), t + d * 0.75 + Vector3(0, 0.12, 0), 0.03, 0.03, 5, STEEL, true, true)
		m.tube(t + d * 0.70 - Vector3(0, 0.10, 0), t + d * 0.70 + Vector3(0, 0.12, 0), 0.26, 0.05, 10, Kit.C(Kit.PAINT, 0.16, 0.34, 0.32), false, true)
		m.dome(t + d * 0.70 - Vector3(0, 0.12, 0), Vector3(0.10, 0.12, 0.10), 9, 5, Kit.C(Kit.GLOW, 0.95, 0.58, 0.24), -PI * 0.5)
		solid(x - 0.09, y - 0.09, h - 0.2, x + 0.09, y + 0.09, h + 3.6, "wood")
		take(x, y, 0.1)
		lamps_out.append([t + d * 0.70 - Vector3(0, 0.35, 0), 1.5, 9.5])


func _wires() -> void:
	for e: Array in plan.get("wires", []):
		var a := W(e[0], e[1], g.ground(e[0], e[1]) + float(e[2]))
		var b := W(e[3], e[4], g.ground(e[3], e[4]) + float(e[5]))
		var what := str(e[6])
		for p: Array in [[a, e[0], e[1], e[2]], [b, e[3], e[4], e[5]]]:       # a pole, unless it's fixed to a house
			if e.size() > 7 and str(e[7]).contains("a" if p[0] == a else "b"):
				continue
			geo(p[1], p[2]).tube((p[0] as Vector3) - Vector3(0, float(p[3]) + 0.3, 0), p[0], 0.055, 0.04, 6, POST, false, true)
			solid(float(p[1]) - 0.06, float(p[2]) - 0.06, (p[0] as Vector3).y - float(p[3]) - 0.2, float(p[1]) + 0.06, float(p[2]) + 0.06, (p[0] as Vector3).y, "wood")
			take(p[1], p[2], 0.1)
		var ln := a.distance_to(b)
		var sag := ln * (0.05 if what != "washing" else 0.02)
		var n := maxi(6, roundi(ln / 0.8))
		var at_ := func(t: float) -> Vector3: return a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		for q in n:
			var p0: Vector3 = at_.call(float(q) / n)
			var p1: Vector3 = at_.call(float(q + 1) / n)
			var m := _geo_at(p0)
			m.tube(p0, p1, 0.009, 0.009, 3, STEEL, false, false)
			if what == "lamps" and q % 2 == 1:
				BHouse._paper_lamp(m, p0, 0.03, vis.randf_range(0.12, 0.19), BHouse.PAPER[(q / 2) % 4])
			elif what == "flags":
				var f := (p1 - p0).normalized()
				for s: float in [1.0, -1.0]:
					m.tri(p0 + f * 0.06, p1 - f * 0.06, (p0 + p1) * 0.5 - Vector3(0, 0.42, 0), f.cross(Vector3.UP).normalized() * s, Kit.CK(Kit.CLOTH, DYES[q % 7]))
		if what == "washing":
			var s := 0.4
			while s < ln - 0.9:
				var wd := vis.randf_range(0.45, 0.95)
				var c := Kit.CK(Kit.CLOTH, DYES[vis.randi() % 7])
				_geo_at(a).hanging(at_.call(s / ln), at_.call((s + wd) / ln), Vector3(0, -vis.randf_range(0.5, 1.15), 0), c)
				s += wd + vis.randf_range(0.10, 0.5)


## Paper umbrellas standing open in the street: a table under each, or nothing but a dry spot.
func _umbrellas_out() -> void:
	for e: Array in plan.get("umbrellas", []):
		var x := float(e[0])
		var y := float(e[1])
		if not clear_of(x, y, 0.35):
			push_warning("no room for the umbrella at %s" % str(e))
			continue
		var h: float = g.ground(x, y)
		var m := geo(x, y)
		var c: Color = DYES[int(absf(x * 2.0 + y)) % 7]
		BHouse._umbrella(m, W(x, y, h + 2.55), 1.35, c, true, Vector3(vis.randf_range(-0.08, 0.08), 1.0, vis.randf_range(-0.08, 0.08)))
		m.tube(W(x, y, h - 0.1), W(x, y, h + 2.5), 0.03, 0.025, 6, POST)
		m.tube(W(x, y, h + 0.42), W(x, y, h + 0.47), 0.46, 0.46, 12, BOARD, true, true)
		m.tube(W(x, y, h), W(x, y, h + 0.42), 0.09, 0.07, 7, POST, false, false)
		for q in 3:
			var a := q * TAU / 3.0 + x
			var o := W(x + cos(a) * 0.85, y + sin(a) * 0.85, h)
			m.tube(o, o + Vector3(0, 0.30, 0), 0.15, 0.18, 8, Kit.CK(Kit.PAINT, DYES[(q + int(absf(x))) % 7]), false, true)
			_cup(m, W(x + cos(a) * 0.25, y + sin(a) * 0.25, h + 0.47))
		sol.cbox(W(x, y, h + 0.24), Vector3(0.75, 0.48, 0.75), 0.0, "wood")
		take(x, y, 0.95)
		keep_soft.append([x, y, 1.4])
		var r := 1.33
		for q in 8:
			var a := q * TAU / 8.0
			var b := (q + 1) * TAU / 8.0
			drips.append([W(x + cos(a) * r, y + sin(a) * r, h + 2.06), W(x + cos(b) * r, y + sin(b) * r, h + 2.06), 2.05])


func _cup(m: Kit.Geo, o: Vector3) -> void:
	m.tube(o, o + Vector3(0, 0.07, 0), 0.03, 0.042, 7, Kit.C(Kit.PLAIN, 0.90, 0.88, 0.80), false, true)


func _fences() -> void:
	for e: Array in plan.get("fences", []):
		for k in range(1, e.size()):
			var a := Vector2(e[k - 1][0], e[k - 1][1])
			var b := Vector2(e[k][0], e[k][1])
			var n := maxi(1, roundi(a.distance_to(b) / 0.32))
			var last := Vector3.ZERO
			for q in n + 1:
				var c := a.lerp(b, float(q) / n)
				var p := W(c.x, c.y, g.ground(c.x, c.y))
				var hh := 0.62 + 0.10 * sin(q * 2.3 + c.x)
				_geo_at(p).tube(p - Vector3(0, 0.15, 0), p + Vector3(vis.randf_range(-0.03, 0.03), hh, vis.randf_range(-0.03, 0.03)), 0.022, 0.018, 5, Kit.C(Kit.PLAIN, 0.56, 0.52, 0.26), false, true)
				if q > 0:
					_geo_at(p).tube(last + Vector3(0, 0.42, 0), p + Vector3(0, 0.42, 0), 0.016, 0.016, 4, Kit.C(Kit.PLAIN, 0.50, 0.44, 0.24), false, false)
				last = p
				if q % 4 == 0:
					take(c.x, c.y, 0.05)
			# (knee-high: you jump over it, so nothing solid but a low bar)
			var m := (a + b) * 0.5
			var w0 := W(a.x, a.y, 0)
			var w1 := W(b.x, b.y, 0)
			var d := w1 - w0
			sol.cbox(W(m.x, m.y, g.ground(m.x, m.y) + 0.2), Vector3(0.08, 0.62, d.length()), atan2(d.x, d.z), "wood")


## What the elephant is called after: round leaves lying on the pond and standing over it, and pink flowers.
func _lotus_ponds() -> void:
	for e: Array in plan.get("ponds", []):
		var o := W(e[0], e[1], float(e[3]) + 0.13)
		var r := float(e[2])
		var m := geo(e[0], e[1])
		for q in 58:
			var a := q * 2.39996
			var d := r * lerpf(0.42, 0.97, sqrt(vis.randf()))
			var p := o + Vector3(cos(a) * d, 0, sin(a) * d)
			var s := vis.randf_range(0.20, 0.44)
			var up := vis.randf_range(0.30, 0.75) if q % 4 == 0 else 0.0
			var c := Kit.CK(Kit.PLAIN, Color(0.20, 0.42, 0.18) * vis.randf_range(0.75, 1.25))
			var lean := Vector3(vis.randf_range(-0.2, 0.2), 0, vis.randf_range(-0.2, 0.2)) if up > 0.0 else Vector3.ZERO
			if up > 0.0:
				m.tube(p, p + Vector3(0, up, 0), 0.012, 0.010, 4, Kit.C(Kit.PLAIN, 0.30, 0.46, 0.20), false, false)
			var mid := p + Vector3(0, up + 0.012, 0)
			for k in 9:                                              # a leaf like a plate, with a cut in it
				var b0 := (k + 0.12) * TAU / 9.4 + a
				var b1 := (k + 1.12) * TAU / 9.4 + a
				var v0 := mid + Vector3(cos(b0), 0.06 if up > 0.0 else 0.0, sin(b0)) * s + lean * s * cos(b0)
				var v1 := mid + Vector3(cos(b1), 0.06 if up > 0.0 else 0.0, sin(b1)) * s + lean * s * cos(b1)
				m.tri(mid, v0, v1, Vector3.UP, c)
				if up > 0.0:
					m.tri(mid - Vector3(0, 0.004, 0), v0 - Vector3(0, 0.004, 0), v1 - Vector3(0, 0.004, 0), Vector3.DOWN, shade(c, 0.7))
		for q in 13:
			var a := q * 2.39996 + 1.0
			var d := r * lerpf(0.45, 0.92, vis.randf())
			var p := o + Vector3(cos(a) * d, 0, sin(a) * d)
			var h := vis.randf_range(0.25, 0.70)
			m.tube(p, p + Vector3(0, h, 0), 0.013, 0.012, 4, Kit.C(Kit.PLAIN, 0.30, 0.46, 0.20), false, false)
			var top := p + Vector3(0, h, 0)
			for ring in 3:
				for k in 8:
					var b := (k + ring * 0.5) * TAU / 8.0
					var out := Vector3(cos(b), 0, sin(b))
					var side := Vector3(-out.z, 0, out.x) * 0.055
					var open: float = [0.95, 0.60, 0.28][ring]
					var tip := top + out * 0.17 * open + Vector3(0, 0.17 * (1.25 - open * 0.7), 0)
					var belly := top + out * 0.11 * open + Vector3(0, 0.06, 0)
					var c := Kit.CK(Kit.PLAIN, Color(0.93, 0.48, 0.62).lerp(Color(0.98, 0.82, 0.84), ring * 0.35))
					for f: float in [1.0, -1.0]:
						m.face(top, belly + side, tip, belly - side, c, (out + Vector3(0, 0.4, 0)) * f)
			m.dome(top + Vector3(0, 0.05, 0), Vector3(0.035, 0.04, 0.035), 7, 3, Kit.C(Kit.PLAIN, 0.92, 0.76, 0.22))


# ================================================================ boats
func _boats() -> void:
	for e: Array in plan.get("river_boats", []):
		var x := float(e[0])
		var y := float(e[1])
		var yaw := deg_to_rad(float(e[2]))
		var kind := str(e[3])
		var m := Kit.Geo.new()
		var c: Color = DYES[int(absf(x * 5.0 + y)) % 7]
		var ln := 8.6
		var wd := 1.35
		match kind:
			"long":                                                  # long and thin, with a roof of cloth and a motor on a pole
				Rooms.hull(m, Transform3D(), ln, wd, 0.62, Kit.CK(Kit.PAINT, c), Kit.C(Kit.WOOD, 0.52, 0.38, 0.24), Kit.C(Kit.PAINT, 0.94, 0.90, 0.78))
				for q in 4:
					m.obox(Transform3D(Basis(), Vector3(0, 0.42, -2.2 + q * 1.3)), Vector3(wd * 0.86, 0.05, 0.34), BOARD, 0)
				for z: float in [-1.6, 0.2, 2.0]:
					for s: float in [-0.52, 0.52]:
						m.tube(Vector3(s, 0.45, z), Vector3(s, 1.75, z), 0.022, 0.022, 5, POST)
				for q in 6:
					var t0 := lerpf(-PI * 0.42, PI * 0.42, q / 6.0)
					var t1 := lerpf(-PI * 0.42, PI * 0.42, (q + 1) / 6.0)
					for o: float in [1.0, -1.0]:
						m.face(Vector3(sin(t0) * 0.75, 1.42 + cos(t0) * 0.52, -1.9), Vector3(sin(t1) * 0.75, 1.42 + cos(t1) * 0.52, -1.9), Vector3(sin(t1) * 0.75, 1.42 + cos(t1) * 0.52, 2.3), Vector3(sin(t0) * 0.75, 1.42 + cos(t0) * 0.52, 2.3), Kit.CK(Kit.STRIPES, DYES[(int(x) + 2) % 7]), Vector3(sin(t0), cos(t0), 0) * o)
				m.tube(Vector3(0, 0.78, ln * 0.42), Vector3(0.1, 0.05, ln * 0.42 + 2.0), 0.03, 0.03, 5, STEEL)
				m.obox(Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.88, ln * 0.41)), Vector3(0.34, 0.34, 0.5), Kit.C(Kit.METAL, 0.20, 0.24, 0.26), 0)
				for q in 3:                                          # ribbons on the bow
					m.tube(Vector3(0, 0.98 + q * 0.05, -ln * 0.485), Vector3(0, 1.03 + q * 0.05, -ln * 0.485), 0.07, 0.07, 7, Kit.CK(Kit.CLOTH, DYES[q]), true, true)
			"sampan":                                                # a shop that floats: baskets of fruit under an umbrella
				ln = 5.4
				Rooms.hull(m, Transform3D(), ln, 1.25, 0.48, Kit.C(Kit.WOOD, 0.36, 0.26, 0.17), Kit.C(Kit.WOOD, 0.50, 0.38, 0.24), Kit.C(Kit.WOOD, 0.58, 0.44, 0.28))
				for q in 6:
					_basket(m, Vector3(-0.22 + (q % 2) * 0.44, 0.22, -1.3 + (q / 2) * 0.55), 0.19, q)
				BHouse._umbrella(m, Vector3(0, 1.95, 0.5), 1.0, c, false, Vector3(0.1, 1.0, 0.05))
				m.obox(Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.1, 0.36, 1.5)), Vector3(0.06, 0.04, 2.2), POST, 0)
			_:                                                       # the ferry: a raft with a rail and a hut
				ln = 7.0
				for q in 7:
					m.tube(Vector3(-1.5 + q * 0.5, 0.0, -3.5), Vector3(-1.5 + q * 0.5, 0.0, 3.5), 0.24, 0.24, 9, Kit.C(Kit.WOOD, 0.40, 0.32, 0.22), true, true)
				m.box(-1.75, 0.22, -3.4, 1.75, 0.32, 3.4, BOARD, 0)
				for s: float in [-1.68, 1.68]:
					for q in 5:
						m.tube(Vector3(s, 0.3, -3.2 + q * 1.6), Vector3(s, 1.25, -3.2 + q * 1.6), 0.04, 0.04, 5, POST)
					m.tube(Vector3(s, 1.22, -3.3), Vector3(s, 1.22, 3.3), 0.035, 0.035, 5, POST, true, true)
				m.box(-0.8, 0.32, 1.2, 0.8, 1.9, 2.6, Kit.CK(Kit.PAINT, c), 0)
				m.box(-1.0, 1.9, 1.0, 1.0, 1.98, 2.8, TIN_RUST, 0)
		floaters.append({"geo": m, "at": W(x, y, -0.16 if kind != "raft" else 0.02), "yaw": yaw, "kind": kind})
		sol.cbox(W(x, y, 0.25), Vector3(1.2 if kind != "raft" else 3.4, 1.0, ln * 0.86), yaw, "wood")
		take(x, y, 2.0)
		if e.size() > 5:                                            # its rope
			var a := W(e[4], e[5], g.ground(e[4], e[5]) + 0.5)
			var b := W(x, y, 0.4) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -ln * 0.46)
			var last := a
			for q in range(1, 7):
				var t := q / 6.0
				var p := a.lerp(b, t) - Vector3(0, 0.45 * 4.0 * t * (1.0 - t) * 0.5, 0)
				geo(x, y).tube(last, p, 0.016, 0.016, 4, ROPE, false, false)
				last = p


# ================================================================ things
func thing(kind: String, x: float, y: float, yaw: float) -> void:
	var need: float = {"jar": 0.0, "swing": 1.6, "slide": 1.5, "seesaw": 1.2, "goal": 0.8, "bicycle": 0.4, "barrow": 0.6, "sign": 0.0, "bananas_pile": 0.4, "haystack": 0.9, "scarecrow": 0.0, "buffalo_cart": 1.2, "logs": 1.2, "netcatch": 0.9, "ricecart": 1.0}.get(kind, -1.0)
	if need >= 0.0 and not clear_of(x, y, need):
		push_warning("no room for the %s at %.1f, %.1f" % [kind, x, y])
		return
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	match kind:
		"jar":                                                     # as tall as a child, full of rain water, running over
			var s := 0.86 + 0.12 * sin(x * 3.0)
			var o := xf.origin
			m.tube(o, o + Vector3(0, 0.40, 0) * s, 0.26 * s, 0.46 * s, 14, JHouse.CLAY, false, false)
			m.tube(o + Vector3(0, 0.40, 0) * s, o + Vector3(0, 0.80, 0) * s, 0.46 * s, 0.36 * s, 14, shade(JHouse.CLAY, 1.05), false, false)
			m.tube(o + Vector3(0, 0.80, 0) * s, o + Vector3(0, 0.90, 0) * s, 0.36 * s, 0.40 * s, 14, shade(JHouse.CLAY, 0.85), false, false)
			m.tube(o + Vector3(0, 0.84, 0) * s, o + Vector3(0, 0.85, 0) * s, 0.35 * s, 0.35 * s, 14, Kit.C(Kit.METAL, 0.12, 0.16, 0.16), false, true)
			sol.cbox(o + Vector3(0, 0.44 * s, 0), Vector3(0.76, 0.88, 0.76) * s, 0.4, "stone")
			take(x, y, 0.4)
			cover_boxes.append([o, Vector3(0.8, 0.86, 0.8) * s, 0.4, place])
		"swing":
			for s: float in [-1.6, 1.6]:
				for e: float in [-0.7, 0.7]:
					m.tube(xf * Vector3(s, -0.2, e), xf * Vector3(s, 2.6, 0), 0.055, 0.05, 6, Kit.CK(Kit.PAINT, DYES[2]))
			m.tube(xf * Vector3(-1.8, 2.6, 0), xf * Vector3(1.8, 2.6, 0), 0.06, 0.06, 7, Kit.CK(Kit.PAINT, DYES[1]), true, true)
			for s: float in [-0.75, 0.75]:
				for e: float in [-0.24, 0.24]:
					m.tube(xf * Vector3(s + e, 2.58, 0), xf * Vector3(s + e, 0.55, 0.12 * signf(s)), 0.012, 0.012, 4, ROPE)
				m.obox(xf * Transform3D(Basis(), Vector3(s, 0.53, 0.12 * signf(s))), Vector3(0.56, 0.05, 0.24), Kit.CK(Kit.PAINT, DYES[0]), 0)
			for s: float in [-1.6, 1.6]:
				sol.cbox(xf * Vector3(s, 1.2, 0), Vector3(0.16, 2.6, 0.7), yaw, "wood")
			take(x, y, 1.8)
		"slide":
			for s: float in [-0.34, 0.34]:
				m.tube(xf * Vector3(s, 0, 1.5), xf * Vector3(s, 1.75, 1.0), 0.045, 0.045, 6, Kit.CK(Kit.PAINT, DYES[0]))
				m.face(xf * Vector3(s, 1.68, 0.9), xf * Vector3(s, 1.92, 0.9), xf * Vector3(s, 0.50, -1.7), xf * Vector3(s, 0.24, -1.7), Kit.CK(Kit.PAINT, DYES[1]), xf.basis.x * signf(s))
				m.face(xf * Vector3(s, 1.68, 0.9), xf * Vector3(s, 1.92, 0.9), xf * Vector3(s, 0.50, -1.7), xf * Vector3(s, 0.24, -1.7), Kit.CK(Kit.PAINT, DYES[1]), xf.basis.x * -signf(s))
			for q in 6:
				m.tube(xf * Vector3(-0.34, 0.25 + q * 0.27, 1.43 - q * 0.077), xf * Vector3(0.34, 0.25 + q * 0.27, 1.43 - q * 0.077), 0.025, 0.025, 5, STEEL)
			for o: float in [1.0, -1.0]:
				m.face(xf * Vector3(-0.34, 1.70, 0.9), xf * Vector3(0.34, 1.70, 0.9), xf * Vector3(0.34, 0.26, -1.7), xf * Vector3(-0.34, 0.26, -1.7), Kit.C(Kit.METAL, 0.62, 0.64, 0.64), Vector3(0, o, 0))
			m.obox(xf * Transform3D(Basis(), Vector3(0, 1.72, 1.0)), Vector3(0.72, 0.06, 0.5), Kit.CK(Kit.PAINT, DYES[2]), 0)
			var pts := PackedVector3Array()
			for v: Vector3 in [Vector3(-0.36, 1.72, 1.2), Vector3(0.36, 1.72, 1.2), Vector3(-0.36, 1.72, 0.8), Vector3(0.36, 1.72, 0.8), Vector3(-0.36, 0.26, -1.75), Vector3(0.36, 0.26, -1.75), Vector3(-0.36, -0.1, -1.7), Vector3(0.36, -0.1, -1.7), Vector3(-0.36, -0.1, 1.5), Vector3(0.36, -0.1, 1.5)]:
				pts.append(xf * v)
			sol.hull(pts, "wood")
			take(x, y, 1.6)
		"seesaw":
			m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), 0.16), Vector3(0, 0.52, 0)), Vector3(3.2, 0.07, 0.26), Kit.CK(Kit.PAINT, DYES[4]), 0)
			m.tube(xf * Vector3(0, 0.46, -0.25), xf * Vector3(0, 0.46, 0.25), 0.06, 0.06, 7, STEEL, true, true)
			for s: float in [-0.2, 0.2]:
				m.obox(xf * Transform3D(Basis(), Vector3(0, 0.22, s)), Vector3(0.16, 0.46, 0.06), POST, 1)
			sol.cbox(xf * Vector3(0, 0.3, 0), Vector3(3.0, 0.6, 0.3), yaw, "wood")
			take(x, y, 1.6)
		"goal":
			for s: float in [-1.5, 1.5]:
				m.tube(xf * Vector3(s, 0, 0), xf * Vector3(s, 1.9, 0), 0.045, 0.045, 7, Kit.C(Kit.PLAIN, 0.90, 0.90, 0.86), false, true)
				sol.cbox(xf * Vector3(s, 0.95, 0), Vector3(0.1, 1.9, 0.1), yaw, "wood")
			m.tube(xf * Vector3(-1.5, 1.88, 0), xf * Vector3(1.5, 1.88, 0), 0.045, 0.045, 7, Kit.C(Kit.PLAIN, 0.90, 0.90, 0.86), true, true)
			for q in 11:
				m.tube(xf * Vector3(-1.5 + q * 0.3, 1.88, 0), xf * Vector3(-1.5 + q * 0.3, 0.02, 0.9), 0.006, 0.006, 3, Kit.C(Kit.PLAIN, 0.84, 0.84, 0.80), false, false)
			for q in 6:
				m.tube(xf * Vector3(-1.5, 1.88 - q * 0.36, q * 0.17), xf * Vector3(1.5, 1.88 - q * 0.36, q * 0.17), 0.006, 0.006, 3, Kit.C(Kit.PLAIN, 0.84, 0.84, 0.80), false, false)
			m.dome(xf * Vector3(0.8, 0.12, -1.9), Vector3(0.12, 0.12, 0.12), 9, 7, Kit.C(Kit.PLAIN, 0.92, 0.90, 0.84), -PI * 0.5)      # the ball stayed out too
			take(x, y, 1.5)
		"bicycle":
			for z: float in [-0.52, 0.52]:
				for q in 12:
					var a := q * TAU / 12.0
					var b := (q + 1) * TAU / 12.0
					m.tube(xf * Vector3(0, 0.33 + sin(a) * 0.32, z + cos(a) * 0.32), xf * Vector3(0, 0.33 + sin(b) * 0.32, z + cos(b) * 0.32), 0.022, 0.022, 5, JHouse.RUBBER, false, false)
				for q in 5:
					var a := q * PI / 5.0
					m.tube(xf * Vector3(0, 0.33 + sin(a) * 0.3, z + cos(a) * 0.3), xf * Vector3(0, 0.33 - sin(a) * 0.3, z - cos(a) * 0.3), 0.004, 0.004, 3, STEEL, false, false)
			var fr := Kit.CK(Kit.PAINT, DYES[int(absf(x)) % 5])
			for e: Array in [[Vector3(0, 0.33, 0.52), Vector3(0, 0.78, 0.18)], [Vector3(0, 0.33, 0.52), Vector3(0, 0.33, 0.05)], [Vector3(0, 0.33, 0.05), Vector3(0, 0.78, 0.18)], [Vector3(0, 0.33, 0.05), Vector3(0, 0.74, -0.36)], [Vector3(0, 0.76, 0.17), Vector3(0, 0.78, -0.36)], [Vector3(0, 0.33, -0.52), Vector3(0, 0.98, -0.34)]]:
				m.tube(xf * (e[0] as Vector3), xf * (e[1] as Vector3), 0.018, 0.018, 5, fr, true, true)
			m.tube(xf * Vector3(-0.26, 0.98, -0.30), xf * Vector3(0.26, 0.98, -0.30), 0.014, 0.014, 5, STEEL, true, true)
			m.obox(xf * Transform3D(Basis(), Vector3(0, 0.86, 0.22)), Vector3(0.15, 0.06, 0.26), JHouse.DARK, 0)
			_basket(m, xf * Vector3(0, 0.62, -0.72), 0.13, 2)
			sol.cbox(xf * Vector3(0, 0.45, 0), Vector3(0.3, 0.9, 1.5), yaw, "metal")
			take(x, y, 0.7)
		"bananas_pile":
			for q in 7:
				var o := xf * Vector3(-0.4 + (q % 3) * 0.4, 0.12 + (q / 3) * 0.2, vis.randf_range(-0.2, 0.2))
				for k in 7:
					var a := k * 0.35 - 1.0
					m.tube(o + Vector3(sin(a) * 0.05, 0.05, 0), o + Vector3(sin(a) * 0.20, 0.10 + cos(a) * 0.05, 0.12), 0.028, 0.018, 5, Kit.C(Kit.PLAIN, 0.86, 0.72, 0.16) if q % 3 else Kit.C(Kit.PLAIN, 0.46, 0.60, 0.16), true, true)
			sol.cbox(xf * Vector3(0, 0.25, 0), Vector3(1.2, 0.5, 0.7), yaw, "sand")
			take(x, y, 0.7)
		"haystack":
			var o := xf.origin
			m.dome(o, Vector3(1.15, 2.1, 1.15), 14, 6, Kit.C(Kit.BURLAP, 0.58, 0.46, 0.22))
			m.tube(o + Vector3(0, 1.9, 0), o + Vector3(0, 2.7, 0), 0.05, 0.03, 5, POST)
			sol.cbox(o + Vector3(0, 0.8, 0), Vector3(1.7, 1.7, 1.7), 0.3, "sand")
			cover_boxes.append([o, Vector3(1.9, 1.65, 1.9), 0.3, place])
			take(x, y, 1.1)
		"scarecrow":                                               # straw hat, a soldier's old coat; he waves
			var o := xf.origin
			m.tube(o - Vector3(0, 0.3, 0), o + Vector3(0, 1.75, 0), 0.03, 0.03, 5, POST)
			m.tube(xf * Vector3(-0.75, 1.45, 0), xf * Vector3(0.75, 1.32, 0), 0.025, 0.025, 5, POST, true, true)
			m.dome(o + Vector3(0, 1.78, 0), Vector3(0.14, 0.16, 0.14), 9, 6, Kit.C(Kit.BURLAP, 0.78, 0.68, 0.46), -PI * 0.5)
			m.tube(o + Vector3(0, 1.86, 0), o + Vector3(0, 2.08, 0), 0.40, 0.02, 14, STRAW_, true, false)
			m.hanging(xf * Vector3(-0.62, 1.46, 0.03), xf * Vector3(0.62, 1.36, 0.03), Vector3(0, -0.85, 0), Kit.CK(Kit.CLOTH, DYES[int(absf(x)) % 5]), 4)
			sol.cbox(o + Vector3(0, 0.9, 0), Vector3(0.12, 1.8, 0.12), 0.0, "wood")
			take(x, y, 0.2)
		"logs":                                                    # teak trunks waiting for the saw
			for q in 6:
				var k := q if q < 3 else (q - 3 if q < 5 else 0)
				var row := 0 if q < 3 else (1 if q < 5 else 2)
				var c := Vector3(-0.72 + k * 0.72 + row * 0.36, 0.34 + row * 0.60, 0)
				m.tube(xf * (c - Vector3(0, 0, 2.3)), xf * (c + Vector3(0, 0, 2.3)), 0.35, 0.32, 11, Kit.C(Kit.WOOD, 0.34, 0.26, 0.18), true, true)
				for s: float in [-2.305, 2.305]:
					m.tube(xf * (c + Vector3(0, 0, s)), xf * (c + Vector3(0, 0, s * 1.002)), 0.30, 0.30, 11, Kit.C(Kit.WOOD, 0.72, 0.50, 0.30), true, true)
			sol.cbox(xf * Vector3(0, 0.50, 0), Vector3(2.15, 1.02, 4.6), yaw, "wood")
			cover_boxes.append([xf.origin, Vector3(2.15, 1.02, 4.6), yaw, place])
			take(x, y, 1.6)
			take(x + sin(yaw) * 1.6, y - cos(yaw) * 1.6, 1.0)
			take(x - sin(yaw) * 1.6, y + cos(yaw) * 1.6, 1.0)
		"ricecart":                                                # a cart with two high wheels, sacks on it, covered against the rain
			Rooms.cart(m, xf.scaled_local(Vector3(1.35, 1.25, 1.3)), 1)
			m.hanging(xf * Vector3(-0.72, 1.45, 0.3), xf * Vector3(0.72, 1.45, 0.3), Vector3(0, -0.35, 0), Kit.CK(Kit.CLOTH, DYES[2]), 3)
			sol.cbox(xf * Vector3(0, 0.62, 0.1), Vector3(1.7, 1.24, 2.0), yaw, "wood")
			cover_boxes.append([xf.origin, Vector3(1.7, 1.2, 2.0), yaw, place])
			take(x, y, 1.1)
		"netcatch":                                                # a big square fishing net on crossed poles over the river
			var o := xf.origin
			m.tube(o - Vector3(0, 0.4, 0), o + Vector3(0, 1.6, 0), 0.09, 0.08, 7, POST)
			var tip := xf * Vector3(0, 4.2, -5.2)
			m.tube(xf * Vector3(0, 0.9, 1.6), tip, 0.06, 0.035, 6, POST, true, true)
			for q in 4:
				var a := q * PI * 0.5 + PI * 0.25
				var c := tip + Vector3(cos(a) * 2.3, -1.7, sin(a) * 2.3)
				var c2 := tip + Vector3(cos(a + PI * 0.5) * 2.3, -1.7, sin(a + PI * 0.5) * 2.3)
				m.tube(tip, c, 0.025, 0.015, 5, Kit.C(Kit.PLAIN, 0.56, 0.52, 0.26))
				var low := tip + Vector3(0, -2.8, 0)
				for k in 5:
					m.tube(c.lerp(c2, k / 5.0), low.lerp(c, 0.1), 0.006, 0.006, 3, Kit.C(Kit.CLOTH, 0.40, 0.52, 0.48), false, false)
				for k in 3:
					m.tube(c.lerp(low, k / 3.2), c2.lerp(low, k / 3.2), 0.006, 0.006, 3, Kit.C(Kit.CLOTH, 0.40, 0.52, 0.48), false, false)
			solid(x - 0.1, y - 0.1, o.y - 0.3, x + 0.1, y + 0.1, o.y + 1.6, "wood")
			take(x, y, 0.4)
		_:
			super.thing(kind, x, y, yaw)


# ================================================================ what grows
func _trees() -> void:
	var want: Dictionary = plan["wood"]
	var W_ := float(plan["size"][0])
	var H_ := float(plan["size"][1])
	for e: Array in plan.get("trees", []):
		if clear_of(e[1], e[2], 0.25):
			_grow(str(e[0]), e[1], e[2], rng.randf_range(0.88, 1.10))
		else:
			push_warning("no room for the %s at %s" % [e[0], str(e.slice(1))])
	for e: Array in [["tall", int(want["tall"]), 3.4, 0.55], ["bamboo", int(want["bamboo"]), 3.0, 0.45], ["coco", int(want["coco"]), 3.0, -1.0], ["banana", int(want["banana"]), 1.8, -1.0], ["acai", int(want["acai"]), 2.2, -1.0], ["thin", int(want["thin"]), 2.0, 0.40]]:
		var n := 0
		for q in int(e[1]) * 30:
			if n >= int(e[1]):
				break
			var x := rng.randf_range(6.0, W_ - 6.0)
			var y := rng.randf_range(6.0, H_ - 6.0)
			if not _wild_here(x, y, e[3]) or not _far_from(x, y, e[2]) or not clear_of(x, y, 0.5):
				continue
			var kind := str(e[0])
			if kind == "tall" and rng.randf() < 0.5:
				kind = "tall2"
			elif kind == "thin" and rng.randf() < 0.5:
				kind = "thin2"
			_grow(kind, x, y, rng.randf_range(0.84, 1.16))
			_space(x, y, e[2])
			n += 1
	for q in 1500:                                                  # round the map, where nobody goes: nothing solid
		var x := rng.randf_range(-40.0, W_ + 40.0)
		var y := rng.randf_range(-40.0, H_ + 40.0)
		if x > 3.0 and y > 3.0 and x < W_ - 3.0 and y < H_ - 3.0 or g.nature(x, y) < 1.4 or g.at_mask(x, y).b > 0.4 or g.at_mask(x, y).r > 0.3 or not _far_from(x, y, 5.0):
			continue
		_put(["tall", "tall2", "bamboo", "coco", "thin", "tall"][rng.randi() % 6], x, y, rng.randf_range(0.9, 1.2), rng.randf() * TAU)
		_space(x, y, 5.0)


## Does something grow here by itself? thick = how deep in the green it must be; -1 = open grass that nobody uses.
func _wild_here(x: float, y: float, thick: float) -> bool:
	if g.nature(x, y) < 1.3 or g.deck(x, y) > -90.0:
		return false
	var c: Color = g.at_mask(x, y)
	if c.r > 0.35 or c.g > 0.35 or c.b > 0.2:
		return false
	if thick > 0.0:
		return g.green(x, y) > thick
	for z: Array in plan.get("no_trees", []):
		if x > float(z[0]) and x < float(z[0]) + float(z[2]) and y > float(z[1]) and y < float(z[1]) + float(z[3]):
			return false
	return true


func _grow(kind: String, x: float, y: float, s: float) -> void:
	_put(kind, x, y, s, rng.randf() * TAU)
	var r: float = float(Green.STEM.get(kind, 0.15)) * s
	var h: float = g.nature(x, y)
	solid(x - r, y - r, h - 0.4, x + r, y + r, h + (2.2 if kind in ["banana", "bamboo"] else 7.0), "wood")
	take(x, y, r)
	keep_soft.append([x, y, r + 0.3])
	if kind == "bamboo":
		place = g.place_at(x, y)
		cover_boxes.append([W(x, y, h), Vector3(r * 2.0, 1.9, r * 2.0), 0.0, place])
