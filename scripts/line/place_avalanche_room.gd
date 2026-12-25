extends "res://scripts/line/town_house.gd"
## A room or a tunnel inside the mountain. The rest of the game sees a house with one floor (names, posts, cover, furniture);
## its walls are the rock around a clear space. A row of the plan's "inside" / "rooms":
##   {"name", "rect": [x, y, w, d], "z": floor height, "h": how high, "look": "rock" (bare), "concrete" or "mixed",
##    "arch": "ew" or "ns" (a vault along that direction), "lamps": [[u, v], ...], "light": "white" "red" "warm", "power": 1.0,
##    "roles": [...] as for houses, or: "generators" "screens" "guard" "mess" "servers", "stuff": [[thing, u, v, turned], ...]}
## and "doors": [[room, room, where (x or y), width, height, how it looks], ...] between two rooms that face each other. When
## their floors aren't level, the way between them is a flight of steps. ["", room ...] = out of the mountain.
## "windows": [[room, side, where, width, bottom, top, depth], ...]

const Snow := preload("res://scripts/line/place_avalanche_look.gd")

const TH := 0.55                       # the rock behind a wall, as far as bullets care
const LIGHTS := {"white": Color(0.86, 0.93, 1.0), "red": Color(1.0, 0.16, 0.08), "warm": Color(1.0, 0.74, 0.46)}
const ROCK := Color(0.46, 0.455, 0.46, 15 / 255.0)
const CONCRETE := Color(0.50, 0.50, 0.49, 5 / 255.0)
const PALE := Color(0.60, 0.60, 0.57, 5 / 255.0)
const FLOOR := Color(0.40, 0.40, 0.395, 5 / 255.0)
const STEEL := Color(0.25, 0.27, 0.28, 7 / 255.0)
const NOSE := Color(0.62, 0.47, 0.10, 5 / 255.0)
const YELLOW := Color(0.72, 0.50, 0.05, 7 / 255.0)
const PIPE := [Color(0.30, 0.33, 0.33, 7 / 255.0), Color(0.42, 0.10, 0.07, 7 / 255.0), Color(0.14, 0.26, 0.36, 7 / 255.0)]

class Lamps:                           # baked light: x = daylight, y = what the lamps give (their colour is the material's)
	var at := PackedVector3Array()
	var pow_ := PackedFloat32Array()
	var sky := PackedVector3Array()
	var sky_pow := PackedFloat32Array()
	var base := 0.20
	var fall := 0.15

	func light_at(p: Vector3) -> Vector2:
		var a := base
		for k in sky.size():
			a += sky_pow[k] / (1.0 + p.distance_squared_to(sky[k]) * 0.10)
		var w := 0.0
		for k in at.size():
			w += pow_[k] / (1.0 + p.distance_squared_to(at[k]) * fall)
		return Vector2(minf(a, 0.9), minf(w, 1.5))

var row: Dictionary = {}
var top := 3.2                         # how high the space is
var spring := 3.2                      # where the vault begins
var arch := ""
var look := "rock"
var ways: Array = []                   # openings: {side, at, w, b0, b1, gap, z1: the floor at the far end, style, mine, window}
var lamps := Lamps.new()
var noise := FastNoiseLite.new()


static func lamp_colour(nm: String) -> Color:
	return LIGHTS.get(nm, LIGHTS["white"])


func setup_room(ground: Ground, e: Dictionary, index: int) -> void:
	row = e
	var r: Array = e["rect"]
	var cfg_ := {"z0": e["z"], "fh": e["h"], "roles": [e.get("roles", ["none"])], "safe": e.get("safe", false), "lit": 1.0}
	setup(ground, [e["name"], r[0], r[1], r[2], r[3], int(e.get("floors", 1)), 0, cfg_], index, false)
	if e.has("floors"):
		fh = float(e["h"]) / int(e["floors"])
	top = float(e["h"])
	arch = str(e.get("arch", ""))
	spring = top - minf(1.15, (d if arch == "ew" else w) * 0.30) if arch else top
	look = str(e.get("look", "rock"))
	noise.seed = 31
	noise.frequency = 0.42
	noise.fractal_octaves = 2


func _way_ends(e: Dictionary) -> Array:            # the four corners of a way on the floor: near left, near right, far right, far left
	var f := _frame(e["side"])
	var a0: float = float(e["at"]) - float(e["w"]) * 0.5
	var a1: float = float(e["at"]) + float(e["w"]) * 0.5
	var g_: float = e["gap"]
	var up: float = float(e["z1"]) - z0
	return [fp(f, a0, 0.0, 0.0), fp(f, a1, 0.0, 0.0), fp(f, a1, up, -g_), fp(f, a0, up, -g_)]


## Is this spot in one of the ways this room draws?
func in_way(p: Vector3) -> bool:
	for e: Dictionary in ways:
		if e.get("window", false) or not e["mine"]:
			continue
		var c := _way_ends(e)
		var lo := (c[0] as Vector3).min(c[2])
		var hi := (c[0] as Vector3).max(c[2])
		if p.x > lo.x - 0.05 and p.x < hi.x + 0.05 and p.z > lo.z - 0.05 and p.z < hi.z + 0.05 and p.y > lo.y - 0.6 and p.y < hi.y + 3.0:
			return true
	return false


# ================================================================ planning
func plan_openings() -> void:
	for e: Dictionary in ways:
		if not e.get("window", false):
			openings[0].append({"side": e["side"], "bay": 0, "at": e["at"], "kind": "door", "w": e["w"]})
	if row.has("exit"):
		openings[floors - 1].append({"side": row["exit"][0], "bay": 0, "at": row["exit"][1], "kind": "door", "w": 1.5})


func _plan_room() -> void:
	var r := {"i": 0, "i0": 0, "j0": 0, "i1": nu, "j1": nv, "hall": false, "u0": 0.0, "u1": w, "v0": 0.0, "v1": d, "floor": 0, "lit": true, "light": lamps, "lamp": Vector2(w * 0.5, d * 0.5)}
	rooms[0].append(r)
	var power := float(row.get("power", 0.85))
	lamps.base = float(row.get("dark", 0.20))
	for e: Array in row.get("lamps", []):
		lamps.at.append(P(e[0], e[1], (e[2] if e.size() > 2 else top) - 0.5))
		lamps.pow_.append(power)
	for e: Dictionary in ways:
		var q := _inner(e["side"], e["at"], 0.0)
		var hw := float(e["w"]) * 0.5
		if e.get("window", false) or e.get("out", false):
			lamps.sky.append(P(q.x, q.y, (float(e["b0"]) + float(e["b1"])) * 0.5))
			lamps.sky_pow.append(0.5)
		var deep := 1.0 if e.get("window", false) else 1.6
		match str(e["side"]):
			"S": keep[0].append(Rect2(q.x - hw - 0.15, 0.0, hw * 2.0 + 0.3, deep))
			"N": keep[0].append(Rect2(q.x - hw - 0.15, d - deep, hw * 2.0 + 0.3, deep))
			"W": keep[0].append(Rect2(0.0, q.y - hw - 0.15, deep, hw * 2.0 + 0.3))
			_: keep[0].append(Rect2(w - deep, q.y - hw - 0.15, deep, hw * 2.0 + 0.3))


