extends "res://scripts/line/place_lightsout_house.gd"
## The lab of level 12: 44 x 34 m, two floors of 4.5 m and a roof you can walk on. A corridor with the stairs runs through it from north to
## south; west of it is the hall with the great tank (25 x 20 m, 9 m high, a gallery on three sides, long aquariums under it), round it
## the fish room, the kitchen for the animals, the seals, the pumps, microscopes, computers, the lobby; upstairs offices and beds.
## Its rooms are laid out by hand (ROOMS, WALLS: bays of 3.14 x 3.4 m). Two bays of the hall's west wall are left out (GAP): the piece of
## wall that breaks belongs there (place_lightsout_walls.gd).
## Filled in for the place: rails (a Sol only people bump into), wet (a Geo: what stands in water, lit by it), tank_glass (a Geo),
## glows [position, energy, reach, colour]: lamps with batteries, shoals [middle, half its length, half its depth, up and down, how many],
## seal_pool [middle of the water, half its size]

const ROOMS := [[8, 0, 9, 10], [0, 2, 8, 8], [0, 8, 4, 10], [4, 8, 8, 10], [0, 0, 4, 2], [4, 0, 8, 2], [9, 0, 14, 3], [9, 3, 14, 7], [9, 7, 14, 10]]
const WALLS := [["u", 8, 0, 10, [4, 6, 8]], ["u", 9, 0, 10, [1, 4, 8]], ["v", 2, 0, 8, [2, 6]], ["v", 8, 0, 8, [1, 5]], ["u", 4, 0, 2, [0]], ["u", 4, 8, 10, [9]], ["v", 3, 9, 14, [11]], ["v", 7, 9, 14, [12]]]
const WIDE := ["u8:4", "u8:6"]            # these doorways are 2.1 m wide
const GAP := [4, 5]                       # bays of the west wall, both floors
const GAP_H := 5.4
const TANK := Rect2(7.0, 12.7, 11.0, 8.6) # the great tank, from above
const WELL := Rect2(0.0, 9.3, 20.2, 15.4)
const PANEL := Color(0.84, 0.95, 1.0, 13 / 255.0)
const CLEAN := Color(0.80, 0.83, 0.84, 16 / 255.0)
const TILES := Color(0.66, 0.70, 0.72, 14 / 255.0)
const BLUE := Color(0.10, 0.34, 0.50, 16 / 255.0)
const AQUA_GLOW := Color(0.16, 0.62, 0.62, 13 / 255.0)
const AQUA_PAINT := Color(0.30, 0.66, 0.68, 16 / 255.0)
const SAND := Color(0.62, 0.54, 0.40, 9 / 255.0)

class Lamps:                              # baked light from many lamps under a high ceiling, and a little from the windows
	var at := PackedVector3Array()
	var how := 0.5
	var fall := 0.12
	var win := PackedVector3Array()

	func light_at(p: Vector3) -> Vector2:
		var a := 0.26
		for q in win:
			a += 0.30 / (1.0 + p.distance_squared_to(q) * 0.4)
		var w := 0.0
		for q in at:
			w += how / (1.0 + p.distance_squared_to(q) * fall)
		return Vector2(minf(a, 0.70), minf(w, 1.25))

var rails := Kit.Sol.new()
var wet := Kit.Geo.new()
var tank_glass := Kit.Geo.new()
var glows: Array = []
var shoals: Array = []
var seal_pool: Array = []


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	super.setup(ground, line, index, in_fort)
	cfg["well"] = [WELL.position.x, WELL.position.y, WELL.size.x, WELL.size.y, 1]


func make() -> void:
	wet.day = Vector2(0.30, 0.85)
	var way := Rect2(0.0, TANK.position.y - 0.6, TANK.end.x + 0.6, TANK.size.y + 1.2)      # its way out, and the tank itself
	keep[0].append(way)
	super.make()
	_gallery()
	for e: Vector2 in [Vector2(31.0, 30.0), Vector2(38.5, 9.0), Vector2(6.0, 4.5)]:      # warm air from the roof
		smoke.append([P(e.x, e.y, floors * fh + 1.0), 0.8])


