extends "res://scripts/line/site_props.gd"
## What stands about at Sloth Border (level 7): the village's boardwalks, stairs, rope bridges and rails, canoes, the giant tree
## that fell across the river, where every tree with a solid trunk grows, the twigs Flash's leaves hang on, the traps' warning
## signs, stumps and logs, the camp's things. (Bulldozers and fuel tanks are nodes of their own: place_jungle.gd; their looks are
## at the end of this file.)
##   plan "decks": [[x, y, w, d, h], ...]      boards on posts; above 2 m they get rails wherever nothing joins on
##   plan "stairs": [[x, y, "n" "s" "e" "w", width, h], ...]    from the middle of a deck's edge down to the ground that way
##   plan "bridges": [[x0, y0, x1, y1, w, h, sag], ...]         rope bridges
##   plan "slip": [x, y, w, h]                 a slipway from there southwards into the river
##   plan "log_bridge", "creek_log": [[x, y], [x, y], radius, ...]
##   plan "leaves": [[x, y], ...]              a leafy twig hangs there, 2.3 m up      -> leaf_at
##   plan "traps": [[x, y], ...]               a warning sign stands beside each
##   plan "wood": {kapoks, tall, thin, cecropia, acai, low_palm}    how many of each; "kapoks", "yard_trees": certain ones

const JHouse := preload("res://scripts/line/place_jungle_house.gd")
const Plants := preload("res://scripts/line/place_jungle_plants.gd")
const STEEL := JHouse.STEEL
const POST := JHouse.POST
const BOARD := JHouse.BOARD
const BRIGHT := JHouse.BRIGHT
const STRAW_ := JHouse.STRAW_
const BARK := Color(0.36, 0.30, 0.21, 2 / 255.0)
const ROPE := Color(0.66, 0.56, 0.36, 12 / 255.0)
const DOZER := Color(0.93, 0.66, 0.08, 6 / 255.0)
const HANG := 2.3
const RAIL := 1.0

var _named := false                # the trees that the plan names, one by one
var plants := {}                           # kind -> Array[Transform3D]
var keep_soft: Array = []                  # [x, y, r]: no ferns here
var leaf_at: Array = []                    # where the twigs with leaves hang
var labels: Array = []                     # [text, position, normal, size, colour]
var bark := Trees.MB.new()                 # logs, stumps, branches: a mesh of its own, with real bark (place_jungle.gd)
var _cells := {}                           # what's taken, by squares of 6 m
var _doors_in := 0
var _spaced := {}                          # trees, by squares of 8 m


func parts() -> Array:
	return [_keepouts, _decks, _stairs, _rope_bridges, _slip, _fallen_giant, _stones, sandbag_walls, _arch, things, _canoes, _twigs, _trap_signs, _trees, _logs, _lianas, _beards, edges]


static func shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


# ================================================================ what's taken, quicker than one long list
func take(x: float, y: float, r: float) -> void:
	var e := [x, y, r]
	taken.append(e)
	var q := r + 3.2
	for i in range(floori((x - q) / 6.0), floori((x + q) / 6.0) + 1):
		for j in range(floori((y - q) / 6.0), floori((y + q) / 6.0) + 1):
			var key := Vector2i(i, j)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(e)


func clear_of(x: float, y: float, r: float) -> bool:
	while _doors_in < doors.size():
		take(doors[_doors_in].x, doors[_doors_in].y, 0.65)
		_doors_in += 1
	for t: Array in _cells.get(Vector2i(floori(x / 6.0), floori(y / 6.0)), []):
		if Vector2(x - float(t[0]), y - float(t[1])).length() < r + float(t[2]) + 1.05:
			return false
	for h: Array in g.houses:
		if x > float(h[0]) - r - 0.05 and x < float(h[2]) + r + 0.05 and y > float(h[1]) - r - 0.05 and y < float(h[3]) + r + 0.05:
			return false
	return true


## Trails, roads, the stairs' feet, bulldozers, tanks, and the way the helicopter comes in stay free.
func _keepouts() -> void:
	for e: Array in plan.get("trails", []) + plan.get("roads", []):
		for k in range(3, e.size()):
			var a := Vector2(e[k - 1][0], e[k - 1][1])
			var b := Vector2(e[k][0], e[k][1])
			if a.x > 280.0 and b.x > 280.0:
				continue
			for q in int(a.distance_to(b) / 1.5) + 1:
				var c := a.lerp(b, q * 1.5 / a.distance_to(b))
				take(c.x, c.y, 0.25 if float(e[0]) < 3.0 else 1.7)
	for e: Array in plan["dozers"]:
		take(e[0], e[1], 3.4)
		keep_soft.append([e[0], e[1], 3.4])
	for e: Array in plan["tanks"]:
		take(e[0], e[1], 4.6)
	for e: Array in plan.get("leaves", []):
		take(e[0], e[1], 0.1)
	for e: Array in plan.get("traps", []):
		take(e[0], e[1], 0.1)
		keep_soft.append([e[0], e[1], 0.85])


## A piece of trunk or branch.
func _limb(a: Vector3, b: Vector3, ra: float, rb: float, sides: int) -> void:
	Trees.tube(bark, [a, a.lerp(b, 0.5), b], [ra, (ra + rb) * 0.5, rb], sides, 1.0e6, maxf(1.0, roundf(ra * 2.4)), rng.randf() * 7.0)


func _geo_at(p: Vector3, near: bool = false) -> Kit.Geo:
	return geo(g.px(p.x), g.py(p.z), near)


func _xf(x: float, y: float, yaw: float, h: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), W(x, y, g.ground(x, y) + h))


## A strip of invisible fence between two points: people stop, bullets don't.
func _fence(a: Vector3, b: Vector3, up: float = 1.15) -> void:
	var f := Vector3(b.x - a.x, 0, b.z - a.z)
	walls.append([(a + b) * 0.5 + Vector3(0, up * 0.5 - 0.05, 0), Vector3(0.10, up + absf(a.y - b.y), f.length()), atan2(f.x, f.z)])


# ================================================================ boardwalks
func _decks() -> void:
	var boat: Array = plan.get("rails", [])
	for d: Array in plan["decks"]:
		var x := float(d[0])
		var y := float(d[1])
		var w := float(d[2])
		var ln := float(d[3])
		var h := float(d[4])
		var afloat := boat.any(func(e: Array) -> bool: return absf(float(e[0]) - x) < 0.05 and absf(float(e[1]) - y) < 0.05)
		place = g.place_at(x + w * 0.5, y + ln * 0.5)
		_boards(x, y, w, ln, h, 1.0 if h > 2.0 else 0.82)
		solid(x, y, h - 0.16, x + w, y + ln, h, "wood")
		keep_soft.append([x + w * 0.5, y + ln * 0.5, 0.1])
		if not afloat:
			_deck_posts(x, y, w, ln, h)
		if h > 2.0 or afloat:
			_rails(x, y, w, ln, h, afloat)


func _boards(x: float, y: float, w: float, d: float, h: float, tone: float) -> void:
	var across_x := w <= d and w < 5.0 or d > 5.0 and w > 5.0        # boards lie across a walk; a square gets rows from west to east
	var along := d if across_x else w
	var wide := w if across_x else d
	var n := maxi(2, roundi(along / 0.27))
	var parts_ := maxi(1, roundi(wide / 3.9))
	for q in n:
		for e in parts_:
			var a0 := along * q / n + 0.006
			var a1 := along * (q + 1) / n - 0.006
			var b0 := wide * e / parts_ + (0.0 if e == 0 else 0.004)
			var b1 := wide * (e + 1) / parts_
			if parts_ == 1:
				b0 -= rng.randf_range(0.0, 0.05)
				b1 += rng.randf_range(0.0, 0.05)
			var c := shade(BOARD, tone * rng.randf_range(0.80, 1.16))
			c = Color(c.r, c.g * rng.randf_range(0.96, 1.02), c.b * rng.randf_range(0.90, 1.04), c.a)
			var top := h - rng.randf_range(0.0, 0.012)
			if across_x:
				bx(x + b0, y + a0, h - 0.06, x + b1, y + a1, top, c, "", 1)
			else:
				bx(x + a0, y + b0, h - 0.06, x + a1, y + b1, top, c, "", 1)
	var m := geo(x + w * 0.5, y + d * 0.5)
	m.day = Vector2(0.5, 0.0)
	m.quad(W(x, y, h - 0.065), W(x + w, y, h - 0.065), W(x + w, y + d, h - 0.065), W(x, y + d, h - 0.065), Vector3.DOWN, shade(BOARD, 0.55))
	m.day = Vector2(1.0, 0.0)
	for e: Array in [[x, y, x + w, y + 0.08], [x, y + d - 0.08, x + w, y + d], [x, y, x + 0.08, y + d], [x + w - 0.08, y, x + w, y + d]]:      # joists round the rim
		bx(e[0], e[1], h - 0.22, e[2], e[3], h - 0.06, shade(POST, 0.78), "", 2)


func _deck_posts(x: float, y: float, w: float, d: float, h: float) -> void:
	var nx := maxi(1, ceili((w - 0.4) / 3.2))
	var ny := maxi(1, ceili((d - 0.4) / 3.2))
	for i in nx + 1:
		for j in ny + 1:
			var px := x + lerpf(0.16, w - 0.16, float(i) / nx)
			var py := y + lerpf(0.16, d - 0.16, float(j) / ny)
			if i > 0 and i < nx and j > 0 and j < ny and (i + j) % 2 == 1:
				continue
			var gr: float = g.nature(px, py)
			if gr > h - 0.5 or not _post_free(px, py):
				continue
			var m := geo(px, py)
			var r := rng.randf_range(0.10, 0.13)
			var top := h - 0.08 if h > 2.0 else h + (0.65 if (i == 0 or i == nx) and (j == 0 or j == ny) and gr < 0.0 else -0.08)
			m.tube(W(px, py, gr - 0.5), W(px, py, top), r * 1.1, r, 7, shade(POST, rng.randf_range(0.75, 0.98)), false, h < 2.0)
			solid(px - 0.11, py - 0.11, gr - 0.5, px + 0.11, py + 0.11, h - 0.1, "wood")
			take(px, py, 0.1)
			if h > 2.0 and gr > -0.2 and rng.randf() < 0.45:          # green climbs up some of them
				for q in 16:
					House.leaf(geo(px, py, true), vis, W(px, py, gr + vis.randf() * 1.9) + Vector3(vis.randf_range(-1, 1), 0, vis.randf_range(-1, 1)).normalized() * (r + 0.03), vis.randf_range(0.07, 0.15), Color(0.20, 0.40, 0.09))


func _post_free(px: float, py: float) -> bool:
	for s: Array in plan.get("stairs", []):
		var dir := _dir2(s[2])
		var q := Vector2(px - float(s[0]), py - float(s[1]))
		if q.dot(dir) > -0.05 and q.dot(dir) < 5.0 and absf(q.cross(dir)) < float(s[3]) * 0.5 + 0.2:
			return false
	return true


static func _dir2(s: String) -> Vector2:
	return {"n": Vector2(0, 1), "s": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}[s]


## Is there something to walk on (or a house) just outside a deck's edge?
var _joins: Array = []                     # [x0, y0, x1, y1, height or 99 = any]

func _make_joins() -> void:
	for d: Array in plan["decks"]:
		_joins.append([float(d[0]), float(d[1]), float(d[0]) + float(d[2]), float(d[1]) + float(d[3]), float(d[4])])
	for h: Array in g.houses:
		_joins.append([h[0], h[1], h[2], h[3], 99.0])
	for s: Array in plan.get("stairs", []):
		var hw := float(s[3]) * 0.5
		var r := [float(s[0]) - hw, float(s[1]) - 0.5, float(s[0]) + hw, float(s[1]) + 0.5, float(s[4])] if s[2] in ["n", "s"] else [float(s[0]) - 0.5, float(s[1]) - hw, float(s[0]) + 0.5, float(s[1]) + hw, float(s[4])]
		_joins.append(r)
	for e: Array in plan.get("rail_gaps", []):                      # [middle of a deck's edge, how wide]: you step on there
		_joins.append([float(e[0]) - float(e[2]) * 0.5, float(e[1]) - 0.5, float(e[0]) + float(e[2]) * 0.5, float(e[1]) + 0.5, 99.0])
	for b: Array in plan.get("bridges", []):
		var hw := float(b[4]) * 0.5
		var ns := absf(float(b[0]) - float(b[2])) < 0.1
		for e: Array in [[b[0], b[1]], [b[2], b[3]]]:
			_joins.append([float(e[0]) - (hw if ns else 0.5), float(e[1]) - (0.5 if ns else hw), float(e[0]) + (hw if ns else 0.5), float(e[1]) + (0.5 if ns else hw), float(b[5])])


