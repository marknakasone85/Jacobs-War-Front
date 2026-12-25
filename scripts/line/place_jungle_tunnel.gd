extends "res://scripts/line/place_avalanche_room.gd"
## The tunnels of level 7: rooms and passages dug out of red earth, held up by round timber, a plank floor to walk on, lamps on a
## cable, roots through the ceiling. To the rest of the game they're houses with one floor (place_avalanche_room.gd has how a
## plan row works); here they're drawn. A row of the plan's "tunnels" / "rooms":
##   {"name", "rect", "z", "h", "roles", "lamps", "light": "warm", "stuff"}       roles of its own: pantry pump digging guardroom
## "doors": [[room, room, where, width, height], ...]; ["cellar:<house>", room, where, width, height, "", metres, height of the
## cellar's floor] = the way up to a house's cellar.

const JLook := preload("res://scripts/line/place_jungle_look.gd")
const WALL := Color(0.44, 0.405, 0.365, 50 / 255.0)
const WALL2 := Color(0.40, 0.37, 0.335, 50 / 255.0)
const TREAD := Color(0.35, 0.325, 0.295, 50 / 255.0)
const GLIM := Color(1.0, 0.90, 0.77)
const LOG := Color(0.50, 0.38, 0.25, 2 / 255.0)
const PLANK := Color(0.47, 0.36, 0.24, 22 / 255.0)
const CABLE := Color(0.07, 0.07, 0.07, 16 / 255.0)


func _shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


func make() -> void:
	super.make()
	for m: Kit.Geo in [inn]:                                       # the mountain's colours become earth and wood
		for k in m.c.size():
			var c := m.c[k]
			if c == ROCK or c == CONCRETE:
				m.c[k] = WALL
			elif c == FLOOR:
				m.c[k] = TREAD


func _space() -> void:
	super._space()
	inn.lit = lamps
	# timber along the walls: posts and beams, boards behind them here and there
	var ew := w >= d
	var ln := w if ew else d
	var wide := d if ew else w
	var n := maxi(2, roundi(ln / 2.6))
	for q in n + 1:
		var a := lerpf(0.16, ln - 0.16, float(q) / n)
		var ends := []
		for s: float in [0.10, wide - 0.10]:
			var p := P(a, s, 0.0) if ew else P(s, a, 0.0)
			var side: String = ("S" if s < 1.0 else "N") if ew else ("W" if s < 1.0 else "E")
			var free: bool = ways.all(func(e: Dictionary) -> bool: return e["side"] != side or absf(float(e["at"]) - a) > float(e["w"]) * 0.5 + 0.12)
			if free:
				inn.tube(p - Vector3(0, 0.1, 0), p + Vector3(0, top + 0.02, 0), 0.095, 0.085, 7, _shade(LOG, vis.randf_range(0.85, 1.1)), false, false)
			ends.append(p + Vector3(0, top - 0.09, 0))
		inn.tube(ends[0], ends[1], 0.11, 0.11, 7, _shade(LOG, vis.randf_range(0.8, 1.0)), true, true)
	for q in 4:                                                    # planks over the beams
		var s := lerpf(0.4, wide - 0.4, (q + 0.5) / 4.0)
		if ew:
			_ibox(0.1, s - 0.13, top + 0.02, w - 0.1, s + 0.13, top + 0.05, _shade(PLANK, vis.randf_range(0.75, 1.0)), 0)
		else:
			_ibox(s - 0.13, 0.1, top + 0.02, s + 0.13, d - 0.1, top + 0.05, _shade(PLANK, vis.randf_range(0.75, 1.0)), 0)
	for e: Dictionary in ways:                                      # duckboards from door to door
		var c := _inner(e["side"], e["at"], 0.0)
		var m := Vector2(w * 0.5, d * 0.5)
		var to := Vector2(c.x, m.y) if str(e["side"]) in ["S", "N"] else Vector2(m.x, c.y)
		_duckboards(P(c.x, c.y, 0.0), P(to.x, to.y, 0.0))
	_roots_down(P(w * 0.5, d * 0.5, top), Vector2(w * 0.42, d * 0.42), int(w * d * 0.35))