# ================================================================ rooms, laid out by hand
func _plan_rooms(k: int) -> Array:
	var map := PackedInt32Array()
	map.resize(nu * nv)
	room_at.append(map)
	for q in ROOMS.size():
		var e: Array = ROOMS[q]
		_add_room(k, e[0], e[1], e[2], e[3], q == 0)
	var walls := []
	for e: Array in WALLS:
		var wl := [e[0], e[1], e[2], e[3], (e[4] as Array).duplicate()]
		_inner_wall(k, wl)
		for q in range(5, wl.size()):
			var op: Dictionary = wl[q][2]
			if not op.is_empty() and "%s%d:%d" % [e[0], e[1], int(op["bay"])] in WIDE:
				op["kind"] = "wide"
				op["w"] = 2.10
				var c := float(op["at"])
				keep[k].append(Rect2(int(e[1]) * bw - 1.5, c - 1.3, 3.0, 2.6))
		walls.append(wl)
	for r: Dictionary in rooms[k]:
		var u0 := float(r["u0"])
		var u1 := float(r["u1"])
		var v0 := float(r["v0"])
		var v1 := float(r["v1"])
		var l := Lamps.new()
		var big := int(r["i"]) == 1
		var nm_ := maxi(1, roundi((u1 - u0) / (5.6 if big else 4.2)))
		var nn := maxi(1, roundi((v1 - v0) / (5.6 if big else 4.2)))
		r["more"] = []
		for i in nm_:
			for j in nn:
				r["more"].append(Vector2(lerpf(u0, u1, (i + 0.5) / nm_), lerpf(v0, v1, (j + 0.5) / nn)))
		if r["hall"]:                                                 # over the free side of the stairs
			for q in (r["more"] as Array).size():
				r["more"][q] = Vector2(su1 + 0.8, (r["more"][q] as Vector2).y)
		l.fall = 0.045 if big else 0.13
		l.how = 0.42 if big else 0.62
		for c: Vector2 in r["more"]:
			l.at.append(P(c.x, c.y, (2 * fh if big else (k + 1) * fh) - SLAB - 0.5))
		for e: Dictionary in openings[k]:
			var ij := _bay_cell(e["side"], e["bay"])
			if map[ij.y * nu + ij.x] == int(r["i"]):
				var q := _inner(e["side"], e["at"], 0.35)
				l.win.append(P(q.x, q.y, k * fh + 1.5))
		r["lamp"] = r["more"][0]
		r["lit"] = true
		r["light"] = l
		r["paint"] = [CLEAN, Kit.C(Kit.PLAIN, 0.70, 0.79, 0.82), CLEAN, Kit.C(Kit.PLAIN, 0.76, 0.80, 0.74)][(int(r["i"]) + k) % 4]
		r["floor_col"] = TILES if k == 0 or big else Kit.C(Kit.BOARDS, 0.52, 0.46, 0.38)
	return walls


## Flat white panels in the ceiling.
func _lamp(k: int, r: Dictionary) -> void:
	var big := int(r["i"]) == 1
	if big and k == 0:
		return
	var top := (k + 1) * fh - SLAB
	for c: Vector2 in r["more"]:
		_ibox(c.x - 0.75, c.y - 0.20, top - 0.05, c.x + 0.75, c.y + 0.20, top, STEEL, 2)
		inn.quad(P(c.x - 0.70, c.y - 0.16, top - 0.055), P(c.x + 0.70, c.y - 0.16, top - 0.055), P(c.x + 0.70, c.y + 0.16, top - 0.055), P(c.x - 0.70, c.y + 0.16, top - 0.055), Vector3.DOWN, PANEL)


func _real_lamps() -> void:
	for k in floors:
		for r: Dictionary in rooms[k]:
			var big := int(r["i"]) == 1
			if big and k == 1:
				for e: Vector2 in [Vector2(4.5, 11.0), Vector2(4.5, 23.0), Vector2(15.0, 10.5), Vector2(15.0, 23.5), Vector2(22.5, 17.0)]:
					bulbs.append([P(e.x, e.y, 7.6), 1.35, 12.0, Night.COOL])
				continue
			if big:
				continue
			var list: Array = r["more"]
			for q in range(0, list.size(), maxi(1, list.size() / 3)):
				bulbs.append([P(list[q].x, list[q].y, (k + 1) * fh - 1.2), 0.85, 7.0, Night.COOL])


# ================================================================ the wall with the gap
func _outer_walls(k: int) -> void:
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var n := nu if side in ["S", "N"] else nv
		var bl := bw if side in ["S", "N"] else bh
		var col: Color = cfg["wall"] if k == 0 or not cfg.has("wall2") else cfg["wall2"]
		for i in n:
			var a0 := i * bl
			var a1 := (i + 1) * bl
			if side in ["W", "E"]:
				a0 = maxf(a0, T)
				a1 = minf(a1, d - T)
			var ij := _bay_cell(side, i)
			var r: Dictionary = rooms[k][room_at[k][ij.y * nu + ij.x]]
			if side == "W" and i in GAP:
				if k == 1:                                             # what stays up over the hole
					fq(shell, f, a0, a1, GAP_H, floors * fh, 0.0, 1.0, col)
					shell.lit = r["light"]
					_lit_wall(shell, f, a0, a1, GAP_H, floors * fh - SLAB, T, -1.0, _room_wall(r))
					shell.lit = null
					shell.day = Night.CLEAR
					fbox(shell, f, a0, a1, GAP_H - 0.02, GAP_H + 0.22, -0.03, T + 0.03, STEEL)
					shell.day = Vector2(1.0, 0.0)
					_sbox(f, a0, a1, GAP_H, floors * fh, 0.0, T, _wall_surface(), -1)
				continue
			_panel(k, f, a0, a1, _opening(k, side, i), T, col, r, r, side)


## No window in the gap.
func plan_openings() -> void:
	super.plan_openings()
	for k in floors:
		openings[k] = (openings[k] as Array).filter(func(e: Dictionary) -> bool: return not (e["side"] == "W" and int(e["bay"]) in GAP))


## The gap's middle on the outside, at the floor: [position, how wide, how high]. The wall that breaks stands there.
func gap() -> Array:
	return [P(0.0, (GAP[0] + 1.0) * bh, 0.0), bh * 2.0, GAP_H]


## Where the tank stands: its middle on the floor.
func tank_at() -> Vector3:
	return P(TANK.get_center().x, TANK.get_center().y, 0.0)


