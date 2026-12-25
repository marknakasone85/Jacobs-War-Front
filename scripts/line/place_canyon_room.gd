extends "res://scripts/line/place_avalanche_room.gd"
## The drone base's rooms: old halls somebody cut out of the red cliff long ago, with this year's machines and cables in them.
## Everything a row of the plan's "inside" / "rooms" can say is explained in place_avalanche_room.gd. More of its own:
##   "storey": 0..2                 which floor of the cliff it is (level.floor_of says so)
##   "carved": true                 smooth walls with a band cut into them (with "look": "concrete")
##   "pillars": [[u, v], ...], "pillar": 0.9      square pillars with a foot and a head, that thick
##   "niches": [[side, where], ...] little arched hollows with a jar or a lamp in them
##   "trays": [[side, height], ...] cable trays along a wall
##   roles of its own: "repair" (benches with drones on them), "hangar", "batteries", "pantry"
## A way with "balcony": [width, depth] leads out onto one (place_canyon_front.gd draws it).

const Look := preload("res://scripts/line/place_canyon_look.gd")
const Gear := preload("res://scripts/line/place_canyon_gear.gd")

const GALLERY := 4.6                    # the hangar's walkways
const GRATE := Color(0.33, 0.34, 0.33, 7 / 255.0)
const PLATE := Color(0.36, 0.33, 0.25, 7 / 255.0)

var storey := 0


func setup_room(ground: Ground, e: Dictionary, index: int) -> void:
	super.setup_room(ground, e, index)
	storey = int(e.get("storey", 0))


## Is this spot in a way this room draws, or out on its balcony?
func in_way(p: Vector3) -> bool:
	if super.in_way(p):
		return true
	for e: Dictionary in ways:
		if e.has("balcony"):
			var f := _frame(e["side"])
			var b: Array = e["balcony"]
			var c := fp(f, e["at"], 0.0, -float(e["gap"]) - float(b[1]) * 0.5)
			var hw := float(b[0]) * 0.5 + 0.1
			if absf(p.x - c.x) < hw and absf(p.z - c.z) < float(b[1]) * 0.5 + 0.2 and p.y > z0 - 0.5 and p.y < z0 + 2.6:
				return true
	return false


# ================================================================ the old stone
func _lamps_and_pipes() -> void:
	var stone := Look.CARVED
	for e: Array in row.get("pillars", []):
		_pillar(float(e[0]), float(e[1]), float(row.get("pillar", 0.9)), stone)
	if row.get("carved", false):
		_band(stone)
	for e: Array in row.get("niches", []):
		_niche(str(e[0]), float(e[1]))
	for e: Array in row.get("trays", []):
		_tray(str(e[0]), float(e[1]))
	super._lamps_and_pipes()


## Where the old doors are, a frame of stone; where they've put in new ones, steel.
func _frame_round(e: Dictionary) -> void:
	if not str(e.get("style", "")) in ["carved", "great"]:
		super._frame_round(e)
		return
	var f := _frame(e["side"])
	var a0 := float(e["at"]) - float(e["w"]) * 0.5
	var a1 := float(e["at"]) + float(e["w"]) * 0.5
	var h0: float = e["b0"]
	var h1: float = e["b1"]
	for k in 2:
		var wide := 0.20 + k * 0.17
		var t := 0.12 - k * 0.06
		var c: Color = Look.PALE if k == 0 else Look.CARVED
		fbox(inn, f, a0 - wide, a0, h0, h1 + wide, -0.02, t, c, 1)
		fbox(inn, f, a1, a1 + wide, h0, h1 + wide, -0.02, t, c, 1)
		fbox(inn, f, a0 - wide, a1 + wide, h1, h1 + wide, -0.02, t, c)
	if h0 > 0.1:
		fbox(inn, f, a0 - 0.28, a1 + 0.28, h0 - 0.12, h0, -0.02, 0.16, Look.PALE)