## Where somebody can wait for you: spread over the floor, looking at the nearest way in.
func _find_spots() -> void:
	var n := 0
	var nu_ := maxi(2, int(w / 2.6))
	var nv_ := maxi(2, int(d / 2.6))
	for i in nu_:
		for j in nv_:
			var u := lerpf(0.75, w - 0.75, (i + 0.5) / nu_)
			var v := lerpf(0.75, d - 0.75, (j + 0.5) / nv_)
			var best := 1.0e9
			var to := Vector2.ZERO
			for e: Dictionary in ways:
				if e.get("window", false):
					continue
				var q := _inner(e["side"], e["at"], 0.0)
				var dd := q.distance_to(Vector2(u, v))
				if dd < best:
					best = dd
					to = q
			if best < 2.2 or best > 40.0:
				continue
			posts.append({"pos": P(u, v, 0.0), "look": Vector3(to.x - u, 0, -(to.y - v)).normalized(), "place": nm, "floor": 0, "kind": "window"})
			n += 1
	for e: Dictionary in ways:
		var f := _frame(e["side"])
		if e.get("window", false):
			var m := maxi(1, int(float(e["w"]) / 1.8))
			for q in m:
				var a := float(e["at"]) + ((q + 0.5) / m - 0.5) * float(e["w"])
				posts.append({"pos": fp(f, a, 0.0, 0.5), "look": f["N"], "place": nm, "floor": 0, "kind": "window"})
		else:
			posts.append({"pos": fp(f, e["at"], 0.0, 0.9), "look": f["N"], "place": nm, "floor": 0, "kind": "door"})
	stats_posts = n

var stats_posts := 0


# ================================================================ the rock
func make() -> void:
	_plan_room()
	inn.lit = lamps
	things.lit = lamps
	if row.get("shaft", false):
		_shaft()
	else:
		_space()
	for e: Dictionary in ways:
		if e.get("window", false):
			_window(e)
		elif e["mine"]:
			_way(e)
		_frame_round(e)
	_lamps_and_pipes()
	var rooms_mesh := inn
	inn = things
	for e: Array in row.get("stuff", []):
		_stuff(e)
	for r: Dictionary in rooms[0]:
		_furnish(r)
	inn = rooms_mesh
	inn.lit = null
	things.lit = null
	_find_spots()


func _rough(p: Vector3) -> float:
	if look == "concrete":
		return 0.0
	return clampf(0.13 + noise.get_noise_3d(p.x, p.y * 1.2, p.z) * 0.36, 0.0, 0.34)


func _arch_h(s: float, wide: float) -> float:
	var t := clampf(s / wide * 2.0 - 1.0, -1.0, 1.0)
	return spring + (top - spring) * sqrt(maxf(0.0, 1.0 - t * t))


static func _steps_between(a: float, b: float, step: float) -> Array:
	var out := []
	var n := maxi(1, roundi((b - a) / step))
	for q in n + 1:
		out.append(lerpf(a, b, float(q) / n))
	return out


func _space() -> void:
	var wall := ROCK if look != "concrete" else CONCRETE
	# the floor reaches under the uneven walls
	inn.day = Vector2(0.2, 0)
	var ul := _steps_between(0.0, w, 1.6)
	var vl := _steps_between(0.0, d, 1.6)
	for i in ul.size() - 1:
		for j in vl.size() - 1:
			inn.quad(P(ul[i], vl[j + 1], 0), P(ul[i + 1], vl[j + 1], 0), P(ul[i + 1], vl[j], 0), P(ul[i], vl[j], 0), Vector3.UP, FLOOR)
	if look != "concrete":
		for e: Array in [[-0.36, -0.36, w + 0.36, 0.0], [-0.36, d, w + 0.36, d + 0.36], [-0.36, 0.0, 0.0, d], [w, 0.0, w + 0.36, d]]:
			inn.quad(P(e[0], e[3], -0.03), P(e[2], e[3], -0.03), P(e[2], e[1], -0.03), P(e[0], e[1], -0.03), Vector3.UP, FLOOR)
	sol.box(o.x - 0.3, z0 - 0.5, o.z - d - 0.3, o.x + w + 0.3, z0, o.z + 0.3, "concrete")      # (a sloping way starts 0.45 m out)
	sol.box(o.x - TH, z0 + top, o.z - d - TH, o.x + w + TH, z0 + top + 0.5, o.z + TH, "stone")
	# the walls
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		var mine := ways.filter(func(e: Dictionary) -> bool: return e["side"] == side)
		var clear := func(v: float, end: float, cuts_: Array) -> bool:      # no slivers beside a door
			return v < 0.01 or v > end - 0.01 or cuts_.all(func(c: float) -> bool: return absf(v - c) > 0.5)
		var ac := []
		var hc := []
		for e: Dictionary in mine:
			ac.append_array([float(e["at"]) - float(e["w"]) * 0.5, float(e["at"]) + float(e["w"]) * 0.5])
			hc.append_array([float(e["b0"]), float(e["b1"])])
		var al := _steps_between(0.0, ln, 1.25).filter(func(v: float) -> bool: return clear.call(v, ln, ac))
		var hl := _steps_between(0.0, spring, 1.15).filter(func(v: float) -> bool: return clear.call(v, spring, hc))
		for e: Dictionary in mine:
			al.append_array([float(e["at"]) - float(e["w"]) * 0.5, float(e["at"]) + float(e["w"]) * 0.5])
			hl.append_array([float(e["b0"]), float(e["b1"])])
		al.sort()
		hl.sort()
		var aa := Ground._lines(al, 0.0, ln)
		var hh := Ground._lines(hl, 0.0, maxf(spring, 0.1))
		var open := func(a: float, h: float) -> bool:
			return mine.any(func(e: Dictionary) -> bool: return absf(a - float(e["at"])) < float(e["w"]) * 0.5 and h > float(e["b0"]) and h < float(e["b1"]))
		var pt := func(i: int, j: int) -> Vector3:
			var a := aa[i]
			var h := hh[j]
			var p := fp(f, a, h, 0.0)
			var t := _rough(p)
			if i == 0 or i == aa.size() - 1 or j == hh.size() - 1:
				t = 0.0
			for e: Dictionary in mine:                             # straight where a door's frame sits
				if absf(a - float(e["at"])) < float(e["w"]) * 0.5 + 0.02 and h < float(e["b1"]) + 0.02 and h > float(e["b0"]) - 0.02:
					t = 0.0
			return fp(f, a, h if j > 0 else -0.12, -t)
		for i in aa.size() - 1:
			for j in hh.size() - 1:
				if open.call((aa[i] + aa[i + 1]) * 0.5, (hh[j] + hh[j + 1]) * 0.5):
					continue
				var c := wall
				if look == "mixed" and hh[j] < 1.5:
					c = PALE
				inn.face(pt.call(i, j + 1), pt.call(i + 1, j + 1), pt.call(i + 1, j), pt.call(i, j), c, -(f["N"] as Vector3))
		if arch and (arch == "ew") == (side in ["W", "E"]):         # the half moon at the end of a vault
			var sl := _steps_between(0.0, ln, ln / 8.0)
			for i in sl.size() - 1:
				var a: float = sl[i]
				var b: float = sl[i + 1]
				inn.face(fp(f, a, _arch_h(a, ln), 0.0), fp(f, b, _arch_h(b, ln), 0.0), fp(f, b, spring, 0.0), fp(f, a, spring, 0.0), wall, -(f["N"] as Vector3))
		# what stops people and bullets
		var cuts := mine.duplicate()
		cuts.sort_custom(func(x_: Dictionary, y_: Dictionary) -> bool: return float(x_["at"]) < float(y_["at"]))
		var a0 := -TH
		for e: Dictionary in cuts:
			var e0 := float(e["at"]) - float(e["w"]) * 0.5
			var e1 := float(e["at"]) + float(e["w"]) * 0.5
			_sbox(f, a0, e0, -0.3, top + 0.2, -TH, 0.0, "stone", -1)
			_sbox(f, e0, e1, e["b1"], top + 0.2, -TH, 0.0, "stone", -1)
			if float(e["b0"]) > 0.05:
				_sbox(f, e0, e1, -0.3, e["b0"], -TH, 0.0, "stone", -1)
			a0 = e1
		_sbox(f, a0, ln + TH, -0.3, top + 0.2, -TH, 0.0, "stone", -1)
	_ceiling(wall)


