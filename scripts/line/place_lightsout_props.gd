extends "res://scripts/line/place_avalanche_props.gd"
## What stands about out of doors in level 12: steps at the doors, covered ways between the houses, the fence with its gap, the wall by the
## shore, searchlight towers, generators, the submarine's tower, Snowball's den, street lamps, ridges of ice pushed up on edge, the round
## hole in the ice, floes on the open water, mountains across the fjord. (Snowmobiles, sledges, heaps of snow, barriers and big crates are
## Avalanche Station's.) More kinds for the plan's "things": slab, snowman, snowcat, container, dish, pennants, fishrack, boat_up.
## More keys: "halls": [[x0, y0, x1, y1, floor, third], ...] along x; "fence": {"lines": [[[x, y], ...], ...], "gap": [x, y, width]};
## "shore_wall": {"x", "from", "to", "gap": [y, width], "high"}; "searchlights": [[x, y, third, looks to (compass), swings, how far, how fast]];
## "generators": [[x, y, turned, third]]; "sub": [x, y, turned]; "den": [x, y]; "lamps": [[x, y, third]]; "ridges": [[x0, y0, x1, y1], ...]
## Filled in for the place: lamps3 (3 Geos of lit things), halls_in (3 Geos), wire, bulbs [position, third (-1 = battery), energy, reach,
## colour], halos [position, third, how wide], beams [{at, third, yaw, swing, far, speed}], smoke [position, how big, third], labels.

const Night := preload("res://scripts/line/place_lightsout_look.gd")
const House12 := preload("res://scripts/line/place_lightsout_house.gd")
const GALV := Color(0.42, 0.45, 0.47, 7 / 255.0)
const BLACKBOAT := Color(0.060, 0.075, 0.090, 7 / 255.0)
const ORANGE := Color(0.84, 0.34, 0.06, 16 / 255.0)
const BULB := Color(1.0, 0.68, 0.36, 13 / 255.0)
const TOWER_H := 8.4

class Tube:                                # light in a covered way: its own lamps
	var at := PackedVector3Array()

	func light_at(p: Vector3) -> Vector2:
		var w := 0.0
		for l in at:
			w += 0.80 / (1.0 + p.distance_squared_to(l) * 0.24)
		return Vector2(0.34, minf(w, 1.2))

var lamps3: Array = [Kit.Geo.new(), Kit.Geo.new(), Kit.Geo.new()]
var halls_in: Array = [Kit.Geo.new(), Kit.Geo.new(), Kit.Geo.new()]
var wire := Kit.Geo.new()
var glow := Kit.Geo.new()                  # shines for ever
var bulbs: Array = []
var halos: Array = []
var beams: Array = []
var smoke: Array = []
var labels: Array = []


func parts() -> Array:
	return [_ice_hole, _porches, _halls, _fence12, _shore_wall, _towers, _generators, _submarine, _den, _street_lamps, sandbag_walls, things, _ridges, _banks, _floes, _peaks, edges]


func edges() -> void:
	var hh: Array = plan.get("heights", [0.0, 34.0])
	for e: Array in plan.get("edges", []):
		for k in range(1, e.size()):
			edge(e[k - 1][0], e[k - 1][1], e[k][0], e[k][1], float(hh[0]) - 3.0, float(hh[1]) + 12.0)


## The big one's way to the sea stays free, three metres to each side; and four metres round every place somebody starts from.
func _reserve() -> void:
	super._reserve()
	var way: Array = (plan["spots"] as Dictionary)["creature_way"]
	for k in range(1, way.size()):
		var a := Vector2(way[k - 1][0], way[k - 1][1])
		var b := Vector2(way[k][0], way[k][1])
		var n := maxi(1, int(a.distance_to(b) / 2.0))
		for q in n + 1:
			var c := a.lerp(b, float(q) / n)
			take(c.x, c.y, 2.7)
	for w: Dictionary in (plan["waves"] as Dictionary).values():
		take(w["from"][0], w["from"][1], 3.4)
	var gd: Array = (plan["spots"] as Dictionary)["goodbye"]
	take(gd[0], gd[1], 6.2)
	for e: Array in plan.get("mounts", []):
		take(e[0], e[1], 1.6)
	for e: Array in plan.get("lamps", []):
		take(e[0], e[1], 0.2)


## (Avalanche Station keeps its lanes' middle free; here every lane has to stay wide enough for a bear.)
func off_lanes(x: float, y: float, more: float) -> bool:
	return super.off_lanes(x, y, minf(more, 0.6))


# ================================================================ the ice
## A round hole: the rim, and the ice's thickness going down into black water.
func _ice_hole() -> void:
	var e: Array = plan["ice_hole"]
	var r: Array = (plan["holes"] as Array)[0]
	var cx := float(e[0])
	var cy := float(e[1])
	var rad := float(e[2])
	var n := 48
	var m := geo(cx, cy)
	var snow := Color(0.10, 0.10, 0.0, 40 / 255.0)
	var bare := Color(0.0, 0.85, 0.0, 40 / 255.0)
	var rim := []
	var mid := []
	var far := []
	for k in n:
		var a := k * TAU / n
		var d := Vector2(cos(a), sin(a))
		var rr := rad + 0.22 * sin(k * 2.7) * sin(k * 1.3)
		rim.append(W(cx + d.x * rr, cy + d.y * rr, 0.0))
		mid.append(W(cx + d.x * (rad + 0.9), cy + d.y * (rad + 0.9), 0.0))
		var t := 1.0e9                                                # out to the square's edge
		if absf(d.x) > 1.0e-4:
			t = minf(t, ((float(r[2]) if d.x > 0.0 else float(r[0])) - cx) / d.x)
		if absf(d.y) > 1.0e-4:
			t = minf(t, ((float(r[3]) if d.y > 0.0 else float(r[1])) - cy) / d.y)
		far.append(W(cx + d.x * t, cy + d.y * t, 0.0))
	for k in n:
		var q := (k + 1) % n
		m.face(rim[k], rim[q], mid[q], mid[k], bare, Vector3.UP)
		m.face(mid[k], mid[q], far[q], far[k], snow, Vector3.UP)
		sol.tri_quad(far[q], far[k], rim[k], rim[q], "snow")            # (clockwise from above: the walking map reads that)
		var c := W(cx, cy, 0.0)
		var dn := Vector3(0, -2.6, 0)
		var into := (c - (rim[k] as Vector3)).normalized() * 0.25
		m.face(rim[k], rim[q], (rim[q] as Vector3) + dn + into, (rim[k] as Vector3) + dn + into, Night.ICE2, c - (rim[k] as Vector3))
	for e2: Vector2 in [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]:      # the square's corners: 48 looks miss them by a hair
		var a := atan2(e2.y - cy, e2.x - cx)
		var k0 := posmod(floori(a / TAU * n), n)
		var p0: Vector3 = far[k0]
		var p1: Vector3 = far[(k0 + 1) % n]
		var c := W(e2.x, e2.y, 0.0)
		if (p1 - c).cross(p0 - c).length() > 0.001:
			m.tri(p0, p1, c, Vector3.UP, snow)
			sol.add_faces("snow", PackedVector3Array([p0, p1, c]))
	for k in 7:                                                       # pieces that have broken off
		var a := k * TAU / 7.0 + 0.4
		var rr := rad * rng.randf_range(0.45, 0.82)
		Night.slab(m, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.07, 0.07)), W(cx + cos(a) * rr, cy + sin(a) * rr, -0.30)), Vector3(rng.randf_range(0.6, 1.5), 0.28, rng.randf_range(0.6, 1.3)), rng)