func _pillar(u: float, v: float, s: float, col: Color) -> void:
	var hs := s * 0.5
	var steps := [[1.45, 0.0, 0.22], [1.28, 0.22, 0.36], [1.12, 0.36, 0.46]]
	for e: Array in steps:                                          # the foot, and the same again upside down for the head
		var r := hs * float(e[0])
		_ibox(u - r, v - r, e[1], u + r, v + r, e[2], col, 1)
		_ibox(u - r, v - r, top - float(e[2]) * 1.5, u + r, v + r, top - float(e[1]) * 1.5, col, 2)
	var h := 0.46
	while h < top - 0.7:                                            # the shaft, in pieces: the light falls off along it
		var h1 := minf(h + 1.5, top - 0.69)
		var c := hs * 0.74
		var ring := [Vector2(-c, -hs), Vector2(c, -hs), Vector2(hs, -c), Vector2(hs, c), Vector2(c, hs), Vector2(-c, hs), Vector2(-hs, c), Vector2(-hs, -c)]
		for q in 8:
			var a: Vector2 = ring[q]
			var b: Vector2 = ring[(q + 1) % 8]
			var m := (a + b) * 0.5
			inn.face(P(u + a.x, v + a.y, h1), P(u + b.x, v + b.y, h1), P(u + b.x, v + b.y, h), P(u + a.x, v + a.y, h), col, Vector3(m.x, 0, -m.y))
		h = h1
	sol.box(o.x + u - hs * 1.12, z0, o.z - v - hs * 1.12, o.x + u + hs * 1.12, z0 + top, o.z - v + hs * 1.12, "stone")
	keep[0].append(Rect2(u - hs - 0.95, v - hs - 0.95, s + 1.9, s + 1.9))
	cover_boxes.append([P(u, v, 0.0), Vector3(s * 1.12, 2.4, s * 1.12), 0.0, nm])


## Two raised strips round the room with a row of steps between them.
func _band(col: Color) -> void:
	var h := minf(top - 0.85, 2.85)
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		var spans := [[0.0, ln]]
		for e: Dictionary in ways:
			if e["side"] == side and float(e["b1"]) > h - 0.35:
				var a0 := float(e["at"]) - float(e["w"]) * 0.5 - 0.3
				var a1 := float(e["at"]) + float(e["w"]) * 0.5 + 0.3
				var left := []
				for s: Array in spans:
					if a1 < float(s[0]) or a0 > float(s[1]):
						left.append(s)
						continue
					if a0 > float(s[0]):
						left.append([s[0], a0])
					if a1 < float(s[1]):
						left.append([a1, s[1]])
				spans = left
		for s: Array in spans:
			if float(s[1]) - float(s[0]) < 0.6:
				continue
			fbox(inn, f, s[0], s[1], h - 0.07, h, 0.0, 0.05, col)
			fbox(inn, f, s[0], s[1], h + 0.36, h + 0.45, 0.0, 0.07, col)
			var n := int((float(s[1]) - float(s[0])) / 0.62)
			for q in n:
				var c := lerpf(s[0], s[1], (q + 0.5) / n)
				for k in 3:
					fbox(inn, f, c - 0.26 + k * 0.085, c + 0.26 - k * 0.085, h + k * 0.10, h + 0.10 + k * 0.10, 0.0, 0.035, col, 1)


func _niche(side: String, at_: float) -> void:
	var f := _frame(side)
	var dark := Look.DEEP
	var into: Vector3 = f["N"]
	var A: Vector3 = f["A"]
	var c := fp(f, at_, 1.05, 0.03)
	for s: float in [-1.0, 1.0]:                                    # a frame of stone round a dark hollow
		inn.obox(Transform3D(Basis(A, Vector3.UP, A.cross(Vector3.UP)), c + A * s * 0.34 + Vector3(0, 0.35, 0)), Vector3(0.10, 0.70, 0.10), Look.CARVED, 0)
	inn.obox(Transform3D(Basis(A, Vector3.UP, A.cross(Vector3.UP)), c - Vector3(0, 0.04, 0)), Vector3(0.92, 0.09, 0.26), Look.CARVED, 0)
	for q in 5:
		var a := PI * (q + 0.5) / 5.0
		inn.obox(Transform3D(Basis(A, Vector3.UP, A.cross(Vector3.UP)) * Basis(Vector3(0, 0, 1), a - PI * 0.5), c + A * cos(a) * 0.34 + Vector3(0, 0.70 + sin(a) * 0.34, 0)), Vector3(0.23, 0.10, 0.10), Look.CARVED, 0)
	inn.obox(Transform3D(Basis(A, Vector3.UP, A.cross(Vector3.UP)), c + Vector3(0, 0.42, 0) + into * 0.02), Vector3(0.60, 0.86, 0.012), dark, 0)
	Gear.jar(inn, c + Vector3(0, 0.01, 0) - into * 0.08, 0.52, vis.randi() % 2, Gear.jar_col(vis))