func _ceiling(wall: Color) -> void:
	if arch:
		var along := w if arch == "ew" else d
		var wide := d if arch == "ew" else w
		var sl := _steps_between(0.0, wide, wide / 8.0)
		var al := _steps_between(0.0, along, 1.3)
		var pt := func(i: int, j: int) -> Vector3:
			var a: float = al[i]
			var s: float = sl[j]
			var h := _arch_h(s, wide)
			var p := P(a, s, h) if arch == "ew" else P(s, a, h)
			if j == 0 or j == sl.size() - 1 or i == 0 or i == al.size() - 1:
				return p
			var out := Vector3(0, 1, 0) + (Vector3(0, 0, -1) if arch == "ew" else Vector3(1, 0, 0)) * (s / wide - 0.5) * 1.4
			return p + out.normalized() * _rough(p)
		for i in al.size() - 1:
			for j in sl.size() - 1:
				var mid := P((float(al[i]) + float(al[i + 1])) * 0.5, wide * 0.5, 1.2) if arch == "ew" else P(wide * 0.5, (float(al[i]) + float(al[i + 1])) * 0.5, 1.2)
				var a: Vector3 = pt.call(i, j)
				inn.face(a, pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1), wall, mid - a)
		return
	var ul := _steps_between(0.0, w, 1.5)
	var vl := _steps_between(0.0, d, 1.5)
	var pt := func(i: int, j: int) -> Vector3:
		var p := P(ul[i], vl[j], top)
		if i == 0 or j == 0 or i == ul.size() - 1 or j == vl.size() - 1:
			return p
		return p + Vector3(0, _rough(p), 0)
	for i in ul.size() - 1:
		for j in vl.size() - 1:
			inn.face(pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1), wall if look != "mixed" else CONCRETE, Vector3.DOWN)
	if look != "rock":                                              # steel beams under the ceiling
		var ew := w < d
		var ln := d if ew else w
		var n := maxi(1, roundi(ln / 3.4))
		for q in n:
			var a := ln * (q + 0.5) / n
			for e: Array in [[0.10, 0.30, 0.04], [0.02, 0.26, 0.10], [0.10, 0.06, 0.04]]:
				var hw := float(e[0])
				var h1 := top - (0.30 - float(e[1])) + 0.0
				var h0 := h1 - (0.04 if hw > 0.05 else 0.24)
				if ew:
					_ibox(0.0, a - hw, h0, w, a + hw, h1, STEEL)
				else:
					_ibox(a - hw, 0.0, h0, a + hw, d, h1, STEEL)


# ================================================================ ways through the rock
func _way(e: Dictionary) -> void:
	var c := _way_ends(e)
	var tall: float = float(e["b1"])
	var g_: float = e["gap"]
	var rise: float = float(e["z1"]) - z0
	var wall := CONCRETE if g_ < 3.2 or look == "concrete" else ROCK
	var a: Vector3 = c[0]
	var b: Vector3 = c[1]
	var b2: Vector3 = c[2]
	var a2: Vector3 = c[3]
	var side := (b - a).normalized()
	var out := Vector3(a2.x - a.x, 0, a2.z - a.z).normalized()
	var flat := 0.45 if absf(rise) > 0.1 else 0.0
	var floor_at := func(p: Vector3, q: Vector3, t: float) -> Vector3:       # along the floor: level at both ends
		var m := p.lerp(q, t)
		m.y = z0 + rise * clampf((t * g_ - flat) / maxf(g_ - flat * 2.0, 0.01), 0.0, 1.0)
		return m
	var n := maxi(1, roundi(g_ / 1.2))
	var up := Vector3(0, tall, 0)
	for q in n:
		var t0 := float(q) / n
		var t1 := float(q + 1) / n
		var p0: Vector3 = floor_at.call(a, a2, t0)
		var p1: Vector3 = floor_at.call(a, a2, t1)
		var q0: Vector3 = floor_at.call(b, b2, t0)
		var q1: Vector3 = floor_at.call(b, b2, t1)
		var m0 := Vector3(0, tall * 0.5, 0)
		for h: Array in [[Vector3(0, -0.4, 0), m0], [m0, up]]:
			inn.face(p0 + h[1], p1 + h[1], p1 + h[0], p0 + h[0], wall, side)
			inn.face(q0 + h[1], q1 + h[1], q1 + h[0], q0 + h[0], wall, -side)
		inn.face(p0 + up, p1 + up, q1 + up, q0 + up, wall, Vector3.DOWN)
		if absf(rise) < 0.1:
			inn.face(p0, p1, q1, q0, FLOOR, Vector3.UP)
	var s0: Vector3 = floor_at.call(a, a2, flat / g_)
	var s1: Vector3 = floor_at.call(a, a2, 1.0 - flat / g_)
	var r0: Vector3 = floor_at.call(b, b2, flat / g_)
	var r1: Vector3 = floor_at.call(b, b2, 1.0 - flat / g_)
	if absf(rise) > 0.1:
		for h: Array in [[a, s0, r0, b], [s1, a2, b2, r1]]:
			inn.face(h[0], h[1], h[2], h[3], FLOOR, Vector3.UP)
		if rise > 0.0:
			Ground.draw_steps(inn, s1, r1, r0, s0, FLOOR, 0.18, NOSE)
		else:
			Ground.draw_steps(inn, s0, r0, r1, s1, FLOOR, 0.18, NOSE)
		for s: Array in [[s0, s1, 1.0], [r0, r1, -1.0]]:            # handrails
			var off := side * 0.09 * float(s[2]) + Vector3(0, 0.95, 0)
			inn.tube((s[0] as Vector3) + off, (s[1] as Vector3) + off, 0.025, 0.025, 6, YELLOW)
	var under := Vector3(0, -0.5, 0)
	for h: Array in [[a, s0, r0, b], [s0, s1, r1, r0], [s1, a2, b2, r1]]:
		if (h[0] as Vector3).distance_to(h[1]) > 0.05:
			sol.hull(PackedVector3Array([h[0], h[1], h[2], h[3], h[0] + under, h[1] + under, h[2] + under, h[3] + under]), "concrete")
			sol.hull(PackedVector3Array([h[0] + up, h[1] + up, h[2] + up, h[3] + up, h[0] + up - under, h[1] + up - under, h[2] + up - under, h[3] + up - under]), "stone")
	for s: Array in [[a, a2, -1.0], [b, b2, 1.0]]:
		var th := side * 0.4 * float(s[2])
		var hi := Vector3(0, tall + maxf(rise, 0.0) + 0.3, 0)
		var lo := Vector3(0, minf(rise, 0.0) - 0.4, 0)
		var p: Vector3 = s[0]
		var q := Vector3((s[1] as Vector3).x, p.y, (s[1] as Vector3).z)
		sol.hull(PackedVector3Array([p + lo, q + lo, p + hi, q + hi, p + lo + th, q + lo + th, p + hi + th, q + hi + th]), "stone")
	if g_ > 5.0:                                                    # a long way has a lamp of its own
		for t: float in [0.27, 0.73]:
			var p: Vector3 = (floor_at.call(a, a2, t) as Vector3).lerp(floor_at.call(b, b2, t), 0.5) + Vector3(0, tall - 0.12, 0)
			_lamp_box(p, out)


