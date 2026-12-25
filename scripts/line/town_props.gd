extends RefCounted
## Everything out of doors that isn't a house or the ground: the fort's walls and gates, guns, radar, piers, lighthouse,
## boats, sandbags, carts and crates in the streets, yard walls, trees, and the edges nobody can fall over.
## Plan coordinates, like town_ground.gd. make() is safe on a worker thread; commit() makes the nodes.

const Kit := preload("res://scripts/line/town_kit.gd")
const Ground := preload("res://scripts/line/town_ground.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")
const House := preload("res://scripts/line/town_house.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")

const CHUNK := 64.0
const BLOCK := Color(0.62, 0.57, 0.49, 21 / 255.0)             # Kit.ASHLAR
const CAP := Color(0.67, 0.62, 0.54, 21 / 255.0)
const MASON := Color(0.60, 0.55, 0.47, 1 / 255.0)
const WHITE := Color(0.86, 0.84, 0.79, 0.0)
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
var corners: Array = []    # high cover at the corners of walls: [pos, normal]
var trees := {}            # kind -> Array[Transform3D]
var taken: Array = []      # [x, y, radius] of things already standing about
var doors: Array = []      # [x, y] just outside every door
var place := ""


func geo(x: float, y: float, near: bool = false) -> Kit.Geo:
	var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
	var d: Dictionary = small if near else big
	if not d.has(key):
		d[key] = Kit.Geo.new()
	return d[key]


func W(x: float, y: float, h: float) -> Vector3:
	return Ground.W(x, y, h)


## An upright box from plan corner to plan corner.
func bx(x0: float, y0: float, h0: float, x1: float, y1: float, h1: float, col: Color, surf: String = "", skip: int = 0, near: bool = false) -> void:
	geo((x0 + x1) * 0.5, (y0 + y1) * 0.5, near).box(x0 - 130.0, h0, 116.0 - y1, x1 - 130.0, h1, 116.0 - y0, col, skip)
	if surf != "":
		sol.box(x0 - 130.0, h0, 116.0 - y1, x1 - 130.0, h1, 116.0 - y0, surf)


func solid(x0: float, y0: float, h0: float, x1: float, y1: float, h1: float, surf: String) -> void:
	sol.box(x0 - 130.0, h0, 116.0 - y1, x1 - 130.0, h1, 116.0 - y0, surf)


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


# ================================================================ all of it
func make() -> void:
	vis.seed = 77
	_reserve()
	var part := 0
	for f: Callable in [_fort, _gate_sides, _town_edges, _square, _harbour, _beach, _battery, _plan_things, _streets, _yards, _hills]:
		part += 1
		rng.seed = 5150 + part * 101
		f.call()


func _reserve() -> void:                                   # spots the mission needs clear
	for k: String in ["drums"]:
		for p: Array in plan[k]:
			take(p[0], p[1], 0.5)
	for p: Array in plan["route"]:
		take(p[0], p[1], 0.35)
	for s: Dictionary in plan["steps"]:
		take(s["at"][0], s["at"][1], 0.6)
	for w: Dictionary in plan["waves"]:
		take(w["from"][0], w["from"][1], 1.0)
		take(w["to"][0], w["to"][1], 1.0)
	for p: Array in plan["car"]:
		take(p[0], p[1], 2.4)
	for k in range(1, (plan["car"] as Array).size()):          # and the whole way the armoured car drives
		var a := Vector2(plan["car"][k - 1][0], plan["car"][k - 1][1])
		var b := Vector2(plan["car"][k][0], plan["car"][k][1])
		for q in int(a.distance_to(b) / 2.0):
			var c := a.lerp(b, q * 2.0 / a.distance_to(b))
			take(c.x, c.y, 1.2)
	for r: Array in (plan.get("trucks", {}) as Dictionary).values():      # one side of the street stays free for the troop trucks
		var a := Vector2(r[0][0], r[0][1])
		var b := Vector2(r[1][0], r[1][1])
		for q in int(a.distance_to(b) / 1.5) + 4:
			var c := a + (b - a).normalized() * (q * 1.5 - 1.0)
			take(c.x, c.y, 1.35)
	for p: Array in plan["sandbags"]:
		take(p[0], p[1], 2.0)


# ---------------------------------------------------------------- the fort
const FT := 26.0           # the walk on top of the walls
const WT := 2.4            # how thick the walls are

func _fort() -> void:
	place = "the fort"
	# outer faces: south 183.6, north 227.4, west 79.6, east 200.4
	var gx := 131.0
	var gw := 2.2
	var by := 206.0
	var bw := 1.3
	_wall_x(82.0, gx - gw - 4.0, 183.6, 186.0, true)
	_wall_x(gx + gw + 4.0, 198.0, 183.6, 186.0, true)
	_wall_x(82.0, 198.0, 225.0, 227.4, false)
	_wall_y(79.6, 82.0, 186.0, by - bw, true)
	_wall_y(79.6, 82.0, by + bw, 225.0, true)
	_wall_y(198.0, 200.4, 186.0, 225.0, false)
	# over the back gate
	bx(79.6, by - bw, 24.75, 82.0, by + bw, FT, BLOCK, "stone")
	_parapet_y(79.6, by - bw, by + bw, 1.0)
	# corner towers, a step further out
	for e: Array in [[76.4, 180.4, 82.0, 186.0, -1, -1], [198.0, 180.4, 203.6, 186.0, 1, -1], [76.4, 225.0, 82.0, 230.6, -1, 1], [198.0, 225.0, 203.6, 230.6, 1, 1]]:
		bx(e[0], e[1], 11.0, e[2], e[3], FT, BLOCK, "stone", Kit.SKIP_BOTTOM)
		bx(float(e[0]) - 0.15, float(e[1]) - 0.15, FT - 0.55, float(e[2]) + 0.15, float(e[3]) + 0.15, FT - 0.3, CAP, "", 0)
		var ox: float = e[0] if int(e[4]) < 0 else float(e[2])
		var oy: float = e[1] if int(e[5]) < 0 else float(e[3])
		_parapet_y(ox, e[1], e[3], -float(e[4]))
		_parapet_x(oy, e[0], e[2], -float(e[5]))
		# the short returns back to the walls
		if int(e[5]) < 0:
			_parapet_y(82.0 if int(e[4]) < 0 else 198.0, e[1], 183.6, float(e[4]))
		else:
			_parapet_y(82.0 if int(e[4]) < 0 else 198.0, 227.4, e[3], float(e[4]))
		if int(e[4]) < 0:
			_parapet_x(186.0 if int(e[5]) < 0 else 225.0, e[0], 79.6, float(e[5]))
		else:
			_parapet_x(186.0 if int(e[5]) < 0 else 225.0, 200.4, e[2], float(e[5]))
		posts.append({"pos": W(ox - float(e[4]) * 1.0, oy - float(e[5]) * 1.0, FT), "look": Vector3(e[4], 0, -float(e[5])).normalized(), "place": place, "floor": 0, "kind": "roof"})
	# the main gate: two round-shouldered towers and an arch
	for s: float in [-1.0, 1.0]:
		var a := gx + s * gw
		var b := gx + s * (gw + 4.0)
		bx(minf(a, b), 182.2, 11.0, maxf(a, b), 186.0, FT, BLOCK, "stone", Kit.SKIP_BOTTOM)
		_parapet_x(182.2, minf(a, b), maxf(a, b), 1.0)
		_parapet_y(b, 182.2, 183.6, -s)
		geo(gx, 184).box(minf(a, b) - 130.12, FT - 0.5, 116.0 - 186.1, maxf(a, b) - 129.88, FT - 0.28, 116.0 - 182.1, CAP)
		# a lamp each side
		var lx := gx + s * (gw + 0.45)
		geo(gx, 184, true).box(lx - 130.1, 23.9, 116.0 - 182.18, lx - 129.9, 24.25, 116.0 - 181.96, Kit.C(Kit.GLOW, 1.0, 0.60, 0.28))
		posts.append({"pos": W(gx + s * (gw + 2.0), 183.3, FT), "look": Vector3(0, 0, 1), "place": place, "floor": 0, "kind": "roof"})
	bx(gx - gw, 183.6, 25.2, gx + gw, 186.0, FT, BLOCK, "stone")
	_parapet_x(183.6, gx - gw, gx + gw, 1.0)
	geo(gx, 184).box(gx - gw - 130.0, 25.2, 116.0 - 186.0, gx - gw - 129.45, 25.2, 116.0 - 183.6, BLOCK)
	# the way up onto the walls
	for e: Array in [[100.0, 186.0, 1], [160.0, 186.0, 1], [136.0, 223.6, 1], [150.0, 223.6, -1]]:
		_wall_stairs(e[0], e[1], e[2])
	posts.append({"pos": W(131.0, 188.1, 22.0), "look": Vector3(0, 0, 1), "place": place, "floor": 0, "kind": "door"})


