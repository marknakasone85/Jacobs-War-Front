extends RefCounted
## Everything out of doors that isn't a house or the ground, for any place: walls, sandbags, piles of crates, carts, lamps,
## boats, trees, and the invisible edges. town_props.gd (the harbour) and a place's own props file extend this.
## Plan coordinates, like place_ground.gd. make() is safe on a worker thread; place_base.gd makes the nodes.
##
## An extending file says what to build in parts(): a list of functions; each gets the same random numbers every time.
## The plan can also ask for things by itself (see things() below):
##   "sandbags": [[x, y] or [x, y, turned (degrees)]]      a wall of sandbags, 4 m long
##   "lamps_lit": false                                    the street lamps are off (daylight)
##   "things":   [[kind, x, y] or [kind, x, y, degrees]]   kinds: see _stack(), and tree kinds: olive fig cypress orange
##                                                          jacaranda scrub ("ring:fig" = in a stone ring), "lamp", "table"
##   "edges":    [[[x, y], [x, y], ...], ...]              invisible walls for people (bullets go through)
##   "walls":    [[kind, x0, y0, x1, y1], ...]             along x or y, following the ground: "parapet" (chest high, cover),
##                                                          "railing" (iron, you see and shoot through it), "wall" (2.4 m)
##   "blocks":   [[x, y, w, d, floors, roof, colour], ...] closed houses with painted-on windows, for behind the edges.
##                                                          roof "tile" or "flat"; colour [r, g, b] or [r, g, b, kind]
##   "ways":     [{"kind", "from", "to", "at", "w": 1.4, "floor": [k0, k1]}]    from one house's roof to another's (the higher
##                                                          one first), at that x (or y, when they stand side by side):
##                                                          "plank", "bridge" (with rails), "stairs", "step" (both level),
##                                                          "drop" (you can only jump down). A floor below the roof = a door
##                                                          there. place_base.gd opens the parapets.

const Kit := preload("res://scripts/line/town_kit.gd")
const Ground := preload("res://scripts/line/place_ground.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")
const House := preload("res://scripts/line/town_house.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")
const Breaks := preload("res://scripts/line/breakables.gd")

const CHUNK := 64.0
const WHITE := Color(0.86, 0.84, 0.79, 0.0)
const MASON := Color(0.60, 0.55, 0.47, 1 / 255.0)
const OAK := Rooms.OAK
const PINE := Rooms.PINE
const IRON := Rooms.IRON
const DECK := Color(0.46, 0.38, 0.29, 22 / 255.0)

var g: Ground
var plan: Dictionary
var quality := 1
var rng := RandomNumberGenerator.new()          # where things stand (the same at every quality: the walking map depends on it)
var vis := RandomNumberGenerator.new()          # leaves, washing: looks only
var big := {}              # chunk -> Geo: seen from everywhere
var small := {}            # chunk -> Geo: only from close by
var sol := Kit.Sol.new()
var walls: Array = []      # invisible edges: [centre, size, yaw]
var cover_boxes: Array = []
var posts: Array = []
var trees := {}            # kind -> Array[Transform3D]
var taken: Array = []      # [x, y, radius] of things already standing about
var doors: Array = []      # [x, y] just outside every door
var place := ""
var breaks: Array = []     # what explosions can bring down: see mark() and breakable()
var ways: Array = []       # {kind, a: [x, y, h], b: [x, y, h], dir: the way it goes, w}: worked out by place_base.gd


# ================================================================ all of it
func make() -> void:
	vis.seed = 77
	_reserve()
	var part := 0
	for f: Callable in parts():
		part += 1
		rng.seed = 5150 + part * 101
		f.call()


func parts() -> Array:
	return [sandbag_walls, low_walls, blocks, roof_ways, things, edges]


# ================================================================ boxes and edges
func geo(x: float, y: float, near: bool = false) -> Kit.Geo:
	var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
	var d: Dictionary = small if near else big
	if not d.has(key):
		d[key] = Kit.Geo.new()
	return d[key]


func W(x: float, y: float, h: float) -> Vector3:
	return g.W(x, y, h)


## An upright box from plan corner to plan corner.
func bx(x0: float, y0: float, h0: float, x1: float, y1: float, h1: float, col: Color, surf: String = "", skip: int = 0, near: bool = false) -> void:
	geo((x0 + x1) * 0.5, (y0 + y1) * 0.5, near).box(g.wx(x0), h0, g.wz(y1), g.wx(x1), h1, g.wz(y0), col, skip)
	if surf != "":
		sol.box(g.wx(x0), h0, g.wz(y1), g.wx(x1), h1, g.wz(y0), surf)


func solid(x0: float, y0: float, h0: float, x1: float, y1: float, h1: float, surf: String) -> void:
	sol.box(g.wx(x0), h0, g.wz(y1), g.wx(x1), h1, g.wz(y0), surf)


func cover(x: float, y: float, h: float, size: Vector3, yaw: float) -> void:
	cover_boxes.append([W(x, y, h), size, yaw, place])


func edge(x0: float, y0: float, x1: float, y1: float, h0: float = -3.0, h1: float = 34.0) -> void:
	var a := W(x0, y0, 0)
	var b := W(x1, y1, 0)
	var d := b - a
	walls.append([(a + b) * 0.5 + Vector3(0, (h0 + h1) * 0.5, 0), Vector3(0.3, h1 - h0, d.length() + 0.3), atan2(d.x, d.z)])


func clear_of(x: float, y: float, r: float) -> bool:
	for t: Array in taken:
		if Vector2(x - float(t[0]), y - float(t[1])).length() < r + float(t[2]) + 1.05:
			return false
	for d: Vector2 in doors:
		if Vector2(x - d.x, y - d.y).length() < r + 1.7:
			return false
	for h: Array in g.houses:
		if x > float(h[0]) - r - 0.05 and x < float(h[2]) + r + 0.05 and y > float(h[1]) - r - 0.05 and y < float(h[3]) + r + 0.05:
			return false
	return true


func take(x: float, y: float, r: float) -> void:
	taken.append([x, y, r])


## Spots the mission needs clear, whatever of these the plan has.
func _reserve() -> void:
	for p: Array in plan.get("drums", []):
		take(p[0], p[1], 0.5)
	for p: Array in plan.get("route", []):
		if p.size() < 3:                    # (a point with a height is up on a roof)
			take(p[0], p[1], 0.35)
	for s: Dictionary in plan.get("steps", []):
		if (s["at"] as Array).size() < 3:
			take(s["at"][0], s["at"][1], 0.6)
	for l: Array in (plan.get("guards", {}) as Dictionary).values() + (plan.get("spots", {}) as Dictionary).values().filter(func(v: Variant) -> bool: return v is Array):
		for p: Variant in ([l] if l and not l[0] is Array else l):
			if (p as Array).size() == 2:
				take(p[0], p[1], 0.7)
	for p: Array in plan.get("ammo_trucks", []):            # 8 x 3 m clear for each parked truck
		var d := Vector2(sin(deg_to_rad(float(p[2]))), cos(deg_to_rad(float(p[2]))))
		for q in 5:
			take(float(p[0]) + d.x * (q - 2) * 1.7, float(p[1]) + d.y * (q - 2) * 1.7, 1.3)
	var waves: Variant = plan.get("waves", [])
	for w: Dictionary in (waves.values() if waves is Dictionary else waves):
		if (w["from"] as Array).size() < 3:
			take(w["from"][0], w["from"][1], 1.0)
			take(w["to"][0], w["to"][1], 1.0)
	var car: Array = plan.get("car", [])
	for p: Array in car:
		take(p[0], p[1], 2.4)
	for k in range(1, car.size()):          # and the whole way the armoured car drives
		var a := Vector2(car[k - 1][0], car[k - 1][1])
		var b := Vector2(car[k][0], car[k][1])
		for q in int(a.distance_to(b) / 2.0):
			var c := a.lerp(b, q * 2.0 / a.distance_to(b))
			take(c.x, c.y, 1.2)
	for r: Array in (plan.get("trucks", {}) as Dictionary).values():      # one side of the street stays free for the troop trucks
		for k in range(1, r.size()):
			var a := Vector2(r[k - 1][0], r[k - 1][1])
			var b := Vector2(r[k][0], r[k][1])
			for q in int(a.distance_to(b) / 1.5) + 4:
				var c := a + (b - a).normalized() * (q * 1.5 - 1.0)
				take(c.x, c.y, 1.35)
	for p: Array in plan.get("sandbags", []):
		take(p[0], p[1], 2.0)