## A steel tray full of cables along a wall, over the doors.
func _tray(side: String, h: float) -> void:
	var f := _frame(side)
	var ln := w if side in ["S", "N"] else d
	fbox(inn, f, 0.0, ln, h, h + 0.03, 0.04, 0.42, STEEL)
	fbox(inn, f, 0.0, ln, h, h + 0.09, 0.40, 0.42, STEEL)
	var n := maxi(2, roundi(ln / 1.7))
	for q in n:
		var a := ln * (q + 0.5) / n
		fbox(inn, f, a - 0.025, a + 0.025, h - 0.22, h, 0.0, 0.05, STEEL)
		fbox(inn, f, a - 0.02, a + 0.02, h - 0.03, h, 0.04, 0.42, STEEL)
	var cols := [Color(0.03, 0.03, 0.035), Color(0.05, 0.10, 0.22), Color(0.36, 0.20, 0.03), Color(0.03, 0.03, 0.035), Color(0.20, 0.03, 0.02)]
	for q in 5:
		var t := 0.09 + q * 0.065
		var last := fp(f, 0.0, h + 0.055, t)
		var m := maxi(2, roundi(ln / 1.4))
		for k in range(1, m + 1):
			var p := fp(f, ln * k / m, h + 0.05 + 0.02 * sin(k * 2.1 + q * 1.7), t + 0.018 * sin(k * 1.3 + q))
			inn.tube(last, p, 0.022, 0.022, 5, Gear._p(cols[q]), false, false)
			last = p
	if vis.randf() < 0.8:                                           # some hang down
		var a := ln * vis.randf_range(0.25, 0.75)
		Gear.cable(inn, fp(f, a, h + 0.03, 0.42), fp(f, a + 1.6, h + 0.03, 0.42), vis.randf_range(0.25, 0.5), 0.018, 7)


func make() -> void:
	super.make()
	if row.get("carved", false):
		for m: Kit.Geo in [inn, things]:
			for k in m.c.size():
				if m.c[k] == CONCRETE:
					m.c[k] = Look.CARVED
				elif m.c[k] == PALE:
					m.c[k] = Look.PALE


# ================================================================ what they've put in
func _furnish(r: Dictionary) -> void:
	super._furnish(r)
	for role: String in row.get("roles", []):
		match role:
			"repair":
				for q in 4:
					if place(r, 2.4, 0.85, "wall", true):
						_bench(q)
				for q in 2:
					if place(r, 2.4, 1.1, "mid"):
						_bench(q + 4)
				_some_of(r, ["rack", "crates", "rack", "locker"])
			"batteries":
				for q in 6:
					if place(r, 1.5, 0.7, "wall", true):
						_batteries()
				_some_of(r, ["worktable", "crates", "rack"])
			"pantry":
				_some_of(r, ["rack", "rack", "sacks", "barrels", "crates", "crates", "sacks", "rack"])
			"plans":
				_some_of(r, ["longtable", "files", "bookcase", "files", "radio", "desk", "bookcase"])
			"hangar":
				_hangar()