## Two boards and slats across, too low to trip over.
func _duckboards(a: Vector3, b: Vector3) -> void:
	var ln := a.distance_to(b)
	if ln < 0.6:
		return
	var f := (b - a).normalized()
	var bs := Basis(Vector3.UP.cross(f).normalized(), f.cross(Vector3.UP.cross(f)).normalized(), f)
	var n := roundi(ln / 0.30)
	for q in n:
		var p := a.lerp(b, (q + 0.5) / n) + bs.y * 0.035
		inn.obox(Transform3D(bs * Basis(Vector3.UP, vis.randf_range(-0.05, 0.05)), p), Vector3(0.95, 0.03, 0.22), _shade(PLANK, vis.randf_range(0.72, 1.12)), 1)


func _roots_down(c: Vector3, half: Vector2, n: int) -> void:
	for q in n:
		var p := c + Vector3(vis.randf_range(-half.x, half.x), 0.12, vis.randf_range(-half.y, half.y))
		var ln := vis.randf_range(0.18, 0.55)
		var m := p - Vector3(vis.randf_range(-0.1, 0.1), ln * 0.5, vis.randf_range(-0.1, 0.1))
		inn.tube(p, m, 0.016, 0.010, 4, Kit.C(Kit.WOOD, 0.34, 0.24, 0.15), false, false)
		inn.tube(m, m - Vector3(vis.randf_range(-0.12, 0.12), ln * 0.5, vis.randf_range(-0.12, 0.12)), 0.010, 0.003, 4, Kit.C(Kit.WOOD, 0.34, 0.24, 0.15), false, false)