# ================================================================ what explosions can bring down
## Before drawing something: how much there is so far.
func mark() -> Array:
	var geos := {}
	for near: bool in [false, true]:
		var d: Dictionary = small if near else big
		for key: Vector2i in d:
			var m: Kit.Geo = d[key]
			geos[[key, near]] = [m.v.size(), m.i.size()]
	var n := {}
	for s: String in sol.boxes:
		n["b" + s] = (sol.boxes[s] as Array).size()
	for s: String in sol.hulls:
		n["h" + s] = (sol.hulls[s] as Array).size()
	for s: String in sol.faces:
		n["f" + s] = (sol.faces[s] as PackedVector3Array).size()
	return [geos, n, walls.size()]


## After it: all that has been drawn since `from` with geo() and sol belongs to one thing that can be blown up. kind: breakables.gd KINDS;
## more: any of its keys ("legs": how high its floor is, "takes", "name" ...). Shapes from sol.tri_quad() can't go: use boxes and hulls.
## Edges people stop at (`walls`: a railing, a fence) go with it.
func breakable(from: Array, kind: String, more := {}) -> void:
	var b := {"kind": kind, "ranges": [], "tag": Breaks.TAG + breaks.size(), "geos": [], "draws": [], "nodes": [], "bodies": []}
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := -lo
	for near: bool in [false, true]:
		var d: Dictionary = small if near else big
		for key: Vector2i in d:
			var m: Kit.Geo = d[key]
			var was: Array = (from[0] as Dictionary).get([key, near], [0, 0])
			if m.i.size() > int(was[1]):
				b["ranges"].append([key, near, was[0], m.v.size() - int(was[0]), was[1], m.i.size() - int(was[1])])
				for k in range(int(was[0]), m.v.size()):
					lo = lo.min(m.v[k])
					hi = hi.max(m.v[k])
	if (b["ranges"] as Array).is_empty():
		return
	b["box"] = AABB(lo, hi - lo)
	var c := (lo + hi) * 0.5
	b["foot"] = Vector3(c.x, g.ground(g.px(c.x), g.py(c.z)), c.z)
	if absf(lo.y - (b["foot"] as Vector3).y) > 1.3:                 # it stands on a roof: its pieces wouldn't know where to fall
		return
	for s: String in sol.faces:
		if (sol.faces[s] as PackedVector3Array).size() > int((from[1] as Dictionary).get("f" + s, 0)):
			push_warning("%s can't be blown up: it has shapes made of triangles" % kind)
			return
	for s: String in sol.boxes:
		for k in range(int((from[1] as Dictionary).get("b" + s, 0)), (sol.boxes[s] as Array).size()):
			sol.boxes[s][k][3] = b["tag"]
	for s: String in sol.hulls:
		for k in range(int((from[1] as Dictionary).get("h" + s, 0)), (sol.hulls[s] as Array).size()):
			sol.hulls[s][k][1] = b["tag"]
	for k in range(int(from[2]), walls.size()):
		(walls[k] as Array).resize(3)
		(walls[k] as Array).append(b["tag"])
		b["edge"] = true
	b.merge(more, true)
	breaks.append(b)


# ================================================================ what the plan asks for
func sandbag_walls() -> void:
	for p: Array in plan.get("sandbags", []):
		var x := float(p[0])
		var y := float(p[1])
		place = g.place_at(x, y)
		sandbag_wall(x, y, g.ground(x, y), 4.0, deg_to_rad(float(p[2])) if p.size() > 2 else 0.0)


func sandbag_wall(x: float, y: float, h: float, ln: float, yaw: float) -> void:
	Rooms.sandbags(geo(x, y), Transform3D(Basis(Vector3.UP, yaw), W(x, y, h)), ln, vis)
	sol.cbox(W(x, y, h + 0.53), Vector3(ln, 1.06, 0.62), yaw, "sand")
	cover(x, y, h, Vector3(ln, 1.06, 0.62), yaw)


func things() -> void:
	for e: Array in plan.get("things", []):
		place = g.place_at(e[1], e[2])
		put_thing(str(e[0]), e[1], e[2], deg_to_rad(float(e[3])) if e.size() > 3 else 0.0)


var _listed := false                                         # put_thing() has it on the list of what breaks: _stack() needn't

## thing(), and on the list of what explosions can bring down if it's one of those (breakables.gd THINGS).
func put_thing(kind: String, x: float, y: float, yaw: float) -> void:
	if not Breaks.THINGS.has(kind):
		thing(kind, x, y, yaw)
		return
	var from := mark()
	_listed = true
	thing(kind, x, y, yaw)
	_listed = false
	breakable(from, Breaks.THINGS[kind])


## One thing by name. A place's own props can know more kinds: extend this, and call super for the rest.
func thing(kind: String, x: float, y: float, _yaw: float) -> void:
	match kind:
		"lamp": _lamp_post(x, y)
		"tree": _tree_ring(x, y)
		"table": _cafe_table(x, y)
		"olive", "fig", "cypress", "orange", "jacaranda", "scrub":
			_tree(kind, x, y, g.ground(x, y) - 0.05, rng.randf_range(0.85, 1.15))
			if kind != "scrub":
				solid(x - 0.17, y - 0.17, g.ground(x, y) - 0.3, x + 0.17, y + 0.17, g.ground(x, y) + 2.4, "wood")
				take(x, y, 0.5)
		_:
			if kind.begins_with("ring:"):                       # any tree in a stone ring
				_tree_ring(x, y, kind.trim_prefix("ring:"))
			else:
				_stack(x, y, kind)


func low_walls() -> void:
	for e: Array in plan.get("walls", []):
		wall_line(str(e[0]), e[1], e[2], e[3], e[4])