## A bench with a lamp, tools and a drone that's being mended.
func _bench(k: int) -> void:
	ib(0, 0, 0.82, 2.4, 0.84, 0.89, Kit.C(Kit.BOARDS, 0.42, 0.33, 0.24), 0)
	for q in 4:
		ib(0.05 + (q % 2) * 2.2, 0.05 + (q / 2) * 0.64, 0, 0.13 + (q % 2) * 2.2, 0.13 + (q / 2) * 0.64, 0.82, STEEL, 3)
	ib(0.1, 0.1, 0.24, 2.3, 0.74, 0.28, STEEL, 0)
	ib(0.25 + (k % 3) * 0.3, 0.16, 0.28, 0.95 + (k % 3) * 0.3, 0.62, 0.56, Kit.C(Kit.GOODS, 0.5, 0.5, 0.5))
	Gear.drone(inn, Transform3D(Basis(Vector3.UP, vis.randf_range(-0.6, 0.6) + it_rot * PI * 0.5), Rooms._at(self, 0.75 + 0.3 * (k % 3), 0.42, 0.90)), 0.95)
	for q in 5:
		ib(1.75 + q * 0.1, 0.3 + (q % 2) * 0.12, 0.89, 1.78 + q * 0.1, 0.62, 0.905, Kit.C(Kit.METAL, 0.45, 0.45, 0.43) if q % 2 else Kit.C(Kit.METAL, 0.42, 0.09, 0.06), 0)
	var a := Rooms._at(self, 2.1, 0.12, 0.89)
	inn.tube(a, a + Vector3(0, 0.42, 0), 0.014, 0.014, 5, STEEL)
	var b := Rooms._at(self, 1.75, 0.38, 1.42)
	inn.tube(a + Vector3(0, 0.42, 0), b, 0.012, 0.012, 5, STEEL)
	inn.tube(b, b - Vector3(0, 0.10, 0), 0.03, 0.09, 8, Kit.C(Kit.METAL, 0.10, 0.17, 0.14), true, false)
	inn.tube(b - Vector3(0, 0.10, 0), b - Vector3(0, 0.105, 0), 0.07, 0.07, 8, Kit.C(Kit.GLOW, 1.0, 0.86, 0.62), false, true)
	isol(0, 0, 2.4, 0.86, 0.90, "wood", true)


func _batteries() -> void:
	for q in 3:
		ib(0.0, 0.0, 0.10 + q * 0.58, 1.5, 0.62, 0.14 + q * 0.58, STEEL, 0)
		for e in 5:
			ib(0.05 + e * 0.285, 0.10, 0.14 + q * 0.58, 0.30 + e * 0.285, 0.56, 0.50 + q * 0.58, Kit.C(Kit.PLAIN, 0.12, 0.13, 0.14) if (e + q) % 4 else Kit.C(Kit.PLAIN, 0.46, 0.29, 0.03))
			ib(0.10 + e * 0.285, 0.56, 0.40 + q * 0.58, 0.14 + e * 0.285, 0.566, 0.43 + q * 0.58, Kit.C(Kit.GLOW, 0.05, 0.70, 0.22) if (e * 3 + q) % 7 else Kit.C(Kit.GLOW, 0.85, 0.35, 0.03), 0)
	for q in 4:
		ib((q % 2) * 1.46, (q / 2) * 0.58, 0.0, (q % 2) * 1.46 + 0.04, (q / 2) * 0.58 + 0.04, 1.85, STEEL, 3)
	isol(0, 0, 1.5, 0.64, 1.85, "metal", true)


