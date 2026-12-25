extends "res://scripts/line/town_house.gd"
## The houses of the mountain village: everything town_house.gd does, under a steep roof with half a metre of snow on it, wooden
## balconies you can stand on, stacked firewood, icicles, tiled stoves. More keys for a house in the plan:
##   "ridge": "ns" (the gable looks at the valley) or "ew"      "pitch": 0.8 how steep      "eaves": 0.95 how far it hangs over
##   "decks": [1, 2]  floors with a wooden balcony along the street side (give it a door: "open": [[1, "S", 1, "door"]])
##   "firewood": [side, bay]        "paw": true  the rescue hut's sign        "fairy": true  little lamps along the balcony
## More rooms: "skis", "skishop", "tickets", "engine", "panorama" (a cafe along big windows), "rescue", and a stove in "living".

const Snow := preload("res://scripts/line/place_avalanche_look.gd")

const DECK := 1.36
const SKIS := [Color(0.62, 0.09, 0.07), Color(0.08, 0.24, 0.46), Color(0.78, 0.58, 0.08), Color(0.10, 0.36, 0.24), Color(0.76, 0.74, 0.70), Color(0.40, 0.12, 0.34)]


func make() -> void:
	super.make()
	for k: float in cfg.get("decks", []):
		_wood_balcony(str(cfg.get("face", "S")), int(k))
	if cfg.has("firewood"):
		_firewood(str(cfg["firewood"][0]), int(cfg["firewood"][1]))
	if cfg.get("paw", false):
		_paw(_frame(str(cfg.get("face", "S"))))
	var keep_inn := inn
	inn = things
	for k in floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			_furnish_more(k, r)
			inn.lit = null
	inn = keep_inn


## A big room has more than one lamp.
func _plan_rooms(k: int) -> Array:
	var walls := super._plan_rooms(k)
	for r: Dictionary in rooms[k]:
		var a := float(r["u1"]) - float(r["u0"])
		var b := float(r["v1"]) - float(r["v0"])
		if r["hall"] or not r["lit"] or a * b < 70.0:
			continue
		var l: Light = r["light"]
		var na := maxi(1, roundi(a / 5.2))
		var nb := maxi(1, roundi(b / 5.2))
		r["more"] = []
		l.lamps.clear()
		l.warm.clear()
		for i in na:
			for j in nb:
				var c := Vector2(float(r["u0"]) + a * (i + 0.5) / na, float(r["v0"]) + b * (j + 0.5) / nb)
				r["more"].append(c)
				l.lamps.append(P(c.x, c.y, (k + 1) * fh - SLAB - 0.45))
				l.warm.append(0.80)
		r["lamp"] = r["more"][0]
	return walls


func _lamp(k: int, r: Dictionary) -> void:
	if not r.has("more"):
		super._lamp(k, r)
		return
	for c: Vector2 in r["more"]:
		r["lamp"] = c
		super._lamp(k, r)


