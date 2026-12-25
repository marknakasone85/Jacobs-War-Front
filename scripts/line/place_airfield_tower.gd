extends "res://scripts/line/place_airfield_house.gd"
## The control tower: five floors with the stairs inside, a glass cab on top and a walkway round it. The railing of the
## walkway stops people, not bullets (an invisible edge from place_airfield_props.gd).

const WALK := 1.35                       # the walkway outside the cab
const SILL := 0.88
const HEAD := 2.86


func plan_openings() -> void:
	super.plan_openings()
	openings[floors - 1] = [{"side": "E", "bay": 2, "at": 2.5 * bh, "kind": "door", "w": 1.30}, {"side": "W", "bay": 2, "at": 2.5 * bh, "kind": "door", "w": 1.30}]


func _outer_walls(k: int) -> void:
	if k < floors - 1:
		super._outer_walls(k)
	else:
		_cab(k)


func _cab(k: int) -> void:
	var h := k * fh
	var pid := panels.size()              # its glass belongs to a wall that can't be blown out
	panels.append({"tag": -5, "floor": k, "f": _frame("S"), "a0": 0.0, "a1": 0.0, "h0": h, "top": h, "th": 0.2, "side": "", "c": P(w * 0.5, d * 0.5, h + 60.0), "half": Vector3.ONE * 0.1, "ranges": [], "broken": true, "op": {}})
	var frame := Kit.C(Kit.METAL, 0.20, 0.24, 0.23)
	var l = rooms[k][0]["light"]
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var gap := [-9.0, -9.0]
		for e: Dictionary in openings[k]:
			if e["side"] == side:
				gap = [float(e["at"]) - 0.65, float(e["at"]) + 0.65]
				match side:
					"W": keep[k].append(Rect2(0.0, float(e["at"]) - 0.95, 1.7, 1.9))
					_: keep[k].append(Rect2(w - 1.7, float(e["at"]) - 0.95, 1.7, 1.9))
				posts.append({"pos": fp(f, e["at"], h, 1.15), "look": f["N"], "place": nm, "floor": k, "kind": "door"})
		var parts := [[0.0, w]] if gap[0] < 0.0 else [[0.0, gap[0]], [gap[1], w]]
		for p: Array in parts:
			var a0 := maxf(float(p[0]), 0.0 if side in ["S", "N"] else 0.2)
			var a1 := minf(float(p[1]), w if side in ["S", "N"] else w - 0.2)
			fbox(shell, f, a0, a1, h, h + SILL, 0.0, 0.10, cfg["wall"], 1)
			inn.lit = l
			fbox(inn, f, a0, a1, h, h + SILL, 0.10, 0.20, _room_wall(rooms[k][0]), 1)
			inn.lit = null
			fbox(shell, f, a0, a1, h - 0.03, h + 0.004, 0.0, 0.36, Kit.C(Kit.CONCRETE, 0.40, 0.38, 0.34), 1)
			fbox(det, f, a0, a1, h + SILL, h + SILL + 0.06, -0.05, 0.26, frame)
			_sbox(f, a0, a1, h, h + SILL + 0.05, 0.0, 0.2, "concrete", -1)
			var n := maxi(1, roundi((a1 - a0) / 1.62))
			for q in n:
				var g0 := lerpf(a0, a1, float(q) / n)
				var g1 := lerpf(a0, a1, float(q + 1) / n)
				var lean := -0.16                            # the glass leans out a little, so nothing mirrors in it
				var gs := glass.i.size()
				glass.face(fp(f, g0, h + SILL, 0.08), fp(f, g1, h + SILL, 0.08), fp(f, g1, h + HEAD, lean), fp(f, g0, h + HEAD, lean), Color.WHITE, f["N"])
				var al: Vector3 = (f["A"] as Vector3).abs()
				panes.append({"c": fp(f, (g0 + g1) * 0.5, h + (SILL + HEAD) * 0.5, 0.0), "size": al * (g1 - g0) + Vector3(0, HEAD - SILL, 0) + (f["N"] as Vector3).abs() * 0.12, "range": [gs, glass.i.size() - gs], "n": f["N"], "broken": false, "panel": pid, "owner": -1})
				for g_: float in ([g0, g1] if q == n - 1 else [g0]):
					shell.tube(fp(f, g_, h + SILL, 0.08), fp(f, g_, h + HEAD, lean), 0.045, 0.045, 5, frame, false, false)
				if side != "W" or (g0 + g1) * 0.5 > VS + run + 0.6:            # (the stairs come up along the west side)
					posts.append({"pos": fp(f, (g0 + g1) * 0.5, h, 0.2 + 0.52), "look": f["N"], "place": nm, "floor": k, "kind": "window"})
			var c0 := maxf(a0, VS + run + 0.3) if side == "W" else a0
			if a1 - c0 > 0.8:
				cover_boxes.append([fp(f, (c0 + a1) * 0.5, h, 0.1), al_size(f, a1 - c0, 0.94, 0.2), 0.0, nm])
		if gap[0] > 0.0:
			fbox(shell, f, gap[0], gap[1], h - 0.03, h + 0.004, -0.02, 0.36, frame, 1)
		for t: float in gap:
			if t > 0.0:
				fbox(shell, f, t - 0.05, t + 0.05, h, h + HEAD, -0.06, 0.2, frame)
		fbox(shell, f, -0.16, w + 0.16, h + HEAD, h + fh, -0.16, 0.10, cfg["wall"])
		inn.lit = l
		fbox(inn, f, 0.1, w - 0.1, h + HEAD, h + fh, 0.10, 0.2, _room_wall(rooms[k][0]))
		inn.lit = null
		_sbox(f, 0.0, w, h + HEAD, h + fh, -0.1, 0.2, "concrete", -1)