func _rails(x: float, y: float, w: float, d: float, h: float, afloat: bool) -> void:
	if _joins.is_empty():
		_make_joins()
	for e: Array in [[x, y, x + w, y, 0.0, -1.0], [x, y + d, x + w, y + d, 0.0, 1.0], [x, y, x, y + d, -1.0, 0.0], [x + w, y, x + w, y + d, 1.0, 0.0]]:
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[2], e[3])
		var out := Vector2(e[4], e[5]) * 0.14
		var n := maxi(2, roundi(a.distance_to(b) / 0.1))
		var from := -1.0
		for q in n + 1:
			var t := float(q) / n
			var c := a.lerp(b, clampf((q + 0.5) / n, 0.0, 1.0)) + out
			var shut := q < n and not _joins.any(func(j: Array) -> bool: return c.x > float(j[0]) and c.x < float(j[2]) and c.y > float(j[1]) and c.y < float(j[3]) and (float(j[4]) > 90.0 or absf(float(j[4]) - h) < 0.3))
			if shut and from < 0.0:
				from = t
			elif not shut and from >= 0.0:
				var p := a.lerp(b, from)
				var s := a.lerp(b, t)
				if p.distance_to(s) > 0.35:
					_rail(W(p.x, p.y, h), W(s.x, s.y, h), afloat)
				from = -1.0


## Posts, a round rail on top, two ropes under it.
func _rail(a: Vector3, b: Vector3, painted: bool) -> void:
	var ln := a.distance_to(b)
	var n := maxi(1, roundi(ln / 1.7))
	var m := _geo_at((a + b) * 0.5)
	var c := Kit.C(Kit.PAINT, 0.14, 0.36, 0.30) if painted else shade(POST, 0.95)
	for q in n + 1:
		var p := a.lerp(b, float(q) / n)
		m.box(p.x - 0.04, p.y - 0.2, p.z - 0.04, p.x + 0.04, p.y + RAIL + 0.04, p.z + 0.04, c, 1)
	m.tube(a + Vector3(0, RAIL, 0), b + Vector3(0, RAIL, 0), 0.036, 0.036, 6, shade(c, 1.1), true, true)
	for q in n:
		var p := a.lerp(b, float(q) / n)
		var s := a.lerp(b, float(q + 1) / n)
		for hh: float in [0.34, 0.68]:
			var mid := (p + s) * 0.5 + Vector3(0, hh - 0.05, 0)
			m.tube(p + Vector3(0, hh, 0), mid, 0.014, 0.014, 4, ROPE if not painted else c, false, false)
			m.tube(mid, s + Vector3(0, hh, 0), 0.014, 0.014, 4, ROPE if not painted else c, false, false)
	_fence(a, b)


# ================================================================ stairs like ladders, rope bridges, a slipway
func _stairs() -> void:
	for s: Array in plan.get("stairs", []):
		var dir := _dir2(s[2])
		var top := Vector2(s[0], s[1])
		var h := float(s[4])
		var gr: float = g.nature(top.x, top.y)
		var ln := 1.0
		for q in 4:
			ln = (h - gr) / 0.70
			gr = g.nature(top.x + dir.x * ln, top.y + dir.y * ln)
		var foot := top + dir * ln
		_flight(W(top.x, top.y, h), W(foot.x, foot.y, gr), float(s[3]))
		for q in 4:
			var c := top + dir * (0.6 + q * (ln + 0.6) / 3.0)
			take(c.x, c.y, float(s[3]) * 0.5)
			keep_soft.append([c.x, c.y, float(s[3]) * 0.6 + 0.4])


func _flight(a: Vector3, b: Vector3, w: float) -> void:
	var m := _geo_at((a + b) * 0.5)
	var f := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var side := f.cross(Vector3.UP)
	var bs := Basis(Vector3.UP, atan2(f.x, f.z))
	var n := maxi(3, roundi((a.y - b.y) / 0.21))
	for q in range(1, n):                                           # rungs you can see through
		var p := a.lerp(b, float(q) / n)
		m.obox(Transform3D(bs, p - Vector3(0, 0.03, 0)), Vector3(w - 0.1, 0.055, 0.26), shade(BOARD, rng.randf_range(0.85, 1.12)), 0)
	for s: float in [-0.5, 0.5]:
		var o := side * w * s
		m.tube(a + o - Vector3(0, 0.12, 0), b + o - Vector3(0, 0.10, 0), 0.075, 0.075, 7, shade(POST, 0.85), true, true)
		m.tube(a + o + Vector3(0, RAIL, 0), b + o + Vector3(0, RAIL, 0), 0.034, 0.034, 6, POST, true, true)
		for q in 4:
			var p := (a + o).lerp(b + o, q / 3.0)
			m.box(p.x - 0.04, p.y - 0.15, p.z - 0.04, p.x + 0.04, p.y + RAIL + 0.03, p.z + 0.04, shade(POST, 0.92), 1)
		for q in 4:
			var p := (a + o).lerp(b + o, q / 4.0)
			var r := (a + o).lerp(b + o, (q + 1) / 4.0)
			var z := Vector3(r.x - p.x, 0, r.z - p.z)
			walls.append([(p + r) * 0.5 + Vector3(0, 0.52, 0), Vector3(0.08, 1.0, z.length()), atan2(z.x, z.z)])
	var pts := PackedVector3Array()
	for p: Vector3 in [a + Vector3(0, -0.005, 0), b + f * 0.05]:
		for s: float in [-0.5, 0.5]:
			pts.append(p + side * w * s)
			pts.append(p + side * w * s - Vector3(0, 0.16, 0))
	sol.hull(pts, "wood")


func _rope_bridges() -> void:
	for e: Array in plan.get("bridges", []):
		var b := {"h": float(e[5]), "sag": float(e[6])}
		var a2 := Vector2(e[0], e[1])
		var b2 := Vector2(e[2], e[3])
		var w := float(e[4])
		var ln := a2.distance_to(b2)
		var at_ := func(t: float) -> Vector3:
			var p := a2.lerp(b2, t)
			return W(p.x, p.y, g.bridge_h(b, t))
		var f := (W(b2.x, b2.y, 0) - W(a2.x, a2.y, 0)).normalized()
		var side := f.cross(Vector3.UP)
		var m := geo((a2.x + b2.x) * 0.5, (a2.y + b2.y) * 0.5)
		var n := roundi(ln / 0.24)
		for q in n:
			var p: Vector3 = at_.call((q + 0.5) / n)
			var d := ((at_.call((q + 0.9) / n) as Vector3) - (at_.call((q + 0.1) / n) as Vector3)).normalized()
			m.obox(Transform3D(Basis(side, (-d).cross(side), -d), p - Vector3(0, 0.025, 0)) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), Vector3.ZERO), Vector3(w - 0.12 + rng.randf_range(-0.06, 0.06), 0.045, 0.19), shade(BOARD, rng.randf_range(0.82, 1.18)), 0)
		for s: float in [-0.5, 0.5]:
			var o := side * w * s
			for end: float in [0.0, 1.0]:
				var p: Vector3 = (at_.call(end) as Vector3) + o
				m.tube(p - Vector3(0, 0.3, 0), p + Vector3(0, 1.35, 0), 0.075, 0.06, 7, POST, false, true)
				m.tube(p + Vector3(0, 1.12, 0), p + Vector3(0, 1.24, 0), 0.075, 0.075, 8, Kit.CK(Kit.PAINT, BRIGHT[0 if end < 0.5 else 1]), true, true)
			var k := maxi(6, roundi(ln / 0.8))
			for q in k:
				var p0: Vector3 = (at_.call(float(q) / k) as Vector3) + o
				var p1: Vector3 = (at_.call(float(q + 1) / k) as Vector3) + o
				var up0 := Vector3(0, 1.05 - 0.10 * sin(PI * q / k), 0)
				var up1 := Vector3(0, 1.05 - 0.10 * sin(PI * (q + 1) / k), 0)
				m.tube(p0 - Vector3(0, 0.03, 0), p1 - Vector3(0, 0.03, 0), 0.03, 0.03, 5, ROPE, false, false)
				m.tube(p0 + up0, p1 + up1, 0.026, 0.026, 5, ROPE, false, false)
				m.tube(p0 + up0 * 0.5, p1 + up1 * 0.5, 0.012, 0.012, 4, ROPE, false, false)
				m.tube(p0 + up0, p1, 0.010, 0.010, 4, ROPE, false, false)
				m.tube(p0, p1 + up1, 0.010, 0.010, 4, ROPE, false, false)
				_fence(p0, p1)
		var h := 6
		for q in h:
			var pts := PackedVector3Array()
			for t: float in [float(q) / h, float(q + 1) / h]:
				for s: float in [-0.5, 0.5]:
					var p: Vector3 = (at_.call(t) as Vector3) + side * w * s
					pts.append(p)
					pts.append(p - Vector3(0, 0.12, 0))
			sol.hull(pts, "wood")


func _slip() -> void:
	var s: Array = plan["slip"]
	var w := float(s[2]) * 0.5
	var h := float(s[3])
	var ln := (h + 0.9) / 0.5
	var a := W(s[0], s[1], h)
	var b := W(s[0], float(s[1]) - ln, -0.9)
	var m := geo(s[0], float(s[1]) - ln * 0.5)
	var bs := Basis(Vector3.RIGHT, -atan2(h + 0.9, ln))
	var n := roundi(a.distance_to(b) / 0.32)
	for q in n:
		var p := a.lerp(b, (q + 0.5) / n)
		m.obox(Transform3D(bs, p - Vector3(0, 0.05, 0)), Vector3(w * 2.0, 0.08, 0.30), shade(BOARD, rng.randf_range(0.70, 1.0) * (0.6 if p.y < 0.25 else 1.0)), 0)
	for e: float in [-0.45, 0.45]:
		m.tube(a + Vector3(e, 0.02, 0), b + Vector3(e, 0.02, 0), 0.05, 0.05, 6, shade(POST, 1.1), true, true)
	for e: float in [-w + 0.1, w - 0.1]:
		for q in 4:
			var p := a.lerp(b, 0.08 + q * 0.27) + Vector3(e, 0, 0)
			var gr: float = g.nature(g.px(p.x), g.py(p.z))
			if p.y - gr > 0.3:
				m.tube(Vector3(p.x, gr - 0.4, p.z), p - Vector3(0, 0.05, 0), 0.10, 0.09, 6, shade(POST, 0.8), false, false)
	var pts := PackedVector3Array()
	for p: Vector3 in [a, b]:
		for e: float in [-w, w]:
			pts.append(p + Vector3(e, 0, 0))
			pts.append(p + Vector3(e, -0.14, 0))
	sol.hull(pts, "wood")
	take(s[0], float(s[1]) - 3.0, 2.4)
	take(s[0], float(s[1]) - 6.0, 2.4)


