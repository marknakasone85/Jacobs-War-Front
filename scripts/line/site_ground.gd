extends "res://scripts/line/place_ground.gd"
## The ground of any place, shaped by its plan (design/<id>.json). Nothing here belongs to one level.
##
## HOW TO SHAPE A PLACE. All in metres, x = east, y = north, (0, 0) = the bottom left corner, h = height above the water.
## The ground is open country ("land") with flat or sloping pieces laid on top of it ("areas", "streets"). Where two pieces
## that touch differ in height there's a wall between them by itself: that is how terraces, quays and pits are made.
##
##   "size": [W, H]          the map. "water": 0.0 = the water's height (leave it out when there's none)
##   "heights": [low, high]  the lowest ground and the highest roof, for the walking map (default -2 .. 60)
##
##   "land": {               the open country, inside the map and far around it
##      "profile": [[y, h], ...]      its height from south to north ("profile_x": [[x, h], ...] from west to east is added)
##      "hills": [[x, y, r, h], ...]  round hills, r metres to where they end; h below 0 = a hole. A fifth number = terraces of
##                                    that height (a mine: [140, 130, 110, -45, 7])
##      "valleys": [{"pts": [[x, y, h], ...], "w": 14, "side": 1.6}]   cut into it: a flat floor w wide, sides climbing `side`
##                                    metres a metre until they meet the land (gorges, river beds, roads through snow)
##      "rough": [height, across]     bumps: how high, how many metres from one to the next
##      "rise": {"west": 0.3, "east": 0.3, "north": 0.2, "south": 0}    how steeply it climbs once you're off the map
##      "coast": [[x, y], ...]        south of this line it goes under water: "shore": metres down a metre, "deep": the bottom
##      "surface", "shore_surface", "steep_surface"    names of surfaces (below); steep = more than "steep" (0.8) up a metre
##      "cell": 2.0                   how finely it's drawn inside the map; "reach": 900 = how far away it still goes on
##      "blend": 0                    the land near an area comes to the area's height over this many metres (0 = a wall)
##   }
##   "areas": [{             later ones lie on top of earlier ones; streets lie on top of all, except "over": true
##      "rect": [x, y, w, d]          may go past the edge of the map (a street you see run on)
##      "h": 7                        flat, or [low, high] with "climbs": "n" "s" "e" "w", or [sw, se, ne, nw] (its corners)
##      "surface": "setts"            a name from SURFACES or from the plan's own table
##      "steps": true                 drawn as steps when it slopes (people walk on the smooth slope under them)
##      "wall": "masonry"             what the wall down to a lower neighbour is made of
##      "name", "kind"                kind (square, quay, yard, terrace, pier ...) makes it a place with that name
##   }]
##   "streets": [{"name", "w": 5, "h": 7, "pts": [[x, y] or [x, y, h], ...], "steps", "surface", "wall"}]
##                           along x or y: straight pieces with square corners. Between two points the height goes from one h to
##                           the other. A street with a slanting piece becomes a footpath cut into the land instead.
##   "decks": [[x, y, w, d, h]]       something to walk on above ground or water (piers, bridges): the place's props draw it,
##                           this only says how high it is
##   "zones": [[name, x, y, w, d]]    names for wide parts of the map, for where nothing else has one
##   "surfaces": {name: [r, g, b, kind, solid]}   more surfaces: a colour, a kind of town_kit.gd, and what it feels like
##                           (stone concrete wood gravel sand grass metal water: footsteps, bullet marks). One called
##                           "step_edge" is the edge of every outdoor step.
## Everything else in a plan (buildings, things, edges, spots ...) is explained in site_props.gd, town_rooms.gd and
## place_base.gd. Example: design/rooftops.json.