## A steel frame round a door, on this room's side; "steel": with its door standing open against the wall.
func _frame_round(e: Dictionary) -> void:
	var f := _frame(e["side"])
	var a0 := float(e["at"]) - float(e["w"]) * 0.5
	var a1 := float(e["at"]) + float(e["w"]) * 0.5
	var h0: float = e["b0"]
	var h1: float = e["b1"]
	var style := str(e.get("style", ""))
	if style == "rock":
		return
	var c := YELLOW if style == "yellow" else (CONCRETE if style == "" else STEEL)
	var wide := 0.16 if style != "" else 0.24
	fbox(inn, f, a0 - wide, a0, h0, h1 + wide, -0.02, 0.09, c, 1)
	fbox(inn, f, a1, a1 + wide, h0, h1 + wide, -0.02, 0.09, c, 1)
	fbox(inn, f, a0 - wide, a1 + wide, h1, h1 + wide, -0.02, 0.10, c)
	if style == "steel" and not e.get("window", false):
		var ln := w if e["side"] in ["S", "N"] else d
		var l := float(e["w"])
		var s := 1.0 if ln - a1 > a0 else -1.0
		var e0 := a1 + 0.18 if s > 0.0 else a0 - 0.18 - l
		if e0 > 0.05 and e0 + l < ln - 0.05:
			fbox(inn, f, e0, e0 + l, 0.04, h1 - 0.04, 0.02, 0.09, Kit.C(Kit.METAL, 0.20, 0.28, 0.27))
			for q in 3:
				fbox(inn, f, e0 + 0.06, e0 + l - 0.06, 0.35 + q * (h1 - 0.7) * 0.5, 0.45 + q * (h1 - 0.7) * 0.5, 0.09, 0.115, STEEL)
			var hub := fp(f, e0 + l * 0.5, h1 * 0.5 + 0.22, 0.17)
			var A: Vector3 = f["A"]
			var on := func(q: float) -> Vector3: return hub + (A * cos(q) + Vector3.UP * sin(q)) * 0.19
			for q in 12:
				inn.tube(on.call(q * TAU / 12.0), on.call((q + 1) * TAU / 12.0), 0.018, 0.018, 5, YELLOW, false, false)
			for q in 2:
				inn.tube(on.call(q * PI * 0.5 + 0.5), on.call(q * PI * 0.5 + 0.5 + PI), 0.013, 0.013, 4, YELLOW, false, false)
			inn.tube(hub + (f["N"] as Vector3) * 0.08, hub, 0.035, 0.035, 8, STEEL)


func _window(e: Dictionary) -> void:
	var f := _frame(e["side"])
	var a0 := float(e["at"]) - float(e["w"]) * 0.5
	var a1 := float(e["at"]) + float(e["w"]) * 0.5
	var b0: float = e["b0"]
	var b1: float = e["b1"]
	var g_: float = e["gap"]
	var n := maxi(1, roundi(g_ / 1.0))
	for q in n:
		var t0 := -g_ * q / n
		var t1 := -g_ * (q + 1) / n
		for m in 5:
			var x0 := lerpf(a0, a1, m / 5.0)
			var x1 := lerpf(a0, a1, (m + 1) / 5.0)
			inn.face(fp(f, x0, b0, t0), fp(f, x1, b0, t0), fp(f, x1, b0, t1), fp(f, x0, b0, t1), PALE, Vector3.UP)
			inn.face(fp(f, x0, b1, t0), fp(f, x1, b1, t0), fp(f, x1, b1, t1), fp(f, x0, b1, t1), PALE, Vector3.DOWN)
		inn.face(fp(f, a0, b1, t0), fp(f, a0, b1, t1), fp(f, a0, b0, t1), fp(f, a0, b0, t0), PALE, f["A"])
		inn.face(fp(f, a1, b1, t0), fp(f, a1, b1, t1), fp(f, a1, b0, t1), fp(f, a1, b0, t0), PALE, -(f["A"] as Vector3))
	_sbox(f, a0 - 0.4, a1 + 0.4, b0 - 0.5, b0, -g_, 0.0, "concrete", -1)
	_sbox(f, a0 - 0.4, a1 + 0.4, b1, b1 + 0.5, -g_, 0.0, "concrete", -1)
	_sbox(f, a0 - 0.5, a0, b0 - 0.5, b1 + 0.5, -g_, 0.0, "concrete", -1)
	_sbox(f, a1, a1 + 0.5, b0 - 0.5, b1 + 0.5, -g_, 0.0, "concrete", -1)
	var m := maxi(1, roundi((a1 - a0) / 1.55))
	var t := -g_ + 0.45
	det.day = Vector2(0.8, 0)
	for q in m + 1:
		var a := lerpf(a0, a1, float(q) / m)
		fbox(det, f, a - 0.05, a + 0.05, b0, b1, t - 0.08, t + 0.08, STEEL, 3)
		if q < m:
			var c := lerpf(a0, a1, (q + 0.5) / m)
			var hw := (a1 - a0) / m * 0.5 - 0.05
			var gs := glass.i.size()
			fq(glass, f, c - hw, c + hw, b0, b1, t, 1.0, Color.WHITE)
			panes.append({"c": fp(f, c, (b0 + b1) * 0.5, t), "size": (f["A"] as Vector3).abs() * hw * 2.0 + Vector3(0, b1 - b0, 0) + (f["N"] as Vector3).abs() * 0.05, "range": [gs, glass.i.size() - gs], "n": f["N"], "broken": false, "panel": -1, "owner": -1})
	det.day = Vector2(1, 0)


# ================================================================ lamps, pipes, arrows
func _lamp_box(p: Vector3, along: Vector3) -> void:
	var bs := Basis(Vector3.UP.cross(along).normalized(), Vector3.UP, along)
	inn.obox(Transform3D(bs, p), Vector3(0.20, 0.09, 0.95), STEEL, 0)
	var c: Color = lamp_colour(str(row.get("light", "white")))
	inn.obox(Transform3D(bs, p - Vector3(0, 0.055, 0)), Vector3(0.13, 0.05, 0.85), Color(c.r * 0.95, c.g * 0.95, c.b * 0.95, Kit.GLOW / 255.0), 2)