## Over the entrance: two painted posts, a beam full of flowers, and a word everybody knows.
func _arch() -> void:
	var s: Array = plan["stairs"][0]
	var x := float(s[0]) + 0.12
	var h := float(s[4])
	var hw := float(s[3]) * 0.5 + 0.12
	var m := geo(x, s[1])
	for e: float in [-hw, hw]:
		var p := W(x, float(s[1]) + e, h)
		m.tube(p, p + Vector3(0, 2.75, 0), 0.10, 0.085, 8, POST, false, true)
		for q in 6:
			m.tube(p + Vector3(0, 0.3 + q * 0.38, 0), p + Vector3(0, 0.49 + q * 0.38, 0), 0.105, 0.103, 8, Kit.CK(Kit.PAINT, BRIGHT[q % 7]), true, true)
	var a := W(x, float(s[1]) - hw - 0.3, h + 2.72)
	var b := W(x, float(s[1]) + hw + 0.3, h + 2.72)
	m.tube(a, b, 0.09, 0.09, 8, POST, true, true)
	for q in 260:
		var t := vis.randf()
		var p := a.lerp(b, t) + Vector3(vis.randf_range(-0.16, 0.16), vis.randf_range(-0.12, 0.26) - 0.22 * absf(t - 0.5), vis.randf_range(-0.05, 0.05))
		House.leaf(m, vis, p, vis.randf_range(0.06, 0.13), BRIGHT[[0, 1, 3, 5][vis.randi() % 4]] if q % 3 == 0 else Color(0.20, 0.42, 0.09))
	var c := (a + b) * 0.5 - Vector3(0.02, 0.42, 0)
	m.obox(Transform3D(Basis(), c), Vector3(0.05, 0.40, 2.1), Kit.CK(Kit.PAINT, BRIGHT[2]), 0)
	for e: float in [-0.9, 0.9]:
		m.tube(c + Vector3(0, 0.18, e), c + Vector3(0, 0.42, e), 0.012, 0.012, 4, ROPE)
	labels.append(["WELCOME", c + Vector3(-0.035, 0, 0), Vector3(-1, 0, 0), 0.30, Color(1.0, 0.95, 0.80)])
	labels.append(["COME BACK SOON", c + Vector3(0.035, 0, 0), Vector3(1, 0, 0), 0.20, Color(1.0, 0.95, 0.80)])


# ================================================================ a tree across the river, one across the creek, stepping stones
func _fallen_giant() -> void:
	_log_way(plan["log_bridge"], 1.75, true)
	_log_way(plan["creek_log"], 0.86, false)


func _log_way(e: Array, w: float, ropes: bool) -> void:
	var r := float(e[2])
	var na: float = g.nature(e[0][0], e[0][1])
	var nb: float = g.nature(e[1][0], e[1][1])
	var top := maxf(na, nb) + (0.42 if ropes else 0.30)              # where you walk
	var a := W(e[0][0], e[0][1], top - r * 0.94)
	var b := W(e[1][0], e[1][1], top - r * 0.94)
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP)
	var ln := a.distance_to(b)
	place = g.place_at(e[0][0], e[0][1])
	var n := maxi(3, roundi(ln / 3.0))
	for k in n:
		var q0 := a.lerp(b, float(k) / n)
		var q1 := a.lerp(b, float(k + 1) / n)
		_limb(q0, q1, r * lerpf(1.0, 0.86, float(k) / n), r * lerpf(1.0, 0.86, float(k + 1) / n), 14)
		if k == 0 or k == n - 1:
			var e_ := q0 if k == 0 else q1
			_geo_at(e_).tube(e_, e_ + d * (-0.01 if k == 0 else 0.01), r * (0.99 if k == 0 else 0.85), r * (0.97 if k == 0 else 0.84), 14, Kit.C(Kit.WOOD, 0.46, 0.36, 0.24), false, true)
	var m := maxi(6, roundi(ln / 0.9))
	var flat := Basis(side, Vector3.UP, -d)
	for k in m:                                                    # flattened on top, with cleats to put your feet against
		var c := a.lerp(b, (k + 0.5) / m)
		c.y = top - 0.03
		_geo_at(c).obox(Transform3D(flat, c), Vector3(w * 0.86, 0.06, ln / m + 0.01), shade(BOARD, rng.randf_range(0.72, 0.98)), 1)
		_geo_at(c, true).obox(Transform3D(flat, c + Vector3(0, 0.03, 0)), Vector3(w * 0.76, 0.03, 0.08), shade(POST, 0.8), 1)
		if k % 2 == 0:                                              # moss and small plants along its sides
			for q in 9:
				House.leaf(_geo_at(c, true), vis, c + side * (w * 0.5 + vis.randf_range(-0.05, 0.12)) * (1.0 if q % 2 == 0 else -1.0) + d * vis.randf_range(-0.8, 0.8) - Vector3(0, vis.randf_range(0.0, r * 0.7), 0), vis.randf_range(0.08, 0.2), Color(0.20, 0.38, 0.08) * vis.randf_range(0.7, 1.3))
	sol.cbox((a + b) * 0.5 + Vector3(0, r * 0.94 - 0.40, 0), Vector3(w, 0.80, ln), atan2(d.x, d.z), "wood")
	for s: float in [-1.0, 1.0]:
		var end := a if s < 0.0 else b                             # earth heaped against both ends
		var o := d * s
		var low: float = na if s < 0.0 else nb
		var run := maxf(1.2, (top - low) / 0.36)
		var foot: float = g.nature(g.px((end + o * run).x), g.py((end + o * run).z))
		var hw := side * w * 0.62
		var out := side * (w * 0.62 + (top - low + 0.35) * 1.3)         # (it slopes off to both sides)
		var pts := PackedVector3Array([Vector3(end.x, top, end.z) + hw - o * 0.4, Vector3(end.x, top, end.z) - hw - o * 0.4, Vector3(end.x, foot - 0.04, end.z) + hw * 1.3 + o * run, Vector3(end.x, foot - 0.04, end.z) - hw * 1.3 + o * run,
			Vector3(end.x, minf(low, foot) - 0.35, end.z) + out - o * 0.4, Vector3(end.x, minf(low, foot) - 0.35, end.z) - out - o * 0.4])
		sol.hull(pts, "gravel")
		var c := Kit.C(Kit.DIRT, 0.29, 0.215, 0.135)
		_geo_at(end).face(pts[0], pts[1], pts[3], pts[2], c, Vector3.UP)
		_geo_at(end).tri(pts[0], pts[2], pts[4], (side + Vector3.UP).normalized(), c)
		_geo_at(end).tri(pts[1], pts[3], pts[5], (Vector3.UP - side).normalized(), c)
		take(g.px(end.x), g.py(end.z), 1.5)
		take(g.px((end + o * 2.0).x), g.py((end + o * 2.0).z), 1.2)
		keep_soft.append([g.px((end + o * 1.0).x), g.py((end + o * 1.0).z), 1.8])
		if ropes:
			var k := 9
			for q in k:
				var p := a.lerp(b, float(q) / k) + side * s * w * 0.46
				var t := a.lerp(b, float(q + 1) / k) + side * s * w * 0.46
				p.y = top
				t.y = top
				var mm := _geo_at(p)
				mm.tube(p - Vector3(0, 0.2, 0), p + Vector3(0, 1.0, 0), 0.045, 0.035, 6, POST)
				for hh: float in [0.55, 0.95]:
					var mid := (p + t) * 0.5 + Vector3(0, hh - 0.08, 0)
					mm.tube(p + Vector3(0, hh, 0), mid, 0.02, 0.02, 4, ROPE, false, false)
					mm.tube(mid, t + Vector3(0, hh, 0), 0.02, 0.02, 4, ROPE, false, false)
				_fence(p, t)
	for k in 11:                                                    # its torn-up roots
		var an := k * TAU / 11.0
		var dr := (Vector3.UP * sin(an) + side * cos(an)) * rng.randf_range(1.1, 2.1) * r - d * rng.randf_range(0.1, 0.9)
		if sin(an) < 0.45 and a.y + dr.y > na - 0.4:
			_limb(a + dr * 0.3, a + dr, 0.15 * r, 0.03, 6)


func _stones() -> void:
	for e: Array in plan.get("stones", []):
		var h: float = g.nature(e[0], e[1])
		var r := rng.randf_range(0.36, 0.48)
		var o := W(e[0], e[1], h + 0.02)
		var m := geo(e[0], e[1])
		m.tube(o - Vector3(0, 0.25, 0), o + Vector3(0, 0.10, 0), r * 1.15, r, 9, Kit.C(Kit.CONCRETE, 0.44, 0.43, 0.38), false, false)
		m.tube(o + Vector3(0, 0.10, 0), o + Vector3(0, 0.13, 0), r, r * 0.86, 9, Kit.C(Kit.CONCRETE, 0.52, 0.51, 0.45), false, true)
		rng.randf()                                                 # (nothing solid: they're a hand high, and nobody should trip over them)
		take(e[0], e[1], 0.3)


# ================================================================ canoes
func _canoe(xf: Transform3D, ln: float, col: Color) -> void:
	var m := _geo_at(xf.origin)
	Rooms.hull(m, xf, ln, 0.92, 0.46, Kit.CK(Kit.PAINT, col), Kit.C(Kit.WOOD, 0.58, 0.42, 0.26), Kit.C(Kit.WOOD, 0.70, 0.54, 0.34))
	m.obox(xf * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.16, 0.36, 0.2)), Vector3(0.05, 0.03, 1.5), POST, 0)
	m.obox(xf * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.0, 0.36, -0.7)), Vector3(0.16, 0.03, 0.46), Kit.CK(Kit.PAINT, BRIGHT[1]), 0)


func _canoes() -> void:
	for e: Array in plan.get("canoes", []):
		var yaw := deg_to_rad(float(e[2]))
		var wet: bool = g.nature(e[0], e[1]) < -0.15
		var h := -0.13 if wet else float(g.nature(e[0], e[1])) + 0.02
		var ln := rng.randf_range(4.6, 5.8)
		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.04, 0.04)), W(e[0], e[1], h))
		_canoe(xf, ln, [BRIGHT[0], BRIGHT[2], BRIGHT[1], Color(0.24, 0.54, 0.34)][int(e[3])])
		sol.cbox(xf * Vector3(0, 0.12, 0), Vector3(0.72, 0.62, ln * 0.82), yaw, "wood")
		take(e[0], e[1], 1.6)


# ================================================================ leaves for Flash, signs beside the traps
func _twigs() -> void:
	for e: Array in plan.get("leaves", []):
		var x := float(e[0])
		var y := float(e[1])
		var h: float = g.nature(x, y)
		var best := Vector2.ZERO
		for q in 24:                                                # a little tree beside it, where there's room for one
			var p := Vector2.from_angle(q * TAU / 12.0 + x) * (1.25 if q < 12 else 1.7)
			if g.nature(x + p.x, y + p.y) > 0.4 and _free_for_tree(x + p.x, y + p.y, 0.1):
				best = p
				break
		var at_ := W(x, y, h + HANG)
		leaf_at.append(at_)
		if best == Vector2.ZERO:
			push_warning("no room for a tree beside the leaves at %s" % str(e))
			best = Vector2(1.3, 0)
		var tx := x + best.x
		var ty := y + best.y
		var th: float = g.nature(tx, ty)
		_put("thin2", tx, ty, rng.randf_range(0.92, 1.08), rng.randf() * TAU)
		solid(tx - 0.10, ty - 0.10, th - 0.4, tx + 0.10, ty + 0.10, th + 4.5, "wood")
		take(tx, ty, 0.12)
		_space(tx, ty, 2.0)
		keep_soft.append([x, y, 0.8])
		var m := geo(x, y)
		var a := W(tx, ty, th + 2.55)
		var b := at_ + Vector3(0, 0.62, 0) + (a - at_) * Vector3(0.30, 0, 0.30)
		_limb(a, b, 0.045, 0.034, 6)
		_limb(b, at_ + Vector3(0, 0.40, 0), 0.034, 0.022, 5)
		_limb(at_ + Vector3(0, 0.40, 0), at_ + Vector3(0, 0.04, 0), 0.020, 0.010, 5)
		for q in 12:
			House.leaf(m, vis, b.lerp(at_ + Vector3(0, 0.3, 0), vis.randf()) + Vector3(vis.randf_range(-0.22, 0.22), vis.randf_range(-0.05, 0.25), vis.randf_range(-0.22, 0.22)), vis.randf_range(0.12, 0.22), Color(0.30, 0.56, 0.12))