## One stretch of a pressure ridge: slabs on edge, leaning every way, with snow between them. You can kneel or stand behind it.
func _slabs(x: float, y: float, yaw: float, ln: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var dir := Vector3(cos(yaw), 0, -sin(yaw))
	var side := Vector3(-dir.z, 0, dir.x)
	var n := maxi(2, roundi(ln / 0.8))
	for k in n:
		var t := (float(k) + 0.5) / n - 0.5
		var s := Vector3(rng.randf_range(1.0, 1.9), rng.randf_range(0.20, 0.36), rng.randf_range(1.3, 2.3))
		var tip := rng.randf_range(0.75, 1.35) * (1.0 if rng.randf() < 0.7 else -1.0)
		var bs := Basis(Vector3.UP, yaw + rng.randf_range(-0.5, 0.5)) * Basis(Vector3(1, 0, 0), tip) * Basis(Vector3(0, 1, 0), rng.randf_range(-0.6, 0.6))
		Night.slab(m, Transform3D(bs, c + dir * t * ln + side * rng.randf_range(-0.22, 0.22) + Vector3(0, rng.randf_range(0.25, 0.60), 0)), s, rng)
	var pts := PackedVector3Array()
	for q in 5:
		pts.append(c + dir * (q / 4.0 - 0.5) * (ln + 0.8) - Vector3(0, 0.06, 0))
	Night.heap(m, pts, 1.7, 0.62, rng)
	sol.cbox(c + Vector3(0, 0.55, 0), Vector3(ln, 1.35, 0.95), yaw, "snow")
	cover_boxes.append([c, Vector3(ln, 1.22, 1.0), yaw, place])
	take(x, y, 0.8)
	for s: float in [-0.36, 0.36]:
		take(x + dir.x * ln * s, y - dir.z * ln * s, 0.7)


func _ridges() -> void:
	for e: Array in plan.get("ridges", []):
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[2], e[3])
		var ln := a.distance_to(b)
		var n := maxi(1, roundi(ln / 4.6))
		place = g.place_at(e[0], e[1])
		for q in n:
			var c := a.lerp(b, (q + 0.5) / n)
			if clear_of(c.x, c.y, 0.9):
				_slabs(c.x, c.y, atan2(b.y - a.y, b.x - a.x) + rng.randf_range(-0.12, 0.12), minf(ln / n - 1.7, 3.2))


## Open water beyond the edge of the ice: floes, and three small icebergs.
func _floes() -> void:
	var w := float(plan["water"])
	for q in 150:
		var north := q % 3 != 0
		var x := rng.randf_range(-60.0, 300.0) if north else -rng.randf_range(16.0, 190.0)
		var y := 256.0 + pow(rng.randf(), 1.7) * 210.0 if north else rng.randf_range(-20.0, 330.0)
		if g.nature(x, y) > w - 1.0:
			continue
		var s := rng.randf_range(1.6, 9.0)
		Night.slab(geo(x, y), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), W(x, y, w + 0.06)), Vector3(s, 0.5, s * rng.randf_range(0.6, 1.1)), rng)
	for e: Array in [[36.0, 300.0, 15.0], [188.0, 330.0, 21.0], [-72.0, 150.0, 17.0]]:
		var m := geo(e[0], e[1])
		for q in 7:
			var a := q * 0.9
			var s := float(e[2]) * rng.randf_range(0.35, 0.75)
			var bs := Basis(Vector3(cos(a), 0, sin(a)), rng.randf_range(0.25, 0.75)) * Basis(Vector3.UP, a * 2.0)
			Night.slab(m, Transform3D(bs, W(float(e[0]) + cos(a) * s * 0.35, float(e[1]) + sin(a) * s * 0.35, w + s * 0.10)), Vector3(s, s * 0.55, s * 0.9), rng)


## Mountains across the fjord, all round, far off.
func _peaks() -> void:
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.seed = 12
	nz.frequency = 0.0021
	nz.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	nz.fractal_octaves = 5
	var rr := [980.0, 1060.0, 1150.0, 1250.0, 1370.0, 1520.0]
	var up := [0.0, 0.22, 0.58, 0.92, 1.0, 0.55]
	var n := 220
	var rows := []
	for k in rr.size():
		var row := PackedVector3Array()
		for q in n + 1:
			var a := float(q % n) * TAU / n
			var p := Vector3(cos(a), 0, sin(a)) * float(rr[k])
			var h := (nz.get_noise_2d(p.x, p.z) * 0.5 + 0.62) * 330.0 * float(up[k]) * (0.62 + 0.38 * sin(a * 3.0 + 1.0) * sin(a * 2.0))
			row.append(p + Vector3(0, h - 6.0, 0))
		rows.append(row)
	Night.skin(peaks, rows, Color.WHITE, Vector3.UP)


# ================================================================ doors and covered ways
## Gratings and steps at the doors of the houses on stilts.
func _porches() -> void:
	for e: Dictionary in g.porches:
		var r: Array = e["r"]
		var x0 := float(r[0])
		var y0 := float(r[1])
		var x1 := float(r[2])
		var y1 := float(r[3])
		var h0 := float(e["h0"])
		var h1 := float(e["h1"])
		var m := geo((x0 + x1) * 0.5, (y0 + y1) * 0.5)
		var lo := g.nature((x0 + x1) * 0.5, (y0 + y1) * 0.5) - 0.25
		var north := (g.houses as Array).any(func(h: Array) -> bool: return absf(float(h[3]) - y0) < 0.03 and x0 > float(h[0]) - 1.5 and x1 < float(h[2]) + 1.5)
		var out := y1 if north else y0
		m.day = Night.CLEAR
		if int(e["ax"]) == 0:
			m.box(g.wx(x0), h0 - 0.07, g.wz(y1), g.wx(x1), h0, g.wz(y0), GALV)
			for q in 9:                                             # the grating
				var x := lerpf(x0, x1, (q + 0.5) / 9.0)
				m.box(g.wx(x) - 0.012, h0, g.wz(y1), g.wx(x) + 0.012, h0 + 0.006, g.wz(y0), STEEL, 1)
			solid(x0, y0, lo, x1, y1, h0, "metal")
			var free := x1                                           # the end without steps
			for o: Dictionary in g.porches:
				if int(o["ax"]) == 1 and absf(float(o["r"][1]) - y0) < 0.02 and absf(float(o["r"][0]) - x1) < 0.02:
					free = x0
			for p: Array in [[x0, out, x1, out], [free, y0, free, y1]]:
				_handrail(W(p[0], p[1], h0), W(p[2], p[3], h0), lo)
		else:
			var a := W(x0, y1, h0)
			var b := W(x1, y1, h1)
			var c := W(x1, y0, h1)
			var d := W(x0, y0, h0)
			Ground.draw_steps(m, a, b, c, d, GALV, 0.18, YELLOW, 0.1)
			var dn := Vector3(0, -0.45, 0)
			sol.hull(PackedVector3Array([a, b, c, d, a + dn, b + dn, c + dn, d + dn]), "metal")
			m.tube(W(x0, out, h0 + 0.95), W(x1, out, h1 + 0.95), 0.026, 0.026, 6, YELLOW, true, true)
			for q in 2:
				var x := lerpf(x0, x1, 0.12 + q * 0.76)
				var hh := lerpf(h0, h1, 0.12 + q * 0.76)
				m.box(g.wx(x) - 0.02, hh - 0.1, g.wz(out) - 0.02, g.wx(x) + 0.02, hh + 0.95, g.wz(out) + 0.02, STEEL, 3)
		m.day = Vector2(1.0, 0.0)


func _handrail(a: Vector3, b: Vector3, foot: float) -> void:
	var m := geo(g.px(a.x), g.py(a.z))
	var n := maxi(1, roundi(a.distance_to(b) / 1.1))
	for q in n + 1:
		var p := a.lerp(b, float(q) / n)
		m.box(p.x - 0.022, foot, p.z - 0.022, p.x + 0.022, a.y + 0.98, p.z + 0.022, STEEL, 3)
	for hh: float in [0.48, 0.98]:
		m.tube(a + Vector3(0, hh, 0), b + Vector3(0, hh, 0), 0.026, 0.026, 6, YELLOW, true, true)
	sol.box(minf(a.x, b.x) - 0.03, a.y, minf(a.z, b.z) - 0.03, maxf(a.x, b.x) + 0.03, a.y + 1.0, maxf(a.z, b.z) + 0.03, "metal")