const SURFACES := {
	"setts": [0.58, 0.54, 0.49, "setts", "stone"], "dark_setts": [0.36, 0.35, 0.34, "setts", "stone"], "paving": [0.53, 0.50, 0.46, "paving", "stone"],
	"slabs": [0.62, 0.59, 0.53, "ashlar", "stone"], "mosaic": [0.74, 0.72, 0.67, "mosaic", "stone"], "waves": [0.74, 0.72, 0.67, "waves", "stone"],
	"concrete": [0.55, 0.53, 0.49, "concrete", "concrete"], "asphalt": [0.22, 0.22, 0.225, "concrete", "stone"], "tiles": [0.47, 0.35, 0.28, "floortile", "stone"],
	"dirt": [0.53, 0.47, 0.38, "dirt", "gravel"], "gravel": [0.50, 0.48, 0.44, "dirt", "gravel"], "mud": [0.30, 0.25, 0.19, "dirt", "gravel"],
	"sand": [0.71, 0.60, 0.46, "sand", "sand"], "scrub": [0.50, 0.50, 0.50, "scrub", "grass"], "grass": [0.42, 0.52, 0.40, "scrub", "grass"],
	"rock": [0.50, 0.50, 0.50, "rock", "stone"], "boards": [0.46, 0.38, 0.29, "boards", "wood"], "metal": [0.40, 0.42, 0.42, "metal", "metal"],
	"snow": [0.86, 0.88, 0.91, "plaster", "sand"], "masonry": [0.58, 0.53, 0.45, "masonry", "stone"], "plaster": [0.80, 0.77, 0.71, "plaster", "stone"],
	"blocks": [0.62, 0.57, 0.49, "ashlar", "stone"],
}
const CELL := 8.0          # areas are looked up by squares this big

var _areas: Array = []     # {r: [x0, y0, x1, y1], h: [sw, se, ne, nw], col, solid, steps, wall, name, kind}
var _near := {}            # square -> PackedInt32Array of areas, the topmost first
var _near_porch := {}      # square -> PackedInt32Array of porches
var _porches_in := 0
var _land: Dictionary = {}
var _valleys: Array = []
var _rough := 0.0
var _coast: Array = []
var _own_surfaces := {}


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	plinths = true
	_land = p.get("land", {})
	_own_surfaces = p.get("surfaces", {})
	_coast = _land.get("coast", [])
	var rough: Array = _land.get("rough", [0.0, 22.0])
	_rough = float(rough[0])
	noise.frequency = 1.0 / maxf(float(rough[1]), 1.0)
	for v: Dictionary in _land.get("valleys", []):
		var t := _track(v)
		t["side"] = float(v.get("side", 1.2))
		_valleys.append(t)
	var top := []
	for a: Dictionary in p.get("areas", []):
		(top if a.get("over", false) else _areas).append(_area(a))
	var flat := []
	for s: Dictionary in p.get("streets", []):
		if _slants(s["pts"]):
			_footpath(s)
		else:
			for a: Dictionary in _street(s):                   # stepped streets give way to level ones where they cross
				(_areas if s.get("steps", false) else flat).append(a)
	_areas.append_array(flat)
	_areas.append_array(top)
	for k in _areas.size():
		_note(_near, _areas[k]["r"], k)


## A surface by name: [colour, what it feels like].
func surface(nm: String) -> Array:
	var s: Array = _own_surfaces.get(nm, SURFACES.get(nm, SURFACES["paving"]))
	return [Color(s[0], s[1], s[2], Kit.KINDS[s[3]] / 255.0), s[4]]


func _area(a: Dictionary) -> Dictionary:
	var r: Array = a["rect"]
	var hh := []
	var h: Variant = a.get("h", 0.0)
	if h is Array and (h as Array).size() == 4:
		hh = h
	elif h is Array:
		var lo := float(h[0])
		var hi := float(h[1])
		match str(a.get("climbs", "n")):
			"n": hh = [lo, lo, hi, hi]
			"s": hh = [hi, hi, lo, lo]
			"e": hh = [lo, hi, hi, lo]
			_: hh = [hi, lo, lo, hi]
	else:
		hh = [h, h, h, h]
	var sf := surface(str(a.get("surface", "paving")))
	return {"r": [float(r[0]), float(r[1]), float(r[0]) + float(r[2]), float(r[1]) + float(r[3])], "h": PackedFloat64Array(hh), "col": sf[0], "solid": sf[1], "steps": a.get("steps", false),
		"wall": surface(str(a.get("wall", _land.get("wall", "masonry")))), "name": str(a.get("name", "")), "kind": str(a.get("kind", ""))}


static func _slants(pts: Array) -> bool:
	for k in range(1, pts.size()):
		if absf(float(pts[k][0]) - float(pts[k - 1][0])) > 0.01 and absf(float(pts[k][1]) - float(pts[k - 1][1])) > 0.01:
			return true
	return false