func _wall_x(x0: float, x1: float, y0: float, y1: float, south: bool) -> void:
	bx(x0, y0, 11.0, x1, y1, FT, BLOCK, "stone", Kit.SKIP_BOTTOM | Kit.SKIP_PX | Kit.SKIP_NX)
	var oy := y0 if south else y1
	_parapet_x(oy, x0, x1, 1.0 if south else -1.0)
	bx(x0, minf(oy, oy + (-0.12 if south else 0.12)), FT - 0.42, x1, maxf(oy, oy + (-0.12 if south else 0.12)), FT - 0.2, CAP)
	var n := int((x1 - x0) / 5.0)
	for q in n:
		posts.append({"pos": W(lerpf(x0, x1, (q + 0.5) / n), oy + (0.95 if south else -0.95), FT), "look": Vector3(0, 0, 1.0 if south else -1.0), "place": place, "floor": 0, "kind": "roof"})
	# buttresses
	if south:
		var b := x0 + 5.0
		while b < x1 - 3.0:
			bx(b, y0 - 0.7, 11.0, b + 1.1, y0, FT - 2.2, BLOCK, "stone", Kit.SKIP_BOTTOM)
			b += 11.0


func _wall_y(x0: float, x1: float, y0: float, y1: float, west: bool) -> void:
	bx(x0, y0, 11.0, x1, y1, FT, BLOCK, "stone", Kit.SKIP_BOTTOM)
	var ox := x0 if west else x1
	_parapet_y(ox, y0, y1, 1.0 if west else -1.0)
	var n := int((y1 - y0) / 6.0)
	for q in n:
		posts.append({"pos": W(ox + (0.95 if west else -0.95), lerpf(y0, y1, (q + 0.5) / n), FT), "look": Vector3(-1.0 if west else 1.0, 0, 0), "place": place, "floor": 0, "kind": "roof"})


## Battlements along x, their outer face at y; s = +1 when the walk is to the north of them.
func _parapet_x(y: float, x0: float, x1: float, s: float) -> void:
	var y1 := y + 0.42 * s
	bx(x0, minf(y, y1), FT, x1, maxf(y, y1), FT + 0.95, BLOCK, "stone", Kit.SKIP_BOTTOM)
	var n := maxi(1, roundi((x1 - x0) / 1.7))
	for q in n:
		var c := lerpf(x0, x1, (q + 0.5) / n)
		bx(c - 0.5, minf(y, y1), FT + 0.95, c + 0.5, maxf(y, y1), FT + 1.65, BLOCK, "stone", Kit.SKIP_BOTTOM)


func _parapet_y(x: float, y0: float, y1: float, s: float) -> void:
	var x1 := x + 0.42 * s
	bx(minf(x, x1), y0, FT, maxf(x, x1), y1, FT + 0.95, BLOCK, "stone", Kit.SKIP_BOTTOM)
	var n := maxi(1, roundi((y1 - y0) / 1.7))
	for q in n:
		var c := lerpf(y0, y1, (q + 0.5) / n)
		bx(minf(x, x1), c - 0.5, FT + 0.95, maxf(x, x1), c + 0.5, FT + 1.65, BLOCK, "stone", Kit.SKIP_BOTTOM)


## Steps along the inside of a wall: from (x, y) climbing to the east (dir 1) or west (-1); 1.4 wide.
func _wall_stairs(x: float, y: float, dir: int) -> void:
	var run := 5.8
	var h0 := 22.0
	var x1 := x + run * dir
	var m := geo(x, y)
	var n := 22
	for q in n:
		var a := x + run * dir * q / n
		var b := x + run * dir * (q + 1) / n
		m.box(minf(a, b) - 130.0, h0, 116.0 - y - 1.4, maxf(a, b) - 130.0, h0 + 4.0 * (q + 0.5) / n, 116.0 - y, CAP, 1)
	var pts := PackedVector3Array()
	for yy: float in [y, y + 1.4]:
		pts.append(W(x, yy, h0))
		pts.append(W(x1, yy, FT))
		pts.append(W(x1, yy, h0 - 0.1))
		pts.append(W(x, yy, h0 - 0.1))
	sol.hull(pts, "stone")
	var x2 := x1 + 1.6 * dir
	bx(minf(x1, x2), y, h0, maxf(x1, x2), y + 1.4, FT, BLOCK, "stone", Kit.SKIP_BOTTOM)
	take(x + run * dir * 0.5, y + 0.7, 3.4)
	take(x - 1.0 * dir, y + 0.7, 0.8)