# ================================================================ passages
func _way(e: Dictionary) -> void:
	var c := _way_ends(e)
	var tall: float = float(e["b1"])
	var g_: float = e["gap"]
	var rise: float = float(e["z1"]) - z0
	var a: Vector3 = c[0]
	var b: Vector3 = c[1]
	var a2: Vector3 = c[3]
	var b2: Vector3 = c[2]
	var side := (b - a).normalized()
	var out := Vector3(a2.x - a.x, 0, a2.z - a.z).normalized()
	var wide := a.distance_to(b)
	var flat := 0.45 if absf(rise) > 0.1 else 0.0
	var floor_y := func(t: float) -> float:
		return z0 + rise * clampf((t * g_ - flat) / maxf(g_ - flat * 2.0, 0.01), 0.0, 1.0)
	# the earth: rings of nine points, uneven between the ends
	var n := maxi(2, roundi(g_ / 1.05))
	var last := []
	for q in n + 1:
		var t := float(q) / n
		var o := Vector3(a.x, floor_y.call(t), a.z) + out * g_ * t
		var free := minf(1.0, minf(t, 1.0 - t) * g_ / 0.9)
		var ring := []
		var rect := [[0.0, -0.1], [0.0, 0.8], [0.0, 1.65], [0.0, tall], [0.5, tall], [1.0, tall], [1.0, 1.65], [1.0, 0.8], [1.0, -0.1]]
		var round_ := [[0.0, -0.1], [-0.05, 0.8], [-0.03, 1.65], [0.12, tall + 0.10], [0.5, tall + 0.24], [0.88, tall + 0.10], [1.03, 1.65], [1.05, 0.8], [1.0, -0.1]]
		for k in 9:
			var s := lerpf(rect[k][0], round_[k][0], free)
			var h := lerpf(rect[k][1], round_[k][1], free)
			var p := o + side * s * wide + Vector3(0, h, 0)
			if k > 0 and k < 8:
				var away := (p - (o + side * wide * 0.5 + Vector3(0, 1.1, 0))).normalized()
				p += away * free * clampf(0.10 + noise.get_noise_3d(p.x * 1.3, p.y, p.z * 1.3) * 0.34, 0.0, 0.26)
			ring.append(p)
		if last:
			var mid := (o + (last[9] as Vector3)) * 0.5 + side * wide * 0.5 + Vector3(0, 1.1, 0)
			for k in 8:
				var m := ((last[k] as Vector3) + (ring[k + 1] as Vector3)) * 0.5
				inn.face(last[k], ring[k], ring[k + 1], last[k + 1], WALL if k in [0, 7] else WALL2, mid - m)
			if absf(rise) < 0.1:
				inn.face(last[0] + Vector3(0, 0.1, 0), ring[0] + Vector3(0, 0.1, 0), ring[8] + Vector3(0, 0.1, 0), last[8] + Vector3(0, 0.1, 0), TREAD, Vector3.UP)
		ring.append(o)
		last = ring
	# timber: a frame every two metres
	var nf := maxi(1, roundi(g_ / 2.1))
	for q in nf:
		var t := (q + 0.5) / nf
		var o := Vector3(a.x, floor_y.call(t), a.z) + out * g_ * t
		var col := _shade(LOG, vis.randf_range(0.82, 1.10))
		for s: float in [0.05, wide - 0.05]:
			inn.tube(o + side * s - Vector3(0, 0.15, 0), o + side * s + Vector3(0, tall + 0.02, 0), 0.095, 0.085, 7, col, false, false)
			var to := -1.0 if s > 1.0 else 1.0                     # a little brace in the corner
			inn.tube(o + side * (s + to * 0.02) + Vector3(0, tall - 0.42, 0), o + side * (s + to * 0.40) + Vector3(0, tall - 0.04, 0), 0.05, 0.05, 5, col, false, false)
		inn.tube(o + side * -0.12 + Vector3(0, tall + 0.04, 0), o + side * (wide + 0.12) + Vector3(0, tall + 0.04, 0), 0.11, 0.11, 7, col, true, true)
	for s: float in [0.75, 1.65]:                                   # boards over the frames
		var p0 := Vector3(a.x, floor_y.call(0.02), a.z) + side * s + Vector3(0, tall + 0.16, 0) + out * 0.1
		var p1 := Vector3(a.x, floor_y.call(0.98), a.z) + side * s + Vector3(0, tall + 0.16, 0) + out * (g_ - 0.1)
		var f := (p1 - p0).normalized()
		var up := f.cross(side)
		inn.obox(Transform3D(Basis(side, up if up.y > 0.0 else -up, f if up.y > 0.0 else -f), (p0 + p1) * 0.5), Vector3(0.24, 0.03, p0.distance_to(p1)), _shade(PLANK, 0.8), 0)
	# the floor
	var w0 := side * wide
	var f0 := a + out * flat
	var f1 := a2 - out * flat
	if absf(rise) > 0.1:
		for h: Array in [[a, f0], [f1, a2]]:
			inn.face(h[0], h[1], (h[1] as Vector3) + w0, (h[0] as Vector3) + w0, TREAD, Vector3.UP)
		if rise > 0.0:
			Ground.draw_steps(inn, f1, f1 + w0, f0 + w0, f0, PLANK, 0.18, _shade(PLANK, 1.25))
		else:
			Ground.draw_steps(inn, f0, f0 + w0, f1 + w0, f1, PLANK, 0.18, _shade(PLANK, 1.25))
		for s: float in [0.16, wide - 0.16]:
			inn.tube(f0 + side * s + Vector3(0, 0.95, 0), f1 + side * s + Vector3(0, 0.95, 0), 0.035, 0.035, 6, LOG)
	else:
		_duckboards(a + w0 * 0.5, a2 + w0 * 0.5)
		for q in 2:                                                # water stands beside the boards
			var t := vis.randf_range(0.2, 0.8)
			var p := a + out * g_ * t + side * (0.42 if q == 0 else wide - 0.42)
			_puddle(p, vis.randf_range(0.20, 0.26), vis.randf_range(0.5, 0.9), out)
	_roots_down(a.lerp(b2, 0.5) + Vector3(0, tall + 0.2, 0) if absf(rise) < 0.1 else a.lerp(b2, 0.3) + Vector3(0, tall + 0.2, 0), Vector2(absf(out.x) * g_ * 0.42 + absf(side.x) * 0.9, absf(out.z) * g_ * 0.42 + absf(side.z) * 0.9) if absf(rise) < 0.1 else Vector2(0.4, 0.4), int(g_ * 1.4))
	# what stops people and bullets
	var under := Vector3(0, -0.5, 0)
	var up_ := Vector3(0, tall, 0)
	for h: Array in [[a, f0], [f0, f1], [f1, a2]]:
		var p: Vector3 = h[0]
		var q: Vector3 = h[1]
		if p.distance_to(q) > 0.05:
			sol.hull(PackedVector3Array([p, q, p + w0, q + w0, p + under, q + under, p + w0 + under, q + w0 + under]), "wood" if absf(rise) > 0.1 else "gravel")
			sol.hull(PackedVector3Array([p + up_, q + up_, p + w0 + up_, q + w0 + up_, p + up_ - under, q + up_ - under, p + w0 + up_ - under, q + w0 + up_ - under]), "stone")
	for s: Array in [[a, a2, -1.0], [b, b2, 1.0]]:
		var th := side * 0.4 * float(s[2])
		var hi := Vector3(0, tall + maxf(rise, 0.0) + 0.3, 0)
		var lo := Vector3(0, minf(rise, 0.0) - 0.4, 0)
		var p: Vector3 = s[0]
		var q := Vector3((s[1] as Vector3).x, p.y, (s[1] as Vector3).z)
		sol.hull(PackedVector3Array([p + lo, q + lo, p + hi, q + hi, p + lo + th, q + lo + th, p + hi + th, q + hi + th]), "gravel")
	# lamps on a cable
	var nl := maxi(1, roundi(g_ / 5.5))
	var prev := Vector3.INF
	for k in nl:
		var t := (k + 0.5) / nl
		var p := Vector3(a.x, floor_y.call(t), a.z) + out * g_ * t + side * wide * 0.5 + Vector3(0, tall - 0.06, 0)
		_lamp_box(p, out)
		lamps_real.append([p - Vector3(0, 0.35, 0), 0.62, 5.6, GLIM])
		if prev != Vector3.INF:
			var m := (p + prev) * 0.5 - Vector3(0, 0.12, 0)
			inn.tube(prev, m, 0.012, 0.012, 4, CABLE, false, false)
			inn.tube(m, p, 0.012, 0.012, 4, CABLE, false, false)
		prev = p