# ================================================================ the hangar
## Two walkways of steel along the long walls with stairs up to them, lines and a launching ring on the floor, a crane, and the
## biggest drone of all on its stand in the middle.
func _hangar() -> void:
	_walk_way(0.0, 8.6, w - 1.0, true)                              # along the south wall, its stairs in the west
	_walk_way(d - 2.3, 1.0, w - 8.6, false)                         # along the north wall, its stairs in the east
	var line_ := Kit.C(Kit.PLAIN, 0.60, 0.42, 0.05)
	for q in 2:                                                      # the lane the drones are wheeled out on
		_ibox(0.3, d * 0.5 - 4.3 + q * 8.5, 0.0, w - 3.0, d * 0.5 - 4.2 + q * 8.5, 0.006, line_, 1)
	var c := P(w * 0.5, d * 0.5, 0.0)
	for e: Array in [[3.4, 3.25, line_], [2.3, 2.2, Kit.C(Kit.PLAIN, 0.66, 0.63, 0.55)]]:
		for q in 40:
			var a0 := q * TAU / 40.0
			var a1 := (q + 1) * TAU / 40.0
			var up := Vector3(0, 0.007, 0)
			inn.face(c + up + Vector3(cos(a0), 0, sin(a0)) * float(e[0]), c + up + Vector3(cos(a1), 0, sin(a1)) * float(e[0]), c + up + Vector3(cos(a1), 0, sin(a1)) * float(e[1]), c + up + Vector3(cos(a0), 0, sin(a0)) * float(e[1]), e[2], Vector3.UP)
	# the big one, on trestles
	for s: float in [-0.85, 0.85]:
		inn.obox(Transform3D(Basis(), c + Vector3(s, 0.40, 0.0)), Vector3(0.12, 0.10, 1.9), Gear.YELLOW, 0)
		for z: float in [-0.8, 0.8]:
			inn.obox(Transform3D(Basis(), c + Vector3(s, 0.18, z)), Vector3(0.10, 0.36, 0.10), Gear.YELLOW, 0)
	Gear.drone(inn, Transform3D(Basis(Vector3.UP, PI * 0.5), c + Vector3(0, 0.42, 0)), 3.6)
	sol.cbox(c + Vector3(0, 0.55, 0), Vector3(1.9, 1.1, 1.5), 0.0, "metal")
	cover_boxes.append([c, Vector3(1.9, 1.1, 1.5), 0.0, nm])
	keep[0].append(Rect2(w * 0.5 - 3.6, d * 0.5 - 3.6, 7.2, 7.2))
	# a crane under the ceiling
	for v: float in [7.2, d - 7.2]:
		_ibox(1.0, v - 0.12, top - 1.0, w - 1.0, v + 0.12, top - 0.65, Gear.YELLOW)
	_ibox(w * 0.36, 7.2, top - 1.35, w * 0.36 + 0.5, d - 7.2, top - 1.0, Gear.YELLOW)
	var hk := P(w * 0.36 + 0.25, d * 0.42, top - 1.35)
	inn.box(hk.x - 0.4, hk.y - 0.4, hk.z - 0.35, hk.x + 0.4, hk.y, hk.z + 0.35, STEEL)
	inn.tube(hk, hk - Vector3(0, 2.6, 0), 0.02, 0.02, 5, Gear.DARK, false, false)
	inn.obox(Transform3D(Basis(), hk - Vector3(0, 2.7, 0)), Vector3(0.18, 0.28, 0.10), Gear.YELLOW, 0)