## A wall, parapet or railing in short pieces that step up and down with the ground (the higher side of it).
func wall_line(kind: String, x0: float, y0: float, x1: float, y1: float) -> void:
	var ln := Vector2(x1 - x0, y1 - y0).length()
	var east := absf(x1 - x0) > absf(y1 - y0)
	var level := absf(_high(x0, y0) - _high(x1, y1)) < 0.05
	var n := 1 if level else maxi(1, roundi(ln / 1.6))
	place = g.place_at((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	for q in n:
		var a := Vector2(x0, y0).lerp(Vector2(x1, y1), float(q) / n)
		var b := Vector2(x0, y0).lerp(Vector2(x1, y1), float(q + 1) / n)
		var hh := maxf(_high(a.x, a.y), _high(b.x, b.y))
		var lo := minf(_high(a.x, a.y), _high(b.x, b.y)) - 0.35
		var t := 0.15
		var r := [minf(a.x, b.x), minf(a.y, b.y) - t, maxf(a.x, b.x), maxf(a.y, b.y) + t] if east else [minf(a.x, b.x) - t, minf(a.y, b.y), maxf(a.x, b.x) + t, maxf(a.y, b.y)]
		var m := (a + b) * 0.5
		var size := Vector3(float(r[2]) - float(r[0]), 0.95, float(r[3]) - float(r[1]))
		match kind:
			"railing":
				var gm := geo(m.x, m.y)
				bx(r[0], r[1], lo, r[2], r[3], hh + 0.10, Kit.C(Kit.CONCRETE, 0.66, 0.62, 0.55), "stone")
				var iron := Kit.C(Kit.METAL, 0.08, 0.10, 0.095)
				var pa := W(a.x, a.y, hh)
				var pb := W(b.x, b.y, hh)
				for h2: float in [0.22, 0.98]:
					gm.tube(pa + Vector3(0, h2, 0), pb + Vector3(0, h2, 0), 0.026, 0.026, 6, iron, true, true)
				var bars := maxi(2, roundi(pa.distance_to(pb) / 0.17))
				for k in bars:
					var c := pa.lerp(pb, (k + 0.5) / bars)
					var post := k % 14 == 7
					var hw := 0.028 if post else 0.0095
					gm.box(c.x - hw, c.y + 0.10, c.z - hw, c.x + hw, c.y + (1.06 if post else 0.98), c.z + hw, iron, 3 if not post else 1)
				# people stop at it, bullets and eyes don't
				walls.append([(pa + pb) * 0.5 + Vector3(0, 0.6, 0), Vector3(0.12, 1.2, pa.distance_to(pb)), atan2(pb.x - pa.x, pb.z - pa.z)])
			"wall":
				bx(r[0], r[1], lo, r[2], r[3], hh + 2.4, WHITE, "stone", Kit.SKIP_BOTTOM)
				bx(float(r[0]) - 0.05, float(r[1]) - 0.05, hh + 2.4, float(r[2]) + 0.05, float(r[3]) + 0.05, hh + 2.5, Kit.C(Kit.TILE, 0.58, 0.34, 0.25))
			_:
				bx(r[0], r[1], lo, r[2], r[3], hh + 0.88, WHITE, "stone", Kit.SKIP_BOTTOM)
				bx(float(r[0]) - 0.04, float(r[1]) - 0.04, hh + 0.88, float(r[2]) + 0.04, float(r[3]) + 0.04, hh + 0.96, Kit.C(Kit.CONCRETE, 0.64, 0.60, 0.53))
				cover(m.x, m.y, hh, size, 0.0)


## The higher ground of the two sides of a line at a spot.
func _high(x: float, y: float) -> float:
	var m := -1.0e9
	for e: Vector2 in [Vector2(0.22, 0.22), Vector2(-0.22, 0.22), Vector2(0.22, -0.22), Vector2(-0.22, -0.22)]:
		m = maxf(m, g.ground(x + e.x, y + e.y))
	return m


func blocks() -> void:
	for e: Array in plan.get("blocks", []):
		var c: Variant = Rooms.colour(e[6]) if e.size() > 6 else Color(0.80, 0.76, 0.68)
		block(e[0], e[1], e[2], e[3], int(e[4]), str(e[5]) if e.size() > 5 else "tile", c, true)


## A closed house: walls with painted-on windows from the lowest ground beside it up, and a roof. floors count from the
## ground at its south side. stop = it's solid.
func block(x: float, y: float, w: float, d: float, floors: int, roof: String, col: Color, stop: bool, h0: float = -999.0) -> void:
	var lo := 1.0e9
	for e: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		lo = minf(lo, g.ground(x + w * e.x, y + d * e.y))
	if h0 < -900.0:
		h0 = lo
	var top := h0 + floors * 3.1
	var wall := Kit.CK(Kit.FACADE, col) if col.a < 0.5 / 255.0 or col.a > 0.99 else col
	bx(x, y, lo - 1.0, x + w, y + d, top, wall, "", 3)
	if stop:
		solid(x, y, lo - 1.0, x + w, y + d, top, "concrete")
	var m := geo(x + w * 0.5, y + d * 0.5)
	if roof == "flat":
		m.quad(W(x, y + d, top), W(x + w, y + d, top), W(x + w, y, top), W(x, y, top), Vector3.UP, Kit.C(Kit.CONCRETE, 0.58, 0.50, 0.42))
		for r: Array in [[x, y, x + w, y + 0.25], [x, y + d - 0.25, x + w, y + d], [x, y + 0.25, x + 0.25, y + d - 0.25], [x + w - 0.25, y + 0.25, x + w, y + d - 0.25]]:
			bx(r[0], r[1], top, r[2], r[3], top + 0.8, Kit.CK(Kit.PLASTER, col), "", 1)
		return
	var east := w >= d
	var span := d if east else w
	var ln := w if east else d
	var rise := span * 0.5 * 0.5
	var o := 0.35
	var tile := Kit.C(Kit.TILE, 0.60 + 0.06 * sin(x * 3.7), 0.355 + 0.05 * sin(y * 2.9), 0.25)
	var pt := func(a: float, b: float, hh: float) -> Vector3:
		return W(x + a, y + b, hh) if east else W(x + b, y + a, hh)
	var ra := pt.call(-o * 0.4, span * 0.5, top + rise) as Vector3
	var rb := pt.call(ln + o * 0.4, span * 0.5, top + rise) as Vector3
	for side in 2:
		var b0 := -o if side == 0 else span + o
		m.face(pt.call(-o * 0.4, b0, top - o * 0.5), pt.call(ln + o * 0.4, b0, top - o * 0.5), rb, ra, tile, Vector3.UP)
		var a0 := 0.0 if side == 0 else ln
		var out := ((pt.call(1, 0, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)) * (-1.0 if side == 0 else 1.0)
		m.tri(pt.call(a0, 0, top), pt.call(a0, span, top), pt.call(a0, span * 0.5, top + rise), out, Kit.CK(Kit.PLASTER, col))


# ---------------------------------------------------------------- from roof to roof
func roof_ways() -> void:
	for e: Dictionary in ways:
		var a := W(e["a"][0], e["a"][1], e["a"][2])
		var b := W(e["b"][0], e["b"][1], e["b"][2])
		match str(e["kind"]):
			"plank": _plank(a, b, e["w"], false)
			"bridge": _plank(a, b, e["w"], true)
			"stairs": _roof_stairs(a, b, e["dir"], e["w"])


## Boards laid from roof to roof. They lie a little way in on both roofs.
func _plank(a: Vector3, b: Vector3, w: float, rails: bool) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var dir := flat.normalized()
	var side := dir.cross(Vector3.UP)
	var pa := a - dir * 0.62 + Vector3(0, 0.05, 0)
	var pb := b + dir * 0.62 + Vector3(0, 0.05, 0)
	var ln := pa.distance_to(pb)
	var fwd := (pb - pa).normalized()
	var bx_ := Vector3.UP.cross(-fwd).normalized()
	var bs := Basis(bx_, (-fwd).cross(bx_), -fwd)
	var mid := (pa + pb) * 0.5
	var m := geo(g.px(mid.x), g.py(mid.z))
	var n := maxi(3, roundi(w / 0.29))
	for k in n:
		var off := (k + 0.5) / n * w - w * 0.5
		var l := ln - rng.randf_range(0.0, 0.3)
		m.obox(Transform3D(bs, mid + bs.x * off + bs.z * rng.randf_range(-0.08, 0.08) - bs.y * 0.03), Vector3(w / n - 0.012, 0.06, l), Kit.C(Kit.BOARDS, 0.47 + rng.randf() * 0.10, 0.37 + rng.randf() * 0.06, 0.26), 0)
	for s: float in [-0.36, 0.36]:
		m.obox(Transform3D(bs, mid + bs.x * w * s - bs.y * 0.14), Vector3(0.11, 0.16, ln - 0.9), OAK, 0)
	if absf(fwd.y) > 0.12:                                       # slats to put your feet against
		var c := 0.45
		while c < ln - 0.3:
			m.obox(Transform3D(bs, pa + fwd * c + bs.y * 0.012), Vector3(w - 0.12, 0.028, 0.05), OAK, 1)
			c += 0.42
	if rails:
		for s: float in [-1.0, 1.0]:
			var e := side * s * (w * 0.5 + 0.04)
			var np := maxi(2, roundi(ln / 1.7))
			for k in np + 1:
				var p := pa.lerp(pb, lerpf(0.09, 0.91, float(k) / np)) + e
				m.box(p.x - 0.035, p.y - 0.18, p.z - 0.035, p.x + 0.035, p.y + 1.0, p.z + 0.035, OAK)
			for hh: float in [0.5, 0.97]:
				m.tube(pa.lerp(pb, 0.08) + e + Vector3(0, hh, 0), pa.lerp(pb, 0.92) + e + Vector3(0, hh, 0), 0.028, 0.028, 6, PINE, true, true)
	var pts := PackedVector3Array()
	for p: Vector3 in [pa, pb]:
		for s: float in [-0.5, 0.5]:
			pts.append(p + side * w * s)
			pts.append(p + side * w * s - Vector3(0, 0.12, 0))
	sol.hull(pts, "wood")


## A wooden flight from the edge of the higher roof down onto the lower one.
func _roof_stairs(a: Vector3, b: Vector3, dir: Vector3, w: float) -> void:
	var dh := a.y - b.y
	var ln := dh / 0.62
	var side := dir.cross(Vector3.UP)
	var foot := a + dir * ln - Vector3(0, dh, 0)
	var m := geo(g.px(a.x), g.py(a.z))
	Ground.draw_steps(m, a + side * w * 0.5, a - side * w * 0.5, foot - side * w * 0.5, foot + side * w * 0.5, Kit.C(Kit.BOARDS, 0.50, 0.39, 0.27), 0.19, Kit.C(Kit.BOARDS, 0.40, 0.31, 0.21))
	for s: float in [-0.5, 0.5]:
		var e := side * w * s
		var up := Vector3(0, 0.97, 0)
		for face_: float in [-1.0, 1.0]:
			m.face(a + e, foot + e, foot + e - Vector3(0, 0.02, 0), a + e - Vector3(0, 0.34, 0), OAK, side * face_)
		m.tube(a + e + up, foot + e + up - dir * 0.2, 0.03, 0.03, 6, PINE, true, true)
		for k in 4:
			var p := (a + e).lerp(foot + e, 0.03 + k * 0.30)
			m.box(p.x - 0.035, p.y - 0.05, p.z - 0.035, p.x + 0.035, p.y + 0.97, p.z + 0.035, OAK)
			if k in [0, 1]:                                      # legs
				m.box(p.x - 0.05, b.y, p.z - 0.05, p.x + 0.05, p.y - 0.05, p.z + 0.05, OAK, 1)
	var pts := PackedVector3Array()
	for s: float in [-0.5, 0.5]:
		pts.append(a + side * w * s)
		pts.append(foot + side * w * s)
		pts.append(a + side * w * s - Vector3(0, dh, 0))
	sol.hull(pts, "wood")


func edges() -> void:
	var hh: Array = plan.get("heights", [0.0, 34.0])
	for e: Array in plan.get("edges", []):
		for k in range(1, e.size()):
			edge(e[k - 1][0], e[k - 1][1], e[k][0], e[k][1], float(hh[0]) - 3.0, float(hh[1]) + 12.0)


# ================================================================ things
func _lamp_post(x: float, y: float) -> void:
	if not clear_of(x, y, 0.15):
		return
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c, c + Vector3(0, 0.5, 0), 0.13, 0.10, 8, IRON, false, true)
	m.tube(c + Vector3(0, 0.5, 0), c + Vector3(0, 3.6, 0), 0.05, 0.04, 8, IRON, false, true)
	m.box(c.x - 0.11, c.y + 3.6, c.z - 0.11, c.x + 0.11, c.y + 3.92, c.z + 0.11, Kit.C(Kit.GLOW, 1.0, 0.62, 0.30) if plan.get("lamps_lit", true) else Kit.C(Kit.PLAIN, 0.70, 0.68, 0.58))
	m.tube(c + Vector3(0, 3.92, 0), c + Vector3(0, 4.1, 0), 0.2, 0.03, 8, IRON, true, false)
	solid(x - 0.09, y - 0.09, c.y, x + 0.09, y + 0.09, c.y + 3.9, "metal")
	take(x, y, 0.15)


## A caique: painted hull, little wheelhouse, mast. Afloat, so its keel is under the water.
func _fishing_boat(x: float, y: float, yaw: float, k: int) -> void:
	var hulls := [Color(0.76, 0.73, 0.66), Color(0.10, 0.30, 0.48), Color(0.55, 0.16, 0.10)]
	var rims := [Color(0.10, 0.30, 0.48), Color(0.78, 0.74, 0.66), Color(0.80, 0.74, 0.62)]
	var ln := 6.6 + (k % 3) * 0.9
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.03, 0.03)), W(x, y, -0.42))
	var m := geo(x, y)
	Rooms.hull(m, xf, ln, 2.4, 1.15, Kit.CK(Kit.PAINT, hulls[k]), Kit.C(Kit.BOARDS, 0.44, 0.33, 0.21), Kit.CK(Kit.PAINT, rims[k]))
	m.obox(xf * Transform3D(Basis(), Vector3(0, 0.62, 0.3)), Vector3(1.9, 0.06, ln * 0.62), DECK)
	if k != 1:
		m.obox(xf * Transform3D(Basis(), Vector3(0, 1.45, 1.1)), Vector3(1.25, 1.6, 1.3), Kit.CK(Kit.PAINT, Color(0.80, 0.77, 0.70)))
		m.obox(xf * Transform3D(Basis(), Vector3(0, 1.80, 1.1)), Vector3(1.28, 0.42, 1.05), Kit.C(Kit.PLAIN, 0.08, 0.11, 0.13), 3 | 16 | 32)
		m.obox(xf * Transform3D(Basis(), Vector3(0, 1.80, 1.1)), Vector3(1.0, 0.42, 1.33), Kit.C(Kit.PLAIN, 0.08, 0.11, 0.13), 3 | 4 | 8)
		m.obox(xf * Transform3D(Basis(), Vector3(0, 2.30, 1.1)), Vector3(1.5, 0.09, 1.6), Kit.CK(Kit.PAINT, rims[k]), 0)
	m.tube(xf * Vector3(0, 0.6, -0.7), xf * Vector3(0, 4.4, -0.6), 0.055, 0.035, 7, Kit.C(Kit.WOOD, 0.45, 0.33, 0.20))
	m.tube(xf * Vector3(0, 1.4, -0.7), xf * Vector3(0, 2.2, 1.9), 0.035, 0.03, 6, Kit.C(Kit.WOOD, 0.45, 0.33, 0.20))
	for e: Vector3 in [Vector3(0, 1.45, -ln * 0.48), Vector3(0, 1.1, ln * 0.48)]:
		m.tube(xf * Vector3(0, 4.3, -0.6), xf * e, 0.012, 0.012, 4, IRON)
	sol.cbox(xf * Vector3(0, 0.55, 0), Vector3(2.2, 1.1, ln * 0.86), yaw, "wood")