## How far the baked lamplight of the passages reaches: they have lamps of their own.
func _plan_room() -> void:
	super._plan_room()
	lamps.base = float(row.get("dark", 0.34))
	lamps.fall = 0.12
	for e: Dictionary in ways:
		if not e["mine"]:
			continue
		var c := _way_ends(e)
		var g_: float = e["gap"]
		var nl := maxi(1, roundi(g_ / 5.5))
		for k in nl:
			var t := (k + 0.5) / nl
			lamps.at.append(((c[0] as Vector3) + (c[1] as Vector3)).lerp((c[2] as Vector3) + (c[3] as Vector3), t) * 0.5 + Vector3(0, 1.95, 0))
			lamps.pow_.append(0.85)


## A bulb in a wire cage under a tin hat.
func _lamp_box(p: Vector3, _along: Vector3) -> void:
	inn.tube(p + Vector3(0, 0.25, 0), p - Vector3(0, 0.02, 0), 0.012, 0.012, 4, CABLE, false, false)
	inn.tube(p - Vector3(0, 0.12, 0), p, 0.16, 0.05, 9, Kit.C(Kit.METAL, 0.16, 0.22, 0.18), false, true)
	inn.dome(p - Vector3(0, 0.17, 0), Vector3(0.065, 0.085, 0.065), 8, 5, Kit.C(Kit.GLOW, 1.0, 0.70, 0.36), -PI * 0.5)
	for q in 4:
		var o_ := Vector3(cos(q * PI * 0.5), 0, sin(q * PI * 0.5)) * 0.095
		inn.tube(p + o_ - Vector3(0, 0.10, 0), p + o_ * 0.3 - Vector3(0, 0.30, 0), 0.006, 0.006, 3, STEEL, false, false)


func _lamps_and_pipes() -> void:
	for e: Array in row.get("lamps", []):
		var p := P(e[0], e[1], top - 0.20)
		_lamp_box(p, Vector3.RIGHT)
		lamps_real.append([p - Vector3(0, 0.35, 0), 0.72, 6.4, GLIM])