# ================================================================ the roof
func _gable_roof() -> void:
	var h := floors * fh
	var along_u: bool = cfg.get("ridge", "ns") == "ew"
	var span := d if along_u else w
	var ln := w if along_u else d
	var pitch := float(cfg.get("pitch", 0.80))
	var rise := span * 0.5 * pitch
	var over := float(cfg.get("eaves", 0.95))
	var past := float(cfg.get("past", 1.15))                        # over the gables
	var th := 0.16
	var under := Kit.C(Kit.BOARDS, 0.40, 0.29, 0.19)
	var beam := Kit.C(Kit.WOOD, 0.27, 0.185, 0.12)
	var pt := func(a: float, b: float, hh: float) -> Vector3:      # a along the ridge, b across
		return P(a, b, hh) if along_u else P(b, a, hh)
	var li := Light.new()
	li.base = 0.34
	for r: Dictionary in rooms[floors - 1]:                         # the lamps of the rooms below shine up into it
		if r["lit"]:
			var c: Vector2 = r["lamp"]
			li.lamps.append(P(c.x, c.y, floors * fh - 0.6))
			li.warm.append(0.8)
	var across := ((pt.call(0, 1, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3))
	var along_ := ((pt.call(1, 0, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3))
	var top := pt.call(0, span * 0.5, h + rise) as Vector3
	for s in 2:
		var out := across * (-1.0 if s == 0 else 1.0)
		var eave := -over if s == 0 else span + over
		var eh := h - over * pitch
		var a := pt.call(-past, eave, eh) as Vector3
		var b := pt.call(ln + past, eave, eh) as Vector3
		var c := pt.call(ln + past, span * 0.5, h + rise) as Vector3
		var e := pt.call(-past, span * 0.5, h + rise) as Vector3
		var up := Vector3(0, th, 0)
		shell.day = Snow.CLEAR
		shell.face(a, b, b + up, a + up, beam, out)
		for q: Array in [[a, e, -1.0], [b, c, 1.0]]:                # the carved boards along the gables
			var dn := Vector3(0, -0.20, 0)
			for t: float in [0.0, 0.05]:
				shell.face((q[0] as Vector3) + dn - along_ * float(q[2]) * t, (q[1] as Vector3) + dn - along_ * float(q[2]) * t, (q[1] as Vector3) + up - along_ * float(q[2]) * t, (q[0] as Vector3) + up - along_ * float(q[2]) * t, beam, along_ * float(q[2]) * (1.0 if t == 0.0 else -1.0))
			shell.face((q[0] as Vector3) + dn, (q[1] as Vector3) + dn, (q[1] as Vector3) + dn - along_ * float(q[2]) * 0.05, (q[0] as Vector3) + dn - along_ * float(q[2]) * 0.05, beam, Vector3.DOWN)
		shell.day = Vector2(0.62, 0.0)
		shell.face(a, b, c, e, under, Vector3.DOWN)                 # boards from below, out of doors ...
		shell.day = Vector2(1.0, 0.0)
		inn.lit = li                                                 # ... and the same in the attic
		var n_ := maxi(2, roundi(ln / 2.4))
		for q in n_:
			var p0 := pt.call(T + (ln - T * 2.0) * q / n_, T if s == 0 else span - T, h + T * pitch - 0.02) as Vector3
			var p1 := pt.call(T + (ln - T * 2.0) * (q + 1) / n_, T if s == 0 else span - T, h + T * pitch - 0.02) as Vector3
			var q0 := pt.call(T + (ln - T * 2.0) * q / n_, span * 0.5, h + rise - 0.02) as Vector3
			var q1 := pt.call(T + (ln - T * 2.0) * (q + 1) / n_, span * 0.5, h + rise - 0.02) as Vector3
			inn.face(p0, p1, p1.lerp(q1, 0.5), p0.lerp(q0, 0.5), under, Vector3.DOWN - out)
			inn.face(p0.lerp(q0, 0.5), p1.lerp(q1, 0.5), q1, q0, under, Vector3.DOWN - out)
		inn.lit = null
		sol.hull(PackedVector3Array([a, b, c, e, a + up, b + up, c + up * 2.4, e + up * 2.4]), "snow")
		_roof_snow(a + up, b + up, c + up, e + up, out)
		if not (cfg.get("dry", false) and s == 0):                 # (its south eave is under another roof)
			Snow.icicles(det, a + out * 0.02, b + out * 0.02, vis, float(cfg.get("icicles", 1.0)))
	var col: Color = cfg["wall2"] if cfg.has("wall2") and floors > 1 else cfg["wall"]
	var inside: Color = (cfg.get("inside", Rooms.INSIDE) as Array)[0]
	for s in 2:                                                    # the gables, and a small window high up in each
		var aa := 0.0 if s == 0 else ln
		var ai := T if s == 0 else ln - T
		var out := along_ * (-1.0 if s == 0 else 1.0)
		shell.tri(pt.call(aa, 0, h), pt.call(aa, span, h), pt.call(aa, span * 0.5, h + rise), out, col)
		inn.lit = li
		inn.tri(pt.call(ai, 0, h), pt.call(ai, span, h), pt.call(ai, span * 0.5, h + rise), -out, inside)
		inn.lit = null
		sol.hull(PackedVector3Array([pt.call(aa, 0, h), pt.call(aa, span, h), pt.call(aa, span * 0.5, h + rise), pt.call(ai, 0, h), pt.call(ai, span, h), pt.call(ai, span * 0.5, h + rise)]), "wood")
		var c := pt.call(aa, span * 0.5, h + rise * 0.42) as Vector3
		var bs := Basis(across, Vector3.UP, across.cross(Vector3.UP))
		var warm := Kit.C(Kit.GLOW, 0.40, 0.235, 0.10) if float(cfg.get("lit", 0.5)) > 0.4 else Kit.C(Kit.PLAIN, 0.06, 0.08, 0.10)
		det.obox(Transform3D(bs, c + out * 0.02), Vector3(0.86, 0.86, 0.03), warm)
		for e: Array in [[0.0, 0.46, 1.04, 0.10], [0.0, -0.46, 1.10, 0.10], [0.0, 0.0, 0.05, 0.86], [0.0, 0.0, 0.86, 0.05], [0.46, 0.0, 0.10, 0.92], [-0.46, 0.0, 0.10, 0.92]]:
			det.obox(Transform3D(bs, c + out * 0.05 + across * float(e[0]) + Vector3(0, e[1], 0)), Vector3(e[2], e[3], 0.09), cfg["trim"])
		for q: float in [0.0, 0.5, 1.0]:                           # the ends of the beams that carry the roof
			var t := lerpf(0.04, 0.96, q)
			var hh := h + rise * (1.0 - absf(t - 0.5) * 2.0) - 0.22
			var p := pt.call(aa, span * t, hh) as Vector3
			shell.day = Vector2(0.8, 0.0)
			shell.obox(Transform3D(bs, p + out * (past * 0.5 - 0.08)), Vector3(0.18, 0.24, past - 0.12), beam, 0)
			shell.day = Vector2(1.0, 0.0)
	inn.lit = li
	var nt := maxi(2, roundi(ln / 3.2))
	for q in nt:
		var a := ln * (q + 0.5) / nt
		var b0 := pt.call(a - 0.08, 0.1, h - 0.02) as Vector3
		var b1 := pt.call(a + 0.08, span - 0.1, h + 0.18) as Vector3
		inn.box(minf(b0.x, b1.x), b0.y, minf(b0.z, b1.z), maxf(b0.x, b1.x), b1.y, maxf(b0.z, b1.z), beam)
		var c0 := pt.call(a - 0.07, span * 0.5 - 0.07, h + 0.18) as Vector3
		var c1 := pt.call(a + 0.07, span * 0.5 + 0.07, h + rise - 0.05) as Vector3
		inn.box(minf(c0.x, c1.x), c0.y, minf(c0.z, c1.z), maxf(c0.x, c1.x), c1.y, maxf(c0.z, c1.z), beam, 3)
	inn.lit = null
	# a stone chimney with a hat of snow
	var ch := pt.call(ln * float(cfg.get("chimney", 0.66)), span * 0.5 + 1.0, 0.0) as Vector3
	var y1 := top.y + 0.95
	var y0 := z0 + h + rise - 1.0 * pitch - 0.3
	shell.box(ch.x - 0.42, y0, ch.z - 0.42, ch.x + 0.42, y1, ch.z + 0.42, Kit.C(Kit.MASONRY, 0.50, 0.48, 0.46), Kit.SKIP_TOP)
	shell.box(ch.x - 0.50, y1, ch.z - 0.50, ch.x + 0.50, y1 + 0.10, ch.z + 0.50, Kit.C(Kit.CONCRETE, 0.45, 0.44, 0.43))
	shell.dome(Vector3(ch.x, y1 + 0.08, ch.z), Vector3(0.56, 0.36, 0.56), 9, 4, Snow.WHITE)
	sol.box(ch.x - 0.42, y0, ch.z - 0.42, ch.x + 0.42, y1 + 0.3, ch.z + 0.42, "stone")


## Half a metre of snow on one side of a roof: a - b the eave, e - c the ridge. It bulges over the edge.
func _roof_snow(a: Vector3, b: Vector3, c: Vector3, e: Vector3, out: Vector3) -> void:
	var ln := a.distance_to(b)
	var n := maxi(4, roundi(ln / 1.15))
	var thick := float(cfg.get("snow", 0.36))
	var rows := []
	for k in n + 1:
		var t := float(k) / n
		var p := a.lerp(b, t)
		var q := e.lerp(c, t)
		var end := 0.72 if k == 0 or k == n else 1.0
		var f := thick * end * vis.randf_range(0.88, 1.14)
		var lip := vis.randf_range(0.05, 0.17)
		var row := PackedVector3Array()
		row.append(p - Vector3(0, 0.03, 0))
		row.append(p + out * lip + Vector3(0, f * 0.30, 0))
		row.append(p + out * lip * 0.7 + Vector3(0, f * 0.78, 0))
		row.append(p.lerp(q, 0.035) + Vector3(0, f * 1.02, 0))
		row.append(p.lerp(q, 0.16) + Vector3(0, f * 1.10, 0))
		row.append(p.lerp(q, 0.50) + Vector3(0, f * vis.randf_range(0.98, 1.12), 0))
		row.append(p.lerp(q, 0.84) + Vector3(0, f * 1.02, 0))
		row.append(p.lerp(q, 0.955) + Vector3(0, f * 0.90, 0))
		row.append(q + Vector3(0, f * 0.62 + 0.02, 0))
		rows.append(row)
	Snow.skin(shell, rows, Snow.WHITE, Vector3.UP)
	for s in 2:                                                    # its cut ends over the gables
		var r: PackedVector3Array = rows[0] if s == 0 else rows[n]
		var away := (a - b) if s == 0 else (b - a)
		var base0 := a if s == 0 else b
		var base1 := e if s == 0 else c
		var m := base0.lerp(base1, 0.5) + Vector3(0, thick * 0.3, 0)
		for q in r.size() - 1:
			shell.tri(r[q], r[q + 1], m, away.normalized(), Snow.WHITE)
		shell.tri(r[-1], base1, m, away.normalized(), Snow.WHITE)
		shell.tri(base1, base0, m, away.normalized(), Snow.WHITE)


# ================================================================ balconies, firewood, the paw
func _wood_balcony(side: String, k: int) -> void:
	var f := _frame(side)
	var ln := w if side in ["S", "N"] else d
	var h0 := k * fh
	var a0 := 0.12
	var a1 := ln - 0.12
	var deck := Kit.C(Kit.BOARDS, 0.42, 0.31, 0.21)
	var dark := Kit.C(Kit.WOOD, 0.27, 0.185, 0.12)
	var board: Color = Rooms.colour(cfg.get("rail", [0.36, 0.235, 0.14, "wood"]))
	fbox(shell, f, a0, a1, h0 - 0.13, h0 - 0.005, -DECK, 0.0, deck)
	_sbox(f, a0, a1, h0 - 0.16, h0, -DECK, 0.0, "wood", -1)
	fbox(shell, f, a0 - 0.03, a1 + 0.03, h0 - 0.24, h0 + 0.03, -DECK - 0.05, -DECK, dark)
	var nb := maxi(2, roundi((a1 - a0) / 3.2))
	for q in nb + 1:                                               # what carries it
		var a := lerpf(a0 + 0.12, a1 - 0.12, float(q) / nb)
		fbox(shell, f, a - 0.08, a + 0.08, h0 - 0.30, h0 - 0.13, -DECK, 0.0, dark)
		shell.tube(fp(f, a, h0 - 0.95, 0.0), fp(f, a, h0 - 0.26, -DECK + 0.25), 0.065, 0.065, 6, dark, false, false)
	var runs := [[a0, a1, -DECK, -DECK + 0.05, true], [a0, a0 + 0.05, -DECK, 0.0, false], [a1 - 0.05, a1, -DECK, 0.0, false]]
	for r: Array in runs:
		fbox(shell, f, float(r[0]) - 0.02, float(r[1]) + 0.02, h0 + 0.90, h0 + 0.98, float(r[2]) - 0.04, float(r[3]) + 0.04, dark)
		fbox(det, f, r[0], r[1], h0 + 0.10, h0 + 0.17, r[2], r[3], dark)
		_sbox(f, r[0], r[1], h0, h0 + 0.98, r[2], r[3], "wood", -1)
		var l: float = float(r[1]) - float(r[0]) if r[4] else float(r[3]) - float(r[2])
		var n := maxi(3, roundi(l / 0.185))
		for q in n:
			var t := (q + 0.5) * l / n
			if r[4]:
				var a := float(r[0]) + t
				fbox(det, f, a - 0.066, a + 0.066, h0 + 0.05, h0 + 0.90, float(r[2]) + 0.012, float(r[3]) - 0.012, board, 3)
			else:
				var a := float(r[2]) + t
				fbox(det, f, float(r[0]) + 0.012, float(r[1]) - 0.012, h0 + 0.05, h0 + 0.90, a - 0.066, a + 0.066, board, 3)
	for q in nb + 1:                                               # posts up to the next balcony or the roof
		var a := lerpf(a0 + 0.06, a1 - 0.06, float(q) / nb)
		var up: float = 0.98 if q > 0 and q < nb else fh - 0.3
		fbox(shell, f, a - 0.06, a + 0.06, h0 - 0.1, h0 + up, -DECK - 0.01, -DECK + 0.11, dark)
	var mid := fp(f, (a0 + a1) * 0.5, h0, -DECK + 0.03)
	var along: Vector3 = (f["A"] as Vector3).abs()
	cover_boxes.append([mid, along * (a1 - a0) + (f["N"] as Vector3).abs() * 0.10 + Vector3(0, 0.98, 0), 0.0, nm])
	for q in 2:
		posts.append({"pos": fp(f, lerpf(a0, a1, 0.22 + q * 0.56), h0, -0.66), "look": f["N"], "place": nm, "floor": k, "kind": "window"})
	if cfg.get("fairy", false):
		var n := roundi((a1 - a0) / 0.62)
		var last := fp(f, a0, h0 + 0.86, -DECK - 0.05)
		for q in n + 1:
			var a := lerpf(a0, a1, float(q) / n)
			var p := fp(f, a, h0 + 0.88 - 0.10 * absf(sin(q * PI * 0.5)), -DECK - 0.06)
			det.tube(last, p, 0.006, 0.006, 3, Rooms.IRON, false, false)
			det.dome(p - Vector3(0, 0.04, 0), Vector3(0.028, 0.038, 0.028), 5, 3, Kit.C(Kit.GLOW, 1.0, 0.62, 0.24), -PI * 0.5)
			last = p


func _firewood(side: String, bay: int) -> void:
	var f := _frame(side)
	var bl := bw if side in ["S", "N"] else bh
	var c := (bay + 0.5) * bl + 0.05
	var hw := minf(bl * 0.5 - 0.20, 1.25)
	var h0 := int(cfg.get("front_floor", 0)) * fh
	var n := roundi(hw * 2.0 / 0.158)
	fbox(det, f, c - hw, c + hw, h0 - 0.05, h0 + 0.84, -0.40, -0.02, Kit.C(Kit.WOOD, 0.13, 0.095, 0.065), 1)
	for row in 6:
		for q in n - row % 2:
			var a := c - hw + 0.08 + (q + (0.5 if row % 2 else 0.0)) * hw * 2.0 / n
			var r := vis.randf_range(0.062, 0.080)
			var p := fp(f, a, h0 + 0.07 + row * 0.140, -0.36)
			det.tube(p, p + (f["N"] as Vector3) * vis.randf_range(0.14, 0.20), r, r, 6, Kit.C(Kit.PLAIN, 0.46 + vis.randf() * 0.12, 0.33 + vis.randf() * 0.06, 0.20), false, true)
	fbox(det, f, c - hw - 0.08, c + hw + 0.08, h0 + 0.88, h0 + 0.93, -0.64, 0.0, Kit.C(Kit.BOARDS, 0.36, 0.27, 0.18))
	var p0 := fp(f, c - hw - 0.04, h0 + 0.90, -0.30)
	var p1 := fp(f, c + hw + 0.04, h0 + 0.90, -0.30)
	Snow.heap(det, PackedVector3Array([p0, p0.lerp(p1, 0.12), p0.lerp(p1, 0.5), p0.lerp(p1, 0.88), p1]), 0.60, 0.22, vis)
	_sbox(f, c - hw, c + hw, h0 - 0.1, h0 + 0.94, -0.60, 0.0, "wood", -1)
	cover_boxes.append([fp(f, c, h0, -0.30), (f["A"] as Vector3).abs() * hw * 2.0 + (f["N"] as Vector3).abs() * 0.6 + Vector3(0, 0.94, 0), 0.0, nm])


## The rescue hut's sign: a dog's paw, gold on blue.
func _paw(f: Dictionary) -> void:
	var up := float(cfg.get("paw_h", 4.6))
	var c := fp(f, float(cfg.get("paw_at", 0.5)) * w, up, 0.0)
	var N: Vector3 = f["N"]
	var A: Vector3 = f["A"]
	var disc := func(a: float, b: float, r: float, t: float, col: Color) -> void:
		var p := c + A * a + Vector3(0, b, 0)
		det.tube(p, p + N * t, r, r, 24, col, false, true)
	disc.call(0.0, 0.0, 0.98, 0.07, Kit.C(Kit.PLAIN, 0.80, 0.80, 0.76))
	disc.call(0.0, 0.0, 0.90, 0.085, Kit.C(Kit.PLAIN, 0.045, 0.14, 0.28))
	var gold := Kit.C(Kit.PLAIN, 0.86, 0.62, 0.14)
	disc.call(0.0, -0.24, 0.30, 0.11, gold)
	disc.call(-0.17, -0.34, 0.19, 0.11, gold)
	disc.call(0.17, -0.34, 0.19, 0.11, gold)
	for e: Vector2 in [Vector2(-0.46, 0.10), Vector2(-0.17, 0.36), Vector2(0.17, 0.36), Vector2(0.46, 0.10)]:
		disc.call(e.x, e.y, 0.145, 0.11, gold)


# ================================================================ more furniture
func _furnish_more(k: int, r: Dictionary) -> void:
	match str(r.get("role", "")):
		"living", "lobby", "taverna", "dining":
			if place(r, 1.1, 0.95, "wall"):
				_tiled_stove()
		"skis":
			for q in 2:
				if place(r, 2.0, 0.55, "wall"):
					_ski_rack()
			if place(r, 1.6, 0.42, "wall"):
				Rooms._draw(self, "bench", r)
			for q in 2:
				if place(r, 1.2, 0.5, "wall"):
					Rooms._draw(self, "locker", r)
			if place(r, 1.4, 0.75, "wall"):
				Rooms._draw(self, "barrels", r)
		"skishop":
			if place(r, 2.6, 0.65, "mid"):
				Rooms._draw(self, "counter", r)
			for q in 4:
				if place(r, 2.0, 0.55, "wall"):
					_ski_rack()
			if place(r, 1.2, 0.36, "wall"):
				Rooms._draw(self, "shelf", r)
		"tickets":
			_booth(k, r)
			_turnstiles(k, r)
			for e: String in ["files", "crates"]:
				var s: Array = Rooms.SIZE[e]
				if place(r, s[0], s[1], s[2]):
					Rooms._draw(self, e, r)
		"engine":
			_engine(k, r)
			for q in 2:
				if place(r, 1.3, 2.4, "mid"):
					_reel()
			for e: String in ["worktable", "rack", "barrels", "rack", "crates", "locker", "planks", "crates", "rack"]:
				var s: Array = Rooms.SIZE[e]
				if place(r, s[0], s[1], s[2]):
					Rooms._draw(self, e, r)
		"panorama":
			_panorama(k, r)
		"rescue":
			for e: String in ["radio", "examcouch", "cabinet", "bench", "shelf"]:
				var s: Array = Rooms.SIZE[e]
				if place(r, s[0], s[1], s[2]):
					Rooms._draw(self, e, r)
			if place(r, 1.1, 0.95, "wall"):
				_tiled_stove()


## A stove of green tiles with a bench round it: every kitchen in the mountains has one.
func _tiled_stove() -> void:
	var g_: Color = [Color(0.10, 0.27, 0.20), Color(0.12, 0.22, 0.32), Color(0.40, 0.20, 0.12), Color(0.44, 0.42, 0.34)][rng.randi() % 4]
	ib(0.0, 0.0, 0.0, 1.1, 0.92, 0.42, Kit.CK(Kit.FLOORTILE, g_ * 0.8))
	ib(-0.02, 0.0, 0.42, 1.12, 0.94, 0.47, Kit.C(Kit.CONCRETE, 0.50, 0.47, 0.42), 0)
	ib(0.12, 0.0, 0.47, 0.98, 0.72, 1.72, Kit.CK(Kit.FLOORTILE, g_))
	ib(0.07, 0.0, 1.72, 1.03, 0.77, 1.82, Kit.CK(Kit.FLOORTILE, g_ * 0.7), 0)
	ib(0.36, 0.72, 0.62, 0.74, 0.745, 0.98, Rooms.IRON)
	ib(0.40, 0.745, 0.66, 0.70, 0.75, 0.94, Kit.C(Kit.GLOW, 0.95, 0.32, 0.07))
	ic(0.55, 0.30, 1.82, fh - SLAB if it_h + fh < floors * fh - 0.1 else fh + 0.4, 0.085, 0.085, 10, Rooms.IRON)
	isol(0.0, 0.0, 1.1, 0.92, 0.47, "stone")
	isol(0.1, 0.0, 1.0, 0.75, 1.82, "stone", true)
	var p := _uv(0.55, 1.5)
	if rng.randf() < 0.5:
		lamps_real.append([P(p.x, p.y, it_h + 0.9), 0.55, 4.5, Color(1.0, 0.55, 0.26)])


func _ski_rack() -> void:
	ib(0.0, 0.30, 0.0, 0.06, 0.40, 1.0, Rooms.OAK, 0)
	ib(1.94, 0.30, 0.0, 2.0, 0.40, 1.0, Rooms.OAK, 0)
	ib(0.0, 0.30, 0.94, 2.0, 0.40, 1.02, Rooms.OAK, 0)
	ib(0.0, 0.10, 0.0, 2.0, 0.42, 0.08, Rooms.LYING, 0)
	for q in 7:
		if rng.randf() < 0.14:
			continue
		var c: Color = SKIS[rng.randi() % SKIS.size()]
		var a := 0.14 + q * 0.26
		var ln := rng.randf_range(1.55, 1.95)
		for s in 2:
			var p := _uv(a + s * 0.09, 0.24)
			var q_ := _uv(a + s * 0.09, 0.06)
			var from := P(p.x, p.y, it_h + 0.08)
			var to := P(q_.x, q_.y, it_h + ln)
			var up := (to - from).normalized()
			var side := (f_along() as Vector3)
			var bs := Basis(side, up, side.cross(up))
			inn.obox(Transform3D(bs, (from + to) * 0.5), Vector3(0.075, ln, 0.022), Kit.CK(Kit.PLAIN, c), 0)
			inn.obox(Transform3D(bs, to + up * 0.05 + bs.z * 0.03), Vector3(0.06, 0.14, 0.018), Kit.CK(Kit.PLAIN, c * 0.8), 0)
	isol(0.0, 0.0, 2.0, 0.44, 1.2, "wood", true)


## The direction along the wall of the piece being drawn.
func f_along() -> Vector3:
	return Vector3(1, 0, 0) if it_rot % 2 == 0 else Vector3(0, 0, -1)


## The hall of the station: posts that carry the floor above, benches back to back, a ticket booth with a lit window, ski
## racks by the way out to the cabins, a big clock.
func _booth(k: int, r: Dictionary) -> void:
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	var v0 := float(r["v0"])
	var v1 := float(r["v1"])
	var h := k * fh
	if place_at(k, u0 + 1.2, v0 + 8.3, 3.6, 2.6, 0, 0.6):             # the booth
		var board := Kit.C(Kit.WOOD, 0.44, 0.30, 0.18)
		ib(0.0, 0.0, 0.0, 3.6, 0.10, 1.05, board)
		ib(0.0, 2.5, 0.0, 3.6, 2.6, 2.6, board)
		ib(0.0, 0.0, 0.0, 0.10, 2.6, 1.05, board)
		ib(3.5, 0.0, 0.0, 3.6, 2.6, 2.6, board)
		ib(-0.12, -0.22, 1.05, 3.6, 0.22, 1.11, Rooms.DARKOAK, 0)
		ib(-0.14, -0.14, 2.45, 3.74, 2.74, 2.62, Rooms.DARKOAK, 0)
		for a: float in [0.0, 1.17, 2.33]:
			ib(a, 0.0, 1.11, a + 0.07, 0.08, 2.45, Rooms.DARKOAK, 3)
			ib(0.0, a * 0.72, 1.05, 0.08, a * 0.72 + 0.07, 2.45, Rooms.DARKOAK, 3)
		ib(0.12, 0.12, 2.38, 3.48, 2.48, 2.44, Kit.C(Kit.GLOW, 0.80, 0.52, 0.26), 2)
		ib(0.5, 0.9, 0.0, 3.0, 1.5, 0.95, Rooms.OAK)
		isol(0.0, 0.0, 3.6, 2.6, 1.08, "wood", true)
		isol(3.4, 0.0, 3.6, 2.6, 2.6, "wood")
		isol(0.0, 2.4, 3.6, 2.6, 2.6, "wood")
		isol(-0.1, -0.1, 3.7, 2.7, 2.62, "wood", false, 2.4)
	for i in 2:
		for j in 2:
			var u := lerpf(u0, u1, (i + 1) / 3.0)
			var v := v0 + 4.7 + j * 4.6
			if place_at(k, u - 0.22, v - 0.22, 0.44, 0.44, 0):
				ib(0.0, 0.0, 0.0, 0.44, 0.44, fh - SLAB, Kit.C(Kit.WOOD, 0.33, 0.225, 0.145), 3)
				ib(-0.08, -0.08, 0.0, 0.52, 0.52, 0.45, Kit.C(Kit.CONCRETE, 0.46, 0.46, 0.45))
				isol(0.0, 0.0, 0.44, 0.44, fh - SLAB, "wood", true)
	for i in 3:                                                    # benches back to back
		if place_at(k, u1 - 4.0, v0 + 3.0 + i * 2.9, 2.4, 1.15, 0, 0.7):
			for s in 2:
				var b0 := 0.0 if s == 0 else 0.65
				ib(0.0, b0, 0.42, 2.4, b0 + 0.5, 0.48, Rooms.LYING, 0)
				ib(0.06, b0 + 0.05, 0.0, 0.14, b0 + 0.45, 0.42, Rooms.IRON)
				ib(2.26, b0 + 0.05, 0.0, 2.34, b0 + 0.45, 0.42, Rooms.IRON)
			ib(0.0, 0.50, 0.48, 2.4, 0.56, 1.02, Rooms.LYING, 0)
			ib(0.0, 0.59, 0.48, 2.4, 0.65, 1.02, Rooms.LYING, 0)
			isol(0.0, 0.0, 2.4, 1.15, 0.98, "wood", true)
	for q in 4:
		if place(r, 2.0, 0.55, "wall"):
			_ski_rack()
	for q in 3:
		if place(r, 1.6, 0.42, "wall"):
			Rooms._draw(self, "bench", r)
	if place(r, 1.1, 0.95, "wall"):
		_tiled_stove()
	var c := P(u0 + 0.02, (v0 + v1) * 0.5, h + 2.75)                 # twenty past eight
	var N := Vector3(1, 0, 0)
	inn.tube(c, c + N * 0.06, 0.52, 0.52, 26, Kit.C(Kit.PLAIN, 0.06, 0.07, 0.08), false, true)
	inn.tube(c + N * 0.06, c + N * 0.075, 0.46, 0.46, 26, Kit.C(Kit.PLAIN, 0.84, 0.83, 0.78), false, true)
	for q in 12:
		var a := q * TAU / 12.0
		inn.box(c.x + 0.075, c.y + cos(a) * 0.39 - 0.02, c.z - sin(a) * 0.39 - 0.02, c.x + 0.085, c.y + cos(a) * 0.39 + 0.02, c.z - sin(a) * 0.39 + 0.02, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.07))
	for e: Array in [[4.36, 0.24, 0.03], [2.09, 0.36, 0.02]]:
		var to := Vector3(0, cos(e[0]), -sin(e[0])) * float(e[1])
		inn.tube(c + N * 0.09, c + N * 0.09 + to, e[2], e[2], 5, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.07), true, true)