func _trap_signs() -> void:
	for e: Array in plan.get("traps", []):
		var p := Vector2(e[0], e[1])
		var to := Vector2.ZERO                                      # towards the nearest path: that's where you come from
		var bd := 1.0e9
		for t: Dictionary in g.trails:
			for k in range(1, (t["pts"] as PackedVector2Array).size()):
				var c := Geometry2D.get_closest_point_to_segment(p, t["pts"][k - 1], t["pts"][k])
				if c.distance_to(p) < bd:
					bd = c.distance_to(p)
					to = c
		var d := (to - p).normalized()
		var s := p + d * minf(1.35, bd * 0.6) + Vector2(-d.y, d.x) * 0.35
		var o := W(s.x, s.y, g.nature(s.x, s.y))
		var yaw := atan2(d.x, -d.y)
		var bs := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.10, 0.10))
		var m := geo(s.x, s.y)
		m.tube(o - Vector3(0, 0.2, 0), o + bs.y * 0.86, 0.03, 0.026, 6, POST, false, true)
		var c := o + bs.y * 0.70 + bs.z * 0.035
		m.obox(Transform3D(bs, c), Vector3(0.40, 0.34, 0.03), shade(BOARD, 1.1), 0)
		var f := c + bs.z * 0.017
		m.tri(f + bs * Vector3(-0.16, -0.12, 0), f + bs * Vector3(0.16, -0.12, 0), f + bs * Vector3(0, 0.15, 0), bs.z, Kit.C(Kit.PLAIN, 0.98, 0.74, 0.08))
		m.obox(Transform3D(bs, f + bs * Vector3(0, 0.015, 0.002)), Vector3(0.028, 0.12, 0.004), Kit.C(Kit.PLAIN, 0.06, 0.06, 0.05), 0)
		m.obox(Transform3D(bs, f + bs * Vector3(0, -0.082, 0.002)), Vector3(0.028, 0.028, 0.004), Kit.C(Kit.PLAIN, 0.06, 0.06, 0.05), 0)
		keep_soft.append([s.x, s.y, 0.7])
		take(s.x, s.y, 0.05)


# ================================================================ trees
## plan "cut": [[x, y, r], ...]: the same forest, but nothing stands there any more (a hunt's monster was there). The walking map still
## goes round the trees that were: that does no harm. The kapoks beside the paths stay.
func _is_cut(x: float, y: float) -> bool:
	for e: Array in plan.get("cut", []):
		if Vector2(x - float(e[0]), y - float(e[1])).length() < float(e[2]):
			return true
	return false


func _put(kind: String, x: float, y: float, s: float, turn: float, sink: float = 0.0, h: float = -99.0) -> void:
	if not _named and _is_cut(x, y):
		return
	if not plants.has(kind):
		plants[kind] = []
	plants[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(s, s, s)), W(x, y, (g.nature(x, y) if h < -90.0 else h) - sink)))


func _space(x: float, y: float, r: float) -> void:
	var key := Vector2i(floori(x / 8.0), floori(y / 8.0))
	if not _spaced.has(key):
		_spaced[key] = []
	_spaced[key].append([x, y, r])


func _far_from(x: float, y: float, r: float) -> bool:
	var i := floori(x / 8.0)
	var j := floori(y / 8.0)
	for di in range(-1, 2):
		for dj in range(-1, 2):
			for e: Array in _spaced.get(Vector2i(i + di, j + dj), []):
				if Vector2(x - float(e[0]), y - float(e[1])).length() < (r + float(e[2])) * 0.5 + 0.4:
					return false
	return true


func _free_for_tree(x: float, y: float, r: float) -> bool:
	return clear_of(x, y, r) and _far_from(x, y, r) and g.deck(x, y) < -90.0


## Metres from the line the helicopter flies in along (from the south-west) and out again (south-east).
func _from_flight(x: float, y: float) -> float:
	var c := Vector2(plan["spots"]["clearing"][0], plan["spots"]["clearing"][1])
	var p := Vector2(x, y)
	return minf(Geometry2D.get_closest_point_to_segment(p, c, c + Vector2(-26, -34)).distance_to(p), Geometry2D.get_closest_point_to_segment(p, c, c + Vector2(26, -39)).distance_to(p))


func _from_hole(x: float, y: float) -> float:              # the hole in the canopy the rope comes down through
	return Vector2(x - float(plan["spots"]["clearing"][0]), y - float(plan["spots"]["clearing"][1])).length()


## Metres to the nearest road for trucks: a kapok's roots reach six metres.
func _from_roads(x: float, y: float) -> float:
	var m := 99.0
	for t: Dictionary in g.roads:
		m = minf(m, g.on_path(t, Vector2(x, y)).x)
	return m


## Does a tree grow here? thick = how deep in the green it must be, r = metres to the nearest path.
func _wild(x: float, y: float, thick: float, r: float) -> bool:
	if g.nature(x, y) < 0.9 or g.green(x, y) < thick or x > 85.0 and x < 127.0 and y > 99.0 and y < 160.0:      # (not under the village)
		return false
	for e: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if g.green(x + e.x, y + e.y) < thick * 0.7:
			return false
	for c: Array in plan["clear"]:
		if Vector2(x - float(c[1]), y - float(c[2])).length() < float(c[3]) + r:
			return false
	return true


func _trees() -> void:
	var want: Dictionary = plan["wood"]
	var W_ := float(plan["size"][0])
	var H_ := float(plan["size"][1])
	_named = true
	for e: Array in plan.get("kapoks", []):                         # the ones beside the paths
		if not clear_of(e[0], e[1], 0.8):
			push_warning("no room for the kapok at %s" % str(e))
			continue
		_kapok(int(e[2]), e[0], e[1], 1.0, deg_to_rad(float(e[3])))
	for e: Array in plan.get("yard_trees", []):                     # a little green in the village and the camp
		if clear_of(e[1], e[2], 0.25):
			_tree_at(e[0], e[1], e[2], rng.randf_range(0.85, 1.05))
		else:
			push_warning("no room for the %s at %s" % [e[0], str(e.slice(1))])
	_named = false
	var n := 0
	for q in 4200:
		if n >= int(want["kapoks"]):
			break
		var x := rng.randf_range(9.0, W_ - 8.0)
		var y := rng.randf_range(9.0, H_ - 9.0)
		var v := rng.randi() % 3
		if not _wild(x, y, 0.80, 2.4) or not _far_from(x, y, 7.8) or not clear_of(x, y, 1.9) or _from_flight(x, y) < 14.0 or _from_hole(x, y) < 21.5 or _from_roads(x, y) < 10.0:
			continue
		_kapok(v, x, y, rng.randf_range(0.88, 1.06), rng.randf() * TAU)
		n += 1
	for e: Array in [["tall", int(want["tall"]), 3.4, 0.60, 9.5], ["cecropia", int(want["cecropia"]), 2.2, 0.35, 2.5], ["acai", int(want["acai"]), 1.9, 0.45, 3.0], ["thin", int(want["thin"]), 1.5, 0.45, 0.0], ["low_palm", int(want["low_palm"]), 1.8, 0.5, 0.0]]:
		n = 0
		for q in int(e[1]) * 22:
			if n >= int(e[1]):
				break
			var x := rng.randf_range(6.0, W_ - 6.0)
			var y := rng.randf_range(6.0, H_ - 6.0)
			if not _wild(x, y, e[3], 0.9) or not _far_from(x, y, e[2]) or not clear_of(x, y, 0.3) or _from_flight(x, y) < float(e[4]) or _from_hole(x, y) < 7.0 + float(e[2]) * 1.9:
				continue
			var kind := str(e[0])
			var dice := rng.randf()
			if kind == "tall":
				kind = "gold" if dice < 0.07 else ("tall2" if dice < 0.45 else "tall")
			elif kind == "thin" and dice < 0.45:
				kind = "thin2"
			_tree_at(kind, x, y, rng.randf_range(0.84, 1.16))
			_space(x, y, e[2])
			n += 1
	# round the map, where nobody goes: nothing solid
	for q in 1800:
		var x := rng.randf_range(-60.0, W_ + 60.0)
		var y := rng.randf_range(-60.0, H_ + 60.0)
		if q >= 1400:                                               # more of them where you look along the river
			x = rng.randf_range(W_ + 2.0, W_ + 66.0) if q % 2 == 0 else rng.randf_range(76.0, 164.0)
			y = rng.randf_range(-42.0, 88.0) if q % 2 == 0 else rng.randf_range(H_ + 2.0, H_ + 60.0)
		var inside := x > 2.0 and y > 2.0 and x < W_ - 2.0 and y < H_ - 2.0
		if inside or g.far_h(x, y) < 1.0 and g.nature(x, y) < 1.0 or g.nature(x, y) < 1.0 or not _far_from(x, y, 4.2):
			continue
		if absf(y - 133.0) < 5.0 and x > W_ or absf(y - 138.0) < 5.0 and x > W_ + 20.0:      # the logging road
			continue
		var out := maxf(maxf(-x, x - W_), maxf(-y, y - H_))
		var kind: String = ["kapok0", "tall", "tall2", "tall", "kapok1", "tall2", "tall", "gold", "kapok2"][rng.randi() % 9]
		_put(kind, x, y, rng.randf_range(0.88, 1.12), rng.randf() * TAU)
		_space(x, y, 7.4 if kind.begins_with("kapok") else 4.0)
		if out < 14.0 or q >= 1400:
			_put(["low_palm", "thin", "thin2", "acai"][rng.randi() % 4], x + rng.randf_range(-4, 4), y + rng.randf_range(-4, 4), rng.randf_range(0.9, 1.3), rng.randf() * TAU)


func _tree_at(kind: String, x: float, y: float, s: float) -> void:
	_put(kind, x, y, s, rng.randf() * TAU)
	if not _named and _is_cut(x, y):
		return
	var r: float = float(Plants.TRUNK[kind]) * s
	var h: float = g.nature(x, y)
	solid(x - r, y - r, h - 0.4, x + r, y + r, h + (1.6 if kind == "low_palm" else 7.0), "wood")
	take(x, y, r)


## A kapok with its roots: you can stand behind them, and jump up on their lower ends.
func _kapok(v: int, x: float, y: float, s: float, turn: float) -> void:
	_put("kapok%d" % v, x, y, s, turn)
	_space(x, y, 7.8)
	if not _named and _is_cut(x, y):
		return
	var d: Dictionary = Plants.KAPOKS[v]
	var r := float(d["r"]) * s
	var o := W(x, y, g.nature(x, y))
	place = g.place_at(x, y)
	for q in 2:
		sol.cbox(o + Vector3(0, 6.0, 0), Vector3(r * 1.86, 13.0, r * 1.86 * 0.62), turn + q * PI * 0.5, "wood")
	sol.cbox(o + Vector3(0, 6.0, 0), Vector3(r * 1.5, 13.0, r * 1.5), turn + PI * 0.25, "wood")
	take(x, y, r + 0.5)
	keep_soft.append([x, y, r + 0.35])
	var bs := Basis(Vector3.UP, turn)
	for f: Array in d["fins"]:
		var far := float(f[1])
		for part: Array in [[0.10, 0.42], [0.42, 0.93]]:
			var pts := PackedVector3Array()
			for t: float in part:
				var p := bs * (Plants.fin_p(f[0], far, d["r"], t) * s)
				var q2 := bs * (Plants.fin_p(f[0], far, d["r"], t + 0.05) - Plants.fin_p(f[0], far, d["r"], t))
				var side := q2.cross(Vector3.UP).normalized() * 0.17 * s
				var gy: float = g.nature(g.px(o.x + p.x), g.py(o.z + p.z)) - o.y
				for k: float in [-1.0, 1.0]:
					pts.append(o + p + side * k + Vector3(0, maxf(Plants.fin_y(f[2], t) * s, gy + 0.02), 0))
					pts.append(o + p + side * k * 1.5 + Vector3(0, minf(gy, 0.0) - 0.4, 0))
			sol.hull(pts, "wood")
		var a := bs * (Plants.fin_p(f[0], far, d["r"], 0.30) * s)
		var b := bs * (Plants.fin_p(f[0], far, d["r"], 0.74) * s)
		var c := (a + b) * 0.5
		var gy2: float = g.nature(g.px(o.x + c.x), g.py(o.z + c.z))
		cover_boxes.append([Vector3(o.x + c.x, gy2, o.z + c.z), Vector3(0.50 * s, Plants.fin_y(f[2], 0.5) * s, a.distance_to(b)), atan2(b.x - a.x, b.z - a.z), place])
		for t: float in [0.35, 0.6, 0.85]:
			var p := bs * (Plants.fin_p(f[0], far, d["r"], t) * s)
			take(x + p.x, y - p.z, 0.15)
			keep_soft.append([x + p.x, y - p.z, 0.45])
	for q in 5:                                                    # bromeliads sitting on the roots and in the bark
		var a := rng.randf() * TAU
		var hh := rng.randf_range(1.4, 7.0)
		var p := Vector3(cos(a), 0, sin(a)) * r * 1.02
		plants["bromeliad"] = plants.get("bromeliad", [])
		plants["bromeliad"].append(Transform3D((Basis(Vector3(0, 1, 0).cross(p.normalized()).normalized(), 0.95) * Basis(Vector3.UP, a)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.5)), o + p + Vector3(0, hh, 0)))