# ================================================================ the gallery
func _rail(u0: float, v0: float, u1: float, v1: float, h: float) -> void:
	var a := P(u0, v0, h)
	var b := P(u1, v1, h)
	var n := maxi(1, roundi(a.distance_to(b) / 1.6))
	inn.lit = rooms[1][1]["light"]
	for q in n + 1:
		var p := a.lerp(b, float(q) / n)
		inn.box(p.x - 0.025, p.y, p.z - 0.025, p.x + 0.025, p.y + 1.02, p.z + 0.025, STEEL, 3)
	for hh: float in [0.12, 0.42, 0.72]:
		inn.tube(a + Vector3(0, hh, 0), b + Vector3(0, hh, 0), 0.012, 0.012, 5, STEEL, false, false)
	inn.tube(a + Vector3(0, 1.02, 0), b + Vector3(0, 1.02, 0), 0.03, 0.03, 7, BLUE, true, true)
	inn.lit = null
	rails.box(minf(a.x, b.x) - 0.05, a.y, minf(a.z, b.z) - 0.05, maxf(a.x, b.x) + 0.05, a.y + 1.15, maxf(a.z, b.z) + 0.05, "metal")


func _gallery() -> void:
	var u1 := WELL.end.x
	var v0 := WELL.position.y
	var v1 := WELL.end.y
	_rail(T, v0 - 0.06, u1 + 0.06, v0 - 0.06, fh)
	_rail(T, v1 + 0.06, u1 + 0.06, v1 + 0.06, fh)
	_rail(u1 + 0.06, v0 - 0.06, u1 + 0.06, v1 + 0.06, fh)
	inn.lit = rooms[0][1]["light"]
	for e: Vector2 in [Vector2(6.4, v0 - 0.15), Vector2(13.4, v0 - 0.15), Vector2(u1 + 0.12, v0 - 0.15), Vector2(u1 + 0.12, 14.0), Vector2(u1 + 0.12, 20.0), Vector2(6.4, v1 + 0.15), Vector2(13.4, v1 + 0.15), Vector2(u1 + 0.12, v1 + 0.15)]:
		_ibox(e.x - 0.11, e.y - 0.11, 0.0, e.x + 0.11, e.y + 0.11, fh - SLAB - 0.05, CLEAN, 3)
		_ibox(e.x - 0.16, e.y - 0.16, 0.0, e.x + 0.16, e.y + 0.16, 0.14, BLUE, 1)
		sol.box(o.x + e.x - 0.12, z0, o.z - e.y - 0.12, o.x + e.x + 0.12, z0 + fh - SLAB, o.z - e.y + 0.12, "metal")
	for e: Array in [[T, WELL.position.y, T + 0.07, GAP[0] * bh], [T, (GAP[1] + 1) * bh, T + 0.07, WELL.end.y]]:      # a band where the floor would be
		_ibox(e[0], e[1], fh - SLAB - 0.10, e[2], e[3], fh + 0.06, BLUE, 0)
	inn.lit = null
	# strips on the floor that shine by themselves: along the corridor, through the wide doors, round the tank
	var c0 := 9 * bw - PT * 0.5 - 0.07
	_strip(c0, 0.5, c0 + 0.045, d - 0.5)
	for v: float in [TANK.position.y - 0.75, TANK.end.y + 0.70]:
		_strip(0.6, v, TANK.end.x + 0.75, v + 0.05)
	_strip(TANK.end.x + 0.72, TANK.position.y - 0.75, TANK.end.x + 0.77, TANK.end.y + 0.75)
	for j: int in [4, 6]:
		var v := (j + 0.5) * bh
		for s: float in [-1.0, 1.0]:
			_strip(TANK.end.x + 0.8, v + s * 0.98 - 0.02, 8 * bw + 1.0, v + s * 0.98 + 0.02)


func _strip(u0: float, v0: float, u1: float, v1: float) -> void:
	battery.box(o.x + u0, z0 + 0.004, o.z - v1, o.x + u1, z0 + 0.016, o.z - v0, Color(AQUA_GLOW.r * 0.8, AQUA_GLOW.g * 0.8, AQUA_GLOW.b * 0.8, AQUA_GLOW.a), 1)


# ================================================================ what's in the rooms
func _furnish_more(k: int, r: Dictionary) -> void:
	_stripe(k, r)
	match str(r.get("role", "")):
		"tankhall": _hall_below(k)
		"deck": _hall_above(k)
		"fish":
			_aquarium(k, 5.9, 29.9, 4.6, 1.15, 2.35, 0)
			_aquarium(k, 1.3, 29.6, 3.2, 1.0, 2.1, 1)
			_put(r, "bench", 2)
			_put(r, "shelf")
			_put(r, "files")
			for q in 2:
				if place(r, 0.9, 0.9, "wall"):
					_palm()
		"feed":
			_put(r, "stove")
			_put(r, "icestack", 2)
			for q in 3:
				if place(r, 2.1, 0.85, "wall"):
					_fish_table()
			_put(r, "locker")
			_menu(r)
			_put(r, "counter")
			_put(r, "crates", 2)
			_put(r, "barrels", 2)
		"seals": _pool(k)
		"pumps":
			_put(r, "pump", 3)
			_put(r, "rack")
			_put(r, "barrels")
			_put(r, "worktable")
		"scopes":
			for q in 4:
				if place(r, 2.1, 0.85, "wall"):
					_microscopes()
			_put(r, "blackboard")
			_rows(k, r, 0)
			_put(r, "bookcase", 2)
			_put(r, "locker")
		"computers":
			_rows(k, r, 1)
			for q in 4:
				if place(r, 2.0, 1.45, "wall"):
					_screens(3)
			for q in 6:
				if place(r, 0.8, 1.0, "wall", true):
					_server()
			_put(r, "files", 2)
		"lobby":
			_rows(k, r, 2)
			_put(r, "counter")
			_put(r, "sofa", 2)
			_put(r, "locker", 2)
			_put(r, "bench", 2)
			for q in 2:
				if place(r, 0.9, 0.9, "wall"):
					_palm()
			_put(r, "bookcase")
		"drawings":
			_portrait(k, r)
			_put(r, "desk", 3)
			_put(r, "longtable")
			_put(r, "bookcase", 2)
		_:
			super._furnish_more(k, r)