func _street(s: Dictionary) -> Array:
	var out := []                                              # [rect, corner heights]
	var pts: Array = s["pts"]
	var w := float(s["w"]) * 0.5
	var ht := func(k: int) -> float:
		return float(pts[k][2]) if (pts[k] as Array).size() > 2 else float(s.get("h", 0.0))
	var turns := func(k: int) -> bool:
		return k > 0 and k < pts.size() - 1 and (absf(float(pts[k - 1][0]) - float(pts[k][0])) > 0.01) != (absf(float(pts[k + 1][0]) - float(pts[k][0])) > 0.01)
	for k in pts.size():
		var x := float(pts[k][0])
		var y := float(pts[k][1])
		if turns.call(k):
			var hh: float = ht.call(k)
			out.append([[x - w, y - w, x + w, y + w], [hh, hh, hh, hh]])
		if k == 0:
			continue
		var x0 := float(pts[k - 1][0])
		var y0 := float(pts[k - 1][1])
		var h0: float = ht.call(k - 1)
		var h1: float = ht.call(k)
		var c0 := w if turns.call(k - 1) else 0.0
		var c1 := w if turns.call(k) else 0.0
		if absf(x - x0) > 0.01:
			var d := signf(x - x0)
			var a := x0 + d * c0
			var b := x - d * c1
			out.append([[minf(a, b), y - w, maxf(a, b), y + w], [h0, h1, h1, h0] if d > 0.0 else [h1, h0, h0, h1]])
		else:
			var d := signf(y - y0)
			var a := y0 + d * c0
			var b := y - d * c1
			out.append([[x - w, minf(a, b), x + w, maxf(a, b)], [h0, h0, h1, h1] if d > 0.0 else [h1, h1, h0, h0]])
	var sf := surface(str(s.get("surface", "paving")))
	var wall := surface(str(s.get("wall", _land.get("wall", "masonry"))))
	for e: Array in out:
		streets.append({"name": s["name"], "r": e[0], "steps": s.get("steps", false), "h": s.get("h", -1.0)})
	return out.map(func(e: Array) -> Dictionary: return {"r": e[0], "h": PackedFloat64Array(e[1]), "col": sf[0], "solid": sf[1], "steps": s.get("steps", false), "wall": wall, "name": s["name"], "kind": "street"})


## A line of points with heights, ready for on_path().
func _track(s: Dictionary) -> Dictionary:
	var q := PackedVector2Array()
	var hs := PackedFloat32Array()
	for a: Array in s["pts"]:
		q.append(Vector2(a[0], a[1]))
		hs.append(float(a[2]) if a.size() > 2 else float(s.get("h", 0.0)))
	var ln := 0.0
	var at := PackedFloat32Array([0.0])
	for k in range(1, q.size()):
		ln += q[k].distance_to(q[k - 1])
		at.append(ln)
	return {"name": s.get("name", ""), "pts": q, "w": float(s["w"]), "len": ln, "h0": hs[0], "h1": hs[-1], "s0": 0.0, "s1": ln, "hs": hs, "at": at}


func _footpath(s: Dictionary) -> void:
	var t := _track(s)
	var sf := surface(str(s.get("surface", "paving")))
	var c: Color = sf[0]
	t.merge({"steps": s.get("steps", false), "col": c, "lip": _lip(c), "solid": sf[1]})
	paths.append(t)


func path_h(p: Dictionary, s: float) -> float:
	var at: PackedFloat32Array = p["at"]
	var hs: PackedFloat32Array = p["hs"]
	for k in range(1, at.size()):
		if s <= at[k]:
			return lerpf(hs[k - 1], hs[k], clampf((s - at[k - 1]) / maxf(at[k] - at[k - 1], 0.01), 0.0, 1.0))
	return hs[-1]


# ================================================================ heights
static func _note(where: Dictionary, r: Array, k: int) -> void:
	for i in range(floori(float(r[0]) / CELL), floori(float(r[2]) / CELL) + 1):
		for j in range(floori(float(r[1]) / CELL), floori(float(r[3]) / CELL) + 1):
			var key := Vector2i(i, j)
			var l: PackedInt32Array = where.get(key, PackedInt32Array())
			l.insert(0, k)
			where[key] = l