# ================================================================ fallen trees
func _logs() -> void:
	for e: Array in plan.get("logs", []):
		var a := deg_to_rad(float(e[2]))
		var r := float(e[3])
		var ln := rng.randf_range(5.0, 8.4)
		var d2 := Vector2(sin(a), cos(a))
		var c := Vector2(e[0], e[1])
		var ok := true
		for q in 5:                                                 # it gives way to what's already there
			var p := c + d2 * (q - 2) * ln * 0.24
			ok = ok and clear_of(p.x, p.y, r - 0.5) and g.nature(p.x, p.y) > 0.6
		if not ok:
			continue
		var p0 := c - d2 * ln * 0.5
		var p1 := c + d2 * ln * 0.5
		var w0 := W(p0.x, p0.y, g.nature(p0.x, p0.y) + r * 0.62)
		var w1 := W(p1.x, p1.y, g.nature(p1.x, p1.y) + r * 0.62)
		place = g.place_at(c.x, c.y)
		var fresh := c.x > 194.0 and c.y > 150.0                    # felled by the bulldozers: pale at the ends, no moss
		var m := geo(c.x, c.y)
		_limb(w0, w1, r, r * 0.84, 12)
		var dir := (w1 - w0).normalized()
		for k: Array in [[w0, -dir, r], [w1, dir, r * 0.84]]:
			m.tube(k[0], (k[0] as Vector3) + (k[1] as Vector3) * 0.01, k[2], float(k[2]) * 0.98, 11, Kit.C(Kit.WOOD, 0.78, 0.58, 0.36) if fresh else shade(BARK, 1.2), false, true)
		for q in 3:
			var b := w0.lerp(w1, rng.randf_range(0.2, 0.9))
			var o := (dir.cross(Vector3.UP) * rng.randf_range(-1, 1) + Vector3.UP * rng.randf_range(0.2, 0.9)).normalized()
			_limb(b, b + o * (r + rng.randf_range(0.3, 0.9)), 0.09, 0.03, 6)
		if not fresh:
			for q in 44:
				var o := (dir.cross(Vector3.UP) * vis.randf_range(-0.9, 0.9) + Vector3.UP).normalized()
				House.leaf(geo(c.x, c.y, true), vis, w0.lerp(w1, vis.randf()) + o * r * 0.98, vis.randf_range(0.08, 0.24), Color(0.24, 0.42, 0.09) * vis.randf_range(0.6, 1.4))
			for q in 2:
				var p := w0.lerp(w1, rng.randf_range(0.15, 0.85)) + Vector3(0, r * 0.92, 0)
				plants["bromeliad"] = plants.get("bromeliad", [])
				plants["bromeliad"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), p))
		var yaw := atan2(dir.x, dir.z)
		sol.cbox((w0 + w1) * 0.5 - Vector3(0, 0.12, 0), Vector3(r * 1.62, r * 1.70, ln), yaw, "wood")
		cover_boxes.append([W(c.x, c.y, g.nature(c.x, c.y)), Vector3(r * 1.9, maxf(r * 1.42, 0.72), ln), yaw, place])
		for q in 5:
			var p := c + d2 * (q - 2) * ln * 0.24
			take(p.x, p.y, r)
			keep_soft.append([p.x, p.y, r + 0.2])


## Lianas from kapok to kapok, hanging in long bows.
func _lianas() -> void:
	var all := []
	for k in ["kapok0", "kapok1", "kapok2", "tall"]:
		all.append_array(plants.get(k, []))
	var made := 0
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Vector3 = (all[i] as Transform3D).origin
			var b: Vector3 = (all[j] as Transform3D).origin
			var d := a.distance_to(b)
			if d > 15.0 or d < 5.0 or made > 90 or absf(a.x) > 134.0 or absf(a.z) > 124.0 or vis.randf() < 0.80:
				continue
			made += 1
			_bow(a + Vector3(0, vis.randf_range(7.5, 14.0), 0), b + Vector3(0, vis.randf_range(7.5, 14.0), 0), vis.randf_range(2.0, 5.0), vis.randf_range(0.03, 0.08), 12)


func _bow(a: Vector3, b: Vector3, low: float, th: float, n: int) -> void:
	var last := a
	var m := _geo_at((a + b) * 0.5)
	for q in range(1, n + 1):
		var t := float(q) / n
		var p := a.lerp(b, t) - Vector3(0, low * 4.0 * t * (1.0 - t), 0)
		m.tube(last, p, th, th, 5, BARK, false, false)
		if q % 3 == 1 and q < n:
			for e in 3:
				House.leaf(m, vis, p + Vector3(vis.randf_range(-0.2, 0.2), -vis.randf_range(0.0, 0.5), vis.randf_range(-0.2, 0.2)), vis.randf_range(0.15, 0.32), Color(0.20, 0.40, 0.08) * vis.randf_range(0.7, 1.4))
		last = p


## Strings of coloured flags across the village square, from the big hut's roof to the walks.
func _beards() -> void:
	var c := W(105.8, 130.0, 3.3 + 6.4)
	for e: Vector2 in [Vector2(98.2, 123.0), Vector2(113.4, 123.0), Vector2(98.2, 137.0), Vector2(113.4, 137.0)]:
		var b := W(e.x, e.y, 3.3)
		var m := geo(e.x, e.y)
		m.tube(b, b + Vector3(0, 3.0, 0), 0.06, 0.05, 7, POST, false, true)
		solid(e.x - 0.07, e.y - 0.07, 3.3, e.x + 0.07, e.y + 0.07, 6.2, "wood")
		var top := b + Vector3(0, 2.95, 0)
		var a := c + (Vector3(top.x, c.y, top.z) - c).normalized() * 3.7 - Vector3(0, 0.15, 0)
		var n := 22
		var s := func(t: float) -> Vector3: return a.lerp(top, t) - Vector3(0, 2.4 * t * (1.0 - t), 0)
		for q in n:
			var p0: Vector3 = s.call(float(q) / n)
			var p1: Vector3 = s.call(float(q + 1) / n)
			m.tube(p0, p1, 0.008, 0.008, 3, STEEL, false, false)
			var f := (p1 - p0).normalized()
			for k: float in [1.0, -1.0]:
				m.tri(p0 + f * 0.03, p1 - f * 0.03, (p0 + p1) * 0.5 - Vector3(0, 0.30, 0), f.cross(Vector3.UP).normalized() * k, Kit.CK(Kit.CLOTH, BRIGHT[q % 7]))


# ================================================================ things
func things() -> void:
	for e: Array in plan.get("things", []):
		if e[0] == "washing_line":
			var a := W(e[1], e[2], g.ground(e[1], e[2]))
			var b := W(e[3], e[4], g.ground(e[3], e[4]))
			_washing(a, b)
			continue
		place = g.place_at(e[1], e[2])
		put_thing(str(e[0]), e[1], e[2], deg_to_rad(float(e[3])) if e.size() > 3 else 0.0)


func thing(kind: String, x: float, y: float, yaw: float) -> void:
	var need: float = {"crates_big": 0.95, "drumstack": 0.6, "tyres": 0.4, "planks": 0.7, "generator": 1.0, "stump": 0.2, "woodpile": 1.6, "dugout_canoe": 1.0, "campfire": 0.4}.get(kind, -1.0)
	if need > 0.0 and not clear_of(x, y, need):
		push_warning("no room for the %s at %.1f, %.1f" % [kind, x, y])
		return
	match kind:
		"crates_big": _crates_big(x, y, yaw)
		"drumstack": _drumstack(x, y)
		"campfire": _campfire(x, y)
		"tyres": _tyres(x, y)
		"planks": _planks(x, y, yaw)
		"coils": _coils(x, y)
		"stump": _stump(x, y)
		"woodpile": _woodpile(x, y, yaw)
		"washing": _washing(W(x - 2.2, y, g.ground(x - 2.2, y)), W(x + 2.2, y, g.ground(x + 2.2, y)))
		"pole": _flagpole(x, y)
		"logseat": _logseat(x, y, yaw)
		"generator": _genset(x, y, yaw)
		"dugout_canoe":
			var xf := _xf(x, y, yaw, 0.22)
			_canoe(xf, 5.0, BRIGHT[2])
			for s: float in [-1.4, 1.4]:
				geo(x, y).obox(xf * Transform3D(Basis(), Vector3(0, -0.10, s)), Vector3(1.0, 0.2, 0.14), POST, 0)
			sol.cbox(xf * Vector3(0, 0.14, 0), Vector3(0.80, 0.72, 4.4), yaw, "wood")
			cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(0.9, 0.72, 4.4), yaw, place])
			take(x, y, 1.6)
			keep_soft.append([x, y, 1.6])
		"firewood":
			var m := geo(x, y)
			for q in 14:
				var p := _xf(x, y, yaw) * Vector3(0, 0.09 + (q / 5) * 0.17, -0.42 + (q % 5) * 0.20)
				var d := Basis(Vector3.UP, yaw).x * 0.34
				m.tube(p - d, p + d, 0.09, 0.08, 7, shade(BARK, rng.randf_range(0.8, 1.3)), true, true)
			take(x, y, 0.6)
			sol.cbox(_xf(x, y, yaw) * Vector3(0, 0.26, 0), Vector3(0.7, 0.5, 1.1), yaw, "wood")
		"baskets":
			for q in 4:
				_basket(geo(x, y, true), W(x + (q % 2) * 0.55 - 0.28, y + (q / 2) * 0.5 - 0.25, g.ground(x, y)), rng.randf_range(0.17, 0.24), q)
			sol.cbox(W(x, y, g.ground(x, y) + 0.16), Vector3(1.0, 0.32, 0.95), 0.0, "wood")
			take(x, y, 0.6)
		"pots":
			for q in 4:
				var o := W(x + (q % 2) * 0.5 - 0.25, y + (q / 2) * 0.42 - 0.2, g.ground(x, y))
				var s := rng.randf_range(0.8, 1.2)
				geo(x, y).tube(o, o + Vector3(0, 0.26 * s, 0), 0.12 * s, 0.21 * s, 11, JHouse.CLAY, false, false)
				geo(x, y).tube(o + Vector3(0, 0.26 * s, 0), o + Vector3(0, 0.46 * s, 0), 0.21 * s, 0.10 * s, 11, shade(JHouse.CLAY, 1.1), false, false)
				geo(x, y).tube(o + Vector3(0, 0.46 * s, 0), o + Vector3(0, 0.53 * s, 0), 0.10 * s, 0.13 * s, 11, JHouse.CLAY, false, true)
			sol.cbox(W(x, y, g.ground(x, y) + 0.2), Vector3(0.9, 0.42, 0.85), 0.0, "wood")
		"nets_rack": _nets(x, y, yaw)
		"flowerbed": _flowerbox(x, y)
		"bench2":
			var xf := _xf(x, y, yaw)
			geo(x, y).obox(xf * Transform3D(Basis(), Vector3(0, 0.44, 0)), Vector3(1.7, 0.06, 0.42), Kit.CK(Kit.PAINT, BRIGHT[int(x) % 5]), 0)
			geo(x, y).obox(xf * Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0, 0.76, 0.22)), Vector3(1.7, 0.30, 0.04), Kit.CK(Kit.PAINT, BRIGHT[int(x) % 5]), 0)
			for s: float in [-0.7, 0.7]:
				geo(x, y).obox(xf * Transform3D(Basis(), Vector3(s, 0.22, 0)), Vector3(0.08, 0.44, 0.36), POST, 1)
				geo(x, y).obox(xf * Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(s, 0.60, 0.22)), Vector3(0.07, 0.70, 0.05), POST, 1)
			sol.cbox(xf * Vector3(0, 0.25, 0.02), Vector3(1.7, 0.50, 0.46), yaw, "wood")
			take(x, y, 0.7)
		"hammock": _hammock(x, y, yaw)
		"tableset": _tableset(x, y)
		"fruit_table": _fruit_table(x, y, yaw)
		_: super.thing(kind, x, y, yaw)