## A covered way from one house to the next: plates outside, boards and lamps inside, round windows, a steep little roof full of snow.
func _halls() -> void:
	for e: Array in plan.get("halls", []):
		var x0 := float(e[0])
		var y0 := float(e[1])
		var x1 := float(e[2])
		var y1 := float(e[3])
		var h := float(e[4])
		var t := int(e[5])
		var cy := (y0 + y1) * 0.5
		var wt := 0.14
		var hi := h + 2.42
		var top := hi + (y1 - y0) * 0.5 * 1.22
		var m := geo((x0 + x1) * 0.5, cy)
		var n: Kit.Geo = halls_in[t]
		var lit := Tube.new()
		var nl := maxi(1, roundi((x1 - x0) / 3.6))
		for q in nl:
			lit.at.append(W(lerpf(x0, x1, (q + 0.5) / nl), cy, hi - 0.2))
		n.lit = lit
		var paint := Kit.C(Kit.METAL, 0.60, 0.26, 0.10)
		var lo := g.nature((x0 + x1) * 0.5, cy) - 0.3
		var boards := Kit.C(Kit.BOARDS, 0.50, 0.41, 0.30)
		var white := Kit.C(Kit.PLAIN, 0.72, 0.72, 0.68)
		var steps := maxi(2, roundi((x1 - x0) / 1.5))
		for q in steps:                                                # inside, in pieces, so the light can fall off
			var a := lerpf(x0, x1, float(q) / steps)
			var b := lerpf(x0, x1, float(q + 1) / steps)
			n.quad(W(a, y1 - wt, h), W(b, y1 - wt, h), W(b, y0 + wt, h), W(a, y0 + wt, h), Vector3.UP, boards)
			n.face(W(a, y0 + wt, h), W(b, y0 + wt, h), W(b, y0 + wt, hi), W(a, y0 + wt, hi), white, Vector3(0, 0, -1))
			n.face(W(a, y1 - wt, h), W(b, y1 - wt, h), W(b, y1 - wt, hi), W(a, y1 - wt, hi), white, Vector3(0, 0, 1))
			n.face(W(a, y0 + wt, hi), W(b, y0 + wt, hi), W(b, y1 - wt, hi), W(a, y1 - wt, hi), white, Vector3.DOWN)
		for l in lit.at:
			n.box(l.x - 0.30, hi - 0.06, l.z - 0.07, l.x + 0.30, hi - 0.01, l.z + 0.07, BULB, 2)
			bulbs.append([l - Vector3(0, 0.5, 0), t, 0.7, 5.0, Night.WARM])
		n.lit = null
		m.day = Night.CLEAR
		for s: float in [-1.0, 1.0]:
			var y := y0 if s < 0.0 else y1
			m.face(W(x0, y, h - 0.25), W(x1, y, h - 0.25), W(x1, y, hi), W(x0, y, hi), paint, Vector3(0, 0, -s))
			m.face(W(x0, y - s * 0.2, lo), W(x1, y - s * 0.2, lo), W(x1, y - s * 0.2, h - 0.2), W(x0, y - s * 0.2, h - 0.2), Kit.C(Kit.PLAIN, 0.05, 0.06, 0.07), Vector3(0, 0, -s))
			for q in steps + 1:
				var x := lerpf(x0, x1, float(q) / steps)
				m.box(g.wx(x) - 0.05, lo, g.wz(y) - 0.05 - s * 0.03, g.wx(x) + 0.05, hi, g.wz(y) + 0.05 - s * 0.03, STEEL, 3)
			for q in nl:                                               # round windows: they glow with the lamps behind them
				var p := W(lerpf(x0, x1, (q + 0.5) / nl), y, h + 1.55)
				m.tube(p + Vector3(0, 0, s * 0.02), p + Vector3(0, 0, -s * 0.05), 0.33, 0.31, 18, STEEL, false, false)
				(lamps3[t] as Kit.Geo).tube(p, p + Vector3(0, 0, -s * 0.025), 0.29, 0.29, 18, Color(0.62, 0.36, 0.15, 13 / 255.0), false, true)
				var pi_ := W(lerpf(x0, x1, (q + 0.5) / nl), y - s * wt, h + 1.55)
				n.lit = lit
				n.tube(pi_, pi_ + Vector3(0, 0, s * 0.02), 0.29, 0.29, 16, Kit.C(Kit.PLAIN, 0.05, 0.09, 0.13), false, true)
				n.lit = null
			var o := 0.22
			var ea := W(x0, y + s * o, hi - o * 1.22)
			var eb := W(x1, y + s * o, hi - o * 1.22)
			var ra := W(x0, cy, top)
			var rb := W(x1, cy, top)
			m.face(ea, eb, rb, ra, STEEL, Vector3(0, -0.2, 0) - Vector3(0, 1, -s))
			m.day = Vector2(1.0, 0.0)
			var rows := []
			for q in 6:
				var f := float(q) / 5.0
				var a := ea.lerp(eb, f)
				var b := ra.lerp(rb, f)
				rows.append(PackedVector3Array([a, a + Vector3(0, 0.12, -s * 0.10), a.lerp(b, 0.15) + Vector3(0, 0.24 * vis.randf_range(0.9, 1.1), 0), a.lerp(b, 0.6) + Vector3(0, 0.22, 0), b + Vector3(0, 0.16, 0)]))
			Night.skin(m, rows, Night.WHITE, Vector3(0, 1, -s))
			Snow.icicles(m, ea, eb, vis, 0.7)
			m.day = Night.CLEAR
			sol.hull(PackedVector3Array([ea, eb, ra, rb, ea + Vector3(0, 0.25, 0), eb + Vector3(0, 0.25, 0), ra + Vector3(0, 0.2, 0), rb + Vector3(0, 0.2, 0)]), "snow")
			solid(x0, minf(y, y - s * wt), h - 0.1, x1, maxf(y, y - s * wt), hi, "metal")
		m.day = Vector2(1.0, 0.0)
		solid(x0, y0 + 0.05, h - 1.2, x1, y1 - 0.05, h, "wood")
		solid(x0, y0, hi, x1, y1, hi + 0.12, "metal")
		take((x0 + x1) * 0.5, cy, maxf(x1 - x0, y1 - y0) * 0.5)


# ================================================================ fence, wall
func _netting(a: Vector3, b: Vector3, h0: float, h1: float, u0: float = 0.0, h0b: float = -9.0) -> void:
	var ln := a.distance_to(b)
	var k := wire.v.size()
	var hb := h0 if h0b < -8.0 else h0b
	wire.quad(a + Vector3(0, h1, 0), b + Vector3(0, h1, 0), b + Vector3(0, hb, 0), a + Vector3(0, h0, 0), (b - a).cross(Vector3.UP).normalized(), Color.WHITE)
	wire.t[k] = Vector2(u0, h1)
	wire.t[k + 1] = Vector2(u0 + ln, h1)
	wire.t[k + 2] = Vector2(u0 + ln, hb)
	wire.t[k + 3] = Vector2(u0, h0)


func _fence_post(p: Vector3) -> void:
	var m := geo(g.px(p.x), g.py(p.z))
	m.day = Night.CLEAR
	m.tube(p - Vector3(0, 0.3, 0), p + Vector3(0, 2.75, 0), 0.036, 0.036, 6, GALV, false, true)
	m.day = Vector2(1.0, 0.0)
	m.dome(p + Vector3(0, 2.74, 0), Vector3(0.07, 0.10, 0.07), 6, 3, Night.WHITE)