func _lamps_and_pipes() -> void:
	var c: Color = lamp_colour(str(row.get("light", "white")))
	var real: Array = row.get("real", [])
	var ew := arch == "ew" or (arch == "" and w >= d)
	for k in (row.get("lamps", []) as Array).size():
		var e: Array = row["lamps"][k]
		var h: float = e[2] if e.size() > 2 else (_arch_h(e[1] if arch == "ew" else e[0], d if arch == "ew" else w) if arch else top)
		var p := P(e[0], e[1], h - 0.16)
		if (e.size() > 2 or not arch) and not row.get("shaft", false):                               # hung on two wires
			for s: float in [-0.35, 0.35]:
				var q := p + (Vector3(s, 0, 0) if ew else Vector3(0, 0, s))
				inn.tube(q, Vector3(q.x, z0 + top, q.z), 0.008, 0.008, 3, STEEL, false, false)
		_lamp_box(p, Vector3(1, 0, 0) if ew else Vector3(0, 0, 1))
		if real.is_empty() or k in real or float(k) in real:
			lamps_real.append([p - Vector3(0, 0.3, 0), 0.62 * float(row.get("power", 0.85)), float(row.get("reach", 6.0)), c])
	for e: Array in row.get("red", []):                             # alarm lamps in cages on the wall: [side, where]
		var f := _frame(str(e[0]))
		var p := fp(f, e[1], 2.12, 0.02)
		var into := -(f["N"] as Vector3)
		inn.tube(p, p + into * 0.05, 0.10, 0.10, 12, STEEL, false, true)
		inn.dome(p + into * 0.11, Vector3(0.075, 0.085, 0.075), 10, 5, Kit.C(Kit.GLOW, 1.0, 0.10, 0.045), -PI * 0.5)
		for q in 4:
			var a := q * TAU / 4.0 + PI * 0.25
			var o_ := (f["A"] as Vector3) * cos(a) * 0.09 + Vector3.UP * sin(a) * 0.09
			inn.tube(p + o_ + into * 0.04, p + o_ * 0.4 + into * 0.21, 0.007, 0.007, 4, STEEL, false, false)
		lamps_real.append([p + into * 0.55, 1.5, 5.2, LIGHTS["red"]])
	if row.get("pipes", true) and not row.get("shaft", false):
		var side: String = str(row.get("pipe_side", "N" if ew else "W"))
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		var h := minf(spring - 0.28, 2.75)
		var free: bool = ways.all(func(e: Dictionary) -> bool: return e["side"] != side or float(e["b1"]) < h - 0.34)
		if free:
			for q in 3:
				var r: float = [0.085, 0.055, 0.04][q]
				var hh: float = h - [0.0, 0.17, 0.29][q]
				inn.tube(fp(f, 0.0, hh, r + 0.03), fp(f, ln, hh, r + 0.03), r, r, 8, PIPE[q % 3], false, false)
			var n := maxi(2, roundi(ln / 2.2))
			for q in n:
				var a := ln * (q + 0.5) / n
				fbox(inn, f, a - 0.03, a + 0.03, h - 0.38, h + 0.13, 0.0, 0.05, STEEL)
	for e: Array in row.get("arrows", []):                          # [side, where, "left" / "right" / "up"]
		_arrow(e)


## A yellow arrow on a black plate: everybody understands it.
func _arrow(e: Array) -> void:
	var f := _frame(str(e[0]))
	var c := fp(f, e[1], 1.95, 0.05)
	var N := -(f["N"] as Vector3)
	var right := Vector3.UP.cross(N)
	var turn: float = {"left": PI, "right": 0.0, "up": PI * 0.5}[str(e[2])]
	var bs := Basis(right, Vector3.UP, N) * Basis(Vector3(0, 0, 1), turn)
	inn.obox(Transform3D(bs, c), Vector3(0.92, 0.46, 0.03), Kit.C(Kit.PLAIN, 0.03, 0.03, 0.035), 0)
	var y := Kit.C(Kit.GLOW, 0.36, 0.24, 0.015)
	inn.obox(Transform3D(bs, c + bs * Vector3(-0.13, 0, 0.018)), Vector3(0.40, 0.11, 0.008), y, 0)
	inn.tri(c + bs * Vector3(0.05, 0.17, 0.023), c + bs * Vector3(0.37, 0.0, 0.023), c + bs * Vector3(0.05, -0.17, 0.023), N, y)


# ================================================================ the stairs up to the plateau
## A square shaft: in at the bottom on the south side, three flights, out at the top on the north side into the open.
func _shaft() -> void:
	var hs := [0.0, 3.0, 6.0, 9.0]
	var land := 1.75                                               # a landing at each end
	var hall_ := d * 0.5 - 0.06                                    # half the shaft: one flight wide
	for side: String in ["S", "N", "W", "E"]:                      # the walls, with their openings
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		var mine := ways.filter(func(e: Dictionary) -> bool: return e["side"] == side)
		if side == str(row["exit"][0]):
			mine.append({"side": side, "at": row["exit"][1], "w": 1.5, "b0": 9.0, "b1": 11.3})
		var al := _steps_between(0.0, ln, 1.5)
		var hl := _steps_between(0.0, top, 1.45)
		for e: Dictionary in mine:
			al.append_array([float(e["at"]) - float(e["w"]) * 0.5, float(e["at"]) + float(e["w"]) * 0.5])
			hl.append_array([float(e["b0"]), float(e["b1"])])
		al.sort()
		hl.sort()
		var aa := Ground._lines(al, 0.0, ln)
		var hh := Ground._lines(hl, 0.0, top)
		for i in aa.size() - 1:
			for j in hh.size() - 1:
				var a := (aa[i] + aa[i + 1]) * 0.5
				var h := (hh[j] + hh[j + 1]) * 0.5
				if mine.any(func(e: Dictionary) -> bool: return absf(a - float(e["at"])) < float(e["w"]) * 0.5 and h > float(e["b0"]) and h < float(e["b1"])):
					continue
				inn.face(fp(f, aa[i], hh[j + 1], 0), fp(f, aa[i + 1], hh[j + 1], 0), fp(f, aa[i + 1], hh[j], 0), fp(f, aa[i], hh[j], 0), CONCRETE, -(f["N"] as Vector3))
		var a0 := -0.3
		mine.sort_custom(func(x_: Dictionary, y_: Dictionary) -> bool: return float(x_["at"]) < float(y_["at"]))
		for e: Dictionary in mine:
			var e0 := float(e["at"]) - float(e["w"]) * 0.5
			var e1 := float(e["at"]) + float(e["w"]) * 0.5
			_sbox(f, a0, e0, -0.3, top, -0.3, 0.0, "stone", -1)
			_sbox(f, e0, e1, e["b1"], top, -0.3, 0.0, "stone", -1)
			_sbox(f, e0, e1, -0.3, e["b0"], -0.3, 0.0, "stone", -1)
			a0 = e1
		_sbox(f, a0, ln + 0.3, -0.3, top, -0.3, 0.0, "stone", -1)
	inn.face(P(0, d, 0), P(w, d, 0), P(w, 0, 0), P(0, 0, 0), FLOOR, Vector3.UP)
	inn.face(P(0, d, top), P(w, d, top), P(w, 0, top), P(0, 0, top), CONCRETE, Vector3.DOWN)
	sol.box(o.x - 0.3, z0 - 0.5, o.z - d - 0.3, o.x + w + 0.3, z0, o.z + 0.3, "concrete")
	sol.box(o.x - 0.3, z0 + top, o.z - d - 0.3, o.x + w + 0.3, z0 + top + 0.3, o.z + 0.3, "concrete")
	# flights: north half going west, south half going east, north half going west again
	for k in 3:
		var north := k != 1
		var v0 := d - hall_ if north else 0.0
		var v1 := d if north else hall_
		var u_lo := w - land if north else land                      # where it starts, where it ends
		var u_hi := land if north else w - land
		var h0: float = hs[k]
		var h1: float = hs[k + 1]
		var a := P(u_hi, v1, h1)
		var b := P(u_hi, v0, h1)
		var c := P(u_lo, v0, h0)
		var e := P(u_lo, v1, h0)
		Ground.draw_steps(inn, a, b, c, e, FLOOR, 0.18, NOSE)
		var dn := Vector3(0, -0.24, 0)
		var mid := P(w * 0.5, d * 0.5, (h0 + h1) * 0.5)
		if k > 0:
			inn.face(a + dn, b + dn, c + dn, e + dn, CONCRETE, Vector3.DOWN)
		for s: Array in [[b, c], [a, e]]:
			inn.face(s[0], s[1], s[1] + dn * 1.2, s[0] + dn * 1.2, CONCRETE, Vector3(0, 0, mid.z - (s[0] as Vector3).z))
		if k == 0:
			sol.hull(PackedVector3Array([a, b, c, e, Vector3(a.x, z0, a.z), Vector3(b.x, z0, b.z)]), "concrete")
			inn.face(b, c, c, Vector3(b.x, z0, b.z), CONCRETE, Vector3(0, 0, 1))
			inn.face(a, b, Vector3(b.x, z0, b.z), Vector3(a.x, z0, a.z), CONCRETE, Vector3(-1, 0, 0))
		else:
			sol.hull(PackedVector3Array([a, b, c, e, a + dn, b + dn, c + dn, e + dn]), "concrete")
		# the landing at its top: the whole width of the shaft, except at the very top
		var l0 := 0.0 if north else w - land
		var l1 := land if north else w
		var lv0 := 0.0
		inn.face(P(l0, d, h1), P(l1, d, h1), P(l1, lv0, h1), P(l0, lv0, h1), FLOOR, Vector3.UP)
		inn.face(P(l0, d, h1 - 0.22), P(l1, d, h1 - 0.22), P(l1, lv0, h1 - 0.22), P(l0, lv0, h1 - 0.22), CONCRETE, Vector3.DOWN)
		var edge := l1 if north else l0
		inn.face(P(edge, d, h1), P(edge, lv0, h1), P(edge, lv0, h1 - 0.22), P(edge, d, h1 - 0.22), NOSE, Vector3(1.0 if north else -1.0, 0, 0))
		sol.box(o.x + l0, z0 + h1 - 0.22, o.z - d, o.x + l1, z0 + h1, o.z - lv0, "concrete")
		# a handrail on the side of the well
		var y0 := Vector3(0, 0.95, 0)
		var rail := (d - hall_ + 0.04) if north else hall_ - 0.04
		inn.tube(P(u_lo, rail, h0) + y0, P(u_hi, rail, h1) + y0, 0.028, 0.028, 6, YELLOW, true, true)
		for q in 4:
			var t := (q + 0.5) / 4.0
			var p := P(lerpf(u_lo, u_hi, t), rail, lerpf(h0, h1, t))
			inn.tube(p, p + y0, 0.018, 0.018, 5, YELLOW, false, false)
	# at the top nobody falls down the south flight's hole
	var g0 := P(land - 0.05, 0.0, 9.0)
	var g1 := P(land - 0.05, hall_ + 0.10, 9.0)
	for h: float in [0.5, 0.98]:
		inn.tube(g0 + Vector3(0, h, 0), g1 + Vector3(0, h, 0), 0.028, 0.028, 6, YELLOW, true, true)
	sol.box(g0.x - 0.05, g0.y, g1.z, g0.x + 0.05, g0.y + 1.0, g0.z, "metal")
	_hut()