## Stepped side walls for the climb to the main gate.
func _gate_sides() -> void:
	place = "Main Street"
	for s: float in [-1.0, 1.0]:
		var xa := 131.0 + s * 5.0
		var xb := 131.0 + s * 5.55
		for q in 6:
			var y0 := 172.6 + q * 1.62
			var y1 := y0 + 1.62
			var top := Ground.along([[172.5, 15.0], [183.5, 22.0]], y1) + 1.0
			bx(minf(xa, xb), y0, 13.0, maxf(xa, xb), y1, top, MASON, "stone", Kit.SKIP_BOTTOM)
			bx(minf(xa, xb) - 0.05, y0, top, maxf(xa, xb) + 0.05, y1 + 0.02, top + 0.09, Kit.C(Kit.PLASTER, 0.80, 0.77, 0.71))
	# a low wall with gaps along the north side of Fort Road
	place = "Fort Road"
	for e: Array in [[84.0, 96.0], [100.0, 112.0], [115.0, 124.0], [171.0, 181.0], [206.0, 221.0]]:       # (the car needs the rest)
		bx(e[0], 172.7, 14.6, e[1], 173.15, 15.85, MASON, "stone", Kit.SKIP_BOTTOM)
		bx(float(e[0]) - 0.04, 172.66, 15.85, float(e[1]) + 0.04, 173.19, 15.95, Kit.C(Kit.PLASTER, 0.80, 0.77, 0.71))
		cover((float(e[0]) + float(e[1])) * 0.5, 172.92, 15.0, Vector3(float(e[1]) - float(e[0]), 0.95, 0.45), 0.0)


# ---------------------------------------------------------------- the edges of the map
func _town_edges() -> void:
	place = ""
	for side in 2:
		var x := Ground.X0 if side == 0 else Ground.X1
		var prof: Array = Ground.PW if side == 0 else Ground.PE
		var y := 62.0
		while y < 172.4:
			var y1 := minf(y + 5.0, 172.5)
			var hh := maxf(Ground.along(prof, y), Ground.along(prof, y1))
			var xa := x - 0.5 if side == 0 else x - 0.1
			bx(xa, y, hh - 4.0, xa + 0.6, y1, hh + 2.3, MASON, "stone", Kit.SKIP_BOTTOM)
			bx(xa - 0.06, y, hh + 2.3, xa + 0.66, y1, hh + 2.42, Kit.C(Kit.PLASTER, 0.80, 0.77, 0.71))
			y = y1
		edge(x + (-0.2 if side == 0 else 0.2), 60.0, x + (-0.2 if side == 0 else 0.2), 172.5, -2.0, 34.0)
	# where the streets end: heavy wooden gates, shut
	for e: Array in [[84.0, 0, 4.0], [110.0, 0, 5.0], [146.0, 0, 5.0], [88.0, 1, 4.0], [114.0, 1, 5.0], [146.0, 1, 5.0], [170.0, 1, 5.0]]:
		var x := Ground.X0 + 0.1 if int(e[1]) == 0 else Ground.X1 - 0.1
		var s := 1.0 if int(e[1]) == 0 else -1.0
		var hh := g.ground(x + s, e[0])
		var w: float = float(e[2]) * 0.5 - 0.35
		bx(minf(x, x + s * 0.12), float(e[0]) - w, hh, maxf(x, x + s * 0.12), float(e[0]) + w, hh + 2.2, Kit.CK(Kit.PAINT, Color(0.10, 0.27, 0.44)))
		for q in 2:
			var yy: float = float(e[0]) + (w if q == 1 else -w - 0.35)
			bx(minf(x, x + s * 0.3), yy, hh, maxf(x, x + s * 0.3), yy + 0.35, hh + 2.75, WHITE)
	# the hills: dry-stone walls and an edge you can't climb over
	for e: Array in [[8.0, 172.0, 8.0, 222.0], [8.0, 222.0, 79.0, 222.0], [201.0, 222.0, 248.0, 222.0], [248.0, 222.0, 248.0, 172.0], [18.0, 172.4, 8.0, 172.4], [240.0, 172.4, 248.0, 172.4]]:
		_dry_wall(e[0], e[1], e[2], e[3])
		edge(e[0], e[1], e[2], e[3], 4.0, 44.0)
	# nobody climbs over the back of the fort: there's nothing behind it
	for e: Array in [[76.6, 221.0, 76.6, 230.4], [76.4, 230.4, 82.0, 230.4], [81.8, 230.4, 81.8, 227.2], [82.0, 227.2, 198.0, 227.2], [198.2, 227.2, 198.2, 230.4], [198.0, 230.4, 203.6, 230.4], [203.4, 230.4, 203.4, 221.0]]:
		edge(e[0], e[1], e[2], e[3], 12.0, 46.0)
	# the beach: a dry-stone wall behind it, and as far out as you can wade
	_dry_wall(3.0, 63.4, 17.6, 63.4)
	edge(3.0, 63.4, 18.0, 63.4)
	edge(3.0, 63.4, 3.0, 28.0)
	for e: Array in [[3.0, 28.0, 30.0, 29.0], [30.0, 29.0, 48.0, 35.0], [48.0, 35.0, 55.8, 45.0], [55.8, 45.0, 55.8, 50.0]]:
		edge(e[0], e[1], e[2], e[3])
	# the quay, piers, breakwater
	var y := 50.15
	for e: Array in [[56.0, 92.0], [97.0, 148.0], [153.0, 196.0], [201.0, 222.0]]:
		edge(e[0], y, e[1], y)
	for p: Array in plan["piers"]:
		var a := float(p[0]) + 0.15
		var b := float(p[0]) + float(p[2]) - 0.15
		var y0 := float(p[1]) + 0.15
		edge(a, y0, a, 50.0)
		edge(b, y0, b, 50.0)
		edge(a, y0, b, y0)
	edge(222.0, 50.0, 222.0, 44.0)
	edge(232.0, 50.0, 232.0, 62.0)
	edge(232.0, 62.0, 240.0, 62.0)
	bx(231.6, 50.0, 1.0, 232.0, 62.2, 3.1, MASON, "stone")
	bx(232.0, 61.6, 0.0, 240.0, 62.0, 3.6, MASON, "stone")


func _dry_wall(x0: float, y0: float, x1: float, y1: float) -> void:
	var ln := Vector2(x1 - x0, y1 - y0).length()
	var n := maxi(1, roundi(ln / 1.8))
	var yaw := atan2(x1 - x0, -(y1 - y0))
	for q in n:
		var x := lerpf(x0, x1, (q + 0.5) / n)
		var y := lerpf(y0, y1, (q + 0.5) / n)
		var hh := g.nature(x, y)
		geo(x, y).obox(Transform3D(Basis(Vector3.UP, yaw), W(x, y, hh + 0.1)), Vector3(0.5, 2.1 + rng.randf() * 0.12, ln / n + 0.04), MASON, 1)
		sol.cbox(W(x, y, hh + 0.1), Vector3(0.5, 2.1, ln / n + 0.04), yaw, "stone")