func _fence12() -> void:
	var fc: Dictionary = plan["fence"]
	var gp: Array = fc["gap"]
	var gap := Vector2(gp[0], gp[1])
	var half_gap := float(gp[2]) * 0.5
	for l: Array in fc["lines"]:
		for k in range(1, l.size()):
			var a := Vector2(l[k - 1][0], l[k - 1][1])
			var b := Vector2(l[k][0], l[k][1])
			var spans := [[a, b]]
			var c := Geometry2D.get_closest_point_to_segment(gap, a, b)
			if c.distance_to(gap) < 0.1:
				var d := (b - a).normalized()
				spans = [[a, gap - d * half_gap], [gap + d * half_gap, b]]
			for s: Array in spans:
				_fence_run(s[0], s[1])
	var x := gap.x                                                     # somebody cut it and bent it back; there's a rag on the wire
	for s: float in [-1.0, 1.0]:
		var p := W(x + s * half_gap, gap.y, g.ground(x + s * half_gap, gap.y))
		_netting(p, p + Vector3(s * 0.15, 0, 0.75), 0.15, 2.0, 0.0, 0.5)
		geo(x, gap.y, true).hanging(p + Vector3(0, 1.9, 0.03), p + Vector3(s * -0.34, 1.86, 0.10), Vector3(0, -0.42, 0), Kit.C(Kit.CLOTH, 0.80, 0.42, 0.06))
	geo(x, gap.y).tube(W(x - half_gap, gap.y, g.ground(x, gap.y) + 2.55), W(x + half_gap, gap.y, g.ground(x, gap.y) + 2.55), 0.022, 0.022, 5, GALV, false, false)


func _fence_run(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 3.0))
	var pts := PackedVector3Array()
	for q in n + 1:
		var p := a.lerp(b, float(q) / n)
		pts.append(W(p.x, p.y, g.ground(p.x, p.y)))
	for q in n:
		var pa := pts[q]
		var pb := pts[q + 1]
		_fence_post(pa)
		if q == n - 1:
			_fence_post(pb)
		_netting(pa, pb, -0.05, 2.55, q * 3.0)
		geo(g.px(pa.x), g.py(pa.z)).tube(pa + Vector3(0, 2.55, 0), pb + Vector3(0, 2.55, 0), 0.022, 0.022, 5, GALV, false, false)
		var d := pb - pa
		walls.append([(pa + pb) * 0.5 + Vector3(0, 2.4, 0), Vector3(0.16, 7.0 + absf(d.y), Vector2(d.x, d.z).length() + 0.12), atan2(d.x, d.z)])
		take(g.px((pa.x + pb.x) * 0.5), g.py((pa.z + pb.z) * 0.5), 0.35)
		take(g.px(pa.x), g.py(pa.z), 0.35)
	var from := 0
	while from < n:                                                    # snow has blown against it here and there
		var to := mini(from + 2 + rng.randi() % 3, n)
		if rng.randf() < 0.55 and to - from >= 2:
			Night.heap(geo(g.px(pts[from].x), g.py(pts[from].z)), pts.slice(from, to + 1), 1.5, rng.randf_range(0.30, 0.55), rng)
		from = to


## The concrete wall between the lab's yard and the shore, but for the piece that will break (place_lightsout_walls.gd).
func _shore_wall() -> void:
	var e: Dictionary = plan["shore_wall"]
	var x := float(e["x"])
	var high := float(e["high"])
	var gp: Array = e["gap"]
	place = "the lab yard"
	for s: Array in [[float(e["from"]), float(gp[0]) - float(gp[1]) * 0.5], [float(gp[0]) + float(gp[1]) * 0.5, float(e["to"])]]:
		var n := maxi(1, roundi((float(s[1]) - float(s[0])) / 4.0))
		for q in n:
			var a := lerpf(s[0], s[1], float(q) / n)
			var b := lerpf(s[0], s[1], float(q + 1) / n)
			var h := g.ground(x, (a + b) * 0.5)
			bx(x - 0.25, a, h - 0.6, x + 0.25, b, h + high, CONC, "concrete", Kit.SKIP_BOTTOM)
			geo(x, a).day = Night.CLEAR
			for y: float in [a + 0.12, b - 0.12]:
				bx(x - 0.36, y - 0.12, h - 0.4, x + 0.36, y + 0.12, h + high - 0.5, CONC, "", Kit.SKIP_BOTTOM)
			glow.box(g.wx(x) - 0.262, h + 1.5, g.wz(b - 0.5), g.wx(x) + 0.262, h + 1.58, g.wz(a + 0.5), Night.PAINT_GLOW)      # luminous paint: here's the wall
			geo(x, a).day = Vector2(1.0, 0.0)
			cover(x, (a + b) * 0.5, h, Vector3(0.7, high, b - a), 0.0)
			take(x, (a + b) * 0.5, 1.6)
		var pts := PackedVector3Array()
		var m := maxi(3, roundi((float(s[1]) - float(s[0])) / 1.6))
		for q in m + 1:
			var y := lerpf(s[0], s[1], float(q) / m)
			pts.append(W(x, y, g.ground(x, y) + high - 0.03))
		Night.heap(geo(x, s[0]), pts, 0.80, 0.26, rng)


# ================================================================ towers, generators
## A lattice mast with a searchlight on it (the lamp and its beam move: place_lightsout_life.gd).
func _towers() -> void:
	for e: Array in plan.get("searchlights", []):
		var x := float(e[0])
		var y := float(e[1])
		var c := W(x, y, g.ground(x, y))
		var m := geo(x, y)
		place = g.place_at(x, y)
		take(x, y, 1.7)
		var from := mark()
		m.day = Night.CLEAR
		var r0 := 1.05
		var r1 := 0.62
		for q in 4:
			var s := Vector3(1.0 if q in [0, 1] else -1.0, 0, 1.0 if q in [0, 3] else -1.0)
			var s2 := Vector3(1.0 if (q + 1) % 4 in [0, 1] else -1.0, 0, 1.0 if (q + 1) % 4 in [0, 3] else -1.0)
			m.tube(c + s * r0 - Vector3(0, 0.3, 0), c + s * r1 + Vector3(0, TOWER_H, 0), 0.06, 0.05, 7, GALV, false, true)
			m.box(c.x + s.x * r0 - 0.24, c.y - 0.3, c.z + s.z * r0 - 0.24, c.x + s.x * r0 + 0.24, c.y + 0.12, c.z + s.z * r0 + 0.24, CONC, 1)
			for k in 5:
				var t0 := k / 5.0
				var t1 := (k + 1) / 5.0
				var a := c + s * lerpf(r0, r1, t0) + Vector3(0, TOWER_H * t0, 0)
				var b := c + s2 * lerpf(r0, r1, t1) + Vector3(0, TOWER_H * t1, 0)
				m.tube(a, b, 0.026, 0.026, 5, GALV, false, false)
				m.tube(c + s * lerpf(r0, r1, t1) + Vector3(0, TOWER_H * t1, 0), b, 0.026, 0.026, 5, GALV, false, false)
			sol.cbox(c + s * (r0 - 0.07) + Vector3(0, 1.3, 0), Vector3(0.26, 3.0, 0.26), 0.0, "metal")
		m.box(c.x - 1.0, c.y + TOWER_H - 0.06, c.z - 1.0, c.x + 1.0, c.y + TOWER_H, c.z + 1.0, STEEL)
		for hh: float in [0.45, 0.85]:
			for q in 4:
				var a := Basis(Vector3.UP, q * PI * 0.5) * Vector3(-1.0, 0, 1.0)
				var b := Basis(Vector3.UP, q * PI * 0.5) * Vector3(1.0, 0, 1.0)
				m.tube(c + a + Vector3(0, TOWER_H + hh, 0), c + b + Vector3(0, TOWER_H + hh, 0), 0.022, 0.022, 5, YELLOW, false, false)
				m.tube(c + a + Vector3(0, TOWER_H, 0), c + a + Vector3(0, TOWER_H + 0.87, 0), 0.026, 0.026, 5, YELLOW, false, true)
		m.day = Vector2(1.0, 0.0)
		cover_boxes.append([c, Vector3(2.4, 1.2, 2.4), 0.0, place])
		breakable(from, "steel_tower", {"legs": TOWER_H, "name": "the searchlight tower", "beam": beams.size()})
		beams.append({"at": c + Vector3(0, TOWER_H + 0.75, 0), "third": int(e[2]), "yaw": -deg_to_rad(float(e[3])), "swing": deg_to_rad(float(e[4])), "far": float(e[5]), "speed": float(e[6]), "t": x * 0.7 + y, "broken": false})