## Round the great tank: two long aquariums under the galleries, desks full of screens, crates by the west wall.
func _hall_below(k: int) -> void:
	_aquarium(k, 6.5, 25.85, 9.0, 1.2, 2.7, 0)
	_aquarium(k, 9.7, 6.95, 8.8, 1.2, 2.7, 1)
	for v: float in [10.3, 17.8]:
		if place_at(k, 21.0, v, 2.0, 1.45, 3, 0.3):
			_screens(3)
	if place_at(k, 21.3, 24.6, 2.0, 1.45, 3, 0.2):
		_screens(2)
	for e: Vector2 in [Vector2(0.75, 9.6), Vector2(0.75, 23.0), Vector2(3.0, 23.3)]:
		if place_at(k, e.x, e.y, 1.5, 1.05, 0, 0.2):
			var g_ := rng.randf() < 0.5
			Rooms._crate(self, 0.0, 0.0, 0.0, 0.95, CLEAN if g_ else Rooms.PINE)
			Rooms._crate(self, 0.98, 0.1, 0.0, 0.5, Rooms.OAK)
			isol(0.0, 0.0, 0.95, 0.95, 0.95, "wood", true)
			isol(0.98, 0.1, 1.48, 0.6, 0.5, "wood")
	for v: float in [10.0, 23.1]:                                       # pumps with thick hoses to the tank
		if place_at(k, 5.4, v, 1.2, 1.1, 0, 0.2):
			ib(0.0, 0.0, 0.0, 1.2, 1.1, 0.95, BLUE)
			ib(0.15, 0.12, 0.95, 1.05, 0.98, 1.05, STEEL)
			ib(0.2, 1.1, 0.55, 0.5, 1.11, 0.75, Kit.C(Kit.GLOW, 0.20, 0.60, 0.42))
			isol(0.0, 0.0, 1.2, 1.1, 1.05, "metal", true)


func _hall_above(k: int) -> void:
	for v: float in [10.4, 18.6]:
		if place_at(k, 20.55, v, 2.0, 1.45, 3, 0.2):
			_screens(3)
	if place_at(k, 23.6, 24.9, 1.0, 1.6, 0, 0.2):
		ib(0.0, 0.0, 0.42, 1.0, 1.6, 0.50, BLUE, 0)
		for b: float in [0.1, 1.4]:
			ib(0.15, b, 0.0, 0.85, b + 0.1, 0.42, STEEL)
		isol(0.0, 0.0, 1.0, 1.6, 0.50, "wood")
	if place_at(k, 21.1, 7.1, 1.9, 0.36, 0, 0.1):
		Rooms._draw(self, "bookcase", rooms[k][1])


## A blue stripe along the walls, as in a swimming bath: rooms look like something, and you see where they end in the dark.
func _stripe(k: int, r: Dictionary) -> void:
	if int(r["i"]) == 1 and k == 1:
		return
	var h := k * fh
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	var v0 := float(r["v0"])
	var v1 := float(r["v1"])
	var blocked := func(a: Vector2, b: Vector2) -> bool:                # no stripe over doorways and windows
		var c := Rect2(minf(a.x, b.x) - 0.02, minf(a.y, b.y) - 0.02, absf(a.x - b.x) + 0.04, absf(a.y - b.y) + 0.04)
		for q: Rect2 in keep[k]:
			if q.grow(-0.12).intersects(c):
				return true
		return false
	for s: Array in [[Vector2(u0, v0), Vector2(u1, v0), Vector2(0, 1)], [Vector2(u0, v1), Vector2(u1, v1), Vector2(0, -1)], [Vector2(u0, v0), Vector2(u0, v1), Vector2(1, 0)], [Vector2(u1, v0), Vector2(u1, v1), Vector2(-1, 0)]]:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var n: Vector2 = s[2]
		var m := maxi(1, roundi(a.distance_to(b) / 0.5))
		var from := -1
		for q in m + 1:
			var ok := q < m and not blocked.call(a.lerp(b, float(q) / m) + n * 0.4, a.lerp(b, float(q + 1) / m) + n * 0.4) as bool
			if ok and from < 0:
				from = q
			elif not ok and from >= 0:
				var p := a.lerp(b, float(from) / m)
				var e := a.lerp(b, float(q) / m) + n * 0.012
				_ibox(minf(p.x, e.x), minf(p.y, e.y), h + 1.12, maxf(p.x, e.x), maxf(p.y, e.y), h + 1.42, BLUE, 0)
				_ibox(minf(p.x, e.x), minf(p.y, e.y), h + 1.46, maxf(p.x, e.x), maxf(p.y, e.y), h + 1.50, AQUA_PAINT, 0)
				from = -1