func _stack(x: float, y: float, kind: String, check: bool = true) -> bool:
	if _listed or not Breaks.THINGS.has(kind):
		return _stack_it(x, y, kind, check)
	var from := mark()
	if not _stack_it(x, y, kind, check):
		return false
	breakable(from, Breaks.THINGS[kind])
	return true


func _stack_it(x: float, y: float, kind: String, check: bool = true) -> bool:
	var rad: float = {"boat": 2.6, "boat2": 2.6, "truck": 2.6, "stall": 1.7, "cart": 1.5, "wall": 1.5, "nets": 1.2, "crates": 1.0, "pots": 0.9, "barrels": 0.9, "planter": 0.95, "sacks": 0.8, "wood": 1.2, "bench": 0.9, "car": 2.4, "trough": 1.1}.get(kind, 1.0)
	if check and not clear_of(x, y, rad):
		return false
	take(x, y, rad)
	var hh := g.ground(x, y)
	var c := W(x, y, hh)
	var m := geo(x, y)
	var n := geo(x, y, true)
	var yaw := rng.randf_range(-0.25, 0.25)
	match kind:
		"crates":
			var bs := Basis(Vector3.UP, yaw)
			for q in 3:
				var s := 0.95 if q < 2 else 0.75
				var p := c + bs * Vector3(-0.5 + q * 1.0 if q < 2 else -0.35, s * 0.5 if q < 2 else 1.33, 0.0)
				_crate(m, Transform3D(bs * Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), p), s, PINE if q != 1 else OAK)
			sol.cbox(c + Vector3(0, 0.475, 0), Vector3(1.97, 0.95, 0.97), yaw, "wood")
			sol.cbox(c + bs * Vector3(-0.35, 1.33, 0), Vector3(0.76, 0.76, 0.76), yaw, "wood")
			cover_boxes.append([c, Vector3(1.97, 0.95, 0.97), yaw, place])
		"pots":                                           # lobster pots and a coil of rope
			for q in 5:
				var p := c + Vector3(-0.6 + (q % 3) * 0.6, 0.22 + (q / 3) * 0.44, rng.randf_range(-0.1, 0.1))
				m.obox(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), p), Vector3(0.56, 0.42, 0.78), Kit.C(Kit.BURLAP, 0.40, 0.33, 0.22), 1)
				n.obox(Transform3D(Basis(Vector3.UP, 0), p + Vector3(0, 0.215, 0)), Vector3(0.58, 0.03, 0.05), OAK)
			sol.cbox(c + Vector3(0, 0.44, 0), Vector3(1.85, 0.88, 0.8), 0.0, "wood")
			cover_boxes.append([c, Vector3(1.85, 0.88, 0.8), 0.0, place])
		"barrels":
			for q in 3:
				var p := c + Vector3(-0.42 + (q % 2) * 0.78, 0, -0.3 + (q / 2) * 0.68)
				m.tube(p, p + Vector3(0, 0.47, 0), 0.28, 0.34, 12, OAK, false, false)
				m.tube(p + Vector3(0, 0.47, 0), p + Vector3(0, 0.94, 0), 0.34, 0.28, 12, OAK, false, true)
				for e in 2:
					n.tube(p + Vector3(0, 0.17 + e * 0.52, 0), p + Vector3(0, 0.23 + e * 0.52, 0), 0.335, 0.34, 12, IRON, false, false)
				sol.cbox(p + Vector3(0, 0.47, 0), Vector3(0.58, 0.94, 0.58), 0.0, "wood")
			cover_boxes.append([c, Vector3(1.5, 0.94, 1.3), 0.0, place])
		"nets":
			for q in 4:
				var col: Color = [Color(0.16, 0.34, 0.38), Color(0.50, 0.26, 0.12), Color(0.20, 0.30, 0.26), Color(0.46, 0.40, 0.26)][q]
				m.dome(c + Vector3(-0.75 + q * 0.5, -0.05, rng.randf_range(-0.2, 0.2)), Vector3(0.62, rng.randf_range(0.65, 0.95), 0.6), 11, 4, Kit.CK(Kit.BURLAP, col))
			for q in 7:
				n.dome(c + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.5, 0.8), rng.randf_range(-0.3, 0.35)), Vector3(0.11, 0.09, 0.11), 7, 4, Kit.C(Kit.PLAIN, 0.66, 0.30, 0.07), -1.2)
			sol.cbox(c + Vector3(0, 0.38, 0), Vector3(2.3, 0.80, 0.95), 0.0, "sand")
			cover_boxes.append([c, Vector3(2.3, 0.80, 0.95), 0.0, place])
		"wall":                                           # a low whitewashed wall
			var a := 0.0 if rng.randf() < 0.75 else PI * 0.5
			m.obox(Transform3D(Basis(Vector3.UP, a), c + Vector3(0, 0.37, 0)), Vector3(2.8, 1.1, 0.42), WHITE, 1)
			m.obox(Transform3D(Basis(Vector3.UP, a), c + Vector3(0, 0.95, 0)), Vector3(2.9, 0.08, 0.52), Kit.C(Kit.CONCRETE, 0.62, 0.57, 0.49))
			sol.cbox(c + Vector3(0, 0.40, 0), Vector3(2.85, 1.16, 0.48), a, "stone")
			cover_boxes.append([c, Vector3(2.85, 0.98, 0.48), a, place])
		"planter":
			var a := 0.0 if g.region(x, y) != 0 and rng.randf() < 0.5 else PI * 0.5
			m.obox(Transform3D(Basis(Vector3.UP, a), c + Vector3(0, 0.25, 0)), Vector3(1.75, 1.1, 0.62), WHITE, 1)
			var bs := Basis(Vector3.UP, a)
			var fc: Color = [Color(0.62, 0.06, 0.12), Color(0.70, 0.14, 0.38), Color(0.74, 0.70, 0.62), Color(0.72, 0.42, 0.08)][rng.randi() % 4]
			for q in 190:
				var ux := vis.randf_range(-0.80, 0.80)
				var p := c + bs * Vector3(ux, 0.80 + vis.randf() * (0.28 + 0.16 * sin(ux * 7.0 + x)), vis.randf_range(-0.27, 0.27))
				House.leaf(n, vis, p, vis.randf_range(0.035, 0.07), fc if q % 4 == 0 else Color(0.15, 0.23, 0.09))
			m.obox(Transform3D(bs, c + Vector3(0, 0.80, 0)), Vector3(1.55, 0.02, 0.44), Kit.C(Kit.DIRT, 0.30, 0.24, 0.17), 1)
			sol.cbox(c + Vector3(0, 0.30, 0), Vector3(1.75, 1.2, 0.62), a, "stone")
			cover_boxes.append([c, Vector3(1.75, 0.90, 0.62), a, place])
		"sacks":
			for q in 6:
				Rooms.bag(m, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)), c + Vector3(-0.4 + (q % 2) * 0.8 if q < 4 else 0.0, 0.15 + (q / 2) * 0.28, 0)), Vector3(0.85, 0.32, 0.62), Kit.C(Kit.BURLAP, 0.60, 0.52, 0.38))
			sol.cbox(c + Vector3(0, 0.42, 0), Vector3(1.6, 0.84, 0.62), 0.0, "sand")
			cover_boxes.append([c, Vector3(1.6, 0.84, 0.62), 0.0, place])
		"wood":                                           # firewood
			for q in 18:
				var p := c + Vector3(0, 0.11 + (q / 6) * 0.2, -1.05 + (q % 6) * 0.4 + (0.2 if (q / 6) % 2 == 1 else 0.0))
				m.tube(p - Vector3(0.36, 0, 0), p + Vector3(0.36, 0, 0), 0.11, 0.10, 7, OAK, true, true)
			m.obox(Transform3D(Basis(), c + Vector3(0, 0.74, 0)), Vector3(0.9, 0.05, 2.6), Kit.C(Kit.METAL, 0.40, 0.38, 0.35))
			sol.cbox(c + Vector3(0, 0.40, 0), Vector3(0.8, 0.8, 2.5), 0.0, "wood")
			cover_boxes.append([c, Vector3(0.8, 0.80, 2.5), 0.0, place])
		"bench":
			m.obox(Transform3D(Basis(), c + Vector3(0, 0.44, 0)), Vector3(1.6, 0.06, 0.42), Kit.CK(Kit.PAINT, Color(0.12, 0.30, 0.46)))
			for s: float in [-0.65, 0.65]:
				m.obox(Transform3D(Basis(), c + Vector3(s, 0.21, 0)), Vector3(0.08, 0.42, 0.36), OAK, 1)
			sol.cbox(c + Vector3(0, 0.23, 0), Vector3(1.6, 0.46, 0.42), 0.0, "wood")
		"trough":                                         # stone trough
			m.obox(Transform3D(Basis(), c + Vector3(0, 0.28, 0)), Vector3(1.9, 0.72, 0.75), Kit.C(Kit.MASONRY, 0.56, 0.50, 0.41), 1)
			m.obox(Transform3D(Basis(), c + Vector3(0, 0.645, 0)), Vector3(1.6, 0.01, 0.5), Kit.C(Kit.METAL, 0.06, 0.14, 0.15), 1)
			sol.cbox(c + Vector3(0, 0.3, 0), Vector3(1.9, 0.7, 0.75), 0.0, "stone")
		"cart":
			Rooms.cart(m, Transform3D(Basis(Vector3.UP, yaw + (0.0 if rng.randf() < 0.5 else 1.5)), c), 1 + rng.randi() % 2)
			sol.cbox(c + Vector3(0, 0.55, 0), Vector3(1.3, 1.1, 1.6), yaw, "wood")
			cover_boxes.append([c, Vector3(1.5, 1.05, 1.6), 0.0, place])
		"boat", "boat2":                                   # hauled out, on its keel or upside down
			var a := yaw + (1.3 if kind == "boat2" else 0.3)
			var col: Color = [Color(0.10, 0.30, 0.48), Color(0.62, 0.20, 0.12), Color(0.72, 0.68, 0.58)][rng.randi() % 3]
			if kind == "boat":
				Rooms.hull(m, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), PI + 0.10), c + Vector3(0, 0.68, 0)), 4.6, 1.75, 0.80, Kit.CK(Kit.PAINT, col), Kit.C(Kit.BOARDS, 0.44, 0.33, 0.21), Kit.C(Kit.PAINT, 0.74, 0.70, 0.62))
			else:
				Rooms.hull(m, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), 0.12), c + Vector3(0, 0.08, 0)), 4.8, 1.8, 0.90, Kit.CK(Kit.PAINT, col), Kit.C(Kit.BOARDS, 0.44, 0.33, 0.21), Kit.C(Kit.PAINT, 0.74, 0.70, 0.62))
				for s: float in [-0.75, 0.75]:
					m.obox(Transform3D(Basis(Vector3.UP, a), c + Basis(Vector3.UP, a) * Vector3(s, 0.12, 0.6)), Vector3(0.35, 0.5, 0.3), OAK, 1)
			sol.cbox(c + Vector3(0, 0.45, 0), Vector3(1.5, 0.96, 3.9), a, "wood")
			cover_boxes.append([c, Vector3(1.6, 0.94, 3.8), a, place])
		"stall":
			var ac: Color = [Color(0.45, 0.10, 0.08), Color(0.10, 0.28, 0.48), Color(0.12, 0.34, 0.17)][rng.randi() % 3]
			m.box(c.x - 1.3, c.y + 0.72, c.z - 0.5, c.x + 1.3, c.y + 0.80, c.z + 0.5, PINE)
			m.box(c.x - 1.22, c.y, c.z + 0.36, c.x + 1.22, c.y + 0.72, c.z + 0.42, Kit.CK(Kit.PAINT, ac))
			for q in 4:
				var p := c + Vector3(-1.2 + (q % 2) * 2.4, 0, -0.45 + (q / 2) * 0.9)
				m.box(p.x - 0.035, p.y, p.z - 0.035, p.x + 0.035, p.y + (2.15 if q < 2 else 2.45), p.z + 0.035, OAK, 1)
			var top0 := c + Vector3(-1.5, 2.08, -0.75)
			var top1 := c + Vector3(1.5, 2.08, -0.75)
			var top2 := c + Vector3(1.5, 2.52, 0.8)
			var top3 := c + Vector3(-1.5, 2.52, 0.8)
			m.face(top0, top1, top2, top3, Kit.CK(Kit.STRIPES, ac), Vector3.UP)
			m.day = Vector2(0.55, 0)
			m.face(top0, top1, top2, top3, Kit.CK(Kit.STRIPES, ac), Vector3.DOWN)
			m.day = Vector2(1, 0)
			for q in 4:
				var p := c + Vector3(-0.95 + q * 0.63, 0.86, 0.0)
				n.obox(Transform3D(Basis(), p), Vector3(0.54, 0.14, 0.78), OAK, 1)
				n.obox(Transform3D(Basis(), p + Vector3(0, 0.08, 0)), Vector3(0.48, 0.06, 0.72), Kit.CK(Kit.LEAF, [Color(0.68, 0.30, 0.05), Color(0.50, 0.55, 0.60), Color(0.55, 0.08, 0.06), Color(0.30, 0.42, 0.12)][q]), 1)
			sol.cbox(c + Vector3(0, 0.46, 0), Vector3(2.6, 0.92, 1.0), 0.0, "wood")
			cover_boxes.append([c, Vector3(2.6, 0.92, 1.0), 0.0, place])
		"truck", "car":
			var a := PI * 0.5 + rng.randf_range(-0.05, 0.05)
			var col: Color = [Color(0.18, 0.36, 0.40), Color(0.52, 0.46, 0.34), Color(0.42, 0.14, 0.10), Color(0.55, 0.56, 0.52)][rng.randi() % 4]
			Rooms.car(m, Transform3D(Basis(Vector3.UP, a), c), col, kind == "car")
			sol.cbox(c + Vector3(0, 0.55, 0), Vector3(1.7, 0.95, 4.15), a, "metal")
			var off := Basis(Vector3.UP, a) * Vector3(0, 1.2, 0.75 if kind == "car" else -0.35)
			sol.cbox(c + off, Vector3(1.5, 0.55, 2.2 if kind == "car" else 1.2), a, "metal")
			cover_boxes.append([c, Vector3(1.7, 1.02, 4.15), a, place])
	return true