func _turnstiles(k: int, r: Dictionary) -> void:
	var v := float(r["v0"]) + 2.6
	for q in 4:
		var u := float(r["u0"]) + 5.2 + q * 1.9
		if u < float(r["u1"]) - 1.0 and place_at(k, u, v, 0.34, 1.1, 0, 0.5):
			ib(0.0, 0.0, 0.0, 0.32, 1.1, 0.98, Kit.C(Kit.METAL, 0.42, 0.44, 0.45))
			ib(-0.02, -0.02, 0.98, 0.34, 1.12, 1.03, Kit.C(Kit.METAL, 0.16, 0.17, 0.18), 0)
			for s in 3:
				var o_ := _uv(0.34, 0.55)
				var a := s * TAU / 3.0 + 0.4
				inn.tube(P(o_.x, o_.y, it_h + 0.86), P(o_.x + 0.34, o_.y + cos(a) * 0.30, it_h + 0.86 + sin(a) * 0.30), 0.018, 0.018, 6, Kit.C(Kit.METAL, 0.60, 0.61, 0.62))
			isol(0.0, 0.0, 0.32, 1.1, 1.03, "metal", true)


## What pulls the cable: a big wheel lying flat, an electric motor, gears, a control desk behind a yellow rail.
func _engine(k: int, r: Dictionary) -> void:
	var u := (float(r["u0"]) + float(r["u1"])) * 0.5 - 2.6
	var v := (float(r["v0"]) + float(r["v1"])) * 0.5 - 2.3
	if not place_at(k, u, v, 5.2, 4.4, 0):
		return
	var steel := Kit.C(Kit.METAL, 0.20, 0.27, 0.30)
	var yellow := Kit.C(Kit.METAL, 0.66, 0.46, 0.06)
	var c := P(u + 1.95, v + 2.2, it_h)
	ib(0.1, 0.4, 0.0, 5.1, 4.0, 0.22, Rooms.BARE)
	inn.tube(c + Vector3(0, 0.2, 0), c + Vector3(0, 1.5, 0), 0.34, 0.26, 14, steel, false, true)
	inn.tube(c + Vector3(0, 1.02, 0), c + Vector3(0, 1.10, 0), 1.70, 1.70, 30, yellow, true, true)
	inn.tube(c + Vector3(0, 1.10, 0), c + Vector3(0, 1.19, 0), 1.58, 1.58, 30, Rooms.IRON, false, false)
	inn.tube(c + Vector3(0, 1.19, 0), c + Vector3(0, 1.27, 0), 1.70, 1.70, 30, yellow, true, true)
	for q in 6:
		var a := q * TAU / 6.0
		inn.obox(Transform3D(Basis(Vector3.UP, a), c + Vector3(cos(a), 0, -sin(a)) * 0.85 + Vector3(0, 1.30, 0)), Vector3(1.35, 0.09, 0.14), steel)
	ib(3.75, 1.2, 0.22, 4.95, 3.2, 1.15, Kit.C(Kit.METAL, 0.12, 0.30, 0.24))
	inn.tube(P(u + 4.35, v + 0.75, it_h + 0.72), P(u + 4.35, v + 1.2, it_h + 0.72), 0.40, 0.40, 16, Kit.C(Kit.METAL, 0.12, 0.30, 0.24), true, true)
	for q in 5:
		ib(3.72, 1.35 + q * 0.38, 0.35, 3.75, 1.45 + q * 0.38, 1.02, Rooms.IRON)
	isol(0.3, 0.5, 3.6, 3.9, 1.3, "metal", true)
	isol(3.6, 0.4, 5.1, 4.0, 1.15, "metal", true)