## Everything is planned: from now on several threads ask at once.
func closed() -> void:
	while _porches_in < porches.size():
		_note(_near_porch, porches[_porches_in]["r"], _porches_in)
		_porches_in += 1


func region(x: float, y: float) -> int:
	if _porches_in < porches.size():
		closed()
	var key := Vector2i(floori(x / CELL), floori(y / CELL))
	if _near_porch.has(key):
		for k: int in _near_porch[key]:
			var r: Array = porches[k]["r"]
			if x > r[0] and x < r[2] and y > r[1] and y < r[3]:
				return PORCH + k
	return _under(x, y) + 1


## The topmost area at a spot, -1 = open country.
func _under(x: float, y: float) -> int:
	for k: int in _near.get(Vector2i(floori(x / CELL), floori(y / CELL)), PackedInt32Array()):
		var r: Array = _areas[k]["r"]
		if x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
			return k
	return -1


func height_in(rg: int, x: float, y: float) -> float:
	if rg <= NATURE:
		return nature(x, y)
	if rg >= PORCH:
		return porch_height(rg - PORCH, x, y)
	var a: Dictionary = _areas[rg - 1]
	var h: PackedFloat64Array = a["h"]
	if h[0] == h[2] and h[1] == h[3] and h[0] == h[1]:
		return h[0]
	var r: Array = a["r"]
	var u := clampf((x - float(r[0])) / (float(r[2]) - float(r[0])), 0.0, 1.0)
	var v := clampf((y - float(r[1])) / (float(r[3]) - float(r[1])), 0.0, 1.0)
	return lerpf(lerpf(h[0], h[1], u), lerpf(h[3], h[2], u), v)


func ground(x: float, y: float) -> float:
	for d: Array in plan.get("decks", []):
		if x >= float(d[0]) and x <= float(d[0]) + float(d[2]) and y >= float(d[1]) and y <= float(d[1]) + float(d[3]):
			return float(d[4])
	return height_in(region(x, y), x, y)


## The open country. (Asked for once at every corner of the land; nobody needs it every frame.)
func nature(x: float, y: float) -> float:
	var h := 0.0
	if _land.has("profile"):
		h = along(_land["profile"], y)
	if _land.has("profile_x"):
		h += along(_land["profile_x"], x)
	if _land.has("rise"):
		var rs: Dictionary = _land["rise"]
		var out := maxf(0.0, -x) * float(rs.get("west", 0.0)) + maxf(0.0, x - half.x * 2.0) * float(rs.get("east", 0.0)) \
			+ maxf(0.0, y - half.y * 2.0) * float(rs.get("north", 0.0)) + maxf(0.0, -y) * float(rs.get("south", 0.0))
		h += out / (1.0 + absf(out) * 0.0085)               # steep at first, then it flattens out
	if _coast:
		var s := y - along(_coast, x)
		if s < 0.0:
			h = maxf(float(plan.get("water", 0.0)) + s * float(_land.get("shore", 0.2)), float(_land.get("deep", -7.0)))
	for e: Array in _land.get("hills", []):
		var d := Vector2(x - float(e[0]), y - float(e[1])).length() / float(e[2])
		if d < 1.0:
			var k := (1.0 - d * d) * (1.0 - d * d) * float(e[3])
			if e.size() > 4:                                   # terraces: level most of the way, then a quick step
				var st := float(e[4])
				var q := absf(k) / st
				k = signf(k) * (floorf(q) + smooth(0.72, 1.0, q - floorf(q))) * st
			h += k
	if _rough > 0.0:
		h += noise.get_noise_2d(x, y) * _rough
	for v: Dictionary in _valleys:
		var c := on_path(v, Vector2(x, y))
		h = minf(h, c.y + maxf(0.0, c.x - float(v["w"]) * 0.5) * float(v["side"]))
	var reach := float(_land.get("blend", 0.0))
	if reach > 0.0:
		h = _blended(x, y, h, reach)
	for p: Dictionary in paths:                                  # footpaths are cut into the slope
		var c := on_path(p, Vector2(x, y))
		var hw := float(p["w"]) * 0.5
		if c.x < hw + 4.5:
			h = lerpf(c.y, h, smooth(hw + 0.5, hw + 4.5, c.x))
	return h