func _crate(m: Kit.Geo, xf: Transform3D, s: float, col: Color) -> void:
	m.obox(xf, Vector3(s, s, s), col, 1)
	for q: float in [-1.0, 1.0]:
		m.obox(xf * Transform3D(Basis(), Vector3(0, q * (s * 0.5 - 0.045), 0)), Vector3(s + 0.03, 0.09, s + 0.03), Rooms.DARKOAK, 0)
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.obox(xf * Transform3D(Basis(), Vector3(e.x * (s * 0.5 - 0.035), 0, e.y * (s * 0.5 - 0.035))), Vector3(0.09, s, 0.09), Rooms.DARKOAK, 3)


## A boulder: a lumpy ball.
func _rock(x: float, y: float, h: float, s: float, stop: bool) -> void:
	var m := geo(x, y)
	var o := W(x, y, h)
	var sd := rng.randf() * 100.0
	var sc := Vector3(rng.randf_range(0.8, 1.25), rng.randf_range(0.55, 0.85), rng.randf_range(0.8, 1.25)) * s * 0.62
	var base := m.v.size()
	var sides := 9
	var rings := 6
	for k in rings + 1:
		var la := lerpf(-1.1, PI * 0.5, float(k) / rings)
		for q in sides + 1:
			var a := float(q % sides) / sides * TAU
			var d := Vector3(cos(la) * cos(a), sin(la), cos(la) * sin(a))
			var r := 1.0 + 0.22 * sin(d.x * 3.1 + sd) * cos(d.z * 2.7 + sd * 1.3) + 0.12 * sin(d.y * 5.3 + sd * 0.7 + d.x * 4.0)
			m.v.append(o + d * r * sc)
			m.n.append((d + Vector3(sin(sd + d.z * 5.0), sin(sd * 2.0 + d.x * 5.0), cos(sd + d.y * 5.0)) * 0.22).normalized())
			m.c.append(Kit.C(Kit.ROCK, 0.52, 0.50, 0.48))
			m.t.append(Vector2(1, 0))
	for k in rings:
		for q in sides:
			var a := base + k * (sides + 1) + q
			var b := a + sides + 1
			m.i.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1]))
	if stop:
		sol.cbox(o + Vector3(0, sc.y * 0.1, 0), Vector3(sc.x * 1.5, sc.y * 1.7, sc.z * 1.5), 0.0, "stone")
		if s >= 1.2:
			cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(sc.x * 1.6, h - g.ground(x, y) + sc.y * 0.9, sc.z * 1.6), 0.0, place])