## Heavy timber round every way in.
func _frame_round(e: Dictionary) -> void:
	var f := _frame(e["side"])
	var a0 := float(e["at"]) - float(e["w"]) * 0.5
	var a1 := float(e["at"]) + float(e["w"]) * 0.5
	var h1: float = e["b1"]
	fbox(inn, f, a0 - 0.20, a0 + 0.02, 0.0, h1 + 0.02, -0.06, 0.16, LOG, 1)
	fbox(inn, f, a1 - 0.02, a1 + 0.20, 0.0, h1 + 0.02, -0.06, 0.16, LOG, 1)
	fbox(inn, f, a0 - 0.32, a1 + 0.32, h1 - 0.02, h1 + 0.22, -0.07, 0.18, _shade(LOG, 0.9))


# ================================================================ what stands in them
func _furnish(r: Dictionary) -> void:
	var role := str((row.get("roles", ["none"]) as Array)[0])
	match role:
		"pantry": _some_of(r, ["rack", "sacks", "barrels", "sacks", "rack", "crates", "jars", "barrels", "sacks"])
		"guardroom": _some_of(r, ["desk", "bench", "locker", "table", "files", "cot", "crates", "bench"])
		"digging": _digging(r)
		"pump": _pumps(r)
		_:
			super._furnish(r)
	r["role"] = role


func _digging(r: Dictionary) -> void:
	_some_of(r, ["planks", "crates"])
	for q in 5:                                                    # spades and picks against the wall, a heap of earth in a corner
		var u := 1.0 + q * 0.34
		inn.tube(P(u, d - 0.42, 0.0), P(u + 0.05, d - 0.12, 1.25), 0.018, 0.016, 5, LOG, true, true)
		inn.obox(Transform3D(Basis(Vector3.RIGHT, 0.2), P(u, d - 0.40, 0.12)), Vector3(0.20, 0.26, 0.02) if q % 2 == 0 else Vector3(0.52, 0.05, 0.03), STEEL, 0)
	inn.dome(P(w - 0.9, 0.9, -0.1), Vector3(0.95, 0.72, 0.85), 12, 5, TREAD)
	sol.cbox(P(w - 0.9, 0.9, 0.22), Vector3(1.5, 0.55, 1.4), 0.0, "gravel")


## The pumps that keep the river out: it drips in here.
func _pumps(r: Dictionary) -> void:
	for q in 2:
		if place(r, 1.6, 1.0, "wall"):
			ib(0.0, 0.05, 0.0, 1.6, 0.95, 0.14, Kit.C(Kit.CONCRETE, 0.42, 0.38, 0.32))
			var a := Rooms._at(self, 0.15, 0.5, 0.52)
			var b := Rooms._at(self, 0.95, 0.5, 0.52)
			inn.tube(a, b, 0.30, 0.30, 14, Kit.C(Kit.METAL, 0.16, 0.36, 0.30), true, true)
			inn.tube(b, b.lerp(a, -0.55), 0.20, 0.24, 12, Kit.C(Kit.METAL, 0.42, 0.42, 0.40), true, true)
			ic(1.18, 0.5, 0.5, top + 0.1, 0.06, 0.06, 8, Kit.C(Kit.METAL, 0.42, 0.24, 0.14))
			var m := Rooms._at(self, 0.55, 0.5, 0.92)
			inn.tube(m - Vector3(0, 0.12, 0), m, 0.02, 0.02, 5, STEEL)
			inn.tube(m, m + Vector3(0, 0.03, 0), 0.14, 0.14, 12, Kit.C(Kit.METAL, 0.62, 0.14, 0.08), true, true)
			isol(0.0, 0.05, 1.6, 0.95, 0.9, "metal", true)
	_some_of(r, ["bench", "crates"])
	_puddle(P(w * 0.5 + 0.8, d * 0.5 - 0.7, 0.0), 0.8, 1.1, Vector3(1, 0, 0))


func _puddle(p: Vector3, wide: float, long: float, along: Vector3) -> void:
	var side := along.cross(Vector3.UP)
	var rim := []
	for q in 11:
		var a := q * TAU / 11.0
		rim.append(p + Vector3(0, 0.007, 0) + (side * cos(a) * wide + along * sin(a) * long) * vis.randf_range(0.78, 1.12))
	for q in 11:
		inn.tri(p + Vector3(0, 0.007, 0), rim[q], rim[(q + 1) % 11], Vector3.UP, Kit.C(Kit.PLAIN, 0.17, 0.13, 0.09))