static func al_size(f: Dictionary, a: float, h: float, t: float) -> Vector3:
	return (f["A"] as Vector3).abs() * a + Vector3(0, h, 0) + (f["N"] as Vector3).abs() * t


## Instead of a pitched roof: a flat lid with aerials, and the walkway hung on below it.
func _gable_roof() -> void:
	var top := floors * fh
	var frame := Kit.C(Kit.METAL, 0.20, 0.24, 0.23)
	var lid := Kit.C(Kit.CONCRETE, 0.60, 0.56, 0.48)
	inn.lit = rooms[floors - 1][0]["light"]
	_sheet(inn, 0.1, 0.1, w - 0.1, d - 0.1, top - 0.10, false, Rect2(), Kit.C(Kit.BOARDS, 0.52, 0.46, 0.36), 2.4)
	inn.lit = null
	shell.box(o.x - 0.95, z0 + top, o.z - d - 0.95, o.x + w + 0.95, z0 + top + 0.24, o.z + 0.95, lid)
	shell.box(o.x - 0.98, z0 + top + 0.06, o.z - d - 0.98, o.x + w + 0.98, z0 + top + 0.18, o.z + 0.98, Kit.C(Kit.PAINT, 0.46, 0.10, 0.07), 3)
	shell.box(o.x + 1.2, z0 + top + 0.24, o.z - d + 1.6, o.x + 4.4, z0 + top + 1.5, o.z - d + 4.6, Kit.C(Kit.METAL, 0.34, 0.38, 0.36), 1)
	sol.box(o.x - 0.95, z0 + top - 0.1, o.z - d - 0.95, o.x + w + 0.95, z0 + top + 0.24, o.z + 0.95, "concrete")
	for e: Array in [[7.4, 7.6, 7.5, 0.05], [8.6, 2.0, 4.2, 0.035], [2.0, 1.8, 3.4, 0.03], [5.6, 8.8, 3.0, 0.03]]:      # aerials
		var a := P(e[0], e[1], top + 0.2)
		shell.tube(a, a + Vector3(0, e[2], 0), e[3], float(e[3]) * 0.5, 6, frame, false, true)
		for q in 3:
			var hh := float(e[2]) * (0.55 + q * 0.16)
			shell.tube(a + Vector3(-0.55 + q * 0.12, hh, 0), a + Vector3(0.55 - q * 0.12, hh, 0), 0.014, 0.014, 4, frame, false, false)
	var m := P(7.4, 7.6, top + 7.7)
	shell.dome(m, Vector3(0.16, 0.16, 0.16), 8, 5, Kit.C(Kit.GLOW, 1.0, 0.12, 0.05), -PI * 0.5)
	shell.tube(P(3.6, 6.6, top + 1.4), P(3.6, 6.6, top + 2.1), 0.10, 0.10, 8, frame)
	shell.dome(P(3.6, 6.6, top + 2.1), Vector3(0.9, 0.5, 0.9), 14, 4, Kit.C(Kit.PLAIN, 0.70, 0.68, 0.60), 0.0)
	# red and white squares round the top floor, so pilots see it
	var hb := (floors - 1) * fh - 0.86
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		for q in 12:
			for r in 2:
				var c := Kit.C(Kit.PLASTER, 0.55, 0.12, 0.08) if (q + r) % 2 == 0 else Kit.C(Kit.PLASTER, 0.80, 0.77, 0.69)
				fq(det, f, w * q / 12.0, w * (q + 1) / 12.0, hb + r * 0.43, hb + (r + 1) * 0.43, -0.012, 1.0, c)
		for k in range(1, floors - 1):
			fbox(shell, f, -0.05, w + 0.05, k * fh - 0.10, k * fh + 0.08, -0.06, 0.0, lid)
	# the walkway
	var h := (floors - 1) * fh
	var a0 := -WALK
	for r: Array in [[a0, a0, w + WALK, 0.0], [a0, d, w + WALK, d + WALK], [a0, 0.0, 0.0, d], [w, 0.0, w + WALK, d]]:
		shell.box(o.x + r[0], z0 + h - 0.13, o.z - float(r[3]), o.x + r[2], z0 + h, o.z - float(r[1]), Kit.C(Kit.METAL, 0.27, 0.28, 0.27))
		sol.box(o.x + r[0], z0 + h - 0.13, o.z - float(r[3]), o.x + r[2], z0 + h, o.z - float(r[1]), "metal")
	for e: Array in [[a0, a0, w + WALK, a0], [a0, d + WALK, w + WALK, d + WALK], [a0, a0, a0, d + WALK], [w + WALK, a0, w + WALK, d + WALK]]:
		var p := P(e[0], e[1], h)
		var q_ := P(e[2], e[3], h)
		for hh: float in [0.52, 1.0]:
			shell.tube(p + Vector3(0, hh, 0), q_ + Vector3(0, hh, 0), 0.024, 0.024, 5, YELLOW, true, true)
		shell.tube(p + Vector3(0, 0.05, 0), q_ + Vector3(0, 0.05, 0), 0.05, 0.05, 4, YELLOW, true, true)
		for q in 9:
			var s := p.lerp(q_, q / 8.0)
			shell.tube(s, s + Vector3(0, 1.0, 0), 0.022, 0.022, 5, YELLOW, false, true)
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		for q in 4:
			var a := lerpf(0.3, w - 0.3, q / 3.0)
			shell.tube(fp(f, a, h - 1.25, 0.02), fp(f, a, h - 0.12, -WALK + 0.1), 0.05, 0.05, 5, frame, false, false)


func _lamp(k: int, r: Dictionary) -> void:
	if k < floors - 1:
		super._lamp(k, r)
	elif r["lit"]:
		var c: Vector2 = r["lamp"]
		inn.tube(P(c.x, c.y, (k + 1) * fh - 0.16), P(c.x, c.y, (k + 1) * fh - 0.10), 0.22, 0.22, 12, Kit.C(Kit.GLOW, 1.0, 0.72, 0.42), true, false)