# ---------------------------------------------------------------- the square
func _square() -> void:
	place = "the square"
	# side walls of the wide steps
	for e: Array in [[111.5, 132.0, 112.0, 138.0], [151.0, 132.0, 151.5, 138.0]]:
		bx(e[0], e[1], 6.5, e[2], e[3], 11.0, MASON, "stone", Kit.SKIP_BOTTOM)
		bx(float(e[0]) - 0.05, e[1], 11.0, float(e[2]) + 0.05, e[3], 11.1, WHITE)
	# parapets where the terraces drop into the square
	for e: Array in [[106.0, 131.95, 111.5, 132.4, 10.0], [151.5, 131.95, 155.0, 132.4, 10.0], [95.6, 115.5, 96.0, 124.0, 9.3]]:
		bx(e[0], e[1], 6.5, e[2], e[3], float(e[4]) + 0.95, MASON, "stone", Kit.SKIP_BOTTOM)
		bx(float(e[0]) - 0.04, float(e[1]) - 0.04, float(e[4]) + 0.95, float(e[2]) + 0.04, float(e[3]) + 0.04, float(e[4]) + 1.05, WHITE)
	bx(96.0, 123.6, 6.5, 98.0, 124.0, 10.2, MASON, "stone", Kit.SKIP_BOTTOM)
	# trees in stone rings, benches round them: soft light, good cover
	for e: Array in [[115.5, 126.0], [146.5, 126.0], [119.0, 119.5], [143.5, 119.5], [104.0, 117.0], [116.5, 139.5], [146.0, 139.8]]:
		_tree_ring(e[0], e[1])
	# low walls across the wide steps
	for e: Array in [[118.0, 135.0], [144.0, 135.0]]:
		var hh := g.ground(e[0], e[1])
		bx(float(e[0]) - 2.2, float(e[1]) - 0.35, hh - 1.2, float(e[0]) + 2.2, float(e[1]) + 0.35, hh + 0.95, WHITE, "stone", Kit.SKIP_BOTTOM)
		cover(e[0], e[1], hh, Vector3(4.4, 0.95, 0.7), 0.0)
		take(e[0], e[1], 2.2)
	# café tables on the square
	for q in 5:
		var x := 126.0 + (q % 3) * 0.0 + q * 2.6
		if q == 2:
			continue
		_cafe_table(x - 2.0, 121.0 + (q % 2) * 1.6)
	# the fountain
	var f: Array = plan["square"]["fountain"]
	var c := W(f[0], f[1], 7.0)
	var m := geo(f[0], f[1])
	var stone := Kit.C(Kit.CONCRETE, 0.66, 0.61, 0.53)
	m.tube(c, c + Vector3(0, 0.62, 0), 2.35, 2.30, 24, stone, false, false)
	m.tube(c + Vector3(0, 0.62, 0), c + Vector3(0, 0.74, 0), 2.45, 2.45, 24, Kit.CK(Kit.PLASTER, Color(0.80, 0.77, 0.70)), false, true)
	m.tube(c + Vector3(0, 0.745, 0), c + Vector3(0, 0.75, 0), 2.08, 2.08, 24, Kit.C(Kit.METAL, 0.07, 0.17, 0.19), false, true)
	m.tube(c + Vector3(0, 0.6, 0), c + Vector3(0, 1.9, 0), 0.34, 0.24, 14, stone, false, true)
	m.tube(c + Vector3(0, 1.8, 0), c + Vector3(0, 2.05, 0), 0.3, 1.0, 18, stone, true, true)
	m.tube(c + Vector3(0, 2.0, 0), c + Vector3(0, 2.9, 0), 0.16, 0.10, 10, stone, false, true)
	m.dome(c + Vector3(0, 3.0, 0), Vector3(0.2, 0.2, 0.2), 10, 6, Kit.C(Kit.METAL, 0.55, 0.42, 0.18), -PI * 0.5)
	for q in 4:
		var a := q * TAU / 8.0
		sol.cbox(c + Vector3(0, 0.37, 0), Vector3(4.5, 0.74, 1.87), a, "stone")
		sol.cbox(c + Vector3(0, 0.37, 0), Vector3(1.87, 0.74, 4.5), a, "stone")
	sol.cbox(c + Vector3(0, 1.4, 0), Vector3(0.6, 1.4, 0.6), 0.4, "stone")
	cover(f[0], f[1], 7.0, Vector3(4.7, 0.74, 4.7), 0.0)
	take(f[0], f[1], 2.5)


func _tree_ring(x: float, y: float) -> void:
	var hh := g.ground(x, y)
	bx(x - 0.95, y - 0.95, hh - 0.2, x + 0.95, y + 0.95, hh + 0.55, WHITE, "stone", Kit.SKIP_BOTTOM)
	bx(x - 0.72, y - 0.72, hh + 0.55, x + 0.72, y + 0.72, hh + 0.56, Kit.C(Kit.DIRT, 0.36, 0.29, 0.20))
	_tree("olive", x, y, hh + 0.5, rng.randf_range(0.85, 1.05))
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


