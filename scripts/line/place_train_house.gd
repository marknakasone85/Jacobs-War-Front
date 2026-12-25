extends "res://scripts/line/place_avalanche_house.gd"
## The houses of the snow village in level 11: dark timber frames with pale walls between them, very steep roofs with half a metre of
## snow (thatch under it on the farmhouses), windows of paper above and glass below, paper lamps, cloths over the shop doors with
## shapes on them that mean nothing. More keys for a house in the plan:
##   "timber": true   the dark frame on the walls     "thatch": true   a thick straw edge under the snow
##   "noren": true    cloths over the street doors     "lantern": [r, g, b]   paper lamps beside them, in this colour
## More rooms: tatami (a low table, a chest, a folding screen), irori (an open hearth in the floor), futon, silk (racks under the
## roof), tearoom, noodles, lanterns, dolls, sweets, fish, paper, forge, bath, waiting, signals (the levers), goods.

const INK := Color(0.055, 0.05, 0.05, 16 / 255.0)
const PAPER := Color(0.84, 0.79, 0.66, 16 / 255.0)
const BEAM := Color(0.155, 0.105, 0.072, 2 / 255.0)
const TEA := Color(0.24, 0.17, 0.11, 2 / 255.0)
const CEDAR := Color(0.50, 0.36, 0.23, 2 / 255.0)
const BRASS := Color(0.62, 0.44, 0.16, 7 / 255.0)
const FIRE := Color(1.0, 0.34, 0.08, 13 / 255.0)
const COAL := Color(0.05, 0.045, 0.045, 16 / 255.0)
const SOFT := [Color(0.50, 0.13, 0.10, 16 / 255.0), Color(0.12, 0.20, 0.36, 16 / 255.0), Color(0.42, 0.34, 0.16, 16 / 255.0), Color(0.16, 0.30, 0.22, 16 / 255.0), Color(0.36, 0.20, 0.34, 16 / 255.0)]


func make() -> void:
	super.make()
	if cfg.get("timber", false):
		_timber()
	if cfg.get("thatch", false):
		_thatch()
	if cfg.has("lantern") or cfg.get("noren", false):
		_street_side()


# ================================================================ outside
## Dark posts at every bay, beams at every floor.
func _timber() -> void:
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		var n := nu if side in ["S", "N"] else nv
		for i in n + 1:
			var a := clampf(ln * i / n, 0.09, ln - 0.09)
			fbox(shell, f, a - 0.09, a + 0.09, -0.05, floors * fh, -0.045, 0.0, BEAM, 3)
		for k in floors:
			var h := (k + 1) * fh
			fbox(shell, f, 0.0, ln, h - 0.20, h - 0.02, -0.055, 0.0, BEAM)
			for i in n:                                            # a rail at the height of the sills, where there's no door
				var e := _opening(k, side, i)
				if not e.is_empty() and e["kind"] in ["door", "wide", "gate", "balcony", "shop"]:
					continue
				var a0 := ln * i / n
				var a1 := ln * (i + 1) / n
				fbox(shell, f, a0, a1, k * fh + 0.76, k * fh + 0.86, -0.04, 0.0, BEAM)
				if e.is_empty():                                   # and a post in the middle of a blank bay
					fbox(shell, f, (a0 + a1) * 0.5 - 0.05, (a0 + a1) * 0.5 + 0.05, k * fh + 0.86, h - 0.2, -0.035, 0.0, BEAM, 3)