func _tree_ring(x: float, y: float, kind: String = "olive") -> void:
	var hh := g.ground(x, y)
	bx(x - 0.95, y - 0.95, hh - 0.2, x + 0.95, y + 0.95, hh + 0.55, WHITE, "stone", Kit.SKIP_BOTTOM)
	bx(x - 0.72, y - 0.72, hh + 0.55, x + 0.72, y + 0.72, hh + 0.56, Kit.C(Kit.DIRT, 0.36, 0.29, 0.20))
	_tree(kind, x, y, hh + 0.5, rng.randf_range(0.85, 1.05))
	solid(x - 0.18, y - 0.18, hh, x + 0.18, y + 0.18, hh + 2.4, "wood")
	take(x, y, 1.1)
	cover(x, y, hh, Vector3(1.9, 0.75, 1.9), 0.0)


func _cafe_table(x: float, y: float) -> void:
	if not clear_of(x, y, 0.8):
		return
	var hh := g.ground(x, y)
	var m := geo(x, y, true)
	var c := W(x, y, hh)
	m.tube(c + Vector3(0, 0.70, 0), c + Vector3(0, 0.74, 0), 0.40, 0.40, 14, Kit.C(Kit.METAL, 0.10, 0.28, 0.46), true, true)
	m.tube(c, c + Vector3(0, 0.70, 0), 0.035, 0.035, 6, IRON, false, false)
	m.tube(c, c + Vector3(0, 0.03, 0), 0.24, 0.20, 10, IRON, false, true)
	for q in 3:
		var a := q * TAU / 3.0 + rng.randf()
		var p := c + Vector3(cos(a), 0, sin(a)) * 0.68
		var bs := Basis(Vector3.UP, -a + PI * 0.5)
		m.obox(Transform3D(bs, p + Vector3(0, 0.44, 0)), Vector3(0.38, 0.04, 0.38), Kit.CK(Kit.PAINT, Color(0.10, 0.28, 0.46)))
		m.obox(Transform3D(bs, p + bs * Vector3(0, 0.68, 0.19)), Vector3(0.38, 0.46, 0.035), Kit.CK(Kit.PAINT, Color(0.10, 0.28, 0.46)))
		for e in 4:
			m.obox(Transform3D(bs, p + bs * Vector3(-0.16 + (e % 2) * 0.32, 0.21, -0.16 + (e / 2) * 0.32)), Vector3(0.03, 0.42, 0.03), IRON, 3)
	sol.cbox(c + Vector3(0, 0.37, 0), Vector3(0.7, 0.74, 0.7), 0.0, "metal")
	take(x, y, 0.8)