## Each stands under a little roof of its own: a long green engine in a cage, pipes, a drum of cable, a big number.
func _generators() -> void:
	var k := 0
	for e: Array in plan["generators"]:
		k += 1
		var x := float(e[0])
		var y := float(e[1])
		var yaw := -deg_to_rad(float(e[2]))
		var t := int(e[3])
		var c := W(x, y, g.ground(x, y))
		var bs := B3(yaw)
		var m := geo(x, y)
		place = g.place_at(x, y)
		m.day = Vector2(0.72, 0.0)
		var green := Kit.C(Kit.METAL, 0.13, 0.36, 0.26)
		tb(m, c, bs, -2.3, -0.2, -1.05, 2.3, 0.07, 1.05, CONC)
		tb(m, c, bs, -1.9, 0.07, -0.70, 1.9, 1.75, 0.70, green)
		for s: float in [-1.0, 1.0]:                                   # louvres
			for q in 7:
				m.obox(Transform3D(bs * Basis(Vector3(1, 0, 0), s * 0.5), c + bs * Vector3(-0.75, 0.55 + q * 0.15, s * 0.72)), Vector3(1.7, 0.10, 0.03), STEEL, 0)
			tb(m, c, bs, 0.55, 0.45, s * 0.70 - 0.02, 1.60, 1.50, s * 0.70 + 0.02, Kit.C(Kit.METAL, 0.17, 0.44, 0.32), 0)
			tb(m, c, bs, 0.75, 1.10, s * 0.73 - 0.015, 1.15, 1.36, s * 0.73 + 0.015, Kit.C(Kit.PLAIN, 0.05, 0.06, 0.06), 0)
			tb(lamps3[t], c, bs, 0.79, 1.14, s * 0.75 - 0.012, 1.11, 1.32, s * 0.75 + 0.012, Color(0.14, 0.80, 0.42, 13 / 255.0), 0)
			for q in 3:
				tb(lamps3[t], c, bs, 1.26 + q * 0.11, 1.18, s * 0.73 - 0.02, 1.33 + q * 0.11, 1.25, s * 0.73 + 0.02, [Color(0.10, 0.85, 0.30, 13 / 255.0), Color(0.95, 0.66, 0.12, 13 / 255.0), Color(0.10, 0.85, 0.30, 13 / 255.0)][q], 0)
			labels.append([str(k), c + bs * Vector3(0.32, 1.02, s * 0.735), bs * Vector3(0, 0, s), 0.62, Color(0.86, 0.80, 0.52)])
		m.tube(c + bs * Vector3(-1.45, 1.75, 0), c + bs * Vector3(-1.45, 3.35, 0), 0.10, 0.10, 10, STEEL, false, true)
		m.tube(c + bs * Vector3(-1.45, 3.35, 0), c + bs * Vector3(-1.45, 3.55, 0), 0.17, 0.15, 10, STEEL, true, false)
		smoke.append([c + bs * Vector3(-1.45, 3.6, 0), 0.55, t])
		for s: float in [-1.0, 1.0]:                                   # the roof on four posts
			for z: float in [-1.0, 1.0]:
				tb(m, c, bs, s * 2.15 - 0.05, 0.07, z * 0.95 - 0.05, s * 2.15 + 0.05, 2.55, z * 0.95 + 0.05, YELLOW, 3)
		m.day = Night.CLEAR
		tb(m, c, bs, -2.45, 2.55, -1.25, 2.45, 2.63, 1.25, STEEL, 0)
		m.day = Vector2(1.0, 0.0)
		var pts := PackedVector3Array()
		for q in 5:
			pts.append(c + bs * Vector3(lerpf(-2.35, 2.35, q / 4.0), 2.60, 0))
		Night.heap(m, pts, 2.3, 0.34, rng)
		m.tube(c + bs * Vector3(2.75, 0.45, -0.5), c + bs * Vector3(2.75, 0.45, 0.4), 0.30, 0.30, 14, BLACK, false, false)      # a drum of cable
		for z: float in [-0.52, 0.42]:
			m.tube(c + bs * Vector3(2.75, 0.45, z), c + bs * Vector3(2.75, 0.45, z + 0.06), 0.46, 0.46, 14, OAK, true, true)
		sol.cbox(c + Vector3(0, 0.88, 0), Vector3(3.9, 1.8, 1.45), yaw, "metal")
		sol.cbox(c - Vector3(0, 0.13, 0), Vector3(4.6, 0.40, 2.1), yaw, "concrete")
		sol.cbox(c + bs * Vector3(2.75, 0.45, 0), Vector3(0.9, 0.95, 1.0), yaw, "wood")
		cover_boxes.append([c, Vector3(4.6, 1.75, 2.1), yaw, place])
		take(x, y, 2.2)
		for s: float in [-1.6, 1.6, 2.7]:
			var p := c + bs * Vector3(s, 0, 0)
			take(g.px(p.x), g.py(p.z), 1.3)
		bulbs.append([c + bs * Vector3(0.4, 2.35, 1.3), t, 1.0, 7.0, Night.WARM])
		tb(lamps3[t], c, bs, 0.1, 2.44, 0.98, 0.7, 2.52, 1.10, BULB, 0)