func _basket(m: Kit.Geo, o: Vector3, r: float, what: int) -> void:
	m.tube(o, o + Vector3(0, r * 1.5, 0), r * 0.75, r, 11, STRAW_, false, false)
	m.tube(o + Vector3(0, r * 1.5, 0), o + Vector3(0, r * 1.62, 0), r * 1.07, r * 1.07, 11, shade(STRAW_, 0.75), false, true)
	var c: Color = [Color(0.96, 0.66, 0.12), Color(0.88, 0.28, 0.14), Color(0.44, 0.66, 0.18), Color(0.62, 0.30, 0.52)][what % 4]
	for q in 9:
		var a := q * 2.4
		var e := r * 0.72 * sqrt(q / 9.0)
		m.dome(o + Vector3(cos(a) * e, r * 1.62 + 0.02, sin(a) * e), Vector3(0.055, 0.055, 0.055), 7, 4, Kit.CK(Kit.PLAIN, c * vis.randf_range(0.82, 1.1)), -0.5)


func _crates_big(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.25)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var green := Kit.C(Kit.WOOD, 0.27, 0.32, 0.18)
	for e: Array in [[-0.62, 0.0, 0.0, 1.15, green], [0.62, 0.0, 0.04, 1.10, PINE], [-0.10, 1.15, 0.0, 0.85, green]]:
		_crate(m, xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), Vector3(e[0], float(e[1]) + float(e[3]) * 0.5, e[2])), e[3], e[4])
	sol.cbox(xf * Vector3(0, 0.57, 0.02), Vector3(2.40, 1.14, 1.16), yaw, "wood")
	sol.cbox(xf * Vector3(-0.10, 1.56, 0), Vector3(0.88, 0.86, 0.88), yaw, "wood")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(2.40, 1.14, 1.16), yaw, place])


## Oil drums that don't explode: blue, green and yellow, lying and standing. (The red ones are the game's.)
func _drumstack(x: float, y: float) -> void:
	take(x, y, 0.9)
	var m := geo(x, y)
	var h: float = g.ground(x, y)
	var cols := [Kit.C(Kit.METAL, 0.12, 0.26, 0.38), Kit.C(Kit.METAL, 0.20, 0.33, 0.18), Kit.C(Kit.METAL, 0.66, 0.50, 0.10)]
	for q in 4:
		var o := W(x + (q % 2) * 0.64 - 0.32, y + (q / 2) * 0.64 - 0.32, h)
		var c: Color = cols[(q + int(x)) % 3]
		m.tube(o, o + Vector3(0, 0.88, 0), 0.29, 0.29, 13, c, false, true)
		for e: float in [0.02, 0.29, 0.57, 0.84]:
			m.tube(o + Vector3(0, e, 0), o + Vector3(0, e + 0.035, 0), 0.305, 0.305, 13, c, false, true)
	sol.cbox(W(x, y, h + 0.44), Vector3(1.24, 0.88, 1.24), 0.0, "metal")
	cover_boxes.append([W(x, y, h), Vector3(1.24, 0.88, 1.24), 0.0, place])


func _campfire(x: float, y: float) -> void:
	take(x, y, 0.8)
	keep_soft.append([x, y, 1.6])
	var m := geo(x, y)
	var o := W(x, y, g.ground(x, y))
	for q in 9:
		var a := q * TAU / 9.0
		m.dome(o + Vector3(cos(a) * 0.55, 0.02, sin(a) * 0.55), Vector3(0.15, 0.13, 0.15), 7, 3, Kit.C(Kit.CONCRETE, 0.42, 0.40, 0.36))
	for q in 5:
		var a := q * TAU / 5.0
		m.tube(o + Vector3(cos(a) * 0.40, 0.04, sin(a) * 0.40), o + Vector3(cos(a + 0.4) * -0.05, 0.34, sin(a + 0.4) * -0.05), 0.05, 0.04, 6, shade(BARK, 0.5), true, true)
	m.dome(o, Vector3(0.24, 0.07, 0.24), 9, 3, Kit.C(Kit.GLOW, 0.9, 0.26, 0.05))
	for s: float in [-0.75, 0.75]:
		m.tube(o + Vector3(s, -0.1, 0), o + Vector3(s, 1.05, 0), 0.03, 0.025, 5, POST)
	m.tube(o + Vector3(-0.8, 1.02, 0), o + Vector3(0.8, 1.02, 0), 0.022, 0.022, 5, STEEL, true, true)
	m.tube(o + Vector3(0, 0.50, 0), o + Vector3(0, 0.74, 0), 0.15, 0.17, 11, Kit.C(Kit.METAL, 0.14, 0.14, 0.14), false, true)
	m.tube(o + Vector3(0, 0.74, 0), o + Vector3(0, 1.02, 0), 0.008, 0.008, 3, STEEL)
	sol.cbox(o + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), 0.4, "stone")


func _tyres(x: float, y: float) -> void:
	take(x, y, 0.7)
	var h: float = g.ground(x, y)
	for q in 4:
		var o := W(x + rng.randf_range(-0.05, 0.05), y + rng.randf_range(-0.05, 0.05), h + 0.13 + q * 0.25)
		for e in 10:
			var a := e * TAU / 10.0
			var b := (e + 1) * TAU / 10.0
			geo(x, y).tube(o + Vector3(cos(a), 0, sin(a)) * 0.36, o + Vector3(cos(b), 0, sin(b)) * 0.36, 0.125, 0.125, 6, JHouse.RUBBER, false, false)
	sol.cbox(W(x, y, h + 0.5), Vector3(0.86, 1.0, 0.86), 0.0, "sand")
	cover_boxes.append([W(x, y, h), Vector3(0.9, 1.0, 0.9), 0.0, place])


func _planks(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.3)
	var xf := _xf(x, y, yaw)
	for q in 15:
		geo(x, y).obox(xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), Vector3(-0.44 + (q % 5) * 0.22, 0.10 + (q / 5) * 0.09, rng.randf_range(-0.1, 0.1))), Vector3(0.20, 0.07, 3.0), shade(PINE, rng.randf_range(0.8, 1.15)), 0)
	sol.cbox(xf * Vector3(0, 0.16, 0), Vector3(1.1, 0.34, 3.0), yaw, "wood")


func _coils(x: float, y: float) -> void:
	var h: float = g.ground(x, y)
	for q in 4:
		var o := W(x, y, h + 0.04 + q * 0.06)
		for e in 9:
			var a := e * TAU / 9.0
			var b := (e + 1) * TAU / 9.0
			geo(x, y, true).tube(o + Vector3(cos(a), 0, sin(a)) * (0.34 - q * 0.02), o + Vector3(cos(b), 0, sin(b)) * (0.34 - q * 0.02), 0.035, 0.035, 5, ROPE, false, false)


## What the bulldozers left: a stump cut off flat, its rings showing, sawdust round it.
func _stump(x: float, y: float) -> void:
	var h: float = g.ground(x, y)
	var r := rng.randf_range(0.34, 0.72)
	var hh := rng.randf_range(0.38, 0.72)
	var o := W(x, y, h)
	var m := geo(x, y)
	_limb(o - Vector3(0, 0.2, 0), o + Vector3(0, 0.16, 0), r * 1.35, r * 1.02, 11)
	_limb(o + Vector3(0, 0.16, 0), o + Vector3(0, hh, 0), r * 1.02, r * 0.95, 11)
	m.tube(o + Vector3(0, hh - 0.01, 0), o + Vector3(0, hh, 0), r * 0.95, r * 0.93, 11, Kit.C(Kit.WOOD, 0.80, 0.60, 0.38), false, true)
	m.tube(o + Vector3(0, hh, 0), o + Vector3(0, hh + 0.004, 0), r * 0.42, r * 0.41, 11, Kit.C(Kit.WOOD, 0.66, 0.44, 0.26), false, true)
	for q in 5:
		var a := q * TAU / 5.0 + x
		var d := Vector3(cos(a), 0, sin(a))
		_limb(o + d * r * 0.8 + Vector3(0, 0.16, 0), o + d * r * 2.0 - Vector3(0, 0.10, 0), 0.14, 0.05, 6)
	sol.cbox(o + Vector3(0, hh * 0.5 - 0.1, 0), Vector3(r * 1.75, hh + 0.2, r * 1.75), 0.4, "wood")
	if hh > 0.6:
		cover_boxes.append([o, Vector3(r * 1.9, hh + 0.1, r * 1.9), 0.4, place])
	take(x, y, r)
	keep_soft.append([x, y, r + 0.5])


func _woodpile(x: float, y: float, yaw: float) -> void:
	take(x, y, 2.0)
	keep_soft.append([x, y, 2.6])
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var rows := [4, 3, 2]
	for k in 3:
		for q in rows[k]:
			var r := rng.randf_range(0.27, 0.33)
			var p := Vector3((q - (rows[k] - 1) * 0.5) * 0.64, 0.30 + k * 0.54, rng.randf_range(-0.25, 0.25))
			var a := xf * (p - Vector3(0, 0, 2.6))
			var b := xf * (p + Vector3(0, 0, 2.6))
			_limb(a, b, r, r * 0.92, 10)
			for e: Array in [[a, (a - b).normalized()], [b, (b - a).normalized()]]:
				m.tube(e[0], (e[0] as Vector3) + (e[1] as Vector3) * 0.01, r * 0.97, r * 0.95, 10, Kit.C(Kit.WOOD, 0.80, 0.60, 0.38), false, true)
	sol.cbox(xf * Vector3(0, 0.44, 0), Vector3(2.5, 0.9, 5.2), yaw, "wood")
	sol.cbox(xf * Vector3(0, 1.15, 0), Vector3(1.4, 0.8, 5.0), yaw, "wood")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(2.5, 1.2, 5.2), yaw, place])


## A line of washing in the village's colours.
func _washing(a: Vector3, b: Vector3) -> void:
	var m := _geo_at((a + b) * 0.5)
	for p: Vector3 in [a, b]:
		m.tube(p, p + Vector3(0, 2.15, 0), 0.035, 0.03, 6, POST, false, true)
	var p := a + Vector3(0, 2.1, 0)
	var q := b + Vector3(0, 2.1, 0)
	m.tube(p, q, 0.010, 0.010, 4, ROPE, false, false)
	var dir := (q - p).normalized()
	var s := 0.4
	var ln := p.distance_to(q)
	while s < ln - 0.9:
		var w := vis.randf_range(0.42, 0.80)
		var hh := vis.randf_range(0.45, 0.85)
		var c := Kit.CK(Kit.CLOTH, BRIGHT[vis.randi() % 7])
		var t0 := p + dir * s
		var t1 := p + dir * (s + w)
		var dn := Vector3(0, -hh, 0)
		m.hanging(t0, t1, dn, c)                                      # it swings from the line
		s += w + vis.randf_range(0.08, 0.35)


func _flagpole(x: float, y: float) -> void:
	take(x, y, 0.3)
	var o := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(o - Vector3(0, 0.2, 0), o + Vector3(0, 0.25, 0), 0.32, 0.26, 10, Kit.C(Kit.CONCRETE, 0.54, 0.51, 0.45), false, true)
	m.tube(o, o + Vector3(0, 7.2, 0), 0.055, 0.035, 8, STEEL, false, true)
	var a := o + Vector3(0.04, 7.0, 0)                                # the enemy's flag: grey with a black circle
	for q in 6:
		var x0 := q * 0.26
		var x1 := (q + 1) * 0.26
		var z0 := sin(q * 1.1) * 0.08
		var z1 := sin((q + 1) * 1.1) * 0.08
		for s: float in [1.0, -1.0]:
			m.face(a + Vector3(x0, 0, z0 + 0.004 * s), a + Vector3(x1, -0.02, z1 + 0.004 * s), a + Vector3(x1, -1.02, z1 + 0.004 * s), a + Vector3(x0, -1.0, z0 + 0.004 * s), Kit.C(Kit.CLOTH, 0.44, 0.45, 0.45), Vector3(0, 0, s))
	for s: float in [1.0, -1.0]:
		m.tube(a + Vector3(0.78, -0.5, s * 0.03), a + Vector3(0.78, -0.5, s * 0.10), 0.28, 0.28, 18, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.06), false, true)
	sol.cbox(o + Vector3(0, 3.0, 0), Vector3(0.16, 6.4, 0.16), 0.0, "metal")