# ---------------------------------------------------------------- the harbour
func _harbour() -> void:
	# piers: planks on piles
	for p: Array in plan["piers"]:
		var x0 := float(p[0])
		var x1 := x0 + float(p[2])
		var y0 := float(p[1])
		place = "the pier"
		bx(x0, y0, 1.84, x1, 50.0, 2.0, DECK, "wood")
		bx(x0 - 0.05, y0 - 0.05, 1.60, x1 + 0.05, 50.0, 1.84, Kit.C(Kit.BOARDS, 0.30, 0.23, 0.16))
		var y := y0 + 0.4
		while y < 50.0:
			for s in 2:
				var x := x0 + 0.1 if s == 0 else x1 - 0.1
				var c := W(x, y, -5.0)
				geo(x, y).tube(c, c + Vector3(0, 7.55 if int(y) % 3 == 0 else 6.7, 0), 0.16, 0.14, 8, Kit.C(Kit.WOOD, 0.24, 0.19, 0.14))
				if int(y) % 3 == 0:
					solid(x - 0.14, y - 0.14, 2.0, x + 0.14, y + 0.14, 2.55, "wood")
			y += 3.0
		for q in 3:
			_stack(x0 + 1.0 + (q % 2) * 3.0, y0 + 3.0 + q * 8.5, ["crates", "pots", "barrels"][q % 3])
	# the breakwater: a paved top on tumbled rocks
	place = "the breakwater"
	bx(222.0, 44.0, 1.6, 230.0, 50.0, 2.0, Ground.STONE_QUAY, "stone")
	bx(222.0, 44.0, -4.0, 230.0, 50.0, 1.6, Kit.C(Kit.ASHLAR, 0.42, 0.38, 0.32), "")
	var bw: Array = plan["breakwater"]
	for k in range(1, bw.size()):
		var a := Vector2(bw[k - 1][0], bw[k - 1][1])
		var b := Vector2(bw[k][0], bw[k][1])
		var d := b - a
		var yaw := atan2(d.x, -d.y)
		var m := (a + b) * 0.5
		var xf := Transform3D(Basis(Vector3.UP, yaw), W(m.x, m.y, 0.0))
		geo(m.x, m.y).obox(xf * Transform3D(Basis(), Vector3(0, 1.8, 0)), Vector3(4.6, 0.4, d.length() + 1.4), Ground.STONE_QUAY)
		geo(m.x, m.y).obox(xf * Transform3D(Basis(), Vector3(0, -1.2, 0)), Vector3(4.4, 5.6, d.length() + 1.0), Kit.C(Kit.ASHLAR, 0.42, 0.38, 0.32), 1)
		sol.cbox(xf * Vector3(0, 1.0, 0), Vector3(4.6, 2.0, d.length() + 1.4), yaw, "stone")
		var side := Vector2(-d.y, d.x).normalized() * 2.15
		var u := d.normalized()
		var e0 := -1.9 if k > 1 else 3.0                  # (the two outer edges cross at the bend: no gap)
		var e1 := 5.1 if k == bw.size() - 1 else -1.9
		edge(a.x + side.x + u.x * e0, a.y + side.y + u.y * e0, b.x + side.x - u.x * e1, b.y + side.y - u.y * e1)
		e0 = 1.0 if k > 1 else 3.0
		e1 = 5.1 if k == bw.size() - 1 else -1.2
		edge(a.x - side.x, a.y - side.y, b.x - side.x - u.x * e1, b.y - side.y - u.y * e1)
		for q in int(d.length() / 1.5):
			for s: float in [-1.0, 1.0]:
				var p := a + d * ((q + rng.randf()) * 1.5 / d.length()) + side * s * rng.randf_range(1.15, 1.7)
				_rock(p.x, p.y, rng.randf_range(-0.6, 0.5), rng.randf_range(0.8, 1.7), false)
		# a chest-high wall on the sea side
	edge(230.0, 50.15, 232.0, 50.15)
	edge(230.0, 50.15, 230.0, 47.2)
	edge(222.0, 44.0, 227.2, 44.0)
	# the lighthouse
	place = "the lighthouse"
	var lh: Array = plan["lighthouse"]
	var lx := float(lh[0])
	var ly := float(lh[1])
	var c := W(lx, ly, 0.0)
	var m := geo(lx, ly)
	m.tube(c + Vector3(0, -5, 0), c + Vector3(0, 2.0, 0), 6.4, 5.6, 24, Kit.C(Kit.ASHLAR, 0.42, 0.38, 0.32), false, true)
	m.tube(c + Vector3(0, 2.0, 0), c + Vector3(0, 3.1, 0), 2.9, 2.8, 24, Kit.CK(Kit.ASHLAR, Color(0.60, 0.54, 0.45)), false, true)
	m.tube(c + Vector3(0, 3.1, 0), c + Vector3(0, 13.0, 0), 2.25, 1.55, 24, WHITE, false, false)
	for q in 2:
		m.tube(c + Vector3(0, 5.4 + q * 3.8, 0), c + Vector3(0, 6.9 + q * 3.8, 0), 2.11 - q * 0.265, 2.005 - q * 0.265, 24, Kit.C(Kit.PLASTER, 0.52, 0.13, 0.09), false, false)
	m.tube(c + Vector3(0, 13.0, 0), c + Vector3(0, 13.25, 0), 2.3, 2.3, 24, Kit.C(Kit.CONCRETE, 0.62, 0.58, 0.51), true, true)
	m.tube(c + Vector3(0, 13.25, 0), c + Vector3(0, 15.4, 0), 1.0, 1.0, 12, Kit.C(Kit.GLOW, 1.0, 0.72, 0.40), false, false)
	for q in 12:
		var a := q * TAU / 12.0
		m.tube(c + Vector3(cos(a) * 1.04, 13.25, sin(a) * 1.04), c + Vector3(cos(a) * 1.04, 15.4, sin(a) * 1.04), 0.05, 0.05, 5, IRON)
		m.tube(c + Vector3(cos(a) * 2.2, 13.25, sin(a) * 2.2), c + Vector3(cos(a) * 2.2, 14.2, sin(a) * 2.2), 0.03, 0.03, 5, IRON)
	m.tube(c + Vector3(0, 14.15, 0), c + Vector3(0, 14.2, 0), 2.24, 2.24, 24, IRON, false, false)
	m.tube(c + Vector3(0, 15.4, 0), c + Vector3(0, 16.6, 0), 1.35, 0.12, 14, Kit.C(Kit.METAL, 0.12, 0.27, 0.42), true, true)
	m.obox(Transform3D(Basis(), c + Vector3(0, 4.0, -2.17)), Vector3(1.0, 2.0, 0.12), Kit.CK(Kit.PAINT, Color(0.10, 0.27, 0.44)))
	sol.cbox(c + Vector3(0, 1.0, 0), Vector3(10.4, 2.0, 4.3), 0.0, "stone")
	sol.cbox(c + Vector3(0, 1.0, 0), Vector3(4.3, 2.0, 10.4), 0.0, "stone")
	sol.cbox(c + Vector3(0, 1.0, 0), Vector3(7.9, 2.0, 7.9), 0.0, "stone")
	for q in 4:
		sol.cbox(c + Vector3(0, 7.5, 0), Vector3(5.5, 11.0, 2.3), q * PI / 4.0, "stone")
	for q in 10:
		var a0 := q * TAU / 10.0
		var a1 := (q + 1) * TAU / 10.0
		var mid := (a0 + a1) * 0.5
		if cos(mid - 1.19) > 0.9:                       # where the breakwater comes in
			continue
		edge(lx + cos(a0) * 5.3, ly + sin(a0) * 5.3, lx + cos(a1) * 5.3, ly + sin(a1) * 5.3)
	for q in 26:
		var a := rng.randf() * TAU
		_rock(lx + cos(a) * rng.randf_range(6.2, 8.2), ly + sin(a) * rng.randf_range(6.2, 8.2), rng.randf_range(-0.6, 0.4), rng.randf_range(0.9, 1.9), false)
	# boats at their moorings
	place = "the quay"
	var boats := [[89.6, 40.0, 0.05, 0], [89.4, 28.0, -0.04, 1], [99.6, 36.0, 0.06, 2], [99.4, 24.5, 3.1, 0], [145.4, 42.0, 0.0, 1], [155.8, 33.0, 0.05, 2], [145.2, 26.0, 3.2, 0],
		[193.4, 38.0, -0.06, 1], [203.8, 34.0, 0.02, 2], [112.0, 47.4, 1.57, 1], [127.0, 47.5, 1.55, 0], [170.0, 47.4, 1.6, 2], [184.0, 47.5, 1.55, 1], [68.0, 47.4, 1.58, 2], [118.0, 30.0, 0.7, 0], [174.0, 26.0, 1.2, 1]]
	for b: Array in boats:
		_fishing_boat(b[0], b[1], b[2], b[3])
	# bollards, lamps, and the day's work left lying about
	var x := 60.0
	while x < 220.0:
		var c2 := W(x, 50.9, 2.0)
		if not (x > 91.0 and x < 98.0 or x > 147.0 and x < 154.0 or x > 195.0 and x < 202.0):
			geo(x, 50.9).tube(c2, c2 + Vector3(0, 0.45, 0), 0.16, 0.13, 10, Kit.C(Kit.METAL, 0.10, 0.10, 0.10), false, true)
			geo(x, 50.9).tube(c2 + Vector3(0, 0.45, 0), c2 + Vector3(0, 0.55, 0), 0.24, 0.22, 10, Kit.C(Kit.METAL, 0.10, 0.10, 0.10), true, true)
			solid(x - 0.15, 50.75, 2.0, x + 0.15, 51.05, 2.55, "metal")
			take(x, 50.9, 0.3)
		x += 7.5
	x = 65.0
	while x < 224.0:
		_lamp_post(x, 53.0)
		x += 22.0
	for e: Array in [[70.5, 57.5, "boat"], [83.5, 56.2, "nets"], [61.0, 60.2, "crates"], [90.5, 58.4, "stall"], [104.0, 59.0, "stall"], [99.0, 54.2, "crates"], [111.0, 55.6, "boat2"], [120.0, 60.0, "stall"],
			[126.0, 54.6, "pots"], [139.0, 58.6, "wall"], [144.5, 54.6, "crates"], [152.0, 60.4, "cart"], [160.0, 55.8, "truck"], [168.0, 60.2, "crates"], [176.5, 55.4, "nets"], [183.0, 59.6, "wall"],
			[191.0, 55.0, "crates"], [199.5, 59.4, "barrels"], [206.0, 55.4, "boat"], [214.0, 59.8, "crates"], [221.0, 55.0, "pots"], [75.5, 60.0, "wall"], [134.0, 61.6, "barrels"], [227.0, 57.0, "crates"]]:
		_stack(e[0], e[1], e[2])