# ================================================================ where you come from, and who waits there
## The submarine's tower, up through a metre of ice: slabs thrown aside, a warm light in the hatch, a rope ladder.
func _submarine() -> void:
	var e: Array = plan["sub"]
	var x := float(e[0])
	var y := float(e[1])
	var yaw := -deg_to_rad(float(e[2]))
	var bs := B3(yaw)                                                   # its bow points to -Z of bs
	var c := W(x, y, 0.0)
	var m := geo(x, y)
	place = "the ice"
	m.day = Night.CLEAR
	var rows := []
	for k in 7:                                                        # the tower: a drop seen from above, leaning in a little
		var t := k / 6.0
		var h := lerpf(-0.6, 4.5, t)
		var s := lerpf(1.0, 0.90, t) if k < 6 else 0.80
		var row := PackedVector3Array()
		for q in 25:
			var a := q * TAU / 24.0
			var z := -cos(a) * 4.1
			var w := sin(a) * 1.18 * (1.0 - 0.32 * smooth_(0.0, 4.1, z))
			row.append(c + bs * Vector3(w * s, h, z * s))
		rows.append(row)
	var sk := Kit.Geo.new()
	sk.day = Night.CLEAR
	Night.skin(sk, rows, BLACKBOAT, Vector3.UP)
	_outwards(sk, c)
	_add_to(m, sk)
	var lid := rows[6] as PackedVector3Array
	for q in 24:
		m.tri(lid[q], lid[q + 1], c + Vector3(0, 4.52, 0), Vector3.UP, BLACKBOAT)
	for s: float in [-1.0, 1.0]:                                        # wings
		var a := c + bs * Vector3(s * 0.9, 2.7, -1.5)
		var pts := [a + bs * Vector3(0, 0, -0.7), a + bs * Vector3(s * 2.0, 0, -0.35), a + bs * Vector3(s * 2.0, 0, 0.45), a + bs * Vector3(0, 0, 0.9)]
		for z: float in [1.0, -1.0]:
			var o := Vector3(0, 0.07 * z, 0)
			m.face((pts[0] as Vector3) + o, (pts[1] as Vector3) + o * 0.4, (pts[2] as Vector3) + o * 0.4, (pts[3] as Vector3) + o, BLACKBOAT, Vector3(0, z, 0))
		for q in 3:
			var p: Vector3 = pts[q]
			var p2: Vector3 = pts[q + 1]
			m.face(p + Vector3(0, 0.05, 0), p2 + Vector3(0, 0.05, 0), p2 - Vector3(0, 0.05, 0), p - Vector3(0, 0.05, 0), BLACKBOAT, ((p + p2) * 0.5 - a) * Vector3(1, 0, 1))
		sol.cbox(a + bs * Vector3(s * 1.0, 0, 0.05), Vector3(2.0, 0.2, 1.3), yaw, "metal")
	for q in 5:                                                         # marks: how deep she lies
		for s: float in [-1.0, 1.0]:
			tb(m, c, bs, s * 1.10 - 0.05, 0.55 + q * 0.55, -0.12, s * 1.10 + 0.05, 0.61 + q * 0.55, 0.12, Kit.C(Kit.PLAIN, 0.72, 0.74, 0.72), 0)
	for p: Array in [[-0.25, -1.2, 2.3, 0.10], [0.28, -0.6, 1.7, 0.075], [0.0, 0.4, 2.9, 0.035]]:      # periscopes, an aerial
		var a := c + bs * Vector3(p[0], 4.5, p[1])
		m.tube(a, a + Vector3(0, p[2], 0), p[3], float(p[3]) * 0.85, 9, GALV, false, true)
		if float(p[3]) > 0.05:
			tb(m, a + Vector3(0, float(p[2]), 0), bs, -0.12, -0.05, -0.16, 0.12, 0.22, 0.12, STEEL, 0)
	# the hatch stands open on top, light comes out of it; and a little door in the side with a rope ladder
	var top := c + bs * Vector3(0, 4.5, 1.7)
	m.tube(top, top + Vector3(0, 0.22, 0), 0.52, 0.52, 18, STEEL, false, false)
	glow.tube(top + Vector3(0, 0.05, 0), top + Vector3(0, 0.12, 0), 0.47, 0.47, 18, Color(0.95, 0.60, 0.26, 13 / 255.0), false, true)
	m.tube(top + bs * Vector3(0, 0.62, 0.62), top + bs * Vector3(0, 0.62, 0.70), 0.52, 0.52, 18, STEEL, true, true)
	bulbs.append([top + Vector3(0, 0.8, 0), -1, 1.0, 7.0, Night.WARM])
	var side := c + bs * Vector3(1.10, 0, 0.9)
	tb(m, side, bs, -0.04, 0.35, -0.48, 0.10, 2.15, 0.48, STEEL, 0)
	tb(glow, side, bs, 0.09, 0.45, -0.38, 0.115, 2.05, 0.38, Color(0.80, 0.46, 0.18, 13 / 255.0), 0)
	tb(m, side, bs, 0.02, 0.35, 0.50, 0.95, 2.15, 0.58, BLACKBOAT, 0)
	bulbs.append([side + bs * Vector3(1.6, 1.7, 0), -1, 1.5, 9.0, Night.WARM])
	labels.append(["12", c + bs * Vector3(1.15, 3.45, 0.2), bs * Vector3(1, 0, 0), 1.0, Color(0.74, 0.78, 0.78)])
	labels.append(["12", c + bs * Vector3(-1.15, 3.45, 0.2), bs * Vector3(-1, 0, 0), 1.0, Color(0.74, 0.78, 0.78)])
	m.day = Vector2(1.0, 0.0)
	Night.heap(m, PackedVector3Array([c + bs * Vector3(0, 4.46, -3.2), c + bs * Vector3(0.1, 4.46, -2.6), c + bs * Vector3(0, 4.46, -1.7)]), 1.1, 0.25, rng)
	sol.cbox(c + Vector3(0, 2.2, 0), Vector3(2.35, 5.2, 5.4), yaw, "metal")
	sol.cbox(c + bs * Vector3(0, 2.2, -3.2), Vector3(1.5, 5.2, 1.4), yaw, "metal")
	sol.cbox(c + bs * Vector3(0, 2.2, 3.2), Vector3(1.2, 5.2, 1.4), yaw, "metal")
	cover_boxes.append([c, Vector3(2.6, 3.0, 7.6), yaw, place])
	for q in 9:                                                         # the ice she came through (not where you get off)
		var a := q * TAU / 9.0 + 0.2
		var p := Vector3(sin(a) * 3.0, 0, -cos(a) * 5.7)
		if p.x > 0.8 and p.z > -2.6 and p.z < 4.4:
			continue
		var w := c + bs * p
		var out := (bs * p).normalized()
		var ax := Vector3.UP.cross(out).normalized()
		for s in 2:
			var bb := Basis(ax, -rng.randf_range(0.35, 0.85)) * Basis(Vector3.UP, rng.randf() * TAU)
			Night.slab(m, Transform3D(bb, w + out * s * 0.7 + Vector3(0, 0.22 + 0.18 * s, 0)), Vector3(rng.randf_range(1.8, 2.8), 0.34, rng.randf_range(1.6, 2.5)), rng)
		sol.cbox(w + out * 0.3 + Vector3(0, 0.42, 0), Vector3(2.3, 1.05, 1.5), atan2(out.x, out.z), "snow")
		cover_boxes.append([w + out * 0.3, Vector3(2.4, 0.95, 1.6), atan2(out.x, out.z), place])
		take(g.px(w.x), g.py(w.z), 1.5)
	for z: float in [-3.4, 0.0, 3.4]:
		var p := c + bs * Vector3(0, 0, z)
		take(g.px(p.x), g.py(p.z), 1.7)


## A skin is drawn from the side its middle looks at; round a tower that's only half of it. This turns all of it to look away from c.
static func _outwards(m: Kit.Geo, c: Vector3) -> void:
	var ns := m.n
	var ix := m.i
	for k in ns.size():
		if ns[k].dot((m.v[k] - c) * Vector3(1, 0, 1)) < 0.0:
			ns[k] = -ns[k]
	for k in range(0, ix.size(), 3):
		var a := m.v[ix[k]]
		var nn := (m.v[ix[k + 2]] - a).cross(m.v[ix[k + 1]] - a)
		if nn.dot((a - c) * Vector3(1, 0, 1)) < 0.0:
			var t := ix[k + 1]
			ix[k + 1] = ix[k + 2]
			ix[k + 2] = t
	m.n = ns
	m.i = ix


static func _add_to(m: Kit.Geo, more: Kit.Geo) -> void:
	var base := m.v.size()
	m.v.append_array(more.v)
	m.n.append_array(more.n)
	m.c.append_array(more.c)
	m.t.append_array(more.t)
	for k in more.i:
		m.i.append(base + k)


## Snowball lives here: a hollow in a drift with straw in it, a bucket of fish, and a board somebody has painted.
func _den() -> void:
	var e: Array = plan["den"]
	var x := float(e[0])
	var y := float(e[1])
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	place = "Snowball's den"
	var pts := PackedVector3Array()
	for k in 15:                                                        # a wall of snow round it, open to the south-east
		var a := lerpf(-0.10, TAU - 1.65, k / 14.0)
		var p := c + Vector3(cos(a), 0, -sin(a)) * 3.5
		p.y = g.ground(g.px(p.x), g.py(p.z)) - 0.1
		pts.append(p)
	Night.heap(m, pts, 2.6, 2.0, rng)
	for k in range(1, 14, 2):
		var p := pts[k]
		var d := pts[k + 1] - pts[k - 1]
		var yaw := atan2(-d.z, d.x)
		sol.cbox(p + Vector3(0, 0.8, 0), Vector3(Vector2(d.x, d.z).length() + 0.25, 1.9, 1.35), yaw, "snow")
		cover_boxes.append([p, Vector3(1.6, 1.75, 1.6), yaw, place])
	take(x, y, 4.9)
	for k in 40:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.5
		geo(x, y, true).obox(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), c + Vector3(cos(a) * r, 0.03, sin(a) * r)), Vector3(0.5, 0.03, 0.04), Rooms.STRAW, 1)
	var b := c + Vector3(1.3, 0, -1.5)
	m.tube(b, b + Vector3(0, 0.34, 0), 0.15, 0.19, 12, STEEL, false, false)
	for q in 5:
		m.dome(b + Vector3(0.05 * sin(q * 2.0), 0.36, 0.05 * cos(q * 2.0)), Vector3(0.05, 0.16, 0.06), 7, 4, Kit.C(Kit.PLAIN, 0.44, 0.54, 0.60), -1.0)
	var s := W(x + 3.9, y - 2.5, g.ground(x + 3.9, y - 2.5))
	m.box(s.x - 0.04, s.y - 0.2, s.z - 0.04, s.x + 0.04, s.y + 1.35, s.z + 0.04, TIMBER, 1)
	m.obox(Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3(0, 0, 1), 0.04), s + Vector3(0, 1.2, 0)), Vector3(1.75, 0.46, 0.04), Kit.C(Kit.PAINT, 0.10, 0.26, 0.38), 0)
	var look := Basis(Vector3.UP, 0.7) * Vector3(0, 0, 1)
	labels.append(["SNOWBALL", s + Vector3(0, 1.2, 0) + look * 0.035, look, 0.30, Color(0.92, 0.94, 0.90)])
	take(x + 3.9, y - 2.5, 0.4)