## Rows of long benches across the middle of a big room, with ways between them. sort: 0 glasses and microscopes, 1 screens, 2 a cafeteria.
func _rows(k: int, r: Dictionary, sort: int) -> void:
	var u0 := float(r["u0"]) + 2.2
	var u1 := float(r["u1"]) - 2.4
	var v := float(r["v0"]) + 2.5
	var row := 0
	while v + 1.5 < float(r["v1"]) - 2.2:
		var u := u0 + (1.1 if row % 2 else 0.0)
		while u + 3.0 <= u1:
			if place_at(k, u, v, 3.0, 1.5, 0, 0.9):
				match sort:
					0: _bench_glasses(row)
					1: _bench_screens()
					_: _bench_meals()
			u += 4.6
		v += 3.1
		row += 1


func _bench_glasses(row: int) -> void:
	ib(0.0, 0.25, 0.86, 3.0, 1.25, 0.92, PALE, 0)
	for a: float in [0.05, 1.2, 2.35]:
		ib(a, 0.32, 0.0, a + 0.60, 1.18, 0.86, CLEAN if row % 2 else BLUE)
	ib(0.1, 0.70, 1.22, 2.9, 0.80, 1.25, STEEL, 0)
	for a: float in [0.15, 1.5, 2.80]:
		ib(a, 0.72, 0.92, a + 0.04, 0.78, 1.22, STEEL, 3)
	for q in 13:                                                       # everything glows a little: that's why he keeps it
		var c: Color = [Color(0.10, 0.50, 0.55), Color(0.55, 0.42, 0.08), Color(0.12, 0.52, 0.20), Color(0.16, 0.32, 0.62)][(q + row) % 4]
		var a := 0.22 + q * 0.205
		var hh := 0.12 + 0.10 * absf(sin(q * 2.1 + row))
		ic(a, 0.75, 1.25, 1.25 + hh, 0.038, 0.038, 7, Color(c.r, c.g, c.b, 16 / 255.0))
		if q % 3 == 0:
			var p := Rooms._at(self, a, 0.45, 0.92)
			battery.tube(p, p + Vector3(0, 0.10, 0), 0.075, 0.035, 9, Color(c.r * 0.7, c.g * 0.7, c.b * 0.7, 13 / 255.0), false, false)
			inn.tube(p + Vector3(0, 0.10, 0), p + Vector3(0, 0.20, 0), 0.028, 0.032, 8, PALE, false, false)
	for a: float in [0.6, 2.1]:
		ib(a - 0.10, 0.90, 0.92, a + 0.10, 1.15, 0.96, DARK)
		ib(a - 0.03, 0.90, 0.96, a + 0.03, 0.96, 1.26, STEEL)
		var p := Rooms._at(self, a, 1.03, 1.05)
		inn.tube(p, p + Vector3(0, 0.26, 0), 0.035, 0.03, 8, PALE, true, true)
	for a: float in [0.8, 2.2]:
		ic(a, 1.38, 0.0, 0.55, 0.05, 0.05, 6, STEEL)
		ic(a, 1.38, 0.55, 0.61, 0.17, 0.17, 12, DARK)
	isol(0.0, 0.25, 3.0, 1.25, 0.92, "wood", true)


func _bench_screens() -> void:
	ib(0.0, 0.0, 0.70, 3.0, 1.5, 0.75, PALE, 0)
	ib(0.0, 0.73, 0.75, 3.0, 0.77, 1.18, BLUE, 1)
	for a: float in [0.03, 1.47, 2.91]:
		ib(a, 0.05, 0.0, a + 0.06, 1.45, 0.70, STEEL)
	for q in 3:
		for s in 2:
			var a := 0.5 + q
			var b := 0.52 if s == 0 else 0.98
			var out := -1.0 if s == 0 else 1.0
			ib(a - 0.05, b - 0.03, 0.75, a + 0.05, b + 0.03, 0.90, DARK)
			ib(a - 0.30, b - 0.025, 0.88, a + 0.30, b + 0.025, 1.26, DARK, 0)
			var f0 := b + out * 0.026
			var f1 := b + out * 0.036
			var c: Color = [Kit.C(Kit.GLOW, 0.10, 0.40, 0.36), Kit.C(Kit.GLOW, 0.12, 0.34, 0.50), Kit.C(Kit.GLOW, 0.18, 0.44, 0.22)][(q + s) % 3]
			lit(a - 0.275, minf(f0, f1), 0.905, a + 0.275, maxf(f0, f1), 1.235, Color(c.r * 0.45, c.g * 0.45, c.b * 0.45, c.a))
			var g0 := b + out * 0.036
			var g1 := b + out * 0.044
			for e in 4:
				var ww := 0.14 + 0.30 * absf(sin(q * 5.0 + e * 2.3 + s))
				lit(a - 0.24, minf(g0, g1), 0.95 + e * 0.07, a - 0.24 + ww, maxf(g0, g1), 0.965 + e * 0.07, c)
			ib(a - 0.22, 0.12 if s == 0 else 1.22, 0.75, a + 0.22, 0.28 if s == 0 else 1.38, 0.775, DARK)
	isol(0.0, 0.0, 3.0, 1.5, 0.76, "wood", true)
	isol(0.1, 0.48, 2.9, 1.02, 1.26, "metal")