func _blended(x: float, y: float, h: float, reach: float) -> float:
	var best := reach
	var to := h
	for k in _areas.size():
		var r: Array = _areas[k]["r"]
		var q := Vector2(clampf(x, r[0], r[2]), clampf(y, r[1], r[3]))
		var d := q.distance_to(Vector2(x, y))
		if d < best:
			best = d
			to = height_in(k + 1, q.x, q.y)
	return lerpf(to, h, smooth(0.0, reach, best))


# ================================================================ drawing the areas
func build_town(geo: Kit.Geo, sol: Kit.Sol) -> void:
	if _areas.is_empty():
		return
	var lx := []
	var ly := []
	for l: Array in [_areas.map(func(a: Dictionary) -> Array: return a["r"]), houses, porches.map(func(p: Dictionary) -> Array: return p["r"])]:
		for r: Array in l:
			lx.append_array([float(r[0]), float(r[2])])
			ly.append_array([float(r[1]), float(r[3])])
	var xs := _lines(lx, -9999.0, 9999.0)
	var ys := _lines(ly, -9999.0, 9999.0)
	var nx := xs.size() - 1
	var ny := ys.size() - 1
	var reg := PackedInt32Array()                      # -1 = a house stands here
	reg.resize(nx * ny)
	for j in ny:
		var cy := (ys[j] + ys[j + 1]) * 0.5
		var row := houses.filter(func(h: Array) -> bool: return cy > float(h[1]) and cy < float(h[3]))
		for i in nx:
			var cx := (xs[i] + xs[i + 1]) * 0.5
			var rg := -2
			for h: Array in row:
				if cx > float(h[0]) and cx < float(h[2]):
					rg = -1
					break
			reg[j * nx + i] = region(cx, cy) if rg == -2 else rg
	for j in ny:                                       # the ground itself, joined up along x
		var i := 0
		while i < nx:
			var rg := reg[j * nx + i]
			var k := i + 1
			while k < nx and reg[j * nx + k] == rg:
				k += 1
			if rg > 0:
				_patch(geo, sol, rg, xs[i], ys[j], xs[k], ys[j + 1])
			i = k
	for j in ny:                                       # walls where it jumps
		for i in nx + 1:
			_jump(geo, sol, reg[j * nx + i - 1] if i > 0 else 0, reg[j * nx + i] if i < nx else 0, Vector2(xs[i], ys[j]), Vector2(xs[i], ys[j + 1]), Vector2(1, 0))
	for j in ny + 1:
		var i := 0
		while i < nx:
			var a := reg[(j - 1) * nx + i] if j > 0 else 0
			var b := reg[j * nx + i] if j < ny else 0
			var k := i + 1
			while k < nx and a > 0 and b > 0 and (reg[(j - 1) * nx + k] if j > 0 else 0) == a and (reg[j * nx + k] if j < ny else 0) == b:
				k += 1
			_jump(geo, sol, a, b, Vector2(xs[i], ys[j]), Vector2(xs[k], ys[j]), Vector2(0, 1))
			i = k


func _paint(rg: int, x: float, y: float) -> Array:            # [colour, what it feels like, steps, wall]
	if rg >= PORCH:                                            # a doorstep: its wall is that of what it stands on
		var k := _under(x, y)
		return [surface("slabs")[0], "stone", int(porches[rg - PORCH]["ax"]) != 0, _areas[k]["wall"] if k >= 0 else surface("masonry")]
	var a: Dictionary = _areas[rg - 1]
	return [a["col"], a["solid"], a["steps"], a["wall"]]