func _logseat(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.1):
		return
	take(x, y, 0.8)
	var xf := _xf(x, y, yaw)
	_limb(xf * Vector3(-0.9, 0.24, 0), xf * Vector3(0.9, 0.24, 0), 0.24, 0.22, 10)
	for s: float in [-0.9, 0.9]:
		geo(x, y).tube(xf * Vector3(s, 0.24, 0), xf * Vector3(s * 1.01, 0.24, 0), 0.23, 0.225, 10, Kit.C(Kit.WOOD, 0.70, 0.54, 0.34), false, true)
	sol.cbox(xf * Vector3(0, 0.22, 0), Vector3(1.8, 0.44, 0.42), yaw, "wood")


func _genset(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.2)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.12, 0)), Vector3(1.3, 0.24, 2.5), STEEL, 1)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.85, 0)), Vector3(1.1, 1.2, 2.2), Kit.C(Kit.METAL, 0.22, 0.34, 0.20), 1)
	for q in 7:
		m.obox(xf * Transform3D(Basis(), Vector3(0.56, 0.6 + q * 0.10, -0.4)), Vector3(0.02, 0.05, 0.9), JHouse.DARK, 0)
	m.tube(xf * Vector3(0, 1.45, 0.7), xf * Vector3(0, 2.1, 0.7), 0.07, 0.07, 8, Kit.C(Kit.METAL, 0.32, 0.20, 0.13), false, true)
	m.obox(xf * Transform3D(Basis(), Vector3(0.56, 1.0, 0.65)), Vector3(0.03, 0.45, 0.5), Kit.C(Kit.METAL, 0.62, 0.62, 0.58), 0)
	sol.cbox(xf * Vector3(0, 0.75, 0), Vector3(1.3, 1.5, 2.5), yaw, "metal")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(1.3, 1.5, 2.5), yaw, place])


func _nets(x: float, y: float, yaw: float) -> void:
	take(x, y, 0.8)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for s: float in [-1.0, 1.0]:
		m.tube(xf * Vector3(s, 0, 0), xf * Vector3(s, 1.9, 0), 0.045, 0.04, 6, POST)
	m.tube(xf * Vector3(-1.15, 1.85, 0), xf * Vector3(1.15, 1.85, 0), 0.04, 0.04, 6, POST, true, true)
	for q in 7:
		var c: Color = [Color(0.20, 0.44, 0.46), Color(0.70, 0.40, 0.18), Color(0.34, 0.46, 0.28)][q % 3]
		var u := -0.88 + q * 0.29
		var h := 0.5 + (q % 3) * 0.16
		for s: float in [1.0, -1.0]:
			m.face(xf * Vector3(u - 0.15, 1.84, 0.05 * s), xf * Vector3(u + 0.15, 1.84, 0.05 * s), xf * Vector3(u + 0.09, h, 0.10 * s), xf * Vector3(u - 0.11, h + 0.06, 0.10 * s), Kit.CK(Kit.BURLAP, c), xf.basis.z * s)
	for q in 8:
		geo(x, y, true).dome(xf * Vector3(-0.95 + q * 0.27, 1.88, 0.06), Vector3(0.06, 0.05, 0.05), 7, 4, Kit.C(Kit.PLAIN, 0.94, 0.52, 0.14), -1.2)
	sol.cbox(xf * Vector3(0, 0.95, 0), Vector3(2.1, 1.9, 0.18), yaw, "wood")


func _flowerbox(x: float, y: float) -> void:
	var h: float = g.ground(x, y)
	var m := geo(x, y)
	m.box(g.wx(x) - 0.42, h, g.wz(y) - 0.24, g.wx(x) + 0.42, h + 0.42, g.wz(y) + 0.24, Kit.CK(Kit.PAINT, BRIGHT[int(x * 3.0 + y) % 7]), 1)
	m.box(g.wx(x) - 0.38, h + 0.42, g.wz(y) - 0.20, g.wx(x) + 0.38, h + 0.425, g.wz(y) + 0.20, Kit.C(Kit.DIRT, 0.30, 0.22, 0.14), 1)
	var c0: Color = BRIGHT[[0, 1, 3, 6][int(x + y) % 4]]
	for q in 90:
		var u := vis.randf_range(-0.42, 0.42)
		House.leaf(geo(x, y, true), vis, W(x + u, y + vis.randf_range(-0.22, 0.22), h + 0.44 + vis.randf() * (0.42 - u * u)), vis.randf_range(0.045, 0.09), c0 if q % 3 == 0 else Color(0.20, 0.42, 0.10))
	sol.cbox(W(x, y, h + 0.24), Vector3(0.84, 0.48, 0.48), 0.0, "wood")
	take(x, y, 0.35)


## Between two posts, in bright stripes. You can walk through under neither end: it's low.
func _hammock(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var c0: Color = BRIGHT[int(x) % 5]
	var c1: Color = BRIGHT[(int(x) + 2) % 7]
	for s: float in [-1.35, 1.35]:
		m.tube(xf * Vector3(s, 0, 0), xf * Vector3(s, 1.75, 0), 0.07, 0.055, 7, POST, false, true)
		m.tube(xf * Vector3(s, 1.5, 0), xf * Vector3(s * 0.70, 1.02, 0), 0.012, 0.012, 4, ROPE)
	var n := 9
	for q in n:
		var t0 := lerpf(-1.0, 1.0, float(q) / n)
		var t1 := lerpf(-1.0, 1.0, float(q + 1) / n)
		var sag := func(t: float) -> float: return 0.55 + 0.47 * t * t
		for e in 4:
			var z0 := lerpf(-0.36, 0.36, e / 4.0)
			var z1 := lerpf(-0.36, 0.36, (e + 1) / 4.0)
			var p := func(t: float, z: float) -> Vector3: return xf * Vector3(t * 0.96, float(sag.call(t)) + z * z * 1.1 * (1.0 - 0.6 * absf(t)), z * (1.0 - 0.55 * t * t))
			for s: float in [1.0, -1.0]:
				m.face(p.call(t0, z0), p.call(t1, z0), p.call(t1, z1), p.call(t0, z1), Kit.CK(Kit.CLOTH, c0 if q % 2 == 0 else c1), Vector3(0, s, 0))
	sol.cbox(xf * Vector3(0, 0.62, 0), Vector3(2.1, 0.55, 0.62), yaw, "sand")
	for s: float in [-1.35, 1.35]:
		sol.cbox(xf * Vector3(s, 0.85, 0), Vector3(0.14, 1.7, 0.14), yaw, "wood")
	take(x, y, 1.1)


func _tableset(x: float, y: float) -> void:
	take(x, y, 1.2)
	var o := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.obox(Transform3D(Basis(), o + Vector3(0, 0.74, 0)), Vector3(2.4, 0.06, 0.85), BOARD, 0)
	for s: float in [-1.0, 1.0]:
		m.obox(Transform3D(Basis(), o + Vector3(s, 0.36, 0)), Vector3(0.10, 0.72, 0.70), POST, 1)
		m.obox(Transform3D(Basis(), o + Vector3(0, 0.43, s * 0.76)), Vector3(2.2, 0.05, 0.30), Kit.CK(Kit.PAINT, BRIGHT[1 if s > 0.0 else 2]), 0)
		for e: float in [-0.9, 0.9]:
			m.obox(Transform3D(Basis(), o + Vector3(e, 0.20, s * 0.76)), Vector3(0.08, 0.42, 0.26), POST, 1)
		sol.cbox(o + Vector3(0, 0.23, s * 0.76), Vector3(2.2, 0.46, 0.30), 0.0, "wood")
	for q in 5:
		m.tube(o + Vector3(-0.9 + q * 0.45, 0.77, 0.2 - (q % 2) * 0.4), o + Vector3(-0.9 + q * 0.45, 0.785, 0.2 - (q % 2) * 0.4), 0.11, 0.13, 10, Kit.CK(Kit.PLAIN, BRIGHT[(q * 2 + 5) % 7]), false, true)
	_basket(m, o + Vector3(0.1, 0.77, 0), 0.13, 0)
	sol.cbox(o + Vector3(0, 0.38, 0), Vector3(2.4, 0.78, 0.85), 0.0, "wood")
	cover_boxes.append([o, Vector3(2.4, 0.78, 0.85), 0.0, place])


func _fruit_table(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.0)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.72, 0)), Vector3(2.0, 0.06, 0.75), BOARD, 0)
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.40, 0)), Vector3(1.9, 0.60, 0.68), Kit.CK(Kit.PLAIN, BRIGHT[3]), 3)
	for q in 4:
		_basket(m, xf * Vector3(-0.72 + q * 0.48, 0.75, 0.0), 0.17, q)
	sol.cbox(xf * Vector3(0, 0.38, 0), Vector3(2.0, 0.78, 0.75), yaw, "wood")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(2.0, 0.78, 0.75), yaw, place])