func _bench_meals() -> void:
	ib(0.0, 0.42, 0.72, 3.0, 1.08, 0.77, PALE, 0)
	for a: float in [0.3, 2.55]:
		ib(a, 0.65, 0.0, a + 0.12, 0.85, 0.72, STEEL)
	for b: float in [0.0, 1.18]:
		ib(0.05, b, 0.42, 2.95, b + 0.32, 0.47, BLUE, 0)
		for a: float in [0.35, 2.5]:
			ib(a, b + 0.11, 0.0, a + 0.10, b + 0.21, 0.42, STEEL)
	for q in 5:
		ic(0.3 + q * 0.58, 0.60 + 0.30 * (q % 2), 0.77, 0.80, 0.12, 0.13, 9, CLEAN)
		ic(0.5 + q * 0.52, 0.92 - 0.30 * (q % 2), 0.77, 0.89, 0.04, 0.045, 7, Kit.C(Kit.PLAIN, 0.12, 0.40, 0.52))
	isol(0.0, 0.40, 3.0, 1.10, 0.77, "wood", true)
	isol(0.05, 0.0, 2.95, 1.5, 0.45, "wood")


## A long aquarium: a cabinet, sand, stones and weed, glass, a lid with a lamp in it. sort: which fish.
func _aquarium(k: int, u: float, v: float, ln: float, dp: float, high: float, sort: int) -> void:
	if not place_at(k, u, v, ln, dp, 0, 0.0):
		return
	var h0 := 0.55
	var h1 := high
	ib(0.0, 0.0, 0.0, ln, dp, h0, CLEAN)
	ib(-0.02, -0.02, h0 - 0.10, ln + 0.02, dp + 0.02, h0, BLUE, 0)
	ib(-0.02, -0.02, h1, ln + 0.02, dp + 0.02, h1 + 0.12, CLEAN, 0)
	lit(0.15, dp * 0.35, h1 - 0.03, ln - 0.15, dp * 0.65, h1, AQUA_GLOW)
	for a: float in [0.0, ln - 0.05]:
		for b: float in [0.0, dp - 0.05]:
			ib(a, b, h0, a + 0.05, b + 0.05, h1, STEEL, 3)
	var keep_inn := inn
	inn = wet
	ib(0.05, 0.05, h0, ln - 0.05, dp - 0.05, h0 + 0.12, SAND, 1)
	var n := int(ln * 2.6)
	for q in n:
		var a := vis.randf_range(0.3, ln - 0.3)
		var b := vis.randf_range(0.2, dp - 0.2)
		var p := Rooms._at(self, a, b, h0 + 0.10)
		if q % 3 == 0:
			var s := vis.randf_range(0.10, 0.26)
			wet.dome(p, Vector3(s, s * 0.8, s), 7, 4, Kit.C(Kit.ROCK, 0.36, 0.37, 0.38), -0.3)
		else:                                                          # weed: ribbons that lean a little
			var col: Color = Kit.CK(Kit.PLAIN, [Color(0.10, 0.42, 0.20), Color(0.24, 0.46, 0.12), Color(0.52, 0.30, 0.12)][q % 3 if sort == 0 else (q + 1) % 3])
			for s in 4:
				var hh := vis.randf_range(0.45, 0.80) * (h1 - h0) * (0.5 + 0.5 * vis.randf())
				var lean_ := Vector3(vis.randf_range(-0.16, 0.16), 0, vis.randf_range(-0.08, 0.08))
				var w0 := Vector3(0.035, 0, 0).rotated(Vector3.UP, vis.randf() * PI)
				var foot := p + Vector3(vis.randf_range(-0.10, 0.10), 0, vis.randf_range(-0.10, 0.10))
				var mid := foot + Vector3(0, hh * 0.55, 0) + lean_
				var tip := foot + Vector3(0, hh, 0) - lean_ * 0.6
				for t: float in [1.0, -1.0]:
					var nn := w0.cross(Vector3.UP) * t
					wet.face(foot - w0, foot + w0, mid + w0, mid - w0, col, nn)
					wet.tri(mid - w0, mid + w0, tip, nn, col)
	if sort == 0:                                                      # a little stone arch to swim through
		var c := Rooms._at(self, ln * 0.62, dp * 0.5, h0 + 0.12)
		for s: float in [-1.0, 1.0]:
			wet.tube(c + Vector3(s * 0.32, 0, 0), c + Vector3(s * 0.26, 0.50, 0), 0.12, 0.10, 8, Kit.C(Kit.ROCK, 0.46, 0.43, 0.40), false, true)
		wet.tube(c + Vector3(-0.42, 0.54, 0), c + Vector3(0.42, 0.54, 0), 0.10, 0.10, 8, Kit.C(Kit.ROCK, 0.46, 0.43, 0.40), true, true)
	inn = keep_inn
	var lo := Rooms._at(self, 0.03, dp - 0.03, h0)
	var hi := Rooms._at(self, ln - 0.03, 0.03, h1 - 0.04)
	tank_glass.box(minf(lo.x, hi.x), lo.y, minf(lo.z, hi.z), maxf(lo.x, hi.x), hi.y, maxf(lo.z, hi.z), Color.WHITE, 1)
	isol(0.0, 0.0, ln, dp, h1 + 0.12, "glass", true)
	var mid_ := Rooms._at(self, ln * 0.5, dp * 0.5, lerpf(h0, h1, 0.55))
	shoals.append([mid_, ln * 0.5 - 0.35, dp * 0.5 - 0.22, (h1 - h0) * 0.36, int(ln * 3.2), sort])
	glows.append([mid_ + Vector3(0, 0.2, 0), 0.85, 6.0, Night.AQUA])