func _tree(kind: String, x: float, y: float, h: float, s: float) -> void:
	if not trees.has(kind):
		trees[kind] = []
	var bs := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.92, 1.1), s))
	trees[kind].append(Transform3D(bs, W(x, y, h)))


# ================================================================ nodes the game may move, blow up or hide
## A coast gun: a shield, a long barrel, a round mount. It points to -Z.
static func gun_node(quality_: int) -> Node3D:
	var root := Node3D.new()
	var m := Kit.Geo.new()
	var steel := Kit.C(Kit.METAL, 0.23, 0.27, 0.25)
	var dark := Kit.C(Kit.METAL, 0.12, 0.13, 0.13)
	m.tube(Vector3(0, 0.12, 0), Vector3(0, 0.55, 0), 1.25, 1.1, 24, dark, false, true)
	m.tube(Vector3(0, 0.55, 0), Vector3(0, 1.0, 0), 0.7, 0.6, 18, steel, false, true)
	for s: float in [-1.0, 1.0]:
		m.obox(Transform3D(Basis(), Vector3(s * 0.52, 1.15, 0.1)), Vector3(0.16, 0.95, 1.3), steel, 0)
		m.obox(Transform3D(Basis(Vector3.UP, s * -0.35), Vector3(s * 1.05, 1.55, -0.78)), Vector3(1.0, 1.75, 0.07), steel, 0)
		m.tube(Vector3(s * 0.62, 1.05, 0.55), Vector3(s * 0.74, 1.05, 0.55), 0.28, 0.28, 14, dark, true, true)
	m.obox(Transform3D(Basis(), Vector3(0, 2.18, -0.88)), Vector3(1.25, 0.5, 0.07), steel, 0)
	m.obox(Transform3D(Basis(), Vector3(0, 0.98, -0.88)), Vector3(1.25, 0.6, 0.07), steel, 0)
	var up := Basis(Vector3.RIGHT, 0.12)
	m.obox(Transform3D(up, Vector3(0, 1.55, 0.35)), Vector3(0.58, 0.55, 1.6), dark, 0)
	m.tube(up * Vector3(0, 0, -0.3) + Vector3(0, 1.55, 0), up * Vector3(0, 0, -2.0) + Vector3(0, 1.55, 0), 0.24, 0.19, 16, steel, true, true)
	m.tube(up * Vector3(0, 0, -2.0) + Vector3(0, 1.55, 0), up * Vector3(0, 0, -5.4) + Vector3(0, 1.55, 0), 0.155, 0.115, 16, steel, true, true)
	m.tube(up * Vector3(0, 0, -5.4) + Vector3(0, 1.55, 0), up * Vector3(0, 0, -5.75) + Vector3(0, 1.55, 0), 0.17, 0.17, 14, dark, true, true)
	m.tube(up * Vector3(0, 0.3, 0.6) + Vector3(0, 1.55, 0), up * Vector3(0, 0.3, -1.4) + Vector3(0, 1.55, 0), 0.09, 0.09, 10, dark, true, true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Kit.material())
	root.add_child(mi)
	var sol_ := Kit.Sol.new()
	sol_.cbox(Vector3(0, 0.95, 0.1), Vector3(1.9, 1.9, 1.8), 0.0, "metal")
	sol_.cbox(Vector3(0, 1.75, -0.85), Vector3(2.6, 1.5, 0.2), 0.0, "metal")
	Kit.bodies(sol_, root, 1, {})
	var tip := Marker3D.new()
	tip.name = "Muzzle"
	tip.transform = Transform3D(up, up * Vector3(0, 0, -5.8) + Vector3(0, 1.55, 0))
	root.add_child(tip)
	return root