# ================================================================ lamps along the lanes
func _street_lamps() -> void:
	for e: Array in plan.get("lamps", []):
		var x := float(e[0])
		var y := float(e[1])
		var t := int(e[2])
		var c := W(x, y, g.ground(x, y))
		var m := geo(x, y)
		m.day = Night.CLEAR
		m.tube(c - Vector3(0, 0.2, 0), c + Vector3(0, 0.5, 0), 0.11, 0.09, 8, STEEL, false, true)
		m.tube(c + Vector3(0, 0.5, 0), c + Vector3(0, 4.3, 0), 0.055, 0.045, 7, STEEL, false, true)
		m.tube(c + Vector3(0, 4.3, 0), c + Vector3(0, 4.42, 0), 0.34, 0.30, 12, STEEL, true, true)
		m.day = Vector2(1.0, 0.0)
		m.dome(c + Vector3(0, 4.40, 0), Vector3(0.33, 0.22, 0.33), 10, 3, Night.WHITE)
		(lamps3[t] as Kit.Geo).dome(c + Vector3(0, 4.27, 0), Vector3(0.17, 0.14, 0.17), 9, 5, BULB if e.size() <= 3 else Color(0.80, 0.93, 1.0, 13 / 255.0), -PI * 0.5)
		solid(x - 0.08, y - 0.08, c.y - 0.2, x + 0.08, y + 0.08, c.y + 4.2, "metal")
		_mound(x, y, 0.55, 0.22)
		bulbs.append([c + Vector3(0, 3.95, 0), t, 1.7, 12.5, Night.COOL if e.size() > 3 else Night.WARM])
		halos.append([c + Vector3(0, 4.22, 0), t, 1.9, 1.0 if e.size() > 3 else 0.0])


# ================================================================ snow beside the lanes, and single things
func _banks() -> void:
	for p: Dictionary in g.paths:
		if not p.get("banks", false):
			continue
		var hw := float(p["w"]) * 0.5
		var s := 3.0
		while s < float(p["len"]) - 3.0:
			for side: float in [-1.0, 1.0]:
				if rng.randf() < 0.62:
					_snow_wall(p, s, side * (hw + 0.75), 3.0 + rng.randf() * 0.6)
			s += 6.4


func thing(kind: String, x: float, y: float, yaw: float) -> void:
	match kind:
		"slab":
			if clear_of(x, y, 0.8):
				_slabs(x, y, yaw, 2.8)
		"snowman": _snowman(x, y, yaw)
		"snowcat": _cat(x, y, yaw)
		"container": _container(x, y, yaw)
		"dish": _dish(x, y, yaw)
		"pennants": _pennants(x, y, yaw)
		"fishrack": _fishrack(x, y, yaw)
		"boat_up": _boat_up(x, y, yaw)
		_: super.thing(kind, x, y, yaw)


## Somebody on guard was bored: a snowman with one of their helmets.
func _snowman(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.6):
		return
	take(x, y, 0.8)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := B3(-yaw)
	m.dome(c + Vector3(0, 0.42, 0), Vector3(0.62, 0.55, 0.62), 14, 9, Night.WHITE, -1.1)
	m.dome(c + Vector3(0, 1.10, 0), Vector3(0.45, 0.42, 0.45), 13, 8, Night.WHITE, -1.3)
	m.dome(c + Vector3(0, 1.62, 0), Vector3(0.31, 0.30, 0.31), 12, 8, Night.WHITE, -1.4)
	m.day = Night.CLEAR
	m.dome(c + Vector3(0, 1.72, 0.0), Vector3(0.35, 0.28, 0.37), 12, 4, Kit.C(Kit.PLAIN, 0.17, 0.20, 0.18), 0.0)
	for s: float in [-0.11, 0.11]:
		m.dome(c + bs * Vector3(s, 1.66, -0.28), Vector3(0.036, 0.036, 0.03), 6, 4, BLACK, -PI * 0.5)
	m.tube(c + bs * Vector3(0, 1.58, -0.29), c + bs * Vector3(0.02, 1.56, -0.58), 0.045, 0.006, 7, ORANGE)
	for q in 3:
		m.dome(c + bs * Vector3(0, 0.95 + q * 0.17, -0.42 + absf(q - 1.0) * 0.02), Vector3(0.032, 0.032, 0.03), 6, 4, BLACK, -PI * 0.5)
	for s: float in [-1.0, 1.0]:
		var a := c + bs * Vector3(s * 0.40, 1.18, 0)
		var b := c + bs * Vector3(s * 0.98, 1.46, -0.12)
		m.tube(a, b, 0.022, 0.014, 5, OAK, false, true)
		for f: float in [-0.10, 0.05, 0.16]:
			m.tube(a.lerp(b, 0.85), b + bs * Vector3(s * 0.12, f, 0.02), 0.010, 0.005, 4, OAK, false, true)
	m.tube(c + Vector3(0, 1.36, 0), c + Vector3(0, 1.45, 0), 0.30, 0.30, 12, Kit.C(Kit.CLOTH, 0.62, 0.14, 0.08), true, true)
	m.day = Vector2(1.0, 0.0)
	sol.cbox(c + Vector3(0, 0.9, 0), Vector3(0.95, 1.9, 0.95), 0.0, "snow")
	cover_boxes.append([c, Vector3(1.1, 1.75, 1.1), 0.0, place])


func _cat(x: float, y: float, yaw: float) -> void:
	take(x, y, 3.2)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.day = Night.CLEAR
	House12.snowcat(m, Transform3D(B3(-yaw), c), Kit.C(Kit.METAL, 0.66, 0.15, 0.08) if rng.randf() < 0.5 else Kit.C(Kit.METAL, 0.12, 0.34, 0.46))
	m.day = Vector2(1.0, 0.0)
	Night.heap(m, PackedVector3Array([c + B3(-yaw) * Vector3(0, 2.60, -1.95), c + B3(-yaw) * Vector3(0, 2.61, -1.2), c + B3(-yaw) * Vector3(0, 2.60, 0.1)]), 1.7, 0.24, rng)
	Night.heap(m, PackedVector3Array([c + B3(-yaw) * Vector3(0, 1.22, 0.4), c + B3(-yaw) * Vector3(0, 1.22, 1.3), c + B3(-yaw) * Vector3(0, 1.22, 2.3)]), 1.6, 0.26, rng)
	sol.cbox(c + B3(-yaw) * Vector3(0, 0.62, -0.1), Vector3(3.8, 1.3, 4.8), -yaw, "metal")
	sol.cbox(c + B3(-yaw) * Vector3(0, 1.9, -0.9), Vector3(1.9, 1.5, 2.0), -yaw, "metal")
	sol.cbox(c + B3(-yaw) * Vector3(0, 0.55, -3.0), Vector3(3.9, 1.1, 0.4), -yaw, "metal")
	cover_boxes.append([c, Vector3(3.8, 1.25, 6.2), -yaw, place])