## The seals' pool: low walls you look over, steps out of the water, an ice floe, a ball. They'll go home in spring: it says so.
func _pool(k: int) -> void:
	var r: Dictionary = rooms[k][4]
	if place_at(k, 1.5, 1.95, 8.8, 3.25, 0, 0.0):
		var h := 0.95
		for e: Array in [[0.0, 0.0, 8.8, 0.20], [0.0, 3.05, 8.8, 3.25], [0.0, 0.20, 0.20, 3.05], [8.6, 0.20, 8.8, 3.05]]:
			ib(e[0], e[1], 0.0, e[2], e[3], h, CLEAN, 1)
			ib(float(e[0]) - 0.03, float(e[1]) - 0.03, h, float(e[2]) + 0.03, float(e[3]) + 0.03, h + 0.05, BLUE, 0)
		var keep_inn := inn
		inn = wet
		ib(0.20, 0.20, 0.0, 8.6, 3.05, 0.06, Kit.C(Kit.PLAIN, 0.20, 0.52, 0.58), 1)
		for q in 3:                                                    # steps, for flippers
			ib(0.20, 0.7, 0.0, 1.5 - q * 0.42, 2.5, 0.35 + q * 0.24, CLEAN, 1)
		ib(6.2, 0.7, 0.45, 8.2, 2.5, 1.02, Kit.C(Kit.PLAIN, 0.72, 0.86, 0.92), 1)
		ib(6.5, 0.9, 1.02, 7.9, 2.2, 1.10, Kit.C(Kit.PLAIN, 0.86, 0.92, 0.95), 1)
		inn = keep_inn
		isol(0.0, 0.0, 8.8, 3.25, 1.0, "concrete", true)
		var c := Rooms._at(self, 4.4, 1.62, 0.90)
		seal_pool = [c, Vector2(4.1, 1.35)]
		glows.append([c + Vector3(0, 1.1, 0), 0.75, 6.0, Night.AQUA])
		var b := Rooms._at(self, 2.2, 3.7, 0.24)
		for q in 2:
			inn.dome(b, Vector3(0.24, 0.24, 0.24), 12, 8, Kit.C(Kit.PLAIN, 0.78, 0.16, 0.10) if q == 0 else Kit.C(Kit.PLAIN, 0.84, 0.82, 0.74), -PI * 0.5 if q == 0 else 0.9)
	_board(k, "N", 3.1, "RESCUED SEALS. HOME IN SPRING.", 0.24)
	for q in 3:                                                        # buckets of fish
		if place(r, 0.5, 0.5, "wall"):
			_bucket(0.25, 0.25)


func _bucket(a: float, b: float) -> void:
	ic(a, b, 0.0, 0.32, 0.13, 0.17, 10, STEEL)
	for q in 4:
		var p := Rooms._at(self, a - 0.08 + 0.05 * q, b + 0.05 * sin(q * 2.0), 0.36)
		inn.dome(p, Vector3(0.045, 0.13, 0.05), 7, 4, Kit.C(Kit.PLAIN, 0.42, 0.52, 0.58), -1.0)


## Something to read on a wall of a room: side S or N, u along it.
func _board(k: int, side: String, u: float, text: String, size: float) -> void:
	var r: Dictionary = rooms[k][4]
	var v := float(r["v1"]) - 0.03 if side == "N" else float(r["v0"]) + 0.03
	var hw := 0.27 * size * text.length() + 0.15
	var y := k * fh + 2.75
	_ibox(u - hw, v - 0.03, y - size, u + hw, v + 0.03, y + size, BLUE, 0)
	labels.append([text, P(u, v + (-0.04 if side == "N" else 0.04), y), Vector3(0, 0, 1) if side == "N" else Vector3(0, 0, -1), size])


func _fish_table() -> void:
	ib(0.0, 0.0, 0.86, 2.1, 0.85, 0.92, STEEL, 0)
	for q in 4:
		ib(0.05 + (q % 2) * 1.94, 0.05 + (q / 2) * 0.70, 0.0, 0.11 + (q % 2) * 1.94, 0.11 + (q / 2) * 0.70, 0.86, STEEL, 3)
	ib(0.05, 0.05, 0.25, 2.05, 0.80, 0.29, STEEL, 0)
	ib(0.35, 0.15, 0.92, 1.45, 0.72, 0.98, Kit.C(Kit.PLAIN, 0.62, 0.78, 0.84), 1)
	for q in 6:
		var p := Rooms._at(self, 0.46 + q * 0.17, 0.42, 1.01)
		inn.dome(p, Vector3(0.05, 0.045, 0.17) if it_rot % 2 == 0 else Vector3(0.17, 0.045, 0.05), 7, 4, Kit.C(Kit.PLAIN, 0.42 + 0.04 * (q % 3), 0.52, 0.58), -1.0)
	_bucket(1.72, 0.42)
	isol(0.0, 0.0, 2.1, 0.85, 0.94, "metal", true)


## What's for lunch, on the wall over the door.
func _menu(r: Dictionary) -> void:
	var u := float(r["u1"]) - 2.6
	var v := float(r["v0"]) + 0.03
	_ibox(u - 0.95, v - 0.03, 1.55, u + 0.95, v + 0.03, 2.95, DARK, 0)
	for q in 4:
		labels.append([["TODAY", "FISH", "TOMORROW", "MORE FISH"][q], P(u, v + 0.045, 2.72 - q * 0.33), Vector3(0, 0, -1), 0.22])