## A wooden drum with spare cable on it.
func _reel() -> void:
	var c := Rooms._at(self, 0.65, 1.2, 1.12)
	var a := (Rooms._at(self, 1.0, 1.2, 0.0) - Rooms._at(self, 0.0, 1.2, 0.0)).normalized()
	for s: float in [-1.0, 1.0]:
		inn.tube(c + a * s * 0.46, c + a * s * 0.55, 1.12, 1.12, 22, Kit.C(Kit.WOOD, 0.46, 0.35, 0.23), true, true)
		inn.tube(c + a * s * 0.55, c + a * s * 0.58, 0.20, 0.20, 12, Rooms.IRON, true, true)
	inn.tube(c - a * 0.46, c + a * 0.46, 0.78, 0.78, 22, Rooms.IRON, false, false)
	for s: float in [0.75, 1.5]:
		ib(0.0, s, 0.0, 1.3, s + 0.16, 0.12, Rooms.OAK)
	isol(0.05, 0.15, 1.25, 2.25, 2.2, "wood", true)


## A cafe along the big windows: rows of tables, a long bar at the back.
func _panorama(k: int, r: Dictionary) -> void:
	var v0 := float(r["v0"])
	var v1 := float(r["v1"])
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	if place_at(k, (u0 + u1) * 0.5 - 1.5, v1 - 2.5, 3.0, 0.65, 0, 1.0):
		Rooms._draw(self, "bar", r)
	if place(r, 1.1, 0.95, "wall"):
		_tiled_stove()
	for e: String in ["shelf", "cabinet"]:
		var s: Array = Rooms.SIZE[e]
		if place(r, s[0], s[1], s[2]):
			Rooms._draw(self, e, r)
	var v := v0 + 1.3
	var row := 0
	while v + 1.3 < v1 - 3.4:
		var u := u0 + 1.2 + (0.8 if row % 2 else 0.0)
		while u + 1.3 < u1 - 0.9:
			if place_at(k, u, v, 1.3, 1.3, 0, 0.9):
				Rooms._table(self, 0.65, 0.65, rng.randf() < 0.5)
			u += 2.9
		v += 2.75
		row += 1


## No geraniums in January: a little fir in a pot, with snow on it.
func _flowers(p: Vector3, r: float, h: float) -> void:
	det.tube(p, p + Vector3(0, h, 0), r * 0.75, r, 8, Kit.C(Kit.PLAIN, 0.34, 0.20, 0.13), false, true)
	for q in 3:
		var a := p + Vector3(0, h + r * (0.1 + q * 1.35), 0)
		det.tube(a, a + Vector3(0, r * 2.1, 0), r * (1.55 - q * 0.42), 0.01, 7, Kit.C(Kit.LEAF, 0.06, 0.13, 0.08), true, false)
		det.tube(a + Vector3(0, r * 0.75, 0), a + Vector3(0, r * 2.2, 0), r * (1.06 - q * 0.29), 0.012, 7, Snow.WHITE, false, false)