# ================================================================ nodes: the bulldozers and the fuel tanks
## A yellow bulldozer; it looks towards -Z. burnt = after the bang.
static func dozer_geo(burnt: bool) -> Kit.Geo:
	var m := Kit.Geo.new()
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var soot := func(c: Color) -> Color: return Color(lerpf(c.r, 0.07, 0.86), lerpf(c.g, 0.06, 0.88), lerpf(c.b, 0.05, 0.86), Kit.METAL / 255.0) if burnt else c
	var yellow: Color = soot.call(DOZER)
	var dark: Color = soot.call(Kit.C(Kit.METAL, 0.12, 0.12, 0.12))
	var steel: Color = soot.call(Kit.C(Kit.METAL, 0.44, 0.42, 0.38))
	var bx_ := func(c: Vector3, s: Vector3, col: Color, rx: float = 0.0, rz: float = 0.0) -> void:
		m.obox(Transform3D(Basis(Vector3.RIGHT, rx) * Basis(Vector3(0, 0, 1), rz), c), s, col, 0)
	for s: float in [-1.0, 1.0]:                                     # tracks: plates round a loop, wheels inside
		var x := s * 1.15
		var loop := []
		for q in 9:
			loop.append(Vector3(x, 0.52 - cos(q * PI / 8.0) * -0.44, -1.70 - sin(q * PI / 8.0) * 0.44))
		for q in 9:
			loop.append(Vector3(x, 0.52 - cos(q * PI / 8.0) * 0.44, 1.70 + sin(q * PI / 8.0) * 0.44))
		var ring := []
		for q in loop.size():
			var a: Vector3 = loop[q]
			var b: Vector3 = loop[(q + 1) % loop.size()]
			var k := maxi(1, roundi(a.distance_to(b) / 0.24))
			for e in k:
				ring.append(a.lerp(b, float(e) / k))
		for q in ring.size():
			var a: Vector3 = ring[q]
			var b: Vector3 = ring[(q + 1) % ring.size()]
			var d := (b - a).normalized()
			var up := Vector3(1, 0, 0).cross(d)
			if burnt and s > 0.0 and q % ring.size() < 7:
				continue
			m.obox(Transform3D(Basis(Vector3(1, 0, 0), up, d), (a + b) * 0.5), Vector3(0.56, 0.07, 0.21), dark, 0)
			m.obox(Transform3D(Basis(Vector3(1, 0, 0), up, d), (a + b) * 0.5 - up * 0.05), Vector3(0.54, 0.06, 0.03), steel, 0)
		for q in 6:
			m.tube(Vector3(x - 0.2, 0.36, -1.5 + q * 0.6), Vector3(x + 0.2, 0.36, -1.5 + q * 0.6), 0.20, 0.20, 11, steel, true, true)
		for z: float in [-1.70, 1.70]:
			m.tube(Vector3(x - 0.24, 0.52, z), Vector3(x + 0.24, 0.52, z), 0.36, 0.36, 14, yellow, true, true)
			m.tube(Vector3(x - 0.26, 0.52, z), Vector3(x + 0.26, 0.52, z), 0.14, 0.14, 9, dark, true, true)
		bx_.call(Vector3(x, 0.62, 0), Vector3(0.36, 0.40, 3.2), yellow)
		bx_.call(Vector3(s * 1.15, 1.10, 0.6), Vector3(0.62, 0.08, 2.0), yellow)          # mudguards
	bx_.call(Vector3(0, 0.85, 0.1), Vector3(1.7, 0.7, 3.5), dark)
	bx_.call(Vector3(0, 1.42, -0.95), Vector3(1.15, 0.80, 1.75), yellow, 0.0 if not burnt else 0.05)      # the engine
	bx_.call(Vector3(0, 1.84, -0.95), Vector3(1.0, 0.08, 1.7), yellow, 0.0 if not burnt else -0.35)
	bx_.call(Vector3(0, 1.40, -1.84), Vector3(1.0, 0.72, 0.05), dark)
	for q in 6:
		bx_.call(Vector3(0, 1.12 + q * 0.11, -1.87), Vector3(0.95, 0.03, 0.03), steel)
	m.tube(Vector3(0.34, 1.85, -0.9), Vector3(0.34, 2.75, -0.9), 0.06, 0.06, 9, dark, false, true)
	m.tube(Vector3(-0.34, 1.85, -0.5), Vector3(-0.34, 2.25, -0.5), 0.12, 0.12, 9, dark, false, true)
	# the cab: a seat under a roof on four posts
	bx_.call(Vector3(0, 1.30, 0.75), Vector3(1.5, 0.35, 1.5), yellow)
	bx_.call(Vector3(0, 1.62, 1.05), Vector3(0.55, 0.14, 0.5), dark)
	bx_.call(Vector3(0, 1.92, 1.32), Vector3(0.55, 0.6, 0.12), dark)
	bx_.call(Vector3(0, 1.80, 0.10), Vector3(0.9, 0.5, 0.18), yellow)
	for e: Vector2 in [Vector2(-0.7, 0.05), Vector2(0.7, 0.05), Vector2(0.7, 1.55), Vector2(-0.7, 1.55)]:
		var lean := Vector3(r.randf_range(-0.2, 0.2), 0, r.randf_range(-0.2, 0.2)) if burnt else Vector3.ZERO
		m.tube(Vector3(e.x, 1.45, e.y), Vector3(e.x, 2.90 if not burnt else 2.45, e.y) + lean, 0.05, 0.05, 6, dark, false, false)
	bx_.call(Vector3(0, 2.94 if not burnt else 2.46, 0.8), Vector3(1.7, 0.09, 1.8), yellow, 0.0 if not burnt else 0.22, 0.0 if not burnt else 0.13)
	if not burnt:
		for s: float in [-0.6, 0.6]:
			m.tube(Vector3(s, 3.02, -0.06), Vector3(s, 3.02, -0.18), 0.09, 0.11, 10, dark, true, false)
			m.tube(Vector3(s, 3.02, -0.17), Vector3(s, 3.02, -0.18), 0.095, 0.095, 10, Kit.C(Kit.PLAIN, 0.96, 0.94, 0.80), false, true)
		m.tube(Vector3(0.6, 2.98, 1.4), Vector3(0.6, 3.14, 1.4), 0.07, 0.06, 9, Kit.C(Kit.GLOW, 1.0, 0.55, 0.08), false, true)
	# the blade
	var bz := -2.75
	var drop := 0.0 if not burnt else -0.12
	var prof := [Vector2(0.10, -0.10), Vector2(0.42, 0.10), Vector2(0.78, 0.16), Vector2(1.12, 0.08), Vector2(1.38, -0.10)]
	var tilt := Basis(Vector3(0, 0, 1), 0.0 if not burnt else 0.10)
	for q in 4:
		var a := Vector3(0, prof[q].x + drop, bz + prof[q].y)
		var b := Vector3(0, prof[q + 1].x + drop, bz + prof[q + 1].y)
		var hw := Vector3(1.85, 0, 0)
		var c := yellow if q > 0 else steel
		m.face(tilt * (a - hw), tilt * (a + hw), tilt * (b + hw), tilt * (b - hw), c, Vector3(0, 0, -1))
		var th := Vector3(0, 0, 0.12)
		m.face(tilt * (a - hw + th), tilt * (a + hw + th), tilt * (b + hw + th), tilt * (b - hw + th), c, Vector3(0, 0, 1))
		for s: float in [-1.0, 1.0]:
			m.face(tilt * (a + hw * s), tilt * (b + hw * s), tilt * (b + hw * s + th), tilt * (a + hw * s + th), c, Vector3(s, 0, 0))
	var tp := Vector3(0, prof[4].x + drop, bz + prof[4].y)
	m.face(tilt * (tp - Vector3(1.85, 0, 0)), tilt * (tp + Vector3(1.85, 0, 0)), tilt * (tp + Vector3(1.85, 0, 0.12)), tilt * (tp + Vector3(-1.85, 0, 0.12)), yellow, Vector3.UP)
	for s: float in [-1.0, 1.0]:
		m.tube(Vector3(s * 1.55, 0.50 + drop, bz + 0.20), Vector3(s * 1.50, 0.50, 0.3), 0.10, 0.10, 7, yellow, true, true)
		m.tube(Vector3(s * 0.55, 1.05 + drop, bz + 0.20), Vector3(s * 0.55, 1.35, -1.7), 0.05, 0.05, 7, steel, true, true)
		m.tube(Vector3(s * 0.55, 1.35, -1.7), Vector3(s * 0.55, 1.50, -1.1), 0.09, 0.09, 8, dark, true, true)
	bx_.call(Vector3(0, 0.85, 2.05), Vector3(1.6, 0.35, 0.35), yellow)      # the ripper at the back
	for q in 3:
		m.tube(Vector3(-0.6 + q * 0.6, 0.85, 2.15), Vector3(-0.6 + q * 0.6, 0.15, 2.40), 0.07, 0.03, 6, steel, true, true)
	return m


static func dozer_solid() -> Kit.Sol:
	var s := Kit.Sol.new()
	s.cbox(Vector3(0, 1.0, 0.1), Vector3(2.9, 2.2, 4.5), 0.0, "metal")
	s.cbox(Vector3(0, 0.6, -2.62), Vector3(3.7, 1.55, 0.62), 0.0, "metal")
	s.cbox(Vector3(0, 2.4, 0.8), Vector3(1.7, 1.2, 1.8), 0.0, "metal")
	return s


## A fuel tank as big as a hut, with a ladder, a gauge and a triangle that says keep away with fire.
static func tank_geo(k: int, burnt: bool) -> Kit.Geo:
	var m := Kit.Geo.new()
	var r := RandomNumberGenerator.new()
	r.seed = 9 + k
	var R := 2.9
	var H := 4.6
	var skin := Kit.C(Kit.METAL, 0.50, 0.56, 0.44) if k == 0 else Kit.C(Kit.METAL, 0.62, 0.62, 0.52)
	var dark := Kit.C(Kit.METAL, 0.14, 0.15, 0.14)
	m.tube(Vector3(0, -0.4, 0), Vector3(0, 0.16, 0), R + 0.5, R + 0.45, 28, Kit.C(Kit.CONCRETE, 0.52, 0.49, 0.42), false, true)
	if burnt:
		var n := 22
		for q in n:                                                  # torn open like a tin: jagged plates bent outwards
			var a0 := q * TAU / n
			var a1 := (q + 1) * TAU / n
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var h := 0.7 + 2.0 * absf(sin(q * 1.7)) * r.randf_range(0.5, 1.0)
			var bend := (d0 + d1) * 0.5 * r.randf_range(0.0, 0.8)
			var c := Kit.C(Kit.METAL, 0.08, 0.07, 0.06) if q % 3 else Kit.C(Kit.METAL, 0.20, 0.11, 0.06)
			for s: float in [1.0, -1.0]:
				m.face(d0 * R + Vector3(0, 0.16, 0), d1 * R + Vector3(0, 0.16, 0), d1 * R + bend + Vector3(0, h, 0), d0 * R + bend + Vector3(0, h * r.randf_range(0.7, 1.0), 0), c, (d0 + d1) * s)
		for q in 7:
			var a := r.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.4, R - 0.5)
			m.obox(Transform3D(Basis(Vector3(r.randf(), 1, r.randf()).normalized(), r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.6, 0.6)), p + Vector3(0, 0.35, 0)), Vector3(r.randf_range(0.8, 1.7), 0.04, r.randf_range(0.6, 1.3)), Kit.C(Kit.METAL, 0.09, 0.08, 0.07), 0)
		return m
	m.tube(Vector3(0, 0.16, 0), Vector3(0, H, 0), R, R, 30, skin, false, false)
	m.tube(Vector3(0, H, 0), Vector3(0, H + 0.55, 0), R, 0.5, 30, Color(skin.r * 0.9, skin.g * 0.9, skin.b * 0.9, skin.a), false, true)
	for h: float in [0.2, 1.6, 3.0, H - 0.12]:
		m.tube(Vector3(0, h, 0), Vector3(0, h + 0.10, 0), R + 0.05, R + 0.05, 30, Color(skin.r * 0.78, skin.g * 0.78, skin.b * 0.78, skin.a), false, true)
	for s: float in [-0.24, 0.24]:                                   # the ladder, on the south side
		m.tube(Vector3(s, 0.2, R + 0.18), Vector3(s, H + 0.7, R + 0.18), 0.025, 0.025, 5, dark)
	for q in 15:
		m.tube(Vector3(-0.24, 0.45 + q * 0.29, R + 0.18), Vector3(0.24, 0.45 + q * 0.29, R + 0.18), 0.016, 0.016, 4, dark, false, false)
	m.tube(Vector3(0, H + 0.5, 0), Vector3(0, H + 0.95, 0), 0.22, 0.22, 10, dark, false, true)
	# pipe, wheel and gauge on the north side, where you stand
	m.tube(Vector3(1.0, 0.55, -R + 0.1), Vector3(1.0, 0.55, -R - 0.42), 0.12, 0.12, 9, dark, true, true)
	m.tube(Vector3(1.0, 0.55, -R - 0.36), Vector3(1.0, 0.1, -R - 0.36), 0.10, 0.10, 9, dark, false, false)
	m.tube(Vector3(1.0, 0.67, -R - 0.3), Vector3(1.0, 0.95, -R - 0.3), 0.02, 0.02, 5, dark)
	m.tube(Vector3(1.0, 0.95, -R - 0.3), Vector3(1.0, 0.98, -R - 0.3), 0.17, 0.17, 14, Kit.C(Kit.METAL, 0.80, 0.58, 0.10), true, true)
	var bs := Basis(Vector3.UP, PI)
	var f := Vector3(-0.4, 2.35, -R - 0.075)
	m.tri(f + bs * Vector3(-0.62, -0.50, 0), f + bs * Vector3(0.62, -0.50, 0), f + bs * Vector3(0, 0.62, 0), Vector3(0, 0, -1), Kit.C(Kit.PLAIN, 0.06, 0.06, 0.05))
	m.tri(f + bs * Vector3(-0.52, -0.44, 0.006), f + bs * Vector3(0.52, -0.44, 0.006), f + bs * Vector3(0, 0.50, 0.006), Vector3(0, 0, -1), Kit.C(Kit.PLAIN, 1.0, 0.76, 0.08))
	for e: Array in [[0.0, -0.16, 0.17, 0.40], [-0.10, -0.24, 0.10, 0.24], [0.11, -0.23, 0.10, 0.27]]:      # a flame
		var o := f + bs * Vector3(e[0], e[1], 0.012)
		m.tri(o + bs * Vector3(-float(e[2]), -0.10, 0), o + bs * Vector3(float(e[2]), -0.10, 0), o + bs * Vector3(0, e[3], 0), Vector3(0, 0, -1), Kit.C(Kit.PLAIN, 0.06, 0.06, 0.05))
	return m


static func tank_solid() -> Kit.Sol:
	var s := Kit.Sol.new()
	for q in 3:
		s.cbox(Vector3(0, 2.1, 0), Vector3(5.6, 5.6, 2.9), q * PI / 3.0, "metal")
	return s