func _microscopes() -> void:
	ib(0.0, 0.0, 0.82, 2.1, 0.82, 0.88, PALE, 0)
	for a: float in [0.04, 1.60]:
		ib(a, 0.05, 0.0, a + 0.46, 0.78, 0.82, CLEAN)
	for q in 2:
		var a := 0.45 + q * 1.05
		ib(a - 0.10, 0.36, 0.88, a + 0.10, 0.62, 0.92, DARK)
		ib(a - 0.03, 0.36, 0.92, a + 0.03, 0.42, 1.22, STEEL)
		var p := Rooms._at(self, a, 0.48, 1.02)
		inn.tube(p, p + Vector3(0, 0.26, 0), 0.035, 0.03, 8, PALE, true, true)
		lit(a - 0.05, 0.44, 0.92, a + 0.05, 0.54, 0.935, Color(0.62, 0.72, 0.62, 13 / 255.0))
	for q in 5:                                                        # glasses with something colourful in them
		ic(0.80 + q * 0.085, 0.18, 0.88, 1.03 + 0.03 * (q % 2), 0.028, 0.028, 7, Kit.C(Kit.PLAIN, [0.10, 0.55, 0.14, 0.60, 0.12][q], [0.46, 0.44, 0.34, 0.24, 0.42][q], [0.50, 0.10, 0.56, 0.08, 0.16][q]))
	isol(0.0, 0.0, 2.1, 0.82, 0.90, "wood", true)


func _server() -> void:
	ib(0.0, 0.0, 0.0, 0.80, 0.95, 2.05, DARK)
	for q in 9:
		ib(0.06, 0.95, 0.15 + q * 0.21, 0.74, 0.96, 0.30 + q * 0.21, STEEL)
		for s in 4:
			if (q * 3 + s * 5) % 4 != 0:
				lit(0.12 + s * 0.09, 0.96, 0.20 + q * 0.21, 0.145 + s * 0.09, 0.966, 0.225 + q * 0.21, Kit.C(Kit.GLOW, 0.10, 0.70, 0.36) if (q + s) % 3 else Kit.C(Kit.GLOW, 0.80, 0.52, 0.10))
	isol(0.0, 0.0, 0.80, 0.95, 2.05, "metal", true)


func _palm() -> void:
	ic(0.45, 0.45, 0.0, 0.42, 0.22, 0.29, 12, Kit.C(Kit.PLAIN, 0.60, 0.30, 0.16))
	var p := Rooms._at(self, 0.45, 0.45, 0.40)
	inn.tube(p, p + Vector3(0.05, 1.05, 0.03), 0.05, 0.035, 7, Rooms.OAK, false, true)
	for q in 9:
		var a := q * TAU / 9.0
		var dd := Vector3(cos(a), 0, sin(a))
		var t := p + Vector3(0.05, 1.05, 0.03)
		var m := t + dd * 0.38 + Vector3(0, 0.22, 0)
		var e := t + dd * 0.78 + Vector3(0, -0.06, 0)
		var s := dd.cross(Vector3.UP) * 0.07
		for z: float in [1.0, -1.0]:
			inn.tri(t, m + s, m - s, (m - t).cross(s).normalized() * signf((m - t).cross(s).y) * z, Kit.C(Kit.PLAIN, 0.12, 0.34, 0.10))
			inn.tri(m + s, e, m - s, (e - m).cross(s).normalized() * signf((e - m).cross(s).y) * z, Kit.C(Kit.PLAIN, 0.12, 0.34, 0.10))
	isol(0.15, 0.15, 0.75, 0.75, 0.6, "wood")


## A drawing of somebody very big and very shy, with a ruler beside it.
func _portrait(k: int, r: Dictionary) -> void:
	var u := float(r["u1"]) - 2.7
	var v := float(r["v0"]) + 0.02
	var y := k * fh + 1.95
	keep[k].append(Rect2(u - 1.6, v, 3.2, 0.9))
	_ibox(u - 1.5, v - 0.02, y - 0.95, u + 1.5, v + 0.02, y + 0.95, Kit.C(Kit.PLAIN, 0.78, 0.76, 0.68), 0)
	var disc := func(a: float, b: float, rr: float, up: float, col: Color) -> void:
		inn.tube(P(u + a, v + 0.021, y + b), P(u + a, v + 0.021 + up, y + b), rr, rr, 22, col, false, true)
	var teal := Kit.C(Kit.PLAIN, 0.14, 0.40, 0.45)
	disc.call(0.10, -0.12, 0.62, 0.003, teal)
	disc.call(-0.52, 0.02, 0.44, 0.006, Kit.C(Kit.PLAIN, 0.17, 0.45, 0.50))
	disc.call(0.62, -0.38, 0.24, 0.006, teal)
	for e: Vector2 in [Vector2(-0.68, 0.10), Vector2(-0.38, 0.12)]:
		disc.call(e.x, e.y, 0.09, 0.010, DARK)
		disc.call(e.x - 0.02, e.y + 0.03, 0.028, 0.014, PALE)
	for q in 12:
		_ibox(u + 1.22, v + 0.02, y - 0.80 + q * 0.13, u + (1.38 if q % 4 else 1.44), v + 0.03, y - 0.79 + q * 0.13, DARK, 0)
	labels.append(["ONE YEAR OLD. LIKES FISH.", P(u - 0.1, v + 0.045, y - 0.80), Vector3(0, 0, -1), 0.13])