## The radar: a lattice mast, a turning dish ("Dish"), a cabin with cables.
static func radar_node() -> Node3D:
	var root := Node3D.new()
	var m := Kit.Geo.new()
	var steel := Kit.C(Kit.METAL, 0.30, 0.33, 0.32)
	m.box(-2.4, -0.6, -2.4, 2.4, 0.18, 2.4, Kit.C(Kit.CONCRETE, 0.56, 0.52, 0.46))
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.tube(Vector3(s.x * 1.2, 0.18, s.y * 1.2), Vector3(s.x * 0.5, 5.2, s.y * 0.5), 0.08, 0.07, 8, steel)
	for k in 4:
		var y0 := 0.3 + k * 1.2
		var y1 := y0 + 1.2
		var r0 := lerpf(1.2, 0.5, (y0 - 0.18) / 5.02)
		var r1 := lerpf(1.2, 0.5, (y1 - 0.18) / 5.02)
		for q in 4:
			var a := Basis(Vector3.UP, q * PI * 0.5)
			m.tube(a * Vector3(-r0, y0, r0), a * Vector3(r1, y1, r1), 0.035, 0.035, 6, steel)
			m.tube(a * Vector3(-r1, y1, r1), a * Vector3(r1, y1, r1), 0.035, 0.035, 6, steel)
	m.tube(Vector3(0, 5.2, 0), Vector3(0, 5.45, 0), 0.8, 0.8, 16, steel, true, true)
	m.box(2.9, -0.4, -1.2, 5.3, 2.1, 1.2, Kit.C(Kit.METAL, 0.27, 0.31, 0.26), 1)
	m.box(2.86, 0.0, -0.45, 2.92, 1.85, 0.45, Kit.C(Kit.METAL, 0.18, 0.21, 0.18), 1)
	m.box(3.4, 1.2, 1.2, 4.6, 1.7, 1.24, Kit.C(Kit.GLOW, 0.25, 0.75, 0.45))
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Kit.material())
	root.add_child(mi)
	var d := Kit.Geo.new()
	d.tube(Vector3(0, 0, 0), Vector3(0, 1.0, 0), 0.22, 0.18, 12, steel)
	var nx := 13
	var ny := 7
	var pt := func(i: int, j: int) -> Vector3:
		var x := lerpf(-3.4, 3.4, float(i) / (nx - 1))
		var y := lerpf(-1.25, 1.25, float(j) / (ny - 1))
		return Vector3(x, 1.6 + y, -0.9 + (x * x * 0.085 + y * y * 0.17) * -1.0 + 0.9)
	for i in nx - 1:
		for j in ny - 1:
			var e := absf(i - (nx - 2) * 0.5) / ((nx - 2) * 0.5)
			if e > 0.8 and (j == 0 or j == ny - 2):
				continue
			for s: float in [1.0, -1.0]:
				d.face(pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1), Kit.C(Kit.METAL, 0.42, 0.45, 0.42), Vector3(0, 0, s))
	for i in 5:
		var x := -2.6 + i * 1.3
		d.tube(Vector3(x, 0.6, 0.1 - x * x * 0.085), Vector3(x, 2.6, 0.1 - x * x * 0.085), 0.04, 0.04, 6, steel)
	d.tube(Vector3(-3.0, 1.6, -0.6), Vector3(0, 1.6, 0.2), 0.05, 0.05, 6, steel)
	d.tube(Vector3(3.0, 1.6, -0.6), Vector3(0, 1.6, 0.2), 0.05, 0.05, 6, steel)
	d.tube(Vector3(0, 1.0, 0), Vector3(0, 1.4, -2.0), 0.05, 0.05, 6, steel)
	d.obox(Transform3D(Basis(), Vector3(0, 1.55, -2.0)), Vector3(0.5, 0.35, 0.25), steel, 0)
	var dish := MeshInstance3D.new()
	dish.name = "Dish"
	dish.mesh = d.mesh(Kit.material())
	dish.position = Vector3(0, 5.45, 0)
	root.add_child(dish)
	var sol_ := Kit.Sol.new()
	sol_.box(-2.4, -0.6, -2.4, 2.4, 0.18, 2.4, "concrete")
	sol_.box(-1.2, 0.18, -1.2, 1.2, 2.6, 1.2, "metal")
	sol_.box(-0.7, 2.6, -0.7, 0.7, 5.4, 0.7, "metal")
	sol_.box(2.9, -0.4, -1.2, 5.3, 2.1, 1.2, "metal")
	Kit.bodies(sol_, root, 1, {})
	return root


## A pair of heavy doors for a gate `w` wide and `h` high (origin: the middle of the threshold, facing +Z / south).
static func gate_node(w: float, h: float) -> Node3D:
	var root := Node3D.new()
	var m := Kit.Geo.new()
	for s: float in [-1.0, 1.0]:
		var a := s * w * 0.25
		m.obox(Transform3D(Basis(), Vector3(a, h * 0.5, 0)), Vector3(w * 0.5 - 0.02, h, 0.16), Kit.C(Kit.WOOD, 0.30, 0.20, 0.12), 0)
		for q in 3:
			m.obox(Transform3D(Basis(), Vector3(a, 0.35 + q * (h - 0.7) * 0.5, 0)), Vector3(w * 0.5 - 0.06, 0.14, 0.21), Kit.C(Kit.METAL, 0.13, 0.12, 0.11), 0)
		m.obox(Transform3D(Basis(), Vector3(s * 0.22, h * 0.47, 0)), Vector3(0.10, 0.34, 0.30), Kit.C(Kit.METAL, 0.16, 0.14, 0.12), 0)
	m.obox(Transform3D(Basis(), Vector3(0, h * 0.5, -0.17)), Vector3(w * 0.9, 0.2, 0.16), Kit.C(Kit.WOOD, 0.24, 0.16, 0.10), 0)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Kit.material())
	root.add_child(mi)
	var sol_ := Kit.Sol.new()
	sol_.cbox(Vector3(0, h * 0.5, 0), Vector3(w, h, 0.22), 0.0, "wood")
	Kit.bodies(sol_, root, 1, {})
	return root


static var _tree_mesh := {}

static func tree_mesh(kind: String) -> Mesh:
	if _tree_mesh.has(kind):
		return _tree_mesh[kind]
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind) & 0x7fffffff
	var mesh: Mesh
	match kind:
		"olive": mesh = Trees._broadleaf(r, {"h": 4.6, "r": 0.17, "fork": 1.35, "crown": Vector3(0, 3.1, 0), "cr": Vector3(1.9, 1.25, 1.9), "limbs": 5, "cards": 100, "size": [0.70, 1.10], "leaf": "broad",
			"tint": Color(1.08, 1.04, 1.16), "bark": 0, "bark_a": Color(0.40, 0.36, 0.30), "bark_b": Color(0.20, 0.17, 0.14), "moss": 0.0})
		"fig": mesh = Trees._broadleaf(r, {"h": 4.0, "r": 0.15, "fork": 1.1, "crown": Vector3(0, 2.7, 0), "cr": Vector3(1.8, 1.2, 1.8), "limbs": 5, "cards": 56, "size": [0.9, 1.35], "leaf": "broad",
			"tint": Color(0.82, 1.0, 0.62), "bark": 0, "bark_a": Color(0.48, 0.45, 0.40), "bark_b": Color(0.28, 0.25, 0.22), "moss": 0.0})
		"orange": mesh = Trees._broadleaf(r, {"h": 3.7, "r": 0.13, "fork": 1.25, "crown": Vector3(0, 2.55, 0), "cr": Vector3(1.35, 1.1, 1.35), "limbs": 5, "cards": 110, "size": [0.62, 0.95], "leaf": "broad",
			"tint": Color(0.52, 0.72, 0.42), "bark": 0, "bark_a": Color(0.36, 0.31, 0.25), "bark_b": Color(0.18, 0.15, 0.12), "moss": 0.0})
		"jacaranda": mesh = Trees._broadleaf(r, {"h": 6.4, "r": 0.20, "fork": 2.0, "crown": Vector3(0, 4.6, 0), "cr": Vector3(2.6, 1.45, 2.6), "limbs": 6, "cards": 150, "size": [0.85, 1.35], "leaf": "broad",
			"tint": Color(1.55, 0.72, 2.9), "bark": 0, "bark_a": Color(0.38, 0.33, 0.28), "bark_b": Color(0.19, 0.16, 0.14), "moss": 0.0})
		"cypress": mesh = Trees._dome(r, 8.6, Vector3(0.80, 7.4, 0.80), 230, [1.0, 1.5], "pine", Color(0.62, 0.78, 0.60), 0.0, true)
		_: mesh = Trees.bush_mesh("desert", 0)
	_tree_mesh[kind] = mesh
	return mesh