## A steel box as ships carry them, no company's name on it.
func _container(x: float, y: float, yaw: float) -> void:
	take(x, y, 2.4)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := B3(-yaw)
	for s: float in [-2.0, 2.0]:
		var p := c + bs * Vector3(0, 0, s)
		take(g.px(p.x), g.py(p.z), 1.5)
	var col: Color = [Kit.C(Kit.METAL, 0.10, 0.32, 0.42), Kit.C(Kit.METAL, 0.60, 0.22, 0.08), Kit.C(Kit.METAL, 0.56, 0.52, 0.42)][rng.randi() % 3]
	m.day = Night.CLEAR
	tb(m, c, bs, -1.18, 0.05, -2.98, 1.18, 2.50, 2.98, col, 0)
	for s: float in [-1.0, 1.0]:
		for q in 15:
			tb(m, c, bs, s * 1.20 - 0.03, 0.18, -2.85 + q * 0.395, s * 1.20 + 0.03, 2.40, -2.66 + q * 0.395, col, 0)
		for z: float in [-1.0, 1.0]:
			tb(m, c, bs, s * 1.17 - 0.07, 0.0, z * 2.97 - 0.07, s * 1.17 + 0.07, 2.56, z * 2.97 + 0.07, STEEL, 0)
	for q in 4:
		m.tube(c + bs * Vector3(-0.85 + q * 0.57, 0.15, 3.02), c + bs * Vector3(-0.85 + q * 0.57, 2.45, 3.02), 0.022, 0.022, 5, GALV, true, true)
	m.day = Vector2(1.0, 0.0)
	Night.heap(m, PackedVector3Array([c + bs * Vector3(0, 2.46, -2.9), c + bs * Vector3(0, 2.46, -2.2), c + bs * Vector3(0, 2.46, 0), c + bs * Vector3(0, 2.46, 2.2), c + bs * Vector3(0, 2.46, 2.9)]), 2.3, 0.36, rng)
	sol.cbox(c + Vector3(0, 1.26, 0), Vector3(2.44, 2.55, 6.06), -yaw, "metal")
	cover_boxes.append([c, Vector3(2.44, 2.5, 6.06), -yaw, place])


## A dish that listens to the sky.
func _dish(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.8)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := B3(-yaw)
	m.day = Night.CLEAR
	tb(m, c, bs, -0.9, -0.2, -0.9, 0.9, 0.35, 0.9, CONC)
	m.tube(c + Vector3(0, 0.35, 0), c + Vector3(0, 2.1, 0), 0.22, 0.17, 12, GALV, false, true)
	var tilt := bs * Basis(Vector3(1, 0, 0), 0.75)
	var mid := c + Vector3(0, 2.5, 0)
	var white := Kit.C(Kit.PLAIN, 0.74, 0.77, 0.79)
	var last := []
	for k in 5:
		var r := k / 4.0 * 1.75
		var row := []
		for q in 19:
			var a := q * TAU / 18.0
			row.append(mid + tilt * Vector3(cos(a) * r, sin(a) * r, -r * r * 0.17))
		if last:
			for q in 18:
				for z: float in [1.0, -1.0]:
					m.face(last[q], last[q + 1], row[q + 1], row[q], white, tilt * Vector3(0, 0, -z))
		last = row
	var tip := mid + tilt * Vector3(0, 0, -1.35)
	for q in 3:
		var a := q * TAU / 3.0 + 0.5
		m.tube(mid + tilt * Vector3(cos(a) * 1.3, sin(a) * 1.3, -0.29), tip, 0.02, 0.02, 5, STEEL)
	m.dome(tip, Vector3(0.11, 0.11, 0.11), 8, 5, STEEL, -PI * 0.5)
	m.day = Vector2(1.0, 0.0)
	sol.cbox(c + Vector3(0, 0.1, 0), Vector3(1.8, 0.6, 1.8), -yaw, "concrete")
	sol.cbox(c + Vector3(0, 1.6, 0), Vector3(0.6, 2.8, 0.6), -yaw, "metal")
	cover_boxes.append([c, Vector3(1.6, 1.6, 1.6), -yaw, place])


## A pole with coloured pennants down to the snow, for whoever comes home in the dark.
func _pennants(x: float, y: float, yaw: float) -> void:
	take(x, y, 0.4)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.day = Night.CLEAR
	m.tube(c - Vector3(0, 0.3, 0), c + Vector3(0, 7.0, 0), 0.07, 0.045, 8, GALV, false, true)
	m.day = Vector2(1.0, 0.0)
	solid(x - 0.08, y - 0.08, c.y, x + 0.08, y + 0.08, c.y + 4.0, "metal")
	for s in 2:
		var a := yaw + s * PI
		var foot := c + Vector3(cos(a), 0, sin(a)) * 5.5
		foot.y = g.ground(g.px(foot.x), g.py(foot.z)) + 2.3
		var top := c + Vector3(0, 6.9, 0)
		var last := top
		for q in range(1, 10):
			var t := q / 9.0
			var p := top.lerp(foot, t) - Vector3(0, sin(t * PI) * 0.45, 0)
			m.tube(last, p, 0.008, 0.008, 4, STEEL, false, false)
			if q < 9:
				geo(x, y, true).hanging(last.lerp(p, 0.15), last.lerp(p, 0.75), Vector3(0, -0.42, 0), Kit.CK(Kit.CLOTH, [Color(0.78, 0.36, 0.06), Color(0.80, 0.78, 0.70), Color(0.10, 0.36, 0.52)][q % 3]), 1)
			last = p
		m.tube(last - Vector3(0, 2.6, 0), last, 0.03, 0.03, 6, TIMBER)
		take(g.px(last.x), g.py(last.z), 0.3)


## Fish drying in the wind: Snowball looks at it a lot.
func _fishrack(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 1.5):
		return
	take(x, y, 1.9)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := B3(-yaw)
	m.day = Night.CLEAR
	for s: float in [-1.6, 1.6]:
		for z: float in [-1.0, 1.0]:
			m.tube(c + bs * Vector3(s, -0.2, z * 0.8), c + bs * Vector3(s, 2.35, -z * 0.12), 0.05, 0.045, 6, TIMBER, false, true)
		sol.cbox(c + bs * Vector3(s, 1.0, 0), Vector3(0.2, 2.2, 1.5), -yaw, "wood")
	for h: float in [1.35, 2.18]:
		m.tube(c + bs * Vector3(-1.8, h, 0), c + bs * Vector3(1.8, h, 0), 0.04, 0.04, 6, TIMBER, true, true)
		for q in 9:
			var p := c + bs * Vector3(-1.4 + q * 0.35, h - 0.30, 0.02 * sin(q * 3.0))
			geo(x, y, true).dome(p, Vector3(0.05, 0.26, 0.085), 7, 5, Kit.C(Kit.PLAIN, 0.48 + 0.05 * (q % 3), 0.52, 0.54), -PI * 0.5)
	m.day = Vector2(1.0, 0.0)
	cover_boxes.append([c, Vector3(3.4, 1.0, 1.6), -yaw, place])


## A boat pulled up for the winter, upside down on two beams.
func _boat_up(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 1.8):
		return
	take(x, y, 2.4)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := B3(-yaw)
	var col: Color = [Color(0.72, 0.18, 0.08), Color(0.10, 0.34, 0.50), Color(0.74, 0.52, 0.10)][rng.randi() % 3]
	m.day = Night.CLEAR
	Rooms.hull(m, Transform3D(bs * Basis(Vector3(0, 0, 1), PI), c + Vector3(0, 0.95, 0)), 4.8, 1.8, 0.80, Kit.CK(Kit.PAINT, col), Kit.C(Kit.BOARDS, 0.44, 0.33, 0.21), Kit.C(Kit.PAINT, 0.74, 0.74, 0.70))
	for z: float in [-1.2, 1.2]:
		tb(m, c, bs, -1.1, -0.1, z - 0.1, 1.1, 0.22, z + 0.1, TIMBER, 1)
	m.day = Vector2(1.0, 0.0)
	Night.heap(m, PackedVector3Array([c + bs * Vector3(0, 0.90, -1.7), c + bs * Vector3(0, 0.93, -0.9), c + bs * Vector3(0, 0.94, 0.6), c + bs * Vector3(0, 0.90, 1.6)]), 0.9, 0.24, rng)
	sol.cbox(c + Vector3(0, 0.5, 0), Vector3(1.7, 1.05, 4.3), -yaw, "wood")
	cover_boxes.append([c, Vector3(1.8, 1.02, 4.2), -yaw, place])