func _walk_way(v0: float, u0: float, u1: float, south: bool) -> void:
	var deep := 2.3
	var h := GALLERY
	_ibox(u0, v0, h - 0.10, u1, v0 + deep, h, GRATE, 0)
	for hh: float in [h - 0.30]:
		_ibox(u0, v0 + (deep - 0.12 if south else 0.0), hh, u1, v0 + (deep if south else 0.12), h - 0.10, Gear.YELLOW)
	sol.box(o.x + u0, z0 + h - 0.14, o.z - v0 - deep, o.x + u1, z0 + h, o.z - v0, "metal")
	var rail := v0 + (deep - 0.05 if south else 0.05)
	var n := roundi((u1 - u0) / 2.4)
	for q in n + 1:
		var u := lerpf(u0 + 0.05, u1 - 0.05, float(q) / n)
		_ibox(u - 0.025, rail - 0.025, h, u + 0.025, rail + 0.025, h + 1.02, Gear.YELLOW, 3)
		if q < n and q % 3 != 1:                                    # sheets of steel hung on the rail: good to duck behind
			_ibox(u + 0.10, rail - 0.03, h + 0.08, lerpf(u0, u1, float(q + 1) / n) - 0.10, rail + 0.03, h + 0.92, PLATE, 0)
		if q > 0 and q < n:                                         # brackets under it
			var wall_v := v0 if south else v0 + deep
			inn.tube(P(u, wall_v, h - 1.3), P(u, rail, h - 0.15), 0.045, 0.045, 6, STEEL, false, false)
		if q < n:
			posts.append({"pos": P(lerpf(u0, u1, (q + 0.5) / n), rail + (-0.62 if south else 0.62), h), "look": Vector3(0, 0, -1.0 if south else 1.0), "place": nm, "floor": 1, "kind": "window"})
	inn.tube(P(u0, rail, h + 1.03), P(u1, rail, h + 1.03), 0.028, 0.028, 6, Gear.YELLOW, true, true)
	sol.box(o.x + u0, z0 + h, o.z - rail - 0.03, o.x + u1, z0 + h + 1.05, o.z - rail + 0.03, "metal")
	var far := u1 if south else u0                                   # the end without stairs is railed off too
	_ibox(far - 0.03, v0, h + 0.98, far + 0.03, v0 + deep, h + 1.04, Gear.YELLOW)
	_ibox(far - 0.02, v0 + 0.05, h + 0.08, far + 0.02, v0 + deep - 0.05, h + 0.92, PLATE, 0)
	sol.box(o.x + far - 0.04, z0 + h, o.z - v0 - deep, o.x + far + 0.04, z0 + h + 1.05, o.z - v0, "metal")
	# the stairs: up along the wall, 1.5 m wide
	var run_ := 7.4
	var lo := u0 - run_ if south else u1 + run_
	var hi := u0 if south else u1
	var s0 := v0 + (0.0 if south else deep - 1.5)
	var s1 := s0 + 1.5
	var a := P(hi, s1, h)
	var b := P(hi, s0, h)
	var c := P(lo, s0, 0.0)
	var e := P(lo, s1, 0.0)
	Ground.draw_steps(inn, a, b, c, e, GRATE, 0.19, Gear.YELLOW)
	var dn := Vector3(0, -0.22, 0)
	inn.face(a + dn, b + dn, c, e, STEEL, Vector3.DOWN)
	sol.hull(PackedVector3Array([a, b, c, e, P(hi, s1, 0.0), P(hi, s0, 0.0)]), "metal")
	var open_v := s1 if south else s0
	inn.face(P(hi, open_v, h), P(lo, open_v, 0.0), P(lo, open_v, 0.0), P(hi, open_v, 0.0), PLATE, Vector3(0, 0, -1.0 if south else 1.0))
	inn.face(P(hi, s0, h - 0.1), P(hi, s1, h - 0.1), P(hi, s1, 0.0), P(hi, s0, 0.0), PLATE, Vector3(1.0 if south else -1.0, 0, 0))
	var up := Vector3(0, 0.98, 0)
	inn.tube(P(lo, open_v, 0.0) + up, P(hi, open_v, h) + up, 0.028, 0.028, 6, Gear.YELLOW, true, true)
	for q in 6:
		var t := (q + 0.3) / 6.0
		var p := P(lerpf(lo, hi, t), open_v, h * t)
		inn.tube(p, p + up, 0.018, 0.018, 5, Gear.YELLOW, false, false)
	var gap_ := v0 + 1.5 if south else v0                             # beside the head of the stairs the walkway is wider: close it
	_ibox(hi - 0.03, gap_, h + 0.98, hi + 0.03, gap_ + deep - 1.5, h + 1.04, Gear.YELLOW)
	_ibox(hi - 0.02, gap_ + 0.03, h + 0.08, hi + 0.02, gap_ + deep - 1.53, h + 0.92, PLATE, 0)
	sol.box(o.x + hi - 0.04, z0 + h, o.z - gap_ - deep + 1.5, o.x + hi + 0.04, z0 + h + 1.05, o.z - gap_, "metal")
	keep[0].append(Rect2(minf(lo, hi) - (1.4 if south else 0.0), s0 - 0.2, run_ + 1.4, 1.9))