## What you see of the shaft up on the plateau: a concrete box with a door, half drifted over.
func _hut() -> void:
	var at_ := float(row["exit"][1])
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		var parts := [[-0.3, ln + 0.3, 7.0, top + 0.3]]
		if side == str(row["exit"][0]):
			parts = [[-0.3, at_ - 0.75, 7.0, top + 0.3], [at_ + 0.75, ln + 0.3, 7.0, top + 0.3], [at_ - 0.75, at_ + 0.75, 11.3, top + 0.3], [at_ - 0.75, at_ + 0.75, 7.0, 9.0]]
			shell.day = Snow.CLEAR
			shell.face(fp(f, at_ - 0.75, 9.0, 0.0), fp(f, at_ + 0.75, 9.0, 0.0), fp(f, at_ + 0.75, 9.0, -0.3), fp(f, at_ - 0.75, 9.0, -0.3), FLOOR, Vector3.UP)
			for a: float in [at_ - 0.75, at_ + 0.75]:
				shell.face(fp(f, a, 11.3, 0.0), fp(f, a, 11.3, -0.3), fp(f, a, 9.0, -0.3), fp(f, a, 9.0, 0.0), CONCRETE, (f["A"] as Vector3) * (at_ - a))
			shell.face(fp(f, at_ - 0.75, 11.3, 0.0), fp(f, at_ + 0.75, 11.3, 0.0), fp(f, at_ + 0.75, 11.3, -0.3), fp(f, at_ - 0.75, 11.3, -0.3), CONCRETE, Vector3.DOWN)
			shell.day = Vector2(1, 0)
			for q in 2:
				fbox(det, f, at_ - 0.95 + q * 1.7, at_ - 0.75 + q * 1.7, 9.0, 11.5, -0.40, -0.28, YELLOW, 1)
			fbox(det, f, at_ - 0.95, at_ + 0.95, 11.3, 11.5, -0.40, -0.28, YELLOW)
			fbox(det, f, at_ + 0.98, at_ + 2.40, 9.05, 11.2, -0.42, -0.34, Kit.C(Kit.METAL, 0.20, 0.28, 0.27))
			var lp := fp(f, at_ + 1.3, 11.65, -0.36)
			det.box(lp.x - 0.12, lp.y - 0.06, lp.z - 0.10, lp.x + 0.12, lp.y + 0.06, lp.z + 0.10, Kit.C(Kit.GLOW, 1.0, 0.18, 0.08))
			_sbox(f, at_ - 0.75, at_ + 0.75, 8.5, 9.0, -0.35, 0.05, "concrete", -1)
		for e: Array in parts:
			fq(shell, f, e[0], e[1], e[2], e[3], -0.3, 1.0, CONCRETE)
	var rows := []
	for i in 9:
		var line := PackedVector3Array()
		for j in 7:
			var u := lerpf(-0.42, w + 0.42, i / 8.0)
			var v := lerpf(-0.42, d + 0.42, j / 6.0)
			var rim := i == 0 or j == 0 or i == 8 or j == 6
			line.append(P(u, v, top + 0.3 + (0.06 if rim else 0.36 + vis.randf() * 0.10)))
		rows.append(line)
	Snow.skin(shell, rows, Snow.WHITE, Vector3.UP)
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		fbox(shell, f, -0.42, ln + 0.42, top + 0.16, top + 0.37, -0.42, -0.3, Snow.WHITE)
		Snow.icicles(det, fp(f, -0.4, top + 0.16, -0.40), fp(f, ln + 0.4, top + 0.16, -0.40), vis, 0.7)
	sol.box(o.x - 0.42, z0 + top + 0.1, o.z - d - 0.42, o.x + w + 0.42, z0 + top + 0.6, o.z + 0.42, "snow")


# ================================================================ what stands in the rooms
func _furnish(r: Dictionary) -> void:
	for role: String in row.get("roles", []):
		if role in Rooms.SETS:
			cfg["roles"] = [[role]]
			Rooms.furnish(self, 0, r)
		match role:
			"screens": _screens(r)
			"guard": _some_of(r, ["desk", "locker", "bench", "files", "locker", "cot"])
			"mess": _some_of(r, ["stove", "table", "table", "table", "table", "table", "cabinet", "rack", "barrels", "bench"])
			"servers": _servers(r)
	r["role"] = str((row.get("roles", ["none"]) as Array)[0])