func _lamp_post(x: float, y: float) -> void:
	if not clear_of(x, y, 0.15):
		return
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c, c + Vector3(0, 0.5, 0), 0.13, 0.10, 8, IRON, false, true)
	m.tube(c + Vector3(0, 0.5, 0), c + Vector3(0, 3.6, 0), 0.05, 0.04, 8, IRON, false, true)
	m.box(c.x - 0.11, c.y + 3.6, c.z - 0.11, c.x + 0.11, c.y + 3.92, c.z + 0.11, Kit.C(Kit.GLOW, 1.0, 0.62, 0.30))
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


# ---------------------------------------------------------------- piles of things (all of them cover)
func _stack(x: float, y: float, kind: String, check: bool = true) -> bool:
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


# ---------------------------------------------------------------- the beach
func _beach() -> void:
	place = "the beach"
	for e: Array in [[27.0, 49.5, "boat"], [36.5, 52.5, "boat2"], [16.0, 53.0, "boat2"], [45.5, 54.5, "crates"], [31.0, 57.0, "nets"], [10.0, 48.0, "boat"], [41.0, 47.5, "pots"], [51.0, 58.5, "wall"], [22.5, 58.5, "barrels"], [37.5, 60.4, "crates"], [53.5, 63.6, "crates"]]:
		_stack(e[0], e[1], e[2])
	for e: Array in [[6.0, 44.0, 1.6], [7.5, 52.0, 1.9], [12.5, 58.5, 1.5], [33.5, 47.2, 1.0], [48.0, 50.6, 1.1], [5.5, 58.0, 2.1], [4.5, 38.0, 2.2], [19.5, 51.0, 0.9]]:
		if clear_of(e[0], e[1], float(e[2]) * 0.7):
			take(e[0], e[1], float(e[2]) * 0.7)
			_rock(e[0], e[1], g.ground(e[0], e[1]) + float(e[2]) * 0.18, e[2], true)
	for q in 40:                                           # a rocky western end, a few stones along the foot of the wall
		var x := rng.randf_range(-14.0, 3.2)
		var y := rng.randf_range(34.0, 64.0)
		_rock(x, y, g.nature(x, y) + 0.2, rng.randf_range(0.9, 2.6), x > 1.0 and y > 38.0)
	for q in 46:                                           # and the eastern shore
		var x := rng.randf_range(231.5, 268.0)
		var y := Ground.along(Ground.COAST, x) + rng.randf_range(-4.0, 9.0)
		if x > 233.0 or y < 48.0:
			_rock(x, y, g.nature(x, y) + 0.1, rng.randf_range(0.9, 2.8), false)
	# posts in the sand
	for q in 7:
		var x := 8.0 + q * 6.1
		var y := 45.0 + sin(q * 1.7) * 1.2
		var c := W(x, y, g.ground(x, y) - 0.3)
		geo(x, y).tube(c, c + Vector3(0.1, 1.35, 0.05), 0.08, 0.06, 7, Kit.C(Kit.WOOD, 0.34, 0.28, 0.21))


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


# ---------------------------------------------------------------- the gun battery and the courtyard
func _battery() -> void:
	place = "the fort"
	for p: Array in plan["fort"]["guns"]:
		var x := float(p[0])
		var y := float(p[1])
		var c := W(x, y, 22.0)
		geo(x, y).tube(c, c + Vector3(0, 0.12, 0), 2.6, 2.5, 26, Kit.C(Kit.CONCRETE, 0.55, 0.51, 0.45), false, true)
		sol.cbox(c + Vector3(0, 0.03, 0), Vector3(3.6, 0.06, 3.6), 0.0, "concrete")
		# sandbags in a horseshoe, open to the north
		for q in 5:
			var a := lerpf(-1.25, 1.25, q / 4.0)
			var dir := Vector3(sin(a), 0, cos(a))
			var pos := c + dir * 3.25
			Rooms.sandbags(geo(x, y), Transform3D(Basis(Vector3.UP, a), pos), 1.95, vis)
			sol.cbox(pos + Vector3(0, 0.525, 0), Vector3(1.95, 1.05, 0.62), a, "sand")
			cover_boxes.append([pos, Vector3(1.95, 1.05, 0.62), a, "the gun battery"])
		take(x, y, 3.7)
	for e: Array in [[120.0, 192.5, "crates"], [139.5, 192.0, "crates"], [126.0, 203.0, "wall"], [136.0, 199.5, "truck"], [104.5, 209.0, "crates"], [96.0, 214.0, "barrels"], [88.0, 209.5, "crates"], [90.0, 219.0, "crates"],
			[131.0, 211.0, "crates"], [136.0, 218.0, "sacks"], [166.0, 199.5, "crates"], [150.0, 196.0, "wall"], [170.5, 207.0, "truck"], [186.0, 203.5, "crates"], [192.0, 212.0, "barrels"], [180.0, 217.0, "crates"], [156.0, 192.0, "sacks"],
			[144.5, 199.8, "sacks"], [116.0, 206.0, "crates"], [87.5, 201.5, "wood"], [192.0, 220.0, "crates"], [100.0, 221.0, "crates"], [168.0, 193.0, "barrels"]]:
		_stack(e[0], e[1], e[2])
	# the machine gun behind the main gate
	var mg := W(131.0, 187.7, 22.0)
	Rooms.sandbags(geo(131, 187), Transform3D(Basis(), mg + Vector3(0, 0, 0.5)), 2.0, vis)
	sol.cbox(mg + Vector3(0, 0.45, 0.5), Vector3(2.0, 0.92, 0.62), 0.0, "sand")
	cover_boxes.append([mg + Vector3(0, 0, 0.5), Vector3(2.0, 0.92, 0.62), 0.0, place])
	take(131.0, 188.0, 1.8)
	# two bell tents
	for e: Array in [[108.0, 190.5], [186.0, 208.5]]:
		if not clear_of(e[0], e[1], 2.2):
			continue
		var c := W(e[0], e[1], 22.0)
		var m := geo(e[0], e[1])
		var canvas := Kit.C(Kit.CLOTH, 0.40, 0.42, 0.32)
		m.tube(c, c + Vector3(0, 1.1, 0), 2.1, 2.0, 12, canvas, false, false)
		m.tube(c + Vector3(0, 1.1, 0), c + Vector3(0, 2.9, 0), 2.15, 0.10, 12, canvas, false, true)
		sol.cbox(c + Vector3(0, 0.9, 0), Vector3(3.6, 1.8, 3.6), 0.0, "sand")
		take(e[0], e[1], 2.2)
	# the flagpole, and the Regent's flag
	var fp := W(152.0, 201.0, 22.0)
	geo(152, 201).tube(fp, fp + Vector3(0, 11.0, 0), 0.09, 0.05, 8, Kit.C(Kit.METAL, 0.62, 0.60, 0.55))
	var a := fp + Vector3(0.06, 10.8, 0)
	for s: float in [1.0, -1.0]:
		geo(152, 201).face(a, a + Vector3(2.7, -0.15, 0.3), a + Vector3(2.7, -1.75, 0.3), a + Vector3(0, -1.6, 0), Kit.C(Kit.CLOTH, 0.05, 0.05, 0.055), Vector3(0, 0, s))
		geo(152, 201).face(a + Vector3(0.95, -0.42, 0.115 + s * 0.012), a + Vector3(1.75, -0.46, 0.205 + s * 0.012), a + Vector3(1.75, -1.26, 0.205 + s * 0.012), a + Vector3(0.95, -1.22, 0.115 + s * 0.012), Kit.C(Kit.CLOTH, 0.52, 0.05, 0.05), Vector3(0, 0, s))
	solid(151.9, 200.9, 22.0, 152.1, 201.1, 33.0, "metal")
	take(152.0, 201.0, 0.2)