func _patch(geo: Kit.Geo, sol: Kit.Sol, rg: int, x0: float, y0: float, x1: float, y1: float) -> void:
	var pt := _paint(rg, (x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var a := W(x0, y1, height_in(rg, x0, y1))
	var b := W(x1, y1, height_in(rg, x1, y1))
	var c := W(x1, y0, height_in(rg, x1, y0))
	var d := W(x0, y0, height_in(rg, x0, y0))
	sol.tri_quad(a, b, c, d, pt[1])
	if pt[2] and maxf(absf(a.y - d.y), absf(a.y - b.y)) > 0.05:
		var col: Color = pt[0]
		draw_steps(geo, a, b, c, d, col, 0.165, _lip(col), 0.2)          # (a flight is often drawn in several pieces: no gap between them)
		return
	geo.face(a, b, c, d, pt[0], Vector3.UP)


## The edge of a step: the plan's surface "step_edge", or a lighter shade of the step.
func _lip(col: Color) -> Color:
	return surface("step_edge")[0] if _own_surfaces.has("step_edge") else Color(col.r * 1.16, col.g * 1.16, col.b * 1.16, col.a)


func _jump(geo: Kit.Geo, sol: Kit.Sol, ra: int, rb: int, p: Vector2, q: Vector2, across: Vector2) -> void:
	if ra == rb or ra < 0 or rb < 0:
		return
	var a0 := height_in(ra, p.x, p.y)
	var a1 := height_in(ra, q.x, q.y)
	var b0 := height_in(rb, p.x, p.y)
	var b1 := height_in(rb, q.x, q.y)
	if absf(a0 - b0) < 0.03 and absf(a1 - b1) < 0.03:
		return
	if (a0 - b0) * (a1 - b1) < -0.0009:                          # they cross: a wall on each side of where they do
		var m := p.lerp(q, (a0 - b0) / ((a0 - b0) - (a1 - b1)))
		_wall_between(geo, sol, ra, rb, p, m, across)
		_wall_between(geo, sol, ra, rb, m, q, across)
		return
	_wall_between(geo, sol, ra, rb, p, q, across)


func _wall_between(geo: Kit.Geo, sol: Kit.Sol, ra: int, rb: int, p: Vector2, q: Vector2, across: Vector2) -> void:
	var a0 := height_in(ra, p.x, p.y)
	var a1 := height_in(ra, q.x, q.y)
	var b0 := height_in(rb, p.x, p.y)
	var b1 := height_in(rb, q.x, q.y)
	var hi_a := a0 + a1 > b0 + b1
	var out := Vector3(across.x, 0, -across.y) * (1.0 if hi_a else -1.0)
	var top := ra if hi_a else rb
	var wall: Array = _paint(top, (p.x + q.x) * 0.5, (p.y + q.y) * 0.5)[3] if top > 0 else surface(str(_land.get("steep_surface", "rock")))
	var va := W(p.x, p.y, maxf(a0, b0))
	var vb := W(q.x, q.y, maxf(a1, b1))
	var vc := W(q.x, q.y, minf(a1, b1) - 0.3)
	var vd := W(p.x, p.y, minf(a0, b0) - 0.3)
	geo.face(va, vb, vc, vd, wall[0], out)
	sol.tri_quad(va, vb, vc, vd, wall[1])


# ================================================================ drawing the land
func build_nature(geo: Kit.Geo, sol: Kit.Sol) -> void:
	if _land.is_empty():
		return
	var cell := float(_land.get("cell", 2.0))
	var lx := _far_lines(half.x * 2.0, cell)
	var ly := _far_lines(half.y * 2.0, cell)
	for a: Dictionary in _areas:                                # the land's squares end where an area begins
		var r: Array = a["r"]
		lx.append_array([float(r[0]), float(r[2])])
		ly.append_array([float(r[1]), float(r[3])])
	var xs := _lines(lx, -99999.0, 99999.0)
	var ys := _lines(ly, -99999.0, 99999.0)
	var nx := xs.size()
	var ny := ys.size()
	var hs := PackedFloat32Array()
	hs.resize(nx * ny)
	var used := PackedByteArray()                               # 1 = a corner of a drawn square
	used.resize(nx * ny)
	var full := PackedByteArray()
	full.resize(nx * ny)
	for j in ny - 1:
		var cy := (ys[j] + ys[j + 1]) * 0.5
		for i in nx - 1:
			if _under((xs[i] + xs[i + 1]) * 0.5, cy) >= 0:
				continue
			full[j * nx + i] = 1
			used[j * nx + i] = 1
			used[j * nx + i + 1] = 1
			used[(j + 1) * nx + i] = 1
			used[(j + 1) * nx + i + 1] = 1
	for j in ny:
		for i in nx:
			if used[j * nx + i]:
				hs[j * nx + i] = nature(xs[i], ys[j])
	var flat := surface(str(_land.get("surface", "scrub")))
	var shore := surface(str(_land.get("shore_surface", "sand")))
	var steep := surface(str(_land.get("steep_surface", "rock")))
	var limit := float(_land.get("steep", 0.8))
	var wet := float(plan.get("water", -9999.0)) + 1.1
	var idx := PackedInt32Array()
	idx.resize(nx * ny)
	for j in ny:
		for i in nx:
			var k := j * nx + i
			if not used[k]:
				continue
			var i0 := i - 1 if i > 0 and used[k - 1] else i
			var i1 := i + 1 if i < nx - 1 and used[k + 1] else i
			var j0 := j - 1 if j > 0 and used[k - nx] else j
			var j1 := j + 1 if j < ny - 1 and used[k + nx] else j
			var sx := (hs[j * nx + i1] - hs[j * nx + i0]) / maxf(xs[i1] - xs[i0], 0.1)
			var sy := (hs[j1 * nx + i] - hs[j0 * nx + i]) / maxf(ys[j1] - ys[j0], 0.1)
			idx[k] = geo.v.size()
			geo.v.append(W(xs[i], ys[j], hs[k]))
			geo.n.append(Vector3(-sx, 1.0, sy).normalized())
			geo.c.append(shore[0] if hs[k] < wet else (steep[0] if absf(sx) + absf(sy) > limit else flat[0]))
			geo.t.append(Vector2(1.0, 0.0))
	var solid := {}
	for j in ny - 1:
		for i in nx - 1:
			if not full[j * nx + i]:
				continue
			var a := idx[(j + 1) * nx + i]
			var b := idx[(j + 1) * nx + i + 1]
			var c := idx[j * nx + i + 1]
			var d := idx[j * nx + i]
			geo.i.append_array(PackedInt32Array([a, b, c, a, c, d]))
			if xs[i] > -30.0 and xs[i] < half.x * 2.0 + 30.0 and ys[j] > -30.0 and ys[j] < half.y * 2.0 + 30.0:
				var nm: String = shore[1] if geo.v[d].y < wet else flat[1]
				var f: PackedVector3Array = solid.get(nm, PackedVector3Array())
				f.append_array(PackedVector3Array([geo.v[a], geo.v[b], geo.v[c], geo.v[a], geo.v[c], geo.v[d]]))
				solid[nm] = f
	for nm: String in solid:
		sol.add_faces(nm, solid[nm])


## Lines from far outside, closer and closer together, across the map every `cell` metres, and out again.
func _far_lines(size: float, cell: float) -> Array:
	var out := []
	var n := maxi(1, roundi(size / cell))
	for k in n + 1:
		out.append(size * k / n)
	var step := cell
	var o := 0.0
	var reach := float(_land.get("reach", 900.0))
	while o < reach:
		step = minf(step * 1.3, maxf(48.0, cell))
		o += step
		out.append_array([-o, size + o])
	return out


## Footpaths: steps, or a smooth strip.
func build_paths(geo: Kit.Geo) -> void:
	for p: Dictionary in paths:
		var n := maxi(2, roundi(float(p["len"]) / 1.5))
		var hw := float(p["w"]) * 0.5
		var last := []
		for k in n + 1:
			var s := float(p["len"]) * k / n
			var c := path_at(p, s)
			var d := (path_at(p, s + 0.4) - path_at(p, s - 0.4)).normalized()
			var side := Vector2(-d.y, d.x) * hw
			var hh := path_h(p, s) + 0.03
			var now := [W(c.x + side.x, c.y + side.y, hh), W(c.x - side.x, c.y - side.y, hh)]
			if last:
				if p["steps"] and absf((now[0] as Vector3).y - (last[0] as Vector3).y) > 0.05:
					draw_steps(geo, now[0], now[1], last[1], last[0], p["col"], 0.165, p["lip"], 0.2)
				else:
					geo.face(last[0], now[0], now[1], last[1], p["col"], Vector3.UP)
			last = now


# ================================================================ names
func place_at(x: float, y: float) -> String:
	for k: int in _near.get(Vector2i(floori(x / CELL), floori(y / CELL)), PackedInt32Array()):
		var a: Dictionary = _areas[k]
		var r: Array = a["r"]
		if a["name"] != "" and x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
			return a["name"]
	for p: Dictionary in paths:
		if on_path(p, Vector2(x, y)).x < float(p["w"]) * 0.5 + 1.5:
			return p["name"]
	for z: Array in plan.get("zones", []):
		if x >= float(z[1]) and x <= float(z[1]) + float(z[3]) and y >= float(z[2]) and y <= float(z[2]) + float(z[4]):
			return z[0]
	return ""