func _some_of(r: Dictionary, list: Array) -> void:
	for e: String in list:
		var s: Array = Rooms.SIZE[e]
		if place(r, s[0], s[1], s[2]):
			Rooms._draw(self, e, r)


## Things put down at a certain place: [kind, u, v, quarter turns].
func _stuff(e: Array) -> void:
	var kind := str(e[0])
	var u := float(e[1])
	var v := float(e[2])
	var rot := int(e[3]) if e.size() > 3 else 0
	if kind == "generator":
		_generator(u, v, rot)
		return
	var s: Array = {"crates": [1.5, 1.05], "bigcrates": [2.5, 1.35], "tank": [2.4, 2.4], "cart": [1.1, 2.3], "drumrow": [1.4, 0.75], "sandbags": [2.6, 0.62]}.get(kind, Rooms.SIZE.get(kind, [1.5, 1.0]))
	var a: float = s[0]
	var b: float = s[1]
	items[0].append([Rect2(u, v, a if rot % 2 == 0 else b, b if rot % 2 == 0 else a), rot, true])
	cur_floor = 0
	it_rect = items[0][-1][0]
	it_rot = rot
	it_h = 0.0
	match kind:
		"bigcrates":
			Rooms._crate(self, 0.03, 0.03, 0.0, 1.2, Rooms.PINE)
			Rooms._crate(self, 1.27, 0.08, 0.0, 1.15, Kit.C(Kit.WOOD, 0.27, 0.30, 0.17))
			Rooms._crate(self, 0.5, 0.1, 1.2, 0.95, Rooms.OAK)
			isol(0, 0, 2.45, 1.28, 1.2, "wood", true)
			isol(0.5, 0.1, 1.45, 1.05, 2.15)
		"cart":
			Rooms.cart(inn, Transform3D(Basis(Vector3.UP, rot * PI * 0.5), Rooms._at(self, 0.55, 1.15, 0.0)), 1)
			isol(0.1, 0.2, 1.0, 1.9, 0.95, "wood", true)
		"tank":
			var c := Rooms._at(self, 1.2, 1.2, 0.0)
			inn.tube(c, c + Vector3(0, 0.25, 0), 1.18, 1.18, 20, CONCRETE, false, true)
			inn.tube(c + Vector3(0, 0.25, 0), c + Vector3(0, 3.0, 0), 1.05, 1.05, 22, Kit.C(Kit.METAL, 0.50, 0.42, 0.20), false, true)
			for q in 4:
				inn.tube(c + Vector3(0, 0.6 + q * 0.66, 0), c + Vector3(0, 0.66 + q * 0.66, 0), 1.08, 1.08, 20, STEEL, false, false)
			inn.tube(c + Vector3(0, 3.0, 0), c + Vector3(0, top - 0.02, 0), 0.10, 0.10, 8, PIPE[0], false, false)
			isol(0.2, 0.2, 2.2, 2.2, 3.0, "metal", true)
		"sandbags":
			var c := Rooms._at(self, 1.3, 0.31, 0.0)
			Rooms.sandbags(inn, Transform3D(Basis(Vector3.UP, 0.0 if rot % 2 == 0 else PI * 0.5), c), 2.6, vis)
			isol(0, 0, 2.6, 0.62, 1.05, "sand", true)
		_:
			Rooms._draw(self, kind, rooms[0][0])


## A diesel generator as big as a lorry: engine, radiator with a fan, alternator, an exhaust up to the roof, a red-hot label.
func _generator(u: float, v: float, rot: int) -> void:
	var ln := 5.6
	var wd := 2.3
	items[0].append([Rect2(u, v, ln if rot % 2 == 0 else wd, wd if rot % 2 == 0 else ln), rot, false])
	cur_floor = 0
	it_rect = items[0][-1][0]
	it_rot = rot
	it_h = 0.0
	var green := Kit.C(Kit.METAL, 0.10, 0.27, 0.21)
	var dark := Kit.C(Kit.METAL, 0.10, 0.105, 0.11)
	var pale := Kit.C(Kit.METAL, 0.45, 0.46, 0.44)
	ib(-0.25, -0.2, 0.0, ln + 0.25, wd + 0.2, 0.20, Kit.C(Kit.CONCRETE, 0.44, 0.44, 0.43))
	for q in 2:                                                    # a yellow line round it
		ib(-0.7, -0.62 + q * (wd + 1.16), 0.0, ln + 0.7, -0.52 + q * (wd + 1.16), 0.006, Kit.C(Kit.PLAIN, 0.66, 0.48, 0.06))
		ib(-0.7 + q * (ln + 1.3), -0.62, 0.0, -0.6 + q * (ln + 1.3), wd + 0.64, 0.006, Kit.C(Kit.PLAIN, 0.66, 0.48, 0.06))
	ib(0.0, 0.25, 0.20, ln, 0.45, 0.48, dark)                      # the bed it stands on
	ib(0.0, wd - 0.45, 0.20, ln, wd - 0.25, 0.48, dark)
	ib(0.10, 0.15, 0.48, 0.62, wd - 0.15, 2.35, green)             # radiator and fan
	ib(0.05, 0.25, 0.60, 0.10, wd - 0.25, 2.22, dark)
	for q in 11:
		ib(0.02, 0.28 + q * 0.165, 0.62, 0.05, 0.33 + q * 0.165, 2.20, pale)
	ib(0.72, 0.42, 0.48, 3.15, wd - 0.42, 1.55, green)             # the engine: block, two banks of heads, pipes
	ib(0.80, 0.30, 1.35, 3.05, 0.88, 1.78, dark)
	ib(0.80, wd - 0.88, 1.35, 3.05, wd - 0.30, 1.78, dark)
	for q in 6:
		ib(0.88 + q * 0.37, 0.26, 1.78, 1.12 + q * 0.37, 0.84, 1.88, Kit.C(Kit.METAL, 0.55, 0.54, 0.50))
		ib(0.88 + q * 0.37, wd - 0.84, 1.78, 1.12 + q * 0.37, wd - 0.26, 1.88, Kit.C(Kit.METAL, 0.55, 0.54, 0.50))
	var a := Rooms._at(self, 0.95, wd * 0.5, 1.98)
	var b := Rooms._at(self, 3.0, wd * 0.5, 1.98)
	inn.tube(a, b, 0.17, 0.17, 12, Kit.C(Kit.METAL, 0.42, 0.24, 0.14), true, true)
	inn.tube(b, b + Vector3(0, 0.9, 0), 0.15, 0.15, 12, Kit.C(Kit.METAL, 0.42, 0.24, 0.14), true, true)
	inn.tube(b + Vector3(0, 0.75, 0), Vector3(b.x, z0 + top, b.z), 0.24, 0.24, 14, pale, true, false)
	ic(2.0, 0.12, 0.62, 1.12, 0.12, 0.12, 10, Kit.C(Kit.METAL, 0.60, 0.46, 0.10))
	ic(2.35, 0.12, 0.62, 1.12, 0.12, 0.12, 10, Kit.C(Kit.METAL, 0.60, 0.46, 0.10))
	var c := Rooms._at(self, 3.15, wd * 0.5, 1.10)                 # the alternator: a ribbed drum
	var e := Rooms._at(self, 4.75, wd * 0.5, 1.10)
	inn.tube(c, e, 0.70, 0.70, 22, pale, true, true)
	for q in 7:
		inn.tube(c.lerp(e, 0.08 + q * 0.13), c.lerp(e, 0.12 + q * 0.13), 0.745, 0.745, 22, dark, true, true)
	ib(4.80, 0.35, 0.48, ln, wd - 0.35, 2.05, Kit.C(Kit.METAL, 0.24, 0.28, 0.29))      # its switchboard, with lights that are on
	for s in 2:
		var bb := 0.345 if s == 0 else wd - 0.355
		ib(4.90, bb, 1.10, 5.48, bb + 0.01, 1.85, Kit.C(Kit.PLAIN, 0.05, 0.055, 0.06))
		for q in 6:
			ib(4.96 + (q % 3) * 0.18, bb - (0.012 if s == 0 else -0.012), 1.55 - (q / 3) * 0.18, 5.05 + (q % 3) * 0.18, bb + 0.02, 1.64 - (q / 3) * 0.18, Kit.C(Kit.GLOW, 0.10, 0.75, 0.25) if q % 4 else Kit.C(Kit.GLOW, 0.95, 0.12, 0.05))
		ib(5.05, bb - (0.05 if s == 0 else -0.05), 1.12, 5.33, bb + 0.05, 1.26, Kit.C(Kit.METAL, 0.62, 0.07, 0.05), 0)
	isol(-0.25, -0.2, ln + 0.25, wd + 0.2, 1.9, "metal", true)      # (nobody climbs onto its foot: all of it is in the way)