# ---------------------------------------------------------------- the plan's sandbags
func _plan_things() -> void:
	for p: Array in plan["sandbags"]:
		var x := float(p[0])
		var y := float(p[1])
		place = g.place_at(x, y)
		var hh := g.ground(x, y)
		Rooms.sandbags(geo(x, y), Transform3D(Basis(), W(x, y, hh)), 4.0, vis)
		sol.cbox(W(x, y, hh + 0.53), Vector3(4.0, 1.06, 0.62), 0.0, "sand")
		cover(x, y, hh, Vector3(4.0, 1.06, 0.62), 0.0)


# ---------------------------------------------------------------- streets and yards
func _streets() -> void:
	for s in g.streets:
		place = s["name"]
		var r: Array = s["r"]
		var east := float(r[2]) - float(r[0]) > float(r[3]) - float(r[1])
		var ln := float(r[2]) - float(r[0]) if east else float(r[3]) - float(r[1])
		var wd := float(r[3]) - float(r[1]) if east else float(r[2]) - float(r[0])
		var a := 4.0 + rng.randf() * 3.0
		var side := 1.0
		while a < ln - 2.0:
			var off := wd * 0.5 - 0.75
			var x := float(r[0]) + a if east else (float(r[0]) + float(r[2])) * 0.5 + side * off
			var y := (float(r[1]) + float(r[3])) * 0.5 + side * off if east else float(r[1]) + a
			var steep := absf(g.ground(x, y + 0.6) - g.ground(x, y - 0.6)) > 0.14
			var list := ["crates", "planter", "barrels", "cart", "planter", "sacks", "wall", "bench"]
			if s["name"] in ["Main Street", "High Street", "Fort Road"]:
				list = ["car", "crates", "planter", "wall", "cart", "barrels", "truck", "planter"]
			var kind: String = list[rng.randi() % list.size()]
			if steep or s["steps"]:
				kind = "planter"
			if kind in ["car", "truck", "wall"] and not east:
				kind = "planter"
			_stack(x, y, kind)
			side = -side
			a += rng.randf_range(4.5, 8.0)
		if s["name"] in ["High Street", "Fort Road", "Baker Street"]:
			a = 9.0
			while a < ln:
				_lamp_post(float(r[0]) + a, float(r[3]) - 0.35)
				a += 24.0


const YARDS := [            # [x0, y0, x1, y1] the open ground behind and between the houses
	[20, 100, 53, 107], [59, 101, 89, 107], [95, 101, 108, 107], [138, 110, 169, 111.3], [175, 107, 209, 111.3], [215, 105, 238, 111],
	[20, 130, 47, 143], [53, 129, 84, 143], [90, 126, 105, 143], [156, 141, 173, 143.3], [179, 134.6, 213, 143], [219, 133, 238, 143],
	[20, 152, 28, 166], [52.5, 164.8, 84.5, 167.2], [121, 150, 126, 166], [136, 150, 137.7, 166], [20, 88, 25, 99], [231, 92, 238, 104],
	[20, 115, 21, 128], [236, 119, 238.5, 131], [209, 151, 213, 166], [48, 66, 53, 79], [236, 66, 238.5, 79], [139, 80.5, 171, 85.5], [177, 81, 210, 85.5], [216, 81, 238, 85.5]]


func _yards() -> void:
	for r: Array in YARDS:
		var w := float(r[2]) - float(r[0])
		var d := float(r[3]) - float(r[1])
		var n := int(w * d / 17.0) + 1
		place = g.place_at((float(r[0]) + float(r[2])) * 0.5, (float(r[1]) + float(r[3])) * 0.5)
		for q in n * 3:
			if n <= 0:
				break
			var x := rng.randf_range(float(r[0]) + 0.8, float(r[2]) - 0.8)
			var y := rng.randf_range(float(r[1]) + 0.8, float(r[3]) - 0.8)
			if not g.street_at(x, y).is_empty():
				continue
			var steep := absf(g.ground(x, y + 0.6) - g.ground(x, y - 0.6)) > 0.16
			var pick := rng.randf()
			if pick < 0.36:
				if clear_of(x, y, 0.5):
					var kind := "olive" if rng.randf() < 0.55 else ("cypress" if rng.randf() < 0.6 else "fig")
					_tree(kind, x, y, g.ground(x, y) - 0.05, rng.randf_range(0.8, 1.15))
					solid(x - 0.17, y - 0.17, g.ground(x, y) - 0.3, x + 0.17, y + 0.17, g.ground(x, y) + 2.4, "wood")
					take(x, y, 0.5)
					n -= 1
			elif not steep:
				var kind: String = ["crates", "wall", "wood", "barrels", "trough", "wall", "cart", "sacks"][rng.randi() % 8]
				if _stack(x, y, kind):
					n -= 1
			elif _stack(x, y, "planter"):
				n -= 1
	# washing strung across the lanes
	if quality > 0:
		for e: Array in [[59.9, 95.0, 57.9, 95.0, 6.9], [89.2, 94.5, 95.8, 94.5, 7.4], [77.0, 92.0, 74.0, 92.0, 7.2], [47.4, 121.0, 53.9, 121.0, 11.3], [83.2, 121.5, 89.0, 124.0, 12.4], [169.2, 100.0, 175.8, 100.0, 7.4],
				[209.0, 99.0, 215.8, 99.0, 7.6], [83.2, 157.0, 90.8, 157.0, 16.0], [46.6, 157.0, 53.8, 157.0, 15.6], [211.2, 126.0, 220.8, 126.0, 12.0]]:
			Rooms.laundry(geo(e[0], e[1], true), W(e[0], e[1], float(e[4]) - 1.0), W(e[2], e[3], float(e[4]) - 1.0), 1.0, vis, false)