## Straw, a hand's breadth thick, all round under the snow.
func _thatch() -> void:
	var h := floors * fh
	var along_u: bool = cfg.get("ridge", "ns") == "ew"
	var span := d if along_u else w
	var ln := w if along_u else d
	var pitch := float(cfg.get("pitch", 0.80))
	var over := float(cfg.get("eaves", 0.95)) + 0.05
	var past := float(cfg.get("past", 1.15)) + 0.04
	var straw := Kit.C(Kit.BURLAP, 0.46, 0.36, 0.22)
	var dark := Kit.C(Kit.BURLAP, 0.27, 0.21, 0.14)
	var pt := func(a: float, b: float, hh: float) -> Vector3:
		return P(a, b, hh) if along_u else P(b, a, hh)
	var th := 0.40
	var slope := sqrt(1.0 + pitch * pitch)
	var ridge := h + span * 0.5 * pitch
	for s in 2:
		var eave := -over if s == 0 else span + over
		var into := 1.0 if s == 0 else -1.0
		var up := func(t: float, dn: float) -> Vector2:           # a point t metres in from the eave, dn under the boards
			return Vector2(eave + into * t, h - over * pitch + t * pitch - dn * slope)
		var out := (pt.call(0, -into, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)
		var a: Vector2 = up.call(0.0, 0.0)
		var b: Vector2 = up.call(0.05, th)
		var c: Vector2 = up.call(0.55, th * 0.55)
		shell.day = Vector2(0.85, 0)
		shell.face(pt.call(-past, a.x, a.y), pt.call(ln + past, a.x, a.y), pt.call(ln + past, b.x, b.y), pt.call(-past, b.x, b.y), straw, out)
		shell.day = Vector2(0.6, 0)
		shell.face(pt.call(-past, b.x, b.y), pt.call(ln + past, b.x, b.y), pt.call(ln + past, c.x, c.y), pt.call(-past, c.x, c.y), dark, Vector3.DOWN)
		for e: float in [-past, ln + past]:                        # and up both gables
			var away := ((pt.call(1, 0, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)) * signf(e)
			var inw := -signf(e) * 0.42
			shell.day = Vector2(0.9, 0)
			shell.face(pt.call(e, a.x, a.y), pt.call(e, span * 0.5, ridge), pt.call(e, span * 0.5, ridge - th * slope), pt.call(e, b.x, b.y), straw, away)
			shell.day = Vector2(0.55, 0)
			shell.face(pt.call(e, b.x, b.y), pt.call(e, span * 0.5, ridge - th * slope), pt.call(e + inw, span * 0.5, ridge - th * slope * 0.7), pt.call(e + inw, b.x, b.y + 0.1), dark, Vector3.DOWN - away * 0.2)
	shell.day = Vector2(1, 0)
	var top := ridge + 0.16 + float(cfg.get("snow", 0.4)) * 0.62
	var nb := maxi(3, roundi(ln / 1.5))                            # crossed poles along the ridge
	for q in nb:
		var a := lerpf(0.2, ln - 0.2, float(q) / (nb - 1))
		for s: float in [-1.0, 1.0]:
			shell.tube(pt.call(a, span * 0.5 + s * 0.62, top - 0.62 * pitch * 0.9), pt.call(a, span * 0.5 - s * 0.30, top + 0.42), 0.055, 0.045, 5, BEAM, false, true)


func _street_side() -> void:
	var side := str(cfg.get("face", "S"))
	var f := _frame(side)
	var done := false
	for e: Dictionary in openings[0]:
		if e["side"] != side or not e["kind"] in ["door", "wide"]:
			continue
		var c := float(e["at"])
		var hw := float(e["w"]) * 0.5
		if cfg.get("noren", false):
			_noren(f, c, hw, minf(2.42 if e["kind"] == "wide" else 2.24, fh - 0.42), Rooms.colour(cfg.get("lantern", [0.12, 0.20, 0.36])))
		if cfg.has("lantern"):
			for s: float in ([-1.0, 1.0] if e["kind"] == "wide" or not done else [1.0]):
				var a := clampf(c + s * (hw + 0.42), 0.2, w - 0.2)
				_paper_lamp(fp(f, a, 2.28, -0.42), 0.17, 0.52, Rooms.colour(cfg["lantern"]))
				fbox(det, f, a - 0.02, a + 0.02, 2.66, 2.70, -0.46, 0.0, BEAM)
			if not done:
				lamps_real.append([fp(f, c, 2.2, -1.2), 1.5, 8.0, Color(1.0, 0.60, 0.30)])
			done = true


static func glow(r: float, g_: float, b: float, how: float) -> Color:
	return Color(minf(r * how, 1.0), minf(g_ * how, 1.0), minf(b * how, 1.0), 13 / 255.0)


## A lamp of paper: a barrel of light with dark hoops.
func _paper_lamp(p: Vector3, r: float, h: float, col: Color) -> void:
	var end := glow(col.r, col.g, col.b, 0.50)
	var mid := glow(0.95, 0.52, 0.22, 0.66) if col.g > 0.3 else glow(0.95, 0.20, 0.08, 0.60)
	det.tube(p - Vector3(0, h * 0.5, 0), p - Vector3(0, h * 0.28, 0), r * 0.72, r, 10, end, false, false)
	det.tube(p - Vector3(0, h * 0.28, 0), p + Vector3(0, h * 0.28, 0), r, r, 10, mid, false, false)
	det.tube(p + Vector3(0, h * 0.28, 0), p + Vector3(0, h * 0.5, 0), r, r * 0.72, 10, end, false, false)
	for s: float in [-0.5, 0.5]:
		det.tube(p + Vector3(0, h * s - 0.02, 0), p + Vector3(0, h * s + 0.02, 0), r * 0.76, r * 0.76, 10, INK, true, true)
	det.tube(p + Vector3(0, h * 0.5, 0), p + Vector3(0, h * 0.5 + 0.16, 0), 0.008, 0.008, 3, INK, false, false)
	det.dome(p + Vector3(0, h * 0.52, 0), Vector3(r * 0.85, 0.07, r * 0.85), 8, 2, Snow.WHITE)


## Strips of cloth hanging from a rod over a door, with a ring, waves and a dot on them: no letters of anybody's.
func _noren(f: Dictionary, c: float, hw: float, top: float, col: Color) -> void:
	var N: Vector3 = f["N"]
	var A: Vector3 = f["A"]
	det.tube(fp(f, c - hw - 0.1, top - 0.02, -0.12), fp(f, c + hw + 0.1, top - 0.02, -0.12), 0.018, 0.018, 6, CEDAR, true, true)
	var n := maxi(3, roundi(hw * 2.0 / 0.42))
	var cloth := Kit.C(Kit.CLOTH, col.r * 0.62, col.g * 0.62, col.b * 0.62) if col.g < 0.3 else Kit.C(Kit.CLOTH, 0.10, 0.17, 0.30)
	for q in n:
		var a0 := c - hw + (q + 0.03) * hw * 2.0 / n
		var a1 := c - hw + (q + 0.97) * hw * 2.0 / n
		det.hanging(fp(f, a0, top - 0.03, -0.12), fp(f, a1, top - 0.03, -0.12), Vector3(0, -0.60, 0), cloth, 1)
		var m := fp(f, (a0 + a1) * 0.5, top - 0.13, -0.135)        # (up near the rod, where the cloth hardly moves)
		match q % 3:
			0:
				for t in 12:
					var u0 := A * cos(t * TAU / 12.0) + Vector3.UP * sin(t * TAU / 12.0)
					var u1 := A * cos((t + 1) * TAU / 12.0) + Vector3.UP * sin((t + 1) * TAU / 12.0)
					det.face(m + u0 * 0.085, m + u1 * 0.085, m + u1 * 0.06, m + u0 * 0.06, PAPER, N)
			1:
				for t in 3:
					det.obox(Transform3D(Basis(A, Vector3.UP, A.cross(Vector3.UP)), m + Vector3(0, 0.055 - t * 0.055, 0)), Vector3(0.20 - t * 0.04, 0.022, 0.004), PAPER, 0)
			2:
				det.tube(m, m + N * 0.004, 0.07, 0.07, 10, PAPER, false, true)


# ================================================================ inside
func _furnish_more(k: int, r: Dictionary) -> void:
	match str(r.get("role", "")):
		"tatami":
			_mats(k, r)
			_low_table(r, 3)
			_screen(r)
			_tansu(r)
			_tansu(r)
			_picture(k, r)
		"irori":
			_mats(k, r)
			_hearth(k, r)
			_tansu(r)
			_piece(r, "rack")
			_piece(r, "barrels")
		"futon":
			_mats(k, r)
			for q in (3 if _area(r) > 22.0 else 2):
				_futon(r)
			_tansu(r)
			_screen(r)
			_picture(k, r)
		"silk":
			for q in 6:
				if place(r, 2.0, 0.7, "wall"):
					_trays()
			for e: String in ["sacks", "crates", "crates"]:
				_piece(r, e)
		"tearoom":
			_mats(k, r)
			if place(r, 2.4, 0.66, "wall"):
				_counter(2.4, 0)
			for q in 4:
				_low_table(r, 4)
			_screen(r)
		"noodles":
			if place(r, 3.2, 0.7, "mid"):
				_counter(3.2, 1)
			for q in 3:
				if place(r, 1.3, 1.3, "mid"):
					Rooms._table(self, 0.65, 0.65, false)
			_piece(r, "stove")
			_piece(r, "rack")
		"lanterns":
			if place(r, 2.2, 0.66, "mid"):
				_counter(2.2, 2)
			for q in 4:
				if place(r, 1.9, 0.4, "wall"):
					_shelf_of(0)
			_hang_lamps(k, r)
		"dolls":
			if place(r, 2.2, 0.66, "mid"):
				_counter(2.2, 2)
			for q in 4:
				if place(r, 1.9, 0.4, "wall"):
					_shelf_of(1)
			_kites(k, r)
		"sweets":
			if place(r, 2.6, 0.66, "mid"):
				_counter(2.6, 3)
			for q in 3:
				if place(r, 1.9, 0.4, "wall"):
					_shelf_of(2)
			if place(r, 1.3, 1.3, "mid"):
				Rooms._table(self, 0.65, 0.65, true)
		"fish":
			if place(r, 2.8, 0.8, "mid"):
				_counter(2.8, 4)
			for q in 2:
				if place(r, 2.0, 0.5, "wall"):
					_fish_rack()
			_piece(r, "barrels")
			_piece(r, "barrels")
		"paper":
			for q in 4:
				if place(r, 2.2, 0.5, "wall"):
					_sheets()
			if place(r, 2.0, 0.9, "mid"):
				_vat()
			_piece(r, "worktable")
		"forge":
			if place(r, 2.0, 1.2, "wall"):
				_forge()
			if place(r, 0.9, 0.7, "mid"):
				_anvil()
			for e: String in ["worktable", "rack", "barrels", "crates"]:
				_piece(r, e)
		"bath":
			if place(r, 2.6, 1.7, "mid") or place(r, 1.9, 1.4, "wall"):
				_tub()
			for e: String in ["bench", "bench", "locker"]:
				_piece(r, e)
			_tansu(r)
		"waiting":
			_waiting(k, r)
		"signals":
			_signals(k, r)
		"goods":
			for e: String in ["crates", "sacks", "crates", "barrels", "rack", "crates", "planks", "sacks", "rack", "crates", "barrels", "rack", "crates", "sacks"]:
				_piece(r, e)
			for q in 3:
				if place(r, 1.7, 1.1, "mid"):
					_pallet()
		_: super._furnish_more(k, r)


func _area(r: Dictionary) -> float:
	return (float(r["u1"]) - float(r["u0"])) * (float(r["v1"]) - float(r["v0"]))


func _piece(r: Dictionary, e: String) -> bool:
	var s: Array = Rooms.SIZE[e]
	if place(r, s[0], s[1], s[2]):
		Rooms._draw(self, e, r)
		return true
	return false


## A point of the piece being drawn, in the world.
func ip(a: float, b: float, h: float) -> Vector3:
	var p := _uv(a, b)
	return P(p.x, p.y, it_h + h)


## Straw mats on the floor: dark cloth edges, laid in the old pattern.
func _mats(k: int, r: Dictionary) -> void:
	var u0 := float(r["u0"])
	var v0 := float(r["v0"])
	var u1 := float(r["u1"])
	var v1 := float(r["v1"])
	var h := k * fh + 0.004
	var line := Kit.C(Kit.PLAIN, 0.17, 0.20, 0.13)
	var flat := 1 | 4 | 8 | 16 | 32
	var across := maxi(1, roundi((u1 - u0) / 1.8))
	var deep := maxi(1, roundi((v1 - v0) / 0.9))
	for q in deep:
		var a := lerpf(v0, v1, float(q) / deep)
		var b := lerpf(v0, v1, float(q + 1) / deep)
		if q > 0:
			_ibox(u0, a - 0.014, h - 0.003, u1, a + 0.014, h, line, flat)
		for e in across + 1:
			var u := lerpf(u0, u1, (e + (0.5 if q % 2 else 0.0)) / across)
			if u > u0 + 0.05 and u < u1 - 0.05:
				_ibox(u - 0.014, a, h - 0.003, u + 0.014, b, h, line, flat)


func _low_table(r: Dictionary, cushions: int) -> void:
	if not place(r, 1.3, 0.9, "mid"):
		return
	ib(0.0, 0.0, 0.29, 1.3, 0.9, 0.35, TEA, 0)
	for e: Vector2 in [Vector2(0.08, 0.08), Vector2(1.14, 0.08), Vector2(0.08, 0.74), Vector2(1.14, 0.74)]:
		ib(e.x, e.y, 0.0, e.x + 0.08, e.y + 0.08, 0.29, TEA, 3)
	ic(0.65, 0.45, 0.35, 0.50, 0.09, 0.07, 9, Kit.C(Kit.PLAIN, 0.14, 0.24, 0.24))
	ic(0.65, 0.45, 0.50, 0.53, 0.05, 0.02, 7, Kit.C(Kit.PLAIN, 0.10, 0.18, 0.18))
	for q in cushions:
		var p: Vector2 = [Vector2(0.3, -0.32), Vector2(1.0, 1.22), Vector2(0.3, 1.22), Vector2(1.0, -0.32)][q % 4]
		ib(p.x - 0.24, p.y - 0.24, 0.0, p.x + 0.24, p.y + 0.24, 0.07, SOFT[(q + int(r["i"])) % SOFT.size()])
		var cup: Vector2 = [Vector2(0.3, 0.14), Vector2(1.0, 0.76), Vector2(0.3, 0.76), Vector2(1.0, 0.14)][q % 4]
		ic(cup.x, cup.y, 0.35, 0.42, 0.028, 0.036, 7, PAPER)
	isol(0.0, 0.0, 1.3, 0.9, 0.35)


func _futon(r: Dictionary) -> void:
	if not place(r, 1.05, 2.05, "wall"):
		return
	ib(0.0, 0.0, 0.0, 1.05, 2.05, 0.11, Rooms.LINEN)
	ib(-0.03, 0.55, 0.10, 1.08, 2.08, 0.24, SOFT[rng.randi() % SOFT.size()])
	ib(-0.03, 0.55, 0.235, 1.08, 0.80, 0.25, Rooms.LINEN)
	ib(0.27, 0.10, 0.11, 0.78, 0.42, 0.23, Kit.C(Kit.PLAIN, 0.82, 0.80, 0.74))


## A chest with iron handles and little drawers, something on top.
func _tansu(r: Dictionary) -> void:
	if not place(r, 1.15, 0.46, "wall"):
		return
	var tall := rng.randf_range(0.92, 1.2)
	ib(0.0, 0.0, 0.0, 1.15, 0.44, tall, Kit.C(Kit.WOOD, 0.34, 0.185, 0.10))
	ib(-0.02, 0.0, tall, 1.17, 0.46, tall + 0.03, TEA)
	for q in 3:
		var h := 0.05 + q * tall / 3.0
		for s in 2:
			ib(0.04 + s * 0.55, 0.44, h, 0.54 + s * 0.55, 0.452, h + tall / 3.0 - 0.05, Kit.C(Kit.WOOD, 0.41, 0.23, 0.13))
			ib(0.25 + s * 0.55, 0.452, h + tall / 6.0 - 0.03, 0.33 + s * 0.55, 0.466, h + tall / 6.0 + 0.01, Rooms.IRON)
	if rng.randf() < 0.6:                                          # a branch with red berries in a blue pot
		ic(0.3, 0.22, tall + 0.03, tall + 0.33, 0.07, 0.10, 9, Kit.C(Kit.PLAIN, 0.12, 0.26, 0.40))
		for q in 4:
			var tip := ip(0.3 + sin(q * 1.7) * 0.18, 0.22 + cos(q * 2.3) * 0.10, tall + 0.75 + q * 0.06)
			inn.tube(ip(0.3, 0.22, tall + 0.3), tip, 0.008, 0.005, 4, BEAM)
			inn.dome(tip, Vector3(0.035, 0.03, 0.035), 6, 2, Kit.C(Kit.PLAIN, 0.70, 0.12, 0.16), -1.2)
	else:
		_little_lamp(0.6, 0.22, tall + 0.03)
	isol(0.0, 0.0, 1.15, 0.46, tall + 0.03, "wood", true)


## A square lamp of paper and wood that stands on things.
func _little_lamp(a: float, b: float, h: float) -> void:
	ib(a - 0.10, b - 0.10, h + 0.03, a + 0.10, b + 0.10, h + 0.36, Kit.C(Kit.GLOW, 0.62, 0.37, 0.17))
	for e: Vector2 in [Vector2(-0.11, -0.11), Vector2(0.09, -0.11), Vector2(-0.11, 0.09), Vector2(0.09, 0.09)]:
		ib(a + e.x, b + e.y, h, a + e.x + 0.02, b + e.y + 0.02, h + 0.38, INK, 3)
	ib(a - 0.12, b - 0.12, h + 0.36, a + 0.12, b + 0.12, h + 0.39, INK, 0)


## A folding screen with mountains and a red sun painted across it.
func _screen(r: Dictionary) -> void:
	if not place(r, 2.0, 0.42, "wall"):
		return
	var up := Vector3(0, 1.62, 0)
	for q in 4:
		var p := ip(q * 0.5, 0.08 if q % 2 == 0 else 0.36, 0.0)
		var s := ip((q + 1) * 0.5, 0.36 if q % 2 == 0 else 0.08, 0.0)
		var n := (s - p).cross(Vector3.UP).normalized()
		var h0 := 0.45 + 0.25 * sin(q * 1.9)
		var h1 := 0.45 + 0.25 * sin((q + 1) * 1.9)
		for sd: float in [-1.0, 1.0]:
			var a := p + n * sd * 0.012
			var b := s + n * sd * 0.012
			inn.face(a + up, b + up, b, a, Kit.C(Kit.PLAIN, 0.72, 0.62, 0.40), n * sd)
			a += n * sd * 0.004
			b += n * sd * 0.004
			inn.face(a + Vector3(0, h0, 0), b + Vector3(0, h1, 0), b + Vector3(0, 0.1, 0), a + Vector3(0, 0.1, 0), Kit.C(Kit.PLAIN, 0.20, 0.30, 0.36), n * sd)
			a += n * sd * 0.002
			b += n * sd * 0.002
			inn.tri(a.lerp(b, 0.1) + Vector3(0, h0 - 0.08, 0), a.lerp(b, 0.55) + Vector3(0, h0 + 0.42, 0), a.lerp(b, 0.95) + Vector3(0, h1 - 0.08, 0), n * sd, Kit.C(Kit.PLAIN, 0.80, 0.80, 0.78))
			if q == 1:
				var m := a.lerp(b, 0.6) + Vector3(0, 1.22, 0)
				inn.tube(m, m + n * sd * 0.006, 0.13, 0.13, 14, Kit.C(Kit.PLAIN, 0.66, 0.10, 0.07), false, true)
		for e: Vector3 in [p, s]:
			inn.tube(e, e + up + Vector3(0, 0.03, 0), 0.018, 0.018, 5, INK)
	isol(0.0, 0.05, 2.0, 0.4, 1.62, "wood", true)


## The open hearth in the middle of the floor: a frame, ash, embers, a kettle on a rod.
func _hearth(k: int, r: Dictionary) -> void:
	if not place(r, 1.5, 1.5, "mid"):
		return
	ib(0.0, 0.0, 0.0, 1.5, 0.16, 0.12, TEA, 1)
	ib(0.0, 1.34, 0.0, 1.5, 1.5, 0.12, TEA, 1)
	ib(0.0, 0.16, 0.0, 0.16, 1.34, 0.12, TEA, 1)
	ib(1.34, 0.16, 0.0, 1.5, 1.34, 0.12, TEA, 1)
	ib(0.16, 0.16, 0.0, 1.34, 1.34, 0.05, Kit.C(Kit.PLAIN, 0.40, 0.385, 0.37))
	for q in 7:
		var t := q * 2.4
		inn.tube(ip(0.75 + cos(t) * 0.16, 0.75 + sin(t) * 0.16, 0.07), ip(0.75 + cos(t + 2.6) * 0.20, 0.75 + sin(t + 2.6) * 0.20, 0.13), 0.035, 0.03, 6, FIRE if q % 2 else COAL, true, true)
	inn.tube(ip(0.75, 0.75, 0.62), ip(0.75, 0.75, fh - SLAB), 0.018, 0.018, 5, Rooms.IRON, false, false)
	inn.dome(ip(0.75, 0.75, 0.40), Vector3(0.19, 0.17, 0.19), 12, 6, Rooms.IRON, -PI * 0.5)
	inn.tube(ip(0.91, 0.75, 0.44), ip(1.06, 0.75, 0.54), 0.03, 0.018, 6, Rooms.IRON)
	for q in 4:
		var a: Vector2 = [Vector2(0.75, -0.36), Vector2(0.75, 1.86), Vector2(-0.36, 0.75), Vector2(1.86, 0.75)][q]
		ib(a.x - 0.25, a.y - 0.25, 0.0, a.x + 0.25, a.y + 0.25, 0.07, SOFT[(q + 1) % SOFT.size()])
	isol(0.0, 0.0, 1.5, 1.5, 0.12)
	lamps_real.append([ip(0.75, 0.75, 0.55), 1.0, 6.0, Color(1.0, 0.45, 0.18)])


## A painting on paper hanging from the wall: a mountain with snow on it.
func _picture(k: int, r: Dictionary) -> void:
	var u := (float(r["u0"]) + float(r["u1"])) * 0.5
	for e: Array in [[float(r["v1"]) - 0.012, 1.0], [float(r["v0"]) + 0.012, -1.0]]:
		var v: float = e[0]
		var N := Vector3(0, 0, float(e[1]))                          # (+Z is south: from the north wall into the room)
		var rc := Rect2(u - 0.5, v - 0.3, 1.0, 0.6)
		if (keep[k] as Array).any(func(q: Rect2) -> bool: return q.intersects(rc)):
			continue
		var c := P(u, v, k * fh + 1.55)
		var sheet := func(hx: float, hy: float, dp: float, col: Color) -> void:
			inn.face(c + Vector3(-hx, hy, 0) + N * dp, c + Vector3(hx, hy, 0) + N * dp, c + Vector3(hx, -hy, 0) + N * dp, c + Vector3(-hx, -hy, 0) + N * dp, col, N)
		sheet.call(0.30, 0.62, 0.004, Kit.C(Kit.PLAIN, 0.36, 0.25, 0.14))
		sheet.call(0.23, 0.48, 0.008, PAPER)
		inn.tri(c + Vector3(-0.2, -0.3, 0) + N * 0.011, c + Vector3(0.02, 0.18, 0) + N * 0.011, c + Vector3(0.2, -0.3, 0) + N * 0.011, N, Kit.C(Kit.PLAIN, 0.22, 0.27, 0.32))
		inn.tri(c + Vector3(-0.055, 0.02, 0) + N * 0.014, c + Vector3(0.02, 0.18, 0) + N * 0.014, c + Vector3(0.085, 0.02, 0) + N * 0.014, N, Kit.C(Kit.PLAIN, 0.86, 0.86, 0.84))
		for s: float in [-0.62, 0.62]:
			inn.tube(c + Vector3(-0.31, s, 0) + N * 0.015, c + Vector3(0.31, s, 0) + N * 0.015, 0.018, 0.018, 6, INK, true, true)
		return


## Flat baskets on racks, up under the roof.
func _trays() -> void:
	for q in 2:
		for s in 2:
			ib(q * 1.94, s * 0.62, 0.0, q * 1.94 + 0.06, s * 0.62 + 0.06, 1.85, CEDAR, 3)
	for q in 6:
		ib(0.03, 0.04, 0.22 + q * 0.29, 1.97, 0.64, 0.25 + q * 0.29, Kit.C(Kit.BURLAP, 0.50, 0.40, 0.24), 0)
		if q % 2 == 0:
			for e in 9:
				inn.dome(ip(0.16 + e * 0.21, 0.2 + (e % 3) * 0.12, 0.27 + q * 0.29), Vector3(0.05, 0.035, 0.035), 6, 2, Kit.C(Kit.PLAIN, 0.84, 0.82, 0.74), -0.6)
	isol(0.0, 0.0, 2.0, 0.68, 1.85, "wood", true)


## A shop counter. what: 0 tea things, 1 noodle pots, 2 a till and paper, 3 sweets in jars, 4 fish on ice.
func _counter(ln: float, what: int) -> void:
	ib(0.0, 0.06, 0.0, ln, 0.60, 0.92, Kit.C(Kit.WOOD, 0.42, 0.285, 0.175))
	ib(-0.04, 0.0, 0.92, ln + 0.04, 0.66, 0.98, TEA, 0)
	var n := int(ln / 0.42)
	for q in n:
		var a := 0.2 + q * 0.42
		match what:
			0:
				ic(a, 0.3, 0.98, 1.16, 0.06, 0.08, 8, Kit.C(Kit.PLAIN, 0.16, 0.24, 0.20) if q % 2 else Kit.C(Kit.PLAIN, 0.44, 0.30, 0.18))
			1:
				if q % 3 == 0:
					ic(a + 0.1, 0.32, 0.98, 1.30, 0.17, 0.18, 12, Kit.C(Kit.METAL, 0.42, 0.42, 0.42))
				else:
					for e in 3:
						ic(a, 0.22, 0.98 + e * 0.06, 1.05 + e * 0.06, 0.05, 0.09, 9, SOFT[1] if e % 2 else PAPER)
			2:
				if q == 0:
					ib(a - 0.1, 0.15, 0.98, a + 0.25, 0.45, 1.20, Kit.C(Kit.METAL, 0.16, 0.14, 0.12))
				else:
					ib(a, 0.15, 0.98, a + 0.26, 0.45, 1.02 + 0.03 * (q % 3), SOFT[q % SOFT.size()])
			3:
				ic(a, 0.30, 0.98, 1.24, 0.09, 0.09, 10, [Kit.C(Kit.PLAIN, 0.82, 0.42, 0.50), Kit.C(Kit.PLAIN, 0.42, 0.62, 0.36), Kit.C(Kit.PLAIN, 0.86, 0.78, 0.54), Kit.C(Kit.PLAIN, 0.60, 0.20, 0.16)][q % 4])
				ic(a, 0.30, 1.24, 1.28, 0.095, 0.06, 10, TEA)
			4:
				ib(a - 0.18, 0.08, 0.98, a + 0.20, 0.58, 1.03, Kit.C(Kit.PLAIN, 0.70, 0.78, 0.84))
				for e in 3:
					inn.dome(ip(a, 0.18 + e * 0.15, 1.05), Vector3(0.12, 0.03, 0.05), 7, 2, Kit.C(Kit.METAL, 0.42, 0.46, 0.50) if e % 2 else Kit.C(Kit.PLAIN, 0.62, 0.26, 0.18), -0.7)
	isol(0.0, 0.0, ln, 0.66, 0.98, "wood", true)


## A shelf full of: 0 paper lamps, 1 wooden dolls, 2 boxes of sweets.
func _shelf_of(what: int) -> void:
	for a: float in [0.0, 1.86]:
		ib(a, 0.0, 0.0, a + 0.04, 0.38, 2.0, TEA, 3)
	var lamps := [Color(0.80, 0.30, 0.14), Color(0.70, 0.44, 0.20), Color(0.30, 0.42, 0.62), Color(0.62, 0.50, 0.30), Color(0.56, 0.24, 0.36)]
	for s in 4:
		var h := 0.18 + s * 0.44
		ib(0.0, 0.0, h, 1.9, 0.38, h + 0.03, TEA, 0)
		var n := 5 if what == 0 else 7
		for q in n:
			var a := 0.18 + q * 1.56 / (n - 1)
			match what:
				0:
					var c: Color = lamps[(q + s) % 5]
					ic(a, 0.2, h + 0.05, h + 0.34, 0.11, 0.11, 9, glow(c.r, c.g, c.b, 0.7) if (q * 3 + s) % 4 < 2 else Kit.CK(Kit.PLAIN, c))
					ic(a, 0.2, h + 0.34, h + 0.37, 0.08, 0.08, 9, INK)
				1:
					var tall := 0.17 + 0.04 * ((q + s) % 3)
					ic(a, 0.2, h + 0.03, h + 0.03 + tall, 0.055, 0.045, 8, SOFT[(q * 2 + s) % SOFT.size()])
					inn.dome(ip(a, 0.2, h + 0.07 + tall), Vector3(0.055, 0.06, 0.055), 8, 4, Kit.C(Kit.PLAIN, 0.80, 0.66, 0.48), -PI * 0.5)
					inn.dome(ip(a, 0.2, h + 0.085 + tall), Vector3(0.058, 0.055, 0.058), 8, 2, INK, 0.2)
				2:
					ib(a - 0.09, 0.08, h + 0.03, a + 0.09, 0.32, h + 0.13 + 0.05 * (q % 3), SOFT[(q + s * 2) % SOFT.size()])
	isol(0.0, 0.0, 1.9, 0.4, 1.95, "wood", true)


func _hang_lamps(k: int, r: Dictionary) -> void:
	var was := det
	det = inn                                                      # (_paper_lamp draws into det)
	for q in 7:
		var u := lerpf(float(r["u0"]) + 0.5, float(r["u1"]) - 0.5, fposmod(q * 0.618, 1.0))
		var v := lerpf(float(r["v0"]) + 0.5, float(r["v1"]) - 0.5, (q + 0.5) / 7.0)
		_paper_lamp(P(u, v, (k + 1) * fh - SLAB - 0.42), 0.13, 0.34, [Color(0.62, 0.10, 0.06), Color(0.80, 0.42, 0.10)][q % 2])
	det = was


func _kites(k: int, r: Dictionary) -> void:
	for q in 4:
		var u := lerpf(float(r["u0"]) + 0.7, float(r["u1"]) - 0.7, fposmod(q * 0.618 + 0.2, 1.0))
		var v := lerpf(float(r["v0"]) + 0.6, float(r["v1"]) - 0.6, (q + 0.5) / 4.0)
		var bs := Basis(Vector3.UP, q * 1.3) * Basis(Vector3.RIGHT, 1.2)
		var c := P(u, v, (k + 1) * fh - SLAB - 0.26)
		for e: Array in [[0.62, 0.74, 0.0, SOFT[q % SOFT.size()]], [0.44, 0.44, 0.008, PAPER], [0.20, 0.20, 0.016, SOFT[(q + 1) % SOFT.size()]]]:
			inn.obox(Transform3D(bs, c + bs.z * float(e[2])), Vector3(e[0], e[1], 0.012), e[3], 0)


func _fish_rack() -> void:
	ib(0.0, 0.2, 1.75, 2.0, 0.27, 1.82, CEDAR, 0)
	for a: float in [0.0, 1.94]:
		ib(a, 0.2, 0.0, a + 0.06, 0.27, 1.75, CEDAR, 3)
	for q in 9:
		inn.dome(ip(0.15 + q * 0.21, 0.23, 1.48), Vector3(0.045, 0.24, 0.03), 7, 5, Kit.C(Kit.METAL, 0.46, 0.42, 0.38) if q % 2 else Kit.C(Kit.PLAIN, 0.56, 0.30, 0.20), -PI * 0.5)
	ib(0.2, 0.05, 0.0, 1.8, 0.45, 0.35, Kit.C(Kit.WOOD, 0.44, 0.34, 0.22))
	isol(0.0, 0.05, 2.0, 0.45, 1.8, "wood", true)


## Big sheets of new paper drying on boards that lean on the wall.
func _sheets() -> void:
	for q in 3:
		var a := q * 0.74
		var t := ip(a, 0.06, 1.8)
		var u := ip(a + 0.68, 0.06, 1.8)
		var p := ip(a, 0.34, 0.0)
		var s := ip(a + 0.68, 0.34, 0.0)
		var out := (p - t) * Vector3(1, 0, 1)
		inn.face(t, u, s, p, CEDAR, out + Vector3.UP * 0.05)
		var o_ := out.normalized() * 0.012
		inn.face(t.lerp(u, 0.08).lerp(p.lerp(s, 0.08), 0.06) + o_, t.lerp(u, 0.92).lerp(p.lerp(s, 0.92), 0.06) + o_, t.lerp(u, 0.92).lerp(p.lerp(s, 0.92), 0.68) + o_, t.lerp(u, 0.08).lerp(p.lerp(s, 0.08), 0.68) + o_, Kit.C(Kit.PLAIN, 0.86, 0.84, 0.77), out + Vector3.UP * 0.05)
	isol(0.0, 0.0, 2.2, 0.36, 1.7, "wood", true)


func _vat() -> void:
	ib(0.0, 0.0, 0.0, 2.0, 0.9, 0.80, CEDAR)
	ib(0.08, 0.08, 0.80, 1.92, 0.82, 0.805, Kit.C(Kit.METAL, 0.30, 0.36, 0.36))
	ib(-0.03, -0.03, 0.78, 2.03, 0.08, 0.86, TEA, 0)
	ib(-0.03, 0.82, 0.78, 2.03, 0.93, 0.86, TEA, 0)
	isol(0.0, 0.0, 2.0, 0.9, 0.86, "wood", true)


func _forge() -> void:
	var stone := Kit.C(Kit.MASONRY, 0.40, 0.38, 0.36)
	ib(0.0, 0.0, 0.0, 2.0, 1.2, 0.72, stone)
	ib(0.35, 0.25, 0.72, 1.35, 1.0, 0.80, COAL)
	for q in 9:
		inn.dome(ip(0.5 + (q % 3) * 0.28, 0.4 + (q / 3) * 0.2, 0.79), Vector3(0.13, 0.08, 0.11), 6, 2, FIRE if q % 2 == 0 else COAL)
	ib(0.2, 0.0, 1.55, 1.5, 0.95, 1.75, Rooms.IRON)
	ib(0.55, 0.0, 1.75, 1.15, 0.5, fh - SLAB, stone)
	ib(1.5, 0.3, 0.72, 1.95, 1.0, 1.15, Kit.C(Kit.WOOD, 0.36, 0.24, 0.15))
	isol(0.0, 0.0, 2.0, 1.2, 0.85, "stone", true)
	isol(0.2, 0.0, 1.5, 0.95, 1.75, "metal", false, 1.55)
	lamps_real.append([ip(0.85, 1.0, 1.2), 1.2, 6.5, Color(1.0, 0.42, 0.14)])


func _anvil() -> void:
	var steel := Kit.C(Kit.METAL, 0.17, 0.17, 0.18)
	ic(0.45, 0.35, 0.0, 0.50, 0.24, 0.22, 10, Rooms.OAK)
	ib(0.15, 0.25, 0.50, 0.75, 0.45, 0.68, steel)
	ib(0.0, 0.29, 0.58, 0.15, 0.41, 0.67, steel)
	isol(0.1, 0.1, 0.8, 0.6, 0.68, "metal")


## A big tub of cedar full of hot water. Somebody has left a little yellow duck in it.
func _tub() -> void:
	var a := it_rect.size.x if it_rot % 2 == 0 else it_rect.size.y
	var b := it_rect.size.y if it_rot % 2 == 0 else it_rect.size.x
	ib(0.0, 0.0, 0.0, a, 0.08, 0.72, CEDAR, 0)
	ib(0.0, b - 0.08, 0.0, a, b, 0.72, CEDAR, 0)
	ib(0.0, 0.08, 0.0, 0.08, b - 0.08, 0.72, CEDAR, 0)
	ib(a - 0.08, 0.08, 0.0, a, b - 0.08, 0.72, CEDAR, 0)
	ib(0.08, 0.08, 0.55, a - 0.08, b - 0.08, 0.60, Kit.C(Kit.METAL, 0.16, 0.34, 0.36))
	var duck := Kit.C(Kit.PLAIN, 0.90, 0.68, 0.08)
	inn.dome(ip(a * 0.4, b * 0.5, 0.62), Vector3(0.065, 0.05, 0.05), 8, 3, duck, -0.5)
	inn.dome(ip(a * 0.4 + 0.045, b * 0.5, 0.69), Vector3(0.032, 0.032, 0.032), 7, 4, duck, -PI * 0.5)
	isol(0.0, 0.0, a, b, 0.72, "wood", true)


## Boxes on a pallet.
func _pallet() -> void:
	ib(0.0, 0.0, 0.0, 1.7, 1.1, 0.12, Rooms.LYING, 0)
	for q in 4:
		var s := rng.randf_range(0.44, 0.54)
		var a := 0.02 + (q % 2) * 0.85
		var b := 0.02 + (q / 2) * 0.55
		ib(a, b, 0.12, a + s * 1.5, b + s, 0.12 + s, [Rooms.PINE, Rooms.OAK, Kit.C(Kit.WOOD, 0.27, 0.30, 0.17)][q % 3])
	ib(0.3, 0.2, 0.6, 1.2, 0.85, 1.12, Rooms.PINE)
	isol(0.0, 0.0, 1.7, 1.1, 0.66, "wood", true)
	isol(0.3, 0.2, 1.2, 0.85, 1.12)


## The waiting room: rows of benches, a stove, a board with the lines on it, a clock that says a quarter to eight.
func _waiting(k: int, r: Dictionary) -> void:
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	var v0 := float(r["v0"])
	var v1 := float(r["v1"])
	var red := Kit.C(Kit.PLAIN, 0.42, 0.10, 0.07)
	for q in 6:
		var v := v0 + 1.7 + q * 2.4
		if v > v1 - 1.6:
			break
		if place_at(k, u1 - 5.2, v, 2.6, 1.0, 0, 0.7) or place_at(k, u1 - 4.4, v, 1.9, 1.0, 0, 0.7):
			var ln := it_rect.size.x
			for s in 2:
				var b0 := 0.0 if s == 0 else 0.56
				ib(0.0, b0, 0.40, ln, b0 + 0.44, 0.46, red, 0)
				for a: float in [0.08, ln - 0.16]:
					ib(a, b0 + 0.04, 0.0, a + 0.08, b0 + 0.40, 0.40, Rooms.IRON)
			ib(0.0, 0.44, 0.46, ln, 0.56, 0.96, TEA, 0)
			isol(0.0, 0.0, ln, 1.0, 0.94, "wood", true)
	if place(r, 1.1, 0.95, "wall"):
		_tiled_stove()
	for e: String in ["bench", "bench", "crates", "locker", "cabinet"]:
		_piece(r, e)
	var N := Vector3(0, 0, 1)
	var c := P(u0 + (u1 - u0) * 0.5, v1 - 0.012, k * fh + 2.45)        # the clock
	inn.tube(c, c + N * 0.05, 0.36, 0.36, 22, INK, false, true)
	inn.tube(c + N * 0.05, c + N * 0.06, 0.31, 0.31, 22, Kit.C(Kit.PLAIN, 0.84, 0.82, 0.76), false, true)
	for q in 12:
		var a := q * TAU / 12.0
		inn.obox(Transform3D(Basis(), c + Vector3(sin(a) * 0.26, cos(a) * 0.26, 0.064)), Vector3(0.025, 0.025, 0.008), INK, 0)
	for e: Array in [[(7.75 / 12.0) * TAU, 0.16, 0.018], [0.75 * TAU, 0.24, 0.012]]:
		inn.tube(c + N * 0.07, c + N * 0.07 + Vector3(sin(e[0]), cos(e[0]), 0) * float(e[1]), e[2], e[2], 5, INK, true, true)
	_line_board(P(u0 + 0.012, v1 - 1.6, k * fh + 1.75), Vector3(1, 0, 0), 1.6, 1.0)


## A board with railway lines on it: coloured lines and dots, no words.
func _line_board(c: Vector3, N: Vector3, wide: float, high: float) -> void:
	var A := Vector3.UP.cross(N).normalized()
	var bs := Basis(A, Vector3.UP, N)
	var put := func(a: float, b: float, sa: float, sb: float, dp: float, turn: float, col: Color) -> void:
		inn.obox(Transform3D(bs * Basis(Vector3(0, 0, 1), turn), c + A * a + Vector3(0, b, 0) + N * dp), Vector3(sa, sb, 0.008), col, 0)
	put.call(0.0, 0.0, wide + 0.12, high + 0.12, 0.010, 0.0, TEA)
	put.call(0.0, 0.0, wide, high, 0.016, 0.0, Kit.C(Kit.PLAIN, 0.80, 0.77, 0.68))
	var cols := [Kit.C(Kit.PLAIN, 0.62, 0.12, 0.09), Kit.C(Kit.PLAIN, 0.10, 0.28, 0.46), Kit.C(Kit.PLAIN, 0.14, 0.40, 0.24)]
	for q in 3:
		put.call(-wide * 0.16, high * (0.28 - q * 0.26), wide * 0.6, 0.03, 0.022, 0.12 * (q - 1), cols[q])
		put.call(wide * 0.28, high * (0.16 - q * 0.14), wide * 0.34, 0.03, 0.022, -0.45 + q * 0.42, cols[q])
		for e in 4:
			put.call(-wide * 0.42 + e * wide * 0.17, high * (0.28 - q * 0.26) + (e - 1.5) * 0.02 * (q - 1), 0.05, 0.05, 0.026, 0.0, INK)
	put.call(wide * 0.42, -high * 0.02, 0.13, 0.13, 0.028, 0.785, cols[0])


## The signal box upstairs: a row of tall levers under the windows (one of them red), a stove, a table with a lamp, a view.
func _signals(k: int, r: Dictionary) -> void:
	var h := k * fh
	var u0 := w - 1.16
	var v0 := 2.5
	var v1 := 5.7
	keep[k].append(Rect2(u0 - 1.3, v0 - 0.3, 2.4, v1 - v0 + 0.6))
	_ibox(u0, v0, h, u0 + 0.62, v1, h + 0.42, Kit.C(Kit.METAL, 0.13, 0.15, 0.16), 1)
	_ibox(u0 - 0.03, v0 - 0.03, h + 0.42, u0 + 0.65, v1 + 0.03, h + 0.47, BRASS, 0)
	var cols := [Kit.C(Kit.PLAIN, 0.10, 0.22, 0.42), Kit.C(Kit.PLAIN, 0.70, 0.56, 0.10), Kit.C(Kit.PLAIN, 0.10, 0.11, 0.12)]
	for q in 9:
		var mine := q == 4
		var foot := P(u0 + 0.31, lerpf(v0 + 0.22, v1 - 0.22, q / 8.0), h + 0.45)
		var top := foot + Vector3(-0.30 if mine else (0.16 if q % 3 else -0.22), 0.98, 0)
		var col: Color = Kit.C(Kit.PLAIN, 0.70, 0.07, 0.05) if mine else cols[q % 3]
		var fat := 0.028 if mine else 0.021
		inn.tube(foot, foot.lerp(top, 0.80), fat, fat * 0.85, 7, col)
		inn.tube(foot.lerp(top, 0.80), top, fat, fat, 8, Kit.C(Kit.METAL, 0.62, 0.62, 0.62), true, true)
		inn.box(foot.x + 0.18, foot.y + 0.001, foot.z - 0.06, foot.x + 0.27, foot.y + 0.06, foot.z + 0.06, col)
	sol.box(o.x + u0, z0 + h, o.z - v1, o.x + u0 + 0.62, z0 + h + 0.9, o.z - v0, "metal")
	cover_boxes.append([P(u0 + 0.31, (v0 + v1) * 0.5, h), Vector3(0.62, 0.9, v1 - v0), 0.0, nm])
	_piece(r, "table")
	if place(r, 1.1, 0.95, "wall"):
		_tiled_stove()
	_piece(r, "desk")
	_piece(r, "cabinet")