## The north or east wall full of screens, and desks in front of it.
func _screens(r: Dictionary) -> void:
	var f := _frame("E")
	var ln := d
	fbox(inn, f, 0.9, ln - 0.9, 0.55, 2.85, 0.0, 0.22, Kit.C(Kit.METAL, 0.10, 0.11, 0.12))
	_sbox(f, 0.9, ln - 0.9, 0.0, 2.85, 0.0, 0.25, "metal", -1)
	items[0].append([Rect2(w - 1.35, 0.8, 1.35, d - 1.6), 3, false])
	var n := 5
	for i in n:
		for j in 2:
			var a0 := lerpf(1.0, ln - 1.0, float(i) / n) + 0.06
			var a1 := lerpf(1.0, ln - 1.0, float(i + 1) / n) - 0.06
			var h0 := 0.72 + j * 1.05
			var c: Color = [Kit.C(Kit.GLOW, 0.05, 0.22, 0.15), Kit.C(Kit.GLOW, 0.04, 0.13, 0.25), Kit.C(Kit.GLOW, 0.20, 0.13, 0.03), Kit.C(Kit.GLOW, 0.06, 0.20, 0.22)][(i * 3 + j * 2) % 4]
			fbox(inn, f, a0, a1, h0, h0 + 0.93, 0.22, 0.235, c)
			var bright := Color(c.r * 3.4, c.g * 3.4, c.b * 3.4, c.a)
			match (i + j * 2) % 4:
				0:                                                 # a radar picture: rings and a line
					for q in 3:
						var m := fp(f, (a0 + a1) * 0.5, h0 + 0.46, 0.237)
						for s in 26:
							var g0 := s * TAU / 26.0
							var rr := 0.14 + q * 0.13
							var p := m + (f["A"] as Vector3) * cos(g0) * rr + Vector3(0, sin(g0) * rr, 0)
							inn.box(p.x - 0.012, p.y - 0.012, p.z - 0.012, p.x + 0.012, p.y + 0.012, p.z + 0.012, bright)
				1:                                                 # bars
					for q in 9:
						var x_ := lerpf(a0 + 0.12, a1 - 0.12, q / 8.0)
						fbox(inn, f, x_ - 0.03, x_ + 0.03, h0 + 0.12, h0 + 0.2 + 0.5 * absf(sin(q * 1.7 + i)), 0.235, 0.24, bright)
				2:                                                 # lines of writing nobody reads
					for q in 8:
						fbox(inn, f, a0 + 0.1, lerpf(a0 + 0.3, a1 - 0.1, absf(sin(q * 2.1 + i * 1.3))), h0 + 0.12 + q * 0.09, h0 + 0.15 + q * 0.09, 0.235, 0.24, bright)
				_:                                                 # the mountain from the side
					for q in 14:
						var x_ := lerpf(a0 + 0.08, a1 - 0.08, q / 13.0)
						fbox(inn, f, x_ - 0.04, x_ + 0.04, h0 + 0.1, h0 + 0.2 + 0.5 * exp(-pow((q - 8.0) / 4.0, 2.0)) + 0.05 * sin(q * 2.0), 0.235, 0.24, bright)
	lamps_real.append([fp(f, ln * 0.5, 1.8, 1.4), 0.7, 6.0, Color(0.45, 0.85, 0.95)])
	for q in 6:                                                    # two rows of desks that look at the wall
		if place_at(0, w - (4.9 if q < 3 else 7.9), 1.15 + (q % 3) * 2.55, 1.9, 1.1, 1, 0.3):
			Rooms._chair(self, 0.95, -0.42, 0)
			ib(0.0, 0.0, 0.70, 1.9, 0.95, 0.76, STEEL, 0)
			ib(0.0, 0.05, 0.0, 0.08, 0.9, 0.70, STEEL)
			ib(1.82, 0.05, 0.0, 1.9, 0.9, 0.70, STEEL)
			ib(0.0, 0.80, 0.10, 1.9, 0.86, 0.70, Kit.C(Kit.METAL, 0.16, 0.19, 0.20))
			for s in 2:
				ib(0.16 + s * 0.85, 0.52, 0.80, 0.86 + s * 0.85, 0.58, 1.22, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.055), 0)
				ib(0.20 + s * 0.85, 0.505, 0.84, 0.82 + s * 0.85, 0.52, 1.18, Kit.C(Kit.GLOW, 0.05, 0.17, 0.24), 0)
				ib(0.24 + s * 0.85, 0.12, 0.76, 0.78 + s * 0.85, 0.32, 0.785, Kit.C(Kit.PLAIN, 0.10, 0.10, 0.11))
			isol(0.0, 0.0, 1.9, 0.95, 0.78, "metal", true)
	_some_of(r, ["files", "locker", "files", "radio"])


func _servers(r: Dictionary) -> void:
	for q in 5:
		if place(r, 1.3, 0.75, "wall", true):
			for s in 2:
				ib(0.02 + s * 0.64, 0.0, 0.0, 0.63 + s * 0.64, 0.72, 2.0, Kit.C(Kit.METAL, 0.09, 0.10, 0.11))
				for e in 9:
					ib(0.08 + s * 0.64, 0.72, 0.16 + e * 0.2, 0.57 + s * 0.64, 0.73, 0.30 + e * 0.2, Kit.C(Kit.PLAIN, 0.035, 0.04, 0.045))
					var c: Color = [Kit.C(Kit.GLOW, 0.05, 0.65, 0.25), Kit.C(Kit.GLOW, 0.05, 0.30, 0.80), Kit.C(Kit.GLOW, 0.85, 0.35, 0.05)][rng.randi() % 3]
					for l in 1 + rng.randi() % 3:
						ib(0.12 + s * 0.64 + l * 0.05, 0.73, 0.21 + e * 0.2, 0.14 + s * 0.64 + l * 0.05, 0.735, 0.23 + e * 0.2, c)
			isol(0.0, 0.0, 1.3, 0.74, 2.0, "metal", true)
	_some_of(r, ["radio", "desk", "files", "crates"])