func _tree(kind: String, x: float, y: float, h: float, s: float) -> void:
	if not trees.has(kind):
		trees[kind] = []
	var bs := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.92, 1.1), s))
	trees[kind].append(Transform3D(bs, W(x, y, h)))


# ---------------------------------------------------------------- the hills round the town
func _hills() -> void:
	place = ""
	var near_path := func(x: float, y: float) -> float:
		var m := 99.0
		for p in g.paths:
			m = minf(m, g.on_path(p, Vector2(x, y)).x)
		return m
	# where people can walk: rocks to hide behind, scrub, a few trees
	for q in 150:
		var west := q % 2 == 0
		var x := rng.randf_range(11.0, 76.0) if west else rng.randf_range(203.0, 246.0)
		var y := rng.randf_range(174.5, 219.5)
		var np := near_path.call(x, y) as float
		if np < 2.6 or Vector2(x - 222.0, y - 204.0).length() < 8.5 or (not west and x < 206.0 and y > 178.0):
			continue
		place = g.place_at(x, y)
		if q % 5 == 0 and clear_of(x, y, 1.0):
			var s := rng.randf_range(1.5, 2.5)
			take(x, y, s * 0.55)
			_rock(x, y, g.nature(x, y) + s * 0.12, s, true)
		elif q % 5 == 1 and clear_of(x, y, 0.5):
			_tree("cypress" if rng.randf() < 0.4 else "olive", x, y, g.nature(x, y) - 0.1, rng.randf_range(0.8, 1.2))
			solid(x - 0.17, y - 0.17, g.nature(x, y) - 0.3, x + 0.17, y + 0.17, g.nature(x, y) + 2.4, "wood")
			take(x, y, 0.5)
		else:
			_tree("scrub", x, y, g.nature(x, y) - 0.08, rng.randf_range(0.6, 1.3))
	for q in 34:                                            # the verge under the fort
		var x := rng.randf_range(84.0, 182.0)
		var y := rng.randf_range(174.5, 182.0)
		if x > 122.0 and x < 140.0:
			continue
		_tree("scrub", x, y, g.nature(x, y) - 0.08, rng.randf_range(0.6, 1.2))
	# out of reach: the hillsides you only look at
	var made := 0
	for q in 900:
		if made > (330 if quality > 0 else 150):
			break
		var x := rng.randf_range(-190.0, 450.0)
		var y := rng.randf_range(48.0, 420.0)
		if x > 4.0 and x < 252.0 and y < 232.0:
			continue
		var hh := g.nature(x, y)
		if hh < 2.6:
			continue
		var pick := rng.randf()
		_tree("scrub" if pick < 0.62 else ("olive" if pick < 0.84 else "cypress"), x, y, hh - 0.15, rng.randf_range(0.9, 1.6))
		made += 1
	# far houses, a farmhouse with an upper room, windmills on the ridge
	for e: Array in [[-34.0, 120.0], [-52.0, 104.0], [-66.0, 142.0], [-44.0, 160.0], [288.0, 118.0], [302.0, 142.0], [322.0, 104.0], [280.0, 176.0], [-96.0, 118.0], [348.0, 136.0], [96.0, 262.0], [168.0, 270.0]]:
		var hh := g.nature(e[0], e[1])
		var w := rng.randf_range(6.0, 9.0)
		var d := rng.randf_range(6.0, 9.0)
		var t := rng.randf_range(3.4, 6.4)
		bx(float(e[0]) - w * 0.5, float(e[1]) - d * 0.5, hh - 3.0, float(e[0]) + w * 0.5, float(e[1]) + d * 0.5, hh + t, WHITE, "", 1)
		bx(float(e[0]) - w * 0.5 + 1.2, float(e[1]) - d * 0.5 - 0.05, hh, float(e[0]) - w * 0.5 + 2.4, float(e[1]) - d * 0.5, hh + 2.2, Kit.CK(Kit.PAINT, Color(0.10, 0.27, 0.46)))
		bx(float(e[0]) + 0.6, float(e[1]) - d * 0.5 - 0.05, hh + 1.2, float(e[0]) + 1.7, float(e[1]) - d * 0.5, hh + 2.3, Kit.CK(Kit.PAINT, Color(0.10, 0.27, 0.46)))
	var ch := W(-28.0, 190.0, g.nature(-28.0, 190.0))
	var m := geo(-28.0, 190.0)
	m.box(ch.x - 3.4, ch.y - 3.0, ch.z - 5.0, ch.x + 3.4, ch.y + 4.2, ch.z + 5.0, WHITE, 1)
	m.box(ch.x - 1.6, ch.y + 4.2, ch.z - 3.4, ch.x + 2.4, ch.y + 6.8, ch.z + 1.2, WHITE, 1)
	for q in 4:
		var x := 262.0 + q * 17.0
		var y := 232.0 + q * 7.0
		_windmill(x, y)


func _windmill(x: float, y: float) -> void:
	var c := W(x, y, g.nature(x, y) - 0.5)
	var m := geo(x, y)
	m.tube(c, c + Vector3(0, 7.6, 0), 3.1, 2.6, 20, WHITE, false, true)
	m.tube(c + Vector3(0, 7.6, 0), c + Vector3(0, 10.2, 0), 3.0, 0.15, 20, Kit.C(Kit.BURLAP, 0.42, 0.34, 0.22), false, false)
	var hub := c + Vector3(-0.8, 7.9, 3.3)
	m.tube(hub - Vector3(0, 0, 1.4), hub + Vector3(0, 0, 0.3), 0.14, 0.14, 8, OAK)
	for q in 10:
		var bs := Basis(Vector3(0, 0, 1), q * TAU / 10.0 + 0.2)
		m.obox(Transform3D(bs, hub + bs * Vector3(0, 2.1, 0.2)), Vector3(0.07, 4.2, 0.07), OAK)
		if q % 3 != 0:
			for s: float in [1.0, -1.0]:
				m.tri(hub + bs * Vector3(0, 4.0, 0.22), hub + bs * Vector3(0, 0.6, 0.22), hub + bs * Vector3(1.0, 3.4, 0.22), Vector3(0, 0, s), Kit.C(Kit.CLOTH, 0.78, 0.74, 0.66))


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


# ================================================================ trees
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
		"cypress": mesh = Trees._dome(r, 8.6, Vector3(0.80, 7.4, 0.80), 230, [1.0, 1.5], "pine", Color(0.62, 0.78, 0.60), 0.0, true)
		_: mesh = Trees.bush_mesh("desert", 0)
	_tree_mesh[kind] = mesh
	return mesh
